/// The report's analytics cards (S4, `docs/calendar-analytics-specs/
/// s4-design-spec.md` §2.2–2.4): Goals, Insights and Due soon, the three
/// cards a profiled selection puts above Totals, and S5's Balance below
/// them. One file for the cards (V): they share the row primitive's fields,
/// the template rule and the page's slot shape. Each card draws no section
/// label of its own — the page sets `FormSectionLabel` above it — and is
/// absent when it has nothing to show.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/analytics_metrics.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_icons.dart';
import '../constants/category_kinds.dart';
import '../constants/report_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_report.dart';
import '../models/date_range.dart';
import '../utils/report_labels.dart';
import 'event_avatar.dart';
import 'form_rows.dart';
import 'report_category_group.dart';
import 'report_detail_cues.dart';
import 'report_group_stack.dart';

/// The Goals card (§2.2): one [FormMeterRow] per [CalendarReport.goals], in
/// the model's order — the category's avatar and name, the state glyph at
/// the label line's end, the read-back caption and a meter in the
/// category's colour.
///
/// A row's caption lines are decided by templates (D): every state sentence
/// its goal can show, figures written in eights, laid out at the caption's
/// width, scale and locale. The row keeps that many lines whatever the
/// value, so a refold never moves the card under the finger.
class ReportGoalsCard extends StatefulWidget {
  const ReportGoalsCard({
    super.key,
    required this.report,
    required this.labels,
    this.onGoalTap,
  });

  /// The report whose [CalendarReport.goals] the card draws; its tense,
  /// span and today decide which period each row reads.
  final CalendarReport report;

  /// The page's words, built once per build, so the card's captions and
  /// templates use the same formatters as the band and the Totals tiles.
  final ReportLabels labels;

  /// A row's tap: the surface opens the goal's page (the details record's
  /// D14). Every row answers it, whether or not its category has a group,
  /// since a goal's page always has something to show. Null draws read rows
  /// with no chevron — the guide's stage, which has no page to open (D15).
  final ValueChanged<ReportGoal>? onGoalTap;

  @override
  State<ReportGoalsCard> createState() => _ReportGoalsCardState();
}

/// A goal's state as its glyph shows it (§2.2's glyph table): the shape
/// and the spoken word carry the state, the colour only follows it, and
/// nothing is `error` red (K — pace, not scolding).
enum _GoalGlyph {
  met(Icons.check_circle_rounded),
  pace(Icons.timelapse_rounded),
  behind(Icons.hourglass_bottom_rounded),
  alarm(Icons.error_outline_rounded),
  idle(Icons.radio_button_unchecked_rounded);

  const _GoalGlyph(this.icon);

  /// The glyph of one period in [state]: the mapping the card's glyph
  /// applies to the period its caption reads.
  static _GoalGlyph ofState(GoalState state) => switch (state) {
    GoalState.met => _GoalGlyph.met,
    GoalState.onPace => _GoalGlyph.pace,
    GoalState.behind => _GoalGlyph.behind,
    GoalState.over || GoalState.missed => _GoalGlyph.alarm,
    GoalState.notDue || GoalState.future => _GoalGlyph.idle,
  };

  final IconData icon;

  Color colorIn(ColorScheme scheme) => switch (this) {
    _GoalGlyph.met => scheme.primary,
    _GoalGlyph.alarm => scheme.onSurface,
    _GoalGlyph.pace ||
    _GoalGlyph.behind ||
    _GoalGlyph.idle => scheme.onSurfaceVariant,
  };
}

/// The state glyph of one goal period in [state] — the icon and the colour
/// role the Goals card's glyph takes for a period in that state — so a
/// goal's page marks its period rows with the card's own mapping, never a
/// copy of it.
class ReportGoalStateGlyph extends StatelessWidget {
  const ReportGoalStateGlyph(this.state, {super.key});

  /// The period's state the glyph shows.
  final GoalState state;

  @override
  Widget build(BuildContext context) {
    final glyph = _GoalGlyph.ofState(state);
    return FormTrailingGlyph(
      icon: glyph.icon,
      color: glyph.colorIn(Theme.of(context).colorScheme),
    );
  }
}

