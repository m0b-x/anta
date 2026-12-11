import 'package:equatable/equatable.dart';

import '../../constants/category_kinds.dart';
import '../../models/calendar_appearance.dart';
import '../../models/calendar_check.dart';
import '../../models/calendar_check_report.dart';
import '../../utils/calendar_check_periods.dart';

sealed class CheckDetailState extends Equatable {
  const CheckDetailState();

  @override
  List<Object?> get props => [];
}

/// Before the first read lands: the list's bloc does not know today yet,
/// the calendar has not loaded, or the read is still running. [check] is
/// the store's, when it has it, so the bar names it at once.
final class CheckDetailLoading extends CheckDetailState {
  final CalendarCheck? check;

  const CheckDetailLoading({this.check});

  @override
  List<Object?> get props => [check];
}

/// The store holds no check of this id — never did, or it was deleted here
/// or elsewhere while the page was open. The page pops on it; nothing
/// follows it.
final class CheckDetailGone extends CheckDetailState {
  const CheckDetailGone();
}

/// One check read through time (`docs/calendar-checks-roadmap.md` §4.9,
/// the pages spec §3): the running period, the history so far and one year
/// of its periods.
final class CheckDetailShown extends CheckDetailState {
  /// The store's newest: a rename or a pause reaches the bar at once and
  /// reads nothing, since neither changes how a period is judged.
  final CalendarCheck check;

  /// What the drawn figures were judged per: the period of the check the
  /// drawn read was made for, where [check] is the store's newest. Between
  /// an edit that changes the period and the read under the new one the two
  /// differ, and everything drawn per period — the running period's name,
  /// the rules' "by …", So far's units, the year's slots and labels, the
  /// period sheet — follows this one, or the old figures would be drawn in
  /// the new period's words and shapes. A shape, not a unit: an edit from
  /// every week to every 2 weeks, or to one timeframe, changes it too.
  final PeriodShape kind;

  /// The check the drawn read judged: a custom length's periods are counted
  /// from its stored day (EU), so the year's slots are placed by this one,
  /// never by [check], which may be a newer copy with another day. Null on a
  /// state built without one, which reads [check].
  final CalendarCheck? judged;

  /// The last day of the check's last period, or its last day itself when
  /// it has no period (FH); null for a check without an end.
  final DateTime? until;

  /// Today is after [until] (EW): the check keeps its history, judges no
  /// running period, and its year nav ends on its last period's year.
  final bool ended;

  /// The day the list is on, date-only UTC: the running period holds it.
  /// On a state marked [reading], or put back after a read that threw,
  /// [now] and the history may still be judged as of an earlier day.
  final DateTime today;

  /// The list's: its week start placed every period.
  final CalendarAppearance appearance;

  /// Whether a tap clicks: the list's.
  final bool hapticFeedback;

  /// The category catalogue's revision the list read under. A rename moves
  /// it and nothing else shown, so without it the renamed state would equal
  /// the old one, emit would drop it and the rule rows would keep the old
  /// name.
  final int categoriesRevision;

  /// Why the check is not judged (Z, AC, AW); then [now] is null and no
  /// year is read.
  final CheckBlock? block;

  /// The running period, rule by rule; null when blocked or when today is
  /// before the check's first period.
  final CheckPeriodResult? now;

  /// The start of the check's first period; null when blocked.
  final DateTime? since;

  /// The run of kept periods back from now (O).
  final int streak;

  /// The longest run and kept ÷ decided over every year, with the two
  /// counts the share is written from ("31 of 40 weeks"). They are the last
  /// whole read's under the check's rules: a re-read keeps them until it is
  /// whole itself, so a page's figures never blink out on an edit or a new
  /// day. All four are null before the first whole read, from the moment
  /// the rules change until the read under the new ones is whole (they
  /// would be another rule's figures), and on a blocked check, which has
  /// none; [shareKept] is also null when nothing was decided.
  final int? bestStreak;
  final double? shareKept;
  final int? kept;
  final int? decided;

  /// Every year of this read is read; the figures beside it are this
  /// read's. While false, they are the last whole read's, if any.
  final bool complete;

  /// Every year the history holds, newest first: from the running year back
  /// to the year of the check's first period. Empty when blocked or when the
  /// first period is still to come. While [reading] after the day moved
  /// into a new year, it does not hold that year yet.
  final List<int> allYears;

  /// The year the nav is on; null with no nav — a period at least a year
  /// long, a one-time check, a blocked one, or a history with no year yet. While [reading] it is the year
  /// asked, which [allYears] may not hold yet.
  final int? yearShown;

  /// The periods drawn, oldest first (the page reverses): [yearShown]'s once
  /// it has landed, the year drawn before it while [reading]. A yearly
  /// check's is every year read so far, one period each, under the running
  /// year's number, so the page draws one shape for every check; a longer
  /// period's and a one-time check's are read alike.
  final CheckHistoryYear? year;

  /// What is drawn is not yet what was asked — a year stepped to that is
  /// not read yet, or a change whose read has not landed: the page dims
  /// and, past a delay, says so. Such a state is the last one drawn whole
  /// under the newest [check], the list's [today] and the year asked; its
  /// other fields, [complete] included, are that drawn read's.
  final bool reading;

