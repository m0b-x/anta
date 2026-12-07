import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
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

    test('a pending sample is dropped; a later day is planned', () {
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
      expect(times.planned, 2);
      expect(
        only(rule(CheckMeasure.minutes), planned, today: today).planned,
        0,
      );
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
      expect(
        blockOf(
          check([
            rule(
              CheckMeasure.number,
              number: const CheckNumber(
                mode: CheckNumberMode.pattern,
                key: '(a+)+',
              ),
            ),
          ]),
        ),
        CheckBlock.pattern,
      );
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
