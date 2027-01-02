import 'dart:async';
import 'dart:io';
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:drift/native.dart';
import 'package:path_provider/path_provider.dart';
import 'package:sqlite3/common.dart';
import 'package:sqlite3/sqlite3.dart' show sqlite3;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';
import '../constants/app_constants.dart';
import '../services/database_manager.dart';

import 'tables/folders_table.dart';
import 'tables/notes_table.dart';
import 'tables/content_chunks_table.dart';
import 'tables/sync_metadata_table.dart';
import 'tables/user_settings_table.dart';
import 'tables/counters_table.dart';
import 'tables/counter_values_table.dart';
import 'tables/calendar_events_table.dart';
import 'tables/public_holidays_table.dart';
import 'tables/calendar_categories_table.dart';
import 'tables/event_occurrences_table.dart';
import 'tables/event_absences_table.dart';
import 'tables/event_skips_table.dart';
import 'tables/event_alerts_table.dart';
import 'tables/alert_registrations_table.dart';
import 'tables/calendar_filter_presets_table.dart';
import 'tables/overview_views_table.dart';
import 'tables/calendar_category_alerts_table.dart';
import 'tables/calendar_category_profiles_table.dart';
import 'tables/event_digests_table.dart';
import 'tables/calendar_checks_table.dart';
import 'tables/charts_table.dart';
import 'tables/event_templates_table.dart';
import 'tables/vocabularies_table.dart';
import 'tables/vocabulary_items_table.dart';
import 'tables/sync_outbox_table.dart';
import 'daos/folder_dao.dart';
import 'daos/note_dao.dart';
import 'daos/content_chunk_dao.dart';
import 'daos/sync_dao.dart';
import 'daos/user_settings_dao.dart';
import 'daos/counter_dao.dart';
import 'daos/calendar_event_dao.dart';
import 'daos/public_holiday_dao.dart';
import 'daos/calendar_category_dao.dart';
import 'daos/event_occurrence_dao.dart';
import 'daos/event_absence_dao.dart';
import 'daos/event_template_dao.dart';
import 'daos/filter_preset_dao.dart';
import 'daos/overview_view_dao.dart';
import 'daos/event_skip_dao.dart';
import 'daos/event_alert_dao.dart';
import 'daos/alert_registration_dao.dart';
import 'daos/category_alert_dao.dart';
import 'daos/category_profile_dao.dart';
import 'daos/event_digest_dao.dart';
import 'daos/calendar_check_dao.dart';
import 'daos/chart_dao.dart';
import 'daos/vocabulary_dao.dart';
import 'daos/shared_row_dao.dart';
import 'daos/sync_outbox_dao.dart';
import 'crdt/crdt_write.dart';
import 'crdt/hlc.dart';
import 'database_lifecycle.dart';
import 'loading_interceptor.dart';
import 'migrations/migrations.dart';

part 'database.g.dart';

