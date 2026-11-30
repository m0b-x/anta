import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/date_range.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/report_breakdown.dart';
import 'package:anta/utils/calendar_report_builder.dart';

/// A detail's promise is that its numbers are the card's (the details
/// record's D9), so every invariant here is checked against
/// [CalendarReportBuilder.fold] of the same input, never against typed
/// numbers alone: a counting rule that drifted would fail them.
void main() {
  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  DateRange span(DateTime start, DateTime end) => (start: start, end: end);
  EventTime at(int h, int m, int minutes) =>
      EventTime(startMinute: h * 60 + m, durationMinutes: minutes);

  CalendarEvent ev(
    String id,
    String categoryId,
    DateTime start, {
    String? title,
    RecurrenceRule rule = const OneTimeRecurrence(),
    bool tracked = false,
    EventTime? time,
    String? description,
    bool perDay = false,
  }) => CalendarEvent(
    id: id,
    title: title ?? id,
    categoryId: categoryId,
    startDate: start,
    rule: rule,
    tracksPresence: tracked,
    time: time,
    description: description,
    perOccurrenceDescriptions: perDay,
  );

  EffectiveProfile kindOf(
    CategoryKind kind, {
    int? nominal,
    bool? countsHours,
  }) => CategoryProfile(
    id: 'p',
    categoryId: 'c',
    kind: kind,
    nominalMinutes: nominal,
    countsHours: countsHours,
  ).effective;

  setUp(() {
    CalendarCategories.updateCache([
      for (final (i, seed) in CalendarCategories.builtInSeeds.indexed)
        CalendarCategory(
          id: seed.id,
          name: CalendarCategories.builtInSeedName(seed.kind),
          colorValue: seed.colorValue,
          iconKey: seed.iconKey,
          sortOrder: i,
          isBuiltIn: true,
        ),
      const CalendarCategory(
        id: 'friends',
        name: 'Friends',
        colorValue: 0xFF3949AB,
        iconKey: 'event',
        sortOrder: 9,
        isBuiltIn: false,
      ),
      const CalendarCategory(
        id: 'todo',
        name: 'To do',
        colorValue: 0xFF6D4C41,
        iconKey: 'event',
        sortOrder: 10,
        isBuiltIn: false,
      ),
    ]);
  });

  tearDown(() => CalendarCategories.updateCache(const []));

  // October 2026 starts on a Thursday; today is Wednesday 21 October, so the
  // gym's evening session today is still pending.
  final today = day(2026, 10, 21);
  final october = span(day(2026, 10, 1), day(2026, 10, 31));

  List<CalendarEvent> fixture() => [
    // A tracked routine with two missed days and a tag of its own.
    ev(
      'gym',
      'gym',
      day(2026, 9, 1),
      rule: const WeeklyRecurrence(weekdays: {1, 3, 5}),
      tracked: true,
      time: at(18, 0, 60),
      description: 'Legs and back #strength',
    ),
    // An untracked repeat whose days hold their own texts.
    ev(
      'walk',
      'cardio',
      day(2026, 9, 1),
      rule: const WeeklyRecurrence(weekdays: {2, 4}),
      time: at(7, 0, 30),
      perDay: true,
    ),
    // A second event under cardio, so a category has two parts.
    ev('bike', 'cardio', day(2026, 10, 10), time: at(9, 0, 90)),
    // One-offs, one timed with a tag in its title, one with task boxes.
    ev(
      'coffee',
      'friends',
      day(2026, 10, 3),
      title: 'Coffee #ana',
      time: at(10, 0, 60),
    ),
    ev(
      'dentist',
      'todo',
      day(2026, 10, 9),
      description: '- [x] book\n- [ ] pay',
    ),
    ev('party', 'friends', day(2026, 10, 24), time: at(19, 0, 180)),
    // A counts-as category: an untimed day counts its nominal minutes.
    ev(
      'stretch',
      'mobility',
      day(2026, 10, 8),
      rule: SpecificDatesRecurrence(
        dates: {day(2026, 10, 8), day(2026, 10, 15), day(2026, 10, 29)},
      ),
    ),
    // A category whose hours do not count.
    ev(
      'nap',
      'rest',
      day(2026, 9, 1),
      rule: const WeeklyRecurrence(weekdays: {6}),
      time: at(13, 0, 30),
    ),
  ];

  final fixtureMissed = {
    'gym': [day(2026, 10, 5), day(2026, 10, 14)],
  };
  final overrides = {
    'walk': {
      day(2026, 10, 6): '- [x] stretch\n- [ ] cool down #knee',
      // Typed with a capital: the tag is keyed lower-cased.
      day(2026, 10, 13): '- [x] stretch #Knee',
      day(2026, 10, 27): 'easy #knee',
    },
  };
  final profiles = {
    'gym': kindOf(CategoryKind.workout),
    'cardio': kindOf(CategoryKind.work),
    'mobility': kindOf(CategoryKind.custom, nominal: 30),
    'rest': kindOf(CategoryKind.custom, countsHours: false),
  };
  // Money on two events in the span, and on one whose start lies before it.
  const money = {'coffee': -1200, 'dentist': -4500, 'party': 2000, 'gym': -999};

  ReportInput inputFor(
    DateRange range,
    DateTime today, {
    List<CalendarEvent>? events,
    List<ReportSample> extra = const [],
    Map<String, List<DateTime>>? missedOn,
    Map<String, Map<DateTime, String>>? texts,
    Map<String, int>? cents,
    CalendarWeekStart weekStart = CalendarWeekStart.monday,
    Set<String> cancelled = const {},
  }) {
    final all = events ?? fixture();
    final missed = missedOn ?? fixtureMissed;
    final samples = <ReportSample>[];
    for (
      var d = range.start;
      !d.isAfter(range.end);
      d = DateTime.utc(d.year, d.month, d.day + 1)
    ) {
      for (final event in all) {
        // A cancelled day does not occur: the sampler gives it no sample.
        if (cancelled.contains(event.id)) continue;
        if (!event.occursOnUtcDay(d)) continue;
        samples.add(
          ReportSample(
            eventId: event.id,
            day: d,
            missed: missed[event.id]?.contains(d) ?? false,
            pending: event.tracksPresence && d == today,
          ),
        );
      }
    }
    return ReportInput(
      span: range,
      today: today,
      weekStart: weekStart,
      events: {for (final e in all) e.id: e},
      categoryOf: {
        for (final e in all) e.id: CalendarCategories.resolve(e.categoryId).id,
      },
      samples: [...samples, ...extra],
      overrides: texts ?? overrides,
      categoryOrder: [for (final c in CalendarCategories.all) c.id],
      profiles: profiles,
      money: cents ?? money,
    );
  }

  ReportBreakdown breakdownOf(
    ReportInput input, {
    ReportScope scope = const ReportScopeAll(),
    ReportTrendUnit? unit,
  }) => CalendarReportBuilder.foldBreakdown(
    input,
    scope: scope,
    unit: unit ?? CalendarReportBuilder.trendUnitOf(input.span),
  );

  /// The additive counts of [cells], summed.
  List<int> summed(Iterable<ReportBreakdownCell> cells) {
    final sums = List<int>.filled(7, 0);
    for (final cell in cells) {
      final t = cell.totals;
      final values = [
        t.occurrences,
        t.kept,
        t.missed,
        t.attended,
        t.tracked,
        t.minutesKept,
        t.nominalKept,
      ];
      for (var i = 0; i < values.length; i++) {
        sums[i] += values[i];
      }
    }
    return sums;
  }

  List<int> additive(ReportTotals t) => [
    t.occurrences,
    t.kept,
    t.missed,
    t.attended,
    t.tracked,
    t.minutesKept,
    t.nominalKept,
  ];

  final quarter = span(day(2026, 9, 1), day(2026, 11, 30));

  group('the invariants (§5.5)', () {
    test('1 — the whole report: the periods sum to the totals under every '
        'unit, and the total is the totals outright', () {
      for (final range in [october, quarter]) {
        final input = inputFor(range, today);
        final report = CalendarReportBuilder.fold(input);
        for (final unit in ReportTrendUnit.values) {
          final breakdown = breakdownOf(input, unit: unit);
          expect(
            summed(breakdown.buckets.map((b) => b.cell)),
            additive(report.totals!),
            reason: '$range by ${unit.name}',
          );
          expect(breakdown.total.totals, report.totals);
        }
      }
    });

    test('2 — under the chart\'s unit the periods are its columns', () {
      for (final range in [october, quarter]) {
        final input = inputFor(range, today);
        final trend = CalendarReportBuilder.fold(input).trend!;
        final breakdown = breakdownOf(input);
        expect(breakdown.unit, trend.unit);
        expect(breakdown.buckets, hasLength(trend.buckets.length));
        for (final (i, column) in trend.buckets.indexed) {
          final bucket = breakdown.buckets[i];
          expect(bucket.start, column.start);
          expect(bucket.cell.totals.kept, column.happened);
          expect(bucket.cell.totals.missed, column.missed);
        }
      }
    });

    test('3 — a category is its measures, its group and its parts', () {
      final input = inputFor(october, today);
      final report = CalendarReportBuilder.fold(input);
      for (final group in report.categories) {
        final id = group.categoryId;
        final breakdown = breakdownOf(input, scope: ReportScopeCategory(id));
        final measures = report.measures[id]!;
        expect(breakdown.total.totals.kept, measures.count, reason: id);
        expect(breakdown.total.totals.kept, group.count, reason: id);
        expect(breakdown.total.spentCents, measures.spentCents, reason: id);
        expect(
          breakdown.total.receivedCents,
          measures.receivedCents,
          reason: id,
        );
        final parts = breakdown.parts.map((p) => p.cell);
        expect(summed(parts), additive(breakdown.total.totals), reason: id);
        expect(
          parts.fold(0, (n, c) => n + c.spentCents),
          breakdown.total.spentCents,
        );
        expect(
          parts.fold(0, (n, c) => n + c.receivedCents),
          breakdown.total.receivedCents,
        );
        expect(breakdown.parts.every((p) => p.eventId != null), isTrue);
      }
      final cardio = breakdownOf(
        input,
        scope: const ReportScopeCategory('cardio'),
      );
      expect(cardio.parts.map((p) => p.eventId), ['bike', 'walk']);
      final friends = breakdownOf(
        input,
        scope: const ReportScopeCategory('friends'),
      );
      expect(
        [for (final p in friends.parts) (p.eventId, p.cell.receivedCents)],
        [('coffee', 0), ('party', 2000)],
        reason: 'the received sum above is not vacuous',
      );
      expect(cardio.categoryIds, ['cardio']);
    });

    test('4 — a life area is its Balance row; a category whose hours do not '
        'count is in none', () {
      final input = inputFor(october, today);
      final report = CalendarReportBuilder.fold(input);
      expect(report.balance, isNotEmpty);
      for (final area in LifeArea.values) {
        final breakdown = breakdownOf(input, scope: ReportScopeArea(area));
        expect(
          breakdown.total.totals.minutesKept,
          report.balance[area] ?? 0,
          reason: area.name,
        );
        expect(breakdown.categoryIds, isNot(contains('rest')));
        expect(breakdown.parts.every((p) => p.categoryId != null), isTrue);
      }
    });

    test('5 — a tag is its By tag row, its money included; a missed tagged '
        'day counts as missed', () {
      final input = inputFor(october, today);
      final report = CalendarReportBuilder.fold(input);
      expect(report.tags.map((t) => t.key), containsAll(['strength', 'knee']));
      for (final tag in report.tags) {
        final breakdown = breakdownOf(input, scope: ReportScopeTag(tag.key));
        expect(breakdown.total.totals.kept, tag.count, reason: tag.key);
        expect(breakdown.total.spentCents, tag.spentCents, reason: tag.key);
        expect(
          breakdown.total.receivedCents,
          tag.receivedCents,
          reason: tag.key,
        );
      }
      final strength = breakdownOf(
        input,
        scope: const ReportScopeTag('strength'),
      );
      expect(strength.total.totals.missed, 2);
      final knee = breakdownOf(input, scope: const ReportScopeTag('knee'));
      // Two kept days to today and the day's text after it, ahead.
      expect(knee.total.totals.kept, 2);
      expect(knee.total.ahead, 1);
      expect(knee.parts.map((p) => p.eventId), ['walk']);
      final ana = breakdownOf(input, scope: const ReportScopeTag('ana'));
      expect(ana.total.spentCents, 1200);
    });

    test('6 — a current span counts nothing after today, holds today\'s '
        'pending occurrence ahead, and its ahead is the report\'s', () {
      final input = inputFor(october, today);
      final report = CalendarReportBuilder.fold(input);
      final breakdown = breakdownOf(input);
      expect(breakdown.tense, ReportTense.current);
      expect(breakdown.total.ahead, report.aheadCount);
      expect(
        breakdown.buckets.fold(0, (n, b) => n + b.cell.ahead),
        report.aheadCount,
      );
      for (final bucket in breakdown.buckets) {
        if (bucket.start.isAfter(today)) {
          expect(bucket.cell.totals, ReportTotals.empty);
          expect(bucket.countedDays, 0);
        }
      }
      final todays = breakdown.buckets.singleWhere((b) => b.start == today);
      expect(todays.cell.ahead, 1, reason: 'the gym, pending');
      expect(todays.cell.totals.occurrences, 0);
      for (final unit in ReportTrendUnit.values) {
        expect(
          breakdownOf(input, unit: unit).total.ahead,
          report.aheadCount,
          reason: unit.name,
        );
      }
    });

    test('6 — a plan counts every occurrence, holds nothing ahead and '
        'nothing missed', () {
      final november = span(day(2026, 11, 1), day(2026, 11, 30));
      final input = inputFor(november, today);
      final report = CalendarReportBuilder.fold(input);
      final breakdown = breakdownOf(input);
      expect(breakdown.tense, ReportTense.future);
      expect(breakdown.total.totals, report.totals);
      expect(breakdown.total.totals.occurrences, input.samples.length);
      expect(breakdown.total.ahead, 0);
      expect(breakdown.total.totals.missed, 0);
      expect(breakdown.buckets.every((b) => b.cell.ahead == 0), isTrue);
      expect(
        breakdown.buckets.every((b) => b.countedDays == b.unitDays),
        isTrue,
      );
    });

    test('7 — an event the input does not hold never arrives', () {
      final input = inputFor(
        october,
        today,
        extra: [ReportSample(eventId: 'partner', day: day(2026, 10, 2))],
      );
      final report = CalendarReportBuilder.fold(input);
      final breakdown = breakdownOf(input);
      expect(breakdown.total.totals, report.totals);
      expect(
        breakdownOf(
          input,
          scope: const ReportScopeEvent('partner'),
        ).total.totals,
        ReportTotals.empty,
      );
    });
  });

  group('periods', () {
    // Wednesday 14 October to Wednesday 9 December: a mid-week, mid-month
    // start and end.
    final odd = span(day(2026, 10, 14), day(2026, 12, 9));

    test('weeks start on the week start, the first clipped to the span', () {
      final breakdown = breakdownOf(
        inputFor(odd, today),
        unit: ReportTrendUnit.week,
      );
      final buckets = breakdown.buckets;
      expect(buckets.first.start, day(2026, 10, 14));
      expect(buckets.first.end, day(2026, 10, 18));
      expect(buckets[1].start, day(2026, 10, 19));
      expect(buckets[1].end, day(2026, 10, 25));
      expect(buckets.last.start, day(2026, 12, 7));
      expect(buckets.last.end, day(2026, 12, 9));
      expect(buckets.map((b) => b.unitDays).toSet(), {7});
      expect(buckets.map((b) => b.countedDays).take(3), [5, 3, 0]);
      for (var i = 1; i < buckets.length; i++) {
        expect(
          buckets[i].start,
          DateTime.utc(
            buckets[i - 1].end.year,
            buckets[i - 1].end.month,
            buckets[i - 1].end.day + 1,
          ),
        );
      }
    });

    test('months start on the 1st, the first and last clipped', () {
      final breakdown = breakdownOf(
        inputFor(odd, today),
        unit: ReportTrendUnit.month,
      );
      expect(
        [for (final b in breakdown.buckets) (b.start, b.end)],
        [
          (day(2026, 10, 14), day(2026, 10, 31)),
          (day(2026, 11, 1), day(2026, 11, 30)),
          (day(2026, 12, 1), day(2026, 12, 9)),
        ],
      );
      expect(breakdown.buckets.map((b) => b.unitDays), [31, 30, 31]);
      expect(breakdown.buckets.map((b) => b.countedDays), [8, 0, 0]);
    });

    test('days are one each, counted to today', () {
      final range = span(day(2026, 10, 14), day(2026, 11, 3));
      final breakdown = breakdownOf(
        inputFor(range, today),
        unit: ReportTrendUnit.day,
      );
      expect(breakdown.buckets, hasLength(21));
      expect(
        breakdown.buckets.every((b) => b.start == b.end && b.unitDays == 1),
        isTrue,
      );
      expect(breakdown.buckets.map((b) => b.countedDays), [
        for (var i = 0; i < 21; i++) i <= 7 ? 1 : 0,
      ]);
    });

    test('a past span counts every day and holds nothing ahead', () {
      final september = span(day(2026, 9, 1), day(2026, 9, 30));
      final input = inputFor(september, today);
      final report = CalendarReportBuilder.fold(input);
      final breakdown = breakdownOf(input);
      expect(breakdown.tense, ReportTense.past);
      expect(breakdown.total.totals, report.totals);
      expect(breakdown.total.ahead, 0);
      expect(breakdown.buckets.every((b) => b.countedDays == 1), isTrue);
    });
  });

  group('the units (D5)', () {
    test('the chart\'s unit is always offered, over every length and '
        'month edge', () {
      final starts = [
        day(2026, 1, 1),
        day(2026, 1, 15),
        day(2026, 1, 31),
        day(2028, 2, 28),
        day(2026, 12, 25),
      ];
      for (final start in starts) {
        for (var days = 1; days <= 366; days++) {
          final range = span(
            start,
            DateTime.utc(start.year, start.month, start.day + days - 1),
          );
          final units = CalendarReportBuilder.breakdownUnits(range);
          final twoMonths =
              range.start.year != range.end.year ||
              range.start.month != range.end.month;
          expect(
            units,
            contains(CalendarReportBuilder.trendUnitOf(range)),
            reason: '$range',
          );
          expect(units.contains(ReportTrendUnit.day), days <= 31);
          expect(units.contains(ReportTrendUnit.week), days > 7);
          expect(units.contains(ReportTrendUnit.month), twoMonths);
        }
      }
    });

    test('a week offers days alone, and months too across a month edge; a '
        'month days and weeks; a year weeks and months', () {
      expect(
        CalendarReportBuilder.breakdownUnits(
          span(day(2026, 10, 26), day(2026, 11, 1)),
        ),
        {ReportTrendUnit.day, ReportTrendUnit.month},
      );
      expect(
        CalendarReportBuilder.breakdownUnits(
          span(day(2026, 10, 19), day(2026, 10, 25)),
        ),
        {ReportTrendUnit.day},
      );
      expect(CalendarReportBuilder.breakdownUnits(october), {
        ReportTrendUnit.day,
        ReportTrendUnit.week,
      });
      expect(
        CalendarReportBuilder.breakdownUnits(
          span(day(2026, 1, 1), day(2026, 12, 31)),
        ),
        {ReportTrendUnit.week, ReportTrendUnit.month},
      );
    });

    test('the breakdown carries what its span offers', () {
      final breakdown = breakdownOf(inputFor(october, today));
      expect(breakdown.units, CalendarReportBuilder.breakdownUnits(october));
    });
  });

  group('scopes and parts', () {
    test('the whole report\'s parts are its categories in the catalogue\'s '
        'order, money included', () {
      final input = inputFor(october, today);
      final breakdown = breakdownOf(input);
      final order = [for (final c in CalendarCategories.all) c.id];
      final ids = [for (final p in breakdown.parts) p.categoryId!];
      expect(
        ids,
        [...ids]..sort((a, b) => order.indexOf(a) - order.indexOf(b)),
      );
      expect(ids, breakdown.categoryIds);
      expect(ids.toSet(), {
        'gym',
        'cardio',
        'mobility',
        'rest',
        'friends',
        'todo',
      });
      final friends = breakdown.parts.singleWhere(
        (p) => p.categoryId == 'friends',
      );
      expect(friends.cell.spentCents, 1200);
      expect(friends.cell.receivedCents, 2000);
      expect(friends.cell.ahead, 1, reason: 'the party, after today');
      // The gym's money is on a start day before the span.
      expect(breakdown.total.spentCents, 1200 + 4500);
      final dentistDay = breakdown.buckets.singleWhere(
        (b) => b.start == day(2026, 10, 9),
      );
      expect(dentistDay.cell.spentCents, 4500);
    });

    test('a subject whose only content is money lists its category: a '
        'cancelled one-off with a ledger entry, by category and by event', () {
      final lunch = ev('lunch', 'friends', day(2026, 10, 12));
      final input = inputFor(
        october,
        today,
        events: [lunch],
        cents: {'lunch': -2500},
        cancelled: {'lunch'},
      );
      for (final scope in const [
        ReportScopeCategory('friends'),
        ReportScopeEvent('lunch'),
      ]) {
        final breakdown = breakdownOf(input, scope: scope);
        expect(breakdown.categoryIds, ['friends'], reason: '$scope');
        expect(breakdown.total.spentCents, 2500, reason: '$scope');
        expect(
          breakdown.total.hasData(ReportBreakdownMeasure.events),
          isFalse,
          reason: '$scope: nothing occurs',
        );
      }
    });

    test('one event has no parts and counts its own days', () {
      final input = inputFor(october, today);
      final report = CalendarReportBuilder.fold(input);
      final breakdown = breakdownOf(
        input,
        scope: const ReportScopeEvent('gym'),
      );
      expect(breakdown.parts, isEmpty);
      expect(breakdown.categoryIds, ['gym']);
      expect(breakdown.total.totals.kept, report.measures['gym']!.count);
      expect(breakdown.total.totals.missed, 2);
    });

    test('an unknown category: every period present, nothing in any, no '
        'parts', () {
      final input = inputFor(october, today);
      final breakdown = breakdownOf(
        input,
        scope: const ReportScopeCategory('nope'),
      );
      expect(breakdown.buckets, hasLength(31));
      expect(
        breakdown.buckets.every(
          (b) =>
              b.cell == const ReportBreakdownCell(totals: ReportTotals.empty),
        ),
        isTrue,
      );
      expect(
        breakdown.total,
        const ReportBreakdownCell(totals: ReportTotals.empty),
      );
      expect(breakdown.parts, isEmpty);
      expect(breakdown.categoryIds, isEmpty);
    });

    test('what it returns cannot be changed', () {
      final breakdown = breakdownOf(inputFor(october, today));
      expect(
        () => breakdown.buckets.add(breakdown.buckets.first),
        throwsUnsupportedError,
      );
      expect(
        () => breakdown.parts.add(breakdown.parts.first),
        throwsUnsupportedError,
      );
      expect(() => breakdown.categoryIds.add('x'), throwsUnsupportedError);
      expect(
        () => breakdown.units.add(ReportTrendUnit.month),
        throwsUnsupportedError,
      );
    });
  });

  group('a cell\'s measures', () {
    const full = ReportBreakdownCell(
      totals: ReportTotals(
        occurrences: 12,
        kept: 9,
        missed: 3,
        attended: 7,
        tracked: 10,
        minutesKept: 540,
        minutesAll: 600,
        tasksTicked: 4,
        tasksTotal: 6,
      ),
      ahead: 2,
      spentCents: 2400,
      receivedCents: 800,
    );
    const empty = ReportBreakdownCell(totals: ReportTotals.empty);

    test('valueOf reads one number per measure', () {
      expect(
        {for (final m in ReportBreakdownMeasure.values) m: full.valueOf(m)},
        {
          ReportBreakdownMeasure.events: 9,
          ReportBreakdownMeasure.attendance: 7,
          ReportBreakdownMeasure.hours: 540,
          ReportBreakdownMeasure.tasks: 4,
          ReportBreakdownMeasure.money: 2400,
        },
      );
    });

    test('hasData gates each measure on its own facts', () {
      for (final m in ReportBreakdownMeasure.values) {
        expect(full.hasData(m), isTrue, reason: m.name);
        expect(empty.hasData(m), isFalse, reason: m.name);
      }
      const aheadOnly = ReportBreakdownCell(
        totals: ReportTotals.empty,
        ahead: 1,
      );
      expect(aheadOnly.hasData(ReportBreakdownMeasure.events), isTrue);
      expect(aheadOnly.hasData(ReportBreakdownMeasure.attendance), isFalse);
      const receivedOnly = ReportBreakdownCell(
        totals: ReportTotals.empty,
        receivedCents: 1,
      );
      expect(receivedOnly.hasData(ReportBreakdownMeasure.money), isTrue);
      expect(receivedOnly.valueOf(ReportBreakdownMeasure.money), 0);
      const nothingTicked = ReportBreakdownCell(
        totals: ReportTotals(
          occurrences: 1,
          kept: 1,
          missed: 0,
          attended: 0,
          tracked: 1,
          minutesKept: 0,
          minutesAll: 0,
          tasksTicked: 0,
          tasksTotal: 3,
        ),
      );
      expect(nothingTicked.hasData(ReportBreakdownMeasure.tasks), isTrue);
      expect(nothingTicked.hasData(ReportBreakdownMeasure.attendance), isTrue);
      expect(nothingTicked.hasData(ReportBreakdownMeasure.hours), isFalse);
    });
  });

  group('the flags the sampler sets', () {
    test('a plan whose samples carry a missed and a pending flag: nothing '
        'missed, every occurrence counted', () {
      final november = span(day(2026, 11, 1), day(2026, 11, 30));
      final input = inputFor(
        november,
        today,
        // An assume-absent default marks future days missed; today's
        // pending sample lies outside a plan's span.
        missedOn: {
          'gym': [day(2026, 11, 2), day(2026, 11, 4)],
        },
        extra: [ReportSample(eventId: 'gym', day: today, pending: true)],
      );
      expect(input.samples.where((s) => s.missed), hasLength(2));
      final report = CalendarReportBuilder.fold(input);
      for (final unit in ReportTrendUnit.values) {
        final breakdown = breakdownOf(input, unit: unit);
        final totals = breakdown.total.totals;
        expect(totals, report.totals, reason: unit.name);
        expect(totals.missed, 0);
        expect(totals.kept, totals.occurrences);
        expect(totals.occurrences, input.samples.length - 1);
        expect(breakdown.total.ahead, 0);
        expect(
          breakdown.buckets.every(
            (b) => b.cell.totals.missed == 0 && b.cell.ahead == 0,
          ),
          isTrue,
        );
      }
    });

    test('a current span\'s missed flag after today is ahead, never '
        'missed', () {
      final input = inputFor(
        october,
        today,
        missedOn: {
          'gym': [day(2026, 10, 5), day(2026, 10, 14), day(2026, 10, 23)],
        },
      );
      final report = CalendarReportBuilder.fold(input);
      final breakdown = breakdownOf(input, unit: ReportTrendUnit.day);
      expect(breakdown.total.totals, report.totals);
      expect(breakdown.total.totals.missed, 2);
      expect(breakdown.total.ahead, report.aheadCount);
      final friday = breakdown.buckets.singleWhere(
        (b) => b.start == day(2026, 10, 23),
      );
      expect(friday.cell.totals, ReportTotals.empty);
      expect(friday.cell.ahead, 1);
    });
  });

  group('periods across edges', () {
    test('weeks under a Sunday and a Saturday week start, from a mid-week '
        'start', () {
      final range = span(day(2026, 10, 14), day(2026, 11, 10));
      for (final (weekStart, firstEnd) in [
        (CalendarWeekStart.monday, day(2026, 10, 18)),
        (CalendarWeekStart.sunday, day(2026, 10, 17)),
        (CalendarWeekStart.saturday, day(2026, 10, 16)),
      ]) {
        final input = inputFor(range, today, weekStart: weekStart);
        final buckets = breakdownOf(input, unit: ReportTrendUnit.week).buckets;
        expect(buckets.first.start, day(2026, 10, 14));
        expect(buckets.first.end, firstEnd, reason: weekStart.name);
        expect(buckets[1].start.weekday, weekStart.weekday);
        expect(buckets.last.end, range.end);
        expect(
          summed(buckets.map((b) => b.cell)),
          additive(CalendarReportBuilder.fold(input).totals!),
          reason: weekStart.name,
        );
      }
    });

    test('a span across a year boundary, by week and by month', () {
      final range = span(day(2026, 12, 20), day(2027, 1, 20));
      final input = inputFor(range, day(2027, 2, 1));
      final report = CalendarReportBuilder.fold(input);
      final weeks = breakdownOf(input, unit: ReportTrendUnit.week);
      expect(
        [for (final b in weeks.buckets) (b.start, b.end)],
        [
          (day(2026, 12, 20), day(2026, 12, 20)),
          (day(2026, 12, 21), day(2026, 12, 27)),
          (day(2026, 12, 28), day(2027, 1, 3)),
          (day(2027, 1, 4), day(2027, 1, 10)),
          (day(2027, 1, 11), day(2027, 1, 17)),
          (day(2027, 1, 18), day(2027, 1, 20)),
        ],
      );
      final months = breakdownOf(input, unit: ReportTrendUnit.month);
      expect(
        [for (final b in months.buckets) (b.start, b.end, b.unitDays)],
        [
          (day(2026, 12, 20), day(2026, 12, 31), 31),
          (day(2027, 1, 1), day(2027, 1, 20), 31),
        ],
      );
      for (final breakdown in [weeks, months]) {
        expect(
          summed(breakdown.buckets.map((b) => b.cell)),
          additive(report.totals!),
        );
      }
      final trend = report.trend!;
      expect(trend.unit, ReportTrendUnit.week);
      for (final (i, column) in trend.buckets.indexed) {
        expect(weeks.buckets[i].start, column.start);
        expect(weeks.buckets[i].cell.totals.kept, column.happened);
        expect(weeks.buckets[i].cell.totals.missed, column.missed);
      }
    });

    test('2 — under the chart\'s month unit the periods are its columns', () {
      final range = span(day(2026, 6, 1), day(2026, 12, 31));
      final input = inputFor(range, today);
      final trend = CalendarReportBuilder.fold(input).trend!;
      expect(trend.unit, ReportTrendUnit.month);
      final breakdown = breakdownOf(input);
      expect(breakdown.unit, ReportTrendUnit.month);
      expect(breakdown.buckets, hasLength(7));
      for (final (i, column) in trend.buckets.indexed) {
        final bucket = breakdown.buckets[i];
        expect(bucket.start, column.start);
        expect(bucket.cell.totals.kept, column.happened);
        expect(bucket.cell.totals.missed, column.missed);
      }
    });

    test('a multi-day one-off counts in each period its days fall in', () {
      final trip = ev(
        'trip',
        'holiday',
        day(2026, 10, 4),
        rule: SpecificDatesRecurrence(
          dates: {day(2026, 10, 4), day(2026, 10, 5)},
        ),
      );
      final away = ev(
        'away',
        'holiday',
        day(2026, 9, 30),
        rule: SpecificDatesRecurrence(
          dates: {day(2026, 9, 30), day(2026, 10, 1)},
        ),
      );
      final range = span(day(2026, 9, 1), day(2026, 10, 31));
      final input = inputFor(
        range,
        day(2026, 11, 5),
        events: [...fixture(), trip, away],
      );
      List<(DateTime, int)> held(ReportBreakdown breakdown) => [
        for (final b in breakdown.buckets)
          if (b.cell.totals.occurrences > 0)
            (b.start, b.cell.totals.occurrences),
      ];
      final byWeek = breakdownOf(
        input,
        scope: const ReportScopeEvent('trip'),
        unit: ReportTrendUnit.week,
      );
      expect(held(byWeek), [(day(2026, 9, 28), 1), (day(2026, 10, 5), 1)]);
      expect(byWeek.total.totals.occurrences, 2);
      final byMonth = breakdownOf(
        input,
        scope: const ReportScopeEvent('away'),
        unit: ReportTrendUnit.month,
      );
      expect(held(byMonth), [(day(2026, 9, 1), 1), (day(2026, 10, 1), 1)]);
      expect(byMonth.total.totals.occurrences, 2);
    });

    test('a plan\'s partial first week and a past span\'s partial last '
        'week count their own days, against a whole week', () {
      final plan = breakdownOf(
        inputFor(span(day(2026, 11, 4), day(2026, 11, 30)), today),
        unit: ReportTrendUnit.week,
      );
      expect(plan.tense, ReportTense.future);
      final first = plan.buckets.first;
      expect((first.start, first.end), (day(2026, 11, 4), day(2026, 11, 8)));
      expect((first.countedDays, first.unitDays), (5, 7));
      for (final b in plan.buckets) {
        expect(b.countedDays, b.end.difference(b.start).inDays + 1);
      }
      final past = breakdownOf(
        inputFor(span(day(2026, 9, 1), day(2026, 9, 30)), today),
        unit: ReportTrendUnit.week,
      );
      expect(past.tense, ReportTense.past);
      expect(
        (past.buckets.first.countedDays, past.buckets.first.unitDays),
        (6, 7),
      );
      final last = past.buckets.last;
      expect((last.start, last.end), (day(2026, 9, 28), day(2026, 9, 30)));
      expect((last.countedDays, last.unitDays), (3, 7));
    });
  });

  group('tasks per period (D27)', () {
    test('a shared text counts once in each period it occurs in; a per-day '
        'text sums exactly', () {
      final chores = ev(
        'chores',
        'todo',
        day(2026, 9, 1),
        rule: const WeeklyRecurrence(weekdays: {6}),
        description: '- [x] sweep\n- [ ] mop',
      );
      final input = inputFor(october, today, events: [...fixture(), chores]);
      int bucketTasks(ReportBreakdown b) =>
          b.buckets.fold(0, (n, bucket) => n + bucket.cell.totals.tasksTotal);

      final shared = breakdownOf(
        input,
        scope: const ReportScopeEvent('chores'),
        unit: ReportTrendUnit.week,
      );
      // Saturdays 3, 10 and 17 October are counted, one in each week.
      expect(shared.total.totals.tasksTotal, 2);
      expect(bucketTasks(shared), 6);
      expect(bucketTasks(shared), greaterThan(shared.total.totals.tasksTotal));

      final perDay = breakdownOf(
        input,
        scope: const ReportScopeEvent('walk'),
        unit: ReportTrendUnit.week,
      );
      expect(perDay.total.totals.tasksTotal, 3);
      expect(bucketTasks(perDay), perDay.total.totals.tasksTotal);
      expect(perDay.total.totals.tasksTicked, 2);
    });
  });

  group('tag money and keys', () {
    test('money tagged only on a missed day or only on an ahead day is not '
        'the tag\'s; a capitalised tag is found by its key', () {
      final lesson = ev(
        'lesson',
        'gym',
        day(2026, 10, 1),
        rule: const WeeklyRecurrence(weekdays: {4}),
        tracked: true,
        perDay: true,
      );
      final concert = ev(
        'concert',
        'friends',
        day(2026, 10, 28),
        title: 'Concert #music',
      );
      final input = inputFor(
        october,
        today,
        events: [...fixture(), lesson, concert],
        missedOn: {
          ...fixtureMissed,
          'lesson': [day(2026, 10, 8)],
        },
        texts: {
          ...overrides,
          'lesson': {day(2026, 10, 8): '#paid'},
        },
        cents: {...money, 'lesson': -3000, 'concert': -5000},
      );
      final report = CalendarReportBuilder.fold(input);
      expect(report.tags.map((t) => t.key), isNot(contains('paid')));
      expect(report.tags.map((t) => t.key), isNot(contains('music')));

      final paid = breakdownOf(input, scope: const ReportScopeTag('paid'));
      expect(paid.total.totals.missed, 1);
      expect(paid.total.totals.kept, 0);
      expect(paid.total.spentCents, 0);
      expect(paid.categoryIds, ['gym'], reason: 'its list shows the miss');

      final music = breakdownOf(input, scope: const ReportScopeTag('music'));
      expect(music.total.ahead, 1);
      expect(music.total.spentCents, 0);

      final knee = breakdownOf(input, scope: const ReportScopeTag('knee'));
      final capitalised = knee.buckets.singleWhere(
        (b) => b.start == day(2026, 10, 13),
      );
      expect(capitalised.cell.totals.kept, 1);
      expect(
        knee.total.totals.kept,
        report.tags.firstWhere((t) {
          return t.key == 'knee';
        }).count,
      );
    });
  });
}
