import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/chart_limits.dart';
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
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/settings_reorder.dart';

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
  final List<List<String>> reordered = [];

  /// Every write throws, as a store whose database went away does.
  bool failWrites = false;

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
  bool get isFull => listed.length >= ChartLimits.maxCharts;

  @override
  Future<SavedChart?> create(SavedChart draft) async => null;

  @override
  Future<ChartWriteOutcome> save(SavedChart chart, {SavedChart? base}) async {
    if (failWrites) throw StateError('no store');
    listed = [for (final one in listed) one.id == chart.id ? chart : one];
    return ChartWriteOutcome.written;
  }

  /// Refused for a chart it does not list or cannot read, as the store
  /// refuses on the row.
  @override
  Future<ChartWriteOutcome> rename(String id, String name) async {
    if (failWrites) throw StateError('no store');
    final stored = listed.where((one) => one.id == id).firstOrNull;
    if (stored == null || !stored.isReadable) return ChartWriteOutcome.refused;
    return save(stored.copyWith(name: name));
  }

  @override
  Future<void> delete(String id) async {
    if (failWrites) throw StateError('no store');
    deleted.add(id);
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
    if (failWrites) throw StateError('no store');
    reordered.add(orderedIds);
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

/// The Charts list's bloc over [FakeChartService], keeping every event the
/// page added: the real bloc, so a press runs to the store and back.
class RecordingChartsBloc extends ChartsBloc {
  RecordingChartsBloc(FakeChartService service)
    : super(service: service, resolve: () => service);

  final List<ChartsEvent> events = [];

  @override
  void add(ChartsEvent event) {
    if (event is! ChartsStoreChanged) events.add(event);
    super.add(event);
  }
}

/// The setup's trip, scripted: how often the page opened it, on what, and
/// the chart it answers.
class FakeChartSetupFlow implements ChartSetupFlow {
  final List<SavedChart> edited = [];
  SavedChart? answer;

  /// How often a new chart's setup was opened, and the chart it answers.
  int creates = 0;
  SavedChart? created;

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
  }) async {
    creates++;
    return created;
  }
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

/// Four body measurements read from one note, a goal on Chest alone: the
/// several-series page of the specs' renders.
SavedChart measurementsChart() => weightChart(
  id: 'c2',
  name: 'Measurements',
  series: const [
    ChartSeries(name: 'Chest', key: 'chest', goal: 100),
    ChartSeries(name: 'Waist', key: 'waist', colour: 1),
    ChartSeries(name: 'Hips', key: 'hips', colour: 2),
    ChartSeries(name: 'Thigh', key: 'thigh', colour: 3),
  ],
);

/// A year of [measurementsChart]'s values, each series measured on its own
/// days — Chest most days, the others on fewer — and all four today.
ChartData measurementsYear() => chartDataOf([
  weightYear(from: 104.5, to: 101.2, last: 101, seed: 11, skip: 0.1),
  weightYear(from: 88.3, to: 83.6, last: 83.5, seed: 23, skip: 0.45),
  weightYear(from: 102.4, to: 99.1, last: 99, seed: 31, skip: 0.5),
  weightYear(from: 60.2, to: 57.6, last: 57.5, seed: 43, skip: 0.4),
]);

/// [series]' values as the chart's notes source would hand them: each day
/// read from line i of note `n<series>`, as of [today], or
/// [chartToday], and folded as [later] and [bucket] say, a week starting on
/// [weekStart], the trend over the [averageDays] of the chart it is read for.
ChartData chartDataOf(
  List<ChartSeriesData> series, {
  int averageDays = ChartLimits.averageDaysDefault,
  List<ChartNoteLeftOut> notesLeftOut = const [],
  int notesRead = 1,
  List<int> afterToday = const [],
  List<CheckPatternProblem?> problems = const [],
  ChartLater later = ChartLater.apart,
  ChartBucket bucket = ChartBucket.day,
  int weekStart = DateTime.monday,
  int? today,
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
                  (
                    day: (today ?? chartToday) + i + 1,
                    value: 1.0,
                    line: 10000 + i,
                  ),
              ],
            ),
          ],
          fold: ChartFold.last,
          today: today ?? chartToday,
          later: later,
          bucket: bucket,
          weekStart: weekStart,
          averageDays: averageDays,
        ),
        linesWithoutDate: 0,
        problem: at < problems.length ? problems[at] : null,
      ),
  ],
  notesLeftOut: notesLeftOut,
  notesRead: notesRead,
  today: today ?? chartToday,
  weekStart: weekStart,
);

