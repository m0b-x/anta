/// Whose measures the Report's body is drawn at. The surface says it, never
/// the body by the app it runs in: the guide draws the phone's Report on a Mac
/// too.
enum ReportLayout {
  /// One column, the whole width.
  phone,

  /// Columns of cards, and the smaller figure.
  mac,
}

/// The calendar report's numbers — the caps, thresholds and cache sizes the
/// builder, the service and the page share (`docs/calendar-report-roadmap.md`
/// §4.3, §4.7, D29), and the page's own geometry (§4.8). Plain Dart values
/// only: the builder imports this file and its import closure stays off
/// Flutter, so a padding is two numbers here, never an `EdgeInsets`.
abstract final class ReportMetrics {
  /// Stat tiles per row of the Totals card: two keep a value and its delta
  /// on one line on a phone, and an odd last tile takes the full width.
  static const int tileColumns = 2;

  /// Category groups the Categories card shows before folding the rest into
  /// one "n more categories" row (V): past seven classes a chart's colours
  /// stop telling groups apart, and a card never grows with the data.
  static const int maxCategoryRows = 7;

  /// Dated rows a list shows before a "Show as list" row (V): the overview's
  /// List is the unbounded view, so a report card stays a bounded sliver.
  static const int maxListRows = 200;

  /// Rows an open category group shows before its "n more" row (X): enough
  /// to answer "what was in it" without a fifty-row group pushing the rest
  /// of the page off the screen.
  static const int groupPreviewRows = 4;

  /// Happened occurrences below which the Over time card is not drawn (Q):
  /// three birthdays make no chart, and the groups already tell the story.
  static const int trendMinOccurrences = 4;

  /// Timed happened occurrences the usual time band needs (D29): a median of
  /// one or two starts is an anecdote, not a habit.
  static const int trendMinTimedForBand = 3;

  /// The longest span, in days, whose trend has one column per day (D29): a
  /// month reads day by day, and 31 columns still fit a phone's width.
  static const int trendDayUnitMaxDays = 31;

  /// The longest span, in days, whose trend has one column per week (D29):
  /// 26 weeks still fit; a longer span reads per month.
  static const int trendWeekUnitMaxDays = 182;

  /// Folds the service keeps (D30): a step back and forth and one category
  /// change hit the memo instead of re-scanning. A compared report is two
  /// entries — its own and its second fold's (§6.11) — so eight keep four
  /// reports, as four did before Compare.
  static const int memoFolds = 8;

  /// Breakdowns the service keeps per report (the details record's D10),
  /// dying with the report: a detail's Show and By picks and a part opened
  /// and closed again answer from the memo — a few scopes times the units
  /// one span offers.
  static const int memoBreakdowns = 16;

  /// Description texts whose task count stays cached (D27): a shared text is
  /// parsed once however many days show it, and the cache stays bounded
  /// however many notes the user keeps.
  static const int taskCountCacheSize = 256;

  /// A stat tile's start and end inset (§4.8): the group rows' own, so a
  /// tile's label lines up with the section label above the card.
  static const double tilePaddingHorizontal = 16;

  /// A stat tile's top and bottom inset (§4.8): with the three lines it
  /// makes a 98 dp tile at 1.0, the height the designer measured.
  static const double tilePaddingVertical = 12;

  /// A tile value's figures (§4.8, D): large enough to read at a glance, the
  /// units beside them stay at the label size.
  static const double tileValueSize = 28;

  /// [tileValueSize] under [ReportLayout.mac], where a page is read from a
  /// desk and its rows are smaller too.
  static const double macTileValueSize = 22;

  /// The value line's forced strut: a figure run and a 15 px unit run share
  /// one line box, so "21 of 24" is exactly as tall as "31".
  static const double tileValueLineHeight = 34;

  /// The count template the column rule lays out (§4.8, C): three digits is
  /// the widest a count in one report reaches in practice.
  static const int tileTemplateCount = 888;

  /// The hours template the column rule lays out (§4.8, C), the widest
  /// decimal-hours value a report shows in practice.
  static const double tileTemplateHours = 888.8;

  /// The digit a goal's template figures are written in (S4 D): a goal
  /// row's caption lines come from its state sentences with every figure
  /// written in this digit at the target's width, never from the value, so
  /// a refold that changes the numbers never changes the Goals card's
  /// height.
  static const String goalTemplateDigit = '8';

  /// The streak a goal's templates write ("88 in a row", S4 D): two digits,
  /// the most a weekly streak over the lookback reaches.
  static const int goalTemplateStreak = 88;

  /// The most lines an insight row's detail wraps to (S4 I): a sentence
  /// that says its finding whole at 2.0, while one runaway detail never
  /// takes over the card.
  static const int insightCaptionMaxLines = 4;

  /// The Over time card's start and end inset (§4.8): the Totals tiles'
  /// own, so the two cards' contents line up down the page.
  static const double chartPaddingHorizontal = tilePaddingHorizontal;

