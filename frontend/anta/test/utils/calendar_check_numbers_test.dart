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

    test('the first group that took part and holds a number (AV)', () {
      expect(pattern(r'\d+ (?:a(\d+)|b(\d+))', '3 b7'), 7);
      expect(pattern(r'\d+ (?:a(\d+)|b(\d+))', '3 a5 and 4 b6'), 11);
      expect(pattern(r'(?<unit>km)\s*(\d+)', 'km 12'), 12);
      expect(pattern(r'(km)\s*\d+\s*(\d+)', 'km 5 7'), 7);
      expect(pattern(r'(km)\s*\d+', 'km 5'), 5, reason: 'the whole match');
      expect(pattern(r'(km)\s*(x)?\d+', 'km 5'), 5);
    });

    test('a match with no number is no match', () {
      expect(pattern('km', 'ran 5 km'), isNull);
      expect(pattern(r'(km)|(\d+)', 'km'), isNull);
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

    test('a seed reads what its label reads, every spelling of §4.5 (AU)', () {
      for (final key in ['minutes', 'Durată', 'km', 'reps done', '#sets']) {
        final seed = CheckPattern.seedFrom(key);
        final plain = removeDiacritics(key);
        final accented = key.replaceAll('e', 'é').replaceAll('a', 'ă');
        for (final (text, value) in <(String, num)>[
          ('L: 35', 35),
          ('L 35', 35),
          ('L=35', 35),
          ('L - 35', 35),
          ('L – 35', 35),
          ('35 L', 35),
          ('35L', 35),
          ('L: 1,234,567', 1234567),
          ('1,234,567 L', 1234567),
          ('L: 1.234,5', 1234.5),
          ('1.234,5 L', 1234.5),
          ('L: 10,000.5', 10000.5),
          ('10,000.5 L', 10000.5),
          ('L: 10.000', 10000),
          ('10.000 L', 10000),
          ('L: 35,5', 35.5),
          ('35,5 L', 35.5),
          ('L: 35 L', 35),
          ('L: 20\nL: 15', 35),
          ('a run, L: 20 and 15 L', 35),
        ]) {
          for (final spelled in [key, plain, accented, key.toUpperCase()]) {
            final written = text.replaceAll('L', spelled);
            expect(label(key, written), value, reason: 'label: $written');
            expect(pattern(seed, written), value, reason: 'seed: $written');
          }
        }
      }
    });

    test('where the seed and its label differ, on purpose', () {
      final seed = CheckPattern.seedFrom('minutes');
      // An underscore is a word character to `\b`, not a letter to label
      // mode's lookarounds.
      expect(label('minutes', 'x_minutes: 5'), 5);
      expect(pattern(seed, 'x_minutes: 5'), isNull);
      expect(label('minutes', '5 minutes_x'), 5);
      expect(pattern(seed, '5 minutes_x'), isNull);
      // A letter outside the fold's Latin is a letter to label mode and no
      // word character to `\b`; a label of such letters has no edge at all.
      expect(label('minutes', 'жminutes: 5'), isNull);
      expect(pattern(seed, 'жminutes: 5'), 5);
      expect(label('бег', 'пробег 5'), isNull);
      expect(pattern(CheckPattern.seedFrom('бег'), 'пробег 5'), 5);
      // A label that starts or ends with no word character takes no `\b`
      // there, so a letter may touch it.
      expect(label('#sets', 'a#sets: 5'), isNull);
      expect(pattern(CheckPattern.seedFrom('#sets'), 'a#sets: 5'), 5);
      expect(label('min.', '5 min.x'), isNull);
      expect(pattern(CheckPattern.seedFrom('min.'), '5 min.x'), 5);
      // Two decimal marks before the label: label mode starts the number
      // after the first, the seed's group takes the run and reads its start.
      expect(label('minutes', '1.2.3 minutes'), 2.3);
      expect(pattern(seed, '1.2.3 minutes'), 1.2);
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
      final reading = reader.read('1' * 2000);
      expect(reading.ranOut, isTrue);
      expect(reading.value, isNull);
      expect(reader.read('1' * 20).ranOut, isFalse);
    });

    test('every reading is remembered, running out included (AT)', () {
      CheckNumberReader.resetForTesting();
      const number = CheckNumber(
        mode: CheckNumberMode.pattern,
        key: r'(\d).*x|(\d)',
      );
      final reader = CheckNumberReader.of(number);
      final long = '1' * 2000;
      expect(reader.read(long).ranOut, isTrue);
      expect(reader.read('a 4').value, 4);
      expect(CheckNumberReader.computedForTesting, 2);
      // Another reader of the same number shares the cache, and an equal
      // text built anew finds what the first one left.
      final again = CheckNumberReader(number).read('1' * 2000);
      expect(again.ranOut, isTrue);
      expect(CheckNumberReader(number).valueOf(['a', '4'].join(' ')), 4);
      expect(CheckNumberReader.computedForTesting, 2);
    });

    test('the second pass over a thousand texts reads none of them again', () {
      // The review's pass: 12 s, and 12 s again, when 512 values were kept.
      CheckNumberReader.resetForTesting();
      final reader = CheckNumberReader.of(
        const CheckNumber(
          mode: CheckNumberMode.pattern,
          key: r'(?:[^x]{0,49}y){0,19}x',
        ),
      );
      final texts = [
        for (var i = 0; i < 1000; i++)
          '$i ${'day by day you say yes, ' * 13}'.substring(0, 300),
      ];
      // Read as the preview reads, past the limit that would stop a check.
      for (final text in texts) {
        expect(reader.read(text, always: true).ranOut, isTrue);
      }
      expect(CheckNumberReader.computedForTesting, 1000);
      for (final text in texts) {
        expect(reader.read(text, always: true).ranOut, isTrue);
      }
      expect(CheckNumberReader.computedForTesting, 1000);
    });

    test('a text past the cut is kept under itself, never a copy', () {
      CheckNumberReader.resetForTesting();
      final reader = CheckNumberReader(const CheckNumber(key: 'minutes'));
      final long = 'minutes: 5 ${'x' * CheckMetrics.scanMaxChars} minutes: 7';
      for (var i = 0; i < 3; i++) {
        expect(reader.valueOf(long), 5);
      }
      expect(CheckNumberReader.computedForTesting, 1);
      // Its first 2,000 characters read the same, as an entry of their own.
      final cut = long.substring(0, CheckMetrics.scanMaxChars);
      expect(reader.valueOf(cut), 5);
      expect(CheckNumberReader.computedForTesting, 2);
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

  group('a pattern spent for the session (AW)', () {
    const key = r'(\d).*x|(\d)';
    const number = CheckNumber(mode: CheckNumberMode.pattern, key: key);
    const limit = CheckMetrics.patternRanOutLimit;

    /// The [i]th of distinct texts the pattern runs out on.
    String dear(int i) => '${'1' * 1000}$i';

    /// Runs [reader] out on [count] distinct texts from the [from]th, read
    /// as a check reads them: a probe counts nothing (AY).
    void spend(CheckNumberReader reader, int count, {int from = 0}) {
      for (var i = from; i < from + count; i++) {
        expect(reader.read(dear(i)).ranOut, isTrue);
      }
    }

    setUp(CheckNumberReader.resetForTesting);

    test('the limit-th distinct text spends it, the revision moves once', () {
      final reader = CheckNumberReader(number);
      final revision = CheckNumberReader.spentRevision;
      spend(reader, limit - 1);
      expect(reader.read(dear(0)).ranOut, isTrue, reason: 'cached');
      expect(CheckNumberReader.computedForTesting, limit - 1);
      expect(reader.problem, isNull);
      expect(CheckNumberReader.spentRevision, revision);
      spend(reader, 1, from: limit - 1);
      expect(reader.problem, CheckPatternProblem.ranOut);
      expect(CheckNumberReader.spentRevision, revision + 1);
      spend(reader, 1, from: limit);
      expect(CheckNumberReader.spentRevision, revision + 1);
      expect(CheckPattern.problemOf(key), isNull, reason: 'its shape is fine');
    });

    test('spent, it answers what it read and scans nothing else', () {
      final reader = CheckNumberReader(number);
      expect(reader.valueOf('a 4'), 4);
      spend(reader, limit);
      final computed = CheckNumberReader.computedForTesting;
      expect(reader.read('b 7').ranOut, isTrue);
      expect(reader.valueOf('a 4'), 4, reason: 'read before it was spent');
      expect(CheckNumberReader.computedForTesting, computed);
      // The preview still reads, and remembers what it read.
      expect(reader.read('b 7', always: true).value, 7);
      expect(CheckNumberReader.computedForTesting, computed + 1);
    });

    test('forgiven, it is judged again; what it did not read was not kept', () {
      final reader = CheckNumberReader(number);
      spend(reader, limit);
      expect(reader.read('c 9').ranOut, isTrue);
      final revision = CheckNumberReader.spentRevision;
      reader.forgive();
      expect(reader.problem, isNull);
      expect(CheckNumberReader.spentRevision, revision + 1);
      final computed = CheckNumberReader.computedForTesting;
      expect(reader.valueOf('c 9'), 9);
      expect(CheckNumberReader.computedForTesting, computed + 1);
    });

    test('forgiven, the texts it still runs out on count again as they are '
        'read, and none is scanned again', () {
      final reader = CheckNumberReader(number);
      spend(reader, limit);
      reader.forgive();
      final revision = CheckNumberReader.spentRevision;
      final computed = CheckNumberReader.computedForTesting;
      for (var i = 0; i < limit - 1; i++) {
        expect(reader.read(dear(i)).ranOut, isTrue);
      }
      expect(reader.problem, isNull);
      expect(CheckNumberReader.spentRevision, revision);
      expect(reader.read(dear(limit - 1)).ranOut, isTrue);
      expect(reader.problem, CheckPatternProblem.ranOut);
      expect(CheckNumberReader.spentRevision, revision + 1);
      expect(CheckNumberReader.computedForTesting, computed);
    });

    test('one text counts once, however often it is read', () {
      final reader = CheckNumberReader(number);
      for (var i = 0; i < limit * 2; i++) {
        expect(reader.read(dear(0)).ranOut, isTrue);
      }
      expect(reader.problem, isNull);
      expect(CheckNumberReader.computedForTesting, 1);
    });

    test('forgiving a pattern with counted texts moves the revision, though '
        'it was not spent; with none it moves nothing (AY)', () {
      final reader = CheckNumberReader(number);
      final revision = CheckNumberReader.spentRevision;
      reader.forgive();
      expect(CheckNumberReader.spentRevision, revision, reason: 'none');
      spend(reader, limit - 1);
      expect(CheckNumberReader.spentRevision, revision);
      reader.forgive();
      expect(CheckNumberReader.spentRevision, revision + 1);
      // Its count starts over.
      spend(reader, 1, from: limit - 1);
      expect(reader.problem, isNull);
    });

    test('every reader of the pattern shares its count; no other does', () {
      final total = CheckNumberReader(number);
      final average = CheckNumberReader(
        const CheckNumber(
          mode: CheckNumberMode.pattern,
          key: key,
          use: CheckNumberUse.average,
        ),
      );
      spend(total, limit ~/ 2);
      spend(average, limit - limit ~/ 2, from: limit);
      expect(total.problem, CheckPatternProblem.ranOut);
      expect(average.problem, CheckPatternProblem.ranOut);
      final other = CheckNumberReader(
        const CheckNumber(mode: CheckNumberMode.pattern, key: r'(\d+)'),
      );
      expect(other.problem, isNull);
      expect(other.valueOf('a 3'), 3);
      // A label spelled like the spent pattern is a label, never spent.
      final label = CheckNumberReader(const CheckNumber(key: key));
      expect(label.problem, isNull);
      expect(label.valueOf('$key: 6'), 6);
    });
  });

  group('the count is exact (AY)', () {
    const key = r'(\d).*x|(\d)';
    const number = CheckNumber(mode: CheckNumberMode.pattern, key: key);
    const limit = CheckMetrics.patternRanOutLimit;
    const bound = CheckMetrics.maxChecks * CheckMetrics.maxRules;

    String dear(int i) => '${'1' * 1000}$i';

    /// Another pattern that runs out on the same texts.
    CheckNumberReader other(int i) => CheckNumberReader(
      CheckNumber(mode: CheckNumberMode.pattern, key: '$key|q$i'),
    );

    setUp(CheckNumberReader.resetForTesting);

    test('a pattern the count pushes out moves the revision, and its texts, '
        'remembered, spend it again', () {
      final reader = CheckNumberReader(number);
      for (var i = 0; i < limit; i++) {
        expect(reader.read(dear(i)).ranOut, isTrue);
      }
      expect(reader.problem, CheckPatternProblem.ranOut);
      final revision = CheckNumberReader.spentRevision;
      for (var i = 0; i < bound; i++) {
        expect(other(i).read(dear(0)).ranOut, isTrue);
      }
      expect(CheckNumberReader.spentRevision, greaterThan(revision));
      expect(reader.problem, isNull, reason: 'pushed out');
      final computed = CheckNumberReader.computedForTesting;
      for (var i = 0; i < limit; i++) {
        expect(reader.read(dear(i)).ranOut, isTrue);
      }
      expect(reader.problem, CheckPatternProblem.ranOut);
      expect(CheckNumberReader.computedForTesting, computed);
      // With the count full, a probe of one more pattern pushes none out.
      final full = CheckNumberReader.spentRevision;
      expect(other(bound).read(dear(0), always: true).ranOut, isTrue);
      expect(CheckNumberReader.spentRevision, full);
      expect(reader.problem, CheckPatternProblem.ranOut);
    });

    test('a probe counts no text, scanned or remembered', () {
      final reader = CheckNumberReader(number);
      final revision = CheckNumberReader.spentRevision;
      for (var i = 0; i < 20; i++) {
        expect(reader.read(dear(i), always: true).ranOut, isTrue);
      }
      for (var i = 0; i < 20; i++) {
        expect(reader.read(dear(i), always: true).ranOut, isTrue);
      }
      expect(reader.problem, isNull);
      expect(CheckNumberReader.spentRevision, revision);
      final computed = CheckNumberReader.computedForTesting;
      for (var i = 0; i < 20; i++) {
        expect(reader.read(dear(i)).ranOut, isTrue);
      }
      expect(reader.problem, CheckPatternProblem.ranOut);
      expect(CheckNumberReader.computedForTesting, computed);
    });

    test('a text counts by what was scanned of it', () {
      final reader = CheckNumberReader(number);
      final head = '1' * CheckMetrics.scanMaxChars;
      for (var pass = 0; pass < 2; pass++) {
        for (var i = 0; i < limit; i++) {
          expect(reader.read('$head$i').ranOut, isTrue);
        }
      }
      expect(CheckNumberReader.computedForTesting, limit);
      expect(reader.problem, isNull, reason: 'one text, as scanned');
    });
  });

  group('a read in slices (AZ)', () {
    const number = CheckNumber(
      mode: CheckNumberMode.pattern,
      key: r'(\d+)\s*min',
    );

    /// [count] distinct texts, the [i]th worth i + 1.
    List<String> textsOf(int count, {String tag = 'day'}) => [
      for (var i = 0; i < count; i++) '$tag $i: ${i + 1} min',
    ];

    List<num?> valuesOf(CheckNumberReader reader, List<String?> texts) => [
      for (final text in texts) reader.valueOf(text),
    ];

    setUp(CheckNumberReader.resetForTesting);
    tearDown(CheckNumberReader.resetForTesting);

    test('a slice that is over scans one new text; N texts take N slices', () {
      final reader = CheckNumberReader.of(number);
      final texts = textsOf(5);
      for (var n = 1; n <= texts.length; n++) {
        final aside = CheckNumberReader.putAside;
        final slice = CheckNumberReader.slice(
          () => true,
          () => valuesOf(reader, texts),
        );
        expect(CheckNumberReader.computedForTesting, n);
        expect(slice.complete, n == texts.length, reason: 'slice $n');
        expect(CheckNumberReader.putAside, aside + texts.length - n);
        expect(slice.reads, texts.length, reason: 'the size of the read');
        if (slice.complete) expect(slice.value, [1, 2, 3, 4, 5]);
      }
    });

    test('a text left unread is not remembered and says so', () {
      final reader = CheckNumberReader.of(number);
      late CheckReading left;
      final slice = CheckNumberReader.slice(() => true, () {
        expect(reader.read('a 1 min').value, 1);
        left = reader.read('b 2 min');
        // A probe obeys the slice too.
        expect(reader.read('c 3 min', always: true), same(CheckReading.unread));
      });
      expect(slice.complete, isFalse);
      expect(left, same(CheckReading.unread));
      expect(left.leftUnread, isTrue);
      expect(left.value, isNull);
      expect(left.ranOut, isFalse);
      expect(CheckReading.none.leftUnread, isFalse);
      expect(CheckReading.outOfBudget.leftUnread, isFalse);
      final computed = CheckNumberReader.computedForTesting;
      expect(reader.valueOf('b 2 min'), 2);
      expect(CheckNumberReader.computedForTesting, computed + 1);
    });

    test('remembered texts are answered in a slice that is over', () {
      final reader = CheckNumberReader.of(number);
      expect(valuesOf(reader, ['a 1 min', 'b 2 min']), [1, 2]);
      final slice = CheckNumberReader.slice(
        () => true,
        () => valuesOf(reader, ['c 3 min', 'a 1 min', 'b 2 min', 'd 4 min']),
      );
      expect(slice.value, [3, 1, 2, null]);
      expect(slice.complete, isFalse);
      expect(slice.reads, 4);
    });

    test('a slice that is never over reads everything', () {
      final reader = CheckNumberReader.of(number);
      final texts = textsOf(40);
      final slice = CheckNumberReader.slice(
        () => false,
        () => valuesOf(reader, [...texts, '', null]),
      );
      expect(slice.complete, isTrue);
      expect(slice.value.take(texts.length), [for (var i = 1; i <= 40; i++) i]);
      expect(slice.reads, texts.length, reason: 'no text asks nothing');
      expect(CheckNumberReader.computedForTesting, texts.length);
    });

    test('a read that throws leaves no slice behind', () {
      final reader = CheckNumberReader.of(number);
      expect(
        () => CheckNumberReader.slice(() => true, () {
          reader.read('a 1 min');
          throw StateError('the read failed');
        }),
        throwsStateError,
      );
      expect(
        () => CheckNumberReader.slice(
          () => true,
          () => CheckNumberReader.slice(() => true, () => 0),
        ),
        throwsA(isA<AssertionError>()),
        reason: 'a slice inside a slice',
      );
      final aside = CheckNumberReader.putAside;
      expect(valuesOf(reader, textsOf(3, tag: 'after')), [1, 2, 3]);
      expect(CheckNumberReader.putAside, aside);
    });

    test('a spent pattern\'s refusals leave the slice complete', () {
      final reader = CheckNumberReader.of(
        const CheckNumber(mode: CheckNumberMode.pattern, key: r'(\d).*x|(\d)'),
      );
      for (var i = 0; i < CheckMetrics.patternRanOutLimit; i++) {
        expect(reader.read('${'1' * 1000}$i').ranOut, isTrue);
      }
      expect(reader.problem, CheckPatternProblem.ranOut);
      final aside = CheckNumberReader.putAside;
      final slice = CheckNumberReader.slice(
        () => true,
        () => [reader.read('a 1'), reader.read('b 2')],
      );
      expect(slice.value, everyElement(same(CheckReading.outOfBudget)));
      expect(slice.complete, isTrue);
      expect(CheckNumberReader.putAside, aside);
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
