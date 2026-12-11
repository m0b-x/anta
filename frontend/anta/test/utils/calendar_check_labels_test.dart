import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/report_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/utils/calendar_check_row_state.dart';
import 'package:anta/utils/calendar_check_rule_problem.dart';
import 'package:anta/utils/report_labels.dart';

/// The labels with their no-break spaces made plain, so an expectation
/// reads as the line does.
String plain(String text) => text.replaceAll(' ', ' ');

CalendarCategory category(String id, String name, int order) =>
    CalendarCategory(
      id: id,
      name: name,
      colorValue: 0xFF000000,
      iconKey: '',
      sortOrder: order,
      isBuiltIn: false,
    );

/// The catalogue's order: Cardio, Running, Swim, Yoga, Gym.
final catalogue = [
  category('cardio', 'Cardio', 0),
  category('running', 'Running', 1),
  category('swim', 'Swim', 2),
  category('yoga', 'Yoga', 3),
  category('gym', 'Gym', 4),
];

CheckLabels labelsIn(String locale) =>
    CheckLabels(lookupAppLocalizations(Locale(locale)), categories: catalogue);

final created = DateTime.utc(2026, 1, 1);

CalendarCheck checkOf(
  List<CheckRule> rules, {
  TargetPeriod period = TargetPeriod.week,
  bool enabled = true,
  String name = '',
  bool readable = true,
}) => CalendarCheck(
  id: 'c1',
  name: name,
  period: period,
  rules: rules,
  enabled: enabled,
  isReadable: readable,
  createdAt: created,
);

const cardio5 = CheckRule(categoryIds: {'cardio'}, target: 5);

/// The week of Mon Nov 30 – Sun Dec 6, 2026; today is Thursday Dec 3.
final today = DateTime.utc(2026, 12, 3);
CheckTimeframe frame(CheckScale scale, DateTime day) =>
    CheckTimeframe.holding(scale, day, weekStart: DateTime.monday);
final thisWeek = frame(CheckScale.week, DateTime.utc(2026, 12, 3));
final lastWeek = thisWeek.stepped(-1);

/// A day after the week built from Nov 30, which makes that week past.
final later = DateTime.utc(2026, 12, 20);

CheckRuleState ruleStateOf(CheckRowState state, bool running) =>
    switch (state) {
      CheckRowState.kept =>
        running ? CheckRuleState.secured : CheckRuleState.satisfied,
      CheckRowState.missed =>
        running ? CheckRuleState.lost : CheckRuleState.unsatisfied,
      _ => CheckRuleState.open,
    };

CheckPeriodState periodStateOf(CheckRowState state) => switch (state) {
  CheckRowState.kept => CheckPeriodState.kept,
  CheckRowState.missed => CheckPeriodState.missed,
  CheckRowState.notCounted => CheckPeriodState.excused,
  _ => CheckPeriodState.open,
};

CheckHint hintOf(CheckRowState state) => switch (state) {
  CheckRowState.onCourse => CheckHint.onCourse,
  CheckRowState.behind => CheckHint.behind,
  _ => CheckHint.none,
};

/// One period of [check] from [start] to [end], judged [state], its rules'
/// values given in order.
CheckPeriodResult periodOf(
  CalendarCheck check,
  DateTime start,
  DateTime end, {
  required CheckRowState state,
  required bool running,
  List<num?> values = const [],
  num? planned,
  int? satisfied,
}) {
  final rules = [
    for (var i = 0; i < check.rules.length; i++)
      CheckRuleResult(
        rule: check.rules[i],
        value: i < values.length ? values[i] : null,
        target: check.rules[i].target,
        planned: planned,
        state: satisfied != null
            ? (i < satisfied
                  ? (running
                        ? CheckRuleState.secured
                        : CheckRuleState.satisfied)
                  : CheckRuleState.open)
            : ruleStateOf(state, running),
      ),
  ];
  return CheckPeriodResult(
    start: start,
    end: end,
    state: periodStateOf(state),
    running: running,
    hint: hintOf(state),
    rules: rules,
    fraction: 0,
  );
}

/// A summary of [check] showing the one [period].
CheckSummary onePeriod(
  CalendarCheck check,
  CheckPeriodResult period, {
  int streak = 0,
}) => CheckSummary(
  check: check,
  since: created,
  periods: [period],
  focus: period,
  kept: period.state == CheckPeriodState.kept ? 1 : 0,
  missed: period.state == CheckPeriodState.missed ? 1 : 0,
  open: period.running && !period.decided ? 1 : 0,
  streak: streak,
);

/// A daily check's week: [states] from Monday, today Thursday.
CheckSummary dailyWeek(
  CalendarCheck check,
  List<CheckPeriodState> states, {
  DateTime? todayIs,
}) {
  final now = todayIs ?? today;
  final periods = [
    for (var i = 0; i < states.length; i++)
      CheckPeriodResult(
        start: DateTime.utc(2026, 11, 30 + i),
        end: DateTime.utc(2026, 11, 30 + i),
        state: states[i],
        running: DateTime.utc(2026, 11, 30 + i) == now,
        rules: const [],
        fraction: 0,
      ),
  ];
  final running = periods.where((p) => p.running).firstOrNull;
  return CheckSummary(
    check: check,
    since: created,
    periods: periods,
    focus: running ?? periods.last,
    kept: states.where((s) => s == CheckPeriodState.kept).length,
    missed: states.where((s) => s == CheckPeriodState.missed).length,
    excused: states.where((s) => s == CheckPeriodState.excused).length,
    open: running != null && !running.decided ? 1 : 0,
  );
}

