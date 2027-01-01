import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/report_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../models/calendar_report.dart';
import '../utils/report_labels.dart';
import 'form_rows.dart';
import 'report_detail_cues.dart' show ReportLineChevron, reportDetailHint;

/// The report's Totals card (§4.8): stat tiles as flat cells of one
/// `rowGroup` card, hairlines between them full bleed.
///
/// The grid is decided by value *templates* — "888", "888 of 888", 888.8
/// hours — laid out at the page's text style and scale, never by the values
/// shown (C): a step to a busier period never reflows the grid under the
/// thumb. In two stages (D37): two columns while every template fits a half
/// card; else two columns while "888" and the hours do, a share's "of 24"
/// moving to the front of its detail line — five stacked tiles were a whole
/// first screen in German at 1.0; else one column. In two columns an odd
/// last tile takes the full width.
class ReportTotalsCard extends StatefulWidget {
  const ReportTotalsCard({
    super.key,
    required this.tiles,
    required this.labels,
    this.against,
    this.muted = false,
    this.nominalMinutes = 0,
    this.tileIdentifier = SemanticsIds.reportTile,
    this.onTileTap,
    this.opensTile,
    this.layout = ReportLayout.phone,
  });

  /// The tiles in display order.
  final List<ReportTileValue> tiles;

  final ReportLabels labels;

  /// The name of the period the deltas compare against, for the spoken
  /// labels; null when there is none.
  final String? against;

  /// An empty period: every value in `onSurfaceVariant`, never faded (F).
  final bool muted;

  /// The counts-as part of the Hours tile ([CalendarReport.nominalMinutes]),
  /// which only its spoken label says (O): the drawn tile leaves it to the
  /// Totals caption.
  final int nominalMinutes;

  /// A tile's semantics id from its name. A saved view's second card passes
  /// [SemanticsIds.reportViewTile], so the page's `report-tile-*` stay
  /// unique.
  final String Function(String tileName) tileIdentifier;

  /// A tile's tap, which opens the numbers behind it (D14). Null draws the
  /// tiles as plain read cells — no ink, no chevron, no button — so a card
  /// that cannot open (an empty period, a saved view's second card, the
  /// guide's stage) looks exactly as it did before tiles opened (D15).
  final void Function(ReportTile tile)? onTileTap;

  /// Whether [onTileTap] serves a tile: null serves every one. A tile it
  /// refuses is drawn as an unwired one — a Hours tile reading nothing would
  /// open a page of empty rows.
  final bool Function(ReportTile tile)? opensTile;

  /// Whose figure the values are written in.
  final ReportLayout layout;

  @override
  State<ReportTotalsCard> createState() => _ReportTotalsCardState();
}

/// How the tiles share the card (D37), decided by templates, never values.
enum _TileFit {
  /// Two columns, "21 of 24" in the value line.
  full,

  /// Two columns, the value bare and "of 24" leading the detail line.
  ofInDetail,

  /// One column, the full value.
  single,
}

class _ReportTotalsCardState extends State<ReportTotalsCard> {
  /// The last column decision and everything it was measured from: the
  /// three template layouts run once per width, scale, locale and style,
  /// not on every layout of the card.
  ({
    double width,
    TextScaler scaler,
    String locale,
    TextStyle style,
    TextDirection direction,
    double valueSize,
  })?
  _columnsKey;
  _TileFit _fit = _TileFit.full;

  List<ReportTileValue> get tiles => widget.tiles;
  ReportLabels get labels => widget.labels;

  /// How the tiles share [cardWidth] at the current locale and scale.
  _TileFit _fitFor(BuildContext context, double cardWidth) {
    final style = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    final key = (
      width: cardWidth,
      scaler: scaler,
      locale: labels.l10n.localeName,
      style: style,
      direction: direction,
      valueSize: _valueSize,
    );
    if (key == _columnsKey) return _fit;
    _columnsKey = key;
    return _fit = _measureFit(style, scaler, direction, cardWidth);
  }

  _TileFit _measureFit(
    TextStyle style,
    TextScaler scaler,
    TextDirection direction,
    double cardWidth,
  ) {
    double widthOf(String template) {
      final painter = TextPainter(
        text: TextSpan(
          style: style,
          children: _runs(template, figure: _figureStyle, unit: _unitStyle),
        ),
        textScaler: scaler,
        textDirection: direction,
        maxLines: 1,
      )..layout();
      final width = painter.width;
      painter.dispose();
      return width;
    }

    final count = '${ReportMetrics.tileTemplateCount}';
    final half = (cardWidth - 1) / 2 - 2 * ReportMetrics.tilePaddingHorizontal;
    final bare = [
      widthOf(count),
      widthOf(
        labels.l10n.reportHours(
          labels.hoursFigure(ReportMetrics.tileTemplateHours),
        ),
      ),
    ];
    if (bare.any((width) => width > half)) return _TileFit.single;
    return widthOf(labels.l10n.reportOfTotal(count, count)) <= half
        ? _TileFit.full
        : _TileFit.ofInDetail;
  }

