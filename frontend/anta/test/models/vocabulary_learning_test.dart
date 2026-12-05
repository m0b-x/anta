import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/vocabulary_learning.dart';

/// The learned value is read by every keystroke's ranking and written whole
/// on every pick, from a settings row a backup carries between versions. So
/// the formula has to be the one the record states — two terms compare by
/// `K` alone on any day — the caps have to hold whatever comes in, and a row
/// that does not read must cost the person their learning, never the editor.
void main() {
  final start = DateTime.utc(2026, 1, 1);
  final t0 = VocabularyLearning.dayOf(start);
  DateTime dayAfter(num days) => start.add(
    Duration(milliseconds: (days * Duration.millisecondsPerDay).round()),
  );
  double log2(num x) => math.log(x) / math.ln2;

  group('the use number', () {
    test('a first pick sets K to its own day', () {
      final learning = VocabularyLearning()..record('bp', 'bench press', start);

      expect(t0, 20454);
      expect(learning.keyOf('bench press'), t0);
      expect(learning.keyOf('squat'), isNull);
    });

    test('two picks the same day sit one half-life later', () {
      final learning = VocabularyLearning()
        ..record('bp', 'bench press', start)
        ..record('', 'bench press', start);

      expect(learning.keyOf('bench press'), closeTo(t0 + 30, 1e-9));
    });

    test('three picks the same day sit log2(3) half-lives later', () {
      final learning = VocabularyLearning();
      for (var i = 0; i < 3; i++) {
        learning.record('', 'bench press', start);
      }

      expect(learning.keyOf('bench press'), closeTo(t0 + 30 * log2(3), 1e-9));
    });

    test('a pick a half-life after the first adds log2(1.5) half-lives', () {
      final learning = VocabularyLearning()
        ..record('', 'bench press', start)
        ..record('', 'bench press', dayAfter(30));

      expect(
        learning.keyOf('bench press'),
        closeTo(t0 + 30 + 30 * log2(1.5), 1e-9),
      );
    });

    test('the order of the picks does not change K', () {
      final forward = VocabularyLearning()
        ..record('', 'row', start)
        ..record('', 'row', dayAfter(45));
      final backward = VocabularyLearning()
        ..record('', 'row', dayAfter(45))
        ..record('', 'row', start);

      expect(backward.keyOf('row'), closeTo(forward.keyOf('row')!, 1e-9));
    });

    test('a pick far below K neither overflows nor moves it', () {
      final learning = VocabularyLearning.decode(
        jsonEncode({
          'v': 1,
          'terms': {'deadlift': t0 + 100000},
          'picks': [],
        }),
      )..record('', 'deadlift', start);

      expect(learning.keyOf('deadlift'), closeTo(t0 + 100000, 1e-6));
      expect(learning.keyOf('deadlift')!.isFinite, isTrue);
    });

    test('a term picked often long ago yields to one picked once today, and '
        'not to one picked once a little after it', () {
      final learning = VocabularyLearning();
      for (var i = 0; i < 10; i++) {
        learning.record('', 'bench press', start);
      }
      learning
        ..record('', 'squat', dayAfter(200))
        ..record('', 'lunge', dayAfter(60));

      final often = learning.keyOf('bench press')!;
      expect(often, closeTo(t0 + 30 * log2(10), 1e-9));
      expect(learning.keyOf('squat')!, greaterThan(often));
      expect(learning.keyOf('lunge')!, lessThan(often));
    });
  });

  group('the remembered picks', () {
    test('a pick with nothing typed counts the term and remembers no pair', () {
      final learning = VocabularyLearning()..record('', 'squat', start);

      expect(learning.keyOf('squat'), t0);
      expect(learning.picks, isEmpty);
      expect(learning.isEmpty, isFalse);
    });

    test('another term for the same letters replaces the pair and moves it '
        'last', () {
      final learning = VocabularyLearning()
        ..record('bp', 'bench press', start)
        ..record('sq', 'squat', start)
        ..record('bp', 'barbell press', start);

      expect(learning.pickFor('bp'), 'barbell press');
      expect(learning.picks.keys, ['sq', 'bp']);
      // The use of both terms is kept: the pair is what the letters mean,
      // not how often either term is logged.
      expect(learning.keyOf('bench press'), t0);
      expect(learning.keyOf('barbell press'), t0);
    });

    test('the same pair picked again moves last', () {
      final learning = VocabularyLearning()
        ..record('bp', 'bench press', start)
        ..record('sq', 'squat', start)
        ..record('bp', 'bench press', start);

      expect(learning.picks.keys, ['sq', 'bp']);
    });
  });

  group('the caps', () {
    test('past the term cap the lowest K goes', () {
      final learning = VocabularyLearning();
      for (var i = 0; i < VocabularyLearning.maxTerms; i++) {
        learning.record('', 'term $i', dayAfter(i));
      }
      learning.record('', 'newcomer', dayAfter(600));

      expect(learning.terms, hasLength(VocabularyLearning.maxTerms));
      expect(learning.keyOf('term 0'), isNull);
      expect(learning.keyOf('term 1'), isNotNull);
      expect(learning.keyOf('newcomer'), isNotNull);
    });

    test('the term just picked stays even when its K is the lowest', () {
      final learning = VocabularyLearning.decode(
        jsonEncode({
          'v': 1,
          'terms': {
            for (var i = 0; i < VocabularyLearning.maxTerms; i++)
              'term $i': t0 + 1000 + i,
          },
          'picks': [],
        }),
      )..record('nc', 'newcomer', start);

      expect(learning.terms, hasLength(VocabularyLearning.maxTerms));
      expect(learning.keyOf('newcomer'), t0);
      expect(learning.keyOf('term 0'), isNull);
      expect(learning.pickFor('nc'), 'newcomer');
    });

    test('a pick of a term already learned evicts nothing', () {
      final learning = VocabularyLearning();
      for (var i = 0; i < VocabularyLearning.maxTerms; i++) {
        learning.record('', 'term $i', dayAfter(i));
      }
      learning.record('', 'term 0', dayAfter(600));

      expect(learning.terms, hasLength(VocabularyLearning.maxTerms));
      expect(learning.keyOf('term 0'), isNotNull);
    });

    test('past the pick cap the oldest pair goes', () {
      final learning = VocabularyLearning();
      for (var i = 0; i <= VocabularyLearning.maxPicks; i++) {
        learning.record('q$i', 'term', start);
      }

      expect(learning.picks, hasLength(VocabularyLearning.maxPicks));
      expect(learning.pickFor('q0'), isNull);
      expect(learning.pickFor('q1'), 'term');
      expect(learning.picks.keys.last, 'q${VocabularyLearning.maxPicks}');
    });

    test('the caps hold over a decoded value', () {
      final learning = VocabularyLearning.decode(
        jsonEncode({
          'v': 1,
          'terms': {
            for (var i = 0; i < VocabularyLearning.maxTerms + 100; i++)
              'term $i': t0 + i,
          },
          'picks': [
            for (var i = 0; i < VocabularyLearning.maxPicks + 100; i++)
              ['q$i', 'term $i'],
          ],
        }),
      );

      expect(learning.terms, hasLength(VocabularyLearning.maxTerms));
      expect(learning.keyOf('term 99'), isNull);
      expect(learning.keyOf('term 100'), isNotNull);
      expect(learning.picks, hasLength(VocabularyLearning.maxPicks));
      expect(learning.picks.keys.first, 'q100');
    });
  });

  group('the stored value', () {
    test('round-trips its terms and its picks in order', () {
      final learning = VocabularyLearning()
        ..record('bp', 'bench press', start)
        ..record('', 'bench press', dayAfter(3.25))
        ..record('sq', 'squat', dayAfter(1))
        ..record('dl', 'deadlift', dayAfter(2));

      final raw = learning.encode();
      final back = VocabularyLearning.decode(raw);

      expect(jsonDecode(raw)['v'], 1);
      expect(back.terms, learning.terms);
      expect(back.picks.entries.map((e) => [e.key, e.value]), [
        ['bp', 'bench press'],
        ['sq', 'squat'],
        ['dl', 'deadlift'],
      ]);
      expect(back.encode(), raw);
    });

    test('nothing learned is an empty value', () {
      final learning = VocabularyLearning();

      expect(learning.isEmpty, isTrue);
      expect(VocabularyLearning.decode(learning.encode()).isEmpty, isTrue);
    });

    test('a whole number of days reads as a K', () {
      final learning = VocabularyLearning.decode(
        '{"v":1,"terms":{"squat":20454},"picks":[]}',
      );

      expect(learning.keyOf('squat'), 20454.0);
    });

    test('a value that does not read is nothing learned', () {
      for (final raw in [
        null,
        '',
        'not json',
        '{"v":1,',
        '[1,2]',
        '"text"',
        '{"v":2,"terms":{"squat":20454},"picks":[["sq","squat"]]}',
        '{"v":"1","terms":{"squat":20454},"picks":[]}',
        '{"terms":{"squat":20454},"picks":[]}',
      ]) {
        expect(VocabularyLearning.decode(raw).isEmpty, isTrue, reason: raw);
      }
    });

    test('a part of the wrong shape costs only that part', () {
      final noTerms = VocabularyLearning.decode(
        '{"v":1,"terms":[1,2],"picks":[["sq","squat"]]}',
      );
      expect(noTerms.terms, isEmpty);
      expect(noTerms.pickFor('sq'), 'squat');

      final noPicks = VocabularyLearning.decode(
        '{"v":1,"terms":{"squat":20454},"picks":{"sq":"squat"}}',
      );
      expect(noPicks.keyOf('squat'), 20454.0);
      expect(noPicks.picks, isEmpty);
    });

    test('a bad term costs only itself', () {
      final learning = VocabularyLearning.decode(
        '{"v":1,"terms":{"squat":20454.5,"row":"20454","":20454,'
        '"lunge":null,"curl":[1],"press":1e400},"picks":[]}',
      );

      expect(learning.terms, {'squat': 20454.5});
    });

    test('a bad pair costs only itself', () {
      final learning = VocabularyLearning.decode(
        '{"v":1,"terms":{},"picks":[["sq","squat"],[1,2],["a"],'
        '["a","b","c"],"x",["","squat"],["bp",""],null,["dl","deadlift"]]}',
      );

      expect(learning.picks, {'sq': 'squat', 'dl': 'deadlift'});
    });
  });
}
