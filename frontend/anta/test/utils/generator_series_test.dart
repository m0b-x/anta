import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/generator_config.dart';
import 'package:anta/utils/generator_series.dart';

/// The Generator's series (`docs/bar-generator-roadmap.md` §3.2). Every date
/// is spelled out: nothing here may read the clock.
void main() {
  const iso = 'yyyy-MM-dd';

  GeneratorPlan planOf(
    GeneratorConfig config, {
    DateTime? start,
    DateTime? until,
    int maxLines = 100,
  }) => GeneratorPlan.of(
    GeneratorRequest(
      config: config,
      start: start ?? DateTime(2026, 12, 25),
      until: until,
    ),
    maxLines: maxLines,
    appDateFormat: iso,
  );

  /// The lines of a plan whose texts name no counter.
  List<String> linesOf(GeneratorPlan plan) =>
      plan.isEmpty ? const [] : plan.render(const []).split('\n');

  group('dates', () {
    test('a fresh config writes the seven days from the start', () {
      final plan = planOf(GeneratorConfig.fresh);
      expect(linesOf(plan), [
        '2026-12-25',
        '2026-12-26',
        '2026-12-27',
        '2026-12-28',
        '2026-12-29',
        '2026-12-30',
        '2026-12-31',
      ]);
      expect(plan.valueCount, 7);
      expect(plan.lineCount, 7);
      expect(plan.isCut, isFalse);
    });

    test('months from the 31st clamp, each counted from the start', () {
      const config = GeneratorConfig(count: 5, unit: GeneratorUnit.months);
      expect(linesOf(planOf(config, start: DateTime(2026, 1, 31))), [
        '2026-01-31',
        '2026-02-28',
        '2026-03-31',
        '2026-04-30',
        '2026-05-31',
      ]);
    });

    test('months run backwards over the turn of the year', () {
      const config = GeneratorConfig(
        count: 4,
        unit: GeneratorUnit.months,
        backwards: true,
      );
      expect(linesOf(planOf(config, start: DateTime(2027, 1, 31))), [
        '2027-01-31',
        '2026-12-31',
        '2026-11-30',
        '2026-10-31',
      ]);
    });

    test('years from 29 February clamp and find it again', () {
      const config = GeneratorConfig(count: 5, unit: GeneratorUnit.years);
      expect(linesOf(planOf(config, start: DateTime(2028, 2, 29))), [
        '2028-02-29',
        '2029-02-28',
        '2030-02-28',
        '2031-02-28',
        '2032-02-29',
      ]);
    });

    test('days cross both clock changes one calendar day at a time', () {
      const config = GeneratorConfig(count: 4);
      expect(linesOf(planOf(config, start: DateTime(2026, 3, 27))), [
        '2026-03-27',
        '2026-03-28',
        '2026-03-29',
        '2026-03-30',
      ]);
      expect(linesOf(planOf(config, start: DateTime(2026, 10, 24))), [
        '2026-10-24',
        '2026-10-25',
        '2026-10-26',
        '2026-10-27',
      ]);
    });

    test('weeks cross both clock changes on the same weekday', () {
      const config = GeneratorConfig(count: 3, unit: GeneratorUnit.weeks);
      expect(linesOf(planOf(config, start: DateTime(2026, 3, 23))), [
        '2026-03-23',
        '2026-03-30',
        '2026-04-06',
      ]);
      expect(linesOf(planOf(config, start: DateTime(2026, 10, 19))), [
        '2026-10-19',
        '2026-10-26',
        '2026-11-02',
      ]);
    });

    test('a step of several days, backwards', () {
      const config = GeneratorConfig(count: 3, step: 2, backwards: true);
      expect(linesOf(planOf(config, start: DateTime(2026, 3, 1))), [
        '2026-03-01',
        '2026-02-27',
        '2026-02-25',
      ]);
    });

    test('only the calendar day of the start is read', () {
      const config = GeneratorConfig(count: 2);
      expect(
        linesOf(planOf(config, start: DateTime(2026, 3, 28, 23, 59, 59))),
        ['2026-03-28', '2026-03-29'],
      );
    });

    test('the config\'s own format wins over the app\'s', () {
      const config = GeneratorConfig(count: 1, dateFormat: 'dd.MM.yyyy');
      expect(linesOf(planOf(config)), ['25.12.2026']);
    });

    test('a step past the calendar ends the series instead of throwing', () {
      for (final unit in GeneratorUnit.values) {
        for (final step in [3000000, 1 << 62]) {
          final plan = planOf(GeneratorConfig(step: step, unit: unit));
          expect(linesOf(plan), ['2026-12-25'], reason: '$unit by $step');
          expect(plan.isCut, isFalse);
        }
      }
    });
  });

  test('the last value\'s day is there for a date series that has one', () {
    expect(planOf(GeneratorConfig.fresh).lastDate, DateTime(2026, 12, 31));
    expect(
      planOf(const GeneratorConfig(repeatEach: 3), maxLines: 10).lastDate,
      DateTime(2026, 12, 27),
      reason: 'the last one written, not the last one asked for',
    );
    for (final middle in [GeneratorMiddle.number, GeneratorMiddle.none]) {
      expect(planOf(GeneratorConfig(middle: middle)).lastDate, isNull);
    }
    expect(
      planOf(GeneratorConfig.fresh, until: DateTime(2026, 12, 24)).lastDate,
      isNull,
    );
  });

  test('a locale writes the names of the months and the days', () async {
    await initializeDateFormatting('de');
    final plan = GeneratorPlan.of(
      GeneratorRequest(
        config: const GeneratorConfig(count: 1),
        start: DateTime(2026, 12, 25),
      ),
      maxLines: 100,
      appDateFormat: 'EEEE d MMMM yyyy',
      locale: 'de',
    );
    expect(plan.render(const []), 'Freitag 25 Dezember 2026');
  });

  group('the weekday filter', () {
    const monWedFri = {DateTime.monday, DateTime.wednesday, DateTime.friday};

    test('the count counts the days kept', () {
      const config = GeneratorConfig(count: 5, weekdays: monWedFri);
      // 25 December 2026 is a Friday.
      expect(linesOf(planOf(config)), [
        '2026-12-25',
        '2026-12-28',
        '2026-12-30',
        '2027-01-01',
        '2027-01-04',
      ]);
    });

    test('an unselected start is stepped over', () {
      const config = GeneratorConfig(count: 2, weekdays: {DateTime.friday});
      expect(linesOf(planOf(config, start: DateTime(2026, 12, 26))), [
        '2027-01-01',
        '2027-01-08',
      ]);
    });

    test('a longer step still reaches the one kept weekday', () {
      const config = GeneratorConfig(
        count: 2,
        step: 6,
        weekdays: {DateTime.saturday},
      );
      // From a Friday six days at a time, Saturday is the sixth step.
      expect(linesOf(planOf(config)), ['2027-01-30', '2027-03-13']);
    });

    test('a step of 7 from an unselected day is empty', () {
      const config = GeneratorConfig(
        beforeText: '{c1}',
        step: 7,
        weekdays: {DateTime.monday},
        beforeSeriesText: 'Plan',
        counters: [CounterBinding(counterId: 'a')],
      );
      for (final until in [null, DateTime(2030)]) {
        final plan = planOf(config, until: until);
        expect(plan.isEmpty, isTrue);
        expect(plan.lineCount, 0);
        expect(plan.isCut, isFalse);
        expect(plan.counterTokens, isEmpty);
        expect(plan.render(const []), '');
      }
    });

    test('other units and other middles do not read it', () {
      const weekly = GeneratorConfig(
        count: 2,
        unit: GeneratorUnit.weeks,
        weekdays: {DateTime.monday},
      );
      expect(linesOf(planOf(weekly)), ['2026-12-25', '2027-01-01']);
      expect(linesOf(planOf(weekly.copyWith(middle: GeneratorMiddle.number))), [
        '1',
        '2',
      ]);
    });
  });

  group('until', () {
    test('is reached when a value lands on it, whatever the count', () {
      const config = GeneratorConfig(count: 1, step: 2);
      expect(linesOf(planOf(config, until: DateTime(2026, 12, 29))), [
        '2026-12-25',
        '2026-12-27',
        '2026-12-29',
      ]);
      expect(linesOf(planOf(config, until: DateTime(2026, 12, 28, 18))), [
        '2026-12-25',
        '2026-12-27',
      ]);
    });

    test('is reached downwards too', () {
      const config = GeneratorConfig(backwards: true);
      expect(linesOf(planOf(config, until: DateTime(2026, 12, 23))), [
        '2026-12-25',
        '2026-12-24',
        '2026-12-23',
      ]);
    });

    test('on the start is one value, behind it none', () {
      const config = GeneratorConfig();
      expect(linesOf(planOf(config, until: DateTime(2026, 12, 25))), [
        '2026-12-25',
      ]);
      final behind = planOf(config, until: DateTime(2026, 12, 24));
      expect(behind.isEmpty, isTrue);
      expect(behind.isCut, isFalse);
    });

    test('is ignored for numbers and for nothing', () {
      for (final middle in [GeneratorMiddle.number, GeneratorMiddle.none]) {
        final plan = planOf(
          GeneratorConfig(middle: middle, count: 3),
          until: DateTime(2026, 12, 25),
        );
        expect(plan.valueCount, 3, reason: '$middle');
      }
    });
  });

  group('the line limit', () {
    test('never writes part of a value\'s copies', () {
      for (final middle in GeneratorMiddle.values) {
        final plan = planOf(
          GeneratorConfig(middle: middle, count: 5, repeatEach: 3),
          maxLines: 10,
        );
        expect(plan.valueCount, 3, reason: '$middle');
        expect(plan.lineCount, 9, reason: '$middle');
        expect(plan.isCut, isTrue, reason: '$middle');
      }
    });

    test('cuts an end date, and a series that just fits is whole', () {
      const config = GeneratorConfig();
      final cut = planOf(config, until: DateTime(2100), maxLines: 25);
      expect(cut.lineCount, 25);
      expect(cut.isCut, isTrue);

      final whole = planOf(config, until: DateTime(2027, 1, 18), maxLines: 25);
      expect(whole.lineCount, 25);
      expect(whole.isCut, isFalse);
      expect(planOf(config, maxLines: 7).isCut, isFalse);
    });

    test('below the copies of one value leaves nothing', () {
      final plan = planOf(const GeneratorConfig(repeatEach: 30), maxLines: 25);
      expect(plan.isEmpty, isTrue);
      expect(plan.isCut, isTrue);
    });
  });

  group('numbers and nothing', () {
    test('a number steps up from its start, or down', () {
      const config = GeneratorConfig(
        middle: GeneratorMiddle.number,
        count: 3,
        step: 5,
        numberStart: 3,
      );
      expect(linesOf(planOf(config)), ['3', '8', '13']);
      expect(linesOf(planOf(config.copyWith(backwards: true))), [
        '3',
        '-2',
        '-7',
      ]);
    });

    test('nothing writes Before and After alone', () {
      const config = GeneratorConfig(
        beforeText: '- [ ] ',
        afterText: 'squat',
        middle: GeneratorMiddle.none,
        count: 2,
      );
      expect(linesOf(planOf(config)), ['- [ ] squat', '- [ ] squat']);
    });
  });

  group('tokens', () {
    test('{n} is the value\'s ordinal and {k} the copy\'s', () {
      const config = GeneratorConfig(
        beforeText: 'Day {n}, ',
        afterText: ', set {k}/{n}',
        count: 2,
        repeatEach: 2,
      );
      expect(linesOf(planOf(config)), [
        'Day 1, 2026-12-25, set 1/1',
        'Day 1, 2026-12-25, set 2/1',
        'Day 2, 2026-12-26, set 1/2',
        'Day 2, 2026-12-26, set 2/2',
      ]);
    });

    test('an unknown or unbound token stays as typed', () {
      const config = GeneratorConfig(
        beforeText: '{x} {N} {n ',
        afterText: ' {c0} {c2} {c99999999999999999999}',
        middle: GeneratorMiddle.none,
        count: 1,
        beforeSeriesText: '{n}{k}:',
        afterSeriesText: ':{k}{n}',
        counters: [CounterBinding(counterId: 'a')],
      );
      final plan = planOf(config);
      expect(plan.counterTokens, isEmpty);
      expect(
        plan.render(const []),
        '{n}{k}:\n{x} {N} {n  {c0} {c2} {c99999999999999999999}\n:{k}{n}',
      );
    });

    const counting = GeneratorConfig(
      beforeText: '{c2}-{c1} ',
      afterText: ' {c1}',
      middle: GeneratorMiddle.number,
      count: 2,
      beforeSeriesText: 'from {c1}',
      afterSeriesText: 'to {c2}',
      counters: [
        CounterBinding(counterId: 'a'),
        CounterBinding(counterId: 'b', op: CounterOp.decrement),
      ],
    );

    test('counters stand in document order and render in it', () {
      final plan = planOf(counting);
      expect(plan.counterTokens, [0, 1, 0, 0, 1, 0, 0, 1]);
      expect(
        plan.render(const [10, 11, 12, 13, 14, 15, 16, 17]),
        'from 10\n11-12 1 13\n14-15 2 16\nto 17',
      );
    });

    test('a null counter value leaves its token as typed', () {
      expect(
        planOf(counting).render(const [10, null, 12, 13, 14, null, 16, null]),
        'from 10\n{c2}-12 1 13\n14-{c1} 2 16\nto {c2}',
      );
    });
  });

  group('simulated counters', () {
    test('move by the counter\'s own step, the way the binding says', () {
      const config = GeneratorConfig(
        beforeText: '{c1} {c2}',
        middle: GeneratorMiddle.none,
        count: 3,
        counters: [
          CounterBinding(counterId: 'a'),
          CounterBinding(counterId: 'b', op: CounterOp.decrement),
        ],
      );
      expect(
        planOf(config).simulateCounters({
          'a': (value: 4, step: 2),
          'b': (value: 100, step: 10),
        }),
        [6, 90, 8, 80, 10, 70],
      );
    });

    test('two bindings on one counter share its running value', () {
      const config = GeneratorConfig(
        beforeText: '{c1} {c2}',
        middle: GeneratorMiddle.none,
        count: 2,
        counters: [
          CounterBinding(counterId: 'a'),
          CounterBinding(counterId: 'a', op: CounterOp.keep),
        ],
      );
      expect(planOf(config).simulateCounters({'a': (value: 0, step: 1)}), [
        1,
        1,
        2,
        2,
      ]);
    });

    test('a counter that is gone gives null', () {
      const config = GeneratorConfig(
        beforeText: '{c1}',
        count: 2,
        counters: [CounterBinding(counterId: 'gone')],
      );
      expect(planOf(config).simulateCounters(const {}), [null, null]);
    });
  });

  group('the texts around the series', () {
    const numbers = GeneratorConfig(middle: GeneratorMiddle.number, count: 2);

    test('stand on their own lines when the separator breaks them', () {
      final both = numbers.copyWith(
        beforeSeriesText: '## Plan',
        afterSeriesText: '---',
      );
      expect(planOf(both).render(const []), '## Plan\n1\n2\n---');
      expect(
        planOf(both.copyWith(separator: ';\n\n')).render(const []),
        '## Plan\n1;\n\n2\n---',
      );
    });

    test('join a one-line series with nothing added', () {
      final both = numbers.copyWith(
        separator: ', ',
        beforeSeriesText: '[',
        afterSeriesText: ']',
      );
      expect(planOf(both).render(const []), '[1, 2]');
    });

    test('add no line while empty', () {
      expect(
        planOf(numbers.copyWith(beforeSeriesText: 'a')).render(const []),
        'a\n1\n2',
      );
      expect(
        planOf(numbers.copyWith(afterSeriesText: 'b')).render(const []),
        '1\n2\nb',
      );
    });
  });

  group('preview rows', () {
    const config = GeneratorConfig(
      beforeText: '{c1}. ',
      afterText: ' {n}/{k} {c1}',
      count: 2,
      repeatEach: 2,
      beforeSeriesText: '# Plan {c1}',
      afterSeriesText: 'end {c1}',
      counters: [CounterBinding(counterId: 'a')],
    );

    test('carry the line numbers, and none on the series texts', () {
      final plan = planOf(config);
      final values = plan.simulateCounters({'a': (value: 0, step: 1)});
      expect(plan.rowCount, 6);
      expect(
        [for (var i = 0; i < plan.rowCount; i++) plan.rowAt(i, values)],
        [
          (number: null, text: '# Plan 1'),
          (number: 1, text: '2. 2026-12-25 1/1 3'),
          (number: 2, text: '4. 2026-12-25 1/2 5'),
          (number: 3, text: '6. 2026-12-26 2/1 7'),
          (number: 4, text: '8. 2026-12-26 2/2 9'),
          (number: null, text: 'end 10'),
        ],
      );
    });

    test('are the text an insert writes, whichever texts are there', () {
      for (final (before, after) in [('', ''), ('a', ''), ('', 'b')]) {
        final plan = planOf(
          config.copyWith(beforeSeriesText: before, afterSeriesText: after),
        );
        final values = plan.simulateCounters({'a': (value: 0, step: 1)});
        expect(
          [
            for (var i = 0; i < plan.rowCount; i++) plan.rowAt(i, values).text,
          ].join('\n'),
          plan.render(values),
          reason: '"$before" and "$after"',
        );
      }
    });

    test('an empty series has none, its texts included', () {
      final plan = planOf(config, until: DateTime(2026, 12, 24));
      expect(plan.rowCount, 0);
      expect(() => plan.rowAt(0, const []), throwsRangeError);
    });
  });

  group('placement', () {
    GeneratorInsertion place(
      String textBefore,
      String textAfter, {
      String separator = '\n',
      String series = 'a\nb',
    }) => GeneratorPlan.place(
      series: series,
      separator: separator,
      textBefore: textBefore,
      textAfter: textAfter,
    );

    test('a blank line takes the series as it is', () {
      expect(place('', ''), (text: 'a\nb', caretOffset: 3));
      expect(place('  \t', '  '), (text: 'a\nb', caretOffset: 3));
    });

    test('text before pushes it to a new line', () {
      expect(place('## Week', ''), (text: '\na\nb', caretOffset: 4));
    });

    test('text after goes below it, the caret stays on the series', () {
      expect(place('', 'tail'), (text: 'a\nb\n', caretOffset: 3));
    });

    test('text on both sides breaks on both', () {
      expect(place('head', 'tail'), (text: '\na\nb\n', caretOffset: 4));
    });

    test('a one-line separator inserts at the caret', () {
      expect(place('head ', ' tail', separator: ', ', series: 'a, b'), (
        text: 'a, b',
        caretOffset: 4,
      ));
    });

    test('a separator with a break among other characters still counts', () {
      expect(place('head', '', separator: ';\n'), (
        text: '\na\nb',
        caretOffset: 4,
      ));
    });

    test('an empty series adds no line of its own', () {
      expect(place('head', 'tail', series: ''), (text: '', caretOffset: 0));
    });
  });
}
