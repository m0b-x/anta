# Note charts — bars and buckets (S14b, S14c)

**Amended by `lines.md` (issue #20, 2026-12-24):** the 7-day average over daily bars is the trend of `lines.md` §3; the flat lines over bars lie on ground strips (L82), while the goal and the reference lines keep L66's casing; L72's switch is the trend's row of the setup's Lines group, which says why it is off (L88).

**Amended by `polish.md` (issue #22, 2026-12-24):** no line cuts a bar and nothing is cased (L66 and the strips are gone), a bar's ink, share and corners, a later bar's outline and the cursor on bars are that file's (L58, L59, L63 and L65 amended or replaced; its §14 lists what it replaces). Where this file differs, that file is the present.

The look of a bar chart and of a chart grouped by week or month, for `docs/note-charts-roadmap.md` §14 (CV–DG bind it). It changes nothing `plot.md` specifies for a daily line: that chart is drawn as it is, bit for bit. Judged from real-font renders of a throwaway painter that keeps §4.7's six rules (2026-12-22, 360 dp, light and dark, 1.0 / 1.3 / 2.0). Every number is a `ChartMetrics` constant unless another class is named; new names are in §12. Tolerance ±1 dp where no test pins a value.

Contents: 1 Decisions · 2 Anatomy · 3 Geometry · 4 Inks and contrast · 5 Cursor and readout · 6 Date row · 7 States and scales · 8 Setup and the value sheet · 9 A bucket's name · 10 Semantics · 11 Performance · 12 New `ChartMetrics` · 13 For the design-reviewer · 14 Strings

## 1. Decisions taken by default (owner: confirm or reverse)

L1–L57 are in `plot.md`, `pages.md`, `sheets.md`, `dates.md` and `timeframe.md`.

| | Decision | Why | Not taken |
| --- | --- | --- | --- |
| **L58** | **A bar is full series ink**, measured or not. | Full ink holds 3:1 on `rowGroup` in every slot and both themes (§4). | A tone of the ink: 60 % is 2.64:1 for slot 1 in light, under 2.2:1 for slots 2–4 (`plot.md` L1). |
| **L59** | **A bucket's bars take `barGroupShare` 0.7 of its slot**, side by side with `barInnerGap` 1 between them; a bar is `barMinWidth` 2 to `barMaxWidth` 24 wide, its far corners rounded `barCornerRadius` 2. | 30 % of air keeps buckets apart; 24 dp stops one month of 3M from reading as a block. | Bars filling the slot: neighbours fuse into an area. Square ends. |
| **L60** | **A series keeps its place in the group** whether the others have a value in that bucket or not. | The order is what tells two bars apart without colour (DC); a bar never changes place between buckets. | Recentring the bars that are there. |
| **L61** | **Zero is the baseline**: a `baselineWidth` 1 line in `outlineVariant` in place of zero's gridline; bars stand on it. | On a 1.23:1 gridline the bars read as floating. | Zero as a plain gridline; `outline` (4.33:1 — louder than the bars' own edges). |
| **L62** | **A value below zero hangs from the baseline**, rounded at its far end; the axis spans `[min(0, low), max(0, high)]`. The dense form (L67) keeps per column the value farthest from zero — DD's "highest value" where every value is positive. | A bar's length is its value (DC). | Clamping at zero. |
| **L63** | **A later bar is a dashed outline** (CK's dashes in full ink, no fill, no bottom edge — the baseline closes it); one narrower than `laterBarMinHollow` 5 is one dashed stroke up its centre. | The setup calls this "Dashed"; dashes already say "nothing measured here" (AS, CK); the shape, not the colour, tells it apart. | A ground-filled solid outline (the word would lie); a tinted fill (a translucent bar under 3:1 that still reads as a quantity measured). |
| **L64** | **Bars have no latest mark** (L3 is the line's). | The last solid bar is the latest value; L3's 20 dp halo on a 2–24 dp bar sits beside it, not on it. | The ring and halo on the bar's top. |
| **L65** | **The cursor on bars is a box round the read bucket's bars**, `outline`, the plot's full height (§5). | One `drawRRect`; it holds 3:1 as a state and never crosses the bar it reads. | The hairline through the slot's centre (it splits a single bar); a tinted band (about 1.2:1, under 3:1 for a state). |
| **L66** | **A line over bars wears a casing**: the same path stroked first in `rowGroup`, `lineCasing` 1.5 wider on each side — the goal (dashed casing on the dashes) and the 7-day average. | A line in the ink of the bars under it then reads over them (render C). | The goal under the bars (it shows only in the gaps); the bars toned down under the average (L58). |
| **L67** | **The dense form** (DD), where a bar would be narrower than `barMinWidth`: one series fills each plot column from the baseline to its value; two to four series each draw a 1.5 dp line through their columns' values, split where the series has a gap (L4). | Filled columns keep a bar chart's area; overlapping filled columns would hide every series behind the first. | Stepped tops per series: they broke at every empty column (rendered, rejected). |
| **L68** | **A later value in the dense form** is drawn as CK's later line (dashed, full ink) through its columns, never filled. | Dashes mean after today in every form. | Dashed columns: a dash pattern on 1 dp. |
| **L69** | **A line over weeks or months bridges every empty bucket** between two measured ones (L4's bridge); the cadence median is not used. | An empty month holds no reading: a solid line across it would claim one. | L4 over the buckets' days (a monthly line would join two empty months). |
| **L70** | **A date label stands centred under the slot that holds its day**; a month chart's labels are always months (or years); a week chart of 45 days or less names each week by its first day (§6). | A label under a bar names that bar. | Labels at slot edges. |
| **L71** | **Type and Group by are the first two rows of the setup's options**, above the average they can disable. | Cause above effect, adjacent; the rows under them move once, in the layout, never at runtime. | Last, under After today (CU); a group of their own. |
| **L72** | **Under a bucket the average switch shows off and disabled** (38 %, in place); the draft keeps its own choice, which returns with Day. | DB; a choice the person made is not thrown away by a look. | Clearing the stored choice. |
| **L73** | **A bucket is named by the checks' span formatter** (`CheckLabels.range`): a week "Dec 14 – 20", a month "December 2026"; a Values row takes its row form. | The app's one way of writing a span, in three languages already; `intl` has no interval format. | New skeletons per language for a week. |
| **L74** | **The reading caption's template is a bucket's widest name** (§5). | The caption block keeps one height (L20). | The last bucket's name: a New-Year week is wider. |
| **L75** | **Values over buckets is grouped by year**: a section per year of the bucket's first day, a row per bucket. | A week across two months belongs to no month. | Month sections. |
| **L76** | **A bucket row's tap opens the note of the bucket's last reading** (the lead's to confirm: behaviour, not look). | The newest reading is what the value ends on for Last, and a row needs one note. | No tap. |
| **L77** | **The spoken sentence keeps its words** with the bucket's spoken name for `{date}`: "Latest 1,184 on December 2026." | §14.2: "the sentence is as it is". | A sentence key per bucket ("in December 2026"): three keys × three languages. |

**The lead's readings of three of them** (`docs/note-charts-roadmap.md` §14 DH), which the rest of this spec is read under:

- **L62 is built** since the record's §17 (EA): a value below zero hangs from the baseline, and the dense form keeps per column the value farthest from zero.
- **L76 is BB's rule.** A bucket's row opens the note its value is credited to (`ChartSeriesReading.sources`): the last reading's, but for Highest and Lowest the reading that holds the extreme.
- **L77 is overturned.** The sentence of a bucketed chart takes `chartSpokenLatestBucket` in place of `chartSpokenLatest`: the bucket's spoken name after a comma, with no preposition, so one key serves a week and a month in three languages.

**And four from the kit's reviews** (2026-12-22, one `reviewer` and the `design-reviewer` on `eba963a4`; built in `a6bc7128`):

- **Bars before lines (L59, L67).** Where the share gives a bar under `barMinWidth`, the bars are `barMinWidth` wide and the group outgrows its share while `k × barMinWidth + (k − 1) × barInnerGap ≤ slot − barGroupMinGap`; only past that is the chart dense. Two series over a month with a goal each (slot 7.03) fell to 1.96 and turned into lines: a goal must not change a chart's form.
- **The one-series dense form bridges an empty column (L67).** A column that holds no day takes the lower of its neighbours' heights, and the fill breaks only where the dense lines break (L4): a missing day showed as a hairline or not, by where it landed.
- **Dense lines fade under the average.** With the average on, the measured 1.5 dp lines take `measuredUnderAlpha`, as a line chart's do.
- **A zero value draws nothing** (no sliver, no dash when later), and the cursor still reads its bucket. At rest it looks as an empty bucket does: left so.

## 2. Anatomy

```
┌ SeriesPlot, kind bar ───────────────────────────────┐
│  ─────────────────────────────────────── │   1,500  │  gridline (rowDivider) + label
│        ▆                      ┊┄┊        │          │
│ ─ ▆ ─ ─█─ ─▆─ ─ ─ ─ ▆─ ─ ─ ─ ─┊─┊─ ─ ─ ─ │ ⚑ 1,200  │  goal, cased, over the bars
│ ▆ █ ▆ ▆ █ █ ▆ ▆ ▆ ▆ █ █ ▆      ┊ ┊ ┊┄┊   │   1,000  │  later bars: dashed outlines
│ █ █ █ █ █ █ █ █ █ █ █ █ █      ┊ ┊ ┊ ┊   │          │
│▁█▁█▁█▁█▁█▁█▁█▁█▁█▁█▁█▁█▁█▁▁▁▁▁┊▁┊▁┊▁┊▁▁▁ │       0  │  baseline (outlineVariant)
├──────────────────────────────────────────┴──────────┤
│  2026      Apr      Jul      Oct      2027          │  labels centred under slots
└─────────────────────────────────────────────────────┘
```

The box is `plot.md` §2's: `plotHeight` 200 at every scale, the same insets, the gutter of value labels, the date row under `axisGap` 4. Paint order, bottom to top: gridlines (zero's left out), the baseline; then every series' bars from the last series to the first, each series' later bars after its bars; then every series' lines from the last to the first — goal casing, goal, average casing, average. The cursor is the second layer.

| Element | Token | Value · constant |
| --- | --- | --- |
| Gridline | `rowDivider` | `gridLineWidth` 1, snapped; none at zero |
| Baseline | `outlineVariant` | `baselineWidth` 1, full plot width, snapped; centred on `y(0)` |
| Bar (measured) | series ink, full | one `drawPath` per series of `RRect`s from `y(0)` to `y(v)`; far corners `min(barCornerRadius, width / 2, length)`, the corners on the baseline square |
| Bar (later, *Dashed*) | series ink, full | outline stroked `laterBarStroke` 1.5, inset by half the stroke so its outer edge is the bar's; dash `bridgeDash` 3 / `bridgeDashGap` 4, butt caps, the phase starting at each bar's baseline on the leading side; no fill, no bottom edge; under `laterBarMinHollow` 5 wide one dashed stroke up the bar's centre |
| Bar (later, *Like the rest*) | as measured | CP |
| Goal | series ink; casing `rowGroup` | `goalLineWidth` 1, dash `goalDash` 4 / `goalDashGap` 4, butt; the casing is the same dashed path at `goalLineWidth + 2 × lineCasing` (4) under it; the gutter's flag and value as `plot.md` §2 |
| 7-day average (daily bars only, DB) | series ink; casing `rowGroup` | `averageLineWidth` 2.5, round joins and caps, through the slot centres of the measured days; casing `averageLineWidth + 2 × lineCasing` (5.5) under it; no average after today (CK) |
| Dense, one series | series ink, full | per plot column (one logical pixel) a column from `y(0)` to the value farthest from zero among the days whose slot centre falls in it; adjacent columns merged into one outline per run |
| Dense, two to four series | series ink | `measuredLineWidth` 1.5, round joins and caps, through each column's value (as above) at the column's centre; a new run where `seriesGapSpacing` splits the series (L4); no bridges, no dots |
| Dense, later | series ink | CK's later line (`bridgeWidth`, `bridgeDash` / `bridgeDashGap`, full ink) through the later columns' values |

## 3. Geometry (`SeriesPlotGeometry.bar`, built once per data · range · size · option)

**Slots.** A slot is a bucket's days on x (§14.2 "The kit"). With `n` slots, `slot = (width − plotInsetStart − plotInsetEnd) / n` and slot `i` spans `plotInsetStart + i × slot` to `+ (i + 1) × slot`; its centre is where its bars stand and where a line's mark stands. A day is its own slot on a daily bar chart. The daily line keeps `plot.md` §3's x.

**A bar's width.** With `k` series: `w = min(barMaxWidth, (slot × barGroupShare − (k − 1) × barInnerGap) / k)`. If `w < barMinWidth`, `w` is `barMinWidth` where `k × barMinWidth + (k − 1) × barInnerGap ≤ slot − barGroupMinGap`, and the chart draws the dense form where it is not. `w` is rounded once to whole device pixels and the group, `k × w + (k − 1) × barInnerGap`, is centred on the slot's centre; series `s` stands at `groupLeft + s × (w + barInnerGap)`, its left edge snapped, its right edge `left + w` — so every bar has one width.

**Axis.** `plot.md` §3 with two changes for a bar chart: step 1 takes `vMin = min(0, vMin)` and `vMax = max(0, vMax)`; step 3 pads only a side that is not zero (`lo` stays 0 for values at or above zero, `hi` stays 0 for values at or below). Zero is always a tick. A later value counts in the fit (§13.2); an average does (as on a line). A line over weeks or months fits as a daily line does — never forced to zero.

**Vertices.** Separate bars only exist at `w ≥ barMinWidth` in a slot of at least `barMinWidth + barGroupMinGap`, so a series holds at most `width / 3` bars — about 85 on a 257 dp plot. The dense form holds at most two vertices a column filled, one a column as a line.

**The read bucket.** The finger's x gives the slot `⌊(x − plotInsetStart) / slot⌋`, clamped; the cursor takes the nearest slot that holds a value in any series (a binary search per series over `days`, which hold each bucket's first day) and the notifier holds that bucket's first day (L30). Inside a run of empty slots it jumps at the midpoint, as across a gap.

**A line over weeks or months.** The daily line's builder over slot centres: hero = the measured line (`measuredLineWidth` 1.5; DB leaves no average), a dot where both neighbours are at least `minDotSpacing` 6 away (monthly over a year: dots; weekly over a year, 4.5 dp apart: none), the latest mark (L3), CK's later line and rings, decimation per column (§4.7 rule 2). Its one difference is L69: consecutive measured buckets that are not adjacent slots are split by a gap and joined by a bridge, when the gap is at least `gapMinWidth` 4 wide.

## 4. Inks and contrast

The four slots of `plot.md` §6, unchanged. Measured from the tokens (WCAG ratio on `rowGroup`):

| | Slot 1 | Slot 2 | Slot 3 | Slot 4 | `outlineVariant` | `outline` | `rowDivider` |
| --- | --- | --- | --- | --- | --- | --- | --- |
| Light | 6.12 | 3.22 | 3.63 | 3.23 | 1.62 | 4.33 | 1.23 |
| Dark | 9.56 | 8.01 | 6.34 | 7.70 | 1.74 | 5.14 | 1.33 |

A bar and a later bar's dashes hold 3:1 in every slot and theme. The baseline and the gridlines are decoration. Two bars of one group touch inks of 1.12–1.90:1 (pink ↔ teal 1.12 in light): the 1 dp ground gap, the fixed order (L60) and the legend's order and mark shape in the readout tell them apart, as `plot.md` §6 accepts for the weak pairs. The cursor's box is `outline`: 4.33:1 / 5.14:1.

## 5. The cursor and the readout

The cursor layer (`SeriesCursorPainter`) on a bar chart draws one primitive:

| Element | Token | Value · constant |
| --- | --- | --- |
| Box round the read bucket | `outline` | stroke `cursorLineWidth` 1; from y 0.5 to `plotHeight − 0.5`; x from the group's left − `barCursorPad` 2 to its right + `barCursorPad`, at least `barCursorMinWidth` 8 wide centred on the slot (the dense form, and one series' narrow bar), edges snapped and set half a pixel in; corner `barCursorRadius` 4; never filled |
| On a later bucket | the same box | the bar keeps its dashes (CL's "a later value never looks measured") |

A line over weeks or months keeps `plot.md` §5's hairline and marks, at the slot's centre.

The readout is `plot.md` §5's with a bucket's name where a date stands (§9):

| | One series | Several series |
| --- | --- | --- |
| At rest | `chartLatestOn(name)`: "Latest · Dec 14 – 20", "Latest · December 2026" | `chartLatest` |
| Reading | the name alone (no average under a bucket, DB); on daily bars with the average on, `chartReadingAverage` as today | the name |
| Template (L74) | the resting caption and the widest reading name laid out together, the hidden one under `Visibility(maintainSize: true)` | the same |

The widest reading name: for weeks, the week that crosses into the window's last year ("Dec 28, 2026 – Jan 3, 2027"); for months, the widest of the twelve month names of the window's last year ("September 2026", "septembrie 2026"). The caption keeps those lines with an ellipsis as the guard. The card measured the same rect at rest and while reading in the render; the readout's value clamps at `readoutMaxTextScale` 1.3 (L15).

## 6. The date row

`chartDateLabels` as it is, with `xOf(day)` = the centre of the slot that holds `day` (L70), and its candidates chosen by the bucket:

| Bucket | Window's span | Candidates | Ladder |
| --- | --- | --- | --- |
| Day | any | `plot.md` §3, unchanged | unchanged |
| Week | ≤ `dateLabelDaysSpan` 45 | every slot: the slot that holds a month's 1st is `MMM` (January the year); any other its first day as `d`, the row's first label `MMMd` (it names its month) | all · the month slots and every second slot from the first |
| Week | ≤ `dateLabelMonthsSpan` 800 | the slot that holds each month's 1st: `MMM`, January the year | every month · 2nd · 3rd · 6th from January |
| Month | ≤ 800 | every slot: `MMM`, January the year | the same |
| Week, month | longer | the slot that holds each 1 January: the year | every year · 2nd · 5th · 10th |

Measured at 360 (render, en): fifteen months from Dec 2025 read "2026 Apr Jul Oct 2027" at 1.0 and 1.3, "2026 Jul 2027" at 2.0; fourteen weeks read "Oct Nov Dec" at every scale. A thirteen-month year (1Y widened, Dec 2025 – Dec 2026, slots of 18.5 dp on a 256.7 dp plot) computes to "2026 Mar May Jul Sep Nov" at 1.0, "2026 Apr Jul Oct" at 1.3 and "2026 Jul" at 2.0 — the daily 1Y row's labels, under their bars.

## 7. States and scales

| State | Draws |
| --- | --- |
| Loading, no value yet, no value in range | `plot.md` §4, no baseline |
| One bar · a window of one bucket | one slot: its bar `barMaxWidth` 24 (or the group) centred; three gridlines from zero; the date row names the slot (`MMM`, or the week's `MMMd`) |
| Empty slots between bars | nothing over the baseline; the cursor skips them (§3) |
| Today's bucket (DA) | measured: a solid bar, its later readings counted and not drawn |
| *Not drawn* (CQ) | no later bar |

Bar widths at 360 dp, text scale 1.0, a 39.3 dp gutter (plot 256.7, slots over 240.7); "dense" is the dense form:

| Window | Slots | Slot | 1 series | 2 | 3 | 4 |
| --- | --- | --- | --- | --- | --- | --- |
| Day, 1M | 31 | 7.76 | 5.43 | 2.22 | dense | dense |
| Day, 3M and longer | ≥ 92 | ≤ 2.62 | dense | dense | dense | dense |
| Week, 1M | 5–6 | ≥ 40 | 24 | 13.5 | 8.7 | 6.3 |
| Week, 3M | 14 | 17.2 | 12.0 | 5.5 | 3.35 | 2.26 |
| Week, 6M | 27 | 8.9 | 6.24 | 2.62 | dense | dense |
| Week, 1Y | 53 | 4.54 | 3.18 | dense | dense | dense |
| Month, 6M | 7 | 34.4 | 24 | 11.5 | 7.4 | 5.3 |
| Month, 1Y | 13 | 18.5 | 12.96 | 5.98 | 3.65 | 2.49 |

Measured in the render (its gutters are wider than these, as its labels are): fifteen months, plot 239.6 → slot 14.91, bar 10.43 at 1.0; plot 207.2 → 12.75 / 8.92 at 2.0. Fourteen weeks, two series, plot 256.2 → slot 17.16, bars 5.51 at 1.0; 14.89 / 4.71 at 2.0. A year of days: slot 0.64 → dense. At 412 dp the plot gains 52 dp and the slots grow with it; nothing else changes. The plot is 200 dp at 1.0, 1.3 and 2.0; the gutter grows with its widest label ("1,500", "⚑ 1,200"); the date row thins by its ladder. Light and dark use the same roles.

## 8. Setup and the value sheet

```
┌──────────────────────────────────────────────────┐
│ ▣  Type                                    Bars  │   FormMenuRow   (new)
│ ⁂  Group by                               Month  │   FormMenuRow   (new)
│ ≈  7-day average                            (○)  │   FormSwitchRow, disabled under a bucket
│ ▦  Dates                          …               │
│ ◷  Opens on                                  1Y  │
│ ↻  After today                           Dashed  │
└──────────────────────────────────────────────────┘
```

| Row | Primitive | Values |
| --- | --- | --- |
| Type | `FormMenuRow<ChartKind>(glyph: Icons.insert_chart_outlined_rounded, label: chartKind, value: …, valueTemplates: both words, selected:, menuWidth: FormMetrics.menuWidth, identifier: SemanticsIds.chartSetupKind)` | items `chartKindLine`, `chartKindBars`, ids `chart-setup-kind-line`, `chart-setup-kind-bar`; the glyph names a chart's form, not the value |
| Group by | `FormMenuRow<ChartBucket>(glyph: Icons.workspaces_outlined, label: chartBucket, …, identifier: SemanticsIds.chartSetupBucket)` | items `chartBucketDay`, `chartBucketWeek`, `chartBucketMonth`, ids `chart-setup-bucket-day` / `-week` / `-month`; not a calendar glyph (the sheet keeps one, `sheets.md` §2) and not `view_week_rounded` (the app's "a week") |
| 7-day average | `FormSwitchRow` as it is | under Week or Month: `value: false`, `onChanged: null` — the kit's 38 % in place (L72) |

Both rows follow After today's pattern (`_buildLater`): the value one line wide as its widest word, the menu of `FormMenuItem`s. At 2.0 in de and ro the values wrap under their labels as `FormMenuRow` does. No caption, no helper line.

**The value sheet's fold row** keeps its primitive and glyph; its label follows the chart's bucket: `chartSeveralADay` / `chartSeveralAWeek` / `chartSeveralAMonth` (§14). The sheet is handed the draft's bucket. Its preview stays daily (DF).

## 9. A bucket's name

| Where | Week | Month |
| --- | --- | --- |
| Readout, Values row label | `CheckLabels.range(first, last, today:)` — "Dec 14 – 20" · across months "Nov 30 – Dec 6" · in another year "Dec 7 – 13, 2025" · across New Year "Dec 28, 2026 – Jan 3, 2027" | `range` of the whole month — "December 2026" (`yMMMM`) |
| Values row (under its year) | `range(…, row: true)` — "Dec 14 – 20", across New Year "Dec 28 – Jan 3" | `MMMM` — "December" |
| Values section | `FormSectionLabel(text: y, trailing: chartValuesCount(n))` — "2026 · 52 values" | the same — "2026 · 12 values" |
| Spoken (sentence, row) | `chartWindowSpoken` over the week's days — "from December 14 to December 20", and with its year where the week lies in another one (the surfaces' reviews: a month and a day said theirs) | "December 2026" |

de: "14.–20. Dez.", "30. Nov. – 6. Dez.", "Dezember 2026"; ro: "14–20 dec.", "30 nov. – 6 dec.", "decembrie 2026" — the forms `reportDayRangeSameMonth`, `reportYearSpan` and `calendarCheckSpanOfYear` already write. A row is `FormPickerRow` as `pages.md` §3's day row, one node "{spoken name}, {value}" with the hint `chartOpensNote`. Every row of one list takes one form: where its widest name and its widest value do not share a line, all its rows stack — over weeks in ro at 2.0 the value sat beside "8–14 nov." and under "29 nov. – 5 dec.".

## 10. Semantics

`plot.md` §8 unchanged: the plot is one node, `chart-plot`, labelled by the sentence with the bucket's spoken name (`chartSpokenLatestBucket`, §1's readings); bars, labels and the cursor excluded. New ids: `chart-setup-kind`, `chart-setup-kind-<line|bar>`, `chart-setup-bucket`, `chart-setup-bucket-<day|week|month>`. A year section is a level-2 heading as a month section is.

## 11. Performance, by §4.7's rules

1. The bar builder lays out per series: one `Path` of measured bars, one `Path` of later dashes (laid out once with `PathMetrics` in the builder), the average's and the goal's paths and their casings share their paths (stroked twice), the dense form's one `Path`. `paint` makes at most six draw calls per series and allocates nothing; paints are built with the inks.
2. No `saveLayer`, gradient, blur, shadow, clip or text; the casing is a second stroke of the same path.
3. The cursor draws one `drawRRect` on bars (one line and up to four marks on a line).
4. `shouldRepaint`: geometry by identity, inks by value. The kind is read by the builder only (§14.2).
5. The dense form walks a series once per geometry: one column per logical pixel.

## 12. New `ChartMetrics`

| Name | Value | Holds |
| --- | --- | --- |
| `barGroupShare` | 0.7 | a bucket's bars' share of its slot (L59) |
| `barMaxWidth` | 24 | the widest bar |
| `barMinWidth` | 2 | the narrowest bar; a group that cannot hold them, the dense form (DD, L67) |
| `barGroupMinGap` | 1 | the least ground between two buckets' bars |
| `barInnerGap` | 1 | between two bars of one bucket |
| `barCornerRadius` | 2 | a bar's far corners |
| `laterBarStroke` | 1.5 | a later bar's dashed outline |
| `laterBarMinHollow` | 5 | under it, a later bar is one dashed centre stroke |
| `baselineWidth` | 1 | the zero line (L61) |
| `lineCasing` | 1.5 | the ground each side of a line over bars (L66) |
| `barCursorPad` | 2 | between the bars and the cursor's box |
| `barCursorMinWidth` | 8 | the box's least width |
| `barCursorRadius` | 4 | the box's corner |

## 13. For the design-reviewer

- **Must not change**: a daily line chart — its goldens (`chart_page*`, `series_plot*`), its geometry, its painter's calls, every existing `ChartMetrics` value; the card, the readout's slot, the facts, the chips and the window line; `plotHeight` 200 and the insets at every scale.
- **Re-render** (360 × 780, light and dark, 1.0 / 1.3 / 2.0, en and de, 412 once): monthly bars over fifteen months with two later and a goal; weekly bars of two series with a bucket read; daily bars of a month with the average and a goal; a year of daily bars of one series and of two (dense); a monthly line with an empty month and three later; one bar; the setup with Bars · Month (average disabled) and the value sheet's fold row in de at 2.0.
- **Measure**: the bar width and gap against §3 (±1 device pixel); the box's rect against §5; `y(0)` on the baseline's centre; no tick at zero but its label; the card's rect at rest and reading equal; label counts per §6.

## 14. Strings

| Key (proposed) | en | de | ro |
| --- | --- | --- | --- |
| `chartKind` | Type | Typ | Tip |
| `chartKindLine` · `chartKindBars` | Line · Bars | Linie · Balken | Linie · Bare |
| `chartBucket` | Group by | Gruppieren nach | Grupare după |
| `chartBucketDay` · `chartBucketWeek` · `chartBucketMonth` | Day · Week · Month | Tag · Woche · Monat | Zi · Săptămână · Lună |
| `chartSeveralAWeek` | Several in one week | Mehrere in einer Woche | Mai multe într-o săptămână |
| `chartSeveralAMonth` | Several in one month | Mehrere in einem Monat | Mai multe într-o lună |
| `chartSpokenLatestBucket` | {name}, {range}. Latest {value}, {bucket}. | {name}, {range}. Zuletzt {value}, {bucket}. | {name}, {range}. Ultima valoare {value}, {bucket}. |

Every date is a formatter's (§9); no new date string enters the ARBs.

Mock: real-font renders of the throwaway painter, light and dark at 360 dp, cards A–F in the order of §13's re-render list (`bars_mock.png`, kept outside the repo).
