# ANTA for macOS — W8, Counters, Charts and Categories: the visual spec (2026-12-26)

The chart page and the charts list, the Counters page with Values per Note, the counter picker, the Categories page, and the panes for templates and vocabularies, for P15 and P19 and the three pages' rows of §5.8 of `docs/macos-program.md`, from real-font renders of the pages as the Mac shows them today and of a prototype on the app's own tokens. It builds on W5's spec (the panel, the popover, the pickers), W9's (the Settings panel, its panes) and the notes list's (`docs/macos-notes-spec.md`), and repeats none of them. Everything here holds while `MacLayout.active` is true and for nothing else: a constant that has a phone value becomes a getter that answers by layout. Lengths are logical pixels. Tolerance is ±1 unless a line says otherwise; text widths are ±10 % (the system font is up to 10 % wider than Roboto). Zoom is `TextZoom`, 0.85 to 2.0; "clamped" means the text's scale stops at `ShellMetrics.toolbarMaxTextScale`, 1.34. New constants are written **bold**, with their file. The one new primitive is **`ValueStepper`** (§5).

## 1. Where the pages sit

In `shellPlaces`: `charts` becomes `sectionList` (today `section`) and `chart` the detail beside it (today a route over the window); `counterManagement` and `calendarCategories` stay `section`; `counterPerNote` is deeper, over Counters. Templates, vocabularies and a vocabulary's editor are panes of the Settings panel, as deep as on the phone. A chart opened from a note opens the Charts section with that chart, and ⌘[ returns to the note.

Charts opens on the chart last shown while the app runs, else on the first one that can be read.

**One list in a wide window** (Counters, Values per Note, Categories): flat rows (`ContentRowShell(isFlat: true)`) in a column of `ShellMetrics.contentMaxWidth`, 640, at the area's start; under 640 the area's width. Ground and toolbar are `rowGroup`, as the notes list's; the event mark's contrast is computed against that ground.

| Element | Value | Constant |
| --- | --- | --- |
| Row's edge; its content | 12 and 22 from the area's start, so that the text stands under the title; the same at the column's end | the list is padded by `toolbarDetailPadding.start − listInset − listRowInset` (4) on both sides |
| Above the first row, below the last | 6; 8 | `listTopPadding`, `listBottomPadding` |
| Row of two lines; of one | at least 50 (56 at 1.3, 81 at 2.0); at least 40 (46 at 2.0) | `RowMetrics.twoLineMinHeight`; `FormMetrics.rowMinHeight` |
| Title; second line | 13 / w500 `onSurface`; 11.5 `onSurfaceVariant`, 2 under it; each one line, ellipsis, the whole text in a tooltip when cut | `titleFontSize`, `secondLineFontSize` |
| Divider; section label | `rowDivider`, from the title's start; its text at 22 | — |

The scroll view takes the whole area: the wheel works everywhere and the scroll bar stands at the window's edge. ↑ ↓ move the focused row, Return opens it, ⌘⌫ deletes after the phone's question, as in the notes list (N8). States of a row: hovered `hoverColor`, radius 8; focused `FocusRing` 2 `primary`; dragged, the lifted row as on the phone; right-clicked, the menu at the pointer. The toolbar is `SettingsAppBar` with the `subtitle` W7's spec gives it (`ToolbarTitle`).

**The handle** stands at the row's end, always visible: `ReorderHandle`, slot 28, glyph 18, `outline`. On the cards inside Settings it stays at the start (W9). Every list that can be dragged has *Move up* and *Move down* in its row's menu, disabled at the ends.

## 2. The chart's toolbar and the period

| Element | Token | Value | Constant (file) |
| --- | --- | --- | --- |
| Bar | `pageGround` | 52; start 22, end 12 | `toolbarHeight`, `toolbarDetailPadding` |
| Title | the chart's name, one line | clamped | as built |
| Range switch | `SegmentedButton<ChartRange>`, 1M 3M 6M 1Y All, no selected icon, `emptySelectionAllowed`: nothing is selected while the period is a custom one | 28 high, 12 / w500, label padding 10; segments 64, 320 in all, centred on the detail; clamped | `toolbarSwitchLabelSize`, `toolbarSwitchPadding`; **`ChartMetrics.rangeSegmentWidth`** 64 (`chart_metrics.dart`) |
| Edit, More | `onSurfaceVariant`, glyph 18 | 28 × 28, 4 apart | `toolbarButtonSize`, `toolbarDetailGap` |

