# Calendar checks — custom timeframes, the designer's spec (2026-12-11)

This spec gives the look of record §11.3.7–§11.3.10 (decisions ES–FH). The content and behaviour are the record's. It extends `sheets.md` (the editor, the notice sheet's sub-sheet shape, the rule sheet's typed target) and `pages.md` (§2.3–§2.6, §3, §4). It does not restate anything that stays as shipped.

Every height below was measured at 360 wide with real Roboto, ±1 dp, unless it is marked "sum". "en / de / ro" columns read 1.0 / 1.3 / 2.0. The renders are real-font scratch goldens of composed shipped primitives, plus the shipped editor through `CheckEditorRobot`; the new widgets were not built when this was written, so whole-surface sums marked "sum" are arithmetic, not measurements.

## Contents
1. Primitives and what is kept · 2. The editor's Period group · 3. `CalendarCheckLengthSheet` · 4. The Checks page · 5. A check's page and the period sheet · 6. New constants · 7. New semantics ids · 8. Lettered defaults · 9. Words challenged and missing · 10. Not rendered · 11. What the design-reviewer re-renders · 12. The lead's rulings

## 1. Primitives and what is kept

- **There is no new primitive.** One existing primitive gains a parameter (B): `FormMenuItem.dividerBefore` (bool, default false). When it is true, `showFormMenu` puts `PopupMenuDivider(height: AppTheme.menuDividerHeight)` before that item, and `_formMenuHeightOf` adds `AppTheme.menuDividerHeight` for it, so the menu still flips above its row correctly. A menu without it draws exactly as today. This extends `test/widgets/form_rows_test.dart` (or the menu item's own suite) in the same slice.
- Sized rows stay `CheckSizedRow` (`calendar_check_sheet_parts.dart`), and read-backs stay `FormCaptionSlot` at `FormMetrics.groupCaptionPadding`. The typed number is `FormStepperRow(controller:)`, as the rule sheet's target is.
- **Unchanged:** the Name row, the Rules group, the Notifications group, the Delete group, the notice sheet, the rule and number sheets, and every calendar-shape row on both pages. The strip's painter and its geometry also stay as they are.

## 2. The editor — the Period group

```
PERIOD
( ↻  Repeats                     Every 2 weeks › )   FormMenuRow, sized
( |→ Counts from                           Now › )   FormMenuRow, sized (as shipped)
( →| Until                        Mar 14, 2027 › )   FormMenuRow, sized (new)
  This period: Dec 7 – 20, 2026. The last one ends on Mar 14, 2027.   FormCaptionSlot (new)
NOTIFICATIONS …
```

The group is `FormRowGroup(trailingGap: false)` with three rows. It is followed by the read-back slot, then `SizedBox(RowMetrics.groupGap)`, then the Notifications label. This is the rule sheet's group, read-back, gap sequence. Every row's hairline sits at `FormMetrics.dividerIndentGlyph` (52).

| Row | Spec | Id |
| --- | --- | --- |
| Section | `FormSectionLabel(text: overviewPeriod)`, as shipped. | — |
| **Repeats** | `FormMenuRow<RepeatChoice>(glyph: Icons.repeat_rounded, label: calendarCheckRepeats, value: <phrase>, menuWidth: FormMetrics.menuWidth)` inside `CheckSizedRow(dividerIndent: dividerIndentGlyph)`.<br>**Value:** for `every` 1, the unit's `calendarCheckEveryDay…Year`; above 1, `calendarCheckRepeatEvery(count, unit)`; for a one-time check, `calendarCheckRepeatOnce`.<br>**Candidates** (`valueTemplates` and the sizer's rows): the four unit phrases, `calendarCheckRepeatEvery` at each unit's ceiling (999 days, 99 weeks, 99 months, 10 years), the current value, and "Doesn't repeat".<br>**Menu items:** Every day · Every week · Every month · Every year, then Custom… with `dividerBefore: true`, then Doesn't repeat.<br>**Tick:** the unit when `every` is 1; Custom… when `every` is above 1; Doesn't repeat for a one-time check.<br>Picking Custom… (the ticked item included) `_blur()`s and opens §3's sheet in its Every form. | `check-editor-period`; items `check-editor-period-<day\|week\|month\|year\|custom\|once>` |
| **Counts from** | As shipped: glyph `Icons.start_rounded`, ids, sizer, date picker. Two additions:<br>- The `created` item's word is `calendarCheckStartThisPeriod(selectName)`, which reads "Now" for a custom shape and "Today" for a one-time check.<br>- For a one-time check the item `firstEvent` is `FormMenuItem(enabled: false)`: 38 %, announced disabled, never hidden. The row itself stays live.<br>**Candidates:** the shipped set plus "Now". "Today" is already among them. | unchanged |
| **Until** | `FormMenuRow<CheckUntil>(glyph: Icons.keyboard_tab_rounded, label: calendarCheckUntil, value: <calendarCheckUntilNone, or the day as DateFormat.yMMMd>, menuWidth: FormMetrics.menuWidth)` inside `CheckSizedRow`. The glyph →\| mirrors Counts from's \|→ (A).<br>**Items:** No end (`none`; `enabled: false` for a one-time check) · A date… (`calendarCheckStartDate`) · A duration… (`calendarCheckUntilDuration`). No divider.<br>**Tick:** `none` without `endDay`, `date` with one, even when a duration filled it (Q).<br>**Candidates:** "No end" and the locale's widest `yMMMd`, measured over the twelve months (en "May 28, 2026", de "28. Sept. 2026", ro "28 sept. 2026"). Never "A duration…": the row never shows it as its value. | `check-editor-until`; items `check-editor-until-<none\|date\|duration>` |
| **Read-back** | `FormCaptionSlot(candidates: […], child: Semantics(liveRegion: true, identifier: check-editor-read-back, child: FormCaption(text, error: <held>, padding: groupCaptionPadding, maxLines: CheckMetrics.periodReadBackMaxLines)))`. The sentences are §11.3.7 item 4's, joined by one space into one paragraph. Details follow this table. | `check-editor-read-back` |

