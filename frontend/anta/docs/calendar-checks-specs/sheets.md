# Calendar checks — the editor and its sheets, the designer's spec (2026-12-06)

The look of `docs/calendar-checks-roadmap.md` §4.10: `CalendarCheckEditorSheet` and its three sub-sheets (`CalendarCheckRuleSheet`, `CalendarCheckNumberSheet`, `CalendarCheckNoticeSheet`). The structure and what each control does are the record's; this file decides the primitives, tokens, metrics, states, words and semantics. The owner's D: the implementer builds from this file and the `design-reviewer` measures the build against it. Every number is a named constant; the lettered defaults (§10) are the designer's and reversible. The words and glyphs match `pages.md` (§2.5, §5, §9).

Renders (real Roboto, a scratch test since deleted; composed from the real primitives in the real sub-sheet and form-sheet routes with placeholder data, at 360 × 780 and 412 × 915, light and dark, 1.0 / 1.3 / 2.0, en and de, the keyboard faked at 300 dp / 336 dp): the session scratchpad's `designer-sheets\` — `editor_new_light_1.0`, `editor_edit_light_1.0`, `editor_edit_de_light_2.0`, `rule_light_1.0_s0`, `rule_light_1.0_s3` (a refused target), `rule_light_1.0_keyboard`, `rule_de_light_2.0_s0`, `number_light_1.0_keyboard_pattern`, `number_dark_1.0_s3` (a pattern problem), `notice_dark_1.0_s2` (no "at least" rule), and `measurements.txt`. What the renders could not show is listed in §9.4.

**Amended since.** This file is the spec as the designer wrote it. The record's later decisions (`docs/calendar-checks-roadmap.md` §3, from AE on) win wherever the two differ, and the record's §7.1 says what was built. The places a review found stale here: §2.2 — the name's hint takes one line (CD), and the period's ceiling clamps the reminder in what Save returns, never in the form (CH); §2.3 — a problem's words are written in `error` (CE), and the row is spoken through `CheckLabels.sentenceWithPeriodSpoken`; §3.5, §4.3 and §9.3 — both sheets reveal the focused field themselves (BY, `CheckKeyboardReveal`), the filter and the number sheet's fields included, and the field being typed in stays in view (CK); §9.2 — "Counts from" stacks at English 1.3; §5 and §10's Q — with ten checks notifying, an eleventh cannot be switched on: its two switches are disabled and the read-back says why, and "this one waits" is said only for a check that already notifies behind ten others (DX), so the sheet takes two facts where §5 names `tenNotify` — held, decided by what the check came into the editor with, and waits; §5.2 — with the result on the last day and the reminder zero days before at one time of day, the second sentence says the reminder falls at the same time and only the result is sent (DY), and a reminder that cannot be sent for want of an "at least" rule has no sentence; §5.1 and §10's P — a month's 27 is the model's ceiling too (AH). The record's EC–EG amend §2.2 and §5: who counts among the ten, a paused check's read-back, the Result and Reminder rows in one form and one height, the reason on a held switch's own node, and a notice never set showing its seed.

## Contents

1. Precedents and what is kept
2. The editor
3. The rule sheet
4. The number sheet
5. The notice sheet
6. The words
7. Metrics
8. Semantics ids
9. Text scale, German, the keyboard
10. Lettered defaults
11. What the design-reviewer re-renders

## 1. Precedents and what is kept

| Precedent | What is kept |
| --- | --- |
| `DigestEditorSheet` (`digest_editor_sheet.dart` :762–873) | the editor's whole shape: the form-sheet route flags, `FormSheetSemanticsRefresh` around the `FractionallySizedBox(sheetHeightFactor)`, `FormSheetFrame` with `_leave` / `isClean` / `onDismiss`, `FormHeaderHairline`, ✕ · title · `FormHeaderTextButton` Save, the body's `Semantics(identifier)` + `SingleChildScrollView` padding with the clearance, the `FormTitleRow` with a `FormGlyph(drive_file_rename_outline_rounded)` leading and a derived hint, `FormMenuRow`s at `FormMetrics.menuWidth`, a destructive `FormActionRow` last while editing |
| `CategoryGoalSheet` (`category_goal_sheet.dart`) | the sub-sheet route and box (`ConstrainedBox(maxHeight: height × sheetHeightFactor)`, `Column(min)`), ✕ `cancel` · title · Done, `FormStepperRow` with `controller` / `focusNode` / `widestValue` / `widestLabel` for a typed target, the read-back in a `FormCaptionSlot` at `groupCaptionPadding`, the **sizer** — a `FormCaptionSlot` whose candidates are every variant of a block, so a choice never moves the rows below; a destructive action group last |
| `FormSwitchRow(subtitleTemplates:)` | a switch whose subtitle says why it is off, one height in both states, the subtitle at full ink while the row is disabled |
| `pages.md` §5 | the glyph and colour of "needs a category" (`link_off_rounded`, `error`), `reportLabelEnd` for a state glyph before the chevron, `EventAvatar` / `FormGlyph(category_rounded, onSurfaceVariant)` as a rule's leading, the words of §2.5 |

**Primitives.** No new primitive. Two existing ones gain parameters (decision T), each extending `test/widgets/form_rows_test.dart` in the same slice:

- `FormStepperRow(decimals: int = 0, enabled: bool = true)` — `decimals > 0` makes the field `TextInputType.numberWithOptions(decimal: true)` and its formatter accept digits, one `.` or `,` and at most `decimals` digits after it (still `maxDigits` before it); `enabled: false` draws the label, the value or field and both buttons at `FormMetrics.disabledOpacity`, makes the field `readOnly` and unfocusable, both buttons null, and puts `enabled: false` on the merged field node. Nothing else changes; a stepper without the two parameters draws exactly as today.
- `FormTitleRow(hintMaxLines: int?)` — clamps the hint (not the typed text) to that many lines with an ellipsis; null keeps today's free wrap. The hint is still the field's accessible name whole.

Every sizer below is a composition, not a primitive: `FormIndentedRow(dividerIndent: <the row's own indent>, child: FormCaptionSlot(alignment: AlignmentDirectional.centerStart, candidates: [<the row with each value it can show, onTap / onSelected null>], child: <the live row>))`. Name it once in the checks' widgets (`CheckSizedRow`, in `lib/widgets/calendar_check_sheet_parts.dart`), never in `form_rows.dart`.

## 2. The editor — `CalendarCheckEditorSheet`

`lib/widgets/calendar_check_editor_sheet.dart`. `static Future<CalendarCheckEditorResult?> show(context, {CalendarCheck? initial, …})` — a sealed result like the digest's: `CalendarCheckEditorSaved(check)` / `CalendarCheckEditorDeleted(id)`; null changes nothing.

### 2.1 Route and chrome

| Element | Spec |
| --- | --- |
| Route | `showModalBottomSheet(isScrollControlled: true, showDragHandle: false, enableDrag: false, backgroundColor: Colors.transparent, elevation: 0)` → `FormSheetSemanticsRefresh` → `FractionallySizedBox(heightFactor: FormMetrics.sheetHeightFactor)` → `FormSheetFrame(onLeave: _leave, isClean: () => !_isDirty && !_saving, onDismiss: pop)`. The refresh is needed: the editor opens the rule, notice, date and dialog routes over itself. |
| Handle, header | `FormSheetHandle`, `FormSheetHeader(leadingIcon: close_rounded, leadingTooltip: cancel, leadingIdentifier: check-editor-close, onLeading: _leave, title: new calendarCheckNew "New check" / edit calendarCheckEdit "Edit check", scrolled: hairline, trailingInset: headerActionInset, stackTitleAtLargeText: true)`. Measured: "Check bearbeiten" stacks under ✕ · Speichern at de 2.0 (header 107 dp), one row elsewhere. |
| Save | `FormHeaderTextButton(label: save, identifier: check-editor-save)`; `onPressed` null (38 %) while **no rule** exists, **any rule has a problem** (§2.3) or a save runs; enabled on a clean edit too (an unchanged save writes nothing, record §4.2). After a save with a notice on, `AlertPermissionCheck.afterSave`. |
| Leave | ✕, back, the barrier and a fling reach `_leave()`: `AppDialogs.confirmDiscard` only when dirty — the fingerprint of the name, every rule, the match, the period, the start, the start day and both notices. |
| Body | `Semantics(identifier: check-editor-body)` → `SingleChildScrollView(padding: fromLTRB(groupInset, bodyTop, groupInset, bodyBottom + max(viewInsets.bottom, viewPadding.bottom)))` → `Column(stretch)`. Every picker, menu and sub-sheet `_blur()`s first. |

### 2.2 Rows, top to bottom

