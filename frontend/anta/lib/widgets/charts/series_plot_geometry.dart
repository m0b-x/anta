import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../constants/chart_metrics.dart';
import '../../models/chart_series_data.dart';
import '../../models/saved_chart.dart' show ChartBucket, ChartKind;

part 'series_plot_axis.dart';
part 'series_plot_bars.dart';
part 'series_plot_line.dart';

/// Which figure of the period shown a flat line stands at (§18 EV): each has
/// its own stroke, [low] and [high] one between them (L81).
enum SeriesPlotLevelKind { mean, median, low, high }

/// A flat line across the plot at a figure of its series (§18 EV). The kit
/// computes no fact: the page hands it the number, unrounded.
@immutable
final class SeriesPlotLevel {
  const SeriesPlotLevel({required this.kind, required this.value});

  final SeriesPlotLevelKind kind;

  /// One that is not a finite number is no line.
  final double value;
}

/// One series as the plot draws it: its values, the words that name it, its
/// palette slot, its goal and its flat lines. The slot belongs to the series
/// (L13), so a chart that loses one never repaints the others in new colours.
@immutable
final class SeriesPlotSeries {
  const SeriesPlotSeries({
    required this.data,
    this.name = '',
    this.slot = 0,
    double? goal,
    this.levels = const [],
  }) : _goal = goal;

  final ChartSeriesData data;
  final String name;

  /// `0..ChartLimits.maxSeries - 1`; slots 1 and 3 draw square marks.
  final int slot;
  final double? _goal;

  /// Its flat lines, which lie within its values and so never move the axis.
  final List<SeriesPlotLevel> levels;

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

/// A reference line as the plot draws it (§17 EB): a level of the chart's
/// one axis, so it belongs to no series and takes no slot's ink. The kit
/// knows no chart; the page maps its lines to these.
@immutable
final class SeriesPlotReference {
  const SeriesPlotReference({required this.value, this.name = ''});

  /// One that is not a finite number is no line: not drawn, not in the key,
  /// not spoken.
  final double value;

