import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/services/app_navigator.dart';

import 'support/editor_walk.dart';
import 'support/seated_editor_harness.dart';
import 'support/shell_harness.dart';

/// What the walks call stuck: a page that Back does not take away, and none
/// that only takes its time.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeatedEditorHarness app;

  setUpAll(() async => app = await SeatedEditorHarness.open());
  tearDownAll(() => app.close());
  setUp(() => app.begin(notes: {'a': 'alpha'}));

  /// Opens the note and writes in it, with every write held from then on.
  Future<Completer<void>> openUnwritten(WidgetTester tester) async {
    await app.pumpPhone(tester);
    final editor = await app.openNote(tester, id: 'a');
    await editor.type(tester, ' and on');
    return app.shelf.updateGate = Completer<void>();
  }

  Future<void> close(WidgetTester tester, Completer<void> held) async {
    held.complete();
    await SeatedEditorHarness.settle(tester);
    await SeatedEditorHarness.unmount(tester);
  }

  testWidgets('a page that goes late is not stuck', (tester) async {
    final held = await openUnwritten(tester);
    await tester.runAsync(() async {
      Timer(const Duration(seconds: 1), held.complete);
    });
    expect(await Walk(app, tester, isPhone: true).leaveEach(), isEmpty);
    expect(app.editors, isEmpty);
    await SeatedEditorHarness.unmount(tester);
  });

  testWidgets('a note whose write is never answered is stuck', (tester) async {
    final held = await openUnwritten(tester);
    expect(await Walk(app, tester, isPhone: true).leaveEach(), ['a stays']);
    await close(tester, held);
  });

  testWidgets('a page that refuses to go is stuck', (tester) async {
    await app.pumpPhone(tester);
    await app.openNote(tester, id: 'a');
    unawaited(
      AppNavigator.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) =>
              const PopScope(canPop: false, child: StubPage('that stays')),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(await Walk(app, tester, isPhone: true).leaveEach(), [
      'a page that shows no note stays',
    ]);
    await SeatedEditorHarness.unmount(tester);
  });
}
