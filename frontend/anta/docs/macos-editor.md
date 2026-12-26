# ANTA for macOS — W3, the editor (2026-12-25)

**Status: IN PROGRESS — E0, the safety net, is committed (`0a5d9939`); of E1, "no text lost" is committed (`53f631e9`, `e601960e`) and what its second review led to (E18–E21) is building; the notes' places are merged in (`1c980aba`, the program's P23), and the note's place in a column builds after. Issue #32, branch `feature/32-macos-editor`.** One workstream of the program in `docs/macos-program.md`: that record's §5 is the contract, and `docs/macos-seam.md` §4 says how a surface uses the shell. Nothing here repeats them.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred

## 1. How to run this

- Load `program`, `delegation`, `ui-revamp`, `markdown-engine`, `ui-language`, `anta-context` and `flutter-principles`; `verify` and `qa-emulator` for a build or a pass. Switch to the branch the status line names.
- Before a brief is written, read `.claude/skills/anta-context/references/mac-shell.md`: how a page joins the Mac layout, as W1 built it. What W1 left for this workstream is in the seam record's §6 and §9, in the entries that name W3.
- A Fable session leads and builds nothing. E1 needs no drawing and starts at once; one `designer` pass (§4) runs beside it for E2. Each slice of §7 goes to one `implementer` in a worktree of its own, is committed when its gate is green and read by one `reviewer` from its commit; E1's reviewer is told to look for lost text before anything else. One `design-reviewer` after E2; the device pass by a `qa-runner`.
- The workstream owns the paths of §6, `packages/re_editor/` among them. A hot file of the program's §5.7 is changed by the lead between two slices, on a line in the implementer's report.
- W2, the notes list, runs beside it. The two meet only in the shell: this one never edits a list, and a list's writes reach it through the storage services' `changes`.

## 2. Why

The engine already runs on macOS with a keyboard and a mouse. The page does not: it is a route whose `PopScope` alone runs the safe exit, so a note replaced in its column, a section change or a quit has nothing to call, and `dispose` writes no text. The survey (area 4, 45 rows) counted four ways to lose text, a ⌘F that opens an invisible search, and handlers private to the page that a menu bar cannot reach.

## 3. Decisions

The lead's, 2026-12-25, from the program's §5.8 (board 1), the survey's unknowns and the audit of the two blocs that day. The owner overrules any with a word. Append-only.

