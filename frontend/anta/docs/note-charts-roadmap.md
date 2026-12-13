# Note charts — design record (2026-12-13)

**Status: DESIGNED — nothing built.** Issue #2, branch `feature/2-note-charts`.

Asked for by the owner on 2026-12-13: "an analytics module for notes, where I have a document where I define my weight each day (sometimes I can't weigh myself because I'm on business trips) … create some sort of charts from my notes in a way that I desire, I will test how the values would look … of good quality and performant … open the side bar and open an analytic navigator, or maybe even select a note and say create analytics." And, on the answers: "do we need a custom painter? If so, think of the performance ahead."

Decisions A–E are the owner's answers of that day. Every other lettered decision is the lead's default; each names the option not taken, so it can be overturned in one line.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec (§4.1 the model, §4.2 storage and sync, §4.3 a date in the text, §4.4 a value in the text, §4.5 from values to a series, §4.6 the data path, §4.7 the chart and its painter, §4.8 the surfaces, §4.9 words, §4.10 limits) · §5 Must not change · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred · §10 For the owner

## 1. How to run this

S1 to S3 have nothing left to decide: an Opus 5.5 session at `high` builds each straight from this record, one slice per session, with one `reviewer` on the slice's commit. S4 to S6 are visual: a Fable 5.2 session leads, the `designer` writes the exact look of §4.7 and §4.8 (one mock, since the structure is new) into `docs/note-charts-specs/`, the owner says yes to its lettered defaults, then one `implementer` and one `reviewer` per slice and the `design-reviewer` on the built surfaces. S7 is the `qa-runner`'s.

Skills: `anta-context` and `flutter-principles` for every slice; `drift-migrations` for S2; `ui-language`, `l10n` and `verify` from S4 on; `qa-emulator` for S7. Read §3 and §5 before any slice, then the slice's row in §7 and the parts of §4 it names. Every slice is committed on the branch with its gate green.

## 2. Why

A note already holds the series — a line a day, written in the middle of something else — and nothing reads it back as a shape. The calendar's Report and the checks answer for events; the owner's answer of 2026-11-03 kept notes out of them on purpose. A chart is the notes' own reader: a small saved definition of which notes to read, how a value is found on a line and how it is drawn. The note stays the only place the data lives, so a correction is an edit to the note, and a day without a line is simply a gap.

## 3. Decisions

