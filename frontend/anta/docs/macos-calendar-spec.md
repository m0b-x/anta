# ANTA for macOS — W4, the Calendar page's visual spec (2026-12-26)

The numbers of `docs/macos-calendar.md` §4, for C1–C12 of that record, from real-font renders of the page as it sits in the Mac's window today and of a prototype on the app's own tokens. Everything here holds while `MacLayout.active` is true and for nothing else: a constant that has a phone value becomes a getter that answers by layout, and a constant that exists only here goes into the new `CalendarCellMetrics` or into `ShellMetrics`. Lengths are logical pixels. Tolerance is ±1 unless a line says otherwise; text widths are ±10 % (the system font is up to 10 % wider than Roboto). Zoom is `TextZoom`, 0.85 to 2.0; "fixed" means the same at every zoom, "clamped" means the text's scale stops at `AppBarMetrics.titleMaxTextScale`, 1.34.

From the top: one toolbar of 52 across the whole page; under it, side by side, the grid's column (header 44, weekday row 24, then the grid to the window's bottom edge) and the day column, 320. The opt-in row of filter chips keeps its place: over the header, in the grid's column. New constants are written **bold**; `CalendarCellMetrics` is a new file, `lib/constants/calendar_cell_metrics.dart`. The one new primitive is the event chip of a cell (§5).

## 1. The toolbar

One bar over both columns, not one per column: at 700 with the sidebar folded the grid's 380 leaves 241 beside the window's buttons, the whole page leaves 561. Nothing in it moves when the day column is put away.

| Element | Token | Value | Constant (file) |
| --- | --- | --- | --- |
| Bar | ground `surface`, no scroll tint, no line under it | 52 high, fixed | `AppBarMetrics.toolbarHeight` |
| Side padding | — | start 22, or `ToolbarEnds`' reserved start when the sidebar is folded (127 at 700); end 12 | `ShellMetrics.toolbarDetailPadding` |
| Title | 15 / w600 `onSurface`, plain text (no menu, no target) | one line, whole or absent, never cut; clamped | `AppBarMetrics.titleFontSize`, `titleFontWeight` |
| Format switch | `SegmentedButton<CalendarFormat>`, stock colours and outline, no selected icon; label 12 / w500 | 28 high, label padding 10 each side, equal segments; clamped | **`ShellMetrics.toolbarSwitchLabelSize`** 12, **`toolbarSwitchPadding`** 10; height by `VisualDensity(vertical: -3)` with `shrinkWrap` (the widget ignores `minimumSize`) |
| Switch's place | — | centred in the bar; pushed towards the start when the trailing group needs the room, 12 kept on both sides | `NavigationToolbar.middleSpacing` 12 |
| Saved filters | `bookmarks_outlined` `onSurfaceVariant` | 28 × 28, glyph 18, fixed | `ShellMetrics.toolbarButtonSize`, `AppBarMetrics.glyphSize` |
| Filter | `filter_alt_outlined`; with a filter on `filter_alt_rounded` and `Badge.count` | the same; badge offset (8, −7), so that the glyph stays readable | **`ShellMetrics.toolbarBadgeOffset`** |
| More | `more_vert` | the same; 4 between the three, 8 either side of the add button | `ShellMetrics.toolbarDetailGap`, **`toolbarActionGap`** 8 |
| Add button | `FilledButton`, stadium, colours of `calendarAddFabColors`; `add_rounded` 16, label 12 / w600 | 28 high; padding 8 before, 12 after; glyph–label gap 4 | **`ShellMetrics.toolbarAddGlyph`** 16, **`toolbarAddPadding`** |
| Its label and width | `addEvent`, or the picked day (`MMMd`) while the grid has no cell for it (C40); in full the day is in the tooltip (C38) | as wide as its words, or 28 × 28 with the glyph alone. Picking a day moves nothing | measured once per locale and scale |
| Disabled (no day) | stock disabled colours | as it stands | — |
| Day column's toggle | the sidebar's glyph mirrored (window with its trailing column), `onSurfaceVariant`, no ground | 28 × 28, glyph 18, 12 from the edge; the same glyph in both states | the painter of `SidebarToggleButton`, given a side |

