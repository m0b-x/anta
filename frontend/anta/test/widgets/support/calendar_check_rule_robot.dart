import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/widgets/calendar_check_number_sheet.dart';
import 'package:anta/widgets/calendar_check_rule_sheet.dart';
import 'package:anta/widgets/category_picker_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

/// What `CalendarCheckRuleSheet.show` resolved to.
class CheckRuleOutcome {
  CheckRuleSheetResult? result;
  bool returned = false;

  /// The rule Done handed back, or null.
  CheckRule? get saved => switch (result) {
    CheckRuleSaved(:final rule) => rule,
    _ => null,
  };
}

/// Drives the rule sheet — [CalendarCheckRuleSheet] — through its static
/// `show`. Controls are reached by id: the sized rows lay their every value
/// out unseen under the one on show.
class CheckRuleRobot {
  const CheckRuleRobot(this.tester);

  final WidgetTester tester;

  static const String _openLabel = 'open rule';

  Finder get _sheet => find.byType(CalendarCheckRuleSheet);

  Finder byId(String id) =>
      find.descendant(of: _sheet, matching: find.bySemanticsIdentifier(id));

  /// Opens the sheet from a button, as the editor will.
  Future<CheckRuleOutcome> show({
    CheckRule? initial,
    TargetPeriod period = TargetPeriod.week,
    bool canRemove = true,
    required CheckReportInput input,
    Locale locale = const Locale('en'),
    double? textScale,
    Size? surface,
    bool dark = false,
  }) async {
    if (surface != null) {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = surface;
    }
    final outcome = CheckRuleOutcome();
    // A fresh app, so a second open in one test never lands under the first
    // one's sheet.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        darkTheme: AppTheme.dark(),
        themeMode: dark ? ThemeMode.dark : ThemeMode.light,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: textScale == null
            ? null
            : (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                outcome.result = await CalendarCheckRuleSheet.show(
                  context,
                  initial: initial,
                  period: period,
                  canRemove: canRemove,
                  input: input,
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

  bool get isOpen => _sheet.evaluate().isNotEmpty;

  Rect get sheetRect => tester.getRect(_sheet);

  Rect rectOf(String id) => tester.getRect(byId(id));

  // --- The read-back ---------------------------------------------------------

  FormCaption get _readBack =>
      tester
              .widget<Semantics>(
                find.descendant(
                  of: _sheet,
                  matching: find.byWidgetPredicate(
                    (widget) =>
                        widget is Semantics &&
                        widget.properties.identifier ==
                            SemanticsIds.checkRuleReadBack,
                  ),
                ),
              )
              .child!
          as FormCaption;

  /// The read-back's words, its no-break spaces made plain.
  String get readBack => _plain(_readBack.text);

  static String _plain(String text) => text.replaceAll(' ', ' ');

  bool get readBackIsError => _readBack.error;

  /// The read-back's whole slot, the reveal's subject.
  Rect get readBackSlotRect => tester.getRect(
    find
        .ancestor(
          of: byId(SemanticsIds.checkRuleReadBack),
          matching: find.byType(FormCaptionSlot),
        )
        .first,
  );

  // --- What is counted -------------------------------------------------------

  FormPickerRow _picker(String id) => tester.widget<FormPickerRow>(
    find.ancestor(of: byId(id), matching: find.byType(FormPickerRow)).first,
  );

  /// The Categories value, its no-break spaces made plain.
  String get categories =>
      _plain(_picker(SemanticsIds.checkRuleCategories).value!);

  String get measure => _picker(SemanticsIds.checkRuleMeasure).value!;

  FormPickerRow get numberRow => _picker(SemanticsIds.checkRuleNumber);

  Future<void> tapCategories() => _tap(byId(SemanticsIds.checkRuleCategories));

  /// Ticks or unticks [names] in the open picker, then confirms it.
  Future<void> pickCategories(List<String> names) async {
    await tapCategories();
    final picker = find.byType(CategoryPickerSheet);
    for (final name in names) {
      await tester.tap(find.descendant(of: picker, matching: find.text(name)));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.categoryPickDone));
    await tester.pumpAndSettle();
  }

  Finder _field(String id) =>
      find.descendant(of: byId(id), matching: find.byType(EditableText));

  Future<void> typeContains(String text) async {
    await tester.enterText(_field(SemanticsIds.checkRuleContains), text);
    await tester.pump();
  }

  /// Moves the focus to the filter, as a tap on it does.
  Future<void> tapContains() => _tap(_field(SemanticsIds.checkRuleContains));

  Future<void> openMeasureMenu() => _tap(byId(SemanticsIds.checkRuleMeasure));

  Future<void> pickMeasure(CheckMeasure measure) async {
    await openMeasureMenu();
    await tester.tap(
      find.bySemanticsIdentifier(
        SemanticsIds.checkRuleMeasureItem(measure.name),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tapNumber() => _tap(byId(SemanticsIds.checkRuleNumber));

  bool get numberSheetOpen =>
      find.byType(CalendarCheckNumberSheet).evaluate().isNotEmpty;

  // --- Target ----------------------------------------------------------------

  Future<void> atLeast() => _tap(byId(SemanticsIds.checkRuleAtLeast));

  Future<void> atMost() => _tap(byId(SemanticsIds.checkRuleAtMost));

  FormChip chip(String id) => tester.widget<FormChip>(
    find.ancestor(of: byId(id), matching: find.byType(FormChip)).first,
  );

  FormStepperRow get target => tester.widget<FormStepperRow>(
    find.ancestor(
      of: byId(SemanticsIds.checkRuleTarget),
      matching: find.byType(FormStepperRow),
    ),
  );

  String get targetText => tester
      .widget<EditableText>(_field(SemanticsIds.checkRuleTarget))
      .controller
      .text;

  Future<void> typeTarget(String text) async {
    await tester.enterText(_field(SemanticsIds.checkRuleTarget), text);
    await tester.pump();
  }

  Future<void> focusTarget() async {
    await tester.ensureVisible(_field(SemanticsIds.checkRuleTarget));
    await tester.pumpAndSettle();
    await tester.tap(_field(SemanticsIds.checkRuleTarget));
    await tester.pumpAndSettle();
  }

  Future<void> less() => _tap(byId(SemanticsIds.checkRuleLess));

  Future<void> more() => _tap(byId(SemanticsIds.checkRuleMore));

  // --- Leaving ---------------------------------------------------------------

  bool get canDone =>
      tester
          .widget<TextButton>(
            find.descendant(
              of: byId(SemanticsIds.checkRuleDone),
              matching: find.byType(TextButton),
            ),
          )
          .onPressed !=
      null;

  Future<void> done() => _tap(byId(SemanticsIds.checkRuleDone));

  Future<void> close() => _tap(byId(SemanticsIds.checkRuleClose));

  Future<void> remove() => _tap(byId(SemanticsIds.checkRuleRemove));

  Future<void> systemBack() async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<void> tapBarrier() async {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(Offset(size.width / 2, 8));
    await tester.pumpAndSettle();
  }

  Future<void> _tap(Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }
}
