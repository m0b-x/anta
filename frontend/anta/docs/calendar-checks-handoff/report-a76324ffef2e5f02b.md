<<< hand-back 1 of 1 >>>

## W3-F/Ya — report (tree `C:\Users\mobx3\AppData\Local\Temp\anta-wt-design\frontend\anta`, on `0effc96a`, not committed)

All five items are built and the gate for this run is green. `git status` shows only the files below, plus the plugin-registrant files under `linux/`, `macos/` and `windows/` that were already there.

### Files changed
- `lib/bloc/calendar_checks/calendar_checks_event.dart` — new enum `CheckLeaveOutOutcome { written, nothingToSend, refused }` and new event `ChecksLeaveOutRequested(id, start:, end:, leaveOut:, kind:, done:)`. `ChecksSaveRequested` changed in its doc only: the stale sentence "A check page's writes, read from the store at the press, send none and are written whole" now reads "A save with none is written whole." Its behaviour and `base` are untouched.
- `lib/bloc/calendar_checks/calendar_checks_bloc.dart` — a new case in the one-at-a-time `_onEvent` plus a new method `_leaveOut(store, request)`.
- `lib/pages/calendar_check_detail_page.dart` — `_leaveOut` now only sends the request and returns its answer. It answers `refused` on its own only when the list bloc is closed.
- `lib/widgets/calendar_check_period_sheet.dart` — `onLeaveOut` now returns `Future<CheckLeaveOutOutcome>`; `_press` handles all three answers; `_titleOf` now keeps `_shownTitle`.
- `lib/utils/no_break_fit.dart` — doc only.
- Tests: `test/bloc/calendar_checks_bloc_test.dart`, `test/widgets/calendar_check_detail_page_test.dart`, `test/widgets/calendar_check_period_sheet_test.dart`, `test/widgets/support/calendar_check_period_robot.dart`, `test/widgets/sheet_bottom_clearance_test.dart` (it called `onLeaveOut`, so it had to change to compile).

### Per item
1. **EI.** The bloc reads `CalendarChecks.byId` inside `_write`, after `_checksReady`. The answer is decided in this order:
   - gone or unreadable → `refused`
   - `check.period != kind` → `nothingToSend` (DZ)
   - the same set computation as before (left out: the start is added; counted again: every stored day in [start, end] is dropped)
   - more than `CheckMetrics.maxExcused` → `refused` (CV)
   - `setEquals` with the stored set → `nothingToSend`
   - otherwise `_save(store, check.copyWith(excused:))` → `written`, or `refused` if the store refuses or throws.

   `done` completes only after the write has been awaited (CS).
2. **CU.** `refused` shows the snackbar and gives the row back, as before. `nothingToSend` gives the row back at once and says nothing. Only `written` sets `_taken`.
3. **Title.** The middle day stands in for today only until the first `CheckDetailShown`. After that every state that is not Shown keeps the last `(today, revision)` that was drawn.
4. **Util doc.** It now says the util gives back U+00A0 only, and that a run bound with U+202F or U+2060 stays whole. It also says that in a piece still too wide every bind goes, including the one before `ReportLabels.separator`'s dot. Behaviour is unchanged.

### Defaults I chose
- **a. Where the enum lives:** in `calendar_checks_event.dart`, next to its event. The sheet imports it with `show`. Not taken: a new model file.
- **b. How the three-way answer rides on `_write`:** a closure writes the outcome into a local, and `_write` keeps its bool signature. Not taken: making `_write` generic, which would touch the three existing write cases.
- **c. The robot keeps `answer(bool)`:** `true` means written, `false` means refused, and I added `answerNothingSent()`. This leaves every existing sheet test body unchanged. Not taken: `answer(CheckLeaveOutOutcome)`, which would have edited six test bodies.