| | Decision | Why |
| --- | --- | --- |
| E1 | A note opens in the detail column: beside a list it replaces what the detail shows; from another note (a wiki link) and over a page that has no list (a chart's value, an event's note) it sits one level deeper, with the back control. A new note likewise | Program §5.2 and §5.8 ("Go ▸ Back returns"); the phone stacks a second live editor for a wiki link |
| E2 | Before a note is replaced, goes back, loses its section, or the window hides or the app quits, the editor writes what it holds: the phone's exit steps — the save or the create, then the text of a note deleted elsewhere filed as a new one — behind `PageSeat.guard` and the quit's registry. It asks the user nothing; a write that fails refuses the move and says so | Survey rows 1–9. Only a pop runs those steps today |
| E3 | `dispose` hands any text still unwritten to the save coordinator, on the phone too | It cancels the timers and writes nothing (row 2): up to five seconds of typing, or all of it with auto-save off. With E2 in place it finds nothing to write; it is the net under a seat that goes without being asked |
| E4 | A note deleted from the list while it is open closes without writing, as its own Delete does; one renamed or moved there takes the new title and folder. A note deleted on another device keeps the phone's rule | The editor ignores every change made on this device (`remote.dart`, "if not remote, return"), which was safe while no list could be seen beside it (audit). A delete in the list is the user's own, behind its question |
| E5 | One editor per note: undo ends when another note opens | Program §5.8; a State is never handed another note (row 10) |
| E6 | The bar holds the title with the save status, then Preview, Send a copy and More; no drawer, no back and menu pair. "Preview when the keyboard is hidden" is not read on the Mac | Program §5.1 and §5.8. With that setting on, a Mac, which never shows a keyboard, could not edit the note at all (row 42) |
| E7 | The markdown bar sits above the text at the Mac's height, its hairline under it, and the find bar takes its row. What does not fit scrolls sideways under the wheel and the trackpad while the pointer is over it, behind the phone's edge fade | Program §5.1: nothing on the window's bottom edge. A mouse cannot drag the strip (row 25) |
| E8 | The text is capped to a readable width by its padding, so the whole column still takes a click and the scroll rail stays at the column's edge; a paste is reflowed to that width, and the preview takes the same cap | Survey rows 17–19: the reflow writes hard breaks into the note at whatever width it measures |
| E9 | A click does what a tap does — a checkbox, a link, a tag, a wiki link, a money line — with the pointing hand over what will act. A third click selects the line; ⌃A, ⌃E, ⌃K, Page Up and Page Down work; a click on the bar or the toolbar keeps the caret | Program §5.8; survey rows 34–37 |
| E10 | ⌘F opens the note's find bar, ⌘G and ⇧⌘G step through the matches, Esc closes it; "type a match number" opens by a click as well as a long press | Survey rows 39–40: ⌘F starts the fork's own session, whose field is never mounted |
| E11 | Format, Edit, File and View are bound to the open note: Bold and Italic through the page's own handler, so that a shortcut the user edited is the one applied, the user's shortcuts as a submenu, Edit's six through the editor's controller. Each is off while the note is read-only, previewed or loading. The fork keeps its own keys where no menu item has them, ⌘D as "delete line" among them | Survey rows 28–32, 38 and 44: the fork's fixed ⌘B and ⌘I would double the menu's |
| E12 | A tag fills the notes' search (W2); Counters is its section; the bar's settings open where Settings open (W9). Until those land each opens as it does today, over the window | Survey row 16 |
| E13 | Replace is a second row of the find bar's height, shown when asked for, and the one place the text moves; on a read-only note, which has no markdown bar, find's own row moves it too. Amends E7 | 2026-12-26, from the renders: a second field does not fit the first row at 700 wide |
| E14 | The text's cap grows with the zoom and the editor's font size, from 640 at the default size; with line numbers on, the text stands at the left beside them. Amends E8 | 2026-12-26, from the renders: a fixed 640 holds about 43 characters at zoom 2.0, and the fork draws line numbers outside the text's padding |
| E15 | The Generator's sheet is a panel like every form: the room its pinned preview and its dock are sized from is the panel's own height, not the window's times the phone's sheet factor; the chips that stand over the keyboard on the phone stand at the panel's foot while one of its text fields has the keys; Insert answers ⌘↩. Its button scrolls with the bar's strip (E7). With E2, and its look is read by E2's design review | 2026-12-26: the Generator (#24) reached `main` after the survey and was merged into the seam (`31638511`). Its sheet opens through the presenter but still measures the phone's sheet (`generator_sheet.dart`, `build`); the seam record's §6 names what that merge left |
| E16 | The editor builds no signal for its settings: the program's P22 gives the Settings panel the place of a page over the window, so `didPushNext` and `didPopNext` reach the editor as they do today. Amends E1's slice | 2026-12-26: a listener per page would be built three times over, and the editor's `didPushNext` is also where it writes before a database switch |
| E17 | Text that outlives its page — what `dispose` hands to `LateNoteWriter` — is written over a row only when that row is still what the page's text was based on and no editor has the note open; otherwise it is kept as a new note beside it. It is never written into another database. Amends E3 | 2026-12-26, from the review of `53f631e9`: with the page gone nobody is left to notice a conflict, and the first build wrote the old text over a row another device had just merged. A duplicate is right where an overwrite would be wrong |
| E18 | A leave waits for the page's own text and for nothing else: the seat's guard says yes once the page's title and text are stored, in their note or as a new note where that refuses them. What the page still owes of another device's text — a copy whose filing failed, a change not yet handled, a claim whose announcement has not come — goes to `LateNoteWriter` at `dispose`, and no clock decides any of it. Amends E2 and E3 | 2026-12-26, from the review of `e601960e`: a claim dropped after three seconds lost the other device's text under a slow merge, one left by a rolled-back merge stalled every later leave, and a fully saved page refused to go while a pull was queued |
| E19 | A quit on the Mac writes first and then asks once: after the flush, anything still unwritten — a mounted page's text, or text the writer holds — brings one dialog, Cancel or **Quit anyway**; with nothing unwritten there is no dialog. The writer is no longer one of `QuitGuard`'s questions; the phone and a forced exit are as they were. Amends E2 | The same review: a quit could pass with text only in memory, and a write that kept failing held every quit, logout and shutdown with only Force Quit left. The user decides, once |
| E20 | A title is written apart from a body. A late title writes the title alone, whatever the body is, and is dropped where an editor has the note open; a late body goes only over the body it was based on, and a rename made elsewhere does not turn it into a new note. A mounted page, like the writer, never writes or files into a database other than the one it opened in. Amends E17 | The same review: a title edited before the body had loaded became an empty new note and the rename was dropped; a body changed elsewhere turned a rename into a copy of the old body |
| E21 | Text kept as a new note says so in neutral words (`noteTextKeptAsNew`) wherever the cause is not a delete announced from another device, which keeps the phone's `syncNoteKeptAsNew`. Every late text of a stored note carries a notice, and a notice can never fail a write | The same review: the phone's notice names a delete on another device and would be false for a note deleted here, changed under a late write or reopened after a failed exit; and a notice that threw inside the retried write made a second note |

