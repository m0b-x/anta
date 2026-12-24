part of 'series_plot_geometry.dart';

/// A bar chart's marks (`bars.md` §2): the measured bars, the later ones as
/// hollow outlines (L115); the flat lines, the goal and, on daily bars, the
/// trend lie straight on every series' filled bars and cut none (L90). Where a
/// bar would be narrower than [ChartMetrics.barMinWidth], [bars] holds the
/// dense form instead (DD, L67).
final class SeriesPlotBars extends SeriesPlotMarks {
  SeriesPlotBars._({
    required super.series,
    required super.goal,
    required super.firstIndex,
    required super.endIndex,
    required super.days,
    required super.average,
    required super.averageVertices,
    required super.averageEdged,
    required super.levels,
    required super.levelDots,
    required super.levelYs,
    required this.bars,
    required this.dense,
    required this.stroked,
    required this.later,
    required this.laterStroke,
    required List<RRect> shapes,
    required Int32List shapeIndices,
    required List<SeriesPlotLaterBar> laterShapes,
    required Int32List laterShapeIndices,
    required this.laterRects,
    required this.vertices,
    required this.laterVertices,
    super.goalY,
  }) : _shapes = shapes,
       _shapeIndices = shapeIndices,
       _laterShapes = laterShapes,
       _laterShapeIndices = laterShapeIndices,
       super._();

  /// The measured bars, one rounded rectangle each from the baseline up, or
  /// down for a value below zero (L62); in the dense form, the columns'
  /// outline to fill — or, of several series, the line through them
  /// ([stroked]).
  final Path bars;

  /// Whether [bars] is the dense form (DD).
  final bool dense;

  /// Whether [bars] is a line to stroke rather than an area to fill: the
  /// dense form of two to four series, where filled columns would hide
  /// every series behind the first (L67). Its goal, its trend and its flat
  /// lines are then painted as a line chart's.
  final bool stroked;

  @override
  bool get filled => !stroked;

  /// The later bars' outlines, whole and solid (L115) — one dashed stroke each
  /// where a bar is under [ChartMetrics.laterBarMinHollow] wide — or the dense
  /// form's later line (L68); dashes laid out here, never per frame.
  final Path later;

  /// The stroke [later] takes, a hollow bar's in whole device pixels.
  final double laterStroke;

  /// Each later bar's left, top, right and bottom in turn, as [barRects] are
  /// the measured ones'.
  final Float32List laterRects;

  /// Each measured bar's shape in [bars], and beside it, ascending, the index
  /// of its value in the series' data; none in the dense form.
  final List<RRect> _shapes;
  final Int32List _shapeIndices;

  /// The same of each hollow later bar.
  final List<SeriesPlotLaterBar> _laterShapes;
  final Int32List _laterShapeIndices;

  /// Each measured bar's left, top, right and bottom in turn: what the widths
  /// and the bound on bars are checked against.
  @visibleForTesting
  Float32List get barRects => Float32List.fromList([
    for (final shape in _shapes) ...[
      shape.left,
      shape.top,
      shape.right,
      shape.bottom,
    ],
  ]);

  /// The dense form's columns, x and y in turn — a column's centre and its
  /// value farthest from zero — and its later columns' (with the last
  /// measured column first where there is one).
  final Float32List vertices;
  final Float32List laterVertices;

  /// Whether [bars] holds anything to draw.
  bool get hasBars => _shapes.isNotEmpty || vertices.isNotEmpty;

  /// Whether [later] holds anything to draw.
  bool get hasLater => laterRects.isNotEmpty || laterVertices.length >= 4;

  /// The measured bar of [day], which the cursor draws again in the strong ink
  /// (L106): two binary searches, since a drag asks for it at every bucket.
  /// Null where none stands — no value, a zero, a later bar, the dense form.
  RRect? barOn(int day) => _on(day, _shapes, _shapeIndices);

  /// The hollow later bar of [day], which the cursor fills half-way (L116).
  /// Null where none stands, a later bar too narrow to be hollow included.
  SeriesPlotLaterBar? laterBarOn(int day) =>
      _on(day, _laterShapes, _laterShapeIndices);

