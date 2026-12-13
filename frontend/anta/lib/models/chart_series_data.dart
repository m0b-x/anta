import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';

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
/// series holds, so it has no first day of its own and answers null.
int? chartRangeFirstDay(ChartRange range, int today) => switch (range) {
  ChartRange.m1 => _monthsBack(today, 1),
  ChartRange.m3 => _monthsBack(today, 3),
  ChartRange.m6 => _monthsBack(today, 6),
  ChartRange.y1 => _monthsBack(today, DateTime.monthsPerYear),
  ChartRange.all => null,
};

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

/// One value a source read: the civil day it is dated on, the value, and the
/// index of the line it was read from — never the line's text (T).
typedef ChartReading = ({int day, double value, int line});

/// Where a day's value was read: the note it came from and the line of it
/// the fold picked — the day's last contributing line for
/// [ChartFold.average] and [ChartFold.total] — so a row of Values can open
/// its note.
typedef ChartValueSource = ({String noteId, int line});

/// One note's readings for one series, as the notes source hands them over.
/// The order of a chart's notes is the order these are given in, and so the
/// order a day's values are folded in (§4.5).
final class ChartNoteReadings extends Equatable {
  final String noteId;

  /// In the note's own line order; days may repeat.
  final List<ChartReading> readings;

  const ChartNoteReadings({required this.noteId, required this.readings});

  @override
  List<Object?> get props => [noteId, readings];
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
  /// Ascending, one entry per day that has a value. A day without one is
  /// absent, so a stretch without values has no vertices and the line
  /// crosses a trip without inventing days.
  final Int32List days;

  /// The folded value of each day of [days].
  final Float64List values;

  /// At each day of [days], the mean of the values of that day and the
  /// [averageDays] - 1 before it. Computed once with the data, never per
  /// range and never in paint.
  final Float64List average;

  /// The days [average] means over, the day itself included.
  static const int averageDays = DateTime.daysPerWeek;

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
  }) : days = days.asUnmodifiableView(),
       values = values.asUnmodifiableView(),
       average = average.asUnmodifiableView(),
       assert(days.length == values.length),
       assert(days.length == average.length);

  /// The facts of [range] ending on [today], by binary search on [days]:
  /// what a chart's Values band reads, computed from the data and never from
  /// the plot. [goal] is the series' own, where it has one.
  ChartRangeFacts factsFor(ChartRange range, {required int today, num? goal}) {
    final from =
        chartRangeFirstDay(range, today) ?? (days.isEmpty ? today : days.first);
    final first = _lowerBound(from);
    final count = _lowerBound(today + 1) - first;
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
      average: sum / count,
      goalDistance: goal == null ? null : latest - goal,
    );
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
  /// is the 7-day mean at each day.
  final double? average;

  /// The latest value less the goal: positive above it, negative below.
  /// Null where the series has no goal.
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
    goalDistance,
  ];
}

/// What a source hands a page: the plot's [data] and, beside it and outside
/// it, where each of its days came from (T).
@immutable
final class ChartSeriesReading {
  final ChartSeriesData data;

  /// One entry per day of `data.days`, in its order.
  final List<ChartValueSource> sources;

  const ChartSeriesReading._({required this.data, required this.sources});

  /// Folds the readings of [notes] into one series: a day's values are
  /// ordered by the chart's note order, then by line, and folded by [fold]
  /// (K), with every match on a line a value. A value dated after [today] is
  /// left out (W), and the 7-day average is computed here, once, with the
  /// data.
  factory ChartSeriesReading.fold({
    required List<ChartNoteReadings> notes,
    required ChartFold fold,
    required int today,
  }) {
    final entries = <_FoldEntry>[];
    for (var order = 0; order < notes.length; order++) {
      final note = notes[order];
      for (final reading in note.readings) {
        if (reading.day > today) continue;
        entries.add(
          _FoldEntry(
            day: reading.day,
            value: reading.value,
            order: order,
            line: reading.line,
            noteId: note.noteId,
          ),
        );
      }
    }
    if (entries.isEmpty) {
      return ChartSeriesReading._(
        data: ChartSeriesData.empty,
        sources: const [],
      );
    }
    entries.sort(_FoldEntry.compare);

    final days = <int>[];
    final values = <double>[];
    final sources = <ChartValueSource>[];
    var from = 0;
    while (from < entries.length) {
      final day = entries[from].day;
      var to = from;
      while (to < entries.length && entries[to].day == day) {
        to++;
      }
      final folded = _foldDay(entries, from, to, fold);
      final source = entries[folded.at];
      days.add(day);
      values.add(folded.value);
      sources.add((noteId: source.noteId, line: source.line));
      from = to;
    }

    final dayList = Int32List.fromList(days);
    final valueList = Float64List.fromList(values);
    return ChartSeriesReading._(
      data: ChartSeriesData(
        days: dayList,
        values: valueList,
        average: _averageOf(dayList, valueList),
      ),
      sources: List.unmodifiable(sources),
    );
  }

  /// The value of the entries `from..to - 1`, all of one day, and the entry
  /// the value is credited to: the last of the day's order for [ChartFold.last],
  /// [ChartFold.average] and [ChartFold.total], and the earliest line that
  /// holds the extreme for the other two.
  static ({double value, int at}) _foldDay(
    List<_FoldEntry> entries,
    int from,
    int to,
    ChartFold fold,
  ) {
    switch (fold) {
      case ChartFold.last:
        return (value: entries[to - 1].value, at: to - 1);
      case ChartFold.average:
      case ChartFold.total:
        var sum = 0.0;
        for (var i = from; i < to; i++) {
          sum += entries[i].value;
        }
        final value = fold == ChartFold.average ? sum / (to - from) : sum;
        return (value: value, at: to - 1);
      case ChartFold.highest:
      case ChartFold.lowest:
        var at = from;
        for (var i = from + 1; i < to; i++) {
          final better = fold == ChartFold.highest
              ? entries[i].value > entries[at].value
              : entries[i].value < entries[at].value;
          if (better) at = i;
        }
        return (value: entries[at].value, at: at);
    }
  }

  /// The 7-day average at each day, by two pointers over the days that have
  /// a value: O(n), whatever the gaps between them.
  static Float64List _averageOf(Int32List days, Float64List values) {
    final average = Float64List(days.length);
    var from = 0;
    var sum = 0.0;
    for (var i = 0; i < days.length; i++) {
      sum += values[i];
      final firstDay = days[i] - ChartSeriesData.averageDays + 1;
      while (days[from] < firstDay) {
        sum -= values[from];
        from++;
      }
      average[i] = sum / (i - from + 1);
    }
    return average;
  }
}

/// One value on its way through the fold, with what it takes to order it:
/// the chart's note [order], then the [line] it was read from.
final class _FoldEntry {
  final int day;
  final double value;
  final int order;
  final int line;
  final String noteId;

  const _FoldEntry({
    required this.day,
    required this.value,
    required this.order,
    required this.line,
    required this.noteId,
  });

  static int compare(_FoldEntry a, _FoldEntry b) {
    if (a.day != b.day) return a.day - b.day;
    if (a.order != b.order) return a.order - b.order;
    return a.line - b.line;
  }
}
