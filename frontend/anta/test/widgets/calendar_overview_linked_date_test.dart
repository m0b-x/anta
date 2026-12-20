import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/agenda_day_list_mode.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/overview_list_options.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/alert_keep_notice.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/overview_view_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/date_span_label.dart';
import 'package:anta/utils/event_agenda.dart';
import 'package:anta/widgets/agenda_period_nav.dart';

import '../database/support/db_test_support.dart';
import 'support/overview_robot.dart';

/// The overview as a linked page (`docs/calendar-linked-views-roadmap.md`
/// §4.3): what each mode reports, what it adopts when it opens or is
/// revealed, and that a step it takes to adopt is never reported back. The
/// Calendar's side is a bare [LinkedDateFollower], which is all a page is to
/// the shared date. Cases that §4.8 names carry its words.
void main() {
  late CalendarBloc bloc;
  late ImportExportBloc importExport;
  late AppDatabase db;
  late SettingsService settings;

  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  const overview = CalendarViewPage.overview;
  final en = lookupAppLocalizations(const Locale('en'));
  final today = EventAgenda.dateOnly(DateTime.now());
  final year = today.year;

  final linked = CalendarViewLinks.of([
    CalendarViewLink(CalendarViewPage.calendar, overview, period: true),
  ]);

  // Open-ended from this year's first day, so every day of it has an
  // occurrence to pick, and the year scroll ends next year (D28).
  final gymDaily = CalendarEvent(
    id: 'e1',
    title: 'Leg day',
    categoryId: 'gym',
    startDate: DateTime.utc(year, 1, 1),
    rule: const DailyRecurrence(),
  );

  // Two years back: the scroll starts there.
  final oldCheckup = CalendarEvent(
    id: 'e3',
    title: 'Old checkup',
    categoryId: 'other',
    startDate: DateTime.utc(year - 2, 6, 1),
    rule: const OneTimeRecurrence(),
  );

  const last90Days = OverviewRollingPeriod(OverviewRollingPreset.last90Days);
  const last12Months = OverviewRollingPeriod(
    OverviewRollingPreset.last12Months,
  );

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    await db.userSettingsDao.setValue(
      SettingsKeys.calendarOverviewShowHolidays,
      'false',
    );
    OverviewViewService.reset();
    await OverviewViewService.forTesting(db);
    final notes = NoteRepository(database: db);
    importExport = ImportExportBloc(
      service: ImportExportService(
        noteStorage: NoteStorageService(repository: notes),
        folderStorage: FolderStorageService(
          repository: FolderRepository(database: db),
        ),
        noteRepository: notes,
      ),
    );
    CalendarCategories.updateCache([
      for (final (index, seed) in CalendarCategories.builtInSeeds.indexed)
        CalendarCategory(
          id: seed.id,
          name: seed.kind.name,
          colorValue: seed.colorValue,
          iconKey: seed.iconKey,
          sortOrder: index,
          isBuiltIn: true,
        ),
    ]);
    bloc = CalendarBloc(service: Completer<CalendarEventService>().future);
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(
      CalendarPageLoaded(
        allEvents: [gymDaily, oldCheckup],
        focusedDay: today,
        selectedDay: today,
      ),
    );
  });

  tearDown(() async {
    await bloc.close();
    await importExport.close();
    AlertKeepNotice.instance.clearForTesting();
    CalendarCategories.updateCache(const []);
    SettingsService.reset();
    OverviewViewService.reset();
    CalendarLinks.resetConfiguration();
    await db.close();
  });

  Future<OverviewRobot> open(
    WidgetTester tester, {
    required AgendaDayListMode mode,
    OverviewPeriod? period,
    DateTime Function() clock = DateTime.now,
  }) async {
    final robot = OverviewRobot(tester);
    await robot.open(
      bloc: bloc,
      importExport: importExport,
      mode: mode,
      period: period,
      clock: clock,
    );
    await tester.pumpAndSettle();
    return robot;
  }

  /// The shared date's stamp, which moves with every move of it.
  int stamp() => CalendarLinks.stampOf(overview);

  DateTime? shared() => CalendarLinks.dateOf(overview);

  /// The period a later visit would open on: a step never writes it.
  Future<OverviewPeriod?> storedPeriod(WidgetTester tester) => tester.runAsync(
    () async => (await settings.getCalendarOverviewSettings()).period,
  );

  DateTime? navMonth(WidgetTester tester) =>
      tester.widget<AgendaPeriodNav>(find.byType(AgendaPeriodNav)).month;

  /// [date] moved into [y]'s year by D21: the same month and day, clamped.
  DateTime inYear(DateTime date, int y) {
    final last = DateTime.utc(y, date.month + 1, 0).day;
    return DateTime.utc(y, date.month, date.day > last ? last : date.day);
  }

  testWidgets('No link stored: nothing is reported and nothing adopted', (
    tester,
  ) async {
    final epoch = CalendarLinks.epoch;
    final robot = await open(tester, mode: AgendaDayListMode.year);

    await robot.next();
    expect(robot.navTitle, '${year + 1}');
    await robot.cover();
    await robot.uncover();
    expect(robot.currentMode, AgendaDayListMode.year);
    expect(robot.navTitle, '${year + 1}');

    // Month opens on the year shown, as it always has.
    await robot.selectMode(AgendaDayListMode.month);
    expect(navMonth(tester), DateTime.utc(year + 1, 1, 1));
    await robot.next();
    await robot.cover();
    await robot.uncover();
    expect(robot.currentMode, AgendaDayListMode.month);
    expect(navMonth(tester), DateTime.utc(year + 1, 2, 1));

    await robot.selectMode(AgendaDayListMode.list);
    expect(robot.periodValue, OverviewYearPeriod(year + 1).menuValue(en));
    await robot.cover();
    await robot.uncover();
    expect(robot.periodValue, OverviewYearPeriod(year + 1).menuValue(en));

    expect(CalendarLinks.sharesPeriod(overview), isFalse);
    expect(CalendarLinks.epoch, epoch);
    expect(shared(), isNull);
  });

  testWidgets('a page outside every period group adopts nothing: a date the '
      'Report and Checks share moves, and the Overview stays', (tester) async {
    await tester.runAsync(
      () => settings.setCalendarViewLinks(
        CalendarViewLinks.of([
          CalendarViewLink(
            CalendarViewPage.report,
            CalendarViewPage.checks,
            period: true,
          ),
        ]),
      ),
    );
    final reportSide = LinkedDateFollower(CalendarViewPage.report);
    final robot = await open(tester, mode: AgendaDayListMode.year);

    await robot.cover();
    final date = DateTime.utc(year - 1, 5, 20);
    reportSide.picked(date);
    final moved = CalendarLinks.stampOf(CalendarViewPage.report);
    await robot.uncover();

    expect(CalendarLinks.sharesPeriod(overview), isFalse);
    expect(robot.navTitle, '$year');
    await robot.selectMode(AgendaDayListMode.list);
    expect(robot.periodValue, OverviewYearPeriod(year).menuValue(en));

    // Nor does a step of its own reach the others' date.
    await robot.previous();
    expect(CalendarLinks.dateOf(CalendarViewPage.report), date);
    expect(CalendarLinks.stampOf(CalendarViewPage.report), moved);
    expect(shared(), isNull);
  });

  for (final through in [AgendaDayListMode.year, AgendaDayListMode.month]) {
    testWidgets('No link stored: ${through.name}\'s Today leaves the list on '
        'this year, as before', (tester) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: last90Days,
      );
      await robot.selectMode(through);
      await robot.previous();

      await robot.today();
      await robot.selectMode(AgendaDayListMode.list);

      expect(robot.periodValue, OverviewYearPeriod(year).menuValue(en));
      expect(robot.canJumpToToday, isTrue);
    });
  }

  testWidgets('No link stored: a list on Last 12 months opens Year on the '
      'span\'s first year, as before', (tester) async {
    final robot = await open(
      tester,
      mode: AgendaDayListMode.list,
      period: last12Months,
    );

    await robot.selectMode(AgendaDayListMode.year);

    final first = DateTime.utc(today.year, today.month, today.day - 364);
    expect(robot.navTitle, '${first.year}');
    await robot.selectMode(AgendaDayListMode.list);
    expect(robot.periodValue, last12Months.menuValue(en));
    expect(stamp(), 0);
  });

  testWidgets('A link that shares filters only: nothing is reported and '
      'nothing adopted', (tester) async {
    await tester.runAsync(
      () => settings.setCalendarViewLinks(
        CalendarViewLinks.of([
          CalendarViewLink(CalendarViewPage.calendar, overview, filters: true),
        ]),
      ),
    );
    final calendarSide = LinkedDateFollower(CalendarViewPage.calendar);
    final robot = await open(tester, mode: AgendaDayListMode.year);

    await robot.previous();
    expect(robot.navTitle, '${year - 1}');
    await robot.cover();
    calendarSide.picked(DateTime.utc(year + 1, 3, 3));
    await robot.uncover();

    expect(CalendarLinks.links.isEmpty, isFalse);
    expect(CalendarLinks.sharesPeriod(overview), isFalse);
    expect(robot.navTitle, '${year - 1}');
    expect(stamp(), 0);
    expect(shared(), isNull);
  });

  testWidgets('The links row changes under a page that is showing (a sync, a '
      'restore): the page arrives again after its own read and says where it '
      'stands', (tester) async {
    final robot = await open(tester, mode: AgendaDayListMode.year);
    await robot.previous();
    expect(robot.navTitle, '${year - 1}');

    await robot.cover();
    // Through the DAO, past the service's setter: nothing republishes.
    await tester.runAsync(
      () => db.userSettingsDao.setValue(
        SettingsKeys.calendarViewLinks,
        linked.encode(),
      ),
    );
    expect(CalendarLinks.sharesPeriod(overview), isFalse);
    await robot.uncover();

    expect(CalendarLinks.sharesPeriod(overview), isTrue);
    expect(robot.navTitle, '${year - 1}');
    expect(shared(), inYear(today, year - 1));
  });

  group('linked to the Calendar by its period', () {
    late LinkedDateFollower calendarSide;

    setUp(() async {
      await settings.setCalendarViewLinks(linked);
      calendarSide = LinkedDateFollower(CalendarViewPage.calendar);
    });

    testWidgets('A fresh page opens, nobody moved the date: its own stored '
        'default, nothing reported', (tester) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: last90Days,
      );

      expect(robot.periodValue, last90Days.menuValue(en));
      expect(stamp(), 0);

      // A page sits on its opening default and another route is pushed over
      // it and popped: nothing is reported.
      await robot.cover();
      await robot.uncover();
      expect(robot.periodValue, last90Days.menuValue(en));
      expect(stamp(), 0);
    });

    testWidgets('A page sits on its opening default and another route is '
        'pushed over it and popped: nothing is reported, in Year mode', (
      tester,
    ) async {
      final robot = await open(tester, mode: AgendaDayListMode.year);

      await robot.cover();
      await robot.uncover();

      expect(robot.navTitle, '$year');
      expect(stamp(), 0);
      expect(shared(), isNull);
    });

    testWidgets('A fresh page opens after a move: it adopts, and a stored '
        'loose period gives way to the unit holding the date — as a step', (
      tester,
    ) async {
      final date = DateTime.utc(year - 1, 5, 20);
      calendarSide.picked(date);
      final moved = stamp();

      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: last90Days,
      );

      expect(robot.periodValue, OverviewYearPeriod(year - 1).menuValue(en));
      // A step: the home stays, and nothing was written over it.
      expect(
        robot.navTodayTooltip,
        en.overviewPeriodHome(last90Days.menuValue(en)),
      );
      expect(await storedPeriod(tester), last90Days);
      // Adopting is never a report.
      expect(stamp(), moved);
      expect(shared(), date);
    });

    testWidgets('The Overview on Last 90 days, then the Calendar steps: on '
        'return the Overview shows the year holding the date (D8)', (
      tester,
    ) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: last90Days,
      );
      await robot.cover();
      calendarSide.shows(
        DateTime.utc(year + 1, 2, 1),
        DateTime.utc(year + 1, 3, 0),
      );
      final moved = stamp();
      await robot.uncover();

      expect(robot.periodValue, OverviewYearPeriod(year + 1).menuValue(en));
      expect(stamp(), moved);
    });

    testWidgets('The date is outside the Overview\'s year scroll: it shows '
        'its nearest year and reports nothing (D24)', (tester) async {
      final far = DateTime.utc(year + 10, 4, 4);
      calendarSide.picked(far);
      final moved = stamp();

      final robot = await open(tester, mode: AgendaDayListMode.year);
      expect(robot.navTitle, '${year + 1}');
      expect(shared(), far, reason: 'the clamp is never written back');
      expect(stamp(), moved);

      // Revealed again with nothing new to adopt, it still says nothing.
      await robot.cover();
      await robot.uncover();
      expect(robot.navTitle, '${year + 1}');
      expect(shared(), far);
      expect(stamp(), moved);

      // A live page clamps the same way.
      await robot.cover();
      calendarSide.picked(DateTime.utc(year - 9, 1, 2));
      final again = stamp();
      await robot.uncover();
      expect(robot.navTitle, '${year - 2}');
      expect(shared(), DateTime.utc(year - 9, 1, 2));
      expect(stamp(), again);
    });

    testWidgets('List: a date before the first event year, adopted as the '
        'page opens, lands on the nearest unit inside; the chevron toward '
        'the years is alive and nothing is reported (D24)', (tester) async {
      final far = DateTime.utc(year - 9, 4, 4);
      calendarSide.picked(far);
      final moved = stamp();

      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: OverviewPeriod.thisMonth(today: today),
      );

      expect(robot.periodValue, OverviewMonthPeriod(year - 2, 1).menuValue(en));
      expect(robot.canGoNext, isTrue);
      expect(robot.canJumpToToday, isTrue);
      expect(shared(), far, reason: 'the clamp is never written back');
      expect(stamp(), moved);

      await robot.next();
      expect(robot.periodValue, OverviewMonthPeriod(year - 2, 2).menuValue(en));
    });

    testWidgets('List: a date after the last event year, adopted on a '
        'return, lands on the nearest unit inside; the chevron toward the '
        'years is alive and nothing is reported (D24)', (tester) async {
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(
        CalendarPageLoaded(
          allEvents: [oldCheckup],
          focusedDay: today,
          selectedDay: today,
        ),
      );
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: OverviewPeriod.thisMonth(today: today),
      );
      await robot.cover();
      final far = DateTime.utc(year + 5, 4, 4);
      calendarSide.picked(far);
      final moved = stamp();
      await robot.uncover();

      expect(robot.periodValue, OverviewMonthPeriod(year, 12).menuValue(en));
      expect(robot.canGoPrevious, isTrue);
      expect(shared(), far, reason: 'the clamp is never written back');
      expect(stamp(), moved);

      await robot.previous();
      expect(robot.periodValue, OverviewMonthPeriod(year, 11).menuValue(en));
    });

    testWidgets('Year: a scroll that changes the title reports its year, '
        'the date keeping its place (D11, D21)', (tester) async {
      final robot = await open(tester, mode: AgendaDayListMode.year);

      await robot.previous();
      expect(robot.navTitle, '${year - 1}');
      expect(shared(), inYear(today, year - 1));

      await robot.dragYears(-1);
      expect(robot.navTitle, '${year - 2}');
      expect(shared(), inYear(today, year - 2));
    });

    testWidgets('A scroll of the Overview\'s years passes today\'s year: the '
        'date goes home on the way and takes today\'s place in the year the '
        'scroll lands on (D33)', (tester) async {
      final robot = await open(tester, mode: AgendaDayListMode.year);
      await robot.next();
      expect(robot.navTitle, '${year + 1}');
      expect(shared(), inYear(today, year + 1));
      final extent = robot.yearSectionExtent;

      // Back toward the older years, half a section at a time.
      final gesture = await robot.holdYears();
      await gesture.moveBy(Offset(0, extent / 2));
      await tester.pump();
      expect(robot.navTitle, '$year');
      expect(shared(), isNull);

      await gesture.moveBy(Offset(0, extent));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(robot.navTitle, '${year - 1}');
      expect(shared(), inYear(today, year - 1));
    });

    testWidgets('Year: a date arriving lands the scroll on its year, and the '
        'jump it takes is not reported', (tester) async {
      final robot = await open(tester, mode: AgendaDayListMode.year);
      await robot.cover();
      final date = DateTime.utc(year - 1, 8, 31);
      calendarSide.picked(date);
      final moved = stamp();
      await robot.uncover();

      expect(robot.navTitle, '${year - 1}');
      expect(robot.yearHeaderTop(year - 1), 0);
      expect(shared(), date);
      expect(stamp(), moved);
    });

    testWidgets('The Overview\'s mode changes: the new one shows the unit '
        'holding the date; the date stays', (tester) async {
      final date = DateTime.utc(year - 1, 5, 20);
      calendarSide.picked(date);
      final moved = stamp();
      final robot = await open(tester, mode: AgendaDayListMode.year);
      expect(robot.navTitle, '${year - 1}');

      await robot.selectMode(AgendaDayListMode.month);
      expect(navMonth(tester), DateTime.utc(year - 1, 5, 1));
      await robot.selectMode(AgendaDayListMode.list);
      expect(robot.periodValue, OverviewYearPeriod(year - 1).menuValue(en));
      await robot.selectMode(AgendaDayListMode.year);
      expect(robot.navTitle, '${year - 1}');

      expect(shared(), date);
      expect(stamp(), moved);
    });

    testWidgets('The Overview\'s mode changes: the new one shows today\'s '
        'unit when the date is none, and the list keeps its loose span', (
      tester,
    ) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: last12Months,
      );

      // Today's year, not the span's first, as an unlinked page would open.
      await robot.selectMode(AgendaDayListMode.year);
      expect(robot.navTitle, '$year');
      await robot.selectMode(AgendaDayListMode.month);
      expect(navMonth(tester), DateTime.utc(year, today.month, 1));
      await robot.selectMode(AgendaDayListMode.list);
      expect(robot.periodValue, last12Months.menuValue(en));

      expect(stamp(), 0);
      expect(shared(), isNull);
    });

    testWidgets('The Overview\'s list is on a week and the page looks at Year '
        'and returns: the same week', (tester) async {
      final robot = await open(tester, mode: AgendaDayListMode.list);
      await robot.pickPeriod(OverviewPeriodChoice.thisWeek);
      await robot.previous();
      final week = robot.periodValue;
      final date = shared();
      expect(date, isNotNull);
      final moved = stamp();

      await robot.selectMode(AgendaDayListMode.year);
      expect(robot.navTitle, '${date!.year}');
      await robot.selectMode(AgendaDayListMode.list);
      expect(robot.periodValue, week);
      await robot.selectMode(AgendaDayListMode.month);
      expect(navMonth(tester), DateTime.utc(date.year, date.month, 1));
      await robot.selectMode(AgendaDayListMode.list);
      expect(robot.periodValue, week);

      expect(shared(), date);
      expect(stamp(), moved);
    });

    testWidgets('A date arrives while the Overview shows Year: the list\'s '
        'period takes it too — the year for a loose span, the home when the '
        'group went home', (tester) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: last90Days,
      );
      await robot.selectMode(AgendaDayListMode.year);

      await robot.cover();
      final date = DateTime.utc(year - 1, 9, 3);
      calendarSide.picked(date);
      final moved = stamp();
      await robot.uncover();
      expect(robot.navTitle, '${year - 1}');

      // A mode change alone would have kept the loose span.
      await robot.selectMode(AgendaDayListMode.list);
      expect(robot.periodValue, OverviewYearPeriod(year - 1).menuValue(en));
      expect(robot.canJumpToToday, isTrue, reason: 'the home is kept');
      expect(await storedPeriod(tester), last90Days);
      expect(stamp(), moved);

      await robot.selectMode(AgendaDayListMode.year);
      await robot.cover();
      calendarSide.wentHome();
      await robot.uncover();
      expect(robot.navTitle, '$year');

      // A mode change alone would have given today's year.
      await robot.selectMode(AgendaDayListMode.list);
      expect(robot.periodValue, last90Days.menuValue(en));
      expect(shared(), isNull);
    });

    testWidgets('A date arrives while the Overview shows Month: the list\'s '
        'period takes it too — its own kind holding the date, the home when '
        'the group went home', (tester) async {
      final thisMonth = OverviewPeriod.thisMonth(today: today);
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: thisMonth,
      );
      await robot.selectMode(AgendaDayListMode.month);

      await robot.cover();
      final date = DateTime.utc(year - 1, 9, 3);
      calendarSide.picked(date);
      final moved = stamp();
      await robot.uncover();
      expect(navMonth(tester), DateTime.utc(year - 1, 9, 1));

      await robot.selectMode(AgendaDayListMode.list);
      expect(robot.periodValue, OverviewMonthPeriod(year - 1, 9).menuValue(en));
      expect(robot.canJumpToToday, isTrue, reason: 'the home is kept');
      expect(await storedPeriod(tester), thisMonth);
      expect(stamp(), moved);

      await robot.selectMode(AgendaDayListMode.month);
      await robot.cover();
      calendarSide.wentHome();
      await robot.uncover();
      expect(navMonth(tester), DateTime.utc(year, today.month, 1));

      await robot.selectMode(AgendaDayListMode.list);
      expect(robot.periodValue, thisMonth.menuValue(en));
      expect(shared(), isNull);
    });

    testWidgets('A date past CalendarBounds: Month shows December 2100 and '
        'nothing is written back (D24)', (tester) async {
      final far = DateTime.utc(2101, 1, 1);
      calendarSide.picked(far);
      final moved = stamp();

      final robot = await open(
        tester,
        mode: AgendaDayListMode.month,
        period: OverviewPeriod.thisMonth(today: today),
      );

      expect(navMonth(tester), DateTime.utc(2100, 12, 1));
      await robot.selectMode(AgendaDayListMode.list);
      expect(robot.periodValue, OverviewMonthPeriod(2100, 12).menuValue(en));
      expect(shared(), far);
      expect(stamp(), moved);
    });

    testWidgets('a mode change leaves a loose list span where it is (D8)', (
      tester,
    ) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: last90Days,
      );
      // A move elsewhere the open page already holds.
      await robot.cover();
      calendarSide.picked(DateTime.utc(year - 1, 5, 20));
      await robot.uncover();
      await robot.pickPeriod(OverviewPeriodChoice.last90Days);
      final moved = stamp();

      await robot.selectMode(AgendaDayListMode.year);
      expect(robot.navTitle, '${year - 1}');
      await robot.selectMode(AgendaDayListMode.list);
      expect(robot.periodValue, last90Days.menuValue(en));
      expect(stamp(), moved);
    });

    testWidgets('Month: a picked day is the date; a date arriving sets the '
        'month and drops a picked day outside it', (tester) async {
      final robot = await open(tester, mode: AgendaDayListMode.month);
      final day = DateTime.utc(year, today.month, today.day == 10 ? 11 : 10);

      await robot.tapGridDay(day);
      expect(robot.dayPicked, isTrue);
      expect(shared(), day);

      await robot.cover();
      final elsewhere = DateTime.utc(year - 1, 2, 14);
      calendarSide.picked(elsewhere);
      final moved = stamp();
      await robot.uncover();

      expect(navMonth(tester), DateTime.utc(year - 1, 2, 1));
      expect(robot.dayPicked, isFalse);
      expect(shared(), elsewhere);
      expect(stamp(), moved);
    });

    testWidgets('Month: paging the month reports it', (tester) async {
      final robot = await open(tester, mode: AgendaDayListMode.month);

      await robot.next();
      final next = DateTime.utc(year, today.month + 1, 1);
      expect(navMonth(tester), next);
      final last = DateTime.utc(next.year, next.month + 1, 0).day;
      expect(
        shared(),
        DateTime.utc(
          next.year,
          next.month,
          today.day > last ? last : today.day,
        ),
      );
    });

    testWidgets('List: a step on a unit reports it; a date arriving gives the '
        'same kind of period holding it, landed as a step', (tester) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: OverviewPeriod.thisMonth(today: today),
      );

      await robot.next();
      final next = DateTime.utc(year, today.month + 1, 1);
      expect(
        robot.periodValue,
        OverviewMonthPeriod(next.year, next.month).menuValue(en),
      );
      expect(shared()!.month, next.month);

      await robot.cover();
      final date = DateTime.utc(year - 1, 9, 3);
      calendarSide.picked(date);
      final moved = stamp();
      await robot.uncover();

      expect(robot.periodValue, OverviewMonthPeriod(year - 1, 9).menuValue(en));
      expect(robot.canJumpToToday, isTrue, reason: 'the home is kept');
      expect(
        await storedPeriod(tester),
        OverviewPeriod.thisMonth(today: today),
        reason: 'nothing persisted',
      );
      expect(stamp(), moved);
    });

    for (final choice in [
      OverviewPeriodChoice.last12Months,
      OverviewPeriodChoice.last90Days,
      OverviewPeriodChoice.allTime,
    ]) {
      testWidgets('List: ${choice.name} is loose and reports nothing (D8)', (
        tester,
      ) async {
        final robot = await open(tester, mode: AgendaDayListMode.list);

        await robot.pickPeriod(choice);
        await robot.selectMode(AgendaDayListMode.year);
        await robot.selectMode(AgendaDayListMode.list);
        if (choice != OverviewPeriodChoice.allTime) await robot.previous();

        expect(stamp(), 0);
        expect(shared(), isNull);
      });
    }

    testWidgets('List: a custom span is loose and reports nothing (D8)', (
      tester,
    ) async {
      final robot = await open(tester, mode: AgendaDayListMode.list);

      await robot.pickCustomMonths(
        DateTime.utc(year, 2, 1),
        DateTime.utc(year, 4, 1),
      );
      await robot.next();

      expect(stamp(), 0);
      expect(shared(), isNull);
    });

    testWidgets('Today pressed on one page: every page of the group goes '
        'home, a loose home included', (tester) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: last90Days,
      );
      await robot.cover();
      calendarSide.picked(DateTime.utc(year - 1, 5, 20));
      await robot.uncover();
      expect(robot.periodValue, OverviewYearPeriod(year - 1).menuValue(en));

      await robot.cover();
      calendarSide.wentHome();
      await robot.uncover();

      expect(robot.periodValue, last90Days.menuValue(en));
      expect(shared(), isNull);
    });

    testWidgets('the list nav\'s Today sends the group home', (tester) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: OverviewPeriod.thisMonth(today: today),
      );
      await robot.next();
      final moved = stamp();
      expect(shared(), isNotNull);

      await robot.today();

      expect(shared(), isNull);
      expect(stamp(), moved + 1, reason: 'the home is shown as an arrival');
      expect(calendarSide.arrive(), isA<LinkedDateGoHome>());
    });

    testWidgets('Today pressed where the page\'s home is a unit that does not '
        'hold today: still home for everybody, the home shown as an arrival', (
      tester,
    ) async {
      final viewId = await tester.runAsync(() async {
        final service = await OverviewViewService.getInstance();
        final view = await service.create(
          name: 'March',
          period: OverviewMonthPeriod(year - 1, 3),
          options: OverviewListOptions.defaults,
          categoryIds: const {},
        );
        return view!.id;
      });
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: OverviewPeriod.thisMonth(today: today),
      );
      await robot.applyView(viewId!);
      expect(robot.periodValue, OverviewMonthPeriod(year - 1, 3).menuValue(en));
      await robot.next();
      expect(shared()!.month, 4);
      final moved = stamp();

      await robot.today();

      expect(robot.periodValue, OverviewMonthPeriod(year - 1, 3).menuValue(en));
      expect(shared(), isNull);
      expect(stamp(), moved + 1);
      expect(calendarSide.arrive(), isA<LinkedDateGoHome>());
    });

    testWidgets('A page steps back onto the unit holding today: the date is '
        'none and the others go home (D33)', (tester) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: OverviewPeriod.thisMonth(today: today),
      );
      await robot.next();
      expect(shared(), isNotNull);

      await robot.previous();

      expect(shared(), isNull);
      expect(calendarSide.arrive(), isA<LinkedDateGoHome>());
    });

    testWidgets('Year: Today goes home as an arrival, and the years its '
        'landing passes report nothing', (tester) async {
      final robot = await open(tester, mode: AgendaDayListMode.year);
      await robot.previous();
      await robot.previous();
      expect(robot.navTitle, '${year - 2}');
      final moved = stamp();

      await robot.today();

      expect(robot.navTitle, '$year');
      expect(shared(), isNull);
      expect(stamp(), moved + 1, reason: 'Today alone moved the date');

      // A scroll after the landing is a move again.
      await robot.previous();
      expect(shared(), inYear(today, year - 1));
    });

    testWidgets('Month: Today goes home as an arrival', (tester) async {
      final robot = await open(tester, mode: AgendaDayListMode.month);
      await robot.previous();
      final moved = stamp();

      await robot.today();

      expect(navMonth(tester), DateTime.utc(year, today.month, 1));
      expect(shared(), isNull);
      expect(stamp(), moved + 1);
    });

    for (final movedElsewhere in [true, false]) {
      testWidgets(
        'a digest\'s tap lands the list on its custom span exactly '
        'and, being loose, reports nothing; the return that follows adopts '
        'nothing (D25) — ${movedElsewhere ? 'a date moved elsewhere' : 'nobody moved the date'}',
        (tester) async {
          addTearDown(() => AppNavigator.pendingOverviewLook.value = null);
          final robot = OverviewRobot(tester);
          await robot.openFromDrawer(
            bloc: bloc,
            importExport: importExport,
            mode: AgendaDayListMode.year,
          );
          await robot.cover();
          final date = DateTime.utc(year - 1, 5, 20);
          if (movedElsewhere) calendarSide.picked(date);
          final moved = stamp();

          final march = OverviewCustomPeriod(
            DateTime.utc(year, 3, 1),
            DateTime.utc(year, 3, 31),
          );
          unawaited(
            AppNavigator.toCalendarOverviewLook(
              start: march.start,
              end: march.end,
              categoryIds: const {'gym'},
            ),
          );
          await tester.pumpAndSettle();

          expect(robot.currentMode, AgendaDayListMode.list);
          expect(robot.periodValue, march.menuValue(en));
          expect(shared(), movedElsewhere ? date : isNull);
          expect(stamp(), moved);

          // Revealed again with nothing new, the look stays.
          await robot.cover();
          await robot.uncover();
          expect(robot.periodValue, march.menuValue(en));
          expect(stamp(), moved);
        },
      );
    }

    testWidgets('A link is made while a page sits on another year: the page '
        'revealed first reports what it shows', (tester) async {
      await tester.runAsync(
        () => settings.setCalendarViewLinks(CalendarViewLinks.none),
      );
      final robot = await open(tester, mode: AgendaDayListMode.year);
      await robot.previous();
      expect(stamp(), 0);

      await robot.cover();
      await tester.runAsync(() => settings.setCalendarViewLinks(linked));
      await robot.uncover();

      expect(shared(), inYear(today, year - 1));
    });

    testWidgets('The links are edited while the Overview sits clamped on its '
        'last year: it puts back the date it held, not its clamp (D24)', (
      tester,
    ) async {
      final far = DateTime.utc(year + 10, 4, 4);
      calendarSide.picked(far);
      final robot = await open(tester, mode: AgendaDayListMode.year);
      expect(robot.navTitle, '${year + 1}');

      await robot.cover();
      await tester.runAsync(
        () => settings.setCalendarViewLinks(
          CalendarViewLinks.of([
            CalendarViewLink(
              CalendarViewPage.calendar,
              overview,
              filters: true,
              period: true,
            ),
          ]),
        ),
      );
      expect(shared(), isNull, reason: 'editing the links clears the dates');
      await robot.uncover();

      expect(robot.navTitle, '${year + 1}');
      expect(shared(), far);
    });

    testWidgets('A link is removed: the date is cleared and the page stays '
        'where it is', (tester) async {
      calendarSide.picked(DateTime.utc(year - 1, 5, 20));
      final robot = await open(tester, mode: AgendaDayListMode.year);
      expect(robot.navTitle, '${year - 1}');

      await robot.cover();
      await tester.runAsync(
        () => settings.setCalendarViewLinks(CalendarViewLinks.none),
      );
      await robot.uncover();

      expect(robot.navTitle, '${year - 1}');
      expect(shared(), isNull);
      expect(stamp(), 0);
    });

    group('a mode change rewrites no period', () {
      testWidgets('a home off today, landed by a Today on another page, is '
          'still the list\'s after a look at Year', (tester) async {
        final viewId = await tester.runAsync(() async {
          final service = await OverviewViewService.getInstance();
          final view = await service.create(
            name: 'March',
            period: OverviewMonthPeriod(year - 1, 3),
            options: OverviewListOptions.defaults,
            categoryIds: const {},
          );
          return view!.id;
        });
        final robot = await open(
          tester,
          mode: AgendaDayListMode.list,
          period: OverviewPeriod.thisMonth(today: today),
        );
        await robot.applyView(viewId!);
        await robot.cover();
        calendarSide.wentHome();
        await robot.uncover();
        final march = OverviewMonthPeriod(year - 1, 3).menuValue(en);
        expect(robot.periodValue, march);
        final atRest = stamp();

        await robot.selectMode(AgendaDayListMode.year);
        expect(robot.navTitle, '$year');
        await robot.selectMode(AgendaDayListMode.list);

        expect(robot.periodValue, march);
        expect(robot.canJumpToToday, isFalse);
        expect(shared(), isNull);
        expect(stamp(), atRest);
      });

      testWidgets('a loose home landed by a Today on another page is still '
          'the list\'s after a look at Year and Month', (tester) async {
        final robot = await open(
          tester,
          mode: AgendaDayListMode.list,
          period: last90Days,
        );
        await robot.cover();
        calendarSide.picked(DateTime.utc(year - 1, 5, 20));
        await robot.uncover();
        await robot.cover();
        calendarSide.wentHome();
        await robot.uncover();
        expect(robot.periodValue, last90Days.menuValue(en));
        final atRest = stamp();

        await robot.selectMode(AgendaDayListMode.year);
        await robot.selectMode(AgendaDayListMode.list);
        expect(robot.periodValue, last90Days.menuValue(en));
        await robot.selectMode(AgendaDayListMode.month);
        await robot.selectMode(AgendaDayListMode.list);

        expect(robot.periodValue, last90Days.menuValue(en));
        expect(robot.canJumpToToday, isFalse);
        expect(stamp(), atRest);
      });
    });

    for (final through in [AgendaDayListMode.year, AgendaDayListMode.month]) {
      testWidgets('${through.name}: the page\'s own Today lands the list on '
          'its home, as a Today on another page does (D22)', (tester) async {
        final robot = await open(
          tester,
          mode: AgendaDayListMode.list,
          period: last90Days,
        );
        await robot.selectMode(through);
        await robot.previous();
        expect(shared(), isNotNull);

        await robot.today();
        expect(shared(), isNull);
        await robot.selectMode(AgendaDayListMode.list);

        expect(robot.periodValue, last90Days.menuValue(en));
        expect(robot.canJumpToToday, isFalse);
      });
    }

    testWidgets('Year: a mode change while Today is still landing ends the '
        'landing, the list on its home', (tester) async {
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: last90Days,
      );
      await robot.selectMode(AgendaDayListMode.year);
      await robot.previous();
      await robot.previous();
      expect(robot.navTitle, '${year - 2}');

      await robot.today(settle: false);
      await robot.selectMode(AgendaDayListMode.list);

      expect(robot.periodValue, last90Days.menuValue(en));
      expect(robot.canJumpToToday, isFalse);
      expect(shared(), isNull);
    });

    testWidgets('A date arrives under a cover with the events that reach it: '
        'the page shows its year, clamped only to the scroll the catch-up '
        'gives (D24)', (tester) async {
      final robot = await open(tester, mode: AgendaDayListMode.year);
      expect(robot.canGoNext, isTrue);

      await robot.cover();
      final date = DateTime.utc(year + 5, 6, 1);
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(
        CalendarPageLoaded(
          allEvents: [
            gymDaily,
            oldCheckup,
            CalendarEvent(
              id: 'e5',
              title: 'Far trip',
              categoryId: 'other',
              startDate: date,
              rule: const OneTimeRecurrence(),
            ),
          ],
          focusedDay: today,
          selectedDay: today,
        ),
      );
      calendarSide.picked(date);
      final moved = stamp();
      await robot.uncover();

      expect(robot.navTitle, '${year + 5}');
      expect(shared(), date);
      expect(stamp(), moved);
    });

    testWidgets('A week start changed under a cover with the list on This '
        'week: the week re-read is no move, and the next step reports from '
        'it', (tester) async {
      OverviewWeekPeriod weekOf(CalendarWeekStart weekStart) =>
          OverviewPeriod.thisWeek(today: today, weekStart: weekStart)
              as OverviewWeekPeriod;
      final robot = await open(
        tester,
        mode: AgendaDayListMode.list,
        period: weekOf(CalendarWeekStart.monday),
      );
      final atRest = stamp();

      await robot.cover();
      await tester.runAsync(
        () => settings.setCalendarWeekStart(CalendarWeekStart.sunday),
      );
      await robot.uncover();

      final sundays = weekOf(CalendarWeekStart.sunday);
      expect(robot.navTitle, dateSpanLabel(en, sundays.start, sundays.end));
      expect(stamp(), atRest);
      expect(shared(), isNull);

      await robot.next();
      expect(shared(), DateTime.utc(today.year, today.month, today.day + 7));
      expect(stamp(), isNot(atRest));
    });

    group('on the page\'s clock', () {
      late DateTime now;
      DateTime clock() => now;

      /// The app back in the foreground, as the day is read again.
      Future<void> resume(WidgetTester tester) async {
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.inactive,
        );
        tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        );
        await tester.pumpAndSettle();
      }

      testWidgets('Midnight passes: This month rolls as now and moves no '
          'date, and a step back onto the month shown before the roll is '
          'reported', (tester) async {
        now = DateTime(year, 12, 31, 23, 59);
        final lastDay = DateTime.utc(year, 12, 31);
        await tester.runAsync(
          () => settings.setCalendarOverviewPeriod(
            OverviewPeriod.thisMonth(today: lastDay),
            today: lastDay,
          ),
        );
        final robot = await open(
          tester,
          mode: AgendaDayListMode.list,
          clock: clock,
        );
        expect(robot.periodValue, OverviewMonthPeriod(year, 12).menuValue(en));
        final atRest = stamp();

        now = DateTime(year + 1, 1, 1, 0, 1);
        await resume(tester);

        expect(
          robot.periodValue,
          OverviewMonthPeriod(year + 1, 1).menuValue(en),
        );
        expect(robot.canJumpToToday, isFalse);
        expect(stamp(), atRest);
        expect(shared(), isNull);

        await robot.previous();
        expect(shared(), DateTime.utc(year, 12, 1));
      });

      testWidgets('Midnight passes with a date set: the list keeps the unit '
          'holding it, the home rolls and Today is offered; no date '
          'moves', (tester) async {
        now = DateTime(year, 12, 31, 23, 59);
        final lastDay = DateTime.utc(year, 12, 31);
        await tester.runAsync(
          () => settings.setCalendarOverviewPeriod(
            OverviewPeriod.thisMonth(today: lastDay),
            today: lastDay,
          ),
        );
        final date = DateTime.utc(year, 12, 5);
        LinkedDateFollower(
          CalendarViewPage.calendar,
          clock: clock,
        ).picked(date);
        final moved = stamp();
        final robot = await open(
          tester,
          mode: AgendaDayListMode.list,
          clock: clock,
        );
        expect(robot.periodValue, OverviewMonthPeriod(year, 12).menuValue(en));
        expect(robot.canJumpToToday, isFalse);

        now = DateTime(year + 1, 1, 1, 0, 1);
        await resume(tester);

        expect(robot.periodValue, OverviewMonthPeriod(year, 12).menuValue(en));
        expect(robot.canJumpToToday, isTrue);
        expect(stamp(), moved);
        expect(shared(), date);
      });

      testWidgets('The day of a stored date arrives: the date is none from '
          'then on, its stamp unmoved', (tester) async {
        now = DateTime(year, 12, 31, 23, 59);
        final date = DateTime.utc(year + 1, 1, 1);
        LinkedDateFollower(
          CalendarViewPage.calendar,
          clock: clock,
        ).picked(date);
        final moved = stamp();
        final robot = await open(
          tester,
          mode: AgendaDayListMode.month,
          clock: clock,
        );
        expect(navMonth(tester), date);

        now = DateTime(year + 1, 1, 1, 0, 1);
        await resume(tester);
        await robot.selectMode(AgendaDayListMode.year);

        expect(robot.navTitle, '${year + 1}');
        expect(shared(), isNull);
        expect(stamp(), moved);
      });
    });
  });
}