  T? _on<T extends Object>(int day, List<T> shapes, Int32List indices) {
    final days = series.data.days;
    final index = chartDayLowerBound(days, day);
    if (index >= days.length || days[index] != day) return null;
    final at = chartDayLowerBound(indices, index);
    return at < indices.length && indices[at] == index ? shapes[at] : null;
  }
}

/// A hollow later bar as it is laid out: the middle of its outline, open at the
/// baseline, and how high the bar stands, below zero too.
typedef SeriesPlotLaterBar = ({Path outline, double height});

/// [SeriesPlotGeometry.bar]'s body.
SeriesPlotGeometry _barGeometry({
  required List<SeriesPlotSeries> series,
  required SeriesAxisFit fit,
  required int startDay,
  required int endDay,
  required Size size,
  required bool average,
  required List<SeriesPlotReference> references,
  required ChartBucket bucket,
  required int weekStart,
  required double devicePixelRatio,
  required double labelPitch,
}) {
  final frame = SeriesPlotGeometry._(
    size: size,
    startDay: startDay,
    endDay: endDay,
    fit: fit,
    average: average,
    devicePixelRatio: devicePixelRatio,
    labelPitch: labelPitch,
    grid: Path(),
    marks: const [],
    bucket: bucket,
    weekStart: weekStart,
    slotted: true,
  );
  if (fit.isEmpty || series.isEmpty) return frame;
  final baselineHeight = frame.snapWidth(ChartMetrics.baselineWidth);
  final baselineTop = frame.snap(frame.yOf(0) - baselineHeight / 2);
  final baseline = Path()
    ..addRect(Rect.fromLTWH(0, baselineTop, size.width, baselineHeight));
  final zeroY = baselineTop + baselineHeight / 2;

  // One width for every bar (`bars.md` §3): rounded once to whole device
  // pixels, so no bar is a pixel wider than its neighbour. Where the share
  // gives less than the least width, bars of the least width stand while
  // their group leaves [ChartMetrics.barGroupMinGap] of the slot: bars
  // before lines.
  final count = series.length;
  final raw = math.min(
    ChartMetrics.barMaxWidth,
    (frame.slotWidth * ChartMetrics.barGroupShare -
            (count - 1) * ChartMetrics.barInnerGap) /
        count,
  );
  final shared = raw >= ChartMetrics.barMinWidth;
  final dense =
      !shared &&
      !(count * ChartMetrics.barMinWidth +
              (count - 1) * ChartMetrics.barInnerGap <=
          frame.slotWidth - ChartMetrics.barGroupMinGap);
  final width = dense
      ? 0.0
      : math.max(
              1.0,
              ((shared ? raw : ChartMetrics.barMinWidth) * devicePixelRatio)
                  .roundToDouble(),
            ) /
            devicePixelRatio;
  final group = dense
      ? 0.0
      : count * width + (count - 1) * ChartMetrics.barInnerGap;

  final referenceYs = SeriesPlotGeometry._referenceYsOf(frame, references);
  final referenceStrokes = SeriesPlotGeometry._referenceStrokesOf(
    frame,
    references,
    referenceYs,
  );
  final marks = <SeriesPlotBars>[
    for (var index = 0; index < count; index++)
      _barsOf(
        frame,
        series[index],
        place: index,
        window: fit.windows[index],
        goalPlace: fit.goals[index],
        zeroY: zeroY,
        width: width,
        group: group,
        filled: count == 1,
        referenceStrokes: referenceStrokes,
      ),
  ];
  final (:labels, :leaders, :grid) = _labelsOf(
    frame,
    marks,
    references,
    referenceYs,
    zeroY: zeroY,
  );
  return SeriesPlotGeometry._(
    size: size,
    startDay: startDay,
    endDay: endDay,
    fit: fit,
    average: average,
    devicePixelRatio: devicePixelRatio,
    labelPitch: labelPitch,
    grid: grid,
    marks: marks,
    labels: labels,
    leaders: leaders,
    bucket: bucket,
    weekStart: weekStart,
    slotted: true,
    baseline: baseline,
    barGroupWidth: group,
    referencePath: SeriesPlotGeometry._referencePathOf(frame, referenceYs),
    referenceYs: referenceYs,
    referencesOverMarks: SeriesPlotGeometry.referencesOver(ChartKind.bar),
  );
}

