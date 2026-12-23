import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../constants/chart_metrics.dart';
import '../../models/chart_series_data.dart';
import '../../models/saved_chart.dart' show ChartBucket, ChartKind;

part 'series_plot_bars.dart';

/// One series as the plot draws it: its values, the words that name it, its
/// palette slot and its goal. The slot belongs to the series (L13), so a
/// chart that loses one never repaints the others in new colours.
@immutable
final class SeriesPlotSeries {
  const SeriesPlotSeries({
    required this.data,
    this.name = '',
    this.slot = 0,
    double? goal,
  }) : _goal = goal;

  final ChartSeriesData data;
  final String name;

  /// `0..ChartMetrics.maxSeries - 1`; slots 1 and 3 draw square marks.
  final int slot;
  final double? _goal;

  /// The goal, or null for none. A goal that is not a finite number is no
  /// goal: NaN would never equal itself, so it would rebuild the axis on
  /// every frame, and an infinite one has no place on it.
  double? get goal => switch (_goal) {
    final goal? when goal.isFinite => goal,
    _ => null,
  };

  /// Whether [slot] draws square marks — what tells the weak colour pairs
  /// apart without colour (`plot.md` §6).
  bool get square => slot.isOdd;
}

/// Where a series' goal stands against the axis (L5).
enum SeriesGoalPlace { none, inReach, below, above }

/// The first index of [days] whose day is [day] or later; `days.length`
/// when every day is earlier. A range's window is two of these (§4.7 rule 3).
int chartDayLowerBound(Int32List days, int day) {
  var low = 0;
  var high = days.length;
  while (low < high) {
    final middle = (low + high) >> 1;
    if (days[middle] < day) {
      low = middle + 1;
    } else {
      high = middle;
    }
  }
  return low;
}

final Expando<double> _gapSpacings = Expando('chart gap spacing');

/// The spacing in days past which [data] is split by a gap (L4): the larger
/// of [ChartMetrics.gapDays] and [ChartMetrics.gapCadenceFactor] times the
/// median of its day differences — the whole series', never a range's, so a
/// stretch splits the same way under every chip. Only the measured days
/// count, those before [ChartSeriesData.laterFrom]: a plan written ahead
/// never changes how what was logged splits (CI).
///
/// One sort per data instance, kept beside it: `ChartSeriesData` stays as
/// it is and a chip never sorts again (`plot.md` §9 rule 5).
double seriesGapSpacing(ChartSeriesData data) =>
    _gapSpacings[data] ??= _gapSpacingOf(data.days, data.laterFrom);

double _gapSpacingOf(Int32List days, int count) {
  const floor = ChartMetrics.gapDays * 1.0;
  if (count < 2) return floor;
  final spacings = Int32List(count - 1);
  for (var i = 1; i < count; i++) {
    spacings[i - 1] = days[i] - days[i - 1];
  }
  spacings.sort();
  final middle = spacings.length ~/ 2;
  final median = spacings.length.isOdd
      ? spacings[middle].toDouble()
      : (spacings[middle - 1] + spacings[middle]) / 2;
  return math.max(floor, ChartMetrics.gapCadenceFactor * median);
}

/// The value axis of a range (`plot.md` §3): its bounds, its round lines and
/// where each series' goal stands. Independent of the plot's size, so the
/// labels' column can be measured from it before the geometry is built.
@immutable
final class SeriesAxisFit {
  const SeriesAxisFit._({
    required this.lo,
    required this.hi,
    required this.ticks,
    required this.goals,
    required this.windows,
  });

  /// The axis's bounds: the top and the bottom of the plot's inner box.
  final double lo;
  final double hi;

  /// The gridlines' values, ascending; empty when the range holds no value.
  final List<double> ticks;

  /// Per series, in the chart's order.
  final List<SeriesGoalPlace> goals;

  /// Per series, the window of its data the range holds: the first index
  /// and the index past the last, from two binary searches.
  final List<(int, int)> windows;

  /// Whether the range holds no value in any series: the plot draws its
  /// message, not lines.
  bool get isEmpty => ticks.isEmpty;

