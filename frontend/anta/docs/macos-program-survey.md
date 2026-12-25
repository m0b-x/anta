# ANTA for macOS — the survey's tables (2026-12-25)

The raw output of the survey in `docs/macos-program.md` §4: twelve read-only audits of the tree at `3197f453`, one per area, each answering what that area needs to live in the shell of the record's §5. The record keeps the synthesis and the decisions; this file keeps the rows, so a workstream's record can take its area's table from here. Read one area at a time: grep `^## Area`.

How to read a row: `file:line` is where it was in that tree — re-grep before editing, lines move. Effort is S (one file, under about 50 lines), M (one slice) or L (several slices, or a new seam between layers). CONFIRMED means the auditor read it in source; nothing was run, so an effect on a real Mac stays PLAUSIBLE until a run shows it. Paths are relative to `frontend/anta`; `SDK` is the Flutter SDK root (3.50.2, stable) and `PUB` the pub cache. Each section is its auditor's report as returned, apart from this machine's paths; "the brief" in a report is the lead's hand-off to that auditor, and a correction to it stands.

Contents: Area 1 Shell and navigation · Area 2 UI language primitives · Area 3 Browser and search · Area 4 Note editor · Area 5 Calendar page · Area 6 Calendar sheets · Area 7 Overview, Report, Checks, Linked views · Area 8 Alerts on the Mac · Area 9 Counters, charts, categories, templates, vocabularies · Area 10 Settings and guides · Area 11 Sync, sharing and platform services · Area 12 Tests and QA

## Area 1 — Shell and navigation

**Area 1, shell and navigation.** The rows, page bodies and stored launch stack can carry over. The navigation layer assumes one navigator whose top page is the only page in front, the browser and editor share app-wide blocs aimed at one folder, and nothing saves the last edit on ⌘Q.

Paths are relative to `frontend/anta`. `AN` = `lib/services/app_navigator.dart`, `SDK` = the Flutter SDK root, `ENG` = `SDK/engine/src/flutter/shell/platform/darwin/macos/framework/Source`. C = CONFIRMED (read in source, nothing was run), P = PLAUSIBLE.

### Findings

| # | file:line | What is there | What the question needs there | Effort | Risk | |
|---|---|---|---|---|---|---|
| | **1. AppNavigator** | | | | | |
| 1 | AN:82, 93; `lib/main.dart:882` | `navigatorKey = GlobalKey<NavigatorState>()`, `_navigator => …currentState!` | One root navigator; columns need a target per column, or a root that is no longer the page stack | L | behaviour | C |
| 2 | AN:106, 120, 137 | `push`, `pushNoAnimation`, `pushReplacement` on `Navigator.of(context)` | Lands in whichever navigator encloses the caller: a push from the list covers the list, not the detail | M | behaviour | C |
| 3 | AN:169, 181 | `rootPush`, `rootPushInstant` | A root push would cover the sidebar and every column. Used by restore, platform taps and the alarm page | M | behaviour | C |
| 4 | Destinations: AN:395, 405, 703, 851, 1010, 1023, 1055, 1472, 1529, and `toCounterManagement` at about 688 | Entries for P1's ten fixed rows; all `push` | Select in the sidebar instead of stacking. Six of the ten (All notes, Recent, Calendar, Overview, Report, Checks) have no `_isOnTop` check, so a second click stacks a copy | M | behaviour | C |
| 5 | List→detail: AN:204, 416, 448, 463, 475, 927, 1041, 1544, 1571 | `toFolder`, `toNoteEditor`, `toNoteById`, `toNoteEditorInstant`, `toSearch`, report detail, check, chart, per-note counter | Fill the next column and replace what is there | M | behaviour | C |
| 6 | Settings and guides: AN:521, 532, 582, 859–912, 944–999, 1449–1518, 1588–1632 | Settings `toX`, guide `toX`; most dedupe through `_isOnTop` | Settings must open in its own window or panel, with a stack of its own | M | behaviour | C |
| 7 | Stack surgery: AN:239, 278, 312, 380, 676, 1123, 1164 | `navigator.removeRoute(routes[i])` … `navigator.pop()` | With list and detail both visible, "back to folder", the breadcrumb and the calendar view switch have nothing to collapse | M | behaviour | C |
| 8 | Platform entries: AN:749, 794, 826, 1193, 1229, 1280, 1355, 1420 | `navigatorKey.currentState` → find a live route → `_collapseOnto`, else `rootPush` | Must search all columns. Most are fed by alert taps, which are no-ops on macOS today; AN:794 is also called from a list inside the app | M | behaviour | C |
| 9 | AN:343, 491, 502, 511, 1715 | `_livePageRoutes(navigator)`, `_isOnTop`, `isTopPage`, `isTopPageRoute`, `_navigationFingerprint` | They answer per navigator, so with several "top" means top of that column. The restore race check reads only the root one | M | behaviour | C |
| 10 | AN:368, 563, 1255, 1311, 1403 | `servesCalendarOccurrence`, `servesSharingRequest`, `servesCheckOpen`, `servesOverviewLook`, `servesReportLook` | "The last live route serves": with one in each of two navigators, both would serve | S | behaviour | C |
| 11 | AN:717, 556, 1270, 1346 | Static notifiers `pendingCalendarOccurrence`, `sharingRequested`, `pendingOverviewLook`, `pendingReportLook` | Reusable: they already hand a request to a mounted page. Isolate-wide, so a second window in the same isolate shares them | S | none | C |
| 12 | `lib/main.dart:883–887`; `SDK/packages/flutter/lib/src/widgets/navigator.dart:3822` | Three observers; `assert(observer.navigator == null)` | An observer attaches to one navigator only. A column navigator needs its own instances, or `routeObserver` goes blind there | M | behaviour | C |
| 13 | `navigatorKey` outside AN: `lib/main.dart:552, 816, 837, 882`; `lib/widgets/share_notice_listener.dart:432, 694` | `currentState`, `currentContext` | Launch drain, onboarding, permission prompt, share notices: each needs "the shell" or "the page in front" | S | behaviour | C |
| 14 | 16 `RouteAware` pages. Direct subscribe: editor `:340`, browser `:910`, `all_notes_page:148`, `alarm_page:136`, `guide_book_page:108`, `counter_management_page:36`, `search_page:98`, `calendar_page:221`, `calendar_settings_page:101`, `calendar_overview_page:212`. Through `RouteSubscription`: `calendar_checks_page:554`, `calendar_report_page:633`, `calendar_report_detail_page:161`, `calendar_check_detail_page:511`, `markdown_settings_page:2300`, `chart_page:516` | `didPopNext` re-reads; `didPushNext` pauses | A list beside its detail is never covered and never "popped back to", so these re-reads do not fire | L | behaviour | C |
| 15 | `lib/pages/optimized_folder_content_page.dart:526, 1389`; `lib/widgets/share_notice_listener.dart:434` | Read `routeObserver.pageRoutes` directly | Same single-stack reading, outside AN's helpers | S | behaviour | C |
| 16 | `lib/main.dart:865–866` with `optimized_folder_content_page.dart:940–960, 1380–1400` | One app-wide `OptimizedFolderBloc` and `OptimizedNoteBloc`; "both app-wide blocs are aimed back at its folder" | Only the page in front may load. Sidebar tree and list need two folders at once. Both are factories in `lib/core/di/injection.dart:423, 427`, so separate instances are possible | L | behaviour | C |
| 17 | Page-level `PopScope`: editor `:579`, browser `:1571`, `all_notes_page:403`, `calendar_overview_page:367`, `sync_settings_page:197`, `vocabulary_editor_page:617`, `alarm_page:316`. Sheets and dialogs: `app_dialogs:285, 339, 414`, `form_sheet_frame:161`, `category_delete_sheet:191`, `calendar_check_number_sheet:542` | Back closes search or selection; the editor saves on the way out | Selecting another row is not a pop | M | data | C |
| 18 | `lib/pages/optimized_note_editor_page.dart:579–612` | `canPop: false` … `await _saveBeforeExit()` … `_keptDeletedNotesText()` | A detail column that swaps notes must run this same exit; `dispose` alone would skip the save and the deleted-note check | M | data | C |
| 19 | `lib/pages/sync_settings_page.dart:2094` | `Navigator.of(context).push(MaterialPageRoute…sharingRouteName` | The only raw page push; it carries its parent's blocs, so it must stay in the same tree | S | none | C |
| | **2. Launch restore** | | | | | |
| 20 | `lib/constants/settings_keys.dart:445`; read `lib/services/settings_service/general.dart:136`, written `:170` | `'last_location_stack'`, `{"v":1,"stack":[…]}` | The format can stay: folder → note is already list + detail. It lives in the database's `user_settings`. A changed `v` is a data risk; an unknown kind is skipped on decode | S | data if changed | C |
| 21 | `lib/services/navigation_history_service.dart:187–195` | `for (var i = 1; …)`, `if (destination is! NavDestination) break;` | Recording is the prefix above `home`. Columns must compose the same list from several places, and one unstamped entry cuts the rest | M | data | C |
| 22 | AN:1678–1709 | `for (final entry in resolved) unawaited(rootPushInstant(…))` | Replay must place entries into columns. `_resolveChain` (AN:1726) holds the deleted-target checks and is reusable | M | behaviour | C |
| 23 | `lib/main.dart:796`; `navigation_history_service.dart:65` | `beginRecording()` only after restore has read | Keep the seal: a shell that publishes a default selection at mount must not write before it | S | data | C |
| 24 | `lib/models/nav_destination.dart:21–83` | 36 kinds, settings pages included | Settings in its own window would leave the main stack, while old stacks still hold those kinds | S | behaviour | C |
| | **3. The drawer** | | | | | |
| 25 | `lib/widgets/app_drawer.dart:82–85` | `_go`: `AppNavigator.pop(context); push(context);` | In a sidebar the `pop` would close the page. Also in the unlock paths and About | S | behaviour | C |
| 26 | `app_drawer.dart:124–245` | `Drawer(` → header → rows inline in `build`, `ListTile` with subtitle and chevron | Icon, label, id and target are reusable but not separable: no row list exists as data. No selected state | M | none | C |
| 27 | `app_drawer.dart:148–227`; `optimized_folder_content_page.dart:2518, 2525` | The drawer has no All notes or Recent row: they are the root browser's rows, with ids `drawer-all-notes` and `drawer-recent` | P1 calls its list "the drawer row for row"; these two rows and the folders come from the browser | S | none | C |
| 28 | `app_drawer.dart:372–436`; `lib/widgets/drawer_sync_status.dart` | `BlocProvider<SyncBloc>` that "lives as long as the open drawer"; `drawerSyncStatusLine` is a pure function | The status line is ready for the sidebar's last row. The bloc would live as long as the window | S | behaviour | C |
| 29 | `app_drawer.dart:283–325` | Header icon: five taps or `onHorizontalDragEnd` unlocks developer mode | Needs a home in the new shell; the tap path works with a pointer | S | none | C |
| 30 | Mounts: editor `:616`, browser `:1426`, `all_notes_page:344`. `openDrawer`: editor `:635, 674`, browser `:1517`, `all_notes_page:424` | Each page owns the drawer; the overflow's Settings row (`onSettings`) opens the drawer | Hide the drawer and menu button in columns; point the Settings row at Settings | M | behaviour | C |
| | **4. The bars** | | | | | |
| 31 | `lib/widgets/unified_app_bars.dart:167–175`; `lib/widgets/folder_sliver_app_bar.dart:225–255` | `LeadingNavPair`, or a lone menu at root, falling back to `Scaffold.of(context).openDrawer()` | The page decides back or menu, not the width. Columns need neither, or back alone | M | behaviour | C |
| 32 | `unified_app_bars.dart:483–493` | `if (scaffold?.hasDrawer) return null; route?.impliesAppBarDismissal` | Settings bars draw back from the route; a Settings pane that is not a route shows none, which suits it | S | none | C |
| 33 | `lib/constants/app_bar_metrics.dart:11–21` | 48 / 22 / 17 / w500, constants | §5.3 asks for 52 / 18 / 15 / 600; `UnifiedAppBar.toolbarHeight` can be passed, the rest is read from the constants | S | none | C |
| 34 | `folder_sliver_app_bar.dart` (class note, `:260+`) | A collapsing large-title sliver | A 52 pt column toolbar is a fixed bar. Title, `actions`, `AppBarHeading` and the save-status chip are reusable | M | none | C |
| 35 | `lib/constants/semantics_ids.dart:17–18` | `nav-back`, `nav-menu`: one id per role | Two visible bars would put the same id on screen twice, for the QA flows as well | S | behaviour | C |
| | **5. Start and lifecycle** | | | | | |
| 36 | No `didRequestAppExit` or `onExitRequested` in `lib/`; `ENG/FlutterAppDelegate.mm:76`, `ENG/FlutterEngine.mm:234`; `SDK/…/services/binding.dart:489` | On ⌘Q the engine asks `System.requestAppExit`; with no observer the answer is `exit` | **⌘Q in the front window can lose typed text.** No lifecycle change comes first on this path, so the editor flush (`optimized_note_editor_page.dart:324`) does not run. Auto-save's default delay is 5 s (`lib/constants/app_constants.dart:11`). The hook exists and can be awaited | S | **data** | C path, P loss |
| 37 | `macos/Runner/AppDelegate.swift:6` | `applicationShouldTerminateAfterLastWindowClosed` → `true` | Closing the window quits, by the same path as row 36 | S | **data** | C code, P loss |
| 38 | `lib/main.dart:733–745` | Counters and the location stack flush on paused / inactive / detached, unawaited | Same gap on quit: a pending count or the last location | S | data | C path, P loss |
| 39 | `ENG/FlutterEngine.mm:1656–1713` | macOS sends only resumed, inactive, hidden | Switching app or hiding reaches `inactive`, so the flushes run. `paused` never comes: the unfocus and `SharedRefreshApp.inFront(false)` (`main.dart:753`) do not run | S | none | C |
| 40 | `lib/services/sync/sync_lifecycle_bridge.dart:44–56`; `injection.dart:635` | "Away" is hidden or paused | A Mac window left visible behind others is never away. Quit sends no final sync push or relay flush | S | behaviour | C |
| 41 | `lib/main.dart:274–280`; `lib/widgets/app_system_bars.dart`; `lib/widgets/alarm_ground.dart:133` | `SystemChrome` calls | Phone chrome that styles nothing on a Mac; no orientation lock exists anywhere | S | none | P |
| 42 | `lib/widgets/keyboard_inset_guard.dart`; `lib/services/window_insets_resync.dart:29`; `lib/widgets/lock_screen_curtain.dart`; `lib/widgets/keyboard_coupled_size.dart` | Guard, Android-only resync, curtain, calendar grid height | All pass through: no soft keyboard, and the no-op gateway answers `isLockScreenUp` false (`alert_gateway.dart:152`). `KeyboardCoupledSize` falls back to its own animation | S | none | C |
| 43 | `lib/main.dart:907–917` | `builder:` wraps the navigator | The natural place above every route for a shell or menu bar, but its context is above the `Navigator` | S | none | C |
| | **Keyboard, app-wide** | | | | | |
| 44 | `lib/widgets/modern_editor_wrapper.dart:333–349, 1184`; `packages/re_editor/lib/src/code_shortcuts.dart:434` | ⌘B and ⌘I; the fork's own Mac table (⌘F and more) | Work on macOS now, only with the editor focused. A menu needs these as callable commands | M | behaviour | C |
| 45 | `lib/widgets/note_search_bar.dart:289–297`; `lib/widgets/time_pad_sheet.dart:200–278`; `lib/widgets/color_picker_sheet.dart:312–374` | Esc / Enter / ⇧Enter; digits, A, P, Backspace, Enter; arrows with ⇧ | Local and focus-bound; keep. The other listed files (`shortcut_editor_page`, `markdown_settings_page`, `database_settings_page`, `toolbar.dart`, `markdown_bar_service`, `calendar_guide_try_categories`, `overview_view_sheet`, `filter_preset_sheet`, `bloc/markdown_bar`) match by method name only: **no key handler**. No app-wide shortcut exists | S | none | C |
| | **6. The runner** | | | | | |
| 46 | `macos/Runner/Base.lproj/MainMenu.xib:333–338`; `MainFlutterWindow.swift` | 800 × 600, standard title bar, no minimum size, no frame autosave name | 1280 × 800, remembered frame, a minimum width | S | none | C |
| 47 | `MainMenu.xib:25–328` | Stock ANTA / Edit / View / Window / Help; "Preferences…" (`:36`) has no action; English only | File, Format and Go are missing; Settings… is dead; titles need en / de / ro | M | none | C |
| 48 | `SDK/packages/flutter/lib/src/widgets/platform_menu_bar.dart:895–906`; `ENG/FlutterMenuPlugin.mm:289, 416` | `NSApp.mainMenu = newMenu`; provided items are About, Quit, Services, Hide, Speaking, Full Screen, Minimize, Zoom, Arrange | `PlatformMenuBar` replaces the whole menu. **Undo, Cut, Copy, Paste, Select All and Find are not provided** and must be built in Dart. Provided items are copied from the xib, so it must keep them | M | behaviour | C |
| 49 | `ENG/FlutterTextInputPlugin.mm:718` | `performKeyEquivalent` hands the event to Flutter first | With text focused, a Dart shortcut wins over the same key in the menu | S | behaviour | C |
| 50 | All four `macos/Runner/*.entitlements` | Sandbox and network; no `com.apple.security.files.*` | A second window needs none. Open and save panels need user-selected file access; `file_picker` is in `pubspec.yaml:72` | S | behaviour | C absent, P effect |

### Shared files

- `lib/main.dart`, `lib/services/app_navigator.dart`, `lib/services/navigation_history_service.dart`
- `lib/core/di/injection.dart` (bloc instances per column)
- `lib/constants/app_bar_metrics.dart`, `lib/constants/semantics_ids.dart` (additions only)
- The three ARBs and the generated localizations (menu titles)
- `macos/Runner/`: `MainFlutterWindow.swift`, `AppDelegate.swift`, `MainMenu.xib`, the four entitlements; `macos/Runner.xcodeproj`
- `pubspec.yaml` and its lock, only if O2 is answered with a package
- `optimized_folder_content_page.dart`, `optimized_note_editor_page.dart`, `all_notes_page.dart`: owned by areas 3 and 4, but the shell cannot land without them

### Unknowns

- **O1: not on this install.** It is Flutter 3.50.2, stable (`SDK/bin/cache/flutter.version.json`).
  - The `windowing` feature is declared for `master` only (`SDK/packages/flutter_tools/lib/src/features.dart:266–272`). An unavailable feature cannot be switched on by any setting (`flutter_features.dart:103–108`), and passing the define by hand is refused (`flutter_command.dart:1198`).
  - The API is `@internal`, throws `UnsupportedError` when off, and says "Do not use windowing APIs in production applications" (`_window.dart:31–43`, `_window_macos.dart:74`).
  - The macOS code exists (`ENG/FlutterWindowController.mm`), and `isWindowingEnabled` is a plain mutable variable (`foundation/_features.dart:23`), so forcing it is imaginable but unsupported.
  - Not examined: a package, or a second Flutter engine from Swift. A second engine would be a second isolate, which meets the rule that only the app's isolate opens the database.
- **O2: native code or a package; nothing in the app does it today.** `pubspec.yaml` has no window package.
  - From AppKit knowledge, not run: `fullSizeContentView`, a transparent title bar with a hidden title, and an empty unified `NSToolbar` to centre the buttons in 52 pt. All fit the 12.0 deployment target.
  - I found no code in the macOS engine sources I searched that reports title-bar padding, so Dart would have to reserve the button area itself.
  - A build would decide: button position, dragging the window by the Flutter toolbar, double-click to zoom, full screen.
- Whether ⌘Q or the red button really loses the last seconds: type, quit within 5 s, reopen. A window losing visibility may send `hidden` before the exit; reading cannot settle that race.
- Whether the xib's Edit ▸ Copy and Paste, clicked with the mouse, reach the Flutter field: needs a run.
- For the owner: when a window shrinks below 700 with list and detail open, does the phone stack become folder → note? And should closing the window quit the app?

### Outside the area

- Form sheets hold unsaved drafts behind `PopScope`; a quit asks none of them (area 2).
- `CalendarPage`, Overview, Report and Checks switch views by route surgery (areas 5 and 7).
- `note_row.dart:163` and `search_surface.dart:661` open notes through `toNoteEditorInstant` (area 3).
- Export and import under the sandbox (area 11).
- `RecentDestinationsService` holds the move picker's recent folders, not navigation (area 3).

### Not reached

- The callers of every `toX`: only the surgery entries' callers were listed.
- `app_bootstrap.dart` beyond its constructors (it runs its own `MaterialApp`, `:62`, before the shell exists).
- Xcode build settings beyond the deployment target.

About 10 turns; point 1 (`AppNavigator`) cost the most, then point 5.

## Area 2 — UI language primitives

**Area 2, UI language primitives.** The rows and the header can live in a panel almost unchanged. The openers, the frame's shell and the metrics cannot: 62 sheet calls hard-code a bottom sheet, the sizes are `static const` read at about 2,000 sites, and nothing answers a right-click or ⌘↩.

Paths are relative to `frontend/anta`. `w/` = `lib/widgets/`, `c/` = `lib/constants/`, `MUI` = `PUB/material_ui-1.12.0/lib/src` (the locked version), `SDKW` = `SDK/packages/flutter/lib/src/widgets`. Nothing was run. CONFIRMED means read in source. PLAUSIBLE means inferred from it.

**Correction to the brief:** there are 62 `showModalBottomSheet` calls in 60 files, not 60 in 58. The brief's grep misses `<Set<String>>` at `w/category_picker_sheet.dart:184` and `w/filter_check_list_sheet.dart:57`.

### Findings

### 1. The presenter

| Place | What is there | What the question needs | Effort | Risk | Status |
|---|---|---|---|---|---|
| 43 calls, e.g. `w/event_look_sheet.dart:68`, `w/icon_picker_sheet.dart:62`, `w/color_picker_sheet.dart:89`, `w/color_palette_sheet.dart:43` | `isScrollControlled: true, useSafeArea: true, showDragHandle: false, backgroundColor: pageGround`, top-radius `shape` | The common pattern. An entry point needs only context, builder, result type `T` and a shape kind | L | behaviour | CONFIRMED |
| 7 calls: `w/event_editor_sheet.dart:312`, `event_description_sheet.dart:117`, `event_template_editor_sheet.dart:65`, `chart_setup_sheet.dart:112`, `calendar_link_sheet.dart:87`, `calendar_check_editor_sheet.dart:117`, `digest_editor_sheet.dart:102` (all `w/`) | `enableDrag: false, backgroundColor: Colors.transparent, elevation: 0`, no `useSafeArea` | The guarded form. The frame paints its own ground and shape | M | behaviour | CONFIRMED |
| `w/category_editor_sheet.dart:188`, `w/sync_space_picker_sheet.dart:39` | As above, plus `useSafeArea: true`; content-tall | Guarded and content-tall: a second height mode | S | none | CONFIRMED |
| `w/bar_switcher_sheet.dart:34`, `w/note_match_list_sheet.dart:38`, `w/money_detail_sheet.dart:32` | Own `shape`, theme ground, no `showDragHandle` | Do not fit: old chrome | M | behaviour | CONFIRMED |
| `w/pairing_sheet.dart:25`, `w/move_history_sheet.dart:12`, `w/content_rows.dart:318` | Only `isScrollControlled` (pairing adds `useSafeArea`) | Do not fit: theme ground and shape | S each | behaviour | CONFIRMED |
| `w/label_swatch_strip.dart:24`, `lib/pages/optimized_folder_content_page.dart:1900, 1947, 2029` | No flags at all, so Material's 9/16 height cap | Do not fit. The page's three are sort choices made of `ListTile`s | S | behaviour | CONFIRMED |
| `w/money_detail_sheet.dart:92`, `w/move_history_sheet.dart:69`, `w/bar_switcher_sheet.dart:118` | `return DraggableScrollableSheet(` | Its size is a share of a draggable bottom sheet; a panel needs a fixed box | S each | behaviour | CONFIRMED |
| All 62 | `useRootNavigator`, `isDismissible`, `constraints`, `clipBehavior`: never passed | The presenter need not carry them. Results are nullable: drafts, records, sealed types, `bool`, `void`, one generic `T` (`w/calendar_date_picker_sheet.dart:292`) | – | none | CONFIRMED |
| `MUI/generated/bottom_sheet_defaults_m3.g.dart:43` | `BoxConstraints(maxWidth: 640.0)` | Today every sheet on a wide window is 640 wide on the bottom edge; §5.2 wants 480 centred | in presenter | behaviour | CONFIRMED |
| 14 `FractionallySizedBox` calls, e.g. `w/event_editor_sheet.dart:320`; most others a `maxHeight` clamp, e.g. `w/event_look_sheet.dart:82` | `heightFactor: FormMetrics.sheetHeightFactor` (0.92), written inside each `builder` | The height sits in the caller, so the presenter must take it over, or a panel is 92 % of the window (736 of 800) | M | behaviour | CONFIRMED |
| Every `static show(BuildContext context, …)`; `w/form_rows/picker_rows.dart:26` | `final VoidCallback? onTap;` | A popover needs an anchor. The row gives its caller no context or rect, so callers pass whichever context they hold | L | behaviour | CONFIRMED (signature); callers PLAUSIBLE |

### 2. The frame

| Place | What is there | What the question needs | Effort | Risk | Status |
|---|---|---|---|---|---|
| `w/form_sheet_frame.dart:104–158`, `190–208` | `_onDragUpdate`, `Transform.translate(offset: Offset(0, offset)` | Slide-down-to-dismiss is meaningless in a panel; must be off there | S | behaviour | CONFIRMED |
| Same detector, and the 53 sheets that keep the route's own drag | `VerticalDragGestureRecognizer` | It accepts trackpad pan-zoom (`SDK/packages/flutter/lib/src/gestures/monodrag.dart:441, 672`), so a two-finger scroll on a sheet's header may drag or dismiss it on a Mac | in presenter | behaviour | PLAUSIBLE |
| `w/form_sheet_frame.dart:176–180` | `BorderRadius.vertical(top: Radius.circular(…sheetRadius))` | All four corners in a panel. The same `const` shape is in 43 openers | S + presenter | none | CONFIRMED |
| `w/form_rows/sheet_header.dart:3–29`; used in 54 files | 22 dp strip with a 32 × 4 pill; `showHandle: false` keeps the strip | A panel wants neither pill nor strip. One widget, so one switch | S | none | CONFIRMED |
| `w/form_sheet_frame.dart:161–166` | `canPop: false … _leave();` | Holds in any `ModalRoute`. Esc already reaches it: `DismissIntent` → `maybePop` (`SDKW/routes.dart:975–989`), and from a text field through `cancelOperation:` (`SDKW/default_text_editing_shortcuts.dart:1142`) | none | none | CONFIRMED in source |
| Whole area | No `Shortcuts` or `CallbackShortcuts` in the frame or the header | ⌘↩ = Save has no hook. Save is an opaque `trailing` widget (`sheet_header.dart`), so the frame does not know the action | M | behaviour | CONFIRMED |
| `w/form_sheet_frame.dart:231–238` | `ModalRoute.of(context)?.secondaryAnimation` | Works in a dialog or popup route; silently does nothing in an overlay popover | none | none | CONFIRMED |
| `w/color_picker_sheet.dart:393`, `w/color_palette_sheet.dart:178`, `w/icon_picker_sheet.dart:238`, `w/content_rows.dart:322` | `max(viewInsets.bottom, viewPadding.bottom)` | Harmless where both are 0 | none | none | PLAUSIBLE |