class _ReportGoalsCardState extends State<ReportGoalsCard> {
  /// What [_lines] was measured at; a change of width, scale, locale,
  /// currency, style or day measures every row again — a budget's templates
  /// carry the symbol, so a currency changed in settings can rewrap them,
  /// and which periods have closed decides a goal's template set.
  ({
    double width,
    TextScaler scaler,
    String locale,
    String currencySymbol,
    bool currencySuffix,
    TextStyle style,
    TextDirection direction,
    DateRange span,
    ReportTense tense,
    DateTime today,
  })?
  _linesKey;

  /// Each shown goal's caption lines, kept for the goals of the last build
  /// only, so the cache never outgrows the card.
  Map<ReportGoal, int> _lines = const {};

  CalendarReport get report => widget.report;
  ReportLabels get labels => widget.labels;

  @override
  Widget build(BuildContext context) {
    final goals = report.goals;
    if (goals.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final lines = _captionLinesFor(context, constraints.maxWidth);
        final onGoalTap = widget.onGoalTap;
        return FormRowGroup(
          trailingGap: false,
          children: [
            for (final goal in goals)
              ReportGoalRow(
                goal: goal,
                report: report,
                labels: labels,
                captionLines: lines[goal] ?? 1,
                onTap: onGoalTap == null ? null : () => onGoalTap(goal),
              ),
          ],
        );
      },
    );
  }

  /// Every goal's caption lines at [cardWidth]: the most any of its
  /// templates wraps to at the caption's width.
  Map<ReportGoal, int> _captionLinesFor(
    BuildContext context,
    double cardWidth,
  ) {
    final style = reportCaptionStyleOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final width = ReportGoalRow.captionWidthOf(cardWidth, scaler);
    final key = (
      width: width,
      scaler: scaler,
      locale: labels.l10n.localeName,
      currencySymbol: labels.currencySymbol,
      currencySuffix: labels.currencySuffix,
      style: style,
      direction: direction,
      span: report.span,
      tense: report.tense,
      today: report.today,
    );
    final previous = key == _linesKey ? _lines : const <ReportGoal, int>{};
    _linesKey = key;
    return _lines = {
      for (final goal in report.goals)
        goal:
            previous[goal] ??
            ReportGoalRow._measure(
              goal,
              report,
              labels,
              style: style,
              scaler: scaler,
              direction: direction,
              width: width,
            ),
    };
  }
}

/// One goal's row as the Goals card draws it (§2.2) — the category's avatar
/// and name, the state glyph at the label line's end, the read-back caption
/// and a meter in the category's colour — public so a goal's page draws
/// its "Now" row from this one source (the details spec §7).
///
/// [captionLines] comes from [captionLinesAt], the card's own measuring.
/// A row with [onTap] ends its name line in the chevron after the state
/// glyph, which takes no caption width, so the count is the same either way.
class ReportGoalRow extends FormDividedRow {
  const ReportGoalRow({
    super.key,
    required this.goal,
    required this.report,
    required this.labels,
    required this.captionLines,
    this.onTap,
    this.showsYearTally = true,
  });

  /// Whether the whole year's tally may take the caption, as the Goals card
  /// reads it. The Goal page turns it off on a year still running, where
  /// its This year row says the tally and this row the current period
  /// (D24); a row with it off reads the period whatever the report holds.
  final bool showsYearTally;

  /// The goal the row reads.
  final ReportGoal goal;

  /// The report [goal] was folded in; its tense, span and today decide
  /// which period the row reads.
  final CalendarReport report;

  /// The page's words, built once per build.
  final ReportLabels labels;

  /// The caption's reserved lines, from [captionLinesAt] at the row's width.
  final int captionLines;

  /// Opens the goal's page; null draws the read row — the state glyph and
  /// no chevron, no button in its semantics.
  final VoidCallback? onTap;

  /// The lines [goal]'s caption reserves in a row [width] wide: the most
  /// any of its templates wraps to at the caption's width, at [context]'s
  /// scale, style and direction — what the card measures for each row;
  /// [showsYearTally] as the row's own.
  static int captionLinesAt(
    BuildContext context, {
    required ReportGoal goal,
    required CalendarReport report,
    required ReportLabels labels,
    required double width,
    bool showsYearTally = true,
  }) {
    final scaler = MediaQuery.textScalerOf(context);
    return _measure(
      goal,
      report,
      labels,
      style: reportCaptionStyleOf(context),
      scaler: scaler,
      direction: Directionality.of(context),
      width: captionWidthOf(width, scaler),
      showsYearTally: showsYearTally,
    );
  }

