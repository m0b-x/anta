import 'dart:async';

import 'package:flutter/widgets.dart';

import '../constants/app_constants.dart';
import '../database/database_lifecycle.dart';
import '../models/item_label.dart';
import '../models/note_change.dart';
import '../models/note_metadata.dart';
import '../utils/line_endings.dart';
import '../utils/text_fit.dart';
import 'duplicate_name_exception.dart';
import 'folder_storage_service.dart';
import 'note_storage_service.dart';
import 'sync/open_note_registry.dart';
import 'unsaved_work_registry.dart';

/// Where the text of a page that is gone belongs, once the writes the page
/// still had out are over.
typedef LateNoteTarget = ({
  /// Its note, null when none was ever stored.
  String? noteId,

  /// Which of title and body that note does not hold yet.
  bool title,
  bool body,

  /// Whether the body landed only once the page was gone: an editor that had
  /// the note open again by then may show what was there before it.
  bool landedLate,

  /// Whether that note is a new one the page made for the text and was gone
  /// before it could say so.
  bool untold,

  /// Whether [content] is the text the page's own was based on: as it last
  /// loaded it, saved it, or took it over from another device.
  bool Function(String content) isBaseline,
});

/// What a note page still held unwritten in the moment it was disposed.
typedef UnwrittenNote = ({
  String title,
  String content,

  /// Whether a write of the page's is still out. It goes over whatever the note
  /// holds by then.
  bool isWriting,

  /// Waits for the writes the page still had out.
  Future<LateNoteTarget> Function() settled,
});

/// A text that is to be a note of its own.
typedef KeptNote = ({
  String folderId,

  /// The title of the first try, the second and so on: a folder holds a title
  /// once.
  String Function(int copy) title,
  String content,
  ItemLabel label,
});

/// What a page that is gone knew of a merge into its note.
typedef LateMerge = ({
  String noteId,

  /// The text the page had last.
  String held,

  /// Whether the merge left the losing text to the page (`OpenNoteRegistry`).
  /// Then what it wrote over may be [held], stored nowhere else.
  bool claimed,

  /// Makes a text a note of its own beside the merged one.
  KeptNote Function(NoteChange change, String text) copy,

  /// Whether [held] has become a note of its own, by the page's last filing or
  /// by [LateNoteWriter.write]; null where nobody could have made it one.
  Future<bool>? keptBeside,

  /// Called once [held] has become a note here.
  VoidCallback? onKept,
});

/// Writes the text of a note whose page went before it was written: a seat
/// taken away without its guard being asked, a route removed without a pop,
/// an exit whose write failed.
///
/// The app's and not a page's, since it outlives the page and its bloc; so it
/// writes through the storage service. Nobody is left to notice a conflict, so
/// it never writes a text over one it cannot prove the page's own was based
/// on, nor under an open editor: such a text becomes a new note, where a
/// duplicate is the lesser harm. A title is no text: it goes to its note alone,
/// or nowhere.
///
/// What is handed over belongs to one database, the page's. It is written there
/// and nowhere else: kept while that one is closed, or another is open, and
/// tried again once it is back. Only a database that is deleted takes with it
/// what is held for it.
///
/// Each text is held until it has landed. A try that failed is followed by
/// [retryDelays], then by one whenever the app goes to the background or comes
/// back and at every flush of the [UnsavedWorkRegistry], which counts it as
/// unwritten meanwhile. A note that cannot be read by the last of these delays
/// is taken for one that is gone, and for one that may have held any text of
/// its page's: a text that waited on might never land.
class LateNoteWriter {
  LateNoteWriter({
    required NoteStorageService notes,
    required FolderStorageService folders,
    required UnsavedWorkRegistry unsavedWork,
  }) : _notes = notes,
       _folders = folders,
       _unsavedWork = unsavedWork;

  final NoteStorageService _notes;
  final FolderStorageService _folders;
  final UnsavedWorkRegistry _unsavedWork;

