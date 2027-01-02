# ANTA for macOS — W10, sync, sharing and files (2027-01-01)

**Status: BUILD, slice 1 building — issue #44, branch `feature/44-macos-sync-files`, cut on 2027-01-02 from `main` with Settings (W9) merged (`ddc4179c`); its last slice waits for W6, which redraws the Report.** Program: `docs/macos-program.md`, row W10, P9, P11, P14 and P22. Visual spec: `docs/macos-sync-files-spec.md`.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Open and deferred

## 1. How to run this

- Load `program`, `delegation`, `ui-revamp`, `ui-language`, `anta-context`, `flutter-principles`; `l10n` for slice 1, `drift-migrations` for slice 4; `verify` and `qa-emulator` for a build or a pass. Switch to the branch the status line names.
- Before a brief is written, read `.claude/skills/anta-context/references/import-export.md` and `mac-shell.md`; for slices 4 and 5 also `docs/macos-settings.md` §3 (G20 to G25) and `sync-and-accounts.md`; for slice 5 the closing reports of W9's slices 2 and 5 (§9, 2).
- **Slice 1 is built alone and first**, and its first step is one save on a signed build (X19): the answer decides how every later save is written. It puts in every string, id and number of W10, so that no later slice touches those files. After it, 2 can run beside 4 or 5, and 4 beside 5: they share no file. 3 follows 2, whose two files it writes. 6 is last.
- Each slice of §7 goes to one implementer and to one code review from its commit; slices 1 and 4 get a second (X31). One design review after slice 5, over the list in §8.
- The system's own windows (open, save, share, the browser sheet) cannot be seen or closed by the QA harness. Every proof that opens one is by hand, and no saved flow may press a line that opens one.

## 2. Why

On the Mac a note, a folder or the calendar's events can only be handed to another app: the share picker has no "save to a file", and it opens in the window's corner and not at what was clicked. Import… works in an open folder alone. *Databases and backup* is a page of large cards, *Sync and Sharing* a phone's page with a picture that pushes its text out of line; signing in does not say how to cancel. After this stream a file is saved where the person says, or sent from where they clicked; Import… works everywhere; and the two pages are panes of Settings like the others.

## 3. Decisions

X1 to X18 are the designer's recommended options (2027-01-01), taken by the lead under P27 and reversible: the letter of each stands in brackets, as it is listed for the owner. X19 on are the lead's answers to what the audit of the same day found open; **(differs)** marks a row that is not what the spec says. Append-only.