  /// The templates [captionLinesAt] measures for [goal]: the year words'
  /// while the tally takes the caption, else the period's — public so a
  /// surface that keeps its own memo (the Goal page) measures the same
  /// sentences.
  static List<String> captionTemplatesOf(
    ReportGoal goal,
    CalendarReport report,
    ReportLabels labels, {
    bool showsYearTally = true,
  }) {
    final tally = showsYearTally ? _tallyOf(goal, report) : null;
    return tally == null
        ? labels.goalTemplates(goal, report)
        : labels.goalYearWords(goal, tally, report, name: '').templates;
  }

  /// The caption's width in a row [rowWidth] wide: from the text column's
  /// start to the row's end; the leading box narrows at a large scale, as
  /// the row's own rule says.
  static double captionWidthOf(double rowWidth, TextScaler scaler) {
    final leading = FormMeterRow.isCompact(scaler)
        ? RowMetrics.glyphSize
        : FormMetrics.rowLeadingSize;
    return rowWidth -
        RowMetrics.groupInset -
        leading -
        FormMetrics.gap -
        FormMetrics.rowEndPadding;
  }

  /// [goal]'s caption lines at the caption's [width].
  static int _measure(
    ReportGoal goal,
    CalendarReport report,
    ReportLabels labels, {
    required TextStyle style,
    required TextScaler scaler,
    required TextDirection direction,
    required double width,
    bool showsYearTally = true,
  }) {
    return reportCaptionLines(
      captionTemplatesOf(goal, report, labels, showsYearTally: showsYearTally),
      style: style,
      scaler: scaler,
      direction: direction,
      width: width,
    );
  }

  /// [goal]'s whole-year tally once one of its periods has closed.
  static ReportGoalTally? _tallyOf(ReportGoal goal, CalendarReport report) {
    final tally = report.year?.goalTallies[goal.categoryId];
    return tally == null || tally.closed == 0 ? null : tally;
  }

  @override
  double get dividerIndent => FormMetrics.dividerIndentTitle;

  @override
  double dividerIndentIn(BuildContext context) =>
      FormMeterRow.isCompact(MediaQuery.textScalerOf(context))
      ? RowMetrics.dividerIndentWithGlyph
      : FormMetrics.dividerIndentTitle;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final category = CalendarCategories.resolve(goal.categoryId);
    final name = CalendarCategories.labelOf(category, labels.l10n);
    final icon = CalendarIcons.forKey(category.iconKey) ?? Icons.event_rounded;
    final glyph = _glyphOf();
    final year = _yearWords(name: name);
    return FormMeterRow(
      leading: EventAvatar(icon: icon, color: category.color),
      compactLeading: FormGlyph(icon: icon, color: category.color),
      label: name,
      labelTrailing: reportLabelEnd(
        state: FormTrailingGlyph(
          icon: glyph.icon,
          color: glyph.colorIn(scheme),
        ),
        opens: onTap != null,
      ),
      caption: year?.caption ?? labels.goalCaption(goal, report),
      captionLines: captionLines,
      fraction: _fractionOf(),
      // The category's colour in every state (C): the glyph says the state.
      meterColor: category.color,
      onTap: onTap,
      semanticsLabel: year?.spoken ?? labels.goalSpoken(name, goal, report),
      semanticsHint: reportDetailHint(labels, opens: onTap != null),
      identifier: SemanticsIds.reportGoal(goal.categoryId),
    );
  }

  /// A periodic goal's whole-year reading (S6 §2.4, B) — "41 of 52 weeks
  /// met · longest streak 11" — or null where the report holds no tally
  /// for it: any span but a whole year, a year-period goal, a gap goal —
  /// or none of its periods has closed yet, where "0 of 0 weeks met" would
  /// say nothing and the current period's reading still does.
  ({String caption, List<String> templates, String spoken})? _yearWords({
    required String name,
  }) {
    final tally = _yearTally();
    if (tally == null) return null;
    return labels.goalYearWords(goal, tally, report, name: name);
  }

  /// [goal]'s whole-year tally once one of its periods has closed, while
  /// [showsYearTally] lets it take the caption.
  ReportGoalTally? _yearTally() =>
      showsYearTally ? _tallyOf(goal, report) : null;

  /// The closed periods a past span of several counts met (F), or null
  /// where the caption reads one period — the labels' own condition, so the
  /// glyph and the meter count what "3 of 4 weeks met" counts.
  List<ReportGoalPeriod>? _periodsMetReading() {
    if (report.tense != ReportTense.past || goal.periods.length < 2) {
      return null;
    }
    final closed = ReportLabels.closedPeriods(goal, report);
    return closed.isEmpty ? null : closed;
  }

  /// The glyph of the state the caption reads: the period
  /// [ReportLabels.goalPeriod] picks — an open one in a past span reads its
  /// pace — or, for a past span of several, its closed periods: all met is
  /// met, some is pace (a partial result is not a failure, C), none is the
  /// alarm.
  _GoalGlyph _glyphOf() {
    if (goal.target.kind == TargetKind.maxGap) {
      return switch (goal.gap?.state) {
        null => _GoalGlyph.idle,
        GapState.within => _GoalGlyph.pace,
        GapState.due => _GoalGlyph.behind,
        GapState.overdue => _GoalGlyph.alarm,
      };
    }
    if (_periodsMetReading() case final closed?) {
      final met = closed.where((p) => p.state == GoalState.met).length;
      if (met == closed.length) return _GoalGlyph.met;
      return met > 0 ? _GoalGlyph.pace : _GoalGlyph.alarm;
    }
    final period = ReportLabels.goalPeriod(goal, report);
    if (period == null) return _GoalGlyph.idle;
    return _GoalGlyph.ofState(period.state);
  }

  /// The meter's share, from the period the caption reads: its value of
  /// the target; a gap's days of its limit; a past span of several periods,
  /// the closed periods met of those closed, as the caption's "3 of 4 weeks
  /// met" counts them — a period still open is not yet a result; a whole
  /// year's tally, the same share of the year.
  double _fractionOf() {
    double share(int part, int whole) =>
        whole <= 0 ? 0 : (part / whole).clamp(0.0, 1.0);
    if (_yearTally() case final tally?) {
      return share(tally.met, tally.closed);
    }
    if (goal.target.kind == TargetKind.maxGap) {
      final gap = goal.gap;
      return gap == null ? 0 : share(gap.daysSince, gap.limit);
    }
    if (_periodsMetReading() case final closed?) {
      final met = closed.where((p) => p.state == GoalState.met).length;
      return share(met, closed.length);
    }
    final period = ReportLabels.goalPeriod(goal, report);
    return period == null ? 0 : share(period.value, goal.target.value);
  }
}

