import 'package:drift/drift.dart';

/// Calendar checks (**v59**) — standing rules over categories, "cardio at
/// least 5 times a week" (`docs/calendar-checks-roadmap.md` §4.2).
///
/// `event_digests` column for column plus [notifies]: rules, period, start,
/// left-out periods and notices ride one JSON blob ([payload],
/// `CalendarCheck.encodePayload`) a newer build can extend. Born in its final
/// shape, CRDT block and `owner_id` included, so the slice that joined it to
/// sync (**v60**) changed no column. No index: fifty rows.
@DataClassName('CalendarCheckRow')
class CalendarChecks extends Table {
  @override
  String get tableName => 'calendar_checks';

  TextColumn get id => text()();
  TextColumn get name => text().withDefault(const Constant(''))();

  /// `CalendarCheck.encodePayload()` — see the class doc.
  TextColumn get payload => text()();

  /// False is paused: kept, judged in its history, notifying nothing.
  BoolColumn get enabled => boolean().withDefault(const Constant(true))();

  /// Whether the stored check has a notice on, derived by the service on
  /// every write, so the scheduler's launch fast path asks one `EXISTS`
  /// instead of decoding every payload.
  BoolColumn get notifies => boolean().withDefault(const Constant(false))();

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
