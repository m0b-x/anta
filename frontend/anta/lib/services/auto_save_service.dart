import 'dart:async';
import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import '../constants/settings_keys.dart';

enum SaveStatus { saved, unsaved, saving, error }

/// Raised by [AutoSaveService.onSave] to refuse a write for now — a
/// deliberate hold, not a failure.
///
/// The note editor holds its writes while a change merged from another
/// device is still being filed (record §3.9, M3/M4). The text stays unsaved
/// and the debounce re-arms, but the status stays `unsaved` and the retry
/// ladder is left for writes that really failed: a run of holds used to show
/// the error dot and burn all three rungs, so a genuine failure afterwards
/// got none (S4b-1 review L8).
class SaveHeld implements Exception {
  const SaveHeld(this.reason);

  final String reason;

  @override
  String toString() => 'SaveHeld: $reason';
}

/// Raised by [AutoSaveService.onSave] when the row itself refuses the write
/// — it is a tombstone, so no write will ever land on it.
///
/// Like [SaveHeld] the text stays unsaved and spends no retry rung, and for
/// the same reason: a refusal is not a failing disk. The debounce is not
/// re-armed either — every rung and every retry would meet the same
/// tombstone, while the editor's delete handler owns the text from here and
/// files it as a new note (A6 review R115).
class SaveRefused implements Exception {
  const SaveRefused(this.reason);

  final String reason;

  @override
  String toString() => 'SaveRefused: $reason';
}

class AutoSaveService {
  final Duration saveInterval;
  final Future<void> Function(String? title, String? content) onSave;
  final void Function(bool hasChanges)? onChangeDetected;

  String _savedTitle = '';
  int _savedContentHash = 0;
  int _savedContentLength = 0;

  /// The row holds that text no longer ([loseSavedContent]): the editor's is
  /// written once more, changed or not.
  bool _isSavedContentLost = false;
  bool _hasPendingChanges = false;

  /// Bumped by [adoptSavedContent] and [loseSavedContent]. A write compares it
  /// against [_writeBaseline] when it lands and leaves the baseline alone when
  /// it moved meanwhile: the body a sync merge adopted while the row was being
  /// written is what the row holds, and stamping the written text over it
  /// would read the page clean over text the row does not have (S4b-1
  /// review R1).
  int _baselineGeneration = 0;

  /// [_baselineGeneration] as it stood when the write in flight went out —
  /// see [writeIssued].
  int _writeBaseline = 0;

  /// The same for the title, bumped by [adoptTitle].
  int _titleGeneration = 0;

  String Function()? _contentProvider;
  String _latestTitle = '';

  Timer? _debounceTimer;
  Timer? _intervalTimer;

  /// Between [startTracking] and [stopTracking]. Kept apart from the timers
  /// because a disabled service tracks with neither armed, and a hold must
  /// still re-arm its debounce there (see [_rearmDebounce]).
  bool _tracking = false;
  bool _isSaving = false;
  bool _disposed = false;
  Completer<void>? _inFlightSave;

  final ValueNotifier<SaveStatus> saveStatusNotifier = ValueNotifier(
    SaveStatus.saved,
  );

  static const int _maxRetries = 3;
  static const Duration _initialRetryDelay = Duration(seconds: 2);
  Timer? _retryTimer;
  int _retryCount = 0;

  AutoSaveService({
    required this.onSave,
    this.onChangeDetected,
    this.saveInterval = AppConstants.autoSaveInterval,
    Duration debounceDelay = const Duration(
      seconds: SettingsKeys.defaultAutoSaveInterval,
    ),
    bool enabled = true,
  }) : _debounceDelay = debounceDelay,
       _enabled = enabled {
    _live.add(this);
  }

  /// How long after the last change the debounced write runs — the
  /// Settings slider's value once the editor applies it through [configure].
  Duration get debounceDelay => _debounceDelay;
  Duration _debounceDelay;

  /// The Settings switch: off, nothing is written on a timer — no debounce,
  /// no periodic sweep — and the text stays honestly `unsaved` until a
  /// [forceSave] (the exit and lifecycle-pause flushes) writes it. Holds,
  /// refusals and the retry ladder behave as they do when on (record D23).
  bool get enabled => _enabled;
  bool _enabled;

