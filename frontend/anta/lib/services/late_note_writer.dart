import 'dart:async';

import 'package:flutter/widgets.dart';

import '../constants/app_constants.dart';
import '../database/database_lifecycle.dart';
import '../models/item_label.dart';
import '../models/note_metadata.dart';
import '../utils/text_fit.dart';
import 'duplicate_name_exception.dart';
import 'folder_storage_service.dart';
import 'note_storage_service.dart';
import 'quit_guard.dart';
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

  /// Whether a row holding this title and content is the one the page's text
  /// was based on: as the page last loaded it, saved it, or took it over from
  /// another device.
  bool Function(String title, String content) isBaseline,
});

/// What a note page still held unwritten in the moment it was disposed.
typedef UnwrittenNote = ({
  String title,
  String content,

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

/// Writes the text of a note whose page went before it was written: a seat
/// taken away without its guard being asked, a route removed without a pop,
/// an exit whose write failed.
///
/// The app's and not a page's, since it outlives the page and its bloc; so it
/// writes through the storage service. Nobody is left to notice a conflict, so
/// it never writes over a row it cannot prove is the page's own, nor under an
/// open editor, nor into another database than the text was typed in: such a
/// text becomes a new note, where a duplicate is the lesser harm.
///
/// Each text is held until it has landed. A try that failed is followed by
/// [retryDelays], then by one whenever the app goes to the background or comes
/// back and at every flush of the [UnsavedWorkRegistry]; and a quit of the Mac
/// app is refused while a text will not land.
class LateNoteWriter {
  LateNoteWriter({
    required NoteStorageService notes,
    required FolderStorageService folders,
    required UnsavedWorkRegistry unsavedWork,
    VoidCallback? onQuitHeld,
  }) : _notes = notes,
       _folders = folders,
       _unsavedWork = unsavedWork,
       _onQuitHeld = onQuitHeld;

  final NoteStorageService _notes;
  final FolderStorageService _folders;
  final UnsavedWorkRegistry _unsavedWork;

  /// Says that a quit was refused: no page is left that could.
  final VoidCallback? _onQuitHeld;

  /// Auto-save's own ladder: a disk that is full or locked for a moment.
  static const List<Duration> retryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 4),
    Duration(seconds: 8),
  ];

  /// Which database is open. A page takes it as it opens and names it with
  /// what it hands over, for by then another one may be.
  static int get openDatabase => DatabaseLifecycle.generation;

  final Set<_LateWork> _held = {};
  AppLifecycleListener? _lifecycle;
  VoidCallback? _releaseQuit;

  /// Starts at once and answers nobody: the page that hands [note] over, from
  /// its `dispose`, is gone. [folderId] is where a note that was never stored
  /// goes, or the nearest folder above it that is still there. [onKept] is
  /// called once the text of one that was stored has become a new note.
  void write(
    UnwrittenNote note, {
    required String folderId,
    required int database,
    VoidCallback? onKept,
  }) => _hold(_LateText(_notes, _folders, note, folderId, onKept), database);

  /// [write] for a text that is a note of its own and still has to be filed.
  /// [owed] waits for whatever may yet file it, and answers null when that
  /// did.
  void file(Future<KeptNote?> Function() owed, {required int database}) =>
      _hold(_LateFiling(_notes, _folders, owed), database);

  void _hold(_LateWork work, int database) {
    if (database != openDatabase) {
      debugPrint('[LateNoteWriter] a text of another database was let go');
      return;
    }
    if (_held.isEmpty) _watch();
    _held.add(work);
    work.start(_unsavedWork, onLanded: () => _landed(work));
  }

  void _landed(_LateWork work) {
    _held.remove(work);
    if (_held.isEmpty) _unwatch();
  }

  void _watch() {
    DatabaseLifecycle.registerResetHandler(_letGo);
    void tryAgain() => unawaited(_tryAll());
    _lifecycle = AppLifecycleListener(onHide: tryAgain, onShow: tryAgain);
    _releaseQuit = QuitGuard.instance.register(
      isGone: () => false,
      isClean: () => _held.isEmpty,
      isFrontmost: () => true,
      close: () {},
      ask: _tryBeforeQuit,
    );
  }

  void _unwatch() {
    _lifecycle?.dispose();
    _lifecycle = null;
    _releaseQuit?.call();
    _releaseQuit = null;
  }

  Future<void> _tryAll() async {
    await Future.wait([for (final work in _held.toList()) work.attempt()]);
  }

  /// One more try for each, no longer than a flush gives it: a write that
  /// hangs must not leave a quit without any answer.
  Future<bool> _tryBeforeQuit() async {
    await _tryAll().timeout(
      AppConstants.unsavedWorkFlushLimit,
      onTimeout: () {},
    );
    if (_held.isEmpty) return true;
    _onQuitHeld?.call();
    return false;
  }

  /// The database these texts were typed in is closing, and the next one is
  /// not theirs.
  void _letGo() {
    if (_held.isEmpty) return;
    debugPrint(
      '[LateNoteWriter] database switched, ${_held.length} unwritten let go',
    );
    for (final work in _held) {
      work.cancel();
    }
    _held.clear();
    _unwatch();
  }
}

