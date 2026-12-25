# ANTA for macOS — program record (2026-12-25)

**Status: PLAN.** The UI foundations are decided (P1–P8, the owner, 2026-12-25) and the survey ran the same day (§4; its tables are `docs/macos-program-survey.md`). Five decisions wait for the owner (§7: O3, O4, O6–O8). No workstream exists and nothing is built.

Contents: §1 How to run this · §2 Goal, non-goals, done · §3 Decisions · §4 Survey · §5 Shared contracts (§5.1 the shell, §5.2 how a phone pattern arrives on the Mac, §5.3 sizes, §5.4 the calendar, §5.5 commands, §5.6 must not change, §5.7 hot files) · §6 Workstreams · §7 Open decisions · §8 Deferred

## 1. How to run this

Load `program` and `delegation`, and `ui-language` for anything visual. This record is edited on `main` only, by the session that leads the program; that session builds nothing.

- **Next: the owner's answers to §7** (O3, O4, O6–O8), written into §3 as P9 onward.
- **Then the split** into §6, from §4 and the tables in `docs/macos-program-survey.md` (read one area at a time, by its `## Area` heading), the seam first, and "done" in §2 made final.
- A workstream session finds its row in §6, switches to its branch and reads its own record. Here it reads §5 only.

## 2. Goal, non-goals, done

The owner, 2026-12-25: "lay the foundations to UI design for this app on macos … how would navigation be on macos, because a macos app needs to be different than a mobile app, what would the most apple aligned way … How would the calendar look? … we have a way bigger screen space". The design came first and alone ("Let's only create the design, not the code itself"), and the mock was answered "Looks amazing, yes!".

- **Goal.** ANTA on the Mac as a Mac app — a sidebar, columns, a menu bar, pointer and keyboard — on the app's own palette, rows and wording.
- **Non-goals.** A second design language; any change to the phone; new features (a week with hours, P8); real system glass (P7); Windows, which may inherit the wide layout later but is checked by nothing here.
- **Done** (provisional until the split): the whole suite and the phone goldens unchanged; on the macOS build, at 1280 × 800 and in a compact window, every sidebar destination opens and every action the phone offers from an app bar, an overflow menu, the bottom bar, the FAB, a long press or selection mode is reachable by pointer and from the menu bar; text typed just before ⌘Q or a closed window is there at the next launch; light and dark, en / de / ro.

## 3. Decisions

Asked as lettered options over the mock — https://claude.ai/artifact/JNEfvM2h13KqQGgzrNWZ5w, four boards, light and dark — and the owner took the recommended option on all eight (2026-12-25). Append-only.

| | Decision | Taken | Not taken | Why |
| --- | --- | --- | --- | --- |
| P1 | Sidebar rows | The drawer row for row — Calendar: Calendar, Overview, Report, Checks, Categories, Alerts; Notes: All notes, Recent, Counters, Charts — then the folders | One Calendar row, its pages as a toolbar switch | Nothing to relearn: the drawer made permanent, the fixed rows above the list that grows |
| P2 | Folders | A tree in the sidebar: the root folders and one level under them; deeper levels through the list column | One "Folders" row, the list drilling as on the phone | Fewer nested levels on a large display; two levels is the platform's limit for a sidebar |
| P3 | Month cells | Event titles in the cell; the phone's bars when a cell is too narrow for a title | The bars at every size | The room the larger screen gives goes to the one thing the phone cannot show |
| P4 | Day panel | A column on the right, hideable | Under the grid | The grid keeps the whole height, and the panel is the same widget |
| P5 | A form's chrome | The phone's header on the panel (✕ · title · Save), with Esc and ⌘↩ | Cancel and Save at the bottom right | One chrome for both platforms, and the action does not move when the form grows (§8 keeps the other) |
| P6 | Sizes | Mac density (§5.3) | The phone's sizes | At the phone's sizes it reads as a tablet app |
| P7 | Sidebar look | An inset tonal panel in the app's own roles | Real system glass through native code | The current system sidebar's shape with no native dependency (§8) |
| P8 | A week with hours | Not in this port | A time grid as a new view | A new feature, not a port; Month / 2 weeks / Week stay the grid's three formats |

