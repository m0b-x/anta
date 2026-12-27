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
}
