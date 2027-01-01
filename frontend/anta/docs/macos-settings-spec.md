# ANTA for macOS — W9, the visual spec of Settings, the guides and the wording (2026-12-26)

The numbers for P9, P11, P14, P18 and P22 of `docs/macos-program.md`, from real-font renders of the settings pages as they sit in the Mac's window today and of a prototype on the app's own tokens. Everything here holds while `MacLayout.active` is true and for nothing else: a constant that has a phone value becomes a getter that answers by layout, and a constant that exists only here goes into `ShellMetrics`. Lengths are logical pixels. Tolerance is ±1 unless a line says otherwise; text widths are ±10 % (the system font is up to 10 % wider than Roboto). Zoom is `TextZoom`, 0.85 to 2.0; "fixed" means the same at every zoom, "clamped" means the text's scale stops at `ShellMetrics.toolbarMaxTextScale`, 1.34; a text with neither word takes the full zoom.

From the top: a header of 52 with ✕ and the panel's name; under it, side by side, a left column of 220 and a pane. New constants are written **bold**. The one new primitive is **`SplitPanel`**, the frame with its header, its left column and its pane's header; Settings and the guides both use it.

## 1. The panel

| Element | Token | Value | Constant (file) |
| --- | --- | --- | --- |
| Width | — | 760, at most the window less 48: 652 at 700 | `ShellMetrics.settingsPanelWidth`, **`panelSideMargin`** 24 |
| Height | — | 560, at most the window less 80: 400 at 480. Fixed while the panel is open, whatever the pane holds | `settingsPanelHeight`, `panelWindowMargin` |
| Place | centred across, its top at 56 like every panel | — | `panelTop` |
| Look, motion | `pageGround` for header, column and pane, groups on `rowGroup`; scrim 32 %, fade 150 ms | radius 16, line 1 `outlineVariant` | `panelRadius`, `panelEdge`, `panelScrimOpacity`, `panelFade` |
| Header | `FormSheetHeader`: ✕ · Settings · empty slot; clamped | 52 high; under it a line 1 `rowDivider` | — |
| At 700 × 480 | column and pane stay side by side | 220 + 432 | `settingsColumnWidth` |

- Closes by ✕, Esc and a click on the scrim. Esc in the search field with text in it clears the text first. ⌘, while Settings is open does nothing.
- One Settings panel at most. A call for a settings page from elsewhere (`AppNavigator.toCalendarSettings` and its siblings) opens the panel at that pane; the caller's future completes when the panel closes. The pages beneath hear it as P22 says.
- The pane has a navigator of its own: a page that a page opens is pushed there, never over the window.

## 2. The left column

| Element | Token | Value | Constant |
| --- | --- | --- | --- |
| Edge | line at its end, `rowDivider` | 1 | — |
| Search field | `surfaceContainerHigh`, stadium, `search_rounded` and hint `onSurfaceVariant`, text 13 `onSurface`; clamped | 28 high, glyph 14, gap 6; insets 8 at the sides, 10 above, 2 below | `searchFieldHeight`, `searchFieldGlyph`; **`settingsSearchPadding`** |
| — focused · with text | line `primary` inside its edge · `cancel_rounded` 14 at its end, target 28 | 2 | `focusRingWidth` |
| Group's label | 11 / w600 `onSurfaceVariant` | the sidebar's | `sidebarSectionLabelSize`, `sidebarSectionLabelPadding` |
| Row | glyph 16 `onSurfaceVariant`, gap 8, label 13 / w400 `onSurface` | at least 28 high, 4 above and below the text, radius 6, inset 8 | `sidebarRow*`; **`settingsRowVerticalInset`** 4 |
| — hovered · selected · focused | `hoverColor` · ground `secondaryContainer`, label w600 and glyph `onSecondaryContainer` · `FocusRing` | ring 2, radius 6 | `focusRingWidth` |
| Long label | wraps, never cut (`de` "Einstellungen für Erinnerungen": two lines at 1.0); from zoom 1.6 the glyph leaves, so that no word is broken | — | `RowMetrics.compactLeadingTextScale` |

