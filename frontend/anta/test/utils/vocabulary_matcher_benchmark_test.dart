import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/utils/vocabulary_matcher.dart';

/// What one keystroke of an open suggestion session costs over far more
/// terms than a person keeps: five thousand seeded candidates, a query in
/// each class, and one that matches nothing — the worst case, every test run
/// on every candidate.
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

    final candidates = [
      for (var i = 0; i < size; i++)
        VocabularyCandidate.of(
          term: [
            for (var w = 0, n = 1 + random.nextInt(3); w < n; w++) word(),
          ].join(' '),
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

    const queries = {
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
    };

    final medians = <String, double>{};
    queries.forEach((name, query) {
      final times = <int>[];
      var offered = 0;
      for (var round = 0; round < rounds; round++) {
        final watch = Stopwatch()..start();
        offered = VocabularyMatcher.match(candidates, query).length;
        watch.stop();
        times.add(watch.elapsedMicroseconds);
      }
      times.sort();
      medians[name] = times[rounds ~/ 2].toDouble();
      debugPrint(
        'vocabulary matcher, $name ("$query"): median '
        '${times[rounds ~/ 2]} µs over ${candidates.length} candidates, '
        '$offered offered',
      );
    });

    expect(VocabularyMatcher.match(candidates, 'bxqzw'), isEmpty);
    for (final entry in medians.entries) {
      expect(entry.value, lessThan(_ceilingMicroseconds), reason: entry.key);
    }
  }, tags: 'benchmark');
}

/// About three times the slowest median measured on the Windows machine on
/// 2026-12-05: 0.15 to 0.48 ms a query, the exact match the slowest — a
/// frame is 16.7 ms.
const double _ceilingMicroseconds = 1500;
