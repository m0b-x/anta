import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/widgets/calendar_check_number_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

/// What `CalendarCheckNumberSheet.show` resolved to.
class CheckNumberOutcome {
  CheckNumber? result;
  bool returned = false;
}

/// Drives the number sheet — [CalendarCheckNumberSheet] — through its
/// static `show`. Controls are reached by id: the Use row and the preview
/// lay their every value out unseen under the one on show.
class CheckNumberRobot {
  const CheckNumberRobot(this.tester);

  final WidgetTester tester;

  static const String _openLabel = 'open number';

  Finder get _sheet => find.byType(CalendarCheckNumberSheet);

  Finder byId(String id) =>
      find.descendant(of: _sheet, matching: find.bySemanticsIdentifier(id));

  /// Opens the sheet from a button, as the rule sheet will. With [settle]
  /// false only the tap's own frame is pumped.
  Future<CheckNumberOutcome> show({
    CheckNumber? initial,
    Set<String> categoryIds = const {},
    String contains = '',
    required CheckReportInput input,
    CalendarCheckReportService? service,
    Duration Function()? sliceClock,
    Locale locale = const Locale('en'),
    double? textScale,
    Size? surface,
    bool dark = false,
    bool settle = true,
  }) async {
    if (surface != null) {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = surface;
    }
    final outcome = CheckNumberOutcome();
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
                outcome.result = await CalendarCheckNumberSheet.show(
                  context,
                  initial: initial,
                  categoryIds: categoryIds,
                  contains: contains,
                  input: input,
                  service: service,
                  sliceClock: sliceClock,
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
    if (settle) {
      await tester.pumpAndSettle();
    } else {
      await tester.pump();
    }
    return outcome;
  }

  bool get isOpen => _sheet.evaluate().isNotEmpty;

  Rect get sheetRect => tester.getRect(_sheet);

  // --- The preview -----------------------------------------------------------

  /// The slot's own child, never one of the unseen sizes under it.
  Widget get _now => tester
      .widget<FormCaptionSlot>(
        find.descendant(
          of: byId(SemanticsIds.checkNumberPreview),
          matching: find.byType(FormCaptionSlot),
        ),
      )
      .child;

  /// The preview's rows as "label|value", newest first; empty while the
  /// slot shows a caption or nothing.
  List<String> get rows {
    final now = _now;
    if (now is! FormRowGroup) return const [];
    return [
      for (final row in now.children.cast<FormPickerRow>())
        '${row.label}|${row.value}',
    ];
  }

  /// The caption on show, with whether it is in the error style; null
  /// while rows or nothing show.
  ({String text, bool error})? get caption {
    final now = _now;
    final caption = now is FormCaption
        ? now
        : now is Semantics && now.child is FormCaption
        ? now.child! as FormCaption
        : null;
    if (caption == null) return null;
    return (text: caption.text, error: caption.error);
  }

  /// Whether the slot is blank — before the first preview lands.
  bool get blank => _now is SizedBox;

  /// The section label's count, or null.
  String? get count =>
      (tester
                  .widget<FormCaptionSlot>(
                    find
                        .descendant(
                          of: _sheet,
                          matching: find.byType(FormCaptionSlot),
                        )
                        .first,
                  )
                  .child
              as FormSectionLabel)
          .trailing;

  // --- Read by ---------------------------------------------------------------

  Finder _field(String id) =>
      find.descendant(of: byId(id), matching: find.byType(EditableText));

  String get label => tester
      .widget<EditableText>(_field(SemanticsIds.checkNumberLabel))
      .controller
      .text;

  String get pattern => tester
      .widget<EditableText>(_field(SemanticsIds.checkNumberPattern))
      .controller
      .text;

  FormEntryRow _entry(String id) => tester.widget<FormEntryRow>(
    find.ancestor(of: byId(id), matching: find.byType(FormEntryRow)),
  );

  bool get labelEnabled => _entry(SemanticsIds.checkNumberLabel).enabled;

  bool get patternEnabled => _entry(SemanticsIds.checkNumberPattern).enabled;

  /// Types [text] into the label field without waiting out the debounce.
  Future<void> typeLabel(String text) async {
    await tester.enterText(_field(SemanticsIds.checkNumberLabel), text);
    await tester.pump();
  }

  Future<void> typePattern(String text) async {
    await tester.enterText(_field(SemanticsIds.checkNumberPattern), text);
    await tester.pump();
  }

  /// Waits out the debounce and every slice of the read it starts: the
  /// debounce is a timer, which no frame waits for.
  Future<void> settle() async {
    await tester.pump(CheckMetrics.previewDebounce);
    await tester.pumpAndSettle();
  }

  Future<void> custom() => _tap(byId(SemanticsIds.checkNumberCustom));

  // --- Count it as -----------------------------------------------------------

  Future<void> pickUse(CheckNumberUse use) async {
    await _tap(byId(SemanticsIds.checkNumberUse));
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.checkNumberUseItem(use.name)),
    );
    await tester.pumpAndSettle();
  }

  FormStepperRow get threshold => tester.widget<FormStepperRow>(
    find.ancestor(
      of: byId(SemanticsIds.checkNumberThreshold),
      matching: find.byType(FormStepperRow),
    ),
  );

  Future<void> typeThreshold(String text) async {
    await tester.enterText(_field(SemanticsIds.checkNumberThreshold), text);
    await tester.pump();
  }

  Future<void> less() => _tap(byId(SemanticsIds.checkNumberLess));

  Future<void> more() => _tap(byId(SemanticsIds.checkNumberMore));

  // --- Leaving ---------------------------------------------------------------

  bool get canDone =>
      tester
          .widget<TextButton>(
            find.descendant(
              of: byId(SemanticsIds.checkNumberDone),
              matching: find.byType(TextButton),
            ),
          )
          .onPressed !=
      null;

  Future<void> done() => _tap(byId(SemanticsIds.checkNumberDone));

  Future<void> close() => _tap(byId(SemanticsIds.checkNumberClose));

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
