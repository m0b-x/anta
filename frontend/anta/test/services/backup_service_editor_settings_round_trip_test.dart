// An isolate-backed file database: the calendar round trip's slowest case
// ran 14 s in its own file and past 30 s under whole-suite load.
@Timeout(Duration(minutes: 2))
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/constants/label_appearance.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/constants/vocabularies.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/label_style.dart';
import 'package:anta/services/backup_service.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/label_appearance_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/vocabulary_service.dart';

import 'support/backup_archive.dart';

/// Which surface a note opens on is now two settings — live rendering, and
/// whether the deprecated preview exists at all — and both were outside the
/// backup's settings allow-list. A key that is not in that list is dropped
/// silently: the restore succeeds, nothing warns, and the user finds the
/// editor behaving like a fresh install.
///
/// The wipe between export and import is what makes this a round trip rather
/// than a smoke test — writing the *opposite* values back means an import
/// that never touched these keys leaves the assertions failing rather than
/// passing on leftovers.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_backup_editor');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    GetIt.I.registerSingleton<CounterService>(
      await CounterService.getInstance(),
    );
  });

  tearDownAll(() async {
    await GetIt.I.reset();
    await (await AppDatabase.getInstance()).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  test(
    'live rendering and preview mode survive an export/import round trip',
    () async {
      final settings = await SettingsService.getInstance();
      // Both flipped away from their defaults: the export has to carry the
      // value, not the absence of one.
      await settings.setLiveMarkdownRendering(false);
      await settings.setPreviewModeEnabled(true);

      final backup = await BackupService.getInstance();
      final exported = await exportBackupArchive();
      final exportedSettings = exported['settings'] as Map<String, dynamic>;

      expect(exportedSettings[SettingsKeys.liveMarkdownRendering], 'false');
      expect(exportedSettings[SettingsKeys.previewModeEnabled], 'true');

      final json = jsonEncode(exported);

      await settings.setLiveMarkdownRendering(true);
      await settings.setPreviewModeEnabled(false);

      final result = await backup.importFromJson(json);
      expect(result.success, isTrue, reason: 'error: ${result.error}');

      SettingsService.reset();
      DatabaseLifecycle.notifyDatabaseSwitching();
      final restored = await SettingsService.getInstance();

      expect(await restored.getLiveMarkdownRendering(), isFalse);
      expect(await restored.getPreviewModeEnabled(), isTrue);
    },
  );

  test('the Mac\'s text zoom is kept, and is no part of the archive', () async {
    final settings = await SettingsService.getInstance();
    expect(await settings.getMacTextZoom(), 1.0);
    await settings.setMacTextZoom(1.3);
    expect(await settings.getMacTextZoom(), 1.3);

    final exported = await exportBackupArchive();
    expect(
      (exported['settings'] as Map<String, dynamic>).keys,
      isNot(contains(SettingsKeys.macTextZoom)),
    );
  });

  test('the label style survives an export/import round trip', () async {
    // Both the facade and the singleton are process-global, and this case
    // deliberately leaves them on the stripe: without this the next test in
    // the file — and the next file in the shard — inherits a browser it
    // never asked for and a service bound to this test's database.
    addTearDown(() {
      LabelAppearanceService.reset();
      LabelAppearance.style.value = LabelStyle.dot;
    });
    final settings = await SettingsService.getInstance();
    await settings.setLabelStyle(LabelStyle.stripe);

    final backup = await BackupService.getInstance();
    final exported = await exportBackupArchive();
    final exportedSettings = exported['settings'] as Map<String, dynamic>;

    expect(
      exportedSettings[SettingsKeys.labelStyle],
      LabelStyle.stripe.name,
      reason: 'a key outside the allow-list is dropped without a warning',
    );

    final json = jsonEncode(exported);
    await settings.setLabelStyle(LabelStyle.dot);
    LabelAppearanceService.reset();
    await LabelAppearanceService.getInstance();
    expect(LabelAppearance.style.value, LabelStyle.dot);

    final result = await backup.importFromJson(json);
    expect(result.success, isTrue, reason: 'error: ${result.error}');

    expect(
      LabelAppearance.style.value,
      LabelStyle.stripe,
      reason: 'a restore republishes the style to the rows on screen',
    );

    SettingsService.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    final restored = await SettingsService.getInstance();

    expect(await restored.getLabelStyle(), LabelStyle.stripe);
  });

  test('unpinned undo and redo survive an export/import round trip', () async {
    final settings = await SettingsService.getInstance();
    await settings.setToolbarUndoRedoPinned(false);

    final backup = await BackupService.getInstance();
    final exported = await exportBackupArchive();
    final exportedSettings = exported['settings'] as Map<String, dynamic>;
    expect(
      exportedSettings[SettingsKeys.toolbarUndoRedoPinned],
      'false',
      reason: 'a key outside the allow-list is dropped without a warning',
    );

    final json = jsonEncode(exported);
    await settings.setToolbarUndoRedoPinned(true);

    final result = await backup.importFromJson(json);
    expect(result.success, isTrue, reason: 'error: ${result.error}');

    SettingsService.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    final restored = await SettingsService.getInstance();

    expect(await restored.getToolbarUndoRedoPinned(), isFalse);
    await restored.setToolbarUndoRedoPinned(
      SettingsKeys.defaultToolbarUndoRedoPinned,
    );
  });

  test('a backup written before these keys existed still imports', () async {
    final backup = await BackupService.getInstance();
    final exported = await exportBackupArchive();
    final settingsMap =
        Map<String, dynamic>.from(exported['settings'] as Map<String, dynamic>)
          ..remove(SettingsKeys.liveMarkdownRendering)
          ..remove(SettingsKeys.previewModeEnabled);
    final older = Map<String, dynamic>.from(exported)
      ..['settings'] = settingsMap;

    SettingsService.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    final settings = await SettingsService.getInstance();
    await settings.setPreviewModeEnabled(true);

    final result = await backup.importFromJson(jsonEncode(older));

    expect(result.success, isTrue, reason: 'error: ${result.error}');
    expect(
      await settings.getPreviewModeEnabled(),
      isTrue,
      reason: 'an absent key must leave the current value alone, not reset it',
    );
  });

  test('the learned vocabulary order travels as a setting, and the bar reads '
      'the restored one', () async {
    addTearDown(VocabularyService.reset);
    final vocabulary = await VocabularyService.getInstance();
    await vocabulary.createVocabulary(
      name: 'Exercises',
      terms: const ['Bench Press', 'Deadlift'],
    );
    VocabularyService.recordPick(
      'dl',
      Vocabularies.candidates.firstWhere((c) => c.term == 'Deadlift'),
    );
    await vocabulary.learningWritten;
    final db = await AppDatabase.getInstance();
    final learned = await SettingsService.vocabularyLearningOf(db);
    expect(learned, isNotNull);

    final backup = await BackupService.getInstance();
    final exported = await exportBackupArchive();
    // The archive helper's settings list is the retired exporter's, which
    // predates the key; an archive holding it is read like any setting.
    (exported['settings']
            as Map<String, dynamic>)[SettingsKeys.vocabularyLearning] =
        learned;
    final json = jsonEncode(exported);

    await VocabularyService.forgetLearning();
    expect(Vocabularies.usage, isNull);

    final result = await backup.importFromJson(json);
    expect(result.success, isTrue, reason: 'error: ${result.error}');

    expect(await SettingsService.vocabularyLearningOf(db), learned);
    expect(
      Vocabularies.usage?.pickFor('dl'),
      'deadlift',
      reason: 'the open service reads the restored value after the commit',
    );
  });
}
