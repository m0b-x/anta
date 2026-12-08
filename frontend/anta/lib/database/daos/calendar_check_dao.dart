import 'package:drift/drift.dart';

import '../crdt/crdt_merge.dart';
import '../crdt/crdt_write.dart';
import '../crdt/merge_outcome.dart';
import '../database.dart';
import '../tables/calendar_checks_table.dart';

part 'calendar_check_dao.g.dart';

/// All CRDT stamping for `calendar_checks` lives here, never in the service
/// — [EventDigestDao] member for member, the outbox included (**v60**,
/// `docs/calendar-checks-roadmap.md` §4.12): every write queues its row, and
/// the rows written before v60 were queued by that step. Conflicts are the
/// row's last write.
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
        final stamp = await db.stampLocal(calendarChecks, id);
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
      final stamp = await db.stampLocal(calendarChecks, id);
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
      final stamp = await db.stampLocal(calendarChecks, id);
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
      final stamp = await db.stampLocal(
        calendarChecks,
        id,
        op: OutboxOp.tombstone,
      );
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
  /// whole archive, each row queued in it as any new local row is.
  Future<void> importAll(List<CalendarChecksCompanion> entries) {
    if (entries.isEmpty) return Future.value();
    return transaction(() async {
      final stamps = [for (final _ in entries) db.newStamp()];
      await batch((b) {
        for (var i = 0; i < entries.length; i++) {
          final entry = entries[i];
          final stamp = stamps[i];
          b.insert(
            calendarChecks,
            entry.copyWith(
              hlcTimestamp: Value(stamp.hlc),
              deviceId: Value(stamp.deviceId),
              version: const Value(1),
              isDeleted: const Value(false),
              deletedAt: const Value(null),
            ),
            mode: InsertMode.insertOrReplace,
          );
          db.enqueueIn(b, calendarChecks, entry.id.value, stamp.hlc);
        }
      });
    });
  }

  /// The rows under [ids], tombstones included: the sync push sends the
  /// tombstone a delete queued, so it reads past the live-row filter.
  Future<List<CalendarCheckRow>> getByIdsIncludingDeleted(List<String> ids) {
    if (ids.isEmpty) return Future.value(const []);
    return (select(calendarChecks)..where((t) => t.id.isIn(ids))).get();
  }

  /// Merges one remote check on the contract of [CrdtMerge.mergeRemoteRow],
  /// its payload verbatim — [EventDigestDao.mergeRemoteDigest]'s twin. A
  /// tombstone writes the stamps, the deletion and the owner and keeps the
  /// rest; what the planner arms follows from the pass the sync hooks ask,
  /// never from here.
  Future<MergeOutcome> mergeRemoteCheck(
    CalendarCheckRow remote, {
    String? floor,
  }) {
    return transaction(() async {
      final local = await _byId(remote.id);
      return CrdtMerge.mergeRemoteRow(
        db,
        table: calendarChecks,
        rowKey: remote.id,
        remoteHlc: remote.hlcTimestamp,
        localHlc: local?.hlcTimestamp,
        floor: floor,
        insert: () => into(calendarChecks).insert(remote),
        overwrite: (applied) async {
          if (remote.isDeleted) {
            await (update(
              calendarChecks,
            )..where((t) => t.id.equals(remote.id))).write(
              CalendarChecksCompanion(
                hlcTimestamp: Value(remote.hlcTimestamp),
                deviceId: Value(remote.deviceId),
                version: Value(remote.version),
                isDeleted: const Value(true),
                deletedAt: Value(remote.deletedAt),
                updatedAt: CrdtMerge.tombstoneUpdatedAt(remote.deletedAt),
                ownerId: Value(remote.ownerId),
              ),
            );
          } else {
            await update(calendarChecks).replace(remote);
          }
          return applied;
        },
      );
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
