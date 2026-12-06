import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/constants/tag_catalog.dart';
import 'package:anta/constants/vocabularies.dart';
import 'package:anta/controllers/vocabulary_suggestion_controller.dart';
import 'package:anta/models/catalog_tag.dart';
import 'package:anta/models/vocabulary.dart';
import 'package:anta/models/vocabulary_item.dart';
import 'package:anta/models/vocabulary_learning.dart';
import 'package:anta/models/vocabulary_usage.dart';
import 'package:anta/utils/markdown_editor_span_builder.dart';
import 'package:anta/utils/vocabulary_matcher.dart';
import 'package:anta/utils/vocabulary_trigger.dart';

/// The session lifecycle, driven through a real [CodeLineEditingController].
///
/// This is where the two entry points meet the editor: a trigger character
/// typed into a line, and a ghost run engaged by a tap (which reaches us as a
/// selection covering the whole `{{ … }}`). The insertion callback applies the
/// replacement the way the editor page does, so the assertions are about the
/// text the user would actually end up with.
void main() {
  late CodeLineEditingController editor;
  late VocabularySuggestionController suggestions;

  setUp(() {
    Vocabularies.updateCache([
      const Vocabulary(
        id: 'v1',
        name: 'Exercises',
        isEnabled: true,
        sortOrder: 0,
        items: [
          VocabularyItem(
            id: 'i1',
            vocabularyId: 'v1',
            term: 'Bench Press',
            sortOrder: 0,
          ),
          VocabularyItem(
            id: 'i2',
            vocabularyId: 'v1',
            term: 'Deadlift',
            sortOrder: 1,
          ),
        ],
      ),
      const Vocabulary(
        id: 'v2',
        name: 'Meals',
        isEnabled: true,
        sortOrder: 1,
        items: [
          VocabularyItem(
            id: 'i3',
            vocabularyId: 'v2',
            term: 'Oats',
            sortOrder: 0,
          ),
        ],
      ),
    ]);

    editor = CodeLineEditingController();
    suggestions = VocabularySuggestionController(
      controller: editor,
      onInsert: (insertion) {
        editor.replaceSelection(
          insertion.text,
          CodeLineSelection(
            baseIndex: insertion.lineIndex,
            baseOffset: insertion.start,
            extentIndex: insertion.lineIndex,
            extentOffset: insertion.end,
          ),
        );
      },
    );
    suggestions.configure(enabled: true, trigger: '@');
  });

  tearDown(() {
    suggestions.dispose();
    editor.dispose();
    Vocabularies.resetCache();
  });

  /// Puts [text] on line 0 with the caret at [caret], the way typing would.
  void type(String text, {int? caret}) {
    editor.text = text;
    editor.selection = CodeLineSelection.collapsed(
      index: 0,
      offset: caret ?? text.length,
    );
  }

  /// What the input method hands the editor for line 0, the caret at the
  /// text's end and [composing] the word it has not committed yet.
  void ime(String text, {TextRange composing = TextRange.empty}) {
    editor.edit(
      TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
        composing: composing,
      ),
    );
  }

  List<String> offered() => [
    for (final candidate
        in suggestions.value?.suggestions ?? const <VocabularyCandidate>[])
      candidate.term,
  ];

  group('the trigger session', () {
    test('opens on the trigger and filters as more is typed', () {
      type('@');
      expect(offered(), ['Bench Press', 'Deadlift', 'Oats']);

      type('@ben');
      expect(offered(), ['Bench Press']);
    });

    test('closes when nothing matches, leaving the text alone', () {
      type('@zzz');

      expect(suggestions.value, isNull);
      expect(editor.codeLines[0].text, '@zzz');
    });

    test('never opens on a weight annotation', () {
      type('- Squat 3x8 @ 60kg');

      expect(suggestions.value, isNull);
    });

    test('accepting replaces the trigger and query with plain text', () {
      type('- 3x8 @ben');

      suggestions.accept(suggestions.value!.suggestions.single);

      expect(editor.codeLines[0].text, '- 3x8 Bench Press ');
      expect(suggestions.value, isNull);
    });

    test('accepting mid-line does not add a second space', () {
      type('- @ben 3x8', caret: 6);

      suggestions.accept(suggestions.value!.suggestions.single);

      expect(editor.codeLines[0].text, '- Bench Press 3x8');
    });

    test('dismissing keeps it closed until a new query starts elsewhere', () {
      type('@ben');
      expect(suggestions.value, isNotNull);

      suggestions.dismiss();
      expect(suggestions.value, isNull);

      // Same query, re-detected: still dismissed.
      type('@ben');
      expect(suggestions.value, isNull);

      // A different anchor is a new question.
      type('word @ben');
      expect(offered(), ['Bench Press']);
    });

    test('a disabled controller never opens a session', () {
      suggestions.configure(enabled: false, trigger: '@');

      type('@ben');

      expect(suggestions.value, isNull);
    });

    test('a fence line is inert', () {
      suggestions.configure(
        enabled: true,
        trigger: '@',
        isFenceLine: (_) => true,
      );

      type('@ben');

      expect(suggestions.value, isNull);
    });

    test('no candidates means no session', () {
      Vocabularies.resetCache();

      type('@ben');

      expect(suggestions.value, isNull);
    });

    // The bar flattens a heading term only where accepting it still makes
    // a heading: after indent alone.
    test('knows whether it starts the line', () {
      type('@be');
      expect(suggestions.value?.atLineStart, isTrue);

      type('  @be');
      expect(suggestions.value?.atLineStart, isTrue);

      type('Did @be');
      expect(suggestions.value?.atLineStart, isFalse);
    });
  });

  group('the options', () {
    test('the number of pills is the configured limit', () {
      Vocabularies.updateCache([
        Vocabulary(
          id: 'v1',
          name: 'Exercises',
          isEnabled: true,
          sortOrder: 0,
          items: [
            for (var i = 0; i < 10; i++)
              VocabularyItem(
                id: 'i$i',
                vocabularyId: 'v1',
                term: 'Row $i',
                sortOrder: i,
              ),
          ],
        ),
      ]);
      suggestions.configure(
        enabled: true,
        trigger: '@',
        options: const VocabularyMatchOptions(limit: 4),
      );

      type('@');
      expect(offered(), ['Row 0', 'Row 1', 'Row 2', 'Row 3']);

      type('@row');
      expect(offered(), hasLength(4));
    });

    test('Starts reads no initials', () {
      type('@bp');
      expect(offered(), ['Bench Press']);

      suggestions.configure(
        enabled: true,
        trigger: '@',
        options: const VocabularyMatchOptions(
          matching: VocabularyMatching.starts,
        ),
      );
      expect(suggestions.value, isNull, reason: 'the session re-detects');

      type('@pr');
      expect(offered(), ['Bench Press']);
    });

    test('with the space option off an accepted term gains no space', () {
      suggestions.configure(
        enabled: true,
        trigger: '@',
        spaceAfterInsert: false,
      );
      type('- 3x8 @ben');

      suggestions.accept(suggestions.value!.suggestions.single);

      expect(editor.codeLines[0].text, '- 3x8 Bench Press');
    });

    test('the session carries its folded query', () {
      type('@BÉN');

      expect(suggestions.value!.query, 'ben');
    });

    test('the space option alone reaches an open session', () {
      type('- 3x8 @ben');
      expect(suggestions.value, isNotNull);

      // Nothing else changed: the session is not detected again, and the
      // accept still reads the option as it stands now.
      suggestions.configure(
        enabled: true,
        trigger: '@',
        spaceAfterInsert: false,
      );
      suggestions.accept(suggestions.value!.suggestions.single);
      expect(editor.codeLines[0].text, '- 3x8 Bench Press');

      suggestions.configure(enabled: true, trigger: '@');
      type('- 3x8 @ben');
      suggestions.accept(suggestions.value!.suggestions.single);
      expect(editor.codeLines[0].text, '- 3x8 Bench Press ');
    });

    test('a republish replaces a kept session, its pills the new ones', () {
      editor.text = '@ben\nnotes';
      editor.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 4,
      );
      final open = suggestions.value;
      expect(open, isNotNull);

      Vocabularies.updateCache([...Vocabularies.all]);
      editor.codeLines = editor.codeLines.replaceLine(
        1,
        const CodeLine('notes, more'),
      );

      expect(suggestions.value, isNot(same(open)));
      expect(suggestions.value!.sameAs(open), isFalse);
      expect(
        suggestions.value!.suggestions.single,
        same(Vocabularies.candidates.first),
      );
    });

    test('a notification that changes nothing on the bar keeps the session '
        'and tells no one', () {
      editor.text = '@ben\nnotes';
      editor.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 4,
      );
      final open = suggestions.value;
      expect(open, isNotNull);
      var notified = 0;
      suggestions.addListener(() => notified++);

      editor.codeLines = editor.codeLines.replaceLine(
        1,
        const CodeLine('notes, more'),
      );

      expect(editor.codeLines[1].text, 'notes, more');
      expect(suggestions.value, same(open));
      expect(notified, 0);

      editor.replaceSelection('c');
      expect(suggestions.value, isNot(same(open)));
      expect(notified, 1);
    });
  });

  group('the scoped trigger session', () {
    test('a named list before the colon filters inside it alone', () {
      type('@exercise:');
      expect(offered(), ['Bench Press', 'Deadlift']);

      type('@exercise:ben');
      expect(offered(), ['Bench Press']);
    });

    test('the scope hides terms that would otherwise match', () {
      type('@exercise:oat');

      // "Oats" lives in Meals.
      expect(suggestions.value, isNull);
    });

    test('several lists offer their union', () {
      type('@exercises,meals:');

      expect(offered(), ['Bench Press', 'Deadlift', 'Oats']);
    });

    test('the resolved list names travel with the session, for the bar', () {
      type('@exercise:ben');

      expect(suggestions.value?.scopeNames, ['Exercises']);
    });

    test('accepting consumes the scope along with the query', () {
      type('- 3x8 @exercise:ben');

      suggestions.accept(suggestions.value!.suggestions.single);

      expect(editor.codeLines[0].text, '- 3x8 Bench Press ');
      expect(suggestions.value, isNull);
    });

    test('an unresolvable scope falls back to the raw run, unscoped', () {
      Vocabularies.updateCache([
        const Vocabulary(
          id: 'v3',
          name: 'Templates',
          isEnabled: true,
          sortOrder: 0,
          items: [
            VocabularyItem(
              id: 'i4',
              vocabularyId: 'v3',
              term: 'Warmup: 10min',
              sortOrder: 0,
            ),
            VocabularyItem(
              id: 'i5',
              vocabularyId: 'v3',
              term: '10 Sets',
              sortOrder: 1,
            ),
          ],
        ),
      ]);

      type('@warmup:10');

      // "warmup" names no list, so the colon is an ordinary character of the
      // query and the whole run is matched: filtering on "10" alone would have
      // offered "10 Sets" first.
      expect(offered(), ['Warmup: 10min']);
    });

    test('a scope naming nothing still leaves the text alone', () {
      type('@zzz:ben');

      expect(suggestions.value, isNull);
      expect(editor.codeLines[0].text, '@zzz:ben');
    });

    test('an empty scope segment queries every list', () {
      type('@:ben');

      expect(offered(), ['Bench Press']);
    });
  });

  group('sections, keywords and lists offered only by name', () {
    VocabularyItem line(String list, int index, String term) =>
        VocabularyItem(
          id: '$list-$index',
          vocabularyId: list,
          term: term,
          sortOrder: index,
        );

    /// [core] adds a section ahead of Chest, so every key after it moves;
    /// [chest] false takes the Chest heading out; [legsList] names the list
    /// that shares its name with the section Legs.
    void publish({
      bool peopleByNameOnly = false,
      bool core = false,
      bool chest = true,
      String legsList = 'Legs',
    }) {
      Vocabularies.updateCache([
        Vocabulary(
          id: 'ex',
          name: 'Exercises',
          isEnabled: true,
          sortOrder: 0,
          items: [
            line('ex', 0, 'Plank'),
            if (core) ...[
              line('ex', 10, ';; Core'),
              line('ex', 11, 'Bear Crawl'),
            ],
            if (chest) line('ex', 1, ';; Chest'),
            line('ex', 2, 'Bench Press ;; bp, flat bench'),
            line('ex', 3, ';; Legs'),
            line('ex', 4, 'Squat'),
            line('ex', 5, 'Split Squat'),
            line('ex', 6, ';; Cardio ;; off'),
            line('ex', 7, 'Sprint'),
          ],
        ),
        Vocabulary(
          id: 'legs',
          name: legsList,
          isEnabled: true,
          sortOrder: 1,
          items: [line('legs', 0, 'Sissy Squat')],
        ),
        Vocabulary(
          id: 'people',
          name: 'People',
          isEnabled: true,
          sortOrder: 2,
          byNameOnly: peopleByNameOnly,
          items: [
            line('people', 0, 'Sam'),
            line('people', 1, ';; Coaches'),
            line('people', 2, 'Sasha'),
          ],
        ),
      ]);
    }

    test('a heading is a scope', () {
      publish();

      type('@chest:');
      expect(offered(), ['Bench Press']);
      expect(suggestions.value?.scopeNames, ['Chest']);
    });

    test('a section is named inside one list', () {
      publish();

      type('@exercises/legs:sq');
      expect(offered(), ['Squat', 'Split Squat']);
      expect(suggestions.value?.scopeNames, ['Legs']);
    });

    test('a list and a section sharing a name offer their union', () {
      publish();

      type('@legs:sq');
      expect(offered(), ['Squat', 'Split Squat', 'Sissy Squat']);
      // A list and a section of one name: that name labels the scope.
      expect(suggestions.value?.scopeNames, ['Legs']);
    });

    test('a list whose name only decorates the section\'s is one name with '
        'it, as the facade resolves them, the first spelling kept', () {
      publish(legsList: '🏋 Legs');

      type('@legs:sq');
      expect(offered(), ['Squat', 'Split Squat', 'Sissy Squat']);
      expect(suggestions.value?.scopeNames, ['🏋 Legs']);

      // Names that differ by more than decoration stay two.
      publish(legsList: 'Leg Day');
      type('@leg:sq');
      expect(suggestions.value?.scopeNames, ['Leg Day', 'Legs']);
    });

    test('a scope of two different names carries both', () {
      publish();

      type('@chest,legs:');
      // Lists first, then sections; the section "Legs" adds no second name.
      expect(suggestions.value?.scopeNames, ['Legs', 'Chest']);
    });

    test('a placeholder names a heading when no list carries its name', () {
      publish();
      editor.text = '- {{chest}} 3x8';
      editor.selection = CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 11,
      );

      expect(offered(), ['Bench Press']);
      expect(suggestions.value?.scopeNames, ['Chest']);
    });

    test('a placeholder naming a list keeps to the list', () {
      publish();
      type('- {{legs}} 3x8', caret: 5);

      expect(offered(), ['Sissy Squat']);
      expect(suggestions.value?.scopeNames, ['Legs']);
    });

    test('a typed-over placeholder keeps its section across a republish '
        'that renumbers the sections', () {
      publish();
      editor.text = '{{chest}}';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 0,
        extentIndex: 0,
        extentOffset: 9,
      );
      editor.replaceSelection('b');
      expect(offered(), ['Bench Press']);

      // A sync pull, say: Core now holds the key Chest was resolved to.
      publish(core: true);
      editor.replaceSelection('e');

      expect(offered(), ['Bench Press']);
      expect(suggestions.value?.scopeNames, ['Chest']);
    });

    test('a typed-over placeholder whose section is gone offers nothing of '
        'another', () {
      publish();
      editor.text = '{{chest}}';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 0,
        extentIndex: 0,
        extentOffset: 9,
      );
      editor.replaceSelection('s');
      expect(offered(), ['Bench Press']);

      // Legs now holds the key Chest was resolved to, and has a Squat.
      publish(chest: false);
      editor.replaceSelection('q');

      expect(suggestions.value, isNull);
    });

    test('a scope naming only a switched-off section falls back to the raw '
        'run', () {
      publish();

      type('@cardio:spr');
      // "cardio:spr" is the query now, and it reaches nothing.
      expect(suggestions.value, isNull);
      expect(editor.codeLines[0].text, '@cardio:spr');

      type('@spr');
      // Unscoped, the switched-off section is still offered nowhere.
      expect(suggestions.value, isNull);
    });

    test('a keyword reaches its term, which is inserted without the tail', () {
      publish();

      type('- @flat');
      expect(offered(), ['Bench Press']);

      suggestions.accept(suggestions.value!.suggestions.single);
      expect(editor.codeLines[0].text, '- Bench Press ');
    });

    test('a list offered only by name stays out of a plain query', () {
      publish(peopleByNameOnly: true);

      type('@sa');
      expect(suggestions.value, isNull);

      type('@');
      expect(offered(), isNot(contains('Sam')));

      type('@people:sa');
      expect(offered(), ['Sam', 'Sasha']);

      type('@coaches:');
      expect(offered(), ['Sasha']);
    });

    test('a list offered only by name is reached through its placeholder, '
        'and stays reached once it is typed over', () {
      publish(peopleByNameOnly: true);
      editor.text = '- {{people}} ran';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 12,
      );
      expect(offered(), ['Sam', 'Sasha']);
      expect(suggestions.value?.scopeNames, ['People']);

      editor.replaceSelection('sas');
      expect(editor.codeLines[0].text, '- sas ran');
      expect(offered(), ['Sasha']);
      expect(suggestions.value?.scopeNames, ['People']);
    });

    test('a list/section token naming nothing falls back to the raw run, as '
        'a plain unknown scope does', () {
      publish();

      for (final run in ['@nolist/legs:sq', '@exercises/nosuch:sq']) {
        type(run);
        // The whole run, colon and slash included, is the query, and it
        // reaches nothing.
        expect(suggestions.value, isNull, reason: run);
        expect(editor.codeLines[0].text, run);
      }
      type('@nosuch:sq');
      expect(suggestions.value, isNull);
    });

    test('a placeholder names a section of one list', () {
      publish();
      type('- {{exercises/legs}} 3x8', caret: 8);
      expect(offered(), ['Squat', 'Split Squat']);
      expect(suggestions.value?.scopeNames, ['Legs']);

      // An empty side names nothing, so the text stays a query.
      type('- {{/legs}} 3x8', caret: 6);
      expect(suggestions.value, isNull);
      type('- {{exercises/}} 3x8', caret: 6);
      expect(suggestions.value, isNull);
    });
  });

  group('the ghost session', () {
    /// The whole-run selection `ModernEditorWrapper` applies when a ghost is
    /// tapped.
    void engageGhost(String text, int start, int end) {
      editor.text = text;
      editor.selection = CodeLineSelection(
        baseIndex: 0,
        baseOffset: start,
        extentIndex: 0,
        extentOffset: end,
      );
    }

    test('a named placeholder scopes suggestions to that list', () {
      engageGhost('- {{exercise}} 3x8', 2, 14);

      expect(offered(), ['Bench Press', 'Deadlift']);
      expect(suggestions.value?.scopeNames, ['Exercises']);
    });

    test('an unnamed placeholder offers every enabled list', () {
      engageGhost('- {{  }} 3x8', 2, 8);

      expect(offered(), ['Bench Press', 'Deadlift', 'Oats']);
      expect(suggestions.value?.scopeNames, isEmpty);
    });

    test('accepting replaces the whole run, spacing intact', () {
      engageGhost('- {{exercise}} 3x8', 2, 14);

      suggestions.accept(suggestions.value!.suggestions.first);

      expect(editor.codeLines[0].text, '- Bench Press 3x8');
    });

    test('the caret parked inside a ghost also opens a session', () {
      type('- {{exercise}} 3x8', caret: 8);

      expect(offered(), ['Bench Press', 'Deadlift']);
    });

    test('inner text that names no list is treated as a query', () {
      type('- {{dead}} 3x8', caret: 8);

      expect(offered(), ['Deadlift']);
    });

    test('a placeholder longer than a trigger\'s run opens nothing', () {
      final long = 'Deadlift ${'x' * 55}';
      expect(long, hasLength(VocabularyTrigger.maxQueryLength));
      Vocabularies.updateCache([
        Vocabulary(
          id: 'v1',
          name: 'Exercises',
          isEnabled: true,
          sortOrder: 0,
          items: [
            VocabularyItem(
              id: 'i1',
              vocabularyId: 'v1',
              term: long,
              sortOrder: 0,
            ),
          ],
        ),
      ]);

      type('{{ $long }}', caret: 5);
      expect(offered(), [long]);

      // One letter more would still be a slip of the term.
      type('{{ ${long}x }}', caret: 5);
      expect(suggestions.value, isNull);
    });

    test('typing over an engaged ghost keeps filtering from its anchor', () {
      engageGhost('- {{exercise}} 3x8', 2, 14);
      expect(suggestions.value, isNotNull);

      // Typing replaces the selected run in one edit — the braces are gone,
      // but the session must survive on the offset the ghost started at.
      editor.replaceSelection('ben');

      expect(offered(), ['Bench Press']);

      suggestions.accept(suggestions.value!.suggestions.single);
      expect(editor.codeLines[0].text, '- Bench Press 3x8');
    });

    test('the anchor scope survives typing, so other lists stay out', () {
      engageGhost('{{exercise}}', 0, 12);
      editor.replaceSelection('oat');

      // "Oats" lives in Meals; the engaged ghost named Exercises.
      expect(suggestions.value, isNull);
    });

    test('a second space abandons the anchor', () {
      engageGhost('{{exercise}}', 0, 12);
      editor.replaceSelection('ben ch x');

      expect(suggestions.value, isNull);
    });

    test('moving the caret before the anchor ends the session', () {
      engageGhost('- {{exercise}} 3x8', 2, 14);
      editor.replaceSelection('ben');
      expect(suggestions.value, isNotNull);

      editor.selection = CodeLineSelection.collapsed(index: 0, offset: 0);

      expect(suggestions.value, isNull);
    });

    test('knows whether it starts the line, before and after typing', () {
      engageGhost('{{exercise}}', 0, 12);
      expect(suggestions.value?.atLineStart, isTrue);

      engageGhost('Did {{exercise}}', 4, 16);
      expect(suggestions.value?.atLineStart, isFalse);

      // The anchor continuation pairs the line with the ghost's old start.
      editor.replaceSelection('ben');
      expect(offered(), ['Bench Press']);
      expect(suggestions.value?.atLineStart, isFalse);
    });
  });

  group('the tag session', () {
    setUp(() {
      // The catalog's order: most notes first, then the folded form.
      TagCatalog.updateCache(const [
        CatalogTag(tag: 'legpress', folded: 'legpress', noteCount: 7),
        CatalogTag(tag: 'Legday', folded: 'legday', noteCount: 5),
        CatalogTag(tag: 'legdays', folded: 'legdays', noteCount: 1),
        CatalogTag(tag: 'lunge', folded: 'lunge', noteCount: 1),
        CatalogTag(tag: 'mobile', folded: 'mobile', noteCount: 1),
        CatalogTag(tag: 'Monday', folded: 'monday', noteCount: 1),
      ]);
    });

    tearDown(TagCatalog.resetCache);

    /// Leaves [text] in the editor with the caret on [line] at [caret] (the
    /// line's end when omitted), the character before the caret arriving
    /// as a keystroke: a tag session opens on typing, never on the caret
    /// being put into a tag.
    void typeAt(String text, int line, {int? caret}) {
      final lines = text.split('\n');
      final at = caret ?? lines[line].length;
      final key = lines[line].substring(at - 1, at);
      lines[line] = lines[line].replaceRange(at - 1, at, '');
      final before = lines.join('\n');
      if (editor.text != before) editor.text = before;
      editor.selection = CodeLineSelection.collapsed(
        index: line,
        offset: at - 1,
      );
      editor.replaceSelection(key);
    }

    /// [typeAt] on line 0; shadows the plain `type`, which only puts the
    /// caret where the text ends.
    void type(String text, {int? caret}) => typeAt(text, 0, caret: caret);

    test('opens on the first character after #, ranked by the catalog '
        'inside a tier, and narrows', () {
      type('#');
      expect(suggestions.value, isNull, reason: 'a bare # may be a heading');

      type('#l');
      // `#mobile` holds `#l` as scattered letters, which Smart reads only
      // from three letters on.
      expect(offered(), ['#legpress', '#Legday', '#legdays', '#lunge']);
      expect(suggestions.value!.start, 0);
      expect(suggestions.value!.end, 2);
      expect(suggestions.value!.atLineStart, isTrue);
      expect(suggestions.value!.scopeNames, isEmpty);

      type('squats #legd');
      expect(offered(), ['#Legday', '#legdays']);
      expect(suggestions.value!.atLineStart, isFalse);
    });

    test('a controller built without tags opens no tag session, neither '
        "from the catalog nor from the text's own tags, and still offers "
        'terms', () {
      suggestions.dispose();
      suggestions = VocabularySuggestionController(
        controller: editor,
        onInsert: (_) {},
        offersTags: false,
      )..configure(enabled: true, trigger: '@');

      type('#l');
      expect(suggestions.value, isNull);
      type('#legday #leg');
      expect(suggestions.value, isNull);
      typeAt('#legday @be', 0);
      expect(offered(), ['Bench Press']);
    });

    test('closes on a space after the tag', () {
      type('#leg');
      expect(suggestions.value, isNotNull);

      type('#leg ');
      expect(suggestions.value, isNull);
    });

    test('leaves out only the tag spelled as written, letter for letter, '
        'over the whole tag', () {
      type('#Legday');
      expect(offered(), ['#legdays']);

      // Another spelling is offered, so a tag can be brought into line.
      type('#LEGDAY');
      expect(offered(), ['#Legday', '#legdays']);

      // The caret inside a finished tag: that tag is no pill to offer.
      type('#Legday sets', caret: 4);
      expect(offered(), ['#legpress', '#legdays']);
    });

    test('the tag spelled as written hides nothing: a typo in the catalog '
        'still offers the spelling it missed', () {
      TagCatalog.updateCache(const [
        CatalogTag(tag: 'Legday', folded: 'legday', noteCount: 5),
        CatalogTag(tag: 'legdy', folded: 'legdy', noteCount: 1),
      ]);

      type('#legdy');
      expect(offered(), ['#Legday']);

      // Another spelling of the typo is still offered, ahead of the slip.
      type('#LEGDY');
      expect(offered(), ['#legdy']);

      type('squats #legdy');
      expect(offered(), isNot(contains('#legdy')));
    });

    test('the same rule for this note\'s own tags', () {
      // `#Tempox` is read first, so it is the note's spelling of the tag.
      typeAt('a #Tempox\n#tempox', 1, caret: 4);
      expect(offered(), ['#Tempox']);
    });

    test('the tag a session opened on is not offered once it is edited', () {
      type('x #le');
      expect(suggestions.value, isNotNull);

      editor.replaceSelection(
        '',
        const CodeLineSelection(
          baseIndex: 0,
          baseOffset: 4,
          extentIndex: 0,
          extentOffset: 5,
        ),
      );

      expect(editor.codeLines[0].text, 'x #l');
      expect(offered(), isNot(contains('#le')));
    });

    test('reads the note\'s tags again only after an edit, never because '
        'the caret moved', () {
      typeAt('a #alpha #beta #gamma', 0, caret: 4);

      for (final caret in [12, 19, 4]) {
        editor.selection = CodeLineSelection.collapsed(index: 0, offset: caret);
      }

      expect(suggestions.noteTagScans, 1);
    });

    test('offers this note\'s own tags after the catalog\'s, read once per '
        'session', () {
      typeAt('warm-up #mobility #MONDAY\n#mo', 1);

      // `#MONDAY` is the catalog's `#Monday`, offered once in its spelling.
      expect(offered(), ['#mobile', '#Monday', '#mobility']);
      expect(suggestions.noteTagScans, 1);

      editor.replaceSelection('b');
      editor.replaceSelection('i');

      expect(editor.codeLines[1].text, '#mobi');
      expect(offered(), ['#mobile', '#mobility']);
      expect(suggestions.noteTagScans, 1, reason: 'never per keystroke');

      editor.replaceSelection(' #m');
      expect(suggestions.noteTagScans, 2, reason: 'a new tag, a new session');
    });

    test('skips the note\'s fence lines', () {
      suggestions.configure(
        enabled: true,
        trigger: '@',
        isFenceLine: (line) => line == 1,
      );
      // `#mobst`, not `#mobs`: that is one slip from the catalog's `#mobile`.
      typeAt('intro\n#mobster\n#mobst', 2);

      expect(suggestions.value, isNull);
    });

    test('works with no vocabulary at all', () {
      Vocabularies.resetCache();

      type('#lu');
      expect(offered(), ['#lunge']);

      type('@ben');
      expect(suggestions.value, isNull);
    });

    test('stays shut while autocomplete is off', () {
      suggestions.configure(enabled: false, trigger: '@');

      type('#le');

      expect(suggestions.value, isNull);
    });

    test('never opens on a fence line', () {
      suggestions.configure(
        enabled: true,
        trigger: '@',
        isFenceLine: (_) => true,
      );

      type('#le');

      expect(suggestions.value, isNull);
    });

    test('accepting writes the catalog\'s spelling over the whole tag', () {
      type('#legdya sets', caret: 4);
      expect(suggestions.value!.end, 7);

      suggestions.accept(
        suggestions.value!.suggestions.firstWhere((c) => c.term == '#Legday'),
      );
      expect(editor.codeLines[0].text, '#Legday sets');

      type('squats #lu');
      suggestions.accept(suggestions.value!.suggestions.single);
      expect(editor.codeLines[0].text, 'squats #lunge ');
    });

    test('a completion mid-line keeps the bar shut for that tag until its '
        'text changes', () {
      type('#leg x', caret: 4);
      suggestions.accept(
        suggestions.value!.suggestions.firstWhere((c) => c.term == '#Legday'),
      );

      expect(editor.codeLines[0].text, '#Legday x');
      expect(editor.selection.baseOffset, 7);
      expect(suggestions.value, isNull);

      // The same tap again: no pill is there to take it.
      final again = suggestions.value;
      if (again != null) suggestions.accept(again.suggestions.first);
      expect(editor.codeLines[0].text, '#Legday x');

      editor.replaceSelection('s');
      expect(editor.codeLines[0].text, '#Legdays x');
      expect(offered(), ['#legdays']);
    });

    test('a completion adds a space only when the tag ends the line', () {
      for (final (typed, written) in [
        ('#leg.', '#Legday.'),
        ('#leg, then', '#Legday, then'),
        ('#leg)', '#Legday)'),
        ('#leg x', '#Legday x'),
        ('#leg', '#Legday '),
      ]) {
        type(typed, caret: 4);
        suggestions.accept(
          suggestions.value!.suggestions.firstWhere(
            (c) => c.term == '#Legday',
          ),
        );
        expect(editor.codeLines[0].text, written);
        expect(suggestions.value, isNull, reason: typed);
      }
    });

    test('a dismissed tag stays shut until another tag starts', () {
      type('#le');
      suggestions.dismiss();
      expect(suggestions.value, isNull);

      type('#leg');
      expect(suggestions.value, isNull);

      type('#leg #lu');
      expect(offered(), ['#lunge']);
    });

    test('the vocabulary trigger still opens its own session, with only its '
        'own terms', () {
      type('#legday @');

      expect(offered(), ['Bench Press', 'Deadlift', 'Oats']);
    });

    test('a trigger run offering nothing leaves its tag to the tag '
        'session', () {
      type('@zzz #lu');

      expect(offered(), ['#lunge']);
    });

    test('a ghost still wins', () {
      editor.text = '{{exercise}} #le';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 0,
        extentIndex: 0,
        extentOffset: 12,
      );

      expect(offered(), ['Bench Press', 'Deadlift']);
    });

    // The bar takes the toolbar's place, undo and redo with it: a session
    // the caret alone opened would put a pill where a toolbar tap lands.
    group('opens on typing alone', () {
      test('a caret or a selection put into a tag offers nothing; typing in '
          'it does, and the session stays while the caret stays in that '
          'tag', () {
        editor.text = 'squats #Legday x';
        for (final caret in [14, 10, 9]) {
          editor.selection = CodeLineSelection.collapsed(
            index: 0,
            offset: caret,
          );
          expect(suggestions.value, isNull, reason: 'caret at $caret');
        }
        editor.selection = const CodeLineSelection(
          baseIndex: 0,
          baseOffset: 8,
          extentIndex: 0,
          extentOffset: 14,
        );
        expect(suggestions.value, isNull);
        expect(suggestions.noteTagScans, 0, reason: 'nothing typed, no read');

        editor.selection = const CodeLineSelection.collapsed(
          index: 0,
          offset: 14,
        );
        editor.replaceSelection('s');
        expect(editor.codeLines[0].text, 'squats #Legdays x');
        expect(offered(), ['#legdays']);

        editor.selection = const CodeLineSelection.collapsed(
          index: 0,
          offset: 11,
        );
        expect(offered(), contains('#Legday'), reason: 'the same tag');

        editor.selection = const CodeLineSelection.collapsed(
          index: 0,
          offset: 3,
        );
        expect(suggestions.value, isNull);
        editor.selection = const CodeLineSelection.collapsed(
          index: 0,
          offset: 11,
        );
        expect(suggestions.value, isNull, reason: 'back by the caret alone');
      });

      test('an undo or a redo opens nothing; the next typed character '
          'does', () {
        type('#leg x', caret: 4);
        suggestions.accept(
          suggestions.value!.suggestions.firstWhere((c) => c.term == '#Legday'),
        );
        expect(editor.codeLines[0].text, '#Legday x');

        editor.undo();
        expect(editor.codeLines[0].text, '#leg x');
        expect(editor.selection.baseOffset, 4);
        expect(suggestions.value, isNull, reason: 'undo is not typing');

        editor.redo();
        expect(editor.codeLines[0].text, '#Legday x');
        expect(suggestions.value, isNull, reason: 'redo is not typing');

        editor.replaceSelection('s');
        expect(offered(), ['#legdays']);
      });

      test('an undo inside an open session shuts it until the next typed '
          'character', () {
        type('#le');
        editor.replaceSelection('g');
        expect(suggestions.value, isNotNull);

        editor.undo();
        expect(suggestions.value, isNull);

        editor.replaceSelection('g');
        expect(suggestions.value, isNotNull);
      });

      test('switching autocomplete off and on leaves a completed tag '
          'shut', () {
        type('#leg x', caret: 4);
        suggestions.accept(
          suggestions.value!.suggestions.firstWhere((c) => c.term == '#Legday'),
        );

        suggestions.configure(enabled: false, trigger: '@');
        suggestions.configure(enabled: true, trigger: '@');

        expect(suggestions.value, isNull);
      });

      test('a dismissal ends when the caret leaves the tag', () {
        typeAt('#le\nplain', 0);
        suggestions.dismiss();
        expect(suggestions.value, isNull);

        editor.selection = const CodeLineSelection.collapsed(
          index: 1,
          offset: 5,
        );
        editor.selection = const CodeLineSelection.collapsed(
          index: 0,
          offset: 3,
        );
        // The line rewritten into another tag, key by key, at the same `#`.
        editor.deleteBackward();
        editor.deleteBackward();
        editor.replaceSelection('m');
        editor.replaceSelection('o');

        expect(editor.codeLines[0].text, '#mo');
        expect(offered(), ['#mobile', '#Monday']);
      });

      test('a tag that opens nothing keeps a typed-over ghost\'s session, '
          'so backspacing out of it brings the terms back', () {
        editor.text = '{{exercise}}';
        editor.selection = const CodeLineSelection(
          baseIndex: 0,
          baseOffset: 0,
          extentIndex: 0,
          extentOffset: 12,
        );
        editor.replaceSelection('ben');
        expect(offered(), ['Bench Press']);

        editor.replaceSelection(' #z');
        expect(editor.codeLines[0].text, 'ben #z');
        expect(suggestions.value, isNull);

        for (var i = 0; i < 3; i++) {
          editor.deleteBackward();
        }

        expect(editor.codeLines[0].text, 'ben');
        expect(offered(), ['Bench Press']);
      });
    });

    // A phone keyboard composes a word before it commits it.
    group('while the input method composes', () {
      test('a tag offers nothing; the commit opens it with the caret at '
          'the tag, and a completion leaves nothing composing', () {
        ime('#l', composing: const TextRange(start: 1, end: 2));
        expect(suggestions.value, isNull);
        ime('#le', composing: const TextRange(start: 1, end: 3));
        expect(suggestions.value, isNull);

        ime('#le');
        expect(editor.isComposing, isFalse);
        expect(offered(), contains('#legpress'));

        suggestions.accept(
          suggestions.value!.suggestions.firstWhere((c) => c.term == '#Legday'),
        );
        expect(editor.codeLines[0].text, '#Legday ');
        expect(editor.composing, TextRange.empty);
      });

      test('a word the keyboard only marks, then commits with the caret '
          'unmoved, opens nothing', () {
        editor.text = '#leg x';
        editor.selection = const CodeLineSelection.collapsed(
          index: 0,
          offset: 4,
        );
        // A tap: the keyboard marks the word under the caret, no text
        // changed, then commits it as it hides.
        for (final composing in const [
          TextRange(start: 1, end: 4),
          TextRange.empty,
        ]) {
          editor.edit(
            TextEditingValue(
              text: '#leg x',
              selection: const TextSelection.collapsed(offset: 4),
              composing: composing,
            ),
          );
        }

        expect(suggestions.value, isNull);
      });

      test('a caret the keyboard moves out of the tag while composing '
          'leaves it: put back, it opens nothing until typed in', () {
        type('#le xyz', caret: 3);
        expect(offered(), contains('#legpress'));

        editor.edit(
          const TextEditingValue(
            text: '#le xyz',
            selection: TextSelection.collapsed(offset: 6),
            composing: TextRange(start: 4, end: 7),
          ),
        );
        expect(suggestions.value, isNull);
        editor.edit(
          const TextEditingValue(
            text: '#le xyz',
            selection: TextSelection.collapsed(offset: 3),
          ),
        );
        expect(suggestions.value, isNull);

        editor.replaceSelection('g');
        expect(offered(), contains('#legpress'));
      });
    });

    group('a change nobody typed', () {
      test('a vocabulary term ending in a tag, accepted mid-line, leaves '
          'the bar shut', () {
        Vocabularies.updateCache([
          const Vocabulary(
            id: 'v1',
            name: 'Exercises',
            isEnabled: true,
            sortOrder: 0,
            items: [
              VocabularyItem(
                id: 'i1',
                vocabularyId: 'v1',
                term: 'Squat #legday',
                sortOrder: 0,
              ),
            ],
          ),
        ]);
        editor.text = '@sq x';
        editor.selection = const CodeLineSelection.collapsed(
          index: 0,
          offset: 3,
        );
        expect(offered(), ['Squat #legday']);

        suggestions.accept(suggestions.value!.suggestions.single);

        expect(editor.codeLines[0].text, 'Squat #legday x');
        expect(editor.selection.baseOffset, 13);
        expect(suggestions.value, isNull);
      });

      test('an insert the host makes from code opens nothing', () {
        var fromCode = false;
        final host = CodeLineEditingController();
        final watcher = VocabularySuggestionController(
          controller: host,
          onInsert: (_) {},
          isProgrammaticEdit: () => fromCode,
        )..configure(enabled: true, trigger: '@');
        addTearDown(() {
          watcher.dispose();
          host.dispose();
        });

        host.text = 'x';
        host.selection = const CodeLineSelection.collapsed(
          index: 0,
          offset: 1,
        );
        fromCode = true;
        host.replaceSelection(' #le');
        fromCode = false;
        expect(watcher.value, isNull);

        host.replaceSelection('g');
        expect(watcher.value, isNotNull, reason: 'typed after it, it opens');
      });

      test('a notification that carries no new value is no keystroke', () {
        type('#leg x', caret: 4);
        suggestions.accept(
          suggestions.value!.suggestions.firstWhere(
            (c) => c.term == '#Legday',
          ),
        );
        editor.undo();
        expect(suggestions.value, isNull);

        // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
        editor.notifyListeners();

        expect(suggestions.value, isNull);
      });
    });
  });

  test('the vocabulary trigger offers nothing while the input method '
      'composes, and opens on the commit', () {
    ime('@b', composing: const TextRange(start: 1, end: 2));
    expect(suggestions.value, isNull);
    ime('@be', composing: const TextRange(start: 1, end: 3));
    expect(suggestions.value, isNull);

    ime('@be');
    expect(offered(), ['Bench Press']);
  });

  group('what was learned', () {
    final picked = <(String, String)>[];
    VocabularyUsage? usage;

    setUp(() {
      picked.clear();
      usage = null;
      suggestions.dispose();
      suggestions = VocabularySuggestionController(
        controller: editor,
        onInsert: (insertion) {
          editor.replaceSelection(
            insertion.text,
            CodeLineSelection(
              baseIndex: insertion.lineIndex,
              baseOffset: insertion.start,
              extentIndex: insertion.lineIndex,
              extentOffset: insertion.end,
            ),
          );
        },
        usageSource: () => usage,
        onPick: (query, candidate) => picked.add((query, candidate.term)),
      )..configure(enabled: true, trigger: '@');
    });

    /// What the facade would publish for [learning] over its candidates.
    VocabularyUsage usageFor(VocabularyLearning learning) => VocabularyUsage.of(
      [for (final candidate in Vocabularies.candidates) candidate.foldedTerm],
      learning,
    );

    test('a trigger session reports the pick with its folded query', () {
      type('- 3x8 @BÉN');
      suggestions.accept(suggestions.value!.suggestions.single);

      expect(picked, [('ben', 'Bench Press')]);
      expect(editor.codeLines[0].text, '- 3x8 Bench Press ');
    });

    test('the bare trigger reports an empty query', () {
      type('@');
      suggestions.accept(
        suggestions.value!.suggestions.firstWhere((c) => c.term == 'Oats'),
      );

      expect(picked, [('', 'Oats')]);
    });

    test('a placeholder and an anchor report what they matched', () {
      type('- {{dead}} 3x8', caret: 8);
      suggestions.accept(suggestions.value!.suggestions.single);

      editor.text = '- {{exercise}} 3x8';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 14,
      );
      suggestions.accept(suggestions.value!.suggestions.first);

      editor.text = '- {{exercise}} 3x8';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 14,
      );
      editor.replaceSelection('ben');
      suggestions.accept(suggestions.value!.suggestions.single);

      expect(picked, [
        ('dead', 'Deadlift'),
        ('', 'Bench Press'),
        ('ben', 'Bench Press'),
      ]);
    });

    test('a dismissed session reports nothing', () {
      type('@ben');
      suggestions.dismiss();

      expect(picked, isEmpty);
    });

    test('the most used term heads the bare trigger, and the order alone '
        'replaces an open session\'s pills', () {
      final learning = VocabularyLearning()
        ..record('', 'oats', DateTime.utc(2026, 1, 1));
      usage = usageFor(learning);

      type('@');
      expect(offered(), ['Oats', 'Bench Press', 'Deadlift']);

      suggestions.configure(
        enabled: true,
        trigger: '@',
        options: const VocabularyMatchOptions(order: VocabularyOrder.listed),
      );
      expect(offered(), ['Bench Press', 'Deadlift', 'Oats']);

      suggestions.configure(enabled: true, trigger: '@');
      expect(offered(), ['Oats', 'Bench Press', 'Deadlift']);
    });

    test('refresh takes what is learned now into an open session, with no '
        'keystroke and no option changed', () {
      final learning = VocabularyLearning()
        ..record('', 'oats', DateTime.utc(2026, 1, 1));
      usage = usageFor(learning);

      type('@');
      expect(offered(), ['Oats', 'Bench Press', 'Deadlift']);

      usage = usageFor(VocabularyLearning());
      suggestions.configure(enabled: true, trigger: '@');
      expect(offered(), ['Oats', 'Bench Press', 'Deadlift']);

      suggestions.refresh();
      expect(offered(), ['Bench Press', 'Deadlift', 'Oats']);
    });

    test('the pick remembered for the letters typed leads', () {
      Vocabularies.updateCache([
        const Vocabulary(
          id: 'v1',
          name: 'Exercises',
          isEnabled: true,
          sortOrder: 0,
          items: [
            VocabularyItem(
              id: 'i1',
              vocabularyId: 'v1',
              term: 'Row',
              sortOrder: 0,
            ),
            VocabularyItem(
              id: 'i2',
              vocabularyId: 'v1',
              term: 'Rope Climb',
              sortOrder: 1,
            ),
            VocabularyItem(
              id: 'i3',
              vocabularyId: 'v1',
              term: 'Barbell Row',
              sortOrder: 2,
            ),
          ],
        ),
      ]);
      type('@r');
      expect(offered(), ['Row', 'Rope Climb', 'Barbell Row']);

      usage = usageFor(
        VocabularyLearning()
          ..record('r', 'barbell row', DateTime.utc(2026, 1, 1)),
      );
      type('');
      type('@r');

      expect(offered(), ['Barbell Row', 'Row', 'Rope Climb']);
    });

    test('a tag session neither reads the usage nor reports its pick', () {
      TagCatalog.updateCache(const [
        CatalogTag(tag: 'legpress', folded: 'legpress', noteCount: 7),
        CatalogTag(tag: 'Legday', folded: 'legday', noteCount: 5),
        CatalogTag(tag: 'lunge', folded: 'lunge', noteCount: 1),
      ]);
      addTearDown(TagCatalog.resetCache);
      // A view as long as the tag candidates, so only the session's own
      // refusal keeps it from reordering them.
      usage = VocabularyUsage(
        keys: Float64List.fromList([1, 2, 3]),
        picks: const {'l': '#lunge'},
      );

      editor.text = '#';
      editor.selection = const CodeLineSelection.collapsed(index: 0, offset: 1);
      editor.replaceSelection('l');
      expect(offered(), ['#legpress', '#Legday', '#lunge']);

      suggestions.accept(suggestions.value!.suggestions.first);
      expect(editor.codeLines[0].text, '#legpress ');
      expect(picked, isEmpty);
    });
  });

  test('the facade\'s usage is read by default, and never over candidates '
      'of another source', () {
    Vocabularies.updateUsage(
      VocabularyLearning()..record('', 'oats', DateTime.utc(2026, 1, 1)),
    );

    type('@');
    expect(offered(), ['Oats', 'Bench Press', 'Deadlift']);

    final other = CodeLineEditingController();
    final own = VocabularySuggestionController(
      controller: other,
      onInsert: (_) {},
      candidateSource: () => Vocabularies.candidates.reversed.toList(),
    )..configure(enabled: true, trigger: '@');
    addTearDown(() {
      own.dispose();
      other.dispose();
    });
    other.text = '@';
    other.selection = const CodeLineSelection.collapsed(index: 0, offset: 1);

    expect(
      [for (final candidate in own.value!.suggestions) candidate.term],
      ['Oats', 'Deadlift', 'Bench Press'],
      reason: 'its own list order, with no view laid over it',
    );
  });

  // Every word of a sentence starts something, and each set of pills takes
  // the toolbar's place: the word session offers only what the word starts,
  // and opens only on typing.
  group('the word session', () {
    final picked = <(String, String)>[];

    setUp(() {
      picked.clear();
      Vocabularies.updateCache([
        const Vocabulary(
          id: 'ex',
          name: 'Exercises',
          isEnabled: true,
          sortOrder: 0,
          items: [
            VocabularyItem(
              id: 'e0',
              vocabularyId: 'ex',
              term: 'Squat',
              sortOrder: 0,
            ),
            VocabularyItem(
              id: 'e1',
              vocabularyId: 'ex',
              term: 'Squat Jump',
              sortOrder: 1,
            ),
            VocabularyItem(
              id: 'e2',
              vocabularyId: 'ex',
              term: 'Front Squat',
              sortOrder: 2,
            ),
            VocabularyItem(
              id: 'e3',
              vocabularyId: 'ex',
              term: 'Bench Press ;; bp, flat bench',
              sortOrder: 3,
            ),
            VocabularyItem(
              id: 'e4',
              vocabularyId: 'ex',
              term: 'Deadlift',
              sortOrder: 4,
            ),
          ],
        ),
        const Vocabulary(
          id: 'people',
          name: 'People',
          isEnabled: true,
          sortOrder: 1,
          byNameOnly: true,
          items: [
            VocabularyItem(
              id: 'p0',
              vocabularyId: 'people',
              term: 'Squire Tom',
              sortOrder: 0,
            ),
          ],
        ),
      ]);
      suggestions.dispose();
      suggestions = VocabularySuggestionController(
        controller: editor,
        onInsert: (insertion) {
          editor.replaceSelection(
            insertion.text,
            CodeLineSelection(
              baseIndex: insertion.lineIndex,
              baseOffset: insertion.start,
              extentIndex: insertion.lineIndex,
              extentOffset: insertion.end,
            ),
          );
        },
        onPick: (query, candidate) => picked.add((query, candidate.term)),
      )..configure(enabled: true, trigger: '@', whileTyping: true);
    });

    /// Leaves [text] on line 0 with the caret at [caret] (its end when
    /// omitted), the character before the caret arriving as a keystroke.
    void typeKey(String text, {int? caret}) {
      final at = caret ?? text.length;
      final before = text.replaceRange(at - 1, at, '');
      if (editor.text != before) editor.text = before;
      editor.selection = CodeLineSelection.collapsed(index: 0, offset: at - 1);
      editor.replaceSelection(text.substring(at - 1, at));
    }

    /// Types [letters] one key at a time at the caret.
    void keys(String letters) {
      for (var i = 0; i < letters.length; i++) {
        editor.replaceSelection(letters[i]);
      }
    }

    test('stays shut while the switch is off', () {
      suggestions.configure(enabled: true, trigger: '@');

      keys('squ');
      expect(editor.codeLines[0].text, 'squ');
      expect(suggestions.value, isNull);
    });

    test('opens on the third letter typed, unscoped and marked a word', () {
      keys('s');
      expect(suggestions.value, isNull);
      keys('q');
      expect(suggestions.value, isNull, reason: 'two letters open nothing');

      keys('u');
      expect(offered(), ['Squat', 'Squat Jump']);
      final session = suggestions.value!;
      expect(session.isWord, isTrue);
      expect(session.isTag, isFalse);
      expect(session.start, 0);
      expect(session.end, 3);
      expect(session.scopeNames, isEmpty);
      expect(session.query, 'squ');
      expect(session.atLineStart, isTrue);

      // It follows the word as letters come and go.
      keys('a');
      expect(offered(), ['Squat', 'Squat Jump']);
      editor.deleteBackward();
      editor.deleteBackward();
      expect(editor.codeLines[0].text, 'sq');
      expect(suggestions.value, isNull, reason: 'under three letters');
      keys('u');
      expect(offered(), ['Squat', 'Squat Jump']);

      // A space ends the word.
      keys(' ');
      expect(suggestions.value, isNull);
    });

    test('the caret arriving in a word opens nothing, at its end or '
        'inside it', () {
      editor.text = 'did squ today';
      for (final caret in [7, 5, 13]) {
        editor.selection = CodeLineSelection.collapsed(
          index: 0,
          offset: caret,
        );
        expect(suggestions.value, isNull, reason: 'caret at $caret');
      }

      // A letter typed with a word character after the caret is inside
      // a word.
      typeKey('squx', caret: 3);
      expect(suggestions.value, isNull);
    });

    test('an undo or a redo opens nothing; the next letter typed does', () {
      keys('squ');
      expect(suggestions.value, isNotNull);
      keys('a');

      editor.undo();
      expect(suggestions.value, isNull, reason: 'undo is not typing');
      editor.redo();
      expect(suggestions.value, isNull, reason: 'redo is not typing');

      keys('t');
      expect(editor.codeLines[0].text, endsWith('t'));
      expect(suggestions.value?.isWord, isTrue);
    });

    test('a write the host makes from code opens nothing', () {
      var fromCode = false;
      final host = CodeLineEditingController();
      final watcher = VocabularySuggestionController(
        controller: host,
        onInsert: (_) {},
        isProgrammaticEdit: () => fromCode,
      )..configure(enabled: true, trigger: '@', whileTyping: true);
      addTearDown(() {
        watcher.dispose();
        host.dispose();
      });

      host.text = 'x ';
      host.selection = const CodeLineSelection.collapsed(index: 0, offset: 2);
      fromCode = true;
      host.replaceSelection('squ');
      fromCode = false;
      expect(watcher.value, isNull);

      host.replaceSelection('a');
      expect(watcher.value?.isWord, isTrue, reason: 'typed after it, it opens');
    });

    test('a fence line, a line past the styled length and a composing '
        'region open nothing', () {
      suggestions.configure(
        enabled: true,
        trigger: '@',
        whileTyping: true,
        isFenceLine: (_) => true,
      );
      keys('squ');
      expect(suggestions.value, isNull);

      suggestions.configure(enabled: true, trigger: '@', whileTyping: true);
      final long = '${'x' * MarkdownEditorSpanBuilder.maxStyledLineLength} squ';
      typeKey(long);
      expect(suggestions.value, isNull);

      editor.text = '';
      ime('s', composing: const TextRange(start: 0, end: 1));
      ime('sq', composing: const TextRange(start: 0, end: 2));
      ime('squ', composing: const TextRange(start: 0, end: 3));
      expect(suggestions.value, isNull);
      // The commit with the caret at the word is typing.
      ime('squ');
      expect(offered(), ['Squat', 'Squat Jump']);
    });

    test('a word glued to what stands before it opens nothing; after a '
        'space or a tab it opens', () {
      for (final text in ['xsqu', '(squ', '5squ', '#squ', 'a.squ']) {
        typeKey(text);
        expect(suggestions.value, isNull, reason: text);
      }
      for (final text in ['did squ', '-\tsqu', '\tsqu']) {
        typeKey(text);
        expect(offered(), ['Squat', 'Squat Jump'], reason: text);
      }
      typeKey('did squ');
      expect(suggestions.value!.atLineStart, isFalse);
    });

    test('a placeholder, a trigger run, an anchor and a tag still win at '
        'the same caret', () {
      typeKey('{{ squ }}', caret: 6);
      expect(suggestions.value!.isWord, isFalse);
      expect(suggestions.value!.start, 0);

      typeKey('@front squ');
      expect(offered(), ['Front Squat']);
      expect(suggestions.value!.isWord, isFalse);
      expect(suggestions.value!.start, 0);

      editor.text = '- {{exercise}}';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 14,
      );
      editor.replaceSelection('squ');
      expect(suggestions.value!.isWord, isFalse);
      expect(suggestions.value!.scopeNames, ['Exercises']);

      TagCatalog.updateCache(const [
        CatalogTag(tag: 'squats', folded: 'squats', noteCount: 1),
      ]);
      addTearDown(TagCatalog.resetCache);
      typeKey('x #squ');
      expect(offered(), ['#squats']);
      expect(suggestions.value!.isTag, isTrue);
    });

    test('only terms and keywords the word starts are offered', () {
      // A word start of a later word, and the near misses, are out.
      for (final word in ['pres', 'jump', 'dedl', 'sqat', 'bnch', 'fsq']) {
        typeKey('x $word');
        expect(suggestions.value, isNull, reason: word);
      }
      // The trigger still reads them.
      typeKey('x @dedl');
      expect(offered(), ['Deadlift']);
      typeKey('x @pres');
      expect(offered(), ['Bench Press']);

      typeKey('x ben');
      expect(offered(), ['Bench Press']);
      // A keyword's start, and a keyword typed whole and past.
      typeKey('x fla');
      expect(offered(), ['Bench Press']);
      typeKey('x flat');
      expect(offered(), ['Bench Press']);
      typeKey('x bpx');
      expect(suggestions.value, isNull);
    });

    test('a list offered only by name is out', () {
      typeKey('x squi');
      expect(suggestions.value, isNull);
      typeKey('x @people:squi');
      expect(offered(), ['Squire Tom']);
    });

    test('the pick remembered for the word leads, even one the word does '
        'not start, as far as the matching mode reaches', () {
      Vocabularies.updateUsage(
        VocabularyLearning()
          ..record('sqt', 'squat', DateTime.utc(2026, 1, 1))
          ..record('squ', 'front squat', DateTime.utc(2026, 1, 2)),
      );

      typeKey('x squ');
      expect(offered(), ['Front Squat', 'Squat', 'Squat Jump']);

      typeKey('x sqt');
      expect(offered(), ['Squat']);

      // Starts never reads scattered letters, so the pick is not reached.
      suggestions.configure(
        enabled: true,
        trigger: '@',
        whileTyping: true,
        options: const VocabularyMatchOptions(
          matching: VocabularyMatching.starts,
        ),
      );
      typeKey('x sqt');
      expect(suggestions.value, isNull);
    });

    test('the term exactly as typed is not offered; another case is', () {
      typeKey('x Squat');
      expect(offered(), ['Squat Jump']);

      typeKey('x squat');
      expect(offered(), ['Squat', 'Squat Jump']);

      suggestions.accept(suggestions.value!.suggestions.first);
      expect(editor.codeLines[0].text, 'x Squat ');
    });

    test('accepting replaces exactly the word, one undo step, and reports '
        'the folded word', () {
      typeKey('- 3x8 SQU 60kg', caret: 9);
      suggestions.accept(suggestions.value!.suggestions.first);

      expect(editor.codeLines[0].text, '- 3x8 Squat 60kg');
      expect(picked, [('squ', 'Squat')]);
      expect(suggestions.value, isNull);

      editor.undo();
      expect(editor.codeLines[0].text, '- 3x8 SQU 60kg');
      expect(suggestions.value, isNull);

      // At the line's end it gains the space, unless the option is off.
      typeKey('- 3x8 squ');
      suggestions.accept(suggestions.value!.suggestions.first);
      expect(editor.codeLines[0].text, '- 3x8 Squat ');

      suggestions.configure(
        enabled: true,
        trigger: '@',
        whileTyping: true,
        spaceAfterInsert: false,
      );
      typeKey('- 3x8 squ');
      suggestions.accept(suggestions.value!.suggestions.first);
      expect(editor.codeLines[0].text, '- 3x8 Squat');
      expect(suggestions.value, isNull, reason: 'the completion is no typing');
    });

    test('a dismissal holds for the word and lets go at the next word, or '
        'once the word is erased', () {
      keys('squ');
      suggestions.dismiss();
      expect(suggestions.value, isNull);

      keys('a');
      expect(suggestions.value, isNull, reason: 'more letters, same word');

      keys(' squ');
      expect(editor.codeLines[0].text, 'squa squ');
      expect(offered(), ['Squat', 'Squat Jump']);

      suggestions.dismiss();
      for (var i = 0; i < 3; i++) {
        editor.deleteBackward();
      }
      expect(editor.codeLines[0].text, 'squa ');
      keys('ben');
      expect(offered(), ['Bench Press']);
    });

    test('a term just written is not offered again: a Backspace over its '
        'space opens nothing, and the next change to it is typing', () {
      keys('squ');
      suggestions.accept(suggestions.value!.suggestions.first);
      expect(editor.codeLines[0].text, 'Squat ');
      editor.deleteBackward();
      expect(editor.codeLines[0].text, 'Squat');
      expect(suggestions.value, isNull);

      // A letter erased from it, then typed again: an ordinary word.
      editor.deleteBackward();
      expect(offered(), ['Squat', 'Squat Jump']);
      keys('t');
      expect(offered(), ['Squat Jump']);
    });

    test('the same after the trigger, a placeholder, and a term of several '
        'words, whose last word starts another term', () {
      typeKey('x @squ');
      suggestions.accept(suggestions.value!.suggestions.first);
      editor.deleteBackward();
      expect(editor.codeLines[0].text, 'x Squat');
      expect(suggestions.value, isNull);

      editor.text = '- {{exercise}}';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 14,
      );
      suggestions.accept(suggestions.value!.suggestions.first);
      editor.deleteBackward();
      expect(editor.codeLines[0].text, '- Squat');
      expect(suggestions.value, isNull);

      typeKey('x fro');
      suggestions.accept(suggestions.value!.suggestions.single);
      editor.deleteBackward();
      expect(editor.codeLines[0].text, 'x Front Squat');
      expect(suggestions.value, isNull);
    });

    test('a typed-over placeholder whose list offers nothing keeps its slot '
        'from the other lists', () {
      editor.text = '- {{people}}';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 12,
      );
      expect(offered(), ['Squire Tom']);
      keys('dea');
      expect(editor.codeLines[0].text, '- dea');
      expect(suggestions.value, isNull, reason: 'Deadlift is not a person');

      // Past the anchor's run, the next word is an ordinary one again.
      keys('d  squ');
      expect(offered(), ['Squat', 'Squat Jump']);
      expect(suggestions.value!.isWord, isTrue);
    });

    test('a term gains no space before punctuation that closes onto it, in '
        'every term session', () {
      for (final next in const [
        ',',
        '.',
        ';',
        ':',
        '!',
        '?',
        ')',
        ']',
        '}',
        '"',
        "'",
        '…',
      ]) {
        typeKey('did squ$next then', caret: 7);
        suggestions.accept(suggestions.value!.suggestions.first);
        expect(editor.codeLines[0].text, 'did Squat$next then', reason: next);
      }

      typeKey('did @squ, then', caret: 8);
      suggestions.accept(suggestions.value!.suggestions.first);
      expect(editor.codeLines[0].text, 'did Squat, then');

      editor.text = '- {{exercise}}, then';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 14,
      );
      suggestions.accept(suggestions.value!.suggestions.first);
      expect(editor.codeLines[0].text, '- Squat, then');

      editor.text = '- {{exercise}}.';
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 14,
      );
      editor.replaceSelection('s');
      expect(suggestions.value!.scopeNames, ['Exercises']);
      suggestions.accept(suggestions.value!.suggestions.first);
      expect(editor.codeLines[0].text, '- Squat.');

      // Any other character still gains the space.
      typeKey('did squ-x', caret: 7);
      suggestions.accept(suggestions.value!.suggestions.first);
      expect(editor.codeLines[0].text, 'did Squat -x');
    });

    test('a caret the keyboard moves out of the word while composing '
        'leaves it: put back, it opens nothing until typed in', () {
      editor.text = ' xyz';
      editor.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
      keys('squ');
      expect(offered(), ['Squat', 'Squat Jump']);

      editor.edit(
        const TextEditingValue(
          text: 'squ xyz',
          selection: TextSelection.collapsed(offset: 6),
          composing: TextRange(start: 4, end: 7),
        ),
      );
      expect(suggestions.value, isNull);
      editor.edit(
        const TextEditingValue(
          text: 'squ xyz',
          selection: TextSelection.collapsed(offset: 3),
        ),
      );
      expect(suggestions.value, isNull);

      keys('a');
      expect(offered(), ['Squat', 'Squat Jump']);
    });

    test('a range selection closes the session; the caret put back at the '
        'word\'s end opens nothing until the next keystroke', () {
      keys('squ');
      expect(suggestions.value, isNotNull);

      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 1,
        extentIndex: 0,
        extentOffset: 3,
      );
      expect(suggestions.value, isNull);
      editor.selection = const CodeLineSelection.collapsed(index: 0, offset: 3);
      expect(suggestions.value, isNull);

      keys('a');
      expect(offered(), ['Squat', 'Squat Jump']);
    });

    test('a word one unit past a trigger\'s longest run opens nothing', () {
      final long = 'q' * (VocabularyTrigger.maxQueryLength + 6);
      Vocabularies.updateCache([
        Vocabulary(
          id: 'long',
          name: 'Long',
          isEnabled: true,
          sortOrder: 0,
          items: [
            VocabularyItem(
              id: 'l0',
              vocabularyId: 'long',
              term: long,
              sortOrder: 0,
            ),
          ],
        ),
      ]);

      typeKey('x ${long.substring(0, VocabularyTrigger.maxQueryLength)}');
      expect(offered(), [long]);
      typeKey('x ${long.substring(0, VocabularyTrigger.maxQueryLength + 1)}');
      expect(suggestions.value, isNull);
    });

    test('a dismissal is for the kind of session dismissed', () {
      keys('@squ');
      suggestions.dismiss();
      for (var i = 0; i < 4; i++) {
        editor.deleteBackward();
      }
      expect(editor.codeLines[0].text, '');
      keys('squ');
      expect(offered(), ['Squat', 'Squat Jump']);
      expect(suggestions.value!.isWord, isTrue);

      // The reverse: a trigger written over a dismissed word.
      typeKey('x squ');
      suggestions.dismiss();
      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 5,
      );
      keys('@');
      expect(suggestions.value!.isWord, isFalse);
      expect(suggestions.value!.start, 2);
    });

    test('a dismissed word is that word: one letter erased and typed again '
        'stays dismissed, another word written over it is offered', () {
      keys('x squ');
      suggestions.dismiss();
      editor.deleteBackward();
      keys('u');
      expect(editor.codeLines[0].text, 'x squ');
      expect(suggestions.value, isNull);

      editor.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 2,
        extentIndex: 0,
        extentOffset: 5,
      );
      keys('fro');
      expect(editor.codeLines[0].text, 'x fro');
      expect(offered(), ['Front Squat']);
    });

    test('switching the option off closes its session', () {
      keys('squ');
      expect(suggestions.value, isNotNull);

      suggestions.configure(enabled: true, trigger: '@');
      expect(suggestions.value, isNull);

      suggestions.configure(enabled: true, trigger: '@', whileTyping: true);
      expect(suggestions.value, isNull, reason: 'switching on is no typing');
    });
  });
}
