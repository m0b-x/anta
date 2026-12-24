part of 'series_plot_geometry.dart';

/// What a label of the plot's column stands for (`polish.md` §7): a goal, a
/// lone series' flat line, the zero bars stand on, a reference line — all
/// lines the plot draws, whose labels move apart rather than fall away (L95) —
/// or a gridline's number, which gives way to them.
enum SeriesPlotLabelRole { goal, level, zero, reference, tick }

/// One label of the plot's column: whose it is, the line it names and where
/// it stands. Its words and its ink are the widget's: no text reaches the
/// geometry or a painter.
@immutable
final class SeriesPlotLabel {
  const SeriesPlotLabel._({
    required this.role,
    required this.index,
    required this.y,
    required this.placedY,
  });

  final SeriesPlotLabelRole role;

  /// Its place in the list its [role] comes from: a goal's series, a level in
  /// the lone series' [SeriesPlotSeries.levels], a reference line as given, or
  /// the zero's and a tick's value in [SeriesAxisFit.ticks].
  final int index;

  /// Its line's y, and the label's own centre, which is the same where no
  /// other label asked for the room.
  final double y;
  final double placedY;

  /// Whether it stands so far from its line that a leader ties the two.
  bool get led => (placedY - y).abs() > ChartMetrics.levelLabelShift;
}

/// A label that asks for a place. [y] is its line's, or the one's that stands
/// for a flat line not drawn; [order] is its own line before the snap to device
/// pixels, so two lines on one pixel row are named in their values' order.
typedef _WantedLabel = ({
  SeriesPlotLabelRole role,
  int index,
  double y,
  double order,
});

/// The plot's label column over [marks] and the lines at [referenceYs], each
/// label [SeriesPlotGeometry.labelPitch] from the next at least; the leaders
/// of those that moved, null for none; and the gridlines, one under every
/// tick that prints and no other (L100). [zeroY] is the baseline's centre,
/// null on a chart that has none.
({List<SeriesPlotLabel> labels, Path? leaders, Path grid}) _labelsOf(
  SeriesPlotGeometry geometry,
  List<SeriesPlotMarks> marks,
  List<SeriesPlotReference> references,
  List<double?> referenceYs, {
  double? zeroY,
}) {
  final SeriesPlotGeometry(:labelPitch, :size, :fit) = geometry;
  final wanted = <_WantedLabel>[
    for (final (index, one) in marks.indexed)
      if ((one.goalY, one.series.goal) case (final y?, final goal?))
        (
          role: SeriesPlotLabelRole.goal,
          index: index,
          y: y,
          order: geometry.yOf(goal),
        ),
    // Several series' flat lines keep the key: their labels do not fit (L107).
    if (marks.length == 1) ..._levelLabelsOf(geometry, marks.single),
    if (zeroY != null)
      for (final (index, tick) in fit.ticks.indexed)
        if (tick == 0)
          (
            role: SeriesPlotLabelRole.zero,
            index: index,
            y: zeroY,
            order: geometry.yOf(0),
          ),
  ];
  for (final (index, y) in referenceYs.indexed) {
    // One past the plot's height keeps its line, and its number in the key.
    if (y == null || wanted.length * labelPitch > size.height) continue;
    wanted.add((
      role: SeriesPlotLabelRole.reference,
      index: index,
      y: y,
      order: geometry.yOf(references[index].value),
    ));
  }

  final labels = _placed(wanted, labelPitch, size.height);
  Path? leaders;
  // Strokes of two widths snap apart by a part of a pixel, which may turn two
  // lines at one value over: a leader never starts above the one before it.
  var from = 0.0;
  for (final label in labels) {
    from = math.max(from, label.y);
    if (!label.led) continue;
    (leaders ??= Path())
      ..moveTo(size.width, from)
      ..lineTo(
        size.width + ChartMetrics.gutterGap - ChartMetrics.levelLeaderInset,
        label.placedY,
      );
  }

  final grid = Path();
  final gridHeight = geometry.snapWidth(ChartMetrics.gridLineWidth);
  final lines = labels.length;
  for (final (index, tick) in fit.ticks.indexed) {
    // Zero's line is the baseline (L61), its label placed above.
    if (zeroY != null && tick == 0) continue;
    final top = geometry.snap(geometry.yOf(tick) - gridHeight / 2);
    final y = top + gridHeight / 2;
    if (labels
        .take(lines)
        .any((label) => (label.placedY - y).abs() < labelPitch)) {
      continue;
    }
    grid.addRect(Rect.fromLTWH(0, top, size.width, gridHeight));
    labels.add(
      SeriesPlotLabel._(
        role: SeriesPlotLabelRole.tick,
        index: index,
        y: y,
        placedY: y,
      ),
    );
  }
  return (labels: labels, leaders: leaders, grid: grid);
}

/// The labels of [marks]' flat lines, in [SeriesPlotLevelKind]'s order: one
/// for each line there is, those that give way to a line they would touch
/// included.
List<_WantedLabel> _levelLabelsOf(
  SeriesPlotGeometry geometry,
  SeriesPlotMarks marks,
) {
  final levels = marks.series.levels;
  final drawn = [
    for (var index = 0; index < levels.length; index++)
      if (levels[index].value.isFinite) index,
  ];
  return [
    for (final kind in SeriesPlotLevelKind.values)
      for (final (at, index) in drawn.indexed)
        if (levels[index].kind == kind)
          (
            role: SeriesPlotLabelRole.level,
            index: index,
            y: marks.levelYs[at],
            order: geometry.yOf(levels[index].value),
          ),
  ];
}

/// [wanted] in the column, moved apart by the least total squared distance
/// that leaves [pitch] between any two and all of them on the plot (L95):
/// pool-adjacent-violators over each one's y less its rank's pitches. Lines
/// at one value, or nearer than [ChartMetrics.levelLabelTie], which is only how
/// a mean of it was rounded, keep the order they were given in.
List<SeriesPlotLabel> _placed(
  List<_WantedLabel> wanted,
  double pitch,
  double height,
) {
  final ranked = [for (var at = 0; at < wanted.length; at++) at]
    ..sort((a, b) {
      final byOrder = wanted[a].order.compareTo(wanted[b].order);
      return byOrder != 0 ? byOrder : a.compareTo(b);
    });
  for (var from = 0, to = 1; from < ranked.length; from = to++) {
    while (to < ranked.length &&
        wanted[ranked[to]].order - wanted[ranked[to - 1]].order <
            ChartMetrics.levelLabelTie) {
      to++;
    }
    ranked.setRange(from, to, ranked.sublist(from, to)..sort());
  }
  final blocks = <({double sum, int count})>[];
  for (final (rank, at) in ranked.indexed) {
    var block = (sum: wanted[at].y - rank * pitch, count: 1);
    while (blocks.isNotEmpty &&
        blocks.last.sum / blocks.last.count >= block.sum / block.count) {
      final before = blocks.removeLast();
      block = (sum: before.sum + block.sum, count: before.count + block.count);
    }
    blocks.add(block);
  }
  final lowest = math.max(0.0, height - (wanted.length - 1) * pitch);
  final labels = <SeriesPlotLabel>[];
  for (final (:sum, :count) in blocks) {
    final top = (sum / count).clamp(0.0, lowest);
    for (var k = 0; k < count; k++) {
      final rank = labels.length;
      final (:role, :index, :y, order: _) = wanted[ranked[rank]];
      labels.add(
        SeriesPlotLabel._(
          role: role,
          index: index,
          y: y,
          placedY: top + rank * pitch,
        ),
      );
    }
  }
  return labels;
}
