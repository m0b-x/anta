# Note charts — a custom timeframe (S12)

For `docs/note-charts-roadmap.md` §12 (CA–CG, "The surfaces"). Every element is an existing primitive; one primitive gains one parameter (`FormMenuRow.semanticsLabel`, §5). Numbers are `FormMetrics` / `RowMetrics` unless `ChartMetrics` is named; tolerance ±1 dp where no test pins a value. L1–L44 are in `plot.md`, `pages.md`, `sheets.md`, `dates.md`. Renders: the designer's scratch renders of 2026-12-14 (real fonts, light and dark, en/de/ro, 1.0/1.3/2.0, 360 × 780 and 412 × 915, today 13 December 2026), deleted after measuring; the numbers below are theirs.

## 1. Decisions taken by default

| | Decision | Not taken |
| --- | --- | --- |
| **L45** | **The Custom chip is the window line's label**: one `FormChip` holding the window's dates, centred between ◄ and ►. It is CB's Custom chip and CD's line in one control. The five chips stay one run, untouched. | A sixth chip in the row. Measured at 360 and 1.0: the five end at x 290.1 of the 328 dp row (1M, 3M, 6M are 48.7 dp, 1Y and All 48), so a 48 dp sixth needs 56 dp and gets 53.9. It wraps to a second 48 dp run in every language at 1.0 and 1.3, and fits only at 412. A word chip ("Custom" is ≈ 78 dp) wraps everywhere. |
| **L46** | **The line is ◄ · label · ►**, built in the page from two stock `IconButton`s and the chip. There is no today slot: a preset chip is the way back. | `AgendaPeriodNav`. Its today slot means nothing here, and its 17 / 500 title would repeat the bar title's role two rows below it. |
| **L47** | **The label is outlined while a preset is shown and filled (`selected`) while a window is shown**. The five chips are then all outlined. A tap opens the Timeframe sheet on the window shown, also when it is already selected. | A tap on the selected label doing nothing: then the window could not be changed without first picking a preset. |
| **L48** | **The window is written in FC's grammar** (`CheckLabels.range`, the checks' one formatter for a span). As built after the reviews (`ed7c35e8`): a single day in a year other than today's is `yMMMd` ("Sep 24, 2025") — with its weekday it was wider than every template of L50, grew the line by 40 dp at 2.0 and broke inside a word — and the spoken window names the year wherever the label shows one, a day keeping its weekday there. The year shows only where needed. A day, a calendar month and a calendar year are named as such ("Sunday, December 13", "December 2025", "2025"). Any other span is its days, "Nov 13 – Dec 13" or "Dec 13, 2025 – Dec 13, 2026". The text breaks only after the dash, and a one-day window may also break after the weekday's comma. | `dateSpanLabel`: it writes a month as "Dec 1 – Dec 31, 2025". Numeric dates: "13.12.2025" reads as data, not as a period. |
| **L49** | **The label's glyph is `Icons.date_range_rounded` below `RowMetrics.compactLeadingTextScale` (1.6) and absent from it.** This follows that constant's rule: the scale decides, never the label. | Keeping the glyph at 2.0. Measured in German: "28. Sept. 2025" was left alone over an orphaned "–" (three lines, 120 dp), and "Sonntag, 13. De/zember" broke inside a word. |
| **L50** | **The line is as tall as its tallest template at the ambient scale, in every state** (loading, failed, All, no values, any window). It is never as tall as the window shown, so no step, chip or landing of data moves the card. | Sizing the line from the label shown: a day window ("2025") is 48 dp where a cross-year span is 80 at 2.0. |
| **L51** | **The readout at rest names the window's latest value**. That is the value the plot's end mark (L3) and the facts (CG) already read, under the same words "Latest · {date}". When the window holds no value, L9 stands: the readout names the chart's latest. For a preset this is exactly today's behaviour, since a preset's window ends today. | The chart's latest under every window: a 2025 window would sit under a December 2026 number that the plot, its end mark and the facts all contradict. A second caption ("Last in range"): the readout's caption template would have to reserve it, for words the date already carries. |
| **L52** | **The Timeframe sheet is a sub-sheet with Done**, as the Dates sheet is (L31). A shortcut fills From and To and commits nothing. | Committing on a shortcut's tap: one tap fewer, but two ways to commit in one sheet. |
| **L53** | **The shortcuts are six exclusive `FormCheckRow`s under the From–To group**, in CF's order. The row whose window equals the draft is checked; none is checked when no row matches. | Chips: they wrap to between three and six runs in German at 2.0, and no chip says which shortcut the draft equals. Shortcuts above From and To: the rows the thumb uses most would sit furthest from it. |
| **L54** | **From and To open `CalendarDatePickerSheet.pickSingle`**, the app's one day picker. The check editor's Counts from and Until rows use it, with their glyphs. Its bounds are 1 January `NoteChartDates.minYear` to 31 December `maxYear`. | `showDatePicker`: a second date idiom. `pickRange`: CF wants two rows that each say their day. |
| **L55** | **A day in the sheet is `yMMMEd`** ("Tue, Dec 1, 2026"): the weekday tells a week's first day at a glance. | `yMMMd`: one line shorter in German at 2.0 (the rows are 134 dp there), but the week is not visible. |
| **L56** | **The setup's Opens on gains "Custom…", the last item, which opens the Timeframe sheet.** The row's value is the saved window in L48's grammar. Its templates are the five words and the value shown, so a preset row keeps its 48 dp. A long saved window may stack (54 dp in English at 1.0), as the Repeat row does; only the hint caption is below it. Cancel leaves the row as it was. | Every window form as a template: every chart's row would stand stacked at 54 dp. "Custom" with the dates in a caption: a row that grows whatever the window. |
| **L57** | **The word is "Timeframe"** (de `Zeitraum`, ro `Interval`), the Checks' word for the same thing (`calendarCheckTimeframe`). | "Period": the overview's word for its own stepped list. "Range": the chips' internal name, which no screen shows. |

