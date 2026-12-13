import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';

/// The series of `docs/note-charts-roadmap.md` §4.5: the day is counted from
/// the civil date and survives a daylight saving boundary, a day's several
/// values fold by the series' own rule in the chart's own order, nothing
/// after today is drawn, the 7-day average crosses a gap without inventing
/// days, and a range's facts read as the page writes them.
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

  group('the day number', () {
    test('counts the epoch day of a civil date', () {
      expect(dayOf(1970, 1, 1), 0);
      expect(dayOf(1970, 1, 2), 1);
      expect(dayOf(1969, 12, 31), -1);
    });

    test('drops the time of day and reads back as a UTC day', () {
      expect(
        chartDayOfDate(DateTime(2026, 3, 29, 23, 30)),
        chartDayOfDate(DateTime(2026, 3, 29)),
      );
      expect(chartDateOfDay(dayOf(2026, 3, 29)), DateTime.utc(2026, 3, 29));
    });

    test(
      'steps by one across every day of a year, daylight saving included',
      () {
        // Europe/Bucharest changes on the last Sunday of March and of October;
        // a whole year walked by calendar fields crosses both.
        final first = chartDayOfDate(DateTime(2026, 1, 1));
        for (var i = 1; i <= 365; i++) {
          expect(
            chartDayOfDate(DateTime(2026, 1, i)),
            first + i - 1,
            reason: 'day $i of 2026',
          );
        }
      },
    );

    test('names the day either side of both boundaries exactly once', () {
      for (final boundary in [DateTime(2026, 3, 29), DateTime(2026, 10, 25)]) {
        final before = chartDayOfDate(
          DateTime(boundary.year, boundary.month, boundary.day - 1, 12),
        );
        final on = chartDayOfDate(
          DateTime(boundary.year, boundary.month, boundary.day, 12),
        );
        final after = chartDayOfDate(
          DateTime(boundary.year, boundary.month, boundary.day + 1, 12),
        );
        expect(on - before, 1);
        expect(after - on, 1);
      }
    });
  });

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

    test('a value dated after today is not drawn', () {
      final reading = foldOf([
        note('n1', [
          (day: today, value: 80, line: 1),
          (day: today + 1, value: 99, line: 2),
        ]),
      ], today: today);
      expect(reading.data.days, [today]);
      expect(reading.data.values, [80]);
    });

    test('a day of only future values leaves no entry', () {
      final reading = foldOf([
        note('n1', [(day: today + 30, value: 99, line: 2)]),
      ], today: today);
      expect(reading.data.days, isEmpty);
      expect(reading.sources, isEmpty);
    });

    test('today itself is drawn', () {
      final reading = foldOf([
        note('n1', [(day: today, value: 80, line: 0)]),
      ], today: today);
      expect(reading.data.days, [today]);
    });
  });

  group('the 7-day average', () {
    final today = dayOf(2026, 12, 31);
    final first = dayOf(2026, 12, 1);

    ChartSeriesData dataOf(List<ChartReading> readings) =>
        foldOf([note('n1', readings)], today: today).data;

    test('means the day and the six before it', () {
      final data = dataOf([
        for (var i = 0; i < 8; i++) (day: first + i, value: 10.0 * i, line: i),
      ]);
      expect(data.average[0], 0);
      expect(data.average[1], 5);
      expect(data.average[6], 30); // 0..60
      expect(data.average[7], 40); // 10..70, the first day has left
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
  });

  group('a range\'s first day', () {
    test('is the same day one, three, six or twelve months back', () {
      final today = dayOf(2026, 12, 13);
      expect(chartRangeFirstDay(ChartRange.m1, today), dayOf(2026, 11, 13));
      expect(chartRangeFirstDay(ChartRange.m3, today), dayOf(2026, 9, 13));
      expect(chartRangeFirstDay(ChartRange.m6, today), dayOf(2026, 6, 13));
      expect(chartRangeFirstDay(ChartRange.y1, today), dayOf(2025, 12, 13));
    });

    test('is the month\'s last day where that day does not exist', () {
      expect(
        chartRangeFirstDay(ChartRange.m1, dayOf(2026, 3, 31)),
        dayOf(2026, 2, 28),
      );
      expect(
        chartRangeFirstDay(ChartRange.m3, dayOf(2026, 12, 31)),
        dayOf(2026, 9, 30),
      );
      expect(
        chartRangeFirstDay(ChartRange.y1, dayOf(2024, 2, 29)),
        dayOf(2023, 2, 28),
      );
    });

    test('all has none of its own', () {
      expect(chartRangeFirstDay(ChartRange.all, dayOf(2026, 12, 13)), isNull);
    });
  });

  group('a range\'s facts', () {
    final today = dayOf(2026, 12, 13);

    ChartSeriesData dataOf(List<ChartReading> readings) =>
        foldOf([note('n1', readings)], today: today).data;

    test('with no value are the empty state', () {
      final facts = dataOf(const []).factsFor(ChartRange.m3, today: today);
      expect(facts.count, 0);
      expect(facts.latest, isNull);
      expect(facts.latestDay, isNull);
      expect(facts.change, isNull);
      expect(facts.low, isNull);
      expect(facts.high, isNull);
      expect(facts.average, isNull);
      expect(facts.goalDistance, isNull);
    });

    test('with one value show the latest and no change', () {
      final facts = dataOf([
        (day: dayOf(2026, 12, 10), value: 80.5, line: 1),
      ]).factsFor(ChartRange.m3, today: today, goal: 85);
      expect(facts.count, 1);
      expect(facts.latest, 80.5);
      expect(facts.latestDay, dayOf(2026, 12, 10));
      expect(facts.change, isNull);
      expect(facts.low, 80.5);
      expect(facts.high, 80.5);
      expect(facts.average, 80.5);
      expect(facts.goalDistance, -4.5);
    });

    test('with many values read the window the range covers', () {
      final data = dataOf([
        (day: dayOf(2026, 9, 12), value: 100, line: 0),
        (day: dayOf(2026, 9, 13), value: 70, line: 1),
        (day: dayOf(2026, 10, 1), value: 90, line: 2),
        (day: dayOf(2026, 12, 13), value: 80, line: 3),
      ]);
      final facts = data.factsFor(ChartRange.m3, today: today, goal: 85);
      expect(facts.firstIndex, 1);
      expect(facts.count, 3);
      expect(facts.latest, 80);
      expect(facts.latestDay, today);
      expect(facts.change, 10); // 80 − 70, the day before the range left out
      expect(facts.low, 70);
      expect(facts.high, 90);
      expect(facts.average, 80);
      expect(facts.goalDistance, -5);
    });

    test('all starts at the first value', () {
      final facts = dataOf([
        (day: dayOf(2020, 1, 1), value: 100, line: 0),
        (day: dayOf(2026, 12, 13), value: 80, line: 1),
      ]).factsFor(ChartRange.all, today: today);
      expect(facts.firstIndex, 0);
      expect(facts.count, 2);
      expect(facts.change, -20);
      expect(facts.average, 90);
    });

    test('a range that holds nothing is the empty state too', () {
      final facts = dataOf([
        (day: dayOf(2026, 1, 1), value: 100, line: 0),
      ]).factsFor(ChartRange.m1, today: today);
      expect(facts.count, 0);
      expect(facts.latest, isNull);
    });

    test('the goal distance is positive above the goal', () {
      final facts = dataOf([
        (day: today, value: 87, line: 0),
      ]).factsFor(ChartRange.m1, today: today, goal: 85);
      expect(facts.goalDistance, 2);
    });
  });
}
