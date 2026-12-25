import 'saved_list_name.dart';

/// The limits of note charts (`docs/note-charts-roadmap.md` §4.10): what the
/// store, the codec and the reading of a note's text bound. A chart owns no
/// data — the note stays the only place its values live — so every number
/// here bounds work, never storage. A new constant that bounds what is
/// stored, read or computed belongs here; one that sizes or draws a surface
/// belongs to `ChartMetrics`.
abstract final class ChartLimits {
  /// Charts a database may hold; the service refuses past it, a restore does
  /// not, as the checks' store does.
  static const int maxCharts = 50;

  /// Notes one chart reads. Every read scans each note whole, so the count
  /// is the cost of opening a chart.
  static const int maxNotes = 8;

  /// Series one chart draws; a payload with more decodes unreadable.
  static const int maxSeries = 4;

  /// The reference lines one chart draws (§17 EG), bounded by the plot's
  /// legibility: a line past it is kept in the payload, never cut.
  static const int maxLines = 6;

  /// A reference line's name: a word or two in the key under the plot. The
  /// sheet's limit; a longer one stored elsewhere is read whole.
  static const int lineNameMaxLength = 32;

  /// The days a chart's trend line means over (§18 EZ): seven where none is
  /// stored. One day would be the values themselves, and past a year of a
  /// daily log the trend is the average line.
  static const int averageDaysDefault = 7;
  static const int averageDaysMin = 2;
  static const int averageDaysMax = 365;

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

  /// The characters a read on the UI isolate takes, in whole lines, between
  /// two looks at the clock (§16 DP): one long note under
  /// [isolateThresholdChars] still gives the turn back inside itself — in
  /// characters, because a few lines of long prose can be that whole note —
  /// and a look per line would cost more than the line.
  static const int readSliceChars = 4096;

  /// Readings kept, one entry per note and value read (§16 DO), so a second
  /// value added reads only itself. A chart of eight notes and four values
  /// is 32 entries, so a step between ranges re-reads nothing and several
  /// charts stay read at once.
  static const int readingCacheSize = 256;

  /// Rows a series sheet's preview lists, so what a key finds is shown
  /// before it is saved.
  static const int previewRows = 5;

  /// A chart's date format (§11, BT): the longest premade one is 12, so 24
  /// holds any order a person writes with room for words between the parts.
  static const int dateFormatMaxLength = 24;

  /// The phrases a series leaves lines out by (BW), and the characters of
  /// one: each is a substring test on every line that holds a value, so the
  /// count bounds work, and a phrase is a marker, not a sentence.
  static const int maxSkipPhrases = 8;
  static const int skipPhraseMaxLength = 32;

  /// The fewest days back from today an All range starts: a chart whose
  /// first value is days old would otherwise draw it on the plot's leading
  /// edge, under a date row with nothing to name. Two weeks always hold one
  /// of the days that row names.
  static const int allRangeMinDays = 13;

  /// The magnitude from which a number on a note's line is not a reading:
  /// beyond it a double no longer holds two decimals, and a sum of such
  /// values overflows or cancels the small ones beside it — a chart would
  /// draw and average numbers the note never held.
  static const double valueMaxMagnitude = 1e15;

  /// The decimals a chart's number is rounded to wherever it is written,
  /// and so where one typed in a sheet is shown to be read back (§4.9).
  static const int valueDecimals = 2;

  /// The digits a goal or a reference line's number is typed in: fifteen
  /// stay under 2^53, so a whole one is always an exact int. Its sign, its
  /// decimal mark and its separators are none of them.
  static const int goalMaxLength = 15;

  /// 2^53: from here a double no longer holds every whole number, so a typed
  /// number this large stays a double rather than becoming an int it is not.
  static const double goalWholeLimit = 9007199254740992;
}
