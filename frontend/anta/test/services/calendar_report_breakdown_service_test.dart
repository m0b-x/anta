import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/category_profiles.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/event_skips.dart';
import 'package:anta/constants/occurrence_descriptions.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/date_range.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/overview_view.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/report_breakdown.dart';
import 'package:anta/services/calendar_report_service.dart';

/// A breakdown is folded from the input its report object was folded from
/// (the details record's D10), so the risks are cost — a detail that
/// re-scans or re-folds — and counting other days than the report on
/// screen once a revision has moved.
void main() {
  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  DateRange span(DateTime start, DateTime end) => (start: start, end: end);

  final today = day(2026, 10, 30);
  final june = span(day(2026, 6, 1), day(2026, 6, 30));
  final july = span(day(2026, 7, 1), day(2026, 7, 31));
  final august = span(day(2026, 8, 1), day(2026, 8, 31));
  final events = [
    CalendarEvent(
      id: 'd',
      title: 'd',
      categoryId: 'gym',
      startDate: day(2026, 1, 1),
      rule: const DailyRecurrence(),
      tracksPresence: true,
      time: const EventTime(startMinute: 18 * 60, durationMinutes: 60),
    ),
  ];

  ReportRequest asked(
    DateRange of, {
    DateRange? previous,
    ReportCompare compare = ReportCompare.previous,
    OverviewView? compareView,
  }) => ReportRequest(
    span: of,
    previousSpan: previous,
    events: events,
    today: today,
    weekStart: CalendarWeekStart.monday,
    compare: compare,
    compareView: compareView,
  );

  ReportRequest augustAsked() => asked(august, previous: july);

  void seedCategories() {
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
  }

  void profileGym({bool? countsHours}) => CategoryProfiles.updateCache({
    'gym': CategoryProfile(
      id: 'p-gym',
      categoryId: 'gym',
      kind: CategoryKind.workout,
      countsHours: countsHours,
    ),
  });

  setUp(seedCategories);

  tearDown(() {
    EventPresence.resetCache();
    EventSkips.resetCache();
    OccurrenceDescriptions.resetCache();
    CategoryProfiles.resetCache();
    CalendarCategories.updateCache(const []);
  });

  const all = ReportScopeAll();

  group('a breakdown of the report report() returned scans and folds '
      'nothing', () {
    ({int folds, int scans}) costsOf(CalendarReportService service) =>
        (folds: service.foldCount, scans: service.scanCount);

    test('an unprofiled calendar comparing with the previous period', () {
      final service = CalendarReportService();
      final report = service.report(augustAsked());
      final costs = costsOf(service);
      final breakdown = service.breakdown(report, scope: all)!;
      expect(costsOf(service), costs);
      expect(service.breakdownCount, 1);
      expect(breakdown.total.totals, report.totals);
    });

    test('a profiled calendar, whose report has a compared fold', () {
      profileGym();
      final service = CalendarReportService();
      final report = service.report(augustAsked());
      expect(service.foldCount, 2, reason: 'the report and its compared fold');
      final costs = costsOf(service);
      final breakdown = service.breakdown(report, scope: all)!;
      expect(costsOf(service), costs);
      expect(breakdown.total.totals, report.totals);
    });

    test('a saved view compared: the input is the returned report\'s', () {
      final service = CalendarReportService();
      final report = service.report(
        asked(
          august,
          previous: july,
          compare: ReportCompare.view,
          compareView: OverviewView(
            id: 'v',
            name: 'Life',
            period: const OverviewYearPeriod(2026),
            categoryIds: const {'gym'},
          ),
        ),
      );
      expect(report.compared, isNotNull);
      final costs = costsOf(service);
      final breakdown = service.breakdown(report, scope: all);
      expect(breakdown, isNotNull);
      expect(costsOf(service), costs);
      expect(breakdown!.total.totals, report.totals);
    });
  });

  test('a revision that moves after the report leaves its breakdown on the '
      'old input', () {
    final service = CalendarReportService();
    final report = service.report(augustAsked());
    expect(report.totals!.minutesKept, greaterThan(0));
    // A catalogue re-read and a profile that stops the gym's hours counting
    // both move what the window reads.
    seedCategories();
    profileGym(countsHours: false);
    final costs = (service.foldCount, service.scanCount);
    final breakdown = service.breakdown(report, scope: all)!;
    expect((service.foldCount, service.scanCount), costs);
    expect(breakdown.total.totals, report.totals);
    // What a fresh report would count now, so the old numbers are not an
    // accident of nothing having changed.
    expect(service.report(augustAsked()).totals!.minutesKept, 0);
  });

  test('a report this service did not return answers null', () {
    final service = CalendarReportService();
    final report = CalendarReport(
      span: august,
      today: today,
      tense: ReportTense.past,
      countedTo: august.end,
      events: const {},
      tiles: const [],
      skippedDays: 0,
      aheadCount: 0,
      categories: const [],
      missed: const [],
      ahead: const [],
    );
    expect(service.breakdown(report, scope: all), isNull);
    expect(service.breakdownCount, 0);
  });

  test('after clear a report from before it answers null', () {
    final service = CalendarReportService();
    final report = service.report(augustAsked());
    expect(service.breakdown(report, scope: all), isNotNull);
    service.clear();
    expect(service.breakdown(report, scope: all), isNull);
    expect(
      service.breakdown(service.report(augustAsked()), scope: all),
      isNotNull,
    );
  });

  test('the memo: the same scope and unit hit, a null unit and the default '
      'one share an entry, another scope or unit misses', () {
    final service = CalendarReportService();
    final report = service.report(augustAsked());
    final first = service.breakdown(
      report,
      scope: all,
      unit: ReportTrendUnit.day,
    );
    final second = service.breakdown(
      report,
      scope: all,
      unit: ReportTrendUnit.day,
    );
    expect(identical(first, second), isTrue);
    expect(service.breakdownCount, 1);
    final unasked = service.breakdown(report, scope: all);
    expect(identical(first, unasked), isTrue, reason: 'August reads days');
    // A month is not offered within one month: it reads the default too.
    service.breakdown(report, scope: all, unit: ReportTrendUnit.month);
    expect(service.breakdownCount, 1);
    service.breakdown(report, scope: all, unit: ReportTrendUnit.week);
    expect(service.breakdownCount, 2);
    service.breakdown(report, scope: const ReportScopeCategory('gym'));
    expect(service.breakdownCount, 3);
  });

  test('a report evicted from the memo but still held still answers', () {
    final service = CalendarReportService(memoFolds: 2);
    final first = service.report(asked(june));
    service.report(asked(july));
    service.report(augustAsked());
    final folds = service.foldCount;
    service.report(asked(june));
    expect(service.foldCount, folds + 1, reason: 'June left the memo');
    final costs = (service.foldCount, service.scanCount);
    final breakdown = service.breakdown(first, scope: all)!;
    expect((service.foldCount, service.scanCount), costs);
    expect(breakdown.total.totals, first.totals);
  });
}