### 3. Metrics

| Place | What is there | What the question needs | Effort | Risk | Status |
|---|---|---|---|---|---|
| `c/form_metrics.dart`, `c/row_metrics.dart`, `c/app_bar_metrics.dart` | `static const`; about 1,224 / 683 / 94 reads in `lib/`, comments excluded | Any runtime value touches these reads | L | behaviour | CONFIRMED |
| Same | About 225 / 237 / 21 reads inside `const` expressions, about 92 in `const` declarations, 20 default parameters (regex count) | These stop compiling once a value is not constant | L | none | CONFIRMED (approximate) |
| `c/form_metrics.dart` | `rowMinHeight = RowMetrics.singleLineMinHeight` | §5.3 splits it: browser row 36, form row 40. Also derived: `twoLineRowMinHeight`, `labelSize`, `captionSize`, `glyphSize`, `searchFieldPadding`, `settingsRowVerticalPadding` | S | none | CONFIRMED |
| `c/form_metrics.dart`, `c/app_theme.dart` | `menuRowHeight = 44` and `menuItemHeight = 44.0`; menu widths 220 and 236 | Two sources for one Mac number (28); 15 and 14 reads | S | none | CONFIRMED |
| `c/app_theme.dart` (`_light`, `_dark`, `_themeFor`) | `static final ThemeData _light` | Sets no `textTheme`, density, tap-target, dialog or bottom-sheet theme. Mac text sizes cannot come from the theme alone: rows read the metrics | M | none | CONFIRMED |
| `MUI/theme_data.dart:483–491` | Desktop defaults: `shrinkWrap`, `VisualDensity.compact` | Already differs on a Mac: an unsized `IconButton` (`sheet_header.dart:88`) shrinks from its 48 target, moving the title | S | behaviour | CONFIRMED (defaults); PLAUSIBLE (shift) |
| 110 literals in 29 files; in this area `w/content_rows.dart:353, 546`, `w/info_chip.dart:28` | `fontSize: 16`, `14`, `12` | Bypass any metric set | M | none | CONFIRMED |
| Text scale, app-wide | About 20 `withClampedTextScaling` sites; dialog title capped at 1.2, actions at 1.6 | A Zoom through `MediaQuery.textScaler` reaches rows, settings kit and dialogs, but stops at the caps. `markdown_bar.dart:1225`, `time_pad_sheet.dart:378` and `lib/pages/alarm_page.dart:485` opt out | S | behaviour | CONFIRMED |
| `lib/main.dart:907`, `lib/core/qa/qa_overrides.dart:31` | `QaTextScale` inside `MaterialApp.builder` | The existing pattern for an app-wide scale; Zoom could sit there | S | none | CONFIRMED |

### 4. Menus

| Place | What is there | What the question needs | Effort | Risk | Status |
|---|---|---|---|---|---|
| `w/form_menu_item.dart:170, 230, 324` | `formMenuPosition(BuildContext anchor, …)` | Position comes from the anchor's render box; no overload takes a point. Items, surface, width floor and flip logic are reusable | S | none | CONFIRMED |
| `w/form_menu_item.dart` (`formMenuHeight`, `_formMenuHeightOf`, `FormMenuChoiceItem`) | `super(height: FormMetrics.menuRowHeight)` | Height estimate and rows both follow the constant; must change together | S | none | CONFIRMED |
| `FormMenuChoiceItem` | `role: SemanticsRole.menuItemRadio` | Actions announced as radio items; a context menu wants plain `PopupMenuItem`s, as `color_swatch_picker.dart:276` does | S | none | CONFIRMED |
| Open menu, keyboard | Material popup route; arrows, Enter and Esc come from the default shortcuts (`SDKW/app.dart:1349–1364`) | Nothing is highlighted until the first arrow; no type-ahead. Hover highlight is `InkWell`'s | M for type-ahead | none | PLAUSIBLE |
| 16 `PopupMenuButton` sites outside the area, e.g. `w/note_overflow_menu.dart:92` | Own item lists | Actions are built inside each button, so a menu bar or context menu cannot read them | L | none | CONFIRMED (sites) |
| `w/content_rows.dart:311` `showRowActionSheet`; callers `w/folder_row.dart:294`, `w/note_row.dart:348`, `lib/controllers/note_chart_door.dart:177`, `w/guide_sync_try_folder.dart:383` | A list of `RowAction` in a sheet | The nearest thing to a context-menu model: icon, label, enabled, caption, checked. Its `headerBuilder` (colour strip) has no menu form | M | behaviour | CONFIRMED |

### 5. Dialogs and messages

| Place | What is there | What the question needs | Effort | Risk | Status |
|---|---|---|---|---|---|
| `w/app_dialogs.dart` `choose`, `radioSelect`; `w/icon_picker_dialog.dart:275` | `width: double.maxFinite` | `MUI/dialog.dart:283` sets only `minWidth: 280`, inset 40, so these fill about 1,200 pt of a 1280 window; the icon grid's 5 columns become huge cells in a 400 pt box | S | behaviour | CONFIRMED |
| `w/app_dialogs.dart` `confirm`, `action`, `about` | `Text(content!)` | No maximum width: long text runs on one line up to the window | S | none | CONFIRMED |
| `w/app_dialogs.dart` `confirm`, `confirmDiscard` | No `autofocus` on any button | Enter does nothing until Tab; no default button. Esc cancels. `textInput` autofocuses and Enter confirms | S | behaviour | CONFIRMED |
| `w/app_dialogs.dart:285, 339, 414` | `PopScope(canPop: false` with `barrierDismissible: false` | Esc is inert, as intended (`action` only when not dismissible) | none | none | CONFIRMED |
| `w/overlay_snackbar.dart` (`left: 16, right: 16`); `lib/utils/custom_snackbar.dart` `_scaffoldBar`; `c/app_spacing.dart:81` | Bar spans the window less 32 pt | No maximum width: about 1,248 pt at 1280. In a column shell, `Overlay.of` spans the whole window | S | none | CONFIRMED |

### 6. Rows under a pointer and a keyboard

| Place | What is there | What the question needs | Effort | Risk | Status |
|---|---|---|---|---|---|
| `w/form_rows/` (picker, switch, radio, check, action, meter, hero, chips) | `InkWell(onTap: …)` | Hover tint, focus tint and Tab order come free. The cursor stays the arrow on desktop (`SDKW/widget_state.dart:435–440`). No right-click parameter | S | none | CONFIRMED |
| `w/form_rows/choice_rows.dart:203, 214, 431, 488`; `picker_rows.dart:463` | `InkWell` around a live `Switch` / `Checkbox` | Two Tab stops per row for one action | S | behaviour | PLAUSIBLE |
| `w/settings_reorder.dart` `ReorderHandle` | `ReorderableDragStartListener` | Starts at once, good for a mouse. No grab cursor or tooltip | S | none | CONFIRMED |
| `w/color_palette_sheet.dart:297` | `ReorderableDelayedDragStartListener` | Whole-row lift needs a long press; the handle works at once | S | none | CONFIRMED |
| `w/form_rows/entry_row.dart:126–129`, `search_row.dart:52` | `onEditingComplete: keepFocusOnSubmit ? () {} : null` | Enter submits, then drops focus unless `keepFocusOnSubmit` (`SDKW/editable_text.dart:3979–4003`). Tab moves on | S | behaviour | CONFIRMED |
| `w/form_rows/title_rows.dart:128–132` | `maxLines: null … TextInputAction.done`, newlines denied | Enter should submit, Tab move on | none | none | PLAUSIBLE |
| `w/form_rows/meter_and_stepper_rows.dart:645–708`; `w/slider_setting_row.dart:271`; `w/settings_section_list.dart:1308` | Buttons plus an optional field; stock `Slider` | Work by click and Tab. No ↑/↓ on the stepper | S | none | CONFIRMED |
| Scroll views | None sets a scrollbar in the area | `MaterialScrollBehavior` adds one to every vertical scrollable on macOS (`MUI/app.dart`). A mouse cannot drag-scroll (`SDKW/scroll_configuration.dart:29–37`) | none | none | CONFIRMED |

### 7–8. Content rows, settings kit, pickers

| Place | What is there | What the question needs | Effort | Risk | Status |
|---|---|---|---|---|---|
| `w/content_rows.dart:77–81` | `primaryContainer.withValues(alpha: 0.5)` | §5.1 wants a rounded `secondaryContainer` selection on flat rows. The shell draws only grouped cards; a middle row is an unclipped `ColoredBox`. No flat style, no "current" state apart from "selected" | M | behaviour | CONFIRMED |
| `w/content_rows.dart` `ContentRowShell` | `RowMetrics.groupInset` 16 each side, `groupGap` 18 | Sets no height: 36 / 50 is decided by its callers. A 300 pt list leaves 268 per row | S | none | CONFIRMED |
| `w/settings_section_list.dart:131–320` | `ListView(padding: …)` | No maximum width: at 900 pt a title and its value sit at opposite edges | S | none | CONFIRMED |
| `w/settings_section_list.dart:1098–1118`, `1308` | `SizedBox(width: double.infinity, child: SegmentedButton` | Choices and sliders stretch to the full pane; the measuring picks horizontal correctly | S | none | CONFIRMED |
| `w/settings_section_list.dart:1049–1060` | `density.baseSizeAdjustment.dy` | Already follows desktop density, so values may drop under the title sooner than on the phone | none | none | PLAUSIBLE |
| `w/color_swatch_picker.dart:413, 573` | `onLongPress: () => _openMenu(dotContext, swatch)` | Edit / Delete / Manage only by holding the button; right-click does nothing. The menu is already anchored to the dot | S | none | CONFIRMED |
| `w/color_picker_sheet.dart:308–380, 723, 809` | `Focus(onKeyEvent: …)` | Works: arrows, Shift for coarse steps, a drawn focus ring | none | none | CONFIRMED |
| `w/icon_picker_sheet.dart:238–400` | 48 dp `InkResponse` tiles, `Tooltip` with the raw key | Mouse, Tab and tooltip work; the tooltip is the English key | S | none | CONFIRMED |

### Shared files

- `c/form_metrics.dart`, `c/row_metrics.dart`, `c/app_bar_metrics.dart`, `c/app_theme.dart`
- `lib/main.dart` (`MaterialApp.builder`, for Zoom or a metric scope)
- The 60 sheet files, most of them owned by other areas
- `w/form_rows.dart` and its parts, `w/form_sheet_frame.dart`, `w/form_menu_item.dart`, `w/content_rows.dart`, `w/app_dialogs.dart`
- The three ARBs, only if a context menu or Zoom adds strings
- Tests: about 876 metric references in `test/` (608 / 221 / 47); `test/widgets/sheet_bottom_clearance_test.dart`, `form_rows_test.dart`, `form_menu_above_test.dart`, `content_rows_test.dart`, `app_dialogs_test.dart`, `test/constants/app_theme_test.dart`
- `pubspec.yaml` and `lib/core/di/injection.dart`: no need found

### Unknowns

- **O3, as far as reading goes: one scale cannot produce §5.3.** The Mac / phone ratios run from 0.64 (menu row) through 0.75 (single row), 0.83 (form row), 0.87 (row title) and 1.0 (section label) to 1.08 (toolbar), and one constant (48) becomes two (36 and 40). It takes a second set of values. Open: how a read finds its set. A getter on the platform breaks the roughly 480 `const` expressions; a lookup through `context` also reaches static helpers and default parameters. It also depends on whether a Mac window under 700 pt, "the phone layout, unchanged", uses phone sizes; if so the choice follows width, not platform. Question for the owner.
- Does a two-finger scroll over a sheet's header dismiss it? A run on a Mac with a trackpad.
- First arrow key in an open menu, and the two Tab stops per switch row: a run, or a widget test with the macOS platform override.
- `viewPadding.top` under a unified title bar (O2): a run once the bar exists.

### Outside the area

- `w/folder_row.dart:138` and `w/note_row.dart:172` hold the long press that must also become a right-click.
- `w/calendar_day_bars.dart:266` draws 9 pt text, under §5.3's floor of 10.
- `w/list_scrubber.dart:118` draws its own `Scrollbar`; may double the automatic one on a Mac.

### Not reached

- `w/value_change_highlight.dart`, `w/ready_cue.dart` and `w/legacy_material_scope.dart` were only skimmed; nothing platform-bound was seen.
- The calendar, chart, guide and alarm metric classes in `lib/constants/` were not audited.
- Callers of the 62 openers were not checked one by one for the context they pass.

Most costly point: 1, the sheet presenter sweep.

## Area 3 — Browser and search

**Area 3, folder browser and search.** The rows, services and search logic can be reused. The page cannot sit in a column as it is: each folder level is a pushed route, reloads and exits depend on route coverage, and two app-wide blocs each serve one folder. Rows have no secondary click, modifier click or current-row state.

Paths are relative to `frontend/anta`. Abbreviations: FP = `lib/pages/optimized_folder_content_page.dart`, AN = `lib/pages/all_notes_page.dart`, SP = `lib/pages/search_page.dart`, NB = `lib/bloc/optimized_note/optimized_note_bloc.dart`, FB = `lib/bloc/optimized_folder/optimized_folder_bloc.dart`, W = `lib/widgets`, S = `lib/services`. C = CONFIRMED by reading code (nothing was run), P = PLAUSIBLE.

| # | file:line | What is there | What §5 needs there | Effort | Risk | |
|---|---|---|---|---|---|---|
| **1. Page as a column** | | | | | | |
| 1 | FP:1423–1566; AN:341–399 | Own `Scaffold` with drawer, sliver bar and bottom bar | A list body that can be hosted without that chrome | L | behaviour | C |
| 2 | FP:1483, W/`folder_sliver_app_bar.dart`:184, 115–119 | `SliverAppBar.large`, 116 / 102 expanded, 48 collapsed | A 52 pt toolbar with title and count subtitle. The bar swap (FP:266, 689–714) and refresh inset (FP:1444, AN:347) are computed from this height | M | behaviour | C |
| 3 | FP:1426, 1517; AN:344, 424; W/`folder_sliver_app_bar.dart`:237, 247 | Drawer, its menu button; the ⋮ "Settings" item opens the drawer | No drawer; "Settings" needs another target | S | behaviour | C |
| 4 | FP:1624–1690; count 1724–1785 | Bottom bar: New folder, Import (root) or New Note, count label | Toolbar buttons; the count builder reads bloc totals and is separable, though private | M | none | C |
| 5 | FP:3180; `createFromBarBelow` in `lib/l10n/app_{en,de,ro}.arb` (en :2924) | "Use the bar below to add one" | Wrong once the bar is a toolbar; needs another string | S | none | C |
| 6 | FP:1571–1607; AN:403 | `PopScope`: back leaves selection, then search, then the folder | No pop happens in a column, so leaving selection or search needs its own trigger | M | behaviour | C |
| 7 | FP:910, 934–958, 967; AN:148, 158–167; SP:98 (`didPushNext`/`didPopNext`) | Return re-aims blocs and re-reads settings, partner look and search hits | None fires while the list stays visible: a changed preview setting or edited hit stays stale | M | behaviour | C |
| 8 | FP:1381–1396, 526 | `_inFront()` asks `route.isCurrent` and `routeObserver.pageRoutes` | "In front" must mean "is the list column"; under a covering page route, reloads are turned away and wait for `didPopNext` | M | behaviour | C |
| 9 | W/`folder_row.dart`:129–137; W/`note_row.dart`:163–171; FP:2838, 2858, 2877, 3268; AN:498 | Tap pushes a route; `.then(onReturn)` reloads on pop | Tap sets the column's folder or note; the reload tied to the pop has no equivalent | M | behaviour | C |
| 10 | FP:2220–2237; W/`folder_sliver_app_bar.dart`:22; S/`app_navigator.dart`:239, 312 | Breadcrumb searches live routes, else `pushReplacement`; root is `isFirst` | One list has no ancestor routes: selecting an ancestor must change the shown folder | M | behaviour | C |
| 11 | FP:2472 (`_deleteCurrentFolder`); 509–558 (`_leaveIfPartnerFolderGone`) | Both close the page by popping or removing routes | Column should move to the parent; the second returns early on a first route (518), leaving a gone folder shown | M | behaviour | C |
| 12 | FP:215, 297, 336, 420–441; `folderId` read from `widget` throughout | Scroll, selection, sort, page depth and search live in State, loaded once in `initState`; no `didUpdateWidget` | Changing `folderId` on the same State keeps the old folder's data; a new key loses scroll and depth per folder | M | behaviour | C |
| 13 | FP:2160, 2177, 3020, 3071 | Sort saved only when `folderId != null`; no root key found in settings | On the phone the root is never disposed. A column that remounts the root returns to Name A–Z, hiding a manual order | S | behaviour (positions stay stored) | C |
| 14 | W/`infinite_scroll_list.dart`:54–66; page size 20, `lib/constants/app_constants.dart`:80 | Next page loads only from a scroll event | If 20 rows fit the viewport nothing scrolls and page 2 never loads: about 1,000 pt at 50 pt rows. Affects folders and All notes | S | behaviour | C (code), P (on screen) |
| 15 | FP:1441; AN:346 | `RefreshIndicator`, the only manual refresh | It starts only with `dragDetails` (`PUB/material_ui-1.12.0/lib/src/refresh_indicator.dart`): a mouse wheel cannot trigger it; trackpad is a drag device in the SDK's `scroll_configuration.dart` | S | behaviour | C (wheel), P (trackpad) |
| **2. The two blocs** | | | | | | |
| 16 | `lib/main.dart`:866–867; FB:14, 107–119; FP:829, 838 | One folder bloc, one `_currentParentId`; states for other parents are filtered out | Two folders at once need two instances or service reads. DI already has factories (`lib/core/di/injection.dart`:423, 427) | M | behaviour | C |
| 17 | `lib/pages/optimized_note_editor_page/loading.dart`:14; NB:309, 227 | Editor load emits `ContentLoaded`; `LoadMoreNotes` returns unless state is `Loaded` | List keeps its rows, but **paging stops after a note opens** until a refresh emits `Loaded`. The phone reloads on return | M | behaviour | C |
| 18 | NB:340, 156, 475–491 | Create refreshes `event.folderId`, sets `_lastPaginatedNotes`, emits that folder's rows, without re-aiming | Note created in B with list on A: the bloc holds B's rows; A's next load-more appends to them and labels the result A (NB:236–268) | M | behaviour (display) | C (code), P (seen) |
| 19 | NB:367; FP:216 | Every update, auto-saves included, refreshes the open list; default sort is last edited | The visible list re-reads all loaded pages and the edited note jumps to the top while typing | S | behaviour | C |
| 20 | AN:136–138, 211–227; NB:166 | All notes reloads 120 ms after any note change, via `Loading` | Same while typing; `_lastNotes` hides the blank, `hasMore` is false for that frame | S | behaviour | C |
| 21 | Editor `context.read<OptimizedNoteBloc>`: `lib/pages/optimized_note_editor_page.dart`:264, 501; `.../note_actions.dart`:196, 229 | Editor loads, saves and deletes through the list's bloc | List and editor must share an instance or be split; `changes` streams already carry writes to both | M | data (save path) | C |
| 22 | S/`folder_storage_service.dart`:148, 209, 582, 587, 141; S/`note_storage_service.dart`:116, 698 | `loadAllFoldersForParent`, `getNoteCountsWithDescendants`, `changes`, `shareFactsChanged`, `loadPartnerTopFolders`, `getNoteCount(null)` | Enough for the two-level sidebar without the page bloc. No folder "watch" stream; `loadAllFoldersForParent` takes no sort order | M | none | C |
| 23 | FP:1792–1859 | Import/export dialog and snackbars live in the folder page's listener | Export from a sidebar row or All notes with no folder page mounted gets no feedback; two mounted lists would each react | M | behaviour | C |
| **3. Rows** | | | | | | |
| 24 | W/`folder_row.dart`:125–144; W/`note_row.dart`:159–178; W/`search_surface.dart`:660 | Tap opens or toggles; long-press opens the action sheet. No secondary tap; search results have no action menu at all | Right-click menu. `InkWell` offers `onSecondaryTapDown`/`Up` | M | none | C |
| 25 | W/`folder_row.dart`:289–371; W/`note_row.dart`:343–440 | Actions built inline in private methods, colour strip as sheet header | A builder the sheet, context menu and menu bar share | M | none | C |
| 26 | W/`folder_row.dart`:110, 154; W/`note_row.dart`:148, 188 | `isSelected` is selection membership only and adds a check glyph | No current-row highlight exists; needs a separate flag and the open note's id | M | none | C |
| 27 | `lib/constants/row_metrics.dart`:13–63 | Rows 48 / 62, titles 15, inset 16, radius 14, gap 18 | 36 / 50, 13, radius 10. At 300 pt the group insets leave 268 | S per consumer | none | C |
| 28 | FP:2769; AN:325; `groupPosition` on every row | Rows carry card corners, divider and gap | Flat rows need a second look in the row shell; labels at FP:2719–2766 can stay | S | none | C |
| 29 | FP:2794–2805; W/`folder_row.dart`:249; W/`note_row.dart`:238 | Reorder only in selection mode, by a handle | Handle works with a pointer; outside selection mode there is no drag | M | data (positions) | C (code), P (feel) |
| 30 | W/`folder_row.dart`:190, 206; W/`note_row.dart`:258 | `LongPressDraggable` of selected rows (250 ms) onto a `FolderRow` | Mouse drag needs a hold first; sidebar rows need a `DragTarget` that calls `_onDropOnFolder` (FP:1325) | M | data (moves) | C |
| 31 | W/`label_dot.dart`:68–84; W/`row_share_mark.dart`:22–94 | Dot trailing or stripe leading; share sign before the count | Fits as is; sizes come from `RowMetrics` | none | none | C |
| **4. Selection** | | | | | | |
| 32 | `lib/controllers/selection_controller.dart`:25–80 | `toggle`, `add`, `addAll`, `activate`, `deselectAll`, `clear` | ⌘-click fits `toggle`. No anchor or range: ⇧-click needs both, over `_entries` (FP:379) | S | none | C |
| 33 | FP:1429, 1555, 2794, 422–434 | Any selection swaps the bar, replaces the list sliver, closes search | ⌘-click should not change the layout; mode and selection are one flag (`isActive`) | M | behaviour | C |
| 34 | FP:1086, 1433 | Select all covers loaded notes only (all folders) | ⌘A would miss unloaded pages, and says so nowhere | S | behaviour | C |
| 35 | W/`selection_action_bar.dart`:49; W/`selection_app_bar.dart`:38–62 | Phone-height bar with 4 actions; select-all button has no tooltip | Actions move to toolbar or context menu; pointer needs the tooltip | S | none | C |
| 36 | All area paths | Grep for `Shortcuts`, `LogicalKeyboardKey`, `onSecondaryTap`: 0 hits | ⌘A, Delete, Esc and Return on a row need handlers | M | none | C |
| **5. Search** | | | | | | |
| 37 | FP:1462–1480, 722–750; AN:365–380, 232 | In-place search replaces the list and its bar inside the page | Trailing field drives the same `InPlaceSearchController` (`lib/controllers/in_place_search_controller.dart`:19–126: `open`, `onChanged`, `onSubmitted`, `leave`); its results need a host | M | behaviour | C |
| 38 | FP:276; AN:80; SP:55 | One `SearchBloc` per page, built at mount | A window-level field needs one bloc above the columns; scope follows the list (`_folderScope`, FP:716) | M | behaviour | C |
| 39 | S/`app_navigator.dart`:475; `lib/pages/optimized_note_editor_page/taps.dart`:189 | `toSearch` pushes `SearchPage`; its only caller is a `#tag` tap | Should fill the toolbar field; the push would cover the columns | S | behaviour | C |
| 40 | W/`search_field_app_bar.dart`:62–101; W/`search_surface.dart`:333 | Field, back arrow, scope and colour chips in one sliver bar | `SearchBarField` is reusable; chips need a place under the list toolbar | S | none | C |
| **6. All notes and Recent** | | | | | | |
| 41 | AN:127, 129, 225, 281, 437, 491 | Same bloc aimed at `null`; fixed sort; Recent capped at 50, own notes only; path line; no selection, Label or create | Same column with a third row line, so not 50 pt. Rows lack `onLongPressItem`, so ⌘-click has nothing to attach to | M | behaviour | C |
| 42 | FP:2496–2537; ids `lib/constants/semantics_ids.dart`:182–183 | Smart rows at the root list carry `drawer-all-notes`, `drawer-recent` | Shown again in the sidebar, the ids would exist twice | S | none | C |

**7. Commands (C).** Handlers are private to the page State or the row, so nothing outside can call them.

| Action | Handler |
|---|---|
| Sort by | FP:1897, then 1944 / 2026; applied 2151 / 2168 |
| Select · Select all | `activate` FP:1512 · FP:1086 |
| Move History | `showMoveHistorySheet` FP:1514 (public) |
| Current folder: rename · move · send a copy · delete | FP:2239 · 2271 · 2286 · 2427 |
| Share with partner | FP:2359 |
| Import · New folder · New Note | FP:3206 · 3238 · 3267 |
| Search | FP:722, AN:232 |
| Selection: Label · Move · Send a copy · Delete | FP:1176 · 1206 · 1221 · 1280 |
| Folder row: label · rename · move · send a copy · delete | W/`folder_row.dart`:307 · 373 · 336 · 357 · 403 |
| Note row: label · rename · move · send a copy · chart · copy to mine · delete | W/`note_row.dart`:361 · 450 · 390 · 442 · 411 · 423 · 480 |

Rename and delete exist twice for folders (page and row). `MoveCoordinator` (S/`move_coordinator.dart`:68, 86, 112, 172) is static and public but needs a mounted `BuildContext` for the picker, snackbar and Undo.

**Pickers and sheets (C).** None holds a form, so none has a discard guard. Only `_deleteSelected` blocks a second run (`_deletingSelected`, FP:1281).

