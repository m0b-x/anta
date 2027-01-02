import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/app_constants.dart';
import 'package:anta/constants/chart_limits.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/services/chart_data_service.dart';
import 'package:anta/services/chart_service.dart';

import '../database/support/db_test_support.dart';

/// The store, scripted: what it was asked to write, and what it answers.
class _FakeChartService implements ChartService {
  final List<SavedChart> created = [];
  final List<SavedChart> saved = [];

  /// The base each [save] was handed, in step with [saved].
  final List<SavedChart?> bases = [];
  final List<({String id, String name})> renamed = [];
  final List<String> deleted = [];
  final List<List<String>> reordered = [];

  /// The chart each of them moves, and by how many places where it is a step.
  final List<(String, int?)> moves = [];

  List<SavedChart> listed = const [];

  /// What [create] answers; null is a refusal — the store is full, or the
  /// draft cannot be stored readable.
  SavedChart? createAnswer;
  ChartWriteOutcome saveAnswer = ChartWriteOutcome.written;
  Object? failure;

  /// Holds a reorder's write open until completed.
  Completer<void>? reorderGate;

  /// Holds a create's write open until completed.
  Completer<void>? createGate;

  final StreamController<void> announced = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => announced.stream;

  @override
  List<SavedChart> get charts => listed;

  @override
  bool get isFull => listed.length >= ChartLimits.maxCharts;

  @override
  Future<SavedChart?> create(SavedChart draft) async {
    created.add(draft);
    await createGate?.future;
    if (failure != null) throw failure!;
    final made = createAnswer;
    if (made != null) listed = [...listed, made];
    return made;
  }

  @override
  Future<ChartWriteOutcome> save(SavedChart chart, {SavedChart? base}) async {
    saved.add(chart);
    bases.add(base);
    if (failure != null) throw failure!;
    if (saveAnswer == ChartWriteOutcome.written) {
      listed = [for (final one in listed) one.id == chart.id ? chart : one];
    }
    return saveAnswer;
  }

  /// The store's own rename, scripted: refused for a chart it does not list
  /// or cannot read, as the real one refuses on the row.
  @override
  Future<ChartWriteOutcome> rename(String id, String name) async {
    renamed.add((id: id, name: name));
    if (failure != null) throw failure!;
    final stored = listed.where((one) => one.id == id).firstOrNull;
    if (stored == null || !stored.isReadable) return ChartWriteOutcome.refused;
    if (saveAnswer == ChartWriteOutcome.written) {
      listed = [
        for (final one in listed) one.id == id ? one.copyWith(name: name) : one,
      ];
    }
    return saveAnswer;
  }

  @override
  Future<void> delete(String id) async {
    deleted.add(id);
    if (failure != null) throw failure!;
    listed = [
      for (final one in listed)
        if (one.id != id) one,
    ];
  }

  @override
  Future<void> reorder(
    List<String> orderedIds, {
    required String moved,
    int? by,
  }) async {
    reordered.add(orderedIds);
    moves.add((moved, by));
    await reorderGate?.future;
    if (failure != null) throw failure!;
    listed = [
      for (final id in orderedIds) ...listed.where((one) => one.id == id),
    ];
  }

  @override
  Future<void> reload() async {}

  @override
  Future<List<Map<String, dynamic>>> exportData() async => const [];

  @override
  Future<int> importData(
    List<dynamic> data, {
    Map<String, String> noteIdMap = const {},
  }) async => 0;
}

