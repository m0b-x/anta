import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/services/chart_view_memory.dart';
import 'package:anta/services/database_manager.dart';

import '../database/support/db_test_support.dart';

/// The view a chart was last shown on, kept on this phone (DI–DL): a row per
/// chart in `user_settings`, holding the view and the Opens on it was picked
/// over, read strictly, and dropped once the chart opens elsewhere.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  int dayOf(int year, int month, int day) =>
      chartDayOfDate(DateTime.utc(year, month, day));

  final december = ChartSpan(
    firstDay: dayOf(2026, 12, 1),
    lastDay: dayOf(2026, 12, 31),
  );

  SavedChart chartOf({ChartRange range = ChartRange.y1, ChartSpan? span}) =>
      SavedChart(
        id: 'c1',
        name: 'Weight',
        range: span == null ? range : ChartRange.custom,
        span: span,
        series: const [ChartSeries(key: 'kg')],
        createdAt: DateTime(2026),
      );

  group('over one database', () {
    late AppDatabase db;
    late ChartViewMemory memory;

    setUp(() async {
      db = await openTestDatabase();
      memory = ChartViewMemory.over(db);
    });

    tearDown(() => db.close());

    Future<String?> row([String id = 'c1']) =>
        db.userSettingsDao.getValue('${SettingsKeys.chartViewPrefix}$id');

    test('a preset is kept under chart_view_<id>, beside the Opens on it '
        'was picked over, and comes back as the preset', () async {
      final chart = chartOf();
      await memory.remember(chart, ChartRange.m1, null);

      expect(SettingsKeys.chartViewPrefix, 'chart_view_');
      expect(jsonDecode((await row())!), {
        'range': 'm1',
        'over': {'range': 'y1'},
      });
      expect(await memory.recall(chart), (range: ChartRange.m1, span: null));
    });

    test('a window is kept as its two days', () async {
      final chart = chartOf();
      await memory.remember(chart, ChartRange.custom, december);

      expect(jsonDecode((await row())!), {
        'range': 'custom',
        'from': '2026-12-01',
        'to': '2026-12-31',
        'over': {'range': 'y1'},
      });
      expect(await memory.recall(chart), (
        range: ChartRange.custom,
        span: december,
      ));
    });

    test('a preset over a chart that opens on a window', () async {
      final chart = chartOf(span: december);
      await memory.remember(chart, ChartRange.m6, null);

      expect(await memory.recall(chart), (range: ChartRange.m6, span: null));
    });

    test('the Opens on itself writes no row, and drops one kept', () async {
      final chart = chartOf();
      await memory.remember(chart, ChartRange.y1, null);
      expect(await row(), isNull);

      await memory.remember(chart, ChartRange.m1, null);
      expect(await row(), isNotNull);
      await memory.remember(chart, ChartRange.y1, null);
      expect(await row(), isNull);
      expect(await memory.recall(chart), isNull);

      final onWindow = chartOf(span: december);
      await memory.remember(onWindow, ChartRange.m1, null);
      await memory.remember(onWindow, ChartRange.custom, december);
      expect(await row(), isNull);
    });

    test('a view picked over another Opens on is dropped as it is recalled '
        '(DK)', () async {
      await memory.remember(chartOf(), ChartRange.m1, null);

      expect(await memory.recall(chartOf(range: ChartRange.m6)), isNull);
      expect(await row(), isNull);

      await memory.remember(chartOf(span: december), ChartRange.m1, null);
      final otherWindow = ChartSpan(
        firstDay: december.firstDay,
        lastDay: december.lastDay - 1,
      );
      expect(await memory.recall(chartOf(span: otherWindow)), isNull);
      expect(await row(), isNull);
    });

    for (final (what, stored) in [
      ('no JSON', 'm1'),
      ('no object', '["m1"]'),
      ('no over', '{"range":"m1"}'),
      ('an over that is no object', '{"range":"m1","over":"y1"}'),
      ('an unknown range', '{"range":"m2","over":{"range":"y1"}}'),
      ('an unknown over', '{"range":"m1","over":{"range":"y2"}}'),
      ('no range', '{"over":{"range":"y1"}}'),
      (
        'a custom without its last day',
        '{"range":"custom","from":"2026-12-01","over":{"range":"y1"}}',
      ),
      (
        'a custom on a day that is not',
        '{"range":"custom","from":"2026-02-01","to":"2026-02-30",'
            '"over":{"range":"y1"}}',
      ),
      (
        'a reversed custom',
        '{"range":"custom","from":"2026-12-31","to":"2026-12-01",'
            '"over":{"range":"y1"}}',
      ),
      (
        'a custom written loosely',
        '{"range":"custom","from":"2026-12-1","to":"2026-12-31",'
            '"over":{"range":"y1"}}',
      ),
    ]) {
      test('$what is no memory (DL)', () async {
        await db.userSettingsDao.setValue('chart_view_c1', stored);

        expect(await memory.recall(chartOf()), isNull);
        expect(await row(), isNull);
      });
    }

    test('forget drops the chart\'s row and no other', () async {
      await memory.remember(chartOf(), ChartRange.m1, null);
      final other = SavedChart(
        id: 'c2',
        series: const [ChartSeries(key: 'kg')],
        createdAt: DateTime(2026),
      );
      await memory.remember(other, ChartRange.m1, null);

      await memory.forget('c1');

      expect(await row(), isNull);
      expect(await row('c2'), isNotNull);
      expect(await memory.recall(chartOf()), isNull);
    });

    test('sweep drops the rows of charts not in the set and nothing else '
        '(§16 DV)', () async {
      final settings = db.userSettingsDao;
      await settings.setValues({
        '${SettingsKeys.chartViewPrefix}c1': 'kept',
        '${SettingsKeys.chartViewPrefix}gone': 'dropped',
        // `_` is a LIKE wildcard: a prefix read by LIKE would take these.
        'chartXviewYgone': 'other',
        'chart_viewXgone': 'other',
        'chart_view': 'other',
        // Sorts just above the range: `a` follows the bumped `_`, a backtick.
        'chart_viewa1': 'other',
      });

      await memory.sweep({'c1', 'c2'});

      expect(
        await settings.getValuesFor([
          '${SettingsKeys.chartViewPrefix}c1',
          '${SettingsKeys.chartViewPrefix}gone',
          'chartXviewYgone',
          'chart_viewXgone',
          'chart_view',
          'chart_viewa1',
        ]),
        {
          '${SettingsKeys.chartViewPrefix}c1': 'kept',
          'chartXviewYgone': 'other',
          'chart_viewXgone': 'other',
          'chart_view': 'other',
          'chart_viewa1': 'other',
        },
      );
    });
  });

  /// `getInstance` publishes only a whole memory and rebinds after a
  /// database switch, as `note_position_service_instance_test.dart` proves
  /// for its service.
  group('the reset contract', () {
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    late Directory tempDir;
    late DatabaseManager manager;

    setUpAll(() async {
      tempDir = await Directory.systemTemp.createTemp('anta_chart_view_open');
      messenger.setMockMethodCallHandler(
        pathProvider,
        (call) async => tempDir.path,
      );
      SharedPreferences.setMockInitialValues({'active_database': 'one'});
      DatabaseManager.resetForTesting();
      manager = await DatabaseManager.getInstance();
    });

    setUp(() async {
      AppDatabase.resetSwitchAnnouncementForTesting();
      await manager.setActiveDatabaseName('one');
      await AppDatabase.getInstance();
      ChartViewMemory.reset();
    });

    tearDownAll(() async {
      ChartViewMemory.reset();
      await AppDatabase.deleteAllData();
      AppDatabase.resetSwitchAnnouncementForTesting();
      DatabaseManager.resetForTesting();
      messenger.setMockMethodCallHandler(pathProvider, null);
      try {
        await tempDir.delete(recursive: true);
      } catch (_) {}
    });

    Future<String?> storedIn(String database) async {
      final db = await AppDatabase.openInstanceOf(database)!;
      return db.userSettingsDao.getValue('chart_view_c1');
    }

    test('a caller that arrives during the open gets the same memory, '
        'whole', () async {
      final first = ChartViewMemory.getInstance();
      final second = await ChartViewMemory.getInstance().then(
        (memory) =>
            memory.remember(chartOf(), ChartRange.m1, null).then((_) => memory),
      );

      expect(second, same(await first));
      expect(await storedIn('one'), isNotNull);
    });

    test('a database switch drops it: the next one is over the database '
        'switched to', () async {
      final before = await ChartViewMemory.getInstance();

      await manager.setActiveDatabaseName('two');
      DatabaseLifecycle.notifyDatabaseSwitching();
      await AppDatabase.getInstance();
      final after = await ChartViewMemory.getInstance();

      expect(after, isNot(same(before)));
      await after.remember(chartOf(), ChartRange.m6, null);
      expect(await storedIn('two'), contains('m6'));
    });
  });
}
