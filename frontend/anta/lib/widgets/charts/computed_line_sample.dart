import 'package:material_ui/material_ui.dart';

import '../../constants/app_colors.dart';
import '../../constants/chart_metrics.dart';
import '../../constants/form_metrics.dart';
import 'series_plot_geometry.dart';

/// The lines a chart works out itself, one stroke each and in the order they
/// are listed (`lines.md` L81): the low and the high share one, as they share
/// a switch (§18 FB).
enum ComputedLineKind { trend, mean, median, extremes }

/// A piece of a computed line's stroke in a small box: what the key under the
/// plot sets beside the line's name and the setup beside its switch
/// ([ComputedLineSample.glyph]), so a line is known by its shape and not by a
/// colour, which already names the value (`lines.md` L81, L83, L86).
///
/// The patterns are the plot's own, drawn for a box
/// [ChartMetrics.computedKeyMarkWidth] wide and scaled with [size] from there,
/// so every size shows the same dashes.
class ComputedLineSample extends StatelessWidget {
  const ComputedLineSample({
    super.key,
    required this.kind,
    required this.ink,
    required this.bandInk,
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
    required this.bandInk,
  }) : size = const Size.square(FormMetrics.glyphSize),
       strokeWidth = ChartMetrics.setupSampleStroke,
       scale = 1,
       extremesOffset = ChartMetrics.setupSampleOffset,
       trendRise = ChartMetrics.setupTrendRise;

  final ComputedLineKind kind;

  /// The stroke's ink, and the trend's soft band's.
  final Color ink;
  final Color bandInk;

  /// The box and the stroke at a scale of 1.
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
      bandInk: bandInk,
      ground: Theme.of(context).colorScheme.rowGroup,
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
    required this.bandInk,
    required this.ground,
    required this.size,
    required this.strokeWidth,
    required this.scale,
    required this.extremesOffset,
    required this.trendRise,
  }) : _path = _pathOf(
         kind,
         size * scale,
         extremesOffset: extremesOffset * scale,
         trendRise: trendRise * scale,
       ),
       _line = _stroke(strokeWidth * scale, ink),
       _band = _stroke(ChartMetrics.trendBandWidth * scale, bandInk),
       _casing = _stroke(
         (strokeWidth + 2 * ChartMetrics.trendLineCasing) * scale,
         ground,
       );

  final ComputedLineKind kind;
  final Color ink;
  final Color bandInk;
  final Color ground;
  final Size size;
  final double strokeWidth;
  final double scale;
  final double extremesOffset;
  final double trendRise;

  final Path _path;
  final Paint _line;
  final Paint _band;
  final Paint _casing;

  static Paint _stroke(double width, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.butt
    ..strokeWidth = width
    ..color = color;

  static Path _pathOf(
    ComputedLineKind kind,
    Size size, {
    required double extremesOffset,
    required double trendRise,
  }) {
    final path = Path();
    final width = size.width;
    final middle = size.height / 2;
    void dash(double y, List<double> pattern) => dashLevel(
      path,
      width,
      y,
      pattern,
      scale: width / ChartMetrics.computedKeyMarkWidth,
    );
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
        dash(middle, ChartMetrics.meanDashes);
      case ComputedLineKind.median:
        dash(middle, ChartMetrics.medianDashes);
      case ComputedLineKind.extremes:
        dash(middle - extremesOffset, ChartMetrics.extremesDashes);
        dash(middle + extremesOffset, ChartMetrics.extremesDashes);
    }
    return path;
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (kind == ComputedLineKind.trend) {
      canvas
        ..drawPath(_path, _band)
        ..drawPath(_path, _casing);
    }
    canvas.drawPath(_path, _line);
  }

  @override
  bool shouldRepaint(_SamplePainter oldDelegate) =>
      oldDelegate.kind != kind ||
      oldDelegate.ink != ink ||
      oldDelegate.bandInk != bandInk ||
      oldDelegate.ground != ground ||
      oldDelegate.size != size ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.scale != scale ||
      oldDelegate.extremesOffset != extremesOffset ||
      oldDelegate.trendRise != trendRise;
}
