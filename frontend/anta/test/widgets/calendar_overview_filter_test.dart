import 'dart:async';

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/agenda_day_list_mode.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_filter_scope.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/overview_list_options.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/report_look.dart';
import 'package:anta/models/upcoming_agenda_filters.dart';
import 'package:anta/pages/calendar_report_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/alert_keep_notice.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/filter_preset_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_money_ledger_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/overview_view_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/event_agenda.dart';
import 'package:anta/widgets/calendar_filter_sheet.dart';
import 'package:anta/widgets/overview_options_sheet.dart';
import 'package:anta/widgets/overview_view_sheet.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import 'support/layout_errors.dart';
import 'support/overview_robot.dart';

/// The Overview narrowing by the Calendar's filter model
/// (`docs/calendar-linked-views-roadmap.md` §4.5): the old allowlist
/// converted once into a hidden set, held while no category is known, the
/// other axes applied to the list and the year tiles, and the filter's way
/// in from a saved view, a digest's look and a settings row written
/// elsewhere. Cases that §4.8 names carry its words.
void main() {
  late CalendarBloc bloc;
  late ImportExportBloc importExport;
  late AppDatabase db;
  late StatementCounter counter;
  late SettingsService settings;

  setUpAll(() => SharedPreferences.setMockInitialValues({}));

  final today = EventAgenda.dateOnly(DateTime.now());
  final year = today.year;

  /// The list's options as [openList] stores them: the holidays off.
  const options = OverviewListOptions(showHolidays: false);

  /// Three days of a gym series that ends on March 10.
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

  /// Over last year: the year scroll starts there while it is listed.
  final oldCourse = CalendarEvent(
    id: 'e3',
    title: 'Old course',
    categoryId: 'other',
    startDate: DateTime.utc(year - 1, 5, 1),
    endDate: DateTime.utc(year - 1, 5, 3),
    rule: const DailyRecurrence(),
  );

  List<CalendarCategory> builtIns({Set<String> archived = const {}}) => [
    for (final (index, seed) in CalendarCategories.builtInSeeds.indexed)
      CalendarCategory(
        id: seed.id,
        name: seed.kind.name,
        colorValue: seed.colorValue,
        iconKey: seed.iconKey,
        sortOrder: index,
        isBuiltIn: true,
        isHidden: archived.contains(seed.id),
      ),
  ];

  /// The hidden set that shows [id] alone among the built-ins.
  Set<String> hidingAllBut(String id) => {
    for (final seed in CalendarCategories.builtInSeeds)
      if (seed.id != id) seed.id,
  };

  /// [membershipRevision] tells a state apart from one with equal events,
  /// which the bloc would drop as unchanged; [occurrenceRevision] too, and
  /// moves nothing the store reads.
  void emit(
    List<CalendarEvent> events, {
    int membershipRevision = 0,
    int occurrenceRevision = 0,
  }) {
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(
      CalendarPageLoaded(
        allEvents: events,
        focusedDay: today,
        selectedDay: today,
        membershipRevision: membershipRevision,
        occurrenceRevision: occurrenceRevision,
      ),
    );
  }

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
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
    emit([legDay, stretch, oldCourse]);
  });

  tearDown(() async {
    await bloc.close();
    await importExport.close();
    AlertKeepNotice.instance.clearForTesting();
    AppNavigator.pendingOverviewLook.value = null;
    CalendarCategories.updateCache(const []);
    NoteMoneyLedgerService.reset();
    SettingsService.reset();
    OverviewViewService.reset();
    await db.close();
  });

  /// The list over this year, the holidays off as the setUp stores them.
  Future<OverviewRobot> openList(
    WidgetTester tester, {
    DateTime Function() clock = DateTime.now,
  }) async {
    final robot = OverviewRobot(tester);
    await robot.open(
      bloc: bloc,
      importExport: importExport,
      mode: AgendaDayListMode.list,
      period: OverviewYearPeriod(year),
      options: options,
      surface: const Size(412, 915),
      clock: clock,
    );
    await robot.finishResolving();
    return robot;
  }

  Future<void> storeLegacy(String csv) =>
      db.userSettingsDao.setValue(SettingsKeys.calendarOverviewCategories, csv);

  Future<void> storeRow(String raw) =>
      db.userSettingsDao.setValue(SettingsKeys.calendarOverviewFilters, raw);

  /// A row written while the page is covered, as another calendar page
  /// would write it — a second Overview, a linked page's pick.
  Future<void> storeRowLater(WidgetTester tester, CalendarGridFilters f) =>
      tester.runAsync(() => settings.setCalendarOverviewFilters(f));

  Future<String?> row(WidgetTester tester) => tester.runAsync<String?>(
    () => db.userSettingsDao.getValue(SettingsKeys.calendarOverviewFilters),
  );

  bool writesFilterRow(String statement, List<Object?> args) =>
      !statement.trimLeft().toUpperCase().startsWith('SELECT') &&
      args.contains(SettingsKeys.calendarOverviewFilters);

  /// How many times the filter row was written since the test began, by the
  /// page or by the test.
  int filterRowWrites() =>
      counter.captured.where((c) => writesFilterRow(c.sql, c.args)).length;

  /// Switches to the Report through the view menu and answers the look the
  /// switch handed it.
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

  /// A saved view of this year's list as [openList] shows it.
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

  /// A category of the partner's, shown here unless the test hides it.
  const night = CalendarCategory(
    id: 'p-night',
    name: 'Night shift',
    colorValue: 0xFF8E24AA,
    iconKey: 'work',
    sortOrder: 0,
    isBuiltIn: false,
    fromPartner: true,
  );

  final shift = CalendarEvent(
    id: 'p1',
    title: 'Night shift',
    categoryId: 'p-night',
    startDate: DateTime.utc(year, 3, 9),
    rule: const OneTimeRecurrence(),
    fromPartner: true,
  );

  Future<String?> legacy(WidgetTester tester) => tester.runAsync<String?>(
    () => db.userSettingsDao.getValue(SettingsKeys.calendarOverviewCategories),
  );

  group('the first read after the upgrade', () {
    testWidgets('an old list with no new row shows the same rows, writes the '
        'new row once with the hidden categories and leaves the old key; a '
        'category made afterwards is shown (D9)', (tester) async {
      await storeLegacy('mobility');

      var robot = await openList(tester);

      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.shows('Leg day'), isFalse);
      final converted = CalendarGridFilters(
        hiddenCategoryIds: hidingAllBut('mobility'),
      ).encode();
      expect(await row(tester), converted);
      expect(await legacy(tester), 'mobility');

      CalendarCategories.updateCache([
        ...builtIns(),
        const CalendarCategory(
          id: 'c-yoga',
          name: 'Yoga',
          colorValue: 0xFF5E35B1,
          iconKey: 'self_improvement',
          sortOrder: 20,
          isBuiltIn: false,
        ),
      ]);
      final salutation = CalendarEvent(
        id: 'e4',
        title: 'Sun salutation',
        categoryId: 'c-yoga',
        startDate: DateTime.utc(year, 3, 9),
        rule: const OneTimeRecurrence(),
      );
      emit([legDay, stretch, oldCourse, salutation]);
      await tester.pumpAndSettle();
      expect(robot.shows('Sun salutation'), isTrue);

      // Opened again, the row is the filter: the old list is not converted
      // a second time, which would hide the new category.
      await tester.pumpWidget(const SizedBox.shrink());
      robot = await openList(tester);
      expect(robot.shows('Sun salutation'), isTrue);
      expect(robot.shows('Leg day'), isFalse);
      expect(await row(tester), converted);
      expect(await legacy(tester), 'mobility');
    });

    testWidgets("The catalogue is not published at the Overview's first read: "
        'the old list narrows meanwhile, nothing is written until the '
        'catalogue arrives, then it is converted and written once', (
      tester,
    ) async {
      CalendarCategories.updateCache(const []);
      await storeLegacy('mobility');

      final robot = await openList(tester);

      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.shows('Leg day'), isFalse);
      expect(robot.filterBadge, '1');
      expect(await row(tester), isNull);
      expect(filterRowWrites(), 0);

      // The bloc's next state is where the page notices the catalogue.
      CalendarCategories.updateCache(builtIns());
      emit([legDay, stretch, oldCourse], membershipRevision: 1);
      await tester.pumpAndSettle();

      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.shows('Leg day'), isFalse);
      expect(robot.filterBadge, '1');
      final converted = CalendarGridFilters(
        hiddenCategoryIds: hidingAllBut('mobility'),
      ).encode();
      expect(await row(tester), converted);
      expect(await legacy(tester), 'mobility');
      expect(filterRowWrites(), 1);

      // Once: a later state, a catalogue published again and a return
      // write nothing more.
      CalendarCategories.updateCache(builtIns());
      emit([legDay, stretch, oldCourse], membershipRevision: 2);
      await tester.pumpAndSettle();
      await robot.cover();
      await robot.uncover();
      expect(filterRowWrites(), 1);
      expect(await row(tester), converted);
    });

    testWidgets("The Overview's row is written by a linked page while it still "
        'holds its old list: the row wins', (tester) async {
      CalendarCategories.updateCache(const []);
      await storeLegacy('mobility');
      final robot = await openList(tester);
      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.shows('Leg day'), isFalse);

      await robot.cover();
      CalendarCategories.updateCache(builtIns());
      await tester.runAsync(() async {
        await db.userSettingsDao.setValue(
          SettingsKeys.calendarViewLinks,
          CalendarViewLinks.of([
            CalendarViewLink(
              CalendarViewPage.overview,
              CalendarViewPage.report,
              filters: true,
            ),
          ]).encode(),
        );
        await settings.setFilterGroupReportCategories(const {'gym'});
      });
      final written = await row(tester);
      final writes = filterRowWrites();
      await robot.uncover();

      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Stretch class'), isFalse);
      expect(
        written,
        CalendarGridFilters(hiddenCategoryIds: hidingAllBut('gym')).encode(),
      );
      expect(await row(tester), written);
      expect(filterRowWrites(), writes);
      expect(await legacy(tester), 'mobility');
    });

    testWidgets('an empty old list and no row: nothing is written', (
      tester,
    ) async {
      final robot = await openList(tester);

      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.filterBadge, isNull);
      expect(await row(tester), isNull);
    });

    testWidgets('a stored {} is no filter: the old list is ignored', (
      tester,
    ) async {
      await storeLegacy('mobility');
      await storeRow('{}');

      final robot = await openList(tester);

      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.filterBadge, isNull);
      expect(await row(tester), '{}');
      expect(await legacy(tester), 'mobility');
    });
  });

  group('A category is archived', () {
    testWidgets('its rows stay shown while another category is hidden, and '
        "the Report's list holds it", (tester) async {
      CalendarCategories.updateCache(builtIns(archived: {'mobility'}));
      await storeRow(
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}).encode(),
      );

      final robot = await openList(tester);
      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.shows('Leg day'), isFalse);

      final look = await lookHandedToReport(tester);
      expect(look?.categoryIds, contains('mobility'));
      expect(look?.categoryIds, isNot(contains('gym')));
    });

    testWidgets('its rows go once it is hidden', (tester) async {
      CalendarCategories.updateCache(builtIns(archived: {'mobility'}));
      await storeRow('{}');

      final robot = await openList(tester);
      expect(robot.shows('Stretch class'), isTrue);

      await robot.cover();
      await storeRowLater(
        tester,
        const CalendarGridFilters(hiddenCategoryIds: {'mobility'}),
      );
      await robot.uncover();

      expect(robot.shows('Stretch class'), isFalse);
      expect(robot.shows('Leg day'), isTrue);
    });
  });

  testWidgets('A filter row is written while its page is covered: the row '
      'changed under a covered Overview is what the page shows on return', (
    tester,
  ) async {
    final robot = await openList(tester);
    expect(robot.shows('Leg day'), isTrue);

    await robot.cover();
    await storeRowLater(
      tester,
      const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
    );
    await robot.uncover();

    expect(robot.shows('Leg day'), isFalse);
    expect(robot.shows('Stretch class'), isTrue);
    expect(robot.filterBadge, '1');
  });

  group('Hide ended from the stored row', () {
    testWidgets('ended events leave the list and the year tiles', (
      tester,
    ) async {
      await storeRow(const CalendarGridFilters(hideEnded: true).encode());
      // March 10: Leg day ends today, the course ended last year.
      final robot = await openList(
        tester,
        clock: () => DateTime(year, 3, 10, 12),
      );

      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Old course'), isFalse);

      await robot.selectMode(AgendaDayListMode.year);
      await robot.finishResolving();
      expect(robot.navTitle, '$year');
      expect(
        robot.canGoPrevious,
        isFalse,
        reason: 'last year held only the ended course',
      );
    });

    testWidgets('a midnight roll that ends an event drops it', (tester) async {
      await storeRow(const CalendarGridFilters(hideEnded: true).encode());
      var now = DateTime(year, 3, 10, 23, 50);
      final robot = await openList(tester, clock: () => now);
      expect(robot.shows('Leg day'), isTrue);

      now = DateTime(year, 3, 11, 0, 10);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pumpAndSettle();

      expect(robot.shows('Leg day'), isFalse);
      expect(robot.shows('Stretch class'), isTrue);
    });
  });

  testWidgets('Money only from the stored row narrows, and follows the '
      "ledger's revision at the next catch-up", (tester) async {
    final groceries = CalendarEvent(
      id: 'm1',
      title: 'Groceries',
      categoryId: 'other',
      startDate: DateTime.utc(year, 3, 9),
      rule: const OneTimeRecurrence(),
      noteId: 'n1',
    );
    final rent = CalendarEvent(
      id: 'm2',
      title: 'Rent',
      categoryId: 'other',
      startDate: DateTime.utc(year, 3, 9),
      rule: const OneTimeRecurrence(),
      noteId: 'n2',
    );
    NoteMoneyLedgerService.seedForTesting({
      'n1': (balance: -4200, net: -4200, title: 'Shop', fromPartner: false),
    });
    emit([stretch, groceries, rent]);
    await storeRow(const CalendarGridFilters(moneyOnly: true).encode());

    final robot = await openList(tester);
    expect(robot.shows('Groceries'), isTrue);
    expect(robot.shows('Rent'), isFalse);
    expect(robot.shows('Stretch class'), isFalse);

    await robot.cover();
    NoteMoneyLedgerService.seedForTesting({
      'n1': (balance: -4200, net: -4200, title: 'Shop', fromPartner: false),
      'n2': (balance: -90000, net: -90000, title: 'Flat', fromPartner: false),
    });
    await robot.uncover();

    expect(robot.shows('Groceries'), isTrue);
    expect(robot.shows('Rent'), isTrue);
  });

  group('saved views', () {
    const oneOffs = CalendarGridFilters(eventType: AgendaEventType.oneTime);

    testWidgets('a view with other axes applies them and is in use only '
        'while they match; a view with none clears them', (tester) async {
      final narrow = await seedView('One-offs', otherAxes: oneOffs);
      final plain = await seedView('Everything');
      final robot = await openList(tester);

      await robot.applyView(narrow);
      await tester.pumpAndSettle();
      expect(robot.shows('Leg day'), isFalse);
      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.viewsSelected, isTrue);
      expect(robot.filterBadge, '1');
      expect(await row(tester), oneOffs.encode());

      // The same categories under another axis: no view is this list.
      await robot.cover();
      await storeRowLater(
        tester,
        const CalendarGridFilters(eventType: AgendaEventType.recurring),
      );
      await robot.uncover();
      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Stretch class'), isFalse);
      expect(robot.viewsSelected, isFalse);

      await robot.applyView(plain);
      await tester.pumpAndSettle();
      expect(robot.shows('Leg day'), isTrue);
      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.viewsSelected, isTrue);
      expect(robot.filterBadge, isNull);
      expect(await row(tester), '{}');
    });
  });

  testWidgets("a digest's look clears the other axes and stores the filter", (
    tester,
  ) async {
    await storeRow(
      const CalendarGridFilters(eventType: AgendaEventType.oneTime).encode(),
    );
    final robot = await openList(tester);
    expect(robot.shows('Leg day'), isFalse);

    AppNavigator.pendingOverviewLook.value = (
      start: DateTime.utc(year, 3, 1),
      end: DateTime.utc(year, 3, 31),
      categoryIds: const {'gym'},
    );
    await tester.pumpAndSettle();

    expect(robot.shows('Leg day'), isTrue);
    expect(robot.shows('Stretch class'), isFalse);
    expect(
      await row(tester),
      CalendarGridFilters(hiddenCategoryIds: hidingAllBut('gym')).encode(),
    );
  });

  testWidgets("the Filters sheet's categories replace the hidden set alone: "
      'the other axes stay', (tester) async {
    await storeRow(
      const CalendarGridFilters(eventType: AgendaEventType.oneTime).encode(),
    );
    final robot = await openList(tester);

    await robot.pickCategories({'gym', 'mobility'});

    expect(robot.shows('Stretch class'), isTrue);
    expect(robot.shows('Leg day'), isFalse);
    final stored = CalendarGridFilters.decode((await row(tester))!);
    expect(stored.eventType, AgendaEventType.oneTime);
    expect(stored.hiddenCategoryIds, {
      for (final id in hidingAllBut('gym'))
        if (id != 'mobility') id,
    });
  });

  testWidgets('the badge counts axes, the categories once, and nothing for a '
      'filter that narrows nothing', (tester) async {
    await storeRow(
      const CalendarGridFilters(
        hiddenCategoryIds: {'gym', 'cardio'},
        priorities: {1},
        trackedOnly: true,
      ).encode(),
    );
    final robot = await openList(tester);
    expect(robot.filterBadge, '3');

    await robot.cover();
    await storeRowLater(tester, CalendarGridFilters.none);
    await robot.uncover();
    expect(robot.filterBadge, isNull);
    expect(robot.filterSelected, isFalse);
  });

  testWidgets('A hidden set whose ids no category holds here: the badge '
      'counts it, nothing is hidden', (tester) async {
    await storeRow(
      const CalendarGridFilters(hiddenCategoryIds: {'p-gone'}).encode(),
    );

    final robot = await openList(tester);

    expect(robot.filterBadge, '1');
    expect(robot.shows('Leg day'), isTrue);
    expect(robot.shows('Stretch class'), isTrue);
  });

  testWidgets("An old list converted while a partner's category is hidden on "
      'this phone: it is not hidden, and shows once the phone shows it', (
    tester,
  ) async {
    CalendarCategories.updateCache([...builtIns(), night]);
    CalendarCategories.updatePartnerHidden({night.id});
    addTearDown(() => CalendarCategories.updatePartnerHidden(const {}));
    await storeLegacy('gym');

    final robot = await openList(tester);
    expect(
      await row(tester),
      CalendarGridFilters(hiddenCategoryIds: hidingAllBut('gym')).encode(),
    );

    // Shown here again: the event service hands its events back.
    CalendarCategories.updatePartnerHidden(const {});
    emit([legDay, stretch, oldCourse, shift], membershipRevision: 1);
    await tester.pumpAndSettle();

    expect(robot.shows('Night shift'), isTrue);
    expect(robot.shows('Leg day'), isTrue);
    expect(robot.shows('Stretch class'), isFalse);
  });

  testWidgets("A partner's categories in the hidden set: the Overview honours "
      "them as the grid does, and a partner's shown category's event stays", (
    tester,
  ) async {
    const day = CalendarCategory(
      id: 'p-day',
      name: 'Day shift',
      colorValue: 0xFF00897B,
      iconKey: 'work',
      sortOrder: 1,
      isBuiltIn: false,
      fromPartner: true,
    );
    final dayShift = CalendarEvent(
      id: 'p2',
      title: 'Day shift',
      categoryId: 'p-day',
      startDate: DateTime.utc(year, 3, 10),
      rule: const OneTimeRecurrence(),
      fromPartner: true,
    );
    CalendarCategories.updateCache([...builtIns(), night, day]);
    await storeRow(
      const CalendarGridFilters(hiddenCategoryIds: {'p-night'}).encode(),
    );
    emit([legDay, stretch, oldCourse, shift, dayShift]);

    final robot = await openList(tester);

    expect(robot.shows('Night shift'), isFalse);
    expect(robot.shows('Day shift'), isTrue);
    expect(robot.shows('Leg day'), isTrue);
    expect(robot.shows('Stretch class'), isTrue);
  });

  group('the return', () {
    testWidgets('a filter changed while a return still waits for an earlier '
        'write of the page stands, and is what the row holds afterwards', (
      tester,
    ) async {
      final robot = await openList(tester);
      final release = Completer<void>();
      var holding = true;
      counter.onStatement = (statement, args) {
        if (!holding || !writesFilterRow(statement, args)) return null;
        holding = false;
        return release.future;
      };

      await robot.pickCategories({'gym', 'mobility'});
      await robot.cover();
      await robot.uncover();
      // The return waits behind the held write; the filter changes meanwhile.
      await robot.pickCategories({'mobility'});
      release.complete();
      await tester.pumpAndSettle();

      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.shows('Leg day'), isFalse);
      expect(
        await row(tester),
        CalendarGridFilters(
          hiddenCategoryIds: hidingAllBut('mobility'),
        ).encode(),
      );
    });

    testWidgets('the catalogue is published while the page is covered and no '
        'state arrives: the held list is converted, written and what narrows '
        'the rows', (tester) async {
      CalendarCategories.updateCache(const []);
      await storeLegacy('mobility');
      final robot = await openList(tester);
      expect(await row(tester), isNull);

      await robot.cover();
      CalendarCategories.updateCache(builtIns());
      await robot.uncover();

      expect(
        await row(tester),
        CalendarGridFilters(
          hiddenCategoryIds: hidingAllBut('mobility'),
        ).encode(),
      );
      expect(filterRowWrites(), 1);
      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.shows('Leg day'), isFalse);
      expect(robot.filterBadge, '1');
    });
  });

  testWidgets('a held list is converted when the catalogue arrives with a '
      'dependency change and no bloc state', (tester) async {
    CalendarCategories.updateCache(const []);
    await storeLegacy('mobility');
    final robot = await openList(tester);
    expect(await row(tester), isNull);

    CalendarCategories.updateCache(builtIns());
    await robot.switchLocale(
      const Locale('de'),
      bloc: bloc,
      importExport: importExport,
    );
    await tester.pumpAndSettle();

    expect(
      await row(tester),
      CalendarGridFilters(hiddenCategoryIds: hidingAllBut('mobility')).encode(),
    );
    expect(robot.shows('Stretch class'), isTrue);
    expect(robot.shows('Leg day'), isFalse);
  });

  testWidgets("the search's category labels follow a new locale", (
    tester,
  ) async {
    final robot = await openList(tester);
    await robot.switchLocale(
      const Locale('de'),
      bloc: bloc,
      importExport: importExport,
    );
    await tester.pumpAndSettle();

    // Gym is "Training" in German, a word no row holds.
    await robot.typeQuery('Training');

    expect(robot.shows('Leg day'), isTrue);
    expect(robot.shows('Stretch class'), isFalse);
  });

  testWidgets('Money only with the page in front: a ledger move is taken '
      'with the next bloc state, though nothing else it reads moved', (
    tester,
  ) async {
    final groceries = CalendarEvent(
      id: 'm1',
      title: 'Pay groceries',
      categoryId: 'other',
      startDate: DateTime.utc(year, 3, 9),
      rule: const OneTimeRecurrence(),
      noteId: 'n1',
    );
    final rent = CalendarEvent(
      id: 'm2',
      title: 'Pay rent',
      categoryId: 'other',
      startDate: DateTime.utc(year, 3, 9),
      rule: const OneTimeRecurrence(),
      noteId: 'n2',
    );
    NoteMoneyLedgerService.seedForTesting({
      'n1': (balance: -4200, net: -4200, title: 'Shop', fromPartner: false),
    });
    final events = [stretch, groceries, rent];
    emit(events);
    await storeRow(const CalendarGridFilters(moneyOnly: true).encode());
    final robot = await openList(tester);
    // Under a live query an occurrence revision is a state the page takes
    // with its list and its revisions unmoved: it keeps the store.
    await robot.typeQuery('pay');
    expect(robot.shows('Pay groceries'), isTrue);
    expect(robot.shows('Pay rent'), isFalse);

    NoteMoneyLedgerService.seedForTesting({
      'n1': (balance: -4200, net: -4200, title: 'Shop', fromPartner: false),
      'n2': (balance: -90000, net: -90000, title: 'Flat', fromPartner: false),
    });
    emit(events, occurrenceRevision: 1);
    await tester.pumpAndSettle();

    expect(robot.shows('Pay groceries'), isTrue);
    expect(robot.shows('Pay rent'), isTrue);
  });

  group('No category is known yet and the stored filter hides some', () {
    /// Every built-in but Gym, as a list.
    final allButGym = {
      for (final seed in CalendarCategories.builtInSeeds)
        if (seed.id != 'gym') seed.id,
    };

    Future<OverviewRobot> openUnknown(WidgetTester tester) async {
      CalendarCategories.updateCache(const []);
      await storeRow(
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}).encode(),
      );
      await seedView('Everything');
      await seedView('No gym', categoryIds: allButGym);
      return openList(tester);
    }

    testWidgets('nothing is in use, both buttons wait, the switch hands the '
        'Report no look', (tester) async {
      final robot = await openUnknown(tester);

      expect(robot.shows('Leg day'), isFalse);
      expect(robot.shows('Stretch class'), isTrue);
      expect(robot.filterBadge, '1');
      expect(robot.filterEnabled, isFalse);
      expect(robot.viewsEnabled, isFalse);
      expect(robot.viewsSelected, isFalse);
      expect(await lookHandedToReport(tester), isNull);
    });

    testWidgets('List options, which holds no category, opens meanwhile', (
      tester,
    ) async {
      final robot = await openUnknown(tester);

      await robot.openOptions();

      expect(robot.options.isOpen, isTrue);
    });

    testWidgets('once the catalogue arrives the buttons are live and a view '
        'that matches is in use', (tester) async {
      final robot = await openUnknown(tester);

      CalendarCategories.updateCache(builtIns());
      emit([legDay, stretch, oldCourse], membershipRevision: 1);
      await tester.pumpAndSettle();

      expect(robot.filterEnabled, isTrue);
      expect(robot.viewsEnabled, isTrue);
      expect(robot.viewsSelected, isTrue);
      expect(robot.shows('Leg day'), isFalse);
      expect(robot.shows('Stretch class'), isTrue);
    });
  });

  /// S4b of `docs/calendar-linked-views-roadmap.md`: the Calendar's Filters
  /// sheet on the Overview's bar (§10.7, O), the list options behind the ⋮
  /// (P), Missed only an axis of the filter (D34).
  group("the Filter button and the Calendar's Filters sheet", () {
    testWidgets('the bar reads Saved views, Filter, ⋮; the Saved views glyph '
        'is the same in every state', (tester) async {
      final view = await seedView('Everything');
      final robot = await openList(tester);

      expect(
        robot.barButtonLeft(SemanticsIds.overviewViewsOpen),
        lessThan(robot.barButtonLeft(SemanticsIds.overviewFilterOpen)),
      );
      expect(
        robot.barButtonLeft(SemanticsIds.overviewFilterOpen),
        lessThan(robot.barButtonLeft(SemanticsIds.calendarMore)),
      );
      expect(find.byTooltip('Filter overview'), findsOneWidget);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.overviewOptionsOpen),
        findsNothing,
        reason: 'the list options live behind the ⋮',
      );

      IconData viewsGlyph() => tester
          .widget<Icon>(
            find.descendant(
              of: find.bySemanticsIdentifier(SemanticsIds.overviewViewsOpen),
              matching: find.byType(Icon),
            ),
          )
          .icon!;
      expect(viewsGlyph(), Icons.bookmarks_outlined);
      await robot.applyView(view);
      await tester.pumpAndSettle();
      expect(robot.viewsSelected, isTrue);
      expect(viewsGlyph(), Icons.bookmarks_outlined);
    });

    testWidgets("the ⋮ menu opens on List options, then the Calendar's "
        'entries', (tester) async {
      final robot = await openList(tester);
      await robot.openMore();

      expect(robot.moreMenuIds.first, SemanticsIds.overviewOptionsOpen);
      expect(find.byType(PopupMenuDivider), findsWidgets);
    });

    for (final (name, filter) in const [
      ('priorities', CalendarGridFilters(priorities: {1})),
      ('event type', CalendarGridFilters(eventType: AgendaEventType.oneTime)),
      ('timing', CalendarGridFilters(timing: CalendarEventTiming.timed)),
      ('tracked', CalendarGridFilters(trackedOnly: true)),
      ('linked notes', CalendarGridFilters(linkedNotesOnly: true)),
      ('money', CalendarGridFilters(moneyOnly: true)),
      ('with a description', CalendarGridFilters(withDescriptionOnly: true)),
      ('counted', CalendarGridFilters(countedOnly: true)),
      ('hide ended', CalendarGridFilters(hideEnded: true)),
    ]) {
      testWidgets('the badge counts the $name axis and the funnel fills', (
        tester,
      ) async {
        await storeRow(filter.encode());
        final robot = await openList(tester);

        expect(robot.filterBadge, '1');
        expect(robot.filterSelected, isTrue);
        expect(robot.filterGlyph, Icons.filter_alt_rounded);
      });
    }

    testWidgets("the sheet opens in the Overview's scope on the page's "
        'filter, and its ✕ changes nothing', (tester) async {
      const oneOffs = CalendarGridFilters(eventType: AgendaEventType.oneTime);
      await storeRow(oneOffs.encode());
      final robot = await openList(tester);

      await robot.openFilter();
      expect(robot.filterSheet.scope, CalendarFilterScope.overview);
      expect(robot.filterSheet.initialFilters, oneOffs);
      await robot.setFilterMissed(true);
      await robot.closeFilter();

      expect(robot.filterOpen, isFalse);
      expect(robot.filterBadge, '1');
      expect(await row(tester), oneOffs.encode());
    });

    testWidgets('Missed only applied from the sheet badges the button, writes '
        'no row of its own (D28) and stops a view matching; a stored axis '
        'beside it is written without it', (tester) async {
      await seedView('Everything');
      final robot = await openList(tester);
      expect(robot.viewsSelected, isTrue);
      final before = await row(tester);

      await robot.setMissedOnly(true);

      expect(robot.filterBadge, '1');
      expect(robot.viewsSelected, isFalse);
      expect((await robot.shownFilter()).missedOnly, isTrue);
      expect(await row(tester), before);

      await robot.pickCategories({'gym'});
      expect(robot.filterBadge, '2');
      expect(
        await row(tester),
        CalendarGridFilters(hiddenCategoryIds: hidingAllBut('gym')).encode(),
      );
    });

    testWidgets('a view saved with Missed only applies it, is in use while it '
        'holds, and leaves the stored row without it', (tester) async {
      final missed = await seedView(
        'Missed',
        otherAxes: const CalendarGridFilters(missedOnly: true),
      );
      final robot = await openList(tester);
      final before = await row(tester);

      await robot.applyView(missed);
      await tester.pumpAndSettle();
      expect(robot.filterBadge, '1');
      expect(robot.viewsSelected, isTrue);
      expect(await row(tester), before);

      await robot.setMissedOnly(false);
      expect(robot.filterBadge, isNull);
      expect(robot.viewsSelected, isFalse);
    });

    testWidgets('an old list still held: the Filter button waits; once the '
        'catalogue converts it the button is live, the sheet opens on the '
        'converted set, and the row is the conversion', (tester) async {
      CalendarCategories.updateCache(const []);
      await storeLegacy('mobility');
      final robot = await openList(tester);
      expect(robot.filterEnabled, isFalse);
      expect(robot.filterBadge, '1');
      expect(await row(tester), isNull);

      CalendarCategories.updateCache(builtIns());
      emit([legDay, stretch, oldCourse], membershipRevision: 1);
      await tester.pumpAndSettle();

      final converted = CalendarGridFilters(
        hiddenCategoryIds: hidingAllBut('mobility'),
      );
      expect(robot.filterEnabled, isTrue);
      expect(await row(tester), converted.encode());
      expect(await robot.shownFilter(), converted);
      expect(await row(tester), converted.encode());
    });

    testWidgets('a Missed only toggled while a return reads the settings is '
        'no change of the stored filter: the row written elsewhere is taken', (
      tester,
    ) async {
      const oneOffs = CalendarGridFilters(eventType: AgendaEventType.oneTime);
      final robot = await openList(tester);
      await robot.cover();
      await storeRowLater(tester, oneOffs);
      // The return's one-statement read of the page's settings waits here.
      final release = Completer<void>();
      var holding = true;
      counter.onStatement = (statement, args) {
        if (!holding ||
            !statement.trimLeft().toUpperCase().startsWith('SELECT') ||
            !args.contains(SettingsKeys.calendarOverviewFilters)) {
          return null;
        }
        holding = false;
        return release.future;
      };
      await robot.uncover();
      expect(holding, isFalse, reason: 'the return is reading');

      await robot.setMissedOnly(true);
      release.complete();
      await tester.pumpAndSettle();

      expect(await robot.shownFilter(), oneOffs.copyWith(missedOnly: true));
      expect(robot.filterBadge, '2');
    });

    testWidgets('while the Filters sheet waits for its saved filters, Saved '
        'views and List options open nothing under it', (tester) async {
      CalendarFilterSheet.presetService = () =>
          Completer<FilterPresetService>().future;
      addTearDown(
        () =>
            CalendarFilterSheet.presetService = FilterPresetService.getInstance,
      );
      final robot = await openList(tester);

      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.overviewFilterOpen),
      );
      await tester.pump();
      expect(robot.filterOpen, isFalse, reason: 'it waits for the presets');

      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.overviewViewsOpen),
      );
      await tester.pump();
      expect(find.byType(OverviewViewSheet), findsNothing);

      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.calendarMore));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.overviewOptionsOpen),
      );
      await tester.pump();
      expect(find.byType(OverviewOptionsSheet), findsNothing);

      // Past the wait the Filters sheet opens, alone.
      await tester.pumpAndSettle();
      expect(robot.filterOpen, isTrue);
      expect(find.byType(OverviewViewSheet), findsNothing);
      expect(find.byType(OverviewOptionsSheet), findsNothing);
    });

    testWidgets('until the first settings read lands, Filter and Saved views '
        'are disabled and List options opens nothing; once it lands all '
        'three open', (tester) async {
      await seedView('Everything');
      // The opening's one-statement read of the page's settings waits here.
      final release = Completer<void>();
      var holding = true;
      counter.onStatement = (statement, args) {
        if (!holding ||
            !statement.trimLeft().toUpperCase().startsWith('SELECT') ||
            !args.contains(SettingsKeys.calendarOverviewFilters)) {
          return null;
        }
        holding = false;
        return release.future;
      };
      final robot = OverviewRobot(tester);
      await robot.open(
        bloc: bloc,
        importExport: importExport,
        mode: AgendaDayListMode.list,
        period: OverviewYearPeriod(year),
        options: options,
        surface: const Size(412, 915),
      );
      expect(holding, isFalse, reason: 'the opening is reading');

      expect(robot.filterEnabled, isFalse);
      expect(robot.viewsEnabled, isFalse);
      // A spinner turns while the read waits, so nothing here settles.
      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.calendarMore));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));
      await tester.tap(
        find.bySemanticsIdentifier(SemanticsIds.overviewOptionsOpen),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(OverviewOptionsSheet), findsNothing);

      release.complete();
      await tester.pumpAndSettle();

      expect(robot.filterEnabled, isTrue);
      expect(robot.viewsEnabled, isTrue);
      await robot.openFilter();
      expect(robot.filterOpen, isTrue);
      await robot.closeFilter();
      await robot.openOptions();
      expect(find.byType(OverviewOptionsSheet), findsOneWidget);
    });

    testWidgets('List options opens under Missed only with the layer rows '
        'dimmed, and live in Year mode', (tester) async {
      final robot = await openList(tester);
      await robot.setMissedOnly(true);

      await robot.openOptions();
      expect(robot.options.enabled(SemanticsIds.overviewShowHolidays), isFalse);
      await robot.options.close();

      await robot.selectMode(AgendaDayListMode.year);
      await robot.openOptions();
      expect(robot.options.enabled(SemanticsIds.overviewShowHolidays), isTrue);
    });

    testWidgets("a Missed only some other writer put into the Overview's own "
        'row is dropped on read, at the opening and on a return', (
      tester,
    ) async {
      const oneOffs = CalendarGridFilters(eventType: AgendaEventType.oneTime);
      await storeRow(oneOffs.copyWith(missedOnly: true).encode());
      final robot = await openList(tester);

      expect(robot.filterBadge, '1');
      expect(await robot.shownFilter(), oneOffs);

      await robot.cover();
      await storeRowLater(
        tester,
        const CalendarGridFilters(trackedOnly: true, missedOnly: true),
      );
      await robot.uncover();

      expect(robot.filterBadge, '1');
      expect(
        await robot.shownFilter(),
        const CalendarGridFilters(trackedOnly: true),
      );
    });

    testWidgets('a return keeps Missed only while it takes the row written '
        'elsewhere', (tester) async {
      const oneOffs = CalendarGridFilters(eventType: AgendaEventType.oneTime);
      final robot = await openList(tester);
      await robot.setMissedOnly(true);

      await robot.cover();
      await storeRowLater(tester, oneOffs);
      await robot.uncover();

      expect(robot.filterBadge, '2');
      expect(await robot.shownFilter(), oneOffs.copyWith(missedOnly: true));
    });

    testWidgets('Missed only is off on a cold start', (tester) async {
      var robot = await openList(tester);
      await robot.setMissedOnly(true);
      // A narrowing pick after it writes the row while Missed only is on, so
      // the row would carry it back were it stored.
      await robot.pickCategories({'gym'});
      expect(robot.filterBadge, '2');
      expect(
        await row(tester),
        CalendarGridFilters(hiddenCategoryIds: hidingAllBut('gym')).encode(),
      );

      await tester.pumpWidget(const SizedBox.shrink());
      robot = await openList(tester);

      expect(robot.filterBadge, '1');
      expect((await robot.shownFilter()).missedOnly, isFalse);
    });

    testWidgets("a digest's look clears Missed only", (tester) async {
      final robot = await openList(tester);
      await robot.setMissedOnly(true);

      AppNavigator.pendingOverviewLook.value = (
        start: DateTime.utc(year, 3, 1),
        end: DateTime.utc(year, 3, 31),
        categoryIds: const {'gym'},
      );
      await tester.pumpAndSettle();

      expect((await robot.shownFilter()).missedOnly, isFalse);
      expect(robot.filterBadge, '1', reason: 'the categories alone');
    });

    for (final locale in const [Locale('en'), Locale('de'), Locale('ro')]) {
      testWidgets('the title stays whole beside the three buttons at 360 × '
          '780, ${locale.languageCode}, text ×2.0', (tester) async {
        // Real glyphs: the test font's square ones are far wider than a
        // phone's Roboto, and would ellipsize any title at this scale.
        await tester.runAsync(loadGoldenFonts);
        final robot = OverviewRobot(tester);
        final errors = await layoutErrorsDuring(() async {
          await robot.open(
            bloc: bloc,
            importExport: importExport,
            mode: AgendaDayListMode.list,
            period: OverviewYearPeriod(year),
            options: options,
            locale: locale,
            textScale: 2.0,
            surface: const Size(360, 780),
          );
          await robot.finishResolving();
        });
        expect(errors, isEmpty);

        final title = find.bySemanticsIdentifier(SemanticsIds.calendarViewMenu);
        final paragraphs = find.descendant(
          of: title,
          matching: find.byType(RichText),
        );
        expect(paragraphs, findsWidgets);
        for (final element in paragraphs.evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          expect(paragraph.didExceedMaxLines, isFalse);
        }
        expect(
          tester.getRect(title).right,
          lessThanOrEqualTo(
            robot.barButtonLeft(SemanticsIds.overviewViewsOpen),
          ),
        );
      });
    }
  });
}