**The read-back's states** (en):
- A calendar repeat: "Each week is kept or missed on its own."
- The same with an end: that sentence, then " The last one ends on Mar 14, 2027."
- A custom length: "This period: {range}." ("The first period: {range}." before it begins), plus the last-ends sentence when there is an end.
- A one-time check: "90 days, judged as a whole." (`calendarCheckReadOnce`, grouped figures: "3,660").
- **Held** (G), in `error`: `calendarCheckEndBeforeStart` takes precedence over `calendarCheckOnceTooLong`. A days rule above the shape stays on its rule row, as shipped.

**Candidates** are everything the slot can say in this open, across every Repeats choice (F):
- `readEach` for the five select values;
- `readEach` + last-ends at the widest date;
- this-period and first-period at the widest cross-year range, each + last-ends;
- `readOnce(3660)`;
- the two held texts.

**Reserve, measured:** 2 / 3 / 4 lines = **44 / 77 / 152 dp** in en, de and ro alike. One height in every state.

**Menus:**
- Repeats, 6 rows + divider: 6 × 44 + 13 + 12 = **289 dp** at 1.0. The width stays at the 220 floor in en, de and ro at 1.0, and goes to 224 at en 2.0.
- At de 2.0 the menu widens to its 280 cap and "Eigener Rhythmus …" takes two lines (that row is 72 dp). At ro 2.0 "În fiecare săptămână" takes two lines (72). This is the menu item's own wrap rule.
- Until: 3 rows, 144 dp.

**Heights, measured.** The shipped Every row is given for comparison.

| Row | en | de | ro |
| --- | --- | --- | --- |
| shipped Every | 48 / 48 / 52 | 48 / 48 / 94 | 48 / 48 / 94 |
| Repeats (stacks when any phrase drops) | 48 / 66 / 94 | 48 / 66 / 94 | 54 / 92 / 134 |
| Counts from (unchanged) | 48 / 66 / 94 | 48 / 48 / 94 | 54 / 66 / 134 |
| Until | 48 / 48 / 94 | 48 / 48 / 94 | 48 / 48 / 94 |
| Read-back slot | 44 / 77 / 152 | 44 / 77 / 152 | 44 / 77 / 152 |

