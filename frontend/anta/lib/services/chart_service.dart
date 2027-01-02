import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../constants/chart_limits.dart';
import '../constants/json_keys.dart';
import '../database/daos/chart_dao.dart';
import '../database/database.dart';
import '../database/database_lifecycle.dart';
import '../models/saved_chart.dart';
import 'chart_view_memory.dart';

/// What a write to a stored chart came to ([ChartService.save]).
enum ChartWriteOutcome {
  /// The row was written.
  written,

  /// The chart is already stored as asked, and nothing was written.
  unchanged,

  /// Nothing was written: the row is gone, deleted or unreadable here, or
  /// the chart cannot be stored as asked.
  refused,
}

/// What a write decided on a stored row: the columns to write, or none.
typedef _Decision = ({ChartsCompanion? write, ChartWriteOutcome answer});

/// Owns `charts` (**v61**) — [CalendarCheckService]'s twin
/// (`docs/note-charts-roadmap.md` §4.2): a cache of live rows, one
/// serialized write chain, a cap enforced at [create]. All CRDT stamping
/// lives in [ChartDao].
///
/// Nothing but the definition is stored (H): a chart's points are read from
/// the notes' text whenever one opens, so this service never writes a note
/// and holds no value of its own. It never writes a chart this build cannot
/// read either — only [delete] may touch an unreadable row, so a newer
/// build's payload is never replaced by the placeholders it decoded to here
/// (Z).
class ChartService {
  static ChartService? _instance;
  static const Uuid _uuid = Uuid();

  /// The first construction while it is in flight, so two callers racing it
  /// share one load rather than each publishing its own.
  static Future<ChartService>? _initializing;

  /// Bumped by every [reset]; with [DatabaseLifecycle.generation] it is how a
  /// construction tells, past each await, that a switch overtook it.
  static int _generation = 0;

  late ChartDao _dao;
  late ChartViewMemory _views;

  /// The [_generation] and [DatabaseLifecycle.generation] this instance was
  /// built in; once either moves, it is a leftover and [_load] publishes
  /// nothing.
  final int _bornIn;
  final int _bornInLifecycle;

  ChartService._(this._bornIn, this._bornInLifecycle);

  static Future<ChartService> getInstance() =>
      _createOnce(AppDatabase.getInstance);

  /// Binds the singleton to an arbitrary [AppDatabase] so tests run the real
  /// DAO against `NativeDatabase.memory()`. Never use it in app code.
  @visibleForTesting
  static Future<ChartService> forTesting(AppDatabase db) =>
      _createOnce(() async => db);

  /// One construction at a time, and never one a database switch overtook:
  /// that one read the database just closed, so it discards itself and
  /// hands its caller the one the new database installs.
  static Future<ChartService> _createOnce(Future<AppDatabase> Function() open) {
    final existing = _instance;
    if (existing != null) return Future.value(existing);
    final pending = _initializing;
    if (pending != null) return pending;
    late final Future<ChartService> creating;
    creating = () async {
      final generation = _generation;
      final lifecycle = DatabaseLifecycle.generation;
      bool overtaken() =>
          generation != _generation ||
          lifecycle != DatabaseLifecycle.generation;

      Future<ChartService> restart() async {
        if (identical(_initializing, creating)) _initializing = null;
        return _createOnce(open);
      }

      try {
        final db = await open();
        if (overtaken()) return await restart();
        final service = ChartService._(generation, lifecycle);
        service._dao = db.chartDao;
        service._views = ChartViewMemory.over(db);
        await service._load();
        if (overtaken()) return await restart();
        _instance = service;
        DatabaseLifecycle.registerResetHandler(reset);
        return service;
      } finally {
        if (identical(_initializing, creating)) _initializing = null;
      }
    }();
    return _initializing = creating;
  }

  /// Drops the cached singleton, so a chart from a closed database can no
  /// longer be listed before the next [getInstance] reads the new one.
  /// Invoked by [DatabaseLifecycle].
  ///
  /// Says so on [changes]: a list open across the switch re-resolves on it
  /// and so builds and lists the new database's store. Nothing else would
  /// tell it, and its writes would go on reaching the retired one.
  static void reset() {
    _generation++;
    _instance = null;
    _initializing = null;
    _changes.add(null);
  }