/// [data] for [chart] on [range] — on [span] as a custom window when one is
/// given — with the window and the facts the bloc computes.
ChartReady readyOf(
  SavedChart chart,
  ChartData data, {
  ChartRange? range,
  ChartSpan? span,
  int stamp = 1,
}) {
  final shownSpan = span ?? (range == null ? chart.span : null);
  final shown = shownSpan != null ? ChartRange.custom : range ?? chart.range;
  // The series the page draws, as the bloc takes them.
  final series = [
    for (final one in data.series.take(chart.series.length)) one.reading.data,
  ];
  final window = chartWindowOf(
    shown,
    today: data.today,
    span: shownSpan,
    firstValueDay: chartFirstValueDay(series),
    lastValueDay: chartLastValueDay(series),
    bucket: chart.bucket,
    weekStart: data.weekStart,
  );
  return ChartReady(
    chart: chart,
    range: shown,
    span: shownSpan,
    data: data,
    window: window,
    facts: [
      for (var at = 0; at < data.series.length; at++)
        data.series[at].reading.data.factsBetween(
          window.firstDay,
          window.lastDay,
          goal: chart.series[at].goal,
        ),
    ],
    stamp: stamp,
  );
}

/// The window from [first] to [last], both counted in.
ChartSpan spanOf(DateTime first, DateTime last) =>
    ChartSpan(firstDay: chartDayOfDate(first), lastDay: chartDayOfDate(last));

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

  /// The window line's label — the Custom chip — and its two arrows.
  Finder get windowLabel => byId(SemanticsIds.chartRangeCustom);
  Finder get previous => byId(SemanticsIds.chartWindowPrevious);
  Finder get next => byId(SemanticsIds.chartWindowNext);

  /// The window line: the row the arrows stand in.
  Rect get lineRect => tester.getRect(
    find.ancestor(of: previous, matching: find.byType(Row)).first,
  );

  /// Whether an arrow takes a press.
  bool enabled(Finder arrow) =>
      tester
          .widget<IconButton>(
            find.descendant(of: arrow, matching: find.byType(IconButton)),
          )
          .onPressed !=
      null;

  /// The [FormChip] under [chip]: a range chip's, or the window label's.
  FormChip chipWidget(Finder chip) => tester.widget<FormChip>(
    find.descendant(of: chip, matching: find.byType(FormChip)),
  );
}

/// Finders and presses over the Charts list.
class ChartsPageRobot {
  ChartsPageRobot(this.tester);

  final WidgetTester tester;

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  Finder row(String id) => byId(SemanticsIds.chartRow(id));

  double topOf(String id) => tester.getTopLeft(row(id)).dy;

  Future<void> openMenu(String id) async {
    await tester.tap(byId(SemanticsIds.chartRowMenu(id)));
    await tester.pumpAndSettle();
  }

  /// The open menu's item under [id].
  PopupMenuItem<Object?> menuItem(String id) =>
      tester.widget<PopupMenuItem<Object?>>(
        find.ancestor(
          of: byId(id),
          matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
        ),
      );

  Future<void> pick(String id) async {
    await tester.tap(byId(id));
    await tester.pumpAndSettle();
  }

  /// Lets the bloc, which runs on the real zone, answer a press, then draws
  /// what it emitted.
  Future<void> flush() async {
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
  }

  /// Drags [id]'s handle by [rows] of its own height, in small steps, and does
  /// [inTheHand] with the row halfway.
  Future<void> dragBy(
    String id,
    double rows, {
    Future<void> Function()? inTheHand,
  }) async {
    final handle = find.descendant(
      of: row(id),
      matching: find.byType(ReorderHandle),
    );
    final from = tester.getCenter(handle);
    final to = from + Offset(0, tester.getSize(row(id)).height * rows);
    final gesture = await tester.startGesture(from);
    await tester.pump(const Duration(milliseconds: 16));
    for (var step = 1; step <= 20; step++) {
      if (step == 10) await inTheHand?.call();
      await gesture.moveTo(Offset.lerp(from, to, step / 20)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await gesture.up();
    await tester.pumpAndSettle();
  }
}
