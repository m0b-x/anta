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
    required this.computed,
    required this.grid,
    required this.ground,
    required this.cursor,
    required this.baseline,
    required this.reference,
  });

  /// The four slots (L13): `primary`, then the app's label orange, pink and
  /// teal. The scheme has one hue; its `secondary` and `tertiary` sit too
  /// close to `primary` to tell apart.
  factory SeriesPlotInks.of(ColorScheme scheme) {
    final slots = seriesSlotInks(scheme);
    return SeriesPlotInks(
      slots: slots,
      computed: [
        for (final ink in slots)
          Color.lerp(ink, scheme.outline, ChartMetrics.computedInkShift)!,
      ],
      grid: scheme.rowDivider,
      ground: scheme.rowGroup,
      cursor: scheme.outline,
      baseline: scheme.outlineVariant,
      reference: scheme.outline,
    );
  }

  final List<Color> slots;

  /// Per slot, the ink of what the chart worked out — the trend's line and
  /// the flat lines — so it never reads as what the person wrote (L78).
  final List<Color> computed;
  final Color grid;

  /// The card's ground: the ring around a mark, and the casing of a line
  /// over bars (L66).
  final Color ground;
  final Color cursor;

  /// The zero line bars stand on (L61): above a gridline, under the bars'
  /// own edges.
  final Color baseline;

  /// The reference lines' one ink, no slot's: a level of the axis belongs to
  /// no series (§17 EI). Quieter than the text's `onSurfaceVariant`, which in
  /// dark has the lightness of the first slot's goal line.
  final Color reference;

  /// [slot]'s ink.
  Color of(int slot) => slots[slot % slots.length];

  /// [slot]'s computed ink.
  Color computedOf(int slot) => computed[slot % computed.length];

  @override
  bool operator ==(Object other) =>
      other is SeriesPlotInks &&
      listEquals(other.slots, slots) &&
      listEquals(other.computed, computed) &&
      other.grid == grid &&
      other.ground == ground &&
      other.cursor == cursor &&
      other.baseline == baseline &&
      other.reference == reference;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(slots),
    Object.hashAll(computed),
    grid,
    ground,
    cursor,
    baseline,
    reference,
  );
}

/// The four series inks of [scheme], in slot order (`plot.md` §6).
List<Color> seriesSlotInks(ColorScheme scheme) => [
  scheme.primary,
  AppColors.labelColor(ItemLabel.orange, scheme.brightness),
  AppColors.labelColor(ItemLabel.pink, scheme.brightness),
  AppColors.labelColor(ItemLabel.teal, scheme.brightness),
];

/// The paints one series is stroked with, made with the inks rather than
/// per frame, and what it draws with them: a line's or a bar's, chosen
/// once from the marks the builder laid out, so [SeriesPlotPainter.paint]
/// never asks which kind it paints.
sealed class _SeriesPaints {
  factory _SeriesPaints.of(
    SeriesPlotInks inks,
    SeriesPlotMarks marks,
    SeriesPlotGeometry geometry,
  ) => switch (marks) {
    SeriesPlotLine() => _LinePaints(
      inks.of(marks.series.slot),
      _TrendPaints(inks, marks),
      marks,
      geometry,
    ),
    SeriesPlotBars() => _BarPaints(
      inks.of(marks.series.slot),
      inks.ground,
      _TrendPaints(inks, marks),
      marks,
      geometry,
    ),
  };

  /// What stands under every series' lines: a line's whole drawing, a bar
  /// chart's bars.
  void paintMarks(Canvas canvas, Paint ground);

  /// What stands over every series' bars (`bars.md` §2): nothing on a line.
  /// Where [goalOnStrip], the goal lies on a flat line's strip and brings no
  /// casing, which would cut that line (L82).
  void paintLines(Canvas canvas, {required bool goalOnStrip});
}