## 4. Survey

Ran on 2026-12-25: twelve `auditor` runs, about 3 M tokens together, one table each in `docs/macos-program-survey.md`. Nothing was run on a device, so an effect on a real Mac is PLAUSIBLE until a pass shows it; a claim marked ✓ below was read again in the source by the lead. **Question:** what does this area need to live in the shell of §5 — which routes it pushes and from where, which sheets, menus and dialogs it opens and how, which gestures have no pointer or keyboard equivalent, which layouts assume a phone's width, and which platform pieces do nothing on macOS today? **A finding** is one such place: `file:line`, what §5 asks of it, effort S / M / L, the risk, what is unknown. No area runs a Flutter process.

| # | Area | Paths |
| --- | --- | --- |
| 1 | Shell and navigation | `lib/main.dart`; `lib/services/`: `app_navigator`, `navigation_history_service`, `pending_navigation`, `recent_destinations_service`, `window_insets_resync`; `lib/models/nav_destination.dart`; `lib/widgets/`: `app_drawer`, `drawer_sync_status`, `app_bootstrap`, `app_system_bars`, `app_bar_heading`, `unified_app_bars`, `leading_nav_pair`, `route_subscription`, `keyboard_inset_guard`, `keyboard_coupled_size`, `lock_screen_curtain`, `app_loading_bar`; `macos/Runner/`; the keyboard plumbing app-wide (`Shortcuts`, `Actions`, key handlers) |
| 2 | UI language primitives | `lib/widgets/`: `form_rows` and `form_rows/`, `form_sheet_frame`, `form_menu_item`, `content_rows`, `app_dialogs`, `app_settings_dialogs`, `settings_section_list`, `settings_reorder`, `settings_search_field`, `slider_setting_row`, `overlay_snackbar`, `value_change_highlight`, `ready_cue`, `info_chip`, `color_*`, `icon_*`; `lib/utils/custom_snackbar.dart`; `lib/constants/`; hover, scrollbars and pointer targets in the primitives |
| 3 | Browser and search | `lib/pages/`: `optimized_folder_content_page`, `all_notes_page`, `search_page`; `lib/widgets/`: `folder_*`, `note_row`, `note_picker_dialog`, `selection_*`, `search_*`, `label_*`, `move_history_sheet`, `infinite_scroll_list`, `list_scrubber`, `scroll_progress_indicator`, `row_share_mark`; `lib/bloc/`: `optimized_folder`, `search`, `note_picker` |
| 4 | Note editor | `lib/pages/optimized_note_editor_page.dart` and its parts; the editor's controllers in `lib/controllers/`; `lib/widgets/`: `markdown_*`, `modern_editor_wrapper`, `note_editor_chrome`, `note_overflow_menu`, `note_search_bar`, `note_match_list_sheet`, `note_export_dialog`, `bar_switcher_sheet`, `money_detail_sheet`, `vocabulary_suggestion_bar`, the preview views; `lib/bloc/`: `optimized_note`, `markdown_bar`, `markdown_preview`; `packages/re_editor/` |
| 5 | Calendar page | `lib/pages/calendar_page.dart` and its parts; `lib/widgets/`: `calendar_add_fab`, `calendar_bottom_panel`, `calendar_day_*`, `calendar_filter_chips`, `calendar_header_menus`, `day_*`, `upcoming_agenda_view`, `event_avatar`, `event_alert_badge`; `lib/bloc/calendar` |
| 6 | Calendar sheets | `lib/widgets/`: the `event_*` sheets and rows (templates aside), `calendar_filter_sheet`, `filter_*`, `calendar_date_picker_sheet`, `month_year_picker_sheet`, `time_pad_sheet`, `calendar_link_sheet`, `fasting_*`, `removed_holidays_sheet`, `shared_*`; `lib/controllers/event_sheets_flow.dart` |
| 7 | Overview, Report, Checks, Linked views | `lib/pages/`: `calendar_overview_page*`, `calendar_report_page`, `calendar_report_detail_page`, `calendar_checks_page`, `calendar_check_detail_page`, `calendar_linked_views_page`; `lib/widgets/`: `agenda_*`, `overview_*`, `report_*`, `calendar_check_*`, `year_month_tile`, `month_dot_matrix`; `lib/bloc/`: `calendar_checks`, `calendar_report` |
| 8 | Alerts on the Mac | `lib/pages/`: `alerts_page`, `alarm_page`, `alert_settings_page`; `lib/widgets/`: `alert_*`, `alarm_ground`, `quick_alarm_sheet`, `digest_editor_sheet`; `lib/services/`: `alert_*`, `android_alert_gateway`, `event_alert_service`, `event_digest_service`, `quick_alarm_request`, `lock_screen_state`; `packages/alarm/`; the alert bindings in `injection.dart` |
| 9 | Counters, charts, categories, templates, vocabularies | `lib/pages/`: `counter_*`, `charts_page`, `chart_page*`, `calendar_categories_page*`, `event_templates_page`, `vocabular*`; `lib/widgets/`: `counter_*`, `chart_*`, `charts/`, `category_*`, `event_template_*`, `vocabulary_term_sheet`; `lib/bloc/`: `counter`, `counter_per_note`, `charts` |
| 10 | Settings and guides | `lib/pages/`: `settings_hub_page`, `settings_page`, the calendar, report, fasting, markdown, shortcut, bar, currency, autocomplete and developer settings pages, `onboarding_page`, the guide pages; `lib/widgets/`: `guide_*`, `calendar_guide_*`, `calendar_appearance_preview`; `lib/bloc/app_settings` |
| 11 | Sync, sharing and platform services | `lib/pages/`: `sync_settings_page`, `sharing_page`, `database_settings_page`, `permissions_page`; `lib/widgets/`: `sync_*`, `share_*`, `pairing_*`, `permission_*`, `database_import_dialog`; `lib/services/`: `sync/`, `push/`, `shared_refresh/`, auth, pairing, sharing, import and export, backup, `database_manager`, the permission gateways, `sync_availability`; `share_plus`, `file_picker`, `url_launcher`, `workmanager` and `firebase_messaging` on macOS; the rest of `injection.dart` |
| 12 | Tests and QA | `test/` (the golden matrix, the robots), `tool/qa/` on the macOS build, `lib/constants/semantics_ids.dart`, `lib/widgets/automation_id.dart` |

