# ANTA for macOS — W9, Settings, the guides and the wording (2026-12-28)

**Status: BUILD, slices 3, 1, 2, 4, 5 and 6 landed, reviewed and answered (`4a6cd74f`), slice 7 landed (`4da9cd75`) and reviewed, its answers next, then the walks with the panel over a note; the strings go to the close (G60) — issue #37, branch `feature/37-macos-settings`, cut on 2027-01-01 from the rehearsal of the notes, the editor and the Calendar page (`deb0a569`); it goes into `main` after those three (program §6).** Program: `docs/macos-program.md`, row W9, P14, P18 and P22. Visual spec: `docs/macos-settings-spec.md`.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Open and deferred

## 1. How to run this

- Load `program`, `delegation`, `ui-revamp`, `ui-language`, `anta-context`, `flutter-principles`; `l10n` for slice 3, `markdown-engine` for slice 6; `verify` and `qa-emulator` for a build or a pass. Switch to the branch the status line names.
- Before a brief is written, read `.claude/skills/anta-context/references/mac-shell.md`; for slices 1 and 2 also `docs/macos-seam.md` (P22's side of it) and the head comments of `shell_controller.dart` and `page_seat.dart`; for slice 7 `references/guides.md`.
- Slices 1 and 2 change the seam's files and are one after the other in one worktree; 3 and 4 share none with them and are one after the other in a second. 6 and 7 can run side by side.
- Each slice of §7 goes to one `implementer` and to one `reviewer` from its commit. One `design-reviewer` after slice 5 and one after slice 7. The device pass by a `qa-runner`.
- Three streams wait for slice 1: W7's pane, W8's last slice, W10's panes.

## 2. Why

Every settings page is a page over the whole window: a title at one end of a row of 1,250, its switch at the other, and the list it was opened from gone. A change in Appearance hides the Calendar it changes. The guides draw a phone's calendar 1,280 wide, and the words tell somebody with a mouse to tap, to swipe and to look in a menu the Mac does not have.

## 3. Decisions

G1 to G19 are the `designer`'s options (2026-12-26), taken by the lead under P26 and reversible: the owner's letter for each stands in brackets, as they were asked. G3 is the one that is not the designer's first option; its row says why. G20 on settle what the audit of 2026-12-28 found open, G29 on what the build and the later streams' plans brought. Append-only.

| | Decision | Why |
| --- | --- | --- |
| G1 (A) | Settings opens at General, after that at the page last left, while the app runs. Nothing is stored | |
| G2 (B) | The guides open from Help in the same kind of panel, the four guides at the left | One look for both |
| G3 (C) | Leaving a shortcut unsaved asks, by every way out, as the word list does. Not what was shown as taken: the owner was told that this one changes. So a click outside asks as well, and is not dead | One click at the left is enough to leave here |
| G4 (D) | One search field, the column's; it finds pages and narrows the open one | |
| G5 (E) | "More settings" of Calendar settings stays, with Report cards and Linked views alone. **An open decision of the owner's** (§9, 1): P14 had it go | No other row leads to the two |
| G6 (F) | + and Save stand at the pane's top right | |
| G7 (G) | Outside the guides the Mac says "click" and "this Mac" | P18 |
| G8 (H) | A guide's stage is at most 380 wide | A picture of a phone |
| G9 (I) | Five clicks on the icon in About unlock the developer options | |
| G10 (J) | The welcome page is one column of 400, its buttons 280 wide | |
| G11 (K) | The panel's top is at 56, as every panel's | One that opens over it would stand higher |
| G12 (L, M) | At 700 wide list and page stay side by side; the way back and the title stand together at the start | |
| G13 (N) | Three groups, the hub's; names without their captions | |
| G14 (O) | A smaller switch; a slider and a short choice at the row's end | Rows of 40 and not of 68 |
| G15 (P) | One value opens beside its row, several fields as a panel. Fasting schedule and style, removed holidays and shared categories pass no anchor, whatever W5's table says | They would cover what they set |
| G16 (Q) | The page of the editor's buttons and shortcuts keeps its build and takes the Mac's sizes | Its move to the kit is the adoption roadmap's |
| G17 (R, S) | A guide opened from Settings lies over it, and closing it leads back; a guide page's heading stands once, in the header | |
| G18 (T) | Capitals in every word in the English menu bar alone | |
| G19 (U, V) | A page the search found without a matching row shows all its rows; the numbers of Appearance's preview stop at a zoom of 1.34 | |
| G20 | **The pane has no navigator.** The panel holds a second `ShellController`: the rows of its left column are the sections, the pane its one column. Takes back the last point of the spec's §1; keeps P10 | The pages close their loading rings, notices and sheets by the navigator they are in. In one of the pane's own that is the page itself: after a new database a ring nobody can close would stay over the window. A seat, its guards, the futures and "covered / shown again" are there and tested |
| G21 | The panel is a page route over the window that is not opaque and carries no stamp | P22 without a new signal: the observer hears page routes alone. And nothing stores it for the next launch |
| G22 | On the Mac the launch's replay leaves settings and guides out, whoever stored them | A database restored from a phone, or a launch in the phone's layout, has them |
| G23 | ✕, Esc, a click outside, another row, the way back, ⌘[, ⌘Q and a road from elsewhere ask the pane's page. One no keeps panel and page. A road that waits for the answer goes as the Calendar's do (C32, C36 of `docs/macos-calendar.md`): the newest counts | The word list is lost otherwise; the phone's `PopScope` hears none of them |
| G24 | While Sync brings a database in, nothing closes the pane | It ends in the question to start again |
| G25 | Locking the developer options, and *Reset* that locks them, lead to General | Their row is gone |
| G26 | The formatting buttons of the shortcut editor stand in the page over *Before*, always there, off while neither field has the keys. **Not drawn by the designer** | On the phone they come in at the bottom edge with the keyboard; coming and going they would push the page here |
| G27 | The pages of word lists, of one list and of templates are W8's slice 7; W9 gives them the header, Save and the guard. Text colours and shortcuts are W9's | Two specs had them |
| G28 | A Mac form of a string is a key of its own, the phone's with `Mac` at its end, chosen where it is read | |
| G29 | *Databases and backup* goes onto the kit's rows after all, in the stream of sync, sharing and files (W10, its decision on that pane). It replaces the spec's §5, "stays off the kit" | That stream's designer drew the pane itself, later and closer: every database, its size and the first buttons fit without scrolling |
| G30 | On the welcome page Return presses the filled button, *Start Fresh*, with no focus line drawn at opening, and does nothing while a backup is read; a button that has the keys answers Return and Space itself. The page's hint says the guide can be opened from the Help menu "later" | The filled button reads as a Mac's default button; and the Help menu's line is off while this page shows, so "at any time" was untrue there (the review of slice 3, 2027-01-01) |
| G31 | "How to use ANTA" keeps its form in the Help menu: it is the guide's name. Four tooltips that are the menu's own strings (Hide Sidebar, Show Sidebar, Hide Day Column, Show Day Column) and three menu lines (Last updated, Date created, No label) still break G18 and get keys of their own in a later slice | The spec's §6 and two saved flows write the guide's name so |
| G32 | Slice 1's choices stand: ⌘, is off while Settings are open; Language and Theme open their dialogs until slice 5 builds their panes; a settings page asked for while something lies over the panel opens over that; Permissions is a page over the panel and is not replayed; ⌘Q does not ask Sync's busy page. A pane answers Esc itself, and in a field Esc first leaves the field. In a pane the bar's subtitle is not drawn | |
| G33 | The panel refuses a pop that asked no page. A second such pop in one turn is let through and reported as an error, in debug as in release. One case lists every call in `lib/` that takes routes away, by name and count | A `popUntil` to a route beneath the panel would spin for ever on refusals, and a thrown assert left the navigator locked |
| G34 | A road that cannot go says so with the Mac's alert sound, and a menu command that cannot apply is off; none stays silent: a pane held by Sync, a sheet of the pane in the way, the guide hub already in front | G23 gave the roads their question; slice 2's review found three states that still answered a click with nothing |
| G35 | Slice 2's choices stand: a partner's event clicked in Sharing's list closes Settings and seats the Calendar when none lies beneath, and the way back does not lead to Sharing; an alert's click closes the panel when its page is not beneath; only a guide, and Sharing directly over the panel, close for a settings page; Esc held down asks once; a partner's sheet takes only itself away, on the Mac alone | |
| G36 | A share's notice is said at once, also while a sheet lies over the panel; there it has no *View* | Held back until the sheet had gone it lived in memory alone, and a quit or another database lost it |
| G37 | A check's click reaches the Checks page only after the pane has answered | Published first, the page beneath served it a frame later and the check lay over the question |
| G38 | Slice 4's choices stand: the slider keeps Material's inset, so its track begins 14 inside its 200; a choice's glyph is 14 with a gap of 6; the list's top inset is 0 also under a banner or a heading; a row of several small controls takes no line round the whole row; a control stands beside its text only when the caption's longest word fits whole as well; the slider's numbers are `FormMetrics`' | |
| G39 | A choice is as wide as its words where a style can take Material's floor of 64 from a segment. Where none can, the floor stays and a choice of one-character words stands under its text. No control is built by hand | Material's control keeps its keys, its states and what a reader says of it; five segments of one character came to 320 |
| G40 | A choice keeps the keys when it changes between its own width and the full width | The slot's widget changed its type there, so a focused segment lost the focus as the window narrowed |
| G41 | Where a segment's label wraps it keeps air above and below, and a group's label keeps its air above at every zoom: the box grows, the air does not shrink | At 2.0 a wrapped label ran from outline to outline, and a group's label read as the last line of the group above it |
| G42 | A guide's stage stays a picture of the phone (P18): inside a guide the kit's rows draw the phone's form on the Mac as well | Slice 4 gave the kit its Mac form everywhere, the sync guide's stages with it |
| G43 | A sharing row that is not yet read takes no keys either, on the phone as on the Mac | A pointer was held off and a key was not: with the Mac's focus line Space could write before the first read |
| G44 | While a search marks a word in a title, a Mac row measures that title as it is drawn, in bold | Measured lighter than drawn, a title that just fitted wrapped as one typed and the row grew |
| G45 | A second road asked while the first one's question stands takes the first's place; it never acts over the question | An alert, a check, the quick alarm or Open note, clicked from a page over the panel, acted while the pane's question stood |
| G46 | In the column's field Esc first empties the field, then leaves it for the list; Esc closes the panel from outside a field alone. While an input method composes, Esc is the input method's | An empty field's Esc, and the Esc that takes a composition back, closed Settings |
| G47 | Every row of a pane can be found from the column: the Mac's words for a page hold its rows' titles, and the open page keeps its row in the column while its pane shows a match. The phone's hub finds what it found | "Report cards" and "Linked views" had no road left: the page's own field is gone on the Mac and the page's words did not name them; the column said "No matches" beside a pane that showed one |
| G48 | When the selected row is filtered away, the first row found is the one the ring shows and the keys act on. Only a bare ↓ or ↩ leaves the field for the rows, never one with ⌘, ⌥, ⌃ or ⇧ | Tab into the results landed on nothing, and the caret's own keys opened a page |
| G49 | A language is listed under its own name | Who cannot read the app's language finds theirs by it; the pane had the translated names alone, the phone's dialog has both |
| G50 | A change of language empties the column's search | The old words were matched against the new labels and the column went empty |
| G51 | While a search narrows Appearance, its preview is not drawn | At 700 × 480 the row found lay under the fold |
| G52 | Slice 5's other choices stand: Language and Theme are panes of the hub's own place and are never stored; matches are not marked in the column's labels; Developer options keeps a field of its own; Alert settings is found by its permission and category words until the Alerts stream drops those rows; ↓ or ↩ in an empty field goes to the selected row; an unknown pane asked for is General | |
| G53 | A choice is as wide as its words after all: the stock control stands in a box of that width (no style takes the floor of 64 from a segment, a narrower box does; supersedes G39's second sentence). A choice whose labels wrap has corners of 12 in place of the stadium. In a guide's stage the group's label and the segments keep the phone's 48, while heights and text sizes follow the Mac's numbers as they did; a row there keeps the focus line | A label of three lines touched the stadium's curve; the numbers answer once for the whole app, not per stage |
| G54 | Three choices of slice 5's answers stand: Esc in a pane's own empty field (Developer options) leaves the field first, as in the column's; when the selected row is filtered away, the first row found shows the ring after a click too; the Editor's and Databases' row titles are listed by hand, and no scan guards them until slice 6 puts the Editor's pages into it | One rule for Esc in every field of the panel; nothing else says where the keys are; those two pages are off the kit |
| G55 | A text action in the Mac's pane header is a header's action, 28 high and 13 / w600 (the spec's §3, *Save*), by one marker that the pane's header places round its actions and the header's button reads (`FormHeaderActions`); no second button, no style copied into a page | The Forms stream had made that button small only inside a sheet's header, because the phone uses it in bodies too: on the merged tree the shortcut's Save grew to 44 |
| G56 | The shortcut editor after its review. Seated in the pane, every way out asks through the seat, ⌘[ and the way back as well, so that a road from elsewhere takes the question's place (G45); the page's own guard asks only where it is a route of its own. Save acts once. The formatting buttons are no stops for Tab: Tab goes from field to field, and the buttons act on the field that has the keys, by the pointer and by a screen reader's press. A control that is off or unseen takes no keys, on the phone as on the Mac (G43): the ledger's dependent rows, *Clear filters*. Every control that takes the keys shows the focus line. A right-click on a shortcut's card and on a custom colour opens that row's menu at the pointer. On the Mac a card is dragged by its handle alone. Where the Mac's layout is off the two switches stay the plain ones, so that nothing grows on Windows | The review of slice 6: after ⌘[ a road opened a page over the question; from *Before* Shift-Tab took some twenty presses through the buttons and *After* could never be formatted by keys; Space wrote through a dimmed row |
| G57 | Slice 6's other choices stand: the strip leaves out the note's tools, undo and font size, and stands in a bordered group; "unsaved" means that Save would write something different; ⌘↩ saves wherever the keys are in the panel; no ids for the header's buttons until a flow needs them; the pages' sizes live in a class of their own (`EditorSettingsMetrics`), which the `ui-language` skill's table names at the stream's close; colour swatches stay 28 | The pages are off the kit (G16) |
| G58 | Slice 6's answers: all nine built. Delete of a colour of one's own is plain in its right-click menu, as in its button's (a shortcut's Delete is red: the phone's own difference, kept). A switch's focus line is a rounded box of radius 8. The two cases that walked the strip by Tab went with the rule they pinned: the strip is no stop for Tab at all | The button and the right-click share one list of actions, so they cannot differ |
| G59 | Slice 7 after its review. The practice picture is as high as a month of six weeks needs and no higher, and grows with the zoom in a line: the builder's 720 hid the "+" that the tour tells a person to press, and the spec's 640 let six weeks overflow. In the guides' search ↩ and ↓ do nothing on "No matches", go to the first result every time, and a held ↩ acts once; Back over the results ends the search first. Where a page's title and the way back do not both fit, the way back is its chevron alone. A panel over a panel brings no scrim of its own. The slice's other choices stand: a guide asked for while Settings lie over the guides opens a second guides' panel, each closed by itself; the guides' panel is let go unasked; no label over its four rows; a pick empties the search; the results' header reads "Guides"; the intro line keeps the phone's inset | The review: 9 findings, nothing lost, no stuck page, the phone unchanged |
| G60 | The stream's strings go to the close (W11) as its first slice, with every other stream's Mac wordings: one writer of the ARBs, once every stream is in `main`. Until then four tooltips keep the menu's capitals and three menu lines lack them (G18, G31), Developer options' field shares the column's hint, the guides' field reads "Search the guide", and a partner's event says "this phone" | The Overview's shell wrote the ARBs and the menu's files on its own branch; a second writer before that is in `main` is a conflict in six generated files |

## 4. The spec

`docs/macos-settings-spec.md`: §1 the panel, §2 the left column, §3 the pane's header, §4 the kit's rows, §5 the panes, §6 the guides, §7 developer mode, About, onboarding, §8 semantics, §11 the wording. Where it and §3 above differ, §3 holds. Out of date in it: the navigator (G20); C, and the click outside that does nothing (G3); `settingsSearchPadding`, which `FormMetrics` has already: `ShellMetrics.settingsColumnSearchInsets`; the chevron, which is the glyph of 16 the pages draw today and not `FormChevron` (12); the alarm's sound and its two strings (W7's A5); "nothing docked at its bottom edge" (G26); the pages of G27, where W8's spec holds; §5 "*Databases and backup* stays off the kit" (G29); §11's text of `onboardingHowToHintMac`, and §7, which says nothing of Return (G30).

## 5. Behaviour

**Must not change**

- The phone at every size: the hub, every settings and guide page as a route with its bar, its floating button, its strings and ids; `settings/00–20` and every suite of the pages green and unedited, the two pictures byte for byte.
- What a setting does and what is stored. *Reset* writes the keys of rows the Mac leaves out too: the database may go to a phone.
- What the commands on a database do, their questions, the start again after them. What Sync and Sharing do and ask; a pairing code on screen outlives a guide opened over it.
- The guides' contents, their stages and coaches (P18).
- A caller that opens a settings page and reads its settings again on its return does so when the panel closes, once.
- `SemanticsIds`; no table; no setting. The launch's replay on the phone.

**Deliberately changes, on the Mac only:** G1 to G28.

## 6. Facts from the tree

Read on the merged tree of W2 to W4 (2026-12-28), nothing run. Symbols, not lines.

- **A second controller is close at hand** (`shell_controller.dart`, `page_seat.dart`): a `ColumnSeat` knows its own controller and `ShellSeat.of` finds the nearest, so `leave`, `guard`, `isShown` work in a panel as they are. What takes the one shell for granted is `AppNavigator.shell`: `listen`, `unlisten`, `place` in the pushes, `pop`, `maybePop`, `canPop`, `backSeat`; and `app_wide_commands.dart` (⌘[, ⌘,), `overlay_snackbar.dart`. They have to ask the seat's own controller where there is a context, and the one in front where there is none.
- **Closing the panel is a move the controller does not know**: every page of the pane goes, each guard asked, then the route. `_Move` has the parts.
- **None of the kinds has a place** (`shellPlaces`): `calendarSettings`, `calendarAppearance`, `fastingSettings`, `alertSettings`, `markdownSettings`, `settings`, `databaseSettings`, `syncSettings`, `developerOptions` are first levels; `markdownColors`, `noteBarAssignment`, `noteMoneyCurrency`, `autocompleteSettings`, `reportSettings`, `linkedViews`, `vocabularies`, `eventTemplates` and the pages without a kind lie one deeper. `permissions` has none on the Mac.
- **Esc** reaches only a route that `barrierDismissible` lets go: the panel answers it itself, after the search field and before a page's own `PopScope`.
- **⌘[** is a `maybePop` of the root today and would close the whole panel; **⌘,** asks whether a `PopupRoute` is on top and would stay on.
- **`second_click_area.dart`** names the routes a click opens or closes (`_spendOn`): the panel's joins them, or the second click of a double click outside reaches the page beneath.
- **Roads that look for a page among the routes** (`app_navigator.dart`): `toSyncSettings`, `servesSharingRequest`, `_onlyGuideAbove`, `_toSharing`, `_clearAbove` would find nothing and open a second Sync page; `toCalendarOccurrence`, `_uncoverShell`, `_mayUncover` and `share_notice_listener.dart` would take the panel away without asking the pane.
- **Raw ways out in the pages:** Sync's page pushes Sharing by hand and closes its two notices by `Navigator.of(context)`; Sharing follows its own sheets by the same. Right as long as the pane has no navigator (G20).
- **`PopScope(canPop: !busy)`** of Sync's page holds the phone's way back alone: on the Mac it needs `PageSeat.guard` beside it (G24). The word list's page has a guard and registers with `QuitGuard`; the shortcut editor has neither, on the phone either.
- **The hub's rows, labels, icons, ids and keywords** are private to `settings_hub_page.dart`: one catalogue that both layouts read.
- **Every page has a search field and a query of its own** (seven of them): on the Mac they read the column's. "All rows where none match" (G19) is against the kit's "No matches" and holds in a pane alone.
- **Two sliders**: `settingsSliderRow` of the kit and `SliderSettingRow`, seven times in alerts, appearance and calendar settings. The choice's measuring (`settingsChoiceWordsFit`) is written for the phone's 14 and its padding. No page has a helper for a switch: nine files draw a `SwitchListTile`.
- **"Preview when the keyboard is hidden"** is read as off on the Mac already (`_previewWhenKeyboardHidden` of the editor's `state.dart`), so its row can go; the row that switches the preview on stays.
- **The drawer holds the five taps** (`app_drawer.dart`): a counter of its own both can use. The icon in About is out of the semantics today.
- **The guides' heights are proved on the phone's sizes alone** (`guide_sync_heights_test`): a stage draws the app's own rows, and those follow `MacLayout` and not the stage. The practice page is pushed without a kind.
- **Nothing on the phone would notice** a changed look of Fasting, Autocomplete, Developer options, Sync or Permissions (no pictures), a question on leaving the shortcut editor, or another drag of the button list. And no settings suite runs in the Mac's layout today.

## 7. Slices

| | Goal | Owns | Needs | Proofs of its own |
| --- | --- | --- | --- | --- |
| 1 | The panel: its frame (`SplitPanel`), its route, the second controller, every way out, ⌘[ and ⌘, , the replay; the pages in it as they are, with a plain column of rows | new panel files, `shell_controller.dart`, `app_navigator.dart`, `page_seat.dart`, `app_wide_commands.dart`, `app_commands.dart`, `second_click_area.dart`, `overlay_snackbar.dart`, `unified_app_bars.dart` (the pane's header), `shell_metrics.dart`, `semantics_ids.dart` | — | The open note is stored as the panel opens and read again as it closes, with the real editor; a caller's future ends once; a word list left by each of eight ways; a replay of stored settings; a new database, a rename, a switch and *Delete all* from the pane, by hand on the QA database; the flows `mac/03, 22, 23, 53, 54` as they turn, and one new |
| 2 | Roads from elsewhere: a guide over Settings and Settings over a guide, a share's notice, an alert's click, the pairing sheet's help | the roads in `app_navigator.dart`, `share_notice_listener.dart` | 1 | Each road with a clean pane, with an unsaved list, with a sheet open over the panel; a pairing code that survives |
| 3 | The words and the welcome page: every key of W9 at once, their readers but for W5's and W8's | the ARBs, `onboarding_page.dart`, the readers of the spec's §11 | — | `untranslated.txt` empty; the welcome page in three languages; the phone's strings read as before |
| 4 | The kit's rows: switch, choice, both sliders, the ring | `settings_section_list.dart`, `slider_setting_row.dart`, `focus_ring.dart`, `form_metrics.dart`, `row_metrics.dart`, the switch lines of nine pages | 3 | The phone's pictures unchanged; the Mac's at zoom 1.0 and 2.0; the longest German and Romanian words |
| 5 | The column, the search, the panes: the catalogue, General, Language, Theme, Calendar settings, Appearance, Fasting, Developer, About | `settings_hub_page.dart`, the catalogue (new), `settings_search_field.dart`, the pages named, `app_settings_dialogs.dart`, `app_drawer.dart`, `about_anta.dart` | 1, 4 | The column's keys; a search with and without a row in the pane; pictures in light and dark at 1280 and 700; the five clicks |
| 6 | The editor's pages: buttons, shortcuts, one shortcut, colours | `markdown_settings_page.dart`, `shortcut_editor_page.dart`, `markdown_colors_page.dart` | 5 | A shortcut changed and left by every way out; a drag by the one handle; the buttons over *Before* with and without the keys (G26), looked at |
| 7 | The guides' panel | the guide pages, `guide_metrics.dart`, `calendar_guide_try_card.dart`, the practice page | 2, 5 | Every card's height at 380 in the Mac's layout, all steps, three languages; a guide → Settings → back; the practice page at 700 × 480 |

Slice 1 is the largest of the four new streams and has the riskiest file of the app in it. If its builder comes near the cap, the pane's header and the messages go to slice 2.

## 8. Definition of done

Each slice: the gate (`verify` §0), its proofs, its review answered. At the close: the `mac` suite whole on a build; the phone's `settings` suite and the guides' suites; a `design-reviewer` over the matrix (en, de, ro; light, dark; zoom 1.0, 1.3, 2.0; 1280 × 800 and 700 × 480); the references (`mac-shell.md`, `feature-areas.md`, `guides.md`, `navigation.md`); a pull request.

## 9. Open and deferred

1. **"More settings"** (G5): the group with two rows, two rows of the column in its place, or none and the two unreachable. The owner's.
2. **German and Romanian**: the Mac forms are the designer's and no native speaker has read them.
3. **Which commands on a database move to the File menu** is W10's.
4. **A page on the kit** for the editor's buttons and shortcuts (G16): `docs/ui-language-adoption-roadmap.md`.
5. **"One turn"** for the second pop of G33 lasts until the waiting microtasks reach its reset: two unrelated pops already waiting count as one. No caller does so today.
6. **A page that takes itself away while it is asked from under another page** drops the road; the person asks again.
7. **A partner's sheet on the Mac takes only itself away** (G35): an alert's editor it opened would stay beneath the panel. No road leads there today; the Alerts stream's last slice looks again.
8. **The phone: a draft lost unasked.** An event's or a category's editor with a draft, its row to Sync & sharing, Sharing, a partner's event: `toCalendarOccurrenceFromList` goes down to the calendar and asks no page. Found 2027-01-02, older than the port, not cured; on the Mac the draft survives.
9. **The phone: a choice's words are measured without the bold-text setting**, so with it a word can break in its middle where the row should stack. The Mac has no such setting. Found, not cured.
10. **The phone: a slider that writes at once says its bubble's number with its label** ("Interval", then "30", as one name). Found, not cured.
11. **A title marked by a search is measured lighter than drawn in a row with a value**, on the phone as well (G44 cures the Mac's choice and slider rows). Found, not cured.
12. **Sync & sharing and Databases still draw a search field of their own in the pane**, and the column's words do not narrow them (the spec's §2 has one field): the Sync stream's, with those pages. **The Editor's pane keeps its own two filters too**, over the buttons and over the shortcuts: they narrow a list of the person's own things, and a row found from the column opens the pane as it is.
13. **Developer options shows two fields with one hint**, the column's and its own (which the spec keeps): its own needs words of its own, with the stream's strings.
14. **Alert settings' caption names permissions**: when the Alerts stream drops that row on the Mac, the caption needs a Mac form as well as the search's words.
15. **No picture shows Appearance's preview**: it draws the current week, so its pictures are taken with the preview scrolled out.
16. **Sync & sharing's rows are found from the column as they read signed out**: the name of a pairing, a failure and the items held back are not among its words. The Sync stream's, with point 12.
17. **The phone: a failed write of the shortcuts is told to nobody**, and after it every later change on that page is dropped without a word (the bar's bloc stays in its error state; only the note editor listens). Older than the port, found 2027-01-02, not cured.
18. **The phone: Save of a shortcut writes by the place in the list it was opened at**; a list that changed beneath it would take the write in another shortcut. No road was found that changes the list meanwhile. Found 2027-01-02, not cured.
19. **The phone's Editor pages, found by slice 6 and not cured:** "Collapse all" leaves the Autocomplete section open; a tap on a counter token takes the focus first, so with *After* focused the token may land in *Before*; the docked bar shows dead undo and font-size tools; in the shortcut editor at German 2.0 on 360 wide rows overflow (the repeat count row by 84); the colour samples ignore the text scale; the floating buttons have no tooltip.
20. **The formatting strip as one stop for Tab with the arrows inside**, a keyboard that reorders the buttons, and the strip's buttons announced as off while it is off (`markdown_bar.dart`): not built.
21. **The phone: a long counter name overflows the counter dropdown's row** in a shortcut's editor, on the Windows layout too. Found 2027-01-02, not cured.
22. **A share's notice has no View while only the guides and a sheet of theirs are open** (the practice filter over the practice page): any panel counts as in the way. Found by slice 7's review, not built.
23. **The phone, perhaps: at zoom 2.0 a month of six weeks may overflow the practice page** on a phone of 360 × 780. Worked out from the Mac's measures by slice 7's builder, not reproduced: the phone's suite draws the current month only.
