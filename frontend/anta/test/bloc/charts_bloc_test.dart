import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/services/chart_data_service.dart';
import 'package:anta/services/chart_service.dart';

/// The store, scripted: what it was asked to write, and what it answers.
class _FakeChartService implements ChartService {
  final List<SavedChart> created = [];
  final List<SavedChart> saved = [];
  final List<String> deleted = [];

  List<SavedChart> listed = const [];

  /// What [create] answers; null is a refusal — the store is full, or the
  /// draft cannot be stored readable.
  SavedChart? createAnswer;
  ChartWriteOutcome saveAnswer = ChartWriteOutcome.written;
  Object? failure;

  final StreamController<void> announced = StreamController<void>.broadcast();

  @override
  Stream<void> get changes => announced.stream;

  @override
  List<SavedChart> get charts => listed;

  @override
  bool get isFull => listed.length >= ChartMetrics.maxCharts;

  @override
  Future<SavedChart?> create(SavedChart draft) async {
    created.add(draft);
    if (failure != null) throw failure!;
    final made = createAnswer;
    if (made != null) listed = [...listed, made];
    return made;
  }

  @override
  Future<ChartWriteOutcome> save(SavedChart chart) async {
    saved.add(chart);
    if (failure != null) throw failure!;
    if (saveAnswer == ChartWriteOutcome.written) {
      listed = [for (final one in listed) one.id == chart.id ? chart : one];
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
      for (var i = 0; i < ChartMetrics.maxCharts; i++) chartOf('c$i'),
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

  test('a rename writes the listed chart under its new name', () async {
    await open();
    final done = Completer<bool>();

    bloc.add(ChartsRenameRequested('c1', 'Body weight', done: done));
    await pumpEventQueue();

    expect(service.saved.single.name, 'Body weight');
    expect(service.saved.single.series, chartOf('c1').series);
    expect(await done.future, isTrue);
    expect((bloc.state as ChartsReady).charts.single.name, 'Body weight');
  });

  test('a chart the store does not list is never written', () async {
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
