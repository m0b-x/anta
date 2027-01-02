import 'dart:async';

import 'package:drift/drift.dart' show Variable;
import 'package:flutter/gestures.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/event_skips.dart';
import 'package:anta/constants/occurrence_descriptions.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/alert_hub_entry.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/partner_look.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/pages/alerts_page.dart';
import 'package:anta/services/alert_removal_notice.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/event_alert_service.dart';
import 'package:anta/services/event_occurrence_service.dart';
import 'package:anta/services/event_presence_service.dart';
import 'package:anta/services/event_skip_service.dart';

import '../database/support/db_test_support.dart';
import '../support/mac_layout_variant.dart';

/// *Cancel alarm* over a real calendar: the delete takes an event's rows of
/// four other tables with it, here and by sync on every device, and its Undo
/// has to bring all of them back.
void main() {
  late AppDatabase db;
  late CalendarEventService events;
  late CalendarBloc bloc;

  final tomorrow = DateTime.now().add(const Duration(days: 1));
  final first = DateTime.utc(tomorrow.year, tomorrow.month, tomorrow.day);
  final marked = first.add(const Duration(days: 1));
  final skipped = first.add(const Duration(days: 2));

  final wakeUp = CalendarEvent(
    id: 'e1',
    title: 'Wake up',
    categoryId: 'other',
    startDate: first,
    rule: const DailyRecurrence(),
    time: const EventTime(startMinute: 7 * 60),
    removeAfterAlert: true,
    tracksPresence: true,
    perOccurrenceDescriptions: true,
  );
  const alert = EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring);

  void resetServices() {
    CalendarEventService.reset();
    EventAlertService.reset();
    EventPresenceService.reset();
    EventOccurrenceService.reset();
    EventSkipService.reset();
  }

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    resetServices();
    db = await openTestDatabase();
    events = await CalendarEventService.forTesting(db);
    final alerts = await EventAlertService.forTesting(db);
    final presence = await EventPresenceService.forTesting(db);
    final texts = await EventOccurrenceService.forTesting(db);
    final skips = await EventSkipService.forTesting(db);
    await events.upsert(wakeUp);
    await alerts.replaceForEvent('e1', const [alert]);
    await presence.setStatus('e1', marked, PresenceStatus.present);
    await texts.setDescription('e1', marked, 'ran 5k');
    await skips.markSkipped('e1', skipped);
    bloc = CalendarBloc(
      service: events,
      alertReconciler: (_, _) async {},
      allAlertsReconciler: (_) async {},
    );
  });

  tearDown(() async {
    await bloc.close();
    resetServices();
    await db.close();
  });

  /// The bloc holding what is stored, and the page over the event's alert.
  Future<void> pumpPage(WidgetTester tester) async {
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(
      CalendarPageLoaded(
        allEvents: events.events,
        focusedDay: first,
        selectedDay: first,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: const Locale('en'),
        home: BlocProvider<CalendarBloc>.value(
          value: bloc,
          child: AlertsPage.forTesting(
            loadEntries: () async => [
              for (final event in events.events)
                AlertHubEntry(
                  event: event,
                  alert: alert,
                  day: first,
                  fireAt: DateTime(first.year, first.month, first.day, 7),
                ),
            ],
            loadPartnerLook: () async => const PartnerLook(),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// The database answers outside the test's clock and the page inside it, so
  /// the two take turns.
  Future<void> waitFor(WidgetTester tester, bool Function() isSo) async {
    for (var turn = 0; !isSo() && turn < 200; turn++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    expect(isSo(), isTrue);
  }

  List<String> held() => [
    for (final event in (bloc.state as CalendarPageLoaded).allEvents) event.id,
  ];

  void expectWhole() {
    expect(EventAlerts.alertsFor('e1'), const [alert]);
    expect(EventPresence.marksFor('e1'), {marked: PresenceStatus.present});
    expect(OccurrenceDescriptions.overridesFor('e1'), {marked: 'ran 5k'});
    expect(EventSkips.daysFor('e1'), {skipped});
  }

  testWidgets('its Undo brings back the event with its mark, its skipped day '
      'and its day\'s words, under one stamp', (tester) async {
    await pumpPage(tester);
    await tester.longPress(find.text('Wake up'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel alarm'));
    await waitFor(tester, () => held().isEmpty);
    expect(EventPresence.marksFor('e1'), isEmpty);
    expect(OccurrenceDescriptions.overridesFor('e1'), isEmpty);
    expect(EventSkips.daysFor('e1'), isEmpty);

    await tester.pumpAndSettle();
    await tester.tap(find.text('Undo'));
    await waitFor(tester, () => held().isNotEmpty);

    expect(held(), ['e1']);
    expectWhole();
    // One act, so one stamp on the five tables: another device merges the
    // restore as a whole.
    final stamps = await tester.runAsync(
      () => db
          .customSelect(
            'SELECT hlc_timestamp FROM calendar_events '
            'WHERE id = ? AND is_deleted = 0 '
            'UNION SELECT hlc_timestamp FROM calendar_event_absences '
            'WHERE event_id = ? AND is_deleted = 0 '
            'UNION SELECT hlc_timestamp FROM calendar_event_occurrences '
            'WHERE event_id = ? AND is_deleted = 0 '
            'UNION SELECT hlc_timestamp FROM calendar_event_skips '
            'WHERE event_id = ? AND is_deleted = 0 '
            'UNION SELECT hlc_timestamp FROM calendar_event_alerts '
            'WHERE event_id = ? AND is_deleted = 0',
            variables: [for (var i = 0; i < 5; i++) Variable<String>('e1')],
          )
          .get(),
    );
    expect(stamps, hasLength(1));
    await tester.pumpAndSettle();
  });

  Future<void> handToPartner(WidgetTester tester) async {
    await tester.runAsync(() async {
      await db.customStatement(
        "UPDATE calendar_events SET owner_id = 'partner' WHERE id = 'e1'",
      );
      await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
      await events.reload();
    });
    expect(events.events.single.fromPartner, isTrue);
  }

  testWidgets('a partner\'s event is offered none, and keeps all it has', (
    tester,
  ) async {
    await handToPartner(tester);
    await pumpPage(tester);

    final row = tester.widget<InkWell>(
      find.ancestor(of: find.text('Wake up'), matching: find.byType(InkWell)),
    );
    expect(row.onLongPress, isNull);

    // Asked for past the page, the delete is refused and hands nothing over.
    await tester.runAsync(() async {
      final removed = Completer<RemovedEventNotice?>();
      bloc.add(DeleteCalendarEvent(eventId: 'e1', removed: removed));
      expect(await removed.future, isNull);
    });
    expect(held(), ['e1']);
    expectWhole();
  });

  group('on a Mac', () {
    Finder button() =>
        find.bySemanticsIdentifier(SemanticsIds.alertsCancel('e1'));
    Finder entry() =>
        find.bySemanticsIdentifier(SemanticsIds.rowActionCancelAlarm);

    Future<void> rightClick(WidgetTester tester) async {
      await tester.tap(find.text('Wake up'), buttons: kSecondaryMouseButton);
      await tester.pumpAndSettle();
    }

    for (final (name, ask) in <(String, Future<void> Function(WidgetTester))>[
      ('the row\'s button', (tester) => tester.tap(button())),
      (
        'the row\'s menu',
        (tester) async {
          await rightClick(tester);
          await tester.tap(entry());
        },
      ),
    ]) {
      testWidgets('$name asks, removes the event, and its Undo brings back '
          'all that went with it', (tester) async {
        useMacLayout(tester);
        await pumpPage(tester);
        await ask(tester);
        await tester.pumpAndSettle();
        expect(
          find.text(
            AppLocalizationsEn().alertsCancelAlarmConfirm(wakeUp.title),
          ),
          findsOneWidget,
        );
        expect(held(), ['e1']);

        await tester.tap(find.widgetWithText(FilledButton, 'Cancel alarm'));
        await waitFor(tester, () => held().isEmpty);
        await tester.pumpAndSettle();
        expect(find.text('Wake up'), findsNothing);
        expect(EventPresence.marksFor('e1'), isEmpty);
        expect(EventSkips.daysFor('e1'), isEmpty);

        await tester.tap(find.text('Undo'));
        await waitFor(tester, () => held().isNotEmpty);
        await tester.pumpAndSettle();
        expect(find.text('Wake up'), findsOneWidget);
        expectWhole();
      });
    }

    testWidgets('a partner\'s row has neither', (tester) async {
      useMacLayout(tester);
      await handToPartner(tester);
      await pumpPage(tester);
      expect(find.text('Wake up'), findsOneWidget);

      expect(button(), findsNothing);
      await rightClick(tester);
      expect(entry(), findsNothing);
    });
  });
}