## 4. The spec

Board 1 of the program's mock, at the Mac's sizes (`docs/macos-seam-sizes.md`). The `designer` pass returns, as tokens and metric constants: the note's toolbar with the save status in each of its states; the markdown bar above the text — button, glyph and letter sizes, the hairline, the fade, the suggestion row that shares its height — and the find bar in its row; the text's cap and its padding at 1280 and at 700 wide, with and without a list beside it; the preview under the same cap; the read-only and the loading note. Its lettered defaults are the lead's to decide. This section then holds its numbers.

The pass ran on 2026-12-26: the numbers are `docs/macos-editor-spec.md`, and its §9 keeps the fifteen defaults, A to O, as taken. Specified there and never drawn, so the design review looks at them first: the shared sign in the toolbar, the read-only line starting at 22, the pressed state, the "searching" chip, the reorder panel under the toolbar, the stats strip, and every pointer shape. Its files outside this workstream, changed by the lead on a builder's line: `app_theme.dart`, `unified_app_bars.dart`, `row_metrics.dart`, `semantics_ids.dart`, `shell_back_button.dart`; `note_search_metrics.dart` is this workstream's, and `editorBarDecoration` is also read by `autocomplete_settings_page.dart`.

## 5. Behaviour

**Must not change** (with the program's §5.6 and the seam's §5):

- The phone's editor: its route, its bar, its drawer, the docked markdown bar, the keyboard inset, its exit order and every notice it shows; the editor's suites and goldens green and unedited, except where E3 adds a case.
- What is written: a note's text byte for byte, its title rules (a taken title keeps the old one), positions, CRDT fields, the conflict copy, the kept text of a note deleted elsewhere.
- Auto-save's timing and its retry ladder; the hot path while typing (`markdown-engine`, "fork and hot path").
- `packages/re_editor/` stays an owned fork: every change there has its test in the fork's suite.

**Deliberately changes:** E1–E12 on the Mac; E3 and the editor hearing this device's own deletes, renames and moves (E4) on both, where the phone has no way to cause one beside an open note. On the phone as well, from "no text lost": a new note's way back waits for its create; an exit whose write failed is tried again behind the page (E3, E17); text a note refuses is filed where the page force-saves, at `inactive` too, and the page stays open where that filing fails; the notice of E21.

## 6. Facts from the tree

Survey area 4 in `docs/macos-program-survey.md` holds the rows by number, read at `3197f453`: re-grep before editing.

