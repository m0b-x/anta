import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/utils/calendar_check_periods.dart';

/// The periods are where a check's history lives: a week in the wrong month
/// or a DST hour in a day moves every verdict, so the edges are pinned.
void main() {
  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  CalendarCheckPeriods periods(
    TargetPeriod period, [
    int weekStart = DateTime.monday,
  ]) => CalendarCheckPeriods(period, weekStart: weekStart);

  group('a period', () {
    test('a week starts on each of the three week starts', () {
      // 6 December 2026 is a Sunday.
      final sunday = day(2026, 12, 6);
      expect(
        periods(TargetPeriod.week, DateTime.monday).startOf(sunday),
        day(2026, 11, 30),
      );
      expect(
        periods(TargetPeriod.week, DateTime.saturday).startOf(sunday),
        day(2026, 12, 5),
      );
      expect(
        periods(TargetPeriod.week, DateTime.sunday).startOf(sunday),
        day(2026, 12, 6),
      );
    });

    test('each scale has its start, end, length and neighbours', () {
      final d = day(2028, 2, 17);
      expect(periods(TargetPeriod.day).startOf(d), d);
      expect(periods(TargetPeriod.day).endOf(d), d);
      expect(periods(TargetPeriod.day).lengthOf(d), 1);
      final month = periods(TargetPeriod.month);
      expect(month.startOf(d), day(2028, 2, 1));
      expect(month.endOf(day(2028, 2, 1)), day(2028, 2, 29));
      expect(month.lengthOf(day(2028, 2, 1)), 29);
      expect(month.next(day(2028, 12, 1)), day(2029, 1, 1));
      expect(month.previous(day(2028, 1, 1)), day(2027, 12, 1));
      final year = periods(TargetPeriod.year);
      expect(year.startOf(d), day(2028, 1, 1));
      expect(year.endOf(day(2028, 1, 1)), day(2028, 12, 31));
      expect(year.lengthOf(day(2028, 1, 1)), 366);
      expect(year.middleOf(day(2028, 1, 1)), day(2028, 7, 1));
      final week = periods(TargetPeriod.week);
      expect(week.next(day(2026, 12, 28)), day(2027, 1, 4));
      expect(week.previous(day(2027, 1, 4)), day(2026, 12, 28));
      expect(week.middleOf(day(2026, 12, 28)), day(2026, 12, 31));
    });

    test('periods over UTC days do not drift across the DST change days', () {
      // The EU's spring and autumn changes and the US's: the periods are
      // built over UTC calendar days, which never hold 23 or 25 hours, so a
      // week stays seven days and a day 24 hours whatever the zone's clock
      // did — what this run's own zone does is not read here.
      for (final d in [
        day(2026, 3, 29),
        day(2026, 10, 25),
        day(2026, 3, 8),
        day(2026, 11, 1),
      ]) {
        final week = periods(TargetPeriod.week);
        final start = week.startOf(d);
        expect(week.lengthOf(start), 7);
        expect(week.holds(start, d), isTrue);
        expect(week.next(start).difference(start).inDays, 7);
        expect(periods(TargetPeriod.day).next(d).difference(d).inHours, 24);
      }
    });

    test('a late-evening local moment belongs to its local calendar day', () {
      // `createdAt` is read through the local day, so a check made at 23:30
      // on a DST change day starts that day — in any zone the suite runs in.
      for (final at in [
        DateTime(2026, 3, 29, 23, 30),
        DateTime(2026, 10, 25, 23, 59),
        DateTime(2026, 3, 8, 23, 45),
        DateTime(2026, 11, 1, 23, 15),
      ]) {
        final made = CalendarCheck(
          id: 'c',
          period: TargetPeriod.day,
          rules: const [CheckRule()],
          start: CheckStart.created,
          createdAt: at,
        );
        expect(
          periods(
            TargetPeriod.day,
          ).firstPeriodOf(made, events: const [], today: day(2026, 12, 6)),
          day(at.year, at.month, at.day),
          reason: '$at',
        );
      }
    });

    test('periods between two days are every period holding them', () {
      final week = periods(TargetPeriod.week);
      expect(week.periodsBetween(day(2026, 12, 2), day(2026, 12, 15)), [
        day(2026, 11, 30),
        day(2026, 12, 7),
        day(2026, 12, 14),
      ]);
      expect(week.periodsBetween(day(2026, 12, 15), day(2026, 12, 2)), isEmpty);
    });

    test('a left-out day keeps its period out under a changed week start', () {
      final excused = {day(2026, 11, 30)}; // stored under a Monday start
      final monday = periods(TargetPeriod.week);
      final sunday = periods(TargetPeriod.week, DateTime.sunday);
      expect(monday.isExcused(day(2026, 11, 30), excused), isTrue);
      expect(sunday.isExcused(day(2026, 11, 29), excused), isTrue);
      expect(sunday.isExcused(day(2026, 11, 22), excused), isFalse);
      expect(sunday.isExcused(day(2026, 12, 6), excused), isFalse);
    });

    test('the left-out starts, resolved once, agree with each period', () {
      final excused = {day(2026, 11, 30), day(2026, 12, 2), day(2027, 1, 1)};
      for (final weekStart in [
        DateTime.monday,
        DateTime.saturday,
        DateTime.sunday,
      ]) {
        final week = periods(TargetPeriod.week, weekStart);
        final starts = week.excusedStartsOf(excused);
        for (final start in week.periodsBetween(
          day(2026, 11, 1),
          day(2027, 1, 31),
        )) {
          expect(
            starts.contains(start),
            week.isExcused(start, excused),
            reason: '$weekStart $start',
          );
        }
      }
      expect(periods(TargetPeriod.month).excusedStartsOf(excused), {
        day(2026, 11, 1),
        day(2026, 12, 1),
        day(2027, 1, 1),
      });
    });

    test('shorter by length, whatever the enum order', () {
      const byLength = [
        TargetPeriod.day,
        TargetPeriod.week,
        TargetPeriod.month,
        TargetPeriod.year,
      ];
      expect(byLength.toSet(), TargetPeriod.values.toSet());
      for (final (i, a) in byLength.indexed) {
        for (final (j, b) in byLength.indexed) {
          expect(CalendarCheckPeriods.isShorter(a, b), i < j, reason: '$a $b');
        }
      }
    });
  });

  group('where a check starts', () {
    final today = day(2026, 12, 6);
    CalendarEvent ev(
      String id,
      String category,
      DateTime start, {
      bool partner = false,
    }) => CalendarEvent(
      id: id,
      title: id,
      categoryId: category,
      startDate: start,
      rule: const DailyRecurrence(),
      fromPartner: partner,
    );
    CalendarCheck check(
      CheckStart start, {
      Set<String> categories = const {'gym'},
      DateTime? startDay,
    }) => CalendarCheck(
      id: 'c',
      period: TargetPeriod.week,
      rules: [CheckRule(categoryIds: categories)],
      start: start,
      startDay: startDay,
      createdAt: DateTime(2026, 11, 18, 12),
    );
    final events = [
      ev('partner', 'gym', day(2026, 1, 5), partner: true),
      ev('work', 'work', day(2026, 2, 3)),
      ev('gym', 'gym', day(2026, 6, 10)),
    ];

    test('first event: my earliest admitted event, filters ignored', () {
      final week = periods(TargetPeriod.week);
      expect(
        week.firstPeriodOf(
          check(CheckStart.firstEvent),
          events: events,
          today: today,
        ),
        day(2026, 6, 8),
      );
      expect(
        week.firstPeriodOf(
          check(CheckStart.firstEvent, categories: const {}),
          events: events,
          today: today,
        ),
        day(2026, 2, 2),
        reason: 'no category is every category of mine',
      );
    });

    test('first event without one falls back to the created period', () {
      expect(
        periods(TargetPeriod.week).firstPeriodOf(
          check(CheckStart.firstEvent, categories: const {'none'}),
          events: events,
          today: today,
        ),
        day(2026, 11, 16),
      );
    });

    test('created and date', () {
      final month = periods(TargetPeriod.month);
      expect(
        month.firstPeriodOf(
          check(CheckStart.created),
          events: events,
          today: today,
        ),
        day(2026, 11, 1),
      );
      expect(
        month.firstPeriodOf(
          check(CheckStart.date, startDay: day(2025, 3, 14)),
          events: events,
          today: today,
        ),
        day(2025, 3, 1),
      );
    });

    test('never before five years back', () {
      expect(
        periods(TargetPeriod.month).firstPeriodOf(
          check(CheckStart.date, startDay: day(2001, 1, 1)),
          events: events,
          today: today,
        ),
        day(2021, 12, 1),
      );
      expect(
        CalendarCheckPeriods.historyFloor(day(2028, 2, 29)),
        day(2023, 3, 1),
      );
    });
  });

  group('a timeframe', () {
    final today = day(2026, 12, 3);
    CheckTimeframe frame(CheckScale scale, DateTime d) =>
        CheckTimeframe.holding(scale, d, weekStart: DateTime.monday);

    test('steps, holds today, stops at the floor', () {
      final week = frame(CheckScale.week, today);
      expect(week.span, (start: day(2026, 11, 30), end: day(2026, 12, 6)));
      expect(week.stepped(1).start, day(2026, 12, 7));
      expect(week.stepped(-2).start, day(2026, 11, 16));
      expect(week.holdsToday(today), isTrue);
      expect(week.stepped(-1).holdsToday(today), isFalse);
      final month = frame(CheckScale.month, today);
      expect(month.stepped(-1).end, day(2026, 11, 30));
      expect(frame(CheckScale.year, today).stepped(1).start, day(2027, 1, 1));
      expect(
        frame(CheckScale.year, day(2022, 5, 1)).canStepBack(today),
        isTrue,
      );
      expect(
        frame(CheckScale.year, day(2021, 5, 1)).canStepBack(today),
        isFalse,
      );
    });

    test('a week straddling two months and two years sits in one', () {
      final weeks = periods(TargetPeriod.week);
      final straddling = day(2026, 12, 28); // Dec 28 – Jan 3, Thursday Dec 31
      final months = [
        frame(CheckScale.month, day(2026, 12, 1)),
        frame(CheckScale.month, day(2027, 1, 1)),
      ];
      expect(
        months.map(
          (m) => m.periodsIn(weeks, today: today).contains(straddling),
        ),
        [true, false],
      );
      final years = [
        frame(CheckScale.year, day(2026, 1, 1)),
        frame(CheckScale.year, day(2027, 1, 1)),
      ];
      expect(
        years.map((y) => y.periodsIn(weeks, today: today).contains(straddling)),
        [true, false],
      );
      final august = frame(CheckScale.month, day(2026, 8, 1));
      expect(
        august.periodsIn(weeks, today: today).last,
        day(2026, 8, 24),
        reason: 'Aug 31 – Sep 6 has its Thursday in September',
      );
    });

    test('2026 holds 53 weeks, 2027 holds 52', () {
      final weeks = periods(TargetPeriod.week);
      expect(
        frame(CheckScale.year, day(2026, 1, 1)).periodsIn(weeks, today: today),
        hasLength(53),
      );
      expect(
        frame(CheckScale.year, day(2027, 1, 1)).periodsIn(weeks, today: today),
        hasLength(52),
      );
    });

    test('the same scale is one period; a longer one follows today', () {
      final month = frame(CheckScale.month, today);
      expect(month.periodsIn(periods(TargetPeriod.month), today: today), [
        day(2026, 12, 1),
      ]);
      final running = frame(CheckScale.week, day(2026, 11, 30));
      expect(running.periodsIn(periods(TargetPeriod.month), today: today), [
        day(2026, 12, 1),
      ]);
      final past = frame(CheckScale.week, day(2026, 11, 24));
      expect(past.periodsIn(periods(TargetPeriod.month), today: today), [
        day(2026, 11, 1),
      ]);
      final straddling = frame(CheckScale.week, day(2026, 10, 28));
      expect(straddling.periodsIn(periods(TargetPeriod.month), today: today), [
        day(2026, 11, 1),
      ], reason: 'a past week reads the month holding its end');
      expect(
        frame(
          CheckScale.month,
          today,
        ).periodsIn(periods(TargetPeriod.year), today: today),
        [day(2026, 1, 1)],
      );
    });

    test('slots', () {
      final saturdayWeek = CheckTimeframe.holding(
        CheckScale.week,
        day(2026, 12, 3),
        weekStart: DateTime.saturday,
      );
      final days = periods(TargetPeriod.day);
      expect(saturdayWeek.start, day(2026, 11, 28));
      expect(saturdayWeek.slotOf(days, day(2026, 11, 28)), 0);
      expect(saturdayWeek.slotOf(days, day(2026, 12, 4)), 6);
      final month = frame(CheckScale.month, day(2026, 8, 1));
      expect(month.slotOf(days, day(2026, 8, 17)), 16);
      final weeks = periods(TargetPeriod.week);
      // August 2026's weeks by their Thursdays: Aug 3, 10, 17, 24.
      expect(month.slotOf(weeks, day(2026, 8, 3)), 0);
      expect(month.slotOf(weeks, day(2026, 8, 24)), 3);
      final october = frame(CheckScale.month, day(2026, 10, 1));
      expect(
        october.slotOf(weeks, day(2026, 9, 28)),
        0,
        reason: 'Sep 28 – Oct 4 has its Thursday in October',
      );
      final year = frame(CheckScale.year, day(2026, 1, 1));
      expect(year.slotOf(weeks, day(2025, 12, 29)), 0);
      expect(year.slotOf(weeks, day(2026, 12, 28)), 52);
      expect(year.slotOf(periods(TargetPeriod.month), day(2026, 9, 1)), 8);
      expect(month.slotOf(periods(TargetPeriod.month), day(2026, 8, 1)), 0);
    });

    // The pages spec §2.4's table "Which form, per group and scale", cell by
    // cell, with the slots each strip takes; the weekly year's 53 belong to
    // a check's own page (§3.4), the list draws that row as month shares.
    const one = CheckRowForm.onePeriod;
    const marks = CheckRowForm.marks;
    const shares = CheckRowForm.monthShares;
    final (daily, weekly, monthly, yearly) = (
      TargetPeriod.day,
      TargetPeriod.week,
      TargetPeriod.month,
      TargetPeriod.year,
    );
    final table = <(TargetPeriod, CheckScale, CheckRowForm, int?)>[
      (daily, CheckScale.week, marks, 7),
      (daily, CheckScale.month, marks, 31),
      (daily, CheckScale.year, shares, null),
      (weekly, CheckScale.week, one, null),
      (weekly, CheckScale.month, marks, 5),
      (weekly, CheckScale.year, shares, 53),
      (monthly, CheckScale.week, one, null),
      (monthly, CheckScale.month, one, null),
      (monthly, CheckScale.year, marks, 12),
      (yearly, CheckScale.week, one, null),
      (yearly, CheckScale.month, one, null),
      (yearly, CheckScale.year, one, null),
    ];

    test('every cell of the forms table, and its slots', () {
      expect(
        table.length,
        TargetPeriod.values.length * CheckScale.values.length,
      );
      for (final (period, scale, form, slots) in table) {
        expect(
          CheckTimeframe.formOf(period, scale),
          form,
          reason: '$period on $scale',
        );
        expect(
          CheckTimeframe.slotsOf(period, scale),
          slots,
          reason: '$period on $scale',
        );
      }
      expect(CheckMetrics.weekDaySlots, 7);
      expect(CheckMetrics.monthDaySlots, 31);
      expect(CheckMetrics.monthWeekSlots, 5);
      expect(CheckMetrics.yearWeekSlots, 53);
    });
  });
}
