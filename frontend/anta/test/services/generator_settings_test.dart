import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/generator_config.dart';
import 'package:anta/services/settings_service.dart';

import '../database/support/db_test_support.dart';

void main() {
  late AppDatabase db;
  late SettingsService settings;

  setUp(() async {
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
  });

  tearDown(() async {
    SettingsService.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    await db.close();
  });

  group('the stored config', () {
    test('is a fresh one until a sheet was left', () async {
      expect(await settings.getGeneratorConfig(), GeneratorConfig.fresh);
    });

    test('comes back as it was left', () async {
      const config = GeneratorConfig(
        beforeText: '- [ ] ',
        count: 3,
        weekdays: {DateTime.monday},
        counters: [CounterBinding(counterId: 'a', op: CounterOp.decrement)],
      );
      await settings.setGeneratorConfig(config);
      expect(await settings.getGeneratorConfig(), config);
    });

    test('is a fresh one when the row cannot be read', () async {
      for (final raw in ['', '{not json', '[1]', 'null']) {
        await db.userSettingsDao.setValue(SettingsKeys.generatorConfig, raw);
        expect(
          await settings.getGeneratorConfig(),
          GeneratorConfig.fresh,
          reason: raw,
        );
      }
    });
  });

  group('the line limit', () {
    test('offers its default, and nothing the bounds would change', () {
      const choices = SettingsKeys.generatorMaxLinesChoices;
      expect(choices, contains(SettingsKeys.defaultGeneratorMaxLines));
      expect(
        choices,
        everyElement(
          inInclusiveRange(
            SettingsKeys.minGeneratorMaxLines,
            SettingsKeys.maxGeneratorMaxLines,
          ),
        ),
      );
    });

    test('is 100 until chosen, then what was chosen', () async {
      expect(await settings.getGeneratorMaxLines(), 100);
      for (final choice in SettingsKeys.generatorMaxLinesChoices) {
        await settings.setGeneratorMaxLines(choice);
        expect(await settings.getGeneratorMaxLines(), choice);
      }
    });

    test('is clamped when written', () async {
      await settings.setGeneratorMaxLines(0);
      expect(
        await db.userSettingsDao.getValue(SettingsKeys.generatorMaxLines),
        '1',
      );
      await settings.setGeneratorMaxLines(5000);
      expect(
        await db.userSettingsDao.getValue(SettingsKeys.generatorMaxLines),
        '1000',
      );
    });

    test('is clamped when read', () async {
      for (final (raw, read) in [('-5', 1), ('99999', 1000), ('many', 100)]) {
        await db.userSettingsDao.setValue(SettingsKeys.generatorMaxLines, raw);
        expect(await settings.getGeneratorMaxLines(), read, reason: raw);
      }
    });
  });
}
