import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';
import 'package:anta/database/migrations/database_migrations.dart';
import 'package:anta/database/migrations/database_schema.dart';

import 'support/db_test_support.dart';

/// v59 → v60: `calendar_checks` joins the sync. A v59 database stamped its
/// checks and queued none, so the step queues each stored row at its own
/// stamp — a tombstone for a deleted one — once, and changes no row.
void main() {
  late AppDatabase db;

  setUp(() async => db = await openTestDatabase());
  tearDown(() async => db.close());

  Future<void> runV60() {
    return DatabaseMigrations(db).runMigrations(
      db.createMigrator(),
      DatabaseSchema.v59CalendarChecks,
      DatabaseSchema.v60CalendarChecksSync,
    );
  }

  Future<int> userVersion() async {
    final row = await db.customSelect('PRAGMA user_version').getSingle();
    return row.read<int>('user_version');
  }

  Future<Map<String, (String, String, int)>> queuedChecks() async {
    final rows = await db
        .customSelect(
          'SELECT row_key, hlc, op, enqueued_at FROM sync_outbox '
          "WHERE table_name = 'calendar_checks'",
        )
        .get();
    return {
      for (final row in rows)
        row.read<String>('row_key'): (
          row.read<String>('hlc'),
          row.read<String>('op'),
          row.read<int>('enqueued_at'),
        ),
    };
  }

  Future<List<Map<String, Object?>>> checkRows() async => [
    for (final row
        in await db
            .customSelect('SELECT * FROM calendar_checks ORDER BY id')
            .get())
      row.data,
  ];

  CalendarChecksCompanion check(String id) => CalendarChecksCompanion(
    id: Value(id),
    name: Value('Check $id'),
    payload: const Value('{"v":1}'),
    notifies: const Value(true),
  );

  /// A v59 database: a live, a paused and a deleted check, written while
  /// their writes queued nothing, beside a digest's entry that is queued.
  Future<void> seedV59() async {
    final dao = db.calendarCheckDao;
    await dao.upsertCheck(check('live'));
    await dao.upsertCheck(check('paused'));
    await dao.setEnabled('paused', false);
    await dao.upsertCheck(check('deleted'));
    await dao.softDeleteById('deleted');
    await db.eventDigestDao.upsertDigest(
      const EventDigestsCompanion(id: Value('d1'), payload: Value('{}')),
    );
    await db.customStatement(
      "DELETE FROM sync_outbox WHERE table_name = 'calendar_checks'",
    );
    await db.customStatement(
      'PRAGMA user_version = ${DatabaseSchema.v59CalendarChecks}',
    );
  }

  test('the schema is at v60 and the sync wire stays at 48', () {
    expect(DatabaseSchema.currentVersion, DatabaseSchema.v60CalendarChecksSync);
    expect(DatabaseSchema.syncSchemaVersion, 48);
  });

  test('every stored check is queued at its own stamp, a deleted one as a '
      'tombstone, and no row changes', () async {
    await seedV59();
    final rows = await checkRows();
    final stamps = {
      for (final row in rows)
        row['id']! as String: row['hlc_timestamp']! as String,
    };

    await runV60();

    expect(await userVersion(), DatabaseSchema.v60CalendarChecksSync);
    final queued = await queuedChecks();
    expect(
      {
        for (final MapEntry(:key, :value) in queued.entries)
          key: (value.$1, value.$2),
      },
      {
        'live': (stamps['live'], 'upsert'),
        'paused': (stamps['paused'], 'upsert'),
        'deleted': (stamps['deleted'], 'tombstone'),
      },
    );
    expect(await checkRows(), rows, reason: 'no row is written');
    final digest = await db
        .customSelect(
          "SELECT COUNT(*) AS n FROM sync_outbox WHERE table_name = 'event_digests'",
        )
        .getSingle();
    expect(digest.read<int>('n'), 1, reason: 'other entries stay');
  });

  test('a second run queues nothing again', () async {
    await seedV59();
    await runV60();
    final first = await queuedChecks();

    await runV60();

    expect(await queuedChecks(), first);
  });
}
