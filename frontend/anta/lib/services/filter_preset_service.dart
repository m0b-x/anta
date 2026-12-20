import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../constants/json_keys.dart';
import '../database/daos/filter_preset_dao.dart';
import '../database/database.dart';
import '../database/database_lifecycle.dart';
import '../models/calendar_filter_preset.dart';
import '../models/calendar_filter_scope.dart';
import '../models/calendar_grid_filters.dart';

/// Owns `calendar_filter_presets` — the user's saved calendar filters.
///
/// The [EventTemplateService] shape, minus the static facade: nothing renders
/// a preset during a build. The saved-filter sheet and the filter sheet's save
/// action both `await` this service, which is what the calendar's
/// lazily-constructed-services rule asks of a new surface that does not live
/// under `CalendarPageLoaded`. The cache is kept anyway so a reopened sheet
/// costs no query.
///
/// All CRDT stamping lives in [FilterPresetDao]; this layer never touches
/// `hlcTimestamp` / `deviceId` / `version` / `isDeleted`, and its cache holds
/// live presets only.
class FilterPresetService {
  static FilterPresetService? _instance;
  static const Uuid _uuid = Uuid();

  /// Upper bound on how many presets one database keeps.
  ///
  /// Not a storage concern — it is a *findability* one: the sheet is a flat
  /// searchable list, and past this many the list stops being the fast path
  /// it exists to be. Enforced at [create], which is the only growth path.
  static const int maxPresets = 50;

  late FilterPresetDao _dao;

  FilterPresetService._();

  static Future<FilterPresetService> getInstance() async {
    if (_instance != null) return _instance!;
    return _create(await AppDatabase.getInstance());
  }

  /// Binds the singleton to an arbitrary [AppDatabase], bypassing
  /// [AppDatabase.getInstance]'s `path_provider` lookup and device-id file.
  ///
  /// Exists so tests can exercise the real DAO and the real CRDT stamping
  /// against `NativeDatabase.memory()`. Never use it in app code — the
  /// singleton is what the [DatabaseLifecycle] reset contract is built on.
  @visibleForTesting
  static Future<FilterPresetService> forTesting(AppDatabase db) async {
    if (_instance != null) return _instance!;
    return _create(db);
  }

  /// The construction [_create] has in flight, so concurrent callers share
  /// one load and a pull can refresh an instance still reading the table.
  static Future<FilterPresetService>? _creating;

  static Future<FilterPresetService> _create(AppDatabase db) {
    final existing = _instance;
    if (existing != null) return Future.value(existing);
    final pending = _creating;
    if (pending != null) return pending;
    final completer = Completer<FilterPresetService>();
    final creating = _creating = completer.future;
    completer.complete(() async {
      try {
        final service = FilterPresetService._();
        service._dao = db.filterPresetDao;
        await service._load();
        _instance = service;
        DatabaseLifecycle.registerResetHandler(reset);
        return service;
      } finally {
        if (identical(_creating, creating)) _creating = null;
      }
    }());
    return creating;
  }

  /// Drops the cached singleton so the next [getInstance] rebinds to the
  /// currently-active database. Invoked by [DatabaseLifecycle].
  ///
  /// There is no facade to clear — presets are never read synchronously from a
  /// render path — so the cache dies with the instance.
  static void reset() {
    _instance = null;
    _creating = null;
  }

  /// Re-reads after a pull merged preset rows: the live instance, or the one
  /// still loading — its read may predate the merge — and never a new one,
  /// since the next [getInstance] reads the merged table anyway.
  static Future<void> refreshAfterSync() async {
    var service = _instance;
    final pending = _creating;
    if (service == null && pending != null) {
      try {
        service = await pending;
      } catch (_) {
        // That construction's failure is its own caller's to report; with no
        // instance there is nothing to refresh.
      }
    }
    if (service != null && identical(_instance, service)) {
      await service.reload();
    }
  }

  List<CalendarFilterPreset> _cache = const [];

  /// The tail of the write chain — `null` while idle (see [_serialize]).
  Future<void>? _writes;

  List<CalendarFilterPreset> get presets => _cache;

  bool get isFull => _cache.length >= maxPresets;

  Future<void> reload() => _load();

