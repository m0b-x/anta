import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/pages/calendar_settings_page.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_palette_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';

import '../database/support/db_test_support.dart';

/// The Filtering section's "Quick filter rows" slider: the Filters sheet's
/// saved-filter chip runs, two until the person moves it, stored when they
/// do.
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
  }

  Finder rowId() =>
      find.bySemanticsIdentifier(SemanticsIds.calendarSavedFilterChipRows);

  Slider slider(WidgetTester tester) => tester.widget<Slider>(
    find.descendant(of: rowId(), matching: find.byType(Slider)),
  );

  testWidgets('two by default, under Filter chips; a commit stores it and it '
      'reads back on the next visit', (tester) async {
    await pumpPage(tester);
    expect(
      slider(tester).value,
      SettingsKeys.defaultCalendarSavedFilterChipRows,
    );
    expect(slider(tester).min, SettingsKeys.minCalendarSavedFilterChipRows);
    expect(slider(tester).max, SettingsKeys.maxCalendarSavedFilterChipRows);
    expect(
      find
          .text('Up to 2 rows of saved filters as chips at the top of Filters')
          .hitTestable(),
      findsOneWidget,
    );
    expect(
      tester.getRect(rowId()).top,
      greaterThanOrEqualTo(
        tester
            .getRect(
              find.bySemanticsIdentifier(SemanticsIds.calendarShowFilterChips),
            )
            .bottom,
      ),
    );

    slider(tester).onChanged!(0);
    await tester.pump();
    slider(tester).onChangeEnd!(0);
    await settle(tester);

    expect(slider(tester).value, 0);
    // Past the invisible templates the caption's slot is sized by.
    expect(
      find
          .text('No saved filters as chips at the top of Filters')
          .hitTestable(),
      findsOneWidget,
    );
    expect(await tester.runAsync(settings.getCalendarSavedFilterChipRows), 0);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpPage(tester);
    expect(slider(tester).value, 0);

    await tester.pumpWidget(const SizedBox.shrink());
  });
}
