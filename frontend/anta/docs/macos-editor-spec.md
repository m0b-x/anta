# ANTA for macOS — W3, the editor's visual spec (2026-12-26)

The numbers of `docs/macos-editor.md` §4, for E6–E10 of that record, from real-font renders of the editor as it sits in the Mac's columns today and of a prototype on the app's own tokens. Everything here holds while `MacLayout.active` is true and for nothing else: "Mac value" means a getter that answers by layout and keeps the phone's number on the other side. Lengths are logical pixels. Tolerance is ±1 unless a line says otherwise; text widths are ±8 % (the system font is wider than Roboto). Zoom is `TextZoom`, 0.85 to 2.0; "fixed" means the same at every zoom.

From the top of the detail column: toolbar 52, one row of 36 with a 1 px hairline under it, then the text to the window's bottom edge. Toolbar, row and text share one ground, `surface`. Nothing is docked at the bottom. The row's height never changes with its content or the zoom, so the text starts at 89 with the format bar, the suggestions or the find field in it.

## 1. The toolbar

| Element | Token | Value | Constant (file) |
| --- | --- | --- | --- |
| Bar | ground `surface`, no scroll tint, no line under it | 52 high, fixed | `AppBarMetrics.toolbarHeight`; the page's `ValueListenableAppBar` passes it as `preferredSize` (its default, 56, starts the body 4 too low) |
| Side padding, gap between actions | — | start 22, end 12; 4 | `ShellMetrics.toolbarDetailPadding`, `toolbarDetailGap` (exist, unread until now) |
| Title | 15 / w600, `onSurface` | one line, ellipsis, text starts at 22 | `AppBarMetrics.titleFontSize`, `titleFontWeight` |
| Title's target | `InkWell`: hover 8 %, focus and pressed 10 % of `onSurface` | radius 6, 28 high, 4 either side of the text, inside the 22 | `ShellMetrics.toolbarButtonRadius`, `toolbarButtonSize` |
| Shared sign (a note I share) | `Icons.group_rounded`, `onSurfaceVariant` | 10, 8 after the title | `RowMetrics.shareMarkSize`, `shareMarkGap` |
| Save status | table below | slot 14 × 14, 8 after the title (or the sign), never at the far end | `AppBarMetrics.saveStatusSlotSize`, `saveStatusGap` |
| Action buttons | glyph `onSurfaceVariant` | 28 × 28, glyph 18, fixed | `ShellMetrics.toolbarButtonSize`, `AppBarMetrics.glyphSize` |

| Status | Drawing | Spoken, and the tooltip on hover |
| --- | --- | --- |
| Saved | `cloud_done_outlined` 14, `onSurfaceVariant` at full strength (at half strength it was 2.4 : 1) | `saveStateSaved` |
| Unsaved | dot 8, `primary` | `saveStateUnsaved` |
| Saving | `sync` 14, `tertiary` | `saveStateSaving` |
| Failed | `error_outline` 14, `error` | `saveStateError`, the only live region |
| Read-only | nothing, and no slot | — |

Actions, from the left. No Search button (⌘F and the Edit menu), no menu button, no drawer.

- **Preview**, only when the page can preview. A toggle: off `visibility_outlined`; on `visibility` in `onSecondaryContainer` over `secondaryContainer`. Tooltip `previewMarkdown` in both states, `selected` in the semantics. The filled glyph carries the state (the ground alone is 1.2 : 1 in light).
- **Send a copy**, `share_outlined`, tooltip `shareNote`. In a column under 460 wide (`ShellMetrics.toolbarRoomyFrom`) in **More** alone, which has it at every width (E64).
- **More**, `more_vert`, the existing `NoteOverflowMenu` without its Settings row.
- **One level deeper:** `ShellBackButton` stands at its own 8 inset; the title's target follows after `backTitleGap` 4. The back label takes at most a third of the bar and never more than 140 (D39), and its text scale stops where the title's does, 1.34, so the way back never reads larger than the title.
- **Sidebar folded, no list:** the title starts after `ToolbarEnds`' reserved start; 22 is the minimum, not an addition. At 700 wide it starts at 149.
- **Zoom:** the title's scale stops at 1.34 (`AppBar`'s own clamp). What gives way is the title, by ellipsis, after *Send a copy* in a narrow column; status and the other actions keep their size.
- **Semantics:** the title is a button, its label the note's name and its hint `editTitle`; the tooltip has both, the name whole (E40, E63). On a read-only note it is plain text, and the tooltip the name alone. New identifiers: `editor-title`, `editor-preview`, `editor-share`. Kept: `editor-more`, `shell-detail-back`.

