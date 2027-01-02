# ANTA for macOS — W10, the visual spec of sync, sharing and files (2027-01-01)

What a Mac shows for decisions P9, P11, P14 and P22 of `docs/macos-program.md` where files leave and enter the app, and for the panes *Sync & sharing* and *Databases and backup* of the Settings panel, whose frame is the Settings spec's. Everything here holds while `MacLayout.active` is true and for nothing else: a constant that has a phone value becomes a getter that answers by layout, and the phone keeps every size, string, route and id. Lengths are logical pixels. Tolerance is ±1; text widths are ±10 %. Zoom is `TextZoom`, 0.85 to 2.0. New constants, keys and ids are **bold**. No new primitive.

Nothing here adds a setting, a file format or a sync behaviour. What an archive or a backup holds, and every question the phone asks before it overwrites, restores or deletes, stay.

## 1. Files leave the app

**One rule.** *Export* writes the file where the person says: the save panel. *Send a copy* hands the same file to another app: the share picker. Same file, same name, same question about the format. A place offers on the Mac what it offers on the phone, by both roads; where the phone's line already says *export* (events), there is the save panel alone.

| On the phone | File menu | In the window | Ways | File name |
| --- | --- | --- | --- | --- |
| A note's row, the editor's ⋮ and bar | **Export…**, Send a Copy… | the row's menu and the editor's ⋮: Send a copy, then **Export**. The bar's button stays Send a copy | both, after the format question | `<title>.md`, `.json`, `.txt` |
| A folder's row; the folder's ⋮ | the same two, for the ringed row | both menus: Send a copy, then **Export**. Absent at Root, as on the phone | both | `<folder>_<time>.zip` |
| Several rows | the same two, for the selection | the selection's Send a copy stays as it is; Export stands in the menu bar and in the rows' right-click menu | both | `<folder or selection>_<time>.zip` |
| Events: calendar, overview, report, checks | Export Events (.ics)… on the calendar, as built | the pages' ⋮, as built | save panel | `anta_events_<time>.ics` |
| The Report's last row | — | Share report, then a row **Export report** | both | as today |
| The database | — | the databases' pane, §4 | both | `<name>.db` |
| The pairing code | — | Copy, Share | share picker, text | — |
| Charts, word lists | — | nothing, as on the phone | — | — |

- File menu order: Import… · **Export…** · Send a Copy… · Export Events (.ics)…. New command **`AppCommandId.exportFile`**, no shortcut. It is answered where `sendCopy` is and by the same rule: the selection, else the ringed row, else the open note; off with the keys in the sidebar, in a partner's list and under a panel or dialog.
- Icon where a menu draws one: `file_upload_outlined`, the pair of Import's `file_download_outlined`. Send a copy keeps `share_rounded`.
- The format question stays the phone's dialog (Markdown, JSON, Text) and comes before either panel.

**The save panel.** `FilePicker.saveFile` with name, bytes and the one extension; it opens as a sheet of the window and asks itself before it replaces a file. It starts in the folder last saved to or imported from since the app started, else in the home folder (**`ExportDestination.lastFolder`**, memory only).

**The share picker.** `ShareParams.sharePositionOrigin` is the control's rectangle in the window, taken at the click and clamped into the window; the picker opens under it.

| Asked from | Anchor |
| --- | --- |
| A button of a bar, a ⋮, a settings row, a panel's button | its rectangle |
| A right-click menu | the click, 1 × 1 |
| The menu bar | what it means: the ringed row, the selection's Send a copy button, else the open note's ⋮ |

**While and after.**

| Moment | What shows |
| --- | --- |
| The file is made, first 300 ms | nothing (**`ShellMetrics.busyDelay`** 300 ms) |
| Longer | the phone's loading dialog with its text; it goes before the panel or the picker opens |
| Cancelled, the picker closed without a choice, or anything else saved or sent | nothing |
| Events or report saved | the phone's message: `eventsExported`, `reportExported` |
| It fails | the phone's label of that export, without the exception's text; a file that could not be written: `fileSaveFailed` |

While one file is made or read, Import…, Export…, Send a Copy… and Export Events are off and their lines in the window do nothing. A file that was saved leaves the temporary folder at once; one that was sent stays for the sweep, as today.

