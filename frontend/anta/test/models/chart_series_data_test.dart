import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';

/// The plot's own kit of `docs/note-charts-roadmap.md` §4.5, which knows
/// nothing of notes: the day is counted from the civil date and survives a
/// daylight saving boundary, a range starts the same day months back, and a
/// range's facts read as the page writes them.
void main() {
  int dayOf(int year, int month, int day) =>
      chartDayOfDate(DateTime.utc(year, month, day));

  /// Facts and the window read no average, so these fixtures carry a zero
  /// one; the average is proved where it is computed
  /// (`chart_note_readings_test.dart`).
  ChartSeriesData dataOf(List<int> days, List<double> values) =>
      ChartSeriesData(
        days: Int32List.fromList(days),
        values: Float64List.fromList(values),
        average: Float64List(days.length),
      );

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

  group('the data', () {
    test('refuses days that do not ascend', () {
      expect(() => dataOf([5, 4], [1, 2]), throwsA(isA<AssertionError>()));
      expect(() => dataOf([5, 5], [1, 2]), throwsA(isA<AssertionError>()));
      expect(dataOf([4, 5], [1, 2]).days, [4, 5]);
    });

    test('is empty where there is no value at all', () {
      expect(ChartSeriesData.empty.days, isEmpty);
      expect(ChartSeriesData.empty.values, isEmpty);
      expect(ChartSeriesData.empty.average, isEmpty);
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

    test('with no value are the empty state', () {
      final facts = ChartSeriesData.empty.factsFor(
        ChartRange.m3,
        today: today,
        goal: 85,
      );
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
      final facts = dataOf(
        [dayOf(2026, 12, 10)],
        [80.5],
      ).factsFor(ChartRange.m3, today: today, goal: 85);
      expect(facts.count, 1);
      expect(facts.latest, 80.5);
      expect(facts.latestDay, dayOf(2026, 12, 10));
      expect(facts.change, isNull);
      expect(facts.low, 80.5);
      expect(facts.high, 80.5);
      expect(facts.average, 80.5);
      expect(facts.goalDistance, 4.5);
    });

    test('with many values read the window the range covers', () {
      final data = dataOf(
        [
          dayOf(2026, 9, 12),
          dayOf(2026, 9, 13),
          dayOf(2026, 10, 1),
          dayOf(2026, 12, 13),
        ],
        [100, 70, 90, 80],
      );
      final facts = data.factsFor(ChartRange.m3, today: today, goal: 85);
      expect(facts.firstIndex, 1);
      expect(facts.count, 3);
      expect(facts.latest, 80);
      expect(facts.latestDay, today);
      expect(facts.change, 10); // 80 − 70, the day before the range left out
      expect(facts.low, 70);
      expect(facts.high, 90);
      expect(facts.average, 80);
      expect(facts.goalDistance, 5);
    });

    test('all starts at the first value', () {
      final facts = dataOf(
        [dayOf(2020, 1, 1), dayOf(2026, 12, 13)],
        [100, 80],
      ).factsFor(ChartRange.all, today: today);
      expect(facts.firstIndex, 0);
      expect(facts.count, 2);
      expect(facts.change, -20);
      expect(facts.average, 90);
    });

    test('values whose sum passes a double still have a mean', () {
      final facts = dataOf(
        [dayOf(2026, 12, 12), dayOf(2026, 12, 13)],
        [1.5e308, 1.5e308],
      ).factsFor(ChartRange.m1, today: today);
      expect(facts.average, 1.5e308);
    });

    test('a range that holds nothing is the empty state too', () {
      final facts = dataOf(
        [dayOf(2026, 1, 1)],
        [100],
      ).factsFor(ChartRange.m1, today: today);
      expect(facts.count, 0);
      expect(facts.latest, isNull);
    });

    test('the goal distance is negative above the goal', () {
      final facts = dataOf(
        [today],
        [87],
      ).factsFor(ChartRange.m1, today: today, goal: 85);
      expect(facts.goalDistance, -2);
    });
  });
}
