import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/chart_note_readings.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';

/// The fold of `docs/note-charts-roadmap.md` §4.5: a day's several values
/// are ordered by the chart's note order, then by line, then by the order
/// the reader found them, and folded by the series' own rule (K); a value
/// after today is kept past `laterFrom` (CH); the trend's mean crosses a
/// gap without inventing days; and each day keeps the note and the line it
/// came from.
void main() {
  int dayOf(int year, int month, int day) =>
      chartDayOfDate(DateTime.utc(year, month, day));

  ChartSeriesReading foldOf(
    List<ChartNoteReadings> notes, {
    ChartFold fold = ChartFold.last,
    required int today,
  }) => ChartSeriesReading.fold(notes: notes, fold: fold, today: today);

  ChartNoteReadings note(String id, List<ChartReading> readings) =>
      ChartNoteReadings(noteId: id, readings: readings);

  group('the folds', () {
    final today = dayOf(2026, 12, 13);
    final day = dayOf(2026, 12, 10);
    final notes = [
      note('n1', [
        (day: day, value: 80, line: 4),
        (day: day, value: 85, line: 9),
      ]),
      note('n2', [(day: day, value: 60, line: 2)]),
    ];

    test('last takes the last of the chart\'s own order', () {
      final reading = foldOf(notes, fold: ChartFold.last, today: today);
      expect(reading.data.values, [60]);
      expect(reading.sources, [(noteId: 'n2', line: 2)]);
    });

    test('average means every match of the day', () {
      final reading = foldOf(notes, fold: ChartFold.average, today: today);
      expect(reading.data.values, [75]);
      expect(reading.sources, [(noteId: 'n2', line: 2)]);
    });

    test('total sums every match of the day', () {
      final reading = foldOf(notes, fold: ChartFold.total, today: today);
      expect(reading.data.values, [225]);
      expect(reading.sources, [(noteId: 'n2', line: 2)]);
    });

    test('highest and lowest keep the line that holds the value', () {
      final highest = foldOf(notes, fold: ChartFold.highest, today: today);
      expect(highest.data.values, [85]);
      expect(highest.sources, [(noteId: 'n1', line: 9)]);

      final lowest = foldOf(notes, fold: ChartFold.lowest, today: today);
      expect(lowest.data.values, [60]);
      expect(lowest.sources, [(noteId: 'n2', line: 2)]);
    });

    test('every fold of a day whose values cross zero', () {
      final mixed = [
        note('n1', [
          (day: day, value: -3, line: 1),
          (day: day, value: 5, line: 2),
          (day: day, value: -8, line: 3),
        ]),
      ];
      for (final (fold, value, line) in [
        (ChartFold.last, -8.0, 3),
        (ChartFold.average, -2.0, 3),
        (ChartFold.highest, 5.0, 2),
        (ChartFold.lowest, -8.0, 3),
        (ChartFold.total, -6.0, 3),
      ]) {
        final reading = foldOf(mixed, fold: fold, today: today);
        expect(reading.data.values, [value], reason: fold.name);
        expect(reading.sources.single.line, line, reason: fold.name);
      }
      final below = [
        note('n1', [
          (day: day, value: -3, line: 1),
          (day: day, value: -8, line: 2),
        ]),
      ];
      expect(foldOf(below, fold: ChartFold.highest, today: today).data.values, [
        -3,
      ], reason: 'no zero is taken for the highest');
    });

    test('a day whose fold overflows is left out, its source with it', () {
      final before = dayOf(2026, 12, 9);
      final after = dayOf(2026, 12, 11);
      final reading = foldOf(
        [
          note('n1', [
            (day: before, value: 80, line: 1),
            (day: day, value: 1e308, line: 2),
            (day: day, value: 1e308, line: 3),
            (day: after, value: 82, line: 4),
          ]),
        ],
        fold: ChartFold.total,
        today: today,
      );
      expect(reading.data.days, [before, after]);
      expect(reading.data.values, [80, 82]);
      expect(reading.sources, [
        (noteId: 'n1', line: 1),
        (noteId: 'n1', line: 4),
      ]);
      expect(reading.data.average.every((value) => value.isFinite), isTrue);
    });

    test('the earliest line holding the extreme wins the tie', () {
      final tied = [
        note('n1', [
          (day: day, value: 90, line: 2),
          (day: day, value: 80, line: 3),
          (day: day, value: 90, line: 5),
        ]),
      ];
      final highest = foldOf(tied, fold: ChartFold.highest, today: today);
      expect(highest.data.values, [90]);
      expect(highest.sources, [(noteId: 'n1', line: 2)]);

      final low = [
        note('n1', [
          (day: day, value: 70, line: 2),
          (day: day, value: 70, line: 6),
        ]),
      ];
      final lowest = foldOf(low, fold: ChartFold.lowest, today: today);
      expect(lowest.data.values, [70]);
      expect(lowest.sources, [(noteId: 'n1', line: 2)]);
    });

    test('two matches on one line fold in the order they were read', () {
      // K's own example: `80kg x 5, 85kg x 3` is two values of one line, and
      // neither the day, the note nor the line tells them apart.
      final oneLine = [
        note('n1', [
          (day: day, value: 80, line: 3),
          (day: day, value: 85, line: 3),
        ]),
      ];
      expect(foldOf(oneLine, today: today).data.values, [85]);
      expect(foldOf(oneLine, fold: ChartFold.total, today: today).data.values, [
        165,
      ]);
      expect(foldOf(oneLine, today: today).sources, [(noteId: 'n1', line: 3)]);
    });

    test('a day of many matches on one line keeps that order too', () {
      // Past 32 entries `List.sort` leaves insertion sort, which is stable,
      // for one that is not: without the reading's own place in the order,
      // "the last" would be whichever the sort left last.
      const count = 40;
      final many = [
        note('n1', [
          for (var i = 0; i < count; i++) (day: day, value: 1.0 * i, line: 7),
        ]),
      ];
      expect(foldOf(many, today: today).data.values, [count - 1]);
      expect(foldOf(many, fold: ChartFold.highest, today: today).data.values, [
        count - 1,
      ]);
      expect(foldOf(many, fold: ChartFold.total, today: today).data.values, [
        count * (count - 1) / 2,
      ]);
    });

    test('a day of one value folds to it whatever the rule', () {
      final one = [
        note('n1', [(day: day, value: 80.5, line: 0)]),
      ];
      for (final fold in ChartFold.values) {
        expect(foldOf(one, fold: fold, today: today).data.values, [80.5]);
      }
    });

    test('the days come out ascending whatever order they were read in', () {
      final reading = foldOf([
        note('n1', [
          (day: dayOf(2026, 12, 11), value: 2, line: 1),
          (day: dayOf(2026, 12, 9), value: 1, line: 7),
        ]),
        note('n2', [(day: dayOf(2026, 12, 10), value: 3, line: 0)]),
      ], today: today);
      expect(reading.data.days, [
        dayOf(2026, 12, 9),
        dayOf(2026, 12, 10),
        dayOf(2026, 12, 11),
      ]);
      expect(reading.data.values, [1, 3, 2]);
      expect(reading.sources, [
        (noteId: 'n1', line: 7),
        (noteId: 'n2', line: 0),
        (noteId: 'n1', line: 1),
      ]);
    });

    test('no reading at all is the empty state', () {
      final reading = foldOf([note('n1', const [])], today: today);
      expect(reading.data.days, isEmpty);
      expect(reading.data.values, isEmpty);
      expect(reading.data.average, isEmpty);
      expect(reading.sources, isEmpty);
    });
  });

  group('after today', () {
    final today = dayOf(2026, 12, 13);

    test('a value dated after today is kept, counted and later (CH)', () {
      final reading = foldOf([
        note('n1', [
          (day: today, value: 80, line: 1),
          (day: today + 1, value: 99, line: 2),
        ]),
      ], today: today);
      expect(reading.data.days, [today, today + 1]);
      expect(reading.data.values, [80, 99]);
      expect(reading.data.laterFrom, 1);
      expect(reading.afterToday, 1);
      expect(reading.sources[1], (noteId: 'n1', line: 2));
    });

    test('a day of only later values is the whole series, all later', () {
      final reading = foldOf([
        note('n1', [
          (day: today + 30, value: 99, line: 2),
          (day: today + 31, value: 98, line: 3),
        ]),
      ], today: today);
      expect(reading.data.days, [today + 30, today + 31]);
      expect(reading.data.laterFrom, 0);
      expect(reading.afterToday, 2);
      expect(reading.sources, hasLength(2));
    });

    test('with none after today laterFrom is the length', () {
      final reading = foldOf([
        note('n1', [
          (day: today - 1, value: 79, line: 0),
          (day: today, value: 80, line: 1),
        ]),
      ], today: today);
      expect(reading.data.laterFrom, 2);
      expect(reading.afterToday, 0);
    });

    test('today itself is not later', () {
      final reading = foldOf([
        note('n1', [(day: today, value: 80, line: 0)]),
      ], today: today);
      expect(reading.data.days, [today]);
      expect(reading.data.laterFrom, 1);
    });

    test('a day up to today folds and averages alike with later values', () {
      final measured = <ChartReading>[
        for (var d = 0; d < 10; d++)
          (day: today - 9 + d, value: 80.0 + d % 3, line: d),
      ];
      final alone = foldOf([note('n1', measured)], today: today);
      final withLater = foldOf([
        note('n1', [
          ...measured,
          (day: today + 1, value: 200, line: 20),
          (day: today + 3, value: 300, line: 21),
        ]),
      ], today: today);
      expect(withLater.data.laterFrom, alone.data.days.length);
      for (var i = 0; i < alone.data.days.length; i++) {
        expect(withLater.data.days[i], alone.data.days[i]);
        expect(withLater.data.values[i], alone.data.values[i]);
        expect(withLater.data.average[i], alone.data.average[i]);
      }
    });
  });

  group('what the chart makes of them (§13.6)', () {
    final today = dayOf(2026, 12, 13);
    final notes = [
      note('n1', [
        (day: today - 1, value: 79, line: 0),
        (day: today, value: 80, line: 1),
        (day: today + 1, value: 99, line: 2),
        (day: today + 3, value: 97, line: 3),
      ]),
      note('n2', [(day: today + 3, value: 101, line: 0)]),
    ];

    ChartSeriesReading foldAs(ChartLater later) => ChartSeriesReading.fold(
      notes: notes,
      fold: ChartFold.last,
      today: today,
      later: later,
    );

    test('apart is the default and keeps them past laterFrom (CH)', () {
      final apart = foldAs(ChartLater.apart);
      final byDefault = foldOf(notes, today: today);
      expect(apart.data.days, [today - 1, today, today + 1, today + 3]);
      expect(apart.data.laterFrom, 2);
      expect(apart.afterToday, 3);
      expect(byDefault.data.days, apart.data.days);
      expect(byDefault.data.values, apart.data.values);
      expect(byDefault.data.average, apart.data.average);
      expect(byDefault.data.laterFrom, apart.data.laterFrom);
      expect(byDefault.sources, apart.sources);
    });

    test('alike keeps them as ordinary days, laterFrom the length (CP)', () {
      final alike = foldAs(ChartLater.alike);
      final apart = foldAs(ChartLater.apart);
      expect(alike.data.days, apart.data.days);
      expect(alike.data.values, apart.data.values);
      expect(alike.data.laterFrom, alike.data.days.length);
      expect(alike.afterToday, 3);
      expect(alike.sources, apart.sources);
      // The average on a later day is there, as on any other.
      expect(alike.data.average, apart.data.average);
      expect(alike.data.average[3], closeTo((79 + 80 + 99 + 101) / 4, 1e-9));
    });

    test('hidden leaves them out and still counts them (CQ)', () {
      final hidden = foldAs(ChartLater.hidden);
      expect(hidden.data.days, [today - 1, today]);
      expect(hidden.data.values, [79, 80]);
      expect(hidden.data.laterFrom, 2);
      expect(hidden.afterToday, 3);
      expect(hidden.sources, [
        (noteId: 'n1', line: 0),
        (noteId: 'n1', line: 1),
      ]);
    });

    test('hidden over only later values is the empty state, counted', () {
      final hidden = ChartSeriesReading.fold(
        notes: [
          note('n1', [(day: today + 5, value: 1, line: 0)]),
        ],
        fold: ChartFold.last,
        today: today,
        later: ChartLater.hidden,
      );
      expect(hidden.data.days, isEmpty);
      expect(hidden.sources, isEmpty);
      expect(hidden.afterToday, 1);
    });
  });

  group('the 7-day average', () {
    final today = dayOf(2026, 12, 31);
    final first = dayOf(2026, 12, 1);

    ChartSeriesData dataOf(List<ChartReading> readings) =>
        foldOf([note('n1', readings)], today: today).data;

    ChartSeriesData over(int averageDays, List<ChartReading> readings) =>
        ChartSeriesReading.fold(
          notes: [note('n1', readings)],
          fold: ChartFold.last,
          today: today,
          averageDays: averageDays,
        ).data;

    test('the data carries the days it means over, seven unless asked '
        '(§18 EZ)', () {
      final readings = [
        for (var i = 0; i < 20; i++)
          (day: first + i, value: 80 + i / 7, line: i),
      ];
      expect(dataOf(readings).averageDays, 7);
      expect(over(7, readings).average, dataOf(readings).average);
      expect(over(14, readings).averageDays, 14);
      expect(over(14, readings).values, dataOf(readings).values);
    });

    test('over 2, 14 and 365 days, the first and last day of each window '
        'counted in', () {
      final readings = [
        for (final (i, back) in [364, 363, 14, 13, 1, 0].indexed)
          (day: today - back, value: 10.0 * (i + 1), line: i),
      ];
      expect(over(2, readings).average, [10, 15, 30, 35, 50, 55]);
      expect(over(14, readings).average, [10, 15, 30, 35, 40, 50]);
      expect(over(365, readings).average, [10, 15, 20, 25, 30, 35]);
      final older = [(day: today - 365, value: 1000.0, line: 9), ...readings];
      expect(over(365, older).average.last, 35, reason: 'the 366th day back');
    });

    test('a very large value that has left a 14-day window takes no small '
        'one with it', () {
      final data = over(14, [
        (day: first, value: 999999999999999, line: 0),
        (day: first + 15, value: 0.3, line: 1),
        (day: first + 16, value: 0.6, line: 2),
      ]);
      expect(data.average, [999999999999999, 0.3, (0.3 + 0.6) / 2]);
      expect(
        over(14, [
          (day: first, value: 1.5e308, line: 0),
          (day: first + 13, value: 1.5e308, line: 1),
        ]).average,
        [1.5e308, 1.5e308],
      );
    });

    test('means the day and the six before it', () {
      final data = dataOf([
        for (var i = 0; i < 8; i++) (day: first + i, value: 10.0 * i, line: i),
      ]);
      expect(data.average[0], 0);
      expect(data.average[1], 5);
      expect(data.average[6], 30); // 0..60
      expect(data.average[7], 40); // 10..70, the first day has left
    });

    test('crosses zero with its values', () {
      final data = dataOf([
        for (final (i, value) in [-4.0, 2.0, 8.0, -10.0].indexed)
          (day: first + i, value: value, line: i),
      ]);
      expect(data.average, [-4, -1, 2, -1]);
    });

    test('a day exactly six back is still in the window, seven is not', () {
      expect(
        dataOf([
          (day: first, value: 10, line: 0),
          (day: first + 6, value: 20, line: 1),
        ]).average,
        [10, 15],
      );
      expect(
        dataOf([
          (day: first, value: 10, line: 0),
          (day: first + 7, value: 20, line: 1),
        ]).average,
        [10, 20],
      );
    });

    test('a stretch without values has no vertices', () {
      final data = dataOf([
        (day: first, value: 80, line: 0),
        (day: first + 1, value: 82, line: 1),
        (day: first + 12, value: 90, line: 2),
      ]);
      expect(data.days, [first, first + 1, first + 12]);
      expect(data.average, [80, 81, 90]);
    });

    test('is as long as the days', () {
      final data = dataOf([
        for (var i = 0; i < 20; i++) (day: first + i, value: 1, line: i),
      ]);
      expect(data.average, hasLength(data.days.length));
      expect(data.average.every((value) => value == 1), isTrue);
    });

    test('a very large value that has left the window takes no small one '
        'with it', () {
      final data = dataOf([
        (day: first, value: 999999999999999, line: 0),
        (day: first + 8, value: 0.3, line: 1),
        (day: first + 9, value: 0.6, line: 2),
      ]);
      expect(data.average, [999999999999999, 0.3, (0.3 + 0.6) / 2]);
    });

    test('values whose sum passes a double still have a mean', () {
      final data = dataOf([
        (day: first, value: 1.5e308, line: 0),
        (day: first + 1, value: 1.5e308, line: 1),
      ]);
      expect(data.average, [1.5e308, 1.5e308]);
    });
  });

  test(
    'a day averaged over values whose sum passes a double keeps its mean',
    () {
      final today = dayOf(2026, 12, 13);
      final day = dayOf(2026, 12, 10);
      final reading = foldOf(
        [
          note('n1', [
            (day: day, value: 1.5e308, line: 1),
            (day: day, value: 1.5e308, line: 2),
          ]),
        ],
        fold: ChartFold.average,
        today: today,
      );
      expect(reading.data.values, [1.5e308]);
    },
  );

  group('by week and by month (§14 CX)', () {
    // Wednesday; weeks start on Monday unless a test says otherwise.
    final today = dayOf(2026, 12, 16);
    final notes = [
      note('n1', [
        (day: dayOf(2026, 11, 20), value: 40, line: 0),
        (day: dayOf(2026, 12, 8), value: 10, line: 1),
        (day: dayOf(2026, 12, 10), value: 30, line: 5),
        (day: dayOf(2026, 12, 14), value: 7, line: 8),
      ]),
      note('n2', [
        (day: dayOf(2026, 12, 8), value: 20, line: 0),
        (day: dayOf(2026, 12, 12), value: 15, line: 3),
        (day: dayOf(2026, 12, 13), value: 5, line: 4),
        (day: dayOf(2026, 12, 1), value: 50, line: 9),
      ]),
    ];

    ChartSeriesReading foldBy(
      ChartBucket bucket,
      ChartFold fold, {
      List<ChartNoteReadings>? from,
      ChartLater later = ChartLater.apart,
      int weekStart = DateTime.monday,
    }) => ChartSeriesReading.fold(
      notes: from ?? notes,
      fold: fold,
      today: today,
      later: later,
      bucket: bucket,
      weekStart: weekStart,
    );

    test('a week folds every reading of its days, dated on its first', () {
      final weeks = [
        dayOf(2026, 11, 16),
        dayOf(2026, 11, 30),
        dayOf(2026, 12, 7),
        dayOf(2026, 12, 14),
      ];
      // The week of Dec 7 holds, in the fold's order: 10 (n1), 20 (n2) on
      // the 8th, 30 on the 10th, 15 on the 12th, 5 on the 13th.
      final expected = {
        ChartFold.last: (5.0, (noteId: 'n2', line: 4)),
        ChartFold.total: (80.0, (noteId: 'n2', line: 4)),
        ChartFold.average: (16.0, (noteId: 'n2', line: 4)),
        ChartFold.highest: (30.0, (noteId: 'n1', line: 5)),
        ChartFold.lowest: (5.0, (noteId: 'n2', line: 4)),
      };
      for (final MapEntry(key: fold, value: (value, source))
          in expected.entries) {
        final reading = foldBy(ChartBucket.week, fold);
        expect(reading.data.days, weeks, reason: '$fold');
        expect(reading.data.values, [40, 50, value, 7], reason: '$fold');
        expect(reading.sources[2], source, reason: '$fold');
        expect(reading.sources[3], (noteId: 'n1', line: 8), reason: '$fold');
        expect(reading.data.laterFrom, 4, reason: '$fold');
        expect(reading.afterToday, 0, reason: '$fold');
        // A week's 7-day average is its own value.
        expect(reading.data.average, reading.data.values, reason: '$fold');
      }
    });

    test('a month folds every reading of its days, dated on its first', () {
      final expected = {
        ChartFold.last: (7.0, (noteId: 'n1', line: 8)),
        ChartFold.total: (137.0, (noteId: 'n1', line: 8)),
        ChartFold.average: (137 / 7, (noteId: 'n1', line: 8)),
        ChartFold.highest: (50.0, (noteId: 'n2', line: 9)),
        ChartFold.lowest: (5.0, (noteId: 'n2', line: 4)),
      };
      for (final MapEntry(key: fold, value: (value, source))
          in expected.entries) {
        final reading = foldBy(ChartBucket.month, fold);
        expect(reading.data.days, [
          dayOf(2026, 11, 1),
          dayOf(2026, 12, 1),
        ], reason: '$fold');
        expect(reading.data.values[0], 40, reason: '$fold');
        expect(reading.data.values[1], closeTo(value, 1e-9), reason: '$fold');
        expect(reading.sources, [
          (noteId: 'n1', line: 0),
          source,
        ], reason: '$fold');
        expect(reading.data.average, reading.data.values, reason: '$fold');
      }
    });

    test('the week starts where the calendar says (CY)', () {
      final reading = foldBy(
        ChartBucket.week,
        ChartFold.total,
        weekStart: DateTime.sunday,
      );
      expect(reading.data.days, [
        dayOf(2026, 11, 15),
        dayOf(2026, 11, 29),
        dayOf(2026, 12, 6),
        dayOf(2026, 12, 13),
      ]);
      // The 13th, a Sunday, opens the last week beside the 14th.
      expect(reading.data.values, [40, 50, 75, 12]);
      final saturday = foldBy(
        ChartBucket.week,
        ChartFold.total,
        weekStart: DateTime.saturday,
      );
      expect(saturday.data.days.last, dayOf(2026, 12, 12));
      expect(saturday.data.values.last, 27);
    });

    group('after today (DA)', () {
      // Tuesday measured; Friday later this week; next Tuesday; January.
      final later = [
        note('n1', [
          (day: dayOf(2026, 12, 15), value: 1, line: 0),
          (day: dayOf(2026, 12, 18), value: 2, line: 1),
          (day: dayOf(2026, 12, 22), value: 3, line: 2),
          (day: dayOf(2027, 1, 5), value: 4, line: 3),
        ]),
      ];
      final thisWeek = dayOf(2026, 12, 14);
      final nextWeek = dayOf(2026, 12, 21);
      final january = dayOf(2027, 1, 4);

      test('apart: today\'s week is measured up to today, a later week is '
          'a later bucket', () {
        final reading = foldBy(ChartBucket.week, ChartFold.total, from: later);
        expect(reading.data.days, [thisWeek, nextWeek, january]);
        expect(reading.data.values, [1, 3, 4]);
        expect(reading.data.laterFrom, 1);
        expect(reading.afterToday, 3);
        expect(reading.sources, [
          (noteId: 'n1', line: 0),
          (noteId: 'n1', line: 2),
          (noteId: 'n1', line: 3),
        ]);
      });

      test('apart by month: the month of today drops its later days', () {
        final reading = foldBy(ChartBucket.month, ChartFold.total, from: later);
        expect(reading.data.days, [dayOf(2026, 12, 1), dayOf(2027, 1, 1)]);
        expect(reading.data.values, [1, 4]);
        expect(reading.data.laterFrom, 1);
        expect(reading.afterToday, 3);
      });

      test('alike folds them all in, laterFrom the length (CP)', () {
        final reading = foldBy(
          ChartBucket.week,
          ChartFold.total,
          from: later,
          later: ChartLater.alike,
        );
        expect(reading.data.days, [thisWeek, nextWeek, january]);
        expect(reading.data.values, [3, 3, 4]);
        expect(reading.data.laterFrom, 3);
        expect(reading.afterToday, 3);
        expect(reading.sources.first, (noteId: 'n1', line: 1));
      });

      test('hidden drops them all and counts them (CQ)', () {
        final reading = foldBy(
          ChartBucket.week,
          ChartFold.total,
          from: later,
          later: ChartLater.hidden,
        );
        expect(reading.data.days, [thisWeek]);
        expect(reading.data.values, [1]);
        expect(reading.data.laterFrom, 1);
        expect(reading.afterToday, 3);
      });

      test('a week of only later days inside today\'s is the empty state, '
          'counted', () {
        final reading = foldBy(
          ChartBucket.week,
          ChartFold.last,
          from: [
            note('n1', [(day: dayOf(2026, 12, 19), value: 9, line: 0)]),
          ],
        );
        expect(reading.data.days, isEmpty);
        expect(reading.sources, isEmpty);
        expect(reading.afterToday, 1);
      });

      test('a week that starts today holds a later reading of it as '
          'today\'s, counted and not folded', () {
        final reading = foldBy(
          ChartBucket.week,
          ChartFold.total,
          from: [
            note('n1', [
              (day: today, value: 1, line: 0),
              (day: today + 2, value: 2, line: 1),
            ]),
          ],
          weekStart: DateTime.wednesday,
        );
        expect(reading.data.days, [today]);
        expect(reading.data.values, [1]);
        expect(reading.data.laterFrom, 1, reason: 'no later bucket');
        expect(reading.afterToday, 1);
        expect(reading.sources, [(noteId: 'n1', line: 0)]);
      });
    });

    test('a leap February is one month of 29 days', () {
      final reading = foldBy(
        ChartBucket.month,
        ChartFold.total,
        from: [
          note('n1', [
            (day: dayOf(2024, 2, 1), value: 1, line: 0),
            (day: dayOf(2024, 2, 29), value: 2, line: 1),
            (day: dayOf(2024, 3, 1), value: 4, line: 2),
          ]),
        ],
      );
      expect(reading.data.days, [dayOf(2024, 2, 1), dayOf(2024, 3, 1)]);
      expect(reading.data.values, [3, 4]);
      expect(reading.sources.first, (noteId: 'n1', line: 1));
    });

    test('the reader\'s first week starts on its first day, so its value '
        'is in the window and its facts', () {
      for (final weekStart in [
        DateTime.monday,
        DateTime.sunday,
        DateTime.saturday,
      ]) {
        final reading = foldBy(
          ChartBucket.week,
          ChartFold.last,
          from: [
            note('n1', [(day: dayOf(1970, 1, 2), value: 5, line: 0)]),
          ],
          weekStart: weekStart,
        );
        final reason = 'weekday $weekStart';
        expect(reading.data.days, [ChartSpan.minDay], reason: reason);
        final window = chartWindowOf(
          ChartRange.all,
          today: today,
          firstValueDay: chartFirstValueDay([reading.data]),
          lastValueDay: chartLastValueDay([reading.data]),
          bucket: ChartBucket.week,
          weekStart: weekStart,
        );
        expect(window.firstDay, ChartSpan.minDay, reason: reason);
        final facts = reading.data.factsBetween(
          window.firstDay,
          window.lastDay,
        );
        expect(facts.count, 1, reason: reason);
        expect(facts.latest, 5, reason: reason);
      }
    });

    test('a day is the fold as it was, whatever the week start', () {
      final mixed = [
        note('n1', [
          (day: today - 1, value: 79, line: 0),
          (day: today, value: 80, line: 1),
          (day: today, value: 81, line: 2),
          (day: today + 1, value: 99, line: 3),
          (day: today + 3, value: 97, line: 4),
        ]),
      ];
      for (final later in ChartLater.values) {
        for (final fold in ChartFold.values) {
          final before = ChartSeriesReading.fold(
            notes: mixed,
            fold: fold,
            today: today,
            later: later,
          );
          final daily = foldBy(
            ChartBucket.day,
            fold,
            from: mixed,
            later: later,
            weekStart: DateTime.saturday,
          );
          final reason = '$later $fold';
          expect(daily.data.days, before.data.days, reason: reason);
          expect(daily.data.values, before.data.values, reason: reason);
          expect(daily.data.average, before.data.average, reason: reason);
          expect(daily.data.laterFrom, before.data.laterFrom, reason: reason);
          expect(daily.sources, before.sources, reason: reason);
          expect(daily.afterToday, before.afterToday, reason: reason);
        }
      }
      final apart = foldBy(ChartBucket.day, ChartFold.last, from: mixed);
      expect(apart.data.days, [today - 1, today, today + 1, today + 3]);
      expect(apart.data.laterFrom, 2);
    });
  });
}