/// The trend's paints (`lines.md` §3), a line's and a bar chart's alike: a
/// soft band in the series' ink with a thin line of the computed ink in its
/// middle, on a stroke of the ground (L79), all stroked along the one path of
/// [marks].
final class _TrendPaints {
  _TrendPaints(SeriesPlotInks inks, this.marks)
    : _bandCasing = _stroke(
        ChartMetrics.trendBandWidth + 2 * ChartMetrics.lineCasing,
        inks.ground,
      ),
      _band = _stroke(
        ChartMetrics.trendBandWidth,
        inks
            .of(marks.series.slot)
            .withValues(alpha: ChartMetrics.trendBandAlpha),
      ),
      _lineCasing = _stroke(
        ChartMetrics.trendLineWidth + 2 * ChartMetrics.trendLineCasing,
        inks.ground,
      ),
      _line = _stroke(
        ChartMetrics.trendLineWidth,
        inks.computedOf(marks.series.slot),
      );

  final SeriesPlotMarks marks;
  final Paint _bandCasing;
  final Paint _band;
  final Paint _lineCasing;
  final Paint _line;

  static Paint _stroke(double width, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.butt
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width
    ..color = color;

  /// What lies under the series' values: the band, and the line unless it
  /// is lifted (L80).
  void paintUnder(Canvas canvas) {
    if (!marks.hasAverage) return;
    if (marks.banded) canvas.drawPath(marks.average, _band);
    if (!marks.lifted) _paintLine(canvas);
  }

  /// The lifted line, over the series' values.
  void paintLifted(Canvas canvas) {
    if (marks.lifted) _paintLine(canvas);
  }

  /// The whole trend over filled bars, the band on its ground too (L66).
  void paintOverBars(Canvas canvas) {
    if (!marks.hasAverage) return;
    if (marks.banded) {
      canvas
        ..drawPath(marks.average, _bandCasing)
        ..drawPath(marks.average, _band);
    }
    _paintLine(canvas);
  }

  void _paintLine(Canvas canvas) {
    canvas
      ..drawPath(marks.average, _lineCasing)
      ..drawPath(marks.average, _line);
  }
}

final class _LinePaints implements _SeriesPaints {
  _LinePaints(Color ink, this.trend, this.line, SeriesPlotGeometry geometry)
    : goal = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = geometry.snapWidth(ChartMetrics.goalLineWidth)
        ..color = ink,
      measured = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = ChartMetrics.measuredLineWidth
        ..color = ink,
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
      halo = Paint()
        ..color = ink.withValues(alpha: ChartMetrics.latestHaloAlpha),
      fill = Paint()..color = ink;

  final _TrendPaints trend;
  final SeriesPlotLine line;
  final Paint goal;
  final Paint measured;
  final Paint bridge;
  final Paint later;
  final Paint laterRing;
  final Paint dot;
  final Paint halo;
  final Paint fill;

  /// Goal, the trend under the values, bridges and the later line, dots and
  /// the later rings, the measured line, the latest mark (`plot.md` §2,
  /// record §13.2, `lines.md` §5). A lifted trend's line follows the measured
  /// one, and the dots follow it: it passes under every mark of a day (L80).
  @override
  void paintMarks(Canvas canvas, Paint ground) {
    if (line.goalY != null) canvas.drawPath(line.goal, goal);
    trend.paintUnder(canvas);
    canvas.drawPath(line.bridges, bridge);
    if (line.laterVertices.isNotEmpty) {
      canvas.drawPath(line.later, later);
    }
    if (!line.lifted) _paintDots(canvas);
    if (line.laterDotCentres.isNotEmpty) {
      canvas
        ..drawPath(line.laterDots, ground)
        ..drawPath(line.laterDots, laterRing);
    }
    canvas.drawPath(line.measured, measured);
    if (line.lifted) {
      trend.paintLifted(canvas);
      _paintDots(canvas);
    }
    final latest = line.latest;
    if (latest == null) return;
    // One translucent circle: the halo needs no layer.
    canvas.drawCircle(latest, ChartMetrics.latestHaloRadius, halo);
    final ring = line.latestSquareRing;
    final square = line.latestSquare;
    if (ring != null && square != null) {
      canvas
        ..drawRRect(ring, ground)
        ..drawRRect(square, fill);
    } else {
      canvas
        ..drawCircle(
          latest,
          ChartMetrics.latestDotRadius + ChartMetrics.latestRingWidth,
          ground,
        )
        ..drawCircle(latest, ChartMetrics.latestDotRadius, fill);
    }
  }

