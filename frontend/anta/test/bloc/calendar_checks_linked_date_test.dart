import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/calendar_check_periods.dart';

import '../database/support/db_test_support.dart';

/// The real service, made to throw on demand: a fold that does not land.
class _FailingService extends CalendarCheckReportService {
  Object? failWith;

  @override
  CheckSummary summary(
    CalendarCheck check,
    CheckTimeframe timeframe,
    CheckReportInput input, {
    required List<CalendarCheck> listed,
  }) {
    final failure = failWith;
    if (failure != null) throw failure;
    return super.summary(check, timeframe, input, listed: listed);
  }
}

/// The Checks page's side of a linked period
/// (`docs/calendar-linked-views-roadmap.md` §4.3, §4.8): the bloc tells its
/// follower every timeframe it shows, as a move or an arrival, and adopts a
/// date another page moved when it opens or is revealed, clamped to what
/// Checks can show (D24). The other page is a second follower on the same
/// clock. Stamps are only compared with each other: the facade's counter is
/// never reset in a process.
void main() {
  late AppDatabase db;
  late SettingsService settings;
  late CalendarBloc calendar;

  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  // A Thursday.
  var now = DateTime(2026, 12, 3, 10);
  DateTime clock() => now;
  final today = day(2026, 12, 3);

  const checks = CalendarViewPage.checks;
  final calendarAndChecks = CalendarViewLinks.of([
    CalendarViewLink(CalendarViewPage.calendar, checks, period: true),
  ]);

  final gym = CalendarEvent(
    id: 'gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: day(2024, 1, 1),
    rule: const DailyRecurrence(),
  );
  final loaded = CalendarPageLoaded(
    allEvents: [gym],
    focusedDay: today,
    selectedDay: today,
  );
  final weekly = CalendarCheck(
    id: 'weekly',
    period: TargetPeriod.week,
    rules: const [CheckRule(target: 3)],
    sortOrder: 0,
    createdAt: day(2026, 1, 1),
  );

  CheckTimeframe week(DateTime d, {int weekStart = DateTime.monday}) =>
      CheckTimeframe.holding(CheckScale.week, d, weekStart: weekStart);
  CheckTimeframe month(DateTime d) =>
      CheckTimeframe.holding(CheckScale.month, d, weekStart: DateTime.monday);
  CheckTimeframe year(DateTime d) =>
      CheckTimeframe.holding(CheckScale.year, d, weekStart: DateTime.monday);
  final thisWeek = week(today);

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    now = DateTime(2026, 12, 3, 10);
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    CheckNumberReader.resetForTesting();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    calendar = CalendarBloc(service: Completer<CalendarEventService>().future);
    CalendarChecks.updateCache(List.unmodifiable([weekly]));
  });

  tearDown(() async {
    await calendar.close();
    CalendarChecks.resetCache();
    CheckNumberReader.resetForTesting();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    await db.close();
  });

  CalendarChecksBloc build([CalendarCheckReportService? service]) =>
      CalendarChecksBloc(
        service: service ?? CalendarCheckReportService(),
        calendar: calendar,
        settings: settings,
        clock: clock,
        // No binding here: a fold waits on nothing but the event queue.
        nextFrame: () async {},
        sliceClock: () => Duration.zero,
      );

  /// Opens [bloc] over the loaded calendar and waits for its list.
  Future<List<ChecksState>> open(CalendarChecksBloc bloc) async {
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(loaded);
    final states = <ChecksState>[];
    bloc.stream.listen(states.add);
    bloc.add(const ChecksOpened());
    await pumpEventQueue();
    expect(bloc.state, isA<ChecksReady>());
    return states;
  }

  /// The Checks page's own return: its route back in front.
  Future<void> reveal(CalendarChecksBloc bloc) async {
    bloc.askAgain(revealed: true);
    await pumpEventQueue();
  }

  Future<void> step(CalendarChecksBloc bloc, int direction) async {
    bloc.add(ChecksStepped(direction));
    await pumpEventQueue();
  }

  Future<void> pickScale(CalendarChecksBloc bloc, CheckScale scale) async {
    bloc.add(ChecksScalePicked(scale));
    await pumpEventQueue();
  }

  CheckTimeframe shown(CalendarChecksBloc bloc) =>
      (bloc.state as ChecksReady).timeframe;

  /// The Calendar, the other page of the group, already open and arrived.
  LinkedDateFollower grid() =>
      LinkedDateFollower(CalendarViewPage.calendar, clock: clock)
        ..arrive()
        ..shows(day(2026, 12, 1), day(2026, 12, 31), arrival: true);

  void showMonth(LinkedDateFollower page, int y, int m) =>
      page.shows(day(y, m, 1), day(y, m + 1, 0));

  Future<void> storeLinks(CalendarViewLinks links) => db.userSettingsDao
      .setValue(SettingsKeys.calendarViewLinks, links.encode());

  Future<String?> storedScale() =>
      db.userSettingsDao.getValue(SettingsKeys.checksScale);

  group('No link stored', () {
    test('Every page is as today; the facade is never moved through open, '
        'step, scale, Today and a return', () async {
      final epoch = CalendarLinks.epoch;
      final stamp = CalendarLinks.stampOf(checks);
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);
      expect(shown(bloc), thisWeek);
      await step(bloc, -1);
      expect(shown(bloc), week(day(2026, 11, 23)));
      // The earlier of the shown end and today, as before the links.
      await pickScale(bloc, CheckScale.month);
      expect(shown(bloc), month(day(2026, 11, 1)));
      expect(await storedScale(), 'month');
      bloc.add(const ChecksHomePressed());
      await pumpEventQueue();
      expect(shown(bloc), month(today));
      await reveal(bloc);

      expect(CalendarLinks.epoch, epoch);
      expect(CalendarLinks.stampOf(checks), stamp);
      expect(CalendarLinks.sharesPeriod(checks), false);
    });

    test('the Checks scale changes: the earlier of the shown end and today, '
        'as before the links', () async {
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      // The week of 28 September to 4 October 2026, nine weeks back.
      for (var i = 0; i < 9; i++) {
        await step(bloc, -1);
      }
      expect(shown(bloc), week(day(2026, 9, 28)));

      await pickScale(bloc, CheckScale.month);

      expect(shown(bloc), month(day(2026, 10, 1)));
    });
  });

  test('A fresh page opens, nobody moved the date: its own stored default; '
      'nothing reported that moves the date', () async {
    await settings.setCalendarChecksScale(CheckScale.month);
    await storeLinks(calendarAndChecks);
    final bloc = build();
    addTearDown(bloc.close);

    await open(bloc);

    expect(CalendarLinks.sharesPeriod(checks), true);
    expect(shown(bloc), month(today));
    expect(CalendarLinks.stampOf(checks), 0);
    expect(grid().arrive(), const LinkedDateStay());
  });

  group('A fresh page opens after a move', () {
    test('It adopts on its stored scale; Loading already titles the adopted '
        'timeframe; nothing persisted', () async {
      await settings.setCalendarChecksScale(CheckScale.month);
      await settings.setCalendarViewLinks(calendarAndChecks);
      showMonth(grid(), 2026, 9);
      final stamp = CalendarLinks.stampOf(checks);
      final scale = await storedScale();
      final bloc = build();
      addTearDown(bloc.close);

      final states = await open(bloc);

      expect(states.first, ChecksLoading(timeframe: month(day(2026, 9, 1))));
      expect(shown(bloc), month(day(2026, 9, 1)));
      expect(await storedScale(), scale);
      expect(CalendarLinks.dateOf(checks), day(2026, 9, 3));
      expect(CalendarLinks.stampOf(checks), stamp);
    });

    test('a week shown adopts the week holding the date', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      showMonth(grid(), 2026, 9);
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);

      expect(shown(bloc), week(day(2026, 9, 3)));
    });
  });

  group('Today pressed', () {
    test('Today pressed on one page: the date is none; every page of the '
        'group goes home', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      await step(bloc, -1);
      expect(other.arrive(), LinkedDateAdopt(day(2026, 11, 26)));
      final stamp = CalendarLinks.stampOf(checks);

      bloc.add(const ChecksHomePressed());
      await pumpEventQueue();

      expect(shown(bloc), thisWeek);
      expect(CalendarLinks.dateOf(checks), isNull);
      expect(CalendarLinks.stampOf(checks), isNot(stamp));
      expect(other.arrive(), const LinkedDateGoHome());
    });

    test('Today pressed on another page: Checks goes home', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      showMonth(other, 2026, 9);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      expect(shown(bloc), week(day(2026, 9, 3)));

      other.wentHome();
      await reveal(bloc);

      expect(shown(bloc), thisWeek);
    });
  });

  group('moves', () {
    test('A page steps back onto the unit holding today: the date is none; '
        'the others go home', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);

      // D21: the same weekday in another week.
      await step(bloc, -1);
      expect(CalendarLinks.dateOf(checks), day(2026, 11, 26));
      expect(other.arrive(), LinkedDateAdopt(day(2026, 11, 26)));

      await step(bloc, 1);
      expect(shown(bloc), thisWeek);
      expect(CalendarLinks.dateOf(checks), isNull);
      expect(other.arrive(), const LinkedDateGoHome());
    });

    test('a step on the year moves the date to the same month and day in '
        'another year (D21)', () async {
      await settings.setCalendarChecksScale(CheckScale.year);
      await settings.setCalendarViewLinks(calendarAndChecks);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);

      await step(bloc, -1);

      expect(shown(bloc), year(day(2025, 1, 1)));
      expect(CalendarLinks.dateOf(checks), day(2025, 12, 3));
    });

    test('a fold that fails after a step tells nothing: the group\'s date '
        'stays, and the next step that lands reports', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final service = _FailingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      await open(bloc);
      final stamp = CalendarLinks.stampOf(checks);

      service.failWith = StateError('fold');
      await step(bloc, -1);
      expect(shown(bloc), thisWeek);
      expect(CalendarLinks.dateOf(checks), isNull);
      expect(CalendarLinks.stampOf(checks), stamp);
      expect(other.arrive(), const LinkedDateStay());

      service.failWith = null;
      await step(bloc, -1);

      expect(shown(bloc), week(day(2026, 11, 23)));
      expect(CalendarLinks.dateOf(checks), day(2026, 11, 26));
      expect(other.arrive(), LinkedDateAdopt(day(2026, 11, 26)));
    });

    test('a fold that fails after Today tells nothing: the group\'s date and '
        'stamp stay, and the next Today that lands sends the group '
        'home', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final service = _FailingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      await open(bloc);
      await step(bloc, -1);
      expect(other.arrive(), LinkedDateAdopt(day(2026, 11, 26)));
      final stamp = CalendarLinks.stampOf(checks);

      service.failWith = StateError('fold');
      bloc.add(const ChecksHomePressed());
      await pumpEventQueue();
      expect(shown(bloc), week(day(2026, 11, 23)));
      expect(CalendarLinks.dateOf(checks), day(2026, 11, 26));
      expect(CalendarLinks.stampOf(checks), stamp);
      expect(other.arrive(), const LinkedDateStay());

      service.failWith = null;
      bloc.add(const ChecksHomePressed());
      await pumpEventQueue();

      expect(shown(bloc), thisWeek);
      expect(CalendarLinks.dateOf(checks), isNull);
      expect(CalendarLinks.stampOf(checks), isNot(stamp));
      expect(other.arrive(), const LinkedDateGoHome());
    });
  });

  group(
    'The Overview\'s mode, the Checks scale or the grid format changes',
    () {
      test('The new one shows the unit holding the date; the date '
          'stays', () async {
        await settings.setCalendarViewLinks(calendarAndChecks);
        final other = grid();
        final bloc = build();
        addTearDown(bloc.close);
        await open(bloc);
        // A Wednesday whose week ends in October.
        other.picked(day(2026, 9, 30));
        await reveal(bloc);
        expect(shown(bloc), week(day(2026, 9, 28)));
        final stamp = CalendarLinks.stampOf(checks);

        await pickScale(bloc, CheckScale.month);
        expect(shown(bloc), month(day(2026, 9, 1)));
        await pickScale(bloc, CheckScale.year);
        expect(shown(bloc), year(day(2026, 1, 1)));
        await pickScale(bloc, CheckScale.week);

        expect(shown(bloc), week(day(2026, 9, 28)));
        expect(CalendarLinks.dateOf(checks), day(2026, 9, 30));
        expect(CalendarLinks.stampOf(checks), stamp);
        expect(await storedScale(), 'week');
      });

      test('today\'s when it is none, not the shown week\'s', () async {
        await settings.setCalendarViewLinks(calendarAndChecks);
        final other = grid();
        final bloc = build();
        addTearDown(bloc.close);
        await open(bloc);
        await step(bloc, -1);
        await step(bloc, -1);
        expect(shown(bloc), week(day(2026, 11, 16)));
        // Today on the Calendar, while Checks sits on its November week.
        other.wentHome();
        final stamp = CalendarLinks.stampOf(checks);

        await pickScale(bloc, CheckScale.month);

        expect(shown(bloc), month(today));
        expect(CalendarLinks.dateOf(checks), isNull);
        expect(CalendarLinks.stampOf(checks), stamp);
      });
    },
  );

  group('arrivals', () {
    test('revealed after a move elsewhere: it adopts, nothing '
        'persisted', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      final scale = await storedScale();

      showMonth(other, 2026, 9);
      await reveal(bloc);

      expect(shown(bloc), week(day(2026, 9, 3)));
      expect(await storedScale(), scale);
    });

    test('A page sits on its opening default and another route is pushed '
        'over it and popped: nothing is reported and nothing new '
        'emitted', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final bloc = build();
      addTearDown(bloc.close);
      final states = await open(bloc);
      final before = states.length;

      await reveal(bloc);

      expect(states.skip(before), isEmpty);
      expect(CalendarLinks.stampOf(checks), 0);
    });

    test('askAgain() without revealed never adopts: a check\'s page and the '
        'editor ask for the list under them', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      showMonth(other, 2026, 9);

      bloc.askAgain();
      await pumpEventQueue();
      expect(shown(bloc), thisWeek);

      await reveal(bloc);
      expect(shown(bloc), week(day(2026, 9, 3)));
    });

    test('a reveal whose fold fails owes the adoption to the next '
        'reveal', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final service = _FailingService();
      final bloc = build(service);
      addTearDown(bloc.close);
      await open(bloc);
      showMonth(other, 2026, 9);
      final stamp = CalendarLinks.stampOf(checks);

      service.failWith = StateError('fold');
      await reveal(bloc);
      expect(shown(bloc), thisWeek);

      service.failWith = null;
      await reveal(bloc);

      expect(shown(bloc), week(day(2026, 9, 3)));
      expect(CalendarLinks.stampOf(checks), stamp);
      expect(CalendarLinks.dateOf(checks), day(2026, 9, 3));
    });
  });

  group('A date Checks cannot show (D24)', () {
    test('a date after today: the timeframe holding today, the clamp never '
        'written back, and a step back from there is a move', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      showMonth(other, 2027, 3);
      final stamp = CalendarLinks.stampOf(checks);
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);
      expect(shown(bloc), thisWeek);
      await pickScale(bloc, CheckScale.month);
      expect(shown(bloc), month(today));
      await pickScale(bloc, CheckScale.week);
      await reveal(bloc);
      expect(shown(bloc), thisWeek);
      expect(CalendarLinks.dateOf(checks), day(2027, 3, 3));
      expect(CalendarLinks.stampOf(checks), stamp);

      // 3 March 2027 is a Wednesday.
      await step(bloc, -1);
      expect(CalendarLinks.dateOf(checks), day(2026, 11, 25));
      expect(CalendarLinks.stampOf(checks), isNot(stamp));
      expect(other.arrive(), LinkedDateAdopt(day(2026, 11, 25)));

      // The date goes after today again while Checks sits on its November
      // week: a scale change shows today's month, the date's clamp, not the
      // month the shown week ends in.
      showMonth(other, 2027, 4);
      final moved = CalendarLinks.stampOf(checks);
      await pickScale(bloc, CheckScale.month);
      expect(shown(bloc), month(today));
      expect(CalendarLinks.dateOf(checks), day(2027, 4, 25));
      expect(CalendarLinks.stampOf(checks), moved);
    });

    test('a week start changed under a page clamped on today: the week '
        'holding today, the clamp never written back', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      showMonth(grid(), 2027, 3);
      final stamp = CalendarLinks.stampOf(checks);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      expect(shown(bloc), thisWeek);

      await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
      await reveal(bloc);

      expect(shown(bloc), week(today, weekStart: DateTime.sunday));
      expect(CalendarLinks.dateOf(checks), day(2027, 3, 3));
      expect(CalendarLinks.stampOf(checks), stamp);
    });

    test('a date before the history floor: the floor\'s timeframe, never '
        'written back', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      showMonth(grid(), 2020, 6);
      final stamp = CalendarLinks.stampOf(checks);
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);

      final floor = CalendarCheckPeriods.historyFloor(today);
      expect(shown(bloc), week(floor));
      expect((bloc.state as ChecksReady).canStepBack, isFalse);
      await pickScale(bloc, CheckScale.year);
      expect(shown(bloc), year(floor));
      expect(CalendarLinks.dateOf(checks), day(2020, 6, 3));
      expect(CalendarLinks.stampOf(checks), stamp);
    });
  });

  group('Midnight passes', () {
    test('"this" periods roll as now, and a roll moves no date', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      final stamp = CalendarLinks.stampOf(checks);

      now = DateTime(2026, 12, 7, 9);
      await reveal(bloc);

      expect(shown(bloc), week(day(2026, 12, 7)));
      expect(CalendarLinks.stampOf(checks), stamp);
      expect(other.date, isNull);
      expect(other.arrive(), const LinkedDateStay());
    });

    test('a date set and held: the timeframe holding it stays and Today is '
        'offered; no date moves', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      // The Tuesday of this week.
      other.picked(day(2026, 12, 1));
      await reveal(bloc);
      expect(shown(bloc), thisWeek);
      final stamp = CalendarLinks.stampOf(checks);

      now = DateTime(2026, 12, 7, 9);
      await reveal(bloc);

      expect(shown(bloc), thisWeek);
      expect((bloc.state as ChecksReady).isHome, isFalse);
      expect(CalendarLinks.stampOf(checks), stamp);
      expect(CalendarLinks.dateOf(checks), day(2026, 12, 1));
    });

    test('a date still ahead of today follows today', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      other.picked(day(2026, 12, 23));
      await reveal(bloc);
      expect(shown(bloc), thisWeek);
      final stamp = CalendarLinks.stampOf(checks);

      now = DateTime(2026, 12, 9, 9);
      await reveal(bloc);

      expect(shown(bloc), week(day(2026, 12, 9)));
      expect(CalendarLinks.stampOf(checks), stamp);
      expect(CalendarLinks.dateOf(checks), day(2026, 12, 23));
    });

    test('The day of a stored date arrives: the date is none from then on '
        'and the page rolls', () async {
      await settings.setCalendarChecksScale(CheckScale.month);
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      other.picked(day(2026, 12, 4));
      await reveal(bloc);
      final stamp = CalendarLinks.stampOf(checks);

      now = DateTime(2026, 12, 4, 9);
      await reveal(bloc);
      expect(CalendarLinks.dateOf(checks), isNull);
      now = DateTime(2027, 1, 2, 9);
      await reveal(bloc);

      expect(shown(bloc), month(day(2027, 1, 2)));
      expect(CalendarLinks.stampOf(checks), stamp);
    });
  });

  test('a week start changed under a linked page: the week holding the '
      'date, not the one holding the old week\'s middle day', () async {
    await settings.setCalendarViewLinks(calendarAndChecks);
    final other = grid();
    final bloc = build();
    addTearDown(bloc.close);
    await open(bloc);
    // A Sunday, the last day of its Monday week.
    other.picked(day(2026, 10, 4));
    await reveal(bloc);
    expect(shown(bloc), week(day(2026, 9, 28)));
    final stamp = CalendarLinks.stampOf(checks);

    await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
    await reveal(bloc);

    expect(shown(bloc), week(day(2026, 10, 4), weekStart: DateTime.sunday));
    expect(CalendarLinks.dateOf(checks), day(2026, 10, 4));
    expect(CalendarLinks.stampOf(checks), stamp);
  });

  group('the links change under the page', () {
    test('The links row changes under a page that is showing: it arrives '
        'again after its own read and says where it stands', () async {
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      await step(bloc, -1);
      expect(CalendarLinks.sharesPeriod(checks), false);

      await storeLinks(calendarAndChecks);
      final other = grid();
      await reveal(bloc);

      expect(CalendarLinks.sharesPeriod(checks), true);
      expect(CalendarLinks.dateOf(checks), day(2026, 11, 26));
      expect(other.arrive(), LinkedDateAdopt(day(2026, 11, 26)));
    });

    test('The links row changes under a page that is showing: it arrives '
        'again after its own read and adopts', () async {
      await storeLinks(calendarAndChecks);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      final wider = calendarAndChecks.withLink(
        CalendarViewLink(
          CalendarViewPage.overview,
          CalendarViewPage.report,
          period: true,
        ),
      );
      // The Calendar read the new row first and moved the date.
      await storeLinks(wider);
      CalendarLinks.configure(wider);
      showMonth(grid(), 2026, 9);

      await reveal(bloc);

      expect(shown(bloc), week(day(2026, 9, 3)));
    });

    test('A link is made while a page sits on another month: Checks, on a '
        'timeframe the user stepped to, says where it stands on its next '
        'reveal and the others follow', () async {
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      await pickScale(bloc, CheckScale.month);
      await step(bloc, -1);
      await step(bloc, -1);

      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      expect(other.arrive(), const LinkedDateStay());
      await reveal(bloc);

      expect(shown(bloc), month(day(2026, 10, 1)));
      expect(CalendarLinks.dateOf(checks), day(2026, 10, 3));
      expect(other.arrive(), LinkedDateAdopt(day(2026, 10, 3)));
    });

    test('A link is removed: the date is cleared and the page stays where it '
        'is', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      showMonth(other, 2026, 9);
      await reveal(bloc);
      expect(shown(bloc), week(day(2026, 9, 3)));

      await storeLinks(CalendarViewLinks.none);
      await reveal(bloc);

      expect(CalendarLinks.sharesPeriod(checks), false);
      expect(CalendarLinks.dateOf(checks), isNull);
      expect(shown(bloc), week(day(2026, 9, 3)));
    });

    test('Database switch, settings reset: nothing adopted, nothing '
        'thrown', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      showMonth(other, 2026, 9);

      CalendarLinks.resetConfiguration();
      await storeLinks(CalendarViewLinks.none);
      await reveal(bloc);
      await step(bloc, -1);

      expect(shown(bloc), week(day(2026, 11, 23)));
      expect(CalendarLinks.sharesPeriod(checks), false);
      expect(CalendarLinks.dateOf(checks), isNull);
    });

    test('a restore that changes the links and the week start places the '
        'week under the new links', () async {
      await settings.setCalendarViewLinks(calendarAndChecks);
      final other = grid();
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      // A Sunday, the last day of its Monday week.
      other.picked(day(2026, 10, 4));
      await reveal(bloc);
      expect(shown(bloc), week(day(2026, 9, 28)));

      await storeLinks(CalendarViewLinks.none);
      await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
      await reveal(bloc);

      // Unlinked, the week holding the old week's middle day: Thursday,
      // 1 October.
      expect(shown(bloc), week(day(2026, 10, 1), weekStart: DateTime.sunday));
      expect(CalendarLinks.sharesPeriod(checks), false);
    });
  });
}
