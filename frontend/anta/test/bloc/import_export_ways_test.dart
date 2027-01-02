import 'dart:io';
import 'dart:math' show Random;

import 'package:archive/archive.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/bloc/import_export/import_export_state.dart';
import 'package:anta/core/mac_layout.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/export_format.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/export_destination.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';

import '../database/support/db_test_support.dart';
import '../widgets/support/settings_platform_fakes.dart';

/// The ways an export leaves the app, through the real service: the share
/// sheet, which is all the phone has, and the Mac's save panel beside it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');
  const pathChannel = MethodChannel('plugins.flutter.io/path_provider');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory dir;
  late AppDatabase db;
  late ImportExportBloc bloc;
  late NoteMetadata note;
  late String folderId;
  late List<ImportExportState> states;
  late List<Map<Object?, Object?>> shares;

  /// What the share sheet answers: the app that took the file, or nothing
  /// for a sheet that was dismissed.
  late String shareAnswer;

  setUp(() async {
    dir = await Directory.systemTemp.createTemp('anta_export_ways');
    messenger.setMockMethodCallHandler(pathChannel, (_) async => dir.path);
    shares = [];
    shareAnswer = 'org.example.mail';
    messenger.setMockMethodCallHandler(shareChannel, (call) async {
      shares.add(call.arguments as Map<Object?, Object?>);
      return shareAnswer;
    });

    db = await openTestDatabase();
    final notes = NoteRepository(database: db);
    final noteStorage = NoteStorageService(repository: notes);
    folderId = (await db.folderDao.createFolder(name: 'Gym')).id;
    note = await noteStorage.createNote(
      folderId: folderId,
      title: 'Legs',
      content: '5 × 5',
    );
    bloc = ImportExportBloc(
      service: ImportExportService(
        noteStorage: noteStorage,
        folderStorage: FolderStorageService(
          repository: FolderRepository(database: db),
        ),
        noteRepository: notes,
      ),
    );
    states = [];
    bloc.stream.listen(states.add);
  });

  tearDown(() async {
    messenger
      ..setMockMethodCallHandler(shareChannel, null)
      ..setMockMethodCallHandler(pathChannel, null);
    await bloc.close();
    await db.close();
    await dir.delete(recursive: true);
  });

  /// Has [event] run to its end, and answers the states it went through.
  Future<List<ImportExportState>> run(ImportExportEvent event) async {
    states.clear();
    final end = bloc.stream.firstWhere(
      (state) =>
          state is! ImportExportInProgress && state is! ImportExportHandingOver,
    );
    bloc.add(event);
    await end;
    await pumpEventQueue();
    return List.of(states);
  }

  final legDay = CalendarEvent(
    id: 'e1',
    title: 'Leg day',
    categoryId: 'gym',
    startDate: DateTime.utc(2026, 9, 26),
    rule: const DailyRecurrence(),
  );

  Map<ImportExportOperation, ImportExportEvent> sends() => {
    ImportExportOperation.exportNote: ExportNoteRequested(
      metadata: note,
      format: ExportFormat.markdown,
      share: true,
    ),
    ImportExportOperation.exportFolder: ExportFolderRequested(
      folderId: folderId,
      share: true,
    ),
    ImportExportOperation.exportItems: ExportItemsRequested(
      noteIds: {note.id},
      folderIds: {folderId},
      noteFormat: ExportFormat.json,
      share: true,
    ),
    ImportExportOperation.exportCalendar: ExportCalendarRequested(
      events: [legDay],
      share: true,
    ),
    ImportExportOperation.exportText: const ExportTextRequested(
      fileName: 'anta_report.md',
      text: '# Report',
      format: ExportFormat.markdown,
    ),
  };

  // What the phone does, whatever the Mac does beside it: no state says that
  // the file is made, for a dialog would leave before the sheet is up, and a
  // sheet that was dismissed still ends as exported.
  group('on the phone', () {
    for (final answer in ['org.example.mail', '']) {
      test('every export is in progress until the share sheet '
          '${answer.isEmpty ? 'is dismissed' : 'took the file'}, then '
          'exported, and the sheet is told no place', () async {
        shareAnswer = answer;
        for (final MapEntry(key: operation, value: event) in sends().entries) {
          final heard = await run(event);
          expect(heard, hasLength(2), reason: '$operation: $heard');
          expect(heard.first, ImportExportInProgress(operation));
          expect(
            heard.last,
            isA<ImportExportExportSuccess>().having(
              (state) => state.operation,
              'operation',
              operation,
            ),
          );
        }
        expect(shares, hasLength(5));
        for (final arguments in shares) {
          expect(
            arguments.keys.where((key) => '$key'.startsWith('origin')),
            isEmpty,
          );
        }
      });
    }

    test(
      'an anchor that is handed over all the same goes no further',
      () async {
        await run(
          ExportFolderRequested(
            folderId: folderId,
            share: true,
            anchor: const Rect.fromLTWH(1, 2, 3, 4),
          ),
        );
        expect(shares.single.keys, isNot(contains('originX')));
      },
    );

    test('two exports asked for at once both run', () async {
      final ends = bloc.stream
          .where((state) => state is ImportExportExportSuccess)
          .take(2)
          .toList();
      bloc
        ..add(sends()[ImportExportOperation.exportNote]!)
        ..add(sends()[ImportExportOperation.exportFolder]!);
      await ends;
      expect(shares, hasLength(2));
    });
  });

  group('on the Mac', () {
    late FakeFilePicker picker;
    late Directory chosen;

    setUp(() async {
      debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
      MacLayout.debugActive = true;
      addTearDown(() {
        debugDefaultTargetPlatformOverride = null;
        MacLayout.debugActive = null;
        ExportDestination.lastFolder = null;
        ExportDestination.debugChunkWritten = null;
      });
      picker = FakeFilePicker()..install();
      chosen = await Directory(p.join(dir.path, 'chosen')).create();
    });

    Map<ImportExportOperation, ImportExportEvent> saves() => {
      ImportExportOperation.exportNote: ExportNoteRequested(
        metadata: note,
        format: ExportFormat.markdown,
        save: true,
      ),
      ImportExportOperation.exportFolder: ExportFolderRequested(
        folderId: folderId,
        save: true,
      ),
      ImportExportOperation.exportItems: ExportItemsRequested(
        noteIds: {note.id},
        folderIds: {folderId},
        noteFormat: ExportFormat.json,
        save: true,
      ),
      ImportExportOperation.exportCalendar: ExportCalendarRequested(
        events: [legDay],
        save: true,
      ),
      ImportExportOperation.exportText: const ExportTextRequested(
        fileName: 'anta_report.md',
        text: '# Report',
        format: ExportFormat.markdown,
        share: false,
        save: true,
      ),
    };

    /// What is left of the files made for the exports.
    List<FileSystemEntity> temporary() => Directory(
      p.join(dir.path, ImportExportService.exportDirectoryName),
    ).listSync(recursive: true);

    /// A note's text as its Markdown file has it.
    const legs = '# Legs\n\n5 × 5';

    Matcher failedSave(ImportExportOperation operation) =>
        isA<ImportExportFailure>()
            .having((state) => state.operation, 'operation', operation)
            .having((state) => state.saveFailed, 'saveFailed', isTrue);

    test('every export is saved where the person says: under its own name and '
        'extension, with no bytes handed to the panel, no share, and nothing '
        'left in the temporary folder', () async {
      const names = {
        ImportExportOperation.exportNote: r'^Legs\.md$',
        ImportExportOperation.exportFolder: r'^Gym_.*\.zip$',
        ImportExportOperation.exportItems: r'\.zip$',
        ImportExportOperation.exportCalendar: r'^anta_events_.*\.ics$',
        ImportExportOperation.exportText: r'^anta_report\.md$',
      };
      for (final MapEntry(key: operation, value: event) in saves().entries) {
        final place = File(p.join(chosen.path, operation.name));
        picker.nextPlace = place.path;
        picker.whileSaving = () async => expect(temporary(), isNotEmpty);
        final heard = await run(event);
        expect(heard, hasLength(3), reason: '$operation: $heard');
        expect(heard[0], ImportExportInProgress(operation));
        expect(heard[1], ImportExportHandingOver(operation));
        expect(heard[2], isA<ImportExportExportSuccess>());
        expect(picker.saves.last.name, matches(names[operation]!));
        expect(picker.saves.last.bytes, 0);
        expect(picker.saves.last.extensions, [
          p.extension(picker.saves.last.name).substring(1),
        ]);
        expect(place.lengthSync(), greaterThan(0));
        expect(temporary(), isEmpty, reason: '$operation');
      }
      expect(shares, isEmpty);
      expect(File(p.join(chosen.path, 'exportNote')).readAsStringSync(), legs);
      expect(
        File(p.join(chosen.path, 'exportText')).readAsStringSync(),
        '# Report',
      );
    });

    test('a save over an older file leaves nothing of it', () async {
      final place = File(p.join(chosen.path, 'Legs.md'))
        ..writeAsStringSync('an older file ' * 100);
      picker.nextPlace = place.path;
      await run(saves()[ImportExportOperation.exportNote]!);
      expect(place.readAsStringSync(), legs);
    });

    test('a panel that is called off says so, leaves nothing, and the next '
        'save goes through', () async {
      for (final MapEntry(key: operation, value: event) in saves().entries) {
        expect(await run(event), [
          ImportExportInProgress(operation),
          ImportExportHandingOver(operation),
          ImportExportCalledOff(operation),
        ]);
        expect(temporary(), isEmpty, reason: '$operation');
      }
      expect(chosen.listSync(), isEmpty);
      expect(ExportDestination.lastFolder, isNull);

      picker.nextPlace = p.join(chosen.path, 'Legs.md');
      final heard = await run(saves()[ImportExportOperation.exportNote]!);
      expect(heard.last, isA<ImportExportExportSuccess>());
      expect(File(picker.nextPlace!).readAsStringSync(), legs);
    });

    test('a disk that runs full half-way fails as a save, and takes the half '
        'file with it', () async {
      final place = File(p.join(chosen.path, 'Gym.zip'));
      picker.nextPlace = place.path;
      ExportDestination.debugChunkWritten = (_) {
        expect(place.lengthSync(), greaterThan(0));
        throw const FileSystemException('No space left on device');
      };
      final heard = await run(saves()[ImportExportOperation.exportFolder]!);
      expect(heard.last, failedSave(ImportExportOperation.exportFolder));
      expect(place.existsSync(), isFalse);
      expect(temporary(), isEmpty);
      expect(FileDoor.instance.isShut, isFalse);
      expect(ExportDestination.lastFolder, isNull);
    });

    test('a half file that cannot be deleted is still a save that '
        'failed', () async {
      final place = File(p.join(chosen.path, 'Gym.zip'));
      picker.nextPlace = place.path;
      // Gone already, so that the delete fails.
      ExportDestination.debugChunkWritten = (_) {
        place.deleteSync();
        throw const FileSystemException('No space left on device');
      };
      final heard = await run(saves()[ImportExportOperation.exportFolder]!);
      expect(
        heard.last,
        isA<ImportExportFailure>()
            .having((state) => state.saveFailed, 'saveFailed', isTrue)
            .having((state) => state.message, 'message', contains('No space')),
      );
    });

    test('a place that cannot be written and a panel that cannot open fail as '
        'a save', () async {
      picker.nextPlace = p.join(chosen.path, 'gone', 'Legs.md');
      var heard = await run(saves()[ImportExportOperation.exportNote]!);
      expect(heard.last, failedSave(ImportExportOperation.exportNote));
      expect(temporary(), isEmpty);

      picker.failure = PlatformException(code: 'window_not_found');
      heard = await run(saves()[ImportExportOperation.exportNote]!);
      expect(heard.last, failedSave(ImportExportOperation.exportNote));
      expect(temporary(), isEmpty);
    });

    test('a file that cannot be made fails as an export, and no panel '
        'opens', () async {
      final heard = await run(
        const ExportFolderRequested(folderId: 'gone', save: true),
      );
      expect(heard, hasLength(2));
      expect(
        heard.last,
        isA<ImportExportFailure>().having(
          (state) => state.saveFailed,
          'saveFailed',
          isFalse,
        ),
      );
      expect(picker.saves, isEmpty);
    });

    test('a file that is sent opens the picker beside its anchor, as far as '
        'that is in the window, and waits for the sweep; a picker closed '
        'without a choice is called off', () async {
      final view =
          TestWidgetsFlutterBinding.instance.platformDispatcher.implicitView!;
      final window = view.physicalSize / view.devicePixelRatio;
      final heard = await run(
        ExportNoteRequested(
          metadata: note,
          format: ExportFormat.markdown,
          share: true,
          anchor: Rect.fromLTWH(window.width - 20, 10, 50, 28),
        ),
      );
      expect(heard, hasLength(3));
      expect(
        heard[1],
        const ImportExportHandingOver(ImportExportOperation.exportNote),
      );
      expect(heard[2], isA<ImportExportExportSuccess>());
      expect(shares.single['originX'], window.width - 20);
      expect(shares.single['originY'], 10);
      expect(shares.single['originWidth'], 20);
      expect(shares.single['originHeight'], 28);
      expect(temporary().whereType<File>(), hasLength(1));

      shareAnswer = '';
      expect(
        (await run(sends()[ImportExportOperation.exportNote]!)).last,
        const ImportExportCalledOff(ImportExportOperation.exportNote),
      );
      expect(picker.saves, isEmpty);
    });

    test('one door: while a panel stands no other export begins, and it opens '
        'with the panel gone', () async {
      final changes = <bool>[];
      void hear() => changes.add(FileDoor.instance.isShut);
      FileDoor.instance.addListener(hear);
      addTearDown(() => FileDoor.instance.removeListener(hear));
      picker.whileSaving = () async {
        expect(FileDoor.instance.isShut, isTrue);
        sends().values.forEach(bloc.add);
        saves().values.forEach(bloc.add);
        await pumpEventQueue();
      };
      final heard = await run(saves()[ImportExportOperation.exportNote]!);
      expect(heard, hasLength(3));
      expect(picker.saves, hasLength(1));
      expect(shares, isEmpty);
      expect(changes, [true, false]);

      // Two asked for in one turn: the second finds it shut.
      picker.whileSaving = null;
      bloc.add(saves()[ImportExportOperation.exportFolder]!);
      await run(saves()[ImportExportOperation.exportNote]!);
      expect(picker.saves, hasLength(2));
      expect(picker.saves.last.name, startsWith('Gym_'));
    });

    test('the panel starts in the home folder, then where a file was saved '
        'to or imported from', () async {
      picker.nextPlace = p.join(chosen.path, 'Legs.md');
      await run(saves()[ImportExportOperation.exportNote]!);
      picker.nextPlace = null;
      await run(saves()[ImportExportOperation.exportNote]!);

      final other = await Directory(p.join(dir.path, 'other')).create();
      final file = File(p.join(other.path, 'Arms.txt'))
        ..writeAsStringSync('3 × 8');
      final shut = <bool>[];
      void hear() => shut.add(FileDoor.instance.isShut);
      FileDoor.instance.addListener(hear);
      addTearDown(() => FileDoor.instance.removeListener(hear));
      await run(
        ImportFileRequested(filePath: file.path, targetFolderId: folderId),
      );
      expect(shut, [true, false], reason: 'an import shuts the door too');
      await run(saves()[ImportExportOperation.exportNote]!);

      expect(picker.saves.map((save) => save.folder), [
        null,
        chosen.path,
        other.path,
      ]);
    });

    test('a folder of 200 notes is saved chunk by chunk, never whole in one '
        'list', () async {
      final random = Random(1);
      // Words that do not pack, so that the archive is many chunks long.
      String words() => String.fromCharCodes([
        for (var i = 0; i < 6000; i++) 33 + random.nextInt(94),
      ]);
      await db.transaction(() async {
        for (var i = 0; i < 200; i++) {
          await db.noteDao.createNote(
            folderId: folderId,
            title: 'Note $i',
            content: words(),
          );
        }
      });
      final place = File(p.join(chosen.path, 'Gym.zip'));
      picker.nextPlace = place.path;
      late int whole;
      picker.whileSaving = () async =>
          whole = temporary().whereType<File>().single.lengthSync();
      final chunks = <int>[];
      ExportDestination.debugChunkWritten = chunks.add;

      await run(saves()[ImportExportOperation.exportFolder]!);

      expect(picker.saves.single.bytes, 0);
      expect(chunks.length, greaterThan(5));
      expect(
        chunks,
        everyElement(lessThanOrEqualTo(ExportDestination.chunkBytes)),
      );
      expect(chunks.fold(0, (sum, bytes) => sum + bytes), whole);
      expect(place.lengthSync(), whole);
      final archive = ZipDecoder().decodeBytes(place.readAsBytesSync());
      expect(
        archive.files.where((file) => file.name.contains('/Note ')),
        hasLength(200),
      );
    });
  });
}
