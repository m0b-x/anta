<<< hand-back 1 of 1 >>>

## Look re-check: fa49c113, 41d2dcf7 and 76bc2e99 (tree `C:\Users\mobx3\AppData\Local\Temp\anta-wt-look`, detached at fa49c113)

One fix does not fully hold. On a 24-hour clock, on 360 wide at 1.0 in English, the editor's Result and Reminder rows still change form and height at runtime (finding 1). Everything else in the brief's four states holds by measurement.

**Gate lines**
- `dart analyze lib test` → `No issues found!`. I ran it after deleting the scratch tests.
- I ran nine suites in one call: `flutter test --reporter failures-only` on the notice sheet, editor sheet, no_break_fit (widget), year list, detail body, no_break_fit (utils), period labels, labels and form_rows test files → `+723: All tests passed!`, 0 `[E]`.
- `git status --short` lists only the 7 plugin-registrant files under `linux/`, `macos/`, `windows/`. The three scratch tests (`test/zz_look_sheets_test.dart`, `test/zz_look_page_test.dart`, `test/zz_look_clock_test.dart`) are deleted; no `test/scratch_goldens/` was created.

### Findings, most severe first

1. **Severity 2 · CONFIRMED · editor Result and Reminder rows (EE) change form and height after a change made in the notice sheet.**
   - **State:** 360 wide, English, 1.0, 24-hour clock.
   - **Measured:** both rows stand beside their labels at 48.0 dp, off and on, under every period. Then I set When to "the day after" and Days before to 27 in the notice sheet. After Done, both rows stack at 54.0 dp, and Delete moves from 115.0 to 127.0 dp below the Result row's top. They stay at 54 under Year.
   - **Cause:** `_noticeTemplates` (`lib/widgets/calendar_check_editor_sheet.dart:801-834`) sizes over each notice's own current days and time. A two-digit "27 days before · 18:00" is not in the set until the user picks it.
   - **Plausible, not measured:**
     - Under Week, more days before changes the weekday (Friday → Wednesday), which is wider and could flip the form the same way.
     - On a 12-hour clock, a change of time could do the same at 412 wide.
   - **Rules:** the UI language ("a row's height changes with locale and text scale, never at runtime"); EE's own claim that on 360 at 1.0 both rows stand stacked at 54 dp.
   - **Why the suite misses it:** the 12-hour clock (the harness default) always stacks at 360, so it hides this. With 24-hour in German and Romanian, every state stacks at 54 and nothing moves.
   - **Asked for:** the template set should hold every value the sheet can produce — each weekday, days 0 to 30 at their widest, the widest time — not only the current values.

2. **Severity 1 · CONFIRMED · editor at 2.0: both notice rows are 134 dp tall while drawing two lines (~70 dp).**
   - **State:** 360 and 412 wide, every locale.
   - Each row carries about 30 dp of empty space above and below, next to the Period rows at about 95 dp. Render: `…\look-recheck\editor_both_de_light_360_2.0.png`.
   - This is a direct consequence of EE (one height over every value). It is within the decision, but it reads weak at 2.0.

3. **Severity 1 · CONFIRMED · notice sheet: the Reminder switch row reserves its tallest subtitle, leaving a blank band under the visible subtitle.**
   - **State:** German and Romanian. At 1.0 the row is 76 dp with a one-line subtitle (about 14 dp blank). At 2.0 it is 168 dp with two lines shown (about 50 dp blank).
   - The text block sits at the top while the switch is centred, so they look misaligned.
   - **Rule:** §5.1 `subtitleTemplates: [both]`. As specified, but it reads as a missing line.
   - Renders: `owner\3_notice_paused_de_dark_360.png`, `notice_both_de_light_360_2.0.png`.

