import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';

import '../../models/calendar_report.dart';
import '../../models/report_breakdown.dart';
import '../../models/report_detail.dart';
import 'calendar_report_bloc.dart';
import 'report_detail_event.dart';
import 'report_detail_state.dart';

export 'report_detail_event.dart';
export 'report_detail_state.dart';

/// One Report detail page's bloc (`docs/calendar-report-details-roadmap.md`
/// §5.6): it reads the report the page was opened over through
/// [CalendarReportBloc.breakdown] and never folds, so the page's numbers are
/// the card's. Built by the page in `initState` and closed with it.
///
/// The first breakdown is asked in the constructor, so the pushed route's
/// first frame already draws its rows; afterwards only a report that lands
/// asks again — a refold keeps the breakdown it has, which the page dims.
class ReportDetailBloc extends Bloc<ReportDetailEvent, ReportDetailState> {
  ReportDetailBloc({
    required CalendarReportBloc report,
    required ReportDetailSubject subject,
  }) : _report = report,
       super(_initial(report, subject)) {
    _askedOf = _reportOf(report.state);
    on<ReportDetailReportChanged>(_onReportChanged);
    on<ReportDetailMeasurePicked>(_onMeasurePicked);
    on<ReportDetailUnitPicked>(_onUnitPicked);
    _subscription = report.stream.listen(
      (state) => add(ReportDetailReportChanged(state)),
    );
  }

  final CalendarReportBloc _report;
  late final StreamSubscription<ReportState> _subscription;

  /// The report the current breakdown counts: a Ready re-emitted over the
  /// same report (a resume that changed nothing) asks nothing again.
  CalendarReport? _askedOf;

  static ReportDetailState _initial(
    CalendarReportBloc report,
    ReportDetailSubject subject,
  ) {
    final time = subject is ReportTimeDetail ? subject : null;
    return ReportDetailState(
      subject: subject,
      report: report.state,
      breakdown: time == null
          ? null
          : report.breakdown(scope: time.scope, unit: time.unit),
      measure: time?.measure ?? ReportBreakdownMeasure.events,
      unit: time?.unit,
    );
  }

  /// The report a [ReportReady] carries; null for any other state, which
  /// keeps the breakdown asked last.
  static CalendarReport? _reportOf(ReportState state) =>
      state is ReportReady ? state.report : null;

  /// The subject's breakdown per [unit] of the report on screen, or null
  /// for a subject that is not a time detail.
  ReportBreakdown? _ask(ReportTrendUnit? unit) => switch (state.subject) {
    ReportTimeDetail(:final scope) => _report.breakdown(
      scope: scope,
      unit: unit,
    ),
    _ => null,
  };

  void _onReportChanged(
    ReportDetailReportChanged event,
    Emitter<ReportDetailState> emit,
  ) {
    final report = _reportOf(event.report);
    if (report == null || identical(report, _askedOf)) {
      emit(state.copyWith(report: event.report));
      return;
    }
    _askedOf = report;
    emit(
      ReportDetailState(
        subject: state.subject,
        report: event.report,
        breakdown: _ask(state.unit),
        measure: state.measure,
        unit: state.unit,
      ),
    );
  }

  void _onMeasurePicked(
    ReportDetailMeasurePicked event,
    Emitter<ReportDetailState> emit,
  ) => emit(state.copyWith(measure: event.measure));

  void _onUnitPicked(
    ReportDetailUnitPicked event,
    Emitter<ReportDetailState> emit,
  ) {
    if (event.unit == state.breakdown?.unit && event.unit == state.unit) {
      return;
    }
    emit(
      ReportDetailState(
        subject: state.subject,
        report: state.report,
        breakdown: _ask(event.unit),
        measure: state.measure,
        unit: event.unit,
      ),
    );
  }

  @override
  Future<void> close() async {
    await _subscription.cancel();
    return super.close();
  }
}