/// One series' bars, standing [place]-th in each bucket's group (L60): a
/// series keeps its place whether the others have a value there or not.
/// A [width] of zero is the dense form, [filled] for a chart of one series.
SeriesPlotBars _barsOf(
  SeriesPlotGeometry geometry,
  SeriesPlotSeries series, {
  required int place,
  required (int, int) window,
  required SeriesGoalPlace goalPlace,
  required double zeroY,
  required double width,
  required double group,
  required bool filled,
  required List<_LevelStroke> referenceStrokes,
}) {
  final (goalPath, goalY) = SeriesPlotGeometry._goalOf(
    geometry,
    series,
    goalPlace,
  );
  final levels = SeriesPlotGeometry._levelsOf(
    geometry,
    series,
    goalY,
    referenceStrokes,
  );
  final (from, to) = window;
  final data = series.data;
  final bars = Path();
  final later = Path();
  final averagePath = Path();
  final days = <int>[];
  final shapes = <RRect>[];
  final shapeIndices = <int>[];
  final laterRects = <double>[];
  final vertices = <double>[];
  final laterVertices = <double>[];
  final averageVertices = <double>[];
  final laterShapes = <SeriesPlotLaterBar>[];
  final laterShapeIndices = <int>[];
  final hollow = width > ChartMetrics.laterBarMinHollow - _distanceNoise;
  final laterStroke = width <= 0
      ? ChartMetrics.bridgeWidth
      : !hollow
      ? ChartMetrics.laterBarStroke
      : geometry.snapWidth(
          width > ChartMetrics.laterBarThinBelow - _distanceNoise
              ? ChartMetrics.laterBarStroke
              : ChartMetrics.laterBarStrokeThin,
        );
  // A value that is not a finite number is no value: no bar, no day for the
  // cursor.
  for (var i = from; i < to; i++) {
    if (data.values[i].isFinite) days.add(data.days[i]);
  }

  if (width > 0) {
    for (var i = from; i < to; i++) {
      final value = data.values[i];
      // A zero has no length to stand; the baseline's snapped centre is no
      // test of it, since it may stand half a pixel off zero's y.
      if (!value.isFinite || value == 0) continue;
      final y = geometry.yOf(value);
      final top = value > 0 ? math.min(y, zeroY) : zeroY;
      final bottom = value > 0 ? zeroY : math.max(y, zeroY);
      final left = geometry._barLeftOf(
        data.days[i],
        place,
        width: width,
        group: group,
      );
      final right = left + width;
      final radius = math.min(
        ChartMetrics.barCornerRadius,
        math.min(width / 2, bottom - top),
      );
      if (i < data.laterFrom) {
        final corner = Radius.circular(radius);
        final above = value > 0 ? corner : Radius.zero;
        final below = value > 0 ? Radius.zero : corner;
        final shape = RRect.fromLTRBAndCorners(
          left,
          top,
          right,
          bottom,
          topLeft: above,
          topRight: above,
          bottomLeft: below,
          bottomRight: below,
        );
        bars.addRRect(shape);
        shapes.add(shape);
        shapeIndices.add(i);
      } else {
        final far = value > 0 ? top : bottom;
        if (hollow) {
          final outline = _laterOutline(
            left,
            far,
            right,
            zeroY,
            radius: radius,
            stroke: laterStroke,
          );
          later.addPath(outline, Offset.zero);
          laterShapes.add((outline: outline, height: bottom - top));
          laterShapeIndices.add(i);
        } else {
          // From the far end, so that a whole dash stands at the value.
          final x = left + width / 2;
          _dash(
            later,
            x,
            far,
            x,
            zeroY,
            ChartMetrics.bridgeDash,
            ChartMetrics.bridgeDashGap,
          );
        }
        laterRects.addAll([left, top, right, bottom]);
      }
    }
  } else {
    _denseOf(
      geometry,
      data,
      from: from,
      to: to,
      zeroY: zeroY,
      filled: filled,
      into: bars,
      later: later,
      vertices: vertices,
      laterVertices: laterVertices,
    );
  }

  if (geometry.average) {
    _averageOf(geometry, data, from, to, averagePath, averageVertices);
  }

  final dense = width <= 0;
  final stroked = dense && !filled;
  return SeriesPlotBars._(
    series: series,
    goal: goalPath,
    goalY: goalY,
    firstIndex: from,
    endIndex: to,
    days: Int32List.fromList(days),
    bars: bars,
    dense: dense,
    stroked: stroked,
    later: later,
    laterStroke: laterStroke,
    average: averagePath,
    averageVertices: Float32List.fromList(averageVertices),
    // Over filled bars the edge would cut them (L90), and so it would the
    // strokes of a dense plot that still stand apart: a quarter of two values
    // is dense at 2.6 a slot, and a line chart of the same days has no edge.
    averageEdged:
        stroked &&
        geometry.average &&
        geometry.slotWidth < ChartMetrics.denseLineSpacing &&
        _swingsWide(geometry, data, [
          for (var i = from; i < math.min(to, data.laterFrom); i++)
            if (data.values[i].isFinite) i,
        ], several: true),
    levels: levels.dashes,
    levelDots: levels.dots,
    levelYs: levels.ys,
    shapes: shapes,
    shapeIndices: Int32List.fromList(shapeIndices),
    laterShapes: laterShapes,
    laterShapeIndices: Int32List.fromList(laterShapeIndices),
    laterRects: Float32List.fromList(laterRects),
    vertices: Float32List.fromList(vertices),
    laterVertices: Float32List.fromList(laterVertices),
  );
}

