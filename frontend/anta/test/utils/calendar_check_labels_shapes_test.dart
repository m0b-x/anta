import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/calendar_check_periods.dart';
import 'package:anta/utils/calendar_check_rule_problem.dart';

/// The words of custom and one-time periods (`docs/calendar-checks-roadmap.md`
/// §11.3.10, FC): each new sentence in three languages, the one range
/// formatter, every rewritten method over a shape beside the unit it used to
/// take, and the templates that size their rows.

const int nbsp = 0x00A0;

/// [text] with its no-break spaces made plain, so an expectation reads as the
/// line does.
String plain(String text) => text.replaceAll(String.fromCharCode(nbsp), ' ');

final catalogue = [
  const CalendarCategory(
    id: 'cardio',
    name: 'Cardio',
    colorValue: 0xFF000000,
    iconKey: '',
    sortOrder: 0,
    isBuiltIn: false,
  ),
];

CheckLabels labelsIn(String locale) =>
    CheckLabels(lookupAppLocalizations(Locale(locale)), categories: catalogue);

/// Thursday Dec 3, 2026.
final today = DateTime.utc(2026, 12, 3);
final created = DateTime.utc(2026, 1, 1);

const cardio5 = CheckRule(categoryIds: {'cardio'}, target: 5);
const cardio60 = CheckRule(categoryIds: {'cardio'}, target: 60);

const threeDays = CheckShape(unit: TargetPeriod.day, every: 3);
const twoWeeks = CheckShape(unit: TargetPeriod.week, every: 2);
const threeMonths = CheckShape(unit: TargetPeriod.month, every: 3);
const twoYears = CheckShape(unit: TargetPeriod.year, every: 2);
const ninetyDays = CheckShape(unit: TargetPeriod.day, onceDays: 90);

/// Every custom and one-time shape the suite reads.
const shapes = <PeriodShape>[
  threeDays,
  twoWeeks,
  threeMonths,
  twoYears,
  ninetyDays,
];

CalendarCheck everyTwoWeeks({
  String name = '',
  DateTime? endDay,
  CheckStart start = CheckStart.firstEvent,
  DateTime? startDay,
  List<CheckRule> rules = const [cardio5],
}) => CalendarCheck(
  id: 'c2',
  name: name,
  every: 2,
  rules: rules,
  start: start,
  startDay: startDay ?? DateTime.utc(2026, 11, 30),
  endDay: endDay,
  createdAt: created,
);

/// Dec 10, 2026 through Mar 9, 2027: ninety days.
CalendarCheck onceCheck({String name = ''}) => CalendarCheck(
  id: 'c3',
  name: name,
  period: TargetPeriod.day,
  once: true,
  rules: const [cardio60],
  start: CheckStart.date,
  startDay: DateTime.utc(2026, 12, 10),
  endDay: DateTime.utc(2027, 3, 9),
  createdAt: created,
);

CheckPeriodResult periodOf(
  CalendarCheck check,
  DateTime start,
  DateTime end, {
  CheckPeriodState state = CheckPeriodState.open,
  bool running = false,
  num? value,
}) => CheckPeriodResult(
  start: start,
  end: end,
  state: state,
  running: running,
  rules: [
    CheckRuleResult(
      rule: check.rules.first,
      value: value,
      target: check.rules.first.target,
      state: switch (state) {
        CheckPeriodState.kept => CheckRuleState.satisfied,
        CheckPeriodState.missed => CheckRuleState.unsatisfied,
        _ => CheckRuleState.open,
      },
    ),
  ],
  fraction: 0,
);

CheckTimeframe frame(CheckScale scale, DateTime day) =>
    CheckTimeframe.holding(scale, day, weekStart: DateTime.monday);

/// The longest of [texts] by character count, the proxy a test without
/// layout has.
int widest(Iterable<String> texts) =>
    texts.map((t) => t.length).reduce(math.max);

