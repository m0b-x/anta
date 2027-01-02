import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_limits.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/charts/series_plot.dart';
import 'package:anta/widgets/charts/series_plot_painters.dart';
import 'package:anta/widgets/charts/series_readout.dart';

/// The day the note charts' specs were measured on: Sunday, Dec 13, 2026.
final int chartToday = chartDayOfDate(DateTime.utc(2026, 12, 13));

/// [days] and [values] as the plot takes them, with the trend over
/// [averageDays] the data path computes (§4.5, §18 EZ); from [laterFrom] on,
/// the days are dated after the day they were read on (record §13).
ChartSeriesData chartSeriesOf(
  List<int> days,
  List<double> values, {
  int? laterFrom,
  int averageDays = ChartLimits.averageDaysDefault,
}) {
  final average = Float64List(days.length);
  var from = 0;
  var sum = 0.0;
  for (var i = 0; i < days.length; i++) {
    sum += values[i];
    while (days[from] < days[i] - (averageDays - 1)) {
      sum -= values[from++];
    }
    average[i] = sum / (i - from + 1);
  }
  return ChartSeriesData(
    days: Int32List.fromList(days),
    values: Float64List.fromList(values),
    average: average,
    averageDays: averageDays,
    laterFrom: laterFrom,
  );
}

/// A series alone on a daily chart.
extension ChartSeriesRangeFacts on ChartSeriesData {
  /// Its facts over [range] on [today] — [span] for a custom one — over the
  /// window `ChartBloc` computes (§14 DG).
  ChartRangeFacts factsOver(
    ChartRange range, {
    required int today,
    ChartSpan? span,
    num? goal,
  }) {
    final window = chartWindowOf(
      range,
      today: today,
      span: span,
      firstValueDay: chartFirstValueDay([this]),
      lastValueDay: chartLastValueDay([this]),
    );
    return factsBetween(window.firstDay, window.lastDay, goal: goal);
  }
}

/// A seeded walk of one value a day, so a fixture draws the same every run.
final class _Walk {
  _Walk(this._seed);
  int _seed;

  double next() {
    _seed = (_seed * 1103515245 + 12345) & 0x7fffffff;
    return _seed / 0x7fffffff;
  }
}

/// A year of daily weigh-ins from 96.2 down to 92.5, with three trips away
/// (the specs' main golden), the last value 92.5 on [chartToday]; each day
/// stands within [swing] of the drift.
ChartSeriesData weightYear({
  int daysBack = 365,
  List<(int, int)> trips = const [(58, 69), (150, 158), (246, 266)],
  double from = 96.2,
  double to = 92.6,
  int seed = 7,
  double skip = 0.06,
  double last = 92.5,
  double swing = 0.45,
}) {
  final walk = _Walk(seed);
  final days = <int>[];
  final values = <double>[];
  var drift = 0.0;
  for (var i = 0; i <= daysBack; i++) {
    final t = i / daysBack;
    drift = (drift + (walk.next() - 0.5) * 0.12) * 0.97;
    final noise = (walk.next() + walk.next() - 1) * swing;
    final base = from + (to - from) * t + 0.5 * math.sin(t * math.pi * 3);
    final away =
        trips.any((trip) => i >= trip.$1 && i <= trip.$2) || walk.next() < skip;
    if (away && i != daysBack) continue;
    days.add(chartToday - daysBack + i);
    values.add(((base + drift + noise) * 10).round() / 10);
  }
  values[values.length - 1] = last;
  return chartSeriesOf(days, values);
}