| | Decision | Why |
| --- | --- | --- |
| X1 (A) | Two lines side by side, in the menu bar and in the window's menus: Export… asks where to save, Send a Copy… hands the same file to another app | On a Mac one expects to save a file |
| X2 (B) | Events are saved and never sent | The line says Export already; a saved file can be sent from Finder |
| X3 (C) | Import… works everywhere: in a folder into that folder, elsewhere at the top level, where only a `.zip` can be picked | A single note needs a folder |
| X4 (D) | The databases' pane is settings rows, in the phone's order, not the phone's cards | Two databases and their figures fit before the first scroll |
| X5 (E) | The button after a change of database says Quit ANTA; the app stays closed | Starting itself again needs native code |
| X6 (F) | While signing in, a caption says to go on in the browser and how to cancel | Nothing else says it, and without the line the rows below jump by 10 |
| X7 (G) | While a step of Sync runs, ✕, the left column and the way back are dimmed after 300 ms; ⌘Q stays | They do nothing then, and it should be seen |
| X8 (H) | The word is Export…, not Save As… | The note stays where it is; the menu says Export Events already |
| X9 (I) | The save panel starts in the folder last saved to or imported from since the app started, else in the home folder | Remembering it after a quit needs native code |
| X10 (J) | Markdown, JSON or text is asked by the phone's dialog, before the panel | Inside the panel it needs native code |
| X11 (K) | Nothing is said after a save, but for events and the report, where the phone speaks too | The person has just chosen the place |
| X12 (L) | The loading dialogs of files and databases wait 300 ms | Quick work does not flash |
| X13 (M) | No database command in the menu bar | Rare, and at home in Settings; it is the answer W9's plan left to this stream |
| X14 (N) | A click on a database's row does nothing | As on the phone; switching is in ⋮ and behind a right-click |
| X15 (O) | The account's and the partner's picture is a disc of 24 | Names line up with the other rows |
| X16 (P) | Three explaining texts of the databases' page go | The rows say it |
| X17 (Q) | The bar over selected rows gets no Export button | The File menu and the right-click have it |
| X18 (R) | A file dropped on the window does nothing | A new package, and the phone has nothing like it |
| X19 **(differs)** | The save panel is asked for a place with no bytes, and the app copies its own temporary file there in chunks: nothing is held whole in memory, and no native code is written. If the sandbox refuses that, the file is written in one go by the panel's own call, as the spec assumed, and the limit is listed in §9 | The spec says only native code ends the whole file in memory. Folders are written as a stream today and a database is a copy on the disk: one call would load either whole |
| X20 | Events and the report show the loading dialog after 300 ms, with the strings that exist (`exportingEvents`, `exportingReport`), on the Mac alone | The spec calls it the phone's dialog; the phone shows none for these two and goes on so |
| X21 | The waiting row of the account tells a screen reader that it is busy, on the Mac alone | The spec says "as today"; today the row is a plain tile, and the phone's stays one |
| X22 **(differs)** | Sharing that cannot be read shows the phone's form: the line and Pairing alone | The spec puts the line over groups the phone does not draw |
| X23 **(differs)** | Nothing is built to dim what macOS counts as plain text in the open panel; a `.log` picked there comes in as a note | The import does the same on the phone |
| X24 **(differs)** | One door for all files: from the press until the panel or the picker is closed, Import…, Export…, Send a Copy… and Export Events are off and their lines in the window do nothing | The spec shuts it only while a file is made. On the Mac the package refuses no second panel: a second press queues one more |
| X25 | *Databases and backup* is on the settings kit. It stands over W9's "stays off the kit" (`docs/macos-settings-spec.md` §5); `docs/macos-settings.md` gets a line that says so | X4 is the later word |
| X26 | A key added for the Mac has a capital in its first word alone; the phone's strings stay. So "Export database" stands beside "Optimize Database" | W9's rule. For the owner's eyes: §9, 6 |
| X27 **(differs)** | A folder that cannot be opened says `errorOpeningFolder`; `openFolderFailed` is not added | One message, one key. Nine new keys, not ten |
| X28 | Import… while a search covers a folder lands at the top level | X3's rule: no folder is in front then |
| X29 | The hold of the Settings panel is something a widget can listen to; slice 5 reads it. If W9's first slice did not make it so, slice 5 does, in the panel's file | A guard is only asked when somebody leaves; drawing it off needs to hear it |
| X30 | The Report's *Export report* row is built in the last slice, after W6 | W6 redraws the page |
| X31 | A second code review for slice 1 and slice 4 | The first writes the file the person chose; the other exports, imports, restarts on another database and deletes all |
| X32 | An exception to the program's §5.5, "every toolbar button and every context-menu action is also a menu command": what ⋮ and a right-click do with a database has no menu command | X13 |
| X33 | Slice 1's first step, a save by hand on a signed build, is not done before the slice: the owner is away, and the harness cannot see or close the system's save panel. Slice 1 builds X19's first road (the panel gives a place, the app copies its temporary file there in chunks), keeps the write behind one function so that the second road is that function's change, tries the delete of a half-written file and says `fileSaveFailed` whether or not the delete is allowed. The save by hand stays owed (§9 point 1) | `files.user-selected.read-write` is true in all four entitlement files, and a place the person chose in the panel is the app's to write for as long as it runs. If the owner's save fails, the second road costs one function and the limit §9 names |

## 4. The spec

`docs/macos-sync-files-spec.md`: §1 files leave, §2 files enter, §3 Sync and Sharing, §4 Databases and backup, §5 messages, the shared sign, the notice, §6 zoom, width, language, §7 semantics, §8 strings. Where it and §3 above differ, §3 holds. Out of date in it: in §1 the save panel "with name, bytes" (X19), "while one file is made or read" (X24), and "the phone's loading dialog with its text" for events and the report (X20); in §2 "Others are dimmed" (X23); in §3 `shareLoadFailed` "over the groups" (X22); in §7 signing in "as today" (X21); in §4 and §8 `openFolderFailed` (X27).

## 5. Behaviour

