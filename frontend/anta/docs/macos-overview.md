# ANTA for macOS — W6, the Overview, the Report, Checks and Linked views (2027-01-01)

**Status: PLAN, slices 2 and 3 first — issue #40, branch `feature/40-macos-overview`, cut on 2027-01-01 from the rehearsal of the notes, the editor and the Calendar page (`deb0a569`); it takes in Settings (W9), Counters and Charts (W8) and the calendar's forms (W5) by merges as their slices are reviewed, and goes into `main` after them (program §6).** Program: `docs/macos-program.md`, row W6, P15, P19, §5.8. Visual spec: `docs/macos-overview-spec.md`.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Open and deferred

## 1. How to run this

- Load `program`, `delegation`, `ui-revamp`, `calendar-events`, `calendar-ui`, `ui-language`, `anta-context`, `flutter-principles`; `l10n` for slice 1; `verify` and `qa-emulator` for a build or a pass. Switch to the branch the status line names.
- Before a brief is written, read `.claude/skills/anta-context/references/mac-shell.md` and `calendar-events/references/surface-rules.md`; for slices 1 and 6 also the head comments of `shell_controller.dart` and `page_seat.dart` and, in `docs/macos-calendar.md`, C31 to C37; for 5b, `docs/macos-calendar-forms.md` §3 and §6.
- **Three pieces start at once**, in a worktree each: slice 2 (the Report's body), slice 3 (the month's grid) and the strip of a check (the first part of 5a). They touch no file of the shell and none another stream is writing, but for the one id the strip adds to `semantics_ids.dart`. **Everything else waits**: for Settings' first three slices (the panel and the shell's files, the roads, the Mac's words), for Counters and Charts' first (a section's list with its detail, the search field for notes alone, leaving by the seat), and for the calendar forms' first, third and fifth (the popover, `year_month_tile.dart`, the Calendar page's own files). Slice 7 needs Settings' fourth and fifth as well. Each comes in by a merge of its branch once it is reviewed.
- Then slice 1 alone; after it 4 beside 5b; then 6; 7 whenever its needs are in. Each goes to one implementer and to one code review from its commit; 5b gets a second (V33). One design review after slice 6.

## 2. Why

On the Mac the three pages are the phone's, stretched over the window: a day card 1,000 wide whose name is far from its time, a month with bars where the Calendar has titles and its days below the fold, a year of eight columns with four tiles left over, a Report in one column with both charts out of sight, a check that covers the list it was opened from. About 180 of height goes to controls before anything is shown, and the title is a menu of pages the sidebar lists already. After this stream each page uses the width: a second column beside the Overview's month and list, a year that stands whole, the Report and a check in two columns of cards, the checks beside the open one.

## 3. Decisions

V1 to V20 are the designer's recommended options (2027-01-01), taken by the lead under P27 and reversible: the letter of each stands in brackets, as it is listed for the owner. V21 on are the lead's answers to what the audit of the same day found open; **(differs)** marks a row that is not what the spec says. Append-only.

| | Decision | Why |
| --- | --- | --- |
| V1 (A) | A click on an event opens the Calendar over the page, on its day with its details; the page waits beneath, with a way back | As its own section, the page would be rebuilt on the way back and lose its place. See V21 |
| V2 (B) | In the Overview's Month a picked day is the companion's only one, with ✕ for the whole month | The phone's rule; a column that only scrolls there makes the day hard to pick out |
| V3 (C) | Year shows one year to a window, turned by ‹ › | A whole year without a scroll, even at 700 × 480; rules out the phone's endless years |
| V4 (D) | Each kind of the Report's cards has its column; the person's own order holds within it | Filled by height, a card changes sides when the month turns. See V29 |
| V5 (E) | Checks opens on the check last shown while the app runs, else on the first | One click less than an empty detail |
| V6 (F) | On the Overview ⌘1, ⌘2, ⌘3 are Year, Month, List | The order on the switch. So ⌘1 is the year here and the month on the Calendar |
| V7 (G) | At 700 × 480 the companion stays open until it is put away | As the Calendar's day column |
| V8 (H) | The Overview's search field is always in the toolbar | As over the notes; the phone's search button and row are not drawn |
| V9 (I) | Month's companion opens on today, in another month on the first | The earlier days stand above it |
| V10 (J) | The day cards are at most 640, with the companion and without it | Putting it away moves nothing |
| V11 (K) | The Report's charts are read under the pointer and never held | A click opens the page that lists every value |
| V12, V13 (L, M) | The Overview's month stands on the page's ground, not on the Calendar's lighter one; the neighbours' days show their number alone | The ground does not change between Year, Month and List; the count above is this month's |
| V14 (N) | The companion's button stays in Year, off | The other buttons do not shift |
| V15 (O) | A check's row has one line of caption, cut, with the whole in a tooltip, and no chevron | More checks fit; the detail is beside it |
| V16 (P) | The strip reads a period in the card's second line | A tooltip comes late and covers other weeks |
| V17 (Q) | That a page is linked is said in its More menu | On the phone it is the title's menu, which the Mac does not have |
| V18 (R) | *Show as list* leaves the Report for the Overview's section; Back does not return | Else there would be two Overviews |
| V19 (S) | The Report's last group ends the end column | Across both it is further to scroll |
| V20 (T) | With nothing linked, the pane has the *Add link* row beside the + | |
| V21 | **The road of V1 is the Mac's alone.** On the phone a click on these three pages opens the event's details in place, and keeps doing so | P19 and the spec say "as on the phone"; that is true of an alert's event only. The alternative is open: §9, 1 |
| V22 | The road is built once, in slice 1, for any page that names its column; an alert's click takes the same one. Alerts does not wait for it | One piece in the shell, not two |
| V23 **(differs)** | Where the person linked the page's period to the Calendar's date, the link wins: the page comes back with the period the link says. "As it was left" holds for a page without a link. Nothing is built to silence the link | The link is the person's own setting, and the Calendar did move |
| V24 **(differs)** | "Show less" in one of two columns holds the clicked row still, as on the phone; the other column moves by what left | One scroll holds both columns: with rows leaving above the click it cannot keep both |
| V25 | When the Report is computed anew, the correction that keeps the reader's place is carried by a sliver of this stream's own, or lifted above the two columns. Slice 2 proves it in each column in a widget test before anything else is built on them | Flutter's own group of columns drops it (§6) |
| V26 | On the Mac a year's tile takes the radius of a group of rows, 10 (`RowMetrics.groupRadius`); the phone keeps 12 (`OverviewListMetrics.yearTileRadius`) | One radius for cards and tiles |
| V27 | The Mac's year grid names its own count, 4 in the window and 2 in the companion; `YearMonthTile.columnsFor` stays as it is | The phone, the date picker and a guide read it, by width |
| V28 | The id `check-detail-mark-<yyyy-mm-dd>` takes the first day of what the mark stands for: a month's first for a daily check, whose marks are months | |
| V29 | V4 stands against the program's §5.8, "down the left column and then the right"; the program's record gets a line that says so | V4 is the later and closer look |
| V30 | Exceptions to the program's §5.5, "every toolbar button and every context-menu action is also a menu command": Saved views, Filter and Edit have none, as on the Calendar page; nor have Export report and Share report, which stay in the Report's last group; nor a check's *Pause* and *Duplicate*, which stay in its menus. *Export Events (.ics)…* is the File menu's line on all three pages, as the spec's §5 says | The Calendar page set the first three; the others act on one card or one check, and the File menu has the export a Mac user looks for |
| V31 | The opening of a check from a notification is left as it is (`servesCheckOpen`), and its suite is the proof | A Mac rings nothing, so no such click arrives there |
| V32 | The window's search field is kept to lists of notes by Counters and Charts' first slice; this stream only makes sure that Checks' list counts as "not notes" | One writer for the rule |
| V33 | A second code review for the slice that turns the check editor's small sheets into steps (5b) | A draft could be lost |
| V34 | Checks opens on the check shown last, or on the first that needs no repair. ↑ and ↓ only put the ring on a check that must be repaired; Return and a click open its editor | A panel must not open by itself, from a page's opening or from an arrow key |
| V35 | After *Duplicate* the open check stays, and the copy's row is shown in the list | The list stands beside it; the phone leaves for the list only to show that row |
| V36 | For a screen reader the strip is one adjustable node, and the mark being read is the one node under it, with its id | A node for each mark would be up to 53 stops |

## 4. The spec

`docs/macos-overview-spec.md`: §1 what the three pages share, §2 the Overview, §3 Checks, §4 the Report, §5 pointer, keys and menu bar, §6 an event clicked here, §7 Linked views, §8 empty, loading, failed, §9 semantics and strings, §10 what stays, §11 the letters. Where it and §3 above differ, §3 holds. Out of date in it:

- §6 "As on the phone" (V21), and "as it was left: … period" for a linked page (V23). §4 "leaves the other column where it was", for "Show less" alone: folding by a group's header keeps both (V24).
- §2 "`YearMonthTile.columnsFor` answers 4 … and 2 … at every width" (V27). §1 puts the three numbers of the card columns into `shell_metrics.dart`: they live in the new file of slice 2, which may not wait for that file's writer.
- Not a contradiction: a click on an event leaves for the Calendar (§6), a right-click acts in place (§5). The two differ by design.

## 5. Behaviour

- **All three.** One toolbar with the page's name as plain text. Under it the period, whose title opens the phone's period menu, with ‹ Today › at the end; ⌘T, ⌘← and ⌘→ do the same. One size of title per mode, so that turning the periods moves nothing. More is the Calendar's menu and says what the page is linked with. **Linked views** is a page of Settings: a row of two lines per link, which opens its form as a panel, and + in the header.
- **Overview.** Year · Month · List in the toolbar's middle, then Saved views, Filter, More, search and the companion's button; what gives way in a narrow window goes by one sum of widths. **List**: the day cards beside the year's twelve tiles, which follow the scroll and jump to a month; they replace the scrubber. **Month**: the Calendar's cells with titles, filled with what the Overview lists, beside the month's days; "+n more" picks the day. **Year**: twelve tiles, 4 × 3, filling the window; a tile opens its month. One choice for the companion in both modes, ⌥⌘I, kept on this Mac.
- **Checks.** The list with its period and counts at the left, the check beside it. In the check's strip a week is read by passing over it or with the arrows, and opened by a click or Return in a popover; for a daily check a mark is a month and scrolls to it. The editor is the 480 panel, Rule, How often and Notice beside their row. A check that must be repaired opens its editor. Deleting the open check, here or on another device, leaves the detail empty.
- **Report.** Goals, Insights, Due soon, Totals, Records, Months, Categories and By tag at the start; Over time, When, Balance, Missed, Ahead and the last group at the end. One scroll for both; one column, in the phone's order, under 708 or where a side has no card. What opens a detail page on the phone opens it one level deeper here, with ‹ Report.
- **An event clicked** in a list, the grid, a card or the period's popover: the Calendar covers the whole content area, in Checks the list too, and its bar begins with ‹ Overview, ‹ Report or ‹ Checks. That, ⌘[ and Go ▸ Back lead back to the page with its mode, scroll, search, folds and open check. The sidebar keeps the page's row, and any row leaves both; the next launch opens the page. From the period's popover the popover closes first, and its mark stays picked for the way back.

**Must not change**

- The phone at every size: these pages, their routes, bands, scrubber, search row, event details in place, strings and ids; the guides' stages, which draw the same widgets.
- What each page computes, its periods, what a filter means, the cards and their switches, every menu's entries and order, the rows inside every sheet. What a link does. What is stored, except one new choice of this Mac (`macYearColumnHidden`). No table. The palette and the painters' colours.
- A Report computed anew keeps the reader's place. A check's period nav is live while it reads. The list of checks stays mounted while it is covered: it owns the bloc both columns read.

**Deliberately changes, on the Mac only:** V1 to V33.

## 6. Facts from the tree

Read on `897e185e`, nothing run; the streams named in §1 will have moved lines. `lib/` is left out. "Nav" is `services/app_navigator.dart`, "SC" `services/shell_controller.dart`, "OV" `pages/calendar_overview_page`.

**Slice 1, the shell**
- **The road.** `toCalendarOccurrence` (Nav:1199–1239) ends, with only the shell in front, in a root push that is stamped as the Calendar: it takes the page's place. To build from: `place()` seats a page without a destination as `deeper` (SC:553 on), `reportDetail` is the model (SC:30, :78), `backSeat` (SC:791) finds the page beneath, so ⌘[ works. To add: a value of `UnstampedPage`, its entry in `shellPlaces` (SC:64) and a branch that knows the asking column. **Without an asker a deeper page goes over the list** (`_columnBelow`, SC:627): on Checks into a column of 300. **A second ask stacks a second Calendar:** `_isCalendar` (Nav:699) sees the home's section and the name of a route, not a page lying deeper. The ask has to reach the live one, by `pendingCalendarOccurrence` (Nav:1162, served at `pages/calendar_page/notices.dart:138`). `main.dart:617, 710, 731`, `pages/alarm_page.dart:251` and `pages/sync_settings_page.dart:60` call the road too: its default stays. Alerts will call it from `pages/alerts_page.dart:377, 715`.
- **Covering the list.** `hasList` (`widgets/app_shell.dart:400`) decides the columns, the search field and the detail's end inset at once, and `_isSeen` (SC:485) takes a list's page as always seen. To build from: `PutAway` with `ExcludeFocus`, as the Calendar's day column. Focus, commands, the hairline, the leading inset and the search all have to ask the new flag.
- **Checks as list and detail.** `UnstampedPage.check` has no place, so a check is a route over the window (Nav:1564). Its `_leave` (`pages/calendar_check_detail_page.dart:222–231`) pops or removes its route: seated, that is the shell's home, which refuses the pop (`app_shell.dart:47–54`) and would be taken by the removal. By the seat where it is seated (`PageSeat.leave`, SC:1251), by the route on the phone. `_duplicate` (:261) and the gone check (:517) both call it. `noNoteOpen` is fixed at `app_shell.dart:728` until Counters and Charts' first slice makes it the section's.
- **The menu's words.** An optional label on `AppCommandBinding` (`services/app_commands.dart:100`), copied in `_behindPopup` (:121), read at `widgets/app_menu_bar.dart:244–248`. The two titles of `hideDayColumn` (`widgets/app_menu_model.dart:275–277`) both vary with the page. This part can leave the slice if it grows. **The companion's choice:** `DayColumnHidden` is the model (`services/sidebar_hidden.dart:58`), one line at `main.dart:864–866`.
- Suites: `app_shell_test`, `app_shell_wiring_test`, `shell_columns_test`, `shell_golden_test`, `app_menu_model_test`, `app_menu_bar_test`, `app_navigator_check_tap_test`, `calendar_check_detail_page_test` (the route's form only), `day_column_hidden_test`.

**Slice 2, the Report's body**
- **The refold.** `_RenderAnchoredLabel` (`widgets/report_body.dart:1615`) keeps the reader's place by answering `scrollOffsetCorrection` (:1672). Flutter's `RenderSliverCrossAxisGroup` never reads it, `SliverMainAxisGroup` does (`rendering/sliver_group.dart:336`): the correction is lost and that column has no extent for that pass. One label of one column is the anchor. A label reads `precedingScrollExtent`, which in two columns is its own column's.
- **The cards** come from `_card(kind)` (:878), one list of slivers each, in one group (:713): split by kind, behind the gate of the Mac, since a guide draws `ReportBody` too. The slack at the end (:724–735) stands outside the group and stays after both columns; the last group is `_buildFooter` (:1395). Two compared cards stack by themselves under 600 (:567); measured captions take the column's width, not the window's.
- **"Show less"** is `foldBackInPlace` (`widgets/report_group_stack.dart:473`), one jump of the one scroll (V24). `ReportMetrics.tileValueSize` (:68) becomes a getter and its three readers in `widgets/report_totals_card.dart` (:157, 299, 302) lose their `const`. Suites: `report_body_test` (one column), `report_group_stack_test`, `report_totals_card_test`, `mac_sizes_test`. **No picture of the Report exists.**

**Slices 3 and 4, the month's grid and the Overview**
- **The grid.** `AgendaMonthGrid` (`OV/body.dart:321`) is read by the day list and a guide too, the Calendar's table is bound to that page: a new widget over `CalendarTitleCell`, `CalendarDaysOfWeek` and `DayTitlesResolver.resolve` (`services/day_titles_resolver.dart:107`), which leaves both alone. What a day holds under the Overview's filters is answered at `OV/queries.dart:132–165`. `CalendarTitleLook.of` takes `scheme.surface` (`widgets/calendar_title_cell.dart:147`): a parameter that defaults to it; its one caller is `pages/calendar_page/table.dart:246`. **The openers:** `OV/row_actions.dart:35`; on the Mac there is no trip of a sheet to park states for, the page hears itself covered and shown again. Picked day: `OV/navigation.dart:171`, `OV/data.dart:628`, ✕ at `OV/body.dart:405`.
- **List:** the month at the top is computed already for the scrubber (`OV/body.dart:215, 260`). **Year:** `AgendaYearScroll` (`OV/body.dart:54`) is one long scroll; `MonthDotMatrix` only shrinks today. **The period line.** `CalendarMonthHeader` takes a `DateTime`, measures twelve month names, has the Calendar's ids and a Today that is always on. The toolbar's model is `fitCalendarToolbar` (`widgets/calendar_toolbar.dart:40`). The phone's search: `OV/chrome.dart:128, 152`.
- Suites: `calendar_title_cell_test`, `calendar_page_mac_golden_test`, `agenda_month_grid_test`, `calendar_overview_page_test`, `_filter_test`, `_linked_date_test`, `agenda_year_scroll_test`, `month_dot_matrix_test`, `calendar_header_menus_test`, `overview_page_golden_test`, both `overview_*_benchmark_test`; flows `calendar/05, 23–25, 35`.

**Slices 5a and 5b, Checks**
- **The strip** is one node with no tap (`CalendarCheckYearStripRow`, `widgets/calendar_check_year_strip.dart:447`), its marks 16 high. `CalendarCheckStripPainter.tileOf` (`widgets/calendar_check_strip.dart:211`) gives each mark's place. **Two columns:** `_shown` (`widgets/calendar_check_detail_body.dart:236`) feeds `CheckReadingDim` (`widgets/calendar_check_year_list.dart:37`) in parts that match start and end already; it must lay two groups, keep one structure while it reads, and measure by a column's width.
- **Openings:** a row (`pages/calendar_checks_page.dart:758`) and a notification (:264) both end in `_open` (:289), or in the editor where `editsOnOpen` says so; clicking the open check again must not replace it. Nothing remembers the last check. The row is a `FormMeterRow` with a chevron (`widgets/calendar_check_list_row.dart:119`). **The period's sheet** is a `filler` without an anchor and closes its own route (`widgets/calendar_check_period_sheet.dart:87–98, 246`), which is safe while the popover is a route of its own. It is no seat: what it opens has to be asked for with the page's context. `CheckEditorFlow` (`controllers/check_editor_flow.dart`) serves both pages. Suites: `calendar_check_strip_test`, `_year_list_test`, `_detail_body_test`, `_detail_page_test`, `_list_row_test`, `_period_sheet_test`, `_editor_sheet_test`, `_rule_`, `_number_`, `_length_` and `_notice_sheet_test`, `calendar_checks_page_test`, `_open_test`, `_reveal_test`; flows `calendar/39–42`. **No picture of Checks exists.**

**Slices 6 and 7, the Report's pages, the way back, Linked views**
- **The openers:** `pages/calendar_report_page.dart:953`, `pages/calendar_check_detail_page.dart:481`. **The way back:** the Calendar's bar is a raw `AppBar` with no leading when seated (`pages/calendar_page.dart:316`); `ShellBackButton` and its `labelWidthOf` (`widgets/shell_back_button.dart:226, 248`) join the sum of `fitCalendarToolbar`. **The link:** `_linkedDate.picked(day)` (`pages/calendar_page/notices.dart:196`) is what V23 leaves alone.
- **The detail page** uses `SettingsAppBar`, which has the way back. **The charts** are one `InkWell` over a painter each (`report_trend_chart.dart`, `report_when_chart.dart`); the reading of Counters and Charts sits in its own plot and is not reusable. *Show as list* is done already (`AppNavigator.toCalendarOverviewLook`). The event's menu is `EventSheetsFlow.openMenu`, used as it is. **Linked views** is `ListTile`s in a `SettingsSectionList` (`pages/calendar_linked_views_page.dart`), its form `CalendarLinkSheet.show`; no slice of Settings lists the page.
- Suites: `calendar_report_page_test`, `calendar_report_detail_page_test`, `report_detail_bodies_test`, `report_trend_chart_test`, `report_when_chart_test`, `calendar_linked_views_page_test`, `calendar_link_sheet_test`; flows `calendar/28, 32–37, 43–47`, `mac/12, 60–65`.

## 7. Slices

| | Goal | Owns | Needs | Proofs of its own |
| --- | --- | --- | --- | --- |
| 1 | The shell: the road (V21, V22), the list covered, Checks' places and its leaving, the menu's words, the companion's choice; every string, every other id and the shared numbers of W6 | `shell_controller.dart`, `app_navigator.dart`, `app_shell.dart`, `app_commands.dart`, `app_menu_model.dart`, `app_menu_bar.dart`, `sidebar_hidden.dart`, one line of `main.dart`, `calendar_check_detail_page.dart` (`_leave`), `shell_metrics.dart`, `settings_keys.dart`, `semantics_ids.dart`, the ARBs | Settings 1 to 3; Counters and Charts 1 | `shell_columns_test`, `app_shell_wiring_test`, `app_menu_*`; `mac/00, 08, 22, 24`; a second ask finds the live Calendar; by hand: the open check deleted, ⌘[ from a covered list at 700 |
| 2 | The Report's body in two columns, the shared sliver of columns | `report_body.dart`, `report_group_stack.dart`, `report_totals_card.dart`, `report_metrics.dart`, the sliver and its three numbers (new) | — | **First** a refold in each column (V25) and the phone's picture of the Report; then "Show less" and a group's header in each column; pictures at 1280 and 700; flows `28, 32–37` |
| 3 | The month's grid as a widget of its own, not yet shown anywhere | the grid and its suite (new), `calendar_title_cell.dart` | — | `calendar_title_cell_test` and `calendar_page_mac_golden_test` unchanged; a picture, light and dark |
| 4 | The Overview: toolbar, period line, its three modes, the companion, the road | `OV` and its page, `calendar_month_header.dart`, `year_month_tile.dart`, `month_dot_matrix.dart`, `overview_list_metrics.dart`, `calendar_header_menus.dart` | 1, 3; the forms' 3 and 5 | `overview_page_golden_test` unchanged for the phone; both benchmarks; flows `05, 23–25, 35`; `mac/04, 07, 09` |
| 5a | A check's body: **the strip first**, as a part of its own; then the two columns | `calendar_check_strip.dart`, `calendar_check_year_strip.dart`, `calendar_check_metrics.dart` and one id; then `calendar_check_detail_body.dart`, `calendar_check_year_list.dart` | the strip —; the columns 2 | The phone's picture of a check **first**; the strip's suite with pointer, keys and reading; the row's height unchanged; a read under way in two columns |
| 5b **(second code review)** | Checks as list and detail: band, rows, last shown, the period's popover, the editor and its steps | `calendar_checks_page.dart`, `calendar_check_detail_page.dart`, `calendar_check_list_row.dart`, `calendar_check_period_sheet.dart`, `calendar_check_editor_sheet.dart`, its four small sheets, `check_editor_flow.dart` | 1, 5a; the forms' 1 | A draft kept through every step, left by ←, Esc, a click outside and ⌘Q; open, reveal and tap suites; flows `39–42`; a new `mac` flow |
| 6 | The Report's pages, the charts under the pointer, the road from Report and Checks, the way back in the Calendar's bar | the two report pages, `calendar_check_detail_page.dart` (`_openEvent`), `report_trend_chart.dart`, `report_when_chart.dart`, `calendar_toolbar.dart`, `calendar_page.dart`, `calendar_page/` (bar, notices) | 1, 2, 4, 5b; the forms' 5 | `mac/12, 60–65`; each page and back, with the period's popover open, with a linked period (V23); by hand ‹ Report after a trip |
| 7 | Linked views in Settings | `calendar_linked_views_page.dart`, `calendar_link_sheet.dart` | Settings 4 and 5; the forms' 1 | Its two suites; flows `43–47` |

- **Side by side:** 2, 3 and the strip of 5a from the first day, with no shared file. Later 4 and 5b, if 5b takes the period line from 4 or keeps its own band. Slice 1 is the likeliest to grow: the menu's words can leave it. In slice 4 the Year can stand apart.
- From slice 4 to slice 6 the Calendar over the Overview has ⌘[ and Go ▸ Back alone, without ‹ Overview in its bar: nothing of this stream goes into `main` between the two.

## 8. Definition of done

Each slice: the gate (`verify` §0), its proofs, its reviews answered. At the close: the `mac` suite whole on a build; the phone's `calendar` suite; a design review (en, de, ro; light, dark; zoom 1.0, 1.3, 2.0; 1280 × 800 and 700 × 480) of: the Overview in its three modes, a picked day, the companion away, a list over two years; the Report with a group folded and with one side empty; Checks with the strip read, the popover from a row and from a mark, none, none open; the Calendar over each page with its way back; hover and focus on a tile, a check, a card. Its weak spots are known: the current tile stands out by 1.13 : 1 alone in light, its heavier name carries it; the toolbar at 700 is the tightest line in German and Romanian. The references (`mac-shell.md`, `surface-rules.md`, `file-map.md`, `semantics-ids.md`, `feature-areas.md`); the program's line of V29; a pull request.

**Must not change:** the program's §5.6, the list in §5 above, and on the phone:

| Change | What would notice |
| --- | --- |
| The three openers of an event; how a check's page leaves | `calendar_overview_page_test`, `calendar_report_page_test`, `calendar_check_detail_page_test` |
| The Report's body split by kind, a guide's stage with it | `report_body_test` for what it holds; for its look **nothing**: slice 2 draws the phone's picture first |
| The tiles' sizes, the dots' scale | `agenda_year_scroll_test`, `month_dot_matrix_test`, `overview_page_golden_test` |
| The parts that dim while a check reads, the strip's height | `calendar_check_detail_body_test`, `calendar_check_year_list_test`, `calendar_check_strip_test`; for the look **nothing**: 5a draws the phone's picture first |
| More gains *Linked views* | `calendar_header_menus_test`: the phone's menu is as it was |
| A total's figure as a getter; the cell's ground as a parameter | `report_totals_card_test`; `calendar_title_cell_test` |

## 9. Open and deferred

1. **The owner's: where an event clicked here opens.** As built, the Calendar over the page (V1, V21). The alternative is the phone's way, the details in place. Turning round costs a slice and its review. **For the owner's eyes, on a build:** how smoothly two long columns scroll and fold (the frame time), and the heights of a check's row, 54 and 66. No test shows either.
2. **Settled by a slice:** how a lost refold looks, a frame or longer (2, its first test); whether the strip's target of 28 fits its row without growing it (5a, a picture); whether the period's popover can still be open when the Calendar takes its place, and whether the editor's draft survives its steps (5b and 6, by what the forms' first slice built). **Not read by the audit:** the callers of `agenda_year_grid.dart`, the inside of `report_band.dart`, the check editor's small sheets line by line. Slices 4, 6 and 5b read them before they plan.
3. **Left to others:** an alert's click takes the road from its own page (W7); the Report's export row, which saves a file (W10, its last slice); what these pages read again when Settings' panel closes (W9, P22). The German and Romanian of the new strings have had no native reader.