```
✕  New check                                   Save      (38 % until a rule)
( ✎  Cardio · at least 5 times a week +1 rule  )         FormTitleRow, hint ≤ 2 lines
RULES                                          2 OF 4
( (avatar) Cardio, Running +2              › )           FormMeterRow per rule
(          at least 5 times · containing "legs" )
( + Add rule                                  )          FormActionRow
( ⇄ Kept when                    All rules  › )          FormMenuRow, sized
PERIOD
( ↻ Every                             Week  › )          FormMenuRow, sized
( ↦ Counts from               The first event › )        FormMenuRow, sized
NOTIFICATIONS                                            (from S5)
( ☑ Result                  Sunday · 20:00  › )          FormPickerRow
( 🔔 Reminder               Friday · 18:00  › )          FormPickerRow
( 🗑 Delete check                              )          editing only
```

| Row | Primitive and values | Id |
| --- | --- | --- |
| Name | `FormTitleRow(leading: FormGlyph(Icons.drive_file_rename_outline_rounded), controller, hint: <derived name, or calendarCheckNameHint "Name" with no rule>, hintMaxLines: CheckMetrics.nameHintMaxLines (2), maxLength: CheckMetrics.nameMaxLength (60), counterFrom: CheckMetrics.nameCounterFrom (50), counterLabel: eventTitleCount, textCapitalization: sentences, autofocus: false)` — never autofocused, new or edit (B). The derived name is `CheckLabels`' (record §4.13), recomputed when a rule or the period changes. | `check-editor-name` |
| Section | `FormSectionLabel(text: calendarCheckRules "Rules", trailing: reportOfTotal(<rules>, CheckMetrics.maxRules))` → "2 OF 4"; "0 OF 4" with none. A sheet's labels stay plain (no heading level, `pages.md` §7.2). | — |
| A rule | §2.3. | `check-editor-rule-<n>` (n 0–3) |
| Add rule | `FormActionRow(glyph: Icons.add_rounded, label: calendarCheckAddRule "Add rule")`; `onTap: null` (38 %, announced disabled) at `CheckMetrics.maxRules`. Opens the rule sheet for a new rule; Done appends it. | `check-editor-add-rule` |
| Kept when | `FormMenuRow<CheckMatch>(glyph: Icons.rule_rounded, label: calendarCheckKeptWhen "Kept when", value/items: calendarCheckMatchAll "All rules" · calendarCheckMatchAny "Any rule")`, sized over both values; `onSelected: null` (38 %) with fewer than two rules. Kept in the Rules group, last (Z). | `check-editor-match`, items `check-editor-match-all` / `-any` |
| Section | `FormSectionLabel(text: overviewPeriod)`. | — |
| Every | `FormMenuRow<TargetPeriod>(glyph: Icons.repeat_rounded, label: digestEvery, value/items: categoryGoalPeriodDay/Week/Month/Year)`, sized. A change re-judges every rule (§2.3 — a days target can become refused) and clamps the reminder's offset to the new period's maximum (§5). | `check-editor-period`, items `check-editor-period-<day\|week\|month\|year>` |
| Counts from | `FormMenuRow<CheckStart>(glyph: Icons.start_rounded, label: calendarCheckCountsFrom "Counts from", items: calendarCheckStartFirstEvent "The first event" · the `created` item · calendarCheckStartDate "A date…")`. The `created` item and its value read, for a **new** check, the period's own word — `calendarCheckStartThisPeriod(period)` "Today" / "This week" / "This month" / "This year", following the Every row — and for a **stored** check `calendarCheckStartCreated` "When it was made" (S, as the record's AG amends it). Value: the item's words, or for `date` the day as `DateFormat.yMMMd` ("Mar 3, 2026", de "3. März 2026"). The sizer's candidates hold the four period words too. Picking "A date…" opens `CalendarDatePickerSheet.pickSingle(initialDate: startDay ?? today, firstDate: <today − CheckMetrics.historyYears years>, lastDate: <today + CheckMetrics.historyYears years>)` at once; a cancel keeps the previous start. Sized over the three item words and the template date `DateFormat.yMMMd(Sep 30, <this year>)` (the locale's longest). | `check-editor-start`, items `check-editor-start-<firstEvent\|created\|date>` |
| Section | `FormSectionLabel(text: alertsNotifications)` — from S5; before S5 the group and its label are absent. | — |
| Result | `FormPickerRow(glyph: Icons.fact_check_outlined, label: calendarCheckResult "Result", value: §5.4's value text)` → the notice sheet. | `check-editor-result` |
| Reminder | `FormPickerRow(glyph: Icons.notifications_outlined, label: calendarCheckReminder "Reminder", value: §5.4)` → the same notice sheet. | `check-editor-reminder` |
| Delete | Editing only: `SizedBox(groupGap)` + `FormRowGroup(trailingGap: false)[FormActionRow(glyph: Icons.delete_outline_rounded, label: calendarCheckDelete "Delete check", destructive: true)]` → `AppDialogs.confirm(isDestructive: true)` — the page ⋮'s dialog, its words shared (C). A check made by a newer version never opens the editor (record §4.2). | `check-editor-delete` |

Groups follow one another at the shells' `RowMetrics.groupGap`; the last group carries `trailingGap: false`.

### 2.3 A rule's row

One `FormMeterRow` per rule — the pages' rule-row family (`pages.md` §3.2) without a meter — so a rule wears the same leading, label weight and state glyph everywhere.

| Part | Spec |
| --- | --- |
| `leading` / `compactLeading` | `EventAvatar(<first live category's icon and colour>)` / `FormGlyph(<same>)`; "Every category" or no live category: `FormGlyph(Icons.category_rounded, color: onSurfaceVariant)` in both. |
| `label` | the categories: one name, "Cardio, Running", "Cardio, Running +2" (`CheckLabels`, record §4.13), "Every category"; all gone: `calendarCheckNeedsCategory` "Needs a category" (`pages.md` §2.5). 15 / 500 `onSurface`, the primitive's two lines then an ellipsis. |
| `caption` | the rest of the rule's sentence: "at least 5 times · containing "legs"", "minutes, total · at least 150", "at most 1 missed"; a problem replaces it: a refused target (§3.4's words), "This pattern cannot be read" (record §4.5), "Needs a category" repeated is never shown — an all-gone rule's caption keeps the measure part. `captionLines` = the most lines any of {this rule's caption, its problem texts} takes at the row's text width, at most `CheckMetrics.ruleCaptionMaxLines` (2); measured once per (width, scale, locale, rule), never per keystroke. |
| `labelTrailing` | `reportLabelEnd(state: <problem glyph or null>, opens: true)` — needs a category: `FormTrailingGlyph(Icons.link_off_rounded, color: error)` (6.21 : 1 light, 9.54 dark); a refused target or an unreadable pattern: `FormTrailingGlyph(Icons.warning_amber_rounded, color: error)`; healthy: the chevron alone. |
| `onTap` | `_blur()`, then the rule sheet on that rule (`editing: true`, `canRemove: rules > 1`); Done replaces, Remove deletes, null keeps. |
| Semantics | the primitive's one button node: `semanticsLabel` "{sentence with the period}" + ". " + the problem when there is one; `identifier: check-editor-rule-<n>`. |

A rule **has a problem** — and Save is held — when: all its categories are gone (Z of the record); its target is refused (§3.4); its measure is the text number and the number is missing or its stored pattern has a problem. The rule sheet's Done already refuses the first three for a rule it returns, so in the editor a problem arrives only from outside the sheet: a category deleted elsewhere, a synced or restored row, or the **Every** row (a days target above the new period's length).

Heights (360, measured ±1): a one-line rule 62 / 67.4 / 130 dp at 1.0 / 1.3 / 2.0; a two-line categories label adds a label line (20 dp at 1.0); de 2.0 134–170.

### 2.4 A new check

Opens with **no rule** (A): the Rules group holds "Add rule" and "Kept when" (disabled), the label reads "0 OF 4", the name's hint "Name", Save disabled. The period defaults to Week, the start to The first event, both notices off. Measured at 360 × 780, 1.0: the whole form is 647.6 dp — it fits the 0.92 box without scrolling (`editor_new_light_1.0`).

## 3. The rule sheet — `CalendarCheckRuleSheet`

`lib/widgets/calendar_check_rule_sheet.dart`. `static Future<CheckRuleResult?> show(context, {required CheckRule? initial, required TargetPeriod period, required bool canRemove, …})` → `CheckRuleSaved(rule)` / `CheckRuleRemoved()`; null on ✕, the barrier, back, a drag.

### 3.1 Route and chrome

The sub-sheet shape of `CategoryGoalSheet.show`, wrapped in `FormSheetSemanticsRefresh` (it opens the category picker and the number sheet over itself). `FormSheetHeader(close_rounded, cancel, check-rule-close, title: calendarCheckRuleNew "New rule" / calendarCheckRuleEdit "Edit rule", trailingInset: headerActionInset, stackTitleAtLargeText: true, trailing: FormHeaderTextButton(eventDescriptionDone, identifier: check-rule-done, onPressed: <null while the read-back is a problem>))`. Measured: without the stack, "Regel bear…" at de 2.0. The body is the goal sheet's `SingleChildScrollView` with its own `ScrollController` (§3.5).

