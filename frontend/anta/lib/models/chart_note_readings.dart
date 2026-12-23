import 'dart:math' as math;
import 'dart:typed_data';

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show immutable;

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

/// One note's readings for one series, as the notes source hands them over.
/// The order of a chart's notes is the order these are given in, and so the
/// order a day's values are folded in
/// (`docs/note-charts-roadmap.md` §4.5).
final class ChartNoteReadings extends Equatable {
  final String noteId;

  /// In the note's own line order; days may repeat, and one line may hold
  /// several readings.
  final List<ChartReading> readings;

  const ChartNoteReadings({required this.noteId, required this.readings});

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
  /// branches: everything downstream reads `laterFrom`. The 7-day average is
  /// computed here, once, with the data — it looks back only, so a later
  /// value never moves a day up to today.
  ///
  /// With a [bucket] other than a day, the readings of a whole week (one
  /// starting on [weekStart], a `DateTime` weekday) or month fold as a day's
  /// do (§14 CX), in the same order — so the bucket's last is its latest
  /// day's last — and the value is dated on the bucket's first day. The
  /// bucket that holds today is measured from its readings up to today (DA):
  /// under [ChartLater.apart] a reading after today inside it is counted and
  /// left out, and a bucket that starts after today is a later one. A week's
  /// or a month's 7-day average is its own value.
  factory ChartSeriesReading.fold({
    required List<ChartNoteReadings> notes,
    required ChartFold fold,
    required int today,
    ChartLater later = ChartLater.apart,
    ChartBucket bucket = ChartBucket.day,
    int weekStart = DateTime.monday,
  }) {
    final entries = <_FoldEntry>[];
    var afterToday = 0;
    for (var order = 0; order < notes.length; order++) {
      final note = notes[order];
      for (var seq = 0; seq < note.readings.length; seq++) {
        final reading = note.readings[seq];
        final start = bucket == ChartBucket.day
            ? reading.day
            // The reader's first week starts on its first day, so its value
            // lies inside every window that holds the readings.
            : math.max(
                chartBucketStart(reading.day, bucket, weekStart: weekStart),
                ChartSpan.minDay,
              );
        if (reading.day > today) {
          afterToday++;
          if (later == ChartLater.hidden) continue;
          if (later == ChartLater.apart && start <= today) continue;
        }
        entries.add(
          _FoldEntry(
            day: reading.day,
            bucket: start,
            value: reading.value,
            order: order,
            line: reading.line,
            seq: seq,
            noteId: note.noteId,
          ),
        );
      }
    }
    if (entries.isEmpty) {
      return ChartSeriesReading._(
        data: ChartSeriesData.empty,
        sources: const [],
        afterToday: afterToday,
      );
    }
    entries.sort(_FoldEntry.compare);

    final days = <int>[];
    final values = <double>[];
    final sources = <ChartValueSource>[];
    var from = 0;
    while (from < entries.length) {
      // Days sort before everything else, so a bucket's entries are
      // contiguous; for a day the bucket is the day.
      final day = entries[from].bucket;
      var to = from;
      while (to < entries.length && entries[to].bucket == day) {
        to++;
      }
      final folded = _foldDay(entries, from, to, fold);
      // A total or a mean of huge values can overflow to infinity, which no
      // axis can place: the day is left out, its source with it.
      if (!folded.value.isFinite) {
        from = to;
        continue;
      }
      final source = entries[folded.at];
      days.add(day);
      values.add(folded.value);
      sources.add((noteId: source.noteId, line: source.line));
      from = to;
    }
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
        average: _averageOf(dayList, valueList),
        laterFrom: laterFrom,
      ),
      sources: List.unmodifiable(sources),
      afterToday: afterToday,
    );
  }

  /// The value of the entries `from..to - 1`, all of one day or one bucket,
  /// and the entry the value is credited to: the last of their order for
  /// [ChartFold.last], [ChartFold.average] and [ChartFold.total], and the
  /// earliest that holds the extreme for the other two.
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
        if (fold == ChartFold.total) return (value: sum, at: to - 1);
        final count = to - from;
        if (sum.isFinite) return (value: sum / count, at: to - 1);
        // Their sum passed a double's range; their mean did not.
        var mean = 0.0;
        for (var i = from; i < to; i++) {
          mean += entries[i].value / count;
        }
        return (value: mean, at: to - 1);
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
  /// a value, each window summed afresh: at most seven values, one per day,
  /// so O(7n) whatever the gaps. Not a running sum: subtracting a very large
  /// value that left the window takes the small ones that came after it
  /// with it (999999999999999 then 0.3 averaged 0.25).
  static Float64List _averageOf(Int32List days, Float64List values) {
    final average = Float64List(days.length);
    var from = 0;
    for (var i = 0; i < days.length; i++) {
      final firstDay = days[i] - ChartSeriesData.averageDays + 1;
      while (days[from] < firstDay) {
        from++;
      }
      average[i] = ChartSeriesData.meanOf(values, from, i + 1);
    }
    return average;
  }
}

/// One value on its way through the fold, with what it takes to order it:
/// the chart's note [order], the [line] it was read from, then [seq], its
/// place among that note's readings. `List.sort` is not stable, and two
/// matches on one line — K's own `80kg x 5, 85kg x 3` — agree on everything
/// before it, so without [seq] "the last" would be whichever the sort left
/// last.
final class _FoldEntry {
  final int day;

  /// The first day of the bucket [day] falls in: what the fold groups by.
  final int bucket;
  final double value;
  final int order;
  final int line;
  final int seq;
  final String noteId;

  const _FoldEntry({
    required this.day,
    required this.bucket,
    required this.value,
    required this.order,
    required this.line,
    required this.seq,
    required this.noteId,
  });

  static int compare(_FoldEntry a, _FoldEntry b) {
    if (a.day != b.day) return a.day - b.day;
    if (a.order != b.order) return a.order - b.order;
    if (a.line != b.line) return a.line - b.line;
    return a.seq - b.seq;
  }
}
