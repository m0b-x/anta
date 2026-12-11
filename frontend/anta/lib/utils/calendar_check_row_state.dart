import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import 'calendar_check_periods.dart';

/// What a check's row on the Checks page says about it at a glance (the
/// pages spec §2.4, §5): the word `CheckLabels` writes, the glyph the row
/// draws and the state its spoken label opens on, all read from one value.
enum CheckRowState {
  kept,
  missed,
  open,
  onCourse,
  behind,
  notCounted,
  paused,
  needsCategory,
  badPattern,
  slowPattern,
  newerVersion,

  /// A check that has ended, over a timeframe that holds none of its
  /// periods (EW): the row says the day it ended on a bare track.
  ended,
}

/// The state [summary]'s row wears in [form], or null where the row has no
/// one state: a timeframe before the check began, or a strip over a past
/// timeframe, whose caption and marks tell it. A block wins over a pause,
/// because a paused check that cannot be judged still needs the user.
///
/// A check that has ended is [CheckRowState.ended] over a timeframe that
/// lists none of its periods, whether paused or not (FB) — a one-time one
/// its judged period's verdict instead, which it keeps saying (FE). Over a
/// timeframe that holds its periods it wears what its shape's row wears
/// there, as the caption words it.
CheckRowState? checkRowStateOf(CheckSummary summary, CheckRowForm form) {
  switch (summary.block) {
    case CheckBlock.needsCategory:
      return CheckRowState.needsCategory;
    case CheckBlock.pattern:
      return CheckRowState.badPattern;
    case CheckBlock.slowPattern:
      return CheckRowState.slowPattern;
    case CheckBlock.unreadable:
      return CheckRowState.newerVersion;
    case null:
      break;
  }
  final focus = summary.focus;
  if (summary.ended && summary.periods.isEmpty) {
    return summary.check.once && focus != null
        ? checkPeriodRowState(focus)
        : CheckRowState.ended;
  }
  if (!summary.check.enabled) return CheckRowState.paused;
  if (summary.periods.isEmpty || focus == null) return null;
  if (form != CheckRowForm.onePeriod && !focus.running) return null;
  return checkPeriodRowState(focus);
}

/// The state one judged [period] reads as: a running period secured or lost
/// is already kept or missed (L); an undecided one wears its hint.
CheckRowState checkPeriodRowState(CheckPeriodResult period) =>
    switch (period.state) {
      CheckPeriodState.kept => CheckRowState.kept,
      CheckPeriodState.missed => CheckRowState.missed,
      CheckPeriodState.excused => CheckRowState.notCounted,
      CheckPeriodState.open || CheckPeriodState.future => switch (period.hint) {
        CheckHint.onCourse => CheckRowState.onCourse,
        CheckHint.behind => CheckRowState.behind,
        CheckHint.none => CheckRowState.open,
      },
    };

/// The state one [rule] wears over [period] — a rule row's glyph and word on
/// a check's page: kept or missed once its period has closed or it is
/// secured or lost; not counted in a period left out; an open rule of the
/// running period wears its own hint by the evaluator's test for one rule —
/// on course when what is planned reaches an at-least target (which wins),
/// behind on the goals' pace.
CheckRowState checkRuleRowState(
  CheckRuleResult rule,
  CheckPeriodResult period,
) {
  if (period.state == CheckPeriodState.excused) return CheckRowState.notCounted;
  switch (rule.state) {
    case CheckRuleState.satisfied || CheckRuleState.secured:
      return CheckRowState.kept;
    case CheckRuleState.unsatisfied || CheckRuleState.lost:
      return CheckRowState.missed;
    case CheckRuleState.open:
      break;
  }
  if (!period.running) return CheckRowState.open;
  final planned = rule.planned;
  if (rule.rule.comparison == CheckComparison.atLeast &&
      planned != null &&
      (rule.value ?? 0) + planned >= rule.target - CheckRuleResult.tolerance) {
    return CheckRowState.onCourse;
  }
  return rule.behind ? CheckRowState.behind : CheckRowState.open;
}
