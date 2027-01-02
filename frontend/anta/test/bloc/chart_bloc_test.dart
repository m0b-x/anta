import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/models/chart_data.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_note_readings.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/chart_data_service.dart';
import 'package:anta/services/chart_view_memory.dart';

import '../database/support/db_test_support.dart';

/// The reader, scripted: every read it was asked for, and the note changes
/// it announces. A bloc that reads a note it should not is the one defect
/// this page cannot have — a chart under the editor must never re-read a
/// note being typed — so the count of [reads] is what most of these pin.
class _FakeChartData implements ChartDataService {
  final List<SavedChart> reads = [];
  final StreamController<Set<String>> _notes =
      StreamController<Set<String>>.broadcast();

  /// The readings every read answers with, by day.
  List<({int day, double value})> readings = const [];

  /// A series' own readings by its index, in place of [readings].
  Map<int, List<({int day, double value})>> seriesReadings = const {};
  Object? failure;

  /// Holds every read open until completed.
  Completer<void>? gate;

  int today = 0;

  /// The calendar's first day of the week, as the service reads it.
  int weekStart = DateTime.monday;

  /// How often the page asked [currentWeekStart].
  int weekStartAsks = 0;

  /// The settings cannot answer the week start now.
  bool weekStartUnread = false;

  void announce(Set<String> noteIds) => _notes.add(noteIds);

  /// Whether any bloc still listens for note changes.
  bool get listened => _notes.hasListener;

  @override
  Duration get debounce => const Duration(milliseconds: 1);

  /// How often a bloc took [notesChanged] — only ever to listen to it.
  int subscribes = 0;

  @override
  Stream<Set<String>> get notesChanged {
    subscribes++;
    return _notes.stream;
  }

  @override
  Future<ChartData> read(SavedChart chart) async {
    reads.add(chart);
    await gate?.future;
    if (failure != null) throw failure!;
    // As the service: a chart that is not weekly is read on Monday weeks,
    // whatever the calendar says.
    final weekStart = chart.bucket == ChartBucket.week
        ? this.weekStart
        : DateTime.monday;
    return ChartData(
      series: [
        for (final (at, series) in chart.series.indexed)
          ChartSeriesResult(
            reading: ChartSeriesReading.fold(
              notes: [
                ChartNoteReadings(
                  noteId: 'note-1',
                  readings: [
                    for (final one in seriesReadings[at] ?? readings)
                      (day: one.day, value: one.value, line: 0),
                  ],
                ),
              ],
              fold: series.fold,
              today: today,
              later: chart.later,
              bucket: chart.bucket,
              weekStart: weekStart,
              averageDays: chart.averageDays,
            ),
            linesWithoutDate: 0,
            problem: null,
          ),
      ],
      notesLeftOut: const [],
      notesRead: 1,
      today: today,
      weekStart: weekStart,
    );
  }

  @override
  Future<int?> currentWeekStart() async {
    weekStartAsks++;
    return weekStartUnread ? null : weekStart;
  }

  @override
  int currentDay() => today;

  /// The setup's reads: a chart's page never asks for them.
  @override
  Future<List<ChartNoteEntry>> noteEntries(List<String> noteIds) =>
      throw UnsupportedError('the setup asks this, never the page');

  @override
  Future<ChartPreview> preview(ChartSeries series, NotesChartSource source) =>
      throw UnsupportedError('the setup asks this, never the page');

  @override
  Future<Map<String, int>> dateCounts(List<String> noteIds) =>
      throw UnsupportedError('the setup asks this, never the page');

  @override
  void reset() {}

  Future<void> dispose() => _notes.close();
}

