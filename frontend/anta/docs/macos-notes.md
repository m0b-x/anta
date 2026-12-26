# ANTA for macOS — W2, Notes (2026-12-25)

**Status: IN PROGRESS — N0, the safety net, is committed (`481537e6`); of N1, the lists' places are committed (`9fba8f83`) and their review answered (`6f7cfb85`, N15–N17); the list's toolbar is committed (`6494f0a6`) with what its two reviews led to (`81c3d393`, N18–N19), and the review of that is answered (`939750ed`); N2, the rows under a pointer, is committed (`1120b5d5`, `81b3cd55`, N20–N21) and its reviews answered (`3fb08254`, `15ad0e60`, N22–N24); N3, the sidebar's folders, is committed (`e552443c`, `0f937ac5`, N25–N26) and being reviewed, `15ad0e60` with it. Next: N4, the selection and the keys. Issue #31, branch `feature/31-macos-notes`.** One workstream of the program in `docs/macos-program.md`: that record's §5 is the contract, and `docs/macos-seam.md` §4 says how a surface uses the shell. Nothing here repeats them.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred

## 1. How to run this

- Load `program`, `delegation`, `ui-revamp`, `ui-language`, `anta-context` and `flutter-principles`; `verify` and `qa-emulator` for a build or a pass. Switch to the branch the status line names.
- Before a brief is written, read `.claude/skills/anta-context/references/mac-shell.md`: how a page joins the Mac layout, as W1 built it. What W1 left for this workstream is in the seam record's §6 and §9, in the entries that name W2.
- A Fable session leads and builds nothing. First one `designer` pass (§4), then each slice of §7 to one `implementer` in a worktree of its own, committed when its gate is green and read by one `reviewer` from its commit; one `design-reviewer` after N5; the device pass by a `qa-runner`: `qa pass mac -d macos`, then `qa pass browser` on the emulator.
- The workstream owns the paths of §6. A hot file of the program's §5.7 — the ARBs, `semantics_ids.dart`, `app_navigator.dart`, `shell_controller.dart`, `unified_app_bars.dart` — is changed by the lead between two slices, on a line in the implementer's report.
- W3, the editor, runs beside it and owns the page in the detail column. The two meet only in the shell: this one never edits the editor, and reads which note is open from the detail column's destination.

## 2. Why

On the phone every folder is a route with its own drawer, a large collapsing bar, a bottom bar and a FAB. On the Mac a folder's list is a 300 pt column beside the open note, under a sidebar that holds the folders. The survey (area 3, 42 rows) found the rows, the services and the search logic reusable, and the page not hostable as it is: its reloads and exits hang on route coverage, its handlers are private, and a row has no secondary click, no modifier click and no "this one is open" state.

## 3. Decisions

The lead's, 2026-12-25, from the program's §5.8 (boards 1 and 10), the survey's unknowns and the audit of the two blocs that day. The owner overrules any with a word. Append-only.

