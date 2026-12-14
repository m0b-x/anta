import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database.dart';

import 'support/db_test_support.dart';

/// `ChartDao`, `CalendarCheckDao` member for member less `hasNotifying`
/// (`docs/note-charts-roadmap.md` §4.2): the table is born synced, so every
/// write that changes a row queues it from the first commit, and a missing
/// or unchanged one queues nothing.
void main() {
  late AppDatabase db;

  setUp(() async => db = await openTestDatabase());
  tearDown(() async => db.close());

  ChartsCompanion chart(
    String id, {
    String name = 'Weight',
    String payload = '{"v":1}',
    int sortOrder = 0,
  }) => ChartsCompanion(
    id: Value(id),
    name: Value(name),
    payload: Value(payload),
    sortOrder: Value(sortOrder),
  );

  Future<ChartRow> row(String id) =>
      (db.select(db.charts)..where((t) => t.id.equals(id))).getSingle();

  Future<List<ChartRow>> allRows() => db.select(db.charts).get();

  Future<int> queued(String table) async {
    final row = await db
        .customSelect(
          'SELECT COUNT(*) AS n FROM sync_outbox WHERE table_name = ?',
          variables: [Variable<String>(table)],
        )
        .getSingle();
    return row.read<int>('n');
  }

  test('an insert stamps the row at version 1', () async {
    await db.chartDao.upsertChart(chart('g1'));

    final stored = await row('g1');
    expect(stored.version, 1);
    expect(stored.isDeleted, isFalse);
    expect(stored.hlcTimestamp, isNotEmpty);
    expect(stored.deviceId, db.deviceId);
    expect(stored.ownerId, isNull);
  });

  test('an unchanged save writes nothing and bumps no version', () async {
    await db.chartDao.upsertChart(chart('g1'));
    final before = await row('g1');

    await db.chartDao.upsertChart(chart('g1'));

    final after = await row('g1');
    expect(after.version, 1);
    expect(after.hlcTimestamp, before.hlcTimestamp);
    expect(after.updatedAt, before.updatedAt);
  });

  test(
    'an edit bumps the version, moves the stamp and keeps created_at',
    () async {
      await db.chartDao.upsertChart(
        chart('g1').copyWith(createdAt: Value(DateTime(2026, 1, 2))),
      );
      final before = await row('g1');

      await db.chartDao.upsertChart(
        chart(
          'g1',
          name: 'Body weight',
        ).copyWith(createdAt: Value(DateTime(2030))),
      );

      final after = await row('g1');
      expect(after.version, 2);
      expect(after.name, 'Body weight');
      expect(after.hlcTimestamp.compareTo(before.hlcTimestamp), greaterThan(0));
      expect(after.createdAt, before.createdAt);
    },
  );

  test(
    'a delete tombstones, and a save resurrects rather than duplicates',
    () async {
      await db.chartDao.upsertChart(chart('g1'));

      await db.chartDao.softDeleteById('g1');
      final tombstone = await row('g1');
      expect(tombstone.isDeleted, isTrue);
      expect(tombstone.deletedAt, isNotNull);
      expect(tombstone.version, 2);
      expect(await db.chartDao.getAll(), isEmpty);

      await db.chartDao.softDeleteById('g1');
      expect(
        (await row('g1')).version,
        2,
        reason: 'a second delete is a no-op',
      );

      await db.chartDao.upsertChart(chart('g1'));
      final back = await row('g1');
      expect(back.isDeleted, isFalse);
      expect(back.deletedAt, isNull);
      expect(back.version, 3);
      expect(await allRows(), hasLength(1));
    },
  );

  test('a reorder writes only the positions that move, in one stamp, and '
      'skips a row gone or deleted', () async {
    await db.chartDao.upsertChart(chart('a', sortOrder: 0));
    await db.chartDao.upsertChart(
      chart('b', payload: '{"v":9,"future":true}', sortOrder: 1),
    );
    await db.chartDao.upsertChart(chart('c', sortOrder: 2));
    await db.chartDao.upsertChart(chart('d', sortOrder: 3));
    await db.chartDao.softDeleteById('d');
    final before = {
      for (final id in ['a', 'b', 'c', 'd']) id: await row(id),
    };
    final queuedBefore = await queued('charts');

    await db.chartDao.reorderCharts(['missing', 'd', 'a', 'c', 'b']);

    final a = await row('a');
    expect(a.sortOrder, 0);
    expect(a.version, before['a']!.version, reason: 'kept its place');
    expect(a.hlcTimestamp, before['a']!.hlcTimestamp);

    final b = await row('b');
    final c = await row('c');
    expect([c.sortOrder, b.sortOrder], [1, 2]);
    expect([c.version, b.version], [2, 2]);
    expect(b.payload, before['b']!.payload, reason: 'the position alone');
    expect(b.name, before['b']!.name);
    expect(b.hlcTimestamp, c.hlcTimestamp, reason: 'one stamp for the move');
    expect(b.hlcTimestamp.compareTo(before['b']!.hlcTimestamp), greaterThan(0));
    expect(b.deviceId, db.deviceId);

    final d = await row('d');
    expect(d.isDeleted, isTrue, reason: 'never resurrected');
    expect(d.version, before['d']!.version);
    expect(await queued('charts'), queuedBefore, reason: 'one entry per row');
    expect(await db.chartDao.getAll().then((rows) => rows.map((r) => r.id)), [
      'a',
      'c',
      'b',
    ]);
  });

  /// The outbox's stamp for a chart, the one a push sends.
  Future<String> queuedHlc(String id) async {
    final entry = await db
        .customSelect(
          'SELECT hlc FROM sync_outbox WHERE table_name = ? AND row_key = ?',
          variables: [Variable<String>('charts'), Variable<String>(id)],
        )
        .getSingle();
    return entry.read<String>('hlc');
  }

  Future<List<String>> listed() =>
      db.chartDao.getAll().then((rows) => [for (final r in rows) r.id]);

  test('two neighbours swapped in a list with gaps are two writes: the rest '
      'keep their rows and their queued stamps', () async {
    for (final (id, at) in [('a', 0), ('b', 4), ('c', 9), ('d', 10)]) {
      await db.chartDao.upsertChart(chart(id, sortOrder: at));
    }
    final before = {
      for (final id in ['a', 'b', 'c', 'd']) id: await row(id),
    };
    final queuedStamps = {
      for (final id in ['a', 'b', 'c', 'd']) id: await queuedHlc(id),
    };

    await db.chartDao.reorderCharts(['a', 'c', 'b', 'd']);

    expect(await listed(), ['a', 'c', 'b', 'd']);
    expect([(await row('c')).sortOrder, (await row('b')).sortOrder], [4, 9]);
    for (final id in ['a', 'd']) {
      final kept = await row(id);
      expect(kept.sortOrder, before[id]!.sortOrder, reason: id);
      expect(kept.version, before[id]!.version, reason: id);
      expect(kept.hlcTimestamp, before[id]!.hlcTimestamp, reason: id);
      expect(await queuedHlc(id), queuedStamps[id], reason: id);
    }
    final moved = (await row('b')).hlcTimestamp;
    expect((await row('c')).hlcTimestamp, moved);
    expect(moved.compareTo(before['b']!.hlcTimestamp), greaterThan(0));
    expect([await queuedHlc('b'), await queuedHlc('c')], [moved, moved]);
  });

  test('a row the caller did not name keeps its place among the moved '
      'ones', () async {
    for (final (id, at) in [('a', 0), ('b', 1), ('late', 2), ('c', 3)]) {
      await db.chartDao.upsertChart(chart(id, sortOrder: at));
    }
    final late = await row('late');

    await db.chartDao.reorderCharts(['c', 'b', 'a']);

    expect(await listed(), ['c', 'b', 'late', 'a']);
    final after = await row('late');
    expect(after.version, late.version);
    expect(after.hlcTimestamp, late.hlcTimestamp);
    expect((await row('b')).version, 1, reason: 'b stayed where it was');
  });

  test('positions that tie are spread, so the order asked for does not '
      'rest on the ids', () async {
    for (final id in ['a', 'b', 'c']) {
      await db.chartDao.upsertChart(chart(id, sortOrder: 5));
    }

    await db.chartDao.reorderCharts(['c', 'a', 'b']);

    expect(await listed(), ['c', 'a', 'b']);
    expect(
      [
        for (final id in ['c', 'a', 'b']) (await row(id)).sortOrder,
      ],
      [5, 6, 7],
    );
    expect((await row('c')).version, 1, reason: 'c already held 5');
  });

  test('the order already held, or an id named twice, writes nothing '
      'more', () async {
    for (final (id, at) in [('a', 0), ('b', 3)]) {
      await db.chartDao.upsertChart(chart(id, sortOrder: at));
    }

    await db.chartDao.reorderCharts(['a', 'b']);
    expect([(await row('a')).version, (await row('b')).version], [1, 1]);

    await db.chartDao.reorderCharts(['b', 'a', 'b']);
    expect(await listed(), ['b', 'a']);
    expect([(await row('a')).version, (await row('b')).version], [2, 2]);
  });

  /// The store's edit: the companion [write] put on the row as the table
  /// holds it, asked whatever that row is, so what refuses a row gone or
  /// deleted, or a write that changes nothing, is the DAO.
  Future<void> rewriteName(String id, String name) => db.chartDao.rewriteLive(
    id,
    (_) => (write: ChartsCompanion(name: Value(name)), answer: null),
  );

  test('rewriteLive writes what its decision names alone, and never a row '
      'gone or deleted', () async {
    await db.chartDao.upsertChart(
      chart('g1', payload: '{"v":7,"future":true}', sortOrder: 3),
    );
    final before = await row('g1');

    await rewriteName('g1', 'Renamed');

    final after = await row('g1');
    expect(after.name, 'Renamed');
    expect(after.version, 2);
    expect(after.payload, before.payload);
    expect(after.sortOrder, before.sortOrder);
    expect(after.createdAt, before.createdAt);

    await rewriteName('g1', 'Renamed');
    expect((await row('g1')).version, 2, reason: 'the same value is a no-op');

    await db.chartDao.softDeleteById('g1');
    await rewriteName('g1', 'Back');
    final tombstone = await row('g1');
    expect(tombstone.name, 'Renamed', reason: 'a tombstone stays');
    expect(tombstone.isDeleted, isTrue);

    await rewriteName('missing', 'Nothing');
    expect(await allRows(), hasLength(1));
  });

  test(
    'rewriteLive hands the decision the row as the table holds it',
    () async {
      await db.chartDao.upsertChart(chart('g1', name: 'Stored', sortOrder: 2));
      await db.chartDao.upsertChart(chart('gone'));
      await db.chartDao.softDeleteById('gone');

      final seen = <String, ChartRow?>{};
      for (final id in ['g1', 'gone', 'missing']) {
        await db.chartDao.rewriteLive(id, (live) {
          seen[id] = live;
          return (write: null, answer: null);
        });
      }

      expect(seen['g1']?.name, 'Stored');
      expect(seen['g1']?.sortOrder, 2);
      expect(seen['gone'], isNull, reason: 'a tombstone reads as gone');
      expect(seen['missing'], isNull);
      expect(await allRows(), hasLength(2), reason: 'no decision wrote');
    },
  );

  test('a delete of a row that was never stored writes nothing', () async {
    await db.chartDao.softDeleteById('missing');

    expect(await allRows(), isEmpty);
  });

  test('nextSortOrder counts tombstones', () async {
    expect(await db.chartDao.nextSortOrder(), 0);
    await db.chartDao.upsertChart(chart('g1', sortOrder: 4));
    await db.chartDao.softDeleteById('g1');

    expect(await db.chartDao.nextSortOrder(), 5);
  });

  test('getAll lists live rows by order, then id', () async {
    await db.chartDao.upsertChart(chart('b', sortOrder: 1));
    await db.chartDao.upsertChart(chart('a', sortOrder: 1));
    await db.chartDao.upsertChart(chart('z', sortOrder: 0));

    expect([for (final r in await db.chartDao.getAll()) r.id], ['z', 'a', 'b']);
  });

  test('getByIdsIncludingDeleted reads past the live filter', () async {
    await db.chartDao.upsertChart(chart('g1'));
    await db.chartDao.upsertChart(chart('gone'));
    await db.chartDao.softDeleteById('gone');

    final rows = await db.chartDao.getByIdsIncludingDeleted([
      'g1',
      'gone',
      'missing',
    ]);

    expect([for (final r in rows) r.id]..sort(), ['g1', 'gone']);
    expect(await db.chartDao.getByIdsIncludingDeleted(const []), isEmpty);
  });

  test('importAll keeps the archive\'s ids, audit fields and order and '
      'stamps identity fresh; deleteAll wipes tombstones too', () async {
    await db.chartDao.upsertChart(chart('old'));
    await db.chartDao.softDeleteById('old');
    await db.chartDao.deleteAll();
    expect(await allRows(), isEmpty);

    final created = DateTime(2025, 3, 4, 5, 6, 7);
    final updated = DateTime(2025, 3, 5, 6, 7, 8);
    await db.chartDao.importAll([
      chart('i1', sortOrder: 3).copyWith(
        createdAt: Value(created),
        updatedAt: Value(updated),
        ownerId: const Value('owner'),
      ),
      chart(
        'i2',
        sortOrder: 1,
      ).copyWith(createdAt: Value(created), updatedAt: Value(updated)),
    ]);

    final imported = await row('i1');
    expect(imported.createdAt, created);
    expect(imported.updatedAt, updated);
    expect(imported.sortOrder, 3);
    expect(imported.ownerId, 'owner');
    expect(imported.version, 1);
    expect(imported.isDeleted, isFalse);
    expect(imported.hlcTimestamp, isNotEmpty);
    expect(imported.deviceId, db.deviceId);
    expect(
      [for (final r in await db.chartDao.getAll()) r.id],
      ['i2', 'i1'],
      reason: 'the archive\'s order is the stored one',
    );
  });

  test('importAll of nothing writes nothing', () async {
    await db.chartDao.importAll(const []);

    expect(await allRows(), isEmpty);
    expect(await queued('charts'), 0);
  });

  /// The `charts` entry under [id]: its stamp and op, or null.
  Future<(String, String)?> entry(String id) async {
    final row = await db
        .customSelect(
          'SELECT hlc, op FROM sync_outbox '
          "WHERE table_name = 'charts' AND row_key = ?",
          variables: [Variable<String>(id)],
        )
        .getSingleOrNull();
    return row == null
        ? null
        : (row.read<String>('hlc'), row.read<String>('op'));
  }

  group('each write queues its row at the stamp it stored', () {
    test('an insert and an edit queue an upsert', () async {
      await db.chartDao.upsertChart(chart('g1'));
      expect(await entry('g1'), ((await row('g1')).hlcTimestamp, 'upsert'));

      await db.chartDao.upsertChart(chart('g1', name: 'Edited'));
      expect(await entry('g1'), ((await row('g1')).hlcTimestamp, 'upsert'));
      expect(await queued('charts'), 1, reason: 'one entry per row');
    });

    test('a rewriteLive edit queues an upsert', () async {
      await db.chartDao.upsertChart(chart('g1'));

      await rewriteName('g1', 'Renamed');

      expect(await entry('g1'), ((await row('g1')).hlcTimestamp, 'upsert'));
    });

    test('a delete queues a tombstone, and a resurrection an upsert', () async {
      await db.chartDao.upsertChart(chart('g1'));

      await db.chartDao.softDeleteById('g1');
      expect(await entry('g1'), ((await row('g1')).hlcTimestamp, 'tombstone'));

      await db.chartDao.upsertChart(chart('g1'));
      expect(await entry('g1'), ((await row('g1')).hlcTimestamp, 'upsert'));
    });

    test('an import queues every row it stored', () async {
      await db.chartDao.importAll([
        for (final id in ['i1', 'i2'])
          chart(id).copyWith(
            createdAt: Value(DateTime(2026)),
            updatedAt: Value(DateTime(2026)),
          ),
      ]);

      expect(await entry('i1'), ((await row('i1')).hlcTimestamp, 'upsert'));
      expect(await entry('i2'), ((await row('i2')).hlcTimestamp, 'upsert'));
    });
  });

  test('a refused or unchanged write queues nothing, nor does a restore\'s '
      'wipe', () async {
    final dao = db.chartDao;
    await dao.upsertChart(chart('g1'));
    await dao.upsertChart(chart('gone'));
    await dao.softDeleteById('gone');
    await db.customStatement('DELETE FROM sync_outbox');

    await dao.upsertChart(chart('g1'));
    await rewriteName('g1', 'Weight');
    await rewriteName('missing', 'Nothing');
    await rewriteName('gone', 'Back');
    await dao.softDeleteById('missing');
    await dao.softDeleteById('gone');
    // The restore that calls it clears the outbox and writes the floor
    // itself; the wipe is the checks' twin and queues no tombstone.
    await dao.deleteAll();

    expect(await allRows(), isEmpty);
    expect(await queued('charts'), 0);
  });
}