void main() {
  late _FakeChartService service;
  late ChartsBloc bloc;

  /// What the bloc's `resolve` answers: the store after a database switch.
  late _FakeChartService resolved;

  SavedChart chartOf(
    String id, {
    String name = 'Weight',
    bool readable = true,
  }) {
    final chart = SavedChart(
      id: id,
      name: name,
      source: const NotesChartSource(noteIds: ['note-1']),
      series: const [ChartSeries(key: 'kg')],
      createdAt: DateTime(2026),
    );
    if (readable) return chart;
    return SavedChart.fromRow(
      id: id,
      name: name,
      payload: 'not json at all',
      createdAt: DateTime(2026),
    );
  }

  setUp(() {
    ChartDataService.noteReads = 0;
    service = _FakeChartService()..listed = [chartOf('c1')];
    resolved = service;
    bloc = ChartsBloc(service: service, resolve: () => resolved);
  });

  tearDown(() async {
    if (!bloc.isClosed) await bloc.close();
  });

  Future<ChartsReady> open() async {
    bloc.add(const ChartsOpened());
    await pumpEventQueue();
    return bloc.state as ChartsReady;
  }

  test('opening lists the store and reads no note (N)', () async {
    final ready = await open();

    expect(ready.charts.single.id, 'c1');
    expect(ready.full, isFalse);
    expect(
      ChartDataService.noteReads,
      0,
      reason: 'a row is the chart\'s name and what it reads, never its values',
    );
  });

  test('a full store disables the bar\'s +', () async {
    service.listed = [
      for (var i = 0; i < ChartLimits.maxCharts; i++) chartOf('c$i'),
    ];
    expect((await open()).full, isTrue);
  });

  test('a create is handed over and the list comes back with it', () async {
    await open();
    service.createAnswer = chartOf('c2', name: 'Sleep');
    final done = Completer<SavedChart?>();

    bloc.add(ChartsCreateRequested(chartOf('draft'), done: done));
    await pumpEventQueue();

    expect(service.created.single.id, 'draft');
    expect((await done.future)?.id, 'c2');
    expect((bloc.state as ChartsReady).charts.map((one) => one.id), [
      'c1',
      'c2',
    ]);
  });

  test('a create the store refuses answers the press with nothing', () async {
    await open();
    service.createAnswer = null;
    final done = Completer<SavedChart?>();

    bloc.add(ChartsCreateRequested(chartOf('draft'), done: done));
    await pumpEventQueue();

    expect(await done.future, isNull);
    expect((bloc.state as ChartsReady).charts, hasLength(1));
  });

  test('a rename hands the store the id and the new name, and nothing '
      'else', () async {
    await open();
    final done = Completer<bool>();

    bloc.add(ChartsRenameRequested('c1', 'Body weight', done: done));
    await pumpEventQueue();

    expect(service.renamed.single, (id: 'c1', name: 'Body weight'));
    expect(service.saved, isEmpty, reason: 'never the list\'s whole copy');
    expect(await done.future, isTrue);
    expect((bloc.state as ChartsReady).charts.single.name, 'Body weight');
  });

  test('a chart the store does not hold answers false', () async {
    await open();
    final done = Completer<bool>();

    bloc.add(ChartsRenameRequested('gone', 'Anything', done: done));
    await pumpEventQueue();

    expect(service.saved, isEmpty);
    expect(await done.future, isFalse);
  });

  test('a chart made by a newer version is never renamed (Z)', () async {
    service.listed = [chartOf('c1', readable: false)];
    await open();
    final done = Completer<bool>();

    bloc.add(ChartsRenameRequested('c1', 'Mine now', done: done));
    await pumpEventQueue();

    expect(service.saved, isEmpty);
    expect(await done.future, isFalse);
    expect((bloc.state as ChartsReady).charts.single.name, 'Weight');
  });

  test('an unchanged name answers true', () async {
    await open();
    service.saveAnswer = ChartWriteOutcome.unchanged;
    final done = Completer<bool>();

    bloc.add(ChartsRenameRequested('c1', 'Weight', done: done));
    await pumpEventQueue();

    expect(await done.future, isTrue);
  });

  test('a refused write answers the press and keeps the list', () async {
    await open();
    service.saveAnswer = ChartWriteOutcome.refused;
    final done = Completer<bool>();

    bloc.add(ChartsRenameRequested('c1', 'Body weight', done: done));
    await pumpEventQueue();

    expect(await done.future, isFalse);
    expect((bloc.state as ChartsReady).charts.single.name, 'Weight');
  });

  test('a rename keeps an edit a pull wrote behind the store\'s list: only '
      'the name changes', () async {
    final db = await openTestDatabase();
    addTearDown(() async {
      ChartService.reset();
      await db.close();
    });
    ChartService.reset();
    final store = await ChartService.forTesting(db);
    final made = (await store.create(chartOf('draft')))!;
    await bloc.close();
    bloc = ChartsBloc(service: store, resolve: () => store);
    await open();
    // The other phone's edit, merged into the table as a pull writes it,
    // before the store's list has read it again.
    final pulled = made.copyWith(
      series: const [
        ChartSeries(key: 'fat'),
        ChartSeries(key: 'water', fold: ChartFold.average),
      ],
    );
    await db.chartDao.rewriteLive(
      made.id,
      (_) => (
        write: ChartsCompanion(payload: Value(pulled.encodePayload())),
        answer: null,
      ),
    );
    final done = Completer<bool>();

    bloc.add(ChartsRenameRequested(made.id, 'Body', done: done));

    expect(await done.future, isTrue);
    final row = (await db.chartDao.getAll()).single;
    final stored = SavedChart.fromRow(
      id: row.id,
      name: row.name,
      payload: row.payload,
      createdAt: row.createdAt,
    );
    expect(stored.name, 'Body');
    expect([for (final series in stored.series) series.key], ['fat', 'water']);
  });

  test('a delete takes the row out of the list', () async {
    await open();
    final done = Completer<bool>();

    bloc.add(ChartsDeleteRequested('c1', done: done));
    await pumpEventQueue();

    expect(service.deleted, ['c1']);
    expect(await done.future, isTrue);
    expect((bloc.state as ChartsReady).isEmpty, isTrue);
  });

  test('a write that throws answers the press and lists again', () async {
    await open();
    service.failure = StateError('the database went away');
    final done = Completer<bool>();

    bloc.add(ChartsDeleteRequested('c1', done: done));
    await pumpEventQueue();

    expect(await done.future, isFalse);
    expect((bloc.state as ChartsReady).charts, hasLength(1));
  });

  test('a store that cannot be reached lands on the problem state', () async {
    await bloc.close();
    bloc = ChartsBloc(service: Future<ChartService>.error(StateError('no db')));

    bloc.add(const ChartsOpened());
    await pumpEventQueue();

    expect(bloc.state, isA<ChartsFailed>());
  });

  test('a press is answered even where there is no store', () async {
    await bloc.close();
    bloc = ChartsBloc(service: Future<ChartService>.error(StateError('no db')));
    final created = Completer<SavedChart?>();
    final deleted = Completer<bool>();

    bloc.add(ChartsCreateRequested(chartOf('draft'), done: created));
    bloc.add(ChartsDeleteRequested('c1', done: deleted));
    await pumpEventQueue();

    // A sheet awaits this with a spinner up: unanswered, it never closes.
    expect(await created.future, isNull);
    expect(await deleted.future, isFalse);
  });

  test('a press the close dropped is answered', () async {
    final created = Completer<SavedChart?>();
    final renamed = Completer<bool>();
    final deleted = Completer<bool>();

    bloc.add(ChartsCreateRequested(chartOf('draft'), done: created));
    bloc.add(ChartsRenameRequested('c1', 'Body weight', done: renamed));
    bloc.add(ChartsDeleteRequested('c1', done: deleted));
    await bloc.close();

    expect(await created.future, isNull);
    expect(await renamed.future, isFalse);
    expect(await deleted.future, isFalse);
  });

  test('a close during a write that works answers its success', () async {
    await open();
    service.createGate = Completer<void>();
    final made = chartOf('draft');
    service.createAnswer = made;
    final created = Completer<SavedChart?>();

    bloc.add(ChartsCreateRequested(made, done: created));
    await pumpEventQueue();
    expect(service.created, hasLength(1), reason: 'the write is running');

    await bloc.close();
    service.createGate!.complete();
    await pumpEventQueue();

    // The setup sheet would say "Couldn't save the chart" over a chart that
    // exists.
    expect(await created.future, made);
    expect(service.created, hasLength(1));
    expect([for (final one in service.listed) one.id], ['c1', 'draft']);
  });

  group('a change the store announces', () {
    test('relists what another surface wrote', () async {
      await open();
      final states = <ChartsState>[];
      final subscription = bloc.stream.listen(states.add);
      addTearDown(subscription.cancel);

      service.listed = [chartOf('c1'), chartOf('c2', name: 'Sleep')];
      service.announced.add(null);
      await pumpEventQueue();

      expect(states, hasLength(1));
      expect((bloc.state as ChartsReady).charts.map((one) => one.id), [
        'c1',
        'c2',
      ]);
    });

    test('an equal list emits nothing', () async {
      await open();
      final states = <ChartsState>[];
      final subscription = bloc.stream.listen(states.add);
      addTearDown(subscription.cancel);

      service.listed = [chartOf('c1')];
      service.announced.add(null);
      await pumpEventQueue();

      expect(states, isEmpty);
    });

    test('before the list opened, it lists nothing', () async {
      await pumpEventQueue();
      service.announced.add(null);
      await pumpEventQueue();

      expect(bloc.state, isA<ChartsLoading>());
    });

    test('lists from the store a switch brought, and writes there', () async {
      await open();
      resolved = _FakeChartService()..listed = [chartOf('other')];

      service.announced.add(null);
      await pumpEventQueue();
      expect((bloc.state as ChartsReady).charts.single.id, 'other');

      bloc.add(const ChartsDeleteRequested('other'));
      await pumpEventQueue();
      expect(resolved.deleted, ['other']);
      expect(service.deleted, isEmpty);
    });

    test('a database switch alone relists the new store, and a save '
        'reaches it', () async {
      final first = await openTestDatabase();
      final second = await openTestDatabase();
      addTearDown(() async {
        ChartService.reset();
        await first.close();
        await second.close();
      });
      ChartService.reset();
      var current = first;
      final store = await ChartService.forTesting(first);
      final kept = (await store.create(chartOf('draft', name: 'Weight')))!;
      await bloc.close();
      bloc = ChartsBloc(
        service: store,
        resolve: () => ChartService.forTesting(current),
      );
      expect((await open()).charts.single.id, kept.id);

      // What `DatabaseLifecycle` does on a switch: nothing else announces it.
      current = second;
      ChartService.reset();
      await pumpEventQueue();
      expect((bloc.state as ChartsReady).charts, isEmpty);

      final done = Completer<SavedChart?>();
      bloc.add(
        ChartsCreateRequested(chartOf('draft', name: 'Sleep'), done: done),
      );
      final made = await done.future;
      await pumpEventQueue();

      expect(made, isNotNull);
      expect((await second.chartDao.getAll()).map((row) => row.id), [made!.id]);
      expect((await first.chartDao.getAll()).map((row) => row.id), [kept.id]);
      expect((bloc.state as ChartsReady).charts.single.name, 'Sleep');
    });
  });

  group('a save', () {
    for (final outcome in ChartWriteOutcome.values) {
      test('answers ${outcome.name} as the store did', () async {
        await open();
        service.saveAnswer = outcome;
        final done = Completer<ChartWriteOutcome?>();
        final edited = chartOf('c1', name: 'Body weight');

        bloc.add(ChartsSaveRequested(edited, done: done));
        await pumpEventQueue();

        expect(service.saved.single, edited);
        expect(await done.future, outcome);
        expect(
          (bloc.state as ChartsReady).charts.single.name,
          outcome == ChartWriteOutcome.written ? 'Body weight' : 'Weight',
        );
      });
    }

    test('hands the chart the sheet opened on to the store (§16 DM)', () async {
      await open();
      final done = Completer<ChartWriteOutcome?>();
      final opened = chartOf('c1');

      bloc.add(
        ChartsSaveRequested(
          chartOf('c1', name: 'Body weight'),
          base: opened,
          done: done,
        ),
      );
      await pumpEventQueue();

      expect(await done.future, ChartWriteOutcome.written);
      expect(service.bases.single, opened);
    });

    test('that throws answers null', () async {
      await open();
      service.failure = StateError('the database went away');
      final done = Completer<ChartWriteOutcome?>();

      bloc.add(ChartsSaveRequested(chartOf('c1'), done: done));
      await pumpEventQueue();

      expect(await done.future, isNull);
    });

    test('after a close answers null and writes nothing', () async {
      final done = Completer<ChartWriteOutcome?>();
      await bloc.close();

      bloc.add(ChartsSaveRequested(chartOf('c1'), done: done));

      expect(await done.future, isNull);
      expect(service.saved, isEmpty);
    });

    test('with no store answers null', () async {
      await bloc.close();
      bloc = ChartsBloc(
        service: Future<ChartService>.error(StateError('no db')),
      );
      final done = Completer<ChartWriteOutcome?>();

      bloc.add(ChartsSaveRequested(chartOf('c1'), done: done));
      await pumpEventQueue();

      expect(await done.future, isNull);
    });
  });

  group('a reorder', () {
    List<String> shownIds() => [
      for (final chart in (bloc.state as ChartsReady).charts) chart.id,
    ];

    setUp(() {
      service.listed = [chartOf('a'), chartOf('b'), chartOf('c')];
    });

    test('shows the moved row before the store has written it', () async {
      await open();
      service.reorderGate = Completer<void>();
      final done = Completer<bool>();

      // `newIndex` counts with the moved row taken out: the first row to
      // the end of three is (0, 2).
      bloc.add(ChartsReorderRequested(0, 2, id: 'a', done: done));
      await pumpEventQueue();

      expect(shownIds(), ['b', 'c', 'a']);
      expect(done.isCompleted, isFalse);

      service.reorderGate!.complete();
      await pumpEventQueue();

      expect(service.reordered.single, ['b', 'c', 'a']);
      expect(await done.future, isTrue);
      expect(shownIds(), ['b', 'c', 'a']);
    });

    test('a move up is one slot towards the top', () async {
      await open();

      bloc.add(const ChartsReorderRequested(2, 1, id: 'c'));
      await pumpEventQueue();

      expect(service.reordered.single, ['a', 'c', 'b']);
    });

    test(
      'a write that throws answers false and lists the store\'s order',
      () async {
        await open();
        service.failure = StateError('the database went away');
        final done = Completer<bool>();

        bloc.add(ChartsReorderRequested(0, 1, id: 'a', done: done));
        await pumpEventQueue();

        expect(await done.future, isFalse);
        expect(shownIds(), ['a', 'b', 'c']);
      },
    );

    test('a row dropped into its own slot writes nothing', () async {
      await open();
      final done = Completer<bool>();

      bloc.add(ChartsReorderRequested(1, 1, id: 'b', done: done));
      await pumpEventQueue();

      expect(await done.future, isTrue);
      expect(service.reordered, isEmpty);
    });

    test('indices past the shown list write nothing', () async {
      await open();
      final done = Completer<bool>();

      bloc.add(ChartsReorderRequested(0, 3, id: 'a', done: done));
      await pumpEventQueue();

      expect(await done.future, isFalse);
      expect(service.reordered, isEmpty);
      expect(shownIds(), ['a', 'b', 'c']);
    });

    test(
      'a drop whose slot has another row by its turn moves neither',
      () async {
        await open();
        service.listed = [
          chartOf('n'),
          chartOf('a'),
          chartOf('b'),
          chartOf('c'),
        ];
        final done = Completer<bool>();

        bloc.add(const ChartsStoreChanged());
        await pumpEventQueue();
        bloc.add(ChartsReorderRequested(0, 1, id: 'a', done: done));
        await pumpEventQueue();

        expect(await done.future, isFalse);
        expect(service.reordered, isEmpty);
        expect(shownIds(), ['n', 'a', 'b', 'c']);
      },
    );

    test('a step a relisted list has no room for is silent', () async {
      await open();
      service.listed = [chartOf('a'), chartOf('c'), chartOf('b')];
      bloc.add(const ChartsStoreChanged());
      await pumpEventQueue();

      for (final id in ['b', 'gone']) {
        final done = Completer<bool>();
        // Pressed while it stood in the middle.
        bloc.add(
          ChartsReorderRequested(1, 2, id: id, isStep: true, done: done),
        );
        await pumpEventQueue();
        expect(await done.future, isTrue, reason: id);
      }
      expect(service.reordered, isEmpty);
      expect(shownIds(), ['a', 'c', 'b']);
    });

    test('a step that answers after a database switch lists nothing of the '
        'old database', () async {
      await open();
      service.reorderGate = Completer<void>();
      final done = Completer<bool>();
      bloc.add(ChartsReorderRequested(0, 1, id: 'a', done: done));
      await pumpEventQueue();

      resolved = _FakeChartService()..listed = [chartOf('x'), chartOf('y')];
      bloc.add(const ChartsStoreChanged());
      await pumpEventQueue();
      expect(shownIds(), ['x', 'y']);

      service.reorderGate!.complete();
      await pumpEventQueue();
      expect(done.isCompleted, isTrue);
      expect(shownIds(), ['x', 'y']);
    });

    test('a step is told from a drop to the store', () async {
      await open();
      bloc.add(const ChartsReorderRequested(0, 1, id: 'a', isStep: true));
      await pumpEventQueue();
      bloc.add(const ChartsReorderRequested(1, 0, id: 'a'));
      await pumpEventQueue();
      expect(service.moves, [('a', 1), ('a', null)]);
    });

    test('a store that changes during the write is listed once the write '
        'is through', () async {
      await open();
      service.reorderGate = Completer<void>();
      final done = Completer<bool>();

      bloc.add(ChartsReorderRequested(2, 0, id: 'c', done: done));
      await pumpEventQueue();
      expect(shownIds(), ['c', 'a', 'b']);

      bloc.add(const ChartsStoreChanged());
      await pumpEventQueue();
      expect(shownIds(), ['c', 'a', 'b'], reason: 'the write is not through');

      service.reorderGate!.complete();
      await pumpEventQueue();

      expect(await done.future, isTrue);
      expect(service.reordered.single, ['c', 'a', 'b']);
      expect(shownIds(), ['c', 'a', 'b']);
    });

    test('a step is shown at once, also while the one before it and another '
        'write are on their way', () async {
      await open();
      service.reorderGate = Completer<void>();
      service.createGate = Completer<void>();
      final answers = [for (var i = 0; i < 2; i++) Completer<bool>()];

      bloc.add(ChartsCreateRequested(chartOf('draft')));
      for (final done in answers) {
        // Both pressed on the row as it was first drawn.
        bloc.add(
          ChartsReorderRequested(0, 1, id: 'a', isStep: true, done: done),
        );
      }
      await pumpEventQueue();
      expect(shownIds(), ['b', 'c', 'a']);
      expect(service.reordered, [
        ['b', 'a', 'c'],
        ['b', 'c', 'a'],
      ]);

      // What the store lists meanwhile is listed in that order.
      service.listed = [chartOf('a'), chartOf('c'), chartOf('n')];
      bloc.add(const ChartsStoreChanged());
      service.createGate!.complete();
      await pumpEventQueue();
      expect(shownIds(), ['c', 'a', 'n']);

      service.reorderGate!.complete();
      await pumpEventQueue();
      expect([for (final done in answers) await done.future], [true, true]);
    });

    test('before the list opened, it writes nothing', () async {
      final done = Completer<bool>();

      bloc.add(ChartsReorderRequested(0, 1, id: 'a', done: done));
      await pumpEventQueue();

      expect(await done.future, isFalse);
      expect(service.reordered, isEmpty);
    });

    test('a press the close dropped is answered', () async {
      final done = Completer<bool>();

      bloc.add(const ChartsOpened());
      bloc.add(ChartsReorderRequested(0, 1, id: 'a', done: done));
      await bloc.close();

      expect(await done.future, isFalse);
    });
  });

  test('a close that waits for its answers makes every write sent before '
      'it', () async {
    await open();
    service.createGate = Completer<void>();
    final renamed = Completer<bool>();

    bloc.add(ChartsCreateRequested(chartOf('draft'), done: Completer()));
    bloc.add(ChartsRenameRequested('c1', 'Mass', done: renamed));
    await pumpEventQueue();
    final closed = bloc.closeOnceAnswered();
    await pumpEventQueue();
    expect(service.renamed, isEmpty);
    expect(renamed.isCompleted, isFalse);

    service.createGate!.complete();
    await closed;
    expect(await renamed.future, isTrue);
    expect(service.renamed.single.name, 'Mass');
    expect(bloc.isClosed, isTrue);
  });

  test('a close that waits for its answers gives up on one that never '
      'comes', () async {
    final store = _FakeChartService()
      ..listed = [chartOf('a'), chartOf('b')]
      ..reorderGate = Completer<void>();
    late final ChartsBloc stalled;
    fakeAsync((async) {
      stalled = ChartsBloc(service: store, resolve: () => store)
        ..add(const ChartsOpened());
      async.flushMicrotasks();
      stalled.add(ChartsReorderRequested(0, 1, id: 'a', done: Completer()));
      async.flushMicrotasks();
      expect(store.moves, hasLength(1));

      unawaited(stalled.closeOnceAnswered());
      async.elapse(
        AppConstants.unsavedWorkFlushLimit - const Duration(milliseconds: 1),
      );
      expect(store.announced.hasListener, isTrue);
      async.elapse(const Duration(milliseconds: 1));
      expect(store.announced.hasListener, isFalse);
    });
    await pumpEventQueue();
    expect(stalled.isClosed, isTrue);
  });

  test('a retry after a store that never answered asks again', () async {
    await bloc.close();
    bloc = ChartsBloc(
      service: Future<ChartService>.error(StateError('no db')),
      resolve: () => resolved,
    );
    bloc.add(const ChartsOpened());
    await pumpEventQueue();
    expect(bloc.state, isA<ChartsFailed>());

    bloc.add(const ChartsOpened());
    await pumpEventQueue();
    expect((bloc.state as ChartsReady).charts.single.id, 'c1');

    service.listed = [chartOf('c1'), chartOf('c2')];
    service.announced.add(null);
    await pumpEventQueue();
    expect(
      (bloc.state as ChartsReady).charts,
      hasLength(2),
      reason: 'the store that answered the retry is listened to',
    );
  });

  test('two presses land in the order they were asked', () async {
    await open();
    service.createAnswer = chartOf('c2');

    bloc.add(ChartsCreateRequested(chartOf('draft')));
    bloc.add(const ChartsDeleteRequested('c1'));
    await pumpEventQueue();

    expect(service.created, hasLength(1));
    expect(service.deleted, ['c1']);
    expect((bloc.state as ChartsReady).charts.map((one) => one.id), ['c2']);
  });
}