@DriftDatabase(
  tables: [
    Folders,
    Notes,
    ContentChunks,
    SyncMetadata,
    UserSettings,
    Counters,
    CounterValues,
    CalendarEvents,
    PublicHolidaysTable,
    CalendarCategories,
    EventOccurrenceDescriptions,
    EventAbsences,
    EventTemplates,
    CalendarFilterPresets,
    OverviewViews,
    EventSkips,
    EventAlerts,
    AlertRegistrations,
    Vocabularies,
    VocabularyItems,
    CalendarCategoryAlerts,
    CalendarCategoryProfiles,
    EventDigests,
    CalendarChecks,
    Charts,
    SyncOutbox,
  ],
  daos: [
    FolderDao,
    NoteDao,
    ContentChunkDao,
    SyncDao,
    UserSettingsDao,
    CounterDao,
    CalendarEventDao,
    PublicHolidayDao,
    CalendarCategoryDao,
    EventOccurrenceDao,
    EventAbsenceDao,
    EventTemplateDao,
    FilterPresetDao,
    OverviewViewDao,
    EventSkipDao,
    EventAlertDao,
    AlertRegistrationDao,
    VocabularyDao,
    CategoryAlertDao,
    CategoryProfileDao,
    EventDigestDao,
    CalendarCheckDao,
    ChartDao,
    SyncOutboxDao,
    SharedRowDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  static String? _currentDatabaseName;

  /// Whether this isolate opens only a database that is already there, at
  /// this build's schema — and throws [DatabaseOpenRefused] rather than
  /// make or migrate one. Off for the app. The check that runs with the app
  /// closed turns it on for its own isolate before it opens anything
  /// (`docs/cloud-shared-freshness.md` §6): it measures the file first, but
  /// a delete-all, a restore or an update's first launch can come between
  /// that look and the open, and a background run that then created an
  /// empty database, or ran the migrations beside the launch that owns
  /// them, would do what only the app may.
  ///
  /// Held at the two places the app's code stands between a caller and
  /// SQLite: the file is looked for in the turn before the connection is
  /// made, and the migration strategy refuses both of its callbacks —
  /// which drift calls before it writes anything, the stored version
  /// included. SQLite itself is opened by drift with no mode to choose, so
  /// a file removed in between is created empty and left so.
  static bool opensExistingOnly = false;

  /// What this database's migration strategy refused under
  /// [opensExistingOnly], kept for the open that then fails.
  DatabaseOpenRefused? _refused;

  final String _deviceId;
  late final HybridLogicalClock hlc;

  AppDatabase._internal(
    super.e,
    this._deviceId, {
    DateTime Function()? wallClock,
  }) {
    hlc = HybridLogicalClock(nodeId: _deviceId, wallClock: wallClock);
  }

  /// Builds a database over an arbitrary executor, bypassing [getInstance]'s
  /// singleton, `path_provider` lookup and device-id file.
  ///
  /// Exists so tests can run the real schema, the real migrations and the real
  /// DAOs against `NativeDatabase.memory()`. Never use it in app code — the
  /// singleton is what the `DatabaseLifecycle` reset contract is built on.
  /// [wallClock] lets a test put the wall clock behind a stored stamp.
  @visibleForTesting
  factory AppDatabase.forTesting(
    QueryExecutor executor, {
    String deviceId = 'test-device',
    DateTime Function()? wallClock,
  }) {
    return AppDatabase._internal(executor, deviceId, wallClock: wallClock);
  }

  /// The open in flight or done, shared by every caller of [getInstance] for
  /// [_currentDatabaseName], so two first callers never build two instances
  /// and none is handed an instance before its clock is seeded.
  static Future<AppDatabase>? _opening;

  /// Set once a switch has told the singletons to drop the previous database
  /// and closed it, cleared once a database has opened after it. An open that
  /// fails in between leaves no instance behind, so the next open has no
  /// previous one to switch from — yet the repositories and the engine still
  /// hold the closed handle and must hear the switched notice (review BA-H2).
  static bool _switchUnannounced = false;

  /// Forgets a switch left unannounced, so a suite that fails an open on
  /// purpose cannot hand its notice to the next case's first open.
  @visibleForTesting
  static void resetSwitchAnnouncementForTesting() => _switchUnannounced = false;

  /// The [DatabaseLifecycle.identity] of each database opened in this run of
  /// the app, under the name its file has now.
  static final Map<String, int> _identities = {};

  /// The one of [name], made where it opens for the first time. With nothing
  /// open before, what the app stands on may be no database's yet, and is this
  /// one's then: whoever began ahead of the open belongs to it.
  static int _identityOf(String name, {required bool isFirstOpen}) {
    final now = DatabaseLifecycle.identity.value;
    return _identities[name] ??=
        isFirstOpen && !_identities.containsValue(now)
        ? now
        : DatabaseLifecycle.newIdentity();
  }

  /// The file of [oldName] is called [newName] now, and is the same database
  /// when it opens again.
  static void followRename(String oldName, String newName) {
    final identity = _identities.remove(oldName);
    if (identity != null) _identities[newName] = identity;
  }

  /// The file of [name] is deleted, and a database that opens under that name
  /// later is another one. For after the delete, never before: one that fails
  /// leaves the database what it was.
  static void forgetDeleted(String name) {
    final identity = _identities.remove(name);
    if (identity != null) DatabaseLifecycle.notifyDatabaseGone(identity);
  }

  /// The open (or opening) instance when it is [name], else `null` — never
  /// opens anything, so work that only wants the live connection (a WAL
  /// checkpoint) cannot set off a switch the way [getInstance] would for a
  /// name that is stored as active but not yet open.
  static Future<AppDatabase>? openInstanceOf(String name) =>
      _currentDatabaseName == name ? _opening : null;

  static Future<AppDatabase> getInstance({String? databaseName}) async {
    final dbManager = await DatabaseManager.getInstance();
    // After the last await and before the memo is read, with nothing awaited
    // from here to the assignment of [_opening]: a caller can neither join a
    // database [whileClosed] is closing nor open a name it is moving.
    while (_closedGate != null) {
      await _closedGate;
    }
    final activeName = databaseName ?? dbManager.getActiveDatabaseName();

    final current = _opening;
    if (current != null && _currentDatabaseName == activeName) return current;

    // Set before the first await, so a concurrent caller joins this open.
    final opening = _open(activeName, previous: current);
    _opening = opening;
    _currentDatabaseName = activeName;
    try {
      return await opening;
    } catch (_) {
      if (identical(_opening, opening)) {
        _opening = null;
        _currentDatabaseName = null;
      }
      rethrow;
    }
  }

  /// Opens [name] once the [previous] database, if any, is closed.
  ///
  /// When switching, lifecycle listeners are notified FIRST so any singleton
  /// holding a `late AppDatabase` reference (CounterService,
  /// CalendarEventService, etc.) drops it before the underlying connection
  /// closes; without this, the next access from a stale singleton would hit
  /// a closed database. The previous open is awaited before the notice, so a
  /// singleton already waiting on it has received and cached its instance
  /// by the time the notice tells it to drop that instance.
  static Future<AppDatabase> _open(
    String name, {
    Future<AppDatabase>? previous,
  }) async {
    if (previous != null) {
      try {
        await previous;
      } catch (_) {
        // A failed open left nothing to drop; _closeOpened skips it too.
      }
      DatabaseLifecycle.notifyDatabaseSwitching();
      _switchUnannounced = true;
      await _closeOpened(previous);
    }
    final deviceId = await _getOrCreateDeviceId();
    final db = AppDatabase._internal(_openConnection(name), deviceId);
    try {
      await db.seedClockFromStore();
    } catch (_) {
      await db.close();
      // As itself: what a migration callback throws comes back from the
      // connection's isolate wrapped, and the caller tells this one apart.
      if (db._refused case final refused?) throw refused;
      rethrow;
    }
    // Only now that it is open: one that would not open replaced nothing.
    DatabaseLifecycle.notifyDatabaseOpened(
      _identityOf(name, isFirstOpen: previous == null),
    );
    // The handle goes with the notice: a handler that asked for the database
    // instead would join this open, which completes only once this returns.
    if (_switchUnannounced) {
      _switchUnannounced = false;
      DatabaseLifecycle.notifyDatabaseSwitched(db);
    }
    return db;
  }

  /// Closes what [opening] produced; an open that failed left nothing open.
  static Future<void> _closeOpened(Future<AppDatabase> opening) async {
    final AppDatabase db;
    try {
      db = await opening;
    } catch (_) {
      return;
    }
    await db.close();
  }

  /// What the install's id is kept as, beside its databases.
  static const String _deviceIdFile = 'device_id';

  /// Stands in for [deleteAllData]'s delete of one file or folder, so a test
  /// can fail one the way a file another process holds open fails on
  /// Windows — which no test machine can be made to do on every platform.
  @visibleForTesting
  static void Function(FileSystemEntity entity)? debugDeleteEntity;

  /// Closes the database and deletes all data files.
  /// After calling this, the app should be restarted.
  ///
  /// The device id goes last, once everything else is gone. A delete that
  /// stops half-way — on Windows any file another process holds open — used
  /// to leave databases behind with the id already deleted: the next launch
  /// minted a new one, and every row written from then on carried another
  /// device's stamp beside the survivors', under a new pairing identity
  /// (settings rework review, 2026-11-01). A failure now reaches the caller
  /// with the id the surviving rows were written under still in place.
  ///
  /// Each database goes before its own sidecars: a `.db` that cannot be
  /// deleted then keeps its `-wal`, and with it the commits not yet folded
  /// into the file. The other order leaves a sidecar with no database, which
  /// is safe only beside a file with no pages of its own: SQLite replays a
  /// `-wal` it finds beside a database into it. Each of the three ways a
  /// database arrives under a name is covered — created empty, SQLite itself
  /// drops a `-wal` or a journal it finds beside the empty file (both pinned
  /// in `test/database/delete_all_data_test.dart`); imported, the import
  /// removes the target's sidecars before the file moves in; renamed, the
  /// rename does the same.
  ///
  /// The listing, every delete and the folder run in one turn of the event
  /// loop, as the one recursive delete before them did: a handful of unlinks
  /// cost the UI nothing, and the page that waits on them sees no frame in
  /// between. A file already gone when its turn comes — a `-wal` or journal
  /// SQLite removed as another connection closed — is not a failure.
  static Future<void> deleteAllData() async {
    // Looked up before the close, so nothing is awaited from the close to
    // the last delete. An open that begins during this lookup is in the memo
    // by the time it is read below, and is closed with the rest; one that
    // begins once the memo is cleared has no turn of the event loop to read
    // the device id in before the deletes, so it never opens a new database
    // under the id being deleted.
    final dbFolder = await getApplicationDocumentsDirectory();
    final gymNotesDir = Directory(p.join(dbFolder.path, 'gym_notes'));

    // Close the current instance if it exists. The memo outlives the close: a
    // reset singleton asking for the database
    // meanwhile joins the closing instance instead of opening a fresh one
    // that would write into the directory being deleted.
    final opening = _opening;
    if (opening != null) await _dropOpen(opening);

    void forgetAll() => _identities.keys.toList().forEach(forgetDeleted);
    if (!gymNotesDir.existsSync()) return forgetAll();

    // Listed whole before the first delete, so the order below is the
    // order of the deletes and not the directory's.
    final entities = gymNotesDir.listSync(followLinks: false);
    final byName = {
      for (final entity in entities) p.basename(entity.path): entity,
    };
    final databases = [
      for (final entity in entities)
        if (entity is File && entity.path.endsWith('.db')) entity,
    ];
    final sidecarsOf = <FileSystemEntity, List<FileSystemEntity>>{};
    for (final database in databases) {
      final name = p.basename(database.path);
      sidecarsOf[database] = [
        for (final suffix in _sidecarSuffixes) ?byName['$name$suffix'],
      ];
    }
    final ofADatabase = {...databases, ...sidecarsOf.values.expand((s) => s)};

    final deleteEntity = debugDeleteEntity ?? _deleteEntity;
    void delete(FileSystemEntity entity) {
      try {
        deleteEntity(entity);
      } on PathNotFoundException {
        // Already gone: what the delete was for.
      }
    }

    // What belongs to no database first: an import's leftover, a sidecar
    // whose database is already gone.
    for (final entity in entities) {
      if (ofADatabase.contains(entity)) continue;
      if (p.basename(entity.path) == _deviceIdFile) continue;
      delete(entity);
    }
    for (final database in databases) {
      delete(database);
      forgetDeleted(p.basenameWithoutExtension(database.path));
      for (final sidecar in sidecarsOf[database]!) {
        delete(sidecar);
      }
    }
    // And any whose file was gone before.
    forgetAll();
    if (byName[_deviceIdFile] case final deviceId?) delete(deviceId);
    // Whatever appeared meanwhile goes with the folder, as it always did.
    gymNotesDir.deleteSync(recursive: true);
  }

  /// What SQLite keeps beside a database: the WAL, its index, and a rollback
  /// journal.
  static const List<String> _sidecarSuffixes = ['-wal', '-shm', '-journal'];

  static void _deleteEntity(FileSystemEntity entity) => entity is Directory
      ? entity.deleteSync(recursive: true)
      : entity.deleteSync();

  /// Tells the singletons to drop [opening]'s database, closes it and
  /// forgets it, so the next [getInstance] opens afresh.
  static Future<void> _dropOpen(Future<AppDatabase> opening) async {
    try {
      await opening;
    } catch (_) {
      // Nothing was opened; there is nothing to drop.
    }
    DatabaseLifecycle.notifyDatabaseSwitching();
    // The memo is cleared below, so the next open has no previous one to
    // switch from: the flag carries the notice to it (final review X-8).
    _switchUnannounced = true;
    await _closeOpened(opening);
    if (identical(_opening, opening)) {
      _opening = null;
      _currentDatabaseName = null;
    }
  }

  /// Held while [whileClosed] runs; every [getInstance] waits it out.
  static Future<void>? _closedGate;

  /// Awaited once [whileClosed] holds its gate and before it closes
  /// anything, so a test can ask for the database at that point.
  @visibleForTesting
  static Future<void> Function()? debugGateTaken;

  /// Closes [name] when it is the open database — the singletons told
  /// first, as for a switch — runs [work], told whether it did, and keeps
  /// every [getInstance] waiting until [work] has ended.
  ///
  /// For a rename: a file cannot be renamed under a live connection on
  /// Windows, and where it can the connection would go on writing to a file
  /// that no longer carries its name, with every singleton that read the
  /// name at its construction (the alert scheduler stamps it on each alarm
  /// it arms) still holding the old one. The caller renames the closed file
  /// and asks for a restart; whatever asks for the database before the exit
  /// opens it afresh under its new name.
  ///
  /// The close, the move and the names are one section: a caller let
  /// through during the close joined the instance being closed, and one let
  /// through once the file had moved, with the stored name not yet changed,
  /// opened the old name — an empty database SQLite created there, which
  /// took that caller's writes while the rename reported success. [work]
  /// must never itself ask for the database: it would wait on its own gate.
  static Future<T> whileClosed<T>(
    String name,
    Future<T> Function(bool wasOpen) work,
  ) async {
    // Another operation may take the gate between its release and this
    // waiter's turn.
    while (_closedGate != null) {
      await _closedGate;
    }
    final release = Completer<void>();
    _closedGate = release.future;
    try {
      await debugGateTaken?.call();
      final opening = _opening;
      final wasOpen = opening != null && _currentDatabaseName == name;
      if (wasOpen) await _dropOpen(opening);
      return await work(wasOpen);
    } finally {
      _closedGate = null;
      release.complete();
    }
  }

  static Future<String> _getOrCreateDeviceId() async {
    final directory = await getApplicationDocumentsDirectory();
    final deviceFile = File(p.join(directory.path, 'gym_notes', _deviceIdFile));

    if (await deviceFile.exists()) {
      return await deviceFile.readAsString();
    }
    // An install with no device id has no database of its own yet: the
    // isolate that opens only what is there writes none — its first write
    // would otherwise be this file, made before the database was looked
    // for.
    if (opensExistingOnly) throw const DatabaseOpenRefused.missing();

    final deviceId = const Uuid().v4();
    await deviceFile.parent.create(recursive: true);
    await deviceFile.writeAsString(deviceId);
    return deviceId;
  }

  String get deviceId => _deviceId;

  /// Called once an open finds a database older than [schemaVersion], before
  /// its first migration step: the launch shows that it is updating the data
  /// only while a step runs (D13), never on a normal open. Set by the app's
  /// bootstrap before the first open and cleared once launch is done.
  ///
  /// Runs in the zone it was assigned from, never in the open's. Drift runs
  /// `onUpgrade` inside a zone whose value routes every statement to the
  /// executor the open holds, and Flutter binds the engine's frame callbacks
  /// to the zone of the first `scheduleFrame` for the life of the process.
  /// On an upgrade launch the hook's `runApp` is that first frame, so a hook
  /// run where Drift calls it would leave every later frame — every page
  /// build, every bloc a page creates — under the open's zone, and every
  /// read they start would wait for an executor the finished open retired:
  /// spinners on every page after an update, until a restart (2026-11-08,
  /// scalability record §8.6).
  static void Function()? get onUpgradeStarting {
    final hook = _onUpgradeStarting;
    if (hook == null) return null;
    final zone = _onUpgradeStartingZone;
    return () => zone.run(hook);
  }

  static set onUpgradeStarting(void Function()? hook) {
    _onUpgradeStarting = hook;
    _onUpgradeStartingZone = Zone.current;
  }

  static void Function()? _onUpgradeStarting;
  static Zone _onUpgradeStartingZone = Zone.root;

  @override
  int get schemaVersion => DatabaseSchema.currentVersion;

  @override
  MigrationStrategy get migration {
    return MigrationStrategy(
      onCreate: (Migrator m) async {
        if (opensExistingOnly) {
          throw _refused = const DatabaseOpenRefused.missing();
        }
        await m.createAll();
        await DatabaseIndexes(this).createAllIndexes();
      },
      onUpgrade: (Migrator m, int from, int to) async {
        if (opensExistingOnly) {
          throw _refused = DatabaseOpenRefused.schema(from, to);
        }
        if (from < to) onUpgradeStarting?.call();
        // Before any step, so the stamps a step backfills sort above every
        // stamp the previous run wrote, as a local write's would. Only the
        // stored clock: the tables a row scan reads may not exist yet.
        final seeded = await _seedFromLastHlc();
        Object? migrationError;
        try {
          await DatabaseMigrations(this).runMigrations(m, from, to);
          // Every table exists now. An install from before the clock was
          // stored has no `last_hlc`, so the persist below would store a
          // wall-based clock and the open's row scan would never run. With
          // one stored the scan is skipped: the stored clock already covers
          // every row, and the scan reads every synced table, the largest
          // included.
          if (!seeded) await _seedFromRows();
        } catch (e) {
          migrationError = e;
          rethrow;
        } finally {
          // Each step commits on its own, so a later step that fails must
          // still leave the stamps the earlier ones backfilled covered. A
          // failed persist never hides the migration's own error.
          try {
            await persistClock();
          } catch (e) {
            if (migrationError == null) rethrow;
            debugPrint(
              '[AppDatabase] clock not stored after failed upgrade: $e',
            );
          }
        }
      },
    );
  }

  /// Raises the clock to the last stamp a previous run stored, so the first
  /// stamp of this run sorts above it even when the wall clock is behind.
  /// For a schema already current: a database whose rows predate the stored
  /// clock (a v43 install from before it was kept) is seeded once from its
  /// highest row stamp, which is then stored so the scan never runs again.
  Future<void> seedClockFromStore() async {
    if (await _seedFromLastHlc()) return;
    await _seedFromRows();
    await persistClock();
  }

  /// Raises the clock to the highest stamp any synced row carries; every
  /// synced table must exist.
  Future<void> _seedFromRows() async {
    final highest = await syncOutboxDao.maxHlc();
    if (highest == null) return;
    try {
      hlc.seed(HlcTimestamp.parse(highest));
    } on FormatException catch (e) {
      debugPrint('[AppDatabase] ignoring unreadable row stamp: $e');
    }
  }

  /// Seeds from `last_hlc` and says whether one was stored. An unreadable
  /// value is deleted: one that sorts above every stamp would otherwise fail
  /// the forward-only write for good, and the clock would never be stored.
  Future<bool> _seedFromLastHlc() async {
    final stored = await syncDao.getValue(SyncDao.keyLastHlc);
    if (stored == null) return false;
    try {
      hlc.seed(HlcTimestamp.parse(stored));
      return true;
    } on FormatException catch (e) {
      debugPrint('[AppDatabase] dropping unreadable last_hlc: $e');
      await syncDao.deleteValue(SyncDao.keyLastHlc);
      return false;
    }
  }

  /// How far the clock seeded at open was ahead of the wall clock.
  Duration get clockSeedAhead => hlc.seedAhead;

  /// How many remote stamps the clock held back for running too far ahead.
  int get clockClampedRemotes => hlc.clampedRemotes;

  /// How far ahead of the wall clock a remote stamp may run before the clock
  /// holds it back — the line past which a seed is worth reporting.
  static const Duration clockMaxDrift = HybridLogicalClock.maxDrift;

  Future<void> vacuum() async {
    await customStatement('VACUUM');
  }

  /// The Optimize action: `VACUUM`, then a [checkpoint]. No search index is
  /// rebuilt first: the body index is contentless, so there is nothing to
  /// rebuild it from, and its drain already drops the projections of gone
  /// notes and of rowids a `VACUUM` renumbered (the caller marks it dirty).
  ///
  /// A plain `VACUUM` under `temp_store = MEMORY` builds the new copy in
  /// memory: it needs RAM roughly the size of the database. Under WAL the
  /// compacted pages land in `-wal` and the main file keeps its old size, so
  /// the run ends on a [checkpoint]: the file shrinks now, and the sidecar
  /// does not stay the size of the whole database.
  Future<void> optimize() async {
    await vacuum();
    await checkpoint();
  }

  /// The bytes a `VACUUM` would give back: the pages SQLite keeps free in
  /// the file for later writes — chiefly what deleted note bodies held.
  Future<int> reclaimableBytes() async {
    final free = await customSelect('PRAGMA freelist_count').getSingle();
    final size = await customSelect('PRAGMA page_size').getSingle();
    return free.read<int>('freelist_count') * size.read<int>('page_size');
  }

  /// Folds the `-wal` sidecar back into the main file and truncates it, so a
  /// copy of the `.db` alone holds every committed write. Throws when a
  /// reader kept the checkpoint from finishing, rather than leave the caller
  /// believing the main file is complete.
  Future<void> checkpoint() async {
    final row = await customSelect(
      'PRAGMA wal_checkpoint(TRUNCATE)',
    ).getSingle();
    if (row.read<int>('busy') != 0) {
      throw StateError('WAL checkpoint was blocked');
    }
  }

  /// The HLC a migration step backfills onto rows that predate their CRDT
  /// columns — for `DatabaseMigrations` alone. Such rows are not local edits
  /// and queue nothing (the v45 one-off skip sweep is the one exception: it
  /// tombstones rows that would hide data on every device, so it queues its
  /// own tombstones under this stamp); every write on a synced table takes
  /// its stamp from `CrdtWrite` instead, which is what queues it for the push.
  String migrationBackfillHlc() {
    return hlc.now().toString();
  }

  String generateId() {
    return const Uuid().v4();
  }
}

/// Connection pragmas, applied to every database this app opens.
///
/// Must stay a **top-level** function: `createInBackground` runs the database
/// on its own isolate and sends this across, which a capturing closure cannot
/// survive.
///
/// Measured on a real file (200 individually-committed inserts — the auto-save
/// shape of many small writes):
///
/// | setup                     | 200 single commits | 500 in one txn |
/// | ------------------------- | ------------------ | -------------- |
/// | stock defaults            | 561 ms             | 42 ms          |
/// | `WAL`                     | 139 ms             | 28 ms          |
/// | `WAL` + `synchronous=NORMAL` | 28 ms           | 22 ms          |
/// | + cache + temp_store      | 26 ms              | 19 ms          |
///
/// **Durability trade-off, stated plainly:** `synchronous = NORMAL` is only
/// safe *because* of WAL, and it is the combination SQLite documents as such.
/// An app crash or kill loses nothing — the WAL is already handed to the OS.
/// A power cut or kernel panic may roll back the last transactions, but the
/// database cannot corrupt. For an offline-first log that auto-saves
/// constantly, losing a second of typing to a power cut beats an fsync on
/// every keystroke's save.
///
/// `DatabaseManager` already renames and deletes the `-wal` / `-shm` sidecars
/// alongside the main file, so the multi-database feature stays correct.
@visibleForTesting
void configureSqliteConnection(CommonDatabase database) {
  // Write-ahead logging: readers no longer block on the writer, and a commit
  // appends instead of rewriting a rollback journal.
  database.execute('PRAGMA journal_mode = WAL');
  // One fsync per checkpoint rather than per commit. See the doc above.
  database.execute('PRAGMA synchronous = NORMAL');
  // Keeps `ORDER BY` spills (the folder list sorted by title/date builds a
  // temp B-tree) off the filesystem.
  database.execute('PRAGMA temp_store = MEMORY');
  // Negative = kibibytes rather than pages, so this is ~4 MB regardless of
  // page size. Contributed the least of the four; sized conservatively
  // because it is per-connection resident memory on a phone.
  database.execute('PRAGMA cache_size = -4000');
  // Shrinks the WAL back after a checkpoint once a large transaction grew it.
  database.execute(
    'PRAGMA journal_size_limit = ${AppConstants.sqliteJournalSizeLimitBytes}',
  );
  // A second connection's write waits for this one's instead of failing at
  // once; see the constant for when two can coexist.
  database.execute(
    'PRAGMA busy_timeout = ${AppConstants.sqliteBusyTimeout.inMilliseconds}',
  );
}

/// Whether [_useAppCacheForSqliteTemp] has run in this process.
bool _sqliteTempDirectorySet = false;

/// Points SQLite's temporary files at the app's cache directory on Android,
/// once, before any connection opens — the setting is process-wide. Android
/// gives SQLite no writable default temp directory, so any statement that
/// spills to a temp file (a `VACUUM INTO` under `temp_store = FILE`, a sort
/// larger than memory allows) would fail there; the Drift documentation
/// recommends exactly this.
Future<void> _useAppCacheForSqliteTemp() async {
  if (_sqliteTempDirectorySet || !Platform.isAndroid) return;
  sqlite3.tempDirectory = (await getTemporaryDirectory()).path;
  _sqliteTempDirectorySet = true;
}

LazyDatabase _openConnection(String databaseName) {
  return LazyDatabase(() async {
    await _useAppCacheForSqliteTemp();
    final dbManager = await DatabaseManager.getInstance();
    final dbPath = await dbManager.getDatabasePath(databaseName);
    final file = File(dbPath);
    if (AppDatabase.opensExistingOnly) {
      if (!file.existsSync()) throw const DatabaseOpenRefused.missing();
    } else {
      await file.parent.create(recursive: true);
    }
    return NativeDatabase.createInBackground(
      file,
      setup: configureSqliteConnection,
    ).interceptWith(LoadingQueryInterceptor());
  });
}

/// An isolate that opens only an existing database at this build's schema
/// ([AppDatabase.opensExistingOnly]) found none, or one at another schema.
/// Nothing was created and nothing migrated.
class DatabaseOpenRefused implements Exception {
  /// Whether there was no database to open; false for one at another
  /// schema, [from] stored and [to] this build's.
  final bool missing;
  final int? from;
  final int? to;

  const DatabaseOpenRefused.missing() : missing = true, from = null, to = null;
  const DatabaseOpenRefused.schema(int this.from, int this.to)
    : missing = false;

  @override
  String toString() => missing
      ? 'DatabaseOpenRefused: no database to open'
      : 'DatabaseOpenRefused: schema $from, this build $to';
}