| | Decision | Why |
| --- | --- | --- |
| N1 | The sidebar shows Root, the top folders and their children: two levels. A folder at either level is a section, whether it is picked in the sidebar or in a list; a folder below them opens one level deeper in the list column, with a back control and its path in the list's toolbar | Program §5.8 and §5.2; the platform's rule that a sidebar holds two levels. Stacked, the parent's list keeps its scroll, as the phone's covered page does |
| N2 | Root, a folder, All notes and Recent each put their list in the list column, the detail beside it empty until a note is opened. The root list loses the two smart rows it shows on the phone | The sidebar already has All notes and Recent, and their ids would exist twice (survey row 42) |
| N3 | The open note's row is the current row, in the sidebar's selection colour. It keeps its place while the note is typed in; the order is applied when another row opens or the list is asked to refresh | Program §5.8. Every auto-save refreshes the list, and the default sort would move the row under the pointer (survey rows 19–20) |
| N4 | The list's toolbar carries the title, the count the phone's bottom bar showed as its subtitle, New folder, New note and More. No bottom bar, no FAB, no drawer; the ⋮ menu's "Settings" is absent | Program §5.1: nothing on the window's bottom edge, and Settings is in the app menu |
| N5 | ⌘-click toggles a row, ⇧-click extends from the last one clicked, a plain click opens and ends the selection, Esc ends it. The list keeps its layout: selected rows are tinted, the toolbar's buttons become Move to folder, Label, Send a copy and Delete with the count as its subtitle, and the detail column says how many are selected. More ▸ Select is still there, and a manual order is still dragged by the handle a selected row shows | Program §5.8. Selection and "selection mode" are one flag in the page (`SelectionController.isActive`): the Mac restyles the mode where the phone swaps the bar (survey row 33) |
| N6 | A right-click on a row opens its actions as a menu, Label among them, through the seam's `showRowActions`; on a selected row it acts on the selection | Program §5.2; the seam built the menu and wired no page to it |
| N7 | Search is a field at the window's trailing edge, there whenever a notes list is. Typing turns the list into results across all notes, title hits first, with a chip under the list's toolbar that narrows them to the current folder; Esc or an empty field brings the list back. A `#tag` tapped in a note fills the field | Program §5.8 and §5.1. The phone's in-place search already replaces the list inside the page and is driven by a controller a field anywhere can call (survey rows 37–40) |
| N8 | In the list, the arrow keys move the focused row, Return opens it, ⌘⌫ deletes after the phone's question, ⌘A selects every row of the folder, loading the rest first | Survey rows 34 and 36. Opening on every arrow press would replace an editor per key: left for the owner (§9) |
| N9 | The list refreshes itself and has a Refresh in More, ⌘R. A list shorter than its column loads its next page without a scroll | A mouse wheel cannot pull to refresh, and twenty rows no longer fill a tall window (survey rows 14–15) |
| N10 | The root's sort lives as long as the app runs, in memory | On the phone the root page is never disposed, so its sort was never stored; a column remounts it. A stored key would change the phone (survey row 13) |
| N11 | The sidebar's folders are ordered by name, show their note count, and follow a rename, a move or a delete wherever it is made; which ones are unfolded is kept for the session | The services answer all of it without the page's bloc (survey row 22) |
| N12 | Only the list that is shown answers an import or an export with its dialog and its message | Every mounted folder page listens today, and two lists would answer twice (survey row 23) |
| N13 | The path of a folder below the two levels is a line of its own under the list's toolbar, one target that opens the phone's ancestor menu; the way back beside the title is the chevron alone. Amends N1 | 2026-12-26, from the renders: a 300 pt toolbar has no room for a path beside a title and its buttons, and the label D39 would draw takes a third of it. The line is also what the phone's long press on back becomes |
| N14 | With the sidebar folded the list's toolbar keeps New note and More, with New folder as More's first entry; under a selection it keeps Move, Delete and More. Amends N4 and N5 | 2026-12-26, from the renders: with the window's buttons and Show Sidebar before it, three buttons leave the title 75 pt and four leave it 45 |
| N15 | A folder's list is never outside the list column. A folder below the two levels that is asked for while no notes list is there brings its section: the sidebar-level folder above it is selected and the folders between lie over it, the asked one on top. Amends N1 | 2026-12-26, from the review of `9fba8f83`: the first build seated such a folder in the content area over the Calendar, and the ancestor menu, which looks in the list column, then stacked a second copy |
| N16 | On the Mac the shell answers an import or an export — its dialog, its message, its reset — and every mounted list reads what came in. Supersedes N12 | 2026-12-26, same review: a list can be replaced or absent while the work runs, and an export from a note opened over the Calendar had nobody to answer it |
| N17 | A page whose folder is gone leaves at once and by itself, shown or covered: one that lies on another goes back, a section's own gives way to Root under whatever lies over it, and the detail keeps what it shows. It is never a pick: it asks no guard and calls off nothing the user is waiting on | 2026-12-26, same review: leaving through a pick dropped the pick the user had just made, or was dropped itself and left a live page on a deleted folder |
| N18 | At Root with the sidebar away the bar shows New folder and no New note. Amends N14 | 2026-12-26, from the reviews of `6494f0a6`: a disabled button stood in the place of the one that works. A partner's folder keeps its disabled New note, as on the phone |
| N19 | While the sidebar is away, Search stands in More — after New folder where More holds it, before the divider — until N7's field gives it its place. Amends N14 | The same reviews: a third button left the title 71 pt, and "Week 1" was cut at the smallest window |
| N20 | The held order is let go when another note opens or none is left, at a Refresh, at a change of sort and by a drag, whose order is the new one; with another note the next read counts too, for the left note's last save. An open note that the sort puts among the notes not loaded yet keeps its row. Says how N3 is told | 2026-12-26, as built in `1120b5d5`: "oldest first" took the open note out of a long list at its first save |
| N21 | A row's menu leaves out what the phone's sheet shows switched off: a partner's folder opens none, a partner's note has Copy to my notes alone. Select adds the row to a selection that stands. An action whose row a sync takes in the meantime is dropped, at the menu and at the question after it. A button held on a row does nothing, and let go it is a click. Says what N6 left open | 2026-12-26, as built in `81b3cd55` |
| N22 | An order made by hand is never held, and a drag's order is the one read back after it. Amends N20 | 2026-12-26, from the review of `1120b5d5`: no save moves a row in it, while another device's drag does, and with that one not shown the next drag here wrote it away |
| N23 | A right-click on a partner's folder opens one line that says why nothing on it can be changed. Amends N21 | 2026-12-26, from the design review: a click that opens nothing looks broken, and the partner's note beside it does open a menu |
| N24 | ⌃Return opens the menu of the row that has the keys, for VoiceOver as well: the row with the keys is the one it reads. In a drag of several every picked row dims, not the one under the pointer alone. Both are N4's. Amends N8 | The same review: Rename, Label, Move and Send a copy were in reach of the mouse's second button alone. An action offered to VoiceOver on the row itself would not arrive: Flutter's macOS bridge passes on the press and the focus and no other (read in the engine of 3.50) |
| N25 | The folder that holds the selected one is unfolded as that one is picked, at a launch, and as a move puts it there. Folded by hand after that it stays folded, and is the selected row itself. Says what N11 left open | 2026-12-26, as built in `e552443c`: something has to say where one is, and a folder that opens again under the hand that closed it fights that hand |
| N26 | A folder moved while it is open takes its new place at once, wherever the move was made: the list column gets the road N15 would give it, a page still on that road stays as it is, and the detail keeps its note. It is no pick: it asks no guard and calls off nothing. Over All notes, Recent or Root it stays where it lies | 2026-12-26, as built in `0f937ac5`: one moved to the top kept a way back into the folder it had left, and one moved below the two levels stood as a section that no row of the sidebar showed |

