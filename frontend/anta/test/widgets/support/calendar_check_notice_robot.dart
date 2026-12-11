import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/widgets/calendar_check_notice_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/time_pad_sheet.dart';

/// What `CalendarCheckNoticeSheet.show` resolved to.
class CheckNoticeOutcome {
  (CheckNotice, CheckNotice)? result;
  bool returned = false;
}

/// Drives the notice sheet — [CalendarCheckNoticeSheet] — through its static
/// `show`. Controls are reached by id: the When row lays its every answer
/// out unseen under the one on show.
class CheckNoticeRobot {
  const CheckNoticeRobot(this.tester);

  final WidgetTester tester;

  static const String _openLabel = 'open notices';

  Finder get _sheet => find.byType(CalendarCheckNoticeSheet);

  Finder byId(String id) =>
      find.descendant(of: _sheet, matching: find.bySemanticsIdentifier(id));

  /// Opens the sheet from a button, as the editor does. [resultSet] and
  /// [reminderSet] left out say what the notices themselves say: set unless
  /// equal to `const CheckNotice()`.
  Future<CheckNoticeOutcome> show({
    CheckNotice result = const CheckNotice(),
    CheckNotice reminder = const CheckNotice(),
    bool? resultSet,
    bool? reminderSet,
    PeriodShape period = TargetPeriod.week,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
    bool canRemind = true,
    bool held = false,
    bool waits = false,
    bool paused = false,
    bool ended = false,
    Locale locale = const Locale('en'),
    double? textScale,
    Size? surface,
    bool dark = false,
    bool use24Hour = true,
  }) async {
    if (surface != null) {
      addTearDown(tester.view.reset);
      tester.view.devicePixelRatio = 1.0;
      tester.view.physicalSize = surface;
    }
    final outcome = CheckNoticeOutcome();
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
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(
            alwaysUse24HourFormat: use24Hour,
            textScaler: textScale == null ? null : TextScaler.linear(textScale),
          ),
          child: child!,
        ),
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () async {
                outcome.result = await CalendarCheckNoticeSheet.show(
                  context,
                  result: result,
                  reminder: reminder,
                  resultSet: resultSet ?? result != const CheckNotice(),
                  reminderSet: reminderSet ?? reminder != const CheckNotice(),
                  period: period,
                  weekStart: weekStart,
                  canRemind: canRemind,
                  held: held,
                  waits: waits,
                  paused: paused,
                  ended: ended,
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

  /// The rows and the read-back the sheet scrolls, as tall as they lay out
  /// whether or not the sheet stands at its clamp.
  Finder get body => find
      .descendant(
        of: find.descendant(
          of: _sheet,
          matching: find.byType(SingleChildScrollView),
        ),
        matching: find.byType(Column),
      )
      .first;

  // --- The read-back ---------------------------------------------------------

  Finder get _readBackNode => find.descendant(
    of: _sheet,
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is Semantics &&
          widget.properties.identifier == SemanticsIds.checkNoticeReadBack,
    ),
  );

  Semantics get readBackNode => tester.widget<Semantics>(_readBackNode);

  /// The read-back's words, its no-break spaces made plain.
  String get readBack =>
      (readBackNode.child! as FormCaption).text.replaceAll('\u{a0}', ' ');

  // --- Rows ------------------------------------------------------------------

  FormSwitchRow switchRow(String id) => tester.widget<FormSwitchRow>(
    find.ancestor(of: byId(id), matching: find.byType(FormSwitchRow)).first,
  );

  FormSwitchRow get resultSwitch => switchRow(SemanticsIds.checkNoticeResult);

  FormSwitchRow get reminderSwitch =>
      switchRow(SemanticsIds.checkNoticeReminder);

  FormPickerRow picker(String id) => tester.widget<FormPickerRow>(
    find.ancestor(of: byId(id), matching: find.byType(FormPickerRow)).first,
  );

  FormMenuRow<int> get when => tester.widget<FormMenuRow<int>>(
    find
        .ancestor(
          of: byId(SemanticsIds.checkNoticeResultWhen),
          matching: find.byType(FormMenuRow<int>),
        )
        .first,
  );

  FormStepperRow get daysBefore => tester.widget<FormStepperRow>(
    find
        .ancestor(
          of: byId(SemanticsIds.checkNoticeReminderLater),
          matching: find.byType(FormStepperRow),
        )
        .first,
  );

  Future<void> tapResult() => _tap(byId(SemanticsIds.checkNoticeResult));

  Future<void> tapReminder() => _tap(byId(SemanticsIds.checkNoticeReminder));

  Future<void> pickWhen(int offset) async {
    await _tap(byId(SemanticsIds.checkNoticeResultWhen));
    await tester.tap(
      find.bySemanticsIdentifier(
        SemanticsIds.checkNoticeResultWhenItem(offset),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> earlier() => _tap(byId(SemanticsIds.checkNoticeReminderEarlier));

  Future<void> later() => _tap(byId(SemanticsIds.checkNoticeReminderLater));

  Future<void> tapResultTime() =>
      _tap(byId(SemanticsIds.checkNoticeResultTime));

  Future<void> tapReminderTime() =>
      _tap(byId(SemanticsIds.checkNoticeReminderTime));

  /// The semantics node of the row under [id].
  SemanticsData nodeOf(String id) =>
      tester.getSemantics(byId(id)).getSemanticsData();

  bool get timePadOpen => find.byType(TimePadSheet).evaluate().isNotEmpty;

  // --- Leaving ---------------------------------------------------------------

  Future<void> done() => _tap(byId(SemanticsIds.checkNoticeDone));

  Future<void> close() => _tap(byId(SemanticsIds.checkNoticeClose));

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
