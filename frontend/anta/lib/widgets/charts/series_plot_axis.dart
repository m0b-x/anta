part of 'series_plot_geometry.dart';

/// The value axis of a range (`plot.md` §3): its bounds, its round lines and
/// where each series' goal and each reference line stands. Independent of the
/// plot's size, so the labels' column can be measured from it before the
/// geometry is built.
@immutable
final class SeriesAxisFit {
  const SeriesAxisFit._({
    required this.lo,
    required this.hi,
    required this.ticks,
    required this.goals,
    required this.references,
    required this.windows,
    required this.isEmpty,
  });

  /// The axis's bounds: the top and the bottom of the plot's inner box.
  final double lo;
  final double hi;

  /// The gridlines' values, ascending; empty when the range holds no value,
  /// or when a goal or a reference line stands on each of them.
  final List<double> ticks;

  /// Per series, in the chart's order.
  final List<SeriesGoalPlace> goals;

  /// Per reference line, in the order they were given.
  final List<SeriesGoalPlace> references;

  /// Per series, the window of its data the range holds: the first index
  /// and the index past the last, from two binary searches.
  final List<(int, int)> windows;

  /// Whether the range holds no value in any series: the plot draws its
  /// message, not lines.
  final bool isEmpty;

  /// The fit of [series] between [startDay] and [endDay], both included;
  /// with [average] the trend at the measured days joins the values, so its
  /// line is never cut by the box: a mean may take in days before the range.
  /// A later day's value counts, its average does not: no line draws it
  /// (CK). The flat lines ([SeriesPlotSeries.levels]) are not asked: they lie
  /// within the values.
  ///
  /// Each of [references] joins the axis as a goal does (§17 EH), its reach
  /// measured from the values alone, so one line never brings another in;
  /// one that is not a finite number is no line, as such a goal is none.
  ///
  /// With [fromZero] the values' span takes zero in (`bars.md` §3), so a
  /// bar's length is its value and zero is always a line: a bar chart's
  /// axis ([SeriesPlotGeometry.fitsFromZero]).
  factory SeriesAxisFit.of(
    List<SeriesPlotSeries> series, {
    required int startDay,
    required int endDay,
    required bool average,
    List<SeriesPlotReference> references = const [],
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
      references: [for (final _ in references) SeriesGoalPlace.none],
      windows: windows,
      isEmpty: true,
    );
    if (vMin > vMax) return empty;
    if (fromZero) {
      vMin = math.min(0.0, vMin);
      vMax = math.max(0.0, vMax);
    }
    final levels = [
      for (final s in series) s.goal,
      for (final SeriesPlotReference(:value) in references)
        value.isFinite ? value : null,
    ];
    // Values too far apart for a double's span are drawn as if equal: the
    // axis then centres on the highest.
    final spread = (vMax - vMin).isFinite;
    return _fit(
          spread ? vMin : vMax,
          vMax,
          levels,
          windows,
          reachable: spread,
        ) ??
        empty;
  }

  /// The fit of values from [vMin] to [vMax] with [levels] — a goal or none
  /// per series, then the reference lines — (`plot.md` §3), or null when its
  /// numbers leave a double's range.
  ///
  /// With no value above zero it is the mirror of the fit of the negated
  /// values (EA): laid out above zero and turned over, so no step, tie or
  /// stop below zero can come out unlike its twin above it.
  static SeriesAxisFit? _fit(
    double vMin,
    double vMax,
    List<double?> levels,
    List<(int, int)> windows, {
    required bool reachable,
  }) {
    final flat = _isFlat(vMin, vMax);
    final span = flat
        ? math.max(
            math.max(vMin.abs(), vMax.abs()) * ChartMetrics.zeroSpanShare,
            ChartMetrics.zeroSpanMin,
          )
        : vMax - vMin;
    var lo = vMin;
    var hi = vMax;
    final reach = span * ChartMetrics.goalReachSpans;
    final places = <SeriesGoalPlace>[];
    for (final level in levels) {
      if (level == null) {
        places.add(SeriesGoalPlace.none);
      } else if (!reachable || level < vMin - reach) {
        places.add(
          level < vMax ? SeriesGoalPlace.below : SeriesGoalPlace.above,
        );
      } else if (level > vMax + reach) {
        places.add(SeriesGoalPlace.above);
      } else {
        places.add(SeriesGoalPlace.inReach);
        lo = math.min(lo, level);
        hi = math.max(hi, level);
      }
    }
    // Values that are all zero have no side of their own: they take that of
    // the level farthest from zero, and with none their span stands on zero.
    final mirrored = vMax <= 0 && (vMin < 0 || -lo > hi);
    // Subtracted from zero, never negated: a zero must not turn into −0,
    // which prints a sign.
    if (mirrored) (lo, hi) = (0 - hi, 0 - lo);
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
    // pad fit — never the side that stops at zero.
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
    final lines = [for (var k = first; k <= last; k++) valueOf(k, step)];
    // An in-reach goal's or reference line's own value is no gridline: its
    // dashed line and its label stand there.
    final onLevel = size * 1e-6;
    final ticks = <double>[
      for (final line
          in mirrored ? [for (final one in lines.reversed) 0 - one] : lines)
        if (!levels.indexed.any(
          (entry) =>
              places[entry.$1] == SeriesGoalPlace.inReach &&
              (line - entry.$2!).abs() <= onLevel,
        ))
          line,
    ];
    return SeriesAxisFit._(
      lo: mirrored ? 0 - hi : lo,
      hi: mirrored ? 0 - lo : hi,
      ticks: ticks,
      goals: places.sublist(0, windows.length),
      references: places.sublist(windows.length),
      windows: windows,
      isEmpty: false,
    );
  }

  /// Whether [lo] and [hi] are as good as equal: no span, or one under a
  /// double's noise at their size — 0.1 + 0.2 beside 0.3 is not a span.
  static bool _isFlat(double lo, double hi) =>
      hi - lo <= math.max(lo.abs(), hi.abs()) * ChartMetrics.spanNoiseShare;
}
