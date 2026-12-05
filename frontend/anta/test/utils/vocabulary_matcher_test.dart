import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/utils/vocabulary_matcher.dart';

/// Ranking rules for the suggestion bar.
///
/// The tie-break matters as much as the classes: candidates arrive ordered by
/// `(vocabularySortOrder, itemSortOrder)`, and that order — the user's own —
/// must survive inside every class
/// (`docs/vocabulary-autocomplete-rework-roadmap.md` §4.1).
void main() {
  VocabularyCandidate candidate(
    String term, {
    String vocabularyId = 'v1',
    String vocabularyName = 'Exercises',
    int vocabularySortOrder = 0,
    int itemSortOrder = 0,
    List<String> keywords = const [],
  }) {
    return VocabularyCandidate.of(
      term: term,
      vocabularyId: vocabularyId,
      vocabularyName: vocabularyName,
      vocabularySortOrder: vocabularySortOrder,
      itemSortOrder: itemSortOrder,
      keywords: keywords,
    );
  }

  List<String> terms(List<VocabularyCandidate> results) => [
    for (final result in results) result.term,
  ];

  const loose = VocabularyMatchOptions(matching: VocabularyMatching.loose);
  const starts = VocabularyMatchOptions(matching: VocabularyMatching.starts);

  group('the candidate', () {
    test('folds once and records where each word starts', () {
      final built = candidate('Push-up  Împins/legs');

      expect(built.foldedTerm, 'push-up  impins/legs');
      expect(built.wordStarts, [0, 5, 9, 16]);
      expect(built.keywords, isEmpty);
    });

    test('folds its keywords with their own word starts', () {
      final built = candidate('Bench Press', keywords: ['BP', 'Flat Bench']);

      expect([for (final k in built.keywords) k.folded], ['bp', 'flat bench']);
      expect(built.keywords[1].wordStarts, [0, 5]);
    });
  });

  group('the classes, one example each', () {
    final bench = candidate('Bench Press');

    test('0 — exact', () {
      expect(VocabularyMatcher.classOf(candidate('Squat'), 'squat'), 0);
    });

    test('1 — prefix', () {
      expect(VocabularyMatcher.classOf(bench, 'ben'), 1);
      expect(VocabularyMatcher.classOf(bench, 'bench p'), 1);
    });

    test('2 — words, in order', () {
      expect(VocabularyMatcher.classOf(bench, 'pres'), 2);
      expect(
        VocabularyMatcher.classOf(candidate('Incline Bench Press'), 'ben pr'),
        2,
      );
    });

    test('3 — words in any order', () {
      expect(VocabularyMatcher.classOf(bench, 'pr ben'), 3);
    });

    test('4 — initials from the first word', () {
      for (final query in ['bp', 'benp', 'bpr']) {
        expect(VocabularyMatcher.classOf(bench, query), 4, reason: query);
      }
    });

    test('5 — initials from a later word, or skipping one', () {
      expect(
        VocabularyMatcher.classOf(candidate('Incline Bench Press'), 'bp'),
        5,
      );
      expect(
        VocabularyMatcher.classOf(candidate('Bench Heavy Press'), 'bp'),
        5,
      );
    });

    test('6 — inside a word', () {
      expect(VocabularyMatcher.classOf(bench, 'ench'), 6);
    });

    test('7 — one slip, the first letter right', () {
      expect(VocabularyMatcher.classOf(bench, 'bnech'), 7);
      expect(VocabularyMatcher.classOf(candidate('Squat'), 'sqaut'), 7);
      expect(VocabularyMatcher.classOf(bench, 'bennch p'), 7);
      // A dropped letter is a slip too, so the skeleton of a word that
      // lacks one letter reads as one.
      expect(VocabularyMatcher.classOf(bench, 'bnch'), 7);
    });

    test('7 — not on the first letter, nor under four letters', () {
      expect(VocabularyMatcher.classOf(bench, 'vench'), isNull);
      expect(VocabularyMatcher.classOf(candidate('Squat'), 'suq'), isNull);
    });

    test('7 — several tokens: one slip of three letters or more', () {
      final legCurl = candidate('Leg Curl');

      expect(VocabularyMatcher.classOf(legCurl, 'lge cu'), 7);
      expect(VocabularyMatcher.classOf(legCurl, 'cu lge'), 7);
      expect(VocabularyMatcher.classOf(legCurl, 'leg cy'), isNull);
    });

    test('8 — scattered letters', () {
      expect(VocabularyMatcher.classOf(bench, 'bnc'), 8);
      expect(VocabularyMatcher.classOf(candidate('Squat'), 'sqt'), 8);
    });

    test('nothing for letters the term does not hold in order', () {
      expect(VocabularyMatcher.classOf(bench, 'zzz'), isNull);
      expect(VocabularyMatcher.classOf(bench, 'sserp'), isNull);
    });

    test('a tag takes the classes after its #', () {
      final tag = candidate('#LegDay', vocabularyId: '#');

      expect(VocabularyMatcher.classOf(tag, '#le'), 1);
      expect(VocabularyMatcher.classOf(tag, '#lgday'), 7);
    });
  });

  group('the order', () {
    test('the classes come in their order, whatever the list says', () {
      final candidates = [
        candidate('Biplane', itemSortOrder: 0), // 8
        candidate('Bench Press Lift', itemSortOrder: 1), // 4
        candidate('Overbpl', itemSortOrder: 2), // 6
        candidate('Bpl Row', itemSortOrder: 3), // 1
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bpl')), [
        'Bpl Row',
        'Bench Press Lift',
        'Overbpl',
        'Biplane',
      ]);
    });

    test('ben: the old matcher\'s scattered match is gone in Smart', () {
      final candidates = [
        candidate('Barbell Row Negative', itemSortOrder: 0),
        candidate('Overbenched Hold', itemSortOrder: 1),
        candidate('Incline Bench Press', itemSortOrder: 2),
        candidate('Bench Press', itemSortOrder: 3),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'ben')), [
        'Bench Press',
        'Incline Bench Press',
        'Overbenched Hold',
      ]);
      expect(
        terms(VocabularyMatcher.match(candidates, 'ben', options: loose)),
        [
          'Bench Press',
          'Incline Bench Press',
          'Overbenched Hold',
          'Barbell Row Negative',
        ],
      );
    });

    test('the user list order breaks ties inside a class', () {
      final candidates = [
        candidate('Bench Press', itemSortOrder: 0),
        candidate('Bench Dips', itemSortOrder: 1),
        candidate('Bench Row', itemSortOrder: 2),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bench')), [
        'Bench Press',
        'Bench Dips',
        'Bench Row',
      ]);
    });

    test('an exact match after a full row of prefixes still comes first', () {
      final candidates = [
        for (var i = 0; i < 20; i++) candidate('Squat $i', itemSortOrder: i),
        candidate('Squat', itemSortOrder: 20),
      ];

      final results = VocabularyMatcher.match(candidates, 'squat');

      expect(results.first.term, 'Squat');
      expect(results, hasLength(VocabularyMatcher.maxResults));
      expect(results[1].term, 'Squat 0');
    });
  });

  group('the penalties', () {
    test('4 — the initials of a whole term come first', () {
      final candidates = [
        candidate('Bench Press Machine', itemSortOrder: 0),
        candidate('Bench Press', itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bp')), [
        'Bench Press',
        'Bench Press Machine',
      ]);
    });

    test('5 — a later first word or a skipped word costs one each', () {
      final candidates = [
        candidate('Wide Close Bench Press', itemSortOrder: 0),
        candidate('Bench Heavy Press', itemSortOrder: 1),
        candidate('Close Bench Press', itemSortOrder: 2),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bp')), [
        'Bench Heavy Press',
        'Close Bench Press',
        'Wide Close Bench Press',
      ]);
    });

    test('7 — a slip at the start of the term comes first', () {
      final candidates = [
        candidate('Incline Bench', itemSortOrder: 0),
        candidate('Bench Press', itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bnech')), [
        'Bench Press',
        'Incline Bench',
      ]);
    });

    test('8 — the tighter scatter comes first', () {
      final candidates = [
        candidate('Barn Couch', itemSortOrder: 0),
        candidate('Bench', itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bnc')), [
        'Bench',
        'Barn Couch',
      ]);
    });
  });

  group('the modes', () {
    test('Smart reads scattered letters only as a word abbreviated', () {
      final barbell = candidate('Barbell Row Negative');
      final bench = candidate('Bench');

      expect(VocabularyMatcher.classOf(barbell, 'ben'), isNull);
      expect(VocabularyMatcher.classOf(barbell, 'ben', loose), 8);
      // Two letters are too few.
      expect(VocabularyMatcher.classOf(bench, 'bn'), isNull);
      expect(VocabularyMatcher.classOf(bench, 'bn', loose), 8);
      // The first letter starts no word.
      expect(VocabularyMatcher.classOf(bench, 'enh'), isNull);
      expect(VocabularyMatcher.classOf(bench, 'enh', loose), 8);
    });

    test('Starts admits only the term\'s start and its words\' starts', () {
      final bench = candidate('Bench Press');

      expect(VocabularyMatcher.classOf(bench, 'bench press', starts), 0);
      expect(VocabularyMatcher.classOf(bench, 'ben', starts), 1);
      expect(VocabularyMatcher.classOf(bench, 'pres', starts), 2);
      expect(VocabularyMatcher.classOf(bench, 'pr ben', starts), 3);
      for (final query in ['bp', 'ench', 'bnech', 'bnc']) {
        expect(
          VocabularyMatcher.classOf(bench, query, starts),
          isNull,
          reason: query,
        );
      }
      expect(VocabularyMatcher.match([bench], 'bp', options: starts), isEmpty);
    });
  });

  group('keywords', () {
    test('a term is reached by its keyword', () {
      final candidates = [
        candidate('Deadlift'),
        candidate('Bench Press', keywords: ['flat bench']),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'flat')), [
        'Bench Press',
      ]);
    });

    test('a keyword match follows a term match of the same class', () {
      final candidates = [
        candidate('Bench Press', keywords: ['flat bench'], itemSortOrder: 0),
        candidate('Flat Row', itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'flat')), [
        'Flat Row',
        'Bench Press',
      ]);
    });

    test('a keyword typed whole is an exact match', () {
      final bench = candidate(
        'Bench Press',
        keywords: ['bp'],
        itemSortOrder: 1,
      );
      final candidates = [candidate('Bp Machine', itemSortOrder: 0), bench];

      expect(VocabularyMatcher.classOf(bench, 'bp'), 0);
      expect(terms(VocabularyMatcher.match(candidates, 'bp')), [
        'Bench Press',
        'Bp Machine',
      ]);
    });
  });

  group('one edit', () {
    /// The optimal string alignment distance, by the textbook table.
    int osa(String a, String b) {
      final d = List.generate(
        a.length + 1,
        (i) => List.filled(b.length + 1, 0),
      );
      for (var i = 0; i <= a.length; i++) {
        d[i][0] = i;
      }
      for (var j = 0; j <= b.length; j++) {
        d[0][j] = j;
      }
      for (var i = 1; i <= a.length; i++) {
        for (var j = 1; j <= b.length; j++) {
          final cost = a[i - 1] == b[j - 1] ? 0 : 1;
          var best = min(
            min(d[i - 1][j] + 1, d[i][j - 1] + 1),
            d[i - 1][j - 1] + cost,
          );
          if (i > 1 && j > 1 && a[i - 1] == b[j - 2] && a[i - 2] == b[j - 1]) {
            best = min(best, d[i - 2][j - 2] + 1);
          }
          d[i][j] = best;
        }
      }
      return d[a.length][b.length];
    }

    test('agrees with the dynamic-programming distance', () {
      final random = Random(42);
      String word(int length) => String.fromCharCodes([
        for (var i = 0; i < length; i++) 0x61 + random.nextInt(3),
      ]);

      var within = 0;
      for (var pair = 0; pair < 5000; pair++) {
        final text = word(random.nextInt(9));
        final token = word(1 + random.nextInt(6));
        final start = random.nextInt(text.length + 1);
        final end = start + random.nextInt(text.length - start + 1);

        var expected = false;
        for (var m = max(0, token.length - 1); m <= token.length + 1; m++) {
          if (start + m > end) break;
          if (osa(token, text.substring(start, start + m)) <= 1) {
            expected = true;
            break;
          }
        }
        if (expected) within++;

        expect(
          VocabularyMatcher.withinOneEdit(text, start, end, token),
          expected,
          reason: '"$token" against "$text" [$start, $end)',
        );
      }
      // Both answers are exercised.
      expect(within, inInclusiveRange(500, 4500));
    });
  });

  group('folding', () {
    test('ignores case', () {
      final candidates = [candidate('Bench Press')];

      expect(VocabularyMatcher.match(candidates, 'BENCH'), hasLength(1));
    });

    test('ignores diacritics in both directions', () {
      final candidates = [
        candidate('Împins la piept'),
        candidate('Genuflexiuni'),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'impins')), [
        'Împins la piept',
      ]);
      expect(terms(VocabularyMatcher.match(candidates, 'Genuflexiuni')), [
        'Genuflexiuni',
      ]);
    });

    test('trims the query, so a trailing space still filters', () {
      final candidates = [candidate('Bench Press'), candidate('Deadlift')];

      expect(terms(VocabularyMatcher.match(candidates, 'bench ')), [
        'Bench Press',
      ]);
    });
  });

  group('scoping and limits', () {
    test('an empty query returns the head of the list unfiltered', () {
      final candidates = [
        for (var i = 0; i < 20; i++) candidate('Term $i', itemSortOrder: i),
      ];

      final results = VocabularyMatcher.match(candidates, '');

      expect(results, hasLength(VocabularyMatcher.maxResults));
      expect(results.first.term, 'Term 0');
      expect(VocabularyMatcher.match(candidates, '   '), results);
    });

    test('the head of a scope is that list\'s head', () {
      final candidates = [
        candidate('Bench Press', vocabularyId: 'v1'),
        candidate('Oatmeal', vocabularyId: 'v2', vocabularyName: 'Meals'),
        candidate('Rice', vocabularyId: 'v2', vocabularyName: 'Meals'),
      ];

      expect(
        terms(VocabularyMatcher.match(candidates, '', vocabularyIds: {'v2'})),
        ['Oatmeal', 'Rice'],
      );
    });

    test('results are capped even when everything matches', () {
      final candidates = [
        for (var i = 0; i < 20; i++) candidate('Bench $i', itemSortOrder: i),
      ];

      expect(
        VocabularyMatcher.match(candidates, 'bench'),
        hasLength(VocabularyMatcher.maxResults),
      );
    });

    test('the limit is an option', () {
      final candidates = [
        for (var i = 0; i < 20; i++) candidate('Bench $i', itemSortOrder: i),
      ];

      final results = VocabularyMatcher.match(
        candidates,
        'bench',
        options: const VocabularyMatchOptions(limit: 4),
      );

      expect(terms(results), ['Bench 0', 'Bench 1', 'Bench 2', 'Bench 3']);
      expect(
        VocabularyMatcher.match(
          candidates,
          '',
          options: const VocabularyMatchOptions(limit: 12),
        ),
        hasLength(12),
      );
    });

    test('the options are values', () {
      expect(
        const VocabularyMatchOptions(limit: 6),
        VocabularyMatchOptions(limit: 2 * 3),
      );
      expect(
        const VocabularyMatchOptions(),
        isNot(const VocabularyMatchOptions(matching: VocabularyMatching.loose)),
      );
    });

    test('a vocabulary id narrows the result to that list', () {
      final candidates = [
        candidate('Bench Press', vocabularyId: 'v1'),
        candidate(
          'Bench Sandwich',
          vocabularyId: 'v2',
          vocabularyName: 'Meals',
        ),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bench')), [
        'Bench Press',
        'Bench Sandwich',
      ]);
      expect(
        terms(
          VocabularyMatcher.match(candidates, 'bench', vocabularyIds: {'v2'}),
        ),
        ['Bench Sandwich'],
      );
    });

    test('several ids scope to their union, in candidate order', () {
      final candidates = [
        candidate('Bench Press', vocabularyId: 'v1'),
        candidate(
          'Bench Sandwich',
          vocabularyId: 'v2',
          vocabularyName: 'Meals',
        ),
        candidate(
          'Bench Client',
          vocabularyId: 'v3',
          vocabularyName: 'Clients',
        ),
      ];

      expect(
        terms(
          VocabularyMatcher.match(
            candidates,
            'bench',
            vocabularyIds: {'v1', 'v3'},
          ),
        ),
        ['Bench Press', 'Bench Client'],
      );
    });

    /// A caller that resolved a scope to nothing must not fall through to
    /// searching everything — that decision belongs upstream, where the raw
    /// run is still available.
    test('an empty id set matches nothing, while null is unscoped', () {
      final candidates = [candidate('Bench Press')];

      expect(
        VocabularyMatcher.match(candidates, 'bench', vocabularyIds: const {}),
        isEmpty,
      );
      expect(
        VocabularyMatcher.match(candidates, '', vocabularyIds: const {}),
        isEmpty,
      );
      expect(
        VocabularyMatcher.match(candidates, 'bench', vocabularyIds: null),
        hasLength(1),
      );
    });

    test('an empty candidate list or a zero limit yields nothing', () {
      expect(VocabularyMatcher.match(const [], 'bench'), isEmpty);
      expect(
        VocabularyMatcher.match(
          [candidate('Bench Press')],
          'bench',
          options: const VocabularyMatchOptions(limit: 0),
        ),
        isEmpty,
      );
    });
  });
}
