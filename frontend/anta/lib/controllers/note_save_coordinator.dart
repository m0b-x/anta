import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';

import '../bloc/optimized_note/optimized_note_bloc.dart'
    show NoteWriteRefusedException;
import '../bloc/optimized_note/optimized_note_event.dart';
import '../constants/app_constants.dart';
import '../constants/settings_keys.dart';
import '../models/note_metadata.dart';
import '../services/auto_save_service.dart';
import '../services/late_note_writer.dart' show LateNoteTarget, UnwrittenNote;

/// Builds the [AutoSaveService] a [NoteSaveCoordinator] saves through.
/// Injected so a test can shorten the debounce and interval without the
/// coordinator knowing anything about timings.
typedef AutoSaveFactory =
    AutoSaveService Function({
      required Future<void> Function(String? title, String? content) onSave,
      required void Function(bool hasChanges) onChangeDetected,
    });

/// The note editor page's whole persistence orchestration: when a
/// brand-new note is first written, which title a save is allowed to
/// carry, and what the app bar's unsaved indicator shows.
///
/// The page owns one of these and keeps no save state of its own.
/// Nothing here touches the widget tree — the two places that used to
/// need it (the duplicate-title snackbar and the bloc dispatch) arrive as
/// callbacks — so the save contract is testable as plain Dart.
///
/// Layering: the coordinator dispatches [OptimizedNoteEvent]s to the
/// page's bloc and reads the live title/content through getters; it never
/// reaches a repository or a DAO itself.
class NoteSaveCoordinator {
  NoteSaveCoordinator({
    required this.folderId,
    required String? noteId,
    required String? originalTitle,
    required String Function() title,
    required String Function() content,
    required Future<bool> Function({required String title, String? excludeId})
    titleExists,
    required void Function(OptimizedNoteEvent event) dispatch,
    required void Function(String title) onDuplicateTitle,
    void Function(String noteId)? onLastWriteRefused,
    FutureOr<bool> Function({required bool leaving})? beforeWrite,
    NoteMetadata? Function()? current,
    AutoSaveFactory? autoSaveFactory,
  }) : _effectiveNoteId = noteId,
       _originalTitle = originalTitle,
       _rowTitle = originalTitle,
       _title = title,
       _content = content,
       _titleExists = titleExists,
       _dispatch = dispatch,
       _onDuplicateTitle = onDuplicateTitle,
       _onLastWriteRefused = onLastWriteRefused,
       _beforeWrite = beforeWrite,
       _current = current {
    _autoSave = (autoSaveFactory ?? _defaultAutoSave)(
      onSave: _save,
      onChangeDetected: _setHasChanges,
    );
    _saveStatus = ValueNotifier<SaveStatus>(_autoSave.saveStatusNotifier.value);
    _autoSave.saveStatusNotifier.addListener(_relaySaveStatus);
  }

  /// Folder the note lives in: the uniqueness scope for its title and the
  /// parent an early create writes into.
  final String folderId;

  /// The note's persisted title when the page opened (`null` for a new
  /// note), the one [rowReadAs] corrected that to, the one [retarget] created,
  /// or the one [adoptRename] or [adoptRowTitle] took over. A save whose title
  /// would collide falls back to exactly this one, so a rename that cannot be
  /// applied never rewrites what is stored.
  String? get originalTitle => _originalTitle;
  String? _originalTitle;

  /// The title the note's row holds, as last announced: what tells a rename by
  /// another hand from a write that left the title alone. Not the title last
  /// saved, for a taken one is saved in name only.
  String? _rowTitle;

  /// The title the write that is out carries, until its row is announced.
  String? _titleOut;

  /// How often [adoptRowTitle] took a title over: whether one read or handed on
  /// before an await is still the page's after it.
  int get renames => _renames;
  int _renames = 0;

  final String Function() _title;
  final String Function() _content;
  final Future<bool> Function({required String title, String? excludeId})
  _titleExists;
  final void Function(OptimizedNoteEvent event) _dispatch;
  final void Function(String title) _onDuplicateTitle;

  /// Called when the row refused, as a tombstone, a write that may be the last
  /// one: an exit's, a pause's or [flushToStorage]'s. Nothing comes after it
  /// that could keep the text, so the page has to. A debounced write waits for
  /// the delete to be announced instead.
  final void Function(String noteId)? _onLastWriteRefused;

