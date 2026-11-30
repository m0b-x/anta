import 'package:equatable/equatable.dart';

import '../constants/category_kinds.dart';
import 'calendar_report.dart';

/// What a breakdown counts (`docs/calendar-report-details-roadmap.md` §5.5):
/// the whole report or one of its parts, each the subject of a detail page.
/// Category ids are resolved ids, as [CalendarReport.categories] keys its
/// groups, so a detail opened from a group counts what the group counted.
sealed class ReportScope extends Equatable {
  const ReportScope();
}

/// Every event the report holds — the Totals tiles' and the chart's scope.
final class ReportScopeAll extends ReportScope {
  const ReportScopeAll();

  @override
  List<Object?> get props => const [];
}

/// The events that group under one resolved category.
final class ReportScopeCategory extends ReportScope {
  /// The resolved category id ([ReportInput.categoryOf]).
  final String categoryId;

  const ReportScopeCategory(this.categoryId);

  @override
  List<Object?> get props => [categoryId];
}

/// The events whose category's hours count towards one life area — Balance's
/// rule, so a Balance row's detail sums to the row.
final class ReportScopeArea extends ReportScope {
  /// The life area.
  final LifeArea area;

  const ReportScopeArea(this.area);

  @override
  List<Object?> get props => [area];
}

/// The days that carry one tag — the event's own tags or that day's text —
/// as the By tag card counts them; a missed tagged day is in scope and
/// counts as missed.
final class ReportScopeTag extends ReportScope {
  /// The tag lower-cased, without `#` ([ReportTag.key]).
  final String key;

  const ReportScopeTag(this.key);

  @override
  List<Object?> get props => [key];
}

/// One event's occurrences — the bottom of the way down (D8).
final class ReportScopeEvent extends ReportScope {
  /// The event's id.
  final String eventId;

  const ReportScopeEvent(this.eventId);

  @override
  List<Object?> get props => [eventId];
}

/// The figure a detail page shows per period and per part (D3).
enum ReportBreakdownMeasure {
  /// Kept occurrences (D26), ahead beside them.
  events,

  /// Kept tracked occurrences of the tracked ones.
  attendance,

  /// Minutes, the Hours tile's rule.
  hours,

  /// Ticked task items of all the items (D27).
  tasks,

  /// Cents spent and received by the linked notes (analytics P).
  money,
}

/// One period's or one part's numbers — the report's own totals over its
/// days, so a detail never counts by a rule the card does not (D9).
class ReportBreakdownCell extends Equatable {
  /// The cell's counted days, folded by `CalendarReportBuilder.foldTotals`.
  final ReportTotals totals;

  /// Occurrences after today plus today's pending ones; 0 in a past span and
  /// in a plan, where nothing is ahead (D7).
  final int ahead;

  /// Cents spent by the events whose start day the cell holds, once per
  /// event.
  final int spentCents;

  /// Cents received by them, once per event.
  final int receivedCents;

  const ReportBreakdownCell({
    required this.totals,
    this.ahead = 0,
    this.spentCents = 0,
    this.receivedCents = 0,
  });

  /// The one number [measure] ranks and meters by, so the page, its parts
  /// and any later reader order cells alike: minutes for hours, cents spent
  /// for money.
  int valueOf(ReportBreakdownMeasure measure) => switch (measure) {
    ReportBreakdownMeasure.events => totals.kept,
    ReportBreakdownMeasure.attendance => totals.attended,
    ReportBreakdownMeasure.hours => totals.minutesKept,
    ReportBreakdownMeasure.tasks => totals.tasksTicked,
    ReportBreakdownMeasure.money => spentCents,
  };

  /// Whether the cell has anything to say under [measure] — what gates a
  /// measure in the Show menu (D4) and a row's tap, read alike everywhere.
  /// An attendance or task cell with a total and nothing kept still says
  /// "0 of 3".
  bool hasData(ReportBreakdownMeasure measure) => switch (measure) {
    ReportBreakdownMeasure.events => totals.occurrences > 0 || ahead > 0,
    ReportBreakdownMeasure.attendance => totals.tracked > 0,
    ReportBreakdownMeasure.hours => totals.minutesKept > 0,
    ReportBreakdownMeasure.tasks => totals.tasksTotal > 0,
    ReportBreakdownMeasure.money => spentCents + receivedCents > 0,
  };

  @override
  List<Object?> get props => [totals, ahead, spentCents, receivedCents];
}

/// One period of the span (D6): every one is present, an empty one too, so
/// a step never changes the row count.
class ReportBreakdownBucket extends Equatable {
  /// The period's first day, date-only UTC — the span's start for a partial
  /// first period, the chart column's own start.
  final DateTime start;

  /// The period's last day, inclusive, clipped to the span.
  final DateTime end;

  /// The period's days inside the counted range; 0 for a period wholly after
  /// today. With [unitDays] an average weighs a part-period by its share of
  /// days (D11).
  final int countedDays;

  /// The whole unit's length in days: 1, 7, or the calendar month's.
  final int unitDays;

  /// The period's numbers.
  final ReportBreakdownCell cell;

  const ReportBreakdownBucket({
    required this.start,
    required this.end,
    required this.countedDays,
    required this.unitDays,
    required this.cell,
  });

  @override
  List<Object?> get props => [start, end, countedDays, unitDays, cell];
}

/// One part of the subject (D8): a category of the whole report or of a
/// life area, an event of a category or of a tag. A part may hold money and
/// no occurrence — a cancelled one-off whose note has a ledger — as the
/// measures' money does, so the parts' money sums to the total's.
class ReportBreakdownPart extends Equatable {
  /// The resolved category this part stands for, or null for an event part.
  final String? categoryId;

  /// The event this part stands for, or null for a category part.
  final String? eventId;

  /// The part's numbers over the whole counted range.
  final ReportBreakdownCell cell;

  const ReportBreakdownPart({this.categoryId, this.eventId, required this.cell})
    : assert(
        (categoryId == null) != (eventId == null),
        'a part is a category or an event, exactly one',
      );

  @override
  List<Object?> get props => [categoryId, eventId, cell];
}

/// A report's numbers per period and per part — folded on demand from the
/// input the report was folded from (D10), never inside the main fold, so a
/// report that no detail opens pays nothing for one.
class ReportBreakdown extends Equatable {
  /// What was counted.
  final ReportScope scope;

  /// The periods' unit.
  final ReportTrendUnit unit;

  /// The units the span offers (D5), the chart's own always among them.
  final Set<ReportTrendUnit> units;

  /// The span's tense: a plan's periods read their plan (D7).
  final ReportTense tense;

  /// Every period of the span, oldest first (D6).
  final List<ReportBreakdownBucket> buckets;

  /// The whole counted range: for [ReportScopeAll] its totals are the
  /// report's own, tasks included.
  final ReportBreakdownCell total;

  /// The subject's parts, categories in the catalogue's order, events in
  /// title order — the page ranks them by its measure; none for one event.
  final List<ReportBreakdownPart> parts;

  /// The resolved categories the scope's occurrences and money fall in, in
  /// the catalogue's order — what the subject's list is asked for. A tag's
  /// is wider than its By tag row's, which counts kept days alone: its
  /// missed and ahead days are here too, since the list is where a missed
  /// day is shown.
  final List<String> categoryIds;

  const ReportBreakdown({
    required this.scope,
    required this.unit,
    required this.units,
    required this.tense,
    required this.buckets,
    required this.total,
    required this.parts,
    required this.categoryIds,
  });

  @override
  List<Object?> get props => [
    scope,
    unit,
    units,
    tense,
    buckets,
    total,
    parts,
    categoryIds,
  ];
}