**What gives way**, by one sum of measured widths, in this order: (1) the switch leaves the centre, 12 after the title; (2) its segments narrow from 64 to the widest label and its padding, at least 40 (**`ChartMetrics.rangeSegmentMinWidth`**); (3) the title is cut; (4) under 56 (**`ChartMetrics.titleMinWidth`**) an uncut title still shows if it is whole, a cut one goes. The list names the chart beside it; the heading stays in the semantics. The switch, Edit and More never go. At a detail of 400: "Weight" is whole and a long name is cut to about 80; at 1.3 in `de` the title is gone.

**The period** is one group in the middle under the switch, on its axis: ‹, the chip, ›.

| Element | Value | Constant (file) |
| --- | --- | --- |
| Line | 48: 4, the chip's target of 36 (28 drawn), 8; it grows with the zoom, 80 at 2.0 in a detail of 400, where the chip has two lines | **`ChartMetrics.periodPadding`** 4 / 8 |
| Arrows | 28 × 28, 6 from the chip; disabled in place at the ends | `toolbarButtonSize`; **`ChartMetrics.periodGap`** 6 |
| Chip | `FormChip` as built, as wide as the widest text it may show (`_lineTemplatesOf`), so that no arrow moves; at most the room between the arrows. It opens the timeframe sheet as a popover below it | — |

**More** holds what the phone's holds, and Rename, Move up, Move down and Delete, as the list's menu has them.

## 3. The chart's card

| Element | Token | Value | Constant (file) |
| --- | --- | --- | --- |
| Card | `rowGroup`, radius 10 | as wide as the detail less 22 on both sides; padding 16 | `toolbarDetailPadding.start`, `groupRadius`, `cardPaddingHorizontal` |
| Plot | — | 260 high, as wide as the card (662 at a detail of 740, 323 at 400) | `ChartMetrics.plotHeight`, a getter: 260, the phone 200 |
| Readout's value | as built | line 42 | `ChartMetrics.readoutValueHeight`, a getter: 42, the phone 48 |
| Readout and the four facts | from the card's start | at most 664 wide | **`ChartMetrics.readMaxWidth`** 664 |
| Several values' table | from the card's start | at most 440 wide | **`ChartMetrics.factTableMaxWidth`** 440 |
| Values under it | the kit's picker rows, the card's width | 40, two lines 50 | as built |

In a window 480 high the plot and its dates stand above the fold at 1.0 and 1.3.

**Reading a day**

| State | The plot | The readout |
| --- | --- | --- |
| At rest | the latest value's dot | the latest value; "Latest · date"; the goal's number |
| Pointer over the plot | the line stands on the day under the pointer | that day's value and date; the goal's number for that day; no ✕ |
| Held | the line stays, whatever the pointer does | the same, with ✕ |
| A day without a value | as on the phone | "—" in the value's and the goal's place |

- The day is read when the pointer **moves** over the plot, not when a scroll or a new page puts the plot under it. Leaving returns to the latest value.
- A click holds the day. A click on another day moves it; a click on the held day, Esc or ✕ lets go. A press and drag follows the pointer and holds where it ends. A new range or period lets go; a new size of the window does not.
- ✕: 28 × 28, glyph 18, `onSurfaceVariant`, tooltip `chartBackToLatest`; 8 before the goal's block, which is as wide as its caption or its widest number in the period, whichever is more, so ✕ always stands at the same place; at the end where there is no goal. With several values it stands on the date's line, at the end.
- Nothing moves: the readout and the plot keep their place and size at rest, read and held, at every size and zoom. No fade in either direction. Where the caption and the goal do not fit on one line (2.0 at a detail of 400), "to goal 90" keeps its line of its own in all three states.
- The pointer stays an arrow. Values and dates are no targets of their own.
- **Two fingers**: up and down scroll the page; sideways do nothing. The plot's drag takes a mouse only (`supportedDevices` without the trackpad).
- **Keys.** The plot is one stop of Tab, with a `FocusRing` radius 6. ← → the previous and next day with a value, Home and End the first and the latest of the period: they hold it. Page Up and Page Down step the period. Esc lets go; with no day held Esc is not taken.
- **Semantics.** As built, and the plot is adjustable: increase and decrease do what → and ← do, its value is the readout's sentence. A held day is announced once, a passing one never.

