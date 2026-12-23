import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/chart_note_readings.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/calendar_check_pattern.dart';
import 'package:anta/utils/note_chart_date_format.dart';
import 'package:anta/utils/note_chart_reader.dart';

/// Reading a note is the whole of a chart: it may never invent a point, never
/// write into the note, and never spend the Checks page's caches.
void main() {
  int dayOf(int year, int month, int day) =>
      chartDayOfDate(DateTime.utc(year, month, day));

  List<NoteChartSeriesRead> readAll(
    String text,
    List<ChartSeries> series, {
    String? format,
  }) => NoteChartReader.readOnce(
    noteId: 'note-1',
    text: text,
    series: series,
    format: format == null ? null : NoteChartDateFormat.compile(format).format!,
  );

  NoteChartSeriesRead readOne(
    String text,
    ChartSeries series, {
    String? format,
  }) => readAll(text, [series], format: format).single;

  ChartSeries labelled(String key) => ChartSeries(key: key);

  ChartSeries patterned(String key) =>
      ChartSeries(mode: ChartSeriesMode.pattern, key: key);

  List<double> valuesOf(NoteChartSeriesRead read) => [
    for (final reading in read.readings.readings) reading.value,
  ];

  List<int> daysOf(NoteChartSeriesRead read) => [
    for (final reading in read.readings.readings) reading.day,
  ];

  /// The values one dated line gives for [key], the date stripped out of the
  /// answer.
  List<double> onLine(String line, {String key = 'kg'}) =>
      valuesOf(readOne('13.12.2026 $line', labelled(key)));

  group('label mode', () {
    test("§4.4's pinned readings", () {
      expect(onLine(':92.500kg'), [92500], reason: 'the grouping rule (U)');
      expect(onLine('bench 3x10 kg 60'), [10]);
      expect(onLine('.5kg'), [0.5], reason: 'DY: a leading full stop');
      expect(onLine('kg 1,2,3'), [1.2]);
      expect(onLine('80kg x 5, 85kg x 3'), [
        80,
        85,
      ], reason: 'K: each is a value');
      expect(onLine('~~93.5kg~~ 92.5kg'), [92.5]);
      expect(onLine('`93.5kg` 92.5kg'), [92.5]);
      expect(onLine('%%93.5kg%% 92.5kg'), [92.5]);
      expect(onLine('92.5 kg'), [92.5]);
      expect(onLine('kg: 92.5'), [92.5]);
    });

    test('a second date on the line lends no digits and no day, and what '
        'follows it is left out (§11, BV)', () {
      final read = readOne(
        '- [x] 13.12.2026 92.5kg (06.12.2026: 93.1kg)',
        labelled('kg'),
      );
      expect(
        valuesOf(read),
        [92.5],
        reason:
            "a value after the second date is that day's, and one line never "
            "feeds two days; the second date's digits are never a value",
      );
      expect(daysOf(read), [dayOf(2026, 12, 13)]);
    });

    test('a value before the second date still counts, every one of them '
        '(§11, BV)', () {
      final read = readOne(
        '13.12.2026 80kg x 5, 85kg x 3 — since 06.12.2026 kg 93.1, 94kg',
        labelled('kg'),
      );
      expect(valuesOf(read), [80, 85]);
      expect(
        valuesOf(readOne('13.12.2026 kg 06.12.2026 93.1', labelled('kg'))),
        isEmpty,
        reason: 'the value, not its label, is what starts after the date',
      );
    });

    test('a year is never a weight', () {
      for (final line in [
        '13.12.2026 kg',
        '2026-12-13 kg',
        '13 December 2026 kg',
        'December 13, 2026 kg',
      ]) {
        expect(valuesOf(readOne(line, labelled('kg'))), isEmpty, reason: line);
      }
    });

    test('the task box is ignored (C)', () {
      final read = readOne('''
- [ ] 13.12.2026 :92.5kg
- [x] 14.12.2026 :92.0kg
- [-] 15.12.2026 :91.5kg''', labelled('kg'));
      expect(valuesOf(read), [92.5, 92.0, 91.5]);
      expect(daysOf(read), [
        dayOf(2026, 12, 13),
        dayOf(2026, 12, 14),
        dayOf(2026, 12, 15),
      ]);
    });

    test('each reading carries the line it was read from', () {
      final read = readOne('''
## 13.12.2026

- [x] 92.5kg''', labelled('kg'));
      expect(read.readings.readings, [
        (day: dayOf(2026, 12, 13), value: 92.5, line: 2),
      ]);
      expect(read.readings.noteId, 'note-1');
    });

    test('a line with a value but no date is counted, never drawn', () {
      final read = readOne('''
92.5kg
80kg x 5, 85kg x 3
nothing here''', labelled('kg'));
      expect(read.readings.readings, isEmpty);
      expect(
        read.linesWithoutDate,
        2,
        reason: 'a line counts once however many values it held',
      );
    });

    test('a number too long to be finite is no value, in either mode', () {
      final huge = '9' * 400;
      final text =
          '''
13.12.2026 ${huge}kg
14.12.2026 92.5kg
${huge}kg''';
      for (final series in [labelled('kg'), patterned(r'(\d+[.,]?\d*)kg')]) {
        final read = readOne(text, series);
        expect(read.readings.readings, [
          (day: dayOf(2026, 12, 14), value: 92.5, line: 1),
        ], reason: series.mode.name);
        expect(
          read.linesWithoutDate,
          0,
          reason: 'a line whose only number is no value has none to miss',
        );
      }
    });

    test('a number from 10^15 up is no value; one just under it is', () {
      const text = '''
13.12.2026 1000000000000000kg
14.12.2026 999999999999999kg
1000000000000000kg''';
      for (final series in [labelled('kg'), patterned(r'(\d+[.,]?\d*)kg')]) {
        final read = readOne(text, series);
        expect(read.readings.readings, [
          (day: dayOf(2026, 12, 14), value: 999999999999999.0, line: 1),
        ], reason: series.mode.name);
        expect(read.linesWithoutDate, 0, reason: series.mode.name);
      }
    });

    test('an empty key reads nothing and says so', () {
      final read = readOne('13.12.2026 :92.5kg', labelled('  '));
      expect(read.readings.readings, isEmpty);
      expect(read.problem, CheckPatternProblem.empty);
    });

    test('"Any date" reads day first, a chart\'s format reads only itself '
        '(§11, BR and BS)', () {
      for (final line in ['03/04/2026 :92.5kg', '03-04-2026 :92.5kg']) {
        expect(daysOf(readOne(line, labelled('kg'))), [
          dayOf(2026, 4, 3),
        ], reason: line);
      }
      expect(
        daysOf(
          readOne('03/04/2026 :92.5kg', labelled('kg'), format: 'MM/dd/yyyy'),
        ),
        [dayOf(2026, 3, 4)],
      );
      final dashed = readOne(
        '03-04-2026 :92.5kg',
        labelled('kg'),
        format: 'MM/dd/yyyy',
      );
      expect(dashed.readings.readings, isEmpty);
      expect(
        dashed.linesWithoutDate,
        1,
        reason: 'a date not written in the format leaves the line undated',
      );
    });

    test('a two-digit year dates a line where it opens it (§11, BU)', () {
      expect(valuesOf(readOne('13.12.26 92.5kg', labelled('kg'))), [92.5]);
      expect(daysOf(readOne('- 13/12/26 92.5kg', labelled('kg'))), [
        dayOf(2026, 12, 13),
      ]);
      final sets = readOne('''
## 13.12.2026
curls 3/12/20 kg 20''', labelled('kg'));
      expect(daysOf(sets), [dayOf(2026, 12, 13)]);
      expect(valuesOf(sets), [20]);
      final midLine = readOne('weight 13.12.26 92.5kg', labelled('kg'));
      expect(midLine.readings.readings, isEmpty);
      expect(midLine.linesWithoutDate, 1);
      expect(
        daysOf(
          readOne('weight 13.12.26 92.5kg', labelled('kg'), format: 'dd.MM.yy'),
        ),
        [dayOf(2026, 12, 13)],
      );
    });

    test('a label is matched case- and accent-insensitively', () {
      expect(valuesOf(readOne('13.12.2026 :92.5KG', labelled('kg'))), [92.5]);
      expect(valuesOf(readOne('13.12.2026 :92.5kg', labelled('KG'))), [92.5]);
      expect(valuesOf(readOne('13.12.2026 Durată: 45', labelled('durata'))), [
        45,
      ]);
      expect(valuesOf(readOne('13.12.2026 Maßband: 92.5kg', labelled('kg'))), [
        92.5,
      ], reason: 'the label is found on the folded line, which `ß` lengthens');
    });

    test('a key that is a regular expression reads as plain text', () {
      expect(valuesOf(readOne('13.12.2026 :92.5+', labelled('+'))), [92.5]);
      expect(valuesOf(readOne('13.12.2026 (: 92.5', labelled('('))), [92.5]);
      expect(valuesOf(readOne('13.12.2026 x2: 92.5', labelled('x2'))), [92.5]);
      // `RegExp.escape` escapes every metacharacter and Dart accepts even a
      // lone surrogate, so no key makes `CheckNumbers.labelExpression`
      // answer null: its `invalid` branch is the guard the checks already
      // carried, not a reachable reading.
      expect(CheckNumbers.labelExpression('\uD800'), isNotNull);
    });
  });

  group('a sign and a leading full stop (DX, DY)', () {
    void reads(Map<String, List<double>> lines, {String key = 'kg'}) {
      lines.forEach((line, values) {
        expect(onLine(line, key: key), values, reason: line);
      });
    }

    test('a minus that opens is the sign of the number it is glued to', () {
      reads({
        '-5kg': [-5],
        '-5 kg': [-5],
        '−5kg': [-5],
        'kg -5': [-5],
        'kg −5': [-5],
        'kg: -5': [-5],
        'kg: −5': [-5],
        'kg:-5': [-5],
        'kg = -5': [-5],
        'kg=-5': [-5],
        '(-5kg)': [-5],
        '[-5kg]': [-5],
        '{-5kg}': [-5],
        '| -5 kg |': [-5],
        '|-5kg|': [-5],
        '**-5kg**': [-5],
        '_-5kg_': [-5],
        '(**-5kg**)': [-5],
        '> -5kg': [-5],
        '- [x] -5kg': [-5],
        '-.5kg': [-0.5],
        '-0.5 kg': [-0.5],
        '-0,5 kg': [-0.5],
        'kg -.5': [-0.5],
        'kg: -.5': [-0.5],
        '-92.500kg': [-92500],
        '-80kg x 5, 85kg x 3': [-80, 85],
        '- -5kg': [-5],
        'temp -5kg': [-5],
        'bench -80kg x 5': [-80],
        '| 80 | -85kg |': [-85],
      });
      expect(
        valuesOf(readOne('## 13.12.2026\n-5kg\n**-6kg**', labelled('kg'))),
        [-5, -6],
        reason: 'the start of a line opens',
      );
    });

    test('a full stop that opens begins a number, which is all decimals', () {
      reads({
        '.5kg': [0.5],
        'kg .5': [0.5],
        'kg: .5': [0.5],
        'kg:.5': [0.5],
        '(.5kg)': [0.5],
        '**.5kg**': [0.5],
        '.500kg': [0.5],
        '.05 kg': [0.05],
        'good session .80kg': [0.8],
      });
    });

    test('a number to the left makes a minus a separator and a full stop '
        'punctuation', () {
      reads({
        '80 -85kg': [85],
        '80kg -85kg': [80, 85],
        '80kg  -85kg': [80, 85],
        '80kg **-85kg**': [80, 85],
        'bench: 80kg -85kg -90kg': [80, 85, 90],
        '3x5 -80kg': [80],
        '07:30 -80kg': [80],
        '80kg:-85kg': [80, 85],
        'set 1:-80kg': [80],
        '3:-2kg': [2],
        '80==-85kg==': [85],
        '92 .5kg': [5],
        '5=.5kg': [5],
        '80 -.5kg': [5],
        '3 *-5kg': [5],
        '1. -5kg': [5],
        '1) -5kg': [5],
      });
      reads({
        '20% -30%': [20, 30],
      }, key: '%');
    });

    test('the look to the left ends at one word: a second value on a line '
        'keeps its sign, at the cost of a range whose unit stands apart', () {
      reads({
        'weight 80 kg change -0.5 kg': [80, -0.5],
        '80 kg -85 kg': [80, -85],
      });
    });

    test("a bracket, a table's bar, a list's comma or semicolon and a "
        "caption's colon start anew", () {
      reads({
        'week 3: -0.8kg': [-0.8],
        '**week 3:** -0.8kg': [-0.8],
        'day 3= -0.8kg': [-0.8],
        'set 2: .5kg': [0.5],
        '|80|-85kg|': [-85],
        '|80| -85kg |': [-85],
        '|week 3|-0.8kg|': [-0.8],
        '|week 3| -0.8kg |': [-0.8],
        '| week 3 | -0.8kg |': [-0.8],
        '-5kg,-6kg,-7kg': [-5, -6, -7],
        '-5kg;-6kg': [-5, -6],
        '-5kg, -6kg': [-5, -6],
        '-5kg; -6kg': [-5, -6],
        '**-5kg,** -6kg': [-5, -6],
        '80kg x 5, -85kg x 3': [80, -85],
        '80kg, .5kg': [80, 0.5],
        '(80kg)(-85kg)': [80, -85],
        '(80kg)(-.5kg)': [80, -0.5],
        '80kg (-85kg)': [80, -85],
      });
    });

    test('a minus anywhere else is a bullet, a hyphen or a range', () {
      reads({
        '- 5 kg': [5],
        'kg - 5': [5],
        'kg-5': [5],
        'x-5kg': [5],
        '3-5kg': [5],
        ')-5kg': [5],
        ']-5kg': [5],
        'kg –5': [5],
        'kg–5': [5],
        '—5kg': [5],
        '>-5kg': [5],
        '{x}-5kg': [5],
        '*3*-5kg': [5],
        '**5kg**-10kg': [5, 10],
        'kg --5': [],
      });
      reads({
        '20%-30%': [20, 30],
      }, key: '%');
      reads({
        '5€-10€': [5, 10],
      }, key: '€');
      reads({
        '5°-10°': [5, 10],
        '°-5': [5],
      }, key: '°');
    });

    test('a full stop anywhere else, and every comma, is punctuation', () {
      reads({
        ',5kg': [5],
        'approx.5kg': [5],
        'x.5kg': [5],
        '..5kg': [5],
        'kg ,80': [],
        'kg: ,5': [],
        'kg. 5': [],
        '80kg (x5),85kg (x3)': [80, 85],
        '5x(80kg),90kg': [80, 90],
        '**80kg**,85kg': [80, 85],
        '80kg@80%,85kg': [80, 85],
        '80kg ,85kg': [80, 85],
        '80kg,5kg': [80, 5],
      });
      reads({
        '20%,30%': [20, 30],
      }, key: '%');
      reads({
        '5€,10€': [5, 10],
      }, key: '€');
    });

    test('a number that opens with neither reads as before', () {
      reads({
        '0.500kg': [500],
        '92.500kg': [92500],
        'kg 1,2,3': [1.2],
        '80kg x 5, 85kg x 3': [80, 85],
      });
    });

    test('a date never opens, whatever the format and the emphasis', () {
      // A hyphen and a digit after a year make it no date
      // (`NoteChartDates.findIn`), so the heading dates that line.
      for (final (line, values) in <(String, List<double>)>[
        ('13.12.2026-5kg', [5]),
        ('13.12.2026−5kg', [5]),
        ('**13.12.2026**-5kg', [5]),
        ('_13.12.2026_-5kg', [5]),
        ('**13.12.2026**.5kg', [5]),
        ('13.12.2026,5kg', [5]),
        ('13.12.2026,500kg', [500]),
        ('13.12.2026 ,5kg', [5]),
        ('kg 13.12.2026,5', []),
        ('kg 13.12.2026−5', []),
        ('13.12.2026 -5kg', [-5]),
        ('13.12.2026: -5kg', [-5]),
        ('13.12.2026:-5kg', [-5]),
        ('13.12.2026 07:30 -5kg', [5]),
      ]) {
        for (final format in [null, 'dd.MM.yyyy']) {
          expect(
            valuesOf(
              readOne('## 13.12.2026\n$line', labelled('kg'), format: format),
            ),
            values,
            reason: '$line, $format',
          );
        }
      }
    });

    test('hidden text never opens, and a space after it does', () {
      reads({
        '~~80~~-85kg': [85],
        '~~80kg~~,85kg': [85],
        '~~80~~.5kg': [5],
        '%%80%%-85kg': [85],
        '~~80~~ -85kg': [-85],
        '%%80%% .5kg': [0.5],
      });
      reads({
        '`80`-85kg': [85],
        '**`80`**-85kg': [85],
      });
      final read = readOne('13.12.2026 ~~80~~.5kg', patterned(r'~*([.\d]+)kg'));
      expect(valuesOf(read), [5], reason: 'nor in a pattern');
      expect(
        valuesOf(readOne('13.12.2026 a ~~80~~-85kg', patterned(r'a.*-\d+kg'))),
        [85],
        reason: 'which still matches across it',
      );
    });

    test('zero has no sign', () {
      for (final line in ['-0kg', 'kg: -0.0', '-.0kg']) {
        final value = onLine(line).single;
        expect(value, 0, reason: line);
        expect(value.isNegative, isFalse, reason: line);
      }
    });

    test('a pattern signs what it captured, and nothing it left out', () {
      List<double> matched(String line, String pattern) =>
          valuesOf(readOne('13.12.2026 $line', patterned(pattern)));
      expect(matched('t -5', r't (-?\d+)'), [-5]);
      expect(matched('t −5', r't ([-−]?\d+)'), [-5]);
      expect(matched('t-5', r't(-?\d+)'), [-5]);
      expect(matched('-5', r'(\d+)'), [
        5,
      ], reason: 'the capture does not hold the minus');
      expect(matched('x-5', r'-\d+'), [-5]);
      expect(matched('-0', r'-\d+').single.isNegative, isFalse);
      expect(matched('kg-5', r'kg-\d+'), [
        5,
      ], reason: 'inside the capture the minus follows a letter');
      expect(matched('3-5 reps', r'\d-\d reps'), [3]);
      expect(matched('80 -85', r'80 -\d+'), [80]);
      expect(matched('80 -85', r'80 (-\d+)'), [
        -85,
      ], reason: 'the 80 stands outside the capture');
    });

    test('a pattern reads a leading mark as the line writes it', () {
      List<double> matched(String line, String pattern) =>
          valuesOf(readOne('13.12.2026 $line', patterned(pattern)));
      expect(matched('t .5', r't ([.,]?\d+)'), [0.5]);
      expect(matched('t -.5', r't (-?[.,]?\d+)'), [-0.5]);
      expect(matched('t .5', r't \.(\d+)'), [5]);
      expect(matched('t -.5', r't -(\.\d+)'), [0.5]);
      expect(matched('x-.5', r'(-\.\d+)'), [
        -0.5,
      ], reason: 'the sign the capture opens with opens the mark');
      expect(matched('t ,5', r't (,\d+)'), [5]);
      expect(matched('92.5kg', r'(\.\d+)kg'), [
        5,
      ], reason: 'the decimals of a number, not a number of its own');
      expect(matched('92 .5kg', r'(\.\d+)kg'), [5]);
      expect(matched('.5kg', r'(\.\d+)kg'), [
        0.5,
      ], reason: 'the date before it is no number');
    });

    test('a signed value obeys the dates and the bound as any other', () {
      expect(
        valuesOf(readOne('13.12.2026 -5kg (06.12.2026: -7kg)', labelled('kg'))),
        [-5],
      );
      expect(
        valuesOf(readOne('2026-12-13 t', patterned(r'(-\d\d)'))),
        isEmpty,
        reason: 'the digits lie inside the date',
      );
      expect(
        valuesOf(readOne('13.12.2026 -5 06.12.2026 -7', patterned(r' (-\d)'))),
        [-5],
      );
      const text = '''
13.12.2026 -1000000000000000kg
14.12.2026 -999999999999999kg
-1000000000000000kg''';
      for (final series in [labelled('kg'), patterned(r'(-\d+)kg')]) {
        final read = readOne(text, series);
        expect(valuesOf(read), [-999999999999999.0], reason: series.mode.name);
        expect(read.linesWithoutDate, 0, reason: series.mode.name);
      }
    });

    test(
      'a check reads the same lines without a sign and without the mark',
      () {
        num? checked(String text) => CheckNumberReader(
          const CheckNumber(mode: CheckNumberMode.label, key: 'kg'),
        ).valueOf(text);
        expect(checked('weight -3 kg'), 3);
        expect(checked('kg -5'), 5);
        expect(checked('.5kg'), 5);
      },
    );
  });

  group('pattern mode', () {
    test('a pattern may anchor on the date', () {
      final read = readOne(
        '- [x] 13.12.2026 :92.5kg',
        patterned(r'\d\d\.\d\d\.\d{4} :(\d+[.,]\d)'),
      );
      expect(valuesOf(read), [92.5]);
      expect(daysOf(read), [dayOf(2026, 12, 13)]);
    });

    test('a value whose digits lie inside a date is dropped', () {
      final read = readOne('13.12.2026 :92.5kg', patterned(r'(\d{4})'));
      expect(read.readings.readings, isEmpty);
      expect(read.linesWithoutDate, 0);
      expect(read.problem, isNull);
    });

    test('the hidden spans are blanked for a pattern too', () {
      expect(
        valuesOf(
          readOne('13.12.2026 ~~93.5~~ 92.5kg', patterned(r'(\d+\.\d)kg')),
        ),
        [92.5],
      );
    });

    test('a pattern the guard refuses reads nothing', () {
      expect(
        readOne('13.12.2026 :92.5kg', patterned(r'(\d+')).problem,
        CheckPatternProblem.invalid,
      );
      expect(
        readOne('13.12.2026 :92.5kg', patterned('')).problem,
        CheckPatternProblem.empty,
      );
    });

    test('a pattern reads what a check pattern reads', () {
      // The chart hands the matcher a check's own input: accents folded,
      // case kept. The matcher folds case itself, so an uppercase literal
      // reads either way — what this pins is that the two inputs agree.
      expect(
        valuesOf(
          readOne('13.12.2026 Weight: 92.5', patterned(r'Weight: (\d+[.,]\d)')),
        ),
        [92.5],
      );
      expect(
        valuesOf(
          readOne('13.12.2026 weight: 92.5', patterned(r'Weight: (\d+[.,]\d)')),
        ),
        [92.5],
      );
      expect(
        valuesOf(readOne('13.12.2026 Durată: 45', patterned(r'Durată: (\d+)'))),
        [45],
        reason: 'a literal with an accent folds as the text does',
      );
    });

    test('a dateless line with a value is counted in pattern mode too', () {
      final read = readOne('''
92.5kg
nothing here''', patterned(r'(\d+[.,]\d)kg'));
      expect(read.readings.readings, isEmpty);
      expect(read.linesWithoutDate, 1);
    });

    test('a pattern that runs out on too many lines stops the read', () {
      // A greedy `.*` behind each number costs the rest of the line once per
      // number, so this line is past the budget on its own.
      final slow = '5 a ' * 150;
      final series = patterned(r'(\d+)(?:.*min)?');
      final under = readOne(
        List.filled(CheckMetrics.patternRanOutLimit - 1, slow).join('\n'),
        series,
      );
      expect(under.problem, isNull);
      final over = readOne(
        List.filled(CheckMetrics.patternRanOutLimit + 1, slow).join('\n'),
        series,
      );
      expect(over.problem, CheckPatternProblem.tooSlow);
      expect(over.readings.readings, isEmpty);
    });

    test('a spent pattern keeps the readings it had', () {
      final slow = '5 a ' * 150;
      final read = readOne(
        '## 13.12.2026\n'
        '92.5kg\n'
        '${List.filled(CheckMetrics.patternRanOutLimit, slow).join('\n')}\n'
        '93.0kg',
        patterned(r'(\d+[.,]\d)kg|a(?:.*z)?'),
      );
      expect(read.problem, CheckPatternProblem.tooSlow);
      expect(valuesOf(read), [
        92.5,
      ], reason: 'what was read before the budget ran out is not thrown away');
    });
  });

  group('what a line gives nothing', () {
    test('a block date opened inside a fence does not escape it', () {
      // A note that shows an example log line inside a fence must not date
      // the first real value after it: that point was never written.
      final read = readOne('''
```
- 13.12.2026
99.9kg
```
92.5kg''', labelled('kg'));
      expect(read.readings.readings, isEmpty);
      expect(read.linesWithoutDate, 1);
    });

    test('a heading inside a fence still moves the heading slots', () {
      final read = readOne('''
```
## 13.12.2026
99.9kg
```
92.5kg''', labelled('kg'));
      expect(valuesOf(read), [92.5]);
      expect(daysOf(read), [dayOf(2026, 12, 13)]);
    });

    test('a %% block gives nothing but still moves the heading slots', () {
      final read = readOne('''
%%
## 13.12.2026
99.9kg
%%
92.5kg''', labelled('kg'));
      expect(valuesOf(read), [92.5]);
      expect(daysOf(read), [dayOf(2026, 12, 13)]);
    });

    test('front matter gives nothing and dates nothing', () {
      final read = readOne('''
---
title: log
13.12.2026: 99.9kg
---
14.12.2026 :93.0kg''', labelled('kg'));
      expect(valuesOf(read), [93.0]);
      expect(daysOf(read), [dayOf(2026, 12, 14)]);
      final leak = readOne('''
---
title: log
date: 13.12.2026
---
92.5kg''', labelled('kg'));
      expect(leak.readings.readings, isEmpty);
      expect(leak.linesWithoutDate, 1);
    });

    test('a `---` above prose is a rule, not front matter', () {
      final read = readOne('''
---
13.12.2026 :92.5kg''', labelled('kg'));
      expect(valuesOf(read), [92.5]);
    });

    test('a date the note does not show as text dates nothing', () {
      for (final line in [
        '~~13.12.2026~~ 92.5kg',
        '`13.12.2026` 92.5kg',
        '%%13.12.2026%% 92.5kg',
      ]) {
        final read = readOne(line, labelled('kg'));
        expect(read.readings.readings, isEmpty, reason: line);
        expect(read.linesWithoutDate, 1, reason: line);
      }
    });

    test('a struck or comment-only line does not end a block date', () {
      // The line is hidden from the reading, not from the note: it is not
      // blank, so the value under it stays on the block's day.
      for (final middle in [
        '  ~~93.0kg~~',
        '  %% old scale %%',
        '  `93.0kg`',
      ]) {
        final read = readOne('- 13.12.2026\n$middle\n  92.5kg', labelled('kg'));
        expect(valuesOf(read), [92.5], reason: middle);
        expect(daysOf(read), [dayOf(2026, 12, 13)], reason: middle);
        expect(read.linesWithoutDate, 0, reason: middle);
      }
    });

    test('a truly blank line still ends a block date', () {
      final read = readOne('- 13.12.2026\n\n  92.5kg', labelled('kg'));
      expect(read.readings.readings, isEmpty);
      expect(read.linesWithoutDate, 1);
    });
  });

  group('several series in one pass', () {
    test('each series reads its own key', () {
      final reads = readAll(
        '''
## 13.12.2026
- [x] 92.5kg, 45min
- [x] 14.12.2026 :92.0kg''',
        [labelled('kg'), labelled('min'), patterned(r'(\d+)min')],
      );
      expect(valuesOf(reads[0]), [92.5, 92.0]);
      expect(valuesOf(reads[1]), [45]);
      expect(valuesOf(reads[2]), [45]);
      expect(daysOf(reads[1]), [dayOf(2026, 12, 13)]);
    });

    test('a note with no series is read for nothing', () {
      expect(readAll('13.12.2026 :92.5kg', const []), isEmpty);
    });
  });

  group("the checks' caches stay the checks' own", () {
    test('a read computes no check reading and spends no pattern', () {
      CheckNumberReader.resetForTesting();
      final slow = '5 a ' * 150;
      readAll(
        '${List.filled(CheckMetrics.patternRanOutLimit + 1, slow).join('\n')}\n'
        '13.12.2026 :92.5kg',
        [labelled('kg'), patterned(r'(\d+)(?:.*min)?')],
      );
      expect(CheckNumberReader.computedForTesting, 0);
      expect(CheckNumberReader.spentRevision, 0);
    });

    test("a chart's pattern never enters the programs cache", () {
      const pattern = r'(\d+)\s*probe';
      readAll('13.12.2026 :92.5probe', [patterned(pattern)]);
      // What the chart compiled is not what the checks are handed back: a
      // chart's keys never take a place in the cache the Checks page lives
      // on, so a check's next pass pays for none of them.
      final mine = CheckPattern.compile(pattern).program;
      expect(identical(CheckPattern.programOf(pattern), mine), isFalse);
      expect(
        identical(
          CheckPattern.programOf(pattern),
          CheckPattern.programOf(pattern),
        ),
        isTrue,
        reason: "the checks' own path remembers what it compiles",
      );
    });
  });

  group('a value after a second date, in pattern mode (§11, BV)', () {
    test('is left out, and one before it counts', () {
      final read = readOne(
        '- [x] 13.12.2026 92.5kg (06.12.2026: 93.1kg)',
        patterned(r'(\d+[.,]\d)kg'),
      );
      expect(valuesOf(read), [92.5]);
      expect(daysOf(read), [dayOf(2026, 12, 13)]);
    });

    test('a pattern that anchors on the second date gives nothing', () {
      final read = readOne(
        '13.12.2026 92.5kg, 06.12.2026 :93.1kg',
        patterned(r'\d\d\.\d\d\.\d{4} :(\d+[.,]\d)'),
      );
      expect(read.readings.readings, isEmpty);
    });
  });

  group('a second date the chart does not read (§11, BV)', () {
    const iso = '13.12.2026 92.5kg (2026-12-06T08:00 93.1kg)';

    test('still cuts, in both modes', () {
      expect(valuesOf(readOne(iso, labelled('kg'), format: 'dd.MM.yyyy')), [
        92.5,
      ]);
      expect(
        valuesOf(
          readOne(iso, patterned(r'(\d+[.,]\d)kg'), format: 'dd.MM.yyyy'),
        ),
        [92.5],
      );
      expect(
        valuesOf(
          readOne(
            '13.12.26 92.5kg (06.12.26: 93.1kg)',
            labelled('kg'),
            format: 'dd.MM.yy',
          ),
        ),
        [92.5],
      );
    });

    test('and its digits are never a value, in both modes', () {
      const line = '13.12.2026 kg 2026-12-06';
      expect(
        readOne(line, labelled('kg'), format: 'dd.MM.yyyy').readings.readings,
        isEmpty,
      );
      expect(
        readOne(
          '13.12.2026 2026-12-06 kg',
          patterned(r'(\d+) kg'),
          format: 'dd.MM.yyyy',
        ).readings.readings,
        isEmpty,
      );
    });

    test('but it never dates the line', () {
      final read = readOne(
        '## 13.12.2026\n2026-12-06 92.5kg',
        labelled('kg'),
        format: 'dd.MM.yyyy',
      );
      expect(daysOf(read), [dayOf(2026, 12, 13)]);
      expect(valuesOf(read), [92.5]);
    });

    test('under "Any date" a two-digit year mid-line is no date and cuts '
        'nothing', () {
      expect(
        valuesOf(
          readOne('13.12.2026 92.5kg (06.12.26: 93.1kg)', labelled('kg')),
        ),
        [92.5, 93.1],
        reason: 'mid-line, that is how sets are written (BU)',
      );
    });

    test('a hidden second date cuts nothing', () {
      for (final line in [
        '13.12.2026 92.5kg ~~2026-12-06~~ 93.1kg',
        '13.12.2026 92.5kg %%2026-12-06%% 93.1kg',
        '13.12.2026 92.5kg `2026-12-06` 93.1kg',
        '13.12.2026 92.5kg ~~06.12.2026~~ 93.1kg',
      ]) {
        for (final format in [null, 'dd.MM.yyyy']) {
          expect(
            valuesOf(readOne(line, labelled('kg'), format: format)),
            [92.5, 93.1],
            reason:
                '$line under ${format ?? 'Any date'}: the note does not '
                'show it as text',
          );
        }
      }
    });
  });

  group('the phrases a series leaves out (§11, BW)', () {
    ChartSeries skipping(List<String> skip, {String key = 'kg'}) =>
        ChartSeries(key: key, skip: skip);

    test('one phrase leaves its lines out', () {
      final read = readOne('''
13.12.2026 92.5kg
14.12.2026 goal 90kg
15.12.2026 92.1kg''', skipping(['goal']));
      expect(valuesOf(read), [92.5, 92.1]);
    });

    test('two phrases, either one leaves a line out', () {
      final read = readOne('''
13.12.2026 92.5kg
14.12.2026 goal 90kg
15.12.2026 92.1kg (estimate)
16.12.2026 91.9kg''', skipping(['goal', 'estimate']));
      expect(valuesOf(read), [92.5, 91.9]);
    });

    test('case and accents are folded on both sides', () {
      for (final (line, phrase) in [
        ('13.12.2026 GOAL 90kg', 'goal'),
        ('13.12.2026 goal 90kg', 'GOAL'),
        ('13.12.2026 Schätzung 90kg', 'schatzung'),
        ('13.12.2026 estimare 90kg', 'Estimáre'),
        ('13.12.2026 90kg %%target%%', 'target'),
      ]) {
        expect(
          readOne(line, skipping([phrase])).readings.readings,
          isEmpty,
          reason: '"$phrase" on "$line"',
        );
      }
    });

    test('a phrase leaves out whole words only, and the count follows', () {
      final read = readOne('''
13.12.2026 interest 60kg
14.12.2026 restart 61kg
15.12.2026 rest day 62kg
16.12.2026 (rest) 63kg
17.12.2026 Rest: 64kg
18.12.2026 rest2 65kg''', skipping(['rest']));
      expect(valuesOf(read), [60, 61, 65]);
      expect(read.linesLeftOut, 3);
    });

    test('a phrase of several words is matched whole', () {
      final read = readOne('''
13.12.2026 warm up 60kg
14.12.2026 Warm Up: 61kg
15.12.2026 warm upper 62kg
16.12.2026 swarm up 63kg''', skipping(['warm up']));
      expect(valuesOf(read), [62, 63]);
      expect(read.linesLeftOut, 2);
    });

    test('blank phrases leave nothing out', () {
      expect(valuesOf(readOne('13.12.2026 92.5kg', skipping(['', '  ']))), [
        92.5,
      ]);
    });

    test('the other series still read the line', () {
      final reads = readAll('13.12.2026 92.5kg 45min goal', [
        skipping(['goal']),
        labelled('min'),
        patterned(r'(\d+)min'),
      ]);
      expect(reads[0].readings.readings, isEmpty);
      expect(valuesOf(reads[1]), [45]);
      expect(valuesOf(reads[2]), [45]);
    });

    test('a skipped line still moves the date state', () {
      final read = readOne('''
- 13.12.2026 goal
  92.5kg
- 14.12.2026 92kg goal
  93.0kg''', skipping(['goal']));
      expect(valuesOf(read), [92.5, 93.0]);
      expect(daysOf(read), [dayOf(2026, 12, 13), dayOf(2026, 12, 14)]);
    });

    test('a skipped line is not counted as a line without a date', () {
      final read = readOne('92.5kg goal', skipping(['goal']));
      expect(read.linesWithoutDate, 0);
    });

    test('pattern mode leaves the line out too', () {
      final read = readOne(
        '13.12.2026 92.5kg\n14.12.2026 goal 90kg',
        ChartSeries(
          mode: ChartSeriesMode.pattern,
          key: r'(\d+[.,]?\d*)kg',
          skip: const ['goal'],
        ),
      );
      expect(valuesOf(read), [92.5]);
      expect(read.linesLeftOut, 1);
    });

    test('counts the dated lines it left out that held the label, once each '
        '(dates.md L41)', () {
      final read = readOne('''
13.12.2026 92.5kg
14.12.2026 goal 90kg 89kg
15.12.2026 goal reached
goal 88kg
16.12.2026 plan 87kg''', skipping(['goal', 'plan']));
      expect(valuesOf(read), [92.5]);
      // `goal 88kg` takes its day from the line above.
      expect(read.linesLeftOut, 3, reason: 'a line without the label is none');
      expect(read.linesWithoutDate, 0);
      expect(readOne('13.12.2026 92.5kg', skipping(['goal'])).linesLeftOut, 0);
    });

    test('a line left out without a date is not counted, in either mode', () {
      expect(readOne('goal 88kg', skipping(['goal'])).linesLeftOut, 0);
      final pattern = ChartSeries(
        mode: ChartSeriesMode.pattern,
        key: r'(\d+)kg',
        skip: const ['goal'],
      );
      final read = readOne('goal 88kg', pattern);
      expect(read.linesLeftOut, 0);
      expect(read.linesWithoutDate, 0);
    });

    test('a dated line left out with no digit is not counted', () {
      const text = '- 13.12.2026\n  goal kg';
      expect(readOne(text, skipping(['goal'])).linesLeftOut, 0);
      final read = readOne(
        text,
        ChartSeries(
          mode: ChartSeriesMode.pattern,
          key: r'kg',
          skip: const ['goal'],
        ),
      );
      expect(read.linesLeftOut, 0);
    });

    test('in pattern mode a line left out is counted without a scan', () {
      final scan = NoteChartReader.prepare(const [
        ChartSeries(
          mode: ChartSeriesMode.pattern,
          key: r'(\d+)kg',
          skip: ['goal'],
        ),
      ]);
      // Every scan moves the programs' generation; a line never scanned
      // leaves it where it was.
      final before = CheckPatternProgram.generationForTesting;
      final read = NoteChartReader.read(
        scan,
        noteId: 'n',
        text: '13.12.2026 goal 90kg\n14.12.2026 goal 91kg',
      ).single;
      expect(read.linesLeftOut, 2);
      expect(CheckPatternProgram.generationForTesting, before);

      NoteChartReader.read(scan, noteId: 'n', text: '13.12.2026 90kg');
      expect(CheckPatternProgram.generationForTesting, isNot(before));
    });
  });

  group('the count of dates per format (§11, BX)', () {
    List<int> countOf(String text) => NoteChartReader.countDates(text, [
      for (final format in NoteChartDateFormat.premade)
        NoteChartDateFormat.compile(format).format!,
    ]);

    int at(String format) => NoteChartDateFormat.premade.indexOf(format);

    test('each format counts what is written in it', () {
      final counts = countOf('''
13.12.2026 92.5kg
14.12.2026 92.4kg
15.12.26 92.3kg
2026-12-16 92.2kg
16 December 2026 92.1kg
December 17, 2026 92.0kg''');
      expect(counts[at('dd.MM.yyyy')], 2);
      expect(counts[at('dd.MM.yy')], 1);
      expect(counts[at('dd/MM/yyyy')], 0);
      expect(counts[at('MM/dd/yyyy')], 0);
      expect(counts[at('yyyy-MM-dd')], 1);
      expect(counts[at('d MMMM yyyy')], 1);
      expect(counts[at('MMMM d, yyyy')], 1);
    });

    test('a date that fits two formats counts for both', () {
      final counts = countOf('03/04/2026 92.5kg\n13/12/2026 92kg');
      expect(counts[at('dd/MM/yyyy')], 2);
      expect(counts[at('MM/dd/yyyy')], 1);
    });

    test('a fenced, commented, front-matter or struck date counts '
        'nothing', () {
      final counts = countOf('''
---
date: 01.12.2026
---
```
02.12.2026 92kg
```
%%
03.12.2026 92kg
%%
~~04.12.2026~~ 92kg
05.12.2026 92kg''');
      expect(counts[at('dd.MM.yyyy')], 1);
    });

    test('no text, no count', () {
      expect(countOf(''), List.filled(NoteChartDateFormat.premade.length, 0));
    });
  });

  group('one chart, many notes', () {
    test('the series are compiled once and read every note', () {
      final scan = NoteChartReader.prepare([
        labelled('kg'),
        patterned(r'(\d+)min'),
      ], format: NoteChartDateFormat.compile('MM/dd/yyyy').format);
      expect(scan.length, 2);
      final first = NoteChartReader.read(
        scan,
        noteId: 'a',
        text: '03/04/2026 :92.5kg, 45min',
      );
      final second = NoteChartReader.read(
        scan,
        noteId: 'b',
        text: '04/05/2026 :93.0kg, 50min',
      );
      expect(valuesOf(first[0]), [92.5]);
      expect(daysOf(first[0]), [dayOf(2026, 3, 4)]);
      expect(valuesOf(first[1]), [45]);
      expect(valuesOf(second[0]), [93.0]);
      expect(daysOf(second[0]), [dayOf(2026, 4, 5)]);
      expect(second[0].readings.noteId, 'b');
      expect(valuesOf(second[1]), [50]);
    });
  });

  group('the fold counts what lies after today', () {
    test('a value dated after today is kept as later and counted', () {
      final today = dayOf(2026, 12, 13);
      final read = readOne('''
- 13.12.2026 :92.5kg
- 14.12.2026 :93.0kg''', labelled('kg'));
      final folded = ChartSeriesReading.fold(
        notes: [read.readings],
        fold: ChartFold.last,
        today: today,
      );
      expect(folded.data.days, [today, today + 1]);
      expect(folded.data.laterFrom, 1);
      expect(folded.afterToday, 1);
    });
  });
}