## 2. States of a button, toolbar and row alike

One style, in `AppTheme._macIconButton`.

| State | Drawing |
| --- | --- |
| Rest | no ground, glyph `onSurfaceVariant`; every ground below is a rounded rectangle, radius 6, filling the 28 × 28 |
| Hover, pressed | glyph colour at 8 %, at 10 % |
| Keyboard focus | glyph colour at 10 % and a 2 px `primary` line inside the shape (the fill alone is 1.2 : 1) |
| Disabled | glyph `onSurface` at 38 %, no hover, basic arrow |

The tooltip stands below the button. A click on a button of either bar leaves the caret and the selection in the text.

## 3. The markdown bar

The row: ground `surface`, 4 + 28 + 4, then the hairline in `rowDivider`, the colour of the line between the columns. `AppTheme.editorBarDecoration` draws its line at the bottom on the Mac.

| `MarkdownBarMetrics` | Phone | Mac |
| --- | --- | --- |
| `buttonSize` (and `reorderChipMinHeight`, which follows it) | 48 | 28 |
| `glyphSize`, `letterGlyphSize` (B, I, H); both fixed | 24, 20 | 18, 15 |
| `buttonGap`, new | 0 | 2 |
| `sidePadding`, `edgeFadeExtent` | 12, 24 | 16, 28 |
| `verticalPadding` (reads `AppTheme.editorBarVerticalPadding`) | 3 | 4 |
| `dividerHeight`, `dividerGap`, `singleRowDividerGap` | 24, 4, 8 | 16, 6, 6 |

- **Colours:** glyphs `onSurfaceVariant`; undo and redo follow §2 when off; dividers `outlineVariant`, 1 wide.
- **Split bar:** when both parts fit, they stand from the left at their own width with the divider between them. When they do not, the shortcuts take the user's ratio or whatever the tools leave free, whichever is more, and never more than they need. Each part scrolls by itself.
- **Scrolling:** the wheel (either axis) and the trackpad move the part under the pointer. A part fades over 28 at an edge that hides something, and at no other: a whole button, whose sides are blank ground (E40). No scrollbar.
- **Preview:** the tools only, in the same row, so the text's top does not move.
- **The user's bar** (order, hidden buttons, ratio, one row or split) is read as it is. The heading menu opens below its button; the panel that reorders the buttons opens in the row's place and grows downwards, its line at the bottom. Its chips are of one height and lift at once under the mouse, with the hand that grabs.
- **Semantics:** as today, `editor-toolbar` around the row, whatever stands in it.

**Suggestions**, in the same row in place of the buttons:

| | Phone | Mac |
| --- | --- | --- |
| `suggestionPillMinHeight` | 40 | 28 |
| `suggestionPillPadding`, `suggestionPillVerticalPadding` | 16, 4 | 12, 2 |
| `suggestionFontSize`, new: the term, `onSurface` | 14 | 13 |
| The list's name | under the term | after it on the same line, gap 6, 11, `onSurfaceVariant` |
| `suggestionScopeGlyphSize`, `suggestionMaxTextScale` | 20, 1.4 | 16, 1.5 |

Pill outline `outlineVariant`, 8 between pills, then the divider and a 28 × 28 dismiss button at the end. The pills scroll and fade as the buttons do and stay 28 high at 2.0.

## 4. The find bar

