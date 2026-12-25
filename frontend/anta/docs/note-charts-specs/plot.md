# Note charts — the plot (S5)

**Amended by `lines.md` (issue #20, 2026-12-24):** with the average on, the values stay the main line and the 7-day average is the trend beside them. L1's hero, L2's thin line "under the average" and the constants `averageLineWidth`, `measuredUnderWidth` and `measuredUnderAlpha` are gone (`lines.md` L78 to L80, §3); where this file still describes them, that file is the present.

**Amended by `polish.md` (issue #22, 2026-12-24):** the strokes, the dots and their rule, the latest value's mark, the label column's side and the growth of the plot's text are that file's (L2, L3, L6 and L15 amended; its §14 lists what it replaces). Where this file differs, that file is the present.

The look of `SeriesPlot` and of the readout the cursor drives, for `docs/note-charts-roadmap.md` §4.7. Judged from real-font renders of a prototype that obeys §4.7's six rules (2026-12-13); the pages around it are `pages.md`, the sheets `sheets.md`, the picture `mock.html`. Every number is a constant of `ChartMetrics` (`lib/constants/chart_metrics.dart`) unless another metrics class is named. Tolerance ±1 dp where no test pins a value.

## 1. Decisions taken by default (owner: confirm or reverse)

| | Decision | Why | Not taken |
| --- | --- | --- | --- |
| **L1** | With the average on, **the 7-day average is the hero**: a solid 2.5 dp line; a measured day is a 4 dp dot in the full series ink. With it off, a 1.5 dp line joins the measured days and the dots are its vertices. | The trend is what a weight log is read for; dots in full ink hold 3:1 in every slot. | Dots at 60 % ink: 2.64:1 on `rowGroup` in light for slot 1, under 2.2:1 for slots 2–4. |
| **L2** | **A dot only where a measured day stands apart**: both neighbours at least `minDotSpacing` (6 dp) away. Closer days are joined by a thin line (1 dp, 40 % ink) under the average. Decided per point, once, in the geometry. | One weigh-in in the middle of a trip stays visible on a year; a weekly logger keeps dots at 6M. | One switch per range: dots for all or for none. |
| **L3** | **The latest measured value** carries the end mark (dot, ground ring, 18 % halo). | It is the number the readout shows. | The mark on the average's end. |
| **L4** | **A gap follows the series' own cadence** (changed in the second round, the lead's decision): a spacing greater than `max(gapDays 7, gapCadenceFactor 3 × the series' median spacing in days)` that is at least 4 dp wide (`gapMinWidth`). There the lines stop and a quiet dashed bridge joins the two ends — the drawn form of §4.5's "the line crosses a trip". The median is taken over the whole series, once per data, never per range. | A weekly logger's line stays whole (21 days) while a daily logger's trip of eight days still shows; a stretch looks the same under every chip. | The fixed 7 days: a series measured about once a week fell apart into alternating solid and dashed pieces (7 days joined, 8 bridged). No stroke at all: a sparse logger's chart falls apart into dots. |
| **L5** | **Amends §4.7's axis fit.** The goal joins the axis only when it lies within one value span of the values (`goalReachSpans` 1.0), so the values keep about half the height. Beyond that no line is drawn: an arrow and the goal's value stand at the end of the date row, and the readout carries the distance. | 92–96 kg with a goal of 75 would press a year into the top fifth of the plot. | Always fitting the goal; a line pinned to the edge (it would claim a position); the flag beside the arrow — arrow, flag and "90" are 62 dp at scale 2.0 against the 46 dp the label column gives, and at 1.0 they would stand 4 dp from "Nov". The series ink, the weight of the number and the readout's "to goal 90" tie the arrow to the in-reach label. |
| **L6** | Value labels stand in a **trailing column**, right-aligned, on three or four round gridlines; the axis widens to hold a third line; never zero-based. | The newest point is read against the labels beside it. | A leading column; labels inside the plot. |
| **L7** | **A date label names the larger unit where it begins**: the 1st of a month shows the month, January shows the year. Labels thin out by fit, never overlap. | Four to six short labels in every locale and scale. | A full date on every tick. |
| **L8** | **One readout slot.** At rest it shows the latest value; while a day is read, that day. The cursor **stays after the finger lifts**; a close button (Back to latest), a range chip or new data clears it. | A tap must stay readable with the finger gone. | Clearing on release. |
| **L9** | The readout names **the chart's latest value even when the range holds none**; the plot then says "No values in this range" and the facts read "—". | "Where am I now" does not depend on the chip. | "—" in the readout (§4.5 reads latest as a range fact; the spoken sentence still does). |
| **L10** | **To goal = goal − latest**, signed like Change. It stands beside the latest value (one series) or in the series' facts line (several). **No colour says good or bad** — numbers are `onSurface`. | Change and To goal read as one movement: "−3.5 so far, −2.5 to go". | Tinting a change that moves toward the goal; a fifth fact cell. |
| **L11** | Facts: **Change · Low · High · Average** in four cells; 2 × 2 when a word or a number does not fit a quarter. Several series: one block per series. | German at 1.3 and English at 2.0 need the fold. | Rows of label … value (240 dp tall). |
| **L12** | An average (the fact, and the day's 7-day average) is rounded to the decimals of the most precise value of its range — one at least, two at most — and then shown as any value is (§4.9: no trailing zeros, so 94.0 reads "94"); other numbers follow §4.9. | 94.49 beside 92.5 reads as noise; whole numbers still want "9.3". | Two decimals everywhere. |
| **L13** | **Four ink slots**: `primary`, then the app's label orange, pink and teal (`AppColors.labelColor`), in that order. Slots 2 and 4 draw **square** marks. Amends §4.7 twice: the inks are not all theme roles, and rule 1's round cap is a square cap for slots 2 and 4. | The scheme has one hue; `secondary` and `tertiary` sit at ΔE 11.8 from `primary` and cannot be told apart. | Scheme roles only; `maxSeries` 3 (pink ↔ teal is the weak pair, §6); blue in slot 4 (it passes under colour blindness but puts `primary` and blue at ΔE 12.7 / 14.3 for everyone, §6). |
| **L14** | With several series **the legend is the readout**: a mark, a name and a value per series above the plot. | Identity and value in one glance, no second row to keep in step. | A legend row under the plot. |
| **L15** | The readout's large number follows the text scale to 1.3 (`readoutMaxTextScale`); everything else follows it fully. The plot is 200 dp at every scale. | At 2.0 an 80 px number takes the card; the Values list carries every number at full scale. | No clamp. |
| **L16** | Nothing animates and nothing vibrates: a range change swaps the geometry, the cursor snaps to days. | §4.7 rule 6; a drag over a year would tick 300 times. | A draw-in on open; a selection click per day. |
| **L17** | A value is drawn **without a unit**; the series' name says what it is. | §4.9: a series has no unit of its own. | Appending the label ("92.5 kg"). |
| **L18** | German says **Schnitt** and **7-Tage-Schnitt**. | "Durchschnitt" does not fit a quarter cell. | Durchschnitt. |

| **L29** | With the average on, **sparse days keep the average line**: the line follows the 7-day average of what there is, so a day far from its neighbours is a dot that may sit off it (`states_a_light.png`, four values). | One rule at every density; each measurement still shows as its dot. | Falling back to the measured line when a run holds fewer than seven values. |
| **L30** | The cursor's notifier holds **the read day's number**, where §4.7 rule 5 says the day's index. | With several series one index names no common point; the day does, and each series finds its own value by binary search. | An index into the first series. |

Decisions on the pages and sheets continue in `pages.md` (L19–L23) and `sheets.md` (L24–L28); L29 and L30 were added last and stand here with the plot's.

### Strings the plot needs beyond §4.9

| Key (proposed) | en | de | ro |
| --- | --- | --- | --- |
| `chartLatestOn(date)` | Latest · {date} | Zuletzt · {date} | Ultima · {date} |
| `chartReadingAverage(date, value)` | {date} · 7-day average {value} | {date} · 7-Tage-Schnitt {value} | {date} · media pe 7 zile {value} |
| `chartToGoalOf(goal)` | to goal {goal} | bis Ziel {goal} | până la ținta {goal} |
| `chartToGoal` | To goal | Bis Ziel | Până la țintă |
| `chartBackToLatest` | Back to latest | Zurück zum letzten Wert | Înapoi la ultima valoare |
| `chartNoneInRange` | No values in this range | Keine Werte in diesem Zeitraum | Nicio valoare în acest interval |
| `chartSpokenLatest(name, range, value, date)` | {name}, {range}. Latest {value} on {date}. | {name}, {range}. Zuletzt {value} am {date}. | {name}, {range}. Ultima valoare {value}, pe {date}. |
| `chartSpokenFacts(change, low, high, average)` | Change {change}. Low {low}. High {high}. Average {average}. | Änderung {change}. Tief {low}. Hoch {high}. Schnitt {average}. | Schimbare {change}. Minim {low}. Maxim {high}. Medie {average}. |
| `chartSpokenGoal(goal, distance)` | Goal {goal}, {distance} to go. | Ziel {goal}, noch {distance}. | Țintă {goal}, mai sunt {distance}. |
| `chartSpokenEmpty(name, range)` | {name}, {range}. No values. | {name}, {range}. Keine Werte. | {name}, {range}. Nicio valoare. |

§4.9's five facts in the three languages: Latest / Zuletzt / Ultima · Change / Änderung / Schimbare · Low / Tief / Minim · High / Hoch / Maxim · Average / Schnitt / Medie. Dates come from `intl` (`yMMMd`, `MMM`), never from the ARBs. A minus is U+2212; a change and a distance always carry their sign ("+1.2", "−3.5"), zero is "0".

## 2. Anatomy

```
┌ SeriesPlot ─────────────────────────────────────────┐
│ plot (CustomPaint, RepaintBoundary)      │ gutter   │  plotHeight 200
│  ─────────────────────────────────────── │      96  │  gridline + value label
│   ~~~.·                                  │          │
│  ───────`~~~~·· - - ·~~~~─────────────── │      94  │
│                          `~~◉            │          │  latest mark
│  ─────────────────────────────────────── │      92  │
│  ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ │    ⚑ 90  │  goal line + flag + value
├──────────────────────────────────────────┴──────────┤  axisGap 4
│ 2026    Mar     May     Jul     Sep     Nov   [↓ 75]│  date row, one caption line
└─────────────────────────────────────────────────────┘
```

`SeriesPlot` is the box above: the painted plot, the value labels' column, the date row. It takes `List<ChartSeriesData>`, each series' slot and goal, the range (`startDay`, `endDay`), `average` on/off, the words it needs (number and date formatters, the spoken sentence) and a cursor notifier; it imports nothing of notes. Its width is its parent's; its height is `plotHeight + axisGap +` one scaled caption line (222 dp at 1.0, 227.4 at 1.3, 240 at 2.0 — measured). A chart that holds reference lines adds their key under the date row (the record's §17.3): its gap and its wrapped lines, a height that follows the definition, the width and the text scale, never the data.

| Element | Token | Value · constant |
| --- | --- | --- |
| Plot box | — | height `plotHeight` 200, the same at every text scale |
| Insets inside the plot | — | `plotInsetTop` 12 · `plotInsetBottom` 8 · `plotInsetStart` 4 · `plotInsetEnd` 12 (room for the latest mark's halo) |
| Gridline | `colorScheme.rowDivider` | `gridLineWidth` 1, full plot width, snapped to the device pixel grid (as `_TrendPainter` does) |
| Value label | `FormMetrics.captionSize` 13 / `captionLineHeight` 18, `onSurfaceVariant`, tabular figures | right-aligned in the gutter, centred on its line; gutter width = the widest label (goal included) + `gutterGap` 8 — 39.3 dp for "⚑ 90" at 1.0 |
| Date label | the same caption style | centred on its day's x, kept inside the box, in a row of one scaled caption line under `axisGap` 4 |
| Average line (average on) | series ink | `averageLineWidth` 2.5, round joins and caps |
| Measured line (average off) | series ink | `measuredLineWidth` 1.5, round joins and caps |
| Measured line under the average | series ink at `measuredUnderAlpha` 0.4 | `measuredUnderWidth` 1 |
| Dot | series ink, full | `dotDiameter` 4; one `drawRawPoints` per series, round cap (slots 1, 3) or square cap at `dotDiameter − 0.5` (slots 2, 4) |
| Bridge | series ink at `bridgeAlpha` 0.55 | `bridgeWidth` 1.5, dash `bridgeDash` 3 / `bridgeDashGap` 4, butt caps, straight from end to end |
| Goal line | series ink | `goalLineWidth` 1, dash `goalDash` 4 / `goalDashGap` 4, butt caps, full plot width |
| Goal label (in reach) | `Icons.flag_rounded` `goalGlyphSize` 14 × the text scale clamped to `readoutMaxTextScale` 1.3, in the series ink · value in the caption size, weight 500, `onSurface` | in the gutter on the goal's line, which has no gridline of its own; `goalGlyphGap` 2; the gutter measures the scaled glyph; a gridline label closer than one caption line to it is not shown |
| Goal label (out of reach, one series) | `Icons.south_rounded` / `north_rounded` at the flag's size, in the series ink · value as above | at the trailing end of the date row |
| Latest mark | series ink; ring `rowGroup`; halo ink at `latestHaloAlpha` 0.18 | dot radius `latestDotRadius` 4, ring `latestRingWidth` 2, halo radius `latestHaloRadius` 10; slots 2, 4: rounded squares of the same extent (corner 1.5, ring corner 2.5), the halo stays round |
| Cursor hairline | `colorScheme.outline` | `cursorLineWidth` 1, the plot's full height, at the read day's x |
| Cursor mark | as the latest mark, no halo | radius `cursorDotRadius` 4.5, ring `cursorRingWidth` 2, on each series' measured value of that day |

Paint order, bottom to top: gridlines; then each series from the last to the first — goal line, measured line under the average, bridges, dots, the hero line, the latest mark. The cursor is the second layer: hairline, then marks.

## 3. Geometry rules (`SeriesPlotGeometry`, built once per data · range · size · option)

**Time.** `x(day) = plotInsetStart + (day − startDay) / (endDay − startDay) × (width − plotInsetStart − plotInsetEnd)`. `endDay` is the window's last day — today for a preset, the last value's day under All where that is later (the record's §13, which also holds the look of a value after today); `startDay` is the range's first day (§4.5), or the first value's day for All. A span of zero days puts the one point at the trailing end.

**Values.** `y(v) = plotInsetTop + (hi − v) / (hi − lo) × (plotHeight − plotInsetTop − plotInsetBottom)`, with `lo` and `hi` from the fit:

1. `vMin`, `vMax` over the visible values of every series, and over their averages when the average is on. `span = vMax − vMin`; a span of zero — or of float noise, at most `|vMax| × spanNoiseShare` 1e-9 — becomes `max(|vMax| × 0.02, 1)`, and a span that is not a finite number becomes the same, centred on `vMax`. A value or a goal that is not a finite number is none: out of the fit, the paths, the dots, the cursor and the readout.
2. A goal is **in reach** when it lies in `[vMin − span × goalReachSpans, vMax + span × goalReachSpans]`; `lo`/`hi` then stretch to it. Any other goal is below or above (L5) and changes nothing.
3. `lo` and `hi` each move out by `axisPadShare` 0.10 of `hi − lo`.
4. The step is the smallest of 1, 2, 2.5, 5, 10, 20 × 10^⌊log10((hi − lo) / 4)⌋ that leaves at most four multiples inside `[lo, hi]`. With only two inside, the nearer side widens until a third multiple and the pad fit. Result: three or four lines (`gridLinesMin` 3, `gridLinesMax` 4), never forced to zero; a multiple at an in-reach goal's value is not drawn, the goal line stands there.

Example, measured: a year from 96.7 to 92.5 with goal 90 gives lines at 92, 94, 96 and the goal line at 90, with no gridline there; the same year with goal 75 gives the same three lines, "↓ 75" on the date row and "−17.5 · to goal 75" in the readout; its last month (93.5–92.5) gives 92.5, 93, 93.5 and "↓ 90".

**Runs and gaps.** Each series has one gap spacing, `max(gapDays, gapCadenceFactor × m)`, where `m` is the median of the differences between its consecutive days — all of them, whatever the range; the mean of the two middle ones when their count is even; `gapDays` alone for a series of fewer than two days. `gapDays` is 7 and `gapCadenceFactor` 3, so a daily log keeps 7 days, a weekly one gets 21 and two weigh-ins a week 10.5. Two consecutive values are split by a gap when `days[i+1] − days[i]` is greater than that spacing **and** `x(days[i+1]) − x(days[i]) ≥ gapMinWidth` (4). The geometry builder computes the spacing once per `ChartSeriesData` and keeps it by the instance (an `Expando<double>` beside the builder), so a chip never sorts again and `ChartSeriesData` is not changed. A run is the stretch between two gaps. Per run: the hero path (the average's values when on, the measured values when off) and, with the average on, the measured path under it. Between two runs one dashed bridge joins the hero's last and first vertex; the measured path under the average is not bridged. A run of one day has no line: its dot is the mark.

**Dots.** Inside a run, two consecutive days closer than `minDotSpacing` (6) are joined by the measured line (under the average, or as the hero when it is off); a day that no such segment reaches gets a dot. So a day is always either on a line or a dot. With the average off the line joins every day of a run and the dots sit on its vertices.

**Decimation.** A run with more days than logical-pixel columns keeps, per column, its first, lowest, highest and last vertex in day order — for the hero and the measured path alike (§4.7 rule 2). Decimated columns are closer than `minDotSpacing`, so a decimated run has no dots; a gap narrower than `gapMinWidth` has already been absorbed into its run. Ten years of daily values (3,650 days on 257 columns) render as the thick average over a 1 dp band of the measured extremes, with only gaps of about two months or more still showing a bridge.

**Date labels** (computed in `build` with one `TextPainter` measure per distinct label, as the Report's axis is):

| Range's span | Candidates | Steps tried in order |
| --- | --- | --- |
| up to 45 days (1M) | the 1st as `MMM`, the 8th, 15th and 22nd as the day number | all four · the 1st and the 15th |
| up to 800 days (3M, 6M, 1Y, a short All) | each month's 1st as `MMM`; January as the year | every month · every 2nd · 3rd · 6th, counted from January |
| longer (All) | each 1 January as the year | every year · every 2nd · 5th · 10th, by year number |

The first step whose labels all keep `axisLabelMinGap` 8 between them is drawn. Measured at 360 wide: 1Y shows "2026 Mar May Jul Sep Nov" at 1.0, "2026 Apr Jul Okt" at 1.3 (de), "2026 Jul" at 2.0; 1M shows "15 22 Dec 8"; ten years show "2018 2020 2022 2024 2026".

**Numbers** follow §4.9 through the app's number format: at most two decimals, no trailing zeros, the locale's separator ("92,5" in de and ro); averages per L12.

## 4. States

| State | The plot draws | Notes |
| --- | --- | --- |
| Loading | nothing but a centred `CircularProgressIndicator` (`FormMetrics.rowBusyIndicatorSize` 24, stroke 2) | the box keeps `plotHeight` and its date row; no gridlines, no labels |
| No value yet · no notes | a centred message: title `FormMetrics.labelSize` 15 / 20, weight 500, `onSurface`, two lines at most; one line in the caption style, centred, three lines at most and only the lines the box has left at the text scale (none when no line fits); a stock `TextButton` | the message is the page's (it knows about notes): `SeriesPlot` takes it as a child for its empty box. Words in `pages.md` |
| No value in this range | the title alone ("No values in this range") | readout per L9 |
| One value | three gridlines around it, its dot as the latest mark at its day | facts read "—" |
| Two to six values | dots, the hero line where days stand within the series' gap spacing, bridges elsewhere | the average of a lone day is the day's value; a dot can sit off the average line (L29) |
| A weekly logger over a year | one line through its 47 days: the five-week hole is bridged, the missed week joined | gap spacing 21 days (`states_c_light.png`) |
| A year of daily values with trips | the average over the thin measured line, three bridges, the latest mark | the main golden |
| Ten years | decimated: the average over the measured band; year labels | no dots |
| A problem (a note not found or not available, a pattern too slow) | the plot of what could be read | the notice is a row of the page (`pages.md`) |
| Reading a day | the cursor layer over any drawn state | never in a message state: the plot takes no touches then |

Light and dark use the same roles; nothing is tuned per theme. Rendered: `ranges_light.png`, `states_a/b/c_light.png`, `page_dark_en_1.0.png`.

## 5. The cursor and the readout

`SeriesPlot` takes taps and horizontal drags (`onTapUp`, `onHorizontalDragStart/Update`); a vertical drag stays the page's scroll. Pass the ambient `MediaQuery.maybeGestureSettingsOf(context)` to the recognisers (the Android touch-slop rule the app keeps).

1. **Rest.** No hairline. The readout shows the latest value.
2. **Touch.** The finger's x is turned into the nearest day that has a value in any series (binary search per series, the nearest of the answers). The notifier holds that day's number (L30) and changes only when the day does. Inside a gap the cursor jumps from the day before it to the day after it at the midpoint: it never rests on a day without a value.
3. **Reading.** The cursor layer repaints (hairline at the day's x, a mark per series that has a value that day). The readout — the one widget that rebuilds — shows that day. Nothing else on the page moves: the card measured 381.0 dp tall at rest and while reading.
4. **Release.** The cursor stays (L8).
5. **Clear.** The readout's close button, a range chip, new geometry (a refold, a rotation, an edit), leaving the page. System back leaves the page as usual.

### The readout slot (`SeriesReadout`, beside the plot in `lib/widgets/charts/`; it knows nothing of notes)

One series:

```
92.5                                   −2.5      value line, readoutValueHeight 48
Latest · Dec 13, 2026            to goal 90      caption block
```

| Element | Token | Value · constant |
| --- | --- | --- |
| Value | `FormMetrics.heroValueSize` 40 / `heroValueLineHeight` 46, weight 400, `onSurface`, tabular figures | text scale clamped to `readoutMaxTextScale` 1.3; the line is `readoutValueHeight` 48 × the clamped scale |
| To goal, at rest with a goal | `factValueSize` 17 / `factValueLineHeight` 22, weight 500, `onSurface` | trailing on the value line, baseline-aligned with the value; clamped with it |
| Close, while reading | `FormTrailingButton` with `Icons.close_rounded`, tooltip `chartBackToLatest` | takes the To goal figure's place, out of the baseline row and centred on the value line, whose 48 dp floor holds its whole 48 × 48 box |
| Caption at rest | caption style | `chartLatestOn(date)`, date as `yMMMd` |
| Caption while reading | caption style | `chartReadingAverage(date, value)` with the average on, the date alone with it off |
| Goal caption, at rest with a goal | caption style | `chartToGoalOf(goal)`, trailing on the caption's line; wraps under it when both do not fit (de at 2.0) |

The caption block has one height in both states: lay out the resting block and a reading block for the range's last day together (the hidden one with `Visibility(maintainSize: true, …)`), and give the reading caption that many lines with an ellipsis as the guard. With no value at all the slot is empty and keeps its height. The reading caption and its template round the average over the same seven-day window. `SeriesReadout` takes the card's content padding (`padding`) and lays it out inside its own box, so the close button's whole box takes taps; the card gives the readout no padding of its own.

Several series:

```
Latest                                    [✕]    caption line (the read day's date while reading)
● Chest      ■ Waist      ● Hips     ■ Thigh     mark legendMarkSize 10 × text scale + legendMarkGap 6 + name (caption, one line, ellipsis)
108          92           100        96.5        multiValueSize 22 / multiValueLineHeight 28, weight 400, onSurface, tabular
```

`multiCaptionGap` 6 under the caption line. The cells stand in the chart's order — with the mark's shape, what tells the series apart without colour — and share the width equally with `factGap` 8 between them; when a value or a name does not fit its cell they fold to two per row, decided per chart from the names and the widest values (a name longer than a half cell still ends in an ellipsis). A series without a value on the read day shows "—". The close button sits on the caption line's trailing end, its glyph flush with the card's content edge and its 48 dp box overlapping the padding, so the cells keep the full width; the box needs `(48 − caption line) / 2` of padding above (15 at 1.0) and 14 beside, and is pulled in, never out of the readout, when there is less. The mark is a circle (slots 1, 3) or a square with a `legendMarkRadius` 2.5 corner (slots 2, 4) in the series ink.

## 6. The four inks

| Slot | Role | Light | on `rowGroup` #FEF7FF | Dark | on `rowGroup` #211F26 | Mark |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | `colorScheme.primary` | #6750A4 | 6.12:1 | #D0BCFF | 9.56:1 | round |
| 2 | `AppColors.labelColor(ItemLabel.orange, …)` | #D27318 | 3.22:1 | #F5A455 | 8.01:1 | square |
| 3 | `AppColors.labelColor(ItemLabel.pink, …)` | #D9508F | 3.63:1 | #F07AB7 | 6.34:1 | round |
| 4 | `AppColors.labelColor(ItemLabel.teal, …)` | #1F9A9E | 3.23:1 | #4BC3C6 | 7.70:1 | square |

A slot belongs to its series (the payload stores the slot), so a chart that loses a series never repaints the others. Separation, by the `dataviz` validator over all pairs (ΔE in OKLab × 100; 8 is its target under colour-blind simulation, 15 its floor in normal vision):

| Slots | Light, colour-blind worst | Light, normal worst | Dark, colour-blind worst | Dark, normal worst |
| --- | --- | --- | --- | --- |
| 1–2–3 (what three values get by default) | 10.1 (pink ↔ primary, protan) | 17.3 | 11.4 | 16.2 |
| 1–2–4 | 15.8 | 21.6 | 7.7 (primary ↔ teal, protan) | 17.5 |
| 1–2–3–4 | 4.3 (pink ↔ teal, deutan) | 17.3 (orange ↔ pink) | 2.6 (pink ↔ teal, deutan) | 16.2 (primary ↔ pink) |

Up to three values pass in both themes. The fourth is where it fails: pink and teal cannot be told apart under deuteranopia, and in dark teal sits close to primary. Both weak pairs involve slot 4 and differ in mark shape (teal is square; pink and primary are round), every series is named in the readout, and the Values rows say each one in words. No four of the app's inks pass all pairs in both themes: in the second round all 70 sets of four from `primary` and the seven label colours were run, and none holds both the colour-blind target (8) and the normal-vision floor (15) in light and dark. The nearest is primary · orange · blue · pink — 9.9 / 9.1 under colour blindness, but `primary` ↔ blue at 12.7 light and 14.3 dark for everyone — so L13 stands. In dark the validator also flags all four for lightness and `#D0BCFF` for low chroma; they are the app's own inks and were left as they are.

Other contrasts on `rowGroup`: cursor hairline `outline` 4.33:1 / 5.14:1; labels `onSurfaceVariant` 8.88:1 / 9.56:1; gridline `rowDivider` 1.23:1 / 1.33:1 (decoration). The thin measured line (1.84:1 in light for slot 1) and the bridge (2.40:1) are deliberately quiet: the average, the dots and the Values list carry the same days at full contrast.

## 7. Text scale and width

| | 1.0 | 1.3 | 2.0 |
| --- | --- | --- | --- |
| Plot height | 200 | 200 | 200 |
| Gutter ("⚑ 90") | 39.3 | 43.7 | 54.1 |
| Plot width at 360 | 256.7 | 252.3 | 241.9 |
| Date row | 18 | 23.4 | 36 |
| 1Y date labels | 6 | 4 | 2 |
| Readout value | 40 px | 52 px (clamp) | 52 px |

At 412 wide the plot gains the 52 dp; nothing else changes (`page_light_en_412.png`). A value label never wraps: the gutter grows with the widest label.

## 8. Semantics

`SeriesPlot` is one node: `Semantics(container: true, identifier: SemanticsIds.chartPlot /* 'chart-plot' */, label: …)` over `ExcludeSemantics` of the plot, its labels and the cursor. The label is the range's facts in a sentence, per series: `chartSpokenLatest` + `chartSpokenFacts` (left out with fewer than two values) + `chartSpokenGoal` (with a goal), or `chartSpokenEmpty`. Example: "Weight, 1 year. Latest 92.5 on Dec 13, 2026. Change −3.5. Low 92.5. High 96.7. Average 94.5. Goal 90, −2.5 to go." The cursor is a touch reading only; the Values list is its twin for a screen reader. The readout's texts are excluded (the sentence says them); its close button is a node (`SemanticsIds.chartReadoutLatest`, 'chart-readout-latest').

## 9. Performance, by §4.7's rules

1. Per series the geometry holds: the hero `Path`, the measured `Path`, the bridges' `Path` (dashes laid out once), the goal's `Path` (dashes laid out once), one `Float32List` of dot centres, the latest mark's offset. `paint` makes six draw calls per series and five for the mark; paints are built with the inks, not per frame.
2. No gradient, blur, `saveLayer`, clip or text in either painter; the halo is one translucent `drawCircle`.
3. The cursor painter listens to the notifier (`repaint:`) and draws one line and at most four marks.
4. `shouldRepaint`: geometry by identity, inks by value.
5. The gap spacing's median is one sort of a series' day differences per data (3,649 integers for ten years of daily values), kept by the data's instance; no range change repeats it.

## 10. Tests and goldens for S5

- **Geometry** (`test/widgets/series_plot_geometry_test.dart`, no pump): the axis fit's lines for the three examples of §3; a goal in and out of reach; the third-line widening; the gap rule — a daily series splits at 8 days and not at 7, a weekly one (median 7) at 22 and not at 21, a spacing narrower than `gapMinWidth` stays joined, the same stretch splits the same way in 1M and in All (the median is the whole series'), the median of an even count, and a year of daily values with three trips keeps its three bridges; a lone day between two gaps is a dot; the dot rule on days 5, 6 and 7 dp apart; decimation keeps a spike (first, low, high, last per column) and stays under four vertices a column for ten years; the date ladder per range at 1.0, 1.3, 2.0 in en and de (label count and no overlap).
- **Widget** (`series_plot_test.dart`, Roboto loaded): the plot's box is `plotHeight` at 1.0, 1.3, 2.0; no text is painted (the painter makes no paragraph call); a tap and a horizontal drag set the notifier to the nearest day with a value, a vertical drag does not; the cursor never rests inside a gap; the readout's rect and the plot's rect are identical at rest and while reading, with and without a goal, in de at 2.0; the close button clears; the spoken sentence per state; de at 2.0 on 360 × 780 with no overflow.
- **Goldens** (`test/goldens/series_plot_golden_test.dart`, the matrix's three cells): a year with three trips and a goal, average on; the last month, average on (dots); two series with a day being read.