## 2. The chart page — `lib/pages/chart_page.dart`

`_ChartBody`'s column becomes: the chips' `Wrap` (unchanged) · the window line (new) · `SizedBox(height: FormMetrics.bodyTop)` · `_ChartCard` · the rest as built.

```
Weight                                   ✎   ⋮         bar 48
[1M] [3M] [6M] [1Y] [All]                              chips, unchanged (one run at 1.0 / 1.3)
 ‹     [▦ Dec 13, 2025 – Dec 13, 2026]     ›           window line, 48 at 1.0
┌──────────────────────────────────────────────────┐   bodyTop 8, card from y 152
│ 92.5                                       −2.5 │
```

| Element | Primitive · token | Values |
| --- | --- | --- |
| Line | `Padding(EdgeInsets.symmetric(horizontal: ChartMetrics.windowLineInset 4))` › `Row` | spans the page's width, outside the chips' `groupInset` padding, so the ◄ glyph's left edge lines up at x 16 with the first chip (glyph 24 centred in 48 at x 4) |
| ◄ | `IconButton(icon: Icons.chevron_left_rounded, iconSize: FormMetrics.periodNavGlyphSize 24, tooltip: chartTimeframePrevious, onPressed:)` in `AutomationId(chartWindowPrevious)` | default `IconButton` ink: `onSurfaceVariant` (8.1:1 on light `pageGround` #F3EDF7, 10.9:1 on dark #141218); disabled is the stock 38 % `onSurface`, in place, never hidden. Enabled per CE, and disabled before the page has any data |
| ► | the same with `Icons.chevron_right_rounded`, `chartTimeframeNext`, `chartWindowNext` | CE: disabled while the window holds today or a later day, and under All. So it is disabled under every preset |
| Label | `Expanded` › `Center` › `FormCaptionSlot(alignment: Alignment.center, candidates: <templates as the same chip>, child: FormChip(label:, selected: range == custom, onTap: _openTimeframe, glyph: scale < RowMetrics.compactLeadingTextScale ? Icons.date_range_rounded : null))` | the chip as `FormChip` draws it: 14 / 500, `outlineVariant` side when outlined, `secondaryContainer` fill with `onSurface` ink when selected (13:1 light, 6.8:1 dark), radius `chipRadius` 8, `chipPadding` 14, 48 dp target. It wraps inside itself (`singleLine: false`), at most two lines in every measured cell. Width follows the label: 240 dp for "Dec 13, 2025 – Dec 13, 2026" at 1.0, 86 for "2025". The centre stays put, and so do the arrows |
| Templates | built once per (locale, today's year) and kept in the page's `State` | the label shown; `chartRangeSpokenAll`; for each month m of today's year, the span from day 28 of m last year to day 28 of m this year; the seven one-day titles of 22–28 September of today's year. All are written by the label's own helper (§4), so the slot is never shorter than any label it can show |
| Gap to the card | `SizedBox(height: FormMetrics.bodyTop)` | as between the chips and the card today |

**What the label says** (`chartWindowLabel`, §4): the range's window as the view draws it — a preset from its first day to today, All from the first value (with BN's floor) to today, a custom window as it is. Under All before the first data lands, and after a failure with no data, the label is `chartRangeSpokenAll` ("All time"). Loading a preset or a window shows its days at once, since they come from the page's today and the state.

**Taps**: a preset chip as today (clears the cursor, sends `ChartRangeChanged`). The label calls `_openTimeframe()`: a `_sheetOpen` guard against a double tap, then `ChartTimeframeSheet.show(context, initial: <the window shown as a ChartSpan>, appearance: _appearance)`. A span answer sends `ChartRangeChanged(custom, span)` and clears the cursor; `null` changes nothing. ◄ and ► send the stepped span (S11's `ChartSpan.stepped`) as a custom range and clear the cursor. A step from a preset makes the label selected and the presets outlined (CD).

**Calendar appearance**: the page reads `SettingsService.getCalendarAppearance()` as it opens and again each time it is back in front (the week start and the picker's look; the record's §16 DT), never as a sheet opens. A re-read that fails keeps the look read before. If the label is tapped before a read lands, the sheet waits for that one read.

**Measured** (the line; the card's top = 48 bar + chips + line + 8):

| Cell | Chips | Line | Card top (today) |
| --- | --- | --- | --- |
| en / de / ro 1.0, 360 and 412 | 48 | 48 | 152 (104) |
| en / de / ro 1.3, 360 | 48 | 52 | 156 (104) |
| en / de / ro 2.0, 360 | 96 | 80 | 232 (152) |

At 1.0 the card runs from 152 to 533, and four Values rows show under it where five did. At German 2.0 the card (595.4 dp) ends at 827, so its second row of facts is 47 dp below the fold on a 780 dp phone. The plot itself is fully in view. No overflow in any cell.

**States** (the line's geometry is the same in each):

| State | Label | ◄ | ► |
| --- | --- | --- | --- |
| loading, first read | preset or window days; All: "All time" | disabled | disabled |
| a preset, data | its days, outlined | per CE | disabled |
| All, data | first value → today, outlined | disabled | disabled |
| a window, data | its days, selected | per CE | per CE |
| no value at all | the view's window (All: BN's floor); outlined unless custom | disabled | per CE |
| failed | as loading | disabled | disabled |
| re-reading (a refold, an edit) | unchanged | the last drawn data's answer | the same |

**The readout** (L51): `SeriesReadout`'s resting value and caption take the window's facts (`latest`, `latestDay`) where they are non-null, and the chart's latest otherwise. Words, layout, the caption template and the close button are unchanged. The end mark is already the window's latest.

**Semantics**: three sibling nodes in reading order. (1) ◄: a button whose label is its tooltip, and which says disabled. (2) The label: `Semantics(container: true, button: true, selected: range == custom, label: chartTimeframeSpoken(<spoken window>), onTap:, excludeSemantics: true)` in `AutomationId(chartRangeCustom)`, as `_RangeChip` wraps a chip. The spoken window is FC's spoken form: "from 13 December 2025 to 13 December 2026", "December 2025", "2025", "Sunday, 13 December". (3) ►. No live region: a step moves the plot's own sentence, which the plot node already updates (`plot.md` §8), and a live label would also speak on every preset chip. The plot's sentence speaks a window as `chartSpeechOf`'s range: the spoken window for custom, the preset's words otherwise.

## 3. The Timeframe sheet — `lib/widgets/chart_timeframe_sheet.dart` (new)

Shape: **sub-sheet**, `ChartDatesSheet.show`'s modal verbatim (`isScrollControlled`, `useSafeArea`, `pageGround`, `sheetRadius` top corners, `maxHeight` = height × `sheetHeightFactor`), unguarded. It is wrapped in `FormSheetSemanticsRefresh`: it opens a sheet of its own, and from the setup it is opened from a sheet. The signature is `static Future<ChartSpan?> show(BuildContext, {required ChartSpan initial, required CalendarAppearance appearance, DateTime? today})`. It returns `null` on ✕, the barrier and back; `today` is for tests.

```
──── (handle)                                       FormSheetHandle
✕  Timeframe                                 Done   FormSheetHeader · 48
┌──────────────────────────────────────────────┐
│ ↦  From                    Tue, Dec 1, 2026 › │   FormPickerRow · 48
│ ⇥  To                     Thu, Dec 31, 2026 › │
└──────────────────────────────────────────────┘   groupGap
┌──────────────────────────────────────────────┐
│ This week                                    │   FormCheckRow exclusive · 48
│ Last week                                    │
│ This month                                 ✓ │   w500 + check when the draft equals it
│ Last month · This year · Last year           │
└──────────────────────────────────────────────┘
```

| Element | Primitive · tokens | Values |
| --- | --- | --- |
| Header | `FormSheetHandle`, `FormSheetHeader(leadingIcon: Icons.close_rounded, leadingTooltip: cancel, leadingIdentifier: chartTimeframeClose, title: chartTimeframe, trailingInset: FormMetrics.headerActionInset, trailing: FormHeaderTextButton(label: eventDescriptionDone, identifier: chartTimeframeDone), scrolled: <hairline>)` | Done is always enabled (CF: there is no error state) and returns the draft, also when it is unchanged |
| Body | `SingleChildScrollView`, padding `groupInset` 16 · `bodyTop` 8 · 16 · `bodyBottom` 24 + max(`viewInsets`, `viewPadding`) bottom, read through `MediaQuery` | `Flexible` under the header |
| Days group | `FormRowGroup` [From, To] | |
| From | `ValueChangeHighlight(value: draft.first, child: FormPickerRow(glyph: Icons.start_rounded, label: fromDate, value: yMMMEd(first), valueTemplates: _dayTemplates, onTap: _pickFrom, identifier: chartTimeframeFrom))` | `_pickFrom`: the `_sheetOpen` guard, then `CalendarDatePickerSheet.pickSingle(initialDate: first, firstDate: DateTime.utc(NoteChartDates.minYear, 1, 1), lastDate: DateTime.utc(NoteChartDates.maxYear, 12, 31), appearance:)`. A day after To moves To to it (CF) |
| To | the same with `Icons.keyboard_tab_rounded`, `toDate`, `chartTimeframeTo` | a day before From moves From to it |
| Day templates | `_dayTemplates`: `yMMMEd` of days `ChartMetrics.dayTemplateFirst` 22 to 28 of each month of the From's year | 84 strings, one layout pass per sheet: every weekday with a two-digit day under every month's abbreviation, so a shortcut never changes a row's height |
| Shortcuts | `FormRowGroup(trailingGap: false)` of six `FormCheckRow(label:, checked: draft == shortcut(today, weekStart), exclusive: true, onChanged: _apply, identifier: chartTimeframeShortcut(s))` | order: this week, last week, this month, last month, this year, last year. `weekStart` is `appearance.weekStart.weekday`. `_apply` sets both days; From and To flash their `ValueChangeHighlight` where the day changed. No glyph, plain divider indent |

- **Opening**: the draft is `initial` — on the page the window shown, in the setup the saved window or else the opening preset's window as of today. So the matching shortcut, if any, is already checked.
- **Selected** (L53): `FormCheckRow(exclusive)`'s check `check_rounded` 20 in `primary` and its label at w500; the node is checked in a mutually exclusive group. TalkBack hears "This month, checked".
- **Measured** at 360 × 780: at 1.0 the sheet is content-tall, 510 dp (top at y 270), with From at 348 and the shortcuts from 463 to 756. At 412 × 915 it is 510 dp (top at 405). At 1.3 the rows stay 48 in en and de; in ro the day rows stack to 66 and the sheet grows to 546. At 2.0 the day rows stack and wrap ("Do., 31. Dez. / 2026") to 134 dp each in all three languages. Shortcut rows are 53 dp each, or 66 in Romanian, where "Săptămâna aceasta" takes two lines. The sheet then stands at its 717.6 clamp. In English and German its whole content fits unscrolled down to 756. In Romanian the body scrolls, with the last shortcut 44 dp below the fold. No overflow in any cell.
- There is no text field and no keyboard; the body still pads by the larger inset, and the sheet joins `sheet_bottom_clearance_test.dart`.
- The title is one short word in all three languages, so the header needs no `stackTitleAtLargeText` (German 2.0: "Zeitraum" stands whole between ✕ and "Fertig").

## 4. Words in code — `lib/widgets/charts/chart_words.dart`

- `chartWindowLabel(AppLocalizations, ChartSpan, {required int today})`: `CheckLabels(l10n, categories: const []).range(first, last, today:)`. When `first == last`, the first no-break space after a comma becomes a plain space (L48). The page's line, its templates and the setup's value all use it.
- `chartWindowSpoken(AppLocalizations, ChartSpan)`: FC's spoken form. Today it is `CheckLabels._rangeSpoken`; S12 makes it public as `rangeSpoken`, unchanged.
- `chartRangeShort` and `chartRangeSpoken` keep their five cases. `ChartRange.custom` is never passed to them: its words are the two helpers above, and each `switch` throws or asserts for it, so no surface writes a word for a window by accident.
- `chartSpeechOf` takes the spoken range as a string (the preset's words, or `chartWindowSpoken`).

## 5. Setup — `lib/widgets/chart_setup_sheet.dart`

The `FormMenuRow<ChartRange>` at `:651–670` keeps its place, glyph, label and id. Nothing else in the group moves.

| Element | Values |
| --- | --- |
| Items | the five as today (`chartRangeSpoken…`), then `FormMenuItem(value: ChartRange.custom, label: chartRangeCustomItem, identifier: chartSetupRangeCustom)` |
| Value | a preset: `chartRangeShort` as today; custom: `chartWindowLabel(_span)` |
| `valueTemplates` | the five short words, plus the custom value while one is held |
| `semanticsLabel` (new) | `"$chartOpensOn, <spoken>"`: the preset's `chartRangeSpoken…` ("1 year", where today the row says "1Y"), or `chartWindowSpoken`. A screen reader never meets the drawn dash |
| `onSelected` | a preset sets `_range` and drops `_span`. Custom: `_blur()`, then the `_sheetOpen` guard, then `ChartTimeframeSheet.show(initial: _span ?? <the window _range covers today>, appearance:)`. A span sets `_range = custom` and `_span` and marks the form dirty; `null` leaves `_range` and `_span` as they were, a preset or an older window alike |
| Appearance | a seam beside `countDates`: `Future<CalendarAppearance> Function() calendarAppearance`, wired to `SettingsService.getCalendarAppearance` |

**`FormMenuRow.semanticsLabel`** (`lib/widgets/form_rows/picker_rows.dart`): `String?`, forwarded to the `FormPickerRow` it builds (`semanticsLabel:`). Null keeps today's node bit for bit; `form_rows_test.dart` pins both cases.

**Measured** heights of Opens on (the switch row and Dates unchanged above it):

| Value | en / de / ro 1.0 | 1.3 | 2.0 |
| --- | --- | --- | --- |
| a preset | 48 | 48 | 52 (ro 94, as today) |
| "Dec 7 – 13" | 48 | 48 (ro 66) | 94 |
| "Dec 13, 2025 – Dec 13, 2026" | 54 (412: 48) | 92 | 134 |

## 6. `SemanticsIds`

Page: `chartRangeCustom` `chart-range-custom` (the label: CB's Custom chip; it is the label, so there is no separate label id) · `chartWindowPrevious` `chart-window-previous` · `chartWindowNext` `chart-window-next`.
Sheet: `chartTimeframeClose` `chart-timeframe-close` · `chartTimeframeDone` `chart-timeframe-done` · `chartTimeframeFrom` `chart-timeframe-from` · `chartTimeframeTo` `chart-timeframe-to` · `chartTimeframeShortcut(s)` `chart-timeframe-this-week` · `-last-week` · `-this-month` · `-last-month` · `-this-year` · `-last-year`.
Setup: `chartSetupRangeCustom` `chart-setup-range-custom` (the menu item).
The date picker's own ids are the calendar's (`calendar-ui`); the charts flow reaches a day through them.

## 7. Strings

The words match the app's existing ones for the same idea: the overview's This week / This month, the report's Last week / month / year, and the day list's This year. They are kept as chart keys, so a change of tone there does not move a chart. `fromDate`, `toDate`, `cancel`, `eventDescriptionDone` and `chartRangeSpokenAll` are reused.

| Key | en | de | ro |
| --- | --- | --- | --- |
| `chartTimeframe` | Timeframe | Zeitraum | Interval |
| `chartTimeframeSpoken(window)` | Timeframe, {window} | Zeitraum, {window} | Interval, {window} |
| `chartTimeframePrevious` | Previous timeframe | Voriger Zeitraum | Intervalul anterior |
| `chartTimeframeNext` | Next timeframe | Nächster Zeitraum | Intervalul următor |
| `chartTimeframeThisWeek` | This week | Diese Woche | Săptămâna aceasta |
| `chartTimeframeLastWeek` | Last week | Letzte Woche | Săptămâna trecută |
| `chartTimeframeThisMonth` | This month | Dieser Monat | Luna aceasta |
| `chartTimeframeLastMonth` | Last month | Letzter Monat | Luna trecută |
| `chartTimeframeThisYear` | This year | Dieses Jahr | Anul acesta |
| `chartTimeframeLastYear` | Last year | Letztes Jahr | Anul trecut |
| `chartRangeCustomItem` | Custom… | Eigener Zeitraum … | Interval personalizat… |

`{window}` is FC's spoken form ("from 13 December 2025 to 13 December 2026"). The `@` description says so, and says that it starts lower-case in all three languages ("vom … bis …", "de la … până la …").

## 8. New constants

`ChartMetrics.windowLineInset` 4 (the line's side padding: the ◄ glyph meets the chips' 16 dp edge) · `ChartMetrics.dayTemplateFirst` 22 (the first of the seven template days). `RowMetrics.compactLeadingTextScale` and `FormMetrics.periodNavGlyphSize` are read as they are. No new `FormMetrics`.

## 9. Tests S12 ships with

- **Chart page** (`chart_page_test.dart`):
  - The chip row's five rects are unchanged, and the label's rect is the line's middle.
  - The line's rect and the card's top are equal across: loading → data; 1M → All → a one-day window → a cross-year window; ◄ steps; a failure. This holds at 1.0, at 1.3 and at German 2.0.
  - The label is outlined under each preset and selected under a window; every preset chip is unselected then.
  - A tap on the label opens the sheet once on a double tap, on the window shown; a span answer sends `ChartRangeChanged(custom, span)` and clears the cursor; `null` sends nothing.
  - ◄ / ► follow CE's stops (All both off; a preset ► off; no value ◄ off; before data both off), disabled in place.
  - A step from 1Y selects the label.
  - The readout at rest under a past window shows the window's last value and its date; under a window with none, the chart's latest (L9); under each preset, the same number as today.
  - The label's node is a button with `selected` and the spoken window; the three nodes are siblings in order.
  - The glyph is present at 1.3 and absent at 2.0.
  - German and Romanian at 2.0 on 360 × 780: no overflow, no cut label (`text_cuts.dart`), every target ≥ 48 dp.
  - 412 × 915: the line is 48.
- **Timeframe sheet** (`test/widgets/chart_timeframe_sheet_test.dart`, `event_look_sheet_test.dart`'s shape, `today: DateTime(2026, 12, 13)`):
  - Done returns the draft; ✕, the barrier and back return `null`.
  - Each shortcut fills both days on Monday and Sunday week starts, and its row is then the only one checked; a draft matching none checks none.
  - From after To moves To; To before From moves From.
  - The day rows' rects are identical across every shortcut, at 1.0 and German 2.0.
  - The picker opens once on a double tap, with the bounds above.
  - German and Romanian at 2.0 on 360 × 780: no overflow, no cut label, every target ≥ 48 dp.
  - The shortcuts are one mutually exclusive group.
- **Setup**: Custom… opens the sheet on the saved window or on the preset's window; a span sets the row's value and marks the form dirty; cancel keeps a preset and keeps an older window; a preset row stays 48 dp at 1.0 with the new templates; `semanticsLabel` speaks "Opens on, 1 year".
- **`form_rows_test.dart`**: `FormMenuRow.semanticsLabel` null and set.
- **Clearance**: `sheet_bottom_clearance_test.dart` gains the Timeframe sheet.
- **Goldens**: `chart_page_golden_test.dart`'s three cells change (the line); re-record them in S12, never before.
- **Design reviewer** re-renders:
  - the page top: light and dark × 1.0 / 1.3 / 2.0, de and ro at 2.0, 412;
  - the page under a preset, a past window (selected label, ► on), All, loading and no value;
  - the sheet in the same matrix, with a shortcut checked and with none;
  - the setup group with a preset and with a cross-year window.

  Measures, ±1 dp: line 48 / 52 / 80; card top 152 / 156 / 232; the ◄ glyph's left edge at x 16; sheet 510 dp at 1.0; day rows 48 at 1.0 and 134 at German 2.0; Opens on 48 under a preset at 1.0.
- **For the device** (`qa screenshot`, not renders): TalkBack's reading of the label and of a step; Android's non-linear 200 % (≈ 1.8) against the 1.6 glyph cut; the picker opened over the sheet from the setup.

## 10. Must not change

The five chips: order, ids, words, `rangeChipMinWidth` 48, one run at 1.0 and 1.3 on 360, and their rects. The card, the plot, the facts, the notices and Values as in `pages.md` / `plot.md`; the only change is L51, and it changes nothing for a preset. The setup's other rows, their order, ids and heights (`dates.md` §8). `FormChip`, `FormCaptionSlot`, `FormCheckRow`, `FormPickerRow` and `CalendarDatePickerSheet` unchanged; `FormMenuRow` gains only `semanticsLabel`. `CheckLabels.range`'s output is unchanged; its spoken twin only becomes public.