  /// The fit of [series] between [startDay] and [endDay], both included;
  /// with [average] the 7-day averages of the measured days join the
  /// values, so the hero line is never cut by the box. A later day's value
  /// counts, its average does not: no line draws it (CK).
  ///
  /// With [fromZero] the values' span takes zero in (`bars.md` §3), so a
  /// bar's length is its value and zero is always a line: a bar chart's
  /// axis ([SeriesPlotGeometry.fitsFromZero]).
  factory SeriesAxisFit.of(
    List<SeriesPlotSeries> series, {
    required int startDay,
    required int endDay,
    required bool average,
    bool fromZero = false,
  }) {
    final windows = <(int, int)>[];
    var vMin = double.infinity;
    var vMax = double.negativeInfinity;
    for (final s in series) {
      final data = s.data;
      final from = chartDayLowerBound(data.days, startDay);
      final to = chartDayLowerBound(data.days, endDay + 1);
      windows.add((from, to));
      for (var i = from; i < to; i++) {
        // A value that is not a finite number is no value.
        final value = data.values[i];
        if (!value.isFinite) continue;
        if (value < vMin) vMin = value;
        if (value > vMax) vMax = value;
        final mean = data.average[i];
        if (average && i < data.laterFrom && mean.isFinite) {
          if (mean < vMin) vMin = mean;
          if (mean > vMax) vMax = mean;
        }
      }
    }
    final empty = SeriesAxisFit._(
      lo: 0,
      hi: 1,
      ticks: const [],
      goals: [for (final _ in series) SeriesGoalPlace.none],
      windows: windows,
    );
    if (vMin > vMax) return empty;
    if (fromZero) {
      vMin = math.min(0.0, vMin);
      vMax = math.max(0.0, vMax);
    }
    final goals = [for (final s in series) s.goal];
    // Values too far apart for a double's span are drawn as if equal: the
    // axis then centres on the highest.
    final spread = (vMax - vMin).isFinite;
    return _fit(
          spread ? vMin : vMax,
          vMax,
          goals,
          windows,
          reachable: spread,
        ) ??
        empty;
  }

  /// The fit of values from [vMin] to [vMax] with [goals] (`plot.md` §3),
  /// or null when its numbers leave a double's range.
  static SeriesAxisFit? _fit(
    double vMin,
    double vMax,
    List<double?> goals,
    List<(int, int)> windows, {
    required bool reachable,
  }) {
    final flat = _isFlat(vMin, vMax);
    final span = flat
        ? math.max(
            vMax.abs() * ChartMetrics.zeroSpanShare,
            ChartMetrics.zeroSpanMin,
          )
        : vMax - vMin;
    var lo = vMin;
    var hi = vMax;
    final reach = span * ChartMetrics.goalReachSpans;
    final places = <SeriesGoalPlace>[];
    for (final goal in goals) {
      if (goal == null) {
        places.add(SeriesGoalPlace.none);
      } else if (!reachable || goal < vMin - reach) {
        places.add(goal < vMax ? SeriesGoalPlace.below : SeriesGoalPlace.above);
      } else if (goal > vMax + reach) {
        places.add(SeriesGoalPlace.above);
      } else {
        places.add(SeriesGoalPlace.inReach);
        lo = math.min(lo, goal);
        hi = math.max(hi, goal);
      }
    }
    // Nothing drawn is below zero, so the axis does not go there either: a
    // first weigh-in of 0.1 would otherwise stand over a line named "−0.5".
    final floored = lo >= 0;
    if (_isFlat(lo, hi)) {
      final centre = lo / 2 + hi / 2;
      lo = centre - span / 2;
      hi = centre + span / 2;
    }
    final pad = (hi - lo) * ChartMetrics.axisPadShare;
    lo -= pad;
    hi += pad;
    if (floored && lo < 0) lo = 0;
    if (!lo.isFinite || !hi.isFinite || !(hi - lo).isFinite) return null;

    // The smallest round step that leaves at most four lines inside — and
    // none finer than the last decimal a value is shown to, where two lines
    // would print alike.
    final exponent = math.max(
      (math.log((hi - lo) / ChartMetrics.gridLinesMax) / math.ln10).floor(),
      -ChartMetrics.valueDecimals,
    );
    final finest = exponent == -ChartMetrics.valueDecimals;
    // A double base: an int power of ten wraps past 10^18.
    final power = math.pow(10.0, exponent.abs()).toDouble();
    if (!power.isFinite) return null;
    // Dividing by a power of ten keeps 925 × 0.1 from reading 92.50000000001.
    double valueOf(int multiple, double step) =>
        exponent >= 0 ? multiple * step * power : multiple * step / power;
    var step = ChartMetrics.gridSteps.first;
    var first = 0;
    var last = -1;
    for (final candidate in ChartMetrics.gridSteps) {
      // Half a step of the last decimal shown prints as its neighbour.
      if (finest && candidate != candidate.roundToDouble()) continue;
      step = candidate;
      final size = valueOf(1, step);
      final from = lo / size - 1e-9;
      final to = hi / size + 1e-9;
      if (size <= 0 || !from.isFinite || !to.isFinite) return null;
      first = from.ceil();
      last = to.floor();
      if (last - first + 1 <= ChartMetrics.gridLinesMax) break;
    }
    // Too few lines inside: the nearer side widens until a third and the
    // pad fit.
    final size = valueOf(1, step);
    while (last - first + 1 < ChartMetrics.gridLinesMin) {
      final up = (last + 1) * size + pad - hi;
      final down = lo - ((first - 1) * size - pad);
      if (up <= down || floored && first <= 0) {
        hi += up;
        last++;
      } else {
        lo -= down;
        first--;
      }
    }
    if (floored && lo < 0) lo = 0;
    if (!lo.isFinite || !hi.isFinite) return null;
    // An in-reach goal's own value is no gridline: its dashed line and its
    // flagged label stand there.
    final onGoal = size * 1e-6;
    final ticks = <double>[
      for (var k = first; k <= last; k++)
        if (!goals.indexed.any(
          (entry) =>
              places[entry.$1] == SeriesGoalPlace.inReach &&
              (valueOf(k, step) - entry.$2!).abs() <= onGoal,
        ))
          valueOf(k, step),
    ];
    return SeriesAxisFit._(
      lo: lo,
      hi: hi,
      ticks: ticks,
      goals: places,
      windows: windows,
    );
  }

