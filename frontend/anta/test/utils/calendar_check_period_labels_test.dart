import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

import 'package:anta/constants/category_kinds.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_check_report.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/report_labels.dart';

/// The labels with their no-break spaces made plain, so an expectation
/// reads as the line does.
String plain(String text) => text.replaceAll(' ', ' ');

CheckLabels labelsIn(String locale) =>
    CheckLabels(lookupAppLocalizations(Locale(locale)), categories: const []);

/// A Monday.
final monday = DateTime.utc(2026, 12, 7);

CheckEvidenceRow row({
  num? added,
  bool missed = false,
  bool planned = false,
  bool noValue = false,
}) => CheckEvidenceRow(
  day: monday,
  eventId: 'e1',
  title: 'Run',
  added: added,
  missed: missed,
  planned: planned,
  noValue: noValue,
);

const times = CheckRule(target: 5);
const days = CheckRule(measure: CheckMeasure.days, target: 3);
const minutes = CheckRule(measure: CheckMeasure.minutes, target: 150);
const hours = CheckRule(measure: CheckMeasure.hours, target: 5);
const missedRule = CheckRule(
  measure: CheckMeasure.missed,
  comparison: CheckComparison.atMost,
  target: 1,
);
const tasks = CheckRule(measure: CheckMeasure.tasks, target: 10);
CheckRule number(CheckNumberUse use, {num target = 30}) => CheckRule(
  measure: CheckMeasure.number,
  target: target,
  number: CheckNumber(key: 'km', use: use),
);

CheckPeriodResult periodOf(DateTime start, DateTime end) => CheckPeriodResult(
  start: start,
  end: end,
  state: CheckPeriodState.kept,
  running: false,
  rules: const [],
  fraction: 1,
);