| | Decision | Not taken |
| --- | --- | --- |
| **A** (owner) | A chart reads **several notes picked by hand** and may draw **several values** (series) at once. | One note per chart; a whole folder. |
| **B** (owner) | A value's date is the date on **its own line, else the nearest date above it** (§4.3). | Own line only. |
| **C** (owner) | **The task box is ignored**: checked or not, a line with a date and a value is a point. The box stays the writer's own mark; a pattern (§4.4) may require it when it should identify a line. | Only checked lines count. |
| **D** (owner) | **Every date format the app can write is read, and a date needs its year** (§4.3). | One fixed format; a year guessed from context. |
| **E** (owner) | The chart draws the measured points, a **7-day average** and an optional **goal line**, with latest, change, low, high and average beside it. | Points and line only. |
| F | The destination is called **Charts** and sits in the drawer's Notes group under Counters. | "Analytics" — the Report already owns that word for the calendar. |
| G | **No chart package**: the chart is the app's own `CustomPainter`, as the Report's are (§4.7). | A chart package: it would own the paint path (§4.7's six rules are not ours to keep), draw its own text outside the app's text scale and semantics, and tie every chart to its release notes. It earns its place only if many chart kinds or free zoom are wanted quickly; T keeps that swap to one widget. |
| H | **Nothing but the definition is stored.** Points are read from the notes' text when a chart opens and remembered in memory until a note changes (§4.6). | A table of values: a second copy of the note that can disagree with it, and a migration for data that is cheap to read. |
| I | **Every series of a chart reads every note of the chart.** The payload lets a series name a subset later (§4.1). | Notes per series: a second picker in the setup for a case nobody has asked for. |
| J | **One value axis per chart.** Series on different scales (kg and %) belong in two charts. | A second axis: two scales on one plot invite reading crossings that mean nothing. |
| K | **A day with several values folds by the series' own rule** — last (default), average, highest, lowest or total. Every match on a line is a value. | The checks' fixed sum: `80kg x 5, 85kg x 3` is not 165 kg. |
| L | **`03/04/2026` is day first unless the chart says month first**; a date whose parts allow only one reading is read that way regardless. | Guessing from the locale: the note outlives the language setting. |
| M | **A partner's shared note is never a source**, and a chart is its owner's alone. | Charting shared notes: the app-wide rule is that a partner's rows reach no report. |
| N | **The Charts list reads no note.** A row is the chart's name and what it reads. | The latest value on every row: it would read every chart's notes to draw a list. |
| O | **The range is chosen by chips (1M · 3M · 6M · 1Y · All) and a day is read by touch-and-drag.** No pinch, no pan. | Free zoom: the costly part of a chart, for a question the chips answer. |
| P | **The chart is not drawn inside the note.** | A chart block in the text: the live editor keeps every code unit in place, and a widget in the text is an engine change. |
| Q | **The table is born synced**: created and bound in one slice, so no row ever needs a queue step (§4.2). | The checks' two steps (v59, then v60). |
| R | **What is persisted is named for charts, not for notes** (owner's question of 2026-12-13, "is this enough for scalable charts"): the table `charts`, the backup key `charts`, and a `source` in the payload whose `type` is `notes` today. A chart fed by counters, money or the calendar later is a new source type, not a new table, binding and rules deploy. | A table and a key named for notes: a synced table's name is the one thing that cannot be changed cheaply later. |
| S | **The payload names the chart's `kind`**, `line` today. Bars or a scatter later are a new kind and a new geometry builder; an older build lists such a chart as "made by a newer version" by the rule it already has. | An implied line: the first second kind would need a payload version. |
| T | **The plot is a kit that knows nothing of notes** (§4.7): it takes `ChartSeriesData` and options, and nothing outside it knows how it draws. The notes are its first producer. | A plot written against the note reader's types: every later source, and any later package, would mean rewriting it. |

## 4. The spec

### 4.1 The model

`SavedChart` (`lib/models/saved_chart.dart`, `Equatable`): `id`, `name`, `sortOrder`, the row stamps, and the payload below. `ChartSource` is sealed with one member, `NotesChartSource` (`noteIds`, `monthFirst`) (R). `ChartSeries`: `name`, `mode` (`label` | `pattern`), `key`, `fold` (`last` | `average` | `highest` | `lowest` | `total`), `goal` (`num?`), `colour` (a slot index 0–3, §4.7), `notes` (`null` = every note of the chart; reserved by I, never written by this build).

The payload (`SavedChart.encodePayload`), version 1:

```json
{"v":1,"kind":"line","source":{"type":"notes","ids":["<noteId>","<noteId>"],"monthFirst":false},
 "range":"m3","average":true,
 "series":[{"name":"Weight","mode":"label","key":"kg","fold":"last","goal":85,"colour":0}]}
```

`fromRow` never throws. A payload that does not parse, a `v` above 1, an unknown enum name — a `kind` or a source `type` this build does not know among them — no series or more than `maxSeries` decodes as `isReadable = false`: the row is listed as "made by a newer version", is never read or written back, and can only be deleted — the checks' rule (`calendar-checks-roadmap.md` §4.2). `range` is the range a chart opens on; a chip tapped on the page changes the session's view and writes nothing.

### 4.2 Storage and sync

`charts`, created by **v61** (`CREATE TABLE IF NOT EXISTS`, frozen SQL) and by `onCreate`: `id` TEXT PK · `name` TEXT '' · `payload` TEXT · `sort_order` INTEGER 0 · `created_at` · `updated_at` · `hlc_timestamp` TEXT · `device_id` TEXT · `version` INTEGER 1 · `is_deleted` INTEGER 0 · `deleted_at` · `owner_id` TEXT NULL — `calendar_checks` without `enabled` and `notifies`. No index.

`ChartDao` is `CalendarCheckDao` member for member, less the notifying ones (`getAll`, `upsertChart`, `softDeleteById`, `nextSortOrder`, `importAll`, `deleteAll`, `getByIdsIncludingDeleted`, `mergeRemoteChart`), stamping through `stampLocal` from its first commit. `ChartService` is `CalendarCheckService`'s twin: lazy `getInstance()`, the `DatabaseLifecycle` reset, serialized writes, `create` refusing past `maxCharts`, an unchanged save writing nothing, `importData` / `exportData` on the backup key `charts` (absent → untouched; ids, stamps and order preserved on import).

Sync, in the same slice (Q): `SyncedTable('charts')`, `ChartsBinding` appended to `syncTableBindings` and to the order `sync_tables_test.dart` pins, `'charts'` in `firestore.rules`' `syncedTable()` with its cases in `test/firestore/rules_test.dart`, the apply hook reloading the service. Never in `sharedTables`. Conflicts are the row's last write. A chart that names a note this device does not hold yet draws from the notes it has (§4.8, "note not found").

### 4.3 A date in the text

`lib/utils/note_chart_dates.dart`, pure. One scan finds the first date on a line; a date is a real calendar day with a year (D), 1970–2100.

- **Year first**: `2026-12-13`, also with `/` or `.`.
- **Numeric**: `13.12.2026`, `13/12/2026`, `13-12-2026`, one or two digits for day and month, four or two for the year (`d/M/yy` is one of the app's formats; `yy` is 20yy). Day first, or month first when the chart says so (L); when one reading is not a real date the other is taken.
- **Named month**: `13 December 2026`, `December 13, 2026`, `13 Dec 2026`, long and short names in English, German and Romanian whatever the app's language is, compared folded (`normalizeForSearch`), a trailing `.` on a short name allowed. A weekday before the date is ordinary text.

These are the twelve formats `shortcut_editor_page.dart` offers; a test formats one day with each, in each of the three languages, and reads it back.

**The running date** (B). A line **carries** a date when it is a heading that holds one (`MarkdownLineShape.headingAt`) or when the date opens the line — after its list, task and quote markers and an optional weekday. A carried date applies to every later line until the next carrier, and is dropped at a heading without a date whose level is the carrier's or higher (a carrying non-heading line counts as level 7, so any heading drops it). A date anywhere on a line that does not carry is that line's own date and changes nothing below it. A line with no date of its own and no running date gives no point; the reading counts such lines (§4.8, the preview).

### 4.4 A value in the text

`lib/utils/note_chart_reader.dart`, pure. The date's span on a line is blanked before any value is looked for, so a year is never a weight. Fenced code, `%%` comments and front matter are skipped (the block state the chunker already knows).

**A number** is the checks' grammar, `CheckNumbers.numberSource` and `CheckNumbers.parse`: `92.5` and `92,5` alike, no sign (§9).

**Label mode** is the checks' (`calendar-checks-roadmap.md` §4.5): the label then `:` `=` `-` `–` or white space then a number, or a number, optional white space, then the label — `92.5kg`, `:92.5 kg`, `kg: 92.5`. **Pattern mode** is the owner's expression on the app's own non-backtracking matcher (`CheckPatternProgram`) under its step budget per line; `CheckPattern.problemOf` guards it; the value is the first capture group that took part and holds a number, else the whole match. A pattern that runs out on `patternRanOutLimit` lines stops the read with the checks' "too slow" problem.

**The chart reader builds its own matchers from those pieces and never calls `CheckNumberReader`**: that reader remembers every text in one cache of 16,384 shared by all checks, and a note's lines would push the calendar's texts out of it. Whatever has to become public for that (the label expression's builder) is moved, not copied.

A line is read up to `ChartMetrics.lineScanMaxChars`. A line without a digit is skipped before any expression runs, a heading aside (it may drop the running date); in label mode a line that does not hold the folded label is skipped too.

### 4.5 From values to a series

`lib/models/chart_series_data.dart`. A reading of one note for one series is a list of `(day, value, line)`; a day is a whole number counted from the civil date, never from a `DateTime` difference (daylight saving). The readings of a chart's notes are merged by day and folded by K into **`ChartSeriesData`**: `Int32List days` ascending and `Float64List values`, one entry per day that has a value — typed lists, no object per point. This type, its average and its facts know nothing of notes (T): it is what any later source hands the plot. Its resolution is the day; a value by time of day is not a point it can hold (§9).

Computed once with the data, never per range and never in paint:

- **The 7-day average** (E): at each day that has a value, the mean of the values of that day and the six before it (two pointers, O(n)). A stretch without values has no vertices, so the line crosses a trip without inventing days.
- **A range's facts**, by binary search on `days`: latest (value and day), change (last − first value in the range), low, high, average, and the distance to the goal when there is one. A range with fewer than two values has no change.

### 4.6 The data path

`ChartDataService` (`lib/services/`, `DatabaseLifecycle`) is the one door to a chart's data: it switches on the chart's source and answers `ChartSeriesData` per series. For the notes source, the only one, it is the only reader:

- **Only on demand.** A note is read when a chart that names it is on screen or the setup's preview asks. Nothing runs at launch, on a save or on the typing path, and the Charts list reads nothing (N).
- **One pass, no split.** The reader walks the text line by line by `indexOf('\n')` and makes a substring only of a line that passed the skips of §4.4. All series of a chart are read in the same pass.
- **Off the UI isolate when it is big.** Texts totalling `ChartMetrics.isolateThresholdChars` (64 K code units) or more are read in `Isolate.run` — the reader takes and returns plain values, the expressions are built inside; under it the notes are read one per event-loop turn. A failed isolate falls back to that path.
- **Remembered until the note changes.** Readings are kept in an `LruCache` keyed by (note id, the note's `hlcTimestamp`, the readers' key), `readingCacheSize` entries. `NoteRepository.noteChanges` drops a note's entries; an open chart refolds after `AppConstants.ledgerRefoldDebounce`, as the money ledger does. Content comes through `NoteRepository.loadContentForNotes`, so its weighted cache is the only copy of a text.
- **A partner's note and a deleted note read as absent** (M): the chart draws from the rest and the setup names what is missing.

`ChartsBloc` (the list: load, create, rename, reorder, delete) and `ChartBloc` (one chart: its data per series, the range, loading and problem states) stay thin; states are `Equatable` and hold the typed data by reference, never spans or paths.

### 4.7 The chart and its painter

Yes, a custom painter (G), built as a small kit under `lib/widgets/charts/` (T): `SeriesPlot` (`series_plot.dart`) takes a list of `ChartSeriesData`, a range and options, and imports nothing of notes; its numbers are in `lib/constants/chart_metrics.dart`. A chart's `kind` (S) picks the geometry builder — one today, the line's — so a second kind adds a builder and leaves the layers, the cursor, the labels and the semantics as they are. The Report's charts are the precedent — every label laid out in `build`, the painter drawing shapes only. What keeps it fast is decided here, before the first line:

1. **Geometry apart from paint.** `SeriesPlotGeometry` (immutable) is built only when the data, the range, the plot's size or an option changes: per series one `Path` for its line, one `Float32List` of dot centres drawn with a single `drawRawPoints`, the average's `Path`, the goal's y and dash path, the grid's ys. `paint` strokes what it is handed and allocates nothing; `shouldRepaint` is an identity check on the geometry.
2. **Never more vertices than pixels can show.** When a range holds more days than `plotWidth / minVertexSpacing`, each pixel column keeps its first, lowest, highest and last value (min-max decimation, so a spike survives); ten years of daily values on a phone is about 1,300 vertices, not 3,650. Dots are dropped, the line kept, once their spacing falls under `minDotSpacing`.
3. **The range is a slice.** `days` is sorted, so the visible window is two binary searches; a chip never re-reads a note or recomputes the average.
4. **No text in paint.** Axis and goal labels are `Text` widgets around the plot, so text scale, locale and contrast follow the theme and no `TextPainter` is laid out per frame.
5. **Two layers.** The plot sits in a `RepaintBoundary` and repaints only on new geometry. The touch-and-drag cursor (O) is a second painter with `repaint:` on a `ValueNotifier`; the readout above it is a `ValueListenableBuilder` in a slot of fixed height. A drag rebuilds no widget and never repaints the lines; the nearest day is a binary search.
6. **Nothing expensive on the canvas.** No `saveLayer`, no gradient or blur under the line, no path effect computed per frame, no animated path; a range change swaps the geometry.

What it draws: time on x in proportion (a gap is a distance), the value axis fitted to the range's values and the goal with three or four round gridlines, never forced to zero. With the average on, the measured days are dots and the average is the line; with it off, the line joins the measured days. A series' ink is one of four slots the `designer` takes from the theme's roles, legible on `rowGroup` in light and dark and told apart without colour by the legend's order. Fewer than two values in the range is an empty state of the same height.

Semantics: the plot is one node whose label is the range's facts in a sentence; the Values list (§4.8) is its table twin.

### 4.8 The surfaces

The exact look is the `designer`'s spec; this is the structure it starts from.

- **Charts** (`lib/pages/charts_page.dart`; the browser's content rows, as a list of the owner's own things): one row per chart — name, and a line naming its values and notes ("Weight · 2 notes"); reorder, rename and delete as the Checks page does them; one add action; an empty state. `NavDestinationKind.charts`.
- **A chart** (`lib/pages/chart_page.dart`): title; range chips; the plot with its legend when there are two or more series; the facts (one line per series when there are several); **Values**, newest first and built lazily — the day, each series' value, a tap opening the note the value came from. Bar: edit, and delete in the overflow. `NavDestinationKind.chart` with the id; restore checks that the chart exists.
- **Setup** (a form sheet on `FormSheetFrame`, for a new chart and for edit): the name; **Notes** — a row per note, "+ Add note" through `showNotePickerDialog(ownOnly: true)`, a missing note shown as "Note not found" and removable; **Values** — a row per series (`Weight · kg`), "+ Add value"; a switch for the 7-day average; "Dates like 03/04" (day first / month first); the opening range.
- **A value's sheet** (sub-sheet): name; found by label or by pattern; the key; several on one day (K); goal; colour; and **Found in your notes** — the newest `previewRows` readings as day and value, a count line ("41 values · 2 lines without a date"), "Nothing found yet" or the pattern's problem, recomputed 250 ms after the last keystroke in an area of one height. This is where a way of writing is tried before it is saved.
- **Two doors from a note** — the editor's overflow (`note_overflow_menu.dart`) and the browser row's action sheet (`note_row.dart`) gain **Chart**: no chart names the note → the setup with the note filled in; one does → that chart; several → a chooser of them with "New chart". Absent on a partner's note.
- **The drawer**: `Charts` under `Counters` in the Notes group.

Each new row gets its `SemanticsIds` entry with the slice that adds it, and each sheet joins `sheet_bottom_clearance_test.dart`.

### 4.9 Words

English, German and Romanian together (`l10n`): Charts / Diagramme / Grafice; Chart; Values; Notes; 7-day average; Goal; Latest, Change, Low, High, Average; Found in your notes; Note not found; the five folds; the two date orders. Values are shown as written, to at most two decimals, in the app's number format; a series has no unit of its own beyond its name and label.

### 4.10 Limits

`ChartMetrics`: `maxCharts` 50 · `maxNotes` 8 per chart · `maxSeries` 4 · name 60 (`kSavedListNameMaxLength`) · `lineScanMaxChars` 2,000 · `isolateThresholdChars` 65,536 · `readingCacheSize` 64 · `previewRows` 5 · `minVertexSpacing` and `minDotSpacing` set by the designer's spec.

## 5. Must not change

- A note's text is never written by a chart, and no value is persisted anywhere (H).
- The typing path and the save path do no chart work; `NoteRepository`'s content cache stays the only copy of a note's text.
- `CheckNumberReader`, its cache and the checks' verdicts: `test/utils/calendar_check_numbers_test.dart` and the pattern suite stay green unchanged, whatever §4.4 moves.
- A partner's note is never read, listed in a chart or offered the Chart action (M).
- The drawer's existing rows and order; the editor overflow's and the row sheet's existing entries and order; existing `NavDestinationKind` names and the restore's existence checks.
- Backup: an archive without `charts` imports exactly as before; `createX` stamps now, `importX` preserves.
- The Report's charts and `ReportMetrics` are not touched or generalised.
- No chart package enters `pubspec.yaml` (G).

## 6. Facts from the tree

- Numbers: `lib/utils/calendar_check_numbers.dart:346` `CheckNumbers` (`numberSource`, `parse`); `:13` `CheckNumberReader` and its shared memo; `lib/utils/calendar_check_pattern.dart:65` `CheckPattern`, `:166` `CheckPatternProgram`; limits in `lib/constants/calendar_check_metrics.dart`.
- The twin to copy for storage, service, backup and sync: `calendar_checks` — `docs/calendar-checks-roadmap.md` §4.2 and §4.12; pages `lib/pages/calendar_checks_page.dart`, `calendar_check_detail_page.dart`; bloc `lib/bloc/calendar_checks/`. Schema is at `currentVersion = 60` (`lib/database/migrations/database_schema.dart:4`).
- Date formats the app writes: `lib/pages/shortcut_editor_page.dart:88` `_dateFormats`; written by `lib/controllers/shortcut_applier.dart:266`.
- Headings: `lib/utils/markdown_line_shape.dart:265` `headingAt`; tasks and list markers: `lib/utils/markdown_list_syntax.dart:104` `parse`.
- Notes: `lib/repositories/note_repository.dart:38` `noteChanges`, `:227` `loadContentForNotes`; the refold precedent `lib/services/note_money_ledger_service.dart:245`; `AppConstants.ledgerRefoldDebounce` (`app_constants.dart:151`).
- Isolate precedents: `lib/utils/presence_stats.dart`, `lib/utils/day_timeline_layout.dart`.
- Painters to read first: `lib/widgets/report_trend_chart.dart:27` (labels in `build`, `_TrendPainter` at `:408`).
- Doors: `lib/widgets/app_drawer.dart:200` (Notes group, Counters at `:209`); `lib/widgets/note_overflow_menu.dart:9` `_NoteMenuAction`; `lib/widgets/note_row.dart:342` (the row sheet); `lib/widgets/note_picker_dialog.dart:16`; `lib/models/nav_destination.dart:21`; `lib/services/app_navigator.dart:975` `toCalendarChecks` and `:411` `toNoteEditor` (it can open a note at a heading, not at a line).

## 7. Slices

| | Slice | Builds | Proved by |
| --- | --- | --- | --- |
| S1 | The reader | §4.1 model and payload codec, §4.3, §4.4, §4.5 — pure Dart | unit suites: the twelve formats in three languages, the running date's rules, the blanked date, both modes, the folds, the average over a gap, a range's facts |
| S2 | Storage | §4.2 whole — table v61, DAO, service, backup key, sync binding and rules | DAO and service suites against in-memory Drift, the migration test, the sync and rules suites the checks extended |
| S3 | The data path | §4.6 — the data service and the two blocs | suites against fakes: read on demand only, the isolate threshold, invalidation on a note change, an absent and a partner's note |
| — | The look | the `designer`'s spec and one mock for §4.7 and §4.8; the owner's yes | — |
| S4 | The plot | §4.7 — geometry, painter, cursor | geometry unit tests (vertex bound, decimation keeps extremes, slice by search), a paint-count test for the cursor, goldens light and dark |
| S5 | The pages | Charts, a chart, the two nav kinds, the drawer row, §4.9 | widget suites, `de` at 2.0 and 360 × 780, restore of a deleted chart |
| S6 | Setup and the doors | the setup, a value's sheet with its preview, the Chart action in both menus | sheet suites per `ui-language`, the clearance test, the three door cases |
| S7 | Device pass and docs | a seed with two notes and a flow under `tool/qa/flows/charts/`; the `anta-context` entry and a reference file | `qa pass`, dark, `de`, 2.0, `qa errors` clean |

## 8. Definition of done

Every line of §5 re-read against `main..HEAD`; the gate green on the branch's head; a year of daily lines and a 300 K-character note each open their chart without a dropped frame on the emulator; the owner's own line (`- [x] 13.12.2026 :92.5kg`) reads as one point in the preview; the device pass green; the pull request written.

## 9. Deferred

- A negative number (the grammar has no sign).
- A value by time of day: a series' resolution is the day (§4.5).
- Other sources (counters, the money ledger, the calendar) and other kinds (bars, scatter): R, S and T leave each a place; none is designed.
- Notes per series (I), a second axis or a normalised view (J), the latest value on the Charts list (N), pinch and pan (O).
- Opening a note at the line a value came from — the editor opens at a heading only.
- A folder or a tag as a source; weekly or monthly buckets; a chart's export as an image.
- A topic in the notes guide.

## 10. For the owner

- S2 adds `charts` to the Firestore rules: deploy them (`firebase deploy --only firestore:rules`) before a build that contains S2 is installed on a phone that syncs.
- Defaults worth a look before S1: I (every series reads every note), K (last value of a day wins unless set otherwise), L (day first), N (the list shows no values).
