# ANTA for macOS — W6, the visual spec of Overview, Report, Checks and Linked views (2027-01-01)

Three calendar pages and one pane, for P15 and P19 of `docs/macos-program.md` and their rows of its §5.8, from real-font renders of the pages as the Mac's window shows them today and of a prototype on the app's own tokens. Everything here holds while `MacLayout.active` is true and for nothing else: a constant with a phone value becomes a getter that answers by layout. Lengths are logical pixels, tolerance ±1 unless a line says otherwise; text widths ±10 % (the system font is up to 10 % wider than Roboto). Zoom is `TextZoom`, 0.85 to 2.0; "clamped" means the text's scale stops at `ShellMetrics.toolbarMaxTextScale`, 1.34. New constants are **bold**, with their file. It builds on the specs of the Calendar page, the notes list, the forms and popovers (W5), Charts (W8) and Settings (W9), and repeats none of them.

## 1. What the three pages share

| Element | Token | Value | Constant |
| --- | --- | --- | --- |
| Ground | `pageGround` in every mode, the toolbar included, with no line under it | cards and tiles `rowGroup`, radius 10, 14 between groups | `RowMetrics.groupRadius`, `groupGap` |
| Toolbar | title 15 / w600 `onSurface`, plain text: the pages are rows of the sidebar | 52; start 22, end 12; buttons 28, glyph 18, gap 4; clamped | `AppBarMetrics.toolbarHeight`, `ShellMetrics.toolbarDetailPadding`, `toolbarDetailGap` |
| Period line | the title is the control, 22 / w600 with a drop-down glyph 18; at the end ‹ Today › as the Calendar's, 28 high | 44, padding 14 / 12, the title's text at 22; clamped | `calendarHeaderHeight`, `calendarHeaderPadding`, `calendarHeaderTitleSize` |
| Totals line (Overview, Report) | count 12 / w600 `onSurface`, 14, totals 12 / w400 `onSurfaceVariant` | 24, sides 22, one line; what does not fit goes into "+n more" as on the phone; clamped | **`totalsLineHeight`** 24 (`shell_metrics.dart`) |
| Cards in two columns | equal, from the start | each 320 to 520, 24 between, 22 at the sides: from 708 of width. Under it one column of at most 640 | **`cardColumnMin`** 320, **`cardColumnMax`** 520, **`cardColumnGap`** 24 (`shell_metrics.dart`) |

`CalendarMonthHeader` takes its title, callbacks, ids and whether Today is on from the page, so one widget draws every period line. The title's size is chosen once per mode, over the widest title that mode can show: a month that does not fit at 22 takes its short form ("Dec 2026"); a span that does not fit is 17 (**`calendarSpanTitleSize`** 17, `shell_metrics.dart`), then cut with the whole in a tooltip. Turning the periods never changes it. The title opens the phone's period menu below it. ⌘T, ⌘← and ⌘→ do what ‹ Today › does; *Go to Date…* is off here.

**More** is the Calendar's menu, with *List options* first on the Overview. While the page is linked it ends with a divider and *Linked views*, its second line the phone's "Linked · Filters · Period". Nothing in the bar changes with a link.

## 2. Overview

One toolbar over both columns: the title; **Year · Month · List**, the Calendar's switch, centred over the page; at the end Saved views, Filter with its badge, More, the search field 200, the companion's toggle. **What gives way**, by one sum of measured widths: the switch leaves the centre; the field goes to 140 (`searchFieldNarrowWidth`); the title leaves, its heading staying for VoiceOver; Saved views moves into More. At 700 the first three have happened and the switch stands at 127 to 319.

The search field is always there, so the phone's search button and its row are not drawn: the notes list's field, hint `search`. ⌘F puts the keys in it; Esc empties it, then leaves it. It narrows the list, the grid and the tiles as the phone's does.

**The companion** is the Calendar's day column: 320, `pageGround`, a line `rowDivider` at its start and on top, its toggle the Calendar's glyph. In Year the toggle keeps its place, off, at 38 %. One choice for List and Month, kept per machine: **`YearColumnHidden`** (`sidebar_hidden.dart`, key **`macYearColumnHidden`**), ⌥⌘I. It is open until put away, at 700 × 480 too (380 + 320).

**Month**

