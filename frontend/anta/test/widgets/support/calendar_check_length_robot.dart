import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/widgets/calendar_check_length_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

/// What `CalendarCheckLengthSheet.show` resolved to.
class CheckLengthOutcome {
  (int, TargetPeriod)? result;
  bool returned = false;
}

/// Drives the length sheet — [CalendarCheckLengthSheet] — through its
/// static `show` on its own, or once the editor has opened it. Controls are
/// reached by id: the Unit row lays its every value out unseen under the
/// one on show.
class CheckLengthRobot {
  const CheckLengthRobot(this.tester);

  final WidgetTester tester;

  static const String _openLabel = 'open length';

  Finder get _sheet => find.byType(CalendarCheckLengthSheet);

  Finder byId(String id) =>
      find.descendant(of: _sheet, matching: find.bySemanticsIdentifier(id));

  /// Opens the sheet from a button, as the editor does.
  Future<CheckLengthOutcome> show({
    CheckLengthForm form = CheckLengthForm.every,
    int count = 2,
    TargetPeriod unit = TargetPeriod.week,
    DateTime? from,
    DateTime Function(int count, TargetPeriod unit)? fromOf,
    required DateTime today,
    int weekStart = DateTime.monday,
    bool once = false,
    Locale locale = const Locale('en'),
    double? textScale,
    Size? surface,
  }) async {
    if (surface != null) {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = surface;
    }
    final outcome = CheckLengthOutcome();
    // A fresh app, so a second open in one test never lands under the first
    // one's sheet.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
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
                outcome.result = await CalendarCheckLengthSheet.show(
                  context,
                  form: form,
                  count: count,
                  unit: unit,
                  from: from,
                  fromOf: fromOf,
                  today: today,
                  weekStart: weekStart,
                  once: once,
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

  CalendarCheckLengthSheet get sheet =>
      tester.widget<CalendarCheckLengthSheet>(_sheet);

  Rect get sheetRect => tester.getRect(_sheet);

  // --- The number ------------------------------------------------------------

  FormStepperRow get stepper => tester.widget<FormStepperRow>(
    find.descendant(of: _sheet, matching: find.byType(FormStepperRow)),
  );

  Finder get _field => find.descendant(
    of: byId(SemanticsIds.checkLengthField),
    matching: find.byType(EditableText),
  );

  String get count => tester.widget<EditableText>(_field).controller.text;

  bool get fieldFocused =>
      tester.widget<EditableText>(_field).focusNode.hasFocus;

  bool get canLess => stepper.onDecrement != null;

  bool get canMore => stepper.onIncrement != null;

  Future<void> type(String text) async {
    await tester.enterText(_field, text);
    await tester.pump();
  }

  Future<void> focusField() => _tap(_field);

  /// Puts the caret at [offset] without changing the text.
  Future<void> moveCaret(int offset) async {
    tester.widget<EditableText>(_field).controller.selection =
        TextSelection.collapsed(offset: offset);
    await tester.pump();
  }

  Future<void> less() => _tap(byId(SemanticsIds.checkLengthLess));

  Future<void> more() => _tap(byId(SemanticsIds.checkLengthMore));

  // --- The unit --------------------------------------------------------------

  String get unit => _plain(
    tester
        .widget<FormMenuRow>(
          find.descendant(
            of: _sheet,
            matching: find.byWidgetPredicate(
              (widget) =>
                  widget is FormMenuRow &&
                  widget.identifier == SemanticsIds.checkLengthUnit,
            ),
          ),
        )
        .value,
  );

  Future<void> pickUnit(TargetPeriod unit) async {
    await _tap(byId(SemanticsIds.checkLengthUnit));
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.checkLengthUnitItem(unit.name)),
    );
    await tester.pumpAndSettle();
  }

  // --- The read-back ---------------------------------------------------------

  /// The read-back's live-region widget: a new instance after every build
  /// of the sheet.
  Semantics get readBackCarrier => tester.widget<Semantics>(
    find.descendant(
      of: _sheet,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is Semantics &&
            widget.properties.identifier == SemanticsIds.checkLengthReadBack,
      ),
    ),
  );

  FormCaption get _readBack => readBackCarrier.child! as FormCaption;

  /// The read-back's words, its no-break spaces made plain.
  String get readBack => _plain(_readBack.text);

  bool get readBackIsError => _readBack.error;

  Rect get readBackSlotRect => tester.getRect(
    find
        .ancestor(
          of: byId(SemanticsIds.checkLengthReadBack),
          matching: find.byType(FormCaptionSlot),
        )
        .first,
  );

  static String _plain(String text) => text.replaceAll('\u00a0', ' ');

  // --- Leaving ---------------------------------------------------------------

  bool get canDone =>
      tester
          .widget<TextButton>(
            find.descendant(
              of: byId(SemanticsIds.checkLengthDone),
              matching: find.byType(TextButton),
            ),
          )
          .onPressed !=
      null;

  /// What Done's node says holds it; empty while it is live.
  String get doneHint => tester
      .getSemantics(byId(SemanticsIds.checkLengthDone))
      .getSemanticsData()
      .hint;

  Future<void> done() => _tap(byId(SemanticsIds.checkLengthDone));

  Future<void> close() => _tap(byId(SemanticsIds.checkLengthClose));

  Future<void> systemBack() async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<void> tapBarrier() async {
    await tester.tapAt(const Offset(8, 8));
    await tester.pumpAndSettle();
  }

  Future<void> _tap(Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }
}
