import 'package:material_ui/material_ui.dart';

import '../bloc/calendar_report/report_detail_state.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_icons.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../models/calendar_report.dart';
import '../models/report_breakdown.dart';
import '../utils/report_detail_labels.dart';
import 'event_avatar.dart';
import 'form_rows.dart';
import 'report_detail_cues.dart' show reportDetailHint;
import 'report_detail_scroll.dart';

/// The Over time page's body (`docs/calendar-report-details-spec.md` §6):
/// the Show and By controls, the Total and the Average, one row per period
/// of the span and one per part, then Show as list — as slivers, the period
/// rows built lazily, since a year by weeks is 53 rows.
///
/// It counts nothing: every figure is [state]'s breakdown, which the bloc
/// asked for outside any build. Every row's height comes from templates
/// measured once per width, scale, locale, style, measure and tense, never
/// from a value, so a refold changes the rows' text and not their geometry.
class ReportDetailTimeBody extends StatefulWidget {
  const ReportDetailTimeBody({
    super.key,
    required this.state,
    required this.labels,
    required this.bottomClearance,
    required this.onMeasure,
    required this.onUnit,
    required this.onPeriod,
    required this.onPart,
    required this.onShowList,
  });

  /// The detail bloc's state; its breakdown is non-null.
  final ReportDetailState state;
  final ReportDetailLabels labels;

  /// The larger of the keyboard and the system inset, padded under the
  /// footer.
  final double bottomClearance;

  /// A pick in the Show menu.
  final ValueChanged<ReportBreakdownMeasure> onMeasure;

  /// A pick in the By menu.
  final ValueChanged<ReportTrendUnit> onUnit;

  /// A period row's tap: the overview's list on that period's days; null
  /// draws every period a read row — a scoped page whose list would be
  /// asked for no category, which the overview reads as every category.
  final ValueChanged<ReportBreakdownBucket>? onPeriod;

  /// A part row's tap: the part's own Over time page.
  final ValueChanged<ReportBreakdownPart> onPart;

  /// The footer's Show as list, over the whole span; null disables it, as
  /// [onPeriod] says.
  final VoidCallback? onShowList;

  @override
  State<ReportDetailTimeBody> createState() => _ReportDetailTimeBodyState();
}

class _ReportDetailTimeBodyState extends State<ReportDetailTimeBody> {
  /// The period rows' caption lines.
  final _periodLines = ReportDetailCaptionLines();

  /// The part rows' caption lines, measured at their narrower width.
  final _partLines = ReportDetailCaptionLines();

  /// The Total and the Average rows' caption lines.
  final _totalLines = ReportDetailCaptionLines();
  final _averageLines = ReportDetailCaptionLines();

  ReportDetailLabels get labels => widget.labels;
  ReportBreakdown get breakdown => widget.state.breakdown!;
  ReportBreakdownMeasure get measure => widget.state.effectiveMeasure;

  /// The lines every caption in a list of rows reserves at [width], from
  /// the measure's templates at the page's [digits] (§6.3 "Caption lines",
  /// D22) — one count per list, re-measured only when what the templates
  /// depend on moves.
  int _linesFor(
    ReportDetailCaptionLines lines,
    BuildContext context,
    double width,
    ReportDetailDigits digits,
  ) {
    final tracks = breakdown.total.totals.tracked > 0;
    return lines.measure(
      context,
      width: width,
      subject: (
        locale: labels.l10n.localeName,
        currencySymbol: labels.labels.currencySymbol,
        currencySuffix: labels.labels.currencySuffix,
        measure: measure,
        tense: breakdown.tense,
        tracks: tracks,
        digits: digits,
      ),
      templates: () => labels.captionTemplates(
        measure,
        breakdown.tense,
        tracks: tracks,
        digits: digits,
      ),
    );
  }