  /// Asked before every write; false holds it. The page answers false while
  /// a change merged from another device is still being handled — a write
  /// landing between the merge and the conflict copy would overwrite the
  /// merged row and lose the other device's text (record §3.9, M4) — and
  /// while a copy that failed is not yet filed (M3). A held write raises
  /// [SaveHeld], so auto-save keeps the text unsaved and tries again on the
  /// debounce without spending the retry ladder on it (L8). A plain `bool`
  /// answers without an extra async hop.
  ///
  /// `leaving` is true for the flush of [saveBeforeExit], of
  /// [saveOnLifecyclePause] and of [flushToStorage] only — never for a
  /// debounced write that happens to run meanwhile — so the page can decide
  /// which holds a last write may pass (record §3.9, M3).
  final FutureOr<bool> Function({required bool leaving})? _beforeWrite;

  /// The metadata the page holds for the note, asked at each write and
  /// carried by its [UpdateOptimizedNote]: the storage then keeps its share
  /// flags rather than reading the share census, so a save after a share
  /// act or a folder-touching sync run adds no await to the typing path.
  /// Null when the page holds none it can vouch for.
  final NoteMetadata? Function()? _current;

  /// Set from [saveBeforeExit] until the page is gone or [exitAborted] says
  /// it stayed: every write started meanwhile is the exit's own flush.
  bool _exiting = false;

  /// The lifecycle flushes still running — [flushToStorage] among them —
  /// counted because a second pause can arrive before the first one's write
  /// lands (S4b-1 review L9).
  int _pauses = 0;

  /// Writes started so far, and the first one a running pause owns: a
  /// debounced write already under way when the pause began is not the
  /// pause's flush and must not pass a hold as one.
  int _writes = 0;
  int _pauseFirstWrite = 0;

  late final AutoSaveService _autoSave;

  final ValueNotifier<bool> _hasChanges = ValueNotifier<bool>(false);

  /// What the app bar listens to: the service's status, republished by
  /// [_relaySaveStatus] so that it never changes in the middle of a build.
  late final ValueNotifier<SaveStatus> _saveStatus;

  String? _effectiveNoteId;
  bool _isCreatingNewNote = false;

  /// The fire-and-forget early create currently running, so a pop that
  /// arrives mid-flight can wait for it instead of being dropped.
  Future<void>? _pendingCreate;

  /// Completes once the dispatched create is in the database, or has failed
  /// — [_pendingCreate] ends at the dispatch. Never an error: the bloc has
  /// reported it, and the typing path waits for neither.
  Future<void>? _createStored;

  /// The completer the last create went out with, and the id it was answered
  /// with. The page adopts the id through [noteCreated]; one that is gone by
  /// then has it from here alone.
  Completer<NoteMetadata?>? _createRequest;
  String? _createdId;

  /// Whether the last create to end did not store a note.
  bool _createFailed = false;

  /// The note whose row refused the last write as a tombstone; none once one
  /// has landed, on a note a merge brought back too.
  String? _refusedNoteId;

  /// The writes of a body sent out so far, the last of them that landed, and
  /// how many did.
  int _bodyWrites = 0;
  int _landedBodyWrite = 0;
  int _bodyLandings = 0;

  /// Whether the write asked for last has gone out with a body.
  bool _wentOutWithBody = false;

  /// The exact title and content the early create dispatched.
  ///
  /// Auto-save baselines on these when the id lands, never on whatever the
  /// editor holds by then: a create takes a title lookup to resolve, and
  /// everything typed during that round trip has to read as unsaved or the
  /// first paragraph is silently dropped.
  String? _createdTitle;
  String? _createdContent;

  /// One-shot guard so auto-save does not raise the duplicate-title
  /// warning on every keystroke after a collision. Cleared the moment the
  /// user picks a title that does not collide.
  bool _warnedDuplicateTitle = false;

  bool _disposed = false;
  bool _savesDisabled = false;
  bool _storeLost = false;

  static AutoSaveService _defaultAutoSave({
    required Future<void> Function(String? title, String? content) onSave,
    required void Function(bool hasChanges) onChangeDetected,
  }) => AutoSaveService(onSave: onSave, onChangeDetected: onChangeDetected);

  /// Whether anything typed since the last successful write is still
  /// unsaved — the app bar's dirty indicator.
  ValueListenable<bool> get hasChanges => _hasChanges;

  /// The auto-save service's own status (saved / unsaved / saving /
  /// error), forwarded so the app bar has a single thing to listen to —
  /// and, like [hasChanges], never written in the middle of a build.
  ValueListenable<SaveStatus> get saveStatus => _saveStatus;

  /// The id every save writes to: the note the page opened, or the id a
  /// brand-new note was given when it was first persisted. `null` until
  /// then.
  String? get effectiveNoteId => _effectiveNoteId;

  /// Whether an early create is in flight. Guards a second create from
  /// racing the first, which would leave two notes for one editor.
  bool get isCreatingNewNote => _isCreatingNewNote;

