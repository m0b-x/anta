# ANTA for macOS — W5, the calendar's sheets as panels and popovers: the visual spec (2026-12-26)

The two containers a sheet takes on the Mac, and the calendar's 18 sheets in them, for P5, P16 and §5.2 of `docs/macos-program.md`, from real-font renders of the sheets as the Mac shows them today and of a prototype on the app's own tokens. §1–§3 are general: Alerts, Charts, Counters, Categories and Settings take them as they are. Everything here holds while `MacLayout.active` is true and for nothing else: a constant that has a phone value becomes a getter that answers by layout. Lengths are logical pixels. Tolerance is ±1 unless a line says otherwise; text widths are ±10 % (the system font is up to 10 % wider than Roboto). Zoom is `TextZoom`, 0.85 to 2.0; "fixed" means the same at every zoom, "clamped" means the text's scale stops at `ShellMetrics.toolbarMaxTextScale`, 1.34. New constants are written **bold**, with their file. The one new primitive is the picker cell (§6).

## 1. Which container

One rule, read from the sheet's `FormSheetKind` and never decided per sheet:

| Kind | Container |
| --- | --- |
| `form`, `contentForm` (something typed, or a guard) | the panel, always |
| `subSheet`, `filler` | the popover when the opener passes an anchor; the panel when there is none (a menu command, an alert that was tapped) |
| the four `older…` kinds | the panel, until their surface moves to the language |

Size never turns a popover into a panel. The panel's room is the window less 80 and the popover's the window less 16, so what does not fit a popover fits a panel less: at 480 high 400 against 464. A popover too short for its content scrolls.

**The panel** is `FormPanelRoute` as built: 480 wide, radius 16, 56 from the top, at most the window less 80, scrim 32 %. A `contentForm` and an event editor hug their content and grow downwards, the top fixed; a body that is an `Expanded` (the description, the linked view) fills.

## 2. The popover

| Element | Value | Constant (file) |
| --- | --- | --- |
| Width | 320, one width for all, fixed at every zoom | `ShellMetrics.popoverWidth` |
| Shape | radius 14, line 1 `outlineVariant`, ground `pageGround`, elevation 3, no arrow | `popoverRadius`, `panelEdge`, `AppTheme.menuElevation` |
| Height | its content's; at most the window less 16, or the room under the anchor less 8 when it hangs below one. The body scrolls, the header does not | **`popoverWindowMargin`** 8 (`shell_metrics.dart`) |
| A filler without a natural height (the icon picker, shared categories) | 464 fixed, less when the window's room is less | **`popoverFillHeight`** 464 (`shell_metrics.dart`) |
| Gap to the anchor | 8 | **`popoverGap`** 8 (`shell_metrics.dart`) |
| Body's end | 16 under the last group, in the panel too (24 on the phone) | `FormMetrics.bodyBottom`, a getter |
| Barrier | clear, also over a panel: the panel's own scrim is the only dimming | — |

**The anchor** is the opening control's `BuildContext`, as `showFormMenu` takes one: an optional `anchor` and a side on `showFormSheet`. The route reads its rectangle at opening and again when the window is resized. An anchor that has left the tree keeps its last rectangle, moved into the window.

| Anchor | Side | Position |
| --- | --- | --- |
| A calendar cell's chip, a card, a row of a page | beside | after it; before it when 336 is not free there. Top 20 over the anchor's (**`popoverAnchorLift`** 20), moved up until it is 8 from the bottom |
| A row inside a panel | beside | the same, with the panel's edge as the horizontal extent and the row as the vertical one. At 1280 × 800: 888 to 1208, the panel ends at 880 |
| A toolbar button, a title that is a control | below | start edges aligned; end edges when it would pass the window. It never covers its button |
| Neither side free (under a window of 1152 beside a panel) | beside | the side with more room, the start one for a tie, moved in until it is 8 from the edge. At 700 × 480 it stands at 372 to 692 and leaves the form's labels readable |

The place is computed once. A popover whose content changes keeps its top and moves its bottom, and moves up only when it would pass the window's margin. The date picker is placed as if it were at its tallest (*Several dates*), so its switch moves nothing under the pointer.

**The header** is the phone's, at the Mac's sizes, for the panel and the popover:

| Element | Token | Value | Constant |
| --- | --- | --- | --- |
| Bar | on the ground; a hairline `outlineVariant` while the body is scrolled | 52, pinned | `FormMetrics.headerHeight` |
| ✕, or ← on a second step | `onSurfaceVariant` | 28 × 28, glyph 18, 10 from the start | `headerLeadingInset`, `headerGlyphSize` |
| Title | 15 / w600 `onSurface` | clamped | `headerTitleSize`, **`headerMaxTextScale`** 1.34 (`form_metrics.dart`) |
| Done, Apply, Edit | 13 / w600 `primary`, text button | 28 high; clamped | `headerActionFontSize`, **`headerActionHeight`** 28 (phone 48) |
| Save of a panel | `FilledButton`, stadium, 13 / w600 | 28 high, padding 14; clamped | the same |

