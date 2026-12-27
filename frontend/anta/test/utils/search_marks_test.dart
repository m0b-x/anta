import 'package:anta/models/note_metadata.dart';
import 'package:anta/services/folder_search_service.dart';
import 'package:anta/utils/search_marks.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where the row of a note that was found shows what was looked for.
void main() {
  /// Each marked piece of [marked], in their order.
  List<String> pieces(MarkedText marked) => [
    for (final mark in marked.marks) mark.textInside(marked.text),
  ];

  List<String> marks(String query, String text, {bool isFull = false}) =>
      pieces(SearchMarks(query, isFull: isFull).mark(text));

  /// A hit as a quick search has it, or as a full one has with [text].
  SearchResult hitOf(
    String query, {
    String title = 'Notes',
    String preview = '',
    String? text,
  }) {
    final at = DateTime.utc(2026);
    return SearchResult(
      metadata: NoteMetadata(
        id: 'n',
        folderId: 'f',
        title: title,
        preview: preview,
        contentLength: (text ?? preview).length,
        chunkCount: 1,
        isCompressed: false,
        createdAt: at,
        updatedAt: at,
      ),
      matches: FolderSearchService.matchesIn(
        query,
        title: title,
        text: text ?? preview,
      ),
      relevanceScore: 1,
    );
  }

  group('what is marked', () {
    test('is every place of a word, by its letters alone', () {
      expect(marks('plan', 'Plan, Plank and a pl\u00E1n'), [
        'Plan',
        'Plan',
        'pl\u00E1n',
      ]);
      expect(marks('strasse', 'Lange Stra\u00DFe'), ['Stra\u00DFe']);
    });

    test('is a word of two letters only where another word begins', () {
      expect(marks('pl', 'Apple plan, PL and _pl'), ['pl', 'PL']);
      // A letter of two code units is one as well.
      expect(marks('pl', '\u{1D49C}pl \u{1F3CB}pl'), ['pl']);
    });

    test('is no single letter', () {
      expect(marks('p', 'p plan'), isEmpty);
      expect(marks('p plan', 'p plan'), ['plan']);
    });

    test('is each of several words, and one piece where they stand side by '
        'side', () {
      expect(marks('meal sunday', 'Sunday is for the meal'), [
        'Sunday',
        'meal',
      ]);
      expect(marks('bench press', 'Bench  press, then a press, bench'), [
        'Bench  press',
        'press',
        'bench',
      ]);
      expect(marks('plan lank', 'A plank'), ['plank']);
    });

    test('is a tag from its start, and only a whole one of a full search', () {
      const text = 'A leg, #legs, `#leg`, a#leg, www.a.com/#leg and #Leg';
      expect(marks('#leg', text), ['#leg', '#Leg']);
      expect(marks('#leg', text, isFull: true), ['#Leg']);
      expect(marks('#leg day', '#leg days', isFull: true), ['#leg day']);
    });

    test('is a whole character where a letter has a mark of its own', () {
      expect(marks('cafe', 'A cafe\u0301 there'), ['cafe\u0301']);
    });
  });

  group('the excerpt', () {
    test('starts at most twelve characters before the hit, and says that it '
        'was cut', () {
      for (final (text, shown) in [
        ('hit first', 'hit first'),
        ('123456789 1 hit', '123456789 1 hit'),
        ('123456789 12 hit', '…23456789 12 hit'),
        ('a word 123456789 1 hit', '…123456789 1 hit'),
        ('a\nline and\r\n\tone hit', '…e and   one hit'),
        // A character of several code units is whole or not there.
        ('ab\u{1F3CB}123456789 1hit', '…123456789 1hit'),
        ('xe\u0301123456789 1hit', '…123456789 1hit'),
      ]) {
        final excerpt = SearchMarks(
          'hit',
          isFull: true,
        ).excerptOf(hitOf('hit', text: text));
        expect(excerpt.text, shown);
        expect(pieces(excerpt), ['hit']);
      }
    });

    test('ends with a whole character', () {
      final text = 'hit${'a' * 29}\u{1F3CB} and more';
      final hit = hitOf('hit', text: text);
      expect(hit.matches.single.text.length, 33);
      final excerpt = SearchMarks('hit', isFull: true).excerptOf(hit);
      expect(excerpt.text, 'hit${'a' * 29}');
    });

    test('has all of what was looked for that is in it marked', () {
      final hit = hitOf('plan', preview: 'A plan, a plank, no other');
      final excerpt = SearchMarks('plan', isFull: false).excerptOf(hit);
      expect(excerpt.text, 'A plan, a plank, no other');
      expect(excerpt.marks, hasLength(2));
    });

    test('is how the text begins where the title alone has it', () {
      final hit = hitOf('plan', title: 'Plan', preview: '\n  \n One\nTwo');
      final marks = SearchMarks('plan', isFull: false);
      expect(marks.excerptOf(hit).text, 'One');
      expect(marks.excerptOf(hit).marks, isEmpty);
      expect(marks.isTold(hit), isTrue);
      expect(marks.excerptOf(hitOf('plan', title: 'Plan')).text, isEmpty);
    });

    test('is where a word that the title has not is', () {
      final hit = hitOf(
        'plan sunday',
        title: 'Plan',
        preview: 'The plan is to have none, and to say so.\nNot before Sunday',
      );
      final marks = SearchMarks('plan sunday', isFull: false);
      expect(marks.excerptOf(hit).text, '…Not before Sunday');
      expect(pieces(marks.excerptOf(hit)), ['Sunday']);
      expect(marks.isTold(hit), isTrue);
    });

    test('is not where the letters are in the middle of a word', () {
      const preview = 'Milk and eggs, and then an apple a day';
      final hit = hitOf('pl', title: 'Plan', preview: preview);
      expect(hit.matches, hasLength(2));
      final marks = SearchMarks('pl', isFull: false);
      expect(marks.excerptOf(hit).text, preview);
      expect(marks.excerptOf(hit).marks, isEmpty);
    });
  });

  group('a hit does not say why it is one', () {
    test('where a word is neither in its title nor in its preview', () {
      final marks = SearchMarks('meal sunday', isFull: false);
      bool isTold(String title, String preview) =>
          marks.isTold(hitOf('meal sunday', title: title, preview: preview));
      expect(isTold('Sunday', 'A meal'), isTrue);
      expect(isTold('Notes', 'A meal on Sunday'), isTrue);
      expect(isTold('Sunday', 'Milk and eggs'), isFalse);
      expect(isTold('Notes', 'Milk and eggs'), isFalse);
    });

    test('unless the text it was found in was at hand', () {
      final text = '${'milk and eggs, ' * 20}a meal';
      expect(
        SearchMarks(
          'meal',
          isFull: true,
        ).isTold(hitOf('meal', preview: 'milk and eggs', text: text)),
        isTrue,
      );
    });
  });

  group('the place in a text', () {
    SearchMatch? placeIn(String query, String text, {String title = 'Notes'}) =>
        SearchMarks(query, isFull: true).placeIn(text, title: title);

    String? wordsOf(SearchMatch? place) =>
        place?.text.substring(place.startIndex, place.endIndex);

    test('is the first where one word is as good as another', () {
      final place = placeIn('plan', 'one plan, two plans')!;
      expect(wordsOf(place), 'plan');
      expect(place.startIndex, 4);
    });

    test('has the most of what the title has not', () {
      final far = 'x' * 60;
      expect(
        wordsOf(placeIn('plan sunday', 'plan $far sunday', title: 'Sunday')),
        'plan',
      );
      expect(
        wordsOf(placeIn('plan sunday', 'plan $far sunday', title: 'Plan')),
        'sunday',
      );
    });

    test('has the most words of all, and those the nearest to each other', () {
      final far = 'x' * 60;
      expect(
        wordsOf(placeIn('meal plan', 'meal $far plan of a meal')),
        'plan of a meal',
      );
      expect(
        wordsOf(placeIn('meal plan', 'meal in the plan $far plan a meal')),
        'plan a meal',
      );
      // One that the title has as well is still better than none.
      expect(
        wordsOf(placeIn('meal plan', 'plan $far a meal plan', title: 'Meal')),
        'meal plan',
      );
      // Farther from one another than a line is long.
      expect(wordsOf(placeIn('meal plan', 'meal $far plan')), 'meal');
    });

    test('is nowhere in a text that has none of it', () {
      expect(placeIn('plan', 'nothing of the kind'), isNull);
      expect(placeIn('plan', ''), isNull);
    });

    test('keeps enough round it for a line, and no more', () {
      final place = placeIn('plan', '${'a' * 90} plan ${'b' * 90}')!;
      expect(place.startIndex, 24);
      expect(place.text.length - place.endIndex, 40);
    });
  });

  group('a text cut at its start', () {
    final marked = SearchMarks(
      'late',
      isFull: false,
    ).mark('Plate, a title that is much too long and has it late');

    test('says so, and has the marks that are left where they are now', () {
      expect(pieces(marked), ['late', 'late']);
      final shown = marked.cutBefore(marked.marks.last.start);
      expect(shown.text, '…and has it late');
      expect(pieces(shown), ['late']);
      expect(marked.cutBefore(48, lead: 0).text, '…late');
    });

    test('is as it was where nothing is to go', () {
      expect(marked.cutBefore(12), same(marked));
      expect(marked.cutBefore(0, lead: 0), same(marked));
    });
  });
}
