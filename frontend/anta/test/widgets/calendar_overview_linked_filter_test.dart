import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/agenda_day_list_mode.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/overview_list_options.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/report_look.dart';
import 'package:anta/pages/calendar_report_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/alert_keep_notice.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_money_ledger_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/overview_view_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/category_allowlist.dart';
import 'package:anta/utils/event_agenda.dart';

import '../database/support/db_test_support.dart';
import 'support/overview_robot.dart';

/// The Overview in the Calendar's filter group
/// (`docs/calendar-linked-views-roadmap.md` §4.4): it shows the narrowing
/// axes of the Calendar's stored filter, Missed only among them, and every
/// way it sets its filter writes them into that row and hands the merged
/// filter to the app-wide bloc. Cases that §4.8 names carry its words.
///
/// An edit on the settings' filter group chain (a link edit, a Report's
/// pick) may be awaited under `runAsync` or in `setUp`: the chain forgets
/// a tail once it settles. Only an edit still in flight when the page
/// queues its own is a trap — the page's edit, behind a tail of the real
/// zone, would never run under `FakeAsync` — so such an edit is made in the
/// test's own zone.
void main() {
  late CalendarBloc bloc;
  late ImportExportBloc importExport;
  late AppDatabase db;
  late StatementCounter counter;
  late SettingsService settings;

  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  final today = EventAgenda.dateOnly(DateTime.now());
  final year = today.year;

  const options = OverviewListOptions(showHolidays: false);
  const calendar = CalendarViewPage.calendar;
  const overview = CalendarViewPage.overview;
  const report = CalendarViewPage.report;

  final legDay = CalendarEvent(
    id: 'e1',
    title: 'Leg day',
    categoryId: 'gym',
    startDate: DateTime.utc(year, 3, 8),
    endDate: DateTime.utc(year, 3, 10),
    rule: const DailyRecurrence(),
  );

  final stretch = CalendarEvent(
    id: 'e2',
    title: 'Stretch class',
    categoryId: 'mobility',
    startDate: DateTime.utc(year, 3, 9),
    rule: const OneTimeRecurrence(),
  );

  List<CalendarCategory> builtIns() => [
    for (final (index, seed) in CalendarCategories.builtInSeeds.indexed)
      CalendarCategory(
        id: seed.id,
        name: seed.kind.name,
        colorValue: seed.colorValue,
        iconKey: seed.iconKey,
        sortOrder: index,
        isBuiltIn: true,
      ),
  ];

  Set<String> hidingAllBut(String id) => {
    for (final seed in CalendarCategories.builtInSeeds)
      if (seed.id != id) seed.id,
  };

  CalendarViewLinks filterLinks(List<(CalendarViewPage, CalendarViewPage)> l) =>
      CalendarViewLinks.of([
        for (final (a, b) in l) CalendarViewLink(a, b, filters: true),
      ]);

  final linked = filterLinks([(calendar, overview)]);

  /// The Calendar's own filter: its layers and panel switch, which no write
  /// of the Overview may change, beside a hidden Gym.
  const gridHidingGym = CalendarGridFilters(
    hiddenCategoryIds: {'gym'},
    showHolidays: false,
    showMoney: false,
    panelShowsAll: true,
  );

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    NoteMoneyLedgerService.reset();
    counter = StatementCounter();
    db = await openTestDatabase(interceptor: counter);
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
    CalendarCategories.updateCache(builtIns());
    bloc = CalendarBloc(service: Completer<CalendarEventService>().future);
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(
      CalendarPageLoaded(
        allEvents: [legDay, stretch],
        focusedDay: today,
        selectedDay: today,
      ),
    );
  });

  tearDown(() async {
    await bloc.close();
    await importExport.close();
    AlertKeepNotice.instance.clearForTesting();
    AppNavigator.pendingOverviewLook.value = null;
    CalendarCategories.updateCache(const []);
    CalendarLinks.resetConfiguration();
    NoteMoneyLedgerService.reset();
    SettingsService.reset();
    OverviewViewService.reset();
    await db.close();
  });

  Future<void> storeLinks(CalendarViewLinks links) => db.userSettingsDao
      .setValue(SettingsKeys.calendarViewLinks, links.encode());

  Future<OverviewRobot> openList(WidgetTester tester) async {
    final robot = OverviewRobot(tester);
    await robot.open(
      bloc: bloc,
      importExport: importExport,
      mode: AgendaDayListMode.list,
      period: OverviewYearPeriod(year),
      options: options,
      surface: const Size(412, 915),
    );
    await robot.finishResolving();
    return robot;
  }

  /// The app closed and opened again on the same database.
  Future<OverviewRobot> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox.shrink());
    CalendarLinks.resetConfiguration();
    return openList(tester);
  }

  Future<CalendarGridFilters> gridRow(WidgetTester tester) async =>
      (await tester.runAsync(settings.getCalendarGridFilters))!;

  Future<String?> ownRow(WidgetTester tester) => tester.runAsync<String?>(
    () => db.userSettingsDao.getValue(SettingsKeys.calendarOverviewFilters),
  );

  Future<String> seedView(
    String name, {
    Set<String> categoryIds = const {},
    CalendarGridFilters otherAxes = CalendarGridFilters.none,
  }) async {
    final service = await OverviewViewService.getInstance();
    final view = await service.create(
      name: name,
      period: OverviewYearPeriod(year),
      options: options,
      categoryIds: categoryIds,
      otherAxes: otherAxes,
    );
    return view!.id;
  }

  /// The Filters sheet's Reset filters, then Apply.
  Future<void> resetFilters(WidgetTester tester, OverviewRobot robot) async {
    await robot.openFilter();
    final reset = find.bySemanticsIdentifier(SemanticsIds.filterReset);
    await tester.ensureVisible(reset);
    await tester.pumpAndSettle();
    await tester.tap(reset);
    await tester.pumpAndSettle();
    await robot.applyFilter();
  }

  Future<ReportLook?> lookHandedToReport(WidgetTester tester) async {
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.calendarViewMenu));
    await tester.pumpAndSettle();
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.calendarReportOpen),
    );
    await tester.pumpAndSettle();
    return tester
        .widget<CalendarReportPage>(find.byType(CalendarReportPage))
        .look;
  }

  group('the read', () {
    testWidgets("opens on the Calendar's narrowing axes, Missed only among "
        'them; its own row and the old list neither show nor are written', (
      tester,
    ) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(
        gridHidingGym.copyWith(missedOnly: true),
      );
      await settings.setCalendarOverviewFilters(
        const CalendarGridFilters(hiddenCategoryIds: {'mobility'}),
      );
      await db.userSettingsDao.setValue(
        SettingsKeys.calendarOverviewCategories,
        'mobility',
      );
      final own = await db.userSettingsDao.getValue(
        SettingsKeys.calendarOverviewFilters,
      );

      final robot = await openList(tester);

      expect(
        await robot.shownFilter(),
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}, missedOnly: true),
      );
      expect(robot.filterBadge, '2');
      expect(await ownRow(tester), own);
      expect(
        await tester.runAsync(
          () => db.userSettingsDao.getValue(
            SettingsKeys.calendarOverviewCategories,
          ),
        ),
        'mobility',
      );
    });

    testWidgets('an old list beside no row of its own is not converted in '
        "the Calendar's group", (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      await db.userSettingsDao.setValue(
        SettingsKeys.calendarOverviewCategories,
        'mobility',
      );

      final robot = await openList(tester);

      expect(robot.shows('Leg day'), isFalse);
      expect(robot.shows('Stretch class'), isTrue);
      expect(await ownRow(tester), isNull);
    });

    testWidgets('Hide ended on a linked Overview: ended events leave the '
        "year's list too", (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(
        const CalendarGridFilters(hideEnded: true),
      );
      final ended = CalendarEvent(
        id: 'e3',
        title: 'Old course',
        categoryId: 'other',
        startDate: DateTime.utc(year - 1, 5, 1),
        endDate: DateTime.utc(year - 1, 5, 3),
        rule: const DailyRecurrence(),
      );
      // ignore: invalid_use_of_visible_for_testing_member
      bloc.emit(
        CalendarPageLoaded(
          allEvents: [stretch, ended],
          focusedDay: today,
          selectedDay: today,
          membershipRevision: 1,
        ),
      );
      final robot = OverviewRobot(tester);
      await robot.open(
        bloc: bloc,
        importExport: importExport,
        mode: AgendaDayListMode.list,
        period: OverviewYearPeriod(year - 1),
        options: options,
        surface: const Size(412, 915),
      );
      await robot.finishResolving();

      expect(robot.shows('Old course'), isFalse);
    });

    testWidgets('an Overview linked on Period only does not follow the '
        "Calendar's filter, and writes its own row", (tester) async {
      await storeLinks(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, overview, period: true),
        ]),
      );
      await settings.setCalendarGridFilters(gridHidingGym);

      final robot = await openList(tester);
      expect(robot.shows('Leg day'), isTrue);

      await robot.pickCategories({'gym'});

      expect(await gridRow(tester), gridHidingGym);
      expect(
        await ownRow(tester),
        CalendarGridFilters(hiddenCategoryIds: hidingAllBut('gym')).encode(),
      );
    });
  });

  group('the write', () {
    testWidgets("the Filters sheet's pick lands on the Calendar's row, its "
        'layers and panel switch kept, and reaches the app-wide bloc', (
      tester,
    ) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);

      await robot.pickCategories({'gym'});

      final expected = gridHidingGym.copyWith(
        hiddenCategoryIds: hidingAllBut('gym'),
      );
      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Stretch class'), isFalse);
      expect(await gridRow(tester), expected);
      expect(await ownRow(tester), isNull);
      // A Calendar revealed over this page renders the bloc's filters.
      expect((bloc.state as CalendarPageLoaded).filters, expected);
    });

    testWidgets("Missed only travels to the Calendar's row and is kept "
        'across a restart there (D28)', (tester) async {
      await storeLinks(linked);
      var robot = await openList(tester);

      await robot.setMissedOnly(true);
      expect((await gridRow(tester)).missedOnly, isTrue);
      expect(await ownRow(tester), isNull);

      robot = await restart(tester);
      expect(robot.filterBadge, '1');
      expect((await robot.shownFilter()).missedOnly, isTrue);
    });

    testWidgets("a saved view applied changes the group's filter (D30)", (
      tester,
    ) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      final view = await seedView(
        'Gym one-offs',
        categoryIds: const {'mobility'},
        otherAxes: const CalendarGridFilters(missedOnly: true),
      );
      final robot = await openList(tester);

      await robot.applyView(view);
      await tester.pumpAndSettle();

      final expected = gridHidingGym.copyWith(
        hiddenCategoryIds: hidingAllBut('mobility'),
        missedOnly: true,
      );
      expect(await gridRow(tester), expected);
      expect((bloc.state as CalendarPageLoaded).filters, expected);
      expect(robot.viewsSelected, isTrue);
    });

    testWidgets("a digest's look changes the group's filter (D30)", (
      tester,
    ) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(
        gridHidingGym.copyWith(missedOnly: true, hideEnded: true),
      );
      final robot = await openList(tester);

      AppNavigator.pendingOverviewLook.value = (
        start: DateTime.utc(year, 3, 1),
        end: DateTime.utc(year, 3, 31),
        categoryIds: const {'gym'},
      );
      await tester.pumpAndSettle();

      expect(robot.shows('Leg day'), isTrue);
      expect(
        await gridRow(tester),
        gridHidingGym.copyWith(hiddenCategoryIds: hidingAllBut('gym')),
      );
    });

    testWidgets("Reset clears the group's narrowing axes and keeps the "
        "Calendar's layers", (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(
        gridHidingGym.copyWith(missedOnly: true),
      );
      final robot = await openList(tester);

      await resetFilters(tester, robot);

      expect(
        await gridRow(tester),
        gridHidingGym.copyWith(hiddenCategoryIds: const {}),
      );
      expect(robot.filterBadge, isNull);
    });

    testWidgets('the stored links pick the row, not the facade: with the '
        'facade saying "group" and the stored links "not", a pick lands on '
        "the Overview's own row and reaches no bloc", (tester) async {
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      final blocFilters = (bloc.state as CalendarPageLoaded).filters;
      CalendarLinks.configure(linked);

      await robot.pickCategories({'gym'});

      expect(await gridRow(tester), gridHidingGym);
      expect(
        await ownRow(tester),
        CalendarGridFilters(hiddenCategoryIds: hidingAllBut('gym')).encode(),
      );
      expect((bloc.state as CalendarPageLoaded).filters, blocFilters);
    });

    testWidgets('the stored links pick the row, not the facade: with the '
        'facade saying "not" and the stored links "group", a pick lands on '
        "the Calendar's row and reaches the bloc", (tester) async {
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      await tester.runAsync(() => storeLinks(linked));
      expect(
        CalendarLinks.filterOwnerOf(overview),
        isNot(calendar),
        reason: 'the facade is configured by reads, none of which ran',
      );

      await robot.pickCategories({'gym'});

      final expected = gridHidingGym.copyWith(
        hiddenCategoryIds: hidingAllBut('gym'),
      );
      expect(await gridRow(tester), expected);
      expect(await ownRow(tester), isNull);
      expect((bloc.state as CalendarPageLoaded).filters, expected);
    });

    testWidgets('a filter group edit settled under runAsync leaves no tail '
        'behind: the next filter the page sets under the fake clock lands', (
      tester,
    ) async {
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      await tester.runAsync(
        () => settings.setCalendarViewLinks(linked, startWith: calendar),
      );

      await robot.pickCategories({'gym'});

      final expected = gridHidingGym.copyWith(
        hiddenCategoryIds: hidingAllBut('gym'),
      );
      expect(await gridRow(tester), expected);
      expect((bloc.state as CalendarPageLoaded).filters, expected);
    });

    testWidgets('two filters set back to back in the group land in order: '
        'the newer one is stored and dispatched', (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      final gate = Completer<void>();
      var held = true;
      counter.onStatement = (statement, args) =>
          held &&
              !CapturedStatement(statement, args).isSelect &&
              args.contains(SettingsKeys.calendarGridFilters)
          ? gate.future
          : null;

      await robot.pickCategories({'mobility'});
      held = false;
      await robot.pickCategories({'gym'});
      gate.complete();
      await tester.pumpAndSettle();

      final expected = gridHidingGym.copyWith(
        hiddenCategoryIds: hidingAllBut('gym'),
      );
      expect(await gridRow(tester), expected);
      expect((bloc.state as CalendarPageLoaded).filters, expected);
      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Stretch class'), isFalse);
    });

    testWidgets('A filter changed while a return still waits for an earlier '
        'write: the change stands and is what the row ends up holding', (
      tester,
    ) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      final gate = Completer<void>();
      var held = true;
      counter.onStatement = (statement, args) =>
          held &&
              !CapturedStatement(statement, args).isSelect &&
              args.contains(SettingsKeys.calendarGridFilters)
          ? gate.future
          : null;

      await robot.pickCategories({'mobility'});
      held = false;
      await robot.cover();
      await robot.uncover();
      await robot.pickCategories({'gym'});
      gate.complete();
      await tester.pumpAndSettle();

      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Stretch class'), isFalse);
      expect(
        await gridRow(tester),
        gridHidingGym.copyWith(hiddenCategoryIds: hidingAllBut('gym')),
      );
    });

    testWidgets('a write that fails stays shown and owed, and the next '
        'return pays it before it reads the row', (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      final blocFilters = (bloc.state as CalendarPageLoaded).filters;
      var broken = true;
      counter.onStatement = (statement, args) =>
          broken &&
              !CapturedStatement(statement, args).isSelect &&
              args.contains(SettingsKeys.calendarGridFilters)
          ? Future<void>.error(StateError('store'))
          : null;

      await robot.pickCategories({'mobility'});
      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.shows('Leg day'), isFalse);
      expect(await gridRow(tester), gridHidingGym);
      expect((bloc.state as CalendarPageLoaded).filters, blocFilters);

      // Still failing: the return keeps the pick over the row it read.
      await robot.cover();
      await robot.uncover();
      expect(robot.shows('Stretch class'), isTrue);
      expect(await gridRow(tester), gridHidingGym);
      expect((bloc.state as CalendarPageLoaded).filters, blocFilters);

      broken = false;
      await robot.cover();
      await robot.uncover();
      final expected = gridHidingGym.copyWith(
        hiddenCategoryIds: hidingAllBut('mobility'),
      );
      expect(await gridRow(tester), expected);
      expect((bloc.state as CalendarPageLoaded).filters, expected);
      expect(robot.shows('Stretch class'), isTrue);
    });

    testWidgets('an owed filter is replaced by the next filter set, which '
        'the next return does not pay over', (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      var broken = true;
      counter.onStatement = (statement, args) =>
          broken &&
              !CapturedStatement(statement, args).isSelect &&
              args.contains(SettingsKeys.calendarGridFilters)
          ? Future<void>.error(StateError('store'))
          : null;
      await robot.pickCategories({'mobility'});
      expect(await gridRow(tester), gridHidingGym);

      broken = false;
      await robot.pickCategories({'gym'});
      await robot.cover();
      await robot.uncover();

      final expected = gridHidingGym.copyWith(
        hiddenCategoryIds: hidingAllBut('gym'),
      );
      expect(await gridRow(tester), expected);
      expect((bloc.state as CalendarPageLoaded).filters, expected);
      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Stretch class'), isFalse);
    });

    testWidgets("an owed filter wins over a row written under the cover, as "
        "the Report's owed list does (§4.4): the return pays it over that "
        "row, the row's layers kept", (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      var broken = true;
      counter.onStatement = (statement, args) =>
          broken &&
              !CapturedStatement(statement, args).isSelect &&
              args.contains(SettingsKeys.calendarGridFilters)
          ? Future<void>.error(StateError('store'))
          : null;
      await robot.pickCategories({'mobility'});

      await robot.cover();
      broken = false;
      // The Calendar's funnel writes its row while it covers the Overview.
      const written = CalendarGridFilters(
        priorities: {1},
        showFasting: false,
        panelShowsAll: true,
      );
      await tester.runAsync(() => settings.setCalendarGridFilters(written));
      await robot.uncover();

      final expected = written.copyWith(
        hiddenCategoryIds: hidingAllBut('mobility'),
        priorities: const {},
      );
      expect(await gridRow(tester), expected);
      expect((bloc.state as CalendarPageLoaded).filters, expected);
      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.shows('Leg day'), isFalse);
    });

    testWidgets('a filter owed across a link edit that took the page out of '
        "the group is paid into the Overview's own row, never the "
        "Calendar's, and the page keeps showing it (D19)", (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      final blocFilters = (bloc.state as CalendarPageLoaded).filters;
      var broken = true;
      counter.onStatement = (statement, args) =>
          broken &&
              !CapturedStatement(statement, args).isSelect &&
              args.contains(SettingsKeys.calendarGridFilters)
          ? Future<void>.error(StateError('store'))
          : null;
      await robot.pickCategories({'gym'});
      expect(robot.shows('Leg day'), isTrue);

      await robot.cover();
      broken = false;
      await settings.setCalendarViewLinks(CalendarViewLinks.none);
      await robot.uncover();

      expect(await gridRow(tester), gridHidingGym);
      expect((bloc.state as CalendarPageLoaded).filters, blocFilters);
      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Stretch class'), isFalse);
      expect(
        await ownRow(tester),
        CalendarGridFilters(hiddenCategoryIds: hidingAllBut('gym')).encode(),
      );
    });
  });

  group('the Calendar side', () {
    testWidgets('A filter row is written while its page is covered: a filter '
        'set on the Calendar shows on the Overview revealed, opened '
        'afterwards and after a restart', (tester) async {
      await storeLinks(linked);
      var robot = await openList(tester);
      expect(robot.shows('Leg day'), isTrue);

      // The Calendar's funnel writes its row while it covers the Overview.
      await robot.cover();
      await tester.runAsync(
        () => settings.setCalendarGridFilters(
          gridHidingGym.copyWith(missedOnly: true),
        ),
      );
      await robot.uncover();
      expect(
        await robot.shownFilter(),
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}, missedOnly: true),
      );

      robot = await restart(tester);
      expect(robot.filterBadge, '2');
      expect(
        await robot.shownFilter(),
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}, missedOnly: true),
      );
    });

    testWidgets('A filter row is written while its page is covered: a second '
        "Overview's pick shows on the Overview revealed", (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      expect(robot.shows('Leg day'), isFalse);

      await robot.cover();
      // The one edit a second Overview's pick runs, on the group's chain.
      await settings.setFilterGroupOverviewFilters(
        CalendarGridFilters(
          hiddenCategoryIds: hidingAllBut('gym'),
          missedOnly: true,
        ),
      );
      await robot.uncover();

      expect(
        await robot.shownFilter(),
        CalendarGridFilters(
          hiddenCategoryIds: hidingAllBut('gym'),
          missedOnly: true,
        ),
      );
      expect(
        await gridRow(tester),
        gridHidingGym.copyWith(
          hiddenCategoryIds: hidingAllBut('gym'),
          missedOnly: true,
        ),
      );
    });

    testWidgets('a return that finds only Missed only changed on the '
        "Calendar's row takes it", (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      expect(robot.shows('Stretch class'), isTrue);

      await robot.cover();
      await tester.runAsync(
        () => settings.setCalendarGridFilters(
          gridHidingGym.copyWith(missedOnly: true),
        ),
      );
      await robot.uncover();

      expect(robot.filterBadge, '2');
      expect(robot.shows('Stretch class'), isFalse);
    });

    testWidgets("the badge, a saved view's match and the switch to the "
        "Report read the group's filter", (tester) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(
        gridHidingGym.copyWith(hiddenCategoryIds: hidingAllBut('gym')),
      );
      await seedView('Gym', categoryIds: const {'gym'});
      final robot = await openList(tester);

      expect(robot.filterBadge, '1');
      expect(robot.viewsSelected, isTrue);
      final look = await lookHandedToReport(tester);
      expect(look?.categoryIds, {'gym'});
    });
  });

  group('leaving and joining', () {
    testWidgets('The Overview leaves the Calendar\'s group while the Calendar '
        'shows Missed only: an Overview open under the edit keeps Missed '
        'only until the app restarts; one opened later starts without it', (
      tester,
    ) async {
      await storeLinks(linked);
      await settings.setCalendarGridFilters(
        gridHidingGym.copyWith(missedOnly: true),
      );
      var robot = await openList(tester);
      expect((await robot.shownFilter()).missedOnly, isTrue);

      await robot.cover();
      await settings.setCalendarViewLinks(CalendarViewLinks.none);
      await robot.uncover();

      expect(
        await robot.shownFilter(),
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}, missedOnly: true),
      );

      robot = await restart(tester);
      expect(
        await robot.shownFilter(),
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
      );
    });

    testWidgets("Start with the Overview's filters while the Calendar shows "
        'Missed only: the group starts without it', (tester) async {
      await settings.setCalendarGridFilters(
        const CalendarGridFilters(missedOnly: true),
      );
      await settings.setCalendarOverviewFilters(
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
      );
      final robot = await openList(tester);

      await robot.cover();
      await settings.setCalendarViewLinks(linked, startWith: overview);
      await robot.uncover();

      expect(
        await robot.shownFilter(),
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
      );
      expect((await gridRow(tester)).missedOnly, isFalse);
    });

    testWidgets('The Calendar leaves a group of three (Overview ⇄ Report '
        'stays): the Overview shows what it showed, and its row takes the '
        "Calendar's narrowing axes but Missed only", (tester) async {
      await storeLinks(filterLinks([(calendar, overview), (overview, report)]));
      await settings.setCalendarGridFilters(
        gridHidingGym.copyWith(missedOnly: true),
      );
      final robot = await openList(tester);
      expect(robot.shows('Stretch class'), isFalse);

      await robot.cover();
      await settings.setCalendarViewLinks(filterLinks([(overview, report)]));
      await robot.uncover();

      expect(robot.filterBadge, '2');
      expect(
        await robot.shownFilter(),
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}, missedOnly: true),
      );
      expect(
        await ownRow(tester),
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}).encode(),
      );
      expect(await gridRow(tester), gridHidingGym.copyWith(missedOnly: true));
    });

    testWidgets('An unlinked Overview showing Missed only joins the '
        "Calendar's group: it takes the Calendar's stored Missed only", (
      tester,
    ) async {
      await settings.setCalendarGridFilters(gridHidingGym);
      final robot = await openList(tester);
      await robot.setMissedOnly(true);
      expect((await robot.shownFilter()).missedOnly, isTrue);

      await robot.cover();
      await settings.setCalendarViewLinks(linked, startWith: calendar);
      await robot.uncover();

      expect(
        await robot.shownFilter(),
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
      );
      expect(await gridRow(tester), gridHidingGym);
    });

    testWidgets('a held old list is never converted in the group: the '
        'catalogue and a link arriving under the cover drop it unstored, and '
        "the page takes the Calendar's row", (tester) async {
      CalendarCategories.updateCache(const []);
      await db.userSettingsDao.setValue(
        SettingsKeys.calendarOverviewCategories,
        'mobility',
      );
      const grid = CalendarGridFilters(priorities: {1});
      await settings.setCalendarGridFilters(grid);
      final robot = await openList(tester);
      expect(robot.shows('Leg day'), isFalse);
      expect(robot.shows('Stretch class'), isTrue);

      await robot.cover();
      CalendarCategories.updateCache(builtIns());
      await settings.setCalendarViewLinks(linked, startWith: calendar);
      // The return's settings read is held open, so the dependency change
      // of the reveal follows the catalogue first.
      final read = Completer<void>();
      var holding = true;
      counter.onStatement = (statement, args) =>
          holding &&
              CapturedStatement(statement, args).isSelect &&
              args.contains(SettingsKeys.calendarOverviewMode)
          ? read.future
          : null;
      await robot.uncover(settle: false);
      await tester.pump();
      holding = false;
      read.complete();
      await tester.pumpAndSettle();

      expect(await gridRow(tester), grid);
      expect(await ownRow(tester), isNull);
      expect(await robot.shownFilter(), grid);
    });

    group('the old list converted while the facade says "not" and the stored '
        'links say "group"', () {
      const grid = CalendarGridFilters(priorities: {1});

      /// The page holding the old list, then the links stored behind the
      /// facade's back and the catalogue published, which the next bloc
      /// state converts.
      Future<OverviewRobot> openHolding(WidgetTester tester) async {
        CalendarCategories.updateCache(const []);
        await db.userSettingsDao.setValue(
          SettingsKeys.calendarOverviewCategories,
          'mobility',
        );
        await settings.setCalendarGridFilters(grid);
        final robot = await openList(tester);
        expect(robot.shows('Leg day'), isFalse);
        await tester.runAsync(() => storeLinks(linked));
        CalendarCategories.updateCache(builtIns());
        return robot;
      }

      void bump() =>
          // ignore: invalid_use_of_visible_for_testing_member
          bloc.emit(
            CalendarPageLoaded(
              allEvents: [legDay, stretch],
              focusedDay: today,
              selectedDay: today,
              membershipRevision: 1,
            ),
          );

      testWidgets("the conversion writes neither row and the page takes the "
          "Calendar's", (tester) async {
        final robot = await openHolding(tester);

        bump();
        await tester.pumpAndSettle();

        expect(await gridRow(tester), grid);
        expect(await ownRow(tester), isNull);
        expect(await robot.shownFilter(), grid);
      });

      testWidgets('a filter the user set meanwhile stands over the answer', (
        tester,
      ) async {
        final robot = await openHolding(tester);
        // The conversion's edit is held at its read of the links.
        final read = Completer<void>();
        var holding = true;
        counter.onStatement = (statement, args) =>
            holding &&
                CapturedStatement(statement, args).isSelect &&
                args.contains(SettingsKeys.calendarViewLinks) &&
                !args.contains(SettingsKeys.calendarOverviewMode)
            ? read.future
            : null;

        bump();
        await tester.pumpAndSettle();
        holding = false;
        await robot.pickCategories({'gym'});
        read.complete();
        await tester.pumpAndSettle();

        final picked = CalendarGridFilters(
          hiddenCategoryIds: hidingAllBut('gym'),
        );
        expect(await robot.shownFilter(), picked);
        expect(await ownRow(tester), isNull);
        expect(await gridRow(tester), picked);
      });
    });

    testWidgets('A filter the Overview still owes, then a link edit puts it '
        "in the Calendar's group: paid at the return into the Calendar's "
        'row, Missed only with it; the last pick wins over the Start-with '
        "pick, as the Report's owed list does", (tester) async {
      final robot = await openList(tester);
      await robot.setMissedOnly(true);
      var broken = true;
      counter.onStatement = (statement, args) =>
          broken &&
              !CapturedStatement(statement, args).isSelect &&
              args.contains(SettingsKeys.calendarOverviewFilters)
          ? Future<void>.error(StateError('store'))
          : null;
      await robot.pickCategories({'gym'});
      final owed = CalendarGridFilters(
        hiddenCategoryIds: hidingAllBut('gym'),
        missedOnly: true,
      );
      expect(await robot.shownFilter(), owed);
      expect(await ownRow(tester), isNull);

      await robot.cover();
      broken = false;
      await tester.runAsync(
        () => settings.setCalendarGridFilters(
          gridHidingGym.copyWith(priorities: const {2}),
        ),
      );
      await settings.setCalendarViewLinks(linked, startWith: calendar);
      await robot.uncover();

      final expected = gridHidingGym.copyWith(
        hiddenCategoryIds: hidingAllBut('gym'),
        missedOnly: true,
      );
      expect(await gridRow(tester), expected);
      expect((bloc.state as CalendarPageLoaded).filters, expected);
      expect(await robot.shownFilter(), owed);
    });
  });

  testWidgets("Calendar ⇄ Overview ⇄ Report: the Overview's pick reaches the "
      "Report's derived list, and the Report's pick reaches the Overview", (
    tester,
  ) async {
    await storeLinks(filterLinks([(calendar, overview), (overview, report)]));
    await settings.setCalendarGridFilters(gridHidingGym);
    final robot = await openList(tester);

    await robot.pickCategories({'gym'});
    final group = (await tester.runAsync(
      () => settings.getCalendarReportSettings(today: today),
    ))!.filterGroup!;
    expect(group.owner, calendar);
    expect(
      CategoryAllowlist.forReportOfHidden(group.filters!.hiddenCategoryIds),
      {'gym'},
    );

    await robot.cover();
    await settings.setFilterGroupReportCategories({'mobility'});
    await robot.uncover();

    expect(robot.shows('Leg day'), isFalse);
    expect(robot.shows('Stretch class'), isTrue);
    expect(
      await gridRow(tester),
      gridHidingGym.copyWith(hiddenCategoryIds: hidingAllBut('mobility')),
    );
  });
}
