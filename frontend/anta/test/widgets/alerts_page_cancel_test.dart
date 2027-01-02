import 'dart:async';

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
import 'package:anta/database/database_lifecycle.dart';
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

import '../database/support/cascade_rows.dart';
import '../database/support/db_test_support.dart';
import '../support/mac_layout_variant.dart';

/// *Cancel alarm* over a real calendar: the delete takes an event's rows of
/// four other tables with it, here and by sync on every device, and its Undo
/// has to bring all of them back.
void main() {
  late StatementCounter counter;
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

  final removedText = AppLocalizationsEn().eventAlertEventRemoved;
  final failedText = AppLocalizationsEn().categoryChangeFailed;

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
    counter = StatementCounter();
    db = await openTestDatabase(interceptor: counter);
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

  List<AlertHubEntry> rows() => [
    for (final event in events.events)
      AlertHubEntry(
        event: event,
        alert: alert,
        day: first,
        fireAt: DateTime(first.year, first.month, first.day, 7),
      ),
  ];

  /// The bloc holding what is stored, and the page over the event's alert, or
  /// over what [listed] answers; [pushed] over another that it can be left for.
  Future<void> pumpPage(
    WidgetTester tester, {
    List<AlertHubEntry> Function()? listed,
    bool pushed = false,
  }) async {
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(
      CalendarPageLoaded(
        allEvents: events.events,
        focusedDay: first,
        selectedDay: first,
      ),
    );
    final page = AlertsPage.forTesting(
      loadEntries: () async => (listed ?? rows)(),
      loadPartnerLook: () async => const PartnerLook(),
    );
    await tester.pumpWidget(
      BlocProvider<CalendarBloc>.value(
        value: bloc,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          home: pushed ? const Scaffold() : page,
        ),
      ),
    );
    if (pushed) {
      unawaited(
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(MaterialPageRoute<void>(builder: (_) => page)),
      );
    }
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

  Future<Map<String, List<CascadeRow>>> stored(WidgetTester tester) async =>
      (await tester.runAsync(() => cascadeRows(db, 'e1')))!;

  /// The phone's way to *Cancel alarm*, up to the press that confirms it.
  Future<void> cancel(WidgetTester tester) async {
    await tester.longPress(find.text('Wake up'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Cancel alarm'));
  }

  /// [cancel] and the delete it asks for; answers the tombstones it left.
  Future<Map<String, List<CascadeRow>>> cancelled(WidgetTester tester) async {
    await cancel(tester);
    await waitFor(tester, () => held().isEmpty);
    await tester.pumpAndSettle();
    return stored(tester);
  }

  /// Presses Undo and expects every row of [deleted] back: the rows and not
  /// the facades alone, which are patched from the notice.
  Future<void> undo(
    WidgetTester tester,
    Map<String, List<CascadeRow>> deleted,
  ) async {
    await tester.tap(find.text('Undo'));
    await waitFor(tester, () => held().isNotEmpty);
    await tester.pumpAndSettle();
    expect(held(), ['e1']);
    await tester.runAsync(() => expectRestored(db, 'e1', deleted: deleted));
  }

  /// Runs [does] before the next statement that begins with [start].
  void onNext(String start, Future<void> Function() does) {
    counter.onStatement = (statement, _) {
      if (!statement.startsWith(start)) return null;
      counter.onStatement = null;
      return does();
    };
  }

  testWidgets('its Undo brings back the event with its mark, its skipped day '
      'and its day\'s words, under one stamp', (tester) async {
    await pumpPage(tester);
    final deleted = await cancelled(tester);
    expect(EventPresence.marksFor('e1'), isEmpty);
    expect(OccurrenceDescriptions.overridesFor('e1'), isEmpty);
    expect(EventSkips.daysFor('e1'), isEmpty);

    await undo(tester, deleted);
    expectWhole();
  });

  testWidgets('"Event removed" waits until it is', (tester) async {
    await pumpPage(tester);
    final gate = Completer<void>();
    onNext('UPDATE "calendar_events"', () => gate.future);
    await cancel(tester);
    await waitFor(tester, () => counter.onStatement == null);
    await tester.pumpAndSettle();
    expect(find.text(removedText), findsNothing);

    gate.complete();
    await waitFor(tester, () => held().isEmpty);
    await tester.pumpAndSettle();
    expect(find.text(removedText), findsOneWidget);
  });

  for (final (name, statement) in [
    ('read', 'SELECT * FROM "calendar_event_skips"'),
    ('deleted', 'DELETE FROM "alert_registrations"'),
  ]) {
    testWidgets('an event that cannot be $name stays with all it has, and the '
        'page says so', (tester) async {
      await pumpPage(tester);
      final before = await stored(tester);
      onNext(statement, () => Future.error(StateError('failed on purpose')));
      await cancel(tester);
      await waitFor(tester, () => find.text(failedText).evaluate().isNotEmpty);
      await tester.pumpAndSettle();

      expect(find.text(removedText), findsNothing);
      expect(find.text('Wake up'), findsOneWidget);
      expect(held(), ['e1']);
      expectWhole();
      expect(await stored(tester), before);
    });
  }

  testWidgets('a second Cancel on a row not read again leaves the first its '
      'Undo', (tester) async {
    final before = rows();
    await pumpPage(tester, listed: () => before);
    final deleted = await cancelled(tester);

    await cancel(tester);
    await tester.pumpAndSettle();
    expect(find.text(removedText), findsOneWidget);

    await undo(tester, deleted);
  });

  testWidgets('its Undo works after the page was left', (tester) async {
    await pumpPage(tester, pushed: true);
    final deleted = await cancelled(tester);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.byType(AlertsPage), findsNothing);

    await undo(tester, deleted);
  });

  testWidgets('its Undo over another database writes nothing and says so, '
      'though the page was left', (tester) async {
    await pumpPage(tester, pushed: true);
    final deleted = await cancelled(tester);
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();

    DatabaseLifecycle.notifyDatabaseReplaced();
    await tester.tap(find.text('Undo'));
    // The bloc answers outside the test's clock, and the first bar goes by it.
    await tester.runAsync(pumpEventQueue);
    await tester.pumpAndSettle();
    expect(find.text(removedText), findsNothing);
    expect(find.text(failedText), findsOneWidget);

    expect(held(), isEmpty);
    expect(await stored(tester), deleted);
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

        await undo(tester, await stored(tester));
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
