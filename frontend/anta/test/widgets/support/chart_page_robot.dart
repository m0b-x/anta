import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/controllers/chart_setup_flow.dart';
import 'package:anta/models/chart_data.dart';
import 'package:anta/models/chart_note_readings.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/services/chart_service.dart';
import 'package:anta/utils/calendar_check_pattern.dart';
import 'package:anta/widgets/charts/series_plot_painters.dart';
import 'package:anta/widgets/charts/series_readout.dart';

import 'series_plot_robot.dart';

/// A chart's page bloc, scripted: it holds the state a test shows and keeps
/// every event the page sent, and reads nothing.
class FakeChartBloc extends Bloc<ChartEvent, ChartState> {
  FakeChartBloc(super.initialState) {
    on<ChartEvent>((event, _) => events.add(event));
  }

  final List<ChartEvent> events = [];

  // ignore: invalid_use_of_visible_for_testing_member
  void show(ChartState state) => emit(state);
}

/// The store, scripted: what it lists, what it was asked to delete, and a
/// change it can announce, as a pull or another surface's write would.
class FakeChartService implements ChartService {
  FakeChartService(this.listed);

  List<SavedChart> listed;
  final List<String> deleted = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();

  /// Lists [charts] and says so, as the store does after a write elsewhere.
  void relist(List<SavedChart> charts) {
    listed = charts;
    _changes.add(null);
  }

  Future<void> dispose() => _changes.close();

  @override
  Stream<void> get changes => _changes.stream;

  @override
  List<SavedChart> get charts => listed;

  @override
  bool get isFull => listed.length >= ChartMetrics.maxCharts;

  @override
  Future<SavedChart?> create(SavedChart draft) async => null;

  @override
  Future<ChartWriteOutcome> save(SavedChart chart) async {
    listed = [for (final one in listed) one.id == chart.id ? chart : one];
    return ChartWriteOutcome.written;
  }

  @override
  Future<void> delete(String id) async {
    deleted.add(id);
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

/// The setup's trip, scripted: how often the page opened it, on what, and
/// the chart it answers.
class FakeChartSetupFlow implements ChartSetupFlow {
  final List<SavedChart> edited = [];
  SavedChart? answer;

  @override
  Future<SavedChart?> edit(
    BuildContext context, {
    required ChartsBloc charts,
    required SavedChart chart,
  }) async {
    edited.add(chart);
    return answer;
  }

  @override
  Future<SavedChart?> create(
    BuildContext context, {
    required ChartsBloc charts,
    ({String id, String title})? fromNote,
  }) async => null;
}

/// Weight, read from one note, with a goal of 90: the specs' chart.
SavedChart weightChart({
  String id = 'c1',
  String name = 'Weight',
  List<String> noteIds = const ['n1'],
  List<ChartSeries> series = const [
    ChartSeries(name: 'Weight', key: 'kg', goal: 90),
  ],
  ChartRange range = ChartRange.y1,
}) => SavedChart(
  id: id,
  name: name,
  source: NotesChartSource(noteIds: noteIds),
  range: range,
  average: true,
  series: series,
  createdAt: DateTime.utc(2026, 1, 1),
);

/// [series]' values as the chart's notes source would hand them: each day
/// read from line i of note `n<series>`, as of [chartToday].
ChartData chartDataOf(
  List<ChartSeriesData> series, {
  List<ChartNoteLeftOut> notesLeftOut = const [],
  int notesRead = 1,
  List<int> afterToday = const [],
  List<CheckPatternProblem?> problems = const [],
}) => ChartData(
  series: [
    for (var at = 0; at < series.length; at++)
      ChartSeriesResult(
        reading: ChartSeriesReading.fold(
          notes: [
            ChartNoteReadings(
              noteId: 'n${at + 1}',
              readings: [
                for (var i = 0; i < series[at].days.length; i++)
                  (
                    day: series[at].days[i],
                    value: series[at].values[i],
                    line: i,
                  ),
                for (
                  var i = 0;
                  i < (at < afterToday.length ? afterToday[at] : 0);
                  i++
                )
                  (day: chartToday + i + 1, value: 1.0, line: 10000 + i),
              ],
            ),
          ],
          fold: ChartFold.last,
          today: chartToday,
        ),
        linesWithoutDate: 0,
        problem: at < problems.length ? problems[at] : null,
      ),
  ],
  notesLeftOut: notesLeftOut,
  notesRead: notesRead,
  today: chartToday,
);

/// [data] for [chart] on [range], with the facts the bloc computes.
ChartReady readyOf(
  SavedChart chart,
  ChartData data, {
  ChartRange? range,
  int stamp = 1,
}) {
  final shown = range ?? chart.range;
  return ChartReady(
    chart: chart,
    range: shown,
    data: data,
    facts: [
      for (var at = 0; at < data.series.length; at++)
        data.series[at].reading.data.factsFor(
          shown,
          today: data.today,
          goal: chart.series[at].goal,
        ),
    ],
    stamp: stamp,
  );
}

/// Finders over a chart's page.
class ChartPageRobot {
  ChartPageRobot(this.tester);

  final WidgetTester tester;

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  /// The chart card: the `Material` the readout sits in.
  Finder get card => find
      .ancestor(of: find.byType(SeriesReadout), matching: find.byType(Material))
      .first;

  Rect get cardRect => tester.getRect(card);

  /// The painted plot: the plot layer's `CustomPaint`.
  Finder get plotLayer => find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is SeriesPlotPainter,
  );

  /// A tap at [fraction] of the painted plot's width, mid-height.
  Future<void> readAt(double fraction) async {
    final rect = tester.getRect(plotLayer);
    await tester.tapAt(
      Offset(rect.left + rect.width * fraction, rect.center.dy),
    );
    await tester.pump();
  }

  Finder get closeReading => byId(SemanticsIds.chartReadoutLatest);

  Finder chip(String id) => byId(id);

  Finder valueRow(int day) => byId(SemanticsIds.chartValueDay(day));
}
