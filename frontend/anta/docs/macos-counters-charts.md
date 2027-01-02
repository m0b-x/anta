# ANTA for macOS — W8, Counters, Charts and Categories (2026-12-28)

**Status: BUILD, slices 1 and 2 landed, reviewed and answered (`8e740ea0`), slice 6 landed (`1a5971ee`) and reviewed twice, its answers building in two passes (K39, K40), slice 4 landed (`90fe448e`) and in its two reviews, slice 3 building — issue #39, branch `feature/39-macos-counters-charts`, cut on 2027-01-01 from the rehearsal of the notes, the editor and the Calendar page (`deb0a569`); the stream goes into `main` after the editor's (program §6).** Program: `docs/macos-program.md`, row W8, P15 and P19. Visual spec: `docs/macos-counters-charts-spec.md`.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Open and deferred

## 1. How to run this

- Load `program`, `delegation`, `ui-revamp`, `ui-language`, `anta-context`, `flutter-principles` and, for Categories and templates, `calendar-events` and `calendar-ui`; `l10n` for slice 1; `verify` and `qa-emulator` for a build or a pass. Switch to the branch the status line names.
- Before a brief is written, read `.claude/skills/anta-context/references/mac-shell.md`; for a chart also `references/note-charts.md`, which no audit of this plan has read.
- Slice 1 changes the shell and is built alone. After it slices 2, 4 and 6 share no file, and two of them can run side by side; never 2 with 3, nor 4 with 5.
- Each slice of §7 goes to one `implementer` in a worktree of its own and to one `reviewer` from its commit. One `design-reviewer` after slices 3, 4 and 6 each. The device pass by a `qa-runner`.
- The strings, the ids and the shell's files are written in slice 1 alone, for all seven.

## 2. Why

On the Mac the Charts list and a chart lie one over the other across the whole window; a day is read by a finger that drags; a counter is changed by a button drawn for a thumb and a dialog; the picker in a note pages by five; Categories shows its search field only from a certain number on. A window has room for the list beside the chart, a pointer that can read a day by passing over it, and keys.

## 3. Decisions

K1 to K19 are the `designer`'s recommended options (2026-12-26), taken by the lead under P26 and reversible, but for K8, which is not the recommended one and says so in its row: the owner's letter for each stands in brackets, as they were asked. K20 on settle what the audit of 2026-12-28 found open. Append-only.

