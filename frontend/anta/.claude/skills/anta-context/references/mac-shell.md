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
- `push`'s future completes when the page leaves its column, with the result it left with, as a route's does.
- A `toX` to the place already on top of its column changes nothing and discards the new page with its arguments: what is new goes to the live page first (as `pendingReportLook` does).
- The sidebar's rows and the drawer's are one list, `AppPlace` (`lib/widgets/app_places.dart`): a new section is a value there, a `shellPlaces` entry and a `sidebar-*` id.

## What a page asks of its seat

- `PageSeat.of(context)` (`lib/services/page_seat.dart`): a `RouteSeat` on the phone and for a page over the window, a `ColumnSeat` in a column. Walked, not inherited — usable in `initState`, and no rebuild comes of it.
- `isShown`: no page over it (a sheet, a dialog and a menu hide nothing). `isFrontmost`: nothing at all over it. What a page does only while in front it does only while shown; `ModalRoute.of(context)?.isCurrent` in a page that can be seated is the home route's answer, true for a page covered in its column.
- `AppNavigator.listen(this, context)` and `unlisten(this)` in place of subscribing to the route observer: the `RouteAware` callbacks then come in a column too.
- Leaving: `AppNavigator.pop(context, [result])`, `maybePop`, `popUntilFirst(context)`, `canPop(context)`; a page's own leave is `PageSeat.of(context)?.leave(result)`, at once and unasked. A raw `Navigator.pop(context)` from a seated page closes whatever is over the shell, or nothing (`ShellHomeRoute` refuses a pop); it stays right for a sheet, a dialog and a menu.
- Unsaved input: `PageSeat.of(context)?.guard(isClean: …, ask: …)` in `initState`, its returned function called from `dispose`. `isClean` is read synchronously and often; `ask(LeaveReason)` answers true once the input is written or given up (`replaced`, `section`, `back`). A question the ask puts to the user is raised by the ask itself: the pick that waits for the answer is dropped when anything else has opened over the window (D46). The page keeps its `PopScope` beside it — the phone's guard, and a route's.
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
- Beside what was clicked: `showFormSheet(…, anchor:)` with the clicked control's own `BuildContext` opens a `subSheet` or a `filler` as a popover (320 wide) and not as a panel; the phone and every other kind ignore it. The context is one inside the control (`Builder`), never the page's. A sheet's `show` takes it as an optional `anchor` and hands it on, and one that comes back after another sheet passes the same one again: its last place is remembered when the control is gone. A sheet asked for from elsewhere — an alert, a menu, a command — has no anchor and is a panel. A control that has to look open is built in `FormSheetAnchor(builder: (anchor, isOpen) => …)`. One popover at a time; a click outside closes it and presses nothing. Its first control has the keys, unless a field in it asks for them (`autofocus`), and shows it only once a key is pressed. `FormPopoverRoute.place` says where it stands.
- A row's actions: `showRowActions(context, title:, actions:, at:)` (`lib/widgets/content_rows.dart`) — the sheet on the phone, a menu at the pointer on the Mac; `ContentRowShell.onSecondaryClick` reports the right-click. `showFormMenu(anchor, …, at:)` opens a choice menu at a point.
- Dialogs through `AppDialogs`: at most 400 wide on the Mac, and Enter takes the default button; a destructive confirm opens with the keys on Cancel.
- A second click has one rule for the whole window (`SecondClickArea`, above the navigator): after a click that opened or closed a panel, a popover or a dialog, or brought a page into the column it was made in, the rest of its quick clicks press nothing. Whatever else comes under the pointer after a click calls `SecondClick.instance.spend()`; a surface with a use for a second click asks `SecondClick` (`lib/utils/second_click.dart`), never a double-tap recognizer, which holds every single click back.
- Where the keys are (D43): icon and text buttons, the shared rows, chips and the way back draw a 2 pt `primary` line when the keyboard moved the keys to them. An `InkWell` of a surface's own gets it from `FocusRing(borderRadius: …, child: …)` (`lib/widgets/focus_ring.dart`). The theme gives a filled or an outlined button none: one asks for it with `side: toolbarFocusLine(…)` (`lib/widgets/calendar_toolbar.dart`), as the Calendar's Add and Today do, a filled one with `align: ShellMetrics.toolbarFilledFocusAlign`, clear of its fill. Not yet: every other filled, tonal and outlined button, a segmented one, a switch or checkbox on its own, `ListTile`s, the settings kit's rows (`docs/macos-seam.md` §9).
- A tooltip waits `ShellMetrics.tooltipWait` (600 ms) on the Mac: a test that hovers and then reads one pumps that wait.
- Messages through `CustomSnackbar` only. On the Mac each rides the overlay and sits centred at the bottom of what raised it (`SnackbarArea`: the content area for a seated page, the window for whatever lies over it), following the sidebar and a resize while it shows, and beside a popover that reaches down to it. Take `CustomSnackbar.hostOf(context)` before an await. Nothing on that road knows a page's bottom bar yet (`docs/macos-seam.md` §9).

