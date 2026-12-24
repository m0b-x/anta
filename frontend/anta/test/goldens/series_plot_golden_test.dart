@Tags(['golden'])
library;

import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/charts/series_plot.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/series_plot_robot.dart';
import 'support/golden_matrix.dart';

/// The chart kit in its card (`plot.md` §10): a year of daily weigh-ins with
/// three trips and a goal, the trend on; its last month, whose days stand too
/// near for dots; and two series with a day being read. The computed lines
/// (`polish.md`), all on, one value's named where they end and several's in
/// the key: a month of one series, a noisy year, a year of four, weekly bars,
/// a dense year of daily ones, a month of them with a goal beside the median,
/// and the same with the trend and a reference line; and the trend alone over a calm year
/// of one series and over a year of daily bars of two, which are strokes.
/// Fixed seeds and a fixed today, so nothing reads the clock.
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

  /// The flat lines of a chart with every one on.
  const everyFlat = {
    ComputedLineKind.mean,
    ComputedLineKind.median,
    ComputedLineKind.extremes,
  };

  /// [data]'s flat lines from [startDay] to today, at its figures there, as
  /// the page hands them.
  List<SeriesPlotLevel> levelsOf(ChartSeriesData data, int startDay) {
    final facts = data.factsBetween(startDay, chartToday);
    return [
      SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: facts.average!),
      SeriesPlotLevel(kind: SeriesPlotLevelKind.median, value: facts.median!),
      SeriesPlotLevel(kind: SeriesPlotLevelKind.low, value: facts.low!),
      SeriesPlotLevel(kind: SeriesPlotLevelKind.high, value: facts.high!),
    ];
  }

  Future<void> shoot(
    WidgetTester tester,
    GoldenCell cell,
    String surface, {
    required List<SeriesPlotSeries> series,
    required ChartRange range,
    int? reading,
    Set<ComputedLineKind> flatLines = const {},
    List<SeriesPlotReference> references = const [],
  }) async {
    setGoldenSurface(tester, cell);
    final errors = await layoutErrorsDuring(() async {
      await tester.pumpWidget(
        chartHarness(
          series: series,
          cursor: cursor,
          startDay: chartRangeFirstDay(range, chartToday)!,
          flatLines: flatLines,
          references: references,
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

    testWidgets('the last month as a clean line, ${cell.label}', (
      tester,
    ) async {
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

    testWidgets('a year with a goal and three reference lines, one out of '
        'reach, ${cell.label}', (tester) async {
      await shoot(
        tester,
        cell,
        'series_plot_lines',
        series: [weight],
        range: ChartRange.y1,
        references: const [
          SeriesPlotReference(value: 95, name: 'Start'),
          SeriesPlotReference(value: 93.25),
          SeriesPlotReference(value: 110, name: 'Limit from the check-up'),
        ],
      );
    });

    testWidgets('a month with the trend, every flat line, a goal and a '
        'reference line, ${cell.label}', (tester) async {
      await shoot(
        tester,
        cell,
        'series_plot_computed',
        series: [
          SeriesPlotSeries(
            data: weight.data,
            name: 'Weight',
            goal: 92,
            levels: levelsOf(
              weight.data,
              chartRangeFirstDay(ChartRange.m1, chartToday)!,
            ),
          ),
        ],
        range: ChartRange.m1,
        flatLines: everyFlat,
        references: const [SeriesPlotReference(value: 94.5, name: 'Start')],
      );
    });

    testWidgets('a noisy year with every line on, its trend over the values, '
        '${cell.label}', (tester) async {
      final noisy = weightYear(seed: 17, swing: 2.4);
      await shoot(
        tester,
        cell,
        'series_plot_computed_noisy',
        series: [
          SeriesPlotSeries(
            data: noisy,
            name: 'Weight',
            levels: levelsOf(
              noisy,
              chartRangeFirstDay(ChartRange.y1, chartToday)!,
            ),
          ),
        ],
        range: ChartRange.y1,
        flatLines: everyFlat,
      );
    });

    testWidgets('a calm year with the trend alone, over the values, '
        '${cell.label}', (tester) async {
      await shoot(
        tester,
        cell,
        'series_plot_computed_trend',
        series: [SeriesPlotSeries(data: weight.data, name: 'Weight')],
        range: ChartRange.y1,
      );
    });

    testWidgets('a year of four with every line on, ${cell.label}', (
      tester,
    ) async {
      await shoot(
        tester,
        cell,
        'series_plot_computed_four',
        series: [
          for (final (slot, (name, data)) in [
            ('Chest', weightYear(from: 104.5, to: 101.2, last: 101, seed: 11)),
            ('Waist', weightYear(from: 88.3, to: 83.6, last: 83.5, seed: 23)),
            ('Hips', weightYear(from: 98.4, to: 95.1, last: 95, seed: 31)),
            ('Thigh', weightYear(from: 60.2, to: 57.6, last: 57.5, seed: 43)),
          ].indexed)
            SeriesPlotSeries(
              data: data,
              name: name,
              slot: slot,
              levels: levelsOf(
                data,
                chartRangeFirstDay(ChartRange.y1, chartToday)!,
              ),
            ),
        ],
        range: ChartRange.y1,
        flatLines: everyFlat,
      );
    });
  }

  testWidgets('a line below zero throughout, zero on top, '
      '${goldenCells.first.label}', (tester) async {
    await shoot(
      tester,
      goldenCells.first,
      'series_plot_negative',
      series: [
        SeriesPlotSeries(
          data: weightYear(seed: 5, from: -0.6, to: -6.4, last: -6.2),
          name: 'Change',
        ),
      ],
      range: ChartRange.y1,
    );
  });

  for (final cell in goldenCells.where((cell) => cell.size.width == 360)) {
    testWidgets('six reference lines in the key, one without a name and one '
        'out of reach, ${cell.label}', (tester) async {
      await shoot(
        tester,
        cell,
        'series_plot_key_six',
        series: [weight],
        range: ChartRange.y1,
        references: const [
          SeriesPlotReference(value: 96, name: 'Start'),
          SeriesPlotReference(value: 94.5, name: 'Spring'),
          SeriesPlotReference(value: 93.25),
          SeriesPlotReference(value: 91.5, name: 'Race weight'),
          SeriesPlotReference(value: 110, name: 'Limit from the check-up'),
          SeriesPlotReference(value: 97.5, name: 'Highest'),
        ],
      );
    });
  }

  group('bars and buckets (bars.md §13)', () {
    int dayOf(int year, int month, [int day = 1]) =>
        chartDayOfDate(DateTime.utc(year, month, day));

    /// A seeded amount: a week's distance, a day's steps — values that bars
    /// stand for, from [low] to [high].
    List<double> amounts(
      int count, {
      int seed = 5,
      double low = 0,
      double high = 1,
    }) {
      var state = seed;
      return [
        for (var i = 0; i < count; i++)
          () {
            state = (state * 1103515245 + 12345) & 0x7fffffff;
            final t = state / 0x7fffffff;
            return ((low +
                            (high - low) *
                                (0.55 * t +
                                    0.45 * (0.5 + 0.5 * math.sin(i / 3)))) *
                        10)
                    .round() /
                10;
          }(),
      ];
    }

    Future<void> shootBars(
      WidgetTester tester,
      GoldenCell cell,
      String surface, {
      required List<SeriesPlotSeries> series,
      required int startDay,
      required int endDay,
      ChartKind kind = ChartKind.bar,
      ChartBucket bucket = ChartBucket.day,
      bool average = false,
      int? reading,
      Set<ComputedLineKind> flatLines = const {},
      List<SeriesPlotReference> references = const [],
    }) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          chartHarness(
            series: series,
            cursor: cursor,
            startDay: startDay,
            endDay: endDay,
            average: average,
            kind: kind,
            bucket: bucket,
            flatLines: flatLines,
            references: references,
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

    // Fifteen months, Dec 2025 – Feb 2027: the last two after today.
    final months = [for (var m = 0; m < 15; m++) dayOf(2025, 12 + m)];
    final weeksFrom = dayOf(2026, 9, 7);
    final weeks = [for (var d = weeksFrom; d <= chartToday; d += 7) d];
    final yearDays = [
      for (var d = chartToday - 365; d <= chartToday; d++)
        if ((d * 7) % 11 != 0 && (d < chartToday - 200 || d > chartToday - 186))
          d,
    ];

    final distances = chartSeriesOf(
      yearDays,
      amounts(yearDays.length, seed: 4, low: 2, high: 16),
    );

    /// A year of two daily amounts, whose bars are too narrow to stand.
    List<SeriesPlotSeries> denseTwo() => [
      SeriesPlotSeries(data: distances, name: 'Distance'),
      SeriesPlotSeries(
        data: chartSeriesOf(
          yearDays,
          amounts(yearDays.length, seed: 8, low: 1, high: 9),
        ),
        name: 'Climb',
        slot: 1,
      ),
    ];

    final monthDays = [
      for (var d = chartToday - 30; d <= chartToday; d++)
        if (d % 9 != 4) d,
    ];
    final steps = chartSeriesOf(monthDays, [
      for (final v in amounts(
        monthDays.length,
        seed: 2,
        low: 3000,
        high: 14000,
      ))
        v.roundToDouble(),
    ]);

    Future<void> monthlyBars(WidgetTester tester, GoldenCell cell) => shootBars(
      tester,
      cell,
      'series_plot_bars_months',
      series: [
        SeriesPlotSeries(
          data: chartSeriesOf(
            months,
            amounts(months.length, low: 800, high: 1500),
            laterFrom: 13,
          ),
          name: 'Spending',
          goal: 1200,
        ),
      ],
      startDay: months.first,
      endDay: dayOf(2027, 2, 28),
      bucket: ChartBucket.month,
    );

    Future<void> weeklyBars(WidgetTester tester, GoldenCell cell) => shootBars(
      tester,
      cell,
      'series_plot_bars_weeks',
      series: [
        SeriesPlotSeries(
          data: chartSeriesOf(weeks, amounts(weeks.length, low: 10, high: 42)),
          name: 'Run',
        ),
        SeriesPlotSeries(
          data: chartSeriesOf(
            weeks,
            amounts(weeks.length, seed: 9, low: 4, high: 30),
          ),
          name: 'Bike',
          slot: 1,
        ),
      ],
      startDay: weeksFrom,
      endDay: chartToday,
      bucket: ChartBucket.week,
      reading: weeks[8],
    );

    // The wide phone at 1.0, in Romanian: the slots at their widest.
    const wide = GoldenCell(
      dark: false,
      locale: Locale('ro'),
      textScale: 1.0,
      size: Size(412, 915),
    );
    testWidgets('monthly bars with a goal and two later, ${wide.label}', (
      tester,
    ) async {
      await monthlyBars(tester, wide);
    });

    testWidgets('weekly bars of two series with a week read, ${wide.label}', (
      tester,
    ) async {
      await weeklyBars(tester, wide);
    });

    for (final cell in goldenCells) {
      testWidgets('weekly bars under their flat lines, ${cell.label}', (
        tester,
      ) async {
        final data = chartSeriesOf(
          weeks,
          amounts(weeks.length, low: 10, high: 42),
        );
        await shootBars(
          tester,
          cell,
          'series_plot_bars_computed',
          series: [
            SeriesPlotSeries(
              data: data,
              name: 'Run',
              levels: levelsOf(data, weeksFrom),
            ),
          ],
          startDay: weeksFrom,
          endDay: chartToday,
          bucket: ChartBucket.week,
          flatLines: everyFlat,
        );
      });

      testWidgets('daily bars of a month under their flat lines, a goal '
          'beside the median, ${cell.label}', (tester) async {
        await shootBars(
          tester,
          cell,
          'series_plot_bars_computed_goal',
          series: [
            SeriesPlotSeries(
              data: steps,
              name: 'Steps',
              // The median is 9873.5: a line less than 2 dp under it.
              goal: 10000,
              levels: levelsOf(steps, chartToday - 30),
            ),
          ],
          startDay: chartToday - 30,
          endDay: chartToday,
          flatLines: everyFlat,
        );
      });

      testWidgets('a year of daily bars with every line on, ${cell.label}', (
        tester,
      ) async {
        await shootBars(
          tester,
          cell,
          'series_plot_bars_dense_computed',
          series: [
            SeriesPlotSeries(
              data: distances,
              name: 'Distance',
              levels: levelsOf(distances, chartToday - 365),
            ),
          ],
          startDay: chartToday - 365,
          endDay: chartToday,
          average: true,
          flatLines: everyFlat,
        );
      });

      testWidgets('a year of daily bars of two with the trend, '
          '${cell.label}', (tester) async {
        await shootBars(
          tester,
          cell,
          'series_plot_bars_dense_two_trend',
          series: denseTwo(),
          startDay: chartToday - 365,
          endDay: chartToday,
          average: true,
        );
      });
    }

    for (final cell in goldenCells.where((cell) => cell.size.width == 360)) {
      testWidgets('monthly bars with a goal and two later, ${cell.label}', (
        tester,
      ) async {
        await monthlyBars(tester, cell);
      });

      testWidgets('weekly bars of two series with a week read, ${cell.label}', (
        tester,
      ) async {
        await weeklyBars(tester, cell);
      });

      testWidgets('daily bars of a month with the average and a goal, '
          '${cell.label}', (tester) async {
        await shootBars(
          tester,
          cell,
          'series_plot_bars_days',
          series: [SeriesPlotSeries(data: steps, name: 'Steps', goal: 10000)],
          startDay: chartToday - 30,
          endDay: chartToday,
          average: true,
        );
      });

      testWidgets('daily bars of a month with every line on, a goal and a '
          'reference line, ${cell.label}', (tester) async {
        await shootBars(
          tester,
          cell,
          'series_plot_bars_computed_every',
          series: [
            SeriesPlotSeries(
              data: steps,
              name: 'Steps',
              goal: 10000,
              levels: levelsOf(steps, chartToday - 30),
            ),
          ],
          startDay: chartToday - 30,
          endDay: chartToday,
          average: true,
          flatLines: everyFlat,
          references: const [SeriesPlotReference(value: 12000, name: 'Best')],
        );
      });

      testWidgets('a year of daily bars, dense, ${cell.label}', (tester) async {
        await shootBars(
          tester,
          cell,
          'series_plot_bars_dense',
          series: [SeriesPlotSeries(data: distances, name: 'Distance')],
          startDay: chartToday - 365,
          endDay: chartToday,
        );
      });

      testWidgets('a year of daily bars of two, dense, ${cell.label}', (
        tester,
      ) async {
        await shootBars(
          tester,
          cell,
          'series_plot_bars_dense_two',
          series: denseTwo(),
          startDay: chartToday - 365,
          endDay: chartToday,
        );
      });

      testWidgets('a monthly line with an empty month and three later, '
          '${cell.label}', (tester) async {
        final held = [
          for (var m = 0; m < 16; m++)
            if (m != 6) dayOf(2025, 12 + m),
        ];
        await shootBars(
          tester,
          cell,
          'series_plot_line_months',
          series: [
            SeriesPlotSeries(
              data: chartSeriesOf(
                held,
                amounts(held.length, seed: 6, low: 88, high: 96),
                laterFrom: held.length - 3,
              ),
              name: 'Weight',
              goal: 90,
            ),
          ],
          startDay: held.first,
          endDay: dayOf(2027, 3, 31),
          kind: ChartKind.line,
          bucket: ChartBucket.month,
        );
      });

      testWidgets('monthly bars under a goal and a reference line, '
          '${cell.label}', (tester) async {
        await shootBars(
          tester,
          cell,
          'series_plot_bars_lines',
          series: [
            SeriesPlotSeries(
              data: chartSeriesOf(
                months,
                amounts(months.length, low: 800, high: 1500),
                laterFrom: 13,
              ),
              name: 'Spending',
              goal: 1200,
            ),
          ],
          startDay: months.first,
          endDay: dayOf(2027, 2, 28),
          bucket: ChartBucket.month,
          references: const [SeriesPlotReference(value: 700, name: 'Rent')],
        );
      });

      testWidgets('monthly bars on both sides of zero over a goal and a '
          'reference line below it, ${cell.label}', (tester) async {
        await shootBars(
          tester,
          cell,
          'series_plot_bars_signed',
          series: [
            SeriesPlotSeries(
              data: chartSeriesOf(
                months,
                amounts(months.length, low: -900, high: 700),
                laterFrom: 13,
              ),
              name: 'Balance',
              goal: -150,
            ),
          ],
          startDay: months.first,
          endDay: dayOf(2027, 2, 28),
          bucket: ChartBucket.month,
          references: const [SeriesPlotReference(value: -600, name: 'Limit')],
        );
      });

      testWidgets('one bar, ${cell.label}', (tester) async {
        await shootBars(
          tester,
          cell,
          'series_plot_bars_one',
          series: [
            SeriesPlotSeries(
              data: chartSeriesOf([dayOf(2026, 12)], [1184]),
              name: 'Spending',
            ),
          ],
          startDay: dayOf(2026, 12),
          endDay: dayOf(2026, 12, 31),
          bucket: ChartBucket.month,
        );
      });
    }
  });
}