| Element | Value |
| --- | --- |
| Grid | the Calendar's: weekday row 24, cells to the window's bottom, `CalendarTitleCell` where its rule finds the room, else the bars. At 1280 × 800 720 wide, cells 103 wide, titles; at 700 × 480 380 wide, bars |
| Ground | `pageGround`: `CalendarTitleLook.of` takes the ground it stands on as a parameter, for its contrast rules. Title 14.9 : 1 in light, 14.4 in dark; missed 8.1 and 10.9; an all-day chip 12.2 and 11.6; a neighbour's number 5.0 and 6.6 |
| What a cell says | what the Overview lists: its own filters, search, holidays and fasts. No day rail |
| Days of the neighbours | the number alone at 65 %, no titles and no bars: the line above counts this month |
| A day with no entry | number at full ink, not to be picked, as on the phone |
| Companion | the month's day cards, sides 12, top 12. With today in the month it opens on today's card, the earlier days above it; else on the first |
| A picked day | the Calendar's selection in the cell; the companion holds that day alone, its card's header ending in the phone's ✕ ("Whole month"). ✕, Esc or a second click on the day bring the month back |
| "+n more" | picks the day, and shows the companion if it was away |

**List**

| Element | Value |
| --- | --- |
| Day cards | from 22, as wide as the column less 44, at most 640 with the companion and without it: putting it away moves nothing. The scroll bar stands at the column's edge |
| Rows | the phone's in the kit's sizes, the presence button always visible. It opens on today |
| Companion | the year's twelve tiles, two columns, 143 × 116, 8 between, sides 12, "Dec 2026" on each. They replace the scrubber, which is not built on the Mac |
| The month at the list's top | its tile is `secondaryContainer`, name w600; it follows the scroll and is brought into view. Name 13.2 : 1 and 7.2, count 5.0 and 5.5 |
| A click on a tile | jumps the list to that month. A month outside the period, or with nothing listed, is off at 38 % |
| A period over more than one year | the years under one another, each with a section label |
| One row per event | its rows belong to no month: every tile is off |

**Year**: twelve tiles, 4 × 3, fill the window under the two lines. No companion; ‹ › turn the year, one year to a window. A click on a tile opens its month in Month.

| Element | In a tile of at least 140 high | Under it | Constant (`overview_list_metrics.dart`) |
| --- | --- | --- | --- |
| Gap · sides, bottom | 12 · 22, 20 | 8 · 22, 12 (an area under 480 high) | **`yearGridGap`** 12 and 8 |
| Padding across / down | 16 / 14 | 12 / 10, in the companion too | `yearTilePadding`, a getter |
| Label | 13 / w500, the month without its year; the running month w600 | the same | `yearTileLabelSize`, a getter: 13, the phone 14 |
| Count | 15 / w700 `primary` | 13 / w700 | `yearTileCountSize`, a getter |
| Dots | grown to the tile, at most 2.4 × (163 × 139) | 1.07 × at 700 × 480 (73 × 62) | **`yearDotMaxScale`** 2.4 |
| Least height | — | 103, then the grid scrolls | **`yearTileMinHeight`** 103 |

A tile is 240 × 209 at 1280 × 800 and 158 × 109 at 700 × 480, where the year still stands whole; texts are clamped. `YearMonthTile.columnsFor` answers 4 in the window and 2 in the companion at every width; `MonthDotMatrix` takes the scale.

**Today** is on whenever today is out of view, or the period is not the picked one: it goes back to the picked period and brings today to the top.

## 3. Checks

`calendarChecks` is a section with a list; a check is the detail beside it.

| Element | Value | Constant |
| --- | --- | --- |
| List | 300 on `rowGroup`; `ToolbarTitle` with the phone's count line ("1 kept · 1 missed · 5 open"), clamped; + and More at the end | `listWidth`, `toolbarListPadding`, `toolbarListGap` |
| Band | the period's title 13 / w600 with its glyph, ‹ Today ›; 36 high, text from 18, end 8; clamped | **`listBandHeight`** 36 (`shell_metrics.dart`) |
| Groups | the phone's, by how often; `FormSectionLabel` from 18 | `listTextInset` |
| Row | flat, as a note's: inset 8, radius 8. The phone's contents with **one** caption line, cut, the whole in a tooltip: 54 high with a meter, 66 with the marks, and growing with the zoom. The state glyph stays, the chevron goes | — |
| The open check | `secondaryContainer`, texts `onSecondaryContainer`; the meter's track `onSecondaryContainer` 16 %, since today's track is 1.0 : 1 there in light | **`CheckMetrics.currentTrackAlpha`** 0.16 (`calendar_check_metrics.dart`) |

Checks opens on the check last shown while the app runs, else on the first. Deleting the open check, here or elsewhere, leaves the detail empty. A check that must be repaired opens its editor, as on the phone.

**The check**: toolbar with its name, Edit and More (Pause, Duplicate, Delete). In two columns (336 each at 1280) the start has this period, *So far*, the year's ‹ Today › and its strip, the end the year's periods; in one, the phone's order. The columns scroll together. A check without a year is one column at every width.

