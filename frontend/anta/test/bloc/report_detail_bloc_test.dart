import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_report/calendar_report_bloc.dart';
import 'package:anta/bloc/calendar_report/report_detail_bloc.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/report_breakdown.dart';
import 'package:anta/models/report_detail.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_report_service.dart';
import 'package:anta/services/overview_view_service.dart';
import 'package:anta/services/settings_service.dart';

import '../database/support/db_test_support.dart';

/// A detail page's bloc (the details record's §5.6): its first state holds
/// the breakdown before any event runs, it follows the report bloc and
/// keeps its numbers through a refold, holds the visit's picks, and reads
/// the effective measure (D4).
void main() {
  late AppDatabase db;
  late SettingsService settings;
  late OverviewViewService views;
  late CalendarBloc calendar;
  late CalendarReportService service;
  late CalendarReportBloc report;

  /// What a fold waits on: nothing, or while a case holds it, [gate].
  Completer<void>? gate;

  final today = DateTime.utc(2026, 10, 30);

  /// Every day since January: Events in every month.
  final gym = CalendarEvent(
    id: 'gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 1, 1),
    rule: const DailyRecurrence(),
  );

  /// Tracked from October on: Attendance in October, none in September.
  final yoga = CalendarEvent(
    id: 'yoga',
    title: 'Yoga',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 10, 1),
    rule: const DailyRecurrence(),
    tracksPresence: true,
  );

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    OverviewViewService.reset();
    views = await OverviewViewService.forTesting(db);
    calendar = CalendarBloc(service: Completer<CalendarEventService>().future);
    service = CalendarReportService();
    gate = null;
    report = CalendarReportBloc(
      service: service,
      calendar: calendar,
      settings: settings,
      views: views,
      clock: () => DateTime(2026, 10, 30, 10),
      nextFrame: () => gate?.future ?? Future<void>.value(),
    );
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(
      CalendarPageLoaded(
        allEvents: [gym, yoga],
        focusedDay: today,
        selectedDay: today,
      ),
    );
    report.add(const ReportOpened());
    await pumpEventQueue();
    expect(report.state, isA<ReportReady>());
  });

  tearDown(() async {
    await report.close();
    await calendar.close();
    SettingsService.reset();
    OverviewViewService.reset();
    await db.close();
  });

  const all = ReportScopeAll();

  ReportDetailBloc detailOf(ReportDetailSubject subject) {
    final detail = ReportDetailBloc(report: report, subject: subject);
    addTearDown(detail.close);
    return detail;
  }

  test('the first state holds the breakdown with no event processed', () {
    final detail = detailOf(
      const ReportTimeDetail(all, measure: ReportBreakdownMeasure.hours),
    );
    final state = detail.state;
    expect(state.report, report.state);
    expect(state.breakdown, report.breakdown(scope: all));
    expect(state.breakdown!.buckets.first.start, DateTime.utc(2026, 10, 1));
    expect(state.measure, ReportBreakdownMeasure.hours);
    expect(state.unit, isNull);
  });

  test('a goal or a when subject asks for no breakdown', () {
    final before = service.breakdownCount;
    expect(detailOf(const ReportGoalDetail('gym')).state.breakdown, isNull);
    expect(detailOf(const ReportWhenDetail()).state.breakdown, isNull);
    expect(service.breakdownCount, before);
  });

  test('it follows a new report', () async {
    final detail = detailOf(const ReportTimeDetail(all));
    report.add(const ReportStepped(-1));
    await pumpEventQueue();
    final september = detail.state.breakdown!;
    expect(september.buckets.first.start, DateTime.utc(2026, 9, 1));
    expect(september.buckets, hasLength(30));
    expect(detail.state.report, report.state);
  });

  test('it keeps the breakdown through a refold, and dims', () async {
    final detail = detailOf(const ReportTimeDetail(all));
    final october = detail.state.breakdown;
    gate = Completer<void>();
    report.add(const ReportStepped(-1));
    await pumpEventQueue();
    expect(report.state, isA<ReportFolding>());
    expect(detail.state.breakdown, same(october));
    expect(detail.state.folding, isTrue);

    gate!.complete();
    await pumpEventQueue();
    expect(detail.state.folding, isFalse);
    expect(
      detail.state.breakdown!.buckets.first.start,
      DateTime.utc(2026, 9, 1),
    );
  });

  test('Show and By picks', () async {
    final detail = detailOf(const ReportTimeDetail(all));
    expect(detail.state.breakdown!.unit, ReportTrendUnit.day);

    detail.add(
      const ReportDetailMeasurePicked(ReportBreakdownMeasure.attendance),
    );
    await pumpEventQueue();
    expect(detail.state.measure, ReportBreakdownMeasure.attendance);
    expect(detail.state.effectiveMeasure, ReportBreakdownMeasure.attendance);

    detail.add(const ReportDetailUnitPicked(ReportTrendUnit.week));
    await pumpEventQueue();
    expect(detail.state.unit, ReportTrendUnit.week);
    expect(detail.state.breakdown!.unit, ReportTrendUnit.week);
    expect(
      detail.state.breakdown!.buckets.first.start,
      DateTime.utc(2026, 10, 1),
    );
    expect(detail.state.breakdown!.buckets[1].start, DateTime.utc(2026, 10, 5));

    // The pick holds across a step.
    report.add(const ReportStepped(-1));
    await pumpEventQueue();
    expect(detail.state.breakdown!.unit, ReportTrendUnit.week);
  });

  test('the effective measure falls back to Events and returns', () async {
    final detail = detailOf(
      const ReportTimeDetail(all, measure: ReportBreakdownMeasure.attendance),
    );
    expect(detail.state.effectiveMeasure, ReportBreakdownMeasure.attendance);

    report.add(const ReportStepped(-1));
    await pumpEventQueue();
    expect(detail.state.offers(ReportBreakdownMeasure.attendance), isFalse);
    expect(detail.state.effectiveMeasure, ReportBreakdownMeasure.events);
    expect(
      detail.state.measure,
      ReportBreakdownMeasure.attendance,
      reason: 'the asked measure is remembered',
    );

    report.add(const ReportStepped(1));
    await pumpEventQueue();
    expect(detail.state.effectiveMeasure, ReportBreakdownMeasure.attendance);
  });

  group('the effective measure falls back to one that has data', () {
    ReportDetailState stateOver(
      ReportBreakdownCell total, {
      ReportBreakdownMeasure measure = ReportBreakdownMeasure.events,
    }) => ReportDetailState(
      subject: const ReportTimeDetail(ReportScopeCategory('rent')),
      report: const ReportLoading(),
      breakdown: ReportBreakdown(
        scope: const ReportScopeCategory('rent'),
        unit: ReportTrendUnit.month,
        units: const {ReportTrendUnit.month},
        tense: ReportTense.past,
        buckets: const [],
        total: total,
        parts: const [],
        categoryIds: const ['rent'],
      ),
      measure: measure,
      unit: null,
    );

    ReportTotals totals({int minutes = 0, int tasks = 0}) => ReportTotals(
      occurrences: 0,
      kept: 0,
      missed: 0,
      attended: 0,
      tracked: 0,
      minutesKept: minutes,
      minutesAll: minutes,
      tasksTicked: 0,
      tasksTotal: tasks,
    );

    test('a money-only subject lands on Money, never a disabled Events', () {
      final state = stateOver(
        const ReportBreakdownCell(
          totals: ReportTotals.empty,
          spentCents: 120000,
        ),
      );
      expect(state.offers(ReportBreakdownMeasure.events), isFalse);
      expect(state.effectiveMeasure, ReportBreakdownMeasure.money);
    });

    test('the first in Events · Attendance · Hours · Tasks · Money order', () {
      final state = stateOver(
        ReportBreakdownCell(
          totals: totals(minutes: 90, tasks: 2),
          spentCents: 500,
        ),
        measure: ReportBreakdownMeasure.attendance,
      );
      expect(state.effectiveMeasure, ReportBreakdownMeasure.hours);
      expect(
        stateOver(
          ReportBreakdownCell(totals: totals(tasks: 2), spentCents: 500),
        ).effectiveMeasure,
        ReportBreakdownMeasure.tasks,
      );
    });

    test('with nothing anywhere no measure is offered and the asked one is '
        'kept for the empty page', () {
      final state = stateOver(
        const ReportBreakdownCell(totals: ReportTotals.empty),
        measure: ReportBreakdownMeasure.hours,
      );
      expect(ReportBreakdownMeasure.values.any(state.offers), isFalse);
      expect(state.effectiveMeasure, ReportBreakdownMeasure.hours);
    });
  });

  test(
    'a Ready heard again with the identical report asks no breakdown',
    () async {
      final detail = detailOf(const ReportTimeDetail(all));
      final breakdown = detail.state.breakdown;
      final asked = service.breakdownCount;
      detail.add(ReportDetailReportChanged(report.state));
      await pumpEventQueue();
      expect(service.breakdownCount, asked);
      expect(detail.state.breakdown, same(breakdown));
    },
  );

  test('a closed report bloc asks nothing again, without throwing', () async {
    await report.close();
    // Adding to a closed bloc throws: the guard returns first.
    expect(report.askAgain, returnsNormally);
  });

  test('a plan offers no Attendance', () async {
    final detail = detailOf(const ReportTimeDetail(all));
    report.add(const ReportStepped(1));
    await pumpEventQueue();
    expect(detail.state.breakdown!.tense, ReportTense.future);
    expect(detail.state.offers(ReportBreakdownMeasure.events), isTrue);
    expect(detail.state.offers(ReportBreakdownMeasure.attendance), isFalse);
  });

  test('closing cancels the subscription', () async {
    final detail = ReportDetailBloc(
      report: report,
      subject: const ReportTimeDetail(all),
    );
    final october = detail.state;
    await detail.close();
    report.add(const ReportStepped(-1));
    await pumpEventQueue();
    expect(detail.isClosed, isTrue);
    expect(detail.state, october);
  });
}
