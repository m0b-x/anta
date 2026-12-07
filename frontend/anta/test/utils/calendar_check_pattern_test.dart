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
      // `ж` and `Ж` are a case pair outside the accent fold, so the oracle
      // reads the same pattern the matcher compiles.
      const atoms = [
        'a',
        'b',
        'A',
        '1',
        'ж',
        'Ж',
        '.',
        '[ab]',
        '[^a]',
        '[a-b]',
        '[ж]',
        '[0-9a]',
        r'\w',
        r'\W',
        r'\d',
        r'\D',
        r'\s',
        r'\S',
        '',
      ];
      const edges = ['^', r'$', r'\b', r'\B'];
      const quantifiers = [
        '',
        '*',
        '+',
        '?',
        '{0}',
        '{2}',
        '{3}',
        '{0,2}',
        '{1,2}',
        '{1,3}',
        '{1,}',
        '{2,}',
      ];
      var names = 0;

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
        return switch (random.nextInt(7)) {
          0 => '(${pattern(depth - 1)})${quantifier()}',
          1 => '(?:${pattern(depth - 1)})${quantifier()}',
          2 => '${pattern(depth - 1)}|${pattern(depth - 1)}',
          3 => '(${pattern(depth - 1)}|${pattern(depth - 1)})${quantifier()}',
          4 => '(?<g${names++}>${pattern(depth - 1)})${quantifier()}',
          _ => pattern(depth - 1) + pattern(depth - 1),
        };
      }

      // Dart's engine backtracks, and on a hard enough pattern it gives up
      // and answers "no match", which would read here as a difference. The
      // patterns stay small by construction — three levels, eight atoms,
      // counts of three — and the texts short, so the oracle's work stays
      // far from that point. The bounds — groups three deep, the longest
      // pattern the tables can spell at that depth — are checked over every
      // case before any is compared, so a generator that grows fails here,
      // not as a difference.
      const maxDepth = 3;
      const maxNesting = 3;
      const maxPattern = 160;
      const maxText = 12;
      const alphabet = 'aAb1 0\n\r\u{2028}жЖ';
      final cases = <(String, String)>[];
      for (var k = 0; k < 4000; k++) {
        names = 0;
        final p = pattern(1 + random.nextInt(maxDepth));
        // The empty pattern is refused before it runs; nothing to compare.
        if (p.isEmpty) continue;
        final text = String.fromCharCodes([
          for (var i = random.nextInt(maxText + 1); i > 0; i--)
            alphabet.codeUnitAt(random.nextInt(alphabet.length)),
        ]);
        cases.add((p, text));
      }
      expect(cases.length, greaterThan(3500));
      int nesting(String p) {
        var depth = 0;
        var deepest = 0;
        for (var i = 0; i < p.length; i++) {
          if (p[i] == r'\') {
            i++;
          } else if (p[i] == '(') {
            deepest = max(deepest, ++depth);
          } else if (p[i] == ')') {
            depth--;
          }
        }
        return deepest;
      }

      for (final (p, _) in cases) {
        expect(p.length, lessThanOrEqualTo(maxPattern), reason: p);
        expect(nesting(p), lessThanOrEqualTo(maxNesting), reason: p);
      }
      for (final (p, text) in cases) {
        expectSame(p, text);
      }
    });

    test('group offsets, which RegExp cannot show', () {
      // Each checked against RegExp's matches and group texts; -1 is a
      // group that took no part.
      for (final (pattern, text, expected) in <(String, String, List<String>)>[
        (r'(?:(a)|b){2}', 'ab', ['0-2 [-1--1]']),
        (r'(a)?(a)?a', 'aa', ['0-2 [0-1, -1--1]']),
        (r'x*?', 'xx', ['0-0 []', '1-1 []', '2-2 []']),
        (r'^$', 'a\r\n\r\nb', ['2-2 []', '3-3 []', '4-4 []']),
        (
          r'(\d+)\s*(min|m)?',
          '5 min 6m 7',
          ['0-5 [0-1, 2-5]', '6-8 [6-7, 7-8]', '9-10 [9-10, -1--1]'],
        ),
        (r'(?:a|())*b', 'aab', ['0-3 [-1--1]']),
        (r'.$', 'a\u{2028}b', ['0-1 []', '2-3 []']),
      ]) {
        final program = CheckPattern.programOf(pattern)!;
        expect(
          [
            for (final m in program.scan(text).matches)
              '${m.start}-${m.end} '
                  '${[for (var g = 1; g <= program.groupCount; g++) '${m.startOf(g)}-${m.endOf(g)}']}',
          ],
          expected,
          reason: '/$pattern/ on ${jsonish(text)}',
        );
        expectSame(pattern, text);
      }
    });

    test('UTF-16 units, as JavaScript without its u flag reads them', () {
      const emoji = '\u{1F600}';
      for (final pattern in ['.', '[$emoji]']) {
        expect(
          [
            for (final m in CheckPattern.programOf(
              pattern,
            )!.scan(emoji).matches)
              m.start,
          ],
          [0, 1],
          reason: pattern,
        );
        expectSame(pattern, emoji);
      }
      // A repeat takes the last unit alone: the low half, twice.
      final repeat = CheckPattern.programOf('$emoji+')!;
      expect(repeat.scan('$emoji\uDE00').matches.single.end, 3);
      expect(repeat.scan('$emoji$emoji').matches, hasLength(2));
      expectSame('$emoji+', '$emoji\uDE00');
      expectSame('$emoji+', '$emoji$emoji');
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
      // Whether each runs out on 2,000 characters, at 256 steps a character.
      final cases = <(String, String, bool)>[
        (r'(\w+\s?){12}x', prose, false),
        (r'(\w+\s?){12}x', prose.substring(0, 300), false),
        (r'(a+){8}b', runOfA, false),
        (r'[^](a+)+[x]', 'b${runOfA.substring(1)}', false),
        (r'a{0,99}a{0,99}a{0,99}a{0,99}b', runOfA, true),
        (r'a+a+a+b', runOfA, false),
        (r'.*.*.*x', 'b' * 2000, false),
        (r'.*(\d+).*kg', lorem, false),
        (r'.*(\d+).*kg', lines, false),
        (r'[^](\w+\s?)+x', prose, false),
        (r'(?:\w+\s){1,20}(\d+)', prose, false),
        (r'(a+)+b', runOfA, false),
        (r'(?:a+)+b', runOfA, false),
        (r'(a|a)+b', runOfA, false),
        (r'((a)+)+b', runOfA, false),
        (r'(a+){2,}b', runOfA, false),
        (r'(a+){1,30}b', runOfA, true),
        (r'(a+?)+?b', runOfA, false),
        (r'(a?){25}a{25}', runOfA, false),
        (r'(?:\w?){24}\w{24}', 'b' * 2000, false),
        (r'(a|aa){40}b', runOfA, true),
        (r'(?:a+){10}b', runOfA, false),
        (r'[]|(a+)+[a]b', runOfA, false),
        (r'[^]a+a+a+a+a+[x]', 'b${runOfA.substring(1)}', false),
        (r'(\s*\S+)+x', prose, false),
        (r'\d+\s*\d+\s*\d+\s*x', '1' * 2000, false),
        (r'\d{1,99}\d{1,99}\d{1,99}\d{1,99}\d{1,99}x', '1' * 2000, true),
        (r'(a*)*b', runOfA, false),
        (r'(a|a)*b', runOfA, false),
        (r'(.*)*x', 'b' * 2000, false),
        (r'a.*x|a', runOfA, true),
        ('${'(' * 60}a${')*' * 60}b', runOfA, true),
      ];
      for (final (pattern, text, runsOut) in cases) {
        final program = CheckPattern.programOf(pattern);
        expect(program, isNotNull, reason: pattern);
        final first = program!.scan(text);
        final again = program.scan(text);
        expect(first.ranOut, runsOut, reason: pattern);
        if (runsOut) {
          expect(
            first.steps,
            CheckPattern.budgetFor(text.length),
            reason: pattern,
          );
        } else {
          // The count is exact: the steps it took suffice, one fewer not.
          expect(
            program.scan(text, budget: first.steps).ranOut,
            isFalse,
            reason: pattern,
          );
          expect(
            program.scan(text, budget: first.steps - 1).ranOut,
            isTrue,
            reason: pattern,
          );
        }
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
        (CheckPattern.seedFrom('minutes'), lines),
      ]) {
        final scan = CheckPattern.programOf(pattern)!.scan(text);
        expect(
          scan.steps,
          lessThan(CheckPattern.budgetFor(text.length) ~/ 8),
          reason: pattern,
        );
      }
    });

    test('a scan past its budget stops and keeps no match', () {
      final program = CheckPattern.programOf('a.*x|a')!;
      final scan = program.scan(runOfA);
      expect(scan.ranOut, isTrue);
      expect(scan.matches, isEmpty);
      expect(scan.steps, CheckPattern.budgetFor(runOfA.length));
      final small = program.scan(runOfA, budget: 1000);
      expect(small.ranOut, isTrue);
      expect(small.steps, 1000);
      expect(program.scan('a' * 20).ranOut, isFalse);
    });
  });

  group('the budget is per character (AT)', () {
    test('256 steps a character, never under 4,096', () {
      expect(CheckPattern.budgetFor(0), 4096);
      expect(CheckPattern.budgetFor(16), 4096);
      expect(CheckPattern.budgetFor(17), 4352);
      expect(CheckPattern.budgetFor(2000), 512000);
      expect(CheckPattern.budgetFor(4000), 1024000);
    });

    test('a text is judged by its own length', () {
      // A greedy `.*` behind each number costs the rest of the line once
      // per number, so a longer line of them costs more a character.
      final program = CheckPattern.programOf(r'(\d+)(?:.*min)?')!;
      final long = '5 a ' * 150;
      expect(program.scan(long).ranOut, isTrue);
      expect(program.scan(long, budget: 1 << 30).matches, hasLength(150));
      final short = '5 a ' * 20;
      expect(program.scan(short).matches, hasLength(20));
      expect(program.scan(long).ranOut, isTrue);
      expect(program.scan(short).ranOut, isFalse);
    });

    test('the visited table carries over scans and starts over intact', () {
      for (final (pattern, texts) in <(String, List<String>)>[
        (r'(a|)*b', ['aab', 'ab', 'b aab']),
        (r'(\d+)\s*(min|m)?', ['5 min 6m 7', '8 m', '9']),
        (r'(?:x(?:a+)?)+y', ['xxaxy', 'xy', 'xaxa']),
      ]) {
        final program = CheckPattern.programOf(pattern)!;
        final steps = <int>[];
        for (final text in texts) {
          expectSame(pattern, text);
          steps.add(program.scan(text).steps);
        }
        // Scans that start the table over mid-pass, from a cleared table:
        // the same matches, at the same cost.
        for (final from in [0x7fffffff - 3, 0x7fffffff - 40]) {
          CheckPatternProgram.generationForTesting = from;
          for (final (i, text) in texts.indexed) {
            expectSame(pattern, text);
            expect(program.scan(text).steps, steps[i], reason: text);
          }
        }
      }
    });

    test('a search that starts on the bound, and one past it (F7)', () {
      // A search moves the generation on once, then at most once a position
      // and once more at the end: from the last value that needs no reset
      // it stays under the largest the table holds; one past it, the table
      // starts over. A text with no match is one search, so where the
      // generation ends says which.
      const largest = 0x7fffffff;
      for (final (pattern, text, matches) in <(String, String, bool)>[
        (r'(a|)*b', 'aaa', false),
        (r'(?:x(?:a+)?)+y', 'xaxa', false),
        (r'(a|)*b', 'aab', true),
        (r'(\d+)\s*(min|m)?', '5 min', true),
      ]) {
        final program = CheckPattern.programOf(pattern)!;
        CheckPatternProgram.generationForTesting = 0;
        final steps = program.scan(text).steps;
        final last = largest - text.length - 2;
        for (final start in [last, last + 1]) {
          final reason = '/$pattern/ on $text from $start';
          CheckPatternProgram.generationForTesting = start;
          expect(program.scan(text).steps, steps, reason: reason);
          if (!matches) {
            final ended = CheckPatternProgram.generationForTesting;
            expect(
              ended,
              start == last ? greaterThan(start) : lessThan(start),
              reason: reason,
            );
          }
          CheckPatternProgram.generationForTesting = start;
          expectSame(pattern, text);
        }
      }
    });

    test('one table serves every program, scanned in turn across a reset', () {
      const cases = <(String, List<String>)>[
        (r'(a|)*b', ['aab', 'b aab', 'aaa']),
        (r'(\d+)\s*(min|m)?', ['5 min 6m 7', '8 m']),
        (r'(?:x(?:a+)?)+y', ['xxaxy', 'xaxa']),
        (r'((a+)+b)*c', ['aabac', 'abc ac']),
        (r'\b\w+\b', ['one two, three']),
      ];
      CheckPatternProgram.generationForTesting = 0x7fffffff - 60;
      for (var round = 0; round < 4; round++) {
        for (final (pattern, texts) in cases) {
          for (final text in texts) {
            expectSame(pattern, text);
          }
        }
      }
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
        // JavaScript without its u flag reads most of these as literals
        // nobody meant (`\z` as `z`, `\u{1F600}` as the text `u{1F600}`); the
        // matcher refuses them instead.
        r'(?<durată>x)',
        r'[\B]',
        r'\z',
        r'\A',
        r'\Z',
        r'\e',
        r'\a',
        r'\x4',
        r'\u{1F600}',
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

  test('a single literal folds as JavaScript does, every BMP unit (F8)', () {
    // Each unit as `\uXXXX` against the unit and its single-unit upper and
    // lower case. A unit the accent fold moves is left out, as the
    // differential tests leave it out: the matcher reads it folded and the
    // oracle as written.
    String hex(int unit) => unit.toRadixString(16).padLeft(4, '0');
    final differ = <String>[];
    for (var unit = 0; unit <= 0xffff; unit++) {
      if (unit >= 0xd800 && unit <= 0xdfff) continue;
      final char = String.fromCharCode(unit);
      final forms = {
        char,
        for (final cased in [char.toUpperCase(), char.toLowerCase()])
          if (cased.length == 1) cased,
      };
      if (forms.any((form) => removeDiacritics(form) != form)) continue;
      final pattern = '\\u${hex(unit)}';
      final js = RegExp(pattern, caseSensitive: false);
      final program = CheckPattern.programOf(pattern)!;
      for (final form in forms) {
        final ours = program.scan(form).matches.isNotEmpty;
        if (ours != js.hasMatch(form)) {
          differ.add('U+${hex(unit)} on U+${hex(form.codeUnitAt(0))}');
        }
      }
    }
    expect(differ, isEmpty);
  });

  group('the seed (AU)', () {
    test('reads every label literally', () {
      final labels = [
        for (var c = 0x21; c < 0x7f; c++) String.fromCharCode(c),
        '–',
        'é',
        'ß',
        '€',
        '°',
        '\u{1F3C3}',
        r'()[]{}*+?.^$|\/()[]{}*+?.^$|\/()[]{}*+?.'.substring(0, 40),
        '\\' * CheckMetrics.labelMaxLength,
        '${'\u{1F3C3}' * 19}ab',
        'a' * CheckMetrics.labelMaxLength,
        'Durată antrenament de dimineață, total!',
      ];
      for (final label in labels) {
        expect(label.length, lessThanOrEqualTo(CheckMetrics.labelMaxLength));
        final seed = CheckPattern.seedFrom(label);
        expect(CheckPattern.problemOf(seed), isNull, reason: label);
        expect(
          seed.length,
          lessThanOrEqualTo(CheckMetrics.patternMaxLength),
          reason: label,
        );
        final text = removeDiacritics('$label: 35');
        final scan = CheckPattern.programOf(seed)!.scan(text);
        expect(scan.matches, isNotEmpty, reason: label);
        final m = scan.matches.first;
        expect(text.substring(m.startOf(1), m.endOf(1)), '35', reason: label);
      }
    });

    test('a blank label seeds nothing; a label is trimmed as label mode', () {
      expect(CheckPattern.seedFrom(''), '');
      expect(CheckPattern.seedFrom(' \t\u{a0}'), '');
      expect(CheckPattern.seedFrom(' km '), CheckPattern.seedFrom('km'));
    });

    test('both forms, the label first; that one alone past the cap', () {
      final program = CheckPattern.programOf(CheckPattern.seedFrom('minutes'))!;
      expect(program.groupCount, 2);
      expect(
        [
          for (final m in program.scan('minutes: 5, 6 minutes').matches)
            (m.startOf(1), m.startOf(2)),
        ],
        [(9, -1), (-1, 12)],
      );
      // Every unit a metacharacter: the escaped label is twice as long, and
      // both forms together would pass the cap.
      final long = CheckPattern.seedFrom('+' * CheckMetrics.labelMaxLength);
      expect(CheckPattern.programOf(long)!.groupCount, 1);
      expect(long, startsWith(r'\+\+'));
    });

    test('a word edge only beside a letter, digit or underscore', () {
      for (final (label, before, after) in [
        ('minutes', true, true),
        ('#sets', false, true),
        ('min.', true, false),
        ('€', false, false),
        ('ăla', true, true),
        ('_x5', true, true),
        ('жим', false, false),
      ]) {
        final seed = CheckPattern.seedFrom(label);
        expect(seed.startsWith(r'\b'), before, reason: label);
        expect(seed.endsWith(r'\b'), after, reason: label);
      }
    });
  });
}

String jsonish(String text) =>
    "'${text.replaceAll('\n', r'\n').replaceAll('\r', r'\r')}'";
