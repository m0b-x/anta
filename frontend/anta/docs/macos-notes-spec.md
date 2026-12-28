# ANTA for macOS — W2, the notes list's visual spec (2026-12-26)

The numbers of `docs/macos-notes.md` §4, from real-font renders of the pages as they sit in the Mac's columns today and of a prototype on the app's own tokens. For the Mac layout only (`MacLayout.active`); no phone value changes. It fills in decisions N1–N12 of the notes record. Sizes are in points at text zoom 1.0. Tolerance is ±1 pt, except heights given as "min" (floors) and colours (exact roles). "New" marks a constant, id or string that does not exist yet; everything else does. Unless another file is named, new constants go in `lib/constants/shell_metrics.dart`.

## 1. Grounds

| Element | Value |
| --- | --- |
| List column, its toolbar included | `SurfaceRoles.rowGroup`; also the Scaffold background of the folder page, All notes and Recent when seated (the phone keeps `pageGround`) |
| Detail column / sidebar card | `surface` / `pageGround`, as built |
| Rows | flat, no card: `ContentRowShell.isFlat` |
| List body | top padding 6 (new `listTopPadding`), bottom 8 (new `listBottomPadding`) |

## 2. The list toolbar

A pinned bar in the Scaffold's `appBar` slot, not a collapsing sliver. `UnifiedAppBar` needs `titleSpacing` and `centerTitle: false` passed through, because Material centres a title on macOS beside fewer than two actions.

