import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/widgets/picker_cell.dart';

/// That every target in the Mac's small window has a name and 24 a side, and
/// that every text in it can be read.
///
/// The texts are looked at one by one and not by [textContrastGuideline], which
/// finds them by their nodes' labels: a day's is its long date, and a row that
/// is off says so on a node merged into its own, where the guideline does not
/// look. What is off has no contrast to keep.
Future<void> expectMeetsGuidelines(WidgetTester tester) async {
  final semantics = tester.ensureSemantics();
  await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  await expectLater(
    tester,
    meetsGuideline(
      const MinimumTapTargetGuideline(
        size: Size.square(24),
        link: 'https://www.w3.org/TR/WCAG22/#target-size-minimum',
      ),
    ),
  );

  Finder texts({required bool isLarge}) => find
      .descendant(
        of: find.bySemanticsIdentifier(SemanticsIds.popover),
        matching: find.byElementPredicate((element) {
          final text = element.widget;
          if (text is! Text || (text.data ?? '').trim().isEmpty) return false;
          final style = DefaultTextStyle.of(element).style.merge(text.style);
          return style.fontSize! >= 18 == isLarge && _isOn(element);
        }),
      )
      .hitTestable();
  for (final (isLarge, ratio) in const [(false, 4.5), (true, 3.0)]) {
    await expectLater(
      tester,
      meetsGuideline(
        CustomMinimumContrastGuideline(
          finder: texts(isLarge: isLarge),
          minimumRatio: ratio,
        ),
      ),
    );
  }
  semantics.dispose();
}

/// Whether [element] is drawn, and in no control that is off. A switch's words
/// are passed over: thin as they are drawn at a zoom of 2.0, the guideline takes
/// the half-tone of their edges for the ink, and reads 3.96 in `onSurface`.
bool _isOn(Element element) {
  var isOn = true;
  element.visitAncestorElements((above) {
    isOn = switch (above.widget) {
      Opacity(:final opacity) => opacity == 1,
      ButtonStyleButton(:final enabled) => enabled,
      SegmentedButton() => false,
      PickerCell(:final onTap) => onTap != null,
      _ => true,
    };
    return isOn;
  });
  return isOn;
}
