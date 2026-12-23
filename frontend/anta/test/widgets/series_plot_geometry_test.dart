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
        xsOf(line.heroVertices),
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
      expect(pair(6).measuredVertices, isEmpty);
      expect(pair(7).dots.length, 4);
    });

    test('with the average off the line joins them and the dots sit on its '
        'vertices', () {
      final line = pair(7, average: false);
      expect(line.heroVertices.length, 4);
      expect(line.dots, line.heroVertices);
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
        expectBound(line.heroVertices);
        expectBound(line.measuredVertices);
        expect(line.heroVertices.length ~/ 2, lessThan(3650));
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
        expectBound(line.heroVertices);
        expectBound(line.measuredVertices);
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
      expect(line.heroVertices.length ~/ 2, 31);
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
          line.heroVertices,
          line.measuredVertices,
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
        ...xsOf(line.heroVertices),
        ...xsOf(line.measuredVertices),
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
      expect(line.heroVertices, isEmpty);
      expect(
        xsOf(line.laterVertices),
        near([geometry.xOf(chartToday + 2), geometry.xOf(chartToday + 6)]),
      );
      expect(line.laterDotCentres.length, 4);
    });

    test('the measured part draws as it does without later values', () {
      final a = around(alone).lines.single;
      final b = around(withLater).lines.single;
      expect(b.heroVertices, a.heroVertices);
      expect(b.measuredVertices, a.measuredVertices);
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
  });
}