| Surface | Opens by | Note |
|---|---|---|
| `folder_picker_dialog.dart`:50 | `showDialog` | height 460; search field not autofocused |
| `note_picker_dialog.dart`:20 | `showDialog` | autofocus; 6 per page; no caller in this area |
| `move_history_sheet.dart`:12 | `showModalBottomSheet` | `DraggableScrollableSheet` at 0.45 / 0.75 of the height |
| `label_swatch_strip.dart`:24 | `showModalBottomSheet` | strip divides the full width by 8 |
| Sort sheets FP:1900, 1947, 2029 | `showModalBottomSheet` | two steps; a submenu on the Mac |
| Row action sheet, `lib/widgets/content_rows.dart`:311 | `showModalBottomSheet` | becomes the context menu |
| Overflow, `folder_overflow_menu.dart`:150; ancestors, `folder_sliver_app_bar.dart`:30 | `PopupMenuButton` / `showMenu` | fixed width; already the right form |

### Shared files
- `lib/l10n/app_{en,de,ro}.arb` (row 5, menu titles)
- `lib/core/di/injection.dart` and `lib/main.dart`:866–867, if the blocs are split
- `lib/services/app_navigator.dart`
- `lib/widgets/content_rows.dart`; `lib/constants/row_metrics.dart`, `app_bar_metrics.dart`, `semantics_ids.dart`
- `lib/bloc/optimized_note/*`, `lib/utils/bloc_helpers.dart` (shared with the editor)
- `lib/widgets/app_drawer.dart`, if sidebar rows are extracted from it
- `pubspec.yaml`, platform folders, generated files: nothing found that needs them, apart from regenerated l10n

### Unknowns
- Rows 14, 17 and 18 come from code. A macOS run with 25+ notes in one folder and a tall window would show them.
- How hold-to-drag feels with a mouse, and whether a trackpad pull refreshes: a device run.
- Whether arrow keys and Return already move and open through `InkWell` focus: a device run.
- For the owner: does a third-level folder replace the list or expand in it; does the root's "Folders" list still exist beside the sidebar; does the list re-sort while a note is being typed; may the root's sort be stored (today it is not)?

### Outside the area
- `ContentRowShell` (`lib/widgets/content_rows.dart`:34) draws the card and the selected tint (`primaryContainer`; §5.1 says `secondaryContainer` for the sidebar).
- The editor's "Open folder" uses `popToFolder` / `popToAncestor` (`lib/pages/optimized_note_editor_page/note_actions.dart`:136–138).
- `toFolder` is also called from `lib/widgets/share_folders_sheets.dart`:50.
- `list_scrubber.dart` and `scroll_progress_indicator.dart` have no user in this area; they serve the calendar and the editor.

### Not reached
- Searched by pattern only: `folder_search_service.dart`, `move_history_service.dart`, `move_history_store.dart`, `mixed_reorder_service.dart`, `recent_destinations_service.dart`, most of `search_bloc.dart`, `label_dot.dart`, `row_share_mark.dart`.
- `scroll_progress_indicator.dart` and the `note_picker` bloc: not opened beyond their use sites.
- `feature-areas.md`: only the openings of the browser and search entries.
- The existing tests: listed, not read.

Point that cost the most: 2, the two blocs.

## Area 4 — Note editor

**Area 4, the note editor.** The engine already runs on macOS with a keyboard and mouse, but the page is a route and only its `PopScope` runs the safe exit. A quit, a column swap or an emptied column has nothing to call, and four ways to lose text exist. Right-click throws and ⌘F opens an invisible search.

Everything was read, nothing was run: CONFIRMED means the code shows it. Abbreviations: `P` = `lib/pages/optimized_note_editor_page.dart`, `P/x` = the part `lib/pages/optimized_note_editor_page/x.dart`, `W` = `lib/widgets/modern_editor_wrapper.dart`, `NSC` = `lib/controllers/note_save_coordinator.dart`, `ASS` = `lib/services/auto_save_service.dart`, `F/` = `packages/re_editor/lib/src/`, `MB` = `lib/widgets/markdown_bar.dart`.

### Findings

| # | file:line | what is there | what the question needs | effort | risk | status |
|---|---|---|---|---|---|---|
| **1** | **The page as a column** | | | | | |
| 1 | `P:579–612`, `P/note_actions:7–52` | Exit order: (1) close an open drawer and stop; (2) latch `_isExiting`; (3) `_saveBeforeExit`: unfocus, await position save, await `_saves.saveBeforeExit()` (writes, or creates the note; a taken title keeps the old one, or creates untitled); (4) await `_keptDeletedNotesText()` (text of a note deleted elsewhere is filed as a new note, else the exit is refused); (5) pop; (6) `exitAborted()` if still current | Swap, empty and quit must run 2–4 and be able to be refused. All of it is private to the State | M | data | CONFIRMED |
| 2 | `P:450–486`, `ASS:392–398` | `dispose` cancels the debounce, interval and retry timers and writes no text | Disposing alone loses up to 5 s of typing, all unsaved text when auto-save is off, the position and the deleted-note text. Only settings are flushed (`editor_settings_controller.dart:119`) | M | data | CONFIRMED |
| 3 | `NSC:491–530`, `lib/bloc/optimized_note/optimized_note_bloc.dart:328–340` | `CreateOptimizedNote` has no completer; `flush()` returns once it is dispatched | A quit handler awaiting `saveBeforeExit` returns before a new note is in the database. Updates are awaited (`NSC:447`) | S | data | CONFIRMED |
| 4 | `NSC:345–351`, `:211–225` | With a create in flight, `flush()` awaits only its dispatch; the later text goes to a debounce | Text typed between that dispatch and the exit is lost when `dispose` cancels the debounce. Immediate on a column swap | S | data | CONFIRMED |
| 5 | `NSC:507` (cleared only at `:213`), `P:541–546` | A failed create emits an error the page ignores; `_isCreatingNewNote` stays true | The new note is never written again that session | S | data | CONFIRMED |
| 6 | `P:503–513` | `OptimizedNoteCreated` is adopted by any page with `isCreatingNewNote`; the state carries no request id | Two quick ⌘N with a swap: the second editor can adopt the first note's id and overwrite it | S | data | PLAUSIBLE |
| 7 | `ASS:291–299`, `:341–354` | `forceSave` swallows failures into `SaveStatus.error` | Exit pops, and a quit would go on, over a failed write. A caller must read `saveStatus` or `hasChanges` | S | data | CONFIRMED |
| 8 | `ASS:148–154`, `lib/services/sync/open_note_registry.dart:21` | `_live` is private; `hasAnyPendingChanges()` answers yes/no and misses a never-created note. The registry holds only a conflict callback | Nothing lets a quit handler find and await the open editors | S | data | CONFIRMED |
| 9 | `P:324–332` | Flushes on paused, inactive, detached | `inactive` flushes when the app loses focus; ⌘Q and window close do not (area 1). The flush is unawaited (`NSC:309–319`) | S | data | CONFIRMED |
| 10 | `P:160–321` | Note id, coordinator, position and load are fixed in `initState`; no `didUpdateWidget` | One State per note: the column needs a key per note, so undo history goes at each swap | S | behaviour | CONFIRMED |
| 11 | `P:305–307` vs `:455–456` | Init sets the counter note context; dispose sets it to `null` on app-wide objects | In a keyed swap the old State is disposed after the new one's init: per-note counters lose their note | S | data | PLAUSIBLE |
| 12 | `P:613–617`, `:635`, `:674`; `lib/widgets/unified_app_bars.dart:169–174` | Own `Scaffold`, `AppDrawer`, edge drag, back/menu pair; overflow Settings opens the drawer | A column has no drawer or back; Settings has no target | M | behaviour | CONFIRMED |
| 13 | `P:338–341`, `:423–442` | `RouteAware`: settings, bar, content and share sign re-read in `didPopNext`; flush in `didPushNext` | Settings in another window, or a sibling column, fires neither: settings go stale and the flush is skipped | M | data | CONFIRMED |
| 14 | `P/note_actions:231`, `P/remote:473–485`, `P:606`, `P/note_actions:136–138` | Delete, remote delete, exit and Open folder pop the navigator | In a column they would pop the shell; they need "empty the column" | M | behaviour | CONFIRMED |
| 15 | `P/state:292`; used at `P/taps:188, 238, 259`, `P/remote:188, 211, 267, 290, 315, 423, 450, 509` | `_isCurrentRoute` means "in front" | True for every column of one route, false under any panel | M | behaviour | CONFIRMED |
| 16 | `P/taps:189, 260`, `P/toolbar:84, 358` | Tag, wiki link, counters and bar settings push full pages | Each needs a column, panel or settings target. A wiki link stacks a second live editor | M | behaviour | CONFIRMED |
| **2** | **Width** | | | | | |
| 17 | `W:1151–1158`, `:1026–1090` | Text fills the wrapper minus padding 20 / 20+16; no cap. An `editorPadding` parameter exists | Cap by padding: the whole column stays clickable and the rail stays at its edge. Cap by an outer box: margins go dead and the rail moves in | S | none | CONFIRMED |
| 18 | `P/inputs:188–209`, `lib/utils/editor_width_calculator.dart:140–162` | Paste reflow measures the whole wrapper minus its own constant padding | With a cap by padding, reflow breaks at the uncapped width. It writes hard line breaks into the note, and is on by default (`settings_keys.dart:719`) | S | data | CONFIRMED |
| 19 | `P/inputs:203–208` vs `W:1153–1158` | Reflow uses 16 pt sides, the editor 20 | Already 6 pt wider than the real wrap after the 2 pt margin | S | behaviour | CONFIRMED |
| 20 | `W:1063–1068`, `lib/widgets/editor_chunk_overlay.dart:257` | The debug overlay repeats the padding constant | Must follow the cap; developer option only | S | none | CONFIRMED |
| 21 | `W:1073–1087`, `:1170`, `:1179` | Rail at `right: 0`; native scrollbars off on both axes | With word wrap off, sideways scrolling has no bar. Ghost text and the gutter read no width of their own | S | behaviour | CONFIRMED |
| **3** | **The markdown bar** | | | | | |
| 22 | `P:800–815`, `P/views:13–19` | Last child of the body column, plus the bottom safe area; body padded by the keyboard inset | A strip above the text is a second placement in `build`; both insets should be 0 on macOS | S | none | CONFIRMED |
| 23 | `lib/constants/markdown_bar_metrics.dart:13, 19, 24, 31`; `MB:143` | 48 buttons, 24 glyphs, 20 letters, plus vertical padding, all const | 36 pt needs a second metric set; the suggestion row shares the height (`MB:283–309`) | M | none | CONFIRMED |
| 24 | `lib/constants/app_theme.dart:148–153` | `Border(top: …)` | Above the text the hairline belongs at the bottom. The heading menu already picks the roomier side (`form_menu_item.dart:60`) | S | none | CONFIRMED |
| 25 | `MB:255–262`, `:391–437`, `:454–480` | Overflow is horizontal scrolling behind an edge fade; no overflow menu. `lib/` sets no `dragDevices` | A plain mouse cannot drag the strip, and a vertical wheel is not a sideways scroll | M | behaviour | PLAUSIBLE |
| 26 | `MB:215–227`, `:1001`, `:706–708` | Reorder is a bar button; its chips use `LongPressDraggable`; panel height is a share of the window | Press-and-hold with a mouse; above the text the panel pushes the note down | S | behaviour | CONFIRMED |
| 27 | 9 calls with `withToolbarOffset: true`: `P/inputs:183`, `P/remote:202, 271, 294, 319, 427`, `P/toolbar:69, 127`, `P/taps:68` | Snackbar raised 70 pt over the docked bar | Nothing to clear once the bar is on top | S | none | CONFIRMED |
| **4** | **Format commands** | | | | | |
| 28 | `P/toolbar:231–304`, `lib/controllers/shortcut_applier.dart:174, 540, 673` | Bold, Italic → `toggleWrap`; Checkbox, Bulleted, Numbered → `toggleLinePrefix`; the user's own → `resolve` (`:53`); all through private `_handleShortcut` | A menu item needs that method on the focused page (undo grouping, paste guard, reflow, dirty flag), not a bloc event. It takes focus itself. The list is `_shortcuts` (`P/state:275`) | M | data | CONFIRMED |
| 29 | `P/toolbar:195–304` | No check of `_readOnly`, `_showPreview` or `_isLoading`; only the hidden bar protects | A menu must disable itself there; so must a Paste that calls the controller directly | S | data | CONFIRMED |
| 30 | `W:328–349`, `:991–999` | ⌘B and ⌘I with fixed `**` and `_`, only with editor focus | Skips a Bold or Italic the user edited. A menu key equivalent would double this binding | S | behaviour | CONFIRMED |
| **5** | **The fork on macOS** | | | | | |
| 31 | `F/code_shortcuts.dart:291–446` | ⌘A X C V Z ⇧⌘Z; ⌘L select line; **⌘D delete line**; ⌘⌫ / ⌘⌦ to line edge; ⌥↑↓ move line; arrows with ⌘ (edge), ⌥ (word), ⇧; ⌥⌫ word; Tab / ⇧Tab; ↩ with ⇧ or ⌘; ⌃T; ⌘/ ⇧⌘/; ⌘F ⌥⌘F ⌥⌘C ⌥⌘R; ⌘S; Esc | Any of these wins over the same menu key while text is focused | S | behaviour | CONFIRMED |
| 32 | `F/_code_shortcuts.dart:108–113`, `:130–287`, `:329` | ⌘S has no handler; ⌘/ has no formatter; both still consume the key | No-ops today that would also block a menu's ⌘S | S | none | CONFIRMED |
| 33 | `F/_code_selection.dart:852` → `:1804`; `W:356` | Desktop passes `null` for `renderRect`; the shared toolbar does `-renderRect!.topLeft` | **Right-click throws** in the root overlay's builder instead of showing Cut / Copy / Paste / Select All / Bold / Italic / Highlight (`W:538–595`). An edit or loss of focus removes the entry. No test makes a secondary click | S | behaviour | CONFIRMED |
| 34 | `F/_code_selection.dart:563–591` | Drag, double click and ⇧-click work; the third click is a new single click | Triple click selects nothing | S | behaviour | CONFIRMED |
| 35 | `F/_code_input.dart:346`; `F/_code_line.dart:520–527` | `performSelector` is empty; Page Up/Down are `// TODO` and unbound on Mac | ⌃A ⌃E ⌃K and Page Up/Down should do nothing in a note; Flutter's own field maps these selectors (`SDK/packages/flutter/lib/src/widgets/editable_text.dart:5389`) | M | behaviour | PLAUSIBLE |
| 36 | `F/_code_editable.dart:288–291` | A tap outside the region unfocuses the editor; the bar is inside it (`MB:269–287`) | A click on the list or toolbar drops the caret; toolbar edit buttons need `CodeEditorTapRegion` | S | behaviour | CONFIRMED |
| 37 | `W:844–896` | A plain click on a checkbox, link, tag, wiki link or money line acts; ⇧- and right-click pass through (`F/_code_selection.dart:426`) | Mac editors often place the caret instead; a decision. Line swipe is touch-only (`F/_code_selection.dart:41–47`); Tab covers it | S | behaviour | CONFIRMED |
| 38 | controller methods, called at `F/_code_shortcuts.dart:130–155` | `cut`, `copy`, `paste`, `selectAll`, `undo`, `redo` are public | Callable from an Edit menu given the page's controller; other text fields need their own route | M | none | CONFIRMED |
| **6** | **Find** | | | | | |
| 39 | `F/_code_find.dart:91–111`, `W:1171–1174` | ⌘F starts the fork's own session; its panel is empty and its field is never mounted | **No search bar opens**; the selected word's matches light up until Esc. Needs to reach `_toggleSearch` (`P/taps:7`). ⌥⌘F the same | S | behaviour | CONFIRMED |
| 40 | `lib/widgets/note_search_bar.dart:289–317`, `:140–150`, `:538` | Next / previous are private; ↩ ⇧↩ Esc work only inside the bar. One real long press: "type a match number" | ⌘G and ⇧⌘G need public next / previous. The long press needs a click equivalent | S | behaviour | CONFIRMED |
| 41 | `P:705–713`, `note_search_bar.dart:50–83` | The bar owns its field, focus and replace row; the model is `ReEditorSearchController` | A window-level field can drive the model, not this widget. `in_place_search_controller.dart` is the lists' search, not this one | M | behaviour | CONFIRMED |
| **7** | **The preview** | | | | | |
| 42 | `P/state:264–271` | `_showPreview` is true whenever "preview when keyboard hidden" is on and no keyboard is up | macOS reports no soft keyboard: with that setting on (off by default, only where preview is reachable), **the note can never be edited**. `scrollCursorOnKeyboard` (`P:383`) is a no-op | S | behaviour | CONFIRMED |
| 43 | `P/preview:146–305`, `P:722–739`, `P/views:115–155` | Toggle swaps two `Offstage` children and saves; padding fixed; 44 pt scrollbar strip at the column's right, with hover | The preview needs the same cap. The double-click line guess (`double_tap_line_detector.dart:76–115`) ignores wrapping. A double click also competes with word selection (`source_mapped_markdown_view.dart:479`) | S | behaviour | CONFIRMED |
| **8** | **Commands and sheets** | | | | | |
| 44 | `P:643–677`; `P/note_actions:55, 116, 153, 182, 208, 234, 249, 259`; `P/toolbar:45, 198, 210, 319`; `P/preview:81–82`; `P/note_actions:305` | Handlers in order: Copy to mine, Open folder, Move, Label, Delete, Send a copy, Chart, Edit title; Counter, Paste, Indent / Outdent, Switch bar; font − / +; top / bottom | All private to the State. A menu bar and toolbar need a published command surface with enabled states (rules in `note_overflow_menu.dart:117–191`) | M | none | CONFIRMED |
| 45 | Bottom sheets: `money_detail_sheet.dart:32`, `bar_switcher_sheet.dart:34`, `note_match_list_sheet.dart:38`, `label_swatch_strip.dart:24`. Dialogs: export (`note_export_dialog.dart:21`), move and copy (`folder_picker_dialog.dart:50`), Edit title (`P/note_actions:287`), counter picker (`P/toolbar:78`), delete (`P/note_actions:216`) | The four sheets call `showModalBottomSheet` directly; none is a guarded form | Presenter: popover or panel. Only Chart (`note_chart_door.dart:75`) and the counter's load wait (`P/toolbar:49`) block re-entry; a repeated menu key can open the rest twice | M | behaviour | CONFIRMED |

### Shared files