  /// Auto-save's own ladder: a disk that is full or locked for a moment.
  static const List<Duration> retryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
  ];

  final Set<_LateWork> _held = {};
  AppLifecycleListener? _lifecycle;

  /// What [awaitMerge] listens for in the database that is open, by note.
  final Map<String, _AwaitedMerges> _awaited = {};

  /// Starts at once, where [database] is the one that is open
  /// (`DatabaseLifecycle.identity`; the page's, null for the one open now): the
  /// page that hands [note] over, from its `dispose`, is gone. [noteId] is its
  /// note's, null for one whose create has not answered. [folderId] is
  /// where a note that was never stored goes, or the nearest folder above it
  /// that is still there. [onKept] is called once the text of one that was
  /// stored has become a new note, and the answer is whether it did: given once
  /// the text has landed, or before that where there is none to become one.
  Future<bool> write(
    UnwrittenNote note, {
    required String folderId,
    String? noteId,
    VoidCallback? onKept,
    int? database,
  }) {
    final text = _LateText(
      _notes,
      _folders,
      database ?? DatabaseLifecycle.identity.value,
      note,
      noteId,
      folderId,
      onKept,
    );
    if (note.isWriting) _passOverEarlier(text);
    _hold(text);
    return text.keptBeside.future;
  }

  /// The page [later] is of was opened after another of the same note had gone,
  /// and shows none of what that one had yet to land.
  void _passOverEarlier(_LateText later) {
    if (later.noteId == null) return;
    for (final earlier in _held.whereType<_LateText>()) {
      if (earlier.database == later.database &&
          earlier.noteId == later.noteId) {
        earlier.isPassedOver = true;
      }
    }
  }

  /// Files whichever text the merge announced by [change] left out of the note
  /// ([_LateMerge]). [arrived] is the other device's, null for one the page had
  /// shown; [filed] waits for the page's own filing of it and says whether that
  /// landed; [overwritten] is asked once the page's writes are over, with the
  /// text the note holds by then, whether one of the page's went over
  /// [arrived], whichever of them that was.
  void fileMerge(
    LateMerge merge,
    NoteChange change, {
    required String? arrived,
    Future<bool> Function()? filed,
    bool Function(String? body)? overwritten,
    int? database,
  }) => _hold(
    _LateMerge(
      _notes,
      _folders,
      database ?? DatabaseLifecycle.identity.value,
      merge,
      change,
      arrived,
      filed,
      overwritten,
    ),
  );

  /// [fileMerge] for one the page took on (`OpenNoteRegistry`) and went before
  /// it was announced. Until it is, no try is made, but it counts as unwritten
  /// and a flush waits for it, as for the claim of a page that is still up. One
  /// that is released is over: that merge left nothing in the note.
  ///
  /// Not over another database: the announcement does not come there, and what
  /// the note holds once its own is back says which text was left out
  /// ([_settleByRow]). Nor where it [isPast], having come while another one was
  /// open and been heard by nobody.
  ///
  /// A page that may have written its text over a merge it was not asked about,
  /// or has a write out that may yet go over one, hands that over as well:
  /// [until] says when nothing of it can any more. With a claim or without one
  /// every merge is listened for until then, for a write that is slow may have
  /// several under it. [isKnown] is the text the page's own was based on as it
  /// went: a merge that brings it changed something else.
  ///
  /// However many pages of a note go so, a merge is filed once.
  void awaitMerge(
    LateMerge merge, {
    int? database,
    bool isPast = false,
    Future<void>? until,
    bool Function(String? body)? overwritten,
    bool Function(String text)? isKnown,
  }) {
    final now = DatabaseLifecycle.identity.value;
    if (isPast || (database != null && database != now)) {
      return _settleByRow(merge, database ?? now);
    }
    _followDatabase();
    final noteId = merge.noteId;
    final awaited = _awaited[noteId] ??= _AwaitedMerges(
      database: now,
      unsavedWork: _unsavedWork,
      changes: _notes.changes.where((change) => change.noteId == noteId),
      releases: OpenNoteRegistry.released.where((id) => id == noteId),
      onAnnounced: _fileAnnounced,
      onOver: () => _awaited.remove(noteId),
    );
    awaited.add(
      _GonePage(merge, overwritten: overwritten, isKnown: isKnown),
      until: until,
    );
  }

  /// [change] is announced, with [pages] waiting for one. An editor that is
  /// open by now hears of it as well, but not that a text of theirs went over
  /// it.
  void _fileAnnounced(NoteChange change, List<_GonePage> pages) {
    final claims = [
      for (final page in pages)
        if (page.isClaimed) page,
    ];
    final brought = change.remoteContent;
    var arrived = brought == null || pages.any((page) => page.knows(brought))
        ? null
        : brought;
    for (final page in claims.isEmpty ? [pages.last] : claims) {
      final merge = page.merge;
      fileMerge(
        (
          noteId: merge.noteId,
          held: merge.held,
          claimed: page.isClaimed,
          copy: merge.copy,
          keptBeside: _isKeptOf(page, pages),
          onKept: merge.onKept,
        ),
        change,
        arrived: arrived,
        overwritten: (body) => pages.any((page) => page.isUnder(body)),
      );
      arrived = null;
    }
  }

  /// [LateMerge.keptBeside] of [page], and not before the writes of all of
  /// [pages] are over: one that is still out may go over what has arrived.
  Future<bool> _isKeptOf(_GonePage page, List<_GonePage> pages) async {
    for (final other in pages) {
      await other.merge.keptBeside;
    }
    return await page.merge.keptBeside ?? false;
  }

  /// Gives the claim of [awaitMerge] back to a page that has the note open
  /// again and shows [text], the very one it stands for. Whether there was one.
  bool takeBack(String noteId, String text) =>
      _awaited[noteId]?.endClaims(of: text) ?? false;

  /// Whether a text that a page left behind may be in [noteId] by now, with its
  /// write yet to say so. An editor opened before it landed shows none of it.
  bool isLanding(String noteId) => _held.whereType<_LateText>().any(
    (text) => text.isLanding && text.noteId == noteId && !text._isAway,
  );

  /// The merge of [awaitMerge] with nobody to announce it: the page's text is
  /// kept unless the note holds it.
  void _settleByRow(LateMerge merge, int database) => fileMerge(
    merge,
    NoteChange(
      type: NoteChangeType.updated,
      noteId: merge.noteId,
      remote: true,
    ),
    arrived: null,
    database: database,
  );

  void _hold(_LateWork work) {
    if (_held.isEmpty) _watch();
    _held.add(work);
    work.start(_unsavedWork, onLanded: () => _landed(work));
  }

  void _landed(_LateWork work) {
    _held.remove(work);
    if (_held.isEmpty) _unwatch();
  }

  void _watch() {
    _followDatabase();
    void tryAgain() {
      for (final work in _held.toList()) {
        unawaited(work.attempt());
      }
    }

    _lifecycle = AppLifecycleListener(onHide: tryAgain, onShow: tryAgain);
  }

  void _unwatch() {
    _lifecycle?.dispose();
    _lifecycle = null;
  }

  /// Kept from the first text on: the writer lives as long as the app.
  StreamSubscription<int>? _gone;

  void _followDatabase() {
    if (_gone != null) return;
    DatabaseLifecycle.identity.addListener(_onDatabaseReplaced);
    _gone = DatabaseLifecycle.gone.listen(_letGo);
  }

  void _onDatabaseReplaced() {
    for (final awaited in _awaited.values.toList()) {
      for (final page in awaited.pages) {
        // One without a claim left no text of its own to look for.
        if (page.isClaimed) _settleByRow(page.merge, awaited.database);
      }
      awaited.cancel();
    }
    for (final work in _held.toList()) {
      work.followDatabase();
    }
  }

  /// [database] is deleted, and what was typed in it with it.
  void _letGo(int database) {
    final lost = _held.where((work) => work.database == database).toList();
    if (lost.isEmpty) return;
    debugPrint(
      '[LateNoteWriter] database deleted, ${lost.length} unwritten let go',
    );
    for (final work in lost) {
      work.cancel();
      _landed(work);
    }
  }
}

