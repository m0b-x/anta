import 'package:equatable/equatable.dart';

import '../../models/calendar_report.dart';
import '../../models/report_breakdown.dart';
import '../../models/report_detail.dart';
import 'calendar_report_state.dart';

/// What a Report detail page draws: the report bloc's state it read, the
/// subject's breakdown of the report that state shows, and the visit's
/// picks. One shape for every moment of the visit — the first frame already
/// holds the breakdown, and a refold keeps it — so the page never draws a
/// loading state of its own.
final class ReportDetailState extends Equatable {
  /// What the page is about.
  final ReportDetailSubject subject;

  /// The report bloc's state when this was built: its band, its dim and its
  /// allowlist are read from it.
  final ReportState report;

  /// The subject's numbers over the report shown — kept through a refold,
  /// re-asked when a report lands; null for a goal or a when subject, and
  /// before the report's first fold.
  final ReportBreakdown? breakdown;

  /// The measure asked for — the entry point's, then the Show menu's —
  /// remembered while it has nothing, so it returns when it has data again.
  final ReportBreakdownMeasure measure;

  /// The unit asked for; null is the chart's own. One the span does not
  /// offer reads the chart's own too ([CalendarReportBloc.breakdown]).
  final ReportTrendUnit? unit;

  const ReportDetailState({
    required this.subject,
    required this.report,
    required this.breakdown,
    required this.measure,
    required this.unit,
  });

  /// The report shown, as the band reads it: the fresh one, the one a
  /// refold dims, or null before the first.
  ReportShown? get shown =>
      report is ReportShown ? report as ReportShown : null;

  /// Whether a refold runs over a report already shown: the body dims.
  bool get folding => switch (report) {
    ReportFolding(:final previous) => previous != null,
    _ => false,
  };

  /// The allowlist the drawn report was folded over — the previous one
  /// while a refold runs, so a list opened under the dim lists what the
  /// numbers counted.
  Set<String> get foldedCategoryIds => switch (report) {
    ReportFolding(:final previousCategoryIds) => previousCategoryIds,
    ReportShown(:final categoryIds) => categoryIds,
    _ => const {},
  };

  /// Whether the Show menu offers [measure] (D4): the subject has something
  /// of it in the period. A plan offers no Attendance — nothing in it can
  /// have been attended yet (the record's §6).
  bool offers(ReportBreakdownMeasure measure) {
    final breakdown = this.breakdown;
    if (breakdown == null) return measure == ReportBreakdownMeasure.events;
    if (measure == ReportBreakdownMeasure.attendance &&
        breakdown.tense == ReportTense.future) {
      return false;
    }
    return breakdown.total.hasData(measure);
  }

  /// The measure the page draws (D4): the asked one while it is offered,
  /// else the first of Events · Attendance · Hours · Tasks · Money that is
  /// — a money-only subject lands on Money, never on a disabled Events.
  /// With none offered the page is the empty page (D23) and keeps the
  /// asked one, so its Show row names what was asked for.
  ReportBreakdownMeasure get effectiveMeasure {
    if (offers(measure)) return measure;
    for (final fallback in ReportBreakdownMeasure.values) {
      if (offers(fallback)) return fallback;
    }
    return measure;
  }

  ReportDetailState copyWith({
    ReportState? report,
    ReportBreakdown? breakdown,
    ReportBreakdownMeasure? measure,
    ReportTrendUnit? unit,
  }) => ReportDetailState(
    subject: subject,
    report: report ?? this.report,
    breakdown: breakdown ?? this.breakdown,
    measure: measure ?? this.measure,
    unit: unit ?? this.unit,
  );

  @override
  List<Object?> get props => [subject, report, breakdown, measure, unit];
}