- **What gives way**, by one sum of measured widths, in this order: (1) the switch leaves the centre; (2) the add button drops its words and keeps the glyph (C38); (3) the title goes; (4) Saved filters moves into More, as its first entry with its glyph and its words. Filter, More, the switch's words and the toggle never go.
- In the system's font, at 700 × 480 with the sidebar folded: `en` keeps everything at 1.0, `de` and `ro` drop the words; from 1.15 `en` drops them too, and the title goes in `ro`, in `de` from 1.3. At 1000 `de` and `ro` drop the words from 1.3; at 1280 nothing goes. The suites' font is a little narrower and keeps some of it longer.
- **Semantics.** Title: header, level 1. Switch: the ids `calendar-format-month`, `-two-weeks`, `-week` on the segments' labels (they leave the title menu, which the Mac does not draw). Add: label `addEvent` with the spoken long date, id `calendar-add-event`; its tooltip says the same and is not spoken. Toggle: tooltip `menuHideDayColumn` or `menuShowDayColumn` by state, `toggled` in the semantics, new id `calendar-day-column-toggle`. Kept: `calendar-saved-filters-open`, `calendar-filter-open`, `calendar-more`.
- Buttons' hover, pressed and focus states are the toolbar's of the notes and editor specs. A filled button has no focus line from the theme yet: it takes a 2 px line in `onSurface`, 2 outside its edge.

## 2. The header above the grid

| Element | Token | Value | Constant (file) |
| --- | --- | --- | --- |
| Row | ground `surface`, no line | 44 high, fixed; padding start 14, end 12 | **`ShellMetrics.calendarHeaderHeight`** 44, **`calendarHeaderPadding`** |
| Month's title | `titleLarge` 22 / w600 `onSurface`, one weight for month and year; `DateFormat.yMMMM` | text starts at 22, under the page's title; clamped, one line | **`calendarHeaderTitleSize`** 22 |
| Its short form | `DateFormat.yMMM` ("Dez. 2026") | in use for all twelve months when the year's longest full name does not fit, so paging never swaps the form | — |
| Its target | `InkWell` in `FocusRing`, one target for text and glyph; `arrow_drop_down_rounded` 18 `onSurfaceVariant`, 2 after the text | 36 high, padding 8, radius 6 | `ShellMetrics.toolbarButtonRadius` |
| Month's net ("Δ …"), when the phone shows it | `bodySmall` / w600 in its present colours | 8 after the title; the first thing to go when room is short | — |
| Arrows | `chevron_left_rounded`, `chevron_right_rounded` `onSurfaceVariant` | 28 × 28, glyph 18 | `ShellMetrics.toolbarButtonSize` |
| Today | `OutlinedButton`, stadium, label 12 / w500 `onSurface` | 28 high, padding 12; between the arrows, 4 either side; clamped | `ShellMetrics.toolbarDetailGap` |
| Weekday row | 11 / w600 `onSurfaceVariant`, `DateFormat.E` through `CalendarDaysOfWeek` | 24 high; over titles at the end of the column, 10 from its edge, above the numbers; over bars centred; clamped | **`CalendarCellMetrics.weekdayRowHeight`** 24, **`weekdayTextSize`** 11 |
| Week numbers, when on | 11 / w400 `onSurfaceVariant` | a column of 28 before the seven, the number on the day numbers' line, the cells' hairlines on its top and end | **`CalendarCellMetrics.weekNumberWidth`** 28 |

The order is title, room, ‹, Today, ›. With titles the group ends 12 from the grid's edge, as the toolbar does. At 700 the full name fits at 1.0 and the short form stands from 1.3. Today stays enabled on today's page.