- Groups and order, with the hub's labels and icons and without its captions: **Calendar** (Calendar settings, Appearance, Fasting, Alert settings) · **Notes** (Editor and markdown) · **App** (General, Language, Theme, Databases and backup, Sync & sharing, Developer options once unlocked).
- Opened with nothing asked for, the panel shows General; after that the pane last left, at its first level, while the app runs. Nothing is stored.
- ↑ and ↓ move the selection and the pane follows; Tab goes from the field to the list to the pane. The list is one stop.

**Search.** The column's field is the only one; a page's own "Search settings" field is not drawn in a pane (the fields over the shortcuts, the buttons and the developer options stay, 28 high). The words find rows as the hub does, by title, caption and keywords. A row absent on the Mac takes its keywords out with it. The pane does not change while typing; Enter or ↓ goes to the first row found. The open pane is filtered by the same words and marks them as the page does today; when none of its rows match, it shows all of them. Nothing found at all: the kit's "No matches" in the column, and the pane stays.

## 3. The pane's header

`SettingsAppBar` draws this inside a `SplitPanel`, from the title and the actions it is already given.

| Element | Token | Value | Constant |
| --- | --- | --- | --- |
| Bar | `pageGround`, no line; a line `rowDivider` once the content has scrolled | 44 high, fixed | **`paneHeaderHeight`** 44 |
| Title, first level | 15 / w600 `onSurface`; the column's label, not the page's own title | starts 20 from the column's edge, above the groups' labels; one line, cut with an ellipsis; clamped | `AppBarMetrics.titleFontSize`; **`paneTitleInset`** 20 |
| Way back, one level or more down | `chevron_left_rounded` 18 and the title of the page beneath, 13 `onSurfaceVariant` | 28 high, starts 8 from the edge, at most 140 of text | the values of `ShellBackButton` |
| Title there | 15 / w600, straight after the way back | gap 4 | `backTitleGap` |
| Actions | at the end, `onSurfaceVariant`, glyph 18 | 28 × 28, gap 4, 12 from the edge | `toolbarButtonSize`; **`paneHeaderEnd`** 12 |

