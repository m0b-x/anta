import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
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
      // per check under that check's own categories.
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

  test('the preview: the newest occurrences that give a value', () {
    final service = CalendarCheckReportService();
    final rows = service.preview(minutesRule, input(), rows: 2);
    expect(rows.map((r) => (r.day, r.value)), [
      (day(2026, 12, 1), 30),
      (day(2026, 11, 27), 10),
    ]);
    expect(rows.first.title, 'Walk');
    expect(service.preview(minutesRule, input(), rows: 1), hasLength(1));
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
