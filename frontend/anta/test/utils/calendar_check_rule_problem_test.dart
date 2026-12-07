import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_check_metrics.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/utils/calendar_check_numbers.dart';
import 'package:anta/utils/calendar_check_rule_problem.dart';

/// What stops a rule from being kept (record BB): each problem alone, the
/// first of two that hold, and a healthy rule answering none — the one
/// derivation the rule sheet's read-back and the editor's rule rows read.
void main() {
  setUp(CheckNumberReader.resetForTesting);
  tearDown(CheckNumberReader.resetForTesting);

  /// The catalogue knows `cardio`; any other id is gone.
  bool gone(CheckRule rule) =>
      rule.categoryIds.isNotEmpty && !rule.categoryIds.contains('cardio');

  CheckRuleProblem? problemOf(
    CheckRule rule, {
    TargetPeriod period = TargetPeriod.week,
    bool targetEmpty = false,
  }) => checkRuleProblemOf(
    rule,
    period,
    needsCategory: gone,
    targetEmpty: targetEmpty,
  );

  CheckRule number(CheckNumber number, {num target = 5}) =>
      CheckRule(measure: CheckMeasure.number, target: target, number: number);

  CheckNumber pattern(String key) =>
      CheckNumber(mode: CheckNumberMode.pattern, key: key);

  const slow = CheckNumber(mode: CheckNumberMode.pattern, key: r'(\d).*x|(\d)');

  /// Spends [slow] for the session: it runs out on as many texts as the
  /// limit (AW).
  void spend() {
    final reader = CheckNumberReader.of(slow);
    for (var i = 0; i < CheckMetrics.patternRanOutLimit; i++) {
      reader.read('${'1' * 1000}$i');
    }
    expect(reader.problem, CheckPatternProblem.ranOut);
  }

  group('a healthy rule has none', () {
    test('of every measure and both comparisons', () {
      for (final measure in CheckMeasure.values) {
        for (final comparison in CheckComparison.values) {
          final rule = CheckRule(
            categoryIds: const {'cardio'},
            measure: measure,
            comparison: comparison,
            target: 5,
            number: measure == CheckMeasure.number
                ? const CheckNumber(key: 'minutes')
                : null,
          );
          expect(problemOf(rule), isNull, reason: '$measure $comparison');
        }
      }
    });
    test('every category, at most 0, a day at one day, a year at 366', () {
      expect(problemOf(const CheckRule()), isNull);
      expect(
        problemOf(
          const CheckRule(comparison: CheckComparison.atMost, target: 0),
        ),
        isNull,
      );
      expect(
        problemOf(
          const CheckRule(measure: CheckMeasure.days, target: 1),
          period: TargetPeriod.day,
        ),
        isNull,
      );
      expect(
        problemOf(
          const CheckRule(measure: CheckMeasure.days, target: 366),
          period: TargetPeriod.year,
        ),
        isNull,
      );
    });
  });

  group('each problem alone', () {
    test('every category gone', () {
      expect(
        problemOf(const CheckRule(categoryIds: {'gone'})),
        CheckRuleProblem.needsCategory,
      );
      expect(
        problemOf(const CheckRule(categoryIds: {'gone', 'cardio'})),
        isNull,
        reason: 'one live category is enough',
      );
    });
    test('the text number with none set', () {
      expect(
        problemOf(const CheckRule(measure: CheckMeasure.number)),
        CheckRuleProblem.numberMissing,
      );
    });
    test('a blank label', () {
      expect(
        problemOf(number(const CheckNumber(key: '  '))),
        CheckRuleProblem.labelEmpty,
      );
    });
    test('a pattern the guard refuses, in its own words', () {
      expect(problemOf(number(pattern(''))), CheckRuleProblem.patternEmpty);
      expect(
        problemOf(number(pattern('a' * (CheckMetrics.patternMaxLength + 1)))),
        CheckRuleProblem.patternTooLong,
      );
      expect(
        problemOf(number(pattern('(a{500}'))),
        CheckRuleProblem.patternInvalid,
      );
      expect(
        problemOf(number(pattern('a{101}'))),
        CheckRuleProblem.patternTooSlow,
      );
    });
    test('a pattern spent for the session, and forgiven', () {
      expect(problemOf(number(slow)), isNull);
      spend();
      expect(problemOf(number(slow)), CheckRuleProblem.patternRanOut);
      CheckNumberReader.of(slow).forgive();
      expect(problemOf(number(slow)), isNull);
    });
    test('the target empty', () {
      expect(
        problemOf(const CheckRule(), targetEmpty: true),
        CheckRuleProblem.targetEmpty,
      );
    });
    test('at least 0', () {
      expect(
        problemOf(const CheckRule(target: 0)),
        CheckRuleProblem.atLeastZero,
      );
    });
    test('days above each period\'s longest length', () {
      for (final (period, most) in [
        (TargetPeriod.day, 1),
        (TargetPeriod.week, 7),
        (TargetPeriod.month, 31),
        (TargetPeriod.year, 366),
      ]) {
        expect(checkPeriodMostDays(period), most);
        expect(
          problemOf(
            CheckRule(measure: CheckMeasure.days, target: most),
            period: period,
          ),
          isNull,
          reason: '$period at $most',
        );
        expect(
          problemOf(
            CheckRule(measure: CheckMeasure.days, target: most + 1),
            period: period,
          ),
          CheckRuleProblem.daysTooMany,
          reason: '$period above $most',
        );
      }
      expect(
        problemOf(const CheckRule(target: 10)),
        isNull,
        reason: 'only days are bounded by the period',
      );
    });
  });

  group('the first of two that hold', () {
    test('every category gone over the number missing', () {
      expect(
        problemOf(
          const CheckRule(categoryIds: {'gone'}, measure: CheckMeasure.number),
        ),
        CheckRuleProblem.needsCategory,
      );
    });
    test('every category gone over the target empty', () {
      expect(
        problemOf(const CheckRule(categoryIds: {'gone'}), targetEmpty: true),
        CheckRuleProblem.needsCategory,
      );
    });
    test('the number missing over the target empty', () {
      expect(
        problemOf(
          const CheckRule(measure: CheckMeasure.number, target: 0),
          targetEmpty: true,
        ),
        CheckRuleProblem.numberMissing,
      );
    });
    test('the number\'s problem over the target empty', () {
      expect(
        problemOf(number(pattern('(a{500}'), target: 0), targetEmpty: true),
        CheckRuleProblem.patternInvalid,
      );
    });
    test('a spent pattern over at least 0', () {
      spend();
      expect(
        problemOf(number(slow, target: 0)),
        CheckRuleProblem.patternRanOut,
      );
    });
    test('the target empty over at least 0', () {
      expect(
        problemOf(const CheckRule(target: 0), targetEmpty: true),
        CheckRuleProblem.targetEmpty,
      );
    });
    test('the target empty over days above the period', () {
      expect(
        problemOf(
          const CheckRule(measure: CheckMeasure.days, target: 10),
          targetEmpty: true,
        ),
        CheckRuleProblem.targetEmpty,
      );
    });
    test('a number\'s problem is read only under the text number', () {
      expect(
        problemOf(const CheckRule(target: 0, number: CheckNumber(key: ''))),
        CheckRuleProblem.atLeastZero,
      );
    });
  });
}