The page keeps itself current while the window is visible, also behind another app: on the Mac `inactive` counts as in front, only `hidden` and `paused` stop it.

A value's row opens its note one level deeper in the detail, on its line; ⌘[ returns.

**States of the card**: no values, notes missing and an unreadable chart show the phone's message and its action, centred in the 260, with "—" for the facts and the notice rows below; one value is a dot with its value, and "—" for the facts; loading keeps the card's height. The switch and the period work in all of them. **Nothing open**: `ColumnEmptyState`, `show_chart_rounded`, "No chart open", on `pageGround`, without a toolbar.

## 4. The charts list, 300

| Element | Value |
| --- | --- |
| Toolbar | `rowGroup`; `ToolbarTitle` with "4 charts"; `add_rounded`, `chartNew`; disabled at the limit with `chartNewFull` as its tooltip |
| Row | flat, 50, no leading glyph; name, then the values' names and the notes; the handle at the end |
| Current | `secondaryContainer`, both lines `onSecondaryContainer`, `selected` in the semantics |
| Made by a newer version | texts at 38 %; does not open or drag; its menu has only Delete live |
| Menu, on a right-click | the phone's: Edit, Rename, Move up, Move down, Delete |
| Empty | `ColumnEmptyState`, `show_chart_rounded`, `chartsEmpty`; the detail says "No chart open" |

There is no ⋮ in this row: 300 has no room for it beside the name, and Edit and More of the open chart hold the same commands. Deleting the open chart leaves the detail empty.

The setup form is the panel, 480. What its rows open (a value, a line, the dates, the timeframe) are popovers beside the row; Notes opens the note picker as W5's rule for a search field says.

## 5. Counters

Toolbar: "Counters" with "7 counters"; `add_rounded`, `addCounter`, 12 from the end. No floating button.

| Element of a row | Token | Value | Constant (file) |
| --- | --- | --- | --- |
| Scope | `public_rounded` or `note_alt_rounded`, `onSurfaceVariant`, no tile | 18, gap 10 | `RowMetrics.glyphSize`, `gap` |
| Name | — | then the pin, `push_pin_rounded` 12 `primary`, 6 after it | **`CounterMetrics.pinGlyphSize`** 12, **`pinGap`** 6 (`counter_metrics.dart`) |
| Second line; value | "Shared across all notes · Step: 1"; `ValueStepper` | the value 10 from the text | — |
| Per note, in its place | `chevron_right` `outline`, no value | 12, centred under the + | `RowMetrics.chevronSize` |
| ⋮, handle | `more_vert`, `onSurfaceVariant`; §1 | 28 each, ⋮ 4 after the stepper | — |

**`ValueStepper`** (new, `lib/widgets/value_stepper.dart`; Counters, Values per Note and the picker use it): −, the value, +.

- **Buttons**: 28 × 28, glyph 18 `primary`, radius 6; hovered `onSurface` 8 %.
- **Value**: 13 / w600 `onSurface`, tabular figures, centred in at least 56 × 28 (**`CounterMetrics.valueMinWidth`**). It grows to the left, so + never moves, and up to 99,999 neither does −. Hovered `onSurface` 8 %, text cursor, tooltip `counterSetValue`. Typed: the same box on `surface`, border 2 `primary`, the number selected.
- **Typing.** A click on the value edits it where it stands. Return, Tab and a click elsewhere write it; Esc, an empty field and text that is no whole number put back what was there. It replaces the phone's dialog.
- **Keys on a focused row.** + or = adds a step, − takes one, Return edits the value, or opens Values per Note. The buttons are not stops of Tab; the row is one, its ⋮ the next.
- **A click on the row** does nothing on a shared counter and opens Values per Note on a per-note one.
- **Menu**, on ⋮ and on a right-click, the same: Pin or Unpin; *Manage note values* (per note only); Edit; *Reset Counter* (shared only); Move up; Move down; a line; Delete. Move stops at the end of the pinned or the unpinned counters.
- **Semantics.** The row is one node: name, scope, step, pinned; the stepper is an adjustable value beside it. − and + say "Subtract 1", "Add 1", which are their tooltips.
- Empty: `ColumnEmptyState`, `pin_rounded`, the Mac's `counterEmptyState` (W9). Failed: `ColumnEmptyState` with the text button Retry.

