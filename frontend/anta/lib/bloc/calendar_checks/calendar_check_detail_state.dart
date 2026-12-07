import 'package:equatable/equatable.dart';

import '../../constants/category_kinds.dart';
import '../../models/calendar_appearance.dart';
import '../../models/calendar_check.dart';
import '../../models/calendar_check_report.dart';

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
  final CalendarCheck check;

  /// The day it was judged as of, date-only UTC: the list's.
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
  /// counts the share is written from ("31 of 40 weeks"): all four null
  /// until every year is read ([complete]); [shareKept] stays null after
  /// that when nothing was decided.
  final int? bestStreak;
  final double? shareKept;
  final int? kept;
  final int? decided;

  /// Every year read: the best streak and the share have landed.
  final bool complete;

  /// Every year the history holds, newest first: from the running year back
  /// to the year of the check's first period. Empty when blocked or when the
  /// first period is still to come.
  final List<int> allYears;

  /// The year the nav is on; null with no nav — a yearly check, a blocked
  /// one, or a history with no year yet.
  final int? yearShown;

  /// The periods drawn, oldest first (the page reverses): [yearShown]'s once
  /// it has landed, the year drawn before it while [reading]. A yearly
  /// check's is every year read so far, one period each, under the running
  /// year's number, so the page draws one shape for every check.
  final CheckHistoryYear? year;

  /// What is drawn is not yet what was asked — a year stepped to that is
  /// not read yet, or a change whose read has not landed: the page dims
  /// and, past a delay, says so.
  final bool reading;

  const CheckDetailShown({
    required this.check,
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
  });

  /// The year holding today, the last a nav reaches (AS); null with no year.
  int? get runningYear => allYears.isEmpty ? null : allYears.first;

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

  /// A yearly check: its rows are its years, and it has no nav.
  bool get isYearly => check.period == TargetPeriod.year;

  CheckDetailShown copyWith({
    CalendarAppearance? appearance,
    bool? hapticFeedback,
    int? categoriesRevision,
    int? yearShown,
    CheckHistoryYear? year,
    bool? reading,
  }) => CheckDetailShown(
    check: check,
    today: today,
    appearance: appearance ?? this.appearance,
    hapticFeedback: hapticFeedback ?? this.hapticFeedback,
    categoriesRevision: categoriesRevision ?? this.categoriesRevision,
    block: block,
    now: now,
    since: since,
    streak: streak,
    bestStreak: bestStreak,
    shareKept: shareKept,
    kept: kept,
    decided: decided,
    complete: complete,
    allYears: allYears,
    yearShown: yearShown ?? this.yearShown,
    year: year ?? this.year,
    reading: reading ?? this.reading,
  );

  @override
  List<Object?> get props => [
    check,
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
  ];
}