/// The Insights card (§2.3): one [FormPickerRow] per insight, in rank
/// order — the severity glyph in the leading box, the subject as the label
/// and the finding's detail as a caption of up to
/// [ReportMetrics.insightCaptionMaxLines] lines (I).
///
/// A row's height follows its sentence, so the page anchors this card on a
/// refold (R) rather than the card reserving lines.
class ReportInsightsCard extends StatelessWidget {
  const ReportInsightsCard({
    super.key,
    required this.insights,
    required this.report,
    required this.labels,
    required this.weekStart,
    this.onInsightTap,
    this.canTap,
  });

  /// The insights the page keeps, ranked: [CalendarReport.insights] less
  /// those the Goals or Due soon card already shows (H). The card draws the
  /// first [AnalyticsMetrics.insightsOnPage].
  final List<ReportInsight> insights;

  /// The report the insights fired on; its goals, tags and events word the
  /// sentences.
  final CalendarReport report;

  /// The page's words, built once per build.
  final ReportLabels labels;

  /// The app's week start, which places a weekday insight's days: the
  /// report counts from it but does not carry it.
  final CalendarWeekStart weekStart;

  /// A row's tap: the page takes it to the insight's [ReportInsight.target].
  /// Null draws read rows.
  final ValueChanged<ReportInsight>? onInsightTap;

  /// Whether an insight's row answers [onInsightTap]: false where its
  /// target cannot be reached — no group, no day — which leaves the row with
  /// no tap. Null taps every row.
  final bool Function(ReportInsight insight)? canTap;

