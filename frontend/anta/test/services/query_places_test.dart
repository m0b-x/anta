import 'package:anta/services/folder_search_service.dart';
import 'package:anta/utils/tag_extractor.dart';
import 'package:flutter_test/flutter_test.dart';

/// Where what a query looks for stands in a text: by the same rules that make
/// the note a hit, so that a surface can show why it is one.
void main() {
  /// Each place as its term and the piece of [text] that it is.
  List<(String, String)> places(
    String query,
    String text, {
    bool wholeTags = false,
  }) => [
    for (final place in QuickQuery.parse(
      query,
    ).placesIn(text, wholeTags: wholeTags))
      (place.term, text.substring(place.start, place.end)),
  ];

  /// [query] without its tags, for a title has none.
  String wordsOf(String query) => splitQueryTags(query).rest;

  test('a word is wherever its letters are, one of two letters only where '
      'another word begins', () {
    expect(places('plan', 'Plan, airplane'), [
      ('plan', 'Plan'),
      ('plan', 'plan'),
    ]);
    expect(places('pl', 'Plan, apple, PL'), [('pl', 'Pl'), ('pl', 'PL')]);
  });

  test('the places come as the text has them, not as the query', () {
    expect(places('sunday #meal plan', 'A plan, #meals on Sunday'), [
      ('plan', 'plan'),
      ('#meal', '#meal'),
      ('sunday', 'Sunday'),
    ]);
  });

  test('a letter that is folded to two keeps the places where they are', () {
    expect(places('strasse', 'Gro\u00DFe Stra\u00DFe 5'), [
      ('strasse', 'Stra\u00DFe'),
    ]);
    expect(places('five', 'Gro\u00DFe Stra\u00DFe, five'), [('five', 'five')]);
  });

  test('a tag is found by how it begins while it is typed, and whole in a '
      'full search', () {
    const text = '#leg #legs #L\u00C9G';
    expect(places('#leg', text), [
      ('#leg', '#leg'),
      ('#leg', '#leg'),
      ('#leg', '#L\u00C9G'),
    ]);
    expect(places('#leg', text, wholeTags: true), [
      ('#leg', '#leg'),
      ('#leg', '#L\u00C9G'),
    ]);
  });

  test('a tag is one only where the editor has one', () {
    const text = '`#leg` www.a.com/#leg a#leg and #leg';
    expect(places('#leg', text), hasLength(1));
    final found = <String>[];
    visitTags(text, (start, end) => found.add(text.substring(start, end)));
    expect(found, ['#leg']);
    expect(extractTags(text, cache: false), ['leg']);
  });

  test('what no search looks for is nowhere', () {
    expect(places('a', 'a b'), isEmpty);
    expect(places('  ', 'a b'), isEmpty);
    expect(places('plan', ''), isEmpty);
  });

  test('a hit has a place for each term, and a text without one is no hit', () {
    const notes = [
      ('Meal plan', 'Sunday: soup'),
      ('Airplane', 'a sun and a meal'),
      ('Apple', 'pl and #Meals'),
      ('Stra\u00DFe', '#meal, planned'),
      ('Pl', 'nothing here'),
      ('', '#sunday `#meal`'),
    ];
    const queries = [
      'pl',
      'plan',
      'meal plan',
      'sun meal',
      '#meal',
      '#meal pl',
      'strasse #meal',
      '#sunday',
      'su',
    ];
    var hits = 0;
    for (final query in queries) {
      final words = tokenizeForSearch(query);
      final (:tags, rest: _) = splitQueryTags(query);
      final quick = QuickQuery.parse(query);
      final terms = {...quick.words, for (final tag in tags) '#$tag'};
      for (final (title, text) in notes) {
        final carried = tagProjection(text);
        final isHit =
            tags.every((tag) => carried.contains(' #$tag ')) &&
            searchScore(title, text, words) != null;
        final placed = {
          for (final (term, _) in [
            ...places(wordsOf(query), title, wholeTags: true),
            ...places(query, text, wholeTags: true),
          ])
            term,
        };
        expect(
          placed.containsAll(terms),
          isHit,
          reason: '"$query" in "$title" / "$text"',
        );
        if (isHit) hits++;
      }
    }
    expect(hits, greaterThan(10));
  });
}
