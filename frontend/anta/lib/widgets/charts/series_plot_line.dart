part of 'series_plot_geometry.dart';

/// A line's marks (`plot.md` §2): the hero, the measured line, the
/// bridges, the later line, the dots and the latest mark.
final class SeriesPlotLine extends SeriesPlotMarks {
  SeriesPlotLine._({
    required super.series,
    required this.hero,
    required this.measured,
    required this.bridges,
    required this.later,
    required this.laterDots,
    required super.goal,
    required this.dots,
    required this.laterDotCentres,
    required this.heroVertices,
    required this.measuredVertices,
    required this.bridgeEnds,
    required this.laterVertices,
    required super.firstIndex,
    required super.endIndex,
    required super.days,
    this.latest,
    this.latestSquare,
    this.latestSquareRing,
    super.goalY,
  }) : super._();

  /// The 7-day average with the average on, the measured days with it off.
  final Path hero;

  /// The measured days closer than [ChartMetrics.minDotSpacing], under the
  /// average; empty with the average off, where the hero is that line.
  final Path measured;

  /// The dashed bridges across the gaps, dashes laid out here.
  final Path bridges;

  /// The values dated after today (CK): one line in the bridge's dashes at
  /// full ink, with one dash phase along it, from the latest mark's value —
  /// or the window's first later value where it holds no measured one —
  /// through each later value; dashes, because nothing was measured there.
  final Path later;

  /// The later days' rings, filled with the card's ground and stroked in
  /// the ink: circles, or rounded squares for a square slot.
  final Path laterDots;

  /// Dot centres, x and y in turn: one `drawRawPoints`.
  final Float32List dots;

  /// The centres of [laterDots], x and y in turn: a later day closer than
  /// [ChartMetrics.laterDotSpacing] to a later neighbour has none, but for
  /// the window's last, which ends the line.
  final Float32List laterDotCentres;

  /// The vertices of [hero], [measured] and [later], x and y in turn, and
  /// the bridges' ends (four numbers each): what the bound on vertices is
  /// checked against.
  final Float32List heroVertices;
  final Float32List measuredVertices;
  final Float32List bridgeEnds;
  final Float32List laterVertices;

  /// The latest measured value of the range (L3) — never a later one (CI) —
  /// null when it holds none; for a square slot, the mark's dot and ring.
  final Offset? latest;
  final RRect? latestSquare;
  final RRect? latestSquareRing;
}

