import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/share_notice.dart';
import 'package:anta/models/sync_binding.dart';
import 'package:anta/services/alert_gateway.dart';
import 'package:anta/services/alert_scheduler.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/services/event_alert_service.dart';
import 'package:anta/services/event_digest_service.dart';
import 'package:anta/services/event_occurrence_service.dart';
import 'package:anta/services/event_presence_service.dart';
import 'package:anta/services/event_skip_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/sync/app_sync_apply_hooks.dart';
import 'package:anta/services/sync/sync_apply_hooks.dart';
import 'package:anta/services/sync/sync_binding_service.dart';
import 'package:anta/services/sync/sync_table_binding.dart';

import '../../database/support/db_test_support.dart';
import '../../support/fake_alert_delivery.dart';

/// Arms everything and remembers what it was asked to cancel.
class _RecordingGateway extends NoOpAlertGateway {
  final List<int> cancelled = [];

  @override
  bool get canDeliver => true;

  @override
  Future<void> cancel(int osId) async => cancelled.add(osId);
}

/// D31 (`docs/cloud-share-surfaces-roadmap.md` §16.2): what leaves this
/// phone takes its armed alerts off the platform at once — "Stop syncing"
/// too, where no sync run follows to do it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AppDatabase db;
  late _RecordingGateway gateway;
  late CalendarEventService events;
  late SettingsService settings;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_shared_leave');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  void resetSingletons() {
    AlertScheduler.reset();
    CalendarEventService.reset();
    EventAlertService.reset();
    EventSkipService.reset();
    EventOccurrenceService.reset();
    EventPresenceService.reset();
    CategoryService.reset();
    EventDigestService.reset();
    PublicHolidayService.reset();
    SettingsService.reset();
    SyncBindingService.reset();
    SyncBindingService.onSharedRowsRemoved = null;
  }

  setUp(() async {
    resetSingletons();
    db = await openTestDatabase();
    gateway = _RecordingGateway();
    settings = SettingsService.forTesting(db);
    events = await CalendarEventService.forTesting(db);
    await EventAlertService.forTesting(db);
    await EventSkipService.forTesting(db);
    await EventOccurrenceService.forTesting(db);
    await EventPresenceService.forTesting(db);
    await CategoryService.forTesting(db);
    await EventDigestService.forTesting(db);
    AlertScheduler.forTesting(
      db: db,
      gateway: gateway,
      databaseName: 'gym_notes',
      clock: () => DateTime(2026, 9, 15, 12),
    );
  });

  tearDown(() async {
    resetSingletons();
    await db.close();
  });

  CalendarEvent eventOf(String id) => CalendarEvent(
    id: id,
    title: 'Leg day',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 9, 20),
    rule: const OneTimeRecurrence(),
    time: const EventTime(startMinute: 18 * 60),
  );

  /// A bound database holding the partner's event `theirs` and my own
  /// `mine`, an alert of mine on each.
  Future<void> seed() async {
    await settings.setSyncBinding(
      const SyncBinding(
        spaceId: 'space-1',
        ownerUid: 'me',
        accountUid: 'me',
      ),
    );
    final alerts = await EventAlertService.getInstance();
    for (final id in ['theirs', 'mine']) {
      await events.upsert(eventOf(id));
      await alerts.replaceForEvent(id, [
        EventAlert(
          id: 'a-$id',
          eventId: id,
          mode: AlertMode.ring,
          offsetMinutes: 0,
        ),
      ]);
    }
    await db.customStatement(
      "UPDATE calendar_events SET owner_id = 'partner' WHERE id = 'theirs'",
    );
    await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
    await events.reload();
  }

  /// [seed], its alerts armed.
  Future<List<int>> seedArmed() async {
    await seed();
    await (await AlertScheduler.getInstance()).reconcileAll(
      AlertReconcileReason.launch,
    );
    final armed = [
      for (final row in await db.alertRegistrationDao.pending())
        if (row.eventId == 'theirs') row.osId,
    ];
    expect(armed, isNotEmpty);
    return armed;
  }

  test('"Stop syncing" cancels what was armed on the partner\'s event and '
      'drops it from the calendar\'s cache, with no run after it', () async {
    final armed = await seedArmed();
    // What DI sets: the one call the unbind makes above itself.
    SyncBindingService.onSharedRowsRemoved =
        AppSyncApplyHooks.afterSharedRowsRemoved;

    await SyncBindingService.forTesting(db, settings).unbind();

    expect(gateway.cancelled, unorderedEquals(armed));
    expect(events.events.map((event) => event.id), ['mine']);
    expect(
      {for (final row in await db.alertRegistrationDao.pending()) row.eventId},
      {'mine'},
    );
  });

  test('an unbind of a database that holds nothing of the partner\'s runs '
      'no pass of its own', () async {
    await settings.setSyncBinding(
      const SyncBinding(
        spaceId: 'space-1',
        ownerUid: 'me',
        accountUid: 'me',
      ),
    );
    var told = 0;
    SyncBindingService.onSharedRowsRemoved = () async => told++;

    await SyncBindingService.forTesting(db, settings).unbind();

    expect(told, 0);
  });

  // The Mac arms nothing, and what it takes away rings on the phone.
  group('a device that cannot ring', () {
    Future<void> pass() async => (await AlertScheduler.getInstance())
        .reconcileAll(AlertReconcileReason.launch);

    setUp(() {
      bindAlertDelivery(canDeliver: false);
      AlertScheduler.forTesting(
        db: db,
        gateway: GetIt.I<AlertGateway>(),
        databaseName: 'gym_notes',
        clock: () => DateTime(2026, 9, 15, 12),
      );
    });

    test('a pair the partner ended says which events left with an alert of '
        'mine ahead, their rows gone already', () async {
      await seed();
      await pass();
      expect(await db.alertRegistrationDao.pending(), isEmpty);
      final notices = <ShareNotice>[];
      final hooks = AppSyncApplyHooks(
        armedEvents: (ids) => AppSyncApplyHooks.armedEventsIn(db, ids),
        pairEnding: (_) async => (byPartner: true, name: 'Ana'),
        reconcileAlerts: () async {},
        notify: notices.add,
      );
      await db.sharedRowDao.removeAll();

      await hooks.afterRun(
        const {SyncInvalidation.calendar, SyncInvalidation.alerts},
        shared: const SharedReadChanges(
          left: [
            (id: 'theirs', title: 'Leg day'),
            (id: 'quiet', title: 'Dinner'),
          ],
          endedPair: 'pair-1',
        ),
      );

      expect(notices, const [
        ShareLeftWithAlert([
          (id: 'theirs', title: 'Leg day'),
        ], partnerName: 'Ana'),
      ]);
      expect(events.events.map((event) => event.id), ['mine']);
    });

    // Read before the rows go, or nothing is left to plan the notice from.
    for (final shared in [true, false]) {
      test('its pass ${shared ? 'reads' : 'leaves'} the calendar '
          '${shared ? 'in while a partner shares with it' : 'unread while '
                    'nobody does'}', () async {
        await seed();
        if (!shared) await db.syncDao.deleteValue(SyncDao.keySharedOwner);
        CalendarEventService.reset();

        await pass();

        expect(CalendarEventService.isLive, shared);
        if (shared) await (await AppDatabase.getInstance()).close();
      });
    }
  });
}
