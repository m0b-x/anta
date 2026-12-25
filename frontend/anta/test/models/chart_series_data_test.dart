import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';

import '../widgets/support/series_plot_robot.dart' show ChartSeriesRangeFacts;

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
  ChartSeriesData dataOf(
    List<int> days,
    List<double> values, {
    int? laterFrom,
  }) => ChartSeriesData(
    days: Int32List.fromList(days),
    values: Float64List.fromList(values),
    average: Float64List(days.length),
    laterFrom: laterFrom,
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
      final facts = ChartSeriesData.empty.factsOver(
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
      ).factsOver(ChartRange.m3, today: today, goal: 85);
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
      final facts = data.factsOver(ChartRange.m3, today: today, goal: 85);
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
      ).factsOver(ChartRange.all, today: today);
      expect(facts.firstIndex, 0);
      expect(facts.count, 2);
      expect(facts.change, -20);
      expect(facts.average, 90);
    });

    test('values whose sum passes a double still have a mean', () {
      final facts = dataOf(
        [dayOf(2026, 12, 12), dayOf(2026, 12, 13)],
        [1.5e308, 1.5e308],
      ).factsOver(ChartRange.m1, today: today);
      expect(facts.average, 1.5e308);
    });

    test('a range that holds nothing is the empty state too', () {
      final facts = dataOf(
        [dayOf(2026, 1, 1)],
        [100],
      ).factsOver(ChartRange.m1, today: today);
      expect(facts.count, 0);
      expect(facts.latest, isNull);
    });

    test('the goal distance is negative above the goal', () {
      final facts = dataOf(
        [today],
        [87],
      ).factsOver(ChartRange.m1, today: today, goal: 85);
      expect(facts.goalDistance, -2);
    });

    test('six and twelve months read their own windows', () {
      final data = dataOf(
        [
          dayOf(2025, 12, 12),
          dayOf(2025, 12, 13),
          dayOf(2026, 6, 12),
          dayOf(2026, 6, 13),
          dayOf(2026, 12, 13),
        ],
        [50, 60, 70, 80, 90],
      );
      final m6 = data.factsOver(ChartRange.m6, today: today);
      expect(m6.firstIndex, 3);
      expect(m6.count, 2);
      expect(m6.change, 10);
      expect(m6.low, 80);
      final y1 = data.factsOver(ChartRange.y1, today: today);
      expect(y1.firstIndex, 1);
      expect(y1.count, 4);
      expect(y1.change, 30);
      expect(y1.average, 75);
    });

    group('with values after today (§13.6 CR)', () {
      final days = [today - 2, today, today + 3, today + 9];
      final values = <double>[70, 80, 90, 100];

      test('all reaches the last value where they are measured', () {
        final facts = dataOf(
          days,
          values,
        ).factsOver(ChartRange.all, today: today);
        expect(facts.firstIndex, 0);
        expect(facts.count, 4);
        expect(facts.latest, 100);
        expect(facts.latestDay, today + 9);
        expect(facts.change, 30);
        expect(facts.high, 100);
      });

      test('all stops at today where they are only drawn', () {
        final facts = dataOf(
          days,
          values,
          laterFrom: 2,
        ).factsOver(ChartRange.all, today: today);
        expect(facts.count, 2);
        expect(facts.latest, 80);
        expect(facts.latestDay, today);
        expect(facts.change, 10);
        expect(facts.high, 80);
      });

      test('a preset still ends today, measured or not', () {
        for (final laterFrom in [2, 4]) {
          final facts = dataOf(
            days,
            values,
            laterFrom: laterFrom,
          ).factsOver(ChartRange.m1, today: today);
          expect(facts.count, 2, reason: 'laterFrom $laterFrom');
          expect(facts.latest, 80, reason: 'laterFrom $laterFrom');
        }
      });

      test('all over values that all lie before today still ends today', () {
        final facts = dataOf(
          [today - 5, today - 1],
          [1, 2],
        ).factsOver(ChartRange.all, today: today);
        expect(facts.count, 2);
        expect(facts.latestDay, today - 1);
      });
    });
  });

  // §12: a window of days, its steps, its arrows and its shortcuts.
  ChartSpan spanOf(DateTime first, DateTime last) =>
      ChartSpan(firstDay: chartDayOfDate(first), lastDay: chartDayOfDate(last));

  group('a range\'s window', () {
    final today = dayOf(2026, 12, 13);

    test('a preset ends today, from its first day', () {
      for (final range in ChartRange.presets.where(
        (range) => range != ChartRange.all,
      )) {
        expect(
          chartWindowOf(range, today: today),
          ChartSpan(
            firstDay: chartRangeFirstDay(range, today)!,
            lastDay: today,
          ),
        );
      }
      expect(
        chartWindowOf(ChartRange.m1, today: today, firstValueDay: 0),
        spanOf(DateTime.utc(2026, 11, 13), DateTime.utc(2026, 12, 13)),
      );
    });

    test('all starts at the first value, at least two weeks back (BN)', () {
      expect(
        chartWindowOf(
          ChartRange.all,
          today: today,
          firstValueDay: dayOf(2020, 1, 1),
        ),
        ChartSpan(firstDay: dayOf(2020, 1, 1), lastDay: today),
      );
      expect(
        chartWindowOf(ChartRange.all, today: today, firstValueDay: today - 2),
        ChartSpan(firstDay: today - 13, lastDay: today),
      );
      expect(
        chartWindowOf(ChartRange.all, today: today),
        ChartSpan(firstDay: today - 13, lastDay: today),
      );
    });

    test('a custom one is its span, after today too', () {
      final span = spanOf(
        DateTime.utc(2026, 12, 7),
        DateTime.utc(2026, 12, 20),
      );
      expect(chartWindowOf(ChartRange.custom, today: today, span: span), span);
      expect(
        () => chartWindowOf(ChartRange.custom, today: today),
        throwsArgumentError,
      );
      expect(chartRangeFirstDay(ChartRange.custom, today), isNull);
    });

    test('all ends on the last value where it lies after today (CJ)', () {
      final later = today + 40;
      expect(
        chartWindowOf(
          ChartRange.all,
          today: today,
          firstValueDay: dayOf(2020, 1, 1),
          lastValueDay: later,
        ),
        ChartSpan(firstDay: dayOf(2020, 1, 1), lastDay: later),
      );
      expect(
        chartWindowOf(
          ChartRange.all,
          today: today,
          firstValueDay: dayOf(2020, 1, 1),
          lastValueDay: today - 5,
        ),
        ChartSpan(firstDay: dayOf(2020, 1, 1), lastDay: today),
        reason: 'a last value before today still ends on today',
      );
      for (final range in ChartRange.presets.where(
        (range) => range != ChartRange.all,
      )) {
        expect(
          chartWindowOf(range, today: today, lastValueDay: later),
          chartWindowOf(range, today: today),
          reason: '$range still ends today',
        );
      }
    });

    test('the last value is the latest of every series', () {
      expect(chartLastValueDay(const []), isNull);
      expect(chartLastValueDay([ChartSeriesData.empty]), isNull);
      expect(
        chartLastValueDay([
          dataOf([20, 30], [1, 2]),
          ChartSeriesData.empty,
          dataOf([10, 40], [1, 2], laterFrom: 1),
        ]),
        40,
      );
    });

    test('the first value is the earliest of every series', () {
      expect(chartFirstValueDay(const []), isNull);
      expect(chartFirstValueDay([ChartSeriesData.empty]), isNull);
      expect(
        chartFirstValueDay([
          dataOf([20, 30], [1, 2]),
          ChartSeriesData.empty,
          dataOf([10, 40], [1, 2]),
        ]),
        10,
      );
    });
  });

  group('a step (CE)', () {
    void steps(
      String what,
      ChartSpan from, {
      required ChartSpan? later,
      required ChartSpan? earlier,
    }) {
      test(what, () {
        expect(from.stepped(1), later, reason: 'later');
        expect(from.stepped(-1), earlier, reason: 'earlier');
      });
    }

    steps(
      'a week moves by seven days',
      spanOf(DateTime.utc(2026, 12, 7), DateTime.utc(2026, 12, 13)),
      later: spanOf(DateTime.utc(2026, 12, 14), DateTime.utc(2026, 12, 20)),
      earlier: spanOf(DateTime.utc(2026, 11, 30), DateTime.utc(2026, 12, 6)),
    );
    steps(
      'a run of days across February moves by its count',
      spanOf(DateTime.utc(2024, 2, 20), DateTime.utc(2024, 3, 5)),
      later: spanOf(DateTime.utc(2024, 3, 6), DateTime.utc(2024, 3, 20)),
      earlier: spanOf(DateTime.utc(2024, 2, 5), DateTime.utc(2024, 2, 19)),
    );
    steps(
      'a February that misses the leap day is days, not a month',
      spanOf(DateTime.utc(2024, 2, 1), DateTime.utc(2024, 2, 28)),
      later: spanOf(DateTime.utc(2024, 2, 29), DateTime.utc(2024, 3, 27)),
      earlier: spanOf(DateTime.utc(2024, 1, 4), DateTime.utc(2024, 1, 31)),
    );
    steps(
      'a month moves by a month',
      spanOf(DateTime.utc(2026, 4, 1), DateTime.utc(2026, 4, 30)),
      later: spanOf(DateTime.utc(2026, 5, 1), DateTime.utc(2026, 5, 31)),
      earlier: spanOf(DateTime.utc(2026, 3, 1), DateTime.utc(2026, 3, 31)),
    );
    steps(
      'a leap February is a whole month',
      spanOf(DateTime.utc(2024, 2, 1), DateTime.utc(2024, 2, 29)),
      later: spanOf(DateTime.utc(2024, 3, 1), DateTime.utc(2024, 3, 31)),
      earlier: spanOf(DateTime.utc(2024, 1, 1), DateTime.utc(2024, 1, 31)),
    );
    steps(
      'a month lands on February whole, leap year or not',
      spanOf(DateTime.utc(2026, 1, 1), DateTime.utc(2026, 1, 31)),
      later: spanOf(DateTime.utc(2026, 2, 1), DateTime.utc(2026, 2, 28)),
      earlier: spanOf(DateTime.utc(2025, 12, 1), DateTime.utc(2025, 12, 31)),
    );
    steps(
      'a month lands on a leap February whole',
      spanOf(DateTime.utc(2024, 3, 1), DateTime.utc(2024, 3, 31)),
      later: spanOf(DateTime.utc(2024, 4, 1), DateTime.utc(2024, 4, 30)),
      earlier: spanOf(DateTime.utc(2024, 2, 1), DateTime.utc(2024, 2, 29)),
    );
    steps(
      'a quarter moves by a quarter, across the year',
      spanOf(DateTime.utc(2026, 1, 1), DateTime.utc(2026, 3, 31)),
      later: spanOf(DateTime.utc(2026, 4, 1), DateTime.utc(2026, 6, 30)),
      earlier: spanOf(DateTime.utc(2025, 10, 1), DateTime.utc(2025, 12, 31)),
    );
    steps(
      'a year moves by a year',
      spanOf(DateTime.utc(2025, 1, 1), DateTime.utc(2025, 12, 31)),
      later: spanOf(DateTime.utc(2026, 1, 1), DateTime.utc(2026, 12, 31)),
      earlier: spanOf(DateTime.utc(2024, 1, 1), DateTime.utc(2024, 12, 31)),
    );
    steps(
      'the first month of the years has no earlier',
      spanOf(DateTime.utc(1970, 1, 1), DateTime.utc(1970, 1, 31)),
      later: spanOf(DateTime.utc(1970, 2, 1), DateTime.utc(1970, 2, 28)),
      earlier: null,
    );
    steps(
      'a month may land on the years\' first',
      spanOf(DateTime.utc(1970, 2, 1), DateTime.utc(1970, 2, 28)),
      later: spanOf(DateTime.utc(1970, 3, 1), DateTime.utc(1970, 3, 31)),
      earlier: spanOf(DateTime.utc(1970, 1, 1), DateTime.utc(1970, 1, 31)),
    );
    steps(
      'the last year of the years has no later',
      spanOf(DateTime.utc(2100, 1, 1), DateTime.utc(2100, 12, 31)),
      later: null,
      earlier: spanOf(DateTime.utc(2099, 1, 1), DateTime.utc(2099, 12, 31)),
    );
    steps(
      'days that would cross the years\' edge do not move',
      spanOf(DateTime.utc(1970, 1, 3), DateTime.utc(1970, 1, 9)),
      later: spanOf(DateTime.utc(1970, 1, 10), DateTime.utc(1970, 1, 16)),
      earlier: null,
    );
  });

  group('the arrows (CE)', () {
    final today = dayOf(2026, 12, 13);
    final first = dayOf(2026, 1, 10);
    final november = spanOf(
      DateTime.utc(2026, 11, 1),
      DateTime.utc(2026, 11, 30),
    );

    bool can(
      int direction,
      ChartSpan window, {
      ChartRange range = ChartRange.custom,
      int? firstValueDay,
      int? lastValueDay,
    }) => chartWindowCanStep(
      direction,
      range: range,
      window: window,
      today: today,
      firstValueDay: firstValueDay,
      lastValueDay: lastValueDay,
    );

    test('later goes on past today while a later value lies ahead (CJ)', () {
      final toToday = ChartSpan(firstDay: today - 6, lastDay: today);
      final later = today + 20;
      expect(can(1, toToday, lastValueDay: later), isTrue);
      expect(can(1, toToday, lastValueDay: today), isFalse);
      expect(can(1, toToday, lastValueDay: today - 3), isFalse);
      final toLater = ChartSpan(firstDay: later - 6, lastDay: later);
      expect(can(1, toLater, lastValueDay: later), isFalse);
      final pastLater = ChartSpan(firstDay: later - 2, lastDay: later + 4);
      expect(can(1, pastLater, lastValueDay: later), isFalse);
      final beforeLater = ChartSpan(firstDay: later - 7, lastDay: later - 1);
      expect(can(1, beforeLater, lastValueDay: later), isTrue);
      expect(
        can(1, toToday, range: ChartRange.m1, lastValueDay: later),
        isTrue,
        reason: 'a preset steps later toward a later value',
      );
    });

    test('later stops at a window that holds today or a later day', () {
      expect(can(1, november, firstValueDay: first), isTrue);
      final toYesterday = ChartSpan(firstDay: today - 6, lastDay: today - 1);
      expect(can(1, toYesterday, firstValueDay: first), isTrue);
      final toToday = ChartSpan(firstDay: today - 6, lastDay: today);
      expect(can(1, toToday, firstValueDay: first), isFalse);
      final pastToday = spanOf(
        DateTime.utc(2026, 12, 7),
        DateTime.utc(2026, 12, 20),
      );
      expect(can(1, pastToday, firstValueDay: first), isFalse);
      expect(can(1, november), isTrue, reason: 'later asks for no value');
    });

    test('earlier stops at the first value of every series, and with none', () {
      expect(can(-1, november, firstValueDay: first), isTrue);
      expect(can(-1, november, firstValueDay: november.firstDay - 1), isTrue);
      expect(can(-1, november, firstValueDay: november.firstDay), isFalse);
      expect(can(-1, november, firstValueDay: november.firstDay + 3), isFalse);
      expect(can(-1, november), isFalse, reason: 'no value at all');
    });

    test('neither steps under all', () {
      final window = chartWindowOf(
        ChartRange.all,
        today: today,
        firstValueDay: first,
      );
      expect(
        can(1, window, range: ChartRange.all, firstValueDay: first),
        isFalse,
      );
      expect(
        can(-1, window, range: ChartRange.all, firstValueDay: first),
        isFalse,
      );
      final past = ChartSpan(firstDay: first + 1, lastDay: today - 10);
      expect(
        can(-1, past, range: ChartRange.all, firstValueDay: first),
        isFalse,
      );
    });

    test('a preset\'s window steps earlier and never later', () {
      final window = chartWindowOf(ChartRange.m1, today: today);
      expect(
        can(-1, window, range: ChartRange.m1, firstValueDay: first),
        isTrue,
      );
      expect(
        can(1, window, range: ChartRange.m1, firstValueDay: first),
        isFalse,
      );
    });

    test('earlier stops at the years\' edge whatever the values', () {
      final edge = spanOf(DateTime.utc(1970, 1, 1), DateTime.utc(1970, 1, 31));
      expect(can(-1, edge, firstValueDay: ChartSpan.minDay - 100), isFalse);
    });
  });

  group('the shortcuts (CF)', () {
    // 2026-12-14 is a Monday, 2026-12-13 a Sunday, 2027-01-01 a Friday.
    ChartSpan shortcut(ChartShortcut which, DateTime today, int weekStart) =>
        chartShortcutSpan(
          which,
          today: chartDayOfDate(today),
          weekStart: weekStart,
        );

    test('this and last week from the middle of a week', () {
      final wednesday = DateTime.utc(2026, 12, 16);
      expect(
        shortcut(ChartShortcut.thisWeek, wednesday, DateTime.monday),
        spanOf(DateTime.utc(2026, 12, 14), DateTime.utc(2026, 12, 20)),
      );
      expect(
        shortcut(ChartShortcut.lastWeek, wednesday, DateTime.monday),
        spanOf(DateTime.utc(2026, 12, 7), DateTime.utc(2026, 12, 13)),
      );
      expect(
        shortcut(ChartShortcut.thisWeek, wednesday, DateTime.sunday),
        spanOf(DateTime.utc(2026, 12, 13), DateTime.utc(2026, 12, 19)),
      );
      expect(
        shortcut(ChartShortcut.lastWeek, wednesday, DateTime.sunday),
        spanOf(DateTime.utc(2026, 12, 6), DateTime.utc(2026, 12, 12)),
      );
    });

    test('this week from the week\'s first and last day', () {
      final monday = DateTime.utc(2026, 12, 14);
      final sunday = DateTime.utc(2026, 12, 13);
      expect(
        shortcut(ChartShortcut.thisWeek, monday, DateTime.monday),
        spanOf(monday, DateTime.utc(2026, 12, 20)),
      );
      expect(
        shortcut(ChartShortcut.thisWeek, sunday, DateTime.sunday),
        spanOf(sunday, DateTime.utc(2026, 12, 19)),
      );
      expect(
        shortcut(ChartShortcut.thisWeek, sunday, DateTime.monday),
        spanOf(DateTime.utc(2026, 12, 7), sunday),
      );
      expect(
        shortcut(ChartShortcut.thisWeek, monday, DateTime.sunday),
        spanOf(sunday, DateTime.utc(2026, 12, 19)),
      );
      expect(
        shortcut(ChartShortcut.lastWeek, monday, DateTime.monday),
        spanOf(DateTime.utc(2026, 12, 7), DateTime.utc(2026, 12, 13)),
      );
    });

    test('weeks across a year boundary', () {
      final newYear = DateTime.utc(2027, 1, 1);
      expect(
        shortcut(ChartShortcut.thisWeek, newYear, DateTime.monday),
        spanOf(DateTime.utc(2026, 12, 28), DateTime.utc(2027, 1, 3)),
      );
      expect(
        shortcut(ChartShortcut.lastWeek, newYear, DateTime.monday),
        spanOf(DateTime.utc(2026, 12, 21), DateTime.utc(2026, 12, 27)),
      );
      expect(
        shortcut(ChartShortcut.thisWeek, newYear, DateTime.sunday),
        spanOf(DateTime.utc(2026, 12, 27), DateTime.utc(2027, 1, 2)),
      );
      expect(
        shortcut(ChartShortcut.lastWeek, newYear, DateTime.sunday),
        spanOf(DateTime.utc(2026, 12, 20), DateTime.utc(2026, 12, 26)),
      );
    });

    test('months and years are whole, across a year boundary', () {
      final january = DateTime.utc(2027, 1, 15);
      for (final weekStart in [DateTime.monday, DateTime.sunday]) {
        expect(
          shortcut(ChartShortcut.thisMonth, january, weekStart),
          spanOf(DateTime.utc(2027, 1, 1), DateTime.utc(2027, 1, 31)),
        );
        expect(
          shortcut(ChartShortcut.lastMonth, january, weekStart),
          spanOf(DateTime.utc(2026, 12, 1), DateTime.utc(2026, 12, 31)),
        );
        expect(
          shortcut(ChartShortcut.thisYear, january, weekStart),
          spanOf(DateTime.utc(2027, 1, 1), DateTime.utc(2027, 12, 31)),
        );
        expect(
          shortcut(ChartShortcut.lastYear, january, weekStart),
          spanOf(DateTime.utc(2026, 1, 1), DateTime.utc(2026, 12, 31)),
        );
      }
    });

    test('last month is February whole, leap year or not', () {
      expect(
        shortcut(ChartShortcut.lastMonth, DateTime.utc(2024, 3, 31), 1),
        spanOf(DateTime.utc(2024, 2, 1), DateTime.utc(2024, 2, 29)),
      );
      expect(
        shortcut(ChartShortcut.lastMonth, DateTime.utc(2026, 3, 1), 1),
        spanOf(DateTime.utc(2026, 2, 1), DateTime.utc(2026, 2, 28)),
      );
    });

    test('all six on a Saturday week start', () {
      final wednesday = DateTime.utc(2026, 12, 16);
      final saturday = DateTime.saturday;
      final expected = {
        ChartShortcut.thisWeek: spanOf(
          DateTime.utc(2026, 12, 12),
          DateTime.utc(2026, 12, 18),
        ),
        ChartShortcut.lastWeek: spanOf(
          DateTime.utc(2026, 12, 5),
          DateTime.utc(2026, 12, 11),
        ),
        ChartShortcut.thisMonth: spanOf(
          DateTime.utc(2026, 12),
          DateTime.utc(2026, 12, 31),
        ),
        ChartShortcut.lastMonth: spanOf(
          DateTime.utc(2026, 11),
          DateTime.utc(2026, 11, 30),
        ),
        ChartShortcut.thisYear: spanOf(
          DateTime.utc(2026),
          DateTime.utc(2026, 12, 31),
        ),
        ChartShortcut.lastYear: spanOf(
          DateTime.utc(2025),
          DateTime.utc(2025, 12, 31),
        ),
      };
      for (final MapEntry(key: which, value: span) in expected.entries) {
        expect(shortcut(which, wednesday, saturday), span, reason: which.name);
      }
      // The week's own first and last day.
      expect(
        shortcut(ChartShortcut.thisWeek, DateTime.utc(2026, 12, 12), saturday),
        expected[ChartShortcut.thisWeek],
      );
      expect(
        shortcut(ChartShortcut.thisWeek, DateTime.utc(2026, 12, 18), saturday),
        expected[ChartShortcut.thisWeek],
      );
    });

    test('a shortcut stays inside the reader\'s years at their edges', () {
      final first = chartDateOfDay(ChartSpan.minDay);
      final last = chartDateOfDay(ChartSpan.maxDay);
      final atFirst = ChartSpan(
        firstDay: ChartSpan.minDay,
        lastDay: ChartSpan.minDay,
      );
      expect(shortcut(ChartShortcut.lastYear, first, 1), atFirst);
      expect(shortcut(ChartShortcut.lastMonth, first, 1), atFirst);
      expect(shortcut(ChartShortcut.lastWeek, first, 1), atFirst);
      expect(
        shortcut(ChartShortcut.thisWeek, first, DateTime.monday).firstDay,
        ChartSpan.minDay,
      );
      expect(
        shortcut(ChartShortcut.thisWeek, last, DateTime.monday).lastDay,
        ChartSpan.maxDay,
      );
      expect(
        shortcut(ChartShortcut.thisYear, last, 1),
        spanOf(DateTime.utc(last.year), last),
      );
    });

    test('a month or a year steps as a whole one', () {
      final today = DateTime.utc(2026, 12, 16);
      expect(
        shortcut(ChartShortcut.thisMonth, today, 1).stepped(-1),
        shortcut(ChartShortcut.lastMonth, today, 1),
      );
      expect(
        shortcut(ChartShortcut.thisYear, today, 1).stepped(-1),
        shortcut(ChartShortcut.lastYear, today, 1),
      );
      expect(
        shortcut(ChartShortcut.thisWeek, today, 1).stepped(-1),
        shortcut(ChartShortcut.lastWeek, today, 1),
      );
    });
  });

  group('a window\'s facts', () {
    final today = dayOf(2026, 12, 16);
    final week = spanOf(DateTime.utc(2026, 12, 14), DateTime.utc(2026, 12, 20));

    ChartRangeFacts custom(ChartSeriesData data, ChartSpan span, {num? goal}) =>
        data.factsOver(ChartRange.custom, today: today, span: span, goal: goal);

    test('with no value are the empty state', () {
      final facts = custom(ChartSeriesData.empty, week, goal: 85);
      expect(facts.count, 0);
      expect(facts.latest, isNull);
      expect(facts.goalDistance, isNull);
      final outside = custom(dataOf([dayOf(2026, 1, 1)], [80]), week);
      expect(outside.count, 0);
      expect(outside.latest, isNull);
    });

    test('with one value show it and no change', () {
      final facts = custom(
        dataOf([dayOf(2026, 12, 15)], [80.5]),
        week,
        goal: 85,
      );
      expect(facts.firstIndex, 0);
      expect(facts.count, 1);
      expect(facts.latest, 80.5);
      expect(facts.latestDay, dayOf(2026, 12, 15));
      expect(facts.change, isNull);
      expect(facts.goalDistance, 4.5);
    });

    test('on both sides of zero and wholly below it', () {
      final days = [for (var d = 14; d <= 16; d++) dayOf(2026, 12, d)];
      final mixed = custom(dataOf(days, [4, -6, -1]), week, goal: -3);
      expect(mixed.low, -6);
      expect(mixed.high, 4);
      expect(mixed.change, -5);
      expect(mixed.average, -1);
      expect(mixed.goalDistance, -2);
      final below = custom(dataOf(days, [-7, -2, -3]), week, goal: 0);
      expect(below.low, -7);
      expect(below.high, -2);
      expect(below.change, 4);
      expect(below.average, -4);
      expect(below.goalDistance, 3);
    });

    test('with many values read only the window, its latest its last', () {
      final data = dataOf(
        [
          dayOf(2025, 6, 30),
          dayOf(2025, 7, 1),
          dayOf(2025, 7, 15),
          dayOf(2025, 7, 31),
          dayOf(2025, 8, 1),
          dayOf(2026, 12, 16),
        ],
        [10, 20, 40, 30, 50, 60],
      );
      final july = spanOf(DateTime.utc(2025, 7, 1), DateTime.utc(2025, 7, 31));
      final facts = custom(data, july, goal: 25);
      expect(facts.firstIndex, 1);
      expect(facts.count, 3);
      expect(facts.latest, 30);
      expect(facts.latestDay, dayOf(2025, 7, 31));
      expect(facts.change, 10);
      expect(facts.low, 20);
      expect(facts.high, 40);
      expect(facts.average, 30);
      expect(facts.goalDistance, -5);
      expect(data.factsBetween(july.firstDay, july.lastDay, goal: 25), facts);
    });

    test('a window that ends after today holds what is up to today', () {
      final data = dataOf(
        [dayOf(2026, 12, 13), dayOf(2026, 12, 14), today],
        [90, 91, 92],
      );
      final facts = custom(data, week);
      expect(facts.firstIndex, 1);
      expect(facts.count, 2);
      expect(facts.latest, 92);
      expect(facts.latestDay, today);
    });

    test('later values change no fact of any window (CI)', () {
      final measuredDays = [
        dayOf(2025, 1, 1),
        dayOf(2026, 9, 20),
        dayOf(2026, 12, 1),
        dayOf(2026, 12, 15),
        today,
      ];
      final measuredValues = <double>[1, 2, 3, 4, 5];
      final alone = dataOf(measuredDays, measuredValues);
      final withLater = dataOf(
        [...measuredDays, today + 1, today + 4, today + 90],
        [...measuredValues, 500, -500, 9000],
        laterFrom: measuredDays.length,
      );
      for (final range in ChartRange.presets) {
        expect(
          withLater.factsOver(range, today: today, goal: 3),
          alone.factsOver(range, today: today, goal: 3),
          reason: '$range',
        );
      }
      for (final span in [
        week,
        spanOf(DateTime.utc(2026, 9, 1), DateTime.utc(2027, 6, 30)),
        spanOf(DateTime.utc(2026, 12, 16), DateTime.utc(2026, 12, 16)),
      ]) {
        expect(
          custom(withLater, span, goal: 3),
          custom(alone, span, goal: 3),
          reason: '$span',
        );
      }
    });

    test('the median is the middle value, or the mean of the two middle ones '
        '(§18 EX)', () {
      double? medianOf(List<double> values, {int? laterFrom}) => custom(
        dataOf(
          [for (var i = 0; i < values.length; i++) week.firstDay + i],
          values,
          laterFrom: laterFrom,
        ),
        week,
      ).median;
      expect(medianOf(const []), isNull);
      expect(medianOf([80.5]), 80.5);
      expect(medianOf([90, 80]), 85);
      expect(medianOf([90, -10, 80]), 80);
      expect(medianOf([100, 1, 4, 2]), 3);
      expect(medianOf([5, 5, 5, 1]), 5);
      expect(medianOf([90, 80, 5000], laterFrom: 2), 85, reason: 'CI');
      expect(medianOf([1.7e308, 1.5e308]), 1.6e308);
      expect(medianOf([-1.7e308, -1.5e308]), -1.6e308);
    });

    test('the median reads its window alone and leaves the values in their '
        'days\' order', () {
      final data = dataOf(
        [
          week.firstDay - 1,
          week.firstDay,
          week.firstDay + 1,
          week.firstDay + 2,
          week.lastDay + 1,
        ],
        [900, 3, 1, 2, -900],
      );
      expect(custom(data, week).median, 2);
      expect(data.values, [900, 3, 1, 2, -900]);
    });

    test('the median is part of the facts\' equality', () {
      expect(
        const ChartRangeFacts(firstIndex: 0, count: 2, median: 1),
        isNot(const ChartRangeFacts(firstIndex: 0, count: 2, median: 2)),
      );
    });

    test('a window wholly after today has no fact, however many measured '
        'values come before it', () {
      final data = dataOf(
        [dayOf(2026, 12, 1), dayOf(2026, 12, 15), today + 2, today + 3],
        [88, 90, 91, 92],
        laterFrom: 2,
      );
      final facts = custom(
        data,
        ChartSpan(firstDay: today + 1, lastDay: today + 10),
        goal: 80,
      );
      expect(facts.count, 0);
      expect(facts.latest, isNull);
      expect(facts.latestDay, isNull);
      expect(facts.change, isNull);
      expect(facts.low, isNull);
      expect(facts.high, isNull);
      expect(facts.average, isNull);
      expect(facts.median, isNull);
      expect(facts.goalDistance, isNull);
    });
  });

  group('a bucket\'s days (§14 CY)', () {
    int start(DateTime date, ChartBucket bucket, [int weekStart = 1]) =>
        chartBucketStart(chartDayOfDate(date), bucket, weekStart: weekStart);
    int end(DateTime date, ChartBucket bucket, [int weekStart = 1]) =>
        chartBucketEnd(chartDayOfDate(date), bucket, weekStart: weekStart);

    test('a day is its own bucket', () {
      for (final day in [dayOf(2026, 12, 16), dayOf(1969, 12, 31), 0]) {
        expect(chartBucketStart(day, ChartBucket.day, weekStart: 7), day);
        expect(chartBucketEnd(day, ChartBucket.day, weekStart: 7), day);
      }
    });

    test('a week starts on Monday, Sunday or Saturday as asked', () {
      final wednesday = DateTime.utc(2026, 12, 16);
      for (final (weekStart, first) in [
        (DateTime.monday, dayOf(2026, 12, 14)),
        (DateTime.sunday, dayOf(2026, 12, 13)),
        (DateTime.saturday, dayOf(2026, 12, 12)),
      ]) {
        expect(start(wednesday, ChartBucket.week, weekStart), first);
        expect(end(wednesday, ChartBucket.week, weekStart), first + 6);
        // Every day of the week names the same one.
        for (var day = first; day <= first + 6; day++) {
          final date = chartDateOfDay(day);
          expect(start(date, ChartBucket.week, weekStart), first);
          expect(end(date, ChartBucket.week, weekStart), first + 6);
        }
        expect(chartDateOfDay(first).weekday, weekStart);
      }
    });

    test('a week across a month and across a year', () {
      expect(
        start(DateTime.utc(2026, 12, 2), ChartBucket.week),
        dayOf(2026, 11, 30),
      );
      expect(
        end(DateTime.utc(2026, 11, 30), ChartBucket.week),
        dayOf(2026, 12, 6),
      );
      expect(
        start(DateTime.utc(2027, 1, 1), ChartBucket.week),
        dayOf(2026, 12, 28),
      );
      expect(
        end(DateTime.utc(2026, 12, 29), ChartBucket.week),
        dayOf(2027, 1, 3),
      );
      // The calendar's own week, even across the reader's first day: the
      // plot numbers its slots from it (the fold and the window clamp).
      expect(
        start(DateTime.utc(1970, 1, 2), ChartBucket.week),
        dayOf(1969, 12, 29),
      );
      expect(
        end(DateTime.utc(1970, 1, 2), ChartBucket.week),
        dayOf(1970, 1, 4),
      );
    });

    test('a month of 28, 29, 30 and 31 days', () {
      for (final (first, last) in [
        (DateTime.utc(2026, 2, 1), DateTime.utc(2026, 2, 28)),
        (DateTime.utc(2024, 2, 1), DateTime.utc(2024, 2, 29)),
        (DateTime.utc(2026, 4, 1), DateTime.utc(2026, 4, 30)),
        (DateTime.utc(2026, 1, 1), DateTime.utc(2026, 1, 31)),
        (DateTime.utc(2026, 12, 1), DateTime.utc(2026, 12, 31)),
      ]) {
        for (final date in [
          first,
          DateTime.utc(first.year, first.month, 15),
          last,
        ]) {
          expect(
            start(date, ChartBucket.month),
            chartDayOfDate(first),
            reason: '$date',
          );
          expect(
            end(date, ChartBucket.month),
            chartDayOfDate(last),
            reason: '$date',
          );
        }
      }
    });
  });

  group('a window widened to whole buckets (§14 CZ)', () {
    // Wednesday.
    final today = dayOf(2026, 12, 16);

    test('each preset and All widen to the weeks and months they touch', () {
      for (final range in ChartRange.presets) {
        final daily = chartWindowOf(
          range,
          today: today,
          firstValueDay: dayOf(2020, 1, 15),
          lastValueDay: today + 40,
        );
        for (final bucket in [ChartBucket.week, ChartBucket.month]) {
          for (final weekStart in [DateTime.monday, DateTime.sunday]) {
            final widened = chartWindowOf(
              range,
              today: today,
              firstValueDay: dayOf(2020, 1, 15),
              lastValueDay: today + 40,
              bucket: bucket,
              weekStart: weekStart,
            );
            final reason = '$range $bucket $weekStart';
            expect(
              widened.firstDay,
              chartBucketStart(daily.firstDay, bucket, weekStart: weekStart),
              reason: reason,
            );
            expect(
              widened.lastDay,
              chartBucketEnd(daily.lastDay, bucket, weekStart: weekStart),
              reason: reason,
            );
          }
        }
      }
      expect(
        chartWindowOf(ChartRange.m1, today: today, bucket: ChartBucket.week),
        ChartSpan(firstDay: dayOf(2026, 11, 16), lastDay: dayOf(2026, 12, 20)),
      );
      expect(
        chartWindowOf(ChartRange.m1, today: today, bucket: ChartBucket.month),
        ChartSpan(firstDay: dayOf(2026, 11, 1), lastDay: dayOf(2026, 12, 31)),
      );
      expect(
        chartWindowOf(
          ChartRange.all,
          today: today,
          firstValueDay: dayOf(2020, 1, 15),
          lastValueDay: today + 40,
          bucket: ChartBucket.month,
        ),
        ChartSpan(firstDay: dayOf(2020, 1, 1), lastDay: dayOf(2027, 1, 31)),
      );
    });

    test('a custom span widens too', () {
      final span = spanOf(
        DateTime.utc(2026, 12, 7),
        DateTime.utc(2026, 12, 20),
      );
      expect(
        chartWindowOf(
          ChartRange.custom,
          today: today,
          span: span,
          bucket: ChartBucket.week,
          weekStart: DateTime.sunday,
        ),
        spanOf(DateTime.utc(2026, 12, 6), DateTime.utc(2026, 12, 26)),
      );
      expect(
        chartWindowOf(
          ChartRange.custom,
          today: today,
          span: span,
          bucket: ChartBucket.month,
        ),
        spanOf(DateTime.utc(2026, 12, 1), DateTime.utc(2026, 12, 31)),
      );
    });

    test('a day is the identity, whatever the week start', () {
      for (final range in ChartRange.presets) {
        expect(
          chartWindowOf(
            range,
            today: today,
            firstValueDay: dayOf(2020, 1, 15),
            bucket: ChartBucket.day,
            weekStart: DateTime.saturday,
          ),
          chartWindowOf(range, today: today, firstValueDay: dayOf(2020, 1, 15)),
          reason: '$range',
        );
      }
    });

    test('stays inside the reader\'s years', () {
      final edge = ChartSpan(
        firstDay: ChartSpan.minDay + 2,
        lastDay: ChartSpan.maxDay - 1,
      );
      final widened = chartWindowOf(
        ChartRange.custom,
        today: today,
        span: edge,
        bucket: ChartBucket.week,
      );
      expect(widened.firstDay, greaterThanOrEqualTo(ChartSpan.minDay));
      expect(widened.lastDay, lessThanOrEqualTo(ChartSpan.maxDay));
    });

    test('a widened window steps by whole months, or by its days', () {
      final months = chartWindowOf(
        ChartRange.m1,
        today: today,
        bucket: ChartBucket.month,
      );
      expect(
        months.stepped(-1),
        spanOf(DateTime.utc(2026, 9, 1), DateTime.utc(2026, 10, 31)),
      );
      final weeks = chartWindowOf(
        ChartRange.m1,
        today: today,
        bucket: ChartBucket.week,
      );
      final back = weeks.stepped(-1)!;
      expect(back.length, weeks.length);
      expect(back.lastDay, weeks.firstDay - 1);
      expect(
        chartBucketStart(back.firstDay, ChartBucket.week, weekStart: 1),
        back.firstDay,
      );
    });

    test('four weeks that are also a whole February step as weeks under a '
        'week bucket, and as a month otherwise', () {
      // Sunday, Feb 1, to Saturday, Feb 28, 2026: four Sunday weeks.
      final february = spanOf(
        DateTime.utc(2026, 2, 1),
        DateTime.utc(2026, 2, 28),
      );
      final next = february.stepped(1, bucket: ChartBucket.week)!;
      expect(next, spanOf(DateTime.utc(2026, 3, 1), DateTime.utc(2026, 3, 28)));
      expect(next.stepped(-1, bucket: ChartBucket.week), february);
      expect(
        chartWindowOf(
          ChartRange.custom,
          today: today,
          span: next,
          bucket: ChartBucket.week,
          weekStart: DateTime.sunday,
        ),
        next,
        reason: 'still whole weeks, so no wider',
      );
      for (final bucket in [ChartBucket.day, ChartBucket.month]) {
        expect(
          february.stepped(1, bucket: bucket),
          spanOf(DateTime.utc(2026, 3, 1), DateTime.utc(2026, 3, 31)),
          reason: '$bucket',
        );
        expect(february.stepped(1, bucket: bucket), february.stepped(1));
      }
      expect(
        chartWindowCanStep(
          -1,
          range: ChartRange.custom,
          window: spanOf(DateTime.utc(1970, 1, 5), DateTime.utc(1970, 1, 11)),
          today: today,
          firstValueDay: ChartSpan.minDay,
          bucket: ChartBucket.week,
        ),
        isFalse,
        reason: 'a week back would leave the reader\'s years',
      );
    });
  });
}
