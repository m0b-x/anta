import 'package:material_ui/material_ui.dart';

import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import 'form_rows.dart';
import 'report_category_group.dart'
    show reportCaptionLines, reportCaptionStyleOf;

/// The scroll every Report detail body draws in
/// (`docs/calendar-report-details-spec.md` §5 "Body"): one container node
/// for the QA driver, the groups inset from the page's edges and padded
/// above the larger of the keyboard and the system inset — so the Over
/// time, the Goal and the When pages share one geometry.
class ReportDetailScroll extends StatelessWidget {
  const ReportDetailScroll({
    super.key,
    required this.bottomClearance,
    required this.slivers,
  });

  /// The larger of the keyboard and the system inset, padded under the
  /// last group.
  final double bottomClearance;

  /// The body's groups, top to bottom; long lists as lazily built slivers.
  final List<Widget> slivers;

  /// The width a label-free row's caption wraps at in a body [maxWidth]
  /// wide: the group's, less the row's own start and end padding.
  static double rowTextWidth(double maxWidth) =>
      maxWidth -
      2 * RowMetrics.groupInset -
      RowMetrics.groupInset -
      FormMetrics.rowEndPadding;

  /// [rowTextWidth] for a row with a glyph in its leading box — a part row,
  /// a [ReportDetailReadRow] — which narrows at a large scale as
  /// [FormMeterRow]'s own rule says.
  static double glyphRowTextWidth(double maxWidth, TextScaler scaler) =>
      rowTextWidth(maxWidth) -
      (FormMeterRow.isCompact(scaler)
          ? RowMetrics.glyphSize
          : FormMetrics.rowLeadingSize) -
      FormMetrics.gap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      identifier: SemanticsIds.reportDetailBody,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.only(
              left: RowMetrics.groupInset,
              right: RowMetrics.groupInset,
              top: FormMetrics.bodyTop,
              bottom: FormMetrics.bodyBottom + bottomClearance,
            ),
            sliver: SliverMainAxisGroup(slivers: slivers),
          ),
        ],
      ),
    );
  }
}

/// A detail page's read row — Total, Average, Goal, This year, Last time,
/// Longest gap — drawn as the Records card's row: [glyph] in the leading
/// box, [label] over [value] on [captionLines] lines that the caller
/// measured from templates at [ReportDetailScroll.glyphRowTextWidth]. A
/// label–value pair dropped its value under the label when it did not
/// fit, so one step to a longer figure moved every row below it; this row
/// has one height per width, scale, locale and set of templates.
class ReportDetailReadRow extends StatelessWidget {
  const ReportDetailReadRow({
    super.key,
    required this.glyph,
    required this.label,
    required this.value,
    required this.captionLines,
    required this.identifier,
  });

  /// Names the field, never the value.
  final IconData glyph;
  final String label;
  final String value;

  /// The lines [value] is laid out on; from templates, never from [value].
  final int captionLines;
  final String identifier;

  @override
  Widget build(BuildContext context) {
    final icon = FormGlyph(
      icon: glyph,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return FormMeterRow(
      leading: icon,
      compactLeading: icon,
      label: label,
      caption: value,
      captionLines: captionLines,
      onTap: null,
      semanticsLabel: AppLocalizations.of(
        context,
      )!.reportDetailPeriodSpoken(label, value),
      identifier: identifier,
    );
  }
}

/// The caption lines one list of detail rows reserves, from its templates
/// and never its values, kept by the body that draws the list: re-measured
/// only when the width, the scale, the caption's style, the direction or
/// the [measure] call's `subject` — the locale, the currency and whatever
/// else picks the templates — moves, so a refold or a rebuild lays nothing
/// out.
class ReportDetailCaptionLines {
  ({Object key, int lines})? _kept;

  static int _measurements = 0;

  /// How many template sets the detail bodies have laid out — the misses of
  /// every memo of this kind — so a test can pin that a rebuild, a new
  /// detail state or a keyboard inset lays out none.
  @visibleForTesting
  static int get measurementCount => _measurements;

  /// The lines the widest of [templates] wraps to at [width] in
  /// [context]'s caption style.
  int measure(
    BuildContext context, {
    required double width,
    required Object subject,
    required List<String> Function() templates,
  }) {
    final style = reportCaptionStyleOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final key = (
      width: width,
      scaler: scaler,
      style: style,
      direction: direction,
      subject: subject,
    );
    final kept = _kept;
    if (kept != null && kept.key == key) return kept.lines;
    _measurements++;
    final lines = reportCaptionLines(
      templates(),
      style: style,
      scaler: scaler,
      direction: direction,
      width: width,
    );
    _kept = (key: key, lines: lines);
    return lines;
  }
}
