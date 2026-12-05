import 'package:material_ui/material_ui.dart';

import '../constants/calendar_categories.dart';
import '../constants/category_kinds.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../models/calendar_report.dart';
import '../utils/category_profile_labels.dart' show categoryGoalReadBack;
import '../utils/report_detail_labels.dart';
import 'form_rows.dart';
import 'report_analytics_cards.dart' show ReportGoalRow, ReportGoalStateGlyph;
import 'report_detail_cues.dart' show reportDetailHint, reportLabelEnd;
import 'report_detail_scroll.dart';

/// The Goal page's body (`docs/calendar-report-details-spec.md` §7): the
/// Goals card's own row for [goal], read; the target and, on a year still
/// running, the year's tally (D24);
/// then one row per goal period — or, for a *max gap* goal, its limit, the
/// last kept day and the longest gap — and the footer's Over time and Show
/// as list.
///
/// It counts nothing: every figure is [goal]'s, as [report]'s fold judged
/// it, so a period row says what the card says of the same period. The
/// period rows' height comes from the goal's templates, never a period's
/// value or state.
class ReportDetailGoalBody extends StatefulWidget {
  const ReportDetailGoalBody({
    super.key,
    required this.report,
    required this.goal,
    required this.labels,
    required this.bottomClearance,
    required this.onPeriod,
    required this.onOverTime,
    required this.onShowList,
  });

  /// The report shown; [goal] is one of its goals.
  final CalendarReport report;

  /// The goal the page is about.
  final ReportGoal goal;

  final ReportDetailLabels labels;

  /// The larger of the keyboard and the system inset, padded under the
  /// footer.
  final double bottomClearance;

  /// A period row's tap: the overview's list on that period's days.
  final ValueChanged<ReportGoalPeriod> onPeriod;

  /// The footer's Over time: the category's own page on the goal's measure.
  final VoidCallback onOverTime;

  /// The footer's Show as list, over the report's span.
  final VoidCallback onShowList;

  @override
  State<ReportDetailGoalBody> createState() => _ReportDetailGoalBodyState();
}

class _ReportDetailGoalBodyState extends State<ReportDetailGoalBody> {
  /// The period rows' caption lines.
  final _periodLines = ReportDetailCaptionLines();

  /// The Now row's caption lines: the Goals card's own templates, measured
  /// once per what they read rather than on every build.
  final _nowLines = ReportDetailCaptionLines();

  /// The read rows' caption lines, one memo per row.
  final _goalLines = ReportDetailCaptionLines();
  final _yearLines = ReportDetailCaptionLines();
  final _lastLines = ReportDetailCaptionLines();
  final _longestLines = ReportDetailCaptionLines();

  ReportDetailLabels get labels => widget.labels;
  ReportGoal get goal => widget.goal;
  CalendarReport get report => widget.report;

  /// The periods the page lists and the report and goal they were cut
  /// from: finding the category's first event reads every event of the
  /// report, so it runs once per report rather than on every build.
  List<ReportGoalPeriod> _listed = const [];
  CalendarReport? _listedReport;
  ReportGoal? _listedGoal;

