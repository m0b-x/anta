# Note charts — the polish of the plot

The look of the whole plot family: lines, bars, computed lines, goal and reference lines, grid, labels, key, cursor. For `docs/note-charts-roadmap.md`; §18.5 and §17.4 there hold, but for the goldens. No word, number, stored field, sentence, id or gesture changes. Judged from real-font renders of a throwaway copy of the kit (2026-12-24, 360 dp, light and dark, 1.0 en / 1.3 ro / 2.0 de, density 3 and 2.625). Every number is a `ChartMetrics` constant unless another class is named; dp throughout. Where this file and `plot.md`, `bars.md` or `lines.md` differ, this file is the present (§14 lists where).

Contents: 1 Decisions · 2 Inks and contrast · 3 The values · 4 Bars · 5 The trend · 6 The flat lines, goal and reference lines · 7 The label column · 8 Grid, axis, dates · 9 Paint order · 10 The key · 11 The cursor on bars · 12 States, scales, heights · 13 Semantics and performance · 14 What this replaces · 15 `ChartMetrics` · 16 For the design-reviewer

## 1. Decisions

**The direction: quiet data, one voice for what is said about it. Nothing cuts a bar, and every line is named where it ends.**

"Approved" marks a look the owner said yes to on 2026-12-24. All are the designer's defaults, the owner's to reverse. None needs a new string.

| | Decision | Why | Not taken |
| --- | --- | --- | --- |
| **L90** | **No line cuts a bar.** Lines lie straight on the bars; no strip, no casing. Replaces L66 and L82. | A cut bar reads as two values, or as damage. It is the main cause of the cheap look. | Thinner strips (still cuts); lines behind the bars (a goal hidden by the days that met it). |
| **L91** | **A filled bar is the series ink, softened toward the card only until a line on it holds 3.1:1** (§2). Amends L58. | It is what pays for L90. In light only slot 1 moves visibly; slots 2 and 4 do not move. | Full ink with a white line (invisible off the bar); one fixed opacity (slots 2–4 fall under 3:1 on the card). |
| **L92** | **Lines over bars take the strong ink**: the series ink, 70 % of the way to `onSurface`. On a line chart the flat lines keep L78's computed ink. | One ink that reads on the bar and beside it. | `onSurface` for all (two values' lines cannot be told apart). |
| **L93** | **Solid is what the person set, broken is what the chart worked out.** Goal and reference line: solid. Average: long dash. Median: short dash. Low and high: round dots. Replaces **L81 (approved)** and EI's dash. | Four dash rhythms at 1 dp were noise. A target is firm; a statistic is not. | Dash-dot for the median (reads as a broken average); all solid with names alone (average and median 2 dp apart merge). |
| **L94** | **With one value each flat line says its name and number at its end**: "Average 31.6". Replaces **L83 (approved)**. | Nobody learns a dash pattern; a word at the line needs no key. | Key only (today); numbers only (which is which?); words on the plot (they cover the data). |
| **L95** | **Labels never overlap and none is dropped**: they move apart by the least distance and a thin leader ties a moved one to its line. Replaces EK. | Today the second of two near labels vanishes, though its line is there. | Dropping (EK); two label columns (no room at 360). |
| **L96** | **The key names only what the plot does not**: one value, the trend and the reference lines; several values, every stroke. One `Wrap`. | Three rows of key become one. | No key (the trend's days and a line's name have no other place). |
| **L97** | **The trend is one solid line.** No band, no ground stroke. Replaces **L79 (approved)**. | Everybody knows a smooth line through the data. The band read as a tube, and before the values. | The band; a dashed trend (dashes mean flat statistics and days after today). |
| **L98** | **The trend always lies on top of the values**, under the dots and the end mark. Replaces **L80 (approved)**; ER holds: the values are drawn the same with it on or off. | One rule in place of two thresholds and a dot share. It is thin enough not to hide them. | Always under (lost in a noisy year). |
| **L99** | **Low and high are two dotted lines**, no shaded range. | The words "Low" and "High" stand at them; a tint would lie under every bar. | A range band. |
| **L100** | **A gridline is drawn only where its number is printed.** | A line with no number is one more line to wonder about. | All gridlines. |
| **L101** | **The label column starts at the plot**: left-aligned, 8 after its end. Amends L6. | A label touches its line. Right-aligned, "0" stood 50 dp from its own. | Right-aligned. |
| **L102** | **Dots 6 wide in a ground ring, only where measured days stand 12 apart. The latest value's halo goes.** Amends L2 and L3. | Beads 6 dp apart on a 1.5 line are the "aliased" look. Weeks and months keep their dots; a month of days is a clean line. | No dots (a week's reading is a point); the halo (glow with no meaning). |
| **L103** | **Values are the heaviest stroke: 2.** 1.25 where one value's days stand under 2 apart. | Finished-looking joins, and still a line, not a blot, over a year. | 2 always (a year of noisy days fills in). |
| **L104** | **Text in the label column and the date row stops growing at 1.3.** Amends L15. | At 2.0 German the date row held one date and the plot was 179 wide; now two, and 214. The same numbers stand at full scale in the readout, the facts, the key and the Values list. | Full growth. |
| **L105** | **Bars: corner 4, 72 % of the slot.** Amends L59. | A rounded top reads as a finished end; the gap keeps the bars apart. | Square; wider bars. |
| **L106** | **The read bar turns to the strong ink on a soft full-height tint.** Replaces L65's outlined box. | The bar itself answers "which one". | The pill outline; dimming the other bars (nothing dims under a finger here). |
| **L107** | **Several values keep key and table; no label at their flat lines, no cap on them.** Quieting is by weight: 1 dp trend and flat lines under 2 dp values. | Sixteen labels do not fit; a cap would take away what was switched on. | Showing the lines of the read value only (behaviour, not look). |

