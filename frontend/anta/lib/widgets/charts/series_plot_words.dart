import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../constants/chart_metrics.dart';
import '../../models/chart_series_data.dart';
import '../../models/saved_chart.dart' show ChartBucket;
import 'series_plot_geometry.dart';

/// Every word and number format the plot and its readout show, handed in by
/// the page: the kit knows no `AppLocalizations` and nothing of notes (T),
/// so a later source brings its own words the same way.
@immutable
final class SeriesPlotWords {
  const SeriesPlotWords({
    required this.value,
    required this.signed,
    required this.date,
    required this.month,
    required this.monthDay,
    required this.noneInRange,
    required this.latest,
    required this.latestOn,
    required this.readingTrend,
    required this.trendOver,
    required this.average,
    required this.median,
    required this.low,
    required this.high,
    required this.extremes,
    required this.toGoalOf,
    required this.backToLatest,
    this.widestDate,
    this.spokenDate,
  });

  /// A value in the app's number format (§4.9): at most two decimals, no
  /// trailing zeros, the locale's separator, no unit (L17).
  final String Function(double value) value;

  /// A change or a distance, always signed ("+1.2", "−3.5"), zero as "0".
  final String Function(double value) signed;

  /// A day as `yMMMd`, and as the date row's `MMM`.
  final String Function(int day) date;
  final String Function(int day) month;

  /// A day as `MMMd`: the date row's first label where that is a day of the
  /// month, which alone would name no month.
  final String Function(int day) monthDay;

  /// The widest [date] of a range that ends on the given day, which the
  /// reading caption's height is laid out for (L74); null where [date] of
  /// that last day is as wide as any — a day's date is.
  final String Function(int endDay)? widestDate;

  /// [date] as the spoken sentence says it; null where it is [date] itself.
  final String Function(int day)? spokenDate;

  /// The plot's title when the range holds no value (L9).
  final String noneInRange;

  /// Several series: the readout's caption at rest.
  final String latest;

  /// One series: the readout's caption at rest, from the latest day's date.
  final String Function(String date) latestOn;

  /// One series: the caption while a day is read with the trend on.
  final String Function(String date, String value) readingTrend;

  /// The computed lines' names (`lines.md` L85): the trend's with the days it
  /// averages over; the flat lines', at the ends of one value's and in the key
  /// of several's, where the low and the high share one ([extremes]).
  final String Function(int days) trendOver;
  final String average;
  final String median;
  final String low;
  final String high;
  final String extremes;

  /// One series: the goal caption at rest.
  final String Function(String goal) toGoalOf;

  /// The readout's close button's tooltip.
  final String backToLatest;
}

/// The words of the plot's spoken sentence (`plot.md` §8), the range's name
/// already in them: the page binds it.
@immutable
final class SeriesPlotSpeech {
  const SeriesPlotSpeech({
    required this.latest,
    required this.facts,
    required this.median,
    required this.trend,
    required this.goal,
    required this.empty,
    required this.later,
    required this.onlyLater,
    required this.line,
    required this.lineUnnamed,
  });

  /// "{name}, {range}. Latest {value} on {date}."
  final String Function(String name, String value, String date) latest;

  /// "Change {change}. Low {low}. High {high}. Average {average}."
  final String Function(String change, String low, String high, String average)
  facts;

  /// "Median {median}."
  final String Function(String median) median;

  /// "Trend {value}, over {count} days."
  final String Function(String value, int days) trend;

  /// "Goal {goal}, {distance} to go."
  final String Function(String goal, String distance) goal;

  /// "{name}, {range}. No values."
  final String Function(String name) empty;

  /// "{count} after today", without its full stop: the values the window
  /// draws after today, which no fact counts (CM).
  final String Function(int count) later;

  /// "{name}, {range}. {count} after today.": a window that draws only
  /// later values, which "No values" would deny.
  final String Function(String name, int count) onlyLater;

  /// "{name}: line at {value}.", and "Line at {value}." for a reference line
  /// without a name.
  final String Function(String name, String value) line;
  final String Function(String value) lineUnnamed;
}

