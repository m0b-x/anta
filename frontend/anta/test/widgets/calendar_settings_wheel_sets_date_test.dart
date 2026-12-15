import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/pages/calendar_settings_page.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/calendar_palette_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/settings_section_list.dart';

import '../database/support/db_test_support.dart';

/// The Events section's "Date wheel sets the date" switch: off until the
/// person turns it on, stored when they do — and the single-date picker,
/// which reads it once it is open, answers on the wheel's Apply with it on.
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
      find.bySemanticsIdentifier(SemanticsIds.calendarWheelSetsDate),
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
    find.widgetWithText(SwitchListTile, 'Date wheel sets the date'),
  );

  testWidgets('off by default, a tap stores it on, and it reads back on the '
      'next visit', (tester) async {
    await pumpPage(tester);
    expect(tile(tester).value, isFalse);
    expect(
      find.text(
        'A date picked on the wheel is set at once, without returning to the '
        'month',
      ),
      findsOneWidget,
    );

    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.calendarWheelSetsDate),
    );
    await settle(tester);
    expect(tile(tester).value, isTrue);
    expect(await tester.runAsync(settings.getDatePickerWheelSetsDate), isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await pumpPage(tester);
    expect(tile(tester).value, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  Future<List<DateTime?>> openPicker(WidgetTester tester) async {
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final results = <DateTime?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                results.add(
                  await CalendarDatePickerSheet.pickSingle(
                    context,
                    initialDate: DateTime.utc(2026, 9, 25),
                    firstDate: CalendarBounds.earliest,
                    lastDate: CalendarBounds.latest,
                    appearance: const CalendarAppearance(),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    return results;
  }

  testWidgets('a read that fails leaves the default: the wheel returns to '
      'the grid and nothing is thrown', (tester) async {
    await tester.runAsync(() async {
      await settings.setDatePickerWheelSetsDate(true);
      // The service over a closed database: every read throws.
      final closed = await openTestDatabase();
      await closed.close();
      SettingsService.reset();
      SettingsService.forTesting(closed);
    });
    final results = await openPicker(tester);
    await settle(tester);
    expect(tester.takeException(), isNull);

    await tester.tap(find.text('September 2026'));
    await settle(tester);
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.monthYearTyped));
    await settle(tester, rounds: 4);
    await tester.enterText(find.byType(TextField), '3/2/2027');
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.monthYearApply));
    await settle(tester);

    expect(results, isEmpty);
    expect(find.text('February 2027'), findsOneWidget);
  });

  testWidgets('a sheet closed before the read lands answers null and throws '
      'nothing', (tester) async {
    await tester.runAsync(() => settings.setDatePickerWheelSetsDate(true));
    final results = await openPicker(tester);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.datePickerCancel));
    await settle(tester);

    expect(results, [null]);
    expect(tester.takeException(), isNull);
  });

  testWidgets('the single-date picker obeys the stored setting', (
    tester,
  ) async {
    await tester.runAsync(() => settings.setDatePickerWheelSetsDate(true));
    tester.view.physicalSize = const Size(412, 915);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final results = <DateTime?>[];
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                results.add(
                  await CalendarDatePickerSheet.pickSingle(
                    context,
                    initialDate: DateTime.utc(2026, 9, 25),
                    firstDate: CalendarBounds.earliest,
                    lastDate: CalendarBounds.latest,
                    appearance: const CalendarAppearance(),
                  ),
                );
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await settle(tester);

    await tester.tap(find.text('September 2026'));
    await settle(tester);
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.monthYearTyped));
    await settle(tester, rounds: 4);
    await tester.enterText(find.byType(TextField), '3/2/2027');
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.monthYearApply));
    await settle(tester);

    expect(results, [DateTime.utc(2027, 2, 3)]);
    expect(find.byType(CalendarDatePickerSheet), findsNothing);
  });
}
