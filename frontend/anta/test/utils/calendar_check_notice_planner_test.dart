import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/alert_constants.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/utils/calendar_check_notice_planner.dart';

/// The notice planner is the digests' planner's twin and pure the same way:
/// `now` is injected, every case pins it, and fire instants are asserted as
/// wall clock so the suite holds in any host timezone.
void main() {
  /// Tuesday 2026-09-15, noon.
  final now = DateTime(2026, 9, 15, 12);
  const evening = 20 * 60;

  CalendarCheck checkOf({
    String id = 'c1',
    TargetPeriod period = TargetPeriod.week,
    CheckNotice result = const CheckNotice(on: true, minute: evening),
    CheckNotice reminder = const CheckNotice(),
    bool enabled = true,
    bool isReadable = true,
  }) => CalendarCheck(
    id: id,
    period: period,
    rules: const [CheckRule(target: 5)],
    result: result,
    reminder: reminder,
    enabled: enabled,
    createdAt: DateTime.utc(2026),
    isReadable: isReadable,
  );

  List<PlannedCheckNotice> planOf(
    List<CalendarCheck> checks, {
    DateTime? at,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
  }) => CalendarCheckNoticePlanner.plan(
    checks: checks,
    now: at ?? now,
    weekStart: weekStart,
  );

  List<DateTime> firesOf(
    CalendarCheck check, {
    DateTime? at,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
  }) => [
    for (final fire in planOf([check], at: at, weekStart: weekStart))
      fire.fireAt,
  ];

  CheckNotice reminderOf(int offset, {int minute = evening}) =>
      CheckNotice(on: true, offset: offset, minute: minute);

  group('the entry', () {
    test('a result and a reminder of one period: their ids, their day, the '
        "digests' kind and the check's source", () {
      final plan = planOf([checkOf(reminder: reminderOf(2))]);
      final result = plan.firstWhere(
        (fire) => fire.notice == CheckNoticeKind.result,
      );
      final reminder = plan.firstWhere(
        (fire) => fire.notice == CheckNoticeKind.reminder,
      );

      expect(result.alertId, 'c1#result');
      expect(reminder.alertId, 'c1#reminder');
      for (final fire in [result, reminder]) {
        expect(fire.eventId, '');
        expect(fire.day, DateTime.utc(2026, 9, 14));
        expect(fire.periodStart, DateTime.utc(2026, 9, 14));
        expect(fire.periodEnd, DateTime.utc(2026, 9, 20));
        expect(fire.kind, AlertKind.digest);
        expect(fire.source, AlertRegistrationSource.check);
      }
    });
  });

  group('a result', () {
    test('each period kind fires on its last day, then the next one', () {
      expect(firesOf(checkOf(period: TargetPeriod.day)), [
        DateTime(2026, 9, 15, 20),
        DateTime(2026, 9, 16, 20),
      ]);
      expect(firesOf(checkOf()), [
        DateTime(2026, 9, 20, 20),
        DateTime(2026, 9, 27, 20),
      ]);
      expect(firesOf(checkOf(period: TargetPeriod.month)), [
        DateTime(2026, 9, 30, 20),
        DateTime(2026, 10, 31, 20),
      ]);
      expect(firesOf(checkOf(period: TargetPeriod.year)), [
        DateTime(2026, 12, 31, 20),
        DateTime(2027, 12, 31, 20),
      ]);
    });

    test('an offset of one is the day after, the period it speaks of kept', () {
      final plan = planOf([
        checkOf(result: const CheckNotice(on: true, offset: 1, minute: 540)),
      ]);

      expect(plan.map((fire) => fire.fireAt), [
        DateTime(2026, 9, 21, 9),
        DateTime(2026, 9, 28, 9),
      ]);
      expect(plan.first.periodStart, DateTime.utc(2026, 9, 14));
      expect(plan.first.periodEnd, DateTime.utc(2026, 9, 20));
    });

    test('the day after falls in the period holding today: last week\'s '
        'result is still ahead on Monday morning', () {
      final plan = planOf([
        checkOf(result: const CheckNotice(on: true, offset: 1, minute: 540)),
      ], at: DateTime(2026, 9, 14, 8));

      expect(plan.map((fire) => fire.fireAt), [
        DateTime(2026, 9, 14, 9),
        DateTime(2026, 9, 21, 9),
      ]);
      expect(plan.first.periodStart, DateTime.utc(2026, 9, 7));
    });

    test('a year on the day after fires on New Year\'s Day', () {
      expect(
        firesOf(
          checkOf(
            period: TargetPeriod.year,
            result: const CheckNotice(on: true, offset: 1, minute: 540),
          ),
        ),
        [DateTime(2027, 1, 1, 9), DateTime(2028, 1, 1, 9)],
      );
    });

    test('a stored offset above one is read as one, the day after', () {
      expect(
        firesOf(
          checkOf(result: const CheckNotice(on: true, offset: 3, minute: 540)),
        ),
        [DateTime(2026, 9, 21, 9), DateTime(2026, 9, 28, 9)],
      );
    });
  });

  group('the day a notice is judged as of', () {
    test('its fire day: a result on the last day says what the row says '
        'that day, a result the day after the closed verdict', () {
      final onTheDay = planOf([checkOf()]).first;
      expect(onTheDay.fireAt, DateTime(2026, 9, 20, 20));
      expect(onTheDay.judgedAsOf, DateTime.utc(2026, 9, 20));

      final dayAfter = planOf([
        checkOf(result: const CheckNotice(on: true, offset: 1, minute: 540)),
      ]).first;
      expect(dayAfter.judgedAsOf, DateTime.utc(2026, 9, 21));
    });

    test('a reminder, its fire day', () {
      final reminder = planOf([
        checkOf(result: const CheckNotice(), reminder: reminderOf(2)),
      ]).first;
      expect(reminder.fireAt, DateTime(2026, 9, 18, 20));
      expect(reminder.judgedAsOf, DateTime.utc(2026, 9, 18));
    });
  });

  group('a reminder', () {
    CalendarCheck reminding(TargetPeriod period, int offset) => checkOf(
      period: period,
      result: const CheckNotice(),
      reminder: reminderOf(offset),
    );

    test('at 0 is the last day', () {
      expect(firesOf(reminding(TargetPeriod.week, 0)), [
        DateTime(2026, 9, 20, 20),
        DateTime(2026, 9, 27, 20),
      ]);
      expect(firesOf(reminding(TargetPeriod.day, 0)), [
        DateTime(2026, 9, 15, 20),
        DateTime(2026, 9, 16, 20),
      ]);
    });

    test('so many days before the last day', () {
      expect(firesOf(reminding(TargetPeriod.month, 2)), [
        DateTime(2026, 9, 28, 20),
        DateTime(2026, 10, 29, 20),
      ]);
    });

    test("at a week's ceiling is the week's first day", () {
      final offset = CheckNotice.maxReminderOffset(TargetPeriod.week);
      // This week's Monday is behind; the next two weeks' are ahead.
      expect(firesOf(reminding(TargetPeriod.week, offset)), [
        DateTime(2026, 9, 21, 20),
        DateTime(2026, 9, 28, 20),
      ]);
    });

    test("at a month's ceiling a 31-day month fires on its 1st, and a "
        'shorter one would fall before its first day and is fitted to it', () {
      final offset = CheckNotice.maxReminderOffset(TargetPeriod.month);
      // September's 30 days less 30 is 31 August: fitted to 1 September,
      // behind now. October's 31 less 30 is its 1st; November's 30 less 30
      // is 31 October, fitted to 1 November.
      expect(firesOf(reminding(TargetPeriod.month, offset)), [
        DateTime(2026, 10, 1, 20),
        DateTime(2026, 11, 1, 20),
      ]);
      expect(
        firesOf(
          reminding(TargetPeriod.month, offset),
          at: DateTime(2027, 1, 30),
        ),
        [DateTime(2027, 2, 1, 20), DateTime(2027, 3, 1, 20)],
        reason: 'February less 30 days is in January',
      );
    });

    test("at a year's ceiling is 1 December", () {
      final offset = CheckNotice.maxReminderOffset(TargetPeriod.year);
      expect(firesOf(reminding(TargetPeriod.year, offset)), [
        DateTime(2026, 12, 1, 20),
        DateTime(2027, 12, 1, 20),
      ]);
    });

    test("a day's ceiling is the day itself; a stored offset past it is read "
        'clamped', () {
      expect(CheckNotice.maxReminderOffset(TargetPeriod.day), 0);
      expect(firesOf(reminding(TargetPeriod.day, 3)), [
        DateTime(2026, 9, 15, 20),
        DateTime(2026, 9, 16, 20),
      ]);
    });
  });

  group("a reminder at its result's instant (DW)", () {
    List<CheckNoticeKind> noticesOf(List<PlannedCheckNotice> plan) => [
      for (final fire in plan) fire.notice,
    ];

    test('is not planned, for a week, a month, a year and a day: the '
        'result alone, its two fires ahead still planned', () {
      for (final period in TargetPeriod.values) {
        final both = checkOf(period: period, reminder: reminderOf(0));
        final plan = planOf([both]);

        expect(
          noticesOf(plan),
          List.filled(CheckMetrics.noticeFiresAhead, CheckNoticeKind.result),
          reason: period.name,
        );
        expect(
          plan.map((fire) => fire.fireAt),
          firesOf(checkOf(period: period)),
          reason: '${period.name}: the result as if it were alone',
        );
      }
    });

    test('at another minute of the same day both stay', () {
      final plan = planOf([
        checkOf(reminder: reminderOf(0, minute: evening + 1)),
      ]);

      expect(plan.map((fire) => (fire.notice, fire.fireAt)), [
        (CheckNoticeKind.result, DateTime(2026, 9, 20, 20)),
        (CheckNoticeKind.reminder, DateTime(2026, 9, 20, 20, 1)),
        (CheckNoticeKind.result, DateTime(2026, 9, 27, 20)),
        (CheckNoticeKind.reminder, DateTime(2026, 9, 27, 20, 1)),
      ]);
    });

    test('with the result off the reminder stays', () {
      final plan = planOf([
        checkOf(
          result: const CheckNotice(minute: evening),
          reminder: reminderOf(0),
        ),
      ]);

      expect(plan.map((fire) => (fire.notice, fire.fireAt)), [
        (CheckNoticeKind.reminder, DateTime(2026, 9, 20, 20)),
        (CheckNoticeKind.reminder, DateTime(2026, 9, 27, 20)),
      ]);
    });

    test('a result on the day after never shares a day with its period\'s '
        'reminder: both stay', () {
      final plan = planOf([
        checkOf(
          result: const CheckNotice(on: true, offset: 1, minute: evening),
          reminder: reminderOf(0),
        ),
      ]);

      expect(plan.map((fire) => (fire.notice, fire.fireAt)), [
        (CheckNoticeKind.reminder, DateTime(2026, 9, 20, 20)),
        (CheckNoticeKind.result, DateTime(2026, 9, 21, 20)),
        (CheckNoticeKind.reminder, DateTime(2026, 9, 27, 20)),
        (CheckNoticeKind.result, DateTime(2026, 9, 28, 20)),
      ]);
    });

    test("a day's result the day after and the next day's reminder share an "
        'instant and are two periods: both stay', () {
      final plan = planOf([
        checkOf(
          period: TargetPeriod.day,
          result: const CheckNotice(on: true, offset: 1, minute: evening),
          reminder: reminderOf(0),
        ),
      ]);

      // Yesterday's result and today's reminder at 20:00 today, then
      // today's and tomorrow's at 20:00 tomorrow; by id at one instant.
      expect(plan.map((fire) => (fire.notice, fire.periodStart, fire.fireAt)), [
        (
          CheckNoticeKind.reminder,
          DateTime.utc(2026, 9, 15),
          DateTime(2026, 9, 15, 20),
        ),
        (
          CheckNoticeKind.result,
          DateTime.utc(2026, 9, 14),
          DateTime(2026, 9, 15, 20),
        ),
        (
          CheckNoticeKind.reminder,
          DateTime.utc(2026, 9, 16),
          DateTime(2026, 9, 16, 20),
        ),
        (
          CheckNoticeKind.result,
          DateTime.utc(2026, 9, 15),
          DateTime(2026, 9, 16, 20),
        ),
      ]);
    });

    // A time the spring change removes (02:30 in the US and central Europe,
    // 03:30 in eastern Europe) is built the same way for both notices; in a
    // zone with no gap there it is the ordinary case, which must also hold.
    for (final date in [DateTime.utc(2026, 3, 29), DateTime.utc(2026, 3, 8)]) {
      for (final minute in [2 * 60 + 30, 3 * 60 + 30]) {
        test('on the spring change of ${date.toIso8601String()} at minute '
            '$minute, still one', () {
          final plan = planOf([
            checkOf(
              result: CheckNotice(on: true, minute: minute),
              reminder: reminderOf(0, minute: minute),
            ),
          ], at: DateTime(date.year, date.month, date.day - 1, 12));

          expect(
            noticesOf(plan),
            List.filled(CheckMetrics.noticeFiresAhead, CheckNoticeKind.result),
          );
          expect(plan.first.periodEnd, date);
        });
      }
    }
  });

  group('the instant', () {
    test('the minute is the notice\'s own, either end of the day', () {
      expect(firesOf(checkOf(result: const CheckNotice(on: true, minute: 0))), [
        DateTime(2026, 9, 20),
        DateTime(2026, 9, 27),
      ]);
      expect(
        firesOf(
          checkOf(
            result: const CheckNotice(on: true, minute: CheckNotice.lastMinute),
          ),
        ),
        [DateTime(2026, 9, 20, 23, 59), DateTime(2026, 9, 27, 23, 59)],
      );
    });

    test('an instant equal to now is not after it', () {
      expect(firesOf(checkOf(), at: DateTime(2026, 9, 20, 20)), [
        DateTime(2026, 9, 27, 20),
        DateTime(2026, 10, 4, 20),
      ]);
      expect(firesOf(checkOf(), at: DateTime(2026, 9, 20, 19, 59)), [
        DateTime(2026, 9, 20, 20),
        DateTime(2026, 9, 27, 20),
      ]);
    });

    test('two ahead per notice, never three', () {
      final plan = planOf([checkOf(reminder: reminderOf(1))]);
      expect(plan, hasLength(2 * CheckMetrics.noticeFiresAhead));
      for (final notice in CheckNoticeKind.values) {
        expect(
          plan.where((fire) => fire.notice == notice),
          hasLength(CheckMetrics.noticeFiresAhead),
        );
      }
    });

    test('the plan is soonest first', () {
      final plan = planOf([
        checkOf(id: 'c1', period: TargetPeriod.month),
        checkOf(id: 'c2', reminder: reminderOf(3)),
      ]);
      final instants = [for (final fire in plan) fire.fireAt];
      expect(instants, [...instants]..sort());
      expect(plan.first.alertId, 'c2#reminder');
    });

    test('two notices at one instant come out by their ids, whatever order '
        'they were planned in', () {
      // c2's result is planned before c1's reminder; both fire on the last
      // day at 20:00. One check's two would be one (DW), so two checks.
      final plan = planOf([
        checkOf(id: 'c2'),
        checkOf(
          id: 'c1',
          result: const CheckNotice(minute: evening),
          reminder: reminderOf(0),
        ),
      ]);

      expect(plan.take(2).map((fire) => fire.alertId), [
        'c1#reminder',
        'c2#result',
      ]);
      expect(plan.take(2).map((fire) => fire.fireAt).toSet(), {
        DateTime(2026, 9, 20, 20),
      });
    });

    test('a week start other than Monday cuts the weeks on it', () {
      // Sunday weeks: the week holding Tuesday 15 September is 13–19.
      final plan = planOf([
        checkOf(reminder: reminderOf(0)),
      ], weekStart: CalendarWeekStart.sunday);

      expect(plan.first.periodStart, DateTime.utc(2026, 9, 13));
      expect(plan.first.periodEnd, DateTime.utc(2026, 9, 19));
      expect(
        {for (final fire in plan) fire.fireAt},
        {DateTime(2026, 9, 19, 20), DateTime(2026, 9, 26, 20)},
      );
    });
  });

  group('daylight saving', () {
    // The wall-clock constructor, never local midnight plus a duration — the
    // alert planner's A14 rule. Each of these Sundays is a change in Europe
    // (spring, autumn) or in the US (spring, autumn); in a zone with none it
    // is the ordinary case, which must also hold.
    for (final date in [
      DateTime.utc(2026, 3, 29),
      DateTime.utc(2026, 10, 25),
      DateTime.utc(2026, 3, 8),
      DateTime.utc(2026, 11, 1),
    ]) {
      test('a 07:00 result and reminder on the week\'s last day fire at 07:00 '
          'on ${date.toIso8601String()}', () {
        // Two checks: one check's two at one instant would be one (DW).
        final plan = planOf([
          checkOf(
            id: 'c1',
            result: const CheckNotice(on: true, minute: 7 * 60),
          ),
          checkOf(
            id: 'c2',
            result: const CheckNotice(minute: 7 * 60),
            reminder: reminderOf(0, minute: 7 * 60),
          ),
        ], at: DateTime(date.year, date.month, date.day - 1, 12));

        expect(plan.take(2).map((fire) => fire.notice), [
          CheckNoticeKind.result,
          CheckNoticeKind.reminder,
        ]);
        for (final fire in plan.take(2)) {
          expect(fire.periodEnd, date);
          expect(fire.fireAt.day, date.day);
          expect(fire.fireAt.hour, 7);
          expect(fire.fireAt.minute, 0);
          expect(
            fire.fireAt,
            DateTime(date.year, date.month, date.day, 0, 7 * 60),
          );
        }
      });
    }

    test('a reminder a day before a change keeps its wall clock', () {
      // Sunday 29 March 2026 less one day; the next week's Saturday is
      // after the change.
      final plan = planOf([
        checkOf(result: const CheckNotice(), reminder: reminderOf(1)),
      ], at: DateTime(2026, 3, 23, 12));

      expect(plan.map((fire) => fire.fireAt), [
        DateTime(2026, 3, 28, 20),
        DateTime(2026, 4, 4, 20),
      ]);
    });
  });

  group('which checks', () {
    test('paused, unreadable and silent checks plan nothing', () {
      expect(planOf([checkOf(enabled: false)]), isEmpty);
      expect(planOf([checkOf(isReadable: false)]), isEmpty);
      expect(planOf([checkOf(result: const CheckNotice())]), isEmpty);
      expect(
        planOf([
          checkOf(
            result: const CheckNotice(offset: 1),
            reminder: const CheckNotice(offset: 2),
          ),
        ]),
        isEmpty,
        reason: 'offsets and minutes kept, both notices off',
      );
    });

    test('one notice on and the other off plans that one alone', () {
      final resultOnly = planOf([checkOf()]);
      expect(resultOnly.map((fire) => fire.notice).toSet(), {
        CheckNoticeKind.result,
      });

      final reminderOnly = planOf([
        checkOf(result: const CheckNotice(), reminder: reminderOf(2)),
      ]);
      expect(reminderOnly.map((fire) => fire.notice).toSet(), {
        CheckNoticeKind.reminder,
      });
    });

    test('the first maxNotifying notifying checks in list order — never by '
        'sort order — and the others count for none of them', () {
      final notifying = [
        for (var i = 0; i < CheckMetrics.maxNotifying + 2; i++)
          checkOf(id: 'c$i').copyWith(sortOrder: 100 - i),
      ];
      final checks = [
        checkOf(id: 'paused', enabled: false),
        checkOf(id: 'unreadable', isReadable: false),
        checkOf(id: 'silent', result: const CheckNotice()),
        ...notifying,
      ];

      final planned = {for (final fire in planOf(checks)) fire.check.id};

      expect(planned, {
        for (final check in notifying.take(CheckMetrics.maxNotifying)) check.id,
      });
    });
  });
}
