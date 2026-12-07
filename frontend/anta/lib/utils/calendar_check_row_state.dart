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
}

/// The state [summary]'s row wears in [form], or null where the row has no
/// one state: a timeframe before the check began, or a strip over a past
/// timeframe, whose caption and marks tell it. A block wins over a pause,
/// because a paused check that cannot be judged still needs the user.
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
  if (!summary.check.enabled) return CheckRowState.paused;
  final focus = summary.focus;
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
