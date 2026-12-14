import 'package:equatable/equatable.dart';

import '../../models/saved_chart.dart';

/// What the Charts list draws. It holds definitions only — no chart's
/// numbers reach it, and opening the page reads no note (N).
sealed class ChartsState extends Equatable {
  const ChartsState();

  @override
  List<Object?> get props => [];
}

/// Before the store has answered: the page draws its bar and nothing else.
final class ChartsLoading extends ChartsState {
  const ChartsLoading();
}

/// The store could not be reached at all; the page says so and offers a
/// retry, which sends [ChartsOpened] again.
final class ChartsFailed extends ChartsState {
  const ChartsFailed();
}

/// Every live chart in display order, a chart made by a newer version among
/// them — listed so it can be deleted (Z).
final class ChartsReady extends ChartsState {
  final List<SavedChart> charts;

  /// The store holds `ChartMetrics.maxCharts`: the bar's + is disabled.
  final bool full;

  const ChartsReady({required this.charts, required this.full});

  bool get isEmpty => charts.isEmpty;

  @override
  List<Object?> get props => [charts, full];
}
