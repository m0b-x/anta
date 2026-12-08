<<< hand-back 1 of 1 >>>

## S6b report: an editor's Save lands on the check as it is now (EH), and the open surfaces are pinned

The slice is built in `C:\Users\mobx3\AppData\Local\Temp\anta-wt-build\frontend\anta` and is not committed. Analyze is clean and every suite I ran passed, but I ran only the suites the diff touches; the whole suite is yours. Apart from the plugin-registrant files, `git status` shows only the 13 files below.

### Files changed
- `lib/models/calendar_check.dart`: new `CheckNotice.reminderWithin(period)`, the one clamp. New `CalendarCheck.landOn(stored, from:)`, the merge. It builds the result field by field through the constructor and never through `copyWith`.
- `lib/widgets/calendar_check_editor_sheet.dart`: `CalendarCheckEditorSaved` gains `base`. An edit's Save hands back `_initialDraft` as the base; a new check and a copy hand back none. `_buildDraft` now uses `reminderWithin`, so the result is the same as before.
- `lib/controllers/check_editor_flow.dart`: passes `base` on. After an edit, the permission ask judges the check as stored, not the draft (default B).
- `lib/bloc/calendar_checks/calendar_checks_event.dart`: `ChecksSaveRequested` gains an optional `base`, which is now part of `props`.
- `lib/bloc/calendar_checks/calendar_checks_bloc.dart`: in `_save`, when a base came and the live check is readable, it writes `check.landOn(live, from: base)`. If that equals the live check, nothing is written and it answers `true`, as an unchanged save does today. If the check is gone or unreadable, the draft goes to the store, which refuses it. CS is untouched.
- `test/services/sync/firestore_rules_tables_test.dart`: "18 collections" is now "collections".
- New tests in `test/models/calendar_check_test.dart`, `test/bloc/calendar_checks_bloc_test.dart`, `test/bloc/calendar_check_detail_bloc_test.dart`, `test/services/backup_service_calendar_checks_test.dart`, `test/widgets/calendar_check_editor_sheet_test.dart`, `test/widgets/calendar_check_detail_page_test.dart` and `test/widgets/calendar_checks_page_test.dart`.

### Per item
1. **The merge:** built as above.
2. **A field the model gains later:** the existing pin of the Duplicate path (the test "Save untouched hands back a new check") checks the fields one by one, so it cannot fail when a field is added. I tied the test to the model's field count instead (default D).
3. **A check deleted while its editor is open:**
   - On the Checks page the Save is refused and "Couldn't save the check" shows once (new test).
   - On a check's page the Save is refused and nothing comes back. Nothing is said, because the page has already left and CT says a refusal waits on its caller (§9). EH's "says so once" therefore holds only on the Checks page. I strengthened the existing test there; your call if this should change.
4. **Open surfaces:**
   - (a) The list's bloc, through `CalendarCheckService.reload()` after rows are stored straight into the table: lists a pulled check, redraws a pulled edit and drops a pulled tombstone (new test).
   - (b) The check page's bloc, through the same reload: takes a rename at once with no new read, reads again after a rule change, and goes to Gone on a tombstone (new group). That the apply hooks call `reload()` is already pinned by `app_sync_apply_hooks_scope_test.dart` ("reloads the check service, so the facade answers the pulled row").
   - (b) When the check is deleted while something stands above its page, the page's route is removed from under it, and no code change was needed. What each one then does:
     - **Period sheet:** closes. Already pinned by "a gone check answers false" and "an event's sheet over the period sheet when the check goes".
     - **⋮ menu:** stays over the Checks page, and a row picked then sends nothing (new test).
     - **Delete dialog:** stays, and confirming it sends nothing. Already pinned by "the Delete dialog open when the check goes".
     - **Editor:** stays. Its Duplicate still creates the copy; its Edit Save is refused (the group "the check gone under its editor").
   - (c) A restore through `BackupService.importFromJson` reaches both blocs: the list shows the restored check, and the page whose check was replaced goes to Gone (new test).
5. **Leave-out, pause and resume:** confirmed by reading. `_setEnabled` and `_leaveOut` both read `CalendarChecks.byId` at the press. Pause and resume send only the id and the value; leave-out sends the live check whole, with no base.
6. **The comment:** done.

