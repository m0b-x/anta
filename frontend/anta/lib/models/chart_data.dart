import 'package:equatable/equatable.dart';

import '../utils/calendar_check_pattern.dart';
import 'chart_note_readings.dart';
import 'saved_chart.dart';

/// Why a chart left one of the notes it names out of its plot
/// (`docs/note-charts-roadmap.md` §4.6).
enum ChartNoteProblem {
  /// No live row under that id: the note is gone or deleted.
  notFound,

  /// The partner's, by the share census — never read (M).
  fromPartner,

  /// The row is there but its body could not be loaded yet.
  notAvailable,
}

/// A note a chart names and did not read, named by its title — `''` for one
/// whose row is gone, which has no title to name.
typedef ChartNoteLeftOut = ({
  String noteId,
  String title,
  ChartNoteProblem problem,
});

/// One series of a chart as its source answered it: the folded points, and
/// what the preview's count line says beside their number (§4.8).
final class ChartSeriesResult extends Equatable {
  /// The plot's data, where each day came from, and how many values are
  /// dated after today — drawn, never measured (CH, CI).
  final ChartSeriesReading reading;

  /// Lines of every note read on which the key found a value but which
  /// carried no date (AH), summed over the chart's notes.
  final int linesWithoutDate;

  /// The first problem any of the notes reported for this series' key — an
  /// empty key, a pattern the guard refuses, or one too dear for the text.
  /// Every note of a chart reads with the same compiled key, so the first is
  /// the only one.
  final CheckPatternProblem? problem;

  /// Lines of every note read whose value the series' phrases left out
  /// (BW), summed over the chart's notes.
  final int linesLeftOut;

  const ChartSeriesResult({
    required this.reading,
    required this.linesWithoutDate,
    required this.problem,
    this.linesLeftOut = 0,
  });

  @override
  List<Object?> get props => [reading, linesWithoutDate, problem, linesLeftOut];
}

/// What one read of a chart gave (§4.6): a result per series, in the chart's
/// own order, and the notes it could not read.
///
/// Nothing of it is stored (H): it is a pure function of the notes' text as
/// they stood when the chart was last in front.
final class ChartData extends Equatable {
  /// One per series of the chart, in its order — so a page indexes its
  /// series and this list alike.
  final List<ChartSeriesResult> series;

  /// The notes the chart names and did not read, in the chart's note order.
  /// Empty is the whole chart read.
  final List<ChartNoteLeftOut> notesLeftOut;

  /// How many of the chart's notes were read.
  final int notesRead;

  /// The day the values were folded as of: every fact of a range is read
  /// against it, so a page never asks the clock a second time.
  final int today;

  /// The weekday the calendar's weeks started on when the values were
  /// folded (§14 CY): a weekly chart's window is widened by the same weeks
  /// its values were grouped by, so nothing asks the settings a second time.
  /// Monday for any other chart, which never asks them at all.
  final int weekStart;

  const ChartData({
    required this.series,
    required this.notesLeftOut,
    required this.notesRead,
    required this.today,
    this.weekStart = DateTime.monday,
  });

  /// A chart that read nothing at all — no note to read, or none readable —
  /// with one empty result per series of [chart], so a page still indexes
  /// its series against [series]. The fold is not handed the chart's
  /// `averageDays`: of no notes it is always the shared empty data, whose days
  /// are the default, so a word for them reads the chart's own.
  factory ChartData.unread({
    required SavedChart chart,
    required int today,
    int weekStart = DateTime.monday,
    List<ChartNoteLeftOut> notesLeftOut = const [],
  }) => ChartData(
    series: List.unmodifiable([
      for (final one in chart.series)
        ChartSeriesResult(
          reading: ChartSeriesReading.fold(
            notes: const [],
            fold: one.fold,
            today: today,
          ),
          linesWithoutDate: 0,
          problem: null,
        ),
    ]),
    notesLeftOut: List.unmodifiable(notesLeftOut),
    notesRead: 0,
    today: today,
    weekStart: weekStart,
  );

  @override
  List<Object?> get props => [
    series,
    notesLeftOut,
    notesRead,
    today,
    weekStart,
  ];
}
