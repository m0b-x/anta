import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'support/editor_test_support.dart';

void main() {
  // A phone's caret waits 100 ms before it shows, for the selection to be
  // where the tap put it.
  testWidgets('a text that goes as it takes the keys leaves no caret to show', (
    tester,
  ) async {
    expect(defaultTargetPlatform, TargetPlatform.android);
    final controller = CodeLineEditingController.fromText('alpha');
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CodeEditor(
            controller: controller,
            focusNode: focusNode,
            autofocus: false,
          ),
        ),
      ),
    );
    await settle(tester);
    focusNode.requestFocus();
    await tester.pump(const Duration(milliseconds: 16));
    expect(focusNode.hasFocus, isTrue);

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(milliseconds: 200));
    expect(tester.takeException(), isNull);
  });

  testWidgets('a key held down keeps the caret in sight, whichever half of '
      'its blink it began in', (tester) async {
    final controller = CodeLineEditingController.fromText('alpha ' * 8);
    final focusNode = FocusNode();
    addTearDown(controller.dispose);
    addTearDown(focusNode.dispose);
    const ink = Color(0xFF00FF7F);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CodeEditor(
            controller: controller,
            focusNode: focusNode,
            autofocus: false,
            style: const CodeEditorStyle(cursorColor: ink),
          ),
        ),
      ),
    );
    await settle(tester);
    controller.selection = const CodeLineSelection.collapsed(
      index: 0,
      offset: 40,
    );
    focusNode.requestFocus();
    await settle(tester);
    bool isShown() => paintsCaret(tester, ink);
    expect(isShown(), isTrue);
    await tester.pump(const Duration(milliseconds: 500));
    expect(isShown(), isFalse, reason: 'the half without it');

    final seen = <bool>[];
    for (var i = 0; i < 20; i++) {
      controller.deleteBackward();
      await tester.pump(const Duration(milliseconds: 33));
      seen.add(isShown());
    }

    expect(seen.skip(4), everyElement(isTrue));
    await teardownEditor(tester);
  });
}
