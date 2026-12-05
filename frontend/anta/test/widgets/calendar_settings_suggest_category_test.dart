import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/pages/calendar_settings_page.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_palette_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/settings_section_list.dart';

import '../database/support/db_test_support.dart';

/// The Events section's "Suggest a category" switch: off until the person
/// turns it on, stored when they do, and read back on the next visit.
void main() {
  late AppDatabase db;
  late SettingsService settings;

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarPaletteService.reset();
    CalendarEventService.reset();
    PublicHolidayService.reset();
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    await CalendarEventService.forTesting(db);
    await PublicHolidayService.forTesting(db);
  });

  tearDown(() async {
    CalendarEventService.reset();
    PublicHolidayService.reset();
    SettingsService.reset();
    CalendarPaletteService.reset();
    EventAlerts.configureDefaultDayMinute(null);
    DatabaseLifecycle.notifyDatabaseSwitching();
    await db.close();
  });

  /// Drift answers on futures `FakeAsync` alone never completes, so real time
  /// and pumped frames are interleaved rather than `pumpAndSettle` used.
  Future<void> settle(WidgetTester tester, {int rounds = 14}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  Future<void> pumpPage(WidgetTester tester) async {
    tester.view.physicalSize = const Size(800, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        key: UniqueKey(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: const CalendarSettingsPage(),
      ),
    );
    await settle(tester);
    await tester.scrollUntilVisible(
      find.bySemanticsIdentifier(SemanticsIds.calendarSuggestCategory),
      300,
      scrollable: find
          .descendant(
            of: find.byType(SettingsSectionList),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    await settle(tester, rounds: 2);
  }

  SwitchListTile tile(WidgetTester tester) => tester.widget<SwitchListTile>(
    find.widgetWithText(SwitchListTile, 'Suggest a category'),
  );

  testWidgets('off by default, a tap stores it on, and it reads back on the '
      'next visit', (tester) async {
    await pumpPage(tester);
    expect(tile(tester).value, isFalse);
    expect(
      find.text(
        'Offer a category for a new event from its title, learned from your '
        'own events',
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.calendarSuggestCategory),
    );
    await settle(tester);
    expect(tile(tester).value, isTrue);
    expect(await tester.runAsync(settings.getEventCategorySuggestions), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpPage(tester);
    expect(tile(tester).value, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('sits between Description length and Delete all events', (
    tester,
  ) async {
    await pumpPage(tester);
    final limit = tester.getRect(
      find.bySemanticsIdentifier(SemanticsIds.calendarDescriptionLimit),
    );
    final suggest = tester.getRect(
      find.bySemanticsIdentifier(SemanticsIds.calendarSuggestCategory),
    );
    await tester.scrollUntilVisible(
      find.bySemanticsIdentifier(SemanticsIds.calendarDeleteAllEvents),
      100,
      scrollable: find
          .descendant(
            of: find.byType(SettingsSectionList),
            matching: find.byType(Scrollable),
          )
          .first,
    );
    final deleteAll = tester.getRect(
      find.bySemanticsIdentifier(SemanticsIds.calendarDeleteAllEvents),
    );
    final suggestNow = tester.getRect(
      find.bySemanticsIdentifier(SemanticsIds.calendarSuggestCategory),
    );
    expect(suggest.top, greaterThanOrEqualTo(limit.bottom));
    expect(deleteAll.top, greaterThanOrEqualTo(suggestNow.bottom));

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