/// The words the page would hand the kit in [locale] — the proposed keys of
/// `plot.md` §1, in the app's number format (§4.9) and `intl`'s dates — so
/// a German or Romanian render measures its own lengths.
SeriesPlotWords chartWords([String locale = 'en']) {
  final number = NumberFormat('0.##', locale);
  String value(double v) => number.format(v);
  final (latest, trend, toGoal, back, none) = switch (locale) {
    'de' => (
      'Zuletzt',
      'Trend',
      'bis Ziel',
      'Zurück zum letzten Wert',
      'Keine Werte in diesem Zeitraum',
    ),
    'ro' => (
      'Ultima',
      'tendință',
      'până la ținta',
      'Înapoi la ultima valoare',
      'Nicio valoare în acest interval',
    ),
    _ => (
      'Latest',
      'trend',
      'to goal',
      'Back to latest',
      'No values in this range',
    ),
  };
  final (trendOver, average, median, low, high, extremes) = switch (locale) {
    'de' => (
      (int days) => 'Trend, $days Tage',
      'Schnitt',
      'Median',
      'Tief',
      'Hoch',
      'Tief und Hoch',
    ),
    'ro' => (
      // As the app's plural: "de" but where the last two digits are 1 to 19.
      (int days) => 'Tendință, $days ${(days - 1) % 100 < 19 ? '' : 'de '}zile',
      'Medie',
      'Mediană',
      'Minim',
      'Maxim',
      'Minim și maxim',
    ),
    _ => (
      (int days) => 'Trend, $days days',
      'Average',
      'Median',
      'Low',
      'High',
      'Low and high',
    ),
  };
  return SeriesPlotWords(
    value: value,
    signed: (v) {
      final rounded = (v * 100).round() / 100;
      if (rounded == 0) return '0';
      return '${rounded < 0 ? '−' : '+'}${value(rounded.abs())}';
    },
    date: (day) => DateFormat.yMMMd(locale).format(chartDateOfDay(day)),
    month: (day) => DateFormat.MMM(locale).format(chartDateOfDay(day)),
    monthDay: (day) => DateFormat.MMMd(locale).format(chartDateOfDay(day)),
    noneInRange: none,
    latest: latest,
    latestOn: (date) => '$latest · $date',
    readingTrend: (date, value) => '$date · $trend $value',
    trendOver: trendOver,
    average: average,
    median: median,
    low: low,
    high: high,
    extremes: extremes,
    toGoalOf: (goal) => '$toGoal $goal',
    backToLatest: back,
  );
}

/// The sentence's English words for a range named [range].
SeriesPlotSpeech chartSpeech(String range) => SeriesPlotSpeech(
  latest: (name, value, date) => '$name, $range. Latest $value on $date.',
  facts: (change, low, high, average) =>
      'Change $change. Low $low. High $high. Average $average.',
  median: (median) => 'Median $median.',
  trend: (value, days) => 'Trend $value, over $days days.',
  goal: (goal, distance) => 'Goal $goal, $distance to go.',
  empty: (name) => '$name, $range. No values.',
  later: (count) => '$count after today',
  onlyLater: (name, count) => '$name, $range. $count after today.',
  line: (name, value) => '$name: line at $value.',
  lineUnnamed: (value) => 'Line at $value.',
);

