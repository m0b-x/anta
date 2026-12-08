<<< hand-back 1 of 1 >>>

## Review R3: `d48bfa3e`, `76bc2e99`, `41d2dcf7`, read in `C:\Users\mobx3\AppData\Local\Temp\anta-wt-design\frontend\anta` at `fa49c113`

I found five issues. Only the first could lose data, and it is an older problem that the DZ guard does not cover. Nothing contradicts §5. The suites and analyze are green.

### Findings, most severe first

**1. A period-sheet press can undo a check edit that is still waiting in the list bloc's queue. PLAUSIBLE. This is older than DZ, and the DZ guard does not see it.**
- **Where:** `lib/pages/calendar_check_detail_page.dart` around lines 420–437 (`_leaveOut`), with `lib/bloc/calendar_checks/calendar_checks_bloc.dart:87` (`_oneAtATime`) and `:304` (`_save`).
- **What happens:** `_leaveOut` reads the store's check (`CalendarChecks.byId`), runs the DZ test `check.period != kind` against it, then queues `check.copyWith(excused:)` on `_checks`. An editor's `ChecksSaveRequested(period: month)` may already be queued or running on `_checks` before the store has taken it. In that case:
  - the store still says "weekly", so the DZ guard passes;
  - the week's copy is queued after the edit;
  - `_save` has no stale check (it only compares against `byId`), so that copy is written last.
- **Result:** the monthly edit is silently reverted to weekly, plus the left-out week. The same happens to any field the queued edit changed (name, rules).
- **Why the tests miss it:** the DZ test "the period edited through the list's bloc" lets the edit finish (`settle` + `pumpAndSettle`) before anything is pressed.
- **How likely:** the window is one in-flight write, so this is unlikely, but the loss is silent.
- **Probe for you to run:** in `calendar_check_detail_page_test.dart`, use a `_PublishingStore` whose `save` waits on a Completer. Add the monthly `ChecksSaveRequested`, and while that write is held, press `checkPeriodExclude` on last week's open sheet, then release. Today you would expect `period == week` and `excused` holding last week; the right outcome is `month` and empty.
- **Smallest fix:** have the list bloc apply the left-out change inside its own handler: one event carrying the id, the day, add or remove, and the sheet's kind, which reads `byId` and re-checks the period when it runs, instead of a whole check copied at press time.

**2. The sheet's action can stay disabled for good after a press that sent nothing. PLAUSIBLE. This breaks CU's "never longer".**
- **Where:** `lib/widgets/calendar_check_period_sheet.dart:265-269` and `:293-297`, with `calendar_check_detail_bloc.dart:176-181`.
- **What happens:** the page answers `true` with nothing sent while the store says monthly. The sheet keeps `_writing = true, _taken = true` and waits for a later state that is not reading. If the store goes back to weekly before the detail bloc handles the first `CheckDetailStoreChanged` (an undo, or two writes close together), both events read the same weekly check, hit `if (check == _check) return;`, and nothing is emitted. The row then stays disabled with no outcome until some unrelated state arrives.
- **Smallest fix:** when the page answers "not sent", the sheet should not mark the write taken; release the row when the next settled state shows the sheet's own kind, or right away if the current state already does. Alternatively, `_leaveOut` could return a third outcome.

**3. While the sheet closes on `CheckDetailGone`, its title drops its year. CONFIRMED, cosmetic.**
- **Where:** `lib/widgets/calendar_check_period_sheet.dart:196-205` (`_titleOf`).
- **What happens:** any state that is not `CheckDetailShown` falls back to the period's middle day as "today", and that includes `Gone` arriving after the sheet was shown. A week of 2025 seen in 2026 loses ", 2025" during the close animation. Before this commit the title was built in the sheet's own `build` and did not rebuild on `Gone`.
- **Probe output** (week Dec 8–14 2025, today Dec 8 2026; `states.set(CheckDetailGone())`, then `pump` and `pump(50ms)`):
  `PROBE before="Dec 8 – 14, 2025"` / `PROBE closing="Dec 8 – 14" sheets=1`
- **Smallest fix:** use the fallback only before the first `Shown`; after that, keep the last `today` and `revision` that were selected.

**4. `unbindToFit` only knows U+00A0, and it releases the bind before the separator dot. CONFIRMED for the behaviour, PLAUSIBLE for impact.**
- **Where:** `lib/utils/no_break_fit.dart:3`, `:57-59`.
- Probe results:
  - A run bound with U+202F comes back unchanged even when too wide: `"a^b^c^d^e^f" @80 -> "a^b^c^d^e^f"` (^ = U+202F).
  - In a piece that is still too wide, every U+00A0 is given back, including `ReportLabels.separator`'s `\u00a0·`: `"Sehrlangeswortohnebindung_·" @80 -> "Sehrlangeswortohnebindung ·"` (_ = U+00A0).
- **No impact today:**
  - No U+202F appears in `lib/utils` or the ARBs.
  - U+2060 appears only in `ReportLabels`' busiest-hour range, which no opted-in row draws.
  - The dot case needs a single word already wider than the line, and such a run breaks mid-word anyway, so this is not a regression.
- **Smallest fix:** leave the `\u00a0·` bind alone, and document that only U+00A0 is handled.

**5. The So far values are measured without a locale (builder default d). PLAUSIBLE, negligible.**
- **Where:** `lib/widgets/calendar_check_detail_body.dart` (`_fitValue`).
- The caption `Text` is drawn with the context's locale; the measure has none. This matches `reportCaptionLines` and makes no width difference for Latin text in en/de/ro.

