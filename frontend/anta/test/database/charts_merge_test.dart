import 'package:drift/drift.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';

import 'support/db_test_support.dart';
import 'support/merge_contract.dart';

/// Guards `ChartDao.mergeRemoteChart`: the shared contract — a newer row
/// wins, an older one is kept out and re-queued, a tombstone deletes, the
/// bind floor — and the payload landing verbatim, a field this build does
/// not know included (`docs/note-charts-roadmap.md` §4.2).
void main() {
  late AppDatabase db;
  late StatementCounter statements;

  setUp(() async {
    statements = StatementCounter();
    db = await openTestDatabase(interceptor: statements);
  });
  tearDown(() async => db.close());

  const payload = '{"v":1,"series":[],"fromTheFuture":true}';

  ChartRow remote(String id, String hlc, {bool deleted = false}) {
    return ChartRow(
      id: id,
      name: 'Pulled',
      payload: payload,
      sortOrder: 3,
      createdAt: DateTime.utc(2026, 3, 1).toLocal(),
      updatedAt: DateTime.utc(2026, 3, 2).toLocal(),
      hlcTimestamp: hlc,
      deviceId: 'remote',
      version: 7,
      isDeleted: deleted,
      deletedAt: deleted ? DateTime.utc(2026, 3, 3).toLocal() : null,
      ownerId: 'uid-1',
    );
  }

  Future<void> seed() => db.chartDao.upsertChart(
    const ChartsCompanion(
      id: Value('g1'),
      name: Value('Mine'),
      payload: Value('{"v":1}'),
    ),
  );

  runMergeContract(
    MergeContract<ChartRow>(
      table: 'charts',
      freshKey: 'pulled',
      seedLocal: (_) async {
        await seed();
        return 'g1';
      },
      remote: remote,
      merge: (db, row, {floor}) =>
          db.chartDao.mergeRemoteChart(row, floor: floor),
      markerColumn: 'payload',
      markerValue: payload,
    ),
    db: () => db,
    statements: () => statements,
  );

  test('a newer chart lands every column, its payload verbatim', () async {
    await seed();

    await db.chartDao.mergeRemoteChart(remote('g1', newerHlc));

    expect(await db.select(db.charts).getSingle(), remote('g1', newerHlc));
  });

  test('an older chart is ignored: the local row stays whole', () async {
    await seed();
    final before = await db.select(db.charts).getSingle();

    await db.chartDao.mergeRemoteChart(remote('g1', olderHlc));

    expect(await db.select(db.charts).getSingle(), before);
  });

  test('a tombstone takes the chart off the live list and keeps its '
      'payload', () async {
    await seed();

    await db.chartDao.mergeRemoteChart(remote('g1', newerHlc, deleted: true));

    expect(await db.chartDao.getAll(), isEmpty);
    final stored = await db.select(db.charts).getSingle();
    expect(stored.isDeleted, isTrue);
    expect(stored.payload, '{"v":1}');
    expect(stored.name, 'Mine');
    expect(stored.hlcTimestamp, newerHlc);
  });
}
