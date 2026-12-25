import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../constants/chart_metrics.dart';
import '../../models/item_label.dart';
import '../../utils/marker_contrast.dart';
import 'series_plot_geometry.dart';

/// The colours the plot draws with, resolved from the theme in `build` and
/// compared by value, so a theme switch repaints the plot and rebuilds no
/// geometry (§4.7 rule 1).
@immutable
final class SeriesPlotInks {
  const SeriesPlotInks({
    required this.slots,
    required this.computed,
    required this.strong,
    required this.bars,
    required this.grid,
    required this.ground,
    required this.cursor,
    required this.baseline,
    required this.reference,
    required this.referenceOverBars,
    required this.leader,
  });

  /// The inks of [scheme], the last ones kept: a bar's ink is searched for,
  /// and every plot, readout and sheet of the theme asks on each build.
  factory SeriesPlotInks.of(ColorScheme scheme) {
    final last = _last;
    if (last != null && last.$1 == scheme) return last.$2;
    final inks = SeriesPlotInks._resolved(scheme);
    _last = (scheme, inks);
    return inks;
  }

  /// The four slots (L13): `primary`, then the app's label orange, pink and
  /// teal. The scheme has one hue; its `secondary` and `tertiary` sit too
  /// close to `primary` to tell apart.
  factory SeriesPlotInks._resolved(ColorScheme scheme) {
    final slots = seriesSlotInks(scheme);
    final strong = [
      for (final ink in slots)
        Color.lerp(ink, scheme.onSurface, ChartMetrics.strongInkShift)!,
    ];
    final bars = [
      for (final (slot, ink) in slots.indexed)
        _barInk(ink, strong[slot], scheme.rowGroup),
    ];
    return SeriesPlotInks(
      slots: slots,
      computed: [
        for (final ink in slots)
          Color.lerp(ink, scheme.outline, ChartMetrics.computedInkShift)!,
      ],
      strong: strong,
      bars: bars,
      grid: scheme.rowDivider,
      ground: scheme.rowGroup,
      cursor: scheme.outline,
      baseline: scheme.outlineVariant,
      reference: scheme.outline,
      referenceOverBars: scheme.onSurface,
      leader: scheme.outline,
    );
  }

  static (ColorScheme, SeriesPlotInks)? _last;

  /// The halvings that find a bar's ink: past them a step is under a
  /// screen's own.
  static const int _barInkSteps = 12;

  static double _contrast(Color a, Color b) =>
      MarkerContrast.contrastRatio(a.computeLuminance(), b.computeLuminance());

  /// [ink], softened toward [ground] only as far as [strong] needs to hold
  /// [ChartMetrics.barInkContrast] on it (L91).
  static Color _barInk(Color ink, Color strong, Color ground) {
    if (_contrast(strong, ink) >= ChartMetrics.barInkContrast) return ink;
    var low = 0.0;
    var high = 1.0;
    for (var step = 0; step < _barInkSteps; step++) {
      final middle = (low + high) / 2;
      final bar = Color.lerp(ground, ink, middle)!;
      if (_contrast(strong, bar) >= ChartMetrics.barInkContrast) {
        low = middle;
      } else {
        high = middle;
      }
    }
    return Color.lerp(ground, ink, low)!;
  }

  final List<Color> slots;

  /// Per slot, the ink of the flat lines the chart worked out, so they never
  /// read as what the person wrote (L78).
  final List<Color> computed;

  /// Per slot, the ink of a line over filled bars, which reads on the bar and
  /// beside it (L92), and of the trend everywhere (L110): in dark a bar's ink
  /// would make it the values' shadow.
  final List<Color> strong;

  /// Per slot, a filled bar's ink: soft enough that [strong] reads on it.
  final List<Color> bars;
  final Color grid;

  /// The card's ground: the ring around a mark and the edge of a trend over
  /// noisy strokes (L111). Nothing is drawn in it over filled bars, or one under
  /// it would read as broken (L90).
  final Color ground;
  final Color cursor;

  /// The zero line bars stand on (L61): above a gridline, under the bars'
  /// own edges.
  final Color baseline;

  /// The reference lines' one ink, no slot's: a level of the axis belongs to
  /// no series (§17 EI). Quieter than the text's `onSurfaceVariant`, which in
  /// dark has the lightness of the first slot's goal line.
  final Color reference;

  /// Theirs over bars, where [reference] is too close to a bar's own ink.
  final Color referenceOverBars;

  /// The thin line that ties a moved label to its own line (L95).
  final Color leader;