- A value shorter than its slot sits centred in it (`centerStart`). This adds air, never height: for example ro 2.0 "O singură dată" is a 94 dp row inside the 134 slot.
- **Whole new-check form at en 1.0 (sum):** 647.6 (`sheets.md` §2.4) + 48 + 44 = **≈ 740 dp**, against the 717.6 box. The Reminder row now ends about 22 dp under the fold, so the form scrolls at 1.0. Save is in the header, so nothing is lost.

**Behaviour:**
- Every picker `_blur()`s first, as shipped.
- After a choice, only the value, the tick and the read-back's text change. No row and no slot changes height.
- The editor already carries `FormSheetSemanticsRefresh`, which covers the new length sheet.

**Semantics:**
- Each row is one button node: label, then value ("Repeats, Every 2 weeks"). A disabled item is announced disabled.
- The read-back is a live region and speaks each new sentence once.
- Save holds as §11.3.7 says. The read-back says why, and since the look's review it is Save's semantics hint too (§12): a screen reader that reaches a dimmed Save after the live region spoke would otherwise hear no reason. The length sheet's Done takes its held read-back the same way.

## 3. `CalendarCheckLengthSheet` (new, `lib/widgets/calendar_check_length_sheet.dart`)

```
✕  Repeats                                   Done
( Every               [−]  ___2___  [+] )   FormStepperRow, typeable
( 📅 Unit                         Weeks › )   FormMenuRow, sized
  This period: Dec 7 – 20, 2026.              FormCaptionSlot
```

| Element | Spec | Id |
| --- | --- | --- |
| Route | The notice sheet's sub-sheet route: `showModalBottomSheet(isScrollControlled: true, useSafeArea: true, showDragHandle: false, backgroundColor: pageGround, shape: top FormMetrics.sheetRadius)` → `ConstrainedBox(maxHeight: height × FormMetrics.sheetHeightFactor)` → `Column(min, stretch)`.<br>No `FormSheetSemanticsRefresh`, because it opens only a sized menu (P). It joins `sheet_bottom_clearance_test.dart`. | — |
| Header | `FormSheetHandle`, then `FormSheetHeader(leadingIcon: close_rounded, leadingTooltip: cancel, leadingIdentifier: check-length-close, title: <Every form calendarCheckRepeats; Lasts form calendarCheckDurationTitle>, stackTitleAtLargeText: true, trailingInset: FormMetrics.headerActionInset, scrolled: hairline, trailing: FormHeaderTextButton(eventDescriptionDone, identifier: check-length-done, onPressed: <null while held>))`.<br>The title stays on one line in en, de and ro at 2.0 (measured). | as named |
| Body | `SingleChildScrollView(controller: <CheckKeyboardReveal>.controller, padding: fromLTRB(groupInset, bodyTop, groupInset, bodyBottom + max(viewInsets.bottom, viewPadding.bottom)))` → `Column(stretch)`. | `check-length-body` |
| Number | `FormStepperRow(label: <calendarCheckLengthEvery \| calendarCheckLengthLasts>, widestLabel: <the same label with every space as U+00A0>, controller, focusNode, widestValue: CheckMetrics.lengthTemplate ('999'), maxDigits: CheckMetrics.lengthMaxDigits (3), decimals: 0, decrementTooltip: categoryGoalLess, incrementTooltip: categoryGoalMore, fieldIdentifier: check-length-field, decrementIdentifier: check-length-less, incrementIdentifier: check-length-more)`. Details follow this table. | as named |
| Unit | `FormMenuRow<TargetPeriod>(glyph: Icons.date_range_rounded, label: calendarCheckLengthUnit, value: reportDetailDays \| reportDetailWeeks \| reportDetailMonths \| calendarCheckYears, menuWidth: FormMetrics.menuWidth)` inside `CheckSizedRow(dividerIndent: dividerIndentGlyph)`, sized over the four words. | `check-length-unit`; items `check-length-unit-<day\|week\|month\|year>` |
| Read-back | `FormCaptionSlot` at `groupCaptionPadding`, with `Semantics(liveRegion: true, identifier: check-length-read-back)` around the child. Details follow this table. | `check-length-read-back` |

