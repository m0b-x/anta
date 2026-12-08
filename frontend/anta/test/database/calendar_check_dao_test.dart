import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';

import 'support/db_test_support.dart';

/// `CalendarCheckDao`, `EventDigestDao` member for member, the outbox
/// included since v60 (`docs/calendar-checks-roadmap.md` §4.12): every write
/// that changes a row queues it, and a refused or unchanged one queues
/// nothing.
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

  /// The store's pause or resume: the `enabled` column alone through
  /// `rewriteLive`, asked whatever the row holds, so what refuses a row gone
  /// or deleted, or a value already stored, is the DAO.
  Future<void> writeEnabled(String id, bool enabled) =>
      db.calendarCheckDao.rewriteLive(
        id,
        (_) => (
          write: CalendarChecksCompanion(enabled: Value(enabled)),
          answer: null,
        ),
      );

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

  test('rewriteLive writes what its decision names alone, and never a row '
      'gone or deleted', () async {
    await db.calendarCheckDao.upsertCheck(
      check('c1', payload: '{"v":7,"future":true}', notifies: true),
    );
    final before = await row('c1');

    await writeEnabled('c1', false);

    final after = await row('c1');
    expect(after.enabled, isFalse);
    expect(after.version, 2);
    expect(after.payload, before.payload);
    expect(after.name, before.name);
    expect(after.notifies, isTrue);
    expect(after.sortOrder, before.sortOrder);
    expect(after.createdAt, before.createdAt);

    await writeEnabled('c1', false);
    expect((await row('c1')).version, 2, reason: 'the same value is a no-op');

    await db.calendarCheckDao.softDeleteById('c1');
    await writeEnabled('c1', true);
    final tombstone = await row('c1');
    expect(tombstone.enabled, isFalse, reason: 'a tombstone stays');
    expect(tombstone.isDeleted, isTrue);
    await writeEnabled('missing', true);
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

      await writeEnabled('loud', false);
      expect(await dao.hasNotifying(), isFalse);

      await writeEnabled('paused', true);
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

  /// The `calendar_checks` entry under [id]: its stamp and op, or null.
  Future<(String, String)?> entry(String id) async {
    final row = await db
        .customSelect(
          'SELECT hlc, op FROM sync_outbox '
          "WHERE table_name = 'calendar_checks' AND row_key = ?",
          variables: [Variable<String>(id)],
        )
        .getSingleOrNull();
    return row == null
        ? null
        : (row.read<String>('hlc'), row.read<String>('op'));
  }

  group('each write queues its row at the stamp it stored', () {
    test('an insert and an edit queue an upsert', () async {
      await db.calendarCheckDao.upsertCheck(check('c1'));
      expect(await entry('c1'), ((await row('c1')).hlcTimestamp, 'upsert'));

      await db.calendarCheckDao.upsertCheck(check('c1', name: 'Edited'));
      expect(await entry('c1'), ((await row('c1')).hlcTimestamp, 'upsert'));
      expect(await queued('calendar_checks'), 1, reason: 'one entry per row');
    });

    test('a pause queues an upsert', () async {
      await db.calendarCheckDao.upsertCheck(check('c1'));

      await writeEnabled('c1', false);

      expect(await entry('c1'), ((await row('c1')).hlcTimestamp, 'upsert'));
    });

    test('a delete queues a tombstone, and a resurrection an upsert', () async {
      await db.calendarCheckDao.upsertCheck(check('c1'));

      await db.calendarCheckDao.softDeleteById('c1');
      expect(await entry('c1'), ((await row('c1')).hlcTimestamp, 'tombstone'));

      await db.calendarCheckDao.upsertCheck(check('c1'));
      expect(await entry('c1'), ((await row('c1')).hlcTimestamp, 'upsert'));
    });

    test('an import queues every row it stored', () async {
      await db.calendarCheckDao.importAll([
        for (final id in ['i1', 'i2'])
          check(id).copyWith(
            createdAt: Value(DateTime(2026)),
            updatedAt: Value(DateTime(2026)),
          ),
      ]);

      expect(await entry('i1'), ((await row('i1')).hlcTimestamp, 'upsert'));
      expect(await entry('i2'), ((await row('i2')).hlcTimestamp, 'upsert'));
    });
  });

  test('a refused or unchanged write queues nothing, nor does a restore\'s '
      'wipe', () async {
    final dao = db.calendarCheckDao;
    await dao.upsertCheck(check('c1'));
    await dao.upsertCheck(check('gone'));
    await dao.softDeleteById('gone');
    await db.customStatement('DELETE FROM sync_outbox');

    await dao.upsertCheck(check('c1'));
    await writeEnabled('c1', true);
    await writeEnabled('missing', false);
    await dao.softDeleteById('missing');
    await dao.softDeleteById('gone');
    await writeEnabled('gone', false);
    // The restore that calls it clears the outbox and writes the floor
    // itself; the wipe is the digests' twin and queues no tombstone.
    await dao.deleteAll();

    expect(await allRows(), isEmpty);
    expect(await queued('calendar_checks'), 0);
  });
}