- Two levels down the way back names the level above, one step at a time. ⌘[ goes back one level; Esc closes the panel. A click on the selected row returns to its first level.
- A floating button becomes `add_rounded` at the head of the actions: New shortcut (Editor), New list (Word lists), Add color (Text colors). An extended one is not drawn.
- **Save** (shortcut editor, word list): one text button at the end, 13 / w600 `primary`, no icon, 28 high, ⌘↩. The floating Save is not drawn. Leaving the shortcut editor without it drops the draft and asks nothing, as on the phone; one guard is added: while something is unsaved, a click on the scrim does nothing. The word list asks as on the phone, by every way out: the way back, a row of the column, ✕, Esc.

## 4. The kit's rows

Pane insets: 16 / 0 / 16 / 16 (`SettingsSectionList.padding`). Titles 13, captions 11.5, groups of radius 10 and dividers are the kit's own Mac values and stay.

| Row | Value | Constant (file) |
| --- | --- | --- |
| Height | 40 with a title, 50 with one line of caption, 65 with two; it grows with the zoom | `FormMetrics.rowMinHeight` |
| Switch | the stock `Switch` drawn at 0.75: 39 × 24 in a box of 45 × 30; the row is the target | **`FormMetrics.settingsSwitchScale`** 0.75, through **`settingsSwitchRow`** in the kit, which returns the stock tile on the phone |
| Choice | `SegmentedButton`, label 12 / w500, padding 10, no check; as wide as its words, segments equal | 28 high: `VisualDensity(vertical: -3)`, `shrinkWrap`; **`settingsChoiceLabelSize`** 12, **`settingsChoicePadding`** 10 |
| — at the row's end | when the text keeps half the row and the title one line | `RowMetrics.settingsValueMinTextShare`, `settingsTitleGap` |
| — else under the text | at its own width, at the start, 8 below; when that does not fit, the phone's form: full width with labels that wrap, then stacked. A label is never cut | `settingsControlGap` |
| Slider | track 4, thumb radius 8, overlay 14, no ticks; its reading stays in the caption | 200 × 28 at the row's end, by the choice's rule; else 200 under the text. **`settingsSliderWidth`** 200 |
| Opens a page or a panel | chevron 16 `onSurfaceVariant` at the end | `FormChevron` |
| With a value | value 11.5 `onSurfaceVariant` at the end, under the text when it takes more than half | as built |
| Group's label | capitals 11, its fold chevron 16; the whole line is the target, at least 28 | **`RowMetrics.sectionChevronSize`** 16 |
| Destructive | title in `error`, no fill; the confirmation's button is the filled one | as built |
| Radio | `FormRadioRow`: selected w600 with a `check` in `primary` | 40 |

| State | Kit row | Segmented choice | Slider |
| --- | --- | --- | --- |
| Hovered | `hoverColor` over the whole row, clipped by the group | the segment's own layer | the thumb's overlay |
| Focused | `FocusRing`, 2 `primary`; the group says the corners (`FocusRingCorners`): 10 at its ends, square between | the ring round the whole control, and the segment's own layer says which one | the ring round the row |

Pressed is the ink, as today; disabled is `FormMetrics.disabledOpacity` without hover or hand. `SegmentedButton` takes no line per segment, so its ring is drawn round it while any segment has the focus: `FocusRing` gets a **`within`** flag for this. Contrast of the line: 6.1 : 1 light, 9.6 : 1 dark; of a caption on its group: 8.9 and 9.6.

## 5. The panes

| Pane | On the Mac |
| --- | --- |
| **General** | Absent: Haptic feedback (no motor), Swipe to open menu in folders and in notes (no drawer), Scroll to cursor when the keyboard opens and Preview when the keyboard is hidden (no on-screen keyboard). An emptied group goes with its label |
| **Calendar settings** | Of the group "More settings", Appearance, Categories, Fasting and Alert settings are absent (they are in the column or the sidebar). **Report cards** and **Linked views** stay in it: no other row leads to them. Report cards' own switches take §4's size |
| **Appearance** | The preview first, 508 wide at 760, scrolls with the page; its text clamped, as the grid's is (at 2.0 the numbers ran into the bars) |
| **Fasting**, **Alert settings** | The guide row opens the guide over Settings (§6). Alert settings: the container only, W7 decides its rows; Permissions is absent |
| **Editor and markdown** | Stays off the kit. Its literals answer by layout: section title 17 → 13 / w600, section glyph 26 → 18, row title 16 → 13, caption 12 → 11.5, glyphs 24 → 18, cards 44 high with 4 between, ground `pageGround`. The shortcuts' fold chevron goes to the end of its line |
| — button list | `buildDefaultDragHandles: false`, and `ReorderHandle` gets its index: one handle, at the start |
| **Language, Theme** | One group of `FormRadioRow`s, the hub's options in its order; applies at once, the panel stays open. Insets 16 / 4 / 16 / 16 |
| **Databases and backup** | Stays off the kit; its cards take the pane's width. Which commands move to the File menu is W10's |
| **Sync & sharing** | The help button stays in the pane's header; Sharing opens one level down |
| **Developer options** | As on the phone. "Lock Developer Mode" goes to General, since its own row leaves the column |

What a pane opens:

| Container | For |
| --- | --- |
| Popover: 320, no scrim, 8 beside its row | one value: Custom color, the alarm sound |
| Panel: 480, scrim, its top at 56 over this panel | Removed holidays, the fasting look and schedule, a view link, Colors, a word, an alert default, a template, what is shared and with whom, the sync picker |
| Dialog: at most 400 | confirm, one line of text, choose an icon, a counter |
| Menu, at the button | every ⋮ |

A panel over Settings keeps Settings visible behind the second scrim; Esc closes the upper one only.

## 6. The guides

Help ▸ How to use ANTA opens a `SplitPanel` titled How to use ANTA.

| Element | Value | Constant |
| --- | --- | --- |
| Size | 760 wide; as high as the window less 80, at most 860: 720 at 800, 400 at 480 | **`guidePanelMaxHeight`** 860 |
| Left column | the search, the four guides as rows, and under them one line, 11 `onSurfaceVariant`, inset 8, 12 above: "The guides show ANTA on the phone." | — |
| Pane, first level | the guide's page as on the phone (intro, Start here, How do I…); the hub page has no place here. Opened first: How the calendar works, then the guide last left while the app runs | — |
| A page | one level down. Its heading is not repeated under the header, which already names it; the line below the heading stays | — |
| Text | 14, line 1.4, at most 476 wide, about 70 characters | `GuideMetrics.paragraphFontSize` |
| "Try it" card | the coach line and the stage together at most 380 wide, centred: what a 412 phone gives them, so a stage keeps its proved heights | **`GuideMetrics.stageMaxWidth`** 380 |
| — its air above | 12 (on the phone the 48 button gives it) | **`GuideMetrics.cardTopInset`** 12, 0 on the phone |
| Practice page | one level down: a picture 412 wide, centred, line 1 `outlineVariant`, radius 12; as high as the pane less 16, at least 640, then the pane scrolls. No back arrow in its own bar | **`practiceStageSize`** 412 × 640 |
| Search | over all pages, as the hub's; the results take the pane, no guide is selected, and clearing the field brings back what was there | — |

- Way back: guide → page or practice page is the whole depth, one way back.
- A row that opens a settings page opens the Settings panel over the guide; closing it returns to the page, which hears it as P22 says (the sync guide's setup card reads itself again). When Settings already lies beneath, the guide closes and Settings shows that pane. A row that leads to Permissions is absent.
- Opened from a settings pane or the pairing sheet, the guide lies over that panel, which keeps its state (a pairing code survives).

## 7. Developer mode, About, onboarding

- Five clicks on the app's icon in ANTA ▸ About ANTA, within the drawer's time limits, unlock developer mode. The dialog closes, the message is the phone's, and Developer options stands in the column under App. The icon shows no hand and no hover. The drawer's sideways drag has no Mac form.
- About is the phone's dialog, unchanged otherwise.

| Onboarding | Value | Constant |
| --- | --- | --- |
| Column | at most 400 wide, centred both ways; scrolls when higher than the window | `dialogMaxWidth` |
| Glyph · title · text | 64 `primary` · 22 / w600 · 14, line 1.4, `onSurfaceVariant` | **`onboardingGlyphSize`** 64 |
| Buttons | 280 wide, at least 36 high, radius 8, label 13 / w600, no icon; Start Fresh filled, Restore from Backup outlined, 8 between | **`onboardingButtonWidth`** 280, **`onboardingButtonHeight`** 36 |
| Gaps | glyph 16 title 8 text 24 buttons 24 hint | — |
| Hint | 11.5 `onSurfaceVariant`, the Mac form of §11 | — |
| Loading | the ring in the buttons' place, their height kept | — |

## 8. Semantics

- Panel: a route named Settings / How to use ANTA. Focus starts on the selected row, without a line until a key is used; on closing it returns to where it was.
- Ids, additions: `settings-panel`, `guide-panel`, `settings-pane-back`. A column row keeps the hub's id (`settingsHubRow(…)`, `settingsAppearance`, `guideHubBook(…)`), the field `settingsHubSearch`, a pane's title its `settingsBar…` id.
- Column rows are buttons with `selected`. The pane's title is the heading of level 1, the groups' labels stay level 2, the panel's name is the route's alone. The way back speaks as `ShellBackButton` does, the About icon as an image without a hint.

## 9. What stays

What each setting does, its storage, its order inside its page. The phone's hub, pages, floating buttons, strings and ids. The guides' content, their coaches and their stages (P18). The palette and `SurfaceRoles`. One filled button in the window; nothing docked at its bottom edge.

## 10. Lettered defaults

| | Taken | The alternative |
| --- | --- | --- |
| A | Settings opens at General, then at the pane last left while the app runs | always General; or remembered across launches, a stored value |
| B | The guides in the same kind of panel, the four guides at the left | a page over the window: wider, but a second look for the same thing |
| C | Leaving a shortcut unsaved drops it without a question, as on the phone; a click outside does nothing then | ask "Discard changes?", as the word list does |
| D | One search, the column's, filters the open pane too | each page keeps its own field: two fields side by side |
| E | "More settings" stays with Report cards and Linked views | both become rows of the column; or the group goes and they are unreachable |
| F | New and Save stand in the pane's header | floating over the pane, as on the phone |
| G | The Mac says "click" where the phone says "tap", outside the guides | one neutral wording for both: the phone's strings would change |
| H | A guide's stage stays as wide as on a large phone, 380 | the pane's full 508: a stretched picture |
| I | Five clicks on the icon in About unlock developer mode | an item in the Help menu, visible to everyone |
| J | Onboarding as a centred column with buttons of 280 | the phone's, buttons across the window |
| K | The panel's top at 56, like every panel | centred, as on the board: a panel over it then stands higher than it |
| L | At 700 the column and the pane stay side by side | one after the other: a step more for each pane |
| M | The way back and the title together at the start | the title centred, as on the board: it collides at 432 |
| N | Three groups, the hub's, without the captions | the captions kept: rows of 44 instead of 28 |
| O | In the kit's rows: a switch at three quarters, a slider of 200 at the row's end, a choice that drops under when the title would wrap | the phone's: a switch as high as the row, slider and choice always under the text, each row 28 higher |
| P | Popovers for one value only, panels for the rest | popovers for all small sheets: they cover the row they belong to |
| Q | The Editor page keeps its build, only its sizes change | rebuilt on the kit now: the adoption roadmap's work |
| R | A guide opened from Settings lies over it | it takes Settings' place: the way back is lost |
| S | A guide page's heading is not repeated | twice the same words, 40 apart |
| T | Capitals as in §11; two new toolbar strings | the phone's "New Note" beside "New folder" |
| U | A pane without a match shows all its rows | "No matches" beside a column that found the page |
| V | The Appearance preview's text stops at 1.34 | grows to 2.0 and overlaps |

## 11. The wording

**Capitals.** English: every word in the menu bar (New Folder), the first word alone in the window — buttons, tooltips, titles, rows (New folder). German writes nouns with a capital in both, Romanian the first word alone in both. The menu bar also takes Apple's words where they differ from the app's (Sichern, Widerrufen); the window keeps the app's (Speichern, Rückgängig). The phone's older strings in capitals (New Shortcut, Word Wrap) are shared and stay; a string added for the Mac follows the rule.

New strings; a Mac form is a key of its own, the phone's with `Mac` at its end, chosen where the string is read.

| Key | en | de | ro |
| --- | --- | --- | --- |
| `toolbarNewNote` | New note | Neue Notiz | Notiță nouă |
| `toolbarNewShortcut` | New shortcut | Neue Verknüpfung | Comandă rapidă nouă |
| `guidePhoneNote` | The guides show ANTA on the phone. | Die Leitfäden zeigen ANTA auf dem Telefon. | Ghidurile arată ANTA pe telefon. |

The 28 strings that name a gesture, the menu or the phone:

| Key | On the Mac | en | de | ro |
| --- | --- | --- | --- | --- |
| `folderSwipeGesture`, `…Desc`, `noteSwipeGesture`, `…Desc` | absent with their rows | — | — | — |
| `previewWhenKeyboardHiddenDesc` | absent with its row | — | — | — |
| `longPressToChangeFormat` | nothing reads it | — | — | — |
| `onboardingHowToHint` | Mac form | You can open How to use ANTA from the Help menu at any time | „So nutzt du ANTA“ findest du jederzeit im Menü „Hilfe“ | Poți deschide „Cum folosești ANTA” oricând din meniul Ajutor |
| `counterEmptyState` | Mac form | No counters yet. Click + to create one. | Noch keine Zähler. Klicke auf +, um einen zu erstellen. | Niciun contor încă. Fă clic pe + pentru a crea unul. |
| `counterTokensHint` | Mac form | Click a token to insert it where the cursor is. | Klicke auf ein Token, um es an der Cursor-Position einzufügen. | Fă clic pe un token pentru a-l insera la poziția cursorului. |
| `counterSelectNoteToView` | Mac form | Click to manage note values | Klicken, um Notizwerte zu verwalten | Fă clic pentru a gestiona valorile per notițe |
| `syncManualIdle` | Mac form; de unchanged | Syncs when you click “Sync now” | Synchronisierung nur über „Jetzt synchronisieren“ | Se sincronizează când faci clic pe „Sincronizează acum” |
| `syncAutomaticOffDesc` | Mac form | Only when you click “Sync now” | Nur wenn du auf „Jetzt synchronisieren“ klickst | Doar când faci clic pe „Sincronizează acum” |
| `tapToChangeIcon` | Mac form | Click to change icon | Klicke, um das Symbol zu ändern | Fă clic pentru a schimba pictograma |
| `tapToAddShortcut` | Mac form | Click + to add one | Klicke auf +, um eine hinzuzufügen | Fă clic pe + pentru a adăuga una |
| `markdownColorsEmpty` | Mac form | No custom colors yet. Click + to add one. | Noch keine eigenen Farben. Klicke auf +, um eine hinzuzufügen. | Nicio culoare personalizată. Fă clic pe + pentru a adăuga. |
| `colorPickerCurrent` | Mac form | Current color, click to restore | Aktuelle Farbe, klicken zum Zurücksetzen | Culoarea actuală, fă clic pentru a reveni |
| `themeSettingsDesc` | not shown (the column has no captions); in the guides unchanged | — | — | — |
| `sharedEventCaption` | Mac form | Only {name} can change this event. Your alerts follow what this Mac last received. | Nur {name} kann dieses Ereignis ändern. Deine Erinnerungen folgen dem Stand, den dieser Mac zuletzt empfangen hat. | Doar {name} poate modifica acest eveniment. Alertele tale urmează ce a primit ultima dată acest Mac. |
| `syncStopReceivedLine` | Mac form | What {name} shares with you leaves this Mac. | Was {name} mit dir teilt, verschwindet von diesem Mac. | Ce partajează {name} cu tine dispare de pe acest Mac. |
| `alertSoundPhoneDefault` | Mac form, if W7 keeps the row | Default alarm | Standard-Weckton | Alarma implicită |
| `alertSoundUnavailable` | Mac form, if W7 keeps the row | Not on this Mac — plays the default alarm | Nicht auf diesem Mac – es spielt der Standard-Weckton | Indisponibil pe acest Mac – sună alarma implicită |
| `alertSoundFromPhone` | unchanged: it names a sound picked on the phone | — | — | — |
| `alertSoundChooseFromPhone`, `alertSoundPickerUnavailable` | absent: the Mac has no system sound picker | — | — | — |
| `alertsFullScreenOffBanner` | absent: an Android permission | — | — | — |
| `dataNoticeShared`, `shareStopAllConfirm` | unchanged: they speak of the partner's phone | — | — | — |
| `syncKeywords` | unchanged: words to search by | — | — | — |

"Drag to reorder" (`filterPresetReorder`, `colorReorder`, `utilityButtonsHint`) is true with a mouse and stays. `hapticFeedback*` and `swipeKeywords` go with their rows. The strings inside the guides stay as they are (P18).