  /// Applies the auto-save settings to a service that may already be
  /// tracking, so a change made in Settings behind an open editor takes
  /// effect without reopening the note.
  ///
  /// Turning it off cancels the debounce and the sweep; turning it on, or
  /// changing the delay, arms the sweep again and gives text already pending
  /// a debounce of the new length at once — otherwise it would wait for the
  /// next keystroke. Changing only the delay while off leaves the timers
  /// alone: the one armed then is a held or partial flush's recovery
  /// ([_rearmDebounce]), not a timed save. Applying the values it already
  /// has is a no-op, so a reload that changed nothing keeps a running
  /// debounce's deadline.
  void configure({required bool enabled, required Duration debounceDelay}) {
    if (_disposed) return;
    if (enabled == _enabled && debounceDelay == _debounceDelay) return;
    final wasEnabled = _enabled;
    _enabled = enabled;
    _debounceDelay = debounceDelay;
    if (!_tracking) return;
    if (!enabled) {
      if (!wasEnabled) return;
      _debounceTimer?.cancel();
      _intervalTimer?.cancel();
      _debounceTimer = null;
      _intervalTimer = null;
      return;
    }
    _intervalTimer ??= Timer.periodic(saveInterval, (_) {
      _checkAndSave();
    });
    if (_hasPendingChanges) _armDebounce();
  }

  /// Every instance not yet disposed, for [hasAnyPendingChanges].
  static final Set<AutoSaveService> _live = {};

  /// Whether any open editor holds text it has not written yet. The body
  /// search index pauses its backfill on this rather than queue pages in
  /// front of that save; nothing on the save path reads it.
  static bool hasAnyPendingChanges() =>
      _live.any((service) => service._hasPendingChanges);

  void startTracking(
    String title,
    String content, {
    required String Function() contentProvider,
  }) {
    if (_disposed) return;
    stopTracking();

    _savedTitle = title;
    _savedContentHash = content.hashCode;
    _savedContentLength = content.length;
    _isSavedContentLost = false;
    _contentProvider = contentProvider;
    _latestTitle = title;
    _hasPendingChanges = false;
    // A fresh baseline has nothing unsaved. Loading a note reads as an edit
    // until the caller re-baselines on it, and nothing else clears the
    // `unsaved` that leaves behind until the next real save. A write still
    // in flight reports its own outcome when it lands.
    if (!_isSaving) _updateStatus(SaveStatus.saved);

    _tracking = true;
    if (!_enabled) return;
    _intervalTimer = Timer.periodic(saveInterval, (_) {
      _checkAndSave();
    });
  }

  void stopTracking() {
    _tracking = false;
    _debounceTimer?.cancel();
    _intervalTimer?.cancel();
    _retryTimer?.cancel();
    _debounceTimer = null;
    _intervalTimer = null;
    _retryTimer = null;
    _retryCount = 0;
  }

  void onContentChanged(String currentTitle) {
    if (_disposed) return;
    _latestTitle = currentTitle;
    _hasPendingChanges = true;
    _updateStatus(SaveStatus.unsaved);
    onChangeDetected?.call(true);

    if (_enabled) _armDebounce();
  }

