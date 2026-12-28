# The Mac layout: how a page joins it

Reference, not rules. The seam of the macOS port (W1) as a surface uses it; the decisions D1–D46 and their reasons are in `docs/macos-seam.md` §3, the program in `docs/macos-program.md`. Names, not line numbers: grep the symbol.

## The gate

- `MacLayout.active` (`lib/core/mac_layout.dart`) is the only test for the Mac layout: true on the macOS build unless `ANTA_PHONE_LAYOUT=1`, settled once by `main`. Never `Platform.isMacOS`, never `defaultTargetPlatform`, for layout.
- With it false nothing differs — every route, flag, size, string and id. That is the seam's first must-not-change and every surface's.
- Sizes: `ShellMetrics` (`lib/constants/shell_metrics.dart`) — sidebar zone 240, list column 300, the sidebar folds under 1000, window at least 700 × 480, panel 480, dialog at most 400, a message at most 480. `FormMetrics`, `RowMetrics` and `AppBarMetrics` take their Mac values by themselves (`docs/macos-seam-sizes.md`), so a surface that reads them by name needs no branch.

## Where a page lands

- Pages open through `AppNavigator.toX` only. Each ends in `AppNavigator.push(context, page, destination:, kind:)`, which is `shell?.place(…) ?? Navigator.push(…)`: seated by the shell on the Mac, a route on the phone.
- A page is seated when its `NavDestinationKind` — or its `UnstampedPage`, for a page with no destination — has an entry in `shellPlaces` (`lib/services/shell_controller.dart`). The entry is a `PlaceRule`, `PagePlace Function(ShellColumn? from)`: `root`; `section` (a sidebar row, the whole content area); `sectionList` (a section with a list column and a detail beside it); `detail` (replaces the detail column's first page); `deeper` (stacked over the page that asked). No entry: a route over the whole window, as on the phone.
- A rule gives from no column (`from == null`: the launch replay, a menu command) what the live road gave — `last_location_stack` v1 cannot tell a section from a page stacked over Root.
- The notes lists sit in the list column: Root's browser (`showRoot`; it has no destination), All notes and Recent (`_sectionList`) and a folder (`_folder`: a section from no column, `deeper` from the list). A rule sees no folder, so `AppNavigator.toFolder` chooses the asking column: none for a folder of the sidebar's two levels (`ShellMetrics.sidebarFolderLevels`), the list for one below them. A folder that already lies in the column is gone back to, never copied. A deep folder asked for where no notes list is comes with its road in one move (`ShellController.placeRoad`: its sidebar-level folder as the section, the folders between over it), so a folder is never in the detail (W2's N15).
- A folder ask reads the folder's level before it places, and counts at its click: the newest wins whatever order the reads end in, the launch replay stands down for it (`_navigationFingerprint`), and one that finds the window changed meanwhile is dropped.
- `push`'s future completes when the page leaves its column, with the result it left with, as a route's does.
- A `toX` to a place whose page is in its column already never mounts the new one: that page stays, or comes back from under the others. What the new one carries beyond its place (a heading to scroll to) is for the live page to take, by `ColumnSeat.whenAskedAgain(heard)`: called with the widget that was asked for once the page is on top, and never for an ask that was refused or dropped. A section asked for again as one tells its page nothing; there what is new goes to the live page first (as `pendingReportLook` does).
- The sidebar's rows and the drawer's are one list, `AppPlace` (`lib/widgets/app_places.dart`): a new section is a value there, a `shellPlaces` entry and a `sidebar-*` id.

## What a page asks of its seat

- `PageSeat.of(context)` (`lib/services/page_seat.dart`): a `RouteSeat` on the phone and for a page over the window, a `ColumnSeat` in a column. Walked, not inherited — usable in `initState`, and no rebuild comes of it.
- `isShown`: no page over it (a sheet, a dialog and a menu hide nothing). `isFrontmost`: nothing at all over it. What a page does only while in front it does only while shown; `ModalRoute.of(context)?.isCurrent` in a page that can be seated is the home route's answer, true for a page covered in its column.
- `AppNavigator.listen(this, context)` and `unlisten(this)` in place of subscribing to the route observer: the `RouteAware` callbacks then come in a column too.
- Leaving: `AppNavigator.pop(context, [result])`, `maybePop`, `popUntilFirst(context)`, `canPop(context)`; a page's own leave is `PageSeat.of(context)?.leave(result)`, at once and unasked. A raw `Navigator.pop(context)` from a seated page closes whatever is over the shell, or nothing (`ShellHomeRoute` refuses a pop); it stays right for a sheet, a dialog and a menu.
- A page whose subject is gone — a deleted folder — takes itself away at once, shown or covered, and never through a pick such as `showRoot()`, which calls off the pick the user is waiting on and can be called off or refused itself: `leave()` where it lies on another page, `ColumnSeat.leaveSection()` where it is the section's own page of the list column. Root's browser then takes its place under whatever lies over it, the detail keeps what it shows, and no guard is asked (W2's N17). `leave()` on a section's own page does nothing, so a way back never reaches Root.
- A seated list reads when what it shows changed (`NoteStorageService.changes`, `FolderStorageService.changes`), not when a page beside it leaves. Covered, it marks itself stale and reads when it is shown again; built covered, it reads its first rows once, quietly.
- Unsaved input: `PageSeat.of(context)?.guard(isClean: …, ask: …)` in `initState`, its returned function called from `dispose`. `isClean` is read synchronously and often; `ask(LeaveReason)` answers true once the input is written or given up (`replaced`, `section`, `back`). A question the ask puts to the user is raised by the ask itself: the pick that waits for the answer is dropped when anything else has opened over the window (D46). The page keeps its `PopScope` beside it — the phone's guard, and a route's. A page that can lose its place without being asked, or at a quit, also registers with `UnsavedWorkRegistry.registerHolder(flush, isWritten: …)`: a quit runs every flush, and where one still answers no to `isWritten` it asks once, Cancel or Quit anyway (`flushBeforeAppExit`).
- Blocs: the shell gives each seated page its own `OptimizedFolderBloc` and `OptimizedNoteBloc` (D26). Read them from the page's context as on the phone; another page never sees the same instance, and each hears the repository's changes itself.
- Focus: a seated page has a focus scope of its own (D29, D40, D41). Its `autofocus` is weighed only in the frame that places it, and a page placed from the list takes no keys; an explicit `requestFocus` is always honoured. No `autofocus` behind a loading state. A list keeps its key handler as an autofocus node of its page, and its row's click asks for that node's focus itself: the shell only keeps the opened page from taking the keys, and hands them to the list's scope — where a field of the list that had them last gets them back. A page the list opens by itself counts as a row's click: one that must take the keys, a new note, asks for them.

## The bar of a seated page

- The unified bars (`lib/widgets/unified_app_bars.dart`: `UnifiedAppBar`, `NoteAppBar`, `SettingsAppBar`, `SearchAppBar`; `FolderSliverAppBar`) fit a column by themselves: no menu button, the way back where a page lies beneath (`ShellBackButton`, a chevron and that page's title), the reserved ends.
- A page with a raw `AppBar` wraps it — `ToolbarEndsBar(title: …, child: AppBar(…))` (`lib/widgets/toolbar_ends.dart`) — implies no leading when seated, and passes `ToolbarEndsBar.glyphs(context)` as both of its icon themes. A raw bar draws no way back: a page stacked over another takes a unified bar.
- What a seated bar looks like (D42, D44), by itself in the unified bars: the title starts at the start — 18 from the list column's edge, 22 from the detail's or the content's, or at the reserved end where that is further in — the last action ends 8 or 12 inside the column, actions stand 2 or 4 apart, and their glyphs are `onSurfaceVariant` like the way back's. The way back's label is drawn only while the bar's own title keeps 96; otherwise the chevron stands alone. A raw bar in the wrapper gets the title's start, the end and the glyphs, and keeps the gaps it builds.
- `ToolbarEnds.of(context)` is what a bar keeps clear of at each end (the window's three buttons, Show Sidebar); `MacWindow.instance.leadingInset` is where those buttons end. No literal for either.
- Seated (`ShellSeat.of(context) != null`) a page has no drawer: `drawer:` is null and nothing calls `openDrawer()`.
- Ids: `shell-content`, `shell-list`, `shell-detail`, `shell-list-back`, `shell-detail-back`, `shell-sidebar-show`, `sidebar-hide`, `sidebar-<place>`, `mac-panel`, `mac-panel-barrier`.

## Sheets, menus, dialogs, messages

- `showFormSheet(context, kind:, builder:)` (`lib/widgets/form_sheet_presenter.dart`) — a bottom sheet on the phone, a panel on the Mac. Never `showModalBottomSheet` directly. Kinds: `subSheet`, `filler`, `form`, `contentForm`, and four `older*` for the sheets not on the language yet.
- A row's actions: `showRowActions(context, title:, actions:, at:)` (`lib/widgets/content_rows.dart`) — the sheet on the phone, a menu at the pointer on the Mac; `ContentRowShell.onSecondaryClick` reports the right-click. `showFormMenu(anchor, …, at:)` opens a choice menu at a point.
- Dialogs through `AppDialogs`: at most 400 wide on the Mac, and Enter takes the default button; a destructive confirm opens with the keys on Cancel.
- Where the keys are (D43): icon and text buttons, the shared rows, chips and the way back draw a 2 pt `primary` line when the keyboard moved the keys to them. An `InkWell` of a surface's own gets it from `FocusRing(borderRadius: …, child: …)` (`lib/widgets/focus_ring.dart`). Not yet: filled and outlined buttons, a switch or checkbox on its own, `ListTile`s, the settings kit's rows (`docs/macos-seam.md` §9).
- A tooltip waits `ShellMetrics.tooltipWait` (600 ms) on the Mac: a test that hovers and then reads one pumps that wait.
- Messages through `CustomSnackbar` only. On the Mac each rides the overlay and sits centred at the bottom of what raised it (`SnackbarArea`: the content area for a seated page, the window for whatever lies over it), following the sidebar and a resize while it shows. Take `CustomSnackbar.hostOf(context)` before an await. Nothing on that road knows a page's bottom bar yet (`docs/macos-seam.md` §9).
- A page whose messages belong at the foot of its own column wraps an `Overlay` round it and raises them from inside that one, as the note's does (`_buildMessageOverlay`, `_messageContext`): in an overlay that is not the window's a message takes the whole of it. Only while nothing lies over the page and it is not being left: a panel would hide the message, and a leave takes it along.
- An import or an export is answered by the shell on the Mac — `ImportExportFeedback.ofShell` in `AppShell`: the loading dialog, the message, the reset — since the list that started it may be replaced or absent by the end. A page's own `ImportExportFeedback` only calls `onImported` there, so every mounted list reads what came in (W2's N16); on the phone each page answers as before.

## Commands and the menu bar

- The menu bar is `appMenus` (`lib/widgets/app_menu_model.dart`); its items are `AppCommandId`s (`lib/services/app_commands.dart`). An item nobody answers is disabled.
- A page answers by wrapping itself: `AppCommandScope(commands: {AppCommandId.x: AppCommandBinding(invoke: …, isEnabled: …, isChecked: …)}, child: …)` (`lib/widgets/app_command_scope.dart`). Published from mount to dispose and asked at every read where its page stands (D34): under a popup the popup's answers, then the app's own; otherwise the shown page with the keys, the list's, the detail's, the app's own. The first that publishes the id answers, enabled or not.
- A command that needs the keys says so in `isEnabled`, with `AppCommands.hasKeys(node)`. Edit's six go first to the text widget that has the keys (D35, D38).
- A state a binding reads that changes without a rebuild: `AppCommands.instance.refresh()`.
- `worksInPopups: true` for a command that holds under a popup; `AppCommandBinding.submenu(children: …)` for a submenu. A toolbar button uses the same binding: `AppCommands.instance.bindingOf(id)`, `invoke(id)`.

## The note's page

The record is `docs/macos-editor.md`, the numbers `docs/macos-editor-spec.md`; the page is `lib/pages/optimized_note_editor_page.dart` and its parts.

- Where it is: `detail` from a list and from no column, `deeper` from the detail, a route over a page over the window. One editor per note in the column: a note that is asked for again comes back from under the others, and only its heading reaches it (`_onAskedAgain`).
- Opening one from a new place: `AppNavigator.toNoteEditor` or `toNoteById`, never the page itself, and with the note's `metadata`: a partner's note is read-only from its first frame by it. The page takes no keys as it opens, but a new note does. The one it replaces is asked first and writes its text (`PageSeat.guard`), so the open can be refused.
- What acts on an open note from outside (rename, move, delete, label) goes through the storage service alone: the page hears it (`beside.dart`), and tells its own writes apart.
- Toolbar: `NoteAppBar`, on the Mac `_MacNoteBar`: the title is a button that renames (`editor-title`, with the note's name for its label), then the save status, the preview's eye and ⋮. Find has no button there.
- Above the text, one row: the markdown bar, or the suggestions or the find bar in its place; it scrolls under a wheel, never wraps, and nothing is docked at the foot. Sizes are `MarkdownBarMetrics` and `NoteSearchMetrics`; the text's place and its cap are `NoteTextMetrics`. A partner's note has the shared line there and no bar.
- Find: ⌘F, the menu bar and `AppCommandId.findInNote` and its three neighbours (`find.dart`); the bar is `note_search_bar/mac_bar.dart`, the list of matches a panel.
- Commands: one `AppCommandScope` at the end of `build`, `_commands` (`commands.dart`). A key in the text, a line of the menu bar and a button run one method. The fork's keys come before the menu bar's: a chord the menu is to have is taken out of the text's table in `_MacTextActivators`.
- Who has the keys: the text once it is clicked, the preview's own node while the preview is up, the find bar's fields; whatever was opened over the note gives them back to the text. A command that writes into the text wants no keys, Edit's six do.
- What opens from the note goes through `_openDoor` (`state.dart`), and asks `mayOpen` right before it opens. Its messages are raised from `_messageContext`.
- Tests: `test/widgets/support/seated_editor_harness.dart` seats the real page over fakes; the flows are `mac/50` on.

## The window

- `MacWindow.instance` (`lib/services/mac_window.dart`): `leadingInset` (0 in full screen), `show()`, `bringBack()`, `closeWindow()`, `whileAnsweringQuit`. Closing the window hides it and the app runs on.
- View state that is this machine's alone — the text zoom (`TextZoom`), the sidebar's hidden state — lives in the app's preferences under a `SettingsKeys` name: never in a database, which is switched, shared whole and restored, and not in `DeviceState.keys` (D36).

## Tests and the device

- `useMacLayout(tester, surface:)` (`test/support/mac_layout_variant.dart`) makes the rest of a test the Mac app; `MacLayoutVariant` is the same as a variant.
- `ShellHarness` (`test/widgets/support/shell_harness.dart`) is the Mac's home as `main.dart` mounts it: `pump(tester, surface:, locale:)`, `open(destination)`, `cover(page, from:)`, `controller`, `navigator`, and `places:` for a test's own place rules; `StubPage('name')` is a page to seat.
- A golden of a Mac surface (`test/goldens/support/golden_matrix.dart`): a cell of `macGoldenCells`, `setGoldenSurface(tester, cell)`, `pumpWidget(goldenShellApp(cell, ShellHarness(root: page)))`, `expectGolden('name', cell)`. Under `test/goldens/` only, Roboto stands in for the Mac's system font. A new golden is drawn on both machines from the same commit.
- A new `popUntil` anywhere under `lib/` or `packages/` turns `app_shell_wiring_test.dart` red until it is checked against a home that refuses a pop.
- The device: `qa pass mac -d macos` (`tool/qa/flows/mac/`); the Mac's verbs are in `qa-emulator/references/verbs.md`, and every flow ends with `errors --strict`.