  /// Runs [write] after every write already issued, and makes the next one
  /// wait for it — [CategoryService]'s chain. Every mutation goes through
  /// it, and it exists for the one that two quick gestures can overlap: a
  /// second drag issues a reorder before the first has landed, and nothing
  /// about `await` orders the two; the loser would resurrect the earlier
  /// arrangement. Callers pass their whole current order, so the last link
  /// enqueued is the truth however the futures resolve, and each link's
  /// `_load()` republishes the cache in that same order.
  ///
  /// A failed link is swallowed *for the chain only* — the caller's future
  /// still surfaces it — so one error cannot poison every later write.
  ///
  /// The tail starts `null` rather than as a completed future: a
  /// `Future.value()` built in a field initializer captures the zone it was
  /// created in, and under a widget test's `FakeAsync` the first link's
  /// continuation would be queued where nothing drains it
  /// ([CategoryService] records the trap).
  Future<T> _serialize<T>(Future<T> Function() write) async {
    final previous = _writes;
    final done = Completer<void>();
    _writes = done.future;
    if (previous != null) {
      try {
        await previous;
      } catch (_) {
        // Already surfaced to whoever issued it; one failure must not stop
        // the queue.
      }
    }
    try {
      return await write();
    } finally {
      done.complete();
    }
  }

  /// A failed read keeps the presets as they were held: an empty list reads
  /// as "nothing saved", and [isFull] would let a save past [maxPresets].
  Future<void> _load() async {
    try {
      final rows = await _dao.getAll();
      _cache = List.unmodifiable(rows.map(_rowToPreset));
    } catch (e) {
      debugPrint('[FilterPresetService] Load error: $e');
    }
  }

  /// The preset whose filters are exactly [filters], or `null`.
  ///
  /// Value equality, not identity: what makes two presets the same is what
  /// they filter, and the sheet uses this to show the current filter as
  /// already saved rather than offering to save a duplicate.
  ///
  /// Both sides are read as a [CalendarGridFilters.lens], as a saved preset is
  /// stored: a preference about the day panel is not part of the lens, so it
  /// must not be what makes the filter the user is looking at read as unsaved.
  CalendarFilterPreset? matching(CalendarGridFilters filters) {
    for (final preset in _cache) {
      if (preset.filters.lens == filters.lens) {
        return preset;
      }
    }
    return null;
  }

  /// [matching] as [scope] compares ([CalendarFilterScope.compared]): the
  /// Calendar's answer is [matching]'s, unchanged; on the Overview the first
  /// preset with the same narrowing axes, and none while [filters] narrow
  /// nothing — a saved filter that narrows nothing is never the one in use
  /// there (T of `docs/calendar-linked-views-roadmap.md`).
  CalendarFilterPreset? matchingIn(
    CalendarFilterScope scope,
    CalendarGridFilters filters,
  ) {
    if (scope == CalendarFilterScope.calendar) return matching(filters);
    if (!scope.narrows(filters)) return null;
    final wanted = scope.compared(filters);
    for (final preset in _cache) {
      if (scope.compared(preset.filters) == wanted) return preset;
    }
    return null;
  }

  /// Saves [filters] under [name], appended to the end of the display order.
  ///
  /// Returns `null` when the table is already at [maxPresets] — a refusal the
  /// caller reports, rather than a silent no-op or an exception on a path the
  /// user reached by tapping "Save".
  Future<CalendarFilterPreset?> create({
    required String name,
    required CalendarGridFilters filters,
  }) {
    return _serialize(() async {
      if (isFull) return null;
      final id = _uuid.v4();
      final preset = CalendarFilterPreset(
        id: id,
        name: name.trim(),
        filters: filters,
        sortOrder: await _dao.nextSortOrder(),
      );
      await _dao.upsertPreset(_toCompanion(preset));
      await _load();
      return _byId(id) ?? preset;
    });
  }

  /// Writes [preset] back in place — a rename, or a re-save over the current
  /// filters. Keeps its `created_at` and its position.
  Future<void> update(CalendarFilterPreset preset) {
    return _serialize(() async {
      await _dao.upsertPreset(_toCompanion(preset));
      await _load();
    });
  }

