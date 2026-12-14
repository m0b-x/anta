import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/utils/note_chart_date_format.dart';
import 'package:anta/widgets/chart_dates_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

/// What `ChartDatesSheet.show` resolved to.
class ChartDatesOutcome {
  ({String? dates})? result;
  bool returned = false;
}

/// Drives a chart's Dates sheet — [ChartDatesSheet] — by its
/// `chart-dates-*` ids, never a widget type in a test body.
class ChartDatesRobot {
  const ChartDatesRobot(this.tester);

  final WidgetTester tester;

  static const String _openLabel = 'open dates';

  /// The day every suite writes its examples from (`dates.md` §7).
  static final DateTime december14 = DateTime(2026, 12, 14);

  static List<String> get optionIds => [
    SemanticsIds.chartDatesAny,
    for (var i = 0; i < NoteChartDateFormat.premade.length; i++)
      SemanticsIds.chartDatesPremade(i),
    SemanticsIds.chartDatesCustom,
  ];

  Finder get sheet => find.byType(ChartDatesSheet);

  Finder byId(String id) =>
      find.descendant(of: sheet, matching: find.bySemanticsIdentifier(id));

  Finder get _field => find.descendant(
    of: byId(SemanticsIds.chartDatesCustomField),
    matching: find.byType(EditableText),
  );

  /// Opens the sheet from a button, as the setup does. [countAtTap] makes
  /// the counts in the tap, before the sheet is built, as the setup's
  /// `_openDates` does; it wins over [counts].
  Future<ChartDatesOutcome> show({
    String? dates,
    Future<Map<String, int>>? counts,
    Future<Map<String, int>> Function()? countAtTap,
    DateTime? today,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    Size surface = const Size(360, 780),
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    final outcome = ChartDatesOutcome();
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
                outcome.result = await ChartDatesSheet.show(
                  context,
                  dates: dates,
                  counts: countAtTap?.call() ?? counts,
                  today: today ?? december14,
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

  FormCheckRow _row(String id) => tester.widget<FormCheckRow>(
    find.ancestor(of: byId(id), matching: find.byType(FormCheckRow)),
  );

  /// The option [id]'s label and caption as handed in.
  String labelOf(String id) => _row(id).label;

  String? captionOf(String id) => _row(id).caption;

  /// The ids of the checked options — one at most.
  List<String> get checkedIds => [
    for (final id in optionIds)
      if (_row(id).checked) id,
  ];

  SemanticsData semanticsOf(String id) =>
      tester.getSemantics(byId(id)).getSemanticsData();

  Rect rectOf(String id) => tester.getRect(byId(id));

  Rect get helpRect => tester.getRect(
    find.descendant(
      of: sheet,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is FormCaption &&
            widget.text.startsWith(_lettersStart) &&
            widget.padding.top > 0,
      ),
    ),
  );

  /// The help line's opening letter, the same in every language.
  static const String _lettersStart = 'd ';

  /// The line the example slot shows now.
  FormCaption get example {
    final slot = tester.widget<FormCaptionSlot>(
      find.descendant(
        of: byId(SemanticsIds.chartDatesCustomExample),
        matching: find.byType(FormCaptionSlot),
      ),
    );
    final child = slot.child;
    return (child is Semantics ? child.child : child)! as FormCaption;
  }

  Rect get exampleRect => tester.getRect(
    find.descendant(
      of: byId(SemanticsIds.chartDatesCustomExample),
      matching: find.byType(FormCaptionSlot),
    ),
  );

  bool get doneEnabled =>
      tester
          .widget<FormHeaderTextButton>(
            find.ancestor(
              of: byId(SemanticsIds.chartDatesDone),
              matching: find.byType(FormHeaderTextButton),
            ),
          )
          .onPressed !=
      null;

  String get customText => tester.widget<EditableText>(_field).controller.text;

  bool get fieldFocused =>
      tester.widget<EditableText>(_field).focusNode.hasFocus;

  Future<void> tap(String id) async {
    await tester.ensureVisible(byId(id));
    await tester.pumpAndSettle();
    await tester.tap(byId(id));
    await tester.pumpAndSettle();
  }

  /// Types [text] into Custom's field, which focuses it.
  Future<void> type(String text) async {
    await tester.ensureVisible(_field);
    await tester.pumpAndSettle();
    await tester.enterText(_field, text);
    await tester.pumpAndSettle();
  }

  /// Focuses Custom's field as a tap on it would.
  Future<void> focusField() async {
    tester.widget<EditableText>(_field).focusNode.requestFocus();
    await tester.pumpAndSettle();
  }

  Future<void> done() async {
    await tester.tap(byId(SemanticsIds.chartDatesDone));
    await tester.pumpAndSettle();
  }

  Future<void> close() async {
    await tester.tap(byId(SemanticsIds.chartDatesClose));
    await tester.pumpAndSettle();
  }
}
