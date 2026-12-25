# Markdown bar — the Generator (2026-12-25)

**Status: PLANNED 2026-12-25 — issue #24, branch `feature/24-bar-generator`;
nothing built. G1 (model, series, settings) and the sheet's design run first;
G2 (sheet, button, insert) waits for the owner's yes on the designer's
letters.**

Contents: §0 How to run this · §1 Why · §2 Decisions · §3 The spec ·
§4 Must not change · §5 Facts from the tree · §6 Slices · §7 Done means ·
§8 Deferred.

## 0. How to run this

A Fable session leads and builds nothing but small edits. G1 goes to one
`implementer` in the main tree; the `designer` specifies the sheet at the same
time in an isolated worktree (two `flutter test` runs in one tree collide).
The owner answers the designer's lettered defaults, then G2 goes to one
`implementer`. One `reviewer` per slice on the slice's commit, one
`design-reviewer` on the built sheet, one `qa-runner` for §7's device checks.
Skills: `markdown-engine`, `ui-language`, `l10n`, `anta-context`
(`references/` by section), `verify` for the gate.

## 1. Why

A custom shortcut already repeats a line with a date that steps forward
(`RepeatConfig`), but its text, count and step are fixed in settings. The
owner wants the same power decided at the moment of use: tap one bar button,
say what to write and how many times, insert. Capture stays fast because the
sheet opens as it was left.

## 2. Decisions

The owner's, 2026-12-25:

- **GA** It generates dates, numbers and plain text, and the app's counters
  count with it.
- **GB** A line is written as two fields, Before and After, as the shortcut
  editor does — not one template field.
- **GC** "Duplicate" means each value K times in a row (25, 25, 26, 26).
- **GD** The sheet opens as it was left, whether the last visit inserted or
  was cancelled; nothing asks "discard?". One Reset control empties it all.
- **GE** Between Before and After sits a switch: Date, Number or Nothing.
- **GF** In the first version: the step in days, weeks, months or years,
  forwards or backwards; only some weekdays; an end date in place of a count;
  a separator and a text before and after the whole series.
- **GG** The largest number of lines is a setting, 100 by default, up to 1000.
- **GH** It is called **Generator** in all three languages, wears the bolt,
  sits in the bar among the shortcuts and is hidden by default.
- **GI** `{n}` is the value's ordinal (1, 2, 3 …) and `{k}` the copy's
  (1 … K), so "three sets per day" can be written.
- **GJ** A multi-line series starts on a new line when the caret's line
  already holds text, and pushes what follows the caret below it; a selection
  is replaced.

The lead's readings, each reversible — the owner has not confirmed them:

- **GK** The surface is a form bottom sheet with a live preview: ✕ on the
  left, Insert as the one trailing action (the app's sheet chrome has no
  bottom button bar). The owner said "a dialog or something".
- **GL** The start date is today on every open and the end returns to a
  count: both belong to the moment, the rest of the sheet is kept.
- **GM** The limit bounds the lines written (values × K). The setting is a
  choice of 25, 50, 100, 250, 500, 1000. A series an end date would carry
  past the limit is cut there and the preview says so.
- **GN** The weekday filter works with a step in days only (disabled, not
  hidden, otherwise); the count counts the days kept.
- **GO** The step is at least 1 — same-value lines are K's job. A step in
  months or years keeps the start's day of the month and clamps to the
  month's end (31 Jan, 28 Feb, 31 Mar), each value computed from the start.
- **GP** Insert counts for real, once per token occurrence in document order
  (text before the series, the lines, text after it), through the path a
  repeating shortcut uses today. The preview shows the same numbers and
  counts nothing.
- **GQ** The date format defaults to the app's date format setting; the
  sheet offers the shortcut editor's list.
- **GR** Only the note editor's bar draws the button. The bars over an
  event's description and in the guide's try-it editor leave it out.
- **GS** GJ applies when the separator holds a line break; a one-line series
  ("1, 2, 3") goes in at the caret.
- **GT** A fresh or reset sheet: Date, 7 values, step 1 day forwards, K 1,
  every weekday, a new line as separator, both texts empty, no counters.
- **GU** `{n}` and `{k}` mean something in Before and After only; `{c1}` and
  `{c2}` work in all four text fields. An unknown or unbound token stays as
  typed. There is no escape for a literal `{n}`.

## 3. The spec

### 3.1 Model — `lib/models/generator_config.dart`

