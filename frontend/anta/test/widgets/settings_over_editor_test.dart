import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:material_ui/material_ui.dart';

import 'support/seated_editor_harness.dart';
import 'support/shell_harness.dart';

/// The open note under the Mac's Settings: it is stored before anything in
/// there can take the database away, and read again as they close.
void main() {
  late SeatedEditorHarness app;

  setUpAll(() async => app = await SeatedEditorHarness.open());
  tearDownAll(() => app.close());
  setUp(() {
    SettingsPanelRoute.forgetLastLeft();
    return app.begin(notes: {'a': 'alpha', 'b': 'beta'});
  });

  const settle = SeatedEditorHarness.settle;
  final l10n = AppLocalizationsEn();

  Future<void> openSettings(WidgetTester tester) async {
    unawaited(
      app.shell.open(
        const NavDestination(NavDestinationKind.databaseSettings),
        page: const StubPage('databases'),
      ),
    );
    await settle(tester);
    expect(
      find.bySemanticsIdentifier(SemanticsIds.settingsPanel),
      findsOneWidget,
    );
  }

  void testInShell(String name, WidgetTesterCallback body) =>
      testWidgets(name, (tester) async {
        try {
          await body(tester);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });

  testInShell('a word typed right before is stored as they open, before a '
      'switch of the database in them', (tester) async {
    await app.pump(tester, surface: const Size(1280, 800));
    final editor = await app.openNote(tester, id: 'a');
    await editor.type(tester, ' typed');
    expect(app.shelf.writes, isEmpty);

    await openSettings(tester);
    expect(app.shelf.writes, ['alpha typed']);
    await app.switchTo(tester, 'other');
    expect(app.shelf.writes, ['alpha typed']);
  });

  testInShell('it is on top beneath the panel, and heard of by it alone: with '
      'the panel closed it takes text again', (tester) async {
    await app.pump(tester, surface: const Size(1280, 800));
    final editor = await app.openNote(tester, id: 'a');
    await openSettings(tester);
    expect(editor.isMounted, isTrue);

    await tester.tap(find.byTooltip(l10n.close));
    await tester.pumpAndSettle();
    expect(
      find.bySemanticsIdentifier(SemanticsIds.settingsPanel),
      findsNothing,
    );
    await editor.type(tester, ' again');
    await SeatedEditorHarness.outlastAutoSave(tester);
    expect(app.shelf.bodyOf('a'), 'alpha again');
    expect(app.shell.controller.stackOf(ShellColumn.detail), hasLength(1));
  });
}
