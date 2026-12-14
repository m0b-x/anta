import 'package:drift/drift.dart';

import '../crdt/crdt_merge.dart';
import '../crdt/crdt_write.dart';
import '../crdt/merge_outcome.dart';
import '../database.dart';
import '../tables/charts_table.dart';

part 'chart_dao.g.dart';

/// All CRDT stamping for `charts` lives here, never in the service —
/// [CalendarCheckDao] member for member, less `hasNotifying` (**v61**,
/// `docs/note-charts-roadmap.md` §4.2): the table is born synced, so every
/// write queues its row from the first commit and no row ever needs a queue
/// step (Q). Conflicts are the row's last write.
@DriftAccessor(tables: [Charts])
class ChartDao extends DatabaseAccessor<AppDatabase> with _$ChartDaoMixin {
  ChartDao(super.db);

  /// Live charts in display order, tie-broken on `id`.
  Future<List<ChartRow>> getAll() {
    return (select(charts)
          ..where((t) => t.isDeleted.equals(false))
          ..orderBy([
            (t) => OrderingTerm(expression: t.sortOrder),
            (t) => OrderingTerm(expression: t.id),
          ]))
        .get();
  }

  /// Inserts a new chart or updates an existing one in place — a version
  /// bump from the stored row, `created_at` left alone, a tombstone
  /// resurrected rather than duplicated, an unchanged save of a live chart
  /// not written at all ([CalendarCheckDao.upsertCheck]).
  Future<void> upsertChart(ChartsCompanion entry) {
    return transaction(() async {
      final id = entry.id.value;
      final existing = await _byId(id);
      final now = DateTime.now();

      if (existing == null) {
        final stamp = await db.stampLocal(charts, id);
        await into(charts).insert(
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
      await _writeOver(existing, entry);
    });
  }

  /// Reads the row under [id] and writes what [decide] makes of it, in one
  /// transaction: the decision is taken on the row as the table holds it,
  /// never on a copy a pull may have moved since
  /// ([CalendarCheckDao.rewriteLive]). [decide] is handed `null` for a row
  /// that is gone or tombstoned, and nothing is written then whatever it
  /// answers — this path never brings a chart back. A write is
  /// [upsertChart]'s in place: what [decide]'s companion leaves absent stays
  /// the row's, and one that changes nothing is not written. Answers
  /// [decide]'s answer.
  Future<T> rewriteLive<T>(
    String id,
    ({ChartsCompanion? write, T answer}) Function(ChartRow? live) decide,
  ) {
    return transaction(() async {
      final existing = await _byId(id);
      final live = existing == null || existing.isDeleted ? null : existing;
      final decision = decide(live);
      final write = decision.write;
      if (live != null && write != null && !db.changesNothing(live, write)) {
        await _writeOver(live, write);
      }
      return decision.answer;
    });
  }

  /// [entry] written over [existing] with a fresh stamp and a version bump,
  /// `created_at` left alone, the row live afterwards.
  Future<void> _writeOver(ChartRow existing, ChartsCompanion entry) async {
    final stamp = await db.stampLocal(charts, existing.id);
    await (update(charts)..where((t) => t.id.equals(existing.id))).write(
      entry.copyWith(
        createdAt: const Value.absent(),
        updatedAt: Value(DateTime.now()),
        hlcTimestamp: Value(stamp.hlc),
        deviceId: Value(stamp.deviceId),
        version: Value(existing.version + 1),
        isDeleted: const Value(false),
        deletedAt: const Value(null),
      ),
    );
  }

  /// Soft-deletes a chart so the delete carries an order once devices merge.
  /// A missing or already-tombstoned row is a no-op.
  Future<void> softDeleteById(String id) {
    return transaction(() async {
      final existing = await _byId(id);
      if (existing == null || existing.isDeleted) return;

      final now = DateTime.now();
      final stamp = await db.stampLocal(charts, id, op: OutboxOp.tombstone);
      await (update(charts)..where((t) => t.id.equals(id))).write(
        ChartsCompanion(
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

  /// Puts the live rows named in [orderedIds] in that order, in one
  /// transaction and under one stamp. They are dealt the positions they
  /// already hold between them, lowest first, so a row is written only when
  /// its own position changes: two neighbours swapped are two writes however
  /// long the list is and whatever gaps old deletes left in it, and a row
  /// the caller did not name — a chart a pull merged in after the list was
  /// read — keeps its place. Counting positions from zero instead rewrote
  /// every row after a gap, and each rewrite is a row another device's edit
  /// can lose to. Two held positions that tie are spread upwards first, or
  /// the order asked for would rest on the id tie-break.
  ///
  /// Only the position column is written, so a payload this build cannot
  /// read keeps its bytes (Z). An id that is gone or tombstoned is skipped
  /// and never brought back; one named twice counts where it is first named.
  Future<void> reorderCharts(List<String> orderedIds) {
    return transaction(() async {
      final named = <String>{};
      final live = <ChartRow>[];
      for (final id in orderedIds) {
        if (!named.add(id)) continue;
        final existing = await _byId(id);
        if (existing == null || existing.isDeleted) continue;
        live.add(existing);
      }
      final slots = [for (final row in live) row.sortOrder]..sort();
      for (var at = 1; at < slots.length; at++) {
        if (slots[at] <= slots[at - 1]) slots[at] = slots[at - 1] + 1;
      }

      final now = DateTime.now();
      final stamp = db.newStamp();
      final moved = <String>[];
      for (var at = 0; at < live.length; at++) {
        final row = live[at];
        if (row.sortOrder == slots[at]) continue;

        await (update(charts)..where((t) => t.id.equals(row.id))).write(
          ChartsCompanion(
            sortOrder: Value(slots[at]),
            updatedAt: Value(now),
            hlcTimestamp: Value(stamp.hlc),
            deviceId: Value(stamp.deviceId),
            version: Value(row.version + 1),
          ),
        );
        moved.add(row.id);
      }
      await db.enqueueMany(charts, moved, stamp.hlc);
    });
  }

  /// Next free display position. Tombstones count: reusing a dead chart's
  /// slot would reorder the list if that chart is ever resurrected.
  Future<int> nextSortOrder() async {
    final row = await customSelect(
      'SELECT COALESCE(MAX(sort_order), -1) AS max_order FROM charts',
      readsFrom: {charts},
    ).getSingle();
    return row.read<int>('max_order') + 1;
  }

  /// Inserts charts while preserving the caller's audit fields; identity is
  /// stamped **fresh** — a backup is not a sync channel. One batch for the
  /// whole archive, each row queued in it as any new local row is.
  Future<void> importAll(List<ChartsCompanion> entries) {
    if (entries.isEmpty) return Future.value();
    return transaction(() async {
      final stamps = [for (final _ in entries) db.newStamp()];
      await batch((b) {
        for (var i = 0; i < entries.length; i++) {
          final entry = entries[i];
          final stamp = stamps[i];
          b.insert(
            charts,
            entry.copyWith(
              hlcTimestamp: Value(stamp.hlc),
              deviceId: Value(stamp.deviceId),
              version: const Value(1),
              isDeleted: const Value(false),
              deletedAt: const Value(null),
            ),
            mode: InsertMode.insertOrReplace,
          );
          db.enqueueIn(b, charts, entry.id.value, stamp.hlc);
        }
      });
    });
  }

  /// The rows under [ids], tombstones included: the sync push sends the
  /// tombstone a delete queued, so it reads past the live-row filter.
  Future<List<ChartRow>> getByIdsIncludingDeleted(List<String> ids) {
    if (ids.isEmpty) return Future.value(const []);
    return (select(charts)..where((t) => t.id.isIn(ids))).get();
  }

  /// Merges one remote chart on the contract of [CrdtMerge.mergeRemoteRow],
  /// its payload verbatim — [CalendarCheckDao.mergeRemoteCheck]'s twin. A
  /// tombstone writes the stamps, the deletion and the owner and keeps the
  /// rest.
  Future<MergeOutcome> mergeRemoteChart(ChartRow remote, {String? floor}) {
    return transaction(() async {
      final local = await _byId(remote.id);
      return CrdtMerge.mergeRemoteRow(
        db,
        table: charts,
        rowKey: remote.id,
        remoteHlc: remote.hlcTimestamp,
        localHlc: local?.hlcTimestamp,
        floor: floor,
        insert: () => into(charts).insert(remote),
        overwrite: (applied) async {
          if (remote.isDeleted) {
            await (update(charts)..where((t) => t.id.equals(remote.id))).write(
              ChartsCompanion(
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
            await update(charts).replace(remote);
          }
          return applied;
        },
      );
    });
  }

  /// The **hard** wipe, tombstones included, for the import path.
  Future<void> deleteAll() {
    return delete(charts).go();
  }

  Future<ChartRow?> _byId(String id) {
    return (select(charts)..where((t) => t.id.equals(id))).getSingleOrNull();
  }
}
