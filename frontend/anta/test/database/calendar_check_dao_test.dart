import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';

import 'support/db_test_support.dart';

/// `CalendarCheckDao`, `EventDigestDao` member for member with one
/// difference that is the point of this slice: every write stamps and none
/// queues (`docs/calendar-checks-roadmap.md` W), so `sync_outbox` never holds
/// a `calendar_checks` row whatever the DAO does.
void main() {
  late AppDatabase db;

  setUp(() async => db = await openTestDatabase());
  tearDown(() async => db.close());

  CalendarChecksCompanion check(
    String id, {
    String name = 'Cardio',
    String payload = '{"v":1}',
    bool enabled = true,
    bool notifies = false,
    int sortOrder = 0,
  }) => CalendarChecksCompanion(
    id: Value(id),
    name: Value(name),
    payload: Value(payload),
    enabled: Value(enabled),
    notifies: Value(notifies),
    sortOrder: Value(sortOrder),
  );

  Future<CalendarCheckRow> row(String id) =>
      (db.select(db.calendarChecks)..where((t) => t.id.equals(id))).getSingle();

  Future<List<CalendarCheckRow>> allRows() =>
      db.select(db.calendarChecks).get();

  Future<int> queued(String table) async {
    final row = await db
        .customSelect(
          'SELECT COUNT(*) AS n FROM sync_outbox WHERE table_name = ?',
          variables: [Variable<String>(table)],
        )
        .getSingle();
    return row.read<int>('n');
  }

  test('an insert stamps the row at version 1', () async {
    await db.calendarCheckDao.upsertCheck(check('c1', notifies: true));

    final stored = await row('c1');
    expect(stored.version, 1);
    expect(stored.isDeleted, isFalse);
    expect(stored.notifies, isTrue);
    expect(stored.hlcTimestamp, isNotEmpty);
    expect(stored.deviceId, db.deviceId);
    expect(stored.ownerId, isNull);
  });

  test('an unchanged save writes nothing and bumps no version', () async {
    await db.calendarCheckDao.upsertCheck(check('c1'));
    final before = await row('c1');

    await db.calendarCheckDao.upsertCheck(check('c1'));

    final after = await row('c1');
    expect(after.version, 1);
    expect(after.hlcTimestamp, before.hlcTimestamp);
    expect(after.updatedAt, before.updatedAt);
  });

  test(
    'an edit bumps the version, moves the stamp and keeps created_at',
    () async {
      await db.calendarCheckDao.upsertCheck(
        check('c1').copyWith(createdAt: Value(DateTime(2026, 1, 2))),
      );
      final before = await row('c1');

      await db.calendarCheckDao.upsertCheck(
        check(
          'c1',
          name: 'Running',
          notifies: true,
        ).copyWith(createdAt: Value(DateTime(2030))),
      );

      final after = await row('c1');
      expect(after.version, 2);
      expect(after.name, 'Running');
      expect(after.notifies, isTrue);
      expect(after.hlcTimestamp.compareTo(before.hlcTimestamp), greaterThan(0));
      expect(after.createdAt, before.createdAt);
    },
  );

  test(
    'a delete tombstones, and a save resurrects rather than duplicates',
    () async {
      await db.calendarCheckDao.upsertCheck(check('c1'));

      await db.calendarCheckDao.softDeleteById('c1');
      final tombstone = await row('c1');
      expect(tombstone.isDeleted, isTrue);
      expect(tombstone.deletedAt, isNotNull);
      expect(tombstone.version, 2);
      expect(await db.calendarCheckDao.getAll(), isEmpty);

      await db.calendarCheckDao.softDeleteById('c1');
      expect(
        (await row('c1')).version,
        2,
        reason: 'a second delete is a no-op',
      );

      await db.calendarCheckDao.upsertCheck(check('c1'));
      final back = await row('c1');
      expect(back.isDeleted, isFalse);
      expect(back.deletedAt, isNull);
      expect(back.version, 3);
      expect(await allRows(), hasLength(1));
    },
  );

  test('setEnabled writes the enabled column alone', () async {
    await db.calendarCheckDao.upsertCheck(
      check('c1', payload: '{"v":7,"future":true}', notifies: true),
    );
    final before = await row('c1');

    await db.calendarCheckDao.setEnabled('c1', false);

    final after = await row('c1');
    expect(after.enabled, isFalse);
    expect(after.version, 2);
    expect(after.payload, before.payload);
    expect(after.name, before.name);
    expect(after.notifies, isTrue);
    expect(after.sortOrder, before.sortOrder);
    expect(after.createdAt, before.createdAt);

    await db.calendarCheckDao.setEnabled('c1', false);
    expect((await row('c1')).version, 2, reason: 'the same value is a no-op');

    await db.calendarCheckDao.softDeleteById('c1');
    await db.calendarCheckDao.setEnabled('c1', true);
    expect((await row('c1')).enabled, isFalse, reason: 'a tombstone stays');
    await db.calendarCheckDao.setEnabled('missing', true);
    expect(await allRows(), hasLength(1));
  });

  test(
    'hasNotifying answers for a live, enabled, notifying row only',
    () async {
      final dao = db.calendarCheckDao;
      expect(await dao.hasNotifying(), isFalse);

      await dao.upsertCheck(check('quiet'));
      expect(await dao.hasNotifying(), isFalse);

      await dao.upsertCheck(check('paused', enabled: false, notifies: true));
      expect(await dao.hasNotifying(), isFalse);

      await dao.upsertCheck(check('gone', notifies: true));
      await dao.softDeleteById('gone');
      expect(await dao.hasNotifying(), isFalse);

      await dao.upsertCheck(check('loud', notifies: true));
      expect(await dao.hasNotifying(), isTrue);

      await dao.setEnabled('loud', false);
      expect(await dao.hasNotifying(), isFalse);

      await dao.setEnabled('paused', true);
      expect(await dao.hasNotifying(), isTrue);
    },
  );

  test('nextSortOrder counts tombstones', () async {
    expect(await db.calendarCheckDao.nextSortOrder(), 0);
    await db.calendarCheckDao.upsertCheck(check('c1', sortOrder: 4));
    await db.calendarCheckDao.softDeleteById('c1');

    expect(await db.calendarCheckDao.nextSortOrder(), 5);
  });

  test('getAll lists live rows by order, then id', () async {
    await db.calendarCheckDao.upsertCheck(check('b', sortOrder: 1));
    await db.calendarCheckDao.upsertCheck(check('a', sortOrder: 1));
    await db.calendarCheckDao.upsertCheck(check('z', sortOrder: 0));

    expect(
      [for (final r in await db.calendarCheckDao.getAll()) r.id],
      ['z', 'a', 'b'],
    );
  });

  test('importAll keeps the audit fields and stamps identity fresh; deleteAll '
      'wipes tombstones too', () async {
    await db.calendarCheckDao.upsertCheck(check('old'));
    await db.calendarCheckDao.softDeleteById('old');
    await db.calendarCheckDao.deleteAll();
    expect(await allRows(), isEmpty);

    final created = DateTime(2025, 3, 4, 5, 6, 7);
    await db.calendarCheckDao.importAll([
      check('i1', sortOrder: 3, notifies: true).copyWith(
        createdAt: Value(created),
        updatedAt: Value(created),
        ownerId: const Value('owner'),
      ),
    ]);

    final imported = await row('i1');
    expect(imported.createdAt, created);
    expect(imported.updatedAt, created);
    expect(imported.sortOrder, 3);
    expect(imported.notifies, isTrue);
    expect(imported.ownerId, 'owner');
    expect(imported.version, 1);
    expect(imported.hlcTimestamp, isNotEmpty);
  });

  Future<int> queuedInAll() async {
    final row = await db
        .customSelect('SELECT COUNT(*) AS n FROM sync_outbox')
        .getSingle();
    return row.read<int>('n');
  }

  test('no write of a check reaches sync_outbox', () async {
    final dao = db.calendarCheckDao;
    final before = await queuedInAll();
    await dao.upsertCheck(check('c1'));
    await dao.upsertCheck(check('c1', name: 'Edited'));
    await dao.setEnabled('c1', false);
    await dao.softDeleteById('c1');
    await dao.upsertCheck(check('c1'));
    await dao.importAll([
      check('i1').copyWith(
        createdAt: Value(DateTime(2026)),
        updatedAt: Value(DateTime(2026)),
      ),
    ]);
    await dao.deleteAll();

    expect(await queued('calendar_checks'), 0);
    expect(
      await queuedInAll(),
      before,
      reason: 'no entry under any other name either',
    );
    // The query is not vacuous: the digests' twin write is queued under it.
    await db.eventDigestDao.upsertDigest(
      const EventDigestsCompanion(id: Value('d1'), payload: Value('{}')),
    );
    expect(await queued('event_digests'), 1);
  });
}
