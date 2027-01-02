# ANTA for macOS — W5, the calendar's forms and small windows (2026-12-28)

**Status: BUILD, slices 1 to 5 landed, reviewed and answered (`6a98dfba`: the date window's answers), slice 6 building; F49's two small changes go with slice 6's answers — issue #36, branch `feature/36-macos-calendar-forms`, cut on 2027-01-01 from the rehearsal of the notes, the editor and the Calendar page (`deb0a569`); it goes into `main` after those three (program §6).** Program: `docs/macos-program.md`, row W5. Visual spec: `docs/macos-calendar-forms-spec.md`.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred

## 1. How to run this

- Load `program`, `delegation`, `ui-revamp`, `calendar-events`, `calendar-ui`, `ui-language`, `anta-context` and `flutter-principles`; `verify` and `qa-emulator` for a build or a pass. Switch to the branch the status line names.
- Before a brief is written, read `.claude/skills/anta-context/references/mac-shell.md`, its part on sheets and anchors.
- Slice 1, the container, is built alone and merged alone: Alerts (W7), Counters and Charts (W8) and Settings (W9) open their small windows through it. After slice 2 they may start; slices 3 and 4 share no file and may run side by side.
- Each slice of §7 goes to one `implementer` in a worktree of its own, is committed when its gate is green and read by one `reviewer` from its commit. One `design-reviewer` after slice 6. The device pass by a `qa-runner`.
- The presenter, the sheet frame, the metric classes, `event_sheets_flow.dart` and the goldens are hot (program §5.7): this workstream writes them by the lead's word, one writer at a time.

## 2. Why

On the Mac each of the calendar's 18 sheets opens as a card in the middle of a dimmed window, the date picker's three wheels included, which no mouse can turn. A date, a time or a filter is a small answer to a click: it belongs beside what was clicked, as an event's details already do (W4). The event form keeps the middle of the window, but 720 high at all times, with its formatting bar at a bottom edge the text can be scrolled away from.

## 3. Decisions

F1 to F18 are the `designer`'s recommended options (2026-12-26), taken by the lead under P26 and reversible: the owner's letter for each stands in brackets, as they were asked. F19 on settle what the audit of 2026-12-28 found open. Append-only.

| | Decision | Why |
| --- | --- | --- |
| F1 (A) | A click outside a small window keeps what it holds, exactly as its Done would at that moment; Esc, ✕ and ← drop it. Untouched, or where Done is off, nothing is written | How a popover behaves on a Mac. The alternative, a loss in silence, is the phone's tap outside |
| F2 (B) | A small window opened from a small window takes its place, with ← in place of ✕; one is on the screen at a time. Amends C31 of `docs/macos-calendar.md`: what a menu, a command or an alert asks for is still the panel | Beside the first there is no room at 1280 with the form open |
| F3 (C) | While the description has the keys, the formatting bar stands in the form's top line, in the title's place | Always in sight, and nothing in the form moves |
| F4, F5 (D, E) | Month and year: a typed date over the year's twelve months, no wheels; a click on a month answers at once, Apply is for the typed date | A wheel needs a finger; a click on a day answers at once as well |
| F6 (F) | The time pad keeps its keys, 36 high | Clicked or typed; `:00` and `:30` stay one press |
| F7, F8 (G, H) | Beside a row of the form, over the form's right part where the window is narrow; one width, 320, for all | The row clicked stays in sight |
| F9, F10 (I, J) | Too tall for the window, it scrolls; only a missing anchor makes a panel. Esc in the second goes one step back | A panel has 64 less height than a popover. Amends program §5.2's "a panel when it does not fit" |
| F11, F12 (K, L) | No second dimming over the form; below a toolbar button or a title, beside everything else | Edge and shadow are enough in both themes; as Mac apps do |
| F13 (M) | The event form is as tall as its rows and grows downwards; a description and a linked view fill | A short form ends in empty space today |
| F14 (N) | The text of a window's top line stops growing at 1.34 | One line in 320 in all three languages at 2.0 |
| F15 to F17 (O, P, Q) | Weekday circles 28; the date window always shows six weeks; a year's tiles name the month alone | The arrows stay under the pointer while paging |
| F18 (R) | The form scrolls only as far as the caret needs | The phone's scroll to the middle makes room for a keyboard |
| F19 | A sheet opened from a Settings row is a panel: it passes no anchor (fasting schedule and style, removed holidays, shared categories). What such a panel opens stands beside its row | Settings is a panel already; W9's P has several fields in a panel. The spec's §4 had anchored the four |
| F20 | The person's Today style, the weekend's colour and the week numbers hold in the date window's cells as on the phone; with week numbers a cell is 37 wide | The spec named one Today look; a setting does not fall silent in a picker |
| F21 | ⌘Q over a small window treats it as a click outside does: kept into its form, and then the form asks | A draft in a small window is otherwise lost unasked over a clean form |
| F22 | A filled Save only where the phone's is filled: the event form, a chart's setup, the Generator. A description, a linked view and a digest keep their text button | Program §5.2 |
| F23 | The form's focus is not dropped before a picker opens (`_blur`): the keys come back to the row that was pressed. The phone keeps the drop | With it, Tab starts over at ✕ after each pick |
| F24 | Slice 1's choices stand: ⌘↩ presses Done in a small window only; ⌘Q over a touched small window with a menu or a dialog above it is refused; a Done that cannot close stops a click outside; a click outside a second step closes both at once; a row of a panel with no free side gets its small window over the panel's end. The container alone makes a `form` hug: each `form` sheet hugs in the slice that owns it | |
| F25 | A row clicked inside a panel opens its small window beside that row also when the panel lies over an open small window, as the spec has it | The first build made it a second panel; reversed in `df6f3942` |
| F26 | The keys go to the row that was pressed by one rule, the rows' and the container's alike: it takes the row's own well, never the first control found inside it. A header's action is 28 and w600 inside a `FormSheetHeader` alone: the same button elsewhere (the alarm page's Keep, the guide's alarm preview) keeps the phone's | The first control attached got the keys: Space flipped a row's switch and ↩ cleared its value |
| F27 | F23 is built sheet by sheet, by the slice that owns each: slice 5 for its openers, the Generator with slice 6; outside this stream Categories and a chart's setup (Counters and Charts), the check's editor and its rule (the Overview), the digest and the quick alarm (Alerts) | A sheet's own `_blur()` drops the keys on the Mac until its pick moves to the row's `onOpen` |
| F28 | Slice 2's choices stand: only the title and the action stop at 1.34, a tooltip follows the zoom; a filled Save takes its 28 and 14 from the header; `onTap` is optional beside `onOpen`, never both. The event form's heading does not come and go with the description's keys: slice 6 makes it always or never | |
| F29 | A key held down does one thing. A row opens its window on a fresh press of ↩ or Space, never on a repeat; on the Mac the time pad takes a repeat of ⌫ alone | ↩ held a moment as Done closed the pad, and the repeat, back on the row, opened it again; a held digit typed a whole time and answered it |
| F30 | A click outside the time pad writes nothing while the pad still asks for AM or PM. For the rest F1 stands: what Done would answer is kept | The suggested half, which nobody had chosen, was written: an alarm twelve hours off |
| F31 | The keys go to the row's own well also when a control inside it had them, and a control is alone when nothing else beneath the anchor can take the keys, whatever widget holds it | A button inside a card kept the keys, so ↩ after its details closed pressed it; a sole control under a badge got none |
| F32 | Slice 4's choices stand: ⌘↩ is Done in a panel as in a small window, as it was before the port (F24 said a small window only); plain A and P choose AM and PM and no key is read with ⌘, ⌃ or ⌥, as the spec has it; a click on the minutes alone leaves the pad untouched; the focus line stands outside, in `onSurface`, wherever an accent line is drawn already (the active part, the suggested half), not on the filled half alone; Tab skips the pad's root; a key under the pointer has no shadow; the pad names its window by its title. Outside a header a header's action keeps the phone's height and weight and the Mac's text size | |
| F33 | The claim on a filter that is not yet stored does not hang on the page: it stays until the filter is stored, and each retry writes only while the database is the same and the Calendar still shows that filter; otherwise it ends unsaid | A filter refused once was written later over a newer one chosen in the linked Overview or Report; and leaving the section dropped the promise while the filter stayed in view |
| F34 | A quit never waits for a window that asks nothing. After a click outside or a quit the details do not come back behind a window they opened; after Done, ←, Esc and ✕ they do | ⌘Q over an event's date window hung behind the details that came back, and quit by itself when they were closed; a click outside took two clicks to leave |
| F35 | A click outside the colour step keeps the colour for what is being edited and never writes the palette: Select alone does. A colour typed, and a category made inside the step, count as touched | A nudge and a click away left a swatch for good, and a full palette's refusal was said to nobody |
| F36 | On the phone a sheet opened from the bar keeps the button's own context, and a row drops the focus only where it did before the port | Filter's ✕ had changed its colour, and six rows took the focus from a hardware keyboard |
| F37 | A picker row keeps its well when a pick gives it a button at its end | The well was built anew, its keys fell back to the title's field, and the next letter was typed into the title |
| F38 | A window's title is never cut: where one line does not hold it, it is stacked, or a shorter title that exists stands in its place. Amends F14, which promised one line in all three languages | Romanian "Culoare personalizată" is cut from a zoom of about 1.15 |
| F39 | A control of the page opens its window at itself: a filter chip as the toolbar's button does, and the palette's dot as its window's next step (F2) where its content fits there. The held search height is the small window's alone | From a chip the same filter was a centred panel; the panels of other streams had taken the held height |
| F40 | Slice 5's other choices stand: a filter that cannot be stored asks with the quit's existing question until words of its own are written; ⋮ ▸ Saved filters, the menu's commands and an event menu's dates are panels (F2); the strip's "+" is anchored wherever the strip stands. A filter pressed just before a switch of database is no longer written into the new one, on the phone as well | |
| F41 | The keys of the Mac's date grid: a key acts on a day only while its focus line shows, so after a click the first ↩ or Space only shows the line, in One date too. In Several dates and in a range ↩ is Done and Space is the click on the day; in One date both answer the day under the line. Differs from the spec's §6, where ↩ or Space is a click on the day | After three clicks on › a ↩ answered a day of a month nobody had pointed at; in Several dates ↩ took the one picked date away. The time pad already has ↩ as Done |
| F42 | After the second step is left with a date (Apply, ↩ on a typed date, a month clicked) the keys are on the grid at that day; after Esc they return to the title. Differs from the spec's §8 | With the keys on the title the second ↩ opened month and year again, and the road of a typed date never ended |
| F43 | A date typed and applied in the second step is the window's draft in One date too: a click outside answers it, Esc and ✕ do not (extends F1). A month clicked there while "Date wheel sets the date" is off stays a look at another month. A typed date without a year means the year the paging row shows. ⌘↩ on a text that is no date shows the error. The twelve months are one stop for Tab | The day stood filled after Apply and a click outside lost it without a word; a silent ⌘↩; eighteen stops round a small window |
| F44 | A held Esc acts once in every window and panel of the container, as a held ↩ and Space do (extends F29). ⌘↩ is Done where the date window and month and year stand as panels too (F32) | Held over a form with a draft, Esc closed two windows and then opened and closed the form's question until the key came up |
| F45 | Month, Year and List share one height, 276, and Year and List open with the picked date's row in sight. Chevrons and keys turn a page at once. Another month's days, and a range's band on them, stand at 65 %. A month's name keeps 8 of air at each end of its cell; the current month stays tonal, whatever the person's Today style | At 276 the Year showed January to June alone; the person's Today style is a day's |
| F46 | Slice 3's other choices stand: a day's disc at the top of its row, clear of the busy bar; the year's chevrons off at 1900 and 2100; Today in month and year writes today into the field, which then counts as touched; the window's heights 344 (380 with the switch), 414 and 504, the sum of the spec's own rows | |
| F47 | A filter that could not be stored is not tried again, and no quit asks about it: the Calendar shows it while its page does, as on the phone, and the store keeps what it held. A quit waits only for a filter's write that is still out. Supersedes F33 and the first clause of F40 | Three reviews each found another road by which a later retry wrote an older filter over a newer one: a restore, a linked page's pick in the same moment, a row that could not be read. A filter is picked again in two clicks, and where nothing is retried nothing can be written late |
| F48 | In the palette's own Add and Edit a click outside keeps the colour as Select would (F1): there the palette is what is being edited. F35 holds for the colour step of a look. The other choices of slice 5's answers stand: a picker row keeps its well by a key on the Mac, not by one shape (amends F37); Look keeps a colour that is not in the palette after a click outside; the palette's Add and Edit open beside their rows, the swatch menu's Edit and Manage stay panels; a quit does not wait for a small window opened in reply | One shape for the row shrank a phone row that is held taller (the details' Restore, 92 to 52 at zoom 2.0); a colour chosen in the palette's own Add was lost whole at a click outside |
| F49 | After the date window's answers. In Several dates and in a range ↩ is Done at once, whether the focus line shows or not: Done is no day, so it has nothing unseen to act on, and after three clicked dates one Return ends it (Space still waits for the line, F41). In the twelve months ⇞ and ⇟ turn the year, as they turn the month in the date window; the arrows go on over a year's end. The answers' other choices stand: Apply on an untouched field counts as a typed date; ⌘↩ answers a typed date held in One date; a month clicked after a typed date drops it; a held key acts once also on a question or a menu right over a small window; of several picked dates Year and List open at the one the grid was on, else the first of that year, else the first of all; the Mac's List lays out every row, the phone's stays lazy; month and year answers once on the Mac, and the phone's is as it was | The answers' builder read F41 as holding for ↩ as Done too, which made the commonest way (click, click, Return) take two presses |

## 4. The spec

`docs/macos-calendar-forms-spec.md` is the look, by sections: §1 which container, §2 the small window, §3 steps and leaving, §4 the 18 sheets, §5 the event form, §6 the pickers, §7 rows and weekdays, §8 motion, focus and semantics. Where it and §3 above differ, §3 holds. Its §4 still anchors the four sheets F19 makes panels. Three lines of it are out of date: the fade at the bar's end is 28 as in a note (`MarkdownBarMetrics.edgeFadeExtent`), no word suggestions exist in a description, and the popover's edge in dark is `outline` as built and reviewed.

## 5. Behaviour

**Must not change**

- The phone at every size: its bottom sheets, wheels, pad and tap outside; the drop of the focus before a picker; the 320 ms wait and the scroll to the middle; the `calendar`, `alerts` and `settings` suites and every widget suite of the area green and unedited.
- What each sheet returns, the order of its rows, every wording. A picker's answer is the same however it is given: a click, Done, ⌘↩, a click outside.
- The guard of a form and its question; what a quit writes; one message after Save.
- `EventSheetsFlow` as the only door into an event's sheets, and its loop from the details to the form and back; a partner's event never opens the form.
- An event's details as W4 built them: place, look, what gives way to what (C31 to C37).
- `table_calendar` at its locked version, unforked; `YearMonthTile.gridDelegate`, which the overview and the day list share; `SemanticsIds`, to which the Mac adds.
- No table, no setting, no string but what §9 lists.

**Deliberately changes, on the Mac only:** F1 to F23. `FormMetrics.bodyBottom` becomes 16 there, which moves the end of some sixty bodies by 8, pages of W6 and W8 among them.

## 6. Facts from the tree

Read on the merged tree of W2 to W4 (2026-12-28), nothing run. Symbols, not lines.

- **What stands** (`form_sheet_presenter.dart`, 41 cases): `showFormSheet(anchor:)` makes a `subSheet` or `filler` a `FormPopoverRoute` beside its anchor (`placeFormPopover`, pure); the anchor's last rectangle is kept (`_AnchorPlace._seen`); the top is fixed while a content grows; the first control has the keys; `FormSheetAnchor` for a control that must look open.
- **What does not:** the side below; the panel's edge as the horizontal extent for a row inside it (rows are inset 16, the gap is 8: by the row's own box the popover starts inside the panel); a filler's 464 (today the window's height); a place by the tallest state; the second step; a kept draft; ⌘↩.
- **The step back** has to give the first popover back to `FormPopoverRoute._open` and publish its `place` again: both are written only as a route closes and in layout, and `isAnyOpen` and the messages' place (`overlay_snackbar.dart`) read them.
- **A kept draft of two steps** runs in order: an opener applies its answer in the turn after its `await`, so the first step's Done may run only after that turn. Popping both in one turn loses the inner answer. Openers: `calendar_filter_sheet.dart` (four), `event_repeat_sheet.dart`, `event_look_sheet.dart`, `calendar_date_picker_sheet.dart`.
- **Done is a closure in each header.** `FormSheetFrame.primaryAction` is the pattern a sub-sheet lacks; its key handler (`_primaryKeys`, `_keepRepeatsOf`) is what ⌘↩ needs in a popover.
- **Two tests pin the opposite** and flip on the Mac: "⌘↩ does nothing" and the panel over an open popover, both in `form_sheet_presenter_test.dart`.
- **`form` fills** (`FormSheetKind._fills`), with eight users: event, template, digest, check, chart setup, Generator, description, linked view. `contentForm` with a column of least height (`category_editor_sheet.dart`) is the model of one that hugs.
- **No row hands out its context:** `FormPickerRow.onTap` is a `VoidCallback`; `FormMenuRow` already wraps a `Builder`. Nine picks stand in `event_editor_sheet/pickers.dart`, three in `alerts_and_links.dart`, six in `event_template_editor_sheet.dart`.
- **Fourteen sheets write `Icons.close_rounded` themselves**: ← on a second step is one read of the route in `FormSheetHeader`, not fourteen edits.
- **`FormMetrics.bodyBottom` is a `const`** used in three more: `note_match_list_sheet/mac_panel.dart`, `calendar_guide_try_overview.dart`, the default of `calendar_guide_demo_panel.dart`.
- **The date window:** `sixWeekMonthsEnforced` exists in the locked package and is used nowhere. Days are bare `GestureDetector`s: the page grid's pattern (`calendar_page/keys.dart`, `onCalendarCreated`) is the one to copy. The kind is `filler` with an `Expanded` body; a natural height needs another kind or a flag.
- **The time pad** reads plain keys alone: A and P choose AM and PM, and a key pressed with ⌘, ⌃ or ⌥ is not the pad's, ⌘↩ apart (F32).
- **Who else opens these pickers:** the Report, the Overview, a check's form, a chart's timeframe, the Generator (dates); an alert, a digest, the quick alarm (time); the Generator (weekdays).
- **Nothing would notice** on the phone: a wrong weekday size (the test compares the constant with itself), a Repeat, Look or Time sheet that keeps its draft on a tap outside, and the focus drop taken away. Slices 1, 2 and 5 write those cases first.

