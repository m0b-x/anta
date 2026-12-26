import 'dart:async';

import 'package:flutter/foundation.dart';

import '../constants/app_constants.dart';
import '../models/item_label.dart';
import '../models/note_metadata.dart';
import '../utils/text_fit.dart';
import 'duplicate_name_exception.dart';
import 'folder_storage_service.dart';
import 'note_storage_service.dart';
import 'unsaved_work_registry.dart';

/// Where the text of a page that is gone belongs, once the writes the page
/// still had out are over: its note, null when none was ever stored, and
/// which of title and body that note does not hold yet.
typedef LateNoteTarget = ({String? noteId, bool title, bool body});

/// What a note page still held unwritten in the moment it was disposed.
typedef UnwrittenNote = ({
  String title,
  String content,

  /// The stored title a taken one falls back to, as in every save of the page.
  String? originalTitle,

  /// Waits for the writes the page still had out.
  Future<LateNoteTarget> Function() settled,
});

/// Writes the text of a note whose page went before it was written: a seat
/// taken away without its guard being asked, a route removed without a pop,
/// an exit whose write failed.
///
/// The app's and not a page's, since it outlives the page and its bloc; so it
/// writes through the storage service. Each text stays in the
/// [UnsavedWorkRegistry] until it has landed: a quit waits for it, and tries
/// it again when its own retries are spent.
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

  /// Starts at once and answers nobody: the page that hands [note] over, from
  /// its `dispose`, is gone. [folderId] is where the note lies, or where one
  /// that was never stored goes.
  void write(UnwrittenNote note, {required String folderId}) =>
      _LateWrite(_notes, _folders, folderId, note).start(_unsavedWork);
}

class _LateWrite {
  _LateWrite(this._notes, this._folders, this.folderId, this.note);

  final NoteStorageService _notes;
  final FolderStorageService _folders;
  final String folderId;
  final UnwrittenNote note;

  int _retries = 0;
  Timer? _retry;
  Future<void>? _running;
  late final VoidCallback _release;

  late final Future<LateNoteTarget> _target = note.settled();

  /// The row as the first attempt found it. One that reads differently later
  /// was written by somebody else meanwhile.
  ({String title, String content})? _found;

  void start(UnsavedWorkRegistry unsavedWork) {
    _release = unsavedWork.register(_attempt);
    unawaited(_attempt());
  }

  Future<void> _attempt() =>
      _running ??= _run().whenComplete(() => _running = null);

  Future<void> _run() async {
    _retry?.cancel();
    try {
      await _write();
      _release();
    } catch (e, st) {
      debugPrint('[LateNoteWriter] not written: $e\n$st');
      const delays = LateNoteWriter.retryDelays;
      if (_retries >= delays.length) return;
      _retry = Timer(delays[_retries++], () => unawaited(_attempt()));
    }
  }

  Future<void> _write() async {
    final target = await _target;
    final id = target.noteId;
    if (id == null) return _create();

    final row = await _notes.getNoteMetadata(id);
    if (row == null) return _keepAsNew(id);
    final body = (await _notes.loadNoteWithContent(id))?.content ?? '';
    final title = target.title ? await _allowedTitle(id) : row.title;
    final content = target.body ? note.content : body;
    if (title == row.title && content == body) return;

    final now = (title: row.title, content: body);
    // Writing over what came between two tries would lose that text.
    if ((_found ??= now) != now) return _keepAsNew(id);
    final newBody = content == body ? null : content;
    NoteMetadata? written;
    try {
      written = await _notes.updateNote(
        noteId: id,
        title: title == row.title ? null : title,
        content: newBody,
      );
    } on DuplicateNameException {
      // Its own old title, given to another note since: the row keeps the one
      // it has, and the text lands all the same.
      if (newBody == null) return;
      written = await _notes.updateNote(noteId: id, content: newBody);
    }
    if (written == null) return _keepAsNew(id);
  }

  /// The title under the rule every save follows: a taken one keeps the old.
  Future<String> _allowedTitle(String? id) async {
    final trimmed = note.title.trim();
    final original = note.originalTitle ?? '';
    if (trimmed.isEmpty ||
        trimmed.toLowerCase() == original.trim().toLowerCase()) {
      return note.title;
    }
    final taken = await _notes.noteTitleExistsInFolder(
      folderId: folderId,
      title: trimmed,
      excludeId: id,
    );
    return taken ? original : note.title;
  }

  Future<void> _create() async {
    await _notes.createNote(
      folderId: folderId,
      title: (await _allowedTitle(null)).trim(),
      content: note.content,
    );
  }

  /// The note [id] takes no write, as after a delete merged from another
  /// device: the text becomes a new note beside it, as the page itself would
  /// have kept it.
  Future<void> _keepAsNew(String id) async {
    final gone = (await _notes.loadNoteWithContent(id))?.metadata;
    await createNoteWithFreeTitle(
      _notes,
      folderId: await _folders.nearestLiveFolderId(gone?.folderId ?? folderId),
      title: (copy) => numberedNoteTitle(note.title, copy),
      content: note.content,
      label: gone?.label ?? ItemLabel.none,
    );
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
