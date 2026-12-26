import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppLifecycleState;

import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/note_change.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/services/duplicate_name_exception.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/late_note_writer.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/sync/open_note_registry.dart';
import 'package:anta/services/unsaved_work_registry.dart';

/// What a page left unwritten, written behind it: where it lands, under which
/// title, what it is never written over, and what becomes of a write that
/// fails.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late _Notes notes;
  late _Folders folders;
  late UnsavedWorkRegistry unsavedWork;
  late LateNoteWriter writer;

  setUp(() {
    notes = _Notes()..put('a', 'alpha', title: 'Log');
    folders = _Folders();
    unsavedWork = UnsavedWorkRegistry();
    writer = LateNoteWriter(
      notes: notes,
      folders: folders,
      unsavedWork: unsavedWork,
    );
  });
  // Whatever a case left listening or held goes with its database.
  tearDown(DatabaseLifecycle.notifyDatabaseSwitching);

  /// Hands over a page whose note held 'alpha' under 'Log' when it last
  /// loaded or saved it.
  void write({
    String? noteId = 'a',
    String title = 'Log',
    String content = 'alpha typed',
    VoidCallback? onKept,
  }) => writer.write(
    (
      title: title,
      content: content,
      settled: () async => (
        noteId: noteId,
        title: title != 'Log',
        body: content != 'alpha',
        isBaseline: (String content) => content == 'alpha',
      ),
    ),
    folderId: 'f',
    onKept: onKept,
  );

  void openEditorOn(String id) {
    bool shows(String noteId) => noteId == id;
    bool claims(String noteId) => false;
    OpenNoteRegistry.register(claimsConflictFiling: claims, shows: shows);
    addTearDown(
      () => OpenNoteRegistry.unregister(
        claimsConflictFiling: claims,
        shows: shows,
      ),
    );
  }

  group('over the row the page knew', () {
    test('the text lands, the title left alone', () {
      fakeAsync((async) {
        write();
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
        expect(notes.updates, 1);
      });
    });

    test('the text lands on a note renamed since, which keeps its name', () {
      fakeAsync((async) {
        notes.put('a', 'alpha', title: 'Renamed elsewhere');
        write();
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Renamed elsewhere', 'alpha typed')});
      });
    });

    test('and with it a title that is its own old one, given away since, is '
        'not taken back', () {
      fakeAsync((async) {
        notes
          ..put('a', 'alpha', title: 'Renamed elsewhere')
          ..put('b', '', title: 'Log');
        writer.write((
          title: 'Log',
          content: 'alpha typed',
          settled: () async => (
            noteId: 'a',
            title: true,
            body: true,
            isBaseline: (String content) => content == 'alpha',
          ),
        ), folderId: 'f');
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Renamed elsewhere', 'alpha typed'),
          'b': ('Log', ''),
        });
      });
    });

    test('a taken title keeps the old one, the text lands', () {
      fakeAsync((async) {
        notes.put('b', '', title: 'Taken');
        write(title: 'Taken');
        async.flushMicrotasks();
        expect(notes.rows['a'], ('Log', 'alpha typed'));
      });
    });

    test('what the note holds already is not written again', () {
      fakeAsync((async) {
        write(content: 'alpha');
        async.flushMicrotasks();
        expect(notes.updates, 0);
        expect(notes.rows, hasLength(1));
      });
    });
  });

  group('a title alone', () {
    void rename() => write(title: 'Squat log', content: 'alpha');

    test('leaves the body alone, which another device changed', () {
      fakeAsync((async) {
        notes.put('a', 'merged', title: 'Log');
        rename();
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Squat log', 'merged')});
      });
    });

    test('goes to its note though the page never loaded the text', () {
      fakeAsync((async) {
        writer.write((
          title: 'Squat log',
          content: '',
          settled: () async => (
            noteId: 'a',
            title: true,
            body: false,
            isBaseline: (String content) => content.isEmpty,
          ),
        ), folderId: 'f');
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Squat log', 'alpha')});
      });
    });

    test('is let go under an open editor, and where its note is deleted', () {
      fakeAsync((async) {
        openEditorOn('a');
        rename();
        notes
          ..put('b', 'beta', title: 'Log')
          ..deleted.add('b');
        write(noteId: 'b', title: 'Squat log', content: 'alpha');
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 0);
        expect(notes.rows, {'a': ('Log', 'alpha'), 'b': ('Log', 'beta')});
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });

    test('that is taken meanwhile leaves the old one', () {
      fakeAsync((async) {
        notes.put('b', '', title: 'Squat log');
        rename();
        async.flushMicrotasks();
        expect(notes.updates, 0);
        expect(notes.rows['a'], ('Log', 'alpha'));
      });
    });
  });

  group('else the text becomes a note beside the row, as where', () {
    test('the row was changed before the first read', () {
      fakeAsync((async) {
        notes.put('a', 'merged', title: 'Log');
        write();
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Log', 'merged'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
      });
    });

    test('the row was changed between two tries', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.flushMicrotasks();
        notes
          ..fails = false
          ..put('a', 'newer', title: 'Log');
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows, {
          'a': ('Log', 'newer'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
      });
    });

    test('the row changed under the write itself', () {
      fakeAsync((async) {
        final gate = notes.gate = Completer<void>();
        write();
        async.flushMicrotasks();
        notes.put('a', 'merged', title: 'Log');
        gate.complete();
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Log', 'merged'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
      });
    });

    test('an editor has the note open again', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.flushMicrotasks();
        notes.fails = false;
        openEditorOn('a');
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows, {
          'a': ('Log', 'alpha'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
      });
    });

    test('an editor opened during the write, even when keeping the text '
        'fails first', () {
      fakeAsync((async) {
        final gate = notes.gate = Completer<void>();
        write();
        async.flushMicrotasks();
        openEditorOn('a');
        notes.failsCreates = true;
        gate.complete();
        async.flushMicrotasks();
        expect(notes.rows, hasLength(1));

        notes.failsCreates = false;
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows['new-1'], ('Log (2)', 'alpha typed'));
      });
    });

    test('the note was deleted', () {
      fakeAsync((async) {
        notes.deleted.add('a');
        write();
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Log', 'alpha'),
          'new-1': ('Log', 'alpha typed'),
        });
      });
    });
  });

  group('its notice', () {
    test('is given once the text is a note, and only then', () {
      fakeAsync((async) {
        var notices = 0;
        void notice() => notices++;
        write(onKept: notice);
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
        expect(notices, 0);

        notes
          ..put('a', 'merged', title: 'Log')
          ..failsCreates = true;
        write(onKept: notice);
        async.flushMicrotasks();
        expect(notices, 0);

        notes.failsCreates = false;
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows, hasLength(2));
        expect(notices, 1);
      });
    });

    test('that throws makes no second note', () {
      fakeAsync((async) {
        notes.put('a', 'merged', title: 'Log');
        var notices = 0;
        write(
          onKept: () {
            notices++;
            throw StateError('no overlay');
          },
        );
        async.elapse(const Duration(minutes: 1));
        expect(notes.rows, {
          'a': ('Log', 'merged'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
        expect(notices, 1);
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });
  });

  group('a note never stored', () {
    test('is created, untitled where its title is taken', () {
      fakeAsync((async) {
        write(noteId: null, title: ' Squats ', content: '  - a');
        write(noteId: null, content: 'draft');
        async.flushMicrotasks();
        expect(notes.rows['new-1'], ('Squats', '  - a'));
        expect(notes.rows['new-2'], ('', 'draft'));
      });
    });

    test('goes to the nearest folder that is still there', () {
      fakeAsync((async) {
        folders.nearest = 'above';
        write(noteId: null, content: 'draft');
        async.flushMicrotasks();
        expect(notes.folderOf['new-1'], 'above');
      });
    });
  });

  group('a text of its own', () {
    KeptNote copy() => (
      folderId: 'f',
      title: (copy) => copy == 1 ? 'Log' : 'Log, copy $copy',
      content: 'theirs',
      label: ItemLabel.none,
    );

    test('is filed under the first free title, in a folder that is there', () {
      fakeAsync((async) {
        folders.nearest = 'above';
        writer.file(() async => copy());
        async.flushMicrotasks();
        expect(notes.rows['new-1'], ('Log, copy 2', 'theirs'));
        expect(notes.folderOf['new-1'], 'above');
      });
    });

    test('is not filed again once the page did', () {
      fakeAsync((async) {
        writer.file(() async => null);
        async.flushMicrotasks();
        expect(notes.rows, hasLength(1));
      });
    });
  });

  group('a text a merge is still to announce', () {
    void listen() => writer.fileArriving(
      'a',
      held: 'alpha typed',
      copy: (change, text) => (
        folderId: change.folderId ?? 'f',
        title: (copy) => 'Log, theirs $copy',
        content: text,
        label: ItemLabel.none,
      ),
    );

    void announce(
      String? text, {
      String id = 'a',
      bool remote = true,
      NoteChangeType type = NoteChangeType.updated,
    }) => notes.announce(
      NoteChange(type: type, noteId: id, remote: remote, remoteContent: text),
    );

    test('is filed when it comes, once, and nothing is held until then', () {
      fakeAsync((async) {
        listen();
        async.elapse(const Duration(hours: 1));
        expect(unsavedWork.hasUnwritten, isFalse);
        expect(async.pendingTimers, isEmpty);

        announce('not of this note', id: 'b');
        announce('typed here', remote: false);
        announce(null, type: NoteChangeType.moved);
        async.flushMicrotasks();
        expect(notes.rows, hasLength(1));

        announce('theirs');
        announce('theirs, later');
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Log', 'alpha'),
          'new-1': ('Log, theirs 1', 'theirs'),
        });
        expect(notes.isHeard, isFalse);
      });
    });

    test('is no copy where it is what the page had last, or a delete', () {
      fakeAsync((async) {
        listen();
        announce('alpha typed');
        async.flushMicrotasks();
        listen();
        announce(null, type: NoteChangeType.deleted);
        async.flushMicrotasks();
        expect(notes.rows, hasLength(1));
        expect(notes.isHeard, isFalse);
      });
    });

    test('is held like any other once it is here', () {
      fakeAsync((async) {
        notes.failsCreates = true;
        listen();
        announce('theirs');
        async.flushMicrotasks();
        expect(unsavedWork.hasUnwritten, isTrue);

        notes.failsCreates = false;
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows['new-1'], ('Log, theirs 1', 'theirs'));
      });
    });

    test('is not listened for in the next database', () {
      fakeAsync((async) {
        listen();
        expect(notes.isHeard, isTrue);
        DatabaseLifecycle.notifyDatabaseSwitching();
        expect(notes.isHeard, isFalse);
        announce('theirs');
        async.flushMicrotasks();
        expect(notes.rows, hasLength(1));
      });
    });
  });

  group('a write that fails', () {
    test('is tried again after 2, 4 and 8 seconds, then by every flush, '
        'until it lands', () {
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
      });
    });

    test('is tried again when the app goes to the background and when it '
        'comes back, and the app is watched no longer than that', () {
      fakeAsync((async) {
        void goTo(AppLifecycleState state) {
          binding.handleAppLifecycleStateChanged(state);
          async.flushMicrotasks();
        }

        goTo(AppLifecycleState.resumed);
        notes.fails = true;
        write();
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 4);

        goTo(AppLifecycleState.inactive);
        expect(notes.updates, 4);
        goTo(AppLifecycleState.hidden);
        expect(notes.updates, 5);
        goTo(AppLifecycleState.paused);
        goTo(AppLifecycleState.hidden);
        notes.fails = false;
        goTo(AppLifecycleState.inactive);
        expect(notes.updates, 6);
        expect(notes.rows['a'], ('Log', 'alpha typed'));

        goTo(AppLifecycleState.resumed);
        goTo(AppLifecycleState.inactive);
        goTo(AppLifecycleState.hidden);
        goTo(AppLifecycleState.inactive);
        goTo(AppLifecycleState.resumed);
        expect(notes.updates, 6);
      });
    });

    test('is unwritten work until it lands', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.elapse(const Duration(minutes: 1));
        expect(unsavedWork.hasUnwritten, isTrue);

        notes.fails = false;
        unawaited(unsavedWork.flushAll());
        async.flushMicrotasks();
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });
  });

  group('a flush', () {
    test('waits for a write under way and starts no second one', () {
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

    test('under way when the text is handed over waits for it too', () {
      fakeAsync((async) {
        final page = Completer<void>();
        final leave = unsavedWork.register(() => page.future);
        var flushed = false;
        unawaited(unsavedWork.flushAll().then((_) => flushed = true));
        final gate = notes.gate = Completer<void>();
        write();
        leave();
        page.complete();
        async.flushMicrotasks();
        expect(flushed, isFalse);

        gate.complete();
        async.flushMicrotasks();
        expect(flushed, isTrue);
        expect(notes.rows['a'], ('Log', 'alpha typed'));
      });
    });
  });

  group('a database switch', () {
    test('lets go of what is held, and of its timers', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.flushMicrotasks();
        DatabaseLifecycle.notifyDatabaseSwitching();
        expect(async.pendingTimers, isEmpty);

        notes.fails = false;
        unawaited(unsavedWork.flushAll());
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 1);
        expect(notes.rows, {'a': ('Log', 'alpha')});
      });
    });

    test('during a try stops it short of the write', () {
      fakeAsync((async) {
        final gate = notes.readGate = Completer<void>();
        write();
        async.flushMicrotasks();
        DatabaseLifecycle.notifyDatabaseSwitching();
        gate.complete();
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 0);
        expect(notes.rows, {'a': ('Log', 'alpha')});
      });
    });

    test('is heard again for a text held after it', () {
      fakeAsync((async) {
        DatabaseLifecycle.notifyDatabaseSwitching();
        notes.fails = true;
        write();
        async.flushMicrotasks();
        DatabaseLifecycle.notifyDatabaseSwitching();
        expect(async.pendingTimers, isEmpty);
      });
    });
  });

  // A page without the writer only logs what it lets go, and no test runs the
  // app's registrations.
  test('the app registers the writer', () {
    expect(
      File('lib/core/di/injection.dart').readAsStringSync(),
      contains('getIt.registerSingleton<LateNoteWriter>('),
    );
  });
}

