import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/chart_line_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

/// What `ChartLineSheet.show` resolved to.
class ChartLineOutcome {
  ChartReferenceLine? result;
  bool returned = false;
}

/// Drives a reference line's sheet — [ChartLineSheet] — by its
/// `chart-line-*` ids, never a widget type in a test body.
class ChartLineRobot {
  const ChartLineRobot(this.tester);

  final WidgetTester tester;

  static const String _openLabel = 'open line';

  Finder get sheet => find.byType(ChartLineSheet);

  Finder byId(String id) =>
      find.descendant(of: sheet, matching: find.bySemanticsIdentifier(id));

  Finder _fieldOf(String id) =>
      find.descendant(of: byId(id), matching: find.byType(EditableText));

  EditableText _field(String id) => tester.widget<EditableText>(_fieldOf(id));

  /// Opens the sheet from a button; a suite of the setup opens it from the
  /// setup's own rows and drives it from there.
  Future<ChartLineOutcome> show({
    ChartReferenceLine? initial,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    Size surface = const Size(360, 780),
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    final outcome = ChartLineOutcome();
    // A sheet left open by an earlier show goes with its app.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                outcome.result = await ChartLineSheet.show(
                  context,
                  initial: initial,
                );
                outcome.returned = true;
              },
              child: const Text(_openLabel),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text(_openLabel));
    await tester.pumpAndSettle();
    return outcome;
  }

  bool get isOpen => sheet.evaluate().isNotEmpty;

  String get nameText => _field(SemanticsIds.chartLineName).controller.text;

  String get numberText => _field(SemanticsIds.chartLineNumber).controller.text;

  bool get nameFocused => _field(SemanticsIds.chartLineName).focusNode.hasFocus;

  bool get numberFocused =>
      _field(SemanticsIds.chartLineNumber).focusNode.hasFocus;

  bool get doneEnabled =>
      tester
          .widget<FormHeaderTextButton>(
            find.ancestor(
              of: byId(SemanticsIds.chartLineDone),
              matching: find.byType(FormHeaderTextButton),
            ),
          )
          .onPressed !=
      null;

  SemanticsData get doneSemantics =>
      tester.getSemantics(byId(SemanticsIds.chartLineDone)).getSemanticsData();

  Rect get sheetRect => tester.getRect(sheet);

  Future<void> typeName(String text) => _type(SemanticsIds.chartLineName, text);

  Future<void> typeNumber(String text) =>
      _type(SemanticsIds.chartLineNumber, text);

  Future<void> _type(String id, String text) async {
    await tester.enterText(_fieldOf(id), text);
    await tester.pumpAndSettle();
  }

  Future<void> done() => _tap(SemanticsIds.chartLineDone);

  Future<void> close() => _tap(SemanticsIds.chartLineClose);

  Future<void> _tap(String id) async {
    await tester.tap(byId(id));
    await tester.pumpAndSettle();
  }
}
