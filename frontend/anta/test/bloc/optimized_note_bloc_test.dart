import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/optimized_note/optimized_note_bloc.dart';
import 'package:anta/bloc/optimized_note/optimized_note_event.dart';
import 'package:anta/bloc/optimized_note/optimized_note_state.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/utils/bloc_helpers.dart';

/// Paging, reloading and bulk deleting, with storage scripted.
///
/// The fake `extends` the real service over a lazily-opened in-memory
/// database, the way [search_bloc_test] does: every method the bloc calls is
/// overridden, so nothing here reaches SQLite, and the service can still grow
/// members without a wall of `UnimplementedError` stubs going stale.
class _FakeNoteStorage extends NoteStorageService {
  _FakeNoteStorage(NoteRepository repository) : super(repository: repository);

  List<NoteMetadata> all = const [];
  final List<({int page, int pageSize})> loads = [];
  final List<bool> ownOnlyAsked = [];
  final List<List<String>> bulkDeletes = [];
  final List<List<String>> preloads = [];
  final List<({String id, ItemLabel label})> labels = [];
  final List<({List<String> ids, ItemLabel label})> bulkLabels = [];

  /// How many of the next loads should throw, for the failure paths.
  int failNextLoads = 0;

  /// Set to make every label write throw, for the error path.
  bool failLabels = false;

  /// Set to make every create throw, for the error path.
  bool failCreates = false;

  /// Parks the next read, so a test can land another event while it is out.
  Completer<void>? loadGate;

  /// The change stream the bloc follows, which a test feeds by hand.
  final StreamController<NoteChange> changeEvents =
      StreamController<NoteChange>.broadcast();

  @override
  Stream<NoteChange> get changes => changeEvents.stream;

  @override
  Future<PaginatedNotes> loadNotesPaginated({
    String? folderId,
    int page = 1,
    int pageSize = NoteStorageService.defaultPageSize,
    NotesSortOrder sortOrder = NotesSortOrder.updatedDesc,
    bool ownOnly = false,
  }) async {
    loads.add((page: page, pageSize: pageSize));
    ownOnlyAsked.add(ownOnly);
    if (failNextLoads > 0) {
      failNextLoads--;
      throw StateError('storage unavailable');
    }
    final gate = loadGate;
    if (gate != null) await gate.future;
    final start = (page - 1) * pageSize;
    final slice = all.skip(start).take(pageSize).toList(growable: false);
    return PaginatedNotes(
      notes: slice,
      currentPage: page,
      totalPages: (all.length / pageSize).ceil(),
      totalCount: all.length,
      hasMore: start + slice.length < all.length,
    );
  }

  @override
  Future<void> deleteNotes(List<String> noteIds) async {
    bulkDeletes.add(noteIds);
    all = [
      for (final note in all)
        if (!noteIds.contains(note.id)) note,
    ];
  }

  @override
  Future<NoteMetadata?> setNoteLabel(String noteId, ItemLabel label) async {
    labels.add((id: noteId, label: label));
    if (failLabels) throw StateError('storage unavailable');
    final index = all.indexWhere((note) => note.id == noteId);
    if (index < 0) return null;
    final updated = all[index].copyWith(label: label);
    all = [...all]..[index] = updated;
    return updated;
  }

  @override
  Future<int> setLabelForNotes(List<String> noteIds, ItemLabel label) async {
    bulkLabels.add((ids: noteIds, label: label));
    if (failLabels) throw StateError('storage unavailable');
    all = [
      for (final note in all)
        if (noteIds.contains(note.id)) note.copyWith(label: label) else note,
    ];
    return noteIds.length;
  }

  @override
  Future<NoteMetadata> createNote({
    required String folderId,
    required String title,
    required String content,
    ItemLabel label = ItemLabel.none,
  }) async {
    if (failCreates) throw StateError('storage unavailable');
    final note = _note(all.length);
    all = [...all, note];
    return note;
  }

  @override
  void preloadContent(List<String> noteIds) => preloads.add(noteIds);

  @override
  Future<LazyNote?> loadNoteWithContent(String noteId) async {
    final index = all.indexWhere((note) => note.id == noteId);
    if (index < 0) return null;
    return LazyNote(metadata: all[index], content: '', isContentLoaded: true);
  }

  @override
  void dispose() {}
}

NoteMetadata _note(int index) {
  final now = DateTime(2026, 9, 7);
  return NoteMetadata(
    id: 'n${index.toString().padLeft(3, '0')}',
    folderId: 'f1',
    title: 'Session $index',
    preview: '',
    contentLength: 0,
    chunkCount: 0,
    isCompressed: false,
    createdAt: now,
    updatedAt: now,
  );
}

