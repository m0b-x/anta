import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/row_metrics.dart';
import 'package:anta/widgets/calendar_check_sheet_parts.dart';
import 'package:anta/widgets/form_rows.dart';

/// The checks' sizer (`sheets.md` §1): a row laid out over every value it
/// can show, so a choice never moves what lies below it.
void main() {
  const short = 'Total';
  const long = 'Times at least, a value that takes a second line';

  FormPickerRow row(String value, {VoidCallback? onTap, String? id}) =>
      FormPickerRow(
        glyph: Icons.functions_rounded,
        label: 'Use',
        value: value,
        identifier: id,
        onTap: onTap,
      );

  Future<void> pump(WidgetTester tester, Widget child) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: const TextScaler.linear(2.0)),
          child: child!,
        ),
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(
              horizontal: RowMetrics.groupInset,
            ),
            child: FormRowGroup(
              children: [
                child,
                FormPickerRow(label: 'Next', value: 'below', onTap: () {}),
              ],
            ),
          ),
        ),
      ),
    );
  }

  CheckSizedRow sized(String value, VoidCallback onTap) => CheckSizedRow(
    dividerIndent: FormMetrics.dividerIndentGlyph,
    candidates: [row(short), row(long)],
    child: row(value, onTap: onTap, id: 'live'),
  );

  testWidgets('the row is as tall as its tallest value, whichever it shows', (
    tester,
  ) async {
    await pump(tester, row(short, onTap: () {}));
    final alone = tester.getSize(find.byType(FormPickerRow).first).height;
    await pump(tester, row(long, onTap: () {}));
    final tallest = tester.getSize(find.byType(FormPickerRow).first).height;
    expect(tallest, greaterThan(alone), reason: 'the long value wraps');

    await pump(tester, sized(short, () {}));
    final below = tester.getRect(find.text('below'));
    expect(tester.getSize(find.byType(CheckSizedRow)).height, tallest);
    await pump(tester, sized(long, () {}));
    expect(tester.getSize(find.byType(CheckSizedRow)).height, tallest);
    expect(tester.getRect(find.text('below')), below);
  });

  testWidgets('only the live row is drawn, announced and tapped', (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    var taps = 0;
    await pump(tester, sized(short, () => taps++));

    for (final value in [short, long]) {
      final candidate = find.descendant(
        of: find.byType(Opacity),
        matching: find.text(value),
      );
      expect(candidate, findsOneWidget, reason: value);
      final opacity = tester.widget<Opacity>(
        find.ancestor(of: candidate, matching: find.byType(Opacity)).first,
      );
      expect(opacity.opacity, 0);
    }
    expect(find.bySemanticsLabel(RegExp(long)), findsNothing);
    expect(find.bySemanticsLabel(RegExp('^Use')), findsOneWidget);

    await tester.tap(find.bySemanticsIdentifier('live'));
    expect(taps, 1);
    handle.dispose();
  });

  testWidgets('the group draws the live row\'s hairline indent', (
    tester,
  ) async {
    await pump(tester, sized(short, () {}));
    expect(
      tester.widget<Divider>(find.byType(Divider)).indent,
      FormMetrics.dividerIndentGlyph,
    );
    expect(
      FormRowGroup.indentOf(
        const CheckSizedRow(
          dividerIndent: FormMetrics.dividerIndentPlain,
          candidates: [],
          child: SizedBox(),
        ),
      ),
      FormMetrics.dividerIndentPlain,
    );
  });
}
