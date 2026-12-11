import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/utils/calendar_check_periods.dart';

/// The report service over custom timeframes (`docs/calendar-checks-roadmap.md`
/// §11.3.3, §11.3.5): a block is judged whole, nothing exists past a
/// check's last period, an ended check keeps its history and counts in no
/// band, and a one-time check is one period with no streak.
void main() {
  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  final today = day(2026, 12, 3); // a Thursday

  // One gym session every day since 2022.
  final gym = CalendarEvent(
    id: 'gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: day(2022, 1, 1),
    rule: const DailyRecurrence(),
    time: const EventTime(startMinute: 1080, durationMinutes: 60),
  );

  CheckReportInput input({DateTime? on}) => CheckReportInput(
    events: [gym],
    today: on ?? today,
    weekStart: CalendarWeekStart.monday,
    occurrenceRevision: 0,
    membershipRevision: 0,
    presenceRevision: 0,
    isMissed: (_, _) => false,
    skipsFor: (_) => const {},
    descriptionsFor: (_) => const {},
  );

  CalendarCheck check({
    TargetPeriod period = TargetPeriod.week,
    int every = 1,
    bool once = false,
    required DateTime startDay,
    DateTime? endDay,
    num target = 3,
  }) => CalendarCheck(
    id: 'c',
    period: period,
    every: every,
    once: once,
    rules: [
      CheckRule(categoryIds: const {'gym'}, target: target),
    ],
    start: CheckStart.date,
    startDay: startDay,
    endDay: endDay,
    createdAt: DateTime.utc(2022),
  );

  CheckTimeframe frame(CheckScale scale, DateTime d) =>
      CheckTimeframe.holding(scale, d, weekStart: DateTime.monday);

  CheckSummary summaryOf(
    CalendarCheck c,
    CheckScale scale,
    DateTime d, {
    DateTime? on,
  }) => CalendarCheckReportService()
      .summaries([c], frame(scale, d), input(on: on))
      .single;

  setUp(() {
    CalendarCategories.updateCache([
      for (final (i, seed) in CalendarCategories.builtInSeeds.indexed)
        CalendarCategory(
          id: seed.id,
          name: CalendarCategories.builtInSeedName(seed.kind),
          colorValue: seed.colorValue,
          iconKey: seed.iconKey,
          sortOrder: i,
          isBuiltIn: true,
        ),
    ]);
  });
  tearDown(() => CalendarCategories.updateCache(const []));

  group('blocks are judged whole', () {
    test('two weeks reach a target no one week could', () {
      final c = check(every: 2, startDay: day(2026, 11, 9), target: 10);
      final s = summaryOf(c, CheckScale.month, day(2026, 11, 1));
      final [block] = s.periods;
      expect(block.start, day(2026, 11, 9));
      expect(block.end, day(2026, 11, 22));
      expect(block.state, CheckPeriodState.kept);
      expect(block.rules.single.value, 14);
      expect(s.since, day(2026, 11, 9));
      expect(s.until, isNull);
      expect(s.ended, isFalse);
    });

    test('three days on the running week', () {
      final c = check(
        period: TargetPeriod.day,
        every: 3,
        startDay: day(2026, 11, 1),
      );
      final s = summaryOf(c, CheckScale.week, today);
      // 28 to 30 November counts in November, by its middle day.
      expect(s.periods.map((r) => r.start), [
        day(2026, 12, 1),
        day(2026, 12, 4),
      ]);
      expect(s.periods.first.end, day(2026, 12, 3));
      expect(s.periods.first.running, isTrue);
      expect(s.periods.last.state, CheckPeriodState.future);
      expect(s.streak, greaterThan(0));
      final november = summaryOf(c, CheckScale.month, day(2026, 11, 1));
      expect(november.periods, hasLength(10));
      expect(november.periods.last.start, day(2026, 11, 28));
      expect(november.periods.last.rules.single.value, 3);
    });
  });

  group('a check with an end', () {
    // Weekly from 5 October to Wednesday 18 November: its last week ends
    // on Sunday 22 November.
    final weekly = check(startDay: day(2026, 10, 5), endDay: day(2026, 11, 18));

    test('since, until and ended; nothing listed past the last week', () {
      final now = summaryOf(weekly, CheckScale.week, today);
      expect(now.until, day(2026, 11, 22));
      expect(now.ended, isTrue);
      expect(now.periods, isEmpty);
      expect(now.tally, isNull, reason: 'an ended check counts in no band');
      expect(now.streak, 7, reason: 'read back from the last week');

      final november = summaryOf(weekly, CheckScale.month, day(2026, 11, 1));
      expect(november.periods.map((r) => r.start), [
        day(2026, 11, 2),
        day(2026, 11, 9),
        day(2026, 11, 16),
      ]);
      expect(november.tally, isNull);
      expect(november.since, day(2026, 10, 5));

      final year = summaryOf(weekly, CheckScale.year, today);
      expect(year.monthShares, isNotNull);
      expect(year.periods.last.start, day(2026, 11, 16));
    });

    test('while it runs: a tally, and not ended', () {
      final s = summaryOf(
        weekly,
        CheckScale.week,
        day(2026, 11, 18),
        on: day(2026, 11, 18),
      );
      expect(s.ended, isFalse);
      expect(s.until, day(2026, 11, 22));
      expect(s.tally, isNotNull);
    });

    test('held through its last day, ended from the day after', () {
      final last = summaryOf(
        weekly,
        CheckScale.week,
        day(2026, 11, 22),
        on: day(2026, 11, 22),
      );
      expect(last.ended, isFalse);
      final after = summaryOf(
        weekly,
        CheckScale.week,
        day(2026, 11, 23),
        on: day(2026, 11, 23),
      );
      expect(after.ended, isTrue);
      expect(after.periods, isEmpty);
    });

    test('the period and its evidence only up to the last', () {
      final service = CalendarCheckReportService();
      expect(service.period(weekly, day(2026, 11, 20), input()), isNotNull);
      expect(service.period(weekly, day(2026, 11, 23), input()), isNull);
      expect(service.evidence(weekly, day(2026, 11, 23), input()), isNull);
    });

    test('its history: until, ended, the streak back from the last', () {
      final history = CalendarCheckReportService().history(weekly, input());
      expect(history.until, day(2026, 11, 22));
      expect(history.ended, isTrue);
      expect(history.allYears, [2026]);
      expect(history.years.single.periods.last.start, day(2026, 11, 16));
      expect(history.streak, 7);
    });

    test("the years end at the year its last period belongs to", () {
      final monthly = check(
        period: TargetPeriod.month,
        startDay: day(2024, 3, 1),
        endDay: day(2025, 6, 30),
      );
      final history = CalendarCheckReportService().history(monthly, input());
      expect(history.allYears, [2025, 2024]);
      expect(history.years.first.periods.last.start, day(2025, 6, 1));
    });

    test('a year of month shares: the months after the end are after it', () {
      final daily = check(
        period: TargetPeriod.day,
        startDay: day(2026, 3, 1),
        endDay: day(2026, 8, 14),
        target: 1,
      );
      final shares = summaryOf(daily, CheckScale.year, today).monthShares!;
      expect(
        [for (final s in shares) s.afterEnd],
        [for (var m = 1; m <= 12; m++) m > 8],
      );
      final august = shares[7];
      expect(august.decided, 14);
      expect(august.kept, 14);
      expect(shares[1].beforeStart, isTrue);

      final running = summaryOf(
        check(period: TargetPeriod.day, startDay: day(2026, 3, 1), target: 1),
        CheckScale.year,
        today,
      );
      expect(running.monthShares!.any((s) => s.afterEnd), isFalse);
    });

    test('no month is running after the end, the month holding today '
        'included', () {
      for (final every in [1, 3]) {
        final ended = check(
          period: TargetPeriod.day,
          every: every,
          startDay: day(2026, 3, 1),
          endDay: day(2026, 12, 1),
          target: 1,
        );
        final s = summaryOf(ended, CheckScale.year, today);
        expect(s.ended, isTrue, reason: '$every');
        expect(s.monthShares!.where((m) => m.running), isEmpty);
        final running = summaryOf(
          check(
            period: TargetPeriod.day,
            every: every,
            startDay: day(2026, 3, 1),
            target: 1,
          ),
          CheckScale.year,
          today,
        );
        expect(
          [
            for (final m in running.monthShares!)
              if (m.running) m.month,
          ],
          [DateTime.december],
          reason: '$every',
        );
      }
    });

    test('a last day before the first period: no periods, ended (FH)', () {
      final reversed = check(
        period: TargetPeriod.month,
        startDay: day(2026, 6, 10),
        endDay: day(2026, 3, 14),
      );
      final service = CalendarCheckReportService();
      for (final scale in CheckScale.values) {
        final s = summaryOf(reversed, scale, day(2026, 5, 1));
        expect(s.periods, isEmpty, reason: scale.name);
        expect(s.ended, isTrue);
        expect(s.until, day(2026, 3, 14));
        expect(s.tally, isNull);
      }
      final history = service.history(reversed, input());
      expect(history.allYears, isEmpty);
      expect(history.streak, 0);
      expect(history.ended, isTrue);
      expect(service.period(reversed, day(2026, 3, 1), input()), isNull);
      expect(service.period(reversed, day(2026, 7, 1), input()), isNull);
    });
  });

  test('every 2 years is listed as the yearly check: a year per period', () {
    final c = check(
      period: TargetPeriod.year,
      every: 2,
      startDay: day(2022, 5, 1),
      target: 700,
    );
    final history = CalendarCheckReportService().history(c, input());
    expect(history.allYears, [2026, 2024, 2022]);
    expect(
      [for (final year in history.years) year.periods.single.start],
      [day(2026, 1, 1), day(2024, 1, 1), day(2022, 1, 1)],
    );
    expect(history.years.last.periods.single.state, CheckPeriodState.kept);
  });

  group('a one-time check', () {
    final once = check(
      period: TargetPeriod.month,
      once: true,
      startDay: day(2026, 11, 1),
      endDay: day(2026, 11, 20),
      target: 15,
    );

    test('before its first day', () {
      final before = day(2026, 10, 15);
      final october = summaryOf(once, CheckScale.month, before, on: before);
      expect(october.periods, isEmpty);
      expect(october.focus, isNull);
      expect(october.ended, isFalse);
      final november = summaryOf(
        once,
        CheckScale.month,
        day(2026, 11, 1),
        on: before,
      );
      expect(november.periods.single.state, CheckPeriodState.future);
    });

    test('during it', () {
      final during = day(2026, 11, 10);
      final s = summaryOf(once, CheckScale.week, during, on: during);
      expect(s.periods.single.start, day(2026, 11, 1));
      expect(s.periods.single.running, isTrue);
      expect(s.streak, 0, reason: 'no streak (FE)');
      expect(s.tally, isNotNull);
    });

    test('after it: its result on every later timeframe, nothing listed', () {
      final s = summaryOf(once, CheckScale.month, today);
      expect(s.periods, isEmpty);
      expect(s.focus!.start, day(2026, 11, 1));
      expect(s.focus!.end, day(2026, 11, 20));
      expect(s.focus!.state, CheckPeriodState.kept);
      expect(s.ended, isTrue);
      expect(s.until, day(2026, 11, 20));
      expect(s.tally, isNull);
      expect(s.streak, 0);
      final november = summaryOf(once, CheckScale.month, day(2026, 11, 1));
      expect(november.periods.single.rules.single.value, 20);
    });

    test('the period and the evidence only for its own days', () {
      final service = CalendarCheckReportService();
      expect(
        service.period(once, day(2026, 11, 5), input())!.start,
        day(2026, 11, 1),
      );
      expect(service.period(once, day(2026, 11, 25), input()), isNull);
      expect(service.evidence(once, day(2026, 10, 30), input()), isNull);
      expect(service.evidence(once, day(2026, 11, 20), input()), isNotNull);
    });

    test('its history is its one period, with no streak', () {
      final history = CalendarCheckReportService().history(once, input());
      expect(history.allYears, [2026]);
      expect(history.years.single.periods.single.start, day(2026, 11, 1));
      expect(history.streak, 0);
      expect(history.shareKept, isNull);
    });

    test('a left-out day kept from when it repeated is not read (FI)', () {
      final left = once.copyWith(excused: {day(2026, 11, 9)});
      final during = day(2026, 11, 10);
      final running = summaryOf(left, CheckScale.week, during, on: during);
      expect(running.periods.single.state, CheckPeriodState.open);
      expect(running.tally, isNotNull);

      final kept = summaryOf(left, CheckScale.month, today);
      expect(kept.focus!.state, CheckPeriodState.kept);
      final missed = summaryOf(
        left.copyWith(
          rules: [
            CheckRule(categoryIds: const {'gym'}, target: 100),
          ],
        ),
        CheckScale.month,
        today,
      );
      expect(missed.focus!.state, CheckPeriodState.missed);

      final history = CalendarCheckReportService().history(left, input());
      final period = history.years.single.periods.single;
      expect(period.state, CheckPeriodState.kept);
      expect(period.state, isNot(CheckPeriodState.excused));
    });
  });

  test("a calendar check's summary says no end", () {
    final s = summaryOf(
      check(startDay: day(2026, 10, 5)),
      CheckScale.week,
      today,
    );
    expect(s.until, isNull);
    expect(s.ended, isFalse);
    expect(s.tally, isNotNull);
  });
}