  /// Whether [cell] holds anything a list could show under any measure —
  /// counted, ahead or money: a subject whose total holds none is the empty
  /// page (D13), its footer's list disabled.
  static bool _holds(ReportBreakdownCell cell) =>
      cell.hasData(ReportBreakdownMeasure.events) ||
      cell.hasData(ReportBreakdownMeasure.money);

  /// The meter's colour: a category's, an event's category's, `primary`
  /// for the whole report, an area and a tag (§6.3 "Meter").
  Color _subjectColor(ColorScheme scheme) {
    final report = widget.state.shown?.shown;
    return switch (breakdown.scope) {
      ReportScopeCategory(:final categoryId) => CalendarCategories.resolve(
        categoryId,
      ).color,
      ReportScopeEvent(:final eventId) => switch (report?.events[eventId]) {
        final event? => CalendarCategories.resolve(event.categoryId).color,
        null => scheme.primary,
      },
      _ => scheme.primary,
    };
  }

  /// A period's meter: its value against the largest period's, or for the
  /// two shares the share kept of the period's own total.
  double _periodFraction(ReportBreakdownCell cell, int largest) {
    final totals = cell.totals;
    return switch (measure) {
      ReportBreakdownMeasure.attendance =>
        totals.tracked == 0 ? 0 : totals.attended / totals.tracked,
      ReportBreakdownMeasure.tasks =>
        totals.tasksTotal == 0 ? 0 : totals.tasksTicked / totals.tasksTotal,
      _ => largest == 0 ? 0 : cell.valueOf(measure) / largest,
    };
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = labels.l10n;
    final state = widget.state;
    final shown = state.shown;
    final report = shown?.shown;
    final today = shown?.today;
    final total = breakdown.total;
    final empty = !_holds(total);
    final buckets = breakdown.buckets;
    final tense = breakdown.tense;
    final color = _subjectColor(scheme);
    final hint = reportDetailHint(labels.labels, opens: true);
    final parts = empty
        ? const <ReportBreakdownPart>[]
        : _rankedParts(breakdown.parts);
    final partsLabel = switch (breakdown.scope) {
      ReportScopeCategory() || ReportScopeTag() => l10n.reportTileEvents,
      _ => l10n.reportSectionCategories,
    };
    final average = empty ? null : labels.average(breakdown, measure);
    final digits = ReportDetailLabels.digitsOf(breakdown);
    final onPeriod = widget.onPeriod;
    return LayoutBuilder(
      builder: (context, constraints) {
        final periodWidth = ReportDetailScroll.rowTextWidth(
          constraints.maxWidth,
        );
        final periodLines = _linesFor(
          _periodLines,
          context,
          periodWidth,
          digits,
        );
        // The parts' and the summary's captions start after the leading
        // box.
        final glyphWidth = ReportDetailScroll.glyphRowTextWidth(
          constraints.maxWidth,
          MediaQuery.textScalerOf(context),
        );
        final partLines = parts.isEmpty
            ? 1
            : _linesFor(_partLines, context, glyphWidth, digits);
        final tracks = total.totals.tracked > 0;
        final currency = (
          locale: l10n.localeName,
          currencySymbol: labels.labels.currencySymbol,
          currencySuffix: labels.labels.currencySuffix,
        );
        final totalLines = _totalLines.measure(
          context,
          width: glyphWidth,
          subject: (currency, measure, tense, tracks, digits),
          templates: () => labels.totalTemplates(
            measure,
            tense,
            tracks: tracks,
            digits: digits,
          ),
        );
        final averageLines = average == null
            ? 1
            : _averageLines.measure(
                context,
                width: glyphWidth,
                subject: (currency, measure, digits),
                templates: () =>
                    labels.averageTemplates(measure, digits: digits),
              );
        final largestPeriod = buckets.fold(
          0,
          (most, b) =>
              b.cell.valueOf(measure) > most ? b.cell.valueOf(measure) : most,
        );
        final largestPart = parts.isEmpty
            ? 0
            : parts.first.cell.valueOf(measure);
        return ReportDetailScroll(
          bottomClearance: widget.bottomClearance,
          slivers: [
            SliverToBoxAdapter(child: _controls()),
            SliverToBoxAdapter(
              child: empty
                  ? Padding(
                      padding: const EdgeInsets.only(
                        bottom: RowMetrics.groupGap,
                      ),
                      child: Semantics(
                        identifier: SemanticsIds.reportDetailEmpty,
                        child: FormCaption(
                          text: labels.emptyCaption(state.subject, report),
                          padding: FormMetrics.groupCaptionPadding,
                        ),
                      ),
                    )
                  : FormRowGroup(
                      children: [
                        ReportDetailReadRow(
                          glyph: Icons.functions_rounded,
                          label: l10n.reportDetailTotal,
                          value: labels.total(total, measure, tense),
                          captionLines: totalLines,
                          identifier: SemanticsIds.reportDetailTotal,
                        ),
                        if (average != null)
                          ReportDetailReadRow(
                            glyph: Icons.show_chart_rounded,
                            label: l10n.reportDetailAverage,
                            value: average,
                            captionLines: averageLines,
                            identifier: SemanticsIds.reportDetailAverage,
                          ),
                      ],
                    ),
            ),
            // The empty page draws no period rows: a column of "Nothing"
            // under the caption that already said it said nothing more.
            if (!empty) ...[
              SliverToBoxAdapter(
                child: FormSectionLabel(
                  text: labels.unitSection(breakdown.unit),
                ),
              ),
              SliverList.builder(
                itemCount: buckets.length,
                itemBuilder: (context, i) {
                  final bucket = buckets[i];
                  final cell = bucket.cell;
                  final VoidCallback? onTap = switch (onPeriod) {
                    final open? when labels.showsFigure(cell, measure) =>
                      () => open(bucket),
                    _ => null,
                  };
                  final opens = onTap != null;
                  final holdsToday =
                      today != null &&
                      !today.isBefore(bucket.start) &&
                      !today.isAfter(bucket.end);
                  return FormRowShell(
                    first: i == 0,
                    last: i == buckets.length - 1,
                    child: FormMeterRow(
                      label: labels.periodLabel(bucket, breakdown),
                      labelColor: holdsToday ? scheme.primary : null,
                      labelTrailing: opens ? const FormChevron() : null,
                      caption: labels.caption(cell, measure, tense),
                      captionLines: periodLines,
                      fraction: _periodFraction(cell, largestPeriod),
                      meterColor: color,
                      onTap: onTap,
                      semanticsLabel: labels.periodRowSpoken(
                        bucket,
                        breakdown,
                        measure,
                      ),
                      semanticsHint: opens ? hint : null,
                      identifier: SemanticsIds.reportDetailPeriod(bucket.start),
                    ),
                  );
                },
              ),
            ],
            if (parts.isNotEmpty) ...[
              SliverToBoxAdapter(child: FormSectionLabel(text: partsLabel)),
              SliverList.builder(
                itemCount: parts.length,
                itemBuilder: (context, i) => FormRowShell(
                  first: i == 0,
                  last: i == parts.length - 1,
                  child: _partRow(
                    parts[i],
                    report,
                    scheme,
                    lines: partLines,
                    largest: largestPart,
                    hint: hint,
                  ),
                ),
              ),
            ],
            SliverToBoxAdapter(
              child: FormRowGroup(
                trailingGap: false,
                children: [
                  FormActionRow(
                    glyph: Icons.view_list_rounded,
                    label: l10n.reportShowAsList,
                    identifier: SemanticsIds.reportDetailShowList,
                    onTap: empty ? null : widget.onShowList,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  /// The Show row and, while the span offers more than one unit, the By row
  /// (§6.1): a measure the subject has nothing of is disabled where it
  /// stands, never hidden (D4); on the empty page, where no measure has
  /// anything, both rows are disabled where they stand (D23) rather than
  /// opening a menu of disabled items.
  Widget _controls() {
    final l10n = labels.l10n;
    final state = widget.state;
    final units = [
      for (final unit in ReportTrendUnit.values)
        if (breakdown.units.contains(unit)) unit,
    ];
    final live = ReportBreakdownMeasure.values.any(state.offers);
    return FormRowGroup(
      children: [
        FormMenuRow<ReportBreakdownMeasure>(
          glyph: Icons.bar_chart_rounded,
          label: l10n.reportDetailShow,
          value: labels.measureName(measure),
          selected: measure,
          items: [
            for (final item in ReportBreakdownMeasure.values)
              FormMenuItem(
                value: item,
                label: labels.measureName(item),
                identifier: SemanticsIds.reportDetailShowItem(item.name),
                enabled: state.offers(item),
              ),
          ],
          onSelected: live ? widget.onMeasure : null,
          menuWidth: FormMetrics.menuWidth,
          identifier: SemanticsIds.reportDetailShow,
        ),
        if (units.length > 1)
          FormMenuRow<ReportTrendUnit>(
            glyph: Icons.date_range_rounded,
            label: l10n.reportDetailBy,
            value: labels.unitName(breakdown.unit),
            selected: breakdown.unit,
            items: [
              for (final unit in units)
                FormMenuItem(
                  value: unit,
                  label: labels.unitName(unit),
                  identifier: SemanticsIds.reportDetailByItem(unit.name),
                ),
            ],
            onSelected: live ? widget.onUnit : null,
            menuWidth: FormMetrics.menuWidth,
            identifier: SemanticsIds.reportDetailBy,
          ),
      ],
    );
  }

  /// The parts with anything to say under the measure (D21) — "0 of 5
  /// attended" is the row that matters most, an all-missed event stays —
  /// the largest value first; a tie keeps the breakdown's order (the
  /// catalogue's, or the titles').
  List<ReportBreakdownPart> _rankedParts(List<ReportBreakdownPart> parts) {
    final ranked = [
      for (final (i, part) in parts.indexed)
        if (part.cell.hasData(measure)) (i, part),
    ];
    ranked.sort((a, b) {
      final byValue = b.$2.cell
          .valueOf(measure)
          .compareTo(a.$2.cell.valueOf(measure));
      return byValue != 0 ? byValue : a.$1.compareTo(b.$1);
    });
    return [for (final (_, part) in ranked) part];
  }

  Widget _partRow(
    ReportBreakdownPart part,
    CalendarReport? report,
    ColorScheme scheme, {
    required int lines,
    required int largest,
    required String? hint,
  }) {
    final categoryId = part.categoryId;
    final event = categoryId == null ? report?.events[part.eventId] : null;
    final category = CalendarCategories.resolve(
      categoryId ?? event?.categoryId ?? '',
    );
    final icon = event != null
        ? CalendarCategories.iconFor(event)
        : CalendarIcons.forKey(category.iconKey) ?? Icons.event_rounded;
    final name = labels.partName(part, report);
    // The period rows' rule: a part opens where its caption shows a figure.
    final opens = labels.showsFigure(part.cell, measure);
    return FormMeterRow(
      leading: EventAvatar(icon: icon, color: category.color),
      compactLeading: FormGlyph(icon: icon, color: category.color),
      label: name,
      labelTrailing: opens ? const FormChevron() : null,
      caption: labels.caption(part.cell, measure, breakdown.tense),
      captionLines: lines,
      fraction: largest == 0 ? 0 : part.cell.valueOf(measure) / largest,
      meterColor: category.color,
      onTap: opens ? () => widget.onPart(part) : null,
      semanticsLabel: labels.partRowSpoken(
        name,
        part.cell,
        measure,
        breakdown.tense,
      ),
      semanticsHint: opens ? hint : null,
      identifier: SemanticsIds.reportDetailPart(
        categoryId ?? part.eventId ?? '',
      ),
    );
  }
}