/// A page that went while a merge into its note may still be announced.
class _GonePage {
  _GonePage(this.merge, {this.overwritten, this.isKnown})
    : isClaimed = merge.claimed;

  final LateMerge merge;
  final bool Function(String? body)? overwritten;
  final bool Function(String text)? isKnown;

  /// Whether the merge its claim was made to is still to come.
  bool isClaimed;

  /// Whether a write of the page's may yet go over a merge.
  bool isWriting = false;

  /// Whether a text of the page's is over a merge into the note, which holds
  /// [body].
  bool isUnder(String? body) =>
      (body != null && isSameText(body, merge.held)) ||
      (overwritten?.call(body) ?? false);

  bool knows(String text) => isKnown?.call(text) ?? false;
}

/// The one wait for the merges into a note that pages have gone from: the first
/// page begins it, and it is over with the claim and the writes of the last.
class _AwaitedMerges {
  _AwaitedMerges({
    required this.database,
    required UnsavedWorkRegistry unsavedWork,
    required Stream<NoteChange> changes,
    required Stream<String> releases,
    required void Function(NoteChange change, List<_GonePage> pages)
    onAnnounced,
    required this.onOver,
  }) {
    _release = unsavedWork.registerHolder(
      () => _over.future,
      isWritten: () => false,
    );
    _changes = changes.listen((change) {
      if (!change.remote) return;
      if (change.type != NoteChangeType.updated &&
          change.type != NoteChangeType.deleted) {
        return;
      }
      onAnnounced(change, List.of(pages));
      endClaims();
    });
    _releases = releases.listen((_) => endClaims());
  }

