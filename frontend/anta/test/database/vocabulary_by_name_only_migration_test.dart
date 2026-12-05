import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';
import 'package:anta/database/migrations/database_migrations.dart';
import 'package:anta/database/migrations/database_schema.dart';

import 'support/db_test_support.dart';

/// v57 → v58: `vocabularies.by_name_only`, false on every list the step
/// finds — offered everywhere, as each was — with no row stamped, rewritten
/// or queued, and a column shaped as a fresh install's.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;

  setUp(() async => db = await openTestDatabase());
  tearDown(() async => db.close());

  Future<void> seed(String id, String name, {bool isEnabled = true}) {
    return db.vocabularyDao.upsertVocabulary(
      VocabulariesCompanion(
        id: Value(id),
        name: Value(name),
        isEnabled: Value(isEnabled),
      ),
    );
  }

  /// A v57 table: the column a fresh install has, taken away again.
  Future<void> toV57() =>
      db.customStatement('ALTER TABLE vocabularies DROP COLUMN by_name_only');

  Future<void> upgrade() async {
    await db.customStatement(
      'PRAGMA user_version = ${DatabaseSchema.v57LedgerTags}',
    );
    await DatabaseMigrations(db).runMigrations(
      db.createMigrator(),
      DatabaseSchema.v57LedgerTags,
      DatabaseSchema.currentVersion,
    );
  }

  Future<List<String>> pragmaColumns(AppDatabase on) async {
    final rows = await on.customSelect('PRAGMA table_info(vocabularies)').get();
    return [
      for (final row in rows)
        '${row.read<String>('name')} ${row.read<String>('type')} '
            'notnull=${row.read<int>('notnull')} '
            'default=${row.read<String?>('dflt_value')}',
    ];
  }

  Future<List<Map<String, Object?>>> rows() async => [
    for (final row
        in await db
            .customSelect('SELECT * FROM vocabularies ORDER BY id')
            .get())
      row.data,
  ];

  Future<int> outbox() async =>
      (await db
              .customSelect('SELECT COUNT(*) AS n FROM sync_outbox')
              .getSingle())
          .read<int>('n');

  test('a v57 database with lists upgrades: the column is false on every '
      'row and nothing else moves', () async {
    await seed('v1', 'Exercises');
    await seed('v2', 'People', isEnabled: false);
    await db.vocabularyDao.softDeleteVocabularyById('v2');
    await seed('v3', 'Numbers');
    await toV57();
    final before = await rows();
    final queued = await outbox();

    await upgrade();

    final after = await rows();
    expect(after, hasLength(3));
    for (var i = 0; i < after.length; i++) {
      expect(after[i]['by_name_only'], 0);
      expect(
        {...after[i]}..remove('by_name_only'),
        before[i],
        reason: 'no stamp, version or column moves',
      );
    }
    expect(await outbox(), queued, reason: 'nothing is queued for sync');
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.data.values.single, DatabaseSchema.v58VocabularyByNameOnly);
    expect(
      [
        for (final row in await db.vocabularyDao.getAllVocabularies())
          row.byNameOnly,
      ],
      [false, false],
    );
  });

  test('the step run again changes nothing', () async {
    await seed('v1', 'Exercises');
    await toV57();
    await upgrade();
    await db.customStatement(
      "UPDATE vocabularies SET by_name_only = 1 WHERE id = 'v1'",
    );
    final settled = await rows();

    await upgrade();

    expect(await rows(), settled);
  });

  test('the upgraded column is shaped as a fresh install\'s', () async {
    final fresh = await openTestDatabase();
    addTearDown(fresh.close);
    await toV57();

    await upgrade();

    expect(await pragmaColumns(db), await pragmaColumns(fresh));
    expect(
      (await pragmaColumns(fresh)).last,
      'by_name_only INTEGER notnull=1 default=0',
    );
  });
}