/// A hollow later bar's outline (L115), from the baseline to its [far] end on
/// either side of it and back: the middle of a [stroke] whose outer edge is the
/// bar's, its far corners of [radius] too, and no edge on the baseline, which
/// closes it.
Path _laterOutline(
  double left,
  double far,
  double right,
  double zeroY, {
  required double radius,
  required double stroke,
}) {
  final half = stroke / 2;
  final up = far <= zeroY;
  final inner = up ? math.min(far + half, zeroY) : math.max(far - half, zeroY);
  final turn = math.max(0.0, math.min(radius - half, (inner - zeroY).abs()));
  final side = up ? inner + turn : inner - turn;
  final corner = Radius.circular(turn);
  return Path()
    ..moveTo(left + half, zeroY)
    ..lineTo(left + half, side)
    ..arcToPoint(
      Offset(left + half + turn, inner),
      radius: corner,
      clockwise: up,
    )
    ..lineTo(right - half - turn, inner)
    ..arcToPoint(Offset(right - half, side), radius: corner, clockwise: up)
    ..lineTo(right - half, zeroY);
}

/// The dense form (DD, L67): per plot column — one logical pixel — the
/// value farthest from zero (L62) of the days whose slot centre falls in it,
/// one walk of the window. One series fills its columns from the baseline as
/// one outline per run; an empty column between two filled ones takes the
/// lower of their heights, so a missing day never shows as a seam that comes
/// and goes with where it lands — or none between two on either side of
/// zero. Several draw a line through the columns' values.
/// Both break where the series is split (L4). The later columns are the
/// later line's (L68), from the last measured column on.
void _denseOf(
  SeriesPlotGeometry geometry,
  ChartSeriesData data, {
  required int from,
  required int to,
  required double zeroY,
  required bool filled,
  required Path into,
  required Path later,
  required List<double> vertices,
  required List<double> laterVertices,
}) {
  final split = math.max(from, math.min(to, data.laterFrom));
  final spacing = seriesGapSpacing(data);
  int? runEnd;
  double? previousX;
  double? previousY;
  double? previousValue;
  int? previousDay;

  void column(int column, double value, int firstDay, int lastDay) {
    final y = geometry.yOf(value);
    final x = column + 0.5;
    final splits =
        previousX != null &&
        firstDay - previousDay! > spacing &&
        x - previousX! >= ChartMetrics.gapMinWidth;
    if (filled) {
      if (runEnd != null && !splits) {
        if (runEnd! < column) {
          final before = previousValue!;
          final bridge = before.sign * value.sign < 0
              ? zeroY
              : value.abs() < before.abs()
              ? y
              : previousY!;
          into
            ..lineTo(runEnd!.toDouble(), bridge)
            ..lineTo(column.toDouble(), bridge);
        }
        into.lineTo(column.toDouble(), y);
      } else {
        if (runEnd != null) {
          into
            ..lineTo(runEnd!.toDouble(), zeroY)
            ..close();
        }
        into
          ..moveTo(column.toDouble(), zeroY)
          ..lineTo(column.toDouble(), y);
      }
      into.lineTo(column + 1.0, y);
      runEnd = column + 1;
    } else {
      if (previousX == null || splits) {
        into.moveTo(x, y);
      } else {
        into.lineTo(x, y);
      }
    }
    previousX = x;
    previousY = y;
    previousValue = value;
    previousDay = lastDay;
    vertices.addAll([x, y]);
  }

  _columns(geometry, data, from, split, column);
  if (filled && runEnd != null) {
    into
      ..lineTo(runEnd!.toDouble(), zeroY)
      ..close();
  }

  if (vertices.isNotEmpty) {
    laterVertices.addAll([
      vertices[vertices.length - 2],
      vertices[vertices.length - 1],
    ]);
  }
  _columns(geometry, data, split, to, (column, value, _, _) {
    laterVertices.addAll([column + 0.5, geometry.yOf(value)]);
  });
  // A lone later column, with no measured one before it, draws nothing.
  if (laterVertices.length >= 4) {
    _dashAlong(
      later,
      laterVertices,
      ChartMetrics.bridgeDash,
      ChartMetrics.bridgeDashGap,
    );
  } else {
    laterVertices.clear();
  }
}

