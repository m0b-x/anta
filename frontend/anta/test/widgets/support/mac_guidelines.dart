import 'dart:ui' show Size;

import 'package:flutter_test/flutter_test.dart';

/// That all that is drawn has a name where it can be pressed, a target a
/// pointer can hit and a text that can be read (WCAG 2.2, AA).
Future<void> expectMacGuidelines(WidgetTester tester) async {
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(
    tester,
    meetsGuideline(
      const MinimumTapTargetGuideline(
        size: Size.square(24),
        link:
            'https://www.w3.org/WAI/WCAG22/Understanding/'
            'target-size-minimum.html',
      ),
    ),
  );
  await expectLater(tester, meetsGuideline(textContrastGuideline));
}
