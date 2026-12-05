import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/vocabulary_learning.dart';
import 'package:anta/models/vocabulary_usage.dart';

/// The view the matcher reads on every keystroke: built once per publish,
/// aligned with the candidates by position, and a snapshot — a pick recorded
/// after it was built must not reach a session already reading it.
void main() {
  final day = DateTime.utc(2026, 1, 1);

  test('aligns each folded term with its K, 0 for a term never picked', () {
    final learning = VocabularyLearning()
      ..record('bp', 'bench press', day)
      ..record('', 'squat', day)
      ..record('', 'squat', day);

    final usage = VocabularyUsage.of([
      'deadlift',
      'squat',
      'bench press',
      'squat',
    ], learning);

    expect(usage.keys, [
      0,
      learning.keyOf('squat'),
      learning.keyOf('bench press'),
      learning.keyOf('squat'),
    ]);
    expect(usage.pickFor('bp'), 'bench press');
    expect(usage.pickFor('b'), isNull);
    expect(usage.isEmpty, isFalse);
  });

  test('nothing learned is an empty view', () {
    final usage = VocabularyUsage.of(['squat'], VocabularyLearning());

    expect(usage.isEmpty, isTrue);
    expect(usage.keys, [0]);
  });

  test('a remembered pick alone is something learned', () {
    final learning = VocabularyLearning.decode(
      '{"v":1,"terms":{},"picks":[["sq","squat"]]}',
    );

    expect(VocabularyUsage.of(['deadlift'], learning).isEmpty, isFalse);
  });

  test('is a snapshot: later picks and writes do not reach it', () {
    final learning = VocabularyLearning()..record('bp', 'bench press', day);
    final usage = VocabularyUsage.of(['bench press', 'squat'], learning);

    learning
      ..record('', 'squat', day)
      ..record('bp', 'barbell press', day);

    expect(usage.keys[1], 0);
    expect(usage.pickFor('bp'), 'bench press');
    expect(() => usage.keys[0] = 1, throwsUnsupportedError);
  });
}