| | Decision | Why |
| --- | --- | --- |
| K1 (A) | The goal's number stays while a day is read, for that day | Reading a day asks "how far was I" |
| K2 (B) | Charts opens on the chart last shown while the app runs, else on the first that can be read. Never during a launch's replay, nor over a newer pick, nor with the keys | An empty half of the window says nothing |
| K3 (C) | A counter's value is typed where it stands: Return, Tab and a click elsewhere write it, Esc puts it back | In place of a dialog |
| K4 (D) | From the sidebar a per-note counter shows no value and no Reset: it opens Values per Note | Without a note its value is nobody's |
| K5 (E) | The picker in a note is one list that scrolls | Pages of five are a phone's height |
| K6, K7 (F, G) | The handle at the row's end; ⋮ stays in the rows, and a right-click has the same menu | Nothing is on a right-click alone |
| K8 (H) | *Manage counters* and a chart opened from a note lie over the note, in its own column, with the way back. This is not what was asked: H had them leave for their section | Program §5.2, "one level deeper"; Back in this window steps within a column only |
| K9 (I) | A chart keeps itself current while the window can be seen, also behind another app | A window stands beside others |
| K10 (J) | A search locks the order, and the handle's tooltip says so | The phone's line above the list pushed the rows down at the first letter |
| K11 (K) | Two fingers sideways do nothing on the plot | Program §5.2: a scroll changes nothing |
| K12 (L) | The title gives way to the range switch; the list beside it names the chart | |
| K13, K14 (M, N) | Numbers stay near their names in a wide card; ✕ of a held day stands before the goal | |
| K15 to K19 (O to S) | A start value only in the form; Reset all a button that asks; deleting a category the panel; templates without an order; + and − count on a focused row | |
| K20 | Opened from a note, Counters carries that note: a per-note counter then shows its value, its stepper and Reset, as on the phone. Says what K4 left open | The person is in the note; the page over it is about it |
| K21 | The window's search field belongs to a list of notes. Charts has none, and it is away while a chart lies over a note | The chart's switch, Edit and ⋮ never go, and at 700 to 773 and 1000 to 1074 wide the two do not fit |
| K22 | *Chart* in the menu of a note's row takes the detail, as another note picked in that list does | The list is what asks |
| K23 | While a day is read its trend follows the date where both fit beside the goal, and goes first where they do not | The spec names the value and the date; the phone's line has the trend too |
| K24 | A day that is held stays held when the chart reads its notes again, as long as the day is there; a new size of the window keeps it as well | With K9 a chart is read again behind another app |
| K25 | A flat row's handle has the notes list's look (`onSurfaceVariant`); on the cards inside Settings it stays `outline`, at the start | One look for one list |
| K26 | The values under the plot stop at the 664 its numbers stop at. ✕ keeps the kit's glyph, 16, and the card its paddings | In a window of 1800 a value would stand some 1,140 from its date |
| K27 | A chart made by a newer version of the app has its text at 38 % on the Mac; on the phone only its glyph is | It opens nothing and drags nothing here; the comment that forbids it on the phone names this |
| K28 | Two faults of the phone are cured on `main` before slices 4 and 5: the picker in a note that has never been saved writes to a value no note shows; *Reset* of a per-note counter without a note does the same. With them Save of a counter's form is off while the name is empty | The Mac's new picker and page must not copy them |
| K29 | K28's cures are built on this branch, not on `main` first: each a commit of its own with its case first, before slice 4 (Reset without a note, Save with an empty name) and before slice 5 (the picker in a note never saved; *Manage counters* from such a note carries it once it is stored). Supersedes K28's "on `main`" | A fix on `main` would be merged into a slice that rewrites the same lines; one commit can be taken onto `main` alone at any time |
| K30 | + and − count only a row that shows its ring and stands in view, as Delete does: otherwise the first press shows the ring or brings the row into view, and neither that press nor its repeats count | A value must not change on a row the person cannot see is the one |
| K31 | A chart deleted on another device takes with it the sheet or dialog it opened itself, and nothing else that lies over the window, as the phone does. Slice 3 builds it | Slice 1 left the sheet standing: Save then closed it without a word and the edits were gone |
| K32 | Charts lists no notes, and every road asks that one notion (`listsNotes`): a folder opened from a note over a chart comes with its own section, never onto the Charts list. Slice 1's defaults stand: ⌥⌘F over a chart in a notes section takes the chart away; *Manage counters* closes the picker and does not reopen it; the search field is away while a chart stands alone in a notes section's detail | The first build asked only the field, and a folder two levels down landed on the Charts list with Charts still selected |
| K33 | The plot after its review. The day keys are the plot's in every state, also while a period shows no values: ←, →, Home and End never move the keys elsewhere. After a drag ends, the day under the still pointer is read, as after a click. A press that travels less than 4 is a click; a longer one is a drag and holds where it ends, inside one day's band too. Keys and a screen reader's step go on from the day that is read (held, else under the pointer, else the latest); the plot is adjustable wherever a key could hold a day, and its sentence has the trend its caption has | The review of slice 2: ← walked out of an empty month, a drag let go differently from a click, a 60-wide drag inside a wide day counted as a shake, and the reader's step and → went to different days |
| K34 (differs from the spec's §3) | Where the goal's block and the widest value do not both fit, the value stays whole and the block is the narrower one | The spec made the block as wide as its widest number and cut the value: the number is what the card is for |
| K35 | A value's digits are counted exactly: 1,000 has four, on the phone as well (a named fix, with a case on the phone's layout) | The count came from a logarithm that gives 1,000 three digits, and now sizes the trend's place and the goal's distance too |
| K36 | Slice 2's other defaults stand: at zoom 2.0 the goal's words begin their own line; the focus ring comes with the first key, not with a click; a held day is announced on a click, a drag's end or a key, once per run of repeats, and never when the reader itself moves the slider; whether the trend fits is decided for the period, alike on every day; the ring surrounds the whole plot of 260 with its labels | Each follows the spec's table or leaves the phone's way untouched; per day the trend would jump as the pointer moves |
| K37 | The choices of the plot's answers stand. Travel is measured along the plot, as the farthest point from the press: out by 60 and back is a drag, a slip up or down is a click. Nothing is held during the first 4. A drag that ends off the plot reads no day once it is let go of. The spoken sentence has the trend also where a narrow card drops it from the caption: what is said does not depend on the card's width. Digits are counted on the number as it is written, so 999.996 is a 1,000 | Each keeps K33's rule whole at its edge |
| K38 | Categories as built (`1a5971ee`), and what of it stands. The search field is the Settings pane's, with a label, and keeps 200 at every width. ⋮ and the handle are no Tab stop: ⌃↩ opens the menu. ↑ over the first row goes to the field; Esc in the field clears it and then leaves it, and on a found row does nothing. A new category's row gets the keys. A partner's row answers neither a right-click nor ⌃↩ nor ⌘⌫. The subtitle counts the person's own categories, the archived with them. The avatar is 30 at every zoom. The row's node drops "Reorder {name}" and keeps its move actions. ⌘F is bound through the note's Find, so Edit reads "Find in Note…" there until the menu's words are mended (§9 point 14) | A field that changed its width as the sidebar folds would move the buttons beside it, and the title has its room at 700 and 2.0; a Mac list leaves a search standing when Esc is pressed on a row |
| K39 | The page's writes after their review. A delete takes away its own route when it ends, whatever lies over it: the quit's question is never answered for the person. The partner's window is one of the page's sheets (one at a time, also while it loads), and a quit waits for what it writes. The goal's popover is untouched only when Done would store what is stored. The delete stands in the quit's list before anything is awaited. The Icon row asks whether a Save is writing before it drops the keys, as the phone did before the slice. **A quick third step of a reorder keeps the second, on the phone as well (a named fix, with a case on each):** the order on screen is never older than the last step made, and every step issued is in the store at the end | A route popped by its place answers whatever has come to lie on top; an order written whole from a stale screen loses the step before it for good, and the Mac's Move up and Move down make quick steps likelier than a drag |
| K40 (differs from the slice's defaults D and E) | File ▸ Rename… acts on the row with the keys, as §9 point 2 and the notes list have it: on for the person's own category that is not built-in, it opens the form. The Mac's menu, on ⋮ and on a right-click alike, leaves out what that kind of row never has (Delete… on a built-in) and shows disabled what the row has but not now: the three moves at the end they point to and under a search. No command moves the keys under a scrim. A row moved to the top stays in view, with the keys: the list's controller gets one public door on its reveal, and the notes list is untouched | Program §5.5: every context-menu action is a menu command, and a context menu hides what does not apply; a move still belongs to a row at the end of its list, and a menu whose entries keep their places is quicker to use |

## 4. The spec

`docs/macos-counters-charts-spec.md`: §1 where the pages sit, §2 the chart's toolbar and period, §3 its card, §4 the charts list, §5 Counters, §6 the picker, §7 Categories, §8 templates and vocabularies, §9 identifiers and strings. Where it and §3 above differ, §3 holds. Out of date in it: §1 and §6 on where a chart and Counters go from a note (K8, K20); `chart-more-delete`, for the id `chart-delete` stands; ✕ 18 and the card's 16 above and below (K26); the colour of a flat row's handle (K25).

## 5. Behaviour

**Must not change**

- The phone at every size: the `charts`, `charts_large`, `vocabulary`, `calendar` and `settings` suites and every widget suite of the area green; its pictures byte for byte. One exception: `series_plot_geometry_test.dart` names `ChartMetrics.plotHeight` in five `const` sizes and loses those `const`.
- A chart writes no note, stores its definition alone, reads only while it is in front, and never reads a partner's note.
- What is stored: every order, pins, the limit of charts, a counter's scope; global values under `noteId == ''`. What the picker inserts.
- Every question before a delete or a reset. A delete that is writing cannot be left.
- The launch's replay: it opens nothing deleted and awaits no push.
- `SemanticsIds`; no table; no setting; no string but the five of the spec's §9.

**Deliberately changes, on the Mac only:** K1 to K27. On the phone as well: K28.

## 6. Facts from the tree

Read on the merged tree of W2 to W4 (2026-12-28), nothing run. Symbols, not lines.

- **Places** (`shell_controller.dart`, `shellPlaces`): `charts`, `counterManagement`, `calendarCategories` are sections today; `chart` and `counterPerNote` have no place and lie over the window. `shell_guard_test` uses `charts` as its plain section in many cases and turns with it.
- **Any list counts as a list of notes** for the window's search (`app_shell.dart`, `shell_search.dart`: `_hasList`, `_whereAListIs`): once Charts has a list, ⌥⌘F would search in a column that shows no notes, and the field would take 160 or 220 of the chart's toolbar, which needs 306 at its least. Checks (W6) meets the same.
- **The empty detail** names a note in every section (`noNoteOpen`, `description_outlined`).
- **Leaving a chart** (`chart_page.dart`, `_leave`, `_covered`) works on routes: in a column it has to ask its seat, or a chart deleted elsewhere stays and a covered one reads.
- **The readout has one state** (`ValueNotifier<int?> cursor`): held and passing are two on the Mac, and every reading on the phone is a held one. While reading, the goal goes and the caption takes the whole line (`series_readout.dart`): the Mac needs an arrangement of its own, its row height computed so that nothing moves. `series_plot_test` counts layouts there.
- **Hover** is to be read from pointer moves alone (`onHover`), not from `onEnter`, which also fires as the plot comes to lie under a still pointer: to be seen on a build. `inactive` for a window behind another app is assumed too.
- **Rename and the moves of a chart** live in the list's State; the page's ⋮ has Delete alone: a shared helper.
- **The flat row's kit** (W2): `ContentRowShell(isFlat:)`, `FlatRow`, `ListKeys`, `ListColumnBody`, `ToolbarTitle`, `openRowMenu`, `ColumnEmptyState`. `ListKeys` has no hook for + and −, `ColumnEmptyState` no action, `SettingsAppBar` no subtitle: each an addition, W7 asks for the last too.
- **`ReorderHandle` must have no tooltip while it can drag**: a long press on one ends the drag.
- **The app-wide `CounterBloc` shows the note last loaded**: from the sidebar a per-note counter would show a value of none. Never read `counterValues` for it there.
- **The picker has no suite and no flow.** In a note that has no row yet, − writes a global value for a per-note counter, + shows a count it does not keep, and setting a value writes the global one: on the phone too (K28).
- **An empty name closes a counter's form** and saves nothing, on both.
- **A changed vocabulary** hears the way back alone; a row of the column, ✕, Esc and a click outside need a guard in the panel of Settings (W9).
- **Templates are read once** as their page opens; `event_template_service.dart` has no stream of changes.
- **Popovers lose typed text** at a click outside until W5's first slice: a value's, a line's and a kind's sheet pass no anchor before it.
- **Nothing would notice** on the phone: the feel of a drag over the plot, and anything in the picker.

## 7. Slices

| | Goal | Owns | Needs | Proofs of its own |
| --- | --- | --- | --- | --- |
| 1 | The places and shared pieces: Charts a list, a chart its detail; the search field for notes alone; the empty detail's words; the row's, bar's and empty state's additions; strings, ids; `_leave` and `_covered` by the seat | `shell_controller.dart`, `app_shell.dart`, `shell_search.dart`, `unified_app_bars.dart`, `column_empty_state.dart`, `list_keys.dart`, the ARBs, `semantics_ids.dart` | — | `shell_controller_test`, `shell_guard_test`, `mac_search_test`; a flow: a chart picked, deleted, ⌘[ from a chart over a note; 700 wide by hand |
| 2 | The plot and the readout: hover, held, keys, 260, the goal kept, nothing moves | `series_plot.dart`, `series_readout.dart`, `chart_metrics.dart`, `chart_page/card.dart` | 1 | The phone's pictures unchanged; the Mac's at rest, read, held and at 2.0 in 400; a flow that hovers, clicks, presses Esc; a trackpad by hand |
| 3 | The chart's page and the list: toolbar, period, ⋮, flat rows, last shown | `chart_page.dart`, `chart_page/values.dart`, `chart_toolbar.dart` (new), `charts_page.dart`, `chart_view_memory.dart`, `note_chart_door.dart`, the chart sheets | 2; W5's first for the anchors | What gives way, as a pure suite in three languages; pictures at 400 and 740; a relaunch on a chart |
| 4 | Counters and Values per Note: the rows, `ValueStepper`, typing, the menus, the form | `counter_management_page.dart`, `counter_per_note_page.dart`, `counter_form_dialog.dart`, `value_stepper.dart`, `counter_metrics.dart` (new) | 1; K28 | A stepper's suite (Return, Tab, a click elsewhere, Esc, empty, negative); a quit while a value is typed; a flow |
| 5 | The picker in a note | a new popover, `counter_picker_dialog.dart`, its entry in `app_dialogs.dart`, `_pickCounter` in the editor's `toolbar.dart` | 4; W5's first | The first suite the picker has, the phone's dialog included; a saved and a new note, both values read |
| 6 | Categories | `calendar_categories_page.dart` and its folder, a search field of a page's own, the kind, goal and delete sheets, `category_editor_sheet.dart` | 1; W5's fifth for the anchors | The phone's suite as it is; a flow with ⌘F, a move, a delete with its events moved |
| 7 | Templates and vocabularies | `event_templates_page.dart`, `event_template_service.dart`, `vocabularies_page.dart`, `vocabulary_editor_page.dart` | W9's panel, its header and its guard | A page's suite for templates, which has none; the guard by each of five ways out |

Slice 7 can as well be W9's last. W7's fifth slice edits the category form's alert rows and comes after 6.

## 8. Definition of done

Each slice: the gate (`verify` §0), its proofs, its review answered. At the close: the `mac` suite whole on a build; the phone's suites of §5; a `design-reviewer` over the matrix (en, de, ro; light, dark; zoom 1.0, 1.3, 2.0; 1280 × 800 and 700 × 480); the references (`mac-shell.md`, `note-charts.md`, `feature-areas.md`); a pull request.

## 9. Open and deferred

1. **A value's row opens its note on its line**: the editor lands on a line only from a search. Until it can without one, the note opens at its top, as on the phone.
2. **New chart, New counter, New category in the menu bar** (program §5.5): none here; *Rename* and *Delete* act on the row with the keys, as in the notes list.
3. **What ⌘[ does after a chart that opened by itself** (K2): slice 3 finds out and says.
4. **A note deleted on another device while Counters lies over it** stays until it is in front, as the editor's rule has it: + then writes a value for a deleted note. The phone does the same. Found, not cured.
5. **With a search on, a chart from a result's ⋮ takes the field away and leaves the results** (K21): for the design review, at 700 wide.
6. **Counters after a relaunch show no note's values for a moment**, until the note is read: slice 4 keeps *Set value* and the stepper off for that moment.
7. **The plot's flow (`mac/72_chart_plot`) presses no Home**: the QA harness has no Home and no End key for a Mac window (`agent_protocol.dart`, `MainFlutterWindow.swift`, the platform project's one writer). The keys are proven by cases; the program's last stream adds them if a flow needs them.
8. **In a window of 700 × 480 the dates under the plot are cut at the fold** until slice 3 folds the period row: slice 3 brings them above it at 1.0 and 1.3 and draws that picture again.
9. **The phone: a very long value (millions) is clipped on the readout's line.** Older than the port, found 2027-01-02, not cured.
10. **By hand on a build, the plot:** a trackpad over it (up and down scroll, sideways does nothing); a scroll that puts the plot under a still pointer reads nothing; click, second click, drag and Esc with a real mouse; VoiceOver on the slider, and no double speech on the arrow keys.
11. **A write that fails while the app quits ends without its message.** The store is as before, but a delete, an archive or a share that was refused is not said: the helper's rule ("one that is refused is over") is the Forms stream's and every stream's writes follow it. For the owner: whether a refused write holds the quit back.
12. **An edit whose page has gone drops the share chosen in it** (`_edit` returns before `_afterEditor`), while a new category's is written. Older than the port, the phone's as well; no road to it was found. Not cured.
13. **A category's Save is several transactions** (the category, then its profile, then its alerts), on the phone as well: a failure between them leaves the first part stored. Older than the port, found 2027-01-02, not cured.
14. **Words for the last stream:** the quit's question says "Some text couldn't be saved" for a reorder, an archive, a share or a delete; Edit reads "Find in Note…" on Categories; German `moveToTop` and `categoryMoveUp` are both "Nach oben" in one menu, and the Romanian pair is nearly as close; a delete under way has no word for a screen reader.
15. **By hand on a build, Categories:** nothing was seen on a real window; the flow `mac/77_categories` is written and linted and was never run; VoiceOver on the rows and the menu; a real ⌘Q during a delete.