  /// Whether a created note's [request] (`OptimizedNoteCreated.request`) is
  /// this coordinator's own. One that names no asker is taken for it.
  bool isOwnCreate(Completer<NoteMetadata?>? request) =>
      request == null || identical(request, _createRequest);

  /// Whether the page can go now and lose nothing typed: no text pending, no
  /// write or create in flight, none that failed. Read in the call, unlike
  /// [hasChanges] and [saveStatus], which wait for a frame to end.
  bool get isWritten {
    if (_savesDisabled) return true;
    if (_effectiveNoteId == null) return !_isCreatingNewNote && isBlank;
    return !_autoSave.hasPendingChanges &&
        _autoSave.inFlightSave == null &&
        !_lastSaveFailed;
  }

  /// Whether there is no word to create a note by.
  bool get isBlank => _title().trim().isEmpty && _content().trim().isEmpty;

  /// Whether the last write to end failed, where [isWritten] is false for
  /// that and not for a write held or refused.
  bool get writeFailed => !_savesDisabled && _effectiveNoteId == null
      ? _createFailed
      : _lastSaveFailed;

  bool get _lastSaveFailed =>
      _autoSave.saveStatusNotifier.value == SaveStatus.error;

  /// Whether the note's row refused the last write as a tombstone: nothing
  /// typed lands on it any more, and the text is to be kept elsewhere. Not once
  /// [disableSaves] ran: the text goes with the note then.
  bool get isRefused =>
      !_savesDisabled &&
      _refusedNoteId != null &&
      _refusedNoteId == _effectiveNoteId;

  /// How many writes of a body have gone out: a point in time for
  /// [hasWrittenBodySince].
  int get bodyWrites => _bodyWrites;

  /// Whether a body sent out after [mark] ([bodyWrites]) is in the note: what
  /// a merge had put there by then is no longer.
  bool hasWrittenBodySince(int mark) => _landedBodyWrite > mark;

  /// How many of them have landed. One sent out before a merge can land after
  /// it: whether the page may have written over the merge is told by this.
  int get bodyLandings => _bodyLandings;

  /// Whether a body is on its way to the note: that is what the note holds
  /// next, whatever has been typed, or undone, since it went out.
  bool get isWritingBody => _wentOutWithBody && _autoSave.inFlightSave != null;

  /// Starts auto-save tracking for a note that already exists. A
  /// brand-new note starts tracking later, from [noteCreated].
  void start() {
    if (_effectiveNoteId == null) return;
    _track();
  }

  /// The note's stored text has landed in the editor.
  ///
  /// The load fires the page's text listener like any edit would, and
  /// auto-save's baseline — taken in [start], before the content existed —
  /// is still the empty document. Re-baselining here is what stops the
  /// note being rewritten verbatim five seconds after it was opened, with
  /// a fresh `updatedAt`, `version` and HLC behind it.
  void contentLoaded() {
    if (_effectiveNoteId == null || _savesDisabled) return;
    _track();
    _setHasChanges(false);
  }

  /// The editor's text changed: mark the page dirty, then either feed the
  /// auto-save debounce or — for a note that has never been written —
  /// persist it as soon as it holds anything worth keeping.
  void onContentChanged() {
    if (_savesDisabled) return;
    if (_effectiveNoteId != null) {
      markChanged();
    } else {
      _setHasChanges(true);
      _maybeCreateNewNoteEarly();
    }
  }

  /// The bloc reported the early create landed: adopt the new id and start
  /// tracking against what the create actually wrote, then hand auto-save
  /// anything typed since, so the tail of the first paragraph is scheduled
  /// rather than treated as already saved.
  void noteCreated(String id) {
    _effectiveNoteId = id;
    _isCreatingNewNote = false;
    if (_savesDisabled) return;
    final baselineTitle = _createdTitle ?? '';
    final baselineContent = _createdContent ?? '';
    _rowTitle = baselineTitle;
    _autoSave.startTracking(
      baselineTitle,
      baselineContent,
      contentProvider: _content,
    );
    if (_title() != baselineTitle || _content() != baselineContent) {
      _autoSave.onContentChanged(_title());
    }
  }

  /// Whether [content] is the text last loaded or written — never the live
  /// text, which differs by definition while the page is dirty. A sync merge
  /// whose body equals it changed something else (record §3.9, H1).
  bool isSavedContent(String content) => _autoSave.isSavedContent(content);

  /// Whether [content], the editor's, has yet to get into the note: another one
  /// was last loaded or written, or that is no longer there
  /// ([loseStoredContent]).
  bool mustWrite(String content) => _autoSave.mustWrite(content);

