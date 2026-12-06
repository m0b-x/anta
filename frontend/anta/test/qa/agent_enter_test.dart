import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../test_driver/qa_agent.dart' show enterBreaksLine;

void main() {
  group("the agent's Enter", () {
    Future<void> focus(WidgetTester tester, TextField field) async {
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: field)));
      await tester.showKeyboard(find.byType(TextField));
    }

    testWidgets('is a line break in a plain multiline field, where the '
        'newline action alone changes nothing', (tester) async {
      final controller = TextEditingController(text: 'Bike');
      addTearDown(controller.dispose);
      await focus(tester, TextField(controller: controller, maxLines: null));

      expect(enterBreaksLine(tester.testTextInput.setClientArgs), isTrue);

      await tester.testTextInput.receiveAction(TextInputAction.newline);
      await tester.pump();
      expect(
        controller.text,
        'Bike',
        reason: 'the keyboard inserts the break; the action does not',
      );
    });

    testWidgets('is the field\'s own action in a single-line field', (
      tester,
    ) async {
      await focus(
        tester,
        const TextField(textInputAction: TextInputAction.next),
      );

      expect(enterBreaksLine(tester.testTextInput.setClientArgs), isFalse);
    });

    testWidgets('is the action a multiline field names in place of the '
        'newline one', (tester) async {
      await focus(
        tester,
        const TextField(maxLines: null, textInputAction: TextInputAction.done),
      );

      expect(enterBreaksLine(tester.testTextInput.setClientArgs), isFalse);
    });

    test('is nothing with no field focused', () {
      expect(enterBreaksLine(null), isFalse);
    });

    test('a multiline client that names no action breaks the line', () {
      expect(
        enterBreaksLine(const {
          'inputType': {'name': 'TextInputType.multiline'},
        }),
        isTrue,
      );
    });
  });
}
