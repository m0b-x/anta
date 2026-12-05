import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/vocabulary_usage.dart';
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
    int sectionKey = VocabularyCandidate.noSection,
    bool byNameOnly = false,
  }) {
    return VocabularyCandidate.of(
      term: term,
      vocabularyId: vocabularyId,
      vocabularyName: vocabularyName,
      vocabularySortOrder: vocabularySortOrder,
      itemSortOrder: itemSortOrder,
      keywords: keywords,
      sectionKey: sectionKey,
      byNameOnly: byNameOnly,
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

    test('2 — whole initials, every word used', () {
      for (final query in ['bp', 'benp', 'bpr']) {
        expect(VocabularyMatcher.classOf(bench, query), 2, reason: query);
      }
      expect(VocabularyMatcher.classOf(candidate('Back Extension'), 'be'), 2);
    });

    test('3 — words, in order', () {
      expect(VocabularyMatcher.classOf(bench, 'pres'), 3);
      expect(
        VocabularyMatcher.classOf(candidate('Incline Bench Press'), 'ben pr'),
        3,
      );
    });

    test('4 — words in any order', () {
      expect(VocabularyMatcher.classOf(bench, 'pr ben'), 4);
    });

    test('5 — initials from the first word, words left over', () {
      expect(
        VocabularyMatcher.classOf(candidate('Bench Press Close Grip'), 'bp'),
        5,
      );
    });

    test('6 — initials from a later word, or skipping one', () {
      expect(
        VocabularyMatcher.classOf(candidate('Incline Bench Press'), 'bp'),
        6,
      );
      expect(
        VocabularyMatcher.classOf(candidate('Bench Heavy Press'), 'bp'),
        6,
      );
    });

    test('7 — inside a word', () {
      expect(VocabularyMatcher.classOf(bench, 'ench'), 7);
    });

    test('8 — one slip, the first letter right', () {
      expect(VocabularyMatcher.classOf(bench, 'bnech'), 8);
      expect(VocabularyMatcher.classOf(candidate('Squat'), 'sqaut'), 8);
      expect(VocabularyMatcher.classOf(bench, 'bennch p'), 8);
      // A dropped letter is a slip too, so the skeleton of a word that
      // lacks one letter reads as one.
      expect(VocabularyMatcher.classOf(bench, 'bnch'), 8);
    });

    test('8 — or the first two letters swapped, nothing else', () {
      expect(VocabularyMatcher.classOf(bench, 'ebnch'), 8);
      expect(VocabularyMatcher.classOf(bench, 'ebnch pr'), 8);
      expect(VocabularyMatcher.classOf(bench, 'pr ebnc'), 8);
      expect(VocabularyMatcher.classOf(bench, 'ebnhc'), isNull);
      expect(VocabularyMatcher.classOf(bench, 'ebench'), isNull);
    });

    test('8 — not on the first letter, nor under four letters', () {
      expect(VocabularyMatcher.classOf(bench, 'vench'), isNull);
      expect(VocabularyMatcher.classOf(candidate('Squat'), 'suq'), isNull);
    });

    test('8 — the slipped stretch stays inside its word', () {
      // `benchxp` is one other key from "bench p", but only across the
      // space.
      expect(VocabularyMatcher.classOf(bench, 'benchxp'), isNull);
    });

    test('8 — several tokens: one slip of three letters or more', () {
      final legCurl = candidate('Leg Curl');

      expect(VocabularyMatcher.classOf(legCurl, 'lge cu'), 8);
      expect(VocabularyMatcher.classOf(legCurl, 'cu lge'), 8);
      expect(VocabularyMatcher.classOf(legCurl, 'leg cy'), isNull);
    });

    test('9 — scattered letters', () {
      expect(VocabularyMatcher.classOf(bench, 'bnc'), 9);
      expect(VocabularyMatcher.classOf(candidate('Squat'), 'sqt'), 9);
    });

    test('nothing for letters the term does not hold in order', () {
      expect(VocabularyMatcher.classOf(bench, 'zzz'), isNull);
      expect(VocabularyMatcher.classOf(bench, 'sserp'), isNull);
    });

    test('a tag takes the classes after its #', () {
      final tag = candidate('#LegDay', vocabularyId: '#');

      expect(VocabularyMatcher.classOf(tag, '#le'), 1);
      expect(VocabularyMatcher.classOf(tag, '#lgday'), 8);
    });
  });

  group('the order', () {
    test('the classes come in their order, whatever the list says', () {
      final candidates = [
        candidate('Overbpl', itemSortOrder: 0), // 7
        candidate('Bench Press Lift Row', itemSortOrder: 1), // 5
        candidate('Row Bpl', itemSortOrder: 2), // 3
        candidate('Bench Press Lift', itemSortOrder: 3), // 2
        candidate('Bpl Row', itemSortOrder: 4), // 1
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bpl')), [
        'Bpl Row',
        'Bench Press Lift',
        'Row Bpl',
        'Bench Press Lift Row',
        'Overbpl',
      ]);
    });

    test('be: the whole initials of a term come before a later word', () {
      final candidates = [
        candidate('Incline Bench Press', itemSortOrder: 0),
        candidate('Back Extension', itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'be')), [
        'Back Extension',
        'Incline Bench Press',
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

  group('near misses', () {
    final benc = [
      candidate('Bent-over Row', itemSortOrder: 0),
      candidate('Paul Becker', itemSortOrder: 1),
      candidate('Bench Press', itemSortOrder: 2),
    ];

    test('Smart offers none while something starts with what was typed', () {
      expect(terms(VocabularyMatcher.match(benc, 'benc')), ['Bench Press']);
    });

    test('Loose lists them last', () {
      expect(terms(VocabularyMatcher.match(benc, 'benc', options: loose)), [
        'Bench Press',
        'Bent-over Row',
        'Paul Becker',
      ]);
    });

    test('Smart offers them when nothing starts with it', () {
      expect(terms(VocabularyMatcher.match(benc, 'bnech')), ['Bench Press']);
      expect(terms(VocabularyMatcher.match(benc.sublist(0, 2), 'benc')), [
        'Bent-over Row',
        'Paul Becker',
      ]);
    });

    test('a match inside a word does not hide them', () {
      final candidates = [
        candidate('Xsqautx', itemSortOrder: 0),
        candidate('Squat', itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'sqaut')), [
        'Xsqautx',
        'Squat',
      ]);
    });

    test('the initials of a whole term do not hide them', () {
      // `psh` is Protein Shake cut as p + sh and Push-up without its vowels:
      // an abbreviation is one reading of what was typed, not its start.
      final candidates = [
        candidate('Push-up', itemSortOrder: 0),
        candidate('Protein Shake', itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'psh')), [
        'Protein Shake',
        'Push-up',
      ]);
    });

    test('a start reached through a keyword hides them too', () {
      final candidates = [
        candidate('Bent-over Row', itemSortOrder: 0),
        candidate('Flat Press', keywords: ['bench'], itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'benc')), [
        'Flat Press',
      ]);
    });

    test('a term that is both the whole initials and a word start hides '
        'them', () {
      // `dodo` is "Do Dodo" cut as do + do and the start of its second
      // word: the class says initials, the word start still counts.
      final candidates = [
        candidate('Dodi Row', itemSortOrder: 0), // a slip of `dodo`
        candidate('Do Dodo', itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'dodo')), ['Do Dodo']);
      expect(
        terms(VocabularyMatcher.match(candidates, 'dodo', options: loose)),
        ['Do Dodo', 'Dodi Row'],
      );
    });

    test('so does one whose keyword has a word the query starts', () {
      // "Dark Odor" is `dodo` cut as d + odo; its keyword holds the word.
      final candidates = [
        candidate('Dodi Row', itemSortOrder: 0),
        candidate('Dark Odor', keywords: ['Big Dodo'], itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'dodo')), ['Dark Odor']);
    });

    test('a full row of near misses gives way to a later start', () {
      final candidates = [
        for (var i = 0; i < 10; i++)
          candidate('Bent $i', itemSortOrder: i), // a slip of `benc`
        candidate('Bench Press', itemSortOrder: 10),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'benc')), [
        'Bench Press',
      ]);
    });
  });

  group('the penalties', () {
    test('5 — the fewer words left over, the earlier', () {
      final candidates = [
        candidate('Bench Press Machine Grip', itemSortOrder: 0),
        candidate('Bench Press Machine', itemSortOrder: 1),
        candidate('Bench Press', itemSortOrder: 2),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bp')), [
        'Bench Press',
        'Bench Press Machine',
        'Bench Press Machine Grip',
      ]);
    });

    test('6 — a later first word or a skipped word costs one each', () {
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

    test('8 — a slip at the start of the term comes first', () {
      final candidates = [
        candidate('Incline Bench', itemSortOrder: 0),
        candidate('Bench Press', itemSortOrder: 1),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bnech')), [
        'Bench Press',
        'Incline Bench',
      ]);
    });

    test('9 — the tighter scatter comes first', () {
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
      expect(VocabularyMatcher.classOf(barbell, 'ben', loose), 9);
      // Two letters are too few.
      expect(VocabularyMatcher.classOf(bench, 'bn'), isNull);
      expect(VocabularyMatcher.classOf(bench, 'bn', loose), 9);
      // The first letter starts no word.
      expect(VocabularyMatcher.classOf(bench, 'enh'), isNull);
      expect(VocabularyMatcher.classOf(bench, 'enh', loose), 9);
    });

    test('Starts admits only the term\'s start and its words\' starts', () {
      final bench = candidate('Bench Press');

      expect(VocabularyMatcher.classOf(bench, 'bench press', starts), 0);
      expect(VocabularyMatcher.classOf(bench, 'ben', starts), 1);
      expect(VocabularyMatcher.classOf(bench, 'pres', starts), 3);
      expect(VocabularyMatcher.classOf(bench, 'pr ben', starts), 4);
      for (final query in ['bp', 'ench', 'bnech', 'ebnch', 'bnc']) {
        expect(
          VocabularyMatcher.classOf(bench, query, starts),
          isNull,
          reason: query,
        );
      }
      expect(VocabularyMatcher.match([bench], 'bp', options: starts), isEmpty);
      expect(
        VocabularyMatcher.classOf(
          candidate('Bench Press Close Grip'),
          'bp',
          starts,
        ),
        isNull,
      );
      expect(
        VocabularyMatcher.classOf(
          candidate('Incline Bench Press'),
          'bp',
          starts,
        ),
        isNull,
      );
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

    test('a slip keeps the first letter, or swaps the first two and '
        'nothing else', () {
      final random = Random(7);
      String word(int length) => String.fromCharCodes([
        for (var i = 0; i < length; i++) 0x61 + random.nextInt(3),
      ]);

      var slips = 0;
      var swaps = 0;
      for (var pair = 0; pair < 5000; pair++) {
        final text = word(random.nextInt(9));
        final token = word(1 + random.nextInt(6));
        final start = random.nextInt(text.length + 1);
        final end = start + random.nextInt(text.length - start + 1);
        final n = token.length;

        var expected = false;
        for (var m = max(1, n - 1); m <= n + 1 && start + m <= end; m++) {
          final stretch = text.substring(start, start + m);
          if (osa(token, stretch) > 1) continue;
          final swapped =
              m == n &&
              n >= 2 &&
              stretch[0] == token[1] &&
              stretch[1] == token[0] &&
              stretch.substring(2) == token.substring(2);
          if (stretch[0] == token[0] || swapped) {
            expected = true;
            if (stretch[0] != token[0]) swaps++;
            break;
          }
        }
        if (expected) slips++;

        expect(
          VocabularyMatcher.slipsFrom(text, start, end, token),
          expected,
          reason: '"$token" against "$text" [$start, $end)',
        );
      }
      expect(slips, inInclusiveRange(200, 4800));
      expect(swaps, greaterThan(5));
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
        terms(
          VocabularyMatcher.match(
            candidates,
            '',
            scope: const VocabularyScope(listIds: {'v2'}),
          ),
        ),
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
          VocabularyMatcher.match(
            candidates,
            'bench',
            scope: const VocabularyScope(listIds: {'v2'}),
          ),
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
            scope: const VocabularyScope(listIds: {'v1', 'v3'}),
          ),
        ),
        ['Bench Press', 'Bench Client'],
      );
    });

    /// A caller that resolved a scope to nothing must not fall through to
    /// searching everything — that decision belongs upstream, where the raw
    /// run is still available.
    test('an empty scope matches nothing, while null is unscoped', () {
      final candidates = [candidate('Bench Press')];

      expect(
        VocabularyMatcher.match(
          candidates,
          'bench',
          scope: const VocabularyScope(),
        ),
        isEmpty,
      );
      expect(
        VocabularyMatcher.match(candidates, '', scope: const VocabularyScope()),
        isEmpty,
      );
      expect(
        VocabularyMatcher.match(candidates, 'bench', scope: null),
        hasLength(1),
      );
    });

    test('a section key narrows the result to that section', () {
      final candidates = [
        candidate('Bench Press', sectionKey: 0),
        candidate('Back Squat', sectionKey: 1),
        candidate('Bulgarian Split Squat', sectionKey: 1),
        candidate('Burpee'),
      ];

      expect(
        terms(
          VocabularyMatcher.match(
            candidates,
            'b',
            scope: const VocabularyScope(sectionKeys: {1}),
          ),
        ),
        ['Back Squat', 'Bulgarian Split Squat'],
      );
      // A term above every heading is in no section a scope can name.
      expect(
        terms(
          VocabularyMatcher.match(
            candidates,
            '',
            scope: const VocabularyScope(
              sectionKeys: {VocabularyCandidate.noSection},
            ),
          ),
        ),
        isEmpty,
      );
    });

    test('a list and a section in one scope are their union', () {
      final candidates = [
        candidate('Bench Press', sectionKey: 0),
        candidate('Back Squat', sectionKey: 1),
        candidate('Bagel', vocabularyId: 'v2', vocabularyName: 'Meals'),
      ];

      expect(
        terms(
          VocabularyMatcher.match(
            candidates,
            'b',
            scope: const VocabularyScope(listIds: {'v2'}, sectionKeys: {1}),
          ),
        ),
        ['Back Squat', 'Bagel'],
      );
    });

    /// D14: a list of numbers or people stays out of every plain query and
    /// is offered whole once a scope names it or one of its sections.
    test('a list offered only by name is out unscoped and in when named', () {
      final candidates = [
        candidate('Ana Pop', vocabularyId: 'p', byNameOnly: true),
        candidate('Anaerobic Run', sectionKey: 0),
        candidate(
          'Andrei Ionescu',
          vocabularyId: 'p',
          byNameOnly: true,
          sectionKey: 1,
        ),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'an')), [
        'Anaerobic Run',
      ]);
      expect(terms(VocabularyMatcher.match(candidates, '')), ['Anaerobic Run']);
      expect(
        terms(
          VocabularyMatcher.match(
            candidates,
            'an',
            scope: const VocabularyScope(listIds: {'p'}),
          ),
        ),
        ['Ana Pop', 'Andrei Ionescu'],
      );
      expect(
        terms(
          VocabularyMatcher.match(
            candidates,
            '',
            scope: const VocabularyScope(sectionKeys: {1}),
          ),
        ),
        ['Andrei Ionescu'],
      );
    });

    test('scopes are values', () {
      expect(
        const VocabularyScope(listIds: {'a', 'b'}, sectionKeys: {1, 2}),
        VocabularyScope(listIds: {'b', 'a'}, sectionKeys: {2, 1}),
      );
      expect(
        VocabularyScope(listIds: {'b', 'a'}, sectionKeys: {2, 1}).hashCode,
        const VocabularyScope(
          listIds: {'a', 'b'},
          sectionKeys: {1, 2},
        ).hashCode,
      );
      expect(
        const VocabularyScope(listIds: {'a'}),
        isNot(const VocabularyScope(sectionKeys: {0})),
      );
      expect(const VocabularyScope().isEmpty, isTrue);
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

  group('a term left out', () {
    final tags = [
      candidate('#legdy', itemSortOrder: 0),
      candidate('#legday', itemSortOrder: 1),
    ];

    test('is never classified, so it hides no near miss', () {
      expect(terms(VocabularyMatcher.match(tags, '#legdy')), ['#legdy']);
      expect(
        terms(VocabularyMatcher.match(tags, '#legdy', exceptTerm: '#legdy')),
        ['#legday'],
      );
      expect(terms(VocabularyMatcher.match(tags, '', exceptTerm: '#legdy')), [
        '#legday',
      ]);
    });

    test('is the one spelled letter for letter, not its folded twin', () {
      final cased = [candidate('#Legdy'), ...tags.skip(1)];

      expect(
        terms(VocabularyMatcher.match(cased, '#legdy', exceptTerm: '#legdy')),
        ['#Legdy'],
      );
    });
  });

  // The word typed without the trigger: every other class would read a
  // slip or an abbreviation into prose.
  group('prefixes only', () {
    final lifts = [
      candidate('Squat', itemSortOrder: 0),
      candidate('Front Squat', itemSortOrder: 1),
      candidate('Squat Jump', itemSortOrder: 2),
      candidate(
        'Bench Press',
        itemSortOrder: 3,
        keywords: ['bp', 'flat bench'],
      ),
      candidate('Deadlift', itemSortOrder: 4),
      candidate('Barbell Row Negative', itemSortOrder: 5),
    ];

    List<String> prefixed(
      String query, {
      VocabularyMatchOptions options = const VocabularyMatchOptions(),
      VocabularyUsage? usage,
      String? exceptTerm,
    }) => terms(
      VocabularyMatcher.match(
        lifts,
        query,
        options: options,
        usage: usage,
        exceptTerm: exceptTerm,
        prefixesOnly: true,
      ),
    );

    test('admits the exact and the prefix classes alone, term or keyword', () {
      expect(prefixed('squat'), ['Squat', 'Squat Jump']);
      expect(prefixed('squ'), ['Squat', 'Squat Jump']);
      expect(prefixed('bp'), ['Bench Press']);
      expect(prefixed('fla'), ['Bench Press']);
      expect(prefixed('flat bench'), ['Bench Press']);
      // Word starts, initials, inside, a slip, scattered letters: all out.
      for (final query in [
        'pres',
        'jump',
        'fsq',
        'brn',
        'quat',
        'dedl',
        'bnc',
      ]) {
        expect(prefixed(query), isEmpty, reason: query);
        expect(
          VocabularyMatcher.match(lifts, query, options: loose),
          isNotEmpty,
          reason: '$query reaches something without the restriction',
        );
      }
    });

    test('in every mode, and the class order stands', () {
      for (final matching in VocabularyMatching.values) {
        expect(
          prefixed(
            'squat',
            options: VocabularyMatchOptions(matching: matching),
          ),
          ['Squat', 'Squat Jump'],
          reason: matching.name,
        );
      }
    });

    test('leaves a term out as written', () {
      expect(prefixed('Squat', exceptTerm: 'Squat'), ['Squat Jump']);
      expect(prefixed('squat', exceptTerm: 'squat'), ['Squat', 'Squat Jump']);
    });

    test('the remembered pick leads from any class the mode admits', () {
      final usage = VocabularyUsage(
        keys: Float64List(lifts.length),
        picks: const {'sqt': 'squat jump', 'squ': 'front squat'},
      );

      // Scattered letters, which Smart reads from a word start.
      expect(prefixed('sqt', usage: usage), ['Squat Jump']);
      // A word start, ahead of the prefixes.
      expect(prefixed('squ', usage: usage), [
        'Front Squat',
        'Squat',
        'Squat Jump',
      ]);
      // Starts reads no scattered letters: the pick is not reached.
      expect(prefixed('sqt', options: starts, usage: usage), isEmpty);
      // "As listed" reads no pick.
      expect(
        prefixed(
          'sqt',
          options: const VocabularyMatchOptions(order: VocabularyOrder.listed),
          usage: usage,
        ),
        isEmpty,
      );
    });
  });

  group('the word rule', () {
    test('a unit as written is a word unit when its fold is one', () {
      for (final unit in 'aZ09ăÎ'.codeUnits) {
        expect(VocabularyMatcher.isWordUnit(unit), isTrue, reason: '$unit');
      }
      for (final unit in ' \t-(.@#/ –'.codeUnits) {
        expect(VocabularyMatcher.isWordUnit(unit), isFalse, reason: '$unit');
      }
    });

    test('a no-break space separates words as a space does', () {
      final built = candidate('Bench Press');

      expect(built.wordStarts, [0, 6]);
      expect(VocabularyMatcher.classOf(built, 'pres'), 3);
    });

    test('a dash of the punctuation block separates words as a hyphen '
        'does', () {
      final built = candidate('Push–pull');

      expect(built.wordStarts, [0, 5]);
      expect(VocabularyMatcher.classOf(built, 'pull'), 3);
    });

    test('an accented letter and a surrogate pair stay inside a word', () {
      final accented = candidate('Жим лёжа');
      final emoji = candidate('Run\u{1F3C3}fast');

      expect(accented.wordStarts, [0, 4]);
      expect(VocabularyMatcher.classOf(accented, 'лёж'), 3);
      expect(emoji.wordStarts, [0]);
      expect(VocabularyMatcher.classOf(emoji, 'fast'), 7);
    });
  });

  group('bounds and odd queries', () {
    // Words with no `a`, `b`, `e` or `z` in them, to pad a term.
    List<String> padding(int count) => [for (var i = 1; i <= count; i++) 'w$i'];

    test('only the first 62 words take a token in any order', () {
      final within = candidate(['aa', ...padding(60), 'zz', 'w99'].join(' '));
      final past = candidate(['aa', ...padding(61), 'zz'].join(' '));

      expect(within.wordStarts, hasLength(63));
      expect(VocabularyMatcher.classOf(within, 'zz aa'), 4);
      expect(VocabularyMatcher.classOf(past, 'zz aa'), isNull);
    });

    test('only the first 62 words take a slip among several tokens', () {
      final within = candidate(
        ['aa', ...padding(60), 'bench', 'w99'].join(' '),
      );
      final past = candidate(['aa', ...padding(61), 'bench'].join(' '));

      expect(VocabularyMatcher.classOf(within, 'aa bnech'), 8);
      expect(VocabularyMatcher.classOf(past, 'aa bnech'), isNull);
    });

    test('a query of punctuation reaches only exact, prefix and inside', () {
      final candidates = [
        candidate('Q&A', itemSortOrder: 0),
        candidate('Rock & Roll', itemSortOrder: 1),
        candidate('& More', itemSortOrder: 2),
      ];

      expect(terms(VocabularyMatcher.match(candidates, '&')), [
        '& More',
        'Q&A',
        'Rock & Roll',
      ]);
      expect(terms(VocabularyMatcher.match(candidates, '&', options: starts)), [
        '& More',
      ]);
    });

    test('a query of 64 letters is read in every mode', () {
      final long = ('bench' * 13).substring(0, 64);
      final slipped =
          '${long.substring(0, 30)}${long[31]}${long[30]}${long.substring(32)}';
      final candidates = [
        candidate('Bench Press', itemSortOrder: 0),
        candidate(long, itemSortOrder: 1),
      ];

      for (final options in [starts, const VocabularyMatchOptions(), loose]) {
        expect(
          terms(VocabularyMatcher.match(candidates, long, options: options)),
          [long],
          reason: options.matching.name,
        );
        expect(
          terms(VocabularyMatcher.match(candidates, slipped, options: options)),
          options == starts ? isEmpty : [long],
          reason: options.matching.name,
        );
      }
    });

    test('the initials\' penalty stops at three words left over', () {
      final candidates = [
        candidate('Bench Press a b c d e', itemSortOrder: 0),
        candidate('Bench Press a b c', itemSortOrder: 1),
        candidate('Bench Press a b', itemSortOrder: 2),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'bp')), [
        'Bench Press a b',
        'Bench Press a b c d e',
        'Bench Press a b c',
      ]);
    });

    test('a penalty stops at 255, where the list\'s order decides', () {
      String spread(int gap) => 'a${'x' * gap}b';
      final candidates = [
        candidate(spread(400), itemSortOrder: 0),
        candidate(spread(300), itemSortOrder: 1),
        candidate(spread(254), itemSortOrder: 2),
      ];

      expect(terms(VocabularyMatcher.match(candidates, 'ab', options: loose)), [
        spread(254),
        spread(400),
        spread(300),
      ]);
    });
  });

  group('one pill per term (D35)', () {
    VocabularyUsage usageOf(
      List<VocabularyCandidate> candidates, {
      Map<String, double> use = const {},
      Map<String, String> picks = const {},
    }) => VocabularyUsage(
      keys: Float64List.fromList([
        for (final c in candidates) use[c.term] ?? 0,
      ]),
      picks: picks,
    );

    final twins = [
      candidate('Bench Press', itemSortOrder: 0),
      candidate('Bench Dips', itemSortOrder: 1),
      candidate('Bench Press', vocabularyId: 'v2', vocabularySortOrder: 1),
    ];

    test('a term two lists hold is offered once, the first list\'s copy, in '
        'each mode', () {
      for (final matching in VocabularyMatching.values) {
        final results = VocabularyMatcher.match(
          twins,
          'bench',
          options: VocabularyMatchOptions(matching: matching),
        );
        expect(terms(results), [
          'Bench Press',
          'Bench Dips',
        ], reason: '$matching');
        expect(results.first.vocabularyId, 'v1', reason: '$matching');
      }
      final words = VocabularyMatcher.match(twins, 'bench', prefixesOnly: true);
      expect(terms(words), ['Bench Press', 'Bench Dips']);
    });

    test('the better-placed copy stays, the later list\'s when its keyword is '
        'hit, and takes its twin\'s place', () {
      final candidates = [
        candidate('Bench Press', itemSortOrder: 0),
        candidate('Bench Pull', itemSortOrder: 1),
        candidate(
          'Bench Press',
          vocabularyId: 'v2',
          vocabularySortOrder: 1,
          keywords: ['bp'],
        ),
      ];

      for (final limit in [8, 2]) {
        final results = VocabularyMatcher.match(
          candidates,
          'bp',
          options: VocabularyMatchOptions(limit: limit),
        );
        expect(terms(results), ['Bench Press', 'Bench Pull'], reason: '$limit');
        expect(results.first.vocabularyId, 'v2', reason: '$limit');
      }
    });

    test('the freed place goes to the next candidate', () {
      final candidates = [
        candidate('Bench Press', itemSortOrder: 0),
        candidate('Bench Press', vocabularyId: 'v2', vocabularySortOrder: 1),
        candidate('Bench Dips', vocabularyId: 'v2', vocabularySortOrder: 1),
      ];
      const two = VocabularyMatchOptions(limit: 2);

      expect(
        terms(VocabularyMatcher.match(candidates, 'bench', options: two)),
        ['Bench Press', 'Bench Dips'],
      );
      expect(terms(VocabularyMatcher.match(candidates, '', options: two)), [
        'Bench Press',
        'Bench Dips',
      ]);
      expect(
        terms(
          VocabularyMatcher.match(
            candidates,
            '',
            options: two,
            usage: usageOf(candidates, use: {'Bench Press': 20500}),
          ),
        ),
        ['Bench Press', 'Bench Dips'],
      );
    });

    test('the remembered pick stands for its term, in front', () {
      final candidates = [
        candidate('Bench Press', itemSortOrder: 0),
        candidate('Bench Pull', itemSortOrder: 1),
        candidate(
          'Bench Press',
          vocabularyId: 'v2',
          vocabularySortOrder: 1,
          keywords: ['bp'],
        ),
      ];
      // The first copy that matches is the pick, though its twin would be
      // better placed.
      final results = VocabularyMatcher.match(
        candidates,
        'bp',
        usage: usageOf(candidates, picks: {'bp': 'bench press'}),
      );
      expect(terms(results), ['Bench Press', 'Bench Pull']);
      expect(results.first.vocabularyId, 'v1');
    });

    test('a copy scanned before the pick that does not match leaves the pick '
        'to its twin', () {
      final candidates = [
        candidate('Bench Press', itemSortOrder: 0),
        candidate('Flat Row', itemSortOrder: 1),
        candidate(
          'Bench Press',
          vocabularyId: 'v2',
          vocabularySortOrder: 1,
          keywords: ['flat'],
        ),
      ];

      final results = VocabularyMatcher.match(
        candidates,
        'flat',
        usage: usageOf(candidates, picks: {'flat': 'bench press'}),
      );
      expect(terms(results), ['Bench Press', 'Flat Row']);
      expect(results.first.vocabularyId, 'v2');
    });

    test('no query offers the term once, by use and as listed', () {
      final candidates = [
        candidate('Squat', itemSortOrder: 0),
        candidate('Bench Press', itemSortOrder: 1),
        candidate('Bench Press', vocabularyId: 'v2', vocabularySortOrder: 1),
        candidate('Row', vocabularyId: 'v2', vocabularySortOrder: 1),
      ];
      final usage = usageOf(candidates, use: {'Bench Press': 20500});

      final byUse = VocabularyMatcher.match(candidates, '', usage: usage);
      expect(terms(byUse), ['Bench Press', 'Squat', 'Row']);
      expect(byUse.first.vocabularyId, 'v1');

      final listed = VocabularyMatcher.match(
        candidates,
        '',
        options: const VocabularyMatchOptions(order: VocabularyOrder.listed),
        usage: usage,
      );
      expect(terms(listed), ['Squat', 'Bench Press', 'Row']);
      expect(listed[1].vocabularyId, 'v1');
    });

    test('a scope naming the second list alone reaches its own copy', () {
      const second = VocabularyScope(listIds: {'v2'});
      for (final query in ['bench', '']) {
        final results = VocabularyMatcher.match(twins, query, scope: second);
        expect(terms(results), ['Bench Press'], reason: query);
        expect(results.single.vocabularyId, 'v2', reason: query);
      }
    });

    test('a list of unique terms, as a tag session passes, is unchanged', () {
      final tags = [
        candidate('#legday', itemSortOrder: 0),
        candidate('#legs', itemSortOrder: 1),
        candidate('#leg-press', itemSortOrder: 2),
        candidate('#lunges', itemSortOrder: 3),
      ];

      expect(terms(VocabularyMatcher.match(tags, '#le', exceptTerm: '#legs')), [
        '#legday',
        '#leg-press',
      ]);
      expect(terms(VocabularyMatcher.match(tags, '')), [
        '#legday',
        '#legs',
        '#leg-press',
        '#lunges',
      ]);
    });
  });

  group('what was learned', () {
    // A view aligned with [candidates]: `K` by term, 0 for the rest, and the
    // remembered picks by folded query → folded term.
    VocabularyUsage usageOf(
      List<VocabularyCandidate> candidates, {
      Map<String, double> use = const {},
      Map<String, String> picks = const {},
    }) => VocabularyUsage(
      keys: Float64List.fromList([
        for (final c in candidates) use[c.term] ?? 0,
      ]),
      picks: picks,
    );

    const listed = VocabularyMatchOptions(order: VocabularyOrder.listed);

    final bench = [
      candidate('Bench Press', itemSortOrder: 0),
      candidate('Bench Dips', itemSortOrder: 1),
      candidate('Bench Row', itemSortOrder: 2),
    ];

    test('use decides between equal keys, the list\'s order after it', () {
      final usage = usageOf(
        bench,
        use: {'Bench Row': 20500, 'Bench Dips': 20400},
      );

      expect(terms(VocabularyMatcher.match(bench, 'bench', usage: usage)), [
        'Bench Row',
        'Bench Dips',
        'Bench Press',
      ]);
      // Two terms as used as each other keep the list's order.
      final even = usageOf(
        bench,
        use: {'Bench Row': 20500, 'Bench Dips': 20500},
      );
      expect(terms(VocabularyMatcher.match(bench, 'bench', usage: even)), [
        'Bench Dips',
        'Bench Row',
        'Bench Press',
      ]);
    });

    test('use never crosses a class', () {
      final candidates = [
        candidate('Incline Bench Press', itemSortOrder: 0),
        candidate('Bench Press', itemSortOrder: 1),
      ];
      final usage = usageOf(candidates, use: {'Incline Bench Press': 30000});

      expect(terms(VocabularyMatcher.match(candidates, 'ben', usage: usage)), [
        'Bench Press',
        'Incline Bench Press',
      ]);
    });

    test('use never crosses a penalty', () {
      final candidates = [
        candidate('Bench Press Machine Grip', itemSortOrder: 0),
        candidate('Bench Press Machine', itemSortOrder: 1),
      ];
      final usage = usageOf(
        candidates,
        use: {'Bench Press Machine Grip': 30000},
      );

      expect(terms(VocabularyMatcher.match(candidates, 'bp', usage: usage)), [
        'Bench Press Machine',
        'Bench Press Machine Grip',
      ]);
    });

    test('use never puts a keyword before a term', () {
      final candidates = [
        candidate('Bench Press', itemSortOrder: 0, keywords: ['flat bench']),
        candidate('Flat Row', itemSortOrder: 1),
      ];
      final usage = usageOf(candidates, use: {'Bench Press': 30000});

      expect(terms(VocabularyMatcher.match(candidates, 'flat', usage: usage)), [
        'Flat Row',
        'Bench Press',
      ]);
    });

    test('a used term past a full buffer of equal keys still gets in', () {
      final candidates = [
        for (var i = 0; i < 12; i++) candidate('Squat $i', itemSortOrder: i),
      ];
      final usage = usageOf(candidates, use: {'Squat 11': 20500});

      final results = VocabularyMatcher.match(
        candidates,
        'squat',
        usage: usage,
      );

      expect(results, hasLength(VocabularyMatcher.maxResults));
      expect(terms(results).take(3), ['Squat 11', 'Squat 0', 'Squat 1']);
    });

    group('the remembered pick', () {
      final mixed = [
        candidate('Bench Press', itemSortOrder: 0),
        candidate('Bench Dips', itemSortOrder: 1),
        candidate('Incline Bench Press', itemSortOrder: 2),
      ];

      test('comes first whatever its class, in each mode', () {
        final usage = usageOf(mixed, picks: {'be': 'incline bench press'});

        for (final matching in VocabularyMatching.values) {
          expect(
            terms(
              VocabularyMatcher.match(
                mixed,
                'be',
                options: VocabularyMatchOptions(matching: matching),
                usage: usage,
              ),
            ),
            ['Incline Bench Press', 'Bench Press', 'Bench Dips'],
            reason: matching.name,
          );
        }
      });

      test('is read for the folded, trimmed query', () {
        final usage = usageOf(mixed, picks: {'be': 'incline bench press'});

        expect(
          VocabularyMatcher.match(mixed, ' BE ', usage: usage).first.term,
          'Incline Bench Press',
        );
      });

      test('outlives Smart\'s near-miss trim', () {
        final benc = [
          candidate('Bent-over Row', itemSortOrder: 0),
          candidate('Paul Becker', itemSortOrder: 1),
          candidate('Bench Press', itemSortOrder: 2),
        ];
        final usage = usageOf(benc, picks: {'benc': 'paul becker'});

        expect(terms(VocabularyMatcher.match(benc, 'benc', usage: usage)), [
          'Paul Becker',
          'Bench Press',
        ]);
      });

      test('comes first from past a full buffer, and the bar keeps its '
          'length', () {
        final candidates = [
          for (var i = 0; i < 12; i++) candidate('Bench $i', itemSortOrder: i),
          candidate('Incline Bench', itemSortOrder: 12),
        ];
        final usage = usageOf(candidates, picks: {'bench': 'incline bench'});

        final results = VocabularyMatcher.match(
          candidates,
          'bench',
          options: const VocabularyMatchOptions(limit: 4),
          usage: usage,
        );

        expect(terms(results), [
          'Incline Bench',
          'Bench 0',
          'Bench 1',
          'Bench 2',
        ]);
      });

      test('of a term two lists hold is the first in list order', () {
        final candidates = [
          candidate('Bench Dips', itemSortOrder: 0),
          candidate('Bench Press', vocabularyId: 'v1', itemSortOrder: 1),
          candidate('Bench Press', vocabularyId: 'v2', vocabularySortOrder: 1),
        ];
        final usage = usageOf(candidates, picks: {'b': 'bench press'});

        final results = VocabularyMatcher.match(candidates, 'b', usage: usage);

        expect(results.first.vocabularyId, 'v1');
        expect(terms(results), ['Bench Press', 'Bench Dips']);
      });

      test('is not promoted out of scope, nor when it does not match', () {
        final candidates = [
          candidate('Bench Press', itemSortOrder: 0),
          candidate('Bench Dips', vocabularyId: 'v2', vocabularySortOrder: 1),
          candidate('Squat', itemSortOrder: 1),
        ];

        final scoped = VocabularyMatcher.match(
          candidates,
          'b',
          scope: const VocabularyScope(listIds: {'v1'}),
          usage: usageOf(candidates, picks: {'b': 'bench dips'}),
        );
        expect(terms(scoped), ['Bench Press']);

        final unmatched = VocabularyMatcher.match(
          candidates,
          'ben',
          usage: usageOf(candidates, picks: {'ben': 'squat'}),
        );
        expect(terms(unmatched), ['Bench Press', 'Bench Dips']);
      });

      test('a term left out is never promoted', () {
        final usage = usageOf(bench, picks: {'b': 'bench row'});

        expect(
          terms(
            VocabularyMatcher.match(
              bench,
              'b',
              usage: usage,
              exceptTerm: 'Bench Row',
            ),
          ),
          ['Bench Press', 'Bench Dips'],
        );
      });
    });

    group('no query', () {
      final many = [
        for (final term in ['A', 'B', 'C', 'D', 'E', 'F'])
          candidate(term, itemSortOrder: term.codeUnitAt(0)),
      ];

      test('offers the used terms by use, then the rest in list order', () {
        final usage = usageOf(many, use: {'D': 20400, 'F': 20500});

        expect(
          terms(
            VocabularyMatcher.match(
              many,
              '',
              options: const VocabularyMatchOptions(limit: 4),
              usage: usage,
            ),
          ),
          ['F', 'D', 'A', 'B'],
        );
      });

      test('keeps to the scope', () {
        final scoped = [
          ...many,
          candidate('G', vocabularyId: 'v2', vocabularySortOrder: 1),
        ];
        final usage = usageOf(scoped, use: {'G': 30000, 'C': 20000});

        expect(
          terms(
            VocabularyMatcher.match(
              scoped,
              '',
              scope: const VocabularyScope(listIds: {'v2'}),
              usage: usage,
            ),
          ),
          ['G'],
        );
        expect(
          terms(
            VocabularyMatcher.match(
              scoped,
              '',
              scope: const VocabularyScope(listIds: {'v1'}),
              usage: usage,
            ),
          ).take(2),
          ['C', 'A'],
        );
      });
    });

    group('"as listed" and no usage', () {
      test('as listed reads nothing: no reorder, no pick, the head', () {
        final usage = usageOf(
          bench,
          use: {'Bench Row': 20500},
          picks: {'bench': 'bench dips'},
        );

        expect(
          terms(
            VocabularyMatcher.match(
              bench,
              'bench',
              options: listed,
              usage: usage,
            ),
          ),
          ['Bench Press', 'Bench Dips', 'Bench Row'],
        );
        expect(
          terms(
            VocabularyMatcher.match(bench, '', options: listed, usage: usage),
          ),
          ['Bench Press', 'Bench Dips', 'Bench Row'],
        );
      });

      test('a view built for other candidates is read as none', () {
        final usage = usageOf(
          bench.sublist(0, 2),
          use: {'Bench Dips': 20500},
          picks: {'bench': 'bench dips'},
        );

        expect(terms(VocabularyMatcher.match(bench, 'bench', usage: usage)), [
          'Bench Press',
          'Bench Dips',
          'Bench Row',
        ]);
      });

      test('an empty view changes nothing', () {
        final usage = usageOf(bench);

        expect(usage.isEmpty, isTrue);
        expect(terms(VocabularyMatcher.match(bench, '', usage: usage)), [
          'Bench Press',
          'Bench Dips',
          'Bench Row',
        ]);
      });
    });
  });
}
