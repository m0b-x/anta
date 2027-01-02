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
/// the first digit of an hour.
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

  for (final cell in macGoldenCells) {
    if (cell.size.width < ShellMetrics.foldWidth) continue;

    testWidgets('time pad on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final l10n = lookupAppLocalizations(cell.locale);
      final errors = await layoutErrorsDuring(() async {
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