What the tables say, in the order it shapes the split. The brackets name the area and the rows of its table where the `file:line`s are.

1. **Coverage is the app's "shown" signal, and columns take it away.** One root `Navigator` carries every page. Sixteen pages re-read on `didPopNext`, "in front" means the top route, saves and exits hang on `PopScope`, and the folder drill-down, the calendar's view switch, the pending looks and the alert taps are stack surgery inside `AppNavigator`. A list beside its detail is never covered and never popped back to. [1: 1–18; 3: 6–12; 5: 45; 7: 46–51; 9: 1, 6; 10: 13–16] So the seam owns one shown / hidden / settings-changed signal, and `AppNavigator` learns where a page lands: every page push but one already goes through it.
2. **Three app-wide blocs hold one subject each**: `OptimizedFolderBloc` and `OptimizedNoteBloc` (one folder; the list and the editor share an instance, and the list stops paging once a note opens), `CounterBloc` (one note). Notes side by side need their own instances, which DI already registers as factories. `CalendarBloc` is app-wide and outlives any rebuild. [3: 16–21; 9: 2]
3. **Saving hangs on a pop.** The editor's exit sequence is private to its State and `dispose` writes nothing; a new note's create cannot be awaited; nothing lists the open editors. No `didRequestAppExit` handler exists ✓, macOS never sends `paused` or `detached` ✓, and closing the window quits. [1: 36–39; 4: 1–9; 9: 45; 6: E]
4. **62 sheet calls in 60 files ✓, each building its own bottom-sheet route**: 43 share one pattern, 9 are guarded forms, the rest wear older chrome. The height factor is written inside each builder, no call site has the opening row's rect, and none asks for the root navigator. Esc already reaches every guard; ⌘↩ has no hook. [2: §1–2; 6: B, D] So the presenter comes first and shows every sheet as a panel; a popover needs its opening row's rect, which that surface's own workstream passes.
5. **Sizes are `static const`, read at about 2,000 sites — some 480 of them inside `const` expressions — and at 876 more in tests. One scale cannot reproduce §5.3**: the ratios run from 0.64 to 1.08, and one 48 becomes 36 and 40. [2: §3; 12: 20] → O3.
6. **A width alone cannot pick the layout.** A widget test's default surface is 800 × 600 (about 1,900 tests), a landscape phone is 780 wide, and the Mac's window opens at 800 × 600. The suite runs as Android unless a test asks otherwise. [12: 10–16, 21] So the columns key on the platform and the width (§5.1; O6).
7. **Every page's commands are private to its State** — bars, overflow menus, row actions — so a toolbar, a context menu and the menu bar have nothing to call. `PlatformMenuBar` replaces the whole native menu and brings no Edit items; with text focused, a Dart shortcut wins over the same key in the menu. No right-click, hover or app-wide key exists in `lib/`. [1: 44–49; 3: §7; 4: 28–32, 44; 5: 34–38; 7: 3–6; 9: 16–19]
8. **The calendar's titles need no new query**: a cell's marker builder already receives the day's sorted events. The package's fill mode ignores `rowHeight`, its gesture detector leaves no hook for a double or a right click, and a vertical swipe changes the format. [5: 1–6, 27–30]
9. **Platform services.** Sign-in, own-space sync, pairing, storage and links work on the signed build. Imports fail for want of a files entitlement ✓, an export reaches only an un-anchored share picker, a partner's changes wait for a resume, and push, closed-app refresh and permissions are no-ops. The data sits in the sandbox container. [11]
10. **Alerts.** The no-op gateway answers "armed" ✓, so the Mac offers and confirms alerts that never fire and later lists them as missed or delivered. The pinned `flutter_local_notifications` can post scheduled notifications on macOS; the `alarm` fork has no macOS side. Alert definitions sync and nothing names a device, so a Mac that scheduled would alert beside the phone. [8] → O4.
11. **No second window**: in Flutter 3.50.2 stable the windowing API is on the master channel only ✓. Settings is a panel over the main window with a stack of its own; its pages apply live from values copied at `initState`, and the pages under them re-read only on a pop. [1: Unknowns; 10: 12–17]
12. **Tests and QA.** The goldens have three phone cells and Roboto; the theme takes its platform once per process. The QA agent sends touches only, pops the first navigator on back, cannot size the window, and enters most of its 166 flows through the drawer. [12: 1–9, 31–43]
13. **Wrong on the Mac build as it is.** None needs the shell; each needs a run to be seen.
    - A quit or a closed window within 5 s of typing can lose the text, a counter's last taps or a form's draft. [1: 36–38; 4: 2; 9: 45]
    - A right-click in the editor throws ✓, ⌘F starts a search whose bar is hidden ✓, a triple click selects nothing. [4: 33, 39, 34]
    - With "preview when the keyboard is hidden" on, a note cannot be edited. [4: 42]
    - Every file import fails ✓: Import… and the database import without a message, onboarding's restore with one. [11: 1–5]
    - Alerts are confirmed and never fire. [8: 3–7]
    - A list whose first 20 rows fit the window never loads the rest. [3: 14]
    - A two-finger scroll changes the calendar's format, jumps the Overview list from its right edge, scrubs a chart and may dismiss a sheet. [5: 29; 7: 39; 9: 35; 2: §2]
    - A second drag handle on two reorder lists, a second scrollbar on the scrubber's lists. [9: 29; 10: 31; 7: 40]
    - Chooser dialogs and messages stretch across the window. [2: §5; 9: 44]

