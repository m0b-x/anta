import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/generator_config.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/generator_sheet.dart';
import 'package:anta/widgets/markdown_bar.dart';

/// What `GeneratorSheet.show` gave back, and everything it called meanwhile.
class GeneratorOutcome {
  /// Every draft handed over, in order: one per visit is the contract.
  final List<GeneratorConfig> drafts = [];

  /// The ids whose value was read.
  final List<String> reads = [];

  bool isDone = false;
  GeneratorRequest? request;
}

/// Drives the Generator — [GeneratorSheet] — for the suites: they say what
/// the user does and read what the form shows.
///
/// The controls are found by their `SemanticsIds`, the handles a device flow
/// uses; what a row shows is read off the row widget, which stays readable
/// under a menu, where the semantics tree does not.
class GeneratorSheetRobot {
  const GeneratorSheetRobot(this.tester);

  final WidgetTester tester;

  /// A Friday.
  static final DateTime today = DateTime(2026, 12, 25);

  /// Opens the sheet from a bare page of [size] and settles on it.
  Future<GeneratorOutcome> open({
    GeneratorConfig initial = GeneratorConfig.fresh,
    int maxLines = 100,
    String appDateFormat = 'yyyy-MM-dd',
    List<GeneratorCounterChoice> counters = const [],
    Map<String, int> counterValues = const {},
    Future<int?> Function(String id)? readCounter,
    List<CustomMarkdownShortcut> barShortcuts = const [],
    String locale = 'en',
    double textScale = 1,
    Size size = const Size(360, 780),
    bool dark = false,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    final outcome = GeneratorOutcome();
    await tester.pumpWidget(
      MaterialApp(
        // A second visit in one test starts from a page of its own.
        key: UniqueKey(),
        theme: dark ? AppTheme.dark() : AppTheme.light(),
        locale: Locale(locale),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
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
                outcome.request = await GeneratorSheet.show(
                  context,
                  initial: initial,
                  maxLines: maxLines,
                  appDateFormat: appDateFormat,
                  counters: counters,
                  readCounter: (id) async {
                    outcome.reads.add(id);
                    if (readCounter != null) return readCounter(id);
                    return counterValues[id];
                  },
                  onDraft: outcome.drafts.add,
                  barShortcuts: barShortcuts,
                  today: today,
                );
                outcome.isDone = true;
              },
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return outcome;
  }

  // --- Finding --------------------------------------------------------------

  Finder get sheet => find.byType(GeneratorSheet);

  bool get isOpen => sheet.evaluate().isNotEmpty;

  /// The widget that puts [id] on a control; it exists wherever the form is
  /// scrolled to, so a row under the fold can be brought into view first.
  Finder carrier(String id) => find.descendant(
    of: sheet,
    matching: find.byWidgetPredicate(
      (widget) => widget is Semantics && widget.properties.identifier == id,
    ),
  );

  T _row<T extends Widget>(bool Function(T row) matches) => tester.widget<T>(
    find.descendant(
      of: sheet,
      matching: find.byWidgetPredicate(
        (widget) => widget is T && matches(widget),
      ),
    ),
  );

  FormPickerRow _pickerRow(String id) =>
      _row<FormPickerRow>((row) => row.identifier == id);

  FormMenuRow _menuRow(String id) =>
      _row<FormMenuRow>((row) => row.identifier == id);

  Future<void> tap(String id) async {
    await tester.ensureVisible(carrier(id));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsIdentifier(id));
    await tester.pumpAndSettle();
  }

  /// The tap a screen reader performs: no pointer, so nothing that hangs on
  /// a touch outside a field happens.
  Future<void> activate(String id) async {
    if (carrier(id).evaluate().isNotEmpty) {
      await tester.ensureVisible(carrier(id));
      await tester.pumpAndSettle();
    }
    final node = tester.getSemantics(find.bySemanticsIdentifier(id));
    node.owner!.performAction(node.id, SemanticsAction.tap);
    await tester.pumpAndSettle();
  }

  Future<void> _tapItem(Finder item) async {
    await tester.ensureVisible(item);
    await tester.pumpAndSettle();
    await tester.tap(item);
    await tester.pumpAndSettle();
  }

  // --- Leaving --------------------------------------------------------------

  Future<void> insert() => tap(SemanticsIds.generatorInsert);

  Future<void> close() => tap(SemanticsIds.generatorClose);

  Future<void> tapBarrier() async {
    await tester.tapAt(const Offset(180, 10));
    await tester.pumpAndSettle();
  }

  Future<void> systemBack() async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  Future<void> dragDown() async {
    await tester.fling(
      find.byType(FormSheetHandle),
      const Offset(0, 600),
      2000,
    );
    await tester.pumpAndSettle();
  }

  /// The page pops everything over it — a sync that closes the note.
  Future<void> popFromOutside() async {
    tester
        .state<NavigatorState>(find.byType(Navigator).first)
        .popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();
  }

  bool get canInsert =>
      tester
          .widget<FilledButton>(
            find.descendant(of: sheet, matching: find.byType(FilledButton)),
          )
          .onPressed !=
      null;

  /// What a screen reader hears beside Insert: why it is held.
  String get insertHint => tester
      .getSemantics(find.bySemanticsIdentifier(SemanticsIds.generatorInsert))
      .getSemanticsData()
      .hint;

  // --- The preview ----------------------------------------------------------

  List<String> get _preview => tester
      .widget<Semantics>(carrier(SemanticsIds.generatorPreview))
      .properties
      .label!
      .split('\n');

  /// "12 lines", "100 lines · limit".
  String get previewCount => _preview.first.split(', ').skip(1).join(', ');

  /// The rows the card shows, or the reason it is empty.
  List<String> get previewLines => _preview.sublist(1);

  /// The line-break marks the card draws, each with its ink.
  List<Color?> get previewMarks {
    for (final mark in tester.widgetList<Icon>(_previewMark)) {
      expect(mark.icon, Icons.keyboard_return_rounded);
    }
    return [
      for (final mark in tester.widgetList<Icon>(_previewMark)) mark.color,
    ];
  }

  Finder get _previewMark => find.descendant(
    of: carrier(SemanticsIds.generatorPreview),
    matching: find.byType(Icon),
  );

  /// The boxes of the texts in the card, the number and the line of each row
  /// in turn.
  List<Rect> get previewTexts => [
    for (final element
        in find
            .descendant(
              of: carrier(SemanticsIds.generatorPreview),
              // The texts, and not the marks inside them.
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is RichText &&
                    find
                        .descendant(
                          of: _previewMark,
                          matching: find.byWidget(widget),
                        )
                        .evaluate()
                        .isEmpty,
              ),
            )
            .evaluate()
            // The section label and its count.
            .skip(2))
      if (element.renderObject case final RenderBox box)
        box.localToGlobal(Offset.zero) & box.size,
  ];