  /// [slot]'s ink.
  Color of(int slot) => slots[slot % slots.length];

  /// [slot]'s computed ink.
  Color computedOf(int slot) => computed[slot % computed.length];

  /// [slot]'s flat lines' ink: strong where the marks are [filled] bars (L92),
  /// or the lines would be lost on them.
  Color levelOf(int slot, {required bool filled}) =>
      filled ? strongOf(slot) : computedOf(slot);

  /// [slot]'s strong ink.
  Color strongOf(int slot) => strong[slot % strong.length];

  /// [slot]'s filled bars' ink.
  Color barOf(int slot) => bars[slot % bars.length];

  /// The reference lines' ink, and their marks' in the key: [overMarks], where
  /// they stand over bars, filled or stroked.
  Color referenceInk({required bool overMarks}) =>
      overMarks ? referenceOverBars : reference;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SeriesPlotInks &&
          listEquals(other.slots, slots) &&
          listEquals(other.computed, computed) &&
          listEquals(other.strong, strong) &&
          listEquals(other.bars, bars) &&
          other.grid == grid &&
          other.ground == ground &&
          other.cursor == cursor &&
          other.baseline == baseline &&
          other.reference == reference &&
          other.referenceOverBars == referenceOverBars &&
          other.leader == leader;

  @override
  int get hashCode => Object.hash(
    Object.hashAll(slots),
    Object.hashAll(computed),
    Object.hashAll(strong),
    Object.hashAll(bars),
    grid,
    ground,
    cursor,
    baseline,
    reference,
    referenceOverBars,
    leader,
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
      inks.ground,
      _TrendPaint(inks, marks, geometry),
      marks,
      geometry,
    ),
    SeriesPlotBars() => _BarPaints(
      inks,
      _TrendPaint(inks, marks, geometry),
      marks,
      geometry,
    ),
  };

  /// What stands under every series' lines: a line's or a stroked bar chart's
  /// whole drawing, a filled one's bars.
  void paintMarks(Canvas canvas, Paint ground);

  /// What stands over every series' filled bars (`polish.md` §9): nothing where
  /// the marks are strokes.
  void paintLines(Canvas canvas);
}

/// The trend's one solid stroke (L97), a line's and a bar chart's alike,
/// always over the values it smooths (L98) and in the strong ink (L110), on an
/// edge of the ground where [SeriesPlotMarks.averageEdged] asks for one.
final class _TrendPaint {
  _TrendPaint(SeriesPlotInks inks, this.marks, SeriesPlotGeometry geometry)
    : _line = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = switch (marks) {
          SeriesPlotBars(dense: false) => ChartMetrics.trendOverBarsWidth,
          _ when geometry.marks.length > 1 =>
            ChartMetrics.trendLineWidthSeveral,
          _ => ChartMetrics.trendLineWidth,
        }
        ..color = inks.strongOf(marks.series.slot),
      _edge = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = SeriesPlotGeometry.edgedTrendWidth(
          several: geometry.marks.length > 1,
        )
        ..color = inks.ground;

  final SeriesPlotMarks marks;
  final Paint _line;
  final Paint _edge;

  void paint(Canvas canvas) {
    if (!marks.hasAverage) return;
    if (marks.averageEdged) canvas.drawPath(marks.average, _edge);
    canvas.drawPath(marks.average, _line);
  }
}

final class _LinePaints implements _SeriesPaints {
  _LinePaints(
    Color ink,
    Color ground,
    this.trend,
    this.line,
    SeriesPlotGeometry geometry,
  ) : goal = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = geometry.snapWidth(ChartMetrics.goalLineWidth)
        ..color = ink,
      measured = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = line.dense
            ? ChartMetrics.denseLineWidth
            : ChartMetrics.measuredLineWidth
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
        ..strokeCap = _dotCap(line)
        ..strokeWidth = _dotWidth(line)
        ..color = ink,
      dotRing = Paint()
        ..strokeCap = _dotCap(line)
        ..strokeWidth = _dotWidth(line) + 2 * ChartMetrics.dotRingWidth
        ..color = ground,
      fill = Paint()..color = ink;

  static StrokeCap _dotCap(SeriesPlotLine line) =>
      line.series.square ? StrokeCap.square : StrokeCap.round;

  static double _dotWidth(SeriesPlotLine line) => line.series.square
      ? ChartMetrics.dotDiameter - ChartMetrics.squareMarkInset
      : ChartMetrics.dotDiameter;