**Which note a per-note counter shows.** On the Mac the Counters page is always opened without a note. A per-note counter therefore shows no value there and has no *Reset Counter*: its values are in Values per Note, and a note's own value is in the picker of that note.

**Values per Note**, one level deeper: way back "Counters", title the counter's name, subtitle `counterPerNoteValues`. At the end `restart_alt_rounded` (`counterResetAllNotes`, asks as today, disabled when empty) and `add_rounded` (Add note, the note picker as a popover below it). Rows of one line: `description_rounded` 18, the note's title, the pin, the stepper, ⋮, one handle (`buildDefaultDragHandles: false`). Menu: Pin, Set value, Reset, Move up, Move down, a line, Remove Note (asks as today). A click on a row does nothing. Empty: `ColumnEmptyState`, `note_alt_rounded`, `counterPerNoteEmpty`.

**The counter's form** stays a dialog, at most 400 (W9): fields 36 high and stacked, the scope as the toolbar's switch, 28. Return or ⌘↩ saves. Save is disabled while the name is empty; today it closes and saves nothing.

## 6. The counter picker

A popover of 320 below its button in the note's bar, W5's header (✕, `pickCounter`), its height kept while the search narrows the list.

| Element | Value |
| --- | --- |
| Search | the notes list's field, 28 high, 12 from the edges, 8 to the list; has the keys on opening |
| Row | 40: scope 18, name, `ValueStepper`; content 18 from the edge; the highlighted row `secondaryContainer`, radius 8, 8 from the edge |
| List | all counters in one list that scrolls; no pages, no arrows |
| Last | a line, then the text button *Manage counters*, 40, 13 / w600 `primary` |

