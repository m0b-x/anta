import 'dart:math' as math;
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show immutable;

import '../constants/chart_limits.dart';
import 'chart_series_data.dart';
import 'saved_chart.dart';

/// One value a source read: the civil day it is dated on, the value, and the
/// index of the line it was read from — never the line's text (T).
typedef ChartReading = ({int day, double value, int line});

/// Where a day's value was read: the note it came from and the line of it
/// the fold picked — the day's last contributing line for
/// [ChartFold.average] and [ChartFold.total] — so a row of Values can open
/// its note.
typedef ChartValueSource = ({String noteId, int line});

/// One note's readings for one series. The order of a chart's notes is the
/// order these are given in, and so the order a day's values are folded in
/// (`docs/note-charts-roadmap.md` §4.5).
final class ChartNoteReadings extends Equatable {
  final String noteId;

  /// In any order: the fold takes them [ordered]. What the read pass hands
  /// over and remembers is already ordered by day, then line (§16 DQ); days
  /// may repeat, and one line may hold several readings, in the order the
  /// reader found them.
  final List<ChartReading> readings;

  const ChartNoteReadings({required this.noteId, required this.readings});

  /// These readings ordered by day, then line, then their own order — this
  /// very object when they already are (§16 DQ). [ChartSeriesReading.fold]
  /// merges notes in that order, so a note remembered ordered is ordered
  /// once per content and never again per fold.
  ChartNoteReadings ordered() {
    if (_isOrdered(readings)) return this;
    // `List.sort` is not stable: the original place breaks the last tie.
    final places = List<int>.generate(readings.length, (i) => i)
      ..sort((a, b) {
        final x = readings[a];
        final y = readings[b];
        if (x.day != y.day) return x.day - y.day;
        if (x.line != y.line) return x.line - y.line;
        return a - b;
      });
    return ChartNoteReadings(
      noteId: noteId,
      readings: List.unmodifiable([for (final at in places) readings[at]]),
    );
  }

  static bool _isOrdered(List<ChartReading> readings) {
    for (var i = 1; i < readings.length; i++) {
      final before = readings[i - 1];
      final reading = readings[i];
      if (reading.day < before.day ||
          (reading.day == before.day && reading.line < before.line)) {
        return false;
      }
    }
    return true;
  }

  @override
  List<Object?> get props => [noteId, readings];
}

/// What the notes source hands a page: the plot's [data] and, beside it and
/// outside it, where each of its days came from (T). This file holds every
/// type that knows of notes; [ChartSeriesData] knows of none.
@immutable
final class ChartSeriesReading {
  final ChartSeriesData data;

  /// One entry per day of `data.days`, in its order.
  final List<ChartValueSource> sources;

  /// Readings dated after today, whatever the chart makes of them (CO):
  /// under [ChartLater.apart] they are in [data] from its
  /// [ChartSeriesData.laterFrom] on, drawn but never measured (CH, CI);
  /// under [ChartLater.alike] they are ordinary days of it, and under
  /// [ChartLater.hidden] not in it at all. Counted here, where every reading
  /// is seen, because the preview lists only the days up to today and its
  /// count line says how many lie beyond.
  final int afterToday;

  const ChartSeriesReading._({
    required this.data,
    required this.sources,
    required this.afterToday,
  });