**The Number row:**
- It is typed, not tapped through (C).
- −/+ step `CheckMetrics.targetStep` (1). − is null at 1. + is null at the unit's ceiling (`everyMaxDays` 999 · `everyMaxWeeks` 99 · `everyMaxMonths` 99 · `everyMaxYears` 10).
- Typing past the ceiling is possible, up to three digits. Done is then held (D). Nothing rewrites the number.
- **Seeds:** Every form — what the check has, else `CheckMetrics.everySeed` (2) of the unit shown. Lasts form — `durationSeedMonths` (3) months, or what the two days make.
- **Never autofocused (E).**
- **The label is bound whole**, the notice sheet's "Days before" rule (`sheets.md` §5.1): at ro 2.0 "La fiecare" would break beside the stepper. Bound, the stepper drops under the label, end-aligned. Measured: 48 / 48 / 52 in en and de; ro 48 / 48 / **100** (stacked).

**The Unit row:**
- A unit change keeps the typed number and re-judges it against the new ceiling.
- Its glyph against the stepper's plain indent is the notice sheet's accepted ragged edge (O).

**The read-back:**
- **Every form:** `calendarCheckReadThisPeriod(range)`, or `ReadFirstPeriod(range)`, for the period the count and unit make from `startDay` (today when none).
- **Lasts form:** `calendarCheckReadUntilDay(date)`, the day the duration fills (EX).
- **Held, in `error`:**
  - empty or 0: `calendarCheckTargetEmpty`;
  - above the ceiling: new `calendarCheckLengthMax(count, unit)`;
  - Lasts form past `onceMaxDays` or `untilMaxYears`: `calendarCheckOnceTooLong`.
- **Candidates:** every sentence of the form at the widest range or date, plus every held text.
- **Reserve, measured (no-break dates not yet applied; they can add one line at 1.3):** Every form 1 / 2 / 2 lines (26 / 54 / 80 dp) in en, de and ro. Lasts form en 26 / 31 / 44, de and ro 26 / 31 / 80.

**One height in every state** (`maxHeight` clamp 717.6; measured, ro 2.0 is a sum with the stacked stepper):

| Form | en | de | ro |
| --- | --- | --- | --- |
| Every | 225 / 253 / 287 | 225 / 253 / 287 | 225 / 253 / ≈ 377 |
| Lasts | 225 / 230 / 251 | 225 / 230 / 287 | 225 / 230 / 329 |

Done held or live, any unit, and any number from 1 to 999 change no height.

**Keyboard** (300 dp at 360 × 780, field focused): the sheet grows by the clearance (525 to 669 dp, under the clamp). The read-back ends at **456 dp in every locale and scale**, 24 dp over the keyboard's top. The stepper sits at 333–381 (1.0), 305–353 (1.3) and 271–323 (en/de 2.0). The sheet still holds a `CheckKeyboardReveal` keyed on the read-back, with `keep:` the field (BY's pattern), for shorter screens.

**Returns:** Done returns `(count, unit)`. ✕, the barrier, back and a drag return null.

## 4. The Checks page

**Section labels.** Order: Every day · Every week · Every month · Every year · **Custom periods** (`calendarCheckCustomSection`) · **One-time** (`calendarCheckOnceSection`) · Paused · **Ended** (`calendarCheckEndedSection`). Each is the shipped `FormSectionLabel` with a level-2 heading node (`pages.md` §7.2) and is drawn only when it holds a check. "PERIOADE PERSONALIZATE" fits one line at ro 2.0 (rendered).

