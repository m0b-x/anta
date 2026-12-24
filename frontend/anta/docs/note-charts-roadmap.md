# Note charts — design record (2026-12-13)

**Status: DONE #2.** Branch `feature/2-note-charts`, code through `49fcfb7f`. A last review before the merge (2026-12-14: five readers over `main..HEAD`, one of them `fable-max` on storage, backup and sync) found no blocker; its eight fixes are `49fcfb7f` — `dart analyze lib test` clean, the whole suite **23,572 passing, 21 skipped, 0 failures** — what it left is in §9, and what it found about the deploy is §10's first line. Before it, through `1f0883ef`: S1 to S8 built, each slice reviewed and its fixes committed on top, and the final visual and code review (the owner named `fable-max`) answered in `1f0883ef` — its verdict was ship for the code and ship after two fixes for the look, BM and BN. On that head: `dart analyze lib test` clean, the whole suite **23,565 passing, 21 skipped, 0 failures** in the seven chunks, and the device pass green on the app built from it (§8). The design was delegated: "I accept the lettered defaults in advance" (owner, 2026-12-13), so L1–L30 in `docs/note-charts-specs/` and AP–BQ here stand without a yes. The rules and the indexes are written but **not deployed** (§10). Session A, the data half — S1: `a03bfe79`, its review's fixes `26874088`. S2: `d3f335e3`, its review's fixes `bc0e54ae`. S3: `177c2581` (schema **v61**), its review's fixes `c376d4c4` — the rules and the indexes are written but **not deployed** (§10). S4: `e9cefc86`, its review's fixes `08e6094c`. The whole suite at S4's head: **23,188 passing, 21 skipped, 0 failures** in the seven chunks, plus `+189` for the tagged Firestore rules suite. The spec was reviewed adversarially on 2026-12-13 before any slice; §4 is the text after that review, and U, V and W are the decisions it added; X onward are the readings session A took where §4 was silent or not buildable as written.

Asked for by the owner on 2026-12-13: "an analytics module for notes, where I have a document where I define my weight each day (sometimes I can't weigh myself because I'm on business trips) … create some sort of charts from my notes in a way that I desire, I will test how the values would look … of good quality and performant … open the side bar and open an analytic navigator, or maybe even select a note and say create analytics." And, on the answers: "do we need a custom painter? If so, think of the performance ahead."

