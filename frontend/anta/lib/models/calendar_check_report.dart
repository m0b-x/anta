import 'package:equatable/equatable.dart';

import 'calendar_check.dart';

/// Where a rule stands over one period (`docs/calendar-checks-roadmap.md`
/// §4.6): [satisfied] / [unsatisfied] once the period has closed; in the
/// running one [secured] when nothing later can undo it, [lost] when nothing
/// can save it, else [open]. A period after today is [open] too.
enum CheckRuleState { satisfied, unsatisfied, secured, lost, open }

/// A period's verdict. The running period reads [kept] once it is secured
/// and [missed] once it is lost — counted so from that moment (L) — and
/// [open] until then; [CheckPeriodResult.running] tells it from a closed one.
enum CheckPeriodState { future, open, kept, missed, excused }

/// The hint of an open running period (L), judged over its rules still
/// open: what is planned — today's pending occurrences included — reaches
/// the target, or the pace says it is behind. On course wins.
enum CheckHint { none, onCourse, behind }

/// Why a check is not judged at all: a payload this build cannot read
/// (§4.2), a rule whose categories are all gone (Z), a stored pattern the
/// matcher cannot read (AI), a pattern spent for the session (AW) — kept
/// apart from [pattern] because nothing in it is wrong to fix: its texts
/// take too long.
enum CheckBlock { needsCategory, unreadable, pattern, slowPattern }

/// How a check counts in the band's summary of one timeframe (the pages
/// spec §2.2).
enum CheckTally { kept, missed, open }

/// One rule over one period.
class CheckRuleResult extends Equatable {
  final CheckRule rule;

  /// What the period's counted occurrences add up to; null is "no value"
  /// (J), which is never satisfied.
  final num? value;

  final num target;

  /// The same figure over the occurrences still ahead in the period —
  /// today's pending ones included, which the value leaves out (H); null
  /// for a measure the record's §4.4 plans nothing for.
  final num? planned;

  final CheckRuleState state;

  /// An open growing at-least rule under the goals' linear pace, once more
  /// than half of a period longer than a day has elapsed; read in the
  /// running period only.
  final bool behind;

  const CheckRuleResult({
    required this.rule,
    required this.value,
    required this.target,
    this.planned,
    required this.state,
    this.behind = false,
  });

  /// Whether [value] meets the rule, closed period or not.
  bool get satisfied => CheckRuleResult.meets(rule, value);

  /// The rule's comparison of [value] with its target, 1e-9 apart counting
  /// as equal; no value meets nothing (J) — which decides a closed period
  /// only: in the running one no value yet is [CheckRuleState.open].
  static bool meets(CheckRule rule, num? value) {
    if (value == null) return false;
    return rule.comparison == CheckComparison.atLeast
        ? value >= rule.target - tolerance
        : value <= rule.target + tolerance;
  }

  static const double tolerance = 1e-9;

  /// The meter's share for this rule alone: value ÷ target, clamped; an
  /// at-most rule alike, full at the limit.
  double get fraction {
    final v = value;
    if (v == null) return 0;
    if (target <= 0) return v >= target ? 1 : 0;
    return (v / target).clamp(0, 1).toDouble();
  }

  @override
  List<Object?> get props => [rule, value, target, planned, state, behind];
}

/// One period of a check, judged.
class CheckPeriodResult extends Equatable {
  /// Date-only UTC, inclusive.
  final DateTime start;
  final DateTime end;

  final CheckPeriodState state;

  /// Whether the period holds today.
  final bool running;

  /// Read on an open running period; [CheckHint.none] elsewhere.
  final CheckHint hint;

  /// One per rule of the check, in its order.
  final List<CheckRuleResult> rules;

  /// The meter's fill (the pages spec §2.4, form 1): one rule's own
  /// fraction; several, under `all` the satisfied share of the rules, under
  /// `any` the best rule's fraction.
  final double fraction;

  const CheckPeriodResult({
    required this.start,
    required this.end,
    required this.state,
    required this.running,
    this.hint = CheckHint.none,
    required this.rules,
    required this.fraction,
  });

  /// Kept or missed — a closed period, or a running one secured or lost.
  bool get decided =>
      state == CheckPeriodState.kept || state == CheckPeriodState.missed;

  @override
  List<Object?> get props => [
    start,
    end,
    state,
    running,
    hint,
    rules,
    fraction,
  ];
}

