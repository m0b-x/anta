import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../constants/calendar_check_metrics.dart';
import '../constants/calendar_checks.dart';
import '../constants/category_kinds.dart';
import '../constants/json_keys.dart';
import '../database/daos/calendar_check_dao.dart';
import '../database/database.dart';
import '../database/database_lifecycle.dart';
import '../models/calendar_check.dart';
import '../utils/calendar_check_periods.dart';
import 'alert_scheduler.dart';

/// What a write to a stored check came to ([CalendarCheckService.save],
/// [CalendarCheckService.leaveOut], [CalendarCheckService.setEnabled]).
enum CheckWriteOutcome {
  /// The row was written, decided on the row as the table held it.
  written,

  /// The decision changed nothing, and nothing was written.
  unchanged,

  /// Nothing was written: the row is gone, deleted or unreadable here, or
  /// the change cannot be stored as asked.
  refused,
}

/// What a write decided on a stored row: the columns to write, or none.
typedef _Decision = ({
  CalendarChecksCompanion? write,
  CheckWriteOutcome answer,
});

/// Owns `calendar_checks` (**v59**) and publishes it to the synchronous
/// [CalendarChecks] facade — [EventDigestService]'s twin
/// (`docs/calendar-checks-roadmap.md` §4.2): a cache of live rows, one
/// serialized write chain, a cap enforced at [create]. All CRDT stamping
/// lives in [CalendarCheckDao].
///
/// It derives the row's `notifies` from the check on every write, and it
/// never writes a check this build cannot read: only [delete] may touch an
/// unreadable row, so a newer build's payload is never replaced by the
/// placeholders it decoded to here. It calls no bloc, and the alert
/// scheduler only to ask a pass after a write ([_serializeAsking]).
class CalendarCheckService {
  static CalendarCheckService? _instance;
  static const Uuid _uuid = Uuid();

  /// The first construction while it is in flight, so two callers racing it
  /// share one load rather than each publishing its own.
  static Future<CalendarCheckService>? _initializing;

  /// Bumped by every [reset]; with [DatabaseLifecycle.generation] it is how a
  /// construction tells, past each await, that a switch overtook it
  /// ([EventDigestService._generation]'s reason).
  static int _generation = 0;

  late CalendarCheckDao _dao;

  /// The [_generation] and [DatabaseLifecycle.generation] this instance was
  /// built in; once either moves, it is a leftover and [_load] publishes
  /// nothing.
  final int _bornIn;
  final int _bornInLifecycle;

  CalendarCheckService._(this._bornIn, this._bornInLifecycle);

  static Future<CalendarCheckService> getInstance() =>
      _createOnce(AppDatabase.getInstance);

  /// Whether a built instance holds the facade now — one still being built
  /// is not: what it reads is not known to be from before a given write.
  /// The sync hooks ask it rather than build one to learn what the table
  /// held before a pull.
  static bool get isLive => _instance != null;

  /// Binds the singleton to an arbitrary [AppDatabase] so tests run the real
  /// DAO against `NativeDatabase.memory()`. Never use it in app code.
  @visibleForTesting
  static Future<CalendarCheckService> forTesting(AppDatabase db) =>
      _createOnce(() async => db);

