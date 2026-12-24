import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/chart_note_readings.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';

/// The merging fold of `docs/note-charts-roadmap.md` §16 DQ against the fold
/// it replaced — kept here as the reference, an object per reading sorted by
/// (day, note, line, place) — over seeded random inputs: every answer the
/// same, every double bit for bit — in random order, and already ordered as
/// the read pass hands every note over. The trend's means are held to their
/// definition over other numbers of days too (§18 FC).
void main() {
  group('ordered readings (§16 DQ)', () {
    test('a note already ordered answers itself', () {
      final note = ChartNoteReadings(
        noteId: 'a',
        readings: const [
          (day: 1, value: 1, line: 4),
          (day: 1, value: 2, line: 4),
          (day: 2, value: 3, line: 0),
        ],
      );
      expect(identical(note.ordered(), note), isTrue);
    });

    test('a note out of order is ordered by day, then line, then place', () {
      final note = ChartNoteReadings(
        noteId: 'a',
        readings: const [
          (day: 3, value: 1, line: 0),
          (day: 1, value: 2, line: 5),
          (day: 1, value: 3, line: 2),
          (day: 1, value: 4, line: 5),
        ],
      );
      expect(note.ordered().readings, const [
        (day: 1, value: 3, line: 2),
        (day: 1, value: 2, line: 5),
        (day: 1, value: 4, line: 5),
        (day: 3, value: 1, line: 0),
      ]);
      expect(note.ordered().noteId, 'a');
    });
  });

  group('the fold against the sorting one it replaced', () {
    final today = chartDayOfDate(DateTime.utc(2026, 12, 13));
    // The reader's first days, where a week's start is held to the span.
    final nearStart = ChartSpan.minDay + 12;

    void agrees(
      List<ChartNoteReadings> notes,
      int at,
      math.Random random,
      int seed,
    ) {
      for (final fold in ChartFold.values) {
        for (final bucket in ChartBucket.values) {
          for (final later in ChartLater.values) {
            final weekStart = 1 + random.nextInt(7);
            final reason =
                'seed $seed, $fold, $bucket, $later, week $weekStart';
            final actual = ChartSeriesReading.fold(
              notes: notes,
              fold: fold,
              today: at,
              later: later,
              bucket: bucket,
              weekStart: weekStart,
            );
            final expected = _oracleFold(
              notes: notes,
              fold: fold,
              today: at,
              later: later,
              bucket: bucket,
              weekStart: weekStart,
            );
            expect(actual.data.days, expected.days, reason: reason);
            expect(
              _bits(actual.data.values),
              _bits(expected.values),
              reason: reason,
            );
            expect(
              _bits(actual.data.average),
              _bits(expected.average),
              reason: reason,
            );
            expect(actual.data.laterFrom, expected.laterFrom, reason: reason);
            expect(actual.sources, expected.sources, reason: reason);
            expect(actual.afterToday, expected.afterToday, reason: reason);
            expect(actual.data.averageDays, 7, reason: reason);

            // The trend is a daily chart's (DB); the number of days changes
            // the means and nothing else of the fold.
            if (bucket != ChartBucket.day) continue;
            for (final days in const [2, 14, 365]) {
              final trend = ChartSeriesReading.fold(
                notes: notes,
                fold: fold,
                today: at,
                later: later,
                bucket: bucket,
                weekStart: weekStart,
                averageDays: days,
              );
              expect(trend.data.days, expected.days, reason: reason);
              expect(
                _bits(trend.data.values),
                _bits(expected.values),
                reason: '$reason, $days days',
              );
              expect(
                _bits(trend.data.average),
                _bits(_oracleAverage(expected.days, expected.values, days)),
                reason: '$reason, $days days',
              );
            }
          }
        }
      }
    }

    for (var seed = 0; seed < 300; seed++) {
      test('seed $seed', () {
        final random = math.Random(seed);
        final at = seed % 5 == 4 ? nearStart : today;
        agrees(_randomNotes(random, at), at, random, seed);
      });
    }

    // What every real fold is handed: notes the read pass already ordered,
    // so the merge takes them as they are, with several readings on one day
    // and one line.
    for (var seed = 0; seed < 60; seed++) {
      test('ordered seed $seed', () {
        final random = math.Random(1000 + seed);
        final at = seed % 5 == 4 ? nearStart : today;
        final notes = _orderedNotes(random, at);
        for (final note in notes) {
          expect(identical(note.ordered(), note), isTrue);
        }
        expect(
          notes.any((note) => _holdsSharedLine(note.readings)),
          isTrue,
          reason: 'one day and line holds several readings',
        );
        agrees(notes, at, random, 1000 + seed);
      });
    }

    test('huge values overflow some sums in the seeds', () {
      // The seeds would prove nothing of the mean's fallback if no sum ever
      // passed a double's range.
      var overflowed = 0;
      for (var seed = 0; seed < 300; seed++) {
        final random = math.Random(seed);
        final at = seed % 5 == 4 ? ChartSpan.minDay + 12 : today;
        final notes = _randomNotes(random, at);
        final reading = ChartSeriesReading.fold(
          notes: notes,
          fold: ChartFold.total,
          today: at,
          later: ChartLater.alike,
          bucket: ChartBucket.month,
        );
        final mean = ChartSeriesReading.fold(
          notes: notes,
          fold: ChartFold.average,
          today: at,
          later: ChartLater.alike,
          bucket: ChartBucket.month,
        );
        if (mean.data.days.length > reading.data.days.length) overflowed++;
      }
      expect(overflowed, greaterThan(0));
    });
  });
}