  /// [isSavedContent] as it answers now, whatever a write still out lands.
  bool Function(String content) get savedContentNow =>
      _autoSave.savedContentNow;

  /// Whether [title] is the one last loaded or written; before the text has
  /// loaded, the one the page opened with.
  bool isSavedTitle(String title) => _autoSave.isSavedTitle(title);

  /// A sync merge wrote [content] into the row while the editor holds other
  /// text, and the merged text was kept as a conflict copy: the next save
  /// compares against what the row holds now and writes the editor's text
  /// over it — even when that text is the old baseline again.
  void adoptStoredContent(String content) {
    _autoSave.adoptSavedContent(content);
    if (_content() != content) markChanged();
  }

  /// A sync merge went over the text in the note, and which one it brought is
  /// told later: the editor's reads as unsaved from here on, stored before or
  /// not, until it is written or [adoptStoredContent] says what the row holds.
  void loseStoredContent() {
    _autoSave.loseSavedContent();
    if (!_autoSave.hasPendingChanges) markChanged();
  }

  /// Points every later save at [noteId] — the note the page created to keep
  /// its text when the one it was editing was deleted on another device
  /// (record §3.9) — baselined on the [title] and [content] that create
  /// wrote, so anything typed since still reads as unsaved.
  void retarget(
    String noteId, {
    required String title,
    required String content,
  }) {
    _effectiveNoteId = noteId;
    _originalTitle = _rowTitle = title;
    if (_savesDisabled) return;
    _autoSave.startTracking(title, content, contentProvider: _content);
    if (_title() != title || _content() != content) {
      markChanged();
    } else {
      _setHasChanges(false);
    }
  }

  /// The note's row was announced with [title] after a write of this device.
  /// True where another hand renamed it, as the list beside the page does: the
  /// title is the page's from now on, in the place of one typed before it and
  /// not stored yet, and [originalTitle] too. The page shows it then, past its
  /// text listener: it is stored already, and is no edit.
  ///
  /// A write of the page's own is announced before it is over, so one that
  /// holds the title of the write that is out is that write.
  bool adoptRename(String title) {
    if (title == _titleOut) {
      _titleOut = null;
      _rowTitle = title;
      return false;
    }
    if (title == _rowTitle) return false;
    adoptRowTitle(title);
    return true;
  }

  /// The row was read to hold [title], by a page whose own title is stored: it
  /// is the page's from now on, as after [adoptRename], and the page shows it.
  void adoptRowTitle(String title) {
    _rowTitle = title;
    _originalTitle = title;
    _renames++;
    _autoSave.adoptTitle(title, isStored: _titleOut == null);
  }

  /// The row holds [title] by a merge, which the page deals with elsewhere: a
  /// title that arrived so is no rename for [adoptRename] later.
  void rowMergedAs(String title) => _rowTitle = title;

  /// The row held [title] as the text was first read, under one typed since,
  /// which stays the page's. A taken one falls back to it, it is no rename for
  /// [adoptRename] later either, and the one the page opened with, typed again,
  /// is an edit of it.
  void rowReadAs(String title) {
    _originalTitle = _rowTitle = title;
    _autoSave.adoptSavedTitle(title);
  }

  /// Applies the Settings auto-save switch and debounce to the service; the
  /// page calls it with every editor-settings bundle it applies, so a change
  /// made in Settings reaches an editor already open. The exit and pause
  /// flushes and the early create write whatever [enabled] says. The
  /// interval is clamped to the slider's range, so a stored value the slider
  /// could never set (an imported `0`) cannot write on every keystroke.
  void configureAutoSave({
    required bool enabled,
    required int intervalSeconds,
  }) {
    final seconds = intervalSeconds.clamp(
      SettingsKeys.autoSaveIntervalMinSeconds,
      SettingsKeys.autoSaveIntervalMaxSeconds,
    );
    _autoSave.configure(
      enabled: enabled,
      debounceDelay: Duration(seconds: seconds),
    );
  }

  /// Marks the note dirty for the edits that bypass the text listener — a
  /// checkbox toggled through the tap interceptor, a search-and-replace
  /// applied by the find controller — and arms auto-save so they are
  /// written like any other change.
  void markChanged() {
    if (_savesDisabled) return;
    _setHasChanges(true);
    if (_effectiveNoteId != null) {
      _autoSave.onContentChanged(_title());
    }
  }