/// The plot's spoken sentence: per series the range's latest, its facts with
/// two values or more, and its goal; or that it holds no value. [facts] is
/// the range's per series, in the chart's order — the page has them for its
/// facts block already, so nothing is walked twice. The lines the chart works
/// out are said between the facts and the goal (`lines.md` §11): the median
/// where [series] draws its line, and where the trend's line ends, on the
/// range's last measured day it reaches ([chartOnTrend]) — over [trendDays],
/// the chart's own days, or null where it draws no trend. The other flat
/// lines stand at numbers the facts say. [later] is per series the count of
/// days the window draws after today, said last (CM); a series with none, or
/// a list without it, says what it said before. The chart's [references]
/// close it in the key's order ([seriesReferenceOrder]), named even where the
/// range holds no value: no fact and no readout says them (§17 EL).
String seriesPlotSentence({
  required List<SeriesPlotSeries> series,
  required List<ChartRangeFacts> facts,
  required SeriesPlotWords words,
  required SeriesPlotSpeech speech,
  int? trendDays,
  List<int> later = const [],
  List<SeriesPlotReference> references = const [],
}) {
  assert(facts.length == series.length, 'one ChartRangeFacts per series');
  final parts = <String>[];
  for (var index = 0; index < series.length; index++) {
    final s = series[index];
    final f = facts[index];
    final latest = f.latest;
    final latestDay = f.latestDay;
    final laterCount = index < later.length ? later[index] : 0;
    if (f.count == 0 || latest == null || latestDay == null) {
      parts.add(
        laterCount > 0
            ? speech.onlyLater(s.name, laterCount)
            : speech.empty(s.name),
      );
      continue;
    }
    parts.add(
      speech.latest(
        s.name,
        words.value(latest),
        (words.spokenDate ?? words.date)(latestDay),
      ),
    );
    final change = f.change;
    final low = f.low;
    final high = f.high;
    final mean = f.average;
    if (f.count > 1 &&
        change != null &&
        low != null &&
        high != null &&
        mean != null) {
      final average = chartRoundedAverage(
        mean,
        s.data.values,
        f.firstIndex,
        f.firstIndex + f.count,
      );
      parts.add(
        speech.facts(
          words.signed(change),
          words.value(low),
          words.value(high),
          words.value(average),
        ),
      );
      final median = f.median;
      if (median != null &&
          s.levels.any((level) => level.kind == SeriesPlotLevelKind.median)) {
        parts.add(
          speech.median(
            words.value(
              chartRoundedAverage(
                median,
                s.data.values,
                f.firstIndex,
                f.firstIndex + f.count,
              ),
            ),
          ),
        );
      }
    }
    if (trendDays != null) {
      final from = f.firstIndex;
      final to = from + f.count;
      var end = to - 1;
      while (end >= from && !chartOnTrend(s.data, end, from, to)) {
        end--;
      }
      final trend = end < from ? null : chartTrendAt(s.data, end);
      if (trend != null) parts.add(speech.trend(words.value(trend), trendDays));
    }
    final goal = s.goal;
    if (goal != null) {
      parts.add(speech.goal(words.value(goal), words.signed(goal - latest)));
    }
    if (laterCount > 0) parts.add('${speech.later(laterCount)}.');
  }
  for (final at in seriesReferenceOrder(references)) {
    final SeriesPlotReference(:name, :value) = references[at];
    parts.add(
      name.isEmpty
          ? speech.lineUnnamed(words.value(value))
          : speech.line(name, words.value(value)),
    );
  }
  return parts.join(' ');
}

