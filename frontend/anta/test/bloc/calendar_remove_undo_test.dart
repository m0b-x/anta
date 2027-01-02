import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/alert_removal_notice.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/event_alert_service.dart';
import 'package:anta/services/event_occurrence_service.dart';
import 'package:anta/services/event_presence_service.dart';
import 'package:anta/services/event_skip_service.dart';

import '../database/support/cascade_rows.dart';
import '../database/support/db_test_support.dart';

/// A delete that offers Undo and the Undo itself, through the bloc over a real
/// database: what each answers, and what the five tables hold afterwards.
void main() {
  late StatementCounter counter;
  late AppDatabase db;
  late CalendarEventService events;
  late EventSkipService skips;
  late CalendarBloc bloc;

  final first = DateTime.utc(2026, 9, 20);
  final skipped = first.add(const Duration(days: 2));
  final unskipped = first.add(const Duration(days: 3));

  // Switched off, as its Undo has to leave it.
  const alert = EventAlert(
    id: 'a1',
    eventId: 'e1',
    mode: AlertMode.ring,
    enabled: false,
  );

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
    skips = await EventSkipService.forTesting(db);
    await events.upsert(
      CalendarEvent(
        id: 'e1',
        title: 'Wake up',
        categoryId: 'other',
        startDate: first,
        rule: const DailyRecurrence(),
        time: const EventTime(startMinute: 7 * 60),
        removeAfterAlert: true,
        tracksPresence: true,
        perOccurrenceDescriptions: true,
      ),
    );
    await (await EventAlertService.forTesting(
      db,
    )).replaceForEvent('e1', const [alert]);
    await (await EventPresenceService.forTesting(
      db,
    )).setStatus('e1', first, PresenceStatus.present);
    await (await EventOccurrenceService.forTesting(
      db,
    )).setDescription('e1', first, 'ran 5k');
    await skips.markSkipped('e1', skipped);
    bloc = CalendarBloc(
      service: events,
      alertReconciler: (_, _) async {},
      allAlertsReconciler: (_) async {},
    );
    // ignore: invalid_use_of_visible_for_testing_member
    bloc.emit(
      CalendarPageLoaded(
        allEvents: events.events,
        focusedDay: first,
        selectedDay: first,
      ),
    );
  });

  tearDown(() async {
    await bloc.close();
    resetServices();
    await db.close();
  });

  List<String> held() => [
    for (final event in (bloc.state as CalendarPageLoaded).allEvents) event.id,
  ];

  Future<RemovedEventNotice?> remove() {
    final removed = Completer<RemovedEventNotice?>();
    bloc.add(DeleteCalendarEvent(eventId: 'e1', removed: removed));
    return removed.future;
  }

  Future<bool> restore(RemovedEventNotice notice) async {
    final restored = Completer<bool>();
    bloc.add(RestoreRemovedEvent(notice: notice, restored: restored));
    final isBack = await restored.future;
    await pumpEventQueue();
    return isBack;
  }

  /// The next statement that begins with [start] fails.
  void failNext(String start) {
    counter.onStatement = (statement, _) {
      if (!statement.startsWith(start)) return null;
      counter.onStatement = null;
      return Future.error(StateError('failed on purpose'));
    };
  }

  test('puts back all five tables under one stamp, the alert switched off as '
      'it was', () async {
    final notice = (await remove())!;
    await pumpEventQueue();
    expect(held(), isEmpty);
    final deleted = await cascadeRows(db, 'e1');

    expect(await restore(notice), isTrue);

    expect(held(), ['e1']);
    await expectRestored(db, 'e1', deleted: deleted);
    expect(
      (await db.eventAlertDao.getActiveForEvent('e1')).single.enabled,
      isFalse,
    );
  });

  test('leaves a day alone that was un-skipped before the delete', () async {
    await skips.markSkipped('e1', unskipped);
    await skips.unskip('e1', unskipped);

    await restore((await remove())!);

    await skips.reload();
    expect(
      [
        for (final row in await db.eventSkipDao.getActiveForEvent('e1'))
          row.day.toUtc(),
      ],
      [skipped],
    );
  });

  test('is refused while another database is open, and writes nothing '
      'there', () async {
    final notice = (await remove())!;
    await pumpEventQueue();
    final deleted = await cascadeRows(db, 'e1');
    DatabaseLifecycle.notifyDatabaseReplaced();
    counter.reset();

    expect(await restore(notice), isFalse);

    expect(counter.statements, isEmpty);
    expect(await cascadeRows(db, 'e1'), deleted);
    expect(held(), isEmpty);
  });

  test('answers that it failed, and leaves the event deleted whole', () async {
    final notice = (await remove())!;
    await pumpEventQueue();
    final deleted = await cascadeRows(db, 'e1');

    // Once the event, its marks and its texts are written.
    failNext('SELECT * FROM "calendar_event_skips"');
    expect(await restore(notice), isFalse);

    expect(await cascadeRows(db, 'e1'), deleted);
    expect(held(), isEmpty);
  });

  for (final (name, statement) in [
    ('a read before the delete', 'SELECT * FROM "calendar_event_skips"'),
    ('the delete\'s last statement', 'DELETE FROM "alert_registrations"'),
  ]) {
    test('$name that fails answers an error and keeps the event with all it '
        'had', () async {
      final before = await cascadeRows(db, 'e1');

      failNext(statement);
      await expectLater(remove(), throwsStateError);
      await pumpEventQueue();

      expect(await cascadeRows(db, 'e1'), before);
      expect(held(), ['e1']);
      expect(events.events.single.id, 'e1');
    });
  }

  test('an event deleted elsewhere since is none to remove: null, and nothing '
      'is written', () async {
    await db.calendarEventDao.tombstoneEventCascade('e1');
    final deleted = await cascadeRows(db, 'e1');

    expect(await remove(), isNull);
    await pumpEventQueue();

    expect(await cascadeRows(db, 'e1'), deleted);
    // The list had it still, and no longer does.
    expect(held(), isEmpty);
  });

  test('a mark written as the delete goes on is not lost to it', () async {
    final late = first.add(const Duration(days: 1));
    Future<void>? write;
    counter.onStatement = (statement, _) {
      if (!statement.startsWith('UPDATE "calendar_events"')) return null;
      counter.onStatement = null;
      // Out of the delete's zone, as a sync pull's own transaction is.
      write = Zone.root.run(
        () => db.eventAbsenceDao.setStatus('e1', late, PresenceStatus.missed),
      );
      return Future<void>.delayed(const Duration(milliseconds: 20));
    };

    final notice = (await remove())!;
    await write;
    await restore(notice);

    expect(
      {
        for (final row in await db.eventAbsenceDao.getActiveForEvent('e1'))
          row.day.toUtc(): row.status,
      },
      {first: 'present', late: 'missed'},
    );
  });

  test('a delete nobody offers to undo reads the event\'s row alone', () async {
    counter.reset();
    bloc.add(const DeleteCalendarEvent(eventId: 'e1'));
    await bloc.stream.first;

    expect(held(), isEmpty);
    expect(counter.selects, hasLength(1));
  });
}
