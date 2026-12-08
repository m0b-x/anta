import 'package:equatable/equatable.dart';

import '../../constants/category_kinds.dart';
import '../../models/calendar_appearance.dart';
import '../../models/calendar_check_report.dart';
import '../../utils/calendar_check_periods.dart';

sealed class ChecksState extends Equatable {
  const ChecksState();

  @override
  List<Object?> get props => [];
}

/// Before the settings and the calendar's first loaded state have both
/// arrived: the page draws its bar and its band, never a spinner.
/// [timeframe] is set once the settings have loaded, so the band can title
/// it while the checks and the calendar are still loading. The band's
/// controls are drawn disabled here: a scale pick, a step or Today added
/// before the first list is ignored, not kept for later. A fold that threw
/// with no list to put back for the same day and week start also lands
/// here, and the next event that folds lists again.
final class ChecksLoading extends ChecksState {
  final CheckTimeframe? timeframe;

  const ChecksLoading({this.timeframe});

  @override
  List<Object?> get props => [timeframe];
}

/// One section of the Checks page's body (R, AA): the enabled checks judged
/// per [period], in creation order, or — [period] null — the paused ones,
/// a check made by a newer version among them.
final class ChecksGroup extends Equatable {
  final TargetPeriod? period;
  final List<CheckSummary> summaries;

  const ChecksGroup({required this.period, required this.summaries});

  bool get paused => period == null;

  /// [summaries] in the page's order (the pages spec §2.3): Every day ·
  /// Every week · Every month · Every year · Paused, a group only when it
  /// holds a check, the facade's order inside. A check that is not enabled
  /// is in Paused and nowhere else; a blocked but enabled one stays in its
  /// period's group, where its row says why.
  static List<ChecksGroup> of(List<CheckSummary> summaries) {
    final byPeriod = {
      for (final period in TargetPeriod.values) period: <CheckSummary>[],
    };
    final paused = <CheckSummary>[];
    for (final summary in summaries) {
      final check = summary.check;
      (check.enabled ? byPeriod[check.period]! : paused).add(summary);
    }
    return List.unmodifiable([
      for (final MapEntry(key: period, value: listed) in byPeriod.entries)
        if (listed.isNotEmpty)
          ChecksGroup(period: period, summaries: List.unmodifiable(listed)),
      if (paused.isNotEmpty)
        ChecksGroup(period: null, summaries: List.unmodifiable(paused)),
    ]);
  }

  @override
  List<Object?> get props => [period, summaries];
}

/// What every state past loading knows: the timeframe on screen, the day it
/// was asked on, the calendar's appearance and the haptic switch, and the
/// band's flags.
sealed class ChecksShown extends ChecksState {
  /// The week, month or year on screen; never stored (AX).
  final CheckTimeframe timeframe;

  /// The day the checks were judged as of, date-only UTC.
  final DateTime today;

  /// The calendar's appearance: its week start places a week timeframe.
  final CalendarAppearance appearance;

  /// Whether a pick clicks.
  final bool hapticFeedback;

  /// The store holds `CheckMetrics.maxChecks`: the bar's + is disabled.
  final bool full;

  /// The store holds no check at all: the page shows its empty state.
  final bool empty;

  /// The category catalogue's revision the list was read under (the fold
  /// key's read). A rename moves it and nothing else the list holds, so
  /// without it the new list would equal the old, emit would drop it and
  /// the page would keep naming the category as it was.
  final int categoriesRevision;

  const ChecksShown({
    required this.timeframe,
    required this.today,
    required this.appearance,
    required this.hapticFeedback,
    required this.full,
    required this.empty,
    required this.categoriesRevision,
  });

  CheckScale get scale => timeframe.scale;

  /// ◄ is live: the timeframe before this one is inside the history.
  bool get canStepBack => timeframe.canStepBack(today);

  /// ► is live: the running timeframe is the last (record P).
  bool get canStepForward => !timeframe.holdsToday(today);

  /// The timeframe holds today: the Today slot has nowhere to go.
  bool get isHome => timeframe.holdsToday(today);

  @override
  List<Object?> get props => [
    timeframe,
    today,
    appearance,
    hapticFeedback,
    full,
    empty,
    categoriesRevision,
  ];
}

/// A fold is running. [timeframe] is already the new one, which the band
/// titles at once; [previous] is what was listed before, drawn dimmed until
/// the new list lands, with the timeframe it was listed for — null on the
/// first fold.
final class ChecksFolding extends ChecksShown {
  final ChecksReady? previous;

  const ChecksFolding({
    this.previous,
    required super.timeframe,
    required super.today,
    required super.appearance,
    required super.hapticFeedback,
    required super.full,
    required super.empty,
    required super.categoriesRevision,
  });

  @override
  List<Object?> get props => [...super.props, previous];
}

/// Every live check listed over [timeframe].
final class ChecksReady extends ChecksShown {
  /// One per live check, in the facade's order, paused and unreadable ones
  /// included.
  final List<CheckSummary> summaries;

  /// [summaries] grouped for the body ([ChecksGroup.of]), made once with
  /// the state rather than in every build.
  final List<ChecksGroup> groups;

  /// Some streaks are still being read (AX): a check whose read is not
  /// whole shows the last whole streak read for it while it judges the
  /// same (`CalendarCheck.judging`), or none.
  final bool streaksPending;

  /// The id of a check a save created since the last list, which this list
  /// holds: the page reveals that row. Carried by the one list that first
  /// holds it, so a row is revealed once per create; [withLook] drops it.
  final String? created;

  const ChecksReady({
    required this.summaries,
    required this.groups,
    this.streaksPending = false,
    this.created,
    required super.timeframe,
    required super.today,
    required super.appearance,
    required super.hapticFeedback,
    required super.full,
    required super.empty,
    required super.categoriesRevision,
  });

  /// This list under another [appearance] and [hapticFeedback], which no
  /// verdict reads.
  ChecksReady withLook({
    required CalendarAppearance appearance,
    required bool hapticFeedback,
  }) => ChecksReady(
    summaries: summaries,
    groups: groups,
    streaksPending: streaksPending,
    timeframe: timeframe,
    today: today,
    appearance: appearance,
    hapticFeedback: hapticFeedback,
    full: full,
    empty: empty,
    categoriesRevision: categoriesRevision,
  );

  /// This list, marked as the one that first holds [id], a check just
  /// created.
  ChecksReady withCreated(String id) => ChecksReady(
    summaries: summaries,
    groups: groups,
    streaksPending: streaksPending,
    created: id,
    timeframe: timeframe,
    today: today,
    appearance: appearance,
    hapticFeedback: hapticFeedback,
    full: full,
    empty: empty,
    categoriesRevision: categoriesRevision,
  );

  // [groups] is made from [summaries], so it is left out of the compare.
  @override
  List<Object?> get props => [
    ...super.props,
    summaries,
    streaksPending,
    created,
  ];
}
