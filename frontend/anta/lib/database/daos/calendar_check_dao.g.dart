// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'calendar_check_dao.dart';

// ignore_for_file: type=lint
mixin _$CalendarCheckDaoMixin on DatabaseAccessor<AppDatabase> {
  $CalendarChecksTable get calendarChecks => attachedDatabase.calendarChecks;
  CalendarCheckDaoManager get managers => CalendarCheckDaoManager(this);
}

class CalendarCheckDaoManager {
  final _$CalendarCheckDaoMixin _db;
  CalendarCheckDaoManager(this._db);
  $$CalendarChecksTableTableManager get calendarChecks =>
      $$CalendarChecksTableTableManager(
        _db.attachedDatabase,
        _db.calendarChecks,
      );
}
