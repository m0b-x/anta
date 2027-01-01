import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show Tristate;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart' show SemanticsNode;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_limits.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/chart_data.dart';
import 'package:anta/models/chart_note_entry.dart';
import 'package:anta/models/chart_note_readings.dart';
import 'package:anta/models/chart_preview.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/chart_data_service.dart';
import 'package:anta/services/chart_view_memory.dart';
import 'package:anta/utils/calendar_check_pattern.dart';
import 'package:anta/widgets/chart_timeframe_sheet.dart';
import 'package:anta/widgets/charts/chart_words.dart'
    show ChartNumbers, chartBucketName;
import 'package:anta/widgets/charts/series_plot.dart';
import 'package:anta/widgets/charts/series_plot_words.dart'
    show chartRoundedAverage;
import 'package:anta/widgets/charts/series_readout.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/chart_page_robot.dart';
import 'support/series_plot_robot.dart';
import 'support/text_cuts.dart';

/// A scaler that is not linear, as Android 14's: it grows a caption by half
/// and what is over 17 by less.
class _BentTextScaler extends TextScaler {
  const _BentTextScaler();

  @override
  double scale(double fontSize) =>
      fontSize <= 17 ? fontSize * 1.5 : 25.5 + (fontSize - 17) * 0.5;

  @override
  double get textScaleFactor => 1.5;
}