  /// The ink the count over the card is drawn in.
  Color? get previewCountColor => tester
      .widget<RichText>(
        find
            .descendant(
              of: carrier(SemanticsIds.generatorPreview),
              matching: find.byType(RichText),
            )
            .at(1),
      )
      .text
      .style
      ?.color;

  /// Whether the preview stands above the form instead of scrolling with it.
  bool get previewPinned => find
      .descendant(
        of: find
            .descendant(of: sheet, matching: find.byType(SingleChildScrollView))
            .first,
        matching: carrier(SemanticsIds.generatorPreview),
      )
      .evaluate()
      .isEmpty;

  // --- The texts ------------------------------------------------------------

  Finder _field(String id) =>
      find.descendant(of: carrier(id), matching: find.byType(EditableText));

  EditableText _editable(String id) => tester.widget<EditableText>(_field(id));

  TextEditingController controllerOf(String id) => _editable(id).controller;

  String textIn(String id) => controllerOf(id).text;

  bool hasFocus(String id) => _editable(id).focusNode.hasFocus;

  Future<void> focus(String id) async {
    await tester.ensureVisible(carrier(id));
    await tester.pumpAndSettle();
    await tester.showKeyboard(_field(id));
    await tester.pumpAndSettle();
  }

  Future<void> type(String id, String text) async {
    await focus(id);
    await tester.enterText(_field(id), text);
    await tester.pumpAndSettle();
  }

  /// Whether any field has the focus.
  bool get isTyping => tester
      .widgetList<EditableText>(
        find.descendant(of: sheet, matching: find.byType(EditableText)),
      )
      .any((field) => field.focusNode.hasFocus);

  /// The caret of the field [id], in the field's own box.
  (Rect caret, Size field) caretIn(String id) {
    final editable = tester.state<EditableTextState>(_field(id)).renderEditable;
    return (
      editable.getLocalRectForCaret(controllerOf(id).selection.extent),
      editable.size,
    );
  }

