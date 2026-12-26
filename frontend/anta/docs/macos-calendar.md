# ANTA for macOS — W4, the Calendar page (2026-12-26)

**Status: IN PROGRESS — C0, the safety net (`517ebb71`), C1, the arrangement (`851ea197`, `e10b20d2`), and C2, the toolbar, the header and the commands (`e53dad8a`, `2f8bc2f1`), are committed with their reviews answered; C3, the cells with titles, is being built. Issue #33, branch `feature/33-macos-calendar`.** One workstream of the program in `docs/macos-program.md`: that record's §5 is the contract (§5.4 is this page), and `docs/macos-seam.md` §4 says how a surface uses the shell. Nothing here repeats them.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred

## 1. How to run this

- Load `program`, `delegation`, `ui-revamp`, `calendar-events`, `calendar-ui`, `ui-language`, `anta-context` and `flutter-principles`; `verify` and `qa-emulator` for a build or a pass. Switch to the branch the status line names.
- Before a brief is written, read `.claude/skills/anta-context/references/mac-shell.md`: how a page joins the Mac layout, as W1 built it. What W1 left for this workstream is in the seam record's §6 and §9, in the entries that name W4.
- A Fable session leads and builds nothing. C0 and C1 need no drawing; C2, C3 and C5 build from the spec of §4, by its sections. Each slice of §7 goes to one `implementer` in a worktree of its own, is committed when its gate is green and read by one `reviewer` from its commit. One `design-reviewer` after C3; the device pass by a `qa-runner`.
- The workstream owns the paths of §6. A hot file of the program's §5.7 — the three ARBs, a metric class, the presenter — is changed by the lead between two slices, on a line in the implementer's report.
- W5, the calendar's sheets, and W6, the other calendar pages, come after it or beside it: this one never edits a sheet's rows, and it leaves the Overview, Report and Checks pages their bodies.

## 2. Why

