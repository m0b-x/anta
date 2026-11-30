import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_report/calendar_report_bloc.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/report_breakdown.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_report_service.dart';
import 'package:anta/services/overview_view_service.dart';
import 'package:anta/services/settings_service.dart';

import '../database/support/db_test_support.dart';

/// The real service, with switches that make a fold or a breakdown throw.
class _ReportService extends CalendarReportService {
  bool failReport = false;
  bool failBreakdown = false;

  @override
  CalendarReport report(ReportRequest request) {
    if (failReport) throw StateError('fold');
    return super.report(request);
  }

  @override
  ReportBreakdown? breakdown(
    CalendarReport report, {
    required ReportScope scope,
    ReportTrendUnit? unit,
  }) {
    if (failBreakdown) throw StateError('breakdown');
    return super.breakdown(report, scope: scope, unit: unit);
  }
}

/// The report bloc's breakdown is a query over the report it last folded
/// (the details record's §5.6): what it answers before a fold, which unit it
/// reads, that it costs no fold, and that it follows the report on screen.
void main() {
  late AppDatabase db;
  late SettingsService settings;
  late OverviewViewService views;
  late CalendarBloc calendar;
  late _ReportService service;
  late CalendarReportBloc bloc;

  final today = DateTime.utc(2026, 10, 30);
  final gym = CalendarEvent(
    id: 'gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 1, 1),
    rule: const DailyRecurrence(),
  );
  final loaded = CalendarPageLoaded(
    allEvents: [gym],
    focusedDay: today,
    selectedDay: today,
  );

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    OverviewViewService.reset();
    views = await OverviewViewService.forTesting(db);
    calendar = CalendarBloc(service: Completer<CalendarEventService>().future);
    service = _ReportService();
    bloc = CalendarReportBloc(
      service: service,
      calendar: calendar,
      settings: settings,
      views: views,
      clock: () => DateTime(2026, 10, 30, 10),
      // No binding here: a fold waits on nothing but the event queue.
      nextFrame: () async {},
    );
  });

  tearDown(() async {
    await bloc.close();
    await calendar.close();
    SettingsService.reset();
    OverviewViewService.reset();
    await db.close();
  });

  Future<void> openReady() async {
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(loaded);
    bloc.add(const ReportOpened());
    await pumpEventQueue();
    expect(bloc.state, isA<ReportReady>());
  }

  const all = ReportScopeAll();

  test('answers null before the first fold', () async {
    expect(bloc.breakdown(scope: all), isNull);
    bloc.add(const ReportOpened());
    await pumpEventQueue();
    expect(bloc.state, isA<ReportLoading>());
    expect(bloc.breakdown(scope: all), isNull);
  });

  test(
    'reads the chart\'s unit by default, over the report on screen',
    () async {
      await openReady();
      final report = (bloc.state as ReportReady).report;
      final breakdown = bloc.breakdown(scope: all)!;
      expect(breakdown.unit, ReportTrendUnit.day);
      expect(breakdown.units, {ReportTrendUnit.day, ReportTrendUnit.week});
      expect(breakdown.buckets.first.start, DateTime.utc(2026, 10, 1));
      expect(breakdown.buckets, hasLength(31));
      expect(breakdown.total.totals, report.totals);
    },
  );

  test(
    'honours a unit the span offers and falls back from one it does not',
    () async {
      await openReady();
      expect(
        bloc.breakdown(scope: all, unit: ReportTrendUnit.week)!.unit,
        ReportTrendUnit.week,
      );
      expect(
        bloc.breakdown(scope: all, unit: ReportTrendUnit.month)!.unit,
        ReportTrendUnit.day,
        reason: 'October touches one month',
      );
    },
  );

  test('follows a step to another period', () async {
    await openReady();
    bloc.add(const ReportStepped(-1));
    await pumpEventQueue();
    final september = bloc.breakdown(scope: all)!;
    expect(september.buckets.first.start, DateTime.utc(2026, 9, 1));
    expect(september.buckets, hasLength(30));
    expect(september.tense, ReportTense.past);
  });

  test('a breakdown that throws answers null and leaves the report', () async {
    await openReady();
    final before = bloc.state;
    service.failBreakdown = true;
    expect(bloc.breakdown(scope: all), isNull);
    expect(bloc.state, before);
  });

  test('a breakdown folds and scans nothing', () async {
    await openReady();
    final costs = (service.foldCount, service.scanCount);
    bloc.breakdown(scope: all);
    bloc.breakdown(scope: all, unit: ReportTrendUnit.week);
    bloc.breakdown(scope: const ReportScopeCategory('gym'));
    expect((service.foldCount, service.scanCount), costs);
    expect(service.breakdownCount, 3);
  });

  test('a fold that throws after a good one answers from the report on '
      'screen', () async {
    await openReady();
    final shown = (bloc.state as ReportReady).report;
    service.failReport = true;
    bloc.add(const ReportStepped(-1));
    await pumpEventQueue();
    expect((bloc.state as ReportReady).report, same(shown));
    final breakdown = bloc.breakdown(scope: all)!;
    expect(breakdown.buckets.first.start, DateTime.utc(2026, 10, 1));
    expect(breakdown.total.totals, shown.totals);
  });

  test('follows a resume that refolds', () async {
    await openReady();
    DateTime secondWeek() => bloc
        .breakdown(scope: all, unit: ReportTrendUnit.week)!
        .buckets[1]
        .start;
    expect(secondWeek(), DateTime.utc(2026, 10, 5), reason: 'Monday weeks');
    await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
    bloc.add(const ReportResumed());
    await pumpEventQueue();
    expect(secondWeek(), DateTime.utc(2026, 10, 4), reason: 'Sunday weeks');
  });
}
