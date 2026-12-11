import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_check.dart';

/// Custom timeframes in the model (`docs/calendar-checks-roadmap.md`
/// §11.3.1, EY–FH): a check that uses none of the new fields keeps its
/// version-1 bytes, a version-2 payload round-trips and refuses what no
/// form would save, a period's kind travels as a `PeriodShape`, and an
/// editor's Save lands Repeats, Counts from and Until as three units.
void main() {
  final created = DateTime(2026, 12, 6, 10, 30);

  // Literal strings from the version-1 encoder, taken before the model
  // gained a field: a check that uses nothing new writes them byte for byte
  // (EY), so an older build re-encodes it unchanged.
  group('version-1 bytes are pinned', () {
    test('the default weekly check with one rule', () {
      final check = CalendarCheck(
        id: 'p1',
        rules: const [CheckRule()],
        createdAt: created,
      );
      expect(
        check.encodePayload(),
        '{"v":1,"period":"week","match":"all","start":"firstEvent",'
        '"startDay":null,"rules":[{"cats":[],"measure":"times",'
        '"cmp":"atLeast","target":1,"contains":""}],"excused":[],'
        '"result":{"on":false,"offset":0,"minute":540},'
        '"reminder":{"on":false,"offset":0,"minute":540}}',
      );
    });

    test('a monthly check from a date, with left-out days, both notices on '
        'and a number rule', () {
      final check = CalendarCheck(
        id: 'p2',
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
        ],
        start: CheckStart.date,
        startDay: DateTime.utc(2026, 2, 28),
        excused: {DateTime.utc(2026, 11, 23), DateTime.utc(2025, 1, 6)},
        result: const CheckNotice(on: true, offset: 1, minute: 1200),
        reminder: const CheckNotice(on: true, offset: 2, minute: 1080),
        createdAt: created,
      );
      expect(
        check.encodePayload(),
        '{"v":1,"period":"month","match":"any","start":"date",'
        '"startDay":"2026-02-28","rules":[{"cats":["cardio","running"],'
        '"measure":"number","cmp":"atMost","target":2.5,"contains":"legs",'
        r'"num":{"mode":"pattern","key":"(\\d+) km","use":"timesAtLeast",'
        '"threshold":30}}],"excused":["2025-01-06","2026-11-23"],'
        '"result":{"on":true,"offset":1,"minute":1200},'
        '"reminder":{"on":true,"offset":2,"minute":1080}}',
      );
    });

    test('a yearly check with several rules', () {
      final check = CalendarCheck(
        id: 'p3',
        period: TargetPeriod.year,
        rules: const [
          CheckRule(categoryIds: {'swim'}, target: 40),
          CheckRule(measure: CheckMeasure.days, target: 100),
          CheckRule(
            measure: CheckMeasure.hours,
            comparison: CheckComparison.atMost,
            target: 120.5,
          ),
        ],
        start: CheckStart.created,
        reminder: const CheckNotice(on: true, offset: 30, minute: 540),
        createdAt: created,
      );
      expect(
        check.encodePayload(),
        '{"v":1,"period":"year","match":"all","start":"created",'
        '"startDay":null,"rules":[{"cats":["swim"],"measure":"times",'
        '"cmp":"atLeast","target":40,"contains":""},{"cats":[],'
        '"measure":"days","cmp":"atLeast","target":100,"contains":""},'
        '{"cats":[],"measure":"hours","cmp":"atMost","target":120.5,'
        '"contains":""}],"excused":[],'
        '"result":{"on":false,"offset":0,"minute":540},'
        '"reminder":{"on":true,"offset":30,"minute":540}}',
      );
    });
  });

  CalendarCheck decode(String payload) => CalendarCheck.fromRow(
    id: 'c1',
    name: 'Stored',
    payload: payload,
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

  CheckRule days(int target) =>
      CheckRule(measure: CheckMeasure.days, target: target);

  // A monthly check from a date with everything of version 1 set.
  final base = CalendarCheck(
    id: 'c1',
    name: 'Legs',
    period: TargetPeriod.month,
    match: CheckMatch.any,
    rules: [const CheckRule(target: 4), days(3)],
    start: CheckStart.date,
    startDay: DateTime.utc(2026, 2, 28),
    excused: {DateTime.utc(2026, 11, 1)},
    result: const CheckNotice(on: true, minute: 1200),
    reminder: const CheckNotice(on: true, offset: 20, minute: 1080),
    sortOrder: 3,
    createdAt: created,
  );

  group('version 2 round trips', () {
    void expectRoundTrip(CalendarCheck check, Map<String, Object> keys) {
      final json = payloadOf(check);
      expect(json['v'], 2);
      expect(json.keys.toList().sublist(9), keys.keys.toList());
      for (final MapEntry(:key, :value) in keys.entries) {
        expect(json[key], value, reason: key);
      }
      final back = roundTrip(check);
      expect(back.isReadable, isTrue);
      expect(back, check);
      expect(back.encodePayload(), check.encodePayload());
    }

    test('every alone', () {
      expectRoundTrip(base.copyWith(every: 3), {'every': 3});
    });

    test('a last day alone', () {
      expectRoundTrip(base.copyWith(endDay: DateTime.utc(2027, 3, 14)), {
        'endDay': '2027-03-14',
      });
    });

    test('a one-time timeframe', () {
      expectRoundTrip(
        base.copyWith(once: true, endDay: DateTime.utc(2026, 5, 28)),
        {'once': true, 'endDay': '2026-05-28'},
      );
    });

    test('all three with every older field, the keys after the reminder', () {
      expectRoundTrip(
        base.copyWith(
          period: TargetPeriod.week,
          every: 2,
          once: true,
          endDay: DateTime.utc(2026, 4, 30),
        ),
        {'every': 2, 'once': true, 'endDay': '2026-04-30'},
      );
      expectRoundTrip(
        base.copyWith(
          period: TargetPeriod.year,
          every: 2,
          start: CheckStart.firstEvent,
          endDay: DateTime.utc(2030, 12, 31),
        ),
        {'every': 2, 'endDay': '2030-12-31'},
      );
    });

    test('a check set back to nothing new writes version 1 again', () {
      final custom = base.copyWith(every: 4, endDay: DateTime.utc(2027));
      final back = custom.copyWith(every: 1, clearEndDay: true);
      expect(payloadOf(back)['v'], 1);
      expect(back.encodePayload(), base.encodePayload());
    });
  });

  group('version 2 reads', () {
    Map<String, dynamic> once() =>
        payloadOf(base.copyWith(once: true, endDay: DateTime.utc(2026, 5, 28)));

    void expectUnreadable(Map<String, dynamic> json, String why) {
      final check = decode(jsonEncode(json));
      expect(check.isReadable, isFalse, reason: why);
      expect(check.enabled, isFalse, reason: why);
      expect(check.rules, isEmpty, reason: why);
    }

    test('a key of the wrong type is unreadable', () {
      for (final value in ['two', 2.5, true]) {
        expectUnreadable(once()..['every'] = value, 'every $value');
      }
      for (final value in ['yes', 1]) {
        expectUnreadable(once()..['once'] = value, 'once $value');
      }
      for (final value in ['2026-05-32', '2026-5-28', 20260528]) {
        expectUnreadable(once()..['endDay'] = value, 'endDay $value');
      }
    });

    test('a one-time check without both days, from another start than a '
        'date, or ending before it begins is unreadable', () {
      expectUnreadable(once()..remove('endDay'), 'no endDay');
      expectUnreadable(once()..['endDay'] = null, 'endDay null');
      expectUnreadable(
        once()
          ..['start'] = 'firstEvent'
          ..['startDay'] = null,
        'no startDay',
      );
      expectUnreadable(once()..['start'] = 'created', 'a created start');
      expectUnreadable(once()..['start'] = 'firstEvent', 'a first-event start');
      expectUnreadable(once()..['endDay'] = '2026-02-27', 'before its first');
      expect(
        decode(jsonEncode(once()..['endDay'] = '2026-02-28')).shape.onceDays,
        1,
        reason: 'one day, first and last the same',
      );
    });

    test('a one-time timeframe longer than onceMaxDays is unreadable', () {
      Map<String, dynamic> lasting(int days) => payloadOf(
        base.copyWith(once: true, endDay: DateTime.utc(2026, 2, 28 + days - 1)),
      );
      final longest = decode(jsonEncode(lasting(CheckMetrics.onceMaxDays)));
      expect(longest.isReadable, isTrue);
      expect(longest.shape.onceDays, CheckMetrics.onceMaxDays);
      expectUnreadable(lasting(CheckMetrics.onceMaxDays + 1), 'one day more');
      expectUnreadable(
        once()
          ..['startDay'] = '0001-01-01'
          ..['endDay'] = '9999-12-31',
        'eight thousand years',
      );
    });

    test('absent keys take their defaults', () {
      final json = payloadOf(base.copyWith(endDay: DateTime.utc(2027)))
        ..['once'] = null
        ..['every'] = null;
      final back = decode(jsonEncode(json));
      expect(back.isReadable, isTrue);
      expect(back.every, 1);
      expect(back.once, isFalse);
      expect(back.endDay, DateTime.utc(2027));
      final plain = decode(jsonEncode(payloadOf(base)..['v'] = 2));
      expect(plain.isReadable, isTrue);
      expect(plain.copyWith(name: 'Legs'), base);
    });

    test('a repeating check whose last day is before its start, and a custom '
        'length without a start day, are read (FH)', () {
      final ended = base.copyWith(endDay: DateTime.utc(2026, 1, 1));
      expect(roundTrip(ended), ended);
      final unanchored = base.copyWith(
        every: 3,
        start: CheckStart.firstEvent,
        clearStartDay: true,
      );
      final back = roundTrip(unanchored);
      expect(back.isReadable, isTrue);
      expect(back, unanchored);
      expect(back.shape, const CheckShape(unit: TargetPeriod.month, every: 3));
    });

    test('a version-1 payload never reads the three keys', () {
      final json = payloadOf(base)
        ..['every'] = 3
        ..['once'] = true
        ..['endDay'] = '2027-01-01';
      final back = decode(jsonEncode(json));
      expect(back.isReadable, isTrue);
      expect(back.copyWith(name: 'Legs'), base);
      final odd = payloadOf(base)
        ..['every'] = 'x'
        ..['once'] = 3
        ..['endDay'] = 'soon';
      expect(decode(jsonEncode(odd)).copyWith(name: 'Legs'), base);
    });

    test("every out of its unit's range is clamped", () {
      for (final (period, stored, read) in [
        (TargetPeriod.day, 5000, CheckMetrics.everyMaxDays),
        (TargetPeriod.week, 500, CheckMetrics.everyMaxWeeks),
        (TargetPeriod.month, 500, CheckMetrics.everyMaxMonths),
        (TargetPeriod.year, 50, CheckMetrics.everyMaxYears),
        (TargetPeriod.week, 0, 1),
        (TargetPeriod.week, -3, 1),
        (TargetPeriod.week, 1, 1),
      ]) {
        final json = payloadOf(base.copyWith(rules: const [CheckRule()]))
          ..['v'] = 2
          ..['period'] = period.name
          ..['every'] = stored;
        final back = decode(jsonEncode(json));
        expect(back.isReadable, isTrue);
        expect(back.every, read, reason: '${period.name} $stored');
        expect(CheckMetrics.everyMaxOf(period), greaterThanOrEqualTo(read));
      }
    });

    test("a reminder's days are clamped under the decoded shape", () {
      for (final (extra, most) in <(Map<String, Object>, int)>[
        ({'every': 4, 'period': 'day'}, 3),
        ({'every': 2, 'period': 'week'}, 13),
        ({'every': 3, 'period': 'month'}, 30),
        ({'once': true, 'endDay': '2026-03-09'}, 9),
      ]) {
        final json = payloadOf(base.copyWith(rules: const [CheckRule()]))
          ..addAll(extra)
          ..['v'] = 2
          ..['reminder'] = {'on': true, 'offset': 400, 'minute': 0};
        expect(
          decode(jsonEncode(json)).reminder.offset,
          most,
          reason: '$extra',
        );
      }
    });
  });

  group('the shape', () {
    test("a calendar check's shape is its TargetPeriod itself", () {
      for (final period in TargetPeriod.values) {
        final check = base.copyWith(period: period);
        expect(identical(check.shape, period), isTrue, reason: period.name);
        expect(check.shape.isCalendar, isTrue);
      }
      expect(
        identical(
          base.copyWith(endDay: DateTime.utc(2027)).shape,
          TargetPeriod.month,
        ),
        isTrue,
        reason: 'a last day alone changes no period',
      );
    });

    test('any other shape is a CheckShape, equal by value', () {
      final custom = base.copyWith(period: TargetPeriod.week, every: 2);
      expect(custom.shape, isA<CheckShape>());
      expect(custom.shape, const CheckShape(unit: TargetPeriod.week, every: 2));
      expect(
        custom.shape,
        isNot(const CheckShape(unit: TargetPeriod.week, every: 3)),
      );
      final once = base.copyWith(once: true, endDay: DateTime.utc(2026, 5, 28));
      expect(
        once.shape,
        const CheckShape(unit: TargetPeriod.month, onceDays: 90),
        reason: '28 Feb through 28 May, both included',
      );
    });

    test("a draft one-time check without its days still has a shape", () {
      final noDays = CalendarCheck(id: 'd', once: true, createdAt: created);
      expect(noDays.shape.onceDays, 1);
      final noEnd = base.copyWith(once: true);
      expect(noEnd.shape.onceDays, 1);
      final reversed = base.copyWith(
        once: true,
        endDay: DateTime.utc(2026, 1, 1),
      );
      expect(reversed.shape.onceDays, 1);
    });

    test("the four units' bounds are today's numbers", () {
      for (final (period, least, most, reminder) in [
        (TargetPeriod.day, 1, 1, 0),
        (TargetPeriod.week, 7, 7, 6),
        (TargetPeriod.month, 28, 31, 27),
        (TargetPeriod.year, 365, 366, 30),
      ]) {
        expect(period.unit, period);
        expect(period.every, 1);
        expect(period.onceDays, isNull);
        expect(period.isCalendar, isTrue);
        expect(period.isOnce, isFalse);
        expect(period.selectName, period.name);
        expect(period.leastDays, least, reason: period.name);
        expect(period.mostDays, most, reason: period.name);
        expect(checkPeriodMostDays(period), most, reason: period.name);
        expect(CheckNotice.maxReminderOffset(period), reminder);
      }
      expect(
        CheckNotice.maxReminderOffset(TargetPeriod.month),
        CheckMetrics.reminderMonthMaxOffset,
      );
    });

    test('N days, weeks, months or years and a one-time timeframe', () {
      for (final (shape, least, most, reminder) in [
        (const CheckShape(unit: TargetPeriod.day, every: 2), 2, 2, 1),
        (const CheckShape(unit: TargetPeriod.day, every: 10), 10, 10, 9),
        (const CheckShape(unit: TargetPeriod.day, every: 999), 999, 999, 30),
        (const CheckShape(unit: TargetPeriod.week, every: 2), 14, 14, 13),
        (const CheckShape(unit: TargetPeriod.month, every: 3), 84, 93, 30),
        (const CheckShape(unit: TargetPeriod.year, every: 2), 730, 732, 30),
        (const CheckShape(unit: TargetPeriod.week, onceDays: 90), 90, 90, 30),
        (const CheckShape(unit: TargetPeriod.year, onceDays: 1), 1, 1, 0),
        (const CheckShape(unit: TargetPeriod.day, onceDays: 20), 20, 20, 19),
      ]) {
        expect(shape.isCalendar, isFalse);
        expect(shape.isOnce, shape.onceDays != null);
        expect(shape.selectName, 'other');
        expect(shape.leastDays, least, reason: '$shape');
        expect(shape.mostDays, most, reason: '$shape');
        expect(checkPeriodMostDays(shape), most, reason: '$shape');
        expect(CheckNotice.maxReminderOffset(shape), reminder);
        expect(
          CheckNotice.reminderSeed(shape).offset,
          reminder < CheckMetrics.reminderSeedOffset
              ? reminder
              : CheckMetrics.reminderSeedOffset,
        );
        expect(
          const CheckNotice(on: true, offset: 400).reminderWithin(shape).offset,
          reminder,
        );
      }
    });
  });

  test('CheckJudging differs when any of the three differs', () {
    expect(base.copyWith(name: 'Other').judging, base.judging);
    for (final changed in [
      base.copyWith(every: 2),
      base.copyWith(once: true, endDay: DateTime.utc(2026, 5, 28)),
      base.copyWith(endDay: DateTime.utc(2027)),
    ]) {
      expect(changed.judging, isNot(base.judging));
    }
  });

  // An editor's Save (EH, FG): [base] is what the form opened with, the
  // store's copy changed elsewhere, the draft changed here.
  group('landOn: Repeats, Counts from and Until', () {
    final end = DateTime.utc(2027, 3, 14);

    test('Repeats is one unit: every changed here brings the form\'s '
        'period over a period changed elsewhere', () {
      final stored = base.copyWith(period: TargetPeriod.week);
      final landed = base.copyWith(every: 3).landOn(stored, from: base);
      expect(landed.period, TargetPeriod.month);
      expect(landed.every, 3);
      expect(landed.once, isFalse);
    });

    test('Repeats changed elsewhere is kept, Until changed here is taken', () {
      final stored = base.copyWith(name: 'Remote', every: 2);
      final landed = base.copyWith(endDay: end).landOn(stored, from: base);
      expect(landed, stored.copyWith(endDay: end));
    });

    test('Until changed elsewhere is kept, Repeats changed here is taken', () {
      final stored = base.copyWith(name: 'Remote', endDay: end);
      final landed = base.copyWith(every: 2).landOn(stored, from: base);
      expect(landed, stored.copyWith(every: 2));
    });

    test('Counts from is one unit beside them', () {
      final stored = base.copyWith(every: 2, endDay: end);
      final moved = base
          .copyWith(startDay: DateTime.utc(2026, 3, 1))
          .landOn(stored, from: base);
      expect(moved, stored.copyWith(startDay: DateTime.utc(2026, 3, 1)));
      final kept = base
          .copyWith(name: 'Mine')
          .landOn(
            stored.copyWith(start: CheckStart.created, clearStartDay: true),
            from: base,
          );
      // The store's own units, and still never a custom length "when it
      // was made" (FU): it lands as the form opens it, a date start on the
      // day the check was made.
      expect(kept.start, CheckStart.date);
      expect(kept.startDay, DateTime.utc(2026, 12, 6));
      expect(kept.every, 2);
      expect(kept.endDay, end);
    });

    test('made one-time here over a store that lost its last day: the '
        "form's Repeats, Counts from, Until and rules", () {
      final opened = base.copyWith(endDay: end);
      final stored = opened.copyWith(
        name: 'Remote',
        clearEndDay: true,
        rules: [days(5)],
      );
      final draft = opened.copyWith(once: true);
      final landed = draft.landOn(stored, from: opened);
      expect(landed.once, isTrue);
      expect(landed.endDay, end);
      expect(landed.start, CheckStart.date);
      expect(landed.startDay, opened.startDay);
      expect(landed.rules, opened.rules);
      expect(landed.name, 'Remote', reason: 'the name is no part of it');
      expect(roundTrip(landed).isReadable, isTrue);
    });

    test('made one-time here over a store whose start is no longer a date: '
        "the form's", () {
      final opened = base.copyWith(endDay: end);
      final stored = opened.copyWith(
        start: CheckStart.firstEvent,
        clearStartDay: true,
      );
      final landed = opened.copyWith(once: true).landOn(stored, from: opened);
      expect(landed.once, isTrue);
      expect(landed.start, CheckStart.date);
      expect(landed.startDay, opened.startDay);
      expect(landed.endDay, end);
    });

    test('a one-time timeframe pulled past onceMaxDays: the form\'s Repeats, '
        'Counts from and Until', () {
      final opened = base.copyWith(endDay: end);
      final stored = opened.copyWith(
        once: true,
        endDay: DateTime.utc(2026, 2, 28 + CheckMetrics.onceMaxDays),
      );
      final landed = opened.copyWith(name: 'Mine').landOn(stored, from: opened);
      expect(landed.once, isFalse);
      expect(landed.period, opened.period);
      expect(landed.every, opened.every);
      expect(landed.start, opened.start);
      expect(landed.startDay, opened.startDay);
      expect(landed.endDay, end);
      expect(landed.name, 'Mine');
      expect(roundTrip(landed).isReadable, isTrue);
    });

    test("a last day set here before a start moved elsewhere: the form's", () {
      final stored = base.copyWith(startDay: DateTime.utc(2026, 9, 1));
      final draftEnd = DateTime.utc(2026, 6, 30);
      final landed = base.copyWith(endDay: draftEnd).landOn(stored, from: base);
      expect(landed.startDay, base.startDay);
      expect(landed.endDay, draftEnd);
    });

    test("a days rule raised here past a shape changed elsewhere: the "
        "form's shape and rule", () {
      final stored = base.copyWith(period: TargetPeriod.day, every: 10);
      final landed = base
          .copyWith(rules: [days(20)])
          .landOn(stored, from: base);
      expect(landed.period, TargetPeriod.month);
      expect(landed.every, 1);
      expect(landed.rules, [days(20)]);
    });

    test('a draft no form would save either lands unit by unit', () {
      final stored = base.copyWith(name: 'Remote', every: 2);
      final draft = base.copyWith(once: true);
      final landed = draft.landOn(stored, from: base);
      expect(landed.once, isTrue);
      expect(landed.endDay, isNull);
      expect(landed.name, 'Remote');
    });

    test('the reminder lands under the shape that lands', () {
      final stored = base.copyWith(period: TargetPeriod.day, every: 4);
      final draft = base.copyWith(
        reminder: const CheckNotice(on: true, offset: 20, minute: 600),
      );
      final landed = draft.landOn(stored, from: base);
      expect(landed.shape, const CheckShape(unit: TargetPeriod.day, every: 4));
      expect(
        landed.reminder,
        const CheckNotice(on: true, offset: 3, minute: 600),
      );
    });

    test("a reminder the form only clamped stays the store's, clamped under "
        'the shape that lands', () {
      const shape = CheckShape(unit: TargetPeriod.day, every: 4);
      final draft = base.copyWith(
        period: TargetPeriod.day,
        every: 4,
        reminder: base.reminder.reminderWithin(shape),
      );
      final stored = base.copyWith(
        reminder: const CheckNotice(offset: 10, minute: 420),
      );
      final landed = draft.landOn(stored, from: base);
      expect(landed.shape, shape);
      expect(landed.reminder, const CheckNotice(offset: 3, minute: 420));
    });
  });

  // FL: a custom length's stored day lands with Repeats, a date start's
  // with Counts from; the form sets the day to today when the length moves.
  group("landOn: a custom length's day", () {
    final today = DateTime.utc(2026, 12, 11);
    final counted = DateTime.utc(2026, 11, 2);
    final elsewhere = DateTime.utc(2026, 10, 5);
    final fortnightly = base.copyWith(
      period: TargetPeriod.week,
      every: 2,
      start: CheckStart.firstEvent,
      startDay: counted,
      reminder: const CheckNotice(on: true, offset: 2, minute: 1080),
    );
    final weekly = base.copyWith(
      period: TargetPeriod.week,
      reminder: const CheckNotice(on: true, offset: 2, minute: 1080),
    );

    test('a length changed here over a date start set elsewhere: the '
        "store's date stays", () {
      final stored = fortnightly.copyWith(
        start: CheckStart.date,
        startDay: elsewhere,
      );
      final draft = fortnightly.copyWith(every: 3, startDay: today);
      final landed = draft.landOn(stored, from: fortnightly);
      expect(landed.period, TargetPeriod.week);
      expect(landed.every, 3);
      expect(landed.start, CheckStart.date);
      expect(landed.startDay, elsewhere);
    });

    test('the first event set here over a length made elsewhere: the '
        "store's day", () {
      final stored = weekly.copyWith(every: 2);
      final draft = weekly.copyWith(
        start: CheckStart.firstEvent,
        clearStartDay: true,
      );
      final landed = draft.landOn(stored, from: weekly);
      expect(landed.every, 2);
      expect(landed.start, CheckStart.firstEvent);
      expect(landed.startDay, DateTime.utc(2026, 2, 28));
      expect(roundTrip(landed).isReadable, isTrue);
    });

    test("a calendar repeat made custom here over a store untouched: the "
        "form's day", () {
      final opened = weekly.copyWith(
        start: CheckStart.firstEvent,
        clearStartDay: true,
      );
      final stored = opened.copyWith(name: 'Remote');
      final landed = opened
          .copyWith(every: 2, startDay: today)
          .landOn(stored, from: opened);
      expect(landed.every, 2);
      expect(landed.start, CheckStart.firstEvent);
      expect(landed.startDay, today);
      expect(landed.name, 'Remote');
    });

    test('a custom length made a calendar repeat here: no day, version '
        "1's bytes", () {
      final draft = fortnightly.copyWith(every: 1, clearStartDay: true);
      final landed = draft.landOn(fortnightly, from: fortnightly);
      expect(landed.every, 1);
      expect(landed.startDay, isNull);
      expect(payloadOf(landed)['v'], 1);
      expect(payloadOf(landed)['startDay'], isNull);
      expect(landed.encodePayload(), draft.encodePayload());
    });

    test("an untouched draft over a changed store returns the store's "
        'fields', () {
      final end = DateTime.utc(2027, 3, 14);
      final stored = fortnightly.copyWith(
        name: 'Remote',
        every: 3,
        start: CheckStart.date,
        startDay: elsewhere,
        endDay: end,
      );
      expect(fortnightly.landOn(stored, from: fortnightly), stored);
      // A calendar row that still holds a day under another start keeps it:
      // nothing here touched Repeats or Counts from.
      final strayDay = weekly.copyWith(start: CheckStart.firstEvent);
      expect(weekly.landOn(strayDay, from: weekly), strayDay);
    });
  });

  group("landOn: the form's own conversion is no choice (FU)", () {
    final today = DateTime.utc(2026, 12, 11);
    final elsewhere = DateTime.utc(2026, 10, 5);
    // `created` is a local time, so its local day is the 6th in any zone.
    final madeOn = DateTime.utc(2026, 12, 6);
    final weekly = base.copyWith(
      period: TargetPeriod.week,
      reminder: const CheckNotice(on: true, offset: 2, minute: 1080),
    );
    final opened = weekly.copyWith(
      start: CheckStart.created,
      clearStartDay: true,
    );
    final madeCustom = opened.copyWith(
      every: 2,
      start: CheckStart.date,
      startDay: madeOn,
    );

    test('a length made custom here over a date start set elsewhere: the '
        "store's date stays", () {
      final stored = opened.copyWith(
        start: CheckStart.date,
        startDay: elsewhere,
      );
      final landed = madeCustom.landOn(stored, from: opened);
      expect(landed.every, 2);
      expect(landed.start, CheckStart.date);
      expect(landed.startDay, elsewhere);
    });

    test('a length made custom here over the first event set elsewhere: '
        "the first event, counted from the form's day", () {
      final stored = opened.copyWith(start: CheckStart.firstEvent);
      final landed = madeCustom.landOn(stored, from: opened);
      expect(landed.every, 2);
      expect(landed.start, CheckStart.firstEvent);
      expect(landed.startDay, madeOn);
    });

    test("a length made custom here over a store untouched: the form's "
        'draft', () {
      final landed = madeCustom.landOn(opened, from: opened);
      expect(landed.start, CheckStart.date);
      expect(landed.startDay, madeOn);
      expect(landed, madeCustom);
    });

    test('a date chosen here over a date set elsewhere: the chosen one', () {
      final chosen = DateTime.utc(2026, 12, 1);
      final stored = opened.copyWith(
        start: CheckStart.date,
        startDay: elsewhere,
      );
      final landed = madeCustom
          .copyWith(startDay: chosen)
          .landOn(stored, from: opened);
      expect(landed.start, CheckStart.date);
      expect(landed.startDay, chosen);
    });

    test('a length made custom here over "when it was made" set elsewhere: '
        'a date start on the day it was made', () {
      final fromFirst = weekly.copyWith(
        start: CheckStart.firstEvent,
        clearStartDay: true,
      );
      final stored = fromFirst.copyWith(start: CheckStart.created);
      final landed = fromFirst
          .copyWith(every: 2, startDay: today)
          .landOn(stored, from: fromFirst);
      expect(landed.every, 2);
      expect(landed.start, CheckStart.date);
      expect(landed.startDay, madeOn);
      expect(roundTrip(landed).isReadable, isTrue);
    });

    test('a stored custom length "when it was made", opened as the form '
        'opens it and renamed: a date start on the day it was made', () {
      final stored = opened.copyWith(every: 2);
      final formOpened = stored.copyWith(
        start: CheckStart.date,
        startDay: madeOn,
      );
      final landed = formOpened
          .copyWith(name: 'Arms')
          .landOn(stored, from: formOpened);
      expect(landed.name, 'Arms');
      expect(landed.every, 2);
      expect(landed.start, CheckStart.date);
      expect(landed.startDay, madeOn);
    });
  });
}