**Semantics.** Title: button, label the month and year, tooltip `monthYearPickerTitle`, heading level 2, id `calendar-month-title`. Today: tooltip `goToToday`, id `calendar-today`. Arrows: tooltips `previous` and `next`, new ids `calendar-previous`, `calendar-next`.

## 3. When a cell takes titles

A page draws titles or bars in all its cells, never both.

- **Width:** ≥ 60 at 1.0, 78 at 1.3, 80.4 clamped (**`CalendarCellMetrics.titleMinWidth(scale)`**). The title then gets 40 at 1.0, five to seven letters: "Leg day" and "Haircut" whole, "Long …" cut. 1280 × 800 gives 103, 1000 × 800 with the sidebar 63 and so bars from 1.3; 700 with the day column 54 and so bars, without it 100.
- **Row's height:** ≥ 67 at 1.0, 75 at 1.3, 77 clamped (**`titleMinRowHeight(scale)`**): the number's zone, one title and "+N more".

The row's height is judged on six rows in Month, two in 2 Weeks and one in Week, whatever the month shown, so turning a page never turns titles into bars. Hence at 480 high Month always draws bars; 2 Weeks and Week draw titles when they are wide enough.

Titles that fit, at 1.0:

| Format, window height | Row | Titles, and with a "+N more" line |
| --- | --- | --- |
| Month, 5 weeks, 800 | 136 | 5; 4 and more. With a holiday 4; 3 and more |
| Month, 6 weeks, 800 | 113 | 4; 3 and more. With a holiday 3; 2 and more |
| 2 Weeks, 800 / 480 | 340 / 180 | 15 / 7; one fewer with more |
| Week, 800 / 480 | 680 / 360 | all in practice / 16 |

The cap is four in Month (**`CalendarCellMetrics.monthTitleCap`**), and five where the fifth is the last and fits; 2 Weeks and Week show as many as fit. When a row is short the titles go from the end into "+N more"; the number, the holiday's line and the bottom bars stay. "+N more" may stand with no title over it. The bars go where it, or a day's only title, has no room over them.

## 4. A cell with titles

All text in a cell is clamped. `line` = ceil(11 × scale × 1.3): 15 at 1.0, 19 at 1.3, 20 clamped.

| Element | Token | Value | Constant in `CalendarCellMetrics` |
| --- | --- | --- | --- |
| Hairlines | `rowDivider`, 1 | each cell's top and start edge; none at the first column's start | `ShellMetrics.columnHairline` |
| Number | 13, w500 `onSurface`; w700 for today, the selected day and strong fasting | in a box 24 high, at least 24 wide, 4 from the top and the end, centred in it; its scale stops at 1.15, past which two digits touch today's ring | **`numberSize`** 13, **`numberMaxTextScale`** 1.15, **`numberBox`** 24, **`inset`** 4 |
| First line | — | 29 from the cell's top | **`contentTop`** 29 |
| Content's start | — | 4; 7 with the `line` rail, 12 with the `dot` rail, in every cell of the page | **`inset`**, **`insetLineRail`**, **`insetDotRail`** |
| Holiday | 11 / w400 `tertiary`, `PublicHolidays.labelOf` | a line of its own, first; `line` high, 2 under it, 6 further in; ellipsis, tooltip the full name | **`textSize`** 11, **`textInset`** 6 |
| Chip | §5 | `line` + 3 high: 18, 22, 23; 2 between chips | **`chipPadding`**, **`chipGap`** 2 |
| "+N more" | 11 / w500 `onSurfaceVariant`, a new string worded as `categoriesMore` is (en "+{count} more", de "+{count} weitere", ro "+încă {count}") | `line` high, 6 further in; events only. When the words do not fit it reads "+N", never cut | — |
| Fasting as a bar, the day's money | the phone's 3 px bars, at most two | at the cell's bottom, 4 up, 1.5 apart; each takes 4.5 of the titles' room | `CalendarDayBars` |

