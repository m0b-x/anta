import 'dart:convert';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint;
import '../../constants/public_holidays.dart';
import '../daos/sync_dao.dart';
import '../database.dart';
import 'database_indexes.dart';
import 'database_schema.dart';

class DatabaseMigrations {
  final AppDatabase _db;

  DatabaseMigrations(this._db);

  List<Migration> get _migrations => [
    Migration(
      fromVersion: DatabaseSchema.v1Initial,
      toVersion: DatabaseSchema.v2UserSettings,
      migrate: _migrateV1ToV2,
    ),
    Migration(
      fromVersion: DatabaseSchema.v2UserSettings,
      toVersion: DatabaseSchema.v3ContentChunksIsDeleted,
      migrate: _migrateV2ToV3,
    ),
    Migration(
      fromVersion: DatabaseSchema.v3ContentChunksIsDeleted,
      toVersion: DatabaseSchema.v4ManualOrdering,
      migrate: _migrateV3ToV4,
    ),
    Migration(
      fromVersion: DatabaseSchema.v4ManualOrdering,
      toVersion: DatabaseSchema.v5FolderSortPreferences,
      migrate: _migrateV4ToV5,
    ),
    Migration(
      fromVersion: DatabaseSchema.v5FolderSortPreferences,
      toVersion: DatabaseSchema.v6CounterTables,
      migrate: _migrateV5ToV6,
    ),
    Migration(
      fromVersion: DatabaseSchema.v6CounterTables,
      toVersion: DatabaseSchema.v7CounterDateTimeFix,
      migrate: _migrateV6ToV7,
    ),
    Migration(
      fromVersion: DatabaseSchema.v7CounterDateTimeFix,
      toVersion: DatabaseSchema.v8CounterPinAndOrder,
      migrate: _migrateV7ToV8,
    ),
    Migration(
      fromVersion: DatabaseSchema.v8CounterPinAndOrder,
      toVersion: DatabaseSchema.v9NameUniquenessIndexes,
      migrate: _migrateV8ToV9,
    ),
    Migration(
      fromVersion: DatabaseSchema.v9NameUniquenessIndexes,
      toVersion: DatabaseSchema.v10CalendarTables,
      migrate: _migrateV9ToV10,
    ),
    Migration(
      fromVersion: DatabaseSchema.v10CalendarTables,
      toVersion: DatabaseSchema.v11CalendarEndDateAndTimeOfDay,
      migrate: _migrateV10ToV11,
    ),
    Migration(
      fromVersion: DatabaseSchema.v11CalendarEndDateAndTimeOfDay,
      toVersion: DatabaseSchema.v12CalendarDescription,
      migrate: _migrateV11ToV12,
    ),
    Migration(
      fromVersion: DatabaseSchema.v12CalendarDescription,
      toVersion: DatabaseSchema.v13HolidayProfiles,
      migrate: _migrateV12ToV13,
    ),
    Migration(
      fromVersion: DatabaseSchema.v13HolidayProfiles,
      toVersion: DatabaseSchema.v14CalendarEventNoteLink,
      migrate: _migrateV13ToV14,
    ),
    Migration(
      fromVersion: DatabaseSchema.v14CalendarEventNoteLink,
      toVersion: DatabaseSchema.v15CalendarCategories,
      migrate: _migrateV14ToV15,
    ),
    Migration(
      fromVersion: DatabaseSchema.v15CalendarCategories,
      toVersion: DatabaseSchema.v16CalendarEventColorPriority,
      migrate: _migrateV15ToV16,
    ),
    Migration(
      fromVersion: DatabaseSchema.v16CalendarEventColorPriority,
      toVersion: DatabaseSchema.v17PublicHolidaySuppressed,
      migrate: _migrateV16ToV17,
    ),
    Migration(
      fromVersion: DatabaseSchema.v17PublicHolidaySuppressed,
      toVersion: DatabaseSchema.v18EventPriorityInverted,
      migrate: _migrateV17ToV18,
    ),
    Migration(
      fromVersion: DatabaseSchema.v18EventPriorityInverted,
      toVersion: DatabaseSchema.v19EventRetroactive,
      migrate: _migrateV18ToV19,
    ),
    Migration(
      fromVersion: DatabaseSchema.v19EventRetroactive,
      toVersion: DatabaseSchema.v20EventOccurrenceCount,
      migrate: _migrateV19ToV20,
    ),
    Migration(
      fromVersion: DatabaseSchema.v20EventOccurrenceCount,
      toVersion: DatabaseSchema.v21EventCountStyle,
      migrate: _migrateV20ToV21,
    ),
    Migration(
      fromVersion: DatabaseSchema.v21EventCountStyle,
      toVersion: DatabaseSchema.v22ComputedHolidays,
      migrate: _migrateV21ToV22,
    ),
    Migration(
      fromVersion: DatabaseSchema.v22ComputedHolidays,
      toVersion: DatabaseSchema.v23YearlyCountsFromZero,
      migrate: _migrateV22ToV23,
    ),
    Migration(
      fromVersion: DatabaseSchema.v23YearlyCountsFromZero,
      toVersion: DatabaseSchema.v24EventOccurrenceDescriptions,
      migrate: _migrateV23ToV24,
    ),
    Migration(
      fromVersion: DatabaseSchema.v24EventOccurrenceDescriptions,
      toVersion: DatabaseSchema.v25PositionIndexesOnFreshInstalls,
      migrate: _migrateV24ToV25,
    ),
    Migration(
      fromVersion: DatabaseSchema.v25PositionIndexesOnFreshInstalls,
      toVersion: DatabaseSchema.v26EventPresence,
      migrate: _migrateV25ToV26,
    ),
    Migration(
      fromVersion: DatabaseSchema.v26EventPresence,
      toVersion: DatabaseSchema.v27CalendarEventsCrdt,
      migrate: _migrateV26ToV27,
    ),
    Migration(
      fromVersion: DatabaseSchema.v27CalendarEventsCrdt,
      toVersion: DatabaseSchema.v28DescriptionScope,
      migrate: _migrateV27ToV28,
    ),
    Migration(
      fromVersion: DatabaseSchema.v28DescriptionScope,
      toVersion: DatabaseSchema.v29EventTemplates,
      migrate: _migrateV28ToV29,
    ),
    Migration(
      fromVersion: DatabaseSchema.v29EventTemplates,
      toVersion: DatabaseSchema.v30EventSkips,
      migrate: _migrateV29ToV30,
    ),
    Migration(
      fromVersion: DatabaseSchema.v30EventSkips,
      toVersion: DatabaseSchema.v31CalendarDeltaIndexes,
      migrate: _migrateV30ToV31,
    ),
    Migration(
      fromVersion: DatabaseSchema.v31CalendarDeltaIndexes,
      toVersion: DatabaseSchema.v32Vocabularies,
      migrate: _migrateV31ToV32,
    ),
    Migration(
      fromVersion: DatabaseSchema.v32Vocabularies,
      toVersion: DatabaseSchema.v33CategoryHidden,
      migrate: _migrateV32ToV33,
    ),
    Migration(
      fromVersion: DatabaseSchema.v33CategoryHidden,
      toVersion: DatabaseSchema.v34EventShowInDayRail,
      migrate: _migrateV33ToV34,
    ),
    Migration(
      fromVersion: DatabaseSchema.v34EventShowInDayRail,
      toVersion: DatabaseSchema.v35CalendarFilterPresets,
      migrate: _migrateV34ToV35,
    ),
    Migration(
      fromVersion: DatabaseSchema.v35CalendarFilterPresets,
      toVersion: DatabaseSchema.v36NoteTitleIndex,
      migrate: _migrateV35ToV36,
    ),
    Migration(
      fromVersion: DatabaseSchema.v36NoteTitleIndex,
      toVersion: DatabaseSchema.v37AssumeAbsent,
      migrate: _migrateV36ToV37,
    ),
    Migration(
      fromVersion: DatabaseSchema.v37AssumeAbsent,
      toVersion: DatabaseSchema.v38PresenceDefaultRepair,
      migrate: _migrateV37ToV38,
    ),
    Migration(
      fromVersion: DatabaseSchema.v38PresenceDefaultRepair,
      toVersion: DatabaseSchema.v39ItemLabels,
      migrate: _migrateV38ToV39,
    ),
    Migration(
      fromVersion: DatabaseSchema.v39ItemLabels,
      toVersion: DatabaseSchema.v40EventAlerts,
      migrate: _migrateV39ToV40,
    ),
    Migration(
      fromVersion: DatabaseSchema.v40EventAlerts,
      toVersion: DatabaseSchema.v41OverviewViews,
      migrate: _migrateV40ToV41,
    ),
    Migration(
      fromVersion: DatabaseSchema.v41OverviewViews,
      toVersion: DatabaseSchema.v42CategoryAlertsAndDigests,
      migrate: _migrateV41ToV42,
    ),
    Migration(
      fromVersion: DatabaseSchema.v42CategoryAlertsAndDigests,
      toVersion: DatabaseSchema.v43SyncReadiness,
      migrate: _migrateV42ToV43,
    ),
    Migration(
      fromVersion: DatabaseSchema.v43SyncReadiness,
      toVersion: DatabaseSchema.v44CategoryProfiles,
      migrate: _migrateV43ToV44,
    ),
    Migration(
      fromVersion: DatabaseSchema.v44CategoryProfiles,
      toVersion: DatabaseSchema.v45OneOffSkipSweep,
      migrate: _migrateV44ToV45,
    ),
    Migration(
      fromVersion: DatabaseSchema.v45OneOffSkipSweep,
      toVersion: DatabaseSchema.v46ContentChunkHashes,
      migrate: _migrateV45ToV46,
    ),
    Migration(
      fromVersion: DatabaseSchema.v46ContentChunkHashes,
      toVersion: DatabaseSchema.v47StorageHygiene,
      migrate: _migrateV46ToV47,
    ),
    Migration(
      fromVersion: DatabaseSchema.v47StorageHygiene,
      toVersion: DatabaseSchema.v48NoteBodySearch,
      migrate: _migrateV47ToV48,
    ),
    Migration(
      fromVersion: DatabaseSchema.v48NoteBodySearch,
      toVersion: DatabaseSchema.v49Counters,
      migrate: _migrateV48ToV49,
    ),
    Migration(
      fromVersion: DatabaseSchema.v49Counters,
      toVersion: DatabaseSchema.v50QuickSearchIndex,
      migrate: _migrateV49ToV50,
    ),
    Migration(
      fromVersion: DatabaseSchema.v50QuickSearchIndex,
      toVersion: DatabaseSchema.v51OutboxRepublish,
      migrate: _migrateV50ToV51,
    ),
    Migration(
      fromVersion: DatabaseSchema.v51OutboxRepublish,
      toVersion: DatabaseSchema.v52SharedPair,
      migrate: _migrateV51ToV52,
    ),
    Migration(
      fromVersion: DatabaseSchema.v52SharedPair,
      toVersion: DatabaseSchema.v53ShareStamp,
      migrate: _migrateV52ToV53,
    ),
    Migration(
      fromVersion: DatabaseSchema.v53ShareStamp,
      toVersion: DatabaseSchema.v54SharedRowFences,
      migrate: _migrateV53ToV54,
    ),
    Migration(
      fromVersion: DatabaseSchema.v54SharedRowFences,
      toVersion: DatabaseSchema.v55FencesAgain,
      migrate: _migrateV54ToV55,
    ),
    Migration(
      fromVersion: DatabaseSchema.v55FencesAgain,
      toVersion: DatabaseSchema.v56CategorySharedPair,
      migrate: _migrateV55ToV56,
    ),
    Migration(
      fromVersion: DatabaseSchema.v56CategorySharedPair,
      toVersion: DatabaseSchema.v57LedgerTags,
      migrate: _migrateV56ToV57,
    ),
    Migration(
      fromVersion: DatabaseSchema.v57LedgerTags,
      toVersion: DatabaseSchema.v58VocabularyByNameOnly,
      migrate: _migrateV57ToV58,
    ),
    Migration(
      fromVersion: DatabaseSchema.v58VocabularyByNameOnly,
      toVersion: DatabaseSchema.v59CalendarChecks,
      migrate: _migrateV58ToV59,
    ),
    Migration(
      fromVersion: DatabaseSchema.v59CalendarChecks,
      toVersion: DatabaseSchema.v60CalendarChecksSync,
      migrate: _migrateV59ToV60,
    ),
    Migration(
      fromVersion: DatabaseSchema.v60CalendarChecksSync,
      toVersion: DatabaseSchema.v61Charts,
      migrate: _migrateV60ToV61,
    ),
  ];

  Future<void> runMigrations(Migrator m, int from, int to) async {
    for (final migration in _migrations) {
      if (from < migration.toVersion && to >= migration.toVersion) {
        await _db.transaction(() async {
          // A step after the fences exist may rewrite every row of a table
          // — a backfill — and the rows another account shares are rows of
          // that table too: the step gets the reader's way past the fences
          // for its own transaction, or the backfill would silently leave
          // them in the old shape (`SharedRowFences`).
          final fenced =
              migration.toVersion > DatabaseSchema.v54SharedRowFences;
          if (fenced) {
            await _db.customStatement(
              'INSERT OR REPLACE INTO sync_metadata (key, value, updated_at) '
              "VALUES ('${SyncDao.keySharedWriting}', '1', 0)",
            );
          }
          await migration.migrate(m, _db);
          if (fenced) {
            await _db.customStatement(
              'DELETE FROM sync_metadata '
              "WHERE key = '${SyncDao.keySharedWriting}'",
            );
          }
          await _db.customStatement(
            'PRAGMA user_version = ${migration.toVersion}',
          );
        });
      }
    }
  }

