import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/constants/alert_constants.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/calendar_check_notice_planner.dart';
import 'package:anta/utils/calendar_check_notification_content.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/utils/digest_notification_content.dart';
import 'package:anta/utils/report_labels.dart';

/// The words with their no-break spaces made plain, so an expectation reads
/// as the line does.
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

final catalogue = [
  category('cardio', 'Cardio', 0),
  category('running', 'Running', 1),
];

CheckLabels labelsIn(String locale) =>
    CheckLabels(lookupAppLocalizations(Locale(locale)), categories: catalogue);

/// The week of Mon Nov 30 – Sun Dec 6, 2026.
final weekStart = DateTime.utc(2026, 11, 30);
final weekEnd = DateTime.utc(2026, 12, 6);

const cardio5 = CheckRule(categoryIds: {'cardio'}, target: 5);
const running2h = CheckRule(
  categoryIds: {'running'},
  measure: CheckMeasure.hours,
  target: 2,
);

CalendarCheck checkOf(List<CheckRule> rules, {String name = ''}) =>
    CalendarCheck(
      id: 'c1',
      name: name,
      rules: rules,
      createdAt: DateTime.utc(2026),
    );

/// A result fires the day after the week unless [at] says otherwise, so a
/// closed period is what it speaks of; a reminder on its last day.
PlannedCheckNotice fireOf(
  CalendarCheck check,
  CheckNoticeKind notice, {
  DateTime? at,
}) => PlannedCheckNotice(
  check: check,
  notice: notice,
  periodStart: weekStart,
  periodEnd: weekEnd,
  fireAt:
      at ??
      (notice == CheckNoticeKind.result
          ? DateTime(2026, 12, 7, 9)
          : DateTime(2026, 12, 6, 20)),
);

/// A closed week of [check]: each rule its value, met or not by [met].
CheckPeriodResult closedOf(
  CalendarCheck check,
  List<num?> values,
  List<bool> met, {
  required bool kept,
}) => CheckPeriodResult(
  start: weekStart,
  end: weekEnd,
  state: kept ? CheckPeriodState.kept : CheckPeriodState.missed,
  running: false,
  rules: [
    for (var i = 0; i < check.rules.length; i++)
      CheckRuleResult(
        rule: check.rules[i],
        value: values[i],
        target: check.rules[i].target,
        state: met[i] ? CheckRuleState.satisfied : CheckRuleState.unsatisfied,
      ),
  ],
  fraction: 0,
);

/// The running week, each rule open at its value.
CheckPeriodResult runningOf(CalendarCheck check, List<num?> values) =>
    CheckPeriodResult(
      start: weekStart,
      end: weekEnd,
      state: CheckPeriodState.open,
      running: true,
      rules: [
        for (var i = 0; i < check.rules.length; i++)
          CheckRuleResult(
            rule: check.rules[i],
            value: values[i],
            target: check.rules[i].target,
            state: CheckRuleState.open,
          ),
      ],
      fraction: 0,
    );

/// A reminder's fire: Thursday Dec 3, 20:00.
final thursday = DateTime(2026, 12, 3, 20);

/// The notification's three parts, no-break spaces made plain and the lines
/// one per row, so a record compares them by value.
({String title, String text, String lines}) said(
  DigestNotificationContent content,
) => (
  title: plain(content.title),
  text: plain(content.text),
  lines: content.lines.map(plain).join('\n'),
);