  /// Whether [lo] and [hi] are as good as equal: no span, or one under a
  /// double's noise at their size — 0.1 + 0.2 beside 0.3 is not a span.
  static bool _isFlat(double lo, double hi) =>
      hi - lo <= math.max(lo.abs(), hi.abs()) * ChartMetrics.spanNoiseShare;
}

/// What one series draws, laid out once per geometry (§4.7 rule 1): the
/// paths the plot painter strokes as they are. Its kind is the builder's
/// answer — a line's marks or a bar's — so the painter draws what it is
/// handed and never asks which kind of chart it paints (§14.2 "The kit").
sealed class SeriesPlotMarks {
  SeriesPlotMarks._({
    required this.series,
    required this.goal,
    required this.firstIndex,
    required this.endIndex,
    required this.days,
    this.goalY,
  });

  final SeriesPlotSeries series;

  /// The goal's dashed line, when the goal is in reach.
  final Path goal;

  /// The window of the series' data the range holds.
  final int firstIndex;
  final int endIndex;

  /// The window's days that hold a finite value, ascending, later days
  /// included: what the plot draws and the cursor may rest on (CL).
  final Int32List days;

  /// The goal line's y when it is in reach, the centre of its snapped line.
  final double? goalY;
}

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

/// The plot's geometry for one data · range · size · option (§4.7 rule 1):
/// built once, never in paint, and compared by identity — a new instance is
/// the only thing that repaints the plot.
///
/// The chart's [ChartKind] picks the builder (S) — [SeriesPlotGeometry.line]
/// or [SeriesPlotGeometry.bar] — and is read nowhere else: the layers, the
/// cursor, the labels and the semantics take what the builder laid out.
final class SeriesPlotGeometry {
  SeriesPlotGeometry._({
    required this.size,
    required this.startDay,
    required this.endDay,
    required this.fit,
    required this.average,
    required this.devicePixelRatio,
    required this.grid,
    required List<double> gridYs,
    required List<SeriesPlotMarks> marks,
    this.bucket = ChartBucket.day,
    this.weekStart = DateTime.monday,
    this.slotted = false,
    this.baseline,
    this.barGroupWidth,
  }) : gridYs = List.unmodifiable(gridYs),
       marks = List.unmodifiable(marks),
       _firstBucket = _bucketIndex(startDay, bucket, weekStart),
       slotCount = math.max(
         1,
         _bucketIndex(endDay, bucket, weekStart) -
             _bucketIndex(startDay, bucket, weekStart) +
             1,
       );

  final Size size;
  final int startDay;
  final int endDay;
  final SeriesAxisFit fit;
  final bool average;
  final double devicePixelRatio;

  /// What one value stands for, a week starting on [weekStart] (a
  /// `DateTime` weekday): one slot on x each when [slotted].
  final ChartBucket bucket;
  final int weekStart;