void main() {
  late _FakeChartData data;
  late ChartBloc bloc;

  int dayOf(int year, int month, int day) =>
      chartDayOfDate(DateTime.utc(year, month, day));

  /// Never a const series list: `SavedChart.fromRow` builds a fresh one on
  /// every decode, and a const one would let an identity compare pass.
  SavedChart chartOf({
    List<String>? noteIds,
    List<ChartSeries>? series,
    String name = 'Weight',
    ChartRange range = ChartRange.m3,
    String? dates,
  }) => SavedChart(
    id: 'chart-1',
    name: name,
    source: NotesChartSource(noteIds: noteIds ?? ['note-1'], dates: dates),
    range: range,
    series: series ?? [ChartSeries(key: 'kg')],
    createdAt: DateTime(2026),
  );

  setUp(() {
    data = _FakeChartData()
      ..today = dayOf(2026, 12, 13)
      ..readings = [
        (day: dayOf(2026, 12, 12), value: 92.8),
        (day: dayOf(2026, 12, 13), value: 92.5),
      ];
    bloc = ChartBloc(chart: chartOf(), data: () => data);
  });

  tearDown(() async {
    await bloc.close();
    await data.dispose();
  });

  /// Every state the bloc emits from now on.
  List<ChartState> listen() {
    final states = <ChartState>[];
    bloc.stream.listen(states.add);
    return states;
  }

  group('opening', () {
    test(
      'reads once and answers the facts of the chart\'s own range',
      () async {
        final states = listen();
        bloc.add(const ChartOpened());
        await pumpEventQueue();

        expect(data.reads, hasLength(1));
        expect(states.whereType<ChartLoading>(), hasLength(1));
        final ready = states.last as ChartReady;
        expect(ready.range, ChartRange.m3);
        expect(ready.today, dayOf(2026, 12, 13));
        expect(ready.data.series.single.reading.data.values, [92.8, 92.5]);
        expect(ready.facts.single.count, 2);
        expect(ready.facts.single.latest, 92.5);
      },
    );

    test('a chart opens on the range it was saved with', () async {
      await bloc.close();
      bloc = ChartBloc(
        chart: chartOf(range: ChartRange.y1),
        data: () => data,
      );
      expect(bloc.state.range, ChartRange.y1);

      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect((bloc.state as ChartReady).range, ChartRange.y1);
    });

    test('a read that fails lands on the problem state', () async {
      data.failure = StateError('no notes here');
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      expect(bloc.state, isA<ChartFailed>());
    });

    test('no reader at all lands on the problem state', () async {
      await bloc.close();
      bloc = ChartBloc(
        chart: chartOf(),
        data: () => Future<ChartDataService>.error(StateError('no reader')),
      );
      final states = listen();

      bloc.add(const ChartOpened());
      await pumpEventQueue();
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      expect(
        states.whereType<ChartFailed>(),
        hasLength(2),
        reason: 'each attempt is answered, however alike the answers are',
      );
    });

    test('a chart opened out of sight reads nothing until it is in front — '
        'a launch restore parks a note above it', () async {
      await bloc.close();
      bloc = ChartBloc(chart: chartOf(), data: () => data, inFront: false);
      final states = listen();

      bloc.add(const ChartOpened());
      data.announce({'note-1'});
      await pumpEventQueue();

      expect(data.reads, isEmpty);
      expect(states, isEmpty);
      expect(bloc.state, isA<ChartLoading>());

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(data.reads, hasLength(1));
      expect(bloc.state, isA<ChartReady>());
    });

    test('a page closed as it opens leaves no subscription behind', () async {
      await bloc.close();
      await pumpEventQueue();
      expect(data.listened, isFalse);

      for (final microtasks in [0, 1, 2]) {
        bloc = ChartBloc(chart: chartOf(), data: () => data);
        for (var i = 0; i < microtasks; i++) {
          await Future<void>.microtask(() {});
        }
        await bloc.close();
        await pumpEventQueue();
        expect(
          data.listened,
          isFalse,
          reason: 'closed $microtasks microtasks after it was built',
        );
      }
    });
  });

  group('the range chips', () {
    test(
      'a chip reads no note and reaches the page on identical facts',
      () async {
        // One value, inside every timeframe: the facts of m1 and m3 are the
        // same, so only the stamp tells the two answers apart.
        data.readings = [(day: dayOf(2026, 12, 13), value: 92.5)];
        bloc.add(const ChartOpened());
        await pumpEventQueue();
        final states = listen();

        bloc.add(const ChartRangeChanged(ChartRange.m1));
        await pumpEventQueue();

        expect(data.reads, hasLength(1), reason: 'a range is only a window');
        final before = bloc.state as ChartReady;
        expect(states, hasLength(1));
        final after = states.single as ChartReady;
        expect(after.range, ChartRange.m1);
        expect(after.facts.single.count, before.facts.single.count);
        expect(after.stamp, isNot(before.stamp - 1));
      },
    );

    test('the chip already shown changes nothing', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final states = listen();

      bloc.add(const ChartRangeChanged(ChartRange.m3));
      await pumpEventQueue();

      expect(states, isEmpty);
      expect(data.reads, hasLength(1));
    });

    test('a chip moves at once while the first read runs, and the read '
        'lands on the last one picked', () async {
      final gate = data.gate = Completer<void>();
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect(bloc.state, isA<ChartLoading>());

      bloc.add(const ChartRangeChanged(ChartRange.m1));
      await pumpEventQueue();
      expect(bloc.state, isA<ChartLoading>());
      expect(bloc.state.range, ChartRange.m1);

      bloc.add(const ChartRangeChanged(ChartRange.all));
      await pumpEventQueue();
      expect(bloc.state.range, ChartRange.all);

      gate.complete();
      await pumpEventQueue();
      final ready = bloc.state as ChartReady;
      expect(ready.range, ChartRange.all);
      expect(ready.facts.single.count, 2);
      expect(data.reads, hasLength(1));
    });

    test('a chip moves at once while a refold runs, the plot kept drawn '
        'for the new window', () async {
      data.readings = [
        (day: dayOf(2026, 9, 1), value: 95),
        (day: dayOf(2026, 12, 13), value: 92.5),
      ];
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final gate = data.gate = Completer<void>();
      data.announce({'note-1'});
      await pumpEventQueue();
      expect(bloc.state, isA<ChartLoading>());

      bloc.add(const ChartRangeChanged(ChartRange.m1));
      await pumpEventQueue();
      final loading = bloc.state as ChartLoading;
      expect(loading.range, ChartRange.m1);
      expect(loading.previous!.range, ChartRange.m1);
      expect(loading.previous!.facts.single.count, 1);

      gate.complete();
      await pumpEventQueue();
      expect((bloc.state as ChartReady).range, ChartRange.m1);
      expect(data.reads, hasLength(2));
    });

    test('a chip on a failed read moves and reads nothing', () async {
      data.failure = StateError('no notes here');
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(const ChartRangeChanged(ChartRange.y1));
      await pumpEventQueue();

      expect(bloc.state, isA<ChartFailed>());
      expect(bloc.state.range, ChartRange.y1);
      expect(data.reads, hasLength(1));
    });

    test('reads stay one at a time behind the chips', () async {
      final gate = data.gate = Completer<void>();
      bloc.add(const ChartOpened());
      bloc.add(const ChartRangeChanged(ChartRange.m1));
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect(data.reads, hasLength(1));

      gate.complete();
      await pumpEventQueue();
      expect(data.reads, hasLength(2));
      expect((bloc.state as ChartReady).range, ChartRange.m1);
    });
  });

  group('a custom window (§12)', () {
    final lastDay = ChartSpan(
      firstDay: dayOf(2026, 12, 12),
      lastDay: dayOf(2026, 12, 12),
    );
    final december = ChartSpan(
      firstDay: dayOf(2026, 12, 1),
      lastDay: dayOf(2026, 12, 31),
    );

    test('reads no note and answers the facts of its days', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final states = listen();

      bloc.add(ChartRangeChanged(ChartRange.custom, span: lastDay));
      await pumpEventQueue();

      expect(data.reads, hasLength(1), reason: 'a window is only a view');
      final ready = states.single as ChartReady;
      expect(ready.range, ChartRange.custom);
      expect(ready.span, lastDay);
      expect(ready.facts.single.count, 1);
      expect(ready.facts.single.latest, 92.8);
    });

    test('another window under the same range moves, the same one does '
        'not, and a preset clears it', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      bloc.add(ChartRangeChanged(ChartRange.custom, span: lastDay));
      await pumpEventQueue();
      final states = listen();

      bloc.add(ChartRangeChanged(ChartRange.custom, span: lastDay));
      await pumpEventQueue();
      expect(states, isEmpty);

      bloc.add(ChartRangeChanged(ChartRange.custom, span: december));
      await pumpEventQueue();
      expect(states, hasLength(1));
      expect(states.last.span, december);
      expect((states.last as ChartReady).facts.single.count, 2);

      bloc.add(const ChartRangeChanged(ChartRange.m1));
      await pumpEventQueue();
      expect(states, hasLength(2));
      expect(states.last.range, ChartRange.m1);
      expect(states.last.span, isNull);
      expect(data.reads, hasLength(1));
    });

    test('custom without a window is ignored, and a preset drops the '
        'window it was sent with', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final states = listen();

      bloc.add(const ChartRangeChanged(ChartRange.custom));
      await pumpEventQueue();
      expect(states, isEmpty);
      expect(bloc.state.range, isNot(ChartRange.custom));

      bloc.add(ChartRangeChanged(ChartRange.m1, span: december));
      await pumpEventQueue();
      expect(states, hasLength(1));
      expect(states.last.range, ChartRange.m1);
      expect(states.last.span, isNull);

      // The same preset again, its window dropped, is no change.
      bloc.add(ChartRangeChanged(ChartRange.m1, span: lastDay));
      await pumpEventQueue();
      expect(states, hasLength(1));
      expect(data.reads, hasLength(1));
    });

    test('a window moves at once while a read runs, and the read lands on '
        'it', () async {
      final gate = data.gate = Completer<void>();
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect(bloc.state, isA<ChartLoading>());

      bloc.add(ChartRangeChanged(ChartRange.custom, span: lastDay));
      await pumpEventQueue();
      expect(bloc.state, isA<ChartLoading>());
      expect(bloc.state.span, lastDay);

      gate.complete();
      await pumpEventQueue();
      final ready = bloc.state as ChartReady;
      expect(ready.range, ChartRange.custom);
      expect(ready.span, lastDay);
      expect(ready.facts.single.count, 1);
      expect(data.reads, hasLength(1));
    });

    test('a chart saved on a window opens on it, and an edit to another '
        'window takes the view over (DK)', () async {
      await bloc.close();
      final saved = chartOf().copyWith(span: december);
      bloc = ChartBloc(chart: saved, data: () => data);
      expect(bloc.state.range, ChartRange.custom);
      expect(bloc.state.span, december);

      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect((bloc.state as ChartReady).span, december);
      expect((bloc.state as ChartReady).facts.single.count, 2);

      bloc.add(ChartRedefined(saved.copyWith(span: lastDay, name: 'Other')));
      await pumpEventQueue();
      expect(bloc.state.chart.span, lastDay);
      expect(bloc.state.span, lastDay);
      expect(data.reads, hasLength(1), reason: 'a window is no read');
    });

    test('a window on a failed read moves and reads nothing', () async {
      data.failure = StateError('no notes here');
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRangeChanged(ChartRange.custom, span: december));
      await pumpEventQueue();

      expect(bloc.state, isA<ChartFailed>());
      expect(bloc.state.span, december);
      expect(data.reads, hasLength(1));
    });
  });

  group('a note that moved', () {
    test('one the chart reads, while it is in front, refolds', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      data.announce({'note-1'});
      await pumpEventQueue();

      expect(data.reads, hasLength(2));
      expect(bloc.state, isA<ChartReady>());
    });

    test('one the chart does not read is ignored', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final states = listen();

      data.announce({'another-note'});
      await pumpEventQueue();

      expect(data.reads, hasLength(1));
      expect(states, isEmpty);
    });

    test(
      'a chart that is not in front marks itself and reads nothing',
      () async {
        bloc.add(const ChartOpened());
        await pumpEventQueue();

        bloc.add(const ChartVisibilityChanged(false));
        data.announce({'note-1'});
        data.announce({'note-1'});
        await pumpEventQueue();

        expect(
          data.reads,
          hasLength(1),
          reason: 'the editor is above it: the note is being typed',
        );

        bloc.add(const ChartVisibilityChanged(true));
        await pumpEventQueue();

        expect(data.reads, hasLength(2), reason: 'read once, when in front');

        bloc.add(const ChartVisibilityChanged(false));
        bloc.add(const ChartVisibilityChanged(true));
        await pumpEventQueue();

        expect(
          data.reads,
          hasLength(2),
          reason: 'coming back with nothing stale reads nothing',
        );
      },
    );
  });

  group('a week start changed in Settings while the page was under them', () {
    final today = dayOf(2026, 12, 13);

    /// A weekly chart opened and read on Monday weeks, then covered.
    Future<void> openWeeklyAndCover() async {
      await bloc.close();
      data.readings = [
        (day: dayOf(2026, 12, 5), value: 3),
        (day: dayOf(2026, 12, 7), value: 5),
        (day: today, value: 7),
      ];
      bloc = ChartBloc(
        chart: chartOf(range: ChartRange.m1).copyWith(bucket: ChartBucket.week),
        data: () => data,
      );
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect((bloc.state as ChartReady).data.weekStart, DateTime.monday);
      bloc.add(const ChartVisibilityChanged(false));
      await pumpEventQueue();
      // The one ask with the kept view, before the first read (§16 DT): what
      // follows counts the asks of coming back.
      expect(data.weekStartAsks, 1);
      data.weekStartAsks = 0;
    }

    test('another one reads once on the way back, on the new weeks', () async {
      await openWeeklyAndCover();
      data.weekStart = DateTime.sunday;
      expect(data.weekStartAsks, 0, reason: 'nothing is asked out of sight');
      final states = listen();

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(data.reads, hasLength(2));
      final ready = states.last as ChartReady;
      expect(ready.data.weekStart, DateTime.sunday);
      // Saturday the 5th and Monday the 7th fall in the week from Sunday the
      // 29th of November and the one from Sunday the 6th; today is a Sunday.
      expect(ready.data.series.single.reading.data.days, [
        dayOf(2026, 11, 29),
        dayOf(2026, 12, 6),
        today,
      ]);
    });

    test('the same one reads nothing and emits nothing', () async {
      await openWeeklyAndCover();
      final states = listen();

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(data.weekStartAsks, 1);
      expect(data.reads, hasLength(1));
      expect(states, isEmpty);
    });

    test('one that cannot be read keeps the read held', () async {
      await openWeeklyAndCover();
      data
        ..weekStart = DateTime.sunday
        ..weekStartUnread = true;
      final states = listen();

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(data.reads, hasLength(1));
      expect(states, isEmpty);
    });

    test('a daily chart never asks it', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      data.weekStart = DateTime.sunday;

      bloc.add(const ChartVisibilityChanged(false));
      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(data.weekStartAsks, 0);
      expect(data.reads, hasLength(1));
    });

    test('a page that goes out of sight asks nothing and reads '
        'nothing', () async {
      await openWeeklyAndCover();
      data.weekStart = DateTime.sunday;

      bloc.add(const ChartVisibilityChanged(false));
      await pumpEventQueue();

      expect(data.weekStartAsks, 0);
      expect(data.reads, hasLength(1));
    });
  });

  group('an edit that moves the Opens on and changes what is read', () {
    final today = dayOf(2026, 12, 13);

    /// On a month and reading another key: both halves of the takeover.
    SavedChart moved() => chartOf(
      range: ChartRange.m1,
      series: [ChartSeries(key: 'cm')],
    );

    /// The read [loading] holds is folded for the view [loading] names.
    void expectOneView(ChartState state) {
      final loading = state as ChartLoading;
      final held = loading.previous!;
      expect(held.range, loading.range);
      expect(held.span, loading.span);
      expect(held.window, chartWindowOf(loading.range, today: today));
    }

    test('from a read shown: the read held under it is folded for the new '
        'view, and the new read lands on it', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final states = listen();

      bloc.add(ChartRedefined(moved()));
      await pumpEventQueue();

      final loading = states.whereType<ChartLoading>().toList();
      // The read's own loading state equals the takeover's, and is dropped.
      expect(loading, hasLength(1));
      loading.forEach(expectOneView);
      expect(loading.first.range, ChartRange.m1);
      expect((bloc.state as ChartReady).range, ChartRange.m1);
      expect(data.reads, hasLength(2));
    });

    test('out of sight: the view moves at once, nothing is read, and the '
        'read in front is for the new view', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      bloc.add(const ChartVisibilityChanged(false));
      await pumpEventQueue();

      bloc.add(ChartRedefined(moved()));
      await pumpEventQueue();
      expectOneView(bloc.state);
      expect(bloc.state.range, ChartRange.m1);
      expect(data.reads, hasLength(1));

      final states = listen();
      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(data.reads, hasLength(2));
      expect(data.reads.last.range, ChartRange.m1);
      states.whereType<ChartLoading>().forEach(expectOneView);
      expect((bloc.state as ChartReady).range, ChartRange.m1);
    });

    test('from a loading state that holds a read', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      bloc.add(const ChartVisibilityChanged(false));
      bloc.add(ChartRedefined(chartOf(series: [ChartSeries(key: 'mm')])));
      await pumpEventQueue();
      expect((bloc.state as ChartLoading).previous!.range, ChartRange.m3);

      bloc.add(ChartRedefined(moved()));
      await pumpEventQueue();

      expectOneView(bloc.state);
      expect(bloc.state.range, ChartRange.m1);
      expect(data.reads, hasLength(1));
    });

    test('from a loading state that holds none', () async {
      await bloc.close();
      bloc = ChartBloc(chart: chartOf(), data: () => data, inFront: false);
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRedefined(moved()));
      await pumpEventQueue();
      final loading = bloc.state as ChartLoading;
      expect(loading.range, ChartRange.m1);
      expect(loading.previous, isNull);
      expect(data.reads, isEmpty);

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();
      expect(data.reads.single.range, ChartRange.m1);
      expect((bloc.state as ChartReady).range, ChartRange.m1);
    });

    test('from a failed read', () async {
      data.failure = StateError('no notes');
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect(bloc.state, isA<ChartFailed>());
      data.failure = null;
      final states = listen();

      bloc.add(ChartRedefined(moved()));
      await pumpEventQueue();

      final loading = states.whereType<ChartLoading>().toList();
      expect(loading, isNotEmpty);
      for (final one in loading) {
        expect(one.range, ChartRange.m1);
        expect(one.previous, isNull);
      }
      expect((bloc.state as ChartReady).range, ChartRange.m1);
    });
  });

  group('a definition that changed', () {
    test('another key is read again', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(
        ChartRedefined(chartOf(series: const [ChartSeries(key: 'reps')])),
      );
      await pumpEventQueue();

      expect(data.reads, hasLength(2));
      expect(data.reads.last.series.single.key, 'reps');
    });

    test('another note is read again', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRedefined(chartOf(noteIds: const ['note-1', 'note-2'])));
      await pumpEventQueue();

      expect(data.reads, hasLength(2));
    });

    test('another date format is read again (§11, BR)', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRedefined(chartOf(dates: 'MM/dd/yyyy')));
      await pumpEventQueue();

      expect(data.reads, hasLength(2));
      expect((data.reads.last.source as NotesChartSource).dates, 'MM/dd/yyyy');

      bloc.add(ChartRedefined(chartOf(dates: 'MM/dd/yyyy')));
      await pumpEventQueue();
      expect(data.reads, hasLength(2), reason: 'the same format, no read');
    });

    test('other phrases left out are read again, the same ones are not '
        '(§11, BW)', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(
        ChartRedefined(
          chartOf(
            series: [
              ChartSeries(key: 'kg', skip: ['goal']),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      expect(data.reads, hasLength(2));
      expect(data.reads.last.series.single.skip, ['goal']);

      // A fresh list of the same phrases, as a decode builds one.
      bloc.add(
        ChartRedefined(
          chartOf(
            series: [
              ChartSeries(key: 'kg', skip: List.of(['goal'])),
            ],
          ),
        ),
      );
      await pumpEventQueue();
      expect(data.reads, hasLength(2), reason: 'the same phrases, no read');
    });

    test('a new name is drawn from the readings already held', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final states = listen();

      bloc.add(ChartRedefined(chartOf(name: 'Body weight')));
      await pumpEventQueue();

      expect(data.reads, hasLength(1));
      expect((states.single as ChartReady).chart.name, 'Body weight');
    });

    test(
      'a definition changed under a covered chart waits for its turn',
      () async {
        bloc.add(const ChartOpened());
        await pumpEventQueue();
        bloc.add(const ChartVisibilityChanged(false));

        bloc.add(
          ChartRedefined(chartOf(series: const [ChartSeries(key: 'reps')])),
        );
        await pumpEventQueue();
        expect(data.reads, hasLength(1));

        expect(
          bloc.state.chart.series.single.key,
          'reps',
          reason: 'the page shows, and Edit opens, the definition it holds',
        );

        bloc.add(const ChartVisibilityChanged(true));
        await pumpEventQueue();
        expect(data.reads, hasLength(2));
        expect(data.reads.last.series.single.key, 'reps');
      },
    );

    test('a new name on a failed read is shown', () async {
      data.failure = StateError('no notes here');
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRedefined(chartOf(name: 'Body weight')));
      await pumpEventQueue();

      expect(bloc.state, isA<ChartFailed>());
      expect(bloc.state.chart.name, 'Body weight');
      expect(data.reads, hasLength(1));
    });

    test('a new name on a chart not read yet is shown', () async {
      await bloc.close();
      bloc = ChartBloc(chart: chartOf(), data: () => data, inFront: false);
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRedefined(chartOf(name: 'Body weight')));
      await pumpEventQueue();

      expect(bloc.state, isA<ChartLoading>());
      expect(bloc.state.chart.name, 'Body weight');
      expect(data.reads, isEmpty);
    });

    test('the chart already held changes nothing', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final states = listen();

      bloc.add(ChartRedefined(chartOf()));
      await pumpEventQueue();

      expect(states, isEmpty, reason: 'one edit redraws the page once');
      expect(data.reads, hasLength(1));
    });

    test('a goal added to the same key is not read again', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(
        ChartRedefined(chartOf(series: [ChartSeries(key: 'kg', goal: 90)])),
      );
      await pumpEventQueue();

      expect(data.reads, hasLength(1), reason: 'a goal is no part of the read');
      expect((bloc.state as ChartReady).facts.single.goalDistance, -2.5);
    });

    test('a reference line added is not read again, and is drawn from the '
        'readings held (§17.3)', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final states = listen();

      final lined = chartOf().copyWith(
        lines: const [ChartReferenceLine(name: 'Start', at: 95)],
      );
      bloc.add(ChartRedefined(lined));
      await pumpEventQueue();

      expect(data.reads, hasLength(1), reason: 'a line is no part of the read');
      expect((states.single as ChartReady).chart.lines, lined.lines);

      bloc.add(ChartRedefined(lined.copyWith(lines: [...lined.lines])));
      await pumpEventQueue();
      expect(states, hasLength(1), reason: 'the same lines, the same chart');
    });

    test('another fold asks again — the reader re-folds, it re-reads '
        'nothing', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(
        ChartRedefined(
          chartOf(
            series: [ChartSeries(key: 'kg', fold: ChartFold.highest)],
          ),
        ),
      );
      await pumpEventQueue();

      expect(data.reads, hasLength(2));
      expect(data.reads.last.series.single.fold, ChartFold.highest);
    });

    test('another choice after today asks again, as a fold does (§13.6) — '
        'a new name with it still does not', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRedefined(chartOf().copyWith(later: ChartLater.hidden)));
      await pumpEventQueue();
      expect(data.reads, hasLength(2));
      expect(data.reads.last.later, ChartLater.hidden);
      expect(bloc.state.chart.later, ChartLater.hidden);

      bloc.add(
        ChartRedefined(
          chartOf(name: 'Body weight').copyWith(later: ChartLater.hidden),
        ),
      );
      await pumpEventQueue();
      expect(data.reads, hasLength(2), reason: 'a name is no part of the read');
      expect(bloc.state.chart.name, 'Body weight');
    });

    test('another number of days for the trend asks again, and the state '
        'holds its means (§18 FC)', () async {
      data.readings = [
        (day: dayOf(2026, 12, 3), value: 90),
        (day: dayOf(2026, 12, 13), value: 100),
      ];
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRedefined(chartOf().copyWith(averageDays: 14)));
      await pumpEventQueue();

      expect(data.reads, hasLength(2));
      expect(data.reads.last.averageDays, 14);
      final ready = bloc.state as ChartReady;
      expect(ready.chart.averageDays, 14);
      expect(ready.data.series.single.reading.data.average, [90, 95]);
    });

    test('a flat line switched on is not read again, and is drawn from the '
        'readings held (§18 EV)', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final states = listen();

      final lined = chartOf().copyWith(
        stats: const {ChartStat.median, ChartStat.mean},
      );
      bloc.add(ChartRedefined(lined));
      await pumpEventQueue();

      expect(data.reads, hasLength(1), reason: 'a figure of the facts held');
      final ready = states.single as ChartReady;
      expect(ready.chart.stats, lined.stats);
      expect(ready.facts.single.median, closeTo(92.65, 1e-9));

      bloc.add(
        ChartRedefined(
          lined.copyWith(stats: {ChartStat.mean, ChartStat.median}),
        ),
      );
      await pumpEventQueue();
      expect(states, hasLength(1), reason: 'the same set, the same chart');
    });
  });

  group('the window, computed once (§14 DG)', () {
    final today = dayOf(2026, 12, 13);

    /// [ready]'s facts are its window's, series by series.
    void expectFactsOverWindow(ChartReady ready) {
      for (final (at, result) in ready.data.series.indexed) {
        expect(
          ready.facts[at],
          result.reading.data.factsBetween(
            ready.window.firstDay,
            ready.window.lastDay,
            goal: ready.chart.series[at].goal,
          ),
          reason: 'series $at',
        );
      }
    }

    test('a preset, All and a custom window', () async {
      data.readings = [
        (day: dayOf(2026, 1, 10), value: 95),
        (day: dayOf(2026, 12, 12), value: 92.8),
        (day: today, value: 92.5),
      ];
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final m3 = bloc.state as ChartReady;
      expect(m3.window, chartWindowOf(ChartRange.m3, today: today));
      expectFactsOverWindow(m3);

      bloc.add(const ChartRangeChanged(ChartRange.all));
      await pumpEventQueue();
      final all = bloc.state as ChartReady;
      expect(
        all.window,
        ChartSpan(firstDay: dayOf(2026, 1, 10), lastDay: today),
      );
      expectFactsOverWindow(all);
      expect(all.facts.single.count, 3);

      final week = ChartSpan(firstDay: today - 6, lastDay: today);
      bloc.add(ChartRangeChanged(ChartRange.custom, span: week));
      await pumpEventQueue();
      final custom = bloc.state as ChartReady;
      expect(custom.window, week);
      expectFactsOverWindow(custom);
      expect(data.reads, hasLength(1), reason: 'a window reads no note');
    });

    test('All over two series with their own first and last days', () async {
      await bloc.close();
      final chart = chartOf(
        series: [
          ChartSeries(key: 'kg'),
          ChartSeries(key: 'cm', colour: 1),
        ],
        range: ChartRange.all,
      );
      data.seriesReadings = {
        0: [
          (day: dayOf(2026, 1, 10), value: 95),
          (day: dayOf(2026, 12, 1), value: 93),
        ],
        1: [
          (day: dayOf(2026, 6, 1), value: 80),
          (day: today, value: 78),
          (day: today + 7, value: 77),
        ],
      };
      for (final (later, measured) in [
        (ChartLater.apart, 2),
        (ChartLater.alike, 3),
      ]) {
        bloc = ChartBloc(
          chart: chart.copyWith(later: later),
          data: () => data,
        );
        bloc.add(const ChartOpened());
        await pumpEventQueue();
        final ready = bloc.state as ChartReady;
        expect(
          ready.window,
          ChartSpan(firstDay: dayOf(2026, 1, 10), lastDay: today + 7),
          reason: '$later',
        );
        expectFactsOverWindow(ready);
        expect(ready.facts[0].count, 2, reason: '$later');
        expect(ready.facts[1].count, measured, reason: '$later');
        await bloc.close();
      }

      data.seriesReadings = {
        ...data.seriesReadings,
        1: [(day: dayOf(2026, 6, 1), value: 80), (day: today - 3, value: 78)],
      };
      bloc = ChartBloc(chart: chart, data: () => data);
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final ready = bloc.state as ChartReady;
      expect(
        ready.window,
        ChartSpan(firstDay: dayOf(2026, 1, 10), lastDay: today),
      );
      expectFactsOverWindow(ready);
    });

    test('a weekly chart widens to the weeks of the read\'s week start '
        '(CY, CZ)', () async {
      await bloc.close();
      data
        ..weekStart = DateTime.sunday
        ..readings = [
          (day: dayOf(2026, 11, 8), value: 3),
          (day: dayOf(2026, 11, 12), value: 5),
          (day: today, value: 7),
        ];
      bloc = ChartBloc(
        chart: chartOf(range: ChartRange.m1).copyWith(bucket: ChartBucket.week),
        data: () => data,
      );
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final ready = bloc.state as ChartReady;
      // A month back is Friday the 13th of November: its week, from
      // Sunday the 8th, is in; today's ends on Saturday the 19th.
      expect(
        ready.window,
        ChartSpan(firstDay: dayOf(2026, 11, 8), lastDay: dayOf(2026, 12, 19)),
      );
      expect(ready.data.weekStart, DateTime.sunday);
      expectFactsOverWindow(ready);
      expect(ready.data.series.single.reading.data.days, [
        dayOf(2026, 11, 8),
        today,
      ]);
      expect(ready.facts.single.count, 2);
      expect(ready.facts.single.latest, 7);
    });

    test(
      'a range change computes the window again and reads nothing',
      () async {
        await bloc.close();
        bloc = ChartBloc(
          chart: chartOf().copyWith(bucket: ChartBucket.month),
          data: () => data,
        );
        bloc.add(const ChartOpened());
        await pumpEventQueue();
        expect(
          (bloc.state as ChartReady).window,
          ChartSpan(firstDay: dayOf(2026, 9, 1), lastDay: dayOf(2026, 12, 31)),
        );

        bloc.add(const ChartRangeChanged(ChartRange.y1));
        await pumpEventQueue();
        final ready = bloc.state as ChartReady;
        expect(
          ready.window,
          ChartSpan(firstDay: dayOf(2025, 12, 1), lastDay: dayOf(2026, 12, 31)),
        );
        expectFactsOverWindow(ready);
        expect(data.reads, hasLength(1));
      },
    );

    test('another bucket asks again, as a fold does — a new name with it '
        'still does not', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRedefined(chartOf().copyWith(bucket: ChartBucket.week)));
      await pumpEventQueue();
      expect(data.reads, hasLength(2));
      expect(data.reads.last.bucket, ChartBucket.week);
      final ready = bloc.state as ChartReady;
      expect(ready.chart.bucket, ChartBucket.week);
      expect(ready.window.lastDay, today, reason: 'Sunday ends the week');
      expect(ready.window.firstDay, dayOf(2026, 9, 7));

      bloc.add(
        ChartRedefined(
          chartOf(name: 'Body weight').copyWith(bucket: ChartBucket.week),
        ),
      );
      await pumpEventQueue();
      expect(data.reads, hasLength(2), reason: 'a name is no part of the read');
      expect(bloc.state.chart.name, 'Body weight');
    });

    test('a read held under a refold keeps the chart that read it, so a '
        'chip never widens it by the new bucket', () async {
      data.readings = [
        (day: dayOf(2026, 11, 10), value: 94),
        (day: dayOf(2026, 11, 20), value: 93),
        (day: today, value: 92.5),
      ];
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      final gate = data.gate = Completer<void>();

      bloc.add(ChartRedefined(chartOf().copyWith(bucket: ChartBucket.week)));
      await pumpEventQueue();
      bloc.add(const ChartRangeChanged(ChartRange.m1));
      await pumpEventQueue();

      final loading = bloc.state as ChartLoading;
      expect(loading.chart.bucket, ChartBucket.week);
      expect(loading.range, ChartRange.m1);
      final held = loading.previous!;
      expect(held.chart.bucket, ChartBucket.day);
      expect(held.range, ChartRange.m1);
      expect(held.window, chartWindowOf(ChartRange.m1, today: today));
      expectFactsOverWindow(held);
      expect(held.facts.single.count, 2, reason: 'Nov 20 and today');

      gate.complete();
      await pumpEventQueue();
      final ready = bloc.state as ChartReady;
      expect(ready.chart.bucket, ChartBucket.week);
      // A month back is Friday, Nov 13: its Monday week starts on the 9th.
      expect(
        ready.window,
        ChartSpan(firstDay: dayOf(2026, 11, 9), lastDay: today),
      );
      expectFactsOverWindow(ready);
      expect(ready.facts.single.count, 3);
    });
  });

  group('a database switch under the page', () {
    test('the chart reads again through the new reader at once, and hears '
        'its notes from then on', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      // What `resetInstance()` does to a page that already resolved the old
      // service: its stream is closed, and the next reader is another
      // object.
      final next = _FakeChartData()
        ..today = data.today
        ..readings = data.readings;
      final retired = data;
      data = next;
      await retired.dispose();
      await pumpEventQueue();

      expect(next.reads, hasLength(1), reason: 'the other database is drawn');
      expect(bloc.state, isA<ChartReady>());

      next.announce({'note-1'});
      await pumpEventQueue();

      expect(next.reads, hasLength(2), reason: 'subscribed to the new reader');
      expect(bloc.state, isA<ChartReady>());
    });

    test('a covered chart is marked and reads the new reader when it is in '
        'front again', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      bloc.add(const ChartVisibilityChanged(false));
      await pumpEventQueue();

      final next = _FakeChartData()
        ..today = data.today
        ..readings = data.readings;
      final retired = data;
      data = next;
      await retired.dispose();
      await pumpEventQueue();
      expect(next.reads, isEmpty, reason: 'a covered chart reads nothing');

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(next.reads, hasLength(1));
      expect(bloc.state, isA<ChartReady>());
    });
  });

  group('the view kept on this phone (DI–DL)', () {
    late _FakeViewMemory memory;
    final december = ChartSpan(
      firstDay: dayOf(2026, 12, 1),
      lastDay: dayOf(2026, 12, 31),
    );

    setUp(() async {
      memory = _FakeViewMemory();
      await bloc.close();
    });

    /// The page's bloc over [memory] — or over [reader] where one is given —
    /// on a chart that opens on 3M.
    ChartBloc open({FutureOr<ChartViewMemory?> Function()? reader}) =>
        bloc = ChartBloc(
          chart: chartOf(),
          data: () => data,
          memory: reader ?? () => memory,
        );

    test('a chart opens on the preset kept for it: built loading on the '
        'Opens on, the recall names the kept view first, and only the kept '
        'view is ever folded', () async {
      memory.kept = (range: ChartRange.m1, span: null);
      open();
      expect(bloc.state, isA<ChartLoading>());
      expect(bloc.state.range, ChartRange.m3, reason: 'how the bloc is built');
      final states = listen();

      bloc.add(const ChartOpened());
      await pumpEventQueue();

      expect(states.first, isA<ChartLoading>());
      expect(states.first.range, ChartRange.m1);
      expect(states.whereType<ChartReady>().map((s) => s.range).toSet(), {
        ChartRange.m1,
      });
      expect(states.map((s) => s.range).toSet(), {ChartRange.m1});
      expect((bloc.state as ChartReady).range, ChartRange.m1);
      expect(data.reads, hasLength(1));
    });

    test('the memory is asked as the pick is made, so a switch before its '
        'write runs cannot take it to another database', () async {
      final other = _FakeViewMemory();
      var current = memory;
      var asks = 0;
      open(
        reader: () {
          asks++;
          return current;
        },
      );
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect(asks, 1, reason: 'the recall');

      final held = memory.writeGate = Completer<void>();
      bloc.add(const ChartRangeChanged(ChartRange.m1));
      bloc.add(const ChartRangeChanged(ChartRange.y1));
      await pumpEventQueue();
      expect(asks, 3, reason: 'each pick asked as it was made');
      // A database switch while the first write is held and the second
      // waits behind it.
      current = other;
      held.complete();
      await pumpEventQueue();

      expect(asks, 3);
      expect(memory.remembered, [
        (range: ChartRange.m1, span: null),
        (range: ChartRange.y1, span: null),
      ]);
      expect(other.remembered, isEmpty);
    });

    test('a chart opens on the window kept for it', () async {
      data.readings = [
        (day: dayOf(2026, 11, 30), value: 93.0),
        ...data.readings,
      ];
      memory.kept = (range: ChartRange.custom, span: december);
      open();
      final states = listen();

      bloc.add(const ChartOpened());
      await pumpEventQueue();

      expect(states.map((s) => s.span).toSet(), {december});
      final ready = bloc.state as ChartReady;
      expect(ready.range, ChartRange.custom);
      expect(ready.facts.single.count, 2, reason: 'November is left out');
    });

    test('a pick taken while the kept view is looked up wins', () async {
      memory
        ..kept = (range: ChartRange.m1, span: null)
        ..recallGate = Completer<void>();
      open();

      bloc.add(const ChartOpened());
      await pumpEventQueue();
      bloc.add(const ChartRangeChanged(ChartRange.y1));
      await pumpEventQueue();
      memory.recallGate!.complete();
      await pumpEventQueue();

      expect((bloc.state as ChartReady).range, ChartRange.y1);
      expect(memory.remembered, [(range: ChartRange.y1, span: null)]);
    });

    test('every pick is handed over, and of two in a row the last is kept, '
        'even when the first is slower', () async {
      open();
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      final held = memory.writeGate = Completer<void>();
      bloc.add(const ChartRangeChanged(ChartRange.m1));
      bloc.add(ChartRangeChanged(ChartRange.custom, span: december));
      await pumpEventQueue();
      expect(bloc.state.span, december, reason: 'a pick never waits');
      expect(memory.remembered, isEmpty, reason: 'the first write is held');
      held.complete();
      await pumpEventQueue();

      expect(memory.remembered, [
        (range: ChartRange.m1, span: null),
        (range: ChartRange.custom, span: december),
      ]);
      expect(memory.kept, (range: ChartRange.custom, span: december));
      expect(data.reads, hasLength(1), reason: 'a pick reads no note');
    });

    test('over the real memory: a pick reopens, and picking back to the '
        'Opens on forgets it', () async {
      final db = await openTestDatabase();
      addTearDown(db.close);
      final views = ChartViewMemory.over(db);
      Future<ChartRange> reopened() async {
        await bloc.close();
        open(reader: () => views);
        bloc.add(const ChartOpened());
        await pumpEventQueue();
        return (bloc.state as ChartReady).range;
      }

      open(reader: () => views);
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      bloc.add(const ChartRangeChanged(ChartRange.m6));
      await pumpEventQueue();
      expect(await reopened(), ChartRange.m6);

      bloc.add(const ChartRangeChanged(ChartRange.m3));
      await pumpEventQueue();
      expect(await reopened(), ChartRange.m3);
      expect(await db.userSettingsDao.getValue('chart_view_chart-1'), isNull);
    });

    test('an edit that moves the Opens on takes the view over at once and '
        'forgets the kept one (DK)', () async {
      memory.kept = (range: ChartRange.m1, span: null);
      open();
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRedefined(chartOf(range: ChartRange.y1)));
      await pumpEventQueue();

      expect((bloc.state as ChartReady).range, ChartRange.y1);
      expect(memory.forgotten, ['chart-1']);
      expect(data.reads, hasLength(1), reason: 'a range is no read');
    });

    test('an edit that keeps the Opens on leaves the view shown', () async {
      memory.kept = (range: ChartRange.m1, span: null);
      open();
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      bloc.add(ChartRedefined(chartOf(name: 'Body weight')));
      await pumpEventQueue();

      expect((bloc.state as ChartReady).range, ChartRange.m1);
      expect(bloc.state.chart.name, 'Body weight');
      expect(memory.forgotten, isEmpty);
    });

    test('a memory that fails opens the chart on its Opens on, and a pick '
        'still moves', () async {
      memory.failure = StateError('no settings');
      memory.kept = (range: ChartRange.m1, span: null);
      open();
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect((bloc.state as ChartReady).range, ChartRange.m3);

      bloc.add(const ChartRangeChanged(ChartRange.y1));
      await pumpEventQueue();
      expect((bloc.state as ChartReady).range, ChartRange.y1);

      await bloc.close();
      open(reader: () => throw StateError('no database'));
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect((bloc.state as ChartReady).range, ChartRange.m3);
    });

    test('no memory given: the chart opens on its Opens on and a pick is '
        'kept nowhere', () async {
      memory.kept = (range: ChartRange.m1, span: null);
      bloc = ChartBloc(chart: chartOf(), data: () => data);
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      bloc.add(const ChartRangeChanged(ChartRange.y1));
      await pumpEventQueue();

      expect((bloc.state as ChartReady).range, ChartRange.y1);
      expect(memory.remembered, isEmpty);
    });
  });

  group('a day that passed while the page was away (§16 DR)', () {
    final today = dayOf(2026, 12, 13);
    final tomorrow = dayOf(2026, 12, 14);

    Future<void> openAndCover() async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect((bloc.state as ChartReady).today, today);
      bloc.add(const ChartVisibilityChanged(false));
      await pumpEventQueue();
    }

    test('back in front on a later day: one read, on the new today', () async {
      await openAndCover();
      data.today = tomorrow;
      final states = listen();

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(data.reads, hasLength(2));
      final ready = states.last as ChartReady;
      expect(ready.today, tomorrow);
      expect(ready.range, ChartRange.m3);
      expect(ready.window.lastDay, tomorrow);
    });

    test('said to be in front again, a chart in view all the while takes the '
        'new day', () async {
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      data.today = tomorrow;

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(data.reads, hasLength(2));
      expect((bloc.state as ChartReady).today, tomorrow);
    });

    test('back in front on the same day: no read and no state', () async {
      await openAndCover();
      final states = listen();

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(data.reads, hasLength(1));
      expect(states, isEmpty);
    });

    test('a daily chart back in front on the same day asks the reader '
        'nothing, so no cover can slip in before the answer', () async {
      await bloc.close();
      var asks = 0;
      bloc = ChartBloc(
        chart: chartOf(),
        data: () {
          asks++;
          return data;
        },
      );
      await openAndCover();
      asks = 0;
      final states = listen();

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(asks, 0);
      expect(data.reads, hasLength(1));
      expect(states, isEmpty);
    });

    test('a failed chart back in front on a later day reads nothing', () async {
      data.failure = StateError('no notes here');
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect(bloc.state, isA<ChartFailed>());
      bloc.add(const ChartVisibilityChanged(false));
      await pumpEventQueue();
      data
        ..failure = null
        ..today = tomorrow;

      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      expect(data.reads, hasLength(1));
      expect(bloc.state, isA<ChartFailed>());
    });

    test('a day that passes out of sight reads nothing until the page is '
        'back', () async {
      await openAndCover();
      data.today = tomorrow;
      final states = listen();

      bloc.add(const ChartVisibilityChanged(false));
      await pumpEventQueue();

      expect(data.reads, hasLength(1));
      expect(states, isEmpty);
    });

    test('over the real reader: the read of the new day scans no note, the '
        'readings are remembered by content', () async {
      final db = await openTestDatabase();
      addTearDown(db.close);
      addTearDown(ChartDataService.resetInstance);
      final folderId = (await db.folderDao.createFolder(name: 'Training')).id;
      final note = await db.noteDao.createNote(
        folderId: folderId,
        title: 'Log',
        content: '12.12.2026 92.8kg\n13.12.2026 92.5kg',
      );
      var now = DateTime(2026, 12, 13, 23, 50);
      final service = ChartDataService.forTesting(
        repository: NoteRepository(database: db),
        clock: () => now,
      );
      await bloc.close();
      bloc = ChartBloc(
        chart: chartOf(noteIds: [note.id]),
        data: () => service,
      );
      ChartDataService.noteReads = 0;
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect((bloc.state as ChartReady).today, today);
      expect(ChartDataService.noteReads, 1);

      bloc.add(const ChartVisibilityChanged(false));
      await pumpEventQueue();
      now = DateTime(2026, 12, 14, 0, 10);
      ChartDataService.noteReads = 0;
      bloc.add(const ChartVisibilityChanged(true));
      await pumpEventQueue();

      final ready = bloc.state as ChartReady;
      expect(ready.today, tomorrow);
      expect(ready.window.lastDay, tomorrow);
      expect(ready.data.series.single.reading.data.values, [92.8, 92.5]);
      expect(ChartDataService.noteReads, 0);

      final states = listen();
      bloc.add(
        ChartRedefined(
          ready.chart.copyWith(lines: const [ChartReferenceLine(at: 95)]),
        ),
      );
      await pumpEventQueue();
      expect(ChartDataService.noteReads, 0, reason: 'a line reads no note');
      expect((states.single as ChartReady).chart.lines, hasLength(1));

      final held = ready.data.series.single.reading.data;
      bloc.add(ChartRedefined(bloc.state.chart.copyWith(averageDays: 30)));
      await pumpEventQueue();
      final trend = bloc.state as ChartReady;
      final folded = trend.data.series.single.reading.data;
      expect(folded, isNot(same(held)), reason: 'folded again');
      expect(folded.averageDays, 30);
      expect(ChartDataService.noteReads, 0, reason: 'the days read no note');
    });
  });

  group('the week start before the read lands (§16 DT)', () {
    final today = dayOf(2026, 12, 13);

    SavedChart weekly() =>
        chartOf(range: ChartRange.m1).copyWith(bucket: ChartBucket.week);

    test('a weekly chart on Sunday weeks loads on the window its read '
        'draws', () async {
      await bloc.close();
      data.weekStart = DateTime.sunday;
      bloc = ChartBloc(chart: weekly(), data: () => data);
      final states = listen();

      bloc.add(const ChartOpened());
      await pumpEventQueue();

      final loading = states.whereType<ChartLoading>().first;
      expect(loading.weekStart, DateTime.sunday);
      final ready = states.last as ChartReady;
      ChartSpan windowOn(int weekStart) => chartWindowOf(
        loading.range,
        today: today,
        span: loading.span,
        bucket: ChartBucket.week,
        weekStart: weekStart,
      );
      expect(windowOn(loading.weekStart!), ready.window);
      expect(windowOn(DateTime.monday), isNot(ready.window));
      expect(data.weekStartAsks, 1);
    });

    test('a failed read keeps the week start it learned', () async {
      await bloc.close();
      data
        ..weekStart = DateTime.sunday
        ..failure = StateError('no notes here');
      bloc = ChartBloc(chart: weekly(), data: () => data);

      bloc.add(const ChartOpened());
      await pumpEventQueue();

      expect((bloc.state as ChartFailed).weekStart, DateTime.sunday);
    });

    test('a daily chart asks no week start before its read', () async {
      final states = listen();

      bloc.add(const ChartOpened());
      await pumpEventQueue();

      expect(data.weekStartAsks, 0);
      expect(states.whereType<ChartLoading>().single.weekStart, isNull);
      expect(states.last, isA<ChartReady>());
    });

    test('a daily read learns no week start: a redefine to weekly loads on '
        'the calendar\'s weeks, not Monday', () async {
      data.weekStart = DateTime.sunday;
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect((bloc.state as ChartReady).data.weekStart, DateTime.monday);
      final gate = data.gate = Completer<void>();

      bloc.add(ChartRedefined(weekly()));
      await pumpEventQueue();

      expect((bloc.state as ChartLoading).weekStart, DateTime.sunday);
      expect(data.weekStartAsks, 1);
      gate.complete();
      await pumpEventQueue();
      expect((bloc.state as ChartReady).data.weekStart, DateTime.sunday);
    });

    test('a failed daily chart redefined to weekly loads on the calendar\'s '
        'weeks', () async {
      data
        ..weekStart = DateTime.sunday
        ..failure = StateError('no notes here');
      bloc.add(const ChartOpened());
      await pumpEventQueue();
      expect((bloc.state as ChartFailed).weekStart, isNull);
      data
        ..failure = null
        ..gate = Completer<void>();

      bloc.add(ChartRedefined(weekly()));
      await pumpEventQueue();

      expect((bloc.state as ChartLoading).weekStart, DateTime.sunday);
      data.gate!.complete();
      await pumpEventQueue();
    });

    test('a week start the recall cannot read opens the chart as a daily '
        'one opens', () async {
      await bloc.close();
      data.weekStartUnread = true;
      bloc = ChartBloc(chart: weekly(), data: () => data);
      final states = listen();

      bloc.add(const ChartOpened());
      await pumpEventQueue();

      expect(states.whereType<ChartLoading>().single.weekStart, isNull);
      expect(states.last, isA<ChartReady>());
      expect(data.reads, hasLength(1));
    });

    test('a kept view and a weekly chart: one state names both', () async {
      await bloc.close();
      final memory = _FakeViewMemory()
        ..kept = (range: ChartRange.m3, span: null);
      data.weekStart = DateTime.sunday;
      bloc = ChartBloc(chart: weekly(), data: () => data, memory: () => memory);
      final states = listen();

      bloc.add(const ChartOpened());
      await pumpEventQueue();

      final loading = states.whereType<ChartLoading>().single;
      expect(states.first, same(loading));
      expect(loading.range, ChartRange.m3);
      expect(loading.weekStart, DateTime.sunday);
      expect((states.last as ChartReady).range, ChartRange.m3);
    });

    test('two resolves that land in one flush subscribe once', () async {
      await bloc.close();
      await pumpEventQueue();
      data.subscribes = 0;
      final reader = Completer<ChartDataService>();
      bloc = ChartBloc(chart: weekly(), data: () => reader.future);
      bloc.add(const ChartOpened());
      await pumpEventQueue();

      reader.complete(data);
      await pumpEventQueue();

      expect(data.subscribes, 1);
      expect(bloc.state, isA<ChartReady>());
    });
  });
}

/// This phone's kept views, scripted: what a recall answers, every pick
/// handed over in order, and gates that hold a recall or the next write.
class _FakeViewMemory implements ChartViewMemory {
  ChartView? kept;
  final List<ChartView> remembered = [];
  final List<String> forgotten = [];
  Completer<void>? recallGate;

  /// Holds the next write only, so a later one would overtake it unless
  /// the bloc chains them.
  Completer<void>? writeGate;
  Object? failure;

  @override
  Future<ChartView?> recall(SavedChart chart) async {
    await recallGate?.future;
    if (failure case final failure?) throw failure;
    return kept;
  }

  @override
  Future<void> remember(
    SavedChart chart,
    ChartRange range,
    ChartSpan? span,
  ) async {
    final gate = writeGate;
    writeGate = null;
    await gate?.future;
    if (failure case final failure?) throw failure;
    remembered.add((range: range, span: span));
    kept = (range: range, span: span);
  }

  @override
  Future<void> forget(String chartId) async {
    forgotten.add(chartId);
    kept = null;
  }

  @override
  Future<void> sweep(Set<String> liveIds) =>
      throw UnsupportedError('the store sweeps, never the page');
}
