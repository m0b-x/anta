import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';

/// Guards [AppDatabase.getInstance]'s memoised open: callers share one open,
/// none is handed an instance before its clock is seeded, and a switch waits
/// for the open in flight instead of closing it under its seed.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_db_instance');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  // A case that fails an open on purpose must not hand its notice on.
  setUp(AppDatabase.resetSwitchAnnouncementForTesting);

  tearDownAll(() async {
    await (await AppDatabase.getInstance(databaseName: 'second')).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  test('concurrent first callers share one seeded instance', () async {
    final opened = await Future.wait([
      AppDatabase.getInstance(databaseName: 'first'),
      AppDatabase.getInstance(databaseName: 'first'),
    ]);

    expect(identical(opened[0], opened[1]), isTrue);
    expect(await opened[0].syncDao.getValue(SyncDao.keyLastHlc), isNotNull);
  });

  test('a switch waits for the open in flight, then opens anew', () async {
    final first = AppDatabase.getInstance(databaseName: 'first');
    final second = AppDatabase.getInstance(databaseName: 'second');

    final (a, b) = (await first, await second);

    expect(identical(a, b), isFalse);
    expect(
      identical(await AppDatabase.getInstance(databaseName: 'second'), b),
      isTrue,
    );
    expect(await b.syncDao.getValue(SyncDao.keyLastHlc), isNotNull);
  });

  test(
    'a switch during an open hands the instance out, then closes it',
    () async {
      AppDatabase? handedOut;
      final heldAtNotice = <bool>[];
      var listening = true;
      void onSwitch() {
        heldAtNotice.add(handedOut != null);
        if (listening) DatabaseLifecycle.registerResetHandler(onSwitch);
      }

      DatabaseLifecycle.registerResetHandler(onSwitch);
      // 'third' is still opening when 'fourth' asks for the switch.
      final first = AppDatabase.getInstance(databaseName: 'third')
        ..then((db) => handedOut = db);
      final second = AppDatabase.getInstance(databaseName: 'fourth');
      final (a, b) = (await first, await second);
      listening = false;

      // The notice leaving 'second', then the one leaving 'third', which came
      // only after 'third' had been handed to its caller.
      expect(heldAtNotice, [false, true]);
      expect(identical(a, b), isFalse);
      await expectLater(a.customSelect('SELECT 1').get(), throwsA(anything));
      expect(await b.syncDao.getValue(SyncDao.keyLastHlc), isNotNull);
    },
  );

  test('a failed open clears the memo, so the next call opens anew', () async {
    const pathProvider = MethodChannel('plugins.flutter.io/path_provider');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    // A documents directory that is a file: the device id cannot be written.
    final blocked = File('${tempDir.path}/blocked')..writeAsStringSync('');
    messenger.setMockMethodCallHandler(pathProvider, (_) async => blocked.path);

    await expectLater(
      AppDatabase.getInstance(databaseName: 'fifth'),
      throwsA(anything),
    );

    messenger.setMockMethodCallHandler(pathProvider, (_) async => tempDir.path);
    final reopened = await AppDatabase.getInstance(databaseName: 'fifth');
    expect(await reopened.syncDao.getValue(SyncDao.keyLastHlc), isNotNull);
  });

  test('a switched handler runs after every switch, is kept across them, and '
      'never runs for the same database twice', () async {
    var switched = 0;
    final seen = <AppDatabase>[];
    void onSwitched(AppDatabase database) {
      switched++;
      seen.add(database);
    }

    DatabaseLifecycle.registerSwitchedHandler(onSwitched);
    DatabaseLifecycle.registerSwitchedHandler(onSwitched);
    addTearDown(() => DatabaseLifecycle.unregisterSwitchedHandler(onSwitched));

    await AppDatabase.getInstance(databaseName: 'sixth');
    await AppDatabase.getInstance(databaseName: 'sixth');
    expect(switched, 1);

    final seventh = await AppDatabase.getInstance(databaseName: 'seventh');
    expect(switched, 2);
    // The notice carries the database it announces, so a handler can rebind
    // without awaiting the open it is called from (A6 review R113).
    expect(seen.last, same(seventh));
  });

  test('the identity moves with another database, before the switch is '
      'announced, and not where the same one opens again', () async {
    final first = await AppDatabase.getInstance(databaseName: 'ninth');
    final identity = DatabaseLifecycle.identity.value;
    int? atNotice;
    void onSwitched(AppDatabase _) =>
        atNotice = DatabaseLifecycle.identity.value;
    DatabaseLifecycle.registerSwitchedHandler(onSwitched);
    addTearDown(() => DatabaseLifecycle.unregisterSwitchedHandler(onSwitched));

    await AppDatabase.whileClosed('ninth', (_) async {});
    final again = await AppDatabase.getInstance(databaseName: 'ninth');
    expect(identical(again, first), isFalse);
    expect(DatabaseLifecycle.identity.value, identity);

    await AppDatabase.getInstance(databaseName: 'tenth');
    expect(DatabaseLifecycle.identity.value, identity + 1);
    expect(atNotice, identity + 1);

    // The files are gone: the same name is another database now.
    await AppDatabase.deleteAllData();
    expect(DatabaseLifecycle.identity.value, identity + 2);
    await AppDatabase.getInstance(databaseName: 'tenth');
    expect(DatabaseLifecycle.identity.value, identity + 2);
  });

  test('after deleteAllData the next open announces the switch, once '
      '(final review X-8)', () async {
    await AppDatabase.getInstance(databaseName: 'eighth');
    final seen = <AppDatabase>[];
    void onSwitched(AppDatabase database) => seen.add(database);
    DatabaseLifecycle.registerSwitchedHandler(onSwitched);
    addTearDown(() => DatabaseLifecycle.unregisterSwitchedHandler(onSwitched));

    await AppDatabase.deleteAllData();
    final reopened = await AppDatabase.getInstance(databaseName: 'eighth');
    await AppDatabase.getInstance(databaseName: 'eighth');

    expect(seen, [same(reopened)]);
  });
}
