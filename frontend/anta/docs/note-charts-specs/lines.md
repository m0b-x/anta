# Note charts — the computed lines (S18b, S18c)

The look of the trend, average, median and low/high lines, for `docs/note-charts-roadmap.md` §18 (EP–FC bind it). A chart with none of them on is drawn, laid out and spoken as today, bit for bit. Judged from real-font renders of a throwaway copy of the kit that keeps §4.7's rules (2026-12-24, 360 dp, light and dark, 1.0 en / 1.3 ro / 2.0 de). Every number is a `ChartMetrics` constant unless another class is named; dp throughout.

**Amended by `polish.md` (issue #22, 2026-12-24):** the trend's form and place, every line's stroke and pattern, how a line lies over bars, the key and the heights are that file's (L79 to L83 replaced, the ink of L78 over filled bars with them; its §14 lists what it replaces and what stays: L84 to L89, §7 to §9 and §15 here). Where this file differs, that file is the present.

Contents: 1 Decisions · 2 Inks and contrast · 3 The trend · 4 The flat lines · 5 Paint order · 6 The key · 7 The Values band · 8 The readout · 9 The setup's Lines group · 10 States and scales · 11 Semantics · 12 Performance · 13 New and retired `ChartMetrics` · 14 For the design-reviewer · 15 Strings

## 1. Decisions

L1–L77 are in the sibling specs (`bars.md` uses up to L77). The owner said yes to L79, L80, L81, L83, L84 and L85 on 2026-12-24, from the renders; the rest are the designer's defaults, his to reverse.

| | Decision | Why | Not taken |
| --- | --- | --- | --- |
| **L78** | **What the person wrote is full series ink; what the chart worked out is the computed ink**, halfway from the series ink to `outline` (§2). | One rule tells the two apart in every slot and theme, and it holds 3:1. | Full ink for all (sixteen flat lines outshout the values); an alpha of the ink (under 3:1 in light, `plot.md` L1). |
| **L79** | **The trend is a soft band with a thin line in its middle**: 6 wide at 30 % of the ink, a 1 dp computed-ink line. No dots, no end mark. | A shape no other line has: it cannot be read as a second value, also where two lines share a hue. | A muted solid line (gone in a dense year, heavier than the values in a month); a 2 dp line over the values (cuts the person's numbers); the band alone (1.4–1.6:1 in light). |
| **L80** | **The trend lies under the values; only its thin line rises above them where the values are a dense mass that swings wider than the band** (§3). | ER in a calm chart. In a noisy year the values bury the trend, just where it is wanted most. | Always under (nothing to see in a noisy year); always over (in a calm year with four values it hid the values' own lines). |
| **L81** | **A stroke per kind**: average long dashes, median dash-dot, low and high fine dots; 1 dp, computed ink, across the whole plot. Low and high share one. | Told apart by shape from each other, from 4/4 dashes (goal, reference lines) and from solid gridlines. | 1.5 dp or full ink (too loud at four values); a colour per kind (colour already names the value). |
| **L82** | **Over bars the flat lines lie on solid strips of ground**, not dashed casings. | A dashed casing left bites in the bars that read as data. | The goal's dashed casing (kept for the goal and the reference lines). |
| **L83** | **A key under the date row names each stroke; its number stands in the Values band under the same word.** No label on the plot. | One place for the name and one for the number, both sized by the chart's definition. | Labels in the axis column (up to 16 numbers in 56 dp); numbers in the key (the data would size it); marks beside the facts (the words no longer fit, and the trend has no fact). |
| **L84** | **A Median fact appears only when the median line is on.** One value: a fifth cell, three cells in the first row. Several: under the average, in its column. | With it off the facts are today's; a fifth column does not fit 360 dp. | Always showing it (§18.7 defers it); a fifth column. |
| **L85** | **The words are "Trend", "Average", "Median", "Low and high"**, the same in the setup, the key, the facts and the readout. | The section is already called "Lines"; "Durchschnittslinie" breaks mid-word at 2.0. | "Trend line", "Average line" (the record's §18.3 wording). |
| **L86** | **Each switch row shows its own stroke as its glyph**, through one new `FormSwitchRow` parameter, `leading`. | The setup teaches the key before the chart is seen. | Material icons (`ssid_chart_rounded` and others show none of these strokes). |
| **L87** | **The days are a stepper row with a typeable field**, always present, at 38 % where the trend's switch is off or disabled. | An existing primitive: typing for any number, buttons for one more day. | A menu of presets (EQ: any number of days); a field with no buttons. |
| **L88** | **Under a bucket the trend's caption says why it is off**: "Only when grouped by day". | Today it dims with no reason. Group by now sits below it, so the row itself must say it (this ends L71's "cause above effect" for the trend). | A snackbar on tap; hiding the row. |
| **L89** | **With several values the readout does not say the trend** under the cursor, as today. | Four more numbers do not fit the slot. | A second line per value (it would change the readout's height). |

Amended after S18b's review (2026-12-24, the lead; §3 and §4 carry the text):

- **L80**: a series is dense when at most a quarter of its measured days draw a dot, not when none does. One weigh-in inside a trip turned the lift off for a whole noisy year, and a custom window of 45 to 70 days flipped between buried and lifted on the same log.
- **L82**: strips nearer than a strip's own height are one strip (two lines 5 dp apart left a sliver of bar that read as a third dashed line); a level on the baseline has no strip (a low of 0 erased the zero line and the foot of every bar); a strip's edges sit on device pixels.

Amended after S18c's and S18d's (the same day, the lead; §8, §9 and §11 carry the text):

- **The trend's words go only where its line reaches.** After a trip and one weigh-in the sentence and the caption called that lone value a trend, where the line had ended before the trip. A day is on the trend when a measured neighbour stands within the series' gap spacing (L4, by days: the plot's joining of a gap under 4 dp is not modelled, so in a window of years with a handful of values the sentence can stay silent about a short run).
- **The days' field, left empty, returns to the number it held when it took focus.** As first built it returned the last number that had applied, and clearing 30 passes through 3.
- **The low and high caption is "Flat lines at the low and high"**: the facts' own two words, and one line at 1.0; "the lowest and highest" wrapped.

Amended after the design review (the same day, the lead; §3, §4, §5 and §9 carry the text):

- **L79**: the thin line lies on its ground stroke in every state, not only lifted or over bars. On the band alone it stood at 2.78 to 2.89:1 in light for slots 2 to 4, and the key and the setup's sample already drew the ground.
- **L80**: where the plot draws one value the line rises at a swing of 2.5, not 6. A calm year of daily weights measured 3.2 and its values hid 62 % of the line, in the chart this was asked for. With several values 6 stays, because a lifted line's ground cuts the neighbours' lines too; and there a lifted series draws no band (two noisy values with a band each were a tangle).
- **The dense one-series bars** draw the trend as its line on its ground alone. With the band and the 9 dp casing it hid most bar tops and 70 % of the flat lines, and read before the values.
- **L81**: the median's pattern starts half a period after the average's. Starting together, the two long dashes lay above each other: one double line at 2 dp apart, one thick line at 1.
- **L82**: a strip is 3 high, 1 each side of the line, and the low and the high have none: a strip cut the lowest and the highest bar off their own lines and split a dense mass into two blocks. A goal or a reference line that comes within the merge gap of a strip lies on it with no dashed casing: painted after the flat lines, a goal's casing left 52 % of a median 2 dp away.
- **The median's caption is "Flat line at the middle value"** (de "Gerade Linie beim mittleren Wert"): "half above, half below" did not say half of what.

## 2. Inks and contrast

`computedInk(slot) = Color.lerp(inks.of(slot), scheme.outline, ChartMetrics.computedInkShift)`, one rule for both themes, held in `SeriesPlotInks` (built with the inks, never in `paint`). Contrast on `rowGroup`:

| | Slot 1 | Slot 2 | Slot 3 | Slot 4 |
| --- | --- | --- | --- | --- |
| Light: series ink | 6.12 | 3.22 | 3.63 | 3.23 |
| Light: computed ink | `#706291` 5.19 | `#a5744b` 3.85 | `#a96287` 4.18 | `#4c878e` 3.87 |
| Dark: series ink | 9.56 | 8.01 | 6.34 | 7.70 |
| Dark: computed ink | `#b2a6cc` 7.12 | `#c49a77` 6.37 | `#c285a8` 5.57 | `#6fa9b0` 6.19 |

The trend's band is `inks.of(slot)` at `trendBandAlpha` 0.3 (1.39–1.56 light, 1.72–2.08 dark): it carries the look, the thin line carries the 3:1, on its ground stroke (§3) so that `rowGroup` is the colour beside it.

## 3. The trend

**The values** are drawn exactly as with the average off today, on a line chart and in every bar form: `measuredLineWidth` 1.5, full ink, L2's dots, L3's end mark, L4's gaps and bridges. Nothing thins or fades: `averageLineWidth`, `measuredUnderWidth` and `measuredUnderAlpha` go, also from the dense stroked bars.

**The path** is the one `_averageOf` (`series_plot_bars.dart`) lays out today; line charts take it too.

| | Value |
| --- | --- |
| Points | `ChartSeriesData.average` at each measured day in the plotted window; a non-finite one is left out |
| Runs | split where the values' line has a gap (L4); **no bridge** across it; a run needs two days |
| End | the last measured day; nothing on a later day (CK, CL) |
| Joins, caps | round, butt |
| Band | stroke `trendBandWidth` 6, series ink at `trendBandAlpha` 0.3 |
| Ground | stroke `trendLineWidth + 2 × trendLineCasing` = 3, `rowGroup`, over the same path, directly under the line in every state |
| Line | stroke `trendLineWidth` 1, computed ink |

**Where the line goes (L80).** The band is always under the values. The line, on its ground stroke, lies on the band and under the values, unless the series is **lifted**; then the ground stroke and the line are painted after the values, and where the plot draws several series a lifted one has no band. A series is lifted when both hold:

1. at most `trendLiftDotShare` 0.25 of the window's measured days draw a dot — L2's rule on a line chart; the dense stroked form (L67, two to four series) draws none;
2. the mean over the window's measured days of `|yOf(value) − yOf(average)|` is more than `trendLiftSwing` 6 (the band's own width), or more than `trendLiftSwingAlone` 2.5 where the plot draws one series.

In the test data a calm year measured 0.4–0.5 (four body measures) and 3.2 (weight; 4.6 with no goal on the axis, so alone it lifts either way), a noisy one 8.4–21.5. The geometry works it out once per series, one boolean, over the window's measured days only (none after today); it moves nothing and changes no size. A lifted line passes under the series' dots and its end mark: both are drawn after it.

**Over filled bars** (`SeriesPlotBars` not stroked, the dense one-series form included): above the bars, a ground stroke of `trendBandWidth + 2 × lineCasing` = 9, then the band, then the line's 3 dp ground stroke, then the line. No swing rule there. The dense one-series form (`bars.md` L67) takes the line's ground stroke and the line alone: no band, no 9 dp stroke.

**The cursor's mark** stands on the value, never on the trend.

## 4. The flat lines

One level line across the plot's full width per kind that is on and per series, at that series' figure of the window (`ChartRangeFacts.average`, `.median`, `.low`, `.high`, unrounded). None for a series with fewer than two measured values in the window (EW), while loading, or after a failed read.

| Kind | Pattern, on/off | Constant |
| --- | --- | --- |
| Average | 12, 8 | `meanDashes` |
| Median | 12, 3, 2, 3 | `medianDashes` |
| Low, and high | 2, 3 | `extremesDashes` |

- Stroke `statLineWidth` 1 through `snapWidth`, computed ink, butt caps, `y` snapped so the stroke's edges sit on device pixels. The average's and the extremes' phase starts at x = 0; the median's starts `medianDashShift` 10 later, half the 20 dp period it shares with the average, so one's long dash lies beside the other's gap. Where a series' average and median fall on the same pixel row the median starts at 0 with the average.
- **On a line chart and in the dense stroked form**: under every series' marks, no casing.
- **Over filled bars**: above the bars. First a solid ground strip, `statLineWidth + 2 × statStripCasing` = 3 high and the full width, under **every** average and median line of every series; then all the lines. The low and the high have no strip: each touches its own bar, and where another bar crosses one its dots show between the bars. Strips before lines, so no strip cuts a neighbour. A strip's top and bottom are snapped to device pixels. Two strips with less than `statStripMergeGap` 4 between them are one strip from the upper's top to the lower's bottom. A level whose strip would touch the baseline has none: its line lies on the zero line. A goal or a reference line whose cased band (its stroke and `lineCasing` each side) has less than `statStripMergeGap` between it and a strip joins that strip: the strip grows to hold the band, and the line is drawn with no casing of its own, after every strip. A grown strip stops at the zero line's stroke, and a goal or a reference line on the zero line's own row joins nothing.
- Two kinds at the same `y` are both drawn. If the average and the median coincide the median's pattern covers the gaps; the facts give both numbers.
- No tick, label or room in the axis column; the axis fit does not change (§18.3).

Told apart: the goal is 4/4 in full ink with its flag and number; a reference line 4/4 in `outline` with its number; a gridline solid `outlineVariant`; CK's later values are dashed but follow the data.

## 5. Paint order

| Line chart, dense stroked form | Filled bars |
| --- | --- |
| 1 grid, baseline | 1 grid, baseline |
| 2 reference lines | 2 bars, last series to first |
| 3 flat lines, last series to first | 3 reference lines, cased; one that joins a strip waits for step 4 |
| 4 per series, last to first: band (none for a lifted series among several) · trend line on its ground if not lifted · values, bridges, later values · trend line on its ground if lifted · dots, end mark | 4 flat lines: all strips, then the reference lines that joined one, then all lines, last series to first |
| 5 goals, as today | 5 per series, last to first: goal, cased unless it joined a strip · trend, cased (the line on its ground alone in the dense one-series form) |
| 6 cursor's layer | 6 cursor's layer |

The dense stroked form keeps today's cased reference lines after its marks (`referencesOverMarks`); only the flat lines go before the marks there.

## 6. The key

Between the date row and today's reference key, inside `SeriesPlot`: a `Wrap` of its own, present when a computed line is on. The reference key is untouched and follows directly under it (no extra gap); with both, `referenceKeyGap` 8 is above the first only.

**Entries**, in this order, each only when its line is on: Trend (`chartKeyTrend`, with the days; none on a week or month chart) · Average · Median · Low and high. Names only. They come from the chart's definition: shown while loading, under a message, and where the window holds too few values for a line.

| Element | Value |
| --- | --- |
| Gap above | `referenceKeyGap` 8 |
| Between entries | `referenceKeySpacing` 20 through the text scaler; no run spacing |
| Entry | `Row`, `MainAxisSize.min`, at most the plot's width; mark, `legendMarkGap` 6, name |
| Name | `FormMetrics.captionSize` 13 / `captionLineHeight` 18, w400, `onSurfaceVariant`, one line, ellipsis |
| Mark's box | `computedKeyMarkWidth` 32 wide, 12 high, × the text scale clamped at `readoutMaxTextScale` 1.3 |
| Mark's stroke | `computedKeyStroke` 1.5 × the same factor, in §4's pattern × the same factor, from the start edge |
| Low and high | two dotted rows, `extremesMarkGap` 6 apart (× factor), centred |
| Trend | level: band 6, ground stroke `computedKeyStroke + 2`, line `computedKeyStroke` (all × factor) |
| Ink, one value | computed ink of its slot; band its series ink at 0.3 |
| Ink, several values | `onSurfaceVariant`; band the same at 0.3 (a stroke names a kind, the colour names the value) |

Height at 360: en 1.0, all four lines 36 (two rows); ro 1.3 69 (three); de 2.0 144 (four rows). It depends on the words, the width and the text scale only. The mark is a `CustomPaint` shared with the setup (§9): one widget, `ComputedLineSample`, in `lib/widgets/charts/`.

## 7. The Values band

**Median off: today's facts, untouched.** On:

**One value (`_SingleFacts`).** Five cells: Change · Low · High / Average · Median. Cell styles are today's (label 13/18 `onSurfaceVariant`, number `factValueSize` 17/22 w500 tabular), `factGap` 8 between cells and between rows, the sixth place empty. Three to a row, unless a **label**, or the template number "−888.8" (`factMedianTemplate`), is wider than a third of the row; then two to a row (Change, Low / High, Average / Median). The numbers of the data are not measured here: a wider one shrinks to its cell (`FittedBox`, `scaleDown`, start). At 360: 108 high at 1.0, 132 at 1.3, 276 at de 2.0, for any data.

**Several values, the table (`_FactTable`).** Four columns, as today. "Median" is a second header line under "Average", end-aligned, header style. Each median stands under its average, on the line "To goal …" uses (`start` as today, 2 above), end-aligned, 13/18 `onSurfaceVariant` w400 tabular; the line exists in every row when the median is on. The Average column is as wide as the widest of its header, averages, "Median" and medians.

**Several values, the lines (`_FactLines`).** "Median {value}" follows "Average {value}" in the run, joined the same way. The rule that picks table or lines stays today's.

**The number**: rounded with `chartRoundedAverage`, as the average (EX). It shows for one value too; an empty window shows what Average shows.

## 8. The readout

The figure, its place and its size are today's. With the trend on and one value, the caption under the cursor is "{date} · trend {value}" (`chartReadingTrend`); a day the trend's line does not reach — a later day, or one with no measured neighbour within the gap spacing — only the date. The hidden template keeps its form with the new words and `readoutTemplateMean`, so the slot is one height. One line at de 2.0. At rest the caption is today's; the trend's name at rest is the key's. Several values: nothing is added (L89).

## 9. The setup's Lines group

Between Values and Reference lines: `FormSectionLabel` "Lines", one `FormRowGroup`, five rows, always all five.

| Row | Primitive | Values |
| --- | --- | --- |
| Trend | `FormSwitchRow` | caption "Smooths the ups and downs"; `subtitleTemplates` holds the caption and the reason, so the height never changes. Under Week or Month: `value: false`, `onChanged: null`, caption = the reason; the draft keeps its choice (L72) |
| Days smoothed | `FormStepperRow` | `controller`, `focusNode`, `maxDigits` 3, `widestValue` "365", `enabled: byDay && trend`; −/+ step 1, null at 2 and 365 |
| Average | `FormSwitchRow` | caption "Flat line at the average" |
| Median | `FormSwitchRow` | caption "Flat line at the middle value" |
| Low and high | `FormSwitchRow` | caption "Flat lines at the low and high" (the lead's words: "extremes" is the statistic's name) |

**The days' field.** Digits only. A number in 2–365 applies as it is typed. Leaving the field (blur, Done, a tap on a switch, −/+): empty returns to the number the field held when it took focus; under 2 becomes 2; over 365 becomes 365. The draft reads the bounded number at every moment, so Save never stores a wrong one and an unfinished field never blocks it; −/+ step from the bounded number. No error text. Off or disabled, the row keeps its number at the kit's 38 %. The form scrolls the focused field clear of the keyboard (`CheckKeyboardReveal`, as the value sheet does).

**The glyph (L86).** `FormSwitchRow` gains `leading` (`Widget?`), used in place of `glyph` in the same 22 dp slot (`RowMetrics` as `glyph`), dimmed with it when disabled, excluded from semantics; at most one of the two (assert). It is a 22 × 22 `ComputedLineSample` in `primary`: stroke `setupSampleStroke` 1.75; patterns × 22/32; low and high at ±`setupSampleOffset` 5 from the centre; the trend a rising curve from `(0, cy + 4)` to `(22, cy − 4)` (`cubicTo(.35w, cy + 4, .45w, cy − 4, w, cy − 4)`), its band 6 at 0.3, its ground stroke 3.75. It does not grow with text, as `glyph` does not. The days' row has no glyph; its divider starts at the text edge as `FormStepperRow`'s does.

Row heights at 360, equal with the trend on, off and disabled: en 1.0 62 / 48 / 62 / 62 / 62; ro 1.3 92 / 48 / 69 / 92 / 92 (as built: the low and high caption takes two lines there); de 2.0 132 / 100 / 132 / 168 / 208.

**Ids**: `chart-setup-average` (kept, the trend's switch), `chart-setup-average-days`, `-days-less`, `-days-more`, `chart-setup-stat-mean`, `-median`, `-extremes`.

## 10. States and scales

| State | Plot | Key | Facts |
| --- | --- | --- | --- |
| No computed line | today's | absent | today's |
| Loading, failed, a message | as today; no computed line | shown | as today, with Median's cell when on |
| One value in the window | the point; no flat line, no trend | shown | today's, with Median |
| Week or month chart | flat lines; no trend | no Trend entry | per bucket value |
| Dense bars, one series | fill; flat lines on strips; cased trend | shown | — |
| Dense bars, two to four | values 1.5 full ink; trend as §3 | shown | — |
| Dark | the same tokens; nothing special | | |
| 1.3, 2.0 | the plot stays `plotHeight` 200; strokes do not scale | wraps; the marks stop at 1.3 | §7's fold |

Card heights at 360: one value, all lines, a goal and a reference line: 491 (1.0), 601 (ro 1.3), 871 (de 2.0) — the same at 1M, 1Y, reading and loading; with no computed line 407 / 532 / 639. Four values, all lines, two reference lines: 635 / 987 / 1594. Weekly bars, three flat kinds: 473 / 532 / 799.

## 11. Semantics

The plot stays one node with `seriesPlotSentence`; key, facts, marks and cursor stay excluded, so the sentence says every number a line stands at. After a series' facts part and before its goal:

1. **Median** when its line is on and the window holds two values: `chartSpokenMedian`.
2. **Trend** when it is drawn: `chartSpokenTrend`, the average where the line ends — the last measured day in the window that is on the trend (§8's rule) — and the days, rounded as the readout does; nothing where no day is.

The average, low and high are already in `chartSpokenFacts`. The trend at a cursor's day is not spoken: the cursor has no node today.

The setup: each switch row is one node, label, caption, state. The days' row as every `FormStepperRow`: a labelled field, and two buttons with the tooltips of §15. "Lines" is a heading as its sibling labels are.

## 12. Performance, by §4.7's rules

1. The builder lays out per series one trend `Path` (shared by its band, casing and line), one `Path` of flat dashes for all kinds (one ink, one width), and the lifted boolean; plus one `Path` of strips for the plot, over filled bars only. Nothing is allocated in `paint`.
2. At most five more draw calls per series and one per plot. No text, clip, gradient, blur or `saveLayer`: the band is one stroke with an alpha, and its own overlaps do not darken.
3. The figures are handed in by the page (`ChartRangeFacts`); the kit computes no fact. The swing is one pass over the window when the geometry is built.
4. `shouldRepaint` as today: geometry by identity, inks by value (the computed inks join them).

## 13. New and retired `ChartMetrics`

| Name | Value | Holds |
| --- | --- | --- |
| `computedInkShift` | 0.5 | the way from a series ink to `outline` (L78) |
| `trendBandWidth` · `trendBandAlpha` | 6 · 0.3 | the trend's soft band |
| `trendLineWidth` · `trendLineCasing` | 1 · 1 | its line, and the ground each side |
| `trendLiftSwing` · `trendLiftSwingAlone` | 6 · 2.5 | the mean swing over which the line rises (L80): several series, one series |
| `trendLiftDotShare` | 0.25 | the share of measured days drawn as dots up to which a series is dense (L80) |
| `statLineWidth` | 1 | a flat line |
| `statStripCasing` | 1 | the ground each side of an average or a median line over bars (L82) |
| `statStripMergeGap` | 4 | the gap under which two strips over bars are one, and a goal or a reference line joins a strip (L82) |
| `meanDashes` · `medianDashes` · `extremesDashes` | [12, 8] · [12, 3, 2, 3] · [2, 3] | the patterns |
| `medianDashShift` | 10 | how far the median's pattern starts after the average's |
| `computedKeyMarkWidth` · `computedKeyMarkHeight` · `computedKeyStroke` | 32 · 12 · 1.5 | a key's mark |
| `extremesMarkGap` | 6 | between its two dotted rows |
| `setupSampleStroke` · `setupSampleOffset` · `setupTrendRise` | 1.75 · 5 · 4 | the setup's samples; how far the trend's sample rises each side of the centre |
| `factMedianTemplate` | −888.8 | the number the five cells are folded by |

Retired: `averageLineWidth`, `measuredUnderWidth`, `measuredUnderAlpha`. `lineCasing` 1.5 is reused.

## 14. For the design-reviewer

- **Must not change**: a chart with no computed line (its goldens, geometry, painter calls, sentence, facts); the goal's and the reference lines' look, key and label rule; the Values band's four facts and their rounding; `plotHeight` 200; the readout's slot.
- **Re-render** (360 wide, light and dark, 1.0 en, 1.3 ro, 2.0 de; all lines on unless said): one value with a goal and a reference line at 1M and at 1Y, at rest, reading a day, loading; a noisy year of one value (lifted); four values at 1Y (calm, not lifted) and at 1M; daily bars of a month with a goal; dense bars of one series and of two; weekly bars; a weekly line; the same chart with nothing on; one value in the window; the setup's group with the trend on, off and under Month, with the days field empty, "1" and "999" before and after leaving it.
- **Look for**: the values read first in every render; the trend found within a second in the noisy year; no white bites in the bars; "Average" and "Median" lines told apart where they are 1–4 dp apart.
- **Measure**: §9's and §10's heights (±1); a flat line's `y` against `yOf` its fact (±1 device pixel); the card's height equal at 1M, 1Y, reading and loading; the group's row rects equal in its three states; stroke colours against §2.
- **Tolerance**: ±1 dp, ±0.02 alpha; patterns and widths exact.
- **On a phone only**: the 1 dp strokes and the 2/3 dots at a density of 2.6 and 3 in daylight.

## 15. Strings

The owner confirms de and ro.

| Key (proposed) | en | de | ro |
| --- | --- | --- | --- |
| `chartLines` | Lines | Linien | Linii |
| `chartTrend` | Trend | Trend | Tendință |
| `chartTrendHint` | Smooths the ups and downs | Glättet das Auf und Ab | Netezește urcușurile și coborâșurile |
| `chartTrendByDayOnly` | Only when grouped by day | Nur nach Tag gruppiert | Doar la gruparea după zi |
| `chartTrendDays` | Days smoothed | Geglättete Tage | Zile netezite |
| `chartTrendDaysLess` | Less smooth | Weniger glatt | Mai puțin netedă |
| `chartTrendDaysMore` | Smoother | Glatter | Mai netedă |
| `chartFactAverage` (exists: row, key, fact) | Average | Schnitt | Medie |
| `chartAverageLineHint` | Flat line at the average | Gerade Linie beim Schnitt | Linie dreaptă la medie |
| `chartMedian` (row, key, fact) | Median | Median | Mediană |
| `chartMedianLineHint` | Flat line at the middle value | Gerade Linie beim mittleren Wert | Linie dreaptă la mijlocul valorilor |
| `chartExtremes` (row, key) | Low and high | Tief und Hoch | Minim și maxim |
| `chartExtremesLineHint` | Flat lines at the low and high | Gerade Linien bei Tief und Hoch | Linii drepte la minim și maxim |
| `chartKeyTrend` `{count}` plural | Trend, {count} days | Trend, {count} Tage | few: Tendință, {count} zile · other: Tendință, {count} de zile |
| `chartReadingTrend` `{date}` `{value}` | {date} · trend {value} | {date} · Trend {value} | {date} · tendință {value} |
| `chartSpokenMedian` `{median}` | Median {median}. | Median {median}. | Mediană {median}. |
| `chartSpokenTrend` `{value}` `{count}` plural | Trend {value}, over {count} days. | Trend {value}, über {count} Tage. | few: Tendință {value}, pe {count} zile. · other: Tendință {value}, pe {count} de zile. |

`count` is 2 to 365; the plural still carries `one` where `l10n` asks for it. **Retired**: `chartAverage`, `chartReadingAverage`; "7-day average" is on no surface, in no language. The fold "Average" and the fact "Average" keep their keys.