| State | Number | Cell |
| --- | --- | --- |
| Plain | `onSurface` | nothing; hover `onSurface` 4 % on the selection's shape, under its wash |
| Weekend highlight, strong fasting | the phone's colour for each | nothing |
| Today, `tonal` | `accent` w700 on a 24 disc of `accent` 16 % | nothing |
| Today, `ring` | `accent` w700 in a 24 ring, 1.6 | nothing |
| Today, `filled` | w700 on a full 24 disc of `accent`: white where it reaches 4.5 : 1 there, else black | nothing |
| Selected | `onSurface` w700, no disc | wash `accent` 9 %, line 1 in `accent`, inside a margin of 1.5, radius 6. With the keys on the grid: wash 16 % on a day without a tint, line 2 in `primary` |
| Today and selected | as today | as selected: both show |
| Outside the month | `onSurface` 65 % | a wash, a stripe or a chip's ground at the phone's 35 %; every text at 65 % (35 % is 2.2 : 1) |

`accent` is the user's accent, else `primary`; the selection's line takes it through `MarkerContrast.atLeast`. So does every number in a colour of its own, today's `tonal` and `ring`, the weekend's and a strong fast's, at 4.5 : 1 on what lies under it, the disc, the selection and the day's wash. **`cellMargin`** 1.5, **`cellRadius`** 6, **`selectedWash`** 0.09, **`focusedWash`** 0.16, **`outsideTextAlpha`** 0.65.

**Tints and the rail.** The day's wash, edge stripe and outline keep their colours and strengths on the shape above (margin 1.5, radius 6), under the selection's wash; the page's cell style (`solid`, `fade`, `outline`) carries over. On a cell with a wash the holiday's line, a missed title and "+N more" are written in `onSurface`: in their own colours they fall to 3.8 : 1 in light and 4.2 : 1 in dark. The `line` rail stands 1.5 from the start, 5.5 from the top, as tall as the row less 12 and never more than **`railMaxHeight`** 120; the `dot` rail stands at its 5. An event the rail draws is named as a title too, and counted by "+N more" (default R). The weekend's bar is not drawn in a cell with titles.

## 5. The event chip