- **Files leave.** Export… and Send a Copy… act on the selection, else the row with the ring, else the open note, and are off with the keys in the sidebar, in a partner's list and under a panel or dialog. In a row's menu, a folder's ⋮ and the editor's ⋮ Export stands under Send a copy. Notes ask for the format first. The share picker opens under the button, at the click for a right-click menu, and for the menu bar at what it means. A cancelled panel, a closed picker and a plain save say nothing; events and the report say the phone's line once they are saved; a failure says its label without the exception's text, and `fileSaveFailed` where the chosen file could not be written.
- **Files enter.** The open panel names where the file will land and has an Import button. The result is said at the content's foot, the lists read themselves again, nothing opens.
- **Databases and backup.** Four groups: the databases with ⋮ and a right-click (Switch to this database, Rename, Delete), then Create and Import; the figures with the path, Copy path and Open folder; Optimize, Export database, Share Database; Delete all data. After every act the figures are read again in place and nothing blanks.
- **Sync and Sharing.** The phone's rows, order, questions and words; Sharing one level down in the pane, which goes back by itself when the pair ends. Signed out, waiting, refused and signed in are all 50 high. While a step runs nothing closes the pane. A message stands at the window's foot while Settings is open. The sidebar's sync row wakes by itself when a quota pause ends.

**Must not change**

- The phone at every size: its share sheet, its menus and sheets without Export, its loading dialogs at once, "exported" after a dismissed sheet, the cards of its databases' page, its strings, routes and ids.
- What is in a file, its name, the formats, the archive's version; the questions before a write, a restore or a delete. A database leaves as the copy that has the partner's rows taken out, never as the live file. Restore adds a database and replaces none. A temporary file that was sent stays for the launch's sweep: another app may still read it.
- What Sync and Sharing do and ask; a dismissed panel of theirs still answers nothing; the route name `sharingRouteName`, by which a share's notice finds the page.
- The selection's bar, the editor bar's share button, the pairing panel's order. `SemanticsIds`; the palette; no table; no setting; no native code; no package.

**Deliberately changes, on the Mac only:** X1 to X32.

## 6. Facts from the tree

Read on `897e185e`, before W9 was merged, nothing run: in the settings pages the lines will have moved. `lib/` is left out. "Folder page" is `pages/optimized_folder_content_page.dart`, "DB page" `pages/database_settings_page.dart`, "Sync page" `pages/sync_settings_page.dart`.

**Slice 1, the two ways out**
- **The packages do what is needed**, read in the pinned versions: `file_picker` 13.5.0 (`file_picker_darwin` 2.6.0), `share_plus` 13.3.1, `url_launcher_macos` 3.2.6. The right to write a chosen file is in all four entitlement files. **X19's road:** `NSSavePanel` only returns the path, and the Dart side of the package then writes it (`File(savedPath).writeAsBytes`). `saveFile(bytes: Uint8List(0))` therefore gives the place, and empties the file that stood there; then `openRead` into `openWrite`. `saveFileFromStream` is not supported on macOS. **Home folder** is no `initialDirectory` at all, never `HOME` from the environment. The open panel shows `dialogTitle` as its message; the button's word is `DarwinOptions(acceptLabel:)`. **The picker's rectangle** is Flutter's global logical one as it is. A dismissed picker can be told from a sent file (`ShareResultStatus.dismissed`).
- **The bloc knows neither "called off" nor "made"** (`bloc/import_export/import_export_bloc.dart:38, 65, 96, 123, 153`; the five events carry `share` already). `CalendarExportController._pending` is cleared only by a success or a failure of its own operation: without a state for "called off", one cancelled save blocks that page's exports until the page is left.
- **The dialog has to go before the panel opens**, or it lies under the sheet: a state between "made" and "handed over", sent on the Mac alone. On the Mac the shell's `ImportExportFeedback.ofShell` is the only one that answers (`widgets/app_shell.dart:478`, `widgets/import_export_feedback.dart:68–108`); it returns early for events and the report (X20).
- **A late dialog must know whether it was shown.** The callers of `AppDialogs.showLoading` (`widgets/app_dialogs.dart:316`) pop without asking: with a dialog that never came they would pop the pane's page. `runWithLoading` is at `:334`. The two callers with `loadingContent` (`widgets/folder_row.dart:579`, folder page `:3063`) are not files or databases and stay at once. **Failures append the exception** (`import_export_feedback.dart:119`, `controllers/calendar_export_controller.dart:58`): the Mac leaves it out. `fileSaveFailed` needs a failed write told from a failed export.
- **`cleanupExport`** (`services/import_export_service.dart:691`) deletes a file's folder and a database copy's: call it after a save, done or cancelled. `shareExport` is at `:644`. **`snapshotForShare`** lists the temporary folder before its `try` (`services/database_manager.dart:993`), and on a fresh Mac that folder may not exist: create it first.
- **Suites:** `calendar_export_controller_test`, `import_export_service_export_result_test`, `import_export_archive_stream_test`, `app_dialogs_test`, `database_manager_test`. The feedback widget has none: write it first.