  /// [goal]'s periods from the one holding its category's first event day
  /// ([ReportDetailLabels.firstEventDayOf]) — every one while the report
  /// holds no event of it.
  List<ReportGoalPeriod> get _listedPeriods {
    if (!identical(_listedReport, report) || !identical(_listedGoal, goal)) {
      final first = ReportDetailLabels.firstEventDayOf(report, goal.categoryId);
      _listed = first == null
          ? goal.periods
          : [
              for (final period in goal.periods)
                if (!period.end.isBefore(first)) period,
            ];
      _listedReport = report;
      _listedGoal = goal;
    }
    return _listed;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = labels.l10n;
    final target = goal.target;
    final unit = target.kind == TargetKind.maxGap ? null : target.period;
    final tally = report.year?.goalTallies[goal.categoryId];
    // On a year still running the goal's row reads the current period and
    // This year the tally; on a finished one the row is the card's, the
    // tally, and says it alone (D24).
    final running = report.tense == ReportTense.current;
    final year = !running || tally == null || tally.closed == 0
        ? null
        : labels.labels.goalYearWords(goal, tally, report, name: '');
    return LayoutBuilder(
      builder: (context, constraints) {
        final groupWidth = constraints.maxWidth - 2 * RowMetrics.groupInset;
        final scaler = MediaQuery.textScalerOf(context);
        final glyphWidth = ReportDetailScroll.glyphRowTextWidth(
          constraints.maxWidth,
          scaler,
        );
        final nowLines = _nowLines.measure(
          context,
          width: ReportGoalRow.captionWidthOf(groupWidth, scaler),
          subject: (
            locale: l10n.localeName,
            currencySymbol: labels.labels.currencySymbol,
            currencySuffix: labels.labels.currencySuffix,
            goal: goal,
            span: report.span,
            tense: report.tense,
            today: report.today,
            tally: tally,
            showsYearTally: !running,
          ),
          templates: () => ReportGoalRow.captionTemplatesOf(
            goal,
            report,
            labels.labels,
            showsYearTally: !running,
          ),
        );
        return ReportDetailScroll(
          bottomClearance: widget.bottomClearance,
          slivers: [
            SliverToBoxAdapter(
              child: Semantics(
                container: true,
                identifier: SemanticsIds.reportDetailGoalNow,
                child: FormRowGroup(
                  children: [
                    ReportGoalRow(
                      goal: goal,
                      report: report,
                      labels: labels.labels,
                      captionLines: nowLines,
                      showsYearTally: !running,
                    ),
                  ],
                ),
              ),
            ),
            SliverToBoxAdapter(
              child: FormRowGroup(
                children: [
                  ReportDetailReadRow(
                    glyph: Icons.flag_rounded,
                    label: l10n.reportDetailGoal,
                    value: categoryGoalReadBack(l10n, target, goal.measure),
                    captionLines: _readLines(
                      _goalLines,
                      context,
                      glyphWidth,
                      subject: (goal.measure, target.kind, target.period),
                      templates: () => labels.goalTargetTemplates(goal),
                    ),
                    identifier: SemanticsIds.reportDetailGoalTarget,
                  ),
                  if (year != null)
                    ReportDetailReadRow(
                      glyph: Icons.event_available_rounded,
                      label: l10n.reportDetailYearTally,
                      value: year.caption,
                      captionLines: _readLines(
                        _yearLines,
                        context,
                        glyphWidth,
                        subject: year.templates.join('\n'),
                        templates: () => year.templates,
                      ),
                      identifier: SemanticsIds.reportDetailGoalYear,
                    ),
                ],
              ),
            ),
            if (unit == null)
              SliverToBoxAdapter(child: _gapRows(context, glyphWidth))
            else if (_listedPeriods.isNotEmpty)
              ..._periodRows(context, unit, constraints.maxWidth),
            SliverToBoxAdapter(
              child: FormRowGroup(
                trailingGap: false,
                children: [
                  FormActionRow(
                    glyph: Icons.bar_chart_rounded,
                    label: l10n.reportSectionOverTime,
                    identifier: SemanticsIds.reportDetailOverTime,
                    onTap: widget.onOverTime,
                  ),
                  FormActionRow(
                    glyph: Icons.view_list_rounded,
                    label: l10n.reportShowAsList,
                    identifier: SemanticsIds.reportDetailShowList,
                    onTap: widget.onShowList,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// The section label and one row per listed period, oldest first, built
  /// lazily: a day goal over a year is 366 rows.
  List<Widget> _periodRows(
    BuildContext context,
    TargetPeriod unit,
    double maxWidth,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final periods = _listedPeriods;
    final today = report.today;
    final color = CalendarCategories.resolve(goal.categoryId).color;
    final hint = reportDetailHint(labels.labels, opens: true);
    final lines = _periodLines.measure(
      context,
      width: ReportDetailScroll.rowTextWidth(maxWidth),
      subject: (
        locale: labels.l10n.localeName,
        currencySymbol: labels.labels.currencySymbol,
        currencySuffix: labels.labels.currencySuffix,
        measure: goal.measure,
        target: goal.target,
        digits: ReportDetailLabels.goalPeriodDigits(goal),
      ),
      templates: () => labels.goalPeriodTemplates(goal),
    );
    final targetValue = goal.target.value;
    return [
      SliverToBoxAdapter(
        child: FormSectionLabel(text: labels.goalSection(unit)),
      ),
      SliverList.builder(
        itemCount: periods.length,
        itemBuilder: (context, i) {
          final period = periods[i];
          final holdsToday =
              !today.isBefore(period.start) && !today.isAfter(period.end);
          return FormRowShell(
            first: i == 0,
            last: i == periods.length - 1,
            child: FormMeterRow(
              // Named against the goal's whole span, as the spoken label is.
              label: labels.goalPeriodLabel(
                unit,
                period,
                periods: goal.periods,
              ),
              labelColor: holdsToday ? scheme.primary : null,
              labelTrailing: reportLabelEnd(
                state: ReportGoalStateGlyph(period.state),
                opens: true,
              ),
              caption: labels.goalPeriodCaption(goal, period),
              captionLines: lines,
              fraction: (period.value / targetValue).clamp(0.0, 1.0),
              meterColor: color,
              onTap: () => widget.onPeriod(period),
              semanticsLabel: labels.goalPeriodRowSpoken(goal, unit, period),
              semanticsHint: hint,
              identifier: SemanticsIds.reportDetailPeriod(period.start),
            ),
          );
        },
      ),
    ];
  }

  /// A read row's caption lines at [width], from [templates] and never the
  /// row's value; [subject] is what picks the templates besides the
  /// locale and the currency.
  int _readLines(
    ReportDetailCaptionLines lines,
    BuildContext context,
    double width, {
    required Object subject,
    required List<String> Function() templates,
  }) => lines.measure(
    context,
    width: width,
    subject: (
      labels.l10n.localeName,
      labels.labels.currencySymbol,
      labels.labels.currencySuffix,
      subject,
    ),
    templates: templates,
  );

  /// A *max gap* goal's read rows in place of periods: the last kept day
  /// while the fold knows one, the longest gap while there was one. The
  /// limit is the Goal row's own words ("At most 14 days between"), so no
  /// row says it twice.
  Widget _gapRows(BuildContext context, double width) {
    final l10n = labels.l10n;
    final measures = report.measures[goal.categoryId];
    final last = labels.gapLast(goal, measures);
    final longest = labels.gapLongest(measures);
    if (last == null && longest == null) return const SizedBox.shrink();
    return FormRowGroup(
      children: [
        if (last != null)
          ReportDetailReadRow(
            glyph: Icons.history_rounded,
            label: l10n.reportDetailGapLastLabel,
            value: last,
            captionLines: _readLines(
              _lastLines,
              context,
              width,
              subject: 'last',
              templates: labels.gapLastTemplates,
            ),
            identifier: SemanticsIds.reportDetailGapLast,
          ),
        if (longest != null)
          ReportDetailReadRow(
            glyph: Icons.hourglass_empty_rounded,
            label: l10n.reportDetailGapLongestLabel,
            value: longest,
            captionLines: _readLines(
              _longestLines,
              context,
              width,
              subject: 'longest',
              templates: labels.gapLongestTemplates,
            ),
            identifier: SemanticsIds.reportDetailGapLongest,
          ),
      ],
    );
  }
}