void main() {
  setUpAll(initializeDateFormatting);

  group('the new words in three languages', () {
    test('Repeats: a unit, every N of it, and none', () {
      final en = labelsIn('en'), de = labelsIn('de'), ro = labelsIn('ro');
      expect(en.repeatsValue(TargetPeriod.week), 'Every week');
      expect(plain(en.repeatsValue(twoWeeks)), 'Every 2 weeks');
      expect(en.repeatsValue(ninetyDays), "Doesn't repeat");
      expect(plain(de.repeatsValue(twoWeeks)), 'Alle 2 Wochen');
      expect(de.repeatsValue(ninetyDays), 'Einmalig');
      expect(ro.repeatsValue(ninetyDays), 'O singură dată');
      expect(ro.repeatEvery(1, TargetPeriod.week), 'În fiecare săptămână');
      expect(
        [
          for (final n in [2, 19, 20, 21])
            plain(ro.repeatEvery(n, TargetPeriod.day)),
        ],
        [
          'La fiecare 2 zile',
          'La fiecare 19 zile',
          'La fiecare 20 de zile',
          'La fiecare 21 de zile',
        ],
      );
    });

    test('Repeats and the length ceiling are bound from the figure to the end '
        'and nowhere before it', () {
      final noBreak = String.fromCharCode(0xa0);
      for (final locale in ['en', 'de', 'ro']) {
        final labels = labelsIn(locale);
        for (final unit in TargetPeriod.values) {
          for (final count in {2, 99, CheckMetrics.everyMaxOf(unit)}) {
            for (final text in [
              labels.repeatEvery(count, unit),
              labels.lengthMax(count, unit),
            ]) {
              final figure = text.indexOf(RegExp(r'\d'));
              final reason = '$locale ${unit.name} $count "$text"';
              expect(
                text.substring(0, figure),
                isNot(contains(noBreak)),
                reason: reason,
              );
              expect(
                text.substring(figure),
                isNot(contains(' ')),
                reason: reason,
              );
            }
          }
        }
      }
      expect(
        labelsIn('ro').repeatEvery(999, TargetPeriod.day),
        'La fiecare 999${noBreak}de${noBreak}zile',
      );
    });

    test('a derived name ends "every 2 weeks" or "by" the last day', () {
      final en = labelsIn('en'), de = labelsIn('de'), ro = labelsIn('ro');
      expect(plain(en.per(twoWeeks)), 'every 2 weeks');
      expect(plain(de.per(twoWeeks)), 'alle 2 Wochen');
      expect(
        [
          for (final n in [2, 19, 20, 21])
            plain(ro.per(CheckShape(unit: TargetPeriod.day, every: n))),
        ],
        [
          'la fiecare 2 zile',
          'la fiecare 19 zile',
          'la fiecare 20 de zile',
          'la fiecare 21 de zile',
        ],
      );
      expect(
        plain(en.derivedName(everyTwoWeeks())),
        'Cardio · at least 5 times every 2 weeks',
      );
      expect(
        plain(en.derivedName(onceCheck())),
        'Cardio · at least 60 times by Mar 9, 2027',
      );
      final last = DateTime.utc(2027, 3, 9);
      expect(plain(de.per(ninetyDays, until: last)), 'bis 9. März 2027');
      expect(ro.per(ninetyDays, until: last), 'până la 9 mar. 2027');
      expect(en.per(ninetyDays), 'a period');
    });

    test('a calendar unit names itself as it did', () {
      final en = labelsIn('en');
      for (final unit in TargetPeriod.values) {
        expect(en.per(unit), en.l10n.calendarCheckPer(unit.name));
      }
    });

    test('the groups and the headings', () {
      for (final (locale, words) in [
        ('en', ['Custom periods', 'One-time', 'Ended', 'Paused', 'Periods']),
        (
          'de',
          ['Eigene Zeiträume', 'Einmalig', 'Beendet', 'Pausiert', 'Zeiträume'],
        ),
        (
          'ro',
          [
            'Perioade personalizate',
            'O singură dată',
            'Încheiate',
            'În pauză',
            'Perioade',
          ],
        ),
      ]) {
        final labels = labelsIn(locale);
        expect(
          [
            labels.customGroup,
            labels.onceGroup,
            labels.endedGroup,
            labels.pausedGroup,
            labels.periodsHeading,
          ],
          words,
          reason: locale,
        );
      }
    });

    test('the length sheet: units, the ceiling, the length', () {
      final en = labelsIn('en'), de = labelsIn('de'), ro = labelsIn('ro');
      expect(
        [for (final u in TargetPeriod.values) en.unitWord(u)],
        ['Days', 'Weeks', 'Months', 'Years'],
      );
      expect(
        [for (final u in TargetPeriod.values) de.unitWord(u)],
        ['Tage', 'Wochen', 'Monate', 'Jahre'],
      );
      expect(
        [for (final u in TargetPeriod.values) ro.unitWord(u)],
        ['Zile', 'Săptămâni', 'Luni', 'Ani'],
      );
      // A reason in the read-back ends as its sentences do.
      expect(plain(en.lengthMax(99, TargetPeriod.week)), 'At most 99 weeks.');
      expect(
        plain(de.lengthMax(99, TargetPeriod.week)),
        'Höchstens 99 Wochen.',
      );
      expect(
        [
          for (final n in [1, 2, 19, 20, 21])
            plain(ro.lengthMax(n, TargetPeriod.day)),
        ],
        [
          'Cel mult 1 zi.',
          'Cel mult 2 zile.',
          'Cel mult 19 zile.',
          'Cel mult 20 de zile.',
          'Cel mult 21 de zile.',
        ],
      );
      expect(
        [en.lengthEmpty, en.tooLong, en.endBeforeStart],
        [
          'Enter a number.',
          'At most 10 years.',
          'The end is before the start.',
        ],
      );
      expect(
        [ro.lengthEmpty, ro.tooLong, ro.endBeforeStart],
        [
          'Introdu un număr.',
          'Cel mult 10 ani.',
          'Sfârșitul este înaintea începutului.',
        ],
      );
      expect(
        en.ruleProblem(CheckRuleProblem.targetEmpty, TargetPeriod.week),
        'Enter a number',
        reason: "a rule's caption keeps its text",
      );
      expect(en.lengthValue(90), '90 days');
      expect(de.lengthValue(90), '90 Tage');
      expect(ro.lengthValue(90), '90 de zile');
      expect(ro.lengthValue(19), '19 zile');
      // Grouped as the editor's read-back groups its count.
      expect(en.lengthValue(3660), '3,660 days');
      expect(de.lengthValue(3660), '3.660 Tage');
      expect(ro.lengthValue(3660), '3.660 de zile');
    });

    test('a one-time read-back, grouped, and its plural forms', () {
      final en = labelsIn('en').l10n,
          de = labelsIn('de').l10n,
          ro = labelsIn('ro').l10n;
      expect(en.calendarCheckReadOnce(3660), '3,660 days, judged as a whole.');
      expect(
        de.calendarCheckReadOnce(3660),
        '3.660 Tage, als Ganzes gewertet.',
      );
      expect(
        [
          for (final n in [1, 2, 19, 20, 21]) ro.calendarCheckReadOnce(n),
        ],
        [
          '1 zi, judecată ca un întreg.',
          '2 zile, judecate ca un întreg.',
          '19 zile, judecate ca un întreg.',
          '20 de zile, judecate ca un întreg.',
          '21 de zile, judecate ca un întreg.',
        ],
      );
      expect(en.calendarCheckOnceTooLong(10), 'At most 10 years');
      expect(de.calendarCheckOnceTooLong(10), 'Höchstens 10 Jahre');
      expect(ro.calendarCheckOnceTooLong(10), 'Cel mult 10 ani');
      expect(ro.calendarCheckOnceTooLong(20), 'Cel mult 20 de ani');
    });

    test("a duration past the Until bound names the bound's day (FW)", () {
      final bound = DateTime.utc(2036, 12, 11);
      expect(
        [
          for (final locale in ['en', 'de', 'ro'])
            plain(labelsIn(locale).untilTooLate(bound)),
        ],
        [
          'No later than Dec 11, 2036.',
          'Spätestens 11. Dez. 2036.',
          'Cel târziu 11 dec. 2036.',
        ],
      );
    });

    test('a days rule above a custom or one-time period', () {
      final en = labelsIn('en'), ro = labelsIn('ro');
      const problem = CheckRuleProblem.daysTooMany;
      expect(
        en.ruleProblem(problem, TargetPeriod.week),
        'A week has only 7 days',
      );
      expect(en.ruleProblem(problem, twoWeeks), 'This period has only 14 days');
      expect(en.ruleProblem(problem, threeDays), 'This period has only 3 days');
      expect(
        en.ruleProblem(problem, threeMonths),
        'This period has only 93 days',
      );
      expect(
        en.ruleProblem(problem, twoYears),
        'This period has only 732 days',
      );
      expect(
        en.ruleProblem(problem, ninetyDays),
        'This period has only 90 days',
      );
      expect(
        [
          for (final n in [2, 19, 20, 21])
            ro.ruleProblem(
              problem,
              CheckShape(unit: TargetPeriod.day, every: n),
            ),
        ],
        [
          'Perioada are doar 2 zile',
          'Perioada are doar 19 zile',
          'Perioada are doar 20 de zile',
          'Perioada are doar 21 de zile',
        ],
      );
    });

    test('the running period: this period, now, ended', () {
      for (final (locale, words) in [
        ('en', ['This week', 'This period', 'Now', 'Ended']),
        ('de', ['Diese Woche', 'Dieser Zeitraum', 'Jetzt', 'Beendet']),
        ('ro', ['Săptămâna aceasta', 'Perioada aceasta', 'Acum', 'Încheiată']),
      ]) {
        final labels = labelsIn(locale);
        expect(
          [
            labels.runningPeriodName(TargetPeriod.week),
            labels.runningPeriodName(twoWeeks),
            labels.runningPeriodName(ninetyDays),
            labels.runningPeriodName(ninetyDays, ended: true),
          ],
          words,
          reason: locale,
        );
      }
    });

    test('Counts from: the shipped word, now, today', () {
      final en = labelsIn('en'), ro = labelsIn('ro');
      expect(en.startCreatedWord(TargetPeriod.week), 'This week');
      expect(en.startCreatedWord(twoWeeks), 'Now');
      expect(en.startCreatedWord(ninetyDays), 'Today');
      expect(ro.startCreatedWord(ninetyDays), 'Azi');
    });

    test('Until: no end, or the day', () {
      final en = labelsIn('en'), de = labelsIn('de'), ro = labelsIn('ro');
      expect(en.untilValue(null), 'No end');
      expect(de.untilValue(null), 'Kein Ende');
      expect(ro.untilValue(null), 'Fără sfârșit');
      expect(en.untilValue(DateTime.utc(2027, 3, 14)), 'Mar 14, 2027');
    });

    test("an open custom strip says this period's open", () {
      expect(
        labelsIn('en').l10n.calendarCheckOpenTail('other'),
        'this period open',
      );
      expect(
        labelsIn('de').l10n.calendarCheckOpenTail('other'),
        'dieser Zeitraum offen',
      );
      expect(
        labelsIn('ro').l10n.calendarCheckOpenTail('other'),
        'perioada aceasta în curs',
      );
    });
  });

  group('range (FC, the look H)', () {
    final en = labelsIn('en');
    String title(DateTime a, DateTime b) => en.range(a, b, today: today);
    String row(DateTime a, DateTime b) =>
        en.range(a, b, today: today, row: true);

    /// A range breaks only after its dash: every space is a no-break space
    /// but the one after a spaced dash, which is the only plain space; the
    /// one before it is a no-break space. A range without a spaced dash
    /// ("7.–13. Dez.") does not break at all.
    void bound(String text) {
      final units = text.codeUnits;
      final dash = text.indexOf('–');
      final plainSpaces = [
        for (var i = 0; i < units.length; i++)
          if (units[i] == 0x20) i,
      ];
      final spaced = dash > 0 && units[dash - 1] == nbsp;
      expect(plainSpaces, spaced ? [dash + 1] : isEmpty, reason: text);
    }

    test('one day', () {
      final day = DateTime.utc(2026, 12, 7);
      expect(plain(title(day, day)), 'Monday, December 7');
      expect(plain(row(day, day)), 'Mon, Dec 7');
      final next = DateTime.utc(2027, 1, 7);
      expect(plain(title(next, next)), 'Thursday, January 7, 2027');
      bound(title(day, day));
    });

    test('days inside a month, across one, across New Year, another year', () {
      final inMonth = title(
        DateTime.utc(2026, 12, 7),
        DateTime.utc(2026, 12, 13),
      );
      expect(plain(inMonth), 'Dec 7 – 13');
      expect(inMonth.codeUnitAt(inMonth.indexOf('–') - 1), nbsp);
      bound(inMonth);
      final acrossMonth = title(
        DateTime.utc(2026, 11, 28),
        DateTime.utc(2026, 12, 11),
      );
      expect(plain(acrossMonth), 'Nov 28 – Dec 11');
      bound(acrossMonth);
      final acrossYear = title(
        DateTime.utc(2026, 12, 28),
        DateTime.utc(2027, 1, 10),
      );
      expect(plain(acrossYear), 'Dec 28, 2026 – Jan 10, 2027');
      bound(acrossYear);
      expect(
        plain(row(DateTime.utc(2026, 12, 28), DateTime.utc(2027, 1, 10))),
        'Dec 28 – Jan 10',
      );
      final otherYear = title(
        DateTime.utc(2025, 3, 2),
        DateTime.utc(2025, 3, 15),
      );
      expect(plain(otherYear), 'Mar 2 – 15, 2025');
      bound(otherYear);
      expect(
        plain(row(DateTime.utc(2025, 3, 2), DateTime.utc(2025, 3, 15))),
        'Mar 2 – 15',
      );
    });

    test('whole months, inside a year and across one', () {
      expect(
        plain(title(DateTime.utc(2027, 3), DateTime.utc(2027, 3, 31))),
        'March 2027',
      );
      expect(row(DateTime.utc(2027, 3), DateTime.utc(2027, 3, 31)), 'March');
      final inYear = title(DateTime.utc(2026), DateTime.utc(2026, 3, 31));
      expect(plain(inYear), 'Jan – Mar 2026');
      bound(inYear);
      expect(
        plain(row(DateTime.utc(2026), DateTime.utc(2026, 3, 31))),
        'Jan – Mar',
      );
      final across = title(DateTime.utc(2026, 12), DateTime.utc(2027, 2, 28));
      expect(plain(across), 'Dec 2026 – Feb 2027');
      bound(across);
      expect(
        plain(row(DateTime.utc(2026, 12), DateTime.utc(2027, 2, 28))),
        'Dec 2026 – Feb 2027',
      );
    });

    test('a whole year and whole years', () {
      expect(title(DateTime.utc(2026), DateTime.utc(2026, 12, 31)), '2026');
      final years = title(DateTime.utc(2026), DateTime.utc(2027, 12, 31));
      expect(plain(years), '2026 – 2027');
      expect(years.codeUnits, [
        ...'2026'.codeUnits,
        nbsp,
        ...'– 2027'.codeUnits,
      ]);
      expect(row(DateTime.utc(2026), DateTime.utc(2027, 12, 31)), years);
    });

    test('a row of days a year or longer keeps its years', () {
      expect(
        plain(row(DateTime.utc(2026, 1, 5), DateTime.utc(2027, 1, 4))),
        'Jan 5, 2026 – Jan 4, 2027',
      );
    });

    test('German and Romanian', () {
      final de = labelsIn('de'), ro = labelsIn('ro');
      final deDays = de.range(
        DateTime.utc(2026, 12, 7),
        DateTime.utc(2026, 12, 13),
        today: today,
      );
      expect(plain(deDays), '7.–13. Dez.');
      bound(deDays);
      final deAcross = de.range(
        DateTime.utc(2026, 12, 28),
        DateTime.utc(2027, 1, 10),
        today: today,
      );
      expect(plain(deAcross), '28. Dez. 2026 – 10. Jan. 2027');
      bound(deAcross);
      final roMonths = ro.range(
        DateTime.utc(2026, 12),
        DateTime.utc(2027, 2, 28),
        today: today,
      );
      bound(roMonths);
      expect(plain(roMonths), contains('2026 – '));
    });
  });

  group('each rewritten method over a shape, the unit unchanged', () {
    final en = labelsIn('en');

    test('a period row and its title', () {
      final week = periodOf(
        everyTwoWeeks(),
        DateTime.utc(2026, 12, 7),
        DateTime.utc(2026, 12, 13),
      );
      expect(plain(en.periodLabel(week, TargetPeriod.week)), 'Dec 7 – 13');
      final cases = <PeriodShape, (DateTime, DateTime, String)>{
        threeDays: (
          DateTime.utc(2026, 12, 7),
          DateTime.utc(2026, 12, 9),
          'Dec 7 – 9',
        ),
        twoWeeks: (
          DateTime.utc(2026, 12, 7),
          DateTime.utc(2026, 12, 20),
          'Dec 7 – 20',
        ),
        threeMonths: (
          DateTime.utc(2026, 1),
          DateTime.utc(2026, 3, 31),
          'Jan – Mar',
        ),
        twoYears: (
          DateTime.utc(2026),
          DateTime.utc(2027, 12, 31),
          '2026 – 2027',
        ),
        ninetyDays: (
          DateTime.utc(2026, 12, 10),
          DateTime.utc(2027, 3, 9),
          'Dec 10 – Mar 9',
        ),
      };
      for (final MapEntry(key: shape, value: (start, end, label))
          in cases.entries) {
        final period = periodOf(everyTwoWeeks(), start, end);
        expect(plain(en.periodLabel(period, shape)), label, reason: '$shape');
        expect(
          en.periodTitle(period, shape, today: today),
          en.range(start, end, today: today),
        );
      }
      final acrossYear = periodOf(
        everyTwoWeeks(),
        DateTime.utc(2026, 12, 28),
        DateTime.utc(2027, 1, 10),
      );
      expect(
        plain(en.periodTitle(acrossYear, twoWeeks, today: today)),
        'Dec 28, 2026 – Jan 10, 2027',
      );
      expect(
        plain(en.periodTitle(week, TargetPeriod.week, today: today)),
        'Dec 7 – 13',
      );
    });

    test('a period said aloud', () {
      final check = everyTwoWeeks();
      final period = periodOf(
        check,
        DateTime.utc(2026, 12, 7),
        DateTime.utc(2026, 12, 20),
        value: 3,
      );
      final spoken = en.periodSpoken(period, check);
      expect(spoken, isNot(contains('–')));
      expect(spoken, contains('December 7'));
      expect(spoken, contains('December 20'));
      final years = periodOf(
        check,
        DateTime.utc(2026),
        DateTime.utc(2027, 12, 31),
        value: 3,
      );
      expect(
        en.periodSpoken(years, check, kind: twoYears),
        startsWith('from 2026 to 2027: '),
      );
    });

    test('the streak, the share kept and the year strip', () {
      expect(plain(en.streakValue(4, null, TargetPeriod.week)), '4 weeks');
      expect(plain(en.streakValue(4, null, twoWeeks)), '4 periods');
      expect(
        plain(
          en.keptValue(
            kept: 3,
            decided: 4,
            share: 0.75,
            period: twoWeeks,
            open: false,
          ),
        ),
        '3 of 4 periods · 75 %',
      );
      expect(
        en.keptValue(
          kept: 0,
          decided: 0,
          share: null,
          period: twoWeeks,
          open: true,
        ),
        'This period open',
      );
      const year = CheckHistoryYear(
        year: 2026,
        periods: [],
        kept: 3,
        missed: 1,
        excused: 0,
      );
      expect(
        plain(en.yearStripLabel(year, TargetPeriod.week)),
        'Kept 3 of 4 weeks',
      );
      expect(plain(en.yearStripLabel(year, twoWeeks)), 'Kept 3 of 4 periods');
      expect(
        en.yearStripSpoken('2026', year, twoWeeks, open: true, toCome: 0),
        '2026: 3 periods kept, 1 missed, this period open',
      );
    });

    test('the Checks page: a custom strip and a one-time meter', () {
      final check = everyTwoWeeks(name: 'Cardio');
      final periods = [
        for (var i = 0; i < 13; i++)
          periodOf(
            check,
            DateTime.utc(2026, 1, 5 + 14 * i),
            DateTime.utc(2026, 1, 18 + 14 * i),
            state: i < 9
                ? CheckPeriodState.kept
                : i < 12
                ? CheckPeriodState.missed
                : CheckPeriodState.open,
            running: i == 12,
          ),
      ];
      final strip = CheckSummary(
        check: check,
        since: created,
        periods: periods,
        focus: periods.last,
        kept: 9,
        missed: 3,
        open: 1,
      );
      final year = frame(CheckScale.year, today);
      expect(
        plain(en.caption(strip, year, today: today)),
        'Kept 9 of 12 periods · this period open',
      );
      expect(en.spoken(strip, year, today: today), contains('9 periods kept'));

      final once = onceCheck(name: 'Run');
      final running = periodOf(
        once,
        DateTime.utc(2026, 12, 10),
        DateTime.utc(2027, 3, 9),
        running: true,
        value: 12,
      );
      final meter = CheckSummary(
        check: once,
        since: DateTime.utc(2026, 12, 10),
        periods: [running],
        focus: running,
        open: 1,
      );
      final week = frame(CheckScale.week, DateTime.utc(2027, 1, 6));
      final jan = DateTime.utc(2027, 1, 6);
      expect(
        plain(en.caption(meter, week, today: jan)),
        '12 of 60 · 48 more by Mar 9',
      );
      expect(
        widest(en.captionTemplates(once, week, today: jan)),
        greaterThanOrEqualTo(en.caption(meter, week, today: jan).length),
      );
      expect(
        widest(en.captionTemplates(check, year, today: today)),
        greaterThanOrEqualTo(en.caption(strip, year, today: today).length),
      );
    });

    test('a weekly check still names its weekday, a custom one its date', () {
      final weekly = CalendarCheck(
        id: 'w',
        rules: const [cardio5],
        createdAt: created,
      );
      final running = periodOf(
        weekly,
        DateTime.utc(2026, 11, 30),
        DateTime.utc(2026, 12, 6),
        running: true,
        value: 3,
      );
      final summary = CheckSummary(
        check: weekly,
        since: created,
        periods: [running],
        focus: running,
        open: 1,
      );
      final week = frame(CheckScale.week, today);
      expect(
        plain(en.caption(summary, week, today: today)),
        '3 of 5 · 2 more by Sunday',
      );
      final custom = everyTwoWeeks();
      final two = periodOf(
        custom,
        DateTime.utc(2026, 11, 30),
        DateTime.utc(2026, 12, 13),
        running: true,
        value: 3,
      );
      final customSummary = CheckSummary(
        check: custom,
        since: created,
        periods: [two],
        focus: two,
        open: 1,
      );
      expect(
        plain(en.caption(customSummary, week, today: today)),
        '3 of 5 · 2 more by Dec 13',
      );
    });
  });

  group('a check that has ended', () {
    final en = labelsIn('en');
    final year2028 = frame(CheckScale.year, DateTime.utc(2028, 6, 1));
    final later = DateTime.utc(2028, 6, 1);

    test('a repeating check says when it ended', () {
      final check = everyTwoWeeks(
        name: 'Cardio',
        endDay: DateTime.utc(2027, 3, 10),
      );
      final summary = CheckSummary(
        check: check,
        ended: true,
        until: DateTime.utc(2027, 3, 14),
      );
      expect(
        plain(en.caption(summary, year2028, today: later)),
        'Ended Mar 14, 2027',
      );
      expect(
        en.spoken(summary, year2028, today: later),
        'Cardio. Ended March 14, 2027.',
      );
      expect(
        plain(labelsIn('de').caption(summary, year2028, today: later)),
        'Beendet am 14. März 2027',
      );
      expect(
        widest(en.captionTemplates(check, year2028, today: later)),
        greaterThanOrEqualTo(
          en.caption(summary, year2028, today: later).length,
        ),
      );
    });

    test('paused or not, Ended outranks it', () {
      final check = CalendarCheck(
        id: 'p',
        name: 'Cardio',
        rules: const [cardio5],
        endDay: DateTime.utc(2027, 3, 10),
        enabled: false,
        createdAt: created,
      );
      final summary = CheckSummary(
        check: check,
        ended: true,
        until: DateTime.utc(2027, 3, 14),
      );
      expect(
        plain(en.caption(summary, year2028, today: later)),
        'Ended Mar 14, 2027',
      );
    });

    test('a one-time check keeps its verdict', () {
      final check = onceCheck(name: 'Run');
      final judged = periodOf(
        check,
        DateTime.utc(2026, 12, 10),
        DateTime.utc(2027, 3, 9),
        state: CheckPeriodState.kept,
        value: 60,
      );
      final summary = CheckSummary(
        check: check,
        focus: judged,
        ended: true,
        until: DateTime.utc(2027, 3, 9),
      );
      expect(
        plain(en.caption(summary, year2028, today: later)),
        'Kept · 60 of 60',
      );
      expect(
        en.spoken(summary, year2028, today: later),
        'Run. Ended. Kept: 60 of 60 times.',
      );
      expect(
        widest(en.captionTemplates(check, year2028, today: later)),
        greaterThanOrEqualTo(
          en.caption(summary, year2028, today: later).length,
        ),
      );
    });

    test('a timeframe that holds its periods reads as its shape', () {
      final check = everyTwoWeeks(
        name: 'Cardio',
        endDay: DateTime.utc(2027, 3, 10),
      );
      final kept = periodOf(
        check,
        DateTime.utc(2027, 3, 1),
        DateTime.utc(2027, 3, 14),
        state: CheckPeriodState.kept,
        value: 5,
      );
      final summary = CheckSummary(
        check: check,
        periods: [kept],
        focus: kept,
        kept: 1,
        ended: true,
        until: DateTime.utc(2027, 3, 14),
      );
      expect(
        plain(
          en.caption(
            summary,
            frame(CheckScale.week, DateTime.utc(2027, 3, 1)),
            today: later,
          ),
        ),
        'Kept · 5 of 5',
      );
    });
  });

  group('notices of a custom and a one-time period', () {
    final en = labelsIn('en');
    const result = CheckNotice(on: true, minute: 20 * 60);
    const reminder = CheckNotice(on: true, offset: 2, minute: 18 * 60);

    test('the last day and days before, never a weekday', () {
      for (final shape in [twoWeeks, ninetyDays, threeMonths]) {
        expect(
          plain(
            en.resultValue(
              result,
              shape,
              weekStart: DateTime.monday,
              time: '20:00',
            ),
          ),
          'The last day · 20:00',
        );
        expect(
          plain(
            en.reminderValue(
              reminder,
              shape,
              weekStart: DateTime.monday,
              time: '18:00',
              canRemind: true,
            ),
          ),
          '2 days before · 18:00',
        );
        expect(en.resultWhen(1, shape), 'The day after');
      }
      expect(
        plain(
          en.resultValue(
            result,
            TargetPeriod.week,
            weekStart: DateTime.monday,
            time: '20:00',
          ),
        ),
        'Sunday · 20:00',
      );
      // Three days hold the reminder to at most 2 days before the end.
      expect(
        plain(
          en.reminderValue(
            const CheckNotice(on: true, offset: 9),
            threeDays,
            weekStart: DateTime.monday,
            time: '18:00',
            canRemind: true,
          ),
        ),
        '2 days before · 18:00',
      );
    });

    test('the read-back, shadowed, ended', () {
      String readBack(
        PeriodShape shape,
        CheckNotice reminder, {
        bool ended = false,
      }) => plain(
        en.noticeReadBack(
          result: result,
          reminder: reminder,
          period: shape,
          weekStart: DateTime.monday,
          canRemind: true,
          paused: false,
          held: false,
          waits: false,
          resultTime: '20:00',
          reminderTime: '20:00',
          ended: ended,
        ),
      );
      expect(
        readBack(twoWeeks, reminder),
        startsWith("The result arrives on the period's last day at 20:00."),
      );
      expect(readBack(ninetyDays, reminder), contains('2 days before the end'));
      expect(
        readBack(twoWeeks, const CheckNotice(on: true, minute: 20 * 60)),
        "The result arrives on the period's last day at 20:00. The reminder falls at the same time — only the result is sent.",
      );
      expect(
        readBack(ninetyDays, reminder, ended: true),
        'Nothing is sent — the check has ended.',
      );
      final templates = en.noticeReadBackTemplates(time: '20:00');
      for (final shape in [twoWeeks, ninetyDays]) {
        expect(
          widest(templates),
          greaterThanOrEqualTo(readBack(shape, reminder).length),
        );
      }
      expect(templates, contains('Nothing is sent — the check has ended.'));
    });
  });

  group("the editor's Period group and the length sheet", () {
    final en = labelsIn('en');

    ({String text, bool held}) readBack(CalendarCheck draft) =>
        en.periodReadBack(draft, today: today, weekStart: DateTime.monday);

    test('a calendar repeat, with and without an end', () {
      final weekly = CalendarCheck(
        id: 'w',
        rules: const [cardio5],
        createdAt: created,
      );
      expect(readBack(weekly), (
        text: 'Each week is kept or missed on its own.',
        held: false,
      ));
      final ending = weekly.copyWith(endDay: DateTime.utc(2027, 3, 10));
      expect(
        plain(readBack(ending).text),
        'Each week is kept or missed on its own. The last one ends on Mar 14, 2027.',
      );
    });

    test('a custom length: this period, the first period', () {
      expect(
        plain(readBack(everyTwoWeeks()).text),
        'This period: Nov 30 – Dec 13.',
      );
      final ahead = everyTwoWeeks(
        start: CheckStart.date,
        startDay: DateTime.utc(2026, 12, 7),
        endDay: DateTime.utc(2027, 3, 10),
      );
      expect(
        plain(readBack(ahead).text),
        'The first period: Dec 7 – 20. The last one ends on Mar 14, 2027.',
      );
    });

    test('a one-time check and what holds Save', () {
      expect(readBack(onceCheck()), (
        text: '90 days, judged as a whole.',
        held: false,
      ));
      final backwards = everyTwoWeeks(
        start: CheckStart.date,
        startDay: DateTime.utc(2026, 12, 7),
        endDay: DateTime.utc(2026, 12, 1),
      );
      expect(readBack(backwards), (
        text: 'The end is before the start.',
        held: true,
      ));
      final tooLong = onceCheck().copyWith(endDay: DateTime.utc(2037, 1, 1));
      expect(readBack(tooLong), (text: 'At most 10 years.', held: true));
    });

    test('a start "when it was made" is held by a last day before the period '
        'it was made in; the first event never is (FH, FK)', () {
      // Today is Thursday Dec 3: its week runs from Monday Nov 30.
      final made = CalendarCheck(
        id: 'm',
        rules: const [cardio5],
        start: CheckStart.created,
        createdAt: created,
      );
      ({String text, bool held}) madeOn(CalendarCheck draft) =>
          en.periodReadBack(
            draft,
            today: today,
            weekStart: DateTime.monday,
            madeOn: today,
          );
      expect(madeOn(made.copyWith(endDay: DateTime.utc(2026, 11, 20))), (
        text: 'The end is before the start.',
        held: true,
      ));
      expect(
        madeOn(made.copyWith(endDay: DateTime.utc(2026, 11, 30))).held,
        isFalse,
      );
      expect(
        readBack(made.copyWith(endDay: DateTime.utc(2026, 11, 20))).held,
        isFalse,
        reason: 'without the day it was made nothing is judged',
      );
      final first = madeOn(
        made.copyWith(
          start: CheckStart.firstEvent,
          endDay: DateTime.utc(2026, 11, 20),
        ),
      );
      expect(first.held, isFalse);
      expect(plain(first.text), contains('Ended'));
    });

    test('the last one agrees with the period it speaks of', () {
      final end = DateTime.utc(2027, 3, 10);
      final drafts = {
        for (final unit in TargetPeriod.values)
          unit.name: CalendarCheck(
            id: unit.name,
            period: unit,
            rules: const [cardio5],
            endDay: end,
            createdAt: created,
          ),
        'custom': everyTwoWeeks(endDay: end),
      };
      final expected = {
        'de': {
          'day': 'Der letzte endet am',
          'week': 'Die letzte endet am',
          'month': 'Der letzte endet am',
          'year': 'Das letzte endet am',
          'custom': 'Der letzte endet am',
        },
        'ro': {
          'day': 'Ultima se încheie pe',
          'week': 'Ultima se încheie pe',
          'month': 'Ultima se încheie pe',
          'year': 'Ultimul se încheie pe',
          'custom': 'Ultima se încheie pe',
        },
      };
      for (final MapEntry(key: locale, value: lasts) in expected.entries) {
        final labels = labelsIn(locale);
        for (final MapEntry(key: name, value: last) in lasts.entries) {
          final text = plain(
            labels
                .periodReadBack(
                  drafts[name]!,
                  today: today,
                  weekStart: DateTime.monday,
                )
                .text,
          );
          expect(text, contains(' $last '), reason: '$locale $name');
        }
      }
    });

    test('a draft that has already ended names no running period', () {
      final weekly = CalendarCheck(
        id: 'w',
        rules: const [cardio5],
        endDay: DateTime.utc(2026, 11, 18),
        createdAt: created,
      );
      // Its blocks run from Nov 30 both ways: the last is Nov 16 – 29.
      final custom = everyTwoWeeks(endDay: DateTime.utc(2026, 11, 20));
      final expected = {
        'en': [
          'Each week is kept or missed on its own. Ended Nov 22, 2026.',
          'Each period is kept or missed on its own. Ended Nov 29, 2026.',
        ],
        'de': [
          'Jede Woche wird für sich gewertet. Beendet am 22. Nov. 2026.',
          'Jeder Zeitraum wird für sich gewertet. Beendet am 29. Nov. 2026.',
        ],
        'ro': [
          'Fiecare săptămână se judecă separat. Încheiată pe 22 nov. 2026.',
          'Fiecare perioadă se judecă separat. Încheiată pe 29 nov. 2026.',
        ],
      };
      for (final MapEntry(key: locale, value: texts) in expected.entries) {
        final labels = labelsIn(locale);
        for (final (i, draft) in [weekly, custom].indexed) {
          final back = labels.periodReadBack(
            draft,
            today: today,
            weekStart: DateTime.monday,
          );
          expect(plain(back.text), texts[i], reason: locale);
          expect(back.held, isFalse);
        }
      }
      // A one-time draft keeps its own read-back once it is over.
      expect(
        en
            .periodReadBack(
              onceCheck(),
              today: DateTime.utc(2027, 6, 1),
              weekStart: DateTime.monday,
            )
            .text,
        '90 days, judged as a whole.',
      );
    });

    test('the length sheet reads its period or its last day', () {
      expect(
        plain(
          en.periodSpanReadBack(
            DateTime.utc(2026, 11, 30),
            DateTime.utc(2026, 12, 13),
            today: today,
          ),
        ),
        'This period: Nov 30 – Dec 13.',
      );
      expect(
        plain(
          en.periodSpanReadBack(
            DateTime.utc(2027, 1, 4),
            DateTime.utc(2027, 1, 17),
            today: today,
          ),
        ),
        'The first period: Jan 4 – 17, 2027.',
      );
      final until = en.untilDayReadBack(DateTime.utc(2027, 3, 14));
      expect(plain(until), 'Until Mar 14, 2027.');
      expect(until.indexOf(' ', 'Until '.length), -1);
      expect(
        plain(labelsIn('ro').untilDayReadBack(DateTime.utc(2027, 3, 14))),
        startsWith('Până la 14'),
      );
      expect(
        plain(
          labelsIn('de').periodSpanReadBack(
            DateTime.utc(2026, 11, 30),
            DateTime.utc(2026, 12, 13),
            today: today,
          ),
        ),
        // One full stop where the abbreviated month ends the sentence.
        'Dieser Zeitraum: 30. Nov. – 13. Dez.',
      );
      expect(
        plain(
          labelsIn('ro').periodSpanReadBack(
            DateTime.utc(2027, 1, 4),
            DateTime.utc(2027, 1, 17),
            today: today,
          ),
        ),
        'Prima perioadă: 4–17 ian. 2027.',
      );
    });

    test('every template list holds what its row can say', () {
      for (final locale in ['en', 'de', 'ro']) {
        final labels = labelsIn(locale);
        final repeats = labels.repeatsTemplates();
        for (final shape in [...TargetPeriod.values, ...shapes]) {
          expect(
            widest(repeats),
            greaterThanOrEqualTo(labels.repeatsValue(shape).length),
            reason: '$locale $shape',
          );
        }
        expect(
          widest(labels.untilTemplates(today)),
          greaterThanOrEqualTo(
            labels.untilValue(DateTime.utc(2027, 3, 14)).length,
          ),
        );
        final readBacks = labels.periodReadBackTemplates(today);
        for (final draft in [
          everyTwoWeeks(),
          everyTwoWeeks(
            start: CheckStart.date,
            startDay: DateTime.utc(2026, 12, 7),
            endDay: DateTime.utc(2027, 3, 10),
          ),
          everyTwoWeeks(
            start: CheckStart.date,
            startDay: DateTime.utc(2026, 12, 21),
            endDay: DateTime.utc(2028, 3, 10),
          ),
          onceCheck(),
          CalendarCheck(
            id: 'w',
            rules: const [cardio5],
            endDay: DateTime.utc(2027, 9, 28),
            createdAt: created,
          ),
          for (final unit in TargetPeriod.values)
            CalendarCheck(
              id: unit.name,
              period: unit,
              rules: const [cardio5],
              endDay: DateTime.utc(2027, 9, 28),
              createdAt: created,
            ),
          CalendarCheck(
            id: 'ended',
            rules: const [cardio5],
            endDay: DateTime.utc(2026, 9, 28),
            createdAt: created,
          ),
          everyTwoWeeks(endDay: DateTime.utc(2026, 9, 28)),
        ]) {
          final text = labels
              .periodReadBack(draft, today: today, weekStart: DateTime.monday)
              .text;
          expect(
            widest(readBacks),
            greaterThanOrEqualTo(text.length),
            reason: '$locale $text',
          );
        }
        final lengths = labels.lengthReadBackTemplates(today, lasts: false);
        final lasts = labels.lengthReadBackTemplates(today, lasts: true);
        expect(
          widest(lasts),
          greaterThanOrEqualTo(
            labels.untilDayReadBack(DateTime.utc(2027, 9, 28)).length,
          ),
        );
        expect(lasts, containsAll([labels.tooLong, labels.lengthEmpty]));
        expect(
          widest(lasts),
          greaterThanOrEqualTo(
            labels.untilTooLate(DateTime.utc(2036, 9, 28)).length,
          ),
        );
        expect(lasts, isNot(contains(lengths.first)));
        expect(
          widest(lasts),
          greaterThanOrEqualTo(labels.lengthMax(99, TargetPeriod.month).length),
        );
        expect(
          widest(lengths),
          greaterThanOrEqualTo(
            labels
                .periodSpanReadBack(
                  DateTime.utc(2026, 12, 28),
                  DateTime.utc(2027, 1, 10),
                  today: today,
                )
                .length,
          ),
        );
        expect(
          widest(lengths),
          greaterThanOrEqualTo(labels.lengthMax(99, TargetPeriod.month).length),
        );
        for (final shape in shapes) {
          final span = switch (shape.unit) {
            TargetPeriod.year => (
              DateTime.utc(2026),
              DateTime.utc(2027, 12, 31),
            ),
            TargetPeriod.month => (
              DateTime.utc(2026, 11),
              DateTime.utc(2027, 1, 31),
            ),
            _ => (
              DateTime.utc(2026, 9, 28),
              DateTime.utc(2026, 9, 28 + shape.leastDays - 1),
            ),
          };
          final label = labels.periodLabel(
            periodOf(everyTwoWeeks(), span.$1, span.$2),
            shape,
          );
          expect(
            widest(labels.periodLabelTemplates(shape, today)),
            greaterThanOrEqualTo(label.length),
            reason: '$locale $shape $label',
          );
          // A long run of the shape inside the five years a history reads.
          final run = switch (shape) {
            threeDays => 600,
            twoWeeks => 130,
            threeMonths => 20,
            twoYears => 3,
            _ => 1,
          };
          expect(
            widest(labels.streakTemplates(shape)),
            greaterThanOrEqualTo(labels.streakValue(run, run, shape).length),
          );
          expect(
            widest(labels.keptTemplates(shape)),
            greaterThanOrEqualTo(
              labels
                  .keptValue(
                    kept: run,
                    decided: run,
                    share: 1,
                    period: shape,
                    open: false,
                  )
                  .length,
            ),
          );
          final strip = labels.yearStripTemplates(shape);
          // The most periods of the shape one year can hold.
          final most = switch (shape) {
            threeDays => 123,
            twoWeeks => 27,
            threeMonths => 5,
            _ => 1,
          };
          final year = CheckHistoryYear(
            year: 2026,
            periods: const [],
            kept: most - most ~/ 2,
            missed: most ~/ 2,
            excused: 0,
          );
          expect(
            widest(strip.labels),
            greaterThanOrEqualTo(labels.yearStripLabel(year, shape).length),
          );
          expect(
            widest(strip.captions),
            greaterThanOrEqualTo(labels.yearStripCaption(year, shape).length),
          );
        }
      }
    });

    test('the templates of a calendar unit did not move', () {
      final en = labelsIn('en');
      expect(en.periodLabelTemplates(TargetPeriod.year, today), ['2026']);
      expect(en.periodLabelTemplates(TargetPeriod.month, today), hasLength(12));
      expect(CheckMetrics.everyMaxOf(TargetPeriod.day), 999);
      expect(plain(en.repeatsTemplates()[4]), 'Every 999 days');
    });
  });
}
