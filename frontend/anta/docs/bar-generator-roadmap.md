# Markdown bar — the Generator (2026-12-25)

**Status: BUILT 2026-12-25 — issue #24, branch
`feature/24-bar-generator`, pull request #27, merged on the owner's word
after G4's review. G1 (model, series, settings) is `bde99700`, its review
answered in `a262eecf`; G2 (the sheet) is `3a5ccf36`, its code and design
reviews answered in `c910c914`; G3 (button, insert, the limit's row) is
`7bb6d54b`, its review answered in `ceb9b9bb`; G4 (line breaks in the texts
and the markdown bar in the sheet, HA–HK, on the owner's first look) is
`289d291b`, its code and design reviews answered in `3b96311b`. The gate is
green on the branch with `main` merged in (`dart analyze lib test` clean,
the whole suite `+26003 ~21`). Device: `browser` 10/10 on `3b96311b` with
`08_generator` and `09_generator_text`, the second again in dark, `de` and
text 2.0, `qa errors` clean; on `2400c78b`, 100 lines counting a counter
left the sheet 0.37 s after Insert (0.32 s for seven). The owner's: the
lead's readings GK–GZ and HD–HK, GJ inside a word (§8), the ro/de words,
and the phone look — the driver build shows no soft keyboard, so §3.6's
device-only list and TalkBack never ran.**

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
- **GQ** The date format defaults to what the bar's Date button writes —
  the active bar's `default_date` format, else the applier's fallback
  (`yyyy-MM-dd`); the sheet offers the shortcut editor's list. Not taken:
  `SettingsKeys.dateFormat`, which nothing in the app writes and only the
  unused `DateShortcutHandler` reads.
- **GR** Only the note editor's bar draws the button. The bars over an
  event's description and in the guide's try-it editor leave it out.
- **GS** GJ applies when the separator holds a line break; a one-line series
  ("1, 2, 3") goes in at the caret.
- **GT** A fresh or reset sheet: Date, 7 values, step 1 day forwards, K 1,
  every weekday, a new line as separator, both texts empty, no counters.
- **GU** `{n}` and `{k}` mean something in Before and After only; `{c1}` and
  `{c2}` work in all four text fields. An unknown or unbound token stays as
  typed. There is no escape for a literal `{n}`.

- **GY** From G1's review: a caret line that holds only an empty list item
  (`- [ ] ` left by Enter in a task list) or only an indent is not "text".
  A multi-line series whose first line brings its own list marker replaces
  that marker or indent, so no empty checkbox is left above it; one without
  a marker is written after it. Not taken: the letter of GJ, which put the
  series on the next line and left the orphan.
- **GZ** From G1's review: month and weekday names in the series follow the
  app's language. The bar's Date button does not — it formats with `Intl`'s
  default, which the app never sets, so it writes English names; that is
  left as it is.

The owner's, on the designer's renders (2026-12-25):

- **GV** The preview is pinned under the title and shows the first two
  lines and the last, numbered.
- **GW** In front: Before, the switch, After, Start, Step, How many, Until,
  Each value, Reset. The step's unit, Backwards, the weekdays, the format,
  the separator, the series texts and the counters fold under More options,
  which always opens folded and says how many of its settings differ.
- **GX** While Before has the focus, the strip above the keyboard also
  offers the line markers `- [ ] `, `- ` and `{n}. `.

The owner's, after the first build ("I can't add newlines to before and
after, neither the markdown bar", 2026-12-25):

- **HA** Before and After take line breaks.
- **HB** The markdown bar is there while a text field is typed in, as in the
  shortcut editor, as a second row: the token strip, then the bar, then the
  keyboard. Not taken: one row with the tokens ahead of the bar's buttons;
  the bar alone.
- **HC** The preview keeps one generated value a row, and a line break
  inside it is drawn as a mark. Not taken: the written text lines, which
  hide the second value.

The lead's readings on those three:

- **HD** All four text fields take line breaks: one builder, and DA already
  reads a series text that ends in one.
- **HE** GM stands — the limit, the count and "7 lines" are values × K. A
  line break in a text makes a value longer, not more of them.
- **HF** GS widened: GJ applies when the separator holds a line break or the
  written series does.
- **HG** A text field grows with its line breaks to four lines and then
  scrolls inside itself; Enter writes a line break, so the keyboard's Next
  is gone. Not taken: a box that is always tall, which moves the rows for
  everyone who types one line.
- **HH** The bar is the note's bar as it stands — its visible shortcuts in
  their order, without the Generator's own button — and a tap writes what
  the shortcut editor's bar writes into a text field. Undo, redo and the
  bar's settings are off there too. A custom shortcut's `{c1}` arrives as
  typed and is then the Generator's own token (GU).
- **HI** (from G4's review) In a text field the heading menu writes the
  level picked and a date shortcut keeps its offset, as in the note. The
  shortcut editor's bar added one hash whatever was picked and wrote today;
  the shared function corrects both places. Not taken: the letter of "the
  shortcut editor's bar, unchanged", which would have shown that to everyone
  who opens the menu in the sheet.
- **HJ** (from G4's review) Placement adds no line break where the series
  brings its own: none in front of a series that starts with one, none
  behind one that ends with one — DA's rule at the series' two edges.
- **HK** (from G4's design review) The numbered marker's chip reads `{n}.`,
  not GX's `1.`: it stands above the bar's numbered-list button, which
  writes a literal `1. `.

The designer's defaults, taken by the lead on those renders — the owner saw
the renders, not each letter:

- **DA** With a separator that breaks lines, a series text stands on its own
  line. Not taken: typing the line break by hand.
- **DD** A space at either edge of a text field is underlined. Not taken: a
  dot, which reads as a typed "·".
- **DE** Until and How many are both live, with no mode switch: Until shows
  where the series ends, and picking a day there pins the end.
- **DF** Reset is a row with an Undo on its message, and asks nothing.
- **DI** The token chips show only while a text field has the focus.
- **DJ** The preview stops growing at a text scale of 1.4.
- **DK** A number series starts at 0 or more (it may run below backwards).
- **DL** The limit has its own Generator section on the Markdown settings
  page.

## 3. The spec

### 3.1 Model — `lib/models/generator_config.dart`

`GeneratorConfig` (`Equatable`, JSON through `JsonKeys`) holds what is kept
between visits: `beforeText`, `afterText`, `middle` (`date` / `number` /
`none`), `count` (values, ≥ 1), `repeatEach` (K, ≥ 1), `step` (≥ 1), `unit`
(`days` / `weeks` / `months` / `years`), `backwards`, `weekdays` (a set of
`DateTime.monday` … `sunday`; all seven is no filter; never empty),
`dateFormat` (null is the app's), `numberStart` (1; 0 … 999999),
`separator` (`'\n'`),
`beforeSeriesText`, `afterSeriesText`, `counters` (up to two
`CounterBinding`s). `fromJson` reads a missing or unknown field as its
default and clamps numbers, so a blob from a newer build still opens.

`GeneratorRequest` is one use: the config, `start` (a calendar day) and
`until` (a calendar day or null). Neither date is stored (GL).

### 3.2 Series — `lib/utils/generator_series.dart`

Pure and synchronous; no `BuildContext`, no I/O, no clock (the caller hands
it `start`).

- **Values.** Candidate *i* is `start` moved by `i × step` units, backwards
  when set, by calendar fields in UTC (`DateTime.utc(y, m, d)`, the
  recurrence code's own rule), never by a `Duration` and never as a local
  `DateTime` — a local day is not always 24 hours, and the local constructor
  made a 1000-line plan cost 160 ms where the UTC one costs 1. Months and years clamp per GO. With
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
  separator; the series texts go around the whole — on a line of their own
  when the separator holds a line break (DA), touching the series otherwise.
- **Counters.** The series is planned first and rendered second: the plan
  lists the counter tokens in document order (GP) as binding indexes, and
  `render` takes one value per occurrence, a null leaving the token as
  typed. The preview feeds it simulated values (the counter's current value
  moved by its own step per occurrence, two bindings on one counter sharing
  the running value); Insert feeds it what `CounterBloc.shortcutValue`
  returned, awaited one by one before the document is touched.
- **Placement** (GJ, GS, GY), a pure function beside the series: when the
  separator holds a line break, a non-blank text before the selection on its
  line puts a line break in front of the series and a non-blank text after
  it one behind. An empty list item's marker (as `MarkdownListSyntax` reads
  it) and an indent are not text: the function says how many characters
  before the selection the series replaces. The caret ends after the
  series' last character.

### 3.3 Settings

Through `SettingsService` and `SettingsKeys`: `generatorConfig`, the JSON
of the last `GeneratorConfig` (the `toolbarUtilityConfig` pattern), written
whenever the sheet closes; `generatorMaxLines`, an integer read through a
clamp (GM). The limit's row sits on the Markdown settings page in that
page's own row pattern.

### 3.4 The button

A built-in `default_generator`: label `Generator`, `Icons.bolt`,
`insertType` `generator` (a named constant on `CustomMarkdownShortcut`),
`isVisible: false`, empty texts. A new profile holds it after
`default_date`. A stored profile that lacks it gets it appended, hidden, at
every load — with no guard key, unlike the older seeded shortcuts: a guard
set by the first launch left a bar restored from an older backup without
the feature's only door (G3's review), and a built-in cannot be deleted, so
the guard protected nothing. The owner shows it from the shortcut list in
Markdown settings like any other. A build that predates it reads the type
as a plain insert of nothing.

The bar takes a nullable `onGenerator`: with it null the button is left
out, so only the note editor draws it (GR); the applier treats the type as
a rewrite that does nothing. On Insert the page counts the counters, then
`GeneratorInserter` (`lib/controllers/`) writes once with
`replaceSelection` inside `_edits.runGuarded` and `runRevocableOp` — one
undo entry — and the page runs the tail every shortcut runs
(`_onTextChanged`, `reformatInserted`, `makeCursorVisible`). The selection
is the one the controller holds at the write; a remote merge while the
sheet is open keeps the caret's line and column, as it does for a
shortcut. A page that is covered or leaving writes nothing; what its
counters already counted stays counted. Further taps are ignored from the
first tap until the series is written.

### 3.5 The sheet — `lib/widgets/generator_sheet.dart`

Grouped form rows on the form sheet's chrome (`FormSheetFrame`), opened by
a static `show` that takes the stored config, the limit, the default date
format (GQ), the counters and a reader for a counter's current value, and
returns a `GeneratorRequest` on Insert or null. It hands the draft to its caller on every way out (GD), and
has no leave guard. Reset returns every field to GT at once.

It shows: Before, the middle switch, After; the start date, the format,
the step with its unit and direction, the weekdays; the number's start; how
many or until when; each K times; the two counters with their operation;
the separator and the two series texts; a preview of the first lines with
the line count; Reset. What does not apply to the chosen middle is disabled
in place. The count and K steppers stop where `count × K` meets the limit.
Insert is disabled on an empty series. The layout is §3.6.

### 3.6 The sheet's design (the `designer`'s spec, 2026-12-25)

Proved in a scratch render built from the real primitives: en and de,
360 × 780 and 412 × 915, text 1.0 / 1.3 / 2.0, no overflow, and no row top
moves across nine configurations. Not rendered: `ro`, the open menus, the
Reset message, the unpinned preview.

**Shell.** `FormSheetFrame` at `sheetHeightFactor`, `isClean` always true,
inside `FormSheetSemanticsRefresh` (it opens a date picker). ✕, back, the
barrier and the drag all hand the draft back. No autofocus: it opens with
the keyboard down.

| Row | Primitive | Text | States |
| --- | --- | --- | --- |
| Header | `FormSheetHeader(stackTitleAtLargeText: true)`, ✕, `FilledButton` | Generator · Insert | Insert off on an empty series, the reason as its semantics hint |
| Preview | pinned in `chrome`, below | Preview · 7 lines | fixed height |
| *group 1* | | | |
| Before | `FormEntryRow`, `align_horizontal_left_rounded` | hint "Before" | `autocorrect: false`; Next moves to After |
| Middle | `FormChipRow(indented: false)` | Date · Number · Nothing | a tap keeps focus and keyboard |
| After | `FormEntryRow`, `align_horizontal_right_rounded` | hint "After" | Done |
| *group 2, no glyphs, `dividerIndentPlain`* | | | |
| Start | `FormPickerRow` (Date) or a typeable `FormStepperRow` (Number), one slot | Start · Today, else `yMMMEd` | off for Nothing |
| Step | typeable `FormStepperRow` in a slot | "Step in days / weeks / months / years"; "Step" for Number and Nothing | off for Nothing; min 1; `maxDigits` 4 |
| How many | typeable `FormStepperRow` | How many · 7 | `+` stops when (count + 1) × K passes the limit |
| Until | `FormPickerRow` | Until · Thu, Dec 31, 2026 | Date only, otherwise off with "–" |
| Each value | `FormStepperRow(valueInLabelNode: true)` | once / 3 times | `+` stops at the limit |
| *group 3* | | | |
| Reset | `FormActionRow`, `restart_alt_rounded` | Reset | off when all is at GT, the start is today and no until is set |
| More options | `FormActionRow.disclosure` | More options · More options · 3 changed · Fewer options | opens folded (GW); stays put, the groups appear below it |
| *"Step"* | | | |
| Step unit | `FormMenuRow`, `date_range_rounded` | Days / Weeks / Months / Years | Date only |
| Backwards | `FormSwitchRow`, `history_rounded` | Backwards | off for Nothing |
| Weekdays | `FormWeekdayRow` | caption below | on for Date with unit days only |
| *"Text"* | | | |
| Date format | `FormMenuRow`, `text_format_rounded` | value = the start day in that format | Date only; `valueTemplates` = every sample |
| Separator | `FormMenuRow`, `wrap_text_rounded` | the shortcut editor's seven choices | |
| Before / After the series | `FormEntryRow`, `vertical_align_top_rounded` / `_bottom_rounded` | as hints | |
| *"Counters"* | | | |
| Counter {c1}, {c2} | `FormMenuRow`, `exposure_plus_1_rounded` | None or the counter's name | off when the user has no counters |
| Operation {c1}, {c2} | `FormMenuRow`, `swap_vert_rounded` | Increment / Keep / Decrement | off while its counter is None |

**Heights that must not change.** Start and Step sit in a `FormCaptionSlot`
with every variant as a candidate (Start inside `FormIndentedRow`; Step with
all five labels and `widestLabel` = every unit label — without it the row
jumped 64 → 48 in de at 1.3 when the middle flipped). `widestValue`: `0000`
for Step and How many, `000000` for the number's Start, the limit's plural
for Each value. Until takes `valueTemplates` with a wide date.

**Until and How many.** With no day pinned, Until reads back the last
value's date. Picking a day pins it: How many shows the derived count and
Until's chevron becomes ✕ (`FormTrailingButton`). ✕, or How many's − or +,
returns to a count. The picker is bounded by Start; moving Start past Until,
or flipping Backwards, clears Until.

**Typed numbers.** An empty or 0 field keeps the last valid value and
restores it on blur; a count over the limit is cut in the preview and
clamped on blur.

**Preview.** Under the header, so it never moves. Outer padding 16 / 8;
`FormSectionLabel(text: Preview, trailing: count, singleLine: true)`; a card
of `rowGroup` fill, `groupRadius`, `groupInset` sides,
`descriptionCellPadding` above and below. Three lines at
`descriptionFontSize` / `descriptionLineHeight`, ink `onSurface` at
`MarkdownConstants.hintTextAlpha`: the first two lines and the last (GV),
one line each with an end ellipsis. A gutter holds the line's number —
`counterSize`, tabular, right-aligned, `onSurfaceVariant`, as wide as the
limit's digits; a series text's line has none. A separator without a line
break shows the joined text over three lines, no gutter, and "60 items" for
"lines". "100 lines · limit" only when the series was really cut. Empty: a
centred `FormCaption` of at most two lines, Insert off. The preview's text
scale is clamped at 1.4 (DJ). The header draws no hairline;
`FormHeaderHairline` goes under the preview. One semantics node: "Preview,
7 lines", then the lines shown. New `FormMetrics`: `generatorPreviewLines`
3, `generatorPreviewMaxTextScale` 1.4, `generatorPreviewGutterGap` 10,
`generatorPinnedMinBody` (64 flat until G4; since then a function of the
text scale, 84 dp at 1.0 and 124 at 2.0). **Unpin rule:** when pinning would leave the
scroll area under `generatorPinnedMinBody` (landscape with the keyboard
up), the preview becomes the first scrolling child.

**Edge spaces and tokens in the four text fields** (DD). Leading and
trailing spaces are underlined in `primary`, thickness 2, from the
controller's `buildTextSpan`. Flutter paints no decoration on a trailing
ordinary space: the span draws `\u00A0` of the same length with
`semanticsLabel: ' '`, and the field's value keeps ordinary spaces. The IME's
composing underline stays. A token that will resolve wears `primary`; an
unbound one stays plain.

**The strip above the keyboard** (DI, GX). Shown only while one of the four
text fields has the focus, inside a `TextFieldTapRegion` so a tap keeps it:
a `rowDivider` hairline over a horizontal scroller of `FormChip`s — the
markers `- [ ]`, `-`, `{n}.` (`1.` until HK; they write `- [ ] `, `- ` and `{n}. `; enabled
in Before only), then `No. {n}` · `Copy {k}` · `Counter 1 {c1}` ·
`Counter 2 {c2}` (a bound counter shows its own name, `singleLine`). A tap
replaces the selection at the caret. `{n}` and `{k}` are off in the series
fields, an unbound counter is off. While shown, the strip carries the
bottom clearance; otherwise the scroll padding does.

**Weekdays.** `_WeekdayRow` / `_WeekdayCell` move from
`event_repeat_sheet.dart` into `form_rows/` as `FormWeekdayRow`, gaining a
disabled state and a caption; geometry unchanged (40 dp circles in 64 dp
cells — seven 48 dp-wide targets do not fit 360). Caption in a
`FormCaptionSlot`: "Every day", the list of days, or "Only with a step in
days" when off. Turning the last day off is allowed as on the Repeat sheet:
the error caption `weeklyDaysHint`, Insert off; the sheet keeps its own set
and writes back all seven if it closes empty.

**More options.** `FormActionRow.disclosure` gains `labelIndent`
(default `dividerIndentTitle`); the sheet passes `dividerIndentGlyph` so the
label lines up under Reset's.

**Reset** (DF). Drops focus, returns everything to GT with the start and
until, then `CustomSnackbar.showWithAction(overSheet: true)` "Generator
reset" with Undo, which restores the whole draft.

**The limit's row** (DL). A foldable Generator section with the bolt
between Utility buttons and Shortcuts on the Markdown settings page, in
that page's section shape with its own fold key; one row in
`_moneyValueRow`'s shape (renamed, it is no longer money's alone): "Generator
limit", "The most lines one insert writes", "100 lines"; a tap opens
`showFormMenu` with the six choices.

**Strings** (new, en): Generator · Insert · Preview · {count} lines ·
{count} items · {count} · limit · Before · After · Date · Number · Nothing ·
Start · Step · Step in days / weeks / months / years · How many · Until ·
Back to a count · Each value · once / {count} times · Less / More · More
options · More options · {count} changed · Fewer options · Step unit · Days /
Weeks / Months / Years · Backwards · Every day · Only with a step in days ·
Date format · Before the series · After the series · Counter {token} ·
Operation {token} · None · Text · No. {token} · Copy {token} · Counter 1 / 2
{token} · No date falls on the chosen weekdays · Generator reset · Generator
limit · The most lines one insert writes. Reused: `today`, `reset`, `undo`,
`cancel`, `counters`, `separator` and its choices, `counterOp*`,
`weeklyDaysHint`. A token reaches an ARB string as a parameter, never as
literal braces.

**Semantics ids.** `generator-close`, `-insert`, `-preview`; `-before`,
`-after`, `-before-series`, `-after-series`; `-middle-date` / `-number` /
`-none`; `-start`, `-number-start`, `-step`, `-count`, `-each` (each stepper
also `-less` / `-more`), `-until`, `-until-clear`; `-reset`, `-more`;
`-unit`, `-unit-<name>`, `-backwards`, `-weekday-<1..7>`, `-format`,
`-format-<i>`, `-separator`, `-separator-<name>`; `-counter-<1|2>`,
`-counter-op-<1|2>`; `-token-<n|k|c1|c2>`, `-marker-<task|bullet|number>`;
on the settings page `markdown-generator-limit`,
`markdown-generator-limit-<n>`.

**After the sheet's two reviews** (2026-12-25; the lead's readings):

- The strip is not shown when no chip is live for the focused field, nor
  when the scroll area would stay under `generatorPinnedMinBody` with the
  preview already unpinned (landscape: the typed field was half hidden). On
  a focus change it scrolls to its first live chip. A chip is at least
  `chipTapTarget` wide; a counter's name is cut at a maximum width and its
  token kept.
- The preview's three rows stay the first two and the last of what will be
  written, series texts included. Not taken: generated lines only, which
  shows the step better — the sheet remembers a series text from last time,
  and the preview is where a stale one is seen before Insert.
- A count the limit cut is drawn in `error`: with a pinned Until the row
  still names the day asked for.
- A stepper's buttons carry their row's name ("Less, How many"); the title
  is a heading.
- Every action first commits a half-typed number, and any change that can
  move the bound refits count × K to the limit — not only a blur.
- A field that is about to be folded away or disabled gives up the focus
  first; otherwise the focus fell back to Before with the keyboard up.
- Folding More options from a scrolled position moves its row, because the
  content shrinks. Accepted.
- Nothing as the middle with both texts empty inserts blank lines. Kept.

**Line breaks and the bar** (HA–HH, slice G4).

- *Fields.* `FormEntryRow` gains `maxLines` (1 by default); the four fields
  pass `FormMetrics.generatorTextMaxLines` (4) with the multiline keyboard
  and the newline action. The row keeps its one-line height until a second
  line exists. The space marks stay on the whole text's two edges.
- *Series.* A value may hold line breaks; counts are unchanged (HE).
  Placement's own-lines test is "the separator breaks lines, or the series
  holds a line break" (HF).
- *Preview.* Wherever it draws generated text, a line break is the mark:
  `Icons.keyboard_return_rounded` as a text span in the icon's own font (a
  `↵` character is the system font's to draw or not), `onSurfaceVariant`,
  a space either side; a screen reader hears the existing `newLine` word.
  Three rows, one line each, as before.
- *The dock.* While one of the four text fields has the focus: the strip
  (when a chip is live), then the bar (when the host handed shortcuts), in
  one `TextFieldTapRegion`, one `rowDivider` hairline above the first row
  and none between; the bar on the sheet's own ground (`showBackground:
  false`, `fadeGround` the sheet's ground), configured as the shortcut
  editor's. The dock carries the bottom clearance. When both rows would
  leave the scroll area under `generatorPinnedMinBody`, the bar goes first,
  then the strip; the preview's unpin rule counts the dock.
- *A tap on the bar* goes through one function shared with the shortcut
  editor (the wrap, the date as today's text, the heading's hashes) on the
  focused field, which keeps the focus.
- The host hands the sheet the shortcuts its own bar shows; the sheet reads
  no bloc.
- After its two reviews: the floor under which the preview unpins follows
  the text scale (a one-line text row, one more line and the edge), never
  the typed line count — at 64 dp flat a four-line field showed two lines
  on 360 × 780; the strip fades at its edges as the bar does; a bar without
  utility buttons draws no trailing divider; a pasted `\r\n` or `\r`
  arrives as `\n`.

**For the design review and the device.** Re-render: rest, the keyboard in
Before and in After, the three middles, empty, cut, a pinned until, the
options open, landscape with the keyboard, `ro` at 1.3, `de` at 2.0 dark.
Device only: a keyboard taller than 300 dp, the composing underline beside
the space marks, the strip leaving when the keyboard turns to digits,
TalkBack on the preview, the Reset message over the last rows.

## 4. Must not change

- A stored profile is rewritten only to append the hidden button to a
  profile that lacks it (§3.4); one that holds it keeps its place and its
  visibility. The older seeded shortcuts keep their guards.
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
- What the shortcut editor's bar writes into its own Before and After
  fields: G4 moves that code into one shared function and changes three
  things on purpose — the heading level picked, a date's offset (HI), and a
  heading at offset 0, which threw. `MarkdownBar`'s constructor takes no new
  parameter.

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
| design | the `designer`'s exact spec, §3.6 | — |
| G2 | §3.5 and §3.6 the sheet, with `FormWeekdayRow`, the disclosure's indent, the metrics, the strings in en/de/ro, the semantics ids and the sheet's suite | nothing (no door yet) |
| G3 | §3.4 the button, the seeding and the route; the insert; the limit's row; their suites and a device flow | the feature |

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
- A batch counter operation, unless the device pass shows a wait (GP):
  the counts run one after another on the UI thread — 100 took 21 ms and
  2000 took 235 ms in a debug build on the desktop.
- The older seeded shortcuts (ghost, highlight, callout, money, colours)
  share the restore gap §3.4 closes for this button; changing them makes
  visible buttons reappear in a restored bar, which is the owner's call.
- Counters that finish loading while the sheet is open: the preview showed
  the tokens and the insert writes numbers.
- From G4's reviews: Enter continuing a list in the sheet's fields, as the
  shortcut editor's do; the strip's markers in After, which can now start a
  line (the bar's buttons work there); a preview row cut ahead of the value
  that changes, not at its end — a long or many-line Before makes the three
  rows read alike; the line-break mark's height and TalkBack's reading of
  the `-` chip, on a device.
- GJ with the caret inside a word: the line is split there (`Σ 827.50 ba`,
  the series, then `lance` — the device pass at text 2.0, where the tap
  landed mid-word). It is the letter of the owner's choice and one undo
  away; the other reading, the series after the caret's whole line, is the
  owner's call.
- From the sheet's reviews, each in a shared widget or needing a device
  first: a minimum gap between a stacking header's title and its action (in
  `de` at 2.0 "Generator" ends 5 dp from "Einfügen";
  `_RenderStackingHeader._arrange`); the selected `FormChip`'s fill at
  1.2:1 on the light card; a live region on the line count, once TalkBack
  has been heard on it; a counter whose value cannot be read previews as
  its token while Insert may still count it.