| Row | Spec |
| --- | --- |
| **Custom length, shorter than the timeframe** | The shipped `CalendarCheckListRow` with `chart: CalendarCheckStrip(marks, slots: slotsOf(shape, scale))`. **The shipped mark geometry holds for every count, unchanged** (computed at the 300 dp strip, 360; 412 is wider): 3 → 98.7 dp · 4 → 73.5 · 5 → 58.4 · 12 → 23.2 · 15 → 18.1 · 17 → 15.8. All are at or above `ringMinTileWidth` (8), so the heavy ring is used. No new constant. Under 28 days on the year scale: the twelve month shares (form 3), as shipped. Rows of one group share their form per scale, as `pages.md` §2.4 says. Caption: the shipped templates through `selectName` `other` ("Kept 9 of 12 periods · this period open"). Heights are the shipped forms 2 and 3 heights (`pages.md` §2.4's as-built table); measured 78 / 89.4 / 156 with a one-line name. |
| **Custom length, as long as the timeframe or longer** | Form 1 (the meter), as shipped. |
| **One-time** | Always form 1, the one period's meter, `fraction` as `pages.md` §2.4. Caption: the open form "12 of 60 · 48 more by Mar 10". The date follows FC; a weekday appears only inside one calendar week. Its template is the locale's longest short date. Measured 86 / 103.4 / 144 dp with a two-line name. |
| **Ended — a timeframe after its end** | Caption `calendarCheckEndedOn(yMMMd)` "Ended Mar 14, 2027". `fraction: 0`, a bare track. State glyph `Icons.stop_circle_outlined` in `onSurfaceVariant` (8.88 / 9.56). |
| **Ended — a timeframe that holds its periods** | Its shape's form and caption, as Paused keeps the form of its period. |
| **How Ended is dimmed** | By parts, like Paused (I; record AA, BN): `labelColor: onSurface` at `FormMetrics.switchedOffTextAlpha`; strip `dimmed: true`; meter fill at `CheckMetrics.quietMeterAlpha`; caption and glyph at full ink. Still a button. |
| **A one-time check that has ended** | It is under Ended and keeps its verdict on every later timeframe (FE): the past form "Kept · 60 of 60" / "Missed · 41 of 60", the kept or missed glyph instead of the stop glyph, and the meter at `quietMeterAlpha`, dimmed by the same parts. Measured ended row 66 / 103.4 / 144 (its name wraps at 1.3). |
| **Spoken** | An ended row: "{name}. Ended {long date}." A one-time ended row: "{name}. Ended. Kept: 60 of 60 times." Hint and id as shipped. |

The band's count line skips ended checks (FB). Nothing in it changes visually.

## 5. A check's page and the period sheet

| Element | Spec | Id |
| --- | --- | --- |
| **Until** in So far | Fourth `ReportDetailReadRow`, after Since: `glyph: Icons.keyboard_tab_rounded`, `label: calendarCheckUntil`, `value: labels.longDate(until)`. `until` is §11.3.3's, the last day of the last period. `captionLines` from `longDateTemplates`, the Since row's measure. Only for a check with an end. Measured 62 / 67.4 / 94 dp (en, de, ro). | `check-detail-until` |
| **Ended**, in place of Now | BZ's twin, the Counts from row's shape: `FormRowGroup[ReportDetailReadRow(glyph: Icons.stop_circle_outlined, label: calendarCheckStateEnded, value: labels.longDate(until))]` (J). Same templates, 62 / 67.4 / 94. The streak reads back from the last period. Pause on ⋮ is disabled in place. | `check-detail-ended` |
| **One-time — Now** | The heading reads `calendarCheckStartThisPeriod(other)` "Now", with the state word trailing in capitals ("NOW · OPEN"; once ended, "NOW · KEPT"). This is `CheckDetailHeading` as shipped (K). Then the shipped rule rows. Before the first day, the shipped Counts from row replaces Now. | as shipped |
| **One-time — Timeframe** | `FormSectionLabel(calendarCheckTimeframe)` as a level-2 heading, then `FormRowGroup` with four rows:<br>- From: `ReportDetailReadRow(Icons.start_rounded, calendarCheckFrom, longDate(startDay))`<br>- Until: `ReportDetailReadRow(Icons.keyboard_tab_rounded, calendarCheckUntil, longDate(endDay))`<br>- Length: `ReportDetailReadRow(Icons.date_range_rounded, calendarCheckLength, upcomingPeriodDays(n))` "90 days" (M)<br>- What counted: `FormPickerRow(glyph: Icons.checklist_rounded, label: calendarCheckWhatCounted, value: null, onTap: <the period sheet>)`, with a chevron and the hint `reportDetailHint`.<br>Read rows 62 / 67.4 / 94; What counted 48 / 48 / 52 (measured). No So far, no year. | `check-detail-from`, `check-detail-until` (never both Untils on one page), `check-detail-length`, `check-detail-what-counted` |
| **Year strip, custom shape** | `CalendarCheckStrip(slots: slotsOf(shape, year), axis: null)`, one mark per period, oldest first, at most 54 slots. At 54: 3.6 dp tiles, which is the shipped thin-ring-plus-tick path (53 weeks is 3.7). The strip row is 78 / 89.4 / 116 (rendered).<br>Under a week: the daily form (month shares, rows under month labels).<br>A year or longer: no nav; the rows are the periods. | `check-detail-strip` |
| **Period rows, a range** | Label `CheckLabels.range` (FC), bound so it breaks only after the dash (H). `labelLines` from the widest cross-year range of the shape.<br>Measured "28. Dez. 2026 – 10. Jan. 2027": 1 line at de 1.0 (66), 2 at de 1.3 (103.4) and 2.0 (144); en and ro 1 / 1 / 2 (66 / 77.4 / 144).<br>Unbound, de 2.0 broke "10. / Jan." (rendered).<br>Section label: new `calendarCheckPeriodsSection` (L). | as shipped |
| **Period sheet, one-time** | No action row (FE). The body starts at `bodyTop` with the rule groups. The header title is FC's range. | as shipped |

**`CheckLabels.range` binding rule (H).** Inside each date every space is U+00A0. The space before "–" is U+00A0, and the space after it is plain. The same formatter feeds the read-backs, the period rows, the sheet's title and "more by".

## 6. New constants (`CheckMetrics`)

| Name | Value | Used by |
| --- | --- | --- |
| `lengthTemplate` | `'999'` | the length sheet's `widestValue` |
| `lengthMaxDigits` | 3 | its field's `maxDigits` |
| `periodReadBackMaxLines` | 4 | the editor read-back's clamp, a guard: the candidates size the slot, and none needs more than 4 lines in any cell |

These are reused, not new: `targetStep`, `everySeed`, `durationSeedMonths`, the `everyMax*` set, `onceMaxDays`, `untilMaxYears`, `quietMeterAlpha`, `ringMinTileWidth`; `AppTheme.menuDividerHeight`; `FormMetrics.menuWidth`, `groupCaptionPadding`, `dividerIndentGlyph`, `switchedOffTextAlpha`, `sheetHeightFactor`, `headerActionInset`, `bodyTop`, `bodyBottom`; `RowMetrics.groupGap`, `groupInset`. There is no literal and nothing from `AppSpacing`.

## 7. New semantics ids (kebab-case, none renamed)

- **Editor:** `checkEditorUntil` `check-editor-until` · `checkEditorUntilItem(none|date|duration)` · `checkEditorPeriodItem(custom|once)` (existing function) · `checkEditorReadBack` `check-editor-read-back`.
- **Length sheet:** `check-length-close` · `check-length-done` · `check-length-body` · `check-length-field` · `check-length-less` · `check-length-more` · `check-length-unit` · `checkLengthUnitItem(day|week|month|year)` → `check-length-unit-<name>` · `check-length-read-back`.
- **A check's page:** `check-detail-until` · `check-detail-ended` · `check-detail-from` · `check-detail-length` · `check-detail-what-counted`.

## 8. Lettered defaults (each reversible)

| # | Default taken | Not taken |
| --- | --- | --- |
| A | Until's glyph is `keyboard_tab_rounded` (→\|), the mirror of Counts from's `start_rounded` (\|→). | `event_busy` (reads as cancelled); `sports_score` (a goal flag). |
| B | Repeats' divider comes through a new `FormMenuItem.dividerBefore` parameter. | A hand-built `showMenu` in the editor, which forks `showFormMenu` and its flip estimate. |
| C | A typed number (the rule target's typeable `FormStepperRow`). | The notice sheet's untyped stepper: 998 taps to reach 999. |
| D | A number over the unit's ceiling stays as typed; Done is held with "At most 99 weeks". | Clamping on a unit change, which rewrites the number under the finger. |
| E | The field is not autofocused; −/+ cover the common 2–4. | Autofocus: the keyboard on every open, for a seed that is usually right. |
| F | The editor read-back reserves for every Repeats choice (44 / 77 / 152 dp). | Reserving per state: Notifications would move when Repeats changes. |
| G | A held reason shows in the read-back, in `error`. | A snackbar on Save, or a caption under Until (helper text). |
| H | Ranges break only after "–"; the dates are bound. | Free wrap ("10. / Jan." at de 2.0). |
| I | Ended is dimmed by parts like Paused, with a `stop_circle_outlined` glyph. A one-time check that ended keeps its verdict glyph. | Full ink (reads as live); `Opacity` (a caption under AA). |
| J | The page's Ended row is label "Ended" with a long-date value (BZ's twin). | One string "Ended {date}" as a label-only row. |
| K | A one-time check's Now heading is "Now", with the state word. | The FC range as the heading (two to three lines at 2.0, repeating From/Until). |
| L | A custom shape's period list is headed by a new word, "Periods". | "Custom periods" (the Checks page's group word). |
| M | Length always reads in days ("90 days"). | "3 months" (inexact; months vary). |
| N | Repeats stacks from en/de 1.3 (66 dp, FD's whole phrases). | Short values (FD rejected them). |
| O | The Unit row keeps a glyph beside the stepper's plain indent (the notice sheet's accepted edge). | No glyph, which would need a `FormMenuRow` change. |
| P | The length sheet has no `FormSheetSemanticsRefresh`. | Wrapping it: it opens only a sized menu. |
| Q | Until ticks "A date…" whenever an end exists. | Ticking "A duration…" (no duration is stored, EX). |