**Slices 2 and 3, the commands**
- **Where:** `widgets/app_menu_model.dart:153–160`; answers in `controllers/list_commands.dart:172` and `pages/optimized_note_editor_page/commands.dart:18`; **and in `_noneOfTheSidebar` (`widgets/app_shell.dart:165`)**, or with the keys in the sidebar Export… takes the open note.
- **Lines in the window:** `widgets/note_row.dart:528`, `widgets/folder_row.dart:500`, `widgets/folder_overflow_menu.dart`, `widgets/note_overflow_menu.dart:161`, `_selectionActions` (folder page `:3717`). A row builds one list for the phone's sheet and the Mac's menu: each new line stands under `MacLayout.active`.
- **The anchor** is taken at the click, before the format's dialog and the wait for the note's writes (`pages/optimized_note_editor_page/note_actions.dart:582`), and clamped into the window when it is used. `_menuOf` has the click (folder page `:3699`), `ListRow.sendCopy` has not (`controllers/list_commands.dart:31`): its signature and every fake of it change. **From the menu bar:** `RingedRows.boxOf` (`widgets/flat_row.dart:74`) gives a built row's box. It is null for a row scrolled away; the selection's button can be hidden under More while the sidebar is folded, and the note's share button can be gone. Each falls to the ⋮ of its bar, which needs a key. **Events** need nothing from their four pages: `CalendarExportController` picks the way. The Calendar page alone does not ask `isPending`.
- **Import…** is answered by the folder page alone (`:2213`); `_pickAndImport` (`:4130`) is private and has to become a function outside the page. The shell answers behind every page; a partner's folder answers "off" and wins. The check of the extension after the pick stays (X23).
- **Flows that turn:** `mac/20` and `24` name the whole File menu, `45` and `56` parts of it; `mac/45` reads Import… as off in All notes and in the Calendar. Suites: `mac_list_commands_test`, `mac_list_menu_test`, `mac_list_picking_test`, `mac_note_commands_test`, `app_menu_bar_test`, `import_export_import_test`.

**Slice 4, Databases and backup**
- **A second `build` over the same State and the same acts**; the phone's branch is not touched. To build from: `SettingsSectionList`, `SettingsYieldingTile`, `FormCaptionSlot`; ⋮ today is a `PopupMenuButton` (DB page `:591`) with the ids `database-menu-*`. `showRowActionMenu` leaves out what is off, and the spec shows Delete off: `showFormMenu`.
- **Export database takes the same copy as the share** (`_shareDatabase`, DB page `:1165`), which goes past the bloc: the door of X24 has to hold it too. **Open folder** runs a process and drops its answer (`:1144`): on the Mac `launchUrl`, as `pages/optimized_note_editor_page/taps.dart:101` does, and its Bool.
- **Quit ANTA** has four readers on the Mac besides Sync page `:1814`: DB page `:837, 940, 1295` and `pages/onboarding_page.dart:255`. `alarm_page.dart` never shows there. **What the last flush writes after a switch** was read and nothing found: a switch is for the next launch, the editor asks whether it is in its database, a late location is dropped. *Delete all* was not followed to its end (§9, 3).
- **Suites:** `database_settings_page_test` (48 cases, the phone), `settings/08_hub_databases`. **No picture of the page exists in either layout.**

