import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';
import 'package:anta/database/migrations/database_migrations.dart';
import 'package:anta/database/migrations/database_schema.dart';

import 'support/db_test_support.dart';

/// v58 → v59: `calendar_checks`, a brand-new table, so a v58 database is a
/// fresh one without it. The step holds that table and nothing else: a v58
/// database's other rows, its outbox and its indexes come through untouched,
/// a re-run keeps the checks it finds, and the frozen DDL is the table
/// `createAll` makes, column for column and constraint for constraint.
void main() {
  late AppDatabase db;

  setUp(() async => db = await openTestDatabase());
  tearDown(() async => db.close());

  Future<List<String>> columnShape(String table) async {
    final rows = await db.customSelect('PRAGMA table_info($table)').get();
    return [
      for (final row in rows)
        [
          row.read<String>('name'),
          row.read<String>('type'),
          row.read<int>('notnull'),
          row.readNullable<String>('dflt_value') ?? '-',
          row.read<int>('pk'),
        ].join('|'),
    ];
  }

  Future<void> runV59() {
    return DatabaseMigrations(db).runMigrations(
      db.createMigrator(),
      DatabaseSchema.v58VocabularyByNameOnly,
      DatabaseSchema.v59CalendarChecks,
    );
  }

  Future<int> userVersion() async {
    final row = await db.customSelect('PRAGMA user_version').getSingle();
    return row.read<int>('user_version');
  }

  Future<int> outboxCount() async {
    final row = await db
        .customSelect('SELECT COUNT(*) AS n FROM sync_outbox')
        .getSingle();
    return row.read<int>('n');
  }

  CalendarChecksCompanion check(String id) => CalendarChecksCompanion(
    id: Value(id),
    name: const Value('Cardio'),
    payload: const Value('{"v":1}'),
    notifies: const Value(true),
  );

  test('the schema is at v59 or past it and the sync wire stays at 48', () {
    expect(
      DatabaseSchema.currentVersion,
      greaterThanOrEqualTo(DatabaseSchema.v59CalendarChecks),
    );
    expect(DatabaseSchema.syncSchemaVersion, 48);
  });

  test('a fresh install has the table, empty', () async {
    expect(await tableNames(db), contains('calendar_checks'));
    expect(await db.calendarCheckDao.getAll(), isEmpty);
  });

  test('a v58 database that holds data upgrades with the table, and nothing '
      'else moves', () async {
    final folder = await db.folderDao.createFolder(name: 'Kept');
    await db.eventDigestDao.upsertDigest(
      const EventDigestsCompanion(
        id: Value('d1'),
        payload: Value('{"cadence":"monthly"}'),
      ),
    );
    await db.customStatement('DROP TABLE calendar_checks');
    await db.customStatement(
      'PRAGMA user_version = ${DatabaseSchema.v58VocabularyByNameOnly}',
    );
    final indexes = await indexNames(db);
    final queued = await outboxCount();

    await runV59();

    expect(await tableNames(db), contains('calendar_checks'));
    expect(await userVersion(), DatabaseSchema.v59CalendarChecks);
    expect(await indexNames(db), indexes, reason: 'the step adds no index');
    expect(await outboxCount(), queued, reason: 'nothing is queued');
    expect((await db.folderDao.getFolderById(folder.id))?.name, 'Kept');
    expect(await db.eventDigestDao.getAll(), hasLength(1));
  });

  test('a re-run of the step keeps the checks it finds', () async {
    await db.customStatement('DROP TABLE calendar_checks');
    await runV59();
    await db.calendarCheckDao.upsertCheck(check('c1'));

    await runV59();

    final rows = await db.calendarCheckDao.getAll();
    expect(rows.single.id, 'c1');
    expect(rows.single.notifies, isTrue);
  });

  test('the migrated table is column for column the created one', () async {
    final created = await columnShape('calendar_checks');

    await db.customStatement('DROP TABLE calendar_checks');
    await runV59();

    expect(await columnShape('calendar_checks'), created);
    expect(
      created.map((c) => c.split('|').first),
      containsAllInOrder(['enabled', 'notifies', 'sort_order']),
      reason: 'notifies sits right after enabled',
    );
  });

  Future<String> createSql() async {
    final row = await db
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE type = 'table' "
          "AND name = 'calendar_checks'",
        )
        .getSingle();
    return row.read<String>('sql');
  }

  /// The statement SQLite keeps, its quoting and whitespace aside.
  String normalised(String sql) => sql
      .replaceAll('"', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAllMapped(RegExp(r' ?([(),]) ?'), (m) => m[1]!)
      .trim();

  test('the migrated table is the created one, constraints included', () async {
    final created = await createSql();

    await db.customStatement('DROP TABLE calendar_checks');
    await runV59();

    expect(normalised(await createSql()), normalised(created));
  });

  for (final column in ['enabled', 'notifies', 'is_deleted']) {
    for (final migrated in [false, true]) {
      test('a $column of 2 is refused on a '
          '${migrated ? 'migrated' : 'fresh'} table', () async {
        if (migrated) {
          await db.customStatement('DROP TABLE calendar_checks');
          await runV59();
        }

        await expectLater(
          db.customStatement(
            'INSERT INTO calendar_checks '
            '(id, payload, created_at, updated_at, hlc_timestamp, device_id, '
            '$column) '
            "VALUES ('c1', '{}', 0, 0, 'h', 'd', 2)",
          ),
          throwsA(anything),
        );
      });
    }
  }

  test(
    'a raw insert that omits the defaults relies on the frozen DDL',
    () async {
      await db.customStatement('DROP TABLE calendar_checks');
      await runV59();

      await db.customStatement(
        'INSERT INTO calendar_checks '
        '(id, payload, created_at, updated_at, hlc_timestamp, device_id) '
        "VALUES ('c1', '{}', 0, 0, 'h', 'd')",
      );

      final row =
          (await db.customSelect('SELECT * FROM calendar_checks').get()).single;
      expect(row.read<String>('name'), '');
      expect(row.read<int>('enabled'), 1);
      expect(row.read<int>('notifies'), 0);
      expect(row.read<int>('sort_order'), 0);
      expect(row.read<int>('version'), 1);
      expect(row.read<int>('is_deleted'), 0);
      expect(row.readNullable<String>('owner_id'), isNull);
    },
  );
}
