import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/chart_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/saved_chart.dart';
import '../utils/single_line_width.dart';
import 'app_bar_heading.dart';
import 'charts/chart_words.dart';
import 'cut_text_tooltip.dart';
import 'shell_back_button.dart';
import 'toolbar_ends.dart';

/// How a chart's toolbar fills the room between the way back and its buttons:
/// the title's width, 0 where it is left out, and where the range switch
/// starts.
typedef ChartToolbarFit = ({
  double titleWidth,
  double switchStart,
  double segmentWidth,
});

/// Which parts of a chart's toolbar give way in a room of [width], in the order
/// of `docs/macos-counters-charts-spec.md` §2: the switch leaves [centre], then
/// its segments narrow to [segmentLeast], then the title is cut, and goes where
/// too little of it would be left. The switch never goes.
///
/// By the sum of the parts' own widths, never by the window's, as
/// `fitCalendarToolbar`.
@visibleForTesting
ChartToolbarFit fitChartToolbar({
  required double width,
  required double centre,
  required double titleWidth,
  required double segmentLeast,
}) {
  final count = ChartRange.presets.length;
  const gap = ShellMetrics.toolbarPartGap;
  final least = math.max(segmentLeast, ChartMetrics.rangeSegmentMinWidth);
  final most = math.max(least, ChartMetrics.rangeSegmentWidth);
  ChartToolbarFit at(double title, double segment) {
    final after = title == 0 ? 0.0 : title + gap;
    final last = math.max(after, width - segment * count);
    return (
      titleWidth: title,
      switchStart: (centre - segment * count / 2).clamp(after, last),
      segmentWidth: segment,
    );
  }

  final beside = width - titleWidth - gap;
  if (beside >= least * count) {
    return at(titleWidth, math.min(most, beside / count));
  }
  final cut = width - gap - least * count;
  if (cut >= ChartMetrics.titleMinWidth) return at(cut, least);
  return at(0, math.min(least, width / count));
}

/// The toolbar of a chart in a column of the Mac's shell: its name and the
/// ranges, in the title slot of a bar whose actions are [actionCount] buttons.
///
/// The phone's chips in one control. A period of the person's own is none of
/// them, and then none is selected.
class ChartToolbar extends StatelessWidget {
  const ChartToolbar({
    super.key,
    required this.title,
    required this.range,
    required this.onRange,
    required this.actionCount,
  });

  final String title;
  final ChartRange range;
  final ValueChanged<ChartRange> onRange;
  final int actionCount;

  static const Map<ChartRange, String> _ids = {
    ChartRange.m1: SemanticsIds.chartRange1M,
    ChartRange.m3: SemanticsIds.chartRange3M,
    ChartRange.m6: SemanticsIds.chartRange6M,
    ChartRange.y1: SemanticsIds.chartRange1Y,
    ChartRange.all: SemanticsIds.chartRangeAll,
  };

  static TextStyle _titleStyle(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.titleLarge!.copyWith(
      fontSize: AppBarMetrics.titleFontSize,
      fontWeight: AppBarMetrics.titleFontWeight,
      color: theme.colorScheme.onSurface,
    );
  }

  static TextStyle _labelStyle(BuildContext context) =>
      Theme.of(context).textTheme.labelLarge!.copyWith(
        fontSize: ShellMetrics.toolbarSwitchLabelSize,
        fontWeight: ShellMetrics.toolbarSwitchLabelWeight,
      );

  /// What the widest range needs of a segment.
  static double _segmentLeast(BuildContext context, AppLocalizations l10n) =>
      ChartRange.presets
          .map(
            (range) => singleLineWidth(
              context,
              chartRangeShort(l10n, range),
              _labelStyle(context),
            ),
          )
          .reduce(math.max) +
      ShellMetrics.toolbarSwitchPadding.horizontal;

  /// What [actionCount] buttons take of the bar's end, with the gap before
  /// each.
  static double _endWith(BuildContext context, int actionCount) =>
      math.max(
        ShellMetrics.toolbarDetailPadding.end,
        ToolbarEnds.of(context).trailing,
      ) +
      actionCount *
          (ShellMetrics.toolbarButtonSize + ShellMetrics.toolbarDetailGap);