## 2. Files enter the app

- File ▸ Import… and the folder's ⋮ *Import*, as on the phone. In a folder they import into it. Everywhere else in the window (calendar, All notes, Recent, Counters, Charts …) File ▸ Import… imports at Root; the shell answers it there. Off in a partner's folder and under a panel or dialog.
- The open panel: message line **`importIntoFolder`** or **`importAtRoot`**, button `import`. In a folder it takes `.md`, `.txt`, `.json`, `.zip`; at Root `.zip` alone, because a note needs a folder. Others are dimmed. One file at a time.
- While: after 300 ms the dialog `importingFile`. Done: `importedSummary` with the skipped line, at the content's foot; the list reads itself again in place, and nothing opens. Failed: `importFileError`, same place, without the exception's text. Cancelled: nothing.
- A file dropped on the window or the Dock icon is not in this port.

## 3. Sync & sharing

Rows, order, sections, words and dialogs are the phone's page in the settings kit: Account · Sync · Pairing · Privacy · Held back (only with any) · Cloud copy deletion (only while live). No row is absent. The pane's own search field goes; the panel's searches. Group 508 wide at 760, 400 at 700 × 480.

| Element | Token | Value | Constant (file) |
| --- | --- | --- | --- |
| Row | kit | 40, 50, 65 for a title, one and two lines under it | as is |
| Account's and partner's picture | as today | a disc of 24, glyph 14, centred on the 16 glyph slot, so that its title starts where every title starts | **`FormMetrics.settingsAvatarSize`** 24 (phone 40) |
| Ring in a row | `SyncRowBusyIndicator` | 16 in the glyph slot. Signing in, the pairing row's loading and its invitation take it too, in place of their literal 24 | `rowBusyIndicatorSize` |
| Sync now, Stop syncing | — | glyph centred on the row (today 3 above the title); rows with a second line keep the glyph on the title's line | — |
| Action word (Sign out, Retry) | `primary` | 12, at the row's end; under the text when it does not fit | as is |
| Activity bar | as today | 4 high, over the top edge of the pane's body, under the header's 44; it takes no room | `activityBarHeight` |
| Help `?` | `onSurfaceVariant` | glyph 18 in 28 × 28, in the pane's header; the pairing panel's the same (today 24) | `headerGlyphSize` |

**Signing in.** The row signs in; macOS opens its own browser sheet on the window.

| State | The Account row | Besides |
| --- | --- | --- |
| Signed out | `login_rounded`, Sign in with Google · Not signed in | Delete account and Sync this database are off, each with its reason |
| Waiting | ring 16, Signing in… · **`signingInBrowser`** | the activity bar; 50 high like the other states, so nothing under it moves. Settings can be closed |
| Cancelled in the browser | back to signed out | nothing is said |
| Refused | `error_outline_rounded` in `error`, Sign-in failed · the reason · Retry | the message at the window's foot, as today |
| Signed in | picture, name · id (monospace 11) · Sign out | — |