## 5. Shared contracts

What every workstream builds to. A number here is the mock's; it gets a constant name in the seam, and the lead's defaults are marked.

### 5.1 The shell

- **One main window**, 1280 × 800 by default, its frame remembered. Columns replace the page stack: `sidebar | list | detail` for notes and every list page, `sidebar | grid | day column` for the calendar. Sidebar 224 inside a 240 zone (inset 8, radius 10, `pageGround`'s tone), list 300, day column 320, the rest flexible; hairlines of `rowDivider` between columns, no shadow.
- **Width classes** (lead's defaults; §7 O6): the columns exist on a desktop platform only — the Mac, in this program — and from 700 pt of window width. Under 700 the window is the phone layout, the reason nothing in the phone UI is removed; under about 1000 the sidebar hides itself and stays one click or ⌃⌘S away. A phone or a tablet keeps the phone layout at every width, as today.
- **Sidebar:** P1's rows under the labels Calendar, Notes, Folders; the sync status as the last row, opening the sync settings; selection in `secondaryContainer`.
- **Toolbar:** 52 pt, one per column. List column: the title, a subtitle carrying the count the phone's bottom bar showed, New folder, New note, More. Detail: the title and save status, Preview, Send a copy, More. The search field sits at the window's trailing edge. At most one filled button per window (the calendar's add).
- **Nothing on the window's bottom edge:** the browser's bottom bar and the FAB become toolbar buttons, the markdown bar sits above the text.
- **Settings** leave the columns: ANTA ▸ Settings… (⌘,) opens them as a panel over the main window with a stack of its own, the hub's rows as panes — this Flutter cannot open a second window (§4.11). The guide moves under Help, About into the app menu.
- **Leaving:** ⌘Q and the window's close button first write what is unsaved — the note, a counter's taps, a form's draft, the launch location. Closing the window quits, as it does now (lead's default, §7 O9).

### 5.2 How a phone pattern arrives on the Mac

| On the phone | On the Mac |
| --- | --- |
| The drawer | The sidebar |
| A page pushed from a list (folder → note, charts → chart, checks → check) | The next column |
| An app bar | That column's toolbar |
| A form sheet (guarded, Save) | A panel centred over the dimmed window, 480 wide, the same header and guard; Esc is ✕, ⌘↩ is Save |
| A sub-sheet, a picker, a read-only detail, a filter | A popover anchored to what opened it, a panel when it does not fit; a first build may ship every sheet as a panel |
| A popup menu | The same menu, 28 pt rows |
| A long press, selection mode | A right-click with the same actions; ⌘-click and ⇧-click to select |
| A dialog, a snackbar | The same, at a width of its own, never the window's |
| A swipe or a drag that changes something — the grid's format, the scrubber, a chart's scrub, a sheet's dismissal, pull to refresh | Never fired by a two-finger scroll; each has a control or a command instead |
| A string that names a touch gesture, the ☰ menu or "the phone" | A Mac form of it where the Mac shows it; the guides aside (§8) |

A form never reflows into columns: the rows inside a sheet and their order are the phone's.

### 5.3 Sizes (P6)

| Role | Phone | Mac |
| --- | --- | --- |
| Toolbar | 48 | 52 |
| Bar glyph | 22 | 18 |
| Bar title | 17 / 500 | 15 / 600 |
| Row title | 15 | 13 |
| Second line | 13 | 11.5 |
| Section label | 11 | 11 |
| Single-line row | 48 | 36 |
| Two-line row | 62 | 50 |
| Sidebar row | — | 28 |
| Form row | 48 | 40 |
| Menu row | 44 | 28 |
| Group radius | 14 | 10 |

No text under 10 pt, the platform's floor; a pointer target is at least 28. The system font comes from the platform. macOS has no system text size, so View ▸ Zoom (⌘+ / ⌘− / ⌘0) scales the app's text. They are a second set of values, not a scale of the phone's (§4.5); which windows read them is §7 O3, and how a read finds its set is the seam's to settle after it.

### 5.4 The calendar

- **Toolbar:** the title; Month / 2 weeks / Week, the grid's three formats, as a switch in the middle (the four pages are sidebar rows); Saved filters, Filter, More; the filled add button naming the selected day ("+ Dec 18"); search and the day column's toggle at the trailing edge.
- **Above the grid:** the month title, which opens Pick a date, with Today and the two arrows.
- **A cell (P3):** the number top right, today a filled circle, the selected day tinted with a ring; a holiday on a line of its own; up to four titles, then "+N more"; a filled chip is all day, a plain one timed, a struck one missed; the colour is the phone's label stripe. Tints and the fasting style carry over. Under a cell width the seam sets, the phone's bars replace the titles.
- **The day column (P4):** the phone's bottom panel as it is — its modes, its header, its cards.
- **An event:** a click selects it and opens its details as a popover beside it; Edit opens the form as a panel; a double click on a day adds an event there.

### 5.5 Commands

Menus in this order: ANTA · File · Edit · Format · View · Go · Window · Help. Every toolbar button and every context-menu action is also a menu command; a context menu shows no shortcuts and hides what does not apply. The shortcuts on the mock's fourth board are proposals; the system's own are never repurposed. A menu title is a string like any other: en / de / ro.

The menu bar is built in Dart: `PlatformMenuBar` replaces the native menu whole, the Edit items included. So a page's commands leave its State for one command surface that the toolbar, the context menu and the menu bar all call; the seam names it, and a surface's workstream moves its own commands onto it (§4.7).

### 5.6 Must not change

- The phone layout at every size it has today; a compact window renders it.
- Data, schema, sync, backup and the `gym_notes` directory. The port adds no table, and no setting the phone has to understand.
- The rows inside a sheet and their order; the day panel's cards; `CalendarBottomPanel` owning the panel's mode and filters; Saved filters and Filter as two separate controls.
- `SemanticsIds` are never renamed and the saved flows stay green on the phone.
- The palette and `SurfaceRoles`: the Mac adds no colour.
- Launch restore never opens a deleted folder or note and never awaits a push during replay.
- The sandbox and the bundle id: the databases and `device_id` live in the app's container, and dropping the one or changing the other orphans them (survey, 11: 17).
- A resize across a width class loses nothing: the note being typed, a form's draft and an open sheet survive it.
- What a page does only while it is in front — a chart's reads, the re-reads on return, the target of an alert's tap — it does only while it is shown: never always, never not at all.

### 5.7 Hot files

One writer in the whole program (`program` §3): `pubspec.yaml` and its lock, the three ARBs with their generated classes, `lib/core/di/injection.dart`, the goldens, and `macos/Runner` whole — the project file, the four `.entitlements`, `AppDelegate.swift`, `MainFlutterWindow.swift`, `MainMenu.xib`.

The seam owns what every surface calls, and stays their one writer after it merges: `lib/main.dart`, `lib/services/app_navigator.dart` and `navigation_history_service.dart`; the metric classes (`form_metrics`, `row_metrics`, `app_bar_metrics`) and `app_theme.dart`; `form_sheet_frame.dart` and the sheet presenter, `form_menu_item.dart`, `unified_app_bars.dart`, `app_drawer.dart`, `event_sheets_flow.dart`, `sheet_guard.dart`; on the test side `test/goldens/support/golden_matrix.dart`, `test_driver/qa_agent.dart` and `tool/qa/src/agent_protocol.dart`. `lib/constants/semantics_ids.dart` takes additions only, in blocks the lead hands out. `packages/re_editor/` and `modern_editor_wrapper.dart` belong to the editor's workstream alone, whoever else hosts an editor. A surface that needs one of these says so in its report.

## 6. Workstreams

None yet. The seam comes first, built alone and merged before any surface branches: the shell and its width classes, the shown signal, the command surface and the menu bar, the sheet presenter, the Mac sizes, the write on quit, and the Mac's levers in the goldens and the QA agent (§4.1–7, §4.12). The split decides whether that is one workstream or a few on files that do not meet.

| Id | Scope | Depends on | Issue | Branch | Record | Status | Last hash |
| --- | --- | --- | --- | --- | --- | --- | --- |

## 7. Open decisions

**The owner's, before the split** — the recommended option first.

- **O3 Sizes in a narrow Mac window.** A. The Mac's sizes at every width: narrowing a window changes its layout, never its text · B. the phone's sizes under 700, the phone UI exactly. A is one switch for the whole app; B makes each of some 2,000 size reads depend on where it sits, and text changes size while a window is dragged across 700. A amends §5.6's first line to "the phone layout, at the Mac's sizes".
- **O4 Alerts on the Mac** (§4.10). A. None in this port, said plainly: the Mac stops offering and confirming what it cannot fire and says alerts ring on the phone (S); notifications are a feature of their own, later · B. notifications in this port, from the package the phone already uses, behind a per-device "this Mac alerts" switch (M–L; posting from the sandboxed build is unproven; the Mac then alerts beside the phone) · C. B and the ring screen while ANTA is open (L).
- **O6 Where the columns exist.** A. On the Mac only, from 700 pt, as §5.1 is written · B. on any device from 700 pt: a landscape phone (780 wide) and a tablet get them too, undesigned for touch, and about 1,900 widget tests change layout.
- **O7 The shell's architecture** — a new navigation pattern, so it needs the owner's yes. A. The one navigator stays: `AppNavigator` places a destination in a column or, in the phone layout, pushes it; sheets, panels and dialogs stay routes on the root; a page hears "shown / hidden" from one signal in place of route coverage; the list and the editor take their own bloc instances from the factories DI already registers · B. a navigator per column: push and pop stay as they are, but a sheet opens inside its column (no call asks for the root), the route observer can watch one column only and the QA agent's back pops the first navigator it finds.
- **O8 The Mac build's faults** (§4.13). A. Four now, as small fixes on `main` ahead of the shell — the write on quit, the files entitlement with the import's missing message, the alerts' false confirmations (as O4 decides), the editor's right-click — and the rest with their surfaces · B. all of them with the port. A lifts "design only" for those four and nothing else.

**The lead's defaults** — a word from the owner changes one.

- **O2 The title bar** is native code in `MainFlutterWindow.swift`, not a package (the app's size). The seam's first slice proves it on a build; the standard title bar above the toolbar is the fallback.
- **O5** ⌘N is New Note and ⌥⌘N New Event, as drawn.
- **O9** Closing the window quits, as it does now: one window, and nothing that has to go on without it unless O4 is C.
- **O10** A window narrowed under 700 with a note open shows the note, and back leads to its list.
- **O11** The guides stay pictures of the phone (§8).

**Answered by the survey.** O1: no second window on this Flutter, so Settings is a panel (§5.1). The first half of O3: a second set of sizes, not a scale (§5.3).

**Asked per surface.** Each area's Unknowns in the survey file go to that surface's workstream and its `designer` pass: among them what a third folder level does to the list, today's look in a titled cell, what an event's popover anchors to, what a plain click on a link does in the editor, Categories and Counters as panes or pages, and what "Send a copy" opens on a Mac.

## 8. Deferred

- **A Mac edition of the guides.** 120 of the 136 English strings that name a touch gesture or the ☰ menu are guide text, and the stages draw the phone (survey, 10: §7). The other 16, and the 12 outside the guides that say "phone", are the port's (§5.2).
- **Found, and outside a UI port** (survey, area 11): on the Mac a partner's changes arrive only on a resume, an own change or Sync now; the daily full pull is judged only at a start or a resume; push is a no-op, so a Mac edit to a shared row does not wake the partner's phone. Each is the owner's to schedule.
- **Not reached.** What no audit reached closes each area of the survey file; a workstream reads its own before it plans.
- **Not drawn:** Overview, Report, Checks, Charts, Counters, Alerts, Categories and the Settings panel. Each takes the shell of §5 and gets its own `designer` pass in its workstream.
- **The options not taken:** Cancel and Save at the bottom right of a form (P5), real system glass (P7), a week with hours (P8).
- **Not asked:** categories with a show / hide check and the saved filters as lists in the sidebar, the system calendar's pattern; dragging a note onto a folder or an event onto a day; a note in a window of its own.
- **The platform's rules this design leans on** (Apple's guidelines, read 2026-12-25), for a `references/` file once a designer needs it: a sidebar shows no more than two levels and can be hidden; no control or critical information on a window's bottom edge; settings open from the app menu in their own window, never from a toolbar button; search sits at the toolbar's trailing edge; one primary action, trailing; every command is in the menu bar; body text is 13 pt and nothing goes under 10.