  final _TrendPaint trend;
  final SeriesPlotLine line;
  final Paint goal;
  final Paint measured;
  final Paint bridge;
  final Paint later;
  final Paint laterRing;
  final Paint dot;
  final Paint dotRing;
  final Paint fill;

  /// Goal, bridges, the later line and its rings, the measured line, the
  /// trend, the dots in their rings, the latest mark (`polish.md` §9): the
  /// trend lies on the values and passes under every mark of a day (L98).
  @override
  void paintMarks(Canvas canvas, Paint ground) {
    if (line.goalY != null) canvas.drawPath(line.goal, goal);
    canvas.drawPath(line.bridges, bridge);
    if (line.laterVertices.isNotEmpty) {
      canvas.drawPath(line.later, later);
    }
    if (line.laterDotCentres.isNotEmpty) {
      canvas
        ..drawPath(line.laterDots, ground)
        ..drawPath(line.laterDots, laterRing);
    }
    canvas.drawPath(line.measured, measured);
    trend.paint(canvas);
    if (line.dots.isNotEmpty) {
      canvas
        ..drawRawPoints(ui.PointMode.points, line.dots, dotRing)
        ..drawRawPoints(ui.PointMode.points, line.dots, dot);
    }
    final latest = line.latest;
    if (latest == null) return;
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

  @override
  void paintLines(Canvas canvas) {}
}

/// A bar chart's paints (`polish.md` §4): at most four draw calls a series —
/// the bars, the later bars, the goal and the trend — and one more for the edge
/// of a trend over the dense form's strokes. Filled bars take their
/// own softer ink, so that the goal and the trend read on them in the strong
/// one with no ground between (L90, L92). The dense form's strokes are stacked
/// and inked as a line chart's marks are.
final class _BarPaints implements _SeriesPaints {
  _BarPaints(
    SeriesPlotInks inks,
    this.trend,
    this.bars,
    SeriesPlotGeometry geometry,
  ) : body = bars.stroked
          ? (Paint()
              ..style = PaintingStyle.stroke
              ..strokeCap = StrokeCap.round
              ..strokeJoin = StrokeJoin.round
              ..strokeWidth = ChartMetrics.measuredLineWidth
              ..color = inks.of(bars.series.slot))
          : (Paint()..color = inks.barOf(bars.series.slot)),
      later = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeJoin = StrokeJoin.round
        ..strokeWidth = bars.laterStroke
        ..color = inks.of(bars.series.slot),
      goal = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.butt
        ..strokeWidth = geometry.snapWidth(ChartMetrics.goalLineWidth)
        ..color = bars.filled
            ? inks.strongOf(bars.series.slot)
            : inks.of(bars.series.slot);

  final _TrendPaint trend;
  final SeriesPlotBars bars;
  final Paint body;
  final Paint later;
  final Paint goal;

  @override
  void paintMarks(Canvas canvas, Paint ground) {
    if (bars.stroked) {
      if (bars.goalY != null) canvas.drawPath(bars.goal, goal);
      if (bars.hasLater) canvas.drawPath(bars.later, later);
      if (bars.hasBars) canvas.drawPath(bars.bars, body);
      trend.paint(canvas);
      return;
    }
    if (bars.hasBars) canvas.drawPath(bars.bars, body);
    if (bars.hasLater) canvas.drawPath(bars.later, later);
  }

  @override
  void paintLines(Canvas canvas) {
    if (bars.stroked) return;
    if (bars.goalY != null) canvas.drawPath(bars.goal, goal);
    trend.paint(canvas);
  }
}

/// The plot's layer: gridlines and the baseline, then each series' marks
/// from the last series to the first, then the lines that stand over every
/// series' filled bars, in the same order (`polish.md` §9). The flat lines
/// stand under marks that are strokes and over filled bars; the reference
/// lines under every mark on a line chart, and on a bar chart over the bars
/// and the flat lines. Lines lie straight on the bars, with nothing of the
/// ground between (L90). The leaders come last, in the gap after the plot's
/// box, where the label column begins (L95).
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
        ..strokeWidth = geometry.snapWidth(ChartMetrics.referenceLineWidth)
        ..color = inks.referenceInk(overMarks: geometry.referencesOverMarks),
      _leader = Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = ChartMetrics.levelLeaderWidth
        ..color = inks.leader,
      _levels = [
        for (final marks in geometry.marks)
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeCap = StrokeCap.butt
            ..strokeWidth = geometry.snapWidth(ChartMetrics.statLineWidth)
            ..color = inks.levelOf(marks.series.slot, filled: marks.filled),
      ],
      _levelDots = [
        for (final marks in geometry.marks)
          Paint()
            ..strokeCap = StrokeCap.round
            ..strokeWidth = geometry.snapWidth(ChartMetrics.extremesDotWidth)
            ..color = inks.levelOf(marks.series.slot, filled: marks.filled),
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
  final Paint _leader;

  /// Per series, the paint of its flat lines' dashes and of their dots.
  final List<Paint> _levels;
  final List<Paint> _levelDots;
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
    if (!geometry.filled) _paintLevels(canvas);
    for (var index = _series.length - 1; index >= 0; index--) {
      _series[index].paintMarks(canvas, _ground);
    }
    if (geometry.filled) _paintLevels(canvas);
    if (references != null && geometry.referencesOverMarks) {
      canvas.drawPath(references, _reference);
    }
    for (var index = _series.length - 1; index >= 0; index--) {
      _series[index].paintLines(canvas);
    }
    final leaders = geometry.leaders;
    if (leaders != null) canvas.drawPath(leaders, _leader);
  }

