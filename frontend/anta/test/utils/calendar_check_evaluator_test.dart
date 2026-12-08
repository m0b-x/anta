import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/date_range.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/calendar_report_service.dart';
import 'package:anta/utils/calendar_check_evaluator.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/utils/calendar_report_builder.dart';

const EffectiveProfile _hours = EffectiveProfile(
  kind: CategoryKind.custom,
  area: LifeArea.other,
  primary: null,
  primaryFallback: null,
  secondary: [],
  marks: false,
  verb: null,
  customVerb: null,
  marksNew: false,
  assumeAbsentNew: false,
  countsHours: true,
  nominalMinutes: null,
  suggestedMinutes: null,
  target: null,
  targetPresets: [],
);

/// The verdict is the point of the feature: every measure, every cell of
/// the record's §4.6 table, and — first — that a check counts exactly what
/// the Report counts.
void main() {
  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);
  DateRange span(DateTime start, DateTime end) => (start: start, end: end);

  CalendarEvent ev(
    String id, {
    String category = 'gym',
    String? title,
    bool tracked = false,
    bool perDay = false,
    String? description,
    EventTime? time,
    RecurrenceRule rule = const DailyRecurrence(),
    DateTime? start,
    bool partner = false,
  }) => CalendarEvent(
    id: id,
    title: title ?? id,
    categoryId: category,
    startDate: start ?? day(2026, 1, 1),
    rule: rule,
    tracksPresence: tracked,
    perOccurrenceDescriptions: perDay,
    description: description,
    time: time,
    fromPartner: partner,
  );

  CheckSampleSet setOf(
    List<CalendarEvent> events,
    List<ReportSample> samples, {
    Map<String, Map<DateTime, String>> overrides = const {},
    Map<String, EffectiveProfile> profiles = const {},
  }) => CheckSampleSet(
    events: {for (final e in events) e.id: e},
    categoryOf: {for (final e in events) e.id: e.categoryId},
    overrides: overrides,
    profiles: profiles,
    samples: samples,
  );

  ReportSample s(
    String id,
    DateTime d, {
    bool missed = false,
    bool pending = false,
  }) => ReportSample(eventId: id, day: d, missed: missed, pending: pending);

  CalendarCheck check(
    List<CheckRule> rules, {
    CheckMatch match = CheckMatch.all,
    TargetPeriod period = TargetPeriod.week,
    Set<DateTime> excused = const {},
  }) => CalendarCheck(
    id: 'c',
    period: period,
    match: match,
    rules: rules,
    excused: excused,
    createdAt: DateTime.utc(2026),
  );

  CheckRule rule(
    CheckMeasure measure, {
    num target = 1,
    CheckComparison comparison = CheckComparison.atLeast,
    Set<String> categories = const {},
    String contains = '',
    CheckNumber? number,
  }) => CheckRule(
    categoryIds: categories,
    measure: measure,
    comparison: comparison,
    target: target,
    contains: contains,
    number: number,
  );

  // The week of Monday 30 November 2026.
  final week = span(day(2026, 11, 30), day(2026, 12, 6));
  final closedToday = day(2026, 12, 10);

  CheckRuleResult only(
    CheckRule r,
    CheckSampleSet set, {
    DateTime? today,
    DateRange? within,
  }) => CalendarCheckEvaluator.judge(
    check([r]),
    within ?? week,
    set,
    today: today ?? closedToday,
  ).rules.single;

  group('what a rule counts', () {
    final a = ev(
      'a',
      tracked: true,
      time: const EventTime(startMinute: 600, durationMinutes: 45),
    );
    final b = ev('b', title: 'Leg day');
    final set = setOf(
      [a, b],
      [
        s('a', day(2026, 11, 30)),
        s('a', day(2026, 12, 1)),
        s('b', day(2026, 12, 1)),
        s('a', day(2026, 12, 2), missed: true),
      ],
    );

    test('times, days and missed', () {
      expect(only(rule(CheckMeasure.times), set).value, 3);
      expect(only(rule(CheckMeasure.days), set).value, 2);
      expect(only(rule(CheckMeasure.missed), set).value, 1);
      expect(only(rule(CheckMeasure.missed), set).planned, isNull);
    });

    test('hours and minutes, not gated by the category counting hours', () {
      expect(only(rule(CheckMeasure.minutes), set).value, 90);
      expect(only(rule(CheckMeasure.hours), set).value, 1.5);
    });

    test('the categories by stored id and the folded filter', () {
      final other = setOf(
        [a, b, ev('c', category: 'work')],
        [s('a', day(2026, 11, 30)), s('c', day(2026, 11, 30))],
      );
      expect(
        only(rule(CheckMeasure.times, categories: {'work'}), other).value,
        1,
      );
      expect(only(rule(CheckMeasure.times, contains: 'LEG'), set).value, 1);
      final texts = setOf(
        [a],
        [s('a', day(2026, 11, 30)), s('a', day(2026, 12, 1))],
        overrides: {
          'a': {day(2026, 12, 1): 'Spinning class'},
        },
      );
      expect(
        only(rule(CheckMeasure.times, contains: 'spinning'), texts).value,
        1,
      );
    });

    test('the filter reads the whole text; the cut is the number\'s', () {
      // §4.4: the title or the day's text holds it; scanMaxChars bounds
      // the number reader alone. A text past it is folded uncached.
      final within = 'x' * (CheckMetrics.scanMaxChars - 'Spin'.length);
      final past = 'x' * CheckMetrics.scanMaxChars;
      final long = setOf(
        [a],
        [s('a', day(2026, 11, 30)), s('a', day(2026, 12, 1))],
        overrides: {
          'a': {
            day(2026, 11, 30): '${within}Spin',
            day(2026, 12, 1): '${past}Spin',
          },
        },
      );
      final taken = CalendarCheckEvaluator.evidence(
        check([rule(CheckMeasure.times, contains: 'spin')]),
        week,
        long,
        today: closedToday,
      ).rules.single.rows;
      expect(taken.map((r) => r.day), [day(2026, 11, 30), day(2026, 12, 1)]);
      final plain = setOf(
        [a],
        [s('a', day(2026, 11, 30))],
        overrides: {
          'a': {day(2026, 11, 30): '${past}Stretch'},
        },
      );
      expect(
        only(rule(CheckMeasure.times, contains: 'spin'), plain).value,
        0,
        reason: 'the same long prefix, another word: nothing is kept stale',
      );
    });

    test('a long text is folded once, under the memo\'s bound by weight', () {
      // One description every occurrence of a repeating event shares, its
      // word past the number reader's cut.
      final long = '${'y' * 4000}Spinning class ${'z' * 985}';
      final repeating = ev('r', description: long);
      final days = [for (var d = 0; d < 30; d++) day(2025, 3, 1 + d)];
      final before = CalendarCheckEvaluator.foldedTextMemo;
      final value = only(
        rule(CheckMeasure.times, contains: 'spinning'),
        setOf([repeating], [for (final d in days) s('r', d)]),
        within: span(days.first, days.last),
      ).value;
      expect(value, 30);
      final after = CalendarCheckEvaluator.foldedTextMemo;
      expect(after.length, before.length + 1, reason: 'folded and kept once');
      expect(after.weight, before.weight + long.length);
      // More than the bound's worth of long texts, each a day's own.
      const count = CheckMetrics.foldedTextCacheChars ~/ 5000 + 50;
      DateTime nth(int i) => DateTime.utc(2020, 1, 1 + i);
      final perDay = ev('p', perDay: true);
      only(
        rule(CheckMeasure.times, contains: 'spinning'),
        setOf(
          [perDay],
          [for (var i = 0; i < count; i++) s('p', nth(i))],
          overrides: {
            'p': {for (var i = 0; i < count; i++) nth(i): '$i ${'w' * 5000}'},
          },
        ),
        within: span(nth(0), nth(count - 1)),
      );
      expect(
        CalendarCheckEvaluator.foldedTextMemo.weight,
        lessThanOrEqualTo(CheckMetrics.foldedTextCacheChars),
      );
    });

    test('a pending sample is planned, never counted; so is a later day', () {
      final today = day(2026, 12, 2);
      final planned = setOf(
        [a, b],
        [
          s('a', day(2026, 11, 30)),
          s('a', today, pending: true),
          s('b', day(2026, 12, 4)),
          s('b', day(2026, 12, 5)),
        ],
      );
      final times = only(rule(CheckMeasure.times), planned, today: today);
      expect(times.value, 1);
      expect(times.planned, 3);
      final minutes = only(rule(CheckMeasure.minutes), planned, today: today);
      expect(minutes.value, 45);
      expect(minutes.planned, 45, reason: "today's pending session");
      expect(only(rule(CheckMeasure.days), planned, today: today).planned, 3);
      final rows = CalendarCheckEvaluator.evidence(
        check([rule(CheckMeasure.times)]),
        week,
        planned,
        today: today,
      ).rules.single.rows;
      final pending = rows.singleWhere((r) => r.day == today);
      expect(pending.planned, isTrue);
      expect(pending.missed, isFalse);
    });

    test('days: a planned day already counted plans no day', () {
      final today = day(2026, 12, 2);
      final days = only(
        rule(CheckMeasure.days),
        setOf(
          [a, b],
          [
            s('b', today),
            s('a', today, pending: true),
            s('b', day(2026, 12, 4)),
          ],
        ),
        today: today,
      );
      expect((days.value, days.planned), (1, 1));
    });

    group('days, planned and lost', () {
      final thursday = day(2026, 12, 3);
      CheckEvidence evidenceOf(
        CheckRule r,
        List<ReportSample> samples, {
        DateTime? today,
      }) => CalendarCheckEvaluator.evidence(
        check([r]),
        week,
        setOf([a, b], samples),
        today: today ?? thursday,
      );
      num plannedSum(CheckEvidence e) => e.rules.single.rows
          .where((r) => r.planned)
          .fold<num>(0, (sum, r) => sum + (r.added ?? 0));

      test("a pending occurrence on a counted day plans none (AN)", () {
        final evidence = evidenceOf(rule(CheckMeasure.days, target: 3), [
          s('b', day(2026, 11, 30)),
          s('b', thursday),
          s('a', thursday, pending: true),
        ]);
        final result = evidence.rules.single.result;
        expect((result.value, result.planned), (2, 0));
        expect(result.state, CheckRuleState.open);
        final row = evidence.rules.single.rows.singleWhere((r) => r.planned);
        expect(row.day, thursday);
        expect(row.added, 0);
      });

      test('two planned occurrences on one day plan one day', () {
        final evidence = evidenceOf(rule(CheckMeasure.days, target: 3), [
          s('a', day(2026, 12, 5)),
          s('b', day(2026, 12, 5)),
        ]);
        expect(evidence.rules.single.result.planned, 1);
        expect(plannedSum(evidence), 1);
      });

      test('lost when the days left cannot reach it, pending or not', () {
        // Friday: Monday and Tuesday counted, Friday to Sunday left — three
        // days, today's included while nothing on it is counted, pending or
        // not: 2 + 3 reaches 5, never 6.
        final friday = day(2026, 12, 4);
        final counted = [s('b', day(2026, 11, 30)), s('b', day(2026, 12, 1))];
        final pending = [...counted, s('a', friday, pending: true)];
        CheckRuleState stateOf(num target, List<ReportSample> samples) =>
            evidenceOf(
              rule(CheckMeasure.days, target: target),
              samples,
              today: friday,
            ).rules.single.result.state;
        expect(stateOf(6, counted), CheckRuleState.lost);
        expect(stateOf(6, pending), CheckRuleState.lost);
        expect(stateOf(5, counted), CheckRuleState.open);
        expect(stateOf(5, pending), CheckRuleState.open);
      });
    });

    test('tasks by the Report rule: per day, or once per period', () {
      final perDay = ev(
        'p',
        category: 'tasks',
        tracked: true,
        perDay: true,
        rule: const WeeklyRecurrence(weekdays: {1, 2, 3}),
      );
      final shared = ev(
        'sh',
        category: 'tasks',
        description: '- [x] a\n- [x] b\n- [ ] c',
      );
      final tasks = setOf(
        [perDay, shared],
        [
          s('p', day(2026, 11, 30)),
          s('p', day(2026, 12, 1)),
          s('p', day(2026, 12, 2), missed: true),
          s('sh', day(2026, 11, 30)),
          s('sh', day(2026, 12, 3)),
        ],
        overrides: {
          'p': {
            day(2026, 11, 30): '- [x] a\n- [x] b',
            day(2026, 12, 1): '- [x] c\n- [ ] d',
            day(2026, 12, 2): '- [x] z',
          },
        },
      );
      expect(only(rule(CheckMeasure.tasks), tasks).value, 2 + 1 + 1 + 2);
    });

    group('a number', () {
      final n = ev('n', perDay: true);
      final numbers = setOf(
        [n],
        [
          s('n', day(2026, 11, 30)),
          s('n', day(2026, 12, 1)),
          s('n', day(2026, 12, 2)),
        ],
        overrides: {
          'n': {
            day(2026, 11, 30): 'minutes: 30',
            day(2026, 12, 1): 'minutes: 50',
            day(2026, 12, 2): 'rest',
          },
        },
      );
      CheckRule use(
        CheckNumberUse use, {
        num target = 1,
        num threshold = 0,
        CheckComparison comparison = CheckComparison.atLeast,
      }) => rule(
        CheckMeasure.number,
        target: target,
        comparison: comparison,
        number: CheckNumber(key: 'minutes', use: use, threshold: threshold),
      );

      test('every use', () {
        expect(only(use(CheckNumberUse.total), numbers).value, 80);
        expect(only(use(CheckNumberUse.average), numbers).value, 40);
        expect(only(use(CheckNumberUse.highest), numbers).value, 50);
        expect(only(use(CheckNumberUse.lowest), numbers).value, 30);
        expect(
          only(use(CheckNumberUse.timesAtLeast, threshold: 40), numbers).value,
          1,
        );
        expect(
          only(use(CheckNumberUse.timesAtMost, threshold: 30), numbers).value,
          1,
        );
      });

      test('no value is not a pass (J); a total of nothing is 0', () {
        final empty = setOf([n], const []);
        final average = only(
          use(
            CheckNumberUse.average,
            target: 100,
            comparison: CheckComparison.atMost,
          ),
          empty,
        );
        expect(average.value, isNull);
        expect(average.state, CheckRuleState.unsatisfied);
        final total = only(
          use(
            CheckNumberUse.total,
            target: 100,
            comparison: CheckComparison.atMost,
          ),
          empty,
        );
        expect(total.value, 0);
        expect(total.state, CheckRuleState.satisfied);
      });

      test('planned: the total and the times uses only', () {
        final today = day(2026, 11, 30);
        expect(
          only(use(CheckNumberUse.total), numbers, today: today).planned,
          50,
        );
        expect(
          only(use(CheckNumberUse.average), numbers, today: today).planned,
          isNull,
        );
      });

      test("today's pending text joins the total's and the times' plan", () {
        final today = day(2026, 12, 1);
        final pending = setOf(
          [n],
          [
            s('n', day(2026, 11, 30)),
            s('n', today, pending: true),
            s('n', day(2026, 12, 2)),
          ],
          overrides: numbers.overrides,
        );
        final total = only(use(CheckNumberUse.total), pending, today: today);
        expect((total.value, total.planned), (30, 50));
        final times = only(
          use(CheckNumberUse.timesAtLeast, threshold: 40),
          pending,
          today: today,
        );
        expect((times.value, times.planned), (0, 1));
      });

      test('the times uses count a value at the threshold, within 1e-9', () {
        // 0.1 + 0.7 is 0.7999999999999999 and 0.1 + 0.2 is
        // 0.30000000000000004: each is its threshold to the tolerance.
        num? times(CheckNumberUse u, num threshold, String text) => only(
          use(u, threshold: threshold),
          setOf(
            [n],
            [s('n', day(2026, 11, 30))],
            overrides: {
              'n': {day(2026, 11, 30): text},
            },
          ),
        ).value;
        expect(
          times(CheckNumberUse.timesAtLeast, 0.8, 'minutes: 0.1; minutes: 0.7'),
          1,
        );
        expect(
          times(CheckNumberUse.timesAtMost, 0.3, 'minutes: 0.1; minutes: 0.2'),
          1,
        );
      });
    });
  });

  group('the running period (§4.6)', () {
    final friday = day(2026, 12, 4);
    final e = ev('e');
    CheckRuleState stateOf(
      CheckRule r,
      List<ReportSample> samples, {
      Map<DateTime, String> texts = const {},
    }) => only(
      r,
      setOf([e], samples, overrides: {'e': texts}),
      today: friday,
    ).state;
    final two = [s('e', day(2026, 11, 30)), s('e', day(2026, 12, 1))];

    test('a growing at-least rule is secured once satisfied', () {
      expect(
        stateOf(rule(CheckMeasure.times, target: 2), two),
        CheckRuleState.secured,
      );
      expect(
        stateOf(rule(CheckMeasure.times, target: 3), two),
        CheckRuleState.open,
      );
    });

    test('a growing at-most rule is lost once over', () {
      CheckRule atMost(num target) => rule(
        CheckMeasure.times,
        target: target,
        comparison: CheckComparison.atMost,
      );
      expect(stateOf(atMost(1), two), CheckRuleState.lost);
      expect(stateOf(atMost(2), two), CheckRuleState.open);
    });

    test('days: lost early when the days left cannot reach it', () {
      final monday = [s('e', day(2026, 11, 30))];
      // Friday, Saturday and Sunday are left: 1 + 3.
      expect(
        stateOf(rule(CheckMeasure.days, target: 4), monday),
        CheckRuleState.open,
      );
      expect(
        stateOf(rule(CheckMeasure.days, target: 5), monday),
        CheckRuleState.lost,
      );
      // Today counted: Saturday and Sunday are left, 2 + 2.
      final withToday = [...monday, s('e', friday)];
      expect(
        stateOf(rule(CheckMeasure.days, target: 4), withToday),
        CheckRuleState.open,
      );
      expect(
        stateOf(rule(CheckMeasure.days, target: 5), withToday),
        CheckRuleState.lost,
      );
    });

    group('numbers', () {
      CheckRule n(
        CheckNumberUse use,
        CheckComparison comparison, {
        num target = 80,
      }) => rule(
        CheckMeasure.number,
        target: target,
        comparison: comparison,
        number: CheckNumber(key: 'kg', use: use),
      );
      final weighIn = [s('e', day(2026, 11, 30))];
      final texts = {day(2026, 11, 30): 'kg: 79'};

      test('the lowest can only shrink', () {
        expect(
          stateOf(
            n(CheckNumberUse.lowest, CheckComparison.atMost),
            weighIn,
            texts: texts,
          ),
          CheckRuleState.secured,
        );
        expect(
          stateOf(
            n(CheckNumberUse.lowest, CheckComparison.atLeast),
            weighIn,
            texts: texts,
          ),
          CheckRuleState.lost,
        );
        expect(
          stateOf(n(CheckNumberUse.lowest, CheckComparison.atLeast), const []),
          CheckRuleState.open,
          reason: 'no value yet: nothing is decided',
        );
      });

      test('the highest grows; the average waits for the close', () {
        expect(
          stateOf(
            n(CheckNumberUse.highest, CheckComparison.atMost, target: 70),
            weighIn,
            texts: texts,
          ),
          CheckRuleState.lost,
        );
        expect(
          stateOf(
            n(CheckNumberUse.average, CheckComparison.atMost),
            weighIn,
            texts: texts,
          ),
          CheckRuleState.open,
        );
      });

      test('no value yet is open while running, unsatisfied once closed', () {
        // A weigh-in with no number: the occurrence happened, no value did.
        final blank = [s('e', day(2026, 11, 30))];
        for (final use in [
          CheckNumberUse.average,
          CheckNumberUse.highest,
          CheckNumberUse.lowest,
        ]) {
          for (final comparison in CheckComparison.values) {
            final r = n(use, comparison);
            final running = only(r, setOf([e], blank), today: friday);
            expect(running.value, isNull);
            expect(
              running.state,
              CheckRuleState.open,
              reason: '$use $comparison',
            );
            expect(
              only(r, setOf([e], blank)).state,
              CheckRuleState.unsatisfied,
              reason: '$use $comparison, closed',
            );
          }
        }
      });

      test('the period stays open and the streak runs on', () {
        final highest = check([
          n(CheckNumberUse.highest, CheckComparison.atMost),
        ]);
        CheckPeriodResult judge(Map<DateTime, String> texts) =>
            CalendarCheckEvaluator.judge(
              highest,
              week,
              setOf([e], weighIn, overrides: {'e': texts}),
              today: day(2026, 11, 30),
            );
        final monday = judge(const {});
        expect(monday.state, CheckPeriodState.open);
        expect(monday.decided, isFalse);
        CheckPeriodResult kept() => CheckPeriodResult(
          start: day(2026, 11, 23),
          end: day(2026, 11, 29),
          state: CheckPeriodState.kept,
          running: false,
          rules: const [],
          fraction: 1,
        );
        expect(CalendarCheckEvaluator.streakOf([monday, kept(), kept()]), 2);
        expect(judge(texts).state, CheckPeriodState.open, reason: '79 ≤ 80');
        expect(
          judge({day(2026, 11, 30): 'kg: 85'}).state,
          CheckPeriodState.missed,
        );
      });
    });

    test('All and Any', () {
      final secured = rule(CheckMeasure.times, target: 2);
      final lost = rule(
        CheckMeasure.times,
        target: 1,
        comparison: CheckComparison.atMost,
      );
      final open = rule(CheckMeasure.times, target: 5);
      final set = setOf([e], two);
      CheckPeriodResult judge(List<CheckRule> rules, CheckMatch match) =>
          CalendarCheckEvaluator.judge(
            check(rules, match: match),
            week,
            set,
            today: friday,
          );
      expect(
        judge([secured, lost], CheckMatch.all).state,
        CheckPeriodState.missed,
      );
      expect(
        judge([secured, secured], CheckMatch.all).state,
        CheckPeriodState.kept,
      );
      expect(
        judge([secured, open], CheckMatch.all).state,
        CheckPeriodState.open,
      );
      expect(
        judge([lost, secured], CheckMatch.any).state,
        CheckPeriodState.kept,
      );
      expect(
        judge([lost, lost], CheckMatch.any).state,
        CheckPeriodState.missed,
      );
      expect(judge([lost, open], CheckMatch.any).state, CheckPeriodState.open);
      final running = judge([secured], CheckMatch.all);
      expect(running.running, isTrue);
      expect(running.decided, isTrue);
    });

    test('a closed period: every rule, or any', () {
      final set = setOf([e], two);
      CheckPeriodState closed(CheckMatch match) => CalendarCheckEvaluator.judge(
        check([
          rule(CheckMeasure.times, target: 2),
          rule(CheckMeasure.times, target: 3),
        ], match: match),
        week,
        set,
        today: closedToday,
      ).state;
      expect(closed(CheckMatch.all), CheckPeriodState.missed);
      expect(closed(CheckMatch.any), CheckPeriodState.kept);
    });

    group('on course and behind', () {
      final thursday = day(2026, 12, 3);
      CheckPeriodResult judge(
        List<ReportSample> samples, {
        DateTime? today,
        num target = 4,
      }) => CalendarCheckEvaluator.judge(
        check([rule(CheckMeasure.times, target: target)]),
        week,
        setOf([e], samples),
        today: today ?? thursday,
      );
      final monday = s('e', day(2026, 11, 30));
      final ahead = [
        s('e', day(2026, 12, 4)),
        s('e', day(2026, 12, 5)),
        s('e', day(2026, 12, 6)),
      ];

      test('what is planned reaches the target: on course, over behind', () {
        final result = judge([monday, ...ahead]);
        expect(result.rules.single.behind, isTrue);
        expect(result.hint, CheckHint.onCourse);
      });

      test('under the pace past half the period: behind', () {
        expect(judge([monday]).hint, CheckHint.behind);
        expect(
          judge([monday, s('e', day(2026, 12, 1))], target: 3).hint,
          CheckHint.none,
          reason: '2 ≥ 3 × 4 ÷ 7',
        );
      });

      test('before half the period nothing is behind', () {
        expect(judge(const [], today: day(2026, 12, 1)).hint, CheckHint.none);
      });

      test("today's pending occurrence counts toward the course", () {
        final pendingToday = s('e', thursday, pending: true);
        final result = judge([monday, pendingToday, ...ahead.take(2)]);
        expect(result.rules.single.value, 1);
        expect(result.rules.single.planned, 3);
        expect(result.hint, CheckHint.onCourse);
        expect(
          judge([monday, ...ahead.take(2)]).hint,
          CheckHint.behind,
          reason: 'without it 1 + 2 < 4',
        );
      });

      CheckPeriodResult mixed(
        List<CheckRule> rules,
        List<ReportSample> samples, {
        CheckMatch match = CheckMatch.all,
      }) => CalendarCheckEvaluator.judge(
        check(rules, match: match),
        week,
        setOf([e], samples),
        today: thursday,
      );
      final reaches = rule(CheckMeasure.times, target: 4); // 1 + 3 planned
      final lags = rule(CheckMeasure.times, target: 5); // 1 + 3 < 5, behind
      final cap = rule(
        CheckMeasure.times,
        target: 10,
        comparison: CheckComparison.atMost,
      );
      final over = rule(
        CheckMeasure.times,
        target: 0,
        comparison: CheckComparison.atMost,
      );
      final average = rule(
        CheckMeasure.number,
        number: const CheckNumber(key: 'kg', use: CheckNumberUse.average),
      );

      test('all: an open at-most rule does not veto on course', () {
        final result = mixed([reaches, cap], [monday, ...ahead]);
        expect(result.rules.map((r) => r.state), [
          CheckRuleState.open,
          CheckRuleState.open,
        ]);
        expect(result.hint, CheckHint.onCourse);
      });

      test('all: on course needs an open at-least rule, every one', () {
        expect(mixed([cap], [monday, ...ahead]).hint, CheckHint.none);
        expect(
          mixed([reaches, lags], [monday, ...ahead]).hint,
          CheckHint.behind,
        );
      });

      test('any: one open at-least rule on course is enough', () {
        // Neither the lagging rule nor the open cap reaches; `reaches` alone
        // does, and under All the same rules read behind.
        final rules = [lags, cap, reaches];
        final ahead4 = [monday, ...ahead];
        expect(
          mixed(rules, ahead4, match: CheckMatch.any).hint,
          CheckHint.onCourse,
        );
        expect(mixed(rules, ahead4).hint, CheckHint.behind);
      });

      test('behind is judged over the open rules; a lost one is out', () {
        final anyLost = mixed([over, lags], [monday], match: CheckMatch.any);
        expect(anyLost.rules.first.state, CheckRuleState.lost);
        expect(anyLost.state, CheckPeriodState.open);
        expect(anyLost.hint, CheckHint.behind);
        expect(
          mixed([lags, cap], [monday]).hint,
          CheckHint.behind,
          reason: 'all: one open rule behind',
        );
        expect(
          mixed([lags, average], [monday], match: CheckMatch.any).hint,
          CheckHint.none,
          reason: 'any: the average is open and not behind',
        );
      });

      test('the pace waits past the halfway day of a 30-day month', () {
        final november = span(day(2026, 11, 1), day(2026, 11, 30));
        CheckPeriodResult on(int date) => CalendarCheckEvaluator.judge(
          check([
            rule(CheckMeasure.times, target: 10),
          ], period: TargetPeriod.month),
          november,
          setOf([e], const []),
          today: day(2026, 11, date),
        );
        expect(on(15).rules.single.behind, isFalse, reason: '15 ÷ 30 is half');
        expect(on(15).hint, CheckHint.none);
        expect(on(16).rules.single.behind, isTrue);
        expect(on(16).hint, CheckHint.behind);
      });

      test('the pace on a 31-day month and a 365-day year', () {
        CheckPeriodResult on(DateRange period, TargetPeriod p, DateTime d) =>
            CalendarCheckEvaluator.judge(
              check([rule(CheckMeasure.times, target: 10)], period: p),
              period,
              setOf([e], const []),
              today: d,
            );
        final december = span(day(2026, 12, 1), day(2026, 12, 31));
        DateTime dec(int date) => day(2026, 12, date);
        expect(on(december, TargetPeriod.month, dec(15)).hint, CheckHint.none);
        expect(
          on(december, TargetPeriod.month, dec(16)).hint,
          CheckHint.behind,
        );
        final year = span(day(2026, 1, 1), day(2026, 12, 31));
        // The 182nd day of 2026 is 1 July, the 183rd 2 July.
        expect(
          on(year, TargetPeriod.year, day(2026, 7, 1)).hint,
          CheckHint.none,
        );
        expect(
          on(year, TargetPeriod.year, day(2026, 7, 2)).hint,
          CheckHint.behind,
        );
      });

      test('exactly at the pace is not behind; a minute under is', () {
        // 2.45 hours on a week's Thursday: 2.45 × 4 ÷ 7 is 1.4 hours, 84
        // minutes — which floating point reads as 1.4000000000000001.
        CheckRuleResult hours(int minutes) => only(
          rule(CheckMeasure.hours, target: 2.45),
          setOf(
            [
              ev(
                'h',
                time: EventTime(startMinute: 600, durationMinutes: minutes),
              ),
            ],
            [s('h', day(2026, 11, 30))],
          ),
          today: thursday,
        );
        expect(hours(84).behind, isFalse);
        expect(hours(83).behind, isTrue);
      });

      test('behind only for measures that add up (AR)', () {
        final friday = day(2026, 12, 4);
        CheckHint hintOf(CheckRule r, [String? text]) =>
            CalendarCheckEvaluator.judge(
              check([r]),
              week,
              setOf(
                [e],
                [if (text != null) monday],
                overrides: {
                  'e': {day(2026, 11, 30): ?text},
                },
              ),
              today: friday,
            ).hint;
        final highest = rule(
          CheckMeasure.number,
          target: 80,
          number: const CheckNumber(key: 'kg', use: CheckNumberUse.highest),
        );
        expect(hintOf(highest), CheckHint.none, reason: 'nothing logged');
        expect(hintOf(highest, 'kg: 60'), CheckHint.none);
        expect(hintOf(highest, 'kg: 79'), CheckHint.none);
        expect(
          hintOf(rule(CheckMeasure.missed, target: 2)),
          CheckHint.none,
          reason: 'no one works toward missing',
        );
        expect(
          hintOf(rule(CheckMeasure.times, target: 5)),
          CheckHint.behind,
          reason: 'times adds up',
        );
      });

      test('any: behind only when every open rule adds up and lags (AR)', () {
        // An open "at most" can still keep the week, so nothing is said.
        expect(
          mixed([lags, cap], [monday], match: CheckMatch.any).hint,
          CheckHint.none,
        );
        // Days: 1 + Thursday to Sunday reaches 5, so open; 1 < 5 × 4 ÷ 7.
        final lagsInDays = rule(CheckMeasure.days, target: 5);
        expect(
          mixed([lags, lagsInDays], [monday], match: CheckMatch.any).hint,
          CheckHint.behind,
        );
      });

      test('a daily check is never behind in the morning', () {
        final oneDay = span(thursday, thursday);
        CheckPeriodResult daily(List<ReportSample> samples) =>
            CalendarCheckEvaluator.judge(
              check([rule(CheckMeasure.times)], period: TargetPeriod.day),
              oneDay,
              setOf([e], samples),
              today: thursday,
            );
        final morning = daily(const []);
        expect(morning.state, CheckPeriodState.open);
        expect(morning.rules.single.behind, isFalse);
        expect(morning.hint, CheckHint.none);
        expect(
          daily([s('e', thursday, pending: true)]).hint,
          CheckHint.onCourse,
          reason: "tonight's session is still to come",
        );
      });
    });
  });

  group('what stops a check', () {
    bool mine(String id) => id == 'gym';
    CheckBlock? blockOf(CalendarCheck c) =>
        CalendarCheckEvaluator.blockOf(c, isMyCategory: mine);

    test('a rule whose categories are all gone needs a category (Z)', () {
      expect(
        blockOf(
          check([
            rule(CheckMeasure.times, categories: {'gone'}),
          ]),
        ),
        CheckBlock.needsCategory,
      );
      expect(
        blockOf(
          check([
            rule(CheckMeasure.times, categories: {'gone', 'gym'}),
          ]),
        ),
        isNull,
      );
      expect(blockOf(check([rule(CheckMeasure.times)])), isNull);
    });

    test('a broken pattern, an unreadable payload', () {
      CheckBlock? patterned(String key) => blockOf(
        check([
          rule(
            CheckMeasure.number,
            number: CheckNumber(mode: CheckNumberMode.pattern, key: key),
          ),
        ]),
      );
      // Outside the grammar, a count above the cap, longer than the limit.
      for (final key in [
        '(?=a)',
        'a{${CheckMetrics.patternMaxCount + 1}}',
        'a' * (CheckMetrics.patternMaxLength + 1),
      ]) {
        expect(patterned(key), CheckBlock.pattern, reason: key);
      }
      // Nested repeats were refused while Dart's engine ran the pattern;
      // the app's own matcher runs them under its step budget (AI).
      expect(patterned('(a+)+'), isNull);
      expect(
        blockOf(
          CalendarCheck(
            id: 'x',
            createdAt: DateTime.utc(2026),
            isReadable: false,
          ),
        ),
        CheckBlock.unreadable,
      );
    });

    test('a spent pattern is a block of its own; a broken one wins (AW)', () {
      addTearDown(CheckNumberReader.resetForTesting);
      CheckNumberReader.resetForTesting();
      const slow = CheckNumber(
        mode: CheckNumberMode.pattern,
        key: r'(\d).*x|(\d)',
      );
      final reader = CheckNumberReader.of(slow);
      for (var i = 0; i < CheckMetrics.patternRanOutLimit; i++) {
        expect(reader.read('${'1' * 1000}$i').ranOut, isTrue);
      }
      expect(reader.problem, CheckPatternProblem.ranOut);
      final spent = rule(CheckMeasure.number, number: slow);
      final broken = rule(
        CheckMeasure.number,
        number: const CheckNumber(mode: CheckNumberMode.pattern, key: '(?=a)'),
      );
      expect(blockOf(check([spent])), CheckBlock.slowPattern);
      expect(blockOf(check([spent, broken])), CheckBlock.pattern);
      expect(blockOf(check([broken, spent])), CheckBlock.pattern);
      expect(
        blockOf(
          check([
            spent,
            rule(CheckMeasure.times, categories: {'gone'}),
          ]),
        ),
        CheckBlock.needsCategory,
      );
    });
  });

  group('periods', () {
    final e = ev('e');
    final set = setOf([e], [s('e', day(2026, 12, 1))]);

    test('left out, whatever its rules say; after today, future', () {
      final excused = CalendarCheckEvaluator.judge(
        check([rule(CheckMeasure.times)], excused: {day(2026, 12, 3)}),
        week,
        set,
        today: closedToday,
      );
      expect(excused.state, CheckPeriodState.excused);
      final future = CalendarCheckEvaluator.judge(
        check([rule(CheckMeasure.times)]),
        week,
        set,
        today: day(2026, 11, 20),
      );
      expect(future.state, CheckPeriodState.future);
      expect(future.running, isFalse);
    });

    test('left-out starts resolved once decide as the stored days do', () {
      final leftOut = check(
        [rule(CheckMeasure.times)],
        excused: {day(2026, 12, 3)},
      );
      final starts = const CalendarCheckPeriods(
        TargetPeriod.week,
        weekStart: DateTime.monday,
      ).excusedStartsOf(leftOut.excused);
      expect(starts, {week.start});
      CheckPeriodState judge(DateRange within) => CalendarCheckEvaluator.judge(
        leftOut,
        within,
        set,
        today: closedToday,
        excusedStarts: starts,
      ).state;
      expect(judge(week), CheckPeriodState.excused);
      expect(
        judge(span(day(2026, 11, 23), day(2026, 11, 29))),
        isNot(CheckPeriodState.excused),
      );
    });

    test('the meter', () {
      CheckPeriodResult judge(List<CheckRule> rules, CheckMatch match) =>
          CalendarCheckEvaluator.judge(
            check(rules, match: match),
            week,
            setOf([e], [s('e', day(2026, 12, 1)), s('e', day(2026, 12, 2))]),
            today: closedToday,
          );
      expect(
        judge([rule(CheckMeasure.times, target: 5)], CheckMatch.all).fraction,
        0.4,
      );
      expect(
        judge([
          rule(
            CheckMeasure.times,
            target: 1,
            comparison: CheckComparison.atMost,
          ),
        ], CheckMatch.all).fraction,
        1,
      );
      final two = [
        rule(CheckMeasure.times, target: 2),
        rule(CheckMeasure.times, target: 8),
      ];
      expect(judge(two, CheckMatch.all).fraction, 0.5);
      expect(judge(two, CheckMatch.any).fraction, 1);
    });
  });

  group('evidence', () {
    final thursday = day(2026, 12, 3);
    final a = ev(
      'a',
      tracked: true,
      perDay: true,
      time: const EventTime(startMinute: 600, durationMinutes: 45),
    );
    final b = ev(
      'b',
      description: '- [x] one\n- [x] two',
      time: const EventTime(startMinute: 480, durationMinutes: 30),
    );
    final set = setOf(
      [a, b],
      [
        s('a', day(2026, 11, 30)),
        s('b', day(2026, 11, 30)),
        s('a', day(2026, 12, 1), missed: true),
        s('a', day(2026, 12, 2)),
        s('b', day(2026, 12, 2)),
        s('a', thursday, pending: true),
        s('b', day(2026, 12, 4)),
      ],
      overrides: {
        'a': {
          day(2026, 11, 30): 'kg: 3\n- [x] t',
          day(2026, 12, 1): 'kg: 4\n- [x] m\n- [x] n',
          day(2026, 12, 2): 'kg: 5',
          thursday: 'kg: 6\n- [x] p',
        },
      },
    );
    num sumOf(Iterable<CheckEvidenceRow> rows) =>
        rows.fold<num>(0, (sum, r) => sum + (r.added ?? 0));

    for (final (measure, value, planned) in [
      (CheckMeasure.times, 4, 2),
      (CheckMeasure.days, 2, 2),
      (CheckMeasure.minutes, 150, 75),
      (CheckMeasure.hours, 2.5, 1.25),
      (CheckMeasure.missed, 1, null),
      (CheckMeasure.tasks, 1 + 2 + 2, null),
      (CheckMeasure.number, 3 + 5, 6),
    ]) {
      test('${measure.name}: the counted rows add up to the value', () {
        final evidence = CalendarCheckEvaluator.evidence(
          check([
            rule(
              measure,
              number: measure == CheckMeasure.number
                  ? const CheckNumber(key: 'kg')
                  : null,
            ),
          ]),
          week,
          set,
          today: thursday,
        );
        final result = evidence.rules.single.result;
        final rows = evidence.rules.single.rows;
        expect((result.value, result.planned), (value, planned));
        expect(sumOf(rows.where((r) => !r.planned)), result.value);
        if (planned != null) {
          expect(sumOf(rows.where((r) => r.planned)), planned);
        }
        expect(rows.where((r) => r.day == thursday).single.planned, isTrue);
      });
    }
  });

  group('streaks and the share', () {
    CheckPeriodResult p(CheckPeriodState state, {bool running = false}) =>
        CheckPeriodResult(
          start: day(2026, 1, 1),
          end: day(2026, 1, 1),
          state: state,
          running: running,
          rules: const [],
          fraction: 0,
        );
    const kept = CheckPeriodState.kept;
    const missed = CheckPeriodState.missed;
    const open = CheckPeriodState.open;
    const excused = CheckPeriodState.excused;

    test('the streak passes over open and left-out periods', () {
      expect(
        CalendarCheckEvaluator.streakOf([
          p(open, running: true),
          p(kept),
          p(excused),
          p(kept),
          p(missed),
          p(kept),
        ]),
        2,
      );
      expect(
        CalendarCheckEvaluator.streakOf([p(kept, running: true), p(kept)]),
        2,
        reason: 'a secured running period adds one',
      );
      expect(
        CalendarCheckEvaluator.streakOf([p(missed, running: true), p(kept)]),
        0,
        reason: 'a lost running period ends it at 0',
      );
    });

    test('the best streak and the share kept', () {
      final oldestFirst = [
        p(kept),
        p(kept),
        p(missed),
        p(kept),
        p(excused),
        p(kept),
        p(kept),
        p(open, running: true),
      ];
      expect(CalendarCheckEvaluator.bestStreakOf(oldestFirst), 3);
      expect(CalendarCheckEvaluator.shareKept(oldestFirst), 5 / 6);
      expect(CalendarCheckEvaluator.shareKept([p(excused)]), isNull);
    });
  });

  group('the preview (BA)', () {
    // Today is Friday 4 December: Monday, Tuesday and today happened,
    // Wednesday was missed, Thursday is still pending, the weekend is to
    // come. Each day's text holds its own number.
    final today = day(2026, 12, 4);
    final run = ev('run', title: 'Morning run', tracked: true, perDay: true);
    final texts = {
      for (var d = 0; d < 7; d++) day(2026, 11, 30 + d): 'minutes: ${30 + d}',
    };
    final set = setOf(
      [run],
      [
        for (var d = 0; d < 7; d++)
          s('run', day(2026, 11, 30 + d), missed: d == 2, pending: d == 3),
      ],
      overrides: {'run': texts},
    );
    CheckPreview preview(CheckNumber number, {int rows = 2}) =>
        CalendarCheckEvaluator.preview(
          rule(CheckMeasure.number, number: number),
          week,
          set,
          today: today,
          rows: rows,
        );

    setUp(CheckNumberReader.resetForTesting);
    tearDown(CheckNumberReader.resetForTesting);

    test('the newest happened occurrences first, counted past the rows; '
        'never a missed, pending or planned one', () {
      final label = preview(const CheckNumber(key: 'minutes'));
      expect(label.rows.map((r) => (r.day, r.value)), [
        (day(2026, 12, 4), 34),
        (day(2026, 12, 1), 31),
      ]);
      expect(label.rows.first.title, 'Morning run');
      expect(label.rows.first.eventId, 'run');
      expect(label.found, 3);
      expect(label.ranOut, 0);
      expect(label.textsRead, 3);
    });

    test('counts the texts it read, a found value or not, never an empty '
        'one (BU)', () {
      expect(preview(const CheckNumber(key: 'km')).textsRead, 3);
      final blank = setOf(
        [run],
        [
          for (var d = 0; d < 7; d++)
            s('run', day(2026, 11, 30 + d), missed: d == 2, pending: d == 3),
        ],
        overrides: {
          'run': {...texts, day(2026, 12, 1): ''},
        },
      );
      final read = CalendarCheckEvaluator.preview(
        rule(CheckMeasure.number, number: const CheckNumber(key: 'minutes')),
        week,
        blank,
        today: today,
        rows: 2,
      );
      expect(read.found, 2);
      expect(read.textsRead, 2);
      expect(
        preview(
          const CheckNumber(mode: CheckNumberMode.pattern, key: '(x'),
        ).textsRead,
        0,
      );
    });

    // Decided (BU): a text of blanks is a text read — the matcher ran over
    // it, and a short text forgives the same way (AW).
    test('a text of spaces and line breaks is a text read', () {
      final blanks = setOf(
        [run],
        [s('run', day(2026, 12, 4))],
        overrides: {
          'run': {day(2026, 12, 4): '  \n \n'},
        },
      );
      final read = CalendarCheckEvaluator.preview(
        rule(CheckMeasure.number, number: const CheckNumber(key: 'minutes')),
        week,
        blanks,
        today: today,
        rows: 2,
      );
      expect(read.textsRead, 1);
      expect(read.found, 0);
      expect(read.ranOut, 0);
    });

    test('a pattern is read as the label is', () {
      expect(
        preview(
          const CheckNumber(
            mode: CheckNumberMode.pattern,
            key: r'minutes:\s*(\d+)',
          ),
        ),
        preview(const CheckNumber(key: 'minutes')),
      );
    });

    test('a number whose shape is refused answers the empty preview', () {
      for (final number in [
        const CheckNumber(key: '  '),
        const CheckNumber(mode: CheckNumberMode.pattern),
        const CheckNumber(mode: CheckNumberMode.pattern, key: '(minutes'),
        const CheckNumber(mode: CheckNumberMode.pattern, key: 'a{101}'),
        CheckNumber(mode: CheckNumberMode.pattern, key: 'a' * 201),
      ]) {
        expect(preview(number), CheckPreview.empty, reason: number.key);
      }
      expect(
        CalendarCheckEvaluator.preview(
          rule(CheckMeasure.times),
          week,
          set,
          today: today,
          rows: 2,
        ),
        CheckPreview.empty,
      );
    });
  });

  group('parity with the Report', () {
    final today = day(2026, 10, 15); // a Thursday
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
      ]);
    });
    tearDown(() => CalendarCategories.updateCache(const []));

    final events = [
      ev(
        'gym',
        tracked: true,
        perDay: true,
        rule: const WeeklyRecurrence(
          weekdays: {DateTime.monday, DateTime.thursday},
        ),
        start: day(2026, 9, 1),
        time: const EventTime(startMinute: 1080, durationMinutes: 60),
      ),
      ev(
        'yoga',
        rule: const WeeklyRecurrence(weekdays: {DateTime.wednesday}),
        start: day(2026, 9, 1),
        description: '- [x] stretch\n- [x] breathe\n- [ ] plank',
      ),
      ev(
        'run',
        rule: const OneTimeRecurrence(),
        start: day(2026, 10, 3),
        description: 'minutes: 35\n- [x] warm up',
        time: const EventTime(startMinute: 420, durationMinutes: 35),
      ),
      ev(
        'walk',
        category: 'friends',
        start: day(2026, 10, 10),
        time: const EventTime(startMinute: 480, durationMinutes: 30),
      ),
      ev(
        'theirs',
        tracked: true,
        rule: const WeeklyRecurrence(weekdays: {DateTime.monday}),
        start: day(2026, 9, 1),
        partner: true,
      ),
      ev('trip', rule: const OneTimeRecurrence(), start: day(2026, 10, 20)),
    ];

    ReportSampling sample(DateRange within, Set<String> categoryIds) =>
        CalendarReportService.sampling(
          ReportRequest(
            span: within,
            categoryIds: categoryIds,
            events: events,
            today: today,
            weekStart: CalendarWeekStart.monday,
            isMissed: (e, d) => e.id == 'gym' && d == day(2026, 10, 8),
            marksFor: (_) => const {},
            skipsFor: (id) => id == 'gym' ? {day(2026, 10, 5)} : const {},
            descriptionsFor: (id) => id == 'gym'
                ? {
                    day(2026, 10, 1): '- [x] a',
                    day(2026, 10, 8): '- [x] b\n- [x] c',
                    day(2026, 10, 12): '- [ ] d',
                  }
                : const {},
            profileOf: (id) =>
                id == 'gym' ? _hours : EffectiveProfile.unprofiled,
          ),
        );

    CheckSampleSet setFrom(ReportSampling sampling) => CheckSampleSet(
      events: sampling.events,
      categoryOf: sampling.categoryOf,
      overrides: sampling.overrides,
      profiles: sampling.profiles,
      samples: sampling.samples,
    );

    ReportTotals totals(ReportSampling sampling, DateRange counted) =>
        CalendarReportBuilder.foldTotals(
          counted: counted,
          events: sampling.events,
          samples: sampling.samples,
          overrides: sampling.overrides,
          categoryOf: sampling.categoryOf,
          profiles: sampling.profiles,
        );

    for (final (name, within, counted) in [
      (
        'the running month',
        span(day(2026, 10, 1), day(2026, 10, 31)),
        span(day(2026, 10, 1), day(2026, 10, 15)),
      ),
      (
        'a closed month',
        span(day(2026, 9, 1), day(2026, 9, 30)),
        span(day(2026, 9, 1), day(2026, 9, 30)),
      ),
    ]) {
      test('$name: times, missed, tasks and minutes are the Report\'s', () {
        final all = sample(within, const {});
        expect(all.events.containsKey('theirs'), isFalse);
        expect(all.samples.any((x) => x.pending), within.end.isAfter(today));
        final fold = totals(all, counted);
        final monthly = check([
          rule(CheckMeasure.times),
          rule(CheckMeasure.missed),
          rule(CheckMeasure.tasks),
        ], period: TargetPeriod.month);
        final result = CalendarCheckEvaluator.judge(
          monthly,
          within,
          setFrom(all),
          today: today,
        );
        expect(result.rules[0].value, fold.occurrences - fold.missed);
        expect(result.rules[0].value, fold.kept);
        expect(result.rules[1].value, fold.missed);
        expect(result.rules[2].value, fold.tasksTicked);
        expect(fold.occurrences, greaterThan(0));
        expect(fold.tasksTicked, greaterThan(0));

        final gym = sample(within, const {'gym'});
        final hours = CalendarCheckEvaluator.judge(
          check([
            rule(CheckMeasure.minutes, categories: {'gym'}),
          ], period: TargetPeriod.month),
          within,
          setFrom(gym),
          today: today,
        );
        expect(hours.rules.single.value, totals(gym, counted).minutesKept);
        expect(hours.rules.single.value, greaterThan(0));
      });
    }
  });
}