/// One text on its way to the database, tried until it is there.
abstract class _LateWork {
  _LateWork(this.notes, this.folders);

  final NoteStorageService notes;
  final FolderStorageService folders;

  int _retries = 0;
  Timer? _retry;
  Future<void>? _running;
  bool _cancelled = false;
  late final VoidCallback _release;
  late final VoidCallback _onLanded;

  void start(
    UnsavedWorkRegistry unsavedWork, {
    required VoidCallback onLanded,
  }) {
    _onLanded = onLanded;
    _release = unsavedWork.register(attempt);
    unawaited(attempt());
  }

  void cancel() {
    _cancelled = true;
    _retry?.cancel();
    _release();
  }

  /// Joins a try under way, and never throws: a text that did not land is
  /// still held.
  Future<void> attempt() =>
      _running ??= _run().whenComplete(() => _running = null);

  Future<void> _run() async {
    _retry?.cancel();
    try {
      await write();
      if (_cancelled) return;
      _release();
      _onLanded();
    } catch (e, st) {
      if (_cancelled) return;
      debugPrint('[LateNoteWriter] not written: $e\n$st');
      const delays = LateNoteWriter.retryDelays;
      if (_retries >= delays.length) return;
      _retry = Timer(delays[_retries++], () => unawaited(attempt()));
    }
  }

  Future<void> write();

  /// Throws once the database was switched, before a write could reach the
  /// next one.
  void ensureHeld() {
    if (_cancelled) throw StateError('let go with its database');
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

class _LateFiling extends _LateWork {
  _LateFiling(super.notes, super.folders, this._owed);

  final Future<KeptNote?> Function() _owed;
  late final Future<KeptNote?> _note = _owed();

  @override
  Future<void> write() async {
    if (await _note case final note?) await keep(note);
  }
}

class _LateText extends _LateWork {
  _LateText(super.notes, super.folders, this.note, this.folderId, this.onKept);

  final UnwrittenNote note;
  final String folderId;
  final VoidCallback? onKept;

  late final Future<LateNoteTarget> _target = note.settled();

  /// Decided against its note for good: the row changed under the write, or an
  /// editor opened during it, which may show what was there before and write
  /// that back. A later try must not find the text on the row and rest there.
  bool _beside = false;

  @override
  Future<void> write() async {
    final target = await _target;
    final id = target.noteId;
    if (id == null) return _create();
    if (_beside) return _keepBeside(id);

    final row = await notes.getNoteMetadata(id);
    if (row == null) return _keepBeside(id);
    final body = (await notes.loadNoteWithContent(id))?.content ?? '';
    final title = target.title
        ? await _allowedTitle(row.folderId, row.title, except: id)
        : row.title;
    final content = target.body ? note.content : body;
    if (title == row.title && content == body) return;

    ensureHeld();
    if (OpenNoteRegistry.isOpen(id) || !target.isBaseline(row.title, body)) {
      return _keepBeside(id);
    }
    final written = await notes.updateNote(
      noteId: id,
      title: title == row.title ? null : title,
      content: content == body ? null : content,
      onlyOver: (title: row.title, content: body),
    );
    if (written == null || OpenNoteRegistry.isOpen(id)) {
      _beside = true;
      return _keepBeside(id);
    }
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
  /// it, as a page keeps the text of one deleted elsewhere.
  Future<void> _keepBeside(String id) async {
    final other = (await notes.loadNoteWithContent(id))?.metadata;
    await keep((
      folderId: other?.folderId ?? folderId,
      title: (copy) => numberedNoteTitle(note.title, copy),
      content: note.content,
      label: other?.label ?? ItemLabel.none,
    ));
    onKept?.call();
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
