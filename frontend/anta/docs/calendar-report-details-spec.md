# Calendar report details — the designer's spec (2026-11-29)

The look of `docs/calendar-report-details-roadmap.md` (§3 audit, §4 decisions, §5.1–§5.4 structure, §7 must-not-change): the cues on the Report page's cards and the three detail bodies. Structure is the record's; this file decides tokens, metrics, primitives, states, semantics and words. Every number is a named constant; the lettered defaults (§9) are the designer's and reversible.

**Where the build differs (2026-11-30), the record rules** — its §4: D17 (the band's second line is blank on a detail; this file's default A), D19 (the Over time card's chevron stands in its top row after the peak figure, and the When card's fallback is a chevron line under the whole caption; §3's two chart rows), D20 (a row opens exactly when its caption shows a figure; §6.3's "Cue / tap"), D21 (parts listed by what they have to say; §6.4), D22 (Total, Average and the Goal page's read rows are a label over a template-measured caption, and templates widen to the page's largest figure; §6.2, §7), D23 (the empty page draws no period rows; §8), D24 (the Goal page's rows on a whole year; §7), D25 (no hint on the group's Over time row; §9's M). The max gap goal has no At most row. Measured after the build: a part row and a goal-period row are 140 dp at German 2.0 in a current span, the two-line rule of §6.3, not §12's 104.

Renders (real Roboto, scratch tests since deleted) in the session scratchpad `designer\` folder: `now_body_*` (today's cards), `cues_*` (the cues), `detail_overtime_*`, `detail_days31_*`, `detail_measures_*`, `detail_goal_*`, `detail_when_*`, `detail_empty_*`. The prototype drew `FormMeterRow` with the proposed optional leading through a local copy; everything else is the real widget.

## Contents

1. Diagnosis
2. The cue family — one rule
3. The cues, entry point by entry point
4. The one primitive change — `FormMeterRow`
5. The detail page — chrome
6. The Over time body
7. The Goal body
8. The When body and the empty page
9. Lettered defaults
10. Copy (en)
11. Semantics ids
12. What must not move, tolerances, the re-render list

## 1. Diagnosis

| # | What the render shows | Rule | Render |
| --- | --- | --- | --- |
| 1 | Nothing on Totals, Over time or When says it can be tapped: the tiles, the chart and the heatmap are flat read surfaces. A button with no cue is found by accident. | feedback and affordance (design-practices §6) | `now_body_light_1.0_p0`, `_p3` |
| 2 | Goals and Months rows already answer a tap (they reveal a group) and look exactly like Balance and Records rows, which do not. Same look, different behaviour. | equal importance looks equal, different behaviour does not | `now_body_light_1.0_p0`, `_p1`, `_p3` |
| 3 | A trailing chevron column on a meter row takes 32 dp from the caption and the meter: measured with the real templates, a Goals caption grows a line at en 1.0 on 360 (1 → 2), de 2.0 (3 → 4), ro 2.0 (3 → 4), and the Months strip's span caption at de 2.0 (1 → 2); every meter and strip would also shorten. The cue must not live there. | a row's height never depends on its cue; nothing in an existing card moves | measured, §12 |
| 4 | A period row has no avatar. `FormMeterRow`'s required 40 dp leading would push the label to 70 dp under nothing, wasting 54 dp of a 328 dp row. | spacing serves content | `detail_overtime_light_1.0_p0` |
| 5 | A caption that repeats the measure's unit ("18 events · 1 missed · 1 ahead") wraps to two lines at 1.3 and three at German 2.0 (the template, measured): 12 month rows at 100.8 dp and 176 dp. The unit is already in the Show row; the first figure goes bare, as the Categories headers already write it ("80 · 80 h · 7 missed"). Rows are then 66 / 77.4 / 104, and 140 only for German 2.0 in a current span. | text must survive 1.3 and German; one language for figure runs | measured, §12 |
| 6 | The band's title without `onTitleTap` draws plain `onSurface` 17/500 with no ▾ — it reads as a heading, not as a disabled control. Nothing to change. | disabled is 38 %, never "just missing" — not applicable: it is not a control here | `detail_overtime_light_1.0_p0` |

## 2. The cue family — one rule

**Whatever opens a detail ends its name line in a `FormChevron`** (18 dp `chevron_right`, `outline`; 4.33:1 on `rowGroup` light, 5.14:1 dark — above the 3:1 a state indicator needs). The name line is the line that has room and carries no figure:

- a **meter row** (Goals, Balance, Records, Months strips; on a detail, period, part rows): the label line's end, through `labelTrailing` — after the goal's state glyph where there is one, `ReportMetrics.cueGap` (4) between them. The caption, the meter and the strip keep their full width, so no template line count and no meter length changes.
- a **Totals tile**: the end of the tile's label line ("Events ›").
- a **chart card** (Over time, When): its bottom-end corner, on the caption line. The top lines hold data pinned to the plot's edges (the peak label, the heatmap's first row), so the caption line is the one with room.
- a **row inside a group** that opens a page (the group's "Over time"): `FormActionRow.disclosure` with `chevron_right_rounded`, the group's own "Show as list" shape.

Never a chevron on something that does not open; never a dimmed chevron (D15): a surface with no callback draws the card exactly as today.

Ink: every target is one `InkWell` over its whole box, the theme's splash and highlight (M3 pressed overlay); the ink is clipped by the card's own `Material` (`Clip.antiAlias`, `RowMetrics.groupRadius`), so a corner tile and a card ink in the card's shape. Focus (desktop): the `InkWell`'s default focus highlight.

## 3. The cues, entry point by entry point

| Entry | Today | Proposed | Height cost when wired |
| --- | --- | --- | --- |
| **Totals tile** (`report_totals_card.dart` `_tile`) | label · value · detail, no tap, `Semantics(container, identifier, label)` | the label line becomes `Row[Expanded(Text label, caption style, wraps as today), SizedBox(ReportMetrics.cueGap), SizedBox(height: scaler.scale(FormMetrics.captionLineHeight), child: Center(FormChevron))]`; the tile's `Padding` wrapped in `InkWell(onTap)`; the node gains `button: true`, `onTap`, Android `hint` `reportDetailOpensHint`. `_fitFor` is untouched: it measures the value line, which does not change. | none at the template cells (label 22 dp narrower; a label that would wrap — none of en/de/ro at 1.0/1.3 — would add a line; see §12 risk) |
| Totals tile, **muted** (empty period) or the **compared view's second card** | inert | unchanged: no `InkWell`, no chevron, no `button` flag, no hint — today's code path exactly | — |
| **Over time card** (`report_trend_chart.dart`) | `Semantics(container, id, label)` over a `Material` card | `ReportTrendChart` gains `onTap`; non-null: the card's `Padding` wrapped in `InkWell(onTap)`; the caption line becomes `Row(crossAxisAlignment: end)[Expanded(caption), SizedBox(FormMetrics.gap), FormChevron]`; a null caption draws `ReportMetrics.chartCaptionGap` then a line `scaler.scale(FormMetrics.captionLineHeight)` tall holding only the chevron at the end. Node: `button: true`, `onTap`, hint. Columns stay no target. | 0 with a caption; `chartCaptionGap + captionLine` (30 dp at 1.0) without one |
| **When card** (`report_when_chart.dart`) | same | the same rule, on `words.caption`; null words draw the chevron line alone. Cells stay no target. | as above |
| **Goals row** (`ReportGoalsCard._row`) | state glyph as `labelTrailing`; tap reveals the group | `labelTrailing: Row(min)[state glyph, SizedBox(ReportMetrics.cueGap), FormChevron]` when `onGoalTap` is wired, the state glyph alone when not; tap opens the Goal page (D14). `_captionLinesFor` is unchanged: the caption width does not change. | 0 |
| **Balance row** (both `_row`s, :605 and :704) | `onTap: null` | `labelTrailing: FormChevron`, `onTap` opens the area's Over time page on Hours | 0 |
| **Records row** (`ReportRecordsCard._row`) | `onTap: null` | `labelTrailing: FormChevron`, `onTap` → `onRecordTap(record)` | 0 |
| **Months strip** (`ReportMonthsCard._row`) | tap reveals the group | `labelTrailing: FormChevron`; tap opens the category's Over time page by Month | 0 (the strip keeps its width) |
| **Open Categories / By tag group** (`ReportGroupRows`) | header · rows · ["n more" / "Show less"] or [Show as list] | one more row, **last in the group, after the disclosure or the capped Show as list**: `FormActionRow.disclosure(glyph: Icons.chevron_right_rounded, label: reportSectionOverTime, onTap, semanticsLabel: reportDetailOverTimeOf(name), identifier: …)`. Below the disclosure, so "n more" grows rows above this row and nothing above the finger moves; "Show less" compensation is unchanged (the row is below the anchor). Drawn only while the group is open and `onDetail` is wired; the "n more categories" sheet's groups the same. | +48 dp per open group (+52 at German 2.0), only when wired |

With no callback (the guide's stage) every row above takes its today branch: pixel-identical (D15, record §7).

## 4. The one primitive change — `FormMeterRow`

Two optional parameters on the existing primitive (`lib/widgets/form_rows/meter_and_stepper_rows.dart`); no new primitive.

| Change | Spec |
| --- | --- |
| `leading` becomes `Widget?` (still the first named parameter) | null: no leading box and no `FormMetrics.gap` after it; the text column starts at `RowMetrics.groupInset`; `dividerIndent` and `dividerIndentIn` return `RowMetrics.dividerIndentPlain` (16). `compactLeading` asserts null when `leading` is null. Heights unchanged (66 / 77.4 / 104 with a meter at 1.0 / 1.3 / 2.0, one caption line). |
| `labelColor` (`Color?`) | the label's colour; null is `onSurface` as today. Used only for the period holding today (`primary`, 6.12:1 light / 9.56:1 dark on `rowGroup`). |

`test/widgets/form_rows_test.dart` gains: a null-leading row's label starts at x = `groupInset` within the row, its group hairline at 16, its height equals the leading row's at 1.0 / 1.3 / 2.0; `labelColor` paints the label; a row with `leading` is unchanged (its existing pins). A `labelTrailing` that is a `Row` of two glyphs stays centred on the label line (already the rule).

A shared report helper, `reportLabelEnd({Widget? state, required bool opens})` in `lib/widgets/report_category_group.dart` beside `reportCaptionLines`, returns `null`, the state glyph, the chevron, or `Row(min)[state, SizedBox(ReportMetrics.cueGap), FormChevron]` — so the card rows and the detail rows build the cue one way.

## 5. The detail page — chrome

| Element | Spec |
| --- | --- |
| Route | `CalendarReportDetailPage`, `Scaffold(backgroundColor: pageGround)`. |
| Bar | `SettingsAppBar(title:, identifier: SemanticsIds.reportDetailTitle)`: the subject — `reportSectionOverTime` (whole report), the category's `labelOf`, the area's `areaName`, `#tag`, the event's title; Goal page the category's name; When page `reportSectionWhen`. One line, ellipsis, as the bar does. |
| Band | `ReportBand(period, home, report, today, years, labels, onTitleTap: null, onStep, onHome, navIdentifier: SemanticsIds.reportDetailNav)`. With no title tap the title is plain 17/500 `onSurface`, no ▾ (rendered: reads as a heading, not disabled — nothing to add). Subtitle: the report's own (default A). Height 74 / 93 / 142 dp at 1.0 / 1.3 / 2.0 (measured; ±1). |
| Body | `CustomScrollView` → `SliverPadding(left/right: RowMetrics.groupInset, top: FormMetrics.bodyTop, bottom: FormMetrics.bodyBottom + max(viewInsets.bottom, viewPadding.bottom))`; the refold dim of the report page (`ReportMetrics.refoldOpacity` after `refoldDimDelay`) around it. Long period lists are built lazily with `FormRowShell` in a `SliverList.builder` (the group look is identical); groups of ≤ 7 rows are `FormRowGroup`s. A `SemanticsIds.reportDetailBody` container on the scroll. |
| Group rhythm | groups separated by `RowMetrics.groupGap` (the group's own trailing gap); a `FormSectionLabel` above each list; none above the controls, the summary or the footer group; the footer is the last group, `trailingGap: false`. |

## 6. The Over time body (record §5.2)

Top to bottom; heights measured at 360 × 780 (±1 dp).

### 6.1 Controls group — `FormRowGroup`

| Row | Primitive | Spec |
| --- | --- | --- |
| Show | `FormMenuRow<ReportBreakdownMeasure>` | `glyph: Icons.bar_chart_rounded`, label `reportDetailShow`, value the measure's name, `menuWidth: FormMetrics.menuWidth`, items the five measures in order Events · Attendance · Hours · Tasks · Money, each `FormMenuItem(identifier: reportDetailShowItem(name), enabled: hasData)` — a measure with nothing is disabled where it stands (D4). `identifier: reportDetailShow`. |
| By | `FormMenuRow<ReportTrendUnit>` | `glyph: Icons.date_range_rounded`, label `reportDetailBy`, value the unit's singular name; items the units `breakdown.units` offers; **absent** when one unit is offered (D5). `identifier: reportDetailBy`. |

48 / 48 / 94 dp (German 2.0 stacks the value under the label — the picker row's own rule).

### 6.2 Summary group — `FormRowGroup`, read rows

| Row | Spec |
| --- | --- |
| Total | `FormPickerRow(glyph: Icons.functions_rounded, label: reportDetailTotal, value: <total words>, onTap: null, showChevron: false, identifier: reportDetailTotal)`. Value, by measure: Events `reportDetailEventsTotal` + `· {missed} missed` when any + `· {n} ahead` when any (a plan: `reportDetailPlannedTotal`); Attendance `reportOfTotal` + ` attended · {p} %`; Hours `reportHours`; Tasks `reportOfTotal` + tasks; Money `{amount} spent` + `· {amount} received` when any. |
| Average | Events, Hours, Money only: `glyph: Icons.show_chart_rounded`, label `reportDetailAverage`, value `reportDetailPerDay / PerWeek / PerMonth` around the formatted figure (one decimal, the locale's separator — never a hand-written "."). Absent for Attendance and Tasks. |

48 / 48 / 94 dp.

### 6.3 Periods — `FormSectionLabel` + rows

Section label: `reportDetailDays` / `reportDetailWeeks` / `reportDetailMonths` by unit.

One row per bucket, calendar order (D6):

| Part | Spec |
| --- | --- |
| Primitive | `FormMeterRow(leading: null, …)` |
| Label | Day: `DateFormat.MMMEd` when the span crosses a month, else `DateFormat('EEE d')`; Week: the Records card's own week words — `ReportLabels._weekSpan` made public as `weekSpan(start, end)` ("Oct 5 – 11", "Sep 28 – Oct 4", de "5.–11. Okt."), never `dateSpanLabel`, which writes the year on both ends and wrapped every German 2.0 week label to two lines in the render (`detail_goal_de_2.0_p1`); Month: `DateFormat.MMMM`, with the year (`yMMMM`) when the span crosses a year. 15 / 500, `onSurface`; the bucket holding today: `labelColor: primary` (default B). |
| Caption | the figures, **first figure bare** (the unit is the Show row's): Events `18`, `18 · 1 missed`, `18 · 1 missed · 1 ahead`, a bucket after today `17 ahead`, a plan `12 planned`; Attendance `9 of 12 · 75 %` (+ `· 2 ahead`), events but none tracked `reportDetailNotTracked`; Hours `14.5 h`; Tasks `9 of 12`; Money `240 lei spent` (+ `· 80 lei received`); nothing at all `reportDetailNothing`. Separator ` · ` as everywhere in the report. |
| Caption lines | `captionLines` = `reportCaptionLines(templates, width: groupWidth − RowMetrics.groupInset − FormMetrics.rowEndPadding)` — one count for the whole list, from templates, never values. Templates per measure with `ReportMetrics.tileTemplateCount` (888) / `tileTemplateHours` (888.8) / `ReportMetrics.detailTemplateCents` (new, 888888 → "8,888.88 lei"): Events `888 · 888 missed · 888 ahead`, dropping `ahead` unless the tense is current and `missed` unless the subject holds a presence-tracked event; plus `888 planned` in a plan; Attendance `888 of 888 · 100 % · 888 ahead` (same drop) and `reportDetailNotTracked`; Hours `888.8 h`; Tasks `888 of 888`; Money both amounts; always `reportDetailNothing`. Measured: 1 line at en 1.0 / 1.3, 2 at German 2.0 for a current span (1 for a past one). |
| Meter | `fraction` = value ÷ the largest bucket's value (Events kept, Hours minutes, Money spent, Tasks ticked ÷ the bucket's own total, Attendance attended ÷ tracked); `meterColor` = the subject's colour — a category's or an event's category colour, `primary` for the whole report, an area and a tag. Always drawn (an empty bucket is the bare track), so every row has the meter. |
| Cue / tap | a bucket with anything (counted or ahead) opens the overview's list: `labelTrailing: FormChevron`, `onTap`; a bucket with nothing is a read row: no `labelTrailing`, `onTap: null`. The meter's length does not depend on it (the chevron is on the label line). |
| Heights | 66 / 77.4 / 104 dp (1 caption line), 140 dp (2 lines: German 2.0, current span). Ink = the row. |
| Semantics | one node: `semanticsLabel` `reportDetailPeriodSpoken(period, facts)` where facts are the spoken figures with their units ("October: 18 events, 1 missed, 1 ahead"); `button` only when it opens; `identifier: reportDetailPeriod(isoDate(start))`. |

### 6.4 Parts — `FormSectionLabel` + `FormRowGroup`

Label `reportSectionCategories` or `reportDetailEventsSection` (events of a category or a tag). Rows with a non-zero value, largest first (D8): `FormMeterRow(leading: EventAvatar(icon, color), compactLeading: FormGlyph(icon, color), label: name, caption: <the period caption rule>, captionLines: <templates at the width less RowMetrics.groupInset… minus the leading box and FormMetrics.gap, compact-aware as the Goals card measures>, fraction: value ÷ largest part, meterColor: category colour, labelTrailing: FormChevron, onTap, identifier: reportDetailPart(id))`. 66 / 77.4 / 104. Absent for an event subject and on the empty page.

### 6.5 Footer — `FormRowGroup(trailingGap: false)`

`FormActionRow(glyph: Icons.view_list_rounded, label: reportShowAsList, identifier: reportDetailShowList, onTap)`; `onTap: null` (38 %, announced disabled) when the subject has nothing in the span. 48 / 48 / 52.

## 7. The Goal body (record §5.3)

| Element | Spec |
| --- | --- |
| Now | the Goals card's own row for this goal in a `FormRowGroup` of one — the card's `_row` made public as `ReportGoalRow(goal, report, labels, captionLines)` so both draw it from one source; read (`onTap: null`, no chevron). Its caption is the card's ("1 of 2 · one more by Sunday · 6 in a row"). |
| Read group | `FormRowGroup` of `FormPickerRow` read rows (`onTap: null, showChevron: false`): **Goal** — `Icons.flag_rounded`, the target in the category editor's words; **This year** — `Icons.event_available_rounded`, the year's tally, present only when the report holds one. No Streak row: the Now caption carries the streak (default C). 48 / 48 / 94. |
| Periods (periodic goal) | `FormSectionLabel` Days / Weeks / Months / `reportDetailYear`; one `FormMeterRow(leading: null)` per `ReportGoal.periods`, oldest first: label as §6.3 (week `ReportLabels.weekSpan`; the period may start before the span — the lookback — and is labelled whole), `labelColor: primary` on the period holding today; `labelTrailing: reportLabelEnd(state: <the card's state glyph for the period's state, same icon and colour role as `_glyphOf`>, opens: true)`; caption `{value} of {target} · {state word}` from the card's own value and state words (`goalCaption`'s pieces), `captionLines` from the goal's templates at the label-free full width; meter value ÷ target in the category's colour; tap → the list on the period's days. 66 / 77.4 / 104 (measured). |
| Max gap goal | instead of periods: read rows **At most** (`Icons.flag_rounded`, `reportDetailGapEvery`), **Last time** (`Icons.history_rounded`, `reportDetailGapLast` or `reportDetailGapOverYear`), **Longest gap** (`Icons.hourglass_empty_rounded`, `reportDetailGapLongest`; the value drops under the label when it does not fit — the pair's own rule). |
| Footer | `FormRowGroup(trailingGap: false)`: `FormActionRow(Icons.bar_chart_rounded, reportSectionOverTime, id reportDetailOverTime)` then `FormActionRow(Icons.view_list_rounded, reportShowAsList, id reportDetailShowList)`. |

## 8. The When body and the empty page

**When (record §5.4).** `ReportWhenChart` exactly as the report draws it, with no `onTap` (no cue on the page that already is its detail), then `RowMetrics.groupGap`. No separate Busiest row: the card's caption is that sentence (default D). `FormSectionLabel(reportDetailByWeekday)` + `FormRowGroup` of seven `FormMeterRow(leading: null, onTap: null)` from the week start: label `DateFormat.EEEE`; caption `{hours} · {percent} %` (`reportHours`; a share above 0 but under 1 % reads `reportDetailUnderOnePercent`), `reportDetailNothing` for an empty weekday; meter ÷ the fullest weekday, `primary`. `FormSectionLabel(reportDetailByHour)` + one row per hour holding time, clock order, label the hour as the phone writes it (`DateFormat.Hm` or `DateFormat.j` by `alwaysUse24HourFormat`), same caption and meter. Template `888.8 h · 100 %` → 1 line at every cell measured. 66 / 77.4 / 104. Read rows: no chevron, no `button`.

**Empty (D13).** The bar, the band and the controls group stay; the summary group is replaced by `FormCaption(text: reportDetailEmpty(subject), padding: FormMetrics.groupCaptionPadding)` then `RowMetrics.groupGap`; every period row is a read row reading `reportDetailNothing` over a bare track; no parts section; the footer's Show as list disabled in place. Identifier `reportDetailEmpty` on the caption.

## 9. Lettered defaults (each reversible)

| # | Default taken | Not taken |
| --- | --- | --- |
| A | The detail's band subtitle is the report's own (the same band as underneath, D12). | The subject's own counts as the subtitle — clearer on a category page, but then the band is no longer the report's and Total repeats it. |
| B | The bucket holding today wears a `primary` label (`labelColor`). | No mark — "ahead" in its caption already shows the split. |
| C | The Goal page has no Streak row; the Now row's caption carries the streak. | A Streak read row (the record's list) — it repeats the caption one row below. |
| D | The When page has no Busiest row; the heatmap card's caption is that sentence. | A read row repeating the caption under the card. |
| E | The chevron rides the name line on meter rows and tiles, and the caption line's end on chart cards. | A centred trailing chevron column — costs a caption line on Goals (measured) and shortens every meter and strip. |
| F | A period caption leads with the bare figure ("18 · 1 missed"). | The unit word in every row ("18 events") — two lines at 1.3, three at German 2.0. |
| G | Period-row templates drop "ahead" outside a current span and "missed" when the subject tracks no presence. | One template for every page — German 2.0 rows at 140 dp in past spans too. |
| H | Period rows are `FormMeterRow` with `leading: null` (the one primitive change, plus `labelColor`). | An empty 40 dp leading box (text at 70 dp under nothing) or a glyph per row (a glyph would name the value). |
| I | The meter fills the measure's one value; missed is in the caption only. | A two-tone meter (kept + missed in `outlineVariant`, the chart's colours) — a second primitive change. |
| J | Attendance with events but none tracked reads "Not tracked"; anything else empty reads "Nothing". | "Nothing" for both — wrong where events happened. |
| K | The group's "Over time" row is last, below "n more" / "Show less" / Show as list. | Right under the header — never moves, but splits the header from its rows. |
| L | Chart cards with no caption gain a chevron-only line when wired (30 dp at 1.0). | No cue on a caption-less card. |
| M | Spoken hint `reportDetailOpensHint` ("Opens details") on every new button, Android only. | No hint: the role alone does not say a page opens. |

## 10. Copy (en) — new keys, prefix `reportDetail`; the implementer writes de and ro

| Key | en | ICU / note | de / ro length risk |
| --- | --- | --- | --- |
| `reportDetailShow` | Show | | de "Anzeigen" — fits |
| `reportDetailBy` | By | | |
| `reportDetailMeasureAttendance` | Attendance | Events, Hours, Tasks reuse `reportTileEvents` / `reportTileHours` / `reportTileTasks` | ro "Prezență" |
| `reportDetailMeasureMoney` | Money | | |
| `reportDetailUnitDay` / `Week` / `Month` | Day / Week / Month | the By value | |
| `reportDetailDays` / `Weeks` / `Months` / `Year` | Days / Weeks / Months / Year | section labels (drawn uppercase) | |
| `reportDetailTotal` | Total | | de "Gesamt" |
| `reportDetailAverage` | Average | | de "Durchschnitt" — stacks at 2.0 (rendered) |
| `reportDetailPerDay` / `PerWeek` / `PerMonth` | {value} a day / {value} a week / {value} a month | value formatted | de "{value} pro Monat" |
| `reportDetailEventsTotal` | {count, plural, one {1 event} other {{count} events}} | | |
| `reportDetailPlannedTotal` | {count} planned | | |
| `reportDetailMissed` | {count} missed | figure run piece | de "verpasst" |
| `reportDetailAhead` | {count} ahead | | de "anstehend" — the long piece |
| `reportDetailAttendedPercent` | {part} · {percent} % | part = `reportOfTotal` | |
| `reportDetailSpent` / `reportDetailReceived` | {amount} spent / {amount} received | amount formatted with the currency | de "ausgegeben" / "erhalten" — the widest template |
| `reportDetailNothing` | Nothing | | |
| `reportDetailNotTracked` | Not tracked | | de "Nicht erfasst" |
| `reportDetailEmpty` | {subject} has nothing in this period. | | one caption, wraps freely |
| `reportDetailEventsSection` | Events | parts label of a category or tag (or reuse `reportTileEvents`) | |
| `reportDetailOverTimeOf` | {name} over time | spoken label of the group's row | |
| `reportDetailPeriodSpoken` | {period}: {facts} | facts spoken with units, comma-separated | |
| `reportDetailOpensHint` | Opens details | Android hint | |
| `reportDetailGoal` | Goal | | |
| `reportDetailYearTally` | This year | | |
| `reportDetailGapLimit` | At most | | |
| `reportDetailGapEvery` | {count, plural, one {every day} other {every {count} days}} | | |
| `reportDetailGapLastLabel` | Last time | | |
| `reportDetailGapLast` | {date} · {count, plural, one {1 day ago} other {{count} days ago}} | | de "vor {count} Tagen" |
| `reportDetailGapOverYear` | over a year ago | | |
| `reportDetailGapLongestLabel` | Longest gap | | de "Längste Lücke" |
| `reportDetailGapLongest` | {count, plural, one {1 day} other {{count} days}} · {span} | span = `ReportLabels.yearSpan` (the year only when it differs) | wraps under the label |
| `reportDetailByWeekday` / `reportDetailByHour` | By weekday / By hour | | de "Nach Uhrzeit" |
| `reportDetailUnderOnePercent` | < 1 % | | |

## 11. Semantics ids (new; no existing id renamed)

Report page: `reportDetailGroupOpen(card, categoryId)` → `report-detail-open-<card>-<categoryId>`; `reportDetailTagOpen(key)` → `report-detail-open-tag-<key>`. The tiles, the trend, the when card, goals, balance, records and months rows keep their ids and gain the tap.

Detail page: `report-detail-title`, `report-detail-nav-<control>` (via `navIdentifier`), `report-detail-body`, `report-detail-show`, `report-detail-show-<measure>`, `report-detail-by`, `report-detail-by-<unit>`, `report-detail-total`, `report-detail-average`, `report-detail-period-<yyyy-mm-dd>`, `report-detail-part-<id>`, `report-detail-show-list`, `report-detail-over-time`, `report-detail-goal-now`, `report-detail-goal-target`, `report-detail-goal-year`, `report-detail-gap-limit` / `-last` / `-longest`, `report-detail-weekday-<1..7>`, `report-detail-hour-<0..23>`, `report-detail-empty`. Headings: the bar title is the level-1 heading (`SettingsAppBar`); the section labels are the kit's.

## 12. What must not move, tolerances, the re-render list

**Must not move** (record §7): with no detail callback every card is pixel-identical; wired, no card's height changes at the template cells except the open group's +48 (§3) and a caption-less chart card's chevron line; the Totals column rule (`_fitFor`), every row's template-measured caption lines (the cue never takes caption width), the Months strip's width, the refold anchor labels, `EndSlackSliver`, "Show less" compensation, the guide's stage.

**New constants.** `ReportMetrics.cueGap = 4` (a cue glyph beside a state glyph or a tile label); `ReportMetrics.detailTemplateCents = 888888`. Everything else reuses `FormMetrics`, `RowMetrics`, `ReportMetrics` names given above.

**Measured** (360 wide, ±1 dp unless pinned): period / weekday / goal-period row 66 · 77.4 · 104 (German 2.0, one line); period row 140 at German 2.0 in a current span (two lines); part row 66 · 77.4 · 104; controls and summary rows 48 · 48 · 94; band 74 · 93 · 142; Totals tile 163.5 × 132 at 1.0; group "Over time" row 48 (52 at German 2.0); every target ≥ 48 × 48. Contrast (tokens): meter `primary` on `rowDivider` 4.97 light / 7.20 dark, on `rowGroup` 6.12 / 9.56; chevron `outline` on `rowGroup` 4.33 / 5.14; caption `onSurfaceVariant` 8.88 / 9.56.

**Risks.** (1) Category-coloured meters fall below 3:1 against the track for some built-ins (holiday 1.58 light, competition 1.74 dark, rest 2.55 light) — as on today's Categories headers; the caption carries every figure. (2) A long Totals label or category name now wraps a line sooner (22–42 dp narrower name line); none did in en/de/ro at 1.0 / 1.3 with the built-ins, untested with user names at 2.0. (3) Android's non-linear 2.0 scale and the device's Roboto may shift a caption line count by one — re-measure on the device. (4) A 53-week list at German 2.0 is ~7 400 dp; lazily built, but scroll restoration on back is a device check. (5) Ro diacritics are outside the render's font check.

**Re-render after the build** (`design-reviewer`): the report page with the detail callback wired and unwired (diff = the cues only) at light/dark 1.0 and German 2.0; the Over time page (whole report, This year) light/dark 1.0, 1.3, German 2.0, 412 × 915; a month by Day (31 rows); one page per measure; the Goal page (weekly, and max gap); the When page; the empty page; an open Categories group before and after "n more" with the finger's row position compared; the guide's stage (unchanged).