  /// The caret of the field [id] on the screen, as tall as its line.
  Rect caretOnScreen(String id) {
    final editable = tester.state<EditableTextState>(_field(id)).renderEditable;
    final (caret, _) = caretIn(id);
    return caret.shift(editable.localToGlobal(Offset.zero));
  }

  /// The row the field [id] stands in, and the part of the screen the form
  /// scrolls in above the keyboard.
  (Rect row, Rect view) rowAndView(String id) {
    final row = find
        .ancestor(
          of: carrier(id),
          matching: find.byWidgetPredicate(
            (widget) => widget is FormEntryRow || widget is FormStepperRow,
          ),
        )
        .first;
    final body = find
        .descendant(of: sheet, matching: find.byType(SingleChildScrollView))
        .first;
    final view = tester.getRect(body);
    final media = MediaQuery.of(tester.element(sheet));
    final keyboard = media.size.height - media.viewInsets.bottom;
    return (
      tester.getRect(row),
      Rect.fromLTRB(
        view.left,
        view.top,
        view.right,
        view.bottom < keyboard ? view.bottom : keyboard,
      ),
    );
  }

  /// Takes the focus from whatever is typed in, as the keyboard's Done does.
  Future<void> done() async {
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
  }

  /// The span the field [id] draws, as the framework asks for it.
  TextSpan drawnSpan(String id) {
    final field = _editable(id);
    return field.controller.buildTextSpan(
      context: tester.element(_field(id)),
      style: field.style,
      withComposing: true,
    );
  }

  static final List<String> stripChips = [
    SemanticsIds.generatorMarker('task'),
    SemanticsIds.generatorMarker('bullet'),
    SemanticsIds.generatorMarker('number'),
    SemanticsIds.generatorToken('n'),
    SemanticsIds.generatorToken('k'),
    SemanticsIds.generatorToken('c1'),
    SemanticsIds.generatorToken('c2'),
  ];

  bool get stripShown =>
      carrier(SemanticsIds.generatorMarker('task')).evaluate().isNotEmpty;

  bool get barShown => find
      .descendant(of: sheet, matching: find.byType(MarkdownBar))
      .evaluate()
      .isNotEmpty;

  /// Where a chip of the strip stands.
  Rect get strip => tester.getRect(carrier(SemanticsIds.generatorToken('n')));

  Rect get bar => tester.getRect(carrier(SemanticsIds.generatorBar));

  /// The strip and the bar, with the line they stand under.
  Finder get dock => find.descendant(
    of: sheet,
    matching: find.byWidgetPredicate(
      (widget) => widget is TextFieldTapRegion && widget.child is Column,
    ),
  );

  /// Taps the bar's button of the shortcut [id].
  Future<void> tapShortcut(
    String id, {
    PointerDeviceKind kind = PointerDeviceKind.touch,
  }) async {
    await tester.tap(
      find.descendant(
        of: carrier(SemanticsIds.generatorBar),
        matching: carrier(SemanticsIds.markdownBarShortcut(id)),
      ),
      kind: kind,
    );
    await tester.pumpAndSettle();
  }

  bool chipEnabled(String id) =>
      _row<FormChip>((chip) => chip.identifier == id).onTap != null;

  /// The chip's words, the part that is never cut last.
  String chipLabel(String id) {
    final chip = _row<FormChip>((chip) => chip.identifier == id);
    return [chip.label, ?chip.labelSuffix].join(' ');
  }

  // --- The rows -------------------------------------------------------------

  Future<void> pickMiddle(GeneratorMiddle middle) =>
      tap(SemanticsIds.generatorMiddle(middle.name));

  String get startValue => _pickerRow(SemanticsIds.generatorStart).value!;

  bool get startEnabled => _pickerRow(SemanticsIds.generatorStart).enabled;

  String get untilValue => _pickerRow(SemanticsIds.generatorUntil).value!;

  bool get untilEnabled => _pickerRow(SemanticsIds.generatorUntil).enabled;

  bool get untilPinned =>
      carrier(SemanticsIds.generatorUntilClear).evaluate().isNotEmpty;

  /// Opens the day picker of the row [id] and taps [day] in the month it
  /// opens on, [months] forward.
  Future<void> pickDay(String id, int day, {int months = 0}) async {
    await tap(id);
    final picker = find.byType(CalendarDatePickerSheet);
    for (var i = 0; i < months; i++) {
      await tester.tap(
        find.descendant(
          of: picker,
          matching: find.byIcon(Icons.chevron_right_rounded),
        ),
      );
      await tester.pumpAndSettle();
    }
    await tester.tap(
      find.descendant(of: picker, matching: find.text('$day')).first,
    );
    await tester.pumpAndSettle();
  }