## 9. Words challenged and missing

- **ro `calendarCheckRepeatEvery`.** "La fiecare 99 de săptămâni" measures 187.1 dp at 1.0 and 367.7 at 2.0. Proposed: "La {count} {unit}" ("La 2 săptămâni", "La 99 de săptămâni" = 135.7 dp). Measured gain: the Repeats slot at ro 1.3 goes from 92 to 66. At 1.0 (54) and 2.0 (134) it is unchanged, because "În fiecare săptămână" stacks anyway. en and de are unchanged. The default keeps the draft; the owner chooses.
- **Missing — `calendarCheckLengthMax(count, unit)`:** At most 99 weeks · Höchstens 99 Wochen · Cel mult 99 de săptămâni (plural select per unit).
- **Missing — `calendarCheckPeriodsSection`:** Periods · Zeiträume · Perioade.
- **Fits as drafted** (rendered at 2.0, 360): "Eigener Rhythmus …" wraps to two lines in the menu at de 2.0 (allowed by the menu item's rule). Every section label fits one line. "Beendet am 14. März 2027" fits.

## 10. What I could not render or measure

- The built editor with the new group. The 740 dp sum and the scroll at 1.0 need a measurement after the build.
- The length sheet's read-back with no-break dates, which can add one line at 1.3. The ro 2.0 Every-form sheet with the bound label (≈ 377 is a sum).
- The menu's colours in dark: the scratch render drew the popup off-theme, which is a harness artefact. Width and height are measured.
- 412 × 915, the device's non-linear 2.0 text scale, TalkBack's live-region reading, and the real keyboard. These need `qa screenshot` after the build: the editor at ro 2.0 in dark, the length sheet with the keyboard, and the Checks page with an Ended group.
- The period sheet's header with a range title at de 2.0. It was not rendered; check that it wraps rather than clips.

## 11. What the design-reviewer re-renders after the build

The editor and the length sheet in en, de and ro at 1.0 / 1.3 / 2.0, light and dark, at 360, in these states:
- editor: Every week · Every 2 weeks with an end · Doesn't repeat · held "end before start";
- length sheet: both forms, empty / 999 / over the ceiling, with the keyboard.

The Checks page with Custom (3, 15 and 17 slots), One-time, Paused and Ended groups. The detail page of an ended check, of a custom 2-week check (54-slot strip, range rows at de 2.0), and of a one-time check before, during and after its timeframe.

**Measure against:** §2's table, §3's heights, the 456 dp read-back bottom under the keyboard, the 289 dp menu, and the tile widths in §4.

## 12. The lead's rulings (2026-12-11; not the designer's text)

The owner's standing decision D (2026-12-06) has the build go straight from this spec. Defaults A–Q stand, with these rulings:

- **K, amended for a one-time check that has ended.** While it runs, the heading is "Now" with the state word, as K says. Once it has ended, the heading is `calendarCheckStateEnded` with the verdict's word ("ENDED · KEPT", "ENDED · MISSED") over its rule rows with their last figures; it draws no separate Ended row (§5's "Ended, in place of Now" is for a repeating check), since Timeframe's Until row carries the day. "Now · Kept" would call a closed timeframe current.
- **A custom repeating shape's Now heading** is a new word, `calendarCheckThisPeriod` — This period · Dieser Zeitraum · Perioada aceasta — where the four units say Today, This week, This month and Whole year.
- **§9's Romanian wording** keeps the draft, "La fiecare {count} …", beside the shipped headings' "În fiecare …"; the shorter "La {count} …" is listed for the owner in the record's §10.
- **§9's two missing keys** (`calendarCheckLengthMax`, `calendarCheckPeriodsSection`) are added with the words slice.

