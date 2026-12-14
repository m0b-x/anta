import 'package:equatable/equatable.dart';

import '../../models/saved_chart.dart';

/// What one chart's page asks for (`docs/note-charts-roadmap.md` §4.6).
sealed class ChartEvent extends Equatable {
  const ChartEvent();

  @override
  List<Object?> get props => [];
}

/// The page has opened, or asks for its numbers again: the chart's notes are
/// read now.
final class ChartOpened extends ChartEvent {
  const ChartOpened();
}

/// A timeframe chip, a picked window or an arrow's step: the view only,
/// written nowhere. The data is not read again — every range is a window on
/// the same readings (§4.5).
final class ChartRangeChanged extends ChartEvent {
  final ChartRange range;

  /// The window of a [ChartRange.custom] range, and null for a preset. The
  /// bloc holds that rule, not an assert, so it holds in a release build
  /// too: a custom range without its window is ignored, and a preset's
  /// window is dropped.
  final ChartSpan? span;

  const ChartRangeChanged(this.range, {this.span});

  @override
  List<Object?> get props => [range, span];
}

/// The chart was edited, here or on another device. The notes are read again
/// only where [chart] reads differently — another note, another key, other
/// phrases left out, another date format; a new name, goal or colour is drawn
/// from the readings the page already holds.
final class ChartRedefined extends ChartEvent {
  final SavedChart chart;

  const ChartRedefined(this.chart);

  @override
  List<Object?> get props => [chart];
}

/// Whether the chart's route is the current one and the app is in front
/// ([inFront] both). A chart that is not in front reads nothing: it marks
/// itself stale and reads when it comes back, so a chart under the editor
/// never re-reads a note being typed.
final class ChartVisibilityChanged extends ChartEvent {
  final bool inFront;

  const ChartVisibilityChanged(this.inFront);

  @override
  List<Object?> get props => [inFront];
}

/// The bloc's own: `ChartDataService.notesChanged` fired. A page never adds
/// it.
final class ChartNotesChanged extends ChartEvent {
  final Set<String> noteIds;

  const ChartNotesChanged(this.noteIds);

  @override
  List<Object?> get props => [noteIds];
}
