import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/utils/vocabulary_matcher.dart';

/// What one keystroke of an open suggestion session costs over far more
/// terms than a person keeps: five thousand seeded candidates of three
/// keywords each, a query in each class, the longest queries a trigger's run
/// lets through, and one that matches nothing — the worst case, every test
/// run on every candidate — in each of the three modes.
///
/// **Tagged `benchmark` and excluded from the default run** (see
/// `dart_test.yaml`): the numbers move with the machine, so the bound is
/// loose and the printed lines are the result. Run it deliberately:
///
/// ```powershell
/// flutter test --tags benchmark --run-skipped test/utils/vocabulary_matcher_benchmark_test.dart
/// ```
void main() {
  test('a query over 5 000 candidates stays far inside a frame', () {
    const size = 5000;
    const rounds = 60;
    const syllables = [
      'ba', 'ce', 'di', 'fo', 'gu', 'ha', 'ke', 'li', 'mo', 'nu', //
      'pa', 're', 'si', 'to', 'vu', 'bra', 'cle', 'dri', 'pro', 'stu',
    ];
    final random = Random(11);
    String word() => [
      for (var i = 0, n = 1 + random.nextInt(3); i < n; i++)
        syllables[random.nextInt(syllables.length)],
    ].join();
    String words() => [
      for (var w = 0, n = 1 + random.nextInt(3); w < n; w++) word(),
    ].join(' ');
    // A word of [length] letters from the same syllables, so its first
    // letters start words of the list and every class has to read it.
    String long(int length) {
      final buffer = StringBuffer();
      while (buffer.length < length) {
        buffer.write(syllables[random.nextInt(syllables.length)]);
      }
      return buffer.toString().substring(0, length);
    }

    final candidates = [
      for (var i = 0; i < size; i++)
        VocabularyCandidate.of(
          term: words(),
          keywords: [words(), words(), words()],
          vocabularyId: 'v${i % 7}',
          vocabularyName: 'List ${i % 7}',
          vocabularySortOrder: i % 7,
          itemSortOrder: i,
        ),
      // The terms the queries are about stand last, so every one is reached
      // only after the whole list.
      for (final term in ['Bench Press', 'Incline Bench Press', 'Squat'])
        VocabularyCandidate.of(
          term: term,
          vocabularyId: 'v7',
          vocabularyName: 'Exercises',
          vocabularySortOrder: 7,
          itemSortOrder: size,
        ),
    ];

    final queries = {
      'exact': 'squat',
      'prefix': 'ben',
      'words': 'pres',
      'any order': 'pr ben',
      'initials': 'bp',
      'loose initials': 'ibp',
      'inside': 'ench',
      'slip': 'bnech',
      'scattered': 'sqt',
      'nothing': 'bxqzw',
      // The longest a trigger's run lets through, one word and two.
      'long word': long(64),
      'long two words': '${long(31)} ${long(32)}',
    };

    final medians = <String, double>{};
    for (final matching in VocabularyMatching.values) {
      final options = VocabularyMatchOptions(matching: matching);
      queries.forEach((name, query) {
        final times = <int>[];
        var offered = 0;
        for (var round = 0; round < rounds; round++) {
          final watch = Stopwatch()..start();
          offered = VocabularyMatcher.match(
            candidates,
            query,
            options: options,
          ).length;
          watch.stop();
          times.add(watch.elapsedMicroseconds);
        }
        times.sort();
        medians['${matching.name}, $name'] = times[rounds ~/ 2].toDouble();
        debugPrint(
          'vocabulary matcher, ${matching.name}, $name '
          '("${query.length > 12 ? '${query.substring(0, 12)}…' : query}"): '
          'median ${times[rounds ~/ 2]} µs over ${candidates.length} '
          'candidates, $offered offered',
        );
      });
    }

    for (final matching in VocabularyMatching.values) {
      expect(
        VocabularyMatcher.match(
          candidates,
          'bxqzw',
          options: VocabularyMatchOptions(matching: matching),
        ),
        isEmpty,
        reason: matching.name,
      );
    }
    for (final entry in medians.entries) {
      expect(entry.value, lessThan(_ceilingMicroseconds), reason: entry.key);
    }
  }, tags: 'benchmark');
}

/// The budget of one keystroke whatever was typed, against a frame of
/// 16.7 ms. Measured on the Windows machine on 2026-12-05 with three keywords
/// a term: 0.12 to 0.24 ms a query in Starts, 0.23 to 0.97 ms in Smart and
/// 0.22 to 1.20 ms in Loose — a slip the slowest, the longest queries among
/// the fastest.
const double _ceilingMicroseconds = 1500;