## 7. Slices

| | Goal | Owns | Proofs of its own |
| --- | --- | --- | --- |
| 1 | The container: below, the panel's edge as extent, a filler's height, a place by the tallest, the second step, the kept draft, ⌘↩, a `form` that hugs, F21 | `form_sheet_presenter.dart`, `form_sheet_frame.dart`, `shell_metrics.dart`, `overlay_snackbar.dart`, `quit_guard.dart` and their suites | A stub sheet of two steps, one case per cell of the spec's §3; flows `01`, `11`, `65`; by hand a click outside at the second step |
| 2 | Header, sizes, rows: the clamp, the action's 28, ←, a slot for the bar, `bodyBottom`, the weekday row, `picker_metrics.dart` with every constant, rows that give their context | `form_metrics.dart`, `form_rows/`, `picker_metrics.dart` (new) | `form_rows_test`, `mac_sizes_test`, `sheet_bottom_clearance_test`; the pictures whose 24 became 16 |
| 3 | Dates: the picker cell, the date window, month and year | `picker_cell.dart` (new), `calendar_date_picker_sheet.dart`, `month_year_picker_sheet.dart`, `year_month_tile.dart` | Mac twins of the pickers' suites, a picture, paging by trackpad and Tab by hand |
| 4 | The time pad | `time_pad_sheet.dart` | A Mac twin with A, P, Space, ↩, 12 and 24 hours |
| 5 | Openers and drafts: look, repeat, filter, check list, saved filters, category, icon; the toolbar's and the month title's anchors; dates from the details; a partner's sheets | those sheets, `event_editor_sheet/pickers.dart`, `alerts_and_links.dart`, `rules.dart`, `event_template_editor_sheet.dart`, `lib/pages/calendar_page/`, `calendar_month_header.dart`, `event_sheets_flow.dart` | One kept draft of two steps per opener; a new flow `66`; `62`, `65` |
| 6 | The event form: hugs, the bar in its top line, the caret's scroll, the description's buttons 6 lower and further in, the description's own bar on top | `event_editor_sheet.dart`, `event_editor_sheet/description.dart`, `description_views.dart`, `event_description_sheet.dart` | A picture of the form, new and full; `02`, `11`; typing by hand at 700 × 480 |