SeriesPlotLine _lineOf(
  SeriesPlotGeometry geometry,
  SeriesPlotSeries series,
  (int, int) window,
  SeriesGoalPlace goalPlace,
) {
  final heroPath = Path();
  final measuredPath = Path();
  final bridgePath = Path();
  final laterPath = Path();
  final laterDotPath = Path();
  final (goalPath, goalY) = SeriesPlotGeometry._goalOf(
    geometry,
    series,
    goalPlace,
  );
  final (from, to) = window;
  SeriesPlotLine lineOf({
    List<int> days = const [],
    List<double> hero = const [],
    List<double> measured = const [],
    List<double> dots = const [],
    List<double> bridgeEnds = const [],
    List<double> later = const [],
    List<double> laterDots = const [],
    Offset? latest,
  }) => SeriesPlotLine._(
    series: series,
    hero: heroPath,
    measured: measuredPath,
    bridges: bridgePath,
    later: laterPath,
    laterDots: laterDotPath,
    goal: goalPath,
    dots: Float32List.fromList(dots),
    laterDotCentres: Float32List.fromList(laterDots),
    heroVertices: Float32List.fromList(hero),
    measuredVertices: Float32List.fromList(measured),
    bridgeEnds: Float32List.fromList(bridgeEnds),
    laterVertices: Float32List.fromList(later),
    firstIndex: from,
    endIndex: to,
    days: Int32List.fromList(days),
    latest: latest,
    latestSquare: latest != null && series.square
        ? squareMark(
            latest,
            ChartMetrics.latestDotRadius,
            ChartMetrics.squareMarkCorner,
          )
        : null,
    latestSquareRing: latest != null && series.square
        ? squareMark(
            latest,
            ChartMetrics.latestDotRadius + ChartMetrics.latestRingWidth,
            ChartMetrics.squareRingCorner,
          )
        : null,
    goalY: goalY,
  );
  if (from >= to) return lineOf();

  final data = series.data;
  // The days the plot draws, measured and later apart (CI): a value that
  // is not a finite number is no value — no vertex, no dot, no day for
  // the cursor.
  final split = math.max(from, math.min(to, data.laterFrom));
  final plotted = <int>[
    for (var i = from; i < split; i++)
      if (data.values[i].isFinite) i,
  ];
  final laterPlotted = <int>[
    for (var i = split; i < to; i++)
      if (data.values[i].isFinite) i,
  ];
  if (plotted.isEmpty && laterPlotted.isEmpty) return lineOf();

  final days = data.days;
  final average = geometry.average;
  double heroValue(int i) {
    final mean = data.average[i];
    return average && mean.isFinite ? mean : data.values[i];
  }

  final spacing = seriesGapSpacing(data);
  final hero = <double>[];
  final measured = <double>[];
  final dots = <double>[];
  final bridgeEnds = <double>[];
  double? previousX;
  double? previousY;

  var runStart = 0;
  for (var p = 1; p <= plotted.length; p++) {
    // Over weeks or months every empty bucket between two measured ones is
    // a gap (L69): an empty month holds no reading for a line to claim.
    final splits =
        p < plotted.length &&
        (geometry.slotted
            ? geometry.slotOf(days[plotted[p]]) -
                      geometry.slotOf(days[plotted[p - 1]]) >
                  1
            : days[plotted[p]] - days[plotted[p - 1]] > spacing) &&
        geometry.xOf(days[plotted[p]]) - geometry.xOf(days[plotted[p - 1]]) >=
            ChartMetrics.gapMinWidth;
    if (p < plotted.length && !splits) continue;
    final count = p - runStart;
    final xs = Float64List(count);
    final measuredYs = Float64List(count);
    final heroYs = Float64List(count);
    for (var k = 0; k < count; k++) {
      final i = plotted[runStart + k];
      xs[k] = geometry.xOf(days[i]);
      measuredYs[k] = geometry.yOf(data.values[i]);
      heroYs[k] = geometry.yOf(heroValue(i));
    }
    final runMeasured = _vertices(xs, measuredYs);
    final runHero = average ? _vertices(xs, heroYs) : runMeasured;

    if (previousX != null && previousY != null) {
      _dash(
        bridgePath,
        previousX,
        previousY,
        xs[0],
        heroYs[0],
        ChartMetrics.bridgeDash,
        ChartMetrics.bridgeDashGap,
      );
      bridgeEnds.addAll([previousX, previousY, xs[0], heroYs[0]]);
    }
    previousX = xs[count - 1];
    previousY = heroYs[count - 1];

    if (runHero.length >= 4) {
      heroPath.moveTo(runHero[0], runHero[1]);
      for (var k = 2; k < runHero.length; k += 2) {
        heroPath.lineTo(runHero[k], runHero[k + 1]);
      }
      hero.addAll(runHero);
    }

    // A measured day is on a line when a neighbour is closer than the dot
    // spacing, and a dot otherwise (L2): never both, never neither.
    final points = runMeasured.length ~/ 2;
    final onLine = List<bool>.filled(points, false);
    var penDown = false;
    for (var k = 0; k + 1 < points; k++) {
      final x0 = runMeasured[2 * k];
      final y0 = runMeasured[2 * k + 1];
      final x1 = runMeasured[2 * k + 2];
      final y1 = runMeasured[2 * k + 3];
      if (x1 - x0 < ChartMetrics.minDotSpacing) {
        onLine[k] = onLine[k + 1] = true;
        if (average) {
          if (!penDown) {
            measuredPath.moveTo(x0, y0);
            measured.addAll([x0, y0]);
          }
          measuredPath.lineTo(x1, y1);
          measured.addAll([x1, y1]);
        }
        penDown = true;
      } else {
        penDown = false;
      }
    }
    for (var k = 0; k < points; k++) {
      if (!onLine[k]) {
        dots.addAll([runMeasured[2 * k], runMeasured[2 * k + 1]]);
      }
    }
    runStart = p;
  }

  final latest = plotted.isEmpty
      ? null
      : Offset(
          geometry.xOf(days[plotted.last]),
          geometry.yOf(data.values[plotted.last]),
        );
  final later = <double>[];
  final laterDots = <double>[];
  if (laterPlotted.isNotEmpty) {
    final start = latest == null ? 0 : 1;
    final count = laterPlotted.length + start;
    final xs = Float64List(count);
    final ys = Float64List(count);
    if (latest != null) {
      xs[0] = latest.dx;
      ys[0] = latest.dy;
    }
    for (var k = 0; k < laterPlotted.length; k++) {
      final i = laterPlotted[k];
      xs[start + k] = geometry.xOf(days[i]);
      ys[start + k] = geometry.yOf(data.values[i]);
    }
    later.addAll(_vertices(xs, ys));
    _dashAlong(
      laterPath,
      later,
      ChartMetrics.bridgeDash,
      ChartMetrics.bridgeDashGap,
    );
    // A ring needs room for its hole: closer than the spacing to a later
    // neighbour, the dashed line carries the day. The last one always has
    // its ring, since a dash phase that ends in a gap leaves the line's end
    // unmarked.
    const radius =
        (ChartMetrics.laterDotDiameter - ChartMetrics.laterDotStroke) / 2;
    for (var k = start; k < count; k++) {
      final last = k == count - 1;
      if (!last &&
          k > start &&
          xs[k] - xs[k - 1] < ChartMetrics.laterDotSpacing) {
        continue;
      }
      if (!last && xs[k + 1] - xs[k] < ChartMetrics.laterDotSpacing) {
        continue;
      }
      final centre = Offset(xs[k], ys[k]);
      laterDots.addAll([centre.dx, centre.dy]);
      if (series.square) {
        // No inset: the stroke's outer edge spans the ring's diameter, as
        // the circle's does.
        laterDotPath.addRRect(
          RRect.fromRectAndRadius(
            Rect.fromCircle(center: centre, radius: radius),
            const Radius.circular(ChartMetrics.laterSquareCorner),
          ),
        );
      } else {
        laterDotPath.addOval(Rect.fromCircle(center: centre, radius: radius));
      }
    }
  }

  return lineOf(
    days: [
      for (final i in plotted) days[i],
      for (final i in laterPlotted) days[i],
    ],
    hero: hero,
    measured: average ? measured : hero,
    dots: dots,
    bridgeEnds: bridgeEnds,
    later: later,
    laterDots: laterDots,
    latest: latest,
  );
}

/// The vertices of a run, x and y in turn: every one of a logical-pixel
/// column that holds four or fewer, and of a fuller one its first, lowest,
/// highest and last in day order (§4.7 rule 2) — so a spike survives and
/// no column, even a burst inside a sparse run, holds more than four.
List<double> _vertices(Float64List xs, Float64List ys) {
  final out = <double>[];
  var start = 0;
  while (start < xs.length) {
    final column = xs[start].floor();
    var end = start;
    var lowest = start;
    var highest = start;
    while (end < xs.length && xs[end].floor() == column) {
      // y grows downwards: the lowest value has the largest y.
      if (ys[end] > ys[lowest]) lowest = end;
      if (ys[end] < ys[highest]) highest = end;
      end++;
    }
    final kept = end - start <= 4
        ? [for (var k = start; k < end; k++) k]
        : (<int>{start, lowest, highest, end - 1}.toList()..sort());
    for (final k in kept) {
      out.addAll([xs[k], ys[k]]);
    }
    start = end;
  }
  return out;
}