### Defaults I chose (lettered)
- **A. How the reminder counts as changed.** It is compared under the lesser of the two periods' ceilings. The brief's literal reading, plain draft-against-base equality, was not taken: because the draft clamps, changing Every alone would mark the reminder as changed and write the stale reminder over a remote edit.
- **B. The permission ask after an edit** judges `CalendarChecks.byId(id)` after the write. Not taken: judging the draft, whose `enabled` can be stale.
- **C. A base over a stored check this build cannot read:** no merge, and the store refuses as today. Not taken: merging onto the placeholder.
- **D. The field-count pin:** a test that ties the model's fields to the merge's edited and kept lists, so a new field fails it. Not taken: the Duplicate test's shape.
- **E.** `base` is part of `ChecksSaveRequested`'s equality.

### New tests, and how each was seen red
Each was run once against a temporary change to the code, then the change was reverted.
- **Model group `landOn (EH)`:** taking the name unconditionally, taking `excused` from the draft, comparing reminders plainly and skipping the clamp turned 12 tests red. Letting the store's name win turned the name, field-count, hidden-fields and "editor's wins" tests red.
- **List bloc group "an edit with its base (EH)":** bypassing `landOn` in `_save` turned P2, F5, the pulled rename and "nothing is written" red. Loosening the store's "is it still there" guard turned the refused-after-delete test red. Muting the list bloc's store listener turned the pull-listing test red.
- **Check page bloc group (S6b):** muting its store listener turned all 3 red.
- **Restore test:** muting both listeners turned it red.
- **Editor test (`base` handed back):** the editor not passing `base` turned it red.
- **Check page rename test (EH):** red under the same editor change, and again with only the flow dropping `base`.
- **Checks page, deleted under the editor:** a bloc that answers `true` for a gone check turned it red.
- **⋮ menu test:** `_leave` skipping a route that is not on top turned it red.
- **Checks page, "judged as it landed":** the flow judging the draft turned it red.

Existing expectations changed: one test renamed, from "Edit open, Save: sent, nothing said, the list asked again once" to "Edit open, Save: sent and refused, nothing comes back, nothing said with no page left to say it on (CT), the list asked again once". I added `expect(CalendarChecks.byId('named'), isNull);` to it. No other existing expectation changed.

### Gate
- `dart analyze lib test`: No issues found!
- Model, check service, report service, backup-checks, firestore rules, apply-hooks, both blocs, `crdt_write_guard` and `push_background_shape` (the last two read all of `lib`): `+352: All tests passed!` — 0 `[E]`.
- Editor sheet, the three Checks page suites, check page, detail body, period sheet, `sheet_bottom_clearance`: `+488: All tests passed!` — 0 `[E]`.
- `app_navigator_check_tap`, notice sheet, rule sheet, `no_break_fit`: `+135: All tests passed!` — 0 `[E]`.
- No ARB file was touched; `untranslated.txt` is 2 bytes (`{}`).
- Logs are in `C:\Users\mobx3\AppData\Local\Temp\claude\s\080657428846\scratchpad\s6b\`.

### Not verified, and out of scope
- Not verified: the whole suite, and a device pass.
- Out of scope: a check page's leave-out still writes the whole check, read at the press, with no base. So a pull that lands while that write waits in the bloc's queue (behind a fold or another write) can still be undone. The window is short, but passing that facade copy as a base would close it.

### As built
- **An editor's Save lands on the check as it is now (EH)** — `CalendarCheckEditorSaved.base` is the form's `_initialDraft`; `CheckEditorFlow` hands it to `ChecksSaveRequested.base`; `CalendarChecksBloc._save` reads `CalendarChecks.byId` in its one-at-a-time handler and writes `CalendarCheck.landOn(live, from: base)`. A landing equal to the live check writes nothing and answers `true`. A gone or unreadable check goes to the store as it came, which refuses it. A new check, a Duplicate and a check page's writes send no base.
- **The merge is the model's** — `landOn` takes each unit the form edits (name, period, match, rules, start with its day, result, reminder) from the draft only when it differs from the base, and every other field from the store, naming every field through the constructor. The reminders are compared under the lesser period ceiling, and the one taken is clamped by `CheckNotice.reminderWithin`, which `_buildDraft` also uses. A field-count test fails when the model gains a field.
- **The permission ask after an edit** judges the check as stored.
- **Pinned end to end** — a pull through `CalendarCheckService.reload()`, and a restore through `BackupService`, reach both blocs.