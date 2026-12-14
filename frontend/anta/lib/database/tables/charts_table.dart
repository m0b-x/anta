import 'package:drift/drift.dart';

/// Note charts (**v61**) — a saved chart definition: which notes to read, how
/// a value is found on a line, how it is drawn
/// (`docs/note-charts-roadmap.md` §4.2).
///
/// `calendar_checks` column for column, less `enabled` and `notifies`: rules,
/// source, series and range ride one JSON blob ([payload],
/// `SavedChart.encodePayload`) a newer build can extend. No value of a chart
/// is stored — the notes' text stays the only place its points live (H) — so
/// the table holds the definition alone. Born synced, CRDT block and
/// `owner_id` included (Q). No index: fifty rows.
@DataClassName('ChartRow')
class Charts extends Table {
  @override
  String get tableName => 'charts';

  TextColumn get id => text()();
  TextColumn get name => text().withDefault(const Constant(''))();

  /// `SavedChart.encodePayload()` — see the class doc.
  TextColumn get payload => text()();

  IntColumn get sortOrder => integer().withDefault(const Constant(0))();

  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  TextColumn get hlcTimestamp => text()();
  TextColumn get deviceId => text()();
  IntColumn get version => integer().withDefault(const Constant(1))();
  BoolColumn get isDeleted => boolean().withDefault(const Constant(false))();
  DateTimeColumn get deletedAt => dateTime().nullable()();

  TextColumn get ownerId => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};
}
