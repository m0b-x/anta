@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/widgets/charts/series_plot.dart';

import '../widgets/support/chart_page_robot.dart';
import '../widgets/support/layout_errors.dart';
import '../widgets/support/series_plot_robot.dart';
import 'support/golden_matrix.dart';

/// A chart's page with a year of daily weigh-ins and a goal of 90 — the
/// specs' main render (`docs/note-charts-specs/pages.md` §3): the card, the
/// facts and the first months of Values, on the year's range; and the same
/// page with four measurements: the facts' table, or a line per series
/// where the table does not fit; and a window that runs four weeks past
/// today, with values written ahead in a round and a square slot
/// (record §13.2); the year with every computed line on, each flat one
/// named where it ends, and its Median fact (`polish.md` §7, `lines.md` §7); in one cell, a chart of only values
/// written ahead; and in two, monthly and weekly bars (§14).
void main() {
  late FakeChartBloc chartBloc;
  late FakeChartBloc seriesBloc;
  late FakeChartBloc laterBloc;
  late FakeChartBloc onlyLaterBloc;
  late FakeChartBloc linedBloc;
  late FakeChartService service;
  late ChartsBloc charts;
  final chart = weightChart();
  final measurements = measurementsChart();
  final planned = weightChart(
    id: 'c3',
    name: 'Plan',
    series: const [
      ChartSeries(name: 'Weight', key: 'kg', goal: 90),
      ChartSeries(name: 'Waist', key: 'waist', colour: 1),
    ],
  );
  final onlyLater = weightChart(
    id: 'c4',
    name: 'Plan ahead',
    range: ChartRange.all,
    series: const [ChartSeries(name: 'Weight', key: 'kg')],
  );
  final monthly = weightChart(
    id: 'c5',
    name: 'Monthly',
  ).copyWith(kind: ChartKind.bar, bucket: ChartBucket.month);
  final weekly = planned.copyWith(
    id: 'c6',
    name: 'Weekly',
    range: ChartRange.m3,
    kind: ChartKind.bar,
    bucket: ChartBucket.week,
  );
  final lined = weightChart(id: 'c8').copyWith(stats: ChartStat.values.toSet());
  final weeklyYear = weekly.copyWith(id: 'c7', range: ChartRange.y1);

  /// A plan with nothing measured yet: three weeks a day from the day after
  /// tomorrow, then three days further apart.
  final onlyLaterDays = [for (var d = 2; d <= 22; d++) d, 30, 41, 55];
  final onlyLaterData = chartSeriesOf(
    [for (final d in onlyLaterDays) chartToday + d],
    [
      for (var i = 0; i < onlyLaterDays.length; i++)
        92.4 - i * 0.12 + (i % 3 == 1 ? 0.3 : 0),
    ],
  );

  /// [measured] with [later] written ahead of today, as (days after today,
  /// value).
  ChartSeriesData ahead(ChartSeriesData measured, List<(int, double)> later) =>
      chartSeriesOf(
        [...measured.days, for (final (d, _) in later) chartToday + d],
        [...measured.values, for (final (_, v) in later) v],
      );

  setUpAll(() async {
    await initializeDateFormatting('en');
    await initializeDateFormatting('de');
    await initializeDateFormatting('ro');
  });

  setUp(() async {
    chartBloc = FakeChartBloc(readyOf(chart, chartDataOf([weightYear()])));
    seriesBloc = FakeChartBloc(readyOf(measurements, measurementsYear()));
    laterBloc = FakeChartBloc(
      readyOf(
        planned,
        chartDataOf([
          ahead(weightYear(), const [
            (3, 92.2),
            (10, 91.8),
            (17, 91.5),
            (24, 91.1),
          ]),
          ahead(
            weightYear(from: 88.3, to: 83.6, last: 83.5, seed: 23, skip: 0.45),
            const [(5, 83.2), (6, 83.1), (20, 82.6)],
          ),
        ]),
        span: ChartSpan(firstDay: chartToday - 27, lastDay: chartToday + 28),
      ),
    );
    onlyLaterBloc = FakeChartBloc(
      readyOf(onlyLater, chartDataOf([onlyLaterData])),
    );
    linedBloc = FakeChartBloc(readyOf(lined, chartDataOf([weightYear()])));
    service = FakeChartService([
      chart,
      measurements,
      planned,
      onlyLater,
      monthly,
      weekly,
      lined,
    ]);
    charts = ChartsBloc(service: service, resolve: () => service)
      ..add(const ChartsOpened());
    await pumpEventQueue();
  });

  tearDown(() async {
    await chartBloc.close();
    await seriesBloc.close();
    await laterBloc.close();
    await onlyLaterBloc.close();
    await linedBloc.close();
    await charts.close();
    await service.dispose();
  });

  for (final cell in goldenCells) {
    testWidgets('chart page, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          goldenPushedApp(
            cell,
            page: ChartPage.forTesting(
              chart: chart,
              chartBloc: chartBloc,
              chartsBloc: charts,
              flow: FakeChartSetupFlow(),
              openNote: (_, _) async => true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
      });

      expect(errors, isEmpty);
      await expectGolden('chart_page', cell);
    });

    // Four measurements, a goal on one: the facts' table where it fits and
    // Values rows that list only what was measured that day.
    testWidgets('chart page with several series, ${cell.label}', (
      tester,
    ) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          goldenPushedApp(
            cell,
            page: ChartPage.forTesting(
              chart: measurements,
              chartBloc: seriesBloc,
              chartsBloc: charts,
              flow: FakeChartSetupFlow(),
              openNote: (_, _) async => true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
      });

      expect(errors, isEmpty);
      await expectGolden('chart_page_series', cell);
    });

    // The computed lines: the flat ones named where they end, the median's
    // number a fact of its own. At 2.0 the page is scrolled to them.
    testWidgets('chart page with every computed line, ${cell.label}', (
      tester,
    ) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          goldenPushedApp(
            cell,
            page: ChartPage.forTesting(
              chart: lined,
              chartBloc: linedBloc,
              chartsBloc: charts,
              flow: FakeChartSetupFlow(),
              openNote: (_, _) async => true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
        if (cell.textScale == 2.0) {
          await tester.drag(
            find.byType(CustomScrollView),
            const Offset(0, -420),
          );
          await tester.pump();
        }
      });

      expect(errors, isEmpty);
      await expectGolden('chart_page_median', cell);
    });

    // Values after today: the dashed line from the latest mark, hollow
    // rings round and square, and Values listing the later days.
    testWidgets('chart page with values after today, ${cell.label}', (
      tester,
    ) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          goldenPushedApp(
            cell,
            page: ChartPage.forTesting(
              chart: planned,
              chartBloc: laterBloc,
              chartsBloc: charts,
              flow: FakeChartSetupFlow(),
              openNote: (_, _) async => true,
            ),
          ),
        );
        await tester.pump();
        await tester.pump();
      });

      expect(errors, isEmpty);
      await expectGolden('chart_page_later', cell);
    });
  }

  // Only values after today, under All, in one cell: "—" in the readout,
  // a dense stretch drawn as the line alone, rings on the sparse values and
  // on the last one.
  const onlyLaterCell = GoldenCell(
    dark: true,
    locale: Locale('en'),
    textScale: 1.0,
    size: Size(360, 780),
  );
  testWidgets('chart page with only values after today, '
      '${onlyLaterCell.label}', (tester) async {
    setGoldenSurface(tester, onlyLaterCell);
    final errors = await layoutErrorsDuring(() async {
      await tester.pumpWidget(
        goldenPushedApp(
          onlyLaterCell,
          page: ChartPage.forTesting(
            chart: onlyLater,
            chartBloc: onlyLaterBloc,
            chartsBloc: charts,
            flow: FakeChartSetupFlow(),
            openNote: (_, _) async => true,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
    });

    expect(errors, isEmpty);
    await expectGolden('chart_page_only_later', onlyLaterCell);
  });

  // Bars over buckets (record §14, `bars.md` §13), in the plain phone and
  // the hardest cell: a year of weigh-ins as monthly bars under the goal,
  // and two series as weekly bars over three months — each readout naming
  // its bucket, Values by year. Built on the real zone and closed in `tearDown`, as the blocs above.
  late FakeChartBloc monthlyBloc;
  late FakeChartBloc weeklyBloc;
  late FakeChartBloc weeklyYearBloc;
  setUp(() {
    monthlyBloc = FakeChartBloc(
      readyOf(monthly, chartDataOf([weightYear()], bucket: ChartBucket.month)),
    );
    weeklyBloc = FakeChartBloc(
      readyOf(
        weekly,
        chartDataOf([
          weightYear(),
          weightYear(from: 88.3, to: 83.6, last: 83.5, seed: 23, skip: 0.45),
        ], bucket: ChartBucket.week),
      ),
    );
    weeklyYearBloc = FakeChartBloc(
      readyOf(
        weeklyYear,
        chartDataOf([
          weightYear(),
          weightYear(from: 88.3, to: 83.6, last: 83.5, seed: 23, skip: 0.45),
        ], bucket: ChartBucket.week),
      ),
    );
  });
  tearDown(() async {
    await monthlyBloc.close();
    await weeklyBloc.close();
    await weeklyYearBloc.close();
  });
  for (final cell in goldenCells.take(2)) {
    for (final (surface, bucketChart, bloc) in [
      ('chart_page_bars_month', monthly, () => monthlyBloc),
      ('chart_page_bars_week', weekly, () => weeklyBloc),
    ]) {
      testWidgets('chart page, ${bucketChart.bucket.name}ly bars, '
          '${cell.label}', (tester) async {
        setGoldenSurface(tester, cell);
        final errors = await layoutErrorsDuring(() async {
          await tester.pumpWidget(
            goldenPushedApp(
              cell,
              page: ChartPage.forTesting(
                chart: bucketChart,
                chartBloc: bloc(),
                chartsBloc: charts,
                flow: FakeChartSetupFlow(),
                openNote: (_, _) async => true,
              ),
            ),
          );
          await tester.pump();
          await tester.pump();
        });

        expect(errors, isEmpty);
        await expectGolden(surface, cell);
      });
    }
  }

  // Two series by week with the New-Year week read, in the hardest cell:
  // its name whole on the caption's lines, clear of the close button, in a
  // card as tall as at rest (bars.md §5).
  final readCell = goldenCells[1];
  testWidgets('chart page, weekly bars, the New-Year week read, '
      '${readCell.label}', (tester) async {
    setGoldenSurface(tester, readCell);
    final errors = await layoutErrorsDuring(() async {
      await tester.pumpWidget(
        goldenPushedApp(
          readCell,
          page: ChartPage.forTesting(
            chart: weeklyYear,
            chartBloc: weeklyYearBloc,
            chartsBloc: charts,
            flow: FakeChartSetupFlow(),
            openNote: (_, _) async => true,
          ),
        ),
      );
      await tester.pump();
      await tester.pump();
      tester.widget<SeriesPlot>(find.byType(SeriesPlot)).cursor.value =
          chartDayOfDate(DateTime.utc(2025, 12, 29));
      await tester.pump();
    });

    expect(errors, isEmpty);
    await expectGolden('chart_page_bars_week_read', readCell);
  });
}
