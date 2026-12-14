import 'package:flutter/semantics.dart' show SemanticsData;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/chart_timeframe_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

/// What `ChartTimeframeSheet.show` resolved to.
class ChartTimeframeOutcome {
  ChartSpan? result;
  bool returned = false;
}

/// Drives a chart's Timeframe sheet — [ChartTimeframeSheet] — by its
/// `chart-timeframe-*` ids, never a widget type in a test body.
class ChartTimeframeRobot {
  const ChartTimeframeRobot(this.tester);

  final WidgetTester tester;

  static const String _openLabel = 'open timeframe';

  /// The day every suite counts its shortcuts from (`timeframe.md` §9): a
  /// Sunday.
  static final DateTime december13 = DateTime(2026, 12, 13);

  static List<String> get shortcutIds => [
    for (final shortcut in ChartShortcut.values)
      SemanticsIds.chartTimeframeShortcut(shortcut),
  ];

  Finder get sheet => find.byType(ChartTimeframeSheet);

  Finder byId(String id) =>
      find.descendant(of: sheet, matching: find.bySemanticsIdentifier(id));

  /// Opens the sheet from a button on [initial], as the page and the setup
  /// do.
  Future<ChartTimeframeOutcome> show({
    required ChartSpan initial,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
    Locale locale = const Locale('en'),
    double textScale = 1.0,
    Size surface = const Size(360, 780),
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    final outcome = ChartTimeframeOutcome();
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
                outcome.result = await ChartTimeframeSheet.show(
                  context,
                  initial: initial,
                  appearance: CalendarAppearance(weekStart: weekStart),
                  today: december13,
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

  FormPickerRow _dayRow(String id) => tester.widget<FormPickerRow>(
    find.ancestor(of: byId(id), matching: find.byType(FormPickerRow)),
  );

  /// The From and To rows' values as written.
  String get fromText => _dayRow(SemanticsIds.chartTimeframeFrom).value!;
  String get toText => _dayRow(SemanticsIds.chartTimeframeTo).value!;

  /// The ids of the checked shortcuts — one at most.
  List<String> get checkedIds => [
    for (final id in shortcutIds)
      if (tester
          .widget<FormCheckRow>(
            find.ancestor(of: byId(id), matching: find.byType(FormCheckRow)),
          )
          .checked)
        id,
  ];

  SemanticsData semanticsOf(String id) =>
      tester.getSemantics(byId(id)).getSemanticsData();

  Rect rectOf(String id) => tester.getRect(byId(id));

  Future<void> tap(String id) async {
    await tester.ensureVisible(byId(id));
    await tester.pumpAndSettle();
    await tester.tap(byId(id));
    await tester.pumpAndSettle();
  }

  Future<void> shortcut(ChartShortcut shortcut) =>
      tap(SemanticsIds.chartTimeframeShortcut(shortcut));

  bool get pickerOpen =>
      find.byType(CalendarDatePickerSheet).evaluate().isNotEmpty;

  CalendarDatePickerSheet get picker => tester.widget<CalendarDatePickerSheet>(
    find.byType(CalendarDatePickerSheet),
  );

  /// Taps [day] on the open picker's grid: a single pick answers at once.
  Future<void> pickDay(DateTime day) async {
    await tester.tap(
      find.byWidgetPredicate(
        (w) => w is CalendarDayCell && w.day == day && !w.isOutside,
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> done() async {
    await tester.tap(byId(SemanticsIds.chartTimeframeDone));
    await tester.pumpAndSettle();
  }

  Future<void> close() async {
    await tester.tap(byId(SemanticsIds.chartTimeframeClose));
    await tester.pumpAndSettle();
  }
}
