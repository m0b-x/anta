import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../constants/chart_metrics.dart';
import '../../models/item_label.dart';
import 'series_plot_geometry.dart';

/// The colours the plot draws with, resolved from the theme in `build` and
/// compared by value, so a theme switch repaints the plot and rebuilds no
/// geometry (§4.7 rule 1).
@immutable
final class SeriesPlotInks {
  const SeriesPlotInks({
    required this.slots,
    required this.grid,
    required this.ground,
    required this.cursor,
  });

  /// The four slots (L13): `primary`, then the app's label orange, pink and
  /// teal. The scheme has one hue; its `secondary` and `tertiary` sit too
  /// close to `primary` to tell apart.
  factory SeriesPlotInks.of(ColorScheme scheme) => SeriesPlotInks(
    slots: seriesSlotInks(scheme),
    grid: scheme.rowDivider,
    ground: scheme.rowGroup,
    cursor: scheme.outline,
  );

  final List<Color> slots;
  final Color grid;

  /// The card's ground: the ring around a mark.
  final Color ground;
  final Color cursor;

  /// [slot]'s ink.
  Color of(int slot) => slots[slot % slots.length];

  @override
  bool operator ==(Object other) =>
      other is SeriesPlotInks &&
      listEquals(other.slots, slots) &&
      other.grid == grid &&
      other.ground == ground &&
      other.cursor == cursor;

  @override
  int get hashCode => Object.hash(Object.hashAll(slots), grid, ground, cursor);
}

/// The four series inks of [scheme], in slot order (`plot.md` §6).
List<Color> seriesSlotInks(ColorScheme scheme) => [
  scheme.primary,
  AppColors.labelColor(ItemLabel.orange, scheme.brightness),
  AppColors.labelColor(ItemLabel.pink, scheme.brightness),
  AppColors.labelColor(ItemLabel.teal, scheme.brightness),
];

/// The paints one series is stroked with, made with the inks rather than
/// per frame.
final class _LinePaints {
  _LinePaints(Color ink, SeriesPlotLine line, SeriesPlotGeometry geometry)
    : goal = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = geometry.snapWidth(ChartMetrics.goalLineWidth)
        ..color = ink,
      measured = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = ChartMetrics.measuredUnderWidth
        ..color = ink.withValues(alpha: ChartMetrics.measuredUnderAlpha),
      bridge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = ChartMetrics.bridgeWidth
        ..color = ink.withValues(alpha: ChartMetrics.bridgeAlpha),
      // Full ink, unlike the bridge: in a dense run with no rings the line is
      // the only mark, and at the bridge's alpha it reads under 3:1. A round
      // join, so a dash that turns a vertex never spikes.
      later = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = ChartMetrics.bridgeWidth
        ..color = ink,
      laterRing = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ChartMetrics.laterDotStroke
        ..color = ink,
      dot = Paint()
        ..strokeCap = line.series.square ? StrokeCap.square : StrokeCap.round
        ..strokeWidth = line.series.square
            ? ChartMetrics.dotDiameter - ChartMetrics.squareMarkInset
            : ChartMetrics.dotDiameter
        ..color = ink,
      hero = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = geometry.average
            ? ChartMetrics.averageLineWidth
            : ChartMetrics.measuredLineWidth
        ..color = ink,
      halo = Paint()
        ..color = ink.withValues(alpha: ChartMetrics.latestHaloAlpha),
      fill = Paint()..color = ink;

  final Paint goal;
  final Paint measured;
  final Paint bridge;
  final Paint later;
  final Paint laterRing;
  final Paint dot;
  final Paint hero;
  final Paint halo;
  final Paint fill;
}

/// The plot's layer: gridlines, then each series from the last to the
/// first — goal, the measured line under the average, bridges and the later
/// line, dots and the later rings, the hero line, the latest mark
/// (`plot.md` §2, record §13.2).
///
/// It strokes what [geometry] holds and allocates nothing in [paint]; no
/// text, `saveLayer`, gradient, blur or clip (§4.7 rules 4 and 6).
class SeriesPlotPainter extends CustomPainter {
  SeriesPlotPainter({required this.geometry, required this.inks})
    : _grid = Paint()..color = inks.grid,
      _ground = Paint()..color = inks.ground,
      _lines = [
        for (final line in geometry.lines)
          _LinePaints(inks.of(line.series.slot), line, geometry),
      ];