  List<SavedChart> _cache = const [];

  /// The tail of the write chain — `null` while idle (see [_serialize]).
  Future<void>? _writes;

  /// Shared by every instance, as [VocabularyService]'s is, so a
  /// subscription outlives the singleton a database switch replaces.
  static final StreamController<void> _changes =
      StreamController<void>.broadcast();

  /// Live charts in display order; an unreadable row is listed too, which is
  /// how it can be deleted (Z).
  List<SavedChart> get charts => _cache;

  bool get isFull => _cache.length >= ChartLimits.maxCharts;

  /// Fires once each time [charts] was re-read and published: after a write
  /// here that wrote ([create], a [save] that wrote, [delete], [reorder],
  /// [importData]), after [reload] — the sync apply hook's and the restore's
  /// — when [reset] retires the singleton, and when a new instance over a
  /// switched-to database takes its place. Never before the list holds what
  /// changed (a listener after a [reset] resolves the next one), and never
  /// for a refused or unchanged save over a list in step, which re-reads
  /// nothing.
  ///
  /// A list open beside another surface (a note's door, a pull) relists from
  /// it; a listener re-resolves [getInstance] on every event rather than
  /// keeping the instance it subscribed through.
  Stream<void> get changes => _changes.stream;

  Future<void> reload() => _load();

  /// [CalendarCheckService]'s write chain: every mutation waits for the one
  /// before it, a failed link is swallowed for the chain only, and the tail
  /// starts `null` so no future is built in a widget test's `FakeAsync` zone.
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

  /// Re-reads the table and publishes it. A read that fails keeps the list
  /// it had: an empty one would read as "no charts" to whatever lists from
  /// it.
  ///
  /// Nor does a read of an instance a [reset] or a database switch has
  /// retired: a write chain of the old instance that lands after the switch
  /// would otherwise refill a list the switch had just dropped.
  ///
  /// The views this phone kept are swept against a published list (§16 DV)
  /// the first time this instance lists, and whenever a chart the last list
  /// held is gone from it — a delete here, a pull's, a restore's — and never
  /// on a load that lost nothing. A sweep that fails is logged and costs the
  /// load nothing (§15.3).
  Future<void> _load() async {
    final List<ChartRow> rows;
    try {
      rows = await _dao.getAll();
    } catch (e, st) {
      debugPrint('[ChartService] Load error: $e\n$st');
      return;
    }
    if (_bornIn != _generation ||
        _bornInLifecycle != DatabaseLifecycle.generation) {
      return;
    }
    final previous = _listedOnce ? _cache : null;
    _cache = List.unmodifiable(rows.map(_rowToChart));
    _listedOnce = true;
    _changes.add(null);
    final liveIds = {for (final chart in _cache) chart.id};
    if (previous == null || previous.any((c) => !liveIds.contains(c.id))) {
      try {
        await _views.sweep(liveIds);
      } catch (e, st) {
        debugPrint('[ChartService] Views not swept: $e\n$st');
      }
    }
  }

  /// Whether [_load] has published a list from this instance yet: its first
  /// one sweeps whatever the views held before it.
  bool _listedOnce = false;

  /// Saves [draft] as a new chart under a fresh id, appended to the end of
  /// the display order and made now; the draft's own id, position and
  /// creation time are ignored.
  ///
  /// Returns `null` when the table already holds [ChartLimits.maxCharts],
  /// or when [draft] cannot be stored as a payload this build reads back —
  /// refusals the caller reports. What is stored and listed is the
  /// normalised chart ([_normalised]), not the draft.
  Future<SavedChart?> create(SavedChart draft) {
    return _serialize(() async {
      if (isFull) return null;
      final id = _uuid.v4();
      final chart = _normalised(
        draft.copyWith(
          id: id,
          name: draft.name.trim(),
          sortOrder: await _dao.nextSortOrder(),
          createdAt: DateTime.now(),
        ),
      );
      if (chart == null) return null;
      await _dao.upsertChart(_toCompanion(chart));
      await _load();
      return _listed(id) ?? chart;
    });
  }

