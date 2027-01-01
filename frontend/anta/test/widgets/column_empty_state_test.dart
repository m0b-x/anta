import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/widgets/column_empty_state.dart';

/// What a column with nothing in it can have under its words: a way out, as
/// Retry where a list could not be read.
void main() {
  Future<void> pump(WidgetTester tester, {Widget? action}) => tester.pumpWidget(
    MaterialApp(
      home: ColumnEmptyState(
        icon: Icons.show_chart_rounded,
        text: 'Nothing',
        hint: 'The next step',
        action: action,
      ),
    ),
  );

  testWidgets('its action stands under the words and takes a press', (
    tester,
  ) async {
    var pressed = 0;
    await pump(
      tester,
      action: TextButton(
        onPressed: () => pressed++,
        child: const Text('Retry'),
      ),
    );
    final retry = find.byType(TextButton);
    expect(
      tester.getTopLeft(retry).dy,
      greaterThan(tester.getBottomLeft(find.text('The next step')).dy),
    );
    expect(
      tester.getCenter(retry).dx,
      moreOrLessEquals(tester.getCenter(find.text('Nothing')).dx),
    );
    await tester.tap(retry);
    expect(pressed, 1);
  });

  testWidgets('and is not there where none is given', (tester) async {
    await pump(tester);
    expect(find.byType(TextButton), findsNothing);
  });
}
