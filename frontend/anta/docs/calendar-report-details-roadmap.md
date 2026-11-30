# Calendar report details — design record (2026-11-29)

**Status: IMPLEMENTED 2026-11-30, uncommitted — every slice built, three independent reviews and their two fix passes done, the gate green (`+19889 ~17`, the benchmark at 1.48 of 1.75), the calendar device pass 38 of 38 with the three report flows green again after the last fix; §9.1 is what was built, §11 what was left.**

Asked for by the owner on 2026-11-29: "we have sections like the 'over time' that says per month how much you missed/got in an event. However, that is a bit too bare minimum, I'd like to have that section when I click on it get me to a page that says how many did I miss and got each month. Same with every relevant section in analytics module … Can you please check all examples and see if there's a relevant usecase to click on that section and get you on a page? You may implement anything, full permissions, quality is focus."

Every lettered decision below was taken by the lead on that delegation; each names the option not taken, so it can be overturned in one line.

Contents: §1 How to run this · §2 Why · §3 The audit, card by card · §4 Decisions · §5 The spec (§5.1 what opens what, §5.2 the Over time page, §5.3 the Goal page, §5.4 the When page, §5.5 the model and the fold, §5.6 architecture, §5.7 copy, §5.8 the designer's spec) · §6 Every case · §7 Behaviour · §8 Facts from the tree · §9 Slices and as-built notes · §10 Definition of done · §11 Deferred.

## 1. How to run this

A Fable 5.2 session leads (decisions are still open at the slice boundaries); one `implementer` and one `reviewer` (Opus 5.5) per slice; the `designer` before the page slices and the `design-reviewer` after them; the `qa-runner` for the device pass. Skills: `calendar-events`, `calendar-ui`, `ui-language`, `l10n`, `verify`, `flutter-principles`, `delegation`.

Read by section: §4 and §7 before any slice, then the slice's own part of §5 and its row in §9. The gate after every slice is the `verify` skill's: `dart analyze lib` clean, the whole suite green from the lead (seven chunks under the foreground cap on Windows), `flutter gen-l10n` with `untranslated.txt` empty when an ARB changed, §7's must-not-change list re-read against the diff. Never commit unasked; check in at each slice boundary with the uncommitted file count.

## 2. Why

The Report page summarises. Each card states a conclusion — a bar per month, a tile, a strip of twelve tints, a heatmap, an area's share — and stops there. The numbers behind the picture are either only in the screen reader's label (the twelve months of a strip, the chart's columns) or nowhere (hours per week, attendance per month, which weeks a goal was met, what a life area is made of). The original records chose that on purpose — "columns not tappable" (the report record's Q), "the cells are a texture, not a reading" (analytics S5 M), "record rows read-only" (S6 I) — because the page had no second level to send a tap to. The owner now asks for that level.

What a detail must give that the card cannot: the same numbers, counted by the same rules, one line per period; and from each line a way down to the events themselves. A detail that re-counted by its own rules would disagree with the card it opened from — the one failure this record is built to exclude (§5.5).

## 3. The audit, card by card

| Card | What it says | What it withholds | Verdict |
| --- | --- | --- | --- |
| Totals | five figures with deltas | how each figure is spread over the period, and over what | **Each tile opens the Over time page on its measure.** |
| Goals | the current period's pace, or "3 of 4 weeks met" | which periods were met and by how much; the streak beside them | **Each row opens the Goal page.** |
| Insights | a ranked sentence | nothing a page would add: its tap already lands on its subject (a group, a tag, Due soon, the overview's days) | No page. |
| Due soon | dated rows, expandable in place | nothing: a row opens its event | No page. |
| Records (year) | "Busiest month · June · 31 events" | the events of that month, week, trip or streak | **Each row opens the overview's list on the record's days** — the list is the page. |
| Months (year) | twelve tints per category | the twelve numbers (spoken only) | **Each strip opens that category's Over time page, by month.** |
| Categories | per category: count, hours, missed, its rows | the category over time; its events as totals | **An open group ends in an "Over time" row** to the category's page. The header keeps folding; the rows keep opening their event. |
| By tag | per tag: days, hours, money, its rows | the tag over time | **The same row**, to the tag's page. |
| Over time | columns: happened and missed per day, week or month | every number | **The card opens the Over time page** — the owner's example. |
| When | a 7 × 24 heatmap, the busiest day and hour in words | hours per weekday, hours per hour of the day | **The card opens the When page.** |
| Balance | hours and share per life area | which categories an area is made of | **Each row opens the area's Over time page, on Hours**, whose parts are the area's categories. |
| Missed, Ahead | dated rows with the presence button, "Show as list" | nothing: they are already the list | No page. |

Three pages serve every "yes": **Over time** (a subject's measure per period, then by part), **Goal** and **When**. Records go to the overview that already exists.

## 4. Decisions

All by the lead on the owner's delegation of 2026-11-29.

| # | Decision | Not taken, and why |
| --- | --- | --- |
| D1 | **A detail is a pushed page over the report**, never restored on launch, titled by its subject, sharing the report's bloc — so a mark made two levels down refolds the report, the detail above it and nothing else. | A bottom sheet (the owner said page; 53 weeks do not fit a 92 % box); a fourth entry in the view menu (a detail has no meaning without the report it came from). |
| D2 | **One page class, three bodies** (`ReportDetailSubject`: time, goal, when). | A page per card: seven pages that would each re-derive a period line, a refold dim and an empty state. |
| D3 | **The Over time page is a measure per period.** Measures: Events · Attendance · Hours · Tasks · Money, picked in a Show menu; the entry point picks the first one (§5.1). | One fixed table of every figure per row (three facts per caption wrap to three lines in German at 2.0, and a meter can only draw one of them); five separate pages. |
| D4 | **The menu always holds the five measures; one the subject has nothing of is disabled where it stands.** A measure asked for that has since emptied (a step, a refold) reads Events until it has data again. | Hiding measures: the menu would change shape between two periods of one visit. |
| D5 | **Units: Day while the span is ≤ 31 days, Week when it is longer than 7 days, Month when it touches two calendar months.** The page opens on the chart's own unit (`ReportMetrics.trendDayUnitMaxDays` / `trendWeekUnitMaxDays`), so its rows are the chart's columns. A By menu holds the units the span offers; a span that offers one draws no By row. | Opening a month on weeks (five rows read better than thirty, but then the page is no longer the table of the card that opened it — the unit is one tap away); persisting the pick (a setting for a per-visit lens). |
| D6 | **Every period of the span is a row, in calendar order, oldest first**, zero periods included: twelve months are twelve rows in every year, so nothing reflows on a step. A period with nothing in it is a read row; any other opens the overview's list on its days. | Newest first (the chart reads left to right, and the page is its table); dropping empty periods (a month with nothing is a fact, and the row count would change under a step). |
| D7 | **A period after today reads what is ahead** ("3 ahead"), a period holding today reads both; in a plan every period reads its plan. | Zeros after today, as the chart draws them: the table would end in a run of empty rows that are not empty. |
| D8 | **Under the periods, the subject's parts by the same measure**: categories for the whole report and for a life area, events for one category and for one tag, none for one event. A part opens its own Over time page on the same measure and unit. This is the way down to one event's history. | An entry point per event on the main page (the routine row's tap is the event's sheet, the report record's V, and stays); no parts (then one event's months cannot be reached at all). |
| D9 | **A period's numbers are the report's own totals rule applied to that period's days** (`CalendarReportBuilder.foldTotals`): kept, missed, attended and hours sum to the tiles, and under the chart's unit kept and missed equal its columns. Tasks follow D27 per period (a shared text counts once in each period it occurs in), so they need not sum — said here, not on the page. Money is each event's net on its start day (analytics P). Hours are the Hours tile's (counts-as included, only where the kind counts hours), which is not always a Categories header's (durations only). | A second counting rule for the detail; widening `CalendarReport` with per-period cells for every scope (every fold would pay for a page most visits never open). |
| D10 | **Folded on demand, never in the main fold.** `CalendarReport`, `CalendarReportBuilder.fold`, the memo key and the benchmark bound are untouched; the service keeps the span's input beside its report so a breakdown scans nothing, and memoises breakdowns in an LRU of their own. | Eager per-period cells (above). |
| D11 | **Two summary rows at most above the periods**: the total in the measure's words, and for Events, Hours and Money an average per unit — the total over the whole units counted, a part-unit by its share of days, so a month by weeks with a one-day first week is not divided by six. | Best and worst period rows (the meters already show them); a mean over buckets (wrong for part-periods). |
| D12 | **The detail carries the report's band** — the period with ◄ ►, no Period menu — stepping the shared bloc, so the report underneath is on the same period on the way back. | A caption naming the period with no step (the natural next question on "each month of 2026" is 2025, and it would cost back, ◄, scroll, tap); a band of the detail's own (two periods in one visit that can disagree). |
| D13 | **A subject with nothing in the period keeps its page** and says so in one caption; it never closes under the finger. | Popping the route when a step empties the subject. |
| D14 | **Goals rows open the Goal page** (supersedes analytics S4 G for goal rows; an insight's tap still reveals its group); the page links on to the category's Over time page and to the list. **Months strips open the category's Over time page** (supersedes G for strips). **Records rows open the list** (supersedes S6 I). **Over time and When are buttons** (supersede the report record's Q and S5 M's "no target"; a column and a cell are still no target — the card is). **Totals tiles are buttons**, except a compared view's second card and an empty period. | Keeping the reveal and adding a second affordance per row: two taps with two meanings on one 48 dp row. |
| D15 | **A surface that wires no way to a detail draws none**: the guide's stage, which passes no callback, stays byte-for-byte as it is. | A dimmed chevron on the stage: a dead control in a lesson. |
| D16 | **No detail in the share and none in a digest.** The Markdown share stays the page's cards. | Sharing a breakdown (§11). |
| D17 | **On a detail the band's second line stays blank**: the band names the period, the summary names the subject's numbers (the band is handed no report). | The report's own counts there (the designer's default A): on every page but the whole report's it would put two totals that differ on one screen, and on that one it would repeat Total. |
| D18 | **The cue is a chevron at the end of the name line** — a meter row's label, a tile's label, a chart card's caption line — and a row's caption leads with the bare figure ("18 · 1 missed"), the unit being the Show row's. Both from the designer's measurements (the spec's E and F), accepted. | A trailing chevron column (it costs the Goals rows a caption line and shortens every meter); the unit word in every row (two lines at 1.3, three in German at 2.0). |
| D19 | **The Over time card's chevron stands in its top row, after the peak figure** (after the three reviews; supersedes D18 and the spec's §3 for this one card). On a 360-wide phone the commonest caption — "Most on Thursday · usually 6:00 PM – 7:00 PM" — fills its line, so a cue on the caption line cost the card a line there, stranded "PM" on it, and let a refold that changed the caption move the page under the finger. In the top row the cue costs no height in any cell, with or without a caption. The When card has no free top line and a shorter caption: it keeps the caption line, and where the caption's last line is too full the chevron takes a line of its own under the whole caption — never a narrowed caption. | The caption line everywhere (above); the section label (a 12 sp target, and a refold anchor). |
| D20 | **A row opens exactly when its caption shows a figure for the measure shown**; one reading the empty word or "Not tracked" is a read row. So a month of untimed events under Hours opens nothing, though it holds events. And **a Totals tile opens only when its measure has something to show** — an Hours tile at nothing is inert. | Opening whatever the bucket holds, whatever the page says (A1's first rule): a row that reads "Nothing", shows a chevron and is spoken as a button. |
| D21 | **A part is listed when it has anything to say under the measure** (`hasData`), not only when its value is above zero: under Attendance "0 of 5 attended" is the row that matters most. Rank by the value, then the breakdown's order. Amends D8's "non-zero". | Hiding zero parts: tapping the Missed tile then hid the categories with the most misses. |
| D22 | **No row of a detail changes height with its figures** — the summary rows and the Goal page's read rows are a label over a template-measured caption, as the period rows are. Where a template cannot know a figure's width (a count past three digits, an amount, a goal's value far over its target) it is written with the digit count of the largest such figure the page holds, never fewer than the standing template — the analytics record's own rule for S5 and S6: a refold that crosses a digit count may change the height, and nothing else does. | Label–value pairs whose value drops under the label when it is long (Total was 48 dp in October and 54 in 2026); fixed three-digit templates (a year of rent was cut by the ellipsis). |
| D23 | **An empty subject's page is its caption** — the bar, the band, the controls disabled where they stand, one sentence, the footer disabled — with no row per period. Named for a category, an area, a tag or an event that still exists; nameless ("Nothing in this period.") for the whole report, for When, and for a subject that no longer exists (a deleted category resolves to Other, and "Other has nothing" would be false). Amends D6 for the empty case and the spec's §8. | Twelve or thirty-one rows reading "Nothing" under the caption. |
| D24 | **On a year that is still running the Goal page says two things** — the goal's own row reads the current period ("1 of 2 · one more by Sunday") and This year reads the tally; **on a finished year one row says the tally**, as the Goals card does. | The card's row unchanged on the page: on the only span that draws This year, the two rows were word for word the same. |
| D25 | **The When page draws whatever time the period holds**, also under the card's threshold of ten timed days: the card withholds a "busiest day" it cannot stand behind; hours per weekday are facts at any count. **The group's "Over time" row carries no "Opens details" hint**: its label names where it goes. **The most-social-month record lists the Social categories**, the ones it counted. | The empty page under ten timed days (it would hide real hours on a step); the hint on every button (the spec's M, written for targets whose label is a figure); the page's allowlist for that record (its list would hold more events than its number). |
| D26 | **The Goal page lists the periods of the goal's life**: a period that ends before the category's first event is not listed — the bound the model's own streak and year tally keep. Seen on the device: a goal set on a category whose first event was four weeks old listed January to September as "0 of 3 · missed" under the alarm glyph. The model's `periods` are unchanged (the Goals card and its suites read them); the page filters. | Listing the span's every period as the model holds it (nine failures for months in which the category did not exist); a field on `ReportGoal` for the bound (it would change the model's equality under suites that compare whole goals). |

## 5. The spec

### 5.1 What opens what

| From | Subject | Opens on |
| --- | --- | --- |
| Totals tile Events / Planned | time · whole report | Events |
| Totals tile Attended, Missed | time · whole report | Attendance |
| Totals tile Hours | time · whole report | Hours |
| Totals tile Tasks | time · whole report | Tasks |
| The Over time card | time · whole report | Events |
| A Balance row | time · that life area | Hours |
| A Months strip | time · that category | the category's primary: hours → Hours, attendance → Attendance, tasks → Tasks, money → Money, anything else → Events; unit Month |
| The "Over time" row of an open Categories group, on the page and in the "n more categories" sheet | time · that category | the same mapping |
| The "Over time" row of an open By tag group | time · that tag | Events |
| A part row on an Over time page | time · that category or event | the measure and unit shown |
| A Goals row | goal · that category | — |
| The Goal page's "Over time" row | time · that category | the goal's measure, by the same mapping |
| The When card | when | — |
| A Records row | the overview's list, `start .. end` of the record, over its category — for the most social month the Social categories it counted, for a month or a week record the page's allowlist | — |

A Totals tile opens only when its measure has something to show (D20); the Over time card's chevron stands in its top row and every other cue at the end of a name line (D18, D19). The whole report's subject lists its days under the page's allowlist; a category's under that category; an area's under its categories; a tag's under the tag's categories (as the tag's Show as list does today); an event's under its category.

### 5.2 The Over time page

Top to bottom, on `pageGround`, in grouped form rows:

1. The bar: back, the subject as title — "Over time", a category's name, a life area's name, `#tag`, an event's title.
2. The band (D12).
3. The controls group: **Show** (a `FormMenuRow` of the five measures, D4) and **By** (the units the span offers, D5; absent when there is one).
4. The summary group (D11): Total, and Average where it applies.
5. A section label naming the unit — Days, Weeks, Months — and one `FormMeterRow` per period (D6, D7): the period's name; the measure's figures as a caption on template-measured lines; a meter of the measure against the largest period (Attendance and Tasks: the share kept of the period's own total); a trailing chevron on a row that opens.
6. A section label naming the parts — Categories or Events — and one row per part that has anything to say under the measure, the largest first (D8, D21): avatar and name, the figures, a meter against the largest part, a chevron where its caption shows a figure (D20).
7. The footer group: Show as list (the subject's days over the whole span).

Row figures, en (the designer finalises the words in §5.8):

| Measure | A counted period | Extra |
| --- | --- | --- |
| Events | "12 events" | "· 3 missed" when any; "· 2 ahead" when any; a plan: "12 planned" |
| Attendance | "9 of 12 attended · 75 %" | "· 2 ahead"; nothing tracked: the empty word |
| Hours | "14.5 h" | "incl. 2 h counted as" stays the main page's |
| Tasks | "9 of 12 tasks" | |
| Money | "240 lei spent" | "· 80 lei received" when any |

A period with nothing reads the empty word and opens nothing.

### 5.3 The Goal page

1. The bar: back, the category's name. 2. The band.
3. **Now** — the Goals card's own row for this goal, drawn by the one widget the card draws it with — then a read group: **Goal** (the target in the category editor's own words) and **This year** (the year's tally, when the report holds one). No Streak row: the Now row's caption carries the streak (the spec's C).
4. For a periodic goal, a section label naming its period — Days, Weeks, Months, Year — and one row per `ReportGoal.periods` from the one holding the category's first event on (D26), oldest first: the period's days; "3 of 3" with the state's word; the card's own state glyph at the label's end; a meter of value over target in the category's colour; a tap to the overview's list on the period's days.
5. For a *max gap* goal, read rows instead: the last time and how long ago ("over a year" beyond the lookback), and the longest gap in the period — the Goal row above already says the limit.
6. The footer group: Over time (the category's page on the goal's measure) and Show as list.

A goal period counts its whole days even where it starts before the span (the lookback) — so its row says the goal's number, which is not the Over time page's number for a clipped week. That is the goal's rule (analytics §6.6), kept.

### 5.4 The When page

1. The bar: back, "When". 2. The band.
3. The heatmap card as the report draws it, as the picture the tables read; its caption is the busiest day and hour, so no row repeats it (the spec's D).
4. "By weekday": seven rows from the week start — the weekday, its hours and share, a meter against the fullest weekday.
5. "By hour": one row per hour that holds time, in clock order — the hour as the phone writes it, its hours and share, a meter against the fullest hour.

Read rows: a weekday or an hour has no list to open. Everything is read from `ReportWhen.cells`; nothing folds.

### 5.5 The model and the fold

`lib/models/report_breakdown.dart`:

- `ReportScope` (sealed, `Equatable`): `ReportScopeAll` · `ReportScopeCategory(categoryId)` · `ReportScopeArea(area)` · `ReportScopeTag(key)` · `ReportScopeEvent(eventId)`. Category ids are resolved ids, as `CalendarReport.categories` keys its groups.
- `ReportBreakdownMeasure { events, attendance, hours, tasks, money }`.
- `ReportBreakdownCell`: `totals` (a `ReportTotals` over the cell's counted days), `ahead` (occurrences after today plus today's pending ones; 0 in a past span and in a plan), `spentCents`, `receivedCents`; `valueOf(measure)` / `hasData(measure)` so every reader ranks and gates alike.
- `ReportBreakdownBucket`: `start`, `end` (inclusive, clipped to the span), `countedDays` (its days inside the counted range), `unitDays` (the whole unit's length: 1, 7, the month's days), `cell`.
- `ReportBreakdownPart`: `categoryId` or `eventId` (exactly one), `cell`.
- `ReportBreakdown`: `scope`, `unit` (`ReportTrendUnit`, reused), `units` (what the span offers, D5), `tense`, `buckets` (every period of the span), `total`, `parts` (catalogue order for categories, title order for events — the page ranks by the measure), `categoryIds` (the resolved categories the scope's occurrences fall in — what its list is asked for).

`CalendarReportBuilder.foldBreakdown(ReportInput input, {required ReportScope scope, required ReportTrendUnit unit})`, pure, beside `fold` and sharing its private rules (`_settled`, `_isMissed`, `_minutesOf`, `_categoryOf`, `_weekStartOf`, the tag extraction) — in a `part` file if the builder's size asks for it. One walk of the settled samples: scope filter → bucket index (the trend's own arithmetic, extracted so the two cannot drift) → counted or ahead; then `foldTotals` per bucket, per part and once over the counted range. `CalendarReportBuilder.breakdownUnits(span)` and `trendUnitOf(span)` hold D5 and the chart's rule.

Pinned by tests (these are the page's promise, D9):

1. Whole report, any unit: the buckets' `occurrences`, `kept`, `missed`, `attended`, `tracked`, `minutesKept`, `nominalKept` sum to `CalendarReport.totals`; `total.totals` equals it outright, tasks included.
2. Under `trendUnitOf(span)`: bucket *i* starts where `trend.buckets[i]` does, with its `happened` and `missed`.
3. A category: `total.totals.kept` is its `ReportMeasures.count` and its Categories group's `count`; its money is its measures'; its events' parts sum to it.
4. A life area: `total.totals.minutesKept` is `CalendarReport.balance[area]`.
5. A tag: `total.totals.kept` is `ReportTag.count`; its money is the tag's.
6. Current span: nothing after today is counted, today's pending occurrence is ahead, and `ahead` sums to `CalendarReport.aheadCount` for the whole report. A plan: every occurrence counted, nothing ahead, nothing missed.
7. A partner's events never arrive (the sampler's scope already holds mine alone).

### 5.6 Architecture

`Page → BLoC → Service → builder`, nothing new in kind:

- **Service.** `CalendarReportService.breakdown(CalendarReport, {scope, unit})`: the input a report was folded from is kept **by that report object** (an `Expando`), and so are its breakdowns (a small LRU per report, `ReportMetrics.memoBreakdowns`) — a breakdown counts the report it was asked for and nothing newer, scans nothing (`scanCount` pins it), and dies with its report. A report this service did not fold answers null. `report()` folds and scans exactly what it did. (As first built it re-derived the report's key from the request, whose window reads the catalogue's, the holidays', the profiles' and the ledger's revisions live: a revision that moved before the bloc's next fold would have had a detail count newer data than the report under it. The S1 review found it; §9.1.)
- **Report bloc.** `CalendarReportBloc.breakdown({scope, unit})` — a query over the report it last folded, as `CalendarBloc.eventsForDay` is a query; null before the first fold. No event, no state field: the report page's state and its `_heard` logic never see a detail.
- **Detail bloc.** `ReportDetailBloc` (`lib/bloc/calendar_report/`), one per detail page, closed with it: listens to the report bloc; on a new report re-asks its breakdown; holds the Show and By picks. Its state carries the `ReportShown` it read, the breakdown and the picks. The first frame of a pushed detail already has its rows: the first breakdown is asked when the bloc is built, in the route's creation, never in a `build`.
- **Page.** `CalendarReportDetailPage(subject)` under `BlocProvider.value` of the report's bloc, pushed by `AppNavigator.toCalendarReportDetail` with no destination stamp. It asks again on resume and on the way back from a page above it, as the report does (the report underneath is covered and asks nothing). Its body dims over a refold as the report's does (the dim widget moves out of the report page to be shared).
- **Body callbacks.** `ReportBody` gains one callback, `onDetail(ReportDetailSubject)`; null leaves every detail target inert and cue-less (D15). A Records row needs none: it goes to the list through `onShowAsList`, which the body already has, and is inert where that is null.

### 5.7 Copy

Every string through `AppLocalizations`, en / de / ro together, plurals in ICU. Reused where the words exist: the section names, the tile names (the measures' names: Events, Attended → "Attendance" is new, Hours, Tasks), Show as list, the hours and money formatters, the goal's caption and state words, the weekday and month names from `intl`. New: the Show and By labels, the unit names singular and plural, "Attendance", "Money", Total and Average with "{value} a day / week / month", the figures of §5.2, the empty word and the empty page's caption, the Goal page's row labels, By weekday / By hour, and the spoken hint that a card or a tile opens a page. Keys are prefixed `reportDetail`.

### 5.8 The designer's spec

`docs/calendar-report-details-spec.md` (2026-11-29, Opus 5.5, from real-font renders at 360 × 780 and 412 × 915, light and dark, 1.0 / 1.3 / 2.0, German at 2.0): the cue family (§2–§3), the one primitive change — `FormMeterRow` with an optional leading and a label colour (§4) — the page's chrome (§5), the three bodies (§6–§8), the copy (§10), the ids (§11), what must not move and the tolerances (§12).

The lead's ruling on its lettered defaults, on the owner's delegation: **B–M accepted** (B the period holding today wears a `primary` label; C no Streak row; D no Busiest row; E, F as D18; G templates drop "ahead" outside a current span and "missed" where nothing is tracked; H period rows have no leading box; I one value per meter; J "Not tracked" against "Nothing"; K the group's Over time row is last; L a caption-less chart card gains a chevron line; M the spoken hint). **A overruled** by D17.

The shared pieces both build streams read were placed by the lead before either started: `lib/models/report_detail.dart` (the subjects and the two measure mappings of §5.1, with `test/models/report_detail_test.dart`), `ReportMetrics.cueGap` / `detailTemplateCents`, and `reportLabelEnd` in `report_category_group.dart`.

## 6. Every case

| Situation | What happens |
| --- | --- |
| Tap Over time on "This year" | Twelve month rows, January first, each "n events · m missed"; December (ahead) reads what is ahead. Show: Events. By: Week · Month. |
| Tap a month row | The overview's list on that month under the report's allowlist; back returns to the detail at the same scroll offset. |
| Mark a missed day present in that list, come back | The calendar's change refolds the report; the detail re-asks its breakdown and dims while it lands; the row's figures move, its height does not. |
| Tap the Hours tile | The same page, Show: Hours — a row per period in hours. |
| Tap the Missed tile | Show: Attendance — the missed are the gap in each row's "9 of 12 attended". |
| Tap a tile on an empty period | Nothing: the tiles are muted and inert. |
| Tap a tile on a plan (Next month) | The page with Events reading "planned"; Attendance disabled. |
| Tap a tile of a compared saved view's second card | Nothing: the second card is another selection's. |
| The span is one week | Seven day rows; no By row. |
| A month's report | Opens by Day (the chart's unit); By offers Week. |
| A custom span of 400 days | The service folds its last 366 days (D33), and the page lists those. |
| Step ◄ on a category's page to a period it has nothing in | The page stays: its controls disabled where they stand, one caption saying the category has nothing in that period, the footer disabled, no row per period (D23). |
| The category is deleted while its page is open | Its events move to Other (the category service's rule); the refold finds no occurrence under the old id: the empty page, titled with its section and saying "Nothing in this period." — never "Other" (D23). Back leaves it. |
| A goal's target is removed in the editor while its page is open | The refold holds no goal for it: the empty page. |
| A goal on a category whose first event is in October, on This year | The periods start at October: the months before the category existed are not listed, and nothing calls them missed (D26). |
| A Totals tile whose measure holds nothing (Hours with no timed event) | It is not a button and wears no chevron (D20). |
| Under Hours, a month whose events have no duration | Its row reads "Nothing" and opens nothing, though the month holds events (D20). |
| Tap the Missed tile where one category missed everything | Attendance, and that category is in the parts at "0 of 5 attended" (D21). |
| A tag's last tagged day is unmarked | The tag leaves the report: the empty page. |
| Text scale 2.0, German | Rows keep template-measured caption lines; the controls stack as the language's menu rows do; nothing clips. |
| A digest's tap arrives while a detail is open | The navigator collapses onto the report underneath, as it does today; the detail closes with the routes above it. |
| The app is killed and restored | It reopens on the report; a detail is never restored (D1). |
| The guide's Report stage | Draws no cue and answers no tap (D15). |
| A partner's events | Never in a breakdown: the report's scope holds mine alone. |
| Not paired | No share service is touched: a detail reads the report's bloc and nothing else. |
| Midnight passes with a detail open | The detail asks on resume; the periods holding today move, and the page follows the bloc. |

## 7. Behaviour

**Must not change**

- `CalendarReport` — every field, its `props`, its equality; `CalendarReportBuilder.fold` and `foldTotals` for any input; the service's `report()` — its memo key, `foldCount`, `scanCount`, the benchmark's 1.75 × bound; `ReportMarkdown`; the digest's words.
- `ReportBody`'s existing callbacks and what each does; cards absent without content; every row's height rule; the refold anchor; `EndSlackSliver`; the folds; "n more" / "Show less"; a group's Show as list; a dated row's, a routine row's and a Due soon row's tap; the Compare with row; an insight's four targets.
- The report page's `_heard` logic, its slack arming, its Keep-notice and look handling; the report bloc's events and states.
- The guide's stage and its pins; the overview; settings (none is added); the schema, backup and sync (nothing is persisted).

**Deliberately changes**

- The Over time and When cards and the Totals tiles answer a tap and say so (button semantics, a hint, a visible cue).
- Goals rows and Months strips open a page instead of revealing the Categories group; every goal row is now tappable, whether or not its category has a group.
- Records and Balance rows answer a tap.
- An open Categories or By tag group is one row taller: it ends in "Over time".
- `ReportMoreCategoriesSheet` can answer with a category to open in detail.

## 8. Facts from the tree (2026-11-29, re-grep before editing)

- The body and its cards: `lib/widgets/report_body.dart` (`_card` :845, `_labelled` :923, `_goalsCard` :1027, `_monthsCard` :958, `_recordsCard` :936, `_tagsCard` :986, `_toGroup` :1095, `_buildCard` :1183, footer :1286; `ReportBand` :56).
- Cards: `report_totals_card.dart` (`_tile` :229, no tap today, semantics :245); `report_trend_chart.dart` (one `Semantics` node `report-trend` :113); `report_when_chart.dart` (:100); `report_analytics_cards.dart` (`ReportGoalsCard` :39 with `_GoalGlyph` :72, `ReportBalanceCard` :570, rows `onTap: null` :621 / :702); `report_year_cards.dart` (`ReportRecordsCard` :44, `ReportMonthsCard` :351 with `onCategoryTap`).
- Groups: `report_category_group.dart` (`ReportGroupRows` :38; `rowCount` :183; `_slotOf` :194; the Show-as-list row :257; `_disclosure` :415); `report_group_stack.dart` (`_toggle` :365); `report_more_categories_sheet.dart` (`ReportSheetResult` :18).
- Rows: `FormMeterRow` `lib/widgets/form_rows/meter_and_stepper_rows.dart:19` (`trailing`, `labelTrailing`, `captionLines`, `marker`, `chart`; no chevron of its own); `FormSectionLabel`, `FormActionRow.disclosure`, `FormMenuRow`, `FormLabelValue`, `FormChevron` under `lib/widgets/form_rows/`.
- The page: `lib/pages/calendar_report_page.dart` (`_buildBody` :779, `_openMoreCategories` :855, `_askAgain` :285, `_RefoldDim` :1059); the bloc `lib/bloc/calendar_report/calendar_report_bloc.dart` (`_fold` :421, `_request` :509); the service `lib/services/calendar_report_service.dart` (`report` :186, `_input` :427, `_samples` :744); the builder `lib/utils/calendar_report_builder.dart` (`foldTotals` :44, `fold` :132, `_trend` :1927, `_settled` :2067, money :394–418, tags :584–614).
- Navigation: `lib/services/app_navigator.dart` (`push` :93, `toCalendarOverviewLook` :1106, `toCalendarReportSettings` :853); the pushed pages' bar is `SettingsAppBar` (`lib/widgets/unified_app_bars.dart:427`).
- Words: `lib/utils/report_labels.dart` (`hours` :191, `trendWords` :457, `goalCaption` :1046, `goalStateWord` :832, `whenWords` :1735, `shares` :1769, `_weekSpan` :1935, `_rowDay` :654); `lib/utils/category_profile_labels.dart` (`targetKindName`, `targetPeriodName`).
- Ids: `lib/constants/semantics_ids.dart` :1618–1765 (`report-*`). Flows: `tool/qa/flows/calendar/28_report.txt`, `32_report_cards.txt`, `33_report_year.txt`, `34_report_cards.txt`.
- Suites: `test/widgets/report_body_test.dart`, `calendar_report_page_test.dart` (+ `support/report_robot.dart`), `report_totals_card_test.dart`, `report_trend_chart_test.dart`, `report_when_chart_test.dart`, `report_analytics_cards_test.dart`, `report_year_cards_test.dart`, `report_category_group_test.dart`, `report_group_stack_test.dart`, `report_more_categories_sheet_test.dart`; `test/utils/calendar_report_builder_test.dart`; `test/services/calendar_report_service_test.dart` (+ `_benchmark_test`); `test/bloc/calendar_report_bloc_test.dart`.

Nothing is retired: no widget or constant exists twice after this.

## 9. Slices

| Slice | Holds | Runs |
| --- | --- | --- |
| S0 | This record; the designer's spec (§5.8) | lead; `designer` |
| S1 | §5.5 and the service and report-bloc parts of §5.6, with their suites — pure Dart, no widget | `implementer`, `reviewer` |
| S2 | The detail page, its bloc, the navigation, the Over time body, the words; the entry points of Totals and Over time | `implementer`, `reviewer` |
| S3 | The Goal and When bodies; the entry points of Goals, Months, Records, Balance, When, the groups' Over time row and the sheet's answer; the flows | `implementer`, `reviewer`, `design-reviewer` |
| S4 | The device pass; the feature doc's addendum, the skill's references and rule lines | `qa-runner`, lead |

As run, S2 and S3 were cut the other way — by what the files are, so two builds could run at once on disjoint files: **stream A, the pages** (A1 the page, its bloc, its route and the Over time body; A2 the Goal and When bodies) in the main tree, and **stream B, the cards' taps** (B1 Totals, Over time and When; B2a Goals, Balance, Records, Months; B2b the groups' Over time row and the sheet's answer) in a worktree at `%TEMP%\anta-wt-rb`, each run merged into the main tree by patch when it finished. The pieces both streams read — the subjects, the two metrics, the cue builder — were placed by the lead first.

### 9.1 As built

**S1 — the breakdown (2026-11-29).** `lib/models/report_breakdown.dart`; `CalendarReportBuilder.trendUnitOf` / `breakdownUnits` / `foldBreakdown` with the fold in the builder's first `part` file, `lib/utils/calendar_report_builder/breakdown.dart`; one private `_bucketsOf` gives the trend and the breakdown their period starts and a day's index, so the chart's columns and the page's rows cannot drift; `CalendarReportService.breakdown`; `CalendarReportBloc.breakdown`; `ReportMetrics.memoBreakdowns`. Suites: `test/utils/calendar_report_breakdown_test.dart` (30 — the seven invariants of §5.5, each against `fold` of the same input; week starts, year edges, the month unit, a multi-day one-off, tasks per period, tag money, part-periods), `test/services/calendar_report_breakdown_service_test.dart` (8), `test/bloc/calendar_report_bloc_breakdown_test.dart` (8). The existing builder, service, bloc and trend-chart suites pass unedited.

The review (one `reviewer`, read-only) found the fold sound against `fold` and one design fault in the memo: the service re-derived the report's key from the request, and the key's window reads the catalogue's, the holidays', the profiles' and the ledger's revisions live — so a revision that moved before the bloc's next fold made `breakdown()` drop the report, scan and fold a newer one on the caller's frame, and count data the report on screen did not hold. Fixed by keying on the report object (§5.6): an `Expando` holds each report's input and its breakdowns, `breakdown()` takes the report, never scans, and answers null for a report it did not fold; the bloc keeps no request. The review's test gaps were closed in the same pass (a plan and a current span whose samples carry `missed` flags after today, Sunday and Saturday week starts, the three branches of `report()` under a breakdown, a revision moving after the report). Decided and left: a tag's `categoryIds` are wider than its By tag row's (a missed tagged day is in the tag's list); a part may hold money and no occurrence (a cancelled one-off with a ledger — the measures count it too).

**B1 — Totals, Over time and When open (2026-11-29).** `ReportBody.onDetail`; `ReportTotalsCard.onTileTap`, `ReportTrendChart.onTap`, `ReportWhenChart.onTap`, each null by default and then drawing today's tree exactly; `reportDetailHint` and `reportChartCaptionLine` beside `reportLabelEnd`; the keys `reportDetailOpensHint` and `reportDetailOverTimeOf`. Totals stays inert before the first report, on an empty period and on a compared view's second card. Decisions the spec left open: a wrapped tile label keeps its chevron on the first line; the hint is Android-only behind the header menus' gate. No existing expectation changed; the guide's suites pass unedited (686).

The gate after S1 and B1, from the lead: analyze clean; the benchmark's ratio 1.47 against the 1.75 bound (1.45–1.49 before); the whole suite `+19669 ~17`, no red (it was `+19513 ~17`).

**A1 — the page and the Over time body (2026-11-29).** `FormMeterRow` with an optional `leading`, a `labelColor` and a `semanticsHint`; `lib/utils/report_detail_labels.dart` (`ReportDetailLabels`: the subject's title, the measure and unit names, a period's label, a cell's caption and its templates, the spoken facts, the Total and the Average) with `ReportLabels.weekSpan` made public; `lib/bloc/calendar_report/report_detail_bloc.dart` with its event and state files (one `Equatable` state for the whole visit: the report bloc's state as last heard, the breakdown, the asked measure and unit, and the effective measure of D4); `CalendarReportBloc.askAgain()`, the one ask-again both pages call; `lib/widgets/report_refold_dim.dart` (`ReportRefoldDim`, moved out of the report page unchanged); `lib/pages/calendar_report_detail_page.dart`; `lib/widgets/report_detail_time_body.dart`; `AppNavigator.toCalendarReportDetail` (no destination stamp, under `BlocProvider.value`); the detail ids after `reportViewTile`; the report page's `onDetail`. Suites: `report_detail_labels_test` (12), `report_detail_bloc_test` (8), `calendar_report_detail_page_test` (12) with `support/report_detail_robot.dart`, five cases in `form_rows_test`.

Decided in the build, each reversible: existing words are reused where they exist (`reportEventCount`, `reportPlannedCount`, `reportAheadCount`, `reportPercent`, `reportTileEvents`) instead of the spec's new keys; a plan offers no Attendance; a period row opens when it holds events or money, whatever the measure shown; "ahead" is said under Events and Attendance only, and Attendance's counts every occurrence ahead, the cell holding no split by tracked; a part's meter is its value over the largest part for every measure, a period's is the share kept for Attendance and Tasks; the Average's figure goes through the hours formatter's `#,##0.#`.

Found: a week that crosses a month offers Month under D5's rule, so "a week draws no By row" holds only inside one month — kept, the rule is the span's, not the period kind's. A pushed route's rows are not found by `find.bySemanticsIdentifier` while the route animates in; the robot finds them by the row's `identifier`.

**B2a — Goals, Balance, Records and Months open (2026-11-29).** `ReportGoalRow` (the Goals card's row, public, `onTap` null drawing the read row) with `ReportGoalRow.captionLinesAt` and `ReportGoalStateGlyph(GoalState)` — the one source the Goal page draws its Now row and its periods' glyphs from; `canTap` gone from the Goals and Months cards (every row opens when wired, D14); `ReportBalanceCard.onAreaTap`; `ReportRecordsCard.onRecordTap`, which the body sends to `onShowAsList` with the record's days and its category, or the page's allowlist. Thirteen expectations that pinned the reveal of a group from a goal or a strip now pin the page, or an inert row where nothing is wired.

Accepted: at 2.0 on 360 the chevron narrows a Records row's name line enough to wrap six names over en, de and ro, and those rows are 36–40 dp taller than the read row — the spec's risk (2). A record's name is fixed per kind, so no refold moves it; no row changes at 1.0 or 1.3, and no caption line changes anywhere.

**B2b — the groups' Over time row (2026-11-29).** `ReportGroupRows.onDetail`: an open Categories or By tag group ends in `FormActionRow.disclosure(chevron_right, "Over time")`, after its rows, a capped Show as list and the "n more" / "Show less" row — its own key slot, never drawn on Missed or Ahead, whatever is wired; `reportCategoryDetail`, the one builder of a category's subject, shared by the body and the sheet; `ReportMoreCategoriesSheet.show(showOverTime:)` and its answer `ReportSheetDetail`, under the sheet's one-answer guard; the ids `report-detail-open-<card>-<categoryId>` and `report-detail-open-tag-<key>`. "Show less" needed no change: it takes its jump from the rows that leave (the shown rows and a capped list row), and the new row stands after the disclosure, so it never leaves — pinned by the wired twins of the stack suite's three compensation cases. No existing expectation changed.

**The first wiring of the page, and what it found (2026-11-29).** With `onDetail` passed, five page cases went red. Two were defects in the cue and one was a crash older than this rework:

- **The crash** — `flushSemantics` threw `geometry!` null when the "n more categories" sheet was pushed over a scrolled-down page with semantics on: the report record's D44, until now seen once and never reproduced. Bisected: no tap caused it; the chevron line's 30 dp alone did, by moving the page's geometry. The cause is three things at once: (1) `_ReportViewState.didChangeDependencies` read `ModalRoute.of(context)` to subscribe to the route observer, which makes the whole page depend on its route's status, so a push — which flips `isCurrent` — rebuilt the entire page in the push frame, and every `Semantics` below got new properties and was marked dirty; (2) the push landed in the frame right after a scroll jump; (3) the page held laid-out but invisible semantics nodes off the top (group rows scrolled away). Flutter 3.44 then hands a dirty invisible node to a cached "first ancestor with clean geometry" it did not refresh in that flush (`object.dart` :1612–1624), whose geometry is null under the route's barrier. **Fixed where the class lives**: `lib/widgets/route_subscription.dart` — `RouteSubscription`, a leaf that owns the `ModalRoute.of` dependency and the observer's subscribe and unsubscribe, so a push rebuilds the leaf and nothing below it. Both report pages use it and read `ModalRoute.of` nowhere. Pinned: the reproducer, unedited; the report page scrolled to its end with a sheet, a menu and a detail pushed over it; the detail page with a part's page and a menu pushed over a scrolled month of days.
- **The Totals card grew 2 dp at 1.3 in German**: the chevron's box was one scaled line tall, a fraction of a dp taller than the laid-out label line, once per tile. The chevron now sits in a box that adds no height, on the label's first line; the card suite pins the unwired size at 1.0 / 1.3 / 2.0 in en, de and ro.
- **A chart's caption wrapped a line sooner when wired**: the spec's `Row[caption, gap, chevron]` took 32 dp from the caption, so a refold to a longer caption grew the card by a line and moved the end of the page (three end-slack pins). The caption is now laid out at its full width with the chevron at the end of its last line where that line has `cueGap` + the chevron of room, and only a fuller last line falls back to the row — which costs that one line, as an unwired caption that grows a line on a refold already does.

**The merge.** Stream B's last two runs came in by a three-way patch (two conflicts, both where each side had added to the same place: the helpers at the end of `report_category_group.dart`, and one test group). Reconciled by hand: one hint parameter on `FormMeterRow` (`semanticsHint`, A1's; B2a's `hint` renamed at its five call sites), and the page's answer to `ReportSheetDetail`.

**The page says what it now does (2026-11-29).** `calendar_report_page_test.dart` is 160 cases: the three that pinned a goal's and a strip's reveal now pin the pushed page with the group left closed and the body unmoved; ten new ones pin every entry of §5.1 at the page — each tile on its measure, a Balance row, a Records row's list, an open group's and an open tag's Over time row, the sheet's Over time row activated twice in one frame (the sheet closes, one detail is pushed), back to the same offset — each asserting the subject and that the detail reads the report's own bloc (`report_robot.dart` gained `detailSubject`, `detailCount`, `detailReadsReportBloc`, `backFromDetail`). An insight's tap still reveals its group and pushes nothing.

The crash's pin was checked against the old code and found **vacuous at the suite's 360 × 780**: with `ModalRoute.of` put back in the page it still passed. A sweep of the sheet case over 360 and 412 wide by 600–1000 tall in 6 dp steps crashed at four sizes (360 and 412 × 822 and 828) with the read back and at none without it — the fix is real, the window is a matter of the page's geometry on the day. The pin was therefore moved from the symptom to the mechanism (§9.1, the review's fix pass).

**A2 — the Goal and When bodies (2026-11-29).** `lib/widgets/report_detail_goal_body.dart` (`ReportDetailGoalBody`: the Now row drawn by `ReportGoalRow` at `captionLinesAt`, the Goal and This year read rows, one lazily built row per `ReportGoal.periods` with `ReportGoalStateGlyph` and the chevron, or for a *max gap* goal the At most / Last time / Longest gap read rows, then the footer); `lib/widgets/report_detail_when_body.dart` (`ReportDetailWhenBody`: the heatmap card, seven weekday rows from the week start, one row per hour that holds time); `lib/widgets/report_detail_scroll.dart` — what the three bodies share, taken out of the Over time body: `ReportDetailScroll` (the scroll, its padding, a row's text width) and `ReportDetailCaptionLines` (the template-lines memo); `ReportLabels.goalProgress`, the goal's own "{value} of {target}" in its unit, made public; the goal, gap, weekday and hour ids; thirteen ARB keys. Suites: `report_detail_bodies_test` (14, hand-built reports for every goal kind, gap state and share), the page suite to 24 cases, the labels suite to 21.

Decided in the build, each reversible: the target's words are the category editor's own (`categoryGoalReadBack`); a period's state word maps as the card's does, so a closed *at most* period within its target reads "met"; the hour is written with the day period where the phone is on 12 hours and the locale has one ("6 PM"), else "18:00"; Last time writes the day without its year and "today" at none; **Longest gap writes the days alone** — the model keeps the gap's length, not its two days, so the spec's "{count} days · {span}" cannot be written; a periodic goal with no period in the span draws no section label; the Goal page's list is always the goal's category.

**The three reviews and their two fix passes (2026-11-29 → 30).** One `reviewer` on the cards' taps and the route fix, one on the detail pages, one `design-reviewer` re-rendering the built screens with real fonts — none found lost data, a crash or a must-not-change violation; the design review measured every pinned cell within ±1 dp, every target at 48 dp or more and the contrasts of the spec. What they found became D19–D25 and these changes:

- *The cues.* The Over time card's chevron in its top row (D19) — wired and unwired heights equal in every cell, pinned over en / de / ro at three scales with the long caption and with none; the When card's fallback a chevron line under the whole caption, never a narrowed caption, pinned with the fallback, right-to-left and bold text; `ReportTotalsCard.opensTile`, so a tile with nothing under its measure is inert (D20); the most-social-month record's list over the Social categories; the cue builders in `lib/widgets/report_detail_cues.dart` (`reportLabelEnd`, `reportDetailHint`, `reportChartCaptionLine`, `ReportLineChevron` — the chevron in a box that adds no height, shared by the tiles and the trend's top row); `ReportTimeDetail.ofCategory`, the one builder of a category's subject, used by the groups, the sheet and the Months strips.
- *The route.* `RouteSubscription` moves its subscription when its observer or its aware object changes and says in its doc what a `didPush` may not do; `test/widgets/route_subscription_test.dart` (8). **The crash's pin is now the mechanism**: on both pages, a sheet, a menu or a page pushed over the page rebuilds neither its Scaffold nor its body (counted through `debugOnRebuildDirtyWidget`) — each case seen to fail, (1, 1) against (0, 0), with a `ModalRoute.of` read put back. The ask-again rules are pinned through a bloc observer: with a detail on top, a resume asks once in all; a covered detail asks nothing; each pop asks once.
- *The pages.* A row opens exactly when its caption shows a figure (`ReportDetailLabels.showsFigure`, D20); parts listed by `hasData` (D21); `ReportDetailReadRow` — a label over a template-measured caption — for Total, Average, Goal, This year, Last time and Longest gap, one height each whatever the figures (D22), with `ReportDetailDigits` widening every template to the page's largest figure; the empty page as its caption (D23), its controls disabled in place; the Goal page's two rows on a running year and one on a finished one (`ReportGoalRow.showsYearTally`, D24); a max gap goal says its target once (the At most row and its two keys are gone); the effective measure falls back to the first measure that has data; a subject that no longer exists is titled with its section and never with "Other" or a raw id; the goal's own row measured once (`ReportDetailCaptionLines.measurementCount` pins it); `decimalPattern` on the counts of the new words and of `reportAheadCount` / `reportPlannedCount`; a spoken period that holds only what is ahead says "34 events ahead".

Known and left: the widget cases for D22 pass on the old three-digit templates too — at the widths tested a real caption and its template wrap alike — so the widening is pinned in the labels suite, not on the page; `ReportLabels.money` writes whole units, so the money template is whole units too. Not written: the list's allowlist during a refold, a `ReportFolding` with no previous report, a tag vanishing under its open page (the page opened on a missing tag is pinned).

**The gate (2026-11-30, from the lead).** `dart analyze lib test` clean; `untranslated.txt` empty; `dart format` clean on every changed file; the benchmark's ratio 1.48 against 1.75; the whole suite `+19884 ~17`, no red (`+19513 ~17` before the rework).

**The device pass (2026-11-30, `qa-runner`, `anta_qa_1` on `emulator-5556`).** `qa pass calendar`: **38 of 38 green** in 914 s, `qa errors` clean (run log, logcat, agent) — the three report flows among them. Its screenshots showed what no suite had: on the seed, where Strength's first event is four weeks old and the flow has just set a monthly goal, the Goal page listed January to September as "0 of 3 · missed" under the alarm glyph. **D26** came of it: `ReportDetailLabels.firstEventDayOf(report, categoryId)` — the earliest start among the report's events that resolve to the category, as the sampler resolves them — and the goal body lists only the periods that do not end before it (five cases in `report_detail_bodies_test`: the period holding the first event is listed and judged, an earlier event of the category bounds, another category's does not, a first event before the span lists everything, a year before the category existed draws no rows). Flow `37_report_goal` therefore taps no period row (a period's id is its first day, and no placeholder writes a zero-padded month): it opens the page's Show as list instead. A stress run asked through `qa set` did not apply — every flow reseeds, which clears the preferences — so flows `36` and `37` now set dark, German and text scale 2.0 themselves for one shot each, as `06_matrix` does.

After D26, from the lead: analyze clean; the whole suite **`+19889 ~17`, no red**. The three report flows re-run on the rebuilt app: **3 of 3 green**, `qa errors` clean; the Goal page on the seed now lists November alone ("7 of 3 · met"), and the two stress shots show the Over time page and the Goal page in dark, German and text scale 2.0 with nothing clipped — Total on its two reserved lines, each month row on the two its template reserves.

**Left for the owner's phone** (the design review's device-only list): TalkBack's reading order and the "Opens details" hint; real Android 2.0 scaling against the measured line counts; the ink's clip on a corner tile; scroll restoration on a 53-week list.

**What is uncommitted (2026-11-30):** 77 files — 40 under `lib/`, 22 under `test/`, three flows, this record, the spec, three other docs and seven skill files. Eighteen more files are modified and are **not** this rework: an implementer ran `dart format` over `lib` and `test` wholesale and it re-wrapped lines in files nobody had touched; they are left as they are for the owner to discard or to commit apart.

Flows: `33_report_year` — the Strength strip now opens the category's Over time page (January's row marks it built), then back; `36_report_details` (new) — This year, the Over time card to the page, a period row to the overview's list and back, By → Week, a Totals tile to its measure, an open group's Over time row to the category's page, its part to the event's page, and back out. The seed folds no goal (it has no category profile), so the Goal page's flow sets one first (`37_report_goal`); the seed holds nine or ten timed kept days against the When card's threshold of ten, so the When page has no device flow and stands on its widget suite.

## 10. Definition of done

1. From "This year", Over time opens twelve rows whose kept and missed are the chart's columns, and whose sum is the Events and Missed tiles.
2. Every entry of §5.1 opens the page §5.1 names, on the measure it names; with no callback wired the body is pixel-identical to today's (the guide's pins).
3. A row's tap lists exactly that period's days; back returns to the same offset.
4. A presence mark made in that list is in the detail's figures on return, with no row changing height.
5. Light and dark; en, de, ro; text scale 1.3 and 2.0; 360 × 780 and 412 × 915: no clipped label, no overflow, 48 dp targets.
6. Every new target is one semantics node with a button role and an id; every menu a popup of `FormMenuChoiceItem`s; the bar's title the page's level-1 heading.
7. No fold in a build: a rebuild of a detail asks the service nothing; a breakdown after its report scans nothing.
8. The seven invariants of §5.5 pinned in the builder's suite.
9. `calendar` passes on the device with the detail flow added, `qa errors` clean.
10. `untranslated.txt` empty; no literal number in a detail widget.

## 11. Deferred

- **Last year's marker per period** under Compare: Same period last year (`FormMeterRow.marker` is ready; it needs the compared span's breakdown — a second `breakdown()` call over the compared request).
- **Sharing a breakdown** as Markdown (`ReportMarkdown` would gain a table per measure).
- **An event's sheet from its own Over time page** (an "Open event" row; today the way to the sheet is the report's row or the list).
- **Cancelled as a measure** — a category whose primary is Cancelled opens on Events.
- **A goal's periods before the span** (the lookback holds them; the page lists the span's).
- **The same wholesale rebuild on a push, on seven other pages** — found while fixing the crash of §9.1, outside this rework: `CalendarPage`, `CalendarOverviewPage`, `CalendarSettingsPage`, `AllNotesPage`, `CounterManagementPage`, `GuideBookPage` and `OptimizedFolderContentPage` each read `ModalRoute.of(context)` in `didChangeDependencies` to subscribe to the route observer, so each rebuilds whole whenever a sheet, a menu or a page opens over it — wasted work on every push, and the trigger of Flutter 3.44's dropped semantics frame wherever the page is scrolled and holds off-screen nodes. Intended fix: wrap each in `RouteSubscription` (`lib/widgets/route_subscription.dart`) and delete its own `ModalRoute.of` read, one page per change with its suite, the two that carry the app (`OptimizedFolderContentPage`, `CalendarPage`) first.
- **The When card can still gain a line when its caption's last line is too full for the chevron** (D19; the Over time card cannot any more). Closing it means the page's shape rule comparing the When caption's line count, as it compares goals and insights, so the end slack arms when it changes.
- **Section labels are not headings, and are spoken in capitals** — found by the design review on every body, and true of every surface that uses `FormSectionLabel` (`lib/widgets/form_rows/labels_and_captions.dart`): the node's label is the uppercased text and it carries no `header` flag, against the UI language's own rule ("a header that draws uppercase text speaks its label as written", as the settings kit's header and `ContentSectionHeader` do). On a 53-row list heading navigation is the quick way to the parts. One change in the primitive (`Semantics(header: true, label: text)` over `ExcludeSemantics` of the drawn text), but app-wide: every form sheet's semantics tree moves, and any test that finds a label by its capitals. Its own change, with its own sweep.
- **The figures sit in the caption.** The design review's judgement: on a year of a daily routine the eye lands on the month names (15 / 500) while the numbers the page exists for are the 12 sp caption, and every meter is nearly full. Putting the first figure at the label's weight at the line's end would cost the template-measured caption rule; left for the owner's eye on the phone.
- **Category-coloured meters under 3 : 1 against their track** for some built-in categories (holiday 1.58 and gym 2.84 in light, competition 1.74 in dark) — as on the Categories headers since the report shipped; the caption carries every figure.
- **Three test cases** named in §9.1's "Not written".