Decisions A–E are the owner's answers of that day. Every other lettered decision is the lead's default; each names the option not taken, so it can be overturned in one line.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec (§4.1 the model, §4.2 storage, backup and sync, §4.3 a date in the text, §4.4 a value in the text, §4.5 from values to a series, §4.6 the data path, §4.7 the chart and its painter, §4.8 the surfaces, §4.9 words, §4.10 limits) · §5 Must not change · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred · §10 For the owner · §11 Date formats and what a value leaves out (issue #4) · §12 A custom timeframe (issue #6) · §13 Values after today (issue #12) · §14 Buckets and bars (issue #14) · §15 The view a chart was left on, and a review of the whole · §16 A clean-up pass (issue #16) · §17 Negative numbers, a leading decimal mark and reference lines (issue #18) · §18 Trend, average, median and low/high lines (issue #20) · §19 A polish of the plot's look (issue #22)

## 1. How to run this

Two sessions, each with a place to stop halfway. Nothing is left to decide in the first; the second holds the owner's yes on the look.

| Session | Its own model | Slices (§7) | Agents it spawns |
| --- | --- | --- | --- |
| **A — the data half** | Opus 5.5 at `high` | S1 → S2 → S3 → S4 | per slice one `implementer` (Opus 5.5, `high`), then one `reviewer` (Opus 5.5, `high`) on its commit |
| **B — the visible half** | Fable 5.2 at `high` | the look → S5 → S6 → S7 → S8 | the `designer` (Opus 5.5, `high`) once; per slice one `implementer` and one `reviewer` as in A, plus the `design-reviewer` (Opus 5.5, `medium`) on the built surface; the `qa-runner` (Sonnet 5.5) for S8's pass; the `docs-writer` (Sonnet 5.5) to place S8's text |

- **A session leads and does not build.** Each slice runs in its implementer's own context, so the session carries only briefs, reports and commits — which is what lets four slices share one session. A brief is the slice's row in §7, the parts of §4 it names, §3 and §5, and §6's lines for it; an `explorer` (Haiku 5.5) takes any lookup that spans files.
- **Why the models differ.** A has no decision left, so Opus leads it at half Fable's price; when a rule of §4 turns out not to be buildable as written, it stops at the slice boundary with the question in the status line instead of deciding. B has the designer's lettered defaults, the owner's yes and the design-reviewer's findings to judge, which is the Fable lead's work.
- **Where a session may stop.** After any slice: the commit and the status line carry the state. The natural halves are A1 (S1 and S2, pure Dart) and A2 (S3 and S4); B1 (the look and S5) and B2 (S6 to S8). S5 needs only S1, so B1 may run before A2.
- **To start one**: "Session A (or B) of `docs/note-charts-roadmap.md`, issue #2", on the branch `feature/2-note-charts`.
- `fable-max` runs nothing here unless the owner names it for the closing review. When an allowance runs low, `delegation` ("When an allowance runs out") says what takes a model's place.

Skills: `anta-context` and `flutter-principles` for every slice; `markdown-engine` for S2 (it reads through the engine's grammars, never a scanner of its own); `drift-migrations` and `l10n` for S3; `ui-language`, `l10n` and `verify` from S5 on; `qa-emulator` for S8. Read §3 and §5 before any slice, then the slice's row in §7 and the parts of §4 it names. Every slice is committed and pushed on the branch with its gate green — the implementer runs it, and the lead does not run it again on the same tree; a review's fixes are a commit of their own.

## 2. Why

A note already holds the series — a line a day, written in the middle of something else — and nothing reads it back as a shape. The calendar's Report and the checks answer for events; the owner's answer of 2026-11-03 kept notes out of them on purpose. A chart is the notes' own reader: a small saved definition of which notes to read, how a value is found on a line and how it is drawn. The note stays the only place the data lives, so a correction is an edit to the note, and a day without a line is simply a gap.

## 3. Decisions

| | Decision | Not taken |
| --- | --- | --- |
| **A** (owner) | A chart reads **several notes picked by hand** and may draw **several values** (series) at once. | One note per chart; a whole folder. |
| **B** (owner) | A value's date is the date on **its own line, else the nearest date above it** (§4.3; V says how far a date above reaches). | Own line only. |
| **C** (owner) | **The task box is ignored**: checked or not, a line with a date and a value is a point. The box stays the writer's own mark; a pattern (§4.4) may require it when it should identify a line. | Only checked lines count. |
| **D** (owner) | **Every date format the app can write is read, and a date needs its year** (§4.3). | One fixed format; a year guessed from context. |
| **E** (owner) | The chart draws the measured points, a **7-day average** and an optional **goal line**, with latest, change, low, high and average beside it. | Points and line only. |
| F | The destination is called **Charts** and sits in the drawer's Notes group under Counters. | "Analytics" — the Report already owns that word for the calendar. |
| G | **No chart package**: the chart is the app's own `CustomPainter`, as the Report's are (§4.7). | A chart package: it would own the paint path (§4.7's six rules are not ours to keep), draw its own text outside the app's text scale and semantics, and tie every chart to its release notes. It earns its place only if many chart kinds or free zoom are wanted quickly; T keeps that swap to one widget. |
| H | **Nothing but the definition is stored.** Points are read from the notes' text when a chart opens and remembered in memory until a note changes (§4.6). | A table of values: a second copy of the note that can disagree with it, and a migration for data that is cheap to read. |
| I | **Every series of a chart reads every note of the chart.** A series that names a subset is a later payload version (§4.1). | Notes per series: a second picker in the setup for a case nobody has asked for. |
| J | **One value axis per chart.** Series on different scales (kg and %) belong in two charts. | A second axis: two scales on one plot invite reading crossings that mean nothing. |
| K | **A day with several values folds by the series' own rule** — last (default), average, highest, lowest or total. Every match on a line is a value. | The checks' fixed sum: `80kg x 5, 85kg x 3` is not 165 kg. |
| L | **`03/04/2026` and `03-04-2026` are day first unless the chart says month first; a dotted date is always day first.** One order per chart: its notes are read alike. A date whose parts allow only one reading is read that way regardless. | Guessing from the locale: the note outlives the language setting. An order per note. |
| M | **A partner's shared note is never a source**, and a chart is its owner's alone. | Charting shared notes: the app-wide rule is that a partner's rows reach no report. |
| N | **The Charts list reads no note.** A row is the chart's name and what it reads. | The latest value on every row: it would read every chart's notes to draw a list. |
| O | **The range is chosen by chips (1M · 3M · 6M · 1Y · All) and a day is read by a tap or a horizontal drag on the plot.** No pinch, no pan. | Free zoom: the costly part of a chart, for a question the chips answer. |
| P | **The chart is not drawn inside the note.** | A chart block in the text: the live editor keeps every code unit in place, and a widget in the text is an engine change. |
| Q | **The table is born synced**: created and bound in one slice, so no row ever needs a queue step (§4.2). | The checks' two steps (v59, then v60). |
| R | **What is persisted is named for charts, not for notes** (owner's question of 2026-12-13, "is this enough for scalable charts"): the table `charts`, the backup key `charts`, and a `source` in the payload whose `type` is `notes` today. A chart fed by counters, money or the calendar later is a new source type, not a new table, binding and rules deploy. | A table and a key named for notes: a synced table's name is the one thing that cannot be changed cheaply later. |
| S | **The payload names the chart's `kind`**, `line` today. Bars or a scatter later are a new kind and a new geometry builder; an older build lists such a chart as "made by a newer version" by the rule it already has. | An implied line: the first second kind would need a payload version. |
| T | **The plot is a kit that knows nothing of notes** (§4.7): it takes `ChartSeriesData` and options, and nothing outside it knows how it draws. The notes are its first producer. | A plot written against the note reader's types: every later source, and any later package, would mean rewriting it. |
| U | **A number is the checks' number, grouping included**: `10,000` is ten thousand in a check and in a chart, so `92.500` is ninety-two thousand five hundred in both. The setup's preview is where that shows. | The review's "a lone `.ddd` is a decimal": it would make `10,000 steps` ten, and one text would read two ways in one app. |
| V | **A date above reaches only as far as its block** (the review's footer case: `Scale: accuracy 0.1kg` under the log became the last day's weight). A heading's date covers its section; any other line's date covers the lines under it up to the next blank line (§4.3). | A date that runs to the end of the note. |
| W | **A value dated after today is not drawn**; the preview counts it. A chart shows what was measured. *Replaced by CH (§13): it is drawn, and the facts keep to what was measured.* | Drawing planned values: a plan line would become "latest". |
| X (S1) | **The row stamps stay out of `SavedChart`**, which carries `id`, `name`, `sortOrder`, `createdAt` and the payload — `updatedAt`, the CRDT block, `deletedAt` and `ownerId` are the table's and the DAO's, as on the twin `CalendarCheck`. §4.1's "the row stamps" is read that way. | All eight on the model: every in-memory draft would carry a clock it cannot stamp. |
| Y (S1) | **§4.1's refusal list is closed.** A wrong-typed `average`, `monthFirst`, series `name` or `colour` falls back to its default, and a blank note id is dropped as a duplicate is — the reason the list tolerates an unknown `range` ("it is only a view") covers these too. `v`, `kind`, source `type`, `mode`, `fold`, `key`, the ids' type and the series list refuse exactly as written. | Refusing them: a whole chart lost to one cosmetic field. |
| Z (S1) | **The codec keeps "never written back" itself**: `encodePayload` throws a `StateError` on an unreadable chart, and asserts the series and note bounds in debug only. | Throwing on the bounds too: in release a crash on save is worse than a row that lists as made by a newer version, and S7's setup is where a user meets the limits. |
| AA (S1) | **With one value in the range, low, high and average are that value and only `change` reads "—".** §4.5's "the rest read '—'" is read as the fields a single value cannot answer. | Nulling all four: a page showing "—" beside a value it is already drawing. |
| AB (S1) | **The distance to the goal is `latest − goal`**, positive above it. | `goal − latest`: it reads backwards for a line already over the goal. |
| AC (S1) | **The fold's order ends in the reading's own order.** Two matches on one line (K's `80kg x 5, 85kg x 3`) tie on note, day and line, and `List.sort` is not stable, so a reading's index inside its note is the last term — without it `last` answers 80 or 85 by luck. `highest` and `lowest` credit the earliest line holding the extreme. | Leaving the tie to the sort: the reviewer's probe reordered 13 of 200 ties. |
| AD (S1) | **The payload's `average` decodes to false when absent**, and the create path seeds a new chart `true` (E). | Decoding an absent flag as true: a stored chart would change its look when a later build adds the field. |
| AE (S2) | **A block date is opened and ended only on a line the reader reads**; the heading slots move on every line, so a fence is transparent to a block date both ways. Without it a log line shown inside a fence, or a `date:` property in front matter, dated the first real value after it — an invented point. | Letting a fence end a block, which needs a rule §4.3 does not state. |
| AF (S2) | **A date the note does not show as text dates nothing**: on a line that holds `%%`, `~~` or a backtick the dates are read off the blanked line, so `~~13.12.2026~~ 92.5kg` is undated. §4.4 blanks those spans for a value; the reason covers a date as much. A skipped line is literal and is not tokenized at all. | Scanning dates on the folded line, where a struck date still dated the line. |
| AG (S2) | **Pattern mode reads what a check reads**: accents folded, case kept, the same cut and the same blanking, with the fully folded line as the fallback where the two ever differ in length. (`CheckPattern` folds case itself, so this is the invariant written down, not a change of behaviour.) Label mode keeps the fully folded line and stays case-insensitive. | A chart pattern reading a lower-cased line: one expression would read two ways in one app. |
| AH (S2) | **Every match on a read line is a value of that line's day** (K): `13.12.2026 92.5kg (06.12.2026: 93.1kg)` gives two values, both on the 13th — the blanking only stops the second date lending a day or its digits. A line that held a value but no date is scanned and counted for the preview's count line. | Dropping a match that follows a second date, a rule nothing states; skipping a dateless line, which makes its count unknowable. |
| AI (S2) | **A spent pattern stops its own series**, keeping the readings it had, and leaves the chart's other series reading. | Stopping every series: one series' budget says nothing about another's. |
| AJ (S2) | **The `lineScanMaxChars` cut never splits a number** — a trailing partial run of digits is dropped, since a truncated `92.5` would read as a point of 92. A date past the cut is simply not seen. And **a named month needs no comma** (`December 13 2026`, `13 dec 2026`), a short name's `.` being optional on either side: the app writes the comma, a hand-typed line often does not. | Cutting blind; reading only the twelve formats' own punctuation. |
| AK (S3) | **`ChartDao` gains `rewriteLive`**, which §4.2's member list omits: a save's refusals have to be taken **inside** the write's transaction, as the twin's `_rewrite` does. Read first and write after, and a tombstone pulled in between is resurrected by `upsertChart` (which resurrects by design, for create, import and merge) — the partner's delete undone, a newer-build payload flattened, the position written from a stale read. | A `resurrect:` flag on `upsertChart`: the twin already has the shape, and a second way of writing a row is what would drift. |
| AL (S3) | **A new synced table needs its `data` field-override exemption in `firestore.indexes.json`** — `firestore_indexes_test` pins that file to the binding registry, and Firestore would otherwise index every subfield of the payload. So the owner's deploy for S3 is `--only firestore:rules,firestore:indexes` (§10). | Leaving it to the rules alone: the gate refuses it, and the cost would land on the Spark ceiling. |
| AM (S4) | **`ChartBloc` takes `ChartDataService.getInstance` as a provider and re-resolves before every read**, re-subscribing when the reader is another object. A bloc that cached the instance kept a retired reader after a database switch: its data was still right, but `notesChanged` was closed, so the open page silently stopped refreshing. S6 wires `data: ChartDataService.getInstance`. | Resolving once per bloc: the page outlives the switch, the stream does not. |
| AN (S4) | **A redefine re-reads only when a series' `mode`, `key` or `fold` changed**, compared field by field. `listEquals` over `ChartSeries` would re-read on a goal or a colour edit too (both are in its equality), and `List != List` is identity, so every edit re-read the notes with a loading flash. A new fold needs new numbers but no scan — the remembered readings give it. | `listEquals`, or the identity compare S4 shipped with. |
| AO (S4) | **"Route current and app resumed" lives in `ChartBloc`, not in the service** (`inFront`): the service debounces a note change and announces the ids that moved; the bloc marks itself stale and reads when the page says it is in front. One pass per (chart, day, readers' key, note ids, folds) is shared, so the page and the setup's preview never read the same notes twice. | A registry of live charts inside the service, which would give it route knowledge. |
| AP (B) | **The look stands on the owner's yes given in advance** (2026-12-13: "the design is yours: I accept the lettered defaults in advance"), and `fable-max`, named by him, drew it in the designer's place and reads the built feature at the end. Its decisions are **L1–L30 in `docs/note-charts-specs/`** (`plot.md`, `pages.md`, `sheets.md`, with `mock.html`), each with the option not taken; **L4, L5, L13 and L30 amend §4.7** and L10 supersedes AB (AR). | The `designer` agent and a wait for the yes, as §1 and §7 say. |
| AQ (B) | **The look, S5 and S7's two sheets were built beside session A**, in a worktree on S1 and S2 alone, their data handed in through three injected seams; the pages and the doors followed S4. So the sheets came before S6. | Waiting for A to end: nothing in the plot or the sheets needs storage or the data path. |
| AR (B) | **"To goal" is `goal − latest`** (L10): 92.5 against a goal of 90 reads −2.5, the way still to go, never coloured. Supersedes AB. | AB's `latest − goal`, which reads as a surplus beside the word "to". |
| AS (B) | **A gap is measured against the series' own rhythm** (L4): a spacing over `max(gapDays 7, 3 × the median spacing)` that is at least 4 dp wide is bridged by a dashed line; the median is taken once per data. | §4.7's fixed 7 days: a weekly weigh-in would be nothing but gaps. |
| AT (B) | **A goal is typed as a value is** (U's grammar: no sign, 15 characters at most). | `double.tryParse`, which takes `1e5`, `NaN` and a minus no reading can have. |
| AU (B) | **Save on a new chart waits for a name and one value**, disabled in place with a spoken reason. | An enabled Save that answers with a message. |
| AV (B) | **A pattern that runs out says so in the chart's own words** (`chartPatternRanOut`) and does not hold the value's Done. | The checks' "too big" line, which names a calendar. |
| AW (B) | **A value that is not finite is never a point**: a run of 400 digits is dropped where the note is read, and a day whose total overflows is left out of the series. | Letting the plot survive it alone (it does that too): the facts and the Values list would still show ∞. |
| AX (B) | **`test/widgets/charts/` is gone**: the plot's suites sit in `test/widgets/`, because `verify` §3's chunks list `test/widgets/*_test.dart` and a subfolder would never be run by the gate. | A new chunk in `verify` for one folder. |
| AY (B) | **A chart's page owns its `ChartBloc` and a `ChartsBloc` of its own** and never reads one from the context: it opens from the list, from a note's door and from a launch restore, with or without the list beneath. It follows the store — it leaves when its chart is no longer listed, and redraws when the listed chart differs. | The check detail's way, the list's bloc handed down: a chart restored at launch would have no list to take it from. |
| AZ (B) | **`ChartService.changes`** (static, as the vocabularies') fires when a list is published, and `ChartsBloc` relists on it; `ChartSetupFlow` (`lib/controllers/`) is the one supplier of the sheets' three seams, through `ChartDataService.noteEntries` and `.preview` — where a partner's note is "not found" (M) and a preview shares the page's pass (AO). | Firing by hand at each write; seams built per caller. |
| BA (B) | **A range chip is a view, never a write**: the opening range is set in the setup. | Remembering the last chip: a write and a sync per tap. |
| BB (B) | **A Values row opens its note, not its line** (§9), and the row keeps the line it came from for the day the editor can. | Waiting for a line jump. |
| BC (B) | **A chart just made opens at once**, from the list's add and from a note's door. | Staying on the list: he made it to look at it. |
| BD (B) | **A chart that is not in front reads nothing, at birth included**: a launch restore builds a chart's page under one of its notes, and that page reads when the note is popped. A range chip moves in the frame it was picked, beside the read queue, and a running read lands on the chip picked last. | Reading as the page is built (§5's typing path); a chip waiting behind a read. |
| BE (B) | **A plotted value is under 1e15 in size** (`ChartLimits.valueMaxMagnitude`); the reader drops the rest, and a mean that would overflow divides first. | Any finite number: one absurd line made a day's total infinite and the facts wrong. |
| BF (B) | **Several series' facts are one aligned table** — name, Change, Low, High, Average, "To goal" under its series — where the widest name fits beside the numbers, and a line of facts per series where it does not (German at 200 %). A Values row names only the series measured that day. Amends L22. | A sentence per series at every scale; a dash per series not measured. |
| BG (B) | **A chart that leaves the store takes its page and the sheets over it**; a page above it (a note opened from Values) stays, and the chart's route is removed beneath it. | `popUntil`: it would close the note he is reading. |
| BH (B) | **A reorder deals the named rows the positions they already hold**, so only a row whose position changes is written and a row not named keeps its place; the event names the chart it moves and is refused when the list changed under it. | Renumbering from zero, the Vocabularies' way (§9): every row after a gap rewritten, each a row another device's edit can lose to. |
| BI (B) | **A note's Chart door asks whether the note is the person's own before anything opens** (`ChartDataService.noteEntries`), and the editor's action returns on a stored row that turns out to be the partner's (M). | Trusting the flag the page was built with. |
| BJ (B) | **The plot's messages are short fixed words** ("Notes missing", "Couldn't read the notes"), pinned uncut in German and Romanian at 200 %; the notices under the card say which notes. | The notices' labels joined into the title: cut at 200 %. |
| BK (B) | **Two primitives grew for it**: `FormChip.minWidth` (a range chip is 48 dp wide, "1Y" measured 45) and `FormPickerRow.captionSpan` / `FormCaption.span` (a Values row's names in caption ink, its numbers in `onSurface`). `showRowActionSheet` is content-tall under the 0.92 clamp: Chart made a note's sheet six actions and Delete fell off a 360 × 780 screen. | Chips and a sheet of the page's own. |
| BL (B) | **Left as they are, on purpose**: a chart is "in front" by its route alone — a sheet over it does not pause it; the gap's bridge at alpha 0.55 is under 3:1 in light, its dash being the cue; the Chart action on a note never saved says "Note not found", as Share and Move do. | A route-and-sheet visibility model; a heavier bridge that reads as data. |
| BM (B) | **A short date row's first label names its month** where it is a day of the month — "Nov 15 · 22 · Dec · 8" (`SeriesPlotWords.monthDay`, `MMMd`). | Day numbers alone until the next 1st: the final review read "15 22 Dec 8" as two days in no month. |
| BN (B) | **An All range starts at least `ChartLimits.allRangeMinDays` (13) before today**, so a first value days old stands inside the plot, over a date row that names something; the facts still count from the first value. | Starting at the first value: a lone dot on the plot's leading edge. |
| BO (B) | **Where nothing drawn is below zero the axis stops at zero**, and it widens upward; **no gridline is finer than the last decimal a value is shown to** — 0.01, in whole steps there. | The symmetric pad: a line named "−0.5" under a first value of 0.1. Steps to any power of ten: three lines that all print "92.5". |
| BP (B) | **After a database switch a chart in front reads again** through the new reader; a covered one is marked and reads when it is in front. | Waiting for the new database's first note change with the other database's values drawn. |
| BQ (B) | **Kept from the final review, on purpose**: one value shows a dash for each fact (a fact needs two); a reorder refused because the list changed says the save message, which is why the drag did not stick; a series' facts line keeps each entry whole ("To goal −1"), the value sheet's count line does not — under its line cap a held entry could be cut. | A lone value's own number repeated four times; a silent refusal; held entries everywhere. |

## 4. The spec

### 4.1 The model

`SavedChart` (`lib/models/saved_chart.dart`, `Equatable`): `id`, `name`, `sortOrder`, the row stamps, and the payload below. `ChartSource` is sealed with one member, `NotesChartSource` (`noteIds`, `monthFirst`) (R). `ChartSeries`: `name`, `mode` (`label` | `pattern`), `key`, `fold` (`last` | `average` | `highest` | `lowest` | `total`), `goal` (`num?`), `colour` (a slot index 0–3, §4.7).

The payload (`SavedChart.encodePayload`), version 1:

```json
{"v":1,"kind":"line","source":{"type":"notes","ids":["<noteId>","<noteId>"],"monthFirst":false},
 "range":"m3","average":true,
 "series":[{"name":"Weight","mode":"label","key":"kg","fold":"last","goal":85,"colour":0}]}
```

`fromRow` never throws. A payload that does not parse, a `v` above 1, an unknown `kind`, source `type`, `mode` or `fold`, no series, more than `maxSeries` or more than `maxNotes` decodes as `isReadable = false`: the row is listed as "made by a newer version", is never read or written back, and can only be deleted — the checks' rule (`calendar-checks-roadmap.md` §4.2). **A field a later build adds bumps `v` whenever this build would drop it on a save**; a series that names its own notes (I) is such a field. What is tolerated instead of refused: an unknown `range` opens on the default (it is only a view), a `colour` outside 0–3 is taken modulo 4, duplicate ids are read once, and no ids at all is a readable chart whose page asks for a note. `range` is the range a chart opens on; a chip tapped on the page changes the session's view and writes nothing.

### 4.2 Storage, backup and sync

`charts`, created by **v61** (`CREATE TABLE IF NOT EXISTS`, frozen SQL) and by `onCreate`: `id` TEXT PK · `name` TEXT '' · `payload` TEXT · `sort_order` INTEGER 0 · `created_at` · `updated_at` · `hlc_timestamp` TEXT · `device_id` TEXT · `version` INTEGER 1 · `is_deleted` INTEGER 0 · `deleted_at` · `owner_id` TEXT NULL — `calendar_checks` without `enabled` and `notifies`. No index.

`ChartDao` is `CalendarCheckDao` member for member, less the notifying ones (`getAll`, `upsertChart`, `softDeleteById`, `nextSortOrder`, `importAll`, `deleteAll`, `getByIdsIncludingDeleted`, `mergeRemoteChart`), stamping through `stampLocal` from its first commit. `ChartService` is `CalendarCheckService`'s twin: lazy `getInstance()`, the `DatabaseLifecycle` reset, serialized writes, `create` refusing past `maxCharts`, an unchanged save writing nothing.

**Backup**, key `charts` (absent → untouched). A restore gives every note a fresh id, so `ChartService.importData(data, noteIdMap:)` runs after the notes, as the counters' import does, and rewrites each chart's `source.ids` through the map, dropping an id the map does not hold; a payload this build cannot read is imported as it is. As `CalendarCheckDao.importAll` does: ids, audit times and order are the archive's; `hlc`, device and version are stamped fresh and the row is queued — a backup is not a sync channel.

**Sync**, in the same slice as the table (Q): `SyncedTable('charts')`; `ChartsBinding` appended to `syncTableBindings` and to the order `sync_tables_test.dart` pins, with a `SyncInvalidation` member of its own and its hook in `app_sync_apply_hooks.dart` reloading the service; `SyncHeldKind.ofTable` names the table, which adds its case to `syncHeldBackKind` in the three ARB files and its glyph on the sync page; `'charts'` in `firestore.rules`' `syncedTable()` with its cases in `test/firestore/rules_test.dart`. Never in `sharedTables`. Conflicts are the row's last write. An older build has no binding and never pulls the table.

### 4.3 A date in the text

`lib/utils/note_chart_dates.dart`, pure. **A line is folded once** (`normalizeForSearch`, which can change its length) **and every span below — dates, blanks, values — is a span of the folded line.**

**A date** is a real calendar day (its parts survive being built into a date and read back), 1970–2100, with a year (D). It touches no letter and no digit on either side, and no further separator-and-digit, so `192.168.1.10`, `v1.2.2026` and a rep scheme `10-10-10` hold none; a year-first date may be followed by `T` and a time.

- **Year first**: `2026-12-13`, also with `/` or `.`.
- **Numeric, four-digit year**: `13.12.2026`, `13/12/2026`, `13-12-2026`, one or two digits for day and month. The order is L's; when one reading is not a real day the other is taken.
- **Numeric, two-digit year**: with `/` only — `13/12/26`, the app's `d/M/yy` — read as 20yy.
- **Named month**: `13 December 2026`, `13. Dezember 2026`, `December 13, 2026`, `Dec 13, 2026`; long and short names in English, German and Romanian whatever the app's language is; a short name may end in `.`.

The app's own twelve formats (`shortcut_editor_page.dart`) are always written with English names, since the shortcut formats without a locale; the German and Romanian names are for dates typed by hand. A test formats one day with each of the twelve in each of the three languages and reads it back.

**Which date a line has** (B, V), in this order: its own, else the block date, else the heading date in force; with none, the line gives no point and the reading counts it (§4.8, the preview).

- **Its own date** is the first date on the line.
- **A heading date.** A heading that holds a date (`MarkdownLineShape.headingAt`) sets the slot of its level and clears the slots of deeper levels. A heading without a date clears the slot of its own level and of deeper levels, and no other: `### Squat` under `## 13.12.2026` leaves the day in force, and `## Notes` after it ends it. The heading date in force is the deepest slot that is set.
- **A block date.** A line that is not a heading and that its date opens — after its quote markers, then its list or task marker, then an optional weekday — sets the block date. It covers the lines that follow up to the next blank line, the next heading or the next such line. A weekday is skipped only when a whole date follows it, and may carry a `.` or a `,` (`mar.` is Tuesday and March in Romanian: the date is tried first).
- A date elsewhere on a line is that line's own and changes nothing below it.

### 4.4 A value in the text

`lib/utils/note_chart_reader.dart`, pure, one pass.

**Every line first moves the state, whatever is skipped afterwards**: the block state (`MarkdownChunker.blockStateAfter`; front matter by the chunker's own rule, its lines read lazily) and the date state of §4.3. A line inside a fence, a `%%` block or front matter gives nothing. Only then the skips: a value is looked for on a line that holds a digit and has a date, and in label mode holds the folded label; a line is read up to `ChartLimits.lineScanMaxChars`.

**What is blanked before the search.** Every date on the line, so a year is never a weight and `13.12.2026 92.5kg (06.12.2026: 93.1kg)` does not lend a second day's digits. And what the note does not show as text: on a line that holds `%%`, `~~` or a backtick, the spans `MarkdownInlineGrammar.tokenize` marks as comment, struck or code — never a scanner of its own — so `~~93.5kg~~ 92.5kg` reads 92.5.

**A number** is `CheckNumbers.numberSource` and `CheckNumbers.parse` (U): `92.5` and `92,5` alike, no sign (§9) — since §17 (DX, DY) a chart reads a sign and a leading full stop around it.

**Label mode** is the checks' (`calendar-checks-roadmap.md` §4.5), on the blanked line: the label then `:` `=` `-` `–` or white space then a number, or a number, optional white space, then the label — `92.5kg`, `:92.5 kg`, `kg: 92.5`.

**Pattern mode** is the owner's expression on the app's own non-backtracking matcher under its step budget per line, guarded by `CheckPattern.problemOf`. It reads the folded line with its dates in place, so a pattern may anchor on the date (`\d\d\.\d\d\.\d{4} :(\d+[.,]\d)`), and with the hidden spans blanked. The value is the first capture group that took part and holds a number, else the whole match; a value whose digits lie inside a date is dropped. A pattern that runs out on `patternRanOutLimit` lines stops the read with the checks' "too slow" problem.

**The chart reader shares no cache with the checks.** It never calls `CheckNumberReader` (one memo of 16,384 texts for all checks) and never compiles through `CheckPattern`'s `_programs` cache (200 programs, the checks' own). What becomes public for that — the label expression's builder and the uncached compile — is moved, not copied; a read compiles each series' matcher once.

The suite pins the readings a reader may not expect: `92.500kg` → 92500 (U), `bench 3x10 kg 60` → 10, `.5kg` → 5, `kg 1,2,3` → 1.2, `80kg x 5, 85kg x 3` → 80 and 85.

### 4.5 From values to a series

`lib/models/chart_series_data.dart`. A reading of one note for one series is a list of `(day, value, line)`, `line` being the line's index, never its text; a day is a whole number counted from the civil date, never from a `DateTime` difference (daylight saving). A day's values are ordered by the chart's note order, then by line, and folded by K — `last` is the last in that order. Values after today are left out (W). The result is **`ChartSeriesData`**: `Int32List days` ascending and `Float64List values`, one entry per day that has a value — typed lists, no object per point. This type, its average and its facts know nothing of notes (T): it is what any later source hands the plot. Its resolution is the day (§9).

Beside it, and outside it, the notes source keeps **where each day came from** — the note and the line of the value the fold picked (the day's last for `average` and `total`) — so that a row of Values can open its note.

Computed once with the data, never per range and never in paint:

- **The 7-day average** (E): at each day that has a value, the mean of the values of that day and the six before it (two pointers, O(n)). A stretch without values has no vertices, so the line crosses a trip without inventing days.
- **A range's facts**, by binary search on `days`. A range ends today and starts the same day one, three, six or twelve months back (the month's last day when that day does not exist); All starts at the first value. Latest (value and day), change (last − first value), low, high, average, and the distance to the goal when there is one. With one value, latest shows and the rest read "—"; with none the plot is its empty state.

### 4.6 The data path

`ChartDataService` (`lib/services/`, `DatabaseLifecycle`) is the one door to a chart's data: it switches on the chart's source and answers `ChartSeriesData` per series. For the notes source, the only one, it is the only reader:

- **Only on demand, and only for the page in front.** A note is read when a chart that names it is the current route or the setup's preview asks. Nothing runs at launch, on a save or on the typing path, and the Charts list reads nothing (N). `NoteRepository.noteChanges` only marks a chart stale: it refolds `AppConstants.ledgerRefoldDebounce` later if its route is current and the app resumed, else when it is next in front — a chart under the editor never re-reads a note being typed.
- **Which notes.** The rows first (`getNotesByIds`): a missing or deleted row is "Note not found"; a partner's (the share census, `isPartner(ownerId)`) is never read (M); a row whose text cannot be loaded yet is named by its title as not available. The chart draws from the rest.
- **One pass, no split.** The reader walks the text line by line by `indexOf('\n')` and makes a substring only of a line that passed the skips of §4.4. All series of a chart are read in the same pass.
- **Where it runs.** Through an injected runner of the shape of `BodyIndexScheduler.run`, so a test runs it inline (a widget test's clock never completes an `Isolate.run`). Texts totalling `ChartLimits.isolateThresholdChars` or more, and any read with a pattern among the values it scans, are read off the UI isolate, in one hop — the reader takes and returns plain values and builds its expressions inside. On the UI isolate, and as the fallback when the isolate fails, the pass is resumable and gives the turn back every `ChartLimits.readSliceBudget` (4 ms, the checks' slice), inside a note too since §16 (DP).
- **Remembered by content.** One `LruCache` entry per (note id, the text's length and hash, one value's reader key — its mode, key and phrases and the source's date format) holds that value's readings of the note, ordered by day; a pass scans a note only for the values not remembered (§16 DO — until then an entry held every series of a pass). The note's `hlcTimestamp` is not the key: it moves on a label or a move, and a merged body can arrive after its row. Content comes through `NoteRepository.loadContentForNotes`, so its weighted cache is the only copy of a text.

`ChartsBloc` (the list: load, create, rename, reorder, delete) and `ChartBloc` (one chart: its data per series, the range, loading and problem states) stay thin; states are `Equatable` and hold the typed data by reference, never spans or paths.

### 4.7 The chart and its painter

Yes, a custom painter (G), built as a small kit under `lib/widgets/charts/` (T): `SeriesPlot` (`series_plot.dart`) takes a list of `ChartSeriesData`, a range and options, and imports nothing of notes; its numbers are in `lib/constants/chart_metrics.dart`. A chart's `kind` (S) picks the geometry builder — one today, the line's — so a second kind adds a builder and leaves the layers, the cursor, the labels and the semantics as they are. The Report's charts are the precedent — every label laid out in `build`, the painter drawing shapes only. What keeps it fast is decided here, before the first line:

1. **Geometry apart from paint.** `SeriesPlotGeometry` (immutable) is built only when the data, the range, the plot's size or an option changes: per series one `Path` for its measured line, one `Float32List` of dot centres drawn with a single `drawRawPoints` (round cap), the average's `Path`, the goal's y and dash path, the grid's ys. `paint` strokes what it is handed and allocates nothing; `shouldRepaint` compares the geometry by identity and the inks by value, so a theme switch repaints and rebuilds nothing.
2. **Never more vertices than pixels can show.** A column is one logical pixel of the plot's width. When a range holds more days than columns, every path — the measured line and the average alike — keeps per column its first, lowest, highest and last value (min-max decimation, so a spike survives): at most four vertices a column, about 1,300 for ten years of daily values on a 330 dp plot, not 3,650. Dots are dropped once their spacing falls under `minDotSpacing`; the measured values are then drawn as their own thin line under the average, so what was measured never leaves the plot.
3. **The range is a slice.** `days` is sorted, so the visible window is two binary searches; a chip never re-reads a note or recomputes the average.
4. **No text in paint.** Axis and goal labels are `Text` widgets around the plot, so text scale, locale and contrast follow the theme and no `TextPainter` is laid out per frame.
5. **Two layers.** The plot sits in a `RepaintBoundary` and repaints only on new geometry or new inks. The cursor (O) is a second painter with `repaint:` on a `ValueNotifier` that holds the day's index and changes only when the nearest day does (a binary search); the readout above it is the one widget a drag rebuilds, in a slot of fixed height. The plot takes taps and horizontal drags; a vertical drag stays the page's scroll.
6. **Nothing expensive on the canvas.** No `saveLayer`, no gradient or blur under the line, no path effect computed per frame, no animated path; a range change swaps the geometry.

What it draws: time on x in proportion (a gap is a distance), the value axis fitted to the range's values and the goal with three or four round gridlines, never forced to zero. With the average on, the measured days are dots and the average is the line; with it off, the line joins the measured days. A series' ink is one of four slots the `designer` takes from the theme's roles, legible on `rowGroup` in light and dark and told apart without colour by the legend's order.

Semantics: the plot is one node whose label is the range's facts in a sentence; the Values list (§4.8) is its table twin.

### 4.8 The surfaces

The exact look is the `designer`'s spec; this is the structure it starts from.

- **Charts** (`lib/pages/charts_page.dart`; the browser's content rows, as a list of the owner's own things): one row per chart — name, and a line naming its values and notes ("Weight · 2 notes"); reorder, rename and delete as the Checks page does them; one add action; an empty state. `NavDestinationKind.charts`.
- **A chart** (`lib/pages/chart_page.dart`): title; range chips; the plot with its legend when there are two or more series; the facts (one line per series when there are several); **Values**, newest first and built lazily — the day, each series' value, a tap opening the note that day's value came from (§4.5). Bar: edit, and delete in the overflow. `NavDestinationKind.chart` with the id; restore checks that the chart exists.
- **Setup** (a form sheet on `FormSheetFrame`, for a new chart and for edit): the name; **Notes** — a row per note, "+ Add note" through `showNotePickerDialog(ownOnly: true)`, each removable, a missing one shown as "Note not found" and one whose text has not arrived as not available (§4.6); **Values** — a row per series (`Weight · kg`), "+ Add value"; a switch for the 7-day average; "Dates like 03/04" (day first / month first); the opening range.
- **A value's sheet** (sub-sheet): name; found by label or by pattern; the key; several on one day (K); goal; colour; and **Found in your notes** — the newest `previewRows` readings as day and value, a count line ("41 values · 2 lines without a date · 1 after today"), "Nothing found yet" or the pattern's problem, recomputed 250 ms after the last keystroke in an area of one height. This is where a way of writing is tried before it is saved.
- **Two doors from a note** — the editor's overflow (`note_overflow_menu.dart`) and the browser row's action sheet (`note_row.dart`) gain **Chart**: no chart names the note → the setup with the note filled in; one does → that chart; several → a chooser of them with "New chart". Absent on a partner's note.
- **The drawer**: `Charts` under `Counters` in the Notes group.

Each new row gets its `SemanticsIds` entry with the slice that adds it, and each sheet joins `sheet_bottom_clearance_test.dart`.

### 4.9 Words

English, German and Romanian together (`l10n`): Charts / Diagramme / Grafice; Chart; Values; Notes; 7-day average; Goal; Latest, Change, Low, High, Average; Found in your notes; Note not found; the five folds; the two date orders; the sync page's held-back kind (§4.2). A value is shown in the app's number format with at most two decimals and no trailing zeros; a series has no unit of its own beyond its name and label.

### 4.10 Limits

`ChartLimits` (`lib/constants/chart_limits.dart`, apart from `ChartMetrics`' dp since §16 DW): `maxCharts` 50 · `maxNotes` 8 per chart · `maxSeries` 4 · name 60 (`kSavedListNameMaxLength`) · `lineScanMaxChars` 2,000 · `isolateThresholdChars` 65,536 · `readSliceBudget` 4 ms · `readSliceChars` 4,096 · `readingCacheSize` 256 · `previewRows` 5. `ChartMetrics`: `minDotSpacing` set by the designer's spec.

## 5. Must not change

- A note's text is never written by a chart, and no value is persisted anywhere (H).
- The typing path and the save path do no chart work — a chart that is not the current route reads nothing; `NoteRepository`'s content cache stays the only copy of a note's text.
- `CheckNumberReader`, its memo, `CheckPattern`'s program cache and the checks' verdicts: `test/utils/calendar_check_numbers_test.dart` and the pattern suite stay green unchanged, whatever §4.4 makes public.
- The engine's grammars are read, never forked: headings, list and quote markers, block state and inline spans come from the modules §4.3 and §4.4 name.
- A partner's note is never read, listed in a chart or offered the Chart action (M).
- The drawer's existing rows and order; the editor overflow's and the row sheet's existing entries and order; existing `NavDestinationKind` names and the restore's existence checks.
- Backup: an archive without `charts` imports exactly as before.
- The Report's charts and `ReportMetrics` are not touched or generalised.
- No chart package enters `pubspec.yaml` (G).

## 6. Facts from the tree

- Built by S1: `lib/constants/chart_metrics.dart` (§4.10); `lib/models/saved_chart.dart` (the model and the payload codec); `lib/models/chart_series_data.dart` (`ChartSeriesData`, `ChartRangeFacts`, the day helpers, the range maths — the plot's kit, nothing of notes, per T); `lib/models/chart_note_readings.dart` (`ChartReading`, `ChartValueSource`, `ChartNoteReadings`, `ChartSeriesReading.fold` — what the notes source hands it).
- Built by S2: `lib/utils/note_chart_dates.dart` (`NoteChartDates.fold` / `foldKeepingCase` / `findIn` / `openingDate`, and `NoteChartDateState.lineDay`, which takes `reads:`); `lib/utils/note_chart_reader.dart` — `NoteChartReader.prepare(series, monthFirst:)` compiles a chart's matchers once and `read(scan, noteId:, text:)` reads one note with them (`readOnce` for a single note), answering a `NoteChartSeriesRead` per series: the `ChartNoteReadings`, `linesWithoutDate` and the pattern's `problem`. Public in the checks for it: `CheckNumbers.labelExpression` and `CheckPattern.compile` (the uncached one; `CompiledCheckPattern` is its result).
- Built by S3: `lib/database/tables/charts_table.dart`; the v61 step in `lib/database/migrations/database_migrations.dart` (`v61Charts`, frozen SQL); `lib/database/daos/chart_dao.dart` (the eight members plus `rewriteLive`, AK); `lib/services/chart_service.dart` (`getInstance()`, never GetIt — as the twin, since GetIt holds the instance on a closed database after a switch); the `charts` key in `lib/services/backup_service.dart`; `lib/services/sync/tables/charts_binding.dart` with `SyncInvalidation.charts`, `SyncHeldKind.chart` and the hook in `app_sync_apply_hooks.dart` (it reloads after the notes); `'charts'` in `firestore.rules` and `firestore.indexes.json`.
- Built by S4, the surface S6 and S7 wire: `lib/models/chart_data.dart` (`ChartData`, `ChartSeriesResult`, `ChartNoteLeftOut`); `lib/services/chart_data_service.dart` — `getInstance()` · `instanceOrNull` · `read(SavedChart)` · `notesChanged` · `ChartReadScheduler`/`.inline()`; `lib/bloc/charts/` — `ChartsBloc({service})` with `ChartsOpened` / `ChartsCreateRequested` / `ChartsRenameRequested` / `ChartsDeleteRequested` (each `done:` answered even when refused) → `ChartsLoading` / `ChartsReady` / `ChartsFailed`, and `ChartBloc({chart, data, inFront})` — `data` is `ChartDataService.getInstance` (AM) — with `ChartOpened` / `ChartRangeChanged` / `ChartRedefined` / `ChartVisibilityChanged` / `ChartNotesChanged` → `ChartLoading` / `ChartReady(…, facts, stamp, today)` / `ChartFailed(…, stamp)`.
- Numbers: `lib/utils/calendar_check_numbers.dart:346` `CheckNumbers` (`numberSource`, `parse`); `:13` `CheckNumberReader` and its shared memo; `lib/utils/calendar_check_pattern.dart:65` `CheckPattern`, `:125` the `_programs` cache and the private `_compile`, `:166` `CheckPatternProgram`; limits in `lib/constants/calendar_check_metrics.dart` (`patternStepsPerChar` 256, `patternMinSteps` 4096).
- The twin to copy for storage, service and sync: `calendar_checks` — `docs/calendar-checks-roadmap.md` §4.2 and §4.12; `lib/database/daos/calendar_check_dao.dart:162` `importAll` (fresh stamps); the binding `calendar_checks_binding.dart`; `SyncInvalidation` in `sync_table_binding.dart:12`; `SyncHeldKind.ofTable` in `lib/models/sync_status.dart:158`; pages `lib/pages/calendar_checks_page.dart`, `calendar_check_detail_page.dart`; bloc `lib/bloc/calendar_checks/`. Schema is at `currentVersion = 60` (`lib/database/migrations/database_schema.dart:4`).
- Backup: `lib/services/backup_service.dart:291` (an import gives fresh ids), `:298` `noteIdMap`, `:504` the counters' import taking it.
- Date formats the app writes: `lib/pages/shortcut_editor_page.dart:88` `_dateFormats`; written without a locale by `lib/controllers/shortcut_applier.dart:266`.
- Grammars: `lib/utils/markdown_line_shape.dart:265` `headingAt`; `lib/utils/markdown_list_syntax.dart:104` `parse` (it does not strip `>`); `lib/utils/markdown_chunker.dart:346` `blockStateAfter`, `:134` `frontMatterEnd`; `lib/utils/markdown_inline_grammar.dart` `tokenize` (inline `%%`, `InlineEmphasisKind.strikethrough`, code); the fold `normalizeForSearch` in `lib/services/folder_search_service.dart:84`.
- Notes: `lib/repositories/note_repository.dart:38` `noteChanges`, `:227` `loadContentForNotes` (it filters nothing and leaves out a body it cannot decode), `:872` the share census; the refold precedent `lib/services/note_money_ledger_service.dart:245`; `AppConstants.ledgerRefoldDebounce` (`app_constants.dart:151`).
- Isolate precedents: `lib/services/body_search_indexer.dart:29` `BodyIndexScheduler.run` (the injected runner), `lib/database/chunking/body_cut.dart:13` (why a widget test must not reach `Isolate.run`).
- Painters to read first: `lib/widgets/report_trend_chart.dart:27` (labels in `build`, `_TrendPainter` at `:408`).
- Doors: `lib/widgets/app_drawer.dart:200` (Notes group, Counters at `:209`); `lib/widgets/note_overflow_menu.dart:9` `_NoteMenuAction`; `lib/widgets/note_row.dart:342` (the row sheet); `lib/widgets/note_picker_dialog.dart:16`; `lib/models/nav_destination.dart:21`; `lib/services/app_navigator.dart:975` `toCalendarChecks` and `:411` `toNoteEditor` (it can open a note at a heading, not at a line).

## 7. Slices

The slices are layers, not screens: nothing is visible before S6, and each is one implementer run sized to its turn cap. "Needs" is what must be committed first.

| | Slice | Needs | Builds | Proved by |
| --- | --- | --- | --- | --- |
| S1 | The series | — | §4.1 model and payload codec; §4.5 — `ChartSeriesData`, the folds, the average, a range's facts. Pure Dart, new files only | unit suites: the codec's refusals and tolerances; the folds and their order; nothing after today; the average over a gap; a range's facts with none, one and many values |
| S2 | The reading | S1 | §4.3 and §4.4 — the dates, the reader, and the checks' label builder and uncached compile made public | unit suites: the twelve formats in three languages and what is not a date; the heading slots and the block date; the state moving on skipped lines; the blanks; both modes and §4.4's pinned readings; the checks' own suites unchanged |
| S3 | Storage | S1 | §4.2 whole, built in this order and committed once: the table (v61), DAO and service; the backup with its id map; the sync binding, the held-back kind and the rules. A stamped table without its binding fails the sync suites, so there is no green commit in between; if the run nears its cap it reports after the backup and the same implementer is continued for sync | DAO and service suites against in-memory Drift, the migration test, a restore onto an empty database, the sync and rules suites the checks extended |
| S4 | The data path | S2, S3 | §4.6 — the data service and the two blocs | suites against fakes with an inline runner: read on demand only, stale while covered, the runner chosen by size and by mode, the cache moving with content and with `monthFirst`, a missing, a partner's and a not-yet-loaded note |
| — | The look | — | the `designer`'s spec and one mock for §4.7 and §4.8 in `docs/note-charts-specs/`; the owner's yes to its lettered defaults | — |
| S5 | The plot | S1, the look | §4.7 — geometry, painter, cursor | geometry unit tests (the vertex bound on both paths, decimation keeps extremes, slice by search), a paint-count test for the cursor and for a theme switch, goldens light and dark |
| S6 | The pages | S4, S5 | Charts, a chart, the two nav kinds, the drawer row, their words (§4.9) | widget suites, `de` at 2.0 and 360 × 780, restore of a deleted chart |
| S7 | Setup and the doors | S6 | the setup, a value's sheet with its preview, the Chart action in both menus, their words | sheet suites per `ui-language`, the clearance test, the three door cases |
| S8 | Device pass, docs, pull request | S7 | a seed with two notes and a flow under `tool/qa/flows/charts/`; the `anta-context` entry and a reference file; §8 checked; the pull request | `qa pass`, dark, `de`, 2.0, `qa errors` clean |

## 8. Definition of done

Every line of §5 re-read against `main..HEAD`; the gate green on the branch's head; a year of daily lines and a 300 K-character note each open their chart without a dropped frame on the emulator; the owner's own line (`- [x] 13.12.2026 :92.5kg`) reads as one point in the preview; a backup restored onto an empty database shows its charts with their notes; the device pass green; the pull request written.

**As measured on 2026-12-14** (`emulator-5556`, the QA build; `qa-emulator/references/charts-pass.md` keeps the numbers): `qa pass charts` 7 of 7 and `qa pass charts_large` 1 of 1 green, `qa errors` clean — on `6f25d96c`, and again on the final `1f0883ef`; the owner's line reads as one point a line (flow `03_owner_line`); both fixtures seed through the backup's import, so the restore line holds by every flow. The frame line holds in this sense and no further: the 306 K note's chart opens with the same frames as the 335-line one, and a cursor drag across a year builds in 5 ms at the median and 13 ms at worst — but "without a dropped frame" cannot be shown there, because that emulator drops frames on any page push (the Charts list's own: 5 of 12). A release build on a phone is the owner's look (§10).

## 9. Deferred

- Closed by §17 (DX), as it stood before: a negative number (the grammar has no sign).
- A value by time of day: a series' resolution is the day (§4.5).
- Other sources (counters, the money ledger, the calendar) and other kinds (bars, scatter): R, S and T leave each a place; none is designed.
- Notes per series (I), a second axis or a normalised view (J), the latest value on the Charts list (N), pinch and pan (O), planned values (W).
- Opening a note at the line a value came from — the editor opens at a heading only.
- A folder or a tag as a source; weekly or monthly buckets; a chart's export as an image.
- A topic in the notes guide.
- Closed by §16 (DO), as it stood before: a reading cache per series: AO's shared pass serves the page and a preview only for a one-series chart, so a several-series chart's value sheet reads its notes again (`ChartDataService.preview`).
- `VocabularyDao.reorderVocabularies` still renumbers from zero — what BH took out of the charts' reorder; older than this branch and not touched by it.
- The note's text is decoded (base64 + gzip) on the calling isolate inside `ContentChunkDao`, before the chart's read picks its runner. §8's measurement found no frame of its own for it on a 306 K note, so the hop into the DAO (§5 forbids a second copy of the text) stays unbuilt.
- `ChartService.create` reads `maxCharts` against its own cache, so a pull that merges charts in the same window can take the table past 50 live rows until the apply hook reloads (the twin does the same; the cost is a list of 51).
- Closed by §16, as it stood before: the pattern matcher's speed on a large note is still only reasoned: the large fixture reads by a label, not a pattern. Measured on the emulator, a debug build: `charts_large/08_large_pattern` opens the 306 K note's pattern chart with a slowest build frame of 149 ms, against 201 ms for the label chart's open in `07_large`.
- Closed by §17 (DY), as it stood before: `.5kg` reads as 5: a number begins with a digit, as in the checks' grammar, which §5 keeps unforked. It goes with the negative number.
- Closed by §11 (BU), as it stood before: `13.12.26` — dots and a two-digit year — is no date; `13/12/26` and `13.12.2026` are (§4.3). A dotted triple is also how a version and a set are written; if German and Romanian short dates are wanted, read it only where it opens a line (`NoteChartDates._dayFirstAt`). Asked in §10.
- Closed by §16 (DP), as it stood before: a note under `ChartMetrics.isolateThresholdChars` (65,536) read by a label is scanned on the calling isolate in one piece — some 17 ms for 60 K characters on the desktop in the final review's probe. Lower the threshold or slice the scan if a phone shows a hitch on opening a chart.
- A `RepaintBoundary` around the readout: unmeasured, so not added.

From the review before the merge (2026-12-14) — found, judged able to follow the merge, and not fixed:

- **A second date on a line** — closed by §11 (BV): the later value is left out.
- **Dates the spec reads as written.** Closed by §11: `3/12/20` mid-line is no date under "Any date" (BU), a date in bold opens its block, and a chosen format reads nothing else (BS). Still open: under "Any date" a four-digit-year date inside a URL, or mentioned in passing, becomes the line's own; a date in a wiki link opens no block; a `# comment` inside a fence clears the heading slots (§4.4's "every line moves the state"); a pattern without a group whose first number lies inside the date reads nothing.
- **A save over a pulled edit.** Closed by §16 (DM), as it stood before: a save or a rename writes the caller's whole payload (`ChartService._payloadWrite`), so an edit pulled while the sheet was open is written over; the twin rebases with `landOn`. A definition's edit, never a note's data.
- **The data path.** A chart in front during a database switch reads inside the switch window (`ChartBloc`'s `onDone`, since `1f0883ef`) — every switch in the UI covers the chart, so it cannot be reached today. A chart left open across midnight kept yesterday as today until a note changed — closed by §16 (DR): it moves when the chart is back in front. `ChartDataService` stays subscribed to `noteChanges` from its first use: a set add and a timer per save, no read. `toChart` looks only at the top route, so chart → note → chart can stack.
- **The Charts list.** A relist under a lifted row moves the chart now in that slot (the Vocabularies page's pattern, older than this branch), and a reorder refused for that says "could not be saved".
- **The chart's page.** The facts' fold is decided on the loaded values, so the facts can still change the card's height when they land, and a mean of four digits or more can still add a caption line; with the system's bold text the facts table clips; two goals close together overlap their labels; the readout measures its unchanging text again on every cursor day.
- **Small.** `_wholeAsInt` has no 2^53 bound (a goal of 1e20 arriving by sync); a pattern's step budget is per line, with none per note; a `FormSectionLabel` without a count still speaks its capitals; German `Tief` / `Hoch` and Romanian `Ziua întâi` could read better.
- **Sync, older than this branch.** One table's refused pull reads as lost access for the whole run — which is why §10's deploy comes first; a guard would diagnose it per table, as the push does. An older build's "delete space" leaves the `charts` documents behind.

## 10. For the owner

- S3 adds `charts` to the Firestore rules **and its `data` exemption to `firestore.indexes.json`** (AL): deploy both (`firebase deploy --only firestore:rules,firestore:indexes` — quote the list in PowerShell) before a build that contains S3 is installed on a phone that syncs. Nothing was deployed from the session that built it. **Deploy first — it is safe ahead of the merge** (one added list entry; installed builds are unaffected). Traced in the last review, not run against real rules: without it a phone on this build stops pushing everything, not only charts — the `charts` pull is refused, the run reads as lost access, and notes and events wait in the outbox, within 24 hours of the last full pull or at once on "Sync now". Nothing is lost or marked as sent, and the first run after the deploy drains it; "Delete space" from this build would stop at its last table until then.
- **Merge** the pull request of branch `feature/2-note-charts` (it closes #2) with a merge commit; nothing was merged and `main` was not pushed.
- **A look on the phone**, from a release build: the weight chart in light and dark, German and Romanian, text at 200 %; a drag across a year and the first open of a large note — the emulator cannot show whether a frame drops (§8).
- **One question**: should `13.12.26` (dots, a two-digit year) read as a date? Today only `13/12/26` and `13.12.2026` do (§9).
- **A second question**: on `13.12.2026 92.5kg (06.12.2026: 93.1kg)`, should the value after the second date be left out? Today both count for the 13th and `last` draws 93.1 (§9).
- Both answered on 2026-12-14 — `13.12.26` counts, the later value is left out — and built in §11 (BU, BV).
- The other device suites (calendar, settings, vocabulary) were not rerun after `6205c0ff`, where a `FormSectionLabel`'s count joined its label as one spoken node, app-wide. A flow's text target still matches by substring and the whole suite is green; the next pass of those suites will say.
- Worktrees and branches this work left, safe to remove: `%TEMP%\anta-wt-nc-s5`, `anta-wt-nc-look`, `anta-wt-nc-doors`, `anta-wt-nc-rev`, and the local branches `wt/2-note-charts-s5`, `wt/2-note-charts-look2`, `wt/2-note-charts-doors`, `look/2-note-charts` — everything in them is on the feature branch.
- Defaults worth a look before S1: I (every series reads every note), K (last value of a day wins unless set otherwise), L (day first), N (the list shows no values), U (`92.500` is 92,500, as in the checks), V (a date reaches down to the next blank line, a heading's over its section), W (nothing after today is drawn).

## 11. Date formats and what a value leaves out (asked 2026-12-14)

**Status: DONE #4.** The device pass is green on `6286f044` (`emulator-5556`, 2026-12-14): `qa pass charts` 8 of 8 with the new `08_dates`, `qa pass charts_large` 1 of 1, `qa errors` clean. For the owner: the look on the phone (German and Romanian at 200 %, TalkBack on the Dates sheet, the real keyboard — `dates.md` §6a) and the merge, after #3. Branch `feature/4-chart-date-formats`, cut from `feature/2-note-charts` at `2c38bd6a`; its pull request is based on that branch until #3 is merged. S9: `dcc650ef` — whole suite 23,629 passing, 21 skipped, 0 failures; its readings where this section was silent: a format's outer blanks are trimmed; a month's name may end in `.` unless the format writes one there, so `d MMMM yyyy` does not read `13. Dezember 2026` and `d. MMMM yyyy` does; BV is judged where the value's digits start; a skipped line is tested whole, hidden spans included, and is no "line without a date"; a stored `dates` wins over an old `monthFirst` beside it. The look is `docs/note-charts-specs/dates.md` (L31–L44, the lead's wording over the designer's for the German and Romanian "dates"). S10: `489a1915`. Each slice had its `reviewer`, S10 the `design-reviewer` too; what they found is fixed in `1172f3c5` — `dart analyze lib test` clean, the whole suite **23,713 passing, 21 skipped, 0 failures** — and what changed a decision is written into BT, BU, BV and BW above and into `dates.md` §6a. One change reaches beyond the charts: `FormLabelValue` now keeps a stacked value as tall as its tallest template, which the calendar checks' rule and number sheets show in German and Romanian at 2.0 (their Count and Use rows fill the slot they already had; nothing below moves).

The owner, after the review: "we have many ways to define dates, the user does not know how to write their documents to be analytics friendly … options to pick how the date is structured … we should offer hints … multiple premade options to detect date and then … a custom one with instructions on how to define format." On §10's two questions: `13.12.26` "should count", and a value after a second date "should be left [out], we should have to configure an exclusion system". Then: "You may implement." BR to BZ are the lead's readings of that; each names the option not taken.

### 11.1 Decisions

| | Decision | Not taken |
| --- | --- | --- |
| BR | **A chart says how its dates are written**: `source.dates`, null for "Any date" (the reading of §4.3) or one format string. The seven premade formats and a custom one are the same thing, a format string. It replaces L's day/month switch: month first is the format `MM/dd/yyyy`. | An enum of presets beside a custom string; the switch kept beside the format. |
| BS | **A chosen format is the only way a date is read in that chart.** That is what makes the choice worth making: `3/12/20` in a training line, a date in a URL and a version number stop being dates. | The format as a hint only, the reading left as it was. |
| BT | **The format's grammar is small**: `d` or `dd`, `M` or `MM`, `MMM` or `MMMM`, `yy`, `yyyy`; every other character is written as it is; exactly one day, one month and one year; two numeric parts never touch; no other letter; at most 24 characters. It reads generously: `dd` reads `3` and `03`, a month's name is read short or long in English, German and Romanian whichever of `MMM` and `MMMM` is written, a blank reads one blank or several, and a day's number may carry a `.` before a blank (`13. Dezember 2026` under `d MMMM yyyy`). | `intl`'s whole pattern language (quotes, weekdays, eras): more to explain than a line of help can. |
| BU | **`13.12.26` is a date.** Under "Any date" a two-digit year — dotted or with `/` — is read only where the date opens its line (§4.3's opener); under a format with `yy`, anywhere on the line. This narrows `d/M/yy`, which "Any date" read anywhere before: mid-line it is more often three sets of twelve at twenty. After S9's review: with dots, "Any date" asks two digits for the day and for the month (`13.12.26`, `03.04.26`) — `- 3.10.60 bench` was read as 2060 — and `3.4.26` is for the format `dd.MM.yy`; and a date opens its line also behind `**`, `_` or a table's first pipe, for a block's opener too. | The dotted form anywhere under "Any date": a version and a set are written that way. |
| BV | **A value written after a second date on a line is left out** (the owner), always: `13.12.2026 92.5kg (06.12.2026: 93.1kg)` gives 92.5. A value before the second date counts as before. The second date need not be one the chart reads: for this cut, and for keeping a date's digits from being a value, a line's dates are the chart's own together with what "Any date" reads there; a line is never dated by them. A second date that is struck, in a comment or in code is hidden and cuts nothing. | A switch for it; giving the value to the second date — one line would then feed two days. |
| BW | **A value can leave lines out**: a series holds `skip`, up to eight phrases, and a line that holds one of them as whole words (`rest` leaves `interest` alone) gives that series no value. The line still moves the date state and still counts for the other series. It is typed in the value's sheet, separated by commas, where the preview shows what it did. | One list per chart; a switch for brackets; an expression. |
| BX | **The Dates sheet counts, it never chooses**: beside each premade format, how many dates in the chart's notes are written that way. | Picking the most found format silently: a reading that changes without a press. |
| BY | **The example is a day nobody can misread**: today, or the last day of the month before when today's day is 12 or less. The options, the row's value and the hint line all write that day. Under "Any date" the hint line writes it as `dd.MM.yyyy`. | Today always (`03/04` and `04/03` look alike); the locale's own short date (`12/05/2026` is read day first). |
| BZ | **A format this build cannot read makes the chart unreadable** (Z's `isReadable`), never read as "Any date". A payload from before this section with `monthFirst: true` and no `dates` reads as `MM/dd/yyyy`; `monthFirst` is no longer written. | Falling back to "Any date": points would move to other days without a word. |

### 11.2 The spec

**The format** — `lib/utils/note_chart_date_format.dart`, pure, no `intl`: `NoteChartDateFormat.compile(String)` answers the compiled format or a problem (`empty`, `tooLong`, `unknownLetter`, `missingDay` / `missingMonth` / `missingYear`, `repeated`, `touching`); `NoteChartDateFormat.premade` is the seven, in this order: `dd.MM.yyyy`, `dd.MM.yy`, `dd/MM/yyyy`, `MM/dd/yyyy`, `yyyy-MM-dd`, `d MMMM yyyy`, `MMMM d, yyyy`. A match is a real day between `minYear` and `maxYear` (a `yy` is 20yy) and keeps §4.3's edges: no letter or digit on either side, no further separator-and-digit.

**The dates** — `NoteChartDates.findIn(folded, {NoteChartDateFormat? format})` replaces `monthFirst:`. With a format, only its matches are dates. Without one, §4.3 as it stands with BU: a slash date is day first, the other reading taken where that is no real day. Which date a line has, the block and the heading slots are untouched.

**The values** — in `NoteChartReader`: a match that starts at or after the line's second date is dropped, in label and in pattern mode (BV); a line whose folded text holds one of a series' folded `skip` phrases gives that series nothing (BW). Both are applied after the state has moved (§4.4's first rule).

**The model** — `NotesChartSource.dates` (`String?`) in place of `monthFirst`; `ChartSeries.skip` (`List<String>`, trimmed, no empties, capped). Payload keys `dates` and `skip`, both additive; `v` stays 1. A `skip` that is no list reads as none. `skip` and `dates` change what is read: `ChartBloc._readsDiffer` and every key in `ChartDataService` that held `monthFirst` take them.

**The count** — `ChartDataService.dateCounts(noteIds)` answers, per premade format, how many dates the notes hold in it, through the same census as every read (M: a partner's note is never read) and the same choice of runner; one pass a note, lines inside a fence, a comment block or front matter not counted.

**The surfaces** — the setup's Dates row opens the Dates sheet (`lib/widgets/chart_dates_sheet.dart`): "Any date", the seven as the example day written in each with its count under it, and "Custom" with a field for the format, the example it writes or the problem it has, and one line of help on the letters. Under the setup's rows, one line that says what is read, with the example day in the chart's format and the first value's label: `14.12.2026 92.5 kg`. In a value's sheet, a row for the phrases to leave out, above the preview, which follows it as it follows the key. Their exact look is `docs/note-charts-specs/dates.md`.

**Limits** in `ChartLimits` (`ChartMetrics` until §16): a format's 24 characters, eight phrases, 32 characters a phrase.

### 11.3 Must not change

§5 whole, and: a chart saved before this section reads as it did, but for BU, BV and BZ's month-first chart; the app's twelve shortcut formats still read back under "Any date" where they open a line; the reader stays pure and free of `intl` (it runs on an isolate); `v` stays 1 and both keys are additive; the setup's other rows, their order and their ids.

### 11.4 Slices

| | Slice | Builds | Proved by |
| --- | --- | --- | --- |
| S9 | The format and the exclusions | §11.2 down to the count: the format, the dates, the values, the model and its codec, the service and the bloc's keys. No widget changes beyond what compiles: the setup keeps a stand-in for the old switch | unit suites: the grammar's problems; each premade format in three languages and what it refuses; BU both ways; BV in both modes; `skip`; the codec's old payload and a bad format; the count; a `dates` or `skip` edit re-reads |
| — | The look | the `designer`'s spec for the Dates sheet, the setup's row and hint line, and the value sheet's row, in `docs/note-charts-specs/dates.md` | — |
| S10 | The surfaces | the Dates sheet, the setup's row and hint line, the value sheet's row, their words in three languages, the QA fixtures and flow | widget suites per `ui-language`, the clearance test, `de` at 2.0 and 360 × 780, `qa pass charts` |

One `implementer` and one `reviewer` per slice, the `design-reviewer` on S10, the `qa-runner` for the pass; the session leads (Fable 5.2 at `high`).

### 11.5 Deferred

- Under "Any date" a second date with a two-digit year mid-line cuts nothing (`13.12.2026 92.5kg (06.12.26: 93.1kg)` gives both): there it is how sets are written. The format `dd.MM.yy` cuts it.
- `10.10.10 squat 100kg` opening a line is 10 October 2010 under "Any date"; under `dd.MM.yy` every dotted triple that is a real day is a date, and counts for that format in the Dates sheet.
- A lone mid-line date takes the values before it: `92.5kg (06.12.2026: 93.1kg)` under a dated heading puts both on the 6th (§4.3's "first date on the line").
- A build from before this section that saves a chart drops `dates` and `skip` (it knows neither key) — only builds of the unmerged branch.
- A no-break space is no blank, in a format or in a line; a format's 24 characters are counted in UTF-16 units by the compiler and in characters by the field.
- The setup compiles the format and writes its examples on every rebuild; the leave-out row counts a case repeat toward its eight phrases.
- What `dates.md` §6a accepts and what it leaves for the device.

## 12. A custom timeframe (asked 2026-12-14)

**Status: DONE #6.** Branch `feature/6-chart-custom-timeframe`, cut from `main` at `7d6cb56b`. The look is `docs/note-charts-specs/timeframe.md` (L45–L57, standing by the owner's delegation). S11: `a9c2da69`. S12: `e21d26ab`. One `reviewer` over both and the `design-reviewer` on S12 found no data loss and one defect, three ways: a single day in another year outgrew the line (L50), lost its year in the setup's row at 2.0 and was spoken without it — fixed in `ed7c35e8` with L48 amended, on which `dart analyze lib test` is clean and the whole suite is **23,829 passing, 21 skipped, 0 failures** in the seven chunks. The device pass is green on that commit (`emulator-5556`, 2026-12-14): `qa pass charts` 9 of 9 with the new `09_timeframe`, `qa pass charts_large` 1 of 1, `qa errors` clean. S11's readings where this section was silent: `ChartSpan` lives beside `ChartRange` in `saved_chart.dart` (the import graph), its steps beside `ChartSeriesData`; a chart edited while its page is open keeps the window on screen, as it keeps a chip, and opens on its saved window the next time; under All a loading or failed plot starts BN's 13 days back. For the owner: the look on the phone (dark, German and Romanian at 200 %, TalkBack on the line and on a step, the day picker over the sheet from the setup) and the merge.

The owner: "make it possible to set a custom timeframe on charts, like to have charts be able to see outside of current year, or to see periods of only one week, but one custom week." Asked the same day, he chose: the chip on the chart **and** a saved one in the setup; arrows that move the window by its own length; the look by the `designer`'s lettered defaults, his own look afterwards on the phone. CA to CG are the lead's readings of that; each names the option not taken.

### 12.1 Decisions

| | Decision | Not taken |
| --- | --- | --- |
| CA | **A chart can show a window: a first day and a last day, both counted in.** It is a sixth range, `custom`, beside the five that end today. Its days lie in the reader's years (`NoteChartDates.minYear`–`maxYear`); the last day may be after today — "this week" on a Wednesday is Monday to Sunday — and the days after today stay empty (W). O stands: no pinch, no pan. | A window that must end today: a week would change its length with the weekday it is picked on. |
| CB | **On the chart a window is a view** (BA stands): the Custom chip opens the Timeframe sheet, the window lives in the page's `ChartBloc`, is forgotten when the page is left and is not restored at launch (*since DI, §15: the page's last view is kept on the device, still outside the chart*). | The chip remembering its last window per chart (offered to the owner, not chosen): a write and a sync per pick. |
| CC | **The setup's "Opens on" can save a window**: payload `"range":"custom"` with `"from"` and `"to"` as `yyyy-MM-dd`. Additive, `v` stays 1. A build from before this section reads the unknown range as the default (Y, "it is only a view"); so does this build for a `custom` whose days are missing, unreadable, outside the reader's years or reversed. The days are fixed, not rolling. | A rolling "last 7 days" or "this week" (§12.5); epoch days in the payload: unreadable in a backup. |
| CD | **A line under the chips always names the window shown** (for a preset too), between ◄ and ►. It is always there, so no chip moves the plot. The owner was told the arrows "appear only while a custom window is shown": they are shown always and work from a preset too — 1M stepped back is the month before, as a custom window. The line's label is the Custom chip itself (L45): a sixth chip in the row, which the owner was offered, wraps at 360 dp. | A row that appears with Custom: the plot would jump under the finger. Arrows disabled under a preset: a second press to do the obvious. |
| CE | **An arrow moves the window by its own length**: by its count of whole months when it starts on a month's first day and ends on a month's last (a month, a quarter, a year — February and a leap year stay whole), otherwise by its count of days. ► is disabled when the window holds today or a later day (*since CJ, §13: while a later value lies beyond it, it steps*); ◄ is disabled when the window starts at or before the first value of every series, and when there is no value; both are disabled under All. A step is a view (CB), also on a chart that opens on a saved window. | Stepping into windows where nothing can be; a step that rewrites the saved window. |
| CF | **The Timeframe sheet is From, To and six shortcuts**: This week, Last week, This month, Last month, This year, Last year. A week starts where the calendar's does (`CalendarWeekStart`, the app's one week setting). A From after the To moves the To to it, and the other way round: there is no error state. The same sheet serves the chip and the setup's row. | Material's range picker (not the app's language); weeks numbered; a second week setting. |
| CG | **The facts, the Values list and the spoken sentence read the window**; the facts' latest is the window's last value. What the readout says at rest under a window that does not hold the chart's latest (L9) is the look's to answer: the window's latest, and the chart's where the window holds none (L51). | — |

### 12.2 The spec

**The model** — `ChartRange.custom`; `ChartSpan` (`firstDay`, `lastDay`, epoch days as everywhere in §4.5, `firstDay <= lastDay`), pure and beside `ChartRange`; `SavedChart.span` is set exactly when `range` is `custom`. The codec per CC.

**The maths** — pure, in `lib/models/chart_series_data.dart`, nothing of notes, no `intl`: the window of a range (a preset ending today; All from the first value, BN's floor kept; a span as it is); `ChartSpan.stepped(±1)` per CE and whether each arrow may step; the six shortcuts from today and the weekday a week starts on; `factsFor` over a window's two days — the presets' facts stay what they are, number for number.

**The bloc** — `ChartRangeChanged` carries the span beside the range; every `ChartState` carries it; it is handled beside the queue and never reads (BD). A chart edited in the setup while its page is open takes its new opening range as it does today.

**The surfaces** — the chart page: the Custom chip, the window line and its arrows; `_ChartView`'s two days come from the window. `lib/widgets/chart_timeframe_sheet.dart`: `ChartTimeframeSheet.show` answers a `ChartSpan` or null on cancel. The setup's "Opens on" menu gains Custom, which opens the sheet; its value then writes the window's days. Words in three languages. Their exact look is `docs/note-charts-specs/timeframe.md`.

### 12.3 Must not change

§5 and §11.3 whole, and: the five presets — their windows, facts, chip ids and 48 dp chips; a range change never reads a note and never waits behind a read (BD); the plot kit takes two days and imports nothing of notes; `v` stays 1 and the keys are additive; a chart saved before this section opens as it did; the setup's rows, their order and their ids.

### 12.4 Slices

| | Slice | Builds | Proved by |
| --- | --- | --- | --- |
| — | The look | the `designer`'s spec for the chip, the window line, the Timeframe sheet and the setup's row, in `docs/note-charts-specs/timeframe.md` | — |
| S11 | The window | §12.2's model, maths and bloc. No widget changes beyond what compiles | unit suites: the codec (an old payload, a bad `custom`, a round trip); a step by days, by months, across February and a leap year; each arrow's stop; the six shortcuts on both week starts; a window's facts with none, one and many values and the presets' facts unchanged; a range event beside a running read |
| S12 | The surfaces | the chip, the line, the sheet, the setup's row, their words, the QA flow | widget suites per `ui-language`, the clearance test, `de` at 2.0 and 360 × 780, `qa pass charts` |

One `implementer` per slice, one `reviewer` over both, the `design-reviewer` on S12, the `qa-runner` for the pass; the session leads (Fable 5.2 at `high`).

### 12.5 Deferred

- A rolling window ("last 7 days", "this week" that follows the calendar): a saved window is fixed days.
- The readout at rest falls back to the chart's latest when the window's last day holds a total that is not finite (`SeriesReadout._restIndex` refuses it), where L51 wants the window's latest finite value.
- `chart_setup_sheet_test`'s "the rows under it stay put" taps `chart-dates-custom` below its 600 px surface: the tap misses with a warning and the test passes (seen 2026-12-22, older than §13.6).
- A label that wraps (2.0) is left-aligned inside its centred chip: `FormChip`'s text has no alignment, and the primitive was not grown for it.
- The outlined chip's edge and the selected fill stand under 3:1 against the page in light (1.48 and 1.13): `FormChip` app-wide, not this line's; the words and the semantics carry the state.
- Around midnight the sheet's shortcuts count from the clock and the page's arrows from the day the data was read, until a note changes or the chart is back in front (§16 DR).
- A step announces nothing to a screen reader: no live region, since one would speak on every chip.

## 13. Values after today (issue #12, 2026-12-21)

**Status: DONE #12.** Branch `feature/12-chart-values-after-today`, cut from `main` at `02f04c0d`. S13: `d35b6823`. One `reviewer` and the `design-reviewer` on it found no data loss and no change to a chart without later values; what they changed is in CK, CL and CM (the line's ink, the last dot, the hollow cursor mark, the square dot, the "—" readout, the sentence) and in §13.5 — fixed in `d0937bc5`, on which `dart analyze lib test` is clean and the whole suite is **24,553 passing, 21 skipped**, with two timing tests outside the change (`undo_baseline_test`, `calendar_check_number_sheet_test`) red in their chunk and green rerun alone. The device pass is green on that commit (`emulator-5556`, 2026-12-21): `qa pass charts` 10 of 10 with the new `10_after_today`, `qa errors` clean. For the owner: the look on the phone (the rings at the phone's density, dark, TalkBack on a chart of later values), his word on §13.5's first line, and the merge.

The owner, after trying the charts: "I can't draw values that are later than today … I should be able to draw values that are later than today." Offered two readings, he asked for them drawn. CH is his; CI to CN are the lead's readings, each with the option not taken.

### 13.1 Decisions

| | Decision | Not taken |
| --- | --- | --- |
| CH | **A value dated after today is drawn**, apart from what was measured. W is replaced; its reason is kept by CI. | W as it stood. |
| CI | **The facts keep to the days up to today**: latest, change, low, high, average, the distance to the goal, the readout at rest and the latest mark. A window that lies after today has no fact and reads "—". For a chart with no value after today every number and every pixel is what it was. | A later value as an ordinary one: a number written for March would be "latest", and change would be measured against it. |
| CJ | **All ends on the last value's day** where that is after today; the presets still end today; a custom window is as it is. ► steps while the window ends before today or before the last value (CE's other stops stand). | Presets that stretch to the last value: "3M" would no longer be three months. |
| CK | **A later day is a hollow dot, joined by a dashed line** from the latest measured value on: dashes already say "nothing measured here" (AS). The line is in the full series ink, where a gap's bridge is faint: in a dense run it stands without dots, and the bridge's ink is under 3:1 on the card in light (the look review). The line's last value always has its dot. No average line after today. No rule at today. | A fainter solid line: colour alone. A vertical rule at today: it reads as the cursor, and it is chrome. |
| CL | **The cursor rests on a later day** with a hollow mark, and the readout reads its date and value, never a 7-day average there. | Later days the cursor skips: drawn and unreadable. The filled mark: a later value under the finger would look measured. |
| CM | **Values lists the later days of the window**, as it lists what the plot draws; the spoken sentence adds "{n} after today" per series that draws any, and a series that draws nothing else is "{name}, {range}. {n} after today." A row is not marked beyond its date. At rest the readout of a series with later values and no measured one reads "—". | A list that stops at today under a plot that does not. "No values. 1 after today." |
| CN | **The preview in a value's sheet is unchanged**: its rows and its count are up to today, "{n} after today" beside them. The message "Every value found is dated after today" is retired: such a chart draws under All, and a preset says "No values in this range". | — |

### 13.2 The spec

**The data** — `ChartSeriesReading.fold` keeps a reading after today; `afterToday` still counts them. `ChartSeriesData.laterFrom` is the index of the first day after the day the series was read on, `days.length` where there is none: the one boundary the facts, the gap spacing, the plot and the readout read, so none of them asks for a today of its own. `factsBetween` stops before `laterFrom`. The gap spacing (AS) is the median of the days before `laterFrom`. The 7-day average of a day up to today looks back only, so it is untouched.

**The maths** — `chartLastValueDay` beside `chartFirstValueDay`; `chartWindowOf` and `chartWindowCanStep` take it (CJ).

**The plot** (`ChartMetrics` carries the numbers):

| Element | Token | Value |
| --- | --- | --- |
| Later line | series ink, full; a paint of its own with round joins | `bridgeWidth`, dash `bridgeDash` / `bridgeDashGap`, one dash phase along the whole line; from the latest mark's centre (the measured value, not its average) through each later value; where the window holds no measured value, from its first later one |
| Later dot | ring in the series ink, filled with the card's ground | `laterDotDiameter` 6 across, `laterDotStroke` 1.5; slots 2 and 4 a square of the same extent, corner `laterSquareCorner` 0.5 (the shape tells two slots apart where their hues do not); none on a day with a later neighbour closer than `laterDotSpacing` 8, where the line carries it — but always on the window's last later value |
| Cursor mark on a later day | the card's ground, ring in the series ink | the cursor mark's extent, ring `cursorRingWidth` |
| Axis | — | a later value in the window counts in the fit; a later day's average does not |

Paint order: the later line with the bridges, the later dots after the dots, both under the hero and the latest mark. The later line's vertices are bounded as a run's are (§4.7 rule 2).

**The page** — the window per CJ; Values from the window drawn, not from the facts' window; the sentence per CM, with the words of `chartPreviewAfterToday`; `chartOnlyFutureLine` leaves the three ARBs.

### 13.3 Must not change

§5, §11.3 and §12.3 whole, but for CA's "the days after today stay empty". A chart with no value after today: its goldens, its facts and its sentence, bit for bit. A day up to today on a chart that has later values: its fold, its average, its facts. The preview's rows and counts. Nothing stored, synced or exported changes; `v` stays 1. The kit imports nothing of notes.

### 13.4 Slice

S13, one `implementer`: the data, the maths, the plot, the readout, the page, the words, the suites and goldens, the QA flow. One `reviewer` on the commit, the `design-reviewer` on the plot, `qa pass charts`. The session leads (Fable 5.2 at `high`).

### 13.5 Deferred

- A chart that opens on a preset shows no sign of its later values beyond an enabled ►: the presets end today (CJ) and "No values in this range" has no second line. The owner's to weigh; a new chart opens on 3M.
- One mistyped year after today (2062 for 2026) stretches All to it, as one before today already did; before this section it was dropped and counted in the preview.
- The sentence counts the later days drawn, the preview's "{n} after today" the later readings: two values written for one later day read 1 and 2.
- A dense later run that alternates far up and down draws as hatching.

### 13.6 The option (asked 2026-12-22)

**Status: DONE.** S13b: `8f2768af`, on the same branch and pull request — `dart analyze lib test` clean, the whole suite **24,584 passing, 21 skipped**, no golden changed. One `reviewer` on it found nothing that loses data or changes a chart without the field; what it changed is CQ's last sentence, a test of ► that held under any choice, and the new flow's waits — `f9dd4835`, gated on the suites it reaches. The device pass is green on `d5e2ca88` (`emulator-5556`, 2026-12-22): `qa pass charts` 11 of 11 with the new `11_after_today_option`, `qa errors` clean. For the owner: the look of the row on the phone, the German and Romanian words, and the merge.

The owner, on the built branch: "make it an option to display dates after today in a different way." Offered four readings, he took three choices per chart. CO is his; CP to CU are the lead's readings.

| | Decision | Not taken |
| --- | --- | --- |
| CO | **A chart says how its values after today are treated**: *Dashed* (CH to CN as built, and what a chart without the field reads as), *Like the rest*, *Not drawn*. | A switch of two: no way to leave out a note's planned numbers, or §13.5's one mistyped year. |
| CP | **Like the rest is ordinary in everything**: the solid line, the dots, the average, every fact, the latest mark, the readout at rest and the sentence take a later value as a measured one — such a chart has no today. | A look only, the facts still stopping at today: the line would say measured where "Latest" does not. |
| CQ | **Not drawn is not folded**: the later readings leave the series as W had it, so All ends today and ► has nothing to step to. The preview still counts them, and a chart that finds nothing else says "Every value found is dated after today" (`chartOnlyFutureLine`, back from CN's retirement for this one case). | Folded and skipped by the plot: All would stretch over days that draw nothing. |
| CR | **The windows stay CJ's in all three**: a preset ends today. Under *Like the rest* All's facts reach its last value, as its plot does. | Presets that end on the last value under *Like the rest*: "3M" would no longer be three months. |
| CS | **Stored as a view**: `"later"` in the payload, `alike` or `hidden`, absent for *Dashed*; an absent or unknown one reads as *Dashed*; `v` stays 1. A build without the option draws as it does, and a save there drops the field. | `v` 2: every chart that carries the option would be "made by a newer version", only deletable, on a phone not yet updated. |
| CT | **A value's preview does not follow it**: CN stands in all three — the sheet tries one way of writing and reads through a chart of its own. | — |
| CU | **The row is the last of the setup's options**, under Opens on: a menu row "After today". | Beside the average switch: every row below it would move. |

**The spec** — `ChartLater { apart, alike, hidden }` as `SavedChart.later`. `ChartSeriesReading.fold(later:)` is the only place that branches: `hidden` counts a reading after today and drops it, `alike` leaves `laterFrom` at the length. The plot, the facts, the readout and the page read `laterFrom` as before. `factsFor` under All ends on the later of today and the series' last day — clipped by `laterFrom`, so *Dashed* reads as it did. An edit of the option refolds without a scan (`ChartBloc._readsDiffer`). Words `chartLater`, `chartLaterApart`, `chartLaterAlike`, `chartLaterHidden`; ids `chart-setup-later` and `chart-setup-later-<name>`.

**Must not change** — §13.3 whole. A chart without the field: its payload's bytes, its plot, its facts and its sentence, bit for bit. The preview's rows and counts in all three.

## 14. Buckets and bars (issue #14, 2026-12-22)

**Status: DONE.** Branch `feature/14-chart-buckets-bars`, stacked on `feature/12-chart-values-after-today`. S14a `f4cf24f5`, S14b `eba963a4`, S14c `196e4b64`; each read by one `reviewer`, S14b and S14c by the `design-reviewer` as well, and their findings — none on a daily chart, one of severity 3 (a week's name cut under the ✕ with several series) — answered in `0948777d`, `a6bc7128` and `2068c656`. The gate on the last tree: `dart analyze lib test` clean; the whole suite **24,730 passing, 21 skipped** and one golden of this section's own red by design (the weekly page at rest, whose caption now keeps the reading name's two lines), redrawn and green in the three chart golden suites; no golden of a daily chart changed in any slice. The device pass is green on `2068c656` (`emulator-5556`, 2026-12-22): `qa pass charts` 12 of 12 with the new `12_bars_and_buckets`, `qa errors` clean. For the owner: the look on the phone — a later bar's dashes in the light inks, a goal line's casing over bars, the dense form at the phone's pixel ratio, the cursor's box across narrow weekly slots, TalkBack on the plot, on the disabled average and on a week's row; the setup's length on a small phone with a navigation bar (After today and the hint under it need a scroll); the German and Romanian words ("Grupare după" wraps from text scale 1.3 at 360 dp); and the merge, after #13's.

The owner: "improve the chart in any way you can … make the chart engine powerful, use good performant and clean code and use good programming patterns." The engine already keeps §4.7's six rules behind its two blocs, so the lead offered capability; of four (buckets and bars, pinch and pan, a trend and forecast, a clean-up pass) he took buckets and bars. CV is his; CW to DH are the lead's readings.

### 14.1 Decisions

| | Decision | Not taken |
| --- | --- | --- |
| CV | **A chart can group its values by week or by month, and can draw bars.** Two fields, each free of the other: a line of monthly averages and bars of daily totals are both charts. | — |
| CW | **The bucket is the chart's, not a series'**: one resolution on x. | Per series (a daily line over weekly bars): two resolutions on one axis and a readout with two dates. |
| CX | **One fold, over the bucket**: K's fold takes every reading of the week or month as it takes a day's — Total its sum, Average the mean of its readings, Last its last, Highest and Lowest its extremes. | A second fold per series (the day's, then the bucket's): two settings to explain, for "the average of daily totals". |
| CY | **A week starts where the calendar's does**, read with a weekly chart's notes and carried by the read; a chart of days or months never asks. | ISO weeks whatever the setting: two kinds of week in one app. |
| CZ | **A bucket is in the window when any of its days is.** The window is widened to whole buckets once; the plot, the facts, Values, the window's label and the arrows read that window. | Values folded from the window's days only: a chip would fold again (§4.7 rule 3). A label that keeps the days asked for over bars that hold more. |
| DA | **The bucket that holds today is measured, from its readings up to today**; a bucket that starts after today is a later one (CH). Under *Dashed* a reading after today inside today's bucket is counted and not drawn. | A hollow part stacked on today's bar. |
| DB | **The 7-day average is a daily chart's**: with a bucket its switch is off and disabled. On daily bars it is a line over them. | An average over n buckets: a second number to choose. |
| DC | **Bars stand on zero, side by side per bucket** in the chart's order, and a bar chart's axis starts at zero. | Stacked: right for parts of a whole, which nothing says the values are. An axis fitted to the values: a bar's length would lie. |
| DD | **Never more bars than pixels** (§4.7 rule 2): where a slot is narrower than the look's least width, a series draws at most one column per pixel, at that pixel's highest value. | — |
| DE | **Stored as definition**: `"bucket"` is `week` or `month`, absent for a day; `"kind"` is `bar`. A payload is written at the lowest version that holds it — `v` 2 with a bucket, else 1 — and read up to 2. A build without them lists a bucketed or a bar chart as made by a newer version and never writes it back (Z). | `v` 2 for every chart: all of them unreadable on a phone not yet updated. The bucket as a view at `v` 1: an older build would draw daily values, and a save there would drop it. |
| DF | **A value's preview stays daily** (CT's reason). | — |
| DG | **One window, computed once**: the bloc computes it beside the facts and the state carries it; the page computes none of its own. | Two computations that must agree, as `factsFor` and `chartWindowOf` do today. |
| DH | **The look is `docs/note-charts-specs/bars.md`** (L58 to L77, the `designer`'s, 2026-12-22), with three readings of the lead's: L62 is not built — no value is below zero (§9's negative number), so the dense form keeps a column's highest; L76 is BB's rule — a bucket's row opens the note its value is credited to, the last reading's but for Highest and Lowest; L77 is overturned — the sentence of a bucketed chart names the bucket after a comma, with no preposition (`chartSpokenLatestBucket`), one key for a week and a month. Four more came from the kit's reviews and stand in the spec beside them: bars before lines (a group outgrows its share before the dense form takes over, so a goal never changes a chart's form), the dense form's bridge over a missing day, dense lines faded under the average, and a zero value that draws nothing. | L77 as specified: "Latest 1,184 on December 2026", and its like in German and Romanian. |

### 14.2 The spec

**The model** — `ChartBucket { day, week, month }` as `SavedChart.bucket`; `ChartKind.bar`. The payload per DE.

**The fold** — `ChartSeriesReading.fold(bucket:, weekStart:)` groups by `chartBucketStart(day, …)`; `days` holds each bucket's first day, so every binary search, fact and step stays a matter of days. DA in the same loop; `laterFrom` is the first bucket that starts after today. Over a bucket the `average` is the values' own.

**The window** — `chartWindowOf(…, bucket:, weekStart:)` widens to `chartBucketStart(first)` … `chartBucketEnd(last)`, the identity for a day. The bloc computes it (`ChartReady.window`) and reads the facts with `factsBetween` over it; `factsFor` leaves. A weekly chart's window steps by its days whatever its ends — four weeks that are also a February are no month, or ◄ would not undo ► — and every other window as `stepped` does. A read held under a refold keeps the chart that read it, so a new bucket never widens the old fold. The fold dates no bucket before the reader's first day.

**The kit** — `SeriesPlot(bucket:, weekStart:)`. The kind is read by the geometry's builder and nowhere else: the painter draws what a series' marks hold, and the cursor and the readout take a mark's x and day from the geometry. A slot is one bucket on x, every slot of one width — a month of 28 days as wide as one of 31. A bar chart, and a line over weeks or months, place a mark at its slot's centre, and x then runs from the first slot's start to the last one's end; the date row reads the same x. A daily line is drawn as it is today, bit for bit. Bars per DC and DD, their look in `docs/note-charts-specs/bars.md`.

**The surfaces** — the setup gains "Type" and "Group by"; the average switch per DB; the value sheet's "Several on one day" follows the bucket in its words. The readout and Values name a bucket by its days or its month. The sentence is as it is, over buckets.

### 14.3 Must not change

§5, §11.3, §12.3, §13.3 and §13.6's whole. A daily line chart: its payload's bytes, its goldens, its facts and its sentence, bit for bit. The preview's rows and counts. No chart package. The kit imports nothing of notes.

### 14.4 Slices

| Slice | What | Needs |
| --- | --- | --- |
| S14a — the data | the model and the payload (DE), the fold (CX, CY, DA), the window and the bloc (CZ, DG), the service's week start; their suites | — |
| the look | the `designer`: `bars.md` — the bar, a later bar, the cursor on a bar, the dense form (DD), a line's mark over a bucket, the setup's two rows, a bucket's name in the readout and in Values | CV to DG |
| S14b — the kit | slots on x, the bar builder, the painter, the cursor, the date row; geometry suites and goldens | S14a, the look |
| S14c — the surfaces | the setup's rows, the value sheet's words, the readout, Values, the words in three languages, the page's goldens, the QA flow, the references | S14b |

Each slice: one `implementer`, then one `reviewer` on its commit; the `design-reviewer` on S14b and S14c built; `qa pass charts` after S14c. The session leads (Fable 5.2 at `high`).

### 14.5 Deferred

- A Total fact for a series that folds by total: the facts stay Latest, Change, Low, High and Average, over buckets.
- Stacked bars; a hollow remainder on today's bar (DA); a bucket per series (CW); an average over buckets (DB).
- A zero value and an empty bucket look alike at rest; the cursor tells them apart. The gaps inside a group of bars differ by a device pixel at a ratio of 2.625.
- Offered with this and not taken: pinch and pan, a trend with a forecast, the clean-up pass over §9's page and data-path lines.

## 15. The view a chart was left on, and a review of the whole (2026-12-22)

**Status: DONE.** On `feature/14-chart-buckets-bars` (pull request #15). The view: `8af51d3e`, read by one `reviewer`; its findings and the whole-feature review's are answered in `3c3133c2`. The gate on that tree: `dart analyze lib test` clean, the whole suite **24,782 passing, 21 skipped**. The device pass is green on `3c3133c2` (`emulator-5556`, 2026-12-22): `qa pass charts` 12 of 12 with `01_chart` and `09_timeframe` rewritten for the kept view, `qa pass charts_large` 1 of 1, `qa errors` clean. For the owner: the kept view on the phone (a chip, a window, a step; after closing the app), the three behaviours §15.2 names as by design, and the merge of #13 then #15.

The owner: "Custom filter is not saving … do an in depth review and make sure basic features are respected." Nothing was lost in the store: a window picked on the page was a view (CB), and an Opens on saved from the page's Edit was not shown until the page was opened again — S11's reading in §12's status line, which §12.2's bloc paragraph contradicted. Asked, he chose "Reopen as I left it". DI is his; DJ to DL are the lead's readings.

### 15.1 Decisions

| | Decision | Not taken |
| --- | --- | --- |
| DI | **A chart reopens on the view last shown on it, on this device only**: a preset as the preset (it keeps ending today), a window — picked or stepped — as its two days; at a launch restore and from a note's Chart action too. It replaces CB's "forgotten when the page is left"; BA's and CB's "a pick writes nothing into the chart" stand. | A pick that becomes the chart's Opens on (offered): a chart write per pick, which can win a merge over an edit made on the other phone. Only showing an Edit at once (offered). |
| DJ | **Kept as one `user_settings` row per chart**, `chart_view_<id>`, the `note_position_` precedent: per database, never synced, not in the backup. Written at every pick. | One JSON map under one key: every pick rewrites all of it. A table: a migration for a view. The backup: a view restored over a chart edited since. |
| DK | **The kept view holds only while the chart's Opens on is the one it was picked over** — the row carries it. Another Opens on (saved here, pulled, restored) is what the chart opens on, and the row is dropped; on an open page it takes the view over at once. Any other edit leaves the view. This replaces S11's reading for a changed Opens on, and §12.2's sentence now holds. | Clearing the row from every place that can change an Opens on. A kept view that outlives a new Opens on: the setup's row would seem to do nothing. |
| DL | **A view equal to the Opens on is no row; a row that does not decode strictly is no memory** and is deleted. A stepped window is kept as its days, also where it ends today. | A stepped window that lands on today turning back into its preset: the page itself shows it as a window. |

### 15.2 The review

Two `reviewer`s read the feature as it stands — the engine and its data; the pages, the sheets and the plot kit — for what a basic use relies on. No data is lost and no stored chart is read differently: a payload from before this branch encodes to the same bytes, and the store, the backup and the folds hold for this branch's fields. Fixed in `3c3133c2`:

- The Charts list's rename wrote the list's copy of the whole chart, so a rename made between a pull and the list's reload put the old definition back as the newer edit (older than this branch). `ChartService.rename` now builds it from the row as stored.
- An open weekly chart kept its weeks after the calendar's first day changed: it asks on coming back to the front, and reads again only when the day differs.
- A new Opens on that also changed what is read showed the new chip over the old plot until the read landed; a pick's write could reach the database switched to in between.
- The store's and the backup's suites carried none of this branch's fields; they now carry a window, a bucket, `later` and a bar.

By design, and each can read as a fault on the phone: a weekly or monthly chart draws whole buckets, so a saved window of 3–9 Dec shows December while the setup's row says "3 – 9 Dec" (CZ); under Dashed, a value later in today's week or month is neither drawn nor counted once the chart is grouped (DA); a weekly or monthly line with every other bucket empty is dots joined by dashes along its whole length (L69).

### 15.3 Must not change

§14.3's whole, and: no pick, step or recalled view writes the `charts` table or a chart's CRDT fields; `chart_view_` stays off the backup's settings list and out of sync; a range change stays synchronous; a memory that fails never fails a chart.

### 15.4 Deferred

- The chips name the Opens on for the first frame or two of a page whose kept view is still being read: a cache warmed with the store's list would end it.
- Closed by §16 (DV), as it stood before: a row is left behind by a chart deleted on the other device, and by a pick whose write lands after a delete. The sweep takes both at the store's next load.
- A page handed a stale copy of its chart drops a row picked over the newer Opens on; no route hands one today.
- On a weekly chart ◄ cannot reach the first week of 1970, nor ► the last of 2100: the widened window is clamped to the reader's years and its step leaves them.
- Closed by §16 (DT), as it stood before: while a weekly chart loads, its window is widened on Monday; under another first day the line's label moves by a day when the read lands. The page's Timeframe sheet reads the calendar's look once, as the page opens.
- Closed by §16 (DN), as it stood before: a backup restore encodes each readable chart again, so a `later` or a `range` a newer build wrote comes back as this build's default (CS covers a save; a restore is not one).
- The readout's month template picks the longest name by characters, not by width; the cursor's reading is never spoken (the plot's sentence is).

## 16. A clean-up pass (issue #16, 2026-12-23)

**Status: DONE #16.** Branch `feature/16-chart-cleanup`, stacked on `feature/14-chart-buckets-bars`; its pull request is the owner's to merge, after #13 and #15. S16a `e0ba5b52`, S16b `15f9f796` and S16c `c31ea6c4`, each read by one `reviewer`; their findings answered in `e0e80f2e`; the fixture `694e6721`; the structure `2defa6ee`, on which the whole suite is **25,253 passing, 21 skipped** and `qa pass charts` (12 of 12) and `charts_large` (2 of 2) are green on `emulator-5556`. Open, the owner's: DM to DW are the lead's readings; the phone look.

The owner, on the lead's list of what the feature still owed: "Please fix the tech debt and performance, use fable for harder decisions." DM to DW are the lead's readings.

### 16.1 Decisions

| | Decision | Not taken |
| --- | --- | --- |
| DM | **A save lands on the chart as stored, field by field** — the checks' EH. The setup hands over the chart it opened with; what the person left takes the stored value, what they changed is written. One unit each: the name, the kind, the notes, the date format, Opens on (range and window), the average, After today, Group by, and the values as one list. | The last write wins, as it was. A refusal that asks: a second sheet about a merge the person never saw. A merge per value: the stored list may have been cut or reordered, and a value has no identity to match by. |
| DN | **What a payload holds that this build does not read is kept**: an unknown key of the chart, of its source or of a value, and a `later` or a `range` whose name it does not know — such a `range` with the `from` and `to` beside it. An entry that could not be written back (a number past a double's reach) is not kept: it would refuse every save. It is written back after this build's own keys — a `range` in its place — so a payload that holds none encodes to the bytes it does today. A field edited here is written as edited. §4.1's rule for `v` stands: a definition still bumps it. | A `v` per view (CS's reason). Keeping the stored text and patching it: two truths of one chart. Keeping a view of the wrong type: that is damage, not a newer build's value. |
| DO | **Readings are remembered per value**: the note, its text's length and hash, the value's mode, key and phrases, the date format. A pass scans a note only for the values not remembered, so a second value added does not read the first again and a value's preview shares the page's readings. `readingCacheSize` 256. | Per list of values, as it was. |
| DP | **A read on the UI isolate gives the turn back inside a note**: the reader is a run that advances whole lines up to a budget of characters (`readSliceChars` 4,096 — sixty-four lines of prose can be a whole note), and the clock is asked after each step. A read makes at most one hop: off the isolate when its texts reach `isolateThresholdChars` or one of its passes reads a pattern, otherwise here, sliced. | A lower threshold: the cliff moves, and a hop costs a short note more than its scan. A budget in lines. |
| DQ | **The fold merges and does not sort**: a note's readings are remembered ordered by day; the fold merges at most eight ordered runs and folds each bucket as it passes, with no object per reading. A note handed over unordered is ordered on the way in. Its answers are the old fold's, pinned against it over seeded inputs. | Typed columns for a note's readings: every suite that builds one would change for a gain the merge already takes. A remembered fold per chart: a reopen would still load the texts to know they had not moved. |
| DR | **Today moves when the chart is back in front**: resumed or uncovered, it reads again if the day it was read on is past — no scan, the readings are remembered by content. The Report's rule (`askAgain`). | A timer to midnight: a pending timer in every open chart, for a page that is watched over midnight. |
| DS | **The bloc knows no source**: whether changed notes touch a chart is the data service's answer. Every other `switch` on the source stays — sealed and exhaustive, it is the compiler's list of the places a second source must visit. | A reader interface with one implementation: it would hide that list before there is a second source to shape it. |
| DT | **The week start is known before the read lands**: the bloc asks it with the kept view, for a weekly chart only — and when an edit makes a chart weekly — and the loading state carries it, so the window is widened once; a read of days or months teaches it nothing. The page reads the calendar's look again each time it is back in front, keeping the last one when a re-read fails; the Timeframe sheet still waits for one read. | The sheet reading the look as it opens: a tap would wait on a read (`timeframe.md` §2). |
| DU | **Values is merged, and the readout measures once**: the index is a merge of the values' ordered days from their ends, a section's bounds found once per section; the readout keeps each template's width per text, style, scale and bold setting. | — |
| DV | **A kept view goes with its chart wherever it was deleted**: after each load of the list the store drops the `chart_view_` rows of charts it does not list. A failure costs nothing (§15.3). | A sweep at launch only: a pull's delete would wait for a restart. |
| DW | **Files by job**: the read pass and its scheduler leave `chart_data_service.dart`; the payload codec is a part of the model; the axis fit and the line builder are parts of the geometry, as the bars are; what bounds the data's work is `ChartLimits`, apart from `ChartMetrics`' dp. Lines moved, nothing else. The two sheets and the page stay whole: under the 1,500 lines `flutter-principles` §1 cuts at, and a State with a long `build` is cut as a base and mixins, which costs more than it gives at 900. | — |

The large QA fixture gains a chart read by a pattern, so §9's "only reasoned" is measured by `charts_large`.

### 16.2 Must not change

§15.3's whole, and through it §14.3, §13.3, §12.3, §11.3 and §5. A payload that holds nothing unread: its bytes. The fold's answers — days, values, sources, `laterFrom`, `afterToday` — for every input. A value's readings of a note, whatever other values are read beside it. Nothing is read while a chart is not in front. `ChartService.rename`, `reorder` and `delete` as they are; a chart this build cannot read is still never written.

### 16.3 Slices

| Slice | What |
| --- | --- |
| S16a — the store | DM, DN, DV |
| S16b — the read | DO, DP, DQ; the read pass in its own file (DW) |
| S16c — the page | DR, DS, DT, DU |
| the fix pass | what the three reviews found |
| S16d — structure and the fixture | DW's parts — the codec, the geometry, the read pass — and `ChartLimits`, moved last so that nothing but lines moves; the pattern chart in `charts_large` |

S16a to S16c: one `implementer`, then one `reviewer` on its commit, their findings answered in the one fix pass. S16d's moves are checked by the gate and a count of the lines moved. Then `qa pass charts` and `qa pass charts_large`. The session leads (Fable 5.2 at `high`).

### 16.4 Deferred

- DM's unit is the list: a value or a note removed on the other phone while the setup stood open comes back when the person edits that list here.
- The Dates sheet's counts still read a note in one piece between turns (`ChartDataService._countSliced`); DP sliced the chart's read only.
- A weekly chart's first frame is still widened on Monday, until the recall lands; a pick taken inside that recall moves a custom window's label by a day once. Its kept view waits for the week start (one state for both), and an open asks the setting twice.
- A cover that lands while a weekly or a stale chart's return is still waiting lets that one read start under it — the bloc hears the cover after the event in hand. Older than this pass; a daily chart awaits nothing there.
- A failed chart back in front on a later day is not read again (DR reads over a held read), and `_ChartView._empty` takes its today from the clock, not from the reader.
- A system font change leaves the readout's measures until its next rebuild.

## 17. Negative numbers, a leading decimal mark and reference lines (issue #18, 2026-12-23)

**Status: DONE #18, pull request #19.** Branch `feature/18-chart-negatives-lines`, stacked on `feature/16-chart-cleanup`, code through `5e0b7d8e`: analyze clean, 25,412 tests passed and 21 skipped. Device pass on it (2026-12-23, `emulator-5556`): `charts` 13 of 13, `charts_large` 2 of 2, `qa errors` clean. Each slice was reviewed on its commit, then the look, then the sign rule and the fixes once more; the sign rule took four forms on the way (DX's "Not taken" keeps the three it left). What was left is §17.6, what is the owner's §17.8.

The owner, as the last update before the chart branches merge: "negative number compatibility", "digit compatibility" — by his answer, `.5kg` reads 0.5 and nothing else about a number moves — and "a way to create straight lines or reference lines … (Like goal for weight loss chart and so on)"; told that a value already has a goal: "The idea is to make the system very scalable, so we could add optional named reference lines, so we do not enforce the goal all the time". DX to EA are the lead's readings. EB to EO are the design he named extra effort for (`fable-max`); none was confirmed one by one.

### 17.1 Decisions

| | Decision | Not taken |
| --- | --- | --- |
| DX | **A minus glued to a number is its sign, in a chart only, where it opens and no number stands to its left**: `-` or `−`, directly before the number. It opens at the line's start, after a space, after `(` `[` `{` `:` `=` `\|` or a list's `,` `;` — emphasis marks before it skipped, a blanked date or hidden text never an opening. And it is no sign when a digit stands before it in its own word (`set 1:-80kg`) or, where it starts its word, in the word before (`80kg -85kg`, `07:30 -80kg`): that is a range. What starts anew lifts that: a bracket, a table's `\|` or a list's `,` `;` directly before it, and a word before the space that ends in one of them or in a caption's `:` or `=` (`week 3: -0.8kg`). A blanked date holds no digit, so `13.12.2026 -5kg` is −5. In pattern mode the sign is judged inside the captured text alone: a minus the pattern captured counts. Closes §9's first item. | The checks reading a sign too: a check's verdict is kept behaviour (§5), a chart's value is read again each time. A spaced minus as a sign: it is a list's bullet and a separator. An en dash as a sign. A list of what may not stand before it, as first built: `20%-30%` read −30 and `~~80~~-85kg` read −85 (S17a's review). A space or a colon opening whatever stands before it, as built second: `80kg -85kg` read −85 (S17c's review). A sign after a time or a numbered list's marker (`07:30 -3`, `1. -5`): there a minus is more often a dash, so the text reads as it did. A look further left than one word, which would close `80 kg -85 kg` (80 and −85, the unit hiding the number): it costs a line of two values its second sign (`weight 80 kg change -0.5 kg`), the commoner line. |
| DY | **A number may begin with a full stop** (the owner): `.5` is 0.5 where the stop opens as a sign does, or follows a sign; what follows it is always decimals (`.500` is 0.5). U stands for the rest: `92.500` is 92500. A goal's field, a whole text, takes either mark first. | A leading comma: it is what separates a list — `80kg (x5),85kg (x3)` read 0.85 (S17a's review). The stop after a letter: `approx.5kg` is five. A lone `.ddd` as a thousands group: no group can lead. |
| DZ | **A goal takes a sign**, typed as a value is. Supersedes AT's "no sign". | — |
| EA | **Below zero the axis and the bars mirror what they do above it**: where nothing drawn is above zero the axis stops at zero at the top (BO's floor, turned over; a chart of zeros keeps its span), and `bars.md` L62 is built — a bar below zero hangs from the baseline, rounded at its far end, and the dense form keeps per column the value farthest from zero. | A symmetric pad over an all-negative chart: a line named "0.5" over values that never reach zero. |
| EB | **A chart may hold reference lines: the chart's own list, each a number and an optional name of the person's, drawn in one neutral ink.** Four values share one axis, so a level belongs to the axis. | On a value: it would take the value's ink and need the value to have an identity (DM: it has none) — a value's own line is its goal. Both: two places to add one thing. |
| EC | **The goal stays exactly as it is** — its key, its row, its flag, "To goal", the readout and the sentence. It was always optional; a line is now the way to mark a level that is no destination, so nothing forces the word or the fact. | The goal as a kind of line, or migrated into the list: every stored goal's bytes would move, the first charts build would drop or refuse it, and its fact needs the tie to a value a list entry cannot hold. A switch that hides "To goal". |
| ED | **Stored as a look: `"lines"` on the chart, absent when there is none; it never moves `v`** (CS's rule, DN's reading of §4.1: a line changes nothing that is read, folded or counted — a build without it draws the same chart less its annotations). The first charts build draws such a chart without its lines, and a real edit or a rename there drops them; every build from this merge on keeps them. | `v` 3: every chart with a line "made by a newer version" on a phone not yet updated, where the only action is a delete that syncs. Inside a value's object: EB. |
| EE | **A line can never cost the chart, and an entry's `type` is the only gate.** An entry without `type` is a level line; an entry with a `type` is a later build's — kept, written back, not drawn; anything else is damage and is dropped. A later kind is a new `type`; what an untyped entry means never changes, and the order between kinds means nothing — a write puts kept entries behind the read ones. | Refusing the chart over a line (the goal's rule): a whole definition lost to an annotation. Dropping what is not read. A `v` per kind of line. |
| EF | **The lines are one unit of a save** (DM's tenth): every untyped entry, read or kept past the cap, goes with it, and a later build's typed entries are always the stored ones. | A merge per line, or an id per line: DM's reason; an id can be added later as an entry's own key. |
| EG | **Six lines; a name of at most 32 characters, optional — a line without one is known by its number; the number typed as a goal is (DX to DZ) and under 1e15 in size; two lines at one number are two lines.** | A required name: a held Done for "just a line at 2,000". Refusing duplicates: a message for a harmless case. Four, as the values: a pressure chart already wants four. No cap: the plot's legibility is the bound. |
| EH | **A line joins the axis as a goal does**: taken into the fit when within `goalReachSpans` of the values — measured from the values alone, never from a goal or another line — and otherwise out of reach, above or below. Bars the same. | Always fitted: L5's reason, six times. Never fitted: a line just past the values would vanish. Reach from the stretched axis: lines would chain it outward. |
| EI | **Drawn as the goal's line in a neutral ink**: its dash and weight, `outline`, under every value's marks on a line chart, over the bars with L66's casing. | `onSurfaceVariant`, as first built: in dark it is the lightness of the first ink's goal line, and in light it stood louder than the data (the look's review). A colour per line (deferred: a look an older build may ignore). Solid: it would read as a gridline or as data. Under the bars: L66's reason. |
| EJ | **The number stands in the labels' column on its line; the name stands in a key under the date row**, name and number per line, highest first, an arrow in place of the dash where the line is out of reach. | The name inside the plot: at 200 % a label is 36 dp high over the data, and one that yields to another would have no place at all. The name in the column: it would take the plot's width. An arrow on the date row: that end is the lone goal's. |
| EK | **One rule for every marked label**: goals in the chart's order, then lines in stored order, each shown unless it is nearer than one scaled caption line to one already shown; a gridline's label is shown unless that near to any goal or line drawn. Its line is always drawn. Closes §9's "two goals close together overlap their labels". | Pushing labels apart: ten labels of 36 dp do not fit 200 dp, and a number off its line needs a leader. Overlap, as it was. |
| EL | **A line has no fact and no place in the readout; the plot's sentence names it.** | A distance to each line: that is the goal, enforced again. The cursor's readout naming lines: they are the same on every day. |
| EM | **Edited in the setup, in a section of its own under Values**: a row per line as a Values row is, "+ Add line", a sub-sheet of two fields. The value sheet is not touched. | One row opening a list sheet: two levels to add a line. In the value sheet: EB. |
| EN | **No order by hand**: the setup lists lines as added; the key and the sentence go by number. Stored order means nothing, which is why kept entries can be written last. | A drag handle: Notes and Values have none, and an order would have to mean something on the plot. |
| EO | **Two runs for the lines**: the store and the kit; then the surfaces. | One: eight items and a new sheet against 150 turns. |

### 17.2 The spec — a chart's number

The checks' number (`CheckNumbers.numberSource`, U) is the one body; the chart composes a sign and a leading mark around it in one place of its own, which the label expression, the pattern mode and the goal field all use. A check reads as before: `weight -3 kg` is 3 there. On a dated line, label `kg`:

| Reads | Text |
| --- | --- |
| −5 | `-5kg`, `-5 kg`, `−5kg`, `kg -5`, `kg: -5`, `kg:-5`, `kg = -5`, `(-5kg)`, a table's cell however it is padded (`\|80\|-5kg\|`), `week 3: -5kg`, `**-5kg**` |
| 5 | `- 5 kg` (a bullet, a spaced dash), `kg - 5`, `kg-5`, `x-5kg`, `3-5kg`, `)-5kg`, `kg –5` (an en dash), `13.12.2026-5kg`, `**13.12.2026**-5kg`, `~~80~~-5kg`, `07:30 -5kg`, `set 1:-5kg`, `1. -5kg`; `20%-30%` and `20% -30%` are 20 and 30, `80kg -85kg` 80 and 85; `-5kg,-6kg` is −5 and −6, `13.12.2026 -5kg` −5, `weight 80 kg change -0.5 kg` 80 and −0.5 — and so `80 kg -85 kg` is 80 and −85 |
| 0.5 | `.5kg`, `kg .5`, `kg: .5`, `(.5kg)`, `**.5kg**`, `.500kg`; `-.5kg` is −0.5; `-0kg` is 0, never −0 |
| as before | `,5kg` and `approx.5kg` 5, `80kg (x5),85kg (x3)` 80 and 85, `0.500kg` 500, `92.500kg` 92500, `kg 1,2,3` 1.2, `80kg x 5, 85kg x 3` 80 and 85 |

A pattern `t (-?\d+)` reads −5 on `t -5`; `(\d+)` reads 5 on `-5`; `-\d+` with no group reads −5 on `x-5`. No payload key and no version moves: a goal below zero was never refused by the codec.

### 17.3 The spec — reference lines

**The model** (`lib/models/saved_chart.dart`) — `final class ChartReferenceLine extends Equatable`: `name` (`String`, `''` for none), `at` (`num`, finite, under `ChartLimits.valueMaxMagnitude` in size), `unread` (`Map<String, Object?>`, the entry's keys this build does not read). `const ChartReferenceLine({this.name = '', required this.at, this.unread = const {}})`; `copyWith({String? name, num? at})` carries `unread`; `props` `[name, at, unread]`. `SavedChart.lines` (`List<ChartReferenceLine>`, default `const []`, unmodifiable as decoded) after `series` in the constructor, `copyWith(lines:)` and `props`. The entries this build does not read live in `SavedChart.unread['lines']` (a frozen list), so every path that already carries `unread` — both sheets' drafts, `copyWith`, `landOn`, a restore — carries them with no new field.

**`landOn`** — `lines: listEquals(lines, from.lines) ? stored.lines : lines`; `unread` as today (the stored chart's), so a later build's entries are never the draft's. An untyped line kept past the cap is part of the lines' unit and goes with whichever side's lines are written: with the stored chart's it was lost, or written twice, when the other phone moved the cut (S17b's review). The field count in `saved_chart_test.dart` moves by one.

**The payload** — `"lines"` is written after `"series"` and before the kept keys, only when a line or a kept entry exists:

```json
{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"]},"range":"m3","average":true,
 "series":[{"name":"Weight","mode":"label","key":"kg","fold":"last","goal":85,"colour":0}],
 "lines":[{"name":"Start","at":95},{"at":-2.5},{"type":"band","name":"Healthy","from":60,"to":70}]}
```

Encode: per line `{"name": name` when not empty`, "at": _wholeAsInt(at), ...unread}`; then `unread['lines']`' entries as stored; the trailing kept-keys loop skips `lines`. A line whose `at` is not finite or past the bound is left out, as a goal that is not finite is; `lines.length <= maxLines` is `assert`ed, not refused. `"lines"` joins `_chartKeys`.

Decode, entry by entry, in stored order — nothing here throws `_Unreadable`:

| Stored | Read as |
| --- | --- |
| `lines` absent or `null` | none |
| `lines` not a list; an entry that is no object; a `type` that is neither a string nor `null` (`null` is no type) | damage: dropped, not kept |
| an entry with a string `type` | kept whole (`_frozen`; one holding a number past a double's reach is dropped, DN) |
| no `type`, `at` a finite number within the bound | a line: `name` through `_viewOnly<String>(…, '')`, any other key to its `unread` |
| no `type`, `at` absent, no number, not finite or past the bound | damage: dropped |
| a readable line past `maxLines` | kept whole, read when there is room |

Encode then decode is stable: read lines first, kept entries after, the same split on the way back. A name longer than the limit is read as stored; the limit is the sheet's.

**The version** — `payloadVersion` stays 2 and `writtenVersion` does not look at `lines`. §4.1's rule holds as DN reads it: a definition bumps `v`; a line is none. The rule this section adds: **a change to what a line means is a new `type`, never a new key on an untyped entry and never a `v`.**

**Limits** — `ChartLimits.maxLines` 6 · `ChartLimits.lineNameMaxLength` 32. The number's size is `valueMaxMagnitude` (1e15, under 2^53, so `_wholeAsInt` is exact for it); its typed length is the goal field's.

**What re-reads** — nothing. `ChartBloc._readsDiffer` is not touched; `lines` is in `SavedChart`'s equality, so a redefine redraws from the held read.

**The kit** — knows no `SavedChart`: the page maps. `SeriesPlotReference(value: double, name: String)` beside `SeriesPlotSeries`; `SeriesPlot(references: const [])`; `_sameFit` compares the references' values.

- *Fit*: `SeriesAxisFit.of(…, references:)` runs each value through the goal's own reach test and `lo`/`hi` stretch, after the goals; `fit.references` is a `SeriesGoalPlace` per line (`none` on an empty fit). A multiple at an in-reach line's value is no gridline. `fromZero` and EA apply as they do to a goal: a line below zero under bars that stand above it widens the axis below the baseline, as a signed goal does.
- *Geometry*: `_goalOf`'s snap and dash become one helper both use (the goal's output unchanged). The geometry holds `referenceYs` (`List<double?>`, null out of reach), one `referencePath` for all of them, and `referencesOverMarks` — true from the bar builder, so the painter never asks the kind.
- *Paint*: `SeriesPlotInks.reference` = `scheme.outline`, in its `==` and hash. Order: grid, baseline, **lines (line chart)**, every value's marks, **lines over their casing (bars: `ground`, `goalLineWidth + 2 × lineCasing`)**, every value's lines. One draw call, two over bars; nothing allocated in `paint`.
- *Labels' column*: an in-reach line's number in the goal label's style (`onSurface`, weight 500), no glyph; the gutter measures it. Placement per EK in one pass that replaces the `goalYs` check.
- *The key*: in `SeriesPlot`'s column under the date row, only when `references` holds a line at a finite number (one that is not is no line: not drawn, not listed, not spoken), under `ExcludeSemantics`: `ChartMetrics.referenceKeyGap` 8 above; a `Wrap` (spacing `referenceKeySpacing` 20, scaled with the text: at 12 an unnamed line after another entry read as a range, "95 -- 93.25") of entries sorted by value, highest first, ties in stored order. An entry: a mark box as wide as the scaled goal glyph — two dashes of `goalDash` 4 / `goalDashGap` 4, 2 dp thick, growing with the box, in the reference ink, as boxes and not as an icon (a rule beside "95" reads as a minus), or `Icons.north_rounded` / `south_rounded` at the goal glyph's size where the line is above or below — then `legendMarkGap`, the name in the caption style (`onSurfaceVariant`, one line, ellipsis, flexible), a gap, the number (`onSurface`, 500, tabular, never cut). An entry is at most the plot's width. Every mark box is one width, and the key is shown while loading and under a message (dashes), so its height follows the definition, the width and the text scale only — never the data or a chip.
- *Words*: `SeriesPlotSpeech.line(name, value)` and `.lineUnnamed(value)`; `seriesPlotSentence(…, references:)` appends one per line after the values' parts, in the key's order, also where a range holds no value.

**The page** — `_ChartView.references` from the chart that is drawn (as `_seriesOf` takes its series); `card.dart` hands it to the plot and the sentence. Facts, readout, Values and the Charts list: untouched.

**The surfaces**

- *Setup* (`chart_setup_sheet.dart`): after the Values group, `FormSectionLabel(chartReferenceLines)` and a `FormRowGroup` — per line a `FormPickerRow` as `_buildValue` builds one: glyph `Icons.line_style_rounded` (a rule before "82.5" read as a minus, the key's own reason), spoken as the plot's sentence names the line, label the name (or the number when there is none), value the number (none when the label is the number), `singleLine`, no chevron, a tap opens the line's sheet, trailing `FormTrailingButton` ✕ (`remove`), removed by identity; then `FormActionRow` + `chartReferenceAdd`, disabled at `maxLines`, never hidden. Empty state: the label and the add row. `_blur()` and the `_sheetOpen` guard as `_openValue`; the draft and the dirty check hold `lines`. `ChartSetupFlow` is not touched.
- *A line's sheet* (`lib/widgets/chart_line_sheet.dart`, `ChartLineSheet.show(context, initial:) → Future<ChartReferenceLine?>`): the value sheet's shape — handle, header ✕ (`cancel`), title `chartReferenceLine`, `FormHeaderTextButton` Done (`eventDescriptionDone`) — over one `FormRowGroup`: `FormEntryRow` (glyph `label_outline_rounded`, hint `chartValueNameHint`, `lineNameMaxLength`, sentences, next; focused on a new line) and `FormEntryRow` (glyph `tag_rounded`, hint `chartReferenceNumberHint`, the goal's keyboard, formatter and length, done). Done is held until the number reads, with the spoken hint `chartReferenceNeedsNumber`; the name is trimmed; an unedited line returns `initial` itself; a cancel returns null.
- *One reading of a typed number*: the goal field's text, parse and formatter, as S17a leaves them, move to `lib/utils/chart_number_entry.dart` and both sheets call them — moved, not changed, with the "shown at open keeps the stored number" guard.

**Strings** (three ARBs together; `{name}`, `{value}` are `String`)

| Key | en | de | ro |
| --- | --- | --- | --- |
| `chartReferenceLines` | Reference lines | Referenzlinien | Linii de referință |
| `chartReferenceAdd` | Add line | Linie hinzufügen | Adaugă linie |
| `chartReferenceLine` | Reference line | Referenzlinie | Linie de referință |
| `chartReferenceNumberHint` | Number | Zahl | Număr |
| `chartReferenceNeedsNumber` | Enter a number first | Gib zuerst eine Zahl ein | Introdu mai întâi un număr |
| `chartSpokenReference(name, value)` | {name}: line at {value}. | {name}: Linie bei {value}. | {name}: linie la {value}. |
| `chartSpokenReferenceUnnamed(value)` | Line at {value}. | Linie bei {value}. | Linie la {value}. |

"Number", not "Value": a value is a series in this feature's words. The key holds no localized word.

**`SemanticsIds`** — `chartSetupLine(i)` `chart-setup-line-$i` · `chartSetupLineRemove(i)` `chart-setup-line-remove-$i` · `chartSetupAddLine` `chart-setup-add-line` · `chartLineClose` / `chartLineName` / `chartLineNumber` / `chartLineDone` as `chart-line-…`. The key has none: a flow reads the plot's sentence.

**Tests**

- `test/models/saved_chart_test.dart`: a chart without lines encodes to a pinned literal of today; the example above, both ways; the decode table row by row; a kept entry written after the read ones and stable over two round trips; a seventh line kept, read once one is removed; an entry's unknown key kept through an edit; `v` 1, and 2 with a bucket; `landOn` — left, changed, and kept entries always the stored ones; the field count.
- `test/services/chart_service_test.dart`, `backup_service_charts_test.dart`: a lines-only save writes, an unchanged one does not; a pulled lines edit survives a name edit here; a rename and a restore keep lines and kept entries.
- `test/bloc/chart_bloc_test.dart`: a redefine that changes only lines reads nothing (`noteReads`) and emits the new chart.
- `test/constants/chart_limits_test.dart`: the two constants.
- `test/widgets/series_plot_geometry_test.dart`: in reach stretches, out of reach changes nothing, two lines do not chain, a gridline at a line's value is left out, bars from zero and a line below it; without references the three §3 examples' fit and paths as today.
- `test/widgets/series_plot_test.dart`: EK — goal over line over gridline; six lines in de at 2.0 on 360 dp with no two shown labels nearer than a line and no overflow; the key's order, arrows, a 32-character name cut and its number whole; the plot's height equal loading, loaded and across a range change; none without references.
- `test/widgets/chart_words_test.dart`: the sentence with a named and an unnamed line, three languages.
- `test/widgets/chart_line_sheet_test.dart` (new, robot in `test/widgets/support/chart_line_robot.dart`): Done's draft; cancel, barrier and back null; Done held and its hint; `-5`, `−5` and `.5`; de at 2.0 on 360 × 780.
- `test/widgets/chart_setup_sheet_test.dart`: the section, add, edit, remove, the add row disabled at six, the draft and the dirty state; `sheet_bottom_clearance_test.dart` gains the sheet.
- Goldens: `series_plot_golden_test.dart` gains a line chart with a goal and three lines, one out of reach, and bars under a cased line; `chart_setup_golden_test.dart` gains the section. One existing golden moves: the setup's `chart_setup_bars_month_light_en`, which now holds the section between Values and Type.

**The device flow** — `tool/qa/flows/charts/13_reference_lines.txt`, in `_suite.txt`: on the fixture's chart, Edit, Add line, "Start" and 95, Done, Save, then the plot's label holds "Start: line at 95." and a shot is taken at rest and in de at 2.0.

### 17.4 Must not change

§16.2's whole, and:

- The checks: `test/utils/calendar_check_numbers_test.dart` and the pattern suite green with no edit to them; a check's number has no sign and begins with a digit.
- A chart whose notes hold no minus glued to a number and no leading mark reads what it read; one with nothing below zero keeps every axis number and pixel.
- A chart without lines: its payload's bytes, its goldens, its sentence, its facts and its plot's height, bit for bit — but for two goal labels that overlapped (EK), and for a chart whose goals stood on every gridline: it said "No values in this range" over its values and now draws them (an axis is empty when it holds no value, not when it holds no gridline).
- The goal: its key, the value sheet's row, the flag, the date row's arrow, "To goal", the readout's caption, the spoken goal.
- `payloadVersion`, `writtenVersion`, §4.1's refusal list: no line refuses a chart.
- An entry this build does not read is never dropped by a save, a rename, a reorder or a restore here.
- `_readsDiffer`; nothing is read for a line's edit.
- §4.7's six rules: no text in paint, nothing allocated in `paint`; the kit imports nothing of notes and nothing of `SavedChart`.
- The setup's existing rows, their order and ids; `ChartSetupFlow`'s three seams.

### 17.5 Slices

| Slice | What |
| --- | --- |
| S17a — the numbers | DX, DY, DZ, EA |
| S17b — the store and the kit | EB to EL: the model, the codec, the limits, `landOn`, the kit, the two spoken strings, the page's wiring, their suites and the plot's goldens — after it a payload with lines draws |
| S17c — the surfaces | EM, EN: the number entry's move, the line's sheet, the setup's section, the remaining strings, the ids, the setup's golden, the flow |

Each: one `implementer`, then one `reviewer` on its commit. One `design-reviewer` after S17c on §17.7's list, one fix pass for all the findings, then `qa pass charts` and `qa pass charts_large`. The session leads (Fable 5.2 at `high`).

### 17.6 Deferred

- Later kinds of line, each a `type` this build already keeps: `band` (two numbers), `day` (a vertical line at a date), `stat` (a value's own average, low or high as a line). None is designed.
- A line's colour or its tie to a value, a dash style, an id and a merge per line: each an entry's own key, kept by this build and read by the one that adds it.
- A "to line" fact; a name on the plot; an order by hand; a word in the setup that the chart holds lines this build does not draw.
- The first charts build drops a chart's lines on an edit or a rename (ED).
- EF's cost, as §16.4's: a line removed on the other phone while the setup stood open comes back when the list is edited here.
- A goal whose label yields to an earlier value's goal shows its number in the sentence only.
- A value switched from a label to a pattern is seeded with the checks' pattern, which reads no sign and no leading stop: `-5kg` becomes 5 until the pattern is edited. A seed of the chart's own needs a rule for a separator's minus.
- A label on the plot's bottom edge can touch the date row's out-of-reach goal at text scale 2.0, as a gridline's "0" already could.
- While a chart loads or its read failed the key shows and the plot's spoken label is the title alone, as for a goal.
- DX's and DY's misses, each read as before this build: a value below zero after a time, a numbered list's marker or a day written without its year (`07:30 -3`, `1. -5`, `15/12 -45`); after a label that holds a digit, but for a caption's colon (`co2 -5` is 5 and `co2:-5` nothing, where `co2: -5` and `-5 co2` are −5); and a leading stop after a counter (`2x .5 l` is 5). A rule that knows a time, a marker and the chart's own label from a number would read them.
- A chart that holds more lines than six (another build's, or a hand-made payload) shows the first six; removing one here brings the seventh into the list, since the unit of a save is all of them (EF).
- `.5.5` does not read the same in label mode and under a pattern that captures the whole of it: no note writes it.
- From the look's review, built as specified and left: over bars the casing follows the dashes (L66), so a goal's or a line's dashes read as short slits — one unbroken casing under them would amend L66 for the goal too; at text scale 2.0 a bar chart on both sides of zero can lose zero's label to a goal or a line near the baseline (EK); a 32-character name is cut in the key at 2.0 and whole only in the sentence and in its sheet; the add row at its limit does not say why, as Values' and Notes' do not; the number's field opens on a hyphen where the plot writes a true minus.

### 17.7 The look

The goal's look carries over (dash, weight, casing, the column's number), so no `designer` run comes first; the new numbers are constants, and a finding costs a number. The `design-reviewer`, from real-font renders at 360 and 412 dp, light and dark: the reference ink beside gridlines and beside a goal in each of the four inks (told apart, at least 3:1 on `rowGroup`); the casing over bars and over the dense form; the column with gridline labels, a flagged goal and two line numbers, one of them negative; the key with one, three and six lines in en at 1.0, ro at 1.3 and de at 2.0 (the dashed mark not read as a minus beside an unnamed line's number, the 2 dp weight, the arrows, the gap to the date row); the card's rect equal loading and loaded; a bar below zero and its rounded far end; the setup with no line and with six in de at 2.0 on 360 × 780, "LINII DE REFERINȚĂ" at 2.0, and the line's sheet over the keyboard.

### 17.8 For the owner

- **DX**: a minus counts only where it is glued to the number with no number before it (`kg -5`, `13.12.2026 -5kg`), never spaced (`kg - 5`) and never after a number (`80kg -85kg`). Its two costs: a note that wrote a separating dash glued to its number after a word or a date (`bench -80kg`, `13.12.2026 -80kg`, a bullet typed as `-80kg`, a range with its unit apart as `80 kg -85 kg`) now reads below zero; and a value below zero written after a time, a numbered list's marker, a day without its year or a label that holds a digit (`07:30 -3`, `1. -5`, `15/12 -45`, `co2 -5`) still reads above it — a word, a colon or a bracket before it reads it (`07:30 temp -3`, `co2: -5`, `(-3)`). §17.6 lists them.
- **ED**: lines ride at `v` 1, so the build now on `main` shows such a chart without them and drops them on an edit or a rename there — against a chart that could only be deleted on that phone.
- **EC**: the goal is left as it is; a line is the general thing beside it.
- **EG**: six lines, 32 characters, a name that may be empty.
- **EJ**: names in a key under the plot, not on the lines.
- **EK**: of two goal labels that overlapped, the first value's now stands alone.
- The German and Romanian words, and the phone look.

## 18. Trend, average, median and low/high lines (issue #20, 2026-12-24)

**Status: DONE #20.** Branch `feature/20-chart-lines`. S18a `1f20c7b0`, S18b `07962b56`, S18c `604ecd07`, S18d `bd62f1e2`; the reviews' fixes `a262aca8` and `9bf94d69`, the design review's `6248b28c` (analyze clean; 25,655 passed, 21 skipped). No slice's review found a defect against this record; what the reviews changed in the look is in `lines.md` §1's three "Amended" blocks. Device pass 2026-12-24 on `6248b28c`: `charts` 14 of 14, `charts_large` 2 of 2, no errors. Open, the owner's: §18.8.

The owner: "we have the option 7 day average that is very confusing. I understand that from a statistic point it makes sense, but we need more options there that are clearer to users, the users should be able to choose if they draw a separate lines for averages, medians etc, make sure we have options". What the switch did when he said it: it names a statistic and not what appears, it turns the average into the thick main line with the person's numbers faint behind it (L1), it shares a word with the Average fact, which is another number, and under a week or a month it is disabled without a reason. EP to ES are his answers of that day, through a question dialog; ET to FC are the lead's readings.

### 18.1 Decisions

| | Decision | Not taken |
| --- | --- | --- |
| EP (owner) | **A chart may draw computed lines beside its values: a trend line, an average line, a median line, and low and high lines** — each optional. | Fewer: he chose all four offered. A moving median, a line per percentile: not asked. |
| EQ (owner) | **The 7-day average is the trend line, over a number of days the person types.** | Seven days under a new name. A list of 7, 14 and 30. |
| ER (owner) | **The values stay the main line; the trend is a line of its own beside them.** Supersedes L1's hero and E's wording: a chart with the trend on draws its values as one with it off. | As built: the trend thick, the values faint. |
| ES (owner) | **Chosen in a Lines group of switches in the setup**, one tap each, above Reference lines, which keeps the person's own numbers. | One section where "Add line" asks for a kind. |
| ET | **A new chart starts with no computed line.** The question he answered offered each "off until switched on". Supersedes the create path's seed (E as §4.8 built it); a stored chart keeps its choice. | The trend on at birth: the line he called confusing, on every new chart. |
| EU | **The lines are the chart's, drawn for every value in that value's ink.** | Per value, in the value's sheet: a value has no identity to hang it on (DM), and four values would hold sixteen switches. An entry in `lines` (§17.6's `stat`): that list is the axis's (EB) and one unit of a save, so a switch here would undo a line added on the other phone. |
| EV | **A flat line is a figure of the period shown**: the facts' window, measured days only (CI). The average line stands at the Average fact's number and moves with the range. | Over every value the chart holds: a line that disagrees with the fact under it. Counting the days after today. |
| EW | **A flat line needs two values in the window**, as its fact does (a lone value writes "—"). | A line through a single point. |
| EX | **The median is the middle value of the window; of an even count, the mean of the two middle ones**, rounded as the average is (L12). | The lower middle: a "middle" the person cannot check by hand on four values. |
| EY | **The flat lines are drawn on every chart** — by day, week or month, lines and bars — over the values as bucketed. **The trend stays a daily chart's** (DB). | A trend over n buckets: DB's reason, and now a typed number that would change its unit with Group by. |
| EZ | **The trend takes 2 to 365 days; 7 where none is stored.** | One day: the values themselves. No cap: past a year of a daily log it is the average line. |
| FA | **Stored as looks, and `v` does not move** (CS, DN): `"average"` keeps its key and its meaning, so an older build draws its 7-day line; `"averageDays"` stands beside it only when it is not 7; `"stats"` is a list of names, absent when empty. A name this build does not know and a number of days outside its bounds are kept and written back, as an unknown `later` is. | `"trend"` as a new key: an older build would lose the line. `v` 3: ED's reason. A switch per key: the next statistic would be a key, a field and a unit of its own. |
| FB | **Low and high are one switch and one name, `extremes`**, as he was shown. | Two switches: a fifth row for a pair read together. A later build may split them under names of its own, which this one keeps. |
| FC | **A change of the days folds again and scans no note; the median is found with the facts**, one sort of the window per state. | The trend computed in the plot: §4.5's "once with the data". The median only where its line is on: a second path through `factsBetween` for a sort of a few thousand numbers. |

### 18.2 The spec — the store and the data (S18a)

**The model** (`lib/models/saved_chart.dart`) — `enum ChartStat { mean, median, extremes }`: a flat line a chart draws at a figure of the period shown, per value (`extremes` is two lines). `SavedChart.average` is not renamed: in the code `average` is the moving one and `mean` the flat one, as `ChartRangeFacts.average`'s comment already tells them apart; its comment now says the trend line. New: `averageDays` (`int`, default `ChartLimits.averageDaysDefault`, after `average`) and `stats` (`Set<ChartStat>`, unmodifiable, default empty, after `lines`), each in the constructor, `copyWith` and `props`. `drawsAverage` is unchanged.

**`landOn`** — `averageDays` is a unit of its own, as `average` is; `stats` is one unit, compared as a set; names kept for a later build are the stored chart's, as every `unread` entry is. DM's list of units grows by these two, and the field count in `saved_chart_test.dart` by two.

**The payload** — `averageDays` directly after `average`, then `stats`:

```json
{"v":1,"kind":"line","source":{"type":"notes","ids":["n1"]},"range":"m3","average":true,"averageDays":14,
 "stats":["mean","median","extremes"],"series":[{"name":"Weight","mode":"label","key":"kg","fold":"last","colour":0}]}
```

Encode: `averageDays` only when it is not the default; `stats` in the enum's order, then the kept names as stored, only when either holds one. A chart with neither encodes to the bytes it had. Both keys join `_chartKeys`. Decode, and nothing here throws `_Unreadable`:

| Stored | Read as |
| --- | --- |
| `averageDays` absent or `null` | 7 |
| an `int` from `averageDaysMin` to `averageDaysMax` | itself |
| an `int` outside them | 7; kept, and written back while this build's stays 7 |
| anything else | 7; dropped |
| `stats` absent or `null`; not a list | none (not a list: dropped) |
| an entry that is a known name | read; twice is once |
| a string that is no known name | kept in `unread['stats']`, written after the read ones |
| an entry that is no string | dropped |

**Limits** — `ChartLimits.averageDaysDefault` 7 · `averageDaysMin` 2 · `averageDaysMax` 365.

**The fold** — `ChartSeriesReading.fold(…, int averageDays = ChartLimits.averageDaysDefault)` hands it to `_averageOf`; every caller passes the chart's. `ChartSeriesData.averageDays` stops being a static constant and becomes the data's own field (default the same), which the readout's rounding window reads. Each window is still summed afresh (the comment's reason), so the cost is O(min(days, n) × n): about a million additions for ten years of a daily log at 365. With 7 the array is today's, bit for bit.

**The bloc** — `_readsDiffer` gains `averageDays` beside `later` and `bucket`: applied to the readings, so no note is scanned.

**The facts** — `ChartRangeFacts.median` (`double?`, in `props`): null in an empty window, else per EX over the window's measured values, from a sorted copy; the mean of two middle values is taken half by half, so it is finite wherever they are.

**Tests** — `saved_chart_test.dart`: the pinned literal of a chart with neither key; the example both ways; both decode tables row by row; a kept name and a kept number of days stable over two round trips and through an edit of something else; `landOn` for each unit. `chart_limits_test.dart`: the three constants. `chart_note_readings_test.dart`, `chart_series_fold_oracle_test.dart`: 7 gives today's array; 2, 14 and 365 against the oracle; the huge-value case at 14. `chart_series_data_test.dart`: the median of one, two, three and four values, with a later day left out, and of two values near a double's top. `chart_bloc_test.dart`: a redefine of the days alone folds again and reads no note; one of `stats` alone does neither and emits the new chart. `chart_service_test.dart`, `backup_service_charts_test.dart`: a save of either writes, an unchanged one does not; a rename and a restore keep both and their kept entries.

### 18.3 The spec — the plot, the page and the setup (S18b, S18c)

What each draws, says and stores; how it looks is §18.4.

- **The values with the trend on** are drawn as with it off (ER). The trend is one more line per value on a daily chart, none on a later day (CK, CL), a line over daily bars as before (L66), and it still joins the axis fit: a mean may take in days before the window.
- **The flat lines** — per value and per `ChartStat` on: one level line across the plot at the mean, the median, or the low and the high of the window's measured values. The page maps them from the state's facts (the kit knows no `SavedChart` and computes no fact): none while a read is pending or failed, none where the window holds fewer than two values (EW). They lie inside the values' span by construction, so the axis fit does not move.
- **Every number a line stands at is readable at rest and said by the plot's sentence**: the mean, the low and the high are the Values band's own numbers; the median gets a home of its own (§18.4), and its sentence part only when its line is on. The readout's caption on a day reads the trend there, in the trend's words, on a chart of one value (L89). The trend's days in any word come from the chart, never from the data: a series without values is the shared empty one, whose days are the default.
- **The setup** — a `FormSectionLabel` "Lines" and one `FormRowGroup` between Values and Reference lines: the trend's switch (the row that was "7-day average", moved here with its id `chartSetupAverage`; under a bucket shown off and disabled in place, the draft keeping its choice, L72), the trend's days (digits, 2 to 365; out of bounds or empty returns to the nearest bound or the last number on leaving the field; disabled in place wherever the trend's switch is off or disabled), then the average, the median and the low-and-high switches. A new chart starts with every one off (ET). `ChartSetupFlow` is not touched.
- **Words** — "Trend", "Average", "Median", "Low and high" (L85, the owner's yes); "7-day average" leaves every surface (`chartAverage`, `chartReadingAverage` are retired for keys in the trend's words). The fact "Average" and the fold "Average" keep theirs.

### 18.4 The look

`docs/note-charts-specs/lines.md`, from the `designer` (L78 to L89), judged from real-font renders; mock https://claude.ai/artifact/VD12RG9t6o1E78drfNFJqh. The owner's yes of 2026-12-24, from five renders and three questions: the look — the trend as a soft band with a thin line, lifted over a dense and noisy chart, and a stroke per flat line (L79, L80, L81); a key under the dates for the names and the Values band for the numbers, with a Median fact only while its line is on (L83, L84); the words (L85). L78, L82 and L86 to L89 are defaults he saw in the renders and was not asked one by one.

### 18.5 Must not change, and what changes on purpose

§17.4's whole, and:

- A chart with the trend off and no `stats`: its payload's bytes, its goldens, its sentence, its facts and its plot's height, bit for bit.
- `"average"`: the key, its decode default, what an older build draws from it. `payloadVersion`, `writtenVersion`, §4.1's refusal list: neither new key refuses a chart.
- The Values band's four facts and how each is rounded; `factsBetween`'s other fields; a fold's sums (DQ).
- The goal, the reference lines, their key and EK's order between them.
- DB and L72 for the trend; CK and CL; `laterFrom` as the one boundary.
- A name or a number of days this build does not read is never dropped by a save, a rename, a reorder or a restore here.
- §4.7's six rules; the kit imports nothing of notes and nothing of `SavedChart`.
- No schema, backup or sync change: the payload is the one text column it was.

On purpose: a chart that stored `"average": true` draws its values as the main line and the trend beside them (ER), so the goldens with the average on move; the switch moves into the Lines group; a new chart is born without the trend (ET); `_readsDiffer` reads `averageDays`.

### 18.6 Slices

| Slice | What |
| --- | --- |
| S18a — the store and the data | §18.2; nothing a person sees moves |
| S18b — the paint | `lines.md` §2 to §5, §12, §13: ER, the trend's band and line, the flat lines, over bars; the page hands the figures — after it a payload with `stats` draws |
| S18c — the names and the numbers | `lines.md` §6 to §8, §11, §15: every string of the feature, the key and its sample, the Median fact, the sentence, the readout's caption, the plot's goldens |
| S18d — the setup | `lines.md` §9: the Lines group, the days' field, ET's seed, the ids, the setup's golden, the flow `14_lines.txt` and the fixture |

Four runs, not three: the kit's paint and its words are nine items against 150 turns. The `designer` once, beside S18a, in a worktree of its own. Each slice: one `implementer`, then one `reviewer` on its commit, in a worktree while the next slice builds. One `design-reviewer` after S18d, one fix pass, then `qa pass charts` and `qa pass charts_large`. The session leads (Fable 5.2 at `high`).

### 18.7 Deferred

- A Median fact where no median line is drawn; a trend over weeks or months (EY); a moving median; low and high as two switches (FB); a computed line for one value only (EU).
- The first charts build drops `averageDays` and `stats` on an edit or a rename there, as it drops lines (ED).
- FA's cost, as §16.4's: `stats` is one unit, so two switches flipped on two phones while both setups stood open keep the later Save's set.
- With several values the Values band still picks its table or its lines by the numbers' widths, so the card's height can move between loading and loaded and between ranges, as before this section; the medians now join that measure. One value keeps one height.
- The sentence and the caption judge "on the trend" by days; the plot also joins a gap narrower than 4 dp, so over a window of years with a handful of values the sentence can stay silent about a short run the plot draws.
- A chart whose only values lie after today names "Trend" in its key and draws none (the key follows the definition).
- From the design review, left as they are: over bars an average's or a median's strip still takes 3 dp of every bar it crosses and a bar that ends just above one leaves a lid, and the low and the high show only between the bars another bar crosses (dense bars: at the plot's edges and in a gap); lines of two values can cover each other; a flat line can lie on a reference line of a line chart; a low or a high within 2 dp of a goal over bars is cut by the goal's casing. The facts give every number.
- The setup sheet fails `androidTapTargetGuideline` on one node outside the Lines group (26 dp high at 1.0, by its place the name's field); untraced, and older than this section.
- The flow `14_lines.txt` proves the switches after a reopen by its screenshot alone: no `qa` verb reads a switch's state. What TalkBack says after − or + on the days' stepper was not heard on a device (the kit's stepper, as everywhere).

### 18.8 For the owner

- **ET**: a new chart has no trend line until it is switched on; before, it was born with the 7-day average.
- **ER** as it lands: every chart that had the 7-day average on changes its look on the first build with this.
- **EU, EV, EW**: the lines are chosen once per chart and drawn for each value; a flat line follows the range chips and needs two values.
- **EZ, FB**: 2 to 365 days; low and high under one switch.
- The look's defaults not asked one by one (L78, L82, L86 to L89), the German and Romanian words, and the phone look.
- What the lead changed in the look after the reviews, L79 to L81 that he had said yes to among it (`lines.md` §1, the three "Amended" blocks): when the trend's line rises above the values, its ground in every state, no band where it would only add noise, thinner strips over bars and none for the low and the high, a goal that shares a flat line's strip, the median's shifted dashes, the days' field left empty, and the captions' words.

## 19. A polish of the plot's look (issue #22, 2026-12-24)

**Status: DONE #22.** Branch `feature/22-chart-polish`, cut from `feature/20-chart-lines` while #21 waits for its merge; its pull request stands on that branch. S19a `cbec9548`, S19b `037faa43`, S19c `b7e1ccc0`, S19d `dec05ea1`, S19e `42db27ab` (analyze clean; 25,718 passed, 21 skipped), then the lead's `8e6b4609` and `dfe9f776`, gated on the chart suites and goldens alone (727 passed). Four code reviews and two design reviews found no defect against §19.2; what they changed is FH to FJ and `polish.md` §1's two amendment blocks. Device pass 2026-12-24 on `dfe9f776`: `charts` 14 of 14, `charts_large` 2 of 2, no errors. Open, the owner's: §19.5.

The owner, on a phone shot of dense daily bars with every line on: "the charts features are amazing … this graph looks cheap … seems a bit aliased … make the most user friendly graph that everybody can understand … just polish how the graphs look and make sure they look professional and user friendly".

### 19.1 Decisions

- **FD** — the look is `docs/note-charts-specs/polish.md` (L90 to L107), from the `designer`, judged from before and after renders of the same states. The owner's yes of 2026-12-24, from eight renders and three questions: the whole direction; one solid trend line (L97, over the band he had approved as L79); names and numbers at the lines (L94, over the key he had approved as L83). L93 and L98 replace looks he had approved as well (L81, L80): he saw them in the renders and was not asked one by one, as with the other defaults.
- **FE** — look only: nothing stored, computed, said or offered changes, and no string. Not taken: quieting by behaviour (the lines of the read value only).
- **FF** — "aliased" was two things. The look: the cut bars, the square 1 dp dashes and the beads of dots. And a pixel fault the first judgement missed, since the lines were snapped within the plot: the plot's own origin stood a fraction of a device pixel off at text scale 1.3 and at density 2.625, so every line smeared over two rows. `DevicePixelAligned` paints the plot on the device's grid (S19d). Not taken: rounding the readout's height up to a pixel, which mends one cause at whole densities only.
- **FG** — the plot's own text stops growing at 1.3 (L104); the same numbers stand at full scale in the readout, the facts, the key and the Values list. Not taken: full growth, which left one date under the plot at 2.0.
- **FH** — the lead's, after the code reviews (`polish.md` §1's last block): lines whose strokes come too near are drawn once and the one that gives way is named by its label, from the line that stands for it; a read bar too short to see gets the hairline and the dot; labels are listed by value. Not taken: both patterns drawn, which close into a torn line.
- **FI** — the design review's findings went back to the `designer`; its answers are L108 to L116. Two reach past FE and are the owner's to reverse: L111 gives the trend a thin edge of ground over a mass of noisy days, where he had approved one solid line with no casing (without it the trend was lost in a dark noisy year), and L114 changes words: with several values the goal fact reads "−0.5 to goal 92" through the existing `chartToGoalOf`, and `chartToGoal` leaves the ARBs.
- **FJ** — the lead's, after the second design review: the edge needs days that stand two of its widths from the trend, and L114's phrase does not break after the distance.

### 19.2 Must not change, and what changes on purpose

§18.5 and §17.4 but for the goldens, and:

- A chart with nothing switched on keeps its card height (381 at 360); the plot is 200 high in every state.
- The plot's sentence, its ids, the readout's behaviour, every gesture; the setup's rows, ids and behaviour (its glyphs alone move); the three ARBs.
- §4.7's six rules: `polish.md` §13 says where each new piece is built.

On purpose: every plot golden moves; a card with lines on gets shorter (the key names less); EK's dropped second label goes (L95); a plot with labels at its lines is narrower, so fewer dates fit under it; with several values the goal fact's words, and `chartToGoal` gone from the three ARBs (L114).

### 19.3 Slices

| Slice | What |
| --- | --- |
| S19a — strokes | `polish.md` §2, §3, §5, §6 and §9's first column: the inks, the values and their dots, the trend everywhere, the flat lines', the goal's and the reference lines' strokes |
| S19b — bars | §4, §9's second column, §11: the bar's ink and shape, no strip and no casing, the lines' ink over bars, the cursor on bars |
| S19c — labels and key | §7, §8, §10, §12: the label column with its placement and leaders, a gridline per printed tick, the 1.3 clamp, the key, the setup's glyphs, the heights |
| S19d — the grid and the reviews | the three code reviews' fixes (FH) and `DevicePixelAligned` (FF) |
| S19e — the design review | L108 to L116, the fourth code review's fixes, then FJ |

One `implementer` per slice; one `reviewer` on each commit, in a worktree while the next slice builds; one `design-reviewer` after S19d against `polish.md` §16, its findings answered by the `designer` and built as S19e, then checked once more; then `qa pass charts` and `qa pass charts_large`. The session leads (Fable 5.2 at `high`).

### 19.4 Deferred

- `DevicePixelAligned` holds on the chart page (entry, scroll, fling, a covering route and back). Not covered, since no surface has them: a list item with its own repaint boundary moved by a sibling's resize, a nested `Navigator` under a sliding outer route, an `AnimatedSlide` above a repaint boundary, an overscroll stretch that falls back to a `Transform` (no shader filters): up to 0.4 device pixels off until the next paint. A plot placed in such a spot needs its own trigger.
- With several values a line that gives way is named by the key and the table alone (L109).
- The label column's width still counts ticks and reference numbers that end up not printed.
- Two daily values with a named reference line stand 539 high, not `polish.md` §12's 521: the key takes a third row.
- From the design reviews, left as they are: in dark the hollow later bars outshine the measured ones; later bars under 3 wide stay dashed, and one being read has a mark wider than its neighbours; a bar ending mid-baseline leaves one half-tone row at its foot; over bars the goal's flag keeps the series ink beside its strong line; where every value is equal the trend covers them and the average shows as stubs at the ends; twelve labels at 2.0 are small beside the date row; a calm year's trend in dark stands 1.21:1 on its own values (FJ took its edge away).

### 19.5 For the owner

- The phone look: `polish.md` §16's last line (the dotted and dashed lines and the 1 dp later outlines in daylight, the dark trend over a noisy and over a calm year, a scroll that stops with the lines still crisp, the facts' wrap at the system's largest font, TalkBack reading the plot once).
- L93, L98 and the defaults he saw in the renders and was not asked one by one; L111 and L114 (FI); FH and FJ.