### Checked and sound
- **DZ, the hold and the page guard:**
  - The row is held while `state.check.period != widget.kind`, and the page guard compares the store's period with the kind taken when the sheet opened.
  - The kind test runs before the cap test, so CV still holds.
  - A press that sends nothing shows no snackbar, does not close the sheet and moves no count.
  - The read that lands under the new kind closes the sheet through `_otherKind`. That holds even when the month's start equals the week's start, because `_otherKind` is checked before the evidence.
  - CU and CW hold apart from finding 2.
- **The title `BlocSelector`:**
  - The record `({today, revision})` compares by value.
  - Reading and evidence states do not rebuild the header (pinned by `same(header)`), and the body's `BlocConsumer` is separate.
- **EB:**
  - `periodTitle` leaves a week bare only when both ends are in today's year.
  - It does not depend on the week start or ISO numbering.
  - Before the first read the middle day stands for today.
- **Romanian "o dată":** only counted measures reach `calendarCheckSpokenOf`; the few and other forms are unchanged; the generated ro file matches the ARB.
- **`_extentsOf`:**
  - The item extents and each row's `SizedBox` are its only readers. Nothing else (a jump, a scrubber, an offset) computes from row heights.
  - The label and caption maxima match how `FormMeterRow` lays out a row with `labelTrailing` and `reserveUnderLabel`.
  - No app-wide `TextHeightBehavior` exists that would skew the measure.
- **`drawnScale` / `drawnFits`:**
  - The four pairings match `_name`'s clamp exactly, so they are neither too loose nor too strict.
  - Drawing uses the same scaled widths.
  - A theoretical float result of 0.9999 at step 1 would choose letters, which is within DJ.
- **The year list's period rows (not opted in) cannot be cut mid-word:**
  - Probe in Roboto at 2.0: the widest bound run is de week `21.–27._Sept.` at 181.2 dp, against a label width of 244 at 360 and 204 at 320.
  - en and ro are narrower; days and months are 75–152 dp.
- **The sheet title with EB's longer dated weeks:**
  - Widest run `28._Dez._2026_–` at 239.8 dp against a stacked slot of 296 at 320 wide, at 2.0.
  - Romanian is 228.0, so nothing is cut.
- **`FormMeterRow` with the flag off:** it builds the same `Text` as before, and `_captionHeight` is unchanged in effect.
- **`FormMeterRow` with the flag on:**
  - It measures in the drawn style (bold text, scaler, direction, locale) at the label's real width.
  - None of the five rows sits under an intrinsic query.
  - Screen readers still get the bound original through `semanticsLabel ?? label`, with the `Text` excluded.
  - `find.text(bound)` no longer finds a label once it is unbound; the plain-text finders (deviations B and C) still compare the whole sentence, so they still tell a right label from a wrong one.
- **Cost of the opt-in:**
  - Probe: German "Jede Kategorie_· mindestens_150_Min." takes 3 layouts and 33.4 µs per call at 2.0, and 17.1 µs when it fits (test VM).
  - The Checks list is a lazy `SliverList.builder`, so only visible rows pay, and scrolling builds only incoming rows.
  - That is not visible at fifty checks.
- **Deviation D** (`pump` before the tap) is a test-only need: `ensureVisible` does not pump.
- **New pins:**
  - The DZ page tests fail without the guard: a press captured before the store moved leads to `excused` non-empty.
  - The list-bloc DZ test pins the hold through `onTap == null`.
  - The new-day test fails under the old code, which built the title in the sheet's `build`.
- **§5 against the three diffs:**
  - The Report's files and rows are untouched: `ReportDetailReadRow` is unchanged and the flag defaults off.
  - No schema or migration change, no semantics id renamed, no literals.
  - The ARB change is a translation fix and generated files were not hand-edited.
- **Gate checks I ran:**
  - `dart analyze lib test`: `No issues found!`
  - Suites, logs in `C:\Users\mobx3\AppData\Local\Temp\claude\s\080657428846\scratchpad\rev-r3\`:
    - `run1.log` (no_break_fit util and widget, period_labels, period_sheet, year_list): `+271: All tests passed!`, 0 `[E]`.
    - `run2.log` (detail_page, detail_body, calendar_check_labels): `+230: All tests passed!`, 0 `[E]`.
  - Both probes are deleted; `git status --short` shows only the plugin-registrant files under `linux/`, `macos/`, `windows/`.

### Not checked
- `form_rows_test.dart`, the Report suites and the whole suite: not run, for time.
- I did not re-check by mutation that the EA pins go red without the fix; that needs a `lib` edit, which I am not allowed to make.
- Not run: QA flows (§5 item 8), a device, a non-linear system font scale, Noto fonts for de/ro.
- Findings 1 and 2 need probes with a held store and with the real bloc's event timing; they are described above for you to run.

Verified end to end: analyze clean; the eight targeted suites green; the title's lost year (finding 3) reproduced; the util's U+00A0-only and separator behaviour (finding 4) reproduced; real-font widths for the year rows and sheet titles; the opt-in's cost measured.
Could not check: findings 1 and 2 at runtime (they need a held-store or bloc-timing probe), mutation reds (no `lib` edits allowed), QA flows and devices, and the whole suite and the Report suites (time).