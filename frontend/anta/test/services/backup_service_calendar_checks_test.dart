import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_check_detail_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/services/backup_service.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_check_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/settings_service.dart';

import 'support/backup_archive.dart';

/// `BackupService.importFromJson` reads `calendarChecks` beside
/// `eventDigests` with the same rule (`docs/calendar-checks-roadmap.md`
/// §4.2): present, it replaces the checks; absent, it leaves them alone.
/// What it restores reaches the checks blocs already open. Driven through
/// the restore onboarding takes, over the real database.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late BackupService backup;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_backup_checks');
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
    await (await AppDatabase.getInstance()).calendarCheckDao.deleteAll();
    DatabaseLifecycle.notifyDatabaseSwitching();
  });

  Future<String> seed(String name) async {
    final service = await CalendarCheckService.getInstance();
    final check = await service.create(
      CalendarCheck(
        id: 'draft',
        name: name,
        rules: const [
          CheckRule(categoryIds: {'cardio'}, target: 5),
        ],
        createdAt: DateTime(2026),
      ),
    );
    return check!.id;
  }

  /// Waits, in real time, for [done]: the blocs read through the database.
  Future<void> until(bool Function() done) async {
    for (var i = 0; i < 200 && !done(); i++) {
      await Future<void>.delayed(const Duration(milliseconds: 10));
    }
  }

  Map<String, dynamic> archive([Map<String, dynamic> extra = const {}]) => {
    'version': 8,
    'folders': const <Object>[],
    'notes': const <Object>[],
    ...extra,
  };

  test('a present key replaces the checks', () async {
    await seed('Standing');
    final payload = CalendarCheck(
      id: 'x',
      rules: const [CheckRule(measure: CheckMeasure.days, target: 3)],
      reminder: const CheckNotice(on: true),
      createdAt: DateTime(2026),
    ).encodePayload();

    final result = await backup.importFromJson(
      jsonEncode(
        archive({
          'calendarChecks': [
            {
              'id': 'restored',
              'name': 'Restored',
              'payload': payload,
              'enabled': true,
              'sortOrder': 4,
              'createdAtMs': DateTime(2025, 6, 1).millisecondsSinceEpoch,
            },
          ],
        }),
      ),
    );
    expect(result.success, isTrue, reason: 'error: ${result.error}');

    DatabaseLifecycle.notifyDatabaseSwitching();
    final checks = (await CalendarCheckService.getInstance()).checks;
    expect(checks.map((c) => c.name), ['Restored']);
    final restored = checks.single;
    expect(restored.id, 'restored');
    expect(restored.sortOrder, 4);
    expect(restored.createdAt, DateTime(2025, 6, 1));
    expect(restored.rules.single.measure, CheckMeasure.days);
    expect(CalendarChecks.anyNotifying, isTrue);
  });

  test('an archive the app wrote restores its checks as they were', () async {
    await seed('First');
    final paused = await seed('Paused');
    final service = await CalendarCheckService.getInstance();
    await service.setEnabled(paused, false);
    final before = service.checks;
    final exported = await exportBackupArchive();
    await (await AppDatabase.getInstance()).calendarCheckDao.deleteAll();

    final result = await backup.importFromJson(jsonEncode(exported));
    expect(result.success, isTrue, reason: 'error: ${result.error}');

    DatabaseLifecycle.notifyDatabaseSwitching();
    final after = (await CalendarCheckService.getInstance()).checks;
    expect(after, before);
    expect(after.map((c) => c.enabled), [true, false]);
  });

  test('a restore reaches the checks blocs already open: the list lists '
      'what it restored, and a check\'s page whose check it replaced is '
      'Gone', () async {
    final standing = await seed('Standing');
    final calendar = CalendarBloc(
      service: Completer<CalendarEventService>().future,
    );
    addTearDown(calendar.close);
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(
      CalendarPageLoaded(
        allEvents: const [],
        focusedDay: DateTime.utc(2026, 12, 3),
        selectedDay: DateTime.utc(2026, 12, 3),
      ),
    );
    final list = CalendarChecksBloc(
      service: CalendarCheckReportService(),
      calendar: calendar,
      settings: SettingsService.getInstance(),
      checks: CalendarCheckService.getInstance(),
      clock: () => DateTime(2026, 12, 3, 10),
      nextFrame: () => Future.value(),
      sliceClock: () => Duration.zero,
    )..add(const ChecksOpened());
    addTearDown(list.close);
    final page = CalendarCheckDetailBloc(
      id: standing,
      checks: list,
      calendar: calendar,
      service: CalendarCheckReportService(),
      nextFrame: () => Future.value(),
      sliceClock: () => Duration.zero,
    )..add(const CheckDetailOpened());
    addTearDown(page.close);
    List<String> listed() => switch (list.state) {
      ChecksReady(:final summaries) => [
        for (final summary in summaries) summary.check.name,
      ],
      _ => const [],
    };
    await until(() => page.state is CheckDetailShown);
    expect(listed(), ['Standing']);

    final result = await backup.importFromJson(
      jsonEncode(
        archive({
          'calendarChecks': [
            {
              'id': 'restored',
              'name': 'Restored',
              'payload': CalendarCheck(
                id: 'x',
                rules: const [CheckRule(target: 3)],
                createdAt: DateTime(2026),
              ).encodePayload(),
            },
          ],
        }),
      ),
    );
    expect(result.success, isTrue, reason: 'error: ${result.error}');
    await until(() => listed().contains('Restored'));
    expect(listed(), ['Restored']);
    expect(page.state, const CheckDetailGone());
  });

  test('an absent key leaves the checks alone', () async {
    await seed('Standing');

    final result = await backup.importFromJson(jsonEncode(archive()));
    expect(result.success, isTrue, reason: 'error: ${result.error}');

    DatabaseLifecycle.notifyDatabaseSwitching();
    expect(
      (await CalendarCheckService.getInstance()).checks.map((c) => c.name),
      ['Standing'],
    );
  });
}