  @override
  Widget build(BuildContext context) {
    if (insights.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final shown = insights.take(AnalyticsMetrics.insightsOnPage);
    return FormRowGroup(
      trailingGap: false,
      children: [
        for (final (rank, insight) in shown.indexed)
          _row(scheme, rank, insight),
      ],
    );
  }

  Widget _row(ColorScheme scheme, int rank, ReportInsight insight) {
    final category = labels.insightCategory(insight);
    final onInsightTap = canTap?.call(insight) ?? true
        ? this.onInsightTap
        : null;
    return FormPickerRow(
      leading: _LeadingGlyph(
        icon: _severityIcon(insight.severity),
        // The shape carries the severity (J); only "act now" is louder.
        color: insight.severity >= 3
            ? scheme.onSurface
            : scheme.onSurfaceVariant,
      ),
      label: labels.insightSubject(insight, report, category: category),
      caption: labels.insightDetail(
        insight,
        report,
        category: category,
        weekStart: weekStart,
      ),
      captionMaxLines: ReportMetrics.insightCaptionMaxLines,
      singleLine: true,
      showChevron: false,
      onTap: onInsightTap == null ? null : () => onInsightTap(insight),
      semanticsLabel: labels.insightSpoken(
        insight,
        report,
        category: category,
        weekStart: weekStart,
      ),
      identifier: SemanticsIds.reportInsight(rank),
    );
  }

  /// The severity's glyph (J), as [ReportLabels.insightSeverityWord] words
  /// it: 3 act now, 2 worth a look, 1 worth knowing, 0 a fact.
  static IconData _severityIcon(int severity) => switch (severity) {
    >= 3 => Icons.error_outline_rounded,
    2 => Icons.flag_outlined,
    1 => Icons.lightbulb_outline_rounded,
    _ => Icons.info_outline_rounded,
  };
}

/// The Due soon card (§2.4): one [FormPickerRow] per [CalendarReport.dueSoon]
/// row, in the model's order — the state glyph in the leading box, the
/// event's title and a one-line phrase (K). Past
/// [AnalyticsMetrics.dueSoonRows] a disclosure row expands the card in
/// place (L) and folds it back.
///
/// Stateful the way [ReportGroupStack] is: the expansion lives in the
/// surface's [ReportGroupFolds], read and written here, so it survives the
/// card's rebuilds for the visit.
class ReportDueSoonCard extends StatefulWidget {
  const ReportDueSoonCard({
    super.key,
    required this.report,
    required this.labels,
    required this.folds,
    this.onDueTap,
    this.onShrink,
    this.scroll,
  });

  /// The report whose [CalendarReport.dueSoon] rows the card draws.
  final CalendarReport report;

  /// The page's words, built once per build.
  final ReportLabels labels;

  /// The surface's fold state; the card's expansion is kept there.
  final ReportGroupFolds folds;

  /// A row's tap (M): the page opens the event on the row's day. Null draws
  /// read rows.
  final ValueChanged<ReportDueRow>? onDueTap;

  /// Called before "Show less" folds the card, as [ReportGroupStack] calls
  /// its own: the surface arms its [EndSlackSliver] there, for a card
  /// folded at the scroll's end.
  final VoidCallback? onShrink;

  /// The surface's one scroll, which "Show less" moves back by the rows
  /// that leave so "n more" stays under the finger, as a group's does (S);
  /// null moves nothing.
  final ScrollController? scroll;

  @override
  State<ReportDueSoonCard> createState() => _ReportDueSoonCardState();
}

class _ReportDueSoonCardState extends State<ReportDueSoonCard> {
  /// The first row "Show less" folds away and the disclosure row: the
  /// extent between their tops is what leaves, dividers included, and the
  /// folded disclosure takes the first one's place.
  final GlobalKey _firstFolded = GlobalKey();
  final GlobalKey _disclosureKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    final rows = widget.report.dueSoon;
    if (rows.isEmpty) return const SizedBox.shrink();
    final scheme = Theme.of(context).colorScheme;
    final capped = rows.length > AnalyticsMetrics.dueSoonRows;
    final expanded = capped && widget.folds.isDueSoonExpanded;
    final shown = capped && !expanded
        ? rows.take(AnalyticsMetrics.dueSoonRows)
        : rows;
    return FormRowGroup(
      trailingGap: false,
      children: [
        for (final (index, row) in shown.indexed)
          _row(
            scheme,
            row,
            key: expanded && index == AnalyticsMetrics.dueSoonRows
                ? _firstFolded
                : null,
          ),
        if (capped) _disclosure(rows.length, expanded),
      ],
    );
  }