  /// Whether x is cut into slots of one width, one per bucket (§14.2 "The
  /// kit"), a mark standing at its slot's centre: a bar chart, and a line
  /// over weeks or months. A daily line keeps time in proportion.
  final bool slotted;

  /// The bars' zero line, in place of zero's gridline (L61); null on a
  /// line, which has none.
  final Path? baseline;

  /// The width of one bucket's bars side by side, where the cursor's box
  /// stands round them (L65): zero in the dense form, null on a line.
  final double? barGroupWidth;

  /// The bucket index of [startDay], from which [slotOf] counts.
  final int _firstBucket;

  /// The slots between [startDay] and [endDay], one at least.
  final int slotCount;

  /// One rectangle per gridline, filled at once.
  final Path grid;

  /// Each gridline's y, the centre of its snapped line: where its label
  /// stands.
  final List<double> gridYs;

  /// Per series, in the chart's order.
  final List<SeriesPlotMarks> marks;

  /// [kind]'s geometry, over buckets of [bucket].
  factory SeriesPlotGeometry.build(
    ChartKind kind, {
    required List<SeriesPlotSeries> series,
    required SeriesAxisFit fit,
    required int startDay,
    required int endDay,
    required Size size,
    required bool average,
    ChartBucket bucket = ChartBucket.day,
    int weekStart = DateTime.monday,
    double devicePixelRatio = 1,
  }) => switch (kind) {
    ChartKind.line => SeriesPlotGeometry.line(
      series: series,
      fit: fit,
      startDay: startDay,
      endDay: endDay,
      size: size,
      average: average,
      bucket: bucket,
      weekStart: weekStart,
      devicePixelRatio: devicePixelRatio,
    ),
    ChartKind.bar => SeriesPlotGeometry.bar(
      series: series,
      fit: fit,
      startDay: startDay,
      endDay: endDay,
      size: size,
      average: average,
      bucket: bucket,
      weekStart: weekStart,
      devicePixelRatio: devicePixelRatio,
    ),
  };

  /// Whether [kind]'s axis takes zero in ([SeriesAxisFit.of]'s `fromZero`):
  /// the fit is made before the geometry, to measure the labels' column, so
  /// the builder answers for its kind here (DC).
  static bool fitsFromZero(ChartKind kind) => switch (kind) {
    ChartKind.line => false,
    ChartKind.bar => true,
  };

  double get _innerWidth =>
      size.width - ChartMetrics.plotInsetStart - ChartMetrics.plotInsetEnd;

  double get _innerHeight =>
      size.height - ChartMetrics.plotInsetTop - ChartMetrics.plotInsetBottom;

  /// A slot's width: every slot one, a month of 28 days as wide as one of
  /// 31 (`bars.md` §3).
  double get slotWidth => _innerWidth / slotCount;

  /// The slot that holds [day], counted from [startDay]'s.
  int slotOf(int day) => _bucketIndex(day, bucket, weekStart) - _firstBucket;

  /// The first day of [slot].
  int slotFirstDay(int slot) =>
      _bucketFirstDay(_firstBucket + slot, bucket, weekStart);

  /// Time on x in proportion, so a gap is a distance; a range of one day
  /// puts it at the trailing end. When [slotted], the centre of the slot
  /// that holds [day]: the one place a day becomes an x, for the marks, the
  /// cursor and the date row alike.
  double xOf(int day) => slotted
      ? ChartMetrics.plotInsetStart + (slotOf(day) + 0.5) * slotWidth
      : endDay <= startDay
      ? ChartMetrics.plotInsetStart + _innerWidth
      : ChartMetrics.plotInsetStart +
            (day - startDay) / (endDay - startDay) * _innerWidth;

  /// Bounded far outside the box: a value an axis could not hold — one of
  /// two a double's span apart — still gives a finite vertex.
  double yOf(double value) =>
      (ChartMetrics.plotInsetTop +
              (fit.hi - value) / (fit.hi - fit.lo) * _innerHeight)
          .clamp(-_yBound, _yBound);

  static const double _yBound = 1e6;

  /// [logical] rounded to the nearest physical pixel.
  double snap(double logical) =>
      (logical * devicePixelRatio).roundToDouble() / devicePixelRatio;

  /// A line [width] thick in whole physical pixels, one at least.
  double snapWidth(double width) =>
      math.max(1.0, (width * devicePixelRatio).roundToDouble()) /
      devicePixelRatio;

