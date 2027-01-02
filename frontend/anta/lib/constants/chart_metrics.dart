import 'package:material_ui/material_ui.dart';

import '../core/mac_layout.dart';
import 'chart_limits.dart';

/// The named numbers of note charts' surfaces: the plot's, the page's and
/// the sheets' dp and look. A new constant that sizes or draws a surface
/// belongs here; one that bounds what is stored, read or computed belongs to
/// [ChartLimits].
abstract final class ChartMetrics {
  // ── The plot (`docs/note-charts-specs/plot.md`) ───────────────────────

  /// The painted plot's height, the same at every text scale: the labels
  /// grow around it, so a chart never trades its own room for theirs.
  static double get plotHeight => MacLayout.active ? 260 : 200;

  /// How far along the plot a press of the Mac's mouse may travel and still be
  /// a click, which holds a day or lets go of it: a hand shakes. From here on
  /// it drags, and holds the day it ends on.
  static const double plotClickTravel = 4;

  /// The corners of the focus ring around the plot on the Mac, the one part
  /// of the card that the keys stop at.
  static const double plotFocusRadius = 6;

  /// Room inside the plot above the highest line and below the lowest, so a
  /// stroke's round cap is never cut by the box.
  static const double plotInsetTop = 12;
  static const double plotInsetBottom = 8;

  /// Room inside the plot before the first day and after the last; the end
  /// holds the latest mark's ring or a later value's.
  static const double plotInsetStart = 4;
  static const double plotInsetEnd = 12;

  /// A gridline, snapped to the device's pixels so it stays one crisp line.
  static const double gridLineWidth = 1;

  /// Between the plot's end and the label column, whose labels all start there
  /// (L101): each touches its line but for this.
  static const double gutterGap = 8;

  /// How far a label may stand off its line before a leader ties the two
  /// (L95): nearer, the eye still joins them. The leader's stroke, and the
  /// room it leaves before its label.
  static const double levelLabelShift = 2;
  static const double levelLeaderWidth = 1;
  static const double levelLeaderInset = 2;

  /// The share of the card's content the label column's widest text may take
  /// with the flat lines' numbers in it: past it they say their names alone,
  /// and the facts under the plot give the numbers.
  static const double levelGutterShare = 0.36;

  /// Between the plot and the date row.
  static const double axisGap = 4;

  /// The line through the measured days: the chart's main line whether the
  /// trend is on or off (§18 ER), and its heaviest stroke (L103).
  static const double measuredLineWidth = 2;

  /// The same where one series' measured days stand on average closer than
  /// [denseLineSpacing]: at full weight a year of noisy days fills in to a
  /// blot (L103).
  static const double denseLineWidth = 1.25;
  static const double denseLineSpacing = 2;

  /// A measured day that stands apart: full ink, so it holds 3:1 in every
  /// slot (L1), in a ring of the card's ground that parts it from the line
  /// through it (L102).
  static const double dotDiameter = 6;
  static const double dotRingWidth = 1.5;

  /// Closer than this to a neighbour, a measured day is joined by a line
  /// rather than drawn as a dot (L2, L102): nearer, the dots read as beads on
  /// a string. Decimated columns always are joined.
  static const double minDotSpacing = 12;

  /// The dashed bridge across a gap: present but quieter than a line, since
  /// no day stands under it (L4). The later values' line and the stroke of a
  /// later bar too narrow to be hollow share its dashes.
  static const double bridgeWidth = 2;
  static const double bridgeAlpha = 0.55;
  static const double bridgeDash = 3;
  static const double bridgeDashGap = 4;

  /// The goal's line across the whole plot: solid, as a target the person set
  /// is firm where a figure the chart worked out is not (L93).
  static const double goalLineWidth = 1.25;

  /// A reference line's: solid too, and under the goal's weight, since it
  /// asks nothing.
  static const double referenceLineWidth = 1;

  /// The flag beside an in-reach goal's value and the arrow beside one out
  /// of reach, and the room between glyph and value.
  static const double goalGlyphSize = 14;
  static const double goalGlyphGap = 2;

  /// The air before the pole inside the flag's box at [goalGlyphSize], which
  /// that box gives back to the left, so the pole stands where the label
  /// column's text begins.
  static const double goalGlyphBearing = 2.5;

