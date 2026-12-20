import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/services/settings_service.dart';

import '../database/support/db_test_support.dart';

/// The links' one settings row (`docs/calendar-linked-views-roadmap.md`
/// §4.1): stored as one JSON list, deleted when empty, republished to the
/// facade by the writer and cleared with it by `SettingsService.reset`.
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

  setUp(() async {
    CalendarLinks.resetConfiguration();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
  });

  tearDown(() async {
    SettingsService.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    await db.close();
  });

  test('a fresh install has no links', () async {
    expect(await settings.getCalendarViewLinks(), CalendarViewLinks.none);
  });

  test('the links round-trip through one JSON list', () async {
    await settings.setCalendarViewLinks(links);

    expect(
      await db.userSettingsDao.getValue(SettingsKeys.calendarViewLinks),
      links.encode(),
    );
    expect(await settings.getCalendarViewLinks(), links);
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

    expect(await settings.getCalendarViewLinks(), CalendarViewLinks.none);
  });

  test('the getter reads the row and leaves the facade alone', () async {
    await db.userSettingsDao.setValue(
      SettingsKeys.calendarViewLinks,
      links.encode(),
    );
    final epoch = CalendarLinks.epoch;

    expect(await settings.getCalendarViewLinks(), links);

    expect(CalendarLinks.links, CalendarViewLinks.none);
    expect(CalendarLinks.epoch, epoch);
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
}