  /// Writes now instead of waiting for the debounce; the preview toggle
  /// takes one as a natural checkpoint. [content] lets a caller that has
  /// already read the editor text hand it over instead of paying for a
  /// second read.
  ///
  /// A note that has never been persisted has nothing to force: it is
  /// created through [saveOnLifecyclePause] / [saveBeforeExit] instead.
  Future<void> forceSave({String? content}) async {
    if (_savesDisabled || _effectiveNoteId == null) return;
    await _autoSave.forceSave(title: _title(), content: content);
  }

  /// The OS is about to suspend or kill the app. An existing note forces
  /// a save; a brand-new one is created on the spot so the text survives
  /// a process death. Fire-and-forget by design: the lifecycle callback
  /// is synchronous and the platform will not wait for us.
  void saveOnLifecyclePause() {
    if (_savesDisabled) return;
    if (_effectiveNoteId != null) {
      // The pause's own write is the next one to start: one in flight now
      // finishes first, and auto-save starts no other while this one runs.
      if (_pauses++ == 0) _pauseFirstWrite = _writes + 1;
      unawaited(forceSave().whenComplete(() => _pauses--));
    } else {
      _startCreateNewNoteEarly();
    }
  }

  /// Writes everything and completes once the database holds it: an edited
  /// note's update, a brand-new note's create, and whatever was typed after
  /// that create went out. For a caller that ends the process, or lets go of
  /// the page, as soon as this returns.
  ///
  /// Its writes pass the holds a pause's pass, for the same reason: there
  /// may be no later write. Those it starts after
  /// [AppConstants.unsavedWorkFlushLimit] are ordinary ones again. A write
  /// that fails leaves the text unsaved: [hasChanges] stays up, and for a
  /// note that exists [saveStatus] says so too. A note whose create failed has
  /// no status yet — auto-save tracks nothing before there is a row — and is
  /// created by the next keystroke, pause or flush.
  Future<void> flushToStorage() async {
    if (_savesDisabled || _disposed) return;
    if (_pauses++ == 0) _pauseFirstWrite = _writes + 1;
    // Its caller waits no longer than this ([UnsavedWorkRegistry.flushAll]).
    // A window that only hid leaves the app running, and behind a create that
    // stalls every later write would pass the holds as if it were the last.
    // A stalled update needs no limit: auto-save starts none beside it.
    final waitedFor = Timer(
      AppConstants.unsavedWorkFlushLimit,
      () => _pauses--,
    );
    try {
      await _storeNewNote();
      for (var round = 0; round < _flushRounds; round++) {
        if (_disposed) return;
        final title = _title();
        final content = _content();
        await forceSave();
        if (_disposed || (_title() == title && _content() == content)) return;
      }
    } finally {
      if (waitedFor.isActive) {
        waitedFor.cancel();
        _pauses--;
      }
    }
  }

  /// How often [flushToStorage] writes again because someone typed while its
  /// write was in flight. Bounded: a quit must not wait for a pause in the
  /// typing.
  static const int _flushRounds = 3;

  /// Completes once a note that has no id yet is stored and adopted, or could
  /// not be stored: a create already out is waited for, and one that fails is
  /// followed by one more.
  Future<void> _storeNewNote() async {
    if (_effectiveNoteId == null && _isCreatingNewNote) {
      // One that was already running and fails is not this call's attempt:
      // the one below is.
      try {
        await _pendingCreate;
      } catch (e) {
        debugPrint('[NoteSaveCoordinator] create not dispatched: $e');
      }
      await _createStored;
    }
    if (_effectiveNoteId == null) {
      _startCreateNewNoteEarly();
      await _pendingCreate;
      // The page adopts the id from the state the bloc emits before it
      // completes this, so the save that follows runs under it.
      await _createStored;
    }
  }

  /// Writes everything now and completes once the database has it: an
  /// existing note's text, or a brand-new note's create and then what was
  /// typed since it went out — for a menu row that hands the stored note to
  /// another layer (move, share), and behind [saveBeforeExit]. An empty new
  /// note is deliberately not created — opening the editor and backing out
  /// must not litter the folder.
  Future<void> flush() async {
    if (_savesDisabled) return;
    if (_effectiveNoteId == null) await _storeNewNote();
    if (!_disposed) await forceSave();
  }

  /// [flush] for a person who asked for it, whatever was tried before. False
  /// where the text could not be written. One that is held until a synced change
  /// is filed, or refused by a deleted note's row, is on its way elsewhere.
  Future<bool> saveOnRequest() async {
    _autoSave.restartRetries();
    try {
      await flush();
    } catch (e) {
      debugPrint('[NoteSaveCoordinator] save on request failed: $e');
    }
    return isWritten || !writeFailed;
  }

  /// The exit [saveBeforeExit] flushed for did not happen — the page is
  /// still showing, and its writes are ordinary ones again.
  void exitAborted() => _exiting = false;