  void _paintLevels(Canvas canvas) {
    for (var index = _levels.length - 1; index >= 0; index--) {
      final SeriesPlotMarks(:levels, :levelDots) = geometry.marks[index];
      if (levelDots != null) {
        canvas.drawRawPoints(ui.PointMode.points, levelDots, _levelDots[index]);
      }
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
/// tints the read bucket, draws its measured bars again in the strong ink
/// (L106) and fills its later ones half-way with it (L116); the hairline and
/// the marks, each on its own bar's middle, stand on the tint only where no bar
/// shows the state — the dense form, a later bar too narrow to be hollow, none
/// high enough to see — so nothing crosses the bar read.
class SeriesCursorPainter extends CustomPainter {
  SeriesCursorPainter({
    required this.geometry,
    required this.inks,
    required this.cursor,
  }) : _hairline = Paint()
         ..color = inks.cursor
         ..strokeWidth = geometry.snapWidth(ChartMetrics.cursorLineWidth),
       _tint = Paint()
         ..color = inks
             .strongOf(geometry.marks.firstOrNull?.series.slot ?? 0)
             .withValues(alpha: ChartMetrics.barCursorTint),
       _ground = Paint()..color = inks.ground,
       _bars = [
         for (final marks in geometry.marks)
           Paint()..color = inks.strongOf(marks.series.slot),
       ],
       _laterFills = [
         for (final marks in geometry.marks)
           Paint()
             ..color = inks
                 .strongOf(marks.series.slot)
                 .withValues(alpha: ChartMetrics.laterReadFill),
       ],
       _laterBars = [
         for (final marks in geometry.marks)
           Paint()
             ..style = PaintingStyle.stroke
             ..strokeCap = StrokeCap.butt
             ..strokeJoin = StrokeJoin.round
             ..strokeWidth = switch (marks) {
               SeriesPlotLine() => 0,
               SeriesPlotBars(:final laterStroke) => laterStroke,
             }
             ..color = inks.strongOf(marks.series.slot),
       ],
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
  final Paint _tint;
  final Paint _ground;

  /// Per series, the paint of its bar while it is read.
  final List<Paint> _bars;

  /// The same of a later one: its inside and its outline.
  final List<Paint> _laterFills;
  final List<Paint> _laterBars;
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
      canvas.drawRRect(box, _tint);
      if (_paintBars(canvas, day)) return;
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
      final at = Offset(
        geometry.markXOf(index, day),
        geometry.yOf(data.values[i]),
      );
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

  /// Draws every series' bar of [day] in its strong ink, a later one half
  /// filled, and whether one of them is high enough to say which bucket is read.
  bool _paintBars(Canvas canvas, int day) {
    var highest = 0.0;
    for (var index = geometry.marks.length - 1; index >= 0; index--) {
      final marks = geometry.marks[index];
      if (marks is! SeriesPlotBars) continue;
      if (marks.barOn(day) case final bar?) {
        canvas.drawRRect(bar, _bars[index]);
        highest = math.max(highest, bar.height);
      } else if (marks.laterBarOn(day) case (:final outline, :final height)) {
        canvas
          ..drawPath(outline, _laterFills[index])
          ..drawPath(outline, _laterBars[index]);
        highest = math.max(highest, height);
      }
    }
    return highest >= ChartMetrics.barReadMinHeight;
  }

  @override
  bool shouldRepaint(SeriesCursorPainter oldDelegate) =>
      !identical(oldDelegate.geometry, geometry) ||
      oldDelegate.inks != inks ||
      oldDelegate.cursor != cursor;
}