**Slice 5, Sync and Sharing**
- **Sharing is a raw push** (Sync page `:2092`): with no navigator in the pane it would lie over the whole window, and `_leave` (`pages/sharing_page.dart:1028–1040`, `_backToSync` `:581`) would find the panel's route and close Settings. It has to be placed, and to leave by its seat (`AppNavigator.push`, `ColumnSeat.leave`). **The step's hold** is `PopScope(canPop: !busy)` today; the panel's hold is W9's G24 (X29).
- **The disc:** `UserAvatar` takes its glyph from its radius (Sync page `:534, 2072`): a parameter for the glyph, and a slot of 16 that lets 24 paint over its sides. **Rings:** a literal 24 at Sync page `:523, 2030` and `widgets/sync_settings_sections.dart:141, 190`; `SyncRowBusyIndicator` is the same size on the phone. **Centred glyphs:** `titleAlignment: top` (Sync page `:1508, 1520`, sections `:300`) was chosen for a title that wraps at zoom 2.0: keep it there. **The sync guide draws the same tiles** (`widgets/guide_sync_try_pair.dart:377`): its heights are proved again after the change.
- **Raw `SnackBar`s:** `widgets/share_list_frame.dart:59`, `controllers/shared_note_copy.dart:55`; `CustomSnackbar.hostOf` (`utils/custom_snackbar.dart:234`) is taken in their place while the context still lives. The first hides the Scaffold's bar alone: an overlay message could stay up beside it. **The sidebar's row** (`widgets/app_sidebar.dart:1005`) has a timer for midnight; the second takes its time from `quotaResetAfter`. **The pairing panel:** the `?` has no size (`widgets/pairing_sheet.dart:114`), Share no anchor (`:195`). It shares text, not a file, and stays on `SharePlus`.
- **Nothing to do** for Sharing's loading and not-syncing states, and for the two panels, which go through the presenter already. Suites: `sync_settings_page_test`, `sync_section_test`, `sharing_page_test`, `pairing_sheet_test`, `share_notice_listener_test`, `settings_navigation_contract_test`, `app_shell_test`, `guide_sync_heights_test`.

**Slice 6, the Report's row:** `widgets/report_body.dart:1422`, a `FormActionRow`; `calendar_report_page_test`, `mac/12_report_detail`. All as W6 leaves them.

## 7. Slices