  /// The user is leaving the page: its text goes out now, marked as the
  /// exit's own (see [_beforeWrite]) until the page is gone or [exitAborted]
  /// reports it stayed.
  ///
  /// An existing note is stored when this completes. A brand-new one has its
  /// create sent off and no more; [flush] after this waits for it to land.
  Future<void> saveBeforeExit() async {
    if (_savesDisabled) return;
    _exiting = true;
    if (_effectiveNoteId != null) {
      await forceSave();
      return;
    }
    if (_isCreatingNewNote) {
      // A create is already running, possibly still inside its title
      // lookup. The caller is holding the pop, so wait for it rather than
      // returning and letting `dispose` drop the dispatch.
      await _pendingCreate;
      return;
    }
    final title = _title().trim();
    if (title.isEmpty && _content().trim().isEmpty) return;
    // Awaited, unlike the fire-and-forget lifecycle path: the caller is
    // holding the pop, and the title lookup inside would otherwise finish
    // after this object is disposed and drop the create.
    // Remembered as well, so a quit landing meanwhile joins it.
    await (_pendingCreate = _createNewNoteEarly());
  }

  /// Stops every write this coordinator could still make, and cancels the
  /// ones already scheduled.
  ///
  /// Deleting the note from the editor calls this *before* dispatching the
  /// delete: a debounced auto-save landing afterwards would write into a
  /// soft-deleted row, and the early create of a note that has never been
  /// persisted would put it back. One-way on purpose — the page it belongs
  /// to is on its way out.
  void disableSaves() {
    if (_savesDisabled) return;
    _savesDisabled = true;
    _autoSave.stopTracking();
    _setHasChanges(false);
  }

  /// Whether [disableSaves] has run.
  bool get isOff => _savesDisabled;

  /// The database this note lives in was replaced by another under the page:
  /// nothing is written until [regainStore], and unlike after [disableSaves]
  /// nothing reads as saved either. [saveStatus] stays on the error, and what
  /// is typed stays unwritten.
  void loseStore() {
    _storeLost = true;
    _relaySaveStatus();
  }

  /// The database of [loseStore] is open again: what was held for it is
  /// written, whatever the auto-save switch says, for no timer of it is left
  /// that would. A turn later: the repositories turn to the database once the
  /// notice this is called from is over.
  void regainStore() {
    if (!_storeLost) return;
    _storeLost = false;
    _relaySaveStatus();
    scheduleMicrotask(() async {
      try {
        if (!_disposed) await flush();
      } catch (e) {
        debugPrint('[NoteSaveCoordinator] not written on the way back: $e');
      }
    });
  }

  SaveStatus get _shownStatus =>
      _storeLost ? SaveStatus.error : _autoSave.saveStatusNotifier.value;

  /// What a page about to be disposed still holds unwritten, for a writer
  /// that outlives it; null when nothing is, as after an exit that wrote it
  /// all. Read before [dispose], while the controllers still answer.
  UnwrittenNote? takeUnwritten() {
    if (isWritten) return null;
    final title = _title();
    final content = _content();
    final wasStored = !_autoSave.mustWrite(content);
    return (
      title: title,
      content: content,
      isWriting: _autoSave.inFlightSave != null,
      settled: () => _settled(title, content, wasStored: wasStored),
    );
  }

  /// Waits for the writes still out — a save, a create — and says where
  /// [title] and [content] belong, which of them those writes left behind, and
  /// what text the row holds if nobody but this page has written it.
  Future<LateNoteTarget> _settled(
    String title,
    String content, {
    required bool wasStored,
  }) async {
    while (_autoSave.inFlightSave != null) {
      await _autoSave.inFlightSave;
    }
    if (_effectiveNoteId case final id?) {
      final isStored = !_autoSave.mustWrite(content);
      return (
        noteId: id,
        title: !_autoSave.isSavedTitle(title),
        body: !isStored,
        landedLate: isStored && !wasStored,
        untold: false,
        isBaseline: _autoSave.isSavedContent,
      );
    }
    try {
      await _pendingCreate;
    } catch (e) {
      debugPrint('[NoteSaveCoordinator] create not dispatched: $e');
    }
    await _createStored;
    return (
      noteId: _createdId,
      title: title != _createdTitle,
      body: content != _createdContent,
      // No list had that note to open it from.
      landedLate: false,
      untold: false,
      isBaseline: (content) => content == _createdContent,
    );
  }

  void dispose() {
    _disposed = true;
    _autoSave.saveStatusNotifier.removeListener(_relaySaveStatus);
    _autoSave.dispose();
    _hasChanges.dispose();
    _saveStatus.dispose();
  }

