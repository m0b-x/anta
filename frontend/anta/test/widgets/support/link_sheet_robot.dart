import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/widgets/calendar_link_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

/// Drives the link sheet — [CalendarLinkSheet] — for the suites: they say
/// what the user does and read what the form shows. Controls are tapped by
/// their `SemanticsIds`, the handles a device flow uses; a row's state is
/// read off the row widget.
class LinkSheetRobot {
  const LinkSheetRobot(this.tester);

  final WidgetTester tester;

  Finder get _sheet => find.byType(CalendarLinkSheet);

  Finder _in(Finder matching) =>
      find.descendant(of: _sheet, matching: matching);

  Finder _byId(String id) => find.bySemanticsIdentifier(id);

  Finder get _dialog => find.byType(AlertDialog);

  bool get isOpen => _sheet.evaluate().isNotEmpty;

  Finder checkRow(String id) => _in(
    find.byWidgetPredicate(
      (widget) => widget is FormCheckRow && widget.identifier == id,
    ),
  );

  FormCheckRow _row(String id) => tester.widget<FormCheckRow>(checkRow(id));

  bool isChecked(String id) => _row(id).checked;

  bool isEnabled(String id) => _row(id).onChanged != null;

  String? captionOf(String id) => _row(id).caption;

  bool has(String id) => _byId(id).evaluate().isNotEmpty;

  /// The page rows' and the parts' ids.
  static String page(CalendarViewPage page) =>
      SemanticsIds.linkSheetPage(page.name);
  static const String filters = SemanticsIds.linkSheetShareFilters;
  static const String period = SemanticsIds.linkSheetSharePeriod;
  static String startWith(CalendarViewPage page) =>
      SemanticsIds.linkSheetStartWith(page.name);

  /// The Start-with rows, in the order drawn.
  List<FormCheckRow> get startWithRows => [
    for (final element in _in(
      find.byWidgetPredicate(
        (widget) =>
            widget is FormCheckRow &&
            (widget.identifier?.startsWith('link-sheet-start-with-') ?? false),
      ),
    ).evaluate())
      element.widget as FormCheckRow,
  ];

  String _captionIn(String id) => tester
      .widget<Text>(find.descendant(of: _byId(id), matching: find.byType(Text)))
      .data!;

  String get pagesCaption => _captionIn(SemanticsIds.linkSheetPagesCaption);

  String get shareCaption => _captionIn(SemanticsIds.linkSheetShareCaption);

  FormHeaderTextButton get _save => tester.widget<FormHeaderTextButton>(
    _in(find.byType(FormHeaderTextButton)),
  );

  bool get canSave => _save.onPressed != null;

  String? get saveHint => _save.semanticsHint;

  String get title =>
      tester.widget<FormSheetHeader>(_in(find.byType(FormSheetHeader))).title;

  Future<void> tap(String id) async {
    await tester.ensureVisible(_byId(id));
    await tester.pumpAndSettle();
    await tester.tap(_byId(id));
    await tester.pumpAndSettle();
  }

  Future<void> tick(CalendarViewPage page) => tap(LinkSheetRobot.page(page));

  Future<void> save() => tap(SemanticsIds.linkSheetSave);

  Future<void> close() => tap(SemanticsIds.linkSheetClose);

  /// Remove link, then the confirmation's Remove or its cancel.
  Future<void> remove({bool confirm = true}) async {
    await tap(SemanticsIds.linkSheetRemove);
    await tester.tap(
      _byId(
        confirm
            ? SemanticsIds.linkSheetRemoveConfirm
            : SemanticsIds.sheetCancel,
      ),
    );
    await tester.pumpAndSettle();
  }

  bool get isAskingToRemove =>
      _byId(SemanticsIds.linkSheetRemoveConfirm).evaluate().isNotEmpty;

  Future<void> systemBack() async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  /// A tap on the scrim above the sheet.
  Future<void> tapBarrier() async {
    final size = tester.view.physicalSize / tester.view.devicePixelRatio;
    await tester.tapAt(Offset(size.width / 2, 8));
    await tester.pumpAndSettle();
  }

  /// Drags the sheet down by its handle, past where a bottom sheet closes.
  Future<void> dragDown() async {
    await tester.drag(_in(find.byType(FormSheetHandle)), const Offset(0, 600));
    await tester.pumpAndSettle();
  }

  bool get isAskingToDiscard =>
      _byId(SemanticsIds.unsavedDialog).evaluate().isNotEmpty;

  Future<void> discard() async {
    await tester.tap(
      find.descendant(of: _dialog, matching: find.byType(FilledButton)),
    );
    await tester.pumpAndSettle();
  }

  Future<void> keepEditing() async {
    await tester.tap(_byId(SemanticsIds.unsavedKeepEditing));
    await tester.pumpAndSettle();
  }
}
