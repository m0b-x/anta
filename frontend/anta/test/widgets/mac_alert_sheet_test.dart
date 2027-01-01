import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/app_permission.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/category_alert.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/alert_gateway.dart';
import 'package:anta/services/permission_service.dart';
import 'package:anta/widgets/alert_editor_sheet.dart';
import 'package:anta/widgets/alert_type_row.dart';
import 'package:anta/widgets/form_rows.dart';

import '../goldens/support/golden_fonts.dart';
import '../services/permission_support.dart';
import '../support/mac_layout_variant.dart';
import 'support/alert_sheet_robot.dart';

/// The alert sheet on the Mac, where an alert is set and never rings: what it
/// leaves out, what it says in place of the phone's words, and that what it
/// leaves out comes back as it went in (`docs/macos-alerts.md`, A5).
///
/// The phone's sheet is `alert_editor_sheet_test.dart`; the guide's card, which
/// keeps that one on a Mac, is in `calendar_guide_try_cards_test.dart`.
void main() {
  // Real glyphs: the height of the two captions is measured here.
  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  const sound = 'content://media/internal/audio/media/42';

  const alarm = EventAlert(
    id: 'a1',
    eventId: 'e1',
    mode: AlertMode.ring,
    offsetMinutes: 10,
    daysBefore: 2,
    dayMinute: 8 * 60,
    sound: sound,
  );

  final event = CalendarEvent(
    id: 'e1',
    title: 'Leg day',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 9, 20),
    rule: const OneTimeRecurrence(),
    time: const EventTime(startMinute: 18 * 60),
  );

  Future<_Answer> openSheet(
    WidgetTester tester, {
    EventAlert alert = alarm,
    bool forCategory = false,
    bool showRemoveAfter = false,
    bool removeAfterAlert = false,
    Locale locale = const Locale('en'),
    double textScale = 1,
  }) async {
    final answer = _Answer();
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
              onPressed: () async => answer.value = await AlertEditorSheet.show(
                context,
                alert: alert,
                event: event,
                forCategory: forCategory,
                showRemoveAfter: showRemoveAfter,
                removeAfterAlert: removeAfterAlert,
              ),
              child: const Text('open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return answer;
  }

  AppLocalizations l10nOf(WidgetTester tester) =>
      AppLocalizations.of(tester.element(find.byType(AlertEditorSheet)))!;

  /// The line under the chips, and not the one that holds its height unseen.
  Finder shown(String text) => find.text(text).hitTestable();

  group('what is not of this device', () {
    for (final forCategory in [false, true]) {
      testWidgets('the sound is not offered on '
          '${forCategory ? "a category's" : "an event's"} alert', (
        tester,
      ) async {
        useMacLayout(tester);
        final sheet = AlertSheetRobot(tester);
        await openSheet(tester, forCategory: forCategory);

        expect(sheet.soundRowVisible, isFalse);
        await sheet.chooseTier(AlertMode.notify);
        expect(sheet.soundRowVisible, isFalse);
      });
    }

    testWidgets('neither the sound\'s name nor a permission is looked up, and '
        'one that is missing is not warned of', (tester) async {
      useMacLayout(tester);
      final gateway = _NamingGateway();
      GetIt.I.registerSingleton<AlertGateway>(gateway);
      addTearDown(() => GetIt.I.unregister<AlertGateway>());
      final asked = FakePermissionGateway(
        statuses: {
          for (final permission in AppPermission.values)
            permission: PermissionStatus.denied,
        },
      );
      final permissions = permissionServiceOver(asked);
      GetIt.I.registerSingleton<PermissionService>(permissions);
      addTearDown(() async {
        await GetIt.I.unregister<PermissionService>();
        await permissions.dispose();
      });

      await openSheet(tester);

      expect(gateway.named, isEmpty);
      expect(asked.statusReads, 0);
      final l10n = l10nOf(tester);
      expect(find.text(l10n.eventAlertFullScreenOff), findsNothing);
      expect(shown(l10n.eventAlertRingHintMac), findsOneWidget);
    });
  });

  for (final (language, scale) in [('en', 1.0), ('de', 1.3), ('ro', 2.0)]) {
    testWidgets('it says the phone rings, and a change of type moves nothing: '
        '$language at $scale', (tester) async {
      useMacLayout(tester);
      final sheet = AlertSheetRobot(tester);
      await openSheet(
        tester,
        showRemoveAfter: true,
        locale: Locale(language),
        textScale: scale,
      );
      final l10n = l10nOf(tester);

      expect(shown(l10n.eventAlertRingHintMac), findsOneWidget);
      expect(find.text(l10n.eventAlertRemoveAfterHintMac), findsOneWidget);
      final slot = tester.widget<FormCaptionSlot>(
        find.descendant(
          of: find.byType(AlertTypeRow),
          matching: find.byType(FormCaptionSlot),
        ),
      );
      expect(
        [for (final line in slot.candidates) (line as FormCaption).text],
        [l10n.eventAlertNotifyHintMac, l10n.eventAlertRingHintMac],
      );
      final height = tester.getSize(find.byType(AlertEditorSheet)).height;

      await sheet.chooseTier(AlertMode.notify);

      expect(shown(l10n.eventAlertNotifyHintMac), findsOneWidget);
      expect(shown(l10n.eventAlertRingHintMac), findsNothing);
      expect(tester.getSize(find.byType(AlertEditorSheet)).height, height);
      for (final phones in [
        l10n.eventAlertNotifyHint,
        l10n.eventAlertRingHint,
        l10n.eventAlertRemoveAfterHint,
        l10n.eventAlertFullScreenOff,
      ]) {
        expect(find.text(phones), findsNothing);
      }
    });
  }

  // Pins: the sheet handed all of this back before it left the sound out, and
  // has to go on doing so now that nothing on the screen would show a loss.
  group('pins: what it does not show it does not change', () {
    for (final forCategory in [false, true]) {
      final whose = forCategory ? "a category's" : "an event's";
      final stored = CategoryAlert.fromEventAlert(alarm, categoryId: 'gym');
      final before = forCategory ? stored.toEventAlert('') : alarm;

      /// The answer as its owner stores it.
      Object written(_Answer answer) {
        final saved = (answer.value! as AlertEditorSaved).alert;
        return forCategory
            ? CategoryAlert.fromEventAlert(saved, categoryId: 'gym')
            : saved;
      }

      testWidgets('$whose alarm through Done is the alarm that was there', (
        tester,
      ) async {
        useMacLayout(tester);
        final answer = await openSheet(
          tester,
          alert: before,
          forCategory: forCategory,
        );
        await AlertSheetRobot(tester).save();

        expect(written(answer), forCategory ? stored : alarm);
      });

      testWidgets('$whose alarm made a reminder keeps its sound, and made an '
          'alarm again is the one that was there', (tester) async {
        useMacLayout(tester);
        final sheet = AlertSheetRobot(tester);
        var answer = await openSheet(
          tester,
          alert: before,
          forCategory: forCategory,
        );
        await sheet.chooseTier(AlertMode.notify);
        await sheet.save();
        expect(
          written(answer),
          forCategory
              ? stored.copyWith(mode: AlertMode.notify)
              : alarm.copyWith(mode: AlertMode.notify),
        );

        answer = await openSheet(
          tester,
          alert: (answer.value! as AlertEditorSaved).alert,
          forCategory: forCategory,
        );
        await sheet.chooseTier(AlertMode.ring);
        await sheet.save();
        expect(written(answer), forCategory ? stored : alarm);
      });
    }

    for (final forCategory in [false, true]) {
      for (final mode in AlertMode.values) {
        testWidgets("${forCategory ? "a category's" : "an event's"} "
            '${mode.name} alert that is switched off and has no time of day '
            'comes back whole, with the removal', (tester) async {
          useMacLayout(tester);
          final paused = EventAlert(
            id: 'a1',
            eventId: forCategory ? '' : 'e1',
            mode: mode,
            offsetMinutes: 10,
            daysBefore: 2,
            sound: sound,
            enabled: false,
          );
          final answer = await openSheet(
            tester,
            alert: paused,
            forCategory: forCategory,
            showRemoveAfter: !forCategory,
            removeAfterAlert: !forCategory,
          );
          await AlertSheetRobot(tester).save();

          final saved = answer.value! as AlertEditorSaved;
          expect(saved.alert, paused);
          expect(saved.removeAfterAlert, !forCategory);
          expect(saved.touched, isFalse);
        });
      }
    }

    testWidgets('a new alarm names no sound, so the phone rings with its own', (
      tester,
    ) async {
      useMacLayout(tester);
      final sheet = AlertSheetRobot(tester);
      final answer = await openSheet(
        tester,
        alert: AlertEditorSheet.draft(eventId: 'e1', allDay: false),
      );
      await sheet.chooseTier(AlertMode.ring);
      await sheet.save();

      final saved = (answer.value! as AlertEditorSaved).alert;
      expect(saved.mode, AlertMode.ring);
      expect(saved.sound, isNull);
    });
  });
}

class _Answer {
  AlertEditorResult? value;
}

/// Keeps what it was asked the name of.
class _NamingGateway extends NoOpAlertGateway {
  final List<String> named = [];

  @override
  Future<String?> soundTitle(String value) async {
    named.add(value);
    return 'Sunrise';
  }
}
