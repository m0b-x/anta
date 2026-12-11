import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/event_time_formatter.dart';
import 'package:anta/widgets/calendar_check_editor_sheet.dart';
import 'package:anta/widgets/calendar_check_length_sheet.dart';
import 'package:anta/widgets/calendar_check_notice_sheet.dart';
import 'package:anta/widgets/calendar_check_rule_sheet.dart';
import 'package:anta/widgets/calendar_check_sheet_parts.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/form_rows.dart';

import 'calendar_check_length_robot.dart';

/// What `CalendarCheckEditorSheet.show` resolved to.
class CheckEditorOutcome {
  CalendarCheckEditorResult? result;
  bool returned = false;

  /// The check Save handed back, or null.
  CalendarCheck? get saved => switch (result) {
    CalendarCheckEditorSaved(:final check) => check,
    _ => null,
  };

  /// The id Delete handed back, or null.
  String? get deleted => switch (result) {
    CalendarCheckEditorDeleted(:final id) => id,
    _ => null,
  };
}

/// Drives the check editor — [CalendarCheckEditorSheet] — through its static
/// `show`. Controls are reached by id: the sized rows lay their every value
/// out unseen under the one on show; what a row shows is read off the row
/// widget, which stays readable under a menu, a sub-sheet or a dialog.
class CheckEditorRobot {
  const CheckEditorRobot(this.tester);

  final WidgetTester tester;

  static const String _openLabel = 'open check';

  Finder get _sheet => find.byType(CalendarCheckEditorSheet);

  Finder byId(String id) =>
      find.descendant(of: _sheet, matching: find.bySemanticsIdentifier(id));

