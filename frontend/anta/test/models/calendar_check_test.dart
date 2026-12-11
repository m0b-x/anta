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

    test('a version above the one this build writes, or none', () {
      expectUnreadable(
        jsonEncode(valid()..['v'] = CalendarCheck.payloadVersion + 1),
        'v ${CalendarCheck.payloadVersion + 1}',
      );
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

    Map<String, dynamic> withRule(
      String key,
      Object? value, {
      bool remove = false,
    }) {
      final json = valid();
      final rule = (json['rules'] as List).first as Map;
      if (remove) {
        rule.remove(key);
      } else {
        rule[key] = value;
      }
      return json;
    }

    Map<String, dynamic> withNum(
      String key,
      Object? value, {
      bool remove = false,
    }) {
      final json = valid();
      final number = ((json['rules'] as List).first as Map)['num'] as Map;
      if (remove) {
        number.remove(key);
      } else {
        number[key] = value;
      }
      return json;
    }

    test('a version of 0 or below', () {
      expectUnreadable(jsonEncode(valid()..['v'] = 0), 'v 0');
      expectUnreadable(jsonEncode(valid()..['v'] = -1), 'v -1');
    });

    test('a required field missing', () {
      expectUnreadable(jsonEncode(valid()..remove('match')), 'match');
      expectUnreadable(jsonEncode(valid()..remove('period')), 'period');
      expectUnreadable(jsonEncode(valid()..remove('start')), 'start');
      for (final key in ['cats', 'measure', 'cmp', 'target']) {
        expectUnreadable(jsonEncode(withRule(key, null, remove: true)), key);
      }
      for (final key in ['mode', 'key', 'use']) {
        expectUnreadable(
          jsonEncode(withNum(key, null, remove: true)),
          'num.$key',
        );
      }
    });

    test('categories that are not a list of non-empty strings', () {
      expectUnreadable(jsonEncode(withRule('cats', 'cardio')), 'a string');
      expectUnreadable(jsonEncode(withRule('cats', ['cardio', 5])), 'a number');
      expectUnreadable(jsonEncode(withRule('cats', ['cardio', ''])), 'empty');
      expectUnreadable(
        jsonEncode(withRule('cats', ['cardio', null])),
        'a null entry',
      );
    });

    test('a filter, a num or a threshold of the wrong type', () {
      expectUnreadable(jsonEncode(withRule('contains', 5)), 'contains');
      expectUnreadable(jsonEncode(withRule('num', 'label')), 'num');
      expectUnreadable(jsonEncode(withNum('key', 3)), 'num.key');
      expectUnreadable(jsonEncode(withNum('threshold', '30')), 'threshold');
    });

    test('a notice, or a field of one, of the wrong type', () {
      for (final notice in ['result', 'reminder']) {
        expectUnreadable(jsonEncode(valid()..[notice] = 'loud'), notice);
        for (final (key, value) in [
          ('on', 'yes'),
          ('on', 1),
          ('offset', '1'),
          ('offset', 1.5),
          ('minute', '1200'),
          ('minute', 1200.5),
        ]) {
          final json = valid();
          (json[notice] as Map)[key] = value;
          expectUnreadable(jsonEncode(json), '$notice.$key $value');
        }
      }
    });

    test('left-out days that are not a list of days', () {
      expectUnreadable(
        jsonEncode(valid()..['excused'] = '2026-11-23'),
        'a string',
      );
      for (final entry in ['not a day', '2026-13-01', '2026-2-3', 20261123]) {
        expectUnreadable(
          jsonEncode(valid()..['excused'] = ['2026-11-23', entry]),
          'entry $entry',
        );
      }
    });

    test('a start day that is not a day, whatever the start', () {
      for (final day in ['tomorrow', 20260228, '2026-02-30']) {
        expectUnreadable(
          jsonEncode(
            valid()
              ..['start'] = 'firstEvent'
              ..['startDay'] = day,
          ),
          'startDay $day',
        );
      }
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
        (TargetPeriod.month, 27),
        (TargetPeriod.year, 30),
      ]) {
        expect(CheckNotice.maxReminderOffset(period), most);
        final json = payloadOf(full)
          ..['period'] = period.name
          ..['reminder'] = {'on': true, 'offset': 400, 'minute': 0};
        expect(decode(jsonEncode(json)).reminder.offset, most);
      }
    });

    test("a month's reminder stored at 28, 29 or 30 reads 27, February's "
        'last day less one (AH); a year keeps 30', () {
      for (final stored in [28, 29, 30]) {
        final json = payloadOf(full)
          ..['period'] = TargetPeriod.month.name
          ..['reminder'] = {'on': true, 'offset': stored, 'minute': 0};
        expect(decode(jsonEncode(json)).reminder.offset, 27, reason: '$stored');
      }
      final json = payloadOf(full)
        ..['period'] = TargetPeriod.year.name
        ..['reminder'] = {'on': true, 'offset': 30, 'minute': 0};
      expect(decode(jsonEncode(json)).reminder.offset, 30);
    });

    test('a missing notice is off', () {
      final json = payloadOf(full)
        ..remove('result')
        ..['reminder'] = null;
      final back = decode(jsonEncode(json));
      expect(back.isReadable, isTrue);
      expect(back.result.on, isFalse);
      expect(back.reminder.on, isFalse);
      expect(back.notifies, isFalse);
    });

    test("a notice's missing fields take their defaults", () {
      final json = payloadOf(full)
        ..['result'] = <String, Object?>{}
        ..['reminder'] = {'on': true, 'offset': null};
      final back = decode(jsonEncode(json));
      expect(back.isReadable, isTrue);
      expect(back.result, const CheckNotice());
      expect(back.reminder, const CheckNotice(on: true));
    });

    test('the optional fields take their defaults when absent', () {
      final json = payloadOf(full)
        ..['start'] = 'firstEvent'
        ..remove('startDay')
        ..remove('excused');
      final rule = (json['rules'] as List).first as Map;
      rule.remove('contains');
      (rule['num'] as Map).remove('threshold');
      final last = (json['rules'] as List).last as Map;
      last['cats'] = [];
      last['contains'] = null;

      final back = decode(jsonEncode(json));
      expect(back.isReadable, isTrue);
      expect(back.startDay, isNull);
      expect(back.excused, isEmpty);
      expect(back.rules.first.contains, '');
      expect(back.rules.first.number!.threshold, 0);
      expect(back.rules.last.categoryIds, isEmpty, reason: 'every category');
      expect(back.rules.last.contains, '');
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

  // An editor's Save lands on the check as it is now, field by field (EH):
  // [full] is the draft the form opened with, [stored] the check as the
  // store holds it at the Save, [changed] a draft with every unit changed.
  group('landOn, Every and the rules as a pair (EL)', () {
    CheckRule days(int target) =>
        CheckRule(measure: CheckMeasure.days, target: target.toDouble());
    final monthly = CalendarCheck(
      id: 'c1',
      period: TargetPeriod.month,
      rules: [days(10)],
      createdAt: DateTime(2025),
    );

    test('a pair the period cannot take lands as the form\'s: month and 20, '
        'never a week asking for 20 days', () {
      final weekly = monthly.copyWith(period: TargetPeriod.week);
      final draft = monthly.copyWith(rules: [days(20)]);
      final landed = draft.landOn(weekly, from: monthly);
      expect(landed.period, TargetPeriod.month);
      expect(landed.rules, [days(20)]);
    });

    test('the same the other way: Every changed here, the target raised '
        'elsewhere past what the form\'s period holds', () {
      final opened = monthly.copyWith(rules: [days(5)]);
      final raised = opened.copyWith(rules: [days(20)]);
      final draft = opened.copyWith(period: TargetPeriod.week);
      final landed = draft.landOn(raised, from: opened);
      expect(landed.period, TargetPeriod.week);
      expect(landed.rules, [days(5)]);
    });

    test('a pair the period can take lands field by field, as EH', () {
      final weekly = monthly.copyWith(period: TargetPeriod.week);
      final draft = monthly.copyWith(rules: [days(5)]);
      final landed = draft.landOn(weekly, from: monthly);
      expect(landed.period, TargetPeriod.week);
      expect(landed.rules, [days(5)]);
    });

    test('a form\'s pair the period cannot take either lands field by '
        'field', () {
      final weekly = monthly.copyWith(period: TargetPeriod.week);
      final draft = monthly.copyWith(rules: [days(40)]);
      final landed = draft.landOn(weekly, from: monthly);
      expect(landed.period, TargetPeriod.week);
      expect(landed.rules, [days(40)]);
    });

    test('a rule that counts no days, or exactly the days its period holds, '
        'is taken: it lands field by field', () {
      final weekly = monthly.copyWith(period: TargetPeriod.week);
      const times = CheckRule(measure: CheckMeasure.times, target: 20);
      final counted = monthly
          .copyWith(rules: [times])
          .landOn(weekly, from: monthly);
      expect(counted.period, TargetPeriod.week);
      expect(counted.rules, [times]);
      final full = monthly
          .copyWith(rules: [days(7)])
          .landOn(weekly, from: monthly);
      expect(full.period, TargetPeriod.week);
      expect(full.rules, [days(7)]);
    });

    test('the reminder lands under the pair\'s period', () {
      final weekly = monthly.copyWith(
        period: TargetPeriod.week,
        reminder: const CheckNotice(on: true, offset: 6),
      );
      final opened = monthly.copyWith(
        reminder: const CheckNotice(on: true, offset: 6),
      );
      final draft = opened.copyWith(rules: [days(20)]);
      final landed = draft.landOn(weekly, from: opened);
      expect(landed.period, TargetPeriod.month);
      expect(landed.reminder, const CheckNotice(on: true, offset: 6));
    });
  });

  group('landOn (EH)', () {
    final stored = CalendarCheck(
      id: 'c1',
      name: 'Remote',
      period: TargetPeriod.year,
      match: CheckMatch.any,
      rules: const [
        CheckRule(categoryIds: {'swim'}, target: 4),
      ],
      startDay: DateTime.utc(2025, 5, 5),
      excused: {DateTime.utc(2026, 10, 5)},
      result: const CheckNotice(minute: 600),
      reminder: const CheckNotice(offset: 9, minute: 700),
      sortOrder: 2,
      createdAt: DateTime(2025),
    );
    final changed = CalendarCheck(
      id: 'c1',
      name: 'Mine',
      period: TargetPeriod.week,
      every: 2,
      once: true,
      rules: const [CheckRule(measure: CheckMeasure.hours, target: 6)],
      start: CheckStart.date,
      startDay: DateTime.utc(2026, 12, 1),
      endDay: DateTime.utc(2027, 2, 28),
      excused: {DateTime.utc(2026, 1, 5)},
      result: const CheckNotice(on: true, minute: 900),
      reminder: const CheckNotice(on: true, offset: 5, minute: 900),
      enabled: false,
      sortOrder: 11,
      createdAt: DateTime(2027),
    );

    // [CalendarCheck.props] in order. The edited units are the form's, the
    // kept fields everything the form never shows.
    const fields = [
      'id',
      'name',
      'period',
      'every',
      'once',
      'match',
      'rules',
      'start',
      'startDay',
      'endDay',
      'excused',
      'result',
      'reminder',
      'enabled',
      'sortOrder',
      'createdAt',
    ];
    const edited = {
      'name',
      'period',
      'every',
      'once',
      'match',
      'rules',
      'start',
      'startDay',
      'endDay',
      'result',
      'reminder',
    };
    const kept = {'id', 'excused', 'enabled', 'sortOrder', 'createdAt'};

    test('every field is named, edited or kept: a field the model gains '
        'fails here until landOn puts it on one side', () {
      expect(
        full.props,
        hasLength(fields.length),
        reason:
            'CalendarCheck gained a field: name it in landOn, edited or '
            'kept, and in these lists',
      );
      expect({...edited, ...kept}, fields.toSet());
      expect(edited.intersection(kept), isEmpty);
      for (var i = 1; i < fields.length; i++) {
        expect(
          changed.props[i],
          isNot(stored.props[i]),
          reason: '${fields[i]} tells the two sides apart',
        );
      }

      final landed = changed.landOn(stored, from: full);
      for (var i = 0; i < fields.length; i++) {
        expect(
          landed.props[i],
          edited.contains(fields[i]) ? changed.props[i] : stored.props[i],
          reason: fields[i],
        );
      }
      expect(landed.isReadable, isTrue);
    });

    test('an untouched draft lands as the store holds it', () {
      expect(full.landOn(stored, from: full), stored);
    });

    group('each unit is the draft\'s when changed, the store\'s when not', () {
      final units = <String, CalendarCheck Function(CalendarCheck)>{
        'the name': (c) => c.copyWith(name: 'Mine'),
        'Every': (c) => c.copyWith(period: TargetPeriod.week),
        'Kept when': (c) => c.copyWith(match: CheckMatch.all),
        'the rules': (c) => c.copyWith(
          rules: const [CheckRule(measure: CheckMeasure.hours, target: 6)],
        ),
        'the start': (c) =>
            c.copyWith(start: CheckStart.created, clearStartDay: true),
        'its day alone': (c) => c.copyWith(startDay: DateTime.utc(2026, 3, 1)),
        'the Result': (c) => c.copyWith(result: const CheckNotice()),
        'the Reminder': (c) => c.copyWith(
          reminder: const CheckNotice(on: true, offset: 2, minute: 600),
        ),
      };
      // The same check the store holds, every unit its own: what the draft
      // did not change must come out as this.
      final remote = full.copyWith(
        name: 'Remote',
        match: CheckMatch.any,
        rules: const [CheckRule(target: 9)],
        start: CheckStart.firstEvent,
        result: const CheckNotice(on: true, minute: 60),
        reminder: const CheckNotice(on: true, offset: 1, minute: 60),
      );

      for (final MapEntry(key: unit, value: change) in units.entries) {
        test(unit, () {
          final draft = change(full);
          final landed = draft.landOn(remote, from: full);
          final expected = switch (unit) {
            'the name' => remote.copyWith(name: draft.name),
            // FL: under a start that is not a date the day lands with
            // Repeats, and a calendar repeat counts from none.
            'Every' => remote.copyWith(
              period: draft.period,
              clearStartDay: true,
            ),
            'Kept when' => remote.copyWith(match: draft.match),
            'the rules' => remote.copyWith(rules: draft.rules),
            'the start' => remote.copyWith(
              start: draft.start,
              clearStartDay: true,
            ),
            'its day alone' => remote.copyWith(
              start: draft.start,
              startDay: draft.startDay,
            ),
            'the Result' => remote.copyWith(result: draft.result),
            _ => remote.copyWith(reminder: draft.reminder),
          };
          expect(landed, expected);
        });
      }
    });

    test('what the form never shows is always the store\'s, the draft\'s '
        'copy of it older', () {
      final paused = full.copyWith(
        excused: {DateTime.utc(2026, 11, 30)},
        enabled: true,
        sortOrder: 0,
      );
      final draft = full.copyWith(name: 'Mine');
      final landed = draft.landOn(paused, from: full);
      expect(landed.excused, paused.excused);
      expect(landed.enabled, isTrue);
      expect(landed.sortOrder, 0);
      expect(landed.createdAt, paused.createdAt);
      expect(landed.name, 'Mine');
    });

    test('both sides changed one unit: the editor\'s wins', () {
      final draft = full.copyWith(
        name: 'Mine',
        result: const CheckNotice(on: true, minute: 1),
      );
      final remote = full.copyWith(
        name: 'Remote',
        result: const CheckNotice(on: true, offset: 1, minute: 2),
      );
      final landed = draft.landOn(remote, from: full);
      expect(landed.name, 'Mine');
      expect(landed.result, draft.result);
    });

    test('a reminder taken from the draft is clamped under a period that '
        'came from the store', () {
      final monthly = full.copyWith(
        reminder: const CheckNotice(on: true, offset: 20, minute: 1080),
      );
      final draft = monthly.copyWith(
        reminder: const CheckNotice(on: true, offset: 20, minute: 600),
      );
      final weekly = monthly.copyWith(period: TargetPeriod.week);
      final landed = draft.landOn(weekly, from: monthly);
      expect(landed.period, TargetPeriod.week);
      expect(
        landed.reminder,
        CheckNotice(
          on: true,
          offset: CheckNotice.maxReminderOffset(TargetPeriod.week),
          minute: 600,
        ),
      );
    });

    test('a changed period alone leaves the reminder the store\'s, clamped '
        'under the new period', () {
      final monthly = full.copyWith(
        reminder: const CheckNotice(on: true, offset: 20, minute: 1080),
      );
      // The editor's draft: Every set to week, the reminder clamped (CH).
      final draft = monthly.copyWith(
        period: TargetPeriod.week,
        reminder: monthly.reminder.reminderWithin(TargetPeriod.week),
      );
      final remote = monthly.copyWith(
        reminder: const CheckNotice(offset: 10, minute: 1080),
      );
      final landed = draft.landOn(remote, from: monthly);
      expect(landed.period, TargetPeriod.week);
      expect(
        landed.reminder,
        CheckNotice(
          offset: CheckNotice.maxReminderOffset(TargetPeriod.week),
          minute: 1080,
        ),
        reason: 'switched off elsewhere, and the user never touched it',
      );
    });

    // A reminder at the opened period's ceiling, Every widened and the days
    // raised in the same edit: compared under the narrower ceiling the two
    // read alike, and the store's days were written in place of the user's.
    test('a reminder set in the form lands whatever Every was and became, '
        'never the store\'s in its place', () {
      for (final opened in TargetPeriod.values) {
        for (final chosen in TargetPeriod.values) {
          for (final stood in {0, CheckNotice.maxReminderOffset(opened)}) {
            final base = full.copyWith(
              period: opened,
              reminder: CheckNotice(on: true, offset: stood, minute: 1080),
            );
            final most = CheckNotice.maxReminderOffset(chosen);
            for (var days = 0; days <= most; days++) {
              final set = CheckNotice(on: true, offset: days, minute: 1080);
              if (set == base.reminder.reminderWithin(chosen)) continue;
              final draft = base.copyWith(period: chosen, reminder: set);
              expect(
                draft.landOn(base, from: base).reminder,
                set,
                reason:
                    '${opened.name} at $stood days, then ${chosen.name} '
                    'at $days',
              );
            }
          }
        }
      }
    });

    test('a reminder left alone stays the store\'s under every pair of '
        'periods, clamped under the one that lands', () {
      for (final opened in TargetPeriod.values) {
        for (final chosen in TargetPeriod.values) {
          final base = full.copyWith(
            period: opened,
            reminder: CheckNotice(
              on: true,
              offset: CheckNotice.maxReminderOffset(opened),
              minute: 1080,
            ),
          );
          // The form's draft: Every changed, the reminder clamped (CH).
          final draft = base.copyWith(
            period: chosen,
            reminder: base.reminder.reminderWithin(chosen),
          );
          final remote = base.copyWith(
            reminder: const CheckNotice(offset: 1, minute: 420),
          );
          final landed = draft.landOn(remote, from: base);
          expect(
            landed.reminder,
            remote.reminder.reminderWithin(landed.period),
            reason: '${opened.name} to ${chosen.name}',
          );
        }
      }
    });
  });
}
