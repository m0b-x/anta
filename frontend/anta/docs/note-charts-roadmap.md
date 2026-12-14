# Note charts — design record (2026-12-13)

**Status: the data half is BUILT — S1 to S4 in, each reviewed and fixed. B is next (the look, then S5 to S8).** Issue #2, branch `feature/2-note-charts`. S1 is in, reviewed and fixed: `a03bfe79`, its review's fixes `26874088`. S2: `d3f335e3`, its review's fixes `bc0e54ae`. S3: `177c2581` (schema **v61**), its review's fixes `c376d4c4` — the rules and the indexes are written but **not deployed** (§10). S4: `e9cefc86`, its review's fixes `08e6094c`. The whole suite at S4's head: **23,188 passing, 21 skipped, 0 failures** in the seven chunks, plus `+189` for the tagged Firestore rules suite. The spec was reviewed adversarially on 2026-12-13 before any slice; §4 is the text after that review, and U, V and W are the decisions it added; X onward are the readings session A took where §4 was silent or not buildable as written.

Asked for by the owner on 2026-12-13: "an analytics module for notes, where I have a document where I define my weight each day (sometimes I can't weigh myself because I'm on business trips) … create some sort of charts from my notes in a way that I desire, I will test how the values would look … of good quality and performant … open the side bar and open an analytic navigator, or maybe even select a note and say create analytics." And, on the answers: "do we need a custom painter? If so, think of the performance ahead."

Decisions A–E are the owner's answers of that day. Every other lettered decision is the lead's default; each names the option not taken, so it can be overturned in one line.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec (§4.1 the model, §4.2 storage, backup and sync, §4.3 a date in the text, §4.4 a value in the text, §4.5 from values to a series, §4.6 the data path, §4.7 the chart and its painter, §4.8 the surfaces, §4.9 words, §4.10 limits) · §5 Must not change · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred · §10 For the owner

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
| W | **A value dated after today is not drawn**; the preview counts it. A chart shows what was measured. | Drawing planned values: a plan line would become "latest". |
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

**Every line first moves the state, whatever is skipped afterwards**: the block state (`MarkdownChunker.blockStateAfter`; front matter by the chunker's own rule, its lines read lazily) and the date state of §4.3. A line inside a fence, a `%%` block or front matter gives nothing. Only then the skips: a value is looked for on a line that holds a digit and has a date, and in label mode holds the folded label; a line is read up to `ChartMetrics.lineScanMaxChars`.

**What is blanked before the search.** Every date on the line, so a year is never a weight and `13.12.2026 92.5kg (06.12.2026: 93.1kg)` does not lend a second day's digits. And what the note does not show as text: on a line that holds `%%`, `~~` or a backtick, the spans `MarkdownInlineGrammar.tokenize` marks as comment, struck or code — never a scanner of its own — so `~~93.5kg~~ 92.5kg` reads 92.5.

**A number** is `CheckNumbers.numberSource` and `CheckNumbers.parse` (U): `92.5` and `92,5` alike, no sign (§9).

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
- **Where it runs.** Through an injected runner of the shape of `BodyIndexScheduler.run`, so a test runs it inline (a widget test's clock never completes an `Isolate.run`). Texts totalling `ChartMetrics.isolateThresholdChars` or more, and any chart with a pattern series, are read off the UI isolate — the reader takes and returns plain values and builds its expressions inside. On the UI isolate, and as the fallback when the isolate fails, the pass is resumable and gives the turn back every `ChartMetrics.readSliceBudget` (4 ms, the checks' slice).
- **Remembered by content.** One `LruCache` entry per (note id, the text's length and hash, the readers' key) holds every series of that pass; the readers' key covers each series' mode and key and the source's `monthFirst`. The note's `hlcTimestamp` is not the key: it moves on a label or a move, and a merged body can arrive after its row. Content comes through `NoteRepository.loadContentForNotes`, so its weighted cache is the only copy of a text.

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

`ChartMetrics`: `maxCharts` 50 · `maxNotes` 8 per chart · `maxSeries` 4 · name 60 (`kSavedListNameMaxLength`) · `lineScanMaxChars` 2,000 · `isolateThresholdChars` 65,536 · `readSliceBudget` 4 ms · `readingCacheSize` 64 · `previewRows` 5 · `minDotSpacing` set by the designer's spec.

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

## 9. Deferred

- A negative number (the grammar has no sign).
- A value by time of day: a series' resolution is the day (§4.5).
- Other sources (counters, the money ledger, the calendar) and other kinds (bars, scatter): R, S and T leave each a place; none is designed.
- Notes per series (I), a second axis or a normalised view (J), the latest value on the Charts list (N), pinch and pan (O), planned values (W).
- Opening a note at the line a value came from — the editor opens at a heading only.
- A folder or a tag as a source; weekly or monthly buckets; a chart's export as an image.
- A topic in the notes guide.
- **S6 owes two doors S4 could not build**: `ChartService` has no reorder write (the twin has none either — `save` keeps the row's `sortOrder` on purpose), so `ChartsBloc` carries load, create, rename and delete only; and it has no `changes` stream, so the list does not relist after a write from another surface or a sync pull. §4.8's reorder and a live list both wait on them.
- The note's text is decoded (base64 + gzip) on the calling isolate inside `ContentChunkDao`, before the chart's read picks its runner — so §8's "a 300 K note opens without a dropped frame" covers the scan but not the decode. §5 forbids a second copy of the text, so a hop would belong in the DAO; the device line of §8 is where it is settled.
- `ChartService.create` reads `maxCharts` against its own cache, so a pull that merges charts in the same window can take the table past 50 live rows until the apply hook reloads (the twin does the same; the cost is a list of 51).
- Not measured, only reasoned (the review could not run the matcher outside Flutter): the pattern matcher's real speed on a large note, and whether loading a 300 K note drops a frame. §8's device line is where both are settled.

## 10. For the owner

- S3 adds `charts` to the Firestore rules **and its `data` exemption to `firestore.indexes.json`** (AL): deploy both (`firebase deploy --only firestore:rules,firestore:indexes` — quote the list in PowerShell) before a build that contains S3 is installed on a phone that syncs. Nothing was deployed from the session that built it.
- Defaults worth a look before S1: I (every series reads every note), K (last value of a day wins unless set otherwise), L (day first), N (the list shows no values), U (`92.500` is 92,500, as in the checks), V (a date reaches down to the next blank line, a heading's over its section), W (nothing after today is drawn).
