import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_report/calendar_report_bloc.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_report_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/category_allowlist.dart';

import '../database/support/db_test_support.dart';

/// The real service, made to throw on demand: a fold that does not land.
class _FailingReportService extends CalendarReportService {
  Object? failWith;

  @override
  CalendarReport report(ReportRequest request) {
    final failure = failWith;
    if (failure != null) throw failure;
    return super.report(request);
  }
}

/// The report's side of a linked period
/// (`docs/calendar-linked-views-roadmap.md` §4.3, §4.8): the bloc tells its
/// follower every period it shows, as a move or an arrival, and adopts a
/// date another page moved when it opens or is revealed. The other page is a
/// second follower on the same clock. Stamps are only compared with each
/// other: the facade's counter is never reset in a process.
void main() {
  late AppDatabase db;
  late SettingsService settings;
  late CalendarBloc calendar;

  // A Friday.
  var now = DateTime(2026, 10, 30, 10);
  DateTime clock() => now;

  const report = CalendarViewPage.report;
  final calendarAndReport = CalendarViewLinks.of([
    CalendarViewLink(CalendarViewPage.calendar, report, period: true),
  ]);

  final gym = CalendarEvent(
    id: 'gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 1, 1),
    rule: const DailyRecurrence(),
  );
  final loaded = CalendarPageLoaded(
    allEvents: [gym],
    focusedDay: DateTime.utc(2026, 10, 30),
    selectedDay: DateTime.utc(2026, 10, 30),
  );

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    now = DateTime(2026, 10, 30, 10);
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    calendar = CalendarBloc(service: Completer<CalendarEventService>().future);
  });

  tearDown(() async {
    await calendar.close();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    await db.close();
  });

  CalendarReportBloc build([CalendarReportService? service]) =>
      CalendarReportBloc(
        service: service ?? CalendarReportService(),
        calendar: calendar,
        settings: settings,
        clock: clock,
        // No binding here: a fold waits on nothing but the event queue.
        nextFrame: () async {},
      );

  /// Opens [bloc] over the loaded calendar and waits for its first report.
  Future<List<ReportState>> open(
    CalendarReportBloc bloc, {
    ReportOpened opened = const ReportOpened(),
  }) async {
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(loaded);
    final states = <ReportState>[];
    bloc.stream.listen(states.add);
    bloc.add(opened);
    await pumpEventQueue();
    expect(bloc.state, isA<ReportReady>());
    return states;
  }

  /// The report page's own return: its route back in front.
  Future<void> reveal(CalendarReportBloc bloc) async {
    bloc.askAgain(revealed: true);
    await pumpEventQueue();
  }

  ReportReady ready(CalendarReportBloc bloc) => bloc.state as ReportReady;

  /// The Calendar, the other page of the group, already open and arrived.
  LinkedDateFollower grid() =>
      LinkedDateFollower(CalendarViewPage.calendar, clock: clock)
        ..arrive()
        ..shows(
          DateTime.utc(2026, 10, 1),
          DateTime.utc(2026, 10, 31),
          arrival: true,
        );

  void showMonth(LinkedDateFollower page, int year, int month) => page.shows(
    DateTime.utc(year, month, 1),
    DateTime.utc(year, month + 1, 0),
  );

  Future<void> storeLinks(CalendarViewLinks links) => db.userSettingsDao
      .setValue(SettingsKeys.calendarViewLinks, links.encode());

  Future<String?> storedPeriod() =>
      db.userSettingsDao.getValue(SettingsKeys.reportPeriod);

  test('No link stored: the report is as today; the facade is never moved '
      'through open, step, pick, Today and a return', () async {
    final epoch = CalendarLinks.epoch;
    final stamp = CalendarLinks.stampOf(report);
    final bloc = build();
    addTearDown(bloc.close);

    await open(bloc);
    bloc.add(const ReportStepped(1));
    await pumpEventQueue();
    expect(ready(bloc).period, const OverviewMonthPeriod(2026, 11));
    bloc.add(const ReportPeriodPicked(OverviewYearPeriod(2026)));
    await pumpEventQueue();
    bloc.add(const ReportStepped(1));
    await pumpEventQueue();
    expect(ready(bloc).period, const OverviewYearPeriod(2027));
    bloc.add(const ReportHomePressed());
    await pumpEventQueue();
    expect(ready(bloc).period, const OverviewYearPeriod(2026));
    await reveal(bloc);

    expect(CalendarLinks.epoch, epoch);
    expect(CalendarLinks.stampOf(report), stamp);
    expect(CalendarLinks.sharesPeriod(report), false);
  });

  test('A fresh page opens, nobody moved the date: its own stored default; '
      'nothing reported that moves the date', () async {
    await settings.setCalendarReportPeriod(
      const OverviewYearPeriod(2026),
      today: DateTime.utc(2026, 10, 30),
    );
    await storeLinks(calendarAndReport);
    final bloc = build();
    addTearDown(bloc.close);

    await open(bloc);

    expect(CalendarLinks.sharesPeriod(report), true);
    expect(ready(bloc).period, const OverviewYearPeriod(2026));
    expect(CalendarLinks.stampOf(report), 0);
    expect(grid().arrive(), const LinkedDateStay());
  });

  group('A fresh page opens after a move', () {
    test('It adopts; a stored loose period gives way to the unit holding '
        'the date — the month, the home kept, nothing persisted', () async {
      const last90 = OverviewRollingPeriod(OverviewRollingPreset.last90Days);
      await settings.setCalendarReportPeriod(
        last90,
        today: DateTime.utc(2026, 10, 30),
      );
      await settings.setCalendarViewLinks(calendarAndReport);
      final stored = await storedPeriod();
      showMonth(grid(), 2027, 3);
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);

      expect(ready(bloc).period, const OverviewMonthPeriod(2027, 3));
      expect(ready(bloc).home, last90);
      expect(await storedPeriod(), stored);
      expect(CalendarLinks.dateOf(report), DateTime.utc(2027, 3, 30));
    });

    test('a year shown adopts the year holding the date', () async {
      await settings.setCalendarReportPeriod(
        const OverviewYearPeriod(2026),
        today: DateTime.utc(2026, 10, 30),
      );
      await settings.setCalendarViewLinks(calendarAndReport);
      showMonth(grid(), 2027, 3);
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);

      expect(ready(bloc).period, const OverviewYearPeriod(2027));
      expect(ready(bloc).home, const OverviewYearPeriod(2026));
    });

    test('a week shown adopts the week holding the date', () async {
      final today = DateTime.utc(2026, 10, 30);
      const weekStart = CalendarAppearance();
      await settings.setCalendarReportPeriod(
        OverviewPeriod.thisWeek(today: today, weekStart: weekStart.weekStart),
        today: today,
      );
      await settings.setCalendarViewLinks(calendarAndReport);
      showMonth(grid(), 2027, 3);
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);

      expect(
        ready(bloc).period,
        OverviewPeriod.thisWeek(
          today: DateTime.utc(2027, 3, 30),
          weekStart: weekStart.weekStart,
        ),
      );
    });

    test('A date past CalendarBounds: the report shows it clamped and '
        'never writes the clamp back (D24)', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      other.shows(DateTime.utc(2101, 1, 1), DateTime.utc(2101, 12, 31));
      final stamp = CalendarLinks.stampOf(report);
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);

      expect(ready(bloc).period, const OverviewMonthPeriod(2100, 12));
      expect(CalendarLinks.dateOf(report), DateTime.utc(2101, 10, 30));
      expect(CalendarLinks.stampOf(report), stamp);
    });
  });

  group('Today pressed', () {
    test('Today pressed on one page: the date is none; every page of the '
        'group goes home, a loose home included', () async {
      const last90 = OverviewRollingPeriod(OverviewRollingPreset.last90Days);
      await settings.setCalendarReportPeriod(
        last90,
        today: DateTime.utc(2026, 10, 30),
      );
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      showMonth(other, 2027, 3);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      expect(other.arrive(), const LinkedDateStay());
      final stamp = CalendarLinks.stampOf(report);

      bloc.add(const ReportHomePressed());
      await pumpEventQueue();

      expect(ready(bloc).period, last90);
      expect(CalendarLinks.dateOf(report), isNull);
      expect(CalendarLinks.stampOf(report), isNot(stamp));
      expect(other.arrive(), const LinkedDateGoHome());
    });

    test('Today pressed on another page: the report goes home, a loose '
        'home included', () async {
      const last90 = OverviewRollingPeriod(OverviewRollingPreset.last90Days);
      await settings.setCalendarReportPeriod(
        last90,
        today: DateTime.utc(2026, 10, 30),
      );
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      showMonth(other, 2027, 3);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      expect(ready(bloc).period, const OverviewMonthPeriod(2027, 3));

      other.wentHome();
      await reveal(bloc);

      expect(ready(bloc).period, last90);
    });

    test('Today pressed where the page\'s home is a unit that does not hold '
        'today: still home for everybody; the home moves no date', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      bloc.add(const ReportPeriodPicked(OverviewMonthPeriod(2027, 1)));
      await pumpEventQueue();
      bloc.add(const ReportStepped(1));
      await pumpEventQueue();
      expect(CalendarLinks.dateOf(report), DateTime.utc(2027, 2, 28));

      bloc.add(const ReportHomePressed());
      await pumpEventQueue();

      expect(ready(bloc).period, const OverviewMonthPeriod(2027, 1));
      expect(CalendarLinks.dateOf(report), isNull);
      expect(other.arrive(), const LinkedDateGoHome());
    });
  });

  group('moves', () {
    test('A page steps back onto the unit holding today: the date is none; '
        'the others go home', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);

      bloc.add(const ReportStepped(1));
      await pumpEventQueue();
      expect(CalendarLinks.dateOf(report), DateTime.utc(2026, 11, 30));
      expect(other.arrive(), LinkedDateAdopt(DateTime.utc(2026, 11, 30)));

      bloc.add(const ReportStepped(-1));
      await pumpEventQueue();
      expect(ready(bloc).period, ready(bloc).home);
      expect(CalendarLinks.dateOf(report), isNull);
      expect(other.arrive(), const LinkedDateGoHome());
    });

    test('a step and a pick move the date by D21: the same day in another '
        'month, the same month and day in another year', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);

      bloc.add(const ReportPeriodPicked(OverviewMonthPeriod(2027, 2)));
      await pumpEventQueue();
      expect(CalendarLinks.dateOf(report), DateTime.utc(2027, 2, 28));

      bloc.add(const ReportPeriodPicked(OverviewYearPeriod(2026)));
      await pumpEventQueue();
      expect(CalendarLinks.dateOf(report), isNull);
      bloc.add(const ReportStepped(1));
      await pumpEventQueue();
      expect(ready(bloc).period, const OverviewYearPeriod(2027));
      expect(CalendarLinks.dateOf(report), DateTime.utc(2027, 10, 30));
    });

    test('a loose pick reports nothing (D8)', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);

      bloc.add(
        const ReportPeriodPicked(
          OverviewRollingPeriod(OverviewRollingPreset.last90Days),
        ),
      );
      await pumpEventQueue();
      bloc.add(
        ReportPeriodPicked(
          OverviewCustomPeriod(
            DateTime.utc(2027, 1, 3),
            DateTime.utc(2027, 1, 17),
          ),
        ),
      );
      await pumpEventQueue();

      expect(CalendarLinks.stampOf(report), 0);
    });

    test('a fold that throws on a step leaves the follower knowing the old '
        'period', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      final service = _FailingReportService();
      final bloc = build(service);
      addTearDown(bloc.close);
      await open(bloc);

      service.failWith = StateError('fold');
      bloc.add(const ReportStepped(1));
      await pumpEventQueue();
      expect(ready(bloc).period, const OverviewMonthPeriod(2026, 10));
      other.wentHome();
      final stamp = CalendarLinks.stampOf(report);

      service.failWith = null;
      bloc.add(const ReportStepped(1));
      await pumpEventQueue();

      expect(ready(bloc).period, const OverviewMonthPeriod(2026, 11));
      expect(CalendarLinks.dateOf(report), DateTime.utc(2026, 11, 30));
      expect(CalendarLinks.stampOf(report), isNot(stamp));
    });
  });

  group('arrivals', () {
    test('revealed after a move elsewhere: it adopts as a step — the home '
        'kept, nothing persisted', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      final stored = await storedPeriod();

      showMonth(other, 2027, 3);
      await reveal(bloc);

      expect(ready(bloc).period, const OverviewMonthPeriod(2027, 3));
      expect(ready(bloc).home, const OverviewMonthPeriod(2026, 10));
      expect(await storedPeriod(), stored);
      expect(ready(bloc).report.span, (
        start: DateTime.utc(2027, 3, 1),
        end: DateTime.utc(2027, 3, 31),
      ));
    });

    test('A page sits on its opening default and another route is pushed '
        'over it and popped: nothing is reported and nothing new '
        'emitted', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final bloc = build();
      addTearDown(bloc.close);
      final states = await open(bloc);
      final before = states.length;

      await reveal(bloc);

      expect(states.skip(before), isEmpty);
      expect(CalendarLinks.stampOf(report), 0);
    });

    test('askAgain() without revealed never adopts: a detail page reads the '
        'report it was opened over', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      showMonth(other, 2027, 3);

      bloc.askAgain();
      await pumpEventQueue();
      expect(ready(bloc).period, const OverviewMonthPeriod(2026, 10));

      await reveal(bloc);
      expect(ready(bloc).period, const OverviewMonthPeriod(2027, 3));
    });

    test('a look with a unit is a move and wins over a pending '
        'adoption (D25)', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      showMonth(other, 2027, 3);
      final bloc = build();
      addTearDown(bloc.close);

      await open(
        bloc,
        opened: const ReportOpened(
          look: (period: OverviewMonthPeriod(2026, 12), categoryIds: {}),
        ),
      );

      expect(ready(bloc).period, const OverviewMonthPeriod(2026, 12));
      expect(CalendarLinks.dateOf(report), DateTime.utc(2026, 12, 30));
      expect(other.arrive(), LinkedDateAdopt(DateTime.utc(2026, 12, 30)));

      showMonth(other, 2027, 5);
      bloc.add(
        const ReportLookArrived((
          period: OverviewMonthPeriod(2027, 1),
          categoryIds: {},
        )),
      );
      await pumpEventQueue();
      expect(ready(bloc).period, const OverviewMonthPeriod(2027, 1));
      expect(CalendarLinks.dateOf(report), DateTime.utc(2027, 1, 30));
      await reveal(bloc);
      expect(ready(bloc).period, const OverviewMonthPeriod(2027, 1));
    });

    test(
      'a digest\'s custom span is loose: it reports nothing (D25)',
      () async {
        await settings.setCalendarViewLinks(calendarAndReport);
        final bloc = build();
        addTearDown(bloc.close);
        await open(bloc);
        final span = OverviewCustomPeriod(
          DateTime.utc(2026, 10, 3),
          DateTime.utc(2026, 10, 17),
        );

        bloc.add(ReportLookArrived((period: span, categoryIds: const {})));
        await pumpEventQueue();

        expect(ready(bloc).period, span);
        expect(CalendarLinks.stampOf(report), 0);
      },
    );

    test('a look with no period adopts the date and keeps its '
        'categories (D26)', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final stored = await storedPeriod();
      showMonth(grid(), 2027, 3);
      final bloc = build();
      addTearDown(bloc.close);

      await open(
        bloc,
        opened: const ReportOpened(look: (period: null, categoryIds: {'gym'})),
      );

      expect(ready(bloc).period, const OverviewMonthPeriod(2027, 3));
      expect(ready(bloc).home, const OverviewMonthPeriod(2026, 10));
      expect(ready(bloc).categoryIds, CategoryAllowlist.forReport({'gym'}));
      expect(await storedPeriod(), stored);
    });

    test('a look with no period arriving on an open report adopts', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      showMonth(other, 2027, 3);

      bloc.add(const ReportLookArrived((period: null, categoryIds: {})));
      await pumpEventQueue();

      expect(ready(bloc).period, const OverviewMonthPeriod(2027, 3));
      expect(ready(bloc).home, const OverviewMonthPeriod(2026, 10));
    });
  });

  group('Midnight passes', () {
    test('"this" periods roll as now, and a roll moves no date', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      final stamp = CalendarLinks.stampOf(report);

      now = DateTime(2026, 11, 1, 9);
      await reveal(bloc);

      expect(ready(bloc).period, const OverviewMonthPeriod(2026, 11));
      expect(CalendarLinks.stampOf(report), stamp);
      expect(other.date, isNull);
      expect(other.arrive(), const LinkedDateStay());
    });

    test('a date of none follows the clock: a step after midnight keeps '
        'the new day\'s place', () async {
      await settings.setCalendarViewLinks(calendarAndReport);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);

      now = DateTime(2026, 11, 1, 9);
      await reveal(bloc);
      bloc.add(const ReportStepped(1));
      await pumpEventQueue();

      expect(CalendarLinks.dateOf(report), DateTime.utc(2026, 12, 1));
    });
  });

  group('the links change under the page', () {
    test('The links row changes under a page that is showing: it arrives '
        'again after its own read and says where it stands', () async {
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      bloc.add(const ReportStepped(1));
      await pumpEventQueue();
      expect(CalendarLinks.sharesPeriod(report), false);

      await storeLinks(calendarAndReport);
      final other = grid();
      await reveal(bloc);

      expect(CalendarLinks.sharesPeriod(report), true);
      expect(CalendarLinks.dateOf(report), DateTime.utc(2026, 11, 30));
      expect(other.arrive(), LinkedDateAdopt(DateTime.utc(2026, 11, 30)));
    });

    test('The links row changes under a page that is showing: it arrives '
        'again after its own read and adopts', () async {
      await storeLinks(calendarAndReport);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      final wider = calendarAndReport.withLink(
        CalendarViewLink(
          CalendarViewPage.overview,
          CalendarViewPage.checks,
          period: true,
        ),
      );
      // The Calendar read the new row first and moved the date.
      await storeLinks(wider);
      CalendarLinks.configure(wider);
      showMonth(grid(), 2027, 3);

      await reveal(bloc);

      expect(ready(bloc).period, const OverviewMonthPeriod(2027, 3));
    });

    test('A link is made while a page sits on another month: the first page '
        'revealed that the user had moved says where it stands and the '
        'others follow', () async {
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      bloc.add(const ReportStepped(1));
      await pumpEventQueue();
      bloc.add(const ReportStepped(1));
      await pumpEventQueue();

      await settings.setCalendarViewLinks(calendarAndReport);
      final other = grid();
      expect(other.arrive(), const LinkedDateStay());
      await reveal(bloc);

      expect(ready(bloc).period, const OverviewMonthPeriod(2026, 12));
      expect(CalendarLinks.dateOf(report), DateTime.utc(2026, 12, 30));
      expect(other.arrive(), LinkedDateAdopt(DateTime.utc(2026, 12, 30)));
    });
  });
}