`GeneratorConfig` (`Equatable`, JSON through `JsonKeys`) holds what is kept
between visits: `beforeText`, `afterText`, `middle` (`date` / `number` /
`none`), `count` (values, ≥ 1), `repeatEach` (K, ≥ 1), `step` (≥ 1), `unit`
(`days` / `weeks` / `months` / `years`), `backwards`, `weekdays` (a set of
`DateTime.monday` … `sunday`; all seven is no filter; never empty),
`dateFormat` (null is the app's), `numberStart` (1), `separator` (`'\n'`),
`beforeSeriesText`, `afterSeriesText`, `counters` (up to two
`CounterBinding`s). `fromJson` reads a missing or unknown field as its
default and clamps numbers, so a blob from a newer build still opens.

`GeneratorRequest` is one use: the config, `start` (a calendar day) and
`until` (a calendar day or null). Neither date is stored (GL).

### 3.2 Series — `lib/utils/generator_series.dart`

Pure and synchronous; no `BuildContext`, no I/O, no clock (the caller hands
it `start`).

- **Values.** Candidate *i* is `start` moved by `i × step` units, backwards
  when set, by calendar fields (`DateTime(y, m, d)`), never by a `Duration`
  — a local day is not always 24 hours. Months and years clamp per GO. With
  a weekday filter (unit days) a candidate on an unselected weekday is
  skipped and does not count; a step that is a multiple of 7 from an
  unselected start yields an empty series, otherwise seven candidates always
  hold a kept day, so the walk is bounded. A number value is
  `numberStart ± i × step`. `none` has `count` values with nothing between
  Before and After.
- **End.** `count` values, or with `until` every value up to and including
  it (down to it when backwards); `until` is ignored for `number` and
  `none`. Either way the walk stops when the next value's K lines would pass
  `maxLines`, and the plan says it was cut.
- **Lines.** Each value gives K lines `Before + middle + After`; `{n}` is
  the value's ordinal from 1, `{k}` the copy's. Lines are joined by the
  separator; the series texts go around the whole, with no separator added.
- **Counters.** The series is planned first and rendered second: the plan
  lists the counter tokens in document order (GP) as binding indexes, and
  `render` takes one value per occurrence, a null leaving the token as
  typed. The preview feeds it simulated values (the counter's current value
  moved by its own step per occurrence, two bindings on one counter sharing
  the running value); Insert feeds it what `CounterBloc.shortcutValue`
  returned, awaited one by one before the document is touched.
- **Placement** (GJ, GS), a pure function beside the series: when the
  separator holds a line break, a non-blank text before the selection on its
  line puts a line break in front of the series and a non-blank text after
  it one behind. The caret ends after the series' last character.

### 3.3 Settings

Through `SettingsService` and `SettingsKeys`: `generatorConfig`, the JSON
of the last `GeneratorConfig` (the `toolbarUtilityConfig` pattern), written
whenever the sheet closes; `generatorMaxLines`, an integer read through a
clamp (GM). The limit's row sits on the Markdown settings page in that
page's own row pattern.

### 3.4 The button

A built-in `default_generator`: label `Generator`, `Icons.bolt`,
`insertType` `generator` (a named constant on `CustomMarkdownShortcut`),
`isVisible: false`, empty texts. Existing profiles receive it once, at the
end, through `_seedDefaultShortcutIfNeeded` under its own guard key; a new
profile holds it after `default_date`. The owner shows it from the shortcut
list in Markdown settings like any other. A build that predates it reads
the type as a plain insert of nothing.

In the note editor `_handleShortcut` routes the type to the sheet before
`ShortcutApplier.resolve`. On Insert the page resolves the counters, then
writes once with `replaceSelection` inside `_edits.runGuarded` and
`runRevocableOp` — one undo entry — and runs the tail every shortcut runs
(`_onTextChanged`, `reformatInserted`, `makeCursorVisible`). The editor's
selection is the one it holds when the sheet closes.

### 3.5 The sheet — `lib/widgets/generator_sheet.dart`

Grouped form rows on the form sheet's chrome (`FormSheetFrame`), opened by
a static `show` that takes the stored config, the limit, the counters and a
reader for a counter's current value, and returns a `GeneratorRequest` on
Insert or null. It hands the draft to its caller on every way out (GD), and
has no leave guard. Reset returns every field to GT at once.

It shows: Before, the middle switch, After; the start date, the format,
the step with its unit and direction, the weekdays; the number's start; how
many or until when; each K times; the two counters with their operation;
the separator and the two series texts; a preview of the first lines with
the line count; Reset. What does not apply to the chosen middle is disabled
in place. The count and K steppers stop where `count × K` meets the limit.
Insert is disabled on an empty series. **The layout, the order, what folds
away and every metric are the designer's spec (§6), not this section.**

## 4. Must not change

- A stored profile is never rewritten except by the one guarded append; a
  shortcut the user deleted does not come back.
- `ShortcutApplier.resolve` / `applyRewrite` and what every existing
  shortcut inserts, repeat and counters included.
- The write stays synchronous inside `runGuarded` + `runRevocableOp`; no
  `await` between the guard and `replaceSelection`.
- Counter semantics: one operation per token occurrence, the number the
  service returns, the `unfiled` path for a note that has no id yet.
- The backup's `markdown_bar_profiles` and settings entries stay readable
  both ways; no archive version bump.
- A partner's read-only note has no bar and gains no write path.
- The bars in `event_description_sheet.dart`, `event_editor_sheet/` and
  `guide_try_editor.dart` behave as today (GR).

## 5. Facts from the tree (HEAD `be223d2a`, re-grep before editing)

- A tap: `lib/widgets/markdown_bar.dart:384` → `onShortcutPressed` →
  `_handleShortcut`, `lib/pages/optimized_note_editor_page/toolbar.dart:231`
  (ids special-cased at :236 and :244, the write at :276–291, the counter
  mutator at :308).
- `ShortcutApplier.resolve`, `lib/controllers/shortcut_applier.dart:53`;
  token expansion :297; the date branch :255.
- Other hosts of a `MarkdownBar`: `lib/widgets/event_description_sheet.dart:412`,
  `lib/widgets/event_editor_sheet/description_views.dart:335`,
  `lib/widgets/guide_try_editor.dart:405`, and two previews
  (`markdown_settings_page.dart:1093`, `shortcut_editor_page.dart:2007`).
- Built-ins: `lib/config/default_markdown_shortcuts.dart:44`; seeding
  `lib/services/markdown_bar_service.dart:365` and its calls at :442–472;
  the localized label switch `lib/models/custom_markdown_shortcut.dart:259`.
- Icons draw through `IconUtils.getIconFromData`
  (`lib/utils/icon_utils.dart:131`); `Icons.bolt` is in
  `lib/config/available_icons.dart:152`.
- Date formats: `_dateFormats`, `lib/pages/shortcut_editor_page.dart:88`,
  private to that page — it moves to a shared constant.
- Settings patterns: a JSON blob `lib/services/settings_service/editor.dart:536`,
  a clamped integer `lib/services/settings_service/calendar_appearance.dart:192`.
- `CounterBloc.shortcutValue`, `lib/bloc/counter/counter_bloc.dart:235`;
  `CounterOp.keep` reads without counting.
- Suites: `test/controllers/shortcut_applier_test.dart`,
  `test/config/default_markdown_shortcuts_test.dart`,
  `test/services/markdown_bar_service_*_test.dart`,
  `test/widgets/markdown_bar_chrome_test.dart`.

## 6. Slices

| Slice | Holds | Visible |
| --- | --- | --- |
| G1 | §3.1 the model, §3.2 the series and the placement, §3.3 the two settings without their row, the shared date-format list; their suites | nothing |
| design | the `designer`'s exact spec for §3.5 and one mock | — |
| G2 | §3.4 the button, the seeding and the route; §3.5 the sheet; the limit's row; strings in en/de/ro; semantics ids; the suites and a device flow | the feature |

## 7. Done means

- The gate: `dart analyze lib` clean, the whole suite green, `gen-l10n` with
  an empty `untranslated.txt`.
- Suites: the series (month end, 29 February, a daylight-saving week,
  backwards, weekdays, until, the limit's cut, K, every token, counter order,
  separator and series texts), the placement, the config's JSON, the seeding
  (once, hidden, at the end, never again after a delete), the sheet by the
  `ui-language` list (Insert returns the request, every way out hands the
  draft back, Reset, the clearance test, `de` at 2.0, 360 × 780, disabled not
  absent), and the editor's insert as one undo entry.
- Device: show the button from settings, generate a week of tasks under a
  heading, undo it in one step, a counter that counts 100 lines without a
  visible wait, dark, `de`, text 2.0, `qa errors` clean.

## 8. Deferred

- The Generator in an event's description bar and the guide's try-it editor
  (GR).
- Named presets; zero-padded numbers; an escape for a literal token.
- A batch counter operation, unless the device pass shows a wait (GP).
