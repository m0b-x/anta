part of 'series_plot_geometry.dart';

/// A bar chart's marks (`bars.md` §2): the measured bars, the later ones as
/// dashed outlines; the goal and, on daily bars, the trend stand over every
/// series' bars, each with its casing (L66), and so do the flat lines, the
/// average's and the median's on their strips
/// ([SeriesPlotGeometry.levelStrips]). Where a bar would be
/// narrower than [ChartMetrics.barMinWidth], [bars] holds the dense form
/// instead (DD, L67).
final class SeriesPlotBars extends SeriesPlotMarks {
  SeriesPlotBars._({
    required super.series,
    required super.goal,
    required super.firstIndex,
    required super.endIndex,
    required super.days,
    required super.average,
    required super.averageVertices,
    required super.lifted,
    required super.banded,
    required super.levels,
    required super.levelYs,
    required this.bars,
    required this.dense,
    required this.stroked,
    required this.later,
    required this.barRects,
    required this.laterRects,
    required this.vertices,
    required this.laterVertices,
    super.goalY,
  }) : super._();

  /// The measured bars, one rounded rectangle each from the baseline up, or
  /// down for a value below zero (L62); in the dense form, the columns'
  /// outline to fill — or, of several series, the line through them
  /// ([stroked]).
  final Path bars;

  /// Whether [bars] is the dense form (DD).
  final bool dense;

  /// Whether [bars] is a line to stroke rather than an area to fill: the
  /// dense form of two to four series, where filled columns would hide
  /// every series behind the first (L67). Its trend and flat lines are then
  /// painted as a line chart's.
  final bool stroked;

  /// The later bars' dashed outlines (L63), or the dense form's later line
  /// (L68); dashes laid out here, never per frame.
  final Path later;

  /// Each measured bar's left, top, right and bottom in turn, and each
  /// later bar's: what the widths and the bound on bars are checked against.
  final Float32List barRects;
  final Float32List laterRects;

  /// The dense form's columns, x and y in turn — a column's centre and its
  /// value farthest from zero — and its later columns' (with the last
  /// measured column first where there is one).
  final Float32List vertices;
  final Float32List laterVertices;

  /// Whether [bars] holds anything to draw.
  bool get hasBars => barRects.isNotEmpty || vertices.isNotEmpty;

  /// Whether [later] holds anything to draw.
  bool get hasLater => laterRects.isNotEmpty || laterVertices.length >= 4;
}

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
}) {
  final grid = Path();
  final gridYs = <double>[];
  final frame = SeriesPlotGeometry._(
    size: size,
    startDay: startDay,
    endDay: endDay,
    fit: fit,
    average: average,
    devicePixelRatio: devicePixelRatio,
    grid: grid,
    gridYs: const [],
    marks: const [],
    bucket: bucket,
    weekStart: weekStart,
    slotted: true,
  );
  if (fit.isEmpty || series.isEmpty) return frame;
  final gridHeight = frame.snapWidth(ChartMetrics.gridLineWidth);
  for (final tick in fit.ticks) {
    final top = frame.snap(frame.yOf(tick) - gridHeight / 2);
    // Zero's line is the baseline (L61); its label stays.
    if (tick != 0) grid.addRect(Rect.fromLTWH(0, top, size.width, gridHeight));
    gridYs.add(top + gridHeight / 2);
  }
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
      ),
  ];
  final referenceYs = SeriesPlotGeometry._referenceYsOf(frame, references);
  final strips = marks.first.stroked
      ? null
      : _stripsOf(frame, marks, referenceYs, baseline.getBounds());
  final onStrips = strips?.references ?? const <int>{};
  return SeriesPlotGeometry._(
    size: size,
    startDay: startDay,
    endDay: endDay,
    fit: fit,
    average: average,
    devicePixelRatio: devicePixelRatio,
    grid: grid,
    gridYs: gridYs,
    marks: marks,
    bucket: bucket,
    weekStart: weekStart,
    slotted: true,
    baseline: baseline,
    barGroupWidth: group,
    referencePath: SeriesPlotGeometry._referencePathOf(frame, [
      for (final (at, y) in referenceYs.indexed)
        if (!onStrips.contains(at)) y,
    ]),
    referenceYs: referenceYs,
    referencesOverMarks: true,
    levelStrips: strips?.path,
    stripReferencePath: SeriesPlotGeometry._referencePathOf(frame, [
      for (final at in onStrips) referenceYs[at],
    ]),
    stripGoals: strips?.goals ?? const {},
  );
}

