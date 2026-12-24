import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/constants/json_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/services/backup_service.dart';
import 'package:anta/services/chart_service.dart';
import 'package:anta/services/counter_service.dart';

import 'support/backup_archive.dart';

/// `BackupService.importFromJson` reads `charts` with the counters' rule
/// (`docs/note-charts-roadmap.md` §4.2): present, it replaces the charts and
/// rewrites each payload's note ids through the map the restore built;
/// absent, it leaves them alone. Driven through the restore onboarding
/// takes, over the real database.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late BackupService backup;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_backup_charts');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    // The one service `BackupService` still resolves from GetIt.
    GetIt.I.registerSingleton<CounterService>(
      await CounterService.getInstance(),
    );
    backup = await BackupService.getInstance();
  });

  tearDownAll(() async {
    await GetIt.I.reset();
    await (await AppDatabase.getInstance()).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    await (await AppDatabase.getInstance()).chartDao.deleteAll();
    DatabaseLifecycle.notifyDatabaseSwitching();
  });

  Future<List<SavedChart>> restoredCharts() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    return (await ChartService.getInstance()).charts;
  }

  /// The live note the restore created under [title], whose id is not the
  /// archive's.
  Future<Note> restoredNote(String title) async {
    final db = await AppDatabase.getInstance();
    return (db.select(db.notes)
          ..where((t) => t.title.equals(title))
          ..where((t) => t.isDeleted.equals(false)))
        .getSingle();
  }

  Map<String, dynamic> archive([Map<String, dynamic> extra = const {}]) => {
    'version': 8,
    'folders': const <Object>[],
    'notes': const <Object>[],
    ...extra,
  };

  /// An archive carrying one folder and a note per [titles], each under the
  /// archived id that is its title's key.
  Map<String, dynamic> withNotes(
    Map<String, String> titles, [
    Map<String, dynamic> extra = const {},
  ]) => archive({
    'folders': [
      {JsonKeys.id: 'f-archived', JsonKeys.name: 'Training'},
    ],
    'notes': [
      for (final MapEntry(key: id, value: title) in titles.entries)
        {
          JsonKeys.id: id,
          JsonKeys.folderId: 'f-archived',
          JsonKeys.title: title,
          JsonKeys.content: 'weight 80',
        },
    ],
    ...extra,
  });

  Map<String, dynamic> chartRow(String payload, {String id = 'restored'}) => {
    'id': id,
    'name': 'Weight',
    'payload': payload,
    'sortOrder': 2,
    'createdAtMs': DateTime(2025, 6, 1).millisecondsSinceEpoch,
  };

  String payloadOf(List<String> noteIds) => SavedChart(
    id: 'x',
    source: NotesChartSource(noteIds: noteIds),
    series: const [ChartSeries(key: 'weight')],
    createdAt: DateTime(2026),
  ).encodePayload();

  Future<void> restore(Map<String, dynamic> data) async {
    final result = await backup.importFromJson(jsonEncode(data));
    expect(result.success, isTrue, reason: 'error: ${result.error}');
  }

  test(
    'the note map rewrites the source ids, in the archive\'s order',
    () async {
      await restore(
        withNotes(
          {'n-1': 'Weigh-ins', 'n-2': 'Morning log'},
          {
            'charts': [
              chartRow(payloadOf(['n-2', 'n-1'])),
            ],
          },
        ),
      );

      final chart = (await restoredCharts()).single;
      expect(chart.id, 'restored');
      expect(chart.name, 'Weight');
      expect(chart.sortOrder, 2);
      expect(chart.createdAt, DateTime(2025, 6, 1));
      expect(chart.isReadable, isTrue);
      expect((chart.source as NotesChartSource).noteIds, [
        (await restoredNote('Morning log')).id,
        (await restoredNote('Weigh-ins')).id,
      ]);
    },
  );

  test('an id the map does not hold is dropped', () async {
    await restore(
      withNotes(
        {'n-3': 'Kept note'},
        {
          'charts': [
            chartRow(payloadOf(['n-3', 'n-never-archived'])),
          ],
        },
      ),
    );

    final chart = (await restoredCharts()).single;
    expect((chart.source as NotesChartSource).noteIds, [
      (await restoredNote('Kept note')).id,
    ]);
  });

  test('an archive without notes leaves a chart reading nothing', () async {
    await restore(
      archive({
        'charts': [
          chartRow(payloadOf(['n-gone'])),
        ],
      }),
    );

    final chart = (await restoredCharts()).single;
    expect((chart.source as NotesChartSource).noteIds, isEmpty);
    expect(chart.series, hasLength(1), reason: 'the rest of it is restored');
  });

  test('what this build does not read survives a restore whose note ids are '
      'mapped (§16 DN)', () async {
    const archived =
        '{"v":1,"kind":"line","source":{"type":"notes","ids":["n-5"],'
        '"tag":"x"},"range":"rolling7","average":true,"later":"faded",'
        '"series":[{"name":"","mode":"label","key":"weight","fold":"last",'
        '"colour":0,"unit":"kg"}],"stack":true}';

    await restore(
      withNotes(
        {'n-5': 'Newer views'},
        {
          'charts': [chartRow(archived)],
        },
      ),
    );

    final chart = (await restoredCharts()).single;
    final noteId = (await restoredNote('Newer views')).id;
    final source = chart.source as NotesChartSource;
    expect(source.noteIds, [noteId]);
    expect(source.unread, {'tag': 'x'});
    expect(chart.unread, {
      'range': 'rolling7',
      'later': 'faded',
      'stack': true,
    });
    expect(chart.series.single.unread, {'unit': 'kg'});
    final db = await AppDatabase.getInstance();
    final stored = await (db.select(
      db.charts,
    )..where((t) => t.id.equals('restored'))).getSingle();
    expect(
      stored.payload,
      '{"v":1,"kind":"line","source":{"type":"notes","ids":["$noteId"],'
      '"tag":"x"},"range":"rolling7","average":true,"series":[{"name":"",'
      '"mode":"label","key":"weight","fold":"last","colour":0,"unit":"kg"}],'
      '"later":"faded","stack":true}',
    );
  });

  test('reference lines and the entries this build does not read survive a '
      'restore whose note ids are mapped (§17 EE)', () async {
    const head = '{"v":1,"kind":"line","source":{"type":"notes","ids":["';
    const tail =
        '"]},"range":"m3","average":true,"series":[{"name":"","mode":"label",'
        '"key":"weight","fold":"last","colour":0}],"lines":[{"name":"Start",'
        '"at":95,"c":1},{"at":-2.5},{"type":"band","from":60,"to":70}]}';

    await restore(
      withNotes(
        {'n-7': 'Lined'},
        {
          'charts': [chartRow('${head}n-7$tail')],
        },
      ),
    );

    final chart = (await restoredCharts()).single;
    expect(chart.lines, const [
      ChartReferenceLine(name: 'Start', at: 95, unread: {'c': 1}),
      ChartReferenceLine(at: -2.5),
    ]);
    final db = await AppDatabase.getInstance();
    final stored = await (db.select(
      db.charts,
    )..where((t) => t.id.equals('restored'))).getSingle();
    final noteId = (await restoredNote('Lined')).id;
    expect(stored.payload, '$head$noteId$tail');
  });

  test('the trend\'s days, the flat lines and what of them this build does '
      'not read survive a restore whose note ids are mapped '
      '(§18 FA)', () async {
    const head = '{"v":1,"kind":"line","source":{"type":"notes","ids":["';
    const series =
        '"series":[{"name":"","mode":"label","key":"weight","fold":"last",'
        '"colour":0}]';
    const tails = {
      'trend-read':
          '"]},"range":"m3","average":true,"averageDays":14,'
          '"stats":["mean","extremes","p90"],$series}',
      'trend-kept':
          '"]},"range":"m3","average":true,"stats":["p90"],$series,'
          '"averageDays":400}',
    };

    await restore(
      withNotes(
        {'n-8': 'Trending'},
        {
          'charts': [
            for (final MapEntry(key: id, value: tail) in tails.entries)
              chartRow('${head}n-8$tail', id: id),
          ],
        },
      ),
    );

    final charts = {for (final one in await restoredCharts()) one.id: one};
    expect(charts['trend-read']!.averageDays, 14);
    expect(charts['trend-read']!.stats, {ChartStat.mean, ChartStat.extremes});
    expect(charts['trend-kept']!.averageDays, 7);
    expect(charts['trend-kept']!.stats, isEmpty);
    final db = await AppDatabase.getInstance();
    final noteId = (await restoredNote('Trending')).id;
    for (final MapEntry(key: id, value: tail) in tails.entries) {
      final stored = await (db.select(
        db.charts,
      )..where((t) => t.id.equals(id))).getSingle();
      expect(stored.payload, '$head$noteId$tail', reason: id);
    }
  });

  test('a payload this build cannot read is imported as it is', () async {
    const future = '{"v":2,"series":[],"ids":["n-4"]}';

    await restore(
      withNotes(
        {'n-4': 'Newer build'},
        {
          'charts': [chartRow(future)],
        },
      ),
    );

    final chart = (await restoredCharts()).single;
    expect(chart.isReadable, isFalse);
    expect(chart.name, 'Weight');
    final db = await AppDatabase.getInstance();
    final stored = await (db.select(
      db.charts,
    )..where((t) => t.id.equals('restored'))).getSingle();
    expect(stored.payload, future);
    expect(stored.version, 1, reason: 'stamped fresh, written once');
  });

  test('an archive the app wrote restores its charts as they were', () async {
    final service = await ChartService.getInstance();
    final made = await service.create(
      SavedChart(
        id: 'draft',
        name: 'Body weight',
        series: const [ChartSeries(key: 'weight')],
        createdAt: DateTime(2026),
      ),
    );
    final before = service.charts;
    expect(before, hasLength(1));
    final exported = await exportBackupArchive();
    await (await AppDatabase.getInstance()).chartDao.deleteAll();

    await restore(exported);

    expect(await restoredCharts(), before);
    expect((await restoredCharts()).single.id, made!.id);
  });

  test('a bar chart grouped by week, on a window, with later values hidden '
      'restores every field, and saved again is unchanged', () async {
    final service = await ChartService.getInstance();
    await service.create(
      SavedChart(
        id: 'draft',
        name: 'Distance',
        kind: ChartKind.bar,
        range: ChartRange.custom,
        span: const ChartSpan(firstDay: 20000, lastDay: 20090),
        bucket: ChartBucket.week,
        later: ChartLater.hidden,
        series: const [ChartSeries(key: 'km', fold: ChartFold.total)],
        createdAt: DateTime(2026),
      ),
    );
    final before = service.charts;
    final exported = await exportBackupArchive();
    await (await AppDatabase.getInstance()).chartDao.deleteAll();

    await restore(exported);

    final chart = (await restoredCharts()).single;
    expect(chart, before.single);
    expect(chart.kind, ChartKind.bar);
    expect(chart.range, ChartRange.custom);
    expect(chart.span, const ChartSpan(firstDay: 20000, lastDay: 20090));
    expect(chart.bucket, ChartBucket.week);
    expect(chart.later, ChartLater.hidden);
    expect(chart.series.single.fold, ChartFold.total);
    expect(
      await (await ChartService.getInstance()).save(chart),
      ChartWriteOutcome.unchanged,
    );
  });

  test('an absent key leaves the charts alone', () async {
    final service = await ChartService.getInstance();
    await service.create(
      SavedChart(
        id: 'draft',
        name: 'Kept',
        series: const [ChartSeries(key: 'weight')],
        createdAt: DateTime(2026),
      ),
    );

    await restore(archive());

    expect([for (final chart in await restoredCharts()) chart.name], ['Kept']);
  });

  test('a chart row that is not an object or has no id is counted and '
      'skipped', () async {
    final result = await backup.importFromJson(
      jsonEncode(
        archive({
          'charts': [
            'not a map',
            <String, dynamic>{'name': 'No id'},
            chartRow(payloadOf(const [])),
          ],
        }),
      ),
    );

    expect(result.success, isTrue, reason: 'error: ${result.error}');
    expect(result.skipped, 2, reason: 'the string and the row without an id');
    expect(await restoredCharts(), hasLength(1));
  });

  test('an imported chart is the importer\'s own, stamped fresh', () async {
    await restore(
      archive({
        'charts': [
          {...chartRow(payloadOf(const [])), 'ownerId': 'them'},
        ],
      }),
    );

    final db = await AppDatabase.getInstance();
    final stored = await (db.select(
      db.charts,
    )..where((t) => t.id.equals('restored'))).getSingle();
    // `JsonKeys.ownerIdOf`: the archived uid is dropped, so the next bind
    // gives the row the account that binds.
    expect(stored.ownerId, isNull);
    // Identity is stamped fresh — a backup is not a sync channel.
    expect(stored.version, 1);
    expect(stored.hlcTimestamp, isNotEmpty);
    expect(stored.deviceId, isNotEmpty);
  });
}
