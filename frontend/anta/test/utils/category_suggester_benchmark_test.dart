import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/category_suggestion_metrics.dart';
import 'package:anta/utils/category_suggester.dart';

/// What the category suggester costs at the largest calendar it learns
/// from: [CategorySuggestionMetrics.maxTrainingEvents] events over two
/// hundred categories, then the read the event form makes after a pause in
/// typing.
///
/// **Tagged `benchmark` and excluded from the default run** (see
/// `dart_test.yaml`): the numbers move with the machine, so the bounds are
/// loose and the printed lines are the result. Run it deliberately:
///
/// ```powershell
/// flutter test test/utils/category_suggester_benchmark_test.dart --tags benchmark --run-skipped
/// ```
void main() {
  test('a full build and a read stay far inside a frame', () {
    const categories = 200;
    const reads = 20000;
    final suggestible = <SuggestibleCategory>[
      for (var i = 0; i < categories; i++) (id: 'c$i', names: ['Categoria $i']),
    ];
    final titles = [
      for (var i = 0; i < CategorySuggestionMetrics.maxTrainingEvents; i++)
        'Cuvant${i % 1700} tema${i % categories} cu Persoana${i % 61} $i',
    ];

    final build = Stopwatch()..start();
    final builder = CategorySuggesterBuilder(suggestible);
    for (var i = 0; i < titles.length; i++) {
      builder.learn(titles[i], 'c${i % categories}');
    }
    final model = builder.build();
    build.stop();

    const asked = [
      'tema17 cu Persoana3',
      'Categoria 42 maine dimineata',
      'Cuvant900 tema5 necunoscut altceva',
      'Persoana12',
      'temaa',
    ];
    var answered = 0;
    final read = Stopwatch()..start();
    for (var i = 0; i < reads; i++) {
      if (model.suggest(asked[i % asked.length]) != null) answered++;
    }
    read.stop();

    final perRead = read.elapsedMicroseconds / reads;
    debugPrint(
      'category suggester: build of ${titles.length} events '
      '${build.elapsedMilliseconds} ms, read ${perRead.toStringAsFixed(1)} µs '
      '($answered of $reads answered)',
    );
    expect(answered, greaterThan(0));
    expect(build.elapsedMilliseconds, lessThan(2000));
    expect(perRead, lessThan(2000));
  }, tags: 'benchmark');
}