  /// The widget that puts [id] on a control; it exists wherever the form is
  /// scrolled to.
  Finder carrier(String id) => find.descendant(
    of: _sheet,
    matching: find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.identifier == id,
    ),
  );

  /// Opens the sheet from a button, as the Checks page will. A null [locale]
  /// follows the platform's, so a test can change it under the open sheet.
  /// [use24Hour] null keeps the test binding's clock, a 12-hour one.
  Future<CheckEditorOutcome> show({
    CalendarCheck? initial,
    CalendarCheck? template,
    required CheckReportInput input,
    Locale? locale = const Locale('en'),
    double? textScale,
    Size? surface,
    bool dark = false,
    bool? use24Hour,
  }) async {
    if (surface != null) {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = surface;
    }
    final outcome = CheckEditorOutcome();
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
        builder: textScale == null && use24Hour == null
            ? null
            : (context, child) => MediaQuery(
                data: MediaQuery.of(context).copyWith(
                  textScaler: textScale == null
                      ? null
                      : TextScaler.linear(textScale),
                  alwaysUse24HourFormat: use24Hour,
                ),
                child: child!,
              ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                outcome.result = await CalendarCheckEditorSheet.show(
                  context,
                  initial: initial,
                  template: template,
                  input: input,
                  appearance: const CalendarAppearance(),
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

  // --- The name ---------------------------------------------------------------

  FormTitleRow get _title => tester.widget<FormTitleRow>(
    find.descendant(of: _sheet, matching: find.byType(FormTitleRow)),
  );

  /// The name field's placeholder, its no-break spaces made plain.
  String get nameHint => plain(_title.hint);

  String get name => _title.controller.text;

  bool get nameFocused => tester
      .widget<EditableText>(
        find.descendant(of: _sheet, matching: find.byType(EditableText)),
      )
      .focusNode
      .hasFocus;

  Future<void> typeName(String text) async {
    await tester.enterText(
      find.descendant(of: _sheet, matching: find.byType(EditableText)),
      text,
    );
    await tester.pump();
  }

  static String plain(String text) => text.replaceAll(' ', ' ');

  // --- Rules ------------------------------------------------------------------

  /// The Rules label's count, as written before its capitals.
  String get rulesCount => tester
      .widget<FormSectionLabel>(
        find
            .descendant(of: _sheet, matching: find.byType(FormSectionLabel))
            .first,
      )
      .trailing!;

  Finder ruleFinder(int n) => find
      .ancestor(
        of: byId(SemanticsIds.checkEditorRule(n)),
        matching: find.byType(FormMeterRow),
      )
      .first;

  FormMeterRow rule(int n) => tester.widget<FormMeterRow>(ruleFinder(n));

  int get ruleCount => find
      .descendant(of: _sheet, matching: find.byType(FormMeterRow))
      .evaluate()
      .length;

  /// The glyph a rule's label line ends in before the chevron, or null.
  FormTrailingGlyph? ruleGlyph(int n) {
    final glyphs = tester.widgetList<FormTrailingGlyph>(
      find.descendant(
        of: ruleFinder(n),
        matching: find.byType(FormTrailingGlyph),
      ),
    );
    return glyphs.isEmpty ? null : glyphs.first;
  }

  Future<void> tapRule(int n) => _tap(byId(SemanticsIds.checkEditorRule(n)));

  Future<void> tapAddRule() => _tap(byId(SemanticsIds.checkEditorAddRule));

  FormActionRow get addRule => tester.widget<FormActionRow>(
    find
        .ancestor(
          of: byId(SemanticsIds.checkEditorAddRule),
          matching: find.byType(FormActionRow),
        )
        .first,
  );

  bool get ruleSheetOpen =>
      find.byType(CalendarCheckRuleSheet).evaluate().isNotEmpty;

  CalendarCheckRuleSheet get ruleSheet => tester.widget<CalendarCheckRuleSheet>(
    find.byType(CalendarCheckRuleSheet),
  );

  // --- Menu rows --------------------------------------------------------------

  FormMenuRow menuRow(String id) => tester.widget<FormMenuRow>(
    find.descendant(
      of: _sheet,
      matching: find.byWidgetPredicate(
        (widget) => widget is FormMenuRow && widget.identifier == id,
      ),
    ),
  );

  /// The live row's laid-out picker row, for its form and height.
  Finder pickerOf(String id) =>
      find.ancestor(of: byId(id), matching: find.byType(FormPickerRow)).first;

  Finder slotOf(String id) =>
      find.ancestor(of: byId(id), matching: find.byType(CheckSizedRow)).first;

  /// Whether [id]'s value is drawn under its label rather than beside it.
  bool stacked(String id) {
    final live = pickerOf(id);
    final pair = tester.widget<FormLabelValue>(
      find.descendant(of: live, matching: find.byType(FormLabelValue)),
    );
    Rect textRect(String text) =>
        tester.getRect(find.descendant(of: live, matching: find.text(text)));
    return textRect(pair.value!).top >= textRect(pair.label).bottom;
  }

  String valueOf(String id) => plain(menuRow(id).value);

  /// Whether the row [id] opens its menu: the row it builds is drawn
  /// enabled exactly then.
  bool enabled(String id) => tester.widget<FormPickerRow>(pickerOf(id)).enabled;

  Future<void> openMenu(String id) => _tap(byId(id));

  Future<void> pick(String rowId, String itemId) async {
    await openMenu(rowId);
    await tester.tap(find.bySemanticsIdentifier(itemId));
    await tester.pumpAndSettle();
  }

  Future<void> pickMatch(CheckMatch match) => pick(
    SemanticsIds.checkEditorMatch,
    SemanticsIds.checkEditorMatchItem(match.name),
  );

  Future<void> pickPeriod(TargetPeriod period) => pick(
    SemanticsIds.checkEditorPeriod,
    SemanticsIds.checkEditorPeriodItem(period.name),
  );

  Future<void> pickStart(CheckStart start) => pick(
    SemanticsIds.checkEditorStart,
    SemanticsIds.checkEditorStartItem(start.name),
  );

  /// The Repeats item [name] — `day` … `year`, `custom`, `once`. Custom…
  /// leaves the length sheet open.
  Future<void> pickRepeats(String name) => pick(
    SemanticsIds.checkEditorPeriod,
    SemanticsIds.checkEditorPeriodItem(name),
  );

  /// The Until item [name] — `none`, `date`, `duration`. A date… leaves the
  /// date picker open, a duration… the length sheet.
  Future<void> pickUntil(String name) => pick(
    SemanticsIds.checkEditorUntil,
    SemanticsIds.checkEditorUntilItem(name),
  );

  /// The open menu's item [id]: its menu row, for its tick and its state.
  FormMenuChoiceItem<Object?> menuItem(String id) =>
      tester.widget<FormMenuChoiceItem<Object?>>(
        find.ancestor(
          of: find.bySemanticsIdentifier(id),
          matching: find.byWidgetPredicate(
            (widget) => widget is FormMenuChoiceItem,
          ),
        ),
      );

  /// The open menu's item [id]'s words.
  String menuLabel(String id) => (menuItem(id).child! as FormMenuItemRow).label;

  Future<void> dismissMenu() async {
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
  }

  bool get lengthSheetOpen =>
      find.byType(CalendarCheckLengthSheet).evaluate().isNotEmpty;

  /// Every [count] [unit]s through Custom… and the length sheet's Done.
  Future<void> repeatEvery(int count, TargetPeriod unit) async {
    await pickRepeats('custom');
    final length = CheckLengthRobot(tester);
    await length.pickUnit(unit);
    await length.type('$count');
    await length.done();
  }

  /// A duration of [count] [unit]s through A duration… and Done.
  Future<void> lastFor(int count, TargetPeriod unit) async {
    await pickUntil('duration');
    final length = CheckLengthRobot(tester);
    await length.pickUnit(unit);
    await length.type('$count');
    await length.done();
  }

  // --- The Period read-back ---------------------------------------------------

  FormCaption get _readBack =>
      tester.widget<Semantics>(carrier(SemanticsIds.checkEditorReadBack)).child!
          as FormCaption;

  /// The read-back's words, its no-break spaces made plain.
  String get readBack => plain(_readBack.text);

  bool get readBackIsError => _readBack.error;

  Finder get readBackSlot => find
      .ancestor(
        of: carrier(SemanticsIds.checkEditorReadBack),
        matching: find.byType(FormCaptionSlot),
      )
      .first;

  /// The scroll view's column: what a part's place within the form is read
  /// against, whatever the scroll.
  Finder get formColumn => find
      .descendant(
        of: find.descendant(
          of: _sheet,
          matching: find.byType(SingleChildScrollView),
        ),
        matching: find.byType(Column),
      )
      .first;

  bool get datePickerOpen =>
      find.byType(CalendarDatePickerSheet).evaluate().isNotEmpty;

  CalendarDatePickerSheet get datePicker => tester
      .widget<CalendarDatePickerSheet>(find.byType(CalendarDatePickerSheet));

  /// Taps [day] on the open picker's grid: a single pick answers at once.
  Future<void> pickDay(DateTime day) async {
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is CalendarDayCell && w.day == day && !w.isOutside,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> cancelDatePicker() async {
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.datePickerCancel));
    await tester.pumpAndSettle();
  }

  // --- Notifications ----------------------------------------------------------

  /// The Result or the Reminder row's value, its no-break spaces made plain.
  String noticeValue(String id) =>
      plain(tester.widget<FormPickerRow>(pickerOf(id)).value!);

  /// [minute] as the sheet writes a time.
  String time(int minute) =>
      EventTimeFormatter.formatMinute(minute, tester.element(_sheet));

  Future<void> tapResult() => _tap(byId(SemanticsIds.checkEditorResult));

  Future<void> tapReminder() => _tap(byId(SemanticsIds.checkEditorReminder));

  bool get noticeSheetOpen =>
      find.byType(CalendarCheckNoticeSheet).evaluate().isNotEmpty;

  CalendarCheckNoticeSheet get noticeSheet => tester
      .widget<CalendarCheckNoticeSheet>(find.byType(CalendarCheckNoticeSheet));

  // --- Leaving ----------------------------------------------------------------

  bool get canSave =>
      tester
          .widget<TextButton>(
            find.descendant(
              of: byId(SemanticsIds.checkEditorSave),
              matching: find.byType(TextButton),
            ),
          )
          .onPressed !=
      null;

  /// What Save's node says holds it; empty while it may save.
  String get saveHint => tester
      .getSemantics(byId(SemanticsIds.checkEditorSave))
      .getSemanticsData()
      .hint;

  Future<void> save() => _tap(byId(SemanticsIds.checkEditorSave));

  Future<void> close() => _tap(byId(SemanticsIds.checkEditorClose));

  bool get hasDelete =>
      carrier(SemanticsIds.checkEditorDelete).evaluate().isNotEmpty;

  /// Delete check, then the confirmation's [confirm] or its cancel.
  Future<void> delete({bool confirm = true}) async {
    await _tap(byId(SemanticsIds.checkEditorDelete));
    await tester.tap(
      find.bySemanticsIdentifier(
        confirm ? SemanticsIds.sheetConfirm : SemanticsIds.sheetCancel,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> systemBack() async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<void> tapBarrier() async {
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
  }

  Future<void> flingDown() async {
    await tester.fling(
      find.byType(FormSheetHandle),
      const Offset(0, 400),
      2000,
    );
    await tester.pumpAndSettle();
  }

  Finder get _dialog => find.byType(AlertDialog);

  bool get isAskingToDiscard => _dialog.evaluate().isNotEmpty;

  Future<void> discard() async {
    await tester.tap(
      find.descendant(of: _dialog, matching: find.byType(FilledButton)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> keepEditing() async {
    await tester.tap(
      find.descendant(of: _dialog, matching: find.byType(TextButton)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> _tap(Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }
}
