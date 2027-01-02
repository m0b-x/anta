import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'guide_guidelines.dart';

/// Judges a page of the Mac's Settings by the label and the contrast guideline
/// at every position of [list], in half-viewport steps: the contrast one reads
/// only what the pointer could reach, so the first screen alone says nothing
/// of the rows under it. The contrast is read as the guides' suites read it,
/// for a control that is off inside its row and for thin letters.
Future<void> expectPaneGuidelines(WidgetTester tester, Finder list) async {
  final position = tester.state<ScrollableState>(list).position;
  while (true) {
    for (final guideline in [
      labeledTapTargetGuideline,
      GuideTextContrastGuideline(viewport: tester.getRect(list)),
    ]) {
      await expectLater(
        tester,
        meetsGuideline(guideline),
        reason:
            'at ${position.pixels.round()} of '
            '${position.maxScrollExtent.round()}',
      );
    }
    if (position.extentAfter == 0) return;
    position.jumpTo(
      math.min(
        position.pixels + position.viewportDimension / 2,
        position.maxScrollExtent,
      ),
    );
    await tester.pump();
  }
}
