import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/utils/calendar_check_numbers.dart';

/// A number in the text is the owner's own log: every spelling he writes
/// must read the same, and a pattern must never hang the phone.
void main() {
  num? label(String key, String text) =>
      CheckNumberReader(CheckNumber(key: key)).valueOf(text);
  num? pattern(String key, String text) => CheckNumberReader(
    CheckNumber(mode: CheckNumberMode.pattern, key: key),
  ).valueOf(text);

  group('label mode', () {
    test('every common spelling reads 35', () {
      for (final text in [
        'minutes: 35',
        'minutes 35',
        'minutes=35',
        'minutes - 35',
        'Minutes – 35',
        '35 minutes',
        'ran 35minutes today',
      ]) {
        expect(label('minutes', text), 35, reason: text);
      }
      expect(label('min', 'a quick 35min run'), 35);
    });

    test('the decimal mark and the thousands rule', () {
      expect(label('minutes', 'minutes: 35,5'), 35.5);
      expect(label('minutes', 'minutes: 35.5'), 35.5);
      expect(label('steps', 'steps: 10,000'), 10000);
      expect(label('steps', 'steps: 10.000'), 10000);
      expect(label('steps', 'steps: 1.234,5'), 1234.5);
      expect(label('kg', 'weight -3 kg'), 3, reason: 'numbers have no sign');
    });

    test('a label inside a longer word is no match', () {
      expect(label('minutes', 'subminutes: 35'), isNull);
      expect(label('minutes', '35 minutesx'), isNull);
      expect(label('minutes', 'nothing here'), isNull);
    });

    test('two matches add up; one label on both sides is one match', () {
      expect(label('minutes', 'minutes: 20\nwarm-up minutes: 15'), 35);
      expect(label('minutes', 'minutes: 35 minutes'), 35);
    });

    test('the label and the text are folded alike', () {
      expect(label('Durată', 'durata: 40'), 40);
      expect(label('durata', 'Durată: 40'), 40);
    });

    test('an empty label reads nothing and says so', () {
      final reader = CheckNumberReader(const CheckNumber(key: '  '));
      expect(reader.problem, CheckPatternProblem.empty);
      expect(reader.valueOf('minutes: 3'), isNull);
    });
  });

  group('pattern mode', () {
    test('the first capture group that took part, else the whole match', () {
      expect(pattern(r'(\d+)\s*min', 'ran 5 km in 30 min'), 30);
      expect(pattern(r'\d+\s*km', 'ran 5 km in 30 min'), 5);
      expect(pattern(r'(x)?\d+\s*km', 'ran 5 km'), 5);
      expect(
        pattern(r'minutes:\s*(\d+(?:[.,]\d+)?)', 'Minutes: 12,5\nminutes: 3'),
        15.5,
      );
    });

    test('a match with no number is no match', () {
      expect(pattern('km', 'ran 5 km'), isNull);
    });

    test('a refused pattern reads nothing and says so', () {
      final reader = CheckNumberReader(
        const CheckNumber(mode: CheckNumberMode.pattern, key: '(a+)+'),
      );
      expect(reader.problem, CheckPatternProblem.tooSlow);
      expect(reader.valueOf('aaa 3'), isNull);
    });
  });

  test('only the first scanMaxChars characters are read', () {
    final pad = 'x' * (CheckMetrics.scanMaxChars - 12);
    expect(label('minutes', '$pad minutes: 5'), 5);
    expect(
      label('minutes', '${'x' * CheckMetrics.scanMaxChars}minutes: 5'),
      isNull,
    );
  });

  test('a text with nothing, or no text, has no value', () {
    expect(label('minutes', ''), isNull);
    expect(
      CheckNumberReader.of(const CheckNumber(key: 'm')).valueOf(null),
      isNull,
    );
  });

  group('the guard', () {
    test('refuses the forms that backtrack', () {
      expect(CheckPattern.problemOf(''), CheckPatternProblem.empty);
      expect(CheckPattern.problemOf('(a+)+'), CheckPatternProblem.tooSlow);
      expect(CheckPattern.problemOf('(a|ab)*'), CheckPatternProblem.tooSlow);
      expect(CheckPattern.problemOf(r'(a)\1'), CheckPatternProblem.tooSlow);
      expect(
        CheckPattern.problemOf(r'((a)*b){2,}'),
        CheckPatternProblem.tooSlow,
      );
      expect(CheckPattern.problemOf('a+b+c*d+'), CheckPatternProblem.tooSlow);
      expect(CheckPattern.problemOf('a' * 201), CheckPatternProblem.tooLong);
      expect(CheckPattern.problemOf('(a'), CheckPatternProblem.invalid);
    });

    test('accepts the ordinary ones', () {
      for (final ok in [
        r'(\d+)\s*min',
        r'minutes:\s*(\d+(?:[.,]\d+)?)',
        r'[a-z]+\d*',
        r'[(+*]+\d',
        r'(ab){2}\d+',
        r'(\d+)?km',
        'a' * 200,
      ]) {
        expect(CheckPattern.problemOf(ok), isNull, reason: ok);
      }
    });
  });

  group('the grammar', () {
    test('parses one match', () {
      expect(CheckNumbers.parse('35'), 35);
      expect(CheckNumbers.parse('1.234.567'), 1234567);
      expect(CheckNumbers.parse('1.2345'), 1.2345);
      expect(CheckNumbers.firstIn('x 7,25 y 3'), 7.25);
      expect(CheckNumbers.firstIn('none'), isNull);
    });
  });
}
