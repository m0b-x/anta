import 'package:equatable/equatable.dart';

import '../../models/calendar_report.dart';
import '../../models/report_breakdown.dart';
import 'calendar_report_state.dart';

sealed class ReportDetailEvent extends Equatable {
  const ReportDetailEvent();

  @override
  List<Object?> get props => [];
}

/// The report bloc moved: a refold began, or a report landed.
final class ReportDetailReportChanged extends ReportDetailEvent {
  final ReportState report;

  const ReportDetailReportChanged(this.report);

  @override
  List<Object?> get props => [report];
}

/// A pick in the Show menu.
final class ReportDetailMeasurePicked extends ReportDetailEvent {
  final ReportBreakdownMeasure measure;

  const ReportDetailMeasurePicked(this.measure);

  @override
  List<Object?> get props => [measure];
}

/// A pick in the By menu.
final class ReportDetailUnitPicked extends ReportDetailEvent {
  final ReportTrendUnit unit;

  const ReportDetailUnitPicked(this.unit);

  @override
  List<Object?> get props => [unit];
}
