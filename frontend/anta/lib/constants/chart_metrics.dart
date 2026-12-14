import 'saved_list_name.dart';

/// The limits and the named numbers of note charts
/// (`docs/note-charts-roadmap.md` §4.10): what the store, the codec and the
/// reading of a note's text bound. A chart owns no data — the note stays the
/// only place its values live — so every number here bounds work, never
/// storage.
abstract final class ChartMetrics {
  /// Charts a database may hold; the service refuses past it, a restore does
  /// not, as the checks' store does.
  static const int maxCharts = 50;

  /// Notes one chart reads. Every read scans each note whole, so the count
  /// is the cost of opening a chart.
  static const int maxNotes = 8;

  /// Series one chart draws; a payload with more decodes unreadable.
  static const int maxSeries = 4;

  /// A chart's name, as long as a saved list's.
  static const int nameMaxLength = kSavedListNameMaxLength;

  /// The characters of one line a value is read from. A chart reads a line a
  /// day, not a document: past this the line is prose that happens to hold
  /// digits.
  static const int lineScanMaxChars = 2000;

  /// The characters from which a read leaves the UI isolate. Below it the
  /// hand-off costs more than the scan.
  static const int isolateThresholdChars = 65536;

  /// How long a surface reads before it lets a frame draw: a quarter of a
  /// 60 Hz frame, so a chip tapped meanwhile is handled within a frame.
  static const Duration readSliceBudget = Duration(milliseconds: 4);

  /// Readings kept, one entry per note read — holding every series of that
  /// pass, since a chart's notes are all read with the same compiled keys
  /// (§4.6). A chart of eight notes is eight entries, so a step between
  /// ranges re-reads nothing and several charts stay read at once.
  static const int readingCacheSize = 64;

  /// Rows a series sheet's preview lists, so what a key finds is shown
  /// before it is saved.
  static const int previewRows = 5;
}
