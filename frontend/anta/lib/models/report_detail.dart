import 'package:equatable/equatable.dart';

import '../constants/category_kinds.dart';
import 'calendar_report.dart';
import 'report_breakdown.dart';

/// What a Report detail page is about
/// (`docs/calendar-report-details-roadmap.md` §5.1): a card's tap names one,
/// and the page draws the body that subject has. A value, so the report's
/// cards and the page agree on a subject without either knowing the other.
sealed class ReportDetailSubject extends Equatable {
  const ReportDetailSubject();
}

/// A scope's measure per period, then by part (§5.2) — the Over time page.
final class ReportTimeDetail extends ReportDetailSubject {
  /// What the page counts: the whole report, or one of its parts.
  final ReportScope scope;

  /// The measure the page opens on; its Show menu changes it for the visit.
  final ReportBreakdownMeasure measure;

  /// The unit the page opens on; null reads the chart's own (D5), and so
  /// does a unit the span does not offer.
  final ReportTrendUnit? unit;

  const ReportTimeDetail(
    this.scope, {
    this.measure = ReportBreakdownMeasure.events,
    this.unit,
  });

  /// The measure a Totals tile opens on (§5.1). Attended and Missed are the
  /// two halves of one figure, so both open Attendance: a period's missed
  /// are the gap in its "9 of 12".
  static ReportBreakdownMeasure measureOfTile(ReportTile tile) =>
      switch (tile) {
        ReportTile.events ||
        ReportTile.planned => ReportBreakdownMeasure.events,
        ReportTile.attended ||
        ReportTile.missed => ReportBreakdownMeasure.attendance,
        ReportTile.hours => ReportBreakdownMeasure.hours,
        ReportTile.tasks => ReportBreakdownMeasure.tasks,
      };

  /// The measure a category's page opens on, from the category's primary
  /// (§5.1): a primary with no period value of its own — last seen, lead
  /// time, timing, days until, cancelled — opens on Events, which every
  /// category has.
  static ReportBreakdownMeasure measureOfPrimary(ReportMeasure primary) =>
      switch (primary) {
        ReportMeasure.hours => ReportBreakdownMeasure.hours,
        ReportMeasure.attendance => ReportBreakdownMeasure.attendance,
        ReportMeasure.tasks => ReportBreakdownMeasure.tasks,
        ReportMeasure.money => ReportBreakdownMeasure.money,
        ReportMeasure.count ||
        ReportMeasure.events ||
        ReportMeasure.cancelled ||
        ReportMeasure.lastSeen ||
        ReportMeasure.leadTime ||
        ReportMeasure.timing ||
        ReportMeasure.daysUntil => ReportBreakdownMeasure.events,
      };

  /// The Over time page of one category — a Categories group's "Over
  /// time", the "n more categories" sheet's and a Months strip alike, so
  /// they never differ: [categoryId] on its primary's measure (§5.1), Events
  /// for a category [measures] holds nothing for; [unit] as the entry point
  /// asks (a strip's Month).
  static ReportTimeDetail ofCategory(
    String categoryId,
    Map<String, ReportMeasures> measures, {
    ReportTrendUnit? unit,
  }) => ReportTimeDetail(
    ReportScopeCategory(categoryId),
    measure: measureOfPrimary(
      measures[categoryId]?.primary ?? ReportMeasure.count,
    ),
    unit: unit,
  );

  @override
  List<Object?> get props => [scope, measure, unit];
}

/// One category's goal, period by period (§5.3) — the Goal page.
final class ReportGoalDetail extends ReportDetailSubject {
  /// The resolved category whose goal the page reads
  /// ([ReportGoal.categoryId]).
  final String categoryId;

  const ReportGoalDetail(this.categoryId);

  @override
  List<Object?> get props => [categoryId];
}

/// The kept hours by weekday and by hour of the day (§5.4) — the When page.
final class ReportWhenDetail extends ReportDetailSubject {
  const ReportWhenDetail();

  @override
  List<Object?> get props => const [];
}