It takes the markdown bar's row, at once and without a slide, and gives it back on close. The text does not move. From the left: the field, 4, previous, 2, next, 2, options, and close at the far end.

| `NoteSearchMetrics` | Phone | Mac |
| --- | --- | --- |
| `barHeight` | 48 | 36 |
| `fieldHeight`, `fieldRadius` | 40, 20 | 28, 14 |
| `fieldMaxWidth`, new | none | 320 |
| `queryFontSize`, `counterFontSize` | 15, 12 | 13, 11 |
| `iconSize`, `touchTarget` | 20, 44 | 18, 28 |
| `iconButtonWidth`, `iconButtonWidthCompact` | 40, 36 | 28, 28 |

- **Row:** ground `surface`, not the phone's tinted strip; side padding 16.
- **Field:** `surfaceContainerHigh`; a 14 search glyph 10 from its start, 6 before the text; query `onSurface`, hint `onSurfaceVariant`, both on a line of 1.2, in the middle of the 28 at every zoom. It is 320 wide where there is room, else what the buttons leave (243 in a 399 column).
- **Count:** a chip at the field's end, 20 high, radius 10, tabular figures, `onSurfaceVariant` on `surface`; no match: "0" in `onErrorContainer` on `errorContainer`, previous and next disabled; while it searches the chip has no ground and holds the 12 px spinner of today. Both numbers stand in full, in the room of the widest pair, so the chip keeps its width through the steps and while it searches. Under the pointer its ground is tinted 16 %, pressed 20 %. One click, or a long press, opens the match list with the number field focused; its tooltip is `jumpToMatch`.
- **Options:** the menu is 208 to 280 wide, as its words ask. A dot of 6 stands on the glyph while case, whole word or regex is on, never for the replacement's row.
- **Close:** ✕ and Esc close the bar whether or not a query stands; the caret returns to the text.
- **Replace:** a second row of the same 36 + 1 under the first; the text moves down by 37, once, when the user asks for it. Field 28 as above, `replaceOne` and `replaceAll` outlined, 28 high, 13 / w500, 12 at the sides, 8 before and 4 between. The result is a message, not a line under the row. Absent in the preview and on a read-only note.
- **Zoom:** field and count stop at 1.5, the two replace labels at 1.3; the field shrinks before a button does.
- **Matches in the text:** in the light `tertiary` at 0.18 over `surface`, the current one's opaque, for it is selected too; in the dark `primaryContainer` and the current one `tertiaryContainer`, as on the phone. In both a line of 2 in `tertiary` stands on the current one's edge; in the preview that one is `onTertiary` on `tertiary`.
- **List of the matches:** a panel of 480, as tall as its rows up to 0.6 of the window. In the header, before the arrow of 28 that goes there, a field like the bar's, 112 wide, its text 12 from the edge, hint `matchNumberHint`; under it the number of the matches, or in `error` the numbers there are. Rows of 48 in one group: the line's number, 11.5 / w500 with tabular figures, in the room of the last one's, then the snippet in 13, two lines at most. The current row is `secondaryContainer` with the marker of the phone's at its start, the one the number leads to has a line in `primary`.
- **Semantics:** as today; new identifiers `editor-find-field`, `editor-find-count`, `editor-find-options`, `editor-find-close`. A field keeps its name with words in it, and *All* is spoken `replaceAllMatches`.

## 5. The text

One function gives the padding, in a new `lib/constants/note_text_metrics.dart`, read by the editor, by the paste reflow (`EditorWidthCalculator`) and by the preview. The reflow then breaks a paste where the drawn text breaks.

- cap = `ShellMetrics.contentMaxWidth` (640) × the larger of 1 and (scaled editor font size ÷ `FontConstants.defaultFontSize`)
- side = the larger of 22 (`minSide`) and (column − cap) ÷ 2, on both sides; `top` 24, `bottom` 72, more than a message of one line takes there (E40)

