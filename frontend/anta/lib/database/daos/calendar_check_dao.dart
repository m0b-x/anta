import 'package:drift/drift.dart';

import '../crdt/crdt_write.dart';
import '../database.dart';
import '../tables/calendar_checks_table.dart';

part 'calendar_check_dao.g.dart';

/// All CRDT stamping for `calendar_checks` lives here, never in the service
/// — [EventDigestDao] member for member, so the table merges like the other
/// saved lists once it syncs.
///
/// Every write stamps with `db.newStamp()` and **queues nothing**: until the
/// checks rework's last slice no check may reach `sync_outbox`, whose pusher
/// ends its run on an entry no binding answers
/// (`docs/calendar-checks-roadmap.md` W, §4.12). That slice moves these
/// writes to `stampLocal` and queues the rows written meanwhile.
///
/// Queueing is what stores the clock, so until then every write stores it
/// itself ([CrdtWrite.persistClock], `sync_metadata` only, in the write's
/// transaction): otherwise a restart with the wall clock set back would
/// stamp a check's next edit below the stamp its row already carries.
@DriftAccessor(tables: [CalendarChecks])
class CalendarCheckDao extends DatabaseAccessor<AppDatabase>
    with _$CalendarCheckDaoMixin {
  CalendarCheckDao(super.db);

  /// Live checks in display order, tie-broken on `id`.
  Future<List<CalendarCheckRow>> getAll() {
    return (select(calendarChecks)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.id),
          ]))
        .get();
  }

  /// Whether a live, enabled check has a notice on — the scheduler's launch
  /// fast path, read from the table because nothing may have loaded the
  /// `CalendarChecks` facade yet. The stored columns alone: a row the
  /// service would decode unreadable still answers yes, which costs a pass,
  /// never an alarm.
  Future<bool> hasNotifying() async {
    final row = await customSelect(
      'SELECT EXISTS(SELECT 1 FROM calendar_checks '
      'WHERE is_deleted = 0 AND enabled = 1 AND notifies = 1) AS hit',
      readsFrom: {calendarChecks},
    ).getSingle();
    return row.read<int>('hit') != 0;
  }

  /// Inserts a new check or updates an existing one in place — a version
  /// bump from the stored row, `created_at` left alone, a tombstone
  /// resurrected rather than duplicated, an unchanged save of a live check
  /// not written at all ([EventDigestDao.upsertDigest]).
  Future<void> upsertCheck(CalendarChecksCompanion entry) {
    return transaction(() async {
      final id = entry.id.value;
      final existing = await _byId(id);
      final now = DateTime.now();

      if (existing == null) {
        final stamp = db.newStamp();
        await db.persistClock();
        await into(calendarChecks).insert(
          entry.copyWith(
            createdAt: entry.createdAt.present ? entry.createdAt : Value(now),
            updatedAt: Value(now),
            hlcTimestamp: Value(stamp.hlc),
            deviceId: Value(stamp.deviceId),
            version: const Value(1),
            isDeleted: const Value(false),
            deletedAt: const Value(null),
          ),
        );
        return;
      }

      if (!existing.isDeleted && db.changesNothing(existing, entry)) return;
      final stamp = db.newStamp();
      await db.persistClock();
      await (update(calendarChecks)..where((t) => t.id.equals(id))).write(
        entry.copyWith(
          createdAt: const Value.absent(),
          updatedAt: Value(now),
          hlcTimestamp: Value(stamp.hlc),
          deviceId: Value(stamp.deviceId),
          version: Value(existing.version + 1),
          isDeleted: const Value(false),
          deletedAt: const Value(null),
        ),
      );
    });
  }

  /// Writes the `enabled` column alone, with the stamps — never the payload,
  /// so a pause cannot re-encode a check this build reads only in part. A
  /// missing row, a tombstone, or the value already stored is a no-op: an
  /// unchanged write must not bump `version` and win a merge over a real
  /// edit elsewhere.
  Future<void> setEnabled(String id, bool enabled) {
    return transaction(() async {
      final existing = await _byId(id);
      if (existing == null ||
          existing.isDeleted ||
          existing.enabled == enabled) {
        return;
      }
      final stamp = db.newStamp();
      await db.persistClock();
      await (update(calendarChecks)..where((t) => t.id.equals(id))).write(
        CalendarChecksCompanion(
          enabled: Value(enabled),
          updatedAt: Value(DateTime.now()),
          hlcTimestamp: Value(stamp.hlc),
          deviceId: Value(stamp.deviceId),
          version: Value(existing.version + 1),
        ),
      );
    });
  }

  /// Soft-deletes a check so the delete carries an order once devices
  /// merge. A missing or already-tombstoned row is a no-op.
  Future<void> softDeleteById(String id) {
    return transaction(() async {
      final existing = await _byId(id);
      if (existing == null || existing.isDeleted) return;

      final now = DateTime.now();
      final stamp = db.newStamp();
      await db.persistClock();
      await (update(calendarChecks)..where((t) => t.id.equals(id))).write(
        CalendarChecksCompanion(
          isDeleted: const Value(true),
          deletedAt: Value(now),
          updatedAt: Value(now),
          hlcTimestamp: Value(stamp.hlc),
          deviceId: Value(stamp.deviceId),
          version: Value(existing.version + 1),
        ),
      );
    });
  }

  /// Next free display position. Tombstones count: reusing a dead check's
  /// slot would reorder the list if that check is ever resurrected.
  Future<int> nextSortOrder() async {
    final row = await customSelect(
      'SELECT COALESCE(MAX(sort_order), -1) AS max_order FROM calendar_checks',
      readsFrom: {calendarChecks},
    ).getSingle();
    return row.read<int>('max_order') + 1;
  }

  /// Inserts checks while preserving the caller's audit fields; identity is
  /// stamped **fresh** — a backup is not a sync channel. One batch for the
  /// whole archive.
  Future<void> importAll(List<CalendarChecksCompanion> entries) {
    if (entries.isEmpty) return Future.value();
    return transaction(() async {
      final stamps = [for (final _ in entries) db.newStamp()];
      await db.persistClock();
      await batch((b) {
        for (var i = 0; i < entries.length; i++) {
          final stamp = stamps[i];
          b.insert(
            calendarChecks,
            entries[i].copyWith(
              hlcTimestamp: Value(stamp.hlc),
              deviceId: Value(stamp.deviceId),
              version: const Value(1),
              isDeleted: const Value(false),
              deletedAt: const Value(null),
            ),
            mode: InsertMode.insertOrReplace,
          );
        }
      });
    });
  }

  /// The **hard** wipe, tombstones included, for the import path.
  Future<void> deleteAll() {
    return delete(calendarChecks).go();
  }

  Future<CalendarCheckRow?> _byId(String id) {
    return (select(
      calendarChecks,
    )..where((t) => t.id.equals(id))).getSingleOrNull();
  }
}