/// Whether the trend's line reaches the day at [index] of the window
/// `data[from, to)`: a measured day with a measured neighbour in the window
/// that no gap parts from it (L4), since a run needs two (`lines.md` §3). A
/// lone day's average is its own value, and no word calls that a trend.
///
/// By days alone: a gap the plot joins for being under
/// [ChartMetrics.gapMinWidth] is one here, as no word depends on a width.
bool chartOnTrend(ChartSeriesData data, int index, int from, int to) {
  final end = math.min(to, data.laterFrom);
  if (index < from || index >= end) return false;
  final days = data.days;
  final spacing = seriesGapSpacing(data);
  return index > from && days[index] - days[index - 1] <= spacing ||
      index + 1 < end && days[index + 1] - days[index] <= spacing;
}

/// The trend at [index], rounded by the values of the days it means over
/// (L12); null when it is not a finite number.
double? chartTrendAt(ChartSeriesData data, int index) {
  final mean = data.average[index];
  if (!mean.isFinite) return null;
  final from = chartDayLowerBound(
    data.days,
    data.days[index] - (data.averageDays - 1),
  );
  return chartRoundedAverage(mean, data.values, from, index + 1);
}

/// [mean] rounded to the decimals of the most precise value of
/// `values[from, to)` — one at least, two at most (L12): 94.49 beside 92.5
/// reads as noise, and whole numbers still want "9.3".
double chartRoundedAverage(double mean, Float64List values, int from, int to) {
  var decimals = 1;
  for (var i = from; i < to && decimals < 2; i++) {
    final scaled = values[i] * 10;
    if ((scaled - scaled.roundToDouble()).abs() > 1e-6) decimals = 2;
  }
  final scale = math.pow(10, decimals).toDouble();
  return (mean * scale).roundToDouble() / scale;
}

/// One label of the date row: its day, its text, and where it stands.
typedef ChartDateLabel = ({int day, String text, double left, double width});

/// The date row of a range (`plot.md` §3, L7): the first step of the ladder
/// whose labels all keep [ChartMetrics.axisLabelMinGap] between them; past
/// the last step, labels that would touch are left out. A label is centred
/// on its day's x and kept inside [width].
///
/// [measure] is one `TextPainter` layout per distinct text, laid out in
/// `build` as the Report's axis is: no text reaches the painter.
///
/// Over weeks or months [xOf] is the centre of the slot that holds a day,
/// so a label stands under the bar it names (L70); the candidates follow
/// [bucket] (`bars.md` §6): a month chart's labels are always months or
/// years, and a week chart of [ChartMetrics.dateLabelDaysSpan] days or less
/// names each week by its first day, a week starting on [weekStart].
List<ChartDateLabel> chartDateLabels({
  required int startDay,
  required int endDay,
  required double width,
  required double Function(int day) xOf,
  required double Function(String text) measure,
  required String Function(int day) month,
  required String Function(int day) monthDay,
  ChartBucket bucket = ChartBucket.day,
  int weekStart = DateTime.monday,
}) {
  final span = endDay - startDay;
  final row = span <= ChartMetrics.dateLabelDaysSpan
      ? switch (bucket) {
          ChartBucket.day => _DateRow.days,
          ChartBucket.week => _DateRow.weeks,
          ChartBucket.month => _DateRow.months,
        }
      : span <= ChartMetrics.dateLabelMonthsSpan
      ? _DateRow.months
      : _DateRow.years;
  final ladder = switch (row) {
    _DateRow.days || _DateRow.weeks => const [1, 2],
    _DateRow.months => const [1, 2, 3, 6],
    _DateRow.years => const [1, 2, 5, 10],
  };
  var placed = <ChartDateLabel>[];
  for (var rung = 0; rung < ladder.length; rung++) {
    final last = rung == ladder.length - 1;
    placed = [];
    var fits = true;
    var lastEnd = double.negativeInfinity;
    var lastBare = false;
    for (final (day, text, bare) in _candidates(
      row,
      startDay,
      endDay,
      ladder[rung],
      month,
      monthDay,
      weekStart,
    )) {
      final textWidth = math.min(measure(text), width);
      final left = (xOf(day) - textWidth / 2)
          .clamp(0.0, math.max(0.0, width - textWidth))
          .toDouble();
      if (left < lastEnd + ChartMetrics.axisLabelMinGap) {
        fits = false;
        if (!last) break;
        // A week's label that names a month takes the place of a bare day
        // number it would touch, when the label before that leaves it room:
        // "Nov 9 23 7" named no December. A row of days keeps its rule.
        if (row != _DateRow.weeks || bare || !lastBare) continue;
        final before = placed.length < 2 ? null : placed[placed.length - 2];
        final beforeEnd = before == null
            ? double.negativeInfinity
            : before.left + before.width;
        if (left < beforeEnd + ChartMetrics.axisLabelMinGap) continue;
        placed.removeLast();
      }
      lastEnd = left + textWidth;
      lastBare = bare;
      placed.add((day: day, text: text, left: left, width: textWidth));
    }
    if (fits) break;
  }
  return placed;
}