  /// The key under the date row: the room above it, between two entries —
  /// nearer, a line without a name read as the end of a range the entry before
  /// it began — and between a name and its number, a word space. The last two
  /// are scaled with the text.
  static const double referenceKeyGap = 8;
  static const double referenceKeySpacing = 20;
  static const double referenceKeyNumberGap = 4;

  /// The stroke of a reference line's mark there: the line's own 1 dp would be
  /// a hair beside a word, and the computed lines' weight would make it more
  /// than a line that asks nothing. It grows with the mark's box.
  static const double referenceKeyStroke = 1.5;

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
  /// ground, larger than a day's so it reads as the line's end. No halo: a
  /// glow with no meaning (L102).
  static const double latestDotRadius = 4.5;
  static const double latestRingWidth = 2;

  /// A value dated after today (CK): a ring in the series ink around the
  /// card's ground. Larger than a measured dot because a hollow dot needs a
  /// hole to read as hollow.
  static const double laterDotDiameter = 7;
  static const double laterDotStroke = 1.5;

  /// Closer than this to a later neighbour, a later day has no ring and the
  /// dashed line carries it: two rings closer would touch and read as one
  /// shape.
  static const double laterDotSpacing = 8;

  /// A later ring's corner in slots 2 and 4: small, so the 7 dp ring reads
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

  // ── The computed lines (`docs/note-charts-specs/polish.md` §2, §5, §6) ──

  /// The way from a series' ink to `outline` where the ink of what the chart
  /// worked out stands (L78): one rule tells it from what the person wrote in
  /// every slot, and holds 3:1 in both themes.
  static const double computedInkShift = 0.5;

  /// The way from a series' ink to `onSurface` where its strong ink stands
  /// (L92): the one ink that reads on a bar and beside it, still told from
  /// another series'.
  static const double strongInkShift = 0.7;

  /// The contrast a filled bar's ink leaves the strong ink over it (L91): the
  /// 3:1 a mark needs, and a hair for the rounding to a screen's colours.
  static const double barInkContrast = 3.1;

  /// The trend's one solid line (L97), under the values' weight; thinner
  /// among several series, where the values' 2 must show on each side of it.
  static const double trendLineWidth = 1.5;
  static const double trendLineWidthSeveral = 1;

  /// The trend over bars with air between them, which would break a thinner
  /// line up.
  static const double trendOverBarsWidth = 2;

  /// The card's ground on each side of the trend over a mass of noisy days
  /// (L111), where no one ink stands out from the bright values and the dark
  /// card both; thinner among several series, as the line is.
  static const double trendEdge = 1;
  static const double trendEdgeSeveral = 0.5;

  /// How many of its edged widths the days must stand from the trend, on
  /// average, before it takes the edge: at one width a calm year lost nearly
  /// half its values' ink to the edge and read as specks round the line.
  static const double trendEdgeSwing = 2;

  /// A flat line at a figure of the period shown.
  static const double statLineWidth = 1;

  /// The least ground between a flat line's edge and that of a line drawn
  /// before it (L108): nearer, dashes hang on a goal as a torn edge and two
  /// broken lines close into a ragged one, so it is not drawn.
  static const double levelClearGap = 1.5;

  /// The flat lines' strokes, dash and gap in turn: broken, as the chart
  /// worked them out (L93), and long for the average, short for the median,
  /// since the colour already names the series.
  static const List<double> meanDashes = [10, 4];
  static const List<double> medianDashes = [4, 4];

  /// The low's and the high's round dots, and about how far one's centre
  /// stands from the next's: the pitch gives way so that a whole dot stands at
  /// each edge of the plot.
  static const double extremesDotWidth = 1.5;
  static const double extremesDotPitch = 4;

  /// A line's mark in the key under the dates: wide enough for two dashes of
  /// the longest pattern and the gap between them, which show as a rhythm and
  /// not as a dash. It grows with the text up to [readoutMaxTextScale].
  static const double computedKeyMarkWidth = 24;
  static const double computedKeyMarkHeight = 12;

  /// The mark's stroke: the plot's 1 dp would be a hair beside a word.
  static const double computedKeyStroke = 2;

  /// A line's sample as its switch's glyph in the setup (L86): the stroke
  /// that weighs as much as the icons of the rows around it.
  static const double setupSampleStroke = 1.75;

  /// How far the trend's curve there starts under the centre and ends over
  /// it: in a square a level line reads as a bar.
  static const double setupTrendRise = 4;

  // ── Bars and buckets (`docs/note-charts-specs/bars.md`) ────────────────

