import 'package:equatable/equatable.dart';

import '../../models/chart_data.dart';
import '../../models/chart_series_data.dart';
import '../../models/saved_chart.dart';

/// What one chart's page draws. The typed data is held by reference, never
/// copied and never turned into spans or paths here (§4.6).
sealed class ChartState extends Equatable {
  /// The definition as the page holds it now.
  final SavedChart chart;

  /// The timeframe on screen — the chart's own when it opened, a chip's
  /// afterwards; never stored.
  final ChartRange range;

  /// The window on screen where [range] is [ChartRange.custom], else null;
  /// never stored either.
  final ChartSpan? span;

  const ChartState({required this.chart, required this.range, this.span});

  @override
  List<Object?> get props => [chart, range, span];
}

/// The notes are being read. [previous] is what was drawn before, kept so a
/// refold does not blank a plot the person is looking at — null on the first
/// read.
final class ChartLoading extends ChartState {
  final ChartReady? previous;

  /// The first day of the chart's weeks as the bloc last learned it, a
  /// `DateTime` weekday; null while it knows none. The page widens the
  /// window it shows with it, so a weekly chart's label does not move when
  /// the read lands (§16 DT).
  final int? weekStart;

  const ChartLoading({
    required super.chart,
    required super.range,
    super.span,
    this.previous,
    this.weekStart,
  });

  @override
  List<Object?> get props => [...super.props, previous, weekStart];
}

/// The read failed outright: the page says so and keeps its chips live.
final class ChartFailed extends ChartState {
  /// Which answer this is, as [ChartReady.stamp] and for the same reason:
  /// a second failure in a row carries the same chart and range, and
  /// `Bloc.emit` would drop it — a page that says something per failed
  /// attempt would say it once.
  final int stamp;

  /// As [ChartLoading.weekStart]: the window a failed read still shows.
  final int? weekStart;

  const ChartFailed({
    required super.chart,
    required super.range,
    super.span,
    required this.stamp,
    this.weekStart,
  });

  @override
  List<Object?> get props => [...super.props, stamp, weekStart];
}

/// The chart's numbers, as of the day they were folded against.
final class ChartReady extends ChartState {
  /// One result per series of [chart], in its order, and the notes the read
  /// left out.
  final ChartData data;

  /// The days [range] draws, widened to the chart's whole buckets
  /// ([chartWindowOf], §14 CZ): computed once here, beside [facts], so the
  /// plot, the facts, Values and the arrows read one window (DG).
  final ChartSpan window;

  /// What [window] reads as, per series and in the same order: computed
  /// once with the state, never per frame
  /// ([ChartSeriesData.factsBetween]).
  final List<ChartRangeFacts> facts;

  /// Which answer this is. `Bloc.emit` drops a state equal to the current
  /// one, and a range step or a refold can land on data that compares equal
  /// — the same readings read again, a window with the same facts — so
  /// without a stamp the page's gate would never see its answer.
  final int stamp;

  const ChartReady({
    required super.chart,
    required super.range,
    super.span,
    required this.data,
    required this.window,
    required this.facts,
    required this.stamp,
  });

  /// The day the values were folded as of: every fact is read up to it, and
  /// a value dated later is only drawn (CI) — unless the chart takes later
  /// values like the rest (§13.6 CP), when the facts read them too.
  int get today => data.today;

  @override
  List<Object?> get props => [...super.props, data, window, facts, stamp];
}