  /// One construction at a time, and never one a database switch overtook:
  /// that one read the database just closed, so it discards itself and
  /// hands its caller the one the new database installs.
  static Future<CalendarCheckService> _createOnce(
    Future<AppDatabase> Function() open,
  ) {
    final existing = _instance;
    if (existing != null) return Future.value(existing);
    final pending = _initializing;
    if (pending != null) return pending;
    late final Future<CalendarCheckService> creating;
    creating = () async {
      final generation = _generation;
      final lifecycle = DatabaseLifecycle.generation;
      bool overtaken() =>
          generation != _generation ||
          lifecycle != DatabaseLifecycle.generation;

      Future<CalendarCheckService> restart() async {
        if (identical(_initializing, creating)) _initializing = null;
        final service = await _createOnce(open);
        // Only what the replacement actually read is worth publishing over
        // what this construction may already have published: a replacement
        // whose read failed holds the empty list, which would read as "no
        // checks" ([EventDigestService]'s restart).
        if (service._published) CalendarChecks.updateCache(service._cache);
        return service;
      }

      try {
        final db = await open();
        if (overtaken()) return await restart();
        final service = CalendarCheckService._(generation, lifecycle);
        service._dao = db.calendarCheckDao;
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

  /// Drops the cached singleton and clears the facade, so a check from a
  /// closed database can neither list nor arm before the next [getInstance]
  /// republishes. Invoked by [DatabaseLifecycle].
  static void reset() {
    _generation++;
    _instance = null;
    _initializing = null;
    CalendarChecks.resetCache();
  }

  List<CalendarCheck> _cache = const [];

  /// Whether [_cache] reflects a read that succeeded.
  bool _published = false;

  /// The tail of the write chain — `null` while idle (see [_serialize]).
  Future<void>? _writes;

  List<CalendarCheck> get checks => _cache;

  bool get isFull => _cache.length >= CheckMetrics.maxChecks;

  Future<void> reload() => _load();

  /// [EventDigestService]'s write chain: every mutation waits for the one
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

  /// [_serialize] for a write an armed notice must hear of. A check's notice
  /// is judged and worded when it is armed, so after an edit, a pause, a
  /// resume, a delete or a period left out it would keep its old words — or
  /// stand at all — until the next launch or resume. A pass is asked when the
  /// facade moved across the write and a check notified on either side of it
  /// (switching the last notice off still asks: the pass cancels it); a
  /// refused or unchanged write asks none. Any check notifying, not the
  /// written one — the facade's rule that
  /// [AlertScheduler.reportDigestOrCheckNotifies] reads — so a write to a
  /// quiet check beside a notifying one asks a pass that changes nothing.
  /// Unawaited and after the write's link, never inside it: the pass reads
  /// this store.
  Future<T> _serializeAsking<T>(Future<T> Function() write) async {
    var ask = false;
    final written = await _serialize(() async {
      final revision = CalendarChecks.revision;
      final notified = CalendarChecks.anyNotifying;
      final result = await write();
      ask =
          CalendarChecks.revision != revision &&
          (notified || CalendarChecks.anyNotifying);
      return result;
    });
    if (ask) {
      unawaited(
        AlertScheduler.reconcileAllQuietly(AlertReconcileReason.eventChanged),
      );
    }
    return written;
  }

  /// Re-reads the table and publishes it. A read that fails publishes
  /// nothing and keeps the cache it had: an empty facade would read as "no
  /// checks" to whatever plans from it.
  ///
  /// Nor does a read of an instance a [reset] or a database switch has
  /// retired: a write chain of the old instance that lands after the switch
  /// would otherwise refill the facade the switch had just cleared.
  Future<void> _load() async {
    final List<CalendarCheckRow> rows;
    try {
      rows = await _dao.getAll();
    } catch (e) {
      debugPrint('[CalendarCheckService] Load error: $e');
      return;
    }
    if (_bornIn != _generation ||
        _bornInLifecycle != DatabaseLifecycle.generation) {
      return;
    }
    _cache = List.unmodifiable(rows.map(_rowToCheck));
    _published = true;
    CalendarChecks.updateCache(_cache);
  }

  /// Saves [draft] as a new check under a fresh id, appended to the end of
  /// the display order and made now; the draft's own id, position and
  /// creation time are ignored.
  ///
  /// Returns `null` when the table already holds [CheckMetrics.maxChecks],
  /// or when [draft] cannot be stored as a payload this build reads back —
  /// refusals the caller reports. What is stored and published is the
  /// normalised check ([_normalised]), not the draft.
  Future<CalendarCheck?> create(CalendarCheck draft) {
    return _serializeAsking(() async {
      if (isFull) return null;
      final id = _uuid.v4();
      final check = _normalised(
        draft.copyWith(
          id: id,
          name: draft.name.trim(),
          sortOrder: await _dao.nextSortOrder(),
          createdAt: DateTime.now(),
        ),
      );
      if (check == null) return null;
      await _dao.upsertCheck(_toCompanion(check));
      await _load();
      return CalendarChecks.byId(id) ?? check;
    });
  }

  /// Writes [draft] in place — an edit. With [base], the draft its form
  /// opened with, it lands field by field on the check as the table holds
  /// it ([CalendarCheck.landOn], EH, EL); with none it is written whole —
  /// every field the draft holds over whatever landed since its copy was
  /// taken, so a pulled rename or rule is put back unseen. No caller in
  /// `lib/` saves without a base — an editor's Save always hands one — and a
  /// new caller leaves it out only for a draft that is the stored check as
  /// it means to write it whole, as the suites do. Either way `created_at`,
  /// `enabled` and the position stay the row's: [setEnabled] is the one
  /// writer of `enabled`. The name is trimmed as [create] trims it.
  ///
  /// Refused for a check gone, deleted or unreadable in the table — the
  /// editor may stand open over a pull that took it, and the write would
  /// bring it back or flatten a newer build's payload — and for a landing
  /// that cannot be stored readable. A landing equal to the row is
  /// [CheckWriteOutcome.unchanged] and writes nothing: a stamped no-op
  /// could win a merge over a real edit made on another device.
  Future<CheckWriteOutcome> save(CalendarCheck draft, {CalendarCheck? base}) {
    return _rewrite(
      draft.id,
      (stored) => _payloadWrite(
        stored,
        base == null ? draft : draft.landOn(stored, from: base),
      ),
    );
  }

  /// A period left out ([leaveOut]) or counted again (N, EI), from [start]
  /// to [end] as the sheet showed it per [kind], applied to the left-out
  /// days of the row as stored; every other field is the row's.
  /// [CheckWriteOutcome.unchanged] when the check is judged per another
  /// period now — under it the start would leave out a whole month under a
  /// week's words (DZ) — or when the set would not change; refused past
  /// [CheckMetrics.maxExcused], where the store would keep the newest days
  /// and drop this one or the oldest unsaid (CV).
  ///
  /// A custom length is judged per the same kind only while [start] to
  /// [end] is still one of its periods: a length or a first day edited
  /// elsewhere moves the blocks under an open sheet. A one-time check is
  /// never left out (FE): its one period is the whole check.
  ///
  /// [kind] is `covariant` so a fake store written when it was a
  /// `TargetPeriod` still overrides this.
  Future<CheckWriteOutcome> leaveOut(
    String id, {
    required DateTime start,
    required DateTime end,
    required bool leaveOut,
    required covariant PeriodShape kind,
  }) {
    return _rewrite(id, (stored) {
      final shape = stored.shape;
      if (shape != kind || shape.isOnce) return _unchanged;
      if (!shape.isCalendar) {
        final periods = CalendarCheckPeriods.of(
          stored,
          weekStart: start.weekday,
        );
        if (periods.startOf(start) != start || periods.endOf(start) != end) {
          return _unchanged;
        }
      }
      final excused = stored.excusedWith(
        start: start,
        end: end,
        leaveOut: leaveOut,
      );
      if (excused.length > CheckMetrics.maxExcused) return _refused;
      if (setEquals(excused, stored.excused)) return _unchanged;
      return _payloadWrite(stored, stored.copyWith(excused: excused));
    });
  }

  /// Pause or resume: the `enabled` column alone, never the payload.
  /// Refused for a check gone, deleted or unreadable in the table — a
  /// paused unreadable row stays paused, since this build cannot judge it.
  Future<CheckWriteOutcome> setEnabled(String id, bool enabled) {
    return _rewrite(
      id,
      (stored) => stored.enabled == enabled
          ? _unchanged
          : (
              write: CalendarChecksCompanion(enabled: Value(enabled)),
              answer: CheckWriteOutcome.written,
            ),
    );
  }

  /// The one write allowed on an unreadable row.
  Future<void> delete(String id) {
    return _serializeAsking(() async {
      await _dao.softDeleteById(id);
      await _load();
    });
  }

  static const _Decision _refused = (
    write: null,
    answer: CheckWriteOutcome.refused,
  );
  static const _Decision _unchanged = (
    write: null,
    answer: CheckWriteOutcome.unchanged,
  );

  /// A write to a stored check, decided by [decide] on the row as the table
  /// holds it, in the transaction that writes it (EK): this service's list
  /// is behind the table from the moment a pull's pages commit until the
  /// apply hook reloads it, and a decision on it put a pulled rename back,
  /// brought a deleted check back and flattened a newer payload. A row gone,
  /// deleted or unreadable here never reaches [decide].
  ///
  /// The list is read again after a write, and after any answer that found
  /// the list's copy behind the row it read (EO): a resume that changed
  /// nothing over a list a failed re-read left paused would otherwise leave
  /// the page wrong until some other write. Never after every answer: an
  /// unchanged save over a list in step asks no alert pass.
  Future<CheckWriteOutcome> _rewrite(
    String id,
    _Decision Function(CalendarCheck stored) decide,
  ) {
    return _serializeAsking(() async {
      var behind = false;
      final outcome = await _dao.rewriteLive(id, (row) {
        final stored = row == null ? null : _rowToCheck(row);
        behind = _listed(id) != stored;
        if (stored == null) return _refused;
        return stored.isReadable ? decide(stored) : _refused;
      });
      if (outcome == CheckWriteOutcome.written || behind) await _load();
      return outcome;
    });
  }

  /// The list's copy of the check under [id], or `null` when it holds none.
  CalendarCheck? _listed(String id) {
    for (final check in _cache) {
      if (check.id == id) return check;
    }
    return null;
  }

  /// [check] stored over [stored]'s payload and name, `enabled` and the
  /// position left as the row holds them; compared after normalising, so a
  /// check that would read back as [stored] writes nothing.
  static _Decision _payloadWrite(CalendarCheck stored, CalendarCheck check) {
    final normalised = _normalised(
      check.copyWith(
        name: check.name.trim(),
        enabled: stored.enabled,
        sortOrder: stored.sortOrder,
        createdAt: stored.createdAt,
      ),
    );
    if (normalised == null) return _refused;
    if (normalised == stored) return _unchanged;
    return (
      write: _toCompanion(normalised).copyWith(
        enabled: const Value.absent(),
        sortOrder: const Value.absent(),
      ),
      answer: CheckWriteOutcome.written,
    );
  }

  /// [check] as this build reads it back from its own payload, or `null`
  /// when that payload cannot be written (a NaN or infinite number) or does
  /// not decode readable (no rule, too many, a number rule without its
  /// number) — a row nothing could write again.
  ///
  /// Decoding clamps what encoding writes as given (a target, an offset, the
  /// left-out days), so storing the draft would publish one check and keep
  /// another: the next save of the unchanged model would rewrite the row and
  /// bump its version, a no-op that wins merges once checks sync. Storing
  /// the read-back makes saving a published check again the DAO's unchanged
  /// save.
  static CalendarCheck? _normalised(CalendarCheck check) {
    final String payload;
    try {
      payload = check.encodePayload();
    } catch (e) {
      debugPrint('[CalendarCheckService] Not storable: $e');
      return null;
    }
    final decoded = CalendarCheck.fromRow(
      id: check.id,
      name: check.name,
      payload: payload,
      enabled: check.enabled,
      sortOrder: check.sortOrder,
      createdAt: check.createdAt,
    );
    return decoded.isReadable ? decoded : null;
  }

  // ── Backup export / import ───────────────────────────────────────────

  /// Live checks only, without CRDT identity — a backup is not a sync
  /// channel. The payload is exported **verbatim**, never re-encoded, so a
  /// field a newer build wrote survives the trip; `notifies` rides along for
  /// the same reason.
  Future<List<Map<String, dynamic>>> exportData() async {
    final rows = await _dao.getAll();
    return [
      for (final row in rows)
        {
          'id': row.id,
          'name': row.name,
          'payload': row.payload,
          'enabled': row.enabled,
          'notifies': row.notifies,
          'sortOrder': row.sortOrder,
          'createdAtMs': row.createdAt.millisecondsSinceEpoch,
          'updatedAtMs': row.updatedAt.millisecondsSinceEpoch,
          if (row.ownerId != null) 'ownerId': row.ownerId,
        },
    ];
  }

  /// Wipe-then-reinsert, [EventDigestService.importData]'s shape: ids, audit
  /// timestamps and order preserved, identity stamped fresh by the DAO,
  /// malformed rows skipped, no cap. A payload this build cannot read is
  /// stored as written and keeps the `notifies` it came with; a readable
  /// one's is derived, as every write's is. Returns how many object rows
  /// were skipped, for the restore to report.
  Future<int> importData(List<dynamic> data) {
    return _serialize(() => _importData(data));
  }

  Future<int> _importData(List<dynamic> data) async {
    await _dao.deleteAll();
    final companions = <CalendarChecksCompanion>[];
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
        final enabled = map['enabled'];
        final notifies = map['notifies'];
        final now = DateTime.now();
        final createdAtMs = map['createdAtMs'];
        final updatedAtMs = map['updatedAtMs'];
        final createdAt = createdAtMs is int
            ? DateTime.fromMillisecondsSinceEpoch(createdAtMs)
            : now;
        final decoded = CalendarCheck.fromRow(
          id: id,
          name: name,
          payload: payload,
          createdAt: createdAt,
        );
        companions.add(
          CalendarChecksCompanion(
            id: Value(id),
            name: Value(name),
            payload: Value(payload),
            enabled: Value(enabled is bool ? enabled : true),
            notifies: Value(
              decoded.isReadable ? decoded.notifies : notifies == true,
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
      } catch (e) {
        skipped++;
        debugPrint('[CalendarCheckService] Import row error: $e');
      }
    }
    await _dao.importAll(companions);
    await _load();
    return skipped;
  }

  static CalendarCheck _rowToCheck(CalendarCheckRow row) {
    return CalendarCheck.fromRow(
      id: row.id,
      name: row.name,
      payload: row.payload,
      enabled: row.enabled,
      sortOrder: row.sortOrder,
      createdAt: row.createdAt,
    );
  }

  static CalendarChecksCompanion _toCompanion(CalendarCheck check) {
    return CalendarChecksCompanion(
      id: Value(check.id),
      name: Value(check.name),
      payload: Value(check.encodePayload()),
      enabled: Value(check.enabled),
      notifies: Value(check.notifies),
      sortOrder: Value(check.sortOrder),
      createdAt: Value(check.createdAt),
    );
  }
}