| | Goal | Owns | Needs | Proofs of its own |
| --- | --- | --- | --- | --- |
| 1 **(second code review)** | The two ways out: save beside share, the anchor, "called off", "made", the one door, 300 ms; every key, id and number of W10 | `import_export_service.dart`, `bloc/import_export/*`, `import_export_feedback.dart`, `calendar_export_controller.dart`, `app_dialogs.dart`, `export_destination.dart` (new), `database_manager.dart` (the temporary folder), the ARBs, `semantics_ids.dart`, `shell_metrics.dart`, `form_metrics.dart` | W9 on `main` | First, by hand on a signed build: a save, a save over a file, the second write into both. Then a fake picker: saved, cancelled, a write that fails; a cancelled save and a second one from the same page; 200 notes saved with their bytes never in one list |
| 2 | Export… and Send a Copy… where they stand | `app_commands.dart`, `app_menu_model.dart`, `list_commands.dart`, `note_row.dart`, `folder_row.dart`, folder page, `all_notes_page.dart`, `selection_toolbar.dart`, both overflow menus, the editor's `commands`, `note_actions` and `views`, `app_shell.dart` | 1 | `mac/20, 24, 45, 56` rewritten; by hand: the picker from a button, a right-click and the menu bar, also with the row scrolled away |
| 3 | Import… everywhere | folder page, `app_shell.dart`, the pick's function (new) | 2 | `mac/45` where Import… was off; a partner's folder stays off; a search over a folder (X28); by hand: both panels, a `.log` |
| 4 **(second code review)** | Databases and backup as a pane | DB page, its robot and suite, `onboarding_page.dart` (the button's word) | 1 | Before anything else, the phone's picture. Then the Mac's: one and two databases, light and dark, 700 in German, zoom 2.0; `flushBeforeAppExit` after *Delete all*, and what then lies in the directory; by hand on the QA database: create, rename, switch, optimize, export, import, Open folder, delete all |
| 5 | Sync and Sharing as panes, the messages, the sidebar's row | Sync page, `sync_settings_sections.dart`, `sharing_page.dart`, `pairing_sheet.dart`, `user_avatar.dart`, `app_sidebar.dart`, `share_list_frame.dart`, `shared_note_copy.dart`, the panel's look while held | 1 | The account's four states in pictures; every way out during a step, before and after 300 ms; a pair that ends with Sharing in front and with one of its panels open; by hand, signed: the browser sheet closed, a download |
| 6 | The Report's export row and the close | `report_body.dart`, `calendar_report_page.dart`, the references, flows | W6; 2 to 5 | §8 |

## 8. Definition of done

Each slice: the gate (`verify` §0), its proofs, its reviews answered. At the close: the `mac` suite whole on a build; the phone's `settings`, `browser`, `sync` and `share` suites; a design review (en, de, ro; light, dark; zoom 1.0, 1.3, 2.0; 1280 × 800 and 700 × 480) of: Sync signed out, waiting, refused, signed in, a step before and after 300 ms, paired and not; Sharing loaded, loading, failed, not syncing; the pairing panel with a code; one and two databases, the menu of the one in use; the menus with Export; on the device the picker's place, the panel's first folder, Open folder. The references (`import-export.md`, `mac-shell.md`, `sync-and-accounts.md`, `feature-areas.md`); a pull request.

**Must not change:** the program's §5.6, the list in §5 above, and on the phone:

| Change | What would notice |
| --- | --- |
| A new state of the bloc reaches the phone: the dialog leaves before the share sheet, or a dismissed sheet stops saying "exported" | `calendar_export_controller_test` for events and the report. For notes and folders **nothing**: a case in slice 1, first |
| The loading dialog comes late on the phone | `database_settings_page_test` in part. Else **nothing**: a case in `app_dialogs_test`, first |
| Export in the phone's row sheet or ⋮ menus | The row's sheet: `optimized_folder_content_page_test`. The ⋮ menus: **nothing**, and `browser/03_long_press` would pass: a case for each, first |
| An anchor handed over on the phone | **Nothing**; it stays null there |
| One State under two builds of the databases' page | Its 48 cases and `settings/08`; of its look **nothing**: the phone's picture is drawn before slice 4 touches the file |
| The centred glyph, the waiting caption | The suites read words, **not places**: pin the glyph's place on the phone before slice 5 |
| The picture's glyph as a parameter | `user_avatar_test`, `row_share_mark_test` |
| Sharing placed in place of pushed; the two raw bars; the temporary folder created | `settings_navigation_contract_test`, `share_notice_listener_test`; the sharing suites; `database_manager_test` |

## 9. Open and deferred

1. **Does the sandbox let the app write the chosen file a second time, and one it replaces?** Slice 1's first step. If not: in one go (X19), and a large folder or database is then held whole in memory while it is saved. **A write that fails half-way over an older file.** The older file is gone by then, by either road. Recommended: delete the half-written one and say `fileSaveFailed`; or leave it and say the same. Slice 1's first step shows whether the delete is allowed.
2. **Who takes the two pages' own search fields** (Sync page `:311`, `sharing_page.dart:342`) **and Sharing's push.** Recommended: whatever W9's slices 2 and 5 did not do is slice 5's. Their reports say.
3. **What *Delete all* leaves behind:** whether the last flush opens a new, empty database. Slice 4's case settles it.
4. **Text typed beside a change of database** (handed over by `docs/macos-editor.md` §9) can wait in memory alone, and the restart asks nobody. Opening Settings stores the note already (P22). Recommended: slices 4 and 5 flush the unsaved work before each switch, before *Delete all* and before the restart after a download, with a case each; or it stays as it is. **Ruled (2027-01-02): flush.** The proof is ready: the editor's walk seed `conflicts phone 445044` (R8 in `docs/macos-editor.md` §9; reduced steps and logs in the hand-off folder's `evidence/w3-seed-445044/`) loses one side of a conflict when the database is switched while the conflict's copy is on its way; slice 4 makes that seed green and keeps its steps as a case.
5. **The sidebar's sync row** has 168 for its text, and five of eight German statuses are longer (`docs/macos-seam.md` §6); the spec does not speak of it. Recommended: slice 5 measures them again and leaves what is cut to the design review; or shorter strings.
6. **The owner's:** the German and Romanian of the nine new strings have had no native reader; "Export database" beside "Optimize Database" and "Share Database" (X26); the eighteen letters, each reversible.
7. **Seen on a build alone:** where the picker stands for a rectangle, for a point and at the window's foot; whether ⌘Q is answered under a save panel; what the open panel leaves on; Open folder on the app's own folder. **A sign-in refused after Settings was closed** may say nothing anywhere: by reading, the answer then reaches only the sidebar's row. Slice 5 looks.
8. **Export report and Share report have no line in the menu bar.** *Export Events (.ics)…* keeps its line in the File menu on Overview, Report and Checks as on the Calendar: W6's plan says so (its V30 and its spec's §5), and that overrides this stream's table where the two differ. Ruled: leave it so.
9. **Left to others:** the notice and its View inside Settings (W9); the Report's page (W6); the sync guide's words (P18). **Faults of the phone, seen and not touched:** a failed import or export shows the exception's text; events and the report say "exported" after a dismissed sheet; a note imported at the top level ends in a bare error; the text about creating a database promises a restart that does not come.
10. **Not in this port:** a dropped file (X18), a remembered folder (X9), the format inside the panel (X10), a restart by itself (X5); and, from the program's §8, a partner's changes on an idle Mac.
