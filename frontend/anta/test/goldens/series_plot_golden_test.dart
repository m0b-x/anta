@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/charts/series_plot.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/series_plot_robot.dart';
import 'support/golden_matrix.dart';

/// The chart kit in its card (`plot.md` §10): a year of daily weigh-ins with
/// three trips and a goal, the average on; its last month, where the days
/// stand apart as dots; and two series with a day being read. Fixed seeds
/// and a fixed today, so nothing reads the clock.
void main() {
  late ValueNotifier<int?> cursor;
  late SeriesPlotSeries weight;
  late SeriesPlotSeries chest;

  setUp(() {
    cursor = ValueNotifier<int?>(null);
    weight = SeriesPlotSeries(data: weightYear(), name: 'Weight', goal: 90);
    chest = SeriesPlotSeries(
      data: weightYear(seed: 3, from: 104, to: 108, last: 108),
      name: 'Chest',
      slot: 1,
      goal: 110,
    );
  });

  tearDown(() => cursor.dispose());

  Future<void> shoot(
    WidgetTester tester,
    GoldenCell cell,
    String surface, {
    required List<SeriesPlotSeries> series,
    required ChartRange range,
    int? reading,
  }) async {
    setGoldenSurface(tester, cell);
    final errors = await layoutErrorsDuring(() async {
      await tester.pumpWidget(
        chartHarness(
          series: series,
          cursor: cursor,
          startDay: chartRangeFirstDay(range, chartToday)!,
          dark: cell.dark,
          locale: cell.locale,
          textScale: cell.textScale,
        ),
      );
      await tester.pump();
      if (reading != null) {
        cursor.value = reading;
        await tester.pump();
      }
    });
    expect(errors, isEmpty);
    await expectGolden(surface, cell);
  }

  for (final cell in goldenCells) {
    testWidgets('a year with three trips and a goal, ${cell.label}', (
      tester,
    ) async {
      await shoot(
        tester,
        cell,
        'series_plot_year',
        series: [weight],
        range: ChartRange.y1,
      );
    });

    testWidgets('the last month as dots, ${cell.label}', (tester) async {
      await shoot(
        tester,
        cell,
        'series_plot_month',
        series: [weight],
        range: ChartRange.m1,
      );
    });

    testWidgets('two series with a day being read, ${cell.label}', (
      tester,
    ) async {
      // A day both series hold, in the autumn.
      final days = weight.data.days;
      final read = days.lastWhere(
        (day) => day <= chartToday - 30 && chest.data.days.contains(day),
      );
      await shoot(
        tester,
        cell,
        'series_plot_reading',
        series: [weight, chest],
        range: ChartRange.y1,
        reading: read,
      );
    });
  }
}