  FormStepperRow _stepper(String id) => id == SemanticsIds.generatorEach
      ? _row<FormStepperRow>((row) => row.valueInLabelNode)
      : _row<FormStepperRow>((row) => row.fieldIdentifier == id);

  /// The number the stepper [id] shows, in its field or as text.
  String stepperValue(String id) {
    final row = _stepper(id);
    return row.controller?.text ?? row.value;
  }

  bool stepperEnabled(String id) => _stepper(id).enabled;

  bool canStepDown(String id) => _stepper(id).onDecrement != null;

  bool canStepUp(String id) => _stepper(id).onIncrement != null;

  Future<void> stepDown(String id) => tap(SemanticsIds.generatorLess(id));

  Future<void> stepUp(String id) => tap(SemanticsIds.generatorMore(id));

  String get stepLabel => _stepper(SemanticsIds.generatorStep).label;

  bool get canReset =>
      _row<FormActionRow>(
        (row) => row.identifier == SemanticsIds.generatorReset,
      ).onTap !=
      null;

  /// The words of a stepper's two buttons.
  (String less, String more) stepperTooltips(String id) =>
      (_stepper(id).decrementTooltip, _stepper(id).incrementTooltip);

  Future<void> reset() => tap(SemanticsIds.generatorReset);

  Future<void> undoReset() async {
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.snackbarUndo));
    await tester.pumpAndSettle();
  }

  // --- More options ---------------------------------------------------------

  String get moreLabel => _row<FormActionRow>(
    (row) => row.identifier == SemanticsIds.generatorMoreOptions,
  ).label;

  Future<void> toggleMore() => tap(SemanticsIds.generatorMoreOptions);

  String menuValue(String id) => _menuRow(id).value;

  /// Read through the row the menu row draws: its callback's type is the
  /// menu's own.
  bool menuEnabled(String id) => _pickerRow(id).enabled;

  Future<void> pick(String rowId, String itemId) async {
    await tap(rowId);
    await _tapItem(find.bySemanticsIdentifier(itemId, skipOffstage: false));
  }

  Finder _menuItem(String label) => find.ancestor(
    of: find.text(label),
    matching: find.byWidgetPredicate((widget) => widget is FormMenuChoiceItem),
  );

  /// Picks the item that reads [label], for a menu of the user's own names.
  Future<void> pickLabel(String rowId, String label) async {
    await tap(rowId);
    await _tapItem(_menuItem(label));
  }

  /// Whether the item that reads [label] can be picked; the menu is closed
  /// again.
  Future<bool> itemEnabled(String rowId, String label) async {
    await tap(rowId);
    final enabled = tester.widget<FormMenuChoiceItem>(_menuItem(label)).enabled;
    await systemBack();
    return enabled;
  }

  bool get backwardsEnabled =>
      _row<FormSwitchRow>(
        (row) => row.identifier == SemanticsIds.generatorBackwards,
      ).onChanged !=
      null;

  FormWeekdayRow get _weekdays => _row<FormWeekdayRow>((_) => true);

  bool get weekdaysEnabled => _weekdays.enabled;

  Set<int> get weekdays => _weekdays.weekdays;

  Future<void> tapWeekday(int weekday) =>
      tap(SemanticsIds.generatorWeekday(weekday));

  /// The line under the weekdays.
  FormCaption get weekdaysCaption =>
      (_weekdays.caption! as FormCaptionSlot).child as FormCaption;

  /// Where every row from How many down stands, by its id.
  Map<String, double> get rowTops => {
    for (final id in [
      SemanticsIds.generatorAfter,
      SemanticsIds.generatorCount,
      SemanticsIds.generatorUntil,
      SemanticsIds.generatorEach,
      SemanticsIds.generatorReset,
      SemanticsIds.generatorMoreOptions,
      SemanticsIds.generatorUnit,
      SemanticsIds.generatorBackwards,
      SemanticsIds.generatorWeekday(1),
      SemanticsIds.generatorFormat,
      SemanticsIds.generatorSeparator,
      SemanticsIds.generatorBeforeSeries,
      SemanticsIds.generatorCounter(1),
      SemanticsIds.generatorCounterOp(2),
    ])
      id: tester.getTopLeft(carrier(id)).dy,
  };
}