### 3.2 Rows

```
WHAT IS COUNTED
( ▲● Categories          Cardio, Running +2 › )   FormPickerRow, sized
( ⛉  Only containing…                        )   FormEntryRow
( Σ  Count                           Times  › )   FormMenuRow, sized
( #  Number                        Not set  › )   FormPickerRow, sized, 38 % unless text number
TARGET
( [At least] [At most]                       )   FormChipRow(indented: false)
( Times                    [−]  __5__  [+]   )   FormStepperRow, typeable
  Cardio, Running +2 · at least 5 times a week · containing "legs"   FormCaptionSlot
( 🗑 Remove rule                              )   editing only
```

| Row | Spec | Id |
| --- | --- | --- |
| Section | `FormSectionLabel(calendarCheckRuleCountedSection "What is counted")` | — |
| Categories | `FormPickerRow(glyph: Icons.category_rounded, label: calendarCategories, value: <phrase>)` in a sizer over {the value, `calendarCheckEveryCategory` "Every category", the template "<the two longest live category names> +88"}. Value: none chosen "Every category"; live names as `CheckLabels` writes them; some ids gone: the live phrase then " · " + `calendarCheckCategoriesGone(n)` ("Cardio · 1 deleted"); all gone: `calendarCheckCategoriesGone(n)` alone (R). Opens `CategoryPickerSheet.pickMulti(selected: <live ids>, caption: calendarCheckCategoriesPickerCaption "None ticked counts every category", identifier: check-rule-categories-picker)`; the answer replaces the set (empty = every category), which drops the gone ids. | `check-rule-categories` |
| Only containing | `FormEntryRow(glyph: Icons.filter_alt_outlined, controller, hint: calendarCheckContainsHint "Only containing…", maxLength: CheckMetrics.containsMaxLength (60), textInputAction: done)`. | `check-rule-contains` |
| Count | `FormMenuRow<CheckMeasure>(glyph: Icons.functions_rounded, label: calendarCheckCount "Count", menuWidth: FormMetrics.menuWidth)` in a sizer over the seven values. The **value** is the short word, the **menu item** may say more (G): times `datePickerRepeatTimes` (Times · Wie oft · De câte ori) · days `eventAlertUnitDays` · hours `eventAlertUnitHours` · minutes `eventAlertUnitMinutes` · missed — value `reportTileMissed`, item `calendarCheckMeasureMissedItem` "Missed sessions" · tasks `calendarCheckMeasureTasks` "Ticked tasks" · number — value `calendarCheckMeasureNumber` "Text number", item `calendarCheckMeasureNumberItem` "A number in the text". Picking the text number while the rule has no number opens the number sheet at once (H). | `check-rule-measure`, items `check-rule-measure-<name>` |
| Number | `FormPickerRow(glyph: Icons.numbers_rounded, label: calendarCheckNumber "Number", value: <the sentence's number part: "minutes, total", "minutes at least 30", in pattern mode the pattern name (N)> or calendarCheckNumberNotSet "Not set", enabled: measure == number)` in a sizer over {the value, "Not set", "<the current label> at least 999,999.99"}. Disabled keeps its value dimmed (a draft the sheet holds while another measure is chosen; Done drops it). Opens §4. | `check-rule-number` |
| Section | `FormSectionLabel(calendarCheckTargetSection "Target")` | — |
| Comparison | `FormChipRow(indented: false, chips: [FormChip(categoryGoalTypeAtLeast, selected, identifier: check-rule-at-least), FormChip(categoryGoalTypeAtMost, …, check-rule-at-most)])` — one tap (F). | as named |
| Target | `FormStepperRow(label: <unit>, widestLabel: <every unit joined>, controller, focusNode, widestValue: CheckMetrics.targetTemplate ("999999.99"), maxDigits: CheckMetrics.targetMaxDigits (6), decimals: <2 for hours and the text number, else 0>, decrementTooltip: categoryGoalLess, incrementTooltip: categoryGoalMore, fieldIdentifier: check-rule-target, decrementIdentifier: check-rule-less, incrementIdentifier: check-rule-more)`. Units: times `datePickerRepeatTimes`, days `eventAlertUnitDays`, hours `eventAlertUnitHours`, minutes `eventAlertUnitMinutes`, missed `reportTileMissed`, tasks `reportTileTasks`, the text number `calendarCheckUnitValue` "Value" — or `datePickerRepeatTimes` under a "times" use. Steps: `CheckMetrics.targetStep` (1); minutes `targetStepMinutes` (5); hours `targetStepHours` (0.5). − null at 0; + null at `CheckMetrics.targetMax`, and for days at the period's longest length (1 / 7 / 31 / 366) — typing past it is possible and refused (§3.4). Seeds on a new rule and on the first visit to a measure: `targetSeed` (1), minutes `targetSeedMinutes` (30); each measure's typed text is kept while the sheet is open, as the goal sheet keeps the amount and the days apart. A whole measure shows a held decimal truncated. | as named |
| Read-back | §3.4. | `check-rule-read-back` |
| Remove | Editing only: `SizedBox(groupGap)` + `FormRowGroup(trailingGap: false)[FormActionRow(glyph: delete_outline_rounded, label: calendarCheckRuleRemove "Remove rule", destructive: true, onTap: canRemove ? pop(CheckRuleRemoved) : null)]` — 38 % and announced disabled on a check's only rule; absent for a new rule (the sheet's ✕ is its cancel). | `check-rule-remove` |

### 3.3 One height in every state

Measured (360 × 780, edit, seven states: times · hours 2.5 · a text number · days 10 refused · at least 0 · all categories gone · a number missing): **596.0 dp** in every state at en 1.0, 661.0 at 1.3, the 717.6 clamp at 2.0; de 602.0 / 687.0 / clamp; 412 × 915: 596.0. A new rule (no Remove group) is 66 dp shorter, per open. What holds it: the sizers on Categories, Count and Number; the stepper's `widestValue` and `widestLabel`; the read-back slot; Remove disabled, never hidden. Without the sizers the de 1.3 sheet changed height on a menu answer (the number sheet's Use row, 48 → 66 dp, first run).

*(As built since the record's BO, BP and BQ — `1e0b8fe7`: **580.0 dp** at en, de and ro 1.0 and on 412 × 915, 609.0 at en 1.3, 627.0 at de 1.3 (Count stacks, 66 dp), the 717.6 clamp at 2.0; a new rule is 66 dp shorter. What holds it now: the Count row's `valueTemplates` — one form in every state, stacked when any template drops (BO); Categories and Number as plain picker rows, as tall as the value an open brings (BP); the read-back's reserve of three lines (BQ); the stepper's `widestValue` and `widestLabel`; Remove disabled, never hidden. One height in every state of one open; an open that brings another number, or every category gone, changes only Categories, Number, the read-back's reserve and Remove. The suite pins the parts, not the sum. At 2.0 in German and Romanian a value that takes two lines under its label makes the slot 134 dp, and the other values sit centred in it — the record's §9.)*

### 3.4 The read-back

`FormCaptionSlot(candidates: [...], child: FormCaption(text, error: <a problem>, padding: groupCaptionPadding, maxLines: CheckMetrics.readBackMaxLines (3)))`, `Semantics(liveRegion: true, identifier: check-rule-read-back)` around the child only.

| State | Reads (en) | Style |
| --- | --- | --- |
| complete | the rule's sentence with the period, the filter last (W): "Cardio, Running +2 · at least 5 times a week · containing "legs"", "Running · minutes, total · at least 150 a week", "Cardio · at most 1 missed a month" | caption, `onSurfaceVariant` |
| target empty | `calendarCheckTargetEmpty` "Enter a number" | `error` |
| at least 0 | `calendarCheckAtLeastZero` "At least 0 is always kept — set more" | `error` |
| days above the period | `calendarCheckDaysTooMany` (select on the period) "A day is one day" / "A week has only 7 days" / "A month has at most 31 days" / "A year has at most 366 days" | `error` |
| all categories gone | `calendarCheckNeedsCategory` "Needs a category" | `error` |
| text number, none set | `calendarCheckNumberMissing` "Choose the number to read" | `error` |

