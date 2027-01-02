import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/pages/calendar_check_detail_page.dart';
import 'package:anta/pages/calendar_checks_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/calendar_check_period_sheet.dart';
import 'package:anta/widgets/form_sheet_presenter.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:anta/widgets/split_panel.dart';

import 'support/holding_page.dart';
import 'support/seated_calendar_harness.dart';
import 'support/shell_harness.dart';

/// An event clicked in a sheet of a page of the Mac's: the sheet leaves by its
/// own way out, and the calendar lies over the page and not over the window;
/// where something stays, so does everything beneath it.
void main() {
  const checks = NavDestination(NavDestinationKind.calendarChecks);
  const report = NavDestination(NavDestinationKind.calendarReport);
  final calendar = SeatedCalendar.register();
  late int alerts;

  setUp(() {
    alerts = 0;
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'SystemSound.play') alerts++;
          return null;
        });
    SettingsPanelRoute.forgetLastLeft();
    CalendarChecks.updateCache(
      List.unmodifiable([
        CalendarCheck(
          id: 'weekly',
          rules: const [CheckRule(target: 3)],
          createdAt: DateTime.utc(2025, 1, 1),
        ),
      ]),
    );
  });

  tearDown(() {
    TestWidgetsFlutterBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, null);
    CalendarChecks.resetCache();
  });

  ShellController shell() => calendar.shell.controller;

  void click({bool isSecond = false}) => unawaited(
    AppNavigator.toCalendarOccurrence(
      day: isSecond ? SeatedCalendar.two : SeatedCalendar.one,
      eventId: isSecond ? 'leg' : 'dentist',
      from: ShellColumn.detail,
    ),
  );

  Future<void> openReport(WidgetTester tester) async {
    await calendar.pumpShell(tester);
    unawaited(calendar.shell.open(report));
    await calendar.settle(tester);
  }

  /// Shows [sheet] over the Report, as the page it is opened from does.
  void openOver(WidgetTester tester, Widget sheet) => unawaited(
    showFormSheet<void>(
      tester.element(find.text('page calendarReport')),
      kind: FormSheetKind.filler,
      builder: (_) => sheet,
    ),
  );

  Future<void> expectCalendarOver(
    WidgetTester tester,
    NavDestination section, {
    DateTime? day,
  }) async {
    await calendar.waitForGrid(tester);
    await calendar.settle(tester);
    expect(shell().section, section);
    expect(shell().isCoveringShown, isTrue);
    expect(calendar.selected, day ?? SeatedCalendar.one);
    expect(calendar.details, findsOneWidget);
    expect(find.byType(AppSidebar), findsOneWidget);
    expect(AppNavigator.routeObserver.pageRoutes, hasLength(1));
    // What the next launch opens.
    expect(calendar.shell.history.stack, [section]);
    expect(alerts, 0);
  }

  void expectKept(NavDestination section) {
    expect(shell().section, section);
    expect(shell().covering, isNull);
    expect(calendar.page, findsNothing);
    expect(calendar.shell.history.stack, [section]);
  }

  testWidgets("from a period's sheet of a check: the sheet is gone, the "
      'calendar lies over Checks beside the sidebar, and the check is there '
      'again behind it', (tester) async {
    await calendar.pumpShell(tester);
    unawaited(
      calendar.shell.open(
        checks,
        page: CalendarChecksPage.forTesting(
          service: CalendarCheckReportService(),
          clock: () => DateTime(2025, 6, 18, 10),
          nextFrame: () => Future<void>.value(),
          sliceClock: () => Duration.zero,
        ),
      ),
    );
    await calendar.settle(tester);
    await tester.tap(calendar.byId(SemanticsIds.checksRow('weekly')));
    await calendar.settle(tester);
    await tester.tap(calendar.byId(SemanticsIds.checkDetailRule(0)));
    await calendar.settle(tester);
    final sheet = find.byType(CalendarCheckPeriodSheet);
    expect(sheet, findsOneWidget);

    click();
    await expectCalendarOver(tester, checks);
    expect(sheet, findsNothing);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await calendar.settle(tester);
    expect(await AppNavigator.goBack(), isTrue);
    await calendar.settle(tester);
    expect(find.byType(CalendarCheckDetailPage), findsOneWidget);
    expect(find.byType(CalendarChecksPage), findsOneWidget);
  });

  testWidgets('a form asks first: a no keeps it and the page, without a sound, '
      'a yes leads to the calendar, to the newest of two clicks', (
    tester,
  ) async {
    await openReport(tester);
    var asked = 0;
    openOver(tester, _Form(onAsked: () => asked++));
    await calendar.settle(tester);
    final form = find.text('a form');
    Future<void> answer(String word) async {
      await tester.tap(find.text(word));
      await calendar.settle(tester);
    }

    click();
    await calendar.settle(tester);
    expect(find.text('discard?'), findsOneWidget);
    expectKept(report);
    await answer('no');
    expect(form, findsOneWidget);
    expect(find.text('discard?'), findsNothing);
    expectKept(report);
    expect(alerts, 0, reason: 'the question has said why');

    click();
    await calendar.settle(tester);
    click(isSecond: true);
    await calendar.settle(tester);
    expect(find.text('discard?'), findsOneWidget);
    expect(asked, 2, reason: 'the question that stands is for both');
    expectKept(report);
    await answer('yes');
    expect(form, findsNothing);
    await expectCalendarOver(tester, report, day: SeatedCalendar.two);
  });

  testWidgets('one that stays without a question keeps all of it, and the '
      'alert sounds', (tester) async {
    await openReport(tester);
    openOver(
      tester,
      const PopScope(canPop: false, child: Text('a step under way')),
    );
    await calendar.settle(tester);
    click();
    await calendar.settle(tester);
    expect(find.text('a step under way'), findsOneWidget);
    expect(alerts, 1);
    expectKept(report);
  });

  testWidgets('a sheet whose opener goes elsewhere with its answer has the '
      'road dropped', (tester) async {
    const alertsPlace = NavDestination(NavDestinationKind.alerts);
    await openReport(tester);
    unawaited(
      showFormSheet<void>(
        tester.element(find.text('page calendarReport')),
        kind: FormSheetKind.filler,
        builder: (_) => const Text('a sheet'),
      ).then((_) => calendar.shell.open(alertsPlace)),
    );
    await calendar.settle(tester);
    click();
    await calendar.settle(tester);
    expect(find.text('a sheet'), findsNothing);
    expectKept(alertsPlace);
  });

  testWidgets('a popover keeps what its Done would', (tester) async {
    await openReport(tester);
    String? kept;
    final anchor = tester.element(find.text('page calendarReport'));
    unawaited(
      showFormSheet<String>(
        anchor,
        kind: FormSheetKind.subSheet,
        anchor: anchor,
        builder: (context) => FormPopoverDraft(
          primaryAction: () =>
              () => Navigator.pop(context, 'chosen'),
          isClean: () => false,
          child: const Text('a popover'),
        ),
      ).then((value) => kept = value),
    );
    await calendar.settle(tester);
    expect(calendar.popover, findsOneWidget);
    click();
    await expectCalendarOver(tester, report);
    expect(kept, 'chosen');
    expect(find.text('a popover'), findsNothing);
  });

  testWidgets('Settings in the middle of a step keep all of it, and the alert '
      'sounds once', (tester) async {
    await openReport(tester);
    unawaited(
      calendar.shell.open(
        const NavDestination(NavDestinationKind.markdownSettings),
        page: const PaneHold(isHeld: true, child: StubPage('of settings')),
      ),
    );
    await calendar.settle(tester);
    click();
    await calendar.settle(tester);
    expect(find.text('page of settings'), findsOneWidget);
    expect(alerts, 1);
    expectKept(report);
  });

  testWidgets('Settings over the page are asked as by any road: a no keeps the '
      'panel and the page beneath, a yes leads on', (tester) async {
    final held = Held();
    await openReport(tester);
    unawaited(
      calendar.shell.open(
        const NavDestination(NavDestinationKind.markdownSettings),
        page: HoldingPage(held),
      ),
    );
    await calendar.settle(tester);
    for (final mayGo in [false, true]) {
      held
        ..isDirty = true
        ..mayGo = mayGo;
      click();
      await calendar.settle(tester);
      expect(find.text('unsaved'), findsOneWidget);
      expectKept(report);
      await tester.tap(find.text('answer'));
      await calendar.settle(tester);
      if (!mayGo) {
        expect(find.text('page of settings'), findsOneWidget);
        expectKept(report);
      }
    }
    expect(find.text('page of settings'), findsNothing);
    await expectCalendarOver(tester, report);
  });
}

/// A form with something typed in it, whose way out asks.
class _Form extends StatelessWidget {
  const _Form({required this.onAsked});

  final VoidCallback onAsked;

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: false,
    onPopInvokedWithResult: (didPop, _) async {
      if (didPop) return;
      onAsked();
      final navigator = Navigator.of(context);
      final mayGo = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          content: const Text('discard?'),
          actions: [
            for (final (word, answer) in [('no', false), ('yes', true)])
              TextButton(
                onPressed: () => Navigator.pop(context, answer),
                child: Text(word),
              ),
          ],
        ),
      );
      if (mayGo ?? false) navigator.pop();
    },
    child: const Text('a form'),
  );
}