  void _paintDots(Canvas canvas) {
    if (line.dots.isEmpty) return;
    canvas.drawRawPoints(ui.PointMode.points, line.dots, dot);
  }

  @override
  void paintLines(Canvas canvas, {required bool goalOnStrip}) {}
}

/// A bar chart's paints (`bars.md` §2): at most eight draw calls a series —
/// the bars, the later bars, the goal over its casing of the card's ground
/// (§11), and the trend, which the dense form's strokes take as a line
/// chart's values do.
final class _BarPaints implements _SeriesPaints {
  _BarPaints(
    Color ink,
    Color ground,
    this.trend,
    this.bars,
    SeriesPlotGeometry geometry,
  ) : body = bars.stroked
          ? (Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..strokeWidth = ChartMetrics.measuredLineWidth
              ..color = ink)
          : (Paint()..color = ink),
      later = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = bars.dense
            ? ChartMetrics.bridgeWidth
            : ChartMetrics.laterBarStroke
        ..color = ink,
      goal = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = geometry.snapWidth(ChartMetrics.goalLineWidth)
        ..color = ink,
      goalCasing = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth =
            geometry.snapWidth(ChartMetrics.goalLineWidth) +
            2 * ChartMetrics.lineCasing
        ..color = ground;

  final _TrendPaints trend;
  final SeriesPlotBars bars;
  final Paint body;
  final Paint later;
  final Paint goal;
  final Paint goalCasing;

  @override
  void paintMarks(Canvas canvas, Paint ground) {
    if (bars.stroked) trend.paintUnder(canvas);
    if (bars.hasBars) canvas.drawPath(bars.bars, body);
    if (bars.hasLater) canvas.drawPath(bars.later, later);
    trend.paintLifted(canvas);
  }

  @override
  void paintLines(Canvas canvas, {required bool goalOnStrip}) {
    if (bars.goalY != null) {
      if (!goalOnStrip) canvas.drawPath(bars.goal, goalCasing);
      canvas.drawPath(bars.goal, goal);
    }
    if (!bars.stroked) trend.paintOverBars(canvas);
  }
}

/// The plot's layer: gridlines and the baseline, then each series' marks
/// from the last series to the first, then the lines that stand over every
/// series' bars, in the same order (`plot.md` §2, `bars.md` §2). The
/// reference lines stand between: under every mark on a line chart, over the
/// bars on their casing on a bar chart (§17 EI). The flat lines stand under
/// marks that are strokes, and over filled bars above the reference lines,
/// the average's and the median's on their strips; a reference line that lies
/// on a strip follows the strips (`lines.md` §5).
///
/// It strokes what [geometry] holds and allocates nothing in [paint]; no
/// text, `saveLayer`, gradient, blur or clip (§4.7 rules 4 and 6).
class SeriesPlotPainter extends CustomPainter {
  SeriesPlotPainter({required this.geometry, required this.inks})
    : _grid = Paint()..color = inks.grid,
      _ground = Paint()..color = inks.ground,
      _baseline = Paint()..color = inks.baseline,
      _reference = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = geometry.snapWidth(ChartMetrics.goalLineWidth)
        ..color = inks.reference,
      _referenceCasing = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth =
            geometry.snapWidth(ChartMetrics.goalLineWidth) +
            2 * ChartMetrics.lineCasing
        ..color = inks.ground,
      _levels = [
        for (final marks in geometry.marks)
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.butt
            ..strokeWidth = geometry.snapWidth(ChartMetrics.statLineWidth)
            ..color = inks.computedOf(marks.series.slot),
      ],
      _series = [
        for (final marks in geometry.marks)
          _SeriesPaints.of(inks, marks, geometry),
      ];