  Widget _row(ColorScheme scheme, ReportDueRow row, {Key? key}) {
    final report = widget.report;
    final labels = widget.labels;
    final title = report.events[row.eventId]?.title ?? row.eventId;
    final onDueTap = widget.onDueTap;
    return FormPickerRow(
      key: key,
      leading: _LeadingGlyph(
        icon: _stateIcon(row.state),
        // The shape carries the state; what is past its day is louder.
        color: switch (row.state) {
          ReportDueState.overdue || ReportDueState.unmarked => scheme.onSurface,
          ReportDueState.due ||
          ReportDueState.upcoming => scheme.onSurfaceVariant,
        },
      ),
      label: title,
      caption: labels.dueCaption(row, report),
      captionMaxLines: 1,
      singleLine: true,
      showChevron: false,
      onTap: onDueTap == null ? null : () => onDueTap(row),
      semanticsLabel: labels.dueSpoken(title, row, report),
      identifier: SemanticsIds.reportDue(row.eventId, row.day),
    );
  }

  static IconData _stateIcon(ReportDueState state) => switch (state) {
    ReportDueState.overdue => Icons.error_outline_rounded,
    ReportDueState.due => Icons.hourglass_bottom_rounded,
    ReportDueState.unmarked => Icons.radio_button_unchecked_rounded,
    ReportDueState.upcoming => Icons.schedule_rounded,
  };

  /// "n more ▾" under the first rows, "Show less ▴" under every row — one
  /// id both ways.
  Widget _disclosure(int length, bool expanded) {
    final l10n = widget.labels.l10n;
    final section = l10n.reportSectionDueSoon;
    if (expanded) {
      return FormActionRow.disclosure(
        key: _disclosureKey,
        glyph: Icons.expand_less_rounded,
        label: l10n.reportGroupLess,
        onTap: _toggle,
        expanded: true,
        semanticsLabel: l10n.reportGroupLessSpoken(section),
        identifier: SemanticsIds.reportDueMore,
      );
    }
    final more = length - AnalyticsMetrics.dueSoonRows;
    return FormActionRow.disclosure(
      key: _disclosureKey,
      glyph: Icons.expand_more_rounded,
      label: l10n.reportGroupMore(more),
      onTap: _toggle,
      expanded: false,
      semanticsLabel: l10n.reportGroupMoreSpoken(more, section),
      identifier: SemanticsIds.reportDueMore,
    );
  }

  void _toggle() {
    final folds = widget.folds;
    final expanded = folds.isDueSoonExpanded;
    // Expanding grows the card below the finger and moves nothing above it.
    if (expanded) {
      foldBackInPlace(
        widget.scroll,
        onShrink: widget.onShrink,
        extent: () {
          final first = _firstFolded.currentContext?.findRenderObject();
          final disclosure = _disclosureKey.currentContext?.findRenderObject();
          if (first is! RenderBox || disclosure is! RenderBox) return null;
          return disclosure.localToGlobal(Offset.zero).dy -
              first.localToGlobal(Offset.zero).dy;
        },
      );
    }
    setState(() => folds.setDueSoonExpanded(!expanded));
  }
}

/// The Balance card (S5 §2.4): one [FormMeterRow] per life area of
/// [CalendarReport.balance], the most hours first and ties in [LifeArea]'s
/// order (E) — the area's glyph, its name, "38 h · 67 %" of the hours the
/// card shows and a meter in `primary` against the largest area, since an
/// area has no colour of its own. An area has no group to open; a row opens
/// the area's Over time page when [onAreaTap] is wired. Absent under
/// [AnalyticsMetrics.balanceMinAreas] areas, where one area would only read
/// 100 % of itself. With [CalendarReport.balanceLastYear] the rows read last
/// year beside this span instead of the share (S6 §2.5).
class ReportBalanceCard extends StatelessWidget {
  const ReportBalanceCard({
    super.key,
    required this.report,
    required this.labels,
    this.onAreaTap,
  });

  /// The report whose [CalendarReport.balance] the card draws.
  final CalendarReport report;

  /// The page's words, built once per build.
  final ReportLabels labels;

  /// A row's tap, with its area: the surface opens the area's hours over
  /// time (the details record's §5.1). Null draws read rows with no
  /// chevron, as the guide's stage does (D15).
  final ValueChanged<LifeArea>? onAreaTap;

  /// [area]'s tap, or null on a read card.
  VoidCallback? _tapOf(LifeArea area) => switch (onAreaTap) {
    final onAreaTap? => () => onAreaTap(area),
    null => null,
  };