### New tests, and how each was seen red
- **Page: the review's probe** — "a press queued behind an edit to the period still being written is judged after it: the check ends monthly with nothing left out (EI)". It uses a new `_HeldStore` whose save waits on a `Completer`. Red: I temporarily put the old read-at-press `ChecksSaveRequested` copy back into the page's `_leaveOut`. It failed with "Expected month, Actual week". Reverted.
- **Bloc: six tests in group "a period left out or counted again (EI)"** — written (leave out, then count again over a mid-week day); an edit queued before the press (a period change gives `nothingToSend`; a rename gives `written` and the name stays); nothing to send (kind moved, unchanged set, and `CalendarChecks.revision` does not move); refused past the cap; refused for a gone or unreadable check; refused when the store throws. Red: one temporary mutation that made `_leaveOut` answer `written` without writing. All 6 failed. Reverted.
- **Sheet: three tests** — "nothing sent gives the row back at once and says nothing; a second press asks again"; "nothing sent, and the page's bloc emits nothing after: the row is not left held" (point 2's stuck case); "a week of another year keeps its year while the sheet closes on the check gone" (Dec 8 – 14, 2025). Red: I temporarily made `nothingToSend` fall through to `written` and dropped the `_shownTitle ??`. All 3 failed: "Expected not null, Actual null" twice, and "Expected 'Dec 8 – 14, 2025', Actual 'Dec 8 – 14'". Reverted.

### Existing tests changed (detail page suite), verbatim
- Title `'a gone check answers false'` → `'a gone check is refused'`; `expect(await opened.onLeaveOut(true), isFalse);` → `final answer = opened.onLeaveOut(true); await settle(tester); expect(await answer, CheckLeaveOutOutcome.refused);`
- CV test title `'at the cap of left-out days, leaving out sends nothing, is '` → `'at the cap of left-out days, leaving out writes nothing, is '`; `expect(log.events.whereType<ChecksSaveRequested>(), isEmpty);` → `expect(log.events.whereType<ChecksLeaveOutRequested>(), hasLength(1));`. Its existing check that the stored set is unchanged still covers "nothing written".
- `sheet_bottom_clearance_test.dart`: `onLeaveOut: (_) async => true,` → `onLeaveOut: (_) async => CheckLeaveOutOutcome.written,` plus the import.
- The DZ (both `heard` variants), CU and CW tests are unchanged and green.

### Gate (all foreground, logs in `C:\Users\mobx3\AppData\Local\Temp\claude\s\080657428846\scratchpad\fix-w3-ya\`)
- `dart analyze lib test`: `No issues found!`
- `test/bloc/calendar_checks_bloc_test.dart test/bloc/calendar_check_detail_bloc_test.dart`: `+174: All tests passed!`, `[E]` count 0
- period sheet + detail page + detail body + sheet_bottom_clearance: `+281: All tests passed!`, `[E]` 0. The detail page suite also holds the bar's actions; I found no separate bar suite.
- the three Checks page suites + `test/utils/no_break_fit_test.dart` + `test/widgets/calendar_check_no_break_fit_test.dart` + the three suites that scan all of `lib/` (`test/android/push_background_shape_test.dart`, `test/database/crdt_write_guard_test.dart`, `test/services/sync/firestore_sync_gateway_test.dart`): `+167: All tests passed!`, `[E]` 0
- After a comment-only reflow in the sheet: analyze `No issues found!`, sheet suite `+92: All tests passed!`, `[E]` 0
- No ARB changed, so `untranslated.txt` does not apply. Line endings are still CRLF (CR count equals line count on every edited file).

### Deviations
- **Point 2's stuck case is proved at the sheet, not on the page.** It uses hand-set states: the press answers nothing sent, then an equal state is set, which the Cubit does not emit. On the page I could not get that order: the detail bloc hears a store change within microtasks, while the list bloc reaches the press only after its own fold's frame. So "store back before the detail bloc handles the change" cannot be staged there without racing microtasks.
- **The bloc tests were seen red through one mutation, not one per test.** All six failed under it; the page probe separately proves the queued-edit case against the real old path.

### Not verified
- The whole suite, which stays with you.
- `test/utils/calendar_report_builder_test.dart`, which checks the builder's import graph — my changes do not touch that graph.
- No device pass.

### Out of scope, noticed
- In `test/bloc/calendar_checks_bloc_test.dart`, the EH test "a period left out while the editor stood open stays left out (F5)" still sends the page's write as a whole `ChecksSaveRequested` with the comment "The check's page sends the live check whole, with no base." It stays green, but the comment now describes a path the page no longer uses. I left it alone because EH is not mine.

### As built
- **A period left out or counted again is a request, not a copy (EI)** — the page's `_leaveOut` sends `ChecksLeaveOutRequested` (id, `start`, `end`, `leaveOut`, the sheet's `kind`, `done`). `CalendarChecksBloc._leaveOut` reads `CalendarChecks.byId` in its one-at-a-time handler, after any write queued before it. It tests the kind (DZ), the cap (CV) and an unchanged set (`setEquals`), then writes only the left-out days through `_save`.
- **Three answers** — `CheckLeaveOutOutcome.written` · `nothingToSend` (judged per another period, or the set would not change) · `refused` (gone, unreadable, past the cap, the store's refusal), completed after the write is awaited (CS).
- **The row is held only for a write** — the sheet's `_press` sets `_taken` on `written` alone; `nothingToSend` releases at once, and the DZ hold comes from the state.
- **The title keeps its year while closing** — `_titleOf` keeps `_shownTitle` after the first `CheckDetailShown`.
- **`unbindToFit`'s doc** names U+00A0 as its only bind and the separator dot's case.