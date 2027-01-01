import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/constants/json_keys.dart';
import 'package:anta/constants/public_holidays.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/onboarding_page.dart';
import 'package:anta/services/backup_service.dart';
import 'package:anta/services/calendar_palette_service.dart';
import 'package:anta/services/database_manager.dart';
import 'package:anta/services/label_appearance_service.dart';
import 'package:anta/services/public_holiday_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/sync/sync_binding_service.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/onboarding_robot.dart';
import 'support/settings_platform_fakes.dart';
import 'support/text_cuts.dart';

/// The first-launch page's paths, pinned against today's behaviour before S3
/// (it scrolls) and S9 (its confirmation pluralizes) of the settings rework
/// (`docs/settings-rework-roadmap.md`, D9). Its import and restore-from-file
/// stay as they are; the record's rule is that they are never reordered or
/// rewritten, and this suite is how a diff proves it.
///
/// Everything runs for real over a temporary documents directory: the real
/// `DatabaseManager`, the file-backed `AppDatabase`, and the real backup
/// import, because the page reaches each through its singleton. Each
/// singleton is warmed in `setUp`, in the real async zone, so a test body
/// only ever queries an open database.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const activeKey = 'active_database';

  final l10n = AppLocalizationsEn();

  late Directory tempDir;
  late SharedPreferences prefs;
  late DatabaseManager manager;
  late SettingsService settings;
  late PublicHolidayService holidays;
  late FakeFilePicker picker;
  late List<String> verified;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_onboarding');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    await AppDatabase.deleteAllData();
    DatabaseLifecycle.notifyDatabaseSwitching();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    // A first launch: an empty directory, nothing chosen, nothing open.
    await AppDatabase.deleteAllData();
    DatabaseLifecycle.notifyDatabaseSwitching();
    prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    manager = await DatabaseManager.getInstance();
    await AppDatabase.getInstance();
    settings = await SettingsService.getInstance();
    holidays = await PublicHolidayService.getInstance();
    // What the JSON import reaches for, opened here rather than under the
    // test body's `FakeAsync`.
    await BackupService.getInstance();
    await SyncBindingService.getInstance();
    await CalendarPaletteService.getInstance();
    await LabelAppearanceService.getInstance();
    picker = FakeFilePicker()..install();
    // SQLite cannot run under `FakeAsync`: the database-file restore meets a
    // check that accepts every file unless a test says otherwise; the real
    // one is `test/services/database_manager_import_test.dart`'s.
    verified = [];
    manager.verifyImport = (path) async => verified.add(path);
  });

  tearDown(() {
    manager.verifyImport = DatabaseManager.verifyImportFile;
    DatabaseManager.debugImportChunkWritten = null;
  });

  Future<bool> onboardingDone(WidgetTester tester) async =>
      (await tester.runAsync(settings.isOnboardingCompleted))!;

  /// The live folder names and note titles of the open database.
  Future<(List<String>, List<String>)> stored(WidgetTester tester) async {
    final rows = await tester.runAsync(() async {
      final db = await AppDatabase.getInstance();
      final folders = await db.folderDao.getAllFolders(includeDeleted: false);
      final notes = await db.noteDao.getAllNotes(includeDeleted: false);
      return (
        [for (final folder in folders) folder.name],
        [for (final note in notes) note.title],
      );
    });
    return rows!;
  }

  /// A minimal version-7 backup with one folder and one note in it — or
  /// [folders] and [notes] of them, the extra ones numbered — in the shape
  /// the JSON backup writes those two keys (`support/backup_archive.dart`).
  Future<String> writeBackup(
    WidgetTester tester, {
    int folders = 1,
    int notes = 1,
  }) async {
    final path = p.join(tempDir.path, 'picked', 'anta_backup.json');
    await tester.runAsync(() async {
      final file = File(path);
      await file.parent.create(recursive: true);
      await file.writeAsString(
        jsonEncode({
          'version': 7,
          'exportedAt': '2026-10-01T09:00:00.000',
          'folders': [
            {
              JsonKeys.id: 'f1',
              JsonKeys.name: 'Training',
              JsonKeys.parentId: null,
            },
            for (var i = 2; i <= folders; i++)
              {
                JsonKeys.id: 'f$i',
                JsonKeys.name: 'Folder $i',
                JsonKeys.parentId: null,
              },
          ],
          'notes': [
            {
              JsonKeys.id: 'n1',
              JsonKeys.folderId: 'f1',
              JsonKeys.title: 'Leg day',
              JsonKeys.content: 'squats',
            },
            for (var i = 2; i <= notes; i++)
              {
                JsonKeys.id: 'n$i',
                JsonKeys.folderId: 'f1',
                JsonKeys.title: 'Note $i',
                JsonKeys.content: '',
              },
          ],
          'settings': <String, dynamic>{},
        }),
      );
    });
    return path;
  }

  group('start fresh', () {
    for (final (language, profile) in [
      ('en', HolidayProfile.generic),
      ('ro', HolidayProfile.romania),
      ('de', HolidayProfile.germany),
    ]) {
      testWidgets('in $language it sets the flag, picks the ${profile.name} '
          'holidays '
          'and completes', (tester) async {
        final robot = OnboardingRobot(tester);
        await robot.pump(locale: Locale(language));

        await robot.startFresh();
        await robot.settleUntil(() => robot.completions == 1);

        expect(await onboardingDone(tester), isTrue);
        expect(holidays.profile, profile);
        expect(PublicHolidays.profileForLanguage(language), profile);
        expect(prefs.getString(activeKey), isNull);

        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  });

  group('restore from a JSON backup', () {
    testWidgets('the backup is confirmed first; cancel imports nothing and '
        'stays on the page', (tester) async {
      picker.nextPath = await writeBackup(tester);
      final robot = OnboardingRobot(tester);
      await robot.pump();

      await robot.restoreFromBackup();
      await robot.settleUntil(() => robot.shows(l10n.confirmImport));
      expect(robot.shows(l10n.backupContains), isTrue);
      // One plural each since S9, never a count glued to "Folders".
      expect(robot.shows('• ${l10n.onboardingBackupFolders(1)}'), isTrue);
      expect(robot.shows('• ${l10n.onboardingBackupNotes(1)}'), isTrue);
      expect(l10n.onboardingBackupFolders(1), '1 folder');
      expect(robot.shows(l10n.folders), isFalse);

      await robot.cancelDialog();
      await robot.settleUntil(() => robot.showsChoices);

      expect(robot.showsDialog, isFalse);
      final (folders, notes) = await stored(tester);
      expect(folders, isEmpty);
      expect(notes, isEmpty);
      expect(await onboardingDone(tester), isFalse);
      expect(robot.completions, 0);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // Romanian counts in three forms (2 is "few", 20 "other"), German in two.
    for (final (language, folders, notes) in [
      ('ro', '• 2 foldere', '• 20 de notițe'),
      ('de', '• 2 Ordner', '• 20 Notizen'),
    ]) {
      testWidgets('in $language the confirmation counts in its plural forms', (
        tester,
      ) async {
        picker.nextPath = await writeBackup(tester, folders: 2, notes: 20);
        final robot = OnboardingRobot(tester);
        await robot.pump(locale: Locale(language));

        await robot.restoreFromBackup();
        await robot.settleUntil(
          () => robot.shows(
            lookupAppLocalizations(Locale(language)).confirmImport,
          ),
        );
        expect(robot.shows(folders), isTrue, reason: folders);
        expect(robot.shows(notes), isTrue, reason: notes);

        await robot.cancelDialog();
        await robot.settleUntil(() => robot.showsChoices);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('confirming imports the backup, sets the flag and completes', (
      tester,
    ) async {
      picker.nextPath = await writeBackup(tester);
      final robot = OnboardingRobot(tester);
      await robot.pump();

      await robot.restoreFromBackup();
      await robot.settleUntil(() => robot.shows(l10n.confirmImport));
      await robot.confirmDialog();
      await robot.settleUntil(() => robot.completions == 1);

      final (folders, notes) = await stored(tester);
      expect(folders, ['Training']);
      expect(notes, ['Leg day']);
      expect(await onboardingDone(tester), isTrue);
      expect(robot.shows(l10n.importSuccess(1, 1)), isTrue);
      expect(prefs.getString(activeKey), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a JSON file that is not a backup is refused without a '
        'confirmation', (tester) async {
      final path = p.join(tempDir.path, 'picked', 'other.json');
      await tester.runAsync(() async {
        await Directory(p.dirname(path)).create(recursive: true);
        await File(path).writeAsString(jsonEncode({'hello': 'world'}));
      });
      picker.nextPath = path;
      final robot = OnboardingRobot(tester);
      await robot.pump();

      await robot.restoreFromBackup();
      await robot.settleUntil(() => robot.shows(l10n.invalidBackupFile));

      // The localized sentence alone: the service's English reason is log
      // text, never appended to the message.
      expect(find.text(l10n.invalidBackupFile), findsOneWidget);
      expect(robot.shows('Invalid backup format'), isFalse);
      expect(robot.showsChoices, isTrue);
      expect(robot.showsDialog, isFalse);
      expect(await onboardingDone(tester), isFalse);
      expect(robot.completions, 0);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a backup with a damaged optional part restores, and says '
        'how much it skipped', (tester) async {
      final path = p.join(tempDir.path, 'picked', 'damaged.json');
      await tester.runAsync(() async {
        await Directory(p.dirname(path)).create(recursive: true);
        await File(path).writeAsString(
          jsonEncode({
            'version': 7,
            'folders': [
              {JsonKeys.id: 'f1', JsonKeys.name: 'Training'},
            ],
            'notes': [
              {
                JsonKeys.id: 'n1',
                JsonKeys.folderId: 'f1',
                JsonKeys.title: 'Leg day',
                JsonKeys.content: 'squats',
              },
            ],
            'settings': 'theme_mode=dark',
          }),
        );
      });
      picker.nextPath = path;
      final robot = OnboardingRobot(tester);
      await robot.pump();

      await robot.restoreFromBackup();
      await robot.settleUntil(() => robot.shows(l10n.confirmImport));
      await robot.confirmDialog();
      await robot.settleUntil(() => robot.completions == 1);

      final (folders, notes) = await stored(tester);
      expect(folders, ['Training']);
      expect(notes, ['Leg day']);
      expect(
        find.text('${l10n.importSuccess(1, 1)}\n${l10n.importSkipped(1)}'),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a file that is not text — a .zip picked by mistake — is '
        'refused as not a backup', (tester) async {
      final path = p.join(tempDir.path, 'picked', 'notes.zip');
      await tester.runAsync(() async {
        await Directory(p.dirname(path)).create(recursive: true);
        await File(
          path,
        ).writeAsBytes([0x50, 0x4B, 0x03, 0x04, 0xFF, 0xFE, 0x00, 0x80]);
      });
      picker.nextPath = path;
      final robot = OnboardingRobot(tester);
      await robot.pump();

      await robot.restoreFromBackup();
      await robot.settleUntil(
        () =>
            robot.shows(l10n.invalidBackupFile) ||
            robot.shows(l10n.importFailed),
      );

      expect(robot.shows(l10n.invalidBackupFile), isTrue);
      expect(robot.showsDialog, isFalse);
      expect(robot.completions, 0);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a page closed while the backup is read imports nothing', (
      tester,
    ) async {
      picker.nextPath = await writeBackup(tester);
      final robot = OnboardingRobot(tester);
      await robot.pump();
      final restore = find.bySemanticsIdentifier(
        SemanticsIds.onboardingRestore,
      );
      await tester.ensureVisible(restore);
      await tester.pump();

      await tester.tap(restore);
      await tester.pump();
      // Gone before the confirmation could be asked: the restore it never
      // confirmed must not run.
      await tester.pumpWidget(const SizedBox.shrink());
      await robot.settle(rounds: 60);

      final (folders, notes) = await stored(tester);
      expect(folders, isEmpty);
      expect(notes, isEmpty);
      expect(await onboardingDone(tester), isFalse);
    });
  });

  testWidgets('a SQLite file is restored as a new active database and the '
      'restart dialog exits', (tester) async {
    final source = p.join(tempDir.path, 'picked', 'phone backup.db');
    await tester.runAsync(() => writeSqliteHeaderFile(source));
    picker.nextPath = source;
    final platform = recordMethodCalls(SystemChannels.platform);
    final robot = OnboardingRobot(tester);
    await robot.pump();

    await robot.restoreFromBackup();
    await robot.settleUntil(() => robot.shows(l10n.restartRequiredTitle));

    final restored = await tester.runAsync(
      () => manager.databaseExists('phone_backup'),
    );
    expect(restored, isTrue);
    expect(verified, hasLength(1), reason: 'made active only once checked');
    expect(prefs.getString(activeKey), 'phone_backup');
    // Written into the database that is open now — the one being left.
    expect(await onboardingDone(tester), isTrue);
    expect(robot.completions, 0);
    expect(platform.where((c) => c.method == 'SystemNavigator.pop'), isEmpty);

    await robot.tapDialogAction(l10n.exitApp);
    expect(
      platform.where((c) => c.method == 'SystemNavigator.pop'),
      hasLength(1),
    );

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a SQLite file the check refuses as too new is named so and '
      'never becomes active', (tester) async {
    final source = p.join(tempDir.path, 'picked', 'phone backup.db');
    await tester.runAsync(() => writeSqliteHeaderFile(source));
    picker.nextPath = source;
    manager.verifyImport = (_) async => throw const DatabaseImportTooNew(99);
    final robot = OnboardingRobot(tester);
    await robot.pump();

    await robot.restoreFromBackup();
    await robot.settleUntil(() => robot.shows(l10n.databaseImportTooNew));
    await robot.settle();

    final restored = await tester.runAsync(
      () => manager.databaseExists('phone_backup'),
    );
    expect(restored, isFalse);
    expect(prefs.getString(activeKey), isNull);
    expect(await onboardingDone(tester), isFalse);
    expect(robot.showsDialog, isFalse);
    expect(robot.showsChoices, isTrue);
    expect(robot.shows(l10n.restartRequiredTitle), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('the restore copies under the Databases page\'s import dialog, '
      'whose Cancel leaves the welcome as it was', (tester) async {
    final source = p.join(tempDir.path, 'picked', 'phone backup.db');
    await tester.runAsync(() async {
      final bytes = Uint8List(3 << 20)
        ..setRange(0, 16, 'SQLite format 3\u0000'.codeUnits);
      await Directory(p.dirname(source)).create(recursive: true);
      await File(source).writeAsBytes(bytes);
    });
    picker.nextPath = source;
    final firstChunk = Completer<void>();
    final copyGoesOn = Completer<void>();
    DatabaseManager.debugImportChunkWritten = () async {
      if (firstChunk.isCompleted) return;
      firstChunk.complete();
      await copyGoesOn.future;
    };
    final robot = OnboardingRobot(tester);
    await robot.pump();

    await robot.restoreFromBackup();
    await robot.settleUntil(() => firstChunk.isCompleted);
    await robot.settle(rounds: 2);

    final bar = tester.widget<LinearProgressIndicator>(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(LinearProgressIndicator),
      ),
    );
    expect(bar.value, closeTo(1 / 3, 0.001));
    expect(robot.shows(l10n.importingDatabase), isTrue);

    await robot.cancelDialog();
    copyGoesOn.complete();
    await robot.settleUntil(() => !robot.showsDialog);
    await robot.settle();

    final names = await tester.runAsync(() async {
      final dir = Directory(await manager.getDatabaseDirectory());
      return [await for (final e in dir.list()) p.basename(e.path)];
    });
    expect(names!.where((n) => n.startsWith('phone_backup')), isEmpty);
    expect(verified, isEmpty);
    expect(prefs.getString(activeKey), isNull);
    expect(await onboardingDone(tester), isFalse);
    expect(robot.showsChoices, isTrue);
    expect(robot.shows(l10n.importFailed), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('an unreadable file shows the error and leaves the flag unset', (
    tester,
  ) async {
    // Gone between the pick and the read: the read itself throws. Bytes that
    // are not UTF-8 are "not a backup" instead (the `.zip` case above).
    picker.nextPath = p.join(tempDir.path, 'picked', 'gone.json');
    final robot = OnboardingRobot(tester);
    await robot.pump();

    await robot.restoreFromBackup();
    await robot.settleUntil(() => robot.shows(l10n.importFailed));

    expect(robot.showsChoices, isTrue);
    expect(robot.showsDialog, isFalse);
    expect(await onboardingDone(tester), isFalse);
    expect(robot.completions, 0);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a cancelled picker leaves the page as it was', (tester) async {
    picker.nextPath = null;
    final robot = OnboardingRobot(tester);
    await robot.pump();

    await robot.restoreFromBackup();

    expect(picker.picks, 1);
    expect(robot.showsChoices, isTrue);
    expect(robot.importing, isFalse);
    expect(await onboardingDone(tester), isFalse);

    await tester.pumpWidget(const SizedBox.shrink());
  });

  group('smoke', () {
    // Measured with Roboto: the test font's square glyphs are about twice as
    // wide, and would report overflows no device shows.
    setUpAll(loadGoldenFonts);

    Future<List<FlutterErrorDetails>> pumpAt(WidgetTester tester, Size size) {
      final robot = OnboardingRobot(tester);
      return layoutErrorsDuring(
        () =>
            robot.pump(size: size, locale: const Locale('de'), textScale: 2.0),
      );
    }

    // Pinned at S0 as a fixed Column whose content, about 848 dp at de 2.0,
    // ran 116 dp past the 732 dp the surface left inside its padding (S3).
    testWidgets('de 2.0 on 360 × 780 scrolls to Restore from backup with no '
        'overflow', (tester) async {
      final robot = OnboardingRobot(tester);
      final errors = await layoutErrorsDuring(() async {
        await robot.pump(
          size: const Size(360, 780),
          locale: const Locale('de'),
          textScale: 2.0,
        );
        await robot.revealRestore();
      });

      expect(errors.map((e) => e.exceptionAsString()), isEmpty);
      expect(tester.takeException(), isNull);
      expect(robot.scrollPosition.maxScrollExtent, greaterThan(0));
      final restore = tester.getRect(
        find.bySemanticsIdentifier(SemanticsIds.onboardingRestore),
      );
      expect(restore.top, greaterThanOrEqualTo(0));
      expect(restore.bottom, lessThanOrEqualTo(780));
      final de = lookupAppLocalizations(const Locale('de'));
      expect(find.text(de.onboardingHowToHint), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('de 2.0 on 412 × 915 fits with no exception', (tester) async {
      final errors = await pumpAt(tester, const Size(412, 915));

      expect(errors.map((e) => e.exceptionAsString()), isEmpty);
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    // The scroll view keeps the page as it was where it fits: nothing to
    // scroll, the welcome block centred above the two choices.
    testWidgets('en 1.0 on 412 × 915 fits without scrolling, the how-to line '
        'under the choices', (tester) async {
      final robot = OnboardingRobot(tester);
      await robot.pump();

      expect(robot.scrollPosition.maxScrollExtent, 0);
      final restore = tester.getRect(
        find.bySemanticsIdentifier(SemanticsIds.onboardingRestore),
      );
      final hint = tester.getRect(find.text(l10n.onboardingHowToHint));
      expect(hint.top, greaterThan(restore.bottom));
      expect(hint.bottom, lessThanOrEqualTo(915));
      expect(
        find.bySemanticsIdentifier(SemanticsIds.onboardingStartFresh),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox.shrink());
    });
  });

  // The Mac's own page (`docs/macos-settings-spec.md` §7): the same two
  // choices, in one narrow column.
  group('on the Mac', () {
    setUpAll(() async {
      await loadGoldenFonts();
      await loadMacFontStandIn();
    });

    Finder startFresh() =>
        find.bySemanticsIdentifier(SemanticsIds.onboardingStartFresh);
    Finder restore() =>
        find.bySemanticsIdentifier(SemanticsIds.onboardingRestore);

    for (final locale in AppLocalizations.supportedLocales) {
      final words = lookupAppLocalizations(locale);
      for (final size in const [Size(1280, 800), Size(700, 480)]) {
        for (final zoom in const [1.0, 1.3, 2.0]) {
          testWidgets('${locale.languageCode} $zoom at ${size.width.toInt()} × '
              '${size.height.toInt()} is one column with nothing cut', (
            tester,
          ) async {
            useMacLayout(tester);
            final robot = OnboardingRobot(tester);
            final errors = await layoutErrorsDuring(
              () => robot.pump(size: size, locale: locale, textScale: zoom),
            );

            expect(errors.map((e) => e.exceptionAsString()), isEmpty);
            expect(textCuts(tester, find.byType(OnboardingPage)), isEmpty);
            expect(find.text(words.onboardingHowToHint), findsNothing);
            final column = [
              tester.getRect(find.byIcon(Icons.auto_stories)),
              tester.getRect(find.text(words.welcomeToApp)),
              tester.getRect(find.text(words.onboardingDescription)),
              tester.getRect(startFresh()),
              tester.getRect(restore()),
              tester.getRect(find.text(words.onboardingHowToHintMac)),
            ];
            for (final (index, rect) in column.indexed) {
              expect(rect.center.dx, closeTo(size.width / 2, 0.5));
              expect(rect.width, lessThanOrEqualTo(400));
              if (index > 0) {
                expect(rect.top, greaterThan(column[index - 1].bottom));
              }
            }
            for (final button in [startFresh(), restore()]) {
              expect(tester.getSize(button).width, 280);
              expect(tester.getSize(button).height, greaterThanOrEqualTo(36));
            }
            if (robot.scrollPosition.maxScrollExtent == 0) {
              expect(
                (column.first.top + column.last.bottom) / 2,
                closeTo(size.height / 2, 0.5),
              );
            } else {
              await robot.revealRestore();
              expect(
                tester.getRect(restore()).bottom,
                lessThanOrEqualTo(size.height),
              );
            }

            await tester.pumpWidget(const SizedBox.shrink());
          });
        }
      }
    }

    testWidgets('a backup being read puts a ring in the buttons\' place and '
        'moves nothing', (tester) async {
      picker.nextPath = await writeBackup(tester);
      useMacLayout(tester);
      final robot = OnboardingRobot(tester);
      await robot.pump(size: const Size(1280, 800));
      final title = tester.getRect(find.text(l10n.welcomeToApp));
      final hint = tester.getRect(find.text(l10n.onboardingHowToHintMac));
      final buttons = tester
          .getRect(startFresh())
          .expandToInclude(tester.getRect(restore()));
      expect(find.text(l10n.startFresh).hitTestable(), findsOneWidget);

      // Frames without real time: the file is not read yet, so no question
      // and no barrier is over the page.
      await tester.tap(restore());
      await tester.pump();
      await tester.pump();

      expect(robot.importing, isTrue);
      expect(robot.showsDialog, isFalse);
      for (final label in [l10n.startFresh, l10n.restoreFromBackup]) {
        expect(find.text(label).hitTestable(), findsNothing);
      }
      expect(
        tester.getCenter(find.byType(CircularProgressIndicator)),
        buttons.center,
      );
      expect(tester.getRect(find.text(l10n.welcomeToApp)), title);
      expect(tester.getRect(find.text(l10n.onboardingHowToHintMac)), hint);
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await robot.settleUntil(() => robot.showsDialog);
      await robot.settle();
      expect(robot.completions, 0);

      await robot.cancelDialog();
      expect(robot.importing, isFalse);
      expect(
        tester.getRect(startFresh()).expandToInclude(tester.getRect(restore())),
        buttons,
      );
      await robot.startFresh();
      expect(robot.completions, 1);

      await tester.pumpWidget(const SizedBox.shrink());
    });

    /// The line around [button], as it is drawn now.
    BorderSide lineOf(WidgetTester tester, Finder button) {
      final material = tester.widget<Material>(
        find.descendant(of: button, matching: find.byType(Material)).first,
      );
      return (material.shape! as OutlinedBorder).side;
    }

    final startFreshButton = find.widgetWithText(FilledButton, l10n.startFresh);
    final restoreButton = find.widgetWithText(
      OutlinedButton,
      l10n.restoreFromBackup,
    );

    /// Which of the two buttons has the keys, by its focus line.
    (bool, bool) lines(WidgetTester tester) => (
      lineOf(tester, startFreshButton).width == ShellMetrics.focusRingWidth &&
          lineOf(tester, startFreshButton).style != BorderStyle.none,
      lineOf(tester, restoreButton).width == ShellMetrics.focusRingWidth,
    );

    Future<void> press(
      WidgetTester tester,
      OnboardingRobot robot,
      LogicalKeyboardKey key,
    ) async {
      await tester.sendKeyEvent(key);
      await robot.settle();
    }

    for (final key in [
      LogicalKeyboardKey.enter,
      LogicalKeyboardKey.numpadEnter,
    ]) {
      testWidgets('${key.keyLabel} at opening starts fresh, with no line '
          'drawn', (tester) async {
        useMacLayout(tester);
        final robot = OnboardingRobot(tester);
        await robot.pump(size: const Size(1280, 800));
        expect(lines(tester), (false, false));

        await press(tester, robot, key);

        expect(robot.completions, 1);
        expect(picker.picks, 0);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('Tab goes to Start Fresh, then to Restore, and draws the line '
        'of the one that has the keys', (tester) async {
      useMacLayout(tester);
      final robot = OnboardingRobot(tester);
      await robot.pump(size: const Size(1280, 800));

      await press(tester, robot, LogicalKeyboardKey.tab);
      expect(lines(tester), (true, false));
      await press(tester, robot, LogicalKeyboardKey.tab);
      expect(lines(tester), (false, true));

      expect(robot.completions, 0);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    for (final key in [LogicalKeyboardKey.enter, LogicalKeyboardKey.space]) {
      testWidgets('${key.debugName} presses the button that has the keys', (
        tester,
      ) async {
        picker.nextPath = null;
        useMacLayout(tester);
        final robot = OnboardingRobot(tester);
        await robot.pump(size: const Size(1280, 800));

        await press(tester, robot, LogicalKeyboardKey.tab);
        await press(tester, robot, LogicalKeyboardKey.tab);
        await press(tester, robot, key);
        expect((picker.picks, robot.completions), (1, 0));

        await press(tester, robot, LogicalKeyboardKey.tab);
        expect(lines(tester), (true, false));
        await press(tester, robot, key);
        expect((picker.picks, robot.completions), (1, 1));
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    for (final (how, isCancelled) in [('cancelled', true), ('failed', false)]) {
      testWidgets('a restore that was $how gives the keys back to its button', (
        tester,
      ) async {
        picker.nextPath = isCancelled
            ? await writeBackup(tester)
            : p.join(tempDir.path, 'picked', 'gone.json');
        useMacLayout(tester);
        final robot = OnboardingRobot(tester);
        await robot.pump(size: const Size(1280, 800));
        await press(tester, robot, LogicalKeyboardKey.tab);
        await press(tester, robot, LogicalKeyboardKey.tab);
        await press(tester, robot, LogicalKeyboardKey.space);
        if (isCancelled) {
          await robot.settleUntil(() => robot.showsDialog);
          await press(tester, robot, LogicalKeyboardKey.escape);
          expect(robot.showsDialog, isFalse);
        } else {
          await robot.settleUntil(() => robot.shows(l10n.importFailed));
        }
        await robot.settleUntil(() => !robot.importing);
        await robot.settle();

        expect(lines(tester), (false, true));
        picker.nextPath = null;
        await press(tester, robot, LogicalKeyboardKey.enter);
        expect((picker.picks, robot.completions), (2, 0));
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }

    testWidgets('a column taller than the window shows its scrollbar at rest, '
        'and one that fits shows none', (tester) async {
      useMacLayout(tester);
      final robot = OnboardingRobot(tester);
      await robot.pump(
        size: const Size(700, 480),
        locale: const Locale('de'),
        textScale: 2.0,
      );
      await robot.settle();
      expect(robot.scrollPosition.pixels, 0);
      expect(robot.scrollPosition.maxScrollExtent, greaterThan(0));
      // The one `CustomPaint` of the bar paints its thumb, and only then.
      final bar = find.descendant(
        of: find.byType(Scrollbar),
        matching: find.byType(CustomPaint),
      );
      expect(find.byType(Scrollbar), findsOneWidget);
      expect(bar.first, paints..rrect());

      await robot.pump(size: const Size(700, 480));
      await robot.settle();
      expect(robot.scrollPosition.maxScrollExtent, 0);
      expect(bar.first, isNot(paints..rrect()));
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('a button reached by Tab is in sight with its line', (
      tester,
    ) async {
      const window = Size(700, 480);
      useMacLayout(tester);
      final robot = OnboardingRobot(tester);
      await robot.pump(
        size: window,
        locale: const Locale('de'),
        textScale: 2.0,
      );
      // The filled button's line: 2 wide, its middle 2 outside the button.
      const line = 4.0;
      for (final button in [startFresh(), restore(), startFresh()]) {
        await press(tester, robot, LogicalKeyboardKey.tab);
        final rect = tester.getRect(button).inflate(line);
        expect(rect.top, greaterThanOrEqualTo(0));
        expect(rect.bottom, lessThanOrEqualTo(window.height));
      }
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