  /// Writes [draft] in place — an edit. With [base], the chart its setup
  /// sheet opened with, it lands unit by unit on the chart as the table
  /// holds it ([SavedChart.landOn], §16 DM); with none it is written whole —
  /// every unit the draft holds over whatever landed since its copy was
  /// taken, so a pulled rename or value is put back unseen. The setup's Save
  /// always hands a base; a caller leaves it out only for a draft that is
  /// the stored chart as it means to write it whole, as the suites do.
  /// Either way `created_at` and the position stay the row's, and the name
  /// is trimmed as [create] trims it.
  ///
  /// Refused for a chart gone, deleted or unreadable in the table — the
  /// sheet may stand open over a pull that took it, and the write would
  /// bring it back or flatten a newer build's payload (Z) — and for a
  /// landing that cannot be stored readable. A landing equal to the row is
  /// [ChartWriteOutcome.unchanged] and writes nothing: a stamped no-op could
  /// win a merge over a real edit made on another device.
  Future<ChartWriteOutcome> save(SavedChart draft, {SavedChart? base}) {
    return _rewrite(
      draft.id,
      (stored) => _payloadWrite(
        stored,
        base == null ? draft : draft.landOn(stored, from: base),
      ),
    );
  }

  /// The Charts list's rename: the chart is built from the row as the table
  /// holds it, never from [charts], so an edit a pull wrote before the list
  /// read it again is kept and only the name differs. [save]'s refusals and
  /// its unchanged answer hold as they are.
  Future<ChartWriteOutcome> rename(String id, String name) {
    return _rewrite(
      id,
      (stored) => _payloadWrite(stored, stored.copyWith(name: name)),
    );
  }

  /// The one write allowed on an unreadable row. The view this phone kept
  /// for the chart goes with it, here so that every caller drops it; one
  /// deleted on the other phone goes at the next load's sweep ([_load]).
  Future<void> delete(String id) {
    return _serialize(() async {
      await _dao.softDeleteById(id);
      try {
        await _views.forget(id);
      } catch (e, st) {
        debugPrint('[ChartService] View not forgotten: $e\n$st');
      }
      await _load();
    });
  }

  /// Moves the chart [moved] alone: [orderedIds] is the order its screen shows
  /// with the step made. A position is all it writes, so a chart made by a
  /// newer version keeps its place like any other and its payload is never
  /// touched (Z); an id the table does not hold live is skipped. [changes]
  /// fires once, after the list holds the new order.
  ///
  /// The step is made on the order the table holds at its turn, not written
  /// over it whole: two screens can show the charts at once, and the order of
  /// the one that has not read the other's step yet would take that back for
  /// good (K48 of `docs/macos-counters-charts.md`). So [by], a Move up's -1 or
  /// a Move down's 1, counts from where the chart stands then; without it, a
  /// drop, the chart goes behind the one it was dropped behind.
  ///
  /// Only the charts the screen shows are named to the table: one a pull added
  /// keeps its place and its stamp, and of the others only those whose place
  /// changes are written, each a row another device's edit can lose to (BH).
  Future<void> reorder(
    List<String> orderedIds, {
    required String moved,
    int? by,
  }) {
    return _serialize(() async {
      await _dao.transaction(() async {
        final shown = {...orderedIds, moved};
        final order = [
          for (final row in await _dao.getAll())
            if (shown.contains(row.id)) row.id,
        ];
        final from = order.indexOf(moved);
        if (from < 0) return;
        order.removeAt(from);
        final to = by == null
            ? _behindAbove(order, orderedIds, moved)
            : (from + by).clamp(0, order.length);
        // Named in the order they have, those at one position would be spread.
        if (to == from) return;
        await _dao.reorderCharts(order..insert(to, moved));
      });
      await _load();
    });
  }

  /// The place in [order] behind the nearest of the charts above [moved] in
  /// [orderedIds] that is still there, else the first.
  static int _behindAbove(
    List<String> order,
    List<String> orderedIds,
    String moved,
  ) {
    var to = 0;
    for (final above in orderedIds.takeWhile((id) => id != moved)) {
      final at = order.indexOf(above);
      if (at >= 0) to = at + 1;
    }
    return to;
  }