## 8. Definition of done

Each slice: the gate (`verify` §0), its proofs, its review answered. At the close: the `mac` suite whole on a build; the phone's `calendar`, `alerts`, `settings` suites; a `design-reviewer` over the matrix (en, de, ro; light, dark; zoom 1.0, 1.3, 2.0; 1280 × 800 and 700 × 480); the references (`calendar-ui`, `ui-language/references/sheet-chrome.md`, `mac-shell.md`); a pull request.

## 9. Deferred

- **The setting "Date wheel sets the date"** still acts (a month picked in the second step sets the date), but its name speaks of a wheel the Mac no longer has: a Mac wording, with W9's.
- **After a save that moved the event**, the details stand where the old chip was; to follow it needs the new chip's context.
- **Vertical scrolling through the weeks** and a grid of hours: not in the program (P8).
- **To be measured on a build:** whether one trackpad swipe turns one page of the date window; whether the hidden first step keeps its scroll without a frame that shows both.
- **After a pick by mouse the row keeps its focus line**: the Mac shows the line for a pointer too, while ✕ hides it after a click. For the stream's design review.
- **Romanian titles near the end of their line** at 320 and zoom 2.0 ("Pictogramă și culoare" has about 12 to spare in the test's font; "Culoare personalizată" beside "Selectează" once it is a step): looked at on a build.
- **The guide's panels end at 16 on a Mac**, with the Mac's rows above them: the guides' slice of Settings decides whether they keep the phone's 24 (P18).
- **The phone: in the light theme the time pad's digit keys barely stand out from the sheet's ground.** Found 2027-01-02, older than the port, not cured.
- **The phone: in Filter at zoom 2.0 "No filter" and "Update saved filter" are cut with an ellipsis in German and Romanian** (one line by rule: a name of the person's own can stand there), in the Mac's small window too. Found 2027-01-02, not cured.
- **The phone: the Calendar keeps its filter across a switch of database** until the page reads the new one's, so an empty new database shows the old filter for a moment. Older than the port, found 2027-01-02, not cured.
- **The event form's one-date row goes away when Several dates is picked**, so the keys have no row to return to. For the stream's design review.
- **An alert opened from the event form, a partner's category and a partner's event are still panels over the form's panel** (`alerts_and_links.dart`): the Alerts stream's fifth slice anchors them.
- **A mouse button held over half a second on a day does nothing** in the date window: the calendar package's long-press wins over the click, as in the Calendar page's grid. Found 2027-01-02, not cured.
- **The phone: a typed date before the earliest one allowed is moved to it without a word** (Until, for an event from 15 September: "01/03" gives 15 September). Older than the port, found 2027-01-02, not cured; on the Mac the field is the first thing met.
- **Several dates in a window of 700 × 480**: the window is 504 high and the room 464, so *Repeat the picked dates…* starts out of sight. For the stream's design review.
- **A swatch the event is wearing, given another shade in Look's palette step and left by a click outside**: the palette takes the new shade, the event probably keeps the old one, because Look has closed before the store answers; with *Select* and then *Done* it follows. By reading, no case. The cure is a small window that waits for the write before it leaves.
- **The Mac's List of several dates lays out every row** to know where the picked one lies: its speed with hundreds of dates was not measured. By hand on a build.
- **The phone: month and year has no guard against two answers in one frame** (a tap and a screen reader's press, or two fast taps): the second would close the sheet under it. Found 2027-01-02 by reading, not cured; the Mac's sheet answers once.
- **A quit does not wait for an event's write** sent just before it (the form's Save, dates changed from the details), on the phone's process end as well: the program's last stream, with the quit's guard.