**The strip.** A mark is a target as wide as its slot and 28 high (**`CheckMetrics.stripTargetHeight`** 28); the nearest answers. While the pointer moves over it the card's second line ("6 missed") reads that period in the words of its row ("Dec 14 – 20 · 3 of 3 · Kept"); leaving brings the line back, at one height throughout. A click opens the period: the mark takes a ring, 2 `primary`, and its row the hover's ground while it is open. The strip is one stop of Tab: ← → Home End move, Return opens, Esc leaves. A period to come has no reading and opens nothing. A daily check's marks are months: a click scrolls the periods to that month.

**The period's popover**: W5's, 320, beside what was clicked. From a row of the end column it stands before the row (604 to 924 at 1280), from a mark after it (886 to 1206), at 700 over the list (8 to 328) with the mark in view. Its contents are the phone's; *Don't count this week* writes at once and the popover stays.

**The editor** is W5's panel, 480, from + and from Edit: the phone's rows in their order, Save filled, ⌘↩. What is its own: Rule, How often and Notice open as popovers beside their row; what a rule opens in turn takes the popover's place with ←; in a rule the keys start in the target's number.

## 4. Report

Under §1's two lines, the cards. Each kind has its column, so that no card changes sides because another grew; within a column the order is the user's own from Report cards, by default the phone's.

| Start | End |
| --- | --- |
| Goals, Insights, Due soon, Totals, Records, Months, Categories, By tag | Over time, When, Balance, Missed, Ahead; then the page's last group: Compare with, Show as list, Share, Send me this report |

A column is 486 at 1280 and 520 from 1350; at 700 there is one, in the phone's order, as wherever a side has no card. One scroll view holds both. A group that folds keeps its clicked row under the pointer and leaves the other column where it was. A total's figure is 22 / w700 (`ReportMetrics.tileValueSize`, a getter: 22, the phone 28); the totals stay 2 × 2, the plots as on the phone.

**Today** is on when the period shown is not the one that holds today. Filter opens the categories as a popover below it; *More categories* beside its row; a custom period below the title. **Send me this report** keeps the phone's words, since the digest is made here and rings there; it opens the digest's form as a panel.

**One level deeper.** What opens a detail page on the phone opens it in the same column: "‹ Report", the subject's name, the period line, then *Show*, *By*, Total and Average at the start and the periods and parts at the end. ‹ Report and ⌘[ return to the card that was clicked. The chevron that says so stays, and the whole card is the target.

**The charts under a pointer.** Over time and When take W8's reading without its hold, since a click opens the page that lists every value. While the pointer moves, the caption under the plot reads the column ("December 22 · 2 entries") or the hour ("Tuesday · 7 AM – 8 AM · 1 entry"), and returns on leaving; it keeps its lines. The column read has `hoverColor` behind it, the plot's full height; the hour a ring, 1.5 `onSurface`. No stop of Tab.

## 5. Under the pointer and the keys, on all three

| State or key | |
| --- | --- |
| Hovered | `hoverColor` in the shape of the row, tile or card that opens something; nothing on what opens nothing |
| Focused · current · picked | `FocusRing`, 2 `primary` · `secondaryContainer` · the Calendar's selection, the strip's ring |
| ↑ ↓ | the focused row of the list, the cards or the companion; in Checks they also open the check, as in the notes list |
| Arrows in the grid, in the tiles | the day, the tile; Return does what a click does |
| A click or Return on an entry | the event in the Calendar (§6) |
| Right-click on an entry, in every list, the grid, the Report and the popover | the event's menu of the Calendar, done in place |
| Right-click on a check | Edit · Pause or Resume · Duplicate · divider · Delete; ⌘⌫ deletes after the phone's question |

**Menu bar.** View: while the Overview is shown the items of ⌘1, ⌘2 and ⌘3 read Year, Month, List, with the tick; on Report and Checks they are off. *Hide Year Column* in List, *Hide Day Column* in Month. File: *New Check* while Checks is shown; *Export Events (.ics)…* on all three. Edit: *Find* on the Overview.

## 6. An event clicked here

