import '../../../database/database.dart';
import '../sync_gateway.dart';
import '../sync_table_binding.dart';

/// `charts` on the wire: the map of `ChartService.exportData`, the payload
/// verbatim so a field a newer build wrote survives. A chart is its owner's
/// alone: never shared, never read by a partner, and a partner's note is
/// never one of its sources (`docs/note-charts-roadmap.md` M). Bound in the
/// slice that created the table, so no row of it ever waited for a binding
/// (Q).
final class ChartsBinding extends SyncTableBinding<ChartRow> {
  const ChartsBinding();

  @override
  String get table => 'charts';

  @override
  SyncInvalidation get invalidation => SyncInvalidation.charts;

  @override
  Future<List<ChartRow>> loadByKeys(AppDatabase db, Iterable<String> rowKeys) =>
      db.chartDao.getByIdsIncludingDeleted(rowKeys.toList());

  @override
  String rowKeyOf(ChartRow row) => row.id;

  @override
  Future<SyncEnvelope> encode(
    AppDatabase db,
    ChartRow row, {
    required String boundUid,
  }) async {
    return envelopeOf(
      table: table,
      rowKey: row.id,
      hlc: row.hlcTimestamp,
      deviceId: row.deviceId,
      version: row.version,
      isDeleted: row.isDeleted,
      ownerId: row.ownerId ?? boundUid,
      data: () => {
        'id': row.id,
        'name': row.name,
        'payload': row.payload,
        'sortOrder': row.sortOrder,
        'createdAtMs': row.createdAt.millisecondsSinceEpoch,
        'updatedAtMs': row.updatedAt.millisecondsSinceEpoch,
        if (row.ownerId != null) 'ownerId': row.ownerId,
      },
    );
  }

  @override
  ChartRow decode(SyncEnvelope envelope) {
    final f = WireFields(envelope)..expectSame('id', envelope.rowKey);
    return ChartRow(
      id: envelope.rowKey,
      name: f.field<String>('name', ''),
      payload: f.field<String>('payload', ''),
      sortOrder: f.field<int>('sortOrder', 0),
      createdAt: f.fieldMs('createdAtMs'),
      updatedAt: f.fieldMs('updatedAtMs'),
      hlcTimestamp: envelope.hlc,
      deviceId: envelope.deviceId,
      version: envelope.version,
      isDeleted: isTombstone(envelope),
      deletedAt: deletedAtOf(envelope),
      ownerId: envelope.ownerId,
    );
  }

  @override
  Future<MergeOutcome> mergeRemote(
    AppDatabase db,
    SyncEnvelope envelope, {
    String? floor,
  }) {
    return db.chartDao.mergeRemoteChart(decode(envelope), floor: floor);
  }
}
