@Tags(['golden'])
library;

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/event_look_sheet.dart';
import 'package:anta/widgets/event_repeat_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/icon_picker_sheet.dart';
import 'package:anta/widgets/key_focus_lines.dart';

import '../database/support/db_test_support.dart';
import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// The small windows of the event form, each beside the row that opened it:
/// the row's tint in the dark, Look with its icon picker in the same place,
/// Repeat in the longest language at a zoom.
void main() {
  late AppDatabase db;

  setUpAll(() => initializeDateFormatting('de'));

  setUp(() async {
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    CalendarCategories.updateCache([
      for (final (i, seed) in CalendarCategories.builtInSeeds.indexed)
        CalendarCategory(
          id: seed.id,
          name: seed.id,
          colorValue: seed.colorValue,
          iconKey: seed.iconKey,
          sortOrder: i,
          isBuiltIn: true,
        ),
    ]);
  });

  // As the app has it: what the mouse opened shows no focus line.
  setUp(KeyFocusLines.install);
  tearDown(KeyFocusLines.uninstall);

  tearDown(() async {
    CalendarCategories.updateCache(const []);
    SettingsService.reset();
    await db.close();
  });

  final light = macGoldenCells.first;

  GoldenCell german({required bool dark, required double textScale}) =>
      GoldenCell(
        dark: dark,
        locale: const Locale('de'),
        textScale: textScale,
        size: light.size,
        platform: TargetPlatform.macOS,
      );

  Future<void> look(BuildContext anchor) => EventLookSheet.show(
    anchor,
    anchor: anchor,
    draft: const EventLookDraft(),
    category: CalendarCategories.resolve('gym'),
  );

  Future<void> repeat(BuildContext anchor) => EventRepeatSheet.show(
    anchor,
    anchor: anchor,
    draft: const EventRepeatDraft(
      recurring: true,
      kind: RepeatKind.weekly,
      weekdays: {DateTime.thursday},
    ),
    startDate: DateTime.utc(2026, 8, 20),
    appearance: const CalendarAppearance(),
  );

  /// Three rows of the form, the one named by [row] pressed.
  Future<void> open(
    WidgetTester tester,
    GoldenCell cell,
    String Function(AppLocalizations l10n) row,
  ) async {
    setGoldenSurface(tester, cell);
    final l10n = lookupAppLocalizations(cell.locale);
    await tester.pumpWidget(
      goldenApp(
        cell,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: Theme.of(context).colorScheme.pageGround,
            body: Center(
              child: SizedBox(
                width: ShellMetrics.popoverWidth,
                child: FormRowGroup(
                  children: [
                    FormPickerRow(
                      glyph: Icons.palette_outlined,
                      label: l10n.eventAppearance,
                      value: l10n.eventLookDefault,
                      onOpen: look,
                    ),
                    FormPickerRow(
                      glyph: Icons.repeat_rounded,
                      label: l10n.eventRepeat,
                      onOpen: repeat,
                    ),
                    FormPickerRow(
                      glyph: Icons.flag_outlined,
                      label: l10n.eventPriority,
                      onOpen: (_) {},
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text(row(l10n)), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();
    expect(find.bySemanticsIdentifier(SemanticsIds.popover), findsOneWidget);
  }

  testWidgets('a row whose window is open', (tester) async {
    final cell = german(dark: true, textScale: 1.0);
    final errors = await layoutErrorsDuring(
      () => open(tester, cell, (l10n) => l10n.eventAppearance),
    );
    expect(errors, isEmpty);
    await expectGolden('form_row_open_mac', cell);
  });

  testWidgets('Look', (tester) async {
    final errors = await layoutErrorsDuring(
      () => open(tester, light, (l10n) => l10n.eventAppearance),
    );
    expect(errors, isEmpty);
    await expectGolden('event_look_mac', light);
  });

  testWidgets('Look at its second step', (tester) async {
    final errors = await layoutErrorsDuring(() async {
      await open(tester, light, (l10n) => l10n.eventAppearance);
      await tester.tap(
        find.text(lookupAppLocalizations(light.locale).iconLabel),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pumpAndSettle();
    });
    expect(errors, isEmpty);
    expect(find.byType(IconPickerSheet), findsOneWidget);
    await expectGolden('event_look_icon_mac', light);
  });

  testWidgets('Repeat', (tester) async {
    final cell = german(dark: false, textScale: 1.3);
    final errors = await layoutErrorsDuring(
      () => open(tester, cell, (l10n) => l10n.eventRepeat),
    );
    expect(errors, isEmpty);
    await expectGolden('event_repeat_mac', cell);
  });
}
