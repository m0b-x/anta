import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/charts/series_plot_geometry.dart';
import 'package:anta/widgets/charts/series_plot_words.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/series_plot_robot.dart';

/// The line's suites read a line's marks: every geometry they build is one.
extension on SeriesPlotGeometry {
  List<SeriesPlotLine> get lines => marks.cast<SeriesPlotLine>();
}

/// The plot's geometry, built without a pump (`plot.md` §3, §10): the axis
/// fit, the gaps, the dots, the decimation that bounds the vertices, the
/// window found by search, and the date row's ladder.
void main() {
  /// A plot width where one day is one logical pixel between the insets.
  const insets = ChartMetrics.plotInsetStart + ChartMetrics.plotInsetEnd;

  SeriesPlotGeometry geometryOf(
    List<SeriesPlotSeries> series, {
    required int startDay,
    int? endDay,
    double width = 256.7,
    bool average = true,
  }) {
    final end = endDay ?? chartToday;
    final fit = SeriesAxisFit.of(
      series,
      startDay: startDay,
      endDay: end,
      average: average,
    );
    return SeriesPlotGeometry.build(
      ChartKind.line,
      series: series,
      fit: fit,
      startDay: startDay,
      endDay: end,
      size: Size(width, ChartMetrics.plotHeight),
      average: average,
    );
  }

  SeriesPlotSeries plain(List<int> days, List<double> values, {double? goal}) =>
      SeriesPlotSeries(data: chartSeriesOf(days, values), goal: goal);

  int bridgesOf(SeriesPlotLine line) => line.bridgeEnds.length ~/ 4;

  List<double> xsOf(Float32List pairs) => [
    for (var i = 0; i < pairs.length; i += 2) pairs[i],
  ];

  List<double> ysOf(Float32List pairs) => [
    for (var i = 1; i < pairs.length; i += 2) pairs[i],
  ];

  /// A year of values whose low is 92.5 and whose high is 96.7.
  SeriesPlotSeries year({double? goal}) {
    final days = [for (var d = 365; d >= 0; d--) chartToday - d];
    final values = [
      for (var i = 0; i < days.length; i++)
        i == 10
            ? 96.7
            : i == days.length - 1
            ? 92.5
            : 95.0 - 2 * i / days.length,
    ];
    return plain(days, values, goal: goal);
  }

  group('the axis fit (§3)', () {
    test('a year from 96.7 to 92.5 with goal 90: lines at 92, 94, 96 and '
        'the goal in reach, with no line of its own at 90', () {
      final fit = SeriesAxisFit.of(
        [year(goal: 90)],
        startDay: chartToday - 365,
        endDay: chartToday,
        average: false,
      );
      expect(fit.goals, [SeriesGoalPlace.inReach]);
      expect(fit.ticks, <double>[92, 94, 96]);
      expect(fit.lo, lessThan(90));
    });

    test('the same year with goal 75 keeps the same three lines, which '
        'takes the widening to a third', () {
      final fit = SeriesAxisFit.of(
        [year(goal: 75)],
        startDay: chartToday - 365,
        endDay: chartToday,
        average: false,
      );
      expect(fit.goals, [SeriesGoalPlace.below]);
      expect(fit.ticks, <double>[92, 94, 96]);
      expect(fit.lo, greaterThan(91));
    });

    test('its last month gives 92.5, 93, 93.5 and leaves goal 90 below', () {
      final days = [for (var d = 30; d >= 0; d--) chartToday - d];
      final values = [
        for (var i = 0; i < days.length; i++) 93.5 - i / (days.length - 1),
      ];
      final fit = SeriesAxisFit.of(
        [plain(days, values, goal: 90)],
        startDay: chartToday - 30,
        endDay: chartToday,
        average: false,
      );
      expect(fit.ticks, <double>[92.5, 93, 93.5]);
      expect(fit.goals, [SeriesGoalPlace.below]);
    });

    test('a goal above the reach is above and changes nothing', () {
      final without = SeriesAxisFit.of(
        [year()],
        startDay: chartToday - 365,
        endDay: chartToday,
        average: false,
      );
      final fit = SeriesAxisFit.of(
        [year(goal: 120)],
        startDay: chartToday - 365,
        endDay: chartToday,
        average: false,
      );
      expect(fit.goals, [SeriesGoalPlace.above]);
      expect(fit.ticks, without.ticks);
      expect(fit.hi, without.hi);
    });

    test('one value has three lines around it', () {
      final fit = SeriesAxisFit.of(
        [
          plain([chartToday - 3], [92.5]),
        ],
        startDay: chartToday - 90,
        endDay: chartToday,
        average: true,
      );
      expect(fit.ticks.length, 3);
      expect(fit.lo, lessThan(92.5));
      expect(fit.hi, greaterThan(92.5));
    });

    test('one value near zero stands over no line below zero', () {
      for (final value in [0.0, 0.1, 0.3]) {
        final fit = SeriesAxisFit.of(
          [
            plain([chartToday - 3], [value]),
          ],
          startDay: chartToday - 90,
          endDay: chartToday,
          average: true,
        );
        expect(fit.lo, 0, reason: '$value');
        expect(fit.ticks.first, 0, reason: '$value');
        expect(fit.ticks.length, inInclusiveRange(3, 4), reason: '$value');
        expect(fit.hi, greaterThan(value), reason: '$value');
      }
    });

    test('values from zero up widen upward, never to a line below zero', () {
      final fit = SeriesAxisFit.of(
        [
          plain(
            [chartToday - 3, chartToday - 2, chartToday - 1, chartToday],
            [0, 1, 0, 1],
          ),
        ],
        startDay: chartToday - 30,
        endDay: chartToday,
        average: false,
      );
      expect(fit.lo, 0);
      expect(fit.ticks, <double>[0, 0.5, 1]);
    });

    test('a goal below zero in reach keeps the axis under it', () {
      final fit = SeriesAxisFit.of(
        [
          plain([chartToday - 1, chartToday], [0.2, 2], goal: -0.5),
        ],
        startDay: chartToday - 30,
        endDay: chartToday,
        average: false,
      );
      expect(fit.goals, [SeriesGoalPlace.inReach]);
      expect(fit.lo, lessThan(-0.5));
    });

    group('below zero (EA)', () {
      SeriesAxisFit fitOf(
        List<double> values, {
        double? goal,
        bool fromZero = false,
      }) => SeriesAxisFit.of(
        [
          plain(
            [for (var d = 0; d < values.length; d++) d],
            values,
            goal: goal,
          ),
        ],
        startDay: 0,
        endDay: 9,
        average: false,
        fromZero: fromZero,
      );

      test('values all below zero mirror the same ones above it: the axis '
          'stops at zero at the top', () {
        for (final values in [
          [0.1],
          [0.1, 1.5],
          [0.2, 9.0],
          [0.0, 5.0],
        ]) {
          final above = fitOf(values);
          final below = fitOf([for (final v in values) -v]);
          expect(above.lo, 0, reason: '$values');
          expect(below.hi, 0, reason: '$values');
          expect(below.lo, closeTo(-above.hi, 1e-9), reason: '$values');
          expect(below.ticks, [
            for (final t in above.ticks.reversed) closeTo(-t, 1e-9),
          ], reason: '$values');
        }
      });

      test('values far below zero stay as far from it as they were', () {
        final fit = fitOf([-92.5, -90]);
        expect(fit.hi, lessThan(-85));
        expect(fit.ticks.length, greaterThanOrEqualTo(3));
      });

      test('a goal above zero in reach takes the axis over it', () {
        final fit = fitOf([-3, -1], goal: 0.5);
        expect(fit.goals, [SeriesGoalPlace.inReach]);
        expect(fit.hi, greaterThan(0.5));
      });

      test('a goal below zero in reach of values below it is on the axis', () {
        final fit = fitOf([-3, -1], goal: -4);
        expect(fit.goals, [SeriesGoalPlace.inReach]);
        expect(fit.lo, lessThan(-4));
        expect(fit.hi, inInclusiveRange(-1, 0));
        final geometry = geometryOf(
          [
            plain([0, 1], [-3, -1], goal: -4),
          ],
          startDay: 0,
          endDay: 9,
        );
        expect(
          geometry.lines.single.goalY,
          closeTo(geometry.yOf(-4), 1),
          reason: 'and its dashed line is drawn',
        );
      });

      test('values on both sides keep zero a line', () {
        for (final values in [
          [-3.0, 5.0],
          [-0.1, 92.5],
          [-1184.0, 20.0],
        ]) {
          for (final fromZero in [false, true]) {
            final fit = fitOf(values, fromZero: fromZero);
            expect(fit.ticks, contains(0), reason: '$values');
            expect(fit.lo, lessThan(values.first), reason: '$values');
            expect(fit.hi, greaterThan(values.last), reason: '$values');
          }
        }
      });

      /// Expects [below] to be [above] turned over, to the last bit, and
      /// no zero of it to be a −0, which would print a sign.
      void expectMirror(
        SeriesAxisFit below,
        SeriesAxisFit above,
        String reason,
      ) {
        List<SeriesGoalPlace> turned(List<SeriesGoalPlace> places) => [
          for (final place in places)
            switch (place) {
              SeriesGoalPlace.below => SeriesGoalPlace.above,
              SeriesGoalPlace.above => SeriesGoalPlace.below,
              SeriesGoalPlace.none || SeriesGoalPlace.inReach => place,
            },
        ];
        expect((below.lo, below.hi), (-above.hi, -above.lo), reason: reason);
        expect(below.ticks, [
          for (final tick in above.ticks.reversed) -tick,
        ], reason: reason);
        expect(below.goals, turned(above.goals), reason: reason);
        expect(below.references, turned(above.references), reason: reason);
        for (final one in [below.lo, below.hi, ...below.ticks]) {
          expect(one == 0 && one.isNegative, isFalse, reason: '−0: $reason');
        }
      }

      test('a tie between the two sides widens away from zero, as above '
          'it', () {
        expect(fitOf([0.5, 2.5]).ticks, <double>[1, 2, 3]);
        expect(fitOf([-0.5, -2.5]).ticks, <double>[-3, -2, -1]);
        for (final values in [
          [0.5, 2.5],
          [3.0, 7.0],
        ]) {
          expectMirror(
            fitOf([for (final v in values) -v]),
            fitOf(values),
            '$values',
          );
        }
      });

      test('the fit of any values with none above zero is the mirror of the '
          'negated values\' own', () {
        final random = math.Random(18);
        var reached = 0;
        for (var round = 0; round < 600; round++) {
          // A coarse grid of numbers meets itself: ties, values on a
          // gridline, levels on a value. A third of the rounds is off it.
          final unit = const [0.05, 0.5, 1.0, 25.0][random.nextInt(4)];
          double amount(int most) => round % 3 == 0
              ? random.nextDouble() * most * unit
              : random.nextInt(most + 1) * unit;
          final offset = random.nextBool() ? 0.0 : amount(200);
          final values = [
            for (var i = random.nextInt(5); i >= 0; i--) offset + amount(20),
          ];
          // All zero has no side of its own: the next test's.
          if (values.every((v) => v == 0)) continue;
          double level() => offset + amount(60) - 20 * unit;
          final goals = [
            for (var i = 0; i < 2; i++) random.nextBool() ? level() : null,
          ];
          final lines = [for (var i = random.nextInt(4); i > 0; i--) level()];
          final average = random.nextBool();
          final fromZero = random.nextBool();
          SeriesAxisFit fit(int sign) => SeriesAxisFit.of(
            [
              for (final goal in goals)
                plain(
                  [for (var d = 0; d < values.length; d++) d],
                  [for (final v in values) sign * v],
                  goal: goal == null ? null : sign * goal,
                ),
            ],
            startDay: 0,
            endDay: 9,
            average: average,
            references: [
              for (final line in lines) SeriesPlotReference(value: sign * line),
            ],
            fromZero: fromZero,
          );
          final above = fit(1);
          reached += [
            ...above.goals,
            ...above.references,
          ].where((place) => place == SeriesGoalPlace.inReach).length;
          expectMirror(
            fit(-1),
            above,
            '$values, goals $goals, lines $lines, average $average, '
            'from zero $fromZero',
          );
        }
        expect(reached, greaterThan(300), reason: 'the levels are tried');
      });

      test('values all zero take the side of the level farthest from zero', () {
        for (final level in [0.3, 0.5, 1.0]) {
          final above = fitOf([0, 0], goal: level);
          expect(above.lo, 0);
          expect(above.hi, greaterThan(level));
          expectMirror(fitOf([0, 0], goal: -level), above, '$level');
        }
      });

      test('values all zero keep a span, zero at its foot', () {
        for (final values in [
          [0.0],
          [0.0, 0.0],
          [-0.0, 0.0],
        ]) {
          for (final fromZero in [false, true]) {
            final fit = fitOf(values, fromZero: fromZero);
            expect(fit.lo, 0);
            expect(fit.hi, greaterThan(0));
            expect(fit.ticks.length, greaterThanOrEqualTo(3));
          }
        }
      });
    });

    test('values a hundredth apart or less get lines a hundredth apart, each '
        'printing its own number', () {
      for (final values in [
        [92.5, 92.51],
        [92.501, 92.504],
        [0.02, 0.07],
      ]) {
        final fit = SeriesAxisFit.of(
          [
            plain([chartToday - 1, chartToday], values),
          ],
          startDay: chartToday - 30,
          endDay: chartToday,
          average: false,
        );
        final printed = [
          for (final tick in fit.ticks)
            tick.toStringAsFixed(ChartMetrics.valueDecimals),
        ];
        expect(fit.ticks.length, inInclusiveRange(3, 4), reason: '$values');
        expect(printed.toSet().length, printed.length, reason: '$printed');
        for (final tick in fit.ticks) {
          expect(
            (tick * 100 - (tick * 100).roundToDouble()).abs(),
            lessThan(1e-6),
            reason: '$tick of $values',
          );
        }
      }
    });

    test('a range without values is empty', () {
      final fit = SeriesAxisFit.of(
        [
          plain([chartToday - 100], [92.5]),
        ],
        startDay: chartToday - 30,
        endDay: chartToday,
        average: true,
      );
      expect(fit.isEmpty, isTrue);
    });
  });

  group('the gap rule (L4)', () {
    SeriesPlotLine daily({required int hole, int? start}) {
      final days = [
        for (var d = 0; d < 15; d++) d,
        for (var d = 14 + hole; d < 14 + hole + 15; d++) d,
      ];
      final s = plain(days, [for (final _ in days) 90.0]);
      return geometryOf(
        [s],
        startDay: start ?? 0,
        endDay: days.last,
        width: 300,
      ).lines.single;
    }

    test('a daily series splits at 8 days and not at 7', () {
      expect(bridgesOf(daily(hole: 8)), 1);
      expect(bridgesOf(daily(hole: 7)), 0);
    });

    test('a weekly one (median 7) splits at 22 and not at 21', () {
      SeriesPlotLine weekly(int hole) {
        final days = [
          for (var d = 0; d <= 140; d += 7) d,
          for (var d = 140 + hole; d <= 140 + hole + 140; d += 7) d,
        ];
        final s = plain(days, [for (final _ in days) 90.0]);
        expect(seriesGapSpacing(s.data), 21);
        return geometryOf(
          [s],
          startDay: 0,
          endDay: days.last,
          width: 300,
        ).lines.single;
      }

      expect(bridgesOf(weekly(22)), 1);
      expect(bridgesOf(weekly(21)), 0);
    });

    test('a spacing narrower than gapMinWidth stays joined', () {
      // Ten years of daily values on a 257 dp plot: a ten-day hole is under
      // a pixel wide.
      final days = <int>[
        for (var d = 0; d < 3650; d++)
          if (d < 1000 || d >= 1010) d,
      ];
      final s = plain(days, [for (final _ in days) 90.0]);
      final line = geometryOf([s], startDay: 0, endDay: days.last).lines.single;
      expect(bridgesOf(line), 0);
    });

    test('the same stretch splits the same way in 1M and in All', () {
      final days = <int>[
        for (var d = 365; d >= 0; d--)
          if (d < 12 || d > 19) chartToday - d,
      ];
      final s = plain(days, [for (final _ in days) 90.0]);
      final month = geometryOf([s], startDay: chartToday - 30).lines.single;
      final all = geometryOf([s], startDay: days.first).lines.single;
      expect(bridgesOf(month), 1);
      expect(bridgesOf(all), 1);
    });

    test('the median of an even count is the mean of the middle two', () {
      // Differences 1, 3, 5, 4: the median is 3.5, the spacing 10.5.
      final data = chartSeriesOf([0, 1, 4, 9, 13], [1, 2, 3, 4, 5]);
      expect(seriesGapSpacing(data), 10.5);
      expect(seriesGapSpacing(chartSeriesOf([5], [1])), ChartMetrics.gapDays);
    });

    test('a year of daily values with three trips keeps three bridges', () {
      final line = geometryOf([
        SeriesPlotSeries(data: weightYear(), goal: 90),
      ], startDay: chartToday - 365).lines.single;
      expect(bridgesOf(line), 3);
      expect(line.latest, isNotNull);
    });

    test('a lone day between two gaps is a dot, not a vertex', () {
      final days = [
        for (var d = 0; d < 10; d++) d,
        30,
        for (var d = 50; d < 60; d++) d,
      ];
      final geometry = geometryOf(
        [
          plain(days, [for (final _ in days) 90.0]),
        ],
        startDay: 0,
        endDay: 59,
        width: 300,
      );
      final line = geometry.lines.single;
      expect(bridgesOf(line), 2);
      expect(xsOf(line.dots), contains(closeTo(geometry.xOf(30), 1e-3)));
      expect(
        xsOf(line.measuredVertices),
        isNot(contains(closeTo(geometry.xOf(30), 1e-3))),
      );
    });
  });

  group('the dots (L2)', () {
    // One day is one logical pixel.
    SeriesPlotLine pair(int apart, {bool average = true}) => geometryOf(
      [
        plain([0, apart], [90, 91]),
      ],
      startDay: 0,
      endDay: 100,
      width: 100 + insets,
      average: average,
    ).lines.single;

    test('days 5 dp apart are joined; 6 and 7 dp apart are dots', () {
      expect(pair(5).dots, isEmpty);
      expect(pair(5).measuredVertices.length, 4);
      expect(pair(6).dots.length, 4);
      expect(pair(7).dots.length, 4);
    });

    test('the line joins the dots, which sit on its vertices, with the trend '
        'on and off', () {
      for (final average in [true, false]) {
        final line = pair(7, average: average);
        expect(line.measuredVertices.length, 4, reason: '$average');
        expect(line.dots, line.measuredVertices, reason: '$average');
      }
    });
  });

  group('decimation (§4.7 rule 2)', () {
    final tenYears = [for (var d = 0; d < 3650; d++) d];
    const spikeAt = 1800;
    const dipAt = 2400;
    final values = [
      for (final d in tenYears)
        d == spikeAt
            ? 100.0
            : d == dipAt
            ? 80.0
            : 90.0 + (d % 3) * 0.1,
    ];
    final s = plain(tenYears, values);

    void expectBound(Float32List vertices) {
      final perColumn = <int, int>{};
      for (final x in xsOf(vertices)) {
        perColumn.update(x.floor(), (n) => n + 1, ifAbsent: () => 1);
      }
      expect(perColumn.values.every((n) => n <= 4), isTrue);
      expect(vertices.length ~/ 2, lessThanOrEqualTo(4 * 257));
    }

    for (final average in [true, false]) {
      test('ten years stay under four vertices a column on both paths, '
          'average ${average ? 'on' : 'off'}', () {
        final line = geometryOf(
          [s],
          startDay: 0,
          endDay: tenYears.last,
          average: average,
        ).lines.single;
        expectBound(line.measuredVertices);
        expectBound(line.averageVertices);
        expect(line.measuredVertices.length ~/ 2, lessThan(3650));
        expect(line.hasAverage, average);
        expect(line.dots, isEmpty);
      });
    }

    test('a spike and a dip survive (first, low, high, last a column)', () {
      for (final average in [true, false]) {
        final geometry = geometryOf(
          [s],
          startDay: 0,
          endDay: tenYears.last,
          average: average,
        );
        final measured = ysOf(geometry.lines.single.measuredVertices);
        expect(measured, contains(closeTo(geometry.yOf(100), 1e-3)));
        expect(measured, contains(closeTo(geometry.yOf(80), 1e-3)));
      }
    });

    test('a burst of 14 daily values inside a sparse run is bounded too', () {
      // Ten years, a value every 20 days: one run, about a value a column.
      final sparse = [for (var d = 0; d < 3650; d += 20) d];
      final probe = geometryOf(
        [
          plain(sparse, [for (final _ in sparse) 90.0]),
        ],
        startDay: 0,
        endDay: 3649,
      );
      var burstStart = 1801;
      while (probe.xOf(burstStart).floor() !=
          probe.xOf(burstStart + 13).floor()) {
        burstStart++;
      }
      final burst = [for (var d = burstStart; d < burstStart + 14; d++) d];
      final days = {...sparse, ...burst}.toList()..sort();
      final values = [
        for (final d in days)
          d == burstStart + 6
              ? 99.0
              : burst.contains(d)
              ? 90.0 + (d % 2) * 0.5
              : 90.0,
      ];
      for (final average in [true, false]) {
        final geometry = geometryOf(
          [plain(days, values)],
          startDay: 0,
          endDay: 3649,
          average: average,
        );
        final line = geometry.lines.single;
        expect(bridgesOf(line), 0);
        expectBound(line.measuredVertices);
        expectBound(line.averageVertices);
        expect(
          ysOf(line.measuredVertices),
          contains(closeTo(geometry.yOf(99), 1e-3)),
        );
      }
    });
  });

  group('the window is two binary searches (§4.7 rule 3)', () {
    test('a range of a long series holds exactly its days', () {
      final days = [for (var d = 3650; d >= 0; d--) chartToday - d];
      final s = plain(days, [for (final _ in days) 90.0]);
      final from = chartToday - 30;
      final fit = SeriesAxisFit.of(
        [s],
        startDay: from,
        endDay: chartToday,
        average: false,
      );
      final (first, end) = fit.windows.single;
      expect(s.data.days[first], from);
      expect(s.data.days[end - 1], chartToday);
      expect(end - first, 31);
      final line = geometryOf([s], startDay: from, average: false).lines.single;
      expect(line.measuredVertices.length ~/ 2, 31);
    });

    test('the lower bound answers the first day at or after', () {
      final days = Int32List.fromList([2, 4, 4 + 2, 10]);
      expect(chartDayLowerBound(days, 0), 0);
      expect(chartDayLowerBound(days, 4), 1);
      expect(chartDayLowerBound(days, 5), 2);
      expect(chartDayLowerBound(days, 10), 3);
      expect(chartDayLowerBound(days, 11), 4);
    });
  });

  test('the nearest day jumps a gap at its midpoint', () {
    final days = [
      for (var d = 0; d < 10; d++) d,
      for (var d = 40; d < 50; d++) d,
    ];
    final geometry = geometryOf(
      [
        plain(days, [for (final _ in days) 90.0]),
      ],
      startDay: 0,
      endDay: 49,
      width: 49 + insets,
    );
    // Day 9 and day 40: the midpoint is day 24.5.
    expect(geometry.dayNearest(geometry.xOf(20)), 9);
    expect(geometry.dayNearest(geometry.xOf(24)), 9);
    expect(geometry.dayNearest(geometry.xOf(25)), 40);
    expect(geometry.dayNearest(geometry.xOf(30)), 40);
  });

  group('edges', () {
    final ten = [for (var d = 0; d < 10; d++) d];

    void expectFinite(SeriesPlotGeometry geometry) {
      expect(geometry.fit.lo.isFinite && geometry.fit.hi.isFinite, isTrue);
      expect(geometry.fit.ticks.every((t) => t.isFinite), isTrue);
      for (final line in geometry.lines) {
        for (final list in [
          line.measuredVertices,
          line.averageVertices,
          line.dots,
          line.bridgeEnds,
        ]) {
          expect(list.every((v) => v.isFinite), isTrue);
        }
      }
    }

    test('NaN is no value: no vertex, no dot, no day for the cursor', () {
      final values = [
        for (final d in ten) d == 3 || d == 6 ? double.nan : 90.0 + d,
      ];
      final geometry = geometryOf(
        [plain(ten, values)],
        startDay: 0,
        endDay: 9,
        width: 300,
      );
      expectFinite(geometry);
      final line = geometry.lines.single;
      expect(line.days, [0, 1, 2, 4, 5, 7, 8, 9]);
      expect(geometry.dayNearest(geometry.xOf(3)), anyOf(2, 4));
      expect(line.latest, Offset(geometry.xOf(9), geometry.yOf(99)));
    });

    test('±Infinity is no value: the fit is the finite values\' own', () {
      final values = [
        for (final d in ten)
          d == 2
              ? double.infinity
              : d == 9
              ? double.negativeInfinity
              : 90.0 + d,
      ];
      final finite = [
        for (var i = 0; i < ten.length; i++)
          if (values[i].isFinite) i,
      ];
      SeriesAxisFit fitOf(List<int> days, List<double> values) =>
          SeriesAxisFit.of(
            [plain(days, values)],
            startDay: 0,
            endDay: 9,
            average: false,
          );
      final fit = fitOf(ten, values);
      final alone = fitOf(finite, [for (final i in finite) values[i]]);
      expect(fit.ticks, alone.ticks);
      expect(fit.lo, alone.lo);
      expect(fit.hi, alone.hi);
      final geometry = geometryOf(
        [plain(ten, values)],
        startDay: 0,
        endDay: 9,
        width: 300,
      );
      expectFinite(geometry);
      expect(geometry.lines.single.days, finite);
      expect(geometry.lines.single.latest!.dx, geometry.xOf(8));
    });

    test('a range of only non-finite values is empty', () {
      final geometry = geometryOf(
        [
          plain([0, 1], [double.nan, double.infinity]),
        ],
        startDay: 0,
        endDay: 9,
      );
      expect(geometry.fit.isEmpty, isTrue);
      expect(geometry.lines, isEmpty);
      expect(geometry.dayNearest(100), isNull);
    });

    test('a non-finite goal is no goal', () {
      for (final goal in [double.nan, double.infinity]) {
        final s = plain(ten, [for (final d in ten) 90.0 + d], goal: goal);
        expect(s.goal, isNull);
        final fit = SeriesAxisFit.of(
          [s],
          startDay: 0,
          endDay: 9,
          average: false,
        );
        expect(fit.goals, [SeriesGoalPlace.none]);
      }
    });

    test('values a double\'s span apart fall back to the zero-span rule', () {
      final geometry = geometryOf(
        [
          plain([0, 1], [-1e308, 1e308]),
        ],
        startDay: 0,
        endDay: 9,
      );
      expect(geometry.fit.isEmpty, isFalse);
      expect(geometry.fit.lo, lessThan(1e308));
      expect(geometry.fit.hi, greaterThan(1e308));
      expectFinite(geometry);
    });

    test('negative values fit like positive ones', () {
      final fit = SeriesAxisFit.of(
        [
          plain([0, 1, 2], [-5, -3, -1], goal: -6),
        ],
        startDay: 0,
        endDay: 9,
        average: false,
      );
      expect(fit.goals, [SeriesGoalPlace.inReach]);
      expect(fit.lo, lessThan(-6));
      expect(fit.hi, greaterThan(-1));
      expect(fit.ticks.length, greaterThanOrEqualTo(2));
      expect(fit.ticks.every((t) => t > fit.lo && t < fit.hi), isTrue);
    });

    test('float noise is not a span', () {
      SeriesAxisFit fitOf(List<double> values) => SeriesAxisFit.of(
        [
          plain([for (var d = 0; d < values.length; d++) d], values),
        ],
        startDay: 0,
        endDay: 9,
        average: false,
      );
      final noisy = fitOf([0.1 + 0.2, 0.3]);
      final flat = fitOf([0.3]);
      expect(noisy.ticks, flat.ticks);
      expect(noisy.ticks, <double>[0, 0.25, 0.5, 0.75]);
      expect(noisy.hi - noisy.lo, closeTo(flat.hi - flat.lo, 1e-12));
    });

    test('a range of one day puts its value at the trailing end', () {
      final geometry = geometryOf(
        [
          plain([5], [92.5]),
        ],
        startDay: 5,
        endDay: 5,
      );
      expectFinite(geometry);
      final line = geometry.lines.single;
      expect(line.days, [5]);
      expect(line.dots.length, 2);
      expect(line.dots[0], closeTo(geometry.xOf(5), 1e-3));
      expect(geometry.dayNearest(0), 5);
      expect(geometry.dayNearest(256.7), 5);
    });

    test('several series, one empty in the range, draw the other', () {
      final geometry = geometryOf(
        [
          plain(ten, [for (final d in ten) 90.0 + d]),
          plain([50], [70]),
        ],
        startDay: 0,
        endDay: 9,
        width: 300,
      );
      expect(geometry.fit.ticks, isNotEmpty);
      expect(geometry.lines[0].days, ten);
      expect(geometry.lines[1].days, isEmpty);
      expect(geometry.lines[1].latest, isNull);
      expect(geometry.dayNearest(geometry.xOf(4)), 4);
    });

    test('a goal equal to a value is in reach and draws no gridline', () {
      final geometry = geometryOf(
        [
          plain([0, 1, 2], [90, 91, 92], goal: 90),
        ],
        startDay: 0,
        endDay: 9,
      );
      expect(geometry.fit.goals, [SeriesGoalPlace.inReach]);
      expect(geometry.fit.ticks, isNot(contains(90)));
      expect(geometry.fit.ticks.length, greaterThanOrEqualTo(2));
      expect(geometry.lines.single.goalY, closeTo(geometry.yOf(90), 1));
    });

    test('a goal exactly at the reach edge is in reach; past it is not', () {
      SeriesGoalPlace placeOf(double goal) => SeriesAxisFit.of(
        [
          plain([0, 1], [90, 92], goal: goal),
        ],
        startDay: 0,
        endDay: 9,
        average: false,
      ).goals.single;
      // The values span 2: a goal reaches one span past either end.
      expect(placeOf(88), SeriesGoalPlace.inReach);
      expect(placeOf(87.99), SeriesGoalPlace.below);
      expect(placeOf(94), SeriesGoalPlace.inReach);
      expect(placeOf(94.01), SeriesGoalPlace.above);
    });

    test('the nearest day at both ends of the range', () {
      final geometry = geometryOf(
        [
          plain([5, 6, 7, 8, 9], [90, 91, 92, 93, 94]),
        ],
        startDay: 0,
        endDay: 20,
        width: 300,
      );
      expect(geometry.dayNearest(0), 5);
      expect(geometry.dayNearest(geometry.xOf(0)), 5);
      expect(geometry.dayNearest(geometry.xOf(20)), 9);
      expect(geometry.dayNearest(300), 9);
    });
  });

  group('reference lines (§17.3)', () {
    final values = plain([0, 1, 2], [90, 91, 92]);

    List<SeriesPlotReference> at(List<double> levels) => [
      for (final level in levels) SeriesPlotReference(value: level),
    ];

    SeriesAxisFit fitOf(
      SeriesPlotSeries series,
      List<double> levels, {
      bool fromZero = false,
    }) => SeriesAxisFit.of(
      [series],
      startDay: 0,
      endDay: 9,
      average: false,
      references: at(levels),
      fromZero: fromZero,
    );

    SeriesPlotGeometry build(
      ChartKind kind,
      SeriesPlotSeries series,
      List<double> levels,
    ) => SeriesPlotGeometry.build(
      kind,
      series: [series],
      fit: fitOf(
        series,
        levels,
        fromZero: SeriesPlotGeometry.fitsFromZero(kind),
      ),
      startDay: 0,
      endDay: 9,
      size: const Size(256, ChartMetrics.plotHeight),
      average: false,
      references: at(levels),
    );

    test('one in reach stretches the axis as a goal at its number does', () {
      for (final level in [88.0, 93.5, 94.0]) {
        final fit = fitOf(values, [level]);
        final goal = fitOf(plain([0, 1, 2], [90, 91, 92], goal: level), []);
        expect(fit.references, [SeriesGoalPlace.inReach], reason: '$level');
        expect(fit.goals, [SeriesGoalPlace.none]);
        expect((fit.lo, fit.hi), (goal.lo, goal.hi), reason: '$level');
        expect(fit.ticks, goal.ticks, reason: '$level');
      }
    });

    test('one out of reach changes nothing on the plot', () {
      final series = plain([0, 1, 2], [90, 91, 92], goal: 89);
      final without = build(ChartKind.line, series, []);
      final far = build(ChartKind.line, series, [87.99, 94.01]);
      expect(far.fit.references, [
        SeriesGoalPlace.below,
        SeriesGoalPlace.above,
      ]);
      expect((far.fit.lo, far.fit.hi), (without.fit.lo, without.fit.hi));
      expect(far.fit.ticks, without.fit.ticks);
      expect(far.fit.goals, without.fit.goals);
      expect(far.gridYs, without.gridYs);
      expect(far.lines.single.goalY, without.lines.single.goalY);
      expect(
        far.lines.single.measuredVertices,
        without.lines.single.measuredVertices,
      );
      expect(far.referencePath, isNull);
      expect(far.referenceYs, [null, null]);
      expect(without.referencePath, isNull);
      expect(without.referenceYs, isEmpty);
    });

    test('a line in reach brings no other in, and neither does a goal', () {
      expect(fitOf(values, [94, 96]).references, [
        SeriesGoalPlace.inReach,
        SeriesGoalPlace.above,
      ]);
      expect(fitOf(values, [96, 94]).references, [
        SeriesGoalPlace.above,
        SeriesGoalPlace.inReach,
      ]);
      final goal = fitOf(plain([0, 1, 2], [90, 91, 92], goal: 94), [96]);
      expect(goal.references, [SeriesGoalPlace.above]);
      final far = fitOf(plain([0, 1, 2], [90, 91, 92], goal: 96), [94]);
      expect(far.goals, [SeriesGoalPlace.above]);
    });

    test('a gridline at a line\'s value is left out', () {
      final without = fitOf(values, []);
      expect(without.ticks, contains(91));
      final fit = fitOf(values, [91]);
      expect(fit.ticks, [
        for (final tick in without.ticks)
          if (tick != 91) tick,
      ]);
    });

    test('a line on every gridline leaves none, and the plot still draws', () {
      final ticks = fitOf(values, []).ticks;
      final fit = fitOf(values, ticks);
      expect(fit.ticks, isEmpty);
      expect(fit.isEmpty, isFalse);
      final geometry = build(ChartKind.line, values, ticks);
      expect(geometry.lines.single.days, [0, 1, 2]);
      expect(geometry.referenceYs, everyElement(isNotNull));
    });

    test('goals on every gridline leave none either, and the plot still '
        'draws', () {
      final ticks = fitOf(values, []).ticks;
      final fit = SeriesAxisFit.of(
        [
          for (final tick in ticks) plain([0, 1, 2], [90, 91, 92], goal: tick),
        ],
        startDay: 0,
        endDay: 9,
        average: false,
      );
      expect(fit.goals, everyElement(SeriesGoalPlace.inReach));
      expect(fit.ticks, isEmpty);
      expect(fit.isEmpty, isFalse);
    });

    test('one at no finite number is no line: the axis is the one without '
        'it', () {
      final without = fitOf(values, [93]);
      for (final level in [double.nan, double.infinity, -double.infinity]) {
        final fit = fitOf(values, [level, 93]);
        expect(fit.references, [SeriesGoalPlace.none, SeriesGoalPlace.inReach]);
        expect((fit.lo, fit.hi), (without.lo, without.hi), reason: '$level');
        expect(fit.ticks, without.ticks, reason: '$level');
        final geometry = build(ChartKind.line, values, [level]);
        expect(geometry.referencePath, isNull);
        expect(geometry.lines.single.days, [0, 1, 2]);
      }
    });

    test('each stands on its number, snapped as a goal is', () {
      final geometry = build(
        ChartKind.line,
        plain([0, 1, 2], [90, 91, 92], goal: 91.3),
        [91.3, 120, 90.4],
      );
      final [same, far, other] = geometry.referenceYs;
      expect(same, geometry.lines.single.goalY);
      expect(far, isNull);
      expect(other, closeTo(geometry.yOf(90.4), 0.5));
      final bounds = geometry.referencePath!.getBounds();
      expect(bounds.top, closeTo(same!, 1e-3));
      expect(bounds.bottom, closeTo(other!, 1e-3));
      expect(bounds.left, 0);
      expect(geometry.referencesOverMarks, isFalse);
    });

    test('bars stand on zero over a line below it', () {
      final bars = plain([0, 1, 2], [10, 25, 40]);
      final geometry = build(ChartKind.bar, bars, [-5]);
      expect(geometry.fit.references, [SeriesGoalPlace.inReach]);
      expect(geometry.fit.lo, lessThan(-5));
      final zero = geometry.baseline!.getBounds().center.dy;
      expect(geometry.referenceYs.single, greaterThan(zero));
      expect(
        geometry.referenceYs.single,
        lessThan(ChartMetrics.plotHeight - ChartMetrics.plotInsetBottom),
      );
      expect(geometry.referencesOverMarks, isTrue);
      expect(build(ChartKind.bar, bars, []).fit.lo, 0);
    });

    test('bars all below zero hang from zero under a line above it', () {
      final bars = plain([0, 1, 2], [-40, -25, -10]);
      expect(build(ChartKind.bar, bars, []).fit.hi, 0);
      final geometry = build(ChartKind.bar, bars, [5]);
      expect(geometry.fit.references, [SeriesGoalPlace.inReach]);
      expect(geometry.fit.hi, greaterThan(5));
      final zero = geometry.baseline!.getBounds().center.dy;
      expect(zero, greaterThan(ChartMetrics.plotInsetTop));
      expect(geometry.referenceYs.single, lessThan(zero));
      expect(
        geometry.referenceYs.single,
        greaterThan(ChartMetrics.plotInsetTop),
      );
      final rects = (geometry.marks.single as SeriesPlotBars).barRects;
      for (var at = 0; at < 3; at++) {
        expect(rects[at * 4 + 1], closeTo(zero, 1e-4));
        expect(rects[at * 4 + 3], greaterThan(zero));
      }
    });

    test('a range without a value places none', () {
      final geometry = build(ChartKind.line, plain([50], [90]), [90]);
      expect(geometry.fit.isEmpty, isTrue);
      expect(geometry.fit.references, [SeriesGoalPlace.none]);
      expect(geometry.referencePath, isNull);
    });
  });

  group('values after today (record §13.2)', () {
    /// [xs] as the geometry's `Float32List`s hold them.
    Matcher near(List<double> xs) =>
        orderedEquals([for (final x in xs) closeTo(x, 1e-3)]);

    final measuredDays = [for (var d = 20; d >= 0; d -= 2) chartToday - d];
    final measuredValues = [
      for (var i = 0; i < measuredDays.length; i++) 90.0 + i % 3,
    ];
    final alone = plain(measuredDays, measuredValues);
    final withLater = SeriesPlotSeries(
      data: chartSeriesOf(
        [...measuredDays, chartToday + 4, chartToday + 9],
        // Inside the measured values' span, so the axis is the same.
        [...measuredValues, 91.5, 90.5],
        laterFrom: measuredDays.length,
      ),
    );

    SeriesPlotGeometry around(SeriesPlotSeries s) =>
        geometryOf([s], startDay: chartToday - 20, endDay: chartToday + 10);

    test('the later line and rings exist only with later values', () {
      final none = around(alone).lines.single;
      expect(none.laterVertices, isEmpty);
      expect(none.laterDotCentres, isEmpty);

      final geometry = around(withLater);
      final line = geometry.lines.single;
      expect(
        xsOf(line.laterDotCentres),
        near([geometry.xOf(chartToday + 4), geometry.xOf(chartToday + 9)]),
      );
      expect(
        xsOf(line.laterVertices),
        near([
          geometry.xOf(chartToday),
          geometry.xOf(chartToday + 4),
          geometry.xOf(chartToday + 9),
        ]),
      );
    });

    test('the later line starts on the latest mark, the last measured value, '
        'and no measured path reaches past today', () {
      final geometry = around(withLater);
      final line = geometry.lines.single;
      final today = geometry.xOf(chartToday);
      expect(line.latest, Offset(today, geometry.yOf(measuredValues.last)));
      expect(line.laterVertices[0], closeTo(line.latest!.dx, 1e-3));
      expect(line.laterVertices[1], closeTo(line.latest!.dy, 1e-3));
      for (final x in [
        ...xsOf(line.measuredVertices),
        ...xsOf(line.averageVertices),
        ...xsOf(line.dots),
      ]) {
        expect(x, lessThanOrEqualTo(today + 1e-3));
      }
      expect(line.days, [...measuredDays, chartToday + 4, chartToday + 9]);
    });

    test('a window with only later values starts the line on its first one, '
        'with no latest mark', () {
      final s = SeriesPlotSeries(
        data: chartSeriesOf(
          [chartToday - 100, chartToday + 2, chartToday + 6],
          [90, 92, 91],
          laterFrom: 1,
        ),
      );
      final geometry = geometryOf(
        [s],
        startDay: chartToday - 10,
        endDay: chartToday + 10,
      );
      final line = geometry.lines.single;
      expect(line.latest, isNull);
      expect(line.measuredVertices, isEmpty);
      expect(line.hasAverage, isFalse);
      expect(line.lifted, isFalse);
      expect(
        xsOf(line.laterVertices),
        near([geometry.xOf(chartToday + 2), geometry.xOf(chartToday + 6)]),
      );
      expect(line.laterDotCentres.length, 4);
    });

    test('the measured part draws as it does without later values', () {
      final a = around(alone).lines.single;
      final b = around(withLater).lines.single;
      expect(b.measuredVertices, a.measuredVertices);
      expect(b.averageVertices, a.averageVertices);
      expect(b.dots, a.dots);
      expect(b.bridgeEnds, a.bridgeEnds);
      expect(b.latest, a.latest);
    });

    test('the fit counts a later value and never a later average', () {
      final data = ChartSeriesData(
        days: Int32List.fromList([chartToday - 1, chartToday, chartToday + 3]),
        values: Float64List.fromList([90, 91, 100]),
        average: Float64List.fromList([90, 90.5, 500]),
        laterFrom: 2,
      );
      final fit = SeriesAxisFit.of(
        [SeriesPlotSeries(data: data)],
        startDay: chartToday - 10,
        endDay: chartToday + 10,
        average: true,
      );
      expect(fit.hi, greaterThanOrEqualTo(100));
      expect(fit.hi, lessThan(500));
    });

    test('a later day closer than the spacing to a later neighbour has no '
        'ring', () {
      final s = SeriesPlotSeries(
        data: chartSeriesOf(
          [chartToday, chartToday + 1, chartToday + 2, chartToday + 8],
          [90, 91, 92, 93],
          laterFrom: 1,
        ),
      );
      // 48 days on 240.7 dp: about 5 dp a day.
      final geometry = geometryOf(
        [s],
        startDay: chartToday - 40,
        endDay: chartToday + 8,
      );
      final line = geometry.lines.single;
      expect(
        geometry.xOf(chartToday + 2) - geometry.xOf(chartToday + 1),
        lessThan(ChartMetrics.laterDotSpacing),
      );
      expect(xsOf(line.laterDotCentres), near([geometry.xOf(chartToday + 8)]));
    });

    test('the gap spacing is the measured days\' own', () {
      final measured = [chartToday - 4, chartToday - 2, chartToday];
      final later = [for (var k = 1; k <= 5; k++) chartToday + 30 * k];
      final withMany = chartSeriesOf(
        [...measured, ...later],
        [for (var i = 0; i < 8; i++) 90.0],
        laterFrom: measured.length,
      );
      expect(
        seriesGapSpacing(withMany),
        seriesGapSpacing(chartSeriesOf(measured, [90, 90, 90])),
      );
      expect(
        seriesGapSpacing(
          chartSeriesOf(
            [...measured, ...later],
            [for (var i = 0; i < 8; i++) 90.0],
          ),
        ),
        greaterThan(seriesGapSpacing(withMany)),
        reason: 'counted, the later days would widen it',
      );
    });

    test('ten years of later days keep four vertices a column at most', () {
      final days = [for (var d = 0; d <= 3650; d++) d];
      final values = [for (final d in days) 90.0 + (d % 5)];
      final s = SeriesPlotSeries(
        data: chartSeriesOf(days, values, laterFrom: 1),
      );
      final line = geometryOf([s], startDay: 0, endDay: days.last).lines.single;
      final perColumn = <int, int>{};
      for (final x in xsOf(line.laterVertices)) {
        perColumn.update(x.floor(), (n) => n + 1, ifAbsent: () => 1);
      }
      expect(perColumn.values.every((n) => n <= 4), isTrue);
      expect(line.laterVertices.length ~/ 2, lessThanOrEqualTo(4 * 257));
      expect(
        xsOf(line.laterDotCentres),
        near([
          geometryOf([s], startDay: 0, endDay: days.last).xOf(days.last),
        ]),
        reason: 'the last day alone keeps its ring',
      );
    });

    test('the later line is dashes, and nothing without later values', () {
      expect(around(alone).lines.single.later.computeMetrics(), isEmpty);
      final dashes = around(
        withLater,
      ).lines.single.later.computeMetrics().toList();
      expect(dashes.length, greaterThan(2));
      for (final dash in dashes.take(dashes.length - 1)) {
        expect(dash.length, closeTo(ChartMetrics.bridgeDash, 1e-3));
      }
    });

    test('a dash turns a vertex unbroken: one phase along the line', () {
      // A zigzag of later values: each vertex turns the line.
      final s = SeriesPlotSeries(
        data: chartSeriesOf(
          [chartToday, for (var k = 1; k <= 6; k++) chartToday + 3 * k],
          [90, 96, 90, 96, 90, 96, 90],
          laterFrom: 1,
        ),
      );
      final line = geometryOf(
        [s],
        startDay: chartToday - 20,
        endDay: chartToday + 18,
      ).lines.single;
      final dashes = line.later.computeMetrics().toList();
      var turned = 0;
      for (final dash in dashes.take(dashes.length - 1)) {
        expect(dash.length, closeTo(ChartMetrics.bridgeDash, 1e-3));
        final start = dash.getTangentForOffset(0)!.angle;
        final end = dash.getTangentForOffset(dash.length)!.angle;
        if ((start - end).abs() > 1e-3) turned++;
      }
      expect(turned, greaterThan(0), reason: 'some dash spans a vertex');
    });

    test('a single later value with no measured one in the window is a ring '
        'and no line', () {
      final s = SeriesPlotSeries(
        data: chartSeriesOf(
          [chartToday - 100, chartToday + 4],
          [90, 92],
          laterFrom: 1,
        ),
      );
      final geometry = geometryOf(
        [s],
        startDay: chartToday - 10,
        endDay: chartToday + 10,
      );
      final line = geometry.lines.single;
      expect(line.latest, isNull);
      expect(line.later.computeMetrics(), isEmpty);
      expect(xsOf(line.laterDotCentres), near([geometry.xOf(chartToday + 4)]));
    });

    test('two later values on one x, a segment of no length, lay out and end '
        'in a ring', () {
      final s = SeriesPlotSeries(
        data: chartSeriesOf(
          [chartToday + 1, chartToday + 2],
          [91, 91],
          laterFrom: 0,
        ),
      );
      // No room between the insets: every day stands on one x.
      final geometry = geometryOf(
        [s],
        startDay: chartToday - 10,
        endDay: chartToday + 10,
        width: insets,
      );
      final line = geometry.lines.single;
      expect(line.laterVertices, hasLength(4));
      expect(line.laterVertices[0], line.laterVertices[2]);
      expect(line.later.computeMetrics(), isEmpty);
      expect(line.laterDotCentres, hasLength(2));
    });

    test('the last later value of a dense run has a ring; no other does', () {
      final s = SeriesPlotSeries(
        data: chartSeriesOf(
          [for (var d = 0; d <= 30; d++) chartToday + d],
          [for (var d = 0; d <= 30; d++) 90.0 + d % 3],
          laterFrom: 1,
        ),
      );
      // 120 days on 240.7 dp: about 2 dp a day.
      final geometry = geometryOf(
        [s],
        startDay: chartToday - 90,
        endDay: chartToday + 30,
      );
      expect(
        xsOf(geometry.lines.single.laterDotCentres),
        near([geometry.xOf(chartToday + 30)]),
      );
    });

    test('a square slot\'s ring reads square, its stroke\'s outer edge '
        'spanning the ring\'s diameter', () {
      for (final square in [false, true]) {
        final s = SeriesPlotSeries(
          data: chartSeriesOf([chartToday + 4], [92], laterFrom: 0),
          slot: square ? 1 : 0,
        );
        final rings = geometryOf(
          [s],
          startDay: chartToday - 10,
          endDay: chartToday + 10,
        ).lines.single.laterDots;
        final bounds = rings.getBounds();
        expect(
          bounds.width + ChartMetrics.laterDotStroke,
          closeTo(ChartMetrics.laterDotDiameter, 1e-6),
          reason: square ? 'square' : 'circle',
        );
        expect(bounds.height, bounds.width);
        // A rounded square's corner leaves its bounds' corner nearly filled,
        // a circle's at about 29 % of the radius.
        final corner = bounds.topLeft + const Offset(0.3, 0.3);
        expect(rings.contains(corner), square);
      }
    });

    test('the cursor rests on a later day', () {
      final geometry = around(withLater);
      expect(geometry.dayNearest(geometry.xOf(chartToday + 9)), chartToday + 9);
      expect(geometry.dayNearest(geometry.xOf(chartToday + 5)), chartToday + 4);
    });
  });

  group('the trend (lines.md §3)', () {
    test('the values are laid out as with it off (ER)', () {
      // An axis of the test's own, the same for both: the trend joins the
      // fit, and here only the values' marks are asked about.
      final series = [
        SeriesPlotSeries(data: weightYear(), goal: 90),
        SeriesPlotSeries(
          data: chartSeriesOf(
            [chartToday - 9, chartToday - 2, chartToday, chartToday + 6],
            [93, 92, 94, 95],
            laterFrom: 3,
          ),
          slot: 1,
        ),
      ];
      for (final (kind, days) in [
        (ChartKind.line, 365),
        (ChartKind.line, 30),
        (ChartKind.bar, 365),
        (ChartKind.bar, 30),
      ]) {
        final fit = SeriesAxisFit.of(
          series,
          startDay: chartToday - days,
          endDay: chartToday + 10,
          average: true,
          fromZero: SeriesPlotGeometry.fitsFromZero(kind),
        );
        SeriesPlotGeometry build(bool average) => SeriesPlotGeometry.build(
          kind,
          series: series,
          fit: fit,
          startDay: chartToday - days,
          endDay: chartToday + 10,
          size: const Size(300, ChartMetrics.plotHeight),
          average: average,
        );
        final on = build(true);
        final off = build(false);
        for (var at = 0; at < series.length; at++) {
          final reason = '${kind.name}, $days days, series $at';
          final a = on.marks[at];
          final b = off.marks[at];
          expect(a.hasAverage, isTrue, reason: reason);
          expect(b.hasAverage, isFalse, reason: reason);
          expect(b.lifted, isFalse, reason: reason);
          expect(a.goalY, b.goalY, reason: reason);
          switch ((a, b)) {
            case (final SeriesPlotLine a, final SeriesPlotLine b):
              expect(a.measuredVertices, b.measuredVertices, reason: reason);
              expect(
                a.measured.getBounds(),
                b.measured.getBounds(),
                reason: reason,
              );
              expect(a.dots, b.dots, reason: reason);
              expect(a.bridgeEnds, b.bridgeEnds, reason: reason);
              expect(a.laterVertices, b.laterVertices, reason: reason);
              expect(a.laterDotCentres, b.laterDotCentres, reason: reason);
              expect(a.latest, b.latest, reason: reason);
            case (final SeriesPlotBars a, final SeriesPlotBars b):
              expect(a.stroked, days == 365, reason: reason);
              expect(a.barRects, b.barRects, reason: reason);
              expect(a.laterRects, b.laterRects, reason: reason);
              expect(a.vertices, b.vertices, reason: reason);
              expect(a.laterVertices, b.laterVertices, reason: reason);
            default:
              fail('the two builds differ in kind: $reason');
          }
        }
      }
    });

    test('it runs through the averages, breaks at a gap with no bridge, and '
        'needs two days for a run', () {
      final days = [
        for (var d = 0; d < 10; d++) d,
        30,
        for (var d = 50; d < 60; d++) d,
      ];
      final geometry = geometryOf(
        [
          plain(days, [for (final d in days) 90.0 + d % 4]),
        ],
        startDay: 0,
        endDay: 59,
        width: 300,
      );
      final line = geometry.lines.single;
      expect(bridgesOf(line), 2);
      expect(line.average.computeMetrics().length, 2);
      final average = line.series.data.average;
      final drawn = [
        for (var i = 0; i < days.length; i++)
          if (days[i] != 30) i,
      ];
      expect(xsOf(line.averageVertices), [
        for (final i in drawn) closeTo(geometry.xOf(days[i]), 1e-3),
      ]);
      expect(ysOf(line.averageVertices), [
        for (final i in drawn) closeTo(geometry.yOf(average[i]), 1e-3),
      ]);
    });

    test('it ends at the last measured day, never on a later one', () {
      final measured = [for (var d = 20; d >= 0; d -= 2) chartToday - d];
      final geometry = geometryOf(
        [
          SeriesPlotSeries(
            data: chartSeriesOf(
              [...measured, chartToday + 4, chartToday + 9],
              [for (final _ in measured) 90, 91, 92],
              laterFrom: measured.length,
            ),
          ),
        ],
        startDay: chartToday - 20,
        endDay: chartToday + 10,
      );
      final xs = xsOf(geometry.lines.single.averageVertices);
      expect(xs.length, measured.length);
      expect(xs.last, closeTo(geometry.xOf(chartToday), 1e-3));
    });

    test('an average that is not a finite number is left out', () {
      final days = [0, 1, 2, 3];
      final data = ChartSeriesData(
        days: Int32List.fromList(days),
        values: Float64List.fromList([90, 91, 92, 93]),
        average: Float64List.fromList([90, double.nan, 91, 92]),
      );
      final geometry = geometryOf(
        [SeriesPlotSeries(data: data)],
        startDay: 0,
        endDay: 3,
        width: 100 + insets,
      );
      final line = geometry.lines.single;
      expect(line.averageVertices.length ~/ 2, 3);
      expect(line.averageVertices.every((v) => v.isFinite), isTrue);
      expect(line.lifted, isFalse);
    });

    group('is lifted (L80)', () {
      /// Days 0 to [last], [swing] up and down round 100, on an axis that a
      /// value of 80 and one of 120 hold still.
      SeriesPlotSeries swinging(double swing, {int last = 365, int slot = 0}) =>
          SeriesPlotSeries(
            slot: slot,
            data: chartSeriesOf(
              [for (var d = 0; d <= last; d++) d],
              [
                for (var d = 0; d <= last; d++)
                  d == 0
                      ? 80
                      : d == last
                      ? 120
                      : d.isEven
                      ? 100 + swing
                      : 100 - swing,
              ],
            ),
          );

      /// The mean distance of the days `data[from, to)` from their trend, of
      /// every day it holds without them.
      double swingOf(SeriesPlotGeometry geometry, [int from = 0, int? to]) {
        final data = geometry.marks.first.series.data;
        final end = to ?? data.days.length;
        var sum = 0.0;
        for (var i = from; i < end; i++) {
          sum += (geometry.yOf(data.values[i]) - geometry.yOf(data.average[i]))
              .abs();
        }
        return sum / (end - from);
      }

      test('over a dense series that swings wider than its band, and not over '
          'a calm one', () {
        for (final (swing, lifted) in [(0.5, false), (4.0, true)]) {
          final geometry = geometryOf(
            [swinging(swing)],
            startDay: 0,
            endDay: 365,
          );
          final line = geometry.lines.single;
          expect(line.dots, isEmpty);
          expect(
            swingOf(geometry) > ChartMetrics.trendLiftSwingAlone,
            lifted,
            reason: '$swing',
          );
          expect(line.lifted, lifted, reason: '$swing');
          expect(line.banded, isTrue, reason: '$swing');
        }
      });

      test('sooner where it is the only one: between the two limits a series '
          'is lifted alone and not beside another', () {
        for (final (series, lifted) in [
          ([swinging(1)], [true]),
          ([swinging(1), swinging(0.5, slot: 1)], [false, false]),
        ]) {
          final geometry = geometryOf(series, startDay: 0, endDay: 365);
          expect(
            swingOf(geometry),
            inExclusiveRange(
              ChartMetrics.trendLiftSwingAlone,
              ChartMetrics.trendLiftSwing,
            ),
          );
          expect([for (final line in geometry.lines) line.lifted], lifted);
        }
      });

      test('over a calm year of daily weights', () {
        final geometry = geometryOf(
          [SeriesPlotSeries(data: weightYear())],
          startDay: chartToday - 365,
          width: 288,
        );
        expect(
          swingOf(geometry),
          inExclusiveRange(
            ChartMetrics.trendLiftSwingAlone,
            ChartMetrics.trendLiftSwing,
          ),
        );
        expect(geometry.lines.single.lifted, isTrue);
      });

      test('with its band where it is alone, without one among several', () {
        final several = geometryOf(
          [swinging(8), swinging(0.5, slot: 1)],
          startDay: 0,
          endDay: 365,
        ).lines;
        expect([for (final line in several) line.lifted], [true, false]);
        expect([for (final line in several) line.banded], [false, true]);
        final alone = geometryOf([swinging(8)], startDay: 0, endDay: 365);
        expect(alone.lines.single.lifted, isTrue);
        expect(alone.lines.single.banded, isTrue);
      });

      test('never where the days are dots, however wide they swing', () {
        final geometry = geometryOf(
          [swinging(15, last: 30)],
          startDay: 0,
          endDay: 30,
        );
        expect(
          swingOf(geometry),
          greaterThan(ChartMetrics.trendLiftSwingAlone),
        );
        final line = geometry.lines.single;
        expect(line.dots, isNotEmpty);
        expect(line.hasAverage, isTrue);
        expect(line.lifted, isFalse);
      });

      test('over a noisy year with one weigh-in inside a trip', () {
        final days = [
          for (var d = 0; d <= 365; d++)
            if (d < 100 || d > 130 || d == 115) d,
        ];
        final line = geometryOf(
          [
            plain(days, [for (final d in days) d.isEven ? 104 : 96]),
          ],
          startDay: 0,
          endDay: 365,
        ).lines.single;
        expect(line.dots.length ~/ 2, 1);
        expect(line.lifted, isTrue);
      });

      test('while at most a quarter of its days are dots', () {
        for (final (alone, lifted) in [(30, true), (31, false)]) {
          // Ninety days a pixel apart, then days alone, eight apart.
          final days = [
            for (var d = 0; d < 90; d++) d,
            for (var k = 0; k < alone; k++) 97 + 8 * k,
          ];
          final geometry = geometryOf(
            [
              plain(days, [for (var i = 0; i < days.length; i++) i % 2 * 30]),
            ],
            startDay: 0,
            endDay: days.last,
            width: days.last + insets,
          );
          final line = geometry.lines.single;
          expect(line.dots.length ~/ 2, alone);
          expect(
            swingOf(geometry),
            greaterThan(ChartMetrics.trendLiftSwingAlone),
          );
          expect(line.lifted, lifted, reason: '$alone of ${days.length}');
        }
      });

      test('by the measured days of the window alone, neither those after '
          'today nor those outside it', () {
        for (final (name, judged, others, count, later) in [
          ('calm, wild after today', 0.5, 15.0, 250, true),
          ('noisy, still after today', 2.0, 0.1, 80, true),
          ('calm, wild before the window', 0.5, 15.0, 250, false),
          ('noisy, still before the window', 2.0, 0.1, 80, false),
        ]) {
          final from = later ? 0 : 366 - count;
          final to = from + count;
          final data = chartSeriesOf(
            [for (var d = 0; d <= 365; d++) d],
            [
              for (var d = 0; d <= 365; d++)
                // The first two judged hold the axis still.
                if (d == from)
                  80
                else if (d == from + 1)
                  120
                else
                  100 +
                      (d.isEven ? 1 : -1) *
                          (d >= from && d < to ? judged : others),
            ],
            laterFrom: later ? to : null,
          );
          final geometry = geometryOf(
            [SeriesPlotSeries(data: data)],
            startDay: from,
            endDay: 365,
          );
          final line = geometry.lines.single;
          final wide = judged > 1;
          expect(line.dots, isEmpty, reason: name);
          expect(
            swingOf(geometry, from, to) > ChartMetrics.trendLiftSwingAlone,
            wide,
            reason: name,
          );
          expect(
            swingOf(geometry) > ChartMetrics.trendLiftSwingAlone,
            !wide,
            reason: '$name: every day would answer the other way',
          );
          expect(line.lifted, wide, reason: name);
        }
      });

      test('never with the trend off', () {
        final line = geometryOf(
          [swinging(4)],
          startDay: 0,
          endDay: 365,
          average: false,
        ).lines.single;
        expect(line.lifted, isFalse);
      });

      test('by the swing alone over the dense strokes of several, never over '
          'one series\' fill', () {
        SeriesPlotGeometry bars(List<SeriesPlotSeries> series) {
          final fit = SeriesAxisFit.of(
            series,
            startDay: 0,
            endDay: 365,
            average: true,
            fromZero: true,
          );
          return SeriesPlotGeometry.build(
            ChartKind.bar,
            series: series,
            fit: fit,
            startDay: 0,
            endDay: 365,
            size: const Size(256.7, ChartMetrics.plotHeight),
            average: true,
          );
        }

        final two = bars([swinging(15), swinging(0.5, slot: 1)]);
        expect((two.marks.first as SeriesPlotBars).stroked, isTrue);
        expect([for (final one in two.marks) one.lifted], [true, false]);
        expect([for (final one in two.marks) one.banded], [false, true]);
        final one = bars([swinging(15)]).marks.single as SeriesPlotBars;
        expect(one.dense, isTrue);
        expect(one.hasAverage, isTrue);
        expect(one.lifted, isFalse);
        // The fill's tops are the values: a band would hide them (L79).
        expect(one.banded, isFalse);
      });
    });
  });

  group('the flat lines (lines.md §4)', () {
    const width = 256.7;
    const every = [
      SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 93.37),
      SeriesPlotLevel(kind: SeriesPlotLevelKind.median, value: 93.1),
      SeriesPlotLevel(kind: SeriesPlotLevelKind.low, value: 91.2),
      SeriesPlotLevel(kind: SeriesPlotLevelKind.high, value: 96.9),
    ];

    SeriesPlotGeometry build(
      List<SeriesPlotSeries> series, {
      ChartKind kind = ChartKind.line,
      int days = 30,
      double devicePixelRatio = 1,
      List<SeriesPlotReference> references = const [],
    }) {
      final fit = SeriesAxisFit.of(
        series,
        startDay: chartToday - days,
        endDay: chartToday,
        average: false,
        references: references,
        fromZero: SeriesPlotGeometry.fitsFromZero(kind),
      );
      return SeriesPlotGeometry.build(
        kind,
        series: series,
        fit: fit,
        startDay: chartToday - days,
        endDay: chartToday,
        size: const Size(width, ChartMetrics.plotHeight),
        average: false,
        references: references,
        devicePixelRatio: devicePixelRatio,
      );
    }

    SeriesPlotSeries weight(List<SeriesPlotLevel> levels, {int slot = 0}) =>
        SeriesPlotSeries(data: weightYear(), slot: slot, levels: levels);

    test('each stands at its value within a device pixel, its stroke\'s edges '
        'on pixels', () {
      for (final kind in ChartKind.values) {
        for (final ratio in [1.0, 2.625, 3.0]) {
          final geometry = build(
            [weight(every)],
            kind: kind,
            devicePixelRatio: ratio,
          );
          final marks = geometry.marks.single;
          expect(marks.levelYs, hasLength(every.length));
          final half = geometry.snapWidth(ChartMetrics.statLineWidth) / 2;
          for (final (at, level) in every.indexed) {
            final y = marks.levelYs[at];
            expect(
              (y - geometry.yOf(level.value)).abs(),
              lessThanOrEqualTo(1 / ratio),
              reason: '${level.kind} at $ratio',
            );
            final edge = (y - half) * ratio;
            expect(edge, closeTo(edge.roundToDouble(), 1e-6));
          }
        }
      }
    });

    test('each kind has its own dashes, from x = 0 across the plot', () {
      List<double> dashesOf(SeriesPlotLevelKind kind) {
        final path = build([
          weight([SeriesPlotLevel(kind: kind, value: 93)]),
        ]).marks.single.levels!;
        final bounds = path.getBounds();
        expect(bounds.left, 0, reason: kind.name);
        expect(
          bounds.right,
          inInclusiveRange(width - 8, width + 1e-3),
          reason: kind.name,
        );
        return [
          for (final dash in path.computeMetrics().take(4))
            dash.length.roundToDouble(),
        ];
      }

      expect(dashesOf(SeriesPlotLevelKind.mean), [12, 12, 12, 12]);
      // The end of a dash the shift cuts at the edge, then the pattern.
      expect(dashesOf(SeriesPlotLevelKind.median), [2, 2, 12, 2]);
      expect(dashesOf(SeriesPlotLevelKind.low), [2, 2, 2, 2]);
      expect(dashesOf(SeriesPlotLevelKind.high), [2, 2, 2, 2]);
    });

    test('the median\'s long dashes start half a period after the '
        'average\'s, on one pixel row together with them (L81)', () {
      /// The starts of the long dashes at [y], but one the plot's end cuts.
      List<double> longDashesAt(Path path, double y) => [
        for (final dash in path.computeMetrics())
          if (dash.extractPath(0, dash.length).getBounds()
              case final Rect bounds
              when (bounds.top - y).abs() < 1e-3 &&
                  (bounds.width - 12).abs() < 1e-3)
            bounds.left,
      ];

      for (final kind in ChartKind.values) {
        // The median first: which line is listed first decides nothing.
        SeriesPlotMarks marksOf(double median) => build([
          weight([
            SeriesPlotLevel(kind: SeriesPlotLevelKind.median, value: median),
            const SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 94),
          ]),
        ], kind: kind).marks.single;

        final apart = marksOf(93);
        final [median, mean] = apart.levelYs;
        expect(median, isNot(mean));
        expect(longDashesAt(apart.levels!, mean).take(3), [
          for (final x in [0, 20, 40]) closeTo(x, 1e-3),
        ]);
        expect(longDashesAt(apart.levels!, median).take(3), [
          for (final x in [10, 30, 50]) closeTo(x, 1e-3),
        ]);

        final together = marksOf(94.001);
        expect(together.levelYs.first, together.levelYs.last);
        expect(
          longDashesAt(
            together.levels!,
            together.levelYs.first,
          ).where((x) => (x % 20 - 10).abs() < 1),
          isEmpty,
          reason: kind.name,
        );
      }
    });

    test('they leave the axis and the values alone, and none adds no path', () {
      for (final kind in ChartKind.values) {
        final without = build([weight(const [])], kind: kind);
        final lined = build([weight(every)], kind: kind);
        expect((lined.fit.lo, lined.fit.hi), (without.fit.lo, without.fit.hi));
        expect(lined.fit.ticks, without.fit.ticks);
        expect(lined.gridYs, without.gridYs);
        expect(lined.marks.single.days, without.marks.single.days);
        expect(lined.marks.single.levels, isNotNull);
        expect(without.marks.single.levels, isNull);
        expect(without.marks.single.levelYs, isEmpty);
        expect(without.levelStrips, isNull);
      }
    });

    test('one at no finite number is no line', () {
      final marks = build([
        weight(const [
          SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: double.nan),
        ]),
      ]).marks.single;
      expect(marks.levels, isNull);
      expect(marks.levelYs, isEmpty);
    });

    /// Each strip of [geometry], top down.
    List<Rect> stripsOf(SeriesPlotGeometry geometry) => [
      for (final strip in geometry.levelStrips!.computeMetrics())
        strip.extractPath(0, strip.length).getBounds(),
    ];

    /// The lines of [kind] at [values], over the bars of a month of amounts
    /// from [low] to 100.
    SeriesPlotGeometry overBars(
      List<double> values, {
      SeriesPlotLevelKind kind = SeriesPlotLevelKind.mean,
      double low = 10,
      double? goal,
      List<double> references = const [],
      double devicePixelRatio = 1,
    }) => build(
      [
        SeriesPlotSeries(
          data: chartSeriesOf(
            [for (var d = 30; d >= 0; d--) chartToday - d],
            [for (var d = 30; d >= 0; d--) d.isEven ? 100 : low],
          ),
          goal: goal,
          levels: [
            for (final value in values)
              SeriesPlotLevel(kind: kind, value: value),
          ],
        ),
      ],
      kind: ChartKind.bar,
      references: [
        for (final value in references) SeriesPlotReference(value: value),
      ],
      devicePixelRatio: devicePixelRatio,
    );

    /// The value that stands [dp] over [value] in [geometry].
    double over(SeriesPlotGeometry geometry, double value, double dp) =>
        value + dp * value / (geometry.yOf(0) - geometry.yOf(value));

    test('over filled bars the average and the median of every series stand '
        'on a strip of ground; strokes need none (L82)', () {
      final two = [weight(every), weight(every.sublist(0, 1), slot: 1)];
      expect(build(two).levelStrips, isNull);
      expect(build(two, kind: ChartKind.bar, days: 365).levelStrips, isNull);
      final dense = build([two.first], kind: ChartKind.bar, days: 365);
      expect((dense.marks.single as SeriesPlotBars).dense, isTrue);
      expect(dense.levelStrips, isNotNull);

      const spread = [
        SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 60),
        SeriesPlotLevel(kind: SeriesPlotLevelKind.median, value: 40),
      ];
      final bars = build([
        weight(spread),
        weight(every.sublist(0, 1), slot: 1),
      ], kind: ChartKind.bar);
      final strips = stripsOf(bars);
      expect(strips, hasLength(3));
      const height =
          ChartMetrics.statLineWidth + 2 * ChartMetrics.statStripCasing;
      for (final strip in strips) {
        expect(strip.left, 0);
        expect(strip.right, closeTo(width, 1e-3));
        expect(strip.height, closeTo(height, 1e-3));
      }
      for (final marks in bars.marks) {
        for (final y in marks.levelYs) {
          for (final x in [1.0, width / 2, width - 1]) {
            expect(bars.levelStrips!.contains(Offset(x, y)), isTrue);
          }
        }
      }
    });

    test('the low and the high have no strip and join none (L82)', () {
      final plain = overBars(const [50]);
      for (final kind in [SeriesPlotLevelKind.low, SeriesPlotLevelKind.high]) {
        final alone = overBars([50], kind: kind);
        // A path all the same: with none the painter would put the line under
        // the bars, as it does over strokes.
        expect(stripsOf(alone), isEmpty, reason: kind.name);
        expect(alone.marks.single.levels, isNotNull);
        final beside = build([
          SeriesPlotSeries(
            data: plain.marks.single.series.data,
            levels: [
              SeriesPlotLevel(kind: kind, value: over(plain, 50, 5)),
              const SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 50),
            ],
          ),
        ], kind: ChartKind.bar);
        expect(beside.marks.single.levelYs, hasLength(2));
        expect(stripsOf(beside), stripsOf(plain), reason: kind.name);
      }
    });

    test('two strips with less than 4 dp between them are one, in any order '
        '(L82)', () {
      final plain = overBars(const [50]);
      for (final (apart, count) in [(4.0, 1), (6.0, 1), (7.0, 2), (12.0, 2)]) {
        for (final values in [
          [50.0, over(plain, 50, apart)],
          [over(plain, 50, apart), 50.0],
        ]) {
          final geometry = overBars(values);
          final ys = [...geometry.marks.single.levelYs]..sort();
          expect(ys.last - ys.first, closeTo(apart, 1e-6));
          final strips = stripsOf(geometry);
          expect(strips, hasLength(count), reason: '$apart apart');
          final alone = stripsOf(plain).single;
          expect(strips.last.bottom, alone.bottom);
          expect(strips.first.top, closeTo(alone.top - apart, 1e-3));
        }
      }
      // A chain of three near ones is one from the first to the last.
      final three = overBars([50, over(plain, 50, 6), over(plain, 50, 12)]);
      expect(stripsOf(three).single.height, closeTo(15, 1e-3));
    });

    test('a goal or a reference line whose casing comes within 4 dp of a '
        'strip lies on it, and the strip holds that casing (L82)', () {
      final plain = overBars(const [50]);
      final strip = stripsOf(plain).single;
      // A cased band is 4 high, a strip 3: at 7 between their lines 3.5 is
      // left between them, at 8 4.5.
      for (final (apart, joins) in [
        (0.0, true),
        (2.0, true),
        (7.0, true),
        (-7.0, true),
        (8.0, false),
        (-8.0, false),
      ]) {
        final value = over(plain, 50, apart);
        final reason = '$apart apart';
        final withGoal = overBars(const [50], goal: value);
        final withReference = overBars(const [50], references: [value, 90]);
        expect(withGoal.stripGoals, joins ? {0} : isEmpty, reason: reason);
        expect(
          withReference.stripReferencePath,
          joins ? isNotNull : isNull,
          reason: reason,
        );
        for (final (geometry, y) in [
          (withGoal, withGoal.marks.single.goalY!),
          (withReference, withReference.referenceYs.first!),
        ]) {
          final grown = stripsOf(geometry).single;
          if (!joins) {
            expect(grown, strip, reason: reason);
            continue;
          }
          const half = ChartMetrics.goalLineWidth / 2 + ChartMetrics.lineCasing;
          expect(grown.top, lessThanOrEqualTo(math.min(strip.top, y - half)));
          expect(
            grown.bottom,
            greaterThanOrEqualTo(math.max(strip.bottom, y + half)),
          );
          // Not past the band but to the next pixel.
          expect(grown.top, greaterThan(math.min(strip.top, y - half) - 1));
          expect(grown.bottom, lessThan(math.max(strip.bottom, y + half) + 1));
        }
        // The one at 90 is far from every strip and keeps its own path.
        expect(
          withReference.referencePath!.getBounds().top,
          closeTo(withReference.referenceYs.last!, 1e-3),
        );
        if (joins) {
          expect(
            withReference.stripReferencePath!.getBounds().top,
            closeTo(withReference.referenceYs.first!, 1e-3),
          );
          expect(
            withReference.referencePath!.getBounds().height,
            closeTo(0, 1e-3),
          );
        }
      }
    });

    test('a line within reach of the grown strip alone lies on it too, and '
        'without an average or a median none does (L82)', () {
      final plain = overBars(const [50]);
      final near = over(plain, 50, 7);
      final next = over(plain, 50, 14);
      expect(overBars(const [50], references: [next]).stripReferencePath, null);
      final chained = overBars(const [50], goal: near, references: [next]);
      expect(chained.stripGoals, {0});
      expect(chained.stripReferencePath, isNotNull);
      expect(chained.referencePath, isNull);
      expect(stripsOf(chained), hasLength(1));
      // Two strips apart are one where a goal between them joins both.
      final bridged = overBars([50, next], goal: near);
      expect(stripsOf(bridged), hasLength(1));

      for (final geometry in [
        overBars(
          const [50],
          kind: SeriesPlotLevelKind.low,
          goal: 50,
          references: [near],
        ),
        overBars(const [], goal: 50, references: [near]),
      ]) {
        expect(geometry.stripGoals, isEmpty);
        expect(geometry.stripReferencePath, isNull);
        expect(geometry.referencePath, isNotNull);
      }
    });

    test('a strip grown by a line near zero stops at the baseline, and a line '
        'on it joins none (L82)', () {
      for (final ratio in [1.0, 2.0, 2.625, 3.0]) {
        final plain = overBars(const [50], low: -100, devicePixelRatio: ratio);
        final dp = over(plain, 50, 1) - 50;
        final baseline = plain.baseline!.getBounds();
        for (final side in [1, -1]) {
          final grown = overBars(
            [side * 6 * dp],
            low: -100,
            references: [side * 1.5 * dp],
            devicePixelRatio: ratio,
          );
          expect(grown.stripReferencePath, isNotNull, reason: '$ratio');
          final strip = stripsOf(grown).single;
          expect(
            side > 0 ? strip.bottom : strip.top,
            closeTo(side > 0 ? baseline.top : baseline.bottom, 1e-3),
            reason: '$side at $ratio',
          );
          final onZero = overBars(
            [side * 6 * dp],
            low: -100,
            goal: 0,
            devicePixelRatio: ratio,
          );
          expect(onZero.stripGoals, isEmpty, reason: '$ratio');
        }
      }
    });

    test('none touches the baseline: a level on it keeps its line alone '
        '(L82)', () {
      for (final ratio in [1.0, 2.0, 2.625, 3.0]) {
        final plain = overBars(const [50], devicePixelRatio: ratio);
        for (final value in [0.0, over(plain, 50, 1) - 50]) {
          final geometry = overBars([value], devicePixelRatio: ratio);
          // A path all the same: with none the painter would put the line
          // under the bars, as it does over strokes.
          expect(stripsOf(geometry), isEmpty, reason: '$value at $ratio');
          expect(geometry.marks.single.levels, isNotNull);
          final both = overBars([value, 50], devicePixelRatio: ratio);
          expect(stripsOf(both), stripsOf(plain));
        }
      }
    });

    test('two levels close on either side of zero never join over the '
        'baseline (L82)', () {
      var near = 0;
      final unit = over(overBars(const [50], low: -100), 50, 1) - 50;
      for (var off = 1.0; off <= 6; off += 0.25) {
        final geometry = overBars(
          [off * unit, -off * unit],
          low: -100,
          devicePixelRatio: 3,
        );
        final baseline = geometry.baseline!.getBounds();
        final strips = stripsOf(geometry);
        for (final strip in strips) {
          expect(
            strip.bottom < baseline.top || strip.top > baseline.bottom,
            isTrue,
            reason: '$strip over $baseline',
          );
        }
        if (strips.length == 2 &&
            strips.last.top - strips.first.bottom <
                ChartMetrics.statStripMergeGap) {
          near++;
        }
      }
      expect(near, greaterThan(0));
    });

    test('a strip\'s edges stand on device pixels (L82)', () {
      for (final ratio in [1.0, 2.0, 2.625, 3.0]) {
        final strips = stripsOf(
          overBars(const [33.3, 47.7, 50.1, 81.9], devicePixelRatio: ratio),
        );
        expect(strips, hasLength(3), reason: '$ratio');
        for (final strip in strips) {
          for (final edge in [strip.top * ratio, strip.bottom * ratio]) {
            expect(edge, closeTo(edge.roundToDouble(), 1e-3), reason: '$ratio');
          }
        }
      }
    });
  });

  group('bars and buckets (bars.md §3)', () {
    int dayOf(int year, int month, [int day = 1]) =>
        chartDayOfDate(DateTime.utc(year, month, day));

    SeriesPlotGeometry slotted(
      List<SeriesPlotSeries> series, {
      required int startDay,
      required int endDay,
      ChartKind kind = ChartKind.bar,
      ChartBucket bucket = ChartBucket.day,
      int weekStart = DateTime.monday,
      double width = 256.7,
      bool average = false,
    }) {
      final fit = SeriesAxisFit.of(
        series,
        startDay: startDay,
        endDay: endDay,
        average: average,
        fromZero: SeriesPlotGeometry.fitsFromZero(kind),
      );
      return SeriesPlotGeometry.build(
        kind,
        series: series,
        fit: fit,
        startDay: startDay,
        endDay: endDay,
        size: Size(width, ChartMetrics.plotHeight),
        average: average,
        bucket: bucket,
        weekStart: weekStart,
      );
    }

    SeriesPlotBars barsOf(SeriesPlotGeometry geometry, [int at = 0]) =>
        geometry.marks[at] as SeriesPlotBars;

    List<double> widthsOf(Float32List rects) => [
      for (var i = 0; i < rects.length; i += 4) rects[i + 2] - rects[i],
    ];

    /// The first day of every slot of a window, from a probe geometry.
    List<int> slotDays(int startDay, int endDay, ChartBucket bucket) {
      final probe = slotted(
        const [],
        startDay: startDay,
        endDay: endDay,
        bucket: bucket,
      );
      return [for (var s = 0; s < probe.slotCount; s++) probe.slotFirstDay(s)];
    }

    // 1Y over months, widened to whole months (CZ): Dec 2025 – Dec 2026.
    final yearFrom = dayOf(2025, 12);
    final yearTo = dayOf(2026, 12, 31);
    // Fourteen weeks from a Monday, to today's week (a Sunday).
    final weeksFrom = dayOf(2026, 9, 7);

    test('a slot is a bucket, every slot one width: February as wide as '
        'January', () {
      final months = slotDays(yearFrom, yearTo, ChartBucket.month);
      final geometry = slotted(
        [
          plain(months, [for (final _ in months) 1000.0]),
        ],
        startDay: yearFrom,
        endDay: yearTo,
        bucket: ChartBucket.month,
      );
      expect(geometry.slotCount, 13);
      final slot = (256.7 - insets) / 13;
      expect(geometry.slotWidth, closeTo(slot, 1e-9));
      final jan = geometry.xOf(dayOf(2026, 1));
      final feb = geometry.xOf(dayOf(2026, 2));
      expect(feb - jan, closeTo(slot, 1e-9));
      expect(geometry.xOf(dayOf(2026, 3)) - feb, closeTo(slot, 1e-9));
      expect(geometry.xOf(dayOf(2026, 2, 28)), feb);
      expect(
        geometry.xOf(yearFrom),
        closeTo(ChartMetrics.plotInsetStart + slot / 2, 1e-9),
      );
      expect(
        geometry.xOf(yearTo),
        closeTo(256.7 - ChartMetrics.plotInsetEnd - slot / 2, 1e-9),
      );

      final weeks = slotted(
        const [],
        startDay: weeksFrom,
        endDay: chartToday,
        bucket: ChartBucket.week,
      );
      expect(weeks.slotCount, 14);
      expect(weeks.xOf(weeksFrom + 2), weeks.xOf(weeksFrom));
      expect(weeks.slotOf(chartToday), 13);

      final days = slotted(
        const [],
        startDay: chartToday - 30,
        endDay: chartToday,
      );
      expect(days.slotCount, 31);
      expect(
        days.xOf(chartToday - 30),
        closeTo(ChartMetrics.plotInsetStart + (256.7 - insets) / 62, 1e-9),
      );
    });

    test('slots follow the calendar: every month and every week of seventy '
        'years, a Monday, a Sunday or a Saturday week start', () {
      final from = dayOf(1960, 1);
      final to = dayOf(2030, 12, 31);
      final months = slotted(
        const [],
        startDay: from,
        endDay: to,
        bucket: ChartBucket.month,
      );
      for (final weekStart in [
        DateTime.monday,
        DateTime.sunday,
        DateTime.saturday,
      ]) {
        final weekFrom = chartBucketStart(
          from,
          ChartBucket.week,
          weekStart: weekStart,
        );
        final weeks = slotted(
          const [],
          startDay: weekFrom,
          endDay: to,
          bucket: ChartBucket.week,
          weekStart: weekStart,
        );
        for (var day = from; day <= to; day++) {
          expect(
            weeks.slotFirstDay(weeks.slotOf(day)),
            chartBucketStart(day, ChartBucket.week, weekStart: weekStart),
          );
          if (weekStart == DateTime.monday) {
            expect(
              months.slotFirstDay(months.slotOf(day)),
              chartBucketStart(day, ChartBucket.month, weekStart: weekStart),
            );
          }
        }
      }
    });

    test('bar widths follow §7\'s table to a device pixel, 1 to 4 series', () {
      final cases = <(String, int, int, ChartBucket, List<double?>)>[
        (
          'day 1M',
          chartToday - 30,
          chartToday,
          ChartBucket.day,
          [5.43, 2.22, null, null],
        ),
        (
          'week 1M',
          dayOf(2026, 11, 2),
          chartToday,
          ChartBucket.week,
          [24, 13.5, 8.7, 6.3],
        ),
        (
          'week 3M',
          weeksFrom,
          chartToday,
          ChartBucket.week,
          [12.0, 5.5, 3.35, 2.26],
        ),
        (
          'week 6M',
          dayOf(2026, 6, 8),
          chartToday,
          ChartBucket.week,
          [6.24, 2.62, null, null],
        ),
        (
          'week 1Y',
          dayOf(2025, 12, 8),
          chartToday,
          ChartBucket.week,
          [3.18, null, null, null],
        ),
        (
          'month 6M',
          dayOf(2026, 6),
          yearTo,
          ChartBucket.month,
          [24, 11.5, 7.4, 5.3],
        ),
        (
          'month 1Y',
          yearFrom,
          yearTo,
          ChartBucket.month,
          [12.96, 5.98, 3.65, 2.49],
        ),
      ];
      for (final (name, from, to, bucket, expected) in cases) {
        final days = slotDays(from, to, bucket);
        for (var count = 1; count <= 4; count++) {
          final geometry = slotted(
            [
              for (var s = 0; s < count; s++)
                SeriesPlotSeries(
                  data: chartSeriesOf(days, [for (final _ in days) 10.0 + s]),
                  slot: s,
                ),
            ],
            startDay: from,
            endDay: to,
            bucket: bucket,
          );
          final want = expected[count - 1];
          for (var s = 0; s < count; s++) {
            final bars = barsOf(geometry, s);
            final reason = '$name, $count series';
            if (want == null) {
              expect(bars.dense, isTrue, reason: reason);
              expect(bars.barRects, isEmpty, reason: reason);
              continue;
            }
            expect(bars.dense, isFalse, reason: reason);
            final widths = widthsOf(bars.barRects);
            expect(widths, hasLength(days.length), reason: reason);
            for (final width in widths) {
              expect(width, closeTo(want, 1), reason: reason);
              expect(width, width.roundToDouble(), reason: reason);
              expect(width, lessThanOrEqualTo(ChartMetrics.barMaxWidth));
              expect(width, widths.first, reason: 'one width: $reason');
            }
          }
        }
      }
    });

    test('the group stands centred on its slot, and a series keeps its '
        'place where another has no value (L60)', () {
      final days = slotDays(weeksFrom, chartToday, ChartBucket.week);
      final first = [
        for (var i = 0; i < days.length; i++)
          if (i != 3) days[i],
      ];
      final geometry = slotted(
        [
          plain(first, [for (final _ in first) 5.0]),
          SeriesPlotSeries(
            data: chartSeriesOf(days, [for (final _ in days) 6.0]),
            slot: 1,
          ),
        ],
        startDay: weeksFrom,
        endDay: chartToday,
        bucket: ChartBucket.week,
      );
      final a = barsOf(geometry).barRects;
      final b = barsOf(geometry, 1).barRects;
      // Slot 2: both series; the group's middle is the slot's centre.
      final centre = geometry.xOf(days[2]);
      expect((a[2 * 4] + b[2 * 4 + 2]) / 2, closeTo(centre, 0.5));
      expect(b[2 * 4] - a[2 * 4 + 2], closeTo(ChartMetrics.barInnerGap, 0.5));
      expect(geometry.barGroupWidth, b[2 * 4 + 2] - a[2 * 4]);
      // Slot 3: the first series has none, the second stands where it did,
      // to the pixel its edge is snapped to.
      expect(b[3 * 4] - geometry.xOf(days[3]), closeTo(b[2 * 4] - centre, 1));
      expect(
        b[3 * 4] - geometry.xOf(days[3]),
        greaterThan(-ChartMetrics.barInnerGap),
      );
    });

    test('the dense form begins exactly under barMinWidth', () {
      const count = 10;
      final days = [for (var d = 0; d < count; d++) chartToday - count + 1 + d];
      const slot = ChartMetrics.barMinWidth / ChartMetrics.barGroupShare;
      SeriesPlotBars at(double slotWidth) => barsOf(
        slotted(
          [
            plain(days, [for (final _ in days) 3.0]),
          ],
          startDay: days.first,
          endDay: days.last,
          width: insets + count * slotWidth,
        ),
      );
      expect(at(slot + 1e-6).dense, isFalse);
      expect(
        widthsOf(at(slot + 1e-6).barRects).first,
        ChartMetrics.barMinWidth,
      );
      expect(at(slot - 1e-6).dense, isTrue);
    });

    test('a year of daily bars is dense, one column a pixel at most: filled '
        'alone, a line each beside another', () {
      final data = weightYear();
      final start = chartToday - 365;
      void bounded(SeriesPlotBars bars) {
        final xs = xsOf(bars.vertices);
        expect(xs, isNotEmpty);
        expect(xs.length, lessThanOrEqualTo(256.7.ceil()));
        for (var i = 1; i < xs.length; i++) {
          expect(xs[i], greaterThan(xs[i - 1]));
          expect(xs[i] - xs[i].floor(), 0.5);
        }
      }

      final one = barsOf(
        slotted(
          [SeriesPlotSeries(data: data)],
          startDay: start,
          endDay: chartToday,
        ),
      );
      expect(one.dense, isTrue);
      expect(one.stroked, isFalse);
      bounded(one);
      final two = slotted(
        [
          SeriesPlotSeries(data: data),
          SeriesPlotSeries(data: weightYear(seed: 3), slot: 1),
        ],
        startDay: start,
        endDay: chartToday,
      );
      for (final bars in [barsOf(two), barsOf(two, 1)]) {
        expect(bars.dense, isTrue);
        expect(bars.stroked, isTrue);
        bounded(bars);
      }
      // A column keeps its highest value: the dense outline never stands
      // lower than a day it holds.
      final geometry = slotted(
        [SeriesPlotSeries(data: data)],
        startDay: start,
        endDay: chartToday,
      );
      final dense = barsOf(geometry);
      for (var i = 0; i < data.days.length; i++) {
        final column = geometry.xOf(data.days[i]).floor() + 0.5;
        final at = xsOf(dense.vertices).indexOf(column);
        expect(
          ysOf(dense.vertices)[at],
          lessThanOrEqualTo(geometry.yOf(data.values[i]) + 1e-4),
        );
      }
    });

    test('separate bars are never more than the plot can hold, nor the dense '
        'form more columns than its pixels', () {
      const width = 412.0;
      const inner = width - insets;
      for (var count = 1; count <= 4; count++) {
        // The narrowest slot separate bars stand in: where the share gives
        // barMinWidth, or where bars of barMinWidth leave barGroupMinGap.
        final group =
            count * ChartMetrics.barMinWidth +
            (count - 1) * ChartMetrics.barInnerGap;
        final least = math.min(
          group / ChartMetrics.barGroupShare,
          group + ChartMetrics.barGroupMinGap,
        );
        var separate = 0;
        var dense = 0;
        for (var length = 30; length <= 400; length += 10) {
          final days = [for (var d = length - 1; d >= 0; d--) chartToday - d];
          final geometry = slotted(
            [
              for (var s = 0; s < count; s++)
                SeriesPlotSeries(
                  data: chartSeriesOf(days, [for (final _ in days) 2.0 + s]),
                  slot: s,
                ),
            ],
            startDay: days.first,
            endDay: days.last,
            width: width,
          );
          final reason = '$count series, $length days';
          for (var s = 0; s < count; s++) {
            final bars = barsOf(geometry, s);
            if (bars.dense) {
              dense++;
              final xs = xsOf(bars.vertices);
              expect(
                xs.length,
                lessThanOrEqualTo(inner.ceil()),
                reason: reason,
              );
              for (final x in xs) {
                expect(x, inInclusiveRange(0, width), reason: reason);
              }
              expect(bars.barRects, isEmpty, reason: reason);
            } else {
              separate++;
              final held = bars.barRects.length ~/ 4;
              expect(held, length, reason: reason);
              expect(held * least, lessThanOrEqualTo(inner + 1e-6));
            }
          }
        }
        expect(separate, greaterThan(0), reason: '$count series');
        expect(dense, greaterThan(0), reason: '$count series');
      }
    });

    test('bars before lines: under the share, bars of barMinWidth while the '
        'group leaves barGroupMinGap of its slot', () {
      final days = [for (var d = chartToday - 30; d <= chartToday; d++) d];
      SeriesPlotGeometry at(double slot, int count) => slotted(
        [
          for (var s = 0; s < count; s++)
            SeriesPlotSeries(
              data: chartSeriesOf(days, [for (final _ in days) 10.0 + s]),
              slot: s,
              goal: 12.0 + s,
            ),
        ],
        startDay: days.first,
        endDay: days.last,
        width: insets + days.length * slot,
      );
      // A month of two series with a goal each: the gutter leaves 7.03.
      final month = at(7.03, 2);
      expect(month.slotWidth, closeTo(7.03, 1e-9));
      final a = barsOf(month);
      final b = barsOf(month, 1);
      expect(a.dense, isFalse);
      expect(a.barRects.length ~/ 4, days.length);
      expect(widthsOf(a.barRects), everyElement(ChartMetrics.barMinWidth));
      expect(widthsOf(b.barRects), everyElement(ChartMetrics.barMinWidth));
      for (var i = 1; i < days.length; i++) {
        expect(
          a.barRects[i * 4] - b.barRects[(i - 1) * 4 + 2],
          greaterThanOrEqualTo(ChartMetrics.barGroupMinGap),
        );
      }
      expect(barsOf(at(7.03, 4)).dense, isTrue);

      for (var count = 1; count <= 4; count++) {
        var turns = 0;
        var wasDense = false;
        for (var slot = 30.0; slot >= 1; slot -= 0.05) {
          final dense = barsOf(at(slot, count)).dense;
          if (dense != wasDense) turns++;
          wasDense = dense;
        }
        expect(turns, 1, reason: '$count series');
      }
    });

    test('a zero draws no bar, measured or later; the cursor still reads '
        'its bucket', () {
      final weeks = slotDays(weeksFrom, chartToday, ChartBucket.week);
      final geometry = slotted(
        [
          plain(weeks.sublist(0, 2), [0, 5]),
        ],
        startDay: weeksFrom,
        endDay: chartToday,
        bucket: ChartBucket.week,
      );
      final bars = barsOf(geometry);
      expect(bars.barRects.length ~/ 4, 1);
      expect(
        bars.barRects[0],
        lessThan(geometry.xOf(weeks[1])),
        reason: 'the bar is the second week\'s',
      );
      expect(bars.barRects[2], greaterThan(geometry.xOf(weeks[1])));
      expect(geometry.dayNearest(geometry.xOf(weeks[0])), weeks[0]);

      final later = barsOf(
        slotted(
          [
            SeriesPlotSeries(
              data: chartSeriesOf(weeks.sublist(0, 3), [5, 4, 0], laterFrom: 2),
            ),
          ],
          startDay: weeksFrom,
          endDay: chartToday,
          bucket: ChartBucket.week,
        ),
      );
      expect(later.barRects.length ~/ 4, 2);
      expect(later.laterRects, isEmpty);
      expect(later.hasLater, isFalse);
      expect(later.days, contains(weeks[2]));
    });

    test('the dense form of one series bridges an empty column at its lower '
        'neighbour, and breaks where the series has a gap (L4)', () {
      // One day a column, so a missing day leaves its column empty.
      final all = [for (var d = 365; d >= 0; d--) chartToday - d];
      double valueAt(int i) => 5.0 + i % 3;
      SeriesPlotGeometry denseOf(bool Function(int i) holds) {
        final kept = [
          for (var i = 0; i < all.length; i++)
            if (holds(i)) i,
        ];
        return slotted(
          [
            plain(
              [for (final i in kept) all[i]],
              [for (final i in kept) valueAt(i)],
            ),
          ],
          startDay: all.first,
          endDay: all.last,
          width: insets + all.length,
        );
      }

      final geometry = denseOf((i) => i % 11 != 5);
      final bridged = barsOf(geometry);
      expect(bridged.dense, isTrue);
      expect(bridged.stroked, isFalse);
      expect(bridged.bars.computeMetrics().length, 1);
      // Day 5's column: its neighbours hold 6 and 5, so it stands at 5.
      final x = geometry.xOf(all[5]);
      expect(x.floor(), geometry.xOf(all[4]).floor() + 1);
      expect(x.floor(), geometry.xOf(all[6]).floor() - 1);
      expect(bridged.bars.contains(Offset(x, geometry.yOf(5) + 1)), isTrue);
      expect(bridged.bars.contains(Offset(x, geometry.yOf(5) - 1)), isFalse);

      final trip = barsOf(denseOf((i) => i < 100 || i >= 130));
      expect(trip.bars.computeMetrics().length, 2);
    });

    test('a dense chart of four series: a line each, one column a pixel at '
        'most', () {
      final geometry = slotted(
        [
          for (var s = 0; s < 4; s++)
            SeriesPlotSeries(
              data: weightYear(seed: 3 + s),
              slot: s,
            ),
        ],
        startDay: chartToday - 365,
        endDay: chartToday,
        average: true,
      );
      expect(geometry.barGroupWidth, 0);
      for (var s = 0; s < 4; s++) {
        final bars = barsOf(geometry, s);
        expect(bars.dense, isTrue);
        expect(bars.stroked, isTrue);
        expect(bars.barRects, isEmpty);
        expect(bars.hasAverage, isTrue);
        final xs = xsOf(bars.vertices);
        expect(xs.length, lessThanOrEqualTo(256.7.ceil()));
        for (var i = 1; i < xs.length; i++) {
          expect(xs[i], greaterThan(xs[i - 1]));
        }
      }
    });

    test('a lone later column in the dense form: a line from the last '
        'measured column, none without one', () {
      final data = weightYear();
      final days = [...data.days, chartToday + 1];
      final values = [...data.values, 93.0];
      final start = chartToday - 365;
      final after = barsOf(
        slotted(
          [
            SeriesPlotSeries(
              data: chartSeriesOf(days, values, laterFrom: data.days.length),
            ),
          ],
          startDay: start,
          endDay: chartToday + 1,
        ),
      );
      expect(after.dense, isTrue);
      expect(after.hasLater, isTrue);
      expect(after.laterVertices, hasLength(4));
      expect(after.laterVertices[0], after.vertices[after.vertices.length - 2]);

      final lone = barsOf(
        slotted(
          [
            SeriesPlotSeries(
              data: chartSeriesOf([chartToday + 1], [93.0], laterFrom: 0),
            ),
          ],
          startDay: start,
          endDay: chartToday + 1,
        ),
      );
      expect(lone.dense, isTrue);
      expect(lone.hasBars, isFalse);
      expect(lone.hasLater, isFalse);
      expect(lone.laterVertices, isEmpty);
      expect(lone.days, [chartToday + 1]);
    });

    test('the cursor\'s box at the first and the last slot stands inside the '
        'plot, centred on its slot', () {
      final months = slotDays(yearFrom, yearTo, ChartBucket.month);
      for (final count in [1, 4]) {
        final geometry = slotted(
          [
            for (var s = 0; s < count; s++)
              SeriesPlotSeries(
                data: chartSeriesOf(months, [for (final _ in months) 8.0 + s]),
                slot: s,
              ),
          ],
          startDay: yearFrom,
          endDay: yearTo,
          bucket: ChartBucket.month,
        );
        for (final day in [months.first, months.last]) {
          final box = geometry.cursorBoxOf(day)!;
          final reason = '$count series, slot ${geometry.slotOf(day)}';
          expect(box.left, greaterThanOrEqualTo(0), reason: reason);
          expect(
            box.right,
            lessThanOrEqualTo(geometry.size.width),
            reason: reason,
          );
          expect(box.center.dx, closeTo(geometry.xOf(day), 1), reason: reason);
          expect(
            box.width,
            greaterThanOrEqualTo(geometry.barGroupWidth! - 1),
            reason: reason,
          );
        }
      }
    });

    group('below zero (L62)', () {
      final months = slotDays(yearFrom, yearTo, ChartBucket.month);
      SeriesPlotGeometry monthly(List<SeriesPlotSeries> series) => slotted(
        series,
        startDay: yearFrom,
        endDay: yearTo,
        bucket: ChartBucket.month,
      );
      double zeroOf(SeriesPlotGeometry geometry) =>
          geometry.baseline!.getBounds().center.dy;

      test('a bar hangs from the baseline to its value, its far end rounded '
          'and the end on the baseline square', () {
        final geometry = monthly([
          plain(months.sublist(0, 3), [-40, 25, -10]),
        ]);
        final bars = barsOf(geometry);
        final rects = bars.barRects;
        final zero = zeroOf(geometry);
        expect(rects.length ~/ 4, 3);
        for (final (at, value) in [(0, -40.0), (2, -10.0)]) {
          expect(rects[at * 4 + 1], closeTo(zero, 1e-4));
          expect(rects[at * 4 + 3], closeTo(geometry.yOf(value), 1e-4));
        }
        expect(rects[5], closeTo(geometry.yOf(25), 1e-4));
        expect(rects[7], closeTo(zero, 1e-4));

        const hair = 0.2;
        bool inked(int at, {required bool far, required bool hanging}) {
          final y = far == hanging ? rects[at * 4 + 3] : rects[at * 4 + 1];
          return bars.bars.contains(
            Offset(rects[at * 4] + hair, y + (far == hanging ? -hair : hair)),
          );
        }

        for (final (at, hanging) in [(0, true), (1, false)]) {
          expect(inked(at, far: true, hanging: hanging), isFalse);
          expect(inked(at, far: false, hanging: hanging), isTrue);
        }
      });

      test('a chart wholly below zero hangs from the plot\'s top', () {
        final geometry = monthly([
          plain(months.sublist(0, 3), [-40, -25, -10]),
        ]);
        expect(geometry.fit.hi, 0);
        expect(
          geometry.yOf(0),
          ChartMetrics.plotInsetTop,
          reason: 'zero is the top of the box',
        );
        final rects = barsOf(geometry).barRects;
        for (var at = 0; at < 3; at++) {
          expect(rects[at * 4 + 1], closeTo(zeroOf(geometry), 1e-4));
          expect(rects[at * 4 + 3], greaterThan(rects[at * 4 + 1]));
        }
      });

      test('grouped bars keep their places on either side of zero', () {
        final geometry = monthly([
          plain(months.sublist(0, 2), [-40, 30]),
          plain(months.sublist(0, 2), [20, -10]),
        ]);
        final first = barsOf(geometry).barRects;
        final second = barsOf(geometry, 1).barRects;
        final zero = zeroOf(geometry);
        for (var at = 0; at < 2; at++) {
          expect(
            second[at * 4],
            closeTo(first[at * 4 + 2] + ChartMetrics.barInnerGap, 1.0),
          );
        }
        expect(first[3], greaterThan(zero));
        expect(second[3], closeTo(zero, 1e-4));
        expect(first[7], closeTo(zero, 1e-4));
        expect(second[7], greaterThan(zero));
      });

      test('a later bar\'s outline hangs from the baseline too', () {
        final geometry = monthly([
          SeriesPlotSeries(
            data: chartSeriesOf(months.sublist(0, 3), [
              40,
              30,
              -20,
            ], laterFrom: 2),
          ),
        ]);
        final bars = barsOf(geometry);
        final zero = zeroOf(geometry);
        expect(bars.laterRects.length ~/ 4, 1);
        expect(bars.laterRects[1], closeTo(zero, 1e-4));
        expect(bars.laterRects[3], closeTo(geometry.yOf(-20), 1e-4));
        final bounds = bars.later.getBounds();
        expect(bounds.top, closeTo(zero, 1e-4));
        expect(
          bounds.bottom,
          closeTo(geometry.yOf(-20) - ChartMetrics.laterBarStroke / 2, 1e-4),
        );
      });

      test('the dense form keeps a column\'s value farthest from zero', () {
        // Two days a column: 3 beside -5, then 6 beside -2, and so on.
        final all = [for (var d = 399; d >= 0; d--) chartToday - d];
        const values = [3.0, -5.0, 6.0, -2.0];
        SeriesPlotGeometry denseOf(int count) => slotted(
          [
            for (var s = 0; s < count; s++)
              plain(all, [
                for (var i = 0; i < all.length; i++) values[i % values.length],
              ]),
          ],
          startDay: all.first,
          endDay: all.last,
          width: insets + all.length / 2,
        );
        for (final count in [1, 2]) {
          final geometry = denseOf(count);
          final bars = barsOf(geometry);
          expect(bars.dense, isTrue);
          expect(bars.stroked, count > 1);
          expect(ysOf(bars.vertices).toSet(), {
            for (final value in [-5.0, 6.0])
              Float32List.fromList([geometry.yOf(value)]).single,
          }, reason: '$count series');
        }
      });

      test('the dense fill hangs below zero, and an empty column between two '
          'sides of it stays empty', () {
        final all = [for (var d = 365; d >= 0; d--) chartToday - d];
        // Below zero before day 100 and above it from day 101 on; days 50,
        // 100 and 150 hold nothing.
        final kept = [
          for (var i = 0; i < all.length; i++)
            if (i != 50 && i != 100 && i != 150) i,
        ];
        double valueAt(int i) => i < 100
            ? i == 49
                  ? -4.0
                  : -6.0
            : 5.0;
        final geometry = slotted(
          [
            plain(
              [for (final i in kept) all[i]],
              [for (final i in kept) valueAt(i)],
            ),
          ],
          startDay: all.first,
          endDay: all.last,
          width: insets + all.length,
        );
        final fill = barsOf(geometry).bars;
        bool inked(int i, double value, double nudge) => fill.contains(
          Offset(geometry.xOf(all[i]), geometry.yOf(value) + nudge),
        );
        expect(inked(10, -6, -1), isTrue);
        expect(inked(10, -6, 1), isFalse);
        expect(inked(10, 0, -3), isFalse, reason: 'nothing rises');
        expect(inked(50, -4, -1), isTrue, reason: 'the lower neighbour');
        expect(inked(50, -4, 1), isFalse);
        expect(inked(100, 0, 3), isFalse);
        expect(inked(100, 0, -3), isFalse);
        expect(inked(150, 5, 1), isTrue);
        expect(inked(150, 5, -1), isFalse);
      });
    });

    group('later bars (L63)', () {
      final months = slotDays(yearFrom, yearTo, ChartBucket.month);
      final values = [for (var i = 0; i < months.length; i++) 1000.0 + 20 * i];

      test('a later bar is a dashed outline in its rect', () {
        final bars = barsOf(
          slotted(
            [
              SeriesPlotSeries(
                data: chartSeriesOf(months, values, laterFrom: 11),
              ),
            ],
            startDay: yearFrom,
            endDay: yearTo,
            bucket: ChartBucket.month,
          ),
        );
        expect(bars.barRects.length ~/ 4, 11);
        expect(bars.laterRects.length ~/ 4, 2);
        expect(bars.hasLater, isTrue);
        final bounds = bars.later.getBounds();
        final rects = bars.laterRects;
        expect(bounds.left, greaterThanOrEqualTo(rects[0] - 1e-6));
        expect(bounds.right, lessThanOrEqualTo(rects[6] + 1e-6));
        expect(bounds.width, greaterThan(rects[2] - rects[0]));
        // The outline's top is inset by half its stroke.
        expect(
          bounds.top,
          closeTo(
            math.min(rects[1], rects[5]) + ChartMetrics.laterBarStroke / 2,
            1e-6,
          ),
        );
      });

      test('narrower than laterBarMinHollow, one stroke up the centre', () {
        final weeks = slotDays(
          dayOf(2025, 12, 8),
          chartToday,
          ChartBucket.week,
        );
        final bars = barsOf(
          slotted(
            [
              SeriesPlotSeries(
                data: chartSeriesOf(weeks, [
                  for (final _ in weeks) 4.0,
                ], laterFrom: weeks.length - 1),
              ),
            ],
            startDay: weeks.first,
            endDay: chartToday,
            bucket: ChartBucket.week,
          ),
        );
        final rects = bars.laterRects;
        expect(rects[2] - rects[0], lessThan(ChartMetrics.laterBarMinHollow));
        final bounds = bars.later.getBounds();
        expect(bounds.width, 0);
        expect(bounds.left, closeTo((rects[0] + rects[2]) / 2, 1e-6));
      });

      test('none without later values; ordinary bars under Like the rest', () {
        final none = barsOf(
          slotted(
            [plain(months.sublist(0, 11), values.sublist(0, 11))],
            startDay: yearFrom,
            endDay: yearTo,
            bucket: ChartBucket.month,
          ),
        );
        expect(none.hasLater, isFalse);
        expect(none.laterRects, isEmpty);
        // Like the rest: laterFrom is the length, so every bar is measured.
        final alike = barsOf(
          slotted(
            [plain(months, values)],
            startDay: yearFrom,
            endDay: yearTo,
            bucket: ChartBucket.month,
          ),
        );
        expect(alike.barRects.length ~/ 4, 13);
        expect(alike.hasLater, isFalse);
      });

      test('the dense form draws them as the later line, from the last '
          'measured column', () {
        final data = weightYear();
        final days = [
          ...data.days,
          for (var d = 1; d <= 20; d++) chartToday + d,
        ];
        final more = [...data.values, for (var d = 1; d <= 20; d++) 93.0];
        final bars = barsOf(
          slotted(
            [
              SeriesPlotSeries(
                data: chartSeriesOf(days, more, laterFrom: data.days.length),
              ),
            ],
            startDay: chartToday - 365,
            endDay: chartToday + 20,
          ),
        );
        expect(bars.dense, isTrue);
        expect(bars.hasLater, isTrue);
        expect(bars.laterVertices[0], bars.vertices[bars.vertices.length - 2]);
        expect(bars.laterVertices.length ~/ 2, lessThanOrEqualTo(21));
      });
    });

    test('a bar chart\'s axis starts at zero and zero is a line; a line over '
        'months is fitted as a daily line', () {
      final months = slotDays(yearFrom, yearTo, ChartBucket.month);
      final series = [
        plain(months, [for (var i = 0; i < 13; i++) 1000.0 + 20 * i]),
      ];
      final bars = slotted(
        series,
        startDay: yearFrom,
        endDay: yearTo,
        bucket: ChartBucket.month,
      );
      expect(bars.fit.lo, 0);
      expect(bars.fit.ticks.first, 0);
      final line = slotted(
        series,
        startDay: yearFrom,
        endDay: yearTo,
        bucket: ChartBucket.month,
        kind: ChartKind.line,
      );
      expect(line.fit.lo, greaterThan(0));
      expect(line.baseline, isNull);
      expect(line.barGroupWidth, isNull);
    });

    test('the baseline stands in zero\'s gridline: bars stand on its centre, '
        'zero\'s label keeps its y', () {
      final months = slotDays(yearFrom, yearTo, ChartBucket.month);
      final geometry = slotted(
        [
          plain(months, [for (var i = 0; i < 13; i++) 1000.0 + 20 * i]),
        ],
        startDay: yearFrom,
        endDay: yearTo,
        bucket: ChartBucket.month,
      );
      final baseline = geometry.baseline!;
      final bounds = baseline.getBounds();
      expect(bounds.height, ChartMetrics.baselineWidth);
      expect(bounds.width, closeTo(256.7, 1e-4));
      final zeroY = bounds.center.dy;
      expect(zeroY, closeTo(geometry.yOf(0), 0.5));
      expect(geometry.grid.contains(Offset(10, zeroY)), isFalse);
      expect(geometry.gridYs, hasLength(geometry.fit.ticks.length));
      expect(geometry.gridYs.first, closeTo(zeroY, 1e-4));
      expect(geometry.grid.contains(Offset(10, geometry.gridYs[1])), isTrue);
      final rects = barsOf(geometry).barRects;
      for (var i = 3; i < rects.length; i += 4) {
        expect(rects[i], closeTo(zeroY, 1e-4));
      }
    });

    test('daily bars with the average draw it through the slot centres, '
        'none after today', () {
      final data = weightYear();
      final start = chartToday - 30;
      final geometry = slotted(
        [SeriesPlotSeries(data: data, goal: 90)],
        startDay: start,
        endDay: chartToday,
        average: true,
      );
      final bars = barsOf(geometry);
      expect(bars.hasAverage, isTrue);
      expect(bars.goalY, isNotNull);
      final xs = xsOf(bars.averageVertices);
      expect(xs.last, closeTo(geometry.xOf(chartToday), 1e-4));
      for (final x in xs) {
        final slot = (x - ChartMetrics.plotInsetStart) / geometry.slotWidth;
        expect(slot - slot.floor(), closeTo(0.5, 1e-4));
      }
      final off = barsOf(
        slotted(
          [SeriesPlotSeries(data: data)],
          startDay: start,
          endDay: chartToday,
        ),
      );
      expect(off.hasAverage, isFalse);
    });

    test('a line over months bridges an empty month (L69); adjacent months '
        'are joined', () {
      final months = slotDays(yearFrom, yearTo, ChartBucket.month);
      final values = [for (var i = 0; i < months.length; i++) 50.0 + i];
      SeriesPlotLine lineOf(List<int> days, List<double> values) =>
          slotted(
                [plain(days, values)],
                startDay: yearFrom,
                endDay: yearTo,
                bucket: ChartBucket.month,
                kind: ChartKind.line,
              ).marks.single
              as SeriesPlotLine;
      expect(bridgesOf(lineOf(months, values)), 0);
      final holed = [
        for (var i = 0; i < months.length; i++)
          if (i != 6) i,
      ];
      final line = lineOf(
        [for (final i in holed) months[i]],
        [for (final i in holed) values[i]],
      );
      expect(bridgesOf(line), 1);
      // The marks stand at the slots' centres, the dots where they are apart.
      expect(
        xsOf(line.dots).first,
        closeTo(ChartMetrics.plotInsetStart + (256.7 - insets) / 26, 1e-6),
      );

      // A missed week is a gap over weeks, where a daily line's 21-day
      // spacing would join it.
      final weeks = slotDays(weeksFrom, chartToday, ChartBucket.week);
      final weekly = [
        for (var i = 0; i < weeks.length; i++)
          if (i != 5) weeks[i],
      ];
      final weekLine =
          slotted(
                [
                  plain(weekly, [for (final _ in weekly) 3.0]),
                ],
                startDay: weeksFrom,
                endDay: chartToday,
                bucket: ChartBucket.week,
                kind: ChartKind.line,
              ).marks.single
              as SeriesPlotLine;
      expect(bridgesOf(weekLine), 1);
    });

    test('the read bucket: the slot under the finger, across empty slots at '
        'the midpoint, clamped at both ends', () {
      final months = slotDays(yearFrom, yearTo, ChartBucket.month);
      // Jan–Apr and Sep–Dec 2026: December 2025 and May–August are empty.
      final held = [
        for (var i = 1; i < months.length; i++)
          if (i < 5 || i > 8) months[i],
      ];
      final geometry = slotted(
        [
          plain(held, [for (final _ in held) 10.0]),
        ],
        startDay: yearFrom,
        endDay: yearTo,
        bucket: ChartBucket.month,
      );
      final slot = geometry.slotWidth;
      double inside(int s, double at) =>
          ChartMetrics.plotInsetStart + (s + at) * slot;
      expect(geometry.dayNearest(inside(2, 0.1)), months[2]);
      expect(geometry.dayNearest(inside(2, 0.9)), months[2]);
      // April's centre is 4.5 slots in, September's 9.5: they meet at 7.
      expect(geometry.dayNearest(inside(7, -0.01)), months[4]);
      expect(geometry.dayNearest(inside(7, 0.01)), months[9]);
      expect(geometry.dayNearest(-50), months[1]);
      expect(geometry.dayNearest(0), months[1]);
      expect(geometry.dayNearest(500), months[12]);
    });

    test('a daily line keeps time in proportion, whatever the week start', () {
      final series = [year()];
      final start = chartToday - 365;
      final geometry = slotted(
        series,
        startDay: start,
        endDay: chartToday,
        kind: ChartKind.line,
        weekStart: DateTime.sunday,
      );
      expect(geometry.slotted, isFalse);
      expect(geometry.baseline, isNull);
      expect(geometry.barGroupWidth, isNull);
      final inner = 256.7 - insets;
      for (final day in [start, start + 100, chartToday]) {
        expect(
          geometry.xOf(day),
          ChartMetrics.plotInsetStart + (day - start) / 365 * inner,
        );
      }
      expect(geometry.cursorBoxOf(chartToday), isNull);
    });
  });

  group('the date ladder (§3, L7)', () {
    setUpAll(() async {
      TestWidgetsFlutterBinding.ensureInitialized();
      await loadGoldenFonts();
      await initializeDateFormatting('de');
      await initializeDateFormatting('en');
    });

    const style = TextStyle(
      fontFamily: 'Roboto',
      fontSize: 13,
      height: 18 / 13,
      fontFeatures: [FontFeature.tabularFigures()],
    );

    List<ChartDateLabel> labels({
      required int startDay,
      required double width,
      required double scale,
      required String locale,
    }) {
      final geometry = geometryOf(
        [year()],
        startDay: startDay,
        width: width,
        average: false,
      );
      return chartDateLabels(
        startDay: startDay,
        endDay: chartToday,
        width: width,
        xOf: geometry.xOf,
        measure: (text) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textScaler: TextScaler.linear(scale),
            textDirection: TextDirection.ltr,
            maxLines: 1,
          )..layout();
          final measured = painter.width;
          painter.dispose();
          return measured;
        },
        month: (day) => DateFormat.MMM(locale).format(chartDateOfDay(day)),
        monthDay: (day) => DateFormat.MMMd(locale).format(chartDateOfDay(day)),
      );
    }

    // The plot's width at 360 wide for each scale (`plot.md` §7).
    final widths = {1.0: 256.7, 1.3: 252.3, 2.0: 241.9};
    final yearStart = chartRangeFirstDay(ChartRange.y1, chartToday)!;

    test('1Y at 360: six labels at 1.0, four at 1.3 in German, two at 2.0', () {
      expect(
        labels(
          startDay: yearStart,
          width: widths[1.0]!,
          scale: 1.0,
          locale: 'en',
        ).map((l) => l.text),
        ['2026', 'Mar', 'May', 'Jul', 'Sep', 'Nov'],
      );
      final german = labels(
        startDay: yearStart,
        width: widths[1.3]!,
        scale: 1.3,
        locale: 'de',
      );
      expect(german.map((l) => chartDateOfDay(l.day).month), [1, 4, 7, 10]);
      expect(german.first.text, '2026');
      expect(
        labels(
          startDay: yearStart,
          width: widths[2.0]!,
          scale: 2.0,
          locale: 'en',
        ).map((l) => l.text),
        ['2026', 'Jul'],
      );
    });

    test('1M names the 15th with its month, the 22nd, the month and the '
        '8th', () {
      expect(
        labels(
          startDay: chartRangeFirstDay(ChartRange.m1, chartToday)!,
          width: widths[1.0]!,
          scale: 1.0,
          locale: 'en',
        ).map((l) => l.text),
        ['Nov 15', '22', 'Dec', '8'],
      );
    });

    test('1M at 2.0 in German still opens on a day with its month', () {
      final german = labels(
        startDay: chartRangeFirstDay(ChartRange.m1, chartToday)!,
        width: widths[2.0]!,
        scale: 2.0,
        locale: 'de',
      );
      expect(german.map((l) => l.text), ['15. Nov.', 'Dez']);
    });

    test('a row that opens on a month names no day with it', () {
      final start = chartDayOfDate(DateTime.utc(2026, 12));
      expect(
        labels(
          startDay: start,
          width: widths[1.0]!,
          scale: 1.0,
          locale: 'en',
        ).map((l) => l.text),
        ['Dec', '8'],
      );
    });

    test('a row of days keeps a bare day number a month\'s label would '
        'touch, as it did before a week\'s rule (record §14.3)', () {
      // Ten pixels a day from October 25 and fifty a letter: at the last
      // rung "Dec" touches "15", and would fit if "15" made way for it.
      final start = chartDayOfDate(DateTime.utc(2026, 10, 25));
      final placed = chartDateLabels(
        startDay: start,
        endDay: chartDayOfDate(DateTime.utc(2026, 12, 5)),
        width: 410,
        xOf: (day) => (day - start) * 10.0,
        measure: (text) => text.length * 50.0,
        month: (day) => DateFormat.MMM('en').format(chartDateOfDay(day)),
        monthDay: (day) => DateFormat.MMMd('en').format(chartDateOfDay(day)),
      );
      expect(placed.map((l) => l.text), ['Nov', '15']);
    });

    test('ten years name every second year', () {
      expect(
        labels(
          startDay: chartToday - 3650,
          width: widths[1.0]!,
          scale: 1.0,
          locale: 'en',
        ).map((l) => l.text),
        ['2018', '2020', '2022', '2024', '2026'],
      );
    });

    for (final locale in ['en', 'de']) {
      for (final scale in widths.keys) {
        test('$locale at $scale: every range keeps its labels apart and '
            'inside the plot', () {
          for (final range in ChartRange.values) {
            final start =
                chartRangeFirstDay(range, chartToday) ?? chartToday - 3650;
            final placed = labels(
              startDay: start,
              width: widths[scale]!,
              scale: scale,
              locale: locale,
            );
            expect(placed, isNotEmpty, reason: '$range');
            for (var i = 0; i < placed.length; i++) {
              final label = placed[i];
              expect(label.left, greaterThanOrEqualTo(0));
              expect(
                label.left + label.width,
                lessThanOrEqualTo(widths[scale]! + 1e-6),
              );
              if (i > 0) {
                final before = placed[i - 1];
                expect(
                  label.left - (before.left + before.width),
                  greaterThanOrEqualTo(ChartMetrics.axisLabelMinGap - 1e-6),
                  reason: '$range: ${before.text} | ${label.text}',
                );
              }
            }
          }
        });
      }
    }

    group('over weeks and months (bars.md §6)', () {
      int dayOf(int year, int month, [int day = 1]) =>
          chartDayOfDate(DateTime.utc(year, month, day));

      List<String> bucketLabels({
        required int startDay,
        required int endDay,
        required ChartBucket bucket,
        required double width,
        required double scale,
        int weekStart = DateTime.monday,
      }) {
        final series = [
          plain([startDay], [1]),
        ];
        final geometry = SeriesPlotGeometry.build(
          ChartKind.bar,
          series: series,
          fit: SeriesAxisFit.of(
            series,
            startDay: startDay,
            endDay: endDay,
            average: false,
            fromZero: true,
          ),
          startDay: startDay,
          endDay: endDay,
          size: Size(width, ChartMetrics.plotHeight),
          average: false,
          bucket: bucket,
          weekStart: weekStart,
        );
        return [
          for (final label in chartDateLabels(
            startDay: startDay,
            endDay: endDay,
            width: width,
            xOf: geometry.xOf,
            measure: (text) {
              final painter = TextPainter(
                text: TextSpan(text: text, style: style),
                textScaler: TextScaler.linear(scale),
                textDirection: TextDirection.ltr,
                maxLines: 1,
              )..layout();
              final measured = painter.width;
              painter.dispose();
              return measured;
            },
            month: (day) => DateFormat.MMM('en').format(chartDateOfDay(day)),
            monthDay: (day) =>
                DateFormat.MMMd('en').format(chartDateOfDay(day)),
            bucket: bucket,
            weekStart: weekStart,
          ))
            label.text,
        ];
      }

      test('a thirteen-month year names what the daily 1Y row names, '
          'under its bars', () {
        final from = dayOf(2025, 12);
        final to = dayOf(2026, 12, 31);
        List<String> at(double scale) => bucketLabels(
          startDay: from,
          endDay: to,
          bucket: ChartBucket.month,
          width: widths[scale]!,
          scale: scale,
        );
        expect(at(1.0), ['2026', 'Mar', 'May', 'Jul', 'Sep', 'Nov']);
        expect(at(1.3), ['2026', 'Apr', 'Jul', 'Oct']);
        expect(at(2.0), ['2026', 'Jul']);
      });

      test('fifteen months read 2026 Apr Jul Oct 2027 at 1.0, 2026 Jul 2027 '
          'at 2.0', () {
        final from = dayOf(2025, 12);
        final to = dayOf(2027, 2, 28);
        expect(
          bucketLabels(
            startDay: from,
            endDay: to,
            bucket: ChartBucket.month,
            width: 239.6,
            scale: 1.0,
          ),
          ['2026', 'Apr', 'Jul', 'Oct', '2027'],
        );
        expect(
          bucketLabels(
            startDay: from,
            endDay: to,
            bucket: ChartBucket.month,
            width: 207.2,
            scale: 2.0,
          ),
          ['2026', 'Jul', '2027'],
        );
      });

      test('fourteen weeks read Oct Nov Dec at every scale', () {
        for (final (scale, width) in [
          (1.0, 256.2),
          (1.3, 252.3),
          (2.0, 208.5),
        ]) {
          expect(
            bucketLabels(
              startDay: dayOf(2026, 9, 7),
              endDay: chartToday,
              bucket: ChartBucket.week,
              width: width,
              scale: scale,
            ),
            ['Oct', 'Nov', 'Dec'],
            reason: '$scale',
          );
        }
      });

      test('five weeks name each week by its first day, the first with its '
          'month, the week of a 1st by the month', () {
        expect(
          bucketLabels(
            startDay: dayOf(2026, 11, 9),
            endDay: chartToday,
            bucket: ChartBucket.week,
            width: widths[1.0]!,
            scale: 1.0,
          ),
          ['Nov 9', '16', '23', 'Dec', '7'],
        );
      });

      test('five weeks at 1.3 and 2.0 keep their month names', () {
        for (final (scale, width, want) in [
          (1.3, widths[1.3]!, ['Nov 9', '16', '23', 'Dec', '7']),
          (2.0, widths[2.0]!, ['Nov 9', '23', 'Dec', '7']),
        ]) {
          expect(
            bucketLabels(
              startDay: dayOf(2026, 11, 9),
              endDay: chartToday,
              bucket: ChartBucket.week,
              width: width,
              scale: scale,
            ),
            want,
            reason: '$scale',
          );
        }
      });

      test('a month\'s name wins over a bare day number it would touch: '
          '"Nov 9 23 7" named no December', () {
        expect(
          bucketLabels(
            startDay: dayOf(2026, 11, 9),
            endDay: chartToday,
            bucket: ChartBucket.week,
            width: 208.5,
            scale: 2.0,
          ),
          contains('Dec'),
        );
      });

      test('a Sunday week start names each week by its Sunday', () {
        expect(
          bucketLabels(
            startDay: dayOf(2026, 11, 8),
            endDay: dayOf(2026, 12, 19),
            bucket: ChartBucket.week,
            width: widths[1.0]!,
            scale: 1.0,
            weekStart: DateTime.sunday,
          ),
          ['Nov 8', '15', '22', 'Dec', '6', '13'],
        );
      });

      test('a window of one bucket names its slot', () {
        expect(
          bucketLabels(
            startDay: dayOf(2026, 12),
            endDay: dayOf(2026, 12, 31),
            bucket: ChartBucket.month,
            width: widths[1.0]!,
            scale: 1.0,
          ),
          ['Dec'],
        );
        expect(
          bucketLabels(
            startDay: dayOf(2026, 12, 7),
            endDay: chartToday,
            bucket: ChartBucket.week,
            width: widths[1.0]!,
            scale: 1.0,
          ),
          ['Dec 7'],
        );
      });
    });
  });
}
