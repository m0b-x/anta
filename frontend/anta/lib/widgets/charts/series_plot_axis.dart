part of 'series_plot_geometry.dart';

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
    // Nor above it where nothing drawn is (EA). Not both: values that are
    // all zero still need a span, and take the floor's.
    final capped = !floored && hi <= 0;
    if (_isFlat(lo, hi)) {
      final centre = lo / 2 + hi / 2;
      lo = centre - span / 2;
      hi = centre + span / 2;
    }
    final pad = (hi - lo) * ChartMetrics.axisPadShare;
    lo -= pad;
    hi += pad;
    if (floored && lo < 0) lo = 0;
    if (capped && hi > 0) hi = 0;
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
      if (!(capped && last >= 0) && (up <= down || floored && first <= 0)) {
        hi += up;
        last++;
      } else {
        lo -= down;
        first--;
      }
    }
    if (floored && lo < 0) lo = 0;
    if (capped && hi > 0) hi = 0;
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
