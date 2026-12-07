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
  }) => CheckReportInput(
    events: from ?? events,
    today: on ?? today,
    weekStart: CalendarWeekStart.monday,
    occurrenceRevision: occurrenceRevision,
    membershipRevision: membershipRevision,
    presenceRevision: presenceRevision,
    isMissed: isMissed,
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

    test('one scan serves every check of a call, and the memo the next', () {
      final service = CalendarCheckReportService();
      final past = frame(CheckScale.week, day(2026, 11, 18));
      service.summaries([weekly, daily, paused], past, input());
      expect(service.scanCount, 1);
      service.summaries([weekly, daily, paused], past, input());
      expect(service.scanCount, 1);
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
      ]) {
        final before = service.scanCount;
        service.summaries([weekly], past, moved);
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
}
