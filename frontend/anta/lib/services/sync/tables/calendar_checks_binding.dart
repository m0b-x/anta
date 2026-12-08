import '../../../database/database.dart';
import '../sync_gateway.dart';
import '../sync_table_binding.dart';

/// `calendar_checks` on the wire: the digests' map plus `notifies`, the
/// payload verbatim so a field a newer build wrote survives. A check is its
/// owner's alone: never shared, never read by a partner
/// (`docs/calendar-checks-roadmap.md` §4.12).
final class CalendarChecksBinding extends SyncTableBinding<CalendarCheckRow> {
  const CalendarChecksBinding();

  @override
  String get table => 'calendar_checks';

  @override
  SyncInvalidation get invalidation => SyncInvalidation.alerts;

  @override
  Future<List<CalendarCheckRow>> loadByKeys(
    AppDatabase db,
    Iterable<String> rowKeys,
  ) => db.calendarCheckDao.getByIdsIncludingDeleted(rowKeys.toList());

  @override
  String rowKeyOf(CalendarCheckRow row) => row.id;

  @override
  Future<SyncEnvelope> encode(
    AppDatabase db,
    CalendarCheckRow row, {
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
        'enabled': row.enabled,
        'notifies': row.notifies,
        'sortOrder': row.sortOrder,
        'createdAtMs': row.createdAt.millisecondsSinceEpoch,
        'updatedAtMs': row.updatedAt.millisecondsSinceEpoch,
        if (row.ownerId != null) 'ownerId': row.ownerId,
      },
    );
  }

  @override
  CalendarCheckRow decode(SyncEnvelope envelope) {
    final f = WireFields(envelope)..expectSame('id', envelope.rowKey);
    return CalendarCheckRow(
      id: envelope.rowKey,
      name: f.field<String>('name', ''),
      payload: f.field<String>('payload', ''),
      enabled: f.field<bool>('enabled', true),
      notifies: f.field<bool>('notifies', false),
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
    return db.calendarCheckDao.mergeRemoteCheck(decode(envelope), floor: floor);
  }
}
