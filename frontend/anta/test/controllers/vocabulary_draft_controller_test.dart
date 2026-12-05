import 'package:flutter_test/flutter_test.dart';

import 'package:anta/controllers/vocabulary_draft_controller.dart';
import 'package:anta/models/vocabulary.dart';
import 'package:anta/models/vocabulary_item.dart';
import 'package:anta/services/vocabulary_service.dart';

/// The list editor's one draft (record
/// `docs/vocabulary-autocomplete-rework-roadmap.md` §4.9, D16, D30): what it
/// opens on, the List view's verbs, the drop rule, the Text view's
/// crossings, dirty, and which listeners each change reaches.
void main() {
  VocabularyDraftController draftOf(
    List<String> lines, {
    String name = 'Exercises',
  }) {
    final draft = VocabularyDraftController(name: name, lines: lines);
    addTearDown(draft.dispose);
    return draft;
  }

  /// Counts the draft's own notifications — what the List view rebuilds on.
  int Function() countNotifications(VocabularyDraftController draft) {
    var count = 0;
    draft.addListener(() => count++);
    return () => count;
  }

  int keyOf(VocabularyDraftController draft, String raw) =>
      draft.entries.firstWhere((entry) => entry.raw == raw).key;

  /// A list with terms above every heading, three sections, the last off.
  const sample = [
    'Warm-up',
    ';; Chest',
    'Bench',
    'Fly',
    ';; Legs',
    'Squat',
    ';; Cardio ;; off',
    'Row',
  ];

  group('opening', () {
    test('a stored list in no canonical form saves as stored, '
        'also after a round trip through the text', () {
      const stored = [
        'Bench Press;;bp ,  flat bench',
        ';; Chest ;; wide',
        'Fly',
        ';;;; Legs ;;;;',
        'Squat',
      ];
      final draft = draftOf(stored);

      expect(draft.linesForSave(), stored);
      expect(draft.isDirty.value, isFalse);

      final notified = countNotifications(draft);
      expect(draft.applyText(draft.toText()), isFalse);
      expect(draft.linesForSave(), stored);
      expect(draft.isDirty.value, isFalse);
      expect(notified(), 0);
    });

    test('two stored lines that mean one term stay two entries (D30)', () {
      const stored = ['Squat', 'Squat ;; sq', 'Lunge'];
      final draft = draftOf(stored);

      expect(draft.entries.map((entry) => entry.raw), stored);
      expect(draft.termCount.value, 3);
      expect(draft.isDirty.value, isFalse);

      draft.applyText(draft.toText());
      expect(draft.linesForSave(), stored);
      expect(draft.isDirty.value, isFalse);
    });

    test('two stored headings of one label stay two sections (D30)', () {
      const stored = [';; Legs', 'Squat', ';;Legs', 'Lunge'];
      final draft = draftOf(stored);

      expect(draft.linesForSave(), stored);
      expect(draft.headedSections.map((s) => s.termCount), [1, 1]);

      draft.applyText(draft.toText());
      expect(draft.linesForSave(), stored);
      expect(draft.isDirty.value, isFalse);
    });

    test('stored twins are one entry, and the draft is clean', () {
      final draft = draftOf(const ['Bench Press', 'Bench Press']);

      expect(draft.entries, hasLength(1));
      expect(draft.linesForSave(), ['Bench Press']);
      expect(draft.termCount.value, 1);
      expect(draft.isDirty.value, isFalse);
      expect(draft.storedLines, ['Bench Press', 'Bench Press']);
    });

    test('of() reads a list and a new one', () {
      final stored = VocabularyDraftController.of(
        const Vocabulary(
          id: 'v',
          name: 'Exercises',
          isEnabled: false,
          sortOrder: 0,
          byNameOnly: true,
          items: [
            VocabularyItem(id: 'a', vocabularyId: 'v', term: 'A', sortOrder: 0),
          ],
        ),
      );
      addTearDown(stored.dispose);
      expect(stored.name.value, 'Exercises');
      expect(stored.isEnabled.value, isFalse);
      expect(stored.byNameOnly.value, isTrue);
      expect(stored.linesForSave(), ['A']);

      final fresh = VocabularyDraftController.of(null);
      addTearDown(fresh.dispose);
      expect(fresh.name.value, '');
      expect(fresh.isEnabled.value, isTrue);
      expect(fresh.byNameOnly.value, isFalse);
      expect(fresh.entries, isEmpty);
      expect(fresh.isDirty.value, isFalse);
    });
  });

  group('rows and sections', () {
    test('a group per heading, the unheaded one first, add rows last', () {
      final draft = draftOf(sample);

      expect(
        draft.rows.map(
          (row) => switch (row) {
            VocabularyHeadingRow(:final entry) => 'H ${entry.line.text}',
            VocabularyTermRow(:final entry) => 'T ${entry.line.text}',
            VocabularyAddRow(:final section) => 'A ${section.index}',
          },
        ),
        [
          'T Warm-up',
          'A null',
          'H Chest',
          'T Bench',
          'T Fly',
          'A 0',
          'H Legs',
          'T Squat',
          'A 1',
          'H Cardio',
          'T Row',
          'A 2',
        ],
      );
      expect(draft.rows.map((row) => row.key).toSet(), hasLength(12));
      expect(draft.sections.map((s) => s.termCount), [1, 2, 1, 1]);
      expect(draft.sections.map((s) => s.isOff), [false, false, false, true]);
      expect(draft.termCount.value, 5);
    });

    test('a term row carries its line index and its place in the section', () {
      final draft = draftOf(sample);
      final terms = draft.rows.whereType<VocabularyTermRow>().toList();

      expect(terms.map((row) => row.lineIndex), [0, 2, 3, 5, 7]);
      expect(terms.map((row) => row.isFirstInSection), [
        true,
        true,
        false,
        true,
        true,
      ]);
      expect(terms.map((row) => row.isLastInSection), [
        true,
        false,
        true,
        true,
        true,
      ]);
      expect(terms[4].section.isOff, isTrue);
    });

    test('the unheaded group shows only with terms or with no heading', () {
      final headed = draftOf(const [';; Chest', 'Bench']);
      expect(headed.rows.first, isA<VocabularyHeadingRow>());
      expect(headed.sections.single.index, 0);

      final empty = draftOf(const []);
      expect(empty.rows.single, isA<VocabularyAddRow>());
      expect(empty.sections.single.heading, isNull);
      expect(empty.termCount.value, 0);
    });

    test('sectionOfTerm and sectionFor name the group', () {
      final draft = draftOf(sample);
      final legs = keyOf(draft, ';; Legs');

      expect(draft.sectionOfTerm(keyOf(draft, 'Squat'))!.key, legs);
      expect(draft.sectionOfTerm(keyOf(draft, 'Warm-up'))!.key, isNull);
      expect(draft.sectionFor(legs)!.termCount, 1);
      expect(draft.sectionFor(999), isNull);
      expect(draft.entryFor(legs)!.raw, ';; Legs');
    });

    test('hasTerm and hasHeading compare folded, one entry left out', () {
      final draft = draftOf(sample);

      expect(draft.hasTerm('bénch'), isTrue);
      expect(draft.hasTerm('Chest'), isFalse);
      expect(draft.hasHeading('CARDIO'), isTrue);
      expect(draft.hasTerm('Bench', exceptKey: keyOf(draft, 'Bench')), isFalse);
      expect(
        draft.hasHeading('legs', exceptKey: keyOf(draft, ';; Legs')),
        isFalse,
      );
    });
  });

  group('the composer', () {
    test('a term joins the end of its section, written canonical', () {
      final draft = draftOf(sample);
      final notified = countNotifications(draft);

      final added = draft.addLine(keyOf(draft, ';; Chest'), 'Dips;;dp');

      expect(added.outcome, VocabularyAddOutcome.term);
      expect(draft.entryFor(added.key!)!.raw, 'Dips ;; dp');
      expect(draft.entryFor(added.key!)!.line.keywords, ['dp']);
      expect(draft.linesForSave().sublist(1, 5), [
        ';; Chest',
        'Bench',
        'Fly',
        'Dips ;; dp',
      ]);
      expect(draft.termCount.value, 6);
      expect(notified(), 1);
    });

    test('adding to the unheaded group of a headed list shows it', () {
      final draft = draftOf(const [';; Chest', 'Bench']);

      draft.addLine(null, 'Walk');

      expect(draft.linesForSave(), ['Walk', ';; Chest', 'Bench']);
      expect(draft.rows.first, isA<VocabularyTermRow>());
    });

    test('a line that reads as a heading adds a section after this one', () {
      final draft = draftOf(sample);

      final added = draft.addLine(keyOf(draft, ';; Chest'), ';; Back');

      expect(added.outcome, VocabularyAddOutcome.section);
      expect(draft.linesForSave(), [
        'Warm-up',
        ';; Chest',
        'Bench',
        'Fly',
        ';; Back',
        ';; Legs',
        'Squat',
        ';; Cardio ;; off',
        'Row',
      ]);
      expect(draft.sectionFor(added.key)!.index, 1);
      expect(
        draft.addLine(added.key, 'Row Machine').outcome,
        VocabularyAddOutcome.term,
      );
      expect(draft.linesForSave()[5], 'Row Machine');
    });

    test('a duplicate, a blank or a missing section adds nothing', () {
      final draft = draftOf(sample);
      final notified = countNotifications(draft);
      final chest = keyOf(draft, ';; Chest');

      expect(
        draft.addLine(chest, 'squat ;; sq').outcome,
        VocabularyAddOutcome.termExists,
      );
      expect(
        draft.addLine(chest, ';;legs').outcome,
        VocabularyAddOutcome.sectionExists,
      );
      expect(draft.addLine(chest, '  \n ').outcome, VocabularyAddOutcome.none);
      expect(draft.addLine(chest, ';;').outcome, VocabularyAddOutcome.none);
      expect(
        draft.addLine(chest, ';; ;; off').outcome,
        VocabularyAddOutcome.none,
      );
      expect(draft.addLine(999, 'Dips').outcome, VocabularyAddOutcome.none);
      expect(draft.linesForSave(), sample);
      expect(notified(), 0);
    });

    test('a line break in a typed line becomes a space', () {
      final draft = draftOf(const []);

      draft.addLine(null, 'Bench\nPress ;; flat\r\nbench');
      draft.addLine(null, ';; Upper\rbody');

      expect(draft.linesForSave(), [
        'Bench Press ;; flat bench',
        ';; Upper body',
      ]);
    });

    test('pending text is dirty until it is committed or cleared', () {
      final draft = draftOf(sample);

      draft.setComposerText('Dip');
      expect(draft.isDirty.value, isTrue);
      draft.setComposerText('  ');
      expect(draft.isDirty.value, isFalse);
    });
  });

  group('editing a term', () {
    test('text and keywords compose the line, written canonical', () {
      final draft = draftOf(sample);
      final bench = keyOf(draft, 'Bench');

      expect(
        draft.editTerm(
          bench,
          text: 'Bench Press',
          keywords: const ['bp,  flat'],
          sectionKey: keyOf(draft, ';; Chest'),
        ),
        isTrue,
      );

      final entry = draft.entryFor(bench)!;
      expect(entry.raw, 'Bench Press ;; bp, flat');
      expect(entry.line.keywords, ['bp', 'flat']);
      expect(draft.linesForSave()[2], 'Bench Press ;; bp, flat');
    });

    test('an edit undone by hand takes the stored text back', () {
      const stored = ['Bench Press;;bp ,  flat bench', 'Fly'];
      final draft = draftOf(stored);
      final key = keyOf(draft, stored.first);

      draft.editTerm(
        key,
        text: 'Bench Press',
        keywords: const ['bp'],
        sectionKey: null,
      );
      expect(draft.isDirty.value, isTrue);

      draft.editTerm(
        key,
        text: 'Bench Press',
        keywords: const ['bp', 'flat bench'],
        sectionKey: null,
      );
      expect(draft.entryFor(key)!.raw, stored.first);
      expect(draft.isDirty.value, isFalse);
    });

    test('a line break in the text or a keyword becomes a space', () {
      final draft = draftOf(const ['Bench']);
      final key = keyOf(draft, 'Bench');

      draft.editTerm(
        key,
        text: 'Bench\nPress',
        keywords: const ['flat\r\nbench'],
        sectionKey: null,
      );

      expect(draft.linesForSave(), ['Bench Press ;; flat bench']);
    });

    test('a blank, a heading, an empty text or a duplicate is refused', () {
      final draft = draftOf(sample);
      final notified = countNotifications(draft);
      final bench = keyOf(draft, 'Bench');
      final chest = keyOf(draft, ';; Chest');

      for (final (text, keywords) in [
        ('  ', const <String>[]),
        (';; Arms', const <String>[]),
        ('', const ['k']),
        ('squat', const <String>[]),
        ('ROW', const ['r']),
      ]) {
        expect(
          draft.editTerm(
            bench,
            text: text,
            keywords: keywords,
            sectionKey: chest,
          ),
          isFalse,
          reason: text,
        );
      }
      expect(draft.linesForSave(), sample);
      expect(notified(), 0);
    });

    test('an edit that changes nothing keeps the stored text', () {
      const stored = ['Bench Press;;bp ,  flat bench'];
      final draft = draftOf(stored);
      final notified = countNotifications(draft);

      expect(
        draft.editTerm(
          keyOf(draft, stored.first),
          text: ' Bench Press ',
          keywords: const ['bp', 'flat bench'],
          sectionKey: null,
        ),
        isFalse,
      );
      expect(draft.linesForSave(), stored);
      expect(notified(), 0);
    });

    test('one of two lines that mean one term cannot take the other', () {
      final draft = draftOf(const ['Squat', 'Squat ;; sq', 'Lunge']);

      expect(
        draft.editTerm(
          keyOf(draft, 'Squat ;; sq'),
          text: 'Squat',
          keywords: const ['sq', 'deep'],
          sectionKey: null,
        ),
        isFalse,
      );
      expect(
        draft.editTerm(
          keyOf(draft, 'Squat ;; sq'),
          text: 'Front Squat',
          keywords: const ['sq'],
          sectionKey: null,
        ),
        isTrue,
      );
      expect(draft.linesForSave(), ['Squat', 'Front Squat ;; sq', 'Lunge']);
    });

    test('another section moves the term to its end', () {
      final draft = draftOf(sample);
      final bench = keyOf(draft, 'Bench');

      draft.editTerm(bench, text: 'Bench', sectionKey: keyOf(draft, ';; Legs'));
      expect(draft.linesForSave(), [
        'Warm-up',
        ';; Chest',
        'Fly',
        ';; Legs',
        'Squat',
        'Bench',
        ';; Cardio ;; off',
        'Row',
      ]);

      draft.editTerm(bench, text: 'Bench', sectionKey: null);
      expect(draft.linesForSave().sublist(0, 3), [
        'Warm-up',
        'Bench',
        ';; Chest',
      ]);
      expect(draft.sectionOfTerm(bench)!.key, isNull);
    });

    test('delete removes the term', () {
      final draft = draftOf(sample);
      final notified = countNotifications(draft);

      expect(draft.deleteTerm(keyOf(draft, 'Fly')), isTrue);
      expect(draft.deleteTerm(keyOf(draft, ';; Chest')), isFalse);
      expect(draft.linesForSave(), [
        for (final line in sample)
          if (line != 'Fly') line,
      ]);
      expect(draft.termCount.value, 4);
      expect(notified(), 1);
    });
  });

  group('the drop rule', () {
    // Rows of `sample`: 0 Warm-up, 1 add, 2 Chest, 3 Bench, 4 Fly, 5 add,
    // 6 Legs, 7 Squat, 8 add, 9 Cardio, 10 Row, 11 add. The gap is counted
    // as `onReorderItem` counts it: among the rows without the moved one.

    test('right after a heading: that section\'s start', () {
      final draft = draftOf(sample);

      expect(draft.moveTerm(10, 7), isTrue);

      expect(draft.linesForSave().sublist(4), [
        ';; Legs',
        'Row',
        'Squat',
        ';; Cardio ;; off',
      ]);
      expect(draft.sectionFor(keyOf(draft, ';; Cardio ;; off'))!.termCount, 0);
    });

    test('after a term: right after that term', () {
      final draft = draftOf(sample);

      expect(draft.moveTerm(0, 4), isTrue);

      expect(draft.linesForSave().sublist(0, 4), [
        ';; Chest',
        'Bench',
        'Fly',
        'Warm-up',
      ]);
      // The unheaded group had only that term, so it goes.
      expect(draft.rows.first, isA<VocabularyHeadingRow>());
    });

    test('between an add row and the next heading: that section\'s end', () {
      final draft = draftOf(sample);

      expect(draft.moveTerm(3, 8), isTrue);

      expect(draft.linesForSave(), [
        'Warm-up',
        ';; Chest',
        'Fly',
        ';; Legs',
        'Squat',
        'Bench',
        ';; Cardio ;; off',
        'Row',
      ]);
    });

    test('above the first heading: unheaded, and the group appears', () {
      final draft = draftOf(const [';; Chest', 'Bench', ';; Legs', 'Squat']);

      expect(draft.moveTerm(4, 0), isTrue);

      expect(draft.linesForSave(), ['Squat', ';; Chest', 'Bench', ';; Legs']);
      expect(draft.rows.first, isA<VocabularyTermRow>());
      expect(draft.sections.first.heading, isNull);
    });

    test(
      'a drop where the term stood, or a row that is no term, is nothing',
      () {
        final draft = draftOf(sample);
        final notified = countNotifications(draft);

        expect(draft.moveTerm(3, 3), isFalse);
        expect(draft.moveTerm(4, 4), isFalse);
        expect(draft.moveTerm(2, 0), isFalse);
        expect(draft.moveTerm(1, 4), isFalse);
        expect(draft.moveTerm(40, 0), isFalse);
        expect(draft.linesForSave(), sample);
        expect(notified(), 0);
      },
    );

    test('the screen reader moves one place inside the section only', () {
      final draft = draftOf(sample);
      final bench = keyOf(draft, 'Bench');
      final fly = keyOf(draft, 'Fly');

      expect(draft.moveTermUp(bench), isFalse);
      expect(draft.moveTermDown(fly), isFalse);
      expect(draft.moveTermDown(bench), isTrue);
      expect(draft.linesForSave().sublist(2, 4), ['Fly', 'Bench']);
      expect(draft.moveTermUp(bench), isTrue);
      expect(draft.linesForSave(), sample);
      expect(draft.moveTermDown(keyOf(draft, 'Row')), isFalse);
    });
  });

  group('headings', () {
    test(
      'add section appends a heading; a blank or a duplicate is refused',
      () {
        final draft = draftOf(sample);

        final key = draft.addSection('Arms');
        expect(key, isNotNull);
        expect(draft.linesForSave().last, ';; Arms');
        expect(draft.sectionFor(key)!.index, 3);

        expect(draft.addSection('  '), isNull);
        expect(draft.addSection('chést'), isNull);
        expect(draft.addSection('Upper\nbody'), isNotNull);
        expect(draft.linesForSave().last, ';; Upper body');
      },
    );

    test('rename keeps the flags and comes back to the stored text', () {
      const stored = [';; Chest ;; wide', 'Bench', ';; Cardio ;; off', 'Row'];
      final draft = draftOf(stored);
      final chest = keyOf(draft, stored.first);
      final cardio = keyOf(draft, stored[2]);

      expect(draft.renameSection(chest, 'Upper'), isTrue);
      expect(draft.renameSection(cardio, 'Conditioning'), isTrue);
      expect(draft.linesForSave(), [
        ';; Upper ;; wide',
        'Bench',
        ';; Conditioning ;; off',
        'Row',
      ]);
      expect(draft.sectionFor(cardio)!.isOff, isTrue);

      draft.renameSection(chest, 'Chest');
      draft.renameSection(cardio, 'Cardio');
      expect(draft.linesForSave(), stored);
      expect(draft.isDirty.value, isFalse);
    });

    test('rename refuses a blank, a duplicate and no change', () {
      final draft = draftOf(sample);
      final notified = countNotifications(draft);
      final chest = keyOf(draft, ';; Chest');

      expect(draft.renameSection(chest, ' '), isFalse);
      expect(draft.renameSection(chest, 'LEGS'), isFalse);
      expect(draft.renameSection(chest, 'Chest'), isFalse);
      expect(draft.renameSection(keyOf(draft, 'Bench'), 'X'), isFalse);
      expect(notified(), 0);
    });

    test('switch off and on; the same state writes nothing', () {
      const stored = [';;;; Legs ;;;;', 'Squat', ';; Cardio ;; off', 'Row'];
      final draft = draftOf(stored);
      final notified = countNotifications(draft);
      final legs = keyOf(draft, stored.first);
      final cardio = keyOf(draft, stored[2]);

      expect(draft.setSectionOff(legs, off: false), isFalse);
      expect(draft.setSectionOff(cardio, off: true), isFalse);
      expect(notified(), 0);

      expect(draft.setSectionOff(legs, off: true), isTrue);
      expect(draft.setSectionOff(cardio, off: false), isTrue);
      expect(draft.linesForSave(), [
        ';; Legs ;; off',
        'Squat',
        ';; Cardio',
        'Row',
      ]);
      expect(draft.sections.map((s) => s.isOff), [true, false]);

      draft.setSectionOff(legs, off: false);
      draft.setSectionOff(cardio, off: true);
      expect(draft.linesForSave(), stored);
      expect(draft.isDirty.value, isFalse);
    });

    test('a flag stored in capitals, switched on and off again, comes back '
        'to its stored text', () {
      const stored = [';; Cardio ;; OFF', 'Row'];
      final draft = draftOf(stored);
      final cardio = keyOf(draft, stored.first);

      expect(draft.setSectionOff(cardio, off: false), isTrue);
      expect(draft.linesForSave(), [';; Cardio', 'Row']);
      expect(draft.setSectionOff(cardio, off: true), isTrue);

      expect(draft.entryFor(cardio)!.raw, ';; Cardio ;; OFF');
      expect(draft.linesForSave(), stored);
      expect(draft.isDirty.value, isFalse);
    });

    test('an entry comes back to its own stored text, never to the one of '
        'a line deleted beside it (D30)', () {
      const stored = [';; Legs', 'Squat', ';;Legs', 'Lunge'];
      final draft = draftOf(stored);
      final first = keyOf(draft, ';; Legs');
      final second = keyOf(draft, ';;Legs');

      draft.deleteHeading(first);
      draft.setSectionOff(second, off: true);
      expect(draft.entryFor(second)!.raw, ';; Legs ;; off');
      draft.setSectionOff(second, off: false);

      expect(draft.entryFor(second)!.raw, ';;Legs');
      expect(draft.linesForSave(), ['Squat', ';;Legs', 'Lunge']);
    });

    test('a new line still takes the stored text nobody holds', () {
      const stored = [';;Legs', 'Squat'];
      final draft = draftOf(stored);
      draft.deleteHeading(keyOf(draft, ';;Legs'));

      final added = draft.addSection('Legs');

      expect(draft.entryFor(added!)!.raw, ';;Legs');
      draft.setSectionOff(added, off: true);
      draft.setSectionOff(added, off: false);
      expect(draft.entryFor(added)!.raw, ';;Legs');
    });

    test('move up and down carry the terms; unheaded stays first', () {
      final draft = draftOf(sample);
      final chest = keyOf(draft, ';; Chest');
      final cardio = keyOf(draft, ';; Cardio ;; off');

      expect(draft.moveSectionUp(chest), isFalse);
      expect(draft.moveSectionDown(cardio), isFalse);

      expect(draft.moveSectionDown(chest), isTrue);
      expect(draft.linesForSave(), [
        'Warm-up',
        ';; Legs',
        'Squat',
        ';; Chest',
        'Bench',
        'Fly',
        ';; Cardio ;; off',
        'Row',
      ]);
      expect(draft.moveSectionUp(cardio), isTrue);
      expect(draft.linesForSave().sublist(3), [
        ';; Cardio ;; off',
        'Row',
        ';; Chest',
        'Bench',
        'Fly',
      ]);
    });

    test('delete the heading only: its terms join the section above', () {
      final draft = draftOf(sample);

      expect(draft.deleteHeading(keyOf(draft, ';; Legs')), isTrue);
      expect(draft.sectionFor(keyOf(draft, ';; Chest'))!.termCount, 3);

      expect(draft.deleteHeading(keyOf(draft, ';; Chest')), isTrue);
      expect(draft.linesForSave(), [
        'Warm-up',
        'Bench',
        'Fly',
        'Squat',
        ';; Cardio ;; off',
        'Row',
      ]);
      expect(draft.sections.first.termCount, 4);
      expect(draft.termCount.value, 5);
    });

    test('delete the section takes its terms', () {
      final draft = draftOf(sample);

      expect(draft.deleteSection(keyOf(draft, ';; Chest')), isTrue);
      expect(draft.deleteSection(keyOf(draft, 'Row')), isFalse);
      expect(draft.linesForSave(), [
        'Warm-up',
        ';; Legs',
        'Squat',
        ';; Cardio ;; off',
        'Row',
      ]);
      expect(draft.termCount.value, 3);
    });
  });

  group('the Text view', () {
    test('text, draft and text again are stable; held entries keep keys', () {
      const text =
          'Warm-up\n;; Chest\nBench;;bp\n\n  Fly  \nfly\n;; Legs\nSquat';
      final draft = draftOf(const ['Fly', 'Warm-up']);
      final fly = keyOf(draft, 'Fly');

      expect(draft.applyText(text), isTrue);

      final once = draft.toText();
      expect(
        once,
        VocabularyService.formatTerms(
          VocabularyService.parseTerms(text, stored: const ['Fly', 'Warm-up']),
        ),
      );
      expect(keyOf(draft, 'Fly'), fly);
      expect(draft.applyText(once), isFalse);
      expect(draft.toText(), once);
    });

    test('a typed line is kept as typed, blanks and repeats dropped', () {
      final draft = draftOf(const []);

      draft.applyText('A\n\n  B ;;b  \na\nB ;; k\n;; S\n;;s');

      expect(draft.linesForSave(), ['A', 'B ;;b', ';; S']);
    });

    test('a typed line that repeats a stored term goes, above or below it', () {
      final draft = draftOf(const ['Squat', 'Lunge']);

      draft.applyText('Squat ;; new\nSquat\nLunge\nsquat ;; x');

      expect(draft.linesForSave(), ['Squat', 'Lunge']);
      expect(draft.isDirty.value, isFalse);
    });

    test('typing moves the count and dirty, never the rows', () {
      final draft = draftOf(sample);
      final notified = countNotifications(draft);
      var counts = 0;
      draft.termCount.addListener(() => counts++);

      draft.editText('${draft.toText()}\nDips');
      expect(draft.termCount.value, 6);
      expect(draft.isDirty.value, isTrue);
      expect(draft.linesForSave().last, 'Dips');

      draft.editText('${draft.toText()}\n');
      expect(draft.termCount.value, 5);
      expect(draft.isDirty.value, isFalse);

      expect(notified(), 0);
      expect(counts, 2);

      expect(draft.applyText('${draft.toText()}\n\n'), isFalse);
      expect(notified(), 0);
    });

    test('a pending text is dropped by applying it', () {
      final draft = draftOf(sample);

      draft.editText('Only');
      expect(draft.termCount.value, 1);
      expect(draft.applyText('Only'), isTrue);
      expect(draft.linesForSave(), ['Only']);
      expect(draft.rows.first, isA<VocabularyTermRow>());
    });
  });

  group('dirty', () {
    test('each detail makes it dirty, and undoing it makes it clean', () {
      final draft = draftOf(sample);

      draft.setName('Exercises 2');
      expect(draft.isDirty.value, isTrue);
      draft.setName('Exercises ');
      expect(draft.isDirty.value, isFalse);

      draft.setEnabled(false);
      expect(draft.isDirty.value, isTrue);
      draft.setEnabled(true);
      expect(draft.isDirty.value, isFalse);

      draft.setByNameOnly(true);
      expect(draft.isDirty.value, isTrue);
      draft.setByNameOnly(false);
      expect(draft.isDirty.value, isFalse);
    });

    test('a deleted line typed back where it stood is clean, '
        'its stored text taken back', () {
      const stored = [';; Chest', 'Fly', 'Bench Press;;bp ,  flat bench'];
      final draft = draftOf(stored);
      final chest = keyOf(draft, ';; Chest');

      draft.deleteTerm(keyOf(draft, stored.last));
      expect(draft.isDirty.value, isTrue);

      draft.addLine(chest, 'Bench Press ;; bp, flat bench');
      expect(draft.linesForSave(), stored);
      expect(draft.isDirty.value, isFalse);
    });

    test('a moved line is dirty until it is moved back', () {
      final draft = draftOf(sample);

      draft.moveTermDown(keyOf(draft, 'Bench'));
      expect(draft.isDirty.value, isTrue);
      draft.moveTermUp(keyOf(draft, 'Bench'));
      expect(draft.isDirty.value, isFalse);
    });
  });

  group('notifications', () {
    test('the details notify their own listenables, not the rows', () {
      final draft = draftOf(sample);
      final notified = countNotifications(draft);
      var names = 0;
      var dirties = 0;
      draft.name.addListener(() => names++);
      draft.isDirty.addListener(() => dirties++);

      draft.setName('Exercises');
      draft.setEnabled(true);
      draft.setByNameOnly(false);
      expect(names, 0);
      expect(dirties, 0);

      draft.setName('E');
      draft.setName('Ex');
      draft.setEnabled(false);
      expect(names, 2);
      expect(dirties, 1);
      expect(notified(), 0);
    });

    test('300 terms: typing in the composer or the name rebuilds no row', () {
      final draft = draftOf([
        for (var section = 0; section < 3; section++) ...[
          ';; Section $section',
          for (var term = 0; term < 100; term++) 'Term $section.$term',
        ],
      ]);
      final notified = countNotifications(draft);
      var dirties = 0;
      var counts = 0;
      draft.isDirty.addListener(() => dirties++);
      draft.termCount.addListener(() => counts++);

      const typed = 'Cable crossover';
      for (var i = 1; i <= typed.length; i++) {
        draft.setComposerText(typed.substring(0, i));
        draft.setName('Exercises ${typed.substring(0, i)}');
      }
      expect(notified(), 0);
      expect(dirties, 1);
      expect(counts, 0);

      draft.addLine(draft.headedSections.last.key, typed);
      draft.setComposerText('');
      expect(notified(), 1);
      expect(counts, 1);
      expect(draft.termCount.value, 301);
    });
  });
}