/// The strips of ground over filled bars, one path for all of them, and the
/// indices of the goals and of the reference lines that lie on one.
typedef _Strips = ({Path path, Set<int> goals, Set<int> references});

/// The ground under the average and the median lines of every one of [marks]
/// (L82): solid strips across the plot, since a casing in a line's own dashes
/// leaves bites in the bars that read as data. They are painted before any
/// flat line, so no strip cuts a neighbour; null where there is no flat line.
/// The low and the high have none: it would cut the lowest and the highest
/// bar off their own lines.
///
/// Strips closer than [ChartMetrics.statStripMergeGap] are one, and none
/// touches the [baseline]: an average of zero would erase the zero line and
/// the foot of every bar. So two either side of it stay two, however close.
///
/// A goal, or a reference line at one of [referenceYs], whose cased band
/// comes as near to a strip lies on it: the strip grows to hold the band, up
/// to the zero line, and one within reach only of the grown strip joins as
/// well, since that strip would cut its dashes. One on the zero line itself
/// has no side to stand on and joins none, as a flat line there has no strip.
_Strips? _stripsOf(
  SeriesPlotGeometry geometry,
  List<SeriesPlotBars> marks,
  List<double?> referenceYs,
  Rect baseline,
) {
  if (marks.every((one) => one.levelYs.isEmpty)) return null;
  // In whole device pixels, where two edges meet or do not: as fractions,
  // two on one pixel differ by a rounding.
  final ratio = geometry.devicePixelRatio;
  int pixel(double logical) => (logical * ratio).round();
  final height =
      geometry.snapWidth(ChartMetrics.statLineWidth) +
      2 * ChartMetrics.statStripCasing;
  final lineHeight = geometry.snapWidth(ChartMetrics.goalLineWidth);
  final casing = (ChartMetrics.lineCasing * ratio).ceil();
  final baselineTop = pixel(baseline.top);
  final baselineBottom = pixel(baseline.bottom);

  // Every span that may be part of a strip, top down: a flat line's own, and
  // a goal's or a reference line's band, which needs one of those near it.
  final spans = <({int from, int to, int? goal, int? reference})>[];
  void addFlat(double y) {
    final from = pixel(y - height / 2);
    final to = from + pixel(height);
    if (from <= baselineBottom && to >= baselineTop) return;
    spans.add((from: from, to: to, goal: null, reference: null));
  }

  void addBand(double? y, {int? goal, int? reference}) {
    if (y == null) return;
    final top = pixel(y - lineHeight / 2);
    if (top == baselineTop) return;
    final from = top - casing;
    final to = top + pixel(lineHeight) + casing;
    final above = top < baselineTop;
    spans.add((
      from: above ? from : math.max(from, baselineBottom),
      to: above ? math.min(to, baselineTop) : to,
      goal: goal,
      reference: reference,
    ));
  }

  for (final (at, one) in marks.indexed) {
    final levels = one.series.levels.where((level) => level.value.isFinite);
    for (final (index, level) in levels.indexed) {
      switch (level.kind) {
        case SeriesPlotLevelKind.mean || SeriesPlotLevelKind.median:
          addFlat(one.levelYs[index]);
        case SeriesPlotLevelKind.low || SeriesPlotLevelKind.high:
          break;
      }
    }
    addBand(one.goalY, goal: at);
  }
  for (final (at, y) in referenceYs.indexed) {
    addBand(y, reference: at);
  }
  spans.sort((a, b) => a.from.compareTo(b.from));

  final path = Path();
  final goals = <int>{};
  final references = <int>{};
  // Walks the spans in runs with less than the gap between two neighbours: a
  // run that holds a flat line is one strip, one of bands alone is none.
  for (var start = 0; start < spans.length;) {
    var bottom = spans[start].to;
    var end = start + 1;
    while (end < spans.length) {
      final next = spans[end];
      final near =
          (next.from - bottom) / ratio < ChartMetrics.statStripMergeGap;
      if (!near || bottom <= baselineTop && next.from >= baselineBottom) break;
      bottom = math.max(bottom, next.to);
      end++;
    }
    final run = spans.sublist(start, end);
    if (run.any((span) => span.goal == null && span.reference == null)) {
      path.addRect(
        Rect.fromLTRB(
          0,
          run.first.from / ratio,
          geometry.size.width,
          bottom / ratio,
        ),
      );
      for (final span in run) {
        if (span.goal case final at?) goals.add(at);
        if (span.reference case final at?) references.add(at);
      }
    }
    start = end;
  }
  return (path: path, goals: goals, references: references);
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
}) {
  final (goalPath, goalY) = SeriesPlotGeometry._goalOf(
    geometry,
    series,
    goalPlace,
  );
  final (levels, levelYs) = SeriesPlotGeometry._levelsOf(geometry, series);
  final (from, to) = window;
  final data = series.data;
  final bars = Path();
  final later = Path();
  final averagePath = Path();
  final days = <int>[];
  final barRects = <double>[];
  final laterRects = <double>[];
  final vertices = <double>[];
  final laterVertices = <double>[];
  final averageVertices = <double>[];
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
      final left = geometry.snap(
        geometry.xOf(data.days[i]) -
            group / 2 +
            place * (width + ChartMetrics.barInnerGap),
      );
      final right = left + width;
      if (i < data.laterFrom) {
        final corner = Radius.circular(
          math.min(
            ChartMetrics.barCornerRadius,
            math.min(width / 2, bottom - top),
          ),
        );
        final above = value > 0 ? corner : Radius.zero;
        final below = value > 0 ? Radius.zero : corner;
        bars.addRRect(
          RRect.fromLTRBAndCorners(
            left,
            top,
            right,
            bottom,
            topLeft: above,
            topRight: above,
            bottomLeft: below,
            bottomRight: below,
          ),
        );
        barRects.addAll([left, top, right, bottom]);
      } else {
        _laterBar(later, left, value > 0 ? top : bottom, right, zeroY);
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
  // Over filled bars the trend stands on its casing, whatever the swing; the
  // strokes are always of several series.
  final lifted =
      stroked &&
      averageVertices.isNotEmpty &&
      _swingsWide(geometry, data, from, to, over: ChartMetrics.trendLiftSwing);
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
    average: averagePath,
    averageVertices: Float32List.fromList(averageVertices),
    lifted: lifted,
    banded: stroked ? !lifted : !dense,
    levels: levels,
    levelYs: levelYs,
    barRects: Float32List.fromList(barRects),
    laterRects: Float32List.fromList(laterRects),
    vertices: Float32List.fromList(vertices),
    laterVertices: Float32List.fromList(laterVertices),
  );
}