  /// A bucket's bars' share of its slot (L59): the rest is the air that
  /// keeps two buckets apart, where bars filling the slot fuse into an area.
  static const double barGroupShare = 0.72;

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

  /// A bar's far corners (L105), half its width at most: a rounded end reads
  /// as a finished one. The corners on the baseline stay square.
  static const double barCornerRadius = 4;

  /// A later bar's outline, whole and solid (L115); the thin one on a bar under
  /// [laterBarThinBelow] wide, where the other would leave no hollow to see.
  static const double laterBarStroke = 1.5;
  static const double laterBarStrokeThin = 1;
  static const double laterBarThinBelow = 5;

  /// Under this width a later bar has no room for a hollow and is one
  /// dashed stroke up its centre.
  static const double laterBarMinHollow = 3;

  /// The zero line bars stand on, in place of zero's gridline (L61).
  static const double baselineWidth = 1;

  /// Between the read bucket's bars and the edge of the cursor's tint (L106),
  /// the tint's least width — one narrow bar, the dense form — and its corner.
  static const double barCursorPad = 2;
  static const double barCursorMinWidth = 8;
  static const double barCursorRadius = 4;

  /// How much of the strong ink the tint takes: a soft ground, since the bar
  /// in full strong ink is what says which one is read.
  static const double barCursorTint = 0.10;

  /// How much of it the inside of a later bar takes while it is read (L116):
  /// changed like every read bar, and still not a measured one.
  static const double laterReadFill = 0.5;

  /// Where no bar read is at least this high, the hairline and the dot of a
  /// line chart mark the value too: a 1 beside a 1200 is a bar nobody sees
  /// change its ink.
  static const double barReadMinHeight = 3;

  /// The text scale the readout's large number stops following (L15), and the
  /// plot's label column and date row (L104): at 2.0 the first would take the
  /// card and the others the plot. The same numbers stand at full scale in the
  /// facts, the key and the Values list.
  static const double readoutMaxTextScale = 1.3;

  /// The readout's value line at scale 1.0: a 48 dp close button's height, and
  /// on the Mac, whose button is smaller, the line its number sits on.
  static double get readoutValueHeight => MacLayout.active ? 42 : 48;

  /// On the Mac, between the close button of a held day and the goal's block,
  /// which stands beside it as long as the day is read.
  static const double readoutCloseGap = 8;

  /// The day whose date stands for its month's where the Mac's readout looks
  /// for the widest date of a year: the last with two digits, which are written
  /// wider than one, that every month has.
  static const int readoutWideDay = 28;

  /// What stands in for the widest trend beside the day a Mac's readout reads,
  /// before any is known: of a number's digits this share of the next power of
  /// ten, which is eights alone (888 of 1,000), the widest digit in most fonts,
  /// and two decimals of them, for a mean has two whatever its values have.
  static const double readoutWideWhole = 8 / 9;
  static const double readoutWideDecimals = 0.88;

  /// A fact's number and the distance to the goal beside the latest value.
  static const double factValueSize = 17;
  static const double factValueLineHeight = 22;

  /// The number one series' five facts, the median among them, are folded by:
  /// a weight or a change of three digits. The data's own are not measured,
  /// so the band has one height whatever the range holds (`lines.md` §7).
  static const double factMedianTemplate = -888.8;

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

  /// How wide the Mac's card lets what is read from side to side become, its
  /// padding not counted: the readout with the facts of one value, and the
  /// facts' table of several. In a wide window a number would otherwise stand
  /// far from its name.
  static const double readMaxWidth = 664;
  static const double factTableMaxWidth = 440;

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

  /// A segment of the Mac toolbar's range switch, and the least one is where
  /// the detail is narrow; a label that needs more has it.
  static const double rangeSegmentWidth = 64;
  static const double rangeSegmentMinWidth = 40;

  /// A cut title narrower than this names nothing, and the Mac's toolbar leaves
  /// it out: the list beside it says which chart is open.
  static const double titleMinWidth = 56;

  /// Around the period under the Mac's toolbar, and between its chip and the
  /// arrows.
  static const EdgeInsets periodPadding = EdgeInsets.only(top: 4, bottom: 8);
  static const double periodGap = 6;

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
      ChartLimits.maxSkipPhrases * ChartLimits.skipPhraseMaxLength +
      (ChartLimits.maxSkipPhrases - 1) * 2;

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
  static const int valueDecimals = ChartLimits.valueDecimals;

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