Radius 4, padding 4, a stripe 3 × 12 of radius 1.5, 4, then the title: 11 / w500 `onSurface`, one line, ellipsis, 4 clear of the chip's end. Stripe colour = the bar's rule (`colorValue`, else the category's). The order is the day column's, `EventAgenda.compareWithinDay`. Constants: **`chipRadius`** 4, **`stripeWidth`** 3, **`stripeHeight`** 12, **`stripeGap`** 4.

| Kind | Stripe | Ground | Title |
| --- | --- | --- | --- |
| All-day | solid, with `MarkerContrast.outlineFor` | the stripe's colour, 18 % (**`allDayGround`**), and 10 % on a cell with a wash (**`allDayGroundOnTint`**) | `onSurface` |
| Timed | the same | none | `onSurface`; no time in the cell |
| Missed, shown faded | 35 % | half of what it was | struck, `onSurfaceVariant` |
| Missed, set to hidden | — | — | no chip, and not counted |
| Partner's, look `outlined` | hollow, a 1 px line in `MarkerContrast.atLeast` | none; all-day a 1 px outline in that colour | `onSurface` |
| Partner's, looks `avatar` and `plain` | as mine | as mine | `onSurface` |
| Hover / pressed | — | `onSurface` 8 % / 10 % over it | — |
| Its popover is open | — | a 1.5 px line in the stripe's colour, 3 : 1 on the cell and on the chip's own ground (`atLeastOnAll`) | — |

Contrast, light / dark: a title on the worst ground 12.1 / 9.3, on the focused day 9.8 / 6.5, on the strongest wash of the selected day at least 4.5, and under the pointer there 4.5 / 3.5, the one exception; missed 7.7 / 9.1; holiday 6.2 / 10.9; "+N more" 8.9 / 10.9; outside text on a chip 5.1 / 6.4; the selection's line 6.1 / 10.9. A stripe may fall under 3 : 1 (yellow 1.3, with its hairline; light green 2.4): it repeats what the title and the category say and is never the only carrier. The all-day ground is 1.1 to 1.5 : 1 against `surface`; all-day or timed is also in the tooltip and the spoken label.

**Target.** The whole width, `line` + 3 high plus the gap: 20 at 1.0, under the Mac's 28. Declared exception: the same event is a full card in the day column. "+N more", 15 high, is one too: a click on the day does the same while the column is there. Tooltip after `ShellMetrics.tooltipWait`: the title, then its time or "All day", then whose it is where it is a partner's.

## 6. A cell with bars

Under §3's limits, the phone's cell and bars, whole: centred number, filled selected disc, `maxDayBars`, the dots style, no hairlines. It is laid out in the phone's row height (62 for three bars, 63 once "+N" has grown with the text) at the top of the taller row, all of which is the day to a click. A row lower than that (60 in a six-week Month at 480) draws as many bars as its strip holds. The grid's text is clamped here too: unclamped at 2.0 "+4" pushes the bars into the number's disc. Focus: a 2 px `primary` line round the 62, radius 8.

## 7. The frame and the day column

| Element | Token | Value |
| --- | --- | --- |
| Toolbar, header, grid | `surface` | the grid runs to its column's edges and to the window's bottom |
| Day column | `pageGround` | 320 with its line, `ShellMetrics.dayColumnWidth`; no gap |
| Its edges | `rowDivider`, 1 | at its start from the toolbar down, and on top (in dark the two grounds are the same) |
| Mode switch | the toolbar's switch: 28 high, 12 / w500 | insets 16, 8, 16, 0. No expand button and no room kept for it; its icons still take over when a label does not fit, also 28 high |
| Header row, cards | the phone's; a card's text is the window's other rows' (C39) | title `RowMetrics.titleFontSize` / w500, the lines under it `secondLineFontSize`; the tail is 16 (`AppSpacing.lg`) in place of `AppSpacing.fabClearance` |
| Nothing on the day, or ahead | `ColumnEmptyState`: glyph `outline`, text `onSurfaceVariant` | glyph 40, 12 under it the text at 13, 4 under that the hint at 11.5, where there is one; 32 kept on every side |

Hidden, the grid takes the whole width; the toolbar does not move.

## 8. An event's popover

| Element | Value | Constant |
| --- | --- | --- |
| Width | 320, fixed | `ShellMetrics.popoverWidth` |
| Shape | radius 14, line 1 `outlineVariant`, in dark `outline`, where its ground is the page's and no shadow shows; ground `pageGround`, elevation 3 (a menu's), no arrow | `popoverRadius`, `panelEdge`, `AppTheme.menuElevation` |
| Gap to what was clicked | 8 | **`ShellMetrics.popoverGap`** |
| Side | after the anchor; before it when 336 is not free there; when neither side has it, the side with more room, the start one for a tie, moved in until it is 8 from the window's edge | **`popoverWindowMargin`** 8 |
| Height | its content's, at most the window less 16; the body scrolls, its scrollbar 8 clear of the corners. Its top is 20 over the anchor's, moved up until it is 8 from the bottom, and under the title bar where it reaches in under the window's own buttons | **`popoverScrollbarInset`** 8 |
| What it belongs to | while it is open a line of 1.5 in the event's colour round the chip, card, block or all-day chip it was opened from, 3 : 1 on what lies on either side; 1.5 wider than its own outline round a partner's in the Outlined look | `openStroke`, `EventAnchor` |
| Barrier, motion | no scrim; a click outside closes it and does nothing else; Esc closes it. A fade of 150 ms, none under reduced motion | `ShellMetrics.panelFade` |
| A message meanwhile | beside it, in the wider part of the pages, where it reaches down to the message's place, and there it stays | `ShellMetrics.snackbarRoom` 80 |