  /// Times a fresh [debounceDelay] from now, dropping any deadline before it.
  void _armDebounce() {
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDelay, () async {
      await _checkAndSave();
    });
  }

  Future<void> _checkAndSave() async {
    if (!_hasPendingChanges) return;

    final currentContent = _contentProvider?.call();
    if (currentContent == null) return;

    await _performSave(_latestTitle, currentContent);
  }

  Future<void> _performSave(String currentTitle, String currentContent) async {
    if (_isSaving || _disposed) return;

    final titleChanged = currentTitle != _savedTitle;
    final contentChanged = mustWrite(currentContent);

    if (!titleChanged && !contentChanged) {
      _hasPendingChanges = false;
      _updateStatus(SaveStatus.saved);
      onChangeDetected?.call(false);
      return;
    }

    _isSaving = true;
    _inFlightSave = Completer<void>();
    _updateStatus(SaveStatus.saving);
    _writeBaseline = _baselineGeneration;
    final titleBaseline = _titleGeneration;

    try {
      await onSave(
        titleChanged ? currentTitle : null,
        contentChanged ? currentContent : null,
      );

      // Only what the write carried becomes the baseline: a title-only write
      // must not stamp the body it read as saved, since a sync merge may
      // have adopted a newer one while the write was held (record §3.9, M6).
      // Nor may a body write, when a merge adopted a body of its own during
      // the await: that body is the one the row holds now (R1).
      final adopted = _baselineGeneration != _writeBaseline;
      if (titleChanged && titleBaseline == _titleGeneration) {
        _savedTitle = currentTitle;
      }
      if (contentChanged && !adopted) {
        _savedContentHash = currentContent.hashCode;
        _savedContentLength = currentContent.length;
        _isSavedContentLost = false;
      }
      _retryCount = 0;
      _retryTimer?.cancel();

      // A write can wait a long time — the page holds it while a synced
      // change is filed — and keystrokes made meanwhile were dropped by the
      // `_isSaving` guard. Reading the page clean over them would let the
      // next reload wipe them (S4b-1 review H1), so they stay pending. So
      // does the text of a body write whose baseline moved: what it wrote is
      // no longer what the row holds.
      final live = _contentProvider?.call();
      if ((contentChanged && adopted) ||
          _latestTitle != _savedTitle ||
          (live != null && mustWrite(live))) {
        _hasPendingChanges = true;
        _updateStatus(SaveStatus.unsaved);
        onChangeDetected?.call(true);
        _rearmDebounce();
      } else {
        _hasPendingChanges = false;
        _updateStatus(SaveStatus.saved);
        onChangeDetected?.call(false);
      }
    } on SaveHeld catch (held) {
      debugPrint('[AutoSaveService] Save held: $held');
      _hasPendingChanges = true;
      _updateStatus(SaveStatus.unsaved);
      onChangeDetected?.call(true);
      _rearmDebounce();
    } on SaveRefused catch (refused) {
      debugPrint('[AutoSaveService] Save refused: $refused');
      _hasPendingChanges = true;
      _updateStatus(SaveStatus.unsaved);
      onChangeDetected?.call(true);
    } catch (e, stackTrace) {
      debugPrint('[AutoSaveService] Save failed: $e');
      debugPrintStack(stackTrace: stackTrace, maxFrames: 5);

      _updateStatus(SaveStatus.error);
      // The flag is still up — the write cleared it only on its way out — and
      // saying so keeps the page's own indicator with the status (R15).
      onChangeDetected?.call(true);
      _scheduleRetry();
    } finally {
      _isSaving = false;
      _inFlightSave?.complete();
      _inFlightSave = null;
    }
  }

  /// Arms the debounce for text a write left unsaved.
  ///
  /// A deadline a keystroke already armed is kept: cancelling it and timing
  /// a fresh [debounceDelay] from here would make that keystroke wait up to
  /// twice its own debounce (R14). Only while tracking — a stopped service
  /// (saves disabled for a delete) writes nothing, and re-arming would loop.
  /// A tracking service with auto-save off re-arms too: this is the hold's
  /// and the leftover keystrokes' recovery after a flush, not a timed save,
  /// and dropping it would leave a held pause flush (or preview toggle,
  /// `didPushNext`) unwritten. An exit flush needs none — the page disposes
  /// on leaving, and [dispose] cancels this timer.
  void _rearmDebounce() {
    if (_disposed || !_tracking) return;
    if (_debounceTimer?.isActive ?? false) return;
    _debounceTimer = Timer(_debounceDelay, () async {
      await _checkAndSave();
    });
  }

  /// Has the next write that fails be tried again as the first one is. For a
  /// save its user asked for: each one that failed would else use up one of the
  /// retries, and with auto-save off nothing writes the text after the last.
  void restartRetries() => _retryCount = 0;

  void _scheduleRetry() {
    if (_retryCount >= _maxRetries) {
      debugPrint('[AutoSaveService] Max retries ($_maxRetries) reached.');
      return;
    }

    final delay = _initialRetryDelay * (1 << _retryCount);
    _retryCount++;

    _retryTimer?.cancel();
    _retryTimer = Timer(delay, () async {
      await _checkAndSave();
    });
  }

  /// Writes now, after any write in flight. [title] and [content] are what
  /// the caller read at its call; a save that had to wait writes the text as
  /// it stands after the wait instead, since the older one would land over
  /// what another save wrote meanwhile.
  Future<void> forceSave({String? title, String? content}) async {
    _debounceTimer?.cancel();
    // Taken before the wait, so a title edited during it replaces this one.
    if (title != null) _latestTitle = title;
    var waited = false;
    // Wait for any in-progress save to finish before forcing our own,
    // otherwise _performSave's _isSaving guard would silently drop this. Asked
    // again after each wait: of two forced saves waiting on one write, the
    // first starts the next one, and the second would be dropped over it —
    // and tell a quit the text is stored while it is still being written.
    while (_isSaving) {
      waited = true;
      await _inFlightSave?.future;
    }
    // Both values are resolved *after* that wait: anything typed while the
    // earlier write was in flight has to land in this save, and reading
    // them first would stamp it as already saved and lose it.
    final saveContent = waited || content == null
        ? _contentProvider?.call() ?? content
        : content;
    if (saveContent == null) return;
    await _performSave(_latestTitle, saveContent);
  }

  bool get hasPendingChanges => _hasPendingChanges;

  /// Completes when the write in flight is over, landed or not; null while
  /// there is none. It outlives [dispose], which stops no write already out.
  Future<void>? get inFlightSave => _inFlightSave?.future;

  /// Whether [title] is the title last loaded or written.
  bool isSavedTitle(String title) => title == _savedTitle;

  /// Whether [content] is the text last loaded or written — the baseline a
  /// sync merge is judged against: a merged body equal to it is a remote
  /// move, rename or re-save that left the text alone (record §3.9, H1).
  bool isSavedContent(String content) =>
      content.length == _savedContentLength &&
      content.hashCode == _savedContentHash;

  /// Whether [content], the editor's, has yet to get into the row: another text
  /// was last loaded or written, or that one is there no longer
  /// ([loseSavedContent]).
  bool mustWrite(String content) =>
      _isSavedContentLost || !isSavedContent(content);

  /// [isSavedContent] as it answers now, whatever is saved later.
  bool Function(String content) get savedContentNow {
    final length = _savedContentLength;
    final hash = _savedContentHash;
    return (content) => content.length == length && content.hashCode == hash;
  }

  /// The write [onSave] was asked for is going out now.
  ///
  /// Everything [onSave] does before this — a hold the page kept the write
  /// in while it filed a synced change, a title lookup — happened before the
  /// row was touched, so a baseline adopted there is older than what this
  /// write is about to land. Only an adoption from here on owns the row (R1).
  void writeIssued() {
    if (_isSaving) _writeBaseline = _baselineGeneration;
  }

  /// Makes [content] the baseline without touching the title's or the
  /// pending flag: the row now holds it (a sync merge wrote it), so the next
  /// save must compare the editor's text against it, not against the text it
  /// replaced.
  void adoptSavedContent(String content) {
    _savedContentHash = content.hashCode;
    _savedContentLength = content.length;
    _isSavedContentLost = false;
    _baselineGeneration++;
  }

  /// A sync merge went over the text the row held, and which one it brought is
  /// not known yet. A write still out may have landed before it, so what that
  /// one carried is not taken for saved either. The baseline stays: it is the
  /// text the editor's is based on.
  void loseSavedContent() {
    _isSavedContentLost = true;
    _baselineGeneration++;
  }

  /// Makes [title] the saved one without touching the one to save, as
  /// [adoptSavedContent] does for the text: the row was read to hold it under
  /// another typed since.
  void adoptSavedTitle(String title) => _savedTitle = title;

  /// The note was given [title] by another hand than this service's: it is
  /// the title to save from now on, and the saved one, so that nothing is
  /// written for it. A body still pending stays so, on the deadline it has; a
  /// title that was pending alone leaves nothing to write.
  ///
  /// [isStored] is false while a write that carries an older title is out and
  /// will land over this one. That one is taken for saved as ever then, and
  /// [title] is written once more behind it.
  void adoptTitle(String title, {required bool isStored}) {
    if (_disposed) return;
    _savedTitle = title;
    _latestTitle = title;
    if (isStored) _titleGeneration++;
    if (!_hasPendingChanges || _isSaving) return;
    final content = _contentProvider?.call();
    if (content == null || mustWrite(content)) return;
    _debounceTimer?.cancel();
    _retryTimer?.cancel();
    _retryCount = 0;
    _hasPendingChanges = false;
    _updateStatus(SaveStatus.saved);
    onChangeDetected?.call(false);
  }

  void _updateStatus(SaveStatus status) {
    if (_disposed) return;
    if (saveStatusNotifier.value != status) {
      saveStatusNotifier.value = status;
    }
  }

  void dispose() {
    _disposed = true;
    _live.remove(this);
    _retryTimer?.cancel();
    _debounceTimer?.cancel();
    _intervalTimer?.cancel();
    saveStatusNotifier.dispose();
  }
}
