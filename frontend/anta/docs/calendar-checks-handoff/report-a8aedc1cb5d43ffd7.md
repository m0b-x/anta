<<< hand-back 1 of 1 >>>

## Review of S5b-F: `e60ba4a5` and `fa49c113`, read in `C:\Users\mobx3\AppData\Local\Temp\anta-wt-rev2` at `fa49c113`

I found no data-loss, persisted-format or crash issue. Three findings change behaviour, all low to medium. The rest are docs, tests and quality. The probes are deleted; `git status --short` shows only the plugin-registrant files under `linux/`, `macos/` and `windows/`.

### Findings, most severe first

**1. The read-back says a check "waits" when it can send nothing (goes against EC). CONFIRMED.**
- **Where:** `lib/utils/calendar_check_labels.dart:1868`: `if (waits && (result.on || reminder.on))` does not look at `canRemind`.
- **Probe:** `noticeReadBack(result: off, reminder: on, canRemind: false, waits: true)` returned `"10 checks already notify — this one waits until one of them stops."`. The same call with `waits: false` returned `"Nothing is sent."`.
- **How a user gets there:**
  - The check comes into the editor counting and stands after ten others that count (a resume past ten, or a pulled row), so `held` is false and `waits` is true.
  - In the editor, every rule is changed to "at most".
  - In the sheet, Result is switched off with Reminder left on.
  - By EC that check never takes a place, so "waits until one stops" promises something that never happens.
- **Smallest fix:** test `result.on || (reminder.on && canRemind)` there.

**2. A reminder that was set gets the seed when the period's ceiling clamps the draft down to `const CheckNotice()` (EG, and the switch-on seed). CONFIRMED.**
- **Where:** `lib/widgets/calendar_check_editor_sheet.dart:405` hands the sheet `draft.reminder`, which is clamped. `lib/widgets/calendar_check_notice_sheet.dart:151` and `:269-271` test that clamped notice against `const CheckNotice()`.
- **Probe (an editor widget test):**
  - The stored reminder was off, 3 days before, 09:00, under Week. Every was set to Day.
  - The sheet received `CheckNotice(false, 0, 540)`, which `isConst=true`, and its Time row showed `6:00 PM`.
  - Switching the reminder on, Done, Every back to Week, then Save gave `saved=CheckNotice(true, 3, 1080)`. The user's 09:00 was replaced by the seed's 18:00.
- **History:** the switch-on seed already did this before `fa49c113`; EG now also shows the seed while the switch is off. S4 accepted the ambiguity only for a stored notice that really equals `const`; here the clamp creates it.
- **Smallest fix:** decide "never set" from the editor's unclamped memory, not the clamped draft (for example, the editor passes that answer to the sheet).

**3. A name made only of zero-width characters gives an empty notification title, and blanks beside them are not trimmed (P8). CONFIRMED.**
- **Where:** `lib/utils/calendar_check_notification_content.dart:42` together with `:62-67`. `displayName` (`calendar_check_labels.dart:291-293`) trims and tests for emptiness before `checkNoticeTitle` drops U+200B and U+FEFF. `String.trim` does not remove U+200B.
- **Probe:**
  - Name `"\u200b"`: `displayName` returned `[8203]` and the title came out as `""` (length 0).
  - `checkNoticeTitle("\u200b \u200b")` returned `" "`.
  - So a restored or pulled row named `"\u200b Gym"` would be titled `" Gym"`.
- **Smallest fix:** trim after folding, and fall back to the derived or "Unnamed" name when nothing is left.

**4. The record and the skill reference do not match the build. CONFIRMED by reading and grep.**
- `docs/calendar-checks-roadmap.md:156`, row DX, still says held applies to "a check that comes in with both notices off" and that "the two switches are disabled". Since EC, a paused check with a notice on is held too, and since S1 a switch that is on stays live.
- `:164`, row EF, still names the "no 'at least' rule" cause as a hint. Brief a2 item 6 removed that hint.
- `.claude/skills/ui-language/references/row-primitives.md` has 0 mentions of `valueInLabelNode` and `labelTemplates`. Its one `semanticsHint` line is the picker row's, so `FormSwitchRow.semanticsHint` is missing too.
- **Fix:** the `docs:` commit that follows these two.

**5. Tests: the kept-rows cache (`_noticeRows`) is pinned only for the keyboard slide and a changed value. PLAUSIBLE gap; the behaviour itself is sound.**
- **Where:** `test/widgets/calendar_check_editor_sheet_test.dart:1224`.
- **Not pinned:** a locale or text-scale change under the open editor, a week start arriving through `didUpdateWidget`, a rule's comparison flipping, and `reassemble`.
- **My probe of locale and scale:**
  - en 1.0 gave `(Off, 54.0, 54.0)`.
  - After switching the platform to de 2.0 under the open editor: `(Aus, Sonntag · 20:00, 134.0, 134.0)`.
  - A fresh editor in de 2.0 gave the same: `(Aus, Sonntag · 20:00, 134.0, 134.0)`.
- **Suggestion:** turn that probe into a pin.

**6. Tests: some new pins may pass without their fix. PLAUSIBLE.**
- The EE test "en at 1.0 on 412 × 915: both values stand beside" may well have passed on the old per-row templates.
- I did not revert any fix to see a test go red, so the "each new pin seen red" claims are unverified.