  final int database;
  final VoidCallback onOver;
  final List<_GonePage> pages = [];

  final Completer<void> _over = Completer<void>();
  late final VoidCallback _release;
  late final StreamSubscription<NoteChange> _changes;
  late final StreamSubscription<String> _releases;

  void add(_GonePage page, {Future<void>? until}) {
    pages.add(page);
    if (until == null) return;
    page.isWriting = true;
    unawaited(
      until.then((_) {
        page.isWriting = false;
        _endIfOver();
      }),
    );
  }

  /// Ends the claims, or those alone that stand for the text [of]; whether
  /// there was one. A write of the page's that is out is none.
  bool endClaims({String? of}) {
    var hasEnded = false;
    for (final page in pages) {
      if (!page.isClaimed) continue;
      if (of != null && !isSameText(page.merge.held, of)) continue;
      page.isClaimed = false;
      hasEnded = true;
    }
    _endIfOver();
    return hasEnded;
  }

  void _endIfOver() {
    pages.removeWhere((page) => !page.isClaimed && !page.isWriting);
    if (pages.isEmpty) cancel();
  }

  /// Whoever holds the text from here on is registered by now, before the flush
  /// that waits here goes on, and is waited for in its turn.
  void cancel() {
    if (_over.isCompleted) return;
    onOver();
    _release();
    _over.complete();
    unawaited(_changes.cancel());
    unawaited(_releases.cancel());
  }
}

/// One text on its way to the database, tried until it is there.
abstract class _LateWork {
  _LateWork(this.notes, this.folders, this.database);

  final NoteStorageService notes;
  final FolderStorageService folders;

  /// The one the text belongs to, by its `DatabaseLifecycle.identity`.
  final int database;

  bool get _isAway => database != DatabaseLifecycle.identity.value;

  /// How many of [LateNoteWriter.retryDelays] are over.
  int _retries = 0;
  Timer? _retry;
  Future<void>? _running;
  bool _cancelled = false;

  /// Whether another database was open at any time since the try under way
  /// began: what it has read may be that one's.
  bool _wasAway = false;

  /// Whether the try under way has given the note up as one that cannot be
  /// read: what it holds, or if it is there at all, is not known then.
  bool isUnread = false;

  /// Whether any try so far has failed to read the note. One that is gone by
  /// the time it can be read was there all the while, and nobody has seen what
  /// it held.
  bool hasFailedToRead = false;
  late final VoidCallback _release;
  late final VoidCallback _onLanded;

  void start(
    UnsavedWorkRegistry unsavedWork, {
    required VoidCallback onLanded,
  }) {
    _onLanded = onLanded;
    // Registered no longer than it is unwritten.
    _release = unsavedWork.registerHolder(attempt, isWritten: () => false);
    unawaited(attempt());
  }

  void cancel() {
    _cancelled = true;
    _retry?.cancel();
    _release();
  }