  /// What the period the sheet stands on counted, rule by rule and event by
  /// event: null with no sheet open, until its first read lands, and where
  /// the check can no longer be judged on that period. Read with the read
  /// this state shows, so a state that only marks [reading] keeps it (BW).
  final CheckEvidence? evidence;

  /// The start of the period [evidence] was asked for, once it has been
  /// answered: with [evidence] null, the answer was nothing — no period
  /// there, or a read that threw — and the sheet closes rather than wait.
  /// Null with no sheet open and before the first answer; kept and cleared
  /// with [evidence].
  final DateTime? evidenceFor;

  const CheckDetailShown({
    required this.check,
    required this.kind,
    this.judged,
    this.until,
    this.ended = false,
    required this.today,
    required this.appearance,
    required this.hapticFeedback,
    required this.categoriesRevision,
    this.block,
    this.now,
    this.since,
    this.streak = 0,
    this.bestStreak,
    this.shareKept,
    this.kept,
    this.decided,
    this.complete = false,
    this.allYears = const [],
    this.yearShown,
    this.year,
    this.reading = false,
    this.evidence,
    this.evidenceFor,
  });

  /// The year holding [today], the last a nav reaches (AS); null with no
  /// year. Read off the day rather than [allYears], so a state still
  /// reading across a New Year already answers the new year. An [ended]
  /// check's is its last period's year, the newest its history holds.
  int? get runningYear => allYears.isEmpty
      ? null
      : ended
      ? allYears.first
      : today.year;

  /// The year of the check's first period, the first a nav reaches.
  int? get firstYear => allYears.isEmpty ? null : allYears.last;

  /// The page draws a year nav: a judged check that is not yearly and has a
  /// year.
  bool get hasYearNav => yearShown != null;

  /// ◄ is live.
  bool get canStepBack => hasYearNav && yearShown! > firstYear!;

  /// ► is live.
  bool get canStepForward => hasYearNav && yearShown! < runningYear!;

  /// The running year is shown: the Today slot has nowhere to go.
  bool get isHome => !hasYearNav || yearShown == runningYear;

  /// A period at least a year long, as drawn (FA): its rows are its
  /// periods, one per history year, and it has no nav. A one-time check is
  /// not: it draws no year at all.
  bool get isYearly =>
      !kind.isOnce && !CalendarCheckPeriods.isShorter(kind, TargetPeriod.year);

  /// The periods of the drawn read: a calendar unit's on the list's week
  /// start, else the [judged] check's own layout.
  CalendarCheckPeriods get periods {
    final weekStart = appearance.weekStart.weekday;
    final kind = this.kind;
    return kind is TargetPeriod
        ? CalendarCheckPeriods(kind, weekStart: weekStart)
        : CalendarCheckPeriods.of(judged ?? check, weekStart: weekStart);
  }

  /// [kind], [judged], [until] and [ended] are never given: they are the
  /// drawn read's, and only a read's result sets them. [clearFigures] drops the four figures, for a check
  /// whose rules changed since they were read; [clearEvidence] drops
  /// [evidence] and [evidenceFor], unless an [evidenceFor] is given with
  /// it: a period answered with nothing.
  CheckDetailShown copyWith({
    CalendarCheck? check,
    DateTime? today,
    CalendarAppearance? appearance,
    bool? hapticFeedback,
    int? categoriesRevision,
    int? yearShown,
    CheckHistoryYear? year,
    bool? reading,
    bool clearFigures = false,
    CheckEvidence? evidence,
    DateTime? evidenceFor,
    bool clearEvidence = false,
  }) => CheckDetailShown(
    check: check ?? this.check,
    kind: kind,
    judged: judged,
    until: until,
    ended: ended,
    today: today ?? this.today,
    appearance: appearance ?? this.appearance,
    hapticFeedback: hapticFeedback ?? this.hapticFeedback,
    categoriesRevision: categoriesRevision ?? this.categoriesRevision,
    block: block,
    now: now,
    since: since,
    streak: streak,
    bestStreak: clearFigures ? null : bestStreak,
    shareKept: clearFigures ? null : shareKept,
    kept: clearFigures ? null : kept,
    decided: clearFigures ? null : decided,
    complete: complete,
    allYears: allYears,
    yearShown: yearShown ?? this.yearShown,
    year: year ?? this.year,
    reading: reading ?? this.reading,
    evidence: clearEvidence ? null : evidence ?? this.evidence,
    evidenceFor: evidenceFor ?? (clearEvidence ? null : this.evidenceFor),
  );

  @override
  List<Object?> get props => [
    check,
    kind,
    judged,
    until,
    ended,
    today,
    appearance,
    hapticFeedback,
    categoriesRevision,
    block,
    now,
    since,
    streak,
    bestStreak,
    shareKept,
    kept,
    decided,
    complete,
    allYears,
    yearShown,
    year,
    reading,
    evidence,
    evidenceFor,
  ];
}