## Commands and the menu bar

- The menu bar is `appMenus` (`lib/widgets/app_menu_model.dart`); its items are `AppCommandId`s (`lib/services/app_commands.dart`). An item nobody answers is disabled.
- A page answers by wrapping itself: `AppCommandScope(commands: {AppCommandId.x: AppCommandBinding(invoke: …, isEnabled: …, isChecked: …)}, child: …)` (`lib/widgets/app_command_scope.dart`). Published from mount to dispose and asked at every read where its page stands (D34): under a popup the popup's answers, then the app's own; otherwise the shown page with the keys, the list's, the detail's, the app's own. The first that publishes the id answers, enabled or not.
- A command that needs the keys says so in `isEnabled`, with `AppCommands.hasKeys(node)`. Edit's six go first to the text widget that has the keys (D35, D38).
- A state a binding reads that changes without a rebuild: `AppCommands.instance.refresh()`.
- `worksInPopups: true` for a command that holds under a popup; `AppCommandBinding.submenu(children: …)` for a submenu. A toolbar button uses the same binding: `AppCommands.instance.bindingOf(id)`, `invoke(id)`.

## The window

- `MacWindow.instance` (`lib/services/mac_window.dart`): `leadingInset` (0 in full screen), `show()`, `bringBack()`, `closeWindow()`, `whileAnsweringQuit`. Closing the window hides it and the app runs on.
- View state that is this machine's alone — the text zoom (`TextZoom`), the sidebar's hidden state — lives in the app's preferences under a `SettingsKeys` name: never in a database, which is switched, shared whole and restored, and not in `DeviceState.keys` (D36).

## Tests and the device

- `useMacLayout(tester, surface:)` (`test/support/mac_layout_variant.dart`) makes the rest of a test the Mac app; `MacLayoutVariant` is the same as a variant.
- `ShellHarness` (`test/widgets/support/shell_harness.dart`) is the Mac's home as `main.dart` mounts it: `pump(tester, surface:, locale:)`, `open(destination)`, `cover(page, from:)`, `controller`, `navigator`, and `places:` for a test's own place rules; `StubPage('name')` is a page to seat.
- A golden of a Mac surface (`test/goldens/support/golden_matrix.dart`): a cell of `macGoldenCells`, `setGoldenSurface(tester, cell)`, `pumpWidget(goldenShellApp(cell, ShellHarness(root: page)))`, `expectGolden('name', cell)`. Under `test/goldens/` only, Roboto stands in for the Mac's system font. A new golden is drawn on both machines from the same commit.
- A new `popUntil` anywhere under `lib/` or `packages/` turns `app_shell_wiring_test.dart` red until it is checked against a home that refuses a pop.
- The device: `qa pass mac -d macos` (`tool/qa/flows/mac/`); the Mac's verbs are in `qa-emulator/references/verbs.md`, and every flow ends with `errors --strict`.