  /// Another database has opened: a text that is not its own waits, with no
  /// timer, and one that is has its tries all over again.
  void followDatabase() {
    _retry?.cancel();
    if (_isAway) {
      _wasAway = true;
      return;
    }
    _retries = 0;
    // The repositories turn to it once this notice is over.
    scheduleMicrotask(() => unawaited(attempt()));
  }

  /// Joins a try under way, and never throws: a text that did not land is
  /// still held.
  Future<void> attempt() async {
    if (_cancelled || _isAway) return;
    return _running ??= _run().whenComplete(() => _running = null);
  }

  Future<void> _run() async {
    _wasAway = isUnread = false;
    try {
      await write();
    } catch (e, st) {
      if (_cancelled || _isAway) return;
      debugPrint('[LateNoteWriter] not written: $e\n$st');
      _tryLater();
      return;
    }
    if (_cancelled) return;
    _retry?.cancel();
    _release();
    _onLanded();
    try {
      tellLanded();
    } catch (e, st) {
      debugPrint('[LateNoteWriter] landed without its notice: $e\n$st');
    }
  }

  /// Waits for the next of [LateNoteWriter.retryDelays], unless that is under
  /// way: a try in between, for a flush or as the app hides, is none of them. A
  /// few in a second would else use up what is given to a note to be readable
  /// again.
  void _tryLater() {
    const delays = LateNoteWriter.retryDelays;
    if ((_retry?.isActive ?? false) || _retries >= delays.length) return;
    _retry = Timer(delays[_retries], () {
      _retries++;
      unawaited(attempt());
    });
  }

  Future<void> write();

  /// Says what [write] came to. After it and not a part of it: a notice that
  /// throws must not have the text written a second time.
  void tellLanded() {}

  /// Throws once another database was open during this try: before a write could
  /// reach that one, and before anything is decided by what it holds.
  void ensureHeld() {
    if (_cancelled || _wasAway) throw StateError('its database was not open');
  }

  /// What [read] says of the text's note, null too where that still fails with
  /// the last of [LateNoteWriter.retryDelays] over ([isUnread]), and the text
  /// [canStandAlone].
  Future<T?> readNote<T extends Object>(
    Future<T?> Function() read, {
    bool canStandAlone = true,
  }) async {
    T? answer;
    try {
      answer = await read();
    } catch (_) {
      hasFailedToRead = true;
      final isLastTry = _retries >= LateNoteWriter.retryDelays.length;
      if (!canStandAlone || !isLastTry) rethrow;
      isUnread = true;
    }
    ensureHeld();
    return answer;
  }

  Future<void> keep(KeptNote note) async {
    final folderId = await folders.nearestLiveFolderId(note.folderId);
    ensureHeld();
    await createNoteWithFreeTitle(
      notes,
      folderId: folderId,
      title: note.title,
      content: note.content,
      label: note.label,
    );
  }
}

/// The text a merge left out of its note, decided by what the note holds once
/// every write of the page's own is over: the other device's where any text of
/// the page is over it, and the page's last one where the note does not hold
/// that and the merge was told that the page would see to it.
class _LateMerge extends _LateWork {
  _LateMerge(
    super.notes,
    super.folders,
    super.database,
    this.merge,
    this.change,
    this.arrived,
    Future<bool> Function()? filed,
    this.overwritten,
  ) : _filed = filed?.call();

  final LateMerge merge;
  final NoteChange change;
  final String? arrived;
  final Future<bool>? _filed;
  final bool Function(String? body)? overwritten;

  /// The texts found left out of the note, decided at the first look at it and
  /// for good: a try that failed is followed by one that files them, whatever
  /// the note holds by then. An edit or a merge in between must not have them
  /// read as nobody's.
  ({String? arrived, String? held})? _owed;

  bool _kept = false;

  @override
  Future<void> write() async {
    final owed = _owed ??= await _decide();
    if (owed.arrived case final arrived?) await _keepOnce(arrived);
    if (owed.held case final held?) {
      await _keepOnce(held);
      _kept = true;
    }
  }