**After the look's review (2026-12-11; the record's §11.6 has every finding and its answer):**

- **§5's strip of a custom shape, from a week up to a year, wears the weekly strip's month axis** (the record's FR): a month's name at the first slot whose period has its middle day in it. The row is the weekly row's height at every scale, not B's 78 dp.
- **§4's strips have exactly the slots their fullest timeframe lists** (FQ): 3 for a 3-day check's week, as §4 draws it, not the 4 first built.
- **§5's Until row is the day chosen**, the editor's value; "Ended" names the day the last period ended (FN).
- **Rows of the Custom periods group draw each by its own length** (FS); `pages.md` §2.4's one form per group and scale holds for the four unit groups.
- **§3's read-back slot is sized for the form that is open**: 26 / 54 / 80 belongs to the Every form and 26 / 31 / 44 to the Lasts form, never the taller of the two for both.
- **§2's table describes a new check**: when editing, Counts from reserves "When it was made" as well, and stands taller at 2.0.
- **A held read-back ends in a full stop** like the sentences it replaces, and is the hint of the Save or Done it holds.
- **The Repeats phrase binds from its figure on** ("La fiecare [2 săptămâni]"), never the word before it.

**After the review of `09d532cd` (2026-12-12; the record's §11.6 has every finding and its answer):**

- **§3's Every form reserves 26 / 54 / 116**, not the 80 the line above gives for 2.0: its third line there is a range across a year's edge dated at both ends, whose dates do not break.
- **§3's Lasts form holds a duration at the Until bound for a one-time check too, and says the bound's day** (FW): "No later than Dec 11, 2036." — German "Spätestens 11. Dez. 2036.", Romanian "Cel târziu 11 dec. 2036.", each without its preposition, so the form keeps 26 / 31 / 44 in the three languages. "At most 10 years." stays for a one-time timeframe longer than that.
- **§3's Every read-back names a period after today only where the day is the check's first**: a date start, or one "when it was made". For a first-event start the day is only what periods are counted from, and the sheet names the period holding today, as the form does after Done.
- **§5's year strip keeps its axis line in a year that names no month** (FX), so a row's height is the same in every year.
