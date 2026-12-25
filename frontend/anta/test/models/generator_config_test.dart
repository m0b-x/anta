import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/markdown_constants.dart';
import 'package:anta/constants/settings_keys.dart';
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

    test('a count, the copies and a step stop at their ceilings', () {
      final config = GeneratorConfig.decode(
        '{"count":1001,"repeatEach":999999,"step":10000}',
      );
      expect(config.count, SettingsKeys.maxGeneratorMaxLines);
      expect(config.repeatEach, SettingsKeys.maxGeneratorMaxLines);
      expect(config.step, 9999);
    });

    test('a date format the sheet does not offer is the app\'s own', () {
      for (final format in MarkdownConstants.dateFormatChoices) {
        expect(
          GeneratorConfig.decode('{"dateFormat":"$format"}').dateFormat,
          format,
        );
      }
      for (final format in ['', ' ', 'yyyy', 'hello']) {
        expect(
          GeneratorConfig.decode('{"dateFormat":"$format"}').dateFormat,
          isNull,
          reason: '"$format"',
        );
      }
    });

    test('no weekday is written as all of them', () {
      final config = full.copyWith(weekdays: {});
      expect(config.weekdays, isEmpty);
      expect(config.toJson()['weekdays'], [1, 2, 3, 4, 5, 6, 7]);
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

    test('a counter without an id or with an unknown operation is dropped, '
        'and those behind it', () {
      for (final bad in [
        '{"counterId":""}',
        '{"counterId":"b","op":"double"}',
        '{"counterId":"b","op":""}',
        '{"counterId":"b","op":3}',
      ]) {
        expect(
          GeneratorConfig.decode(
            '{"counters":[$bad,{"counterId":"c"}]}',
          ).counters,
          isEmpty,
          reason: bad,
        );
        expect(
          GeneratorConfig.decode(
            '{"counters":[{"counterId":"a","op":"decrement"},$bad]}',
          ).counters,
          const [CounterBinding(counterId: 'a', op: CounterOp.decrement)],
          reason: bad,
        );
      }
    });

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

  test('copyWith sets every field', () {
    expect(
      GeneratorConfig.fresh.copyWith(
        beforeText: full.beforeText,
        afterText: full.afterText,
        middle: full.middle,
        count: full.count,
        repeatEach: full.repeatEach,
        step: full.step,
        unit: full.unit,
        backwards: full.backwards,
        weekdays: full.weekdays,
        dateFormat: full.dateFormat,
        numberStart: full.numberStart,
        separator: full.separator,
        beforeSeriesText: full.beforeSeriesText,
        afterSeriesText: full.afterSeriesText,
        counters: full.counters,
      ),
      full,
    );
  });

  test('each field alone makes a config another one', () {
    const fresh = GeneratorConfig.fresh;
    final changed = {
      'beforeText': fresh.copyWith(beforeText: 'a'),
      'afterText': fresh.copyWith(afterText: 'a'),
      'middle': fresh.copyWith(middle: GeneratorMiddle.none),
      'count': fresh.copyWith(count: 8),
      'repeatEach': fresh.copyWith(repeatEach: 2),
      'step': fresh.copyWith(step: 2),
      'unit': fresh.copyWith(unit: GeneratorUnit.weeks),
      'backwards': fresh.copyWith(backwards: true),
      'weekdays': fresh.copyWith(weekdays: {DateTime.monday}),
      'dateFormat': fresh.copyWith(dateFormat: 'dd.MM.yyyy'),
      'numberStart': fresh.copyWith(numberStart: 2),
      'separator': fresh.copyWith(separator: ' '),
      'beforeSeriesText': fresh.copyWith(beforeSeriesText: 'a'),
      'afterSeriesText': fresh.copyWith(afterSeriesText: 'a'),
      'counters': fresh.copyWith(
        counters: const [CounterBinding(counterId: 'a')],
      ),
    };
    expect(changed, hasLength(fresh.props.length));
    for (final MapEntry(key: field, value: config) in changed.entries) {
      expect(config, isNot(fresh), reason: field);
    }
  });

  test('copyWith holds the numbers to their ranges', () {
    for (final (raw, count, each, step) in [
      (-1, 1, 1, 1),
      (0, 1, 1, 1),
      (1000, 1000, 1000, 1000),
      (99999, 1000, 1000, 9999),
    ]) {
      final config = full.copyWith(count: raw, repeatEach: raw, step: raw);
      expect(config.count, count, reason: '$raw');
      expect(config.repeatEach, each, reason: '$raw');
      expect(config.step, step, reason: '$raw');
    }
  });

  test('the collections are copies nothing can change', () {
    final weekdays = {DateTime.monday};
    final counters = [
      for (final id in ['a', 'b', 'c']) CounterBinding(counterId: id),
    ];
    final config = full.copyWith(weekdays: weekdays, counters: counters);
    weekdays.add(DateTime.sunday);
    counters.clear();
    expect(config.weekdays, {DateTime.monday});
    expect(config.counters, const [
      CounterBinding(counterId: 'a'),
      CounterBinding(counterId: 'b'),
    ]);
    for (final copy in [config, GeneratorConfig.decode(full.encode())]) {
      expect(() => copy.weekdays.add(2), throwsUnsupportedError);
      expect(() => copy.counters.clear(), throwsUnsupportedError);
    }
  });

  test('the date formats on offer', () {
    expect(MarkdownConstants.dateFormatChoices, [
      'MMMM d, yyyy',
      'MMM d, yyyy',
      'd MMMM yyyy',
      'd MMM yyyy',
      'yyyy-MM-dd',
      'dd/MM/yyyy',
      'MM/dd/yyyy',
      'dd.MM.yyyy',
      'EEEE d MMMM yyyy',
      'EEEE, MMMM d, yyyy',
      'EEE, MMM d, yyyy',
      'd/M/yy',
    ]);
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

  test('requests are equal by their calendar days', () {
    final request = GeneratorRequest(
      config: full,
      start: DateTime(2026, 12, 25),
      until: DateTime(2026, 12, 31),
    );
    expect(
      GeneratorRequest(
        config: full,
        start: DateTime(2026, 12, 25, 9),
        until: DateTime.utc(2026, 12, 31, 23, 59),
      ),
      request,
    );
    expect(request.copyWith(start: DateTime(2026, 12, 26)), isNot(request));
    expect(request.copyWith(until: DateTime(2027, 1, 1)), isNot(request));
    expect(request.copyWith(clearUntil: true), isNot(request));
    expect(request.copyWith(config: GeneratorConfig.fresh), isNot(request));
  });
}