- **Owns:** `lib/pages/optimized_note_editor_page.dart` and its parts; `lib/widgets/modern_editor_wrapper.dart`, `markdown_bar.dart`, `note_search_bar.dart`, `note_overflow_menu.dart`, `editor_chunk_overlay.dart`, `source_mapped_markdown_view.dart`; `lib/controllers/note_save_coordinator.dart`, `shortcut_applier.dart`; `lib/services/auto_save_service.dart`; `lib/utils/editor_width_calculator.dart`; `lib/constants/markdown_bar_metrics.dart`, by the lead's word, since no other surface reads it; `packages/re_editor/`; their tests, and `tool/qa/flows/mac/` flows of its own.
- **Not its own:** the two bloc folders stay as they are (seam D26); `label_swatch_strip.dart` and `folder_picker_dialog.dart` are W2's, used as they are.
- **The blocs** (audit, 2026-12-25). A seated editor has its own note bloc, so another editor's `Created` cannot reach it. Closing that bloc delivers the events already added, and a create in flight is stored though its answer is dropped. `flush` returns once a create is dispatched, so text typed after it has only a debounce behind it (rows 3–4): the guard waits for the storage write. The editor's own saves and a list's drag reorder also arrive as this device's `updated`, so E4 tells its own writes apart.
- **In front.** `_isCurrentRoute` reads the route, which for a seated page is the home: `PageSeat.isShown` and `isFrontmost` answer instead (row 15). The counter and markdown bar blocs hold one "current note" for the whole app; `dispose` clears it after the next editor's `initState` has set it (row 11).
- **Leaving.** Delete, a remote delete, the exit and "Open folder" pop the navigator (row 14): `PageSeat.leave`. The editor's kept text of a deleted note is not written at a quit and registers with `QuitGuard` (seam §6). A quit from a note not yet created relaunches on the page beneath it (program §8). Since the notes' places are in (`1c980aba`), "Open folder" asks for a page of the list column (W2's N15) and never for one over the window: a folder the sidebar lists is a pick, which asks the note's guard, and a deeper one lies over the list and leaves the note alone.
- **Settings.** The editor re-reads them on `didPopNext`, which a panel over the window never sends by itself (row 13): the shell sends it for the Settings panel (E16, the program's P22).
- **From the safety net (`0a5d9939`).** `test/widgets/mac_editor_seated_test.dart` seats the real page and pins what it does today, each loss named "today: …" for E1 to flip. Lost today: the text typed since the last save when the note is replaced, its section changes or Root is picked; the tail typed while an update or a new note's create is still out, on the way back as a route too — the phone does this today; a titled new note replaced during its title lookup, whole; a write that fails on the way back, and the page leaves anyway. Written already: a hidden window, a quit, a note covered in its column. Also pinned: after a remote delete of a clean seated note the page stays with its saves off, since its raw pop is refused; the phone's drawer opens inside the column; a covered editor still reads as the current route; the counter's "current note" is null once A is replaced by B.
- **From the seam, as built:** `PageSeat` (`isShown`, `isFrontmost`, `leave`, `guard`) and `AppNavigator.listen`; a seated page's own note and folder blocs and its focus scope; `SeatedBar` with the way back and the toolbar's reserved ends; the panel a sheet opens in; `AppCommandScope`; `QuitGuard`; the right-click menu M0 repaired.
- **Left by the seam, and where it lands here.** The editor's guard is the first a column meets: a pick that waits on it outlives the page it came from, and a page's own leave that such a pick overtook is lost when the pick is then refused (E1). A note bloc's `close()` must go on leaving the shared `NoteStorageService` alone (`optimized_note_bloc.dart:537`), and the markdown bar's bloc is still one for the whole app. The page sets `drawer:` whatever its seat (E2's chrome). No `autofocus` behind the loading state, or a note opened from a row takes the keys from the list a frame later (seam D41). A link to a heading of the note already open is dropped with its arguments by the shell (`shell_controller.dart`, a place already on top): it has to reach the live page. The editor's own keys against the menu's, and Edit's items enabled only where they apply, are slice E5 (seam §9).

## 7. Slices

| | Builds | Besides the gate |
| --- | --- | --- |
| E0 | The safety net: a widget suite that seats the editor in the detail column as it is, and a `mac` flow that types into a note | — |
| E1 | The editor in its column, and no text lost: the place rules, leaving by the seat, the guard and the quit (E2), `dispose` (E3), a create that is awaited and adopted by the page that asked, this device's changes (E4), "in front" by the seat, the counter's note | On a build: type, pick another note at once, and the text is there; the same for a section change, a hidden window and ⌘Q |
| E2 | The chrome: E6, E7, E8, the snackbar that no longer clears a docked bar, and the Generator's sheet as a panel (E15) | — |
| E3 | The fork under a pointer and the Mac's keys (E9) | By hand, for the owner's list: an accent held, an input method's candidates, dictation, the emoji picker |
| E4 | Find (E10) | — |
| E5 | The commands (E11), and a second press of a menu key opening no second sheet | On a build: each menu item's state in a read-only, a previewed and an editable note |
| E6 | The close: the `mac` flows whole, the design review, the references, the pull request | The phone's editor flows on the emulator |

## 8. Definition of done

1. On the phone: the suite green, the goldens unchanged, the saved flows that open a note green on the emulator.
2. No text is lost on the Mac build when, straight after typing: another note is picked; the section changes; the window is closed; ⌘Q is pressed; a second new note is asked for; the note is created and typed into again before the create returns.
3. A note deleted in the list closes; one renamed there shows its new title; one deleted on another device keeps its text as a new note.
4. At 1280 × 800 and 700 × 480, light and dark, en / de / ro: the bar above the text scrolls under the wheel, the text holds its cap, a paste breaks at the cap, the preview matches it.
5. ⌘F, ⌘G, ⇧⌘G and Esc work in the note; ⌘B applies the user's own Bold; every menu item is off in a read-only note.
6. A right-click, a triple click, ⌃A, ⌃E and Page Down do what they do in the system's text fields.
7. Every string is in the three ARBs, every control a flow targets has an id, and `qa pass mac` is green with `errors --strict` clean.

## 9. Deferred

- **Undo that survives leaving a note**: the owner's call (survey, area 4, unknowns).
- **A click that places the caret on a link instead of following it**, and ⌘D as anything but "delete line": the owner's.
- **The counter picker as a popover** (W5's anchor).
- **Word wrap off has no sideways scrollbar** (row 21).
- **A create that stores and then throws is created again by its retry, and one that never returns holds its page**: both older than the port (`OptimizedNoteBloc._onCreateNote`). The first wants the note's id chosen before the first try, so that a retry finds its row.
- **Text held while the database is switched is let go** (`LateNoteWriter._letGo`): each switcher should flush `UnsavedWorkRegistry` first — every caller of `setActiveDatabaseName`, the rename made while the database is closed, and `deleteAllData`. W10's.
- **`note_only_over_test` proves the comparison of E17, not that it shares the write's transaction.**