The anchor is the clicked chip or card. Content: the phone's details sheet with its own header, rows and order; a value takes the lines it needs, and a date is never broken. Against the panel a form opens in: 320 to 480 wide, radius 14 to 16, beside its anchor and not centred, no scrim to 32 %. Heights measured at 1.0: 405 for a one-time event, 569 to 682 for a tracked repeating one, so that from the grid's middle row down the card stands on the window's bottom and its header far over the chip. Semantics: a route named by the sheet's title, focus on its close button, which shows it only to who uses the keys, and back to the chip or card on closing.

## 9. Pointer, keys, semantics of the grid

- **Hand** over a chip, "+N more" (hover `onSurface` 8 %, radius 4) and the month's title (hover 8 %). **Arrow** over a cell, a holiday's line, every button and the switch. A cell keeps its hover while the pointer is on one of its chips.
- "+N more" selects the day and, when the day column is hidden, shows it.
- The grid is one stop for Tab; the focus line stands on the selected day only, and only while the keyboard brought the keys (as `FocusRing`).
- `table_calendar` speaks a day's content as its date alone (`excludeSemantics`), so the holiday's line, the chips and "+N more" are built in `markerBuilder`. Each chip is a button: title, time or all day, missed, whose it is; id `calendar-title-<eventId>-<yyyy-mm-dd>`. "+N more": a button, id `calendar-more-events-<yyyy-mm-dd>`. The holiday, the rail and the bottom bars speak as the phone's strip does. The selected day is `selected`.

## 10. What stays

The phone at every size, and every other surface that draws the phone's cell: the date picker, the agenda's month, the appearance preview, the guide. The stored settings and their meaning; `maxDayBars` speaks of bars only. The day panel's modes, header row and cards; the details sheet's rows. Saved filters and Filter as two controls. The palette, `SurfaceRoles`, every existing identifier. One filled button in the window; nothing docked at its bottom edge.

## 11. Lettered defaults

Each was taken as drawn by the lead on 2026-12-26 and can be reversed on its own; the owner overrules any with its letter. R was taken against the first draft, from the render with the rail on: a tracked day showed a line and named nothing.

| | Taken | The alternative |
| --- | --- | --- |
| A | One toolbar over both columns | one per column: 241 at 700 holds the switch and one button |
| B | The switch centred in the bar | centred over the grid: it would move with the day column |
| C | The add button's width fixed per locale; since C38 its words are the same on every day | as wide as its label: the group moves with each day picked |
| D | Saved filters is the first into More | Filter: its badge is the page's one sign that events are hidden |
| E | Month's title 22 / w600 in one weight | bold month, regular year |
| F | Titles from a cell of 60 | from 84: whole titles more often, but bars at 1000 × 800 |
| G | Four titles at most in Month only | in all three formats: "+2 more" over an empty column |
| H | No weekend bar beside titles | a grey bar in every weekend cell |
| I | Bars keep the phone's filled selected day | the tinted cell in both looks |
| J | Text outside the month at 65 % | the phone's 35 % |
| K | Selected line 1, focused 2 with a deeper wash where the day has no tint | 1.5 for both |
| L | The day column's switch as the toolbar's, 28 / 12 | the phone's 32 / 14 |
| M | The popover without an arrow | an arrow at the anchor, a shape the app does not draw |
| N | The details sheet's own header, 52, in the popover | one of 40, as the mock had |
| O | "+N more" shows a hidden day column | it only selects the day |
| P | No time in a chip; it is in the tooltip | the time after the title in 2 Weeks and Week |
| Q | A popover with no free side covers part of its anchor | the centred panel in that case |
| R | An event the day rail draws is also named as a title | the rail alone, as on the phone, where a bar would repeat it |