/// A chart's page (`docs/note-charts-specs/pages.md` §3 and §7): the card
/// keeps its rect through loading and reading, the chips are a view, the
/// facts fold where the words need it, each message and notice opens the
/// setup, Values is lazy and opens a day's note, and the page follows the
/// store, the route stack and the app's lifecycle.
void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    await initializeDateFormatting('en');
    await initializeDateFormatting('de');
    await initializeDateFormatting('ro');
  });

  final chart = weightChart();
  const nb = '\u00A0';
  late ChartData year;
  late FakeChartBloc chartBloc;
  late FakeChartService service;
  late ChartsBloc charts;
  late FakeChartSetupFlow flow;
  late List<ChartValueSource> opened;
  late bool noteFound;
  Object? noteFailure;

  // The blocs are built here and closed in `tearDown`, on the real zone: one
  // built in a test body lives on its fake clock and never finishes its
  // close. Their handlers run on the real zone too, so a press is flushed
  // with `tester.runAsync(pumpEventQueue)`.
  setUp(() async {
    year = chartDataOf([weightYear()]);
    chartBloc = FakeChartBloc(ChartLoading(chart: chart, range: chart.range));
    service = FakeChartService([chart]);
    charts = ChartsBloc(service: service, resolve: () => service)
      ..add(const ChartsOpened());
    await pumpEventQueue();
    flow = FakeChartSetupFlow();
    opened = [];
    noteFound = true;
    noteFailure = null;
  });

  tearDown(() async {
    await chartBloc.close();
    await charts.close();
    await service.dispose();
  });

  Future<void> flush(WidgetTester tester) async {
    await tester.runAsync(pumpEventQueue);
    await tester.pump();
  }

  /// The page pushed over a root, as `AppNavigator.toChart` pushes it, on a
  /// phone of [size] in [locale] at [scale], or under [scaler].
  Future<void> open(
    WidgetTester tester, {
    ChartState? state,
    SavedChart? shown,
    Locale locale = const Locale('en'),
    double scale = 1.0,
    TextScaler? scaler,
    Size size = const Size(360, 780),
    Future<CalendarAppearance>? appearance,
    Future<CalendarAppearance> Function()? readAppearance,
    ChartDataService? reader,
    ChartViewMemory? views,
  }) async {
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = size;
    addTearDown(tester.view.reset);
    if (state != null) chartBloc.show(state);
    // With a reader, the page builds its own bloc, as in the app.
    final page = ChartPage.forTesting(
      chart: shown ?? chart,
      chartBloc: reader == null ? chartBloc : null,
      chartsBloc: charts,
      flow: flow,
      chartData: () => reader!,
      viewMemory: () => views,
      calendarAppearance:
          readAppearance ??
          () async => appearance ?? const CalendarAppearance(),
      openNote: (context, source) async {
        opened.add(source);
        if (noteFailure case final failure?) throw failure;
        return noteFound;
      },
    );
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [AppNavigator.routeObserver],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: scaler ?? TextScaler.linear(scale)),
          child: child!,
        ),
        onGenerateRoute: (settings) => MaterialPageRoute<void>(
          settings: settings,
          builder: (_) => const SizedBox.shrink(),
        ),
        onGenerateInitialRoutes: (_) => [
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('root')),
          ),
          MaterialPageRoute<void>(builder: (_) => page),
        ],
      ),
    );
    await tester.pump();
  }

  testWidgets('loading then data leaves the card\'s rect where it was', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester);
    final loading = robot.cardRect;
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('—'), findsNWidgets(4));
    expect(robot.byId(SemanticsIds.chartValues), findsNothing);

    chartBloc.show(readyOf(chart, year));
    await tester.pump();

    expect(robot.cardRect, loading);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text('DECEMBER 2026'), findsOneWidget);
  });

  for (final locale in const [Locale('en'), Locale('de')]) {
    testWidgets('at 2.0 in ${locale.languageCode}, a series without a goal '
        'keeps the card\'s rect when its data lands', (tester) async {
      final robot = ChartPageRobot(tester);
      final noGoal = weightChart(
        series: const [ChartSeries(name: 'Weight', key: 'kg')],
      );
      // The data's own year as a window: loading, a preset would end on the
      // clock's day, whose name may take a line fewer than the data's.
      final span = readyOf(noGoal, year).window;
      await open(
        tester,
        state: ChartLoading(
          chart: noGoal,
          range: ChartRange.custom,
          span: span,
        ),
        shown: noGoal,
        locale: locale,
        scale: 2.0,
      );
      final loading = robot.cardRect;

      chartBloc.show(readyOf(noGoal, year, span: span));
      await flush(tester);

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(robot.cardRect, loading);
    });

    testWidgets('at 2.0 in ${locale.languageCode}, a preset keeps the '
        'card\'s rect when data read today lands', (tester) async {
      final robot = ChartPageRobot(tester);
      final noGoal = weightChart(
        series: const [ChartSeries(name: 'Weight', key: 'kg')],
      );
      await open(
        tester,
        state: ChartLoading(chart: noGoal, range: noGoal.range),
        shown: noGoal,
        locale: locale,
        scale: 2.0,
      );
      final loading = robot.cardRect;

      final today = chartDayOfDate(DateTime.now());
      final walk = weightYear();
      final read = chartDataOf([
        chartSeriesOf([
          for (final day in walk.days) day - chartToday + today,
        ], walk.values),
      ], today: today);
      chartBloc.show(readyOf(noGoal, read));
      await flush(tester);

      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(robot.cardRect, loading);
    });
  }

  testWidgets('reference lines are drawn and said from the chart, and the '
      'card keeps its rect through loading and a chip (§17.3)', (tester) async {
    final robot = ChartPageRobot(tester);
    final handle = tester.ensureSemantics();
    final lined = chart.copyWith(
      lines: const [
        ChartReferenceLine(name: 'Start', at: 95),
        ChartReferenceLine(at: -40),
      ],
    );
    await open(
      tester,
      state: ChartLoading(chart: lined, range: lined.range),
      shown: lined,
    );
    final loading = robot.cardRect;
    expect(find.text('Start'), findsOneWidget);

    chartBloc.show(readyOf(lined, year));
    await tester.pump();
    expect(robot.cardRect, loading);
    final plot = tester.widget<SeriesPlot>(find.byType(SeriesPlot));
    expect(
      [for (final one in plot.references) (one.name, one.value)],
      [('Start', 95.0), ('', -40.0)],
    );
    expect(
      tester
          .getSemantics(find.bySemanticsIdentifier(SemanticsIds.chartPlot))
          .label,
      endsWith('Start: line at 95. Line at −40.'),
    );

    chartBloc.show(readyOf(lined, year, range: ChartRange.m1, stamp: 2));
    await tester.pump();
    expect(robot.cardRect, loading);

    // A line taken away while a refold keeps the read: the plot stands as it
    // was read, with the chart that read it.
    chartBloc.show(
      ChartLoading(
        chart: chart,
        range: ChartRange.m1,
        previous: readyOf(lined, year, range: ChartRange.m1, stamp: 2),
      ),
    );
    await tester.pump();
    expect(find.text('Start'), findsOneWidget);
    handle.dispose();
  });

  group('the flat lines (§18 EV, EW)', () {
    List<List<(SeriesPlotLevelKind, double)>> levelsOf(WidgetTester tester) => [
      for (final one
          in tester.widget<SeriesPlot>(find.byType(SeriesPlot)).series)
        [for (final level in one.levels) (level.kind, level.value)],
    ];

    testWidgets('each series stands its lines at its own facts of the window, '
        'unrounded, for the figures the chart asks for', (tester) async {
      final four = measurementsChart();
      final data = measurementsYear();
      final every = four.copyWith(stats: ChartStat.values.toSet());
      final month = readyOf(every, data, range: ChartRange.m1);
      await open(tester, state: month, shown: every);
      expect(levelsOf(tester), [
        for (final facts in month.facts)
          [
            (SeriesPlotLevelKind.mean, facts.average!),
            (SeriesPlotLevelKind.median, facts.median!),
            (SeriesPlotLevelKind.low, facts.low!),
            (SeriesPlotLevelKind.high, facts.high!),
          ],
      ]);

      // They follow the range.
      final all = readyOf(every, data, range: ChartRange.all, stamp: 2);
      chartBloc.show(all);
      await flush(tester);
      expect(all.facts.first.average, isNot(month.facts.first.average));
      expect(levelsOf(tester).first.first, (
        SeriesPlotLevelKind.mean,
        all.facts.first.average!,
      ));

      final one = four.copyWith(stats: {ChartStat.median});
      chartBloc.show(readyOf(one, data, range: ChartRange.m1, stamp: 3));
      await flush(tester);
      expect(levelsOf(tester), [
        for (final facts in month.facts)
          [(SeriesPlotLevelKind.median, facts.median!)],
      ]);
    });

    testWidgets('a chart that asks for none, a series with one value in the '
        'window, and a chart with nothing read have none', (tester) async {
      final lined = chart.copyWith(stats: ChartStat.values.toSet());
      final single = chartDataOf([
        chartSeriesOf([chartToday - 200, chartToday - 3], [94, 92.5]),
      ]);
      for (final (name, state) in [
        ('none asked for', readyOf(chart, year)),
        ('one value', readyOf(lined, single, range: ChartRange.m1, stamp: 2)),
        ('loading', ChartLoading(chart: lined, range: lined.range)),
        ('failed', ChartFailed(chart: lined, range: lined.range, stamp: 3)),
      ]) {
        await open(tester, state: state, shown: state.chart);
        await tester.pump();
        expect(levelsOf(tester), [isEmpty], reason: name);
      }
      final both = readyOf(lined, single, range: ChartRange.y1, stamp: 4);
      await open(tester, state: both, shown: lined);
      expect(levelsOf(tester).single, hasLength(4));
    });

    testWidgets('one value\'s say their name and number at the line, as the '
        'facts say them, and the key names the trend alone with its own days; '
        'the card is as tall loading, loaded, reading and over another range '
        '(L94, L96)', (tester) async {
      final robot = ChartPageRobot(tester);
      final lined = chart.copyWith(
        averageDays: 30,
        stats: ChartStat.values.toSet(),
      );
      await open(
        tester,
        state: ChartLoading(chart: lined, range: lined.range),
        shown: lined,
      );
      final loading = robot.cardRect;
      void hasKey() {
        expect(find.text('Trend, 30 days'), findsOneWidget);
        expect(find.text('Low and high'), findsNothing);
        // The facts alone.
        expect(find.text('Average'), findsOneWidget);
        expect(find.text('Median'), findsOneWidget);
      }

      void hasLabels(ChartReady state) {
        final ChartRangeFacts(:average, :median, :low, :high) =
            state.facts.single;
        final values = state.data.series.single.reading.data.values;
        final from = state.facts.single.firstIndex;
        final to = from + state.facts.single.count;
        final numbers = ChartNumbers('en');
        for (final (name, value) in [
          ('Average', chartRoundedAverage(average!, values, from, to)),
          ('Median', chartRoundedAverage(median!, values, from, to)),
          ('Low', low!),
          ('High', high!),
        ]) {
          final number = numbers.value(value);
          expect(find.text('$name $number'), findsOneWidget);
          expect(find.text(number), findsAtLeastNWidgets(1), reason: name);
        }
      }

      hasKey();
      final monthly = chartDataOf([weightYear()], averageDays: 30);
      final loaded = readyOf(lined, monthly, stamp: 2);
      chartBloc.show(loaded);
      await flush(tester);
      expect(levelsOf(tester).single, hasLength(4));
      hasKey();
      hasLabels(loaded);
      expect(robot.cardRect, loading);
      await robot.readAt(0.4);
      expect(robot.closeReading, findsOneWidget);
      expect(robot.cardRect, loading);
      final month = readyOf(lined, monthly, range: ChartRange.m1, stamp: 3);
      chartBloc.show(month);
      await flush(tester);
      expect(robot.cardRect, loading);
      hasLabels(month);

      chartBloc.show(ChartFailed(chart: lined, range: lined.range, stamp: 4));
      await flush(tester);
      hasKey();
    });

    testWidgets('the sentence says the median and the trend, and neither on a '
        'chart that draws neither', (tester) async {
      final handle = tester.ensureSemantics();
      String sentence() => tester
          .getSemantics(find.bySemanticsIdentifier(SemanticsIds.chartPlot))
          .label;
      final few = chartDataOf([
        chartSeriesOf(
          [chartToday - 10, chartToday - 2, chartToday],
          [94, 93, 92.5],
        ),
      ], averageDays: 14);
      final lined = chart.copyWith(averageDays: 14, stats: {ChartStat.median});
      await open(tester, state: readyOf(lined, few), shown: lined);
      expect(
        sentence(),
        contains(
          'Average 93.2. Median 93. Trend 93.2, over 14 days. Goal 90, ',
        ),
      );
      final weekly = lined.copyWith(bucket: ChartBucket.week);
      chartBloc.show(readyOf(weekly, few, stamp: 2));
      await flush(tester);
      expect(sentence(), isNot(contains('Trend')));
      chartBloc.show(readyOf(chart.copyWith(average: false), few, stamp: 3));
      await flush(tester);
      expect(sentence(), contains('Average 93.2. Goal 90, '));
      handle.dispose();
    });
  });

  testWidgets('a line whose name is only spaces is known by its number, in '
      'the key and in the sentence', (tester) async {
    final handle = tester.ensureSemantics();
    final lined = chart.copyWith(
      lines: const [
        ChartReferenceLine(name: '  ', at: 95),
        ChartReferenceLine(name: ' Start ', at: 93),
      ],
    );
    await open(tester, state: readyOf(lined, year), shown: lined);
    final plot = tester.widget<SeriesPlot>(find.byType(SeriesPlot));
    expect([for (final one in plot.references) one.name], ['', 'Start']);
    expect(find.text('  '), findsNothing);
    expect(
      tester
          .getSemantics(find.bySemanticsIdentifier(SemanticsIds.chartPlot))
          .label,
      endsWith(' Line at 95. Start: line at 93.'),
    );
    handle.dispose();
  });

  testWidgets('each chip sends its range and clears the read day', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    for (final (id, range) in [
      (SemanticsIds.chartRange1M, ChartRange.m1),
      (SemanticsIds.chartRange3M, ChartRange.m3),
      (SemanticsIds.chartRange6M, ChartRange.m6),
      (SemanticsIds.chartRangeAll, ChartRange.all),
      (SemanticsIds.chartRange1Y, ChartRange.y1),
    ]) {
      await robot.readAt(0.5);
      expect(robot.closeReading, findsOneWidget);

      await tester.tap(robot.chip(id));
      await flush(tester);

      expect(robot.closeReading, findsNothing, reason: '$range');
      expect(chartBloc.events.last, ChartRangeChanged(range));
    }
    expect(service.listed.single.range, ChartRange.y1);
  });

  testWidgets('a page that builds its own bloc settles on the view this phone '
      'kept for the chart, after one read (DI)', (tester) async {
    final robot = ChartPageRobot(tester);
    final reader = _CountingReader();
    addTearDown(reader.dispose);
    await open(
      tester,
      reader: reader,
      views: _KeptViews((range: ChartRange.m1, span: null)),
    );
    await tester.pump(const Duration(seconds: 1));

    expect(
      robot.chipWidget(robot.chip(SemanticsIds.chartRange1M)).selected,
      isTrue,
    );
    expect(
      robot.chipWidget(robot.chip(SemanticsIds.chartRange1Y)).selected,
      isFalse,
    );
    expect(reader.reads, 1);
  });

  testWidgets('a view the chart moves itself clears the read day, as a pick '
      'does; a refold of the same view keeps it', (tester) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    await robot.readAt(0.5);

    chartBloc.show(readyOf(chart, year, stamp: 2));
    await flush(tester);
    expect(robot.closeReading, findsOneWidget);

    chartBloc.show(readyOf(chart, year, range: ChartRange.m6, stamp: 3));
    await flush(tester);
    expect(robot.closeReading, findsNothing);
  });

  testWidgets('every range chip is as wide as its target is tall', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));

    for (final id in [
      SemanticsIds.chartRange1M,
      SemanticsIds.chartRange3M,
      SemanticsIds.chartRange6M,
      SemanticsIds.chartRange1Y,
      SemanticsIds.chartRangeAll,
    ]) {
      final size = tester.getSize(robot.chip(id));
      expect(size.width, greaterThanOrEqualTo(48), reason: id);
      expect(size.height, greaterThanOrEqualTo(48), reason: id);
    }
  });

  testWidgets('the card keeps its rect while a day is read', (tester) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final atRest = robot.cardRect;

    await robot.readAt(0.4);

    expect(robot.closeReading, findsOneWidget);
    expect(robot.cardRect, atRest);
  });

  testWidgets('the facts stay four across in en at 1.0 and fold two by two '
      'in de at 1.3', (tester) async {
    await open(tester, state: readyOf(chart, year));
    expect(
      tester.getTopLeft(find.text('High')).dy,
      tester.getTopLeft(find.text('Change')).dy,
    );

    await open(
      tester,
      state: readyOf(chart, year),
      locale: const Locale('de'),
      scale: 1.3,
    );
    final change = tester.getTopLeft(find.text('Änderung'));
    expect(tester.getTopLeft(find.text('Tief')).dy, change.dy);
    expect(tester.getTopLeft(find.text('Hoch')).dy, greaterThan(change.dy));
    expect(tester.getTopLeft(find.text('Hoch')).dx, change.dx);
  });

  group('the Median fact (lines.md §7)', () {
    final median = chart.copyWith(stats: {ChartStat.median});

    /// The facts' band: the card's part under its hairline.
    double bandHeight(WidgetTester tester) {
      final robot = ChartPageRobot(tester);
      final hairline = tester.getRect(
        find.descendant(of: robot.card, matching: find.byType(Divider)).first,
      );
      return robot.cardRect.bottom - hairline.bottom;
    }

    /// The facts' own [word]: the last of its texts, under the key's.
    Finder fact(String word) => find.text(word).last;

    /// The facts' [number], under the readout's and over the Values list's.
    Finder inCard(String number) => find
        .descendant(
          of: find
              .ancestor(
                of: find.byType(SeriesReadout),
                matching: find.byType(Material),
              )
              .first,
          matching: find.text(number),
        )
        .last;

    testWidgets('a fifth cell under the first, rounded as the average is', (
      tester,
    ) async {
      final few = chartDataOf([
        chartSeriesOf(
          [for (var i = 3; i >= 0; i--) chartToday - i],
          [94.2, 93.1, 92.4, 92.5],
        ),
      ]);
      await open(tester, state: readyOf(median, few), shown: median);
      final change = tester.getTopLeft(fact('Change'));
      expect(tester.getTopLeft(fact('High')).dy, change.dy);
      final average = tester.getTopLeft(fact('Average'));
      expect(average.dx, change.dx);
      expect(average.dy, greaterThan(change.dy));
      final word = tester.getRect(fact('Median'));
      expect(word.top, average.dy);
      expect(word.left, tester.getTopLeft(fact('Low')).dx);
      // Of 92.4, 92.5, 93.1 and 94.2: 92.8, where the average is 93.05.
      final number = tester.getRect(find.text('92.8'));
      expect(number.left, word.left);
      expect(number.top, closeTo(word.bottom, 1));
      expect(find.text('93.1'), findsWidgets);
    });

    testWidgets('no number is smaller for the fifth cell, also under a scaler '
        'that is not linear', (tester) async {
      final few = chartDataOf([
        chartSeriesOf([chartToday - 1, chartToday], [94.2, 92.4]),
      ]);
      for (final scaler in const [
        TextScaler.noScaling,
        TextScaler.linear(1.3),
        _BentTextScaler(),
      ]) {
        final sizes = <List<Size>>[];
        for (final (at, shown) in [chart, median].indexed) {
          await open(
            tester,
            state: readyOf(shown, few, stamp: 1 + at),
            shown: shown,
            scaler: scaler,
          );
          sizes.add([
            for (final number in ['−1.8', '92.4', '94.2', '93.3'])
              tester.getRect(inCard(number)).size,
          ]);
        }
        for (final (at, size) in sizes.last.indexed) {
          // The engine rounds a line to whole pixels, the slot does not.
          expect(
            size.height / sizes.first[at].height,
            closeTo(1, 0.02),
            reason: '$scaler, $at',
          );
        }
      }
    });

    testWidgets('five cells stand two to a row where a word alone is wider '
        'than a third, and where the template number alone is', (tester) async {
      double widthOf(WidgetTester tester, String text, TextStyle style) {
        final painter = TextPainter(
          text: TextSpan(text: text, style: style),
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(
            tester.element(ChartPageRobot(tester).card),
          ),
        )..layout();
        final width = painter.width;
        painter.dispose();
        return width;
      }

      TextStyle styleOf(Finder text) =>
          tester.renderObject<RenderParagraph>(text).text.style!;

      const en = ['Change', 'Low', 'High', 'Average', 'Median'];
      const de = ['Änderung', 'Tief', 'Hoch', 'Schnitt', 'Median'];
      for (final (locale, scale, words, wide) in [
        ('en', 1.0, en, ''),
        ('de', 1.75, de, 'word'),
        ('en', 1.9, en, 'number'),
      ]) {
        await open(
          tester,
          state: readyOf(median, year),
          shown: median,
          locale: Locale(locale),
          scale: scale,
        );
        final robot = ChartPageRobot(tester);
        final third =
            (robot.cardRect.width -
                2 * ChartMetrics.cardPaddingHorizontal -
                2 * ChartMetrics.factGap) /
            3;
        final label = styleOf(fact(words.first));
        final number = styleOf(inCard(chartWords(locale).value(92.5)));
        final widestWord = [
          for (final word in words) widthOf(tester, word, label),
        ].reduce(math.max);
        final template = widthOf(
          tester,
          chartWords(locale).value(ChartMetrics.factMedianTemplate),
          number,
        );
        expect(widestWord > third, wide == 'word', reason: '$locale $scale');
        expect(template > third, wide == 'number', reason: '$locale $scale');
        final change = tester.getTopLeft(fact(words[0]));
        expect(tester.getTopLeft(fact(words[1])).dy, change.dy);
        expect(
          tester.getTopLeft(fact(words[2])).dy > change.dy,
          wide.isNotEmpty,
          reason: '$locale $scale',
        );
      }
    });

    testWidgets('a number of seven digits shrinks inside its cell', (
      tester,
    ) async {
      final wide = chartDataOf([
        chartSeriesOf([chartToday - 1, chartToday], [-1234567.89, -7654321.12]),
      ]);
      await open(tester, state: readyOf(median, wide), shown: median);
      expect(tester.takeException(), isNull);
      for (final (word, number) in [
        ('Low', '−7,654,321.12'),
        ('High', '−1,234,567.89'),
      ]) {
        final text = inCard(number);
        final drawn = tester.getRect(text);
        final cell = tester.getRect(
          find.ancestor(of: text, matching: find.byType(FittedBox)).first,
        );
        expect(cell.left, tester.getTopLeft(fact(word)).dx);
        expect(drawn.left, moreOrLessEquals(cell.left, epsilon: 0.01));
        expect(drawn.right, lessThanOrEqualTo(cell.right + 0.01));
        expect(drawn.width, lessThan(tester.getSize(text).width));
      }
    });

    testWidgets('it is "—" wherever the average is, and gone with its line', (
      tester,
    ) async {
      final one = chartDataOf([
        chartSeriesOf([chartToday - 3], [92.5]),
      ]);
      await open(tester, state: readyOf(median, one), shown: median);
      expect(find.text('—'), findsNWidgets(5));

      for (final stats in [
        <ChartStat>{},
        {ChartStat.mean, ChartStat.extremes},
      ]) {
        final without = chart.copyWith(stats: stats);
        chartBloc.show(readyOf(without, one, stamp: 2 + stats.length));
        await flush(tester);
        expect(find.text('Median'), findsNothing);
        expect(find.text('—'), findsNWidgets(4));
      }
    });

    for (final (locale, scale, height) in [
      ('en', 1.0, 108.0),
      ('ro', 1.3, 132.0),
      ('de', 2.0, 276.0),
    ]) {
      testWidgets('$locale at $scale on 360: the band is $height high for any '
          'data', (tester) async {
        ChartReady stateOf(List<double> values, int stamp) => readyOf(
          median,
          chartDataOf([
            chartSeriesOf([
              for (var i = values.length; i > 0; i--) chartToday - i,
            ], values),
          ]),
          stamp: stamp,
        );
        await open(
          tester,
          state: ChartLoading(chart: median, range: median.range),
          shown: median,
          locale: Locale(locale),
          scale: scale,
        );
        expect(bandHeight(tester), closeTo(height, 1), reason: 'loading');
        for (final (at, values) in const [
          [92.5],
          [94.0, 92.5],
          [-1234567.89, 9876543.21, 1234567.89, -7654321.12],
        ].indexed) {
          chartBloc.show(stateOf(values, 2 + at));
          await flush(tester);
          expect(bandHeight(tester), closeTo(height, 1), reason: '$values');
          expect(tester.takeException(), isNull);
        }
      });
    }

    testWidgets('several series: under the average in its column, on the line '
        'of the distance to the goal, on every row', (tester) async {
      final shown = measurementsChart().copyWith(stats: {ChartStat.median});
      final state = readyOf(shown, measurementsYear());
      await open(tester, state: state, shown: shown);
      final words = chartWords();
      final average = tester.getRect(fact('Average'));
      final header = tester.getRect(fact('Median'));
      expect(header.right, closeTo(average.right, 0.01));
      expect(header.top, closeTo(average.bottom, 0.01));

      final goal = tester.getRect(find.textContaining('${nb}to${nb}goal$nb'));
      for (final (at, facts) in state.facts.indexed) {
        final name = tester.getRect(find.text(shown.series[at].name).last);
        final value = words.value(
          chartRoundedAverage(
            facts.median!,
            state.data.series[at].reading.data.values,
            facts.firstIndex,
            facts.firstIndex + facts.count,
          ),
        );
        final number = [
          for (final element in find.text(value).evaluate())
            tester.getRect(find.byWidget(element.widget)),
        ].singleWhere((rect) => (rect.right - average.right).abs() < 0.01);
        expect(number.top, closeTo(name.bottom + RowMetrics.lineGap, 0.01));
        if (at == 0) expect(number.top, goal.top);
        if (at > 0) {
          final before = find.text(shown.series[at - 1].name).last;
          expect(
            name.top - tester.getRect(before).top,
            FormMetrics.labelLineHeight +
                RowMetrics.lineGap +
                FormMetrics.captionLineHeight +
                ChartMetrics.factGap,
            reason: 'the line stands in every row',
          );
        }
      }
    });

    testWidgets('several series: a median wider than every average and both '
        'words sizes their column', (tester) async {
      final shown = weightChart(
        series: const [
          ChartSeries(name: 'Run', key: 'run'),
          ChartSeries(name: 'Bike', key: 'bike', colour: 1),
        ],
      ).copyWith(stats: {ChartStat.median});
      final days = [for (var i = 4; i >= 0; i--) chartToday - i];
      await open(
        tester,
        state: readyOf(
          shown,
          chartDataOf([
            chartSeriesOf(days, [1230, 1234, 1234.25, 1234.25, 1237.5]),
            chartSeriesOf(days, [80, 81, 82, 83, 84]),
          ]),
        ),
        shown: shown,
      );
      double natural(Finder text) => tester
          .renderObject<RenderParagraph>(text)
          .getMaxIntrinsicWidth(double.infinity);
      final median = natural(find.text('1,234.25'));
      for (final other in ['Average', 'Median', '1,234']) {
        expect(natural(fact(other)), lessThan(median), reason: other);
      }
      expect(tester.getSize(fact('Average')).width, median.ceilToDouble());
      // The column before it ends its gap short of the median.
      expect(
        tester.getRect(find.text('1,234.25')).left -
            tester.getRect(fact('High')).right,
        greaterThanOrEqualTo(ChartMetrics.factColumnGap),
      );
    });

    testWidgets('several series that do not fit a table: after the average on '
        'the line, in de at 2.0, with nothing past its box', (tester) async {
      final shown = measurementsChart().copyWith(
        stats: ChartStat.values.toSet(),
      );
      await open(
        tester,
        state: readyOf(shown, measurementsYear()),
        shown: shown,
        locale: const Locale('de'),
        scale: 2.0,
      );
      expect(
        find.textContaining(RegExp('Schnitt$nb[0-9,]+$nb· Median$nb[0-9,]+')),
        findsNWidgets(4),
      );
      expect(tester.takeException(), isNull);
      for (var drag = 0; drag < 4; drag++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });

    testWidgets('the card at 360 in each state of the chart, the plot 200 high '
        'in all of them (polish.md §12)', (tester) async {
      SavedChart of(
        ChartKind kind, {
        ChartBucket bucket = ChartBucket.day,
        ChartRange range = ChartRange.m1,
        num goal = 92,
        num? line,
        bool every = true,
        bool two = false,
      }) =>
          weightChart(
            range: range,
            series: [
              ChartSeries(name: 'Weight', key: 'kg', goal: goal),
              if (two) const ChartSeries(name: 'Waist', key: 'w', colour: 1),
            ],
          ).copyWith(
            kind: kind,
            bucket: bucket,
            average: every,
            stats: every ? ChartStat.values.toSet() : const {},
            lines: [
              if (line != null) ChartReferenceLine(name: 'Start', at: line),
            ],
          );
      const day = ChartBucket.day;
      const week = ChartBucket.week;
      final weight = weightYear();
      final waist = weightYear(from: 88.3, to: 83.6, last: 83.5, seed: 23);
      final steps = chartSeriesOf(
        [for (var d = 30; d >= 0; d--) chartToday - d],
        [for (var d = 30; d >= 0; d--) 3000.0 + 401 * (d * 7 % 27)],
      );
      final balance = chartSeriesOf(
        [for (var d = 30; d >= 0; d--) chartToday - d],
        [for (var d = 30; d >= 0; d--) -90.0 + 10 * (d * 7 % 16)],
      );
      for (final (
            kind,
            bucket,
            range,
            series,
            goal,
            line,
            locale,
            scale,
            height,
          )
          in [
            (
              ChartKind.line,
              day,
              ChartRange.m1,
              [weight],
              92,
              94.5,
              'en',
              1.0,
              455.0,
            ),
            (
              ChartKind.line,
              day,
              ChartRange.m1,
              [weight],
              92,
              94.5,
              'ro',
              1.3,
              531.0,
            ),
            (
              ChartKind.line,
              day,
              ChartRange.m1,
              [weight],
              92,
              94.5,
              'de',
              2.0,
              751.0,
            ),
            (
              ChartKind.bar,
              day,
              ChartRange.m1,
              [steps],
              10000,
              12000,
              'en',
              1.0,
              455.0,
            ),
            (
              ChartKind.bar,
              day,
              ChartRange.m1,
              [steps],
              10000,
              12000,
              'ro',
              1.3,
              554.0,
            ),
            (
              ChartKind.bar,
              day,
              ChartRange.m1,
              [steps],
              10000,
              12000,
              'de',
              2.0,
              751.0,
            ),
            (
              ChartKind.bar,
              week,
              ChartRange.m3,
              [weight],
              92,
              null,
              'en',
              1.0,
              429.0,
            ),
            (
              ChartKind.line,
              day,
              ChartRange.y1,
              [weight],
              90,
              95,
              'en',
              1.0,
              455.0,
            ),
            (
              ChartKind.bar,
              day,
              ChartRange.y1,
              [weight],
              90,
              95,
              'en',
              1.0,
              455.0,
            ),
            (
              ChartKind.line,
              day,
              ChartRange.m1,
              [weight, waist],
              92,
              null,
              'en',
              1.0,
              521.0,
            ),
            (
              ChartKind.bar,
              week,
              ChartRange.m3,
              [weight, waist],
              92,
              90,
              'en',
              1.0,
              521.0,
            ),
            (
              ChartKind.bar,
              day,
              ChartRange.m1,
              [balance],
              20,
              -40,
              'en',
              1.0,
              455.0,
            ),
          ]) {
        final data = chartDataOf(series, bucket: bucket);
        for (final (every, high) in [(true, height), (false, 381.0)]) {
          if (!every && (scale != 1 || series.length > 1)) continue;
          final shown = of(
            kind,
            bucket: bucket,
            range: range,
            goal: goal,
            line: every ? line : null,
            every: every,
            two: series.length > 1,
          );
          await open(
            tester,
            state: readyOf(shown, data),
            shown: shown,
            locale: Locale(locale),
            scale: scale,
          );
          final robot = ChartPageRobot(tester);
          final plot = tester.getSize(robot.plotLayer);
          final reason =
              '${kind.name} by ${bucket.name} over ${range.name}, '
              '${series.length}, $locale $scale, every line $every';
          expect(plot.height, ChartMetrics.plotHeight, reason: reason);
          expect(robot.cardRect.height, closeTo(high, 1), reason: reason);
        }
      }
    });
  });

  testWidgets('one value: every fact reads —', (tester) async {
    final one = chartDataOf([
      chartSeriesOf([chartToday - 3], [92.5]),
    ]);
    await open(tester, state: readyOf(chart, one));

    expect(find.text('—'), findsNWidgets(4));
    expect(find.text('92.5'), findsWidgets);
  });

  testWidgets('All with a first value days old starts two weeks back, so the '
      'value stands inside the plot', (tester) async {
    final one = chartDataOf([
      chartSeriesOf([chartToday - 3], [92.5]),
    ]);
    await open(tester, state: readyOf(chart, one, range: ChartRange.all));

    final plot = tester.widget<SeriesPlot>(find.byType(SeriesPlot));
    expect(plot.startDay, chartToday - ChartLimits.allRangeMinDays);
    expect(plot.endDay, chartToday);
  });

  testWidgets('All with a year of values starts at the first of them', (
    tester,
  ) async {
    await open(tester, state: readyOf(chart, year, range: ChartRange.all));

    final plot = tester.widget<SeriesPlot>(find.byType(SeriesPlot));
    expect(plot.startDay, year.series.single.reading.data.days.first);
  });

  group('the plot\'s messages', () {
    final empty = chartSeriesOf(const [], const []);

    final messages = [
      (
        'no notes',
        weightChart(noteIds: const []),
        ChartData.unread(
          chart: weightChart(noteIds: const []),
          today: chartToday,
        ),
        'No notes yet',
        'Add note',
      ),
      (
        'every note missing',
        chart,
        chartDataOf(
          [empty],
          notesRead: 0,
          notesLeftOut: const [
            (noteId: 'n1', title: '', problem: ChartNoteProblem.notFound),
          ],
        ),
        'Notes missing',
        'Edit chart',
      ),
      (
        'no values yet',
        chart,
        chartDataOf([empty]),
        'No values yet',
        'Edit chart',
      ),
    ];

    for (final (what, shown, data, title, action) in messages) {
      testWidgets('$what: its words and a button that opens the setup', (
        tester,
      ) async {
        final robot = ChartPageRobot(tester);
        await open(tester, state: readyOf(shown, data), shown: shown);

        expect(find.text(title), findsWidgets);
        expect(find.text('—'), findsNWidgets(4));
        final button = robot.byId(SemanticsIds.chartPlotAction);
        expect(
          find.descendant(of: button, matching: find.text(action)),
          findsOneWidget,
        );

        await tester.tap(button);
        await tester.pump();

        expect(flow.edited, hasLength(1));
      });
    }

    /// The message's own texts, each asked whether it was cut.
    void expectNothingCut(WidgetTester tester) {
      final texts = find.descendant(
        of: find.byType(SeriesPlotMessage),
        matching: find.byType(RichText),
      );
      expect(texts, findsAtLeastNWidgets(2));
      for (final paragraph in tester.renderObjectList<RenderParagraph>(texts)) {
        expect(
          paragraph.didExceedMaxLines,
          isFalse,
          reason: paragraph.text.toPlainText(),
        );
      }
      expect(tester.takeException(), isNull);
    }

    for (final locale in const [Locale('de'), Locale('ro')]) {
      for (final (what, shown, data, _, _) in messages) {
        testWidgets('$what in ${locale.languageCode} at 200 %: no word of the '
            'message is cut', (tester) async {
          await open(
            tester,
            state: readyOf(shown, data),
            shown: shown,
            locale: locale,
            scale: 2.0,
          );

          expectNothingCut(tester);
        });
      }

      testWidgets('a failed read in ${locale.languageCode} at 200 %: no word '
          'of the message is cut', (tester) async {
        await open(
          tester,
          state: ChartFailed(chart: chart, range: chart.range, stamp: 1),
          locale: locale,
          scale: 2.0,
        );

        expectNothingCut(tester);
      });
    }

    testWidgets('nothing in the range: the plot says so, with no button', (
      tester,
    ) async {
      final robot = ChartPageRobot(tester);
      final old = chartDataOf([
        chartSeriesOf([chartToday - 400, chartToday - 399], [95, 94]),
      ]);
      await open(tester, state: readyOf(chart, old, range: ChartRange.m1));

      expect(find.text('No values in this range'), findsOneWidget);
      expect(robot.byId(SemanticsIds.chartPlotAction), findsNothing);
    });

    testWidgets('a failed read offers a retry that reads again', (
      tester,
    ) async {
      final robot = ChartPageRobot(tester);
      await open(
        tester,
        state: ChartFailed(chart: chart, range: chart.range, stamp: 1),
      );

      expect(find.text("Couldn't read the notes"), findsOneWidget);
      await tester.tap(robot.byId(SemanticsIds.chartPlotAction));
      await flush(tester);

      expect(chartBloc.events.last, const ChartOpened());
    });
  });

  testWidgets('a notice row per kind of problem, each opening the setup', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    final shown = weightChart(noteIds: const ['n1', 'n2', 'n3', 'n4']);
    final data = chartDataOf(
      [weightYear()],
      problems: const [CheckPatternProblem.tooSlow],
      notesLeftOut: const [
        (noteId: 'n2', title: '', problem: ChartNoteProblem.notFound),
        (noteId: 'n3', title: 'Shared', problem: ChartNoteProblem.fromPartner),
        (noteId: 'n4', title: 'Squats', problem: ChartNoteProblem.notAvailable),
      ],
    );
    await open(tester, state: readyOf(shown, data), shown: shown);

    expect(find.text('2 notes not found'), findsOneWidget);
    expect(find.text('"Squats" is not available yet'), findsOneWidget);
    expect(find.text('The pattern of "Weight" takes too long'), findsOneWidget);
    for (final id in [
      SemanticsIds.chartNoticeNotFound,
      SemanticsIds.chartNoticeNotAvailable,
      SemanticsIds.chartNoticePattern,
    ]) {
      await tester.tap(robot.byId(id));
      await tester.pump();
    }
    expect(flow.edited, hasLength(3));

    // Several unavailable notes are counted; a pattern's other problems
    // take the value sheet's words.
    chartBloc.show(
      readyOf(
        shown,
        chartDataOf(
          [weightYear()],
          problems: const [CheckPatternProblem.invalid],
          notesLeftOut: const [
            (noteId: 'n3', title: 'A', problem: ChartNoteProblem.notAvailable),
            (noteId: 'n4', title: 'B', problem: ChartNoteProblem.notAvailable),
          ],
        ),
        stamp: 2,
      ),
    );
    await tester.pump();
    expect(find.text('2 notes are not available yet'), findsOneWidget);
    expect(find.text('This pattern cannot be read'), findsOneWidget);
  });

  testWidgets('Values: newest first, by month with counts, built lazily', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final days = year.series.single.reading.data.days;
    final december = days.where((day) {
      final date = chartDateOfDay(day);
      return date.year == 2026 && date.month == DateTime.december;
    }).length;

    expect(find.text('DECEMBER 2026'), findsOneWidget);
    expect(find.text('$december VALUES'), findsOneWidget);
    final newest = robot.valueRow(days.last);
    final before = robot.valueRow(days[days.length - 2]);
    expect(newest, findsOneWidget);
    expect(
      tester.getTopLeft(before).dy,
      greaterThan(tester.getTopLeft(newest).dy),
    );
    expect(
      find.byType(FormPickerRow, skipOffstage: false).evaluate().length,
      lessThan(30),
    );
    expect(days.length, greaterThan(300));
  });

  testWidgets('a weekly chart draws and lists the whole weeks its window '
      'touches (§14 CZ)', (tester) async {
    final robot = ChartPageRobot(tester);
    final weekly = chart.copyWith(
      range: ChartRange.m1,
      bucket: ChartBucket.week,
    );
    // Weeks from Sunday: a month back is Friday, Nov 13, in the week of
    // the 8th; today, a Sunday, opens the week that ends on the 19th.
    final data = chartDataOf(
      [
        chartSeriesOf(
          [
            chartDayOfDate(DateTime.utc(2026, 11, 5)),
            chartDayOfDate(DateTime.utc(2026, 11, 9)),
            chartToday,
          ],
          [93, 92, 91],
        ),
      ],
      bucket: ChartBucket.week,
      weekStart: DateTime.sunday,
    );
    await open(tester, state: readyOf(weekly, data));

    final weekOfThe8th = chartDayOfDate(DateTime.utc(2026, 11, 8));
    final plot = tester.widget<SeriesPlot>(find.byType(SeriesPlot));
    expect(plot.startDay, weekOfThe8th);
    expect(plot.endDay, chartDayOfDate(DateTime.utc(2026, 12, 19)));
    expect(robot.valueRow(weekOfThe8th), findsOneWidget);
    expect(robot.valueRow(chartToday), findsOneWidget);
    expect(
      robot.valueRow(chartDayOfDate(DateTime.utc(2026, 11, 1))),
      findsNothing,
      reason: 'the week of Nov 1 lies wholly before the window',
    );
  });

  testWidgets('a weekly chart with the trend stored on names no trend '
      'while reading, as its plot draws none (§14 DB)', (tester) async {
    final robot = ChartPageRobot(tester);
    final weekly = chart.copyWith(
      range: ChartRange.m3,
      bucket: ChartBucket.week,
    );
    expect(weekly.average, isTrue);
    final weeks = [
      for (var d = chartToday - 12 * 7; d <= chartToday; d += 7) d,
    ];
    final data = chartDataOf(
      [
        chartSeriesOf(weeks, [for (var i = 0; i < weeks.length; i++) 93.0 - i]),
      ],
      bucket: ChartBucket.week,
      weekStart: DateTime.sunday,
    );
    await open(tester, state: readyOf(weekly, data));

    expect(tester.widget<SeriesPlot>(find.byType(SeriesPlot)).average, isFalse);
    expect(
      tester.widget<SeriesReadout>(find.byType(SeriesReadout)).average,
      isFalse,
    );
    await robot.readAt(0.5);
    expect(robot.closeReading, findsOneWidget);
    expect(find.textContaining(RegExp('[Tt]rend')), findsNothing);
  });

  group('a bucket\'s name (bars.md §5, §9)', () {
    // Two readings a month from November 2025, the later one the larger:
    // folded by Last, a month's value is its second reading, 90 + k.
    final monthDays = <int>[];
    final monthValues = <double>[];
    for (var k = 0; k < 14; k++) {
      final month = DateTime.utc(2025, 11 + k);
      monthDays
        ..add(chartDayOfDate(DateTime.utc(month.year, month.month, 5)))
        ..add(chartDayOfDate(DateTime.utc(month.year, month.month, 12)));
      monthValues.addAll([80.0 + k, 90.0 + k]);
    }
    final monthly = chart.copyWith(
      kind: ChartKind.bar,
      bucket: ChartBucket.month,
    );
    ChartData monthlyData() => chartDataOf([
      chartSeriesOf(monthDays, monthValues),
    ], bucket: ChartBucket.month);

    // A reading every Sunday from December 7, 2025: weeks from Sunday, so
    // the week of December 28 crosses into 2026 and today's is the last.
    final weekDays = [
      for (
        var day = chartDayOfDate(DateTime.utc(2025, 12, 7));
        day <= chartToday;
        day += DateTime.daysPerWeek
      )
        day,
    ];
    final weekValues = [for (var i = 0; i < weekDays.length; i++) 90.0 + i % 7];
    final weekly = chart.copyWith(
      kind: ChartKind.bar,
      bucket: ChartBucket.week,
    );
    ChartData weeklyData() => chartDataOf(
      [
        chartSeriesOf(weekDays, [
          for (var i = 0; i < weekDays.length; i++) 90.0 + i % 7,
        ]),
      ],
      bucket: ChartBucket.week,
      weekStart: DateTime.sunday,
    );
    final newYearWeek = chartDayOfDate(DateTime.utc(2025, 12, 28));

    /// A [Text] whose words read [plain] with its no-break spaces as spaces.
    Finder plainText(String plain) => find.byWidgetPredicate(
      (widget) => widget is Text && widget.data?.replaceAll(nb, ' ') == plain,
    );

    Finder section(String text) => find.descendant(
      of: find.byType(FormSectionLabel),
      matching: find.text(text),
    );

    Future<void> read(WidgetTester tester, int day) async {
      tester.widget<SeriesPlot>(find.byType(SeriesPlot)).cursor.value = day;
      await tester.pump();
    }

    Finder scrollable() => find.descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    );

    testWidgets('a month: "Latest · December 2026" at rest, the month read '
        'by name, and the card keeps its rect', (tester) async {
      final robot = ChartPageRobot(tester);
      await open(tester, state: readyOf(monthly, monthlyData()));
      expect(find.text('Latest · December 2026'), findsOneWidget);
      final atRest = robot.cardRect;

      await read(tester, chartDayOfDate(DateTime.utc(2026, 6)));
      expect(robot.closeReading, findsOneWidget);
      expect(find.text('June 2026'), findsOneWidget);
      expect(find.textContaining(RegExp('[Tt]rend')), findsNothing);
      expect(robot.cardRect, atRest);

      await robot.readAt(0.02);
      expect(find.text('December 2025'), findsOneWidget);
      expect(robot.cardRect, atRest);
    });

    testWidgets('a week: its days at rest, both years across New Year, and '
        'the card keeps its rect', (tester) async {
      final robot = ChartPageRobot(tester);
      await open(tester, state: readyOf(weekly, weeklyData()));
      expect(plainText('Latest · Dec 13 – 19'), findsOneWidget);
      final atRest = robot.cardRect;

      // The caption's template is that week's name (L74).
      expect(plainText('Dec 28, 2025 – Jan 3, 2026'), findsOneWidget);
      await read(tester, newYearWeek);
      expect(
        plainText('Dec 28, 2025 – Jan 3, 2026'),
        findsNWidgets(2),
        reason: 'the reading over its template',
      );
      expect(robot.cardRect, atRest);
      await read(tester, chartDayOfDate(DateTime.utc(2026, 11, 29)));
      expect(
        find.descendant(
          of: find.byType(SeriesReadout),
          matching: plainText('Nov 29 – Dec 5'),
        ),
        findsOneWidget,
      );
      expect(robot.cardRect, atRest);
    });

    for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
      for (final scale in const [1.0, 1.3, 2.0]) {
        testWidgets('${locale.languageCode} at $scale: the card\'s rect is '
            'the same at rest and reading any month, and the New-Year week '
            '(L74)', (tester) async {
          final robot = ChartPageRobot(tester);
          await open(
            tester,
            state: readyOf(monthly, monthlyData()),
            locale: locale,
            scale: scale,
          );
          final atRest = robot.cardRect;
          final months = monthlyData().series.single.reading.data.days;
          for (final day in months.skip(1)) {
            await read(tester, day);
            expect(robot.cardRect, atRest, reason: '${chartDateOfDay(day)}');
          }

          chartBloc.show(readyOf(weekly, weeklyData()));
          await flush(tester);
          final weekRest = robot.cardRect;
          for (final day in [newYearWeek, chartToday, weekDays[20]]) {
            await read(tester, day);
            expect(robot.cardRect, weekRest, reason: '${chartDateOfDay(day)}');
          }
          expect(tester.takeException(), isNull);
        });
      }
    }

    testWidgets('Values by year with counts; a month\'s row is its name, '
        'spoken with its year and value', (tester) async {
      final semantics = tester.ensureSemantics();
      final robot = ChartPageRobot(tester);
      await open(tester, state: readyOf(monthly, monthlyData()));
      expect(section('2026'), findsOneWidget);
      expect(find.text('12 VALUES'), findsOneWidget);
      final december = chartDayOfDate(DateTime.utc(2026, 12));
      expect(
        find.descendant(
          of: robot.valueRow(december),
          matching: find.text('December'),
        ),
        findsOneWidget,
      );
      final row = tester
          .getSemantics(robot.valueRow(december))
          .getSemanticsData();
      expect(row.label, 'December 2026, 103');
      expect(row.hint, 'Opens the note');

      final lastYear = chartDayOfDate(DateTime.utc(2025, 12));
      await tester.scrollUntilVisible(
        robot.valueRow(lastYear),
        200,
        scrollable: scrollable(),
      );
      expect(section('2025'), findsOneWidget);
      expect(find.text('1 VALUE'), findsOneWidget);
      expect(
        robot.valueRow(chartDayOfDate(DateTime.utc(2025, 11))),
        findsNothing,
        reason: 'November 2025 lies wholly before the window',
      );
      final heading = tester.getSemantics(section('2025')).getSemanticsData();
      expect(heading.headingLevel, 2);
      semantics.dispose();
    });

    testWidgets('a week\'s row drops its year under its year\'s section and '
        'speaks its days', (tester) async {
      final semantics = tester.ensureSemantics();
      final robot = ChartPageRobot(tester);
      await open(tester, state: readyOf(weekly, weeklyData()));
      final in2026 = weekDays.where((day) {
        return chartDateOfDay(day).year == 2026;
      }).length;
      expect(find.text('$in2026 VALUES'), findsOneWidget);
      expect(
        find.descendant(
          of: robot.valueRow(chartToday),
          matching: plainText('Dec 13 – 19'),
        ),
        findsOneWidget,
      );
      expect(
        tester
            .getSemantics(robot.valueRow(chartToday))
            .getSemanticsData()
            .label,
        'from December 13 to December 19, ${90 + (weekDays.length - 1) % 7}',
      );

      await tester.scrollUntilVisible(
        robot.valueRow(newYearWeek),
        200,
        scrollable: scrollable(),
      );
      expect(
        find.descendant(
          of: robot.valueRow(newYearWeek),
          matching: plainText('Dec 28 – Jan 3'),
        ),
        findsOneWidget,
      );
      expect(find.text('4 VALUES'), findsOneWidget, reason: '2025\'s weeks');
      semantics.dispose();
    });

    testWidgets('a month\'s row opens the note its value is credited to: '
        'by Last, the month\'s last reading (BB)', (tester) async {
      final robot = ChartPageRobot(tester);
      await open(tester, state: readyOf(monthly, monthlyData()));
      final reading = monthlyData().series.single.reading;
      final last = reading.data.days.length - 1;

      await tester.tap(robot.valueRow(reading.data.days[last]));
      await tester.pump();
      expect(opened.single, reading.sources[last]);
      expect(opened.single.line, monthDays.length - 1, reason: 'the 12th');
    });

    testWidgets('the sentence names the bucket after a comma (§14 DH)', (
      tester,
    ) async {
      String sentenceOf() =>
          tester.widget<SeriesPlot>(find.byType(SeriesPlot)).semanticsLabel;
      await open(tester, state: readyOf(monthly, monthlyData()));
      expect(
        sentenceOf(),
        startsWith(
          'Weight, 1 year. Latest 103, December '
          '2026. ',
        ),
      );

      chartBloc.show(readyOf(weekly, weeklyData()));
      await flush(tester);
      expect(
        sentenceOf(),
        startsWith(
          'Weight, 1 year. Latest ${90 + (weekDays.length - 1) % 7}, from '
          'December 13 to December 19. ',
        ),
      );
    });

    testWidgets('a day read on the daily chart is let go when the bucket '
        'changes, before a frame names it', (tester) async {
      final robot = ChartPageRobot(tester);
      await open(
        tester,
        state: readyOf(
          chart,
          chartDataOf([chartSeriesOf(weekDays, weekValues)]),
        ),
      );
      await read(tester, chartDayOfDate(DateTime.utc(2026, 12, 2)));
      expect(robot.closeReading, findsOneWidget);

      chartBloc.show(readyOf(weekly, weeklyData()));
      await flush(tester);
      expect(robot.closeReading, findsNothing);
      expect(plainText('Latest · Dec 13 – 19'), findsOneWidget);
      expect(
        tester.widget<SeriesPlot>(find.byType(SeriesPlot)).cursor.value,
        isNull,
      );
    });

    for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
      testWidgets('${locale.languageCode} at 2.0 on 360: two series by week '
          'read the New-Year week whole and clear of the close button, and '
          'the card keeps its rect (bars.md §5)', (tester) async {
        final two = weightChart(
          series: const [
            ChartSeries(name: 'Weight', key: 'kg'),
            ChartSeries(name: 'Chest', key: 'chest', colour: 1),
          ],
        ).copyWith(kind: ChartKind.bar, bucket: ChartBucket.week);
        final data = chartDataOf(
          [
            chartSeriesOf(weekDays, weekValues),
            chartSeriesOf(weekDays, [for (final v in weekValues) v + 10]),
          ],
          bucket: ChartBucket.week,
          weekStart: DateTime.sunday,
        );
        final robot = ChartPageRobot(tester);
        await open(
          tester,
          state: readyOf(two, data),
          shown: two,
          locale: locale,
          scale: 2.0,
        );
        final atRest = robot.cardRect;

        await read(tester, newYearWeek);
        final name = chartBucketName(
          lookupAppLocalizations(locale),
          newYearWeek,
          ChartBucket.week,
          today: chartToday,
          weekStart: DateTime.sunday,
        );
        final caption = find.descendant(
          of: find.byType(SeriesReadout),
          matching: find.text(name),
        );
        expect(caption, findsOneWidget);
        expect(textCuts(tester, caption), isEmpty);
        expect(
          tester.getRect(caption).overlaps(tester.getRect(robot.closeReading)),
          isFalse,
        );
        expect(robot.cardRect, atRest);
        expect(tester.takeException(), isNull);
      });
    }

    for (final locale in const [Locale('de'), Locale('ro')]) {
      testWidgets('${locale.languageCode} at 2.0: every Values row over '
          'weeks has one form — one height, its value at one x', (
        tester,
      ) async {
        final robot = ChartPageRobot(tester);
        await open(
          tester,
          state: readyOf(weekly, weeklyData()),
          locale: locale,
          scale: 2.0,
        );
        final heights = <double>{};
        final lefts = <double>{};
        // Moved by its position: at 2.0 a drag would land on the plot.
        final position = tester.state<ScrollableState>(scrollable()).position;
        // The newest twelve weeks: two of them cross into a month.
        for (final day in weekDays.reversed.take(12)) {
          final row = robot.valueRow(day);
          while (row.evaluate().isEmpty) {
            position.jumpTo(position.pixels + 200);
            await tester.pump();
          }
          await tester.ensureVisible(row);
          await tester.pump();
          final value = weeklyData().series.single.reading.data;
          final at = value.days.indexOf(day);
          heights.add(tester.getSize(row).height);
          lefts.add(
            tester
                .getTopLeft(
                  find.descendant(
                    of: row,
                    matching: find.text(
                      ChartNumbers(locale.languageCode).value(value.values[at]),
                    ),
                  ),
                )
                .dx,
          );
        }
        expect(heights, hasLength(1), reason: '$heights');
        expect(lefts, hasLength(1), reason: '$lefts');
      });
    }
  });

  group('values after today (record §13)', () {
    final measured = chartSeriesOf(
      [chartToday - 9, chartToday - 2, chartToday],
      [92, 91, 90],
    );
    final withLater = chartSeriesOf(
      [chartToday - 9, chartToday - 2, chartToday, chartToday + 5],
      [92, 91, 90, 88],
    );

    testWidgets('Values lists a later day where the window holds it, and All '
        'ends on it', (tester) async {
      final robot = ChartPageRobot(tester);
      final data = chartDataOf([withLater]);
      await open(tester, state: readyOf(chart, data, range: ChartRange.all));

      expect(robot.valueRow(chartToday + 5), findsOneWidget);
      expect(robot.valueRow(chartToday), findsOneWidget);
      expect(
        tester.widget<SeriesPlot>(find.byType(SeriesPlot)).endDay,
        chartToday + 5,
      );

      chartBloc.show(readyOf(chart, data, range: ChartRange.m1));
      await flush(tester);
      expect(robot.valueRow(chartToday + 5), findsNothing);
      expect(robot.valueRow(chartToday), findsOneWidget);
      expect(
        tester.widget<SeriesPlot>(find.byType(SeriesPlot)).endDay,
        chartToday,
      );
    });

    testWidgets('only later values: All draws them, a preset says none in '
        'range, and ► goes toward them', (tester) async {
      final robot = ChartPageRobot(tester);
      final data = chartDataOf([
        chartSeriesOf([chartToday + 3, chartToday + 6], [90, 91]),
      ]);
      await open(tester, state: readyOf(chart, data, range: ChartRange.all));

      expect(find.byType(SeriesPlotMessage), findsNothing);
      expect(find.text('No values in this range'), findsNothing);
      expect(find.text('No values yet'), findsNothing);

      chartBloc.show(readyOf(chart, data, range: ChartRange.m1));
      await flush(tester);
      expect(find.text('No values in this range'), findsOneWidget);
      expect(robot.byId(SemanticsIds.chartPlotAction), findsNothing);
      expect(robot.enabled(robot.next), isTrue);
    });

    testWidgets('the sentence adds "1 after today." where the window draws '
        'one, and is unchanged where it draws none', (tester) async {
      String sentenceOf() =>
          tester.widget<SeriesPlot>(find.byType(SeriesPlot)).semanticsLabel;

      await open(
        tester,
        state: readyOf(chart, chartDataOf([measured]), range: ChartRange.all),
      );
      final all = sentenceOf();
      chartBloc.show(
        readyOf(chart, chartDataOf([measured]), range: ChartRange.m1),
      );
      await flush(tester);
      final month = sentenceOf();
      expect(all, isNot(contains('after today')));

      chartBloc.show(
        readyOf(chart, chartDataOf([withLater]), range: ChartRange.all),
      );
      await flush(tester);
      expect(sentenceOf(), '$all 1 after today.');
      chartBloc.show(
        readyOf(chart, chartDataOf([withLater]), range: ChartRange.m1),
      );
      await flush(tester);
      expect(sentenceOf(), month);
    });

    testWidgets('Like the rest: the later value is an ordinary one — no '
        '"after today" in the sentence, and the readout at rest names it '
        'under All (§13.6 CP)', (tester) async {
      final alike = chart.copyWith(later: ChartLater.alike);
      final data = chartDataOf([withLater], later: ChartLater.alike);
      await open(tester, state: readyOf(alike, data, range: ChartRange.all));

      final plot = tester.widget<SeriesPlot>(find.byType(SeriesPlot));
      expect(plot.semanticsLabel, isNot(contains('after today')));
      expect(plot.endDay, chartToday + 5);
      expect(plot.series.single.data.laterFrom, 4);
      expect(ChartPageRobot(tester).valueRow(chartToday + 5), findsOneWidget);
      final later = DateFormat.yMMMd(
        'en',
      ).format(chartDateOfDay(chartToday + 5));
      expect(
        find.descendant(
          of: find.byType(SeriesReadout),
          matching: find.textContaining(
            RegExp('^Latest.*${RegExp.escape(later)}'),
          ),
        ),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.byType(SeriesReadout),
          matching: find.text('88'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('Not drawn: the later value is neither drawn nor listed, and '
        'All ends today (§13.6 CQ)', (tester) async {
      final hidden = chart.copyWith(later: ChartLater.hidden);
      final data = chartDataOf([withLater], later: ChartLater.hidden);
      await open(tester, state: readyOf(hidden, data, range: ChartRange.all));

      final plot = tester.widget<SeriesPlot>(find.byType(SeriesPlot));
      expect(plot.endDay, chartToday);
      expect(plot.series.single.data.days, isNot(contains(chartToday + 5)));
      expect(plot.semanticsLabel, isNot(contains('after today')));
      final robot = ChartPageRobot(tester);
      expect(robot.valueRow(chartToday + 5), findsNothing);
      expect(robot.valueRow(chartToday), findsOneWidget);
    });

    testWidgets('► steps towards a later value under Dashed and has nothing '
        'to step to under Not drawn (§13.6 CQ)', (tester) async {
      final robot = ChartPageRobot(tester);
      await open(
        tester,
        state: readyOf(chart, chartDataOf([withLater]), range: ChartRange.m1),
      );
      expect(robot.enabled(robot.next), isTrue);

      final hidden = chart.copyWith(later: ChartLater.hidden);
      chartBloc.show(
        readyOf(
          hidden,
          chartDataOf([withLater], later: ChartLater.hidden),
          range: ChartRange.m1,
        ),
      );
      await flush(tester);
      expect(robot.enabled(robot.next), isFalse);
    });

    testWidgets('Not drawn on a chart whose every value is after today says '
        'so, where "lines with a date and a value show here" would be '
        'untrue (§13.6 CQ)', (tester) async {
      final hidden = chart.copyWith(later: ChartLater.hidden);
      final onlyLater = chartSeriesOf(
        [chartToday + 5, chartToday + 12],
        [88, 87],
      );
      final data = chartDataOf([onlyLater], later: ChartLater.hidden);
      expect(data.series.single.reading.data.days, isEmpty);
      expect(data.series.single.reading.afterToday, 2);
      await open(tester, state: readyOf(hidden, data, range: ChartRange.all));

      expect(find.text('No values yet'), findsOneWidget);
      expect(
        find.text('Every value found is dated after today.'),
        findsOneWidget,
      );
      expect(
        find.text('Lines with a date and a value show here.'),
        findsNothing,
      );
    });

    testWidgets('Dashed by month says so too when its only value lies later '
        'in today\'s month (§14 DA)', (tester) async {
      final monthly = chart.copyWith(bucket: ChartBucket.month);
      final lastOfMonth = chartBucketEnd(
        chartToday,
        ChartBucket.month,
        weekStart: DateTime.monday,
      );
      expect(lastOfMonth, greaterThan(chartToday));
      final data = chartDataOf([
        chartSeriesOf([lastOfMonth], [88]),
      ], bucket: ChartBucket.month);
      expect(data.series.single.reading.data.days, isEmpty);
      expect(data.series.single.reading.afterToday, 1);
      await open(tester, state: readyOf(monthly, data, range: ChartRange.all));

      expect(find.text('No values yet'), findsOneWidget);
      expect(
        find.text('Every value found is dated after today.'),
        findsOneWidget,
      );
    });
  });

  testWidgets('a month\'s label is a level-2 heading of its own that speaks '
      'as written', (tester) async {
    final semantics = tester.ensureSemantics();
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final december = year.series.single.reading.data.days.where((day) {
      final date = chartDateOfDay(day);
      return date.year == 2026 && date.month == DateTime.december;
    }).length;

    final label = tester
        .getSemantics(find.text('DECEMBER 2026'))
        .getSemanticsData();
    expect(label.label, 'December 2026, $december values');
    expect(label.flagsCollection.isHeader, isTrue);
    expect(label.headingLevel, 2);
    final values = tester
        .getSemantics(robot.byId(SemanticsIds.chartValues))
        .getSemanticsData();
    expect(values.flagsCollection.isHeader, isFalse);
    semantics.dispose();
  });

  for (final inset in [0.0, 48.0]) {
    testWidgets('the list ends 24 dp past the last row, over a system inset '
        'of $inset', (tester) async {
      tester.view.viewPadding = FakeViewPadding(bottom: inset);
      tester.view.padding = FakeViewPadding(bottom: inset);
      final state = readyOf(chart, year);
      await open(tester, state: state);
      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      // A lazy list estimates its extent until its end has been built.
      for (var jump = 0; jump < 10; jump++) {
        position.jumpTo(position.maxScrollExtent);
        await tester.pump();
      }

      final oldest =
          year.series.single.reading.data.days[state.facts.single.firstIndex];
      final row = ChartPageRobot(tester).valueRow(oldest);
      expect(
        tester.getRect(find.byType(CustomScrollView)).bottom -
            tester.getBottomLeft(row).dy,
        FormMetrics.bodyBottom + inset,
      );
    });
  }

  testWidgets('a row opens the note its value came from, handing over its '
      'line; a note gone says so', (tester) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final reading = year.series.single.reading;
    final last = reading.data.days.length - 1;

    await tester.tap(robot.valueRow(reading.data.days[last]));
    await tester.pump();
    expect(opened.single, reading.sources[last]);
    expect(opened.single.noteId, 'n1');

    noteFound = false;
    await tester.tap(robot.valueRow(reading.data.days[last]));
    await tester.pump();
    await tester.pump();
    expect(find.text('Note not found'), findsOneWidget);
  });

  testWidgets('a lookup that throws says the note was not found', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final reading = year.series.single.reading;
    noteFailure = StateError('database closed');

    await tester.tap(robot.valueRow(reading.data.days.last));
    await tester.pump();
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Note not found'), findsOneWidget);
  });

  testWidgets('several series: the readout\'s cells, the facts\' table and '
      'the Values caption', (tester) async {
    final robot = ChartPageRobot(tester);
    final shown = weightChart(
      name: 'Measurements',
      series: const [
        ChartSeries(name: 'Chest', key: 'chest'),
        ChartSeries(name: 'Waist', key: 'waist', colour: 1, goal: 80),
      ],
    );
    final data = chartDataOf([
      chartSeriesOf([chartToday - 2, chartToday], [108, 107.5]),
      chartSeriesOf([chartToday - 1, chartToday], [92, 91]),
    ]);
    await open(
      tester,
      state: readyOf(shown, data),
      shown: shown,
      size: const Size(360, 900),
    );

    expect(
      find.descendant(
        of: find.byType(SeriesReadout),
        matching: find.text('Chest'),
      ),
      findsOneWidget,
    );
    expect(find.text('Change'), findsOneWidget);
    expect(find.textContaining('Change$nb'), findsNothing);
    // The goal's number stands in the words (L114), the phrase unbroken.
    expect(find.text('−11${nb}to${nb}goal${nb}80'), findsOneWidget);
    expect(find.text('Chest${nb}108'), findsOneWidget);
    expect(find.text('Chest${nb}107.5$nb· Waist${nb}91'), findsOneWidget);

    await tester.tap(robot.valueRow(chartToday - 1));
    await tester.pump();
    expect(opened.single.noteId, 'n2');
  });

  testWidgets('a read redefined under the page draws what was read until the '
      'new one lands, never old numbers under a new name', (tester) async {
    final both = weightChart(
      name: 'Body',
      series: const [
        ChartSeries(name: 'Weight', key: 'kg'),
        ChartSeries(name: 'Chest', key: 'chest', colour: 1, goal: 100),
      ],
    );
    final onlyChest = weightChart(
      name: 'Chest only',
      series: const [ChartSeries(name: 'Chest', key: 'chest', goal: 100)],
    );
    final ready = readyOf(
      both,
      chartDataOf([
        chartSeriesOf([chartToday], [92.5]),
        chartSeriesOf([chartToday], [108]),
      ]),
    );
    await open(tester, state: ready, shown: both);

    chartBloc.show(
      ChartLoading(chart: onlyChest, range: onlyChest.range, previous: ready),
    );
    await flush(tester);

    final plotted = tester.widget<SeriesPlot>(find.byType(SeriesPlot)).series;
    expect([for (final one in plotted) one.name], ['Weight', 'Chest']);
    for (final one in plotted) {
      expect(
        one.data.values,
        one.name == 'Chest' ? [108] : [92.5],
        reason: one.name,
      );
    }
    expect(find.text('Chest only'), findsOneWidget, reason: 'the title moves');
  });

  testWidgets('a read redefined under the page keeps its flat lines and their '
      'names while the refold holds it', (tester) async {
    final lined = chart.copyWith(stats: ChartStat.values.toSet());
    final ready = readyOf(lined, year);
    await open(tester, state: ready, shown: lined);
    SeriesPlot plot() => tester.widget<SeriesPlot>(find.byType(SeriesPlot));
    final levels = plot().series.single.levels;
    final named = plot().flatLines;
    expect(levels, hasLength(4));
    expect(named, hasLength(3));

    for (final (at, stats) in [
      <ChartStat>{},
      {ChartStat.median},
    ].indexed) {
      final redefined = chart.copyWith(name: 'Other $at', stats: stats);
      chartBloc.show(
        ChartLoading(chart: redefined, range: redefined.range, previous: ready),
      );
      await flush(tester);
      expect(find.text('Other $at'), findsOneWidget);
      expect(
        [for (final one in plot().series.single.levels) (one.kind, one.value)],
        [for (final one in levels) (one.kind, one.value)],
      );
      expect(plot().flatLines, named);
    }
  });

  group('Values merged from the series\' windows (§16 DU)', () {
    final twoSeries = weightChart(
      series: const [
        ChartSeries(name: 'Chest', key: 'chest'),
        ChartSeries(name: 'Waist', key: 'waist', colour: 1),
      ],
    );
    int dayOf(int year, int month, int day) =>
        chartDayOfDate(DateTime.utc(year, month, day));

    Finder section(String text) => find.descendant(
      of: find.byType(FormSectionLabel),
      matching: find.text(text),
    );

    /// Every Values row and section label is on screen, newest first, in
    /// [expected]'s order — a label as its text, a row as its day — and no
    /// other row is.
    void expectValues(WidgetTester tester, List<Object> expected) {
      final robot = ChartPageRobot(tester);
      final tops = [
        for (final one in expected)
          tester
              .getTopLeft(
                one is int ? robot.valueRow(one) : section(one as String),
              )
              .dy,
      ];
      for (var at = 1; at < tops.length; at++) {
        expect(tops[at], greaterThan(tops[at - 1]), reason: '${expected[at]}');
      }
      expect(
        find.bySemanticsIdentifier(RegExp(r'^chart-value-')),
        findsNWidgets(expected.whereType<int>().length),
      );
    }

    testWidgets('by day: days that interleave and miss each other across a '
        'month and a year, each day once', (tester) async {
      final data = chartDataOf([
        chartSeriesOf(
          [
            dayOf(2025, 11, 28),
            dayOf(2025, 12, 30),
            dayOf(2026, 1, 2),
            dayOf(2026, 1, 5),
          ],
          [101, 102, 103, 104],
        ),
        chartSeriesOf(
          [
            dayOf(2025, 10, 30),
            dayOf(2025, 11, 30),
            dayOf(2025, 12, 30),
            dayOf(2025, 12, 31),
            dayOf(2026, 1, 5),
            dayOf(2026, 1, 7),
            dayOf(2026, 2, 3),
          ],
          [80, 81, 82, 83, 84, 85, 86],
        ),
      ]);
      await open(
        tester,
        state: readyOf(
          twoSeries,
          data,
          span: spanOf(DateTime(2025, 11), DateTime(2026, 1, 31)),
        ),
        shown: twoSeries,
        size: const Size(360, 2400),
      );

      expectValues(tester, [
        'JANUARY 2026',
        dayOf(2026, 1, 7),
        dayOf(2026, 1, 5),
        dayOf(2026, 1, 2),
        'DECEMBER 2025',
        dayOf(2025, 12, 31),
        dayOf(2025, 12, 30),
        'NOVEMBER 2025',
        dayOf(2025, 11, 30),
        dayOf(2025, 11, 28),
      ]);
      expect(find.text('3 VALUES'), findsOneWidget);
      expect(find.text('2 VALUES'), findsNWidgets(2));
    });

    testWidgets('by month: the months of both series, each once, under their '
        'years', (tester) async {
      final monthly = twoSeries.copyWith(
        kind: ChartKind.bar,
        bucket: ChartBucket.month,
      );
      final data = chartDataOf([
        chartSeriesOf(
          [dayOf(2025, 11, 5), dayOf(2026, 1, 10), dayOf(2026, 3, 3)],
          [101, 102, 103],
        ),
        chartSeriesOf(
          [dayOf(2025, 12, 20), dayOf(2026, 1, 25), dayOf(2026, 2, 2)],
          [80, 81, 82],
        ),
      ], bucket: ChartBucket.month);
      await open(
        tester,
        state: readyOf(
          monthly,
          data,
          span: spanOf(DateTime(2025, 11), DateTime(2026, 3, 31)),
        ),
        shown: monthly,
        size: const Size(360, 2400),
      );

      expectValues(tester, [
        '2026',
        dayOf(2026, 3, 1),
        dayOf(2026, 2, 1),
        dayOf(2026, 1, 1),
        '2025',
        dayOf(2025, 12, 1),
        dayOf(2025, 11, 1),
      ]);
      expect(find.text('3 VALUES'), findsOneWidget);
      expect(find.text('2 VALUES'), findsOneWidget);
    });

    testWidgets('by week: weeks across New Year under the year of their '
        'first day, each card opened and closed once', (tester) async {
      final weekly = weightChart().copyWith(
        kind: ChartKind.bar,
        bucket: ChartBucket.week,
      );
      // Monday the 29th of December holds New Year's Day: a week of 2025.
      final data = chartDataOf([
        chartSeriesOf(
          [
            dayOf(2025, 12, 17),
            dayOf(2025, 12, 23),
            dayOf(2026, 1, 1),
            dayOf(2026, 1, 7),
            dayOf(2026, 1, 14),
          ],
          [91, 92, 93, 94, 95],
        ),
      ], bucket: ChartBucket.week);
      await open(
        tester,
        state: readyOf(
          weekly,
          data,
          span: spanOf(DateTime(2025, 12), DateTime(2026, 1, 31)),
        ),
        shown: weekly,
        size: const Size(360, 2400),
      );

      final weeks = [
        dayOf(2026, 1, 12),
        dayOf(2026, 1, 5),
        dayOf(2025, 12, 29),
        dayOf(2025, 12, 22),
        dayOf(2025, 12, 15),
      ];
      expectValues(tester, [
        '2026',
        ...weeks.take(2),
        '2025',
        ...weeks.skip(2),
      ]);
      expect(find.text('2 VALUES'), findsOneWidget);
      expect(find.text('3 VALUES'), findsOneWidget);
      final robot = ChartPageRobot(tester);
      ({bool first, bool last}) placeOf(int day) {
        final shell = tester.widget<FormRowShell>(
          find.ancestor(
            of: robot.valueRow(day),
            matching: find.byType(FormRowShell),
          ),
        );
        return (first: shell.first, last: shell.last);
      }

      expect(
        [for (final day in weeks) placeOf(day)],
        [
          (first: true, last: false),
          (first: false, last: true),
          (first: true, last: false),
          (first: false, last: false),
          (first: false, last: true),
        ],
      );
    });
  });

  group('several series', () {
    final shown = measurementsChart();
    late ChartData data;
    setUp(() => data = measurementsYear());

    /// [series]' value on [day], or null where it has none.
    double? valueOn(int series, int day) {
      final reading = data.series[series].reading.data;
      final at = reading.days.indexOf(day);
      return at < 0 ? null : reading.values[at];
    }

    /// The newest day on which exactly [count] of the four have a value.
    int newestWith(int count) {
      for (var day = chartToday; ; day--) {
        final has = [for (var at = 0; at < 4; at++) valueOn(at, day) != null];
        if (has.where((one) => one).length == count) return day;
      }
    }

    String number(double value) =>
        value == value.roundToDouble() ? '${value.toInt()}' : '$value';

    testWidgets('a Values row lists only the series measured that day, in '
        'the chart\'s order, and opens the first one\'s note', (tester) async {
      final semantics = tester.ensureSemantics();
      final robot = ChartPageRobot(tester);
      await open(tester, state: readyOf(shown, data), shown: shown);
      final day = newestWith(2);
      final measured = [
        for (var at = 0; at < 4; at++)
          if (valueOn(at, day) case final value?) (at, value),
      ];
      final row = robot.valueRow(day);
      await tester.scrollUntilVisible(
        row,
        200,
        scrollable: find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        ),
      );

      final names = [for (final (at, _) in measured) shown.series[at].name];
      final caption = find.descendant(
        of: row,
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is RichText &&
              widget.text.toPlainText().startsWith(names.first),
        ),
      );
      expect(
        tester.widget<RichText>(caption).text.toPlainText(),
        [
          for (final (at, value) in measured)
            '${shown.series[at].name}\u00A0${number(value)}',
        ].join('\u00A0· '),
      );
      expect(tester.getSize(row).height, FormMetrics.twoLineRowMinHeight);
      expect(
        tester.getSemantics(row).getSemanticsData().label,
        '${DateFormat.yMMMMEEEEd('en').format(chartDateOfDay(day))}, '
        '${[for (final (at, value) in measured) '${shown.series[at].name} ${number(value)}'].join(', ')}',
      );

      await tester.ensureVisible(row);
      await tester.pumpAndSettle();
      await tester.tap(row);
      await tester.pump();
      final first = data.series[measured.first.$1].reading;
      expect(opened.single, first.sources[first.data.days.indexOf(day)]);
      semantics.dispose();
    });

    /// The facts' table: the column the header row and the rows stand in.
    Finder table() => find
        .ancestor(of: find.text('Change'), matching: find.byType(Column))
        .first;

    /// [name]'s row in the table.
    Finder rowOf(String name) => find
        .ancestor(
          of: find.descendant(of: table(), matching: find.text(name)),
          matching: find.byType(Row),
        )
        .first;

    for (final (locale, scale, words) in [
      ('en', 1.0, ['Change', 'Low', 'High', 'Average']),
      ('en', 2.0, ['Change', 'Low', 'High', 'Average']),
      ('de', 1.0, ['Änderung', 'Tief', 'Hoch', 'Schnitt']),
      ('de', 2.0, ['Änderung', 'Tief', 'Hoch', 'Schnitt']),
    ]) {
      final fits = scale == 1.0;
      testWidgets('$locale at $scale on 360 × 780: the facts are '
          '${fits ? 'one table' : 'a line per series, none beginning with '
                    'a dot'}', (tester) async {
        await open(
          tester,
          state: readyOf(shown, data),
          shown: shown,
          locale: Locale(locale),
          scale: scale,
        );

        for (final word in words) {
          expect(find.text(word), fits ? findsOneWidget : findsNothing);
          expect(
            find.textContaining('$word$nb'),
            fits ? findsNothing : findsNWidgets(4),
          );
        }
        if (!fits) {
          final lines = tester.widgetList<Text>(
            find.textContaining('${words.first}$nb'),
          );
          for (final line in lines) {
            expect(line.data, isNot(contains(' ·')));
            expect(line.data, contains('$nb· '));
            // An entry never breaks inside itself, the distance to a goal
            // (L114) included: left behind on the line above, the distance
            // read as the change of the fact before it.
            expect(
              line.data!.replaceAll('$nb· ', ''),
              isNot(contains(' ')),
            );
          }
          expect(
            lines.where(
              (line) => line.data!.endsWith(
                locale == 'en'
                    ? '${nb}to${nb}goal${nb}100'
                    : '${nb}bis${nb}Ziel${nb}100',
              ),
            ),
            hasLength(1),
          );
        }
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('a column\'s numbers end where its word ends, on every row', (
      tester,
    ) async {
      await open(tester, state: readyOf(shown, data), shown: shown);
      final rights = [
        for (final word in ['Change', 'Low', 'High', 'Average'])
          tester.getTopRight(find.text(word)).dx,
      ];

      for (final series in shown.series) {
        final numbers = [
          for (final element
              in find
                  .descendant(
                    of: rowOf(series.name),
                    matching: find.byType(Text),
                  )
                  .evaluate())
            if ((element.widget as Text).data != series.name)
              tester.getTopRight(find.byWidget(element.widget)).dx,
        ];
        expect(numbers, rights, reason: series.name);
      }
    });

    testWidgets('a series with a goal has its distance under its name, a '
        'series without one has nothing under it', (tester) async {
      await open(tester, state: readyOf(shown, data), shown: shown);
      Rect nameOf(String name) => tester.getRect(
        find.descendant(of: table(), matching: find.text(name)),
      );
      final goal = find.descendant(
        of: table(),
        matching: find.textContaining('${nb}to${nb}goal$nb'),
      );

      expect(goal, findsOneWidget);
      final chest = nameOf('Chest');
      expect(tester.getTopLeft(goal).dx, chest.left);
      expect(tester.getTopLeft(goal).dy, chest.bottom + RowMetrics.lineGap);
      expect(
        nameOf('Waist').top - chest.top,
        FormMetrics.labelLineHeight +
            RowMetrics.lineGap +
            FormMetrics.captionLineHeight +
            ChartMetrics.factGap,
      );
      expect(
        nameOf('Hips').top - nameOf('Waist').top,
        FormMetrics.labelLineHeight + ChartMetrics.factGap,
      );
    });

    testWidgets('one value each: every number reads —', (tester) async {
      final lone = chartDataOf([
        for (final value in [101.0, 83.5, 99.0, 57.5])
          chartSeriesOf([chartToday - 1], [value]),
      ]);
      await open(tester, state: readyOf(shown, lone), shown: shown);

      expect(
        find.descendant(of: table(), matching: find.text('—')),
        findsNWidgets(16),
      );
    });

    testWidgets('German at 2.0 on 360 × 780 fits with no overflow', (
      tester,
    ) async {
      await open(
        tester,
        state: readyOf(shown, data),
        shown: shown,
        locale: const Locale('de'),
        scale: 2.0,
      );
      for (var drag = 0; drag < 4; drag++) {
        await tester.drag(find.byType(CustomScrollView), const Offset(0, -500));
        await tester.pump();
        expect(tester.takeException(), isNull);
      }
    });
  });

  testWidgets('delete asks first, and leaves once the store took it', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));

    Future<void> askDelete() async {
      await tester.tap(robot.byId(SemanticsIds.chartMore));
      await tester.pumpAndSettle();
      await tester.tap(robot.byId(SemanticsIds.chartDelete));
      await tester.pumpAndSettle();
      expect(find.text('Delete chart?'), findsOneWidget);
      expect(
        find.text('"Weight" is removed. Your notes stay as they are.'),
        findsOneWidget,
      );
    }

    await askDelete();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(service.deleted, isEmpty);
    expect(find.byType(ChartPage), findsOneWidget);

    await askDelete();
    await tester.tap(find.text('Delete').last);
    await tester.pump();
    await flush(tester);
    await tester.pumpAndSettle();

    expect(service.deleted, ['c1']);
    expect(find.byType(ChartPage), findsNothing);
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('the page leaves when the store no longer lists its chart', (
    tester,
  ) async {
    await open(tester, state: readyOf(chart, year));

    service.relist(const []);
    await flush(tester);
    await tester.pumpAndSettle();

    expect(find.byType(ChartPage), findsNothing);
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('a sheet open over the page leaves with it when the store '
      'drops the chart', (tester) async {
    await open(tester, state: readyOf(chart, year));
    unawaited(
      showModalBottomSheet<void>(
        context: tester.element(find.byType(Scaffold).last),
        builder: (_) => const Text('setup'),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('setup'), findsOneWidget);

    service.relist(const []);
    await flush(tester);
    await tester.pumpAndSettle();

    expect(find.text('setup'), findsNothing);
    expect(find.byType(ChartPage), findsNothing);
    expect(find.text('root'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a page above it stays when the store drops the chart', (
    tester,
  ) async {
    await open(tester, state: readyOf(chart, year));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    unawaited(
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('note')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    service.relist(const []);
    await flush(tester);
    await tester.pumpAndSettle();

    expect(find.text('note'), findsOneWidget);
    expect(find.byType(ChartPage), findsNothing);
    navigator.pop();
    await tester.pumpAndSettle();
    expect(find.text('root'), findsOneWidget);
  });

  testWidgets('a chart the store holds differently is redrawn as listed', (
    tester,
  ) async {
    await open(tester, state: readyOf(chart, year));
    final renamed = chart.copyWith(name: 'Body weight');

    service.relist([renamed]);
    await flush(tester);
    await flush(tester);

    expect(chartBloc.events.last, ChartRedefined(renamed));
    expect(find.byType(ChartPage), findsOneWidget);
  });

  testWidgets('an edit the store took redefines the chart', (tester) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final edited = chart.copyWith(name: 'Body weight');
    flow.answer = edited;

    await tester.tap(robot.byId(SemanticsIds.chartEdit));
    await flush(tester);

    expect(flow.edited.single, chart);
    expect(chartBloc.events.last, ChartRedefined(edited));
  });

  testWidgets('Edit starts from the store\'s copy, never an older one the '
      'page still draws', (tester) async {
    final robot = ChartPageRobot(tester);
    await open(tester, state: readyOf(chart, year));
    final renamed = chart.copyWith(name: 'Body weight');
    service.relist([renamed]);
    await flush(tester);
    // The scripted bloc keeps drawing the old definition, as a real one does
    // until the redefinition is handled.
    expect(chartBloc.state.chart, chart);

    await tester.tap(robot.byId(SemanticsIds.chartEdit));
    await flush(tester);

    expect(flow.edited.single, renamed);
  });

  testWidgets('the page tells its bloc when it leaves the front and returns', (
    tester,
  ) async {
    await open(tester, state: readyOf(chart, year));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await flush(tester);
    expect(chartBloc.events.last, const ChartVisibilityChanged(false));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await flush(tester);
    expect(chartBloc.events.last, const ChartVisibilityChanged(true));

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const Text('above')),
    );
    await tester.pumpAndSettle();
    await flush(tester);
    expect(chartBloc.events.last, const ChartVisibilityChanged(false));

    navigator.pop();
    await tester.pumpAndSettle();
    await flush(tester);
    expect(chartBloc.events.last, const ChartVisibilityChanged(true));
    expect(chartBloc.events.whereType<ChartVisibilityChanged>(), hasLength(4));
  });

  testWidgets('the calendar\'s look is read again each time the page is back '
      'in front, and the Timeframe sheet opens on the newer one '
      '(§16 DT)', (tester) async {
    final robot = ChartPageRobot(tester);
    var reads = 0;
    await open(
      tester,
      state: readyOf(chart, year),
      readAppearance: () async => ++reads == 1
          ? const CalendarAppearance()
          : const CalendarAppearance(weekStart: CalendarWeekStart.sunday),
    );
    expect(reads, 1);

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(builder: (_) => const Text('above')),
    );
    await tester.pumpAndSettle();
    await flush(tester);
    expect(reads, 1, reason: 'nothing is read while the page is covered');

    navigator.pop();
    await tester.pumpAndSettle();
    await flush(tester);
    expect(reads, 2, reason: 'uncovered');

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await flush(tester);
    expect(reads, 2);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await flush(tester);
    expect(reads, 3, reason: 'resumed');

    await tester.tap(robot.windowLabel);
    await tester.pumpAndSettle();
    final sheet = tester.widget<ChartTimeframeSheet>(
      find.byType(ChartTimeframeSheet),
    );
    expect(sheet.appearance.weekStart, CalendarWeekStart.sunday);
    expect(reads, 3, reason: 'a sheet that opens reads nothing');
  });

  testWidgets('a look read again that fails keeps the look read before', (
    tester,
  ) async {
    final robot = ChartPageRobot(tester);
    var reads = 0;
    await open(
      tester,
      state: readyOf(chart, year),
      readAppearance: () async => ++reads == 1
          ? const CalendarAppearance(weekStart: CalendarWeekStart.sunday)
          : throw StateError('no settings'),
    );

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await flush(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await flush(tester);
    expect(reads, 2);

    await tester.tap(robot.windowLabel);
    await tester.pumpAndSettle();
    final sheet = tester.widget<ChartTimeframeSheet>(
      find.byType(ChartTimeframeSheet),
    );
    expect(sheet.appearance.weekStart, CalendarWeekStart.sunday);
  });

  testWidgets('German at 2.0 on 360 × 780 fits with no overflow', (
    tester,
  ) async {
    await open(
      tester,
      state: readyOf(chart, year),
      locale: const Locale('de'),
      scale: 2.0,
    );
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -600));
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Diagramm bearbeiten'), findsNothing);
    expect(find.byTooltip('Diagramm bearbeiten'), findsOneWidget);
  });

  group('the window line (timeframe.md §2)', () {
    final march = spanOf(DateTime(2026, 3), DateTime(2026, 3, 31));
    final oneDay = spanOf(DateTime(2026, 9, 27), DateTime(2026, 9, 27));
    final crossYear = spanOf(DateTime(2025, 9, 28), DateTime(2026, 9, 28));
    final empty = spanOf(DateTime(2020), DateTime(2020, 12, 31));

    /// Windows no template is: a day in another year, written with its
    /// year, and a span across New Year from one month into another.
    final dayLastYear = spanOf(DateTime(2025, 9, 24), DateTime(2025, 9, 24));
    final newYearsEve = spanOf(DateTime(2020, 12, 31), DateTime(2020, 12, 31));
    final acrossMonths = spanOf(DateTime(2025, 11, 3), DateTime(2026, 2, 17));

    /// What the line may show, beyond the templates themselves.
    Map<String, ChartState> statesOf() {
      final none = chartDataOf([chartSeriesOf(const [], const [])]);
      return {
        'data': readyOf(chart, year),
        '1M': readyOf(chart, year, range: ChartRange.m1),
        'All': readyOf(chart, year, range: ChartRange.all),
        'a day': readyOf(chart, year, span: oneDay),
        'a day in 2025': readyOf(chart, year, span: dayLastYear),
        'the last day of 2020': readyOf(chart, year, span: newYearsEve),
        'across a year': readyOf(chart, year, span: crossYear),
        'across a year, other months': readyOf(chart, year, span: acrossMonths),
        'a step back': readyOf(chart, year, span: crossYear.stepped(-1)),
        'no values': readyOf(chart, none, range: ChartRange.m1),
        'no values, a day in 2025': readyOf(chart, none, span: dayLastYear),
        'loading All': ChartLoading(chart: chart, range: ChartRange.all),
        'failed': ChartFailed(chart: chart, range: chart.range, stamp: 2),
      };
    }

    /// The window [range] shows over [year]'s values.
    ChartSpan windowOf(ChartRange range) => chartWindowOf(
      range,
      today: chartToday,
      firstValueDay: year.series.single.reading.data.days.first,
    );

    testWidgets('the chips keep their rects, the label stands in the '
        'line\'s middle, and the ◄ glyph lines up with the first chip', (
      tester,
    ) async {
      final robot = ChartPageRobot(tester);
      await open(tester, state: readyOf(chart, year));
      final ids = [
        SemanticsIds.chartRange1M,
        SemanticsIds.chartRange3M,
        SemanticsIds.chartRange6M,
        SemanticsIds.chartRange1Y,
        SemanticsIds.chartRangeAll,
      ];
      final chips = [for (final id in ids) tester.getRect(robot.chip(id))];
      expect(chips.first.left, RowMetrics.groupInset);
      expect(robot.lineRect.top, chips.first.bottom);

      chartBloc.show(readyOf(chart, year, span: crossYear));
      await tester.pump();

      expect([for (final id in ids) tester.getRect(robot.chip(id))], chips);
      expect(tester.getCenter(robot.windowLabel).dx, 180);
      expect(
        tester
            .getRect(
              find.descendant(
                of: robot.previous,
                matching: find.byIcon(Icons.chevron_left_rounded),
              ),
            )
            .left,
        RowMetrics.groupInset,
      );
      expect(robot.lineRect.height, 48);
    });

    for (final (locale, scale, size) in const [
      (Locale('en'), 1.0, Size(360, 780)),
      (Locale('en'), 1.3, Size(360, 780)),
      (Locale('en'), 1.3, Size(412, 915)),
      (Locale('de'), 2.0, Size(360, 780)),
      (Locale('ro'), 2.0, Size(360, 780)),
    ]) {
      testWidgets('${locale.languageCode} at $scale on ${size.width.round()}: '
          'the line and the card stand still through every state', (
        tester,
      ) async {
        final robot = ChartPageRobot(tester);
        await open(tester, locale: locale, scale: scale, size: size);
        final line = robot.lineRect;
        final card = robot.cardRect.top;
        final labels = <String>{};
        for (final MapEntry(key: what, value: state) in statesOf().entries) {
          chartBloc.show(state);
          await flush(tester);
          expect(tester.takeException(), isNull, reason: what);
          labels.add(robot.chipWidget(robot.windowLabel).label);
          expect(robot.lineRect, line, reason: what);
          expect(robot.cardRect.top, card, reason: what);
        }
        // Each state wrote its own words: the line was redrawn every time.
        expect(labels.length, greaterThanOrEqualTo(6));
      });
    }

    testWidgets('the label is outlined under each preset and selected under '
        'a window, where every preset chip is outlined', (tester) async {
      final robot = ChartPageRobot(tester);
      await open(tester, state: readyOf(chart, year));
      final chips = {
        ChartRange.m1: SemanticsIds.chartRange1M,
        ChartRange.m3: SemanticsIds.chartRange3M,
        ChartRange.m6: SemanticsIds.chartRange6M,
        ChartRange.y1: SemanticsIds.chartRange1Y,
        ChartRange.all: SemanticsIds.chartRangeAll,
      };
      for (final range in ChartRange.presets) {
        chartBloc.show(readyOf(chart, year, range: range));
        await flush(tester);
        expect(
          robot.chipWidget(robot.windowLabel).selected,
          isFalse,
          reason: '$range',
        );
        expect(
          robot.chipWidget(robot.chip(chips[range]!)).selected,
          isTrue,
          reason: '$range',
        );
      }
      chartBloc.show(readyOf(chart, year, span: march));
      await tester.pump();
      expect(robot.chipWidget(robot.windowLabel).selected, isTrue);
      expect(robot.chipWidget(robot.windowLabel).label, 'March${nb}2026');
      for (final id in chips.values) {
        expect(robot.chipWidget(robot.chip(id)).selected, isFalse, reason: id);
      }
    });

    testWidgets('a tap on the label opens the sheet once on the window '
        'shown; Done shows it as a window and clears the read day, ✕ sends '
        'nothing', (tester) async {
      final robot = ChartPageRobot(tester);
      // The look read late holds the first tap before its push, so the
      // second lands on the label and meets the page's guard.
      final appearance = Completer<CalendarAppearance>();
      await open(
        tester,
        state: readyOf(chart, year),
        appearance: appearance.future,
      );
      await robot.readAt(0.5);
      final sent = chartBloc.events.length;

      await tester.tap(robot.windowLabel);
      await tester.pump();
      await tester.tap(robot.windowLabel);
      await tester.pump();
      expect(find.byType(ChartTimeframeSheet), findsNothing);
      appearance.complete(const CalendarAppearance());
      await tester.pumpAndSettle();
      expect(find.byType(ChartTimeframeSheet), findsOneWidget);
      final sheet = tester.widget<ChartTimeframeSheet>(
        find.byType(ChartTimeframeSheet),
      );
      expect(sheet.initial, windowOf(ChartRange.y1));

      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.chartTimeframeClose),
      );
      await tester.pumpAndSettle();
      await flush(tester);
      expect(find.byType(ChartTimeframeSheet), findsNothing);
      expect(chartBloc.events.length, sent);
      expect(robot.closeReading, findsOneWidget);

      await tester.tap(robot.windowLabel);
      await tester.pumpAndSettle();
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.chartTimeframeDone),
      );
      await tester.pumpAndSettle();
      await flush(tester);
      expect(
        chartBloc.events.last,
        ChartRangeChanged(ChartRange.custom, span: windowOf(ChartRange.y1)),
      );
      expect(robot.closeReading, findsNothing);
      expect(service.listed.single, chart);
    });

    testWidgets('the arrows stop where CE says, disabled in place', (
      tester,
    ) async {
      final robot = ChartPageRobot(tester);
      await open(tester);
      final none = chartDataOf([chartSeriesOf(const [], const [])]);
      for (final (what, state, back, forward) in [
        ('before data', null, false, false),
        ('All', readyOf(chart, year, range: ChartRange.all), false, false),
        ('1M', readyOf(chart, year, range: ChartRange.m1), true, false),
        ('a past window', readyOf(chart, year, span: march), true, true),
        ('no value', readyOf(chart, none, range: ChartRange.m1), false, false),
        (
          'no value, a past window',
          readyOf(chart, none, span: march),
          false,
          true,
        ),
      ]) {
        if (state != null) chartBloc.show(state);
        await flush(tester);
        expect(robot.previous, findsOneWidget, reason: what);
        expect(robot.next, findsOneWidget, reason: what);
        expect(robot.enabled(robot.previous), back, reason: what);
        expect(robot.enabled(robot.next), forward, reason: what);
      }
    });

    testWidgets('a step from 1Y sends the year before as a window, and the '
        'label is then selected', (tester) async {
      final robot = ChartPageRobot(tester);
      final longer = chartDataOf([weightYear(daysBack: 500)]);
      await open(tester, state: readyOf(chart, longer));
      await robot.readAt(0.5);

      await tester.tap(robot.previous);
      await flush(tester);

      final stepped = windowOf(ChartRange.y1).stepped(-1)!;
      expect(
        chartBloc.events.last,
        ChartRangeChanged(ChartRange.custom, span: stepped),
      );
      expect(robot.closeReading, findsNothing);
      chartBloc.show(readyOf(chart, longer, span: stepped));
      await tester.pump();
      expect(robot.chipWidget(robot.windowLabel).selected, isTrue);

      await tester.tap(robot.next);
      await flush(tester);
      expect(
        chartBloc.events.last,
        ChartRangeChanged(ChartRange.custom, span: stepped.stepped(1)),
      );
    });

    testWidgets('the readout at rest names the window\'s latest value, the '
        'chart\'s where the window holds none, and a preset\'s as before', (
      tester,
    ) async {
      await open(tester, state: readyOf(chart, year));
      final data = year.series.single.reading.data;
      final dates = DateFormat.yMMMd('en');
      Finder inReadout(Pattern text) => find.descendant(
        of: find.byType(SeriesReadout),
        matching: find.textContaining(text),
      );
      // The resting caption, not the reading caption's hidden template.
      Finder latestOn(String date) =>
          inReadout(RegExp('^Latest.*${RegExp.escape(date)}'));
      for (final range in ChartRange.presets) {
        chartBloc.show(readyOf(chart, year, range: range));
        await tester.pump();
        expect(inReadout('92.5'), findsOneWidget, reason: '$range');
        expect(latestOn('Dec 13, 2026'), findsOneWidget, reason: '$range');
      }

      final facts = data.factsBetween(march.firstDay, march.lastDay);
      chartBloc.show(readyOf(chart, year, span: march));
      await tester.pump();
      expect(
        inReadout(ChartNumbers('en').value(facts.latest!)),
        findsOneWidget,
      );
      expect(
        latestOn(dates.format(chartDateOfDay(facts.latestDay!))),
        findsOneWidget,
      );

      chartBloc.show(readyOf(chart, year, span: empty));
      await tester.pump();
      expect(inReadout('92.5'), findsOneWidget);
      expect(latestOn('Dec 13, 2026'), findsOneWidget);
    });

    testWidgets('the label is a selected button that speaks the window, '
        'between the two arrows', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = ChartPageRobot(tester);
      await open(tester, state: readyOf(chart, year, span: march));

      final label = tester.getSemantics(robot.windowLabel);
      final data = label.getSemanticsData();
      expect(data.label, 'Timeframe, March 2026');
      expect(data.flagsCollection.isButton, isTrue);
      expect(data.flagsCollection.isSelected, Tristate.isTrue);

      final previous = tester.getSemantics(robot.previous);
      final next = tester.getSemantics(robot.next);
      expect(previous.getSemanticsData().tooltip, 'Previous timeframe');
      expect(next.getSemanticsData().tooltip, 'Next timeframe');
      final parent = label.parent!;
      expect(previous.parent, same(parent));
      expect(next.parent, same(parent));
      final order = <SemanticsNode>[];
      parent.visitChildren((child) {
        order.add(child);
        return true;
      });
      expect(order.indexOf(previous), lessThan(order.indexOf(label)));
      expect(order.indexOf(label), lessThan(order.indexOf(next)));
      handle.dispose();
    });

    testWidgets('a window in another year is spoken with its year, by the '
        'label and by the plot\'s sentence', (tester) async {
      final handle = tester.ensureSemantics();
      final robot = ChartPageRobot(tester);
      await open(tester, state: readyOf(chart, year, span: dayLastYear));
      expect(
        tester.getSemantics(robot.windowLabel).getSemanticsData().label,
        'Timeframe, Wednesday, September 24, 2025',
      );

      chartBloc.show(
        readyOf(
          chart,
          year,
          span: spanOf(DateTime(2025, 12, 14), DateTime(2025, 12, 28)),
        ),
      );
      await flush(tester);
      expect(
        tester.widget<SeriesPlot>(find.byType(SeriesPlot)).semanticsLabel,
        contains(', from December 14, 2025 to December 28, 2025. Latest '),
      );
      handle.dispose();
    });

    testWidgets('the label\'s glyph stands at 1.3 and goes at 2.0', (
      tester,
    ) async {
      for (final (scale, glyphs) in const [(1.3, 1), (2.0, 0)]) {
        await open(tester, state: readyOf(chart, year), scale: scale);
        expect(
          find.descendant(
            of: ChartPageRobot(tester).windowLabel,
            matching: find.byIcon(Icons.date_range_rounded),
          ),
          findsNWidgets(glyphs),
          reason: '$scale',
        );
      }
    });

    for (final locale in const [Locale('de'), Locale('ro')]) {
      testWidgets('${locale.languageCode} at 2.0 on 360 × 780: the line '
          'fits, no word is cut and every target is 48 dp', (tester) async {
        final handle = tester.ensureSemantics();
        final robot = ChartPageRobot(tester);
        await open(
          tester,
          state: readyOf(chart, year, span: crossYear),
          locale: locale,
          scale: 2.0,
        );
        expect(tester.takeException(), isNull);
        for (final finder in [
          robot.windowLabel,
          robot.chip(SemanticsIds.chartRangeAll),
        ]) {
          expect(textCuts(tester, finder), isEmpty);
        }
        for (final finder in [robot.previous, robot.windowLabel, robot.next]) {
          expect(tester.getSize(finder).height, greaterThanOrEqualTo(48));
          expect(tester.getSize(finder).width, greaterThanOrEqualTo(48));
        }
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        for (final MapEntry(key: what, value: state) in statesOf().entries) {
          chartBloc.show(state);
          await flush(tester);
          expect(tester.takeException(), isNull, reason: what);
          expect(textCuts(tester, robot.windowLabel), isEmpty, reason: what);
        }
        handle.dispose();
      });
    }

    testWidgets('on 412 × 915 the line is 48 dp', (tester) async {
      final robot = ChartPageRobot(tester);
      await open(
        tester,
        state: readyOf(chart, year, span: crossYear),
        size: const Size(412, 915),
      );
      expect(robot.lineRect.height, 48);
    });
  });

  group('a page covered at birth', () {
    late _CountingReader reader;
    late ChartBloc real;

    setUp(() {
      reader = _CountingReader();
      real = ChartBloc(chart: chart, data: () => reader);
    });

    tearDown(() async {
      await real.close();
      await reader.dispose();
    });

    /// The chart's page and [above] pushed in one go, as a launch restore
    /// pushes `[chart, note]`: the page's first frame has the note on top.
    Future<NavigatorState> pushCovered(
      WidgetTester tester,
      Bloc<ChartEvent, ChartState> bloc, {
      bool covered = true,
    }) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [AppNavigator.routeObserver],
          home: const Scaffold(body: Text('root')),
        ),
      );
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => ChartPage.forTesting(
              chart: chart,
              chartBloc: bloc,
              chartsBloc: charts,
              flow: flow,
            ),
          ),
        ),
      );
      if (covered) {
        unawaited(
          navigator.push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('note')),
            ),
          ),
        );
      }
      // Not settled: a chart that reads shows a spinner until it lands.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await flush(tester);
      return navigator;
    }

    testWidgets('it tells its bloc so before it opens the chart', (
      tester,
    ) async {
      await pushCovered(tester, chartBloc);

      expect(chartBloc.events, const [
        ChartVisibilityChanged(false),
        ChartOpened(),
      ]);
    });

    testWidgets('it reads nothing until the page above it pops', (
      tester,
    ) async {
      final navigator = await pushCovered(tester, real);

      expect(reader.reads, 0);
      expect(real.state, isA<ChartLoading>());

      reader.announce({'n1'});
      await flush(tester);
      expect(reader.reads, 0, reason: 'the note above is being typed');

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await flush(tester);

      expect(reader.reads, 1);
      expect(real.state, isA<ChartReady>());
    });

    testWidgets('a page opened on top reads once', (tester) async {
      await pushCovered(tester, real, covered: false);

      expect(reader.reads, 1);
      expect(real.state, isA<ChartReady>());
    });
  });
}