  final SeriesPlotGeometry geometry;
  final SeriesPlotInks inks;
  final Paint _grid;
  final Paint _ground;
  final List<_LinePaints> _lines;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(geometry.grid, _grid);
    for (var index = geometry.lines.length - 1; index >= 0; index--) {
      final line = geometry.lines[index];
      final paints = _lines[index];
      if (line.goalY != null) canvas.drawPath(line.goal, paints.goal);
      canvas.drawPath(line.measured, paints.measured);
      canvas.drawPath(line.bridges, paints.bridge);
      if (line.laterVertices.isNotEmpty) {
        canvas.drawPath(line.later, paints.later);
      }
      if (line.dots.isNotEmpty) {
        canvas.drawRawPoints(ui.PointMode.points, line.dots, paints.dot);
      }
      if (line.laterDotCentres.isNotEmpty) {
        canvas
          ..drawPath(line.laterDots, _ground)
          ..drawPath(line.laterDots, paints.laterRing);
      }
      canvas.drawPath(line.hero, paints.hero);
      final latest = line.latest;
      if (latest == null) continue;
      // One translucent circle: the halo needs no layer.
      canvas.drawCircle(latest, ChartMetrics.latestHaloRadius, paints.halo);
      final ring = line.latestSquareRing;
      final dot = line.latestSquare;
      if (ring != null && dot != null) {
        canvas
          ..drawRRect(ring, _ground)
          ..drawRRect(dot, paints.fill);
      } else {
        canvas
          ..drawCircle(
            latest,
            ChartMetrics.latestDotRadius + ChartMetrics.latestRingWidth,
            _ground,
          )
          ..drawCircle(latest, ChartMetrics.latestDotRadius, paints.fill);
      }
    }
  }

  @override
  bool shouldRepaint(SeriesPlotPainter oldDelegate) =>
      !identical(oldDelegate.geometry, geometry) || oldDelegate.inks != inks;
}

/// The cursor's layer (§4.7 rule 5): repainted by [cursor] alone, through
/// `repaint:`, so a drag never repaints the plot. It draws the hairline at
/// the read day and a mark on each series' value of that day — one line and
/// at most four marks, found by a binary search per series.
class SeriesCursorPainter extends CustomPainter {
  SeriesCursorPainter({
    required this.geometry,
    required this.inks,
    required this.cursor,
  }) : _hairline = Paint()
         ..color = inks.cursor
         ..strokeWidth = geometry.snapWidth(ChartMetrics.cursorLineWidth),
       _ground = Paint()..color = inks.ground,
       _fills = [
         for (final line in geometry.lines)
           Paint()..color = inks.of(line.series.slot),
       ],
       _rings = [
         for (final line in geometry.lines)
           Paint()
             ..style = PaintingStyle.stroke
             ..strokeWidth = ChartMetrics.cursorRingWidth
             ..color = inks.of(line.series.slot),
       ],
       super(repaint: cursor);

  final SeriesPlotGeometry geometry;
  final SeriesPlotInks inks;

  /// The read day's number (L30), null at rest.
  final ValueListenable<int?> cursor;
  final Paint _hairline;
  final Paint _ground;
  final List<Paint> _fills;

  /// The ring of a later day's mark: hollow, as the plot draws that day.
  final List<Paint> _rings;

  @override
  void paint(Canvas canvas, Size size) {
    final day = cursor.value;
    if (day == null || day < geometry.startDay || day > geometry.endDay) {
      return;
    }
    final x = geometry.snap(geometry.xOf(day));
    canvas.drawLine(Offset(x, 0), Offset(x, size.height), _hairline);
    // From the last series to the first, as the plot stacks them.
    for (var index = geometry.lines.length - 1; index >= 0; index--) {
      final line = geometry.lines[index];
      final data = line.series.data;
      final i = chartDayLowerBound(data.days, day);
      if (i >= data.days.length ||
          data.days[i] != day ||
          !data.values[i].isFinite) {
        continue;
      }
      final at = Offset(geometry.xOf(day), geometry.yOf(data.values[i]));
      const outer = ChartMetrics.cursorDotRadius + ChartMetrics.cursorRingWidth;
      // A later day keeps its hollow look under the cursor (CK): the ground
      // filled to the mark's outer extent, the ring's outer edge on it.
      if (i >= data.laterFrom) {
        const inset = ChartMetrics.cursorRingWidth / 2;
        if (line.series.square) {
          canvas
            ..drawRRect(
              squareMark(at, outer, ChartMetrics.squareRingCorner),
              _ground,
            )
            ..drawRRect(
              squareMark(
                at,
                outer - inset,
                ChartMetrics.squareRingCorner - inset,
              ),
              _rings[index],
            );
        } else {
          canvas
            ..drawCircle(at, outer, _ground)
            ..drawCircle(at, outer - inset, _rings[index]);
        }
        continue;
      }
      if (line.series.square) {
        canvas
          ..drawRRect(
            squareMark(at, outer, ChartMetrics.squareRingCorner),
            _ground,
          )
          ..drawRRect(
            squareMark(
              at,
              ChartMetrics.cursorDotRadius,
              ChartMetrics.squareMarkCorner,
            ),
            _fills[index],
          );
      } else {
        canvas
          ..drawCircle(at, outer, _ground)
          ..drawCircle(at, ChartMetrics.cursorDotRadius, _fills[index]);
      }
    }
  }

  @override
  bool shouldRepaint(SeriesCursorPainter oldDelegate) =>
      !identical(oldDelegate.geometry, geometry) ||
      oldDelegate.inks != inks ||
      oldDelegate.cursor != cursor;
}