  /// Off once [disableSaves] ran: tracking arms auto-save's interval and
  /// hands it the editor's text, and either is a write waiting to happen.
  void _track() {
    if (_effectiveNoteId == null || _savesDisabled) return;
    _autoSave.startTracking(_title(), _content(), contentProvider: _content);
  }

  /// The auto-save write. The title is validated against sibling notes
  /// *before* dispatching: a colliding title still saves the content (the
  /// user never loses keystrokes) but keeps [originalTitle] and warns
  /// once, mirroring the rename dialog instead of raising a snackbar per
  /// save.
  Future<void> _save(String? title, String? content) async {
    final write = ++_writes;
    _wentOutWithBody = false;
    final renames = _renames;
    final leaving = _exiting || (_pauses > 0 && write >= _pauseFirstWrite);
    // Before the id is read: a write the page held while it moved the note
    // to a new id ([retarget]) has to land on that id.
    final gate = _beforeWrite?.call(leaving: leaving);
    final mayWrite = gate is Future<bool> ? await gate : (gate ?? true);
    if (!mayWrite) {
      throw const SaveHeld('held until the synced change is handled');
    }

    final noteId = _effectiveNoteId;
    if (noteId == null || _savesDisabled) return;
    if (_storeLost) throw const SaveRefused('its database is not open');

    var titleToSave = renames == _renames ? title : null;
    final trimmed = titleToSave?.trim() ?? '';
    if (trimmed.isEmpty ||
        trimmed.toLowerCase() == (originalTitle?.trim().toLowerCase() ?? '')) {
      // Nothing to collide with, so this counts as a non-colliding title
      // and re-arms the warning: clearing the field and retyping the same
      // taken title has to be reported again.
      _warnedDuplicateTitle = false;
    } else {
      final exists = await _titleExists(title: trimmed, excludeId: noteId);
      if (renames != _renames) {
        titleToSave = null;
      } else if (exists) {
        titleToSave = _originalTitle ?? '';
        if (!_warnedDuplicateTitle && !_disposed) {
          _warnedDuplicateTitle = true;
          _onDuplicateTitle(trimmed);
        }
      } else {
        // A unique title re-arms the warning so a later collision is
        // reported again.
        _warnedDuplicateTitle = false;
      }
    }
    // Its title gave way to a rename while it waited, and it carried no body.
    if (titleToSave == null && content == null) return;

    final completer = Completer<void>();
    // Held and not done: read as written, the text would be lost to
    // [takeUnwritten]'s writer, which waits for this very save.
    if (_disposed) throw const SaveHeld('the page is gone');
    // The hold and the title lookup above are behind us: from here on, a body
    // the page adopts is newer than the one this write carries (R1).
    _autoSave.writeIssued();
    final bodyWrite = content == null ? null : ++_bodyWrites;
    _wentOutWithBody = content != null;
    _titleOut = titleToSave;
    _dispatch(
      UpdateOptimizedNote(
        noteId: noteId,
        title: titleToSave,
        content: content,
        current: _current?.call(),
        completer: completer,
      ),
    );
    try {
      await completer.future;
      _refusedNoteId = null;
      if (bodyWrite != null) {
        _landedBodyWrite = bodyWrite;
        _bodyLandings++;
      }
    } on NoteWriteRefusedException catch (refused) {
      // The row is a tombstone — a delete merged from another device under
      // the open editor. Reported as a refusal, not a failure: the text stays
      // unsaved for the delete handler to keep as a new note, and the retry
      // ladder would spend all three rungs on the same tombstone behind an
      // error dot (A6 review R115).
      _refusedNoteId = noteId;
      if (leaving && !_disposed && !_savesDisabled) {
        _onLastWriteRefused?.call(noteId);
      }
      throw SaveRefused('$refused');
    } finally {
      _titleOut = null;
    }
  }

  /// Persists a brand-new note as soon as it has any title or content, so
  /// the rest of the session runs on the ordinary update path.
  void _maybeCreateNewNoteEarly() {
    if (_effectiveNoteId != null || _isCreatingNewNote) return;
    if (_title().trim().isNotEmpty || _content().trim().isNotEmpty) {
      _startCreateNewNoteEarly();
    }
  }