  @override
  Widget build(BuildContext context) {
    final rows = report.balanceRows();
    if (report.balanceLastYear case final lastYear?) {
      return _withLastYear(context, rows, report.balance, lastYear);
    }
    if (rows.length < AnalyticsMetrics.balanceMinAreas) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    // Shared out once over the shown order, so the rows sum to 100.
    final shares = ReportLabels.shares([for (final row in rows) row.minutes]);
    final largest = rows.first.minutes;
    return FormRowGroup(
      trailingGap: false,
      children: [
        for (final (i, (:area, :minutes, lastYear: _)) in rows.indexed)
          _row(scheme, area, minutes, percent: shares[i], largest: largest),
      ],
    );
  }

  Widget _row(
    ColorScheme scheme,
    LifeArea area,
    int minutes, {
    required int percent,
    required int largest,
  }) {
    final words = labels.balanceWords(area, minutes, percent: percent);
    return FormMeterRow(
      leading: _LeadingGlyph(
        icon: CalendarIcons.areaIcon(area),
        color: scheme.onSurfaceVariant,
      ),
      label: labels.areaName(area),
      labelTrailing: reportLabelEnd(opens: onAreaTap != null),
      caption: words.caption,
      fraction: largest > 0 ? minutes / largest : 0,
      onTap: _tapOf(area),
      semanticsLabel: words.spoken,
      semanticsHint: reportDetailHint(labels, opens: onAreaTap != null),
      identifier: SemanticsIds.reportBalance(area.name),
    );
  }

  /// Balance under Compare: Same period last year (S6 §2.5, G): the areas
  /// of both spans, by this span's hours, then last span's, then
  /// [LifeArea]'s order; each meter and its last-year marker against the
  /// most hours either span holds, so a marker never clips, and none where
  /// the area had no time last year; "1,720 h · last year 1,650 h" in place
  /// of the share, on the lines its template wraps to (S4 D), measured as
  /// the caption draws it.
  Widget _withLastYear(
    BuildContext context,
    List<({LifeArea area, int minutes, int lastYear})> rows,
    Map<LifeArea, int> balance,
    Map<LifeArea, int> lastYear,
  ) {
    if (rows.length < AnalyticsMetrics.balanceMinAreas) {
      return const SizedBox.shrink();
    }
    final scale = [...balance.values, ...lastYear.values].fold(0, math.max);
    double share(int minutes) => scale > 0 ? minutes / scale : 0;
    final scheme = Theme.of(context).colorScheme;
    final style = reportCaptionStyleOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final width =
            constraints.maxWidth -
            RowMetrics.groupInset -
            FormMetrics.rowLeadingSize -
            FormMetrics.gap -
            FormMetrics.rowEndPadding;
        return FormRowGroup(
          trailingGap: false,
          children: [
            for (final row in rows)
              _lastYearRow(
                scheme,
                row.area,
                row.minutes,
                row.lastYear,
                share: share,
                lines: (templates) => reportCaptionLines(
                  templates,
                  style: style,
                  scaler: scaler,
                  direction: direction,
                  width: width,
                ),
              ),
          ],
        );
      },
    );
  }

  Widget _lastYearRow(
    ColorScheme scheme,
    LifeArea area,
    int minutes,
    int lastYearMinutes, {
    required double Function(int minutes) share,
    required int Function(List<String> templates) lines,
  }) {
    final words = labels.balanceLastYearWords(area, minutes, lastYearMinutes);
    return FormMeterRow(
      leading: _LeadingGlyph(
        icon: CalendarIcons.areaIcon(area),
        color: scheme.onSurfaceVariant,
      ),
      label: labels.areaName(area),
      labelTrailing: reportLabelEnd(opens: onAreaTap != null),
      caption: words.caption,
      captionLines: lines(words.templates),
      fraction: share(minutes),
      // No time last year draws no marker: a tick at the track's start
      // would read as a real "0".
      marker: lastYearMinutes > 0 ? share(lastYearMinutes) : null,
      onTap: _tapOf(area),
      semanticsLabel: words.spoken,
      semanticsHint: reportDetailHint(labels, opens: onAreaTap != null),
      identifier: SemanticsIds.reportBalance(area.name),
    );
  }
}

/// A row's glyph centred in the [FormMetrics.rowLeadingSize] box, so the
/// text starts where every report row's does (I).
class _LeadingGlyph extends StatelessWidget {
  const _LeadingGlyph({required this.icon, required this.color});

  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: FormMetrics.rowLeadingSize,
    child: Center(
      child: FormGlyph(icon: icon, color: color),
    ),
  );
}
