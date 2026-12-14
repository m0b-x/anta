// GENERATED CODE - DO NOT MODIFY BY HAND

part of 'chart_dao.dart';

// ignore_for_file: type=lint
mixin _$ChartDaoMixin on DatabaseAccessor<AppDatabase> {
  $ChartsTable get charts => attachedDatabase.charts;
  ChartDaoManager get managers => ChartDaoManager(this);
}

class ChartDaoManager {
  final _$ChartDaoMixin _db;
  ChartDaoManager(this._db);
  $$ChartsTableTableManager get charts =>
      $$ChartsTableTableManager(_db.attachedDatabase, _db.charts);
}