  /// The day with a value in any series whose x is nearest [x]: a binary
  /// search per series and the nearest of the answers, so the cursor never
  /// rests inside a gap — it jumps across it at the midpoint. When
  /// [slotted], the search starts from the slot under [x], clamped to the
  /// range, and answers a bucket's first day (`bars.md` §3, "The read
  /// bucket").
  int? dayNearest(double x) {
    final int target;
    if (slotted) {
      final slot = slotWidth <= 0
          ? slotCount - 1
          : ((x - ChartMetrics.plotInsetStart) / slotWidth).floor().clamp(
              0,
              slotCount - 1,
            );
      target = slotFirstDay(slot);
    } else {
      final span = endDay - startDay;
      final fraction = _innerWidth <= 0 || span <= 0
          ? 1.0
          : (x - ChartMetrics.plotInsetStart) / _innerWidth;
      target = (startDay + fraction * span).ceil();
    }
    int? best;
    var bestDistance = double.infinity;
    for (final line in marks) {
      final days = line.days;
      if (days.isEmpty) continue;
      final at = chartDayLowerBound(days, target);
      for (var i = at - 1; i <= at; i++) {
        if (i < 0 || i >= days.length) continue;
        final distance = (xOf(days[i]) - x).abs();
        if (distance < bestDistance) {
          bestDistance = distance;
          best = days[i];
        }
      }
    }
    return best;
  }

  /// The line chart's builder (`plot.md` §3). Over weeks or months the
  /// marks stand at their slots' centres and an empty bucket between two
  /// measured ones is a gap (L69); a daily line is time in proportion.
  factory SeriesPlotGeometry.line({
    required List<SeriesPlotSeries> series,
    required SeriesAxisFit fit,
    required int startDay,
    required int endDay,
    required Size size,
    required bool average,
    ChartBucket bucket = ChartBucket.day,
    int weekStart = DateTime.monday,
    double devicePixelRatio = 1,
  }) {
    final grid = Path();
    final gridYs = <double>[];
    final lines = <SeriesPlotLine>[];
    final slotted = bucket != ChartBucket.day;
    // xOf and yOf read only the size, the range and the fit: an instance
    // without lines lends them to the builder, and the one returned is
    // complete when it is made.
    final geometry = SeriesPlotGeometry._(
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
      slotted: slotted,
    );
    if (fit.isEmpty) return geometry;
    final gridHeight = geometry.snapWidth(ChartMetrics.gridLineWidth);
    for (final tick in fit.ticks) {
      final top = geometry.snap(geometry.yOf(tick) - gridHeight / 2);
      grid.addRect(Rect.fromLTWH(0, top, size.width, gridHeight));
      gridYs.add(top + gridHeight / 2);
    }
    for (var index = 0; index < series.length; index++) {
      lines.add(
        _lineOf(geometry, series[index], fit.windows[index], fit.goals[index]),
      );
    }
    return SeriesPlotGeometry._(
      size: size,
      startDay: startDay,
      endDay: endDay,
      fit: fit,
      average: average,
      devicePixelRatio: devicePixelRatio,
      grid: grid,
      gridYs: gridYs,
      marks: lines,
      bucket: bucket,
      weekStart: weekStart,
      slotted: slotted,
    );
  }

  /// The bar chart's builder (`bars.md` §3): a slot per bucket, the bars of
  /// a bucket side by side in the chart's order, standing on the baseline —
  /// or, where a bar would be narrower than [ChartMetrics.barMinWidth], the
  /// dense form, one column a pixel (DD).
  factory SeriesPlotGeometry.bar({
    required List<SeriesPlotSeries> series,
    required SeriesAxisFit fit,
    required int startDay,
    required int endDay,
    required Size size,
    required bool average,
    ChartBucket bucket = ChartBucket.day,
    int weekStart = DateTime.monday,
    double devicePixelRatio = 1,
  }) => _barGeometry(
    series: series,
    fit: fit,
    startDay: startDay,
    endDay: endDay,
    size: size,
    average: average,
    bucket: bucket,
    weekStart: weekStart,
    devicePixelRatio: devicePixelRatio,
  );