void main() {
  late AppDatabase db;
  late _FakeNoteStorage storage;

  setUpAll(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDownAll(() async => db.close());

  setUp(() {
    storage = _FakeNoteStorage(NoteRepository(database: db));
    storage.all = [for (var i = 0; i < 60; i++) _note(i)];
  });

  OptimizedNoteBloc buildBloc() => OptimizedNoteBloc(storageService: storage);

  List<String> idsIn(OptimizedNoteState state) => [
    for (final note in (state as OptimizedNoteLoaded).paginatedNotes.notes)
      note.id,
  ];

  Future<OptimizedNoteBloc> openedOnPageOne() async {
    final bloc = buildBloc();
    bloc.add(const LoadNotesPaginated(folderId: 'f1', pageSize: 20));
    await pumpEventQueue();
    return bloc;
  }

  group('a change from elsewhere', () {
    Future<int> reloadsAfter(NoteChange change) async {
      final bloc = await openedOnPageOne();
      addTearDown(bloc.close);
      final before = storage.loads.length;
      storage.changeEvents.add(change);
      await Future<void>.delayed(Duration.zero);
      await pumpEventQueue();
      return storage.loads.length - before;
    }

    test('a remote move out of the shown folder refreshes it', () async {
      final reloads = await reloadsAfter(
        const NoteChange(
          type: NoteChangeType.moved,
          noteId: 'n001',
          folderId: 'f2',
          sourceFolderId: 'f1',
          remote: true,
        ),
      );

      expect(reloads, 1);
    });

    test('an update in another folder leaves the shown one alone', () async {
      final reloads = await reloadsAfter(
        const NoteChange(
          type: NoteChangeType.updated,
          noteId: 'n001',
          folderId: 'f2',
          remote: true,
        ),
      );

      expect(reloads, 0);
    });
  });

  group('load more', () {
    test('a failed load-more does not skip a page', () async {
      final bloc = await openedOnPageOne();

      storage.failNextLoads = 1;
      bloc.add(const LoadMoreNotes(folderId: 'f1'));
      await pumpEventQueue();

      expect(idsIn(bloc.state), hasLength(20));
      expect(NoteStateHelper.isLoadingMore(bloc.state), isFalse);

      storage.loads.clear();
      bloc.add(const LoadMoreNotes(folderId: 'f1'));
      await pumpEventQueue();

      expect(
        storage.loads.map((load) => load.page),
        [2],
        reason:
            'the page counter must not advance on a read that threw, or the '
            'rows the failed page held are never fetched at all',
      );
      expect(idsIn(bloc.state), hasLength(40));
      expect(idsIn(bloc.state).toSet(), hasLength(40));
      await bloc.close();
    });

    test('a successful load-more appends the next page once', () async {
      final bloc = await openedOnPageOne();

      bloc.add(const LoadMoreNotes(folderId: 'f1'));
      await pumpEventQueue();

      expect(idsIn(bloc.state), hasLength(40));
      expect(idsIn(bloc.state).first, 'n000');
      expect(idsIn(bloc.state).last, 'n039');
      await bloc.close();
    });

    test('follows the list, which a refresh answered after a page that came '
        'meanwhile puts back to fewer', () async {
      final bloc = await openedOnPageOne();
      final page = storage.loadGate = Completer<void>();
      bloc.add(const LoadMoreNotes(folderId: 'f1'));
      await pumpEventQueue();
      final refresh = storage.loadGate = Completer<void>();
      bloc.add(const RefreshNotes(folderId: 'f1'));
      await pumpEventQueue();
      storage.loadGate = null;

      page.complete();
      await pumpEventQueue();
      expect(idsIn(bloc.state), hasLength(40));
      refresh.complete();
      await pumpEventQueue();
      expect(idsIn(bloc.state), hasLength(20));

      storage.loads.clear();
      bloc.add(const LoadMoreNotes(folderId: 'f1'));
      await pumpEventQueue();
      expect(storage.loads, [(page: 2, pageSize: 20)]);
      expect(idsIn(bloc.state), [
        for (final note in storage.all.take(40)) note.id,
      ]);
      await bloc.close();
    });
  });

  group('reloading a list that has grown', () {
    test('re-reads every page already loaded, in one query', () async {
      final bloc = await openedOnPageOne();
      bloc.add(const LoadMoreNotes(folderId: 'f1'));
      await pumpEventQueue();

      storage.loads.clear();
      bloc.add(const LoadNotesPaginated(folderId: 'f1', pageSize: 20));
      await pumpEventQueue();

      expect(
        storage.loads,
        [(page: 1, pageSize: 40)],
        reason:
            'a reload asking for page 1 alone is what made a paginated list '
            'shrink back to twenty rows after a pop',
      );
      expect(idsIn(bloc.state), hasLength(40));
      await bloc.close();
    });

    test('the next load-more still continues where the list ends', () async {
      final bloc = await openedOnPageOne();
      bloc.add(const LoadMoreNotes(folderId: 'f1'));
      await pumpEventQueue();
      bloc.add(const LoadNotesPaginated(folderId: 'f1', pageSize: 20));
      await pumpEventQueue();

      storage.loads.clear();
      bloc.add(const LoadMoreNotes(folderId: 'f1'));
      await pumpEventQueue();

      expect(storage.loads, [(page: 3, pageSize: 20)]);
      expect(idsIn(bloc.state), hasLength(60));
      expect(idsIn(bloc.state).toSet(), hasLength(60));
      await bloc.close();
    });

    test('a different page size starts the list over', () async {
      final bloc = await openedOnPageOne();
      bloc.add(const LoadMoreNotes(folderId: 'f1'));
      await pumpEventQueue();

      storage.loads.clear();
      bloc.add(const LoadNotesPaginated(folderId: 'f1', pageSize: 50));
      await pumpEventQueue();

      expect(storage.loads, [(page: 1, pageSize: 50)]);
      await bloc.close();
    });

    test('a refresh keeps the pages too', () async {
      final bloc = await openedOnPageOne();
      bloc.add(const LoadMoreNotes(folderId: 'f1'));
      await pumpEventQueue();

      storage.loads.clear();
      bloc.add(const RefreshNotes(folderId: 'f1'));
      await pumpEventQueue();

      expect(storage.loads, [(page: 1, pageSize: 40)]);
      await bloc.close();
    });
  });

  group('another order, asked for while the list is read in the one before', () {
    for (final (what, event) in [
      ('refresh', const RefreshNotes(folderId: 'f1')),
      (
        'load',
        const LoadNotesPaginated(
          folderId: 'f1',
          pageSize: 20,
          sortOrder: NotesSortOrder.createdAsc,
        ),
      ),
    ]) {
      for (final (how, asked) in [
        (
          'asked for anew',
          const LoadNotesPaginated(
            folderId: 'f1',
            pageSize: 20,
            sortOrder: NotesSortOrder.titleAsc,
          ),
        ),
        (
          'come back to',
          const ReturnToNotes(
            folderId: 'f1',
            sortOrder: NotesSortOrder.titleAsc,
            pages: 1,
          ),
        ),
      ]) {
        for (final isFirst in [true, false]) {
          test('is not answered by that $what, which comes '
              '${isFirst ? 'before' : 'after'} its own, $how', () async {
            final bloc = await openedOnPageOne();
            final before = storage.loadGate = Completer<void>();
            bloc.add(event);
            await pumpEventQueue();
            final own = storage.loadGate = Completer<void>();
            bloc.add(asked);
            await pumpEventQueue();
            storage.loadGate = null;

            final answers = <OptimizedNoteState>[];
            final states = bloc.stream.listen(answers.add);
            // A read answers with what is stored as it is let go. Neither
            // brings the rows on hand, which would be no answer to hear.
            final rows = storage.all.reversed.toList();
            final otherRows = [...storage.all.skip(1), storage.all.first];
            storage.all = isFirst ? otherRows : rows;
            (isFirst ? before : own).complete();
            await pumpEventQueue();
            storage.all = isFirst ? rows : otherRows;
            (isFirst ? own : before).complete();
            await pumpEventQueue();
            expect(answers, hasLength(1));
            expect(idsIn(bloc.state).first, rows.first.id);
            await states.cancel();
            await bloc.close();
          });
        }
      }
    }

    test('keeps its rows though that load fails after them, and shows the '
        'failure of its own', () async {
      final bloc = await openedOnPageOne();
      final before = storage.loadGate = Completer<void>();
      bloc.add(
        const LoadNotesPaginated(
          folderId: 'f1',
          pageSize: 20,
          sortOrder: NotesSortOrder.createdAsc,
        ),
      );
      await pumpEventQueue();
      storage.loadGate = null;
      const asked = LoadNotesPaginated(
        folderId: 'f1',
        pageSize: 20,
        sortOrder: NotesSortOrder.titleAsc,
      );
      bloc.add(asked);
      await pumpEventQueue();
      final rows = bloc.state;
      expect(rows, isA<OptimizedNoteLoaded>());
      before.completeError(StateError('storage unavailable'));
      await pumpEventQueue();
      expect(bloc.state, same(rows));

      storage.failNextLoads = 1;
      bloc.add(asked);
      await pumpEventQueue();
      expect(bloc.state, isA<OptimizedNoteError>());
      await bloc.close();
    });

    test('shows the failure where neither that load nor its own brings rows, '
        'whichever fails first', () async {
      for (final isFirst in [true, false]) {
        final bloc = await openedOnPageOne();
        final before = storage.loadGate = Completer<void>();
        bloc.add(
          const LoadNotesPaginated(
            folderId: 'f1',
            pageSize: 20,
            sortOrder: NotesSortOrder.createdAsc,
          ),
        );
        await pumpEventQueue();
        final own = storage.loadGate = Completer<void>();
        bloc.add(
          const ReturnToNotes(
            folderId: 'f1',
            sortOrder: NotesSortOrder.titleAsc,
            pages: 1,
          ),
        );
        await pumpEventQueue();
        storage.loadGate = null;
        for (final load in isFirst ? [before, own] : [own, before]) {
          load.completeError(StateError('storage unavailable'));
          await pumpEventQueue();
        }
        expect(bloc.state, isA<OptimizedNoteError>(), reason: '$isFirst');
        await bloc.close();
      }
    });
  });

  group('a list of the person\'s own (Recent, share surfaces D17)', () {
    test('asks its load-more and its refresh for her own notes too, and a '
        'list of everything stops asking', () async {
      final bloc = buildBloc();
      bloc.add(
        const LoadNotesPaginated(folderId: null, pageSize: 20, ownOnly: true),
      );
      await pumpEventQueue();
      bloc.add(const LoadMoreNotes());
      await pumpEventQueue();
      bloc.add(const RefreshNotes());
      await pumpEventQueue();
      expect(storage.ownOnlyAsked, [true, true, true]);

      storage.ownOnlyAsked.clear();
      bloc.add(const LoadNotesPaginated(folderId: null, pageSize: 20));
      await pumpEventQueue();
      expect(
        storage.ownOnlyAsked,
        [false],
        reason: 'All notes after Recent is a new list, not the same one',
      );
      await bloc.close();
    });
  });

  group('bulk delete', () {
    test('is one service call and one reload, not one per item', () async {
      final bloc = await openedOnPageOne();
      storage.loads.clear();

      bloc.add(const DeleteOptimizedNotes(['n000', 'n001', 'n002']));
      await pumpEventQueue();

      expect(storage.bulkDeletes, [
        ['n000', 'n001', 'n002'],
      ]);
      expect(
        storage.loads,
        hasLength(1),
        reason: 'one delete, one reload — the loop cost a reload per row',
      );
      expect(idsIn(bloc.state).contains('n000'), isFalse);
      await bloc.close();
    });

    test('an empty selection touches neither storage nor the list', () async {
      final bloc = await openedOnPageOne();
      storage.loads.clear();

      bloc.add(const DeleteOptimizedNotes([]));
      await pumpEventQueue();

      expect(storage.bulkDeletes, isEmpty);
      expect(storage.loads, isEmpty);
      await bloc.close();
    });
  });

  group('labelling', () {
    test('one note reaches storage and the list reloads behind it', () async {
      final bloc = await openedOnPageOne();
      storage.loads.clear();

      bloc.add(
        const SetOptimizedNoteLabel(noteId: 'n000', label: ItemLabel.red),
      );
      await pumpEventQueue();

      expect(storage.labels, [(id: 'n000', label: ItemLabel.red)]);
      expect(
        storage.loads,
        hasLength(1),
        reason: 'the event ends in a RefreshNotes so the row repaints',
      );
      final first =
          (bloc.state as OptimizedNoteLoaded).paginatedNotes.notes.first;
      expect(first.label, ItemLabel.red);
      await bloc.close();
    });

    test('a selection is one bulk call and one reload', () async {
      final bloc = await openedOnPageOne();
      storage.loads.clear();

      bloc.add(
        const SetOptimizedNotesLabel(
          noteIds: ['n000', 'n001', 'n002'],
          label: ItemLabel.blue,
        ),
      );
      await pumpEventQueue();

      expect(storage.bulkLabels, hasLength(1));
      expect(storage.bulkLabels.single.ids, ['n000', 'n001', 'n002']);
      expect(storage.bulkLabels.single.label, ItemLabel.blue);
      expect(storage.loads, hasLength(1));
      expect(idsIn(bloc.state).take(3), [
        'n000',
        'n001',
        'n002',
      ], reason: 'a colour never reorders the list');
      await bloc.close();
    });

    test('an empty selection touches neither storage nor the list', () async {
      final bloc = await openedOnPageOne();
      storage.loads.clear();

      bloc.add(
        const SetOptimizedNotesLabel(noteIds: [], label: ItemLabel.blue),
      );
      await pumpEventQueue();

      expect(storage.bulkLabels, isEmpty);
      expect(storage.loads, isEmpty);
      await bloc.close();
    });

    test('a throwing write reports the folder it failed in', () async {
      final bloc = await openedOnPageOne();
      storage.failLabels = true;

      bloc.add(
        const SetOptimizedNoteLabel(noteId: 'n000', label: ItemLabel.red),
      );
      await pumpEventQueue();

      expect(bloc.state, isA<OptimizedNoteError>());
      expect((bloc.state as OptimizedNoteError).folderId, 'f1');
      await bloc.close();
    });

    test('a throwing bulk write reports the folder it failed in', () async {
      final bloc = await openedOnPageOne();
      storage.failLabels = true;

      bloc.add(
        const SetOptimizedNotesLabel(noteIds: ['n000'], label: ItemLabel.red),
      );
      await pumpEventQueue();

      expect(bloc.state, isA<OptimizedNoteError>());
      expect((bloc.state as OptimizedNoteError).folderId, 'f1');
      await bloc.close();
    });
  });

  group('preloading', () {
    test('reaches storage through the bloc, not past it', () async {
      final bloc = await openedOnPageOne();

      bloc.add(const PreloadNoteContent(['n000', 'n001']));
      await pumpEventQueue();

      expect(storage.preloads, [
        ['n000', 'n001'],
      ]);
      await bloc.close();
    });

    test('emits nothing, so no list rebuilds for a cache warm-up', () async {
      final bloc = await openedOnPageOne();
      final before = bloc.state;
      final emitted = <OptimizedNoteState>[];
      final sub = bloc.stream.listen(emitted.add);

      bloc.add(const PreloadNoteContent(['n000']));
      await pumpEventQueue();

      expect(emitted, isEmpty);
      expect(bloc.state, same(before));
      await sub.cancel();
      await bloc.close();
    });
  });

  group('a create someone waits for', () {
    CreateOptimizedNote create(Completer<NoteMetadata?> done) => CreateOptimizedNote(
      folderId: 'f1',
      title: '',
      content: 'draft',
      completer: done,
    );

    test('completes once the state announcing the note is out', () async {
      final bloc = buildBloc();
      addTearDown(bloc.close);
      final heard = <OptimizedNoteState>[];
      final sub = bloc.stream.listen(heard.add);
      addTearDown(sub.cancel);

      final done = Completer<NoteMetadata?>();
      bloc.add(create(done));
      await done.future;

      expect(heard.single, isA<OptimizedNoteCreated>());
    });

    test('is handed the error when storage throws', () async {
      storage.failCreates = true;
      final bloc = buildBloc();
      addTearDown(bloc.close);

      final done = Completer<NoteMetadata?>();
      bloc.add(create(done));

      await expectLater(done.future, throwsStateError);
      expect(bloc.state, isA<OptimizedNoteError>());
    });
  });

  group("loading a note's content", () {
    test('the same unchanged note asked for twice is answered twice', () async {
      // Nothing moves the bloc between the two asks — the calendar reopening
      // a linked note — so without a stamp the second answer equals the
      // first and `emit` drops it, while the editor that asked shows nothing
      // until it lands.
      final bloc = buildBloc();
      final emitted = <OptimizedNoteState>[];
      final sub = bloc.stream.listen(emitted.add);

      bloc.add(const LoadNoteContent('n001'));
      await pumpEventQueue();
      bloc.add(const LoadNoteContent('n001'));
      await pumpEventQueue();

      final answers = emitted.whereType<OptimizedNoteContentLoaded>().toList();
      expect(answers, hasLength(2));
      expect(answers.map((s) => s.note.id), everyElement('n001'));
      await sub.cancel();
      await bloc.close();
    });
  });

  // A folder page back in front (third review, item 4).
  group('a folder page coming back', () {
    test('re-aims the bloc at its folder, as deep as it had read, straight '
        'to Loaded', () async {
      final bloc = await openedOnPageOne();
      // A subfolder's page opened over it.
      bloc.add(const LoadNotesPaginated(folderId: 'f2', pageSize: 20));
      await pumpEventQueue();
      storage.loads.clear();
      final seen = <OptimizedNoteState>[];
      final sub = bloc.stream.listen(seen.add);

      bloc.add(
        const ReturnToNotes(
          folderId: 'f1',
          sortOrder: NotesSortOrder.updatedDesc,
          pages: 2,
        ),
      );
      await pumpEventQueue();
      await sub.cancel();

      expect(seen.whereType<OptimizedNoteLoading>(), isEmpty);
      expect(storage.loads, [(page: 1, pageSize: 40)]);
      expect((bloc.state as OptimizedNoteLoaded).folderId, 'f1');
      expect(idsIn(bloc.state), hasLength(40));
      expect(bloc.isAimedAt('f1', NotesSortOrder.updatedDesc), isTrue);

      // Its changes reach it again.
      storage.loads.clear();
      storage.changeEvents.add(
        const NoteChange(
          type: NoteChangeType.updated,
          noteId: 'n000',
          folderId: 'f1',
        ),
      );
      await pumpEventQueue();
      expect(storage.loads, isNotEmpty);
      await bloc.close();
    });

    // The page came back and a subfolder was opened at once: the return's
    // read lands after the subfolder's load re-aimed the bloc.
    test(
      'a return overtaken by another folder\'s load emits nothing',
      () async {
        final bloc = await openedOnPageOne();
        final gate = Completer<void>();
        storage.loadGate = gate;
        bloc.add(
          const ReturnToNotes(
            folderId: 'f1',
            sortOrder: NotesSortOrder.updatedDesc,
            pages: 2,
          ),
        );
        await pumpEventQueue();
        storage.loadGate = null;
        bloc.add(const LoadNotesPaginated(folderId: 'f2', pageSize: 20));
        await pumpEventQueue();
        expect((bloc.state as OptimizedNoteLoaded).folderId, 'f2');

        gate.complete();
        await pumpEventQueue();

        final state = bloc.state as OptimizedNoteLoaded;
        expect(state.folderId, 'f2');
        expect(state.paginatedNotes.notes, hasLength(20));
        expect(bloc.isAimedAt('f2', NotesSortOrder.updatedDesc), isTrue);
        await bloc.close();
      },
    );

    // On a phone one bloc serves every page. A subfolder's was left while its
    // notes were still being read, and the page beneath has its rows; or
    // another page lay over this one during its own first load, whose answer
    // is still to come.
    for (final (whose, loading) in [('another list\'s', 'f2'), ('its', 'f1')]) {
      test('a return that fails over $whose load says nothing', () async {
        final bloc = await openedOnPageOne();
        final gate = Completer<void>();
        storage.loadGate = gate;
        bloc.add(LoadNotesPaginated(folderId: loading, pageSize: 20));
        await pumpEventQueue();
        expect(bloc.state, OptimizedNoteLoading(folderId: loading));
        final seen = <OptimizedNoteState>[];
        final sub = bloc.stream.listen(seen.add);

        storage.failNextLoads = 1;
        bloc.add(
          const ReturnToNotes(
            folderId: 'f1',
            sortOrder: NotesSortOrder.updatedDesc,
            pages: 1,
          ),
        );
        await pumpEventQueue();

        expect(storage.failNextLoads, 0, reason: 'the return read, and failed');
        expect(seen, isEmpty);

        gate.complete();
        await pumpEventQueue();
        expect(bloc.state, isA<OptimizedNoteLoaded>());
        await sub.cancel();
        await bloc.close();
      });
    }

    test(
      'a peek answers the notes and neither emits nor moves the aim',
      () async {
        final bloc = await openedOnPageOne();
        final seen = <OptimizedNoteState>[];
        final sub = bloc.stream.listen(seen.add);

        final done = Completer<PaginatedNotes>();
        bloc.add(
          PeekNotes(
            folderId: 'covered',
            sortOrder: NotesSortOrder.titleAsc,
            done: done,
          ),
        );
        final answer = await done.future;
        await pumpEventQueue();
        await sub.cancel();

        expect(answer.notes, hasLength(20));
        expect(seen, isEmpty);
        expect(bloc.isAimedAt('f1', NotesSortOrder.updatedDesc), isTrue);
        await bloc.close();
      },
    );
  });
}
