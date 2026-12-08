<<< hand-back 1 of 1 >>>

## Review of `0effc96a` (S6b, EH): findings, most severe first

I ran no probe inside the review tree. All probes are in `C:\Users\mobx3\AppData\Local\Temp\claude\s\080657428846\scratchpad\reviewer-s6b\` and were run from the review tree with `flutter test <absolute path>`. Afterwards `git status --short` in `anta-wt-rev2` shows only the plugin-registrant files.

### 1. A reminder the user set is dropped when Every changes in the same edit — CONFIRMED, no concurrency needed
- **Where:** `lib/models/calendar_check.dart`, `landOn`, the `keepsReminder` line: `reminder.reminderWithin(from.period) == from.reminder.reminderWithin(period)`.
- **What goes wrong:** the draft's reminder is clamped under the period the form opened with. When the stored offset is already at the lower of the two ceilings, a raised offset clamps back to it, compares equal, and the store's reminder wins.
- **Inputs:**
  - A daily check with its reminder on (0 days, 18:00). The user changes Every to week and sets 3 days before. The Save writes 0 days.
  - A weekly check with its reminder at 6 days. The user changes Every to month and sets 13. The Save writes 6.
- **Probe:** `land_probe_test.dart`:
  - `A landed reminder offset=6 period=TargetPeriod.month`
  - `B landed reminder offset=0 period=TargetPeriod.week`
  - A full scan over every period pair, offsets 0/1/2/6/7/27/28/30/31, on and off, and the period also changed on the store's side: `total=41472 drops=4608 overwrites=0 overCeiling=0`.
- **The rest of the reminder logic holds:** an untouched reminder is never written over the store's, and no landing exceeds the landed period's ceiling.
- **Smallest fix:** compare the draft's reminder with the opened reminder clamped under the draft's period only, i.e. `reminder == from.reminder.reminderWithin(period)`. The decoder already keeps the stored offset under the stored period's ceiling, so an untouched reminder still compares equal, and both reminder pins in `calendar_check_test.dart` still hold. Add a pin for the day→week case and the week→month case.

### 2. In the gap between a pull's merge and the apply hook's reload, a Save can write over the merged row, bring back a tombstone, or flatten a newer build's payload — CONFIRMED (the probe repeats `_save`'s logic rather than driving the bloc)
- **Where:**
  - `lib/bloc/calendar_checks/calendar_checks_bloc.dart:326-331`: the landing is made on the facade (`CalendarChecks.byId`).
  - `lib/services/calendar_check_service.dart:244-258`: `save` checks `_liveById`, which reads `_cache`, not the table.
  - `lib/database/daos/calendar_check_dao.dart:72-84`: the upsert clears `isDeleted` and stamps a new HLC.
- **Why the gap is real:** the merge commits rows to the table first. `_appReloadCalendar` (`lib/services/sync/app_sync_apply_hooks.dart:588-617`) reloads the checks only after categories, profiles, templates, events, occurrences, presence, skips, alerts and digests, one at a time. A Save handled in that gap lands on the old facade.
- **Probe:** `race_probe_test.dart` stores a row through the DAO without a reload, then runs `_save`'s edit branch line for line.
  - **R1, a pulled rename and period change:** `rowBefore name=Remote v=2; rowAfter name=Cardio v=3`. The Save put back the old name and the week period, under a newer stamp, so it is pushed. EH was meant to stop exactly this.
  - **R2, a pulled tombstone:** `R2 ok=true live rows=[Legs]`. The row is back. This breaks CJ.
  - **R3, a pulled `v:2` payload from a newer build:** `R3 ok=true payload={"v":1,...}`. The newer payload is flattened (default C does not hold in the gap). This is a persisted-data compatibility loss.
  - **R4, the same after `reload()`:** `ok=false payload={"v":2}`. Correctly refused.
- **Before or after this commit:** R2 and R3 were already possible before it, and so was R1 (the whole draft was written). But the commit is the fix for R1. Its new doc comment (bloc 308-312: "or behind a pull — reads what that one left"; "goes to the store … which refuses it") is untrue for this gap.
- **Smallest fix:** make the landing, and the live/readable check, inside the store's write chain, on the row as stored. For example, `CalendarCheckService.save(draft, base:)` reloads or reads the row inside `_serializeAsking`, then lands, and refuses when the row is a tombstone or unreadable. Pin it with a test that upserts through the DAO without `reload()` and then saves.

### 3. Rules and Every taken from different sides can store a check no editor could save — CONFIRMED
- **Where:** `lib/models/calendar_check.dart`, `landOn`. It clamps the reminder under the landed period but never judges the rules under it.
- **Input:** a monthly check with "at least 10 days". One side sets Every to week, then this editor raises the target to 20 days without touching Every.
- **Probe:** `combo_probe_test.dart`: `landed period=TargetPeriod.week target=20 problem=CheckRuleProblem.daysTooMany saved=true stored=TargetPeriod.week/20`.
- **Effect:** the stored check can never be kept, and the next editor holds Save until a field is fixed. The same happens the other way round (the user changes Every, the store changed the rules).
- **Not settled:** EH does not cover this case, so it is your decision. Options: treat period and rules as one unit when either changed, or refuse the landing with the existing "Couldn't save the check".

### 4. An edit opened from a check's page, whose check is deleted or becomes unreadable meanwhile, is refused without a word — PLAUSIBLE (pinned as intended by the changed detail-page test)
- **Where:** `lib/controllers/check_editor_flow.dart:129`.
- **Path:** the page leaves from under the editor (`_leave`), so `context` is unmounted. `written == false` is then returned unsaid.
- **Conflict:** EH says "refuses the Save and says so once". CT and §9 say a refusal with no page left is not said. The builder flagged this (report, item 3).
- **Effect:** the user pressed Save, the sheet closed as if saved, and the edit is gone silently. That is the "loses an edit without a sound" case.
- **Possible fix, your decision:** say it where a page still stands. The Checks page is under it, so the flow could keep a fallback context or messenger captured from the list's side.

### 5. The page's leave-out still writes the whole check read at the press — PLAUSIBLE, low
- **Where:** `lib/pages/calendar_check_detail_page.dart:443-458`. The builder listed this as out of scope.
- **Paths:**
  - A leave-out queued behind an editor's landing (Save, then the period sheet's leave-out tapped before the write's reload) writes the pre-Save copy and undoes the edit.
  - A pull handled between the press and the handler is undone in the same way.
- **Fix:** have the handler take the excused set alone and land it on the live check.

### 6. The permission ask falls back to the draft — PLAUSIBLE, very low
- **Where:** `check_editor_flow.dart:123-125`, `CalendarChecks.byId(id) ?? result.check`.
- **Path:** the check is gone, or the reload failed, between the write's answer and this read. The draft (`enabled` from the opened copy) is then judged, so the flow can ask for the permission for a check that sends nothing.
- **Fix:** with a base, judge only the stored check and ask nothing when it is gone.

### 7. Tests
- No pin covers findings 1, 2 or 3 (the period-change reminder drop, the merge-before-reload gap, the rule/period landing).
- These new pins would fail without the fix: the model's `landOn` group; the bloc tests "two editors (P2)", "left out (F5)", "rename pulled", "nothing is written"; the page tests "judged as it landed" and "rename pulled while the editor is open".
- These pass without it and guard existing behaviour (fine, the brief asked for them): "deleted by a pull: refused", "a pull through the store's reload lists…", the detail bloc's S6b group, and the backup restore test.
- The one changed expectation (the detail page's "Edit open, Save … refused … nothing said (CT)") is justified by CT, but it is the very behaviour finding 4 questions.

### 8. Quality
- The doc comment of `_save` (bloc 308-312) and of `landOn` ("compared under the lesser of the two periods' ceilings") describe finding 2's gap and finding 1's defect as intended behaviour.
- The record (`docs/calendar-checks-roadmap.md`) still says S6b is "in flight", and the "As built" block is not in it yet. That is for the docs commit that follows.

## Checked and found sound
- `_initialDraft` and the draft are built by the same `_buildDraft` (name trimmed, reminder clamped, no rule normalised on open), so an untouched form returns `null`. The form takes `initial` once and never moves.
- `landOn` takes the name, match, rules, start/startDay pair and result from the draft when changed and from the store when not. Excused, enabled, order, id, createdAt and isReadable always come from the store. A field changed and changed back counts as unchanged, and on a same-field conflict the editor's value wins.
- Create and Duplicate send no base and take the `id.isEmpty` path as before.
- A check deleted or made unreadable, once the store has reloaded, is refused: R4 and the new page test show the snackbar once on the Checks page.
- A landing equal to the live check writes nothing and answers true.
- `base` in `props` has no effect: `_oneAtATime` is `asyncExpand`, with no de-duplication, and no test matches the event by equality without a base.
- CS kept. Forgiveness now runs over `written.rules`, which is correct. Default B judges the stored check: paused meanwhile, it asks nothing.
- §5 re-read against the diff: no schema, enum, semantics-id, ARB, settings or alert-registry change.
- `dart analyze lib`: "No issues found!". The 8 test files the commit touched: `+483: All tests passed!`.

---
I verified end to end: the `landOn` reminder drop (a scan over every period pair), the stored invalid rule/period combination, and, through a probe that repeats `_save`'s branch over a real in-memory database and `CalendarCheckService`, the write-back, resurrection and payload flattening in the merge-before-reload gap; plus analyze and every suite the commit touched.
I could not check: the whole suite, a device pass, the gap driven through the real bloc and `SyncEngine` with the apply hooks (my probe repeats `_save` rather than dispatching the event), and how long that gap lasts on a phone.