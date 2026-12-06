import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_check.dart';

/// The payload codec of `docs/calendar-checks-roadmap.md` §4.2: every field
/// and every enum value round-trips, every unreadable form decodes as a
/// disabled placeholder without throwing, and numbers out of range are
/// clamped. The enum names are the stored contract, so they are pinned.
void main() {
  final created = DateTime(2026, 12, 6, 10, 30);

  CalendarCheck decode(
    String payload, {
    bool enabled = true,
    String name = 'Stored',
  }) => CalendarCheck.fromRow(
    id: 'c1',
    name: name,
    payload: payload,
    enabled: enabled,
    sortOrder: 3,
    createdAt: created,
  );

  CalendarCheck roundTrip(CalendarCheck check) => CalendarCheck.fromRow(
    id: check.id,
    name: check.name,
    payload: check.encodePayload(),
    enabled: check.enabled,
    sortOrder: check.sortOrder,
    createdAt: check.createdAt,
  );

  Map<String, dynamic> payloadOf(CalendarCheck check) =>
      jsonDecode(check.encodePayload()) as Map<String, dynamic>;

  final full = CalendarCheck(
    id: 'c1',
    name: 'Legs',
    period: TargetPeriod.month,
    match: CheckMatch.any,
    rules: const [
      CheckRule(
        categoryIds: {'running', 'cardio'},
        measure: CheckMeasure.number,
        comparison: CheckComparison.atMost,
        target: 2.5,
        contains: 'legs',
        number: CheckNumber(
          mode: CheckNumberMode.pattern,
          key: r'(\d+) km',
          use: CheckNumberUse.timesAtLeast,
          threshold: 30,
        ),
      ),
      CheckRule(measure: CheckMeasure.days, target: 3),
    ],
    start: CheckStart.date,
    startDay: DateTime.utc(2026, 2, 28),
    excused: {DateTime.utc(2026, 11, 23), DateTime.utc(2025, 1, 6)},
    result: const CheckNotice(on: true, offset: 1, minute: 1200),
    reminder: const CheckNotice(on: true, offset: 2, minute: 1080),
    enabled: false,
    sortOrder: 7,
    createdAt: created,
  );

  group('the stored names', () {
    test('every enum keeps its frozen names in order', () {
      expect(CheckMatch.values.map((e) => e.name), ['all', 'any']);
      expect(CheckMeasure.values.map((e) => e.name), [
        'times',
        'days',
        'hours',
        'minutes',
        'missed',
        'tasks',
        'number',
      ]);
      expect(CheckComparison.values.map((e) => e.name), ['atLeast', 'atMost']);
      expect(CheckNumberMode.values.map((e) => e.name), ['label', 'pattern']);
      expect(CheckNumberUse.values.map((e) => e.name), [
        'total',
        'average',
        'highest',
        'lowest',
        'timesAtLeast',
        'timesAtMost',
      ]);
      expect(CheckStart.values.map((e) => e.name), [
        'firstEvent',
        'created',
        'date',
      ]);
    });

    test("the payload's keys are the record's", () {
      final json = payloadOf(full);
      expect(json.keys, {
        'v',
        'period',
        'match',
        'start',
        'startDay',
        'rules',
        'excused',
        'result',
        'reminder',
      });
      expect(json['v'], 1);
      expect(json['startDay'], '2026-02-28');
      expect(json['excused'], ['2025-01-06', '2026-11-23']);
      final rule = (json['rules'] as List).first as Map<String, dynamic>;
      expect(rule.keys, {
        'cats',
        'measure',
        'cmp',
        'target',
        'contains',
        'num',
      });
      expect(rule['cats'], ['cardio', 'running']);
      expect((rule['num'] as Map).keys, {'mode', 'key', 'use', 'threshold'});
      expect(json['result'], {'on': true, 'offset': 1, 'minute': 1200});
    });

    test('a whole-number target is written as an int', () {
      final check = full.copyWith(
        rules: const [
          CheckRule(
            target: 5.0,
            measure: CheckMeasure.number,
            number: CheckNumber(key: 'minutes', threshold: 30.0),
          ),
          CheckRule(measure: CheckMeasure.hours, target: 2.25),
        ],
      );
      final encoded = check.encodePayload();
      expect(encoded, contains('"target":5,'));
      expect(encoded, contains('"threshold":30}'));
      expect(encoded, contains('"target":2.25'));
    });

    test('a check without a start day writes null', () {
      final check = full.copyWith(
        start: CheckStart.firstEvent,
        clearStartDay: true,
      );
      expect(payloadOf(check)['startDay'], isNull);
      expect(roundTrip(check).startDay, isNull);
    });
  });

  group('round trip', () {
    test('every field survives', () {
      final back = roundTrip(full);
      expect(back, full);
      expect(back.isReadable, isTrue);
      expect(back.rules.first.number!.key, r'(\d+) km');
    });

    test('one check always writes one blob', () {
      expect(roundTrip(full).encodePayload(), full.encodePayload());
    });

    test('every enum value survives', () {
      for (final period in TargetPeriod.values) {
        final check = full.copyWith(period: period);
        expect(roundTrip(check).period, period);
      }
      for (final match in CheckMatch.values) {
        expect(roundTrip(full.copyWith(match: match)).match, match);
      }
      for (final start in CheckStart.values) {
        expect(roundTrip(full.copyWith(start: start)).start, start);
      }
      for (final measure in CheckMeasure.values) {
        final rule = CheckRule(
          measure: measure,
          number: measure == CheckMeasure.number
              ? const CheckNumber(key: 'minutes')
              : null,
        );
        expect(
          roundTrip(full.copyWith(rules: [rule])).rules.single,
          rule,
          reason: measure.name,
        );
      }
      for (final comparison in CheckComparison.values) {
        final rule = CheckRule(comparison: comparison);
        expect(roundTrip(full.copyWith(rules: [rule])).rules.single, rule);
      }
      for (final mode in CheckNumberMode.values) {
        for (final use in CheckNumberUse.values) {
          final rule = CheckRule(
            measure: CheckMeasure.number,
            number: CheckNumber(mode: mode, key: 'k', use: use),
          );
          expect(roundTrip(full.copyWith(rules: [rule])).rules.single, rule);
        }
      }
    });

    test('the row columns come from the row, not the payload', () {
      final back = decode(full.encodePayload(), name: '', enabled: true);
      expect(back.id, 'c1');
      expect(back.name, '');
      expect(back.enabled, isTrue);
      expect(back.sortOrder, 3);
      expect(back.createdAt, created);
    });

    test('notifies is either notice on', () {
      const off = CheckNotice();
      const on = CheckNotice(on: true);
      expect(full.copyWith(result: off, reminder: off).notifies, isFalse);
      expect(full.copyWith(result: on, reminder: off).notifies, isTrue);
      expect(full.copyWith(result: off, reminder: on).notifies, isTrue);
    });
  });

  group('unreadable', () {
    Map<String, dynamic> valid() => payloadOf(full);

    void expectUnreadable(String payload, String why) {
      final check = decode(payload);
      expect(check.isReadable, isFalse, reason: why);
      expect(check.enabled, isFalse, reason: why);
      expect(check.rules, isEmpty, reason: why);
      expect(check.name, 'Stored', reason: why);
      expect(check.sortOrder, 3, reason: why);
      expect(check.createdAt, created, reason: why);
    }

    test('a payload that is not a JSON object', () {
      for (final payload in ['', 'not json', '[1,2]', '"text"', 'null']) {
        expectUnreadable(payload, payload);
      }
    });

    test('a version above 1, or none', () {
      expectUnreadable(jsonEncode(valid()..['v'] = 2), 'v 2');
      expectUnreadable(jsonEncode(valid()..remove('v')), 'no v');
      expectUnreadable(jsonEncode(valid()..['v'] = '1'), 'v as text');
    });

    test('an unknown enum name anywhere', () {
      expectUnreadable(jsonEncode(valid()..['period'] = 'fortnight'), 'period');
      expectUnreadable(jsonEncode(valid()..['match'] = 'none'), 'match');
      expectUnreadable(jsonEncode(valid()..['start'] = 'later'), 'start');
      Map<String, dynamic> withRule(String key, Object? value) {
        final json = valid();
        ((json['rules'] as List).first as Map)[key] = value;
        return json;
      }

      expectUnreadable(jsonEncode(withRule('measure', 'money')), 'measure');
      expectUnreadable(jsonEncode(withRule('cmp', 'exactly')), 'cmp');
      expectUnreadable(
        jsonEncode(
          withRule('num', {'mode': 'ocr', 'key': 'k', 'use': 'total'}),
        ),
        'num mode',
      );
      expectUnreadable(
        jsonEncode(
          withRule('num', {'mode': 'label', 'key': 'k', 'use': 'median'}),
        ),
        'num use',
      );
    });

    test('no rule, or more than the most', () {
      expectUnreadable(jsonEncode(valid()..['rules'] = []), 'no rule');
      expectUnreadable(jsonEncode(valid()..remove('rules')), 'rules absent');
      final rule = (valid()['rules'] as List).last;
      expectUnreadable(
        jsonEncode(
          valid()..['rules'] = List.filled(CheckMetrics.maxRules + 1, rule),
        ),
        'five rules',
      );
      expect(
        decode(
          jsonEncode(
            valid()..['rules'] = List.filled(CheckMetrics.maxRules, rule),
          ),
        ).rules,
        hasLength(CheckMetrics.maxRules),
      );
    });

    test('a number rule without its num', () {
      final json = valid();
      ((json['rules'] as List).first as Map).remove('num');
      expectUnreadable(jsonEncode(json), 'no num');
    });

    test('a date start without a real day', () {
      expectUnreadable(jsonEncode(valid()..['startDay'] = null), 'null day');
      expectUnreadable(
        jsonEncode(valid()..['startDay'] = '2026-02-30'),
        'no such day',
      );
      expectUnreadable(
        jsonEncode(valid()..['startDay'] = '2026-2-3'),
        'not yyyy-MM-dd',
      );
    });

    test('a target that is not a number', () {
      final json = valid();
      ((json['rules'] as List).first as Map)['target'] = 'five';
      expectUnreadable(jsonEncode(json), 'target text');
    });

    test('a row the stored switch says is on still decodes off', () {
      expect(decode('{"v":2}', enabled: true).enabled, isFalse);
    });
  });

  group('lenient reads', () {
    test('an unknown extra key is ignored', () {
      final json = payloadOf(full)
        ..['someFutureKey'] = {'a': 1}
        ..['result'] = {
          'on': true,
          'offset': 1,
          'minute': 1200,
          'channel': 'x',
        };
      ((json['rules'] as List).first as Map)['weight'] = 3;

      final back = decode(jsonEncode(json));
      expect(back.isReadable, isTrue);
      expect(back.copyWith(name: 'Legs', enabled: false, sortOrder: 7), full);
    });

    test('targets, the threshold, minutes and offsets are clamped', () {
      final json = payloadOf(full)
        ..['period'] = 'week'
        ..['result'] = {'on': true, 'offset': 5, 'minute': 5000}
        ..['reminder'] = {'on': true, 'offset': 40, 'minute': -3};
      final rules = json['rules'] as List;
      (rules.first as Map)['target'] = 5000000;
      ((rules.first as Map)['num'] as Map)['threshold'] = -4;
      (rules.last as Map)['target'] = -1;

      final back = decode(jsonEncode(json));
      expect(back.isReadable, isTrue);
      expect(back.rules.first.target, CheckMetrics.targetMax);
      expect(back.rules.first.number!.threshold, 0);
      expect(back.rules.last.target, 0);
      expect(back.result.offset, CheckNotice.maxResultOffset);
      expect(back.result.minute, CheckNotice.lastMinute);
      expect(back.reminder.offset, 6, reason: "a week's last day less one");
      expect(back.reminder.minute, 0);
    });

    test("a reminder's offset is clamped to its period", () {
      for (final (period, most) in [
        (TargetPeriod.day, 0),
        (TargetPeriod.week, 6),
        (TargetPeriod.month, 30),
        (TargetPeriod.year, 30),
      ]) {
        final json = payloadOf(full)
          ..['period'] = period.name
          ..['reminder'] = {'on': true, 'offset': 400, 'minute': 0};
        expect(decode(jsonEncode(json)).reminder.offset, most);
      }
    });

    test('a missing or damaged notice is off', () {
      final json = payloadOf(full)
        ..remove('result')
        ..['reminder'] = 'loud';
      final back = decode(jsonEncode(json));
      expect(back.isReadable, isTrue);
      expect(back.result.on, isFalse);
      expect(back.reminder.on, isFalse);
      expect(back.notifies, isFalse);
    });

    test('left-out days past the most keep the newest', () {
      final first = DateTime.utc(2020);
      final days = [
        for (var i = 0; i < CheckMetrics.maxExcused + 5; i++)
          first.add(Duration(days: i)),
      ];
      final json = payloadOf(full)
        ..['excused'] = [
          for (final day in days.reversed) CalendarCheck.dayKey(day),
          'not a day',
          '2026-13-01',
        ];

      final back = decode(jsonEncode(json));
      expect(back.excused, hasLength(CheckMetrics.maxExcused));
      expect(back.excused, isNot(contains(days.first)));
      expect(back.excused, contains(days.last));
      expect(back.excused.reduce((a, b) => a.isBefore(b) ? a : b), days[5]);
    });

    test('days read as date-only UTC', () {
      final day = CalendarCheck.parseDay('2024-02-29')!;
      expect(day, DateTime.utc(2024, 2, 29));
      expect(day.isUtc, isTrue);
      expect(CalendarCheck.dayKey(DateTime.utc(987, 1, 2)), '0987-01-02');
      expect(CalendarCheck.parseDay('2023-02-29'), isNull);
      expect(CalendarCheck.parseDay(20240229), isNull);
    });
  });
}
