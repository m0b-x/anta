@Tags(['golden'])
library;

import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/time_pad_sheet.dart';

import '../database/support/db_test_support.dart';
import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// The time pad beside the row that asked for it: light, on 12 hours with a
/// whole time typed that waits for its half of the day; dark, on 24 hours with
/// the first digit of an hour. Once more in light with the hour typed and the
/// keys back on it: one line for them, one for the minutes, which the digits go
/// to, and one for the half the pad would take.
void main() {
  late AppDatabase db;

  setUp(() async {
    SettingsService.reset();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
  });

  tearDown(() async {
    SettingsService.reset();
    await db.close();
  });

  /// The row, pressed.
  Future<void> open(WidgetTester tester, GoldenCell cell) async {
    final l10n = lookupAppLocalizations(cell.locale);
    await tester.pumpWidget(
      goldenApp(
        cell,
        home: Builder(
          builder: (context) => Scaffold(
            backgroundColor: Theme.of(context).colorScheme.pageGround,
            body: Center(
              child: SizedBox(
                width: 400,
                child: FormRowGroup(
                  children: [
                    FormPickerRow(
                      label: l10n.eventStartTime,
                      onOpen: (anchor) => TimePadSheet.pick(
                        anchor,
                        anchor: anchor,
                        initialMinute: 9 * 60,
                        title: l10n.eventStartTime,
                        caption: TimePadCaptions.endsAfter(l10n, 90),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(
      find.text(l10n.eventStartTime),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
  }

  testWidgets('time pad on the Mac, the keys on its hour', (tester) async {
    final cell = macGoldenCells.first;
    setGoldenSurface(tester, cell);
    final errors = await layoutErrorsDuring(() async {
      await open(tester, cell);
      await tester.sendKeyEvent(LogicalKeyboardKey.digit7);
      final hour = find.descendant(
        of: find.bySemanticsIdentifier(SemanticsIds.timePadHour),
        matching: find.byType(Row),
      );
      for (
        var tab = 0;
        tab < 25 && !Focus.of(tester.element(hour)).hasPrimaryFocus;
        tab++
      ) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      }
      await tester.pumpAndSettle();
      expect(Focus.of(tester.element(hour)).hasPrimaryFocus, isTrue);
    });
    expect(errors, isEmpty);
    await expectGolden('time_pad_keys_mac', cell);
  });

  for (final cell in macGoldenCells) {
    if (cell.size.width < ShellMetrics.foldWidth) continue;

    testWidgets('time pad on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await open(tester, cell);
        await tester.sendKeyEvent(LogicalKeyboardKey.digit1);
        if (!cell.dark) {
          await tester.sendKeyEvent(LogicalKeyboardKey.digit3);
          await tester.sendKeyEvent(LogicalKeyboardKey.digit0);
        }
        await tester.pumpAndSettle();
      });
      expect(errors, isEmpty);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.timePadAm),
        cell.dark ? findsNothing : findsOneWidget,
      );
      await expectGolden('time_pad_mac', cell);
    });
  }
}
