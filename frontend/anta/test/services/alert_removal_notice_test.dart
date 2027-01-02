import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/event_skips.dart';
import 'package:anta/constants/occurrence_descriptions.dart';
import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/alert_payload.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/alert_removal_notice.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/alert_gateway.dart';
import 'package:anta/services/event_alert_service.dart';
import 'package:anta/services/event_occurrence_service.dart';
import 'package:anta/services/event_presence_service.dart';
import 'package:anta/services/event_skip_service.dart';
import 'package:anta/services/session_chip.dart';

import '../database/support/cascade_rows.dart';
import '../database/support/db_test_support.dart';

/// The notice is what turns A3's silent deletion into an offer, and it waits
/// for a calendar that may not exist yet — so the two properties worth pinning
/// are that it survives until someone takes it, and that it does not survive
/// forever.
void main() {
  final event = CalendarEvent(
    id: 'e1',
    title: 'Wake up',
    categoryId: 'other',
    startDate: DateTime.utc(2026, 9, 20),
    rule: const OneTimeRecurrence(),
    time: const EventTime(startMinute: 7 * 60),
    removeAfterAlert: true,
  );

  const alerts = [EventAlert(id: 'a1', eventId: 'e1', mode: AlertMode.ring)];

  RemovedEventNotice noticeAt(DateTime at) => (
    database: DatabaseLifecycle.identity.value,
    event: event,
    alerts: alerts,
    marks: const {},
    descriptions: const {},
    skips: const {},
    at: at,
  );

  final notice = AlertRemovalNotice.instance;

  tearDown(notice.clearForTesting);

  test('a notice waits until it is taken, then is gone', () {
    var notified = 0;
    void listener() => notified++;
    notice.addListener(listener);
    addTearDown(() => notice.removeListener(listener));

    notice.publish(noticeAt(DateTime.now()));

    expect(notified, 1);
    expect(notice.hasPending, isTrue);
    final taken = notice.take();
    expect(taken?.event.id, 'e1');
    // The cascade tombstoned them, so Undo needs them back.
    expect(taken?.alerts, alerts);
    expect(notice.take(), isNull);
  });

  test('a stale notice is dropped rather than offered', () {
    var now = DateTime(2026, 9, 20, 7);
    notice.clock = () => now;

    notice.publish(noticeAt(now));
    now = now.add(AlertRemovalNotice.freshness + const Duration(seconds: 1));

    expect(notice.take(), isNull);
    expect(notice.hasPending, isFalse);
  });

  group('AlertAcknowledgement', () {
    late AppDatabase db;
    late CalendarEventService events;
    late EventPresenceService presence;
    late EventOccurrenceService occurrences;
    late EventSkipService skips;

    // No gateway is registered, so the reconcile `apply` ends with is inert —
    // what is under test is who gets to remove the event, not the platform.
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      CalendarEventService.reset();
      EventAlertService.reset();
      EventPresenceService.reset();
      EventOccurrenceService.reset();
      EventSkipService.reset();
      db = await openTestDatabase();
      events = await CalendarEventService.forTesting(db);
      final alertService = await EventAlertService.forTesting(db);
      presence = await EventPresenceService.forTesting(db);
      occurrences = await EventOccurrenceService.forTesting(db);
      skips = await EventSkipService.forTesting(db);
      await events.upsert(event);
      await alertService.replaceForEvent('e1', alerts);
    });

    tearDown(() async {
      CalendarEventService.reset();
      EventAlertService.reset();
      EventPresenceService.reset();
      EventOccurrenceService.reset();
      EventSkipService.reset();
      await db.close();
    });

    AlertPayload payloadOf({
      AlertMode mode = AlertMode.ring,
      String database = 'gym_notes',
    }) => AlertPayload(
      database: database,
      eventId: 'e1',
      alertId: 'a1',
      dayUtcMs: DateTime.utc(2026, 9, 20).millisecondsSinceEpoch,
      osId: 7,
      mode: mode,
      title: 'Wake up',
      timeLabel: '07:00',
      categoryId: 'other',
      removeAfterAlert: true,
    );

    test('a stopped alarm removes the event and offers it back', () async {
      expect(await AlertAcknowledgement.apply(payloadOf()), isTrue);

      expect(events.events, isEmpty);
      expect(EventAlerts.alertsFor('e1'), isEmpty);
      final offered = notice.take();
      expect(offered?.event.id, 'e1');
      expect(offered?.alerts, alerts);
    });

    test(
      'undo puts back all four row sets the cascade took, under one stamp',
      () async {
        // C112: the notice used to carry the alerts alone, so the Undo restored
        // an event whose attendance marks, day descriptions and cancelled days
        // were gone for good — on this device and, since the tombstones carry
        // their own HLC, on every paired one.
        final marked = DateTime.utc(2026, 9, 20);
        final cancelled = DateTime.utc(2026, 9, 22);
        await events.upsert(
          event.copyWith(rule: const DailyRecurrence(), tracksPresence: true),
        );
        await presence.setStatus('e1', marked, PresenceStatus.present);
        await occurrences.setDescription('e1', marked, 'ran 5k');
        await skips.markSkipped('e1', cancelled);

        expect(await AlertAcknowledgement.apply(payloadOf()), isTrue);
        expect(EventPresence.marksFor('e1'), isEmpty);
        expect(OccurrenceDescriptions.overridesFor('e1'), isEmpty);
        expect(EventSkips.daysFor('e1'), isEmpty);

        final deleted = await cascadeRows(db, 'e1');
        final offered = notice.take()!;
        await events.restoreCascade(
          offered.event,
          marks: offered.marks,
          descriptions: offered.descriptions,
          skips: offered.skips,
          alerts: offered.alerts,
        );

        expect(events.events.single.id, 'e1');
        expect(EventAlerts.alertsFor('e1'), alerts);
        expect(EventPresence.marksFor('e1'), {marked: PresenceStatus.present});
        expect(OccurrenceDescriptions.overridesFor('e1'), {marked: 'ran 5k'});
        expect(EventSkips.daysFor('e1'), {cancelled});

        // The rows and not the facades, which are patched from the notice: one
        // act, so one HLC across the five tables, and the restore merges as a
        // single ordered change rather than five another device can interleave.
        await expectRestored(db, 'e1', deleted: deleted);
      },
    );

    test('a removal that fails keeps the event and offers nothing', () async {
      await db.customStatement(
        'CREATE TRIGGER refused BEFORE UPDATE ON calendar_event_alerts '
        "BEGIN SELECT RAISE(ABORT, 'failed on purpose'); END",
      );

      expect(await AlertAcknowledgement.apply(payloadOf()), isFalse);

      expect(events.events.single.id, 'e1');
      expect((await db.eventAlertDao.getActiveForEvent('e1')), hasLength(1));
      expect(notice.hasPending, isFalse);
    });

    test('a reminder never does', () async {
      // Tapping a "10 min before" reminder is someone looking at the event.
      // Removing on it would also cancel the alarm the switch was set for.
      final removed = await AlertAcknowledgement.apply(
        payloadOf(mode: AlertMode.notify),
      );

      expect(removed, isFalse);
      expect(events.events.single.id, 'e1');
      expect(notice.hasPending, isFalse);
    });

    test("a partner's event is never removed, whatever the payload says "
        '(D21)', () async {
      // An entry armed before payloads cleared the flag on a partner's event
      // still carries it; the event they flagged is not this phone's.
      await db.customStatement(
        "UPDATE calendar_events SET owner_id = 'partner' WHERE id = 'e1'",
      );
      await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
      await events.reload();
      expect(events.events.single.fromPartner, isTrue);

      expect(await AlertAcknowledgement.apply(payloadOf()), isFalse);
      expect(events.events.single.id, 'e1');
      expect(EventAlerts.alertsFor('e1'), alerts);
      expect(notice.hasPending, isFalse);
    });

    test('the event\'s own flag wins over a payload written earlier', () async {
      // "Keep the event" clears the flag on the event; a Stop that arrives
      // from the notification afterwards still carries the old payload.
      await events.upsert(event.copyWith(removeAfterAlert: false));

      expect(await AlertAcknowledgement.apply(payloadOf()), isFalse);
      expect(events.events.single.id, 'e1');
    });

    test('another database\'s alarm removes nothing here', () async {
      final removed = await AlertAcknowledgement.apply(
        payloadOf(database: 'work'),
      );

      expect(removed, isFalse);
      expect(events.events.single.id, 'e1');
    });

    test('the capture takes the rows, not the facades', () async {
      // C149: the capture read `EventPresence.marksFor` and its two siblings,
      // and on the path A3 actually runs on nobody has published them — an
      // alarm page over a calendar that was never built, or a process the
      // alarm launched. Here the three services are deliberately **not**
      // constructed, which is that cold state: a facade read answers `{}` and
      // the Undo restores an event stripped of everything but its event row.
      final marked = DateTime.utc(2026, 9, 20);
      final cleared = DateTime.utc(2026, 9, 21);
      final cancelled = DateTime.utc(2026, 9, 22);
      EventAlertService.reset();
      EventPresenceService.reset();
      EventOccurrenceService.reset();
      EventSkipService.reset();
      await events.upsert(
        event.copyWith(rule: const DailyRecurrence(), tracksPresence: true),
      );
      await db.eventAbsenceDao.setStatus('e1', marked, PresenceStatus.present);
      // Cleared long before the delete: its tombstone is older than the
      // cascade, so the capture must leave it dead.
      await db.eventAbsenceDao.setStatus('e1', cleared, PresenceStatus.missed);
      await db.eventAbsenceDao.clearMark('e1', cleared);
      await db.eventOccurrenceDao.upsert(
        EventOccurrenceDescriptionsCompanion(
          eventId: const Value('e1'),
          day: Value(marked),
          description: const Value('ran 5k'),
          createdAt: Value(DateTime.now()),
          updatedAt: Value(DateTime.now()),
        ),
      );
      await db.eventSkipDao.markSkipped('e1', cancelled);
      expect(EventPresence.marksFor('e1'), isEmpty);
      expect(OccurrenceDescriptions.overridesFor('e1'), isEmpty);
      expect(EventSkips.daysFor('e1'), isEmpty);
      expect(EventAlerts.alertsFor('e1'), isEmpty);

      expect(await AlertAcknowledgement.apply(payloadOf()), isTrue);

      final offered = notice.take()!;
      expect(offered.marks, {marked: PresenceStatus.present});
      expect(offered.descriptions, {marked: 'ran 5k'});
      expect(offered.skips, {cancelled});
      expect(offered.alerts, alerts);
    });

    test(
      'an acknowledged alarm asks for its chip before A3 runs; a reminder never',
      () async {
        final gateway = _ChipGateway();
        SessionChip.instance.configureForTesting(
          gateway: () => gateway,
          activeDatabase: () async => 'gym_notes',
          findEvent: (id) async {
            for (final candidate in events.events) {
              if (candidate.id == id) return candidate;
            }
            return null;
          },
          clock: () => DateTime(2026, 9, 20, 7),
        );
        addTearDown(SessionChip.instance.resetForTesting);

        expect(await AlertAcknowledgement.apply(payloadOf()), isTrue);
        // Composed while the event was still there: its os id, its title.
        expect(gateway.chips.single.eventId, 'e1');
        expect(events.events, isEmpty);

        await AlertAcknowledgement.apply(payloadOf(mode: AlertMode.notify));
        expect(gateway.chips, hasLength(1));
      },
    );
  });
}

class _ChipGateway extends NoOpAlertGateway {
  final List<AlertPayload> chips = [];

  @override
  Future<bool> showSessionChip(
    AlertPayload payload, {
    required DateTime startedAt,
    DateTime? endsAt,
    int? progress,
    bool refresh = false,
    bool linkedNote = false,
  }) async {
    chips.add(payload);
    return true;
  }
}