/// The card the chart page draws the kit in: the readout over the plot on
/// `rowGroup`, at the page's 16 dp insets, in a phone's theme, language and
/// text scale. With a [reading] it is the Mac's, which reads by the pointer and
/// the keys too: the layout is the suite's to put on (`useMacLayout`), and
/// whether the period is the one that was shown before is its to say.
Widget chartHarness({
  required List<SeriesPlotSeries> series,
  required ValueNotifier<int?> cursor,
  required int startDay,
  int? endDay,
  bool average = true,
  int averageDays = ChartLimits.averageDaysDefault,
  Set<ComputedLineKind> flatLines = const {},
  bool loading = false,
  Widget? message,
  bool dark = false,
  Locale locale = const Locale('en'),
  double textScale = 1.0,
  SeriesPlotWords? words,
  String semanticsLabel = 'chart',
  ChartKind kind = ChartKind.line,
  ChartBucket bucket = ChartBucket.day,
  int weekStart = DateTime.monday,
  List<SeriesPlotReference> references = const [],
  SeriesPlotReading? reading,
  bool isSamePeriod = true,
  ValueChanged<int>? onStep,
}) {
  final end = endDay ?? chartToday;
  final theme = dark ? AppTheme.dark() : AppTheme.light();
  final kitWords = words ?? chartWords(locale.languageCode);
  // As the card does before it builds.
  reading?.keepTo(
    series,
    startDay: startDay,
    endDay: end,
    isSamePeriod: isSamePeriod,
  );
  return MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: theme,
    locale: locale,
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    supportedLocales: const [Locale('en'), Locale('de'), Locale('ro')],
    builder: (context, child) => MediaQuery(
      data: MediaQuery.of(
        context,
      ).copyWith(textScaler: TextScaler.linear(textScale)),
      child: child!,
    ),
    home: Builder(
      builder: (context) {
        final scheme = Theme.of(context).colorScheme;
        return Scaffold(
          backgroundColor: scheme.pageGround,
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // The readout lays out the card's padding itself, so its close
              // button's box stays inside it.
              Material(
                color: scheme.rowGroup,
                borderRadius: BorderRadius.circular(RowMetrics.groupRadius),
                clipBehavior: Clip.antiAlias,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SeriesReadout(
                      key: SeriesPlotRobot.readoutKey,
                      series: series,
                      cursor: cursor,
                      reading: reading,
                      startDay: startDay,
                      endDay: end,
                      words: kitWords,
                      average: average,
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                    ),
                    const SizedBox(height: 8),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: SeriesPlot(
                        key: SeriesPlotRobot.plotKey,
                        series: series,
                        startDay: startDay,
                        endDay: end,
                        words: kitWords,
                        cursor: cursor,
                        semanticsLabel: semanticsLabel,
                        references: references,
                        kind: kind,
                        bucket: bucket,
                        weekStart: weekStart,
                        average: average,
                        averageDays: averageDays,
                        flatLines: flatLines,
                        loading: loading,
                        message: message,
                        reading: reading,
                        readingSentence: (day) => SeriesReadout.sentenceOf(
                          series,
                          day,
                          startDay: startDay,
                          endDay: end,
                          words: kitWords,
                          average: average,
                        ),
                        onStep: onStep,
                      ),
                    ),
                  ],
                ),
              ),
              // The Values list under the card: the page always scrolls, so
              // its vertical drag is in the arena beside the plot's.
              const SizedBox(height: 800),
            ],
          ),
        );
      },
    ),
  );
}

/// Finders and gestures over the chart harness.
class SeriesPlotRobot {
  SeriesPlotRobot(this.tester);

  final WidgetTester tester;

  static const plotKey = ValueKey('series-plot');
  static const readoutKey = ValueKey('series-readout');

  Finder get plot => find.byKey(plotKey);
  Finder get readout => find.byKey(readoutKey);

  /// The painted plot's box: the plot layer's `CustomPaint`.
  Finder get plotLayer => find.descendant(
    of: plot,
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is SeriesPlotPainter,
    ),
  );

  Finder get closeButton => find.descendant(
    of: readout,
    matching: find.bySemanticsIdentifier(SemanticsIds.chartReadoutLatest),
  );

  Rect get plotRect => tester.getRect(plotLayer);

  /// A tap at [fraction] of the painted plot's width, mid-height.
  Future<void> tapAt(double fraction) async {
    final rect = plotRect;
    await tester.tapAt(
      Offset(rect.left + rect.width * fraction, rect.center.dy),
    );
    await tester.pump();
  }

  /// A horizontal drag from [from] to [to], fractions of the plot's width.
  Future<void> dragAcross(double from, double to) async {
    final rect = plotRect;
    final start = Offset(rect.left + rect.width * from, rect.center.dy);
    final gesture = await tester.startGesture(start);
    final end = Offset(rect.left + rect.width * to, rect.center.dy);
    const steps = 8;
    for (var i = 1; i <= steps; i++) {
      await gesture.moveTo(Offset.lerp(start, end, i / steps)!);
      await tester.pump();
    }
    await gesture.up();
    await tester.pump();
  }
}