- `lib/services/app_navigator.dart`: `toNoteEditor`, `popToFolder`, `routeObserver`, restore
- `lib/widgets/unified_app_bars.dart`, `lib/widgets/form_menu_item.dart`, `lib/utils/custom_snackbar.dart`, `lib/constants/app_spacing.dart`
- `lib/constants/markdown_bar_metrics.dart` and `app_theme.dart` (the guide's stages use `MarkdownBar` and the wrapper too)
- `lib/bloc/optimized_note/` (event, state, bloc), shared with the browser; the counter and markdown bar blocs
- The three ARBs for menu titles; `macos/Runner` for quit
- `packages/re_editor/` is used by every editor host
- No need seen for `pubspec.yaml` or a schema change

### Unknowns

- What the user sees after a right-click, in debug and in release: a run on the Mac.
- Trackpad scrolling, press-and-hold accents, IME candidate placement, dictation and the emoji picker in the fork: a run.
- Whether ⌃A / ⌃E and Page Up/Down really do nothing: a run.
- Rows 6 and 11: a widget test that swaps two keyed editors in one frame.
- Whether a plain click on a link or tag should act or place the caret, and whether ⌘D stays "delete line": the owner.
- Whether undo should survive leaving a note and coming back: the owner.

### Outside the area

- `SystemNavigator.pop()` ends the app from `database_settings_page.dart:826, 929, 1285` and `sync_settings_page.dart:1816`; its effect on macOS was not checked.
- Any other re_editor host that takes the default toolbar path shares row 33.

### Not reached

- `vocabulary_suggestion_controller`, `list_indent_action`, `shared_note_copy`, `lib/handlers/` and `markdown_bar_service`: skimmed for couplings only.
- `markdown_inline_text.dart`, `preview_scroll_controller.dart` and the `markdown_preview` bloc: not opened.
- `scroll_zone_mixin.dart` has no user in `lib/`; `simple_markdown_preview.dart` is not used by the editor page.

Point 1 (the exit sequence and what a quit could await) cost the most; point 5 was second.

## Area 5 — Calendar page

**Area 5, the calendar page.** The data for titles and the format, day and add actions already exist. The page is built as one phone column (grid over panel, FAB, swipes), its commands are private to its State, and its sheets have no anchor. No double-click, right-click, arrow-key or hover handling was found on the grid.

All paths are relative to `frontend/anta`. Short names:
- `page` = `lib/pages/calendar_page.dart`; `page/x` = `lib/pages/calendar_page/x.dart`
- `W/` = `lib/widgets/`; `S/` = `lib/services/`
- `TC` = `PUB/table_calendar-3.3.0/lib/src` (3.3.0 is the locked version)

CONFIRMED means read in source this session; nothing was run.

| # | file:line | what is there | what §5 needs there | effort | risk | status |
|---|---|---|---|---|---|---|
| **1 Grid** | | | | | | |
| 1 | `page/table.dart:256-279`; `TC/table_calendar.dart:490-491` | `rowHeight: rowHeight`; `shouldFillViewport` not set, so the grid lays out at unbounded height | A full-height grid needs bounded height and fill mode | M | behaviour | CONFIRMED |
| 2 | `TC/widgets/calendar_core.dart:70-73,99` | `(constraints.maxHeight - actualDowHeight) / _getRowCount(...)` | When filled, the package ignores `rowHeight`. Row height then varies with the month's row count, and Week is one full-height row | M | behaviour | CONFIRMED |
| 3 | `page/table.dart:238-243` | `railHeight = _railHeightFor(rowHeight, stripHeight, railStyle)` | The rail lane is computed from the fixed row, so it is wrong in a filled grid; the real row height must reach it | S | behaviour | CONFIRMED |
| 4 | `S/day_bars_resolver.dart:165-184`; `lib/models/day_bar.dart` | `barOf(key: event.barKey, … title: event.title …)` | A bar already carries the title as `semanticLabel` (a partner's adds ", From …") and the stripe colour. Missing: the event or its id, all-day or timed, time, a missed flag (only alpha 0.35 today), a plain title | M | none | CONFIRMED |
| 5 | `page/table.dart:436-443`; `TC/table_calendar.dart:652-654` | `markerBuilder: (context, day, events)` | The cell already receives the day's filtered, sorted `CalendarEvent` list, so titles need no new query | M | none | CONFIRMED |
| 6 | `lib/bloc/calendar/calendar_bloc/day_cache.dart:14-41` | `eventsForDay`: memoized, unmodifiable, sorted by `compareWithinDay` | Safe source for 42 cells. `EventWindowIndex` (`S/event_window_index.dart:27-48`) only narrows candidates and holds nothing per day | none | none | CONFIRMED |
| 7 | `S/day_summary_resolver.dart:169-189` | `entryFor` returns title, subtitle, `stripeAccent`, `missed`, `event` | Has every field a chip needs, but also formats subtitle and description. Today it runs for the selected day only, outside the grid's output cache | M | none | CONFIRMED |
| 8 | `S/day_bars_resolver.dart:303-315` | The same list mixes event, holiday, fasting, weekend and money bars | Titles and "+N more" must count events only; today's `+N` counts annotations too | S | behaviour | CONFIRMED |
| 9 | `S/day_bars_resolver.dart:166`; `S/day_rail_resolver.dart:31-37` | `if (railActive && eventInDayRail(event)) continue;` | With the day rail on (default none), rail events leave the bars, so titles built on bars would omit them | S | behaviour | CONFIRMED |
| 10 | `page/state.dart:146-187`; `page/resolvers.dart:75-108` | Per-day output caches under one generation record | A title cache must join the generation, the clear and `_evictColdResolverOutputs`. Time format is not in the key | S | behaviour | CONFIRMED |
| **2 Cell geometry** | | | | | | |
| 11 | `W/calendar_day_cell.dart:19,47,54,343-352` | `chipSize = 34`, `Align(topCenter)` | Number is top centre; P3 wants top right. The rail, the picker's range band and the weekday header align to it | M | behaviour | CONFIRMED |
| 12 | `W/calendar_day_cell.dart:186-189` | `rowHeightFor` = 40 + strip + 6, minimum 52 | The default row (3 bars) is 62 pt, with no room for four titles. The skill makes this the one row formula, shared with the preview | M | behaviour | CONFIRMED |
| 13 | `W/calendar_day_cell.dart:292-337` | Selected = filled circle; today = `todayStyle` (default tonal); both = core plus ring | P3 wants today filled and the selected day as a tinted, ringed cell. Today's look is a stored user setting | M | behaviour | CONFIRMED |
| 14 | `W/calendar_day_cell.dart:363-453` | Wash, edge stripe and outline inside a 1.5 margin, radius 10 | Carries over; ring and titles must stack with it. The strong fasting style recolours the number (:246) | S | behaviour | CONFIRMED |
| 15 | `S/day_bars_resolver.dart:49-66`; `S/day_summary_resolver.dart:70-77` | The grid's holiday bar is labelled "Public holiday"; the name comes from `PublicHolidays.labelOf` | A holiday line needs the name lookup in the cell | S | none | CONFIRMED |
| 16 | `TC/table_calendar.dart:587-591,634-654` | `LayoutBuilder` per cell; its constraints are not passed to the builders | No app cell code reads its width. "Titles or bars" can be decided once per grid (width ÷ 7, less week numbers) or in a new `LayoutBuilder` per cell | S | none | CONFIRMED |
| 17 | `W/calendar_day_bars.dart:98-104,121-124`; `page/table.dart:470-476` | `maxBars` slots, "+N" takes the last, aligned bottom | Titles need their own cap (4) and an area under the number; `maxDayBars` is a user setting | M | behaviour | CONFIRMED |
| 18 | `TC/widgets/cell_content.dart:170-174`; `W/calendar_day_bars.dart:179-189` | Cell builder output is `excludeSemantics: true`; the marker strip is one merged label | Clickable titles inside the cell builder would be invisible to VoiceOver; the marker layer is a sibling and is not excluded | S | behaviour | CONFIRMED |
| **3 The split** | | | | | | |
| 19 | `page:489-645` | `Column`: chips, `AnimatedSize` → `KeyboardCoupledSize` → grid, `Divider`, `Expanded` panel | Needs a second arrangement (grid beside a 320 column). There is no drag handle; the split is grid height plus the rest | M | behaviour | CONFIRMED |
| 20 | `W/keyboard_coupled_size.dart:16-18,298-304` | "never given a bounded height"; the child gets width constraints only | Cannot wrap a full-height grid; the wide layout must bypass it | S | behaviour | CONFIRMED |
| 21 | `page:198-203,567-570`; `page/table.dart:514` | Keyboard inset turns the grid to Week and locks the format | No-op without a soft keyboard, so the grid never collapses while the agenda search is focused | none | none | CONFIRMED |
| 22 | `page:526-531,612-618`; `W/calendar_bottom_panel.dart:729-738` | `_panelExpanded` replaces the grid with an empty box; the button is always drawn | In a column this toggle would blank the grid. P4 needs show/hide of the panel instead; the state is transient by design | S | behaviour | CONFIRMED |
| 23 | `W/calendar_bottom_panel.dart:131-174` | Mode, agenda anchor and restore flags live in State | Crossing 700 pt, or hiding the column, disposes this State unless it is kept: the anchor returns to today. A pending query is flushed (:220) | S | behaviour | PLAUSIBLE |
| 24 | `W/calendar_bottom_panel.dart:371-388` | `pageGround`, `SafeArea(top: false)`, fills its parent | Works in a column as it is; it has no height assumption of its own | none | none | CONFIRMED |
| 25 | `W/calendar_bottom_panel.dart:645-668` | Segment labels measured against the row width; icons when too narrow | Falls back safely at 320 (narrower than the 360 phone); which languages keep labels there is unmeasured | S | none | PLAUSIBLE |
| 26 | `W/day_summary_panel.dart:206-208`; `W/day_timeline_view.dart:233`; `W/upcoming_agenda_view.dart:1342` | `16 + AppSpacing.fabClearance` (88) | Three modes keep an 88 pt empty tail once the FAB is gone | S | behaviour | CONFIRMED |
| **4 Selection and gestures** | | | | | | |
| 27 | `TC/table_calendar.dart:566-572`; `page/table.dart:497-508` | Package `GestureDetector(onTap, onLongPress)`; the app gets the day only | No hook for double-click, right-click or a click on one title; those must be added inside the builders' output | M | behaviour | CONFIRMED |
| 28 | same | A tap selects at once | A double-tap recognizer under the cell would delay the single click by the double-tap wait | S | behaviour | PLAUSIBLE |
| 29 | `TC/table_calendar_base.dart:196-198`, `TC/table_calendar.dart:338-355`; `simple_gesture_detector` 0.2.1 | Vertical swipe steps Month / 2 weeks / Week; no device filter | A mouse drag or a two-finger trackpad scroll over the grid would change the format; `availableGestures` is not set | S | behaviour | PLAUSIBLE (source read, not run) |
| 30 | `TC/widgets/calendar_core.dart:60-62`; `SDK/packages/flutter/lib/src/widgets/scroll_configuration.dart:29-37` | `PageView`; drag devices exclude the mouse; no `ScrollBehavior` override in `lib/` | Mouse drag does not page. Trackpad swipe does. A plain vertical wheel does nothing | S | behaviour | CONFIRMED |
| 31 | `page/table.dart:256-524` | No `Focus`, `Shortcuts` or key handler in the page | Arrows, Enter and a visible focus are new. `SelectCalendarDay` with `focusedDay: day` already turns the page (the pickers use it) | M | behaviour | CONFIRMED |
| 32 | `TC/table_calendar.dart:418-434` | A click on an outside day clamps focus to the shown month | The month does not turn; arrow keys that dispatch directly would, so the two paths differ | S | behaviour | CONFIRMED |
| 33 | `page:582-583`; `W/calendar_add_fab.dart:283-286` | Long press opens the template quick add | Works with a held mouse button but is undiscoverable; needs the right-click or menu equivalent | S | behaviour | CONFIRMED |
| **5 Bar, menus, commands** | | | | | | |
| 34 | `page:307-327`; `W/calendar_header_menus.dart:210-225` | Formats inside the title menu; `ChangeCalendarFormat(format:)` | The switch can dispatch the same event on the app-wide bloc. The format is not persisted. The menu's page rows duplicate the sidebar | S | none | CONFIRMED |
| 35 | `page:355-378` saved filters, `:379-425` filter and badge; handlers `page/settings_and_filters.dart:212,189` | `_openPresetSheet`, `_openFilterSheet` | Reusable from a toolbar inside the page | S | none | CONFIRMED |
| 36 | `page:430-445` | Alerts :431, Categories :432, Export :433-442, Guide :443, Settings :444 → `page/actions.dart:196`. List options is not passed here; it is the Overview's | The More menu as it is; menu-bar rows need the same five. Export needs the page's `_export` controller | S | none | CONFIRMED |
| 37 | `page/table.dart:139-157` Today, `:116-137` Go to Date | `_goToToday`, `_openMonthYearPicker`: private, on a widget rebuilt with the grid | Menu commands cannot reach them. They also report to `linkedDate`, which a bare dispatch would skip | M | behaviour | CONFIRMED |
| 38 | `TC/table_calendar.dart:445-457`; `page/table.dart:256-521` | ‹ › call the package's private `PageController`; `onCalendarCreated` unused | Previous/Next have no app handler; needs the controller, or a `ChangeFocusedDay` per format | S | behaviour | CONFIRMED |
| 39 | `TC/widgets/custom_icon_button.dart:28-35`; `page/table.dart:280-302,355-435` | On macOS the arrows are `CupertinoButton`s; no tooltip or id; title, Today and month net share one builder | Arrows differ from the app's buttons on the Mac; an own header means `headerVisible: false` | M | behaviour | CONFIRMED |
| 40 | `W/calendar_header_menus.dart:116-128,431` | Two platform switches (route name, Android hint); `_dropFocus` as a menu opens | macOS branch is right. `_dropFocus` clears keyboard focus, so grid focus is lost after a menu | S | behaviour | CONFIRMED |
| 41 | `W/calendar_filter_chips.dart:37,48-66` | 48 pt horizontal `ListView` above the grid | Overflowing chips cannot be mouse-dragged. Same pattern: `W/upcoming_agenda_view.dart:1244`, `W/day_timeline_view.dart:202` | S | behaviour | CONFIRMED |
| **6 FAB** | | | | | | |
| 42 | `page:651-676`; handlers `:670` → `lib/controllers/event_sheets_flow.dart:602`, `:671` → `page/actions.dart:20-64` | `openEditor(context, day:)`; `_quickAddFromTemplate(context, day)` | Both take context and day, so a toolbar button can call them. Keep the null-day disable (:666). The label is `AgendaListView.shortDayLabel` (`W/calendar_add_fab.dart:310`). The template choice is a bottom sheet (blank, quick alarm, templates), not a menu. Collapse and trace plumbing (`page:465-475`) has no use without the FAB | M | behaviour | CONFIRMED |
| **7 Row to sheet** | | | | | | |
| 43 | `page:621-622` detail, `:619-620` → `page/actions.dart:140-150` editor, `page/notices.dart:210` detail from an alert; rows `W/day_summary_panel.dart:351`, `W/day_timeline_view.dart:286,380`, `W/agenda_list_view.dart:1064` | `ValueChanged<CalendarEvent>` / `(eventId, day)` | The context that arrives is the panel builder's; the row's context and rect are lost at the callback. A popover needs them carried through 3 widgets, the panel and `EventSheetsFlow`. The alert path has no row. Agenda row taps select the day (`:1054`), not the event | M | behaviour | CONFIRMED |
| 44 | `lib/utils/sheet_guard.dart` (`run`); `lib/controllers/event_sheets_flow.dart:163`; `W/event_detail_sheet.dart:183-215` | `if (_open) return null;` around a `showModalBottomSheet` | One slot per page: with a non-modal popover open, a click on another event or Add is silently dropped. Detail → Edit → detail is a loop inside that slot | M | behaviour | CONFIRMED |
| **8 Return and view switch** | | | | | | |
| 45 | `page:219-223,247-266`; `page/actions.dart:196-208`; `S/app_navigator.dart:1069-1104,1121-1147,749-784` | `didPopNext`: settings, filters' links and partner re-read, stale reload, linked-date arrival; views switch by route surgery | Kept-alive sidebar pages, or Settings in its own window, fire no `didPopNext`: appearance, palette and links go stale, the linked date is not adopted, `_routeCovered` stays false (`page/linked_date.dart:133`) and the refresh after Settings does not wait for it. A recreated page re-reads all of it but loses row 23's state. Alert taps look for the calendar among live routes (:755-777) | L | behaviour | CONFIRMED (code) / PLAUSIBLE (effect) |

**Already usable:** selection, focus, format and filters live in the app-wide `CalendarBloc`, so they survive any page rebuild.

**Width arithmetic (derived, not measured):** at 1280 the grid is about 720 wide, or 103 per cell. At 700 with the day column shown and no sidebar it is 380, or 54 per cell, close to a 360 phone's 51.

### Shared files
- The three ARBs: "+N more" for a cell, day-column toggle, Previous/Next, menu titles. The existing `categoriesMore` is worded for categories.
- `lib/constants/semantics_ids.dart` (new ids only) and the metric classes.
- `lib/services/app_navigator.dart`, `lib/controllers/event_sheets_flow.dart`, `lib/utils/sheet_guard.dart`: also used by the Overview, Report or Checks pages.
- `lib/widgets/agenda_list_view.dart`: the agenda's rows.
- `calendar_day_cell.dart` / `calendar_day_bars.dart`: also used by the date picker, `agenda_month_grid.dart`, the appearance preview and the guide grid.
- `PanelModeBar`, `DaySummaryPanel`, `CalendarAddFab`: also used by the guide.
- No need seen for `injection.dart`, a generated file or a platform folder. `pubspec.yaml` only if `table_calendar` is forked or replaced.

### Unknowns
- Row 29: whether a trackpad scroll really flips the format. Needs a run on the Mac.
- Frame cost of up to 168 title texts plus a neighbour page while swiping. Needs a profile run.
- Rows 23 and 45: depend on whether the shell keeps pages alive or rebuilds them.
- For the owner: does `todayStyle` still apply on the Mac when P3 says a filled circle? Does the day rail stay beside titles? Do `maxDayBars` and the dots style matter in title mode? Should Week and 2 weeks stretch to full height?
- §5.4 anchors the popover "beside" the event: a title in the grid, a row in the day column, or both?

### Outside the area
- Event detail, editor, template and filter sheets are modal bottom sheets.
- `lib/pages/calendar_guide_practice_page.dart` copies this page's FAB and panel; guide copy describes phone gestures.
- The Overview, Report and Checks pages share the title menu.

### Not reached
- `cell_tint_resolver.dart`, `day_rail_resolver.dart` and `calendar_day_rail.dart`: grepped, not read through.
- `event_avatar.dart`, `event_alert_badge.dart`, `calendar_page_labels.dart`, `day_timeline_layout.dart`: grepped for gestures only.
- `agenda_search_text.dart` and `upcoming_agenda_view.dart` before line 1040 (beyond a grep): not opened.
- Tests that pin today's layout: not surveyed.

Costliest point: 1 (the grid), because the fill, row-height and gesture answers sit in the package source.

## Area 6 — Calendar sheets

**Area 6, the calendar's sheets.** All 18 sheets already sit on a Navigator route and Esc already reaches their guard, but every one builds its own bottom-sheet route, almost no opener has a row's rect for a popover, and ⌘↩, Tab in a description, mouse paging and mouse-dragging the wheels do nothing or the wrong thing on macOS.

Shorthand: `W/` = `lib/widgets/`, `E/` = `lib/widgets/event_editor_sheet/`, `F` = `lib/controllers/event_sheets_flow.dart`, `P/` = `lib/pages/`.
- **SUB** = content-tall: `isScrollControlled`, `useSafeArea`, `pageGround`, top radius, `maxHeight` 0.92 × window, route drag on.
- **FILL** = the same route with a fixed 0.92 box.
- **FORM** = transparent route, `enableDrag: false`, no `useSafeArea`, fixed 0.92 box, `FormSheetFrame`.

Heights are my sums from `FormMetrics` at phone sizes, so PLAUSIBLE. No code was run: CONFIRMED means read in source.

Two corrections to the brief:
- The Filter sheet is not live-apply. It holds a draft and pops it on Apply (`W/calendar_filter_sheet.dart:890`).
- The two size reads in `time_pad_sheet.dart` (87, 256) are of height, not width. `calendar_filter_sheet.dart` reads window height once (146) and width through a `LayoutBuilder` (531).

### Table

**A. One row per sheet**

| file:line | what is there | what §5 needs there | effort | risk | status |
| --- | --- | --- | --- | --- | --- |
| `W/event_editor_sheet.dart:312` | FORM, guarded, typed text → `EventEditorResult`. Callers `F:707`, `P/calendar_guide_practice_page.dart:494,620`, `W/calendar_guide_try_events.dart:185,285`. Opens date, time, repeat, look, description, category, alert, template editor, note dialog | Panel; height from the panel, not 0.92 | M | behaviour | CONFIRMED |
| `W/event_description_sheet.dart:117` | FORM, guarded, typed text → `String`. Callers `F:535`, `E/description_views.dart:399`, `W/event_template_editor_sheet.dart:517`, `W/fasting_style_sheet.dart:164`, practice `:682`, `try_events:366` | Panel, often over another panel. Its editor is an `Expanded`, so it needs a bounded height | S | behaviour | CONFIRMED |
| `W/calendar_link_sheet.dart:87` | FORM, guarded, no typed text → `CalendarLinkSheetResult`. Caller `P/calendar_linked_views_page.dart:90` | Panel; body is an `Expanded` | S | none | CONFIRMED |
| `W/event_detail_sheet.dart:200` | SUB, read-only, unguarded → `EventDetailAction`. Callers `F:337`, practice `:552`, `try_events:259`. ≈300–700 tall | Popover beside the event | M | behaviour | CONFIRMED |
| `W/shared_event_sheet.dart:165` | SUB, unguarded → `SharedEventExit`. Callers `F:194`, `W/guide_sync_try_event.dart:260`. Opens the alert sheet | Popover; closes itself (section B) | M | behaviour | CONFIRMED |
| `W/event_look_sheet.dart:68` | SUB, draft → `EventLookDraft`. Callers `E/pickers.dart:346`, template editor `:497`. Opens `IconPickerSheet`. ≈300 | Popover, with a filler opened from it | S | none | CONFIRMED |
| `W/event_repeat_sheet.dart:120` | SUB, draft → `EventRepeatDraft`. Callers `E/pickers.dart:281`, template editor `:574`, `W/calendar_guide_try_kinds.dart:323`. Opens the date picker. ≈750 | A panel when it does not fit: 0.92 of 800 is 736 | S | none | CONFIRMED |
| `W/calendar_filter_sheet.dart:129` | SUB, draft → `CalendarGridFilters`. Callers `P/calendar_page/settings_and_filters.dart:198`, `P/calendar_overview_page/controls.dart:340`, practice `:462`, `W/calendar_guide_try_finding.dart:159`. Opens saved filters, check list, category picker, name dialog. Over 800 | Popover from Filter; clamps and scrolls at 800 | S | none | CONFIRMED |
| `W/filter_check_list_sheet.dart:57` | SUB, draft → `Set<String>`. Callers `W/calendar_filter_sheet.dart:753,776`, `W/agenda_filters_sheet.dart:267`. ≈340–440 | Popover over a popover | S | none | CONFIRMED |
| `W/filter_preset_sheet.dart:74` | SUB, writes at once, a pick pops → `CalendarGridFilters`. Callers `settings_and_filters.dart:221`, `W/calendar_filter_sheet.dart:440`. Opens a row menu, name dialog, delete confirm. Grows with the list | Popover from Saved filters; resizes on each save and delete | S | none | CONFIRMED |
| `W/calendar_date_picker_sheet.dart:292` | FILL, draft (single answers on the tap) → `Set<DateTime>` or `DateRange`. Callers `F:640`; `E/pickers.dart:18,61,103,130,148`; `W/event_repeat_sheet.dart:207`; `W/fasting_schedule_sheet.dart:134`; `W/agenda_filters_sheet.dart:292`; `W/chart_timeframe_sheet.dart:124`; `W/calendar_check_editor_sheet.dart:680,777`; `P/calendar_report_page.dart:442`; `controls.dart:74`; guides `try_kinds:338,352`, `try_events:324`, practice `:602`. Opens month and year | Popover; body is an `Expanded` with no natural height, so an explicit one is needed | M | none | CONFIRMED |
| `W/month_year_picker_sheet.dart:52` | SUB, typed text optional → `DateTime`. Callers `P/calendar_page/table.dart:121`, date picker `:505`, `W/agenda_day_list_sheet.dart:437`. ≈430 | Popover from the month title | S | none | CONFIRMED |
| `W/time_pad_sheet.dart:73` | SUB, closes itself when complete → `int`. Callers `E/pickers.dart:198,226`; template editor `:536,554`; `W/alert_editor_sheet.dart:425`; `W/quick_alarm_sheet.dart:156`; `W/digest_editor_sheet.dart:438`; `W/calendar_check_notice_sheet.dart:211`. ≈450 | Popover from the time row | S | none | CONFIRMED |
| `W/fasting_schedule_sheet.dart:52`, `W/fasting_style_sheet.dart:59` | SUB, live-apply → `void`. Callers `P/fasting_settings_page.dart:214,197`, `W/calendar_guide_try_fasting.dart:195,178`. Open the date picker; icon picker, title dialog, description sheet | Popover or panel over the Settings pane | S | none | CONFIRMED |
| `W/removed_holidays_sheet.dart:36` | SUB, live-apply → `void`. Caller `P/calendar_settings_page.dart:314` | Popover over the Settings pane | S | none | CONFIRMED |
| `W/shared_categories_sheet.dart:99` | FILL, live-apply → `void`. Caller `P/sharing_page.dart:697`. Opens the next sheet | Bounded height (`Expanded`) | S | none | CONFIRMED |
| `W/shared_category_sheet.dart:84` | SUB, live-apply → `void`. Callers `W/shared_categories_sheet.dart:237`, `P/calendar_categories_page/mutations.dart:258`. Opens the alert sheet | Popover; closes itself (section B) | S | none | CONFIRMED |

**B. The route and the anchor**

| file:line | what is there | what §5 needs there | effort | risk | status |
| --- | --- | --- | --- | --- | --- |
| The 18 lines above | `showModalBottomSheet` with the flags written out each time; no width given, so Material's 640 cap applies (`PUB/material_ui-1.12.0/lib/src/bottom_sheet.dart:229`) | One presenter, 480 wide on the Mac, the same route on the phone | L | behaviour | CONFIRMED |
| The same 18 | no `useRootNavigator` anywhere in `lib/` | If a column gets its own Navigator, a sheet dims only that column | S | behaviour | CONFIRMED |
| Every sheet: 53 `Navigator.of` uses, e.g. `W/event_detail_sheet.dart:543` | `Navigator.of(context).pop(action)` | A popover must be a Navigator route, not an overlay entry | none if a route | behaviour | CONFIRMED |
| `W/shared_event_sheet.dart:351`, `W/shared_category_sheet.dart` `_close` | `navigator.popUntil((above) => above == route)` | They close from data, under other sheets: the popover and all above it must share one Navigator | none if a route | behaviour | CONFIRMED |
| `E/pickers.dart:18,61,103,130,148,198,226,281,346`; `E/alerts_and_links.dart` 3 sheet calls; `W/calendar_filter_sheet.dart:440,712,753,776`; `W/event_repeat_sheet.dart:207`; `W/event_look_sheet.dart:113`; `W/fasting_schedule_sheet.dart:134`; `W/fasting_style_sheet.dart:128,164` | `show(context, …)` with the State's context; the row's `onTap` passes none | The row's rect. Only `FormMenuRow` and the saved filters' ⋮ (`W/filter_preset_sheet.dart:385`) anchor today | M | none | CONFIRMED |
| `P/calendar_page.dart:622`, `P/calendar_overview_page/row_actions.dart:52`, `P/calendar_report_page.dart:958`, `P/calendar_check_detail_page.dart:489` | `_sheets.openDetail(context, event, day)` | A page context: the tapped card's or cell's rect is not in the signature (`F:159`) | M | none | CONFIRMED |
| `P/calendar_page/notices.dart:210` | `openDetail` after a frame, from an alert tap | No anchor exists; needs a fallback | S | none | CONFIRMED |
| `P/calendar_page/table.dart:391` | `_openMonthYearPicker(context)` inside `headerTitleBuilder` | The title's own context is in reach | S | none | CONFIRMED |
| `P/calendar_page.dart:373,420` | called inside a `BlocBuilder` around each bar button | Probably the button's rect | S | none | PLAUSIBLE |
| `W/agenda_day_list_sheet.dart:790,867` | `onTitleTap: (_) => _pickDate()` | The title's context is handed over and dropped | S | none | CONFIRMED |
| `F:333–467` | the detail sheet closes, the editor or picker opens, then the detail sheet reopens | The anchor must outlive the loop; after a save the event's cell may have moved | M | behaviour | CONFIRMED |
| `lib/utils/sheet_guard.dart:20` | `if (_open) return null;` | One sheet trip at a time: a click on another event while a popover is up is dropped | S | behaviour | CONFIRMED |
| All 18 builds, e.g. `W/event_look_sheet.dart:144`, `W/event_editor_sheet.dart:565` | clearance = max of `viewInsets` and `viewPadding` bottom | Needs no change if both are 0 on macOS; phone tests pin it | none | none | PLAUSIBLE |

**C. Pointer**

| file:line | what is there | what §5 needs there | effort | risk | status |
| --- | --- | --- | --- | --- | --- |
| The 15 SUB and FILL routes | route drag on, any pointer; scrollables refuse a mouse drag (`SDK/packages/flutter/lib/src/widgets/scroll_configuration.dart:29`; no `scrollBehavior` in `lib/`) | A mouse drag on the body moves the sheet, and far enough dismisses it with its draft | S | behaviour | PLAUSIBLE |
| `W/calendar_date_picker_sheet.dart:944` | `availableGestures: AvailableGestures.horizontalSwipe` | A `PageView`: a mouse cannot swipe it; trackpad and chevrons page | S | none | CONFIRMED |
| `W/calendar_date_picker_sheet.dart:1084` | day cells are a bare `GestureDetector` (`PUB/table_calendar-3.3.0/lib/src/table_calendar.dart:567`) | No focus and no hover: a day cannot be picked from the keyboard | M | none | CONFIRMED |
| `W/month_year_picker_sheet.dart:576` | three `ListWheelScrollView`s, labels without a tap handler | A mouse drag does nothing, a click on a value does nothing, arrow keys do not step; wheel or trackpad only | S | none | CONFIRMED |
| `W/filter_preset_sheet.dart:636` and its handle | `ReorderableDelayedDragStartListener`, plus an immediate drag handle | The handle works with a mouse; the row needs a press-and-hold | none | none | CONFIRMED |
| `E/description.dart:54–75` | 320 ms after focus, `ensureVisible(alignment: 0.5)` | The wait is for a keyboard; on the Mac the form jumps after the click | S | behaviour | CONFIRMED |
| `W/time_pad_sheet.dart:256` | key height is `height * 0.068`, clamped 44–60 | Follows the window, not the popover: 54 at 800 | S | none | CONFIRMED |
| `W/event_detail_sheet.dart:355,370,494`, `W/time_pad_sheet.dart:187` | `HapticFeedback.lightImpact()` | The macOS embedder has no handler (grep: 0) | none | none | CONFIRMED |

**D. Keyboard**

| file:line | what is there | what §5 needs there | effort | risk | status |
| --- | --- | --- | --- | --- | --- |
| `W/form_sheet_frame.dart:161` → `E/saving.dart:366`, `W/event_description_sheet.dart:358`, `W/calendar_link_sheet.dart:268` | Esc → `DismissIntent` → `maybePop` → `PopScope` → `_leave()` (`SDK/…/widgets/app.dart:1354`, `routes.dart:975`) | Esc is ✕ already, guard included; needs a dismissible route | none | none | CONFIRMED in source |
| `packages/re_editor/lib/src/_code_shortcuts.dart:345` | Esc is the editor's own while text is selected | First Esc in a description clears the selection, the second leaves | none | behaviour | CONFIRMED |
| Save: `E/saving.dart:68`, `W/event_description_sheet.dart:342`, `W/calendar_link_sheet.dart:283` | reached only by the header button | A ⌘↩ handler that respects `_canSave`, `_withinLimit`, `_settled` | S | none | CONFIRMED |
| `packages/re_editor/lib/src/code_shortcuts.dart:418` | `SingleActivator(LogicalKeyboardKey.enter, meta: true)` = new line | ⌘↩ inside a description adds a line; Save must win there | S | behaviour | CONFIRMED |
| `W/modern_editor_wrapper.dart:930`, re_editor `code_shortcuts.dart:411` | Tab and ⇧Tab indent and outdent | Tab enters the editor's Description and cannot leave: When, Alerts and Details are out of Tab's reach | S | behaviour | CONFIRMED |
| `W/form_rows/title_rows.dart:122–126` | `maxLines: null`, action `done`, no `onSubmitted` from `E/rows.dart:20` | Enter in the title only drops focus; it neither saves nor moves on | S | none | CONFIRMED |
| `E/rules.dart:8` and its 14 `_blur()` calls; `W/fasting_style_sheet.dart:124` | `primaryFocus?.unfocus()` before every picker | It clears the scope's focus history (`SDK/…/focus_manager.dart:932`), so after a picker Tab starts again at ✕ | S | behaviour | PLAUSIBLE |
| `W/time_pad_sheet.dart:200–226` | digits, A, P, `:`, `.`, Backspace, Enter; no modifier check | ⌘A, ⌘P and ⌘1 are taken as time entry; Enter on a Tab-focused key finishes instead of pressing it. ⌘↩ already finishes | S | behaviour | CONFIRMED |
| Done / Apply in look, repeat, filter, check list, dates, month and year | no key; typed entry submits on Enter (`W/month_year_picker_sheet.dart:618`) | Whether ⌘↩ is also Done on a popover is not in §5.2 | S | none | CONFIRMED |

**E. The detail sheet, the bars and a quit**

| file:line | what is there | what §5 needs there | effort | risk | status |
| --- | --- | --- | --- | --- | --- |
| `W/event_detail_sheet.dart:850–915` | `MainAxisSize.min`, `Flexible` scroll, no width assumption; the height moves with the event's groups | Fits 480 or less. Actions: Edit, edit description, dates, note, skip (all close it); presence, cancel, tasks (write in place) | S | none | CONFIRMED |
| `E/description_views.dart:326`, `W/event_description_sheet.dart:395` | the markdown bar as a footer under the scroll view | §5.1 puts the bar above the text; the record does not say whether that covers sheets | S | behaviour | CONFIRMED |
| `W/event_editor_sheet.dart:585` | ← instead of ✕ when opened from the details (`showBack`) | The panel shows ←, and leaving reopens the popover | S | none | CONFIRMED |
| Quit, guarded: `E/saving.dart:355`, `W/event_description_sheet.dart:347`, `W/calendar_link_sheet.dart:194` | `_isDirty`, asked only through a pop | ⌘Q loses the event form (title, both description scopes, alerts, dates), the description text, the link draft. A description over an editor is two drafts | M | data | CONFIRMED |
| Quit, unguarded: `W/event_detail_sheet.dart:76,507` | task ticks written after 600 ms or in `dispose` | A tick made just before the quit may be lost | S | data | PLAUSIBLE |
| Quit, unguarded drafts | look, repeat, filter, check list, dates, month and year, time | Lost without asking, as on the phone today | none | none | CONFIRMED |

### Shared files

- `lib/widgets/form_sheet_frame.dart` and `form_rows/` (header, handle, row `onTap` signature) — area 2.
- `lib/constants/form_metrics.dart` (`sheetHeightFactor`, panel width).
- `lib/controllers/event_sheets_flow.dart`, `lib/utils/sheet_guard.dart`.
- `lib/widgets/modern_editor_wrapper.dart` and `packages/re_editor/` (Tab, ⌘↩).
- `lib/widgets/share_notice_listener.dart`, if the Mac route is not a `ModalBottomSheetRoute`.
- `test/widgets/sheet_bottom_clearance_test.dart`.
- No need found for `pubspec.yaml`, `injection.dart` or a platform folder. ARBs only if a menu command is added.

### Unknowns

- Whether a mouse drag really dismisses a sub-sheet, and whether one notch of a mouse wheel moves the month wheels or snaps back: a run on macOS.
- Where Tab lands after a picker closes, and the real Tab order of the editor's header and rows: a run.
- Real heights at the Mac's row sizes: a render.
- For the owner: does ⌘↩ mean Done on a popover; does the markdown bar move above the text inside a sheet; does a click on another event replace an open popover?

### Outside the area

- `W/share_notice_listener.dart:457`: a notice shows only over a `ModalBottomSheetRoute`; under another popover route it waits.
- Area 2: `FormSheetFrame`'s drag takes a mouse, so dragging a panel's header would slide it down.
- Areas 7, 8, 9: the alert, category, template, icon and agenda-filter sheets opened from here have their own routes.
- `E/rows.dart:383`: the editor pushes the sync settings page over the form; on the Mac, Settings is another window.

### Not reached

- `W/event_share_row.dart`, `W/event_category_suggestion_row.dart`, `W/event_read_rows.dart`, `W/event_alert_rows.dart`: searched for gestures, sizes and tap targets only; none assumes a bottom sheet.
- `lib/controllers/partner_look_reader.dart`: searched only; no sheet, size, focus or platform use.
- `W/shared_category_sheet.dart`, the second half of `W/calendar_link_sheet.dart`, and the date picker's year and list views: searched, not read in full.

Cost the most: point 1, the callers and what each has in reach as an anchor.

## Area 7 — Overview, Report, Checks, Linked views

**Area 7: Overview, Report, Checks, Linked views.** All four pages fold and stretch without a width limit, and every action has a clickable control. They still assume one navigator, where a pushed page covers its list and a pop triggers the re-read. They have no key bindings, no right-click and no chart hover.

Paths are relative to `frontend/anta`: `P/` = `lib/pages/`, `W/` = `lib/widgets/`, `NAV` = `lib/services/app_navigator.dart`. C = CONFIRMED (the code was read this session), PL = PLAUSIBLE. Nothing was run.

### Table

| # | file:line | What is there | What §5 needs there | Effort | Risk | |
|---|---|---|---|---|---|---|
| | **1. Pages as sidebar rows** | | | | | |
| 1 | `P/calendar_overview_page.dart:282`, `P/calendar_report_page.dart:694`, `P/calendar_checks_page.dart:611` | `title: CalendarViewMenu(page: …, onPageSelected: …)` | The sidebar replaces the page switch. The menu's Linked views row (`toCalendarLinkedViews`, :297 / :697 / :614) needs another home. | M | behaviour | C |
| 2 | `NAV:1123`, `:1069-1104` | `switchCalendarView` walks `_livePageRoutes(navigator)`, then collapses or pushes | A sidebar selection has no route stack. The Report's `look:` from the Overview (`P/calendar_overview_page.dart:289`) applies only to a push. | L | behaviour | C |
| 3 | `P/calendar_overview_page.dart:315-326` | Views, Filter, ⋮ | Toolbar and menu commands. Handlers: `_openViews` `controls.dart:547`, `_openFilter` `:328`, List options `:257`, export and settings `loading.dart:212`, `:205` (all under `P/calendar_overview_page/`). Alerts, Categories and Guide are inline at :320-323. | M | none | C |
| 4 | `P/calendar_report_page.dart:712-745` | Categories filter, ⋮ | Same. `_pickCategories` :322, export :298, settings :288, Alerts / Categories / Guide :740-743. | S | none | C |
| 5 | `P/calendar_checks_page.dart:625-652` | `+`, ⋮ | Same. `_openEditor` :508, export :442, settings :433, the rest :647-650. `+` is this window's one candidate for a filled button. | S | none | C |
| 6 | `W/calendar_header_menus.dart:347-408` | Shared ⋮: List options, Alerts, Categories, Export, Guide, Settings | Alerts and Categories are drawer rows already, the Guide moves to Help and Settings to ⌘,. Only List options and Export belong to the page. | S | behaviour | C |
| 7 | `NAV:927`, `P/calendar_report_page.dart:843` | `toCalendarReportDetail` pushes `BlocProvider.value(value: bloc, …)` | Report → detail as columns. The detail needs the Report's bloc, so that bloc must sit above both columns. The page is unstamped and never restored. | M | behaviour | C |
| 8 | `P/calendar_report_detail_page.dart:127`, `:146` | A detail pushes another detail (a part, or a goal's Over time) | A third level: the detail column needs its own back or a replace rule. | M | behaviour | C |
| 9 | `NAV:1041`, `P/calendar_checks_page.dart:287` | `toCalendarCheck(context, bloc:, id:)` | Checks → check as columns, with the list's bloc above both. The list row has no selected state. | M | behaviour | C |
| 10 | `P/calendar_checks_page.dart:288` | `if (CalendarCheckListRow.editsOnOpen(summary))` opens the editor, not the page | With two columns, a click on such a row fills no detail. | S | behaviour | C |
| 11 | `P/calendar_check_detail_page.dart:222-231` | `navigator.pop()` / `removeRoute(route)` when the check is deleted or duplicated | In a column there is no route of its own to pop. It needs "clear the selection". Called at :261 and :517. | S | behaviour | C |
| 12 | `W/unified_app_bars.dart` `_impliedBack`; used at `P/calendar_check_detail_page.dart:539`, `P/calendar_report_detail_page.dart`, `P/calendar_linked_views_page.dart` | A back arrow whenever the route implies dismissal | A detail column's toolbar has none. Edit and ⋮ (Pause, Duplicate, Delete, :340-383) become toolbar and menu commands. | S | none | C |
| | **2. Wide window** | | | | | |
| 13 | All pages | No page or body in the area has a max width; the only limits are menu widths and sheet heights | Rows, captions and cards run the full column (about 1,040 pt at 1280). | M | none | C |
| 14 | `lib/constants/overview_list_metrics.dart:38-39`, `W/year_month_tile.dart:25` | `yearTileMaxWidth = 132`, height 116, `columnsFor` = ceil(w / 140) | Computed: 3 columns at 360, 8 at about 1,010, so twelve months fall 8 + 4. No rule prefers 3, 4, 6 or 12. | S | none | C |
| 15 | `W/month_dot_matrix.dart:15-21`, `:155` | 8-unit squares, `fit: BoxFit.scaleDown` | The matrix never grows: a wider tile gets blank space, not larger dots. | S | none | C |
| 16 | `W/agenda_month_grid.dart:97`, `:108` | `TableCalendar`, fixed `rowHeight`, cells stretch | At 1,000 pt a cell is about 140 wide at the phone's height, with bars only. P3's titled cells do not exist here. | M | none | C |
| 17 | `P/calendar_overview_page/body.dart:328-407` | Month mode is one scroll: nav, totals, grid, day rows | A natural grid and day-column pair, stacked today. | M | behaviour | C |
| 18 | `lib/constants/report_metrics.dart:9`, `W/report_totals_card.dart:188` | `tileColumns = 2`; the row builder hardcodes `cells[0]`, `cells[1]` | Two very wide tiles. More columns means changing the builder. | S | none | C |
| 19 | `lib/constants/report_metrics.dart:120`, `:107`; `W/report_trend_chart.dart:144` | Plot height fixed at 80, columns capped at 24 | At 1,000 pt: a flat strip with thin, far-apart columns. | S | none | C |
| 20 | `W/report_when_chart.dart:209-211` | `rowPitch = line.clamp(pitch, 2 * pitch)` | The 7 × 24 heatmap grows with width: about 40 pt a cell and 280 pt tall at 1,000 (computed). | S | none | C |
| 21 | `W/calendar_check_strip.dart:219`, `W/calendar_check_year_strip.dart:583`, `W/report_year_cards.dart:682` | Pitch = width / slots, 16 pt high | Marks become long bars. `wearsHeavyRing` (`W/calendar_check_strip.dart:235`) flips by width. | S | none | C |
| 22 | `W/report_body.dart:567`, `:655` | `_compareSideBySideWidth = 600` | The area's one wide-layout rule. It reads the body's own width, so it already works per column. | none | none | C |
| 23 | `P/calendar_overview_page/list_scroll.dart:199-212` | A width change marks the row extents stale, re-probes and re-anchors | A live window resize does this on every width step. On phones the width rarely changes. | M | behaviour | C (code), PL (cost) |
| 24 | `W/report_analytics_cards.dart:149`, `:817`; `W/report_year_cards.dart:125`, `:452`; `W/calendar_check_detail_body.dart:196`; `P/calendar_checks_page.dart:693` | Caption lines measured with `TextPainter`, memoised by width | Same: every resize frame misses the memo. | M | behaviour | C (code), PL (cost) |
| | **3. Sheets** | | | | | |
| 25 | All 11 sheets below | `showModalBottomSheet`, `isScrollControlled: true`, `showDragHandle: false`; no `constraints`, no app sheet theme | One presenter. On a wide window they are bottom sheets capped at 640 (`PUB/material_ui-1.12.0/lib/src/generated/bottom_sheet_defaults_m3.g.dart:43`), not §5.2's 480 panel. They open on the nearest navigator, so a navigator per column would trap them in that column. | L | behaviour | C |
| 26 | `W/calendar_check_editor_sheet.dart:117` | 0.92 height, `enableDrag: false`, **guarded** by `FormSheetFrame` (:1378), Save | Panel. Caller: `lib/controllers/check_editor_flow.dart:89`. Opens rule :464, notice :521, length :624 and :709, date picker, dialogs. | M | data | C |
| 27 | `W/calendar_check_rule_sheet.dart:79` | Content-tall, unguarded, typed fields | Caller: editor :464. Opens the category picker :335 and the number sheet :351, so sheets stack three deep. | M | behaviour | C |
| 28 | `W/calendar_check_number_sheet.dart:74` | Content-tall, unguarded; a `PopScope` at :542 | Caller: rule sheet :351. Text fields, Done. | S | behaviour | C |
| 29 | `W/calendar_check_length_sheet.dart:99`, `W/calendar_check_notice_sheet.dart:102` | Content-tall, unguarded | Caller: editor. Notice opens the time pad (:211). | S | none | C |
| 30 | `W/calendar_check_period_sheet.dart:98` | 0.92, unguarded, read-only plus "leave out" | Popover or panel. Caller: `P/calendar_check_detail_page.dart:425`. Opens an event's sheet over itself; removes its own route (:259-271). | M | behaviour | C |
| 31 | `W/report_more_categories_sheet.dart:130` | 0.92, unguarded, pops a result | Caller: `P/calendar_report_page.dart:874`, under `SheetGuard`. The page then opens a detail, a list or an event. | S | none | C |
| 32 | `W/overview_options_sheet.dart:51` | Content-tall, unguarded, applies live | Popover. Caller: `controls.dart:261`. | S | none | C |
| 33 | `W/overview_view_sheet.dart:67` | Content-tall, unguarded, reorderable | Popover. Caller: `controls.dart:559`. Opens a name dialog :297, a confirm :341 and a row menu :368. | S | none | C |
| 34 | `W/agenda_day_list_sheet.dart:131` | 0.92, unguarded, List / Month / Year inside, pops a day or an edit | Caller: `W/upcoming_agenda_view.dart:987` (area 5). Its back step is internal (:651). | M | behaviour | C |
| 35 | `W/agenda_filters_sheet.dart:94` | Content-tall, unguarded, returns filters | Caller: `W/upcoming_agenda_view.dart:1032` (area 5). Opens the category, priority and date pickers. | S | none | C |
| 36 | `W/calendar_check_sheet_parts.dart:66-108`; `viewInsetsOf` in every page and sheet | Keyboard reveal, inset padding, chip folding (`P/calendar_overview_page.dart:362-366`) | Does nothing without a software keyboard. Harmless. | none | none | C |
| | **4. Pointer and keyboard** | | | | | |
| 37 | Whole area | No `Shortcuts`, `onKeyEvent`, `onSecondaryTap`, `MouseRegion`, `onDoubleTap`, `onScale`, `RefreshIndicator` or app-written `onLongPress` | Previous / next / Today, search, new check, the modes and the row actions all need commands and context menus. The counts in your brief are not from here, except one `PageView`. | L | behaviour | C |
| 38 | `W/agenda_year_pager.dart:51`; `W/agenda_month_grid.dart:116` (via `table_calendar` 3.3.0 `calendar_core.dart:60`) | `PageView`s with default drag devices | A mouse cannot drag them (`SDK/packages/flutter/lib/src/widgets/scroll_configuration.dart:29` omits mouse; `lib/` sets no `ScrollBehavior`). A trackpad can. Both have ◄ ► beside them. | S | none | C |
| 39 | `W/list_scrubber.dart:147-161`; used at `P/calendar_overview_page/body.dart:215`, `W/agenda_year_scroll.dart:649` | 48 pt lane, `VerticalDragGestureRecognizer` with no `supportedDevices` | **Wrong today:** the recognizer also accepts trackpad pans (`SDK/…/gestures/recognizer.dart:293`). A two-finger scroll over the right 48 pt should jump the list to a share of its length instead of scrolling. | S | behaviour | C (code), PL (effect) |
| 40 | `W/list_scrubber.dart:118-123` | Its own `Scrollbar(interactive: false)` | On macOS the framework adds another `Scrollbar` to each vertical scrollable (`PUB/material_ui-1.12.0/lib/src/app.dart:812`), so two thumbs on one list. | S | none | C (code), PL (look) |
| 41 | `P/calendar_overview_page/list_scroll.dart:188` | `if (notification.dragDetails != null)` cancels a pending landing | A mouse wheel carries no drag details, so a late landing can move the list after the user has scrolled. | S | behaviour | PL |
| 42 | `W/report_trend_chart.dart:196`, `W/report_when_chart.dart:155` | The whole chart is one `InkWell` or nothing; values are painted | No scrubbing exists to replace. Hover shows no column or cell value. | M | none | C |
| 43 | `W/overview_view_sheet.dart:560` | `ReorderableDelayedDragStartListener` plus a `FormDragHandle` | The handle serves a pointer; the long press is only a second way. | none | none | C |
| 44 | `P/calendar_overview_page.dart:367`, `chrome.dart:163` | `PopScope` ladder: close Search, Month → Year, then pop | Esc never reaches it: Flutter's Esc action needs `barrierDismissible` (`SDK/…/widgets/routes.dart:981`). As a sidebar row the page has no Back, so Month → Year needs a control (the mode chips do it today). | S | behaviour | C |
| 45 | `W/agenda_period_nav.dart:161`, `W/report_detail_cues.dart:35`, `W/calendar_check_period_sheet.dart:656` | Android-only semantics hints; `HapticFeedback` at five sites in the area | macOS takes the non-Android path. Whether haptics do anything there was not checked. | none | none | C / PL |
| | **5. Re-reads and restore** | | | | | |
| 46 | `P/calendar_overview_page.dart:263-274`, `data.dart:32` | `didPopNext` → `_resumeUncovered`: owed filter writes, all Overview settings, fasting, links, share look, parked bloc state, linked date | Needs a "became visible" signal. While `_covered`, bloc states are parked (`data.dart:153`) and list and year runs stop (`data.dart:669`, `years.dart:228`). A page kept alive offstage without the signal keeps working unseen and never re-reads settings. | L | behaviour | C |
| 47 | `P/calendar_report_page.dart:261-279`, `P/calendar_checks_page.dart:209-226` | `askAgain(revealed: true)` on pop and on resume | Same signal. It re-reads settings, saved views and the day, and adopts a linked page's date. | M | behaviour | C |
| 48 | `P/calendar_report_detail_page.dart:81-94`, `P/calendar_check_detail_page.dart:201-212` | The detail asks on resume because the covered list does not | Side by side, neither is covered: both ask on every resume. | S | none | C |
| 49 | `P/calendar_checks_page.dart:232`, `:219` | `_heldReveal`: a new copy is revealed when the list is uncovered | With the list always visible it reveals at once; the hold never applies. | S | none | C |
| 50 | Lifecycle handlers (overview :250, report :261, report detail :81, checks :209, check detail :201) | All act on `resumed` only | `resumed` does arrive on macOS. A window left focused past midnight gets no new day until refocus or a return. | S | behaviour | C (code), PL (effect) |
| 51 | `NAV:1280`, `:1311`, `:1355`, `:1403`, `:1255` | `pendingOverviewLook`, `pendingReportLook`, `servesCheckOpen` find the last live stamped route | "Show as list" (`P/calendar_report_page.dart:799`, `:894`; `P/calendar_report_detail_page.dart:114`) and notification taps must select a sidebar row and hand over the look. Today they pop whatever is above the target, or root-push. | L | behaviour | C |
| 52 | `lib/constants/calendar_links.dart:27`, `:64` | Static `_links`, no listenable | A page visible while links change learns of it only from its next settings read. | S | behaviour | C |
| | **6. Linked views** | | | | | |
| 53 | `NAV:912`, `P/calendar_linked_views_page.dart:82` | A settings-kit page: intro, one row per link, Add. Stamped, so restored | Opened from the title menu of the three pages (row 1) and from Calendar settings. Pushes no page; opens only `CalendarLinkSheet` (:90). Natural home: a Settings pane, which takes the title-menu door with it. | S | behaviour | C |
| 54 | `P/calendar_linked_views_page.dart:120-128` | Sends `ChangeCalendarFilters` to the app-wide bloc | In a second window (O1) it needs the same `CalendarBloc`. | S | data | PL |
| | **Platform** | | | | | |
| 55 | `W/calendar_check_notice_sheet.dart:102`, `P/calendar_report_page.dart:1027` ("Send me this report") | Set up notices and digests | On macOS alerts are unsupported (`lib/services/alert_gateway.dart:22-23`), so both save something that never fires on the Mac. | S | behaviour | C |

Must-not-change items that bind here: 
- The Overview's Year / Month / List chips stay on the page, never in the title menu.
- Calendar bars take no new icon or icon state.
- Page rows in the Overview list keep one height per kind.
- Nothing may rebuild a page under a pushed route (`RouteSubscription`).

### Shared files

- `lib/services/app_navigator.dart`
- `lib/widgets/calendar_header_menus.dart` (with area 5)
- `lib/widgets/unified_app_bars.dart`
- `lib/widgets/list_scrubber.dart`
- `lib/widgets/form_sheet_frame.dart` and the future sheet presenter
- `lib/controllers/event_sheets_flow.dart` (areas 5 and 6)
- `lib/utils/sheet_guard.dart`
- `lib/constants/` `overview_list_metrics.dart`, `report_metrics.dart`, `form_metrics.dart`, `app_bar_metrics.dart`
- The three ARBs, for menu titles
- `lib/main.dart:597` (digest taps)

I found no need for `pubspec.yaml`, `injection.dart`, a generated file or a platform folder.

### Unknowns

- Rows 39, 40 and 41: a run on the Mac with a trackpad and with a wheel mouse.
- Rows 23 and 24: a profile of a live window resize on a long Overview list and a full-year Report.
- Row 46: whether the shell keeps sidebar pages mounted or rebuilds them decides whether search text, scroll offset and an unsaved span survive a switch (seam decision).
- Rows 14 to 21: the wide layout itself was never drawn (question for the owner).
- Row 55: hide, disable or keep on the Mac (follows O4).

### Outside the area

- The calendar page and `W/upcoming_agenda_view.dart` own the callers of rows 34 and 35 (area 5).
- `CalendarFilterSheet`, `CalendarDatePickerSheet`, `CategoryPickerSheet`, `DigestEditorSheet` and `CalendarLinkSheet` are opened from here but were not audited.
- The event sheets opened by `EventSheetsFlow` belong to area 6, `P/calendar_report_settings_page.dart` to area 10.
- The drawer opens these pages with plain pushes (`W/app_drawer.dart:149-181`).

### Not reached

- Swept with grep only, not read through: `W/agenda_list_view.dart`, `W/report_group_stack.dart`, `W/report_category_group.dart`, the three `report_detail_*_body.dart`, and most of `W/calendar_check_year_strip.dart` and `W/calendar_check_year_list.dart`.
- The `subsystems.md` sections on the overview, report and checks were not opened; I used the rule lines in the two skills and the code.
- Test suites were not checked for what they pin about these layouts.

Point that cost the most: 5, re-reads and restore.

## Area 8 — Alerts on the Mac

**Area 8, alerts on the Mac.** On macOS the whole alert path runs against `NoOpAlertGateway`. Nothing reaches the OS, yet the UI offers and confirms alerts as if they worked, and the hub later calls them "Missed" or delivered. The pinned `flutter_local_notifications` can post scheduled Mac notifications; the `alarm` fork has no macOS side.

Paths are relative to `frontend/anta`. **FLN** = `PUB/flutter_local_notifications-23.0.4/macos/flutter_local_notifications/Sources/flutter_local_notifications/FlutterLocalNotificationsPlugin.swift`. C = CONFIRMED (read in source, not run), P = PLAUSIBLE.

| # | file:line | what is there | what the question needs there | effort | risk | status |
|---|---|---|---|---|---|---|
| **1. Bound today** | | | | | | |
| 1 | `lib/core/di/injection.dart:367-378` | `if (AlertAvailability.isSupported && Platform.isAndroid)`, else `NoOpAlertGateway` | A macOS branch, if a Mac gateway exists | S | behaviour | C |
| 2 | `lib/services/alert_gateway.dart:21-24` | `Platform.isAndroid \|\| Platform.isIOS` | macOS is outside the gate. Its only code reader is row 1 | S | none | C |
| 3 | `lib/services/alert_gateway.dart:401-416` | `schedule`, `scheduleDigest`, `scheduleCheckNotice` answer `true` | Tells the scheduler "armed", so registry rows are written. `cancel`, `showMissed` and `stopRinging` do nothing; `pendingEntries` is empty; `launchIntent` is null (:418-433) | S | behaviour | C |
| 4 | `lib/services/alert_scheduler.dart:2136-2158` | `processStartedAt() ?? _neverStarted`, then `markState(… missed)` and `showMissed` | Wrong on a Mac: an alarm-tier alert 30 min to 24 h past becomes "Missed" though nothing was armed | S | behaviour | C |
| 5 | `lib/services/alert_scheduler.dart:1194-1209`; digest branch of `_settlePastFires` (:2083) | a past digest is marked `fired`, shown as `AlertOutcome.delivered` | Wrong on a Mac: Recent lists digests that were never posted | S | behaviour | C |
| 6 | `lib/pages/alert_settings_page.dart:762-792` | a non-null id shows `alertsTestAlarmScheduled` | Wrong on a Mac: says "Test alarm set for 10 seconds from now"; nothing follows | S | behaviour | C |
| 7 | `lib/controllers/event_sheets_flow.dart:833-849`; `lib/pages/calendar_page/actions.dart:95-116` | `AlertCountdown.message(…)`; `l10n.quickAlarmSet(…)` | Offered as if working: "{title} set for {time}" and the countdown both show, because no permission is reported missing | S | behaviour | C |
| 8 | `lib/core/di/injection.dart:229-237`; `lib/services/permission_gateway.dart:21-25` | `NoOpPermissionGateway`, `supported => const []` | A Mac binding for `notifications`. Until then no banner, no prompt, no blocked message | M | behaviour | C |
| 9 | `lib/pages/permissions_page.dart:85-89`; `lib/l10n/app_en.arb:11004` | "Alarms and reminders only ring on Android for now." | The only place I found that explains the gap. It is two clicks from any alert row, and untrue once a Mac alerts | S | behaviour | C |
| 10 | `lib/widgets/event_editor_sheet/alerts_and_links.dart:44,68`; `lib/widgets/category_editor_sheet.dart:564,592`; `lib/widgets/event_template_picker_sheet.dart:159-166` | alert rows and the quick-alarm row, no platform test | Fully offered. What they save syncs and rings on the phone | S | behaviour | C |
| 11 | `lib/l10n/app_en.arb:8630,9135,9139,9447,9451,10940` | "Sits in the shade…", "Plays on the alarm stream…", "Phone's default alarm", "Force stopping ANTA…" | Android/phone wording in three languages, wrong on a Mac | S | none | C |
| **2. Packages** | | | | | | |
| 12 | FLN:388, :535 | `UNCalendarNotificationTrigger(… repeats: false)`, `center.add(request)` | **Supported**: scheduled notifications. Minimum macOS 10.15; the project targets 12.0 | — | none | C |
| 13 | FLN:374, :388 | `center.add(request)` then `result(nil)` | No completion handler, so an OS refusal is never reported and a Mac `schedule` cannot honestly answer `false` | — | behaviour | C |
| 14 | FLN:291; `PUB/flutter_local_notifications-23.0.4/README.md:633` | `setNotificationCategories`, only from `initialize` | **Partly**: actions work through categories fixed at start, so button labels follow a language change only after re-initialising | S | behaviour | C |
| 15 | FLN:150, :162-168 | "No isolate can be used for macOS…" | Actions run on the app's main isolate. With the app closed, the response is held as launch details. Compatible with the one-isolate database rule | — | none | C |
| 16 | FLN:425, :498 | `UNNotificationSound(named:)`; `.default` | **Partly**: system default, or a sound file by name. No picker, no loop, no fade | — | behaviour | C |
| 17 | FLN:432, :465; `PUB/flutter_local_notifications-23.0.4/lib/src/platform_specifics/darwin/interruption_level.dart:21-26` | critical sound; "'Time Sensitive Notifications' capability needs to be added" | Getting past Focus needs a capability; the four entitlements files hold none | S | none | C (granting on a free team: P) |
| 18 | FLN:584, :592, :606 | `requestAuthorization`; `authorizationStatus == .authorized`; opens System Settings | **Supported**: prompt, check, settings link. The check cannot tell "never asked" from "denied", which `PermissionGateway.canPrompt` needs | S | behaviour | C |
| 19 | `PUB/flutter_local_notifications-23.0.4/lib/src/platform_specifics/darwin/initialization_settings.dart:8-9` | `requestAlertPermission = true` | Defaults prompt at launch; must be passed `false` to keep the ask contextual | S | behaviour | C |
| 20 | `lib/services/android_alert_gateway.dart:1279-1282` | `InitializationSettings(android: …)` only | The plugin throws on macOS without `macOS:` settings | S | behaviour | C |
| 21 | `macos/Runner/Info.plist`; four `macos/Runner/*.entitlements` | sandbox, network, keychain group | No notification key present. The plugin's README names none for basic local notifications in the parts I read; a sandboxed post is unproven here | S | none | P |
| 22 | `packages/alarm/pubspec.yaml` (`plugin: platforms:`); `packages/alarm/lib/alarm.dart:492` | `android`, `ios` only; `iOS ? … : AndroidAlarm` | **Not supported**. A macOS call would go to the Android channel, with nobody behind it | L | behaviour | C |
| 23 | `PUB/workmanager_apple-0.9.11/macos/workmanager_apple/Sources/workmanager_apple/MacOSActivityScheduler.swift:7-10` | "only fires while the app process is alive and the Mac is awake" | **Partly**: no closed-app work. The app binds it on Android only (`lib/services/shared_refresh/shared_refresh_scheduler.dart:17-18`) | — | none | C |
| 24 | `PUB/flutter_timezone-5.1.1/macos/flutter_timezone/Sources/flutter_timezone/FlutterTimezonePlugin.swift:55` | `"identifier": NSTimeZone.local.identifier` | **Supported** | — | none | C |
| 25 | `PUB/timezone-0.11.2/pubspec.yaml` | depends on `http`, `path` only | **Supported**: a Dart package, no platform part | — | none | C |
| 26 | `PUB/firebase_messaging-17.1.0/macos/firebase_messaging/Sources/firebase_messaging/FLTFirebaseMessagingPlugin.m:421-464, :665` | replaces the notification-centre delegate, forwards to the original | Both plugins are registered on macOS and share one delegate. Forwarding is in the source; order at launch is untested | S | behaviour | P |
| **3. The seam** | | | | | | |
| 27 | `lib/services/alert_gateway.dart:112,120,198,236,248,260,270,282,289,301,346` | `backendName`, `tracksPending`, `refreshArmContext`, `labels`, three `schedule…`, `cancel`, `pendingEntries`, `showMissed`, `launchIntent` | **A notification-only Mac can answer these.** `labels` must be overridden: the default is English, 24-hour (`lib/utils/alert_labels.dart:39-43`) | M | behaviour | C |
| 28 | `lib/services/alert_gateway.dart:131,148,305,308,315,320,329` | `ringingIds`, `ringingPayloads`, `stopRinging`, `ringing`, `takeMoves`, `acknowledgeMove`, `ringEnded` | No meaning without a ring; the defaults (or an empty stream) hold. Snooze as an action would call the scheduler | S | none | C |
| 29 | `lib/services/alert_gateway.dart:139,152,157,210,223,353,369` | `noteRinging`, lock screen, `armFacts`, `adoptArmFacts`, `showAlarms`, `showSessionChip` | No Mac meaning: Android's closed-app pass, keyguard, alarm-clock line and ongoing chip | — | none | C |
| 30 | `lib/services/alert_gateway.dart:337` | `processStartedAt() async => null` | A Mac can answer, but row 4 trusts it only if the app was alive at the instant. An alarm posted while ANTA was closed would still read "Missed" | S | behaviour | C |
| 31 | `lib/services/alert_scheduler.dart:2152-2153` | `alert.mode != AlertMode.ring` → `cancelled` | Reminders with no delivery evidence leave no history. Correct for a Mac only by accident | S | behaviour | C |
| 32 | `lib/constants/alert_constants.dart:38-42, 64-67` | `total: 48`, digests 2 × 10, "past iOS's 64; the Darwin binding owns a rolling window" | A Mac gateway inherits up to 68 entries plus check notices. macOS's own limit is not in the package | S | behaviour | C |
| 33 | `lib/main.dart:382, 774` | reconcile on `launch` and `resumed` | Both states occur on macOS. Nothing re-plans while ANTA is closed, and closing the window quits it (`macos/Runner/AppDelegate.swift:6-8`) | S | behaviour | C |
| 34 | `lib/services/android_alert_gateway.dart:67, 2085-2087` | `kAlarmTierUsesNotifications = false` | The existing "alarm as notification" path is a compile-time Android switch; its loud details are Android-only | S | behaviour | C |
| 35 | `lib/services/event_alert_service.dart` | no platform test | Platform-neutral. Boot rescheduling and exact alarms do not appear in the Dart interface | — | none | C |
| **4. Ring screen** | | | | | | |
| 36 | `lib/main.dart:411-428, 583-586` | `gateway.ringing.listen(_onRing)`; `rootPushInstant(AlarmPage(…))` | The one real opener, fed only by the gateway: it never opens on macOS. The guide opens `AlarmPage.preview` (`lib/widgets/calendar_guide_try_alerts.dart:213`), which works | — | none | C |
| 37 | `lib/controllers/alert_ring_controller.dart` (`stop`, `snooze`, `keep`, `unlock`) | Stop, Snooze, Keep, Open event, switch database | Draws and settles; plays no sound itself. A Mac ring would need a sound source, a timeout and a way to bring the window forward | L | behaviour | C |
| 38 | `lib/pages/alarm_page.dart:273, 316` | `SystemNavigator.pop()`; `PopScope(canPop: preview)` | A full-window route blocking Back. In the shell it would cover every column | M | behaviour | C |
| **5. Two devices** | | | | | | |
| 39 | `lib/database/crdt/synced_tables.dart:96,101,105,106` | `calendar_category_alerts`, `calendar_event_alerts`, `event_digests`, `calendar_checks` | Definitions sync, so a Mac that schedules **would alert beside the phone** for the same event. No field names a device | M | behaviour | C |
| 40 | `lib/database/tables/alert_registrations_table.dart:5-12` | "Device-local… never synced" | Stop, Snooze and Missed on one device do not reach the other. Only Stop on a remove-after alarm does, as an event delete (`lib/services/alert_removal_notice.dart`), and only once the other app syncs | M | data | C |
| 41 | `lib/constants/settings_keys.dart:929-994` | sound, snooze, notice, silence, defaults | `user_settings` is not a synced table, so these are already per device. A "this Mac alerts" switch would fit there without the phone knowing | S | none | C |
| **6. Surfaces** | | | | | | |
| 42 | `lib/widgets/app_drawer.dart:191-198`; `lib/pages/alerts_page.dart:462-483` | drawer row; `SettingsAppBar` with one gear action | Sidebar row; bar becomes the column toolbar; the gear opens the Settings pane. Tapping an alert goes to the calendar (`_open`), not a detail column | M | behaviour | C |
| 43 | `lib/pages/alerts_page.dart:654, 885, 901, 961` | `onLongPress: … ? () => _cancelRemovable(entry)` | **One** long press in four lines: confirm, delete the remove-after event, Undo. A right-click by §5.2; no other way to it in the hub | S | data | C |
| 44 | `lib/pages/alerts_page.dart:954, 1119, 1325, 1523`; `lib/pages/alert_settings_page.dart:298-330` | Material `Card` rows; settings kit under its own `Scaffold` and bar | Hub rows sit outside the form/row metrics §5.3 resizes. The settings page is pane-ready but for its bar; Test alarm, Silence after, Snooze and Upcoming notice assume an alarm tier | M | behaviour | C |
| 45 | `lib/widgets/alert_editor_sheet.dart:147`; `alert_offset_sheet.dart:50`; `alert_sound_sheet.dart:78`; `quick_alarm_sheet.dart:56`; `digest_editor_sheet.dart:102` | five `showModalBottomSheet` calls | See the sheet table | M | behaviour | C |

**Sheets by §5.2** (all in `lib/widgets/`, all CONFIRMED)

| Sheet | Shape | Opened by | Guarded |
|---|---|---|---|
| `alert_editor_sheet.dart:147` | Sub-sheet with Save: popover, or panel if it does not fit | event and category editors, both shared sheets, alert settings (`:717`), guide | No |
| `alert_offset_sheet.dart:50` | Popover, writes on Done | alert editor `:411` | No |
| `alert_sound_sheet.dart:78` | Picker popover, a row pops on tap | alert editor `:332`, alert settings `:245` | No |
| `quick_alarm_sheet.dart:56` | Form with Save: panel. §5.2's form is guarded; this one is not | `calendar_page/actions.dart:76`, guide `:227` | No |
| `digest_editor_sheet.dart:102` | Form panel | hub `:405`, Report page `:1042` | Yes (`_leave`, `:315`, `:771`) |

**Where sounds come from:** "Choose from phone" shows only when `supportsSoundPicker` is true (`alert_sound_sheet.dart:274`), so a Mac offers only "Phone's default alarm" and, per alert, "Use app setting". A picked value is an Android `content://` URI. It syncs with the alert, and a Mac shows it as unavailable.

### Shared files
- `lib/core/di/injection.dart` (rows 1, 8), `lib/main.dart` (rows 33, 36)
- `lib/l10n/app_{en,de,ro}.arb` and the generated localizations (rows 9, 11)
- `lib/services/alert_gateway.dart`, `lib/services/alert_scheduler.dart`: Android behaviour runs through both
- `lib/constants/settings_keys.dart` and `lib/services/settings_service/alerts.dart`, if a per-device switch is added
- `lib/widgets/app_drawer.dart`, `lib/services/app_navigator.dart`: the shell's
- `macos/Runner/*.entitlements` and the project file, only for time-sensitive notifications
- `pubspec.yaml`: no change for notifications; the plugins are already registered in `macos/Flutter/GeneratedPluginRegistrant.swift`

### Unknowns
**O4's options, as facts**
- **a. No alerts on the Mac, said plainly.** Rows 4–7, 9, 11: S each. Alerts stay editable and ring on the phone. Decided by whether the owner wants anything from the Mac at all.
- **b. Notifications only.** A new gateway and permission binding (rows 1, 8, 12–20, 27, 30–32): M to L. An alarm becomes one banner with the default sound. Both devices alert (row 39), and entries armed before a phone edit stay stale until ANTA next runs on the Mac. Decided by whether double alerts are acceptable, or a per-Mac switch (row 41) is wanted.
- **c. Notifications plus a ring screen while ANTA is open.** Adds rows 36–38: L. It cannot ring with the app closed. Needs a system sound played in a loop, and nothing I read in this area does that on macOS.

**Needs a run on the signed Mac build**
- whether a sandboxed, free-team build gets the permission prompt and posts, and whether the grant survives the weekly re-sign
- whether an unsigned or QA build can post
- delivery with ANTA quit, and after sleep
- macOS's pending limit
- rows 21 and 26

**For the owner:** should Missed and Recent exist on a Mac that cannot prove delivery?

### Outside the area
- `lib/controllers/event_sheets_flow.dart`, `lib/widgets/shared_event_sheet.dart` and `lib/widgets/shared_category_sheet.dart` open the alert sheet; their own shape belongs to the calendar area.
- iOS also gets the no-op, although `AlertAvailability` answers true there.

### Not reached
- `digest_planner.dart`, `digest_notification_content.dart`, `alert_excerpt.dart`, `calendar_check_notification_content.dart`: not read beyond a search at most.
- `alarm_ground.dart`, `lock_screen_state.dart` and the notice files: searched, not read through.
- `alarm_page.dart`'s dock at desktop width: not judged.

Costliest point: point 3, the seam, because what a Mac gateway may answer depends on how `AlertScheduler` settles past fires.

## Area 9 — Counters, charts, categories, templates, vocabularies

**Area 9 — counters, charts, categories, templates, vocabularies.** The phone layout runs on macOS. For §5, the main constraints are: Counters depends on `didPopNext` and one app-wide note context; a chart's "in front" is defined by routes and by app focus; the vocabulary editor is a page popped with a result. Nothing in the area handles hover, right-click, page shortcuts or a wide window.

C = CONFIRMED (read in source this session), P = PLAUSIBLE. Abbreviations: CMP = `lib/pages/counter_management_page.dart`, CPN = `lib/pages/counter_per_note_page.dart`, CCP = `lib/pages/calendar_categories_page`. `W/` = `lib/widgets/`.

| # | file:line | What is there | What §5 needs there | Effort | Risk | |
|---|---|---|---|---|---|---|
| **1. Pages in columns** | | | | | | |
| 1 | `CMP:45` | `didPopNext() { … RefreshCounters(noteId: widget.noteId)` | The only re-read after a per-note page. Taps do not announce on `CounterService.changes` (`_changes.add` only at `lib/services/counter_service.dart:142, 195, 331, 781`). Side by side, it needs another signal | S–M | behaviour | C |
| 2 | `lib/bloc/counter/counter_bloc.dart:503`; `lib/main.dart:872`; `lib/pages/optimized_note_editor_page.dart:307, 455` | `event.noteId ?? latest.loadedNoteId` | One app-wide bloc has one note context. The editor sets and clears it; the Counters page shows whatever it holds. Both visible at once would share it | M | behaviour | C |
| 3 | `CMP:386–389` | `if (isGlobal \|\| _effectiveNoteId != null) _buildStepper` | From the drawer (`noteId` null), a per-note card has no stepper, only a prompt (`:414`) opening the per-note page. That is the list→detail pair; global counters have no detail | M | none | C |
| 4 | `lib/services/app_navigator.dart:1575` | `if (_isOnTop(context, NavDestinationKind.counterPerNote)) return;` | Compares the kind, not the counter: with one open, picking another from a visible list does nothing. `toChart` (`:1549–1557`) compares the id | S | behaviour | C |
| 5 | `CPN:36–40`; `lib/pages/chart_page.dart:191–198` | `create: (_) => CounterPerNoteBloc(…)`; bloc built in `initState` from `widget.chart` | Both bind their subject once. A detail column swapping subject needs a new identity per id | S | behaviour | C |
| 6 | `lib/pages/chart_page.dart:236, 257–259` | `inFront = _resumed && !_covered`; `_covered = !isTopPageRoute(route)` | "Reads only while current" is defined by the root page stack. A column needs its own "shown" signal; a page pushed elsewhere on that stack would mark the chart covered | M | behaviour | C |
| 7 | `lib/pages/chart_page.dart:219` | `_resumed = state == AppLifecycleState.resumed` | A Mac window that is visible but unfocused reports `inactive`, so the chart stops refreshing until focus returns | S | behaviour | P |
| 8 | `lib/pages/chart_page.dart:292–302` | `navigator.popUntil(…); if (!route.isFirst) navigator.pop();` | A deleted chart leaves by popping its route. In a column it must clear to an empty detail and still close the setup or dialog above it | M | behaviour | C |
| 9 | `lib/pages/charts_page.dart:76, 90–94, 375` | `AppNavigator.toChart(…)`; create, then open | List→detail goes through one `ChartOpener` seam (`:55`), which a column can replace. No selected-row state exists | M | none | C |
| 10 | `lib/pages/charts_page.dart:71`; `lib/pages/chart_page.dart:202` | each builds its own `ChartsBloc` | Works side by side: both follow `ChartService.changes` (`lib/bloc/charts/charts_bloc.dart:85`) | – | none | C |
| 11 | `lib/pages/chart_page.dart:141, 437` | `AppNavigator.toNoteById(context, source.noteId)` | A Values row opens its note as a page over the chart. The shell must say which column or sidebar area it lands in | M | behaviour | C |
| 12 | `lib/controllers/note_chart_door.dart:59, 107–118`; callers `W/note_row.dart:410`, `lib/pages/optimized_note_editor_page/note_actions.dart:252` | `unawaited(AppNavigator.toChart(context, chart: chart))` | A note's Chart action opens a chart, setup or a chooser (`showRowActionSheet`, `:177`); it crosses from Notes to Charts | M | behaviour | C |
| 13 | `lib/services/app_navigator.dart:1472`; callers beyond the drawer: `alert_settings_page.dart:609`, `calendar_checks_page.dart:648`, `calendar_overview_page.dart:321`, `calendar_page.dart:432`, `calendar_report_page.dart:741`, `calendar_settings_page.dart:490`, `settings_hub_page.dart:173` (all `lib/pages/`) | `toCalendarCategories(context)` | Seven other doors, three in Settings, which moves to its own window: they must select a sidebar row in the main one | M | behaviour | C |
| 14 | `lib/pages/settings_hub_page.dart:273`; `lib/pages/optimized_note_editor_page/toolbar.dart:84` | `toCounterManagement(…)` | Two doors beyond the drawer: Settings, and the counter picker (row 21) | S | behaviour | C |
| 15 | `lib/pages/calendar_settings_page.dart:566`; `lib/pages/autocomplete_settings_page.dart:173` | `toEventTemplates`; `await toVocabularies` | The only doors to templates and vocabularies, both inside Settings: they become sub-pages of a settings pane | M | none | C |
| 16 | `CMP:65`; `CPN:59`; `CCP.dart:161`; `lib/pages/event_templates_page.dart:95`; `lib/pages/vocabularies_page.dart:269` | `floatingActionButton:` → `CMP:168`, `CPN:199`, `CCP/mutations.dart:57`, `:55`, `:94` | Five toolbar buttons. Both counter FABs have no tooltip or semantics id; Categories hides its FAB while the keyboard is up. Charts already has + in its bar (`charts_page.dart:283`) | S each | none | C |
| 17 | `CMP:91`; `CPN:171`; `CCP/list.dart:93`; `event_templates_page.dart:113`; `vocabularies_page.dart:303` | `bottom: 96, // room for FAB`; `AppSpacing.fabClearance` | Empty space at the list's end without a FAB; `_reveal` in categories (`CCP/mutations.dart:76–90`) also counts on it | S | none | C |
| 18 | `CCP.dart:148`; `chart_page.dart:474–510`; `CPN:155` | bar ⋮ (Sort A–Z); Edit and ⋮ (Delete); Reset all as a body button | All of the area's bar actions, for toolbars and menu commands. Handlers: `CCP/menus.dart:7`, `chart_page.dart:305, 322`, `CPN:215` | S | none | C |
| 19 | `CMP:307`; `CPN:344`; `charts_page.dart:193`; `CCP/menus.dart:43`; `vocabularies_page.dart:178`; `vocabulary_editor_page.dart:421` | `PopupMenuButton` ×2; `showFormMenu` ×4 | Row actions exist only behind ⋮; no `onSecondaryTap`. `showFormMenu` anchors to a widget (`W/form_menu_item.dart:230`), not a pointer position. Counter menus build items inline | M | none | C |
| **2. Awaited pages** | | | | | | |
| 20 | `vocabularies_page.dart:95, 104` → `vocabulary_editor_page.dart:556` | `push<Vocabulary>` … `Navigator.of(context).pop(result)` | The list re-reads only on a non-null result. The service's own writes do not fire `changes` (`autocomplete_settings_page.dart:170`), so a list left visible would go stale. The editor has no `NavDestination`: never restored | M | behaviour | C |
| 21 | `toolbar.dart:83–100`; `W/counter_picker_dialog.dart:345` | `await AppNavigator.toCounterManagement(…)` then `RefreshCounters` | A page pushed over an open dialog and awaited to its pop. A sidebar selection has no pop to await | M | behaviour | C |
| 22 | `vocabulary_editor_page.dart:617–621` | `PopScope(canPop: _leaving \|\| (!dirty && !_saving)` | The guard hears only a pop. Another row, another sidebar entry, closing the window or ⌘Q bypasses it, losing the unsaved draft | M | data | C (guard) / P (loss) |
| 23 | `autocomplete_settings_page.dart:173–174` | `await toVocabularies; … _reresolve()` | The term count is re-read only when the lists page closes | S | behaviour | C |
| 24 | `event_templates_page.dart:39–53` | loads once; `_refresh` after its own actions | No change listener. A template saved from the event editor (`W/event_editor_sheet/saving.dart:57`) does not show while this page stays open | S | behaviour | C |
| **3. Wide window** | | | | | | |
| 25 | `lib/constants/chart_metrics.dart:12`; `W/charts/series_plot.dart:441, 458` | `plotHeight = 200`; width = the parent's | Width follows the column; height is fixed, so about 5:1 at 1,000 pt. The spec (`plot.md`) fixes the height | S | none | C |
| 26 | `series_plot.dart:218–241` | `last.size == size … if (last != null) _clearCursor()` | Any width change (window resize, sidebar toggle) clears the read day | S | behaviour | C |
| 27 | `chart_page/card.dart:196, 213, 484`; `W/charts/series_readout.dart:485, 624–629, 651` | cells = `(maxWidth − gaps) / 4`, `/ n` | Reads local constraints, so it is safe in a column. At 1,000 pt facts spread wide and the to-goal number (`series_readout.dart:421`) sits at the far right from the value | S | none | C |
| 28 | `CMP:85`; `CPN:170`; `charts_page.dart:438`; `CCP/list.dart:51`; `event_templates_page.dart:112`; `vocabularies_page.dart:286`; `vocabulary_editor_page.dart:632`; `chart_page.dart:606` | lists with only side padding | No maximum width: rows run the full window, label far from ⋮ or value. Counter steppers centre in the full card (`CMP:461`, `CPN:409`) | S each | none | C |
| 29 | `CPN:170` | `ReorderableListView.builder(` without `buildDefaultDragHandles: false` | On macOS the framework stacks a second `drag_handle` over each card's trailing edge (`PUB/material_ui-1.12.0/lib/src/reorderable_list.dart:417–470`), beside the card's own. `CMP:86` turns it off | S | behaviour | C |
| 30 | `charts_page.dart:570`; `CCP/rows.dart:128`; `vocabularies_page.dart:448`; `vocabulary_editor_page.dart:1072`; `W/settings_reorder.dart:30–58` | `ReorderableDelayedDragStartListener`; `ReorderHandle` | A mouse drag works at once from the handle, after a hold elsewhere on the row. The handle has no `MouseRegion` or grab cursor | S | none | C |
| 31 | `CMP:238`; `CMP:307–381` | counters reorder by handle only | No Move up/down in the menu or as semantics actions, unlike Charts and Vocabularies; Categories has them as semantics actions only (`CCP/rows.dart:151`). No keyboard way to reorder counters | S | none | C |
| **4. The plot** | | | | | | |
| 32 | `series_plot.dart:689–710` | `TapGestureRecognizer` + `HorizontalDragGestureRecognizer` | All the gestures there are: click and click-drag read a day. No pinch, long-press, double-tap, hover, arrow keys or focus | S–M | none | C |
| 33 | `series_plot.dart:245, 680–681`; `W/charts/series_plot_geometry.dart:453` | `_read(double x)` → `dayNearest` → `cursor.value` | Hover could drive the readout: x→day is pure and the cursor is a notifier repainting its own layer. But there is one sticky cursor: hover needs an exit rule, and a rule against a clicked day | S | behaviour | C (structure) |
| 34 | `series_readout.dart:438–443` | `if (reading) Positioned(… _closeButton(words, onClear)` | ✕ appears whenever a day is read, so hover would flash it, over the to-goal number's place. Caption room is reserved for both states (`:449`) | S | behaviour | C |
| 35 | `series_plot.dart:700–709`; `SDK/packages/flutter/lib/src/gestures/monodrag.dart:683–685` | recognizer accepts trackpad pan; position = pointer + pan | A sideways two-finger swipe over the plot scrubs the cursor from under the pointer instead of moving the range | S | behaviour | C (source) / P (feel) |
| **5. Sheets and dialogs** (all await a value; `FormSheetFrame` = guarded, own drag, `enableDrag: false`) | | | | | | |
| 36 | all 13 calls in rows 37–43; `PUB/material_ui-1.12.0/lib/src/bottom_sheet.dart:978` | `showModalBottomSheet`, no `constraints` | Today: bottom sheets capped at Material's 640. Heights take `sheetHeightFactor` of the screen. Esc reaches `maybePop` (`SDK/packages/flutter/lib/src/widgets/routes.dart:988`), so guards hold; no ⌘↩ in any | M (via the presenter) | behaviour | C |
| 37 | `W/chart_setup_sheet.dart:112` | guarded; caller `lib/controllers/chart_setup_flow.dart:139` | Opens Value (`:446`), Line (`:486`), Dates (`:517`), Timeframe (`:549`) and the note picker: panel over panel or popover | M | none | C |
| 38 | `W/chart_value_sheet.dart:72`; `W/chart_line_sheet.dart:30`; `W/chart_dates_sheet.dart:55` | unguarded, from setup only; open nothing | A click outside drops typed text without asking, as on the phone | S | behaviour | C |
| 39 | `W/chart_timeframe_sheet.dart:51` | unguarded; callers `chart_page.dart:370`, setup `:549` | Opens the calendar's `CalendarDatePickerSheet` | S | none | C |
| 40 | `W/category_editor_sheet.dart:188` | guarded; `open` from `CCP/mutations.dart:58, 133`; `show` from the picker `:302` and the guide | Opens icon picker, alert editor ×2, Kind, Goal, a text dialog, and the Sync page from inside the sheet (`:1136`). The caller writes the share after it returns (`mutations.dart:64, 143`) | M | data | C |
| 41 | `W/category_goal_sheet.dart:68`; `W/category_kind_sheet.dart:33` | unguarded, from the category editor; open nothing | Popover candidates by §5.2 | S | none | C |
| 42 | `W/category_delete_sheet.dart:81, 191`; `W/category_picker_sheet.dart:184` | delete: `PopScope` only while writing, opens the picker; picker: unguarded, can open the category editor | Delete is called from `mutations.dart:223`. The picker has 9 callers in calendar, sharing, report and digest | S | none | C |
| 43 | `W/event_template_editor_sheet.dart:65`; `W/event_template_picker_sheet.dart:50`; `W/vocabulary_term_sheet.dart:68` | editor guarded, opens look, description, repeat, time and category; the other two unguarded, open nothing | Callers: `event_templates_page.dart:56, 62` and `saving.dart:57`; `calendar_page/actions.dart:32` and two guide pages; `vocabulary_editor_page.dart:321` | M | none | C |
| 44 | `W/counter_form_dialog.dart:51`; `W/counter_picker_dialog.dart:162, 194–335` | `showDialog`; `width: double.maxFinite`; pages of counters with arrows | Form: no `onSubmitted`, so Return in a field does not save. Picker: Material's dialog has no max width (`PUB/material_ui-1.12.0/lib/src/dialog.dart:283`), so it stretches across the window; 32 pt steppers; no arrow keys or Return to pick | S | behaviour | C |
| **6. Counters: writes and keyboard** | | | | | | |
| 45 | `lib/services/counter_service.dart:71, 249, 358`; `lib/main.dart:739` | `_flushDelay = 300 ms`; `flush()` unawaited | ⌘Q can lose every tap since the last flush: the timer restarts per tap, so a fast run of taps is wholly pending. `flush()` returns a future an exit handler could await | S (with the seam) | data | C (timer) / P (loss) |
| 46 | `CMP:463–499`; `CPN:411–450` | `IconButton.outlined` ± ; value in `GestureDetector(onTap: _setValueDialog)` | ± take Tab focus and Return/Space; the value chip takes neither focus nor click cursor. No +/−/arrow keys; ± have no tooltip | S | none | C |

**Shared files**
- `lib/services/app_navigator.dart`, `lib/main.dart` (exit flush), the sheet presenter.
- `W/app_dialogs.dart`, `W/form_menu_item.dart` (menu at a pointer), `W/settings_reorder.dart`, `W/form_sheet_frame.dart`.
- The three ARBs (tooltips, menu titles); `lib/constants/semantics_ids.dart` (counter buttons have no ids); `lib/constants/chart_metrics.dart` if the plot height changes.
- `lib/pages/optimized_note_editor_page/toolbar.dart` (row 21), owned by the editor's area.
- No need found for `pubspec.yaml`, `injection.dart` or a platform folder.

**Unknowns**
- Whether macOS sends `inactive` for a visible, unfocused window, and whether ⌘Q runs any flush: a run on the Mac with lifecycle logging.
- How the second handle (row 29) and the trackpad scrub (row 35) look and feel: a run on the Mac.
- For the owner: does a day read by hover stay when the pointer leaves, and does a click pin it?
- For the owner: with a note and Counters both reachable, which note do per-note counters show?
- For the owner: are templates and vocabularies Settings panes, or main-window pages?
- For the owner: does a chart's note open in the Notes area or beside the chart?

**Outside the area**
- `NavigationHistoryService.flush()` is unawaited in the same handler (`lib/main.dart:743`).
- `AppDialogs.textInput`, the note picker, icon picker, `AlertEditorSheet`, `CalendarDatePickerSheet` and the event sub-sheets were seen only as callees.
- `ReorderHandle` and `FormTrailingButton` belong to area 2.

**Not reached**
- Bodies of the chart setup, value, category editor and template editor sheets were swept by grep, not read in full.
- `vocabulary_draft_controller.dart`, `chart_page/view.dart` and the plot painters were only grepped.
- `references/note-charts.md` was read as its entry list only, and the counters part of `feature-areas.md` only as grep excerpts.

Point that cost the most: 1 (each page in the columns).

## Area 10 — Settings and guides

**Area 10, settings and the guides.** Every hub row already opens a self-contained page that applies live, but all of them are full-screen `Scaffold`s that push further, and the pages underneath re-read settings only when a root route pops. Four or five General rows do nothing on a Mac, the utility-button list draws a second drag handle there, and about 136 English strings name a touch gesture or the ☰ menu.

All paths are relative to `frontend/anta`. P = `lib/pages/`, W = `lib/widgets/`, NAV = `lib/services/app_navigator.dart`. "C" = CONFIRMED (read in source this session, nothing was run), "PL" = PLAUSIBLE.

### Findings

| # | file:line | what is there | what the question needs there | effort | risk | |
|---|---|---|---|---|---|---|
| **1. The hub** | | | | | | |
| 1 | P`settings_hub_page.dart:140,160,173,203,234,273,299,362,383,407,426` | 11 rows call `AppNavigator.toX(context)`: calendar settings, appearance, categories, fasting, alerts, counters, general, databases, sync, permissions, developer | each target as a pane; the row's push becomes a selection | M | behaviour | C |
| 2 | P`settings_hub_page.dart:516-523` | Editor row: `toMarkdownSettings(context, allShortcuts: …currentShortcuts)` | pane needs an argument read from `MarkdownBarBloc`; still loading gives an empty list | S | behaviour | C |
| 3 | P`settings_hub_page.dart:317,341` | Language and Theme open dialogs (`showLanguageDialog`, `showThemeDialog`), not pages | two of the hub's rows have no page to be a pane | S | none | C |
| 4 | P`settings_hub_page.dart:431-468` | How-to section: calendar guide plus 3 books | §5.1 puts the guide under Help; these 4 rows sit in the Settings list | S | behaviour | C |
| 5 | P`settings_hub_page.dart:55-100,479-485` | own `Scaffold`, bar, search field, `ListTile` with chevron; no selected state | the list beside a pane needs a selected row; search is by page keyword | M | none | C |
| 6 | P`calendar_settings_page.dart:401,490,532,566,701,728,759` | rows push appearance, categories, fasting, templates, alerts, report cards, linked views | 4 of 7 are also hub rows, so a pane pushes a sibling pane; templates, report cards and linked views are reached only through here among the hub's pages | M | behaviour | C |
| 7 | P`markdown_settings_page.dart:577,599,909,1231,1347,1504`; P`autocomplete_settings_page.dart:173` | Editor → shortcut editor, bar assignment, colours, autocomplete (→ vocabularies), note currency | pane stack: pane + 2 pages here | M | behaviour | C |
| 8 | P`fasting_settings_page.dart:452`; P`alert_settings_page.dart:609,640,676,773` | fasting → guide topic; alerts → categories, guide topic, permissions | calendar settings → alerts → permissions (or guide topic) is also pane + 2; two rows leave Settings for the guide | M | behaviour | C |
| 9 | P`calendar_page/actions.dart:198`; P`calendar_overview_page/loading.dart:207`; P`calendar_report_page.dart:290`; P`calendar_checks_page.dart:435` | `await AppNavigator.toCalendarSettings(context);` then `RefreshCalendarView(refreshLedger: true)` | opened from outside; the refresh hangs on the page's future completing | M | behaviour | C |
| 10 | P`calendar_page.dart:432`, P`calendar_overview_page.dart:321`, P`calendar_checks_page.dart:648`, P`calendar_report_page.dart:741` (categories); P`alerts_page.dart:477` (alerts); P`optimized_note_editor_page/toolbar.dart:84,358` (counters, editor settings); W`app_drawer.dart:189,210,435,499` (categories, counters, sync, hub) | other entries from outside | open Settings at a named pane | M | behaviour | C |
| 11 | W`share_notice_listener.dart:697`, W`event_editor_sheet/rows.dart:383`, W`category_editor_sheet.dart:154,185`, P`calendar_categories_page.dart:84` (sync); `lib/controllers/alert_permission_check.dart:52`, W`permission_prompt_dialog.dart:59` (permissions) | entries from sheets, dialogs and notices | same, raised while a sheet or dialog may be open | M | behaviour | C |
| **2. What a page assumes** | | | | | | |
| 12 | 19 page scaffolds, e.g. P`settings_page.dart:180`, `calendar_settings_page.dart:191`, `calendar_appearance_page.dart:208`, `calendar_report_settings_page.dart:137`, `fasting_settings_page.dart:248`, `markdown_settings_page.dart:2313`, `markdown_colors_page.dart:161`, `shortcut_editor_page.dart:1431`, `note_bar_assignment_page.dart:113`, `note_money_currency_page.dart:115`, `autocomplete_settings_page.dart:194`, `developer_options_page.dart:113`, the hub and the guide pages | each builds `Scaffold` / `LoadingScaffold` + bar + `SafeArea` | a pane header in place of a bar per page | L | none | C |
| 13 | NAV`:93-105,495-498` | `push` and `_isOnTop` go through `Navigator.of(context)` | a nested navigator is honoured from inside a pane; callers outside it still reach the root one | L | behaviour | C |
| 14 | `lib/main.dart:882-884`; `SDK/packages/flutter/lib/src/widgets/navigator.dart:3822` | one `routeObserver` on the root; `assert(observer.navigator == null)` | the panel's own navigator cannot reuse that observer instance; the three `didPopNext` below would not fire in it | M | behaviour | C |
| 15 | P`calendar_settings_page.dart:101,119`; P`markdown_settings_page.dart:1355,2309`; P`guide_book_page.dart:108,139` | `didPopNext` re-reads settings, the vocabulary switch, the setup card | a re-read signal that is not a root route pop. Calendar settings also re-reads after its awaits (`:401,532,701`) | M | behaviour | C |
| 16 | 11 other `didPopNext`, e.g. P`optimized_note_editor_page.dart:423`, `optimized_folder_content_page.dart:934`, `all_notes_page.dart:158`, `calendar_page.dart:257`, `calendar_overview_page.dart:269`, `calendar_report_page.dart:272`, `calendar_checks_page.dart:219` | the main pages re-read settings when a route above pops (editor and calendar read; the rest by grep only) | with Settings in a panel over a live window nothing pops, so a change would not show | L | behaviour | C for editor and calendar, PL for the rest |
| 17 | P`settings_page.dart:93-151,268-271`; same shape in calendar settings, appearance, fasting | values copied into State at `initState`; each row does `setState` + `SettingsService` write | applies live, no Save. Two surfaces open at once hold separate copies | M | behaviour | C |
| 18 | `lib/bloc/app_settings/app_settings_bloc.dart` | holds only `localeCode` and `themeMode` | every other setting has no bloc; only Language and Theme reach the window by themselves. Label style publishes through `LabelAppearanceService` (P`settings_page.dart:321`) | — | none | C |
| 19 | `lib/main.dart:861-869` | `AppSettingsBloc` and `MarkdownBarBloc` provided above `MaterialApp` | a panel under the same app can read both | — | none | C |
| 20 | P`shortcut_editor_page.dart:1431-1455,582-583` | `_save` in the bar and an extended FAB, then `AppNavigator.pop`; no `PopScope` in any file of the area | the one settings page that saves instead of applying; closing the panel, or back today, drops edits silently | M | data | C |
| 21 | P`markdown_settings_page.dart:2383`; P`markdown_colors_page.dart:195`; P`shortcut_editor_page.dart:1449` | three settings FABs | §5.1: nothing on the bottom edge | S each | none | C |
| 22 | P`developer_options_page.dart:99` | locking runs `AppNavigator.pop(context, true)` | as a root pane there is no page beneath to pop to | S | behaviour | C |
| 23 | P`calendar_settings_page.dart:314`; P`calendar_appearance_page.dart:792`; P`fasting_settings_page.dart:197,214`; P`markdown_colors_page.dart:77,84` | bottom sheets opened from settings pages | panels or popovers from inside a panel; which navigator they land on depends on the presenter | M | none | C, landing PL |
| 24 | `lib/services/navigation_history_service.dart:106,189`; NAV`:521-1640` | settings pages are stamped and saved in the launch stack | a pane outside the root stack is not recorded; a stored stack that holds one still replays it as a full-screen page | M | behaviour | C for the stamp, PL for the replay |
| **3. Rows that mean nothing on a Mac** (none has a platform gate) | | | | | | |
| 25 | P`settings_page.dart:560-575` | "Vibrate on interactions like toggling switches" | no-op: the engine's handler has no haptic case (`SDK/engine/src/flutter/shell/platform/darwin/macos/framework/Source/FlutterEngine.mm:1588`) and the channel is optional, so no error. About 60 calls in 8 pages are harmless | S | none | C |
| 26 | P`settings_page.dart:342-357` | "Swipe from left edge to open the navigation menu when browsing folders" | gates the drawer's edge drag; no drawer from 700 pt | S | none | C |
| 27 | P`settings_page.dart:467-482` | the same for notes | same | S | none | C |
| 28 | P`settings_page.dart:448-466` → P`optimized_note_editor_page.dart:383-385` | "scroll to keep the cursor visible when the keyboard appears" | needs `viewInsets.bottom > 0`; with no on-screen keyboard it never runs | S | none | C in code, inset PL |
| 29 | P`settings_page.dart:633-651` → P`optimized_note_editor_page/state.dart:269-271` | "Show rendered markdown preview when the keyboard is hidden" | wrong: `_lastKeyboardVisible` stays false, so with both preview switches on a note always shows the preview. Off by default | S | behaviour | C in code, effect PL |
| 30 | P`settings_hub_page.dart:206-236,386-409` | Alert settings and Permissions rows always shown | the ARB itself says "Alarms and reminders only ring on Android for now" (`permissionsNoneNeededDesc`) | S | behaviour | C |
| 31 | P`markdown_settings_page.dart:1680-1687,1630` vs `PUB/hosted/pub.dev/material_ui-1.12.0/lib/src/reorderable_list.dart:417-470` | `ReorderableListView.builder` keeps default handles | on macOS the list overlays its own handle at `end: 8`, over the row's eye or lock; the drawn leading handle has no index, so it does nothing | S | behaviour | C in code, overlap PL |
| 32 | P`markdown_settings_page.dart:2218`; P`calendar_report_settings_page.dart:190` | `ReorderableDelayedDragStartListener` on the row | a press-and-hold drag with a mouse; the shortcut row also has an instant handle (`:2068`) | S | none | C |
| **4. The user's own shortcuts** | | | | | | |
| 33 | `lib/models/custom_markdown_shortcut.dart:184-243` | `id, label, iconCodePoint, beforeText, afterText, isDefault, isVisible, insertType, category, counters…` | no key-binding field; "shortcut" means a toolbar button. A binding stored here would enter the JSON the phone reads (§5.6) | — | data | C |
| 34 | `lib/services/markdown_bar_service.dart:261,275,290`; `lib/bloc/markdown_bar/markdown_bar_state.dart:21-25` | a list per bar profile: `profiles`, `activeProfileId`, `editingProfileId`, `currentShortcuts`; a note may override the bar | Format ▸ Your Shortcuts depends on the open note's bar; `currentShortcuts` follows the bar being edited while Settings is open | M | behaviour | C |
| 35 | `custom_markdown_shortcut.dart:251` | `localizedLabel(l10n)`; own ones keep `label`; own = `!isDefault` | menu titles and the filter exist; the category is a free-text group | — | none | C |
| 36 | W`modern_editor_wrapper.dart:337-345,1184` | the only format keys: B and I with ctrl and meta | the existing place for Format keys; nothing in the area handles keys | — | none | C |
| **5. Onboarding** | | | | | | |
| 37 | P`onboarding_page.dart:85-107` | one screen, two actions: Start fresh, Restore from backup | no phone-only step. Buttons are `double.infinity` × 56, so they span the window | S | none | C |
| 38 | P`onboarding_page.dart:112` | "You can open How to use ANTA from the menu at any time" | the menu is Help on a Mac | S | none | C |
| 39 | P`onboarding_page.dart:257` | `SystemNavigator.pop()` after a database restore | works: macOS terminates the app (`FlutterEngine.mm:1590`) | — | none | C |
| **6. The guides** | | | | | | |
| 40 | NAV`:944-1008`; P`guide_hub_page.dart:76-77`; P`calendar_guide_page.dart:34,57`; P`guide_book_page.dart:55` | hub → book → topic; "Try it" is a card in the topic page, not a page; the calendar practice lesson is a full page | Help needs a stack 3 deep. Also opened from W`app_drawer.dart:229`, the four calendar pages' ⋮ (`calendar_page.dart:443`, `calendar_overview_page.dart:323`, `calendar_checks_page.dart:650`, `calendar_report_page.dart:743`), W`sync_settings_sections.dart:221`, W`pairing_sheet.dart:162` | M | behaviour | C |
| 41 | W`guide_setup_card.dart:23`; NAV`:582-600`; W`calendar_guide_try_setup.dart:403`; W`calendar_guide_try_alerts.dart:364` | guide rows open sync settings (`goBack: true` searches the same navigator), calendar settings, permissions | Help to Settings crosses surfaces; `goBack` finds nothing if they have separate stacks | M | behaviour | C |
| 42 | W`calendar_guide_try_alerts.dart:211` | pushes `AlarmPage.preview` full screen | shows the ring screen, which the Mac may not have (O4) | S | behaviour | C |
| 43 | W`guide_two_phones.dart:24-90,190-260`; `lib/l10n/app_en.arb:16354,16708` | flip "Your phone" / the other one; an airplane toggle | reads as two phones on a Mac; one rect per card proved at 360×780 and 412×915 only. No maximum width | M | none | C |
| 44 | `lib/constants/guide_metrics.dart:210,226,232`; P`calendar_guide_practice_page.dart:298-424` | screen stage 668 high, editor stage 6 lines; the practice page is a phone calendar with a FAB (tap adds, long press opens templates) | stages teach the phone's bar, bottom panel and FAB, not §5.4's toolbar and day column | L | behaviour | C |
| 45 | `packages/re_editor/lib/src/_code_selection.dart:41-46`; ARB `notesGuideCoachListsNest`, `notesGuideCoachListsOutdent` | the line swipe accepts touch, stylus, unknown; the coach says "swipe it right or tap “{indentLine}”" | the named gesture does nothing with a mouse; the button named beside it does | S | behaviour | C |

**Also part of point 6:** the bar on a notes stage is the app's own `MarkdownBar`, above the note, which already matches §5.1.

### 7. Wording in `app_en.arb` (3,559 strings)

A regex count; overlaps counted once. **136 strings** name a touch gesture (123) or the ☰ / main menu (18). The word "drawer" appears in none; "pull" appears twice, neither as a gesture.

| Prefix | gesture | menu | union | three examples |
|---|---|---|---|---|
| `notesGuide*` | 51 (15 coach lines) | 2 | 53 | `notesGuideIntro` "Tap a page…", `notesGuideBasicsHoldTitle` "Hold to select several", `notesGuideListsNestBody` "…swipe the line…" |
| `calendarGuide*` | 36 (19 coach) | 5 | 39 | `calendarGuideIntro`, `calendarGuideTemplatesBody` "Press and hold +", `calendarGuideBackBody` "your phone's back gesture" |
| `syncGuide*` | 17 (15 coach) | 1 | 18 | `syncGuideCoachOfflineOff` "tap the plane in the bar", `syncGuideCoachEventOpen`, `syncGuidePairCodeBody` |
| `appGuide*` | 4 | 6 | 9 | `appGuideMenuLead` "The ☰ at the top left…", `appGuideBackupSelectionBody` "Hold to select", `appGuideIntro` |
| `guide*` | 0 | 1 | 1 | — |
| other | 15 | 3 | 16 | below |

- **Other, gestures:** `folderSwipe*` 2, `noteSwipe*` 2, `counter*` 3, `sync*` 2, `tapTo*` 2, and one each in `longPress*`, `markdown*`, `preview*`, `colorPicker*`. Examples: `tapToAddShortcut` "Tap the + button to add one", `counterEmptyState`, `syncManualIdle` "Syncs when you tap “Sync now”".
- **"phone":** 74 strings, 44 of them `syncGuide*`; outside the guides 12, e.g. `themeSettingsDesc` "Light, dark or follow the phone".
- **A place ("at the bottom", "top right"):** 30, all but one in the guides.
- **Dead string:** `longPressToChangeFormat` has no reader in `lib/`.

### Shared files

- `lib/services/app_navigator.dart`, `lib/services/navigation_history_service.dart`, `lib/main.dart` (observers, providers)
- `lib/l10n/app_en.arb`, `app_de.arb`, `app_ro.arb` and the generated localizations
- `lib/widgets/unified_app_bars.dart`, `lib/widgets/settings_section_list.dart` (area 2)
- `lib/constants/semantics_ids.dart` for new ids only; `lib/constants/guide_metrics.dart`
- `macos/Runner` or a menu-bar widget, for ⌘, and Help
- No need found for `pubspec.yaml`, `injection.dart` or a schema change

### Unknowns

- How far the extra drag handle covers the eye button (row 31), and whether row 29 shows as read: a run of the macOS build.
- Whether a snackbar raised in the panel also shows on the main window's scaffold: a run, or a widget test, once the panel exists.
- Whether the guide's stages should teach the Mac layout or stay a picture of the phone; whether a Mac hides rows 25–29 or shows them disabled: the owner.
- Whether categories and counters are Settings panes, list pages in the shell, or both. They are hub rows, §5.1 puts the calendar pages in the sidebar, and §8 lists both as undrawn surfaces: the owner.
- German and Romanian wording was not counted.

### Outside the area

- `sync_settings_page.dart:1816`, `database_settings_page.dart:826,929,1285` and `alarm_page.dart:273` use `SystemNavigator.pop()`, which quits the app on macOS (area 11, area 8).
- The browser's and the editor's re-reads (row 16) belong to those areas; the settings kit to area 2.
- `alertSound*` strings name the phone (area 8).

### Not reached

- The bodies of most `calendar_guide_try_*` and `guide_sync_try_*` stages, `guide_share_rows.dart` and `calendar_appearance_preview.dart`: grepped for navigation, platform and gestures, not read.
- `note_money_currency_page.dart` and `note_bar_assignment_page.dart`: chrome only, not whether they apply live.
- The individual rows of calendar appearance, autocomplete and developer options: titles only. The grep found no platform gate in them, but whether each acts on a Mac was not traced.
- Below the panes: categories, vocabularies, counters and templates may push further than the depth in rows 7–8.

The point that cost the most: point 2 (what each page takes for granted, with the re-reads behind it).

## Area 11 — Sync, sharing and platform services

**Area 11, sync, sharing, platform services.** On a signed build, own-space sync, pairing, storage and links read as working. Every file import fails for want of an entitlement. Exports reach only the share picker, un-anchored, with no save-to-disk path. Push, background checks and permissions are deliberate no-ops. A partner's changes do not arrive while the Mac sits open and idle.

Nothing was run: CONFIRMED means the source shows it. `lib/` is omitted from paths. FP = `PUB/file_picker_darwin-2.6.0/darwin/file_picker_darwin/Sources/file_picker_darwin/MacOSFilePickerHandler.swift`; ENG = `SDK/engine/src/flutter/shell/platform/darwin/macos/framework/Source/FlutterEngine.mm`.

| # | file:line | What is there | What §5 needs there | Effort | Risk | Status |
|---|---|---|---|---|---|---|
| **Files** | | | | | | |
| 1 | `macos/Runner/{DebugProfile,DebugProfileSigned,Release,ReleaseSigned}.entitlements`; FP:286–335 | No `files.*` key; the plugin answers `ENTITLEMENT_NOT_FOUND` before opening a panel | `files.user-selected.read-only` for import, `read-write` for a save panel, in all four | S | behaviour | CONFIRMED |
| 2 | `pages/optimized_folder_content_page.dart:3206` | `_pickAndImport`: `FilePicker.pickFile(custom, zip/json/md/txt)`, no try | Import… today: uncaught `PlatformException`, nothing shown. Needs row 1 and a catch | S | behaviour | CONFIRMED |
| 3 | same `:3206–3235`, called at `:1515, 1661` | Private to the page State; the target is `widget.folderId`; a non-zip at the root gives `importFileError` | A File command needs an entry outside the page and a current folder. The bloc events (`ImportFileRequested`, `ImportArchiveRequested`) are already page-free | M | behaviour | CONFIRMED |
| 4 | `pages/database_settings_page.dart:704–707` | `_importDatabase`: `pickFile(any)` outside any try | Same silent failure. The flow after it (name, `DatabaseImportDialog`) needs only a path | S | behaviour | CONFIRMED |
| 5 | `pages/onboarding_page.dart:152` | `pickFile(any)` in a try; shows `importFailed` | Restore on first run always fails today; needs row 1 | S | behaviour | CONFIRMED |
| 6 | `services/backup_service.dart:103–200` | Only `readBackupFile`, `validate…`, `importFrom…`; no export method. `l10n.exportBackup` has no caller | JSON restore exists only in onboarding. Getting data out means the database snapshot or a zip | — | none | CONFIRMED |
| 7 | `services/import_export_service.dart:644–650` | `SharePlus.instance.share(ShareParams(files: [XFile(…)]))` | macOS shows `NSSharingServicePicker`. It shares files in the container and needs no files key as read | — | none | PLAUSIBLE |
| 8 | same `:644`; `PUB/share_plus-13.3.1/macos/share_plus/Sources/share_plus/SharePlusMacosPlugin.swift:52–66` | No `sharePositionOrigin`; the plugin defaults to a 0×0 rect at 0,0 | Not required (no throw), but the picker is not anchored to its button. No rect exists in `shareExport` or the bloc events; a menu command has no anchor of its own | M | behaviour | CONFIRMED; where it lands PLAUSIBLE |
| 9 | whole `lib` | No `saveFile` call | Export… to a chosen folder does not exist; the picker offers only the system's share services. Needs `read-write` and a branch inside `shareExport` | M | behaviour | CONFIRMED |
| 10 | `bloc/import_export/import_export_bloc.dart:38, 65, 96, 123, 153` | Success is emitted after `shareExport`, which discards the `ShareResult` | A dismissed picker still reports success ("exported") on every platform | S | behaviour | CONFIRMED |
| 11 | `import_export_service.dart:661–671, 684` (the 8 platform hits) | macOS takes the `=> true` arm; `_shareReleased` is false | Correct: the temp file stays for the 24 h launch sweep. A Mac left running does not sweep | — | none | CONFIRMED |
| 12 | `optimized_folder_content_page.dart:1269, 2290`; `optimized_note_editor_page/note_actions.dart:240`; `widgets/note_row.dart:446`; `widgets/folder_row.dart:358` | 5 dispatches of `Export{Items,Folder,Note}Requested(share: true)` | Send a Copy… can dispatch the same events. The note path first asks a format and flushes the open note (`note_actions.dart:234–240`), so the command must reach the live editor | M | behaviour | CONFIRMED |
| 13 | `controllers/calendar_export_controller.dart:30–47`; callers `calendar_page.dart:441`, `calendar_overview_page/loading.dart:215`, `calendar_report_page.dart:302, 999`, `calendar_checks_page.dart:446` | One controller per page; it takes the bloc's loaded `allEvents`; the page's listener shows the snackbar | Export Events… with no calendar open has neither events nor a listener | M | behaviour | CONFIRMED |
| 14 | `services/database_manager.dart:992–994` | `snapshotForShare` lists `getTemporaryDirectory()` outside its try | On macOS that is `Caches/<bundle id>`, which path_provider does not create for this call. If absent, Share database shows `shareError` | S | behaviour | PLAUSIBLE |
| 15 | `database_settings_page.dart:1130` (3 branches); label `:958` | `Process.run('open', [directory])`, exit code ignored | macOS arm; a sandbox refusal would be silent. Label reads "Open Folder" | S | behaviour | PLAUSIBLE |
| 16 | `database_settings_page.dart:826, 929, 1285`; `sync_settings_page.dart:1816`; `onboarding_page.dart:257` | `onAction: () => SystemNavigator.pop()` after rename, switch, delete, download, restore | Works: ENG:1590 calls `terminate:`. The app does not reopen; the text says restart, the button "Exit App" | S | behaviour | CONFIRMED |
| **Data** | | | | | | |
| 17 | `database_manager.dart:147, 315`; `database/database.dart:331, 466` | `getApplicationDocumentsDirectory()` + `gym_notes` | The container's Documents under the sandbox; `device_id` sits beside the databases. Dropping the sandbox or changing the bundle id would orphan both | — | data | CONFIRMED (code); container path PLAUSIBLE |
| 18 | `database_manager.dart:80`; `PUB/shared_preferences_foundation-2.6.2` | `SharedPreferences` → `UserDefaults.standard` | The active database name and device-state stamps live there, in the same container | — | data | CONFIRMED |
| 19 | `database/database.dart:733` | `if (… \|\| !Platform.isAndroid) return;` | macOS keeps SQLite's default temp directory; large sorts inside the sandbox untested | — | none | PLAUSIBLE |
| **Sync over hours** | | | | | | |
| 20 | `services/sync_availability.dart:25`; `firebase_bootstrap.dart:21` | `isMacOS` counts as able to sign in | The gate is true even on a build without the keychain group: sign-in is offered and fails there, never "unavailable" | S | behaviour | CONFIRMED (gate) |
| 21 | `services/sync/sync_engine.dart:240–249, 2116–2120` | Push 30 s after the last edit, at most 3 min; back-off 30 s–10 min | Plain Dart timers; work while the app is open | — | none | CONFIRMED |
| 22 | `firestore_sync_gateway.dart:694`; `sync_engine.dart:2036` | `snapshots()` on the space document while in front | Own-account changes from the phone arrive live | — | none | CONFIRMED |
| 23 | `sync_engine.dart:277–284, 1446–1452`; `sync_shared_reader.dart:108` | The shared read is a poll, "nothing signals a partner's change", skipped in drain-only runs; no periodic timer | An open, idle Mac gets nothing from the partner until a resume, an own-space signal, Sync now or opening Sharing. Needs a foreground trigger | M | behaviour | CONFIRMED |
| 24 | ENG:1700–1712; `sync_lifecycle_bridge.dart:44–56` | Fully covered or minimised → `hidden`; uncovered but not focused → `inactive`, not `resumed` | Each cover drains and drops the signal. An uncovered, unfocused window stays "away" and stale until clicked | S | behaviour | CONFIRMED |
| 25 | `sync_engine.dart:275, 2011` | The 24 h full pull is judged only on start or resume | A Mac never hidden for days never makes it | S | behaviour | CONFIRMED |
| 26 | `macos/Runner/AppDelegate.swift:6–8`; `sync_engine.dart:1118` | Closing the last window terminates; the drain hangs on `hidden`/`paused` | ⌘Q or ⌘W can leave up to 30 s (3 min while typing) of edits unsent. They stay in the outbox and go at the next launch | M | behaviour | CONFIRMED (no exit handler); timing PLAUSIBLE |
| 27 | `main.dart:753, 759` | `paused` / `detached` branches | Never reached on macOS. The shared-refresh port is Android-only (`shared_refresh_app.dart:64`), so nothing is lost there | — | none | CONFIRMED |
| **Background and push** | | | | | | |
| 28 | `shared_refresh_scheduler.dart:18`; `shared_refresh_entry.dart:32, 49, 96`; `core/di/injection.dart:319–325` | Android only → `NoOpSharedRefreshScheduler`, no memory | No check with the app closed. The native plugin registers (`macos/Flutter/GeneratedPluginRegistrant.swift`) but Dart never calls it | — | none | CONFIRMED |
| 29 | `PUB/workmanager_apple-0.9.11/macos/workmanager_apple/Sources/workmanager_apple/MacOSActivityScheduler.swift:7–12` | `NSBackgroundActivityScheduler`, "only fires while the app process is alive"; runs a headless engine | Binding it would give nothing when closed, and a second isolate on the database when open | — | data | CONFIRMED |
| 30 | `injection.dart:595–618` (`_registerPush`), `:708–714` | Not Android → `NoOpPushAddressSource`, `NoOpPushRelay` | No push in. `PushReceiver`, `PushRegistry` and the hide flush at `:635` are not registered on macOS | — | none | CONFIRMED |
| 31 | `sync_pusher.dart:87–92` | `relay.address == null` → return | A Mac edit to a shared row does not wake the partner's phone; it waits for its own check or resume | M | behaviour | CONFIRMED |
| 32 | `PUB/firebase_messaging-17.1.0/macos/firebase_messaging/Sources/firebase_messaging/FLTFirebaseMessagingPlugin.m:398–416, 529–530, 550–564` | The native side still proxies the app delegate and takes the notification-centre delegate. APNs registration is skipped: `FirebaseMessagingAutoInitEnabled` is false in `Info.plist` | Constrains native `AppDelegate` code and any macOS notifications. Push would need the APNs entitlement (`aps-environment`), an APNs key and Dart bindings | L | behaviour | CONFIRMED (plugin); needs PLAUSIBLE |
| 33 | `push/push_messaging.dart:143` | `!Platform.isAndroid` return | Unreached on macOS | — | none | CONFIRMED |
| 34 | `widgets/shared_event_sheet.dart:590`; `models/sync_guide_content.dart:356` | Off Android the text is "Your alerts follow what this phone last received" | True in substance, but says "phone" on a Mac | S | none | CONFIRMED |
| **Surfaces** | | | | | | |
| 35 | `pages/sync_settings_page.dart:202–206`, `sharing_page.dart:324–328`, `permissions_page.dart:66–71`, `database_settings_page.dart:187` | Each builds its own `Scaffold` + `SettingsAppBar`; the first two also a search field | A pane needs the body without the bar. Sync: Account, Sync, Pairing, Privacy, Held back, Deletion. Sharing: You share, Theirs, Look, Alerts, Pairing. Databases: list, details, actions, danger | M | behaviour | CONFIRMED |
| 36 | `sync_settings_page.dart:193–197` | `PopScope(canPop: !busy)` holds the page during a bind, stop or delete | A pane switch or closing Settings is not a pop; the hold needs an equivalent, or a second bloc overlaps the step | M | data | CONFIRMED |
| 37 | `sync_settings_page.dart:2092–2110`; `sharing_page.dart:580–584, 1013–1046` | Sharing is a raw push carrying the parent's `PairingBloc`; it leaves by `pop`/`removeRoute` and tracks its routes via `routePushedBy` | Sharing as a sub-pane needs another way out and another way to close its own sheets | M | behaviour | CONFIRMED |
| 38 | `services/app_navigator.dart:505, 556, 569, 582–660`; `share_notice_listener.dart:432–462, 693–722` | View, `isTopPage` and `servesSharingRequest` find Sync & sharing by route stamp in one stack. A notice waits unless all above the page are closable `ModalBottomSheetRoute`s | With settings as panes or sheets as panels: no stamped route to go back to, and an open panel blocks notices | L | behaviour | CONFIRMED |
| 39 | `sync_settings_page.dart:2110–2130`; `share_folders_sheets.dart:506–513` | A partner's event opens in the calendar; a partner's folder via `navigator.context` | These leave Settings for the main columns and need a route from pane to main window | M | behaviour | CONFIRMED |
| 40 | `share_list_frame.dart:126` (My events, Partner's events, My folders, Partner's folders); `shared_categories_sheet.dart:93` | 5 `showModalBottomSheet`, fixed-height, drag on, unguarded: changes write at once | Panels through the presenter; no guard to carry over | M | none | CONFIRMED |
| 41 | `sync_space_picker_sheet.dart:35`; `category_picker_sheet.dart:184` (from `sharing_page.dart:907`); `shared_category_sheet.dart:84` | Max-height sheets, no `PopScope`. The space picker has `enableDrag: false` and returns a `SyncEvent`; the category picker returns a set | Panel or popover; a dismissal must still return null (`BindFlowDismissed`) | M | behaviour | CONFIRMED |
| 42 | `pairing_sheet.dart:24, 73–94, 162, 196` | A typed 8-character code, copy, text share. No camera. Unguarded; closes itself on pairing, even under the guide page it opens | No device permission needed. Self-close uses `ModalRoute`. Its share calls `SharePlus` directly (text, not an export) and is un-anchored | S | behaviour | CONFIRMED |
| 43 | `share_settings_sections.dart:142` | `showFormMenu`, anchored to its row | Stays a menu | — | none | CONFIRMED |
| **Permissions and links** | | | | | | |
| 44 | `injection.dart:229`; `permission_gateway.dart:21–45`; `permissions_page.dart:84–88`; `settings_hub_page.dart:407` | `NoOpPermissionGateway`, `supported => const []` | The page shows only "Nothing to allow … only ring on Android for now". The launch prompt never shows. The pane is empty unless O4 adds notifications | S | none | CONFIRMED |
| 45 | `optimized_note_editor_page/taps.dart:101` | The only `launchUrl` in `lib` and `packages/` | Works through `NSWorkspace.open`; no entitlement needed as read | — | none | CONFIRMED (code) |

**`injection.dart` bindings, alerts aside.** Real on macOS when Firebase is up: `AuthService`, `PairingGateway` (not wrapped by push), `SyncGateway`, `SyncSpaceService`. No-op: `PermissionGateway` (:229), `SharedRefreshScheduler` (:319), `PushAddressSource` and `PushRelay` (:708). `:416` runs only in the closed-app isolate.

**Shared files**
- The four `macos/Runner/*.entitlements`; `AppDelegate.swift` (quit, close).
- `lib/core/di/injection.dart`, `lib/main.dart` (exit, lifecycle), `lib/services/app_navigator.dart`.
- `lib/services/import_export_service.dart` and the `ImportExportBloc` events (anchor, save).
- The three ARBs ("phone", "Exit App", permissions text, menu titles).
- `pubspec.yaml`: none seen; `file_picker` already has `saveFile`.

**Unknowns**
- Where the picker lands with an empty rect, and which services it lists: a device run.
- Whether `open <container folder>` works from the sandbox: a run of the database page.
- Whether `Caches/<bundle id>` exists before the first export: a fresh-container run.
- Whether a drain can finish between ⌘Q and exit, and what sleep and wake deliver: a signed two-device run.
- Whether the free Apple team can carry the push entitlement: the developer portal or the owner.
- Whether Send a Copy… means the share picker, a save panel or both: the owner.

**Outside the area**
- Only `paused`, `inactive` and `detached` flush in `optimized_note_editor_page.dart:327` and `main.dart:733`. A ⌘Q from a focused window may skip the editor's debounced save; the editor auditor should check.
- `MainMenu.xib` still has the template's unconnected "Preferences…" item with ⌘,.

**Not reached**
- `share_service.dart`, `pairing_service.dart`, `sync_space_service.dart`, `account_closer.dart` and the pairing, share and sync blocs: searched or seen through callers, not read through.
- `database_replacing.dart`, `user_avatar.dart`, `permission_tile.dart`: only searched.
- `google_sign_in_ios` 6.4.0: only that it needs a presenting window. Which window it picks matters if Settings gets its own.

Most costly point: 4, sync over hours (engine triggers against the macOS lifecycle in the engine source).

## Area 12 — Tests and QA

**Area 12, tests and QA harness.** The phone is well pinned, but about 1,900 declared widget tests run at Flutter's default 800 × 600, so a width-only switch at 700 moves them to the columns. The goldens and the harness have no wide, macOS, mouse or window lever.

Counts are static: `testWidgets(` declarations, so loops multiply them. Nothing was run. "Pattern" means a grep, so counts by pattern are approximate.

| # | file:line | what is there | what the question needs there | effort | risk | status |
|---|---|---|---|---|---|---|
| **1** | | **Golden matrix** | | | | |
| 1 | `test/goldens/support/golden_matrix.dart:36` | `const goldenCells = [` 360×780 light en 1.0; 360×780 dark de 2.0; 412×915 light ro 1.3 | A separate wide list. Appending here adds a cell to every suite that loops the whole list | S | none | CONFIRMED |
| 2 | `test/goldens/series_plot_golden_test.dart:258`, `chart_page_golden_test.dart:321,355`, `chart_setup_golden_test.dart:70` | `goldenCells.where((cell) => cell.size.width == 360)`, `.take(2)`, `goldenCells[1]` | Cells are picked by position and width; reordering or inserting changes what these draw | S | behaviour | CONFIRMED |
| 3 | `golden_matrix.dart:8` | `GoldenCell` holds dark, locale, textScale, size | No platform or density field; a file name cannot tell a Mac cell from a phone one except by size | S | none | CONFIRMED |
| 4 | `golden_matrix.dart:69,79` | `goldenApp`, `goldenPushedApp` build their own `MaterialApp` | A shell mounted in `main.dart` is not in any golden; wide goldens need a third wrapper | S | none | CONFIRMED |
| 5 | `test/goldens/support/golden_fonts.dart:8,36` | Roboto and MaterialIcons from the SDK cache | No San Francisco stand-in. On macOS typography names `.AppleSystemUIFont` (`PUB/material_ui` `lib/src/typography.dart:1228`), so a macOS golden needs that family registered or draws boxes | S | none | CONFIRMED (the boxes: PLAUSIBLE) |
| 6 | `lib/constants/app_theme.dart:155,173` | `static final ThemeData _light = _themeFor(lightScheme);` no `platform:` | The theme takes its platform at first use, once per process; a later override in the same test file does not change it | S | behaviour | CONFIRMED by reading |
| 7 | `test/goldens/support/tolerant_comparator.dart` (`maxChangedFraction = 0.001`) | "0.1 % is 281 px of a 360 × 780 cell" | At 1280 × 800 the same share is 1,024 px, 3.6 times looser in absolute terms: a lost word can pass | S | behaviour | CONFIRMED (arithmetic) |
| 8 | `test/goldens/images/` | 119 PNG, 3.9 MB: 91 at 360×780, 28 at 412×915 | 13 golden suites. One wide cell each for the 9 original surfaces is 9 files; each has 3.6 times the pixels | M | none | CONFIRMED |
| 9 | `test/goldens/calendar_page_golden_test.dart:180` | `tester.getRect(find.byType(FloatingActionButton))` | Geometry assert on the FAB; a wide cell in this loop would find none | S | none | CONFIRMED |
| **2** | | **Widths** | | | | |
| 10 | `SDK/packages/flutter_test/lib/src/binding.dart:99` | `_kDefaultTestViewportSize = Size(800.0, 600.0)` | The default is above 700 | – | behaviour | CONFIRMED |
| 11 | 115 of 325 widget-test files: `all_notes_page_test.dart`, `search_page_test.dart`, `optimized_folder_content_page_parents_test.dart` (all `test/widgets/`) | no size set, directly or through a support file; 916 tests | Need a phone width, or a shell that does not key on width alone | M | behaviour | CONFIRMED |
| 12 | 31 further files, 994 tests: `test/widgets/optimized_note_editor_page_test.dart` (193 of 194), `optimized_folder_content_page_test.dart` (123 of 131) | size set only inside some tests | The browser's and editor's main suites run at 800 today | M | behaviour | CONFIRMED (a size set through a local helper is counted as unset) |
| 13 | 56 files, 1,502 tests: `settings_hub_page_test.dart:123`, `app_drawer_test.dart:121`, `browser_partner_rows_test.dart:238` | `Size(1000, 2400)`, `Size(1000, 2400)`, `Size(1080, 2400)` at ratio 1.0 | These files name a width ≥ 700 somewhere, some of them for only a few tests; tall wide surfaces are used to avoid scrolling | M | behaviour | CONFIRMED (upper bound; overlaps row 12) |
| 14 | `test/widgets/support/overview_view_robot.dart:28`, `overview_options_robot.dart:28`, `fasting_style_robot.dart:46`, `fasting_schedule_robot.dart:46` | `defaultSurface = Size(800, 4400)`, 800, 800, 1200 | Four robots default wide; their callers inherit it | S | behaviour | CONFIRMED |
| 15 | `tester.view.physicalSize`: 307 matches in 185 files; `setSurfaceSize`: 1 file (`note_search_bar_test.dart:208`) | set by hand per file; 28 widget robots set it too | No shared width helper exists; a width-class test has no single lever | S | none | CONFIRMED |
| 16 | `test/widgets/alarm_page_test.dart:1546`, `calendar_check_rule_sheet_test.dart:1835,1836` | `const landscape = Size(780, 360)` | A landscape phone is ≥ 700 wide. No orientation lock found in `lib/` or the Android manifest. "Under 700" and §5.6's "every size it has today" conflict here | S | behaviour | CONFIRMED |
| 17 | `test/widgets/app_navigator_calendar_switch_test.dart:75`, `test/services/app_navigator_restore_test.dart:94` | `home: const Scaffold(body: Text('root'))` | Navigation and restore are proven without a shell; they go on passing and say nothing about columns | M | behaviour | CONFIRMED |
| 18 | `test/widgets/keyboard_inset_wiring_test.dart` (first test) | regex `builder:\s*\(context, child\)\s*=>\s*KeyboardInsetGuard\(` over `lib/main.dart` | Goes red if the shell is mounted in `MaterialApp.builder` above or in place of the guard | S | none | CONFIRMED |
| 19 | `test/widgets/onboarding_complete_wiring_test.dart:12`; 58 test files read files as text | "No test pumps the app root" | The root, where a shell would mount, is covered by text match only | S | none | CONFIRMED |
| 20 | 108 test files name `RowMetrics.`, `FormMetrics.` or `AppBarMetrics.` | e.g. `optimized_folder_content_page_test.dart:1646` | They read the constants. If those become width- or platform-dependent, the tests need a context (O3) | M | behaviour | CONFIRMED |
| **3** | | **Platform** | | | | |
| 21 | `SDK/packages/flutter/lib/src/foundation/_platform_io.dart:31` | `FLUTTER_TEST` → `TargetPlatform.android` | On a Mac host the suite runs as Android; macOS must be asked for | – | none | CONFIRMED |
| 22 | `debugDefaultTargetPlatformOverride`: 34 matches, 13 files; `TargetPlatformVariant`: 9 matches, 4 files | `test/re_editor/semantics_actions_test.dart:125`, `test/widgets/modern_editor_wrapper_format_shortcuts_test.dart:192`, `test/services/window_insets_resync_test.dart:42` | macOS cases exist for editor, export, insets and the material scope; none for a page or the shell | M | none | CONFIRMED |
| 23 | `lib/services/sync_availability.dart:25`, `lib/pages/database_settings_page.dart:1130` | `Platform.isMacOS` | `dart:io` branches ignore the override: they follow the host, so differ between the Mac and Windows | S | behaviour | CONFIRMED |
| **4** | | **Phone structure pinned** (tests / files, by pattern) | | | | |
| 24 | Drawer, 26 / 3: `app_drawer_test.dart`, `settings_navigation_contract_test.dart`, `optimized_folder_content_page_test.dart:774` | `find.byType(AppDrawer)` | Must stay green; all three files use wide surfaces in places | S | behaviour | CONFIRMED |
| 25 | Long press, 50 / 12: `alerts_page_test.dart:792`, `optimized_folder_content_page_test.dart:404`, `test/re_editor/selection_toolbar_test.dart:121` | `tester.longPress(...)` | Stay; right-click needs twins | M | none | CONFIRMED |
| 26 | FAB, 15 / 8: `calendar_add_fab_test.dart`, `test/pages/markdown_colors_page_test.dart:72`, `test/pages/shortcut_editor_list_continuation_test.dart:143` | `find.byType(FloatingActionButton)` | `calendar_add_fab_test.dart` (19 tests) sets no size | S | behaviour | CONFIRMED |
| 27 | Bottom bar: `BottomAppBar`/`bottomBar`, 17 matches in 2 files: `optimized_folder_content_page_test.dart:1646,1680,1693` | `RowMetrics.bottomBarHeight` | Pins the bar that becomes toolbar buttons | S | behaviour | CONFIRMED |
| 28 | Back, 80 / 44: `test/pages/markdown_settings_page_test.dart:410`, `app_drawer_test.dart:186`, `sync_section_test.dart:1639` | `handlePopRoute()`, `SemanticsIds.navBack` | Pins the page stack; a column has nothing to pop | M | behaviour | CONFIRMED |
| 29 | Drags, 90 / 39; about 22 / 14 on a sheet or handle: `quick_alarm_sheet_test.dart:348`, `alert_offset_sheet_test.dart:175`, `event_description_sheet_test.dart:286` | `'a fling on the handle'` | Stay; a centred panel has no handle and needs its own dismissal and guard tests | M | behaviour | CONFIRMED |
| 30 | `PointerDeviceKind`: 2 files, `test/re_editor/tap_interceptor_desktop_test.dart:61`, `line_swipe_test.dart:130` | mouse and stylus in the editor fork only | No secondary-button test and no mouse test of an app surface | M | none | CONFIRMED |
| **5** | | **QA harness on macOS** | | | | |
| 31 | `tool/qa/src/macos_device.dart` (`launchApp`, `nativeDriver => null`) | starts `ANTA.app`, talks to the agent over the VM service | Agent only; no native input or capture | – | none | CONFIRMED |
| 32 | `tool/qa/qa.dart:1563,5872,6025` | `boot`, `build`, `install` refuse macOS | `run -d macos` builds; `pass` has no platform refusal that I found | – | none | CONFIRMED (a green Mac `pass`: PLAUSIBLE) |
| 33 | `test_driver/qa_agent.dart:736,742,823` | `tapAt`, `startGesture`, `timedDragFrom` without a kind | Every input is a touch. Mouse-only faults (drag scrolling, hover, row swipes) stay invisible | M | behaviour | CONFIRMED |
| 34 | `tool/qa/src/agent_protocol.dart` (`AgentOps`) | tap, longpress, swipe, drag, type, key, … | No hover, secondary click, double click, modified click, wheel or resize op. Needs protocol, agent, client and verb together | M | none | CONFIRMED |
| 35 | `qa_agent.dart:1108,1142` | `_chord`, e.g. `meta+z` | Key chords exist, as simulated Flutter key events; a native menu's shortcut is probably not reached | S | behaviour | CONFIRMED (the menu: PLAUSIBLE) |
| 36 | `qa_agent.dart:1200` | screenshot of `_renderView` | The title bar, window buttons, menu bar and native dialogs are in neither shot nor dump | M | none | CONFIRMED |
| 37 | `qa_agent.dart:244,252` | `renderViews.first` | With Settings in a second window, dump, shot and size see only one view | M | behaviour | CONFIRMED |
| 38 | `qa_agent.dart:1131` | `_back()` pops the first `Navigator` | With a navigator per column, `key back` pops the root, not the column. 102 flow files use `key`, mostly `back` | S | behaviour | CONFIRMED |
| 39 | `macos/Runner/Base.lproj/MainMenu.xib:335`, `MainFlutterWindow.swift` | content 800 × 600, no autosave name or minimum size | The Mac build already opens above 700; a phone flow on macOS would meet the columns. No verb sets the size; a remembered frame would make passes depend on the last run | S | behaviour | CONFIRMED |
| 40 | Touch-shaped verbs in 142 flows: `longpress` 18 lines / 13 files, `drag` 3 / 2, `swipe` 1 / 1, `scroll-to` 278 / 99 | `calendar/11_tier1_sheets.txt:57`, `calendar/29_categories_page.txt:53`, `calendar/23_overview_list.txt:153` | The swipe is `--via native` with raw coordinates, so it is refused on macOS. `browser/02_reorder.txt:33` also drags by raw pixels | M | none | CONFIRMED |
| 41 | `tool/qa/flows/calendar/_prelude.txt`; `nav-menu` in 76 flow files, `nav-back` in 21, `create-note` in 16 | `tap id:nav-menu`, `wait id:drawer-calendar` | Most flows enter through the drawer; Mac flows need their own suite and prelude | L | none | CONFIRMED |
| 42 | `tool/qa/src/suite.dart:95`; `test/qa/flows_lint_test.dart:223` | manifest keys: fixture, reseed, shard, settings, prelude, flow_ceiling; `_actingVerbs` | No platform or window key, so nothing keeps a Mac suite off a phone guest. A new verb missing from `_actingVerbs` escapes the target lint | S | none | CONFIRMED |
| 43 | `lib/core/qa/qa_bootstrap.dart:237,245`; `lib/core/qa/qa_overrides.dart` | `if (!Platform.isAndroid) return const [];`; only the text scale is overridden | Real Mac alerts (O4) would not be cleared by a QA reset; no override for a width class | S | behaviour | CONFIRMED |
| **6** | | **SemanticsIds** | | | | |
| 44 | `lib/constants/semantics_ids.dart` | about 1,093 ids (907 fixed, the rest built): check 91, chart 85, report 81, category 61, overview 48, calendar 47, sharing 47, filter 40, event 38, vocabulary 38, agenda 34, drawer 16 | New ids may be added, none renamed. `test/constants/semantics_ids_checks_test.dart:96` tests uniqueness for the checks ids only | S | none | CONFIRMED |
| 45 | `lib/widgets/leading_nav_pair.dart:73,89`, `folder_sliver_app_bar.dart:232`, `unified_app_bars.dart:489`; `tool/qa/src/target.dart` (`_pick`) | one id per role; two visible matches fail as "ambiguous" | Twice on screen with a list beside its detail: `nav-back`, `nav-menu`. Possible: `browser-row-*` (folder and note rows), `search-field`, `drawer-*` if the sidebar reuses them beside a drawer. `folder-more` and `editor-more` are distinct | M | behaviour | CONFIRMED (which ones repeat: PLAUSIBLE, depends on the shell) |

**7. Cost, from the docs**
- `verify` §3: some 20,000 tests, 11–12 min on Windows, run there in eight chunks under a 600 s cap. `docs/guide-hub-roadmap.md:1082` records 4:14 for 15,102 tests. I found no current Mac time.
- Goldens: 27 took 7.8 s (`docs/qa-pass-rework.md:92`), about 0.3 s each. By pixel count a 1280 × 800 cell may cost about 1 s, so 9–26 wide images is roughly 10–30 s (estimate). A compact window under 700 adds about a phone cell's cost.
- §5.3's sizes add no images by themselves, only asserts, if one wide cell per surface carries them.
- Rerunning all 1,900 default-width tests at a second width would add about a tenth to the suite, by count.
- Calendar pass on one guest: about 6.6 min at 26 flows; it has 48 now. No Mac pass time is recorded.

**Shared files**
- `test/goldens/support/golden_matrix.dart`, `golden_fonts.dart`, `tolerant_comparator.dart`, and `test/goldens/images/`
- `lib/constants/semantics_ids.dart`, `lib/constants/app_theme.dart`, the metric classes, `lib/main.dart` (text-pinned)
- `tool/qa/qa.dart`, `tool/qa/src/agent_protocol.dart`, `agent_client.dart`, `suite.dart`, `test_driver/qa_agent.dart`, `test/qa/flows_lint_test.dart`
- `macos/Runner/MainFlutterWindow.swift`, `MainMenu.xib`
- No need seen for `pubspec.yaml`, the ARBs or `injection.dart` from this area alone

**Unknowns**
- How many of the 1,900 tests would really change: only those where the pumped widget itself reads the width class. Decided by where the shell mounts, then one suite run.
- Whether phones in landscape and tablets keep the phone layout (row 16): the owner.
- Whether a saved suite passes on macOS today: `qa pass browser -d macos`.
- Whether simulated chords reach a `PlatformMenuBar` item, and the order of `renderViews` with two windows: a Mac run.
- Whether Mac-font goldens match on Windows, which has no San Francisco: a run on both hosts, or a stand-in font.

**Outside the area**
- 31 lines in `lib/pages` and `lib/widgets` read the window's width through `MediaQuery`; inside a column that is the wrong width.

**Not reached**
- `tool/qa/perf/` and `tool/qa/fixtures/` were only listed; the flows were counted by pattern, not read one by one.
- `lib/widgets/debug_overlays.dart` was skimmed: no platform branch or window-size read found.
- Drag and long-press tests were not checked for the width each runs at.

Point 2 (widths) cost the most.