/// One month of a year strip drawn as shares (the pages spec §2.6, form 3):
/// a daily or weekly check's periods whose middle day the month holds.
class CheckMonthShare extends Equatable {
  /// 1..12.
  final int month;
  final int kept;

  /// Kept and missed, the running period once decided included.
  final int decided;

  /// The month holds today.
  final bool running;

  /// The month starts after today.
  final bool afterToday;

  /// The month is earlier than the one holding the middle day of the
  /// check's first period, so none of the check's periods falls in it.
  final bool beforeStart;

  /// The month starts after the check's last day (§11.3.3): periods past
  /// the last do not exist, as those before the first do not, so it draws
  /// nothing either.
  final bool afterEnd;

  const CheckMonthShare({
    required this.month,
    required this.kept,
    required this.decided,
    required this.running,
    required this.afterToday,
    required this.beforeStart,
    this.afterEnd = false,
  });

  /// kept ÷ decided, 0 with nothing decided.
  double get share => decided == 0 ? 0 : kept / decided;

  @override
  List<Object?> get props => [
    month,
    kept,
    decided,
    running,
    afterToday,
    beforeStart,
    afterEnd,
  ];
}

/// A check in one timeframe of the Checks page.
class CheckSummary extends Equatable {
  final CalendarCheck check;

  /// Set when the check is not judged; [periods] is then empty.
  final CheckBlock? block;

  /// The start of the check's first period (M), what "Counts from" names;
  /// null when [block] is set.
  final DateTime? since;

  /// The check's periods this timeframe lists, oldest first; none before
  /// [since], those after today as [CheckPeriodState.future].
  final List<CheckPeriodResult> periods;

  /// The period the caption speaks of: the running one when listed, else
  /// the last; null when nothing is listed.
  final CheckPeriodResult? focus;

  final int kept;
  final int missed;
  final int excused;

  /// The running period while undecided: 0 or 1.
  final int open;

  /// How the check counts in the band's summary; null when it does not —
  /// paused, blocked, or nothing listed but left-out periods.
  final CheckTally? tally;

  /// Kept periods in a row back from now (O), read while the timeframe
  /// holds today; 0 otherwise.
  final int streak;

  /// The twelve months of a year timeframe for a daily or weekly check;
  /// null elsewhere.
  final List<CheckMonthShare>? monthShares;

  /// The last day of the check's last period, or its last day itself when
  /// no period comes before it (FH); null for a check without an end.
  final DateTime? until;

  /// Whether today is after [until] (EW): the check keeps its history but
  /// is listed under Ended and counts in no band's line.
  final bool ended;

  const CheckSummary({
    required this.check,
    this.block,
    this.since,
    this.periods = const [],
    this.focus,
    this.kept = 0,
    this.missed = 0,
    this.excused = 0,
    this.open = 0,
    this.tally,
    this.streak = 0,
    this.monthShares,
    this.until,
    this.ended = false,
  });

  /// This summary carrying [streak]: the page lists before it reads the
  /// streaks (AX), so a streak arrives after the summary it belongs to.
  CheckSummary withStreak(int streak) => CheckSummary(
    check: check,
    block: block,
    since: since,
    periods: periods,
    focus: focus,
    kept: kept,
    missed: missed,
    excused: excused,
    open: open,
    tally: tally,
    streak: streak,
    monthShares: monthShares,
    until: until,
    ended: ended,
  );

  @override
  List<Object?> get props => [
    check,
    block,
    since,
    periods,
    focus,
    kept,
    missed,
    excused,
    open,
    tally,
    streak,
    monthShares,
    until,
    ended,
  ];
}

/// One calendar year of a check's periods: those whose middle day the year
/// holds, from the check's first period up to today's.
class CheckHistoryYear extends Equatable {
  final int year;

  /// Oldest first.
  final List<CheckPeriodResult> periods;

  final int kept;
  final int missed;
  final int excused;

  const CheckHistoryYear({
    required this.year,
    required this.periods,
    required this.kept,
    required this.missed,
    required this.excused,
  });

  @override
  List<Object?> get props => [year, periods, kept, missed, excused];
}

/// A check's history, read a calendar year at a time, newest first.
class CheckHistory extends Equatable {
  final CalendarCheck check;
  final CheckBlock? block;

  /// The start of the first period; null when [block] is set.
  final DateTime? since;