  final SeriesPlotGeometry geometry;
  final SeriesPlotInks inks;
  final Paint _grid;
  final Paint _ground;
  final Paint _baseline;
  final Paint _reference;
  final Paint _referenceCasing;

  /// Per series, the one paint of its flat lines.
  final List<Paint> _levels;
  final List<_SeriesPaints> _series;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(geometry.grid, _grid);
    final baseline = geometry.baseline;
    if (baseline != null) canvas.drawPath(baseline, _baseline);
    final references = geometry.referencePath;
    if (references != null && !geometry.referencesOverMarks) {
      canvas.drawPath(references, _reference);
    }
    final strips = geometry.levelStrips;
    if (strips == null) _paintLevels(canvas);
    for (var index = _series.length - 1; index >= 0; index--) {
      _series[index].paintMarks(canvas, _ground);
    }
    if (references != null && geometry.referencesOverMarks) {
      canvas
        ..drawPath(references, _referenceCasing)
        ..drawPath(references, _reference);
    }
    if (strips != null) {
      canvas.drawPath(strips, _ground);
      final onStrips = geometry.stripReferencePath;
      if (onStrips != null) canvas.drawPath(onStrips, _reference);
      _paintLevels(canvas);
    }
    for (var index = _series.length - 1; index >= 0; index--) {
      _series[index].paintLines(
        canvas,
        goalOnStrip: geometry.stripGoals.contains(index),
      );
    }
  }

  void _paintLevels(Canvas canvas) {
    for (var index = _levels.length - 1; index >= 0; index--) {
      final levels = geometry.marks[index].levels;
      if (levels != null) canvas.drawPath(levels, _levels[index]);
    }
  }

  @override
  bool shouldRepaint(SeriesPlotPainter oldDelegate) =>
      !identical(oldDelegate.geometry, geometry) || oldDelegate.inks != inks;
}

/// The cursor's layer (§4.7 rule 5): repainted by [cursor] alone, through
/// `repaint:`, so a drag never repaints the plot. It draws the hairline at
/// the read day and a mark on each series' value of that day — one line and
/// at most four marks, found by a binary search per series. On bars it
/// draws one box round the read bucket's bars instead (L65), which never
/// crosses the bar it reads.
class SeriesCursorPainter extends CustomPainter {
  SeriesCursorPainter({
    required this.geometry,
    required this.inks,
    required this.cursor,
  }) : _hairline = Paint()
         ..color = inks.cursor
         ..strokeWidth = geometry.snapWidth(ChartMetrics.cursorLineWidth),
       _box = Paint()
         ..style = PaintingStyle.stroke
         ..color = inks.cursor
         ..strokeWidth = geometry.snapWidth(ChartMetrics.cursorLineWidth),
       _ground = Paint()..color = inks.ground,
       _fills = [
         for (final line in geometry.marks)
           Paint()..color = inks.of(line.series.slot),
       ],
       _rings = [
         for (final line in geometry.marks)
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
  final Paint _box;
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
    final box = geometry.cursorBoxOf(day);
    if (box != null) {
      // Never filled: a later bar keeps its dashes inside it (CL).
      canvas.drawRRect(box, _box);
      return;
    }
    final x = geometry.snap(geometry.xOf(day));
    canvas.drawLine(Offset(x, 0), Offset(x, size.height), _hairline);
    // From the last series to the first, as the plot stacks them.
    for (var index = geometry.marks.length - 1; index >= 0; index--) {
      final line = geometry.marks[index];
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