As on the phone, the Calendar lies **over** the page, one level deeper, and the page stays mounted beneath it: the event's day, its details open. Its toolbar begins with the shell's way back, ‹ Overview, ‹ Report or ‹ Checks; where the bar is short, the chevron alone. That, ⌘[ and Go ▸ Back return to the page as it was left: mode, period, scroll, search, folds, the open check and its year. The sidebar keeps the page's row; any row of it leaves both. The next launch opens the page. It covers the whole content area, in Checks the list too. *Show as list* on the Report goes to the Overview's own section with the period and the categories, and is not undone by ⌘[.

## 7. Linked views

A page one level down from Calendar settings, in W9's kit. Its own: the intro is the group's caption; a link is a two-line row, 50, "Calendar · Overview" over "Filters · Period", which opens the link's form as the 480 panel over Settings, Remove staying in the form; *Add link* is + in the header, off with the tooltip `linkedViewsAllLinked` once every pair is linked; with no link the group holds the phone's *Add link* row.

## 8. Empty, loading, failed

| Where | What stands there |
| --- | --- |
| Overview, before its settings are read | the toolbar, the two lines without words, the companion's ground, the phone's spinner in the main column |
| List or Month's companion with nothing | `ColumnEmptyState`, `event_busy_rounded`, `overviewEmptyPeriod` or `dayListEmptyMonth`, also under a search or a filter. The grid and the tiles stay |
| A long list still read, or at its cap | the phone's last row, `overviewLoading` or `overviewCapReached` |
| A year's tiles still read | label and ground at once, count and marks blank |
| Report, first read · read again · failed | the Totals frame with dashes · the phone's dimming, both columns · the last report stays |
| Report with nothing in the period | the phone's zeros and caption, one column, Share off |
| Checks, none | in the list `ColumnEmptyState`, `fact_check_outlined`, `calendarCheckEmpty` and *Add check* as a text button; no band; the detail bare |
| Checks, none open | in the detail the same glyph and `noCheckOpen` |
| Checks at the limit | + off, its tooltip `calendarCheckAddFull` |
| A check still read · one that cannot be read | its name, and `calendarCheckReading` after the phone's delay · the phone's one row |
| A period with nothing counted | `calendarCheckNothingCounted` in the popover |
| A write that failed | the phone's words at the window's foot, over a panel or popover too |

## 9. Semantics and strings

Every id stays on its control; `overview-search-open` and `overview-scrubber` have none on the Mac. New: `overview-year-column-toggle`, `overview-tile-<yyyy-mm>`, `check-detail-mark-<yyyy-mm-dd>`, `checks-none-open`. `check-detail-strip` becomes one adjustable node, its value the reading. A tile is a button that says its month and count, `selected` where it is current; its dots are silent. The period's title is a button and a heading of level 2 under the toolbar's title, level 1.

| Key | en | de | ro |
| --- | --- | --- | --- |
| `menuHideYearColumn` | Hide Year Column | Jahresspalte ausblenden | Ascundeți coloana anului |
| `menuShowYearColumn` | Show Year Column | Jahresspalte einblenden | Afișați coloana anului |
| `menuNewCheck` | New Check | Neuer Check | Verificare nouă |
| `noCheckOpen` | No check open | Kein Check geöffnet | Nicio verificare deschisă |
| `reportHourReading` | {weekday} · {hours} · {count} | {weekday} · {hours} · {count} | {weekday} · {hours} · {count} |

Month's toggle takes `menuHideDayColumn` and `menuShowDayColumn`, the switch `dayListModeYear`, `dayListModeMonth`, `dayListModeList`.

## 10. What stays

The phone at every size. What each page computes, its periods, what a filter means, what is stored, except the companion's one choice. Every menu's entries and order, the cards and their switches, the rows inside every sheet. The palette, `SurfaceRoles`, the painters' colours.

## 11. Lettered defaults

| | Taken | The alternative |
| --- | --- | --- |
| A | An event opens the Calendar over the page, which waits beneath | the Calendar as its own section, the page rebuilt on the way back |
| B | Month: a picked day is the companion's only one, with ✕ | the companion scrolls to the day and keeps the month |
| C | Year shows one year to a window, turned by ‹ › | the phone's continuous scroll of years |
| D | Report: each kind of card has its column | the columns are filled by height |
| E | Checks opens on the check last shown | an empty detail until one is picked |
| F | ⌘1, ⌘2, ⌘3 follow the switch: Year, Month, List | Month keeps ⌘1, as on the Calendar |
| G | At 700 × 480 the companion stays open | it is away until asked for |
| H | The search field is always in the toolbar | behind a button, as on the phone |
| I | Month's companion opens on today | on the first of the month |
| J | The day cards keep to 640 with the companion open, too | as wide as the column |
| K | The Report's charts are read under the pointer and not held | the hold of a chart's page |
| L | Month stands on the page's ground | on the Calendar's lighter one |
| M | Month's grid leaves the neighbours' days without titles | their titles faded, as on the Calendar |
| N | The column's toggle stays in Year, off | it leaves |
| O | A check's row has one line of caption, cut, and no chevron | two lines kept free in every row, and the chevron |
| P | The strip reads a period in the card's second line | a tooltip at the mark |
| Q | A linked page says so in More | in the title, as on the phone |
| R | *Show as list* leaves the Report | ⌘[ comes back to it |
| S | The Report's last group ends the end column | across both columns |
| T | With no link the pane has the *Add link* row beside + | the caption alone |