/// What a date row names: days of the month, weeks, months or years.
enum _DateRow { days, weeks, months, years }

/// The labels a ladder's [step] offers between [startDay] and [endDay]: a
/// label names the larger unit where it begins — a month's 1st its month,
/// a January its year (L7). A row that opens on a day of the month names
/// that day's month with it: "15 22 Dec 8" left the first two in no month.
/// A row of weeks offers every week by its first day, the week that holds
/// a month's 1st by the month; its second step keeps those and every
/// second week from the first. Each says whether it is a bare day number,
/// one that names no month.
List<(int, String, bool)> _candidates(
  _DateRow row,
  int startDay,
  int endDay,
  int step,
  String Function(int day) month,
  String Function(int day) monthDay,
  int weekStart,
) {
  final out = <(int, String, bool)>[];
  final first = chartDateOfDay(startDay);
  final last = chartDateOfDay(endDay);
  String monthOrYear(int day, DateTime date) =>
      date.month == DateTime.january ? '${date.year}' : month(day);
  if (row == _DateRow.weeks) {
    final from = chartBucketStart(
      startDay,
      ChartBucket.week,
      weekStart: weekStart,
    );
    var index = 0;
    for (
      var week = from;
      week <= endDay;
      week += DateTime.daysPerWeek, index++
    ) {
      // The 1st this week holds, if it holds one inside the range.
      int? firstOfMonth;
      for (var day = week; day < week + DateTime.daysPerWeek; day++) {
        if (day >= startDay && day <= endDay && chartDateOfDay(day).day == 1) {
          firstOfMonth = day;
        }
      }
      if (firstOfMonth != null) {
        out.add((
          firstOfMonth,
          monthOrYear(firstOfMonth, chartDateOfDay(firstOfMonth)),
          false,
        ));
      } else if (step == 1 || index.isEven) {
        final day = math.max(week, startDay);
        out.add(
          out.isEmpty
              ? (day, monthDay(day), false)
              : (day, '${chartDateOfDay(day).day}', true),
        );
      }
    }
  } else if (row == _DateRow.days) {
    for (var day = startDay; day <= endDay; day++) {
      final date = chartDateOfDay(day);
      final dayOfMonth = date.day;
      if (dayOfMonth == 1) {
        out.add((day, monthOrYear(day, date), false));
      } else if (step == 1 && const [8, 15, 22].contains(dayOfMonth) ||
          step == 2 && dayOfMonth == 15) {
        out.add(
          out.isEmpty
              ? (day, monthDay(day), false)
              : (day, '$dayOfMonth', true),
        );
      }
    }
  } else if (row == _DateRow.months) {
    var date = first.day == 1
        ? first
        : DateTime.utc(first.year, first.month + 1);
    while (!date.isAfter(last)) {
      if ((date.month - 1) % step == 0) {
        final day = chartDayOfDate(date);
        out.add((day, monthOrYear(day, date), false));
      }
      date = DateTime.utc(date.year, date.month + 1);
    }
  } else {
    final from = first.month == 1 && first.day == 1
        ? first.year
        : first.year + 1;
    for (var year = from; year <= last.year; year++) {
      if (year % step == 0) {
        out.add((chartDayOfDate(DateTime.utc(year)), '$year', false));
      }
    }
  }
  return out;
}
