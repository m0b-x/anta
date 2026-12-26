import 'dart:async';

import 'package:flutter/widgets.dart';

import '../constants/app_constants.dart';
import '../database/database_lifecycle.dart';
import '../models/item_label.dart';
import '../models/note_change.dart';
import '../models/note_metadata.dart';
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

  /// Whether [content] is the text the page's own was based on: as it last
  /// loaded it, saved it, or took it over from another device.
  bool Function(String content) isBaseline,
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
/// it never writes a text over one it cannot prove the page's own was based
/// on, nor under an open editor: such a text becomes a new note, where a
/// duplicate is the lesser harm. A title is no text: it goes to its note alone,
/// or nowhere.
///
/// What is handed over belongs to the database that is open then, and is let go
/// when that closes.
///
/// Each text is held until it has landed. A try that failed is followed by
/// [retryDelays], then by one whenever the app goes to the background or comes
/// back and at every flush of the [UnsavedWorkRegistry], which counts it as
/// unwritten meanwhile.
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

  /// What [fileArriving] listens to, by note.
  final Map<String, StreamSubscription<NoteChange>> _awaited = {};

  /// Starts at once and answers nobody: the page that hands [note] over, from
  /// its `dispose`, is gone. [folderId] is where a note that was never stored
  /// goes, or the nearest folder above it that is still there. [onKept] is
  /// called once the text of one that was stored has become a new note.
  void write(
    UnwrittenNote note, {
    required String folderId,
    VoidCallback? onKept,
  }) => _hold(_LateText(_notes, _folders, note, folderId, onKept));

  /// [write] for a text that is a note of its own and still has to be filed.
  /// [owed] waits for whatever may yet file it, and answers null when that
  /// did.
  void file(Future<KeptNote?> Function() owed) =>
      _hold(_LateFiling(_notes, _folders, owed));

  /// Files the text a merge into [noteId] is about to announce: the page told
  /// that merge it would (`OpenNoteRegistry`), and went before it heard what
  /// came. [copy] makes the text a note; one equal to [held], which the page
  /// had last, is there already.
  ///
  /// Until then nothing is held, only listened for. A merge that was rolled
  /// back is never announced, and nobody can tell it from one that is late.
  void fileArriving(
    String noteId, {
    required String held,
    required KeptNote Function(NoteChange change, String text) copy,
  }) {
    DatabaseLifecycle.registerResetHandler(_letGo);
    final (length, hash) = (held.length, held.hashCode);
    unawaited(_awaited.remove(noteId)?.cancel());
    _awaited[noteId] = _notes.changes.listen((change) {
      if (!change.remote || change.noteId != noteId) return;
      if (change.type != NoteChangeType.updated &&
          change.type != NoteChangeType.deleted) {
        return;
      }
      unawaited(_awaited.remove(noteId)?.cancel());
      final text = change.remoteContent;
      if (text == null || (text.length, text.hashCode) == (length, hash)) {
        return;
      }
      file(() async => copy(change, text));
    });
  }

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
    DatabaseLifecycle.registerResetHandler(_letGo);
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

  /// The database these texts were typed in is closing, and the next one is
  /// not theirs.
  void _letGo() {
    for (final awaited in _awaited.values) {
      unawaited(awaited.cancel());
    }
    _awaited.clear();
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
    // Registered no longer than it is unwritten.
    _release = unsavedWork.registerHolder(attempt, isWritten: () => false);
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
    } catch (e, st) {
      if (_cancelled) return;
      debugPrint('[LateNoteWriter] not written: $e\n$st');
      const delays = LateNoteWriter.retryDelays;
      if (_retries >= delays.length) return;
      _retry = Timer(delays[_retries++], () => unawaited(attempt()));
      return;
    }
    if (_cancelled) return;
    _release();
    _onLanded();
    try {
      tellLanded();
    } catch (e, st) {
      debugPrint('[LateNoteWriter] landed without its notice: $e\n$st');
    }
  }

  Future<void> write();

  /// Says what [write] came to. After it and not a part of it: a notice that
  /// throws must not have the text written a second time.
  void tellLanded() {}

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

  /// The text is a new note now.
  bool _kept = false;

  @override
  Future<void> write() async {
    final target = await _target;
    final id = target.noteId;
    if (id == null) return _create();
    if (_beside) return _keepBeside(id);

    final row = await notes.getNoteMetadata(id);
    if (!target.body) return _writeTitle(row, target);
    if (row == null) return _keepBeside(id);
    final body = (await notes.loadNoteWithContent(id))?.content ?? '';
    if (body == note.content) return _writeTitle(row, target);

    final title = await _titleOver(row, target);
    ensureHeld();
    if (OpenNoteRegistry.isOpen(id) || !target.isBaseline(body)) {
      return _keepBeside(id);
    }
    final written = await notes.updateNote(
      noteId: id,
      title: title,
      content: note.content,
      onlyOver: body,
    );
    if (written == null || OpenNoteRegistry.isOpen(id)) {
      _beside = true;
      return _keepBeside(id);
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
  /// it, as a page keeps the text of one deleted elsewhere.
  Future<void> _keepBeside(String id) async {
    final other = (await notes.loadNoteWithContent(id))?.metadata;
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
    if (_kept) onKept?.call();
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