4. **Severity 1 · CONFIRMED · year axis at 2.0 (German, English, Romanian; 360 wide): the gaps between month names are uneven.**
   - Jan → Mär is 4.00 dp, exactly the `axisLabelMinGap` minimum. The other gaps are 16.3–21.6 dp.
   - Jan is clamped inside the strip, about 12 dp right of its own week, so "Jan Mär" reads as a pair.
   - The rule (gap ≥ 4, no overlap, nothing outside the strip) holds. This is cosmetic.

5. **Severity 1 · CONFIRMED · a user's category word wider than its line is cut.**
   - "Wassergymnastik" is 242.6 dp against a 230.0 dp line at 2.0 (German, Romanian and English; a check's page and the period sheet). It draws "Wassergymnasti / k +1 ·", stranding one letter.
   - No line breaker can avoid this, and it is not an EA fault. EA's "a word may not be cut" cannot hold for user data wider than the line.
   - Render: `period_newyear_de_light_360_2.0.png`.

6. **Severity 1 · CONFIRMED (render) · German 2.0 notice sheet: the Days before stepper stays beside a two-line label ("Tage / vorher").**
   - Sheets §9.2 says that at 2.0 the stepper drops under its label, end-aligned.
   - This predates these commits; the stepper's layout code did not change in fa49c113.

7. **Severity 0 · CONFIRMED · the year axis at 1.0–1.6 draws all twelve months as letters.**
   - Romanian gives three identical "I"s (ianuarie, iunie, iulie); English and German give "J" three times.
   - This follows the spec ("MMM, else the narrow letter"). DJ covers only the case where the axis steps.

8. **Severity 0 · observation · the held switch's hint repeats the read-back sentence.**
   - The hint is "10 checks already notify — switch one off first." TalkBack will say it on each switch and again on the read-back.
   - It is what EF asks for.

### L1–L10
- **L1 (lines broken inside a word):** fixed. I swept every laid-out paragraph in German and Romanian (English too on the page) at 1.0, 1.15, 1.3, 1.6 and 2.0 on 360 wide: the Checks page's rows, a check's page with every scroll position of the year list, the editor and the period sheet, with long categories and a text condition. The only hit is the single word wider than its line (finding 5). The year list's period rows have no word break at any scale.
- **L2 (sheet 16 dp under §9.1's sum):** not applicable; the spec note is in. Measured 502.0 in English and 516.0 in German at 1.0, plus the inset.
- **L3 (editor rows ragged, height changing off/on):** fixed for switching and for Every in every cell measured (2 widths × 3 locales × 3 scales, both clocks). Not fixed for a days change on a 24-hour clock in English at 360 (finding 1).
- **L4 (no reason for a switch that cannot be turned on):** fixed. In English, German and Romanian, the held switches carry the hint on their own node; the "no at least rule" case carries the reason in the subtitle and has no hint.
- **L5 (scales in between):** not applicable to this batch. No overflow at 1.15 or 1.6 on the page; the sheets were not re-run at 1.5 or 1.8.
- **L6 (never-set notice previews 09:00 / 0 days):** fixed. Time and Days before read 20:00, 18:00 and 2 before and after switching on, in all 18 cells.
- **L7 (stepper is four nodes):** fixed. Three nodes in English, German and Romanian: "Days before\n2" / "Tage vorher\n2" / "Zile înainte\n2", plus Later and Earlier as tooltips.
- **L8 (held subtitle at full ink under a dimmed title):** not changed, by decision. Measured: the subtitle is onSurfaceVariant at 8.88 light and 9.56 dark.
- **L9 (route announced as "Dialog", no heading flag):** not applicable; not changed.
- **L10 (banner, open button and 12-hour clock in the owner's renders):** fixed in this batch. The three owner renders have no debug banner, no open button behind the scrim, and a 24-hour clock.

### Spec checklist
- Notice sheet one height in every state, per cell:
  - 360 wide: 502 en / 516 de and ro at 1.0; 577 at 1.3; 717.6 (the clamp) at 2.0.
  - 412 wide: 502 at 1.0; 531 en / 577 de and ro at 1.3; 784 en and ro / 841.8 de at 2.0.
  - 10 states per cell (never set, never set + Result, + both, paused, held, held with both on, both, no "at least" rule, month, daily).
  - Verdict: holds.
- EG seeds shown under the off switch and unchanged by switching on: holds.
- ED paused line in place of every other sentence, same height: holds.
- EF hint on the switch node in en / de / ro: holds.
- Stepper three nodes: holds.
- 48 dp targets and labelled-target guidelines, held and never-set states, light and dark: pass.
- Contrast from the tokens:
  - Light: onSurface/rowGroup 16.23, onSurfaceVariant/rowGroup 8.88, primary/pageGround 5.60.
  - Dark: 12.57, 9.56, 10.91.
  - Verdict: pass.
- EE one form and one height across off, on and the four periods: holds, except finding 1.
- EE on 360 at 1.0, stacked at 54 dp: holds on a 12-hour clock in all three locales, and on a 24-hour clock in German and Romanian. In English on a 24-hour clock both stand beside at 48 dp, so it deviates.
- EE on 412 at 1.0, both beside: holds.
- EA no word cut: holds, except user words wider than the line.
- Period-row slots at 1.15 and 1.6 (also 1.0, 1.3, 2.0; en, de, ro): 0 faults and no layout error. Holds.
- Axis gap at 2.0: at least 4.00 dp, 0 names outside the strip; "Jan Mär Mai Jul Sep Nov" scaled about 0.86. Holds.
- EB titles: holds in all three locales. English examples:
  - "Dec 29, 2025 – Jan 4, 2026"
  - "Dec 28, 2026 – Jan 3, 2027"
  - "Dec 22 – 28, 2025"
  - running week "Dec 7 – 13"
- German and Romanian EB titles are dated the same way. The German 2.0 period sheet title wraps between words.

### Device-only checks for the qa-runner
1. With the phone on a 24-hour clock at 360-ish width and 1.0, open a weekly check's editor. Set the Reminder's days before to 5, then switch to Month and set 27. Screenshot the Notifications group before and after to see whether Delete moves (finding 1).
2. With TalkBack, open the notice sheet of a held check. Hear the hint on each switch, then the read-back. Confirm the order and that the sentence is not said three times.
3. Switch a notice on and off; confirm the live region announces once per change.
4. At the system's 200% (non-linear scaling) in German and Romanian: the rule labels and So far on a check's page, and the axis spacing.
5. Check ș, ț, „“ and · in the system font.
6. Check the notice sheet's height on gesture and 3-button navigation (502 plus the inset).

I verified end to end, by measurement and render, the notice sheet matrix, the editor's two rows on both clocks, the word-break sweep, the period-row slots, the axis gaps and the EB titles. I could not check real-device font metrics, TalkBack timing, the non-linear Android 14 scaling (I rendered with linear `TextScaler`) or shadows.

### Files
Owner renders, in `C:\Users\mobx3\AppData\Local\Temp\claude\s\080657428846\scratchpad\look-recheck\owner\`:
- `1_editor_notifications_both_on_en_light_360.png` (24-hour clock, rows beside at 48 dp)
- `2_notice_never_set_en_light_360.png`
- `3_notice_paused_de_dark_360.png`

Evidence renders and logs, in `C:\Users\mobx3\AppData\Local\Temp\claude\s\080657428846\scratchpad\look-recheck\`:
- `notice_held_en_light_360.png`
- `notice_both_de_light_360_2.0.png`
- `notice_never_ro_dark_412_1.3.png`
- `editor_both_de_light_360_2.0.png`
- `editor_off_ro_dark_412_1.0.png`
- `page_year_de_light_360_2.0.png`
- `period_newyear_de_light_360_2.0.png`
- `sheets.log`, `page.log`, `clock.log`, `suites.log`