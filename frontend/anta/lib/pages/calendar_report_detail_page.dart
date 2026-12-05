import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/calendar_report/calendar_report_bloc.dart';
import '../bloc/calendar_report/report_detail_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_report.dart' show ReportGoal;
import '../models/report_breakdown.dart';
import '../models/report_detail.dart';
import '../services/app_navigator.dart';
import '../utils/event_agenda.dart';
import '../utils/report_detail_labels.dart';
import '../utils/report_labels.dart';
import '../widgets/form_rows.dart';
import '../widgets/report_body.dart' show ReportBand;
import '../widgets/report_detail_goal_body.dart';
import '../widgets/report_detail_time_body.dart';
import '../widgets/report_detail_when_body.dart';
import '../widgets/report_refold_dim.dart';
import '../widgets/route_subscription.dart';
import '../widgets/unified_app_bars.dart';

/// A Report card's detail page (`docs/calendar-report-details-roadmap.md`
/// D1, D2): the numbers behind the card that opened it, read from the
/// report's own bloc — which the route provides — so the page counts
/// nothing itself and its numbers are the card's.
///
/// The bar names the [subject]; the band is the report's, stepping the
/// shared bloc so the report underneath is on the same period on the way
/// back (D12), with its second line blank (D17); the body dims over a refold
/// as the report's does. The body is the subject's — Over time, a goal's or
/// When — and a subject the report shown holds nothing of draws the empty
/// page (D13).
class CalendarReportDetailPage extends StatefulWidget {
  const CalendarReportDetailPage({super.key, required this.subject});

  /// What the page is about.
  final ReportDetailSubject subject;

  @override
  State<CalendarReportDetailPage> createState() =>
      _CalendarReportDetailPageState();
}

