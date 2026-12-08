import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar_checks/calendar_check_detail_state.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_event.dart'
    show CheckLeaveOutOutcome;
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/widgets/calendar_check_period_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

/// The page's bloc as the sheet sees it: the states a case sets by hand.
class CheckPeriodStates extends Cubit<CheckDetailState> {
  CheckPeriodStates() : super(const CheckDetailLoading());

  void set(CheckDetailState state) => emit(state);
}

/// What the sheet asked of the page while it was open.
class CheckPeriodOutcome {
  /// `CalendarCheckPeriodSheet.show` resolved: the sheet has closed.
  bool returned = false;

  /// Each write asked, `true` to leave out; answered through [answer].
  final List<bool> writes = [];
  Completer<CheckLeaveOutOutcome>? _pending;

  /// The events opened, with their days.
  final List<(CalendarEvent, DateTime)> opened = [];

  /// Answers the write in flight: written when [taken], else refused.
  void answer(bool taken) => _pending!.complete(
    taken ? CheckLeaveOutOutcome.written : CheckLeaveOutOutcome.refused,
  );

  /// Answers the write in flight with nothing sent.
  void answerNothingSent() =>
      _pending!.complete(CheckLeaveOutOutcome.nothingToSend);
}

/// Drives the period sheet — [CalendarCheckPeriodSheet] — through its static
/// `show`, over hand-built states; the page's suite drives the real bloc.
class CheckPeriodRobot {
  const CheckPeriodRobot(this.tester);

  final WidgetTester tester;

  static const String _openLabel = 'open period';

  Finder get sheet => find.byType(CalendarCheckPeriodSheet);

  Finder byId(String id) =>
      find.descendant(of: sheet, matching: find.bySemanticsIdentifier(id));

  /// The event row [id] names, as built.
  FormMeterRow row(String id) => tester.widget<FormMeterRow>(
    find.byWidgetPredicate((w) => w is FormMeterRow && w.identifier == id),
  );

  /// [id]'s caption, its no-break spaces plain.
  String captionOf(String id) => row(id).caption!.replaceAll(' ', ' ');

  Finder get exclude => byId(SemanticsIds.checkPeriodExclude);

  /// The action row as drawn: its label and whether it takes a tap.
  FormActionRow get action => tester.widget<FormActionRow>(
    find.byWidgetPredicate(
      (w) =>
          w is FormActionRow && w.identifier == SemanticsIds.checkPeriodExclude,
    ),
  );

  Future<CheckPeriodOutcome> show({
    required CheckPeriodStates states,
    required CheckPeriodResult period,
    TargetPeriod kind = TargetPeriod.week,
    Map<String, CalendarEvent> events = const {},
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
    final outcome = CheckPeriodOutcome();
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
                await CalendarCheckPeriodSheet.show(
                  context,
                  states: states,
                  period: period,
                  kind: kind,
                  eventOf: (id) => events[id],
                  onLeaveOut: (leaveOut) {
                    outcome.writes.add(leaveOut);
                    return (outcome._pending =
                            Completer<CheckLeaveOutOutcome>())
                        .future;
                  },
                  onOpenEvent: (event, day) => outcome.opened.add((event, day)),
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

  Future<void> close() async {
    await tester.tap(byId(SemanticsIds.checkPeriodClose));
    await tester.pumpAndSettle();
  }

  Future<void> tapExclude() async {
    await tester.tap(exclude);
    await tester.pump();
  }

  Future<void> tapSample(String id) async {
    await tester.tap(byId(id));
    await tester.pump();
  }
}