  /// Fires an early create without waiting for it, remembering the future
  /// so [saveBeforeExit] can join a create that is still resolving.
  ///
  /// The guard is the point: a lifecycle pause landing mid-create would
  /// otherwise overwrite [_pendingCreate] with an already-complete future,
  /// [saveBeforeExit] would return at once, and the real create — still
  /// inside its title lookup — would find the coordinator disposed and
  /// drop the note.
  void _startCreateNewNoteEarly() {
    if (_effectiveNoteId != null || _isCreatingNewNote) return;
    final pending = _createNewNoteEarly();
    // Whoever joins it hears of a failure. Nobody waits for it here, and the
    // next keystroke or flush creates the note.
    unawaited(
      pending.catchError((Object e, StackTrace st) {
        debugPrint('[NoteSaveCoordinator] create not dispatched: $e\n$st');
      }),
    );
    // `_createNewNoteEarly` raises the in-flight flag synchronously once it
    // commits; an empty note bails out before that, and remembering its
    // finished future would give `saveBeforeExit` nothing to join.
    if (_isCreatingNewNote) _pendingCreate = pending;
  }

  /// Creates the note and switches the coordinator to update mode.
  ///
  /// The same per-folder uniqueness rule as rename and auto-save applies:
  /// a colliding title is dropped (the note is created untitled) rather
  /// than losing the content, and the user is told once — they can rename
  /// from the browser afterwards.
  Future<void> _createNewNoteEarly() async {
    if (_effectiveNoteId != null ||
        _isCreatingNewNote ||
        _savesDisabled ||
        _storeLost) {
      return;
    }
    final title = _title().trim();
    // Trimmed only to decide whether there is anything worth keeping: the
    // text itself is persisted as typed, so an indented first list item
    // does not lose its indent on the very first write.
    final content = _content();
    if (title.isEmpty && content.trim().isEmpty) return;

    // Raised before the title lookup, not after it: every keystroke while
    // that round trip is in flight re-enters this method, and a flag set
    // afterwards would let each of them dispatch its own create — one
    // editor, several notes. The disposed early-returns below leave it
    // raised on purpose; the coordinator is dead and nothing reads it. A
    // lookup or a create that failed lowers it, so the next attempt creates
    // the note instead of leaving it unwritten for the rest of the session.
    _isCreatingNewNote = true;

    var titleToCreate = title;
    if (title.isNotEmpty) {
      final bool exists;
      try {
        exists = await _titleExists(title: title);
      } catch (_) {
        _isCreatingNewNote = false;
        _createFailed = true;
        _pendingCreate = null;
        rethrow;
      }
      if (_disposed) return;
      if (exists) {
        titleToCreate = '';
        // Said once, however many attempts the create takes.
        if (!_warnedDuplicateTitle) {
          _warnedDuplicateTitle = true;
          _onDuplicateTitle(title);
        }
      }
    }

    if (_disposed || _savesDisabled) return;
    _createdTitle = titleToCreate;
    _createdContent = content;
    final stored = _createRequest = Completer<NoteMetadata?>();
    _createFailed = false;
    // Only a failure lowers the flag here. A create that landed is lowered by
    // [noteCreated], with the id: lowering it first would let a second one in.
    _createStored = stored.future.then<void>(
      (note) => _createdId = note?.id,
      onError: (Object _) {
        _isCreatingNewNote = false;
        _createFailed = true;
      },
    );
    _dispatch(
      CreateOptimizedNote(
        folderId: folderId,
        title: titleToCreate,
        content: content,
        completer: stored,
      ),
    );
  }

  /// Publishes the dirty flag, deferring past the current frame when one
  /// is running.
  ///
  /// Change detection fires from inside a controller notification, which
  /// can land mid-build; writing a [ValueNotifier] there would rebuild a
  /// listener during layout. Outside a frame the write is immediate, so
  /// gesture-driven callers ([markChanged]) stay synchronous.
  void _setHasChanges(bool value) {
    if (_disposed || _hasChanges.value == value) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      _hasChanges.value = value;
      return;
    }
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (_disposed || _hasChanges.value == value) return;
      _hasChanges.value = value;
    });
  }

  /// Republishes the service's status on [_saveStatus], under the rule
  /// [_setHasChanges] follows and for the same reason: the same controller
  /// notification that flags the page dirty also turns the status to
  /// `unsaved`, and the app bar's builder is already clean by the time a
  /// notification lands mid-build — marking it dirty there throws.
  ///
  /// The deferred write reads the service again rather than capturing a
  /// value, so a status that moved on within the frame is published once,
  /// as what it ended up being. A frame is asked for as well: a callback
  /// registered from a post-frame callback waits for the *next* frame, and
  /// registering it does not schedule one.
  void _relaySaveStatus() {
    if (_disposed) return;
    if (SchedulerBinding.instance.schedulerPhase == SchedulerPhase.idle) {
      _saveStatus.value = _shownStatus;
      return;
    }
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (_disposed) return;
        _saveStatus.value = _shownStatus;
      })
      ..ensureVisualUpdate();
  }
}
