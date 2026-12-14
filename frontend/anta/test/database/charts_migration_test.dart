import 'package:drift/drift.dart' hide isNull;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';
import 'package:anta/database/migrations/database_migrations.dart';
import 'package:anta/database/migrations/database_schema.dart';

import 'support/db_test_support.dart';

/// v60 → v61: `charts`, a brand-new table, so a v60 database is a fresh one
/// without it. The step holds that table and nothing else: a v60 database's
/// other rows, its outbox and its indexes come through untouched, a re-run
/// keeps the charts it finds, and the frozen DDL is the table `createAll`
/// makes, column for column and constraint for constraint.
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

  Future<void> runV61() {
    return DatabaseMigrations(db).runMigrations(
      db.createMigrator(),
      DatabaseSchema.v60CalendarChecksSync,
      DatabaseSchema.v61Charts,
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

  ChartsCompanion chart(String id) => ChartsCompanion(
    id: Value(id),
    name: const Value('Weight'),
    payload: const Value('{"v":1}'),
  );

  test('the schema is at v61 or past it and the sync wire stays at 48', () {
    expect(
      DatabaseSchema.currentVersion,
      greaterThanOrEqualTo(DatabaseSchema.v61Charts),
    );
    expect(DatabaseSchema.syncSchemaVersion, 48);
  });

  test('a fresh install has the table, empty', () async {
    expect(await tableNames(db), contains('charts'));
    expect(await db.chartDao.getAll(), isEmpty);
  });

  test('a v60 database that holds data upgrades with the table, and nothing '
      'else moves', () async {
    final folder = await db.folderDao.createFolder(name: 'Kept');
    await db.calendarCheckDao.upsertCheck(
      const CalendarChecksCompanion(id: Value('c1'), payload: Value('{"v":1}')),
    );
    await db.customStatement('DROP TABLE charts');
    await db.customStatement(
      'PRAGMA user_version = ${DatabaseSchema.v60CalendarChecksSync}',
    );
    final indexes = await indexNames(db);
    final queued = await outboxCount();

    await runV61();

    expect(await tableNames(db), contains('charts'));
    expect(await userVersion(), DatabaseSchema.v61Charts);
    expect(await indexNames(db), indexes, reason: 'the step adds no index');
    expect(await outboxCount(), queued, reason: 'nothing is queued');
    expect((await db.folderDao.getFolderById(folder.id))?.name, 'Kept');
    expect(await db.calendarCheckDao.getAll(), hasLength(1));
  });

  test('a re-run of the step keeps the charts it finds', () async {
    await db.customStatement('DROP TABLE charts');
    await runV61();
    await db.chartDao.upsertChart(chart('g1'));

    await runV61();

    expect([for (final r in await db.chartDao.getAll()) r.id], ['g1']);
  });

  test('the migrated table is column for column the created one', () async {
    final created = await columnShape('charts');

    await db.customStatement('DROP TABLE charts');
    await runV61();

    expect(await columnShape('charts'), created);
    expect(
      created.map((c) => c.split('|').first),
      isNot(anyElement(anyOf('enabled', 'notifies'))),
      reason: 'the checks\' two notifying columns are not a chart\'s',
    );
  });

  Future<String> createSql() async {
    final row = await db
        .customSelect(
          "SELECT sql FROM sqlite_master WHERE type = 'table' "
          "AND name = 'charts'",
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

    await db.customStatement('DROP TABLE charts');
    await runV61();

    expect(normalised(await createSql()), normalised(created));
  });

  for (final migrated in [false, true]) {
    test('an is_deleted of 2 is refused on a '
        '${migrated ? 'migrated' : 'fresh'} table', () async {
      if (migrated) {
        await db.customStatement('DROP TABLE charts');
        await runV61();
      }

      await expectLater(
        db.customStatement(
          'INSERT INTO charts '
          '(id, payload, created_at, updated_at, hlc_timestamp, device_id, '
          'is_deleted) '
          "VALUES ('g1', '{}', 0, 0, 'h', 'd', 2)",
        ),
        throwsA(anything),
      );
    });
  }

  test(
    'a raw insert that omits the defaults relies on the frozen DDL',
    () async {
      await db.customStatement('DROP TABLE charts');
      await runV61();

      await db.customStatement(
        'INSERT INTO charts '
        '(id, payload, created_at, updated_at, hlc_timestamp, device_id) '
        "VALUES ('g1', '{}', 0, 0, 'h', 'd')",
      );

      final row = (await db.customSelect('SELECT * FROM charts').get()).single;
      expect(row.read<String>('name'), '');
      expect(row.read<int>('sort_order'), 0);
      expect(row.read<int>('version'), 1);
      expect(row.read<int>('is_deleted'), 0);
      expect(row.readNullable<String>('owner_id'), isNull);
    },
  );
}