## 4. The spec

Boards 1 and 10 of the program's mock, at the Mac's sizes (`docs/macos-seam-sizes.md`). The `designer` pass returns, as tokens and metric constants: the list's toolbar; a folder row and a note row, flat, in their resting, hovered, current, selected and focused states; the sidebar's folder rows with their indent, chevron and count; the toolbar under a selection; the search field, the scope chip and a result row; the back control with a path; and the empty folder, the empty detail, "N selected" and "no results". Its lettered defaults are the lead's to decide. This section then holds its numbers.

The pass ran on 2026-12-26: the numbers are `docs/macos-notes-spec.md`, and its §11 keeps the sixteen defaults, A to P, as taken. Never drawn there, so the design review looks at them first: a drop target, the label stripe on a flat row, the hairline under a scrolled list, a toolbar button's hover, the partner's mark and line, New note disabled, the empty Root, and Romanian. Its files outside this workstream, changed by the lead on a builder's line: `unified_app_bars.dart` (the title's spacing and `centerTitle` passed through), `app_theme.dart`, `semantics_ids.dart`, the three ARBs, and the shell's reserve for the search field.

## 5. Behaviour

**Must not change** (with the program's §5.6 and the seam's §5):

- The phone: `OptimizedFolderContentPage`, `AllNotesPage` and `SearchPage` as routes, with their bars, bottom bar, FAB, drawer, selection bar and pull to refresh; the `browser` suite and every widget suite of the area green and unedited.
- Positions and manual order, the per-folder sort keys, soft deletes and the CRDT fields; the search service's ranking; the page size of 20.
- Moves go through `MoveCoordinator` with its Undo; import and export through `ImportExportBloc` and `shareExport`.
- `SemanticsIds` are never renamed; the Mac's are additions.

**Deliberately changes**, on the Mac only: N1–N12. On the phone as well, two faults of the note bloc. A refresh answered after a page that came meanwhile put the list back to fewer rows, and the next scroll then skipped twenty notes; it asks for the page after the rows that are there (`939750ed`). A read that set out in the order before a sort was picked, and was answered last, put that order back, or its failure in place of the rows; it is dropped (`3fb08254`, `15ad0e60`).

## 6. Facts from the tree

Survey area 3 in `docs/macos-program-survey.md` holds the rows by number, read at `3197f453`: re-grep before editing.