  Future<Set<String>> _columnsOf(String table) async {
    final rows = await _db.customSelect('PRAGMA table_info($table)').get();
    return {for (final row in rows) row.read<String>('name')};
  }

  Future<void> _migrateV1ToV2(Migrator m, GeneratedDatabase db) async {
    await m.createTable(_db.userSettings);
  }

  Future<void> _migrateV2ToV3(Migrator m, GeneratedDatabase db) async {
    if (!(await _columnsOf('content_chunks')).contains('is_deleted')) {
      await m.addColumn(_db.contentChunks, _db.contentChunks.isDeleted);
    }
    await _db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_notes_created ON notes(created_at DESC) WHERE is_deleted = 0',
    );
    await _db.customStatement('DROP INDEX IF EXISTS idx_chunks_note');
  }

  Future<void> _migrateV3ToV4(Migrator m, GeneratedDatabase db) async {
    if (!(await _columnsOf('folders')).contains('position')) {
      await m.addColumn(_db.folders, _db.folders.position);
      await _initializeFolderPositions();
    }
    if (!(await _columnsOf('notes')).contains('position')) {
      await m.addColumn(_db.notes, _db.notes.position);
      await _initializeNotePositions();
    }
    await _createPositionIndexes();
  }

  Future<void> _initializeFolderPositions() async {
    await _db.customStatement('''
      UPDATE folders SET position = (
        SELECT COUNT(*) FROM folders f2 
        WHERE f2.created_at < folders.created_at 
        AND COALESCE(f2.parent_id, '') = COALESCE(folders.parent_id, '')
        AND f2.is_deleted = 0
      ) WHERE is_deleted = 0
    ''');
  }

  Future<void> _initializeNotePositions() async {
    await _db.customStatement('''
      UPDATE notes SET position = (
        SELECT COUNT(*) FROM notes n2 
        WHERE n2.created_at < notes.created_at 
        AND n2.folder_id = notes.folder_id
        AND n2.is_deleted = 0
      ) WHERE is_deleted = 0
    ''');
  }

  /// Delegates to the shared definition so the create path and the migration
  /// path can never drift again — keeping a private copy here is exactly how
  /// `onCreate` ended up without these indexes for years (see v25).
  Future<void> _createPositionIndexes() async {
    await DatabaseIndexes(_db).createPositionIndexes();
  }

  Future<void> _migrateV4ToV5(Migrator m, GeneratedDatabase db) async {
    // Add sort preference columns to folders table
    final existing = await _columnsOf('folders');
    if (!existing.contains('note_sort_order')) {
      await m.addColumn(_db.folders, _db.folders.noteSortOrder);
    }
    if (!existing.contains('subfolder_sort_order')) {
      await m.addColumn(_db.folders, _db.folders.subfolderSortOrder);
    }
  }

  Future<void> _migrateV5ToV6(Migrator m, GeneratedDatabase db) async {
    // 1. Create the new tables using raw SQL (schema as of v6, without
    //    isPinned/position columns that were added in v8)
    await _db.customStatement(
      'CREATE TABLE IF NOT EXISTS counters ('
      '  id TEXT NOT NULL PRIMARY KEY, '
      '  name TEXT NOT NULL, '
      '  start_value INTEGER NOT NULL DEFAULT 1, '
      '  step INTEGER NOT NULL DEFAULT 1, '
      '  scope TEXT NOT NULL DEFAULT \'global\', '
      '  position INTEGER NOT NULL DEFAULT 0, '
      '  created_at INTEGER NOT NULL'
      ')',
    );
    await _db.customStatement(
      'CREATE TABLE IF NOT EXISTS counter_values ('
      '  counter_id TEXT NOT NULL, '
      '  note_id TEXT NOT NULL DEFAULT \'\', '
      '  value INTEGER NOT NULL, '
      '  PRIMARY KEY (counter_id, note_id)'
      ')',
    );

    // 2. Create index on counter_values for fast lookups by counter_id
    await _db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_counter_values_counter '
      'ON counter_values(counter_id)',
    );

    // 3. Migrate existing JSON data from user_settings
    await _migrateCounterJsonToTables();

    // 4. Clean up old JSON keys
    await _db.customStatement(
      "DELETE FROM user_settings WHERE key = 'counters'",
    );
    await _db.customStatement(
      "DELETE FROM user_settings WHERE key = 'counter_global_values'",
    );
    await _db.customStatement(
      "DELETE FROM user_settings WHERE key LIKE 'counter_note_values_%'",
    );
  }

  Future<void> _migrateV6ToV7(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement(
      "UPDATE counters "
      "SET created_at = CAST(strftime('%s', created_at) AS INTEGER) * 1000 "
      "WHERE typeof(created_at) = 'text'",
    );
  }

  Future<void> _migrateCounterJsonToTables() async {
    // Read existing counter definitions
    final countersRaw = await _db.userSettingsDao.getValue('counters');
    if (countersRaw == null) return;

    List<dynamic> countersList;
    try {
      countersList = jsonDecode(countersRaw) as List<dynamic>;
    } catch (_) {
      return;
    }

    // Insert counter definitions
    for (var i = 0; i < countersList.length; i++) {
      final c = countersList[i] as Map<String, dynamic>;
      final id = c['id'] as String;
      final name = c['name'] as String? ?? 'Counter';
      final startValue = c['start_value'] as int? ?? 1;
      final step = c['step'] as int? ?? 1;
      final scope = c['scope'] as String? ?? 'global';
      final createdAtStr =
          c['created_at'] as String? ?? DateTime.now().toIso8601String();
      final createdAtMs =
          DateTime.tryParse(createdAtStr)?.millisecondsSinceEpoch ??
          DateTime.now().millisecondsSinceEpoch;

      await _db.customStatement(
        'INSERT OR IGNORE INTO counters (id, name, start_value, step, scope, position, created_at) '
        'VALUES (?, ?, ?, ?, ?, ?, ?)',
        [id, name, startValue, step, scope, i, createdAtMs],
      );
    }

    // Migrate global values
    final globalRaw = await _db.userSettingsDao.getValue(
      'counter_global_values',
    );
    if (globalRaw != null) {
      try {
        final globalMap = jsonDecode(globalRaw) as Map<String, dynamic>;
        for (final entry in globalMap.entries) {
          await _db.customStatement(
            'INSERT OR IGNORE INTO counter_values (counter_id, note_id, value) '
            'VALUES (?, ?, ?)',
            [entry.key, '', entry.value as int],
          );
        }
      } catch (_) {}
    }

    // Migrate per-note values
    final allSettings = await _db.userSettingsDao.getAllSettings();
    for (final entry in allSettings.entries) {
      if (!entry.key.startsWith('counter_note_values_')) continue;
      final noteId = entry.key.substring('counter_note_values_'.length);
      try {
        final noteMap = jsonDecode(entry.value) as Map<String, dynamic>;
        for (final valEntry in noteMap.entries) {
          await _db.customStatement(
            'INSERT OR IGNORE INTO counter_values (counter_id, note_id, value) '
            'VALUES (?, ?, ?)',
            [valEntry.key, noteId, valEntry.value as int],
          );
        }
      } catch (_) {}
    }
  }

  Future<void> _migrateV7ToV8(Migrator m, GeneratedDatabase db) async {
    if (!(await _columnsOf('counters')).contains('is_pinned')) {
      await _db.customStatement(
        'ALTER TABLE counters ADD COLUMN is_pinned INTEGER NOT NULL DEFAULT 0',
      );
    }
    final valueColumns = await _columnsOf('counter_values');
    if (!valueColumns.contains('position')) {
      await _db.customStatement(
        'ALTER TABLE counter_values ADD COLUMN position INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!valueColumns.contains('is_pinned')) {
      await _db.customStatement(
        'ALTER TABLE counter_values ADD COLUMN is_pinned INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  /// v8→v9: Add expression indexes that back the per-parent name
  /// uniqueness queries. The new indexes cover
  /// `(COALESCE(parent_id,''), LOWER(TRIM(name)))` for folders and
  /// `(folder_id, LOWER(TRIM(title)))` for notes, both partial on
  /// `is_deleted = 0`. CREATE INDEX IF NOT EXISTS makes this idempotent
  /// for fresh installs (where createAllIndexes already created them).
  Future<void> _migrateV8ToV9(Migrator m, GeneratedDatabase db) async {
    await DatabaseIndexes(_db).createUniqueNameIndexes();
  }

  /// v9→v10: Add calendar events and public holidays tables.
  ///
  /// Uses raw `CREATE TABLE` statements that freeze the schema at the
  /// v10 shape (mirroring the v6 counters precedent). Any future column
  /// added to `CalendarEvents`/`PublicHolidaysTable` must ship its own
  /// migration step rather than relying on the live Drift declaration. The
  /// index is frozen for the same reason: the live definition became partial
  /// on `is_deleted` in v27, a column this table does not have yet, and v27
  /// drops and recreates it in that shape.
  Future<void> _migrateV9ToV10(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement(
      'CREATE TABLE IF NOT EXISTS calendar_events ('
      '  id TEXT NOT NULL PRIMARY KEY, '
      '  title TEXT NOT NULL, '
      '  category TEXT NOT NULL, '
      '  start_date INTEGER NOT NULL, '
      '  all_day INTEGER NOT NULL DEFAULT 1, '
      '  icon_key TEXT, '
      '  rule_kind TEXT NOT NULL, '
      '  rule_payload TEXT, '
      '  created_at INTEGER NOT NULL, '
      '  updated_at INTEGER NOT NULL'
      ')',
    );
    await _db.customStatement(
      'CREATE TABLE IF NOT EXISTS public_holidays ('
      '  date INTEGER NOT NULL PRIMARY KEY, '
      '  name_key TEXT NOT NULL, '
      '  custom_label TEXT'
      ')',
    );
    await _db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_calendar_events_start_date '
      'ON calendar_events(start_date)',
    );
  }

  /// v10→v11: Extend `calendar_events` with three nullable columns.
  ///
  /// - `end_date INTEGER` (nullable) is an inclusive upper bound for
  ///   recurring rules. `NULL` keeps the historical "recurs forever"
  ///   behaviour, so existing rows remain semantically unchanged.
  /// - `start_minute INTEGER` (nullable, 0–1439) and `duration_minutes
  ///   INTEGER` (nullable) are reserved placeholders for future
  ///   time-of-day events. No production code writes them yet.
  ///
  /// All three are `ALTER TABLE ADD COLUMN`, which is cheap on SQLite and
  /// does not rewrite existing rows. Idempotency is achieved by querying
  /// `PRAGMA table_info` before each add so re-running the migration on a
  /// partially-upgraded DB cannot fail.
  Future<void> _migrateV10ToV11(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('end_date')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN end_date INTEGER',
      );
    }
    if (!existing.contains('start_minute')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN start_minute INTEGER',
      );
    }
    if (!existing.contains('duration_minutes')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN duration_minutes INTEGER',
      );
    }
  }

  /// v11→v12: Add a free-form `description` column to `calendar_events`
  /// for longer-form per-event notes ("focus on hamstrings", etc.).
  /// Nullable so existing rows are unchanged. Idempotent via
  /// `PRAGMA table_info` so re-runs on a partially-upgraded DB are safe.
  Future<void> _migrateV11ToV12(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('description')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN description TEXT',
      );
    }
  }

  /// v12→v13: Holiday profiles.
  ///
  /// Reshapes `public_holidays` to support multiple region/tradition
  /// presets (`generic`, `romania`, ...) chosen by the user:
  ///
  /// 1. Adds a `profile` column that records which preset seeded each
  ///    row, or the sentinel `'custom'` for user-added rows.
  /// 2. Replaces the date-only primary key with a composite
  ///    `(date, name_key)` PK so the same calendar day can carry
  ///    multiple distinct holidays (e.g. Easter Monday + a user note,
  ///    or two different built-ins that happen to coincide).
  ///
  /// Existing rows are back-filled: built-ins receive `profile='generic'`
  /// (matching the historical Catholic-leaning seed set) and customs
  /// receive `profile='custom'`. Idempotent via `PRAGMA table_info`.
  Future<void> _migrateV12ToV13(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(public_holidays)').get())
        row.read<String>('name'),
    };
    // Already migrated (e.g. partial upgrade re-run).
    if (existing.contains('profile')) return;

    // SQLite cannot change a primary key in place — rebuild the table.
    await _db.customStatement('PRAGMA foreign_keys = OFF');
    try {
      await _db.customStatement('DROP TABLE IF EXISTS public_holidays_new');
      await _db.customStatement(
        'CREATE TABLE public_holidays_new ('
        '  date INTEGER NOT NULL, '
        '  name_key TEXT NOT NULL, '
        "  profile TEXT NOT NULL DEFAULT 'generic', "
        '  custom_label TEXT, '
        '  PRIMARY KEY (date, name_key)'
        ')',
      );
      await _db.customStatement(
        'INSERT INTO public_holidays_new (date, name_key, profile, custom_label) '
        'SELECT date, name_key, '
        "  CASE WHEN name_key = 'custom' THEN 'custom' ELSE 'generic' END, "
        '  custom_label '
        'FROM public_holidays',
      );
      await _db.customStatement('DROP TABLE public_holidays');
      await _db.customStatement(
        'ALTER TABLE public_holidays_new RENAME TO public_holidays',
      );
    } finally {
      await _db.customStatement('PRAGMA foreign_keys = ON');
    }
  }

  /// v13→v14: Add a nullable `note_id` column to `calendar_events` so an
  /// event can link to a workout note (`notes.id`). `NULL` keeps the
  /// historical "no linked note" behaviour, so existing rows are
  /// semantically unchanged. The folder is resolved from the note at
  /// navigation time, so no foreign key / index is added here. Idempotent
  /// via `PRAGMA table_info` so a partial-upgrade re-run cannot fail.
  Future<void> _migrateV13ToV14(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('note_id')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN note_id TEXT',
      );
    }
  }

  /// v14→v15: User-creatable event categories.
  ///
  /// Creates the `calendar_categories` table. Built-in categories are NOT
  /// seeded here — `CategoryService` seeds them on every launch with
  /// insert-if-missing semantics (stable ids equal to the historical
  /// `CalendarEventCategory` enum names). Because existing events already
  /// store those names in `calendar_events.category`, they link to the
  /// seeded built-ins with no data migration. Idempotent via
  /// `CREATE TABLE IF NOT EXISTS`; the column shape mirrors Drift's generated
  /// DDL so fresh installs (via `createAll`) and upgrades agree.
  Future<void> _migrateV14ToV15(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement(
      'CREATE TABLE IF NOT EXISTS calendar_categories ('
      '  id TEXT NOT NULL, '
      '  name TEXT NOT NULL, '
      '  color_value INTEGER NOT NULL, '
      '  icon_key TEXT NOT NULL, '
      '  sort_order INTEGER NOT NULL DEFAULT 0, '
      '  is_built_in INTEGER NOT NULL DEFAULT 0 CHECK (is_built_in IN (0, 1)), '
      '  created_at INTEGER NOT NULL, '
      '  updated_at INTEGER NOT NULL, '
      '  PRIMARY KEY (id)'
      ')',
    );
  }

  /// v15→v16: Per-event color & priority on `calendar_events`.
  ///
  /// - `color_value INTEGER` (nullable) is an optional ARGB override; `NULL`
  ///   keeps the historical "use the category color" behaviour.
  /// - `tint_icon INTEGER NOT NULL DEFAULT 1` decides whether the color also
  ///   tints the icon. Existing rows default to `1` (tint both).
  /// - `priority INTEGER NOT NULL DEFAULT 3` orders bars / summary entries.
  ///   Existing rows default to the neutral middle priority.
  ///
  /// All three are `ALTER TABLE ADD COLUMN`, guarded by `PRAGMA table_info`
  /// so a partial-upgrade re-run cannot fail.
  Future<void> _migrateV15ToV16(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('color_value')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN color_value INTEGER',
      );
    }
    if (!existing.contains('tint_icon')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN tint_icon INTEGER NOT NULL DEFAULT 1',
      );
    }
    if (!existing.contains('priority')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN priority INTEGER NOT NULL DEFAULT 3',
      );
    }
  }

  /// v16→v17: Add a `suppressed` flag to `public_holidays`.
  ///
  /// Lets a user remove a single dated holiday occurrence and have it
  /// stay removed: suppressed built-in rows are kept (not deleted) so the
  /// seeder's insert-if-missing pass never resurrects them on the next
  /// app start or after a backup restore. `ALTER TABLE ADD COLUMN` with a
  /// `NOT NULL DEFAULT 0`, guarded by `PRAGMA table_info` so a
  /// partial-upgrade re-run cannot fail.
  Future<void> _migrateV16ToV17(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(public_holidays)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('suppressed')) {
      await _db.customStatement(
        'ALTER TABLE public_holidays ADD COLUMN suppressed INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  /// v17→v18: Invert event priority semantics — 1 is now the highest.
  ///
  /// Every stored priority flips (`p -> 6 - p`) so an event the user marked
  /// "Highest" stays highest under the new reading. Data-only, and `6 - p` is
  /// its own inverse, so running it twice silently undoes it. Drift does
  /// **not** wrap an upgrade in a transaction and only stamps the version once
  /// the whole chain has finished; what keeps this from running twice is
  /// [runMigrations], which commits each step together with its own
  /// `user_version`. The `retroactive` check covers databases that a build
  /// older than that left half-upgraded: a later step failed there, the
  /// version stayed put, and this step had already run. `retroactive` is what
  /// the very next step adds, so finding it means the flip has been applied.
  /// The persisted agenda priority filter flips with it, and the superseded
  /// single-threshold filter key is folded in and removed (old meaning
  /// "priority >= t on a 5-is-highest scale" becomes the set `{1..6-t}`).
  Future<void> _migrateV17ToV18(Migrator m, GeneratedDatabase db) async {
    if ((await _columnsOf('calendar_events')).contains('retroactive')) return;

    await _db.customStatement(
      'UPDATE calendar_events SET priority = 6 - priority '
      'WHERE priority BETWEEN 1 AND 5',
    );

    String? settingValue(List<QueryRow> rows) =>
        rows.isEmpty ? null : rows.first.read<String?>('value');

    int? flip(int? p) => p == null || p < 1 || p > 5 ? null : 6 - p;

    final prioritiesRows = await _db
        .customSelect(
          "SELECT value FROM user_settings "
          "WHERE key = 'calendar_upcoming_priorities'",
        )
        .get();
    final rawPriorities = settingValue(prioritiesRows);
    if (rawPriorities != null && rawPriorities.isNotEmpty) {
      final flipped =
          rawPriorities
              .split(',')
              .map((part) => flip(int.tryParse(part.trim())))
              .whereType<int>()
              .toList()
            ..sort();
      await _db.customStatement(
        "UPDATE user_settings SET value = ? "
        "WHERE key = 'calendar_upcoming_priorities'",
        [flipped.join(',')],
      );
    } else {
      final legacyRows = await _db
          .customSelect(
            "SELECT value FROM user_settings "
            "WHERE key = 'calendar_upcoming_min_priority'",
          )
          .get();
      final threshold = int.tryParse(settingValue(legacyRows) ?? '');
      if (threshold != null && threshold > 1 && threshold <= 5) {
        final converted = [for (var p = 1; p <= 6 - threshold; p++) p];
        // Drift's default DateTime storage is unix SECONDS, not millis.
        await _db.customStatement(
          "INSERT OR REPLACE INTO user_settings (key, value, updated_at) "
          "VALUES ('calendar_upcoming_priorities', ?, ?)",
          [converted.join(','), DateTime.now().millisecondsSinceEpoch ~/ 1000],
        );
      }
    }
    await _db.customStatement(
      "DELETE FROM user_settings WHERE key = 'calendar_upcoming_min_priority'",
    );
  }

  /// v18→v19: Add `retroactive` to `calendar_events`.
  ///
  /// Lets a recurring rule also produce occurrences before its start date
  /// (a yearly check-up added today then shows in previous years too).
  /// `NOT NULL DEFAULT 0` means every existing event keeps the classic
  /// forward-only behaviour, and the `PRAGMA table_info` guard makes a
  /// partial-upgrade re-run safe.
  Future<void> _migrateV18ToV19(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('retroactive')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN retroactive INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  /// v19→v20: Add `count_occurrences` to `calendar_events`.
  ///
  /// Display-only flag: each occurrence of a periodic rule shows the time
  /// elapsed since the start date (a birthday anchored on the birth date
  /// shows the age). `NOT NULL DEFAULT 0` keeps every existing event
  /// unchanged, and the `PRAGMA table_info` guard makes a partial-upgrade
  /// re-run safe.
  Future<void> _migrateV19ToV20(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('count_occurrences')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN count_occurrences INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  /// v20→v21: Add `count_style` to `calendar_events`.
  ///
  /// How a counted occurrence is labelled: `numbered` ("Day 1", "Week 3" —
  /// the start day is the first) or `elapsed` ("30 years" — the
  /// birthday/anniversary style, start day unlabelled). A separate step from
  /// v20 because that migration had already run on devices when the style
  /// choice was added; same additive shape, same `PRAGMA` guard.
  Future<void> _migrateV20ToV21(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('count_style')) {
      await _db.customStatement(
        "ALTER TABLE calendar_events ADD COLUMN count_style TEXT NOT NULL DEFAULT 'numbered'",
      );
    }
  }

  /// v21→v22: Drop seeded built-in rows from `public_holidays`.
  ///
  /// Built-in holidays became **computed** from (profile, year) via
  /// `HolidaySeeds`, so the seeded rows are derived data that would only
  /// shadow the computed set — and pin a stale profile's holidays after a
  /// switch. Deleting them loses nothing: every one is reproducible.
  ///
  /// What must survive is exactly what cannot be recomputed — the user's
  /// deltas: custom holidays (`name_key = 'custom'`) and suppressions
  /// (`suppressed = 1`), the latter being the only record that a built-in
  /// was removed from a specific date. Idempotent, so a partial upgrade can
  /// re-run safely.
  Future<void> _migrateV21ToV22(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement(
      "DELETE FROM public_holidays "
      "WHERE suppressed = 0 AND name_key != '$kCustomPublicHolidayKey'",
    );
  }

  /// v22→v23: Yearly counted events count from zero.
  ///
  /// `count_style` shipped in v21 defaulting to `numbered` for every
  /// frequency, which is off by one for the case the feature exists to
  /// serve: a birthday anchored on the birth date showed "Year 27" in the
  /// year its owner turned 26, because the start day was occurrence 1. The
  /// editor now defaults yearly rules to `elapsed` (count from 0), and this
  /// repairs the rows written under the old default.
  ///
  /// Scoped to `yearly` on purpose — "Day 1 / Week 3" is correct for shorter
  /// cadences, so those keep counting from one. Data-only and idempotent.
  Future<void> _migrateV22ToV23(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement(
      "UPDATE calendar_events SET count_style = 'elapsed' "
      "WHERE count_occurrences = 1 AND rule_kind = 'yearly' "
      "AND count_style = 'numbered'",
    );
  }

  /// v23→v24: Per-occurrence description overrides.
  ///
  /// Creates `calendar_event_occurrences`, a sparse deltas-only table in the
  /// spirit of `public_holidays` since v22: one row per `(event_id, day)` the
  /// user has actually written on, with every other day falling back to the
  /// event's own description as a template. Existing installs get an empty
  /// table and behave exactly as before until the setting is turned on.
  ///
  /// No index: the composite `PRIMARY KEY (event_id, day)` already gives
  /// SQLite an automatic index with `event_id` leftmost, which covers both the
  /// point lookup and the per-event cascade.
  ///
  /// Raw DDL frozen at the v24 shape (the v6/v10/v15 precedent) rather than
  /// `m.createTable`, which emits the *live* Drift declaration and would make
  /// upgraders and fresh installs disagree the moment a column is added. Any
  /// future column here ships its own migration step.
  Future<void> _migrateV23ToV24(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement(
      'CREATE TABLE IF NOT EXISTS calendar_event_occurrences ('
      '  event_id TEXT NOT NULL, '
      '  day INTEGER NOT NULL, '
      '  description TEXT NOT NULL, '
      '  created_at INTEGER NOT NULL, '
      '  updated_at INTEGER NOT NULL, '
      '  PRIMARY KEY (event_id, day)'
      ')',
    );
  }

  /// v24→v25: Repairs the manual-ordering indexes on databases created through
  /// `onCreate`.
  ///
  /// `idx_folders_position` / `idx_notes_position` were introduced in the v3→v4
  /// migration but never added to [DatabaseIndexes.createAllIndexes], so they
  /// existed **only** on databases that had upgraded through v4. Every fresh
  /// install — a new user, or any database added through the multi-database
  /// feature — was scanning and sorting `folders`/`notes` for the folder
  /// content page's primary query instead of walking an index.
  ///
  /// Index-only and idempotent (`IF NOT EXISTS`): no data is read or written,
  /// and upgraders that already have them are unaffected.
  Future<void> _migrateV24ToV25(Migrator m, GeneratedDatabase db) async {
    await DatabaseIndexes(_db).createPositionIndexes();
  }

  /// v25→v26: Presence tracking for recurring events.
  ///
  /// Adds the per-event opt-in `tracks_presence` to `calendar_events` and
  /// creates `calendar_event_absences`, a sparse deltas-only table in the
  /// spirit of `calendar_event_occurrences`: a **live** row for an
  /// `(event_id, day)` pair means that occurrence was missed, and its absence
  /// means the user showed up. Attendance therefore costs nothing, and an
  /// existing install gets `tracks_presence = 0` on every event plus an empty
  /// table — exactly the pre-feature behaviour.
  ///
  /// The five CRDT columns are the Notes/Folders block: the marks are the
  /// record this feature exists for, so the table is shaped for cloud sync
  /// from birth and un-marking tombstones instead of deleting. `hlc_timestamp`
  /// and `device_id` carry **no** default on purpose — every insert must stamp
  /// them or fail — while `version`/`is_deleted` mirror the Drift declaration's
  /// `withDefault` values and `deleted_at` is the one nullable column.
  ///
  /// No index: the composite `PRIMARY KEY (event_id, day)` already gives
  /// SQLite an automatic index with `event_id` leftmost, which covers both the
  /// point lookup and the per-event cascade.
  ///
  /// Raw DDL frozen at the v26 shape (the v6/v10/v15/v24 precedent) rather than
  /// `m.createTable`, which emits the *live* Drift declaration and would make
  /// upgraders and fresh installs disagree the moment a column is added. Any
  /// future column here ships its own migration step. Both statements are
  /// guarded (`PRAGMA table_info`, `IF NOT EXISTS`), so a partial upgrade can
  /// re-run safely.
  Future<void> _migrateV25ToV26(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('tracks_presence')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN tracks_presence INTEGER NOT NULL DEFAULT 0',
      );
    }
    await _db.customStatement(
      'CREATE TABLE IF NOT EXISTS calendar_event_absences ('
      '  event_id TEXT NOT NULL, '
      '  day INTEGER NOT NULL, '
      '  created_at INTEGER NOT NULL, '
      '  updated_at INTEGER NOT NULL, '
      '  hlc_timestamp TEXT NOT NULL, '
      '  device_id TEXT NOT NULL, '
      '  version INTEGER NOT NULL DEFAULT 1, '
      '  is_deleted INTEGER NOT NULL DEFAULT 0, '
      '  deleted_at INTEGER, '
      '  PRIMARY KEY (event_id, day)'
      ')',
    );
  }

  /// v26→v27: `calendar_events` becomes CRDT-shaped.
  ///
  /// Adds the five-column Notes/Folders block (`hlc_timestamp`, `device_id`,
  /// `version`, `is_deleted`, `deleted_at`) so a deleted event can leave an
  /// ordered tombstone instead of destroying merge history no later migration
  /// could reconstruct. No transport ships here — this is the schema debt that
  /// accrues interest with every ordinary delete, so it is paid before any
  /// cloud phase touches the calendar.
  ///
  /// The identity columns carry `DEFAULT ''` because SQLite's
  /// `ALTER TABLE … ADD COLUMN NOT NULL` demands a default on a populated
  /// table — the one deviation from the `calendar_event_absences` declaration,
  /// mirrored in the Drift table so the created and migrated shapes agree.
  /// `''` is transitional, never valid: the backfill stamps real identity on
  /// every pre-existing row in one statement, and `CalendarEventDao` stamps
  /// every write afterwards. That statement shares a single migration-moment
  /// HLC across the whole table, because every existing row was last modified
  /// locally at an order this device can no longer distinguish. `version 1` /
  /// `is_deleted 0` make each one a live, never-merged row — which is exactly
  /// what it was.
  ///
  /// The `start_date` index is **replaced**, not extended: `getAll()` now
  /// filters `is_deleted = 0`, so the index becomes partial on the same
  /// predicate under the same name. The `DROP` is mandatory — `IF NOT EXISTS`
  /// alone would leave upgraders on the full index while fresh installs get the
  /// partial one, a create-vs-migrate divergence the name-only parity scrape
  /// cannot see.
  ///
  /// Idempotent throughout: `PRAGMA table_info` guards the ALTERs, the backfill
  /// is scoped to `hlc_timestamp = ''`, and the index swap is drop-then-create.
  Future<void> _migrateV26ToV27(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('hlc_timestamp')) {
      await _db.customStatement(
        "ALTER TABLE calendar_events "
        "ADD COLUMN hlc_timestamp TEXT NOT NULL DEFAULT ''",
      );
    }
    if (!existing.contains('device_id')) {
      await _db.customStatement(
        "ALTER TABLE calendar_events ADD COLUMN device_id TEXT NOT NULL DEFAULT ''",
      );
    }
    if (!existing.contains('version')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN version INTEGER NOT NULL DEFAULT 1',
      );
    }
    if (!existing.contains('is_deleted')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!existing.contains('deleted_at')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN deleted_at INTEGER',
      );
    }

    await _db.customStatement(
      "UPDATE calendar_events SET hlc_timestamp = ?, device_id = ? "
      "WHERE hlc_timestamp = ''",
      [_db.migrationBackfillHlc(), _db.deviceId],
    );

    await _db.customStatement(
      'DROP INDEX IF EXISTS idx_calendar_events_start_date',
    );
    await DatabaseIndexes(_db).createCalendarIndexes();
  }

  /// v27→v28: Description scope moves onto the event, and
  /// `calendar_event_occurrences` becomes CRDT-shaped.
  ///
  /// Two independent blocks. The first adds `per_occurrence_descriptions` to
  /// `calendar_events`, the `tracks_presence` twin: the single global switch
  /// v24 shipped retires and each event carries its own scope choice, so one
  /// gym log can keep a different note per day while the weekly standup keeps
  /// one shared description. `NOT NULL DEFAULT 0` means every event lands on
  /// "one shared description", which is exactly what a global-off install
  /// already rendered.
  ///
  /// The backfill is settings-driven because a global-ON user had the scope
  /// control on *every* repeating event: reading `user_settings` for
  /// `'event_per_occurrence_descriptions'` (the [_migrateV17ToV18] precedent —
  /// booleans are stored as the literal `'true'`/`'false'`) and flipping every
  /// live non-one-time event preserves both the observable behaviour and the
  /// capability surface, and they can now turn individual events off. Off or
  /// absent flips nothing; rows written under it stay dormant exactly as they
  /// render today. The key is a frozen literal here so the `SettingsKeys`
  /// constant can retire without reaching back into a shipped migration.
  ///
  /// The second block gives `calendar_event_occurrences` the five-column
  /// Notes/Folders block, reversing cloud-sync phase-02's "occurrences stay
  /// device-local" decision: per-day text is user data on par with absence
  /// marks, and "reset this day" becomes a tombstone that survives a merge
  /// instead of being pushed back by the partner. This is the second populated
  /// table to convert, so it is the v27 shape and not v26's: `DEFAULT ''` on
  /// the identity columns because SQLite's `ALTER TABLE … ADD COLUMN NOT NULL`
  /// demands a default, mirrored in the Drift declaration so the created and
  /// migrated shapes agree. `''` is transitional, never valid — the backfill
  /// stamps real identity on every pre-existing row in one statement sharing a
  /// single migration-moment HLC, because every existing row was last modified
  /// locally at an order this device can no longer distinguish, and
  /// `EventOccurrenceDao` stamps every write afterwards. `version 1` /
  /// `is_deleted 0` make each one a live, never-merged row, which is what it
  /// was.
  ///
  /// No index: the composite `PRIMARY KEY (event_id, day)` already covers the
  /// point lookup and the per-event cascade, and the table is loaded once.
  ///
  /// Idempotent throughout: `PRAGMA table_info` guards both blocks and the
  /// identity backfill is scoped to `hlc_timestamp = ''`.
  Future<void> _migrateV27ToV28(Migrator m, GeneratedDatabase db) async {
    final eventColumns = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!eventColumns.contains('per_occurrence_descriptions')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events '
        'ADD COLUMN per_occurrence_descriptions INTEGER NOT NULL DEFAULT 0',
      );
      final settingRows = await _db
          .customSelect(
            "SELECT value FROM user_settings "
            "WHERE key = 'event_per_occurrence_descriptions'",
          )
          .get();
      final globalWasOn =
          settingRows.isNotEmpty &&
          settingRows.first.read<String?>('value') == 'true';
      if (globalWasOn) {
        await _db.customStatement(
          'UPDATE calendar_events SET per_occurrence_descriptions = 1 '
          "WHERE rule_kind != 'oneTime' AND is_deleted = 0",
        );
      }
    }

    final occurrenceColumns = <String>{
      for (final row
          in await _db
              .customSelect('PRAGMA table_info(calendar_event_occurrences)')
              .get())
        row.read<String>('name'),
    };
    if (!occurrenceColumns.contains('hlc_timestamp')) {
      await _db.customStatement(
        "ALTER TABLE calendar_event_occurrences "
        "ADD COLUMN hlc_timestamp TEXT NOT NULL DEFAULT ''",
      );
    }
    if (!occurrenceColumns.contains('device_id')) {
      await _db.customStatement(
        "ALTER TABLE calendar_event_occurrences "
        "ADD COLUMN device_id TEXT NOT NULL DEFAULT ''",
      );
    }
    if (!occurrenceColumns.contains('version')) {
      await _db.customStatement(
        'ALTER TABLE calendar_event_occurrences '
        'ADD COLUMN version INTEGER NOT NULL DEFAULT 1',
      );
    }
    if (!occurrenceColumns.contains('is_deleted')) {
      await _db.customStatement(
        'ALTER TABLE calendar_event_occurrences '
        'ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!occurrenceColumns.contains('deleted_at')) {
      await _db.customStatement(
        'ALTER TABLE calendar_event_occurrences ADD COLUMN deleted_at INTEGER',
      );
    }

    await _db.customStatement(
      "UPDATE calendar_event_occurrences SET hlc_timestamp = ?, device_id = ? "
      "WHERE hlc_timestamp = ''",
      [_db.migrationBackfillHlc(), _db.deviceId],
    );
  }

  /// v28 → v29: adds `calendar_event_templates`, the reusable event presets.
  ///
  /// A brand-new table, so unlike v27/v28 there is no populated shape to
  /// satisfy: the five CRDT columns are the plain Notes/Folders block with no
  /// `DEFAULT ''` deviation on the identity columns, and no backfill is
  /// needed. Every row is stamped by `EventTemplateDao` from the moment the
  /// table exists.
  ///
  /// No index: the read path is a single `getAll()` into memory at startup
  /// over a table holding dozens of rows at most — the same reasoning as
  /// `calendar_event_occurrences` in v24. `PRIMARY KEY (id)` already covers
  /// the point lookup.
  ///
  /// The DDL is frozen at this version and must never be re-derived from the
  /// live Drift declaration. Idempotent by `CREATE TABLE IF NOT EXISTS`.
  Future<void> _migrateV28ToV29(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS calendar_event_templates (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        category TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        rule_kind TEXT NOT NULL DEFAULT 'oneTime',
        rule_payload TEXT NULL,
        start_minute INTEGER NULL,
        duration_minutes INTEGER NULL,
        description TEXT NULL,
        icon_key TEXT NULL,
        color_value INTEGER NULL,
        tint_icon INTEGER NOT NULL DEFAULT 1,
        priority INTEGER NOT NULL DEFAULT 3,
        retroactive INTEGER NOT NULL DEFAULT 0,
        count_occurrences INTEGER NOT NULL DEFAULT 0,
        count_style TEXT NOT NULL DEFAULT 'numbered',
        tracks_presence INTEGER NOT NULL DEFAULT 0,
        per_occurrence_descriptions INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        hlc_timestamp TEXT NOT NULL,
        device_id TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER NULL
      )
    ''');
  }

  /// v29 → v30: adds `calendar_event_skips`, the cancelled occurrences.
  ///
  /// Another brand-new table, so the same shape as v29: the five CRDT columns
  /// with no `DEFAULT ''` deviation on the identity columns, and no backfill.
  /// Every existing install upgrades to "nothing is cancelled", which is
  /// exactly what was true before the feature existed.
  ///
  /// No index: the composite `PRIMARY KEY (event_id, day)` already covers the
  /// point lookup and the per-event cascade, and the table is loaded once into
  /// the `EventSkips` facade — the same reasoning as
  /// `calendar_event_absences` in v26.
  ///
  /// The DDL is frozen at this version and must never be re-derived from the
  /// live Drift declaration. Idempotent by `CREATE TABLE IF NOT EXISTS`.
  Future<void> _migrateV29ToV30(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS calendar_event_skips (
        event_id TEXT NOT NULL,
        day INTEGER NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        hlc_timestamp TEXT NOT NULL,
        device_id TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER NULL,
        PRIMARY KEY (event_id, day)
      )
    ''');
  }

  /// v30 → v31: indexes only, no schema change — the v10 shape, which also
  /// exists purely to hand an existing install a new index.
  ///
  /// `calendar_event_skips` and `calendar_event_absences` accumulate
  /// tombstones forever by design, and both services read every live row at
  /// startup and after every event delete. The two covering `(event_id, day)
  /// WHERE is_deleted = 0` indexes turn those scans into index-only reads; see
  /// [DatabaseIndexes.createCalendarDeltaIndexes] for why the occurrence table
  /// deliberately gets none.
  ///
  /// No `DROP INDEX` first, unlike v27: these are new names, not a
  /// redefinition of an existing index, and `CREATE INDEX IF NOT EXISTS` makes
  /// the step idempotent.
  ///
  /// Frozen at the v31 shape, **not** a call to
  /// [DatabaseIndexes.createCalendarDeltaIndexes]. That helper follows the
  /// live schema: v37 widened the absences index to `(event_id, day, status)`,
  /// and `status` does not exist until the v37 step runs, so calling it from
  /// here made every upgrade from v30 or older die with "no such column:
  /// status". v37 drops this index and recreates it in the wide shape.
  Future<void> _migrateV30ToV31(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_calendar_event_skips_active '
      'ON calendar_event_skips(event_id, day) WHERE is_deleted = 0',
    );
    await _db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_calendar_event_absences_active '
      'ON calendar_event_absences(event_id, day) WHERE is_deleted = 0',
    );
  }

  /// v31 → v32: adds `vocabularies` and `vocabulary_items`, the user-defined
  /// suggestion lists behind editor autocomplete.
  ///
  /// Two brand-new tables, so the v29 shape applies to both: the five CRDT
  /// columns are the plain Notes/Folders block with no `DEFAULT ''` deviation
  /// on the identity columns, and no backfill is needed. Every row is stamped
  /// by `VocabularyDao` from the moment the tables exist.
  ///
  /// Terms are rows rather than a delimited blob on the parent because any
  /// delimiter is a term someone eventually types, and because per-row identity
  /// is what survives a list being re-saved.
  ///
  /// No index, including none on `vocabulary_items.vocabulary_id`: both tables
  /// are read in full into the `Vocabularies` facade at first use and the
  /// suggestion path then matches in memory — the same reasoning as
  /// `calendar_event_templates` in v29. `PRIMARY KEY (id)` already covers the
  /// point lookup, and the only `vocabulary_id` filter runs inside a save, over
  /// a table holding hundreds of rows at most.
  ///
  /// The DDL is frozen at this version and must never be re-derived from the
  /// live Drift declaration. Idempotent by `CREATE TABLE IF NOT EXISTS`.
  Future<void> _migrateV31ToV32(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS vocabularies (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        is_enabled INTEGER NOT NULL DEFAULT 1,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        hlc_timestamp TEXT NOT NULL,
        device_id TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER NULL
      )
    ''');

    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS vocabulary_items (
        id TEXT NOT NULL PRIMARY KEY,
        vocabulary_id TEXT NOT NULL,
        term TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        hlc_timestamp TEXT NOT NULL,
        device_id TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER NULL
      )
    ''');
  }

  /// v32 → v33: `calendar_categories.is_hidden`, the archive flag behind
  /// retiring a category without deleting it.
  ///
  /// One `ALTER TABLE … ADD COLUMN` with a default, guarded by
  /// `PRAGMA table_info` so a partial-upgrade re-run cannot fail — the v19 /
  /// v26 shape, and no `CHECK` clause for the same reason those omit one.
  /// The create path comes from the Drift declaration via `createAll`, which
  /// `schema_parity_test` is what keeps honest.
  ///
  /// Deliberately a plain column: `calendar_categories` carries no CRDT
  /// fields today, and giving it `hlc_timestamp` / `device_id` / `version`
  /// belongs to the cloud-sync roadmap's category phase rather than riding in
  /// on a hide flag. One concern per migration.
  ///
  /// Existing rows default to visible, which is what they were, so there is
  /// no backfill and an older backup restores everything visible.
  Future<void> _migrateV32ToV33(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db
              .customSelect('PRAGMA table_info(calendar_categories)')
              .get())
        row.read<String>('name'),
    };
    if (!existing.contains('is_hidden')) {
      await _db.customStatement(
        'ALTER TABLE calendar_categories ADD COLUMN is_hidden INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  /// v33 → v34: `calendar_events.show_in_day_rail`, the per-event override for
  /// membership in the day-cell rail.
  ///
  /// The one column in this schema that is a **nullable** bool, and
  /// deliberately so: the feature is tri-state. NULL means *auto* — the event
  /// is in the rail exactly when presence tracking applies to it — while
  /// `1` forces it in and `0` forces it out. A `NOT NULL DEFAULT 0` would
  /// collapse auto into "never" and force a backfill that has no correct
  /// answer, so the column ships without a default and every pre-v34 row keeps
  /// reading as auto. No backfill for the same reason.
  ///
  /// `PRAGMA table_info` guard, one `ALTER TABLE`, no `CHECK` — the v19 / v26 /
  /// v33 shape, re-runnable after a partial upgrade. The create path comes
  /// from the Drift declaration via `createAll`, which `schema_parity_test`
  /// holds to the same nullable/no-default shape.
  ///
  /// `calendar_event_templates` deliberately does **not** get the column: a
  /// template-stamped event lands on NULL = auto, which is the right default,
  /// and the template DDL stays frozen at its v29 shape.
  Future<void> _migrateV33ToV34(Migrator m, GeneratedDatabase db) async {
    final existing = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!existing.contains('show_in_day_rail')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN show_in_day_rail INTEGER',
      );
    }
  }

  /// v34 → v35: adds `calendar_filter_presets`, the saved calendar filters.
  ///
  /// A brand-new table, so the v29/v30 shape applies unchanged: the five CRDT
  /// columns with no `DEFAULT ''` deviation on the identity columns (nothing
  /// existing has to be satisfied, so every insert must stamp them or fail),
  /// and no backfill — every install upgrades to "no saved filters", which is
  /// exactly what was true before the feature existed.
  ///
  /// No index. The table holds a handful of rows, is read wholesale by
  /// `FilterPresetService`, and its only lookups are by primary key — the same
  /// reasoning `calendar_event_templates` records.
  ///
  /// The whole filter set lives in one `filters` TEXT column rather than a
  /// column per axis; see the table declaration for why. The DDL is frozen at
  /// this version and must never be re-derived from the live Drift
  /// declaration. Idempotent by `CREATE TABLE IF NOT EXISTS`.
  Future<void> _migrateV34ToV35(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS calendar_filter_presets (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        filters TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        hlc_timestamp TEXT NOT NULL,
        device_id TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER NULL
      )
    ''');
  }

  /// v35 → v36: indexes only, no schema change — the v25/v31 shape, which
  /// also exists purely to hand an existing install a new index.
  ///
  /// `idx_notes_ltitle` backs the wiki-link resolver: `[[note]]` names a note
  /// without a folder, so `NoteDao.getNotesByTitle` looks a title up across
  /// every folder and the folder-led `idx_notes_folder_ltitle` cannot help it.
  /// Without this index every link tap would scan `notes`; see
  /// [DatabaseIndexes.createNoteTitleIndex] for why the expression is spelled
  /// exactly like the folder index's second column.
  ///
  /// No `DROP INDEX` first, unlike v27: this is a new name, not a redefinition
  /// of an existing index. Fresh installs already have it because
  /// `createAllIndexes` calls the same method, and `CREATE INDEX IF NOT
  /// EXISTS` makes the step idempotent either way. No data is read or written.
  Future<void> _migrateV35ToV36(Migrator m, GeneratedDatabase db) async {
    await DatabaseIndexes(_db).createNoteTitleIndex();
  }

  /// v36 → v37: per-event **assume-absent** presence defaults, plus the status
  /// an explicit presence mark now carries.
  ///
  /// Four columns across three tables, each with the `PRAGMA table_info`
  /// guard and a single `ALTER TABLE … ADD COLUMN` — the v19 / v26 / v33 / v34
  /// shape, no `CHECK` for the same reason those omit one, and idempotent by
  /// construction so a partial upgrade can re-run.
  ///
  /// `calendar_events.assume_absent` inverts the presence default for one
  /// event: `NOT NULL DEFAULT 0` means every existing event keeps the implicit
  /// attendance v26 shipped, so there is no backfill.
  /// `assume_absent_from` is the optional date-only-UTC lower bound and ships
  /// nullable with no default — NULL means "the whole event", which is the
  /// only thing a pre-v37 row could have meant.
  ///
  /// `calendar_event_absences.status` retires the implicit reading of a live
  /// row. Before v37 a row could only mean "missed", so `DEFAULT 'missed'`
  /// backfills every existing row with exactly what it already said and no
  /// `UPDATE` is needed. `calendar_event_templates.assume_absent` carries the
  /// flag onto stamped-out events; templates deliberately have no from-date
  /// column.
  ///
  /// The index swap is the `_migrateV26ToV27` drop-then-recreate idiom:
  /// `idx_calendar_event_absences_active` is **redefined**, not added, because
  /// `getActiveKeys` now projects `status` too and a two-column index would
  /// stop covering the read. `CREATE INDEX IF NOT EXISTS` alone cannot
  /// redefine an existing name, so the drop has to come first; the skips index
  /// is untouched and the recreate is a no-op for it.
  Future<void> _migrateV36ToV37(Migrator m, GeneratedDatabase db) async {
    final eventColumns = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!eventColumns.contains('assume_absent')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN assume_absent INTEGER NOT NULL DEFAULT 0',
      );
    }
    if (!eventColumns.contains('assume_absent_from')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events ADD COLUMN assume_absent_from INTEGER',
      );
    }

    final absenceColumns = <String>{
      for (final row
          in await _db
              .customSelect('PRAGMA table_info(calendar_event_absences)')
              .get())
        row.read<String>('name'),
    };
    if (!absenceColumns.contains('status')) {
      await _db.customStatement(
        "ALTER TABLE calendar_event_absences ADD COLUMN status TEXT NOT NULL DEFAULT 'missed'",
      );
    }

    final templateColumns = <String>{
      for (final row
          in await _db
              .customSelect('PRAGMA table_info(calendar_event_templates)')
              .get())
        row.read<String>('name'),
    };
    if (!templateColumns.contains('assume_absent')) {
      await _db.customStatement(
        'ALTER TABLE calendar_event_templates ADD COLUMN assume_absent INTEGER NOT NULL DEFAULT 0',
      );
    }

    await _db.customStatement(
      'DROP INDEX IF EXISTS idx_calendar_event_absences_active',
    );
    await DatabaseIndexes(_db).createCalendarDeltaIndexes();
  }

  /// v37 → v38: repairs databases stamped **37 by an intermediate build**.
  ///
  /// While v37 was being written, a build shipped to a device with the
  /// presence default spelled as one `presence_default TEXT DEFAULT 'present'`
  /// column on `calendar_events` and `calendar_event_templates` instead of the
  /// `assume_absent` + `assume_absent_from` pair that landed. Such a database
  /// already reads as 37, so `_migrateV36ToV37` never runs for it and every
  /// event query fails on the missing column — the service swallows that into
  /// an empty list, which is "all my events are gone" with the rows intact.
  ///
  /// Two halves, both guarded on `PRAGMA table_info` so a correct v37 database
  /// passes through untouched:
  /// 1. re-run [_migrateV36ToV37] — it is idempotent by construction, so it
  ///    adds exactly what that shape lacks (the status column and the index
  ///    were already in their final form there);
  /// 2. where the stray column exists, carry an `'absent'` value into
  ///    `assume_absent` and drop it. `DROP COLUMN` needs SQLite ≥ 3.35; the
  ///    bundled library is 3.50+, and the upgrade tests already rely on it.
  Future<void> _migrateV37ToV38(Migrator m, GeneratedDatabase db) async {
    await _migrateV36ToV37(m, db);
    for (final table in const ['calendar_events', 'calendar_event_templates']) {
      final columns = <String>{
        for (final row
            in await _db.customSelect('PRAGMA table_info($table)').get())
          row.read<String>('name'),
      };
      if (!columns.contains('presence_default')) continue;
      await _db.customStatement(
        "UPDATE $table SET assume_absent = 1 WHERE presence_default = 'absent'",
      );
      await _db.customStatement(
        'ALTER TABLE $table DROP COLUMN presence_default',
      );
    }
  }

  /// v38 → v39: `notes.label` and `folders.label`, the one optional colour
  /// label a note or folder can carry.
  ///
  /// Two `ALTER TABLE … ADD COLUMN` statements with a default, each guarded by
  /// `PRAGMA table_info` so a partial upgrade can be re-run — the v19 / v26 /
  /// v33 shape. The create path comes from the Drift declarations via
  /// `createAll`, which `schema_parity_test` holds to the same shape.
  ///
  /// `NOT NULL DEFAULT 0` rather than nullable: there is no third state. An
  /// item either carries a label or it does not, and "no label" is
  /// [ItemLabel.none] = 0, which is exactly what every pre-v39 row meant — so
  /// there is no backfill, and an older backup restores everything unlabelled.
  ///
  /// No index. The column is read as part of the row the browser already
  /// selects and is never a predicate: labels sort nothing and filter nothing
  /// in this phase, so an index would cost writes and buy no read.
  Future<void> _migrateV38ToV39(Migrator m, GeneratedDatabase db) async {
    for (final table in const ['notes', 'folders']) {
      final columns = <String>{
        for (final row
            in await _db.customSelect('PRAGMA table_info($table)').get())
          row.read<String>('name'),
      };
      if (columns.contains('label')) continue;
      await _db.customStatement(
        'ALTER TABLE $table ADD COLUMN label INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  /// v39 → v40: event alerts — `calendar_event_alerts`, `alert_registrations`
  /// and the one flag on `calendar_events` that says an event exists only
  /// until its alarm is acknowledged.
  ///
  /// Two brand-new tables and one guarded column, so it is the v29/v30 shape
  /// plus the v19/v33/v39 one:
  ///
  /// - `calendar_event_alerts` carries the five CRDT columns with **no**
  ///   `DEFAULT ''` on the identity pair — a new table, so every insert must
  ///   stamp them, the `calendar_event_skips` rule rather than the artifact
  ///   v27 had to leave on `calendar_events`.
  /// - `alert_registrations` carries **none** of them, deliberately: it
  ///   mirrors what this device's operating system currently holds, is never
  ///   exported or synced, and is rebuilt from scratch by any reconcile.
  /// - `remove_after_alert` is an `ALTER TABLE` guarded by `PRAGMA table_info`
  ///   so a partial upgrade can be re-run. `NOT NULL DEFAULT 0` needs no
  ///   backfill: an event that could not have an alarm could not be removed by
  ///   one either.
  ///
  /// No backfill anywhere else, and no backup version bump — an older archive
  /// simply has no alerts, which is what those installs had.
  ///
  /// The DDL is frozen at this version and must never be re-derived from the
  /// live Drift declarations. Idempotent by `CREATE TABLE IF NOT EXISTS`, the
  /// column guard, and `DatabaseIndexes.createAlertIndexes`' own
  /// `IF NOT EXISTS` — which is the same method `createAllIndexes` calls, so
  /// an upgraded database and a fresh one cannot end up with different index
  /// definitions.
  Future<void> _migrateV39ToV40(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS calendar_event_alerts (
        id TEXT NOT NULL PRIMARY KEY,
        event_id TEXT NOT NULL,
        mode TEXT NOT NULL DEFAULT 'notify',
        offset_minutes INTEGER NOT NULL DEFAULT 0,
        days_before INTEGER NOT NULL DEFAULT 0,
        day_minute INTEGER NULL,
        sound TEXT NULL,
        enabled INTEGER NOT NULL DEFAULT 1,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        hlc_timestamp TEXT NOT NULL,
        device_id TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER NULL
      )
    ''');

    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS alert_registrations (
        os_id INTEGER NOT NULL PRIMARY KEY,
        alert_id TEXT NOT NULL,
        event_id TEXT NOT NULL,
        day INTEGER NOT NULL,
        fire_at INTEGER NOT NULL,
        kind TEXT NOT NULL DEFAULT 'scheduled',
        state TEXT NOT NULL DEFAULT 'pending',
        backend TEXT NOT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL
      )
    ''');

    final eventColumns = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!eventColumns.contains('remove_after_alert')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events '
        'ADD COLUMN remove_after_alert INTEGER NOT NULL DEFAULT 0',
      );
    }

    await DatabaseIndexes(_db).createAlertIndexes();
  }

  /// v40 → v41: adds `overview_views`, the overview's saved lists.
  ///
  /// The v35 step's shape exactly — a brand-new table born with the CRDT
  /// block and no `DEFAULT ''` on the identity pair, no backfill (every
  /// install upgrades to "no saved views"), no index (a handful of rows read
  /// wholesale by `OverviewViewService`, looked up only by primary key), the
  /// whole view in one `payload` TEXT column. The DDL is frozen at this
  /// version and must never be re-derived from the live Drift declaration.
  /// Idempotent by `CREATE TABLE IF NOT EXISTS`.
  Future<void> _migrateV40ToV41(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS overview_views (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL,
        payload TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        hlc_timestamp TEXT NOT NULL,
        device_id TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER NULL
      )
    ''');
  }

  /// v41 → v42: category alerts and digests — `calendar_category_alerts`,
  /// `event_digests`, the per-event opt-out on `calendar_events` and the
  /// registry's `source`.
  ///
  /// Two brand-new tables and two guarded columns, the v40 step's shape:
  ///
  /// - `calendar_category_alerts` is the `calendar_event_alerts` row keyed by
  ///   `category_id`, with the CRDT block and **no** `DEFAULT ''` on the
  ///   identity pair. It carries the block although `calendar_categories` does
  ///   not: the alert is user data that must merge, and it references its
  ///   category by the stable id, built-ins included.
  /// - `event_digests` is the v41 `overview_views` shape plus `enabled` — one
  ///   `payload` blob through one codec.
  /// - `calendar_events.category_alerts` and `alert_registrations.source` are
  ///   `ALTER TABLE`s guarded by `PRAGMA table_info`. Neither needs a backfill:
  ///   every existing event already inherited nothing, which `1` (inherit)
  ///   reads the same as while no category has an alert, and every existing
  ///   registration was armed for an event's own alert.
  ///
  /// The index goes through its own creator rather than `createAlertIndexes`,
  /// which the v40 step calls before this table exists. No backup version
  /// bump — both tables travel under keys an older archive simply lacks.
  ///
  /// The DDL is frozen at this version and must never be re-derived from the
  /// live Drift declarations. Idempotent by `CREATE TABLE IF NOT EXISTS`, the
  /// column guards and the creator's own `IF NOT EXISTS`.
  Future<void> _migrateV41ToV42(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS calendar_category_alerts (
        id TEXT NOT NULL PRIMARY KEY,
        category_id TEXT NOT NULL,
        mode TEXT NOT NULL DEFAULT 'notify',
        offset_minutes INTEGER NOT NULL DEFAULT 0,
        days_before INTEGER NOT NULL DEFAULT 0,
        day_minute INTEGER NULL,
        sound TEXT NULL,
        enabled INTEGER NOT NULL DEFAULT 1,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        hlc_timestamp TEXT NOT NULL,
        device_id TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER NULL
      )
    ''');

    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS event_digests (
        id TEXT NOT NULL PRIMARY KEY,
        name TEXT NOT NULL DEFAULT '',
        payload TEXT NOT NULL,
        enabled INTEGER NOT NULL DEFAULT 1,
        sort_order INTEGER NOT NULL DEFAULT 0,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        hlc_timestamp TEXT NOT NULL,
        device_id TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER NULL
      )
    ''');

    final eventColumns = <String>{
      for (final row
          in await _db.customSelect('PRAGMA table_info(calendar_events)').get())
        row.read<String>('name'),
    };
    if (!eventColumns.contains('category_alerts')) {
      await _db.customStatement(
        'ALTER TABLE calendar_events '
        'ADD COLUMN category_alerts INTEGER NOT NULL DEFAULT 1',
      );
    }

    final registrationColumns = <String>{
      for (final row
          in await _db
              .customSelect('PRAGMA table_info(alert_registrations)')
              .get())
        row.read<String>('name'),
    };
    if (!registrationColumns.contains('source')) {
      await _db.customStatement(
        'ALTER TABLE alert_registrations '
        "ADD COLUMN source TEXT NOT NULL DEFAULT 'event'",
      );
    }

    await DatabaseIndexes(_db).createCategoryAlertIndexes();
  }

  /// The eighteen tables that sync, by SQL name — the readiness record's §3.
  /// `alert_registrations`, `sync_metadata`, `user_settings`, `public_holidays`
  /// and `sync_outbox` stay device-local and are absent on purpose.
  static const _syncedTables = [
    'folders',
    'notes',
    'content_chunks',
    'calendar_events',
    'calendar_event_absences',
    'calendar_event_occurrences',
    'calendar_event_skips',
    'calendar_event_templates',
    'calendar_event_alerts',
    'event_digests',
    'calendar_category_alerts',
    'calendar_filter_presets',
    'overview_views',
    'vocabularies',
    'vocabulary_items',
    'calendar_categories',
    'counters',
    'counter_values',
  ];

  /// v42→v43: sync readiness. Every synced table can name its owner, the last
  /// three without the CRDT block get it, and the change feed exists. Purely
  /// local — nothing reads `owner_id` or `sync_outbox` yet.
  ///
  /// `calendar_categories`, `counters` and `counter_values` take the
  /// `calendar_events` v27 shape: populated tables, so `ADD COLUMN NOT NULL`
  /// needs the `''` default on the identity pair, mirrored by the Drift
  /// declarations. One backfill per table stamps a single migration-moment HLC
  /// on every existing row, because this device can no longer order their past
  /// edits; `version 1` / `is_deleted 0` make each a live, never-merged row.
  ///
  /// `owner_id` lands NULL everywhere: a row has no owner until sync binds an
  /// account, and the binding decides who.
  ///
  /// `idx_counter_values_counter` was full since v6 and is dropped by name
  /// before the shared creator rebuilds it partial; `IF NOT EXISTS` alone would
  /// leave upgraders on the old definition under the same name.
  ///
  /// The repair: `FolderDao.softDeleteFolderWithDescendants` bound `deleted_at`
  /// and `updated_at` as milliseconds where Drift stores seconds. A stored
  /// value above 10^12 can only be milliseconds — as seconds it is the year
  /// 33658, as milliseconds 2001, before this app existed — so dividing it is
  /// exact and leaves nothing a second run would match.
  ///
  /// The FTS rebuild: before this version a rename re-indexed `notes_fts`
  /// (`content=notes`) with `INSERT OR REPLACE` after the row was rewritten,
  /// which left the old title's tokens behind, and the `'delete'` command
  /// `NoteDao` now issues assumes a consistent index. One rebuild from
  /// `notes` makes it so; it is guarded on the table existing, since older
  /// shapes in the upgrade chain may not have it.
  ///
  /// The DDL is frozen at this version. Idempotent throughout: `PRAGMA
  /// table_info` guards every ALTER, the backfill is scoped to
  /// `hlc_timestamp = ''`, the index swap is drop-then-create, the repair is
  /// thresholded and a rebuild of a consistent index changes nothing.
  Future<void> _migrateV42ToV43(Migrator m, GeneratedDatabase db) async {
    for (final table in ['calendar_categories', 'counters', 'counter_values']) {
      final existing = await _columnsOf(table);
      if (!existing.contains('hlc_timestamp')) {
        await _db.customStatement(
          "ALTER TABLE $table ADD COLUMN hlc_timestamp TEXT NOT NULL DEFAULT ''",
        );
      }
      if (!existing.contains('device_id')) {
        await _db.customStatement(
          "ALTER TABLE $table ADD COLUMN device_id TEXT NOT NULL DEFAULT ''",
        );
      }
      if (!existing.contains('version')) {
        await _db.customStatement(
          'ALTER TABLE $table ADD COLUMN version INTEGER NOT NULL DEFAULT 1',
        );
      }
      if (!existing.contains('is_deleted')) {
        await _db.customStatement(
          'ALTER TABLE $table ADD COLUMN is_deleted INTEGER NOT NULL DEFAULT 0',
        );
      }
      if (!existing.contains('deleted_at')) {
        await _db.customStatement(
          'ALTER TABLE $table ADD COLUMN deleted_at INTEGER',
        );
      }
      await _db.customStatement(
        'UPDATE $table SET hlc_timestamp = ?, device_id = ?, version = 1 '
        "WHERE hlc_timestamp = ''",
        [_db.migrationBackfillHlc(), _db.deviceId],
      );
    }

    for (final table in _syncedTables) {
      if (!(await _columnsOf(table)).contains('owner_id')) {
        await _db.customStatement(
          'ALTER TABLE $table ADD COLUMN owner_id TEXT',
        );
      }
    }

    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS sync_outbox (
        table_name TEXT NOT NULL,
        row_key TEXT NOT NULL,
        hlc TEXT NOT NULL,
        op TEXT NOT NULL,
        enqueued_at INTEGER NOT NULL,
        PRIMARY KEY (table_name, row_key)
      )
    ''');

    await _db.customStatement(
      'DROP INDEX IF EXISTS idx_counter_values_counter',
    );
    final indexes = DatabaseIndexes(_db);
    await indexes.createCounterIndexes();
    await indexes.createCategoryIndexes();

    for (final table in ['folders', 'notes']) {
      await _db.customStatement(
        'UPDATE $table SET deleted_at = deleted_at / 1000 '
        'WHERE deleted_at > 1000000000000',
      );
      await _db.customStatement(
        'UPDATE $table SET updated_at = updated_at / 1000 '
        'WHERE updated_at > 1000000000000',
      );
    }

    final fts = await _db
        .customSelect(
          "SELECT 1 FROM sqlite_master WHERE type = 'table' "
          "AND name = 'notes_fts'",
        )
        .get();
    if (fts.isNotEmpty) {
      await _db.customStatement(
        "INSERT INTO notes_fts(notes_fts) VALUES('rebuild')",
      );
    }
  }

  /// v43→v44: category profiles — `calendar_category_profiles`, the
  /// `calendar_category_alerts` row shape keyed by category with the kind and
  /// its overrides in place of the alert's columns. No data moves: a category
  /// without a profile reads as `custom` with nothing overridden, which is
  /// what every category was before this version.
  ///
  /// The table is born with v43's `owner_id`, because the v43 step's ALTER
  /// loop is frozen at the eighteen tables it shipped with and never reaches
  /// this one. No backup version bump here; the archive's key lands with the
  /// service.
  ///
  /// The DDL is frozen at this version and must never be re-derived from the
  /// live Drift declarations. Idempotent by `CREATE TABLE IF NOT EXISTS` and
  /// the creator's own `IF NOT EXISTS`.
  Future<void> _migrateV43ToV44(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS calendar_category_profiles (
        id TEXT NOT NULL PRIMARY KEY,
        category_id TEXT NOT NULL,
        kind TEXT NOT NULL DEFAULT 'custom',
        area TEXT NULL,
        measure TEXT NULL,
        nominal_minutes INTEGER NULL,
        mark_verb TEXT NULL,
        marks_new INTEGER NULL,
        assume_absent_new INTEGER NULL,
        counts_hours INTEGER NULL,
        target_kind TEXT NULL,
        target_value INTEGER NULL,
        target_period TEXT NULL,
        created_at INTEGER NOT NULL,
        updated_at INTEGER NOT NULL,
        hlc_timestamp TEXT NOT NULL,
        device_id TEXT NOT NULL,
        version INTEGER NOT NULL DEFAULT 1,
        is_deleted INTEGER NOT NULL DEFAULT 0,
        deleted_at INTEGER NULL,
        owner_id TEXT NULL
      )
    ''');

    await DatabaseIndexes(_db).createCategoryProfileIndexes();
  }

  /// v44→v45: tombstones every live skip row whose event is a one-time rule.
  /// Before this version no surface could cancel a one-off, so every such row
  /// is a leftover of a series once converted to a single event: the editor
  /// never cleared them, and `occursOnUtcDay` ignored skips on a one-off.
  /// Since a skip applies to a one-off (decision B of the analytics record)
  /// they would hide the event with no way back.
  ///
  /// `'oneTime'` is the persisted `rule_kind` string, matched exactly: an
  /// unknown kind a newer build wrote also decodes as one-time here, and its
  /// skips belong to a real series. The tombstone is the DAO's unskip —
  /// `is_deleted = 1`, `deleted_at`, `version + 1` — under one stamp minted
  /// as the v43 backfill mints its own; Drift stores the timestamps as unix
  /// seconds.
  ///
  /// Unlike a backfill, the sweep is this device's edit: each swept row is
  /// queued as a tombstone, so the space's still-live copy loses to it — a
  /// device installed fresh at v45 runs no migration and would otherwise
  /// pull the skip back live and hide its one-off for good. The outbox entry
  /// is `CrdtWrite.enqueueMany`'s byte for byte (the `dayRowKey` expression
  /// of `synced_tables.dart`, op `tombstone`, `enqueued_at` in unix seconds,
  /// the newer stamp winning a key already queued), selected by the step's
  /// own stamp, so a rerun, which sweeps nothing, queues nothing.
  ///
  /// Frozen at this version. Idempotent: a tombstoned row is never matched
  /// again.
  Future<void> _migrateV44ToV45(Migrator m, GeneratedDatabase db) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    final stamp = _db.migrationBackfillHlc();
    await _db.customStatement(
      'UPDATE calendar_event_skips '
      'SET is_deleted = 1, deleted_at = ?, updated_at = ?, '
      'version = version + 1, hlc_timestamp = ?, device_id = ? '
      'WHERE is_deleted = 0 AND event_id IN '
      "(SELECT id FROM calendar_events WHERE rule_kind = 'oneTime')",
      [now, now, stamp, _db.deviceId],
    );
    await _db.customStatement(
      'INSERT INTO sync_outbox (table_name, row_key, hlc, op, enqueued_at) '
      "SELECT 'calendar_event_skips', event_id || '|' || (day * 1000), "
      "hlc_timestamp, 'tombstone', ? FROM calendar_event_skips "
      'WHERE is_deleted = 1 AND hlc_timestamp = ? '
      'ON CONFLICT (table_name, row_key) DO UPDATE SET hlc = excluded.hlc, '
      'op = excluded.op, enqueued_at = excluded.enqueued_at '
      'WHERE excluded.hlc > sync_outbox.hlc',
      [now, stamp],
    );
  }

  /// v45→v46: content-defined chunks. `content_chunks.content_hash` holds the
  /// SHA-256 a chunk is diffed by (and, once chunks travel, identified by);
  /// NULL marks a legacy fixed slice. No data moves: a legacy note is re-cut
  /// on its next body save, never here — a step rewriting every body would
  /// make the first launch pay for every note at once. Local-only, so
  /// `syncSchemaVersion` stays at 45 (`docs/scalability-roadmap.md` §5.2 S4).
  ///
  /// Frozen at this version. Idempotent by the column guard and the index's
  /// `IF NOT EXISTS`.
  Future<void> _migrateV45ToV46(Migrator m, GeneratedDatabase db) async {
    if (!(await _columnsOf('content_chunks')).contains('content_hash')) {
      await _db.customStatement(
        'ALTER TABLE content_chunks ADD COLUMN content_hash TEXT',
      );
    }
    await DatabaseIndexes(_db).createChunkHashIndex();
  }

  /// v46→v47: storage hygiene (D13). A tombstoned note's chunks are deleted
  /// from now on, so the step purges the ones every earlier build left
  /// behind in one pass over `content_chunks`: the chunks of notes that are
  /// not live, and the tombstoned chunks of live notes. Local-only, so
  /// `syncSchemaVersion` stays at 45 (`docs/scalability-roadmap.md` §5.7
  /// S16).
  ///
  /// One exception: a live note that claims text (`content_length > 0`) but
  /// has no live chunk keeps its tombstoned ones. A half-applied per-chunk
  /// sync of an older build left such notes; their text reads as empty
  /// today but is still on disk, and the purge would lose it for good.
  ///
  /// The purge runs while the partial chunk index still stands — it answers
  /// the exception's "no live chunk" lookup, and the tombstoned rows, most of
  /// what the purge removes, were never in it. The index then comes back
  /// full: a full
  /// index serves a `note_id` lookup whatever the query binds for
  /// `is_deleted`. The outbox gains the index its push order reads in;
  /// `idx_notes_folder` and `idx_folders_parent` go, strict prefixes of the
  /// position indexes under the same predicate.
  ///
  /// Frozen at this version: the index SQL is inlined, the same spelling as
  /// `DatabaseIndexes`' fresh-install definitions. Idempotent: a re-run
  /// finds nothing to purge, and every index statement is guarded.
  Future<void> _migrateV46ToV47(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement(
      'DELETE FROM content_chunks '
      'WHERE note_id NOT IN (SELECT id FROM notes WHERE is_deleted = 0) '
      'OR (is_deleted = 1 AND note_id NOT IN ('
      'SELECT n.id FROM notes n '
      'WHERE n.is_deleted = 0 AND n.content_length > 0 '
      'AND NOT EXISTS (SELECT 1 FROM content_chunks c '
      'WHERE c.note_id = n.id AND c.is_deleted = 0)))',
    );
    await _db.customStatement('DROP INDEX IF EXISTS idx_chunks_note_index');
    await _db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_content_chunks_note '
      'ON content_chunks(note_id, chunk_index)',
    );
    await _db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_sync_outbox_order '
      'ON sync_outbox(hlc, table_name, row_key)',
    );
    await _db.customStatement('DROP INDEX IF EXISTS idx_notes_folder');
    await _db.customStatement('DROP INDEX IF EXISTS idx_folders_parent');
  }

  /// v47→v48: the device-local body search index (`docs/scalability-roadmap.md`
  /// §5.5 S11) — the ledger, and the contentless FTS5 trigram table it keys.
  /// Both are derived and start empty; the indexer fills them lazily after
  /// launch, so the step reads no body. Local-only: `syncSchemaVersion`
  /// stays at 45.
  ///
  /// The virtual table is created defensively: a SQLite built without the
  /// trigram tokenizer refuses it, and the step must still land, so the
  /// failure is swallowed and the table's absence is what the indexer reads
  /// as "search the old way".
  ///
  /// Frozen at this version: raw DDL, never [DatabaseIndexes]'s live
  /// creator. Idempotent by `IF NOT EXISTS`.
  Future<void> _migrateV47ToV48(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement(
      'CREATE TABLE IF NOT EXISTS note_search_ledger ('
      'note_rowid INTEGER PRIMARY KEY, note_id TEXT NOT NULL, '
      'indexed_hlc TEXT NOT NULL, fingerprint TEXT NOT NULL)',
    );
    try {
      await _db.customStatement(
        'CREATE VIRTUAL TABLE IF NOT EXISTS note_body_fts USING fts5(body, '
        "tokenize='trigram case_sensitive 1', content='', "
        'contentless_delete=1)',
      );
    } catch (e) {
      debugPrint('[DatabaseMigrations] v48 body index unavailable: $e');
    }
  }

  /// v48→v49: counter values become PN-counters (D8 A,
  /// `docs/scalability-roadmap.md` §5.7 S20). `epoch_hlc`, `epoch_value` and
  /// `shards` join `counter_values`, and every existing row becomes the epoch
  /// of its own last write — `epoch_value = value` under the row's own stamp,
  /// no shards — so no number changes and the first merge with another
  /// device's legacy envelope of the same write meets an equal epoch.
  /// `syncSchemaVersion` stays at 45: an older build reads `value` and
  /// ignores the new keys.
  ///
  /// Then `idx_counter_values_note`, which the note-delete cascade reads by,
  /// and the one-off sweep of the per-note values every earlier build left
  /// live under a tombstoned note — `CounterDao.sweepOrphanValues`' rule: only
  /// a value stamped below its note's tombstone, tombstoned under the note's
  /// own stamp, device and `deleted_at`, so a value another device wrote
  /// after the delete — on a note its newer edit brings back — still outranks
  /// it everywhere. Each swept row is queued at that stamp (the v45 entry
  /// shape: op `tombstone`, `enqueued_at` in unix seconds, the newer stamp
  /// winning a key already queued), the entries written first, while the
  /// rows still match. A note that is missing rather than tombstoned is not
  /// evidence of a delete: on a bound database its row may simply not have
  /// been pulled yet.
  ///
  /// Frozen at this version: the index and the sweep are inlined. Idempotent:
  /// each column and the index are guarded, the backfill runs only in the run
  /// that added `epoch_value`, and a swept row is never matched again.
  Future<void> _migrateV48ToV49(Migrator m, GeneratedDatabase db) async {
    final columns = await _columnsOf('counter_values');
    if (!columns.contains('epoch_hlc')) {
      await _db.customStatement(
        "ALTER TABLE counter_values ADD COLUMN epoch_hlc TEXT NOT NULL DEFAULT ''",
      );
    }
    if (!columns.contains('shards')) {
      await _db.customStatement(
        "ALTER TABLE counter_values ADD COLUMN shards TEXT NOT NULL DEFAULT ''",
      );
    }
    if (!columns.contains('epoch_value')) {
      await _db.customStatement(
        'ALTER TABLE counter_values '
        'ADD COLUMN epoch_value INTEGER NOT NULL DEFAULT 0',
      );
      await _db.customStatement(
        'UPDATE counter_values SET epoch_value = value, '
        'epoch_hlc = hlc_timestamp',
      );
    }
    await _db.customStatement(
      'CREATE INDEX IF NOT EXISTS idx_counter_values_note '
      'ON counter_values(note_id) WHERE is_deleted = 0',
    );
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    await _db.customStatement(
      'INSERT INTO sync_outbox (table_name, row_key, hlc, op, enqueued_at) '
      "SELECT 'counter_values', v.counter_id || '|' || v.note_id, "
      "n.hlc_timestamp, 'tombstone', ? "
      'FROM counter_values v JOIN notes n ON n.id = v.note_id '
      "WHERE v.is_deleted = 0 AND v.note_id != '' AND n.is_deleted = 1 "
      'AND n.hlc_timestamp > v.hlc_timestamp '
      'ON CONFLICT (table_name, row_key) DO UPDATE SET hlc = excluded.hlc, '
      'op = excluded.op, enqueued_at = excluded.enqueued_at '
      'WHERE excluded.hlc > sync_outbox.hlc',
      [now],
    );
    await _db.customStatement(
      'UPDATE counter_values SET is_deleted = 1, version = version + 1, '
      '(hlc_timestamp, device_id, deleted_at) = '
      '(SELECT n.hlc_timestamp, n.device_id, n.deleted_at FROM notes n '
      'WHERE n.id = counter_values.note_id) '
      "WHERE is_deleted = 0 AND note_id != '' AND EXISTS "
      '(SELECT 1 FROM notes n WHERE n.id = counter_values.note_id '
      'AND n.is_deleted = 1 '
      'AND n.hlc_timestamp > counter_values.hlc_timestamp)',
    );
  }

  /// v49→v50: quick search on the body index (`docs/scalability-roadmap.md`
  /// §5.5 S12, D6). `notes_fts`, the title-and-preview table every note
  /// write kept in step and nothing has searched since v48, is dropped with
  /// its shadow tables. `note_body_fts` is recreated with the `title` and
  /// `tags` columns the quick search ranks and narrows by, and the ledger is
  /// cleared so the indexer re-projects every note lazily after launch — the
  /// step reads no body. Local-only: `syncSchemaVersion` stays at 45.
  ///
  /// The newest step defining the FTS table, so it shares
  /// [DatabaseIndexes.createBodyFtsTable] with fresh installs, which
  /// swallows a SQLite without the trigram tokenizer as the v48 step does;
  /// the ledger it spells as it stood here, since v57 widened it.
  /// Idempotent: a table that already has the `tags` column is left alone
  /// with its ledger, and the drop is guarded.
  Future<void> _migrateV49ToV50(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('DROP TABLE IF EXISTS notes_fts');
    Set<String> columns;
    try {
      columns = await _columnsOf('note_body_fts');
    } catch (e) {
      debugPrint('[DatabaseMigrations] v50 body index unreadable: $e');
      columns = const {};
    }
    if (columns.contains('tags')) return;
    try {
      await _db.customStatement('DROP TABLE IF EXISTS note_body_fts');
    } catch (e) {
      debugPrint('[DatabaseMigrations] v50 body index not dropped: $e');
    }
    await _db.customStatement(
      'CREATE TABLE IF NOT EXISTS note_search_ledger ('
      'note_rowid INTEGER PRIMARY KEY, note_id TEXT NOT NULL, '
      'indexed_hlc TEXT NOT NULL, fingerprint TEXT NOT NULL)',
    );
    await DatabaseIndexes(_db).createBodyFtsTable();
    await _db.customStatement('DELETE FROM note_search_ledger');
  }

  /// v50→v51: `sync_outbox.republish`, which tells an entry re-sending a
  /// version the space holds from a write this device has not pushed, so a
  /// newer remote overwriting the first files no conflict copy (scalability
  /// record S6). Every entry already queued keeps the default 0 — read as a
  /// real edit, as every entry was before — so the step never hides one.
  /// Local-only: `syncSchemaVersion` stays at 46. Idempotent: guarded by the
  /// column list.
  Future<void> _migrateV50ToV51(Migrator m, GeneratedDatabase db) async {
    if (!(await _columnsOf('sync_outbox')).contains('republish')) {
      await _db.customStatement(
        'ALTER TABLE sync_outbox ADD COLUMN republish INTEGER NOT NULL DEFAULT 0',
      );
    }
  }

  /// v51→v52: `shared_pair` on `calendar_events` and `folders` — the pair a
  /// row is shared into, NULL for every row there is: nothing was ever
  /// shared, and nothing in the app sets it yet
  /// (`docs/cloud-sharing-foundations.md` §3). The mark crosses the wire, so
  /// `syncSchemaVersion` moves to 47 with it; no row is rewritten or queued
  /// by the step. Idempotent: each column guarded by its table's column
  /// list.
  Future<void> _migrateV51ToV52(Migrator m, GeneratedDatabase db) async {
    for (final table in const ['calendar_events', 'folders']) {
      if (!(await _columnsOf(table)).contains('shared_pair')) {
        await _db.customStatement(
          'ALTER TABLE $table ADD COLUMN shared_pair TEXT',
        );
      }
    }
  }

  /// v52→v53: `shared_stamp` beside `shared_pair` on `calendar_events` and
  /// `folders` — the stamp of the write that last set or cleared the mark,
  /// so a merge decides the mark apart from the row
  /// (`docs/cloud-sharing-foundations.md` §3) — and the two partial indexes
  /// over the marked rows. NULL everywhere: a mark set by a v52 build, which
  /// only a test could have, reads as never stamped and yields to any
  /// stamped one. The wire stays 47, which no build shipped without it.
  /// Idempotent: each column guarded by its table's column list, the
  /// indexes by `IF NOT EXISTS`.
  Future<void> _migrateV52ToV53(Migrator m, GeneratedDatabase db) async {
    for (final table in const ['calendar_events', 'folders']) {
      if (!(await _columnsOf(table)).contains('shared_stamp')) {
        await _db.customStatement(
          'ALTER TABLE $table ADD COLUMN shared_stamp TEXT',
        );
      }
    }
    await DatabaseIndexes(_db).createShareMarkIndexes();
  }

  /// v53→v54: the triggers that keep another account's shared rows as their
  /// owner wrote them ([SharedRowFences],
  /// `docs/cloud-sharing-foundations.md` §7). Schema objects only — no row
  /// is read or written, and for a database that holds no shared row each
  /// trigger is one lookup of a key that is not there. Local-only: the wire
  /// stays 47. Idempotent: every one is `IF NOT EXISTS`.
  Future<void> _migrateV53ToV54(Migrator m, GeneratedDatabase db) async {
    await DatabaseIndexes(_db).createSharedRowFences();
  }

  /// v54→v55: the fences again, as they stand now. A fence is created `IF
  /// NOT EXISTS`, so one whose body changed after a database first got it —
  /// the chunk-update fence, which came to look at both ends — would keep
  /// its first body for good on that database, and a fresh install and an
  /// upgraded one would differ. Every fence a database holds is dropped by
  /// name and the current set created. **This is the step to copy whenever
  /// a fence's body changes**: bump the version, drop, create. Schema
  /// objects only; no row is read or written.
  Future<void> _migrateV54ToV55(Migrator m, GeneratedDatabase db) =>
      _recreateSharedRowFences();

  /// Drops every fence a database holds by name and creates the current
  /// set — what a step that changes the fences takes, since each is created
  /// only when absent.
  Future<void> _recreateSharedRowFences() async {
    final held = await _db
        .customSelect(
          "SELECT name FROM sqlite_master WHERE type = 'trigger' "
          "AND name LIKE 'shared\\_fence\\_%' ESCAPE '\\'",
        )
        .get();
    for (final row in held) {
      await _db.customStatement(
        'DROP TRIGGER IF EXISTS "${row.read<String>('name')}"',
      );
    }
    await DatabaseIndexes(_db).createSharedRowFences();
  }

  /// v55→v56: `shared_pair` and `shared_stamp` on `calendar_categories`, the
  /// pair v52 and v53 gave events and folders, with their partial index — a
  /// category becomes a third root of a grant, and every event without a
  /// mark of its own is shared as its live category is
  /// (`docs/cloud-share-surfaces-roadmap.md` §7.1). NULL everywhere: nothing
  /// was ever shared by category. The mark crosses the wire, so
  /// `syncSchemaVersion` moves to 48 with it; no row is rewritten or queued.
  ///
  /// The fences again too ([_recreateSharedRowFences]): `calendar_categories`
  /// joined the shared tables, so a partner's category is fenced like any
  /// shared row, and an event or a template of the person's own cannot take
  /// one. A database that kept the v55 set would differ from a fresh one.
  ///
  /// Idempotent: each column guarded by the column list, the index by `IF
  /// NOT EXISTS`, the fences dropped by name first.
  Future<void> _migrateV55ToV56(Migrator m, GeneratedDatabase db) async {
    final columns = await _columnsOf('calendar_categories');
    for (final column in const ['shared_pair', 'shared_stamp']) {
      if (!columns.contains(column)) {
        await _db.customStatement(
          'ALTER TABLE calendar_categories ADD COLUMN $column TEXT',
        );
      }
    }
    await DatabaseIndexes(_db).createCategoryShareMarkIndex();
    await _recreateSharedRowFences();
  }

  /// v56→v57: `note_search_ledger.tags`, each note's `#tags` as written —
  /// what the tag catalog counts — on the row every path that forgets a
  /// note's words already deletes. NULL on every row the step finds: not
  /// read yet, which the drain fills from the bodies after launch without
  /// touching the FTS table, so the step neither reads a body nor makes a
  /// note stale — re-projecting a whole library over a full FTS table grew
  /// a 300-note database by about 45 %, for nothing the FTS rows lacked.
  /// Local-only: `syncSchemaVersion` stays at 48.
  ///
  /// A database with no ledger at all gets the table as it stands here:
  /// an `ALTER` there would fail the step at every launch. Frozen at this
  /// version: its own DDL, never [DatabaseIndexes.createBodySearchTables].
  /// Idempotent: guarded by the column list.
  Future<void> _migrateV56ToV57(Migrator m, GeneratedDatabase db) async {
    final columns = await _columnsOf('note_search_ledger');
    if (columns.isEmpty) {
      await _db.customStatement(
        'CREATE TABLE IF NOT EXISTS note_search_ledger ('
        'note_rowid INTEGER PRIMARY KEY, note_id TEXT NOT NULL, '
        'indexed_hlc TEXT NOT NULL, fingerprint TEXT NOT NULL, tags TEXT)',
      );
      return;
    }
    if (columns.contains('tags')) return;
    await _db.customStatement(
      'ALTER TABLE note_search_ledger ADD COLUMN tags TEXT',
    );
  }

  /// v57→v58: `vocabularies.by_name_only`, a list offered only when a
  /// placeholder or a scope names it
  /// (`docs/vocabulary-autocomplete-rework-roadmap.md` §4.6, D14). False on
  /// every row the step finds — offered everywhere, as each list was — so
  /// nothing is backfilled, stamped or queued. The field rides the synced
  /// row, read as false where absent: `syncSchemaVersion` stays at 48, since
  /// a build at v57 pausing as outdated would cost more than the list it
  /// would push back offered everywhere, which D14 accepts. The v33 shape:
  /// no `CHECK`, the fresh path from the Drift declaration. Idempotent:
  /// guarded by the column list.
  Future<void> _migrateV57ToV58(Migrator m, GeneratedDatabase db) async {
    if ((await _columnsOf('vocabularies')).contains('by_name_only')) return;
    await _db.customStatement(
      'ALTER TABLE vocabularies '
      'ADD COLUMN by_name_only INTEGER NOT NULL DEFAULT 0',
    );
  }

  /// v58→v59: `calendar_checks` (`docs/calendar-checks-roadmap.md` §4.2), the
  /// `event_digests` row plus `notifies`, born with `owner_id` and the CRDT
  /// block so the slice that joins it to sync changes no column. A new table
  /// and nothing else: no index (fifty rows), no data, nothing stamped or
  /// queued, and `syncSchemaVersion` stays at 48 — the table reaches no
  /// wire until that slice (record W).
  ///
  /// The DDL is frozen at this version and must never be re-derived from the
  /// live Drift declaration; it is what `createAll` makes, written as Drift
  /// writes it — the boolean columns' `CHECK`s and the trailing primary key
  /// included — so a migrated table is a fresh one's to the constraint.
  /// Idempotent by `CREATE TABLE IF NOT EXISTS`.
  Future<void> _migrateV58ToV59(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS "calendar_checks" (
        "id" TEXT NOT NULL,
        "name" TEXT NOT NULL DEFAULT '',
        "payload" TEXT NOT NULL,
        "enabled" INTEGER NOT NULL DEFAULT 1 CHECK ("enabled" IN (0, 1)),
        "notifies" INTEGER NOT NULL DEFAULT 0 CHECK ("notifies" IN (0, 1)),
        "sort_order" INTEGER NOT NULL DEFAULT 0,
        "created_at" INTEGER NOT NULL,
        "updated_at" INTEGER NOT NULL,
        "hlc_timestamp" TEXT NOT NULL,
        "device_id" TEXT NOT NULL,
        "version" INTEGER NOT NULL DEFAULT 1,
        "is_deleted" INTEGER NOT NULL DEFAULT 0 CHECK ("is_deleted" IN (0, 1)),
        "deleted_at" INTEGER NULL,
        "owner_id" TEXT NULL,
        PRIMARY KEY ("id")
      )
    ''');
  }

  /// v59→v60: `calendar_checks` joins the sync
  /// (`docs/calendar-checks-roadmap.md` §4.12). Its writes stamped and
  /// queued nothing until now, so every row already stored is queued here at
  /// the stamp it carries, as the write that stored it would have queued it:
  /// `tombstone` for a deleted row, `upsert` for the rest — the v49 entry
  /// shape, `enqueued_at` in unix seconds. Nothing is stamped: the rows did
  /// not change, and the clock already stood above their stamps.
  ///
  /// Frozen at this version, raw SQL rather than `CrdtWrite`. Idempotent: an
  /// entry already queued for a row moves only to a newer stamp, so a re-run
  /// adds none.
  Future<void> _migrateV59ToV60(Migrator m, GeneratedDatabase db) async {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    // `WHERE true`: without a WHERE, SQLite reads the upsert's `ON` as a
    // join constraint of the SELECT.
    await _db.customStatement(
      'INSERT INTO sync_outbox (table_name, row_key, hlc, op, enqueued_at) '
      "SELECT 'calendar_checks', id, hlc_timestamp, "
      "CASE WHEN is_deleted = 1 THEN 'tombstone' ELSE 'upsert' END, ? "
      'FROM calendar_checks WHERE true '
      'ON CONFLICT (table_name, row_key) DO UPDATE SET hlc = excluded.hlc, '
      'op = excluded.op, enqueued_at = excluded.enqueued_at, republish = 0 '
      'WHERE excluded.hlc > sync_outbox.hlc',
      [now],
    );
  }

  /// v60→v61: `charts` (`docs/note-charts-roadmap.md` §4.2), the
  /// `calendar_checks` row without `enabled` and `notifies`, born with
  /// `owner_id`, the CRDT block and its binding — so this step has no sync
  /// step to follow it (Q). A new table and nothing else: no index (fifty
  /// rows), no data, nothing stamped or queued — the table is empty here,
  /// and every row written into it is queued by the write itself. A chart
  /// holds no value of its own, so nothing is derived or backfilled.
  /// `syncSchemaVersion` stays at 48: a build below the binding pulls no
  /// chart.
  ///
  /// The DDL is frozen at this version and must never be re-derived from the
  /// live Drift declaration; it is what `createAll` makes, written as Drift
  /// writes it — the boolean column's `CHECK` and the trailing primary key
  /// included — so a migrated table is a fresh one's to the constraint.
  /// Idempotent by `CREATE TABLE IF NOT EXISTS`.
  Future<void> _migrateV60ToV61(Migrator m, GeneratedDatabase db) async {
    await _db.customStatement('''
      CREATE TABLE IF NOT EXISTS "charts" (
        "id" TEXT NOT NULL,
        "name" TEXT NOT NULL DEFAULT '',
        "payload" TEXT NOT NULL,
        "sort_order" INTEGER NOT NULL DEFAULT 0,
        "created_at" INTEGER NOT NULL,
        "updated_at" INTEGER NOT NULL,
        "hlc_timestamp" TEXT NOT NULL,
        "device_id" TEXT NOT NULL,
        "version" INTEGER NOT NULL DEFAULT 1,
        "is_deleted" INTEGER NOT NULL DEFAULT 0 CHECK ("is_deleted" IN (0, 1)),
        "deleted_at" INTEGER NULL,
        "owner_id" TEXT NULL,
        PRIMARY KEY ("id")
      )
    ''');
  }
}
