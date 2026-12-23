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

  // ── The plot (`docs/note-charts-specs/plot.md`) ───────────────────────

  /// The painted plot's height, the same at every text scale: the labels
  /// grow around it, so a chart never trades its own room for theirs.
  static const double plotHeight = 200;

  /// Room inside the plot above the highest line and below the lowest, so a
  /// stroke's round cap is never cut by the box.
  static const double plotInsetTop = 12;
  static const double plotInsetBottom = 8;

  /// Room inside the plot before the first day and after the last; the end
  /// holds the latest mark's halo or a later value's ring.
  static const double plotInsetStart = 4;
  static const double plotInsetEnd = 12;

  /// A gridline, snapped to the device's pixels so it stays one crisp line.
  static const double gridLineWidth = 1;

  /// Between the plot's end and the widest value label of the gutter.
  static const double gutterGap = 8;

  /// Between the plot and the date row.
  static const double axisGap = 4;

  /// The 7-day average, the hero line when the average is on (L1).
  static const double averageLineWidth = 2.5;

  /// The line through the measured days when the average is off.
  static const double measuredLineWidth = 1.5;

  /// The measured days under the average: thin and quiet, since the average
  /// and the dots carry the same days at full contrast (L2).
  static const double measuredUnderWidth = 1;
  static const double measuredUnderAlpha = 0.4;

  /// A measured day that stands apart: full ink, so it holds 3:1 in every
  /// slot (L1).
  static const double dotDiameter = 4;

  /// Closer than this to a neighbour, a measured day is joined by a line
  /// rather than drawn as a dot (L2); decimated columns always are.
  static const double minDotSpacing = 6;

  /// The dashed bridge across a gap: present but quieter than a line, since
  /// no day stands under it (L4).
  static const double bridgeWidth = 1.5;
  static const double bridgeAlpha = 0.55;
  static const double bridgeDash = 3;
  static const double bridgeDashGap = 4;

  /// The goal's dashed line across the whole plot.
  static const double goalLineWidth = 1;
  static const double goalDash = 4;
  static const double goalDashGap = 4;

  /// The flag beside an in-reach goal's value and the arrow beside one out
  /// of reach, and the room between glyph and value.
  static const double goalGlyphSize = 14;
  static const double goalGlyphGap = 2;

  /// How far past the values, in spans of them, a goal still joins the axis
  /// (L5): beyond it the values would be pressed into a band of the plot.
  static const double goalReachSpans = 1.0;

  /// The share of the axis's span added above and below, so no line runs
  /// along the plot's edge.
  static const double axisPadShare = 0.10;

  /// The share of a value an axis spans when every value is equal, and the
  /// span it takes at least then (`plot.md` §3, step 1).
  static const double zeroSpanShare = 0.02;
  static const double zeroSpanMin = 1;

  /// A span under this share of the values' size is a double's noise, not a
  /// span: 0.1 + 0.2 beside 0.3 would otherwise draw three lines all
  /// labelled "0.3".
  static const double spanNoiseShare = 1e-9;

  /// The round steps a gridline may take, times a power of ten: the
  /// smallest that leaves at most [gridLinesMax] lines is used.
  static const List<double> gridSteps = [1, 2, 2.5, 5, 10, 20];

  /// Three or four round gridlines (L6): fewer cannot be read against,
  /// more crowd the labels' column at a large text scale.
  static const int gridLinesMin = 3;
  static const int gridLinesMax = 4;

  /// The latest measured value's mark (L3): a dot on a ring of the card's
  /// ground inside a translucent halo.
  static const double latestDotRadius = 4;
  static const double latestRingWidth = 2;
  static const double latestHaloRadius = 10;
  static const double latestHaloAlpha = 0.18;

  /// A value dated after today (CK): a ring in the series ink around the
  /// card's ground. Larger than a measured dot because a hollow dot needs a
  /// hole to read as hollow, and a 1.5 ring around 4 would leave one pixel.
  static const double laterDotDiameter = 6;
  static const double laterDotStroke = 1.5;

  /// Closer than this to a later neighbour, a later day has no ring and the
  /// dashed line carries it: two rings closer would touch and read as one
  /// shape.
  static const double laterDotSpacing = 8;

  /// A later ring's corner in slots 2 and 4: small, so the 6 dp ring reads
  /// square. The shape is the channel that tells two slots apart where their
  /// hues do not (`plot.md` §6); a rounder corner drew a circle.
  static const double laterSquareCorner = 0.5;

  /// What a square mark (slots 2 and 4, L13) gives up on each side against
  /// a round one of the same radius, so the two read as the same size; and
  /// the corners of its dot and its ring.
  static const double squareMarkInset = 0.5;
  static const double squareMarkCorner = 1.5;
  static const double squareRingCorner = 2.5;

  /// The cursor's hairline and the mark on each series' value of the day
  /// being read.
  static const double cursorLineWidth = 1;
  static const double cursorDotRadius = 4.5;
  static const double cursorRingWidth = 2;

  /// A gap is a spacing wider than the larger of this and
  /// [gapCadenceFactor] times the series' median spacing (L4), so a weekly
  /// logger's line stays whole while a daily logger's trip still shows.
  static const int gapDays = 7;
  static const double gapCadenceFactor = 3;

  /// A gap narrower than this on screen stays joined: a bridge of a few
  /// pixels would read as a broken line, not as a stretch away.
  static const double gapMinWidth = 4;

  /// The least room between two date labels; a step that leaves less is
  /// thinned to the next (L7).
  static const double axisLabelMinGap = 8;

  /// The spans in days up to which the date row names days of a month, then
  /// months; past the second it names years.
  static const int dateLabelDaysSpan = 45;
  static const int dateLabelMonthsSpan = 800;

  /// The fewest days back from today an All range starts: a chart whose
  /// first value is days old would otherwise draw it on the plot's leading
  /// edge, under a date row with nothing to name. Two weeks always hold one
  /// of the days that row names.
  static const int allRangeMinDays = 13;

  // ── Bars and buckets (`docs/note-charts-specs/bars.md`) ────────────────

  /// A bucket's bars' share of its slot (L59): the rest is the air that
  /// keeps two buckets apart, where bars filling the slot fuse into an area.
  static const double barGroupShare = 0.7;

  /// The widest bar: wider, one month of three reads as a block.
  static const double barMaxWidth = 24;

  /// The narrowest bar; under it a series draws its dense form, one column
  /// a pixel (DD, L67).
  static const double barMinWidth = 2;

  /// Between two bars of one bucket.
  static const double barInnerGap = 1;

  /// The least air between two buckets' groups where the share gives bars
  /// under [barMinWidth]: the group then grows past its share, bars of
  /// [barMinWidth] each, until this is all that is left — so a goal that
  /// narrows the plot never turns a month of bars into lines.
  static const double barGroupMinGap = 1;

  /// A bar's far corners; the corners on the baseline stay square.
  static const double barCornerRadius = 2;

  /// A later bar's dashed outline (L63).
  static const double laterBarStroke = 1.5;

  /// Under this width a later bar has no room for a hollow and is one
  /// dashed stroke up its centre.
  static const double laterBarMinHollow = 5;

  /// The zero line bars stand on, in place of zero's gridline (L61).
  static const double baselineWidth = 1;

  /// The card's ground each side of a line drawn over bars (L66), so a line
  /// in a bar's own ink still reads over it.
  static const double lineCasing = 1.5;

  /// Between the read bucket's bars and the cursor's box (L65), the box's
  /// least width — one narrow bar, the dense form — and its corner.
  static const double barCursorPad = 2;
  static const double barCursorMinWidth = 8;
  static const double barCursorRadius = 4;

  /// The text scale the readout's large number stops following (L15): at
  /// 2.0 it would take the card.
  static const double readoutMaxTextScale = 1.3;

  /// The readout's value line at scale 1.0, a 48 dp close button's height.
  static const double readoutValueHeight = 48;

  /// A fact's number and the To goal figure beside the latest value.
  static const double factValueSize = 17;
  static const double factValueLineHeight = 22;

  /// Several series: a series' value in its readout cell.
  static const double multiValueSize = 22;
  static const double multiValueLineHeight = 28;

  /// Several series: between the caption line and the cells.
  static const double multiCaptionGap = 6;

  /// Between two cells of the readout, across and down.
  static const double factGap = 8;

  /// A series' mark beside its name: a circle, or a rounded square for
  /// slots 2 and 4, so the series are told apart without colour.
  static const double legendMarkSize = 10;
  static const double legendMarkGap = 6;
  static const double legendMarkRadius = 2.5;

  // ── A chart's page (`docs/note-charts-specs/pages.md` §3) ─────────────

  /// The chart card's padding around the readout and the plot: the readout
  /// lays out its share itself, so its close button's box stays inside it.
  static const double cardPaddingHorizontal = 16;
  static const double cardPaddingTop = 12;
  static const double cardPaddingBottom = 12;

  /// Between the readout's caption block and the plot's top.
  static const double readoutPlotGap = 8;

  /// The mean the readout's caption template is laid out with before there
  /// is one: as wide as a weight or a measurement in the hundreds is written,
  /// so the caption block keeps its height when the data lands (L20).
  static const double readoutTemplateMean = 888.8;

  /// Above and below the facts, under the card's hairline.
  static const double factsPaddingVertical = 10;

  /// A range chip is never narrower than its 48 dp target: "1Y" and "All"
  /// measured 45, and the gap between two chips is not a place to aim at.
  static const double rangeChipMinWidth = 48;

  /// The window line's side padding (`timeframe.md` §2): with the arrows'
  /// 24 dp glyph centred in its 48 dp button, the ◄ glyph's edge meets the
  /// chips' 16 dp edge.
  static const double windowLineInset = 4;

  /// The first of the seven days whose dates size a day's slot (the window
  /// line's one-day templates, the Timeframe sheet's day rows): from the
  /// 22nd every day is two digits, and the seven fall on every weekday.
  static const int dayTemplateFirst = 22;

  /// Several series' facts as one table: between two of its columns, and
  /// the least its names' column keeps, unless every name fits in less,
  /// before the table gives way to a line of facts per series (German at
  /// 2.0 on a 360 dp phone).
  static const double factColumnGap = 12;
  static const double factNameMinWidth = 72;

  // ── The sheets (`docs/note-charts-specs/sheets.md`) ───────────────────

  /// A chart's name shows its counter from here, near the limit only.
  static const int nameCounterFrom = 50;

  /// A note's title in the setup: two lines, then an ellipsis, so one long
  /// word is not broken over a column of fragments.
  static const int noteTitleMaxLines = 2;

  /// How long a value's sheet waits after the last keystroke in its key
  /// before it reads the notes again: a pause, not every keystroke.
  static const Duration previewDebounce = Duration(milliseconds: 250);

  /// The preview box's padding (L25): the rows start at the group's text
  /// inset, and the count slot ends above the box's rounded edge.
  static const double previewPaddingHorizontal = 16;
  static const double previewPaddingTop = 6;
  static const double previewPaddingBottom = 10;

  /// A reading's row at 1.0, and the air around the scaled label line that
  /// sets it from the scale at which that line outgrows it.
  static const double previewRowHeight = 30;
  static const double previewRowAir = 10;

  /// Between the last reading and the count line, and the caption lines the
  /// count slot always holds, so a short count never moves the box.
  static const double previewCountGap = 6;
  static const int previewCountLines = 2;

  /// The count slot's lines from [previewCountLargeFrom] up: German's three
  /// parts at 2.0 on a 360 dp phone need a third line.
  static const int previewCountLinesLarge = 3;
  static const double previewCountLargeFrom = 1.6;

  /// The key's hint wraps rather than being cut (German at 2.0).
  static const int keyHintMaxLines = 2;

  /// The leave-out field's characters: every phrase at its longest, with a
  /// comma and a blank between each two, so the field's own cap never
  /// cuts what the phrases' formatter would let through.
  static const int skipFieldMaxLength =
      maxSkipPhrases * skipPhraseMaxLength + (maxSkipPhrases - 1) * 2;

  /// The value the setup's hint line writes after the day
  /// (`dates.md` L39): a weight, with a decimal so the app language's mark
  /// shows how a decimal is written.
  static const double hintSampleValue = 92.5;

  /// The largest count a Dates option's caption slot is laid out for, so a
  /// count that lands never makes its row taller (L32).
  static const int datesCountTemplate = 9999;

  /// Between the Dates sheet's example slot and its letters' help line.
  static const double datesHelpGap = 4;

  /// A value as the sheets write it — the preview's readings, a stored goal:
  /// the app's number format keeps at most two decimals (§4.9).
  static const int valueDecimals = 2;

  /// The magnitude from which a number on a note's line is not a reading:
  /// beyond it a double no longer holds two decimals, and a sum of such
  /// values overflows or cancels the small ones beside it — a chart would
  /// draw and average numbers the note never held.
  static const double valueMaxMagnitude = 1e15;

  /// What a goal can be typed to: fifteen digits stay under 2^53, so a
  /// whole goal is always an exact int.
  static const int goalMaxLength = 15;

  /// 2^53: from here a double no longer holds every whole number, so a goal
  /// this large stays a double rather than becoming an int it is not.
  static const double goalWholeLimit = 9007199254740992;

  /// A colour swatch's target: the app's 48 dp, the four side by side with
  /// no gap.
  static const double swatchTargetSize = 48;

  /// A colour swatch's mark — a circle for slots 1 and 3, a square with
  /// [swatchMarkCorner] for slots 2 and 4 — and the selected one's two
  /// rings: a gap in the group's ground, then the `onSurface` ring.
  static const double swatchMarkSize = 28;
  static const double swatchMarkCorner = 7;
  static const double swatchRingGap = 2;
  static const double swatchRingWidth = 2;
}