| Element | Token and value | Constant |
| --- | --- | --- |
| Height | 52 | `AppBarMetrics.toolbarHeight` |
| Padding | start 18, end 8 | `toolbarListPadding` |
| Title | 15 / w600, `onSurface`, line 18, letter spacing 0, one line, ellipsis | `AppBarMetrics.titleFontSize`, `titleFontWeight` |
| Subtitle | 11 / w400, `onSurfaceVariant`, line 14, letter spacing 0, one line, ellipsis | `toolbarSubtitleSize` |
| Title block | both lines start-aligned, centred in the bar as one 32 pt block; tooltip = title and subtitle in full | new widget `ToolbarTitle(title, subtitle)`, the only new primitive |
| Buttons | 28 square, glyph 18 `onSurfaceVariant`, 2 before each | `toolbarButtonSize`, `AppBarMetrics.glyphSize`, `toolbarListGap` |
| Button hover / focus | the theme's overlay, radius 6 | `toolbarButtonRadius` (exists, unused): set as the shape in `AppTheme._macIconButton` |
| Bottom edge | no line at rest; a 1 pt `rowDivider` overlay while the list is scrolled, taking no height, under whatever is pinned below the bar (the path line, a partner's line) | `columnHairline` |

The subtitle is `folderAndNoteCount`, `folderCountLabel` or `noteCountLabel`, the counts of the phone's bottom bar.

| Place | Buttons, in order |
| --- | --- |
| Folder | New folder `create_new_folder_outlined` · New note `note_add_outlined` · More `more_vert` |
| Root | the same; New note stays in place, disabled (`onSurface` at 38 %) |
| All notes, Recent | More |
| A partner's folder | New folder and New note disabled; the partner line stays, under the toolbar |
| Any folder, sidebar folded | New note · More, with New folder as More's first entry |
| Root, sidebar folded | New folder · More (N18) |

More loses Settings and gains Refresh. It keeps the badge with the number of recent moves, offset (8, −7) so that the glyph stays readable (`toolbarBadgeOffset`).

**Sidebar folded.** The bar's start is `ToolbarEnds.leading`: the window's buttons 79 + `sidebarShowExtent` 48 = 127, with no further 18. The title then has 105 pt.

**A folder below the sidebar's two levels:**

| Element | Value | Constant |
| --- | --- | --- |
| Back control | chevron alone, 30 × 28 (4 + 18 + 8), `onSurfaceVariant`, hover radius 6; the title it leads to is its tooltip and semantics value | `backPadding`, `backGlyphSize`, `backHeight`, `backRadius` |
| Its place | 8 from the bar's start, 4 before the title; with the sidebar folded it follows the 127 directly | `backInset`, `backTitleGap` |
| Path | its own line under the toolbar, min 28, start and end 18; 11 / w400 `onSurfaceVariant`, one line, ellipsis; "Training › Winter block", without the open folder | new `pathLineHeight` 28; `RowMetrics.pathLaneFontSize` |
| Path, used | one target for the whole line, opening the phone's ancestor menu; hover fill inset 8, radius 6 | `listInset`, `toolbarButtonRadius` |

## 3. Rows

Shared by both kinds: fill, hover and ring are inset 8 (`listInset`) from the column with radius 8 (`listRowRadius`); content is 10 (`listRowInset`) inside that, so text starts at 18, under the toolbar's title.

| Element | Folder row | Note row |
| --- | --- | --- |
| Height | min 36 (`RowMetrics.singleLineMinHeight`) | min 50 (`twoLineMinHeight`); with the path lane 65 |
| Padding | horizontal 10, vertical 4 (`listSingleLinePadding`) | horizontal 10, vertical 6 (`listTwoLinePadding`) |
| Leading | `folder_outlined` 18 `primary`, then 10 (`RowMetrics.glyphSize`, `gap`) | none |
| Title | 13 / w400 `onSurface` | 13 / w500 `onSurface` (`titleFontSize`) |
| Second line | none | 2 below (`lineGap`); 11.5 (`secondLineFontSize`): date w500 `onSurface`, " · ", preview w400 `onSurfaceVariant` |
| Path lane (All notes, Recent) | none | above the title, 11 `onSurfaceVariant` |
| Trailing | count 11, tabular figures, `onSurfaceVariant` (now `outline`, 4.33:1 on this ground in light); 10; `chevron_right` 12 `onSurfaceVariant` | label dot 10, 10 after the text; the label's stripe style keeps its 3 pt edge, clipped by the row's radius |
| Divider | 1 pt `rowDivider`, start 38, end 10 inside the inset | start 10, end 10 |
| Cut at its end | the name, in full in a tooltip on it | the title and the path, each the same (`CutTextTooltip`); what is not cut has none |

Section label ("Folders", "Notes"): text style as on the phone, start 18 (`listTextInset`), 6 below. 14 between two groups (`RowMetrics.groupGap`). A partner's read-only line over the rows starts and ends at 18 too.

A partner's face without a photo stands on a `rowGroup` disc while its row is filled: its own, `primaryContainer`, is the fill's tone (1.00:1).

**States**

| State | What is drawn |
| --- | --- |
| Hovered | the theme's `hoverColor` (4 %) in the row's rounded shape; nothing over a filled row |
| Current (open note) | fill `secondaryContainer`; title and date `onSecondaryContainer`; preview and path stay `onSurfaceVariant` |
| Selected | the same fill and colours; no check glyph; the folder's glyph and count stay as they are. While a selection is active the current fill is not drawn, so the fill always marks what the detail column is about |
| Focused by the keys | a 2 pt `primary` ring inside the row's edge, radius 8, over a fill if there is one; only in the traditional highlight mode; the InkWell's `focusColor` is transparent. New `focusRingWidth` 2 |
| Drop target | the ring and the fill together; what is dragged is a chip with the count, 12 to the right of the pointer and 8 below it (`dragChipOffset`), 10 and 5 around its words (`dragChipPadding`) |
| Dragged | what goes with the drag at 40 % (`draggedOpacity`). Lifted by a handle, the row has their number over its fill's start corner, 2 in and 6 above it: 11 / bold `onPrimary` on `primary`, 6 and 2 around it (`dragBadge…`), clamped as the toolbar's text (§8) to stay off the title |
| A partner's, while rows are picked | the row at 38 % (`FormMetrics.disabledOpacity`), its ring at full strength |
| Divider next to a filled or ringed row | not painted, above and below; its 1 pt stays, so nothing moves |

The scrollbar, the sidebar's too, is 7 wide at the column's edge (`rowsScrollbar`): Material's own lies over the ring.

**Drag handle** (every row of a group in the order made by hand, but for a partner's; N30): `drag_handle` 18 `onSurfaceVariant` in a 28 slot (`FormMetrics.dragHandleGlyphSize`, `dragHandleSlot`), 2 before it and 2 to the fill's end. It takes the chevron's place on a folder row and the count does not move. A label dot moves 22 toward the start.

## 4. The sidebar's folder rows

Height 28, radius 6, horizontal padding 8 (`sidebarRowHeight`, `sidebarRowRadius`, `sidebarRowPadding`). Offsets are from the row's start edge.

Root: no chevron, glyph at 8, label at 32. Top folder: chevron in a 12 slot at 8 (left empty when the folder has no children), glyph at 28, label at 52. Child: no chevron, glyph at 48 (+20, `sidebarIndent`), label at 72.

| Element | Value |
| --- | --- |
| Chevron | `chevron_right_rounded` / `expand_more_rounded`, drawn at 16 (new `sidebarChevronGlyph`) centred in the 12 slot (`sidebarChevronSize`), `onSurfaceVariant`, and `onSurface` while the pointer is at it; its target is the row's first 28 pt, and it unfolds without opening the folder |
| Glyph | `folder_outlined` 16 (`sidebarGlyphSize`) `primary`, on Root and on the selected row too |
| Label | 13 / w400 `onSurface`, no letter spacing, one line, ellipsis; the whole of it in a tooltip where it is cut, a heading's too |
| Count | 11 (`sidebarCountSize`), tabular, `onSurfaceVariant`, 8 after the label, end 8; the same number the list shows for that folder; 0 is shown. All notes has one too. Root has none |
| Selected | fill `secondaryContainer`; label and count `onSecondaryContainer` |
| Hovered / focused | as the sidebar's other rows |
| The list of them | scrolls as wide as the card, its bar in the 8 beside the rows; 8 under the last row, and round a row that is brought into sight (new `sidebarListClearance`) |

## 5. A selection

| Element | Value |
| --- | --- |
| Title / subtitle | the folder's name stays; the subtitle becomes "3 selected" |
| Buttons | Move `drive_file_move_outline` · Label `label_outline` · Send a copy `share_outlined` · Delete `delete_outline` in `error`; sizes and gaps of §2; the title has 154 pt |
| Sidebar folded | Move · Delete · More, which holds Label and Send a copy; the title has 75 pt. With a way back too, Move · More, which holds Delete as well: a third button would cut the count in every language |
| Below the second level | the back control and the path stay |
| Detail column | `library_books_outlined` 40 `outline`, 12, then "3 selected" 15 / w600 `onSurface`, letter spacing 0, where the glyph and the words of an empty column stand (§7); 12 under them a text button, "Clear selection". No note's buttons in the toolbar, the search field stays |
| The same, nothing picked in the mode | "Click rows to select them", and the button is "Cancel"; the toolbar says "0 selected". At a zoom of 2.0 in the 700 window the sentence takes two lines, and glyph and words stand half a line higher |

## 6. Search

**Field**, at the end of the detail toolbar: end 12, 8 before it.

| Element | Value | Constant |
| --- | --- | --- |
| Size | 28 high, as wide as the detail less 360, at least 140 and at most 200 (N51). The shell reserves it through `ToolbarEnds.trailing` | `searchFieldWidth`, `searchFieldHeight`, `searchFieldNarrowWidth`, `searchFieldRoomBeside` |
| Resting | fill `surfaceContainerHigh`, radius 14, no border; `search_rounded` 14 `onSurfaceVariant` at start 10, then 6; hint `searchNotes`, or `search` where that is not drawn whole, 13 `onSurfaceVariant` | `searchFieldGlyph` |
| Focused | the same, with a 2 pt `primary` ring inside its edge | `focusRingWidth` |
| With text | 13 `onSurface`; clear `cancel_rounded` 14 `onSurfaceVariant` in a 28 square at the end, only while there is text | |

**List toolbar while there is an answer:** title "Search", no buttons, no back control and no path. The subtitle is the number of notes (`noteCountLabel`), "100+ notes" at a hundred, the most that are listed (`noteCountOrMore`, `SearchConstants.windowHitLimit`), and "… in all folders" while the chip is there and off (`notesInAllFolders`).

**Scope strip** under it: min 36 (`FormMetrics.chipTapTarget`), horizontal 18, vertical 4, scrolling sideways when it is too long, by a wheel that turns up and down too. The keys in it are said by the ring alone; its `focusColor` is transparent.

| Element | Value |
| --- | --- |
| Scope chip | the folder's name; 28 high, radius 8, horizontal padding 10, text 12, glyph 14, 6 between (`FormMetrics.chipHeight`, `chipRadius`, `chipFontSize`, `chipGlyphSize`); at most half of the strip, then ellipsis (`searchChipShare`), so that with many colours one is cut by the edge and says there are more |
| Off (default) | 1 pt `outlineVariant`, `folder_outlined`, text and glyph `onSurfaceVariant` |
| On | fill `secondaryContainer`, `check_rounded` in the same slot, text and glyph `onSecondaryContainer`; the width does not change |
| Absent | when the search began on Root, All notes or Recent |
| Label dots | after 10, a 1 × 18 `rowDivider`, and 10: the phone's dots, 12 in 28 targets, with the phone's selected ring. The phone's "Everywhere" chip is not shown. Without the scope chip the strip begins at 10 (`searchDotsStart`), which puts the first dot at 18, under the bar's text |

**Result row**: a note row of §3 (min 50, same states). First line the title; second line the folder's name w500 in the title's colour, at most a third of the line (`searchFolderShare`), then " · " and the snippet in `onSurfaceVariant`. The snippet is the place in the text that says most of what the title does not, its words at most 40 characters from the first (`searchHitReach`). It starts at most 12 characters before the hit, with "…" where it was cut (new `searchHitLead` 12, in `lib/constants/search_constants.dart`). A title is cut in the same way where its first hit would be past the line's end, and is whole in its tooltip and its semantics. Every word looked for is marked in both lines, words with nothing but spaces between them as one. A hit is `primary` at 20 % behind the text (new `searchHitTint` 0.20), its letters `onSurface`, or `onSecondaryContainer` on the current row. The phone's hit colour, `primaryContainer`, cannot be told from the current row's fill (1.00:1). The headers "Titles" and "In text" stay, as section labels.

**No results**: §7's form with `search_off_rounded` and `noSearchResults`; the strip stays above it.

**While the index is behind** (`searchStillIndexing`): over the first header, with 6 above it and 14 below (`listTopPadding`, `RowMetrics.groupGap`), or it reads as a line of that header.

## 7. Empty states

One form, centred in its column: glyph 40 `outline`, 12, text 13 / w400 `onSurfaceVariant`, centred, wrapping; padding 32 all round (new `emptyGlyphSize`, `emptyGap`, `emptyPadding`). The `RowMetrics.emptyState*` values serve other pages and stay.

- Empty folder: `note_add_outlined`, `emptyNotesHint`. Empty Root: `folder_open`, `emptyFoldersHint`. Empty All notes and Recent: `notes`, the count at zero ("No notes").
- Detail with no note open: `description_outlined`, new "No note open"; the toolbar holds the search field alone.
- `createFromBarBelow` is not shown on the Mac: there is no bar below.

## 8. Zoom and narrow windows

| Element | Behaviour |
| --- | --- |
| Toolbar text and search field text | clamped at 1.34 (new `toolbarMaxTextScale`): the title block is 41 at 1.3 and 43 at the clamp, inside 52 |
| Rows | text grows with the zoom, one line each with ellipsis. Without the divider: note row 50, 59 at 1.3, 84 at 2.0; folder row 36, 36, 45. Glyphs keep their size |
| A menu's entry | 4 above and below its text (`FormMetrics.menuRowPadding`): 28, 28, 38; more where the text takes two lines |
| Path line, chips, section labels | grow with the zoom; the path line and the strip push the list down |
| Sidebar count | not painted from 1.3, on All notes and on every folder, but still spoken: the name needs the room (128 pt instead of 105) |
| Result row | from 1.5, three lines: title, folder, snippet, so that the hit stays in view; 119 at 2.0 |
| Under `foldWidth` (1000) | the sidebar folds: the shorter button sets of §2 and §5; the field gives way below 861, where the detail has less than 560, and is at 140 from 801 down |

## 9. Semantics and strings

| Element | Role and label | Identifier |
| --- | --- | --- |
| Toolbar title | heading, level 1 (`AppBarHeading`); the subtitle read after it. The search field is not a heading | |
| Buttons | button, tooltip as label | `create-folder`, `create-note`, `folder-more`, `selection-label`; `selection-move`, `-send-copy`, `-delete`, in More as in the bar |
| The detail's count | read out as it changes (`liveRegion`), the toolbar's is not; its button | `selection-cancel` |
| Custom Order in a sort menu | as the other choices | `browser-sort-folder-custom`, `browser-sort-note-custom` |
| Back / path | button, value = the title it leads to / button, the full path | `shell-list-back` / new `shell-list-path` |
| Row | button; `selected` for the current and for the selected row | `browser-row-<id>`, `browser-drag-handle-<n>` |
| A row's menu | the phone's action ids, and `row-action-label`; on a partner's folder one entry, off, whose label says why | `row-action-reason` |
| Sidebar folder | button, "name, count", `selected`, and `expanded` where it holds others | `sidebar-root`; `sidebar-folder-<id>` |
| Its chevron | button, `expanded`, "Show subfolders" / "Hide subfolders" (new), the folder's name as its hint | `sidebar-folder-fold-<id>` |
| Search field, clear, chip | text field, named `searchNotes` whatever its hint says; button `clearSearch`; toggle with `searchInFolder` and the folder's name as label and tooltip | `search-field`; new `search-clear`, `search-scope-folder` |

New strings, en / de / ro: "{count} selected" / "{count} ausgewählt" / "1 selectat", "{count} selectate" (plural) · "No note open" / "Keine Notiz geöffnet" / "Nicio notiță deschisă" · the two chevron labels · "Click rows to select them" / "Zum Auswählen auf Zeilen klicken" / "Fă clic pe rânduri pentru a le selecta" · "Clear selection" / "Auswahl aufheben" / "Anulează selecția" · "{count}+ notes" / "{count}+ Notizen" / "{count}+ de notițe" · "{notes} in all folders" / "{notes} in allen Ordnern" / "{notes} în toate folderele".

## 10. What stays

- A row's content and order: title, second line, date, label dot or stripe, the shared mark and the partner's face. Today's rows have neither a ⋮ nor a pin, so nothing is removed from them.
- The palette, `SurfaceRoles`, every existing identifier, the column widths, the sidebar's other rows.
- The phone's bar, bottom bar, FAB, selection bar, chips and hit colour.

## 11. Defaults

Each was taken as drawn by the lead on 2026-12-26 and can be reversed on its own; the owner overrules any with its letter. M, and the clamp on the toolbar's text in §8, are the whole Mac's and so the seam's to build, not this workstream's. Known and accepted with E: the row's fill is 1.23:1 against the list in light and 1.75:1 in dark, under the 3:1 a state indicator should have by itself; a selection is also said by the toolbar's count, the detail column and the row's semantics. On that fill in light, five label colours are 2.60 to 2.95:1; the 1 pt edge round the dot holds 3.14.

| | Default | Alternative |
| --- | --- | --- |
| A | The back control is the chevron alone and the path has its own line | The parent's title beside the chevron (up to a third of the bar) and no path line |
| B | With the sidebar folded, New folder moves into More | Three buttons and a 75 pt title |
| C | With the sidebar folded, a selection shows Move, Delete and More | Four buttons and a 45 pt title |
| D | Under a selection the title stays the folder's name and the count is the subtitle | "3 selected" as the title |
| E | One fill for the current and the selected row, without a check glyph | A check glyph in the leading slot |
| F | Hover is the theme's 4 % | 8 % |
| G | A child's glyph is a full 20 further in than its parent's | Aligned under the parent's glyph |
| H | Sidebar folders, Root included, take the list's outlined glyph in `primary` | The filled glyph in `onSurfaceVariant`, as Root has now |
| I | All notes shows its count; counts are hidden from zoom 1.3 | No count on All notes; counts at every zoom and shorter names |
| J | One scope chip, off at first, followed by the phone's label dots | A pair of chips, "All notes" and the folder, without dots |
| K | Results take two lines, and three from zoom 1.5 | Two lines at every zoom, with the hit often cut off |
| L | The hit is `primary` at 20 % | 26 %, whose text falls to 4.31:1 in dark on the current row |
| M | Toolbar glyphs are `onSurfaceVariant` and buttons have radius 6 on every page of the Mac | Only on the notes list |
| N | New note is disabled at Root | Absent at Root |
| O | The empty detail column says "No note open" | A blank column |
| P | A hairline under the toolbar while the list is scrolled | No line |