  static const _Decision _refused = (
    write: null,
    answer: ChartWriteOutcome.refused,
  );
  static const _Decision _unchanged = (
    write: null,
    answer: ChartWriteOutcome.unchanged,
  );

  /// A write to a stored chart, decided by [decide] on the row as the table
  /// holds it, in the transaction that writes it
  /// ([CalendarCheckService.save]'s `_rewrite`): this service's list is
  /// behind the table from the moment a pull's pages commit until the apply
  /// hook reloads it, and a decision taken on the list would put a pulled
  /// edit back, bring a deleted chart back and flatten a newer payload. A
  /// row gone, deleted or unreadable here never reaches [decide].
  ///
  /// The list is read again after a write, and after any answer that found
  /// the list's copy behind the row it read: an unchanged save over a list a
  /// failed re-read left stale would otherwise leave the page wrong until
  /// some other write. Never after every answer: an unchanged save over a
  /// list in step reads nothing.
  Future<ChartWriteOutcome> _rewrite(
    String id,
    _Decision Function(SavedChart stored) decide,
  ) {
    return _serialize(() async {
      var behind = false;
      final outcome = await _dao.rewriteLive(id, (row) {
        final stored = row == null ? null : _rowToChart(row);
        behind = _listed(id) != stored;
        if (stored == null) return _refused;
        return stored.isReadable ? decide(stored) : _refused;
      });
      if (outcome == ChartWriteOutcome.written || behind) await _load();
      return outcome;
    });
  }

  /// The list's copy of the chart under [id], or `null` when it holds none.
  SavedChart? _listed(String id) {
    for (final chart in _cache) {
      if (chart.id == id) return chart;
    }
    return null;
  }

  /// [chart] stored over [stored]'s payload and name, the position left as
  /// the row holds it; compared after normalising, so a chart that would
  /// read back as [stored] writes nothing.
  static _Decision _payloadWrite(SavedChart stored, SavedChart chart) {
    final normalised = _normalised(
      chart.copyWith(
        name: chart.name.trim(),
        sortOrder: stored.sortOrder,
        createdAt: stored.createdAt,
      ),
    );
    if (normalised == null) return _refused;
    if (normalised == stored) return _unchanged;
    return (
      write: _toCompanion(normalised).copyWith(sortOrder: const Value.absent()),
      answer: ChartWriteOutcome.written,
    );
  }

  /// [chart] as this build reads it back from its own payload, or `null`
  /// when that payload cannot be written or does not decode readable — a row
  /// nothing could write again.
  ///
  /// Decoding drops what encoding writes as given (a blank note id, a
  /// duplicate, a colour outside the palette), so storing the draft would
  /// list one chart and keep another: the next save of the unchanged model
  /// would rewrite the row and bump its version, a no-op that wins merges.
  static SavedChart? _normalised(SavedChart chart) {
    final String payload;
    try {
      payload = chart.encodePayload();
    } catch (e, st) {
      debugPrint('[ChartService] Not storable: $e\n$st');
      return null;
    }
    final decoded = SavedChart.fromRow(
      id: chart.id,
      name: chart.name,
      payload: payload,
      sortOrder: chart.sortOrder,
      createdAt: chart.createdAt,
    );
    return decoded.isReadable ? decoded : null;
  }

  // ── Backup export / import ───────────────────────────────────────────

  /// Live charts only, without CRDT identity — a backup is not a sync
  /// channel. The payload is exported **verbatim**, never re-encoded, so a
  /// field a newer build wrote survives the trip.
  Future<List<Map<String, dynamic>>> exportData() async {
    final rows = await _dao.getAll();
    return [
      for (final row in rows)
        {
          'id': row.id,
          'name': row.name,
          'payload': row.payload,
          'sortOrder': row.sortOrder,
          'createdAtMs': row.createdAt.millisecondsSinceEpoch,
          'updatedAtMs': row.updatedAt.millisecondsSinceEpoch,
          if (row.ownerId != null) 'ownerId': row.ownerId,
        },
    ];
  }

