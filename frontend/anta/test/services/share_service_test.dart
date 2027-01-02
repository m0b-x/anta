import 'dart:async';

import 'package:drift/drift.dart' show Value, Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/daos/shared_row_dao.dart';
import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/app_user.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/share_notice.dart';
import 'package:anta/models/share_overview.dart';
import 'package:anta/models/share_settings.dart';
import 'package:anta/models/sync_binding.dart';
import 'package:anta/services/alert_gateway.dart';
import 'package:anta/services/alert_scheduler.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/services/event_alert_service.dart';
import 'package:anta/services/event_skip_service.dart';
import 'package:anta/services/pairing_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/sync/sync_status.dart';
import 'package:anta/widgets/share_notice_listener.dart';

import '../database/support/db_test_support.dart';
import '../support/fake_alert_delivery.dart';
import '../support/fake_share_service.dart';
import 'pairing_support.dart';

/// "This database syncs", decided by the test; every ask counted.
class _FakeSyncSource implements ShareSyncSource {
  bool bound = true;
  bool isOffline = false;
  int asks = 0;
  final StreamController<void> _changes = StreamController<void>.broadcast();

  void flip(bool next) {
    bound = next;
    _changes.add(null);
  }

  /// When set, every ask parks on a new completer here until the test
  /// answers it.
  List<Completer<bool>>? gate;

  bool failing = false;

  /// Whether anything still listens to [changes].
  bool get heard => _changes.hasListener;

  @override
  Future<bool> syncing() async {
    asks++;
    if (failing) throw StateError('the binding was not read');
    final parked = gate;
    if (parked == null) return bound;
    final answer = Completer<bool>();
    parked.add(answer);
    return answer.future;
  }

  @override
  Future<bool> boundToAnotherAccount() async => false;

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<bool> offline() async => isOffline;

  @override
  Stream<void> get runsEnded => const Stream<void>.empty();
}