  /// Every year the history holds, newest first.
  final List<int> allYears;

  /// The years read so far, newest first.
  final List<CheckHistoryYear> years;

  /// Read back only until a missed period ends it.
  final int streak;

  /// Null until every year is read.
  final int? bestStreak;

  /// kept ÷ (kept + missed) over the closed periods and a decided running
  /// one; null until every year is read, or with nothing decided.
  final double? shareKept;

  /// The last day of the check's last period, or its last day itself when
  /// no period comes before it (FH); null for a check without an end.
  final DateTime? until;

  /// Whether today is after [until] (EW): the years run back from the last
  /// judged period, not from today's.
  final bool ended;

  const CheckHistory({
    required this.check,
    this.block,
    this.since,
    this.allYears = const [],
    this.years = const [],
    this.streak = 0,
    this.bestStreak,
    this.shareKept,
    this.until,
    this.ended = false,
  });

  bool get complete => years.length == allYears.length;

  @override
  List<Object?> get props => [
    check,
    block,
    since,
    allYears,
    years,
    streak,
    bestStreak,
    shareKept,
    until,
    ended,
  ];
}

/// One occurrence behind a rule's figure.
class CheckEvidenceRow extends Equatable {
  final DateTime day;
  final String eventId;
  final String title;

  /// What it added to the rule: 1 for a time, a day's first occurrence or a
  /// missed one; its minutes (hours for an hours rule); its ticked boxes;
  /// its text's value. Null where it adds nothing to the measure. For
  /// times, days, hours, minutes, missed, tasks and a number's total the
  /// rows that are not [planned] sum to the rule's value, and the planned
  /// ones to its planned figure where it has one; for an average, a highest, a lowest and
  /// the two "times" uses a row holds its own text's value, and the rows
  /// are not to be summed.
  final num? added;

  final bool missed;
  final bool planned;

  /// A happened occurrence of a number rule whose text gave no value.
  final bool noValue;

  const CheckEvidenceRow({
    required this.day,
    required this.eventId,
    required this.title,
    this.added,
    this.missed = false,
    this.planned = false,
    this.noValue = false,
  });

  @override
  List<Object?> get props => [
    day,
    eventId,
    title,
    added,
    missed,
    planned,
    noValue,
  ];
}

/// One rule's figure over a period and the occurrences behind it, in day
/// order.
class CheckRuleEvidence extends Equatable {
  final CheckRuleResult result;
  final List<CheckEvidenceRow> rows;

  const CheckRuleEvidence({required this.result, required this.rows});

  @override
  List<Object?> get props => [result, rows];
}

/// What one period of a check counted.
class CheckEvidence extends Equatable {
  final CheckPeriodResult period;
  final List<CheckRuleEvidence> rules;

  const CheckEvidence({required this.period, required this.rules});

  @override
  List<Object?> get props => [period, rules];
}

/// One row of a number rule's preview ("Found in your events").
class CheckPreviewRow extends Equatable {
  final DateTime day;
  final String eventId;
  final String title;
  final num value;

  const CheckPreviewRow({
    required this.day,
    required this.eventId,
    required this.title,
    required this.value,
  });

  @override
  List<Object?> get props => [day, eventId, title, value];
}

/// What the number sheet's preview answers (BA): its newest [rows], how
/// many occurrences gave a value — the "12 found" past the rows shown — and
/// how many texts the pattern ran out of budget on, which holds Done and
/// says so in place of the rows.
class CheckPreview extends Equatable {
  /// The newest happened occurrences that gave a value, newest first.
  final List<CheckPreviewRow> rows;

  /// Happened occurrences in the span that gave a value.
  final int found;

  /// Happened occurrences in the span whose text the pattern ran out on.
  final int ranOut;

  /// Happened occurrences in the span whose text was not empty, each one
  /// read — one of blanks and line breaks too, since the matcher ran over
  /// it and a short text forgives alike (AW): a read of none has not run
  /// the number at all, so it forgives no pattern (BU).
  final int textsRead;

  const CheckPreview({
    this.rows = const [],
    this.found = 0,
    this.ranOut = 0,
    this.textsRead = 0,
  });

  /// Nothing read: no number, or a number whose shape is refused.
  static const CheckPreview empty = CheckPreview();

  @override
  List<Object?> get props => [rows, found, ranOut, textsRead];
}
