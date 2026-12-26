import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppLifecycleState;

import 'package:fake_async/fake_async.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/services/duplicate_name_exception.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/late_note_writer.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/sync/open_note_registry.dart';
import 'package:anta/services/unsaved_work_registry.dart';

import '../support/mac_layout_variant.dart';

/// What a page left unwritten, written behind it: where it lands, under which
/// title, what it is never written over, and what becomes of a write that
/// fails.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late _Notes notes;
  late _Folders folders;
  late UnsavedWorkRegistry unsavedWork;
  late int quitsHeld;
  late LateNoteWriter writer;

  setUp(() {
    notes = _Notes()..put('a', 'alpha', title: 'Log');
    folders = _Folders();
    unsavedWork = UnsavedWorkRegistry();
    quitsHeld = 0;
    writer = LateNoteWriter(
      notes: notes,
      folders: folders,
      unsavedWork: unsavedWork,
      onQuitHeld: () => quitsHeld++,
    );
  });

  /// Hands over a page whose note held 'alpha' under 'Log' when it last
  /// loaded or saved it.
  void write({
    String? noteId = 'a',
    String title = 'Log',
    String content = 'alpha typed',
    int? database,
  }) => writer.write(
    (
      title: title,
      content: content,
      settled: () async => (
        noteId: noteId,
        title: title != 'Log',
        body: content != 'alpha',
        isBaseline: (String title, String content) =>
            title == 'Log' && content == 'alpha',
      ),
    ),
    folderId: 'f',
    database: database ?? LateNoteWriter.openDatabase,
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

    test('a title alone leaves the body alone', () {
      fakeAsync((async) {
        write(title: 'Squat log', content: 'alpha');
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Squat log', 'alpha')});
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

    test('the row was renamed', () {
      fakeAsync((async) {
        notes.put('a', 'alpha', title: 'Renamed');
        write();
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Renamed', 'alpha'),
          'new-1': ('Log', 'alpha typed'),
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
        writer.file(() async => copy(), database: LateNoteWriter.openDatabase);
        async.flushMicrotasks();
        expect(notes.rows['new-1'], ('Log, copy 2', 'theirs'));
        expect(notes.folderOf['new-1'], 'above');
      });
    });

    test('is not filed again once the page did', () {
      fakeAsync((async) {
        writer.file(() async => null, database: LateNoteWriter.openDatabase);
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

    testWidgets('holds a quit of the Mac app, which tries once more', (
      tester,
    ) async {
      useMacLayout(tester);
      const window = MethodChannel(MacWindow.channelName);
      final messenger = tester.binding.defaultBinaryMessenger
        ..setMockMethodCallHandler(window, (call) async => null);
      addTearDown(() => messenger.setMockMethodCallHandler(window, null));
      notes.fails = true;
      write();
      await tester.pump(const Duration(seconds: 20));
      expect(notes.updates, 4);

      Future<bool?> askToQuit() async {
        bool? answer;
        unawaited(QuitGuard.instance.mayQuit().then((may) => answer = may));
        await tester.pump();
        return answer;
      }

      expect(await askToQuit(), isFalse);
      expect(notes.updates, 5);
      expect(quitsHeld, 1);

      notes.fails = false;
      expect(await askToQuit(), isTrue);
      expect(notes.rows['a'], ('Log', 'alpha typed'));
      expect(quitsHeld, 1);
      expect(QuitGuard.instance.isEmpty, isTrue);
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

    test('before the hand-over has the text let go at once', () {
      fakeAsync((async) {
        final database = LateNoteWriter.openDatabase;
        DatabaseLifecycle.notifyDatabaseSwitching();
        write(database: database);
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 0);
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
    ({String title, String content})? onlyOver,
  }) async {
    updates++;
    await gate?.future;
    if (fails) throw StateError('updateNote failed');
    if (deleted.contains(noteId)) return null;
    if (title != null) await _refuseTaken(title, except: noteId);
    final row = rows[noteId]!;
    if (onlyOver != null && row != (onlyOver.title, onlyOver.content)) {
      return null;
    }
    put(noteId, content ?? row.$2, title: title ?? row.$1);
    return _metadata(noteId);
  }
}