  /// Whether a bar with [actionCount] buttons can have the page beneath named
  /// by its way back with the ranges and a name still beside it. The way back
  /// makes room for a title alone, and knows of no switch.
  static bool hasRoomForBackLabel(
    BuildContext context, {
    required int actionCount,
  }) {
    final bar = MediaQuery.sizeOf(context).width;
    final label = math.min(
      MediaQuery.textScalerOf(context).scale(ShellMetrics.backLabelMaxWidth),
      bar * ShellMetrics.backLabelBarShare,
    );
    final least = math.max(
      _segmentLeast(context, AppLocalizations.of(context)!),
      ChartMetrics.rangeSegmentMinWidth,
    );
    return bar -
            ShellMetrics.backInset -
            ShellBackButton.widthWith(label) -
            ShellMetrics.backTitleGap -
            _endWith(context, actionCount) >=
        ChartMetrics.titleMinWidth +
            ShellMetrics.toolbarPartGap +
            least * ChartRange.presets.length;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final l10n = AppLocalizations.of(context)!;
      final width = constraints.maxWidth;
      // The bar says what it leaves the slot, and not where the slot begins:
      // that is counted back from the buttons, which end the bar.
      final bar = MediaQuery.sizeOf(context).width;
      final after = _endWith(context, actionCount);
      final labelStyle = _labelStyle(context);
      final fit = fitChartToolbar(
        width: width,
        centre: bar / 2 - (bar - after - width),
        titleWidth: singleLineWidth(context, title, _titleStyle(context)),
        segmentLeast: _segmentLeast(context, l10n),
      );
      final hasTitle = fit.titleWidth > 0;
      return Row(
        children: [
          SizedBox(
            width: hasTitle ? fit.titleWidth : 0,
            height: ShellMetrics.toolbarButtonSize,
            // The page keeps its heading where the bar has no room to draw it,
            // with a width of its own: a node without one is not spoken.
            child: hasTitle
                ? Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: AppBarHeading(
                      identifier: SemanticsIds.chartTitle,
                      child: CutTextTooltip(
                        child: Text(
                          title,
                          style: _titleStyle(context),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  )
                : OverflowBox(
                    alignment: AlignmentDirectional.centerStart,
                    minWidth: ShellMetrics.toolbarDetailGap,
                    maxWidth: ShellMetrics.toolbarDetailGap,
                    child: AppBarHeading(
                      identifier: SemanticsIds.chartTitle,
                      child: Semantics(label: title),
                    ),
                  ),
          ),
          SizedBox(width: fit.switchStart - fit.titleWidth),
          SizedBox(
            width: fit.segmentWidth * ChartRange.presets.length,
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              identifier: SemanticsIds.chartRangeSwitch,
              child: _rangeSwitch(l10n, labelStyle),
            ),
          ),
        ],
      );
    },
  );

  Widget _rangeSwitch(AppLocalizations l10n, TextStyle labelStyle) =>
      SegmentedButton<ChartRange>(
        segments: [
          for (final option in ChartRange.presets)
            ButtonSegment(
              value: option,
              // On the label, where both merge into the segment's node. It says
              // the range in words, as the phone's chip does.
              label: Semantics(
                identifier: _ids[option],
                label: chartRangeSpoken(l10n, option),
                excludeSemantics: true,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    chartRangeShort(l10n, option),
                    maxLines: 1,
                    softWrap: false,
                  ),
                ),
              ),
            ),
        ],
        selected: {if (range != ChartRange.custom) range},
        emptySelectionAllowed: true,
        showSelectedIcon: false,
        style: ButtonStyle(
          visualDensity: ShellMetrics.toolbarSwitchDensity,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const WidgetStatePropertyAll(
            ShellMetrics.toolbarSwitchPadding,
          ),
          textStyle: WidgetStatePropertyAll(labelStyle),
        ),
        // Empty is a press on the one that is on, which asks for it again.
        onSelectionChanged: (picked) => onRange(picked.firstOrNull ?? range),
      );
}