**7. Quality: the editor's two notice rows measure the same text many times over. PLAUSIBLE, low.**
- **Where:** `calendar_check_editor_sheet.dart`, `_buildNotices`.
- Each row's sizing set holds 2 × (number of values) rows (about 24). Each of those measures 2 labels plus about 12 values, so roughly 340 text measurements happen on the first build and on every locale, scale or value change. The cache keeps this off the keyboard slide.
- **Fix, if wanted:** compute the stacked-or-beside decision once and hand it to the rows.

**8. `CategoryService.reorder` asks for an alert pass even when the order did not change. PLAUSIBLE, low.**
- **Where:** `lib/services/category_service.dart:492-499`. `_persistReorder` always answers true, and `calendar_categories_page.dart:761` calls `reorder` on every drop.
- A drag dropped back in place would therefore ask a pass that changes nothing.
- **Fix:** compare against the order the catalogue holds before writing or asking.

**9. Note, as the spec has it, not a defect.** A taken resume of a check that counts but stands behind ten others that count still asks for the permission, though nothing arms until a place frees (`calendar_check_detail_page.dart:275-279`).

### Checked and found sound
- **EC everywhere.** `counts` decides `taken`, `placeOf`, `plan`, `anyNotifying`, the editor's `held` (:409), `CheckEditorFlow` (:121) and the resume (:278). The sync hooks' `_ruleHolds` reads `AlertScheduler.reportDigestOrCheckNotifies`, which reads `anyNotifying`. Only `hasNotifying()` (allowed, and broader) and the stored column read `notifies`.
- **EC's accepted side effect.** A paused check with a notice on opens held. Its on switches stay live and can be turned off. Save is held only by rule problems, so nothing then fails to save.
- **S1.** The `resultLive` / `reminderLive` logic is right. A hint appears only on a switch that is off and held, and none for the missing-"at least" cause. The When and Time rows follow their switch.
- **ED.**
  - `paused` comes first in `noticeReadBack`, and its line is one of the slot's candidates (the matrix test now includes the paused state).
  - The en, de and ro texts are word for word the decided ones, and the three generated files have the key.
  - `untranslated.txt` is `{}`, and the three ARBs each hold 166 `calendarCheck*` keys.
- **EG.** Done hands back `_result` and `_reminder.copyWith(offset:)`, never the shown seed. An untouched Done in the editor leaves its memory equal to `const`, so the editor is not dirty. The seeds against the ceilings came out as day 0/0, week 2/6, month 2/27, year 2/30 (probe).
- **S3.** I walked every path: the offset changed and changed back, only the time changed, the reminder switched off and on, Every changed in between, and a seed at a clamp. Apart from finding 2, all keep or replace the memory as CH says.
- **EE templates.** They include "Off", "Needs an 'at least' rule", both seeds, every period under the current week start and clock, and both present values.
- **`_noticeRows`.** Every input of the kept widgets is either a string in the key or a constant. The `onTap` tear-off is bound to the same State. Theme, scale and locale reach the kept instances through inherited widgets. `reassemble` clears the cache.
- **Primitives.** With `labelTemplates`, `semanticsHint` and `valueInLabelNode` at their defaults, the tree and the geometry are what they were. The FormMeterRow part is untouched. The asserts are consistent.
- **Resume.** `ChecksEnabledRequested` is sent from one place only. The ask runs only for a written resume of a check that counts while the page is mounted, and is unawaited.
- **Passes.** `reorder` asks after the link. `updateCategory` asks only when the name, colour or icon changed (`shown`). The P8 patterns drop only U+200B and U+FEFF and keep a run of no-break spaces alone.
- **§5 (must not change).** No semantics id, stored enum, schema version or string was removed or renamed. Numbers come from `CheckMetrics`, and `reminderManyDays` was moved there.
- **Changed expectations.** The editor rows went 48 → 54 at 1.0 and 48 → 66 at 1.3, which follows from EE. The renamed sheet test's `onChanged isNull` → `isNotNull` follows S1.
- **Analyze and suites.** `dart analyze lib`: "No issues found!". Green, with `[E]` count 0 in each saved log:
  - The six checks suites (notice sheet, editor, detail page, labels, planner, content): `+386: All tests passed!`
  - `form_rows_test`, the two Checks page suites and `sheet_bottom_clearance`: `+425: All tests passed!`
  - `alert_scheduler_test`: `+284 ~1: All other tests passed!`

The logs are in `C:\Users\mobx3\AppData\Local\Temp\claude\s\080657428846\scratchpad\rev-s5bf\`.

### Not reached
The whole suite, `test/goldens`, `test/android`, `test/l10n`, and `calendar_checks_page_bar` or any third Checks page suite. A week start arriving through `didUpdateWidget` and the 12-hour clock in the EE matrix were read, not run. TalkBack and anything on a device were not checked.

Verified end to end: findings 1–3 through probes in this tree; the locale and scale rebuild of the kept rows; analyze clean; the suites listed above green.
Could not check: whether each new pin fails without its fix (that needs reverting code, and I was read-only), the whole suite and the goldens (turn budget), and screen-reader or device behaviour (no device in scope).