/// One to eight notes of readings in random order, with repeated days and
/// lines, around [today] on both sides, some values large enough that a
/// sum of a few overflows.
List<ChartNoteReadings> _randomNotes(math.Random random, int today) {
  final count = 1 + random.nextInt(8);
  return [
    for (var note = 0; note < count; note++)
      ChartNoteReadings(
        noteId: 'note-$note',
        readings: [
          for (var i = random.nextInt(40); i > 0; i--)
            (
              day: math.max(ChartSpan.minDay, today - 45 + random.nextInt(90)),
              value: _randomValue(random),
              line: random.nextInt(12),
            ),
        ],
      ),
  ];
}

/// One to eight notes, each already ordered by day, then line, as the read
/// pass remembers them, its first day and line holding two to four readings
/// and every other one to four.
List<ChartNoteReadings> _orderedNotes(math.Random random, int today) {
  final count = 1 + random.nextInt(8);
  return [
    for (var note = 0; note < count; note++)
      ChartNoteReadings(
        noteId: 'note-$note',
        readings: _orderedReadings(random, today),
      ),
  ];
}

List<ChartReading> _orderedReadings(math.Random random, int today) {
  final slots = [
    for (var i = 1 + random.nextInt(30); i > 0; i--)
      (
        day: math.max(ChartSpan.minDay, today - 45 + random.nextInt(90)),
        line: random.nextInt(12),
      ),
  ]..sort((a, b) => a.day != b.day ? a.day - b.day : a.line - b.line);
  return [
    for (var at = 0; at < slots.length; at++)
      for (
        var i = at == 0 ? 2 + random.nextInt(3) : 1 + random.nextInt(4);
        i > 0;
        i--
      )
        (day: slots[at].day, value: _randomValue(random), line: slots[at].line),
  ];
}

bool _holdsSharedLine(List<ChartReading> readings) {
  for (var i = 1; i < readings.length; i++) {
    if (readings[i].day == readings[i - 1].day &&
        readings[i].line == readings[i - 1].line) {
      return true;
    }
  }
  return false;
}

double _randomValue(math.Random random) => switch (random.nextInt(10)) {
  0 => 1.6e308 * random.nextDouble(),
  1 => -1.6e308 * random.nextDouble(),
  2 => (random.nextInt(2000) - 1000).toDouble(),
  _ => (random.nextDouble() - 0.3) * 200,
};

List<int> _bits(Float64List values) =>
    Int64List.view(values.buffer, values.offsetInBytes, values.length);

/// The fold as it stood before §16 DQ, copied whole: an object per reading,
/// one sort over all of them, then each bucket folded from the sorted run.
({
  Int32List days,
  Float64List values,
  Float64List average,
  int laterFrom,
  List<ChartValueSource> sources,
  int afterToday,
})
_oracleFold({
  required List<ChartNoteReadings> notes,
  required ChartFold fold,
  required int today,
  required ChartLater later,
  required ChartBucket bucket,
  required int weekStart,
}) {
  final entries = <_OracleEntry>[];
  var afterToday = 0;
  for (var order = 0; order < notes.length; order++) {
    final note = notes[order];
    for (var seq = 0; seq < note.readings.length; seq++) {
      final reading = note.readings[seq];
      final start = bucket == ChartBucket.day
          ? reading.day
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
        _OracleEntry(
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
  entries.sort(_OracleEntry.compare);

  final days = <int>[];
  final values = <double>[];
  final sources = <ChartValueSource>[];
  var from = 0;
  while (from < entries.length) {
    final day = entries[from].bucket;
    var to = from;
    while (to < entries.length && entries[to].bucket == day) {
      to++;
    }
    final folded = _oracleFoldDay(entries, from, to, fold);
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
    return (
      days: ChartSeriesData.empty.days,
      values: ChartSeriesData.empty.values,
      average: ChartSeriesData.empty.average,
      laterFrom: ChartSeriesData.empty.laterFrom,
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
  return (
    days: dayList,
    values: valueList,
    average: _oracleAverage(dayList, valueList, 7),
    laterFrom: laterFrom,
    sources: sources,
    afterToday: afterToday,
  );
}

/// The mean at each day of [dayList] over the [averageDays] days that end on
/// it, its window found afresh from the day itself.
Float64List _oracleAverage(
  Int32List dayList,
  Float64List valueList,
  int averageDays,
) {
  final average = Float64List(dayList.length);
  for (var i = 0; i < dayList.length; i++) {
    var first = i;
    while (first > 0 && dayList[i] - dayList[first - 1] < averageDays) {
      first--;
    }
    average[i] = ChartSeriesData.meanOf(valueList, first, i + 1);
  }
  return average;
}

({double value, int at}) _oracleFoldDay(
  List<_OracleEntry> entries,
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

final class _OracleEntry {
  final int day;
  final int bucket;
  final double value;
  final int order;
  final int line;
  final int seq;
  final String noteId;

  const _OracleEntry({
    required this.day,
    required this.bucket,
    required this.value,
    required this.order,
    required this.line,
    required this.seq,
    required this.noteId,
  });

  static int compare(_OracleEntry a, _OracleEntry b) {
    if (a.day != b.day) return a.day - b.day;
    if (a.order != b.order) return a.order - b.order;
    if (a.line != b.line) return a.line - b.line;
    return a.seq - b.seq;
  }
}
