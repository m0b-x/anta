import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/services/folder_search_service.dart';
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

    test('the lowest-numbered group that took part in that match', () {
      expect(pattern(r'\d+ (?:a(\d+)|b(\d+))', '3 b7'), 7);
      expect(pattern(r'\d+ (?:a(\d+)|b(\d+))', '3 a5 and 4 b6'), 11);
      expect(pattern(r'(km)\s*\d+', 'km 5'), isNull);
    });

    test('a match with no number is no match', () {
      expect(pattern('km', 'ran 5 km'), isNull);
    });

    test('accents fold as they do for a label, either way round (AL)', () {
      for (final (key, text) in [
        ('Durată', 'durata: 35'),
        ('durata', 'Durată: 35'),
        ('DURATĂ', 'durata: 35'),
        ('DURATA', 'durată: 35'),
        ('Länge', 'lange 35'),
        ('lange', 'LÄNGE 35'),
        ('distanță', 'distanţă: 35'),
        ('distanţă', 'distanta: 35'),
        ('Größe', 'grosse: 35'),
      ]) {
        expect(pattern(CheckPattern.seedFrom(key), text), 35, reason: key);
      }
      expect(pattern(r'durată:\s*(\d+,\d+)', 'Durata: 12,5'), 12.5);
    });

    test('a seed reads what its label reads, every spelling (AL)', () {
      for (final key in [
        'Durată',
        'distanță',
        'distanţă',
        'Înălțime',
        'Greutate în kg',
        'Länge',
        'Größe',
        'Übungsdauer',
      ]) {
        final plain = removeDiacritics(key);
        for (final spelled in [
          key,
          plain,
          key.toUpperCase(),
          key.toLowerCase(),
          plain.toUpperCase(),
        ]) {
          for (final text in ['$spelled: 35', '$spelled 35', '$spelled=35']) {
            expect(label(key, text), 35, reason: 'label: $text');
            expect(
              pattern(CheckPattern.seedFrom(key), text),
              35,
              reason: 'seed: $text',
            );
          }
        }
      }
    });

    test('a refused pattern reads nothing and says so', () {
      for (final (key, problem) in [
        ('a{101}', CheckPatternProblem.tooSlow),
        ('(?=a)', CheckPatternProblem.invalid),
        ('', CheckPatternProblem.empty),
      ]) {
        final reader = CheckNumberReader(
          CheckNumber(mode: CheckNumberMode.pattern, key: key),
        );
        expect(reader.problem, problem, reason: key);
        expect(reader.valueOf('aaa 3'), isNull, reason: key);
      }
    });

    test('a pattern that once took minutes reads at once', () {
      expect(pattern('(a+)+b', '${'a' * 1990} 3'), isNull);
      expect(pattern(r'(\d+\s?)+kg', '5 kg'), 5);
    });

    test('a text past the step budget has no value, never a part', () {
      // Each `1` is a match of the second branch, but only after the first
      // has run to the end of the text: quadratic on a long run.
      const key = r'(\d).*x|(\d)';
      expect(pattern(key, '1' * 20), 20);
      final reader = CheckNumberReader(
        const CheckNumber(mode: CheckNumberMode.pattern, key: key),
      );
      expect(reader.valueOf('1' * 2000), isNull);
      expect(reader.valueOf('1' * 2000), isNull, reason: 'remembered alike');
    });

    test('only the first scanMaxChars characters are read', () {
      final pad = 'x' * (CheckMetrics.scanMaxChars - 1);
      expect(pattern(r'\d', '${pad}5'), 5);
      expect(pattern(r'\d', '${pad}x5'), isNull);
    });

    test('one reader per number, one program per pattern', () {
      const number = CheckNumber(mode: CheckNumberMode.pattern, key: r'(\d+)');
      expect(
        identical(CheckNumberReader.of(number), CheckNumberReader.of(number)),
        isTrue,
      );
      expect(
        identical(
          CheckPattern.programOf(r'(\d+)'),
          CheckPattern.programOf(r'(\d+)'),
        ),
        isTrue,
      );
      expect(CheckNumberReader.of(number).valueOf('a 4 b 5'), 9);
      expect(CheckNumberReader(number).valueOf('a 4 b 5'), 9);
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
    test('refuses what cannot be read or costs too much', () {
      expect(CheckPattern.problemOf(''), CheckPatternProblem.empty);
      expect(CheckPattern.problemOf(r'(a)\1'), CheckPatternProblem.invalid);
      expect(CheckPattern.problemOf('a' * 201), CheckPatternProblem.tooLong);
      expect(CheckPattern.problemOf('(a'), CheckPatternProblem.invalid);
      expect(CheckPattern.problemOf('a{101}'), CheckPatternProblem.tooSlow);
    });

    test('accepts the ordinary ones, and the repeats it once refused', () {
      for (final ok in [
        r'(\d+)\s*min',
        r'minutes:\s*(\d+(?:[.,]\d+)?)',
        r'[a-z]+\d*',
        r'[(+*]+\d',
        r'(ab){2}\d+',
        r'(\d+)?km',
        'a' * 200,
        '(a+)+',
        '(a|ab)*',
        r'((a)*b){2,}',
        'a+b+c*d+',
      ]) {
        expect(CheckPattern.problemOf(ok), isNull, reason: ok);
      }
    });
  });

  group('label mode stays linear', () {
    test('every printable label builds a reader', () {
      for (var c = 0x21; c < 0x7f; c++) {
        final key = 'a${String.fromCharCode(c)}b';
        final reader = CheckNumberReader(CheckNumber(key: key));
        expect(reader.problem, isNull, reason: key);
        expect(reader.valueOf('$key: 4'), 4, reason: key);
      }
    });

    test('its worst texts read in well under a second', () {
      final worst = [
        '1' * 2000,
        '1${'.234' * 499}',
        'minutes${' ' * 1993}',
        'minutes${' ' * 1000}:${' ' * 992}',
        ('minutes' * 286).substring(0, 2000),
        ('minutes ' * 250),
      ];
      final watch = Stopwatch()..start();
      for (final text in worst) {
        expect(label('minutes', text), isNull);
      }
      // A catastrophe-only ceiling: a quadratic form took a tenth of a
      // second on a desktop; a backtracking blow-up takes minutes.
      expect(watch.elapsed, lessThan(const Duration(seconds: 3)));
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