/// Walks `data[from, to)` once and hands [emit] each plot column that holds
/// a finite value: the column, its value farthest from zero (the earliest of
/// two as far), and its first and last day.
void _columns(
  SeriesPlotGeometry geometry,
  ChartSeriesData data,
  int from,
  int to,
  void Function(int column, double value, int firstDay, int lastDay) emit,
) {
  int? current;
  var farthest = 0.0;
  var firstDay = 0;
  var lastDay = 0;
  for (var i = from; i < to; i++) {
    final value = data.values[i];
    if (!value.isFinite) continue;
    final day = data.days[i];
    final column = geometry.xOf(day).floor();
    if (column != current) {
      if (current != null) emit(current, farthest, firstDay, lastDay);
      current = column;
      farthest = value;
      firstDay = day;
    } else if (value.abs() > farthest.abs()) {
      farthest = value;
    }
    lastDay = day;
  }
  if (current != null) emit(current, farthest, firstDay, lastDay);
}

/// The trend of a daily chart (DB), a line's and a bar chart's alike:
/// through the measured days' averages, split where the series is (L4) — no
/// bridge, since the values already show the stretch is empty — and bounded
/// per column as a line's runs are (§4.7 rule 2). None after today (CK).
void _averageOf(
  SeriesPlotGeometry geometry,
  ChartSeriesData data,
  int from,
  int to,
  Path into,
  List<double> out,
) {
  final end = math.max(from, math.min(to, data.laterFrom));
  final plotted = <int>[
    for (var i = from; i < end; i++)
      if (data.average[i].isFinite) i,
  ];
  final spacing = seriesGapSpacing(data);
  var runStart = 0;
  for (var p = 1; p <= plotted.length; p++) {
    final splits =
        p < plotted.length &&
        data.days[plotted[p]] - data.days[plotted[p - 1]] > spacing &&
        geometry.xOf(data.days[plotted[p]]) -
                geometry.xOf(data.days[plotted[p - 1]]) >=
            ChartMetrics.gapMinWidth;
    if (p < plotted.length && !splits) continue;
    final count = p - runStart;
    if (count >= 2) {
      final xs = Float64List(count);
      final ys = Float64List(count);
      for (var k = 0; k < count; k++) {
        final i = plotted[runStart + k];
        xs[k] = geometry.xOf(data.days[i]);
        ys[k] = geometry.yOf(data.average[i]);
      }
      final run = _vertices(xs, ys);
      into.moveTo(run[0], run[1]);
      for (var k = 2; k < run.length; k += 2) {
        into.lineTo(run[k], run[k + 1]);
      }
      out.addAll(run);
    }
    runStart = p;
  }
}