Done is null exactly while the slot shows a problem. By the record's BB, after this spec: one more problem — the number's own, in its pattern's words (§4.2's, the ran-out line among them) — and an order when several hold, the rows' own: all categories gone · number none set · the number's problem · target empty · at least 0 · days above the period; and a text number counted as "times" takes a whole target (§3.2's two decimals are for its other uses). The filter is quoted clipped at `CheckMetrics.containsSentenceChars` (24) with "…" (V). Candidates: every measure × comparison at the widest target (`999,999.99` / `999,999` in the locale), with the categories template of §3.2 and a 24-character filter, plus every problem text. Measured slot: 62 dp (three lines) at en and de 1.0, 77 at 1.3, 116 at 2.0.

### 3.5 With the keyboard

The target is the one field a thumb types numbers into; the read-back is what says whether the number is accepted, so both stay above the keyboard. When the target field gains focus, and on every `viewInsets` change while it holds it, after the frame: `over = readBack.bottom − (screen height − viewInsets.bottom)`; when `over > 0`, `_scroll.animateTo(min(offset + over, maxScrollExtent), duration: Durations.short4, curve: Easing.standard)`. (`Scrollable.ensureVisible` cannot do this: the clearance is padding inside the viewport, so it reports the read-back as visible behind the keyboard — measured.) The same for the "Only containing" field is the framework's own caret reveal.

Measured at 360 × 780 with a 300 dp keyboard: without the reveal the read-back sat at 490–552 under a keyboard top at 480 (`rule_light_1.0_keyboard`, first run); with it the field is 382–406 and the read-back 418–480 at 1.0, 364–406 / 403–480 at 1.3, field 318–362 / read-back 364–480 at 2.0 (en and de). At 412 × 915 with 336 dp the read-back ends at 563 above a keyboard top at 579 with no scroll.

## 4. The number sheet — `CalendarCheckNumberSheet`

`lib/widgets/calendar_check_number_sheet.dart`. `static Future<CheckNumber?> show(context, {required CheckNumber? initial, required Set<String> categoryIds, required String contains, …})` — the preview reads the rule's categories and filter. Sub-sheet shape; no `FormSheetSemanticsRefresh` (it opens only menus and changes no height on their answer).

Header: `close_rounded` (`check-number-close`), title `calendarCheckNumberTitle` "Number in the text", `stackTitleAtLargeText: true`, Done (`check-number-done`) null while the label is empty in label mode or the pattern has a problem in pattern mode — and, by the record's BA, in pattern mode also while the preview of the pattern as typed has not landed or holds a text the pattern ran out on.

### 4.1 Rows — the preview first (J)

```
FOUND IN YOUR EVENTS                         12 FOUND
( Mon, Dec 1 · Morning run                      35 )   preview slot: 3 rows,
( Sat, Nov 29 · Intervals in the park wi…     42.5 )   or one caption
( Thu, Nov 27 · Easy run                        30 )
READ BY
( 🏷 minutes                                      )   FormEntryRow, label mode
( <> Pattern                                      )   FormEntryRow, 38 % in label mode
( ⚙ Custom pattern                         ⟷     )   FormSwitchRow
COUNT IT AS
( Σ Use                                 Total  › )   FormMenuRow, sized
( Threshold              [−]  __30__  [+]        )   FormStepperRow, enabled for "times" uses
```

| Row | Spec | Id |
| --- | --- | --- |
| Section | `FormSectionLabel(text: calendarCheckPreviewSection "Found in your events", trailing: calendarCheckPreviewCount(n) "12 found")` — the occurrences with a value in the lookback; no trailing while empty or a problem shows. | — |
| Preview | `Semantics(container: true, identifier: check-number-preview)` → `FormCaptionSlot(candidates: [<a group of CheckMetrics.previewRows template rows>, <every problem caption>, <the empty caption>], child: <now>)`, then `SizedBox(RowMetrics.groupGap)`. **Rows**: `FormRowGroup(trailingGap: false)` of up to `previewRows` (3) `FormPickerRow(label: "<DateFormat.MMMEd> · <title>", value: <the value in the locale, up to two decimals>, valueColor: onSurface, singleLine: true, showChevron: false, onTap: null)` — read rows, one line each, the title ellipsized, the value never (L). Fewer found: the rows found, the rest of the slot blank. **Nothing found**: `FormCaption(calendarCheckPreviewNothing "Nothing found in the last year", padding: groupCaptionPadding)`. **A problem** (label empty in label mode, or `CheckPattern.problemOf` non-null in pattern mode): `FormCaption(<§4.2's words>, error: true, padding: groupCaptionPadding)`. The caption sits at the slot's top. While a recompute runs, the last result stays (no spinner, no blank); recomputed `CheckMetrics.previewDebounce` (250 ms) after the last keystroke, a switch flip or a use change. | `check-number-preview` |
| Section | `FormSectionLabel(calendarCheckReadBySection "Read by")` | — |
| Label | `FormEntryRow(glyph: Icons.label_outline_rounded, controller, focusNode, hint: calendarCheckLabelHint "Label, like minutes", maxLength: CheckMetrics.labelMaxLength (40), enabled: !custom, textInputAction: done)`. | `check-number-label` |
| Pattern | `FormEntryRow(glyph: Icons.code_rounded, controller, focusNode, hint: calendarCheckPatternHint "Pattern", maxLength: CheckMetrics.patternMaxLength (200), enabled: custom, textInputAction: done)` — the label's Roboto, one line that scrolls sideways (K). | `check-number-pattern` |
| Custom pattern | `FormSwitchRow(glyph: Icons.tune_rounded, label: calendarCheckCustomPattern "Custom pattern", value: custom)` — last in its group, so the two fields sit next to the preview (J). Switching on with an empty pattern seeds it from the label (M, as the record's AF amends it): the label escaped, then `[\s:=-]*(\d+(?:[.,]\d+)?)` — three unbounded repeats, so the record's K accepts what the app itself wrote (a suite pins `CheckPattern.problemOf(seed) == null` for a label of every character class). Both fields keep their text across flips; the mode decides which one Done stores. | `check-number-custom` |
| Section | `FormSectionLabel(calendarCheckCountAsSection "Count it as")` | — |
| Use | `FormMenuRow<CheckNumberUse>(glyph: Icons.functions_rounded, label: calendarCheckUse "Use", menuWidth: FormMetrics.menuWidth)` in a sizer over the six values: `reportDetailTotal` · `reportDetailAverage` · `calendarCheckUseHighest` "Highest" · `calendarCheckUseLowest` "Lowest" · `calendarCheckUseTimesAtLeast` "Times at least" · `calendarCheckUseTimesAtMost` "Times at most". | `check-number-use`, items `check-number-use-<name>` |
| Threshold | `FormStepperRow(label: calendarCheckThreshold "Threshold", controller, focusNode, widestValue: CheckMetrics.targetTemplate, maxDigits: targetMaxDigits, decimals: 2, enabled: <a "times" use>, decrementTooltip: categoryGoalLess, incrementTooltip: categoryGoalMore, fieldIdentifier: check-number-threshold, decrementIdentifier: check-number-less, incrementIdentifier: check-number-more)`; step `targetStep`; seed `CheckMetrics.thresholdSeed` (30). Disabled keeps its value, dimmed. | as named |

### 4.2 The preview's states

| State | Words (en) |
| --- | --- |
| label empty (label mode) | `calendarCheckLabelEmpty` "Enter a label" |
| pattern `empty` | `calendarCheckPatternEmpty` "Enter a pattern" |
| `tooLong` | `calendarCheckPatternTooLong(max)` "The pattern is longer than 200 characters" |
| `invalid` | `calendarCheckPatternInvalid` "This pattern cannot be read" |
| `tooSlow` | `calendarCheckPatternTooSlow` "This pattern is too big — use smaller counts" (the record's AI: a pattern runs on the app's own matcher, so `tooSlow` is only a count or a compiled size over its cap) |
| ran out (the record's AW and BA, after this spec) | `calendarCheckPatternRanOut` "This pattern takes too long on your events" — a landed preview that holds a text the pattern ran out of its budget on; in the error style, in place of the rows, no count on the section label, and one more candidate of the slot |
| nothing found | `calendarCheckPreviewNothing` "Nothing found in the last year" (`AnalyticsMetrics.lookbackDays` is 366) |

Measured: the preview slot is 146 dp at 1.0 and 1.3 (three 48 dp rows + hairlines), 158 at 2.0 (52 dp single-line rows); the whole sheet **603.0 dp** in all six states at en and de 1.0, 627.0 (en) / 645.0 (de) at 1.3, the clamp at 2.0.

*(As built — measured on `ad1c9122`; English 1.0 read 605.0 on the first build `1ffd852f` too: **605.0 dp** at en and de 1.0 and on 412 × 915, 629.0 at en 1.3, 647.0 at de 1.3, the clamp at 2.0. The preview's label reads "In your events" and keeps room for the counts 1, 19, 99, 119, 999, 1019 and 9999 — the record's BH.)*

### 4.3 With the keyboard

At 360 × 780 with a 300 dp keyboard, typing the label: the preview is whole above the keyboard (160–306) and the field at 344–392; typing the pattern: preview 160–306 whole, field 393–441 (1.0; 1.3 alike, field bottom 461). At 2.0 the label field sits at 412–480 with the preview whole; the pattern field's caret is revealed by the framework on the device, which then scrolls the preview's section label off first (§9.4). At 412 × 915 / 336 dp everything shows with room to spare.

*(As built — `ad1c9122`: at 1.0 the label row sits at 344.4–392.4 and the pattern row at 393.4–441.4 with the preview whole (160.4–306.4); at 1.3 the pattern row at 407.4–461.4. At 2.0 the label row is at 471.4–539.4, under a keyboard top at 480 — not the 412–480 above. Until the sheet reveals its focused field itself (the record's BY), a field at 2.0 is under the keyboard in a widget test; what the device's own reveal does there is the device pass's to see.)*

## 5. The notice sheet — `CalendarCheckNoticeSheet` (S5)

`lib/widgets/calendar_check_notice_sheet.dart`. `static Future<(CheckNotice result, CheckNotice reminder)?> show(context, {required CheckNotice result, required CheckNotice reminder, required TargetPeriod period, required CalendarWeekStart weekStart, required bool canRemind (some rule is "at least"), required bool tenNotify (ten other readable, enabled checks before this one already notify)})`. Sub-sheet shape wrapped in `FormSheetSemanticsRefresh` (it opens the time pad). Header: `close_rounded` (`check-notice-close`), `alertsNotifications`, `stackTitleAtLargeText: true`, Done (`check-notice-done`) always enabled.

### 5.1 Rows

Two groups, each headed by its switch, no section labels (O).

| Row | Spec | Id |
| --- | --- | --- |
| Result | `FormSwitchRow(glyph: Icons.fact_check_outlined, label: calendarCheckResult, subtitle: calendarCheckResultSub "When the period ends", subtitleTemplates: [that])`. Switching on a notice never set seeds `minute` `CheckMetrics.resultSeedMinute` (20:00), offset 0. | `check-notice-result` |
| When | `FormMenuRow<int>(glyph: Icons.event_outlined, label: calendarCheckNoticeWhen "When", items: 0 calendarCheckNoticeLastDay "The last day" · 1 calendarCheckNoticeDayAfter "The day after")` sized over both; `onSelected: null` while Result is off. A daily check reads "The same day" (`calendarCheckNoticeSameDay`) for 0. | `check-notice-result-when`, items `check-notice-result-when-<0\|1>` |
| Time | `FormPickerRow(glyph: Icons.schedule_outlined, label: eventTime, value: EventTimeFormatter.formatMinute, enabled: result.on)` → `TimePadSheet.pick(initialMinute, title: calendarCheckResult)`. | `check-notice-result-time` |
| Reminder | `FormSwitchRow(glyph: Icons.notifications_outlined, label: calendarCheckReminder, subtitle: canRemind ? calendarCheckReminderSub "While something is still to do" : calendarCheckReminderNeedsAtLeast "Needs an "at least" rule", subtitleTemplates: [both], onChanged: canRemind ? … : null)`. Seeds: `reminderSeedMinute` (18:00), offset `reminderSeedOffset` (2) clamped. | `check-notice-reminder` |
| Days before | `FormStepperRow(label: calendarCheckReminderDaysBefore "Days before", value: '<offset>', widestValue: '<CheckMetrics.reminderMaxOffset>', enabled: reminder.on && canRemind, onDecrement: offset > 0 ? … : null, onIncrement: offset < max ? … : null, decrementTooltip: calendarCheckReminderLater "Later", incrementTooltip: calendarCheckReminderEarlier "Earlier")` — the tooltips name what the button does to the reminder (the stepper rule). max = min(the period's shortest length − 1, `reminderMaxOffset` 30): day 0, week 6, month 27, year 30 (P); a daily check shows 0 with both buttons null. Not typeable. | `check-notice-reminder-later` / `-earlier` |
| Time | as Result's, `enabled: reminder.on && canRemind`, title `calendarCheckReminder`. | `check-notice-reminder-time` |

Disabled rows dim in place; a disabled switch row keeps its subtitle at full ink (`notice_dark_1.0_s2`). The stepper row sits at the plain indent the primitive has, its hairline at 16 — the one ragged edge of the sheet, accepted.

### 5.2 The read-back

`FormCaptionSlot` at `groupCaptionPadding` after the second group, `Semantics(liveRegion: true, identifier: check-notice-read-back)` around the child. Candidates: every sentence below at the locale's longest weekday and 23:59, and the ten-notify line.

| State | Reads (en) |
| --- | --- |
| both | "The result arrives on Sunday at 20:00. A reminder on Friday at 18:00, only while something is still to do." |
| result only / reminder only | the one sentence |
| neither | `calendarCheckReadNothing` "Nothing is sent." |
| ten already notify, a switch on | `calendarCheckReadTen(max)` "Ten checks already notify — this one waits until one of them stops." (Q) |

Sentence parts (§6): the result — weekly `calendarCheckReadResultOn(day, time)` (the weekday of the fire day: the week's last day, or the next week's first), daily `…ResultDaily(time)` / `…ResultDailyNext(time)`, monthly and yearly `…ResultLastDay(time)` / `…ResultDayAfter(time)`; the reminder — weekly `calendarCheckReadReminderOn(day, time)`, daily `…ReminderDaily(time)`, monthly and yearly `…ReminderLastDay(time)` (offset 0) / `…ReminderBefore(count, time)`. Measured slot: 62 dp at 1.0, 100 at 1.3.

Measured: **518.0 dp** in all five states (both · neither · no "at least" rule · daily · ten notify) at en 1.0, 532.0 de 1.0, 593.0 at 1.3, the clamp at 2.0. With the first subtitles ("Kept or missed, when the period ends") both switch rows were 76 dp and "Days before the end" wrapped beside the stepper; the shorter words keep them at 62 / 48.

### 5.3 What a change in the editor does to the notices

The notices travel with the draft; the editor's Every row clamps the reminder offset to the new maximum and the editor's rules recompute `canRemind`. A stored reminder that is on while no rule is "at least" keeps its stored value and arms nothing (record §4.11); the editor's row says so (§5.4).

### 5.4 The editor rows' value texts

`{when} · {time}`, the separator ` · `, the time `EventTimeFormatter.formatMinute` (X):

| Notice | Off | Day | Week | Month, year |
| --- | --- | --- | --- | --- |
| Result | `calendarCheckNoticeOff` "Off" | "The same day · 20:00" / "The day after · 08:00" | the fire day's `DateFormat.EEEE`: "Sunday · 20:00", "Monday · 08:00" | "The last day · 20:00" / "The day after · 08:00" |
| Reminder | "Off"; on with no "at least" rule: `calendarCheckReminderUnavailable` "No "at least" rule" | "The same day · 18:00" | "Friday · 18:00" | "The last day · 18:00" / `calendarCheckNoticeDaysBefore(2)` "2 days before · 18:00" |

## 6. The words

New keys start `calendarCheck`; reused keys are named in the rows above (`save`, `cancel`, `eventDescriptionDone`, `calendarCategories`, `overviewPeriod`, `digestEvery`, `alertsNotifications`, `eventTime`, `eventTitleCount`, `reportOfTotal`, `categoryGoalTypeAtLeast` / `AtMost`, `categoryGoalPeriodDay` … `Year`, `categoryGoalLess` / `More`, `datePickerRepeatTimes`, `eventAlertUnitDays` / `Hours` / `Minutes`, `reportTileMissed`, `reportTileTasks`, `reportDetailTotal`, `reportDetailAverage`) — each checked identical in all three languages on 2026-12-06. `calendarCheckEdit`, `calendarCheckNeedsCategory`, `calendarCheckEveryCategory` and the delete dialog's two are shared with the pages (`pages.md`); if the pages slice lands first, reuse its keys. Romanian plurals carry `one`, `few`, `other`.

| Key | en | de | ro |
| --- | --- | --- | --- |
| calendarCheckNew | New check | Neuer Check | Verificare nouă |
| calendarCheckEdit | Edit check | Check bearbeiten | Editează verificarea |
| calendarCheckNameHint | Name | Name | Nume |
| calendarCheckRules | Rules | Regeln | Reguli |
| calendarCheckAddRule | Add rule | Regel hinzufügen | Adaugă o regulă |
| calendarCheckKeptWhen | Kept when | Eingehalten, wenn | Respectată când |
| calendarCheckMatchAll | All rules | Alle Regeln | Toate regulile |
| calendarCheckMatchAny | Any rule | Eine der Regeln | Oricare regulă |
| calendarCheckCountsFrom | Counts from | Zählt ab | Se numără de la |
| calendarCheckStartFirstEvent | The first event | Erstes Ereignis | Primul eveniment |
| calendarCheckStartCreated | When it was made | Erstellung | Crearea ei |
| calendarCheckStartThisPeriod (select on the period) | Today · This week · This month · This year | Heute · Diese Woche · Dieser Monat · Dieses Jahr | Azi · Săptămâna aceasta · Luna aceasta · Anul acesta |
| calendarCheckStartDate | A date… | Ein Datum … | O dată… |
| calendarCheckResult | Result | Ergebnis | Rezultat |
| calendarCheckReminder | Reminder | Erinnerung | Memento |
| calendarCheckNoticeOff | Off | Aus | Oprit |
| calendarCheckReminderUnavailable | No "at least" rule | Keine „Mindestens“-Regel | Nicio regulă „cel puțin” |
| calendarCheckDelete | Delete check | Check löschen | Șterge verificarea |
| calendarCheckDeleteTitle | Delete this check? | Diesen Check löschen? | Ștergi această verificare? |
| calendarCheckDeleteBody | Its history goes with it. Your events stay. | Sein Verlauf wird mitgelöscht. Deine Ereignisse bleiben. | Istoricul ei dispare odată cu ea. Evenimentele rămân. |
| calendarCheckNeedsCategory | Needs a category | Braucht eine Kategorie | Are nevoie de o categorie |
| calendarCheckEveryCategory | Every category | Jede Kategorie | Orice categorie |
| calendarCheckCategoriesGone {count} | one: {count} deleted · other: {count} deleted | one: {count} gelöscht · other: {count} gelöscht | one: {count} ștearsă · few: {count} șterse · other: {count} de șterse |
| calendarCheckCategoriesPickerCaption | None ticked counts every category | Ohne Häkchen zählt jede Kategorie | Fără bifă se numără orice categorie |
| calendarCheckRuleNew | New rule | Neue Regel | Regulă nouă |
| calendarCheckRuleEdit | Edit rule | Regel bearbeiten | Editează regula |
| calendarCheckRuleCountedSection | What is counted | Was gezählt wird | Ce se numără |
| calendarCheckContainsHint | Only containing… | Nur mit dem Text … | Doar cu textul… |
| calendarCheckCount | Count | Zählen | Numără |
| calendarCheckMeasureMissedItem | Missed sessions | Verpasste Termine | Ședințe ratate |
| calendarCheckMeasureTasks | Ticked tasks | Abgehakte Aufgaben | Sarcini bifate |
| calendarCheckMeasureNumber | Text number | Zahl im Text | Număr din text |
| calendarCheckMeasureNumberItem | A number in the text | Eine Zahl im Text | Un număr din text |
| calendarCheckNumber | Number | Zahl | Număr |
| calendarCheckNumberNotSet | Not set | Nicht festgelegt | Nesetat |
| calendarCheckNumberPatternName | pattern | Muster | tipar |
| calendarCheckTargetSection | Target | Ziel | Țintă |
| calendarCheckUnitValue | Value | Wert | Valoare |
| calendarCheckRuleRemove | Remove rule | Regel entfernen | Elimină regula |
| calendarCheckTargetEmpty | Enter a number | Gib eine Zahl ein | Introdu un număr |
| calendarCheckAtLeastZero | At least 0 is always kept — set more | Mindestens 0 ist immer erfüllt — setze mehr | Cel puțin 0 e mereu respectat — pune mai mult |
| calendarCheckDaysTooMany {period} (select day/week/month/year) | A day is one day · A week has only 7 days · A month has at most 31 days · A year has at most 366 days | Ein Tag ist nur ein Tag · Eine Woche hat nur 7 Tage · Ein Monat hat höchstens 31 Tage · Ein Jahr hat höchstens 366 Tage | O zi e doar o zi · O săptămână are doar 7 zile · O lună are cel mult 31 de zile · Un an are cel mult 366 de zile |
| calendarCheckNumberMissing | Choose the number to read | Wähle die Zahl, die gelesen wird | Alege numărul de citit |
| calendarCheckNumberTitle | Number in the text | Zahl im Text | Număr din text |
| calendarCheckPreviewSection | Found in your events | In deinen Ereignissen | Găsit în evenimente |
| calendarCheckPreviewCount {count} | one: {count} found · other: {count} found | one: {count} gefunden · other: {count} gefunden | one: {count} găsit · few: {count} găsite · other: {count} de găsite |
| calendarCheckPreviewNothing | Nothing found in the last year | Im letzten Jahr nichts gefunden | Nimic găsit în ultimul an |
| calendarCheckReadBySection | Read by | Gelesen über | Citit după |
| calendarCheckLabelHint | Label, like minutes | Bezeichnung, z. B. Minuten | Etichetă, de ex. minute |
| calendarCheckLabelEmpty | Enter a label | Gib eine Bezeichnung ein | Introdu o etichetă |
| calendarCheckPatternHint | Pattern | Muster | Tipar |
| calendarCheckCustomPattern | Custom pattern | Eigenes Muster | Tipar propriu |
| calendarCheckCountAsSection | Count it as | Gezählt als | Socotit ca |
| calendarCheckUse | Use | Verwenden | Folosește |
| calendarCheckUseHighest | Highest | Höchstwert | Maxim |
| calendarCheckUseLowest | Lowest | Tiefstwert | Minim |
| calendarCheckUseTimesAtLeast | Times at least | Wie oft mindestens | De câte ori cel puțin |
| calendarCheckUseTimesAtMost | Times at most | Wie oft höchstens | De câte ori cel mult |
| calendarCheckThreshold | Threshold | Schwelle | Prag |
| calendarCheckPatternEmpty | Enter a pattern | Gib ein Muster ein | Introdu un tipar |
| calendarCheckPatternTooLong {max} | The pattern is longer than {max} characters | Das Muster ist länger als {max} Zeichen | Tiparul are peste {max} de caractere |
| calendarCheckPatternInvalid | This pattern cannot be read | Dieses Muster lässt sich nicht lesen | Acest tipar nu poate fi citit |
| calendarCheckPatternTooSlow | This pattern is too big — use smaller counts | Dieses Muster ist zu groß — kleinere Zahlen verwenden | Acest tipar este prea mare — folosește numere mai mici |
| calendarCheckResultSub | When the period ends | Am Ende des Zeitraums | La sfârșitul perioadei |
| calendarCheckReminderSub | While something is still to do | Solange noch etwas fehlt | Cât timp mai e ceva de făcut |
| calendarCheckReminderNeedsAtLeast | Needs an "at least" rule | Braucht eine „Mindestens“-Regel | Are nevoie de o regulă „cel puțin” |
| calendarCheckNoticeWhen | When | Wann | Când |
| calendarCheckNoticeLastDay | The last day | Am letzten Tag | În ultima zi |
| calendarCheckNoticeDayAfter | The day after | Am Tag danach | A doua zi |
| calendarCheckNoticeSameDay | The same day | Am selben Tag | În aceeași zi |
| calendarCheckNoticeDaysBefore {count} | one: 1 day before · other: {count} days before | one: 1 Tag vorher · other: {count} Tage vorher | one: 1 zi înainte · few: {count} zile înainte · other: {count} de zile înainte |
| calendarCheckReminderDaysBefore | Days before | Tage vorher | Zile înainte |
| calendarCheckReminderEarlier | Earlier | Früher | Mai devreme |
| calendarCheckReminderLater | Later | Später | Mai târziu |
| calendarCheckReadResultOn {day} {time} | The result arrives on {day} at {time}. | Das Ergebnis kommt am {day} um {time}. | Rezultatul sosește {day} la {time}. |
| calendarCheckReadResultLastDay {time} | The result arrives on the period's last day at {time}. | Das Ergebnis kommt am letzten Tag des Zeitraums um {time}. | Rezultatul sosește în ultima zi a perioadei la {time}. |
| calendarCheckReadResultDayAfter {time} | The result arrives the day after the period at {time}. | Das Ergebnis kommt am Tag nach dem Zeitraum um {time}. | Rezultatul sosește a doua zi după perioadă la {time}. |
| calendarCheckReadResultDaily {time} | The result arrives each day at {time}. | Das Ergebnis kommt jeden Tag um {time}. | Rezultatul sosește în fiecare zi la {time}. |
| calendarCheckReadResultDailyNext {time} | Each day's result arrives the next day at {time}. | Das Ergebnis eines Tages kommt am nächsten Tag um {time}. | Rezultatul fiecărei zile sosește a doua zi la {time}. |
| calendarCheckReadReminderOn {day} {time} | A reminder on {day} at {time}, only while something is still to do. | Eine Erinnerung am {day} um {time}, nur solange noch etwas fehlt. | Un memento {day} la {time}, doar cât timp mai e ceva de făcut. |
| calendarCheckReadReminderLastDay {time} | A reminder on the last day at {time}, only while something is still to do. | Eine Erinnerung am letzten Tag um {time}, nur solange noch etwas fehlt. | Un memento în ultima zi la {time}, doar cât timp mai e ceva de făcut. |
| calendarCheckReadReminderBefore {count} {time} | one: A reminder 1 day before the end at {time}, only while something is still to do. · other: A reminder {count} days before the end at {time}, … | one: Eine Erinnerung 1 Tag vor dem Ende um {time}, nur solange noch etwas fehlt. · other: … {count} Tage vor dem Ende … | one: Un memento cu 1 zi înainte de sfârșit la {time}, doar cât timp mai e ceva de făcut. · few: … cu {count} zile înainte … · other: … cu {count} de zile înainte … |
| calendarCheckReadReminderDaily {time} | A reminder each day at {time}, only while something is still to do. | Eine Erinnerung jeden Tag um {time}, nur solange noch etwas fehlt. | Un memento în fiecare zi la {time}, doar cât timp mai e ceva de făcut. |
| calendarCheckReadNothing | Nothing is sent. | Es wird nichts gesendet. | Nu se trimite nimic. |
| calendarCheckReadTen {max} | {max} checks already notify — this one waits until one of them stops. | Schon {max} Checks senden Mitteilungen — dieser wartet, bis einer aufhört. | Deja {max} verificări trimit notificări — aceasta așteaptă până se oprește una. |

`{day}` is `DateFormat.EEEE` in the locale (ro lower-case "duminică", which the sentence expects). The rule sentence, the derived name and the number part ("minutes, total", "minutes at least 30") are `CheckLabels`' (record §4.13); this spec fixes only their order (W) and the filter's clip (V).

## 7. Metrics

New in `CheckMetrics` (`lib/constants/calendar_check_metrics.dart`, beside the data limits and the pages' geometry):

| Constant | Value | Used by |
| --- | --- | --- |
| `nameCounterFrom` | 50 | the name's counter (the digest's) |
| `nameHintMaxLines` | 2 | the name's derived hint (T) |
| `ruleCaptionMaxLines` | 2 | an editor rule row's caption cap |
| `readBackMaxLines` | 3 | the rule sheet's read-back cap |
| `containsSentenceChars` | 24 | the filter's clip inside a sentence (V) |
| `targetTemplate` | `'999999.99'` | the target and threshold box (`widestValue`) |
| `targetMaxDigits` | 6 | digits before the decimal mark (`targetMax` 999,999) |
| `targetDecimals` | 2 | hours and the text number |
| `targetStep` | 1 | − / + for times, days, missed, tasks, the text number, the threshold |
| `targetStepMinutes` | 5 | minutes |
| `targetStepHours` | 0.5 | hours |
| `targetSeed` | 1 | a new rule's target |
| `targetSeedMinutes` | 30 | the first visit to minutes |
| `thresholdSeed` | 30 | the threshold |
| `previewRows` | 3 | the number sheet's preview |
| `previewDebounce` | `Duration(milliseconds: 250)` | the preview's recompute (record §4.5) |
| `resultSeedMinute` | 1200 | Result switched on the first time |
| `reminderSeedMinute` | 1080 | Reminder switched on the first time |
| `reminderSeedOffset` | 2 | its days before, clamped to the period |
| `reminderMaxOffset` | 30 | the reminder's ceiling (a year) |

Reused, not renamed: `FormMetrics.sheetHeightFactor`, `sheetRadius`, `bodyTop`, `bodyBottom`, `headerActionInset`, `groupCaptionPadding`, `menuWidth`, `disabledOpacity`, `dividerIndentGlyph`, `dividerIndentPlain`; `RowMetrics.groupInset`, `groupGap`; `CheckMetrics.maxRules`, `nameMaxLength`, `labelMaxLength`, `patternMaxLength`, `containsMaxLength`, `targetMax`, `historyYears`, `maxNotifying`; `AnalyticsMetrics.lookbackDays`; `Durations.short4`, `Easing.standard` (the read-back reveal).

## 8. Semantics ids

New `SemanticsIds`, kebab-case, none renamed; a dynamic helper spells its argument as written here.

- Editor: `check-editor-close`, `check-editor-save`, `check-editor-body`, `check-editor-name`, `checkEditorRule(n)` → `check-editor-rule-<n>`, `check-editor-add-rule`, `check-editor-match`, `checkEditorMatchItem(name)` → `check-editor-match-<all|any>`, `check-editor-period`, `checkEditorPeriodItem(name)` → `check-editor-period-<day|week|month|year>`, `check-editor-start`, `checkEditorStartItem(name)` → `check-editor-start-<firstEvent|created|date>`, `check-editor-result`, `check-editor-reminder`, `check-editor-delete`.
- Rule sheet: `check-rule-close`, `check-rule-done`, `check-rule-categories`, `check-rule-categories-picker` (the picker's root), `check-rule-contains`, `check-rule-measure`, `checkRuleMeasureItem(name)` → `check-rule-measure-<times|days|hours|minutes|missed|tasks|number>`, `check-rule-number`, `check-rule-at-least`, `check-rule-at-most`, `check-rule-target` (the field), `check-rule-less`, `check-rule-more`, `check-rule-read-back`, `check-rule-remove`.
- Number sheet: `check-number-close`, `check-number-done`, `check-number-preview` (container), `check-number-label`, `check-number-pattern`, `check-number-custom`, `check-number-use`, `checkNumberUseItem(name)` → `check-number-use-<total|average|highest|lowest|timesAtLeast|timesAtMost>`, `check-number-threshold` (the field), `check-number-less`, `check-number-more`.
- Notice sheet: `check-notice-close`, `check-notice-done`, `check-notice-result`, `check-notice-result-when`, `checkNoticeResultWhenItem(offset)` → `check-notice-result-when-<0|1>`, `check-notice-result-time`, `check-notice-reminder`, `check-notice-reminder-earlier`, `check-notice-reminder-later`, `check-notice-reminder-time`, `check-notice-read-back`.

Nodes and words:

- Every row is the primitive's one node (`FormPickerRow` / `FormMenuRow` merge, `FormSwitchRow`, `FormMeterRow`, `FormActionRow`); the stepper is three — −, the merged field named by its label, + — and the chips two. A sizer's twins are excluded (`FormCaptionSlot`).
- An editor rule row: "{sentence with the period}", then ". {problem}" when there is one — "Running · at least 10 days a week. A week has only 7 days". An all-gone rule says its problem once, first: "Needs a category: at most 1 missed a week".
- A preview row: the picker row's merged "Mon, Dec 1 · Morning run, 35"; not a button. The preview container's caption states are plain text.
- The two read-backs and the preview's problem caption are `liveRegion` (a typed refusal is announced without moving focus, WCAG 4.1.3); the preview's rows are not (they change per keystroke).
- The section labels are plain (a sheet's labels, `pages.md` §7.2).

## 9. Text scale, German, the keyboard

### 9.1 Heights (measured ±1 dp, 360 × 780 unless named)

| Sheet | en 1.0 | en 1.3 | 2.0 | de 1.0 | de 1.3 | 412 × 915 1.0 |
| --- | --- | --- | --- | --- | --- | --- |
| Editor (fixed 0.92) | 717.6; content new 647.6 (no scroll), 3 rules 783.0 | content 861 | content 1425 (en) | — | content 923 | 841.8 |
| Rule, edit (7 states) | 596.0 | 661.0 | 717.6 clamp, scrolls | 602.0 | 687.0 | 596.0 |
| Rule, new | 530.0 | 595.0 | clamp | 536.0 | 621.0 | — |
| Number (6 states) | 603.0 | 627.0 | clamp | 603.0 | 645.0 | 603.0 |
| Notice (5 states) | 518.0 | 593.0 | clamp | 532.0 | 593.0 | 518.0 |

No sheet changed height between its states in any cell. The notice sheet's sum counts a 16 dp system inset: built, it measures 502 dp at 1.0 plus `viewPadding.bottom` (the look review of S5b-1, L2).

*(As built: **Rule, edit** 580.0 · 609.0 · clamp · 580.0 · 627.0 · 580.0 since `1e0b8fe7` (the record's BO, BP, BQ), and **Rule, new** 66 dp shorter in each; **Number** 605.0 · 629.0 · clamp · 605.0 · 647.0 · 605.0. The suites pin the parts — each row's height, the read-back's slot, the gap and the Remove row — not these sums; a sum moves with the number an open brings (BP). In §9.2, "Picker and menu rows": a sized menu row now takes one form in every state, so a choice adds neither air nor height at 1.0 and 1.3; what is left at 2.0 is in the record's §9.)*

### 9.2 What wraps, stacks or clamps

| Element | 1.3 | 2.0 | German |
| --- | --- | --- | --- |
| Sheet headers | one row | the title stacks under ✕ · action (`stackTitleAtLargeText`) | "Check bearbeiten", "Regel bearbeiten" stack at 2.0 |
| Name | one line hint en (57); 125 dp with a two-line derived hint | the derived hint clamps at two lines (T); measured unclamped: 231 en / 283 de dp | |
| Editor rule rows | 67.4 | the avatar becomes the glyph from 1.6; label two lines, caption two lines then an ellipsis: 130–170 | "mindestens 5-mal · mit „Beine“" two lines at 2.0 |
| Picker and menu rows | one line. Exception: the check editor's Result and Reminder rows reserve the height of their tallest value (EJ, EP) — where the widest value of any period wraps, from 1.3 on a 12-hour clock in English at 360, they stand two value lines high whatever they show; a row that grew with its value would move Delete under the thumb. | the value drops under the label (94 dp); sizers reserve the tallest value, so a choice adds air, never height | Count, Use sized: "Wie oft mindestens" is the tallest |
| Comparison chips | one row | stack in German (96 dp), one row in English | "Mindestens" / "Höchstens" |
| Steppers | beside the label | the stepper drops under the label, end-aligned (100 dp), decided by the widest unit label, never by the value | |
| Read-backs | rule 77, notice 100 | rule 116, notice 224 | |
| Preview rows | 48, one line | 52, one line, titles ellipsized | |

### 9.3 The keyboard (300 dp at 360 × 780, 336 dp at 412 × 915)

See §3.5 and §4.3. Every sheet pads its scroll view with `max(viewInsets.bottom, viewPadding.bottom)` and joins `sheet_bottom_clearance_test.dart`; the header is the first child and stays tappable. The editor's name field is the one field there; its caret reveal is the framework's.

### 9.4 What the renders could not show — `qa screenshot` after the build

- The two primitive parameters (T) were stood in by an `Opacity` over a stepper and an unclamped hint; the build is the first real render of `decimals`, `enabled` and `hintMaxLines`.
- Menus (the popup routes) were not opened; the time pad and the date picker were not rendered.
- The keyboard is an inset, not drawn; at 2.0 the pattern field's caret reveal is the device's (the harness left it at 481–549 under a 480 keyboard top without a reveal).
- Android's non-linear 2.0 text, ro diacritics (Roboto's coverage), the IME's real height on the phone.

## 10. Lettered defaults (each reversible)

| # | Default taken | Not taken |
| --- | --- | --- |
| A | A new check opens with no rule: "Add rule" and a disabled "Kept when", "0 OF 4", Save disabled. | A pre-added rule — "Every category · at least 1 time" is saveable nonsense; opening the rule sheet on top at once (a wizard step, record T). |
| B | The name is never autofocused, new or edit: it is optional and its hint is the derived name; a keyboard on open would cover the Rules. | Autofocus on a new check. |
| C | Delete lives in the editor too (editing only, the page ⋮'s dialog): a needs-a-category row opens the editor, not the page (`pages.md` §2.4), so the page's ⋮ alone would leave such a check undeletable from the list. | Delete only in the page's ⋮. |
| D | An editor rule row is a `FormMeterRow` without a meter: the categories as the label (15 / 500, two lines), the rest of the sentence as a template-sized caption, the problem as a state glyph before the chevron. | The whole sentence as the label (a problem would need a caption that comes and goes); `FormPickerRow` (its label never ellipsizes, no `captionLines`). |
| E | The target is a typeable `FormStepperRow` with `decimals` (2 for hours and the text number), steps 1 / 5 min / 0.5 h. The numeric keyboard is the only cost and §3.5 keeps the read-back above it. | Digits only, hours typed as minutes; a number pad sub-sheet (one more sheet per edit). |
| F | At least / At most are two chips above the target (one tap). | A menu row (two taps); two radio rows (48 dp more). |
| G | A menu row's value is the short word, its items may say more ("Missed sessions", "A number in the text"); every menu and value row whose value changes inside a sub-sheet is sized over its values. Measured: de 1.3 Use row 48 → 66 dp on a choice without it. | Long values in the row (two-line rows at 1.3); accepting a height change on a menu answer. |
| H | Picking "A number in the text" with no number set opens the number sheet at once. | Leaving the user to find the dimmed-then-live Number row. |
| I | While the target is focused the rule sheet scrolls its read-back above the keyboard (measured 490–552 under a 480 top → 418–480). | The Target group first (reads backwards: "at least 5" before "cardio"); a read-back hidden while typing. |
| J | The number sheet puts the preview first, then Read by (label, pattern, the switch last), then Count it as: measured whole above a 300 dp keyboard with either field focused at 1.0 and 1.3. | The preview pinned as a band under the header (at 2.0 it leaves about 30 dp for the fields); the preview last (under the keyboard). |
| K | The pattern is drawn in the label's Roboto. | Monospace (record §4.10): no monospace face ships or is cached, Android's generic face has another line box, and it would be a third primitive parameter; a 200-character pattern scrolls sideways either way. |
| L | Three one-line preview rows, "day · title … value", the value in `onSurface`; the empty and problem states one caption in the same slot; the count on the section label. | Four or more rows (2.0 with the keyboard); two-line rows (day under title); marking which values pass a "times" threshold. |
| M | Turning Custom pattern on with an empty pattern seeds it from the label. (The seed's spelling is the record's AF: the first one had four unbounded repeats, which the pattern guard refuses.) | An empty pattern field. |
| N | In pattern mode the sentence names the number "pattern" ("pattern, total · at least 150"): the model keeps one key. | The regular expression inside the sentence. |
| O | The notice sheet's two groups are headed by their switches; no section labels. | Section labels repeating "Result" / "Reminder" (36 dp more). |
| P | The reminder's days before run 0 … min(shortest period − 1, 30): week 6, month 27, year 30; a day 0 with both buttons off. | 30 for a month (could arm before February began). |
| Q | With ten checks notifying, the switches stay live and the read-back says this one waits. | Disabling the switches (it starts as soon as one of the ten stops). |
| R | Gone categories are counted in the Categories value ("Cardio · 1 deleted"); the picker's answer drops them; all gone holds Done with "Needs a category". | Listing gone names dimmed (a value is one string); keeping gone ids after an edit. |
| S | `created` reads "When it was made" on a stored check. (The record's AG adds: on a new check it reads the period's own word, "This week" — the check is not made yet.) | "This period" (the record's words) on a stored check: wrong a week later. |
| T | Two primitives gain parameters: `FormStepperRow(decimals, enabled)` and `FormTitleRow(hintMaxLines)` (measured unclamped: a 283 dp name row at de 2.0). | Hours typed as minutes and a threshold whose field stays live while dimmed; a 283 dp hint; a shorter derived hint than the page shows. |
| U | All four sheets opt into `stackTitleAtLargeText` (measured "Regel bear…" at de 2.0). | The one-row header that cuts the title. |
| V | A filter is quoted in a sentence clipped at 24 characters with "…". | The whole 60 characters (a read-back of four lines at 1.0). |
| W | The period sits after the measure and before the filter: "… at least 5 times a week · containing "legs"". | The period after the filter ("… containing "legs" a week"). |
| X | The editor's notice rows read "{when} · {time}" ("Sunday · 20:00"). | "Sunday 20:00" with no separator (the brief's example). |
| Y | Rules keep the order they were added; no reordering. | Drag handles in a four-row list. |
| Z | "Kept when" is the Rules group's last row. | A group of its own under Rules (one more 18 dp gap). |

The record's decisions stand; none made a sheet worse. The record's AE adopts this table, AF and AG amend M and S as marked, and AH carries P's limits into the model.

## 11. What the design-reviewer re-renders after the build

Each sheet at 360 × 780 and 412 × 915, light and dark, 1.0 / 1.3 / 2.0, en and de (de 2.0 the worst cell), with the real routes.

- **Editor**: new (no rule) and edit with three rules, one of them all-gone and one with a refused days target after switching Every to Week; four rules (Add rule disabled, "4 OF 4"); a start on a date; notices off and on in each period (the value texts of §5.4). Measure: the 0.92 box, the header stacking only where the title does not fit, every rule row's height against `captionLines`, the name row at de 2.0 under the hint clamp (two lines), Save's enabled state per §2.1. Leave dirty → `confirmDiscard`; clean → no dialog.
- **Rule sheet**: the seven states of §3.3 on one open — compare the sheet's rect before and after each (unchanged, ±0); the keyboard on the target (field and read-back above the keyboard top, §3.5); new vs edit, Remove disabled on the only rule; typing `2.5` into hours, `,` as the mark in de; + disabled at 7 days on a weekly check.
- **Number sheet**: rows (3, 1), nothing found, each of the five problems, the switch on and off, a "times" use (threshold live) — the sheet's rect unchanged across all; the keyboard on the label and on the pattern (preview whole at 1.0 / 1.3).
- **Notice sheet**: the five states of §5.1 — rect unchanged; a daily check (stepper buttons off); a monthly check (27 max).
- **Everywhere**: every target ≥ 48 × 48; the ids of §8 present; one node per row; the read-backs as live regions; disabled controls at 38 % and announced disabled; contrast of `error` captions and glyphs from the tokens (6.21 / 9.54); `sheet_bottom_clearance_test.dart` holds all four; on a device (`qa screenshot`): the real IME on the rule and number sheets, Android's non-linear 2.0, ro diacritics, the menus open.
