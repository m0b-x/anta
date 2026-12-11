import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/utils/calendar_check_periods.dart';

/// Custom timeframes laid on the calendar (`docs/calendar-checks-roadmap.md`
/// §11.3.2–§11.3.4): a calendar check's layout is the shipped one, blocks of
/// N whole units run both ways from their anchor, a one-time check is one
/// period, and the Checks page's forms and slots follow a shape's length.
void main() {
  DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);
  DateTime plus(DateTime day, int days) =>
      DateTime.utc(day.year, day.month, day.day + days);
  List<DateTime> daysFrom(DateTime first, DateTime last) => [
    for (var day = first; !day.isAfter(last); day = plus(day, 1)) day,
  ];

  CalendarCheck check({
    TargetPeriod period = TargetPeriod.week,
    int every = 1,
    bool once = false,
    CheckStart start = CheckStart.date,
    DateTime? startDay,
    DateTime? endDay,
    DateTime? createdAt,
  }) => CalendarCheck(
    id: 'c',
    period: period,
    every: every,
    once: once,
    rules: const [CheckRule()],
    start: start,
    startDay: startDay,
    endDay: endDay,
    createdAt: createdAt ?? DateTime(2026, 1, 10, 12),
  );

  final today = d(2026, 12, 11);

  group('the calendar layout', () {
    test('of a calendar check answers what the constructor answers', () {
      for (final period in TargetPeriod.values) {
        for (final weekStart in [DateTime.monday, DateTime.sunday]) {
          final shipped = CalendarCheckPeriods(period, weekStart: weekStart);
          final of = CalendarCheckPeriods.of(
            check(period: period, startDay: d(2026, 5, 13)),
            weekStart: weekStart,
          );
          expect(identical(of.shape, period), isTrue);
          for (final day in daysFrom(d(2026, 1, 1), d(2026, 12, 31))) {
            final s = shipped.startOf(day);
            expect(of.startOf(day), s, reason: '${period.name} $day');
            expect(of.covers(day), isTrue);
            expect(of.endOf(s), shipped.endOf(s));
            expect(of.next(s), shipped.next(s));
            expect(of.previous(s), shipped.previous(s));
            expect(of.middleOf(s), shipped.middleOf(s));
          }
        }
      }
    });
  });

  group('blocks', () {
    final anchor = d(2026, 5, 13);

    for (final (unit, counts) in [
      (TargetPeriod.day, [2, 3, 10]),
      (TargetPeriod.week, [2, 3]),
      (TargetPeriod.month, [2, 3, 12]),
      (TargetPeriod.year, [2, 3]),
    ]) {
      for (final every in counts) {
        test('every $every ${unit.name}s partition the days', () {
          final periods = CalendarCheckPeriods.of(
            check(period: unit, every: every, startDay: anchor),
            weekStart: DateTime.monday,
          );
          final shape = CheckShape(unit: unit, every: every);
          final units = CalendarCheckPeriods(unit, weekStart: DateTime.monday);
          expect(periods.shape, shape);
          expect(periods.startOf(anchor), units.startOf(anchor));
          DateTime? before;
          for (final day in daysFrom(d(2025, 1, 1), d(2027, 12, 31))) {
            final s = periods.startOf(day);
            expect(periods.holds(s, day), isTrue, reason: '$day');
            expect(units.startOf(s), s, reason: 'a unit\'s first day');
            expect(periods.startOf(s), s);
            expect(periods.startOf(periods.endOf(s)), s);
            expect(periods.next(periods.previous(s)), s);
            expect(periods.previous(periods.next(s)), s);
            expect(periods.next(s), plus(periods.endOf(s), 1));
            final length = periods.lengthOf(s);
            expect(length, inInclusiveRange(shape.leastDays, shape.mostDays));
            if (before != null) {
              final last = periods.startOf(before);
              expect(
                s == last || (s == day && periods.endOf(last) == before),
                isTrue,
                reason: 'every day in exactly one block: $day',
              );
            }
            before = day;
          }
        });
      }
    }

    test('days from the anchor, and before it', () {
      final periods = CalendarCheckPeriods.of(
        check(period: TargetPeriod.day, every: 10, startDay: anchor),
        weekStart: DateTime.monday,
      );
      expect(periods.startOf(d(2026, 5, 22)), anchor);
      expect(periods.startOf(d(2026, 5, 23)), d(2026, 5, 23));
      expect(periods.startOf(d(2026, 5, 12)), d(2026, 5, 3));
      expect(periods.startOf(d(2026, 5, 2)), d(2026, 4, 23));
    });

    test('weeks on Monday, Sunday and Saturday', () {
      for (final (weekStart, first) in [
        (DateTime.monday, d(2026, 5, 11)),
        (DateTime.sunday, d(2026, 5, 10)),
        (DateTime.saturday, d(2026, 5, 9)),
      ]) {
        final periods = CalendarCheckPeriods.of(
          check(every: 2, startDay: anchor),
          weekStart: weekStart,
        );
        expect(periods.startOf(anchor), first);
        expect(periods.endOf(first), plus(first, 13));
        expect(periods.startOf(plus(first, 14)), plus(first, 14));
        expect(periods.startOf(plus(first, -1)), plus(first, -14));
        expect(plus(first, -14).weekday, weekStart);
      }
    });

    test('months across a year edge, and February', () {
      final periods = CalendarCheckPeriods.of(
        check(period: TargetPeriod.month, every: 3, startDay: anchor),
        weekStart: DateTime.monday,
      );
      expect(periods.startOf(anchor), d(2026, 5, 1));
      expect(periods.endOf(d(2026, 5, 1)), d(2026, 7, 31));
      expect(periods.startOf(d(2026, 11, 15)), d(2026, 11, 1));
      expect(periods.endOf(d(2026, 11, 1)), d(2027, 1, 31));
      expect(periods.startOf(d(2026, 4, 30)), d(2026, 2, 1));
      for (final (year, days) in [(2024, 60), (2025, 59)]) {
        final twoMonths = CalendarCheckPeriods.of(
          check(period: TargetPeriod.month, every: 2, startDay: d(year, 2, 10)),
          weekStart: DateTime.monday,
        );
        expect(twoMonths.lengthOf(d(year, 2, 1)), days, reason: '$year');
      }
    });

    test('years', () {
      final periods = CalendarCheckPeriods.of(
        check(period: TargetPeriod.year, every: 2, startDay: anchor),
        weekStart: DateTime.monday,
      );
      expect(periods.startOf(anchor), d(2026, 1, 1));
      expect(periods.endOf(d(2026, 1, 1)), d(2027, 12, 31));
      expect(periods.startOf(d(2025, 6, 1)), d(2024, 1, 1));
      expect(periods.lengthOf(d(2024, 1, 1)), 731);
    });

    test('ten days across a DST change and a year edge', () {
      for (final (start, end) in [
        (d(2026, 3, 25), d(2026, 4, 3)),
        (d(2026, 10, 20), d(2026, 10, 29)),
        (d(2026, 12, 27), d(2027, 1, 5)),
      ]) {
        final periods = CalendarCheckPeriods.of(
          check(period: TargetPeriod.day, every: 10, startDay: start),
          weekStart: DateTime.monday,
        );
        expect(periods.endOf(start), end);
        expect(periods.lengthOf(start), 10);
        expect(periods.next(start), plus(end, 1));
        expect(periods.next(start).isUtc, isTrue);
      }
    });

    test('without a start day they count from the local day the check was '
        'made (FH)', () {
      final periods = CalendarCheckPeriods.of(
        check(
          period: TargetPeriod.day,
          every: 10,
          start: CheckStart.firstEvent,
          createdAt: DateTime(2026, 5, 13, 23, 30),
        ),
        weekStart: DateTime.monday,
      );
      expect(periods.startOf(d(2026, 5, 13)), d(2026, 5, 13));
      expect(periods.startOf(d(2026, 5, 23)), d(2026, 5, 23));
    });
  });

  group('one time', () {
    final first = d(2026, 3, 1);
    final last = d(2026, 5, 29);
    final once = check(
      period: TargetPeriod.month,
      once: true,
      startDay: first,
      endDay: last,
    );
    final periods = CalendarCheckPeriods.of(once, weekStart: DateTime.monday);

    test('its one period', () {
      expect(periods.shape, once.shape);
      expect(periods.covers(d(2026, 2, 28)), isFalse);
      expect(periods.covers(first), isTrue);
      expect(periods.covers(last), isTrue);
      expect(periods.covers(d(2026, 5, 30)), isFalse);
      expect(periods.startOf(d(2026, 4, 1)), first);
      expect(periods.startOf(d(2027, 1, 1)), first, reason: 'covers asks');
      expect(periods.endOf(first), last);
      expect(periods.spanOf(first), (start: first, end: last));
      expect(periods.lengthOf(first), 90);
      expect(periods.lengthOf(first), once.shape.onceDays);
      expect(periods.middleOf(first), d(2026, 4, 14));
      expect(periods.holds(first, last), isTrue);
      expect(periods.holds(first, d(2026, 5, 30)), isFalse);
    });

    test('periodsBetween answers it for a range that meets it', () {
      expect(periods.periodsBetween(d(2026, 2, 1), d(2026, 2, 28)), isEmpty);
      expect(periods.periodsBetween(d(2026, 2, 1), first), [first]);
      expect(periods.periodsBetween(last, d(2026, 6, 30)), [first]);
      expect(periods.periodsBetween(d(2026, 3, 10), d(2026, 3, 20)), [first]);
      expect(periods.periodsBetween(d(2026, 1, 1), d(2026, 12, 31)), [first]);
      expect(periods.periodsBetween(d(2026, 5, 30), d(2026, 6, 30)), isEmpty);
      expect(periods.periodsBetween(d(2026, 4, 2), d(2026, 4, 1)), isEmpty);
    });

    test('a step leaves it, and a walk always ends', () {
      expect(periods.next(first), d(2026, 5, 30));
      expect(periods.next(d(2026, 5, 30)), d(2026, 5, 31));
      expect(periods.previous(first), d(2026, 2, 28));
      expect(periods.previous(d(2026, 2, 28)), d(2026, 2, 27));
      var steps = 0;
      for (
        var s = periods.startOf(d(2026, 1, 1));
        !s.isAfter(d(2026, 12, 31));
        s = periods.next(s)
      ) {
        steps++;
      }
      expect(steps, lessThan(400));
      steps = 0;
      for (
        var s = periods.startOf(d(2026, 12, 31));
        !s.isBefore(d(2026, 1, 1));
        s = periods.previous(s)
      ) {
        steps++;
      }
      expect(steps, lessThan(400));
    });

    test('it reads no left-out day, inside the timeframe or out (FI)', () {
      expect(periods.isExcused(first, {d(2026, 4, 1)}), isFalse);
      expect(periods.isExcused(first, {d(2026, 6, 1)}), isFalse);
      expect(periods.excusedStartsOf({d(2026, 6, 1)}), isEmpty);
      expect(periods.excusedStartsOf({d(2026, 4, 1), d(2026, 6, 1)}), isEmpty);
    });

    test('first, last and until: the timeframe, never cut by the floor', () {
      final later = d(2033, 6, 1);
      expect(CalendarCheckPeriods.historyFloor(later).isAfter(first), isTrue);
      expect(
        periods.firstPeriodOf(once, events: const [], today: later),
        first,
      );
      expect(periods.lastPeriodOf(once), first);
      expect(periods.untilOf(once, first: first), last);
    });
  });

  group('the last period and until', () {
    test('a calendar check: the period holding its last day, whole', () {
      final monthly = check(
        period: TargetPeriod.month,
        startDay: d(2026, 2, 10),
        endDay: d(2027, 3, 14),
      );
      final periods = CalendarCheckPeriods.of(
        monthly,
        weekStart: DateTime.monday,
      );
      final first = periods.firstPeriodOf(
        monthly,
        events: const [],
        today: today,
      );
      expect(first, d(2026, 2, 1));
      expect(periods.lastPeriodOf(monthly), d(2027, 3, 1));
      expect(periods.untilOf(monthly, first: first), d(2027, 3, 31));

      final weekly = check(startDay: d(2026, 2, 10), endDay: d(2026, 12, 16));
      final weeks = CalendarCheckPeriods.of(weekly, weekStart: DateTime.monday);
      expect(weeks.lastPeriodOf(weekly), d(2026, 12, 14));
      expect(weeks.untilOf(weekly, first: d(2026, 2, 9)), d(2026, 12, 20));
    });

    test('blocks: the block holding it, whole', () {
      final blocks = check(
        period: TargetPeriod.month,
        every: 3,
        startDay: d(2026, 5, 13),
        endDay: d(2026, 8, 2),
      );
      final periods = CalendarCheckPeriods.of(
        blocks,
        weekStart: DateTime.monday,
      );
      expect(periods.lastPeriodOf(blocks), d(2026, 8, 1));
      expect(periods.untilOf(blocks, first: d(2026, 5, 1)), d(2026, 10, 31));
    });

    test('none without an end', () {
      final open = check(startDay: d(2026, 2, 10));
      final periods = CalendarCheckPeriods.of(open, weekStart: DateTime.monday);
      expect(periods.lastPeriodOf(open), isNull);
      expect(periods.untilOf(open, first: d(2026, 2, 9)), isNull);
    });

    test('a last day before the first period is until itself (FH)', () {
      final reversed = check(
        period: TargetPeriod.month,
        startDay: d(2026, 6, 10),
        endDay: d(2026, 3, 14),
      );
      final periods = CalendarCheckPeriods.of(
        reversed,
        weekStart: DateTime.monday,
      );
      final first = periods.firstPeriodOf(
        reversed,
        events: const [],
        today: today,
      );
      expect(first, d(2026, 6, 1));
      expect(periods.lastPeriodOf(reversed), d(2026, 3, 1));
      expect(periods.untilOf(reversed, first: first), d(2026, 3, 14));
    });
  });

  group('isShorter', () {
    test("the four units are ordered as the dropped rank ordered them", () {
      const rank = {
        TargetPeriod.day: 0,
        TargetPeriod.week: 1,
        TargetPeriod.month: 2,
        TargetPeriod.year: 3,
      };
      for (final a in TargetPeriod.values) {
        for (final b in TargetPeriod.values) {
          expect(
            CalendarCheckPeriods.isShorter(a, b),
            rank[a]! < rank[b]!,
            reason: '${a.name} ${b.name}',
          );
        }
      }
    });

    test('shapes against units', () {
      const twoWeeks = CheckShape(unit: TargetPeriod.week, every: 2);
      const fourWeeks = CheckShape(unit: TargetPeriod.week, every: 4);
      const twoMonths = CheckShape(unit: TargetPeriod.month, every: 2);
      const twelveMonths = CheckShape(unit: TargetPeriod.month, every: 12);
      expect(
        CalendarCheckPeriods.isShorter(twoWeeks, TargetPeriod.week),
        false,
      );
      expect(
        CalendarCheckPeriods.isShorter(twoWeeks, TargetPeriod.month),
        true,
      );
      expect(
        CalendarCheckPeriods.isShorter(fourWeeks, TargetPeriod.month),
        false,
      );
      expect(
        CalendarCheckPeriods.isShorter(twoMonths, TargetPeriod.year),
        true,
      );
      expect(
        CalendarCheckPeriods.isShorter(twelveMonths, TargetPeriod.year),
        false,
      );
    });
  });

  group('forms and slots', () {
    const one = CheckRowForm.onePeriod;
    const marks = CheckRowForm.marks;
    const shares = CheckRowForm.monthShares;

    void expectTable(PeriodShape shape, List<(CheckRowForm, int?)> byScale) {
      for (final (i, scale) in CheckScale.values.indexed) {
        final (form, slots) = byScale[i];
        expect(
          CheckTimeframe.formOf(shape, scale),
          form,
          reason: '$shape ${scale.name}',
        );
        expect(
          CheckTimeframe.slotsOf(shape, scale),
          slots,
          reason: '$shape ${scale.name}',
        );
      }
    }

    test('the shipped table for the four units', () {
      expectTable(TargetPeriod.day, [(marks, 7), (marks, 31), (shares, null)]);
      expectTable(TargetPeriod.week, [(one, null), (marks, 5), (shares, 53)]);
      expectTable(TargetPeriod.month, [(one, null), (one, null), (marks, 12)]);
      expectTable(TargetPeriod.year, [(one, null), (one, null), (one, null)]);
    });

    test('custom lengths', () {
      CheckShape every(TargetPeriod unit, int n) =>
          CheckShape(unit: unit, every: n);
      // The most periods a timeframe lists, exactly: the sweep in
      // calendar_check_slots_sweep_test.dart holds every shape to it.
      expectTable(every(TargetPeriod.day, 2), [
        (marks, 4),
        (marks, 16),
        (shares, null),
      ]);
      expectTable(every(TargetPeriod.day, 3), [
        (marks, 3),
        (marks, 11),
        (shares, null),
      ]);
      // A week or longer keeps a year of slots under its month shares, as
      // the weekly check does: a check's own page draws that year as a
      // strip of its periods.
      expectTable(every(TargetPeriod.day, 10), [
        (one, null),
        (marks, 4),
        (shares, 38),
      ]);
      expectTable(every(TargetPeriod.week, 2), [
        (one, null),
        (marks, 3),
        (shares, 27),
      ]);
      expectTable(every(TargetPeriod.week, 3), [
        (one, null),
        (marks, 2),
        (shares, 18),
      ]);
      expectTable(every(TargetPeriod.week, 4), [
        (one, null),
        (one, null),
        (marks, 14),
      ]);
      expectTable(every(TargetPeriod.month, 2), [
        (one, null),
        (one, null),
        (marks, 7),
      ]);
      expectTable(every(TargetPeriod.month, 3), [
        (one, null),
        (one, null),
        (marks, 5),
      ]);
      expectTable(every(TargetPeriod.month, 6), [
        (one, null),
        (one, null),
        (marks, 3),
      ]);
      for (final shape in [
        every(TargetPeriod.month, 12),
        every(TargetPeriod.year, 2),
      ]) {
        expectTable(shape, [(one, null), (one, null), (one, null)]);
      }
    });

    test('a one-time shape is one period on every scale', () {
      for (final days in [5, 90, 400]) {
        expectTable(CheckShape(unit: TargetPeriod.day, onceDays: days), [
          (one, null),
          (one, null),
          (one, null),
        ]);
      }
    });
  });

  group('periodsIn and slotsFor', () {
    CheckTimeframe frame(CheckScale scale, DateTime day) =>
        CheckTimeframe.holding(scale, day, weekStart: DateTime.monday);

    test('three days on a week: by middle day, the running one where the '
        'week holds today', () {
      final periods = CalendarCheckPeriods.of(
        check(period: TargetPeriod.day, every: 3, startDay: d(2026, 5, 13)),
        weekStart: DateTime.monday,
      );
      final week = frame(CheckScale.week, d(2026, 5, 13));
      final closed = [d(2026, 5, 10), d(2026, 5, 13), d(2026, 5, 16)];
      final later = d(2026, 6, 30);
      expect(week.periodsIn(periods, today: later), closed);
      expect(week.slotsFor(periods, closed, today: later), [0, 1, 2]);

      final running = d(2026, 5, 18);
      expect(week.periodsIn(periods, today: running), closed.take(2));
      final next = frame(CheckScale.week, running);
      final listed = [d(2026, 5, 16), d(2026, 5, 19), d(2026, 5, 22)];
      expect(next.periodsIn(periods, today: running), listed);
      expect(next.slotsFor(periods, listed, today: running), [0, 1, 2]);
      expect(
        CheckTimeframe.slotsOf(periods.shape, CheckScale.week),
        greaterThanOrEqualTo(listed.length),
      );
    });

    test('three days on a month', () {
      final periods = CalendarCheckPeriods.of(
        check(period: TargetPeriod.day, every: 3, startDay: d(2026, 5, 13)),
        weekStart: DateTime.monday,
      );
      final may = frame(CheckScale.month, d(2026, 5, 13));
      final listed = may.periodsIn(periods, today: d(2026, 7, 1));
      expect(listed, [for (var i = 0; i < 10; i++) d(2026, 5, 1 + 3 * i)]);
      expect(may.slotsFor(periods, listed, today: d(2026, 7, 1)), [
        for (var i = 0; i < 10; i++) i,
      ]);
    });

    test('two weeks on a week, a month and a year', () {
      final periods = CalendarCheckPeriods.of(
        check(every: 2, startDay: d(2026, 5, 13)),
        weekStart: DateTime.monday,
      );
      final later = d(2026, 7, 1);
      final week = frame(CheckScale.week, d(2026, 5, 20));
      expect(week.periodsIn(periods, today: later), [d(2026, 5, 11)]);
      expect(week.slotsFor(periods, [d(2026, 5, 11)], today: later), [0]);
      expect(week.periodsIn(periods, today: d(2026, 5, 19)), [
        d(2026, 5, 11),
      ], reason: 'the one holding today while the week holds it');

      final may = frame(CheckScale.month, d(2026, 5, 20));
      final listed = [d(2026, 4, 27), d(2026, 5, 11), d(2026, 5, 25)];
      expect(may.periodsIn(periods, today: later), listed);
      expect(may.slotsFor(periods, listed, today: later), [0, 1, 2]);

      final year = frame(CheckScale.year, d(2026, 5, 20));
      final weeks = year.periodsIn(periods, today: d(2027, 2, 1));
      expect(weeks, [for (var i = 0; i < 26; i++) d(2026, 1, 5 + 14 * i)]);
      expect(year.slotsFor(periods, weeks, today: d(2027, 2, 1)), [
        for (var i = 0; i < 26; i++) i,
      ]);
    });

    test('a one-time check on timeframes before, inside, at both edges and '
        'after it', () {
      final periods = CalendarCheckPeriods.of(
        check(
          period: TargetPeriod.month,
          once: true,
          startDay: d(2026, 3, 10),
          endDay: d(2026, 4, 20),
        ),
        weekStart: DateTime.monday,
      );
      final first = d(2026, 3, 10);
      for (final (scale, day, listed) in [
        (CheckScale.month, d(2026, 2, 15), <DateTime>[]),
        (CheckScale.month, d(2026, 3, 15), [first]),
        (CheckScale.month, d(2026, 4, 15), [first]),
        (CheckScale.month, d(2026, 5, 15), <DateTime>[]),
        (CheckScale.week, d(2026, 3, 9), [first]),
        (CheckScale.week, d(2026, 3, 8), <DateTime>[]),
        (CheckScale.week, d(2026, 4, 20), [first]),
        (CheckScale.week, d(2026, 4, 27), <DateTime>[]),
        (CheckScale.year, d(2026, 6, 1), [first]),
        (CheckScale.year, d(2027, 6, 1), <DateTime>[]),
      ]) {
        final timeframe = frame(scale, day);
        expect(
          timeframe.periodsIn(periods, today: today),
          listed,
          reason: '${scale.name} $day',
        );
        expect(timeframe.slotsFor(periods, listed, today: today), [
          for (final _ in listed) 0,
        ]);
      }
    });
  });
}
