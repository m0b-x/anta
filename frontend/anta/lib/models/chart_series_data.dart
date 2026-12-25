import 'dart:math' as math;
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show immutable;

import '../constants/chart_limits.dart';
import 'saved_chart.dart';

/// The day the civil date of [date] falls on, counted from the epoch: the
/// resolution every type of this file works in
/// (`docs/note-charts-roadmap.md` §4.5).
///
/// Read off the calendar fields alone, never from a difference of two local
/// `DateTime`s: a local midnight plus a day is an hour off across a daylight
/// saving boundary, and that hour would move a value to its neighbour's day.
int chartDayOfDate(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

/// [chartDayOfDate]'s inverse, date-only UTC: what an axis label and a row's
/// date are written from.
DateTime chartDateOfDay(int day) => DateTime.fromMillisecondsSinceEpoch(
  day * Duration.millisecondsPerDay,
  isUtc: true,
);

/// The first day [range] covers when it ends on [today]: the same day one,
/// three, six or twelve months back, or the month's last day where that day
/// does not exist (§4.5). [ChartRange.all] starts at the first value a
/// series holds, so it has no first day of its own and answers null; nor
/// has [ChartRange.custom], whose days are its span's.
int? chartRangeFirstDay(ChartRange range, int today) => switch (range) {
  ChartRange.m1 => _monthsBack(today, 1),
  ChartRange.m3 => _monthsBack(today, 3),
  ChartRange.m6 => _monthsBack(today, 6),
  ChartRange.y1 => _monthsBack(today, DateTime.monthsPerYear),
  ChartRange.all || ChartRange.custom => null,
};

/// The days the plot draws for [range] on [today] (§12.2): a preset from
/// [chartRangeFirstDay] to [today]; All from [firstValueDay], but at least
/// [ChartLimits.allRangeMinDays] back (BN), to [today] or to
/// [lastValueDay] where that lies later (CJ); a custom range its [span] as
/// it is — which must be given for it, and may end after today.
///
/// Then widened to whole buckets of [bucket], a week starting on
/// [weekStart] (§14 CZ): a bucket is in the window when any of its days is,
/// and the plot, the facts and the arrows read this one window. The
/// identity for [ChartBucket.day].
ChartSpan chartWindowOf(
  ChartRange range, {
  required int today,
  ChartSpan? span,
  int? firstValueDay,
  int? lastValueDay,
  ChartBucket bucket = ChartBucket.day,
  int weekStart = DateTime.monday,
}) {
  final ChartSpan window;
  if (range == ChartRange.custom) {
    if (span == null) throw ArgumentError.notNull('span');
    window = span;
  } else {
    final first = chartRangeFirstDay(range, today);
    window = ChartSpan(
      firstDay:
          first ??
          math.min(firstValueDay ?? today, today - ChartLimits.allRangeMinDays),
      lastDay: first == null ? math.max(today, lastValueDay ?? today) : today,
    );
  }
  if (bucket == ChartBucket.day) return window;
  return ChartSpan(
    firstDay: chartBucketStart(
      window.firstDay,
      bucket,
      weekStart: weekStart,
    ).clamp(ChartSpan.minDay, ChartSpan.maxDay),
    lastDay: chartBucketEnd(
      window.lastDay,
      bucket,
      weekStart: weekStart,
    ).clamp(ChartSpan.minDay, ChartSpan.maxDay),
  );
}

/// The first day of the [bucket] that holds [day], a week starting on
/// [weekStart] (a `DateTime` weekday, [DateTime.monday]–[DateTime.sunday],
/// the calendar's — §14 CY): what a bucket's value is dated on, so every
/// search over a series' days stays a matter of days.
///
/// The calendar's own week, even where it starts before
/// [ChartSpan.minDay]: the plot numbers its week slots from it. What is
/// stored or drawn is clamped by its caller — the fold dates the first
/// week of the reader's years on [ChartSpan.minDay], and [chartWindowOf]
/// keeps inside them.
int chartBucketStart(int day, ChartBucket bucket, {required int weekStart}) {
  switch (bucket) {
    case ChartBucket.day:
      return day;
    case ChartBucket.week:
      return day - _daysIntoWeek(day, weekStart);
    case ChartBucket.month:
      return day - chartDateOfDay(day).day + 1;
  }
}

/// The last day of the [bucket] that holds [day]: [chartBucketStart]'s
/// other end, as unclamped as it.
int chartBucketEnd(int day, ChartBucket bucket, {required int weekStart}) {
  switch (bucket) {
    case ChartBucket.day:
      return day;
    case ChartBucket.week:
      return day - _daysIntoWeek(day, weekStart) + DateTime.daysPerWeek - 1;
    case ChartBucket.month:
      final date = chartDateOfDay(day);
      // Day 0 of a month is the last day of the one before.
      return chartDayOfDate(DateTime.utc(date.year, date.month + 1, 0));
  }
}

/// How many days [day] lies after the week's first, on a week starting on
/// [weekStart]: integer maths on the epoch day, whose day 0 was a Thursday.
int _daysIntoWeek(int day, int weekStart) {
  assert(
    weekStart >= DateTime.monday && weekStart <= DateTime.sunday,
    'weekday $weekStart',
  );
  final weekday = (day + DateTime.thursday - 1) % DateTime.daysPerWeek + 1;
  return (weekday - weekStart) % DateTime.daysPerWeek;
}

/// The earliest day any of [series] has a value on, or null where none has
/// one: where All starts, and where ◄ stops (CE).
int? chartFirstValueDay(Iterable<ChartSeriesData> series) {
  int? first;
  for (final one in series) {
    final days = one.days;
    if (days.isNotEmpty && (first == null || days.first < first)) {
      first = days.first;
    }
  }
  return first;
}

/// The latest day any of [series] has a value on, or null where none has
/// one: where All ends when it lies after today, and how far ► goes (CJ).
int? chartLastValueDay(Iterable<ChartSeriesData> series) {
  int? last;
  for (final one in series) {
    final days = one.days;
    if (days.isNotEmpty && (last == null || days.last > last)) {
      last = days.last;
    }
  }
  return last;
}

/// Whether an arrow may move [window], the window [range] shows, one step
/// later (a positive [direction]) or earlier (CE). Never under All. Later
/// only while the window ends before [today] or before [lastValueDay], the
/// latest value of every series (CJ); earlier only while it starts after
/// [firstValueDay] — the earliest value of every series, null where there
/// is none. Neither past the reader's years ([ChartSpan.stepped], under
/// the chart's [bucket]). A preset's window may step: it becomes a custom
/// one.
bool chartWindowCanStep(
  int direction, {
  required ChartRange range,
  required ChartSpan window,
  required int today,
  int? firstValueDay,
  int? lastValueDay,
  ChartBucket bucket = ChartBucket.day,
}) {
  if (range == ChartRange.all) return false;
  if (direction > 0) {
    if (window.lastDay >= math.max(today, lastValueDay ?? today)) return false;
  } else {
    if (firstValueDay == null || window.firstDay <= firstValueDay) {
      return false;
    }
  }
  return window.stepped(direction, bucket: bucket) != null;
}

/// The Timeframe sheet's shortcuts (CF), each a whole period around today.
enum ChartShortcut {
  thisWeek,
  lastWeek,
  thisMonth,
  lastMonth,
  thisYear,
  lastYear,
}

/// The window [shortcut] names on [today], a week starting on [weekStart]
/// (a `DateTime` weekday, [DateTime.monday]–[DateTime.sunday]). Whole
/// periods, so this week, month or year may end after today (CA) — kept
/// inside the reader's years ([ChartSpan.minDay]–[ChartSpan.maxDay]), which
/// a week or a year at their edge would leave.
ChartSpan chartShortcutSpan(
  ChartShortcut shortcut, {
  required int today,
  required int weekStart,
}) {
  final span = _shortcutSpan(shortcut, today: today, weekStart: weekStart);
  int clamped(int day) => day.clamp(ChartSpan.minDay, ChartSpan.maxDay);
  return ChartSpan(
    firstDay: clamped(span.firstDay),
    lastDay: clamped(span.lastDay),
  );
}

ChartSpan _shortcutSpan(
  ChartShortcut shortcut, {
  required int today,
  required int weekStart,
}) {
  assert(
    weekStart >= DateTime.monday && weekStart <= DateTime.sunday,
    'weekday $weekStart',
  );
  final date = chartDateOfDay(today);
  switch (shortcut) {
    case ChartShortcut.thisWeek || ChartShortcut.lastWeek:
      final back = (date.weekday - weekStart) % DateTime.daysPerWeek;
      final first =
          today -
          back -
          (shortcut == ChartShortcut.lastWeek ? DateTime.daysPerWeek : 0);
      return ChartSpan(
        firstDay: first,
        lastDay: first + DateTime.daysPerWeek - 1,
      );
    case ChartShortcut.thisMonth:
      return _monthsSpan(date.year, date.month, 1);
    case ChartShortcut.lastMonth:
      return _monthsSpan(date.year, date.month - 1, 1);
    case ChartShortcut.thisYear:
      return _monthsSpan(date.year, DateTime.january, DateTime.monthsPerYear);
    case ChartShortcut.lastYear:
      return _monthsSpan(
        date.year - 1,
        DateTime.january,
        DateTime.monthsPerYear,
      );
  }
}

/// [months] whole months from the first day of [month] of [year]; a month
/// out of 1–12 rolls into the next or the last year, as `DateTime.utc` does.
ChartSpan _monthsSpan(int year, int month, int months) => ChartSpan(
  firstDay: chartDayOfDate(DateTime.utc(year, month)),
  // Day 0 of a month is the last day of the one before.
  lastDay: chartDayOfDate(DateTime.utc(year, month + months, 0)),
);

/// The arrows' step (CE).
extension ChartSpanSteps on ChartSpan {
  /// This window moved by its own length, later for a positive [direction]
  /// and earlier for a negative one: by its count of whole months where it
  /// starts on a month's first day and ends on a month's last — a month, a
  /// quarter, a year, whatever February holds — else by its count of days.
  /// Under a [ChartBucket.week] always by its days: a window of whole weeks
  /// may also be a whole February, and moved as a month it would no longer
  /// be whole weeks, so ◄ would not undo ►. Null where the result would
  /// leave the reader's years.
  ChartSpan? stepped(int direction, {ChartBucket bucket = ChartBucket.day}) {
    assert(direction != 0, 'a step goes somewhere');
    final sign = direction.sign;
    final first = chartDateOfDay(firstDay);
    final last = chartDateOfDay(lastDay);
    final ChartSpan moved;
    if (bucket != ChartBucket.week &&
        first.day == 1 &&
        chartDateOfDay(lastDay + 1).day == 1) {
      final months =
          (last.year - first.year) * DateTime.monthsPerYear +
          last.month -
          first.month +
          1;
      moved = _monthsSpan(first.year, first.month + sign * months, months);
    } else {
      moved = ChartSpan(
        firstDay: firstDay + sign * length,
        lastDay: lastDay + sign * length,
      );
    }
    if (moved.firstDay < ChartSpan.minDay || moved.lastDay > ChartSpan.maxDay) {
      return null;
    }
    return moved;
  }
}

int _monthsBack(int today, int months) {
  final date = chartDateOfDay(today);
  var year = date.year;
  var month = date.month - months;
  while (month < DateTime.january) {
    month += DateTime.monthsPerYear;
    year--;
  }
  // `DateTime.utc(y, m + 1, 0)` is the last day of month `m`.
  final lastDay = DateTime.utc(year, month + 1, 0).day;
  return chartDayOfDate(DateTime.utc(year, month, math.min(date.day, lastDay)));
}

/// One series' values by day, laid out for the plot: typed lists, no object
/// per point.
///
/// It knows nothing of notes — it is what any later source hands the plot
/// (T) — and its resolution is the day. Equality is identity: a reading
/// builds it whole, and comparing arrays on every state change would cost
/// more than the rebuild it saves.
@immutable
final class ChartSeriesData {
  /// Ascending, one entry per day that has a value — or per week or month
  /// that has one, dated on its first day (§14 CX). A day without one is
  /// absent, so a stretch without values has no vertices and the line
  /// crosses a trip without inventing days.
  final Int32List days;

  /// The folded value of each day of [days].
  final Float64List values;

  /// At each day of [days], the mean of the values of that day and the
  /// [averageDays] - 1 before it. Computed once with the data, never per
  /// range and never in paint.
  final Float64List average;

  /// The index of the first day drawn apart, after the day the series was
  /// read on; [days].length where there is none — and on a chart that takes
  /// its later values like the rest (§13.6 CP), whose days are all measured.
  /// The one boundary between what was measured and what is only drawn (CH,
  /// CI): the facts, the gap spacing, the plot and the readout all read it,
  /// so none asks for a today of its own.
  final int laterFrom;

  /// The days [average] means over, the day itself included: the chart's own
  /// number (§18 EQ), held beside the means it made so whatever rounds or
  /// names one reads the same window.
  final int averageDays;

  /// A series with no value at all: the plot's empty state.
  static final ChartSeriesData empty = ChartSeriesData(
    days: Int32List(0),
    values: Float64List(0),
    average: Float64List(0),
  );

  ChartSeriesData({
    required Int32List days,
    required Float64List values,
    required Float64List average,
    this.averageDays = ChartLimits.averageDaysDefault,
    int? laterFrom,
  }) : days = days.asUnmodifiableView(),
       values = values.asUnmodifiableView(),
       average = average.asUnmodifiableView(),
       laterFrom = laterFrom ?? days.length,
       assert(days.length == values.length),
       assert(days.length == average.length),
       assert(
         laterFrom == null || laterFrom >= 0 && laterFrom <= days.length,
         'laterFrom $laterFrom of ${days.length} days',
       ),
       assert(_isAscending(days), 'the days must be ascending');

  /// Whether [days] rises strictly. Only an `assert` calls it: ascending is
  /// part of the type (§4.5), and [factsBetween] answers a plausible wrong
  /// window on days that are not.
  static bool _isAscending(Int32List days) {
    for (var i = 1; i < days.length; i++) {
      if (days[i] <= days[i - 1]) return false;
    }
    return true;
  }

  /// The facts of the days [firstDay] to [lastDay], both counted in, by
  /// binary search on [days]: what a chart's Values band reads, over the
  /// window [chartWindowOf] gives, computed from the data and never from the
  /// plot. [goal] is the series' own, where it has one. They stop before
  /// [laterFrom] (CI): a value written for a day still to come is drawn,
  /// never measured, so a window that lies wholly after today has none, and
  /// only a series that measures its later days reads them (CR).
  ///
  /// The window is found in O(log n) but the low, the high and the mean are
  /// a walk of it and the median a sort of its copy, so an All window of
  /// years is thousands of iterations: the caller keeps the answer per window
  /// rather than ask again per frame.
  ChartRangeFacts factsBetween(int firstDay, int lastDay, {num? goal}) {
    final first = math.min(_lowerBound(firstDay), laterFrom);
    final count = math.min(_lowerBound(lastDay + 1), laterFrom) - first;
    if (count <= 0) {
      return ChartRangeFacts(firstIndex: first, count: 0);
    }
    final last = first + count - 1;
    var low = values[first];
    var high = values[first];
    var sum = 0.0;
    for (var i = first; i <= last; i++) {
      final value = values[i];
      if (value < low) low = value;
      if (value > high) high = value;
      sum += value;
    }
    final latest = values[last];
    return ChartRangeFacts(
      firstIndex: first,
      count: count,
      latest: latest,
      latestDay: days[last],
      change: count > 1 ? latest - values[first] : null,
      low: low,
      high: high,
      average: sum.isFinite ? sum / count : meanOf(values, first, last + 1),
      median: _medianOf(values, first, last + 1),
      goalDistance: goal == null ? null : goal - latest,
    );
  }

  /// The mean of `values[from..to - 1]`, finite wherever the values are: a
  /// day's total may pass the bound a single reading is held to, and a sum
  /// of such totals can pass a double's range where their mean does not —
  /// then each value is divided before it is added.
  static double meanOf(List<double> values, int from, int to) {
    final count = to - from;
    var sum = 0.0;
    for (var i = from; i < to; i++) {
      sum += values[i];
    }
    if (sum.isFinite) return sum / count;
    var mean = 0.0;
    for (var i = from; i < to; i++) {
      mean += values[i] / count;
    }
    return mean;
  }

  /// The middle of `values[from..to - 1]`, which holds at least one: of an
  /// even count the mean of the two middle ones (§18 EX), taken half by half
  /// because their sum can pass a double's range where they do not.
  static double _medianOf(Float64List values, int from, int to) {
    final sorted = values.sublist(from, to)..sort();
    final middle = sorted.length >> 1;
    return sorted.length.isOdd
        ? sorted[middle]
        : sorted[middle - 1] / 2 + sorted[middle] / 2;
  }

  /// The first index of [days] whose day is [day] or later; [days].length
  /// when every day is earlier.
  int _lowerBound(int day) {
    var low = 0;
    var high = days.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (days[middle] < day) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return low;
  }
}

/// What a range of a series reads as (§4.5). Every fact but the window is
/// null where the range holds no value; [change] is null with one value too,
/// since a single value is no change — the page writes "—" for each null,
/// and a window of nothing is the plot's empty state.
final class ChartRangeFacts extends Equatable {
  /// The first index of [ChartSeriesData.days] the range covers, and how
  /// many days of it the range holds: the window the plot draws, so it is
  /// never searched for twice.
  final int firstIndex;
  final int count;

  final double? latest;
  final int? latestDay;

  /// The last value less the first.
  final double? change;

  final double? low;
  final double? high;

  /// The mean of the range's values — not [ChartSeriesData.average], which
  /// is the trend's mean at each day.
  final double? average;

  /// The middle one of the range's values, or the mean of the two middle ones
  /// of an even count (§18 EX): half of them lie at or below it, so one
  /// extreme day does not move it as it moves [average].
  final double? median;

  /// The goal less the latest value: what is still to gain when positive,
  /// to lose when negative (92.5 against 90 is −2.5), as the readout writes
  /// it (the look's L10). Null where the series has no goal.
  final double? goalDistance;

  const ChartRangeFacts({
    required this.firstIndex,
    required this.count,
    this.latest,
    this.latestDay,
    this.change,
    this.low,
    this.high,
    this.average,
    this.median,
    this.goalDistance,
  });

  @override
  List<Object?> get props => [
    firstIndex,
    count,
    latest,
    latestDay,
    change,
    low,
    high,
    average,
    median,
    goalDistance,
  ];
}