- **Owns:** `lib/pages/optimized_folder_content_page.dart`, `all_notes_page.dart`, `search_page.dart`; `lib/widgets/folder_row.dart`, `note_row.dart`, `folder_sliver_app_bar.dart`, `folder_overflow_menu.dart`, `selection_action_bar.dart`, `selection_app_bar.dart`, `search_field_app_bar.dart`, `search_surface.dart`, `infinite_scroll_list.dart`, `move_history_sheet.dart`, `label_swatch_strip.dart`, `folder_picker_dialog.dart`; `lib/controllers/selection_controller.dart`, `in_place_search_controller.dart`; `lib/bloc/search/`; the folder rows of `lib/widgets/app_sidebar.dart`; their tests, and `tool/qa/flows/mac/` flows of its own.
- **Not its own:** `lib/bloc/optimized_note/`, `lib/bloc/optimized_folder/` and `lib/utils/bloc_helpers.dart` stay as they are but for the fault of §5 (seam D26 gives each seated page its own pair); the editor and `note_save_coordinator.dart` are W3's.
- **The blocs** (audit, 2026-12-25). A list hears every write through `NoteStorageService.changes` and `FolderStorageService.changes` and re-reads its loaded depth. Left for this workstream: the reload that a row's `onReturn` runs when the opened page leaves fires on each new selection in columns; a cold `Initial` state loads during build before the sort is read, which a seated page meets at every open; search hits re-run only on `didPopNext`; a folder renamed or deleted from the sidebar leaves the open list's title stale or the list open.
- **Places.** The rule for a folder gives a section from no column and `deeper` from the list; whoever opens a sidebar-level folder from a list asks with `from: null`, since the replay asks for its first page that way (seam §6). `pushReplacement` and `popToFolder` look at routes only: the breadcrumb and the editor's "Open folder" need the column's road. Root sits in the content column today (`ShellController.showRoot`).
- **From the safety net (`481537e6`).** `test/widgets/mac_list_seated_test.dart` seats the real pages and pins what they do today, each gap named "today: …" for the slice that closes it. For N1: Root in the content area; a covered folder page that reads as in front; the whole list read again on every note clicked, and a folder's folders read twice at opening; a deleted folder's page and a partner's gone folder that stay; the ancestor menu stacking a second copy; an import answered by every mounted page; one system back leaving every stacked folder; the next twenty notes never asked for in a window tall enough for the first. For N2: a secondary click does nothing. For N4: no row has the keys after a click, and a selection still counts a note another device deleted. For N5: Escape does not end a search, and the search stays open behind the hit it opened; the shell's back does nothing on a section's page with a search open; All notes' search and More buttons have no id. A section's page is disposed when another section is shown, and opens anew at its top.
- **From the seam, as built:** `showRowActions` and `ContentRowShell.onSecondaryClick`; the flat row's rounded selection; `PageSeat` (`isShown`, `isFrontmost`, `leave`, `guard`) and `AppNavigator.listen`; a seated page's own blocs and focus scope; `SeatedBar` with the way back, its label (seam D39) and the toolbar's reserved ends; `AppCommandScope` for the commands of slice N6; a message at the bottom of its column (seam D20).
- **Left by the seam, and where it lands here.** The toolbar's line has no trailing accessory yet (seam §9): the search field needs one in `toolbar_ends.dart` and `app_shell.dart`, the seam's files, so slice N5 is their one writer by the lead's word. A click on a row gives the keys to the list, and the note it opens takes none (seam D40): the list's key handler is the page's autofocus node. `showRowActions` takes the page's context, since a lazy list unmounts a row that is only out of its built range. The folder page's bottom bar goes with N4, and with it the question of a message over it. A seated page's own blocs have run under no real folder page yet: N0 is where that is first seen.
- **From the rows slice (`1120b5d5`, `81b3cd55`, `3fb08254`, `15ad0e60`).** How a flat row, its ring, its menu and the held order are used is in `mac-shell.md`, "The rows of a list column".
  - What the folder page shows is what `_localMixed` holds, so a drag writes the order one sees. It is arranged by the held order before a pending drag looks for its own order in what was read: one group may be held while the other was dragged. A drag turns the page's sort to Custom as it is let go, and the rows come in that order only once it is written: until then they are arranged as before it (`_notesAreReadByHand`).
  - A flat row says `selected` on the node around it, and its stripe is not merged into a node of its own.
  - A flow picks a row by `click <row> --secondary` and `row-action-select`; an import gives notes fresh ids, so `41_row_menu` finds its notes by title.
  - For the editor: a note's last write has to be out before the note leaves the detail. One announced later moves its row only at the read after the next.
