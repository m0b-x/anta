@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/l10n/app_localizations_en.dart';

import '../widgets/support/editor_settings_harness.dart';
import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// One shortcut in the Mac's Settings, with the formatting buttons over
/// *Before*: on while it has the keys, and off while neither field has them
/// (G26 of `docs/macos-settings.md`).
void main() {
  final editor = EditorSettingsHarness()..register();
  final cell = macGoldenCells.first;
  final before = find.byWidgetPredicate(
    (widget) =>
        widget is TextField &&
        widget.decoration?.labelText == AppLocalizationsEn().markdownStart,
  );

  for (final (name, hasKeys) in const [('keys', true), ('no_keys', false)]) {
    testWidgets('one shortcut on the Mac, $name', (tester) async {
      EditableText.debugDeterministicCursor = true;
      addTearDown(() => EditableText.debugDeterministicCursor = false);
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(() async {
        await tester.pumpWidget(
          editor.provide(goldenShellApp(cell, editor.shell)),
        );
        await editor.openShortcut(tester);
        await Scrollable.ensureVisible(tester.element(before), alignment: 0.5);
        await editor.settle(tester, rounds: 3);
        if (hasKeys) {
          await tester.tap(before);
          await editor.settle(tester);
        }
      });
      expect(errors, isEmpty);
      await expectGolden('shortcut_editor_mac_$name', cell);
      await tester.pumpWidget(const SizedBox.shrink());
      await editor.settle(tester, rounds: 3);
    });
  }
}
