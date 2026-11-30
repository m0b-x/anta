import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/constants/category_kinds.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_report.dart';
import 'package:anta/models/category_profile.dart';
import 'package:anta/models/report_breakdown.dart';
import 'package:anta/models/report_detail.dart';
import 'package:anta/utils/report_detail_labels.dart';
import 'package:anta/utils/report_labels.dart';

/// A detail page's words (the details spec §6.3, §10): every measure's
/// caption per tense, the templates' drop rules, the Average over
/// part-periods, the period names, and the spoken label.
void main() {
  setUpAll(initializeDateFormatting);

  const sep = ReportLabels.separator;
  const events = ReportBreakdownMeasure.events;
  const attendance = ReportBreakdownMeasure.attendance;
  const hours = ReportBreakdownMeasure.hours;
  const tasks = ReportBreakdownMeasure.tasks;
  const money = ReportBreakdownMeasure.money;

  ReportDetailLabels labelsIn(
    String locale, {
    String currencySymbol = '',
    bool currencySuffix = false,
  }) => ReportDetailLabels(
    ReportLabels(
      lookupAppLocalizations(Locale(locale)),
      currencySymbol: currencySymbol,
      currencySuffix: currencySuffix,
    ),
  );

  // Built on first use, once the date symbols are loaded.
  late final en = labelsIn('en');

  ReportBreakdownCell cell({
    int occurrences = 0,
    int? kept,
    int missed = 0,
    int attended = 0,
    int tracked = 0,
    int minutes = 0,
    int ticked = 0,
    int taskItems = 0,
    int ahead = 0,
    int spent = 0,
    int received = 0,
  }) => ReportBreakdownCell(
    totals: ReportTotals(
      occurrences: occurrences,
      kept: kept ?? occurrences - missed,
      missed: missed,
      attended: attended,
      tracked: tracked,
      minutesKept: minutes,
      minutesAll: minutes,
      tasksTicked: ticked,
      tasksTotal: taskItems,
    ),
    ahead: ahead,
    spentCents: spent,
    receivedCents: received,
  );

  ReportBreakdownBucket bucket(
    DateTime start,
    DateTime end, {
    required int countedDays,
    required int unitDays,
    ReportBreakdownCell? of,
  }) => ReportBreakdownBucket(
    start: start,
    end: end,
    countedDays: countedDays,
    unitDays: unitDays,
    cell: of ?? cell(),
  );

  ReportBreakdown breakdownOf(
    List<ReportBreakdownBucket> buckets, {
    ReportTrendUnit unit = ReportTrendUnit.month,
    ReportTense tense = ReportTense.past,
    ReportBreakdownCell? total,
  }) => ReportBreakdown(
    scope: const ReportScopeAll(),
    unit: unit,
    units: {unit},
    tense: tense,
    buckets: buckets,
    total: total ?? cell(),
    parts: const [],
    categoryIds: const [],
  );

  group('captions, first figure bare', () {
    test('Events in a past, a current and a plan tense', () {
      final past = cell(occurrences: 19, missed: 1);
      expect(en.caption(past, events, ReportTense.past), '18${sep}1 missed');
      expect(
        en.caption(
          cell(occurrences: 19, missed: 1, ahead: 1),
          events,
          ReportTense.current,
        ),
        '18${sep}1 missed${sep}1 ahead',
      );
      expect(
        en.caption(cell(ahead: 17), events, ReportTense.current),
        '17 ahead',
        reason: 'a period wholly after today reads what is ahead (D7)',
      );
      expect(
        en.caption(cell(occurrences: 12), events, ReportTense.future),
        '12 planned',
      );
      expect(en.caption(cell(), events, ReportTense.past), 'Nothing');
    });

    test('Attendance, and Not tracked where events happened untracked', () {
      final kept = cell(occurrences: 12, attended: 9, tracked: 12);
      expect(
        en.caption(kept, attendance, ReportTense.past),
        '9 of 12${sep}75 %',
      );
      expect(
        en.caption(
          cell(occurrences: 12, attended: 9, tracked: 12, ahead: 2),
          attendance,
          ReportTense.current,
        ),
        '9 of 12${sep}75 %${sep}2 ahead',
      );
      expect(
        en.caption(cell(occurrences: 5), attendance, ReportTense.past),
        'Not tracked',
      );
      expect(en.caption(cell(), attendance, ReportTense.past), 'Nothing');
    });

    test('Hours, Tasks and Money in every tense', () {
      for (final tense in ReportTense.values) {
        expect(
          en.caption(cell(occurrences: 3, minutes: 870), hours, tense),
          '14.5 h',
        );
        expect(
          en.caption(
            cell(occurrences: 3, ticked: 9, taskItems: 12),
            tasks,
            tense,
          ),
          '9 of 12',
        );
        expect(en.caption(cell(occurrences: 3), hours, tense), 'Nothing');
      }
      final lei = labelsIn('en', currencySymbol: 'lei', currencySuffix: true);
      expect(
        lei.caption(
          cell(spent: 24000, received: 8000),
          money,
          ReportTense.past,
        ),
        '240 lei spent${sep}80 lei received',
      );
      expect(
        lei.caption(cell(received: 8000), money, ReportTense.past),
        '80 lei received',
      );
    });

    test('de and ro write their own words', () {
      final past = cell(occurrences: 19, missed: 1);
      expect(
        labelsIn('de').caption(past, events, ReportTense.past),
        '18${sep}1 verpasst',
      );
      expect(
        labelsIn('ro').caption(past, events, ReportTense.past),
        '18${sep}1 ratat',
      );
    });
  });

  group('templates', () {
    test('ahead only in a current span, missed only where something is '
        'tracked, a plan its plan', () {
      final pastUntracked = en.captionTemplates(
        events,
        ReportTense.past,
        tracks: false,
      );
      expect(pastUntracked, ['Nothing', '888']);
      final pastTracked = en.captionTemplates(
        events,
        ReportTense.past,
        tracks: true,
      );
      expect(pastTracked, contains('888${sep}888 missed'));
      expect(pastTracked.where((t) => t.contains('ahead')), isEmpty);
      final current = en.captionTemplates(
        events,
        ReportTense.current,
        tracks: true,
      );
      expect(current, contains('888${sep}888 missed${sep}888 ahead'));
      expect(en.captionTemplates(events, ReportTense.future, tracks: true), [
        'Nothing',
        '888 planned',
      ]);
      expect(en.captionTemplates(attendance, ReportTense.past, tracks: true), [
        'Nothing',
        '888 of 888${sep}100 %',
        'Not tracked',
      ]);
    });

    test('every measure templates its widest figure and Nothing', () {
      for (final measure in ReportBreakdownMeasure.values) {
        final templates = en.captionTemplates(
          measure,
          ReportTense.current,
          tracks: true,
        );
        expect(templates.first, 'Nothing', reason: measure.name);
        expect(templates.length, greaterThan(1), reason: measure.name);
      }
      expect(
        en.captionTemplates(hours, ReportTense.past, tracks: false),
        contains('888.8 h'),
      );
    });
  });

  group('Average (D11)', () {
    test('a month by weeks whose first week holds one day weighs it by its '
        'share of the week', () {
      final weeks = [
        bucket(
          DateTime.utc(2026, 11, 1),
          DateTime.utc(2026, 11, 1),
          countedDays: 1,
          unitDays: 7,
        ),
        for (var i = 0; i < 4; i++)
          bucket(
            DateTime.utc(2026, 11, 2 + 7 * i),
            DateTime.utc(2026, 11, 8 + 7 * i),
            countedDays: 7,
            unitDays: 7,
          ),
      ];
      final breakdown = breakdownOf(
        weeks,
        unit: ReportTrendUnit.week,
        total: cell(occurrences: 29, minutes: 29 * 60),
      );
      expect(
        ReportDetailLabels.countedUnits(breakdown),
        closeTo(4 + 1 / 7, 1e-9),
      );
      expect(en.average(breakdown, events), '7 a week');
      expect(en.average(breakdown, hours), '7 h a week');
      expect(en.average(breakdown, attendance), isNull);
      expect(en.average(breakdown, tasks), isNull);
    });

    test('one decimal through the locale, and none under one whole unit or '
        'with one period', () {
      final days = [
        for (var d = 1; d <= 4; d++)
          bucket(
            DateTime.utc(2026, 10, d),
            DateTime.utc(2026, 10, d),
            countedDays: 1,
            unitDays: 1,
          ),
      ];
      final breakdown = breakdownOf(
        days,
        unit: ReportTrendUnit.day,
        total: cell(occurrences: 10),
      );
      expect(en.average(breakdown, events), '2.5 a day');
      expect(labelsIn('de').average(breakdown, events), '2,5 pro Tag');

      final ahead = breakdownOf(
        [
          for (final b in days)
            bucket(b.start, b.end, countedDays: 0, unitDays: 1),
        ],
        unit: ReportTrendUnit.day,
        total: cell(occurrences: 10),
      );
      expect(en.average(ahead, events), isNull);
      expect(
        en.average(
          breakdownOf([days.first], unit: ReportTrendUnit.day),
          events,
        ),
        isNull,
      );
    });
  });

  group('period names', () {
    test('a week across two months names both, a week inside one names the '
        'month once', () {
      final across = bucket(
        DateTime.utc(2026, 9, 28),
        DateTime.utc(2026, 10, 4),
        countedDays: 7,
        unitDays: 7,
      );
      final inside = bucket(
        DateTime.utc(2026, 10, 5),
        DateTime.utc(2026, 10, 11),
        countedDays: 7,
        unitDays: 7,
      );
      final breakdown = breakdownOf([
        across,
        inside,
      ], unit: ReportTrendUnit.week);
      final label = en.periodLabel(across, breakdown);
      expect(label, contains('Sep'));
      expect(label, contains('Oct'));
      expect(label, isNot(contains('2026')));
      // The figures are bound to their words by no-break spaces.
      expect(
        en.periodLabel(inside, breakdown).replaceAll(' ', ' '),
        'Oct 5 – 11',
      );
    });

    test('a month names its year only when the span crosses one', () {
      final december = bucket(
        DateTime.utc(2025, 12, 1),
        DateTime.utc(2025, 12, 31),
        countedDays: 31,
        unitDays: 31,
      );
      final january = bucket(
        DateTime.utc(2026, 1, 1),
        DateTime.utc(2026, 1, 31),
        countedDays: 31,
        unitDays: 31,
      );
      final across = breakdownOf([december, january]);
      expect(en.periodLabel(december, across), 'December 2025');
      expect(en.periodLabel(january, across), 'January 2026');
      final inside = breakdownOf([january]);
      expect(en.periodLabel(january, inside), 'January');
    });

    test('the spoken label carries the units', () {
      final october = bucket(
        DateTime.utc(2026, 10, 1),
        DateTime.utc(2026, 10, 31),
        countedDays: 31,
        unitDays: 31,
        of: cell(occurrences: 19, missed: 1),
      );
      expect(
        en.periodRowSpoken(october, breakdownOf([october]), events),
        'October: 18 events, 1 missed',
      );
      expect(
        en.periodRowSpoken(
          bucket(
            october.start,
            october.end,
            countedDays: 31,
            unitDays: 31,
            of: cell(occurrences: 12, attended: 9, tracked: 12),
          ),
          breakdownOf([october]),
          attendance,
        ),
        'October: 9 of 12 attended, 75 percent',
      );
    });

    test('a period holding only what is ahead says its unit aloud; the '
        'drawn caption stays bare', () {
      final november = bucket(
        DateTime.utc(2026, 11, 1),
        DateTime.utc(2026, 11, 30),
        countedDays: 0,
        unitDays: 30,
        of: cell(ahead: 34),
      );
      final current = breakdownOf([november], tense: ReportTense.current);
      expect(
        en.periodRowSpoken(november, current, events),
        'November: 34 events ahead',
      );
      expect(
        en.periodRowSpoken(november, current, attendance),
        'November: 34 events ahead',
      );
      expect(
        en.caption(november.cell, events, ReportTense.current),
        '34 ahead',
      );
      expect(
        labelsIn('de').spokenFacts(cell(ahead: 1), events, ReportTense.current),
        '1 Termin anstehend',
      );
      expect(
        labelsIn('ro').spokenFacts(cell(ahead: 3), events, ReportTense.current),
        '3 evenimente rămase',
      );
    });
  });

  test('a row shows a figure exactly where its caption holds one', () {
    final untimed = cell(occurrences: 4);
    final ahead = cell(ahead: 5);
    final untracked = cell(occurrences: 4, ahead: 2);
    for (final (what, value, measure, shows) in [
      ('untimed events', untimed, hours, false),
      ('untimed events', untimed, tasks, false),
      ('untimed events', untimed, events, true),
      ('untimed events', untimed, attendance, false),
      ('a future month', ahead, hours, false),
      ('a future month', ahead, tasks, false),
      ('a future month', ahead, events, true),
      ('a future month', ahead, attendance, true),
      ('untracked with some ahead', untracked, attendance, false),
      ('nothing', cell(), events, false),
      ('money', cell(spent: 100), money, true),
    ]) {
      expect(
        en.showsFigure(value, measure),
        shows,
        reason:
            '$what under ${measure.name}: '
            '"${en.caption(value, measure, ReportTense.current)}"',
      );
    }
  });

  test('the Total and Average templates write 8s and drop as the periods\' '
      'drop', () {
    final current = en.totalTemplates(
      events,
      ReportTense.current,
      tracks: true,
    );
    expect(current, ['888 events${sep}888 missed${sep}888 ahead']);
    expect(en.totalTemplates(events, ReportTense.past, tracks: false), [
      '888 events',
    ]);
    expect(en.totalTemplates(events, ReportTense.future, tracks: true), [
      '888 planned',
    ]);
    expect(en.totalTemplates(tasks, ReportTense.past, tracks: false), [
      '888 of 888 tasks',
    ]);
    expect(en.averageTemplates(events), hasLength(3));
    expect(en.averageTemplates(events).first, '888.8 a day');
  });

  test('the Total words name their units', () {
    expect(
      en.total(
        cell(occurrences: 19, missed: 1, ahead: 2),
        events,
        ReportTense.current,
      ),
      '18 events${sep}1 missed${sep}2 ahead',
    );
    expect(
      en.total(
        cell(occurrences: 12, attended: 9, tracked: 12),
        attendance,
        ReportTense.past,
      ),
      '9 of 12 attended${sep}75 %',
    );
    expect(
      en.total(cell(ticked: 9, taskItems: 12), tasks, ReportTense.past),
      '9 of 12 tasks',
    );
    expect(
      en.total(cell(occurrences: 12), events, ReportTense.future),
      '12 planned',
    );
  });

  group('the Goal page', () {
    // A figure is bound to its words by a no-break space (W).
    String plain(String text) => text.replaceAll(' ', ' ');
    final weekStart = DateTime.utc(2026, 10, 26);
    final weekEnd = DateTime.utc(2026, 11, 1);

    ReportGoalPeriod periodOf(
      int value,
      GoalState state, {
      DateTime? start,
      DateTime? end,
    }) => ReportGoalPeriod(
      start: start ?? weekStart,
      end: end ?? weekEnd,
      value: value,
      expected: 0,
      state: state,
    );

    ReportGoal goalOf(
      ReportMeasure measure,
      TargetKind kind,
      int value, {
      TargetPeriod? period = TargetPeriod.week,
      List<ReportGoalPeriod> periods = const [],
      ReportGapState? gap,
    }) => ReportGoal(
      categoryId: 'gym',
      measure: measure,
      target: ReportTarget(kind: kind, value: value, period: period),
      periods: periods,
      gap: gap,
    );

    test('a period\'s caption in each unit: the card\'s value and target, '
        'then the period\'s state', () {
      final lei = labelsIn('en', currencySymbol: 'lei', currencySuffix: true);
      final cases = [
        (
          en,
          goalOf(ReportMeasure.count, TargetKind.atLeast, 3),
          periodOf(2, GoalState.onPace),
          '2 of 3 · on pace',
        ),
        (
          en,
          goalOf(ReportMeasure.events, TargetKind.atLeast, 3),
          periodOf(3, GoalState.met),
          '3 of 3 · met',
        ),
        (
          en,
          goalOf(ReportMeasure.hours, TargetKind.atMost, 40 * 60),
          periodOf(44 * 60, GoalState.over),
          '44 h of 40 · over',
        ),
        (
          en,
          goalOf(ReportMeasure.attendance, TargetKind.atLeast, 4),
          periodOf(1, GoalState.behind),
          '1 of 4 · behind',
        ),
        (
          en,
          goalOf(ReportMeasure.tasks, TargetKind.atLeast, 10),
          periodOf(6, GoalState.missed),
          '6 of 10 · missed',
        ),
        (
          lei,
          goalOf(ReportMeasure.money, TargetKind.budget, 120000),
          periodOf(24000, GoalState.met),
          '240 lei of 1,200 · met',
        ),
      ];
      for (final (labels, goal, period, caption) in cases) {
        expect(plain(labels.goalPeriodCaption(goal, period)), caption);
      }
    });

    test('every state a period holds has its word, the card\'s own', () {
      final goal = goalOf(ReportMeasure.count, TargetKind.atLeast, 3);
      expect(
        {
          for (final state in GoalState.values)
            state: plain(en.goalPeriodCaption(goal, periodOf(1, state))),
        },
        {
          GoalState.met: '1 of 3 · met',
          GoalState.onPace: '1 of 3 · on pace',
          GoalState.behind: '1 of 3 · behind',
          GoalState.over: '1 of 3 · over',
          GoalState.missed: '1 of 3 · missed',
          GoalState.notDue: '1 of 3 · not started',
          GoalState.future: '1 of 3 · planned',
        },
      );
    });

    test('the templates write the value a digit wider than the target, '
        'beside every state word', () {
      final count = en.goalPeriodTemplates(
        goalOf(ReportMeasure.count, TargetKind.atLeast, 3),
      );
      expect(count, hasLength(GoalState.values.length));
      expect(plain(count.first), '88 of 8 · met');
      expect(plain(count[5]), '88 of 8 · not started');
      final hours = en.goalPeriodTemplates(
        goalOf(ReportMeasure.hours, TargetKind.atMost, 40 * 60),
      );
      expect(plain(hours.first), '888.8 h of 88.8 · met');
    });

    test('a period far over its target widens the value to its own digits '
        '(D22)', () {
      final budget = goalOf(
        ReportMeasure.money,
        TargetKind.budget,
        20000,
        period: TargetPeriod.month,
        periods: [periodOf(1200000, GoalState.over)],
      );
      expect(ReportDetailLabels.goalPeriodDigits(budget), 5);
      final lei = labelsIn('en', currencySymbol: 'lei', currencySuffix: true);
      expect(
        plain(lei.goalPeriodTemplates(budget).first),
        '88,888 lei of 888 · met',
      );
      expect(
        ReportDetailLabels.goalPeriodDigits(
          goalOf(ReportMeasure.count, TargetKind.atLeast, 3),
        ),
        2,
        reason: 'one more than the target\'s',
      );
    });

    test('the period rows\' names: a week whole, a month, a year; the '
        'section by the goal\'s period', () {
      final week = periodOf(
        3,
        GoalState.met,
        start: DateTime.utc(2026, 9, 28),
        end: DateTime.utc(2026, 10, 4),
      );
      expect(
        plain(en.goalPeriodLabel(TargetPeriod.week, week, periods: [week])),
        'Sep 28 – Oct 4',
      );
      final october = periodOf(
        3,
        GoalState.met,
        start: DateTime.utc(2026, 10, 1),
        end: DateTime.utc(2026, 10, 31),
      );
      expect(
        en.goalPeriodLabel(TargetPeriod.month, october, periods: [october]),
        'October',
      );
      final year = periodOf(
        3,
        GoalState.met,
        start: DateTime.utc(2026, 1, 1),
        end: DateTime.utc(2026, 12, 31),
      );
      expect(
        en.goalPeriodLabel(TargetPeriod.year, year, periods: [year]),
        '2026',
      );
      expect(en.goalSection(TargetPeriod.week), 'Weeks');
      expect(en.goalSection(TargetPeriod.year), 'Year');
    });

    test('the gap rows\' words: the limit, the last time, over a year, the '
        'longest gap', () {
      final within = goalOf(
        ReportMeasure.lastSeen,
        TargetKind.maxGap,
        14,
        period: null,
        gap: const ReportGapState(
          daysSince: 3,
          limit: 14,
          state: GapState.within,
        ),
      );
      final measures = ReportMeasures(
        categoryId: 'gym',
        primary: ReportMeasure.lastSeen,
        lastSeenDay: DateTime.utc(2026, 10, 27),
        lastSeenDays: 3,
        longestGapDays: 9,
      );
      expect(plain(en.gapLast(within, measures)!), 'Oct 27 · 3 days ago');
      expect(en.gapLongest(measures), '9 days');
      final beyond = goalOf(
        ReportMeasure.lastSeen,
        TargetKind.maxGap,
        14,
        period: null,
        gap: const ReportGapState(
          daysSince: 366,
          limit: 14,
          state: GapState.overdue,
          beyondLookback: true,
        ),
      );
      expect(en.gapLast(beyond, measures), 'over a year ago');
      final never = goalOf(
        ReportMeasure.lastSeen,
        TargetKind.maxGap,
        14,
        period: null,
      );
      expect(en.gapLast(never, measures), isNull);
      expect(
        en.gapLongest(
          const ReportMeasures(
            categoryId: 'gym',
            primary: ReportMeasure.lastSeen,
          ),
        ),
        isNull,
      );
      expect(en.gapLongestTemplates(), ['888 days']);
      final last = en.gapLastTemplates();
      expect(last, hasLength(DateTime.monthsPerYear + 1));
      expect(plain(last.first), 'Jan 28 · 888 days ago');
      expect(last.last, 'over a year ago');
      expect(plain(en.goalTargetTemplates(within).single), contains('888'));
    });
  });

  group('the When page', () {
    String plain(String text) => text.replaceAll(' ', ' ');

    test('a weekday\'s or an hour\'s caption: its hours and share, under '
        'one percent, nothing', () {
      expect(plain(en.whenCaption(870, 22)), '14.5 h · 22 %');
      expect(plain(en.whenCaption(20, 0)), '20 min · < 1 %');
      expect(en.whenCaption(0, 0), 'Nothing');
      expect(
        en.whenSpoken('Monday', 870, 22),
        'Monday: ${en.labels.hoursSpoken(870)}, 22 percent',
      );
      expect(en.whenSpoken('Monday', 0, 0), 'Monday: Nothing');
      expect(plain(labelsIn('de').whenCaption(870, 22)), '14,5 Std. · 22 %');
      expect(plain(labelsIn('ro').whenCaption(0, 0)), 'Nimic');
    });

    test('the templates hold the widest figure and the two words', () {
      expect(en.whenTemplates().map(plain), [
        '888.8 h · 100 %',
        '888.8 h · < 1 %',
        'Nothing',
      ]);
    });

    test('an hour as the phone writes it, 12 h and 24 h', () {
      // intl binds the day period with a narrow no-break space.
      String spaced(String text) => text.replaceAll(' ', ' ');
      expect(spaced(en.hourLabel(18, use24Hour: false)), '6 PM');
      expect(en.hourLabel(18, use24Hour: true), '18:00');
      expect(spaced(en.hourLabel(0, use24Hour: false)), '12 AM');
      expect(labelsIn('de').hourLabel(18, use24Hour: false), '18:00');
    });

    test('the weekdays count from the week start', () {
      expect(en.weekdayName(CalendarWeekStart.monday, 0), 'Monday');
      expect(en.weekdayName(CalendarWeekStart.sunday, 0), 'Sunday');
      expect(en.weekdayName(CalendarWeekStart.sunday, 6), 'Saturday');
      expect(labelsIn('ro').weekdayName(CalendarWeekStart.monday, 0), 'luni');
    });
  });

  group('the widest figure (D22)', () {
    test('small figures keep the standing digits; a four-digit count, a '
        'thousand hours and a year of rent widen theirs', () {
      final small = breakdownOf([
        bucket(
          DateTime.utc(2026, 10, 1),
          DateTime.utc(2026, 10, 31),
          countedDays: 31,
          unitDays: 31,
          of: cell(occurrences: 32, minutes: 600, spent: 120000),
        ),
      ]);
      expect(
        ReportDetailLabels.digitsOf(small),
        ReportDetailLabels.standardDigits,
      );
      expect(ReportDetailLabels.standardDigits, (
        counts: 3,
        hours: 3,
        money: 4,
      ));
      final large = breakdownOf(
        [
          bucket(
            DateTime.utc(2026, 10, 1),
            DateTime.utc(2026, 10, 31),
            countedDays: 31,
            unitDays: 31,
            of: cell(occurrences: 20, ahead: 1460),
          ),
        ],
        total: cell(
          occurrences: 20,
          minutes: 1500 * Duration.minutesPerHour,
          spent: 1234567,
        ),
      );
      expect(ReportDetailLabels.digitsOf(large), (
        counts: 4,
        hours: 4,
        money: 5,
      ));
    });

    test('the templates write their figures at the digits given, '
        'locale-formatted; without them the standing ones', () {
      const wide = (counts: 4, hours: 4, money: 5);
      expect(
        en.captionTemplates(
          events,
          ReportTense.current,
          tracks: true,
          digits: wide,
        )[1],
        '8,888${sep}8,888 missed${sep}8,888 ahead',
      );
      expect(
        en.captionTemplates(events, ReportTense.current, tracks: true)[1],
        '888${sep}888 missed${sep}888 ahead',
      );
      final lei = labelsIn('ro', currencySymbol: 'lei', currencySuffix: true);
      String plain(String text) => text.replaceAll(' ', ' ');
      expect(
        plain(
          lei.captionTemplates(
            money,
            ReportTense.past,
            tracks: false,
            digits: wide,
          )[1],
        ),
        plain('88.888 lei cheltuiți${sep}88.888 lei primiți'),
      );
      expect(
        plain(
          en
              .totalTemplates(
                hours,
                ReportTense.past,
                tracks: false,
                digits: wide,
              )
              .single,
        ),
        '8,888.8 h',
      );
      expect(
        plain(en.averageTemplates(events, digits: wide).first),
        '8,888.8 a day',
      );
    });

    test('a count past three digits reads alike in every figure of a '
        'caption', () {
      expect(
        en.caption(
          cell(occurrences: 2694, missed: 1234, ahead: 1001),
          events,
          ReportTense.current,
        ),
        '1,460${sep}1,234 missed${sep}1,001 ahead',
      );
      expect(
        en.caption(cell(occurrences: 1500), events, ReportTense.future),
        '1,500 planned',
      );
      expect(
        en.total(cell(ticked: 3, taskItems: 1200), tasks, ReportTense.past),
        '3 of 1,200 tasks',
      );
      expect(
        labelsIn('de').caption(
          cell(occurrences: 2694, missed: 1234),
          events,
          ReportTense.past,
        ),
        '1.460${sep}1.234 verpasst',
      );
    });
  });

  group('names (D23)', () {
    final october = (
      start: DateTime.utc(2026, 10, 1),
      end: DateTime.utc(2026, 10, 31),
    );
    final today = DateTime.utc(2026, 10, 28);
    final report = CalendarReport(
      span: october,
      today: today,
      tense: CalendarReport.tenseOf(span: october, today: today),
      countedTo: CalendarReport.countedToOf(span: october, today: today),
      events: {
        'e-run': CalendarEvent(
          id: 'e-run',
          title: 'Run',
          categoryId: 'other',
          startDate: DateTime.utc(2026, 10, 3),
        ),
      },
      tiles: const [],
      skippedDays: 0,
      aheadCount: 0,
      categories: const [],
      missed: const [],
      ahead: const [],
    );

    test('an event the report does not hold is titled with the section and '
        'takes the nameless caption, never its id', () {
      const gone = ReportTimeDetail(ReportScopeEvent('e-gone'));
      expect(en.title(gone, report), 'Over time');
      expect(en.emptyCaption(gone, report), 'Nothing in this period.');
      expect(en.title(gone, null), 'Over time');
      const run = ReportTimeDetail(ReportScopeEvent('e-run'));
      expect(en.title(run, report), 'Run');
      expect(en.emptyCaption(run, report), 'Run has nothing in this period.');
    });

    test('the whole report and When say the nameless sentence; an area and '
        'a tag are named', () {
      expect(
        en.emptyCaption(const ReportTimeDetail(ReportScopeAll()), report),
        'Nothing in this period.',
      );
      expect(
        en.title(const ReportTimeDetail(ReportScopeAll()), report),
        'Over time',
      );
      expect(
        en.emptyCaption(const ReportWhenDetail(), report),
        'Nothing in this period.',
      );
      expect(en.title(const ReportWhenDetail(), report), 'When');
      expect(
        en.emptyCaption(const ReportTimeDetail(ReportScopeTag('knee')), report),
        '#knee has nothing in this period.',
      );
      expect(
        en.emptyCaption(
          const ReportTimeDetail(ReportScopeArea(LifeArea.work)),
          report,
        ),
        endsWith(' has nothing in this period.'),
      );
    });
  });
}
