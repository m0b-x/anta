import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/category_profiles.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/public_holidays.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_report_service.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/utils/calendar_report_builder.dart';

const EffectiveProfile _hours = EffectiveProfile(
  kind: CategoryKind.custom,
  area: LifeArea.other,
  primary: null,
  primaryFallback: null,
  secondary: [],
  marks: false,
  verb: null,
  customVerb: null,
  marksNew: false,
  assumeAbsentNew: false,
  countsHours: true,
  nominalMinutes: null,
  suggestedMinutes: null,
  target: null,
  targetPresets: [],
);

/// The service is where the pages and the notice planner will ask: the
/// risks are the timeframe's lists and counts, the history read a year at a
/// time, and a memo that must scan once and never answer stale.
void main() {
  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  final today = day(2026, 12, 3); // a Thursday

  final gym = CalendarEvent(
    id: 'gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: day(2026, 6, 1),
    rule: const WeeklyRecurrence(
      weekdays: {DateTime.monday, DateTime.wednesday, DateTime.friday},
    ),
    time: const EventTime(startMinute: 1080, durationMinutes: 60),
  );
  final walk = CalendarEvent(
    id: 'walk',
    title: 'Walk',
    categoryId: 'friends',
    startDate: day(2026, 11, 25),
    rule: const DailyRecurrence(),
    perOccurrenceDescriptions: true,
  );
  final events = List<CalendarEvent>.unmodifiable([gym, walk]);

  Set<DateTime> skipsFor(String id) => switch (id) {
    'gym' => {day(2026, 11, 11)},
    'walk' => {day(2026, 11, 28)},
    _ => const {},
  };
  Map<DateTime, String> descriptionsFor(String id) => id == 'walk'
      ? {
          day(2026, 11, 27): 'minutes: 10',
          day(2026, 12, 1): 'minutes: 30',
          day(2026, 12, 2): 'walked',
        }
      : const {};
  bool isMissed(CalendarEvent _, DateTime _) => false;

  CheckReportInput input({
    DateTime? on,
    List<CalendarEvent>? from,
    int occurrenceRevision = 0,
    int membershipRevision = 0,
    int presenceRevision = 0,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
    bool Function(CalendarEvent event, DateTime dayUtc)? missedBy,
  }) => CheckReportInput(
    events: from ?? events,
    today: on ?? today,
    weekStart: weekStart,
    occurrenceRevision: occurrenceRevision,
    membershipRevision: membershipRevision,
    presenceRevision: presenceRevision,
    isMissed: missedBy ?? isMissed,
    skipsFor: skipsFor,
    descriptionsFor: descriptionsFor,
  );

  CalendarCheck check(
    String id,
    TargetPeriod period,
    CheckRule rule, {
    bool enabled = true,
    CheckStart start = CheckStart.firstEvent,
    DateTime? startDay,
  }) => CalendarCheck(
    id: id,
    period: period,
    rules: [rule],
    start: start,
    startDay: startDay,
    enabled: enabled,
    createdAt: DateTime.utc(2026, 11, 1),
  );

  final weekly = check(
    'weekly',
    TargetPeriod.week,
    const CheckRule(categoryIds: {'gym'}, target: 3),
  );
  final daily = check(
    'daily',
    TargetPeriod.day,
    const CheckRule(categoryIds: {'friends'}),
  );
  final monthly = check(
    'monthly',
    TargetPeriod.month,
    const CheckRule(
      categoryIds: {'gym'},
      measure: CheckMeasure.minutes,
      target: 600,
    ),
  );
  final paused = weekly.copyWith(id: 'paused', enabled: false);
  final orphan = check(
    'orphan',
    TargetPeriod.week,
    const CheckRule(categoryIds: {'gone'}),
  );
  const minutesRule = CheckRule(
    categoryIds: {'friends'},
    measure: CheckMeasure.number,
    number: CheckNumber(key: 'minutes'),
    target: 60,
  );

  CheckTimeframe frame(CheckScale scale, DateTime d) =>
      CheckTimeframe.holding(scale, d, weekStart: DateTime.monday);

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
      const CalendarCategory(
        id: 'friends',
        name: 'Friends',
        colorValue: 0xFF3949AB,
        iconKey: 'event',
        sortOrder: 9,
        isBuiltIn: false,
      ),
    ]);
  });
  tearDown(() => CalendarCategories.updateCache(const []));

  group('summaries', () {
    test('the running week: one period, seven days, the month', () {
      final service = CalendarCheckReportService();
      final [w, d, m, p, o] = service.summaries(
        [weekly, daily, monthly, paused, orphan],
        frame(CheckScale.week, today),
        input(),
      );
      expect(w.periods, hasLength(1));
      expect(w.focus!.running, isTrue);
      expect(w.focus!.state, CheckPeriodState.open);
      expect(w.focus!.hint, CheckHint.onCourse);
      expect(w.focus!.rules.single.value, 2);
      expect(w.focus!.rules.single.planned, 1);
      expect(w.tally, CheckTally.open);
      expect(
        w.streak,
        2,
        reason: 'the week of 9 November missed its Wednesday',
      );
      expect(w.since, day(2026, 6, 1));

      expect(d.periods, hasLength(7));
      expect(d.periods.map((r) => r.state), [
        CheckPeriodState.kept,
        CheckPeriodState.kept,
        CheckPeriodState.kept,
        CheckPeriodState.kept, // today, secured
        CheckPeriodState.future,
        CheckPeriodState.future,
        CheckPeriodState.future,
      ]);
      expect(d.focus!.start, today);
      expect(d.tally, CheckTally.kept);
      expect(d.streak, 5, reason: 'the walk was cancelled on 28 November');

      expect(m.periods.single.start, day(2026, 12, 1));
      expect(m.focus!.rules.single.value, 60);

      expect(p.tally, isNull, reason: 'a paused check is not counted');
      expect(p.periods, hasLength(1));
      expect(o.block, CheckBlock.needsCategory);
      expect(o.periods, isEmpty);
      expect(o.tally, isNull);
    });

    test('a past month: the weeks by their Thursdays, the counting rule', () {
      final service = CalendarCheckReportService();
      final [w, d] = service.summaries(
        [weekly, daily],
        frame(CheckScale.month, day(2026, 11, 1)),
        input(),
      );
      expect(w.periods.map((r) => r.start), [
        day(2026, 11, 2),
        day(2026, 11, 9),
        day(2026, 11, 16),
        day(2026, 11, 23),
      ]);
      expect((w.kept, w.missed, w.open), (3, 1, 0));
      expect(w.tally, CheckTally.missed);
      expect(w.streak, 0, reason: 'read only while the timeframe holds today');
      expect(w.focus!.start, day(2026, 11, 23));
      expect(d.periods.first.start, day(2026, 11, 25), reason: 'its start');
      expect(d.missed, 1);
    });

    test('a year of weeks: the month shares', () {
      final service = CalendarCheckReportService();
      final [w] = service.summaries(
        [weekly],
        frame(CheckScale.year, today),
        input(),
      );
      final shares = w.monthShares!;
      expect(shares, hasLength(12));
      expect(shares[4].beforeStart, isTrue);
      expect(shares[5].beforeStart, isFalse);
      expect((shares[10].kept, shares[10].decided), (3, 4));
      expect(shares[11].running, isTrue);
      expect(shares[11].decided, 0);
      expect(w.periods.last.state, CheckPeriodState.future);
      expect(w.periods.where((r) => r.running), hasLength(1));
    });

    test('a first week in two months: the earlier one is before the start', () {
      // Monday 30 March 2026 to Sunday 5 April: its Thursday is in April, so
      // March holds none of the check's periods.
      final fromMarch = check(
        'march',
        TargetPeriod.week,
        const CheckRule(categoryIds: {'gym'}),
        start: CheckStart.date,
        startDay: day(2026, 3, 30),
      );
      final service = CalendarCheckReportService();
      final [w] = service.summaries(
        [fromMarch],
        frame(CheckScale.year, today),
        input(),
      );
      expect(w.since, day(2026, 3, 30));
      expect(w.periods.first.start, day(2026, 3, 30));
      final shares = w.monthShares!;
      expect(shares[2].beforeStart, isTrue, reason: 'March');
      expect((shares[2].kept, shares[2].decided), (0, 0));
      expect(shares[1].beforeStart, isTrue);
      expect(shares[3].beforeStart, isFalse, reason: 'April');
      expect(shares[3].decided, greaterThan(0));
    });

    test('one scan serves every check of a call, and the memo the next', () {
      final service = CalendarCheckReportService();
      final past = frame(CheckScale.week, day(2026, 11, 18));
      service.summaries([weekly, daily, paused], past, input());
      expect(service.scanCount, 1);
      service.summaries([weekly, daily, paused], past, input());
      expect(service.scanCount, 1);
    });

    test('the running week: one scan per span, one per streak year', () {
      final service = CalendarCheckReportService();
      final running = frame(CheckScale.week, today);
      final summaries = service.summaries(
        [weekly, daily, monthly],
        running,
        input(),
      );
      expect(summaries.map((s) => s.streak), everyElement(greaterThan(0)));
      // Five: the listed periods take two spans under the checks' union of
      // categories — this week (the weekly check's and the daily check's
      // seven days alike) and December (the monthly check's) — and each
      // streak walks back through 2026 alone, a history year sampled once
      // per period type under the same union.
      expect(service.scanCount, 5);
      service.summaries([weekly, daily, monthly], running, input());
      expect(service.scanCount, 5, reason: 'the memo answers the next');
    });
  });

  group('never stale', () {
    final past = frame(CheckScale.week, day(2026, 11, 18));

    test('a moved revision, another day or another list scans again', () {
      final service = CalendarCheckReportService();
      service.summaries([weekly], past, input());
      for (final moved in [
        input(occurrenceRevision: 1),
        input(membershipRevision: 1),
        input(presenceRevision: 1),
        input(on: day(2026, 12, 4)),
        input(from: List.of(events)),
        input(weekStart: CalendarWeekStart.sunday),
        input(missedBy: (_, _) => false),
      ]) {
        final before = service.scanCount;
        service.summaries([weekly], past, moved);
        expect(service.scanCount, before + 1);
      }
    });

    test('a holiday or a profile revision scans again', () {
      final service = CalendarCheckReportService();
      service.summaries([weekly], past, input());
      for (final republish in [
        PublicHolidays.resetCache,
        CategoryProfiles.resetCache,
      ]) {
        final before = service.scanCount;
        republish();
        service.summaries([weekly], past, input());
        expect(service.scanCount, before + 1);
      }
    });

    test('a catalogue change scans again', () {
      final service = CalendarCheckReportService();
      service.summaries([weekly], past, input());
      CalendarCategories.updateCache([
        ...CalendarCategories.all,
        const CalendarCategory(
          id: 'new',
          name: 'New',
          colorValue: 0xFF000000,
          iconKey: 'event',
          sortOrder: 10,
          isBuiltIn: false,
        ),
      ]);
      service.summaries([weekly], past, input());
      expect(service.scanCount, 2);
    });

    test('a changed check is judged again', () {
      final service = CalendarCheckReportService();
      final running = frame(CheckScale.week, today);
      expect(
        service.summaries([weekly], running, input()).single.focus!.state,
        CheckPeriodState.open,
      );
      final easier = weekly.copyWith(
        rules: const [
          CheckRule(categoryIds: {'gym'}, target: 2),
        ],
      );
      expect(
        service.summaries([easier], running, input()).single.focus!.state,
        CheckPeriodState.kept,
      );
    });
  });

  group('one period, as of any day', () {
    test('the running period then, the closed one now', () {
      final service = CalendarCheckReportService();
      final then = service.period(
        weekly,
        day(2026, 11, 11),
        input(on: day(2026, 11, 12)),
      )!;
      expect(then.running, isTrue);
      expect(then.state, CheckPeriodState.open);
      expect(then.rules.single.value, 1);
      final now = service.period(weekly, day(2026, 11, 11), input())!;
      expect(now.state, CheckPeriodState.missed);
      expect(now.running, isFalse);
    });

    test('nothing before the check began or for a blocked check', () {
      final service = CalendarCheckReportService();
      expect(service.period(weekly, day(2026, 5, 1), input()), isNull);
      expect(service.period(orphan, today, input()), isNull);
    });
  });

  group('history', () {
    test('one year, its best streak and share once whole', () {
      final service = CalendarCheckReportService();
      final history = service.history(weekly, input());
      expect(history.allYears, [2026]);
      expect(history.complete, isTrue);
      expect(history.years.single.periods.last.running, isTrue);
      expect(history.years.single.missed, 1);
      expect(history.streak, 2);
      expect(history.bestStreak, 23);
      expect(history.shareKept, 25 / 26);
    });

    test('by calendar years, the streak reading back only to its end', () {
      final service = CalendarCheckReportService();
      final early = check(
        'early',
        TargetPeriod.week,
        const CheckRule(categoryIds: {'gym'}, target: 3),
        start: CheckStart.date,
        startDay: day(2025, 12, 1),
      );
      final first = service.history(early, input(), years: 1);
      expect(first.allYears, [2026, 2025]);
      expect(first.years.map((y) => y.year), [2026]);
      expect(first.streak, 2);
      expect(first.bestStreak, isNull);
      expect(first.shareKept, isNull);
      expect(service.scanCount, 1);
      final whole = service.history(early, input());
      expect(whole.years.map((y) => y.year), [2026, 2025]);
      expect(whole.years.last.missed, 4);
      expect(whole.bestStreak, 23);
      expect(whole.shareKept, lessThan(1));
      expect(service.scanCount, 2, reason: '2026 came from the memo');
    });

    test('a blocked check has no history', () {
      final history = CalendarCheckReportService().history(orphan, input());
      expect(history.block, CheckBlock.needsCategory);
      expect(history.years, isEmpty);
    });
  });

  group('the running week is listed where today is (AS)', () {
    // A run every day since June 2025: every closed week holds seven, the
    // running week as many as it has had days.
    final run = CalendarEvent(
      id: 'run',
      title: 'Run',
      categoryId: 'gym',
      startDate: day(2025, 6, 2),
      rule: const DailyRecurrence(),
    );
    final runs = List<CalendarEvent>.unmodifiable([run]);
    CheckReportInput on(DateTime d, CalendarWeekStart weekStart) =>
        CheckReportInput(
          events: runs,
          today: d,
          weekStart: weekStart,
          isMissed: isMissed,
          skipsFor: (_) => const {},
          descriptionsFor: (_) => const {},
        );
    // Seven a week is open until the week's last day; one is secured on its
    // first. Both from July 2025, whose first week is whole under each week
    // start.
    final open = check(
      'open',
      TargetPeriod.week,
      const CheckRule(categoryIds: {'gym'}, target: 7),
      start: CheckStart.date,
      startDay: day(2025, 7, 1),
    );
    final secured = check(
      'secured',
      TargetPeriod.week,
      const CheckRule(categoryIds: {'gym'}),
      start: CheckStart.date,
      startDay: day(2025, 7, 1),
    );
    CheckTimeframe holding(CheckScale s, DateTime d, CalendarWeekStart w) =>
        CheckTimeframe.holding(s, d, weekStart: w.weekday);

    // (A) The running week's middle day is in the next month — Monday 30
    // November 2026 under each week start — or the next year: Tuesday 30
    // December 2025 for a Monday start, Sunday 31 December 2028 for the
    // other two.
    for (final (weekStart, today, scale) in [
      for (final w in CalendarWeekStart.values)
        (w, day(2026, 11, 30), CheckScale.month),
      (CalendarWeekStart.monday, day(2025, 12, 30), CheckScale.year),
      (CalendarWeekStart.saturday, day(2028, 12, 31), CheckScale.year),
      (CalendarWeekStart.sunday, day(2028, 12, 31), CheckScale.year),
    ]) {
      test('A: ${scale.name}, ${weekStart.name}, $today: last, running', () {
        final service = CalendarCheckReportService();
        final weeks = CalendarCheckPeriods(
          TargetPeriod.week,
          weekStart: weekStart.weekday,
        );
        final running = weeks.startOf(today);
        final [o, s] = service.summaries(
          [open, secured],
          holding(scale, today, weekStart),
          on(today, weekStart),
        );
        expect(o.periods.last.start, running);
        expect(o.periods.last.running, isTrue);
        expect(o.focus, o.periods.last);
        expect(o.focus!.state, CheckPeriodState.open);
        expect(o.open, 1);
        expect(s.focus!.state, CheckPeriodState.kept);
        expect(
          s.streak,
          weeks.periodsBetween(s.since!, today).length,
          reason: 'every week kept, the running one first',
        );
        expect(o.streak, s.streak - 1, reason: 'the open week is passed over');
        if (scale == CheckScale.year) {
          final history = service.history(open, on(today, weekStart));
          expect(history.allYears.first, today.year);
          expect(history.years.first.periods.last.start, running);
          expect(history.years.first.periods.last.running, isTrue);
          expect(history.streak, o.streak);
        }
      });
    }

    // (B) Friday 1 January 2027: the running week's middle day is in
    // December under each week start.
    for (final weekStart in CalendarWeekStart.values) {
      test('B: ${weekStart.name}: first in January, out of December', () {
        final service = CalendarCheckReportService();
        final today = day(2027, 1, 1);
        final weeks = CalendarCheckPeriods(
          TargetPeriod.week,
          weekStart: weekStart.weekday,
        );
        final running = weeks.startOf(today);
        for (final scale in [CheckScale.month, CheckScale.year]) {
          final [o] = service.summaries(
            [open],
            holding(scale, today, weekStart),
            on(today, weekStart),
          );
          expect(o.periods.first.start, running, reason: scale.name);
          expect(o.focus, o.periods.first, reason: scale.name);
          expect(o.focus!.running, isTrue, reason: scale.name);
          // A Saturday week ends on Friday 1 January: its seventh run is
          // today's, and the week is kept on its last day.
          expect(
            (o.open, o.kept),
            weekStart == CalendarWeekStart.saturday ? (0, 1) : (1, 0),
            reason: scale.name,
          );
          final [before] = service.summaries(
            [open],
            holding(scale, day(2026, 12, 1), weekStart),
            on(today, weekStart),
          );
          expect(
            before.periods.map((p) => p.start),
            isNot(contains(running)),
            reason: scale.name,
          );
          expect(before.periods.last.state, CheckPeriodState.kept);
        }
        final history = service.history(open, on(today, weekStart));
        expect(history.allYears.first, 2027);
        expect(history.years.first.periods.single.start, running);
        expect(
          history.years[1].periods.map((p) => p.start),
          isNot(contains(running)),
        );
      });
    }

    test('month shares: the running week in today\'s month, never '
        'another year\'s', () {
      final service = CalendarCheckReportService();
      const monday = CalendarWeekStart.monday;
      // 30 December 2025: the running week 29 December – 4 January is
      // secured and counts in December, not in January.
      final [late2025] = service.summaries(
        [secured],
        holding(CheckScale.year, day(2025, 12, 30), monday),
        on(day(2025, 12, 30), monday),
      );
      final shares2025 = late2025.monthShares!;
      expect(
        (shares2025[11].kept, shares2025[11].decided),
        (5, 5),
        reason: 'the weeks of 1, 8, 15 and 22 December, and the running one',
      );
      expect(shares2025[0].decided, 0);
      expect(shares2025[0].beforeStart, isTrue);
      // 1 January 2027: the running week 28 December – 3 January counts in
      // January 2027, never in December 2027.
      final [early2027] = service.summaries(
        [secured],
        holding(CheckScale.year, day(2027, 1, 1), monday),
        on(day(2027, 1, 1), monday),
      );
      final shares2027 = early2027.monthShares!;
      expect((shares2027[0].kept, shares2027[0].decided), (1, 1));
      expect(shares2027[0].running, isTrue);
      expect(shares2027[11].decided, 0);
      // 2026 as a past year: December holds the weeks whose Thursday it
      // holds — four while the fifth runs, five once it has closed.
      int december(DateTime today) => service
          .summaries(
            [secured],
            holding(CheckScale.year, day(2026, 6, 1), monday),
            on(today, monday),
          )
          .single
          .monthShares![11]
          .decided;
      expect(december(day(2027, 1, 1)), 4);
      expect(december(day(2027, 1, 4)), 5);
    });

    test('month shares of a check whose first week is after today', () {
      final later = check(
        'later',
        TargetPeriod.week,
        const CheckRule(categoryIds: {'gym'}),
        start: CheckStart.date,
        startDay: day(2026, 12, 14),
      );
      final [w] = CalendarCheckReportService().summaries(
        [later],
        frame(CheckScale.year, today),
        input(),
      );
      final shares = w.monthShares!;
      expect(shares.take(11).every((m) => m.beforeStart), isTrue);
      final december = shares[11];
      expect(december.beforeStart, isFalse);
      expect(december.running, isTrue);
      expect(december.afterToday, isFalse);
      expect((december.kept, december.decided), (0, 0));
      expect(
        w.periods.map((p) => p.state),
        everyElement(CheckPeriodState.future),
      );
    });
  });

  group('the memo', () {
    final running = frame(CheckScale.week, today);

    test('checks of one period type share the spans, whatever their start', () {
      final service = CalendarCheckReportService();
      final twenty = [
        for (var i = 0; i < 20; i++)
          check(
            'w$i',
            TargetPeriod.week,
            const CheckRule(categoryIds: {'gym'}, target: 3),
            start: CheckStart.date,
            startDay: day(2026, 1, 5 + 7 * i),
          ),
      ];
      final year = frame(CheckScale.year, today);
      service.summaries(twenty, year, input());
      // The year's weeks, 29 December 2025 to 3 January 2027, are 371 days:
      // two pieces. Every streak ends in 2026 at the week of 9 November,
      // whose span to the running week is one piece more.
      expect(service.scanCount, 3);
      service.summaries(twenty, year, input());
      expect(service.scanCount, 3, reason: 'the memo answers all twenty');
    });

    test('a rename or a pause keeps the judged years', () {
      final service = CalendarCheckReportService();
      final first = service.history(weekly, input());
      final streak = service.summaries([weekly], running, input()).single;
      final scans = service.scanCount;
      for (final edited in [
        weekly.copyWith(name: 'Gym three times'),
        weekly.copyWith(enabled: false),
      ]) {
        final again = service.history(edited, input());
        expect(identical(again.years.single, first.years.single), isTrue);
        expect(again.streak, first.streak);
        expect(
          service.summaries([edited], running, input()).single.streak,
          streak.streak,
        );
        expect(service.scanCount, scans);
      }
    });

    test('a changed rule judges its years again', () {
      final service = CalendarCheckReportService();
      final first = service.history(weekly, input());
      final edited = weekly.copyWith(
        rules: [weekly.rules.single.copyWith(target: 2)],
      );
      final again = service.history(edited, input());
      expect(identical(again.years.single, first.years.single), isFalse);
      expect(weekly.judging, isNot(edited.judging));
      expect(weekly.judging, weekly.copyWith(name: 'Gym').judging);
    });

    test('one check\'s summary is the list\'s, without streaks', () {
      final service = CalendarCheckReportService();
      final listed = [weekly, daily, monthly];
      final whole = service.summaries(listed, running, input(), streaks: false);
      final scans = service.scanCount;
      expect([
        for (final check in listed)
          service.summary(check, running, input(), listed: listed),
      ], whole);
      expect(service.scanCount, scans, reason: 'the same samplings');
    });

    test('another data clears the memos; another today does not', () {
      final service = CalendarCheckReportService();
      final past = frame(CheckScale.week, day(2026, 11, 18));
      service.summaries([weekly], past, input());
      service.summaries([weekly], past, input(on: day(2026, 12, 4)));
      expect(service.scanCount, 2);
      service.summaries([weekly], past, input());
      expect(service.scanCount, 2, reason: 'today moved, nothing was cleared');
      service.summaries([weekly], past, input(occurrenceRevision: 1));
      service.summaries([weekly], past, input());
      expect(service.scanCount, 4, reason: 'a write cleared the old ones');
    });

    test('no streaks: no history span is read', () {
      final service = CalendarCheckReportService();
      final summaries = service.summaries(
        [weekly, daily, monthly],
        running,
        input(),
        streaks: false,
      );
      expect(summaries.map((s) => s.streak), everyElement(0));
      expect(service.scanCount, 2, reason: 'this week and December');
    });

    test('one check\'s streak is the summary\'s, from the shared scans', () {
      final listed = [weekly, daily, monthly, paused, orphan];
      final expected = CalendarCheckReportService()
          .summaries(listed, running, input())
          .map((s) => s.streak)
          .toList();
      expect(expected.take(3), everyElement(greaterThan(0)));
      final service = CalendarCheckReportService();
      service.summaries(listed, running, input(), streaks: false);
      expect(service.scanCount, 2);
      expect([
        for (final c in listed) service.streak(c, input(), listed: listed),
      ], expected);
      expect(
        service.scanCount,
        5,
        reason: 'a history year per period type, under the list\'s union',
      );
      service.summaries(listed, running, input());
      expect(service.scanCount, 5, reason: 'the summaries read the same');
    });
  });

  group('a streak a year at a time (AT)', () {
    // A run every day since 2020, but for 15 October 2025.
    final run = CalendarEvent(
      id: 'run',
      title: 'Run',
      categoryId: 'gym',
      startDate: day(2020, 1, 1),
      rule: const DailyRecurrence(),
    );
    final runs = List<CalendarEvent>.unmodifiable([run]);
    CheckReportInput runInput(Set<DateTime> Function(String) skips) =>
        CheckReportInput(
          events: runs,
          today: today,
          weekStart: CalendarWeekStart.monday,
          isMissed: isMissed,
          skipsFor: skips,
          descriptionsFor: (_) => const {},
        );
    Set<DateTime> skipped(String _) => {day(2025, 10, 15)};
    Set<DateTime> none(String _) => const {};
    final every = runInput(skipped);
    CheckStreakRead within(
      CalendarCheckReportService service,
      CalendarCheck c,
      int years, {
      CheckReportInput? on,
    }) => service.streakWithin(c, on ?? every, listed: [c], years: years);

    test('five kept years: one more year, one more scan, per read', () {
      // Every day kept: the check starts at the floor, 3 December 2021, and
      // its history is six calendar years.
      final noSkip = runInput(none);
      final daily = check(
        'daily-run',
        TargetPeriod.day,
        const CheckRule(categoryIds: {'gym'}),
      );
      final service = CalendarCheckReportService();
      final first = within(service, daily, 1, on: noSkip);
      expect(first, const CheckStreakRead(streak: 337, complete: false));
      expect(service.scanCount, 1, reason: '2026 to today alone');
      var last = first;
      for (var years = 2; years <= 6; years++) {
        final before = service.scanCount;
        final read = within(service, daily, years, on: noSkip);
        expect(service.scanCount, before + 1, reason: '$years years');
        expect(read.streak, greaterThan(last.streak));
        expect(read.complete, years == 6, reason: '$years years');
        last = read;
      }
      final scans = service.scanCount;
      expect(last.streak, service.streak(daily, noSkip, listed: [daily]));
      expect(last.streak, 1827, reason: 'five years back from today');
      expect(service.scanCount, scans);
      expect(within(service, daily, 0, on: noSkip), first);
    });

    test('a streak that ends in the running year is final at once', () {
      // The week of 9 November 2026 missed its Wednesday; 2025 is never
      // read.
      final early = check(
        'early',
        TargetPeriod.week,
        const CheckRule(categoryIds: {'gym'}, target: 3),
        start: CheckStart.date,
        startDay: day(2025, 12, 1),
      );
      final service = CalendarCheckReportService();
      expect(
        service.streakWithin(early, input(), listed: [early], years: 1),
        const CheckStreakRead(streak: 2, complete: true),
      );
      expect(service.scanCount, 1);
    });

    test('a check begun this year is final at once', () {
      final june = check(
        'june',
        TargetPeriod.day,
        const CheckRule(categoryIds: {'gym'}),
        start: CheckStart.date,
        startDay: day(2026, 6, 1),
      );
      expect(
        within(CalendarCheckReportService(), june, 1),
        const CheckStreakRead(streak: 186, complete: true),
        reason: '1 June to 3 December',
      );
    });

    test('a weekly streak across one year edge is final at two years', () {
      // Seven a week since 2024: the week of 13 October 2025 has six.
      final weekly7 = check(
        'weekly7',
        TargetPeriod.week,
        const CheckRule(categoryIds: {'gym'}, target: 7),
        start: CheckStart.date,
        startDay: day(2024, 1, 1),
      );
      final service = CalendarCheckReportService();
      expect(within(service, weekly7, 1).complete, isFalse);
      final two = within(service, weekly7, 2);
      expect(two.complete, isTrue);
      expect(service.scanCount, 2, reason: '2024 is never read');
      expect(two.streak, service.streak(weekly7, every, listed: [weekly7]));
      expect(service.scanCount, 2);
    });

    test('a blocked check: 0, final, nothing read', () {
      final service = CalendarCheckReportService();
      expect(
        within(service, orphan, 3),
        const CheckStreakRead(streak: 0, complete: true),
      );
      expect(service.scanCount, 0);
    });
  });

  group('a pattern that keeps running out (AW)', () {
    // A log every day since 1 October 2026: each day's text is one the
    // pattern runs out of budget on, and no two are alike.
    final log = CalendarEvent(
      id: 'log',
      title: 'Log',
      categoryId: 'friends',
      startDate: day(2026, 10, 1),
      rule: const DailyRecurrence(),
      perOccurrenceDescriptions: true,
    );
    final logged = List<CalendarEvent>.unmodifiable([gym, log]);
    final texts = {
      for (var i = 0; !day(2026, 10, 1 + i).isAfter(today); i++)
        day(2026, 10, 1 + i): '${'1' * 1000}$i',
    };
    final dear = CheckReportInput(
      events: logged,
      today: today,
      weekStart: CalendarWeekStart.monday,
      isMissed: isMissed,
      skipsFor: (_) => const {},
      descriptionsFor: (id) => id == 'log' ? texts : const {},
    );
    const number = CheckNumber(
      mode: CheckNumberMode.pattern,
      key: r'(\d).*x|(\d)',
    );
    const rule = CheckRule(
      categoryIds: {'friends'},
      measure: CheckMeasure.number,
      number: number,
      target: 5,
    );
    final byWeek = check('dear-week', TargetPeriod.week, rule);
    final byMonth = check('dear-month', TargetPeriod.month, rule);
    // At most 5: a week of texts with no value totals 0 and would read as
    // kept, nine weeks in a row.
    final capped = check(
      'dear-capped',
      TargetPeriod.week,
      const CheckRule(
        categoryIds: {'friends'},
        measure: CheckMeasure.number,
        number: number,
        comparison: CheckComparison.atMost,
        target: 5,
      ),
    );
    final running = frame(CheckScale.week, today);
    const limit = CheckMetrics.patternRanOutLimit;

    setUp(CheckNumberReader.resetForTesting);
    tearDown(CheckNumberReader.resetForTesting);

    test('spent during a read, its check is stopped in that same answer', () {
      final service = CalendarCheckReportService();
      final both = service.summaries([byWeek, weekly], running, dear);
      expect(both.first.block, CheckBlock.slowPattern);
      expect(both.first.periods, isEmpty);
      expect(both.last.block, isNull, reason: 'the other check is judged');
      expect(both.last.streak, greaterThan(0));
      expect(
        CheckNumberReader.computedForTesting,
        limit,
        reason: 'the limit-th text spent it, and none was scanned after',
      );
      final scans = service.scanCount;
      expect(service.summaries([byWeek, weekly], running, dear), both);
      expect(CheckNumberReader.computedForTesting, limit);
      expect(service.scanCount, scans);
    });

    test('fewer texts than the limit: judged, each without a value', () {
      // Counting from 23 November: eleven texts up to today.
      final few = check(
        'few',
        TargetPeriod.week,
        rule,
        start: CheckStart.date,
        startDay: day(2026, 11, 23),
      );
      final service = CalendarCheckReportService();
      final summary = service.summaries([few], running, dear).single;
      expect(summary.block, isNull);
      expect(
        summary.focus!.rules.single.value,
        0,
        reason: 'a total of texts that gave no value',
      );
      expect(CheckNumberReader.computedForTesting, 11);
      expect(CheckNumberReader.of(number).problem, isNull);
    });

    test('the page\'s two steps: judged without streaks, stopped by the '
        'streak read, which says so through the revision', () {
      final service = CalendarCheckReportService();
      List<CheckSummary> listed() =>
          service.summaries([capped], running, dear, streaks: false);
      expect(listed().single.block, isNull, reason: 'this week holds four');
      final revision = CheckNumberReader.spentRevision;
      expect(
        service.streakWithin(capped, dear, listed: [capped], years: 1),
        const CheckStreakRead(streak: 0, complete: true),
      );
      expect(CheckNumberReader.spentRevision, revision + 1);
      expect(listed().single.block, CheckBlock.slowPattern);
      expect(service.streak(capped, dear, listed: [capped]), 0);
    });

    test('the streak in one read: 0, never the weeks it had judged', () {
      final service = CalendarCheckReportService();
      expect(service.streak(capped, dear, listed: [capped]), 0);
      expect(CheckNumberReader.computedForTesting, limit);
    });

    test('forgiven, it is counted again from what was read, and nothing is '
        'scanned again', () {
      final service = CalendarCheckReportService();
      service.summaries([byWeek], running, dear);
      final computed = CheckNumberReader.computedForTesting;
      CheckNumberReader.of(number).forgive();
      expect(
        service.summaries([byWeek], running, dear).single.block,
        CheckBlock.slowPattern,
        reason: 'its years are read again, never taken from the memo',
      );
      expect(CheckNumberReader.computedForTesting, computed);
    });

    test('one period that holds the limit has no verdict', () {
      final service = CalendarCheckReportService();
      expect(service.period(byMonth, day(2026, 11, 15), dear), isNull);
      expect(CheckNumberReader.computedForTesting, limit);
    });

    test('nor any evidence', () {
      final service = CalendarCheckReportService();
      expect(service.evidence(byMonth, day(2026, 11, 15), dear), isNull);
      expect(CheckNumberReader.computedForTesting, limit);
    });

    test('its history is a stopped check\'s', () {
      final service = CalendarCheckReportService();
      final history = service.history(byWeek, dear);
      expect(history.block, CheckBlock.slowPattern);
      expect(history.years, isEmpty);
      expect(CheckNumberReader.computedForTesting, limit);
    });

    group('its preview (BA, AY)', () {
      // The two newest texts give a value; the pattern runs out on every
      // one before them.
      final mixed = {
        ...texts,
        day(2026, 12, 3): 'a 4',
        day(2026, 12, 2): 'a 5',
      };
      final input = CheckReportInput(
        events: logged,
        today: today,
        weekStart: CalendarWeekStart.monday,
        isMissed: isMissed,
        skipsFor: (_) => const {},
        descriptionsFor: (id) => id == 'log' ? mixed : const {},
      );

      test('counts every text it ran out on, gives them no row, and spends '
          'nothing', () {
        final revision = CheckNumberReader.spentRevision;
        final preview = CalendarCheckReportService().preview(
          rule,
          input,
          rows: 3,
        );
        expect(preview.rows.map((r) => (r.day, r.value)), [
          (day(2026, 12, 3), 4),
          (day(2026, 12, 2), 5),
        ]);
        expect(preview.found, 2);
        expect(preview.ranOut, mixed.length - 2);
        expect(preview.ranOut, greaterThan(limit));
        expect(CheckNumberReader.of(number).problem, isNull);
        expect(CheckNumberReader.spentRevision, revision);
      });

      test('reads a pattern spent this session like any other, and leaves '
          'it spent', () {
        final service = CalendarCheckReportService();
        expect(
          service.summaries([byWeek], running, dear).single.block,
          CheckBlock.slowPattern,
        );
        final revision = CheckNumberReader.spentRevision;
        final preview = service.preview(rule, input, rows: 3);
        expect(preview.found, 2);
        expect(preview.ranOut, mixed.length - 2);
        expect(
          CheckNumberReader.of(number).problem,
          CheckPatternProblem.ranOut,
        );
        expect(CheckNumberReader.spentRevision, revision);
      });

      test('a pattern the guard refuses reads no event', () {
        var reads = 0;
        final counting = CheckReportInput(
          events: logged,
          today: today,
          weekStart: CalendarWeekStart.monday,
          isMissed: isMissed,
          skipsFor: (_) {
            reads++;
            return const {};
          },
          descriptionsFor: (id) {
            reads++;
            return id == 'log' ? texts : const {};
          },
        );
        for (final key in ['', '(x', 'a{101}', 'a' * 201]) {
          final preview = CalendarCheckReportService().preview(
            CheckRule(
              categoryIds: const {'friends'},
              measure: CheckMeasure.number,
              number: CheckNumber(mode: CheckNumberMode.pattern, key: key),
            ),
            counting,
            rows: 3,
          );
          expect(preview, CheckPreview.empty, reason: key);
        }
        expect(reads, 0);
        CalendarCheckReportService().preview(rule, counting, rows: 3);
        expect(reads, greaterThan(0), reason: 'a pattern it reads does');
      });
    });

    group('forgiven through the service', () {
      test('a pattern spent this session reads again', () {
        final service = CalendarCheckReportService();
        expect(
          service.summaries([byWeek], running, dear).single.block,
          CheckBlock.slowPattern,
        );
        final revision = CheckNumberReader.spentRevision;
        service.forgive(number);
        expect(CheckNumberReader.of(number).problem, isNull);
        expect(CheckNumberReader.spentRevision, greaterThan(revision));
      });

      test('one it ran out on fewer times than the limit is left as it is', () {
        CheckNumberReader.of(number).read('${'1' * 1000}once');
        final revision = CheckNumberReader.spentRevision;
        CalendarCheckReportService().forgive(number);
        expect(
          CheckNumberReader.spentRevision,
          revision,
          reason: 'its one text still counts',
        );
      });

      test('a label is never put aside, and forgiving one does nothing', () {
        final revision = CheckNumberReader.spentRevision;
        CalendarCheckReportService().forgive(const CheckNumber(key: 'km'));
        expect(
          CheckNumberReader.of(const CheckNumber(key: 'km')).problem,
          null,
        );
        expect(CheckNumberReader.spentRevision, revision);
      });
    });

    test('forgiven between two reads of its history, it ends as a fresh '
        'session ends (AY)', () {
      // Ten texts it runs out on in December 2025 and ten up to today:
      // neither year alone reaches the limit, both together do.
      final split = CalendarEvent(
        id: 'split',
        title: 'Split',
        categoryId: 'friends',
        startDate: day(2025, 12, 15),
        rule: const DailyRecurrence(),
        perOccurrenceDescriptions: true,
      );
      final splitTexts = {
        for (var i = 0; i < 10; i++) day(2025, 12, 15 + i): '${'1' * 1000}a$i',
        for (var i = 0; i < 10; i++) day(2026, 11, 24 + i): '${'1' * 1000}b$i',
      };
      final input = CheckReportInput(
        events: List.unmodifiable([split]),
        today: today,
        weekStart: CalendarWeekStart.monday,
        isMissed: isMissed,
        skipsFor: (_) => const {},
        descriptionsFor: (id) => id == 'split' ? splitTexts : const {},
      );
      final session = CalendarCheckReportService();
      expect(session.history(byWeek, input, years: 1).block, isNull);
      CheckNumberReader.of(number).forgive();
      final read = session.history(byWeek, input);
      CheckNumberReader.resetForTesting();
      final fresh = CalendarCheckReportService().history(byWeek, input);
      expect(fresh.block, CheckBlock.slowPattern);
      expect(read.block, CheckBlock.slowPattern);
    });

    test('a check with no pattern keeps its judged years when the revision '
        'moves; a pattern check\'s are judged again (AY)', () {
      final patterned = check(
        'patterned',
        TargetPeriod.week,
        const CheckRule(
          categoryIds: {'friends'},
          measure: CheckMeasure.number,
          number: CheckNumber(
            mode: CheckNumberMode.pattern,
            key: r'minutes:\s*(\d+)',
          ),
          target: 30,
        ),
      );
      final service = CalendarCheckReportService();
      final shared = input();
      final plainBefore = service.history(weekly, shared);
      final patternBefore = service.history(patterned, shared);
      final revision = CheckNumberReader.spentRevision;
      expect(
        CheckNumberReader.of(number).read(texts.values.first).ranOut,
        isTrue,
      );
      CheckNumberReader.of(number).forgive();
      expect(CheckNumberReader.spentRevision, greaterThan(revision));
      final plainAfter = service.history(weekly, shared);
      final patternAfter = service.history(patterned, shared);
      expect(plainAfter.years, isNotEmpty);
      for (final (i, year) in plainAfter.years.indexed) {
        expect(identical(year, plainBefore.years[i]), isTrue, reason: '$i');
      }
      expect(patternAfter, patternBefore);
      expect(
        identical(patternAfter.years.first, patternBefore.years.first),
        isFalse,
      );
    });
  });

  group('read in slices (AZ)', () {
    // A note every other day since 15 November 2025, each its own number
    // of minutes: a pattern reads them well within its budget.
    final notes = CalendarEvent(
      id: 'notes',
      title: 'Notes',
      categoryId: 'gym',
      startDate: day(2025, 11, 15),
      rule: const DailyRecurrence(),
      perOccurrenceDescriptions: true,
    );
    final noteTexts = {
      for (var i = 0; !day(2025, 11, 15 + i).isAfter(today); i += 2)
        day(2025, 11, 15 + i): 'note $i: ${i % 40 + 1} min',
    };
    // The AW group's shape: a text the pattern runs out on, every day
    // since 1 October 2026.
    final dear = CalendarEvent(
      id: 'dear',
      title: 'Dear',
      categoryId: 'friends',
      startDate: day(2026, 10, 1),
      rule: const DailyRecurrence(),
      perOccurrenceDescriptions: true,
    );
    final dearTexts = {
      for (var i = 0; !day(2026, 10, 1 + i).isAfter(today); i++)
        day(2026, 10, 1 + i): '${'1' * 1000}$i',
    };
    final both = CheckReportInput(
      events: List.unmodifiable([notes, dear]),
      today: today,
      weekStart: CalendarWeekStart.monday,
      isMissed: isMissed,
      skipsFor: (_) => const {},
      descriptionsFor: (id) => switch (id) {
        'notes' => noteTexts,
        'dear' => dearTexts,
        _ => const {},
      },
    );
    CheckRule minutes(CheckNumber number, num target) => CheckRule(
      categoryIds: const {'gym'},
      measure: CheckMeasure.number,
      number: number,
      target: target,
    );
    const pattern = CheckNumber(
      mode: CheckNumberMode.pattern,
      key: r'(\d+)\s*min',
    );
    final byWeek = check('notes-week', TargetPeriod.week, minutes(pattern, 60));
    final byDay = check('notes-day', TargetPeriod.day, minutes(pattern, 10));
    final labelled = check(
      'notes-label',
      TargetPeriod.week,
      minutes(const CheckNumber(key: 'min'), 60),
    );
    const dearNumber = CheckNumber(
      mode: CheckNumberMode.pattern,
      key: r'(\d).*x|(\d)',
    );
    final dearCapped = check(
      'dear-capped',
      TargetPeriod.week,
      const CheckRule(
        categoryIds: {'friends'},
        measure: CheckMeasure.number,
        number: dearNumber,
        comparison: CheckComparison.atMost,
        target: 5,
      ),
    );
    final running = frame(CheckScale.week, today);
    const limit = CheckMetrics.patternRanOutLimit;

    setUp(CheckNumberReader.resetForTesting);
    tearDown(CheckNumberReader.resetForTesting);

    /// [read] advanced until whole, each slice over once it has scanned a
    /// text: the answer and the advances it took.
    (T, int) sliced<T>(T Function() read, {int? cacheSize}) {
      final run = CheckSlicedRead(read, cacheSize: cacheSize);
      for (var advances = 1; advances <= 1000; advances++) {
        if (run.advance(() => true)) return (run.answer, advances);
      }
      fail('the read never finished');
    }

    /// What a fresh session reads in one piece.
    T whole<T>(T Function(CalendarCheckReportService service) read) {
      CheckNumberReader.resetForTesting();
      return read(CalendarCheckReportService());
    }

    test('a history taken a text at a time is a fresh session\'s', () {
      final service = CalendarCheckReportService();
      final run = CheckSlicedRead(() => service.history(byWeek, both));
      expect(() => run.answer, throwsStateError);
      final (answer, advances) = sliced(() => service.history(byWeek, both));
      expect(advances, noteTexts.length);
      expect(answer.years, hasLength(2));
      expect(answer, whole((s) => s.history(byWeek, both)));
    });

    test('a preview taken a text at a time is the one-piece preview, ran-out '
        'texts and all', () {
      final service = CalendarCheckReportService();
      CheckPreview notesPreview(CalendarCheckReportService s) =>
          s.preview(minutes(pattern, 60), both, rows: 3);
      final (answer, advances) = sliced(() => notesPreview(service));
      expect(advances, greaterThan(1));
      expect(answer.found, greaterThan(3));
      expect(answer, whole(notesPreview));

      CheckPreview dearPreview(CalendarCheckReportService s) =>
          s.preview(dearCapped.rules.single, both, rows: 3);
      final (ranOut, _) = sliced(() => dearPreview(service));
      expect(ranOut.ranOut, dearTexts.length);
      expect(ranOut.rows, isEmpty);
      expect(ranOut, whole(dearPreview));
      expect(CheckNumberReader.of(dearNumber).problem, isNull);
    });

    test('a streak read within years, the same', () {
      final service = CalendarCheckReportService();
      CheckStreakRead read(CalendarCheckReportService s) =>
          s.streakWithin(byWeek, both, listed: [byWeek], years: 2);
      final (answer, advances) = sliced(() => read(service));
      expect(advances, greaterThan(1));
      expect(answer, whole(read));
    });

    test('summaries of two checks, the same', () {
      final service = CalendarCheckReportService();
      final month = frame(CheckScale.month, today);
      List<CheckSummary> read(CalendarCheckReportService s) =>
          s.summaries([byWeek, byDay], month, both);
      final (answer, advances) = sliced(() => read(service));
      expect(advances, greaterThan(1));
      expect(answer, whole(read));
    });

    test('one period, the same', () {
      final service = CalendarCheckReportService();
      CheckPeriodResult? read(CalendarCheckReportService s) =>
          s.period(byWeek, day(2026, 11, 15), both);
      final (answer, advances) = sliced(() => read(service));
      expect(advances, greaterThan(1));
      expect(answer, isNotNull);
      expect(answer, whole(read));
    });

    test('a label rule is sliced the same way', () {
      final service = CalendarCheckReportService();
      final (answer, advances) = sliced(() => service.history(labelled, both));
      expect(advances, noteTexts.length);
      expect(answer, whole((s) => s.history(labelled, both)));
    });

    test('no judged year is kept from a slice that left texts unread', () {
      final service = CalendarCheckReportService();
      final run = CheckSlicedRead(() => service.history(byWeek, both));
      expect(run.advance(() => true), isFalse);
      expect(run.done, isFalse);
      final plain = service.history(byWeek, both);
      expect(plain, whole((s) => s.history(byWeek, both)));
    });

    test('a pattern that runs out on every text is spent after sixteen '
        'scans spread over the advances (AW)', () {
      final service = CalendarCheckReportService();
      final (answer, advances) = sliced(
        () => service.history(dearCapped, both),
      );
      expect(answer.block, CheckBlock.slowPattern);
      expect(advances, limit);
      expect(CheckNumberReader.computedForTesting, limit);
    });

    test('a slice in which a pattern becomes spent around unread texts is '
        'not asked again', () {
      final service = CalendarCheckReportService();
      final reads = <int>[];
      CheckSlice<List<CheckSummary>>? last;
      for (var i = 0; i < limit; i++) {
        last = CheckNumberReader.slice(
          () => true,
          () => service.summaries([dearCapped, byWeek], running, both),
        );
        reads.add(last.reads);
      }
      expect(CheckNumberReader.of(dearNumber).problem, isNotNull);
      expect(last!.complete, isFalse, reason: 'the notes are left');
      expect(reads.last, reads[limit - 2], reason: 'one ask, not two');
    });

    test('a read larger than the reader remembers is finished in one piece '
        'by the advance that notices', () {
      final service = CalendarCheckReportService();
      final (answer, advances) = sliced(
        () => service.history(byWeek, both),
        cacheSize: 10,
      );
      expect(advances, 1);
      expect(CheckNumberReader.computedForTesting, noteTexts.length);
      expect(answer, whole((s) => s.history(byWeek, both)));
    });
  });

  test('evidence lists an occurrence whose text gave no number', () {
    final service = CalendarCheckReportService();
    final numbers = check('numbers', TargetPeriod.week, minutesRule);
    final evidence = service.evidence(numbers, today, input())!;
    final rows = evidence.rules.single.rows;
    expect(rows.map((r) => r.day), [
      for (var d = 30; d <= 36; d++) day(2026, 11, d),
    ]);
    final byDay = {for (final r in rows) r.day: r};
    expect(byDay[day(2026, 12, 1)]!.added, 30);
    expect(byDay[day(2026, 12, 2)]!.noValue, isTrue);
    expect(byDay[day(2026, 12, 2)]!.added, isNull);
    expect(byDay[day(2026, 12, 5)]!.planned, isTrue);
    expect(byDay[day(2026, 12, 5)]!.noValue, isFalse);
    expect(evidence.period.rules.single.value, 30);
  });

  test('the preview: the newest occurrences that give a value, and how many '
      'did', () {
    final service = CalendarCheckReportService();
    final preview = service.preview(minutesRule, input(), rows: 2);
    expect(preview.rows.map((r) => (r.day, r.value)), [
      (day(2026, 12, 1), 30),
      (day(2026, 11, 27), 10),
    ]);
    expect(preview.rows.first.title, 'Walk');
    expect(preview.found, 2);
    expect(preview.ranOut, 0);
    final one = service.preview(minutesRule, input(), rows: 1);
    expect(one.rows, hasLength(1));
    expect(one.found, 2, reason: 'the count goes past the rows shown');
  });

  test('the preview never reads a partner\'s occurrence, nor one still to '
      'come', () {
    final theirs = CalendarEvent(
      id: 'theirs',
      title: 'Theirs',
      categoryId: 'friends',
      startDate: day(2026, 11, 20),
      rule: const DailyRecurrence(),
      description: 'minutes: 99',
      fromPartner: true,
    );
    const everyCategory = CheckRule(
      measure: CheckMeasure.number,
      number: CheckNumber(key: 'minutes'),
    );
    final service = CalendarCheckReportService();
    final preview = service.preview(
      everyCategory,
      input(from: [...events, theirs]),
      rows: 3,
    );
    expect(preview.rows.map((r) => r.eventId), ['walk', 'walk']);
    expect(preview.found, 2);
    final before = service.preview(
      everyCategory,
      input(on: day(2026, 11, 30)),
      rows: 3,
    );
    expect(before.rows.map((r) => r.day), [day(2026, 11, 27)]);
    expect(before.found, 1);
  });

  group('parity with the Report, through the service\'s sampling', () {
    final lift = CalendarEvent(
      id: 'lift',
      title: 'Lift',
      categoryId: 'gym',
      startDate: day(2025, 6, 2),
      rule: const WeeklyRecurrence(
        weekdays: {
          DateTime.monday,
          DateTime.wednesday,
          DateTime.thursday,
          DateTime.friday,
        },
      ),
      tracksPresence: true,
      perOccurrenceDescriptions: true,
      time: const EventTime(startMinute: 1080, durationMinutes: 60),
    );
    final notes = CalendarEvent(
      id: 'notes',
      title: 'Notes',
      categoryId: 'friends',
      startDate: day(2025, 6, 2),
      rule: const DailyRecurrence(),
      description: '- [x] a\n- [x] b\n- [ ] c',
    );
    final both = List<CalendarEvent>.unmodifiable([lift, notes]);
    final missedDays = {day(2026, 11, 18), day(2026, 12, 2)};
    bool missedBy(CalendarEvent e, DateTime d) =>
        e.id == 'lift' && missedDays.contains(d);
    Map<DateTime, PresenceStatus> marksFor(String _) => const {};
    Map<DateTime, String> textsFor(String id) => id == 'lift'
        ? {
            day(2026, 11, 16): 'kg: 40\n- [x] a',
            day(2026, 11, 18): 'kg: 45\n- [x] b\n- [x] c',
            day(2026, 11, 20): 'kg: 50',
            day(2026, 11, 30): 'kg: 55\n- [x] d',
            day(2026, 12, 2): 'kg: 60',
            day(2026, 12, 3): 'kg: 70',
            day(2026, 12, 30): 'kg: 20',
            day(2026, 12, 31): 'kg: 25\n- [x] e',
          }
        : const {};
    EffectiveProfile profileOf(String _) => _hours;

    CheckReportInput inputOn(DateTime on) => CheckReportInput(
      events: both,
      today: on,
      weekStart: CalendarWeekStart.monday,
      isMissed: missedBy,
      marksFor: marksFor,
      skipsFor: (_) => const {},
      descriptionsFor: textsFor,
      profileOf: profileOf,
    );

    ReportSampling reportOf(DateTime start, Set<String> ids, DateTime on) =>
        CalendarReportService.sampling(
          ReportRequest(
            span: (
              start: start,
              end: DateTime.utc(start.year, start.month, start.day + 6),
            ),
            categoryIds: ids,
            events: both,
            today: on,
            weekStart: CalendarWeekStart.monday,
            isMissed: missedBy,
            marksFor: marksFor,
            skipsFor: (_) => const {},
            descriptionsFor: textsFor,
            profileOf: profileOf,
          ),
        );

    ReportTotals totalsOf(
      ReportSampling sampling,
      DateTime start,
      DateTime on,
    ) {
      final end = DateTime.utc(start.year, start.month, start.day + 6);
      return CalendarReportBuilder.foldTotals(
        counted: (start: start, end: end.isAfter(on) ? on : end),
        events: sampling.events,
        samples: sampling.samples,
        overrides: sampling.overrides,
        categoryOf: sampling.categoryOf,
        profiles: sampling.profiles,
      );
    }

    // The Report's own days: the distinct days of the samples it counts.
    int daysOf(ReportSampling sampling, DateTime on) => {
      for (final s in sampling.samples)
        if (!s.missed && !s.pending && !s.day.isAfter(on)) s.day,
    }.length;

    // Two checks under different categories, so the service samples their
    // union, and a third over the other category; four rules at most each.
    CalendarCheck weeklyOf(String id, Set<String> ids, List<CheckMeasure> m) =>
        CalendarCheck(
          id: id,
          period: TargetPeriod.week,
          rules: [
            for (final measure in m)
              CheckRule(
                categoryIds: ids,
                measure: measure,
                number: measure == CheckMeasure.number
                    ? const CheckNumber(key: 'kg')
                    : null,
              ),
          ],
          createdAt: DateTime.utc(2026),
        );
    final counts = weeklyOf(
      'counts',
      {'gym'},
      const [
        CheckMeasure.times,
        CheckMeasure.missed,
        CheckMeasure.tasks,
        CheckMeasure.minutes,
      ],
    );
    final values = weeklyOf(
      'values',
      {'gym'},
      const [CheckMeasure.days, CheckMeasure.number],
    );
    final shared = weeklyOf(
      'shared',
      {'friends'},
      const [CheckMeasure.times, CheckMeasure.tasks],
    );

    void expectParity(
      List<CheckSummary> summaries,
      DateTime start,
      DateTime on, {
      required num total,
    }) {
      CheckPeriodResult periodOf(CheckSummary s) =>
          s.periods.singleWhere((p) => p.start == start);
      final [c, v, sh] = [for (final s in summaries) periodOf(s).rules];
      final gym = reportOf(start, const {'gym'}, on);
      final gymTotals = totalsOf(gym, start, on);
      expect(c.map((r) => r.value), [
        gymTotals.kept,
        gymTotals.missed,
        gymTotals.tasksTicked,
        gymTotals.minutesKept,
      ]);
      expect(gymTotals.kept, greaterThan(0));
      expect(v[0].value, daysOf(gym, on));
      expect(v[1].value, total);
      final friends = reportOf(start, const {'friends'}, on);
      final friendsTotals = totalsOf(friends, start, on);
      expect(sh.map((r) => r.value), [
        friendsTotals.kept,
        friendsTotals.tasksTicked,
      ]);
      expect(sh[1].value, 2, reason: 'a shared description, once per period');
    }

    test('a closed week and the running one', () {
      final service = CalendarCheckReportService();
      final closedWeek = day(2026, 11, 16);
      expectParity(
        service.summaries(
          [counts, values, shared],
          frame(CheckScale.week, closedWeek),
          inputOn(today),
        ),
        closedWeek,
        today,
        total: 40 + 50,
      );
      final runningWeek = day(2026, 11, 30);
      final running = service.summaries(
        [counts, values, shared],
        frame(CheckScale.week, today),
        inputOn(today),
      );
      expectParity(running, runningWeek, today, total: 55);
      final number = running[1].focus!.rules[1];
      expect(number.planned, 70, reason: "today's pending text");
    });

    test('a span over 366 days, sampled in pieces', () {
      final service = CalendarCheckReportService();
      final after = day(2027, 1, 10);
      // The year's weeks run from 29 December 2025 to 3 January 2027, 371
      // days: two pieces, the first ending on 29 December 2026 — inside the
      // year's last week.
      final summaries = service.summaries(
        [counts, values, shared],
        frame(CheckScale.year, day(2026, 6, 1)),
        inputOn(after),
      );
      expect(service.scanCount, 2);
      final edge = day(2026, 12, 28);
      expectParity(summaries, edge, after, total: 20 + 25);
      final edgeWeek = [
        for (final s in summaries)
          s.periods.singleWhere((p) => p.start == edge),
      ];
      expect(edgeWeek[0].rules[0].value, 4, reason: 'Dec 28, 30, 31, Jan 1');
      expect(edgeWeek[2].rules[0].value, 7, reason: 'each day once');
    });
  });
}
