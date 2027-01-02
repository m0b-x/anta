import 'package:drift/drift.dart' show Value, Variable;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/chart_limits.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/services/chart_service.dart';
import 'package:anta/services/chart_view_memory.dart';

import '../database/support/db_test_support.dart';

/// Runs the real DAO and codec against `NativeDatabase.memory()` — the
/// checks' service suite cloned, less what a chart has no column for: the
/// cap, the list, the lifecycle reset, the backup round trip, and a row this
/// build cannot read written back by nothing but a delete (Z).
void main() {
  late AppDatabase db;
  late ChartService service;

  final weight = SavedChart(
    id: 'draft',
    name: '  Weight ',
    source: const NotesChartSource(noteIds: ['n1']),
    average: true,
    series: const [ChartSeries(key: 'weight')],
    sortOrder: 9,
    createdAt: DateTime(2000),
  );

  Future<String> save([SavedChart? draft]) async {
    final chart = await service.create(draft ?? weight);
    return chart!.id;
  }

  Future<ChartRow> row(String id) =>
      (db.select(db.charts)..where((t) => t.id.equals(id))).getSingle();

  SavedChart listed(String id) =>
      service.charts.firstWhere((chart) => chart.id == id);

  /// The op the outbox holds for [id], or null when nothing is queued.
  Future<String?> queuedOp(String id) async {
    final queued = await db
        .customSelect(
          "SELECT op FROM sync_outbox WHERE table_name = 'charts' "
          'AND row_key = ?',
          variables: [Variable<String>(id)],
        )
        .getSingleOrNull();
    return queued?.read<String>('op');
  }

  /// A row a newer build wrote, put in place the way a pull or a restore
  /// would, then read by this build.
  Future<void> storeUnreadable(String id) async {
    await db.chartDao.upsertChart(
      ChartsCompanion.insert(
        id: id,
        name: const Value('From the future'),
        payload: '{"v":2,"series":[]}',
        createdAt: DateTime(2026),
        updatedAt: DateTime(2026),
        hlcTimestamp: 'h',
        deviceId: 'd',
      ),
    );
    await service.reload();
  }

  setUp(() async {
    ChartService.reset();
    db = await openTestDatabase();
    service = await ChartService.forTesting(db);
  });

  tearDown(() async {
    ChartService.reset();
    await db.close();
  });

  test('a fresh database has no charts', () {
    expect(service.charts, isEmpty);
    expect(service.isFull, isFalse);
  });

  test(
    'create assigns an id, trims the name, appends and stamps now',
    () async {
      final started = DateTime.now().subtract(const Duration(seconds: 1));

      final first = await save();
      final second = await save(weight.copyWith(name: 'Second'));

      expect(first, isNot('draft'));
      expect(first, isNot(second));
      expect(listed(first).name, 'Weight');
      expect(listed(first).sortOrder, 0);
      expect(listed(second).sortOrder, 1);
      expect(listed(first).createdAt.isAfter(started), isTrue);
      expect(listed(first).average, isTrue);
      expect((listed(first).source as NotesChartSource).noteIds, [
        'n1',
      ], reason: 'the source is stored as the draft named it');
      expect([for (final c in service.charts) c.id], [first, second]);
    },
  );

  test('create refuses a chart this build could not read back', () async {
    expect(await service.create(weight.copyWith(series: const [])), isNull);
    expect(service.charts, isEmpty);
  });

  test('create refuses at the cap', () async {
    for (var i = 0; i < ChartLimits.maxCharts; i++) {
      await save(weight.copyWith(name: 'Chart $i'));
    }

    expect(ChartLimits.maxCharts, 50);
    expect(service.isFull, isTrue);
    expect(await service.create(weight), isNull);
    expect(service.charts, hasLength(ChartLimits.maxCharts));
  });

  test('save writes in place, keeping the position and created_at', () async {
    final id = await save();
    final before = await row(id);

    final outcome = await service.save(
      listed(id).copyWith(
        name: '  Body weight ',
        sortOrder: 42,
        createdAt: DateTime(2031),
        series: const [ChartSeries(key: 'kg', fold: ChartFold.average)],
      ),
    );

    expect(outcome, ChartWriteOutcome.written);
    final after = await row(id);
    expect(after.name, 'Body weight');
    expect(after.sortOrder, before.sortOrder);
    expect(after.createdAt, before.createdAt);
    expect(after.version, 2);
    expect(listed(id).series.single.fold, ChartFold.average);
  });

  test('an unchanged save writes nothing', () async {
    final id = await save();
    final before = await row(id);

    expect(await service.save(listed(id)), ChartWriteOutcome.unchanged);

    final after = await row(id);
    expect(after.version, 1);
    expect(after.hlcTimestamp, before.hlcTimestamp);
    expect(after.updatedAt, before.updatedAt);
  });

  test('a save of a chart gone or deleted is refused, and brings none '
      'back', () async {
    final id = await save();
    final chart = listed(id);
    await service.delete(id);

    expect(
      await service.save(chart.copyWith(name: 'Back')),
      ChartWriteOutcome.refused,
    );
    expect((await row(id)).isDeleted, isTrue);
    expect(service.charts, isEmpty);

    expect(
      await service.save(weight.copyWith(id: 'never-stored')),
      ChartWriteOutcome.refused,
    );
  });

  test('a tombstone the list has not heard of still refuses the save: the '
      'decision is taken on the row, not on the list', () async {
    final id = await save();
    final chart = listed(id);
    // The delete a pull merged behind the service — the row is gone while
    // the list still holds it, which is the window `save` writes in.
    await db.chartDao.softDeleteById(id);
    final tombstone = await row(id);

    expect(
      await service.save(chart.copyWith(name: 'Back')),
      ChartWriteOutcome.refused,
    );

    final after = await row(id);
    expect(after.isDeleted, isTrue, reason: 'never resurrected');
    expect(after.version, tombstone.version);
    expect(after.hlcTimestamp, tombstone.hlcTimestamp);
    expect(await queuedOp(id), 'tombstone', reason: 'no upsert was queued');
    expect(service.charts, isEmpty, reason: 'the stale list is read again');
  });

  test('the position written is the row\'s, not the caller\'s', () async {
    final first = await save();
    final second = await save(weight.copyWith(name: 'Second'));
    final stale = listed(second);
    // A reorder landed behind the list: the save must leave it alone.
    await db.chartDao.rewriteLive(
      second,
      (_) => (write: const ChartsCompanion(sortOrder: Value(7)), answer: null),
    );

    expect(
      await service.save(stale.copyWith(name: 'Renamed')),
      ChartWriteOutcome.written,
    );

    expect((await row(second)).sortOrder, 7);
    expect((await row(first)).sortOrder, 0);
    expect(listed(second).name, 'Renamed');
  });

  test(
    'a bar chart grouped by week, on a window, with later values hidden '
    'reads back whole from the table, and saved again is unchanged',
    () async {
      final id = await save();
      final edited = listed(id).copyWith(
        kind: ChartKind.bar,
        range: ChartRange.custom,
        span: const ChartSpan(firstDay: 20000, lastDay: 20090),
        bucket: ChartBucket.week,
        later: ChartLater.hidden,
        series: const [ChartSeries(key: 'km', fold: ChartFold.total)],
      );

      expect(await service.save(edited), ChartWriteOutcome.written);
      ChartService.reset();
      service = await ChartService.forTesting(db);

      final read = listed(id);
      expect(read.isReadable, isTrue);
      expect(read.kind, ChartKind.bar);
      expect(read.range, ChartRange.custom);
      expect(read.span, const ChartSpan(firstDay: 20000, lastDay: 20090));
      expect(read.bucket, ChartBucket.week);
      expect(read.later, ChartLater.hidden);
      expect(read.series.single.fold, ChartFold.total);
      expect(read, edited);
      final before = await row(id);
      expect(await service.save(read), ChartWriteOutcome.unchanged);
      expect((await row(id)).version, before.version);
    },
  );

  group('rename', () {
    test('writes the name over the row as stored: an edit pulled behind the '
        'list is kept', () async {
      final id = await save();
      // The other phone's edit, merged behind the service's list as a pull
      // writes it: two other series, the list still on the one it made.
      final pulled = listed(id).copyWith(
        series: const [
          ChartSeries(key: 'kg'),
          ChartSeries(key: 'fat', fold: ChartFold.average),
        ],
      );
      await db.chartDao.rewriteLive(
        id,
        (_) => (
          write: ChartsCompanion(payload: Value(pulled.encodePayload())),
          answer: null,
        ),
      );
      expect(listed(id).series.single.key, 'weight');

      expect(await service.rename(id, '  Body '), ChartWriteOutcome.written);

      final after = SavedChart.fromRow(
        id: id,
        name: (await row(id)).name,
        payload: (await row(id)).payload,
        createdAt: DateTime(2000),
      );
      expect(after.name, 'Body');
      expect([for (final s in after.series) s.key], ['kg', 'fat']);
      expect(listed(id).series, hasLength(2));
    });

    test('an unchanged name writes nothing and answers unchanged', () async {
      final id = await save();
      final before = await row(id);

      expect(await service.rename(id, ' Weight '), ChartWriteOutcome.unchanged);
      expect((await row(id)).version, before.version);
    });

    test('a chart gone, deleted or unreadable is refused', () async {
      final id = await save();
      await service.delete(id);
      await storeUnreadable('future');
      final future = await row('future');

      expect(await service.rename(id, 'Back'), ChartWriteOutcome.refused);
      expect(await service.rename('never', 'New'), ChartWriteOutcome.refused);
      expect(await service.rename('future', 'Mine'), ChartWriteOutcome.refused);
      expect((await row(id)).isDeleted, isTrue);
      expect((await row('future')).payload, future.payload);
      expect((await row('future')).version, future.version);
    });
  });

  group('a save with the chart the sheet opened on (§16 DM)', () {
    /// The other phone's edit, merged behind the list as a pull writes it.
    Future<void> pull(String id, {String? name, SavedChart? chart}) async {
      await db.chartDao.rewriteLive(
        id,
        (_) => (
          write: ChartsCompanion(
            name: name == null ? const Value.absent() : Value(name),
            payload: chart == null
                ? const Value.absent()
                : Value(chart.encodePayload()),
          ),
          answer: null,
        ),
      );
    }

    test('lands on the row as stored: a pulled rename is kept while the '
        'goal set here is written', () async {
      final id = await save();
      final opened = listed(id);
      await pull(id, name: 'Pulled');
      final draft = opened.copyWith(
        series: [opened.series.single.copyWith(goal: 80)],
      );

      expect(
        await service.save(draft, base: opened),
        ChartWriteOutcome.written,
      );

      expect((await row(id)).name, 'Pulled');
      expect(listed(id).name, 'Pulled');
      expect(listed(id).series.single.goal, 80);
    });

    test('a landing equal to the row writes nothing and bumps no '
        'version', () async {
      final id = await save();
      final opened = listed(id);
      final goal = opened.copyWith(
        series: [opened.series.single.copyWith(goal: 80)],
      );
      await pull(id, name: 'Pulled', chart: goal);
      final before = await row(id);

      expect(
        await service.save(goal, base: opened),
        ChartWriteOutcome.unchanged,
      );
      expect(
        await service.save(opened, base: opened),
        ChartWriteOutcome.unchanged,
      );

      final after = await row(id);
      expect(after.version, before.version);
      expect(after.hlcTimestamp, before.hlcTimestamp);
      expect(after.name, 'Pulled');
    });

    test('a save that changes only the reference lines writes, and the same '
        'lines again do not (§17 EF)', () async {
      final id = await save();
      final opened = listed(id);
      final draft = opened.copyWith(
        lines: const [ChartReferenceLine(name: 'Start', at: 95)],
      );

      expect(
        await service.save(draft, base: opened),
        ChartWriteOutcome.written,
      );
      expect(listed(id).lines, draft.lines);
      expect(
        (await row(id)).payload,
        endsWith(',"lines":[{"name":"Start","at":95}]}'),
      );

      final before = await row(id);
      expect(
        await service.save(listed(id), base: listed(id)),
        ChartWriteOutcome.unchanged,
      );
      expect(
        await service.save(
          listed(id).copyWith(
            lines: [const ChartReferenceLine(name: 'Start', at: 95.0)],
          ),
          base: listed(id),
        ),
        ChartWriteOutcome.unchanged,
      );
      expect((await row(id)).version, before.version);
    });

    test('a save that changes only the trend\'s days or only the flat lines '
        'writes, and the same again does not (§18 FA)', () async {
      final id = await save();

      for (final change in <SavedChart Function(SavedChart)>[
        (chart) => chart.copyWith(averageDays: 14),
        (chart) =>
            chart.copyWith(stats: const {ChartStat.extremes, ChartStat.mean}),
      ]) {
        final opened = listed(id);
        final draft = change(opened);
        expect(
          await service.save(draft, base: opened),
          ChartWriteOutcome.written,
        );
        expect(listed(id).averageDays, draft.averageDays);
        expect(listed(id).stats, draft.stats);
        final version = (await row(id)).version;
        expect(
          await service.save(change(listed(id)), base: listed(id)),
          ChartWriteOutcome.unchanged,
        );
        expect((await row(id)).version, version);
      }

      expect(
        (await row(id)).payload,
        contains('"averageDays":14,"stats":["mean","extremes"],"series"'),
      );
      expect(
        await service.save(
          listed(id).copyWith(stats: {ChartStat.mean, ChartStat.extremes}),
          base: listed(id),
        ),
        ChartWriteOutcome.unchanged,
        reason: 'a set, whatever order it was switched on in',
      );
    });

    test('a pulled edit of the lines is kept while a name edited here is '
        'written', () async {
      final id = await save();
      final opened = listed(id);
      await pull(
        id,
        chart: opened.copyWith(lines: const [ChartReferenceLine(at: -2.5)]),
      );

      expect(
        await service.save(opened.copyWith(name: 'Body'), base: opened),
        ChartWriteOutcome.written,
      );

      expect(listed(id).name, 'Body');
      expect(listed(id).lines, const [ChartReferenceLine(at: -2.5)]);
    });

    test('without a base the draft is written whole', () async {
      final id = await save();
      final opened = listed(id);
      await pull(id, name: 'Pulled');

      expect(
        await service.save(opened.copyWith(average: false)),
        ChartWriteOutcome.written,
      );
      expect((await row(id)).name, 'Weight');
    });
  });

  group('what a newer build put in the payload (§16 DN)', () {
    /// [id]'s payload as a newer build's pull writes it, then read here.
    Future<void> store(String id, String payload) async {
      await db.chartDao.rewriteLive(
        id,
        (_) => (write: ChartsCompanion(payload: Value(payload)), answer: null),
      );
      await service.reload();
    }

    const newer =
        '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"],'
        '"tag":"x"},"range":"m3","average":true,"series":[{"name":"",'
        '"mode":"label","key":"weight","fold":"last","colour":0,'
        '"unit":{"a":[1]}}],"stack":true}';

    test('saved untouched is unchanged and bumps no version', () async {
      final id = await save();
      await store(id, newer);
      final before = await row(id);
      expect(listed(id).unread, {'stack': true});

      expect(await service.save(listed(id)), ChartWriteOutcome.unchanged);
      expect(
        await service.save(listed(id), base: listed(id)),
        ChartWriteOutcome.unchanged,
      );

      final after = await row(id);
      expect(after.version, before.version);
      expect(after.payload, newer);
    });

    test('a rename keeps it in the row', () async {
      final id = await save();
      await store(id, newer);

      expect(await service.rename(id, 'Body'), ChartWriteOutcome.written);

      expect((await row(id)).name, 'Body');
      expect((await row(id)).payload, newer);
    });

    test('reference lines and the entries this build does not read stay '
        'through a save, a rename and a reorder (§17 EE)', () async {
      const lines =
          '"lines":[{"name":"Start","at":95,"c":1},{"at":2},{"at":3},'
          '{"at":4},{"at":5},{"at":6},{"at":7},{"type":"band","to":70}]';
      final payload = newer.replaceFirst('"stack"', '$lines,"stack"');
      final id = await save();
      await store(id, payload);
      final version = (await row(id)).version;

      expect(
        await service.save(listed(id), base: listed(id)),
        ChartWriteOutcome.unchanged,
      );
      expect((await row(id)).version, version);

      expect(await service.rename(id, 'Body'), ChartWriteOutcome.written);
      expect((await row(id)).payload, payload);

      await service.reorder([await save(), id], moved: id);
      expect((await row(id)).payload, payload);

      expect(
        await service.save(
          listed(id).copyWith(average: false),
          base: listed(id),
        ),
        ChartWriteOutcome.written,
      );
      expect((await row(id)).payload, contains(lines));
    });

    test('the trend\'s days, the flat lines and what of them this build does '
        'not read stay through a save, a rename and a reorder '
        '(§18 FA)', () async {
      for (final (own, kept) in [
        ('"averageDays":14,"stats":["median","p90"],', ''),
        ('"stats":["mean","p90","p10"],', '"averageDays":400,'),
      ]) {
        final payload = newer
            .replaceFirst('"series"', '$own"series"')
            .replaceFirst('"stack"', '$kept"stack"');
        final id = await save();
        await store(id, payload);
        final version = (await row(id)).version;

        expect(
          await service.save(listed(id), base: listed(id)),
          ChartWriteOutcome.unchanged,
        );
        expect((await row(id)).version, version);

        expect(await service.rename(id, 'Body'), ChartWriteOutcome.written);
        expect((await row(id)).payload, payload);

        await service.reorder([await save(), id], moved: id);
        expect((await row(id)).payload, payload);

        expect(
          await service.save(
            listed(id).copyWith(average: false),
            base: listed(id),
          ),
          ChartWriteOutcome.written,
        );
        expect(
          (await row(id)).payload,
          payload.replaceFirst('"average":true', '"average":false'),
        );
      }
    });

    test('a number too large to write back costs only itself: the chart '
        'still saves and renames', () async {
      final id = await save();
      await store(
        id,
        '{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"],'
        '"y":1e400,"tag":"x"},"range":"m3","average":true,"series":[{'
        '"name":"","mode":"label","key":"weight","fold":"last","colour":0,'
        '"z":{"w":[-1e400]},"unit":"kg"}],"x":1e400,"stack":true}',
      );
      final chart = listed(id);
      expect(chart.isReadable, isTrue);

      expect(
        await service.save(
          chart.copyWith(series: [chart.series.single.copyWith(goal: 80)]),
          base: chart,
        ),
        ChartWriteOutcome.written,
      );
      expect(await service.rename(id, 'Body'), ChartWriteOutcome.written);

      final written = (await row(id)).payload;
      expect(written, contains('"tag":"x"'));
      expect(written, contains('"unit":"kg"'));
      expect(written, contains('"stack":true'));
      expect(written, isNot(contains('"x":')));
      expect(written, isNot(contains('"y":')));
      expect(written, isNot(contains('"z":')));
      expect(listed(id).name, 'Body');
      expect(listed(id).series.single.goal, 80);
    });
  });

  group('the views kept for charts gone are swept (§16 DV)', () {
    String keyOf(String id) => '${SettingsKeys.chartViewPrefix}$id';

    Future<String?> view(String id) => db.userSettingsDao.getValue(keyOf(id));

    test('on the first list an instance publishes', () async {
      final id = await save();
      await db.userSettingsDao.setValues({
        keyOf(id): 'live',
        keyOf('gone'): 'stale',
      });
      await storeUnreadable('future');
      await db.userSettingsDao.setValue(keyOf('future'), 'unreadable');

      ChartService.reset();
      await ChartService.forTesting(db);

      expect(await view(id), 'live');
      expect(await view('future'), 'unreadable', reason: 'it is listed');
      expect(await view('gone'), isNull);
    });

    test('when a chart the last list held is gone from the new one', () async {
      final id = await save();
      final other = await save(weight.copyWith(name: 'Other'));
      await db.userSettingsDao.setValues({
        keyOf(id): 'deleted elsewhere',
        keyOf(other): 'live',
      });
      // The other phone's delete, merged by a pull; its apply hook reloads.
      await db.chartDao.softDeleteById(id);

      await service.reload();

      expect(await view(id), isNull);
      expect(await view(other), 'live');
    });

    test('and not on a load that lost nothing', () async {
      await save();
      await db.userSettingsDao.setValue(keyOf('ghost'), 'stale');

      await service.reload();
      await save(weight.copyWith(name: 'Other'));

      expect(await view('ghost'), 'stale');
    });

    test('a sweep that fails leaves the load whole', () async {
      final id = await save();
      final other = await save(weight.copyWith(name: 'Other'));
      await db.customStatement('DROP TABLE user_settings');
      var published = 0;
      final subscription = service.changes.listen((_) => published++);
      addTearDown(subscription.cancel);
      await db.chartDao.softDeleteById(id);

      await service.reload();
      await pumpEventQueue();

      expect([for (final chart in service.charts) chart.id], [other]);
      expect(published, 1);
    });
  });

  test('a save that could not be read back is refused', () async {
    final id = await save();

    expect(
      await service.save(listed(id).copyWith(series: const [])),
      ChartWriteOutcome.refused,
    );
    expect((await row(id)).version, 1);
  });

  group('a row this build cannot read', () {
    test('is listed, keeps its name and order, and is never written '
        'back', () async {
      await storeUnreadable('future');
      final stored = await row('future');

      final chart = listed('future');
      expect(chart.isReadable, isFalse);
      expect(chart.name, 'From the future');
      expect(chart.series, isEmpty);
      expect(() => chart.encodePayload(), throwsStateError);

      expect(
        await service.save(chart.copyWith(name: 'Mine now')),
        ChartWriteOutcome.refused,
      );
      final after = await row('future');
      expect(after.payload, stored.payload);
      expect(after.version, stored.version);
      expect(after.hlcTimestamp, stored.hlcTimestamp);
    });

    test('can still be deleted', () async {
      await storeUnreadable('future');

      await service.delete('future');

      expect(service.charts, isEmpty);
      expect((await row('future')).isDeleted, isTrue);
    });
  });

  test('delete tombstones and drops the chart from the list', () async {
    final id = await save();

    await service.delete(id);

    expect(service.charts, isEmpty);
    final stored = await row(id);
    expect(stored.isDeleted, isTrue);
    expect(stored.version, 2);
  });

  test('delete drops the view this phone kept for the chart, and no '
      'other\'s', () async {
    final id = await save();
    final other = await save(weight.copyWith(name: 'Other'));
    final views = ChartViewMemory.over(db);
    await views.remember(listed(id), ChartRange.m1, null);
    await views.remember(listed(other), ChartRange.m1, null);

    await service.delete(id);

    expect(await views.recall(listed(other)), isNotNull);
    expect(
      await db.userSettingsDao.getValue('${SettingsKeys.chartViewPrefix}$id'),
      isNull,
    );
  });

  group('the backup round trip', () {
    test('exports live charts without their identity and imports them '
        'back whole', () async {
      final kept = await save();
      final gone = await save(weight.copyWith(name: 'Gone'));
      await service.delete(gone);

      final exported = await service.exportData();
      expect(exported, hasLength(1));
      expect(exported.single.keys, isNot(contains('hlcTimestamp')));
      expect(exported.single['name'], 'Weight');

      await db.chartDao.deleteAll();
      await service.reload();
      expect(service.charts, isEmpty);

      expect(
        await service.importData(exported, noteIdMap: {'n1': 'restored-n1'}),
        0,
      );

      expect(service.charts, hasLength(1));
      expect(listed(kept).name, 'Weight');
      expect(listed(kept).createdAt, isNotNull);
      expect(listed(kept).average, isTrue);
      expect((listed(kept).source as NotesChartSource).noteIds, [
        'restored-n1',
      ], reason: 'the map rewrites the notes the chart reads');
      expect((await row(kept)).version, 1);
    });

    test('with no map every note id is dropped: a restore that names no '
        'note created none', () async {
      final kept = await save();
      final exported = await service.exportData();
      await db.chartDao.deleteAll();

      expect(await service.importData(exported), 0);

      expect((listed(kept).source as NotesChartSource).noteIds, isEmpty);
      expect(listed(kept).series, hasLength(1), reason: 'the rest is kept');
    });

    test('a row that is not an object or has no id is skipped', () async {
      expect(
        await service.importData([
          'not a map',
          <String, dynamic>{'name': 'No id'},
          <String, dynamic>{'id': ''},
        ]),
        2,
        reason: 'the two object rows without an id count; the string does not',
      );
      expect(service.charts, isEmpty);
    });
  });

  group('changes', () {
    late int heard;

    setUp(() async {
      heard = 0;
      final subscription = service.changes.listen((_) => heard++);
      addTearDown(subscription.cancel);
      await pumpEventQueue();
      heard = 0;
    });

    /// What [heard] counted for [step], once its events were delivered.
    Future<int> firesFor(Future<void> Function() step) async {
      heard = 0;
      await step();
      await pumpEventQueue();
      return heard;
    }

    test('each write that changed the list fires once, after it', () async {
      late String id;
      var listedWhenHeard = 0;
      final subscription = service.changes.listen(
        (_) => listedWhenHeard = service.charts.length,
      );
      addTearDown(subscription.cancel);

      expect(await firesFor(() async => id = await save()), 1);
      expect(listedWhenHeard, 1, reason: 'the list already holds it');
      expect(
        await firesFor(() async {
          expect(
            await service.save(listed(id).copyWith(name: 'Sleep')),
            ChartWriteOutcome.written,
          );
        }),
        1,
      );
      expect(await firesFor(() => service.delete(id)), 1);
      expect(listedWhenHeard, 0);
      expect(await firesFor(() => service.importData(const [])), 1);
    });

    test('reload fires, as the sync hook and the restore call it', () async {
      expect(await firesFor(service.reload), 1);
    });

    test('a refused or unchanged write fires nothing', () async {
      final id = await save();
      await pumpEventQueue();

      expect(
        await firesFor(() async {
          expect(await service.save(listed(id)), ChartWriteOutcome.unchanged);
        }),
        0,
      );
      expect(
        await firesFor(() async {
          expect(
            await service.save(listed(id).copyWith(id: 'gone')),
            ChartWriteOutcome.refused,
          );
        }),
        0,
      );
      expect(
        await firesFor(() async {
          expect(
            await service.create(weight.copyWith(series: const [])),
            isNull,
          );
        }),
        0,
      );
    });

    test('a listener from before a switch hears the new instance', () async {
      ChartService.reset();
      final again = await ChartService.forTesting(db);
      await pumpEventQueue();
      expect(identical(again, service), isFalse);

      expect(await firesFor(() => again.create(weight)), 1);
    });
  });

  test('a database switch retires the instance, and a later getInstance '
      're-reads', () async {
    final id = await save();

    DatabaseLifecycle.notifyDatabaseSwitching();

    final again = await ChartService.forTesting(db);
    expect(identical(again, service), isFalse);
    expect(again.charts.single.id, id);

    DatabaseLifecycle.notifyDatabaseSwitching();
    final other = await openTestDatabase();
    addTearDown(other.close);
    final rebound = await ChartService.forTesting(other);
    expect(rebound.charts, isEmpty);
  });

  test('racing first callers share one construction', () async {
    DatabaseLifecycle.notifyDatabaseSwitching();

    final first = ChartService.forTesting(db);
    final second = ChartService.forTesting(db);

    expect(identical(await first, await second), isTrue);
  });

  test(
    'a switch while the first construction is in flight discards it',
    () async {
      await save();
      final other = await openTestDatabase();
      addTearDown(other.close);
      DatabaseLifecycle.notifyDatabaseSwitching();

      final leaving = ChartService.forTesting(db);
      ChartService.reset();
      final arrived = await ChartService.forTesting(other);

      expect(identical(await leaving, arrived), isTrue);
      expect(arrived.charts, isEmpty);
    },
  );

  group('reorder', () {
    late List<String> ids;

    List<String> order() => [for (final chart in service.charts) chart.id];

    setUp(() async {
      ids = [
        for (final name in ['A', 'B', 'C'])
          await save(weight.copyWith(name: name)),
      ];
    });

    test('lists the new order, and a fresh instance loads it', () async {
      await service.reorder([ids[2], ids[0], ids[1]], moved: ids[2]);

      expect(order(), [ids[2], ids[0], ids[1]]);
      expect([for (final chart in service.charts) chart.sortOrder], [0, 1, 2]);

      ChartService.reset();
      final again = await ChartService.forTesting(db);
      expect(
        [for (final chart in again.charts) chart.id],
        [ids[2], ids[0], ids[1]],
      );
    });

    test('a row that keeps its place keeps its stamps', () async {
      final kept = await row(ids[0]);

      await service.reorder([ids[0], ids[2], ids[1]], moved: ids[2]);

      final after = await row(ids[0]);
      expect(after.version, kept.version);
      expect(after.hlcTimestamp, kept.hlcTimestamp);
      expect(after.updatedAt, kept.updatedAt);
      final moved = await row(ids[2]);
      expect(moved.version, 2);
      expect(moved.sortOrder, 1);
      expect(await queuedOp(ids[2]), 'upsert');
    });

    test('an unknown or deleted id changes nothing for the rest', () async {
      await service.delete(ids[2]);
      final before = {for (final id in ids) id: await row(id)};

      await service.reorder(['unknown', ids[2], ids[0], ids[1]], moved: ids[0]);

      expect(order(), [ids[0], ids[1]]);
      expect(
        (await row(ids[2])).isDeleted,
        isTrue,
        reason: 'never resurrected',
      );
      for (final id in ids) {
        final after = await row(id);
        expect(after.version, before[id]!.version, reason: id);
        expect(after.hlcTimestamp, before[id]!.hlcTimestamp, reason: id);
      }
    });

    test(
      'a chart made by a newer version moves with its payload kept (Z)',
      () async {
        await storeUnreadable('future');
        await db.customStatement(
          "UPDATE charts SET sort_order = 3 WHERE id = 'future'",
        );
        await service.reload();
        final payload = (await row('future')).payload;
        expect(order().last, 'future');

        await service.reorder(['future', ...ids], moved: 'future');

        expect(order().first, 'future');
        expect(listed('future').isReadable, isFalse);
        expect((await row('future')).payload, payload);
        expect((await row('future')).sortOrder, 0);
      },
    );

    group('made over an order its screen has not read:', () {
      late String a, b, c, d;

      setUp(() async {
        d = await save(weight.copyWith(name: 'D'));
        [a, b, c] = ids;
      });

      test('a step counts from where the chart stands then', () async {
        // C was dragged to the top, and the other screen still shows it third.
        await service.reorder([c, a, b, d], moved: c);
        await service.reorder([b, a, c, d], moved: a, by: 1);
        expect(order(), [c, b, a, d]);
      });

      test('steps asked for at once are each made', () async {
        await Future.wait([
          for (var i = 0; i < 3; i++)
            service.reorder([b, a, c, d], moved: a, by: 1),
        ]);
        expect(order(), [b, c, d, a]);
        // And one more has nowhere to go.
        await service.reorder([b, c, d, a], moved: a, by: 1);
        expect(order(), [b, c, d, a]);
      });

      test('a drop goes behind the chart it was dropped behind, and the step '
          'before it stays', () async {
        await service.reorder([b, a, c, d], moved: a, by: 1);
        await service.reorder([a, d, b, c], moved: d);
        expect(order(), [b, a, d, c]);
        await service.reorder([c, a, b, d], moved: c);
        expect(order(), [c, b, a, d]);
      });

      test('a drop behind a chart that is gone goes behind the one above '
          'it', () async {
        await service.delete(c);
        await service.reorder([b, c, a, d], moved: a);
        expect(order(), [b, a, d]);
      });

      /// Each chart's version, for what a step has stamped since.
      Future<Map<String, int>> versions() async => {
        for (final row in await db.chartDao.getAll()) row.id: row.version,
      };

      Future<Set<String>> stampedSince(Map<String, int> before) async => {
        for (final MapEntry(:key, :value) in (await versions()).entries)
          if (value != before[key]) key,
      };

      /// A chart another device made and dragged to the place [at], as a pull
      /// commits it: in the table, and not yet in the service's own list.
      Future<String> pulled(int at) async {
        final id = await save(weight.copyWith(name: 'P'));
        await db.customStatement(
          'UPDATE charts SET sort_order = sort_order + 1 '
          'WHERE sort_order >= ? AND id != ?',
          [at, id],
        );
        await db.customStatement(
          'UPDATE charts SET sort_order = ? WHERE id = ?',
          [at, id],
        );
        return id;
      }

      test('a step writes two rows, and a chart a pull put first keeps its '
          'place and its stamp', () async {
        final p = await pulled(0);
        final before = await versions();
        await service.reorder([b, a, c, d], moved: a, by: 1);
        expect(order(), [p, b, a, c, d]);
        expect(await stampedSince(before), {a, b});
      });

      test('a step among fifty charts writes two', () async {
        while (service.charts.length < ChartLimits.maxCharts - 1) {
          await save(weight.copyWith(name: 'Another'));
        }
        final shown = order();
        final p = await pulled(0);
        expect(await db.chartDao.getAll(), hasLength(ChartLimits.maxCharts));
        final before = await versions();
        final moved = shown[20];
        final after = [...shown]
          ..removeAt(20)
          ..insert(21, moved);
        await service.reorder(after, moved: moved, by: 1);
        expect(order(), [p, ...after]);
        expect(await stampedSince(before), {moved, shown[21]});
      });

      test('a drop writes the rows whose place changes, round one the screen '
          'does not show', () async {
        final p = await pulled(2);
        final before = await versions();
        await service.reorder([a, d, b, c], moved: d);
        expect(order(), [a, d, p, b, c]);
        expect(await stampedSince(before), {d, b, c});
      });

      test('a step with no room, and a drop where the chart stands, write '
          'nothing', () async {
        // Charts that tie are spread by a write that names them.
        await db.customStatement('UPDATE charts SET sort_order = 1');
        final ordered = [for (final row in await db.chartDao.getAll()) row.id];
        final before = await versions();
        await service.reorder(ordered, moved: ordered.last, by: 1);
        await service.reorder(ordered, moved: ordered[1]);
        expect(await stampedSince(before), isEmpty);
      });

      test('a chart that is gone moves nothing', () async {
        await service.delete(a);
        final before = [for (final id in ids) (await row(id)).version];
        await service.reorder([b, a, c, d], moved: a, by: 1);
        expect(order(), [b, c, d]);
        expect([for (final id in ids) (await row(id)).version], before);
      });
    });

    test('fires once, after the list holds the order', () async {
      var heard = 0;
      List<String>? listedWhenHeard;
      final subscription = service.changes.listen((_) {
        heard++;
        listedWhenHeard = order();
      });
      addTearDown(subscription.cancel);

      await service.reorder([ids[1], ids[0], ids[2]], moved: ids[1]);
      await pumpEventQueue();

      expect(heard, 1);
      expect(listedWhenHeard, [ids[1], ids[0], ids[2]]);
    });
  });
}