Also not taken: gradients or an area wash; smoothing the values' or the trend's polyline (it would draw values nobody wrote); the latest bar in another ink (no contrast left for slots 2–4 in light); widening slots to whole pixels (bar gaps differ by one device pixel at 2.625, not seen at arm's length).

**Amended after the design review (2026-12-24).** The sections below carry the text. L108 to L116 are the designer's defaults, the owner's to reverse; none needs a new string.

| | Decision | Why | Not taken |
| --- | --- | --- | --- |
| **L108** | **A flat line needs 1.5 clear of every line drawn before it, or it gives way** (§6). One number against a solid line and against a broken one. | Up to 4 device pixels at density 3 a dash row hangs on a goal as a torn edge, and two dash rows close into one ragged line; at 5 they are two lines. At 2.625 the step falls between 3 and 4. | 0 (as built); 1 (4 pixels still read as one line with teeth); 2 (hides lines that read well). |
| **L109** | **With several values a line that gives way is not named on the plot**, and its key entry stays. | The key follows the chart's definition, so the card's height never follows the data. The table has the two numbers one under the other, and they are equal or nearly so. | Dropping the entry; one "Average, median" stroke (a new string); drawing both (the torn line again). |
| **L110** | **The trend is the strong ink in both themes, everywhere.** `trendOf` goes. Amends §2 and §5. | In dark the bar ink was the gap bridges' own colour (1.04:1) and read as the values' shadow. | The bar ink (as built); `onSurface` (two values' trends cannot be told apart); quieter bridges (the trend stays a shadow). |
| **L111** | **Over a mass of noisy days the trend lies on a thin edge of the card's ground** (§5). Amends L97's "no ground stroke". Still one solid line, on top. | No one ink holds 3:1 on both the bright values and the dark card; an edge does. It is what makes the line found at once in a noisy year, in both themes. | No edge (1.21:1 in dark); an edge always (it cuts a month's line at each crossing and hides calm values); thinner or fainter values (ER). |
| **L112** | **When not every label fits, the column's text gets smaller until all do** (§7). None is left out. | A line with no number let "High" stand above a higher line. With every label there the order is always the lines'. | Leaving out reference numbers (any line left bare can be passed); no "High" (the lines of one kind would differ). |
| **L113** | **The lowest label ends where the date row begins** (§7). | "0" moved down met the goal that stands on the date row. | Moving the goal's date-row label; hiding "0". |
| **L114** | **With several values the facts say the goal's number**: "−0.5 to goal 92" in place of "To goal −0.5", in the table and in the lines (§7). Existing string `chartToGoalOf`; `chartToGoal` retires. | The number stands at full text scale, as L104 promises, also for a goal out of reach. It is the order and the wording one value already has beside its latest. | A flag label past 1.3 (labels of two heights in one column, a third less plot); accepting a goal that must be worked out. |
| **L115** | **A later bar is hollow: a whole, solid outline with the measured bar's corners** (§4). Replaces L63's dashes. | Hollow means "not yet" on the line chart too, and dashes mean flat statistics (L93). | Rounded dashes (gaps still fall on corners); a pale fill (reads as a weaker measured bar). |
| **L116** | **A later bar that is read fills half-way with the strong ink; the hairline and the dots go** (§11). | One answer for every bar: the bar itself changes. Nothing stands between two bars or on their corners. | Marks moved to each bar's centre (13 wide on a 4 to 10 bar); a full fill (reads as measured); the outline alone (1.21:1 against its neighbours in dark). |

After the code reviews, the lead's:

- A flat line's stroke is held against the lines drawn before it: that series' goal, any reference line, then average, median, low, high. One that gives way keeps its label, and its leader leaves from the line that stands for it: the nearest by value. (First at 0 device pixels; L108 sets the gap.)
- Where every bar under the cursor is shorter than `barReadMinHeight` 3, the hairline and the dot are drawn too.
- The plot is painted on the device's pixel grid (`DevicePixelAligned`). That "aliased" was no pixel fault was half true: at text scale 1.3 and at density 2.625 the plot's own origin was a fraction of a pixel off, and every line smeared over two rows.
- Labels are listed by their lines' values, highest first; values equal but for rounding noise (a relative 1e-9) are a tie, in §7's order. Not taken: a tie by `y` (0.01 first), which under a spike listed a goal of 60 above a median of 85 on the same pixel row. A goal out of reach counts for the column's width, not for the 0.36 share.
- After the second design review: the trend takes its edge only where the days stand more than `trendEdgeSwing` 2 of its edged widths from it (at one width a calm year lost nearly half its values' ink and read as specks); and L114's phrase does not break after the distance, which left behind read as the change of the fact before it.

## 2. Inks and contrast

All in `SeriesPlotInks.of(scheme)`, never in `paint`. The last result is kept in one static field, keyed by the `ColorScheme`.

| Ink | Rule | Used for |
| --- | --- | --- |
| `of(slot)` | the series ink, as today | values, dots, end mark, later values, stroked bars, legend, flag, goal on a line chart |
| `strongOf(slot)` | `Color.lerp(of(slot), onSurface, strongInkShift 0.7)` | the trend, everywhere (L110); over filled bars also flat lines and goal; the read bar |
| `barOf(slot)` | `of(slot)` where `strongOf` holds `barInkContrast` 3.1 on it; else `Color.lerp(rowGroup, of(slot), t)` with the largest `t` that holds it (bisection, 12 steps, keep the low bound) | filled bars, always, with lines or without |
| `computedOf(slot)` | L78's, unchanged | flat lines on a line chart and on stroked bars |
| `reference` | `outline` | reference lines and their key mark on a line chart |
| `referenceOverBars` | `onSurface` | the same on **every** bar chart, dense ones included |
| `leader` | `outline` | leaders |

Contrast. On the card (`rowGroup`: light `#fef7ff`, dark `#211f26`), then on the thing the line crosses:

| | Series ink | Bar | Strong: colour, card / its bar | Computed | Trend (strong) on a line chart: card / the values |
| --- | --- | --- | --- | --- | --- |
| Light 1 | `#6750a4` 6.12 | `#836fb5` 4.08 | `#332b48` 12.65 / 3.10 | `#706291` 5.19 | 12.65 / 2.07 |
| Light 2 | `#d27318` 3.22 | `#d27318` 3.22 | `#53351e` 10.48 / 3.26 | `#a5744b` 3.85 | 10.48 / 3.26 |
| Light 3 | `#d9508f` 3.63 | `#da5391` 3.55 | `#552b41` 11.02 / 3.10 | `#a96287` 4.18 | 11.02 / 3.03 |
| Light 4 | `#1f9a9e` 3.23 | `#1f9a9e` 3.23 | `#1e4146` 10.50 / 3.25 | `#4c878e` 3.87 | 10.50 / 3.25 |
| Dark 1 | `#d0bcff` 9.56 | `#7f739a` 3.74 | `#dfd5f0` 11.59 / 3.10 | `#b2a6cc` 7.12 | 11.59 / 1.21 |
| Dark 2 | `#f5a455` 8.01 | `#9a6b41` 3.52 | `#ebcebd` 10.92 / 3.10 | `#c49a77` 6.37 | 10.92 / 1.36 |
| Dark 3 | `#f07ab7` 6.34 | `#a25880` 3.29 | `#e9c1da` 10.20 / 3.10 | `#c285a8` 5.57 | 10.20 / 1.61 |
| Dark 4 | `#4bc3c6` 7.70 | `#397e82` 3.46 | `#b8d7df` 10.74 / 3.10 | `#6fa9b0` 6.19 | 10.74 / 1.39 |

`onSurface` over the bars: light 3.98 / 5.04 / 4.57 / 5.02, dark 3.36 / 3.57 / 3.82 / 3.63. Text: `onSurface` 16.23 / 12.57, `onSurfaceVariant` 8.88 / 9.56. `outline` 4.33 / 5.14. Gridline (`rowDivider`, 1.23 / 1.33) and baseline (`outlineVariant`, 1.62 / 1.74) carry no meaning alone and stay.

**Under 3:1, accepted**: the trend where it crosses its own values without L111's edge: days that stand apart, and calm values it nearly lies on. On the card, and beside its edge, it holds 10:1 everywhere, and its value is said in the readout.

## 3. The values (line charts, stroked bars)

| Element | Current | Proposed |
| --- | --- | --- |
| Line | `measuredLineWidth` 1.5 | **2**, round joins and caps, series ink |
| Line, one series whose measured days stand under `denseLineSpacing` **2** apart (mean over the window: last vertex x − first, over count − 1) | 1.5 | `denseLineWidth` **1.25** |
| Bridge over a gap | `bridgeWidth` 1.5 | **2**; dash 3/4 and alpha 0.55 stay |
| Dot | `dotDiameter` 4, no ring | **6**, over a ground ring `dotRingWidth` **1.5** (a second `drawRawPoints` on the same list, 9 wide, first); square slots keep square points |
| Dot rule (L2) | `minDotSpacing` 6 | **12**. A value with no neighbour within the gap spacing keeps its dot |
| Latest value | `latestDotRadius` 4, ring 2, halo 10 at 0.18 | **4.5**, ring 2, **no halo** |
| Later value | `laterDotDiameter` 6 | **7**; stroke 1.5 and spacing 8 stay |
| Stroked bars (dense, two to four series) | 1.5 | **2** |

## 4. Bars

| Element | Current | Proposed |
| --- | --- | --- |
| Fill | series ink | `barOf(slot)`, no opacity |
| Group's share of the slot | `barGroupShare` 0.7 | **0.72** |
| Far corners | `barCornerRadius` 2 | **4**, at most half the bar's width; the foot stays square |
| Gap in a group, widths | 1; 2 to 24 | unchanged |
| Later bar, 3 or wider (`laterBarMinHollow` 5 → **3**) | series ink, dashed outline | **solid outline**, series ink, no fill, inside the bar's box: up one side, round the far corners (outer radius as a measured bar's), down the other, open at the baseline, which closes it. Stroke `laterBarStroke` 1.5; under `laterBarThinBelow` **5** wide `laterBarStrokeThin` **1**, through `snapWidth` |
| Later bar under 3 wide | one dashed stroke from the baseline | the same stroke, 1.5, dashes 3/4, counted **from the far end**, so each ends in a whole dash at its value |
| Later values, dense | dashed line | unchanged |
| Dense, one series | filled columns | the same fill in `barOf`; no corners |

## 5. The trend

The path, its points, its runs and its end are `lines.md` §3's. One stroke, round joins, butt caps, drawn after the values, before the dots and the end mark. The ring of a dot or of the end mark cuts it, as it cuts the values. Ink: `strongOf`, everywhere (L110).

| Where | Width | Edge (L111) |
| --- | --- | --- |
| One line; one series of dense bars | `trendLineWidth` 1 → **1.5** | `trendEdge` **1** each side; none over filled bars |
| Several lines, or several stroked series | `trendLineWidthSeveral` **1** (the value's 2 shows on each side) | `trendEdgeSeveral` **0.5** each side |
| Standing bars, one series or several | `trendOverBarsWidth` **2** | none (L90) |

**The edge** is the same path stroked first in `ground`, width + 2 × edge, round joins, butt caps, directly under the line. A series has it when both hold, over its measured days in the window:

1. they stand under `denseLineSpacing` 2 apart, by §3's mean, whatever the number of series; stroked bars where a slot is under 2 wide (a quarter of two values is dense at 2.6 a slot and has none);
2. the mean of `|yOf(value) − yOf(average)|` is more than `trendEdgeSwing` 2 edged strokes: 7 for one series (2 × 3.5), 4 for several (2 × 2).

So it never hides the values it lies on. In the test data: a calm year 4.6 (no edge) and noisy ones 8.9 to 20.4 (one series, edged); two noisy lines 5.3 and 6.6, dense bars of two 13.7 and 22.6 (edged); four calm lines 0.4 to 0.5 (no edge); a month of days 12.7, but 8.4 apart (no edge). One boolean per series, worked out with the geometry.

## 6. The flat lines, goal and reference lines

Each spans the whole plot, through `snapWidth`, `y` snapped so its edges sit on device pixels, as today.

| Line | Current | Proposed |
| --- | --- | --- |
| Goal | 1, dash 4/4, cased over bars | `goalLineWidth` **1.25, solid**, no casing; series ink on a line chart, `strongOf` over filled bars |
| Reference | 1, dash 4/4 | `referenceLineWidth` **1, solid**; `outline`, on a bar chart `onSurface` |
| Average | 1, 12/8 | 1 (`statLineWidth`), `meanDashes` **[10, 4]**, butt, from x = 0 |
| Median | 1, 12/3/2/3 shifted 10 | 1, `medianDashes` **[4, 4]**, butt, from x = 0, no shift |
| Low, high | 1, 2/3 | round dots `extremesDotWidth` **1.5**. `n = round((w − 1.5) / extremesDotPitch 4)`, centres at `0.75 + k × (w − 1.5) / n`, `k` 0 to `n`: a whole dot at each edge |

- Ink of the last three: `computedOf` on a line chart and on stroked bars, `strongOf` over filled bars.
- **Lines too near are drawn once (L108).** A flat line whose stroke has less than `levelClearGap` **1.5** between its edge and that of a line already standing gives way: it is not drawn. Standing, in order: that series' goal, the reference lines, then its average, median, low, high as each is drawn. Gaps are measured between snapped strokes, with 0.001 for rounding. Goals and reference lines always stand, however near each other. Its label stays and its leader leaves from the line that stands for it, the nearest by value; with several values it is not named (L109).
- A level on the baseline is drawn on it. When there is a line at all is `lines.md` §4's rule.

## 7. The label column

**What stands there.** Always: each goal in reach (flag and number, `goalStyle`), each reference line's number (`goalStyle`), zero on a bar chart, the ticks. **With one value also** each flat line drawn: name in caption style (13/18, w400, `onSurfaceVariant`), a space, number in `goalStyle` (w500, `onSurface`), one `Text.rich`. Names: `SeriesPlotWords.average` and `median`, and two new fields `low` and `high`, filled from the existing `chartLow` and `chartHigh`. Average and median are rounded by `chartRoundedAverage` over the window's values, as the facts are; low and high are said as they are.

**Text** follows the scaler up to `readoutMaxTextScale` 1.3 (column and date row, L104). One line, no wrap, no ellipsis: the column is as wide as its widest text.

**When not all fit (L112).** With `n` labels that must stand (goals in reach, flat lines, zero on a bar chart, reference lines in reach) the column's scale is the least of the text's, 1.3 and `(plotHeight + axisGap) / (captionLineHeight × (n − 0.5))`: 1.19 for ten, 1.08 for eleven, 0.99 for twelve, which is the most there can be (one goal, four flat lines, zero, six reference lines). Up to nine nothing changes. The flag, `pitch` and the measured widths take the same scale; the date row, and a goal standing on it, keep theirs. The numbers stand at full scale in the facts and the key.

**The goal at full scale (L114).** With several values each series' facts say `{signed distance} {chartToGoalOf}`: "−0.5 to goal 92", "−0,5 bis Ziel 92", "−0,5 până la ținta 92", in place and style of today's "To goal −0.5". The whole phrase holds together with no-break spaces, the one after the distance included, so a narrow line breaks before it. With no value the distance is the facts' dash.

**Numbers or names.** If the widest text of the column, numbers included, is wider than `levelGutterShare` **0.36** of the card's content width, the flat lines say their names alone; the facts give the numbers. At 360: numbers at 1.0 up to "Average 9,056.1"; at 1.3 and more they fall away for thousands.

**Place.** Left edge at the plot's end + `gutterGap` 8. The flag's box starts `goalGlyphBearing` **2.5** × (glyph size / `goalGlyphSize`) further left, so its pole aligns with the text. Centred on its line's `y`, as today.

**Collisions (L95).** Labels to place, in this order, which also breaks a tie: goals in the chart's order, average, median, low, high, zero (bar charts), then every reference line in reach, in stored order. `pitch` is one caption line, 18 × the column's scale.

1. Sort by the lines' values, highest first; equal but for rounding noise they tie. Give each the target `y − rank × pitch`, and merge neighbours whose targets fall out of order into their mean (pool adjacent violators): the least total squared movement.
2. Clamp each block's result to `0 … plotHeight + axisGap − pitch / 2 − (count − 1) × pitch`; add `rank × pitch` back. So the lowest label's box ends at the date row's top at most (L113).
3. A label moved more than `levelLabelShift` **2** gets a leader: a straight 1 dp line, `leader` ink, round caps, from (plot end, the line's `y`) to (label's left − `levelLeaderInset` **2**, the label's centre). Leaders cannot cross: the order is the lines', and since every line has its label none stands past a bare one.
4. A tick prints only when its `y` is at least one pitch from every placed label.

## 8. Grid, axis, dates

- A gridline (1, `rowDivider`, snapped) is drawn only for a tick that prints. If none is left, the named lines carry the scale. The axis fit, its steps and its span do not change.
- Baseline as today: 1, `outlineVariant`, drawn whether or not "0" had to move.
- Date row: rule, places and gaps as today, text clamped (L104).

## 9. Paint order

| Line chart, stroked bars | Filled bars |
| --- | --- |
| 1 grid, baseline | 1 grid, baseline |
| 2 reference lines (stroked bars: after 4, as today) | 2 bars, then later bars, last series to first |
| 3 flat lines, last series to first: dots, then dashes | 3 flat lines, last series to first: dots, then dashes |
| 4 per series, last to first: goal · bridges · later line and rings · values · trend, on its edge where it has one · dots with rings · end mark | 4 reference lines |
| 5 leaders | 5 per series, last to first: goal · trend |
| 6 the cursor's layer | 6 leaders; then the cursor's layer |

## 10. The key

One `Wrap` under the date row, `referenceKeyGap` 8 above, `referenceKeySpacing` 20 (scaled) between entries, no run spacing. Text at full scale, as today.

- **One value**: Trend (when on, with its days), then the reference lines. Nothing for average, median, low and high.
- **Several values**: Trend, Average, Median, Low and high, each when on; then the reference lines.

The entries come from the chart's definition, so the card's height never follows the data. A reference entry keeps its name, number, order and out-of-reach arrow.

| Mark | Value |
| --- | --- |
| Box | `computedKeyMarkWidth` 32 → **24** by 12, × the scale clamped at 1.3; `legendMarkGap` 6 to the name |
| Trend | solid, `computedKeyStroke` 1.5 → **2**, round caps inset by half the stroke; one value: `strongOf`; several: `onSurfaceVariant`; never the edge |
| Average, median | §6's patterns, 2, butt, `onSurfaceVariant` (they appear only with several values) |
| Low and high | **one** row of 2 dp round dots, 4 apart, first centre at 1 |
| Reference line | solid, `referenceKeyStroke` **1.5**, 24 wide, the ink its line has |

All strokes and patterns × the same factor. **The setup's glyphs** (`ComputedLineSample.glyph`, `primary`, 22 × 22, stroke 1.75) follow: patterns × 22/24, the trend its curve alone with no band and no ground, low and high one dotted row in the middle.

## 11. The cursor on bars

- **Tint**: L65's rect (`barCursorPad` 2, at least `barCursorMinWidth` 8, full height, corner 4), filled with `strongOf` of the first series at `barCursorTint` **0.10**, no outline. Decoration: the bar carries the state.
- **The read bars**, every series' measured bar of that bucket, drawn again in `strongOf` of their slot (3.10 to 3.26 against a bar at rest), same shape.
- Tint and read bars lie over the lines; for the one bucket under the finger the readout says the number.
- **A read later bar** (L116), 3 or wider: its inside filled with `strongOf` of its slot at `laterReadFill` **0.5**, its outline drawn again in `strongOf`. No hairline, no dot. The fill holds 3.05 to 3.28 in light and 4.09 to 4.47 in dark on the card.
- **The hairline and the dots** come with the tint only where no bar shows the state: the dense forms, later bars under 3 wide, and where every bar of the bucket, measured or later, is shorter than `barReadMinHeight` 3. The hairline stands at the slot's centre; each dot (hollow for a later value) at **its own bar's** centre, in the dense forms at the slot's.
- On line charts the cursor is unchanged: 1 dp `outline` hairline, dot 4.5 in a ring of 2.

## 12. States, scales, heights

| State | What differs |
| --- | --- |
| Nothing on | no computed line, no key, today's height; the new strokes, dots, bars and label column |
| Loading, failed, a message | as today; the key's entries shown |
| One value in the window | its dot as the end mark; no flat line, no label for one |
| Later values | hollow: rings (§3), outlined bars (§4); no trend, no level from them |
| Bars below zero | hang from the baseline, corners at the far end; "0" joins the labels that move apart |
| Levels equal or too near | one line, the first of L108's order; every label, with leaders to it |
| More than nine labels | the column's text smaller (§7), all of them shown |

| Card at 360, dp | Today | Proposed | Plot width |
| --- | --- | --- | --- |
| Daily line or bars, nothing on | 381 | **381** | 262 / 247 |
| One value, everything on, goal and reference, 1.0 | 491 | **455** | 209 line, 191 bars |
| The same, ro 1.3 | 600 | 531 line, 554 bars | 183 line, 214 bars |
| The same, de 2.0 | 871 | 751 | 193 line, 214 bars |
| Weekly bars, flat lines, goal | 473 | 429 | 209 |
| A year, everything on, line or dense bars | 473 | 455 | 209 / 217 |
| Two values, everything on, line or bars | 521 | 521 | 249 / 257 |
| Bars below zero, flat lines, goal and reference | 491 | 455 | 202 |

The plot is 200 high in every state and at every scale. Strokes and dashes do not grow with text.

## 13. Semantics and performance

**Semantics**: unchanged. The plot stays one node with today's sentence; labels, leaders, key and marks stay excluded.

**Where each piece is built** (roadmap §4.7):

1. `SeriesPlotGeometry.build` takes one more option, `labelPitch`, part of its cache key (a new text scale, or a number of labels that changes the column's, lays out again; nothing else does). It returns, laid out once: `labels`, a list of role (goal, level, zero, reference, tick), index, line `y` and placed `y`; one `Path` of leaders or null; the grid path, of printed ticks alone.
2. Per series: one `Path` of dashes (average and median), one `Float32List` of extremes' dots for `drawRawPoints`, one trend `Path`; for standing bars the `RRect` of each measured bar and the outline `Path` of each later one, beside its index, ascending; whether the trend has its edge.
3. The widget turns `labels` into `Text` widgets; no text reaches a painter. Its measuring stays one `TextPainter` layout per distinct text.
4. The plot painter draws the leaders. It does not clip, and they lie in the 8 dp after its size.
5. The cursor painter prebuilds its paints in its constructor, finds the bar by binary search and calls `drawRRect`; for a read later bar two `drawPath` calls on its laid-out outline. It creates one `RRect`, the tint's, each time the read bucket changes and nothing else, and repaints alone.
6. Fewer draw calls than today: strips, casings, bands and halo go; one ring call, one dots call and at most one edge call per series come. No clip, gradient, blur or `saveLayer`.

The kit still imports nothing of notes and nothing of `SavedChart` beyond what it does today.

## 14. What this replaces

- `lines.md`: **L79, L80, L81, L83** (approved on 2026-12-24) and L82; of L78, the ink over filled bars. The amendments headed "after S18b's review" and, in "after the design review", all but the median's caption. §3 from "The path" keeps its points, runs and end; its band, ground, line and lift go. §4's patterns and strips, §5, §6. The numbers of §10's heights.
- `bars.md`: L63, L65, L66; L58 and L59 amended; the cursor and the casings wherever they are described.
- The facts' words of several values, "To goal …" in `lines.md` §7 and `plot.md`: L114. The number and its sign stay L10's.
- `plot.md`: L2, L3, L6 and L15 amended as said in §1.
- The record: EI's "dash and weight" (the neutral ink stays), EJ's "names not on the lines" (kept for reference lines, changed for flat ones) and EK's rule.
- **Untouched**: L84, L85, L86's mechanism, L87 to L89, ER, L4, L5, L7 to L14, L16, L60 to L62, L64, L67 to L77, the captions and all of `lines.md` §7 to §9 and §15.

## 15. `ChartMetrics`

| New | Value | | Changed | From → to |
| --- | --- | --- | --- | --- |
| `denseLineWidth` · `denseLineSpacing` | 1.25 · 2 | | `measuredLineWidth` · `bridgeWidth` | 1.5 → 2 |
| `dotRingWidth` | 1.5 | | `dotDiameter` · `minDotSpacing` | 4 → 6 · 6 → 12 |
| `strongInkShift` · `barInkContrast` | 0.7 · 3.1 | | `latestDotRadius` · `laterDotDiameter` | 4 → 4.5 · 6 → 7 |
| `trendLineWidthSeveral` · `trendOverBarsWidth` | 1 · 2 | | `trendLineWidth` | 1 → 1.5 |
| `referenceLineWidth` · `referenceKeyStroke` | 1 · 1.5 | | `goalLineWidth` | 1 → 1.25 |
| `extremesDotWidth` · `extremesDotPitch` | 1.5 · 4 | | `meanDashes` · `medianDashes` | [10, 4] · [4, 4] |
| `levelLabelShift` · `levelLeaderInset` · `levelLeaderWidth` | 2 · 2 · 1 | | `barGroupShare` · `barCornerRadius` | 0.7 → 0.72 · 2 → 4 |
| `levelGutterShare` · `goalGlyphBearing` | 0.36 · 2.5 | | `computedKeyMarkWidth` · `computedKeyStroke` | 32 → 24 · 1.5 → 2 |
| `barCursorTint` · `barReadMinHeight` | 0.10 · 3 | | `laterBarMinHollow` | 5 → 3 |
| `levelClearGap` | 1.5 | | | |
| `trendEdge` · `trendEdgeSeveral` · `trendEdgeSwing` | 1 · 0.5 · 2 | | | |
| `laterBarThinBelow` · `laterBarStrokeThin` | 5 · 1 | | | |
| `laterReadFill` | 0.5 | | | |

**Retired**: `trendBandWidth`, `trendBandAlpha`, `trendLineCasing`, `trendLiftSwing`, `trendLiftSwingAlone`, `trendLiftDotShare`, `statStripCasing`, `statStripMergeGap`, `medianDashShift`, `extremesDashes`, `extremesMarkGap`, `lineCasing`, `goalDash`, `goalDashGap` (bridges and later values dash with `bridgeDash`, which stays), `latestHaloRadius`, `latestHaloAlpha`, `referenceKeyDashHeight`, `setupSampleOffset`. With them the strip geometry (`levelStrips`, `stripReferencePath`, `stripGoals`, `_stripsOf`), the `lifted` and `banded` flags and `ComputedLineSample`'s band ink, also at its call in `chart_setup_sheet.dart`.

Tests that pin the old look and move with it: `series_plot_test`, `series_plot_geometry_test`, `chart_setup_sheet_test`, and the goldens of the chart page, the plot and the setup. Pin anew: `strongOf` on `barOf` ≥ 3.1 and `barOf` on the card ≥ 3 for the four slots in both themes; no two placed labels nearer than a pitch, none above 0 or with its box past `plotHeight + axisGap`; with twelve lines at 1.3 and at 2.0 every label present and in the lines' order; no flat line drawn under 1.5 clear of another; the edge on a noisy year and on none of four calm lines or a month of days; a later bar's outline inside its box; gridlines equal printed ticks; the cursor's repaint leaves the plot painter alone.

## 16. For the design-reviewer

**Re-render**, 360 wide, light and dark, 1.0 en; the two starred also 1.3 ro and 2.0 de, and at density 2.625: a month of days as a line, nothing on · the same, everything on, goal and reference* · a month of daily bars, nothing on · everything on, goal and reference* · the same reading a day · weekly bars with flat lines and a goal, average and median about 3 dp apart · two values as lines, and as weekly bars, everything on · monthly bars below zero · a year of noisy days as a line and as dense bars · twelve months as a line with a gap and later values · four values over a year. **After the amendments, first**: daily bars with a goal of 10,000 and a median of 9,873.5, also at density 2.625 · weekly bars, goal 30 · the dark noisy year with trips, of one value and of two · dense bars of two with the trend · four calm values · monthly bars of one and of two values with three months to come, at rest and with one of them read · a month of daily bars with a week to come · six reference lines with everything on, at 1.3 and 2.0 · bars with a low near zero and a goal out of reach below · two values with goals at de and ro 2.0, for the facts' line. **Not in the designer's renders**: the setup's glyphs; the last two of that list; the cursor on dense bars and on later bars under 3 wide.

**Look for**: no bar broken by anything; each line's name found without the key; the values read first; the trend found within a second in the noisy year, both themes; no goal or average that looks torn; later bars as finished as the others; no label past a line that has none; no beads on a month of days; leaders that point at the right line.

| Measure | Tolerance |
| --- | --- |
| Heights of §12; "nothing on" equal to today's | ±1 |
| The plot 200 high | 0 |
| A line's `y` against `yOf` its value | ±1 device pixel |
| Neighbouring labels at least one pitch apart; first column edge at plot end + 8 | ±0.5 |
| Stroke widths, dash and dot patterns | exact, before `snapWidth` |
| Inks against §2 | ±2 per channel; the ratios ±0.05 |
| Tint | ±0.02 alpha |

**On a phone only**: the 1.5 dp dots and the 1 dp dashes in daylight; the 1 dp outline of a later daily bar.
