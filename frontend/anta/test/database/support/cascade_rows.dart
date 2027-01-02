import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';

/// One row of a table an event's delete cascades over, as it is stored.
typedef CascadeRow = ({
  bool isDeleted,
  bool hasDeletedAt,
  int version,
  String hlc,
});

/// The five tables a delete and its Undo write, by the column that names the
/// event.
const Map<String, String> cascadeTables = {
  'calendar_events': 'id',
  'calendar_event_absences': 'event_id',
  'calendar_event_occurrences': 'event_id',
  'calendar_event_skips': 'event_id',
  'calendar_event_alerts': 'event_id',
};

/// Every stored row of [eventId], tombstones too, table by table: what a
/// facade patched from a notice cannot say.
Future<Map<String, List<CascadeRow>>> cascadeRows(
  AppDatabase db,
  String eventId,
) async => {
  for (final MapEntry(key: table, value: column) in cascadeTables.entries)
    table: [
      for (final row
          in await db
              .customSelect(
                'SELECT is_deleted, deleted_at, version, hlc_timestamp '
                'FROM $table WHERE $column = ? ORDER BY hlc_timestamp',
                variables: [Variable<String>(eventId)],
              )
              .get())
        (
          isDeleted: row.read<bool>('is_deleted'),
          hasDeletedAt: row.data['deleted_at'] != null,
          version: row.read<int>('version'),
          hlc: row.read<String>('hlc_timestamp'),
        ),
    ],
};

/// That the one row [eventId] has in each of the five tables is live again,
/// written once over its tombstone in [deleted], all five under one stamp and
/// queued under it: another device merges the Undo as a whole.
Future<void> expectRestored(
  AppDatabase db,
  String eventId, {
  required Map<String, List<CascadeRow>> deleted,
}) async {
  final restored = await cascadeRows(db, eventId);
  for (final table in cascadeTables.keys) {
    final tombstone = deleted[table]!.single;
    expect(tombstone.isDeleted, isTrue, reason: '$table was not deleted');
    final row = restored[table]!.single;
    expect(row.isDeleted, isFalse, reason: '$table is not back');
    expect(row.hasDeletedAt, isFalse, reason: table);
    expect(row.version, tombstone.version + 1, reason: table);
    expect(row.hlc.compareTo(tombstone.hlc), isPositive, reason: table);
  }
  final stamp = {for (final rows in restored.values) rows.single.hlc}.single;
  final queued = await db
      .customSelect(
        'SELECT table_name, op FROM sync_outbox WHERE hlc = ?',
        variables: [Variable<String>(stamp)],
      )
      .get();
  expect(
    {
      for (final row in queued)
        row.read<String>('table_name'): row.read<String>('op'),
    },
    {for (final table in cascadeTables.keys) table: 'upsert'},
  );
  expect(queued, hasLength(cascadeTables.length));
}