  /// Folds the readings of [notes] into one series: a day's values are
  /// ordered by the chart's note order, then by line, then by the order the
  /// reader found them on that line, and folded by [fold] (K), with every
  /// match on a line a value. A value dated after [today] is counted in
  /// [afterToday] and then treated as [later] says (CO): kept from
  /// [ChartSeriesData.laterFrom] on ([ChartLater.apart], CH), kept as an
  /// ordinary day with `laterFrom` at the end ([ChartLater.alike], CP), or
  /// left out ([ChartLater.hidden], CQ). This is the one place the option
  /// branches: everything downstream reads `laterFrom`. The trend's mean over
  /// [averageDays] is computed here, once, with the data (§18 FC) — it looks
  /// back only, so a later value never moves a day up to today.
  ///
  /// With a [bucket] other than a day, the readings of a whole week (one
  /// starting on [weekStart], a `DateTime` weekday) or month fold as a day's
  /// do (§14 CX), in the same order — so the bucket's last is its latest
  /// day's last — and the value is dated on the bucket's first day. The
  /// bucket that holds today is measured from its readings up to today (DA):
  /// under [ChartLater.apart] a reading after today inside it is counted and
  /// left out, and a bucket that starts after today is a later one. The trend
  /// is a daily chart's (DB): over a week or a month its mean still counts
  /// days, and nothing draws it.
  ///
  /// No reading becomes an object and nothing is sorted (§16 DQ): each note
  /// is [ChartNoteReadings.ordered] on the way in, a no-op for one the data
  /// service remembered, and the notes' runs are merged by day and then by
  /// note order, so a bucket's values pass in exactly the order the sort
  /// over (day, note, line, place) once gave them — every sum, bit for bit.
  factory ChartSeriesReading.fold({
    required List<ChartNoteReadings> notes,
    required ChartFold fold,
    required int today,
    ChartLater later = ChartLater.apart,
    ChartBucket bucket = ChartBucket.day,
    int weekStart = DateTime.monday,
    int averageDays = ChartLimits.averageDaysDefault,
  }) {
    assert(averageDays > 0, 'a mean over $averageDays days');
    final runs = [for (final note in notes) note.ordered().readings];
    final heads = List<int>.filled(runs.length, 0);
    final group = _BucketFold(fold);
    final days = <int>[];
    final values = <double>[];
    final sources = <ChartValueSource>[];
    var afterToday = 0;

    void close() {
      final value = group.value;
      // A total or a mean of huge values can overflow to infinity, which no
      // axis can place: the day is left out, its source with it.
      if (value.isFinite) {
        days.add(group.start);
        values.add(value);
        sources.add((noteId: group.noteId, line: group.line));
      }
      group.clear();
    }

    while (true) {
      // The earliest day any note still holds; every note's readings of it
      // are taken in the chart's note order, each note's in line order.
      var day = 0;
      var any = false;
      for (var order = 0; order < runs.length; order++) {
        final run = runs[order];
        final at = heads[order];
        if (at < run.length && (!any || run[at].day < day)) {
          day = run[at].day;
          any = true;
        }
      }
      if (!any) break;
      final start = bucket == ChartBucket.day
          ? day
          // The reader's first week starts on its first day, so its value
          // lies inside every window that holds the readings.
          : math.max(
              chartBucketStart(day, bucket, weekStart: weekStart),
              ChartSpan.minDay,
            );
      // Exhaustive with no default, so a choice added to [ChartLater] is a
      // compile error here and never a reading hidden in silence.
      final kept =
          day <= today ||
          switch (later) {
            ChartLater.apart => start > today,
            ChartLater.alike => true,
            ChartLater.hidden => false,
          };
      // Bucket starts never fall as days rise, so a bucket's readings are
      // contiguous; for a day the bucket is the day.
      if (kept && !group.isEmpty && group.start != start) close();
      for (var order = 0; order < runs.length; order++) {
        final run = runs[order];
        var at = heads[order];
        while (at < run.length && run[at].day == day) {
          final reading = run[at];
          if (day > today) afterToday++;
          if (kept) group.add(start, reading, notes[order].noteId);
          at++;
        }
        heads[order] = at;
      }
    }
    if (!group.isEmpty) close();
    if (days.isEmpty) {
      return ChartSeriesReading._(
        data: ChartSeriesData.empty,
        sources: const [],
        afterToday: afterToday,
      );
    }

    final dayList = Int32List.fromList(days);
    final valueList = Float64List.fromList(values);
    var laterFrom = dayList.length;
    while (later == ChartLater.apart &&
        laterFrom > 0 &&
        dayList[laterFrom - 1] > today) {
      laterFrom--;
    }
    return ChartSeriesReading._(
      data: ChartSeriesData(
        days: dayList,
        values: valueList,
        average: _averageOf(dayList, valueList, averageDays),
        averageDays: averageDays,
        laterFrom: laterFrom,
      ),
      sources: List.unmodifiable(sources),
      afterToday: afterToday,
    );
  }

  /// The mean of [averageDays] days at each day, by two pointers over the
  /// days that have a value, each window summed afresh: at most
  /// [averageDays] values, one per day, whatever the gaps — about a million
  /// additions for ten years of a daily log at a year's window. Not a running
  /// sum: subtracting a very large value that left the window takes the small
  /// ones that came after it with it (999999999999999 then 0.3 averaged
  /// 0.25).
  static Float64List _averageOf(
    Int32List days,
    Float64List values,
    int averageDays,
  ) {
    final average = Float64List(days.length);
    var from = 0;
    for (var i = 0; i < days.length; i++) {
      final firstDay = days[i] - averageDays + 1;
      while (days[from] < firstDay) {
        from++;
      }
      average[i] = ChartSeriesData.meanOf(values, from, i + 1);
    }
    return average;
  }
}

/// One day's or one bucket's fold as its readings pass, in the merge's
/// order, reused from one bucket to the next: the value and the reading it
/// is credited to — the last of their order for [ChartFold.last],
/// [ChartFold.average] and [ChartFold.total], and the earliest that holds
/// the extreme for the other two.
final class _BucketFold {
  final ChartFold fold;

  /// The bucket's first day: what the fold dates its value on.
  int start = 0;
  int _count = 0;
  double _value = 0;
  double _sum = 0.0;

  /// The mean's values, kept only for the fallback a sum past a double's
  /// range needs; one buffer for every bucket of the fold.
  final List<double> _values = [];

  String noteId = '';
  int line = 0;

  _BucketFold(this.fold);

  bool get isEmpty => _count == 0;

  void add(int bucketStart, ChartReading reading, String noteId) {
    final value = reading.value;
    final first = _count == 0;
    if (first) start = bucketStart;
    _count++;
    final credited = switch (fold) {
      ChartFold.last || ChartFold.total || ChartFold.average => true,
      ChartFold.highest => first || value > _value,
      ChartFold.lowest => first || value < _value,
    };
    if (fold == ChartFold.total || fold == ChartFold.average) _sum += value;
    if (fold == ChartFold.average) _values.add(value);
    if (credited) {
      _value = value;
      this.noteId = noteId;
      line = reading.line;
    }
  }

  double get value {
    switch (fold) {
      case ChartFold.last:
      case ChartFold.highest:
      case ChartFold.lowest:
        return _value;
      case ChartFold.total:
        return _sum;
      case ChartFold.average:
        if (_sum.isFinite) return _sum / _count;
        // Their sum passed a double's range; their mean did not.
        var mean = 0.0;
        for (final one in _values) {
          mean += one / _count;
        }
        return mean;
    }
  }

  void clear() {
    _count = 0;
    _sum = 0.0;
    _values.clear();
  }
}
