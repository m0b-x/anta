import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/widgets/chart_setup_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

/// Drives the Lines group of an open chart setup — the trend's switch, its
/// days and the flat lines (`docs/note-charts-specs/lines.md` §9) — by its
/// ids, never a widget type in a test body.
class ChartSetupLinesRobot {
  const ChartSetupLinesRobot(this.tester);

  final WidgetTester tester;

  /// The switches, in the group's order; the days' row stands under the
  /// first.
  static const List<String> switches = [
    SemanticsIds.chartSetupAverage,
    SemanticsIds.chartSetupStatMean,
    SemanticsIds.chartSetupStatMedian,
    SemanticsIds.chartSetupStatExtremes,
  ];

  Finder byId(String id) => find.descendant(
    of: find.byType(ChartSetupSheet),
    matching: find.bySemanticsIdentifier(id),
  );

  Finder get _field => find.descendant(
    of: byId(SemanticsIds.chartSetupAverageDays),
    matching: find.byType(EditableText),
  );

  FormSwitchRow switchRow(String id) => tester.widget<FormSwitchRow>(
    find.ancestor(of: byId(id), matching: find.byType(FormSwitchRow)),
  );

  Finder get _daysRow => find.ancestor(
    of: byId(SemanticsIds.chartSetupAverageDays),
    matching: find.byType(FormStepperRow),
  );

  FormStepperRow get daysRow => tester.widget<FormStepperRow>(_daysRow);

  String get days => tester.widget<EditableText>(_field).controller.text;

  TextSelection get daysSelection =>
      tester.widget<EditableText>(_field).controller.selection;

  bool get daysFocused =>
      tester.widget<EditableText>(_field).focusNode.hasFocus;

  /// The five rows top down.
  List<Rect> get rects => [
    for (final (i, id) in switches.indexed) ...[
      tester.getRect(byId(id)),
      if (i == 0) tester.getRect(_daysRow),
    ],
  ];

  Future<void> tap(String id) async {
    await tester.ensureVisible(byId(id));
    await tester.pumpAndSettle();
    await tester.tap(byId(id));
    await tester.pumpAndSettle();
  }

  /// Types [text] over the days and leaves the field focused.
  Future<void> typeDays(String text) async {
    await tester.ensureVisible(_field);
    await tester.pumpAndSettle();
    await tester.enterText(_field, text);
    await tester.pumpAndSettle();
  }

  Future<void> less() => tap(SemanticsIds.chartSetupAverageDaysLess);

  Future<void> more() => tap(SemanticsIds.chartSetupAverageDaysMore);

  /// The keyboard's own Done.
  Future<void> keyboardDone() async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  Future<void> groupBy(String bucket) async {
    await tap(SemanticsIds.chartSetupBucket);
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.chartSetupBucketItem(bucket)),
    );
    await tester.pumpAndSettle();
  }
}
