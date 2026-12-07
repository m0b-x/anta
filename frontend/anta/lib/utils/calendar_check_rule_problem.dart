import '../constants/calendar_check_metrics.dart';
import '../constants/category_kinds.dart';
import '../models/calendar_check.dart';
import 'calendar_check_numbers.dart';

/// What stops a rule from being kept as it stands (record BB), in the order
/// of the rule sheet's rows: the first that holds is the one named, so the
/// rule sheet's read-back and the editor's rule row say the same thing.
enum CheckRuleProblem {
  /// Every category it names is gone (Z).
  needsCategory,

  /// It counts the text number and has none.
  numberMissing,

  /// Its number's label is blank — only from a backup or another build: the
  /// number sheet returns none.
  labelEmpty,
  patternEmpty,
  patternTooLong,
  patternInvalid,
  patternTooSlow,

  /// Its pattern ran out on too many texts this session (AW).
  patternRanOut,

  /// The target field holds no number; only while it is being typed.
  targetEmpty,

  /// "At least 0" is kept by every period.
  atLeastZero,

  /// More days than the period can hold.
  daysTooMany,
}

/// The days of a leap year, the longest a yearly check's period runs.
const int _leapYearDays = 366;

/// The most days [period] can hold — a 31-day month, a leap year — the
/// ceiling of a `days` target.
int checkPeriodMostDays(TargetPeriod period) => switch (period) {
  TargetPeriod.day => 1,
  TargetPeriod.week => DateTime.daysPerWeek,
  TargetPeriod.month => CheckMetrics.monthDaySlots,
  TargetPeriod.year => _leapYearDays,
};

/// The first problem of [rule] judged per [period], or null for a rule that
/// can be kept. [needsCategory] is the catalogue's answer for "every
/// category gone" (`CheckLabels.needsCategory`); [targetEmpty] is the rule
/// sheet's own, while its field holds no number — a stored rule always has
/// a target.
CheckRuleProblem? checkRuleProblemOf(
  CheckRule rule,
  TargetPeriod period, {
  required bool Function(CheckRule rule) needsCategory,
  bool targetEmpty = false,
}) {
  if (needsCategory(rule)) return CheckRuleProblem.needsCategory;
  if (rule.measure == CheckMeasure.number) {
    final number = rule.number;
    if (number == null) return CheckRuleProblem.numberMissing;
    final problem = _numberProblem(number);
    if (problem != null) return problem;
  }
  if (targetEmpty) return CheckRuleProblem.targetEmpty;
  if (rule.comparison == CheckComparison.atLeast && rule.target <= 0) {
    return CheckRuleProblem.atLeastZero;
  }
  if (rule.measure == CheckMeasure.days &&
      rule.target > checkPeriodMostDays(period)) {
    return CheckRuleProblem.daysTooMany;
  }
  return null;
}

CheckRuleProblem? _numberProblem(CheckNumber number) =>
    switch (CheckNumberReader.of(number).problem) {
      null => null,
      CheckPatternProblem.empty =>
        number.mode == CheckNumberMode.label
            ? CheckRuleProblem.labelEmpty
            : CheckRuleProblem.patternEmpty,
      CheckPatternProblem.tooLong => CheckRuleProblem.patternTooLong,
      CheckPatternProblem.invalid => CheckRuleProblem.patternInvalid,
      CheckPatternProblem.tooSlow => CheckRuleProblem.patternTooSlow,
      CheckPatternProblem.ranOut => CheckRuleProblem.patternRanOut,
    };