  /// `''` for a line known by its number.
  final String name;
}

/// The indices of [references] from the highest value to the lowest, ties as
/// given: the order the key under the plot and the spoken sentence share.
/// Only those at a finite number, the lines there are.
List<int> seriesReferenceOrder(List<SeriesPlotReference> references) =>
    [
      for (var i = 0; i < references.length; i++)
        if (references[i].value.isFinite) i,
    ]..sort((a, b) {
      final byValue = references[b].value.compareTo(references[a].value);
      return byValue != 0 ? byValue : a.compareTo(b);
    });

/// Where a series' goal, or a reference line, stands against the axis (L5,
/// §17 EH).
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
    required this.average,
    required this.averageVertices,
    required this.lifted,
    required this.banded,
    required this.levels,
    required List<double> levelYs,
    this.goalY,
  }) : levelYs = List.unmodifiable(levelYs);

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

  /// The trend through the measured days, one path its band and its line are
  /// both stroked along; empty without it. Its vertices, x and y in turn.
  final Path average;
  final Float32List averageVertices;

  /// Whether [average] holds anything to draw.
  bool get hasAverage => averageVertices.length >= 4;

  /// Whether the trend's thin line stands over the values rather than under
  /// them (L80): they are a dense mass that swings wider than the band.
  final bool lifted;

  /// Whether the trend's soft band is drawn under its line (L79). Not for a
  /// lifted series among several, where two bands over noisy values are a
  /// tangle, nor over one series' dense fill, whose tops it would hide.
  final bool banded;

  /// The dashes of every flat line of the series, one path for all kinds;
  /// null where it has none.
  final Path? levels;

  /// Each flat line's y, the centre of its snapped line, in the order of
  /// [SeriesPlotSeries.levels] without those at no finite number.
  final List<double> levelYs;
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
    this.referencePath,
    List<double?> referenceYs = const [],
    this.referencesOverMarks = false,
    this.levelStrips,
    this.stripReferencePath,
    this.stripGoals = const {},
  }) : gridYs = List.unmodifiable(gridYs),
       marks = List.unmodifiable(marks),
       referenceYs = List.unmodifiable(referenceYs),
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

  /// The dashed lines of every reference line in reach, one path for all of
  /// them, but for those of [stripReferencePath]; null where none is.
  final Path? referencePath;

  /// Per reference line as given, the centre of its snapped line; null out
  /// of reach.
  final List<double?> referenceYs;

  /// Whether the reference lines stand over the marks, each on a casing —
  /// over bars, which would hide them (L66) — rather than under them. The
  /// builder's answer, so the painter never asks the kind.
  final bool referencesOverMarks;

  /// The strips of ground the average and the median lines of every series
  /// stand on over filled bars (L82), empty where none has one. Null where
  /// the flat lines need none — there is no flat line, or the marks are
  /// strokes, under which the flat lines are painted.
  final Path? levelStrips;

  /// The dashed lines of the reference lines that lie on [levelStrips], and
  /// the indices in [marks] of the goals that do: near a strip, a casing in a
  /// line's own dashes would cut the flat line on it. Null and empty where
  /// none does.
  final Path? stripReferencePath;
  final Set<int> stripGoals;

  /// [kind]'s geometry, over buckets of [bucket].
  factory SeriesPlotGeometry.build(
    ChartKind kind, {
    required List<SeriesPlotSeries> series,
    required SeriesAxisFit fit,
    required int startDay,
    required int endDay,
    required Size size,
    required bool average,
    List<SeriesPlotReference> references = const [],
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
      references: references,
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
      references: references,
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
  ///
  /// It draws a trend wherever [average] asks for one: that a week or a month
  /// has none (DB) is the caller's to hold, and `SeriesPlot` is the one gate.
  factory SeriesPlotGeometry.line({
    required List<SeriesPlotSeries> series,
    required SeriesAxisFit fit,
    required int startDay,
    required int endDay,
    required Size size,
    required bool average,
    List<SeriesPlotReference> references = const [],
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
        _lineOf(
          geometry,
          series[index],
          fit.windows[index],
          fit.goals[index],
          alone: series.length == 1,
        ),
      );
    }
    final referenceYs = _referenceYsOf(geometry, references);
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
      referencePath: _referencePathOf(geometry, referenceYs),
      referenceYs: referenceYs,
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
    List<SeriesPlotReference> references = const [],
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
    references: references,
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
    final y = _levelYOf(geometry, goal, ChartMetrics.goalLineWidth);
    _levelInto(goalPath, geometry, y);
    return (goalPath, y);
  }

  /// Per one of [references], the centre of its snapped line; null out of
  /// reach.
  static List<double?> _referenceYsOf(
    SeriesPlotGeometry geometry,
    List<SeriesPlotReference> references,
  ) => [
    for (final (at, reference) in references.indexed)
      geometry.fit.references[at] == SeriesGoalPlace.inReach
          ? _levelYOf(geometry, reference.value, ChartMetrics.goalLineWidth)
          : null,
  ];

  /// The dashed lines at those of [ys] there are, in one path; null for none.
  static Path? _referencePathOf(
    SeriesPlotGeometry geometry,
    Iterable<double?> ys,
  ) {
    Path? path;
    for (final y in ys.nonNulls) {
      _levelInto(path ??= Path(), geometry, y);
    }
    return path;
  }

  /// A dashed line across the plot at [y], laid out into [into]: a goal's and
  /// a reference line's alike.
  static void _levelInto(Path into, SeriesPlotGeometry geometry, double y) =>
      _dash(
        into,
        0,
        y,
        geometry.size.width,
        y,
        ChartMetrics.goalDash,
        ChartMetrics.goalDashGap,
      );

  /// The centre of a level line of [width] at [value], placed so the edges of
  /// its snapped stroke stand on device pixels.
  static double _levelYOf(
    SeriesPlotGeometry geometry,
    double value,
    double width,
  ) {
    final thickness = geometry.snapWidth(width);
    return geometry.snap(geometry.yOf(value) - thickness / 2) + thickness / 2;
  }

  /// The dashes of every flat line of [series] in one path — they share an
  /// ink and a width (L81) — and each one's y; no path where it has none. The
  /// median's start [ChartMetrics.medianDashShift] later, but on the
  /// average's own pixel row, where in step they cover each other's gaps.
  static (Path?, List<double>) _levelsOf(
    SeriesPlotGeometry geometry,
    SeriesPlotSeries series,
  ) {
    final placed = [
      for (final SeriesPlotLevel(:kind, :value) in series.levels)
        if (value.isFinite)
          (kind, _levelYOf(geometry, value, ChartMetrics.statLineWidth)),
    ];
    if (placed.isEmpty) return (null, const []);
    final path = Path();
    for (final (kind, y) in placed) {
      dashLevel(
        path,
        geometry.size.width,
        y,
        switch (kind) {
          SeriesPlotLevelKind.mean => ChartMetrics.meanDashes,
          SeriesPlotLevelKind.median => ChartMetrics.medianDashes,
          SeriesPlotLevelKind.low ||
          SeriesPlotLevelKind.high => ChartMetrics.extremesDashes,
        },
        shift:
            kind == SeriesPlotLevelKind.median &&
                !placed.contains((SeriesPlotLevelKind.mean, y))
            ? ChartMetrics.medianDashShift
            : 0,
      );
    }
    return (path, [for (final (_, y) in placed) y]);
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

/// [pattern]'s dashes and gaps in turn, each [scale] times its length, from
/// x = 0 to [width] at [y], laid out once into [into] as [_dash]'s are: a flat
/// line's on the plot and its sample's in the key. The pattern starts at
/// [shift], within one period, and runs back from there to 0.
void dashLevel(
  Path into,
  double width,
  double y,
  List<double> pattern, {
  double scale = 1,
  double shift = 0,
}) {
  var at = shift == 0
      ? 0.0
      : shift - pattern.fold(0.0, (sum, part) => sum + part) * scale;
  for (var k = 0; at < width; k = (k + 1) % pattern.length) {
    final end = math.min(at + pattern[k] * scale, width);
    if (k.isEven && end > 0) {
      into
        ..moveTo(math.max(at, 0), y)
        ..lineTo(end, y);
    }
    at = end;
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