class _CalendarReportDetailPageState extends State<CalendarReportDetailPage>
    with WidgetsBindingObserver, RouteAware {
  /// Built here, never in a build, so the route's first frame already holds
  /// the breakdown; closed with the page.
  late final ReportDetailBloc _bloc;

  /// Whether a page covers this one: a resume underneath asks nothing, and
  /// [didPopNext] asks once on the way back (the report page's rule).
  bool _covered = false;

  @override
  void initState() {
    super.initState();
    _bloc = ReportDetailBloc(
      report: context.read<CalendarReportBloc>(),
      subject: widget.subject,
    );
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_bloc.close());
    super.dispose();
  }

  /// The report underneath is covered and asks nothing, so this page asks
  /// for it ([CalendarReportBloc.askAgain]).
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_covered) {
      context.read<CalendarReportBloc>().askAgain();
    }
  }

  @override
  void didPushNext() => _covered = true;

  @override
  void didPopNext() {
    _covered = false;
    context.read<CalendarReportBloc>().askAgain();
  }

  void _blur() => FocusManager.instance.primaryFocus?.unfocus();

  /// What a list opened from this page lists (§5.1): a goal's category; the
  /// allowlist the drawn report was folded over for the whole report, else
  /// the categories the subject's occurrences fall in — null where that is
  /// none, since the overview reads an empty allowlist as every category:
  /// such a page opens no list.
  Set<String>? _listCategories(ReportDetailState state) =>
      switch ((widget.subject, state.breakdown)) {
        (ReportGoalDetail(:final categoryId), _) => {categoryId},
        (_, final breakdown?) when breakdown.scope is! ReportScopeAll =>
          breakdown.categoryIds.isEmpty ? null : breakdown.categoryIds.toSet(),
        _ => state.foldedCategoryIds,
      };

  void _openList(Set<String> categoryIds, DateTime start, DateTime end) {
    _blur();
    unawaited(
      AppNavigator.toCalendarOverviewLook(
        start: start,
        end: end,
        categoryIds: categoryIds,
      ),
    );
  }

  /// A part's own Over time page, on the measure and unit shown (D8).
  void _openPart(ReportDetailState state, ReportBreakdownPart part) {
    _blur();
    final categoryId = part.categoryId;
    unawaited(
      AppNavigator.toCalendarReportDetail(
        context,
        bloc: context.read<CalendarReportBloc>(),
        subject: ReportTimeDetail(
          categoryId != null
              ? ReportScopeCategory(categoryId)
              : ReportScopeEvent(part.eventId!),
          measure: state.effectiveMeasure,
          unit: state.breakdown?.unit,
        ),
      ),
    );
  }

  /// A goal's category on its own Over time page, on the goal's measure
  /// (the record's §5.3).
  void _openOverTime(ReportGoal goal) {
    _blur();
    unawaited(
      AppNavigator.toCalendarReportDetail(
        context,
        bloc: context.read<CalendarReportBloc>(),
        subject: ReportTimeDetail(
          ReportScopeCategory(goal.categoryId),
          measure: ReportTimeDetail.measureOfPrimary(goal.measure),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return RouteSubscription(
      observer: this,
      child: BlocBuilder<ReportDetailBloc, ReportDetailState>(
        bloc: _bloc,
        builder: (context, state) {
          final shown = state.shown;
          final labels = ReportDetailLabels(
            ReportLabels(
              l10n,
              currencySymbol: shown?.currencySymbol ?? '',
              currencySuffix: shown?.currencySuffix ?? false,
            ),
          );
          final reportBloc = context.read<CalendarReportBloc>();
          final period = switch (state.report) {
            ReportShown(:final period) => period,
            ReportLoading(:final period) => period,
          };
          final bottomClearance = math.max(
            MediaQuery.viewInsetsOf(context).bottom,
            MediaQuery.viewPaddingOf(context).bottom,
          );
          return Scaffold(
            backgroundColor: colorScheme.pageGround,
            // The body pads itself by the larger of the keyboard and the
            // system inset, so it must see the keyboard's.
            resizeToAvoidBottomInset: false,
            appBar: SettingsAppBar(
              title: labels.title(widget.subject, shown?.shown),
              identifier: SemanticsIds.reportDetailTitle,
            ),
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ReportBand(
                  period: period,
                  home: shown?.home,
                  folding: state.report is ReportFolding,
                  // Only reached before a report exists, which a detail
                  // opened from a drawn card never is.
                  today: shown?.today ?? EventAgenda.dateOnly(DateTime.now()),
                  years: shown?.years,
                  labels: labels.labels,
                  // The report's route may have closed its bloc under a page
                  // still animating out: a tap then adds nothing.
                  onStep: shown == null
                      ? null
                      : (direction) {
                          if (!reportBloc.isClosed) {
                            reportBloc.add(ReportStepped(direction));
                          }
                        },
                  onHome: shown == null
                      ? null
                      : () {
                          if (!reportBloc.isClosed) {
                            reportBloc.add(const ReportHomePressed());
                          }
                        },
                  navIdentifier: SemanticsIds.reportDetailNav,
                ),
                Expanded(
                  child: ReportRefoldDim(
                    folding: state.folding,
                    child: _body(state, labels, bottomClearance),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _body(
    ReportDetailState state,
    ReportDetailLabels labels,
    double bottomClearance,
  ) {
    final breakdown = state.breakdown;
    final report = state.shown?.shown;
    final listed = _listCategories(state);
    final empty = _EmptyBody(
      text: labels.emptyCaption(widget.subject, report),
      bottomClearance: bottomClearance,
    );
    switch (widget.subject) {
      case ReportGoalDetail(:final categoryId):
        // A target removed while the page is open leaves no goal in the
        // refold: the empty page, never a pop (D13).
        final goal = report?.goals
            .where((goal) => goal.categoryId == categoryId)
            .firstOrNull;
        if (report == null || goal == null) return empty;
        return ReportDetailGoalBody(
          report: report,
          goal: goal,
          labels: labels,
          bottomClearance: bottomClearance,
          onPeriod: (period) =>
              _openList({categoryId}, period.start, period.end),
          onOverTime: () => _openOverTime(goal),
          onShowList: () =>
              _openList({categoryId}, report.span.start, report.span.end),
        );
      case ReportWhenDetail():
        final when = report?.when;
        final weekStart = state.shown?.weekStart;
        if (when == null ||
            weekStart == null ||
            !when.cells.any((minutes) => minutes > 0)) {
          return empty;
        }
        return ReportDetailWhenBody(
          when: when,
          labels: labels,
          weekStart: weekStart,
          bottomClearance: bottomClearance,
        );
      case ReportTimeDetail():
        if (breakdown == null) return empty;
    }
    return ReportDetailTimeBody(
      state: state,
      labels: labels,
      bottomClearance: bottomClearance,
      onMeasure: (measure) => _bloc.add(ReportDetailMeasurePicked(measure)),
      onUnit: (unit) => _bloc.add(ReportDetailUnitPicked(unit)),
      onPeriod: listed == null
          ? null
          : (bucket) => _openList(listed, bucket.start, bucket.end),
      onPart: (part) => _openPart(state, part),
      onShowList: listed == null
          ? null
          : () {
              final span = report?.span;
              if (span != null) _openList(listed, span.start, span.end);
            },
    );
  }
}

/// The empty page (spec §8, D13): one caption under the band, for a subject
/// the report shown holds nothing of — no breakdown yet, no goal for the
/// category, a heatmap with no minute.
class _EmptyBody extends StatelessWidget {
  const _EmptyBody({required this.text, required this.bottomClearance});

  final String text;
  final double bottomClearance;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      identifier: SemanticsIds.reportDetailBody,
      child: ListView(
        padding: EdgeInsets.only(
          left: RowMetrics.groupInset,
          right: RowMetrics.groupInset,
          top: FormMetrics.bodyTop,
          bottom: FormMetrics.bodyBottom + bottomClearance,
        ),
        children: [
          Semantics(
            identifier: SemanticsIds.reportDetailEmpty,
            child: FormCaption(
              text: text,
              padding: FormMetrics.groupCaptionPadding,
            ),
          ),
        ],
      ),
    );
  }
}
