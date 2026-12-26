import 'dart:async';
import 'dart:io';

import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/item_label.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/services/duplicate_name_exception.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/late_note_writer.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/unsaved_work_registry.dart';

/// What a page left unwritten, written behind it: where it lands, under which
/// title, and what a write that fails or meets another's text comes to.
void main() {
  late _Notes notes;
  late UnsavedWorkRegistry unsavedWork;

  setUp(() {
    notes = _Notes()..put('a', 'alpha', title: 'Log');
    unsavedWork = UnsavedWorkRegistry();
  });

  void write({
    String? noteId = 'a',
    String title = 'Log',
    String content = 'alpha typed',
    bool titlePending = false,
    bool bodyPending = true,
  }) =>
      LateNoteWriter(
        notes: notes,
        folders: _Folders(),
        unsavedWork: unsavedWork,
      ).write((
        title: title,
        content: content,
        originalTitle: noteId == null ? null : 'Log',
        settled: () async =>
            (noteId: noteId, title: titlePending, body: bodyPending),
      ), folderId: 'f');

  test('the text lands on its note, the title left alone', () {
    fakeAsync((async) {
      notes.put('a', 'alpha', title: 'Renamed elsewhere');
      write();
      async.flushMicrotasks();
      expect(notes.rows['a'], ('Renamed elsewhere', 'alpha typed'));
      expect(notes.updates, 1);
    });
  });

  test('a title alone leaves the body alone', () {
    fakeAsync((async) {
      notes.put('a', 'merged meanwhile', title: 'Log');
      write(title: 'Squat log', titlePending: true, bodyPending: false);
      async.flushMicrotasks();
      expect(notes.rows['a'], ('Squat log', 'merged meanwhile'));
    });
  });

  test('a taken title keeps the old one, the text lands', () {
    fakeAsync((async) {
      notes.put('b', '', title: 'Taken');
      write(title: 'Taken', titlePending: true);
      async.flushMicrotasks();
      expect(notes.rows['a'], ('Log', 'alpha typed'));
    });
  });

  test('its own old title, given away since, does not hold the text back', () {
    fakeAsync((async) {
      notes
        ..put('a', 'alpha', title: 'Renamed elsewhere')
        ..put('b', '', title: 'Log');
      write(titlePending: true);
      async.flushMicrotasks();
      expect(notes.rows['a'], ('Renamed elsewhere', 'alpha typed'));
    });
  });

  test('what the note holds already is not written again', () {
    fakeAsync((async) {
      write(content: 'alpha');
      async.flushMicrotasks();
      expect(notes.updates, 0);
    });
  });

  test('a note never stored is created, untitled where its title is taken', () {
    fakeAsync((async) {
      write(noteId: null, title: ' Squats ', content: '  - a');
      write(noteId: null, title: 'Log', content: 'draft');
      async.flushMicrotasks();
      expect(notes.rows['new-1'], ('Squats', '  - a'));
      expect(notes.rows['new-2'], ('', 'draft'));
    });
  });

  test('a note deleted meanwhile keeps the text as a new one', () {
    fakeAsync((async) {
      notes
        ..deleted.add('a')
        ..put('b', '', title: 'Log');
      write();
      async.flushMicrotasks();
      expect(notes.rows['a'], ('Log', 'alpha'));
      expect(notes.rows['new-1'], ('Log (2)', 'alpha typed'));
    });
  });

  test('a write that fails is tried again after 2, 4 and 8 seconds, and by '
      'every flush after that, until it lands', () {
    fakeAsync((async) {
      notes.fails = true;
      write();
      async.elapse(const Duration(minutes: 1));
      expect(notes.updates, 4);

      unawaited(unsavedWork.flushAll());
      async.flushMicrotasks();
      expect(notes.updates, 5);

      notes.fails = false;
      unawaited(unsavedWork.flushAll());
      async.flushMicrotasks();
      expect(notes.rows['a'], ('Log', 'alpha typed'));

      unawaited(unsavedWork.flushAll());
      async.elapse(const Duration(minutes: 1));
      expect(notes.updates, 6);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('a flush waits for a write under way and starts no second one', () {
    fakeAsync((async) {
      final gate = notes.gate = Completer<void>();
      write();
      var flushed = false;
      unawaited(unsavedWork.flushAll().then((_) => flushed = true));
      async.flushMicrotasks();
      expect(flushed, isFalse);

      gate.complete();
      async.flushMicrotasks();
      expect(flushed, isTrue);
      expect(notes.updates, 1);
    });
  });

  test('a note written by somebody else between two tries is not written '
      'over: the text becomes a new note', () {
    fakeAsync((async) {
      notes.fails = true;
      write();
      async.flushMicrotasks();
      notes
        ..fails = false
        ..put('a', 'newer', title: 'Log');
      async.elapse(const Duration(seconds: 2));
      expect(notes.rows['a'], ('Log', 'newer'));
      expect(notes.rows['new-1'], ('Log (2)', 'alpha typed'));
    });
  });

  // A page without the writer hands nothing over, in silence, and no test
  // runs the app's registrations.
  test('the app registers the writer', () {
    expect(
      File('lib/core/di/injection.dart').readAsStringSync(),
      contains('getIt.registerSingleton<LateNoteWriter>('),
    );
  });
}

class _Folders extends Fake implements FolderStorageService {
  @override
  Future<String> nearestLiveFolderId(String folderId) async => folderId;
}

/// One folder's notes in memory, under the real service's title rule.
class _Notes extends Fake implements NoteStorageService {
  final Map<String, (String title, String content)> rows = {};
  final Set<String> deleted = {};

  /// Updates asked for, the failed ones included.
  int updates = 0;
  bool fails = false;
  Completer<void>? gate;
  int _created = 0;

  void put(String id, String content, {required String title}) =>
      rows[id] = (title, content);

  NoteMetadata _metadata(String id) => NoteMetadata(
    id: id,
    folderId: 'f',
    title: rows[id]!.$1,
    preview: '',
    contentLength: rows[id]!.$2.length,
    chunkCount: 1,
    isCompressed: false,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  @override
  Future<NoteMetadata?> getNoteMetadata(String noteId) async =>
      rows.containsKey(noteId) && !deleted.contains(noteId)
      ? _metadata(noteId)
      : null;

  @override
  Future<LazyNote?> loadNoteWithContent(String noteId) async => LazyNote(
    metadata: _metadata(noteId),
    content: rows[noteId]!.$2,
    isContentLoaded: true,
  );

  @override
  Future<bool> noteTitleExistsInFolder({
    required String folderId,
    required String title,
    String? excludeId,
  }) async => rows.entries.any(
    (row) =>
        row.key != excludeId &&
        !deleted.contains(row.key) &&
        title.trim().isNotEmpty &&
        row.value.$1.toLowerCase() == title.trim().toLowerCase(),
  );

  Future<void> _refuseTaken(String title, {String? except}) async {
    if (!await noteTitleExistsInFolder(
      folderId: 'f',
      title: title,
      excludeId: except,
    )) {
      return;
    }
    throw DuplicateNameException(
      kind: DuplicateNameKind.note,
      name: title,
      parentId: 'f',
    );
  }

  @override
  Future<NoteMetadata> createNote({
    required String folderId,
    required String title,
    required String content,
    ItemLabel label = ItemLabel.none,
  }) async {
    await _refuseTaken(title);
    final id = 'new-${++_created}';
    put(id, content, title: title);
    return _metadata(id);
  }

  @override
  Future<NoteMetadata?> updateNote({
    required String noteId,
    String? title,
    String? content,
    NoteMetadata? current,
  }) async {
    updates++;
    await gate?.future;
    if (fails) throw StateError('updateNote failed');
    if (deleted.contains(noteId)) return null;
    if (title != null) await _refuseTaken(title, except: noteId);
    final row = rows[noteId]!;
    put(noteId, content ?? row.$2, title: title ?? row.$1);
    return _metadata(noteId);
  }
}