Clamped, the header fits one line in 320 at zoom 2.0 in `en`, `de` and `ro`; unclamped `ro` cuts its titles. A sheet with nothing to confirm has ✕ and the title alone. The filled Save is a panel's only; a popover's action is always text.

## 3. A popover from a popover; leaving

One popover is on the screen at a time. **The second takes the first's place**: the same start edge and top, its own height, ← in place of ✕, at once and without a slide. The first stays mounted under it, hidden, with its scroll and its draft. It is a route of its own above the first on the root navigator, so `pop` and `popUntil` work as they do today.

Menus and dialogs stand over the visible popover, as now. A panel opened from a popover (the fasting style's description) opens over it, with its scrim.

| What is done | A draft (Filter, Repeat, Look, Dates, check list, time, month and year) | Details and sheets that write at once |
| --- | --- | --- |
| Done, Apply, ⌘↩ | takes the step's draft; on a second step back to the first | — |
| Esc, ✕, ← | drops the step's draft; on a second step back to the first | closes the step |
| A click outside | closes every step and keeps what each holds: exactly what Done would do at that moment, from the last step to the first. Untouched, or where Done is disabled or would ask for more: closes and writes nothing | closes |

The click does nothing else: it does not reach what lies under it, does not open another event, and never touches the panel below. Nothing is said about a draft that was kept: its row, its badge or its grid shows it. A panel's guard is the phone's: Esc, ✕ and a click outside ask when something would be lost.

## 4. The 18 sheets

Natural heights of today's content at 320 wide on the Mac's rows: at 1.0 in the longest language, and at 1.3. A height over 784 scrolls at a window of 800, one over 464 at 480.

| Sheet | Container | 1.0 | 1.3 | Anchor | Header | Opens |
| --- | --- | --- | --- | --- | --- | --- |
| Event editor | panel | new 699, full 1139 | 720, 1197 | — | ✕ Save | date, time, repeat, look, category, alert, description, template, note |
| Description; linked view | panel, fills | — | — | — | ✕ Save | — |
| Event details | popover | 331 dated, 990 full | 369, 1216 | chip, card | ✕ Edit | the editor, after closing |
| A partner's event | popover | 580 | 719 | chip, card | ✕ | alert |
| Look | popover | 277 | 281 | its row | ✕ Done | icon picker (second step, 464) |
| Repeat | popover | 636 | 694 | its row | ✕ Done | date picker (second step) |
| Filter | popover, below | 802 | 852 | toolbar button | ✕ Apply | saved filters, check list, category picker (second steps) |
| Check list | second step | 370 | 370 | Filter's place | ← Done | — |
| Saved filters | popover, below; or second step | 342 | 369 | toolbar button | ✕ or ← | row menu, name dialog |
| Category picker | popover | 601 | 601 | its row | ✕ (Done when several) | — |
| Dates: one · range · several | popover | 380 · 414 · 508 | 380 · 423 · 515 | its row, or the control that shows the period | ✕ · Apply · Save | month and year (second step) |
| Month and year | popover, below; or second step | 335 | 345 | the month's title | ✕ or ← Apply | — |
| Time | popover | 372 | 381 | its row | ✕ Done | — |
| Fasting schedule | popover | 857 | 1034 | its Settings row | ✕ | date picker (second step) |
| Fasting style | popover | 568 | 620 | its Settings row | ✕ | icon picker; title dialog; description (panel) |
| Removed holidays | popover | 107 empty | 112 | its Settings row | ✕ | — |
| Shared categories | popover | 464 | 464 | its Sharing row | ✕ | shared category (second step) |
| Shared category | second step; or popover | not measured | not measured | the category's row | ← or ✕ | alert |

The category picker and the icon picker are shared by other areas and stand beside the 18. The heights of the date picker, month and year and time are the prototype's; Repeat's is today's less the 24 its weekday row gives up; the rest are today's, 8 more than the build's, whose body ends 16 under its last group. A popover with a live search field keeps the height it opened with.

After *Edit*, saving returns to the details as on the phone, anchored to the event's chip or card where it now stands, else to its last place.

## 5. The event editor's panel

| Element | Value | Constant |
| --- | --- | --- |
| Pinned | the header, 52. Everything else is one scroll: at 800 a new event stands whole (699 of 720); at 480 the panel is 400, its body 348 | — |
| Rows | as built: 40, two lines 52, title 52, label 13, value 13, glyph 16, groups radius 10 | `FormMetrics` |
| Description's trailing buttons | centred on its first line: 6 from the cell's top (0 today) | **`descriptionActionTop`** 6 (`form_metrics.dart`) |

**The description's markdown bar** stands in the header while the description has the keys: between ✕ and Save, in the title's place, so it is above the text at every scroll position and nothing in the form moves. Buttons 28 × 28, glyph 18, pitch 30, with the states of the editor's bar. The room is 331 at 1.0 in `en` (11 buttons) and 287 at 1.3 in `de` (9); the rest scrolls sideways under a fade of 16. Suggestions take the bar's place, as pills of 28, one line. A click on the bar never takes the keys from the text. When the text loses them the title is back, at once; undrawn, it keeps its heading node, level 1.

The 320 ms wait and the scroll of the field to the middle are the phone's keyboard's: here the form scrolls only as far as the caret needs. In the description's own panel the bar is a row under the header, always there: 4 + 28 + 4 and a hairline.

## 6. The pickers

Where this section and the rows F41, F45, F49 and F51 of `docs/macos-calendar-forms.md` §3 differ, the plan is what was built.

**The picker cell** (new, `lib/widgets/picker_cell.dart`, metrics in **`PickerMetrics`**, `lib/constants/picker_metrics.dart`): one day or one month of a small grid. The date picker and month and year use it here; Overview, Charts and the day list open the same two pickers.

| State | Ground | Text, 13, clamped |
| --- | --- | --- |
| Resting | none; row 36 (**`rowHeight`**), shape 28 high, radius 14 (**`cellHeight`**) | w500 `onSurface` |
| Outside the month | none | w500 `onSurface` 65 % |
| Today | accent 16 % | w700 accent |
| Hover; pressed | `onSurface` 8 %; 10 %. On a selected cell `onPrimary` over the fill | unchanged |
| Focused | line 2 `primary`, inside the edge; on a selected cell line 2 `onSurface`, 2 outside it. Only while the keyboard brought the keys | unchanged |
| Selected | accent | w700 on-accent |
| In a range | band of accent 16 %, 28 high, rounded at a week's ends as on the phone | w500 `onSurface` |
| Disabled | none | 38 % (`FormMetrics.disabledOpacity`) |

A day is a disc of 28 with the target of its whole cell, 41 × 36; a month is a stadium of 92 × 28. A busy day's bar is 14 × 3 `onSurfaceVariant`, 30 from the row's top.

**The date picker**, from the top, side padding 16:

| Element | Value |
| --- | --- |
| Switches (*One date / Several dates*; *Month / Year / List*) | the calendar's toolbar switch: 28 high, 12 / w500, clamped; 8 under each |
| Summary (range, several) | 11.5 `onSurfaceVariant`, its slot always two lines; *Clear* beside it, 28 |
| Paging row | 36: chevron 28 (glyph 18), title 15 / w600 with the drop-down glyph, Today 28 (glyph 18), chevron 28; clamped |
| Weekdays; grid | 24, 11 / w600, `CalendarCellMetrics.weekdayRowHeight`; then always six weeks, 216: paging never changes the height |
| Year view | `YearMonthTile`, three across; the month alone, abbreviated (`MMM`, the year stands in the paging row), clamped. The spoken label keeps the year |
| *Repeat the picked dates…* | the phone's group, 40 |

What a click on a day does is the phone's: one date is answered at once. **Keys:** the grid is one stop for Tab. Arrows move a day or a week and turn the page at its end; ⇞ and ⇟ page; ↩ or Space is a click on the day. Paging by a horizontal scroll of the trackpad stays as `table_calendar` gives it.

**Month and year** has no wheels here. From the top:

| Element | Value |
| --- | --- |
| Typed date | the phone's `FormEntryRow` with its keyboard glyph, 40, always there; label and hint `monthYearPickerFieldLabel`, `monthYearPickerFieldHint`; the text selected on opening |
| Its error | 11.5 `error` in a `FormCaptionSlot` with both messages as candidates: its room is always kept |
| Paging row | 36: chevron, the year 15 / w600, Today, chevron; disabled at 1900 and 2100 |
| Months | twelve picker cells, 3 × 4, 144 high; full names (`MMMM`), shrunk to one line where they need it |

A click on a month answers at once, with the day kept or cut to the month's last. *Apply* or ↩ takes the typed date. Today moves to today and answers nothing. The phone's *Today* row and *Type the date* switch are not drawn: both controls are already in sight. As the date picker's second step it goes back to the grid on that month.

**The time pad** keeps its keys and its rules:

| Element | Value | Constant (`picker_metrics.dart`) |
| --- | --- | --- |
| Hour, minute | 72 × 52, radius 10, digits 30, fixed; colon and AM or PM beside them | **`timePartSize`**, **`timeDigitSize`** |
| Active part | `primaryContainer`, line 2 `primary`; the old value at 40 % until a digit is typed, then the digit in full with a caret 2 × 28 | — |
| Caption | 11.5, two lines kept | `FormMetrics.timePadCaptionLines` |
| Keys | 36 high, gap 6, radius 10, 17 / w500, clamped; 4 rows, and AM with PM in a fifth. Not a share of the window's height | **`timeKeyHeight`** 36, **`timeKeyGap`** 6 |
| Hover, pressed, focused | 8 %, 10 %, line 2 `primary` inside; on the filled period line 2 `onSurface` outside | — |

The digits, `:`, `A`, `P` and ⌫ work as they do on the phone's keyboard, never with ⌘, ⌃ or ⌥ held. ↩ is Done, wherever the focus line stands; Space presses the key that Tab reached. The last digit of a whole time still closes the pad.

## 7. Rows and `FormWeekdayRow`

- A row under the pointer: `onSurface` 4 % across the row; with the focus line: 2 px `primary` inside its edge, the group's radius at its first and last row, square between. Trailing buttons keep 28, glyph 16 and their own hover. The switch is part of its row's target. All as built.
- `FormWeekdayRow` (`FormMetrics.weekdayCircleSize`, `weekdayCellHeight` as getters, **`weekdayLetterSize`**): the circle 28 (phone 40), the cell 40 high and a seventh of the row wide (phone 64 high), the letter 12 / w500, clamped (phone 15). Hover 8 % on the circle, not on the cell; the focus line as a picker cell's. The target is the cell, 38 × 40 in a popover. The Generator's weekdays take the same sizes.

## 8. Motion, focus, semantics

- **Motion.** Panel and popover fade in and out in `ShellMetrics.panelFade`, 150 ms; none under reduced motion. A step to a second popover and back is at once.
- **Keys on opening.** The new event's title; the date grid's selected day; the typed date of month and year; the pad; the typed text of a description. Every other sheet has them itself, without a line on anything, and the first Tab reaches its header. Details: the close button, as specified. A search field takes them only where the phone's does.
- **Tab** stays inside the frontmost panel or popover. **On closing** the keys return to the control that opened it, on a step back to the row of the first popover. The editor does not drop its focus before a picker here, which would send Tab back to ✕.
- **Popover.** `scopesRoute`, `namesRoute` with the sheet's title, `explicitChildNodes`; new ids `mac-popover` and `mac-popover-barrier`. A hidden first step is out of the semantics.
- **Days and months.** A day: button, the long date, *already has events*, `selected`. A month: button, name and year, `selected`; new ids `month-year-month-<1…12>`, `month-year-previous`, `month-year-next`. Every id of the phone stays on the same control; ← keeps the ✕'s id.
- **Strings.** None new. ← is `back`; a year's chevrons are `datePickerPreviousYear`, `datePickerNextYear`; the errors `monthYearPickerInvalid`, `monthYearPickerRange`.

## 9. What stays

The phone at every size: its bottom sheets, its wheels, its pad, its tap outside. What each picker answers, the order of the rows, every wording. The palette, `SurfaceRoles`, every identifier. The panel's width, place and scrim; the details popover as the Calendar page's spec has it. The guard and its question. The setting that lets a month pick set the date.

## 10. Lettered defaults

| | Taken | The alternative |
| --- | --- | --- |
| A | A click outside a popover keeps the draft, as its Done would; Esc and ✕ drop it | dropped in silence, as a tap outside does on the phone |
| B | A second popover takes the first's place, with ← | it stands beside the first: no room at 1280 with a panel |
| C | The editor's markdown bar in the panel's header, in the title's place | a row of its own under the header: the form moves down 37 when the text is clicked |
| D | Month and year: a typed date and twelve months | the three wheels, made clickable |
| E | A click on a month answers at once | it selects, and Apply answers |
| F | The time pad keeps its keys, 36 high | the hour and the minute alone, typed |
| G | Popovers beside their row, over the form where the window is narrow | the centred panel below a window of 1152 |
| H | One width, 320, Filter and Repeat too | 360 or 480 for the long ones |
| I | A popover that is too tall scrolls; only a missing anchor makes a panel | a panel when it does not fit, which has 64 less |
| J | Esc on a second step goes back one step | Esc closes both |
| K | No second dimming over a panel | a light scrim under the popover |
| L | Below a toolbar button or a title, beside everything else | beside, always |
| M | A panel as tall as its form, growing downwards | 720 at all times, as today |
| N | Header text stops growing at 1.34 | it grows to 2.0 and stacks the title over the action |
| O | Weekday circles 28 | 32 |
| P | The date picker always shows six weeks | four to six, the height changing with the page |
| Q | The year view's tiles name the month alone | month and year, cut at this width |
| R | The form scrolls only as far as the caret needs | the description moves to the middle, as on the phone |