  Future<void> delete(String id) {
    return _serialize(() async {
      await _dao.softDeleteById(id);
      await _load();
    });
  }

  /// Persists a new display order, given every live id in the order it
  /// should appear — the whole list after a drag or a Move to top, never a
  /// delta, so the last reorder enqueued is the whole truth (see
  /// [_serialize]). The DAO writes the positions dense and stamps only the
  /// rows that moved.
  Future<void> reorder(List<String> idsInOrder) {
    return _serialize(() async {
      await _dao.reorder(idsInOrder);
      await _load();
    });
  }

  CalendarFilterPreset? _byId(String id) {
    for (final preset in _cache) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  // ── Backup export / import ───────────────────────────────────────────

  /// Live presets only, without CRDT identity. Backups are not a sync
  /// channel: identity is regenerated on restore.
  ///
  /// The filter blob is exported **verbatim**, not re-encoded from a decoded
  /// model: round-tripping through the decoder would silently drop any field a
  /// newer build had written, which is exactly what the forward-compatible
  /// codec exists to preserve.
  Future<List<Map<String, dynamic>>> exportData() async {
    final rows = await _dao.getAll();
    return [
      for (final row in rows)
        {
          'id': row.id,
          'name': row.name,
          'filters': row.filters,
          'sortOrder': row.sortOrder,
          'createdAtMs': row.createdAt.millisecondsSinceEpoch,
          'updatedAtMs': row.updatedAt.millisecondsSinceEpoch,
          if (row.ownerId != null) 'ownerId': row.ownerId,
        },
    ];
  }

  /// Wipe-then-reinsert, mirroring [EventTemplateService.importData]. Audit
  /// timestamps are preserved from the backup; identity is stamped fresh by
  /// the DAO, so a tombstone never round-trips a restore. Malformed rows are
  /// skipped so one bad entry cannot hide the rest.
  ///
  /// A preset whose blob no longer parses is **not** dropped — it is stored as
  /// written and decodes to "nothing filtered" at read time, which keeps the
  /// user's named row alive instead of deleting it on their behalf.
  ///
  /// Returns how many object rows were skipped, for the restore to report.
  Future<int> importData(List<dynamic> data) {
    return _serialize(() => _importData(data));
  }

  Future<int> _importData(List<dynamic> data) async {
    await _dao.deleteAll();
    final companions = <CalendarFilterPresetsCompanion>[];
    var skipped = 0;
    for (final raw in data) {
      if (raw is! Map) continue;
      final map = raw.cast<String, dynamic>();
      try {
        final id = map['id'];
        final name = map['name'];
        if (id is! String || name is! String) {
          skipped++;
          continue;
        }
        final now = DateTime.now();
        final createdAtMs = map['createdAtMs'];
        final updatedAtMs = map['updatedAtMs'];
        companions.add(
          CalendarFilterPresetsCompanion(
            id: Value(id),
            name: Value(name),
            filters: Value(map['filters'] is String ? map['filters'] : ''),
            sortOrder: Value(map['sortOrder'] is int ? map['sortOrder'] : 0),
            createdAt: Value(
              createdAtMs is int
                  ? DateTime.fromMillisecondsSinceEpoch(createdAtMs)
                  : now,
            ),
            updatedAt: Value(
              updatedAtMs is int
                  ? DateTime.fromMillisecondsSinceEpoch(updatedAtMs)
                  : now,
            ),
            ownerId: Value(JsonKeys.ownerIdOf(map)),
          ),
        );
      } catch (e) {
        skipped++;
        debugPrint('[FilterPresetService] Import row error: $e');
      }
    }
    await _dao.importAll(companions);
    await _load();
    return skipped;
  }

  CalendarFilterPreset _rowToPreset(CalendarFilterPresetRow row) {
    return CalendarFilterPreset(
      id: row.id,
      name: row.name,
      filters: CalendarGridFilters.decode(row.filters),
      sortOrder: row.sortOrder,
    );
  }

  CalendarFilterPresetsCompanion _toCompanion(CalendarFilterPreset preset) {
    return CalendarFilterPresetsCompanion(
      id: Value(preset.id),
      name: Value(preset.name),
      filters: Value(preset.filters.encode()),
      sortOrder: Value(preset.sortOrder),
    );
  }
}
