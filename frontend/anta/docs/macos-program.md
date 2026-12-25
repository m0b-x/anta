# ANTA for macOS — program record (2026-12-25)

**Status: PLAN.** The UI foundations are decided (P1–P8, the owner, 2026-12-25). The survey of §4 has not run and no workstream exists.

Contents: §1 How to run this · §2 Goal, non-goals, done · §3 Decisions · §4 Survey · §5 Shared contracts (§5.1 the shell, §5.2 how a phone pattern arrives on the Mac, §5.3 sizes, §5.4 the calendar, §5.5 commands, §5.6 must not change, §5.7 hot files) · §6 Workstreams · §7 Open decisions · §8 Deferred

## 1. How to run this

Load `program` and `delegation`, and `ui-language` for anything visual. This record is edited on `main` only, by the session that leads the program; that session builds nothing.

- **Next: the survey (§4).** One `auditor` on area 1 first, to see what a table costs and whether it answers the question; then the other eleven in one turn. The synthesis goes into §4, each unknown into §7.
- **Then the split** into §6, the seam first, and "done" in §2 made final.
- A workstream session finds its row in §6, switches to its branch and reads its own record. Here it reads §5 only.

## 2. Goal, non-goals, done

The owner, 2026-12-25: "lay the foundations to UI design for this app on macos … how would navigation be on macos, because a macos app needs to be different than a mobile app, what would the most apple aligned way … How would the calendar look? … we have a way bigger screen space". The design came first and alone ("Let's only create the design, not the code itself"), and the mock was answered "Looks amazing, yes!".

- **Goal.** ANTA on the Mac as a Mac app — a sidebar, columns, a menu bar, pointer and keyboard — on the app's own palette, rows and wording.
- **Non-goals.** A second design language; any change to the phone; new features (a week with hours, P8); real system glass (P7); Windows, which may inherit the wide layout later but is checked by nothing here.
- **Done** (provisional until the split): the whole suite and the phone goldens unchanged; on the macOS build, at 1280 × 800 and in a compact window, every sidebar destination opens and every action the phone offers from an app bar, an overflow menu, the bottom bar, the FAB, a long press or selection mode is reachable by pointer and from the menu bar; light and dark, en / de / ro.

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

Not run. **Question:** what does this area need to live in the shell of §5 — which routes it pushes and from where, which sheets, menus and dialogs it opens and how, which gestures have no pointer or keyboard equivalent, which layouts assume a phone's width, and which platform pieces do nothing on macOS today? **A finding** is one such place: `file:line`, what §5 asks of it, effort S / M / L, the risk, what is unknown. No area runs a Flutter process.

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

Known before it runs (2026-12-25): there is no desktop layout code (`flutter-principles` §4) and `MainFlutterWindow.swift` is the stock template; a page is pushed through `AppNavigator` everywhere but `sync_settings_page.dart:2094`, and a menu pushes its own popup route (`form_menu_item.dart:333`); `showModalBottomSheet` is called 60 times in 58 files; `onLongPress` appears 36 times in 11 files; no row is swiped — the only horizontal drags are the drawer's and the scroll rail's.

## 5. Shared contracts

What every workstream builds to. A number here is the mock's; it gets a constant name in the seam, and the lead's defaults are marked.

### 5.1 The shell