- **From the sidebar slice (`e552443c`, `0f937ac5`).**
  - `SidebarFoldersBloc` lives as long as the window, the sidebar hidden or not, and reads everything again once a burst of changes; an auto-save reads nothing. The person's folders come by code point, as the Name sort has them, the partner's as Root's list has them, the case let go.
  - The chevron is a node of its own beside the row's, since the row's own expand action does not reach VoiceOver (N24), and it is no tab stop: → and ← unfold and fold the row that has the keys, and neither leaves it.
  - The folder page asks for its new road once its ancestors are read whole, and again when it is shown: a covered page is refused (`ShellController.takeRoad`). A page still on the road keeps its entry, its selection with it.
  - Beside the sidebar a flow meets a folder's name twice, the sidebar's first: the list's row is `"Money" --nth 1`, one that is not in the list `--nth 1 --gone`, All notes' page `id:all-notes-search`.

## 7. Slices

| | Builds | Besides the gate |
| --- | --- | --- |
| N0 | The safety net: a widget suite that seats the folder page and All notes in the list column as they are, and a `mac` flow that opens a folder and a note | — |
| N1 | The list in its column: the place rules and Root in the list column, the toolbar of N4, no phone chrome, a third level deeper with its path, the page's exits and "in front" by its seat, reloads without a pop, N9, N10, N12 | On a build: a folder opens from the sidebar's Root list, a third level goes back, a relaunch returns to it |
| N2 | Rows under a pointer: flat rows at the Mac's sizes, the current row and N3, hover, the right-click menu of N6 from one builder of actions | — |
| N3 | The sidebar's folders (N11) | On a build: a rename in the list reaches the sidebar |
| N4 | Selection (N5), the keys of N8, and N24. With the phone's selection bar go two faults it has in the column: 9 pt too wide at zoom 2.0, and a select-all without a name | — |
| N5 | Search (N7) | — |
| N6 | The commands: New Note, New Folder, Import, Sort By, Select All, Refresh, Move, Label, Send a Copy and Delete published while a list is shown | On a build: each menu item's state with and without a selection |
| N7 | The close: the `mac` flows whole, the design review, the references, the pull request | The `browser` suite on the emulator |

## 8. Definition of done

1. On the phone: the suite green, the goldens unchanged, `qa pass browser` green on the emulator.
2. On the Mac build at 1280 × 800 and 700 × 480, light and dark, en / de / ro: a folder picked in the sidebar shows its list and an empty detail; a note opens beside the list and its row is the current one; a third-level folder replaces the list and its back control returns to the same scroll; a second click on the sidebar row brings the folder's own list back.
3. Typing in the open note never moves its row; opening another applies the order.
4. ⌘-click, ⇧-click and ⌘A select; the toolbar and the right-click menu act on the selection, each with the phone's own question and Undo; Esc ends it.
5. A search finds a note in another folder, the chip narrows it, Esc returns the list at its scroll.
6. A rename, a move and a delete made in the list reach the sidebar, and the other way round.
7. Every string is in the three ARBs, every control a flow targets has an id, and `qa pass mac` is green with `errors --strict` clean.

## 9. Deferred

- **Opening a note on every arrow press**, as the system's Notes does: the owner's call, since it replaces an editor per key.
- **Dragging a note onto a sidebar folder**, and a plain drag to reorder outside a selection (program §8, "not asked").
- **A right-click on a sidebar folder.**
- **The note picker and the folder picker as popovers** (W5's anchor).
- **The Windows golden set's `shell_*` images** still have Root's old glyph: they are drawn anew on that machine, from this branch's tip, before its suite is run there.
- **Search hits beside an edited note** keep their old snippet once a note sits in the detail: they are run again only on `didPopNext`, and `SearchBloc` hears no change. N5's.
- **The counts of a deep folder with many of both** are still cut with the sidebar away ("1 folder, 45 notes" wants 84 pt of 71): N5 moves Search out of the list's bar and gives the width back.
- **The capitals of "New folder" and "New Note"** differ between the toolbar and the menu bar: W9's wording pass.
- **For the design review:** the toolbar's guideline checks run at zoom 1.0 and on the person's own folders. Still to be judged: contrast at 1.3 and 2.0, a partner's folder, All notes and Recent with notes in them. By ear, on a build: an empty subtitle (a Root of the partner's folders alone) is a node of its own that VoiceOver should pass over.
- **Of the rows, not yet seen on a build:** VoiceOver on a row and on its handle, the hold before a selected row lifts under a trackpad, the list pulled past its end with the pointer on it, a partner's real photo on an open row, and the share entry between two paired devices.
- **More's name on the phone:** the count of moves to undo is merged into the button and takes the place of its name for a screen reader. A fault of `main`, left as it is by the phone's list above; the Mac says the name.
- **The key `options`** is described as the tooltip of the search's options alone in `app_en.arb` and `app_de.arb`; it names More on the Mac too. For the next change of those files.