| Column | Zoom 1.0 | 1.3 | 2.0 |
| --- | --- | --- | --- |
| 1280, list beside it (738) | side 49 | 22 | 22 |
| 1280, alone (1039) | 199.5 | 103.5 | 22 |
| 700, list beside it (399) | 22 | 22 | 22 |
| 700, alone (700) | 30 | 22 | 22 |

- The cap grows with the text, so a line holds at most about 85 to 90 characters at every zoom, and fewer where the column is narrower than the cap.
- The margins are the editor's own padding: a click in them places the caret, and the scroll rail stays at the column's edge. 22 clears the rail and its hit width.
- The preview uses the same side, so switching does not move the left edge.
- **Line numbers on** (a setting, off by default): the numbers start 16 (`lineNumberInset`) from the column's edge, the text 16 after them, and the right side is the larger of 22 and (column − 32 − cap), so the cap counts the numbers in. Both stay together at the left, as in a code editor.

## 6. The read-only and the loading note

- **Read-only:** the toolbar without a status, its title plain text; `SharedReadOnlyLine` directly under it, its content starting at 22 (`RowMetrics.sharedLinePadding`, 16 on the phone); no markdown bar and no hairline. The text starts at 80 (97 at zoom 2.0). Find opens its row under the line, and here the text does move, by 37.
- **Loading:** the toolbar as it will stay; everything under it blank `surface`, without row or hairline. Row and text then fade in together, as the body does today. No spinner.
- **The stats strip** (a setting, off by default) stays between the row and the text; the text then starts lower by its height.

## 7. The pointer

The hand shows exactly where a click would be claimed instead of placing the caret, decided by the same test that claims it.

| Pointer | Where |
| --- | --- |
| Hand | a checkbox (the box, not its line); a link; a wiki link; a tag; the money rows that open something (a total, a query) |
| Hand | in the preview the same, and ghost text; the toolbar's title, unless the note is read-only |
| Text cursor | the find and replace fields; everything else in the column, the margins included; also a link, tag or money row on the line that shows its source, inside a code fence, or with its click setting off (a checkbox stays a hand on the caret's line) |
| Basic arrow | buttons, the grounds of toolbar and row, the scroll rail |

## 8. What stays

The phone's editor at every size. How markdown is drawn in the text, its sizes and its colours, but for the matches of a find (§4). The palette and `SurfaceRoles`. Every existing `SemanticsIds` value. The bar's settings and what each button does. The scroll rail. Auto-save's timing and the cross-fade between statuses.

## 9. Lettered defaults

Each was taken as drawn by the lead on 2026-12-26, but G, and can be reversed on its own; the owner overrules any with its letter. G went the other way: the app's own share glyph, outlined, the same as in the notes list's toolbar. D, E and O are the whole Mac's and so the seam's to build, not this workstream's. With F, Preview is absent until "preview mode" is switched on in the settings, where it is off by default, as on the phone.

| | Default | Instead |
| --- | --- | --- |
| A | The text is centred in its column | Left at 56, as the mock draws it |
| B | The cap grows with zoom and font size | 640 at every zoom |
| C | The toolbar stands on `surface` | The browser's tinted `pageGround`, as today |
| D | Bar glyphs are `onSurfaceVariant` in every Mac toolbar | Only in the note's |
| E | Radius-6 highlight and focus line in the shared theme | Round highlights, no line |
| F | Preview stays behind its setting | Always present on the Mac |
| G | `share_outlined` for Send a copy, the app's own glyph | `ios_share_rounded`, the system's |
| H | A suggestion's list name stands beside the term | Two lines and a taller row |
| I | ✕ always closes find | It clears the query first, as on the phone |
| J | A click on the count opens the list with the number field focused | The list alone |
| K | The split bar's parts take the width they need | The fixed ratio at every width |
| L | The title is a button with a highlight | Plain text that renames on a click |
| M | More has no Settings row; the bar's own tools stay as the user set them | The row opens the settings panel |
| N | With line numbers the text stands at the left | Centred, the numbers at the column's edge |
| O | The back label's scale stops at the title's 1.34 | It grows to 2.0 |
