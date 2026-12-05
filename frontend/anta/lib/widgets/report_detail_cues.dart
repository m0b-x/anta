import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:material_ui/material_ui.dart';

import '../constants/report_metrics.dart';
import '../utils/report_labels.dart';
import 'form_rows.dart';

/// What ends a report row's name line (the details spec §2): the row's
/// [state] glyph, the chevron of a row that [opens] a page, both with
/// [ReportMetrics.cueGap] between them, or nothing — a [FormMeterRow]'s
/// `labelTrailing`.
///
/// The cue rides the name line and never a trailing column: a column was
/// measured to take a caption line from the Goals rows and to shorten every
/// meter and strip, and a row's height must not depend on whether it opens.
/// One builder, so the report's cards and its detail pages draw the cue the
/// same way.
Widget? reportLabelEnd({Widget? state, required bool opens}) {
  if (!opens) return state;
  if (state == null) return const FormChevron();
  return Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      state,
      const SizedBox(width: ReportMetrics.cueGap),
      const FormChevron(),
    ],
  );
}

/// The spoken hint of a report surface that [opens] a detail (the details
/// spec's M): the button role alone does not say that a page opens. Android
/// only, the header menus' gate — elsewhere the role is the cue.
String? reportDetailHint(ReportLabels labels, {required bool opens}) =>
    opens && defaultTargetPlatform == TargetPlatform.android
    ? labels.l10n.reportDetailOpensHint
    : null;

/// The chevron centred on a text line [lineHeight] tall, from a box that
/// adds no height — a Totals tile's label line, the Over time card's top
/// row. A box one scaled line tall measured a fraction of a dp over the
/// laid-out line at 1.3, which a card of tile rows summed to 2 dp; this one
/// lays out at no height and paints over the line beside it.
class ReportLineChevron extends StatelessWidget {
  const ReportLineChevron({super.key, required this.lineHeight});

  /// The height of the line the chevron is centred on, already scaled.
  final double lineHeight;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: FormMetrics.chevronSize,
    height: 0,
    child: OverflowBox(
      alignment: Alignment.topCenter,
      maxHeight: lineHeight,
      child: SizedBox(
        height: lineHeight,
        child: const Center(child: FormChevron()),
      ),
    ),
  );
}

/// The When card's last line when the card opens a detail (the details spec
/// §3): the [caption] ending in the chevron on its last line — the heatmap's
/// first row is pinned to the card's top, so the caption's line is the one
/// with room — or, with no caption, a line one caption line tall holding the
/// chevron alone (L), so a caption-less card still says it opens.
List<Widget> reportChartCaptionLine(
  String? caption,
  TextStyle style,
  TextScaler scaler,
) => [
  const SizedBox(height: ReportMetrics.chartCaptionGap),
  if (caption == null)
    _chevronLine(scaler)
  else
    _CaptionWithCue(caption: caption, style: style),
];

/// A line one caption line tall holding the chevron alone at its end.
Widget _chevronLine(TextScaler scaler) => SizedBox(
  height: scaler.scale(FormMetrics.captionLineHeight),
  child: const Align(
    alignment: AlignmentDirectional.centerEnd,
    child: FormChevron(),
  ),
);

/// A chart's caption at its full width with the chevron at the end of its
/// last line, so the cue takes no caption width and the card no height
/// (the details spec §12). A last line too full for the chevron keeps the
/// caption at its full width and puts the chevron alone on the line under
/// it, the caption-less card's line: a caption narrowed beside the chevron
/// wrapped a line sooner than the unwired card's, so a refold that changed
/// the words moved the end of the page.
class _CaptionWithCue extends StatelessWidget {
  const _CaptionWithCue({required this.caption, required this.style});

  final String caption;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final text = Text(caption, style: style);
    final scaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        // Measured as `Text` lays it out: the inherited style under ours.
        var effective = DefaultTextStyle.of(context).style.merge(style);
        if (MediaQuery.boldTextOf(context)) {
          effective = effective.merge(
            const TextStyle(fontWeight: FontWeight.bold),
          );
        }
        final painter = TextPainter(
          text: TextSpan(text: caption, style: effective),
          textDirection: Directionality.of(context),
          textScaler: scaler,
          locale: Localizations.maybeLocaleOf(context),
        )..layout(maxWidth: constraints.maxWidth);
        final lines = painter.computeLineMetrics();
        painter.dispose();
        final last = lines.isEmpty ? null : lines.last;
        if (last == null ||
            constraints.maxWidth - last.width <
                ReportMetrics.cueGap + FormMetrics.chevronSize) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [text, _chevronLine(scaler)],
          );
        }
        return Stack(
          children: [
            text,
            PositionedDirectional(
              end: 0,
              bottom: 0,
              height: last.height,
              child: const Center(child: FormChevron()),
            ),
          ],
        );
      },
    );
  }
}
