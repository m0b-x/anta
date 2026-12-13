import 'dart:io';

import 'package:drift/drift.dart';
import 'package:drift/native.dart';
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

  Future<Map<String, (String, String, int)>> queuedChecks([
    AppDatabase? on,
  ]) async {
    final rows = await (on ?? db)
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

  Future<List<int>> republished([AppDatabase? on]) async => [
    for (final row
        in await (on ?? db)
            .customSelect(
              'SELECT republish FROM sync_outbox '
              "WHERE table_name = 'calendar_checks'",
            )
            .get())
      row.read<int>('republish'),
  ];

  Future<List<Map<String, Object?>>> checkRows([AppDatabase? on]) async => [
    for (final row
        in await (on ?? db)
            .customSelect('SELECT * FROM calendar_checks ORDER BY id')
            .get())
      row.data,
  ];

  int nowSeconds() => DateTime.now().millisecondsSinceEpoch ~/ 1000;

  CalendarChecksCompanion check(String id) => CalendarChecksCompanion(
    id: Value(id),
    name: Value('Check $id'),
    payload: const Value('{"v":1}'),
    notifies: const Value(true),
  );

  /// A v59 database: a live, a paused and a deleted check, written while
  /// their writes queued nothing, beside a digest's entry that is queued.
  Future<void> seedV59([AppDatabase? on]) async {
    final target = on ?? db;
    final dao = target.calendarCheckDao;
    await dao.upsertCheck(check('live'));
    await dao.upsertCheck(check('paused'));
    await dao.rewriteLive(
      'paused',
      (_) => (
        write: const CalendarChecksCompanion(enabled: Value(false)),
        answer: null,
      ),
    );
    await dao.upsertCheck(check('deleted'));
    await dao.softDeleteById('deleted');
    await target.eventDigestDao.upsertDigest(
      const EventDigestsCompanion(id: Value('d1'), payload: Value('{}')),
    );
    await target.customStatement(
      "DELETE FROM sync_outbox WHERE table_name = 'calendar_checks'",
    );
    await target.customStatement(
      'PRAGMA user_version = ${DatabaseSchema.v59CalendarChecks}',
    );
  }

  test('the schema is at v60 or past it and the sync wire stays at 48', () {
    expect(
      DatabaseSchema.currentVersion,
      greaterThanOrEqualTo(DatabaseSchema.v60CalendarChecksSync),
    );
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

    final before = nowSeconds();
    await runV60();
    final after = nowSeconds();

    expect(await userVersion(), DatabaseSchema.v60CalendarChecksSync);
    final queued = await queuedChecks();
    // v49's shape: unix seconds, and nothing yet to republish.
    for (final (_, _, enqueuedAt) in queued.values) {
      expect(enqueuedAt, inInclusiveRange(before, after));
    }
    expect(await republished(), [0, 0, 0]);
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

  group('upgraded by opening', () {
    late Directory tempDir;
    late File file;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('anta_checks_v60');
      file = File('${tempDir.path}/checks.sqlite');
    });
    tearDown(() async => tempDir.delete(recursive: true));

    test('a database stored at v59 opens at the current version with its '
        'checks queued', () async {
      final stored = AppDatabase.forTesting(NativeDatabase(file));
      await seedV59(stored);
      final rows = await checkRows(stored);
      await stored.close();

      final before = nowSeconds();
      final opened = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(opened.close);
      final version = await opened
          .customSelect('PRAGMA user_version')
          .getSingle();
      final after = nowSeconds();

      expect(version.read<int>('user_version'), DatabaseSchema.currentVersion);
      final queued = await queuedChecks(opened);
      expect(
        {
          for (final MapEntry(:key, :value) in queued.entries)
            key: (value.$1, value.$2),
        },
        {
          for (final row in rows)
            row['id']! as String: (
              row['hlc_timestamp']! as String,
              row['id'] == 'deleted' ? 'tombstone' : 'upsert',
            ),
        },
      );
      for (final (_, _, enqueuedAt) in queued.values) {
        expect(enqueuedAt, inInclusiveRange(before, after));
      }
      expect(await republished(opened), [0, 0, 0]);
      expect(await checkRows(opened), rows, reason: 'no row is written');
    });

    test('a database stored at v58 jumps past v60: the table is made and '
        'nothing is queued for it', () async {
      final stored = AppDatabase.forTesting(NativeDatabase(file));
      await stored.eventDigestDao.upsertDigest(
        const EventDigestsCompanion(id: Value('d1'), payload: Value('{}')),
      );
      // A v58 database has no checks table.
      await stored.customStatement('DROP TABLE calendar_checks');
      await stored.customStatement(
        'PRAGMA user_version = ${DatabaseSchema.v58VocabularyByNameOnly}',
      );
      await stored.close();

      final opened = AppDatabase.forTesting(NativeDatabase(file));
      addTearDown(opened.close);
      final version = await opened
          .customSelect('PRAGMA user_version')
          .getSingle();

      expect(version.read<int>('user_version'), DatabaseSchema.currentVersion);
      expect(await checkRows(opened), isEmpty);
      expect(await queuedChecks(opened), isEmpty);
      final digest = await opened
          .customSelect(
            'SELECT COUNT(*) AS n FROM sync_outbox '
            "WHERE table_name = 'event_digests'",
          )
          .getSingle();
      expect(digest.read<int>('n'), 1, reason: 'other entries stay');
      // The checks' writes queue from the first one on.
      await opened.calendarCheckDao.upsertCheck(check('new'));
      expect((await queuedChecks(opened)).keys, ['new']);
    });
  });
}