void main() {
  setUpAll(initializeDateFormatting);

  final one = checkOf([cardio5]);
  final two = checkOf([cardio5, running2h]);

  DigestNotificationContent keptWithStreak(CheckLabels labels) =>
      calendarCheckNotificationContent(
        fireOf(one, CheckNoticeKind.result),
        labels,
        period: closedOf(one, [5], [true], kept: true),
        streak: 4,
      );

  DigestNotificationContent missed(CheckLabels labels) =>
      calendarCheckNotificationContent(
        fireOf(one, CheckNoticeKind.result),
        labels,
        period: closedOf(one, [3], [false], kept: false),
        streak: 4,
      );

  DigestNotificationContent twoRules(CheckLabels labels) =>
      calendarCheckNotificationContent(
        fireOf(two, CheckNoticeKind.result),
        labels,
        period: closedOf(two, [5, 1.5], [true, false], kept: false),
      );

  DigestNotificationContent reminder(CheckLabels labels) =>
      calendarCheckNotificationContent(
        fireOf(one, CheckNoticeKind.reminder, at: thursday),
        labels,
        period: runningOf(one, [3]),
      );

  group('a result', () {
    test('kept, with a streak: the verdict, the count, the run', () {
      expect(said(keptWithStreak(labelsIn('en'))), (
        title: 'Cardio · at least 5 times a week',
        text: 'Kept · 5 of 5 · 4 in a row',
        lines: '',
      ));
      expect(said(keptWithStreak(labelsIn('de'))), (
        title: 'Cardio · mindestens 5 Mal pro Woche',
        text: 'Eingehalten · 5 von 5 · 4 in Folge',
        lines: '',
      ));
      expect(said(keptWithStreak(labelsIn('ro'))), (
        title: 'Cardio · cel puțin de 5 ori pe săptămână',
        text: 'Respectat · 5 din 5 · 4 la rând',
        lines: '',
      ));
    });

    test('kept, the period its own run alone: no streak said', () {
      final content = calendarCheckNotificationContent(
        fireOf(one, CheckNoticeKind.result),
        labelsIn('en'),
        period: closedOf(one, [6], [true], kept: true),
        streak: 1,
      );
      expect(plain(content.text), 'Kept · 6 of 5');
    });

    test('missed: the verdict and the count, never a streak', () {
      expect(plain(missed(labelsIn('en')).text), 'Missed · 3 of 5');
      expect(plain(missed(labelsIn('de')).text), 'Verfehlt · 3 von 5');
      expect(plain(missed(labelsIn('ro')).text), 'Ratat · 3 din 5');
    });

    test("several rules: the row's several-rules caption, then the verdict "
        "again and a line per rule as the period sheet's rule row says it — "
        'the expanded notification shows the lines and not the text', () {
      expect(said(twoRules(labelsIn('en'))), (
        title: 'Cardio · at least 5 times a week · +1 rule',
        text: 'Missed · 1 of 2 rules',
        lines: [
          'Missed · 1 of 2 rules',
          'Cardio · at least 5 times · 5 of 5 · Kept',
          'Running · at least 2 h · 1.5 h of 2 h · Missed',
        ].join('\n'),
      ));
      expect(said(twoRules(labelsIn('de'))), (
        title: 'Cardio · mindestens 5 Mal pro Woche · +1 Regel',
        text: 'Verfehlt · 1 von 2 Regeln',
        lines: [
          'Verfehlt · 1 von 2 Regeln',
          'Cardio · mindestens 5 Mal · 5 von 5 · Eingehalten',
          'Running · mindestens 2 Std. · 1,5 Std. von 2 Std. · Verfehlt',
        ].join('\n'),
      ));
      expect(said(twoRules(labelsIn('ro'))), (
        title: 'Cardio · cel puțin de 5 ori pe săptămână · +1 regulă',
        text: 'Ratat · 1 din 2 reguli',
        lines: [
          'Ratat · 1 din 2 reguli',
          'Cardio · cel puțin de 5 ori · 5 din 5 · Respectat',
          'Running · cel puțin 2 h · 1,5 h din 2 h · Ratat',
        ].join('\n'),
      ));
      expect(twoRules(labelsIn('en')).summary, isNull);
    });

    test('the verdict line is never pushed out: as many rule lines as '
        'kDigestMaxLines leaves room for', () {
      final rules = [
        for (var i = 0; i < CheckMetrics.maxRules + 1; i++)
          CheckRule(categoryIds: const {'cardio'}, target: 5 + i),
      ];
      for (final count in [CheckMetrics.maxRules, rules.length]) {
        final check = checkOf(rules.take(count).toList());
        final content = calendarCheckNotificationContent(
          fireOf(check, CheckNoticeKind.result),
          labelsIn('en'),
          period: closedOf(
            check,
            [for (final rule in check.rules) rule.target],
            [for (final _ in check.rules) true],
            kept: true,
          ),
        );
        expect(content.lines, hasLength(kDigestMaxLines), reason: '$count');
        expect(content.lines.first, content.text, reason: '$count');
        expect(content.summary, isNull);
      }
    });

    test('a check with a name is called by it', () {
      final named = checkOf([cardio5], name: 'Cardio week');
      final content = calendarCheckNotificationContent(
        fireOf(named, CheckNoticeKind.result),
        labelsIn('en'),
        period: closedOf(named, [5], [true], kept: true),
      );
      expect(content.title, 'Cardio week');
    });

    test("a name's line breaks and runs of blanks are one space in the "
        'title; a derived name keeps its no-break spaces', () {
      final named = checkOf([cardio5], name: ' Cardio\n\n  week\r\n\tone ');
      final content = calendarCheckNotificationContent(
        fireOf(named, CheckNoticeKind.result),
        labelsIn('en'),
        period: closedOf(named, [5], [true], kept: true),
      );
      expect(content.title, 'Cardio week one');

      final labels = labelsIn('en');
      expect(
        keptWithStreak(labels).title,
        labels.displayName(one),
        reason: 'not one character of the row\'s name moved',
      );
    });

    test('the title keeps all three no-break spaces', () {
      for (final space in ['\xa0', '\u{2007}', '\u{202f}']) {
        expect(
          checkNoticeTitle('Cardio${space}week'),
          'Cardio${space}week',
          reason: 'U+${space.codeUnitAt(0).toRadixString(16)}',
        );
      }
    });

    test('the title folds every line break, U+0085 included, and a run of '
        'breaks and blanks is one space', () {
      for (final white in ['\t', '\r\n', '\u{2028}', '\u{2029}', '\u0085']) {
        expect(
          checkNoticeTitle('Cardio${white}week'),
          'Cardio week',
          reason: 'U+${white.codeUnitAt(0).toRadixString(16)}',
        );
      }
      expect(
        checkNoticeTitle('Cardio \u0085\t\r\n\u{2028} \u{2029}  week'),
        'Cardio week',
      );
    });

    test('a run of blanks with a break or an ordinary space in it is one '
        'space, no-break spaces and all; a run of no-break spaces alone '
        'stays', () {
      for (final run in [
        ' \n\xa0',
        '\xa0\n',
        '\u{202f} ',
        ' \u{2007}\xa0',
        '\xa0\t\u{202f}',
      ]) {
        expect(
          checkNoticeTitle('Cardio${run}week'),
          'Cardio week',
          reason: run.codeUnits.map((unit) => unit.toRadixString(16)).join(),
        );
      }
      expect(
        checkNoticeTitle('Cardio\xa0\u{202f}week'),
        'Cardio\xa0\u{202f}week',
      );
    });

    test('the zero-width characters are dropped, a run around them folded; '
        'the joiners stay', () {
      expect(checkNoticeTitle('Car\u{feff}dio\u{200b}week'), 'Cardioweek');
      expect(checkNoticeTitle('Cardio \u{feff} week'), 'Cardio week');
      expect(
        checkNoticeTitle('Cardio\xa0\u{200b}\xa0week'),
        'Cardio\xa0\xa0week',
      );
      expect(
        checkNoticeTitle('\u{1f3c3}\u{200d}\u{2640}'),
        '\u{1f3c3}\u{200d}\u{2640}',
      );
    });

    test('the title is trimmed after the fold: a blank beside a dropped '
        'character goes too', () {
      expect(checkNoticeTitle('\u{200b} Gym'), 'Gym');
      expect(checkNoticeTitle('Gym \u{feff}'), 'Gym');
      expect(checkNoticeTitle('\u{200b} \u{200b}'), '');
    });

    test('a name that folds to nothing is no name: the title is the derived '
        'one, as for a check with no name', () {
      final labels = labelsIn('en');
      for (final name in ['\u{200b}', '\u{200b} \u{feff}', '\u{feff}\n']) {
        final named = checkOf([cardio5], name: name);
        final content = calendarCheckNotificationContent(
          fireOf(named, CheckNoticeKind.result),
          labels,
          period: closedOf(named, [5], [true], kept: true),
        );
        expect(
          content.title,
          labels.displayName(checkOf([cardio5])),
          reason: name.codeUnits.map((unit) => unit.toRadixString(16)).join(),
        );
        expect(content.title, isNotEmpty);
      }
    });

    test('a streak of exactly two is said; of one it is not', () {
      String textWith(int streak) => plain(
        calendarCheckNotificationContent(
          fireOf(one, CheckNoticeKind.result),
          labelsIn('en'),
          period: closedOf(one, [5], [true], kept: true),
          streak: streak,
        ).text,
      );
      expect(textWith(2), 'Kept · 5 of 5 · 2 in a row');
      expect(textWith(1), 'Kept · 5 of 5');
    });

    test("each measure's unit as the row writes it", () {
      const rules = [
        CheckRule(measure: CheckMeasure.days, target: 3),
        CheckRule(measure: CheckMeasure.hours, target: 2.5),
        CheckRule(measure: CheckMeasure.minutes, target: 150),
        CheckRule(
          measure: CheckMeasure.missed,
          comparison: CheckComparison.atMost,
          target: 1,
        ),
        CheckRule(measure: CheckMeasure.tasks, target: 10),
        CheckRule(
          measure: CheckMeasure.number,
          target: 12.5,
          number: CheckNumber(key: 'km'),
        ),
      ];
      const expected = {
        'en': [
          'Kept · 3 of 3',
          'Kept · 2.5 h of 2.5 h',
          'Kept · 150 min of 150 min',
          'Kept · 1 · limit 1',
          'Kept · 10 of 10',
          'Kept · 12.5 of 12.5',
        ],
        'de': [
          'Eingehalten · 3 von 3',
          'Eingehalten · 2,5 Std. von 2,5 Std.',
          'Eingehalten · 150 Min. von 150 Min.',
          'Eingehalten · 1 · max. 1',
          'Eingehalten · 10 von 10',
          'Eingehalten · 12,5 von 12,5',
        ],
        'ro': [
          'Respectat · 3 din 3',
          'Respectat · 2,5 h din 2,5 h',
          'Respectat · 150 min din 150 min',
          'Respectat · 1 · limită 1',
          'Respectat · 10 din 10',
          'Respectat · 12,5 din 12,5',
        ],
      };
      for (final MapEntry(key: locale, value: texts) in expected.entries) {
        final labels = labelsIn(locale);
        for (final (i, rule) in rules.indexed) {
          final check = checkOf([rule]);
          final content = calendarCheckNotificationContent(
            fireOf(check, CheckNoticeKind.result),
            labels,
            period: closedOf(check, [rule.target], [true], kept: true),
          );
          expect(plain(content.text), texts[i], reason: '$locale $rule');
        }
      }
    });
  });

  group('a result on its last day says what the row says that day', () {
    /// The running week on Sunday, its one rule at [value] in [rule].
    CheckPeriodResult sundayOf(
      CalendarCheck check,
      num value, {
      CheckPeriodState state = CheckPeriodState.open,
      CheckHint hint = CheckHint.none,
      CheckRuleState rule = CheckRuleState.open,
      num? planned,
    }) => CheckPeriodResult(
      start: weekStart,
      end: weekEnd,
      state: state,
      running: true,
      hint: hint,
      rules: [
        CheckRuleResult(
          rule: check.rules.single,
          value: value,
          target: check.rules.single.target,
          planned: planned,
          state: rule,
        ),
      ],
      fraction: 0,
    );

    String onSunday(
      CalendarCheck check,
      CheckPeriodResult period, {
      int streak = 0,
      String locale = 'en',
    }) => plain(
      calendarCheckNotificationContent(
        fireOf(check, CheckNoticeKind.result, at: DateTime(2026, 12, 6, 8)),
        labelsIn(locale),
        period: period,
        streak: streak,
      ).text,
    );

    const atMostOneMissed = CheckRule(
      categoryIds: {'cardio'},
      measure: CheckMeasure.missed,
      comparison: CheckComparison.atMost,
      target: 1,
    );
    final limit = checkOf([atMostOneMissed]);

    test('secured: kept, with the run it adds to', () {
      expect(
        onSunday(
          one,
          sundayOf(
            one,
            5,
            state: CheckPeriodState.kept,
            rule: CheckRuleState.secured,
          ),
          streak: 3,
        ),
        'Kept · done for the week · 3 in a row',
      );
    });

    test('lost: missed', () {
      expect(
        onSunday(
          limit,
          sundayOf(
            limit,
            2,
            state: CheckPeriodState.missed,
            rule: CheckRuleState.lost,
          ),
          streak: 3,
        ),
        'Missed · 2 · limit 1',
      );
    });

    test('open: the count and what is left today, never "Missed" before '
        'the day is over', () {
      expect(onSunday(one, sundayOf(one, 3)), '3 of 5 · 2 more today');
    });

    test('on course: the plan covers it', () {
      expect(
        onSunday(one, sundayOf(one, 3, hint: CheckHint.onCourse, planned: 2)),
        'On course · 5 of 5 planned',
      );
    });

    test('behind: what is left, today', () {
      expect(
        onSunday(one, sundayOf(one, 1, hint: CheckHint.behind)),
        'Behind · 1 of 5 · 4 more today',
      );
    });

    test('the day after, the closed verdict', () {
      expect(
        plain(keptWithStreak(labelsIn('en')).text),
        'Kept · 5 of 5 · 4 in a row',
      );
      expect(plain(missed(labelsIn('en')).text), 'Missed · 3 of 5');
    });
  });

  group('a reminder', () {
    test('behind: what is left and by when, as a notification has no meter '
        'beside it', () {
      CheckPeriodResult behind(CalendarCheck check, List<num> values) =>
          CheckPeriodResult(
            start: weekStart,
            end: weekEnd,
            state: CheckPeriodState.open,
            running: true,
            hint: CheckHint.behind,
            rules: [
              for (final (i, rule) in check.rules.indexed)
                CheckRuleResult(
                  rule: rule,
                  value: values[i],
                  target: rule.target,
                  state: CheckRuleState.open,
                  behind: true,
                ),
            ],
            fraction: 0,
          );
      String text(CalendarCheck check, List<num> values, String locale) =>
          plain(
            calendarCheckNotificationContent(
              fireOf(check, CheckNoticeKind.reminder, at: thursday),
              labelsIn(locale),
              period: behind(check, values),
            ).text,
          );

      expect(text(one, [1], 'en'), 'Behind · 1 of 5 · 4 more by Sunday');
      expect(
        text(one, [1], 'de'),
        'Im Rückstand · 1 von 5 · noch 4 bis Sonntag',
      );
      expect(
        text(one, [1], 'ro'),
        'În urmă · 1 din 5 · încă 4 până la duminică',
      );
      expect(
        text(two, [0, 0], 'en'),
        'Behind · 0 of 2 rules',
        reason: 'several rules say how many are met, as the row does',
      );

      final days = checkOf([
        const CheckRule(
          categoryIds: {'cardio'},
          measure: CheckMeasure.days,
          target: 5,
        ),
      ]);
      expect(text(days, [1], 'en'), 'Behind · 1 of 5 · 4 more by Sunday');
      expect(
        text(days, [1], 'de'),
        'Im Rückstand · 1 von 5 · noch 4 bis Sonntag',
      );
      expect(
        text(days, [1], 'ro'),
        'În urmă · 1 din 5 · încă 4 până la duminică',
      );
    });

    /// [check]'s reminder for [start]–[end] firing at [at], its one rule open
    /// at [value]; behind when [behind].
    String textIn(
      String locale,
      CalendarCheck check, {
      required DateTime start,
      required DateTime end,
      required DateTime at,
      required num value,
      bool behind = false,
    }) => plain(
      calendarCheckNotificationContent(
        PlannedCheckNotice(
          check: check,
          notice: CheckNoticeKind.reminder,
          periodStart: start,
          periodEnd: end,
          fireAt: at,
        ),
        labelsIn(locale),
        period: CheckPeriodResult(
          start: start,
          end: end,
          state: CheckPeriodState.open,
          running: true,
          hint: behind ? CheckHint.behind : CheckHint.none,
          rules: [
            CheckRuleResult(
              rule: check.rules.single,
              value: value,
              target: check.rules.single.target,
              state: CheckRuleState.open,
              behind: behind,
            ),
          ],
          fraction: 0,
        ),
      ).text,
    );

    test('a count of 1,000 or more is grouped as the row groups it', () {
      final year = CalendarCheck(
        id: 'c1',
        period: TargetPeriod.year,
        rules: const [
          CheckRule(categoryIds: {'cardio'}, target: 3000),
        ],
        createdAt: DateTime.utc(2026),
      );
      String text(String locale) => textIn(
        locale,
        year,
        start: DateTime.utc(2026),
        end: DateTime.utc(2026, 12, 31),
        at: thursday,
        value: 1000,
        behind: true,
      );

      expect(text('en'), 'Behind · 1,000 of 3,000 · 2,000 more by Dec 31');
      expect(
        text('de'),
        'Im Rückstand · 1.000 von 3.000 · noch 2.000 bis 31. Dez.',
      );
      expect(
        text('ro'),
        'În urmă · 1.000 din 3.000 · încă 2.000 până la 31 dec.',
      );
    });

    test('on the last day of a month and of a year it says today', () {
      CalendarCheck checkOver(TargetPeriod period) => CalendarCheck(
        id: 'c1',
        period: period,
        rules: const [
          CheckRule(categoryIds: {'cardio'}, target: 12),
        ],
        createdAt: DateTime.utc(2026),
      );
      final expected = {
        'en': '1 of 12 · 11 more today',
        'de': '1 von 12 · heute noch 11',
        'ro': '1 din 12 · încă 11 azi',
      };
      for (final MapEntry(key: locale, value: words) in expected.entries) {
        expect(
          textIn(
            locale,
            checkOver(TargetPeriod.month),
            start: DateTime.utc(2026, 11),
            end: DateTime.utc(2026, 11, 30),
            at: DateTime(2026, 11, 30, 9),
            value: 1,
          ),
          words,
          reason: '$locale, the month',
        );
        expect(
          textIn(
            locale,
            checkOver(TargetPeriod.year),
            start: DateTime.utc(2026),
            end: DateTime.utc(2026, 12, 31),
            at: DateTime(2026, 12, 31, 9),
            value: 1,
          ),
          words,
          reason: '$locale, the year',
        );
      }
    });

    test('what the row says of the running period on the fire day', () {
      expect(said(reminder(labelsIn('en'))), (
        title: 'Cardio · at least 5 times a week',
        text: '3 of 5 · 2 more by Sunday',
        lines: '',
      ));
      expect(
        plain(reminder(labelsIn('de')).text),
        '3 von 5 · noch 2 bis Sonntag',
      );
      expect(
        plain(reminder(labelsIn('ro')).text),
        '3 din 5 · încă 2 până la duminică',
      );
    });

    test('on the last day it says today', () {
      final content = calendarCheckNotificationContent(
        fireOf(one, CheckNoticeKind.reminder, at: DateTime(2026, 12, 6, 9)),
        labelsIn('en'),
        period: runningOf(one, [4]),
      );
      final row = labelsIn('en').caption(
        CheckSummary(
          check: one,
          periods: [
            runningOf(one, [4]),
          ],
          focus: runningOf(one, [4]),
          open: 1,
        ),
        CheckTimeframe.holding(
          CheckScale.week,
          weekEnd,
          weekStart: DateTime.monday,
        ),
        today: weekEnd,
      );
      expect(content.text, row);
      expect(content.text, isNot(contains('Sunday')));
    });
  });

  group('the row says the same', () {
    test("a result's text is the Checks page row's caption for that period, "
        'its streak included', () {
      for (final locale in ['en', 'de', 'ro']) {
        final labels = labelsIn(locale);
        final period = closedOf(one, [5], [true], kept: true);
        final row = labels.caption(
          CheckSummary(
            check: one,
            periods: [period],
            focus: period,
            kept: 1,
            streak: 4,
          ),
          CheckTimeframe.holding(
            CheckScale.week,
            weekStart,
            weekStart: DateTime.monday,
          ),
          today: DateTime.utc(2026, 12, 7),
        );
        expect(keptWithStreak(labels).text, row, reason: locale);
      }
    });

    test("a rule line is the rule row's sentence and caption", () {
      final labels = labelsIn('en');
      final period = closedOf(two, [5, 1.5], [true, false], kept: false);
      expect(twoRules(labels).lines, [
        twoRules(labels).text,
        for (final result in period.rules)
          [
            labels.sentence(result.rule),
            labels.ruleResultCaption(
              result,
              period,
              two.period,
              today: DateTime.utc(2026, 12, 7),
            ),
          ].join(ReportLabels.separator),
      ]);
    });
  });
}