  double get _valueSize => switch (widget.layout) {
    ReportLayout.phone => ReportMetrics.tileValueSize,
    ReportLayout.mac => ReportMetrics.macTileValueSize,
  };

  /// Bold on the Mac, where the smaller figure would else read as one more
  /// label.
  TextStyle get _figureStyle => TextStyle(
    fontSize: _valueSize,
    fontWeight: switch (widget.layout) {
      ReportLayout.phone => FontWeight.w500,
      ReportLayout.mac => FontWeight.w700,
    },
    fontFeatures: const [FontFeature.proportionalFigures()],
  );

  static TextStyle get _unitStyle =>
      TextStyle(fontSize: FormMetrics.labelSize, fontWeight: FontWeight.w400);

  static List<TextSpan> _runs(
    String text, {
    required TextStyle figure,
    required TextStyle unit,
  }) => [
    for (final run in ReportLabels.valueRuns(text))
      TextSpan(text: run.text, style: run.figure ? figure : unit),
  ];

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Material(
      type: MaterialType.card,
      clipBehavior: Clip.antiAlias,
      color: colorScheme.rowGroup,
      borderRadius: BorderRadius.circular(RowMetrics.groupRadius),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final fit = _fitFor(context, constraints.maxWidth);
          final columns = fit == _TileFit.single
              ? 1
              : ReportMetrics.tileColumns;
          final ofInDetail = fit == _TileFit.ofInDetail;
          final hairline = Divider(
            height: 1,
            thickness: 1,
            color: colorScheme.rowDivider,
          );
          final rows = <Widget>[];
          for (var i = 0; i < tiles.length; i += columns) {
            if (rows.isNotEmpty) rows.add(hairline);
            final cells = tiles.skip(i).take(columns).toList();
            rows.add(
              cells.length == 1
                  ? _tile(context, cells.single, ofInDetail: ofInDetail)
                  : IntrinsicHeight(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Expanded(
                            child: _tile(
                              context,
                              cells[0],
                              ofInDetail: ofInDetail,
                            ),
                          ),
                          VerticalDivider(
                            width: 1,
                            thickness: 1,
                            color: colorScheme.rowDivider,
                          ),
                          Expanded(
                            child: _tile(
                              context,
                              cells[1],
                              ofInDetail: ofInDetail,
                            ),
                          ),
                        ],
                      ),
                    ),
            );
          }
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: rows,
          );
        },
      ),
    );
  }

  /// One tile; [ofInDetail] is the second stage (D37). The spoken label is
  /// the same in every stage.
  Widget _tile(
    BuildContext context,
    ReportTileValue value, {
    required bool ofInDetail,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final caption = TextStyle(
      fontSize: FormMetrics.captionSize,
      height: FormMetrics.captionLineHeight / FormMetrics.captionSize,
      color: colorScheme.onSurfaceVariant,
    );
    final nothing = ReportLabels.isNothing(value);
    final figureColor = widget.muted || nothing
        ? colorScheme.onSurfaceVariant
        : colorScheme.onSurface;
    final detail = labels.detail(value, ofInDetail: ofInDetail);
    final onTileTap = widget.onTileTap;
    final opens = widget.opensTile?.call(value.tile) ?? true;
    final onTap = onTileTap == null || !opens
        ? null
        : () => onTileTap(value.tile);
    final label = Text(labels.tileLabel(value.tile), style: caption);
    final labelLine = MediaQuery.textScalerOf(
      context,
    ).scale(FormMetrics.captionLineHeight);
    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ReportMetrics.tilePaddingHorizontal,
        vertical: ReportMetrics.tilePaddingVertical,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (onTap == null)
            label
          else
            // The chevron is centred on one caption line — the first, should
            // a long label wrap.
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: label),
                const SizedBox(width: ReportMetrics.cueGap),
                ReportLineChevron(lineHeight: labelLine),
              ],
            ),
          const SizedBox(height: RowMetrics.lineGap),
          Text.rich(
            TextSpan(
              children: _runs(
                labels.tileValue(value, ofInDetail: ofInDetail),
                figure: _figureStyle.copyWith(color: figureColor),
                unit: _unitStyle.copyWith(color: colorScheme.onSurfaceVariant),
              ),
            ),
            strutStyle: StrutStyle(
              fontSize: _valueSize,
              height: ReportMetrics.tileValueLineHeight / _valueSize,
              forceStrutHeight: true,
            ),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.fade,
          ),
          const SizedBox(height: RowMetrics.lineGap),
          // Always one line, blank or not, so a tile's height never
          // depends on whether it has a delta.
          Text(
            detail.isEmpty ? ' ' : detail,
            style: caption,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
    return Semantics(
      container: true,
      identifier: widget.tileIdentifier(value.tile.name),
      label: labels.tileSemantics(
        value,
        against: widget.against,
        nominalMinutes: widget.nominalMinutes,
      ),
      button: onTap == null ? null : true,
      hint: reportDetailHint(labels, opens: onTap != null),
      onTap: onTap,
      child: ExcludeSemantics(
        // The ink is the whole tile, clipped by the card's own `Material`,
        // so a corner tile inks in the card's shape.
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
  }
}
