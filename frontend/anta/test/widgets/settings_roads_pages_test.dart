import 'dart:async';

import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/models/alert_payload.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/vocabulary.dart';
import 'package:anta/pages/calendar_check_detail_page.dart';
import 'package:anta/pages/calendar_checks_page.dart';
import 'package:anta/pages/vocabulary_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/check_open_notice.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/vocabulary_service.dart';
import 'package:anta/widgets/quick_alarm_sheet.dart';
import 'package:anta/widgets/settings_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/holding_page.dart';
import 'support/seated_calendar_harness.dart';
import 'support/shell_harness.dart';

/// The two clicks whose page beneath the Mac's Settings serves them itself,
/// from a request it listens to: on the real page, which a request that comes
/// before the pane has answered would reach (G37 of `docs/macos-settings.md`).
void main() {
  final calendar = SeatedCalendar.register();
  late Held held;

  setUp(() {
    SettingsPanelRoute.forgetLastLeft();
    held = Held();
    CheckOpenNotice.instance.clearForTesting();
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
    CheckOpenNotice.instance.clearForTesting();
    CalendarChecks.resetCache();
    VocabularyService.reset();
  });

  void publish() => CheckOpenNotice.instance.publish(
    AlertPayload(
      database: 'gym_notes',
      eventId: '',
      alertId: 'c1',
      dayUtcMs: SeatedCalendar.june.millisecondsSinceEpoch,
      osId: 12,
      mode: AlertMode.notify,
      title: 'Gym',
      timeLabel: '20:00',
      categoryId: 'gym',
      isDigest: true,
      page: AlertPayload.checksPage,
      checkId: 'weekly',
    ),
    activeDatabase: 'gym_notes',
  );

  Future<void> openChecks(WidgetTester tester) async {
    unawaited(
      calendar.shell.open(
        const NavDestination(NavDestinationKind.calendarChecks),
        page: CalendarChecksPage.forTesting(
          service: CalendarCheckReportService(),
          clock: () => DateTime(2025, 6, 18, 10),
          nextFrame: () => Future<void>.value(),
          sliceClock: () => Duration.zero,
        ),
      ),
    );
    await calendar.settle(tester);
    expect(find.byType(CalendarChecksPage), findsOneWidget);
  }

  final question = find.text('unsaved');
  final pane = find.text('page of settings');
  final clicks =
      <String, (Future<void> Function(WidgetTester), VoidCallback, Finder)>{
        'a check': (
          openChecks,
          () => unawaited(
            AppNavigator.toCalendarChecksFromPlatform(publish: publish),
          ),
          find.byType(CalendarCheckDetailPage),
        ),
        'the quick alarm': (
          calendar.openCalendar,
          () => unawaited(AppNavigator.toCalendarQuickAlarm()),
          find.byType(QuickAlarmSheet),
        ),
      };

  for (final MapEntry(key: name, value: (openPage, click, arrived))
      in clicks.entries) {
    SettingsPanelRoute panel() =>
        calendar.shell.routes.pushed.whereType<SettingsPanelRoute>().single;

    Future<void> openSettings(WidgetTester tester) async {
      await calendar.pumpShell(tester);
      await openPage(tester);
      unawaited(
        calendar.shell.open(
          const NavDestination(NavDestinationKind.markdownSettings),
          page: HoldingPage(held),
        ),
      );
      await calendar.settle(tester);
      held.isDirty = true;
    }

    for (final isCovered in [false, true]) {
      testWidgets('$name clicked ${isCovered ? 'on a page over ' : 'over '}'
          'Settings that hold something: the question alone, a no leaves it at '
          'that, a yes leads there', (tester) async {
        await openSettings(tester);
        if (isCovered) {
          unawaited(
            calendar.shell.open(overWindowPlace, page: const StubPage('over')),
          );
          await calendar.settle(tester);
        }
        final top = isCovered ? find.text('page over') : pane;

        click();
        await calendar.settle(tester);
        expect(question.hitTestable(), findsOneWidget);
        expect(arrived, findsNothing);
        click();
        await calendar.settle(tester);
        expect(question.hitTestable(), findsOneWidget);
        expect(arrived, findsNothing);
        await tester.tap(find.text('answer'));
        await calendar.settle(tester);
        expect(held.asked, 1);
        expect(arrived, findsNothing);
        expect(top.hitTestable(), findsOneWidget);
        expect(CheckOpenNotice.instance.hasPending, isFalse);

        held.mayGo = true;
        click();
        await calendar.settle(tester);
        await tester.tap(find.text('answer'));
        await calendar.settle(tester);
        expect(held.asked, 2);
        expect(panel().isActive, isFalse);
        expect(arrived, findsOneWidget);
      });
    }

    testWidgets('$name clicked with a sheet over Settings arrives over that, '
        'at once and once', (tester) async {
      await openSettings(tester);
      unawaited(
        showDialog<void>(
          context: tester.element(pane),
          builder: (_) => const AlertDialog(content: Text('a sheet')),
        ),
      );
      await calendar.settle(tester);

      click();
      await calendar.settle(tester);
      expect(held.asked, 0);
      expect(arrived.hitTestable(), findsOneWidget);
      expect(panel().isActive, isTrue);
      calendar.shell.navigator.pop();
      await calendar.settle(tester);
      expect(arrived, findsNothing);
      expect(find.text('a sheet').hitTestable(), findsOneWidget);
    });
  }

  testWidgets('a check clicked over an unsaved word list: keep editing leaves '
      'the word and no check, discard leads there', (tester) async {
    Finder id(String value) => find.bySemanticsIdentifier(value);
    await calendar.pumpShell(tester);
    await openChecks(tester);
    final exercises = (await tester.runAsync(
      () async => (await VocabularyService.forTesting(
        calendar.db,
      )).createVocabulary(name: 'Exercises', terms: const ['Squat']),
    ))!;
    unawaited(
      calendar.shell.open(
        const NavDestination(NavDestinationKind.markdownSettings),
        page: const StubPage('editor settings'),
      ),
    );
    await calendar.settle(tester);
    unawaited(
      AppNavigator.push<Vocabulary>(
        tester.element(find.text('page editor settings')),
        VocabularyEditorPage(initial: exercises),
        kind: UnstampedPage.vocabularyEditor,
      ),
    );
    await calendar.settle(tester);
    final field = find.descendant(
      of: id(SemanticsIds.vocabularyEditorName),
      matching: find.byType(EditableText),
      matchRoot: true,
    );
    await tester.enterText(field, 'Gym');
    await calendar.settle(tester);

    for (final (choice, name, check) in [
      (SemanticsIds.unsavedKeepEditing, 'Gym', findsNothing),
      (SemanticsIds.unsavedDiscard, null, findsOneWidget),
    ]) {
      unawaited(AppNavigator.toCalendarChecksFromPlatform(publish: publish));
      await calendar.settle(tester);
      expect(id(SemanticsIds.unsavedDialog).hitTestable(), findsOneWidget);
      expect(find.byType(CalendarCheckDetailPage), findsNothing);
      await tester.tap(id(choice));
      await calendar.settle(tester);
      expect(id(SemanticsIds.unsavedDialog), findsNothing);
      expect(find.byType(CalendarCheckDetailPage), check);
      expect(
        tester.widgetList<EditableText>(field).firstOrNull?.controller.text,
        name,
      );
    }
  });

  testWidgets('a check clicked with no Checks page beneath Settings opens that '
      'page as the section, which takes the request', (tester) async {
    await calendar.pumpShell(tester);
    unawaited(
      calendar.shell.open(
        const NavDestination(NavDestinationKind.markdownSettings),
        page: HoldingPage(held),
      ),
    );
    await calendar.settle(tester);
    unawaited(AppNavigator.toCalendarChecksFromPlatform(publish: publish));
    expect(CheckOpenNotice.instance.hasPending, isTrue);
    await calendar.settle(tester);
    expect(find.byType(HoldingPage), findsNothing);
    expect(
      calendar.shell.controller.section?.kind,
      NavDestinationKind.calendarChecks,
    );
    expect(find.byType(CalendarChecksPage).hitTestable(), findsOneWidget);
    // The list this page reads for itself holds no check to open.
    expect(CheckOpenNotice.instance.hasPending, isFalse);
  });
}