/// This phone's kept views, holding one: what a recall answers.
class _KeptViews implements ChartViewMemory {
  _KeptViews(this.kept);

  ChartView? kept;

  @override
  Future<ChartView?> recall(SavedChart chart) async => kept;

  @override
  Future<void> remember(
    SavedChart chart,
    ChartRange range,
    ChartSpan? span,
  ) async => kept = (range: range, span: span);

  @override
  Future<void> forget(String chartId) async => kept = null;

  @override
  Future<void> sweep(Set<String> liveIds) async {}
}

/// The reader, counting: how many reads the page's bloc asked for, and the
/// note changes it announces.
class _CountingReader implements ChartDataService {
  int reads = 0;
  final StreamController<Set<String>> _notes =
      StreamController<Set<String>>.broadcast();

  void announce(Set<String> noteIds) => _notes.add(noteIds);

  Future<void> dispose() => _notes.close();

  @override
  Duration get debounce => Duration.zero;

  @override
  Stream<Set<String>> get notesChanged => _notes.stream;

  @override
  Future<ChartData> read(SavedChart chart) async {
    reads++;
    return ChartData.unread(chart: chart, today: chartToday);
  }

  /// The week every unread answer is folded on, so a return reads nothing.
  @override
  Future<int?> currentWeekStart() async => DateTime.monday;

  /// The day every unread answer is folded on, so a return reads nothing.
  @override
  int currentDay() => chartToday;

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
}