class _Folders extends Fake implements FolderStorageService {
  /// The answer for every folder, null for the folder itself.
  String? nearest;

  @override
  Future<String> nearestLiveFolderId(String folderId) async =>
      nearest ?? folderId;
}

/// One folder's notes in memory, under the real service's title rule.
class _Notes extends Fake implements NoteStorageService {
  final Map<String, (String title, String content)> rows = {};
  final Map<String, String> folderOf = {};
  final Set<String> deleted = {};

  /// Updates asked for, the failed ones included.
  int updates = 0;
  bool fails = false;
  bool failsCreates = false;
  Completer<void>? gate;
  Completer<void>? readGate;
  int _created = 0;

  final _changes = StreamController<NoteChange>.broadcast(sync: true);
  void announce(NoteChange change) => _changes.add(change);
  bool get isHeard => _changes.hasListener;

  @override
  Stream<NoteChange> get changes => _changes.stream;

  void put(String id, String content, {required String title}) =>
      rows[id] = (title, content);

  NoteMetadata _metadata(String id) => NoteMetadata(
    id: id,
    folderId: folderOf[id] ?? 'f',
    title: rows[id]!.$1,
    preview: '',
    contentLength: rows[id]!.$2.length,
    chunkCount: 1,
    isCompressed: false,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  @override
  Future<NoteMetadata?> getNoteMetadata(String noteId) async {
    await readGate?.future;
    return rows.containsKey(noteId) && !deleted.contains(noteId)
        ? _metadata(noteId)
        : null;
  }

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
    if (failsCreates) throw StateError('createNote failed');
    await _refuseTaken(title);
    final id = 'new-${++_created}';
    folderOf[id] = folderId;
    put(id, content, title: title);
    return _metadata(id);
  }

  @override
  Future<NoteMetadata?> updateNote({
    required String noteId,
    String? title,
    String? content,
    NoteMetadata? current,
    String? onlyOver,
  }) async {
    updates++;
    await gate?.future;
    if (fails) throw StateError('updateNote failed');
    if (deleted.contains(noteId)) return null;
    if (title != null) await _refuseTaken(title, except: noteId);
    final row = rows[noteId]!;
    if (onlyOver != null && row.$2 != onlyOver) return null;
    put(noteId, content ?? row.$2, title: title ?? row.$1);
    return _metadata(noteId);
  }
}