  Future<({String? arrived, String? held})> _decide() async {
    final filed = await _filed ?? false;
    final keptBeside = await merge.keptBeside ?? false;
    final row = await readNote(() => notes.getNoteMetadata(merge.noteId));
    final lazy = row == null
        ? null
        : await readNote(() => notes.loadNoteWithContent(row.id));
    final body = lazy == null ? null : lazy.content ?? '';
    bool isLeftOut(String text) =>
        text.trim().isNotEmpty && (body == null || !isSameText(body, text));
    final isOver = body != null && isSameText(body, merge.held);
    final arrived = this.arrived;
    // A note deleted since holds neither, and a page that had begun to file
    // the other device's text would have gone on. One that cannot be read, or
    // could not be while it was there, may well have held the page's: a copy
    // too many is the lesser harm.
    final isOwed =
        isOver ||
        isUnread ||
        (overwritten?.call(body) ?? false) ||
        (body == null && (_filed != null || hasFailedToRead));
    return (
      arrived: arrived != null && !filed && isOwed && isLeftOut(arrived)
          ? arrived
          : null,
      held: merge.claimed && !keptBeside && isLeftOut(merge.held)
          ? merge.held
          : null,
    );
  }

  /// The texts that are notes by now: a try that failed between two of them
  /// is followed by one that makes the second alone.
  final Set<String> _made = {};

  Future<void> _keepOnce(String text) async {
    if (_made.contains(text)) return;
    await keep(merge.copy(change, text));
    _made.add(text);
  }

  @override
  void tellLanded() {
    if (_kept) merge.onKept?.call();
  }
}

class _LateText extends _LateWork {
  _LateText(
    super.notes,
    super.folders,
    super.database,
    this.note,
    this.noteId,
    this.folderId,
    this.onKept,
  );

  final UnwrittenNote note;
  final String? noteId;
  final String folderId;
  final VoidCallback? onKept;

  late final Future<LateNoteTarget> _target = note.settled().then((target) {
    // Asked in the very turn it landed: an editor opened later has read it.
    _beside = target.landedLate && _isUnderAnEditor(target.noteId!);
    isLanding = false;
    return target;
  });

  /// [LateNoteWriter.isLanding].
  late bool isLanding = note.isWriting;

  /// Whether a page opened since has gone with a write out that lands over this
  /// text.
  bool isPassedOver = false;

  /// Whether the text would not stay in the note [id], for an editor that has
  /// not read it writes there, or has.
  bool _isUnderAnEditor(String id) =>
      isPassedOver || OpenNoteRegistry.isOpen(id);

  /// Decided against its note for good: the row changed under the write, or an
  /// editor opened during it, the page's own or this one's, which may show what
  /// was there before and write that back. A later try must not find the text
  /// on the row and rest there.
  bool _beside = false;

  /// The text is a new note now.
  bool _kept = false;

  /// [LateNoteTarget.untold].
  bool _untold = false;

  /// [_kept], for whoever waits for the text to land.
  final Completer<bool> keptBeside = Completer<bool>();

  void _tellKept(bool isKept) {
    if (!keptBeside.isCompleted) keptBeside.complete(isKept);
  }

  @override
  Future<void> write() async {
    final target = await _target;
    _untold = target.untold;
    final id = target.noteId;
    if (id == null) return _create();

    // A title alone never becomes a note, nor does an emptied text: those wait
    // for the one they belong to, however long it cannot be read, and a merge
    // that asks whether there is such a note must not wait with them.
    final isText =
        (target.body || _beside) && note.content.trim().isNotEmpty;
    if (!isText) _tellKept(false);
    final row = await readNote(
      () => notes.getNoteMetadata(id),
      canStandAlone: isText,
    );
    if (!target.body && !_beside) return _writeTitle(row, target);
    if (_beside || row == null) return _keepBeside(id, row, target);
    final lazy = await readNote(
      () => notes.loadNoteWithContent(id),
      canStandAlone: isText,
    );
    if (lazy == null) return _keepBeside(id, row, target);
    final body = lazy.content ?? '';
    if (isSameText(body, note.content)) return _writeTitle(row, target);

    final title = await _titleOver(row, target);
    ensureHeld();
    // The page knew an imported text by the editor's line endings.
    final isBaseline =
        target.isBaseline(body) ||
        target.isBaseline(withEditorLineEndings(body));
    if (_isUnderAnEditor(id) || !isBaseline) {
      return _keepBeside(id, row, target);
    }
    isLanding = true;
    final NoteMetadata? written;
    try {
      written = await notes.updateNote(
        noteId: id,
        title: title,
        content: note.content,
        onlyOver: body,
      );
    } finally {
      isLanding = false;
    }
    if (written == null) ensureHeld();
    if (written == null || _isUnderAnEditor(id)) {
      _beside = true;
      return _keepBeside(id, row, target);
    }
  }

