import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:anta/database/database.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/services/database_manager.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/export_destination.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';

import '../database/support/db_test_support.dart';
import '../widgets/support/settings_platform_fakes.dart';

/// What `shareExport` leaves behind: a temporary export is deleted after the
/// share sheet returns, however it returned, and a file the app keeps —
/// `ExportResult.file` — never is (S6 of the settings rework,
/// `docs/settings-rework-roadmap.md`). The database share's snapshot has its
/// own rule, at the end.
///
/// Every file here is closed. On Windows an open file cannot be deleted at
/// all and `cleanupExport` swallows the failure, so a test over an open file
/// stays green whatever the guards do; on Android and macOS the delete would
/// go through and take the user's database with it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late AppDatabase db;
  late ImportExportService service;
  late Directory dir;

  setUp(() async {
    db = await openTestDatabase();
    final notes = NoteRepository(database: db);
    service = ImportExportService(
      noteStorage: NoteStorageService(repository: notes),
      folderStorage: FolderStorageService(
        repository: FolderRepository(database: db),
      ),
      noteRepository: notes,
    );
    dir = await Directory.systemTemp.createTemp('anta_export_result');
    // The temp directory a snapshot's folder must sit directly in.
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => dir.path,
    );
  });

  tearDown(() async {
    messenger.setMockMethodCallHandler(shareChannel, null);
    await db.close();
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  });

  File write(String name) =>
      File(p.join(dir.path, name))..writeAsStringSync('payload');

  void onPlatform(TargetPlatform platform) {
    debugDefaultTargetPlatformOverride = platform;
    addTearDown(() => debugDefaultTargetPlatformOverride = null);
  }

  test('a calendar export leaves a partner\'s events out, and counts only '
      'mine (D19)', () async {
    CalendarEvent eventOf(String id, {bool fromPartner = false}) =>
        CalendarEvent(
          id: id,
          title: 'Title $id',
          categoryId: 'general',
          startDate: DateTime.utc(2026, 6, 1),
          fromPartner: fromPartner,
        );

    final result = await service.exportCalendar(
      events: [eventOf('mine'), eventOf('theirs', fromPartner: true)],
    );

    expect(result.eventsExported, 1);
    final body = await File(result.filePath).readAsString();
    expect(body, contains('Title mine'));
    expect(body, isNot(contains('Title theirs')));
  });

  test('every export is temporary, a kept file is not', () {
    expect(const ExportResult(filePath: 'a').isTemporary, isTrue);
    expect(
      const ExportResult(
        filePath: 'a',
        isArchive: true,
        notesExported: 3,
      ).isTemporary,
      isTrue,
    );
    expect(const ExportResult.file('a').isTemporary, isFalse);
  });

  test('cleanup leaves a kept file and deletes a temporary export', () async {
    final kept = write('live.db');
    final temp = write('export.zip');

    await service.cleanupExport(ExportResult.file(kept.path));
    await service.cleanupExport(ExportResult(filePath: temp.path));

    expect(kept.readAsStringSync(), 'payload');
    expect(temp.existsSync(), isFalse);
  });

  test('a successful share keeps the kept file and deletes the temporary '
      'export', () async {
    final calls = <MethodCall>[];
    messenger.setMockMethodCallHandler(shareChannel, (call) async {
      calls.add(call);
      return null;
    });
    final kept = write('live.db');
    final temp = write('export.zip');

    await service.shareExport(ExportResult.file(kept.path));
    await service.shareExport(ExportResult(filePath: temp.path));

    expect(calls, hasLength(2));
    expect(kept.readAsStringSync(), 'payload');
    expect(temp.existsSync(), isFalse);
  });

  test('a share that throws rethrows, keeps the kept file whole and still '
      'cleans the temporary export', () async {
    messenger.setMockMethodCallHandler(
      shareChannel,
      (call) async => throw PlatformException(code: 'share_failed'),
    );
    final kept = write('live.db');
    final temp = write('export.zip');

    await expectLater(
      service.shareExport(ExportResult.file(kept.path)),
      throwsA(isA<PlatformException>()),
    );
    await expectLater(
      service.shareExport(ExportResult(filePath: temp.path)),
      throwsA(isA<PlatformException>()),
    );

    expect(kept.readAsStringSync(), 'payload');
    expect(temp.existsSync(), isFalse);
  });

  test('a share with no handler at all keeps the kept file whole', () async {
    final kept = write('live.db');

    await expectLater(
      service.shareExport(ExportResult.file(kept.path)),
      throwsA(isA<MissingPluginException>()),
    );

    expect(kept.readAsStringSync(), 'payload');
  });

  // A note, folder, `.ics` or report export takes the snapshot's desktop
  // rule: a desktop sheet may still read the path after `share()` returns,
  // so the file waits for the launch sweep there.
  for (final platform in [
    TargetPlatform.windows,
    TargetPlatform.macOS,
    TargetPlatform.linux,
  ]) {
    test('on ${platform.name} a temporary export waits for the launch sweep, '
        'where the sheet may still read it', () async {
      onPlatform(platform);
      messenger.setMockMethodCallHandler(
        shareChannel,
        (call) async => 'org.example.mail',
      );
      final temp = write('export.zip');

      await service.shareExport(ExportResult(filePath: temp.path));

      expect(temp.readAsStringSync(), 'payload');
    });
  }

  test('on Windows a temporary export whose share threw still goes: no '
      'sheet ever had it', () async {
    onPlatform(TargetPlatform.windows);
    messenger.setMockMethodCallHandler(
      shareChannel,
      (call) async => throw PlatformException(code: 'share_failed'),
    );
    final temp = write('export.zip');

    await expectLater(
      service.shareExport(ExportResult(filePath: temp.path)),
      throwsA(isA<PlatformException>()),
    );

    expect(temp.existsSync(), isFalse);
  });

  test('on Android a temporary export goes once the share returns, whatever '
      'it answered', () async {
    onPlatform(TargetPlatform.android);
    final answers = ['org.example.mail', null];
    messenger.setMockMethodCallHandler(
      shareChannel,
      (call) async => answers.removeAt(0),
    );
    final answered = write('answered.zip');
    final unavailable = write('unavailable.zip');

    await service.shareExport(ExportResult(filePath: answered.path));
    await service.shareExport(ExportResult(filePath: unavailable.path));

    expect(answered.existsSync(), isFalse);
    expect(unavailable.existsSync(), isFalse);
  });

  // S18 (D11): the Databases page shares a snapshot, alone in a folder of its
  // own, which goes only once the share sheet is done reading it.
  group('a database snapshot', () {
    /// A snapshot as `DatabaseManager.snapshotForShare` leaves it.
    File snapshot() {
      final folder = Directory(
        p.join(dir.path, '${DatabaseManager.shareSnapshotPrefix}1'),
      )..createSync();
      return File(p.join(folder.path, 'gym_notes.db'))
        ..writeAsStringSync('payload');
    }

    /// What Android answers once the user picked a target: its package.
    const picked = 'org.example.mail';

    test('is temporary and named as a snapshot', () {
      const result = ExportResult.snapshot('a');
      expect(result.isTemporary, isTrue);
      expect(result.isSnapshot, isTrue);
      expect(const ExportResult(filePath: 'a').isSnapshot, isFalse);
      expect(const ExportResult.file('a').isSnapshot, isFalse);
    });

    test(
      'on Android goes with its folder once the sheet has its copy',
      () async {
        onPlatform(TargetPlatform.android);
        messenger.setMockMethodCallHandler(
          shareChannel,
          (call) async => picked,
        );
        final file = snapshot();

        await service.shareExport(ExportResult.snapshot(file.path));

        expect(file.parent.existsSync(), isFalse);
      },
    );

    test('waits when Android cannot say whether the sheet is done', () async {
      onPlatform(TargetPlatform.android);
      messenger.setMockMethodCallHandler(shareChannel, (call) async => null);
      final file = snapshot();

      await service.shareExport(ExportResult.snapshot(file.path));

      expect(file.readAsStringSync(), 'payload');
    });

    for (final platform in [TargetPlatform.windows, TargetPlatform.macOS]) {
      test('waits on ${platform.name}, where the sheet may still read the '
          'path after the share returns', () async {
        onPlatform(platform);
        messenger.setMockMethodCallHandler(
          shareChannel,
          (call) async => picked,
        );
        final file = snapshot();

        await service.shareExport(ExportResult.snapshot(file.path));

        expect(file.readAsStringSync(), 'payload');
      });
    }

    test(
      'a share that throws takes the folder: no sheet ever had it',
      () async {
        onPlatform(TargetPlatform.windows);
        messenger.setMockMethodCallHandler(
          shareChannel,
          (call) async => throw PlatformException(code: 'share_failed'),
        );
        final file = snapshot();

        await expectLater(
          service.shareExport(ExportResult.snapshot(file.path)),
          throwsA(isA<PlatformException>()),
        );

        expect(file.parent.existsSync(), isFalse);
      },
    );

    test('cleanup never deletes a folder no snapshot made', () async {
      final folder = Directory(p.join(dir.path, 'documents'))..createSync();
      final file = File(p.join(folder.path, 'gym_notes.db'))
        ..writeAsStringSync('payload');

      await service.cleanupExport(ExportResult.snapshot(file.path));

      expect(file.readAsStringSync(), 'payload');
    });

    test('cleanup never deletes a prefixed folder outside the temp '
        'directory itself', () async {
      final folder = Directory(
        p.join(dir.path, 'nested', '${DatabaseManager.shareSnapshotPrefix}1'),
      )..createSync(recursive: true);
      final file = File(p.join(folder.path, 'gym_notes.db'))
        ..writeAsStringSync('payload');

      await service.cleanupExport(ExportResult.snapshot(file.path));

      expect(file.readAsStringSync(), 'payload');
    });
  });

  // The Mac's other way out: nobody but the app itself reads the temporary
  // file, so it goes at once, however the panel ended.
  group('a save', () {
    late FakeFilePicker picker;
    late File place;

    setUp(() {
      picker = FakeFilePicker()..install();
      place = File(p.join(dir.path, 'saved'));
      addTearDown(() => ExportDestination.lastFolder = null);
    });

    for (final (outcome, isSaved) in [('saved', true), ('called off', false)]) {
      test('$outcome takes the temporary export, and a snapshot with its '
          'folder, and leaves a kept file', () async {
        picker.nextPlace = isSaved ? place.path : null;
        final folder = Directory(
          p.join(dir.path, '${DatabaseManager.shareSnapshotPrefix}1'),
        )..createSync();
        final snapshot = File(p.join(folder.path, 'gym_notes.db'))
          ..writeAsStringSync('a database');
        final temp = write('export.zip');
        final kept = write('live.db');

        expect(
          await service.saveExport(ExportResult.snapshot(snapshot.path)),
          isSaved,
        );
        expect(folder.existsSync(), isFalse);
        expect(picker.saves.single.name, 'gym_notes.db');
        expect(picker.saves.single.extensions, ['db']);
        if (isSaved) expect(place.readAsStringSync(), 'a database');

        expect(
          await service.saveExport(ExportResult(filePath: temp.path)),
          isSaved,
        );
        expect(temp.existsSync(), isFalse);

        await service.saveExport(ExportResult.file(kept.path));
        expect(kept.readAsStringSync(), 'payload');
      });
    }

    test('that fails takes the temporary export too', () async {
      picker.nextPlace = p.join(dir.path, 'gone', 'saved.zip');
      final temp = write('export.zip');

      await expectLater(
        service.saveExport(ExportResult(filePath: temp.path)),
        throwsA(isA<FileSaveException>()),
      );

      expect(temp.existsSync(), isFalse);
    });
  });
}
