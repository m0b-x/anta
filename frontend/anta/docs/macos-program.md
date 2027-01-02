# ANTA for macOS — program record (2026-12-25)

**Status: BUILD — M0, W1 (the seam, pull request #30), W2 (notes, pull request #35, `25c927d9`), W4 (the Calendar page, pull request #34, `95741939`) and W3 (the editor, pull request #41, `60ea6db3`) are on `main`. W5 (#36), W7 (#38), W8 (#39) and W9 (#37) are building from the rehearsal of the three (`deb0a569`), up to five builders at a time, and merge in the order their merges into one another force: W5, W9, W7 and W8, then W6 (#40), which is building too; W10's plan is drafted and waits for W9. The second leg of part 1 runs from 2027-01-01 to 2027-01-04 with the owner away: the lead takes the design decisions and merges every stream (P27).** The owner's word to build came on 2026-12-25 — "let's port this baby to macOS" — as a session in which the lead briefs the roster's agents. The design stands as it was finished that day: the owner's eight UI decisions (P1–P8), the survey (§4; its tables are `docs/macos-program-survey.md`) and the lead's eleven on the owner's word (P9–P19), over a mock of thirteen boards. The tracking issue is #28 and §6 is the split.

Contents: §1 How to run this · §2 Goal, non-goals, done · §3 Decisions · §4 Survey · §5 Shared contracts (§5.1 the shell, §5.2 how a phone pattern arrives on the Mac, §5.3 sizes, §5.4 the calendar, §5.5 commands, §5.6 must not change, §5.7 hot files, §5.8 the other pages) · §6 Workstreams · §7 Open decisions · §8 Deferred

## 1. How to run this

Load `program` and `delegation`, and `ui-language` for anything visual. This record is edited on `main` only, by the session that leads the program; that session builds nothing.

- **Now: the second leg of part 1** (§6, under the table; P24, P27): W3's review and its merge, then the whole gate on `main`; W5, W7, W8 and W9 building; W6 and W10 designed, then built after W4 and W9. M0, W1, W2 and W4 are on `main`.
- The lead keeps §6 after every merge, and starts each workstream's record: its decisions, its must-not-change list and its slices, from its area's table in `docs/macos-program-survey.md` (read one area at a time, by its `## Area` heading), its row of §5.8 and its board. The `designer`'s spec and the area's table are placed as returned, and a slice's facts come in its `implementer`'s diff (P25).
- A workstream session finds its row in §6, switches to its branch and reads its own record. Here it reads §5 only.

## 2. Goal, non-goals, done

The owner, 2026-12-25: "lay the foundations to UI design for this app on macos … how would navigation be on macos, because a macos app needs to be different than a mobile app, what would the most apple aligned way … How would the calendar look? … we have a way bigger screen space". The design came first and alone ("Let's only create the design, not the code itself"), and the mock was answered "Looks amazing, yes!".

- **Goal.** ANTA on the Mac as a Mac app — a sidebar, columns, a menu bar, pointer and keyboard — on the app's own palette, rows and wording.
- **Non-goals.** A second design language; any change to the phone; new features (a week with hours, P8); real system glass (P7); Windows, which may inherit the wide layout later but is checked by nothing here.
- **Done** (W11 runs these as the Mac's saved suite and one device pass): the whole suite and the phone goldens unchanged; on the macOS build, at 1280 × 800 and at the window's minimum size, every sidebar destination opens and every action the phone offers from an app bar, an overflow menu, the bottom bar, the FAB, a long press or selection mode is reachable by pointer and from the menu bar; text typed just before ⌘Q is there at the next launch, and a closed window comes back from the Dock as it was left; light and dark, en / de / ro.

## 3. Decisions

The mock is https://claude.ai/artifact/JNEfvM2h13KqQGgzrNWZ5w — thirteen boards, each a light and a dark window. P1–P8 were asked as lettered options over its first four, and the owner took the recommended option on all eight (2026-12-25). P9–P19 are the lead's, taken the same day on the owner's word — "Use Fable 5.2 for decisions and finish the design" — from the survey and the nine boards drawn after it; the owner overrules any of them with a word. Append-only.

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
| P9 | Where the Mac's layout exists | On the Mac the app is always the columns at the Mac's sizes: the window has a minimum size and the sidebar folds away (§5.1); it never becomes the phone layout. A phone or a tablet never gets a column. The phone layout stays on the Mac build behind a switch read at start-up, for QA and quick checks | The phone layout under 700, at either set of sizes; columns on any wide device | A Mac app folds its columns, it does not turn into a phone. One layout and one set of sizes per platform: nothing switches while a window is dragged, a resize has nothing to lose, and the 1,900 widget tests and a landscape phone never see a column (§4.5–6) |
| P10 | The shell's architecture | The one navigator stays: `AppNavigator` places a destination in a column, or pushes it in the phone layout; sheets, panels and dialogs stay routes on the root; a page hears shown / hidden from one signal in place of route coverage; the list and the editor take their own bloc instances from the factories DI already registers | A navigator per column | With one per column a sheet opens inside its column (no call asks for the root), the route observer watches one column and the QA agent's back pops the first navigator it finds (§4.1–2). The seam's first slice proves it |
| P11 | Alerts on the Mac | None ring in this port. The Mac lists and edits alerts and digests, which sync and ring on the phone, and says so once on the Alerts page; what only a ringing device has is absent — Missed, Recent, the test alarm, the quick alarm, the sound, vibration and permission rows | Notifications in this port behind a per-device switch; the ring screen as well (§8) | The Mac stops confirming what it cannot fire (§4.10). Posting from the sandboxed build is unproven and the Mac would alert beside the phone: a feature of its own |
| P12 | Closing the window | It hides the window and ANTA keeps running: the Dock icon or Window ▸ ANTA brings it back, ⌘Q quits. Both first write what is unsaved | Quitting with the window, as the build does today | What the system's Notes and Calendar do, and the close button stops being a way to lose text. The seam proves the mechanism on a build |
| P13 | The title bar | The toolbars take its place, the window's three buttons over the sidebar, by native code in `MainFlutterWindow.swift` | A window package; the standard title bar above the toolbar, which is the fallback | The app's size. The seam's first slice proves it |
| P14 | Settings | A panel over the window (§5.8): the hub's search and rows on the left under the hub's labels, the selected page beside them in the settings kit, a page inside a page one level deeper. Not panes: Categories and Counters (sidebar pages), the guides (Help), Permissions (nothing to grant), About (the app menu) | A second window, which this Flutter cannot open (§4.11); one long page | The hub made permanent, as the sidebar is the drawer made permanent |
| P15 | A page that is not a list beside a detail | Cards keep the phone's width (320–520) and flow in two columns where two fit; a one-list page keeps its rows in a column of at most 640; a chart's plot is the one card that may be wide | Rows and cards as wide as the window | A row stretched over 1,000 pt parts a name from its value; the phone's card is already the right measure |
| P16 | Commands | ⌘N New Note, ⌥⌘N New Event; ⌘F finds in the note, ⌥⌘F searches all notes, ⌘G and ⇧⌘G step through the matches; ⌘S writes the note at once; ⌘↩ confirms the frontmost panel or popover and Esc cancels it; ⌘[ and ⌘] walk the window's history; the editor fork's ⌘D and the handler-less ⌘/ are released | ⌘F as the search of all notes | The pair the system's Notes uses, and ⌘F is where a Mac user looks for "find in this text" |
| P17 | The Mac build's faults (§4.13) | Their order, not their start: the four that lose or mislead — the write on quit, the files entitlement with the import's missing message, the editor's right-click, the alerts' false confirmations (by P11) — are the build's first step, small fixes on `main` ahead of the seam; the rest go with their surfaces | All of them with the port | The four need no shell, and one of them loses text today. "Design only" covers them too, so none is fixed yet |
| P18 | The guides and the wording | The guides stay pictures of the phone and open from Help; a string outside them that names a touch gesture, the ☰ menu or "the phone" gets a Mac form | A Mac edition of the guides in this port (§8) | 120 of the 136 gesture strings are guide text and the stages draw the phone (survey, 10: §7) |
| P19 | An event clicked outside the Calendar | As on the phone (`AppNavigator.toCalendarOccurrence`): the Calendar shows its day with the event's details open, and Go ▸ Back returns to the page as it was left | The details as a popover in place on Alerts, Overview, Report and Checks (§8) | No new behaviour, and one home for an event's details, whose actions are the calendar bloc's |
| P20 | Who merges a workstream's pull request | The lead, once its review is answered and its device pass is green, with a merge commit, and then carries on with the next workstream | The owner merges each one | The owner's word, 2026-12-25: "poti face merge la ce branch pe ce branch vrei, ai permisiuni nelimitate atata timp cat duci proiectul la sfarsit". Read as this program's merges and the plain push of `main` they need, never a force push, and not as a change to the standing rule for other work |
| P21 | `main` moves while a workstream is open | The branch takes `main` in by a merge before its pull request, and that merge is where the new code meets the seam. First case: the markdown bar's Generator (pull request #27) into W1 at `31638511` — its sheet through the presenter, five metrics held in a `const` that are getters now; its Mac form is W3's (`docs/macos-seam.md` §6) | Holding the port's pull request until the new feature has its Mac form; a rebase | A pushed branch is not rewritten, and the port's tree never lags the phone's by a feature. The lead's, 2026-12-26 |
| P22 | A page that re-reads when it is shown again, once Settings is a panel | The Settings panel counts as a page over the window for the pages beneath it: through the shell they hear `didPushNext` when it opens and `didPopNext` when it closes, as they do today while Settings is still a page over the window. W9 builds it with the panel; no page builds a settings listener of its own | A change signal on `SettingsService` that each page subscribes to, which the editor's plan (E1) and the calendar's (C14) had each named | A page's `didPopNext` is where it re-reads its settings, its shared sign and a stale load, and the editor's `didPushNext` is where it writes before the database switcher can restart the app: one call in the shell keeps all of it, in every page, as the phone has it. The lead's, 2026-12-26 |
| P23 | The editor's stream beside the notes' | W3 takes W2's branch in by a merge once the lists sit in the list column (`9fba8f83` and its review's answers), before a note gets its place in the detail; W2's pull request merges into `main` first. W3 depends on W2 from there | The two streams apart until both close | A note lands in the detail only when a list in the list column asks for it, so the rule is seen working on no tree that lacks the list's; both streams add to `shellPlaces`; and W2's Mac flows now prove "a page over the window" with a note, which W3 is about to seat. Met at the end, the three would be one late repair. The lead's, 2026-12-26, under P20 |
| P24 | How the rest is cut over the plan's usage | Three parts, each started on the owner's word (§6): the first carries the most work side by side, while the plan's doubled usage lasts; the second and third run at the usual two writers | Two halves — the open streams, then everything else; or one run | The doubled usage ends, so the work that can run in parallel is bought while it is cheap; W6, W10 and W11 wait on other streams and run one after another whatever the allowance. The owner's, 2026-12-26 |
| P25 | Who writes, and how many build at once | The Fable lead orchestrates and writes little (`delegation`, "The split"); Opus agents build, review, audit and design. Up to five writers at once in part 1, each in its own worktree — the higher ceiling `program` §3 leaves to the owner — and two after it | The lead writing each record and a `docs:` commit per slice, two writers throughout | Fable costs twice Opus and each model has its own allowance; the limit past five is the Mac (every worktree is a full build and a whole suite) and the lead's merges into the hot files. The owner's, 2026-12-26 |
| P26 | Design decisions while the owner is away (part 1's second leg, 2027-01-01 to 01-04) | The lead takes each `designer`'s recommended option for W5, W7, W8 and W9, writes it into that stream's record as the lead's and reversible, and leaves those streams' pull requests open for the owner; up to five writers until the doubling ends | Those four wait for the owner, and three writers build W2–W4 | The doubled usage is the cheap time for work side by side and the owner is away for it; an open pull request keeps every decision taken for them reversible before it reaches `main`. The owner's, 2026-12-26 |
| P27 | Who merges the later streams, with the owner away (2027-01-01 to 01-04) | The lead merges W5 to W11 itself, each once its review is answered and its gate and Mac pass are green, and takes each `designer`'s recommended option, for W6 and W10 as well; every decision taken for the owner is listed for them with what undoing it costs. Replaces "leaves those streams' pull requests open" in P26 | Those pull requests wait for the owner | The owner is away for the whole leg and asked for the port to be led to its end; a decision taken for them stays reversible by its listed cost. The owner's, 2027-01-01 |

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
5. **Sizes are `static const`, read at about 2,000 sites — some 480 of them inside `const` expressions — and at 876 more in tests. One scale cannot reproduce §5.3**: the ratios run from 0.64 to 1.08, and one 48 becomes 36 and 40. [2: §3; 12: 20] → P9.
6. **A width alone cannot pick the layout.** A widget test's default surface is 800 × 600 (about 1,900 tests), a landscape phone is 780 wide, and the Mac's window opens at 800 × 600. The suite runs as Android unless a test asks otherwise. [12: 10–16, 21] So the columns key on the platform, never on a width (P9).
7. **Every page's commands are private to its State** — bars, overflow menus, row actions — so a toolbar, a context menu and the menu bar have nothing to call. `PlatformMenuBar` replaces the whole native menu and brings no Edit items; with text focused, a Dart shortcut wins over the same key in the menu. No right-click, hover or app-wide key exists in `lib/`. [1: 44–49; 3: §7; 4: 28–32, 44; 5: 34–38; 7: 3–6; 9: 16–19]
8. **The calendar's titles need no new query**: a cell's marker builder already receives the day's sorted events. The package's fill mode ignores `rowHeight`, its gesture detector leaves no hook for a double or a right click, and a vertical swipe changes the format. [5: 1–6, 27–30]
9. **Platform services.** Sign-in, own-space sync, pairing, storage and links work on the signed build. Imports fail for want of a files entitlement ✓, an export reaches only an un-anchored share picker, a partner's changes wait for a resume, and push, closed-app refresh and permissions are no-ops. The data sits in the sandbox container. [11]
10. **Alerts.** The no-op gateway answers "armed" ✓, so the Mac offers and confirms alerts that never fire and later lists them as missed or delivered. The pinned `flutter_local_notifications` can post scheduled notifications on macOS; the `alarm` fork has no macOS side. Alert definitions sync and nothing names a device, so a Mac that scheduled would alert beside the phone. [8] → P11.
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

What every workstream builds to. A number here is the mock's; it gets a constant name in the seam.

### 5.1 The shell

- **One main window**, 1280 × 800 by default, its frame remembered, the toolbars in the title bar's place (P13). Columns replace the page stack: `sidebar | list | detail` for notes and every list page, `sidebar | grid | day column` for the calendar. Sidebar 224 inside a 240 zone (inset 8, radius 10, `pageGround`'s tone), list 300, day column 320, the rest flexible; hairlines of `rowDivider` between columns, no shadow.
- **The window's sizes (P9):** at least 700 × 480. Under about 1000 the sidebar hides itself and stays one click or ⌃⌘S away; nothing else folds — at the minimum, 700 is the list beside a 400 detail, or the phone's own grid (380, bars) beside the day column. The columns exist on the Mac only: a phone or a tablet keeps the phone layout at every width, as today.
- **Sidebar:** P1's rows under the labels Calendar, Notes, Folders; the sync status as the last row, opening the sync settings; selection in `secondaryContainer`.
- **Toolbar:** 52 pt, one per column. List column: the title, a subtitle carrying the count the phone's bottom bar showed, New folder, New note, More. Detail: the title and save status, Preview, Send a copy, More. The search field sits at the window's trailing edge. At most one filled button per window (the calendar's add).
- **Nothing on the window's bottom edge:** the browser's bottom bar and the FAB become toolbar buttons, the markdown bar sits above the text.
- **Settings** leave the columns: ANTA ▸ Settings… (⌘,) opens them as a panel over the main window with a stack of its own, the hub's rows as panes (P14, §5.8) — this Flutter cannot open a second window (§4.11). The guide moves under Help, About into the app menu.
- **Leaving (P12):** ⌘Q and the window's close button first write what is unsaved — the note, a counter's taps, a form's draft, the launch location. The close button hides the window; ⌘Q quits.

### 5.2 How a phone pattern arrives on the Mac

| On the phone | On the Mac |
| --- | --- |
| The drawer | The sidebar |
| A page pushed from a list (folder → note, charts → chart, checks → check) | The next column |
| A page pushed from a detail (a report's category, a counter's Values per Note, a settings page inside a page, a third folder level) | One level deeper in the same column, a back chevron at the start of that column's toolbar |
| An app bar | That column's toolbar |
| A form sheet (guarded, Save) | A panel centred over the dimmed window: 480 wide, radius 16, 56 from the window's top, at most the window less 80 tall with its body scrolling. The same guard and the phone's own header, a text Save where the phone's form has one and a filled one where it is filled; Esc is ✕, ⌘↩ is Save |
| A sub-sheet, a picker, a read-only detail, a filter | A popover anchored to what opened it, a panel when it does not fit; a first build may ship every sheet as a panel |
| A popup menu | The same menu, 28 pt rows |
| A long press, selection mode | A right-click with the same actions; ⌘-click and ⇧-click to select |
| A dialog, a snackbar | The same, at a width of its own, never the window's |
| A share or an export (`shareExport`) | Send a Copy… opens the system's share picker anchored to its button; a file export is saved through the system's save panel, since the Mac's picker has no "save to files" |
| A control that can never act on a Mac — a swipe's setting, haptics, a permission row | Absent, not disabled |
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

No text under 10 pt, the platform's floor; a pointer target is at least 28. The system font comes from the platform. macOS has no system text size, so View ▸ Zoom (⌘+ / ⌘− / ⌘0) scales the app's text. They are a second set of values, not a scale of the phone's (§4.5). Every window on the Mac reads them (P9), so a process picks its set once, at start-up; how a read finds it is the seam's to settle.

The nine later boards add sizes that need a constant each: a list row with a meter 60 and a detail row with one 56 (Checks), a chart's value 34 and its plot 260 high, the report's tile figure 22, the Settings panel 760 × 560 with a 220 column.

### 5.4 The calendar

- **Toolbar:** the title; Month / 2 weeks / Week, the grid's three formats, as a switch in the middle (the four pages are sidebar rows); Saved filters, Filter, More; the filled add button naming the selected day ("+ Dec 18"); search and the day column's toggle at the trailing edge.
- **Above the grid:** the month title, which opens Pick a date, with Today and the two arrows.
- **A cell (P3):** the number top right, today in the user's Today style, the selected day tinted with a ring; a holiday on a line of its own; up to four titles, then "+N more"; a filled chip is all day, a plain one timed, a struck one missed; the colour is the phone's label stripe. Tints, the rail and the fasting style carry over. Under a cell width the seam sets, the phone's bars replace the titles, and `maxDayBars` and the dots style apply to those bars only. All three formats fill the height; a week is seven columns of titles.
- **The day column (P4):** the phone's bottom panel as it is — its modes, its header, its cards.
- **An event:** a click selects it and opens its details as a popover anchored to what was clicked — a title in the grid, a card in the day column — one at a time; Edit opens the form as a panel; a double click on a day adds an event there. An event clicked on another page opens here (P19).

### 5.5 Commands

Menus in this order: ANTA · File · Edit · Format · View · Go · Window · Help. Every toolbar button and every context-menu action is also a menu command; a context menu shows no shortcuts and hides what does not apply. The mock's fourth board draws all eight menus with P16's shortcuts; the system's own are never repurposed. Window ▸ ANTA, with no shortcut, brings a closed window back (P12), and Help holds "How to use ANTA" (P18). A menu title is a string like any other: en / de / ro.

The menu bar is built in Dart: `PlatformMenuBar` replaces the native menu whole, the Edit items included. So a page's commands leave its State for one command surface that the toolbar, the context menu and the menu bar all call; the seam names it, and a surface's workstream moves its own commands onto it (§4.7).

### 5.6 Must not change

- The phone layout at every size it has today: a phone or a tablet never gets a column, a size or a string of the Mac's (P9).
- Data, schema, sync, backup and the `gym_notes` directory. The port adds no table, and no setting the phone has to understand.
- The rows inside a sheet and their order; the day panel's cards; `CalendarBottomPanel` owning the panel's mode and filters; Saved filters and Filter as two separate controls.
- `SemanticsIds` are never renamed and the saved flows stay green on the phone.
- The palette and `SurfaceRoles`: the Mac adds no colour.
- Launch restore never opens a deleted folder or note and never awaits a push during replay.
- The sandbox and the bundle id: the databases and `device_id` live in the app's container, and dropping the one or changing the other orphans them (survey, 11: 17).
- A resize loses nothing: the note being typed, a form's draft and an open panel survive the sidebar folding away and coming back.
- What a page does only while it is in front — a chart's reads, the re-reads on return, the target of an alert's tap — it does only while it is shown: never always, never not at all.

### 5.7 Hot files

One writer in the whole program (`program` §3): `pubspec.yaml` and its lock, the three ARBs with their generated classes, `lib/core/di/injection.dart`, the goldens, and `macos/Runner` whole — the project file, the four `.entitlements`, `AppDelegate.swift`, `MainFlutterWindow.swift`, `MainMenu.xib`.

The seam owns what every surface calls, and stays their one writer after it merges: `lib/main.dart`, `lib/services/app_navigator.dart` and `navigation_history_service.dart`; the metric classes (`form_metrics`, `row_metrics`, `app_bar_metrics`) and `app_theme.dart`; `form_sheet_frame.dart` and the sheet presenter, `form_menu_item.dart`, `unified_app_bars.dart`, `app_drawer.dart`, `event_sheets_flow.dart`, `sheet_guard.dart`; on the test side `test/goldens/support/golden_matrix.dart`, `test_driver/qa_agent.dart` and `tool/qa/src/agent_protocol.dart`. `lib/constants/semantics_ids.dart` takes additions only, in blocks the lead hands out. `packages/re_editor/` and `modern_editor_wrapper.dart` belong to the editor's workstream alone, whoever else hosts an editor. A surface that needs one of these says so in its report.

### 5.8 The other pages

What the nine later boards settle, page by page. Each page takes the shell of §5.1 and the patterns of §5.2; a row says only what is its own.

| Page (board) | Columns | On the Mac |
| --- | --- | --- |
| Notes (1, 10) | sidebar · list 300 · note | A row for the root ("Root") heads the Folders section and shows the root's own list; a third level replaces the list, with a back chevron and its path in the list's toolbar. The open note's row keeps its place while it is typed in, and the order is applied when another row opens. A search turns the list into results across all notes, title hits first, with a scope chip for the current folder. ⌘-click and ⇧-click select: the list's toolbar then acts on the selection (Move to folder, Label, Send a copy, Delete) and the detail says how many are selected |
| The editor (1) | the note | The markdown bar above the text, inside a panel too; the find bar takes its row. A click does what a tap does, the pointing hand over what will act. Undo ends when another note opens. "Preview when the keyboard is hidden" does not apply: Preview is the toolbar's toggle |
| Overview (5) | sidebar · main · companion 320 | Year · Month · List is the toolbar's switch, on the page and never in a menu. List: the day cards, 640 at most with the companion closed, beside the year's twelve tiles, which replace the scrubber. Year: 4 × 3 tiles filling the window, no companion. Month: the Calendar's grid beside the month's days. Today is enabled whenever today is out of view; Linked views is a page of Settings |
| Report (6) | sidebar · cards in two columns | The phone's cards in the phone's order, down the left column and then the right (since W6's plan, V4: each kind of card has its own column, so that none changes sides when a month turns); the period's title opens its menu, with ‹ Today › beside it. A category opens one level deeper. "Send me this report" stays: a digest rings on the phone |
| Checks (7) | sidebar · list 300 · check | The band — the period with ‹ Today › — sits under the list's toolbar, and its counts are the toolbar's subtitle. The detail is two columns of cards. A week opens what it counted as a popover, from its row or from its mark in the year's strip, which takes a pointer where it takes no finger |
| Categories (8) | sidebar · list 640 | The form is a panel; rows are dragged to reorder and right-clicked for their actions; the search field is always in the toolbar |
| Alerts (9) | sidebar · list 640 | P11's notice, the digests, then the days. A digest opens its form as a panel; an alert goes to its day (P19); a card's leading mark is the phone's bare tinted glyph |
| Counters (11) | sidebar · list 640 | A per-note counter's row ends in a chevron and opens Values per Note one level deeper; "Reset Counter" shows only where it applies. In a note, the bar's counter button opens the phone's picker as a popover |
| Charts (12) | sidebar · list 300 · chart | The range switch in the toolbar's middle and the period under it; the plot card as wide as the detail, the values under it at the same width. Hover reads a day and leaving returns to the latest; a click pins a day until Esc or another click, with the phone's "Back to latest". A value's row opens its note, and Go ▸ Back returns |
| Settings (13) | a panel, 760 × 560 | P14. The header is ✕ · Settings with an empty trailing slot, since every control writes at once; the left column is 220. Templates and vocabularies keep their phone homes, as deep as on the phone; Language and Theme are panes of radio rows; a choice sits at its row's end and drops under the text when it does not fit; the "More settings" group that Calendar settings repeats is absent |

For the build, from the boards: new strings in en / de / ro — the alerts notice ("Alerts ring on your phone. This Mac shows and edits them."), "Show year column" and "Hide year column", the menu titles and items, a count subtitle where the phone has no string for it; the year's tiles in two and four columns with a matrix that grows (`YearMonthTile.columnsFor`, `MonthDotMatrix`); saving a switched-on digest skips, on a Mac, the step that asks for the notification permission (`alerts_page.dart:423`).

## 6. Workstreams

The split of 2026-12-25. **M0** is P17's four fixes, small and on `main`. **W1** is the seam, built alone and merged before any surface branches: the shell with its minimum size and folding sidebar, the phone-layout switch for QA, the shown signal, the command surface and the menu bar, the sheet presenter, the Mac sizes, the write on quit, and the Mac's levers in the goldens and the QA agent (§4.1–7, §4.12). It is one workstream and not a few: its parts meet in `lib/main.dart`, the layout's gate, the bars and `macos/Runner`, and one merge then frees every surface; inside it a second writer works only in a worktree, on the files its record names. **W2–W10** are the surfaces, one per survey area: each owns that area's paths (§4's table) less the hot files of §5.7, and once W1 is merged any two of them may run side by side. **W11** closes.

| Id | Scope | Depends on | Issue | Branch | Record | Status | Last hash |
| --- | --- | --- | --- | --- | --- | --- | --- |
| M0 | P17: the write on quit; the files entitlement and the import's message; the editor's right-click; no alert confirmed that cannot ring | — | #28 | `main` | this one | done, both reviews answered; not yet seen on a Mac build (§8) | `346d4cf4` |
| W1 | The seam: §5.7's second paragraph, `macos/Runner`, the menu's strings, `injection.dart` | M0 | #29 | merged, pull request #30 | `docs/macos-seam.md` | done; what ran on no device is its §9 | `e83283a2` |
| W2 | Notes: the list column, the folder tree, selection, search (area 3) | W1 | #31 | merged, pull request #35 | `docs/macos-notes.md` | done | `25c927d9` |
| W3 | The editor: the detail column, leaving a note, the bar above the text, find, the fork (area 4) | W1; W2's places (P23) | #32 | merged, pull request #41 | `docs/macos-editor.md` | done; what its save path leaves open is its §9 (F3 to F7, R1 to R8); the Windows golden set is owed on that machine | `60ea6db3` |
| W4 | The Calendar page: its toolbar, titles in the cells, the day column, an event's popover (area 5) | W1 | #33 | merged, pull request #34 | `docs/macos-calendar.md` | done; the Windows golden set of its Mac page is owed on that machine | `95741939` |
| W5 | The calendar's sheets: forms as panels, sub-sheets as popovers (area 6) | W1 | #36 | `feature/36-macos-calendar-forms` | `docs/macos-calendar-forms.md` | building: all six slices landed and reviewed, the design review in; the answers, then its gate and Mac pass | |
| W6 | Overview, Report, Checks, Linked views (area 7) | W1; W4 for the Overview's Month mode; W9's, W8's and W5's first slices for the shell, the popover and the Calendar's files | #40 | `feature/40-macos-overview` | `docs/macos-overview.md` | building: the Report's columns landed; the shell's slice follows Settings' and Counters' first ones | |
| W7 | Alerts (area 8; P11) | W1; W5's container for an alert beside its row | #38 | `feature/38-macos-alerts` | `docs/macos-alerts.md` | building | |
| W8 | Counters, Charts, Categories, templates, vocabularies (area 9) | W1; W5's container; W9's first slice, which writes the same shell file | #39 | `feature/39-macos-counters-charts` | `docs/macos-counters-charts.md` | building | |
| W9 | Settings as a panel, the guides under Help, the wording (area 10; P14, P18) | W1; W5's container for what a row opens | #37 | `feature/37-macos-settings` | `docs/macos-settings.md` | building | |
| W10 | Sync, sharing and files: Send a Copy and the save panel, Import as a command, the panes (area 11) | W1; W9 for the panes | | | | | |
| W11 | Close: the Mac's words that the streams left (its first slice: one writer of the ARBs once all are in `main`; W9's G60 lists its own), the Mac's QA suite, a wide golden per surface, the device pass, the review the owner names (area 12) | W2–W10 | | | | | |

**The three parts (P24).** Each part opens with one slice and a look at `/usage`: that slice's cost, times the slices left, says whether the part fits before the allowance is spent on it.

1. **Part 1 — now until 2027-01-03, up to five writers (P25).** The doubled usage ends on 2027-01-03 at 4 pm PT, and the week's allowance resets on 2027-01-01 at 19:00, so the part has two legs. Until the reset, Opus only, led from an Opus session: the Fable allowance stood at 97% on 2026-12-26, the week's at 63%, and what is left of the week is lost at the reset. From the reset to the 3rd, the Fable lead is back and the five writers run for the two days the doubling still has. First the fix rounds that stand committed in agent worktrees and not yet on their branches, their gate unconfirmed: W2's (`b522dca6`, two commits past `6494f0a6`) and W3's (`c2cd141d`, one past `79b36daa`) — applied as a diff, gated, reviewed. Then W4's open review of C1, and W2, W3 and W4 to their pull requests and into `main` (P20, P23). Beside them: the `designer` pass and the owner's lettered decisions for W5, W7, W8 and W9, and the build of each as a writer comes free.
2. **Part 2 — from 2027-01-03, two writers.** What is left of W2–W4, should the doubling end first, and of W5, W7, W8 and W9.
3. **Part 3 — one after another.** W6 (after W4), W10 (after W9), then W11, the close.

**Before the second leg's merges (the owner's ask, 2026-12-27).** The first leg ran without a Fable lead: Opus built, decided and reviewed, and each stream was proven on its own branch only. Back at the reset, the lead:

- reads the decisions each stream's record took after `d263f07e` (2026-12-26) — the decisions, not the code — and overrules what it would not have taken, before that stream's merge;
- once W2, W3 and W4 are in `main`, has the whole suite, the `mac` pass and the phone's suites run on the merged tree: the three meet in the shell and were never green together;
- holds the editor's save path (E22–E37, and the length of `docs/macos-editor.md` §9) for the likeliest place of a loss nobody found. A `fable-max` review of it before W3 merges is the owner's to name.

**Taken up on 2027-01-01.** The decisions of W2 (to N51) and of W4 (to C40) were read and none was overruled before their merges; `main` then had the tree rehearsed for the two. W3's are read to E72, and its save path is with the `fable-max` review, which the owner named that day: W3 merges once its findings are answered, and the whole suite, the `mac` pass and the phone's suites on `main` follow it.

**W3 went into `main` on 2027-01-02** (pull request #41). Its decisions were read to E75 and none was overruled. Of the review's ten findings four were mended, in two rounds that a code reviewer each read (the second one's word: merge), and the rest are written into the editor's record, §9, with what the two reviews and a random walk found besides (R1 to R8): every one of them needs a second device or a read that fails. The whole suite is green on the merged tree (29,995 passed, 25 skipped); the `mac` pass and the phone's suites on `main` run after it.

## 7. Open decisions

- **The owner's no to any of P9–P19.** Two differ from what the owner last read: a narrow window never turns into the phone layout (P9; the question had offered the Mac's sizes under 700), and closing the window hides it (P12; the default had been to quit).
- **Per surface.** Each area's Unknowns in the survey file go to that surface's workstream and its `designer` pass; §5.8 and the boards answer the ones they draw.
- **The phone's passes on the Mac.** `qa fleet create` asks for an x86_64 system image, so the Mac has no fleet guest: a phone pass there runs on its one emulator, where three `browser` flows written for the fleet's screen are red and the pair suites cannot run (`docs/macos-seam.md` §9). A — the fleet learns the arm64 image (a download of about 1.5 GB, two guests), and the program's passes run whole on the Mac. B — those flows and the pair suites run on the Windows machine before W11 closes. B until the owner says.

## 8. Deferred

- **A Mac edition of the guides** (P18). 120 of the 136 English strings that name a touch gesture or the ☰ menu are guide text, and the stages draw the phone (survey, 10: §7). The other 16, and the 12 outside the guides that say "phone", are the port's (§5.2).
- **Notifications on the Mac, and the ring screen** (P11): from the package the phone already uses, behind a per-device switch, once posting from the sandboxed build is proven.
- **An event's details in place** on Alerts, Overview, Report and Checks (P19): each page would host the details without the calendar's bloc.
- **Found, and outside a UI port** (survey, area 11): on the Mac a partner's changes arrive only on a resume, an own change or Sync now; the daily full pull is judged only at a start or a resume; push is a no-op, so a Mac edit to a shared row does not wake the partner's phone. Each is the owner's to schedule.
- **Found on the way, on the phone too:** "Reset Counter" on a per-note counter, from the Counters page, resets a shared value no note shows (`counter_management_page.dart:554–570`; read, not run).
- **M0, not seen on a Mac build.** The file panel opening and the variable of the phone-layout switch reaching the app are checked by W1's window slice, which builds anyway; the context menu's look and ⌘Q as a key press wait for the QA tool's secondary click and the `mac` suite (W1, S9). The quit flush was run on the QA build (`40557f09`), its review's fixes were not.
- **M0, left as they are:** two forced saves waiting on one failing write spend two retry rungs at once; the page's wait for a new note's counter presses is pinned at the bloc, not at the page; a per-note press whose values are still being read at a quit is not waited for; a title lookup that throws while typing is an unhandled zone error, as before.
- **Found by M0, for W3:** a quit from a note not yet created relaunches on the page beneath it: it is pushed with no destination (`app_navigator.dart:431–433`), on the phone too. An animated scroll by the host leaves the editor's context menu open, since the reveal a focus causes must not close it.
- **Found by M0, for W7:** on a device that cannot ring, the add button's long press holds only "Blank event" when there is no template, settled Missed and Recent rows stay until the 7-day sweep, and what it lists follows its own partner-alerts setting, which can differ from the phone's. "Test alarm" is still a search keyword (`settings_hub_page.dart`, `calendar_settings_page.dart`) and `calendarGuidePageAlertsCaption` still names the quick alarm. iOS now answers as the Mac does.
- **Goldens, since they have a set per host** (`a5aedd86`): the Windows set's three `alerts_page_*` masters predate the settings gear of `8598a31a` and passed under the 0.1 % limit. They are redrawn on the Windows machine, where a redraw is first measured for being byte-identical before that limit goes to zero.
- **Not reached.** What no audit reached closes each area of the survey file; a workstream reads its own before it plans.
- **Not drawn:** the Overview's Month mode, a chart's setup, a check's editor, a counter's form, the Language and Theme panes, the find bar, Values per Note, a third folder level, and every empty, loading and error state. Each follows its page's board and §5.
- **The options not taken:** Cancel and Save at the bottom right of a form (P5), real system glass (P7), a week with hours (P8).
- **Not asked:** categories with a show / hide check and the saved filters as lists in the sidebar, the system calendar's pattern; dragging a note onto a folder or an event onto a day; a note in a window of its own.
- **The platform's rules this design leans on** (Apple's guidelines, read 2026-12-25), for a `references/` file once a designer needs it: a sidebar shows no more than two levels and can be hidden; no control or critical information on a window's bottom edge; settings open from the app menu in their own window, never from a toolbar button; search sits at the toolbar's trailing edge; one primary action, trailing; every command is in the menu bar; body text is 13 pt and nothing goes under 10.
