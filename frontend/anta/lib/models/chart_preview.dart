import 'package:equatable/equatable.dart';

import '../utils/calendar_check_pattern.dart' show CheckPatternProblem;
import 'saved_chart.dart';

/// What a value's sheet shows under "Found in your notes" (`sheets.md` §3):
/// either what the value as typed finds in the chart's notes, or why it
/// finds nothing. The sheet never reads a note itself — it hands its draft
/// to a [ChartPreviewReader] and draws the answer.
sealed class ChartPreview extends Equatable {
  const ChartPreview();
}

/// One day's value as the preview lists it.
final class ChartPreviewReading extends Equatable {
  /// The civil day, at local midnight.
  final DateTime day;

  /// The day's value after the series' fold.
  final double value;

  const ChartPreviewReading({required this.day, required this.value});

  @override
  List<Object?> get props => [day, value];
}

/// What was found: the newest readings and the three counts of the count
/// line. No reading at all is "Nothing found yet".
final class ChartPreviewFound extends ChartPreview {
  /// Newest first, at most `ChartMetrics.previewRows`, none after today.
  final List<ChartPreviewReading> readings;

  /// The days with a value up to today — what the chart measures.
  final int values;

  /// Lines that hold the value but no date in force (B, V).
  final int undated;

  /// Values dated after today: the chart draws them but measures none, so
  /// they are counted beside the rows rather than listed (CN).
  final int afterToday;

  /// Lines whose value one of the series' phrases left out (BW, L41).
  final int skipped;

  const ChartPreviewFound({
    this.readings = const [],
    this.values = 0,
    this.undated = 0,
    this.afterToday = 0,
    this.skipped = 0,
  });

  @override
  List<Object?> get props => [readings, values, undated, afterToday, skipped];
}

/// The pattern cannot be read, or ran out of its budget on the notes'
/// lines ([CheckPatternProblem.ranOut]): the read gives nothing to draw.
final class ChartPreviewProblem extends ChartPreview {
  final CheckPatternProblem problem;

  const ChartPreviewProblem(this.problem);

  @override
  List<Object?> get props => [problem];
}

/// Reads [series] — the value's draft — over [source]'s notes in its date
/// order. The data service answers it once S6 binds it; a test answers it
/// with a fake.
typedef ChartPreviewReader =
    Future<ChartPreview> Function(ChartSeries series, NotesChartSource source);
