import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/models/chart_note_readings.dart';
import 'package:anta/models/chart_series_data.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/note_chart_reader.dart';

/// Reading a note is the whole of a chart: it may never invent a point, never
/// write into the note, and never spend the Checks page's caches.
void main() {
  int dayOf(int year, int month, int day) =>
      chartDayOfDate(DateTime.utc(year, month, day));

  List<NoteChartSeriesRead> readAll(
    String text,
    List<ChartSeries> series, {
    bool monthFirst = false,
  }) => NoteChartReader.readOnce(
    noteId: 'note-1',
    text: text,
    series: series,
    monthFirst: monthFirst,
  );

  NoteChartSeriesRead readOne(
    String text,
    ChartSeries series, {
    bool monthFirst = false,
  }) => readAll(text, [series], monthFirst: monthFirst).single;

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
      expect(onLine('.5kg'), [5]);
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

    test('a second date on the line lends no digits and no day', () {
      final read = readOne(
        '- [x] 13.12.2026 92.5kg (06.12.2026: 93.1kg)',
        labelled('kg'),
      );
      expect(
        valuesOf(read),
        [92.5, 93.1],
        reason:
            'every value on a line counts and the fold picks (§4.4, K); the '
            "second date's digits are never a value",
      );
      expect(
        daysOf(read),
        everyElement(dayOf(2026, 12, 13)),
        reason: "a line's day is its first date, so the second dates nothing",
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

    test("L's two orders, one chart at a time", () {
      for (final line in ['03/04/2026 :92.5kg', '03-04-2026 :92.5kg']) {
        expect(daysOf(readOne(line, labelled('kg'))), [
          dayOf(2026, 4, 3),
        ], reason: line);
        expect(daysOf(readOne(line, labelled('kg'), monthFirst: true)), [
          dayOf(2026, 3, 4),
        ], reason: line);
      }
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

  group('one chart, many notes', () {
    test('the series are compiled once and read every note', () {
      final scan = NoteChartReader.prepare([
        labelled('kg'),
        patterned(r'(\d+)min'),
      ], monthFirst: true);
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

  group('the fold counts what it drops', () {
    test('a value dated after today is left out and counted (W)', () {
      final today = dayOf(2026, 12, 13);
      final read = readOne('''
- 13.12.2026 :92.5kg
- 14.12.2026 :93.0kg''', labelled('kg'));
      final folded = ChartSeriesReading.fold(
        notes: [read.readings],
        fold: ChartFold.last,
        today: today,
      );
      expect(folded.data.days, [today]);
      expect(folded.afterToday, 1);
    });
  });
}
