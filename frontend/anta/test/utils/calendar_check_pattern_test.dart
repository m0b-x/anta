import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/services/folder_search_service.dart';
import 'package:anta/utils/calendar_check_pattern.dart';

/// A custom pattern is the owner's own expression run on every occurrence
/// of every listed check: it must mean what JavaScript says it means, and no
/// pattern on any text may take longer than the budget allows.
void main() {
  /// Every match as `start-end [groups]`, by Dart's backtracking engine —
  /// the oracle for what the grammar means. Its matches carry no group
  /// offsets, so a group is compared by its text (null when it took no part).
  List<String> oracle(String pattern, String text) => [
    for (final m in RegExp(
      pattern,
      caseSensitive: false,
      multiLine: true,
    ).allMatches(text))
      '${m.start}-${m.end} '
          '${[for (var g = 1; g <= m.groupCount; g++) m.group(g)]}',
  ];

  List<String> ours(String pattern, String text) {
    final program = CheckPattern.programOf(pattern);
    expect(program, isNotNull, reason: pattern);
    final scan = program!.scan(text);
    expect(scan.ranOut, isFalse, reason: pattern);
    return [
      for (final m in scan.matches)
        '${m.start}-${m.end} ${[for (var g = 1; g <= program.groupCount; g++) m.startOf(g) < 0 ? null : text.substring(m.startOf(g), m.endOf(g))]}',
    ];
  }

  void expectSame(String pattern, String text) {
    expect(
      ours(pattern, text),
      oracle(pattern, text),
      reason: '/$pattern/ on ${jsonish(text)}',
    );
  }

  group('the same matches as RegExp', () {
    test('a corpus of every construct', () {
      const corpus = <(String, String)>[
        // Greedy against lazy.
        (r'a+', 'caaab'),
        (r'a+?', 'caaab'),
        (r'a*?b', 'aaab'),
        (r'<.+>', '<a><b>'),
        (r'<.+?>', '<a><b>'),
        (r'a{2,3}', 'aaaaaaa'),
        (r'a{2,3}?', 'aaaaaaa'),
        (r'a{2,}', 'aaaaa a'),
        (r'a{2,}?', 'aaaaa'),
        (r'a{3}', 'aaaaaaaa'),
        (r'a??b', 'ab'),
        (r'(a*?)*?b', 'aab'),
        // Alternation priority.
        (r'a|ab', 'ab'),
        (r'ab|a', 'ab'),
        (r'(a|ab)(c|bcd)(d*)', 'abcd'),
        (r'(a|ab)*c', 'ababc'),
        (r'(?:a|b|)+c', 'abc c'),
        // Groups: nested, optional, which took part, reset per iteration.
        (r'(a)|b', 'ba'),
        (r'(a)?b', 'b ab'),
        (r'(?:(a)|b)+', 'ab'),
        (r'((a)|(b))+', 'ab'),
        (r'(a(b)?)+', 'aba'),
        (r'(z)((a+)?(b+)?(c))*', 'zaacbbbcac'),
        (r'((a)|b)*?c', 'abc'),
        (r'(?<num>\d+)\s*kg', '5 kg 7kg'),
        (r'(\w+\s?){3}x', 'one two three x'),
        // Empty matches, empty iterations, and how the scan moves past.
        (r'x*', 'axxb'),
        (r'(a*)*', 'b'),
        (r'(a*)+', 'b'),
        (r'(a|)*', 'aa'),
        (r'(|a)+', 'aa'),
        (r'(?:|a)*', 'aa'),
        (r'(?:|a)?', 'a'),
        (r'(?:|a){0,2}', 'aa'),
        (r'(a?){2}a{2}', 'aa'),
        (r'(?:a?){3}', 'aaaa'),
        (r'(?:a{0,2}){2}b', 'aaab'),
        (r'(?:x(?:a+)?)+y', 'xxaxy'),
        // Line edges and word edges.
        (r'^', 'ab\ncd'),
        (r'$', 'ab\ncd'),
        (r'^\w+$', 'one\ntwo\r\nthree'),
        (r'^a|b$', 'ab\nba'),
        (r'a$\n^b', 'a\nb'),
        (r'(^|\s)(\d+)', '1 2\n3'),
        (r'.+', 'ab\ncd\re'),
        (r'\b', 'ab cd'),
        (r'\B', 'ab cd'),
        (r'\bmin\b', 'min admin min.'),
        (r'\bx', 'x xx'),
        // Case folding.
        (r'MINUTES', 'Minutes minutes'),
        (r'[A-Z]+', 'abcDEF'),
        // Letters outside the accent fold, so the oracle reads the same
        // pattern; the fold has its own group below.
        (r'ж+', 'ЖжZ'),
        (r'[ж]', 'Ж'),
        (r'[^ж]', 'Жжz'),
        (r'ς', 'σ ς Σ'),
        // Classes: negated, empty, everything, escapes, ranges.
        (r'[^a-z]+', 'ABC def 12'),
        (r'[]a', 'a'),
        (r'[^]+', 'a\nb'),
        (r'[\d.,]+', 'x 12,5.3 y'),
        (r'[\w-]+', 'a-b c_d'),
        (r'[a\-z]+', 'a-z b'),
        (r'[\d-z]+', '1-z x'),
        (r'[a-c][^a-c]', 'abcd'),
        (r'[\b]', 'a\bb'),
        (r'\s+', 'a \t b'),
        (r'\S+', 'ab  cd'),
        (r'\D+', '12ab34'),
        (r'\W+', 'ab, cd'),
        // Escapes.
        (r'A\x62', 'AB ab'),
        (r'\t|\n', 'a\tb\nc'),
        (r'\.\*\+\?\(\)\[\]\{\}\|\^\$\\', r'.*+?()[]{}|^$\'),
        (r'a]', 'a]'),
        (r'a}', 'a}'),
        // The owner's kind of pattern.
        (r'(\d+)\s*min', 'ran 5 km in 30 min'),
        (r'minutes:\s*(\d+(?:[.,]\d+)?)', 'Minutes: 12,5\nminutes: 3'),
        (r'(\d+)(?:\s*min)+', '20 min min 5min'),
        (r'\w+\s*(\d+)\s*kg', 'bench 60 kg'),
        (r'(a{2,2})*b', 'aaaaab'),
        (r'\d{1,3}(?:[.,]\d{3})*', '1.234.567 and 12,34'),
      ];
      expect(corpus.length, greaterThanOrEqualTo(60));
      for (final (pattern, text) in corpus) {
        expectSame(pattern, text);
      }
    });

    test('a few thousand seeded random patterns on short texts', () {
      final random = Random(20261207);
      const atoms = ['a', 'b', 'A', '.', '[ab]', '[^a]', '[a-b]', r'\w', ''];
      const edges = ['^', r'$', r'\b', r'\B'];
      const quantifiers = ['', '*', '+', '?', '{2}', '{0,2}', '{1,}', '{2,}'];

      String quantifier() {
        final q = quantifiers[random.nextInt(quantifiers.length)];
        return q.isEmpty || random.nextBool() ? q : '$q?';
      }

      String pattern(int depth) {
        if (depth <= 0) {
          if (random.nextInt(6) == 0) {
            return edges[random.nextInt(edges.length)];
          }
          final atom = atoms[random.nextInt(atoms.length)];
          return atom.isEmpty ? atom : atom + quantifier();
        }
        return switch (random.nextInt(6)) {
          0 => '(${pattern(depth - 1)})${quantifier()}',
          1 => '(?:${pattern(depth - 1)})${quantifier()}',
          2 => '${pattern(depth - 1)}|${pattern(depth - 1)}',
          3 => '(${pattern(depth - 1)}|${pattern(depth - 1)})${quantifier()}',
          _ => pattern(depth - 1) + pattern(depth - 1),
        };
      }

      const alphabet = 'aAb\n ';
      var compared = 0;
      for (var k = 0; k < 4000; k++) {
        final p = pattern(1 + random.nextInt(3));
        // The empty pattern is refused before it runs; nothing to compare.
        if (p.isEmpty) continue;
        final text = String.fromCharCodes([
          for (var i = random.nextInt(12); i > 0; i--)
            alphabet.codeUnitAt(random.nextInt(alphabet.length)),
        ]);
        expectSame(p, text);
        compared++;
      }
      expect(compared, greaterThan(3500));
    });
  });

  group('bounded by construction', () {
    final words = 'today we did legs and some cardio afterwards felt good ';
    final prose = (words * 40).substring(0, 2000);
    final lorem = ('lorem 12 ipsum dolor 7 sit ' * 80).substring(0, 2000);
    final lines = List.filled(
      50,
      'walked 12 km today, 35 min, felt ok 9/10',
    ).join('\n').substring(0, 2000);
    final runOfA = 'a' * 2000;

    test('every expression the review got past the old guard ends', () {
      final cases = <(String, String)>[
        (r'(\w+\s?){12}x', prose),
        (r'(\w+\s?){12}x', prose.substring(0, 300)),
        (r'(a+){8}b', runOfA),
        (r'[^](a+)+[x]', 'b${runOfA.substring(1)}'),
        (r'a{0,99}a{0,99}a{0,99}a{0,99}b', runOfA),
        (r'a+a+a+b', runOfA),
        (r'.*.*.*x', 'b' * 2000),
        (r'.*(\d+).*kg', lorem),
        (r'.*(\d+).*kg', lines),
        (r'[^](\w+\s?)+x', prose),
        (r'(?:\w+\s){1,20}(\d+)', prose),
        (r'(a+)+b', runOfA),
        (r'(?:a+)+b', runOfA),
        (r'(a|a)+b', runOfA),
        (r'((a)+)+b', runOfA),
        (r'(a+){2,}b', runOfA),
        (r'(a+){1,30}b', runOfA),
        (r'(a+?)+?b', runOfA),
        (r'(a?){25}a{25}', runOfA),
        (r'(?:\w?){24}\w{24}', 'b' * 2000),
        (r'(a|aa){40}b', runOfA),
        (r'(?:a+){10}b', runOfA),
        (r'[]|(a+)+[a]b', runOfA),
        (r'[^]a+a+a+a+a+[x]', 'b${runOfA.substring(1)}'),
        (r'(\s*\S+)+x', prose),
        (r'\d+\s*\d+\s*\d+\s*x', '1' * 2000),
        (r'\d{1,99}\d{1,99}\d{1,99}\d{1,99}\d{1,99}x', '1' * 2000),
        (r'(a*)*b', runOfA),
        (r'(a|a)*b', runOfA),
        (r'(.*)*x', 'b' * 2000),
        (r'a.*x|a', runOfA),
        ('${'(' * 60}a${')*' * 60}b', runOfA),
      ];
      for (final (pattern, text) in cases) {
        final program = CheckPattern.programOf(pattern);
        expect(program, isNotNull, reason: pattern);
        final first = program!.scan(text);
        final again = program.scan(text);
        expect(
          first.steps,
          lessThanOrEqualTo(CheckMetrics.patternStepBudget),
          reason: pattern,
        );
        expect(again.steps, first.steps, reason: pattern);
        expect(again.ranOut, first.ranOut, reason: pattern);
        expect(
          [for (final m in again.matches) (m.start, m.end)],
          [for (final m in first.matches) (m.start, m.end)],
          reason: pattern,
        );
      }
    });

    test('counts past the cap are refused before they run', () {
      expect(
        CheckPattern.problemOf(r'a{0,200}a{0,200}a{0,200}a{0,200}b'),
        CheckPatternProblem.tooSlow,
      );
      expect(
        CheckPattern.problemOf(r'\d{1,99999999999999999999}'),
        CheckPatternProblem.tooSlow,
      );
    });

    test('an honest pattern on a full text stays far from the budget', () {
      for (final (pattern, text) in [
        (r'(\d+)\s*min', lines),
        (r'minutes:\s*(\d+(?:[.,]\d+)?)', lines),
        (r'.*(\d+).*kg', lorem),
        (r'\w+\s*(\d+)\s*kg', lorem),
        (r'(\d+)(?:\s*min)+', lines),
      ]) {
        final scan = CheckPattern.programOf(pattern)!.scan(text);
        expect(
          scan.steps,
          lessThan(CheckMetrics.patternStepBudget ~/ 10),
          reason: pattern,
        );
      }
    });

    test('a scan past its budget stops and keeps no match', () {
      final program = CheckPattern.programOf('a.*x|a')!;
      final scan = program.scan(runOfA);
      expect(scan.ranOut, isTrue);
      expect(scan.matches, isEmpty);
      expect(scan.steps, CheckMetrics.patternStepBudget);
      final small = program.scan(runOfA, budget: 1000);
      expect(small.ranOut, isTrue);
      expect(small.steps, 1000);
      expect(program.scan('a' * 20).ranOut, isFalse);
    });
  });

  group('the guard', () {
    test('in order: empty, too long, unreadable, too slow', () {
      expect(CheckPattern.problemOf(''), CheckPatternProblem.empty);
      expect(CheckPattern.problemOf('a' * 201), CheckPatternProblem.tooLong);
      expect(CheckPattern.problemOf('a' * 200), isNull);
      expect(CheckPattern.problemOf('(a{500}'), CheckPatternProblem.invalid);
      expect(CheckPattern.problemOf('a{101}'), CheckPatternProblem.tooSlow);
      expect(CheckPattern.problemOf('a{1,101}'), CheckPatternProblem.tooSlow);
      expect(CheckPattern.problemOf('a{100}'), isNull);
      expect(
        CheckPattern.problemOf('(?:a{100}){30}'),
        CheckPatternProblem.tooSlow,
        reason: 'a program over the cap',
      );
    });

    test('refuses every construct outside the grammar', () {
      for (final unreadable in [
        r'(?=a)',
        r'(?!a)',
        r'(?<=a)b',
        r'(?<!a)b',
        r'(a)\1',
        r'(?<n>a)\k<n>',
        r'\p{L}',
        r'\P{L}',
        r'\cA',
        r'(?i)a',
        r'(?i:a)',
        r'\0',
        r'\8',
        r'\q',
        r'\u12',
        r'\u{41}',
        r'\xG1',
        r'a{',
        r'a{1',
        r'a{,2}',
        r'a{1,2',
        r'a{x}',
        r'a{1, 2}',
        r'{2}',
        r'x{2,1}',
        r'*a',
        r'a**',
        r'a???',
        r'a{2}{3}',
        r'^*',
        r'\b+',
        r'(a',
        r'a)',
        r'[a',
        r'[z-a]',
        r'\',
        r'(?)',
        r'(?<1a>x)',
        r'(?<a>x)(?<a>y)',
      ]) {
        expect(
          CheckPattern.problemOf(unreadable),
          CheckPatternProblem.invalid,
          reason: unreadable,
        );
      }
    });

    test('accepts what the old guard had to refuse, and reads it right', () {
      for (final (pattern, text) in [
        (r'(\d+)\s*min', 'ran 5 km in 30 min'),
        (r'minutes:\s*(\d+(?:[.,]\d+)?)', 'minutes: 12,5'),
        (r'[a-z]+\d*', 'abc12 de'),
        (r'(\d+)(?:\s*min)+', '20 min min'),
        (r'\w+\s*(\d+)\s*kg', 'bench 60 kg'),
        (r'(a{2,2})*b', 'aaaaab'),
        (r'(a+)+', 'aaa b'),
        (r'((a)*b){2,}', 'abab'),
        (r'a+b+c*d+', 'abd'),
      ]) {
        expect(CheckPattern.problemOf(pattern), isNull, reason: pattern);
        expectSame(pattern, text);
      }
    });

    test('never throws, whatever the string', () {
      final random = Random(7);
      final pieces = [
        ...r'\()[]{}*+?|^$.-,<>=!:adukxpc019 é'.split(''),
        '99999999999999999999',
        '\uD800',
      ];
      for (var k = 0; k < 5000; k++) {
        final pattern = [
          for (var i = random.nextInt(20); i > 0; i--)
            pieces[random.nextInt(pieces.length)],
        ].join();
        final problem = CheckPattern.problemOf(pattern);
        if (problem == null) {
          expect(
            CheckPattern.programOf(pattern)!.scan('aa1 é\nb').ranOut,
            isFalse,
          );
        }
      }
    });
  });

  group('the accent fold (AL)', () {
    /// What the program finds in [text] once the reader has folded it.
    List<String> found(String pattern, String text) {
      final folded = removeDiacritics(text);
      return [
        for (final m in CheckPattern.programOf(pattern)!.scan(folded).matches)
          folded.substring(m.start, m.end),
      ];
    }

    test('a literal finds both spellings, either way round, any case', () {
      for (final pattern in ['Durată', 'durata', 'DURATĂ', 'DURATA']) {
        for (final text in ['Durată', 'durata', 'DURATĂ', 'DURATA']) {
          expect(found(pattern, text), hasLength(1), reason: '$pattern $text');
        }
      }
      expect(found('Länge', 'lange'), hasLength(1));
      expect(found('lange', 'Länge'), hasLength(1));
      expect(found('ă', 'ă a Ă A'), hasLength(4));
      expect(found(r'ă', 'a'), ['a'], reason: 'after escape decoding');
    });

    test('Romanian t with a comma below and with a cedilla fold alike', () {
      for (final pattern in ['distanță', 'distanţă', 'distanta']) {
        for (final text in ['distanță', 'distanţă', 'distanta']) {
          expect(found(pattern, text), hasLength(1), reason: '$pattern $text');
        }
      }
    });

    test('a class member folds; a range keeps its endpoints', () {
      expect(found('[ăâ]', 'ă â a'), hasLength(3));
      expect(found('[^ă]', 'ăb'), ['b']);
      expect(found('[à-å]', 'á a'), isEmpty);
    });

    test('an accented letter is a word character', () {
      expect(found(r'\w+', 'durată lungă'), ['durata', 'lunga']);
      expect(found(r'\bdurată\b', 'o durată.'), ['durata']);
      expect(found(r'\bdurat\b', 'durată'), isEmpty);
      final edges = CheckPattern.programOf(r'\b')!.scan(removeDiacritics('ță'));
      expect([for (final m in edges.matches) m.start], [0, 2]);
    });

    test('a unit that folds to several is one atom', () {
      expect(found('ß+', 'ssss'), ['ssss']);
      expect(found('ß+', 's'), isEmpty);
      expect(found('ß?x', 'ßx sx x'), ['ssx', 'x', 'x']);
      expect(found('[ß]', 'ß ss s'), isEmpty);
      expect(found('Æ', 'ae AE æ'), ['ae', 'AE', 'ae']);
    });

    test('the program counts what is compiled', () {
      expect(
        CheckPattern.programOf('ß')!.length,
        CheckPattern.programOf('ss')!.length,
      );
    });
  });

  test('a class differs from JavaScript only for three-way case forms', () {
    // JavaScript asks whether any member folds as the unit does; the
    // matcher tests the unit, its folded form and that form's lower case.
    for (final (member, unit) in [('ϑ', 'θ'), ('µ', 'μ')]) {
      expect(
        RegExp('[$member]', caseSensitive: false).hasMatch(unit),
        isTrue,
        reason: 'JavaScript: [$member] finds $unit',
      );
      expect(
        CheckPattern.programOf('[$member]')!.scan(unit).matches,
        isEmpty,
        reason: 'the matcher: [$member] does not find $unit',
      );
      expect(
        CheckPattern.programOf(member)!.scan(unit).matches,
        hasLength(1),
        reason: 'a literal compares folded forms',
      );
    }
  });

  group('the seed', () {
    test('reads every label literally', () {
      final labels = [
        for (var c = 0x20; c < 0x7f; c++) String.fromCharCode(c),
        '–',
        'é',
        'ß',
        '€',
        '°',
        ' ',
        '\t',
        r'()[]{}*+?.^$|\/()[]{}*+?.^$|\/()[]{}*+?.'.substring(0, 40),
      ];
      for (final label in labels) {
        final seed = CheckPattern.seedFrom(label);
        expect(CheckPattern.problemOf(seed), isNull, reason: label);
        final text = removeDiacritics('$label: 35');
        final scan = CheckPattern.programOf(seed)!.scan(text);
        expect(scan.matches, isNotEmpty, reason: label);
        final m = scan.matches.first;
        expect(text.substring(m.startOf(1), m.endOf(1)), '35');
      }
    });

    test('reads the spellings label mode reads', () {
      final program = CheckPattern.programOf(CheckPattern.seedFrom('minutes'))!;
      for (final (text, number) in [
        ('minutes: 35', '35'),
        ('minutes=35', '35'),
        ('minutes - 35', '35'),
        ('minutes 35', '35'),
        ('Minutes: 35,5', '35,5'),
      ]) {
        final m = program.scan(text).matches.single;
        expect(text.substring(m.startOf(1), m.endOf(1)), number, reason: text);
      }
    });
  });
}

String jsonish(String text) =>
    "'${text.replaceAll('\n', r'\n').replaceAll('\r', r'\r')}'";
