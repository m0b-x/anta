import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/utils/calendar_check_notice_planner.dart';

/// The notice planner over custom timeframes
/// (`docs/calendar-checks-roadmap.md` §11.3.6): nothing past a check's last
/// period, a one-time check's one period, the shape's reminder ceiling, and
/// a place among the ten freed from the second day after the end. Instants
/// are wall clock, so the suite holds in any host timezone.
void main() {
  /// Tuesday 2026-09-15, noon.
  final now = DateTime(2026, 9, 15, 12);
  const evening = 20 * 60;
  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);

  CalendarCheck checkOf({
    String id = 'c1',
    TargetPeriod period = TargetPeriod.week,
    int every = 1,
    bool once = false,
    DateTime? startDay,
    DateTime? endDay,
    CheckNotice result = const CheckNotice(on: true, minute: evening),
    CheckNotice reminder = const CheckNotice(),
  }) => CalendarCheck(
    id: id,
    period: period,
    every: every,
    once: once,
    rules: const [CheckRule(target: 5)],
    start: startDay == null ? CheckStart.firstEvent : CheckStart.date,
    startDay: startDay,
    endDay: endDay,
    result: result,
    reminder: reminder,
    createdAt: DateTime.utc(2026),
  );

  List<PlannedCheckNotice> planOf(List<CalendarCheck> checks, {DateTime? at}) =>
      CalendarCheckNoticePlanner.plan(checks: checks, now: at ?? now);

  test('a weekly check without an end plans as it always has', () {
    final plan = planOf([checkOf()]);
    expect([for (final fire in plan) fire.alertId], ['c1#result', 'c1#result']);
    expect(
      [for (final fire in plan) fire.day],
      [day(2026, 9, 14), day(2026, 9, 21)],
    );
    expect(
      [for (final fire in plan) fire.periodEnd],
      [day(2026, 9, 20), day(2026, 9, 27)],
    );
    expect(
      [for (final fire in plan) fire.fireAt],
      [DateTime(2026, 9, 20, 20), DateTime(2026, 9, 27, 20)],
    );
  });

  group('a check with an end', () {
    final ending = checkOf(startDay: day(2026, 8, 3), endDay: day(2026, 9, 16));

    test('its last period is still planned, nothing after it', () {
      final plan = planOf([ending]);
      expect(plan, hasLength(1));
      expect(plan.single.periodStart, day(2026, 9, 14));
      expect(plan.single.fireAt, DateTime(2026, 9, 20, 20));
    });

    test('a result on the day after fires the day after the last day', () {
      final plan = planOf([
        ending.copyWith(
          result: const CheckNotice(on: true, offset: 1, minute: evening),
        ),
      ]);
      expect(plan.single.fireAt, DateTime(2026, 9, 21, 20));
    });

    test('past its end nothing is planned', () {
      expect(planOf([ending], at: DateTime(2026, 9, 22, 12)), isEmpty);
    });
  });

  group('a one-time check', () {
    final once = checkOf(
      period: TargetPeriod.month,
      once: true,
      startDay: day(2026, 9, 1),
      endDay: day(2026, 9, 30),
      reminder: const CheckNotice(on: true, offset: 5, minute: evening),
    );

    test('its result and its reminder, once', () {
      final plan = planOf([once]);
      expect(
        [for (final fire in plan) fire.notice],
        [CheckNoticeKind.reminder, CheckNoticeKind.result],
      );
      expect(
        [for (final fire in plan) fire.fireAt],
        [DateTime(2026, 9, 25, 20), DateTime(2026, 9, 30, 20)],
      );
      for (final fire in plan) {
        expect(fire.periodStart, day(2026, 9, 1));
        expect(fire.periodEnd, day(2026, 9, 30));
      }
    });

    test('planned before it begins, nothing once it is over', () {
      expect(planOf([once], at: DateTime(2026, 8, 1, 12)), hasLength(2));
      expect(planOf([once], at: DateTime(2026, 10, 2, 12)), isEmpty);
    });
  });

  test("a reminder's days stop at the shape's shortest length less one", () {
    final threeDays = checkOf(
      period: TargetPeriod.day,
      every: 3,
      startDay: day(2026, 9, 14),
      reminder: const CheckNotice(on: true, offset: 20, minute: 600),
    );
    final reminders = [
      for (final fire in planOf([threeDays]))
        if (fire.notice == CheckNoticeKind.reminder) fire.fireAt,
    ];
    expect(reminders, [DateTime(2026, 9, 17, 10), DateTime(2026, 9, 20, 10)]);
    expect(
      CalendarCheckNoticePlanner.reminderShadowed(
        result: const CheckNotice(on: true, minute: evening),
        reminder: const CheckNotice(on: true, offset: 5, minute: evening),
        period: const CheckShape(unit: TargetPeriod.day, every: 2),
      ),
      isFalse,
    );
    expect(
      CalendarCheckNoticePlanner.reminderShadowed(
        result: const CheckNotice(on: true, minute: evening),
        reminder: const CheckNotice(on: true, offset: 5, minute: evening),
        period: const CheckShape(unit: TargetPeriod.day, onceDays: 1),
      ),
      isTrue,
    );
  });

  group('a place among the ten', () {
    // Its last week ends on Sunday 20 September.
    final ending = checkOf(startDay: day(2026, 8, 3), endDay: day(2026, 9, 16));

    test('held through the day after its last day, freed from the second', () {
      expect(
        CheckNotifyingRule.lastDayOf(ending, weekStart: DateTime.monday),
        day(2026, 9, 20),
      );
      for (final (on, counts) in [
        (day(2026, 9, 20), true),
        (day(2026, 9, 21), true),
        (day(2026, 9, 22), false),
      ]) {
        expect(
          CheckNotifyingRule.counts(ending, today: on),
          counts,
          reason: '$on',
        );
      }
      expect(
        CheckNotifyingRule.counts(ending),
        isTrue,
        reason: 'without a day the answer reads none',
      );
      expect(
        CheckNotifyingRule.counts(checkOf(), today: day(2030, 1, 1)),
        isTrue,
      );
    });

    test('freedOn answers what counts reads: not on the last day nor the day '
        'after, from the second day after; never without an end', () {
      for (final (on, freed) in [
        (day(2026, 9, 20), false),
        (day(2026, 9, 21), false),
        (day(2026, 9, 22), true),
      ]) {
        expect(
          CheckNotifyingRule.freedOn(
            ending,
            today: on,
            weekStart: DateTime.monday,
          ),
          freed,
          reason: '$on',
        );
      }
      expect(
        CheckNotifyingRule.freedOn(
          checkOf(),
          today: day(2030, 1, 1),
          weekStart: DateTime.monday,
        ),
        isFalse,
      );
    });

    test('ten ended checks make room for an eleventh', () {
      final ended = [
        for (var i = 0; i < CheckMetrics.maxNotifying; i++)
          checkOf(
            id: 'e$i',
            startDay: day(2026, 1, 5),
            endDay: day(2026, 6, 1),
          ),
      ];
      final eleventh = checkOf(id: 'next');
      final all = [...ended, eleventh];
      expect(CheckNotifyingRule.taken(all), isNot(contains(eleventh)));
      expect(CheckNotifyingRule.taken(all, today: day(2026, 9, 15)), [
        eleventh,
      ]);
      expect(CheckNotifyingRule.placeOf('next', all).waits, isTrue);
      expect(CheckNotifyingRule.placeOf('next', all, today: day(2026, 9, 15)), (
        full: false,
        waits: false,
      ));
      expect(planOf(all).map((fire) => fire.check.id).toSet(), {'next'});
    });
  });
}
