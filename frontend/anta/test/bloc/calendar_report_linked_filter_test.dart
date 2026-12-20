import 'dart:async';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_report/calendar_report_bloc.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/upcoming_agenda_filters.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_report_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/category_allowlist.dart';

import '../database/support/db_test_support.dart';

/// The Report in a filter group (`docs/calendar-linked-views-roadmap.md`
/// §4.2, §4.4, D3, D30): its list is derived from the group owner's hidden
/// set, and a pick — a look's categories included — writes the owner's row.
/// The cases named by §4.8 carry its words.
void main() {
  late AppDatabase db;
  late SettingsService settings;
  late CalendarBloc calendar;

  // A Friday.
  final now = DateTime(2026, 10, 30, 10);

  const calendarPage = CalendarViewPage.calendar;
  const overview = CalendarViewPage.overview;
  const report = CalendarViewPage.report;
  const none = CategoryAllowlist.noCategory;

  final calendarAndReport = CalendarViewLinks.of([
    CalendarViewLink(calendarPage, report, filters: true),
  ]);
  final overviewAndReport = CalendarViewLinks.of([
    CalendarViewLink(overview, report, filters: true),
  ]);

  CalendarCategory category(
    String id, {
    bool fromPartner = false,
    bool isHidden = false,
    bool isBuiltIn = false,
  }) => CalendarCategory(
    id: id,
    name: id,
    colorValue: 0xFF1E88E5,
    iconKey: 'event',
    sortOrder: 0,
    isBuiltIn: isBuiltIn,
    isHidden: isHidden,
    fromPartner: fromPartner,
  );

  /// Mine: Other and Gym (built-ins), c0, and the archived c-old — with
  /// [extra] beside them, and c0 archived when [c0Archived]. Theirs: p0.
  void publish({
    bool c0Archived = false,
    List<CalendarCategory> extra = const [],
  }) {
    CalendarCategories.updateCache([
      category('other', isBuiltIn: true),
      category('gym', isBuiltIn: true),
      category('c0', isHidden: c0Archived),
      category('c-old', isHidden: true),
      ...extra,
      category('p0', fromPartner: true),
    ]);
  }

  CalendarEvent daily(String id, String categoryId, {int priority = 3}) =>
      CalendarEvent(
        id: id,
        title: id,
        categoryId: categoryId,
        priority: priority,
        startDate: DateTime.utc(2026, 1, 1),
        rule: const DailyRecurrence(),
      );

  final events = [
    daily('gym', 'gym'),
    daily('run', 'c0', priority: 1),
    daily('old', 'c-old'),
  ];

  CalendarPageLoaded loaded({int membershipRevision = 0}) => CalendarPageLoaded(
    allEvents: events,
    focusedDay: DateTime.utc(2026, 10, 30),
    selectedDay: DateTime.utc(2026, 10, 30),
    membershipRevision: membershipRevision,
  );

  setUpAll(() => driftRuntimeOptions.dontWarnAboutMultipleDatabases = true);

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    publish();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    calendar = CalendarBloc(service: Completer<CalendarEventService>().future);
  });

  tearDown(() async {
    await calendar.close();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    CalendarCategories.updatePartnerHidden(const {});
    CalendarCategories.updateCache(const []);
    await db.close();
  });

  CalendarReportBloc build() => CalendarReportBloc(
    service: CalendarReportService(),
    calendar: calendar,
    settings: settings,
    clock: () => now,
    // No binding here: a fold waits on nothing but the event queue.
    nextFrame: () async {},
  );

  /// Opens [bloc] over the loaded calendar and waits for its first report.
  Future<void> open(
    CalendarReportBloc bloc, {
    ReportOpened opened = const ReportOpened(),
  }) async {
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(loaded());
    bloc.add(opened);
    await pumpEventQueue();
    expect(bloc.state, isA<ReportReady>());
  }

  Future<void> settle(CalendarReportBloc bloc, ReportEvent event) async {
    bloc.add(event);
    await pumpEventQueue();
  }

  /// The report page's own return: its route back in front.
  Future<void> reveal(CalendarReportBloc bloc) async {
    bloc.askAgain(revealed: true);
    await pumpEventQueue();
  }

  ReportReady ready(CalendarReportBloc bloc) => bloc.state as ReportReady;

  /// The categories the report on screen counts events under.
  Set<String> counted(CalendarReportBloc bloc) => {
    for (final group in ready(bloc).report.categories) group.categoryId,
  };

  Future<void> storeLinks(CalendarViewLinks links) => db.userSettingsDao
      .setValue(SettingsKeys.calendarViewLinks, links.encode());

  Future<CalendarGridFilters?> storedGrid() async {
    final raw = await db.userSettingsDao.getValue(
      SettingsKeys.calendarGridFilters,
    );
    return raw == null ? null : CalendarGridFilters.decode(raw);
  }

  Future<CalendarGridFilters?> storedOverview() async {
    final raw = await db.userSettingsDao.getValue(
      SettingsKeys.calendarOverviewFilters,
    );
    return raw == null ? null : CalendarGridFilters.decode(raw);
  }

  Future<String?> storedReportList() =>
      db.userSettingsDao.getValue(SettingsKeys.reportCategoryIds);

  test('No link stored: the stored list is the Report\'s, a pick writes its '
      'key alone, neither filter row is touched', () async {
    await settings.setCalendarReportCategories({'gym'});
    await settings.setCalendarGridFilters(
      const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
    );
    final bloc = build();
    addTearDown(bloc.close);

    await open(bloc);
    expect(ready(bloc).categoryIds, {'gym'});
    expect(counted(bloc), {'gym'});

    await settle(bloc, const ReportCategoriesPicked({'c0'}));

    expect(ready(bloc).categoryIds, {'c0'});
    expect(await storedReportList(), 'c0');
    expect(
      await storedGrid(),
      const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
    );
    expect(await storedOverview(), isNull);
    expect(calendar.state, loaded());
  });

  group('the Calendar as owner', () {
    const grid = CalendarGridFilters(
      hiddenCategoryIds: {'gym', 'p0'},
      priorities: {1},
      hideEnded: true,
      showHolidays: false,
      panelShowsAll: true,
    );

    test('the Report counts what the grid shows of mine; a pick writes '
        'calendar_grid_filters with the other axes, the layers and the '
        "partner's part as they stood, dispatches it and persists the "
        'Report\'s key', () async {
      await storeLinks(calendarAndReport);
      await settings.setCalendarGridFilters(grid);
      await settings.setCalendarReportCategories({'c-old'});
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);
      expect(ready(bloc).categoryIds, {'other', 'c0', 'c-old'});
      expect(counted(bloc), {'c0', 'c-old'});

      await settle(bloc, const ReportCategoriesPicked({'gym'}));

      final written = grid.copyWith(
        hiddenCategoryIds: {'p0', 'other', 'c0', 'c-old'},
      );
      expect(await storedGrid(), written);
      expect((calendar.state as CalendarPageLoaded).filters, written);
      expect(await storedReportList(), 'gym');
      expect(ready(bloc).categoryIds, {'gym'});
      expect(counted(bloc), {'gym'});
      expect(await storedOverview(), isNull);
    });

    test('Every category of mine hidden on the Calendar: the linked Report '
        'counts nothing', () async {
      await storeLinks(calendarAndReport);
      await settings.setCalendarGridFilters(
        const CalendarGridFilters(
          hiddenCategoryIds: {'other', 'gym', 'c0', 'c-old'},
        ),
      );
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);

      expect(ready(bloc).categoryIds, {none});
      expect(counted(bloc), isEmpty);
    });

    test('A category is archived: the derived list holds it until it is '
        'hidden', () async {
      await storeLinks(calendarAndReport);
      await settings.setCalendarGridFilters(
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
      );
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      expect(ready(bloc).categoryIds, {'other', 'c0', 'c-old'});

      publish(c0Archived: true);
      // ignore: invalid_use_of_visible_for_testing_member
      calendar.emit(loaded(membershipRevision: 1));
      await pumpEventQueue();
      expect(ready(bloc).categoryIds, {'other', 'c0', 'c-old'});
      expect(counted(bloc), {'c0', 'c-old'});

      await settings.setCalendarGridFilters(
        const CalendarGridFilters(hiddenCategoryIds: {'gym', 'c0'}),
      );
      await reveal(bloc);
      expect(ready(bloc).categoryIds, {'other', 'c-old'});
    });

    test("A partner's categories in the hidden set: carried over untouched "
        'by a pick', () async {
      await storeLinks(calendarAndReport);
      await settings.setCalendarGridFilters(
        const CalendarGridFilters(hiddenCategoryIds: {'p0', 'gym'}),
      );
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);

      await settle(bloc, const ReportCategoriesPicked({}));

      expect(
        await storedGrid(),
        const CalendarGridFilters(hiddenCategoryIds: {'p0'}),
      );
      expect(ready(bloc).categoryIds, isEmpty);
    });

    test('With the Report in a group whose owner filters on other axes: the '
        'Report still counts every priority and timing (D3)', () async {
      await storeLinks(calendarAndReport);
      await settings.setCalendarGridFilters(
        const CalendarGridFilters(
          priorities: {1},
          timing: CalendarEventTiming.timed,
          eventType: AgendaEventType.recurring,
        ),
      );
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);

      expect(ready(bloc).categoryIds, isEmpty);
      expect(counted(bloc), {'gym', 'c0', 'c-old'});
    });

    test('A filter row is written while its page is covered: the owner\'s '
        'row changed under the bloc is what the Report counts after its next '
        'read', () async {
      await storeLinks(calendarAndReport);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      expect(ready(bloc).categoryIds, isEmpty);

      await settings.setCalendarGridFilters(
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
      );
      await reveal(bloc);

      expect(ready(bloc).categoryIds, {'other', 'c0', 'c-old'});
      expect(counted(bloc), {'c0', 'c-old'});
    });

    test('a catalogue change derives again; a derive that changes nothing '
        'keeps the list held', () async {
      await storeLinks(calendarAndReport);
      await settings.setCalendarGridFilters(
        const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
      );
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);
      final held = ready(bloc).categoryIds;

      await reveal(bloc);
      expect(identical(ready(bloc).categoryIds, held), isTrue);

      publish(extra: [category('c1')]);
      // ignore: invalid_use_of_visible_for_testing_member
      calendar.emit(loaded(membershipRevision: 1));
      await pumpEventQueue();

      expect(ready(bloc).categoryIds, {'other', 'c0', 'c1', 'c-old'});
    });
  });

  group('the Overview as owner', () {
    test('no Calendar in the group: the Report counts by '
        'calendar_overview_filters, a pick writes it and dispatches '
        'nothing', () async {
      await storeLinks(overviewAndReport);
      await settings.setCalendarOverviewFilters(
        const CalendarGridFilters(
          hiddenCategoryIds: {'c0', 'p0'},
          eventType: AgendaEventType.recurring,
        ),
      );
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);
      expect(ready(bloc).categoryIds, {'other', 'gym', 'c-old'});

      await settle(bloc, const ReportCategoriesPicked({'c0'}));

      expect(
        await storedOverview(),
        const CalendarGridFilters(
          hiddenCategoryIds: {'p0', 'other', 'gym', 'c-old'},
          eventType: AgendaEventType.recurring,
        ),
      );
      expect(await storedGrid(), isNull);
      expect(calendar.state, loaded());
      expect(await storedReportList(), 'c0');
      expect(ready(bloc).categoryIds, {'c0'});
    });

    test('with its row absent the old list is read, and a pick then writes '
        'the row from it', () async {
      await storeLinks(overviewAndReport);
      final legacy = UpcomingAgendaFilters.encodeCategories({'gym'});
      await db.userSettingsDao.setValue(
        SettingsKeys.calendarOverviewCategories,
        legacy,
      );
      final bloc = build();
      addTearDown(bloc.close);

      await open(bloc);
      expect(ready(bloc).categoryIds, {'gym'});

      await settle(bloc, const ReportCategoriesPicked({'gym', 'c0'}));

      expect(
        await storedOverview(),
        const CalendarGridFilters(hiddenCategoryIds: {'p0', 'other', 'c-old'}),
      );
      expect(
        await db.userSettingsDao.getValue(
          SettingsKeys.calendarOverviewCategories,
        ),
        legacy,
      );
      expect(ready(bloc).categoryIds, {'gym', 'c0'});
    });
  });

  group("A look's categories on a Report in a filter group", () {
    const grid = CalendarGridFilters(hiddenCategoryIds: {'gym', 'p0'});
    const lookedHidden = {'p0', 'other', 'gym', 'c-old'};

    test('at the open: a pick — the owner\'s row takes them, dispatched to '
        'the Calendar', () async {
      await storeLinks(calendarAndReport);
      await settings.setCalendarGridFilters(grid);
      final bloc = build();
      addTearDown(bloc.close);

      await open(
        bloc,
        opened: const ReportOpened(look: (period: null, categoryIds: {'c0'})),
      );

      const written = CalendarGridFilters(hiddenCategoryIds: lookedHidden);
      expect(await storedGrid(), written);
      expect((calendar.state as CalendarPageLoaded).filters, written);
      expect(await storedReportList(), 'c0');
      expect(ready(bloc).categoryIds, {'c0'});
    });

    test('on a look that arrives later', () async {
      await storeLinks(calendarAndReport);
      await settings.setCalendarGridFilters(grid);
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);

      await settle(
        bloc,
        const ReportLookArrived((period: null, categoryIds: {'c0'})),
      );

      const written = CalendarGridFilters(hiddenCategoryIds: lookedHidden);
      expect(await storedGrid(), written);
      expect((calendar.state as CalendarPageLoaded).filters, written);
      expect(await storedReportList(), 'c0');
      expect(ready(bloc).categoryIds, {'c0'});
    });

    test('one that arrives before any category is known is owed: shown '
        'meanwhile, and written when the catalogue arrives', () async {
      await storeLinks(calendarAndReport);
      await settings.setCalendarGridFilters(grid);
      CalendarCategories.updateCache(const []);
      final bloc = build();
      addTearDown(bloc.close);

      await open(
        bloc,
        opened: const ReportOpened(look: (period: null, categoryIds: {'c0'})),
      );
      expect(ready(bloc).categoryIds, {'c0'});
      expect(await storedGrid(), grid);
      await reveal(bloc);
      expect(ready(bloc).categoryIds, {'c0'});
      expect(await storedGrid(), grid);

      publish();
      // ignore: invalid_use_of_visible_for_testing_member
      calendar.emit(loaded(membershipRevision: 1));
      await pumpEventQueue();

      const written = CalendarGridFilters(hiddenCategoryIds: lookedHidden);
      expect(await storedGrid(), written);
      expect((calendar.state as CalendarPageLoaded).filters, written);
      expect(ready(bloc).categoryIds, {'c0'});
    });

    test('a look with none keeps the derived list and writes no row', () async {
      await storeLinks(calendarAndReport);
      await settings.setCalendarGridFilters(grid);
      await settings.setCalendarReportCategories({'c-old'});
      final bloc = build();
      addTearDown(bloc.close);
      await open(bloc);

      await settle(
        bloc,
        const ReportLookArrived((
          period: OverviewYearPeriod(2026),
          categoryIds: null,
        )),
      );

      expect(ready(bloc).period, const OverviewYearPeriod(2026));
      expect(ready(bloc).categoryIds, {'other', 'c0', 'c-old'});
      expect(await storedGrid(), grid);
      expect(await storedReportList(), 'c-old');
    });
  });

  test('the chain Calendar ⇄ Overview ⇄ Report (filters): the owner is the '
      'Calendar', () async {
    await storeLinks(
      CalendarViewLinks.of([
        CalendarViewLink(calendarPage, overview, filters: true),
        CalendarViewLink(overview, report, filters: true),
      ]),
    );
    await settings.setCalendarGridFilters(
      const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
    );
    await settings.setCalendarOverviewFilters(
      const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
    );
    final bloc = build();
    addTearDown(bloc.close);

    await open(bloc);
    expect(ready(bloc).categoryIds, {'other', 'c0', 'c-old'});

    await settle(bloc, const ReportCategoriesPicked({'gym'}));

    expect(
      await storedGrid(),
      const CalendarGridFilters(hiddenCategoryIds: {'other', 'c0', 'c-old'}),
    );
    expect(
      await storedOverview(),
      const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
    );
  });
}
