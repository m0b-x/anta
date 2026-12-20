import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/report_cards.dart';
import 'package:anta/models/upcoming_agenda_filters.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/utils/markdown_color_syntax.dart';

import '../database/support/db_test_support.dart';

/// What the calendar report remembers (D35), read in one statement: a fresh
/// install opens on This month over every category, a stored kind decodes
/// on the day it is read and the stored week start, All time and anything
/// unreadable fall back to This month, a span that is not kept clears its
/// key, and the allowlist and the cards round-trip.
void main() {
  late AppDatabase db;
  late StatementCounter counter;
  late SettingsService settings;
  // A Sunday: the week it is in starts on the 5th, the 11th or the 10th.
  final today = DateTime.utc(2026, 10, 11);
  const october = OverviewMonthPeriod(2026, 10);

  setUp(() async {
    counter = StatementCounter();
    db = await openTestDatabase(interceptor: counter);
    settings = SettingsService.forTesting(db);
  });

  tearDown(() async {
    SettingsService.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    await db.close();
  });

  Future<OverviewPeriod> periodFor(String? raw) async {
    if (raw == null) {
      await db.userSettingsDao.deleteValue(SettingsKeys.reportPeriod);
    } else {
      await db.userSettingsDao.setValue(SettingsKeys.reportPeriod, raw);
    }
    return (await settings.getCalendarReportSettings(today: today)).period;
  }

  test('a fresh install opens on this month over every category', () async {
    final loaded = await settings.getCalendarReportSettings(today: today);

    expect(loaded.period, october);
    expect(loaded.categoryIds, isEmpty);
    expect(loaded.cards, ReportCards.defaults);
  });

  test('the cards round-trip in their grammar; the defaults clear the '
      'key', () async {
    final cards = ReportCards.defaults
        .moved(3, 0)
        .toggled(ReportCardKind.dueSoon, false);
    await settings.setReportCards(cards);
    expect(
      await db.userSettingsDao.getValue(SettingsKeys.reportCards),
      cards.encode(),
    );
    expect(
      (await settings.getCalendarReportSettings(today: today)).cards,
      cards,
    );

    await settings.setReportCards(ReportCards.defaults);
    expect(await db.userSettingsDao.getValue(SettingsKeys.reportCards), isNull);
    expect(
      (await settings.getCalendarReportSettings(today: today)).cards,
      ReportCards.defaults,
    );
  });

  test('a stored value decodes forward-compatibly', () async {
    await db.userSettingsDao.setValue(
      SettingsKeys.reportCards,
      'ahead,someLaterCard,-goals',
    );
    final cards = (await settings.getCalendarReportSettings(
      today: today,
    )).cards;

    expect(cards.order.take(2), [ReportCardKind.ahead, ReportCardKind.goals]);
    expect(cards.order, hasLength(ReportCardKind.values.length));
    expect(cards.off, {ReportCardKind.goals});
  });

  test('the read costs one statement', () async {
    counter.reset();
    await settings.getCalendarReportSettings(today: today);

    expect(counter.count, 1);
    expect(counter.selects, hasLength(1));
  });

  test('thisWeek reads on the stored week start', () async {
    expect(
      await periodFor('thisWeek'),
      OverviewWeekPeriod(DateTime.utc(2026, 10, 5)),
    );

    await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
    expect(
      await periodFor('thisWeek'),
      OverviewWeekPeriod(DateTime.utc(2026, 10, 11)),
    );

    await settings.setCalendarWeekStart(CalendarWeekStart.saturday);
    expect(
      await periodFor('thisWeek'),
      OverviewWeekPeriod(DateTime.utc(2026, 10, 10)),
    );
  });

  test('thisMonth and thisYear read as the period of the day they are '
      'read', () async {
    expect(await periodFor('thisMonth'), october);
    expect(await periodFor('thisYear'), const OverviewYearPeriod(2026));

    await db.userSettingsDao.setValue(SettingsKeys.reportPeriod, 'thisMonth');
    final nextMonth = await settings.getCalendarReportSettings(
      today: DateTime.utc(2026, 11, 2),
    );
    expect(nextMonth.period, const OverviewMonthPeriod(2026, 11));
  });

  test('a rolling preset is kept, All time is not the report\'s', () async {
    expect(
      await periodFor('preset:last12Months'),
      const OverviewRollingPeriod(OverviewRollingPreset.last12Months),
    );
    expect(await periodFor('preset:allTime'), october);
  });

  test('anything unreadable reads as this month', () async {
    expect(await periodFor('preset:nextDecade'), october);
    expect(await periodFor('garbage'), october);
    expect(await periodFor(''), october);
  });

  test('a stepped week clears the stored period', () async {
    await settings.setCalendarReportPeriod(
      OverviewPeriod.thisWeek(
        today: today,
        weekStart: CalendarWeekStart.monday,
      ),
      today: today,
    );
    expect(
      await db.userSettingsDao.getValue(SettingsKeys.reportPeriod),
      'thisWeek',
    );

    await settings.setCalendarReportPeriod(
      OverviewWeekPeriod(DateTime.utc(2026, 9, 28)),
      today: today,
    );
    expect(
      await db.userSettingsDao.getValue(SettingsKeys.reportPeriod),
      isNull,
    );
    expect(
      (await settings.getCalendarReportSettings(today: today)).period,
      october,
    );
  });

  test('the categories round-trip, empty meaning every category', () async {
    await settings.setCalendarReportCategories({'gym', 'health'});
    expect(
      (await settings.getCalendarReportSettings(today: today)).categoryIds,
      {'gym', 'health'},
    );

    await settings.setCalendarReportCategories(const {});
    expect(
      (await settings.getCalendarReportSettings(today: today)).categoryIds,
      isEmpty,
    );
  });

  test('the palette is the presets until custom colours are stored, then '
      'the stored ones', () async {
    var loaded = await settings.getCalendarReportSettings(today: today);
    expect(loaded.palette, MarkdownColorPalette.presets);

    await db.userSettingsDao.setValue(
      SettingsKeys.markdownCustomColors,
      'brand=ff112233',
    );
    loaded = await settings.getCalendarReportSettings(today: today);
    expect(loaded.palette.source, 'brand=ff112233');
    expect(loaded.palette.contains('brand'), isTrue);
    expect(loaded.palette.contains('red'), isTrue);
  });

  test('haptics follow the app-wide switch, on by default', () async {
    expect(
      (await settings.getCalendarReportSettings(today: today)).hapticFeedback,
      SettingsKeys.defaultHapticFeedback,
    );

    await settings.setHapticFeedback(false);
    expect(
      (await settings.getCalendarReportSettings(today: today)).hapticFeedback,
      isFalse,
    );

    await settings.setHapticFeedback(true);
    expect(
      (await settings.getCalendarReportSettings(today: today)).hapticFeedback,
      isTrue,
    );
  });

  group('the filter group (linked views §4.2, §4.4)', () {
    const calendarPage = CalendarViewPage.calendar;
    const overview = CalendarViewPage.overview;
    const report = CalendarViewPage.report;

    CalendarCategory category(String id, {bool fromPartner = false}) =>
        CalendarCategory(
          id: id,
          name: id,
          colorValue: 0xFF1E88E5,
          iconKey: 'event',
          sortOrder: 0,
          isBuiltIn: false,
          fromPartner: fromPartner,
        );

    setUp(() {
      // Mine: other, gym and c0. Theirs: p0.
      CalendarCategories.updateCache([
        category('other'),
        category('gym'),
        category('c0'),
        category('p0', fromPartner: true),
      ]);
    });

    tearDown(() => CalendarCategories.updateCache(const []));

    Future<void> storeLinks(List<CalendarViewLink> links) =>
        db.userSettingsDao.setValue(
          SettingsKeys.calendarViewLinks,
          CalendarViewLinks.of(links).encode(),
        );

    Future<String?> stored(String key) => db.userSettingsDao.getValue(key);

    Future<void> storeLegacy(String csv) => db.userSettingsDao.setValue(
      SettingsKeys.calendarOverviewCategories,
      csv,
    );

    /// Whether any statement since the last reset wrote [key].
    bool wrote(String key) =>
        counter.captured.any((c) => !c.isSelect && c.args.contains(key));

    test('getCalendarReportSettings: no group with no filter link, a period '
        'link included', () async {
      expect(
        (await settings.getCalendarReportSettings(today: today)).filterGroup,
        isNull,
      );

      await storeLinks([CalendarViewLink(calendarPage, report, period: true)]);
      expect(
        (await settings.getCalendarReportSettings(today: today)).filterGroup,
        isNull,
      );
    });

    test('getCalendarReportSettings: the Calendar as owner — its row '
        'decoded whole, none while absent', () async {
      await storeLinks([CalendarViewLink(calendarPage, report, filters: true)]);

      var group = (await settings.getCalendarReportSettings(
        today: today,
      )).filterGroup;
      expect(group?.owner, calendarPage);
      expect(group?.filters, CalendarGridFilters.none);

      const grid = CalendarGridFilters(
        hiddenCategoryIds: {'gym'},
        priorities: {1},
        showHolidays: false,
      );
      await settings.setCalendarGridFilters(grid);
      group = (await settings.getCalendarReportSettings(
        today: today,
      )).filterGroup;
      expect(group?.filters, grid);
      expect(group?.legacyCategoryIds, isEmpty);
    });

    test('getCalendarReportSettings: the Overview as owner — its row as it '
        'stores it, and with the row absent the old list', () async {
      await storeLinks([CalendarViewLink(overview, report, filters: true)]);
      await storeLegacy('gym');

      var group = (await settings.getCalendarReportSettings(
        today: today,
      )).filterGroup;
      expect(group?.owner, overview);
      expect(group?.filters, isNull);
      expect(group?.legacyCategoryIds, {'gym'});

      const row = CalendarGridFilters(
        hiddenCategoryIds: {'c0'},
        eventType: AgendaEventType.recurring,
      );
      await settings.setCalendarOverviewFilters(row);
      group = (await settings.getCalendarReportSettings(
        today: today,
      )).filterGroup;
      expect(group?.filters, row.overviewStored);
    });

    final calendarLink = [
      CalendarViewLink(calendarPage, report, filters: true),
    ];
    final overviewLink = [CalendarViewLink(overview, report, filters: true)];

    test('setFilterGroupReportCategories: two edits issued back to back each '
        'see the row the one before wrote', () async {
      await storeLinks(calendarLink);
      await settings.setCalendarGridFilters(
        const CalendarGridFilters(hiddenCategoryIds: {'p0'}),
      );
      counter.reset();

      final first = settings.setFilterGroupReportCategories({'gym'});
      final second = settings.setFilterGroupReportCategories({'c0'});

      expect(
        (await first)?.filters,
        const CalendarGridFilters(hiddenCategoryIds: {'p0', 'other', 'c0'}),
      );
      const last = CalendarGridFilters(
        hiddenCategoryIds: {'p0', 'other', 'gym'},
      );
      expect((await second)?.filters, last);
      // Read, write, then read, write: never two reads before a write.
      expect(
        [for (final c in counter.captured) c.isSelect],
        [true, false, true, false],
      );
      expect(await settings.getCalendarGridFilters(), last);
    });

    test('setFilterGroupReportCategories: an edit that throws does not stop '
        'the next', () async {
      await storeLinks(calendarLink);
      var failed = false;
      counter.onStatement = (statement, args) {
        if (failed || CapturedStatement(statement, args).isSelect) return null;
        failed = true;
        return Future<void>.error(StateError('store'));
      };

      final first = settings.setFilterGroupReportCategories({'gym'});
      final second = settings.setFilterGroupReportCategories({'c0'});

      await expectLater(first, throwsStateError);
      const written = CalendarGridFilters(hiddenCategoryIds: {'other', 'gym'});
      expect((await second)?.filters, written);
      expect(await settings.getCalendarGridFilters(), written);
    });

    test('setFilterGroupReportCategories: null and nothing written while no '
        'category is known and a set holds anything', () async {
      const grid = CalendarGridFilters(hiddenCategoryIds: {'gym'});
      await settings.setCalendarGridFilters(grid);
      await storeLegacy('gym');
      CalendarCategories.updateCache(const []);

      await storeLinks(calendarLink);
      counter.reset();
      expect(await settings.setFilterGroupReportCategories({'c0'}), isNull);
      expect(counter.captured.where((c) => !c.isSelect), isEmpty);

      await storeLinks(overviewLink);
      counter.reset();
      expect(await settings.setFilterGroupReportCategories(const {}), isNull);
      expect(counter.captured.where((c) => !c.isSelect), isEmpty);
      expect(await settings.getCalendarGridFilters(), grid);
      expect(await stored(SettingsKeys.calendarOverviewFilters), isNull);
    });

    test('setFilterGroupReportCategories: no filter link stored — null and '
        'nothing written', () async {
      const grid = CalendarGridFilters(hiddenCategoryIds: {'gym'});
      await settings.setCalendarGridFilters(grid);
      await storeLinks([CalendarViewLink(calendarPage, report, period: true)]);
      counter.reset();

      expect(await settings.setFilterGroupReportCategories({'c0'}), isNull);
      expect(counter.captured.where((c) => !c.isSelect), isEmpty);
      expect(await settings.getCalendarGridFilters(), grid);
      expect(await stored(SettingsKeys.calendarOverviewFilters), isNull);
    });

    test('setFilterGroupReportCategories: the owner is the stored '
        "links' — after Calendar ⇄ Report becomes Overview ⇄ Report the "
        "write lands in the Overview's row and the Calendar's is not "
        'written', () async {
      const grid = CalendarGridFilters(hiddenCategoryIds: {'p0'});
      const row = CalendarGridFilters(
        hiddenCategoryIds: {'c0'},
        eventType: AgendaEventType.recurring,
      );
      await settings.setCalendarGridFilters(grid);
      await settings.setCalendarOverviewFilters(row);
      await storeLegacy('gym');
      await storeLinks(calendarLink);
      await storeLinks(overviewLink);
      counter.reset();

      final written = await settings.setFilterGroupReportCategories({'gym'});

      const expected = CalendarGridFilters(
        hiddenCategoryIds: {'other', 'c0'},
        eventType: AgendaEventType.recurring,
      );
      expect(written?.owner, overview);
      expect(written?.filters, expected);
      expect(written?.legacyCategoryIds, {'gym'});
      expect(
        await stored(SettingsKeys.calendarOverviewFilters),
        expected.encode(),
      );
      expect(wrote(SettingsKeys.calendarGridFilters), isFalse);
      expect(await settings.getCalendarGridFilters(), grid);
    });

    test("setFilterGroupReportCategories: the Calendar's row is deleted when "
        "the result is empty, the Overview's is {}", () async {
      const gym = CalendarGridFilters(hiddenCategoryIds: {'gym'});
      await settings.setCalendarGridFilters(gym);
      await settings.setCalendarOverviewFilters(gym);

      await storeLinks(calendarLink);
      final fromCalendar = await settings.setFilterGroupReportCategories(
        const {},
      );
      expect(fromCalendar?.owner, calendarPage);
      expect(fromCalendar?.filters, CalendarGridFilters.none);
      expect(await stored(SettingsKeys.calendarGridFilters), isNull);

      await storeLinks(overviewLink);
      final fromOverview = await settings.setFilterGroupReportCategories(
        const {},
      );
      expect(fromOverview?.owner, overview);
      expect(fromOverview?.filters, CalendarGridFilters.none);
      expect(await stored(SettingsKeys.calendarOverviewFilters), '{}');
    });

    test('setFilterGroupReportCategories: calendar_overview_categories is '
        'never written', () async {
      await storeLegacy('gym');
      counter.reset();

      await storeLinks(overviewLink);
      await settings.setFilterGroupReportCategories({'c0'});
      await settings.setFilterGroupReportCategories(const {});
      await storeLinks(calendarLink);
      await settings.setFilterGroupReportCategories({'gym'});

      expect(wrote(SettingsKeys.calendarOverviewCategories), isFalse);
      expect(await stored(SettingsKeys.calendarOverviewCategories), 'gym');
      expect(
        await stored(SettingsKeys.calendarOverviewFilters),
        const CalendarGridFilters(hiddenCategoryIds: {'p0'}).encode(),
      );
    });
  });

  group('the Checks page (AX)', () {
    test('opens on the week; a stored or unknown name decodes', () async {
      final fresh = await settings.getCalendarChecksSettings();
      expect(fresh.scale, CheckScale.week);
      expect(fresh.appearance, const CalendarAppearance());
      expect(fresh.hapticFeedback, SettingsKeys.defaultHapticFeedback);

      await settings.setCalendarChecksScale(CheckScale.year);
      expect(
        await db.userSettingsDao.getValue(SettingsKeys.checksScale),
        'year',
      );
      expect(
        (await settings.getCalendarChecksSettings()).scale,
        CheckScale.year,
      );

      await db.userSettingsDao.setValue(SettingsKeys.checksScale, 'decade');
      expect(
        (await settings.getCalendarChecksSettings()).scale,
        CheckScale.week,
      );
    });

    test(
      'reads the week start and the haptic switch in one statement',
      () async {
        await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
        await settings.setHapticFeedback(false);
        counter.reset();
        final loaded = await settings.getCalendarChecksSettings();

        expect(counter.count, 1);
        expect(counter.selects, hasLength(1));
        expect(loaded.appearance.weekStart, CalendarWeekStart.sunday);
        expect(loaded.hapticFeedback, isFalse);
      },
    );
  });
}
