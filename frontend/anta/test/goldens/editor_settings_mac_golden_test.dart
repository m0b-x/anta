@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/widgets/focus_ring.dart';

import '../widgets/support/editor_settings_harness.dart';
import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// The Editor's page in the Mac's Settings, which stands off the settings kit
/// (G16 of `docs/macos-settings.md`): at the largest text in the smallest
/// window, and with the keys on one of its rows.
void main() {
  final editor = EditorSettingsHarness()..register();

  for (final (surface, cell, focused) in [
    ('settings_panel_mac_markdownSettings', settingsLargeTextCell, null),
    (
      'settings_panel_mac_markdownSettings_keys',
      macGoldenCells.first,
      AppLocalizationsEn().splitToolbar,
    ),
  ]) {
    testWidgets('$surface, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          editor.provide(goldenShellApp(cell, editor.shell)),
        );
        await editor.openEditor(tester);
        if (focused != null) {
          await editor.focus(
            tester,
            find
                .ancestor(
                  of: find.text(focused),
                  matching: find.byType(FocusRing),
                )
                .first,
          );
        }
      });
      expect(errors, isEmpty);
      await expectGolden(surface, cell);
      await tester.pumpWidget(const SizedBox.shrink());
      await editor.settle(tester, rounds: 3);
    });
  }
}
