import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/vocabularies.dart';
import 'package:anta/database/database.dart';
import 'package:anta/services/vocabulary_service.dart';

import '../database/support/db_test_support.dart';

/// The workflow layer: turning a block of typed lines into terms, publishing
/// the synchronous facade the editor reads, and surviving a backup round-trip.
void main() {
  late AppDatabase db;
  late VocabularyService service;

  setUp(() async {
    db = await openTestDatabase();
    VocabularyService.reset();
    service = await VocabularyService.forTesting(db);
  });

  tearDown(() async {
    VocabularyService.reset();
    await db.close();
  });

  group('parseTerms', () {
    test('trims lines and drops blanks', () {
      const raw = '  Bench Press \n\n\tDeadlift\n   \nSquat\n';

      expect(VocabularyService.parseTerms(raw), [
        'Bench Press',
        'Deadlift',
        'Squat',
      ]);
    });

    test('drops duplicates folded, keeping the first spelling', () {
      const raw = 'Bench Press\nbench press\nBENCH PRESS\nDeadlift';

      expect(VocabularyService.parseTerms(raw), ['Bench Press', 'Deadlift']);
    });

    test('treats diacritic variants as the same term', () {
      const raw = 'Împins\nimpins';

      expect(VocabularyService.parseTerms(raw), ['Împins']);
    });

    test('round-trips through formatTerms', () {
      const terms = ['Bench Press', 'Deadlift'];

      expect(
        VocabularyService.parseTerms(VocabularyService.formatTerms(terms)),
        terms,
      );
    });

    test('an empty block is no terms, not one blank term', () {
      expect(VocabularyService.parseTerms('   \n\n'), isEmpty);
    });

    test('keeps section headers as lines of their own', () {
      const raw = ';; Chest\nBench Press\n\n;; Legs\nSquat';

      expect(VocabularyService.parseTerms(raw), [
        ';; Chest',
        'Bench Press',
        ';; Legs',
        'Squat',
      ]);
    });

    test('a header round-trips through formatTerms unchanged', () {
      const lines = [';; Chest', 'Bench Press'];

      expect(
        VocabularyService.parseTerms(VocabularyService.formatTerms(lines)),
        lines,
      );
    });
  });

  group('the published facade', () {
    test('carries enabled terms, pre-folded, in list order', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Împins la piept', 'Deadlift'],
      );

      final candidates = Vocabularies.candidates;
      expect(
        [for (final c in candidates) c.term],
        ['Împins la piept', 'Deadlift'],
      );
      expect(candidates.first.foldedTerm, 'impins la piept');
      expect(candidates.first.vocabularyName, 'Exercises');
      expect(Vocabularies.hasCandidates, isTrue);
    });

    test('a term two rows hold is offered once', () async {
      // The merge-created pair the phase record §8 accepts: this device had
      // "Bench Press", a pull brought the other device's "bench press".
      // Offering both would show the same suggestion twice (A1b review R35).
      await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press', 'bench press', 'Deadlift'],
      );

      expect(service.vocabularies.single.items, hasLength(3));
      expect(
        [for (final c in Vocabularies.candidates) c.term],
        ['Bench Press', 'Deadlift'],
      );
    });

    test('section headers organise the list but are never suggested', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const [';; Chest', 'Bench Press', ';; Legs', 'Squat'],
      );

      // The headers are stored — they have to survive an edit round-trip.
      final stored = service.vocabularies.single;
      expect(stored.terms, [';; Chest', 'Bench Press', ';; Legs', 'Squat']);
      expect(stored.items, hasLength(4));

      // But they are structure, not content.
      expect(stored.termCount, 2);
      expect(
        [for (final c in Vocabularies.candidates) c.term],
        ['Bench Press', 'Squat'],
      );
    });

    test('a list of only headers offers nothing', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const [';; Chest', ';; Legs'],
      );

      expect(Vocabularies.candidates, isEmpty);
      expect(Vocabularies.hasCandidates, isFalse);
      expect(service.vocabularies.single.termCount, 0);
    });

    test(
      'a disabled list contributes no candidates but stays listed',
      () async {
        final created = await service.createVocabulary(
          name: 'Exercises',
          terms: const ['Bench Press'],
        );

        await service.setEnabled(created.id, false);

        expect(Vocabularies.candidates, isEmpty);
        expect(Vocabularies.all, hasLength(1));
        expect(Vocabularies.all.single.isEnabled, isFalse);
        expect(Vocabularies.all.single.items, hasLength(1));
      },
    );

    test(
      'resolves a placeholder name, tolerating singular and plural',
      () async {
        await service.createVocabulary(
          name: 'Exercises',
          terms: const ['Bench Press'],
        );

        expect(Vocabularies.byName('Exercises')?.name, 'Exercises');
        expect(Vocabularies.byName('exercise')?.name, 'Exercises');
        expect(Vocabularies.byName('  EXERCISES  ')?.name, 'Exercises');
        expect(Vocabularies.byName('meals'), isNull);
        expect(Vocabularies.byName(''), isNull);
      },
    );

    test('a disabled list never resolves by name', () async {
      final created = await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press'],
      );
      await service.setEnabled(created.id, false);

      expect(Vocabularies.byName('exercises'), isNull);
    });

    test('resolves a trigger scope by folded prefix', () async {
      final exercises = await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press'],
      );
      await service.createVocabulary(name: 'Push Day', terms: const ['Dips']);

      expect(Vocabularies.idsForScopeTokens(['exer']), {exercises.id});
      expect(Vocabularies.idsForScopeTokens(['EXERCISES']), {exercises.id});
      expect(Vocabularies.idsForScopeTokens(['  exer  ']), {exercises.id});
      // A multi-word list is reachable by its first word.
      expect(Vocabularies.idsForScopeTokens(['push']), hasLength(1));
    });

    test('a scope token keeps the placeholder plural tolerance', () async {
      final created = await service.createVocabulary(
        name: 'Exercise',
        terms: const ['Bench Press'],
      );

      expect(Vocabularies.idsForScopeTokens(['exercises']), {created.id});
    });

    test(
      'several tokens union, and one token may name several lists',
      () async {
        final exercises = await service.createVocabulary(
          name: 'Exercises',
          terms: const ['Bench Press'],
        );
        final meals = await service.createVocabulary(
          name: 'Meals',
          terms: const ['Oats'],
        );
        final everyone = await service.createVocabulary(
          name: 'Everyone',
          terms: const ['Ana'],
        );

        expect(Vocabularies.idsForScopeTokens(['exercises', 'meals']), {
          exercises.id,
          meals.id,
        });
        // "e" is a prefix of both "Exercises" and "Everyone" — the union is the
        // scope, not an ambiguity to reject.
        expect(Vocabularies.idsForScopeTokens(['e']), {
          exercises.id,
          everyone.id,
        });
      },
    );

    test('a scope resolves to nothing rather than guessing', () async {
      final created = await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press'],
      );
      await service.createVocabulary(name: 'Meals', terms: const ['Oats']);
      await service.setEnabled(created.id, false);

      // Disabled lists never resolve, and neither does a token naming none.
      expect(Vocabularies.idsForScopeTokens(['exercises']), isEmpty);
      expect(Vocabularies.idsForScopeTokens(['zzz']), isEmpty);
      expect(Vocabularies.idsForScopeTokens(['   ']), isEmpty);
      expect(Vocabularies.idsForScopeTokens(const []), isEmpty);
    });

    test('reset clears the facade so a closed database cannot leak', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press'],
      );

      VocabularyService.reset();

      expect(Vocabularies.candidates, isEmpty);
      expect(Vocabularies.all, isEmpty);
      expect(Vocabularies.hasCandidates, isFalse);
    });
  });

  group('mutations', () {
    test('an edit replaces name, terms and enabled state together', () async {
      final created = await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press', 'Deadlift'],
      );

      await service.updateVocabulary(
        id: created.id,
        name: 'Lifts',
        terms: const ['Deadlift', 'Squat'],
        isEnabled: false,
      );

      final stored = service.vocabularies.single;
      expect(stored.name, 'Lifts');
      expect(stored.isEnabled, isFalse);
      expect(stored.terms, ['Deadlift', 'Squat']);
    });

    test('deleting removes it from the facade', () async {
      final created = await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press'],
      );

      await service.deleteVocabulary(created.id);

      expect(service.vocabularies, isEmpty);
      expect(Vocabularies.candidates, isEmpty);
    });

    test('reorder changes which list wins a tie', () async {
      final first = await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Row'],
      );
      final second = await service.createVocabulary(
        name: 'Meals',
        terms: const ['Rice'],
      );

      await service.reorder([second.id, first.id]);

      expect(
        [for (final v in service.vocabularies) v.name],
        ['Meals', 'Exercises'],
      );
      expect(Vocabularies.candidates.first.vocabularyName, 'Meals');
    });
  });

  group('only by name', () {
    Future<VocabularyRow> stored(String id) =>
        (db.select(db.vocabularies)..where((t) => t.id.equals(id))).getSingle();

    Future<List<SyncOutboxRow>> queued() => (db.select(
      db.syncOutbox,
    )..where((o) => o.syncedTable.equals('vocabularies'))).get();

    test('a new list is offered everywhere unless created otherwise', () async {
      final plain = await service.createVocabulary(name: 'Exercises');
      final named = await service.createVocabulary(
        name: 'People',
        byNameOnly: true,
      );

      expect(plain.byNameOnly, isFalse);
      expect(named.byNameOnly, isTrue);
      expect((await stored(named.id)).byNameOnly, isTrue);
      expect(Vocabularies.byId(named.id)!.byNameOnly, isTrue);
    });

    test('setByNameOnly stamps the row as setEnabled does, queues it and '
        'publishes it', () async {
      final created = await service.createVocabulary(
        name: 'Numbers',
        terms: const ['5x5'],
      );
      final before = await stored(created.id);
      await db.syncOutboxDao.clear();

      await service.setByNameOnly(created.id, true);

      final after = await stored(created.id);
      expect(after.byNameOnly, isTrue);
      expect(after.version, before.version + 1);
      expect(after.hlcTimestamp.compareTo(before.hlcTimestamp), greaterThan(0));
      expect(after.deviceId, 'test-device');
      expect(after.createdAt, before.createdAt);
      final entry = (await queued()).single;
      expect(entry.rowKey, created.id);
      expect(entry.hlc, after.hlcTimestamp);
      expect(service.vocabularies.single.byNameOnly, isTrue);
      expect(Vocabularies.byId(created.id)!.byNameOnly, isTrue);
      expect(service.vocabularies.single.terms, ['5x5']);

      await service.setByNameOnly(created.id, false);
      expect(service.vocabularies.single.byNameOnly, isFalse);
      expect((await stored(created.id)).version, before.version + 2);
    });

    test('setting the flag it already holds writes nothing', () async {
      final created = await service.createVocabulary(
        name: 'People',
        byNameOnly: true,
      );
      final before = await stored(created.id);
      await db.syncOutboxDao.clear();

      await service.setByNameOnly(created.id, true);

      expect(await stored(created.id), before);
      expect(await queued(), isEmpty);
    });

    test('an edit carries the flag with name, terms and switch, and one '
        'that leaves it out keeps it', () async {
      final created = await service.createVocabulary(
        name: 'People',
        terms: const ['Ana'],
      );

      await service.updateVocabulary(
        id: created.id,
        name: 'Clients',
        terms: const ['Ana', 'Dan'],
        isEnabled: true,
        byNameOnly: true,
      );
      expect(service.vocabularies.single.byNameOnly, isTrue);
      expect(service.vocabularies.single.name, 'Clients');

      await service.updateVocabulary(
        id: created.id,
        name: 'Clients',
        terms: const ['Ana', 'Dan', 'Eva'],
        isEnabled: false,
      );
      final kept = service.vocabularies.single;
      expect(kept.byNameOnly, isTrue);
      expect(kept.isEnabled, isFalse);
      expect(kept.terms, ['Ana', 'Dan', 'Eva']);
    });

    test('re-saving an untouched list writes nothing, the flag passed or '
        'not', () async {
      final created = await service.createVocabulary(
        name: 'People',
        terms: const ['Ana', 'Dan'],
        byNameOnly: true,
      );
      final list = await stored(created.id);
      final items = await db.vocabularyDao.getAllItems();
      await db.syncOutboxDao.clear();

      await service.updateVocabulary(
        id: created.id,
        name: 'People',
        terms: const ['Ana', 'Dan'],
        isEnabled: true,
        byNameOnly: true,
        snapshot: const ['Ana', 'Dan'],
      );
      await service.updateVocabulary(
        id: created.id,
        name: 'People',
        terms: const ['Ana', 'Dan'],
        isEnabled: true,
        snapshot: const ['Ana', 'Dan'],
      );

      expect(await stored(created.id), list);
      expect(await db.vocabularyDao.getAllItems(), items);
      expect(await db.select(db.syncOutbox).get(), isEmpty);
    });
  });

  group('backup', () {
    test('export/import round-trips lists with their terms', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press', 'Deadlift'],
      );
      final disabled = await service.createVocabulary(
        name: 'Meals',
        terms: const ['Oats'],
      );
      await service.setEnabled(disabled.id, false);

      final exported = await service.exportData();
      await service.importData(exported);

      final restored = service.vocabularies;
      expect([for (final v in restored) v.name], ['Exercises', 'Meals']);
      expect(restored.first.terms, ['Bench Press', 'Deadlift']);
      expect(restored.last.isEnabled, isFalse);
      expect(restored.last.terms, ['Oats']);
    });

    test('a list offered only by name keeps the flag through export and '
        'import', () async {
      await service.createVocabulary(name: 'Exercises', terms: const ['Row']);
      await service.createVocabulary(
        name: 'People',
        terms: const ['Ana'],
        byNameOnly: true,
      );

      final exported = await service.exportData();
      expect(
        [for (final entry in exported) entry['byNameOnly']],
        [false, true],
      );
      await service.importData(exported);

      expect(
        [for (final v in service.vocabularies) v.byNameOnly],
        [false, true],
      );
      expect(
        [
          for (final row in await db.vocabularyDao.getAllVocabularies())
            row.byNameOnly,
        ],
        [false, true],
      );
    });

    test('a backup written before the flag imports every list offered '
        'everywhere', () async {
      await service.createVocabulary(name: 'Stale', byNameOnly: true);

      final skipped = await service.importData([
        {
          'id': 'v1',
          'name': 'Exercises',
          'isEnabled': true,
          'sortOrder': 0,
          'createdAtMs': 1700000000000,
          'updatedAtMs': 1700000000000,
          'items': [
            {'id': 'i1', 'term': 'Squat', 'sortOrder': 0},
          ],
        },
        {'id': 'v2', 'name': 'Meals', 'isEnabled': false, 'sortOrder': 1},
      ]);

      expect(skipped, 0);
      final restored = service.vocabularies;
      expect([for (final v in restored) v.name], ['Exercises', 'Meals']);
      expect([for (final v in restored) v.byNameOnly], [false, false]);
      expect(restored.first.terms, ['Squat']);
      expect(restored.last.isEnabled, isFalse);
    });

    test('import replaces rather than merges', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press'],
      );
      final exported = await service.exportData();
      await service.createVocabulary(name: 'Meals', terms: const ['Oats']);

      await service.importData(exported);

      expect([for (final v in service.vocabularies) v.name], ['Exercises']);
    });

    test('malformed rows are skipped, not fatal', () async {
      await service.importData([
        'not a map',
        {'name': 'No id'},
        {'id': 'v1', 'name': 'Exercises', 'items': 'not a list'},
        {
          'id': 'v2',
          'name': 'Meals',
          'items': [
            {'term': '   '},
            {'term': 'Oats'},
          ],
        },
      ]);

      final names = [for (final v in service.vocabularies) v.name];
      expect(names, ['Exercises', 'Meals']);
      expect(service.vocabularies.first.terms, isEmpty);
      expect(service.vocabularies.last.terms, ['Oats']);
    });

    test('clearAllForImport empties both tables', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press'],
      );

      await service.clearAllForImport();

      expect(service.vocabularies, isEmpty);
      expect(await db.vocabularyDao.getAllItems(), isEmpty);
    });
  });

  group('the changes signal', () {
    test('fires after a reload, with the rows merged beneath read', () async {
      final names = <List<String>>[];
      final subscription = service.changes.listen(
        (_) => names.add([for (final v in service.vocabularies) v.name]),
      );
      addTearDown(subscription.cancel);
      // A sync pull wrote the row beneath the service.
      await db.vocabularyDao.importVocabulary(
        VocabulariesCompanion(
          id: const Value('v1'),
          name: const Value('Exercises'),
          createdAt: Value(DateTime.utc(2026, 1, 1)),
          updatedAt: Value(DateTime.utc(2026, 1, 1)),
        ),
      );

      await service.reload();
      await pumpEventQueue();

      expect(names, [
        ['Exercises'],
      ]);
    });

    test(
      'fires after an import and a clear, never after its own writes',
      () async {
        var fired = 0;
        final subscription = service.changes.listen((_) => fired++);
        addTearDown(subscription.cancel);

        final created = await service.createVocabulary(name: 'Exercises');
        await service.setEnabled(created.id, false);
        await service.deleteVocabulary(created.id);
        await pumpEventQueue();
        expect(fired, 0);

        await service.importData(await service.exportData());
        await service.clearAllForImport();
        await pumpEventQueue();
        expect(fired, 2);
      },
    );
  });
}
