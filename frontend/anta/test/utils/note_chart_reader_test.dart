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
  }) => NoteChartReader.read(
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
        daysOf(read),
        everyElement(dayOf(2026, 12, 13)),
        reason: 'the parenthetical is a note about another day, not a point',
      );
      expect(valuesOf(read), isNot(contains(2026)));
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

    test('an empty key reads nothing and says so', () {
      final read = readOne('13.12.2026 :92.5kg', labelled('  '));
      expect(read.readings.readings, isEmpty);
      expect(read.problem, CheckPatternProblem.empty);
    });

    test("L's two orders, one chart at a time", () {
      expect(daysOf(readOne('03/04/2026 :92.5kg', labelled('kg'))), [
        dayOf(2026, 4, 3),
      ]);
      expect(
        daysOf(readOne('03/04/2026 :92.5kg', labelled('kg'), monthFirst: true)),
        [dayOf(2026, 3, 4)],
      );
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
  });

  group('what a line gives nothing', () {
    test('a fence gives nothing but still moves the date state', () {
      final read = readOne('''
```
- 13.12.2026
99.9kg
```
92.5kg''', labelled('kg'));
      expect(valuesOf(read), [92.5]);
      expect(daysOf(read), [
        dayOf(2026, 12, 13),
      ], reason: 'the block date the fenced line opened is still in force');
    });

    test('a %% block gives nothing but still moves the date state', () {
      final read = readOne('''
%%
## 13.12.2026
99.9kg
%%
92.5kg''', labelled('kg'));
      expect(valuesOf(read), [92.5]);
      expect(daysOf(read), [dayOf(2026, 12, 13)]);
    });

    test('front matter gives nothing', () {
      final read = readOne('''
---
title: log
13.12.2026: 99.9kg
---
14.12.2026 :93.0kg''', labelled('kg'));
      expect(valuesOf(read), [93.0]);
      expect(daysOf(read), [dayOf(2026, 12, 14)]);
    });

    test('a `---` above prose is a rule, not front matter', () {
      final read = readOne('''
---
13.12.2026 :92.5kg''', labelled('kg'));
      expect(valuesOf(read), [92.5]);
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

    test('the uncached compile hands back a fresh program each time', () {
      const pattern = r'(\d+)\s*kg';
      expect(
        identical(
          CheckPattern.compile(pattern).program,
          CheckPattern.compile(pattern).program,
        ),
        isFalse,
      );
      expect(
        identical(
          CheckPattern.programOf(pattern),
          CheckPattern.programOf(pattern),
        ),
        isTrue,
        reason: "the checks' own path still remembers",
      );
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