/// Whether the measured days of [data] at [indices] stand on average farther
/// from their trend than [ChartMetrics.trendEdgeSwing] strokes of it with an
/// edge (L111): nearer, the edge would hide the values the line lies on.
bool _swingsWide(
  SeriesPlotGeometry geometry,
  ChartSeriesData data,
  List<int> indices, {
  required bool several,
}) {
  var sum = 0.0;
  var count = 0;
  for (final i in indices) {
    if (!data.average[i].isFinite) continue;
    sum += (geometry.yOf(data.values[i]) - geometry.yOf(data.average[i])).abs();
    count++;
  }
  return sum >
      count *
          ChartMetrics.trendEdgeSwing *
          SeriesPlotGeometry.edgedTrendWidth(several: several);
}

/// [day]'s bucket counted from the epoch's: the day itself, its week (a
/// week starting on [weekStart]) or its month — integer maths, so the
/// cursor's paint finds a slot without a `DateTime`.
int _bucketIndex(int day, ChartBucket bucket, int weekStart) =>
    switch (bucket) {
      ChartBucket.day => day,
      ChartBucket.week => _floorDiv(
        chartBucketStart(day, ChartBucket.week, weekStart: weekStart),
        DateTime.daysPerWeek,
      ),
      ChartBucket.month => _monthIndexOf(day),
    };

/// The first day of the bucket [_bucketIndex] numbers [index].
int _bucketFirstDay(int index, ChartBucket bucket, int weekStart) {
  switch (bucket) {
    case ChartBucket.day:
      return index;
    case ChartBucket.week:
      // A week's first day is the epoch day whose weekday is [weekStart];
      // day 0 was a Thursday.
      return index * DateTime.daysPerWeek +
          (weekStart - DateTime.thursday) % DateTime.daysPerWeek;
    case ChartBucket.month:
      return chartDayOfDate(
        DateTime.utc(
          _floorDiv(index, DateTime.monthsPerYear),
          index % DateTime.monthsPerYear + 1,
        ),
      );
  }
}

/// The month of [day] as `year × 12 + month − 1`: the civil date from the
/// epoch day (Howard Hinnant's `civil_from_days`), without a `DateTime`.
int _monthIndexOf(int day) {
  const daysPerEra = 146097;
  final z = day + 719468;
  final era = _floorDiv(z, daysPerEra);
  final dayOfEra = z - era * daysPerEra;
  final yearOfEra =
      (dayOfEra - dayOfEra ~/ 1460 + dayOfEra ~/ 36524 - dayOfEra ~/ 146096) ~/
      365;
  final dayOfYear =
      dayOfEra - (365 * yearOfEra + yearOfEra ~/ 4 - yearOfEra ~/ 100);
  final shifted = (5 * dayOfYear + 2) ~/ 153;
  final month = shifted < 10 ? shifted + 3 : shifted - 9;
  final year = yearOfEra + era * 400 + (month <= 2 ? 1 : 0);
  return year * DateTime.monthsPerYear + month - 1;
}

/// [a] divided by [b] > 0, rounded down: `~/` rounds towards zero.
int _floorDiv(int a, int b) => (a - a % b) ~/ b;