/// The period sheet's words (`docs/calendar-checks-specs/pages.md` §4,
/// §7.2): its title per kind, an event row's caption in every form the
/// evidence can take, its spoken label and the templates its height is
/// measured on — in English, German and Romanian.
void main() {
  setUpAll(initializeDateFormatting);

  group('the title', () {
    test('a day, a week, a month and a year (en)', () {
      final labels = labelsIn('en');
      expect(
        labels.periodTitle(
          periodOf(monday, monday),
          TargetPeriod.day,
          today: monday,
        ),
        'Monday, December 7',
      );
      final sunday = DateTime.utc(2026, 12, 13);
      expect(
        labels.periodTitle(
          periodOf(monday, sunday),
          TargetPeriod.week,
          today: monday,
        ),
        ReportLabels(labels.l10n).weekSpan(monday, sunday),
      );
      expect(
        labels.periodTitle(
          periodOf(DateTime.utc(2026, 12), DateTime.utc(2026, 12, 31)),
          TargetPeriod.month,
          today: monday,
        ),
        'December 2026',
      );
      expect(
        labels.periodTitle(
          periodOf(DateTime.utc(2026), DateTime.utc(2026, 12, 31)),
          TargetPeriod.year,
          today: monday,
        ),
        '2026',
      );
    });

    test('a day and a month in German and Romanian', () {
      for (final locale in ['de', 'ro']) {
        final labels = labelsIn(locale);
        expect(
          labels.periodTitle(
            periodOf(monday, monday),
            TargetPeriod.day,
            today: monday,
          ),
          DateFormat.MMMMEEEEd(locale).format(monday),
        );
        expect(
          labels.periodTitle(
            periodOf(DateTime.utc(2026, 12), DateTime.utc(2026, 12, 31)),
            TargetPeriod.month,
            today: monday,
          ),
          DateFormat.yMMMM(locale).format(DateTime.utc(2026, 12)),
        );
      }
    });

    group('a day or a week outside today\'s year names its year', () {
      final nextYear = DateTime.utc(2027, 3, 1);

      test('a day', () {
        expect(
          labelsIn('en').periodTitle(
            periodOf(monday, monday),
            TargetPeriod.day,
            today: nextYear,
          ),
          'Monday, December 7, 2026',
        );
        for (final locale in ['de', 'ro']) {
          expect(
            labelsIn(locale).periodTitle(
              periodOf(monday, monday),
              TargetPeriod.day,
              today: nextYear,
            ),
            DateFormat.yMMMMEEEEd(locale).format(monday),
            reason: locale,
          );
        }
      });

      test('a week inside one year: its span, then the year', () {
        final sunday = DateTime.utc(2026, 12, 13);
        final cases = {
          'en': 'Dec 7 – 13, 2026',
          'de': '7.–13. Dez. 2026',
          'ro': '7–13 dec. 2026',
        };
        for (final MapEntry(key: locale, value: title) in cases.entries) {
          expect(
            plain(
              labelsIn(locale).periodTitle(
                periodOf(monday, sunday),
                TargetPeriod.week,
                today: nextYear,
              ),
            ),
            title,
            reason: locale,
          );
        }
      });

      test('a week across New Year\'s Eve dates both its ends, whichever '
          'year its middle day lists it under', () {
        final labels = labelsIn('en');
        // Thursday 31 December 2026 is its middle day: a 2026 week.
        final cross = periodOf(
          DateTime.utc(2026, 12, 28),
          DateTime.utc(2027, 1, 3),
        );
        expect(
          plain(labels.periodTitle(cross, TargetPeriod.week, today: nextYear)),
          'Dec 28, 2026 – Jan 3, 2027',
        );
        expect(
          plain(labels.periodTitle(cross, TargetPeriod.week, today: monday)),
          'Dec 28, 2026 – Jan 3, 2027',
        );
        // Friday 1 January 2027 is this one's: a 2027 week, dated as well.
        final later = periodOf(
          DateTime.utc(2026, 12, 29),
          DateTime.utc(2027, 1, 4),
        );
        expect(
          plain(labels.periodTitle(later, TargetPeriod.week, today: nextYear)),
          'Dec 29, 2026 – Jan 4, 2027',
        );
      });

      test('the running week across New Year dates both its ends too', () {
        final labels = labelsIn('en');
        final start = DateTime.utc(2026, 12, 29);
        final end = DateTime.utc(2027, 1, 4);
        final running = CheckPeriodResult(
          start: start,
          end: end,
          state: CheckPeriodState.open,
          running: true,
          rules: const [],
          fraction: 0,
        );
        expect(
          plain(
            labels.periodTitle(
              running,
              TargetPeriod.week,
              today: DateTime.utc(2026, 12, 30),
            ),
          ),
          'Dec 29, 2026 – Jan 4, 2027',
        );
      });
    });

    group('a week is bare only when both its ends are in today\'s year '
        '(EB)', () {
      // Monday-start weeks; today is in 2026 unless a case says otherwise.
      final inside = periodOf(monday, DateTime.utc(2026, 12, 13));
      final lastYear = periodOf(
        DateTime.utc(2025, 12, 8),
        DateTime.utc(2025, 12, 14),
      );
      final lastNewYear = periodOf(
        DateTime.utc(2025, 12, 29),
        DateTime.utc(2026, 1, 4),
      );
      final nextNewYear = periodOf(
        DateTime.utc(2026, 12, 28),
        DateTime.utc(2027, 1, 3),
      );
      final running = CheckPeriodResult(
        start: DateTime.utc(2026, 12, 28),
        end: DateTime.utc(2027, 1, 3),
        state: CheckPeriodState.open,
        running: true,
        rules: const [],
        fraction: 0,
      );
      final cases =
          <(String, CheckPeriodResult, DateTime, Map<String, String>)>[
            (
              'wholly inside today\'s year: bare',
              inside,
              monday,
              {'en': 'Dec 7 – 13', 'de': '7.–13. Dez.', 'ro': '7–13 dec.'},
            ),
            (
              'wholly inside last year: its year once',
              lastYear,
              monday,
              {
                'en': 'Dec 8 – 14, 2025',
                'de': '8.–14. Dez. 2025',
                'ro': '8–14 dec. 2025',
              },
            ),
            (
              'across the last New Year, seen from January',
              lastNewYear,
              DateTime.utc(2026, 1, 20),
              {
                'en': 'Dec 29, 2025 – Jan 4, 2026',
                'de': '29. Dez. 2025 – 4. Jan. 2026',
                'ro': '29 dec. 2025 – 4 ian. 2026',
              },
            ),
            (
              'across the last New Year, seen from the December before',
              lastNewYear,
              DateTime.utc(2025, 12, 10),
              {
                'en': 'Dec 29, 2025 – Jan 4, 2026',
                'de': '29. Dez. 2025 – 4. Jan. 2026',
                'ro': '29 dec. 2025 – 4 ian. 2026',
              },
            ),
            (
              'across the next New Year, closed and to come',
              nextNewYear,
              monday,
              {
                'en': 'Dec 28, 2026 – Jan 3, 2027',
                'de': '28. Dez. 2026 – 3. Jan. 2027',
                'ro': '28 dec. 2026 – 3 ian. 2027',
              },
            ),
            (
              'across the next New Year, running',
              running,
              DateTime.utc(2026, 12, 30),
              {
                'en': 'Dec 28, 2026 – Jan 3, 2027',
                'de': '28. Dez. 2026 – 3. Jan. 2027',
                'ro': '28 dec. 2026 – 3 ian. 2027',
              },
            ),
          ];
      for (final (name, period, today, titles) in cases) {
        test(name, () {
          for (final MapEntry(key: locale, value: title) in titles.entries) {
            expect(
              plain(
                labelsIn(
                  locale,
                ).periodTitle(period, TargetPeriod.week, today: today),
              ),
              title,
              reason: locale,
            );
          }
        });
      }
    });
  });

  group('a sample\'s caption and spoken label (en)', () {
    final labels = labelsIn('en');
    const day = 'Mon, Dec 7';
    final cases = <(String, CheckRule, CheckEvidenceRow, String, String)>[
      ('a time', times, row(added: 1), '$day · +1', 'added 1'),
      ('a day', days, row(added: 1), '$day · +1', 'added 1'),
      ('a day already counted', days, row(added: 0), day, ''),
      (
        'minutes',
        minutes,
        row(added: 35),
        '$day · +35 min',
        'added 35 minutes',
      ),
      ('hours', hours, row(added: 1.5), '$day · +1.5 h', 'added 1.5 hours'),
      ('a whole hour', hours, row(added: 1), '$day · +1 h', 'added 1 hour'),
      (
        'ticked tasks',
        tasks,
        row(added: 3),
        '$day · +3 ticked',
        'added 3 ticked',
      ),
      (
        'a summed number',
        number(CheckNumberUse.total),
        row(added: 35),
        '$day · +35',
        'added 35',
      ),
      (
        'a summed found 0',
        number(CheckNumberUse.total),
        row(added: 0),
        '$day · +0',
        'added 0',
      ),
      (
        'an average\'s value, bare',
        number(CheckNumberUse.average),
        row(added: 35),
        '$day · 35',
        '35',
      ),
      (
        'a "times" use\'s value, bare and never rounded',
        number(CheckNumberUse.timesAtLeast),
        row(added: 72.5),
        '$day · 72.5',
        '72.5',
      ),
      (
        'missed, under the missed measure',
        missedRule,
        row(added: 1, missed: true),
        '$day · +1 missed',
        'missed, added 1',
      ),
      (
        'missed, under another measure',
        times,
        row(missed: true),
        '$day · missed',
        'missed',
      ),
      (
        'planned, adding',
        times,
        row(added: 1, planned: true),
        '$day · planned · +1',
        'planned, added 1',
      ),
      (
        'planned, adding nothing',
        number(CheckNumberUse.average),
        row(planned: true),
        '$day · planned',
        'planned',
      ),
      (
        'no number found',
        number(CheckNumberUse.total),
        row(noValue: true),
        '$day · no number found',
        'no number found',
      ),
    ];
    for (final (what, rule, sample, caption, facts) in cases) {
      test(what, () {
        expect(plain(labels.sampleCaption(rule, sample)), caption);
        expect(
          plain(labels.sampleSpoken(rule, sample)),
          ['Run', day, if (facts.isNotEmpty) facts].join(', '),
        );
      });
    }
  });

  group('German and Romanian', () {
    test('the words of each form', () {
      final cases = <(String, CheckRule, CheckEvidenceRow, String)>[
        ('de', missedRule, row(added: 1, missed: true), '+1 verfehlt'),
        ('de', times, row(missed: true), 'verfehlt'),
        ('de', times, row(added: 1, planned: true), 'geplant · +1'),
        ('de', tasks, row(added: 3), '+3 abgehakt'),
        ('de', minutes, row(added: 35), '+35 Min.'),
        ('de', hours, row(added: 1.5), '+1,5 Std.'),
        (
          'de',
          number(CheckNumberUse.total),
          row(noValue: true),
          'keine Zahl gefunden',
        ),
        ('ro', missedRule, row(added: 1, missed: true), '+1 ratat'),
        ('ro', times, row(missed: true), 'ratat'),
        ('ro', times, row(added: 1, planned: true), 'planificat · +1'),
        ('ro', tasks, row(added: 1), '+1 bifată'),
        ('ro', tasks, row(added: 3), '+3 bifate'),
        ('ro', tasks, row(added: 20), '+20 de bifate'),
        (
          'ro',
          number(CheckNumberUse.total),
          row(noValue: true),
          'niciun număr găsit',
        ),
      ];
      for (final (locale, rule, sample, facts) in cases) {
        final day = DateFormat.MMMEd(locale).format(monday);
        expect(
          plain(labelsIn(locale).sampleCaption(rule, sample)),
          plain('$day · $facts'),
          reason: '$locale $facts',
        );
      }
    });

    test('spoken, the units said', () {
      final de = labelsIn('de');
      final deDay = DateFormat.MMMEd('de').format(monday);
      expect(
        plain(de.sampleSpoken(minutes, row(added: 35))),
        'Run, $deDay, zählt 35 Minuten',
      );
      final ro = labelsIn('ro');
      final roDay = DateFormat.MMMEd('ro').format(monday);
      expect(
        plain(ro.sampleSpoken(hours, row(added: 20))),
        'Run, $roDay, a adăugat 20 de ore',
      );
      expect(
        plain(ro.sampleSpoken(times, row(added: 1, planned: true))),
        'Run, $roDay, planificat, a adăugat 1',
      );
    });
  });

  group('a closed period\'s rule row says its count first (en)', () {
    final labels = labelsIn('en');
    final sunday = DateTime.utc(2026, 12, 13);
    final forms = [
      (CheckRuleState.satisfied, CheckPeriodState.kept, 5, '5 of 5', 'Kept'),
      (
        CheckRuleState.unsatisfied,
        CheckPeriodState.missed,
        1,
        '1 of 5',
        'Missed',
      ),
      (
        CheckRuleState.unsatisfied,
        CheckPeriodState.excused,
        2,
        '2 of 5',
        'Not counted',
      ),
    ];
    for (final (ruleState, periodState, value, count, word) in forms) {
      test(word, () {
        final result = CheckRuleResult(
          rule: times,
          value: value,
          target: 5,
          state: ruleState,
        );
        final period = CheckPeriodResult(
          start: monday,
          end: sunday,
          state: periodState,
          running: false,
          rules: [result],
          fraction: 1,
        );
        expect(
          plain(
            labels.ruleResultCaption(
              result,
              period,
              TargetPeriod.week,
              today: sunday,
            ),
          ),
          '$count · $word',
        );
        // The spoken form keeps its order: the count, then the state.
        expect(
          plain(
            labels.ruleResultSpoken(
              result,
              period,
              TargetPeriod.week,
              today: sunday,
            ),
          ),
          '${plain(labels.sentence(times))}: $count times, $word',
        );
        expect(
          labels
              .ruleResultTemplates(
                times,
                TargetPeriod.week,
                today: sunday,
                running: false,
              )
              .map(plain),
          contains('88 of 5 · $word'),
        );
      });
    }
  });

  group('the templates', () {
    final labels = labelsIn('en');
    final today = DateTime.utc(2026, 12, 3);
    String widestDay() =>
        labels.sampleCaptionTemplates(times, today).map(plain).first;

    test('the widest day alone, then each form the rule can show, the '
        'figures in 8s', () {
      final day = widestDay();
      expect(day, matches(RegExp(r'^\w{3}, \w{3} \d{2}$')));
      expect(labels.sampleCaptionTemplates(times, today).map(plain), [
        day,
        '$day · missed',
        '$day · planned',
        '$day · +8',
        '$day · planned · +8',
      ]);
      expect(
        labels.sampleCaptionTemplates(minutes, today).map(plain),
        contains('$day · planned · +8888 min'),
      );
      expect(
        labels.sampleCaptionTemplates(tasks, today).map(plain),
        contains('$day · +88 ticked'),
      );
      expect(
        labels
            .sampleCaptionTemplates(number(CheckNumberUse.total), today)
            .map(plain),
        containsAll(['$day · +888.88', '$day · no number found']),
      );
      expect(
        labels
            .sampleCaptionTemplates(number(CheckNumberUse.average), today)
            .map(plain),
        contains('$day · 888.88'),
      );
    });

    test('the missed measure shows "+1 missed" and adds nothing else', () {
      final day = widestDay();
      expect(labels.sampleCaptionTemplates(missedRule, today).map(plain), [
        day,
        '$day · +1 missed',
        '$day · planned',
      ]);
    });

    test('every caption a rule shows is one of its templates\' forms, no '
        'wider in characters', () {
      final rules = [
        times,
        days,
        minutes,
        hours,
        missedRule,
        tasks,
        number(CheckNumberUse.total),
        number(CheckNumberUse.highest),
      ];
      for (final locale in ['en', 'de', 'ro']) {
        final labels = labelsIn(locale);
        for (final rule in rules) {
          final longest = labels
              .sampleCaptionTemplates(rule, today)
              .map((t) => t.length)
              .reduce((a, b) => a > b ? a : b);
          // The rows the evaluator writes: under the missed measure only a
          // missed occurrence adds, and a planned one adds nothing.
          final missedMeasure = rule.measure == CheckMeasure.missed;
          for (final sample in [
            row(missed: true),
            if (missedMeasure) ...[
              row(added: 1, missed: true),
              row(planned: true),
            ] else ...[
              row(added: 1),
              row(added: 1, planned: true),
            ],
          ]) {
            expect(
              labels.sampleCaption(rule, sample).length,
              lessThanOrEqualTo(longest),
              reason: '$locale ${rule.measure}',
            );
          }
        }
      }
    });
  });
}
