import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/generator_config.dart';

void main() {
  const full = GeneratorConfig(
    beforeText: '- [ ] ',
    afterText: ' {c1}',
    middle: GeneratorMiddle.number,
    count: 12,
    repeatEach: 3,
    step: 2,
    unit: GeneratorUnit.months,
    backwards: true,
    weekdays: {DateTime.friday, DateTime.monday},
    dateFormat: 'dd.MM.yyyy',
    numberStart: 40,
    separator: ', ',
    beforeSeriesText: '## Plan\n',
    afterSeriesText: '\n---',
    counters: [
      CounterBinding(counterId: 'a'),
      CounterBinding(counterId: 'b', op: CounterOp.keep),
    ],
  );

  test('a fresh config is a week of days, one line each', () {
    const fresh = GeneratorConfig.fresh;
    expect(fresh.middle, GeneratorMiddle.date);
    expect(fresh.count, 7);
    expect(fresh.repeatEach, 1);
    expect(fresh.step, 1);
    expect(fresh.unit, GeneratorUnit.days);
    expect(fresh.backwards, isFalse);
    expect(fresh.weekdays, {1, 2, 3, 4, 5, 6, 7});
    expect(fresh.dateFormat, isNull);
    expect(fresh.numberStart, 1);
    expect(fresh.separator, '\n');
    expect(
      [
        fresh.beforeText,
        fresh.afterText,
        fresh.beforeSeriesText,
        fresh.afterSeriesText,
      ],
      ['', '', '', ''],
    );
    expect(fresh.counters, isEmpty);
  });

  group('JSON', () {
    test('every field comes back', () {
      expect(GeneratorConfig.decode(full.encode()), full);
      expect(
        GeneratorConfig.decode(GeneratorConfig.fresh.encode()),
        GeneratorConfig.fresh,
      );
    });

    test(
      'missing fields read as a fresh sheet\'s, unknown ones as nothing',
      () {
        expect(GeneratorConfig.decode('{}'), GeneratorConfig.fresh);
        expect(
          GeneratorConfig.decode('{"count":3,"zeroPadding":2}'),
          const GeneratorConfig(count: 3),
        );
      },
    );

    test('a value of another type or outside its set is the default', () {
      final config = GeneratorConfig.decode(
        '{"beforeText":5,"middle":"roman","unit":"decades","count":"many",'
        '"backwards":"yes","weekdays":"mon","dateFormat":7,"separator":null,'
        '"counters":{"a":1}}',
      );
      expect(config, GeneratorConfig.fresh);
    });

    test('numbers below one are clamped to it', () {
      final config = GeneratorConfig.decode(
        '{"count":0,"repeatEach":-3,"step":0}',
      );
      expect(config.count, 1);
      expect(config.repeatEach, 1);
      expect(config.step, 1);
    });

    test('the number\'s start is held to its range', () {
      for (final (raw, read) in [(-3, 0), (0, 0), (1000000, 999999)]) {
        expect(
          GeneratorConfig.decode('{"numberStart":$raw}').numberStart,
          read,
        );
        expect(full.copyWith(numberStart: raw).numberStart, read);
      }
    });

    test('weekdays keep the real ones, and none is all of them', () {
      expect(GeneratorConfig.decode('{"weekdays":[0,5,8,"1"]}').weekdays, {5});
      for (final none in ['[]', '[0,9]']) {
        expect(
          GeneratorConfig.decode('{"weekdays":$none}').weekdays,
          GeneratorConfig.everyWeekday,
        );
      }
    });

    test(
      'at most two counters, none moved into an unreadable one\'s place',
      () {
        expect(
          GeneratorConfig.decode(
            '{"counters":[{"counterId":"a","op":"keep"},{"counterId":"b"},'
            '{"counterId":"c"}]}',
          ).counters,
          const [
            CounterBinding(counterId: 'a', op: CounterOp.keep),
            CounterBinding(counterId: 'b'),
          ],
        );
        expect(
          GeneratorConfig.decode(
            '{"counters":[{"op":"keep"},{"counterId":"b"}]}',
          ).counters,
          isEmpty,
        );
      },
    );

    test('a string that is no JSON object throws', () {
      expect(() => GeneratorConfig.decode('{not json'), throwsFormatException);
      expect(() => GeneratorConfig.decode('[]'), throwsA(isA<TypeError>()));
    });
  });

  test('copyWith keeps the rest and can return to the app\'s format', () {
    expect(full.copyWith(), full);
    expect(full.copyWith(count: 2).count, 2);
    expect(full.copyWith(count: 2).copyWith(count: 12), full);
    expect(full.copyWith(clearDateFormat: true).dateFormat, isNull);
  });

  test('a request can drop its end', () {
    final request = GeneratorRequest(
      config: full,
      start: DateTime(2026, 12, 25),
      until: DateTime(2026, 12, 31),
    );
    expect(request.copyWith(), request);
    expect(
      request.copyWith(clearUntil: true),
      GeneratorRequest(config: full, start: DateTime(2026, 12, 25)),
    );
  });
}