- **One main window**, 1280 × 800 by default, its frame remembered. Columns replace the page stack: `sidebar | list | detail` for notes and every list page, `sidebar | grid | day column` for the calendar. Sidebar 224 inside a 240 zone (inset 8, radius 10, `pageGround`'s tone), list 300, day column 320, the rest flexible; hairlines of `rowDivider` between columns, no shadow.
- **Width classes** (lead's defaults): under 700 the window is the phone layout, unchanged — the reason nothing in the phone UI is removed; from 700 the columns; under about 1000 the sidebar hides itself and stays one click or ⌃⌘S away.
- **Sidebar:** P1's rows under the labels Calendar, Notes, Folders; the sync status as the last row, opening the sync settings; selection in `secondaryContainer`.
- **Toolbar:** 52 pt, one per column. List column: the title, a subtitle carrying the count the phone's bottom bar showed, New folder, New note, More. Detail: the title and save status, Preview, Send a copy, More. The search field sits at the window's trailing edge. At most one filled button per window (the calendar's add).
- **Nothing on the window's bottom edge:** the browser's bottom bar and the FAB become toolbar buttons, the markdown bar sits above the text.
- **Settings** leave the main window: ANTA ▸ Settings… (⌘,) opens them in their own window, the hub's rows as panes. The guide moves under Help, About into the app menu (§7 O1).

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
| A dialog, a snackbar | Unchanged |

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

No text under 10 pt, the platform's floor; a pointer target is at least 28. The system font comes from the platform. macOS has no system text size, so View ▸ Zoom (⌘+ / ⌘− / ⌘0) scales the app's text. Whether these become a second metric set or a scale is the seam's decision (§7 O3).

### 5.4 The calendar

- **Toolbar:** the title; Month / 2 weeks / Week, the grid's three formats, as a switch in the middle (the four pages are sidebar rows); Saved filters, Filter, More; the filled add button naming the selected day ("+ Dec 18"); search and the day column's toggle at the trailing edge.
- **Above the grid:** the month title, which opens Pick a date, with Today and the two arrows.
- **A cell (P3):** the number top right, today a filled circle, the selected day tinted with a ring; a holiday on a line of its own; up to four titles, then "+N more"; a filled chip is all day, a plain one timed, a struck one missed; the colour is the phone's label stripe. Tints and the fasting style carry over. Under a cell width the seam sets, the phone's bars replace the titles.
- **The day column (P4):** the phone's bottom panel as it is — its modes, its header, its cards.
- **An event:** a click selects it and opens its details as a popover beside it; Edit opens the form as a panel; a double click on a day adds an event there.

### 5.5 Commands

Menus in this order: ANTA · File · Edit · Format · View · Go · Window · Help. Every toolbar button and every context-menu action is also a menu command; a context menu shows no shortcuts and hides what does not apply. The shortcuts on the mock's fourth board are proposals; the system's own are never repurposed. A menu title is a string like any other: en / de / ro.

### 5.6 Must not change

- The phone layout at every size it has today; a compact window renders it.
- Data, schema, sync, backup and the `gym_notes` directory. The port adds no table, and no setting the phone has to understand.
- The rows inside a sheet and their order; the day panel's cards; `CalendarBottomPanel` owning the panel's mode and filters; Saved filters and Filter as two separate controls.
- `SemanticsIds` are never renamed and the saved flows stay green on the phone.
- The palette and `SurfaceRoles`: the Mac adds no colour.
- Launch restore never opens a deleted folder or note and never awaits a push during replay.

### 5.7 Hot files

`pubspec.yaml` and its lock, the three ARBs, `lib/core/di/injection.dart`, `macos/Runner` with its project file, the goldens: one writer in the whole program (`program` §3). The survey confirms what else the seam owns; expected are `app_navigator.dart`, one presenter in front of the sheet calls, and the metric classes.

## 6. Workstreams

None yet. The first will be the seam — the shell and its width classes, the sheet presenter, the Mac sizes, the menu bar — built alone and merged before any surface branches.

| Id | Scope | Depends on | Issue | Branch | Record | Status | Last hash |
| --- | --- | --- | --- | --- | --- | --- | --- |

## 7. Open decisions

- **O1** Can Flutter 3.50 open Settings as a second window? If not, a panel over the main window with the same panes. (area 10)
- **O2** The title bar — the window's buttons over the sidebar, a 52 pt unified bar — needs native code in `MainFlutterWindow.swift` or a package. Which? (area 1)
- **O3** A second metric set, or one scale over the phone's? (area 2)
- **O4** Alerts on the Mac: notifications and the ring screen are bound to no-ops off phones today. (area 8)
- **O5** ⌘N is New Note and ⌥⌘N New Event, as drawn (lead's default), or ⌘N makes what the current area holds.
- **O6** The width classes' numbers (700, 1000) are the lead's defaults.

## 8. Deferred

- **Not drawn:** Overview, Report, Checks, Charts, Counters, Alerts, Categories and the Settings window. Each takes the shell of §5 and gets its own `designer` pass in its workstream.
- **The options not taken:** Cancel and Save at the bottom right of a form (P5), real system glass (P7), a week with hours (P8).
- **Not asked:** categories with a show / hide check and the saved filters as lists in the sidebar, the system calendar's pattern; dragging a note onto a folder or an event onto a day; a note in a window of its own.
- **The platform's rules this design leans on** (Apple's guidelines, read 2026-12-25), for a `references/` file once a designer needs it: a sidebar shows no more than two levels and can be hidden; no control or critical information on a window's bottom edge; settings open from the app menu in their own window, never from a toolbar button; search sits at the toolbar's trailing edge; one primary action, trailing; every command is in the menu bar; body text is 13 pt and nothing goes under 10.