- The first row is highlighted. ↑ ↓ move, Return picks: it counts one step and inserts, as on the phone; a click on the name does the same. − and + change the value and leave the popover open. A click on the value does not edit it here.
- Esc and ✕ close and give the caret back where it was. A search without a hit says `noCountersMatchSearch` in the list's place and Return does nothing.
- *Manage counters* closes the popover and opens the Counters section; ⌘[ returns to the note.

## 7. Categories

Toolbar: "Categories" with "6 categories" (`categoriesNSelected`); `add_rounded`, `createCategory`; More with the phone's Sort A–Z; at the end the field of the notes list's spec, §7 there, with its form and its widths, 200 and 140 while the sidebar is folded (`searchFieldWidth`, `searchFieldNarrowWidth`): hint `search`, label `searchCategories`. All of it fits at 700 in the three languages up to 2.0, even with the wide field. The field is always there, whatever the number of categories; ⌘F goes to it, Esc clears it and then leaves it.

- **Row**: `EventAvatar` 30, gap 10, name, the phone's second line, ⋮, handle. Shared: the avatar's corner badge, as built. Archived: under its heading, the avatar at half strength, both texts full. A partner's category: the same row, without ⋮ and handle, under its own heading.
- **A click** opens the form in the panel; on a partner's category what the phone opens, as a popover.
- **Menu**, on ⋮ and on a right-click, the same: Move to top, Move up, Move down, Edit, Share (only when paired), Archive or Restore, a line, Delete…. Every entry is on ⋮, so nothing is on a right-click alone.
- **Order**: the handle, within its heading. While something is searched the handle is at 38 % and does not drag, its tooltip is `categoryReorderLockedHint`, and Move up, Move down and Move to top are disabled. The phone's line above the list is not drawn: it pushed the rows down at the first letter.
- **No hit**: `ColumnEmptyState`, `search_off_rounded`, `noCategoriesMatch`; the toolbar stays.
- **Form**: the panel, as built. Icon, colour, Kind, goal, mark, area, measure, counts-as, an alert and Share open as popovers beside their row.
- **Delete** is the panel, not a popover: it writes for a while. While it writes, its button shows progress and ✕, Esc and a click on the scrim do nothing; it closes when it is done. *Move events to* opens the category picker as a popover.

## 8. Templates, vocabularies, a vocabulary

| Pane | Add, at the head of the header's actions | Rows |
| --- | --- | --- |
| Event templates | `add_rounded`, `createTemplate`; no floating button | cards (`ContentRowShell`), 50: `EventAvatar` 30, name, second line, the bin 28 at the end. A click opens the template in the panel; a right-click has Edit and Delete. No order of their own, as on the phone |
| Vocabularies | `add_rounded`, `createVocabulary` | as built: handle at the start, glyph, name, count, ⋮; a right-click has the same menu |
| A vocabulary | Save, W9's text button, ⌘↩ | as built; one handle at the start; the composer keeps its place at the pane's end |

- Leaving a changed vocabulary asks the phone's question by every way out: the way back, a row of the column, ✕, Esc, a click outside. An unchanged one asks nothing.
- A term and a template open in the panel (W9). Return in the composer adds the term and keeps the caret there.
- Empty: `ColumnEmptyState` in the pane, with the phone's words.
- Templates and vocabularies are redrawn when their service changes: an import or a pull can change them while the pane is open.

## 9. Identifiers and strings

Every existing id stays. New: `chart-more-rename`, `-up`, `-down`, `-delete`; `chart-range-switch`; `charts-none-open`; `counter-row-<id>`, `counter-value-<id>`, `counter-add`, `counter-less-<id>`, `counter-more-<id>`, `counter-menu-<id>`; `counter-pick-search`, `counter-pick-<id>`, `counter-pick-manage`; `category-menu-up`, `category-menu-down`.

| Key | en | de | ro |
| --- | --- | --- | --- |
| `chartsCount` | {count, plural, =0{No charts} =1{1 chart} other{{count} charts}} | {count, plural, =0{Keine Diagramme} =1{1 Diagramm} other{{count} Diagramme}} | {count, plural, =0{Niciun grafic} =1{1 grafic} few{{count} grafice} other{{count} de grafice}} |
| `countersCount` | {count, plural, =0{No counters} =1{1 counter} other{{count} counters}} | {count, plural, =0{Keine Zähler} =1{1 Zähler} other{{count} Zähler}} | {count, plural, =0{Niciun contor} =1{1 contor} few{{count} contoare} other{{count} de contoare}} |
| `noChartOpen` | No chart open | Kein Diagramm geöffnet | Niciun grafic deschis |
| `counterAddStep` | Add {step} | Um {step} erhöhen | Adaugă {step} |
| `counterSubtractStep` | Subtract {step} | Um {step} verringern | Scade {step} |

## 10. What stays

The phone at every size. What is stored, every order, pins, the limit of charts. What the picker inserts. The chart's facts, wording, painters and colours. The rows of the setup form and of the category's. Every question asked before a delete or a reset.

## 11. Lettered defaults

| | Taken | The alternative |
| --- | --- | --- |
| A | The goal's number stays while a day is read, for that day | it leaves, as on the phone |
| B | Charts opens on the chart last shown | an empty detail until one is picked |
| C | A counter's value is typed where it stands | the phone's dialog |
| D | A per-note counter shows no value on Counters | the value of the note last open |
| E | The picker is one scrolling list | the phone's pages of five |
| F | The handle at the row's end | at its start, as on the phone |
| G | ⋮ stays in the rows of Counters and Categories | the right-click alone |
| H | *Manage counters* leaves the note for the Counters page | the page in a panel over the note |
| I | A chart keeps itself current behind another app | it stops, as on the phone |
| J | Search locks the order, said by the handle's tooltip | the phone's line above the list |
| K | Two fingers sideways do nothing on the plot | they step the period |
| L | The title gives way to the range switch | the switch folds into a menu |
| M | Numbers stay near their names in a wide card | spread over its width |
| N | ✕ of a held day stands before the goal | it takes the goal's place |
| O | A counter's start value is only in its form | in the row's second line too |
| P | Reset all is a button of the toolbar that asks | an entry of a More menu |
| Q | Deleting a category is the panel | a popover beside the row |
| R | Templates have no order to drag | an order, which would have to be stored and synced |
| S | + and − count on a focused row | no keys; the two buttons only |