/// The facade a share surface reads (`docs/cloud-share-surfaces-roadmap.md`
/// §6.1): availability and its replaying stream, the only writer of a
/// share's mark, what the Sharing page lists, the partner test, the
/// receiver's settings.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late StatementCounter counter;
  late AppDatabase db;
  late SettingsService settings;
  late PairingService pairing;
  late CalendarEventService events;
  late CategoryService categories;
  late _FakeSyncSource sync;
  late List<(String, String?)> eventMarks;
  late List<(String, String?)> categoryMarks;
  late List<(String, String?)> folderMarks;
  late int runs;
  late int sharedReads;
  late int reconciles;
  late int foldersChanged;

  /// The category write, counted from one, that throws instead of writing.
  int? failingCategoryWrite;

  /// The folder write, counted from one, that throws once it has written.
  int? failingFolderWrite;

  /// When set, the shared read the service asks for lasts until it
  /// completes.
  Completer<void>? sharedReadGate;

  /// Run inside the alert pass the service asks for; cleared by the test
  /// that sets it.
  Future<void> Function()? duringReconcile;
  final day = DateTime.utc(2026, 6, 1);

  Future<void> pairWith({String? name = 'Maria', String pairId = 'pair-1'}) =>
      settings.setPairingSettings(
        PairingSettings(
          pairId: pairId,
          accountUid: 'me',
          partnerUid: 'maria-uid',
          partnerName: name,
        ),
      );

  /// The service over the real catalogue and events of [db]; every mark
  /// writer recorded on its way to the app's — the DAO's — a folder's
  /// answering true.
  Future<ShareService> open({
    FakePairingGateway? gateway,
    AppUser? user = const AppUser(uid: 'me'),
    ShareSyncSource? source,
  }) async {
    categories = await CategoryService.forTesting(db);
    events = await CalendarEventService.forTesting(db);
    pairing = await PairingService.forTesting(
      auth: FakeAuthService(user: user),
      gateway: gateway ?? FakePairingGateway(),
      settings: settings,
    );
    return ShareService.forTesting(
      db: db,
      settings: settings,
      pairing: pairing,
      sync: source ?? sync,
      markEvent: (id, pairId) {
        eventMarks.add((id, pairId));
        return db.calendarEventDao.setSharedPair(id, pairId);
      },
      markCategory: (id, pairId) {
        categoryMarks.add((id, pairId));
        if (categoryMarks.length == failingCategoryWrite) {
          throw StateError('the disk is full');
        }
        return db.calendarCategoryDao.setSharedPair(id, pairId);
      },
      markFolder: (id, pairId) async {
        folderMarks.add((id, pairId));
        final wrote = await db.folderDao.setSharedPair(id, pairId);
        // After its own write, so only the act's transaction can take it
        // back.
        if (folderMarks.length == failingFolderWrite) {
          throw StateError('the disk is full');
        }
        return wrote;
      },
      foldersChanged: () => foldersChanged++,
      requestRun: () async => runs++,
      requestSharedRead: () async {
        sharedReads++;
        await sharedReadGate?.future;
      },
      reconcileAlerts: () async {
        reconciles++;
        await duringReconcile?.call();
      },
    );
  }

  Future<void> event(String id, {String category = 'general'}) => events.upsert(
    CalendarEvent(id: id, title: id, categoryId: category, startDate: day),
  );

  Future<String> custom(String name) async => (await categories.create(
    name: name,
    colorValue: 0xFF336699,
    iconKey: 'event',
  )).id;

  CalendarEvent cached(String id) =>
      events.events.firstWhere((event) => event.id == id);

  /// Every mark the three tables hold, as `table/id`.
  Future<Set<String>> marks() async => {
    for (final table in ['calendar_categories', 'calendar_events', 'folders'])
      for (final row
          in await db
              .customSelect(
                'SELECT id FROM $table WHERE shared_pair IS NOT NULL',
              )
              .get())
        '$table/${row.read<String>('id')}',
  };

  Future<Set<String>> queued() async => {
    for (final entry in await db.syncOutboxDao.pending())
      '${entry.syncedTable}/${entry.rowKey}',
  };

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    counter = StatementCounter();
    db = await openTestDatabase(interceptor: counter);
    settings = SettingsService.forTesting(db);
    sync = _FakeSyncSource();
    eventMarks = [];
    categoryMarks = [];
    folderMarks = [];
    runs = 0;
    sharedReads = 0;
    reconciles = 0;
    foldersChanged = 0;
    failingCategoryWrite = null;
    failingFolderWrite = null;
    sharedReadGate = null;
  });

  tearDown(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    CalendarEventService.reset();
    CategoryService.reset();
    await db.close();
  });

  const audience = ShareAudience(
    id: 'pair-1',
    displayName: 'Maria',
    members: [AppUser(uid: 'maria-uid', displayName: 'Maria')],
  );

  group('availability', () {
    test('an account that never paired is not paired, and the sync '
        'settings are never asked', () async {
      final share = await open();

      expect(share.availability, const ShareNotPaired());
      expect(share.availability.audience, isNull);
      expect(sync.asks, 0);
    });

    test(
      'paired and syncing is ready, with the partner as the audience',
      () async {
        await pairWith();
        final share = await open();

        expect(share.availability, const ShareReady(audience));
      },
    );

    test('paired on a database that does not sync is not syncing, with the '
        'same audience', () async {
      await pairWith();
      sync.bound = false;
      final share = await open();

      expect(share.availability, const ShareNotSyncing(audience));
    });

    test(
      'a partner who published no name leaves the name to the surface',
      () async {
        await pairWith(name: null);
        final share = await open();

        expect(share.availability.audience!.displayName, isNull);
        expect(share.availability.audience!.members.single.uid, 'maria-uid');
      },
    );

    test("a pair another account stored on this database is not this "
        "account's, and the sync settings are never asked", () async {
      await pairWith();
      final share = await open(user: const AppUser(uid: 'someone-else'));

      expect(share.availability, const ShareNotPaired());
      expect(sync.asks, 0);
    });

    test('a stored pair with nobody signed in is not paired', () async {
      await pairWith();
      final share = await open(user: null);

      expect(share.availability, const ShareNotPaired());
    });

    test('a change heard while the first evaluation runs is not overwritten '
        'by it', () async {
      await pairWith();
      final gates = <Completer<bool>>[];
      sync.gate = gates;
      final opening = open();
      await pumpEventQueue();
      expect(gates, hasLength(1), reason: 'the first evaluation is parked');

      sync.flip(false);
      await pumpEventQueue();
      expect(gates, hasLength(2));
      gates[1].complete(false);
      await pumpEventQueue();
      gates[0].complete(true);
      final share = await opening;

      expect(share.availability, const ShareNotSyncing(audience));
    });

    test('a first evaluation that throws leaves nothing listening', () async {
      await pairWith();
      sync.failing = true;

      await expectLater(open(), throwsStateError);

      expect(sync.heard, isFalse);
      sync.failing = false;
      final share = await open();
      expect(share.availability, const ShareReady(audience));
      expect(sync.heard, isTrue);
    });

    test('changes replays the current value to every new listener', () async {
      await pairWith();
      final share = await open();

      final first = await share.changes.first;
      final second = await share.changes.first;

      expect(first, const ShareReady(audience));
      expect(second, const ShareReady(audience));
    });

    test('a bind or an unbind reaches every listener once', () async {
      await pairWith();
      final share = await open();
      final seen = <ShareAvailability>[];
      final subscription = share.changes.listen(seen.add);
      await pumpEventQueue();

      sync.flip(false);
      await pumpEventQueue();
      sync.flip(false);
      await pumpEventQueue();

      expect(seen, const [ShareReady(audience), ShareNotSyncing(audience)]);
      expect(share.availability, const ShareNotSyncing(audience));
      await subscription.cancel();
    });

    test('a pairing that ends is heard as not paired', () async {
      await pairWith();
      final share = await open();
      final seen = <ShareAvailability>[];
      final subscription = share.changes.listen(seen.add);
      await pumpEventQueue();

      await pairing.forget();
      await pumpEventQueue();

      expect(seen.last, const ShareNotPaired());
      await subscription.cancel();
    });

    test('a pairing made and ended on this device is heard at once, both '
        'ways', () async {
      final gateway = FakePairingGateway();
      await gateway.createInvite(
        code: 'ABCD2345',
        creatorUid: 'maria-uid',
        lifetime: PairingService.inviteLifetime,
      );
      final share = await open(gateway: gateway);
      final seen = <ShareAvailability>[];
      final subscription = share.changes.listen(seen.add);
      await pumpEventQueue();

      await pairing.redeem('ABCD-2345');
      await pumpEventQueue();
      expect(share.availability, isA<ShareReady>());
      expect(share.availability.audience!.members.single.uid, 'maria-uid');

      await pairing.unpair();
      await pumpEventQueue();
      expect(share.availability, const ShareNotPaired());
      expect(seen.map((a) => a.runtimeType), [
        ShareNotPaired,
        ShareReady,
        ShareNotPaired,
      ]);
      await subscription.cancel();
    });

    test('a database switch drops the service and closes its stream', () async {
      await pairWith();
      final share = await open();
      final done = Completer<void>();
      share.changes.listen(null, onDone: done.complete);

      DatabaseLifecycle.notifyDatabaseSwitching();

      await done.future.timeout(const Duration(seconds: 5));
    });
  });

  group('the share writes', () {
    test('sharing an event writes its mark under the pair, says what it '
        'changed, and asks for the run that sends it', () async {
      await pairWith();
      final share = await open();
      await event('e1');

      final shared = await share.setEventShared('e1', true);
      expect(shared.sharedEvents.single.id, 'e1');
      expect(cached('e1').markedShared, isTrue);
      final unshared = await share.setEventShared('e1', false);
      expect(unshared.unsharedEvents.single.id, 'e1');
      expect(cached('e1').markedShared, isFalse);

      expect(eventMarks, [('e1', 'pair-1'), ('e1', null)]);
      await pumpEventQueue();
      expect(runs, 2);
    });

    test('a folder takes the same path', () async {
      await pairWith();
      final share = await open();
      final f1 = (await db.folderDao.createFolder(name: 'Trips')).id;

      final change = await share.setFolderShared(f1, true);

      expect(change.sharedFolders, [ShareFolderRef(id: f1, name: 'Trips')]);
      expect(folderMarks, [(f1, 'pair-1')]);
      await pumpEventQueue();
      expect(runs, 1);
    });

    test('a write that changed nothing says so and asks for no run', () async {
      await pairWith();
      final share = await open();
      await event('e1');
      await share.setEventShared('e1', true);
      await pumpEventQueue();
      runs = 0;

      expect(await share.setEventShared('e1', true), ShareChange.none);
      expect(await share.setEventShared('missing', false), ShareChange.none);

      await pumpEventQueue();
      expect(runs, 0);
    });

    test('refused, with no write, unless ready', () async {
      final share = await open();
      await expectLater(
        share.setEventShared('e1', true),
        throwsA(
          isA<ShareRefused>().having(
            (refused) => refused.availability,
            'availability',
            const ShareNotPaired(),
          ),
        ),
      );

      await pairWith();
      sync.bound = false;
      await expectLater(
        share.setFolderShared('f1', true),
        throwsA(isA<ShareRefused>()),
      );
      await expectLater(
        share.setCategoriesShared({'gym'}),
        throwsA(isA<ShareRefused>()),
      );

      expect(eventMarks, isEmpty);
      expect(categoryMarks, isEmpty);
      expect(folderMarks, isEmpty);
      expect(runs, 0);
    });

    test('availability is read afresh at the write, not taken from the last '
        'change heard', () async {
      await pairWith();
      sync.bound = false;
      final share = await open();
      await event('e1');
      expect(share.availability, const ShareNotSyncing(audience));

      // Bound since, and nothing announced it.
      sync.bound = true;

      expect((await share.setEventShared('e1', true)).isEmpty, isFalse);
      expect(eventMarks.single, ('e1', 'pair-1'));
      expect(share.availability, const ShareReady(audience));
    });

    test('over the real event service, the mark is the event\'s', () async {
      await pairWith();
      final share = await open();
      await event('e1');

      await share.setEventShared('e1', true);

      final row = (await db.calendarEventDao.getByIdsIncludingDeleted([
        'e1',
      ])).single;
      expect(row.sharedPair, 'pair-1');
    });

    group('in the order asked (review A4, third leg)', () {
      /// Answers the availability asks the sync source holds, the newest
      /// first, until none is left: writes that did not wait their turn
      /// would each be parked there, and land in reverse.
      Future<void> answerNewestFirst() async {
        for (var round = 0; round < 20; round++) {
          await pumpEventQueue();
          final parked = sync.gate!;
          if (parked.isEmpty) return;
          parked.removeLast().complete(true);
        }
      }

      test('three writes asked in a row while the first is held land in '
          'the order asked', () async {
        await pairWith();
        final share = await open();
        await event('e1');
        await event('e2');
        sync.gate = [];

        final writes = [
          share.setEventShared('e1', true),
          share.setEventShared('e1', false),
          share.setEventShared('e2', true),
        ];
        await pumpEventQueue();
        expect(sync.gate, hasLength(1), reason: 'the later two wait');
        await answerNewestFirst();
        await Future.wait(writes);

        expect(eventMarks, [
          ('e1', 'pair-1'),
          ('e1', null),
          ('e2', 'pair-1'),
        ]);
        expect(cached('e1').markedShared, isFalse);
        expect(cached('e2').markedShared, isTrue);
      });

      test('a write that throws does not hold the one asked after it', () async {
        await pairWith();
        final share = await open();
        final trips = (await db.folderDao.createFolder(name: 'Trips')).id;
        final notes = (await db.folderDao.createFolder(name: 'Notes')).id;
        failingFolderWrite = 1;

        final failing = share.setFolderShared(trips, true);
        final next = share.setFolderShared(notes, true);

        await expectLater(failing, throwsA(isA<StateError>()));
        expect((await next).sharedFolders.single.id, notes);
        expect(await marks(), {'folders/$notes'});
      });

      test('a write whose turn comes after a database switch writes nothing '
          'and fails', () async {
        await pairWith();
        final share = await open();
        final trips = (await db.folderDao.createFolder(name: 'Trips')).id;
        final notes = (await db.folderDao.createFolder(name: 'Notes')).id;
        sync.gate = [];

        final first = share.setFolderShared(trips, true);
        final second = share.setFolderShared(notes, true);
        await pumpEventQueue();
        expect(sync.gate, hasLength(1), reason: 'the second waits');
        DatabaseLifecycle.notifyDatabaseSwitching();
        sync.gate!.single.complete(true);

        await expectLater(second, throwsA(isA<ShareDatabaseSwitched>()));
        await first.then<void>((_) {}, onError: (Object _) {});
        expect([for (final (id, _) in folderMarks) id], isNot(contains(notes)));
      });

      test('the service built after a switch starts clean: a write held on '
          'the old one holds none of its own', () async {
        await pairWith();
        final old = await open();
        final trips = (await db.folderDao.createFolder(name: 'Trips')).id;
        final notes = (await db.folderDao.createFolder(name: 'Notes')).id;
        sync.gate = [];
        final held = old.setFolderShared(trips, true);
        await pumpEventQueue();

        DatabaseLifecycle.notifyDatabaseSwitching();
        final fresh = await open(source: _FakeSyncSource());

        expect(identical(fresh, old), isFalse);
        final change = await fresh
            .setFolderShared(notes, true)
            .timeout(const Duration(seconds: 5));
        expect(change.sharedFolders.single.id, notes);
        sync.gate!.single.complete(true);
        await held.then<void>((_) {}, onError: (Object _) {});
      });
    });
  });

  group('what I share', () {
    test('a category\'s mark and an event\'s own load with the rows, and '
        'one helper says what shares an event: its own mark first, else its '
        'category\'s by the stored id', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      await event('own', category: work);
      await event('through', category: work);
      await event('private');
      await event('dangling', category: 'nowhere');
      await share.setCategoryShared(work, true);
      await share.setEventShared('own', true);
      await share.setCategoryShared('other', true);

      // Read from the store, as a fresh session would.
      CalendarEventService.reset();
      CategoryService.reset();
      categories = await CategoryService.forTesting(db);
      events = await CalendarEventService.forTesting(db);

      expect(CalendarCategories.byId(work)!.sharedByMe, isTrue);
      expect(CalendarCategories.byId('gym')!.sharedByMe, isFalse);
      expect(cached('own').markedShared, isTrue);
      expect(cached('through').markedShared, isFalse);
      expect(CalendarCategories.shareOf(cached('own')), EventShareVia.own);
      expect(
        CalendarCategories.shareOf(cached('through')),
        EventShareVia.category,
      );
      expect(CalendarCategories.shareOf(cached('private')), isNull);
      // Drawn under Other, which is shared; the grant is the stored id's.
      expect(CalendarCategories.resolve('nowhere').id, 'other');
      expect(CalendarCategories.shareOf(cached('dangling')), isNull);
    });

    test('a save of the model never writes the mark, and the cache keeps '
        'what the store holds: an edit stays shared, a copy under a new id '
        'is private', () async {
      await pairWith();
      final share = await open();
      await event('e1');
      await share.setEventShared('e1', true);

      await events.upsert(
        cached('e1').copyWith(title: 'Renamed', markedShared: false),
      );
      expect(cached('e1').markedShared, isTrue);

      await events.upsert(cached('e1').copyWith(id: 'copy'));
      expect(cached('copy').markedShared, isFalse);
      expect(
        (await db.calendarEventDao.getByIdsIncludingDeleted([
          'copy',
        ])).single.sharedPair,
        isNull,
      );
    });

    test('sharing a category says which; un-sharing it says how many of its '
        'events stay shared on their own (C10)', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      for (final id in ['a', 'b', 'c']) {
        await event(id, category: work);
      }
      await share.setEventShared('a', true);
      await share.setEventShared('b', true);

      final shared = await share.setCategoryShared(work, true);
      expect(shared.sharedCategories.single.id, work);
      expect(shared.keptOnTheirOwn, 0);

      final unshared = await share.setCategoryShared(work, false);
      expect(unshared.unsharedCategories.single.id, work);
      expect(unshared.keptOnTheirOwn, 2);
      expect(CalendarCategories.byId(work)!.sharedByMe, isFalse);
    });

    test('the tick sheet\'s set is diffed against the marks: one write per '
        'category that changes, one change for the snackbar', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      final travel = await custom('Travel');
      await share.setCategoriesShared({work, 'gym'});
      categoryMarks.clear();

      final change = await share.setCategoriesShared({work, travel});

      expect(categoryMarks.toSet(), {('gym', null), (travel, 'pair-1')});
      expect(change.sharedCategories.map((c) => c.id), [travel]);
      expect(change.unsharedCategories.map((c) => c.id), ['gym']);
      expect(await share.setCategoriesShared({work, travel}), ShareChange.none);
      expect(
        (await share.setCategoriesShared(
          const {},
        )).unsharedCategories.map((c) => c.id),
        unorderedEquals([work, travel]),
      );
    });

    // Review A5: the sheet's whole set, read at its open, un-shared what
    // another phone or the shared reader had marked since.
    test('the tick sheet\'s change writes only what it names, over the marks '
        'as they stand: one set elsewhere since stays', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      final travel = await custom('Travel');
      await share.setCategoriesShared({work});
      // Marked while the sheet, opened on {work}, was up.
      await share.setCategoryShared(travel, true);
      categoryMarks.clear();

      final change = await share.changeCategoriesShared(
        shared: {'gym', work},
        unshared: {'other'},
      );

      expect(categoryMarks.toSet(), {
        ('gym', 'pair-1'),
        (work, 'pair-1'),
        ('other', null),
      });
      expect(change.sharedCategories.map((c) => c.id), ['gym']);
      expect(change.unsharedCategories, isEmpty);
      expect(await marks(), {
        'calendar_categories/$work',
        'calendar_categories/$travel',
        'calendar_categories/gym',
      });
    });

    test('the tick sheet\'s change handed a partner\'s category and a deleted '
        'one writes nothing and names nothing', () async {
      await pairWith();
      final share = await open();
      final gone = await custom('Gone');
      await categories.deleteCategory(gone);
      await db.calendarCategoryDao.insertCategory(
        CalendarCategoriesCompanion.insert(
          id: 'p1',
          name: 'Their trips',
          colorValue: 0xFF336699,
          iconKey: 'event',
          isBuiltIn: const Value(false),
          createdAt: day,
          updatedAt: day,
        ),
      );
      await db.customStatement(
        "UPDATE calendar_categories SET owner_id = 'partner' WHERE id = 'p1'",
      );
      await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
      await db.syncOutboxDao.clear();

      final change = await share.changeCategoriesShared(shared: {'p1', gone});

      expect(change.sharedCategories, isEmpty);
      expect(change.unsharedCategories, isEmpty);
      expect(await marks(), isEmpty);
      expect(await queued(), isEmpty);
    });

    test('undo writes back exactly what the change wrote', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      await event('e1');
      await share.setCategoriesShared({'gym'});
      final change = await share.setCategoriesShared({work});
      final eventShared = await share.setEventShared('e1', true);

      final undone = await share.undo(change);
      expect(undone.sharedCategories.map((c) => c.id), ['gym']);
      expect(undone.unsharedCategories.map((c) => c.id), [work]);
      await share.undo(eventShared);

      expect(await marks(), {'calendar_categories/gym'});
      expect(CalendarCategories.byId('gym')!.sharedByMe, isTrue);
      expect(CalendarCategories.byId(work)!.sharedByMe, isFalse);
      expect(cached('e1').markedShared, isFalse);
    });

    test('a mark set under the pair clears another pair\'s marks in the '
        'database, and every cache hears of it', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      await event('old');
      await event('e1');
      // Left by an earlier pair, written past the service.
      await categories.setShared(work, 'pair-0');
      await events.setShared('old', 'pair-0');
      expect(CalendarCategories.byId(work)!.sharedByMe, isTrue);
      expect(cached('old').markedShared, isTrue);

      await share.setEventShared('e1', true);

      expect(await marks(), {'calendar_events/e1'});
      expect(CalendarCategories.byId(work)!.sharedByMe, isFalse);
      expect(cached('old').markedShared, isFalse);
      expect(cached('e1').markedShared, isTrue);
      expect(foldersChanged, greaterThan(0));
    });

    test('each writer refreshes its own cache when it clears another pair\'s '
        'marks beside the one it sets', () async {
      await open();
      final work = await custom('Work');
      final travel = await custom('Travel');
      await event('a');
      await event('b');
      await categories.setShared(work, 'pair-0');
      await events.setShared('a', 'pair-0');

      await categories.setShared(travel, 'pair-1');
      await events.setShared('b', 'pair-1');

      expect(CalendarCategories.byId(work)!.sharedByMe, isFalse);
      expect(CalendarCategories.byId(travel)!.sharedByMe, isTrue);
      expect(cached('a').markedShared, isFalse);
      expect(cached('b').markedShared, isTrue);
    });

    test(
      'stopAll clears every mark of the three tables as one act, queues '
      'each cleared row, refreshes the caches and asks for the run',
      () async {
        await pairWith();
        final share = await open();
        final work = await custom('Work');
        await event('e1');
        await share.setCategoryShared(work, true);
        await share.setEventShared('e1', true);
        final folder = await db.folderDao.createFolder(name: 'Shelf');
        await db.folderDao.setSharedPair(folder.id, 'pair-1');
        await db.syncOutboxDao.clear();
        await pumpEventQueue();
        runs = 0;

        expect(await share.stopAll(), 3);

        expect(await marks(), isEmpty);
        expect(
          await queued(),
          containsAll([
            'calendar_categories/$work',
            'calendar_events/e1',
            'folders/${folder.id}',
          ]),
        );
        expect(CalendarCategories.byId(work)!.sharedByMe, isFalse);
        expect(cached('e1').markedShared, isFalse);
        await pumpEventQueue();
        expect(runs, 1);
        expect(await share.stopAll(), 0);
      },
    );

    test('a shared event deleted shares nothing a person can see — the '
        'overview says nothing is shared — and stopping everything still '
        'clears its mark and sends it', () async {
      await pairWith();
      final share = await open();
      await event('e1');
      await share.setEventShared('e1', true);
      await events.deleteById('e1');
      await db.syncOutboxDao.clear();

      final overview = await share.overview();

      expect(overview.events, isEmpty);
      expect(overview.anyMark, isFalse);
      expect(overview.sharesAnything, isFalse);
      expect(await share.stopAll(), 1);
      expect(await marks(), isEmpty);
      expect(await queued(), contains('calendar_events/e1'));
    });

    test('on a database bound to another account than the one signed in, '
        'the overview lists nothing of mine and stopAll writes nothing — '
        'the marks are that account\'s (A1)', () async {
      await settings.setSyncBinding(
        const SyncBinding(spaceId: 'space-me', ownerUid: 'me', accountUid: 'me'),
      );
      await pairWith();
      final folder = await db.folderDao.createFolder(name: 'Shelf');
      await db.folderDao.setSharedPair(folder.id, 'pair-1');
      // The second account signs in on this phone and adopts its own pair.
      await settings.setPairingSettings(
        const PairingSettings(
          pairId: 'pair-b',
          accountUid: 'b',
          partnerUid: 'ana-uid',
          partnerName: 'Ana',
        ),
      );
      const signedIn = AppUser(uid: 'b');
      final share = await open(
        user: signedIn,
        source: BindingShareSyncSource(
          currentUser: () => signedIn,
          authChanges: const Stream.empty(),
          binding: settings.getSyncBinding,
          bindingChanges: () => const Stream.empty(),
          offline: () async => false,
          activity: () => const Stream.empty(),
        ),
      );
      await db.syncOutboxDao.clear();

      expect((await share.overview(withCounts: true)).sharesAnything, isFalse);
      expect(await share.stopAll(), 0);
      expect(await marks(), {'folders/${folder.id}'});
      expect(await queued(), isEmpty);
    });

    test('a switch-off that writes nothing but mends a flag the cache held '
        'stale tells the calendar; one that changes nothing tells it '
        'nothing', () async {
      await pairWith();
      final share = await open();
      await event('e1');
      await share.setEventShared('e1', true);
      // Cleared under the cache, as the reader clears an old pair's marks.
      await db.folderDao.clearSharesExcept(null);
      expect(cached('e1').markedShared, isTrue);
      final heard = <Object>[];
      final heardSub = CalendarEventService.externalChanges.listen(heard.add);
      addTearDown(heardSub.cancel);

      expect(await share.setEventShared('e1', false), ShareChange.none);
      await pumpEventQueue();

      expect(cached('e1').markedShared, isFalse);
      expect(heard, hasLength(1));

      heard.clear();
      expect(await share.setEventShared('e1', false), ShareChange.none);
      await pumpEventQueue();
      expect(heard, isEmpty);
    });

    test('an act stored is never reported failed by what is counted after '
        'it: with no calendar to count, none are kept, and the change stands '
        'for its Undo', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      await event('a', category: work);
      await share.setEventShared('a', true);
      await share.setCategoryShared(work, true);
      // The calendar let go of; under test no plugin answers for the
      // database's path, so it cannot be opened again.
      CalendarEventService.reset();

      final change = await share.setCategoryShared(work, false);

      expect(change.unsharedCategories.map((c) => c.id), [work]);
      expect(change.keptOnTheirOwn, 0);
      expect(await marks(), {'calendar_events/a'});
    });

    test('an act of several writes is whole: the second write throwing '
        'leaves nothing shared, and the act fails', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      final travel = await custom('Travel');
      await pumpEventQueue();
      runs = 0;
      failingCategoryWrite = 2;

      await expectLater(
        share.setCategoriesShared({work, travel}),
        throwsA(isA<StateError>()),
      );

      expect(categoryMarks, hasLength(2));
      expect(await marks(), isEmpty);
      expect(CalendarCategories.byId(work)!.sharedByMe, isFalse);
      expect(CalendarCategories.byId(travel)!.sharedByMe, isFalse);
      await pumpEventQueue();
      expect(runs, 0);
    });

    test('an undo of several rows is whole too', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      final travel = await custom('Travel');
      final change = await share.setCategoriesShared({work, travel});
      categoryMarks.clear();
      failingCategoryWrite = 2;

      await expectLater(share.undo(change), throwsA(isA<StateError>()));

      expect(await marks(), {
        'calendar_categories/$work',
        'calendar_categories/$travel',
      });
      expect(CalendarCategories.byId(work)!.sharedByMe, isTrue);
      expect(CalendarCategories.byId(travel)!.sharedByMe, isTrue);
    });

    test('an act reads each cache again once', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      await event('e1');
      int catalogueReads() => counter.statements
          .where(
            (sql) =>
                sql.contains('FROM "calendar_categories"') &&
                sql.contains('ORDER BY'),
          )
          .length;
      int markReads() => counter.statements
          .where(
            (sql) => sql.startsWith(
              'SELECT id FROM calendar_events WHERE shared_pair IS NOT NULL',
            ),
          )
          .length;

      counter.reset();
      await share.setCategoryShared(work, true);
      expect((catalogueReads(), markReads()), (1, 1));

      counter.reset();
      await share.setEventShared('e1', true);
      expect((catalogueReads(), markReads()), (1, 1));
    });
  });

  group('a folder (slice F0)', () {
    /// `Trips` at the root with `Lisbon` and `Porto` in it, `Work` with
    /// `Reports` in it: each id by name.
    Future<Map<String, String>> tree() async {
      final dao = db.folderDao;
      final trips = (await dao.createFolder(name: 'Trips')).id;
      final work = (await dao.createFolder(name: 'Work')).id;
      return {
        'Trips': trips,
        'Lisbon': (await dao.createFolder(name: 'Lisbon', parentId: trips)).id,
        'Porto': (await dao.createFolder(name: 'Porto', parentId: trips)).id,
        'Work': work,
        'Reports': (await dao.createFolder(name: 'Reports', parentId: work)).id,
      };
    }

    Future<void> notes(String folderId, int count) async {
      for (var i = 0; i < count; i++) {
        await db.noteDao.createNote(folderId: folderId, title: 'n$i');
      }
    }

    test('sharing one is an act: named as it stood, queued, sent, and the '
        'folder cache told', () async {
      await pairWith();
      final share = await open();
      final ids = await tree();
      final trips = ShareFolderRef(id: ids['Trips']!, name: 'Trips');
      foldersChanged = 0;

      final on = await share.setFolderShared(trips.id, true);

      expect(on, ShareChange(sharedFolders: [trips]));
      expect(await marks(), {'folders/${trips.id}'});
      expect(await queued(), contains('folders/${trips.id}'));
      expect(await db.syncDao.getValue(SyncDao.keyShareSending), '1');
      expect(foldersChanged, greaterThan(0));
      await pumpEventQueue();
      expect(runs, 1);

      final off = await share.setFolderShared(trips.id, false);
      expect(off, ShareChange(unsharedFolders: [trips]));
      expect(await marks(), isEmpty);
      expect(await share.setFolderShared(trips.id, false), ShareChange.none);
      await pumpEventQueue();
      expect(runs, 2);
    });

    test('sharing an outer folder names the inner marks it now covers, and '
        'Undo puts back exactly the state before', () async {
      await pairWith();
      final share = await open();
      final ids = await tree();
      final trips = ShareFolderRef(id: ids['Trips']!, name: 'Trips');
      final lisbon = ShareFolderRef(id: ids['Lisbon']!, name: 'Lisbon');
      final reports = ids['Reports']!;
      await share.setFolderShared(lisbon.id, true);
      await share.setFolderShared(reports, true);

      final change = await share.setFolderShared(trips.id, true);

      expect(change.sharedFolders, [trips]);
      expect(change.coveredFolders, [lisbon]);
      expect(await marks(), {'folders/${trips.id}', 'folders/$reports'});

      final undone = await share.undo(change);

      expect(await marks(), {'folders/${lisbon.id}', 'folders/$reports'});
      expect(undone.unsharedFolders, [trips]);
      expect(undone.sharedFolders, [lisbon]);
      expect(undone.coveredFolders, isEmpty);

      // The bar of the Undo offers its own Undo: Trips again, over Lisbon.
      final again = await share.undo(undone);
      expect(again.sharedFolders, [trips]);
      expect(await marks(), {'folders/${trips.id}', 'folders/$reports'});
    });

    test('un-sharing a folder leaves nothing shared under it: a mark a merge '
        'left inside is cleared and named, and Undo marks the outer folder '
        'alone, which covers it again', () async {
      await pairWith();
      final share = await open();
      final ids = await tree();
      final trips = ShareFolderRef(id: ids['Trips']!, name: 'Trips');
      final lisbon = ShareFolderRef(id: ids['Lisbon']!, name: 'Lisbon');
      await share.setFolderShared(trips.id, true);
      // What a merge from another device of mine can leave: a mark under it.
      await db.customStatement(
        "UPDATE folders SET shared_pair = 'pair-1', "
        'shared_stamp = hlc_timestamp WHERE id = ?',
        [lisbon.id],
      );

      final off = await share.setFolderShared(trips.id, false);

      expect(off.unsharedFolders, [trips]);
      expect(off.clearedInnerFolders, [lisbon]);
      expect(await marks(), isEmpty, reason: 'after un-sharing Trips');

      final undone = await share.undo(off);

      expect(undone.sharedFolders, [trips]);
      expect(await marks(), {'folders/${trips.id}'});
      expect(
        (await db.folderDao.sharedPairsOf([lisbon.id]))[lisbon.id],
        'pair-1',
        reason: 'shared again, through Trips: the state the person had',
      );
    });

    test('a folder already shared — by its own mark or through an outer one '
        '— writes nothing: no mark is set under another', () async {
      await pairWith();
      final share = await open();
      final ids = await tree();
      final trips = ids['Trips']!;
      final lisbon = ids['Lisbon']!;
      await share.setFolderShared(trips, true);
      await pumpEventQueue();
      final ran = runs;
      final before = (await db.folderDao.getFolderById(lisbon))!;

      expect(await share.setFolderShared(trips, true), ShareChange.none);
      expect(await share.setFolderShared(lisbon, true), ShareChange.none);

      expect(await marks(), {'folders/$trips'});
      final after = (await db.folderDao.getFolderById(lisbon))!;
      expect(after.version, before.version);
      await pumpEventQueue();
      expect(runs, ran);
      // Un-sharing the outer folder un-shares everything under it.
      await share.setFolderShared(trips, false);
      expect(await marks(), isEmpty);
    });

    test('a write that throws leaves nothing behind — the act\'s, and an '
        'Undo\'s that fails halfway', () async {
      await pairWith();
      final share = await open();
      final ids = await tree();
      final trips = ids['Trips']!;
      final lisbon = ids['Lisbon']!;
      await share.setFolderShared(lisbon, true);

      failingFolderWrite = 2;
      await expectLater(
        share.setFolderShared(trips, true),
        throwsA(isA<StateError>()),
      );
      expect(await marks(), {'folders/$lisbon'});

      failingFolderWrite = null;
      final change = await share.setFolderShared(trips, true);
      // The Undo's second write — Lisbon marked again — throws.
      failingFolderWrite = 5;
      await expectLater(share.undo(change), throwsA(isA<StateError>()));
      expect(await marks(), {'folders/$trips'});
    });

    test('refused unless ready; a folder of the partner\'s, or one that is '
        'gone, writes nothing', () async {
      await pairWith();
      sync.bound = false;
      final share = await open();
      final mine = (await db.folderDao.createFolder(name: 'Trips')).id;
      final theirs = (await db.folderDao.createFolder(
        name: 'Their trips',
        ownerId: 'partner',
      )).id;
      await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');

      await expectLater(
        share.setFolderShared(mine, true),
        throwsA(isA<ShareRefused>()),
      );
      expect(folderMarks, isEmpty);
      sync.bound = true;
      expect(await share.setFolderShared(theirs, true), ShareChange.none);
      expect(await share.setFolderShared('missing', true), ShareChange.none);

      expect(await marks(), isEmpty);
      await pumpEventQueue();
      expect(runs, 0);
    });

    group('the overview', () {
      /// The partner's `Their recipes` at the top with `Soups` in it, two
      /// notes there; a mark of theirs left on it, which is no share of
      /// mine. Made before the owner is named, as the reader would.
      Future<String> theirs() async {
        final dao = db.folderDao;
        final recipes = (await dao.createFolder(
          name: 'Their recipes',
          ownerId: 'partner',
        )).id;
        final soups = (await dao.createFolder(
          name: 'Soups',
          parentId: recipes,
          ownerId: 'partner',
        )).id;
        for (final title in ['Leek', 'Pea']) {
          await db.noteDao.createNote(
            folderId: soups,
            title: title,
            ownerId: 'partner',
          );
        }
        await db.customStatement(
          "UPDATE folders SET shared_pair = 'pair-9' WHERE id = '$recipes'",
        );
        await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
        return recipes;
      }

      test('lists my folders no mark above covers — where each lies, the '
          'notes under it — and the partner\'s top folders', () async {
        await pairWith();
        final share = await open();
        final ids = await tree();
        await notes(ids['Trips']!, 1);
        await notes(ids['Lisbon']!, 2);
        await notes(ids['Porto']!, 1);
        await notes(ids['Reports']!, 1);
        final gone = await db.noteDao.createNote(
          folderId: ids['Lisbon']!,
          title: 'gone',
        );
        await db.noteDao.softDeleteNote(gone.id);
        await share.setFolderShared(ids['Trips']!, true);
        await share.setFolderShared(ids['Reports']!, true);
        // A mark under Trips, as a merge can leave one: covered, not listed.
        await db.customStatement(
          "UPDATE folders SET shared_pair = 'pair-1' "
          "WHERE id = '${ids['Lisbon']}'",
        );
        final recipes = await theirs();

        final overview = await share.overview(withCounts: true);

        expect(overview.folders, [
          MySharedFolder(
            id: ids['Reports']!,
            name: 'Reports',
            parentName: 'Work',
            noteCount: 1,
          ),
          MySharedFolder(
            id: ids['Trips']!,
            name: 'Trips',
            parentName: null,
            noteCount: 4,
          ),
        ]);
        expect(overview.folderCount, 2);
        expect(overview.partnerFolders, [
          PartnerSharedFolder(id: recipes, name: 'Their recipes', noteCount: 2),
        ]);
      });

      test('a summary reads how many folders I share, never the '
          'lists', () async {
        await pairWith();
        final share = await open();
        final ids = await tree();
        await share.setFolderShared(ids['Trips']!, true);
        await share.setFolderShared(ids['Reports']!, true);
        await theirs();
        counter.reset();

        final summary = await share.overview();

        expect(summary.folderCount, 2);
        expect(summary.folders, isEmpty);
        expect(summary.partnerFolders, isEmpty);
        expect(counter.matching('GROUP BY'), isEmpty);
      });

      test(
        'a summary knows a folder of the partner\'s is held, in the '
        'statement it already runs (D30: "Stop syncing" says it leaves)',
        () async {
          await pairWith();
          final share = await open();
          await tree();
          expect((await share.overview()).holdsPartnerRows, isFalse);

          await theirs();
          counter.reset();
          final summary = await share.overview();

          expect(summary.partnerFolders, isEmpty);
          expect(summary.partnerSharesFolders, isTrue);
          expect(summary.holdsPartnerRows, isTrue);
          expect(counter.matching('FROM folders'), hasLength(1));
        },
      );

      test('nothing is read for folders where no folder is shared either '
          'way; two statements at most where both are', () async {
        await pairWith();
        final share = await open();
        final ids = await tree();
        counter.reset();

        final none = await share.overview(withCounts: true);

        expect(none.folders, isEmpty);
        expect(none.partnerFolders, isEmpty);
        // The one statement that asks whether any mark stands answers for
        // the folders too.
        expect(counter.matching('FROM folders'), hasLength(1));
        expect(counter.matching('FROM roots'), isEmpty);

        await share.setFolderShared(ids['Trips']!, true);
        await theirs();
        counter.reset();
        await share.overview(withCounts: true);
        expect(counter.matching('FROM roots'), hasLength(2));
        expect(counter.matching('FROM folders'), hasLength(3));

        counter.reset();
        await share.overview();
        expect(counter.matching('FROM roots'), hasLength(1));
      });
    });
  });

  group('the overview', () {
    test('lists mine, the partner\'s and what the page says, from local '
        'reads', () async {
      await pairWith();
      final share = await open();
      final work = await custom('Work');
      await event('inWork', category: work);
      await event('alone');
      await share.setCategoryShared(work, true);
      await share.setCategoryShared('gym', true);
      await share.setEventShared('inWork', true);
      await share.setEventShared('alone', true);
      // The partner's own category, two events in what they share, one
      // shared singly from a category they keep private.
      await db.calendarCategoryDao.insertCategory(
        CalendarCategoriesCompanion.insert(
          id: 'p1',
          name: 'Their trips',
          colorValue: 0xFF336699,
          iconKey: 'event',
          isBuiltIn: const Value(false),
          createdAt: day,
          updatedAt: day,
        ),
      );
      await event('t1', category: 'p1');
      await event('t2', category: 'cardio');
      await event('t3');
      await db.customStatement(
        "UPDATE calendar_categories SET owner_id = 'partner' WHERE id = 'p1'",
      );
      await db.customStatement(
        "UPDATE calendar_events SET owner_id = 'partner' "
        "WHERE id IN ('t1', 't2', 't3')",
      );
      await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
      await db.syncDao.setValue(SyncDao.keySharedBuiltIn('cardio'), '1');
      await db.syncDao.setValue(
        SyncDao.keySharedRefused('calendar_events', 'x'),
        '1',
      );
      await db.syncDao.setValue(SyncDao.keySharedReadAt, '1000');
      await db.syncDao.setValue(SyncDao.keySharedReadOkAt, '1000');
      await settings.setShareHiddenCategories({'cardio'});
      await categories.reload();
      await events.reload();
      sync.isOffline = true;

      final overview = await share.overview(withCounts: true);

      expect(overview.categories.map((c) => c.id), ['gym', work]);
      expect(
        {
          for (final shared in overview.events)
            shared.event.id: shared.categoryShared,
        },
        {'inWork': true, 'alone': false},
      );
      expect(overview.partnerCategories, [
        PartnerSharedCategory(
          category: CalendarCategories.byId('p1')!,
          joinsMine: false,
          shown: true,
          eventCount: 1,
        ),
        PartnerSharedCategory(
          category: CalendarCategories.byId('cardio')!,
          joinsMine: true,
          shown: false,
          eventCount: 1,
        ),
      ]);
      expect(overview.partnerEvents.map((e) => e.id), ['t3']);
      expect(overview.readAt, DateTime.fromMillisecondsSinceEpoch(1000));
      expect(overview.readFailed, isFalse);
      expect(overview.sending, isTrue);
      expect(overview.offline, isTrue);
      expect(overview.partnerNewerWire, isFalse);
      expect(overview.refusedCount, 1);
      expect(overview.sharesAnything, isTrue);
      // The tick sheet's counts: mine only, the partner's three left out.
      expect(overview.eventCounts, {work: 1, 'general': 1});
    });

    test(
      'a summary\'s overview — the Pairing row\'s — reads no counts: the '
      'grouped count over every event is the Sharing page\'s alone',
      () async {
        await pairWith();
        final share = await open();
        await event('e1');
        counter.reset();

        final summary = await share.overview();

        expect(summary.eventCounts, isEmpty);
        expect(counter.matching('GROUP BY'), isEmpty);
        expect((await share.overview(withCounts: true)).eventCounts, {
          'general': 1,
        });
      },
    );

    test('says "Could not check" only after a failure newer than the last '
        'completed read — never for an install that wrote only the old '
        'stamp — and when the partner writes a newer wire', () async {
      await pairWith();
      final share = await open();
      await db.syncDao.setValue(SyncDao.keySharedReadAt, '2000');
      await db.syncDao.setValue(SyncDao.keySharedNewerWire, '99');
      await db.syncOutboxDao.clear();

      final upgraded = await share.overview();
      expect(upgraded.readAt, isNull);
      expect(upgraded.readFailed, isFalse);
      expect(upgraded.sending, isFalse);
      expect(upgraded.partnerNewerWire, isTrue);
      expect(upgraded.sharesAnything, isFalse);

      await db.syncDao.setValue(SyncDao.keySharedReadOkAt, '1000');
      await db.syncDao.setValue(SyncDao.keySharedReadFailedAt, '2000');
      final failed = await share.overview();
      expect(failed.readAt, DateTime.fromMillisecondsSinceEpoch(1000));
      expect(failed.readFailed, isTrue);

      await db.syncDao.setValue(SyncDao.keySharedReadOkAt, '3000');
      final recovered = await share.overview();
      expect(recovered.readAt, DateTime.fromMillisecondsSinceEpoch(3000));
      expect(recovered.readFailed, isFalse);
    });

    test('"Sending…" is about shares: an ordinary save while paired says '
        'nothing', () async {
      await pairWith();
      final share = await open();

      await event('e1');

      expect(await queued(), contains('calendar_events/e1'));
      expect((await share.overview()).sending, isFalse);
    });

    test('an act is sending until the outbox has drained, across a rebuild '
        'of the service; stopping everything is sending too', () async {
      await pairWith();
      var share = await open();
      await event('e1');
      await event('e2');

      await share.setEventShared('e1', true);
      expect((await share.overview()).sending, isTrue);

      ShareService.reset();
      CalendarEventService.reset();
      CategoryService.reset();
      share = await open();
      expect((await share.overview()).sending, isTrue);

      await db.syncOutboxDao.clear();
      expect((await share.overview()).sending, isFalse);
      expect(await db.syncDao.getValue(SyncDao.keyShareSending), isNull);

      await events.upsert(cached('e2').copyWith(title: 'Renamed'));
      expect((await share.overview()).sending, isFalse);

      await share.stopAll();
      expect((await share.overview()).sending, isTrue);

      // The pair ended: the marker goes with the reader's keys.
      await db.sharedRowDao.removeAll();
      expect(await db.syncDao.getValue(SyncDao.keyShareSending), isNull);
    });

    test('an act whose every entry the push set aside is waiting, not '
        'sending: a park at or above the entry holds it, a later edit or '
        'another entry is in flight again', () async {
      await pairWith();
      final share = await open();
      await event('e1');
      await event('e2');
      Future<String> hlcOf(String key) async =>
          (await db
                  .customSelect(
                    'SELECT hlc FROM sync_outbox WHERE row_key = ?',
                    variables: [Variable<String>(key)],
                  )
                  .getSingle())
              .read<String>('hlc');
      Future<void> park(String key, String stamp) => db.syncDao.setValue(
        SyncDao.keyPushParked('calendar_events', key),
        '0000000001|$stamp|refused',
      );
      await db.syncOutboxDao.clear();

      await share.setEventShared('e1', true);
      var overview = await share.overview();
      expect((overview.sending, overview.sendingParked), (true, false));

      await park('e1', await hlcOf('e1'));
      overview = await share.overview();
      expect((overview.sending, overview.sendingParked), (true, true));

      await events.upsert(cached('e1').copyWith(title: 'Renamed'));
      overview = await share.overview();
      expect(
        (overview.sending, overview.sendingParked),
        (true, false),
        reason: 'an edit since the park is a new write, and goes',
      );

      await park('e1', await hlcOf('e1'));
      await events.upsert(cached('e2').copyWith(title: 'Renamed'));
      overview = await share.overview();
      expect((overview.sending, overview.sendingParked), (true, false));

      await db.syncOutboxDao.clear();
      overview = await share.overview();
      expect((overview.sending, overview.sendingParked), (false, false));
    });

    test('shares anything is the database\'s answer: a shared folder alone '
        'counts', () async {
      await pairWith();
      final share = await open();
      expect((await share.overview()).sharesAnything, isFalse);
      final folder = await db.folderDao.createFolder(name: 'Shelf');
      await db.folderDao.setSharedPair(folder.id, 'pair-1');

      final overview = await share.overview();

      expect(overview.categories, isEmpty);
      expect(overview.events, isEmpty);
      expect(overview.sharesAnything, isTrue);
    });

    test('an account that never paired pays nothing: no statement, no ask '
        'of the sync settings, no run', () async {
      final share = await open();
      counter.reset();

      expect(await share.overview(), ShareOverview.empty);
      await share.refreshShared();

      expect(counter.captured, isEmpty);
      expect(sync.asks, 0);
      await pumpEventQueue();
      expect(runs, 0);
      expect(sharedReads, 0);
    });

    // Review A1, closing review: the binding is asked after the pairing.
    test('an account that never paired reads no binding for the overview, '
        'over the app\'s own sync source', () async {
      var bindingReads = 0;
      final share = await open(
        source: BindingShareSyncSource(
          currentUser: () => const AppUser(uid: 'me'),
          authChanges: const Stream<AppUser?>.empty(),
          binding: () async {
            bindingReads++;
            return settings.getSyncBinding();
          },
          bindingChanges: () => const Stream<Object?>.empty(),
          offline: () async => false,
          activity: () => const Stream<SyncActivity>.empty(),
        ),
      );
      counter.reset();

      expect(await share.overview(), ShareOverview.empty);
      expect(await share.overview(withCounts: true), ShareOverview.empty);

      expect(bindingReads, 0);
      expect(counter.captured, isEmpty);
    });

    test('refreshShared asks for one shared read while ready, none '
        'otherwise — never the run that pulls or pushes', () async {
      await pairWith();
      sync.bound = false;
      final share = await open();

      await share.refreshShared();
      await pumpEventQueue();
      expect(sharedReads, 0);

      sync.bound = true;
      await share.refreshShared();
      await pumpEventQueue();
      expect(sharedReads, 1);
      expect(runs, 0);
    });

    test('refreshShared completes when the read it asked for has '
        'finished', () async {
      await pairWith();
      final share = await open();
      sharedReadGate = Completer<void>();
      var done = false;

      unawaited(share.refreshShared().then((_) => done = true));
      await pumpEventQueue();
      expect(sharedReads, 1);
      expect(done, isFalse);

      sharedReadGate!.complete();
      await pumpEventQueue();
      expect(done, isTrue);
    });

    test('refreshShared asks nothing within a minute of the last completed '
        'read, and a failure does not start the clock', () async {
      expect(ShareService.sharedReadMinAge, const Duration(minutes: 1));
      await pairWith();
      final share = await open();
      final now = DateTime.now().millisecondsSinceEpoch;

      await db.syncDao.setValue(SyncDao.keySharedReadOkAt, '${now - 30000}');
      await share.refreshShared();
      expect(sharedReads, 0);

      await db.syncDao.setValue(SyncDao.keySharedReadOkAt, '${now - 90000}');
      await db.syncDao.setValue(SyncDao.keySharedReadFailedAt, '$now');
      await share.refreshShared();
      expect(sharedReads, 1);
    });
  });

  test('isFromPartner is true only for a row the partner owns', () async {
    final share = await open();
    for (final id in ['theirs', 'mine']) {
      await event(id);
    }
    await db.customStatement(
      "UPDATE calendar_events SET owner_id = 'partner' WHERE id = 'theirs'",
    );
    await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');

    expect(await share.isFromPartner('calendar_events', 'theirs'), isTrue);
    expect(await share.isFromPartner('calendar_events', 'mine'), isFalse);
  });

  group('the receiver\'s settings', () {
    test('ship as outlined, marked, own alerts, nothing hidden', () async {
      final share = await open();

      expect(await share.eventLook(), ShareEventLook.outlined);
      expect(await share.markMine(), isTrue);
      expect(await share.alerts(), ShareAlerts.own);
      expect(await share.hiddenCategories(), isEmpty);
    });

    test(
      'the published look is only ever one that was read: a write over '
      'nothing publishes nothing, a write after a read lands on it',
      () async {
        final share = await open();
        ShareService.publishLookForTesting(null);

        await share.setEventLook(ShareEventLook.avatar);
        await share.setNoteLook(ShareNoteLook.plain);
        await share.setMarkMine(false);
        expect(await share.noteLook(), ShareNoteLook.plain);
        expect(ShareService.publishedLook, isNull);

        expect(await share.markMine(), isFalse);
        expect(
          ShareService.publishedLook,
          const ShareLook(
            eventLook: ShareEventLook.avatar,
            noteLook: ShareNoteLook.plain,
            markMine: false,
          ),
        );
        await share.setMarkMine(true);
        expect(ShareService.publishedLook!.markMine, isTrue);
        expect(ShareService.publishedLook!.noteLook, ShareNoteLook.plain);
      },
    );

    test('a read that ends after the database switched publishes nothing '
        'into the new one', () async {
      final share = await open();
      ShareService.publishLookForTesting(null);

      final reading = share.markMine();
      DatabaseLifecycle.notifyDatabaseSwitching();
      await reading;

      expect(ShareService.publishedLook, isNull);
    });

    test('each round-trips, and the page settings carry the looks', () async {
      final share = await open();

      await share.setEventLook(ShareEventLook.avatar);
      await share.setMarkMine(false);
      await share.setAlerts(ShareAlerts.category);
      await share.setHiddenCategories({'b', 'a'});

      expect(await share.eventLook(), ShareEventLook.avatar);
      expect(await share.markMine(), isFalse);
      expect(await share.alerts(), ShareAlerts.category);
      expect(await share.hiddenCategories(), {'a', 'b'});
      // What the calendar and the overview re-read when they are returned
      // to (`didPopNext`): a look changed on the Sharing page reaches both.
      expect(
        (await settings.getCalendarPageSettings()).share,
        const ShareLook(eventLook: ShareEventLook.avatar, markMine: false),
      );
      expect(
        (await settings.getCalendarOverviewSettings()).share,
        const ShareLook(eventLook: ShareEventLook.avatar, markMine: false),
      );
      expect(
        await share.looks(),
        (await settings.getCalendarPageSettings()).share,
      );

      await share.setHiddenCategories(const {});
      expect(await share.hiddenCategories(), isEmpty);
    });

    test('the notes look is Avatar until set, is stored under its own key, '
        'and comes with the other looks while paired', () async {
      await pairWith();
      final share = await open();
      expect(await share.noteLook(), ShareNoteLook.avatar);
      expect((await share.looks()).noteLook, ShareNoteLook.avatar);

      await share.setNoteLook(ShareNoteLook.plain);
      await share.setEventLook(ShareEventLook.avatar);

      expect(await share.noteLook(), ShareNoteLook.plain);
      expect(
        await db.userSettingsDao.getValue(SettingsKeys.shareNoteLook),
        'plain',
      );
      counter.reset();
      expect(
        await share.looks(),
        const ShareLook(
          eventLook: ShareEventLook.avatar,
          noteLook: ShareNoteLook.plain,
        ),
      );
      expect(counter.count, 1, reason: 'every look in one statement');
    });

    test('an account that never paired reads the looks with the statement it '
        'always ran: the notes look is not asked for', () async {
      final share = await open();
      await share.setNoteLook(ShareNoteLook.plain);
      counter.reset();

      await share.looks();

      expect(counter.count, 1);
      expect(
        counter.captured.single.args,
        isNot(contains(SettingsKeys.shareNoteLook)),
      );
    });

    test('a change of what may ring runs the alert pass', () async {
      final share = await open();

      await share.setAlerts(ShareAlerts.off);

      expect(reconciles, 1);
    });

    test('an unknown stored value reads as the shipped one', () async {
      await db.userSettingsDao.setValue('share_event_look', 'sparkles');
      await db.userSettingsDao.setValue('share_alerts', 'loud');
      await db.userSettingsDao.setValue('share_hidden_categories', '{bad');
      final share = await open();

      expect(await share.eventLook(), ShareEventLook.outlined);
      expect(await share.alerts(), ShareAlerts.own);
      expect(await share.hiddenCategories(), isEmpty);
    });
  });

  test('a run ends where the engine\'s activity goes back to idle, never at '
      'an idle status between runs', () async {
    final activity = StreamController<SyncActivity>();
    final source = BindingShareSyncSource(
      currentUser: () => null,
      authChanges: const Stream.empty(),
      binding: () async => null,
      bindingChanges: () => const Stream.empty(),
      offline: () async => false,
      activity: () => activity.stream,
    );
    var ended = 0;
    final subscription = source.runsEnded.listen((_) => ended++);

    for (final next in [
      SyncActivity.idle,
      SyncActivity.pulling,
      SyncActivity.pushing,
      SyncActivity.idle,
      SyncActivity.idle,
      SyncActivity.pushing,
      SyncActivity.idle,
    ]) {
      activity.add(next);
    }
    await pumpEventQueue();

    expect(ended, 2);
    await subscription.cancel();
    await activity.close();
  });

  group('what shows on this phone (slice D, §6.4)', () {
    /// The partner's own category `p1` with their `t1`; their `t2` in the
    /// built-in Cardio they share, beside my own `m2` there; their `t3`
    /// shared singly from a category they keep private.
    Future<ShareService> seedPartner() async {
      await pairWith();
      final share = await open();
      await db.calendarCategoryDao.insertCategory(
        CalendarCategoriesCompanion.insert(
          id: 'p1',
          name: 'Their trips',
          colorValue: 0xFF336699,
          iconKey: 'event',
          isBuiltIn: const Value(false),
          createdAt: day,
          updatedAt: day,
        ),
      );
      await event('t1', category: 'p1');
      await event('t2', category: 'cardio');
      await event('m2', category: 'cardio');
      await event('t3');
      await db.customStatement(
        "UPDATE calendar_categories SET owner_id = 'partner' WHERE id = 'p1'",
      );
      await db.customStatement(
        "UPDATE calendar_events SET owner_id = 'partner' "
        "WHERE id IN ('t1', 't2', 't3')",
      );
      await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
      await db.syncDao.setValue(SyncDao.keySharedBuiltIn('cardio'), '1');
      await categories.reload();
      await events.reload();
      return share;
    }

    Set<String> cachedIds() => {for (final event in events.events) event.id};

    Future<bool> stored(String id) async =>
        (await db
                .customSelect(
                  'SELECT id FROM calendar_events WHERE id = ? '
                  'AND is_deleted = 0',
                  variables: [Variable<String>(id)],
                )
                .get())
            .isNotEmpty;

    PartnerSharedCategory partnerRow(ShareOverview overview, String id) =>
        overview.partnerCategories.firstWhere((row) => row.category.id == id);

    test('what a share notice asks the calendar leaves a hidden category\'s '
        'events out (the notices review, N9): an arrival in a category '
        'hidden on this phone counts as not here, so it is dropped unsaid — '
        'a person is not told of an event they chose not to see', () async {
      final share = await seedPartner();
      const asked = {'t1', 't2', 't3', 'm2'};
      expect(
        await ShareNoticeListener.heldPartnerEvents(asked),
        {'t1', 't2', 't3'},
        reason: 'theirs, never mine',
      );

      await share.setCategoryShown('p1', false);

      expect(await stored('t1'), isTrue, reason: 'still on the phone');
      expect(await ShareNoticeListener.heldPartnerEvents(asked), {'t2', 't3'});
    });

    test('a setting that ends with an alert pass says that it is stored '
        'before it', () async {
      final share = await seedPartner();
      final said = <String>[];
      duringReconcile = () async => said.add('pass');
      addTearDown(() => duringReconcile = null);

      await share.setAlerts(
        ShareAlerts.category,
        onStored: () => said.add('stored'),
      );
      await share.setCategoryShown(
        'p1',
        false,
        onStored: () => said.add('stored'),
      );

      expect(said, ['stored', 'pass', 'stored', 'pass']);
    });

    test('hiding one of theirs takes its events out of what every surface '
        'reads, at once; the rows stay stored, nothing leaves the phone, and '
        'the alert pass runs', () async {
      final share = await seedPartner();
      expect(CalendarCategories.partnerShown.map((c) => c.id), ['p1']);
      final announced = <CalendarExternalChange>[];
      final listening = CalendarEventService.externalChanges.listen(
        announced.add,
      );
      addTearDown(listening.cancel);
      final outbox = await queued();

      await share.setCategoryShown('p1', false);

      expect(cachedIds(), {'t2', 'm2', 't3'});
      expect(await stored('t1'), isTrue);
      expect(CalendarCategories.partnerShown, isEmpty);
      expect(CalendarCategories.partner.map((c) => c.id), ['p1']);
      expect(CalendarCategories.resolve('p1').name, 'Their trips');
      expect(await settings.getShareHiddenCategories(), {'p1'});
      expect(reconciles, 1);
      await pumpEventQueue();
      expect(announced.single.cacheCurrent, isTrue);
      expect(await queued(), outbox, reason: 'a choice of this phone');
      expect(runs, 0);
      expect(sharedReads, 0);
      final overview = await share.overview();
      expect(partnerRow(overview, 'p1').shown, isFalse);
      expect(
        partnerRow(overview, 'p1').eventCount,
        1,
        reason: 'counted while hidden too',
      );
      expect(overview.partnerEvents.map((e) => e.id), ['t3']);
    });

    /// What an arrival's bar asks as it is said (D23: arrival is news once):
    /// a category un-shared again while the bar waited is no news, and its
    /// id would be read back as Other.
    test('which categories they share right now: their own by the '
        'catalogue, a built-in of mine by one read, an id nobody knows by '
        'neither', () async {
      final share = await seedPartner();
      counter.reset();

      expect(await share.partnerSharesCategories({'p1'}), {'p1'});
      expect(counter.count, 0, reason: 'the catalogue answers for their own');

      expect(
        await share.partnerSharesCategories({'p1', 'cardio', 'work', 'gone'}),
        {'p1', 'cardio'},
      );
      expect(counter.count, 1, reason: 'one read of the built-ins they share');
    });

    /// A registration armed for [eventId], as the alert pass records one —
    /// an hour ahead unless [fireAt] says when.
    Future<void> armOn(
      String eventId,
      int osId, {
      String state = 'pending',
      DateTime? fireAt,
    }) => db.alertRegistrationDao.put(
      AlertRegistrationsCompanion.insert(
        osId: Value(osId),
        alertId: 'a$osId',
        eventId: eventId,
        day: 0,
        fireAt: (fireAt ?? DateTime.now().add(const Duration(hours: 1)))
            .millisecondsSinceEpoch,
        state: Value(state),
        backend: 'fake',
        createdAt: day,
        updatedAt: day,
      ),
    );

    group('what is armed on theirs (D30)', () {
      test('counts their events holding an armed alert of mine, never mine, '
          'never one no longer pending, an event once for two', () async {
        final share = await seedPartner();
        await armOn('t1', 1);
        await armOn('t1', 2);
        await armOn('t2', 3);
        await armOn('t3', 4, state: 'fired');
        await armOn('m2', 5);

        expect(await share.armedOnPartner(), 2);
        expect(await share.armedOnPartner(categoryId: 'p1'), 1);
        expect(await share.armedOnPartner(categoryId: 'cardio'), 1);
        expect(await share.armedOnPartner(categoryId: 'work'), 0);
      });

      group('the hide\'s notice, posted once written (A13)', () {
        late List<ShareNotice> notices;

        setUp(() {
          notices = [];
          final listening = ShareService.notices.listen(notices.add);
          addTearDown(listening.cancel);
        });

        test('one notice names the category whose alerts went off', () async {
          final share = await seedPartner();
          await armOn('t1', 1);

          await share.setCategoryShown('p1', false);
          await pumpEventQueue();

          expect(notices, [
            ShareHiddenWithAlerts(
              categoryId: 'p1',
              name: 'Their trips',
              generation: ShareService.databaseGeneration,
            ),
          ]);
        });

        test('it carries the opening of the database the hide was made in '
            '(N5): a switch during the alert pass that precedes it does '
            'not hand the notice to the next database', () async {
          final share = await seedPartner();
          await armOn('t1', 1);
          final made = ShareService.databaseGeneration;
          duringReconcile = () async =>
              DatabaseLifecycle.notifyDatabaseSwitching();
          addTearDown(() => duringReconcile = null);

          await share.setCategoryShown('p1', false);
          await pumpEventQueue();

          expect(ShareService.databaseGeneration, isNot(made));
          expect(
            notices.single,
            isA<ShareHiddenWithAlerts>().having(
              (notice) => notice.generation,
              'generation',
              made,
            ),
          );
        });

        test('nothing when nothing was armed, and nothing on showing it '
            'again', () async {
          final share = await seedPartner();
          await armOn('t2', 1);

          await share.setCategoryShown('p1', false);
          await armOn('t1', 2);
          await share.setCategoryShown('p1', true);
          await pumpEventQueue();

          expect(notices, isEmpty);
        });

        test('nothing when the hide could not be written', () async {
          final share = await seedPartner();
          await armOn('t1', 1);
          counter.onStatement = (sql, args) =>
              !sql.startsWith('SELECT') &&
                  args.contains(SettingsKeys.shareHiddenCategories)
              ? Future<void>.error(StateError('disk full'))
              : null;
          addTearDown(() => counter.onStatement = null);

          await expectLater(
            share.setCategoryShown('p1', false),
            throwsA(isA<StateError>()),
          );
          await pumpEventQueue();

          expect(notices, isEmpty);
        });

        test('nothing when the database switched between the ask and the '
            'write: the hide was abandoned there', () async {
          final share = await seedPartner();
          await armOn('t1', 1);
          counter.onStatement = (sql, args) {
            if (!sql.startsWith('SELECT') &&
                args.contains(SettingsKeys.shareHiddenCategories)) {
              DatabaseLifecycle.notifyDatabaseSwitching();
            }
            return null;
          };
          addTearDown(() => counter.onStatement = null);

          await share.setCategoryShown('p1', false);
          await pumpEventQueue();

          expect(notices, isEmpty);
        });
      });

      // The Mac registers nothing, and the alert it is about to take away
      // rings on the phone: what is ahead comes from the plan there.
      group('on a device that cannot ring', () {
        Future<ShareService> seedPlanned() async {
          final share = await seedPartner();
          final alerts = await EventAlertService.forTesting(db);
          await EventSkipService.forTesting(db);
          await PublicHolidayService.forTesting(db);
          EventAlert at(String id, String eventId, {bool enabled = true}) =>
              EventAlert(
                id: id,
                eventId: eventId,
                dayMinute: 9 * 60,
                enabled: enabled,
              );
          await alerts.replaceForEvent('t1', [at('a1', 't1'), at('a2', 't1')]);
          await alerts.replaceForEvent('t2', [at('a3', 't2')]);
          await alerts.replaceForEvent('t3', [at('a4', 't3', enabled: false)]);
          await alerts.replaceForEvent('m2', [at('a5', 'm2')]);
          return share;
        }

        void standOn(DateTime now) {
          bindAlertDelivery(canDeliver: false);
          AlertScheduler.forTesting(
            db: db,
            gateway: GetIt.I<AlertGateway>(),
            databaseName: 'gym_notes',
            clock: () => now,
          );
        }

        tearDown(() {
          EventAlertService.reset();
          EventSkipService.reset();
          PublicHolidayService.reset();
        });

        test('their events with an alert of mine still planned are counted, '
            'never mine, never one switched off, with nothing '
            'registered', () async {
          final share = await seedPlanned();
          standOn(DateTime(2026, 5, 31, 12));

          expect(await db.alertRegistrationDao.pending(), isEmpty);
          expect(await share.armedOnPartner(), 2);
          expect(await share.armedOnPartner(categoryId: 'p1'), 1);
          expect(await share.armedOnPartner(categoryId: 'work'), 0);
        });

        test('none once its time has passed', () async {
          final share = await seedPlanned();
          standOn(DateTime(2026, 6, 1, 12));

          expect(await share.armedOnPartner(), 0);
        });

        test('hiding their category says whose alerts go with it', () async {
          final share = await seedPlanned();
          standOn(DateTime(2026, 5, 31, 12));
          final notices = <ShareNotice>[];
          final listening = ShareService.notices.listen(notices.add);
          addTearDown(listening.cancel);

          expect(await share.setCategoryShown('p1', false), 1);
          await pumpEventQueue();

          expect(notices, [
            ShareHiddenWithAlerts(
              categoryId: 'p1',
              name: 'Their trips',
              generation: ShareService.databaseGeneration,
            ),
          ]);
        });
      });

      test('a registration whose time has passed, not swept yet, is armed '
          'no more', () async {
        final share = await seedPartner();
        await armOn(
          't1',
          1,
          fireAt: DateTime.now().subtract(const Duration(minutes: 5)),
        );

        expect(await share.armedOnPartner(), 0);
      });

      test('reads nothing while the calendar holds none of theirs, one '
          'statement otherwise', () async {
        await pairWith();
        final share = await open();
        await event('m1');
        await armOn('m1', 1);
        await events.reload();
        counter.reset();

        expect(await share.armedOnPartner(), 0);
        expect(counter.captured, isEmpty);
      });

      test('a summary holds the partner\'s rows through their categories and '
          'a single event, a hidden category included', () async {
        final share = await seedPartner();
        expect((await share.overview()).holdsPartnerRows, isTrue);

        await share.setHiddenCategories({'p1', 'cardio'});
        final summary = await share.overview();
        expect(summary.partnerEvents.map((e) => e.id), ['t3']);
        expect(summary.holdsPartnerRows, isTrue);
      });

      test('one statement when the calendar holds theirs', () async {
        final share = await seedPartner();
        await armOn('t1', 1);
        counter.reset();

        expect(await share.armedOnPartner(), 1);
        expect(counter.captured, hasLength(1));
      });

      test(
        'hiding the category answers what its events held armed, read '
        'before the pass; hiding it again, or showing it, answers 0',
        () async {
          final share = await seedPartner();
          await armOn('t1', 1);

          expect(await share.setCategoryShown('p1', false), 1);
          expect(await share.setCategoryShown('p1', false), 0);
          expect(await share.setCategoryShown('p1', true), 0);
          expect(await share.setCategoryShown('cardio', false), 0);
        },
      );
    });

    test('showing it again brings its events back with one local reload, no '
        'read of the network', () async {
      final share = await seedPartner();
      await share.setCategoryShown('p1', false);
      counter.reset();

      await share.setCategoryShown('p1', true);

      expect(cachedIds(), {'t1', 't2', 'm2', 't3'});
      expect(CalendarCategories.partnerShown.map((c) => c.id), ['p1']);
      expect(await settings.getShareHiddenCategories(), isEmpty);
      expect(counter.matching('FROM "calendar_events"'), hasLength(1));
      expect(runs, 0);
      expect(sharedReads, 0);
      expect(reconciles, 2);
      expect(partnerRow(await share.overview(), 'p1').shown, isTrue);
    });

    test('a shared built-in hides the partner\'s half alone: my own events '
        'in it stay, and it is never one of the partner\'s shown', () async {
      final share = await seedPartner();

      await share.setCategoryShown('cardio', false);

      expect(cachedIds(), {'t1', 'm2', 't3'});
      expect(CalendarCategories.partnerShown.map((c) => c.id), ['p1']);
      final row = partnerRow(await share.overview(), 'cardio');
      expect(row.joinsMine, isTrue);
      expect(row.shown, isFalse);
      expect(row.eventCount, 1);
    });

    test('a pull that changes a hidden event keeps it out of the cache, and '
        'it comes back as it now stands', () async {
      final share = await seedPartner();
      await share.setCategoryShown('p1', false);
      // As the shared reader writes: the one writer the fences let through.
      await db.sharedRowDao.writing(
        () => db.customStatement(
          "UPDATE calendar_events SET title = 'Moved' WHERE id = 't1'",
        ),
      );

      expect(await CalendarEventService.applyMerged({'t1'}), isTrue);
      expect(cachedIds(), isNot(contains('t1')));

      await share.setCategoryShown('p1', true);
      expect(cached('t1').title, 'Moved');
    });

    test(
      'asking for what already stands writes nothing and runs no pass',
      () async {
        final share = await seedPartner();

        await share.setCategoryShown('p1', true);

        expect(reconciles, 0);
        expect(
          await db.userSettingsDao.getValue(SettingsKeys.shareHiddenCategories),
          isNull,
        );
      },
    );

    test('two switches flipped at once both hold', () async {
      final share = await seedPartner();

      await Future.wait([
        share.setCategoryShown('p1', false),
        share.setCategoryShown('cardio', false),
      ]);

      expect(await settings.getShareHiddenCategories(), {'p1', 'cardio'});
      expect(cachedIds(), {'m2', 't3'});
    });

    test('a prune of the shared read that lands during a switch\'s write '
        'neither writes over it nor is written over', () async {
      final share = await seedPartner();
      await settings.setShareHiddenCategories({'cardio'});
      // The reader's prune — cardio no longer shared — from outside the
      // switch's write, starting as that write reads the set.
      final outside = Zone.current;
      Future<void>? pruned;
      counter.onStatement = (sql, args) {
        if (pruned == null &&
            sql.startsWith('SELECT') &&
            args.contains(SettingsKeys.shareHiddenCategories)) {
          pruned = outside.run(() async {
            final now = await SettingsService.shareHiddenCategoriesOf(db);
            await SettingsService.setShareHiddenCategoriesOf(
              db,
              Set.of(now)..remove('cardio'),
            );
          });
        }
        return null;
      };

      await share.setCategoryShown('p1', false);
      counter.onStatement = null;
      await pruned;

      expect(pruned, isNotNull);
      expect(await settings.getShareHiddenCategories(), {'p1'});
    });

    test('a write the database switched under publishes nothing into the '
        'caches that now answer for another one', () async {
      final share = await seedPartner();
      // What the other database's catalogue publishes once it has loaded:
      // a category of the same id, nothing hidden.
      final catalogue = CalendarCategories.all;
      var switched = false;
      counter.onStatement = (sql, args) {
        if (!switched &&
            !sql.startsWith('SELECT') &&
            args.contains(SettingsKeys.shareHiddenCategories)) {
          switched = true;
          DatabaseLifecycle.notifyDatabaseSwitching();
          CalendarCategories.updateCache(catalogue);
          CalendarCategories.updatePartnerHidden(const {});
        }
        return null;
      };

      await share.setCategoryShown('p1', false);
      counter.onStatement = null;

      expect(switched, isTrue);
      expect(
        await SettingsService.shareHiddenCategoriesOf(db),
        {'p1'},
        reason: 'stored in the database it wrote',
      );
      expect(CalendarCategories.partnerShown.map((c) => c.id), ['p1']);
      expect(reconciles, 0);
    });

    test('a hidden event of theirs is refused like any of theirs, though '
        'the cache no longer holds it — a built-in\'s too', () async {
      final share = await seedPartner();
      await share.setHiddenCategories({'p1', 'cardio'});
      expect(cachedIds(), {'m2', 't3'});

      for (final id in ['t1', 't2']) {
        await expectLater(
          events.deleteById(id),
          throwsA(isA<SharedRowException>()),
          reason: id,
        );
        await expectLater(
          events.upsert(
            CalendarEvent(
              id: id,
              title: 'Mine now',
              categoryId: 'general',
              startDate: day,
            ),
          ),
          throwsA(isA<SharedRowException>()),
          reason: id,
        );
        expect(await stored(id), isTrue);
      }
      expect(cachedIds(), {'m2', 't3'});
    });

    group('what a load costs', () {
      int hiddenReads() => [
        for (final statement in counter.captured)
          if (statement.args.contains(SettingsKeys.shareHiddenCategories))
            statement,
      ].length;

      test('an account that never paired reads nothing new', () async {
        await open();
        await event('mine');
        await settings.setShareHiddenCategories({'general'});
        counter.reset();

        await events.reload();
        await categories.reload();

        expect(hiddenReads(), 0);
        expect(cachedIds(), {'mine'});
      });

      test('a paired one reads the hidden set once per load, and once per '
          'catalogue load while it holds one of the partner\'s', () async {
        await seedPartner();

        counter.reset();
        await events.reload();
        expect(hiddenReads(), 1);

        counter.reset();
        await categories.reload();
        expect(hiddenReads(), 1);

        await db.sharedRowDao.writing(
          () => db.customStatement(
            "DELETE FROM calendar_categories WHERE id = 'p1'",
          ),
        );
        counter.reset();
        await categories.reload();
        expect(hiddenReads(), 0);
      });

      /// What `SharedRowDao.isShared` asks of the events.
      int sharedAsks() => counter
          .matching('SELECT EXISTS(SELECT 1 FROM calendar_events')
          .length;

      Future<void> writeAndDeleteUncached() async {
        await events.upsert(
          CalendarEvent(
            id: 'n1',
            title: 'n1',
            categoryId: 'general',
            startDate: day,
          ),
        );
        await events.deleteById('n1');
        await events.deleteById('never-held');
      }

      test('an event the cache does not hold costs the guard no statement '
          'while nothing is hidden: an account that never paired', () async {
        await open();
        await event('mine');
        counter.reset();

        await writeAndDeleteUncached();

        expect(sharedAsks(), 0);
      });

      test(
        'nor one that did, nothing hidden — or hidden and shown again',
        () async {
          final share = await seedPartner();
          counter.reset();
          await writeAndDeleteUncached();
          expect(sharedAsks(), 0);

          await share.setCategoryShown('p1', false);
          await share.setCategoryShown('p1', true);
          counter.reset();
          await writeAndDeleteUncached();
          expect(sharedAsks(), 0);
        },
      );

      test('while one is hidden, one keyed read per id the cache does not '
          'hold', () async {
        final share = await seedPartner();
        await share.setCategoryShown('p1', false);
        counter.reset();

        await events.deleteById('never-held');
        await events.deleteById('m2');

        expect(sharedAsks(), 1);
      });
    });
  });

  test('the fake replays its current value to every new listener, as the '
      'service does', () async {
    final fake = FakeShareService(availability: const ShareReady(audience));

    expect(await fake.changes.first, const ShareReady(audience));
    fake.emit(const ShareNotPaired());
    expect(await fake.changes.first, const ShareNotPaired());
  });

  group('a mark of another pair is never a share (S7: "we un-pair and pair '
      'again — nothing is carried over"; device leg 2, R4)', () {
    late FakePairingGateway gateway;
    late ShareService share;
    late String folder;
    late String category;

    /// The server names a pair of mine with [partner], and the service
    /// adopts it by its own path — a reconcile, as at launch and after a
    /// code is redeemed.
    Future<String> adopt([String partner = 'maria-uid']) async {
      final pair = gateway.seedPair(['me', partner]);
      await pairing.load();
      expect(pairing.status.pairId, pair.pairId);
      return pair.pairId;
    }

    /// A folder, an event and a category marked under [pairId], and the
    /// services holding them told — what a share act leaves.
    Future<void> shareAll(String pairId) async {
      await db.folderDao.setSharedPair(folder, pairId);
      await db.calendarEventDao.setSharedPair('e1', pairId);
      await db.calendarCategoryDao.setSharedPair(category, pairId);
      await CategoryService.refreshShareMarks();
      await CalendarEventService.refreshShareMarks();
      // Sent, as on a phone that synced since: what stands queued below is
      // the adoption's own.
      await db.delete(db.syncOutbox).go();
    }

    bool sharedByMe() => CalendarCategories.all
        .firstWhere((candidate) => candidate.id == category)
        .sharedByMe;

    setUp(() async {
      gateway = FakePairingGateway();
      addTearDown(gateway.dispose);
      PairingService.onMarksOfOtherPairsCleared =
          ShareService.afterMarksClearedElsewhere;
      addTearDown(() => PairingService.onMarksOfOtherPairsCleared = null);
      share = await open(gateway: gateway);
      folder = (await db.folderDao.createFolder(name: 'Training')).id;
      category = await custom('Trips');
      await event('e1');
    });

    test('another pair adopted, with no sync run: every mark of the ended '
        'pair is gone and its rows are queued to be sent private; the '
        'census, the event, the category and the Sharing page\'s lists say '
        'nothing is shared — at once, and offline', () async {
      final first = await adopt();
      await shareAll(first);
      expect(cached('e1').markedShared, isTrue);
      expect(sharedByMe(), isTrue);
      expect((await db.folderDao.shareCensus()).outermost, isNotEmpty);
      expect((await share.overview(withCounts: true)).folders, hasLength(1));

      await pairing.unpair();
      foldersChanged = 0;
      final second = await adopt();
      expect(second, isNot(first));

      expect(await marks(), isEmpty);
      expect(await queued(), {
        'folders/$folder',
        'calendar_events/e1',
        'calendar_categories/$category',
      });
      expect((await db.folderDao.shareCensus()).outermost, isEmpty);
      expect(cached('e1').markedShared, isFalse);
      expect(sharedByMe(), isFalse);
      final overview = await share.overview(withCounts: true);
      expect(overview.folders, isEmpty);
      expect(overview.folderCount, 0);
      expect(overview.events, isEmpty);
      expect(overview.categories, isEmpty);
      expect(foldersChanged, greaterThan(0), reason: 'the folder cache told');
    });

    test('with no share surface opened in the session the calendar\'s own '
        'caches are told all the same: they hold their flags without this '
        'service', () async {
      final first = await adopt();
      await shareAll(first);
      await pairing.unpair();
      // The share service is per database and opens on a share surface's
      // first ask: here none has asked.
      ShareService.reset();

      await adopt();

      expect(await marks(), isEmpty);
      expect(cached('e1').markedShared, isFalse);
      expect(sharedByMe(), isFalse);
    });

    test('the same pair adopted again keeps its marks: a reconcile at '
        'launch, and the pair lost locally for a moment and found under '
        'the same id', () async {
      final pair = await adopt();
      await shareAll(pair);
      final marked = await marks();
      expect(marked, hasLength(3));

      await pairing.load();
      expect(await marks(), marked);

      // The server could not be reached and answered "no pair" once.
      final kept = Map.of(gateway.pairs);
      gateway.pairs.clear();
      await pairing.load();
      expect(pairing.status.pairId, isNull);
      gateway.pairs.addAll(kept);
      await pairing.load();

      expect(pairing.status.pairId, pair);
      expect(await marks(), marked);
      expect(await queued(), isEmpty);
    });

    test(
      'an unpair alone clears nothing by this rule: the marks are the '
      'shared reader\'s to clear when the server says there is no pair',
      () async {
        final pair = await adopt();
        await shareAll(pair);

        await pairing.unpair();

        expect(await marks(), hasLength(3));
        expect(await queued(), isEmpty);
      },
    );

    test('what an adoption pays: with no mark anywhere one statement asks '
        'so and nothing is written of it; the same pair again asks '
        'nothing', () async {
      Iterable<String> ofMarks() => counter.statements.where(
        (statement) => statement.contains('shared_pair'),
      );

      counter.reset();
      await adopt();
      expect(ofMarks(), hasLength(1));
      expect(ofMarks().single.trimLeft().toUpperCase(), startsWith('SELECT'));

      counter.reset();
      await pairing.load();
      expect(ofMarks(), isEmpty);
    });
  });
}