void main() {
  setUpAll(initializeDateFormatting);

  group('A. the categories part', () {
    final en = labelsIn('en');
    String of(Set<String> ids) => en.categories(CheckRule(categoryIds: ids));

    test('none picked is every category', () {
      expect(of({}), 'Every category');
    });
    test('one, two, three and five names, in the catalogue order', () {
      expect(of({'running'}), 'Running');
      expect(of({'running', 'cardio'}), 'Cardio, Running');
      expect(of({'yoga', 'running', 'cardio'}), 'Cardio, Running +1');
      expect(
        of({'gym', 'yoga', 'swim', 'running', 'cardio'}),
        'Cardio, Running +3',
      );
    });
    test('a gone id is dropped; all gone needs a category', () {
      expect(of({'gone', 'swim'}), 'Swim');
      expect(of({'gone', 'yoga', 'old', 'gym', 'swim'}), 'Swim, Yoga +1');
      expect(of({'gone', 'old'}), 'Needs a category');
      expect(en.needsCategory(const CheckRule(categoryIds: {'gone'})), isTrue);
      expect(en.needsCategory(const CheckRule()), isFalse);
    });
    test('de and ro', () {
      expect(
        labelsIn('de').categories(const CheckRule(categoryIds: {})),
        'Jede Kategorie',
      );
      expect(
        labelsIn('ro').categories(const CheckRule(categoryIds: {'gone'})),
        'Are nevoie de o categorie',
      );
    });
  });

  group('B. the measure part, every measure × comparison', () {
    String measure(String locale, CheckRule rule) =>
        plain(labelsIn(locale).measure(rule));
    const cases = <(CheckMeasure, num, String, String, String, String)>[
      (
        CheckMeasure.times,
        5,
        'at least 5 times',
        'at most 5 times',
        'mindestens 5 Mal',
        'cel puțin de 5 ori',
      ),
      (
        CheckMeasure.days,
        3,
        'at least 3 days',
        'at most 3 days',
        'mindestens 3 Tage',
        'cel puțin 3 zile',
      ),
      (
        CheckMeasure.hours,
        2.5,
        'at least 2.5 h',
        'at most 2.5 h',
        'mindestens 2,5 Std.',
        'cel puțin 2,5 h',
      ),
      (
        CheckMeasure.minutes,
        150,
        'at least 150 min',
        'at most 150 min',
        'mindestens 150 Min.',
        'cel puțin 150 min',
      ),
      (
        CheckMeasure.missed,
        1,
        'at least 1 missed',
        'at most 1 missed',
        'mindestens 1 verpasst',
        'cel puțin 1 ratată',
      ),
      (
        CheckMeasure.tasks,
        10,
        'at least 10 tasks',
        'at most 10 tasks',
        'mindestens 10 Aufgaben',
        'cel puțin 10 sarcini',
      ),
    ];
    for (final (m, target, atLeast, atMost, de, ro) in cases) {
      test('$m', () {
        final rule = CheckRule(measure: m, target: target);
        expect(measure('en', rule), atLeast);
        expect(
          measure('en', rule.copyWith(comparison: CheckComparison.atMost)),
          atMost,
        );
        expect(measure('de', rule), de);
        expect(measure('ro', rule), ro);
      });
    }

    test('once, and a count grouped by the locale', () {
      expect(measure('en', const CheckRule(target: 1)), 'at least once');
      expect(measure('de', const CheckRule(target: 1)), 'mindestens einmal');
      expect(measure('ro', const CheckRule(target: 1)), 'cel puțin o dată');
      expect(
        measure(
          'en',
          const CheckRule(measure: CheckMeasure.tasks, target: 1200),
        ),
        'at least 1,200 tasks',
      );
      expect(
        measure(
          'de',
          const CheckRule(measure: CheckMeasure.tasks, target: 1200),
        ),
        'mindestens 1.200 Aufgaben',
      );
    });

    test('Romanian plural classes: 1, 2, 19, 20, 101 and a fraction', () {
      String ro(CheckMeasure m, num target) =>
          measure('ro', CheckRule(measure: m, target: target));
      expect(ro(CheckMeasure.times, 1), 'cel puțin o dată');
      expect(ro(CheckMeasure.times, 2), 'cel puțin de 2 ori');
      expect(ro(CheckMeasure.times, 19), 'cel puțin de 19 ori');
      expect(ro(CheckMeasure.times, 20), 'cel puțin de 20 de ori');
      expect(ro(CheckMeasure.times, 101), 'cel puțin de 101 ori');
      expect(ro(CheckMeasure.days, 1), 'cel puțin 1 zi');
      expect(ro(CheckMeasure.days, 20), 'cel puțin 20 de zile');
      expect(ro(CheckMeasure.tasks, 101), 'cel puțin 101 sarcini');
      expect(ro(CheckMeasure.missed, 20), 'cel puțin 20 de ratate');
      expect(ro(CheckMeasure.hours, 1.25), 'cel puțin 1,25 h');
      expect(
        measure(
          'ro',
          const CheckRule(
            measure: CheckMeasure.number,
            target: 1.5,
            number: CheckNumber(key: 'km'),
          ),
        ),
        'km, total · cel puțin 1,5',
      );
    });

    group('the text number in its six uses and in pattern mode', () {
      CheckRule number(CheckNumberUse use, {bool pattern = false}) => CheckRule(
        measure: CheckMeasure.number,
        target: use.name.startsWith('times') ? 5 : 150,
        number: CheckNumber(
          mode: pattern ? CheckNumberMode.pattern : CheckNumberMode.label,
          key: pattern ? r'(\d+)\s*min' : 'minutes',
          use: use,
          threshold: 30,
        ),
      );
      const en = {
        CheckNumberUse.total: 'minutes, total · at least 150',
        CheckNumberUse.average: 'minutes, average · at least 150',
        CheckNumberUse.highest: 'minutes, highest · at least 150',
        CheckNumberUse.lowest: 'minutes, lowest · at least 150',
        CheckNumberUse.timesAtLeast: 'minutes at least 30 · at least 5 times',
        CheckNumberUse.timesAtMost: 'minutes at most 30 · at least 5 times',
      };
      for (final MapEntry(key: use, value: text) in en.entries) {
        test('$use', () {
          expect(measure('en', number(use)), text);
          expect(
            measure('en', number(use, pattern: true)),
            text.replaceFirst('minutes', 'pattern'),
          );
          expect(measure('ro', number(use)), contains('minutes'));
        });
      }
      test('de and ro word the uses', () {
        expect(
          measure('de', number(CheckNumberUse.average)),
          'minutes, Durchschnitt · mindestens 150',
        );
        expect(
          measure('ro', number(CheckNumberUse.timesAtMost)),
          'minutes cel mult 30 · cel puțin de 5 ori',
        );
        expect(
          measure('de', number(CheckNumberUse.total, pattern: true)),
          'Muster, gesamt · mindestens 150',
        );
      });
    });
  });

  test('C. the period phrase', () {
    final en = labelsIn('en');
    expect(
      [for (final p in TargetPeriod.values) en.per(p)],
      ['a day', 'a week', 'a month', 'a year'],
    );
    expect(labelsIn('de').per(TargetPeriod.week), 'pro Woche');
    expect(labelsIn('ro').per(TargetPeriod.week), 'pe săptămână');
  });

  group('D. the filter part', () {
    test('quoted in the locale', () {
      const rule = CheckRule(contains: 'legs');
      expect(labelsIn('en').filter(rule), 'containing “legs”');
      expect(labelsIn('de').filter(rule), 'mit „legs“');
      expect(labelsIn('ro').filter(rule), 'cu „legs”');
      expect(labelsIn('en').filter(const CheckRule()), isNull);
    });
    test('clipped past 24 characters', () {
      final at24 = 'a' * CheckMetrics.containsSentenceChars;
      expect(
        labelsIn('en').filter(CheckRule(contains: at24)),
        'containing “$at24”',
      );
      expect(
        labelsIn('en').filter(CheckRule(contains: '${at24}b')),
        'containing “$at24…”',
      );
    });
  });

  group('E. the rule sentence in its three forms', () {
    const rule = CheckRule(
      categoryIds: {'cardio', 'running', 'swim', 'yoga'},
      contains: 'legs',
    );
    final five = rule.copyWith(target: 5);
    test('en', () {
      final en = labelsIn('en');
      expect(
        plain(en.sentence(five)),
        'Cardio, Running +2 · at least 5 times · containing “legs”',
      );
      expect(
        plain(en.sentenceWithPeriod(five, TargetPeriod.week)),
        'Cardio, Running +2 · at least 5 times a week · containing “legs”',
      );
      expect(
        plain(en.ruleCaption(five)),
        'at least 5 times · containing “legs”',
      );
      expect(
        plain(
          en.sentenceWithPeriod(
            const CheckRule(
              categoryIds: {'running'},
              measure: CheckMeasure.number,
              target: 150,
              number: CheckNumber(key: 'minutes'),
            ),
            TargetPeriod.week,
          ),
        ),
        'Running · minutes, total · at least 150 a week',
      );
      expect(
        plain(
          en.sentenceWithPeriod(
            const CheckRule(
              categoryIds: {'cardio'},
              measure: CheckMeasure.missed,
              comparison: CheckComparison.atMost,
              target: 1,
            ),
            TargetPeriod.month,
          ),
        ),
        'Cardio · at most 1 missed a month',
      );
    });
    test('de and ro', () {
      expect(
        plain(labelsIn('de').sentenceWithPeriod(five, TargetPeriod.week)),
        'Cardio, Running +2 · mindestens 5 Mal pro Woche · mit „legs“',
      );
      expect(
        plain(labelsIn('ro').sentenceWithPeriod(five, TargetPeriod.week)),
        'Cardio, Running +2 · cel puțin de 5 ori pe săptămână · cu „legs”',
      );
    });
    test('spoken: the same parts, paused rather than dotted', () {
      final en = labelsIn('en');
      expect(
        plain(en.sentenceWithPeriodSpoken(five, TargetPeriod.week)),
        'Cardio, Running +2, at least 5 times a week, containing “legs”',
      );
      expect(
        plain(
          en.sentenceWithPeriodSpoken(
            const CheckRule(categoryIds: {'gone'}, target: 3),
            TargetPeriod.week,
          ),
        ),
        'Needs a category, at least 3 times a week',
      );
      expect(
        plain(labelsIn('de').sentenceWithPeriodSpoken(five, TargetPeriod.week)),
        'Cardio, Running +2, mindestens 5 Mal pro Woche, mit „legs“',
      );
      for (final locale in ['en', 'de', 'ro']) {
        expect(
          labelsIn(locale).sentenceWithPeriodSpoken(five, TargetPeriod.month),
          isNot(contains('·')),
          reason: locale,
        );
      }
    });
    test('a figure is bound to its words', () {
      expect(labelsIn('en').sentence(cardio5), 'Cardio · at least 5 times');
    });
  });

  group('F. names', () {
    final en = labelsIn('en');
    test('derived from the first rule, with the rules after it', () {
      expect(
        plain(en.derivedName(checkOf([cardio5]))),
        'Cardio · at least 5 times a week',
      );
      expect(
        plain(en.derivedName(checkOf([cardio5, cardio5]))),
        'Cardio · at least 5 times a week · +1 rule',
      );
      expect(
        plain(en.derivedName(checkOf([cardio5, cardio5, cardio5]))),
        'Cardio · at least 5 times a week · +2 rules',
      );
      expect(
        plain(labelsIn('ro').derivedName(checkOf([cardio5, cardio5, cardio5]))),
        'Cardio · cel puțin de 5 ori pe săptămână · +2 reguli',
      );
    });
    test('a first rule with no category, or with every one gone, is named '
        'without the categories\' words and with a capital (BE)', () {
      const every = CheckRule(target: 3);
      const gone = CheckRule(categoryIds: {'gone'}, target: 3);
      for (final (locale, name) in const [
        ('en', 'At least 3 times a week'),
        ('de', 'Mindestens 3 Mal pro Woche'),
        ('ro', 'Cel puțin de 3 ori pe săptămână'),
      ]) {
        final labels = labelsIn(locale);
        for (final rule in const [every, gone]) {
          expect(
            plain(labels.derivedName(checkOf([rule]))),
            name,
            reason: '$locale ${rule.categoryIds}',
          );
        }
      }
      expect(
        plain(en.derivedName(checkOf([gone, cardio5]))),
        'At least 3 times a week · +1 rule',
      );
      expect(
        plain(
          en.derivedName(
            checkOf([
              const CheckRule(
                measure: CheckMeasure.number,
                target: 150,
                number: CheckNumber(key: 'minutes'),
                contains: 'legs',
              ),
            ]),
          ),
        ),
        'Minutes, total · at least 150 a week · containing “legs”',
      );
      // The rule's own words keep their categories everywhere else.
      expect(plain(en.sentence(every)), 'Every category · at least 3 times');
      expect(
        plain(en.sentenceWithPeriod(gone, TargetPeriod.week)),
        'Needs a category · at least 3 times a week',
      );
      expect(plain(en.ruleCaption(every)), 'at least 3 times');
      // A rule with a live category reads as before, a gone one beside it
      // dropped.
      expect(
        plain(
          en.derivedName(
            checkOf([
              const CheckRule(categoryIds: {'gone', 'running'}, target: 3),
            ]),
          ),
        ),
        'Running · at least 3 times a week',
      );
    });
    test('the own name wins; an unreadable check without one is "Check"', () {
      expect(en.displayName(checkOf([cardio5], name: 'Legs')), 'Legs');
      expect(
        plain(en.displayName(checkOf([cardio5]))),
        'Cardio · at least 5 times a week',
      );
      expect(en.displayName(checkOf(const [], readable: false)), 'Check');
      expect(
        en.displayName(checkOf(const [], readable: false, name: 'Old')),
        'Old',
      );
      expect(
        labelsIn('ro').displayName(checkOf(const [], readable: false)),
        'Verificare',
      );
    });
  });

  test('G. state words in the three languages', () {
    final words = {
      for (final locale in const ['en', 'de', 'ro'])
        locale: [
          for (final s in CheckRowState.values) labelsIn(locale).stateWord(s),
        ],
    };
    expect(words['en'], [
      'Kept',
      'Missed',
      'Open',
      'On course',
      'Behind',
      'Not counted',
      'Paused',
      'Needs a category',
      'This pattern cannot be read',
      'This pattern takes too long on your events',
      'Made by a newer version',
      'Ended',
    ]);
    for (final (locale, bad, slow) in const [
      (
        'de',
        'Dieses Muster lässt sich nicht lesen',
        'Dieses Muster braucht bei deinen Ereignissen zu lange',
      ),
      (
        'ro',
        'Acest tipar nu poate fi citit',
        'Acest tipar durează prea mult la evenimentele tale',
      ),
    ]) {
      final labels = labelsIn(locale);
      expect(labels.stateWord(CheckRowState.badPattern), bad);
      expect(labels.stateWord(CheckRowState.slowPattern), slow);
    }
    expect(words['de']!.take(7), [
      'Eingehalten',
      'Verfehlt',
      'Offen',
      'Auf Kurs',
      'Im Rückstand',
      'Nicht gezählt',
      'Pausiert',
    ]);
    expect(words['ro']!.take(7), [
      'Respectat',
      'Ratat',
      'În curs',
      'Pe drumul bun',
      'În urmă',
      'Nu se numără',
      'În pauză',
    ]);
  });

  group('H. figures', () {
    test('per measure, in the locale', () {
      final en = labelsIn('en');
      final de = labelsIn('de');
      expect(en.figure(const CheckRule(), 1200), '1,200');
      expect(de.figure(const CheckRule(), 1200), '1.200');
      expect(
        en.figure(const CheckRule(measure: CheckMeasure.hours), 2.5),
        '2.5 h',
      );
      expect(
        de.figure(const CheckRule(measure: CheckMeasure.hours), 2.5),
        '2,5 Std.',
      );
      expect(
        en.figure(const CheckRule(measure: CheckMeasure.minutes), 150),
        '150 min',
      );
      const number = CheckRule(measure: CheckMeasure.number);
      expect(en.figure(number, 12.25), '12.25');
      expect(en.figure(number, 12.256), '12.26');
      expect(en.figure(number, 12.0), '12');
      expect(de.figure(number, 12.5), '12,5');
    });
    test('progress: the first figure bare where the unit is the measure', () {
      final en = labelsIn('en');
      CheckRuleResult result(CheckRule rule, num? value) => CheckRuleResult(
        rule: rule,
        value: value,
        target: rule.target,
        state: CheckRuleState.open,
      );
      expect(plain(en.progress(result(cardio5, 3))), '3 of 5');
      expect(
        plain(
          en.progress(
            result(
              const CheckRule(measure: CheckMeasure.hours, target: 5),
              2.5,
            ),
          ),
        ),
        '2.5 h of 5 h',
      );
      expect(
        plain(
          en.progress(
            result(
              const CheckRule(comparison: CheckComparison.atMost, target: 1),
              2,
            ),
          ),
        ),
        '2 · limit 1',
      );
      expect(
        plain(
          en.progress(
            result(
              const CheckRule(measure: CheckMeasure.number, target: 150),
              null,
            ),
          ),
        ),
        '— of 150',
      );
    });
  });

  group('I. the row caption, every line of pages §2.5', () {
    final en = labelsIn('en');
    String caption(
      CheckSummary summary,
      CheckTimeframe frame, {
      DateTime? on,
    }) => plain(en.caption(summary, frame, today: on ?? today));
    final week = checkOf([cardio5]);
    CheckPeriodResult thisWeekOf(
      CalendarCheck check,
      CheckRowState state, {
      List<num?> values = const [3],
      num? planned,
      int? satisfied,
    }) => periodOf(
      check,
      thisWeek.start,
      thisWeek.end,
      state: state,
      running: true,
      values: values,
      planned: planned,
      satisfied: satisfied,
    );
    CheckPeriodResult lastWeekOf(
      CalendarCheck check,
      CheckRowState state, {
      List<num?> values = const [3],
    }) => periodOf(
      check,
      lastWeek.start,
      lastWeek.end,
      state: state,
      running: false,
      values: values,
    );

    test('form 1, open, with the streak from 2 up', () {
      final open = thisWeekOf(week, CheckRowState.open);
      expect(
        caption(onePeriod(week, open), thisWeek),
        '3 of 5 · 2 more by Sunday',
      );
      expect(
        caption(onePeriod(week, open, streak: 1), thisWeek),
        '3 of 5 · 2 more by Sunday',
      );
      expect(
        caption(onePeriod(week, open, streak: 4), thisWeek),
        '3 of 5 · 2 more by Sunday · 4 in a row',
      );
    });
    test('form 1, open, on the last day', () {
      final open = thisWeekOf(week, CheckRowState.open, values: [4]);
      expect(
        caption(onePeriod(week, open), thisWeek, on: thisWeek.end),
        '4 of 5 · one more today',
      );
    });
    test('form 1, open, hours', () {
      final hours = checkOf([
        const CheckRule(measure: CheckMeasure.hours, target: 5),
      ]);
      final open = thisWeekOf(hours, CheckRowState.open, values: [2.5]);
      expect(
        caption(onePeriod(hours, open), thisWeek),
        '2.5 h of 5 h · 2.5 h more by Sunday',
      );
    });
    test('form 1, a month or a year ends on its date', () {
      final yearly = checkOf([cardio5], period: TargetPeriod.year);
      final open = periodOf(
        yearly,
        DateTime.utc(2026),
        DateTime.utc(2026, 12, 31),
        state: CheckRowState.open,
        running: true,
        values: [3],
      );
      expect(
        caption(onePeriod(yearly, open), thisWeek),
        '3 of 5 · 2 more by Dec 31',
      );
    });
    test('on course, behind, kept, missed', () {
      expect(
        caption(
          onePeriod(week, thisWeekOf(week, CheckRowState.onCourse, planned: 2)),
          thisWeek,
        ),
        'On course · 5 of 5 planned',
      );
      expect(
        caption(
          onePeriod(week, thisWeekOf(week, CheckRowState.behind, values: [1])),
          thisWeek,
        ),
        'Behind · 1 of 5',
      );
      expect(
        caption(
          onePeriod(week, thisWeekOf(week, CheckRowState.kept, values: [5])),
          thisWeek,
        ),
        'Kept · done for the week',
      );
      expect(
        caption(
          onePeriod(week, lastWeekOf(week, CheckRowState.missed)),
          lastWeek,
        ),
        'Missed · 3 of 5',
      );
      final atMost = checkOf([
        const CheckRule(
          measure: CheckMeasure.missed,
          comparison: CheckComparison.atMost,
          target: 1,
        ),
      ]);
      expect(
        caption(
          onePeriod(
            atMost,
            thisWeekOf(atMost, CheckRowState.missed, values: [2]),
          ),
          thisWeek,
        ),
        'Missed · 2 · limit 1',
      );
      expect(
        caption(
          onePeriod(
            atMost,
            thisWeekOf(atMost, CheckRowState.open, values: [0]),
          ),
          thisWeek,
        ),
        '0 · limit 1',
      );
    });
    test('a past timeframe', () {
      expect(
        caption(
          onePeriod(week, lastWeekOf(week, CheckRowState.kept, values: [5])),
          lastWeek,
        ),
        'Kept · 5 of 5',
      );
      expect(
        caption(
          onePeriod(
            week,
            lastWeekOf(week, CheckRowState.notCounted, values: [2]),
          ),
          lastWeek,
        ),
        'Not counted · 2 of 5',
      );
    });
    test('several rules: the state word, then the rules met', () {
      final two = checkOf([cardio5, cardio5]);
      expect(
        caption(
          onePeriod(
            two,
            thisWeekOf(two, CheckRowState.behind, values: [5, 1], satisfied: 1),
          ),
          thisWeek,
        ),
        'Behind · 1 of 2 rules',
      );
      expect(
        caption(
          onePeriod(
            two,
            thisWeekOf(two, CheckRowState.open, values: [5, 1], satisfied: 1),
          ),
          thisWeek,
        ),
        'Open · 1 of 2 rules',
      );
      expect(
        caption(
          onePeriod(two, thisWeekOf(two, CheckRowState.kept, values: [5, 5])),
          thisWeek,
        ),
        'Kept · done for the week',
      );
    });
    test('forms 2 / 3, running and past', () {
      final daily = checkOf([cardio5], period: TargetPeriod.day);
      const k = CheckPeriodState.kept, m = CheckPeriodState.missed;
      const o = CheckPeriodState.open, f = CheckPeriodState.future;
      expect(
        caption(dailyWeek(daily, [k, k, m, o, f, f, f]), thisWeek),
        'Kept 2 of 3 days · today open',
      );
      expect(
        caption(dailyWeek(daily, [k, k, m, k, f, f, f]), thisWeek),
        'Kept 3 of 4 days',
      );
      final first = dailyWeek(daily, [
        o,
        f,
        f,
        f,
        f,
        f,
        f,
      ], todayIs: thisWeek.start);
      expect(caption(first, thisWeek, on: thisWeek.start), 'Today open');
      expect(
        caption(
          dailyWeek(daily, [k, k, m, k, k, k, m], todayIs: later),
          lastWeek,
        ),
        'Kept 5 of 7 days',
      );
      expect(
        caption(
          dailyWeek(
            daily,
            List.filled(7, CheckPeriodState.excused),
            todayIs: later,
          ),
          lastWeek,
        ),
        'Not counted',
      );
      expect(
        plain(
          labelsIn('de').caption(
            dailyWeek(daily, [k, k, m, o, f, f, f]),
            thisWeek,
            today: today,
          ),
        ),
        '2 von 3 Tagen eingehalten · heute offen',
      );
      expect(
        plain(
          labelsIn('ro').caption(
            dailyWeek(daily, [k, k, m, o, f, f, f]),
            thisWeek,
            today: today,
          ),
        ),
        'Respectat 2 din 3 zile · azi în curs',
      );
    });
    test(
      'before the check began: counts from, the year when not the shown one',
      () {
        CheckSummary before(DateTime since) =>
            CheckSummary(check: week, since: since);
        expect(
          caption(before(DateTime.utc(2026, 12, 10)), thisWeek),
          'Counts from Dec 10',
        );
        expect(
          caption(before(DateTime.utc(2027, 3, 3)), thisWeek),
          'Counts from Mar 3, 2027',
        );
      },
    );
    test('paused: the caption the row would read, without the streak', () {
      final paused = checkOf([cardio5], enabled: false);
      expect(
        caption(
          onePeriod(paused, thisWeekOf(paused, CheckRowState.open), streak: 4),
          thisWeek,
        ),
        'Paused · 3 of 5 · 2 more by Sunday',
      );
      expect(
        caption(
          onePeriod(paused, lastWeekOf(paused, CheckRowState.missed)),
          lastWeek,
        ),
        'Paused · Missed · 3 of 5',
      );
    });
    test('a block reads alone, paused or not', () {
      for (final enabled in const [true, false]) {
        final check = checkOf([cardio5], enabled: enabled);
        for (final (block, text) in const [
          (CheckBlock.needsCategory, 'Needs a category'),
          (CheckBlock.pattern, 'This pattern cannot be read'),
          (
            CheckBlock.slowPattern,
            'This pattern takes too long on your events',
          ),
          (CheckBlock.unreadable, 'Made by a newer version'),
        ]) {
          expect(
            caption(CheckSummary(check: check, block: block), thisWeek),
            text,
          );
        }
      }
    });
    test('de and ro', () {
      final open = onePeriod(week, thisWeekOf(week, CheckRowState.open));
      expect(
        plain(labelsIn('de').caption(open, thisWeek, today: today)),
        '3 von 5 · noch 2 bis Sonntag',
      );
      expect(
        plain(labelsIn('ro').caption(open, thisWeek, today: today)),
        '3 din 5 · încă 2 până la duminică',
      );
    });
  });

  test('the streak wraps as one piece: no breaking space in the caption\'s '
      'phrase or the template\'s, en, de, ro', () {
    final check = checkOf([cardio5]);
    final open = periodOf(
      check,
      thisWeek.start,
      thisWeek.end,
      state: CheckRowState.open,
      running: true,
      values: const [3],
    );
    for (final locale in const ['en', 'de', 'ro']) {
      final labels = labelsIn(locale);
      String bound(int n) =>
          labels.l10n.reportGoalStreak(n).replaceAll(' ', ' ');
      final phrase = labels.l10n.reportGoalStreak(11);
      expect(phrase, contains(' '), reason: locale);
      final caption = labels.caption(
        onePeriod(check, open, streak: 11),
        thisWeek,
        today: today,
      );
      expect(caption, contains(bound(11)), reason: locale);
      expect(caption, isNot(contains(phrase)), reason: locale);
      final templates = labels.captionTemplates(check, thisWeek, today: today);
      final streak = bound(ReportMetrics.goalTemplateStreak);
      expect(templates.any((t) => t.contains(streak)), isTrue, reason: locale);
      expect(
        templates.any(
          (t) => t.contains(
            labels.l10n.reportGoalStreak(ReportMetrics.goalTemplateStreak),
          ),
        ),
        isFalse,
        reason: locale,
      );
    }
  });

  group('J. the templates hold every caption', () {
    // Every rule shape × the states a one-period row takes, over a grid of
    // values within the target's digits: no caption is longer than the
    // longest template (character length, the proxy a pure test has).
    final rules = <CheckRule>[
      cardio5,
      const CheckRule(target: 1),
      const CheckRule(measure: CheckMeasure.days, target: 3),
      const CheckRule(measure: CheckMeasure.hours, target: 2.5),
      const CheckRule(measure: CheckMeasure.hours, target: 12.75),
      const CheckRule(measure: CheckMeasure.minutes, target: 150),
      const CheckRule(
        measure: CheckMeasure.missed,
        comparison: CheckComparison.atMost,
        target: 1,
      ),
      const CheckRule(measure: CheckMeasure.tasks, target: 1200),
      const CheckRule(
        measure: CheckMeasure.number,
        target: 150,
        number: CheckNumber(key: 'minutes'),
      ),
      // The rule's own target is written as is (BC): a decimal one too.
      const CheckRule(
        measure: CheckMeasure.number,
        target: 2.5,
        number: CheckNumber(key: 'km'),
      ),
    ];
    const states = [
      CheckRowState.open,
      CheckRowState.onCourse,
      CheckRowState.behind,
      CheckRowState.kept,
      CheckRowState.missed,
      CheckRowState.notCounted,
    ];
    for (final locale in const ['en', 'de', 'ro']) {
      for (final period in const [TargetPeriod.week, TargetPeriod.month]) {
        test('$locale, one period of a ${period.name}', () {
          final labels = labelsIn(locale);
          for (final rule in rules) {
            for (final rulesOf in [
              [rule],
              [rule, rule, rule],
            ]) {
              for (final enabled in const [true, false]) {
                final check = checkOf(
                  rulesOf,
                  period: period,
                  enabled: enabled,
                );
                final scale = period == TargetPeriod.week
                    ? CheckScale.week
                    : CheckScale.month;
                for (final running in const [true, false]) {
                  final shown = running
                      ? frame(scale, today)
                      : frame(scale, today).stepped(-1);
                  final longest = labels
                      .captionTemplates(check, shown, today: today)
                      .map((t) => t.length)
                      .reduce(math.max);
                  final whole = rule.target.floor();
                  final top = int.parse(
                    ReportMetrics.goalTemplateDigit * ('$whole'.length + 1),
                  );
                  for (final state in states) {
                    if (!running &&
                        (state == CheckRowState.onCourse ||
                            state == CheckRowState.behind ||
                            state == CheckRowState.open)) {
                      continue;
                    }
                    for (final value in <num>[
                      0,
                      1,
                      rule.target / 2,
                      rule.target - 1,
                      rule.target,
                      top,
                    ]) {
                      for (final lastDay in const [false, true]) {
                        final focus = periodOf(
                          check,
                          shown.start,
                          shown.end,
                          state: state,
                          running: running,
                          values: [for (final _ in rulesOf) math.max(0, value)],
                          planned: math.max(0, top - value),
                          satisfied: state == CheckRowState.kept ? null : 1,
                        );
                        final summary = onePeriod(
                          check,
                          focus,
                          streak: running
                              ? ReportMetrics.goalTemplateStreak
                              : 0,
                        );
                        final text = labels.caption(
                          summary,
                          shown,
                          today: lastDay ? shown.end : today,
                        );
                        expect(
                          text.length,
                          lessThanOrEqualTo(longest),
                          reason: '"$text" outgrows the templates',
                        );
                      }
                    }
                  }
                }
              }
            }
          }
        });
      }

      test('$locale, a strip of days over a week, a month and a year', () {
        final labels = labelsIn(locale);
        final daily = checkOf([cardio5], period: TargetPeriod.day);
        for (final scale in CheckScale.values) {
          for (final running in const [true, false]) {
            final shown = running
                ? frame(scale, today)
                : frame(scale, today).stepped(-1);
            final longest = labels
                .captionTemplates(daily, shown, today: today)
                .map((t) => t.length)
                .reduce(math.max);
            final days = CalendarCheckPeriods.dayCount(shown.start, shown.end);
            for (final kept in [0, 1, days ~/ 2, days - 1]) {
              final summary = CheckSummary(
                check: daily,
                since: created,
                periods: [
                  periodOf(
                    daily,
                    today,
                    today,
                    state: CheckRowState.open,
                    running: running,
                  ),
                ],
                focus: periodOf(
                  daily,
                  today,
                  today,
                  state: CheckRowState.open,
                  running: running,
                ),
                kept: kept,
                missed: days - 1 - kept,
                open: running ? 1 : 0,
                streak: running ? ReportMetrics.goalTemplateStreak : 0,
              );
              final text = labels.caption(summary, shown, today: today);
              expect(text.length, lessThanOrEqualTo(longest), reason: text);
            }
          }
        }
      });
    }

    const patternRule = CheckRule(
      measure: CheckMeasure.number,
      number: CheckNumber(mode: CheckNumberMode.pattern, key: r'(\d+)\s*min'),
    );

    test('a check stopped by what it is answers its block\'s word alone '
        '(BC)', () {
      final en = labelsIn('en');
      List<String> of(CalendarCheck check, CheckBlock block) =>
          en.captionTemplates(check, thisWeek, today: today, block: block);
      final gone = checkOf([
        const CheckRule(categoryIds: {'gone'}),
      ]);
      expect(of(gone, CheckBlock.needsCategory), ['Needs a category']);
      expect(of(checkOf([patternRule]), CheckBlock.pattern), [
        'This pattern cannot be read',
      ]);
      expect(of(checkOf([cardio5]), CheckBlock.unreadable), [
        'Made by a newer version',
      ]);
      expect(
        en.captionTemplates(
          checkOf(const [], readable: false),
          thisWeek,
          today: today,
        ),
        ['Made by a newer version'],
      );
    });

    test('an unblocked pattern check holds the takes-too-long word and not '
        'the cannot-be-read one, blocked by it or not (AW)', () {
      final en = labelsIn('en');
      final check = checkOf([patternRule]);
      final free = en
          .captionTemplates(check, thisWeek, today: today)
          .map(plain)
          .toList();
      expect(free, contains('This pattern takes too long on your events'));
      expect(free, isNot(contains('This pattern cannot be read')));
      expect(free.length, greaterThan(1));
      expect(
        en
            .captionTemplates(
              check,
              thisWeek,
              today: today,
              block: CheckBlock.slowPattern,
            )
            .map(plain),
        free,
        reason: 'the row holds its height when the block comes or goes',
      );
      expect(
        en
            .captionTemplates(checkOf([cardio5]), thisWeek, today: today)
            .map(plain),
        isNot(contains('This pattern takes too long on your events')),
      );
    });

    test('live categories hold no needs-a-category word; a counts-from '
        'caption is a template', () {
      final templates = labelsIn('en')
          .captionTemplates(
            checkOf([
              cardio5,
              const CheckRule(categoryIds: {'gone'}),
            ]),
            thisWeek,
            today: today,
          )
          .map(plain)
          .toList();
      expect(templates, isNot(contains('Needs a category')));
      expect(templates.any((t) => t.startsWith('Counts from ')), isTrue);
    });

    CheckSummary onCourse(
      CheckRule rule, {
      required num value,
      required num planned,
    }) {
      final check = checkOf([rule]);
      return onePeriod(
        check,
        periodOf(
          check,
          thisWeek.start,
          thisWeek.end,
          state: CheckRowState.onCourse,
          running: true,
          values: [value],
          planned: planned,
        ),
        streak: ReportMetrics.goalTemplateStreak,
      );
    }

    test('"On course" counts up to the target, never past it, in the '
        'caption and the spoken label; an "at most" rule is untouched', () {
      final en = labelsIn('en');
      String captionOf(CheckSummary summary) =>
          plain(en.caption(summary, thisWeek, today: today));
      String spokenOf(CheckSummary summary) =>
          plain(en.spoken(summary, thisWeek, today: today));
      const ten = CheckRule(target: 10);
      final over = onCourse(ten, value: 0, planned: 31);
      expect(captionOf(over), startsWith('On course · 10 of 10 planned'));
      expect(spokenOf(over), contains('10 of 10 planned'));
      expect(spokenOf(over), isNot(contains('31')));
      expect(
        captionOf(onCourse(ten, value: 3, planned: 4)),
        startsWith('On course · 7 of 10 planned'),
      );
      const hours = CheckRule(measure: CheckMeasure.hours, target: 2.5);
      expect(
        captionOf(onCourse(hours, value: 1, planned: 1.25)),
        startsWith('On course · 2.25 h of 2.5 h planned'),
      );
      expect(
        captionOf(onCourse(hours, value: 1, planned: 4)),
        startsWith('On course · 2.5 h of 2.5 h planned'),
      );
      const limit = CheckRule(
        measure: CheckMeasure.missed,
        comparison: CheckComparison.atMost,
        target: 2,
      );
      expect(
        captionOf(onCourse(limit, value: 1, planned: 3)),
        startsWith('On course · 4 of 2 planned'),
      );
    });

    test('no real "On course" caption is longer than its template, for '
        'targets of one to three digits, whole and decimal', () {
      for (final locale in const ['en', 'de', 'ro']) {
        final labels = labelsIn(locale);
        final course = labels.stateWord(CheckRowState.onCourse);
        for (final rule in const [
          CheckRule(target: 1),
          CheckRule(target: 9),
          CheckRule(target: 10),
          CheckRule(target: 99),
          CheckRule(target: 100),
          CheckRule(target: 999),
          CheckRule(measure: CheckMeasure.hours, target: 2.5),
          CheckRule(measure: CheckMeasure.hours, target: 9.75),
          CheckRule(measure: CheckMeasure.hours, target: 12.5),
          CheckRule(measure: CheckMeasure.minutes, target: 150),
          CheckRule(
            measure: CheckMeasure.number,
            target: 99.5,
            number: CheckNumber(key: 'km'),
          ),
          CheckRule(
            measure: CheckMeasure.number,
            target: 999.25,
            number: CheckNumber(key: 'km'),
          ),
        ]) {
          final template = labels
              .captionTemplates(checkOf([rule]), thisWeek, today: today)
              .singleWhere((t) => t.startsWith(course));
          final target = rule.target;
          for (final value in <num>[0, 1, target / 3, target - 0.25, target]) {
            for (final planned in <num>[0, 0.75, target / 3, target, 1000]) {
              final text = labels.caption(
                onCourse(rule, value: value, planned: planned),
                thisWeek,
                today: today,
              );
              expect(
                text.length,
                lessThanOrEqualTo(template.length),
                reason: '"$text" outgrows "$template"',
              );
            }
          }
        }
      }
    });

    test('a template writes the rule\'s own target and the value in 8s', () {
      final en = labelsIn('en');
      List<String> of(CheckRule rule) => en
          .captionTemplates(checkOf([rule]), thisWeek, today: today)
          .map(plain)
          .toList();
      final times = of(cardio5);
      expect(times, contains('Kept · 88 of 5'));
      expect(
        times.where((t) => t.contains(' of ')).every((t) => t.contains('of 5')),
        isTrue,
        reason: '$times',
      );
      final hours = of(
        const CheckRule(measure: CheckMeasure.hours, target: 2.5),
      );
      expect(
        hours.any(RegExp(r'^Kept · 88\.8+ h of 2\.5 h$').hasMatch),
        isTrue,
        reason: '$hours',
      );
      expect(
        hours
            .where((t) => t.contains(' of '))
            .every((t) => t.contains('of 2.5 h')),
        isTrue,
        reason: '$hours',
      );
      final number = of(
        const CheckRule(
          measure: CheckMeasure.number,
          target: 12.75,
          number: CheckNumber(key: 'km'),
        ),
      );
      expect(
        number.any(RegExp(r'^Kept · 888\.8+ of 12\.75$').hasMatch),
        isTrue,
        reason: '$number',
      );
    });
  });

  group('K. the count line', () {
    test('a figure at 0 dropped; nothing at all a no-break space', () {
      final en = labelsIn('en');
      String line(int k, int m, int o) =>
          plain(en.countLine(kept: k, missed: m, open: o));
      expect(line(3, 1, 5), '3 kept · 1 missed · 5 open');
      expect(line(3, 0, 2), '3 kept · 2 open');
      expect(line(0, 1, 0), '1 missed');
      expect(line(0, 0, 4), '4 open');
      expect(en.countLine(kept: 0, missed: 0, open: 0), ' ');
    });
    test('by the summaries\' tallies', () {
      final en = labelsIn('en');
      final check = checkOf([cardio5]);
      expect(
        plain(
          en.countLineOf([
            CheckSummary(check: check, tally: CheckTally.kept),
            CheckSummary(check: check, tally: CheckTally.kept),
            CheckSummary(check: check, tally: CheckTally.open),
            CheckSummary(check: check),
          ]),
        ),
        '2 kept · 1 open',
      );
    });
    test('de and ro', () {
      expect(
        plain(labelsIn('de').countLine(kept: 3, missed: 1, open: 5)),
        '3 eingehalten · 1 verfehlt · 5 offen',
      );
      expect(
        plain(labelsIn('ro').countLine(kept: 1, missed: 2, open: 20)),
        '1 respectată · 2 ratate · 20 în curs',
      );
    });
  });

  test('L. the group labels', () {
    for (final (locale, words) in const [
      (
        'en',
        ['Every day', 'Every week', 'Every month', 'Every year', 'Paused'],
      ),
      (
        'de',
        ['Jeden Tag', 'Jede Woche', 'Jeden Monat', 'Jedes Jahr', 'Pausiert'],
      ),
      (
        'ro',
        [
          'În fiecare zi',
          'În fiecare săptămână',
          'În fiecare lună',
          'În fiecare an',
          'În pauză',
        ],
      ),
    ]) {
      final labels = labelsIn(locale);
      expect([
        for (final p in TargetPeriod.values) labels.periodGroup(p),
        labels.pausedGroup,
      ], words);
    }
  });

  group('M. the spoken label', () {
    test(
      'one period: the state, the units said, the streak with its period',
      () {
        final week = checkOf([cardio5]);
        final open = periodOf(
          week,
          thisWeek.start,
          thisWeek.end,
          state: CheckRowState.open,
          running: true,
          values: [3],
        );
        expect(
          plain(
            labelsIn(
              'en',
            ).spoken(onePeriod(week, open, streak: 4), thisWeek, today: today),
          ),
          'Cardio · at least 5 times a week. Open: 3 of 5 times, '
          '2 more by Sunday, 4 weeks in a row.',
        );
        expect(
          plain(
            labelsIn(
              'de',
            ).spoken(onePeriod(week, open, streak: 4), thisWeek, today: today),
          ),
          'Cardio · mindestens 5 Mal pro Woche. Offen: 3 von 5 Mal, '
          'noch 2 bis Sonntag, 4 Wochen in Folge.',
        );
        final missed = periodOf(
          week,
          lastWeek.start,
          lastWeek.end,
          state: CheckRowState.missed,
          running: false,
          values: [3],
        );
        expect(
          plain(
            labelsIn('en').spoken(
              onePeriod(checkOf([cardio5], name: 'Cardio'), missed),
              lastWeek,
              today: today,
            ),
          ),
          'Cardio. Missed: 3 of 5 times.',
        );
      },
    );
    test('a strip: the timeframe, the marks summed', () {
      final stretch = checkOf(
        [const CheckRule(measure: CheckMeasure.minutes, target: 10)],
        period: TargetPeriod.day,
        name: 'Stretch',
      );
      const k = CheckPeriodState.kept, m = CheckPeriodState.missed;
      const o = CheckPeriodState.open, f = CheckPeriodState.future;
      final summary = dailyWeek(stretch, [k, k, m, o, f, f, f]);
      expect(
        plain(labelsIn('en').spoken(summary, thisWeek, today: today)),
        'Stretch. This week: 2 days kept, 1 missed, today open, 3 to come.',
      );
      expect(
        plain(labelsIn('ro').spoken(summary, thisWeek, today: today)),
        'Stretch. Săptămâna aceasta: 2 zile respectate, 1 ratată, '
        'azi în curs, mai urmează 3.',
      );
    });
    test('paused and blocked', () {
      final paused = checkOf([cardio5], enabled: false, name: 'Run');
      final open = periodOf(
        paused,
        thisWeek.start,
        thisWeek.end,
        state: CheckRowState.open,
        running: true,
        values: [3],
      );
      expect(
        plain(
          labelsIn(
            'en',
          ).spoken(onePeriod(paused, open, streak: 4), thisWeek, today: today),
        ),
        'Run. Paused: 3 of 5 times, 2 more by Sunday.',
      );
      expect(
        labelsIn('en').spoken(
          CheckSummary(check: paused, block: CheckBlock.needsCategory),
          thisWeek,
          today: today,
        ),
        'Run. Needs a category.',
      );
      expect(
        labelsIn('en').spoken(
          CheckSummary(check: paused, block: CheckBlock.slowPattern),
          thisWeek,
          today: today,
        ),
        'Run. This pattern takes too long on your events.',
      );
    });
  });

  group('N. the rule sheet\'s parts', () {
    group('the number part is the sentence\'s own', () {
      CheckNumber minutes(CheckNumberUse use, {bool pattern = false}) =>
          CheckNumber(
            mode: pattern ? CheckNumberMode.pattern : CheckNumberMode.label,
            key: pattern ? r'(\d+)\s*min' : 'minutes',
            use: use,
            threshold: 30,
          );
      const en = {
        CheckNumberUse.total: 'minutes, total',
        CheckNumberUse.average: 'minutes, average',
        CheckNumberUse.highest: 'minutes, highest',
        CheckNumberUse.lowest: 'minutes, lowest',
        CheckNumberUse.timesAtLeast: 'minutes at least 30',
        CheckNumberUse.timesAtMost: 'minutes at most 30',
      };
      for (final MapEntry(key: use, value: text) in en.entries) {
        test('$use, by a label and by a pattern', () {
          final labels = labelsIn('en');
          expect(labels.numberPart(minutes(use)), text);
          expect(
            labels.numberPart(minutes(use, pattern: true)),
            text.replaceFirst('minutes', 'pattern'),
          );
          // The sentence opens on the same words.
          final rule = CheckRule(
            measure: CheckMeasure.number,
            number: minutes(use),
          );
          expect(
            plain(labels.measure(rule)),
            startsWith(plain('$text${ReportLabels.separator}')),
          );
        });
      }
      test('a blank label reads as the text number; the threshold in the '
          'locale', () {
        expect(
          labelsIn('en').numberPart(const CheckNumber()),
          'Text number, total',
        );
        expect(
          labelsIn('de').numberPart(
            const CheckNumber(
              key: 'km',
              use: CheckNumberUse.timesAtLeast,
              threshold: 2.5,
            ),
          ),
          'km mindestens 2,5',
        );
        expect(
          labelsIn(
            'de',
          ).numberPart(minutes(CheckNumberUse.total, pattern: true)),
          'Muster, gesamt',
        );
        expect(
          labelsIn('ro').numberPart(minutes(CheckNumberUse.timesAtMost)),
          'minutes cel mult 30',
        );
      });
    });

    group('the Categories value', () {
      String value(String locale, Set<String> ids) =>
          plain(labelsIn(locale).categoriesValue(CheckRule(categoryIds: ids)));

      test('none, some, some gone, all gone', () {
        expect(value('en', {}), 'Every category');
        expect(value('en', {'yoga', 'cardio'}), 'Cardio, Yoga');
        expect(
          value('en', {'gone', 'swim', 'running', 'cardio'}),
          'Cardio, Running +1 · 1 deleted',
        );
        expect(value('en', {'gone', 'old'}), '2 deleted');
      });
      test('de and ro count the gone ones', () {
        expect(value('de', {'gone', 'swim'}), 'Swim · 1 gelöscht');
        expect(value('ro', {'gone'}), '1 ștearsă');
        expect(value('ro', {'a', 'b', 'c'}), '3 șterse');
      });
      test('the live ids are what the picker opens on', () {
        final labels = labelsIn('en');
        expect(
          labels.liveCategoryIds(
            const CheckRule(categoryIds: {'gone', 'swim', 'cardio'}),
          ),
          {'swim', 'cardio'},
        );
        expect(
          labels.liveCategoryIds(const CheckRule(categoryIds: {'gone'})),
          isEmpty,
        );
      });
    });

    group('a rule\'s problem in words', () {
      const en = {
        CheckRuleProblem.needsCategory: 'Needs a category',
        CheckRuleProblem.numberMissing: 'Choose the number to read',
        CheckRuleProblem.labelEmpty: 'Enter a label',
        CheckRuleProblem.patternEmpty: 'Enter a pattern',
        CheckRuleProblem.patternTooLong:
            'The pattern is longer than 200 characters',
        CheckRuleProblem.patternInvalid: 'This pattern cannot be read',
        CheckRuleProblem.patternTooSlow:
            'This pattern is too big — use smaller counts',
        CheckRuleProblem.patternRanOut:
            'This pattern takes too long on your events',
        CheckRuleProblem.targetEmpty: 'Enter a number',
        CheckRuleProblem.atLeastZero: 'At least 0 is always kept — set more',
        CheckRuleProblem.daysTooMany: 'A week has only 7 days',
      };
      test('every problem in en', () {
        final labels = labelsIn('en');
        expect(en.keys, CheckRuleProblem.values);
        for (final MapEntry(key: problem, value: text) in en.entries) {
          expect(labels.ruleProblem(problem, TargetPeriod.week), text);
        }
      });
      test('days above the period name the period', () {
        final labels = labelsIn('en');
        expect(
          [
            for (final period in TargetPeriod.values)
              labels.ruleProblem(CheckRuleProblem.daysTooMany, period),
          ],
          [
            'A day is one day',
            'A week has only 7 days',
            'A month has at most 31 days',
            'A year has at most 366 days',
          ],
        );
      });
      test('de and ro', () {
        expect(
          labelsIn(
            'de',
          ).ruleProblem(CheckRuleProblem.numberMissing, TargetPeriod.week),
          'Wähle die Zahl, die gelesen wird',
        );
        expect(
          labelsIn(
            'ro',
          ).ruleProblem(CheckRuleProblem.daysTooMany, TargetPeriod.month),
          'O lună are cel mult 31 de zile',
        );
      });
    });
  });

  group('O. a check\'s page after its reviews: its words', () {
    final en = labelsIn('en');
    const missedAtMost = CheckRule(
      categoryIds: {'cardio'},
      measure: CheckMeasure.missed,
      comparison: CheckComparison.atMost,
      target: 1,
    );
    CheckRule number(CheckNumberUse use, {num target = 80}) => CheckRule(
      categoryIds: const {'cardio'},
      measure: CheckMeasure.number,
      target: target,
      number: CheckNumber(key: 'km', use: use),
    );

    /// The running week's one rule, [check]'s first, as the Now group's
    /// row draws it.
    (CheckRuleResult, CheckPeriodResult) running(
      CalendarCheck check,
      CheckRowState state, {
      num? value,
      num? planned,
    }) {
      final rule = check.rules.single;
      final result = CheckRuleResult(
        rule: rule,
        value: value,
        target: rule.target,
        planned: planned,
        state: ruleStateOf(state, true),
        behind: state == CheckRowState.behind,
      );
      final period = CheckPeriodResult(
        start: thisWeek.start,
        end: thisWeek.end,
        state: periodStateOf(state),
        running: true,
        hint: hintOf(state),
        rules: [result],
        fraction: 0,
      );
      return (result, period);
    }

    String ruleRow(
      CheckLabels labels,
      CalendarCheck check,
      CheckRowState state, {
      num? value,
      num? planned,
    }) {
      final (result, period) = running(
        check,
        state,
        value: value,
        planned: planned,
      );
      return plain(
        labels.ruleResultCaption(
          result,
          period,
          TargetPeriod.week,
          today: today,
        ),
      );
    }

    String ruleSpoken(
      CheckLabels labels,
      CalendarCheck check,
      CheckRowState state, {
      num? value,
      num? planned,
    }) {
      final (result, period) = running(
        check,
        state,
        value: value,
        planned: planned,
      );
      final spoken = plain(
        labels.ruleResultSpoken(
          result,
          period,
          TargetPeriod.week,
          today: today,
        ),
      );
      return spoken.substring(spoken.indexOf(': ') + 2);
    }

    group('1a. a rule row says its count first', () {
      final five = checkOf(const [cardio5]);

      test('on course, behind, left out and lost while the period runs', () {
        expect(
          ruleRow(en, five, CheckRowState.onCourse, value: 1, planned: 4),
          '1 of 5 · On course',
        );
        expect(
          ruleRow(en, five, CheckRowState.behind, value: 1),
          '1 of 5 · Behind',
        );
        expect(
          ruleRow(en, five, CheckRowState.notCounted, value: 3),
          '3 of 5 · Not counted',
        );
        expect(
          ruleRow(en, five, CheckRowState.missed, value: 1),
          '1 of 5 · Missed',
        );
        expect(
          ruleRow(
            en,
            checkOf(const [missedAtMost]),
            CheckRowState.missed,
            value: 2,
          ),
          '2 · limit 1 · Missed',
        );
      });

      test('kept while running and open keep their forms (CC)', () {
        expect(
          ruleRow(
            en,
            checkOf(const [
              CheckRule(categoryIds: {'cardio'}, target: 3),
            ]),
            CheckRowState.kept,
            value: 3,
          ),
          '3 of 3 · done for the week',
        );
        expect(
          ruleRow(
            en,
            checkOf(const [
              CheckRule(categoryIds: {'cardio'}, target: 12),
            ]),
            CheckRowState.open,
            value: 1,
          ),
          '1 of 12 · 11 more by Sunday',
        );
      });

      test('spoken: the count with its unit, the state word last', () {
        expect(
          ruleSpoken(en, five, CheckRowState.onCourse, value: 1, planned: 4),
          '1 of 5 times, On course',
        );
        expect(
          ruleSpoken(en, five, CheckRowState.behind, value: 1),
          '1 of 5 times, Behind',
        );
      });

      test('the Checks page\'s row and a notification keep the verdict '
          'first', () {
        final (_, period) = running(
          five,
          CheckRowState.onCourse,
          value: 1,
          planned: 4,
        );
        expect(
          plain(en.caption(onePeriod(five, period), thisWeek, today: today)),
          'On course · 5 of 5 planned',
        );
        expect(
          plain(en.noticeText(period, five, today: today)),
          'On course · 5 of 5 planned',
        );
      });

      test('a one-rule check\'s Now row and the period row of the same '
          'running period say one caption', () {
        for (final (state, value, planned) in [
          (CheckRowState.onCourse, 1, 4),
          (CheckRowState.behind, 1, null),
          (CheckRowState.notCounted, 3, null),
          (CheckRowState.missed, 1, null),
        ]) {
          final (result, period) = running(
            five,
            state,
            value: value,
            planned: planned,
          );
          expect(
            en.ruleResultCaption(
              result,
              period,
              TargetPeriod.week,
              today: today,
            ),
            en.periodCaption(period, five),
            reason: state.name,
          );
        }
      });

      test('the templates hold the count-first forms, never "planned"', () {
        final templates = en
            .ruleResultTemplates(
              cardio5,
              TargetPeriod.week,
              today: today,
              running: true,
            )
            .map(plain);
        expect(
          templates,
          containsAll(['8 of 5 · On course', '88 of 5 · Behind']),
        );
        expect(templates.where((t) => t.contains('planned')), isEmpty);
      });
    });

    group('1b. "N more by …" only for a value that adds up', () {
      final cases = [
        ('an average', number(CheckNumberUse.average), 70, '70 of 80'),
        (
          'an average with no value',
          number(CheckNumberUse.average),
          null,
          '— of 80',
        ),
        ('a highest', number(CheckNumberUse.highest), 75, '75 of 80'),
        (
          'at least 3 missed',
          const CheckRule(
            categoryIds: {'cardio'},
            measure: CheckMeasure.missed,
            target: 3,
          ),
          1,
          '1 of 3',
        ),
      ];
      for (final (what, rule, value, count) in cases) {
        test(what, () {
          final check = checkOf([rule]);
          expect(ruleRow(en, check, CheckRowState.open, value: value), count);
          final (_, period) = running(check, CheckRowState.open, value: value);
          expect(
            plain(en.caption(onePeriod(check, period), thisWeek, today: today)),
            count,
          );
          expect(plain(en.noticeText(period, check, today: today)), count);
          expect(
            plain(en.spoken(onePeriod(check, period), thisWeek, today: today)),
            isNot(contains('more')),
          );
          for (final templates in [
            en.captionTemplates(check, thisWeek, today: today),
            en.ruleResultTemplates(
              rule,
              TargetPeriod.week,
              today: today,
              running: true,
            ),
          ]) {
            expect(templates.where((t) => t.contains('more')), isEmpty);
          }
        });
      }

      test('a total and a "times" use still say it', () {
        for (final rule in [
          number(CheckNumberUse.total),
          number(CheckNumberUse.timesAtLeast),
        ]) {
          expect(
            ruleRow(en, checkOf([rule]), CheckRowState.open, value: 70),
            '70 of 80 · 10 more by Sunday',
            reason: rule.number!.use.name,
          );
        }
      });
    });

    group('2. an at-most rule\'s spoken value says its unit', () {
      test('the rule row and the Checks page\'s row', () {
        final missed = checkOf(const [missedAtMost]);
        expect(
          ruleSpoken(en, missed, CheckRowState.missed, value: 2),
          '2 missed, limit 1, Missed',
        );
        final times = checkOf(const [
          CheckRule(
            categoryIds: {'cardio'},
            comparison: CheckComparison.atMost,
            target: 3,
          ),
        ]);
        expect(
          ruleSpoken(en, times, CheckRowState.missed, value: 4),
          '4 times, limit 3, Missed',
        );
        final (_, period) = running(missed, CheckRowState.missed, value: 2);
        expect(
          plain(en.spoken(onePeriod(missed, period), thisWeek, today: today)),
          endsWith('Missed: 2 missed, limit 1.'),
        );
      });

      test('de and ro', () {
        final missed = checkOf(const [missedAtMost]);
        expect(
          ruleSpoken(labelsIn('de'), missed, CheckRowState.missed, value: 2),
          startsWith('2 verpasst, max. 1, '),
        );
        for (final (value, said) in [
          (1, '1 ratată'),
          (2, '2 ratate'),
          (20, '20 de ratate'),
        ]) {
          expect(
            ruleSpoken(
              labelsIn('ro'),
              missed,
              CheckRowState.missed,
              value: value,
            ),
            startsWith('$said, limită 1, '),
          );
        }
      });
    });

    group('3. counts of four digits are grouped', () {
      final big = checkOf(const [
        CheckRule(categoryIds: {'cardio'}, target: 1200),
      ]);

      test('the Streak row', () {
        expect(
          plain(en.streakValue(1826, 1826, TargetPeriod.day)),
          '1,826 days · best 1,826',
        );
        expect(
          plain(labelsIn('de').streakValue(1826, 1826, TargetPeriod.day)),
          '1.826 Tage · Rekord 1.826',
        );
      });

      test('the number sheet\'s preview count', () {
        expect(en.l10n.calendarCheckPreviewCount(1200), '1,200 found');
        expect(
          labelsIn('ro').l10n.calendarCheckPreviewCount(1200),
          '1.200 de găsite',
        );
      });

      test('the Kept row', () {
        expect(
          plain(
            en.keptValue(
              kept: 1197,
              decided: 1200,
              share: 1197 / 1200,
              period: TargetPeriod.day,
              open: true,
            ),
          ),
          '1,197 of 1,200 days · 99 %',
        );
      });

      test('"more by" and its spoken twin', () {
        expect(
          ruleRow(en, big, CheckRowState.open, value: 3),
          '3 of 1,200 · 1,197 more by Sunday',
        );
        expect(
          ruleSpoken(en, big, CheckRowState.open, value: 3),
          '3 of 1,200 times, 1,197 more by Sunday, Open',
        );
        expect(
          ruleRow(labelsIn('de'), big, CheckRowState.open, value: 3),
          '3 von 1.200 · noch 1.197 bis Sonntag',
        );
        expect(
          ruleRow(labelsIn('ro'), big, CheckRowState.open, value: 3),
          '3 din 1.200 · încă 1.197 până la duminică',
        );
        // Under a thousand the Report's count key writes it, as before.
        expect(
          ruleRow(en, big, CheckRowState.open, value: 201),
          '201 of 1,200 · 999 more by Sunday',
        );
      });

      test('on the last day', () {
        final (result, period) = running(big, CheckRowState.open, value: 3);
        expect(
          plain(
            en.ruleResultCaption(
              result,
              period,
              TargetPeriod.week,
              today: thisWeek.end,
            ),
          ),
          '3 of 1,200 · 1,197 more today',
        );
      });
    });

    test('4. the Streak value joins its parts with the bound separator', () {
      const nb = ' ';
      expect(
        en.streakValue(4, 11, TargetPeriod.week),
        '4${nb}weeks${ReportLabels.separator}best${nb}11',
      );
      expect(en.streakValue(4, null, TargetPeriod.week), '4${nb}weeks');
      expect(
        en.streakTemplates(TargetPeriod.week).single,
        '888${nb}weeks${ReportLabels.separator}best${nb}888',
      );
    });

    group('5. the Kept row', () {
      String kept(int kept, int decided, {bool open = true}) => plain(
        en.keptValue(
          kept: kept,
          decided: decided,
          share: decided == 0 ? null : kept / decided,
          period: TargetPeriod.day,
          open: open,
        ),
      );

      test('100 % only with none missed, 0 % only with none kept', () {
        expect(kept(199, 200), '199 of 200 days · 99 %');
        expect(kept(200, 200), '200 of 200 days · 100 %');
        expect(kept(1, 300), '1 of 300 days · 1 %');
        expect(kept(0, 300), '0 of 300 days · 0 %');
        expect(kept(31, 40), '31 of 40 days · 78 %');
      });

      test('nothing decided: the open tail only while the running period '
          'is open', () {
        expect(kept(0, 0), 'Today open');
        expect(kept(0, 0, open: false), 'Not counted');
        expect(
          en.keptTemplates(TargetPeriod.week).map(plain),
          containsAll(['This week open', 'Not counted']),
        );
      });
    });

    group('6b. a period row speaks its period in words', () {
      CalendarCheck of(TargetPeriod period) =>
          checkOf(const [cardio5], period: period);

      test('a week, a day', () {
        final week = periodOf(
          of(TargetPeriod.week),
          lastWeek.start,
          lastWeek.end,
          state: CheckRowState.kept,
          running: false,
          values: [5],
        );
        expect(
          plain(en.periodSpoken(week, of(TargetPeriod.week))),
          'from November 23 to November 29: 5 of 5 times, Kept',
        );
        final day = periodOf(
          of(TargetPeriod.day),
          today,
          today,
          state: CheckRowState.kept,
          running: false,
          values: [5],
        );
        expect(
          plain(en.periodSpoken(day, of(TargetPeriod.day))),
          'Thursday, December 3: 5 of 5 times, Kept',
        );
        expect(
          plain(labelsIn('ro').periodSpoken(week, of(TargetPeriod.week))),
          startsWith('de la 23 noiembrie până la 29 noiembrie: '),
        );
      });
    });

    group('6c. Romanian says "o dată" in the spoken "of" form (the review '
        '4, DC)', () {
      final ro = lookupAppLocalizations(const Locale('ro'));

      test('a target of one: the times case "o dată", the others by their '
          'figure', () {
        expect(ro.calendarCheckSpokenOf('0', 1, 'times'), '0 din o dată');
        expect(ro.calendarCheckSpokenOf('0', 1, 'days'), '0 din 1 zi');
        expect(ro.calendarCheckSpokenOf('0', 1, 'tasks'), '0 din 1 sarcină');
        expect(ro.calendarCheckSpokenOf('0', 1, 'missed'), '0 din 1 ratată');
      });

      test('the few and other forms unchanged', () {
        expect(ro.calendarCheckSpokenOf('0', 3, 'times'), '0 din 3 ori');
        expect(ro.calendarCheckSpokenOf('0', 3, 'days'), '0 din 3 zile');
        expect(ro.calendarCheckSpokenOf('0', 20, 'times'), '0 din 20 de ori');
        expect(
          ro.calendarCheckSpokenOf('0', 20, 'tasks'),
          '0 din 20 de sarcini',
        );
      });

      test('a period row of a once-a-week check', () {
        final check = checkOf(const [
          CheckRule(categoryIds: {'cardio'}, target: 1),
        ]);
        final week = periodOf(
          check,
          lastWeek.start,
          lastWeek.end,
          state: CheckRowState.missed,
          running: false,
          values: [0],
        );
        expect(
          plain(labelsIn('ro').periodSpoken(week, check)),
          contains(': 0 din o dată, '),
        );
      });
    });

    group('7. the year strip\'s missed count agrees with its period', () {
      CheckHistoryYear year(int missed) => CheckHistoryYear(
        year: 2026,
        periods: const [],
        kept: 0,
        missed: missed,
        excused: 0,
      );

      test('ro: a year is masculine, a week feminine; en and de unchanged', () {
        final ro = labelsIn('ro');
        expect(
          plain(ro.yearStripCaption(year(1), TargetPeriod.year)),
          '1 ratat',
        );
        expect(
          plain(ro.yearStripCaption(year(2), TargetPeriod.year)),
          '2 ratați',
        );
        expect(
          plain(ro.yearStripCaption(year(1), TargetPeriod.week)),
          '1 ratată',
        );
        expect(
          ro.yearStripTemplates(TargetPeriod.year).captions.map(plain),
          everyElement(contains('ratați')),
        );
        expect(
          plain(en.yearStripCaption(year(8), TargetPeriod.week)),
          '8 missed',
        );
        expect(
          plain(labelsIn('de').yearStripCaption(year(8), TargetPeriod.week)),
          '8 verfehlt',
        );
      });
    });
  });

  group("P. a check's notices (sheets §5.2, §5.4)", () {
    const result = CheckNotice(on: true, minute: 1200);
    const reminder = CheckNotice(on: true, offset: 2, minute: 1080);

    String resultValue(
      CheckNotice notice,
      TargetPeriod period, {
      int weekStart = DateTime.monday,
      String locale = 'en',
    }) => plain(
      labelsIn(
        locale,
      ).resultValue(notice, period, weekStart: weekStart, time: '20:00'),
    );

    String reminderValue(
      CheckNotice notice,
      TargetPeriod period, {
      int weekStart = DateTime.monday,
      bool canRemind = true,
      String locale = 'en',
    }) => plain(
      labelsIn(locale).reminderValue(
        notice,
        period,
        weekStart: weekStart,
        time: '18:00',
        canRemind: canRemind,
      ),
    );

    test("the editor's Result row: off, then when and time per period", () {
      for (final period in TargetPeriod.values) {
        expect(resultValue(const CheckNotice(), period), 'Off');
        expect(
          resultValue(result.copyWith(on: false), period),
          'Off',
          reason: 'a stored result that is off',
        );
      }
      final dayAfter = result.copyWith(offset: 1);
      expect(resultValue(result, TargetPeriod.day), 'The same day · 20:00');
      expect(resultValue(dayAfter, TargetPeriod.day), 'The day after · 20:00');
      expect(resultValue(result, TargetPeriod.week), 'Sunday · 20:00');
      expect(resultValue(dayAfter, TargetPeriod.week), 'Monday · 20:00');
      expect(
        resultValue(result, TargetPeriod.week, weekStart: DateTime.sunday),
        'Saturday · 20:00',
      );
      for (final period in [TargetPeriod.month, TargetPeriod.year]) {
        expect(resultValue(result, period), 'The last day · 20:00');
        expect(resultValue(dayAfter, period), 'The day after · 20:00');
      }
    });

    test("the editor's Reminder row: off, no \"at least\" rule, then when "
        'and time per period', () {
      expect(reminderValue(const CheckNotice(), TargetPeriod.week), 'Off');
      expect(
        reminderValue(reminder, TargetPeriod.week, canRemind: false),
        'No "at least" rule',
      );
      expect(
        reminderValue(const CheckNotice(), TargetPeriod.week, canRemind: false),
        'Off',
      );
      expect(reminderValue(reminder, TargetPeriod.day), 'The same day · 18:00');
      expect(reminderValue(reminder, TargetPeriod.week), 'Friday · 18:00');
      expect(
        reminderValue(
          reminder.copyWith(offset: 6),
          TargetPeriod.week,
          weekStart: DateTime.saturday,
        ),
        'Saturday · 18:00',
        reason: "six days before a Friday's end is the week's first day",
      );
      for (final period in [TargetPeriod.month, TargetPeriod.year]) {
        expect(
          reminderValue(reminder.copyWith(offset: 0), period),
          'The last day · 18:00',
        );
        expect(reminderValue(reminder, period), '2 days before · 18:00');
        expect(
          reminderValue(reminder.copyWith(offset: 1), period),
          '1 day before · 18:00',
        );
      }
      expect(
        reminderValue(reminder.copyWith(offset: 30), TargetPeriod.month),
        '27 days before · 18:00',
        reason: "read clamped under a month's ceiling (AH)",
      );
    });

    test('a weekday value is sentence-cased where the locale writes it '
        'small', () {
      expect(
        resultValue(result, TargetPeriod.week, locale: 'ro'),
        'Duminică · 20:00',
      );
      expect(
        resultValue(result, TargetPeriod.week, locale: 'de'),
        'Sonntag · 20:00',
      );
    });

    String readBack({
      CheckNotice result = const CheckNotice(),
      CheckNotice reminder = const CheckNotice(),
      TargetPeriod period = TargetPeriod.week,
      bool canRemind = true,
      bool paused = false,
      bool held = false,
      bool waits = false,
      String locale = 'en',
    }) => plain(
      labelsIn(locale).noticeReadBack(
        result: result,
        reminder: reminder,
        period: period,
        weekStart: DateTime.monday,
        canRemind: canRemind,
        paused: paused,
        held: held,
        waits: waits,
        resultTime: '20:00',
        reminderTime: '18:00',
      ),
    );

    test('the read-back: a reminder that cannot be sent has no sentence', () {
      expect(
        readBack(result: result, reminder: reminder, canRemind: false),
        'The result arrives on Sunday at 20:00.',
      );
      expect(
        readBack(reminder: reminder, canRemind: false),
        'Nothing is sent.',
      );
      expect(
        readBack(result: result, reminder: result),
        'The result arrives on Sunday at 20:00. The reminder falls at the '
        'same time — only the result is sent.',
      );
    });

    test('the read-back: held and waits stand alone', () {
      expect(readBack(held: true), contains('switch one off first'));
      expect(readBack(result: result, waits: true), contains('this one waits'));
      expect(readBack(waits: true), 'Nothing is sent.');
    });

    test('the read-back: a check waits only when it would count (EC) — a '
        'reminder on with no "at least" rule sends nothing, so it waits for '
        'nothing', () {
      expect(
        readBack(reminder: reminder, canRemind: false, waits: true),
        'Nothing is sent.',
      );
      expect(
        readBack(reminder: reminder, waits: true),
        contains('this one waits'),
      );
      expect(
        readBack(
          result: result,
          reminder: reminder,
          canRemind: false,
          waits: true,
        ),
        contains('this one waits'),
        reason: 'a result on counts whatever the rules',
      );
    });

    test('the read-back: paused says only that nothing is sent, over every '
        'other line (ED)', () {
      for (final (locale, line) in [
        ('en', 'Nothing is sent while the check is paused.'),
        ('de', 'Solange der Check pausiert ist, wird nichts gesendet.'),
        ('ro', 'Cât timp verificarea e în pauză, nu se trimite nimic.'),
      ]) {
        for (final (held, waits) in [
          (false, false),
          (true, false),
          (false, true),
        ]) {
          expect(
            readBack(
              result: result,
              reminder: reminder,
              paused: true,
              held: held,
              waits: waits,
              locale: locale,
            ),
            line,
            reason: '$locale held $held waits $waits',
          );
        }
        expect(readBack(paused: true, locale: locale), line, reason: locale);
      }
    });

    test("the read-back's templates hold every line it can say, at the "
        'widest weekday and time', () {
      final labels = labelsIn('en');
      final templates = labels.noticeReadBackTemplates(time: '23:59');
      expect(
        templates.map(plain),
        containsAll([
          'Nothing is sent.',
          'Nothing is sent while the check is paused.',
          '10 checks already notify — switch one off first.',
          '10 checks already notify — this one waits until one of them '
              'stops.',
          'The result arrives on Wednesday at 23:59. A reminder on '
              'Wednesday at 23:59, only while something is still to do.',
          'The result arrives on Wednesday at 23:59. The reminder falls at '
              'the same time — only the result is sent.',
          "The result arrives on the period's last day at 23:59. A reminder "
              '27 days before the end at 23:59, only while something is '
              'still to do.',
        ]),
      );
    });
  });
}
