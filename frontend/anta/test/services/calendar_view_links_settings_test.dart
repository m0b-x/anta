import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/category_allowlist.dart';

import '../database/support/db_test_support.dart';

/// The links' one settings row (`docs/calendar-linked-views-roadmap.md`
/// §4.1): stored as one JSON list, deleted when empty, republished to the
/// facade by the writer and cleared with it by `SettingsService.reset`; and
/// the link edit (§4.6), which stores the links with every filter row its
/// plan changes in one transaction, on the filter group's chain.
void main() {
  late AppDatabase db;
  late SettingsService settings;

  final links = CalendarViewLinks.of([
    CalendarViewLink(
      CalendarViewPage.calendar,
      CalendarViewPage.overview,
      filters: true,
      period: true,
    ),
  ]);

  late StatementCounter statements;

  /// While true, a write of the Overview's filter row throws: a link edit's
  /// transaction fails after it has written the links row.
  var overviewRowBroken = false;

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

  /// Mine: Other and Gym (built-ins), c0, and the archived c-old; the
  /// partner's p0.
  void publish() {
    CalendarCategories.updateCache([
      category('other', isBuiltIn: true),
      category('gym', isBuiltIn: true),
      category('c0'),
      category('c-old', isHidden: true),
      category('p0', fromPartner: true),
    ]);
    CalendarCategories.updatePartnerHidden(const {});
  }

  void unpublish() {
    CalendarCategories.updatePartnerHidden(const {});
    CalendarCategories.updateCache(const []);
  }

  setUp(() async {
    CalendarLinks.resetConfiguration();
    publish();
    overviewRowBroken = false;
    statements = StatementCounter()
      ..onStatement = (statement, args) =>
          overviewRowBroken &&
              !CapturedStatement(statement, args).isSelect &&
              args.contains(SettingsKeys.calendarOverviewFilters)
          ? Future<void>.error(StateError('store'))
          : null;
    db = await openTestDatabase(interceptor: statements);
    settings = SettingsService.forTesting(db);
  });

  tearDown(() async {
    SettingsService.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    unpublish();
    await db.close();
  });

  Future<CalendarViewLinks> storedLinks() async =>
      (await settings.getCalendarLinkSettings()).links;

  test('a fresh install has no links', () async {
    expect(await storedLinks(), CalendarViewLinks.none);
  });

  test('the links round-trip through one JSON list', () async {
    await settings.setCalendarViewLinks(links);

    expect(
      await db.userSettingsDao.getValue(SettingsKeys.calendarViewLinks),
      links.encode(),
    );
    expect(await storedLinks(), links);
  });

  test('no links deletes the key', () async {
    await settings.setCalendarViewLinks(links);
    await settings.setCalendarViewLinks(CalendarViewLinks.none);

    expect(
      await db.userSettingsDao.getValue(SettingsKeys.calendarViewLinks),
      isNull,
    );
  });

  test('a junk row reads as no links', () async {
    await db.userSettingsDao.setValue(SettingsKeys.calendarViewLinks, '{');

    expect(await storedLinks(), CalendarViewLinks.none);
  });

  test('the getter reads all five rows in one statement and leaves the '
      'facade alone', () async {
    const grid = CalendarGridFilters(
      hiddenCategoryIds: {'gym'},
      missedOnly: true,
      showMoney: false,
    );
    await db.userSettingsDao.setValues({
      SettingsKeys.calendarViewLinks: links.encode(),
      SettingsKeys.calendarGridFilters: grid.encode(),
      SettingsKeys.calendarOverviewFilters: grid.encode(),
      SettingsKeys.calendarOverviewCategories: 'c0,gym',
      SettingsKeys.reportCategoryIds: 'other,c-old',
    });
    final epoch = CalendarLinks.epoch;
    statements.reset();

    final read = await settings.getCalendarLinkSettings();

    expect(statements.count, 1);
    expect(read.links, links);
    expect(read.filters.grid, grid);
    expect(read.filters.overview, grid.overviewStored);
    expect(read.filters.overviewLegacy, {'c0', 'gym'});
    expect(read.filters.report, {'other', 'c-old'});
    expect(CalendarLinks.links, CalendarViewLinks.none);
    expect(CalendarLinks.epoch, epoch);

    await db.userSettingsDao.deleteValue(SettingsKeys.calendarOverviewFilters);
    expect((await settings.getCalendarLinkSettings()).filters.overview, isNull);
  });

  test('the Report\'s statement reads the links and leaves the facade '
      'alone', () async {
    final today = DateTime.utc(2026, 12, 19);
    expect(
      (await settings.getCalendarReportSettings(today: today)).links,
      CalendarViewLinks.none,
    );
    await db.userSettingsDao.setValue(
      SettingsKeys.calendarViewLinks,
      links.encode(),
    );
    final epoch = CalendarLinks.epoch;

    expect(
      (await settings.getCalendarReportSettings(today: today)).links,
      links,
    );
    expect(CalendarLinks.epoch, epoch);
  });

  test('the Checks statement reads the links and leaves the facade '
      'alone', () async {
    expect(
      (await settings.getCalendarChecksSettings()).links,
      CalendarViewLinks.none,
    );
    await db.userSettingsDao.setValue(
      SettingsKeys.calendarViewLinks,
      links.encode(),
    );
    final epoch = CalendarLinks.epoch;

    expect((await settings.getCalendarChecksSettings()).links, links);
    expect(CalendarLinks.epoch, epoch);
  });

  test('No link stored: SettingsService.reset leaves the epoch alone', () {
    final epoch = CalendarLinks.epoch;

    SettingsService.reset();

    expect(CalendarLinks.epoch, epoch);
  });

  test('the writer republishes to the facade', () async {
    final epoch = CalendarLinks.epoch;

    await settings.setCalendarViewLinks(links);

    expect(CalendarLinks.links, links);
    expect(CalendarLinks.sharesPeriod(CalendarViewPage.overview), true);
    expect(CalendarLinks.epoch, epoch + 1);

    await settings.setCalendarViewLinks(CalendarViewLinks.none);
    expect(CalendarLinks.links, CalendarViewLinks.none);
  });

  test('Database switch, settings reset: SettingsService.reset clears the '
      'links and the dates', () async {
    await settings.setCalendarViewLinks(links);
    final page = LinkedDateFollower(
      CalendarViewPage.calendar,
      clock: () => DateTime(2026, 12, 19),
    )..arrive();
    page
      ..shows(
        DateTime.utc(2026, 12, 1),
        DateTime.utc(2026, 12, 31),
        arrival: true,
      )
      ..shows(DateTime.utc(2027, 3, 1), DateTime.utc(2027, 3, 31));
    expect(CalendarLinks.dateOf(CalendarViewPage.overview), isNotNull);

    SettingsService.reset();

    expect(CalendarLinks.links, CalendarViewLinks.none);
    expect(CalendarLinks.dateOf(CalendarViewPage.overview), isNull);
    expect(CalendarLinks.sharesPeriod(CalendarViewPage.calendar), false);
  });

  group('the link edit', () {
    const calendar = CalendarViewPage.calendar;
    const overview = CalendarViewPage.overview;
    const report = CalendarViewPage.report;
    const filterKeys = [
      SettingsKeys.calendarGridFilters,
      SettingsKeys.calendarOverviewFilters,
      SettingsKeys.calendarOverviewCategories,
      SettingsKeys.reportCategoryIds,
    ];
    const mineIds = ['other', 'gym', 'c0', 'c-old'];

    const grid = CalendarGridFilters(
      hiddenCategoryIds: {'gym', 'p0'},
      priorities: {1},
      showHolidays: false,
      panelShowsAll: true,
    );
    const overviewRow = CalendarGridFilters(
      hiddenCategoryIds: {'c0'},
      timing: CalendarEventTiming.timed,
    );

    CalendarViewLinks filterLink(
      CalendarViewPage a,
      CalendarViewPage b, {
      bool period = false,
    }) => CalendarViewLinks.of([
      CalendarViewLink(a, b, filters: true, period: period),
    ]);

    Future<void> storeRows({
      CalendarGridFilters grid = grid,
      CalendarGridFilters? overviewRow = overviewRow,
      String? legacy,
      String report = 'other,c-old',
    }) async {
      await settings.setCalendarGridFilters(grid);
      if (overviewRow != null) {
        await settings.setCalendarOverviewFilters(overviewRow);
      }
      if (legacy != null) {
        await db.userSettingsDao.setValue(
          SettingsKeys.calendarOverviewCategories,
          legacy,
        );
      }
      await db.userSettingsDao.setValue(SettingsKeys.reportCategoryIds, report);
    }

    Future<Map<String, String>> filterRows() =>
        db.userSettingsDao.getValuesFor(filterKeys);

    List<CapturedStatement> writesOf(String key) => [
      for (final s in statements.captured)
        if (!s.isSelect && s.args.contains(key)) s,
    ];

    /// The categories of mine [list] ticks, in catalogue order: a string, so
    /// the records [shows] answers compare by value.
    String ticksMine(Set<String> list) => [
      for (final id in mineIds)
        if (list.isEmpty || list.contains(id)) id,
    ].join(',');

    /// What each page shows from the rows as stored, by §4.6's rule: the
    /// Calendar its filter, the Overview its narrowing axes without Missed
    /// only, the Report the categories of mine its list ticks.
    Future<
      ({
        CalendarGridFilters calendar,
        CalendarGridFilters overview,
        String report,
      })
    >
    shows() async {
      final read = await settings.getCalendarLinkSettings();
      final links = read.links;
      final rows = read.filters;
      final overviewShows = links.filterGroupOf(overview).contains(calendar)
          ? rows.grid.narrowingAxes
          : rows.overview ??
                CalendarGridFilters(
                  hiddenCategoryIds: CategoryAllowlist.hiddenOf(
                    rows.overviewLegacy,
                  )!,
                );
      final group = links.filterGroupOf(report);
      final reportList = group.length == 1
          ? rows.report
          : CategoryAllowlist.forReportOfHidden(
              group.contains(calendar)
                  ? rows.grid.hiddenCategoryIds
                  : overviewShows.hiddenCategoryIds,
            )!;
      return (
        calendar: rows.grid,
        overview: overviewShows.copyWith(missedOnly: false),
        report: ticksMine(reportList),
      );
    }

    test('a period link stores the links alone and touches no filter '
        'row', () async {
      await storeRows();
      final before = await filterRows();
      statements.reset();

      final period = CalendarViewLinks.of([
        CalendarViewLink(calendar, overview, period: true),
      ]);
      final plan = await settings.setCalendarViewLinks(period);

      expect(plan, isNotNull);
      expect((plan!.grid, plan.overview, plan.report), (null, null, null));
      expect(await storedLinks(), period);
      expect(await filterRows(), before);
      for (final key in filterKeys) {
        expect(writesOf(key), isEmpty, reason: key);
      }
      expect(CalendarLinks.links, period);
    });

    test("a filter link whose sides differ stores the links and the owner's "
        'row together and answers the plan', () async {
      await storeRows();

      final linked = filterLink(calendar, overview);
      final plan = await settings.setCalendarViewLinks(
        linked,
        startWith: overview,
      );

      expect(plan!.startWith, overview);
      expect(
        [for (final side in plan.sides) side.pages],
        [
          [calendar],
          [overview],
        ],
      );
      final stored = grid.withNarrowingAxesOf(overviewRow);
      expect(plan.grid, stored);
      expect(await settings.getCalendarGridFilters(), stored);
      expect(await storedLinks(), linked);
      expect(CalendarLinks.links, linked);
    });

    test('a link made, edited and removed changes what no page shows, '
        'except by the Start-with pick', () async {
      await storeRows();
      final unlinked = await shows();

      await settings.setCalendarViewLinks(
        filterLink(calendar, report),
        startWith: calendar,
      );
      final linked = await shows();
      expect(linked.calendar, unlinked.calendar);
      expect(linked.overview, unlinked.overview);
      expect(linked.report, 'other,c0,c-old');

      await settings.setCalendarViewLinks(
        filterLink(calendar, report, period: true),
      );
      expect(await shows(), linked);

      await settings.setCalendarViewLinks(CalendarViewLinks.none);
      expect(await shows(), linked);
      expect(
        await db.userSettingsDao.getValue(SettingsKeys.reportCategoryIds),
        isNot('other,c-old'),
      );

      await settings.setCalendarViewLinks(
        filterLink(calendar, overview),
        startWith: overview,
      );
      await settings.setCalendarViewLinks(CalendarViewLinks.none);
      final back = await shows();
      expect(back.overview, unlinked.overview);
      expect(back.calendar.narrowingAxes, overviewRow);
      expect(back.calendar.showHolidays, isFalse);
      expect(back.calendar.panelShowsAll, isTrue);
    });

    test('a null plan stores nothing and leaves the facade as it '
        'was', () async {
      unpublish();
      await storeRows(overviewRow: null);
      final before = await filterRows();
      final epoch = CalendarLinks.epoch;

      final plan = await settings.setCalendarViewLinks(
        filterLink(calendar, report),
      );

      expect(plan, isNull);
      expect(await storedLinks(), CalendarViewLinks.none);
      expect(await filterRows(), before);
      expect(CalendarLinks.links, CalendarViewLinks.none);
      expect(CalendarLinks.epoch, epoch);
    });

    test('a write that fails inside the transaction leaves every row and the '
        'facade as they were, and the next edit still runs', () async {
      await storeRows(overviewRow: null);
      final linked = filterLink(calendar, overview);
      await settings.setCalendarViewLinks(linked);
      final before = await filterRows();
      final epoch = CalendarLinks.epoch;

      overviewRowBroken = true;
      await expectLater(
        settings.setCalendarViewLinks(CalendarViewLinks.none),
        throwsA(isA<StateError>()),
      );
      expect(writesOf(SettingsKeys.calendarViewLinks), isNotEmpty);
      expect(await storedLinks(), linked);
      expect(await filterRows(), before);
      expect(CalendarLinks.links, linked);
      expect(CalendarLinks.epoch, epoch);

      overviewRowBroken = false;
      final plan = await settings.setCalendarViewLinks(CalendarViewLinks.none);
      expect(plan!.overview, grid.overviewStored);
      expect(await storedLinks(), CalendarViewLinks.none);
      expect(
        (await settings.getCalendarLinkSettings()).filters.overview,
        grid.overviewStored,
      );
      expect(CalendarLinks.links, CalendarViewLinks.none);
    });

    test('an edit and a Report pick issued back to back land in the order '
        'issued', () async {
      await storeRows(
        grid: const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
        report: 'other',
      );

      final edit = settings.setCalendarViewLinks(
        filterLink(calendar, report),
        startWith: report,
      );
      final pick = settings.setFilterGroupReportCategories({'gym'});
      final plan = await edit;
      await pick;

      expect(plan!.grid!.hiddenCategoryIds, {'gym', 'c0', 'c-old'});
      expect((await settings.getCalendarGridFilters()).hiddenCategoryIds, {
        'other',
        'c0',
        'c-old',
      });
    });

    test('a Report pick and an edit that removes its link, issued back to '
        'back: the edit plans over the row the pick wrote', () async {
      await storeRows(
        grid: const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
        report: 'other',
      );
      await settings.setCalendarViewLinks(
        filterLink(calendar, report),
        startWith: calendar,
      );

      final pick = settings.setFilterGroupReportCategories({'gym'});
      final edit = settings.setCalendarViewLinks(CalendarViewLinks.none);
      await pick;
      final plan = await edit;

      expect(plan!.report, {'gym'});
      expect(
        await db.userSettingsDao.getValue(SettingsKeys.reportCategoryIds),
        'gym',
      );
      expect((await settings.getCalendarGridFilters()).hiddenCategoryIds, {
        'other',
        'c0',
        'c-old',
      });
    });

    group("the Overview in the Calendar's group (S5c)", () {
      const missedGrid = CalendarGridFilters(
        hiddenCategoryIds: {'gym', 'p0'},
        priorities: {1},
        missedOnly: true,
        showHolidays: false,
        panelShowsAll: true,
      );

      test("its statement reads the Calendar's narrowing axes, Missed only "
          'among them, and neither of its own rows', () async {
        await storeRows(grid: missedGrid, legacy: 'other');
        await db.userSettingsDao.setValue(
          SettingsKeys.calendarViewLinks,
          filterLink(calendar, overview).encode(),
        );

        final read = await settings.getCalendarOverviewSettings();

        expect(read.followsCalendar, isTrue);
        expect(read.filters, missedGrid.narrowingAxes);
        expect(read.filters!.missedOnly, isTrue);
        expect(read.legacyCategoryIds, isEmpty);
      });

      test('an Overview linked on Period only, or in a group without the '
          'Calendar, reads its own row', () async {
        await storeRows(grid: missedGrid);
        for (final links in [
          CalendarViewLinks.of([
            CalendarViewLink(calendar, overview, period: true),
          ]),
          filterLink(overview, report),
        ]) {
          await db.userSettingsDao.setValue(
            SettingsKeys.calendarViewLinks,
            links.encode(),
          );
          final read = await settings.getCalendarOverviewSettings();
          expect(read.followsCalendar, isFalse);
          expect(read.filters, overviewRow.overviewStored);
        }
      });

      test("a write lands its narrowing axes, Missed only included, on the "
          "Calendar's row, keeps the Calendar's layers and panel switch, and "
          "leaves the Overview's rows alone", () async {
        await storeRows(grid: missedGrid, legacy: 'other');
        await db.userSettingsDao.setValue(
          SettingsKeys.calendarViewLinks,
          filterLink(calendar, overview).encode(),
        );
        final before = await filterRows();
        statements.reset();

        final written = await settings.setFilterGroupOverviewFilters(
          const CalendarGridFilters(
            hiddenCategoryIds: {'c0'},
            hideEnded: true,
            // The Overview has no layer of its own: these never land.
            showFasting: false,
            panelShowsAll: false,
          ),
        );

        const expected = CalendarGridFilters(
          hiddenCategoryIds: {'c0'},
          hideEnded: true,
          showHolidays: false,
          panelShowsAll: true,
        );
        expect(written, (owner: calendar, filters: expected));
        expect(await settings.getCalendarGridFilters(), expected);
        expect(writesOf(SettingsKeys.calendarOverviewFilters), isEmpty);
        expect(writesOf(SettingsKeys.calendarOverviewCategories), isEmpty);
        final after = await filterRows();
        expect(
          after[SettingsKeys.calendarOverviewFilters],
          before[SettingsKeys.calendarOverviewFilters],
        );
      });

      test('outside the Calendar\'s group a write lands on the Overview\'s '
          'own row, as its own setter stores it, and the Calendar\'s row is '
          'left alone', () async {
        for (final links in [
          CalendarViewLinks.none,
          filterLink(overview, report),
          // The facade can say "group" while the stored links say this.
          CalendarViewLinks.of([
            CalendarViewLink(calendar, overview, period: true),
          ]),
        ]) {
          await storeRows(grid: missedGrid, legacy: 'other');
          await db.userSettingsDao.setValue(
            SettingsKeys.calendarViewLinks,
            links.encode(),
          );
          final before = await filterRows();
          statements.reset();

          final written = await settings.setFilterGroupOverviewFilters(
            const CalendarGridFilters(
              hiddenCategoryIds: {'c0'},
              missedOnly: true,
              showFasting: false,
            ),
          );

          const stored = CalendarGridFilters(hiddenCategoryIds: {'c0'});
          expect(written, (owner: overview, filters: stored));
          expect(
            await db.userSettingsDao.getValue(
              SettingsKeys.calendarOverviewFilters,
            ),
            stored.encode(),
          );
          final after = await filterRows();
          expect(
            after[SettingsKeys.calendarGridFilters],
            before[SettingsKeys.calendarGridFilters],
          );
          expect(writesOf(SettingsKeys.calendarGridFilters), isEmpty);
          expect(writesOf(SettingsKeys.calendarOverviewCategories), isEmpty);
        }
      });

      test("the old list's conversion writes nothing in the Calendar's "
          "group and answers the Calendar's row as it stands", () async {
        await storeRows(grid: missedGrid, overviewRow: null, legacy: 'other');
        await db.userSettingsDao.setValue(
          SettingsKeys.calendarViewLinks,
          filterLink(calendar, overview).encode(),
        );
        final before = await filterRows();
        statements.reset();

        final written = await settings.setFilterGroupOverviewFilters(
          const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
          ownRowOnly: true,
        );

        expect(written, (owner: calendar, filters: missedGrid));
        expect(await filterRows(), before);
        expect(statements.captured.where((s) => !s.isSelect), isEmpty);
      });

      test('a write and a link edit that removes the link, issued back to '
          'back: the edit plans over the row the write landed', () async {
        await storeRows(grid: missedGrid);
        await settings.setCalendarViewLinks(
          filterLink(calendar, overview),
          startWith: calendar,
        );
        const picked = CalendarGridFilters(hiddenCategoryIds: {'c0'});

        final write = settings.setFilterGroupOverviewFilters(picked);
        final edit = settings.setCalendarViewLinks(CalendarViewLinks.none);
        await write;
        final plan = await edit;

        expect(plan!.overview, picked);
        expect((await settings.getCalendarOverviewSettings()).filters, picked);
        expect(
          (await settings.setFilterGroupOverviewFilters(
            const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
          )).owner,
          overview,
          reason:
              "a filter still owed after the edit lands on the Overview's "
              'own row, never on the Calendar\'s',
        );
        expect((await settings.getCalendarGridFilters()).hiddenCategoryIds, {
          'c0',
        });
        expect(
          (await settings.getCalendarOverviewSettings()).filters,
          const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
        );
      });
    });

    test('calendar_overview_categories is never written', () async {
      await storeRows(overviewRow: null, legacy: 'other,gym');
      statements.reset();

      await settings.setCalendarViewLinks(filterLink(overview, report));
      await settings.setCalendarViewLinks(
        filterLink(calendar, overview),
        startWith: calendar,
      );
      await settings.setCalendarViewLinks(CalendarViewLinks.none);

      expect(writesOf(SettingsKeys.calendarOverviewCategories), isEmpty);
      expect(
        await db.userSettingsDao.getValue(
          SettingsKeys.calendarOverviewCategories,
        ),
        'other,gym',
      );
    });
  });
}