  /// The title alone, whatever text the note holds: it is based on none, and
  /// is not worth a note of its own. Let go where the note is gone, and where
  /// an editor has it open, which shows the title it will save.
  Future<void> _writeTitle(NoteMetadata? row, LateNoteTarget target) async {
    if (row == null) return;
    final title = await _titleOver(row, target);
    ensureHeld();
    if (title == null || OpenNoteRegistry.isOpen(row.id)) return;
    await notes.updateNote(noteId: row.id, title: title);
  }

  /// The title still to be written over [row]'s, null for none.
  Future<String?> _titleOver(NoteMetadata row, LateNoteTarget target) async {
    if (!target.title) return null;
    final title = await _allowedTitle(row.folderId, row.title, except: row.id);
    return title == row.title ? null : title;
  }

  /// The title under the rule every save follows: a taken one keeps the old.
  Future<String> _allowedTitle(
    String folderId,
    String old, {
    String? except,
  }) async {
    final trimmed = note.title.trim();
    if (trimmed.isEmpty || trimmed.toLowerCase() == old.trim().toLowerCase()) {
      return note.title;
    }
    final taken = await notes.noteTitleExistsInFolder(
      folderId: folderId,
      title: trimmed,
      excludeId: except,
    );
    return taken ? old : note.title;
  }

  Future<void> _create() async {
    final live = await folders.nearestLiveFolderId(folderId);
    final title = await _allowedTitle(live, '');
    ensureHeld();
    await notes.createNote(
      folderId: live,
      title: title.trim(),
      content: note.content,
    );
  }

  /// The note [id] is not to be written: the text becomes a new note beside
  /// it, as a page keeps the text of one deleted elsewhere. A text that is
  /// empty is none, and leaves its title alone to write.
  Future<void> _keepBeside(
    String id,
    NoteMetadata? row,
    LateNoteTarget target,
  ) async {
    if (note.content.trim().isEmpty) return _writeTitle(row, target);
    final other = (await readNote(
      () => notes.loadNoteWithContent(id),
    ))?.metadata;
    await keep((
      folderId: other?.folderId ?? folderId,
      title: (copy) => numberedNoteTitle(note.title, copy),
      content: note.content,
      label: other?.label ?? ItemLabel.none,
    ));
    _kept = true;
  }

  @override
  void tellLanded() {
    _tellKept(_kept);
    if (_kept || _untold) onKept?.call();
  }
}

/// [title], then ` (n)` from the second try on, cut on a whole character so
/// the whole fits the title column.
String numberedNoteTitle(String title, int copy) => copy < 2
    ? title
    : TextFit.withSuffix(title, ' ($copy)', AppConstants.maxNoteTitleLength);

/// How many numbered forms of a title are tried before the create is failed.
/// A folder holding twenty copies of one title is already past anything the
/// numbering explains; spinning on past it would cost a database round trip
/// per turn with every write of an open editor held behind it (R16).
const int _freeTitleAttempts = 20;

/// Creates a note through the storage service's normal create — a local
/// write like any other, so it is announced and synced — taking the first of
/// [title]'s numbered forms the folder does not hold yet.
///
/// The last attempt's [DuplicateNameException] is the caller's failure: it
/// holds the text, and tries again.
Future<NoteMetadata> createNoteWithFreeTitle(
  NoteStorageService notes, {
  required String folderId,
  required String Function(int copy) title,
  required String content,
  required ItemLabel label,
}) async {
  for (var copy = 1; copy < _freeTitleAttempts; copy++) {
    try {
      return await notes.createNote(
        folderId: folderId,
        title: title(copy),
        content: content,
        label: label,
      );
    } on DuplicateNameException {
      continue;
    }
  }
  return notes.createNote(
    folderId: folderId,
    title: title(_freeTitleAttempts),
    content: content,
    label: label,
  );
}
