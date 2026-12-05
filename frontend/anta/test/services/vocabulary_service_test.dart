import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/vocabularies.dart';
import 'package:anta/database/database.dart';
import 'package:anta/services/vocabulary_service.dart';
import 'package:anta/utils/vocabulary_matcher.dart';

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

    test('a term is a duplicate by its text, the first line with its tail '
        'winning', () {
      const raw =
          'Bench Press\nbench press ;; bp\nDeadlift ;; dl\nDEADLIFT\n'
          'Squat ;; sq\nSquat ;; back squat';

      expect(VocabularyService.parseTerms(raw), [
        'Bench Press',
        'Deadlift ;; dl',
        'Squat ;; sq',
      ]);
    });

    test('a heading is a duplicate by its label, apart from the terms', () {
      const raw = ';; Legs\nSquat\n;; legs ;; off\nLunge\nLegs';

      expect(VocabularyService.parseTerms(raw), [
        ';; Legs',
        'Squat',
        'Lunge',
        'Legs',
      ]);
    });

    test('keeps a kept line as typed, trimmed only', () {
      const raw = '  Bench Press;;bp ,FLAT  \n;;Cardio;;OFF';

      expect(VocabularyService.parseTerms(raw), [
        'Bench Press;;bp ,FLAT',
        ';;Cardio;;OFF',
      ]);
    });

    test('formatTerms puts a blank line before each heading but the first '
        'line', () {
      expect(
        VocabularyService.formatTerms(const [
          'Plank',
          ';; Chest',
          'Bench Press',
          ';; Legs ;; off',
          ';; Back',
          'Row',
        ]),
        'Plank\n\n;; Chest\nBench Press\n\n;; Legs ;; off\n\n;; Back\nRow',
      );
      expect(
        VocabularyService.formatTerms(const [';; Chest', 'Bench Press']),
        ';; Chest\nBench Press',
      );
    });

    test('the round trip through the blank lines is stable', () {
      const lines = [
        ';; Chest',
        'Bench Press ;; bp',
        ';; Cardio ;; off',
        'Rowing',
        ';; Legs',
        'Squat',
      ];
      final text = VocabularyService.formatTerms(lines);

      expect(VocabularyService.parseTerms(text), lines);
      expect(
        VocabularyService.formatTerms(VocabularyService.parseTerms(text)),
        text,
      );
    });
  });

  group('parseTerms spares the lines the list already held', () {
    List<String> reopened(List<String> stored) => VocabularyService.parseTerms(
      VocabularyService.formatTerms(stored),
      stored: stored,
    );

    test('a stored line is kept beside another of the same meaning', () {
      const terms = ['Squat', 'Squat ;; sq', 'Lunge'];
      const headings = [
        ';; Legs',
        'Squat',
        ';;Legs',
        ';; Legs ;; off',
        'Lunge',
      ];

      expect(reopened(terms), terms);
      expect(reopened(headings), headings);
    });

    test('a typed line gives way to a stored one below it', () {
      const stored = [';; Legs', 'Squat ;; sq', 'Lunge'];

      expect(
        VocabularyService.parseTerms(
          'SQUAT\n;; legs ;; off\n;; Legs\nSquat ;; sq\nLunge',
          stored: stored,
        ),
        stored,
      );
    });

    test('a typed line gives way to a stored one above it', () {
      const stored = [';; Legs', 'Squat ;; sq', 'Lunge'];

      expect(
        VocabularyService.parseTerms(
          ';; Legs\nSquat ;; sq\nLunge\nsquat ;; back\n;;LEGS',
          stored: stored,
        ),
        stored,
      );
    });

    test('among typed lines the first still wins', () {
      expect(
        VocabularyService.parseTerms(
          'Lunge\nSquat ;; sq\nsquat\nSQUAT ;; back',
          stored: const ['Lunge'],
        ),
        ['Lunge', 'Squat ;; sq'],
      );
    });

    test('two identical stored lines still collapse to one', () {
      expect(reopened(const ['Squat', 'Lunge', 'Squat']), ['Squat', 'Lunge']);
      expect(reopened(const ['Bench Press', 'bench press']), ['Bench Press']);
    });

    test('a stored line is matched trimmed and folded', () {
      // `squat ;; SQ` is the stored line by its key, so it claims the term
      // and the typed `Squat` above it gives way.
      expect(
        VocabularyService.parseTerms(
          'Squat\nsquat ;; SQ',
          stored: const ['  Squat ;; sq '],
        ),
        ['squat ;; SQ'],
      );
    });

    // Lists an older build saved, or a merge filled: opening one and saving
    // it untouched must not tombstone a row or move a version, anywhere.
    const lists = [
      ['Squat', 'Squat ;; sq', 'Lunge', 'Deadlift'],
      [';; Legs', 'Squat', ';;Legs', 'Lunge'],
      [';; Cardio ;; off', 'Run', ';; Legs', 'Squat', ';; cardio', 'Bike'],
      [';;;; Chest ;;;;', 'Bench', ';;;;;; Legs ;;;;;;', 'Squat'],
    ];
    for (final lines in lists) {
      test('opening and saving ${lines.join(' | ')} writes nothing', () async {
        final created = await service.createVocabulary(
          name: 'Exercises',
          terms: lines,
        );
        final list = service.vocabularies.single;
        final items = await db.vocabularyDao.getAllItems();
        await db.syncOutboxDao.clear();

        await service.updateVocabulary(
          id: created.id,
          name: list.name,
          terms: VocabularyService.parseTerms(
            VocabularyService.formatTerms(list.terms),
            stored: list.terms,
          ),
          isEnabled: list.isEnabled,
          snapshot: list.terms,
        );

        expect(service.vocabularies.single.terms, lines);
        expect(await db.vocabularyDao.getAllItems(), items);
        expect(await db.select(db.syncOutbox).get(), isEmpty);
      });
    }
  });

  group('the published facade', () {
    Set<String> scopeIds(List<String> tokens) =>
        Vocabularies.scopeForTokens(tokens).listIds;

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

      expect(scopeIds(['exer']), {exercises.id});
      expect(scopeIds(['EXERCISES']), {exercises.id});
      expect(scopeIds(['  exer  ']), {exercises.id});
      // A multi-word list is reachable by its first word.
      expect(scopeIds(['push']), hasLength(1));
    });

    test('a scope token keeps the placeholder plural tolerance', () async {
      final created = await service.createVocabulary(
        name: 'Exercise',
        terms: const ['Bench Press'],
      );

      expect(scopeIds(['exercises']), {created.id});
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

        expect(scopeIds(['exercises', 'meals']), {exercises.id, meals.id});
        // "e" is a prefix of both "Exercises" and "Everyone" — the union is the
        // scope, not an ambiguity to reject.
        expect(scopeIds(['e']), {exercises.id, everyone.id});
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
      expect(scopeIds(['exercises']), isEmpty);
      expect(scopeIds(['zzz']), isEmpty);
      expect(scopeIds(['   ']), isEmpty);
      expect(scopeIds(const []), isEmpty);
    });

    test('a candidate is the line\'s text and carries its keywords', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Bench Press ;; bp, Flat Bench', 'Deadlift'],
      );

      final bench = Vocabularies.candidates.first;
      expect(bench.term, 'Bench Press');
      expect(bench.foldedTerm, 'bench press');
      expect([for (final k in bench.keywords) k.folded], ['bp', 'flat bench']);
      expect(bench.keywords.last.wordStarts, [0, 5]);
      expect(Vocabularies.candidates.last.keywords, isEmpty);
    });

    test('sections are published with keys unique across the lists', () async {
      final exercises = await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Plank', ';; Chest', 'Bench Press', ';; Legs', 'Squat'],
      );
      final meals = await service.createVocabulary(
        name: 'Meals',
        terms: const [';; Breakfast', 'Oats'],
      );

      expect(
        [
          for (final s in Vocabularies.sections)
            (s.key, s.vocabularyId, s.label, s.foldedLabel),
        ],
        [
          (0, exercises.id, 'Chest', 'chest'),
          (1, exercises.id, 'Legs', 'legs'),
          (2, meals.id, 'Breakfast', 'breakfast'),
        ],
      );
      expect(
        [
          for (final c in Vocabularies.candidates)
            (c.term, c.sectionKey, c.sectionLabel),
        ],
        [
          ('Plank', -1, ''),
          ('Bench Press', 0, 'Chest'),
          ('Squat', 1, 'Legs'),
          ('Oats', 2, 'Breakfast'),
        ],
      );
      expect(Vocabularies.sectionByKey(1)?.label, 'Legs');
      expect(Vocabularies.sectionByKey(3), isNull);
      expect(Vocabularies.sectionByKey(-1), isNull);
    });

    test('a switched-off section is in neither the candidates nor the '
        'scopes', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const [';; Cardio ;; off', 'Rowing', ';; Legs', 'Squat'],
      );

      expect([for (final c in Vocabularies.candidates) c.term], ['Squat']);
      expect([for (final s in Vocabularies.sections) s.label], ['Legs']);
      expect(Vocabularies.scopeForTokens(['cardio']).isEmpty, isTrue);
      expect(Vocabularies.scopeForPlaceholder('cardio'), isNull);
      expect(service.vocabularies.single.termCount, 2);
    });

    test('a list offered only by name flags its candidates', () async {
      await service.createVocabulary(
        name: 'People',
        terms: const ['Ana'],
        byNameOnly: true,
      );
      await service.createVocabulary(name: 'Meals', terms: const ['Oats']);

      expect(
        [for (final c in Vocabularies.candidates) (c.term, c.byNameOnly)],
        [('Ana', true), ('Oats', false)],
      );
    });

    test(
      'a scope token names lists and sections by prefix or plural',
      () async {
        final exercises = await service.createVocabulary(
          name: 'Exercises',
          terms: const [';; Legs', 'Squat', ';; Leg Day Extras', 'Lunge'],
        );
        final legs = await service.createVocabulary(
          name: 'Legs',
          terms: const ['Calf Raise'],
        );
        await service.createVocabulary(
          name: 'Meals',
          terms: const [';; Leg of lamb', 'Roast'],
        );

        // A list and a section sharing a name: the scope is the union.
        expect(
          Vocabularies.scopeForTokens(['legs']),
          VocabularyScope(listIds: {legs.id}, sectionKeys: {0}),
        );
        // A prefix reaches every section it starts, in any list.
        expect(
          Vocabularies.scopeForTokens(['leg']),
          VocabularyScope(listIds: {legs.id}, sectionKeys: {0, 1, 2}),
        );
        // `list/section`: the section part matched as a token is.
        expect(
          Vocabularies.scopeForTokens(['exercises/leg']),
          VocabularyScope(sectionKeys: {0, 1}),
        );
        // The section part is looked for only inside the lists named first.
        expect(
          Vocabularies.scopeForTokens(['exer/legs']),
          const VocabularyScope(sectionKeys: {0}),
        );
        expect(Vocabularies.scopeForTokens(['meals/legs']).isEmpty, isTrue);
        expect(Vocabularies.scopeForTokens(['zzz/legs']).isEmpty, isTrue);
        // An empty side names nothing on that side.
        expect(
          Vocabularies.scopeForTokens(['exercises/']),
          VocabularyScope(listIds: {exercises.id}),
        );
        expect(
          Vocabularies.scopeForTokens(['/legs']),
          const VocabularyScope(sectionKeys: {0}),
        );
      },
    );

    test('a placeholder names a list first, else sections by the exact or '
        'plural rule', () async {
      final exercises = await service.createVocabulary(
        name: 'Exercises',
        terms: const [';; Legs', 'Squat', ';; Push', 'Dips'],
      );
      await service.createVocabulary(
        name: 'Meals',
        terms: const [';; Legs', 'Chicken legs'],
      );
      final push = await service.createVocabulary(
        name: 'Push',
        terms: const ['Bench Press'],
      );

      expect(
        Vocabularies.scopeForPlaceholder('exercise'),
        VocabularyScope(listIds: {exercises.id}),
      );
      expect(
        Vocabularies.scopeForPlaceholder('leg'),
        const VocabularyScope(sectionKeys: {0, 2}),
      );
      // A list wins over a section of the same name.
      expect(
        Vocabularies.scopeForPlaceholder('push'),
        VocabularyScope(listIds: {push.id}),
      );
      // No prefix: a placeholder is written out whole.
      expect(Vocabularies.scopeForPlaceholder('le'), isNull);
      expect(Vocabularies.scopeForPlaceholder(''), isNull);
    });

    test('a placeholder names a section of one list, each side by the exact '
        'or plural rule', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const [';; Legs', 'Squat', ';; Push', 'Dips'],
      );
      await service.createVocabulary(
        name: 'Meals',
        terms: const [';; Legs', 'Chicken legs'],
      );
      final quads = await service.createVocabulary(
        name: 'Legs/Quads',
        terms: const ['Lunge'],
      );

      expect(
        Vocabularies.scopeForPlaceholder('exercises/legs'),
        const VocabularyScope(sectionKeys: {0}),
      );
      expect(
        Vocabularies.scopeForPlaceholder(' Exercise / leg '),
        const VocabularyScope(sectionKeys: {0}),
      );
      // The section is looked for only inside the list the first side names.
      expect(
        Vocabularies.scopeForPlaceholder('meals/legs'),
        const VocabularyScope(sectionKeys: {2}),
      );
      expect(Vocabularies.scopeForPlaceholder('meals/push'), isNull);
      // No prefix on either side, and a side naming nothing names nothing.
      expect(Vocabularies.scopeForPlaceholder('exer/legs'), isNull);
      expect(Vocabularies.scopeForPlaceholder('exercises/le'), isNull);
      expect(Vocabularies.scopeForPlaceholder('nolist/legs'), isNull);
      expect(Vocabularies.scopeForPlaceholder('exercises/nosuch'), isNull);
      // An empty side names nothing: the text stays a query.
      expect(Vocabularies.scopeForPlaceholder('exercises/'), isNull);
      expect(Vocabularies.scopeForPlaceholder('/legs'), isNull);
      // Read whole first: a name holding a slash is not split.
      expect(
        Vocabularies.scopeForPlaceholder('legs/quads'),
        VocabularyScope(listIds: {quads.id}),
      );
    });

    test('a placeholder\'s list/section names no switched-off section and '
        'no disabled list, and reaches a list offered only by name', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const [';; Legs', 'Squat', ';; Cardio ;; off', 'Sprint'],
      );
      final meals = await service.createVocabulary(
        name: 'Meals',
        terms: const [';; Breakfast', 'Oats'],
      );
      final people = await service.createVocabulary(
        name: 'People',
        terms: const [';; Coaches', 'Sasha'],
      );
      await service.setByNameOnly(people.id, true);

      expect(Vocabularies.scopeForPlaceholder('exercises/cardio'), isNull);
      final coaches = Vocabularies.sections.singleWhere(
        (section) => section.label == 'Coaches',
      );
      expect(
        Vocabularies.scopeForPlaceholder('people/coaches'),
        VocabularyScope(sectionKeys: {coaches.key}),
      );
      expect(Vocabularies.scopeForPlaceholder('meals/breakfast'), isNotNull);

      await service.setEnabled(meals.id, false);
      expect(Vocabularies.scopeForPlaceholder('meals/breakfast'), isNull);
    });

    test('a disabled list\'s sections never resolve', () async {
      final created = await service.createVocabulary(
        name: 'Exercises',
        terms: const [';; Legs', 'Squat'],
      );
      await service.setEnabled(created.id, false);

      expect(Vocabularies.sections, isEmpty);
      expect(Vocabularies.scopeForTokens(['legs']).isEmpty, isTrue);
      expect(Vocabularies.scopeForPlaceholder('legs'), isNull);
    });

    test('reset clears the facade so a closed database cannot leak', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const [';; Legs', 'Bench Press'],
      );

      VocabularyService.reset();

      expect(Vocabularies.candidates, isEmpty);
      expect(Vocabularies.all, isEmpty);
      expect(Vocabularies.hasCandidates, isFalse);
      expect(Vocabularies.sections, isEmpty);
      expect(Vocabularies.sectionByKey(0), isNull);
      expect(Vocabularies.scopeForTokens(['legs']).isEmpty, isTrue);
    });

    test(
      'a name holding a slash is read whole before a token is split',
      () async {
        final quads = await service.createVocabulary(
          name: 'Legs/Quads',
          terms: const ['Squat'],
        );
        await service.createVocabulary(
          name: 'Exercises',
          terms: const [';; Push/Pull', 'Dips', ';; Legs', 'Lunge'],
        );

        expect(
          Vocabularies.scopeForTokens(['legs/quads']),
          VocabularyScope(listIds: {quads.id}),
        );
        expect(
          Vocabularies.scopeForTokens(['legs/q']),
          VocabularyScope(listIds: {quads.id}),
        );
        expect(
          Vocabularies.scopeForTokens(['push/pull']),
          const VocabularyScope(sectionKeys: {0}),
        );
        // A token naming nothing whole is still a list and a section.
        expect(
          Vocabularies.scopeForTokens(['exercises/legs']),
          const VocabularyScope(sectionKeys: {1}),
        );
      },
    );

    test('a heading with no label is a section no scope can name', () async {
      await service.createVocabulary(
        name: 'People',
        terms: const [';;', 'Ana', ';; ;; pinned', 'Dan', ';; ;; off', 'Eva'],
        byNameOnly: true,
      );

      expect(
        [for (final s in Vocabularies.sections) (s.key, s.label)],
        [(0, ''), (1, '')],
      );
      expect(
        [for (final c in Vocabularies.candidates) (c.term, c.sectionKey)],
        [('Ana', 0), ('Dan', 1)],
      );
      for (final token in ['s', 'es', 'S']) {
        expect(Vocabularies.scopeForTokens([token]).isEmpty, isTrue);
        expect(Vocabularies.scopeForPlaceholder(token), isNull);
        expect(Vocabularies.byName(token), isNull);
      }
    });

    test('decoration around a name is not part of it', () async {
      final exercises = await service.createVocabulary(
        name: '🏋️ Exercises',
        terms: const [';; === Back ===', 'Row', ';; Legs', 'Squat'],
      );

      expect(
        Vocabularies.scopeForTokens(['back']),
        const VocabularyScope(sectionKeys: {0}),
      );
      expect(
        Vocabularies.scopeForPlaceholder('backs'),
        const VocabularyScope(sectionKeys: {0}),
      );
      expect(scopeIds(['exer']), {exercises.id});
      expect(Vocabularies.byName('exercise')?.id, exercises.id);
      // The name as written still names it.
      expect(
        Vocabularies.scopeForTokens(['=== back']),
        const VocabularyScope(sectionKeys: {0}),
      );
      // Nothing shown changes.
      expect(Vocabularies.sections.first.label, '=== Back ===');
      expect(Vocabularies.candidates.first.sectionLabel, '=== Back ===');
      expect(Vocabularies.byId(exercises.id)?.name, '🏋️ Exercises');
    });

    test('a name written exactly wins over one that decorates it', () async {
      final decorated = await service.createVocabulary(
        name: '** Legs **',
        terms: const ['Squat'],
      );
      final plain = await service.createVocabulary(
        name: 'Legs',
        terms: const ['Lunge'],
      );

      expect(Vocabularies.byName('legs')?.id, plain.id);
      expect(Vocabularies.byName('** legs **')?.id, decorated.id);
      expect(scopeIds(['legs']), {decorated.id, plain.id});
    });

    test('a list or section that is all decoration has no bare name', () async {
      final stars = await service.createVocabulary(
        name: '***',
        terms: const [';; ---', 'Row', ';; Legs', 'Squat'],
      );

      expect(Vocabularies.sections.first.bareLabel, isEmpty);
      for (final token in ['s', 'es']) {
        expect(Vocabularies.scopeForTokens([token]).isEmpty, isTrue);
        expect(Vocabularies.scopeForPlaceholder(token), isNull);
        expect(Vocabularies.byName(token), isNull);
      }
      // As written, both are still named.
      expect(scopeIds(['***']), {stars.id});
      expect(
        Vocabularies.scopeForTokens(['---']),
        const VocabularyScope(sectionKeys: {0}),
      );
    });

    test('a heading as the last line and two headings in a row', () async {
      await service.createVocabulary(
        name: 'Exercises',
        terms: const ['Plank', ';; Chest', ';; Legs', 'Squat', ';; Back'],
      );
      final list = service.vocabularies.single;

      expect(
        [for (final s in Vocabularies.sections) (s.key, s.label)],
        [(0, 'Chest'), (1, 'Legs'), (2, 'Back')],
      );
      expect(
        [for (final c in Vocabularies.candidates) (c.term, c.sectionKey)],
        [('Plank', -1), ('Squat', 1)],
      );
      expect(
        [for (final i in list.suggestibleItems) i.text],
        ['Plank', 'Squat'],
      );
      expect(list.termCount, 2);
      // An empty section is still a scope, and offers nothing.
      expect(
        Vocabularies.scopeForTokens(['chest']),
        const VocabularyScope(sectionKeys: {0}),
      );
      expect(
        Vocabularies.scopeForTokens(['back']),
        const VocabularyScope(sectionKeys: {2}),
      );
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

    test(
      'neither switch brings back a list deleted beneath the page',
      () async {
        final created = await service.createVocabulary(name: 'People');
        // A pull deleted the list while a page still showed its row.
        await db.vocabularyDao.softDeleteVocabularyById(created.id);
        await service.reload();
        final before = await stored(created.id);
        await db.syncOutboxDao.clear();

        await service.setByNameOnly(created.id, true);
        await service.setEnabled(created.id, false);

        expect(before.isDeleted, isTrue);
        expect(await stored(created.id), before);
        expect(await queued(), isEmpty);
        expect(service.vocabularies, isEmpty);
      },
    );

    test('a switch for an id no list has writes nothing', () async {
      await service.setByNameOnly('missing', true);
      await service.setEnabled('missing', false);

      expect(await db.select(db.vocabularies).get(), isEmpty);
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

    test(
      'a flag that is no boolean keeps the list, offered everywhere',
      () async {
        final skipped = await service.importData([
          {
            'id': 'v1',
            'name': 'People',
            'byNameOnly': 1,
            'sortOrder': 0,
            'items': [
              {'term': 'Ana'},
            ],
          },
          {'id': 'v2', 'name': 'Places', 'byNameOnly': 'true', 'sortOrder': 1},
        ]);

        expect(skipped, 0);
        final restored = service.vocabularies;
        expect([for (final v in restored) v.name], ['People', 'Places']);
        expect([for (final v in restored) v.byNameOnly], [false, false]);
        expect(restored.first.terms, ['Ana']);
      },
    );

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
        await service.setByNameOnly(created.id, true);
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