/// A later bar's dashed outline (L63), from the baseline to its [far] end
/// on either side of it: inset by half the stroke so its outer edge is the
/// bar's, no edge on the baseline — which closes it — and the dash phase
/// starting there at the leading side. Narrower than
/// [ChartMetrics.laterBarMinHollow], one dashed stroke along its centre.
void _laterBar(Path into, double left, double far, double right, double zeroY) {
  const half = ChartMetrics.laterBarStroke / 2;
  if (right - left < ChartMetrics.laterBarMinHollow) {
    final x = left + (right - left) / 2;
    _dashAlong(
      into,
      [x, zeroY, x, far],
      ChartMetrics.bridgeDash,
      ChartMetrics.bridgeDashGap,
    );
    return;
  }
  final inner = far <= zeroY
      ? math.min(far + half, zeroY)
      : math.max(far - half, zeroY);
  _dashAlong(
    into,
    [
      left + half,
      zeroY,
      left + half,
      inner,
      right - half,
      inner,
      right - half,
      zeroY,
    ],
    ChartMetrics.bridgeDash,
    ChartMetrics.bridgeDashGap,
  );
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

/// Whether the measured days of `data[from, to)` stand on average farther than
/// [over] from their trend (L80): there a dense mass of values buries it. One
/// pass, when the geometry is built.
bool _swingsWide(
  SeriesPlotGeometry geometry,
  ChartSeriesData data,
  int from,
  int to, {
  required double over,
}) {
  final end = math.max(from, math.min(to, data.laterFrom));
  var sum = 0.0;
  var count = 0;
  for (var i = from; i < end; i++) {
    final value = data.values[i];
    final mean = data.average[i];
    if (!value.isFinite || !mean.isFinite) continue;
    sum += (geometry.yOf(value) - geometry.yOf(mean)).abs();
    count++;
  }
  return count > 0 && sum / count > over;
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