**A step under way** (`stepInFlight`: starting, joining, stopping, deleting; the download included). Nothing closes the pane from the first moment: ✕, Esc, the scrim, ⌘[, the way back and the left column do nothing. After `busyDelay` they are drawn so: ✕, the whole left column and the way back at `FormMetrics.disabledOpacity`, no hover, and ✕ says `syncBusyLabel`. A step under 300 ms draws nothing. ⌘Q stays. The row that started the step carries the ring; the rows that may not change are off, as on the phone. In a sync that is no step, Settings closes as always.

**Panels and dialogs.** Choosing a cloud copy and Pair with someone are panels of 480 without an anchor, over Settings. Every confirm, Where your data is stored and the restart after a download stay dialogs. The restart dialog's button reads **`exitAppMac`**; the app does not start itself again.

**The pairing panel.** As today: code, time left, Copy · Share · Cancel, "or", the field, Connect. Share opens the share picker under its button. Return in the field connects. "Code copied" stands at the window's foot. The panel closes itself when the pair is made, and the row below reads Paired with {name}.

**Sharing** is one level down: way back `sharingSettings`, title `sharingWithTitle(name)`, `?` at the end. Sections and rows are the phone's: You share · {name} shares with you · How shared things look · Alerts · Pairing. The choices and switches are the Settings spec's (28 high; switch at 0.75). Categories, Single events and Folders open as panels; Alerts opens its menu at the row; Stop sharing everything and Unpair keep their dialogs and end the group in `error`. Ends the pair, the pane goes back to Sync & sharing.

| State | Sharing |
| --- | --- |
| Loading | rows at full height, the second line empty; no ring |
| Could not be read | `shareLoadFailed` over the groups |
| This database does not sync | the rows at 38 % with the reason; a click leads back to Sync & sharing |
| Unpaired | there is no Sharing pane; the Pairing row reads Not paired · Share with someone and opens the pairing panel |

## 4. Databases and backup

The phone's cards become groups of the settings kit, in the phone's order. No filled button, no list that scrolls inside the pane.

| Group | Rows | Height |
| --- | --- | --- |
| Available databases (`availableDatabases`) | one per database: glyph `dataset_rounded` `primary` when in use, `dataset_outlined` `onSurfaceVariant` else; name; under it size • date; at the end ⋮ 28 × 28, glyph 16 | 50 |
| | in use: name w600, and `check_rounded` 16 `primary` 6 before the ⋮ | |
| | `add_rounded` Create new database; `file_download_outlined` Import database | 40 |
| Statistics | Size, Last modified: value at the end, 13 `onSurfaceVariant` | 40 |
| | Location: the path under it, wraps, can be selected; at the end `copy_rounded` and `folder_open_rounded`, 28 × 28, glyph 16, tooltips `copyPath`, `openInFinder` | 65 |
| Maintenance | Optimize database · `databaseReclaimable` in a slot that keeps its height | 50 |
| | **Export database** (`file_upload_outlined`): save panel; Share Database (`share_rounded`): share picker under the row | 40 |
| Danger zone | Delete all data in `error` · `dangerZoneDesc` | 65 |

- Rows take the keys the page has; the titles above are written in this spec's own capitals, the strings stay. At the end a row keeps 8 after its 28 button.
- ⋮ and a right click open the same menu: Switch to this database, Rename, Delete (`error`). In use: no Switch, and Delete is off, as on the phone. A database's row itself does nothing when clicked, as on the phone; it takes no hover.
- Dropped here: the line "Select which database to use …", the paragraph about optimizing and `shareDatabaseDesc`.
- There is no pull to refresh: after every act the lists and figures are read again in place, and nothing blanks. Restore is Import database, as on the phone: it adds a database and never replaces one.
- Dialogs, as on the phone: both names, the confirms of switch, delete and delete all, the loading ones (after `busyDelay`), the import's progress with Cancel, the restart.
- Open folder uses `launchUrl` on the folder; refused: **`openFolderFailed`**. No database command in the menu bar.

| State | What shows |
| --- | --- |
| First read | the pane's title and an empty body; after 300 ms one ring 16 in the middle |
| One database | its row, in use; Delete is off |
| Any act done or failed | the phone's message, at the window's foot |

## 5. Messages, the shared sign, the notice

- With Settings open a message stands at the window's foot (`SnackbarArea.window`), else at the content's foot. The two places that still build a raw `SnackBar` (the shared-lists frame, the copy of a shared note) go through `CustomSnackbar`.
- The sign on shared rows is the notes list spec's. The sidebar draws none on a person's own shared folders; a partner's stand under "From {name}".
- The share notice stands at the content's foot; View opens Settings at Sharing. A pane with something unsaved is asked first. With Sharing in front, the notice only reads the pane again.
- The sidebar's sync row wakes itself once when a quota pause ends, in place of waiting for the next resume or day.
- The Mac rings nothing for a share and asks for no permission (P11).

## 6. Zoom, width, language

- 1.0 to 1.3: every row keeps its form; German and Romanian fit at 760 and at 700 × 480.
- 2.0: rows 52, 82, 112; an action word goes under the text; the path is never cut and takes four lines (row about 172); glyphs, rings and the 24 disc keep their size. At 700 the value of Last modified goes under its title.
- The open and save panels and the share picker follow the system's language and text size, not ANTA's.

## 7. Semantics

| Control | Label, role | Id |
| --- | --- | --- |
| Export in a row's menu, a folder's ⋮, the editor's ⋮ | its word, menu item | **`row-action-export`**, **`folder-menu-export`**, **`editor-menu-export`** |
| Export report | its word, button | **`report-export`** |
| Database row | name, size and date; `selected` when in use; not a button | `database-row-<name>` |
| ⋮ | its tooltip, button | `database-more-<name>` |
| Export database, Share Database | title, button | **`database-export`**, `database-share` |
| Copy path, Open folder | tooltip, button | **`database-copy-path`**, **`database-open-folder`** |
| ✕ during a step | `syncBusyLabel`, button, disabled | the panel's |
| Signing in | one node: title, caption, then `syncBusyLabel` as its value; live region | as today |

All ids the pages have stay. The focus ring is the kit's, 2 `primary`; order is top to bottom, a row's ⋮ right after the row.

## 8. Strings

| Key | en | de | ro |
| --- | --- | --- | --- |
| **`menuExport`** | Export… | Exportieren … | Exportați… |
| **`exportFile`** | Export | Exportieren | Exportă |
| **`exportReport`** | Export report | Bericht exportieren | Exportă raportul |
| **`exportDatabase`** | Export database | Datenbank exportieren | Exportă baza de date |
| **`importIntoFolder`** | Import into “{folder}” | In „{folder}“ importieren | Importă în „{folder}” |
| **`importAtRoot`** | Import folders from a .zip file | Ordner aus einer ZIP-Datei importieren | Importă foldere dintr-un fișier .zip |
| **`signingInBrowser`** | Continue in the browser window. Close it to cancel. | Weiter geht es im Browserfenster. Zum Abbrechen schließen. | Continuă în fereastra browserului. Închide-o ca să renunți. |
| **`exitAppMac`** | Quit ANTA | ANTA beenden | Închide ANTA |
| **`fileSaveFailed`** | Couldn't save the file | Die Datei konnte nicht gespeichert werden | Fișierul nu a putut fi salvat |
| **`openFolderFailed`** | Couldn't open the folder | Der Ordner konnte nicht geöffnet werden | Folderul nu a putut fi deschis |

Strings of these surfaces that name a phone or a gesture: `syncManualIdle`, `syncAutomaticOffDesc`, `sharedEventCaption`, `syncStopReceivedLine` have their Mac form in the Settings spec. `dataNoticeShared`, `shareStopAllConfirm` speak of the partner's phone: unchanged. `syncKeywords` are words to search by: unchanged. The sync guide's strings stay (P18).

## What stays

The phone, whole. The formats, names and contents of every file. The questions before a write. The order of rows. The editor bar's share button. The selection bar. The pairing panel's order. `SemanticsIds`. The palette.

## Lettered defaults

| | Taken | The alternative |
| --- | --- | --- |
| A | Export… beside Send a Copy…, in the menu bar and in the window's menus | Send a Copy… alone; or one line that opens the save panel |
| B | Events are only saved, never sent | both ways for events too |
| C | Import… works everywhere and lands at Root outside a folder; there only `.zip` | on in a folder alone |
| D | The databases' pane is rebuilt as settings rows | the phone's cards at the pane's width |
| E | The restart button says Quit ANTA; the app stays closed | "Exit App"; or the app starts itself again (native code) |
| F | A caption says to go on in the browser and how to cancel | "Signing in…" alone |
| G | During a step ✕ and the left column are dimmed after 300 ms | they look normal and do nothing |
| H | The word is Export… | Save As… |
| I | The save panel starts in the last folder used since the start, else home | the system remembers it after quitting too: about 30 lines of native code |
| J | The format is asked by the phone's dialog, before the panel | a pop-up inside the save panel: native code |
| K | Nothing is said after a save, but for events and the report | "Saved" after each, with Show in Finder |
| L | The loading dialogs of files and databases wait 300 ms | at once, as on the phone |
| M | No database command in the menu bar | File ▸ Export Database… |
| N | A database's row does nothing when clicked | a click asks to switch |
| O | The account's and the partner's picture is a disc of 24 | 40, as on the phone; its text then starts 24 further in |
| P | Three explaining texts of the databases' page are dropped | kept as captions, two to four lines each |
| Q | The selection bar gets no Export button | a fifth button |
| R | A dropped file does nothing | import by drop: a new package |