  /// Wipe-then-reinsert, [CalendarCheckService.importData]'s shape: ids,
  /// audit timestamps and order preserved, identity stamped fresh by the
  /// DAO, malformed rows skipped, no cap. Returns how many object rows were
  /// skipped, for the restore to report.
  ///
  /// [noteIdMap] maps an archived note id to the id its restored copy got, as
  /// the counters' import takes it: a restore re-ids every note, so each
  /// readable chart's `source.ids` are rewritten through the map and an id
  /// the map does not hold is dropped — under its archived id it would read
  /// a note that exists nowhere. A map that names any note names every note
  /// the restore creates, an empty one included: an archive without notes
  /// had every note deleted at its source. A payload this build cannot read
  /// is stored exactly as it came: its ids cannot be found, and rewriting
  /// would mean replacing a newer build's blob with this one's (Z).
  Future<int> importData(
    List<dynamic> data, {
    Map<String, String> noteIdMap = const {},
  }) {
    return _serialize(() => _importData(data, noteIdMap));
  }

  Future<int> _importData(
    List<dynamic> data,
    Map<String, String> noteIdMap,
  ) async {
    await _dao.deleteAll();
    final companions = <ChartsCompanion>[];
    var skipped = 0;
    for (final raw in data) {
      if (raw is! Map) continue;
      final map = raw.cast<String, dynamic>();
      try {
        final id = map['id'];
        if (id is! String || id.isEmpty) {
          skipped++;
          continue;
        }
        final name = map['name'] is String ? map['name'] as String : '';
        final payload = map['payload'] is String
            ? map['payload'] as String
            : '';
        final now = DateTime.now();
        final createdAtMs = map['createdAtMs'];
        final updatedAtMs = map['updatedAtMs'];
        final createdAt = createdAtMs is int
            ? DateTime.fromMillisecondsSinceEpoch(createdAtMs)
            : now;
        companions.add(
          ChartsCompanion(
            id: Value(id),
            name: Value(name),
            payload: Value(
              _payloadUnderMap(
                id: id,
                name: name,
                payload: payload,
                createdAt: createdAt,
                noteIdMap: noteIdMap,
              ),
            ),
            sortOrder: Value(map['sortOrder'] is int ? map['sortOrder'] : 0),
            createdAt: Value(createdAt),
            updatedAt: Value(
              updatedAtMs is int
                  ? DateTime.fromMillisecondsSinceEpoch(updatedAtMs)
                  : now,
            ),
            ownerId: Value(JsonKeys.ownerIdOf(map)),
          ),
        );
      } catch (e, st) {
        skipped++;
        debugPrint('[ChartService] Import row error: $e\n$st');
      }
    }
    await _dao.importAll(companions);
    await _load();
    return skipped;
  }

  /// The archived [payload] with every note id its source names replaced by
  /// the id the restore gave that note, and an id [noteIdMap] does not hold
  /// dropped. Unchanged for a payload this build cannot read, and for one
  /// whose re-encoding fails — neither is this build's to rewrite.
  static String _payloadUnderMap({
    required String id,
    required String name,
    required String payload,
    required DateTime createdAt,
    required Map<String, String> noteIdMap,
  }) {
    final chart = SavedChart.fromRow(
      id: id,
      name: name,
      payload: payload,
      createdAt: createdAt,
    );
    if (!chart.isReadable) return payload;
    final mapped = switch (chart.source) {
      final NotesChartSource notes => notes.copyWith(
        noteIds: [for (final noteId in notes.noteIds) ?noteIdMap[noteId]],
      ),
    };
    try {
      return chart.copyWith(source: mapped).encodePayload();
    } catch (e, st) {
      debugPrint('[ChartService] Import payload kept as it came: $e\n$st');
      return payload;
    }
  }

  static SavedChart _rowToChart(ChartRow row) {
    return SavedChart.fromRow(
      id: row.id,
      name: row.name,
      payload: row.payload,
      sortOrder: row.sortOrder,
      createdAt: row.createdAt,
    );
  }

  static ChartsCompanion _toCompanion(SavedChart chart) {
    return ChartsCompanion(
      id: Value(chart.id),
      name: Value(chart.name),
      payload: Value(chart.encodePayload()),
      sortOrder: Value(chart.sortOrder),
      createdAt: Value(chart.createdAt),
    );
  }
}