  /// The box the cursor draws round the bars of the bucket that holds [day]
  /// (L65, `bars.md` §5): the group's width and [ChartMetrics.barCursorPad]
  /// each side, [ChartMetrics.barCursorMinWidth] at least, the plot's full
  /// height, its edges snapped and set in by half the stroke. Null on a
  /// line, whose cursor is a hairline.
  RRect? cursorBoxOf(int day) {
    final group = barGroupWidth;
    if (group == null) return null;
    final centre = xOf(day);
    final half = math.max(
      group / 2 + ChartMetrics.barCursorPad,
      ChartMetrics.barCursorMinWidth / 2,
    );
    final inset = snapWidth(ChartMetrics.cursorLineWidth) / 2;
    return RRect.fromLTRBR(
      snap(centre - half) + inset,
      inset,
      snap(centre + half) - inset,
      size.height - inset,
      const Radius.circular(ChartMetrics.barCursorRadius),
    );
  }

  /// The goal's dashed line across the plot when it is in reach, and its
  /// y: a line's and a bar chart's alike.
  static (Path, double?) _goalOf(
    SeriesPlotGeometry geometry,
    SeriesPlotSeries series,
    SeriesGoalPlace goalPlace,
  ) {
    final goalPath = Path();
    final goal = series.goal;
    if (goalPlace != SeriesGoalPlace.inReach || goal == null) {
      return (goalPath, null);
    }
    final thickness = geometry.snapWidth(ChartMetrics.goalLineWidth);
    final y = geometry.snap(geometry.yOf(goal) - thickness / 2) + thickness / 2;
    _dash(
      goalPath,
      0,
      y,
      geometry.size.width,
      y,
      ChartMetrics.goalDash,
      ChartMetrics.goalDashGap,
    );
    return (goalPath, y);
  }

  static SeriesPlotLine _lineOf(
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
    final (goalPath, goalY) = _goalOf(geometry, series, goalPlace);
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
  static List<double> _vertices(Float64List xs, Float64List ys) {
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
}

/// A rounded square mark of [radius] around [centre] (L13), a hair inside
/// the circle of the same radius so the two shapes read as one size.
RRect squareMark(Offset centre, double radius, double corner) =>
    RRect.fromRectAndRadius(
      Rect.fromCircle(
        center: centre,
        radius: radius - ChartMetrics.squareMarkInset,
      ),
      Radius.circular(corner),
    );

/// Dashes of [on] with gaps of [off] from (x0, y0) to (x1, y1), laid out
/// once into [into] so no path effect runs per frame (§4.7 rule 6).
void _dash(
  Path into,
  double x0,
  double y0,
  double x1,
  double y1,
  double on,
  double off,
) {
  final dx = x1 - x0;
  final dy = y1 - y0;
  final length = math.sqrt(dx * dx + dy * dy);
  if (length <= 0) return;
  final ux = dx / length;
  final uy = dy / length;
  for (var at = 0.0; at < length; at += on + off) {
    final end = math.min(at + on, length);
    into
      ..moveTo(x0 + ux * at, y0 + uy * at)
      ..lineTo(x0 + ux * end, y0 + uy * end);
  }
}

/// Dashes of [on] with gaps of [off] along the polyline [points] (x and y
/// in turn), laid out once into [into]. One phase runs along the whole
/// line and a dash turns a vertex unbroken: restarted per segment, as
/// [_dash] is, two close vertices would draw a solid stretch.
void _dashAlong(Path into, List<double> points, double on, double off) {
  final period = on + off;
  var phase = 0.0;
  var penDown = false;
  for (var k = 2; k + 1 < points.length; k += 2) {
    final x0 = points[k - 2];
    final y0 = points[k - 1];
    final dx = points[k] - x0;
    final dy = points[k + 1] - y0;
    final length = math.sqrt(dx * dx + dy * dy);
    if (length <= 0) continue;
    final ux = dx / length;
    final uy = dy / length;
    var at = 0.0;
    // Each pass ends a dash or a gap, or the segment: the phase is set, not
    // summed, where one ends, so rounding never stalls the walk.
    while (at < length) {
      final rest = length - at;
      if (phase < on) {
        if (!penDown) into.moveTo(x0 + ux * at, y0 + uy * at);
        final room = on - phase;
        if (room <= rest) {
          at += room;
          phase = on;
          penDown = false;
        } else {
          at = length;
          phase += rest;
          penDown = true;
        }
        into.lineTo(x0 + ux * at, y0 + uy * at);
      } else {
        final room = period - phase;
        if (room <= rest) {
          at += room;
          phase = 0;
        } else {
          at = length;
          phase += rest;
        }
      }
    }
  }
}