In the window the Calendar is the phone's page in a wide column: a grid of bars over a panel, a floating add button, a title that is a menu, a swipe that changes the format. At 1280 a cell is about 103 pt wide and shows three coloured bars where it could name the events; at 700 × 480 the grid over the panel overflows by 35 and the Today button lies over the panel's switch (the seam's close, by eye). Nothing on the grid answers a double click, a right click or an arrow key, and the menu bar's Today, Previous, Next, Go to Date and the three formats have nobody to ask.

## 3. Decisions

The lead's, 2026-12-26, from the program's §5.1, §5.2 and §5.4, the survey's area 5 with its unknowns, and what the seam left. The owner overrules any with a word. Append-only.

| | Decision | Why |
| --- | --- | --- |
| C1 | On the Mac the page is the grid beside the day column (`ShellMetrics.dayColumnWidth`), a hairline between them, in every window size: at 700 the grid has 380 and draws the phone's bars. The phone keeps its one column at every width | Program §5.1. Side by side there is nothing to overflow at 480 high |
| C2 | The day column is the phone's bottom panel as it is — its modes, header and cards — without the tail it keeps for the floating button and without its expand button. The toolbar's toggle and View ▸ Hide Day Column put it away; hidden, it stays mounted, so the agenda's place survives, and whether it is hidden is kept across launches as the sidebar's is (seam D36) | P4; survey rows 22, 23, 26. A window's arrangement is set once |
| C3 | The grid fills the height in its three formats; a row's height comes from the layout and reaches the rail's lane. `KeyboardCoupledSize` is not in the Mac's arrangement | §5.4; rows 1–3, 20. `table_calendar` stays the locked version: `shouldFillViewport` is its own switch |
| C4 | A cell names its events where it is wide enough: the number at the top right, a holiday's name on a line of its own, up to four titles, then "+N more", which counts events only and selects the day. A filled chip is an all-day event, a plain one a timed one, a struck one a missed one, in the event's stripe colour. What the day rail draws is not repeated as a title. Under the cell width the spec names the phone's bars come back, and `maxDayBars` and the dots style speak of those bars only | P3, §5.4; rows 4–10, 15–17. The cell's own widget is shared with the picker, the agenda's month, the appearance preview and the guide, which keep the phone's cell |
| C5 | Today is drawn in the user's Today style; the selected day is a tinted cell with a ring, not a filled number. Tints, the rail and the fasting style carry over | §5.4 answers the survey's question; rows 13, 14 |
| C6 | The swipe that changes the format is off on the Mac; the toolbar's switch and View's three items change it. A sideways swipe still turns the page; a vertical scroll turns nothing | Program §5.2: a two-finger scroll never changes something. Rows 29, 30 |
| C7 | The toolbar: the title, plain, the four pages being sidebar rows; Month / 2 Weeks / Week as a switch; Saved filters, Filter with its badge, More; the add button, filled, naming the selected day, in the floating button's place and with its disabled state. The day column's toggle sits at the trailing end. The agenda's search stays in the day column until the toolbar has its accessory slot (W2) | §5.4, §5.1: one filled button per window, nothing on the bottom edge. The seam reserved the slot and left it at 0 |
| C8 | Above the grid stands the app's own header in the Mac's layout: the month's title, which opens Pick a date, then Today and the two arrows as the app's icon buttons with tooltips and ids. The package's header is hidden there | Row 39: the package draws Cupertino buttons on macOS, with no tooltip and no id |
| C9 | The menu bar's commands for the calendar answer while the page is shown — New Event, New Event from Template, Export Events, the three formats, Hide Day Column, Today, Previous, Next, Go to Date — each through the handler its button calls, so that a linked view hears of a date as it does from a tap | Rows 34–38: the handlers are private to a widget rebuilt with the grid, and a bare dispatch would skip `linkedDate` |
| C10 | A click selects a day at once; a second click on it within the double-click time adds an event there, and so does Return. A click on a title selects its day and opens that event. A right click on a day offers New Event and the templates, on the add button the templates, on a title what the event's own menu offers. The arrows move the selected day and turn the page at its edge, where a click on an outside day does too | §5.4, §5.2; rows 27, 28, 31–33. A double-tap recogniser would hold back every single click |
| C11 | The grid takes the keys as one stop: Tab reaches it and leaves it, and the selected day carries the focus line (seam D43) | Row 31; 42 stops would bury the day column behind the grid |
| C12 | An event's details open as a popover anchored to what was clicked — a title in the grid, a card in the day column — one at a time; a click outside closes it and does nothing else; Edit opens the form as a panel. Until the presenter has an anchor the details are the panel every sheet is | §5.4; program §5.2 lets a first build ship a sheet as a panel. Row 44: one slot per page, which a second click must not find taken |
| C13 | An event clicked on another page arrives here with its day selected and its details open (P19), and still does when a page with unsaved input stood over the calendar | Seam §6: that return is dropped today (`app_navigator.dart:966, 1019`) |
| C14 | What the page did on `didPopNext` — settings, the filters' links, the partner re-read, a stale reload, the linked date — it does whenever it is shown again: it hears through `AppNavigator.listen`, and a section that comes back is a page built anew | Row 45. Settings as a panel is the program's P22: the shell tells the pages beneath, and this page builds no listener of its own |
| C15 | An event the day rail draws is named as a title too, and the rail stays. Amends C4 | 2026-12-26, from the render with the rail on: in a cell 103 wide a tracked day showed a line and named nothing. On the phone the rail spares a bar; here there is room for both |
| C16 | The cap of four titles holds in Month; 2 Weeks and Week show as many as their row fits. A page draws titles in all its cells or bars in all of them, by the cell's width (60) and the row's height, judged on six rows in Month so that turning a page never changes the look. Amends C4 | 2026-12-26, from the renders: a row of 340 that says "+2 more" over an empty column; and at 480 high a Month's row is 60, under the 67 one title needs |
| C17 | One toolbar stands over the grid and the day column, and nothing in it moves when the column is put away. A cell with bars keeps the phone's filled selected day; the tinted, ringed cell of C5 is the look of a cell with titles. Amends C5, and says what C7 left open | 2026-12-26, from the renders: at 700 a bar over the grid alone has 241 beside the window's buttons; and "the phone's bars, unchanged" cannot hold beside a tinted cell |
| C18 | New Event from Template is a submenu of the templates, off while there are none; a line stamps its template on the selected day at once, through the handler the picker's choice calls. Says what C9 left open | 2026-12-26, as built in `e53dad8a`: a menu that lists them needs no picker after it |
| C19 | A page title that gives way to the bar's controls stays in the semantics as the page's level-1 heading. Adds to C7 | 2026-12-26: at 700 from zoom 1.3 the title goes in English and German, and a screen reader then finds no heading for the page. Built with the next slice |
| C20 | A second click has one meaning in the whole window: the same place, within the system's double-click time. In the grid it adds an event on the first click's day; on the ground of a panel it does nothing when it belongs to the click that opened the panel. Says how C10 is told | 2026-12-26: a double click on a card or a title opens the details and takes them away again, the panel's ground being there from its first frame |
| C21 | A right click on a day selects it and offers what the template picker does — a new event, the quick alarm where the picker has it, then the templates under a divider; the add button offers the same for the selected day. On an event, its title and its card alike, it offers what its details sheet does, from one list both read. A held mouse button opens nothing. Amends C10 | 2026-12-26: two lists of an event's actions would drift apart; a menu's place on the Mac is the right click, not the long press |
| C22 | The arrows move the selected day by one and by seven, and turn the page where the new day is not on it or is one of its faded days; a click on a faded day turns the page to its month. Where the page shown does not hold the selected day, the grid's focus line stands on the page's own focused day, and the first arrow selects that one. Amends C10 and C11 | 2026-12-26: the header's arrows leave the selected day behind, and the keys would then stand on a day nobody sees |
| C23 | Return, on the main keys and on the number pad, adds an event on the selected day, as the add button does; no other key adds or opens | 2026-12-26: Space scrolls and Escape closes elsewhere in the window |

## 4. The spec

`docs/macos-calendar-spec.md`, from one `designer` pass over real-font renders at 1280 × 800, 1000 × 800 and 700 × 480, light and dark, zoom 1.0, 1.3 and 2.0, in German and Romanian where a string decides a width: the toolbar and what gives way in it, the header above the grid, when a cell takes titles and how many, the cell and its chip in every state, the cell with bars, the frame and the day column, the popover, the pointer and the grid's semantics. Its defaults A–R are taken (its §11); C15–C17 are what they changed here.

## 5. Behaviour

**Must not change**

- The phone's Calendar at every size: its one column, the package's header, the title menu, the floating add button and its long press, the swipe that changes the format, the panel's expand button, the keyboard's coupling. The `calendar` and `alerts` suites and every widget suite of the area green and unedited.
- `CalendarBottomPanel` owns the panel's mode and filters; Saved filters and Filter stay two controls; the day panel's cards and a sheet's rows and their order are the phone's.
- The cell and the bars as the date picker, the agenda's month grid, the appearance preview and the guide draw them.
- What is stored: events, recurrence, presence, the saved filters, the appearance settings; no table, and no setting the phone must understand. `table_calendar` at its locked version, unforked; `pubspec.yaml` untouched.
- Alerts stay opt-in, and nothing here arms one. `SemanticsIds` are never renamed; the Mac's are additions.

**Deliberately changes, on the Mac only:** the arrangement (C1), the format's swipe (C6), where the add button and the formats live (C7), the header (C8), a cell's content and the selected day's look (C4, C5), how an event's details open (C12).

## 6. Facts from the tree

Survey area 5 in `docs/macos-program-survey.md` holds the rows by number, read at `3197f453`: re-grep before editing.

- **Owns:** `lib/pages/calendar_page.dart` and its parts under `lib/pages/calendar_page/`; `lib/widgets/calendar_day_cell.dart`, `calendar_day_bars.dart`, `calendar_bottom_panel.dart`, `calendar_add_fab.dart`, `calendar_header_menus.dart`, `calendar_filter_chips.dart`, `keyboard_coupled_size.dart`; `lib/services/day_bars_resolver.dart`, `day_summary_resolver.dart`; the calendar's part of `lib/controllers/event_sheets_flow.dart` and `lib/utils/sheet_guard.dart`. Shared with W6: the title menu and `app_navigator.dart`'s calendar helpers.
- **The commands exist:** `AppCommandId.newEvent`, `newEventFromTemplate`, `exportEvents`, `showMonth`, `showTwoWeeks`, `showWeek`, `hideDayColumn`, `goToToday`, `goToPrevious`, `goToNext`, `goToDate`, with their menu strings in three languages. `ShellMetrics.dayColumnWidth` is 320.
- **State that survives a rebuild:** selection, focus, format and filters live in the app-wide `CalendarBloc`. The format is not persisted.
- **Left by the seam:** the overflow of 35 at 700 × 480 (`calendar_bottom_panel.dart:374` inside `calendar_page.dart:595`), for which the flow `07_sidebar_small` leaves the Calendar out; `event_sheets_flow.dart:241, 860, 900` raise a message with the page's context while a panel may be open, and should pass the window's area; that the calendar's bars imply no leading when seated is pinned as source text only; the calendar's four bars keep `CalendarViewMenu.titleSpacing` and their own gaps, which D44's title start does not reach.
- **Strings:** "+N more" for a cell is `calendarMoreEvents` (`c413dd45`). The header's tooltips exist (`previous`, `next`, `goToToday`, `monthYearPickerTitle`).
- **In the seam's files, by the lead's word, this workstream's builder adds:** the spec's new constants in `lib/constants/shell_metrics.dart` (the toolbar's switch, badge, add button and gaps; the calendar's header; the popover's gap and margin), and a side for the painter of `SidebarToggleButton` in `lib/widgets/app_sidebar.dart`, which the day column's toggle mirrors. Nothing else there.
- **From the spec's renders.** `table_calendar` speaks a day's content as its date alone (`excludeSemantics`): the holiday's line, the chips and "+N more" are built in `markerBuilder` to be spoken and targeted. A `SegmentedButton` ignores `minimumSize`: its 28 comes from the visual density. The system font is up to 10 % wider than the test's: at 700 × 480 with the sidebar folded the toolbar only just holds German, and Romanian drops its title.
- **From the safety net (`517ebb71`).** `test/widgets/mac_calendar_seated_test.dart` seats the real page over an in-memory database and pins what it does today, each gap named "today: …" for its slice to flip; the flow `mac/60_calendar_day_and_event` drives the same on a build. By slice — C1: at 700 × 480 six weeks overflow by 21 and five leave the panel 41, whose empty day overflows by 35 (the seam's 35 is the day panel's own, `day_summary_panel.dart`: it has to hold in a 320 column too); the row's height is the package's fixed 62, so a grid that fills the height needs it computed; a vertical drag changes the format by mouse and by trackpad, and turning it off must keep the sideways turn; the panel's expansion and the agenda's scroll are lost when the section comes back; a panel over the page sends no `didPopNext`. C2: the add button lies over the panel, at 700 over four days whose clicks it takes; the header's arrows have no label, tooltip or id and are the package's own; the eleven commands are bound to nothing. C3: a cell draws a number and at most three bars, a holiday counted after the events and so hidden in "+N"; its semantics is the date alone, with no id — the flow names its day by date and fails on the days a month ends its week. C4: a second click and a secondary click do nothing, holding the mouse opens the templates, the arrow keys walk the sidebar, no day is a Tab stop. C5: the details are a modal panel centred in the window, a click on another card only closes them, a message is centred in the content area beside them, and an event or a quick alarm asked for over a page with unsaved input opens its sheet before the answer comes.
- **From the toolbar slice.** `calendar_page/bar.dart` holds what the bar shows and the page's commands, `navigation.dart` the one handler of each move; a button and a command call the same one.
  - An arrow, a command and a swipe move the grid's own pages (`_turnPage`, `_gridPages`), and the bloc hears of a month half-way through its slide. Never turn by `ChangeFocusedDay`: the package then reports each page it passes, and quick clicks flip the month back or are lost. A date picked and Today still go through the bloc, for they also select; Today first ends a turn under way.
  - A builder of a cell is told its page's month as `focusedDay`; `markerBuilder` is not, and asks `_monthOfPage(context)`. `state.focusedDay` changes in mid-turn and is no page's month. The package draws the selected day and today through builders of their own, on a neighbour's page too.
  - `ShellMetrics.calendarHeaderHeight` is 44 and the weekday row 24 (`CalendarCellMetrics`, where a cell's sizes go), so rows start 120 below the window's top. The week numbers' column is 28 wide and has no hairlines yet: they come with the titled cells.
  - A `PopupMenuButton` pads its glyph by 8 whatever the theme says: 34 in a bar of 28s unless its `padding` is zero, as `CalendarOverflowMenu`'s now is on the Mac, on all four pages.
  - What gives way in the bar is keyed (`_ToolbarPart`): without a key the next part takes the place, is built anew and loses the keys it had.
  - The add button's right-click (C4) goes to `_CalendarAddButton`; the phone's long press is still `CalendarAddFab`'s. `_addFromTemplate` stamps a template on a day for the menu and the picker alike.
  - The suites mount the window's three buttons (79) and `mac_calendar_toolbar_test.dart` loads the phone's font: without either, what gives way at 700 is not what the window shows. With the title dropped the page has no level-1 heading.
  - An Escape in a panel's first frames goes nowhere: a flow that opens one from a menu needs a step before it.
- **From the titles slice.** A titled cell is one widget, `CalendarTitleCell`, drawn whole in `markerBuilder`, the number included; the package's own builders draw nothing there. A page of bars keeps the phone's cell.
  - The package's detector lies round the cell and answers a click and a long press on whatever in it takes none. A chip and "+N more" are detectors inside it: they win the click, a sideways drag goes past them to the page, and a handler of the package's never hears of a click on them. A double click added to any detector there holds every single click back.
  - `_openTitle` and `_showDay` (`navigation.dart`) are what the two do; `_selectInGrid` selects a day as a click on its cell does, a neighbour's day without turning the page.
  - `_event` in the cell is keyed by the event's id and is a chip's one place for a popover's anchor and the line round it. `_PointerArea` holds hover, pressed and the tooltip, which is mounted only under the pointer; a rebuild of the page does not lose them.
  - Nothing in a cell takes the focus: the grid can be one stop. `CalendarCellMetrics` has the pointer's washes and the selected day's wash and line; the stronger pair of a focused grid is not there yet.
  - The selected day says `selected` in both kinds of cell; a day's titles are nodes inside the day's own.
  - What a cell names is cached per day beside the bars (`_titlesOutputCache`) and dropped with them: an input that changes a title without dropping them shows the old one.
  - Where the toolbar drops its title the page keeps its level-1 heading, undrawn.
  - `calendar_titles.json` fills every day of any month with six events; the flows `60` and `63` bring it themselves, for the suite's seed has nothing on today.

## 7. Slices

| | Builds | Besides the gate |
| --- | --- | --- |
| C0 | The safety net: a widget suite that seats the Calendar in the content as it is, at 1280 × 800 and 700 × 480, and pins what it does today; a `mac` flow that selects a day and opens an event | — |
| C1 | The arrangement: C1, C2, C3, C6 and C14; the day column's toggle and its command | On a build: both sizes, the three formats, the column put away and back, a relaunch |
| C2 | The toolbar, the header and the commands: C7, C8, C9; the calendar's bars on D44's title start | On a build: each menu item's state |
| C3 | Cells with titles: C4, C5 | A profile of a month's swipe with titles on a build |
| C4 | The pointer and the keys: C10, C11 | — |
| C5 | An event's details as a popover (C12), with the presenter's anchor by the lead's hand; C13; the messages over a panel | On a build: an event from Alerts opens here under a dirty form |
| C6 | The close: the `mac` flows whole and `07_sidebar_small` with the Calendar back in it, the design review, the references, the pull request | The `calendar` and `alerts` suites on the emulator |

## 8. Definition of done

1. With `MacLayout.active` false: the suite green, the goldens unchanged, the `calendar` and `alerts` suites green on the emulator.
2. On the macOS QA build at 1280 × 800 and 700 × 480, light and dark, en / de / ro: no overflow; the grid fills the height in the three formats; a cell names up to four events at 1280 and draws bars at 700; the day column goes away and comes back, and is as it was left at the next launch.
3. Every calendar item of the menu bar acts, and is disabled under a panel; a date reached by a command reaches a linked view.
4. A double click and Return add an event on the day; the arrows cross a month's edge; a right click offers the templates; Tab reaches the grid and leaves it.
5. An event's details open from a title and from a card, one at a time, and from another page (P19).
6. Text zoom 1.3 and 2.0: no clipped label in the toolbar, the header or a cell.
7. The `mac` suite green with the Calendar's flows in it, and `qa errors --strict` clean.

## 9. Deferred

- **The toolbar's search** (C7): with the accessory slot W2 builds — and only from about 1000 wide: at 700 the toolbar has no room for a field (the spec's §1).
- **A vertical scroll through the weeks** (C6): the package pages sideways; scrolling a month's rows under the wheel is a different grid.
- **Popovers for the page's other sheets** — Pick a date, the filter, the saved filters, the templates: W5, once the presenter anchors one.
- **A click outside a popover that also acts** on what it hits (C12).
- **The day's turn at midnight.** In a window left open overnight the add button's "Today", the ring round today and the agenda's groups stay on yesterday until something redraws them. The phone has the gap too, and is seldom left open that long. One notice of a new day, on a timer and on waking, belongs to the shell and not to this page.
- **The net's colours in dark.** Green 3.63 and red 3.31 to 1 on the header's ground, where text wants 4.5 (`calendar_colors.dart`; light 4.87 and 5.34). One definition serves the phone's header, the day panel and the bars: a change on `main`, for both layouts.
