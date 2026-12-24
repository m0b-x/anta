import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../constants/chart_metrics.dart';
import '../../constants/form_metrics.dart';
import 'series_plot_geometry.dart';

/// The lines a chart works out itself, one stroke each and in the order they
/// are listed (`polish.md` L93): the low and the high share one, as they share
/// a switch (§18 FB).
enum ComputedLineKind { trend, mean, median, extremes }

/// A piece of a computed line's stroke in a small box: what the key under the
/// plot sets beside the line's name and the setup beside its switch
/// ([ComputedLineSample.glyph]), so a line is known by its shape and not by a
/// colour, which already names the value (`polish.md` L93, `lines.md` L86).
///
/// The patterns are the plot's own, drawn for a box
/// [ChartMetrics.computedKeyMarkWidth] wide and scaled with [size] from there,
/// so every size shows the same dashes and the same dots.
class ComputedLineSample extends StatelessWidget {
  const ComputedLineSample({
    super.key,
    required this.kind,
    required this.ink,
    this.size = const Size(
      ChartMetrics.computedKeyMarkWidth,
      ChartMetrics.computedKeyMarkHeight,
    ),
    this.strokeWidth = ChartMetrics.computedKeyStroke,
    this.scale = 1,
  }) : extremesOffset = ChartMetrics.extremesMarkGap / 2,
       trendRise = 0;

  /// The sample as a form row's glyph, in a glyph's box and as fixed in size
  /// (L86): square, so the low and the high stand further apart and the trend
  /// is a rising curve.
  const ComputedLineSample.glyph({
    super.key,
    required this.kind,
    required this.ink,
  }) : size = const Size.square(FormMetrics.glyphSize),
       strokeWidth = ChartMetrics.setupSampleStroke,
       scale = 1,
       extremesOffset = ChartMetrics.setupSampleOffset,
       trendRise = ChartMetrics.setupTrendRise;

  final ComputedLineKind kind;
  final Color ink;

  /// The box and the stroke at a scale of 1; the low's and the high's dots are
  /// as wide as the stroke.
  final Size size;
  final double strokeWidth;

  /// What the box and everything in it grow by: the scale of the text beside
  /// a sample that stands between words, 1 for one that does not follow it.
  final double scale;

  /// The low's and the high's distance from the box's centre, and the
  /// trend's at its two ends — 0 draws it level.
  final double extremesOffset;
  final double trendRise;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: size * scale,
    painter: _SamplePainter(
      kind: kind,
      ink: ink,
      size: size,
      strokeWidth: strokeWidth,
      scale: scale,
      extremesOffset: extremesOffset,
      trendRise: trendRise,
    ),
  );
}

/// Lays the sample out when it is made, so [paint] only strokes
/// (`lines.md` §12).
class _SamplePainter extends CustomPainter {
  _SamplePainter({
    required this.kind,
    required this.ink,
    required this.size,
    required this.strokeWidth,
    required this.scale,
    required this.extremesOffset,
    required this.trendRise,
  }) : _path = _pathOf(kind, size * scale, trendRise: trendRise * scale),
       _dots = _dotsOf(
         kind,
         size * scale,
         dot: strokeWidth * scale,
         extremesOffset: extremesOffset * scale,
       ),
       _line = Paint()
         ..style = PaintingStyle.stroke
         ..strokeCap = kind == ComputedLineKind.extremes
             ? StrokeCap.round
             : StrokeCap.butt
         ..strokeWidth = strokeWidth * scale
         ..color = ink;

  final ComputedLineKind kind;
  final Color ink;
  final Size size;
  final double strokeWidth;
  final double scale;
  final double extremesOffset;
  final double trendRise;

  final Path _path;

  /// The low's and the high's dots, x and y in turn; empty for the others.
  final Float32List _dots;
  final Paint _line;

  /// What the plot's patterns grow by in a box [width] wide.
  static double _patternScale(double width) =>
      width / ChartMetrics.computedKeyMarkWidth;

  static Path _pathOf(
    ComputedLineKind kind,
    Size size, {
    required double trendRise,
  }) {
    final path = Path();
    final width = size.width;
    final middle = size.height / 2;
    void dash(List<double> pattern) =>
        dashLevel(path, width, middle, pattern, scale: _patternScale(width));
    switch (kind) {
      case ComputedLineKind.trend:
        final low = middle + trendRise;
        final high = middle - trendRise;
        path.moveTo(0, low);
        if (trendRise == 0) {
          path.lineTo(width, high);
        } else {
          path.cubicTo(.35 * width, low, .45 * width, high, width, high);
        }
      case ComputedLineKind.mean:
        dash(ChartMetrics.meanDashes);
      case ComputedLineKind.median:
        dash(ChartMetrics.medianDashes);
      case ComputedLineKind.extremes:
        break;
    }
    return path;
  }

  static Float32List _dotsOf(
    ComputedLineKind kind,
    Size size, {
    required double dot,
    required double extremesOffset,
  }) {
    final dots = <double>[];
    if (kind == ComputedLineKind.extremes) {
      final middle = size.height / 2;
      for (final y in [middle - extremesOffset, middle + extremesOffset]) {
        dotLevel(
          dots,
          size.width,
          y,
          dot: dot,
          pitch: ChartMetrics.extremesDotPitch * _patternScale(size.width),
        );
      }
    }
    return Float32List.fromList(dots);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (kind == ComputedLineKind.extremes) {
      canvas.drawRawPoints(ui.PointMode.points, _dots, _line);
    } else {
      canvas.drawPath(_path, _line);
    }
  }

  @override
  bool shouldRepaint(_SamplePainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.ink != ink ||
      oldDelegate.size != size ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.scale != scale ||
      oldDelegate.extremesOffset != extremesOffset ||
      oldDelegate.trendRise != trendRise;
}
