import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' show PathMetric;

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

/// The widest pitch at which every line of the plot has its label, as the
/// widget sizes the column's text (`polish.md` L112).
double _fullPitch(
  ChartKind kind,
  List<SeriesPlotSeries> series,
  SeriesAxisFit fit,
) => switch (seriesPlotLineLabels(kind, series, fit)) {
  0 => double.infinity,
  final count =>
    (ChartMetrics.plotHeight + ChartMetrics.axisGap) / (count - 0.5),
};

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

  /// The y of each tick that prints, in the axis's order.
  List<double> printedOf(SeriesPlotGeometry geometry) => [
    for (final label in geometry.labels)
      if (label.role == SeriesPlotLabelRole.tick) label.y,
  ];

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
          reason: 'and its line is drawn',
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

    test('days 11 dp apart are joined; 12 and 13 dp apart are dots (L102)', () {
      expect(pair(11).dots, isEmpty);
      expect(pair(11).measuredVertices.length, 4);
      expect(pair(12).dots.length, 4);
      expect(pair(13).dots.length, 4);
    });

    test(
      'days exactly 12 dp apart all are dots, however the division rounds',
      () {
        final line = geometryOf(
          [
            plain(
              [for (var d = 30; d >= 0; d--) chartToday - d],
              [for (var d = 30; d >= 0; d--) 90 + d / 7],
            ),
          ],
          startDay: chartToday - 30,
          width: 30 * 12 + insets,
        ).lines.single;
        expect(line.dots.length ~/ 2, 31);
      },
    );

    test('a month of days is a clean line; its weeks keep their dots', () {
      SeriesPlotLine every(int step) => geometryOf([
        plain(
          [for (var d = 28; d >= 0; d -= step) chartToday - d],
          [for (var d = 28; d >= 0; d -= step) 90 + d / 7],
        ),
      ], startDay: chartToday - 30).lines.single;
      expect(every(1).dots, isEmpty);
      expect(every(7).dots.length ~/ 2, 5);
    });

    test('the line joins the dots, which sit on its vertices, with the trend '
        'on and off', () {
      for (final average in [true, false]) {
        final line = pair(13, average: average);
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
      expect(printedOf(far), printedOf(without));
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
      expect(line.dense, isFalse);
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

    test('later days exactly the spacing apart each have their ring', () {
      for (var days = 3; days <= 60; days++) {
        final geometry = geometryOf(
          [
            SeriesPlotSeries(
              data: chartSeriesOf(
                [for (var d = 0; d <= days; d++) d],
                [for (var d = 0; d <= days; d++) 90],
                laterFrom: 1,
              ),
            ),
          ],
          startDay: 0,
          endDay: days,
          width: insets + days * ChartMetrics.laterDotSpacing,
        );
        expect(
          geometry.lines.single.laterDotCentres,
          hasLength(2 * days),
          reason: '$days days',
        );
      }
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
              expect(a.dense, b.dense, reason: reason);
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
    });
  });

  group('the thinner line of dense values (polish.md L103)', () {
    /// [days] on a plot where one day is one logical pixel.
    SeriesPlotLine lineOf(
      List<int> days, {
      int startDay = 0,
      int endDay = 300,
      int? laterFrom,
    }) => geometryOf(
      [
        SeriesPlotSeries(
          data: chartSeriesOf(days, [
            for (final day in days) 90 + day % 3,
          ], laterFrom: laterFrom),
        ),
      ],
      startDay: startDay,
      endDay: endDay,
      width: endDay - startDay + insets,
    ).lines.single;

    test('days under 2 dp apart on average take it, days 2 apart do not', () {
      expect(lineOf([for (var d = 0; d <= 300; d++) d]).dense, isTrue);
      expect(lineOf([for (var d = 0; d <= 300; d += 2) d]).dense, isFalse);
      // One pair nearer than the rest brings the mean under two.
      expect(lineOf([0, 1, for (var d = 2; d <= 300; d += 2) d]).dense, isTrue);
    });

    test('it is a mean: a cluster in a sparse year is not a dense line', () {
      expect(
        lineOf([for (var d = 0; d < 20; d++) d, 100, 200, 300]).dense,
        isFalse,
      );
    });

    test('by the measured days of the window alone, neither those after today '
        'nor those outside it', () {
      final sparse = [for (var d = 0; d < 150; d += 5) d];
      final daily = [for (var d = 150; d <= 300; d++) d];
      final both = [...sparse, ...daily];
      expect(lineOf(both).dense, isTrue);
      expect(lineOf(both, laterFrom: sparse.length).dense, isFalse);
      expect(lineOf(both, endDay: 149).dense, isFalse);
      expect(lineOf(both, startDay: 150).dense, isTrue);
    });

    test('never for one value or beside another series', () {
      expect(lineOf([10]).dense, isFalse);
      final several = geometryOf([
        SeriesPlotSeries(data: weightYear()),
        SeriesPlotSeries(data: weightYear(seed: 3), slot: 1),
      ], startDay: chartToday - 365);
      expect([for (final line in several.lines) line.dense], [false, false]);
    });
  });

  group('the trend\'s edge over noisy days (polish.md L111)', () {
    /// A year of one value a day, 0 and 100 its first two, each other day's
    /// trend [apart] dp under its value.
    SeriesPlotSeries under(double apart, {int slot = 0, int days = 366}) {
      final trend = Float64List(days);
      final values = Float64List(days);
      // 0 to 100 and a pad of 10 above stand on 180 dp.
      for (var i = 0; i < days; i++) {
        values[i] = i == 0
            ? 0
            : i == 1
            ? 100
            : 50;
        trend[i] = i < 2 ? values[i] : 50 - apart / 180 * 110;
      }
      return SeriesPlotSeries(
        data: ChartSeriesData(
          days: Int32List.fromList([
            for (var d = days - 1; d >= 0; d--) chartToday - d,
          ]),
          values: values,
          average: trend,
        ),
        slot: slot,
      );
    }

    List<bool> edgesOf(
      List<SeriesPlotSeries> series, {
      ChartKind kind = ChartKind.line,
      int days = 365,
      bool average = true,
    }) {
      final fit = SeriesAxisFit.of(
        series,
        startDay: chartToday - days,
        endDay: chartToday,
        average: average,
        fromZero: SeriesPlotGeometry.fitsFromZero(kind),
      );
      final geometry = SeriesPlotGeometry.build(
        kind,
        series: series,
        fit: fit,
        startDay: chartToday - days,
        endDay: chartToday,
        size: const Size(256.7, ChartMetrics.plotHeight),
        average: average,
      );
      return [for (final marks in geometry.marks) marks.averageEdged];
    }

    test('it stands where the days swing wider than two edged strokes: 7 '
        'for one series, 4 for several', () {
      expect(SeriesPlotGeometry.edgedTrendWidth(several: false), 3.5);
      expect(SeriesPlotGeometry.edgedTrendWidth(several: true), 2);
      expect(ChartMetrics.trendEdgeSwing, 2);
      expect(edgesOf([under(6.9)]), [false]);
      expect(edgesOf([under(7.1)]), [true]);
      expect(edgesOf([under(3.9), under(4.1, slot: 1)]), [false, true]);
    });

    test('a noisy year has it, its own month and four calm lines have not', () {
      SeriesPlotSeries noisy(int slot, {double swing = 6}) => SeriesPlotSeries(
        data: chartSeriesOf(
          [for (var d = 365; d >= 0; d--) chartToday - d],
          [
            for (var d = 365; d >= 0; d--)
              90 + 10 * slot + swing * (d * 7 % 11 / 5 - 1),
          ],
        ),
        slot: slot,
      );
      expect(edgesOf([noisy(0)]), [true]);
      expect(edgesOf([noisy(0)], days: 30), [false], reason: '8 dp apart');
      expect(edgesOf([noisy(0), noisy(1)]), [true, true]);
      expect(
        edgesOf([for (var slot = 0; slot < 4; slot++) noisy(slot, swing: 0.1)]),
        [false, false, false, false],
      );
    });

    test('on bars only where they are strokes, and never without a trend', () {
      const bar = ChartKind.bar;
      final swinging = [under(30), under(30, slot: 1)];
      expect(edgesOf(swinging, kind: bar), [true, true]);
      expect(edgesOf([under(0.1), under(30)], kind: bar), [false, true]);
      expect(edgesOf([under(30)], kind: bar), [false], reason: 'filled');
      expect(edgesOf(swinging, kind: bar, days: 30), [false, false]);
      expect(edgesOf(swinging, kind: bar, days: 91), [
        false,
        false,
      ], reason: 'strokes 2.6 apart: dense, and still not a mass');
      for (final kind in ChartKind.values) {
        expect(edgesOf(swinging, kind: kind, average: false), [false, false]);
      }
    });

    test('a year without values, and one of a single day, have none', () {
      expect(edgesOf([plain(const [], const [])]), isEmpty);
      expect(
        edgesOf([
          plain([chartToday], [5]),
        ]),
        [false],
      );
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

    /// Four figures that stand apart on an axis from zero too.
    const spread = [
      SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: 60.37),
      SeriesPlotLevel(kind: SeriesPlotLevelKind.median, value: 45.1),
      SeriesPlotLevel(kind: SeriesPlotLevelKind.low, value: 31.2),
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
      for (final (kind, levels) in [
        (ChartKind.line, every),
        (ChartKind.bar, spread),
      ]) {
        for (final ratio in [1.0, 2.625, 3.0]) {
          final geometry = build(
            [weight(levels)],
            kind: kind,
            devicePixelRatio: ratio,
          );
          final marks = geometry.marks.single;
          expect(marks.levelYs, hasLength(levels.length));
          for (final (at, level) in levels.indexed) {
            final y = marks.levelYs[at];
            final half =
                geometry.snapWidth(switch (level.kind) {
                  SeriesPlotLevelKind.mean ||
                  SeriesPlotLevelKind.median => ChartMetrics.statLineWidth,
                  SeriesPlotLevelKind.low ||
                  SeriesPlotLevelKind.high => ChartMetrics.extremesDotWidth,
                }) /
                2;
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

    /// Each dash of [path], its start and its length.
    List<(double, double)> dashesOf(Path path) => [
      for (final dash in path.computeMetrics())
        if (dash.extractPath(0, dash.length).getBounds() case final bounds)
          (
            (bounds.left * 1000).round() / 1000,
            (bounds.width * 1000).round() / 1000,
          ),
    ];

    test('the average is long dashes and the median short ones, both from '
        'x = 0 across the plot (L93)', () {
      Path pathOf(SeriesPlotLevelKind kind) {
        final marks = build([
          weight([SeriesPlotLevel(kind: kind, value: 93)]),
        ]).marks.single;
        expect(marks.levelDots, isNull, reason: kind.name);
        expect(
          marks.levels!.getBounds().right,
          inInclusiveRange(width - 4, width + 1e-3),
          reason: kind.name,
        );
        return marks.levels!;
      }

      expect(dashesOf(pathOf(SeriesPlotLevelKind.mean)).take(3), [
        (0.0, 10.0),
        (14.0, 10.0),
        (28.0, 10.0),
      ]);
      expect(dashesOf(pathOf(SeriesPlotLevelKind.median)).take(3), [
        (0.0, 4.0),
        (8.0, 4.0),
        (16.0, 4.0),
      ]);
    });

    test('the low and the high are round dots, a whole one at each edge and '
        'the rest about 4 apart (L93)', () {
      for (final kind in [SeriesPlotLevelKind.low, SeriesPlotLevelKind.high]) {
        final marks = build([
          weight([SeriesPlotLevel(kind: kind, value: 93)]),
        ]).marks.single;
        expect(marks.levels, isNull, reason: kind.name);
        final xs = xsOf(marks.levelDots!);
        // (256.7 - 1.5) / 4 is 63.8: 64 spaces, 65 dots.
        expect(xs, hasLength(65), reason: kind.name);
        expect(xs.first, closeTo(0.75, 1e-4));
        expect(xs.last, closeTo(width - 0.75, 1e-4));
        for (var k = 1; k < xs.length; k++) {
          expect(xs[k] - xs[k - 1], closeTo(255.2 / 64, 1e-3));
        }
        expect(
          ysOf(marks.levelDots!).toSet().single,
          closeTo(marks.levelYs.single, 1e-4),
        );
      }
    });

    test('dots keep whole edges at any width, and none where there is no room '
        'for one', () {
      for (final (width, count) in [
        (3.0, 2),
        (5.5, 2),
        (24.0, 7),
        (247.0, 62),
      ]) {
        final dots = <double>[];
        dotLevel(dots, width, 6);
        expect(dots, hasLength(2 * count), reason: '$width');
        expect(dots.first, 0.75);
        expect(dots[dots.length - 2], closeTo(width - 0.75, 1e-9));
      }
      final none = <double>[];
      dotLevel(none, 0, 6);
      expect(none, isEmpty);
    });

    test('on one pixel row one pattern is drawn, the average before the '
        'median before the low and the high, however they are listed', () {
      const mean = SeriesPlotLevelKind.mean;
      const median = SeriesPlotLevelKind.median;
      const low = SeriesPlotLevelKind.low;
      const high = SeriesPlotLevelKind.high;
      const long = (0.0, 10.0);
      const short = (0.0, 4.0);
      for (final kind in ChartKind.values) {
        for (final (levels, first, dots) in [
          ([(median, 94.001), (mean, 94.0)], long, 0),
          ([(high, 94.0), (low, 94.0), (median, 94.0)], short, 0),
          ([(low, 94.0), (mean, 94.0), (high, 97.0)], long, 1),
          ([(high, 94.0), (low, 94.0)], null, 1),
          ([(low, 92.0), (high, 97.0)], null, 2),
        ]) {
          final marks = build([
            weight([
              for (final (kind, value) in levels)
                SeriesPlotLevel(kind: kind, value: value),
            ]),
          ], kind: kind).marks.single;
          final reason = '${kind.name}, $levels';
          // Every line has a y: it is named, though another is drawn.
          expect(marks.levelYs, hasLength(levels.length), reason: reason);
          final dashes = marks.levels == null
              ? const <(double, double)>[]
              : dashesOf(marks.levels!);
          expect(dashes.firstOrNull, first, reason: reason);
          if (first != null) {
            // One line's dashes alone, none lying in another's gaps.
            for (var k = 1; k < dashes.length; k++) {
              expect(
                dashes[k].$1 - dashes[k - 1].$1,
                closeTo(first.$2 + 4, 1e-2),
                reason: reason,
              );
            }
          }
          expect(
            ysOf(marks.levelDots ?? Float32List(0)).toSet(),
            hasLength(dots),
            reason: reason,
          );
        }
        // Apart, both are drawn, each from x = 0.
        final apart = build([
          weight(const [
            SeriesPlotLevel(kind: median, value: 90),
            SeriesPlotLevel(kind: mean, value: 94),
          ]),
        ], kind: kind).marks.single;
        expect(
          dashesOf(apart.levels!).where((dash) => dash.$1 == 0),
          unorderedEquals([long, short]),
          reason: kind.name,
        );
      }
    });

    test('a flat line with less than 1.5 dp of ground to the goal, a reference '
        'line or a flat line before it is drawn by that one alone, and both '
        'are where they stand clear (polish.md L108)', () {
      // The fewest whole device pixels that are 1.5 dp or more; 2.667 is how
      // a device says 2 2/3, where four are 1.4998.
      const clearFrom = [(1.0, 2), (2.0, 3), (2.625, 4), (2.667, 4), (3.0, 5)];
      const mean = SeriesPlotLevelKind.mean;
      const median = SeriesPlotLevelKind.median;
      const low = SeriesPlotLevelKind.low;
      const goal = 'goal';
      const reference = 'reference';
      double widthOf(Object line) => switch (line) {
        goal => ChartMetrics.goalLineWidth,
        reference => ChartMetrics.referenceLineWidth,
        low => ChartMetrics.extremesDotWidth,
        _ => ChartMetrics.statLineWidth,
      };
      for (final kind in ChartKind.values) {
        for (final (ratio, least) in clearFrom) {
          SeriesPlotGeometry holding(Map<Object, double> lines) => build(
            [
              SeriesPlotSeries(
                data: weightYear(),
                goal: lines[goal],
                levels: [
                  for (final MapEntry(:key, :value) in lines.entries)
                    if (key is SeriesPlotLevelKind)
                      SeriesPlotLevel(kind: key, value: value),
                ],
              ),
            ],
            kind: kind,
            devicePixelRatio: ratio,
            references: [
              if (lines[reference] case final value?)
                SeriesPlotReference(value: value),
            ],
          );
          double yOf(SeriesPlotGeometry geometry, Object line) =>
              switch (line) {
                goal => geometry.marks.single.goalY!,
                reference => geometry.referenceYs.single!,
                _ => geometry.marks.single.levelYs.first,
              };
          int flatLinesOf(SeriesPlotGeometry geometry) =>
              (geometry.marks.single.levels == null
                  ? 0
                  : dashesOf(
                      geometry.marks.single.levels!,
                    ).where((dash) => dash.$1 == 0).length) +
              ysOf(
                geometry.marks.single.levelDots ?? Float32List(0),
              ).toSet().length;

          final bare = holding(const {});
          // The middle of a pixel row near the plot's, so a step of whole
          // pixels lands whole.
          final from = ((100 * ratio).floor() + 0.5) / ratio;
          double valueAt(double y) =>
              bare.fit.hi -
              (y - ChartMetrics.plotInsetTop) /
                  (ChartMetrics.plotHeight -
                      ChartMetrics.plotInsetTop -
                      ChartMetrics.plotInsetBottom) *
                  (bare.fit.hi - bare.fit.lo);
          for (final (first, second) in <(Object, Object)>[
            (mean, median),
            (goal, median),
            (reference, mean),
            (mean, low),
            (goal, low),
          ]) {
            final clears = <int>{};
            for (var apart = 0.0; apart <= 12; apart += 0.5) {
              final one = {first: valueAt(from)};
              final other = {second: valueAt(from + apart / ratio)};
              final firstY = yOf(holding(one), first);
              final alone = holding(other);
              final secondY = yOf(alone, second);
              // Whole device pixels of ground between the two strokes.
              final clear =
                  (((firstY - secondY).abs() -
                              (bare.snapWidth(widthOf(first)) +
                                      bare.snapWidth(widthOf(second))) /
                                  2) *
                          ratio)
                      .round();
              clears.add(clear);
              final near = clear < least;
              final both = holding({...one, ...other});
              final reason =
                  '${kind.name} at $ratio: $second $clear px clear of $first';
              expect(both.fit.lo, bare.fit.lo, reason: reason);
              expect(yOf(both, first), closeTo(firstY, 1e-9), reason: reason);
              expect(
                flatLinesOf(both),
                (first is SeriesPlotLevelKind ? 1 : 0) + (near ? 0 : 1),
                reason: reason,
              );
              // Its label's line is the one there is.
              expect(
                both.marks.single.levelYs.last,
                closeTo(near ? firstY : secondY, 1e-9),
                reason: reason,
              );
            }
            expect(clears, containsAll([0, least - 1, least]));
          }
        }
      }
    });

    test('a line that gives way stands at the nearest there is by value, '
        'chosen once every one is drawn, so none turns their order over', () {
      const mean = SeriesPlotLevelKind.mean;
      const median = SeriesPlotLevelKind.median;
      const high = SeriesPlotLevelKind.high;
      for (final kind in ChartKind.values) {
        final bare = build([weight(const [])], kind: kind, devicePixelRatio: 3);
        final fit = bare.fit;
        double valueAt(double y) =>
            fit.hi - (y - ChartMetrics.plotInsetTop) / 180 * (fit.hi - fit.lo);
        // The average is held against the goal before the median, which then
        // stands nearer to it, is drawn; the high above it is held against both.
        final marks = build(
          [
            SeriesPlotSeries(
              data: weightYear(),
              goal: valueAt(100),
              levels: [
                SeriesPlotLevel(kind: high, value: valueAt(102.3)),
                SeriesPlotLevel(kind: mean, value: valueAt(102.5)),
                SeriesPlotLevel(kind: median, value: valueAt(104)),
              ],
            ),
          ],
          kind: kind,
          devicePixelRatio: 3,
        ).marks.single;
        final [highY, meanY, medianY] = marks.levelYs;
        expect(medianY, closeTo(104, 0.4), reason: kind.name);
        expect((highY, meanY), (medianY, medianY), reason: kind.name);

        // Half-way between two, the upper one.
        for (final (upper, lower) in [(97.8, 102.2), (102.2, 97.8)]) {
          final between = build(
            [
              SeriesPlotSeries(
                data: weightYear(),
                goal: valueAt(upper),
                levels: [
                  SeriesPlotLevel(
                    kind: mean,
                    value: (valueAt(upper) + valueAt(lower)) / 2,
                  ),
                ],
              ),
            ],
            kind: kind,
            devicePixelRatio: 3,
            references: [SeriesPlotReference(value: valueAt(lower))],
          ).marks.single;
          expect(between.levels, isNull);
          expect(between.levelYs.single, closeTo(97.8, 0.4));
        }
      }
    });

    test('two series at one level each draw theirs: the rule is within a '
        'series', () {
      final geometry = build([
        weight(every.sublist(0, 1)),
        weight(const [
          SeriesPlotLevel(kind: SeriesPlotLevelKind.median, value: 93.37),
        ], slot: 1),
      ]);
      final [one, two] = geometry.marks;
      expect(one.levelYs, two.levelYs);
      expect(one.levels, isNotNull);
      expect(two.levels, isNotNull);
    });

    test('a goal and a reference line are solid across the plot (L93)', () {
      for (final kind in ChartKind.values) {
        final geometry = build(
          [SeriesPlotSeries(data: weightYear(), goal: 92)],
          kind: kind,
          references: const [SeriesPlotReference(value: 93)],
        );
        for (final path in [
          geometry.marks.single.goal,
          geometry.referencePath!,
        ]) {
          final (start, length) = dashesOf(path).single;
          expect(start, 0, reason: kind.name);
          expect(length, closeTo(width, 1e-2), reason: kind.name);
        }
      }
    });

    test('they leave the axis and the values alone, and none adds no path', () {
      for (final kind in ChartKind.values) {
        final without = build([weight(const [])], kind: kind);
        final lined = build([weight(every)], kind: kind);
        expect((lined.fit.lo, lined.fit.hi), (without.fit.lo, without.fit.hi));
        expect(lined.fit.ticks, without.fit.ticks);
        // A gridline goes with its number, where a line's label needs the room.
        expect(printedOf(without), containsAll(printedOf(lined)));
        expect(lined.marks.single.days, without.marks.single.days);
        expect(lined.marks.single.levels, isNotNull);
        expect(lined.marks.single.levelDots, isNotNull);
        expect(without.marks.single.levels, isNull);
        expect(without.marks.single.levelDots, isNull);
        expect(without.marks.single.levelYs, isEmpty);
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

    test('over filled bars every line lies whole across the plot, however near '
        'another or the baseline (L90)', () {
      SeriesPlotGeometry overBars(
        List<double> means, {
        double? goal,
        List<double> references = const [],
      }) => build(
        [
          SeriesPlotSeries(
            data: chartSeriesOf(
              [for (var d = 30; d >= 0; d--) chartToday - d],
              [for (var d = 30; d >= 0; d--) d.isEven ? 100 : 10],
            ),
            goal: goal,
            levels: [
              for (final value in means)
                SeriesPlotLevel(kind: SeriesPlotLevelKind.mean, value: value),
            ],
          ),
        ],
        kind: ChartKind.bar,
        references: [
          for (final value in references) SeriesPlotReference(value: value),
        ],
      );

      final plain = overBars(const [50]);
      expect(plain.filled, isTrue);
      final dashes = dashesOf(plain.marks.single.levels!);
      expect(dashes, hasLength(19), reason: 'one each 14 dp of 256.7');
      for (final near in [53.0, 55.0]) {
        final crowded = overBars(
          const [50],
          goal: near,
          references: [near, 90, 0],
        );
        final marks = crowded.marks.single;
        expect(dashesOf(marks.levels!), dashes, reason: '$near');
        final (start, length) = dashesOf(marks.goal).single;
        expect(start, 0, reason: '$near');
        expect(length, closeTo(width, 1e-2), reason: '$near');
        final lines = dashesOf(crowded.referencePath!);
        expect(lines, hasLength(3), reason: '$near');
        for (final (start, length) in lines) {
          expect(start, 0, reason: '$near');
          expect(length, closeTo(width, 1e-2), reason: '$near');
        }
      }
      final onZero = overBars(const [0]);
      expect(dashesOf(onZero.marks.single.levels!), dashes);
      expect(
        onZero.marks.single.levelYs.single,
        closeTo(onZero.baseline!.getBounds().center.dy, 1),
      );
    });
  });

  group('the label column (polish.md §7, §8)', () {
    const size = Size(200, ChartMetrics.plotHeight);
    const kinds = SeriesPlotLevelKind.values;

    /// Ten days from [low] to [high] in each series, one goal and the figures
    /// of the four flat lines each.
    SeriesPlotGeometry build({
      ChartKind kind = ChartKind.line,
      double low = 10,
      double high = 20,
      List<double?> goals = const [null],
      List<double> levels = const [],
      List<double> references = const [],
      double pitch = 18,
      double ratio = 1,
    }) {
      final series = [
        for (final (slot, goal) in goals.indexed)
          SeriesPlotSeries(
            data: chartSeriesOf(
              [for (var d = 0; d < 10; d++) d],
              [for (var d = 0; d < 10; d++) low + (high - low) * d / 9],
            ),
            slot: slot,
            goal: goal,
            levels: [
              for (final (at, value) in levels.indexed)
                SeriesPlotLevel(kind: kinds[at], value: value),
            ],
          ),
      ];
      final lines = [
        for (final value in references) SeriesPlotReference(value: value),
      ];
      final fit = SeriesAxisFit.of(
        series,
        startDay: 0,
        endDay: 9,
        average: false,
        references: lines,
        fromZero: SeriesPlotGeometry.fitsFromZero(kind),
      );
      return SeriesPlotGeometry.build(
        kind,
        series: series,
        fit: fit,
        startDay: 0,
        endDay: 9,
        size: size,
        average: false,
        references: lines,
        devicePixelRatio: ratio,
        labelPitch: math.min(pitch, _fullPitch(kind, series, fit)),
      );
    }

    List<SeriesPlotLabel> of(
      SeriesPlotGeometry geometry,
      SeriesPlotLabelRole role,
    ) => [
      for (final label in geometry.labels)
        if (label.role == role) label,
    ];

    /// Each leader's two ends, in the column's order.
    List<(Offset, Offset)> leadersOf(SeriesPlotGeometry geometry) => [
      for (final one in geometry.leaders?.computeMetrics() ?? <PathMetric>[])
        (
          one.getTangentForOffset(0)!.position,
          one.getTangentForOffset(one.length)!.position,
        ),
    ];

    /// Each gridline's centre.
    List<double> gridOf(SeriesPlotGeometry geometry) => [
      for (final one in geometry.grid.computeMetrics())
        one.extractPath(0, one.length).getBounds().center.dy,
    ];

    /// What holds of every column, whatever stands in it.
    void check(
      SeriesPlotGeometry geometry,
      String reason, {
      List<double> references = const [],
    }) {
      final pitch = geometry.labelPitch;
      final lines = [
        for (final label in geometry.labels)
          if (label.role != SeriesPlotLabelRole.tick) label,
      ];
      final series = [for (final marks in geometry.marks) marks.series];
      expect(
        lines,
        hasLength(
          seriesPlotLineLabels(
            geometry.baseline == null ? ChartKind.line : ChartKind.bar,
            series,
            geometry.fit,
          ),
        ),
        reason: reason,
      );
      double valueOf(SeriesPlotLabel label) => switch (label.role) {
        SeriesPlotLabelRole.goal => series[label.index].goal!,
        SeriesPlotLabelRole.level => series.single.levels[label.index].value,
        SeriesPlotLabelRole.reference => references[label.index],
        SeriesPlotLabelRole.zero ||
        SeriesPlotLabelRole.tick => geometry.fit.ticks[label.index],
      };
      for (final (at, label) in lines.indexed) {
        // Its box ends where the date row begins at the latest (L113).
        expect(
          label.placedY,
          inInclusiveRange(-1e-6, size.height + 4 - pitch / 2 + 1e-6),
          reason: reason,
        );
        if (at == 0) continue;
        expect(
          valueOf(label),
          lessThanOrEqualTo(valueOf(lines[at - 1])),
          reason: reason,
        );
        expect(
          label.placedY - lines[at - 1].placedY,
          greaterThanOrEqualTo(pitch - 1e-6),
          reason: reason,
        );
        // As their lines stand, but for what the snap of two widths turns.
        expect(
          label.y - lines[at - 1].y,
          greaterThanOrEqualTo(-1 / geometry.devicePixelRatio - 1e-6),
          reason: reason,
        );
      }
      final printed = printedOf(geometry);
      for (final y in printed) {
        for (final label in lines) {
          expect(
            (label.placedY - y).abs(),
            greaterThanOrEqualTo(pitch),
            reason: reason,
          );
        }
      }
      final grid = gridOf(geometry);
      expect(grid, hasLength(printed.length), reason: reason);
      for (final (at, y) in printed.indexed) {
        expect(grid[at], closeTo(y, 1e-3), reason: reason);
      }
      final moved = [
        for (final label in lines)
          if ((label.placedY - label.y).abs() > ChartMetrics.levelLabelShift)
            label,
      ];
      final leaders = leadersOf(geometry);
      expect(leaders, hasLength(moved.length), reason: reason);
      for (final (at, (start, end)) in leaders.indexed) {
        expect(start.dx, closeTo(size.width, 1e-3), reason: reason);
        expect(
          start.dy,
          closeTo(moved[at].y, 1 / geometry.devicePixelRatio + 1e-3),
          reason: reason,
        );
        // Fanned out or side by side, never crossed.
        if (at > 0) {
          expect(
            start.dy,
            greaterThanOrEqualTo(leaders[at - 1].$1.dy),
            reason: reason,
          );
        }
        expect(end.dx, closeTo(size.width + 6, 1e-3), reason: reason);
        expect(end.dy, closeTo(moved[at].placedY, 1e-3), reason: reason);
      }
    }

    test('labels keep a pitch between them and stay on the plot; a gridline '
        'stands for each tick that prints and no other; a leader for each '
        'label moved more than 2 (L95, L100)', () {
      final random = math.Random(19);
      double some() => 10 + random.nextDouble() * 10;
      var led = 0;
      var hidden = 0;
      for (var round = 0; round < 300; round++) {
        // Half of them crowd into a tenth of the values' span.
        final close = round.isEven;
        final centre = some();
        double value() => close ? centre + (random.nextDouble() - 0.5) : some();
        final several = round % 5 == 4;
        final references = [
          for (var at = random.nextInt(7); at > 0; at--) value(),
        ];
        final geometry = build(
          kind: round % 3 == 0 ? ChartKind.bar : ChartKind.line,
          low: round % 7 == 0 ? -20 : 10,
          goals: [for (var at = 0; at < (several ? 4 : 1); at++) value()],
          levels: [for (final _ in kinds) value()],
          references: references,
          pitch: round % 4 < 2 ? 18 : 18 * 1.3,
          ratio: [1.0, 2.625, 3.0][round % 3],
        );
        check(geometry, 'round $round', references: references);
        expect(
          of(geometry, SeriesPlotLabelRole.goal),
          hasLength(several ? 4 : 1),
          reason: 'round $round',
        );
        expect(
          of(geometry, SeriesPlotLabelRole.level),
          hasLength(several ? 0 : 4),
          reason: 'round $round',
        );
        if (geometry.leaders != null) led++;
        if (printedOf(geometry).length < geometry.fit.ticks.length) hidden++;
      }
      expect(led, greaterThan(100));
      expect(hidden, greaterThan(100));
    });

    test('far apart, each stands at its line and none has a leader', () {
      final geometry = build(levels: [15, 13, 10, 20]);
      for (final label in of(geometry, SeriesPlotLabelRole.level)) {
        expect(label.placedY, closeTo(label.y, 1e-9));
        expect(
          label.y,
          closeTo(geometry.marks.single.levelYs[label.index], 1e-9),
        );
      }
      expect(geometry.leaders, isNull);
      check(geometry, 'apart');
    });

    test('all at one value: a pitch apart around their line, in the order '
        'average, median, low, high', () {
      final geometry = build(levels: [15, 15, 15, 15]);
      final labels = of(geometry, SeriesPlotLabelRole.level);
      expect([
        for (final label in labels)
          geometry.marks.single.series.levels[label.index].kind,
      ], kinds);
      final middle =
          labels.fold(0.0, (sum, label) => sum + label.y) / labels.length;
      for (final (at, label) in labels.indexed) {
        expect(label.placedY, closeTo(middle + (at - 1.5) * 18, 1e-6));
      }
      expect(leadersOf(geometry), hasLength(4));
    });

    test('two on one pixel row are named in their values\' order, whichever '
        'comes first in the chart\'s', () {
      for (final (average, median) in [(15.3, 15.301), (15.301, 15.3)]) {
        final geometry = build(levels: [average, median]);
        final [upper, lower] = of(geometry, SeriesPlotLabelRole.level);
        expect(upper.y, lower.y);
        final levels = geometry.marks.single.series.levels;
        expect(
          levels[upper.index].value,
          greaterThan(levels[lower.index].value),
        );
      }
    });

    test('a mean that only its rounding parts from the others is at their '
        'value: thirty days of 92.1 are named in the order of the kinds', () {
      final data = chartSeriesOf(
        [for (var d = 0; d < 30; d++) d],
        [for (var d = 0; d < 30; d++) 92.1],
      );
      final facts = data.factsBetween(0, 29);
      expect(facts.average, isNot(facts.median));
      final series = [
        SeriesPlotSeries(
          data: data,
          levels: [
            for (final (at, value) in [
              facts.average!,
              facts.median!,
              facts.low!,
              facts.high!,
            ].indexed)
              SeriesPlotLevel(kind: kinds[at], value: value),
          ],
        ),
      ];
      final geometry = SeriesPlotGeometry.build(
        ChartKind.line,
        series: series,
        fit: SeriesAxisFit.of(series, startDay: 0, endDay: 29, average: false),
        startDay: 0,
        endDay: 29,
        size: size,
        average: false,
        devicePixelRatio: 2.625,
      );
      expect([
        for (final label in of(geometry, SeriesPlotLabelRole.level))
          kinds[label.index],
      ], kinds);
    });

    test('a mean that rounding leaves a hair off zero stands at zero: over '
        'bars the average is named above "0" from either side of it', () {
      for (final mean in [5.5e-17, -5.5e-17]) {
        final series = [
          SeriesPlotSeries(
            data: chartSeriesOf(
              [for (var d = 0; d < 10; d++) d],
              [for (var d = 0; d < 10; d++) d.isEven ? 12 : -12],
            ),
            levels: [SeriesPlotLevel(kind: kinds.first, value: mean)],
          ),
        ];
        final geometry = SeriesPlotGeometry.build(
          ChartKind.bar,
          series: series,
          fit: SeriesAxisFit.of(
            series,
            startDay: 0,
            endDay: 9,
            average: false,
            fromZero: true,
          ),
          startDay: 0,
          endDay: 9,
          size: size,
          average: false,
          devicePixelRatio: 3,
        );
        expect(
          [
            for (final label in geometry.labels)
              if (label.role != SeriesPlotLabelRole.tick) label.role,
          ],
          [SeriesPlotLabelRole.level, SeriesPlotLabelRole.zero],
          reason: '$mean',
        );
      }
    });

    test('lines a spike presses onto one row are named in their values\' '
        'order: a goal of 60 under a median of 85 and a low of 70', () {
      for (final kind in ChartKind.values) {
        final series = [
          SeriesPlotSeries(
            data: chartSeriesOf(
              [for (var d = 0; d < 10; d++) d],
              [70, 80, 85, 90, 500000, 85, 85, 80, 90, 95],
            ),
            goal: 60,
            levels: [
              for (final (at, value) in [50075.0, 85.0, 70.0, 500000.0].indexed)
                SeriesPlotLevel(kind: kinds[at], value: value),
            ],
          ),
        ];
        final geometry = SeriesPlotGeometry.build(
          kind,
          series: series,
          fit: SeriesAxisFit.of(
            series,
            startDay: 0,
            endDay: 9,
            average: false,
            fromZero: SeriesPlotGeometry.fitsFromZero(kind),
          ),
          startDay: 0,
          endDay: 9,
          size: size,
          average: false,
          devicePixelRatio: 3,
        );
        expect(
          [
            for (final label in geometry.labels)
              if (label.role == SeriesPlotLabelRole.level)
                kinds[label.index].name
              else if (label.role != SeriesPlotLabelRole.tick)
                label.role.name,
          ],
          [
            'high',
            'mean',
            'median',
            'low',
            'goal',
            if (kind == ChartKind.bar) 'zero',
          ],
          reason: kind.name,
        );
        check(geometry, kind.name);
      }
    });

    test('lines that give way send each leader from the nearest there is, on '
        'the row it stands on, whatever the axis', () {
      const references = [74.22];
      var gave = 0;
      for (var span = 20.0; span < 400; span *= 1.03) {
        final geometry = build(
          low: 75 - span,
          high: 76,
          goals: [75.93],
          levels: [74.82, 75.342, 74.9, 75.356],
          references: references,
          ratio: 3,
        );
        check(geometry, '$span', references: references);
        final [_, median, _, high] = geometry.marks.single.levelYs;
        expect(high, lessThanOrEqualTo(median), reason: '$span');
        if (geometry.marks.single.levels == null) gave++;
      }
      expect(gave, greaterThan(10));
    });

    test('a label moved 2 has no leader, one moved 2.5 has', () {
      final fit = build().fit;
      double valueAt(double y) => fit.hi - (y - 12) / 180 * (fit.hi - fit.lo);
      for (final (apart, led) in [(14, false), (13, true)]) {
        // Lines [apart] want a pitch of 18: each label gives half the rest.
        final geometry = build(
          levels: [valueAt(100.5), valueAt(100.5 + apart)],
        );
        final labels = of(geometry, SeriesPlotLabelRole.level);
        expect([
          for (final label in labels) (label.placedY - label.y).abs(),
        ], everyElement(closeTo((18 - apart) / 2, 1e-9)));
        expect([for (final label in labels) label.led], [led, led]);
        expect(leadersOf(geometry), hasLength(led ? 2 : 0));
      }
    });

    test('moved 2 or less it has no leader', () {
      var small = 0;
      for (var by = 0.0; by < 2; by += 0.01) {
        final geometry = build(levels: [15, 13.5 + by / 4]);
        for (final label in of(geometry, SeriesPlotLabelRole.level)) {
          final shift = (label.placedY - label.y).abs();
          if (shift > 0.1 && shift <= 2) small++;
        }
        check(geometry, '$by');
      }
      expect(small, greaterThan(0));
    });

    test('at the plot\'s edge a block turns back onto it', () {
      final geometry = build(levels: [20, 20, 20, 20], goals: [20]);
      final placed = [
        for (final label in geometry.labels)
          if (label.role != SeriesPlotLabelRole.tick) label.placedY,
      ];
      expect(placed, [0, 18, 36, 54, 72]);
      check(geometry, 'edge');
    });

    test('the most lines there can be, twelve, all have their label, from '
        'the plot\'s top to the date row (L112, L113)', () {
      final references = [12.0, 14.0, 11.0, 19.0, 17.0, 16.0];
      final geometry = build(
        kind: ChartKind.bar,
        goals: [18],
        levels: [15, 13, 10, 20],
        references: references,
        pitch: 18 * 1.3,
      );
      expect(geometry.labelPitch, closeTo(204 / 11.5, 1e-9));
      final lines = [
        for (final label in geometry.labels)
          if (label.role != SeriesPlotLabelRole.tick) label,
      ];
      expect(lines, hasLength(12));
      expect(lines.first.placedY, closeTo(0, 1e-6));
      expect(
        lines.last.placedY + geometry.labelPitch / 2,
        closeTo(ChartMetrics.plotHeight + ChartMetrics.axisGap, 1e-6),
      );
      expect(
        of(geometry, SeriesPlotLabelRole.reference).map((label) => label.index),
        unorderedEquals([0, 1, 2, 3, 4, 5]),
      );
      expect(geometry.referenceYs, everyElement(isNotNull));
      expect(
        geometry.referencePath!.computeMetrics(),
        hasLength(references.length),
      );
      check(geometry, 'full', references: references);
    });

    test('zero is a label of a bar chart alone, and moves apart from a low '
        'beside it while the baseline stays', () {
      final bars = build(kind: ChartKind.bar, levels: [15, 13, 0.2, 20]);
      final zero = of(bars, SeriesPlotLabelRole.zero).single;
      expect(zero.y, closeTo(bars.baseline!.getBounds().center.dy, 1e-3));
      expect(zero.placedY, greaterThan(zero.y));
      check(bars, 'bars');

      final line = build(low: -10, high: 10);
      expect(of(line, SeriesPlotLabelRole.zero), isEmpty);
      expect(gridOf(line), hasLength(line.fit.ticks.length));
    });

    test('an empty range has no label, no leader and no gridline', () {
      final geometry = geometryOf(
        [
          plain([0], [5]),
        ],
        startDay: 3,
        endDay: 9,
      );
      expect(geometry.labels, isEmpty);
      expect(geometry.leaders, isNull);
      expect(gridOf(geometry), isEmpty);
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
      double devicePixelRatio = 1,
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
        devicePixelRatio: devicePixelRatio,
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

    test('bars take 72 % of their slot to a device pixel, 1 to 4 series '
        '(L105)', () {
      final cases = <(String, int, int, ChartBucket, List<double?>)>[
        (
          'day 1M',
          chartToday - 30,
          chartToday,
          ChartBucket.day,
          [5.59, 2.3, null, null],
        ),
        (
          'week 1M',
          dayOf(2026, 11, 2),
          chartToday,
          ChartBucket.week,
          [24, 13.94, 8.96, 6.47],
        ),
        (
          'week 3M',
          weeksFrom,
          chartToday,
          ChartBucket.week,
          [12.38, 5.69, 3.46, 2.34],
        ),
        (
          'week 6M',
          dayOf(2026, 6, 8),
          chartToday,
          ChartBucket.week,
          [6.42, 2.71, null, null],
        ),
        (
          'week 1Y',
          dayOf(2025, 12, 8),
          chartToday,
          ChartBucket.week,
          [3.27, null, null, null],
        ),
        (
          'month 6M',
          dayOf(2026, 6),
          yearTo,
          ChartBucket.month,
          [24, 11.88, 7.59, 5.44],
        ),
        (
          'month 1Y',
          yearFrom,
          yearTo,
          ChartBucket.month,
          [13.33, 6.17, 3.78, 2.58],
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
              expect(width, closeTo(want, 0.5 + 1e-6), reason: reason);
              expect(width, width.roundToDouble(), reason: reason);
              expect(width, lessThanOrEqualTo(ChartMetrics.barMaxWidth));
              expect(width, widths.first, reason: 'one width: $reason');
            }
          }
        }
      }
    });

    test('a bar\'s far corners are 4, half its width at most, and its foot '
        'and the dense form are square (L105)', () {
      final days = [for (var d = 9; d >= 0; d--) chartToday - d];
      SeriesPlotBars at(double slotWidth, double value) => barsOf(
        slotted(
          [
            plain(days, [for (final _ in days) value]),
          ],
          startDay: days.first,
          endDay: days.last,
          width: insets + days.length * slotWidth,
        ),
      );
      for (final (slotWidth, width, corner) in [
        (22.0, 16.0, 4.0),
        (8.0, 6.0, 3.0),
        (4.0, 3.0, 1.5),
      ]) {
        for (final value in [5.0, -5.0]) {
          final reason = '$slotWidth wide at $value';
          final shape = at(slotWidth, value).barOn(days[4])!;
          expect(shape.width, width, reason: reason);
          final top = [shape.tlRadius, shape.trRadius];
          final bottom = [shape.blRadius, shape.brRadius];
          final (far, foot) = value > 0 ? (top, bottom) : (bottom, top);
          expect(far, everyElement(Radius.circular(corner)), reason: reason);
          expect(foot, everyElement(Radius.zero), reason: reason);
        }
      }

      final dense = at(1, 5);
      expect(dense.dense, isTrue);
      final fill = dense.bars.getBounds();
      for (final corner in [
        fill.topLeft + const Offset(0.05, 0.05),
        fill.topRight + const Offset(-0.05, 0.05),
      ]) {
        expect(dense.bars.contains(corner), isTrue);
      }
    });

    test('a corner is never more than the bar is high', () {
      final days = [for (var d = 9; d >= 0; d--) chartToday - d];
      for (final small in [2.0, -2.0]) {
        final shape = barsOf(
          slotted(
            [
              plain(days, [for (final d in days) d == days[4] ? small : 200]),
            ],
            startDay: days.first,
            endDay: days.last,
            width: insets + days.length * 22,
          ),
        ).barOn(days[4])!;
        expect(shape.height, inExclusiveRange(0.5, 3), reason: '$small');
        final far = small > 0 ? shape.tlRadius : shape.blRadius;
        expect(far.y, closeTo(shape.height, 1e-9), reason: '$small');
        expect(far.x, far.y, reason: '$small');
      }
    });

    test('the cursor\'s tint stands on device pixels', () {
      final months = slotDays(yearFrom, yearTo, ChartBucket.month);
      for (final ratio in [1.0, 2.625, 3.0]) {
        final geometry = slotted(
          [
            plain(months, [for (final _ in months) 8.0]),
          ],
          startDay: yearFrom,
          endDay: yearTo,
          bucket: ChartBucket.month,
          devicePixelRatio: ratio,
        );
        for (final day in months) {
          final box = geometry.cursorBoxOf(day)!;
          for (final edge in [box.left, box.right]) {
            final physical = edge * ratio;
            expect(
              physical,
              closeTo(physical.roundToDouble(), 1e-6),
              reason: '$ratio',
            );
          }
        }
      }
    });

    test('the bar of a day is its measured bar as it stands in the plot, and '
        'none for a zero, an empty day, a later one or the dense form', () {
      final all = [for (var d = 9; d >= 0; d--) chartToday - d];
      final days = [...all]..removeAt(3);
      final geometry = slotted(
        [
          SeriesPlotSeries(
            data: chartSeriesOf(days, [
              4,
              0,
              -3,
              6,
              double.nan,
              2,
              5,
              7,
              8,
            ], laterFrom: 7),
          ),
        ],
        startDay: all.first,
        endDay: all.last,
      );
      final bars = barsOf(geometry);
      final rects = bars.barRects;
      final held = [days[0], days[2], days[3], days[5], days[6]];
      expect(rects, hasLength(4 * held.length));
      for (final (at, day) in held.indexed) {
        final shape = bars.barOn(day)!;
        expect(
          [shape.left, shape.top, shape.right, shape.bottom],
          [for (var k = 0; k < 4; k++) closeTo(rects[at * 4 + k], 1e-4)],
          reason: '$at',
        );
        expect(shape.center.dx, closeTo(geometry.xOf(day), 0.5));
      }
      for (final day in [
        days[1],
        all[3],
        days[4],
        days[7],
        days[8],
        all.first - 1,
        all.last + 1,
      ]) {
        expect(bars.barOn(day), isNull, reason: '${day - all.first}');
      }

      final year = [for (var d = 364; d >= 0; d--) chartToday - d];
      final dense = barsOf(
        slotted(
          [
            plain(year, [for (final _ in year) 5]),
          ],
          startDay: year.first,
          endDay: year.last,
        ),
      );
      expect(dense.dense, isTrue);
      expect(dense.barOn(year[100]), isNull);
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
          expect((box.top, box.bottom), (0, geometry.size.height));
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
          closeTo(geometry.yOf(-20) - bars.laterStroke / 2, 1e-4),
        );
        final later = bars.laterBarOn(months[2])!;
        expect(later.height, closeTo(geometry.yOf(-20) - zero, 1e-9));
        // Its corners are at the far end, below.
        final left = later.outline.getBounds().left;
        expect(later.outline.contains(Offset(left + 0.2, zero + 1)), isTrue);
        expect(
          later.outline.contains(Offset(left + 0.2, bounds.bottom - 0.2)),
          isFalse,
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

    group('later bars (polish.md L115)', () {
      final months = slotDays(yearFrom, yearTo, ChartBucket.month);
      final values = [for (var i = 0; i < months.length; i++) 1000.0 + 20 * i];

      test('a later bar is one whole outline in its rect, with the measured '
          'bar\'s corners; 1.5 thick, and 1 under 5 wide', () {
        for (final ratio in [1.0, 2.625, 3.0]) {
          for (final (count, width, stroke) in [
            (1, 256.7, 1.5),
            (3, 256.7, 1.0),
            (2, 140.0, 1.0),
          ]) {
            final geometry = slotted(
              [
                for (var slot = 0; slot < count; slot++)
                  SeriesPlotSeries(
                    data: chartSeriesOf(months, values, laterFrom: 11),
                    slot: slot,
                  ),
              ],
              startDay: yearFrom,
              endDay: yearTo,
              bucket: ChartBucket.month,
              width: width,
              devicePixelRatio: ratio,
            );
            final reason = '$count over $width at $ratio';
            for (var slot = 0; slot < count; slot++) {
              final bars = barsOf(geometry, slot);
              expect(bars.laterStroke, geometry.snapWidth(stroke));
              final half = bars.laterStroke / 2;
              final outlines = bars.later.computeMetrics().toList();
              expect(outlines, hasLength(2), reason: reason);
              final measured = bars.barOn(months[10])!;
              expect(bars.barOn(months[11]), isNull);
              expect(bars.laterBarOn(months[10]), isNull);
              for (final at in [0, 1]) {
                final [left, top, right, bottom] = bars.laterRects.sublist(
                  at * 4,
                  at * 4 + 4,
                );
                final later = bars.laterBarOn(months[11 + at])!;
                expect(later.height, closeTo(bottom - top, 1e-3));
                final bounds = later.outline.getBounds();
                for (final (got, want) in [
                  (bounds.left, left + half),
                  (bounds.top, top + half),
                  (bounds.right, right - half),
                  (bounds.bottom, bottom),
                  (right - left, measured.width),
                ]) {
                  expect(got, closeTo(want, 1e-3), reason: reason);
                }
                // From the baseline round to the baseline, unbroken.
                final line = later.outline.computeMetrics().single;
                expect(line.isClosed, isFalse);
                final ends = [
                  line.getTangentForOffset(0)!.position,
                  line.getTangentForOffset(line.length)!.position,
                ];
                expect(ends[0].dy, closeTo(bottom, 1e-3));
                expect(ends[1].dy, closeTo(bottom, 1e-3));
                expect(outlines[at].length, closeTo(line.length, 1e-3));
                // Each corner of the middle is a half stroke inside the bar's.
                final turn = measured.tlRadiusX - half;
                expect(turn, greaterThan(0.4), reason: reason);
                for (final (x, side) in [
                  (left + half + turn, -1),
                  (right - half - turn, 1),
                ]) {
                  for (final (from, inside) in [(-0.1, true), (0.1, false)]) {
                    final away = (turn + from) / math.sqrt2;
                    expect(
                      later.outline.contains(
                        Offset(x + side * away, top + half + turn - away),
                      ),
                      inside,
                      reason: reason,
                    );
                  }
                }
              }
            }
          }
        }
      });

      test('a later bar 3 wide is hollow, one under it a dashed stroke whose '
          'last dash ends at its value', () {
        final days = [for (var d = 0; d < 20; d++) d];
        for (final (wide, hollow) in [(3.0, true), (2.0, false)]) {
          for (final value in [40.0, -40.0]) {
            final geometry = slotted(
              [
                SeriesPlotSeries(
                  data: chartSeriesOf(days, [
                    for (final _ in days) value,
                  ], laterFrom: 19),
                ),
              ],
              startDay: 0,
              endDay: 19,
              width: insets + 20 * (wide + 0.1) / ChartMetrics.barGroupShare,
            );
            final bars = barsOf(geometry);
            final reason = '$wide wide, $value';
            expect(widthsOf(bars.laterRects).single, closeTo(wide, 1e-4));
            expect(bars.laterBarOn(19) != null, hollow, reason: reason);
            final strokes = bars.later.computeMetrics().toList();
            if (hollow) {
              expect(strokes, hasLength(1), reason: reason);
              expect(bars.laterStroke, 1);
              continue;
            }
            expect(bars.laterStroke, 1.5);
            expect(strokes.length, greaterThan(5), reason: reason);
            final dash = strokes.first;
            expect(dash.length, closeTo(ChartMetrics.bridgeDash, 1e-3));
            expect(
              dash.getTangentForOffset(0)!.position.dy,
              closeTo(geometry.yOf(value), 1e-3),
              reason: reason,
            );
          }
        }
      });

      test('a later bar stands in its rect', () {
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
          closeTo(math.min(rects[1], rects[5]) + bars.laterStroke / 2, 1e-6),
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
            width: 170,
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
        'zero\'s label stands at it', () {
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
      final zero = geometry.labels.first;
      expect(zero.role, SeriesPlotLabelRole.zero);
      expect(geometry.fit.ticks[zero.index], 0);
      expect([zero.y, zero.placedY], everyElement(closeTo(zeroY, 1e-4)));
      final printed = printedOf(geometry);
      expect(printed, hasLength(geometry.fit.ticks.length - 1));
      expect(geometry.grid.contains(Offset(10, printed.first)), isTrue);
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