  /// The Over time card's top and bottom inset, the tiles' own.
  static const double chartPaddingVertical = tilePaddingVertical;

  /// The widest a chart column grows (§4.3): a week's seven columns stay
  /// columns, never slabs.
  static const double columnMaxWidth = 24;

  /// The surface gap between two columns and between a column's happened
  /// and missed parts (§4.8, the dataviz spacer): the parts read as two
  /// marks, not one two-tone bar.
  static const double columnGap = 2;

  /// The rounding of a column's data end, capped at half its width so a
  /// narrow day column stays a column; the baseline end stays square.
  static const double columnRadius = 4;

  /// The plot's height: the peak column fills it, so a period's shape reads
  /// whatever its numbers are.
  static const double chartPlotHeight = 80;

  /// Between the legend row and the plot's top hairline.
  static const double chartTopGap = 4;

  /// Between the axis labels and the caption under the plot.
  static const double chartCaptionGap = 12;

  /// Between a legend dot and its word.
  static const double legendDotGap = 6;

  /// Between the legend's two items; the wrap's spacing, so German at 2.0
  /// puts Missed on a second line instead of overflowing.
  static const double legendItemSpacing = 16;

  /// The least room between two axis labels: a label closer than this to
  /// the last one drawn is skipped, so labels never touch.
  static const double axisLabelMinGap = 4;

  /// Between the plot's baseline and the axis labels.
  static const double axisGap = 4;

  /// The body's opacity while a refold runs (§4.8, R): the previous render
  /// stays readable and plainly not current, with no skeleton.
  static const double refoldOpacity = 0.6;

  /// How long a refold runs before the body dims (§4.8, R) — Material's
  /// `Durations.short3`: a memo hit or a quick fold lands before it, so the
  /// common refold never flickers.
  static const Duration refoldDimDelay = Duration(milliseconds: 150);

  /// Between the When card's weekday names and its grid (S5 §2.3): the
  /// label column is the widest name plus this, so no name touches a cell.
  static const double whenLabelGap = 8;

  /// The rounding of a When cell: small enough that a 9 dp cell stays a
  /// cell, not a dot.
  static const double whenCellRadius = 2;

  /// A When row's height at most this many times a column's width: a row
  /// grows with the caption line for its label, never into a bar.
  static const double whenRowAspectMax = 2.0;

  /// The When axis's hour steps, smallest first: the first whose labels keep
  /// [axisLabelMinGap] between them is drawn, so 2.0 reads every sixth hour.
  static const List<int> whenHourSteps = [3, 6, 12];

  /// The When ramp's four steps, each a `lerp(rowGroup, primary, t)` (S5
  /// §2.3's table: light 2.18 · 3.03 · 4.29 · 6.12:1, dark 3.46 · 5.05 ·
  /// 7.15 · 9.56:1 against `rowGroup`): a 25/50/75/100 ramp's lightest step
  /// was 1.44:1 in light, a cell no one could see.
  static const List<double> whenRamp = [0.5, 0.67, 0.84, 1.0];

  /// The height of the Over time card's last-year tick (S5 §2.5, K): a line
  /// across the column, thin enough to read as a mark, not a second bar.
  static const double trendLastYearTick = 2;

  /// The `rowGroup` band on each side of the tick, so it stays apart from
  /// the column it crosses (`primary` against the ring is 6.12:1).
  static const double trendLastYearRing = 1;

  /// Records a whole year's Records card shows before "n more" (S6 §2.2):
  /// six rows keep the card under the Totals on one 780 dp screen at 1.0.
  static const int yearRecordRows = 6;

  /// The most caption lines a Records row named by a title or a category —
  /// a trip, a streak, a gap — keeps of its measured caption (S6 §2.2),
  /// with an ellipsis beyond: a long name never grows the row past two.
  static const int yearRecordCaptionLinesCompact = 2;

  /// A Months strip tile's height (S6 §2.3): the When card's cell at 1.0,
  /// so the two heat textures read as one family.
  static const double yearTileHeight = 16;

  /// Above and below the Months card's axis row (S6 §2.3): the month names
  /// sit close to the strips they name, not as a row of their own.
  static const double yearAxisPadding = 6;

  /// The Months axis's month steps, smallest first: the first whose names
  /// keep [axisLabelMinGap] between them is drawn, so 2.0 names every other
  /// month.
  static const List<int> yearAxisSteps = [1, 2, 3];

  /// Between a state glyph and the chevron beside it, and between a tile's
  /// label and its chevron (the details spec §2): the cue reads as part of
  /// the name line, not as a second control.
  static const double cueGap = 4;

  /// The amount, in cents, a detail row's money template is written with
  /// (the details spec §6.3): "8,888.88" is the widest a period's spend
  /// reaches in practice, so a refold never adds a caption line.
  static const int detailTemplateCents = 888888;
}
