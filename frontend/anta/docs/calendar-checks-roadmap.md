# Calendar checks — design record (2026-12-06)

**Status: IN PROGRESS — S0 (data) `6f3191db`, its review answered in `f298c58f`; S1 (the engine) `52432d47`, its review answered in `7b06a456` and `98fbdae3` (the matcher, which gets a review of its own); S2a (the way in) `85ef2fdd` and `72ee2ed6`, its review answered in `54b1da39`; next on `main`: S2b, the words and the constants (§7's plan of 2026-12-07). The look is specified in `docs/calendar-checks-specs/` (`pages.md`, `sheets.md`). What each slice built is in §7.1.**

Asked for by the owner on 2026-12-06: "I would like to create a new mode based on analytics (but a bit separate). It is called Checks. It will essentially be a check that you configure for one or more categories for a set time. For example: I have a cardio event category and I want to check if I do cardio at least 5 times a week. Or if I go to the gym via presence 3 times a week. Or a combination. These checks should give you a report like analytics and you can see for which timeframes you respected, weekly monthly yearly like our calendars are integrated. […] Checks should be a separate option from reports and so on. […] we need […] checks to also see description like regex to check to see minutes like `minutes: 35`. […] It'd also be okay if we could configure notifications for it, to show you the check report for a configured time period."

Decisions A–D are the owner's answers of that day. Every other lettered decision was taken by the lead on the owner's delegation ("try to think and improve it as best as you can"); each names the option not taken, so it can be overturned in one line.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec (§4.1 the model, §4.2 storage, §4.3 periods and timeframes, §4.4 what a rule counts, §4.5 a number in the text, §4.6 the verdict, §4.7 architecture, §4.8 the Checks page, §4.9 a check's page, §4.10 the editor and its sheets, §4.11 notifications, §4.12 sync, §4.13 words, §4.14 limits) · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred

## 1. How to run this

A Fable 5.2 session leads (decisions stay open at the slice boundaries); one `implementer` and one `reviewer` (Opus 5.5) per slice; the `designer` writes the exact look of §4.8–§4.10 into `docs/calendar-checks-specs/` before the visual slices and the `design-reviewer` reads the built surfaces against it (owner's D: no mock approval in between); the `qa-runner` runs the device pass at the end. Skills: `calendar-events`, `anta-context`, `drift-migrations` (S0, S6), `ui-language` + `calendar-ui` (S2–S5), `l10n` (every slice with a string), `flutter-principles`, `verify`, `delegation`.

Read by section: §3 and §5 before any slice, then the slice's row in §7 and the parts of §4 it names. The gate after every slice is the `verify` skill's: `dart analyze lib test` clean, the whole suite green (seven chunks under the foreground cap on Windows), `flutter gen-l10n` with an empty `untranslated.txt` when an ARB changed, §5 re-read against the diff. A green gate is the slice's commit, on `main`, named paths, one plain line; the review reads that commit and its fixes are a commit of their own. Nothing is pushed.

**One step is the owner's.** S6 adds `calendar_checks` to the Firestore rules' table list. Before a build that contains S6 is installed on a phone that syncs, the rules are deployed (`firebase deploy --only firestore:rules`, the `--only` list quoted in PowerShell): a pull the rules deny pauses that phone's sync as "no access" (§4.12). Every commit before S6 is safe to install without it.

## 2. Why

The Report answers "what happened in this period". A goal answers "is this one category on pace", one number per category, set in the category editor. Neither can hold a commitment that spans categories or reads what was written down: "cardio at least 5 times a week", "the gym, present, 3 times a week", "both", "150 minutes of running a week, read from `minutes: 35` in the notes of each run". And neither answers the question a commitment raises afterwards — *which weeks did I keep it* — as its own subject, with a streak, a history and a notification when the week closes.

A check is that commitment: set once, judged for every day, week, month or year since it began, by the Report's own counting rules so that the two can never disagree about what happened.

## 3. Decisions

| # | Decision | Why, and the option not taken |
| --- | --- | --- |
| A | **Checks stand beside Goals.** Goals, the Report and its digests stay exactly as shipped. (Owner, 2026-12-06.) | A goal stays the one-number-per-category pace on the Report; a check is the standalone rule. Not taken: checks replacing goals (a migration of every stored goal and of the Report's Goals card); listing goals on the Checks page too (two models under one list). |
| B | **A number is read from the text by a label, with a custom pattern behind an Advanced switch.** (Owner.) | "minutes" reads `minutes: 35` in every common spelling with a live preview; a regular expression covers the rest. Not taken: label only; pattern only. |
| C | **Checks sync between devices, as the last slice.** (Owner.) | The table is born in its final shape; the wire, the rules and the rules test land in one commit the owner can time against the deploy. Not taken: this phone and backups only. |
| D | **Built straight from the designer's spec**; the owner judges on the phone. (Owner.) | Not taken: a mock approved first. |
| E | **A check is a named set of rules judged per calendar period** — day, week, month or year (`TargetPeriod`), weeks on the calendar's week start. | "Weekly monthly yearly like our calendars." Not taken: rolling windows ("any 7 days" — a verdict that moves every day and has no row to show); custom lengths (every 2 weeks). §9. |
| F | **One to four rules, joined by All or Any.** A rule is categories + what is counted + at least / at most + a target, with an optional text filter. | "Or a combination." Four rules fit a sheet and a notification. Not taken: nested groups (A and (B or C)); a period per rule. |
| G | **What a rule can count:** times, days, hours, minutes, missed sessions, ticked tasks, a number in the text. | The Report's measures plus the owner's text number. Not taken now: money (the ledger's currency and sign rules are a slice of their own), attendance in percent. §9. |
| H | **A check counts as the Report counts**: what happened up to today; a tracked occurrence counts once it is not missed; today's unmarked tracked occurrence is pending and not counted; a skipped day does not exist; a partner's events never count. Hours follow the Report's rule (the duration, else the confirmed counts-as) but are **not** gated by the category's "counts hours". | One truth for the Report and the checks. A check that asks for hours has asked: the category's Report setting does not veto it. Not taken: counting planned occurrences as done; the gate. |
| I | **A number is read from the description only** — the day's own text where the event has one per day — **every match in a text is added up, and every occurrence counts** (a shared text counts once per occurrence, not once per period). Six ways to use it: total, average, highest, lowest, times at least *n*, times at most *n*. Numbers have no sign. | The owner's example names the description. "5 sessions of at least 30 minutes" is the commonest fitness rule, hence the two "times" forms. Not taken: the title as a source (a title's "30 min" would double a logged value); the first match only; tasks' once-per-period rule. |
| J | **No value is not a pass.** An average, a highest or a lowest over a period with no value leaves its rule unsatisfied, whatever the comparison. A total and the two "times" forms are 0 there, a real value. | "Lowest weight at most 80" must not pass a week without a weigh-in. Not taken: no value passing an "at most"; such a period dropping out of the history. |
| K | **A custom pattern is checked before it runs**: at most 200 characters, no repeat inside a repeat, no alternative inside a repeat, no back-reference, at most three unbounded repeats; a text is scanned up to 2,000 characters. | Dart's engine backtracks; these forms are the ones that take minutes on a short text. The preview shows what is read, so a wrong pattern is seen at once. Not taken: any expression; an isolate with a time limit (§9). |
| L | **A verdict is given as early as it is certain.** In the running period a rule is *secured* when no later event can undo it and *lost* when none can save it; the check is kept or missed from that moment. Until then it is open — *on course* when what is planned reaches the target, *behind* by the goals' pace rule. | "Done for the week" on Thursday is the point of the screen. Not taken: every verdict waiting for the period's last day. |
| M | **A check judges from the first event of its categories** — so it has a history the moment it is saved — or from this period, or from a date (a row in the editor). At most five years back. | "See for which timeframes you respected", at once. Not taken: always from the day it was made. |
| N | **A period can be left out** ("Don't count this week"): it is neither kept nor missed and a streak passes over it. | Illness and holidays; an honest streak. Not taken: no way out; pausing the check as the way out (it would also silence the periods after). |
| O | **A streak is the run of kept periods back from now**: the running period adds one once it is secured, breaks it once it is lost, and is passed over while open; left-out periods are passed over. | Not taken: an open period breaking the streak every Monday. |
| P | **The page shows a week, a month or a year.** A period belongs to the timeframe that holds its middle day (a week's fourth day, as ISO numbers weeks); a check whose period is longer than the timeframe shows the period holding the timeframe's last day, or today's while the timeframe is the running one. No timeframe after the running one. | Every week sits in exactly one month and one year. Not taken: weeks cut at the month's edge; future timeframes (nothing to judge). |
| Q | **Checks is the calendar's fourth view** — the title menu (Calendar · Overview · Report · Checks), the drawer, launch restore. The page remembers its scale (week, month, year) and opens on the running period. | "A separate option from reports." Not taken: a card on the Report (A); a tab inside it; remembering a stepped period. |
| R | **The list is grouped by period** — Every day · Every week · Every month · Every year, then Paused — in the order the checks were made. | Rows of one group share one shape, so nothing jumps between rows. Not taken: one flat list reordered by hand (§9). |
| S | **A check has its own page**: the running period rule by rule, the streak and the share kept, a year of periods at a time, newest first; a period opens the events that counted. | The Report's detail-page idiom. Not taken: an endless history; a sheet. |
| T | **A check is edited in a form sheet with sub-sheets** (a rule, the number, notifications); the name is optional and reads from the rules when empty. | The app's form language. Not taken: a full page; a wizard. |
| U | **A check can notify twice per period**: the *result* (on the last day or the day after, at a time) and a *reminder* (so many days before the end, only while something is still to do). Words are written when the notification is armed, as the digests' are; a tap opens the check. At most ten checks notify. Off until switched on. | The owner's request; alerts are opt-in everywhere. Not taken: a channel of its own, one merged notification for several checks, rows in the Alerts hub (§9). |
| V | **One table, `calendar_checks` (v59)**: the digests' shape plus a `notifies` flag; rules, period, start, left-out periods and notices in one JSON payload a newer build can extend. A payload this build cannot read shows as "made by a newer version", judged and written by nothing. | The saved-list tables' shape, proven under sync. Not taken: a rules table and a left-out table (three tables to merge for one small record); a settings blob (no per-check merge). |
| W | **Until S6 the table is stamped and not queued.** It is created with its CRDT columns and `owner_id`; the DAO takes `newStamp()` and queues nothing; two guard tests carry a commented exemption that S6 removes. S6 registers the table, binds it, queues every row written meanwhile (v60) and adds it to the rules. `syncSchemaVersion` stays 48. | Honours C: nothing before S6 touches the wire. Not taken: a table without stamps altered later (a shape change in the riskiest slice); queueing with no binding (the pusher ends the run on such an entry); a held-table switch in the engine; a wire bump (it pauses older builds). |
| X | **The words**: Checks / Checks / Verificări; Kept / Eingehalten / Respectat; Missed, the goals' word, reused. | "Respected" is the owner's word. Not taken: Met (the goals' "Atins / Erreicht" reads as reaching a number, not keeping a rule); Passed / Failed. |
| Y | **Limits**: 50 checks, 4 rules, 10 notifying, the lengths of §4.14. | A list that stays a list; a notification budget. Not taken: unbounded. |
| Z | **A rule whose categories are all gone stops the check**: it reads "needs a category" and is judged, counted and notified nowhere until edited. | A deleted category moves its events elsewhere; an "at most" rule would pass forever on nothing. Not taken: judging on what is left. |
| AA | **A paused check** is listed last, dimmed, and notifies nothing; its history is unchanged when it resumes. | Not taken: pausing as leaving periods out (N is the tool for that). |
| AB | **The summary is the band's count line and the scale is the nav title's menu** (the designer's pages A and B, 2026-12-06; `docs/calendar-checks-specs/pages.md` §2.2). Supersedes §4.8 items 2 and 3 as first written. | Measured: the band is 52 dp against 108 with a chip row, and a German 2.0 screen kept one and a half rows under the chips. Not taken: the chip row; a summary read row. |
| AC | **A check made by a newer version opens its page, where Delete is the one live action** (the designer's pages F). Supersedes §4.8 item 4's "or nothing". | A row that opens nothing could never be deleted. |
| AD | **The designer's other defaults stand** (pages C–E and G–N: fixed slot counts, a mark told by its height, the missed meter in `onSurfaceVariant`, the state word on the Now label, streak and best in one row, the sheet's action first, "no number found" rows, level-2 section headings, no colour per check, paused dimmed by parts). **On look, the spec file wins over §4.8–§4.9; on what is counted and what a control does, this record wins.** | Each is argued, with the option not taken, in the spec's §9. |
| AE | **The editor and its sheets look as `docs/calendar-checks-specs/sheets.md` says** (the designer's sheets A–L, N–R and T–Z, 2026-12-06). Three of them amend §4.10 as first written: a new check opens with **no rule**, Save held until it has one (A); **Delete is in the editor too** while editing (C); the **pattern is drawn in the label's face**, not monospace (K). `FormStepperRow` gains `decimals` and `enabled`, `FormTitleRow` gains `hintMaxLines` (T). AD's rule holds here too: on look the spec file wins over §4.10. | Each is argued, with the option not taken, in the spec's §10. C: a row that needs a category opens the editor, so the page's ⋮ alone would leave such a check undeletable from the list. K: no monospace face ships, and Android's generic one has another line box. |
| AF | **Switching "Custom pattern" on seeds the pattern with the label, escaped, then `[\s:=-]*(\d+(?:[.,]\d+)?)`** (amends the designer's sheets M). | The designer's seed (`\s*[:=]?\s*(\d+…)`) has four unbounded repeats: K's guard would refuse what the app had just written. This one has three and reads `minutes: 35`, `minutes=35`, `minutes - 35` and `minutes 35`. Not taken: an empty pattern field. |
| AG | **"Counts from" names a new check's own start by its period** — Today · This week · This month · This year — **and a stored check's by "When it was made"** (amends the designer's sheets S; `CheckStart.created` either way). | While a check is being made it is not made yet, and its start is this week; a week later "This week" would be wrong, which was the designer's point. Not taken: one phrase for both ("This period", this record's first words; "When it was made", the designer's). |
| AH | **The reminder's "days before the end" stops at the period's shortest length minus one, 30 at most**: 0 for a day, 6 for a week, 27 for a month, 30 for a year (the designer's sheets P) — in the model too: `CheckNotice.maxReminderOffset` answers 27 for a month from S5 on. | One limit, not a sheet's and a model's, and a reminder can never fall before its period began. Not taken: 30 for a month, fitted to a shorter month by the planner (§7.1's first S0 note). |
| AI | **A custom pattern runs on the app's own matcher, which cannot backtrack, under a fixed budget of steps per text** (`lib/utils/calendar_check_pattern.dart`; the lead, 2026-12-07, after S1's review). It reads JavaScript's spelling — literals, classes, groups, alternatives, greedy and lazy repeats, line anchors, word boundaries — and refuses lookarounds and back-references as not readable; a text that runs out of budget has no value. **Supersedes K** and §4.5's "Pattern mode" and "The guard": `tooSlow` now means only a pattern too large to compile, and the forms K forbade (a repeat inside a repeat) simply work. Label mode stays on Dart's `RegExp`: it is the app's own expression. | The review got ten catastrophic forms past K's guard (`(\w+\s?){12}x`: 15 s on 300 characters of prose; an exact count on a group; `[^]` hiding what follows) and showed that K's own limit of three repeats costs n⁴ at the scan cap. Dart's engine backtracks and cannot be interrupted, and from S6 a stored pattern reaches every device, where it would freeze the page that could delete it. A count of steps is the same on every device, so a verdict is too. Not taken: a stricter guard in front of `RegExp` (each hole closed leaves the next); an isolate with a time limit (a verdict would depend on the device's speed, and every read would become asynchronous). |
| AJ | **The hints, amended** (§4.6's last sentences): today's pending occurrence counts as *planned*; **on course** looks only at the open "at least" rules (`all`: there is one, and each reaches its target with what is planned; `any`: one does), so an open "at most" rule no longer vetoes; **behind** looks only at the rules still open (`all`: one is behind; `any`: all are); a pace is judged only once *more than* half the period has elapsed — the goals' insight rule, to the day — and never in a period of one day. | The review: with an "at most" rule in an All check "on course" could never show; one lost rule silenced "behind" in an Any check for good; the halfway day differed from the goals'; and a daily check read "Behind" from midnight until done. Not taken: the hints as first written. |
| AK | **In the running period a rule with no value yet is open** — an average, a highest or a lowest before anything is logged — whatever its comparison. J holds at the close. | "Highest weight at most 80" read *lost* on a Monday morning and broke the streak, though a 75 that week keeps it. Not taken: J applied to a period that is still running. |
| AL | **A custom pattern ignores accents the way a label does** (the lead, 2026-12-07, with AI's build): the reader hands the program the text through `removeDiacritics`, and the pattern's literals and single class members fold the same way when it compiles; `\w`, `\b`, `\d`, `\s` and `.` keep their meaning on the folded text; case stays the matcher's own. Amends §4.5's "over the raw text". | Label mode reads the folded text, so the label `Durată` finds `durata: 35` — and its seed (AF) stopped finding it the moment "Custom pattern" was switched on. On a phone Romanian and German are typed with and without accents, and every search in the app folds them. Not taken: the raw text; `normalizeForSearch` on the text (lowercasing is the matcher's own, and it changes lengths). |
| AM | **Each surface's bloc writes through `CalendarCheckService`, and the facade tells the others**: `CalendarChecks.changes`, a listenable every checks bloc follows. Amends §4.7's "`CalendarChecksBloc` … is the only writer the surfaces use". | A check's page opens with no Checks page beneath it — a notification's tap, the launch restore — so no single bloc is always there to write; the service already serialises the writes. Not taken: the list's bloc as the one writer, built by the navigator for a page that has none. |
| AN | **For `days`, a planned occurrence on a day that already counted plans no further day** (settled in the engine's fix pass). | "Value plus planned" is what "on course" reads, and two sessions on one day are one day. Not taken: every planned occurrence as a planned day. |
| AO | **The guide gets a text topic for Checks in S7, and the app guide's sentence about the drawer names the row then.** Amends §9's deferred "guide topic"; the "Try it" stage and "turn this goal into a check" stay deferred. | The app explains itself page by page; S2a's review found the drawer's sentence listing the calendar rows without the new one, and its "the guide explains them all" would be untrue of a row the guide never names. Not taken: leaving the guide as it is until a later rework. |
| AP | **What a row wears as its state** (the lead, 2026-12-07, from the designer's renders `forms_light_1.0` and `checks_fold_light_1.0`, which the pages spec's §2.4 draws but does not put in words). A check that is not judged says why — needs a category, a pattern that cannot be read (`CheckBlock.pattern`: the editor's rule-row glyph and words, and the row opens the editor as a needs-a-category row does), made by a newer version — and that wins over paused. A paused check wears the pause glyph. A row that shows one period wears that period's state. A row that shows several wears the running period's state while its timeframe holds today, and nothing in a past timeframe. A timeframe before the check began wears nothing. `CheckRowState` and its derivation are one pure function (`lib/utils/calendar_check_row_state.dart`) that the glyph, the words and the spoken label all read. | One derivation keeps the three from drifting apart. Not taken: the band's tally as the glyph — a week with one missed day would wear "missed" all week while today is still open, and the render shows the open ring; a glyph on a past row of several periods — the tally again, beside marks that already show each one. |
| AQ | **The words arrive with the slice that draws them** (the lead, 2026-12-07; it narrows "every ARB key the two spec files name" in §7's plan). S2b adds every key the specs name by key and every phrase the Checks page shows; the captions of a check's page and of the period sheet (pages §3–§4) arrive with S4, the notification's text with S5a — each added to `CheckLabels` with the function that uses it. | A phrase written without the function that composes it gets the wrong ICU shape, and its German and Romanian are judged without the sentence around them. Not taken: every phrase of both specs in one slice. |
| AR | **"Behind" is read only for measures that add up** (the lead, 2026-12-07, after the review of the engine's fixes): times, days, hours, minutes, ticked tasks, a text number's total and its two "times" uses. A highest is one occurrence's value and does not build up day by day; "at least n missed" is no target anyone works toward; an average and a lowest were never paced. At exactly the pace a rule is not behind — the 1e-9 tolerance every other comparison has. Under Any a check is behind only when every rule still open is such a rule and lags: an open "at most", average or lowest rule can still keep the period, so nothing is said. Amends AJ. | A "highest at least 80" read behind on Friday with nothing logged and stopped being behind at 60; an hours target of 2.45 read behind on Thursday at exactly 4/7 of it. Not taken: the linear pace for every growing "at least" rule. |
| AS | **The running period is listed in the timeframe that holds today, and only there; once it closes it belongs to the timeframe of its middle day** (the lead, 2026-12-07, after the same review; amends P and §4.3). Slots are the listed periods in order, left-aligned, so a month of weeks still needs five and a year of weeks 53. A month's share counts a closed period in the month of its middle day and the running one in the month that holds today. A check's history lists its years up to the year that holds today, the running period in that one. | A week from 29 December to 4 January has its middle day in January: on 30 December the month and the year holding today showed four closed weeks and no running one, the next month could not be reached, the band counted the check kept while a week was open, and the streak began at the week before. The same three days fall at most month edges. Not taken: the middle day alone; a week listed in every month it overlaps (counted twice); six calendar-row slots with blank first rows. |

## 4. The spec

### 4.1 The model

`lib/models/calendar_check.dart`. Every enum is stored by name; names are frozen and values are only ever appended.

```
CalendarCheck   id, name ('' = read from the rules), period: TargetPeriod, match: CheckMatch,
                rules: List<CheckRule> (1..4), start: CheckStart, startDay: DateTime? (start == date),
                excused: Set<DateTime> (date-only UTC days), result: CheckNotice, reminder: CheckNotice,
                enabled (false = paused), sortOrder, createdAt, isReadable
CheckRule       categoryIds: Set<String> (empty = every category of mine), measure: CheckMeasure,
                comparison: CheckComparison, target: num, contains: String ('' = no filter),
                number: CheckNumber? (measure == number)
CheckNumber     mode: CheckNumberMode, key: String (the label or the pattern),
                use: CheckNumberUse, threshold: num (the two "times" uses)
CheckNotice     on: bool, offset: int, minute: int (0..1439, local)
CheckMatch      all | any
CheckMeasure    times | days | hours | minutes | missed | tasks | number
CheckComparison atLeast | atMost
CheckNumberMode label | pattern
CheckNumberUse  total | average | highest | lowest | timesAtLeast | timesAtMost
CheckStart      firstEvent | created | date
```

`result.offset` is 0 (the period's last day) or 1 (the day after); `reminder.offset` is the number of days before the period's last day (0 = that day; at most the period's length less one, 30 for a year). Targets: whole numbers for times, days, minutes, missed and tasks; up to two decimals for hours and a text number; 0..999,999; "at least 0" is refused (always true). A `days` target above the period's longest length is refused at Save.

Models are `Equatable` with `copyWith`; a rule sentence, a derived name and every other word come from `CheckLabels` (§4.13), never from the model.

### 4.2 Storage

`calendar_checks`, created by **v59** (`CREATE TABLE IF NOT EXISTS`, frozen SQL) and by `onCreate`: `id` TEXT PK · `name` TEXT '' · `payload` TEXT · `enabled` INTEGER 1 · `notifies` INTEGER 0 · `sort_order` INTEGER 0 · `created_at` · `updated_at` · `hlc_timestamp` TEXT · `device_id` TEXT · `version` INTEGER 1 · `is_deleted` INTEGER 0 · `deleted_at` · `owner_id` TEXT NULL — `event_digests` column for column plus `notifies`. No index (fifty rows).

`notifies` is 1 exactly when the stored check has `result.on || reminder.on`; the DAO derives it from the companion's payload-side fields on every write, so the scheduler's launch fast path can ask one `EXISTS` (`is_deleted = 0 AND enabled = 1 AND notifies = 1`).

The payload (`CalendarCheck.encodePayload`), version 1:

```json
{"v":1,"period":"week","match":"all","start":"firstEvent","startDay":null,
 "rules":[{"cats":["cardio"],"measure":"times","cmp":"atLeast","target":5,"contains":"",
           "num":{"mode":"label","key":"minutes","use":"total","threshold":0}}],
 "excused":["2026-11-23"],
 "result":{"on":true,"offset":0,"minute":1200},
 "reminder":{"on":false,"offset":2,"minute":1080}}
```

`fromRow` never throws. A payload that does not parse, a `v` above 1, an unknown enum name, no rule or more than four decode as `isReadable = false`, `enabled = false`: the row is listed as "made by a newer version", is never judged or armed, and **is never written back** — pause, rename and edit are refused for it; delete is allowed. A field this build adds later bumps `v` when an older build would drop it on a save. `setEnabled` writes the column alone (the digests' rule).

`CalendarCheckDao` is `EventDigestDao` member for member (`getAll`, `hasNotifying`, `upsertCheck`, `setEnabled`, `softDeleteById`, `nextSortOrder`, `importAll`, `deleteAll`), stamping with `db.newStamp()` and queueing nothing until S6 (W). An unchanged save writes nothing (`changesNothing`).

`CalendarCheckService` is `EventDigestService`'s twin: lazy `getInstance()` that publishes only a whole instance, `DatabaseLifecycle` reset that also clears the facade, serialized writes, `create` refusing past 50, `importData` / `exportData` on the `calendarChecks` backup key (absent → untouched; ids, timestamps and order preserved on import), facade `CalendarChecks` (`all`, `byId`, `revision`, `anyNotifying`) in `lib/constants/calendar_checks.dart`. `BackupService.importFromJson` reads the key beside `eventDigests`; the QA fixture seeds checks through it.

### 4.3 Periods and timeframes

`lib/utils/calendar_check_periods.dart`, pure, over date-only UTC days built with calendar constructors (never a midnight `add`): `startOf(day)`, `endOf(start)`, `next`, `previous`, `lengthOf`, `middleOf`, `periodsBetween(first, last)`, for a `TargetPeriod` and a week-start weekday. The builder's private period helpers stay where they are (§9).

**Where a check starts.** `firstEvent`: the period holding the earliest start day among my events in any rule's categories (every category when a rule names none), filters ignored; no such event → the period holding `createdAt`. `created`: the period holding `createdAt`'s local day. `date`: the period holding `startDay`. In every case not before the period holding today − `CheckMetrics.historyYears` (5). The first period is judged whole. Periods before it do not exist for the check.

**Left out.** A period is left out when it holds one of `excused`; the day stored is the period's start, and holding — not equality — is the test, so a changed week start strands nothing.

**Timeframes** (P). The page's scale is week, month or year; a timeframe is the calendar's own week, month or year. For a check whose period is shorter than the scale, the timeframe lists the periods whose middle day (`start + (length − 1) ~/ 2`) it holds; equal scale, the one period; longer, the one period holding `min(timeframe end, today)` while the timeframe holds today, else the one holding its end. The next-timeframe control is disabled on the running timeframe; the previous one stops at `historyYears`.

*(Amended by AS: the running period is listed in the timeframe that holds today, and only there — the longer-period rule above, made general; a closed period keeps the middle-day rule.)*

### 4.4 What a rule counts

The samples are the Report's: one new public entry on `CalendarReportService` returns, for a span and today, the scoped events and their samples from the same private `_Scoped.of` and `_samples` the report folds — no lookback, money or compare work — and `CalendarReportBuilder` gains a public `minutesOf(event, profile)` over its private rule. Nothing else in either file changes.

A rule takes the samples of the events whose **stored** category id is in `categoryIds` (all of mine when empty) and, with `contains`, whose title or text of that day holds it (both folded by `normalizeForSearch`). A sample on a day after today is *planned*; a pending sample is dropped; the rest are *counted*, each either missed (`sample.missed` on a tracked event) or happened.

*(Amended by AJ: today's pending sample is not dropped — it is planned, and never part of the value. The filter reads the whole text of the day: the 2,000-character cut is §4.5's, for the number alone.)*

| Measure | Value over a period, from the counted samples up to today | Planned |
| --- | --- | --- |
| times | the happened ones | the planned samples |
| days | the distinct days with a happened one | the distinct planned days |
| hours, minutes | Σ `minutesOf` over the happened ones (hours = minutes / 60) | Σ over the planned |
| missed | the missed ones | — |
| tasks | ticked boxes, by the Report's rule: an event with a text per day counts each counted day's text, any other counts its description once per period (`foldTotals`' `sharedCounted`); missed days' texts included, as the Report's tile | — |
| number | §4.5, over the happened ones | total and the two "times" uses: the same over the planned; else — |

`times` over a period equals the Report's Events tile, `missed` its Missed, `tasks` its ticked tasks, and `minutes` its Hours where the categories count hours, for the same span and categories: S1 pins each against `foldTotals`.

### 4.5 A number in the text

`lib/utils/calendar_check_numbers.dart`, pure. The text of an occurrence is the builder's `_textFor`: the day's own text where the event has one per day (a present row wins, `''` included), else the description. Only the first `CheckMetrics.scanMaxChars` (2,000) are read.

**A number**: digits with an optional decimal part. A `.` or `,` followed by exactly three digits groups thousands (`10,000` and `10.000` are ten thousand, `1.234,5` is 1234.5); otherwise the last `.` or `,` is the decimal mark (`35,5` and `35.5`). No sign.

**Label mode.** With the label folded (`normalizeForSearch`) and escaped, in the folded text: the label, not preceded by a letter or digit, then `:` `=` `-` `–` or white space, then a number (`minutes: 35`, `minutes 35`, `minutes=35`, `minutes - 35`); or a number, optional white space, the label, not followed by a letter or digit (`35 minutes`, `35min`). One left-to-right scan over both forms, so `minutes: 35 minutes` is one match.

*(The next paragraph's engine and the guard's rules below are superseded by decision AI: the pattern runs on the app's own non-backtracking matcher under a step budget; what a match's value is stands, read as "the first capture group that took part". By AL the pattern reads the text with its accents folded, not the raw text. §7.1 holds the grammar and the three numbers as built.)*

**Pattern mode.** `RegExp(key, caseSensitive: false, multiLine: true, unicode: true)` over the raw text; a match's value is the first number inside its first capture group when the pattern has one and it took part, else inside the whole match; a match with no number is no match.

**The occurrence's value** is the sum of its text's matches; an occurrence with no match has no value. **The rule's value**: `total` Σ values (0 with none); `average`, `highest`, `lowest` over the occurrences that have a value (none → no value, J); `timesAtLeast` / `timesAtMost` the number of occurrences whose value is ≥ / ≤ `threshold` (0 with none).

**The guard** (K), `CheckPattern.problemOf(pattern)` → `empty | tooLong | invalid | tooSlow | null`: longer than `patternMaxLength` (200); does not compile; or, from one scan that skips escapes and character classes — a group that holds a repeat or a `|` and is itself repeated (`*`, `+`, `{n,}`, `{n,m}` with m > 1), a back-reference, more than `patternMaxRepeats` (3) unbounded repeats. A check whose stored pattern has a problem is unreadable in the sense of §4.2 for judging (its rule reads "pattern cannot be read") but stays editable. Values are memoised per (mode, key, text) in an `LruCache` (`numberCacheSize` 512).

**The preview** — "Found in your events": the newest `previewRows` occurrences, today back to `AnalyticsMetrics.lookbackDays`, of the rule's categories and filter whose text gives a value: the day, the title, the value. Recomputed 250 ms after the last keystroke; its area keeps one height in every state (rows, "Nothing found yet", the pattern's problem).

### 4.6 The verdict

`lib/utils/calendar_check_evaluator.dart`, pure; results in `lib/models/calendar_check_report.dart`.

**A rule is satisfied** when its value is ≥ target (`atLeast`) or ≤ target (`atMost`), compared with a 1e-9 tolerance; no value is unsatisfied (J).

**A closed period** (its end before today) is `kept` when every rule is satisfied (`all`) or any is (`any`), else `missed`. A left-out period is `excused` whatever its rules say. A period after today is `future`.

**The running period** (holds today) is `open`, with each rule in one of three states by how its value can still move:

| The value can only grow — times, days, hours, minutes, missed, tasks, total, highest, both "times" uses | `atLeast`: satisfied → **secured**. `atMost`: unsatisfied → **lost**. `days` + `atLeast`: value + the days left (today included while it has no counted day) < target → **lost**. |
| --- | --- |
| The value can only shrink — lowest | `atMost`: satisfied → **secured**. `atLeast`: has a value and unsatisfied → **lost**. |
| Either way — average | open until the period closes. |

*(The hints at the end of the next paragraph are amended by decision AJ, and the table above by AK: no value yet in the running period is open.)*

`all`: a lost rule → the period is **lost** (shown and counted as missed from now); every rule secured → **secured** (kept from now). `any`: a secured rule → secured; every rule lost → lost. Otherwise open, with two hints: **on course** when, for every unsecured rule (`all`; some, for `any`), the rule is `atLeast`, has a planned figure, and value + planned ≥ target; **behind** when a period at least `AnalyticsMetrics.goalBehindMinElapsed` elapsed has an unsecured growing `atLeast` rule with value < target × elapsed days / days (`all`: any such rule; `any`: every unsecured rule). On course wins over behind.

**Needs a category** (Z): a rule none of whose category ids is a known category of mine. The check then has no periods, no streak and no notice.

**The history** of a check: its periods from its start to today. **Streak** (O): walking back from the running period — secured adds one, lost ends it at 0, open and excused are passed over, kept adds one, missed ends it. **Best streak**: the longest such run in the history. **Share kept**: kept ÷ (kept + missed) over closed periods and a decided running one.

**Evidence** for one period, per rule: the counted and planned samples with the day, the event, what each added (a count of 1, its minutes, its text's value, its ticked boxes) and whether it was missed.

### 4.7 Architecture

```
CalendarChecksPage · CalendarCheckDetailPage · the sheets (drafts in, drafts out)
  → CalendarChecksBloc · CalendarCheckDetailBloc            lib/bloc/calendar_checks/
      → CalendarCheckService → CalendarCheckDao → Drift      (what is stored)
      → CalendarCheckReportService                           (what it means; a plain class, one per bloc and one per scheduler pass, never a singleton)
          → CalendarReportService's sampler · CalendarCheckEvaluator · CalendarCheckPeriods · CalendarCheckNumbers
```

Every new file's name starts `calendar_check` (the calendar rule's path globs then load for most of them; S7 adds `lib/**/calendar_check*.dart` and `lib/bloc/calendar_checks/**`).

`CalendarCheckReportService` answers `summaries(checks, timeframe)`, `history(check, {from})`, `evidence(check, period)` and `preview(rule)` from an input of the calendar's events, the three calendar revisions, `CategoryProfiles.revision`, today and the week start — the `ReportRequest` facts. It keeps one generation key over those and `CalendarChecks.revision`; a moved key drops everything. Inside a generation it memoises the samples per span and the periods per (check, chunk), a chunk being one calendar year of periods; a streak reads chunks back only until a missed period ends it, a best streak reads them all, a chunk per frame (the bloc yields between chunks under a generation token and publishes "best" when whole).

`CalendarChecksBloc` is `CalendarReportBloc`'s shape: it is given the page's `CalendarBloc`, listens for `CalendarPageLoaded`, follows today on resume, and is the only writer the surfaces use — save, delete, pause, duplicate, leave a period out — each through `CalendarCheckService` and, from S5, followed by `AlertScheduler.reconcileAllQuietly` when a notice can have moved. States are sealed and `Equatable`; a save that is refused (the 50 cap, an unreadable row) surfaces as a one-shot message, never as a thrown error.

*(Amended by AM: each surface's bloc writes through the service, and `CalendarChecks.changes` tells the others. The report service as built differs from the paragraph above in two points, both in §7.1: its calls take the day — `period(check, day, input)`, `history(check, input, years:)`, `evidence(check, day, input)`, `preview(rule, input, rows:)` — and it memoises by value in LRU maps, with no generation key.)*

### 4.8 The Checks page

`lib/pages/calendar_checks_page.dart`, route name and `NavDestinationKind.calendarChecks` appended; `CalendarViewPage.checks` appended, the menu's fourth radio row (id `calendar-checks-open`), the drawer's fourth calendar row, `AppNavigator.toCalendarChecks` / `switchToCalendarChecks`, `_isCalendarView` and the restore's `_pageFor`. The guide's stage keeps the menu it has.

Top to bottom, on `pageGround` (the Report's page idiom: `FormRowGroup` cards, no `Card`, no elevation):

1. **The bar** — `CalendarViewMenu` as the title, then **+** (add a check; disabled at 50 with the tooltip saying so) and the ⋮ (`CalendarOverflowMenu`'s shared rows).
2. **The band** — the scale (Week · Month · Year) and the period nav (`AgendaPeriodNav`: ◄ title ► and the today slot), fixed above the scroll. The scale is `SettingsKeys.checksScale`; the page opens on the running timeframe.
3. **The summary** — one read row for the timeframe: how many checks are kept, missed and open in it.
4. **A group per period** (R), each under a section label: one row per check — its name, a caption from templates (never the row's height), its state, and the timeframe's periods drawn as one mark each where the timeframe holds several (seven days, four or five weeks, twelve months; a year of days or weeks is drawn as its twelve months' shares). A row opens the check's page. A check that needs a category or was made by a newer version says so in its caption and opens the editor (or nothing, for the newer version's).
5. **Paused**, last, dimmed.
6. **Empty** — one line of what a check is and an "Add check" action.

The caption of a row whose timeframe holds the running period reads the live state — "3 of 5 · 2 more by Sunday", "Kept · done for the week", "On course · 2 planned", "Behind", "Missed" — with the streak after it when it is two or more; a past timeframe reads "Kept 3 of 4 weeks". With several rules the caption counts rules ("2 of 3 rules") and the page shows the rest.

### 4.9 A check's page

`lib/pages/calendar_check_detail_page.dart`, pushed by `AppNavigator.toCalendarCheck(id)` (what the Report's detail pages do for stamping and restore, it does). A check deleted while the page is open pops it.

1. **The bar** — back, the name as the title, **edit**, ⋮ (Pause / Resume · Duplicate · Delete, the delete confirmed).
2. **Now** — the running period: one `FormMeterRow` per rule (its sentence, value of target, the meter, its state glyph), then the check's state in words.
3. **So far** — three read rows: streak, best streak, share kept ("31 of 40 weeks"), and "Since {date}".
4. **A year of periods** — the period nav on years (a yearly check has no nav: its rows are the years), a strip of the year, then the periods newest first as rows: the period's label, the value caption, the state glyph; `labelColor: primary` on the running one; a daily check's rows sit under month labels. Rows are built lazily at one fixed extent per kind.
5. **A period opens the evidence sheet** (`CalendarCheckPeriodSheet`, a filler): per rule the value of target and the samples that counted — day, title, what each added, missed ones marked — and one action, "Don't count this week" / "Count this week again" (N). A sample row opens its event through `EventSheetsFlow.openDetail`.

### 4.10 The editor and its sheets

**`CalendarCheckEditorSheet`** — a form sheet (`FormSheetFrame`, `_leave()` with `confirmDiscard` when dirty, Save in the header, never autofocused on edit): the name (`FormTitleRow`, placeholder = the derived name, 60) · **Rules**: a row per rule (its sentence, two lines at most, opens the rule sheet), "+ Add rule" (disabled at four), "Kept when" All rules · Any rule (`FormMenuRow`, disabled with one rule) · **Period**: "Every" Day · Week · Month · Year, "Counts from" The first event · This period · A date (the date through `CalendarDatePickerSheet`) · **Notifications** (from S5): "Result" and "Reminder", each `label … value ›` into the notice sheet. Save is enabled when every rule is complete and no target is refused.

**`CalendarCheckRuleSheet`** — a sub-sheet returning a `CheckRule` or null, one height in every state: Categories (`CategoryPickerSheet.pickMulti`, "Every category" when none; a gone category stays listed, dimmed) · Count (the seven measures, `FormMenuRow`) · Number (`label · use`, opens the number sheet; disabled unless Count is the text number) · At least / At most · the target · Only containing (`FormEntryRow`, 60) · the rule read back in a `FormCaptionSlot` · Remove rule (editing, and not the last).

**`CalendarCheckNumberSheet`** — a sub-sheet returning a `CheckNumber` or null: Label (40) · Use (the six) · the threshold (disabled unless a "times" use) · Custom pattern (switch) · Pattern (200, monospace, disabled unless on) · the preview (§4.5). Done is disabled while the label is empty or the pattern has a problem.

**`CalendarCheckNoticeSheet`** (S5) — a sub-sheet returning both notices or null: Result (switch) · When (The last day · The day after) · Time (`TimePadSheet.pick`) · Reminder (switch; disabled with its caption when no rule is "at least") · Days before the end (`FormStepperRow`) · Time. After the editor's Save, `AlertPermissionCheck.afterSave`.

Every sheet joins `sheet_bottom_clearance_test.dart`; disabled is 38 %, never hidden; every picker drops focus first.

### 4.11 Notifications

A check's notice rides the digests' path end to end; nothing new is scheduled natively.

- **Plan.** `CalendarCheckNoticePlanner` (pure, `lib/utils/`) turns the readable, enabled, notifying checks — the first `CheckMetrics.maxNotifying` (10) by order — into `PlannedCheckNotice implements PlannedEntry`: per notice the next `noticeFiresAhead` (2) fire instants after now. Result: the period's last day + `offset` at `minute`; reminder: the last day − `offset` at `minute`; instants as `DateTime(y, m, d, 0, minute)` local. `alertId` `"<checkId>#result"` / `"<checkId>#reminder"`, `eventId` `''`, `day` the period's start, `kind` `AlertKind.digest`, `source` the appended `AlertRegistrationSource.check`; registry seed `"$db|$checkId|$periodStartIso|check-result"` / `…|check-reminder"`.
- **Words, at arm time.** A result is judged as of the day after its period (the report digests' D45 rule: the calendar as it stands, closed); a reminder as of its fire day, and it is planned only while the check is then open with an unsecured "at least" rule. Title: the check's name. Result: "Kept · 5 of 5 times · 4 in a row" / "Missed · 3 of 5 times", a line per rule when there are several. Reminder: "3 of 5 times · 2 more by Sunday". Built by `calendarCheckNotificationContent` from `CheckLabels`; the text is part of the arm signature, so a changed verdict re-arms.
- **Arm.** `AlertScheduler._reconcile` merges the plan beside the digests' and gains one `case PlannedCheckNotice` beside `PlannedDigest`, through `AlertGateway.scheduleDigest` on `alerts_digest`. `_nothingCanArm` asks `CalendarCheckDao.hasNotifying()`. The hub's upcoming and recent lists skip a `check`-sourced row.
- **Fresh words.** `AlertScheduler.reportDigestEnabled` is today the one rule for "a write that arms nothing still needs a pass". It becomes "…or a check notifies": a presence mark, a skip, a day's text, an event write, a profile change, a pulled row and a check's own save all ask for a pass while `CalendarChecks.anyNotifying`. Launch and resume passes do the rest.
- **Tap.** `AlertPayload` gains the page value `checksPage` and the optional `checkId`; the gateway maps such a payload to a new `OpenCheckIntent`; `_drainPendingNavigation` routes it (waiting while a ring is in progress) to `AppNavigator.toCalendarCheck(id)`, or to the Checks page when the check is gone.

### 4.12 Sync

Until S6 (W): the table is in no registry; `test/database/schema_parity_test.dart`'s synced-names set gains `calendar_checks` (it carries `owner_id`), and `sync_outbox_requeue_test.dart` ("the registry names exactly the tables with a row stamp") and `crdt_write_guard_test.dart` ("every stamp minted is queued") each carry one commented exemption naming this section.

S6, one commit: `SyncedTable('calendar_checks')` (20 tables); `CalendarChecksBinding` (the digests' binding, every column on the wire, `notifies` included) appended to `syncTableBindings` and to the order `sync_tables_test.dart` pins; the DAO takes `stampLocal` and gains `getByIdsIncludingDeleted` / `mergeRemoteCheck`; **v60**, a data step in frozen SQL that queues every existing row (`upsert`, or `tombstone` where `is_deleted = 1`) and joins the guard's `outboxSteps`; the apply hook reloads the service and asks for an alert pass; `'calendar_checks'` in `firestore.rules`' `syncedTable()` with its cases in `test/firestore/rules_test.dart`; both exemptions removed. A check is its owner's alone: never in `sharedTables`, never read by a partner. Conflicts are the row's last write.

### 4.13 Words

`lib/utils/calendar_check_labels.dart` — `CheckLabels` is the one place a check becomes words: the page, the check's page, the sheets' read-backs and the notification read it; nothing is retyped. Keys start `calendarCheck`; an existing key is reused wherever the wording is identical (`categoryGoalTypeAtLeast` / `AtMost`, `categoryGoalPeriod*`, `reportGoalMissed`, `reportGoalStreak`, `reportGoalMoreBy` / `MoreToday`, `reportGoalDone`, `reportHours`), never duplicated. en · de · ro for the names: Checks · Checks · Verificări; Kept · Eingehalten · Respectat; Missed (the goals' key); Open · Offen · În curs; On course · Auf Kurs · Pe drumul bun; Behind (the goals' state word); Not counted · Nicht gezählt · Necontorizat; Paused · Pausiert · În pauză.

A rule's sentence: "{categories} · at least 5 times", "… · at least 3 days", "… · at least 2.5 h", "… · at least 150 min", "… · at most 1 missed", "… · at least 10 tasks", "… · minutes, total · at least 150", "… · minutes at least 30 · at least 5 times", with "containing "legs"" appended under a filter and "Every category" for none; more than two categories read "Cardio, Running +2". A derived name is the first rule's sentence and the period ("Cardio · at least 5 times a week"), "+1 rule" after it for more. Romanian plurals carry `one`, `few`, `other`.

### 4.14 Limits

`lib/constants/calendar_check_metrics.dart` — `CheckMetrics`: `maxChecks` 50 · `maxRules` 4 · `maxNotifying` 10 · `noticeFiresAhead` 2 · `nameMaxLength` (`kSavedListNameMaxLength`) · `labelMaxLength` 40 · `patternMaxLength` 200 · `patternMaxRepeats` 3 · `containsMaxLength` 60 · `scanMaxChars` 2,000 · `numberCacheSize` 512 · `maxExcused` 400 (the oldest dropped) · `historyYears` 5 · `targetMax` 999,999 · `previewRows` and every geometry number the designer's spec names.

*(Since AI, `patternMaxRepeats` is gone: `patternMaxCount` 100 — the largest count a `{n,m}` may carry · `patternMaxProgram` 2,000 instructions · `patternStepBudget` 1,000,000 steps per text. Since the engine's fix pass the slot counts and the memo sizes are here too: `weekDaySlots`, `monthDaySlots`, `monthWeekSlots`, `yearWeekSlots`, `memoSamplings`, `memoYears`, `foldedTextCacheSize`.)*

## 5. Behaviour

**Must not change**

1. Goals, the Report and its digests (A): the category editor's rows, every Report card and detail page, the report digest's lines, `CalendarReportBuilder`'s and `CalendarReportService`'s numbers. The two additive seams of §4.4 are the only edits to those files.
2. The counting rules (H): a partner's rows reach no figure and no notice; pending is not counted; a skip is not presence; no wall clock on a read; date-only UTC days; periods from calendar constructors.
3. `DatabaseSchema.syncSchemaVersion` stays 48. No shipped migration step is edited or renumbered; no storage is reset; no generated file is edited by hand; the `gym_notes` directory keeps its name.
4. Alerts stay opt-in: a new check arms nothing. The registry seeds and arm signatures of event, category and digest entries do not move; nothing formats a date or a number in the background isolate; a new payload fact is an optional `AlertPayload` field whose absence is the old behaviour.
5. `NavDestinationKind`, `AlertRegistrationSource`, `CalendarViewPage` and every stored enum are appended to, never reordered or renamed; no semantics id is renamed.
6. The view menu's three existing rows, their ids and order; the guide's stages; the drawer's existing rows.
7. Every string in `app_en.arb`, `app_de.arb`, `app_ro.arb` together; settings through `SettingsService` + `SettingsKeys`; numbers from `CheckMetrics` / `FormMetrics` / `ReportMetrics`, never literals.
8. `qa pass calendar` and `qa pass alerts` stay green; a flow whose screen a slice changes is updated in that slice (`08_header.txt` in S2).
9. Before S6 no write of a check reaches `sync_outbox`, the bindings or the rules.

**Deliberately changes**

- The calendar's title menu and the drawer gain a fourth row; the launch restore knows a fourth calendar page.
- The schema goes to v59 (S0) and v60 (S6).
- From S5 the scheduler plans a third kind of entry, and "a write that arms nothing still needs a pass" also holds while a check notifies.
- From S6 the wire carries a twentieth table.

## 6. Facts from the tree

Re-grep before editing; lines are as of `ad889e1f`.

- **Schema and sync.** `lib/database/migrations/database_schema.dart:4` (`currentVersion = 58`), `:23` (`syncSchemaVersion = 48`); `database_migrations.dart` — the chain `:15`, the digests' step `_migrateV41ToV42` `:1809`, the newest `:2479`; registration `lib/database/database.dart:69` (tables `:85`, DAOs `:110`), `onCreate` `:512`; `lib/database/tables/event_digests_table.dart` and `lib/database/daos/event_digest_dao.dart` (the shapes to copy); `lib/database/crdt/crdt_write.dart` (`stampLocal` `:66`, `newStamp` `:85`); `lib/database/crdt/synced_tables.dart:82`; `lib/services/sync/sync_tables.dart:36`; `lib/services/sync/tables/event_digests_binding.dart`; `lib/services/sync/sync_pusher.dart:569` (an entry with no binding ends the run) and `sync_engine.dart:1941` (a denied pull → `SyncPause.noAccess`); `firestore.rules:386` (`syncedTable()`).
- **Guards.** `test/database/crdt_write_guard_test.dart:233` (every stamp queued; `outboxSteps` `:83`), `sync_outbox_requeue_test.dart:39` (registry = stamped tables, `hasLength(19)`), `schema_parity_test.dart:838` (the synced-names set), `upgrade_chain_test.dart`, `test/services/sync/sync_tables_test.dart`, `test/firestore/rules_test.dart`.
- **The digests' service side.** `lib/services/event_digest_service.dart` (`_createOnce` `:69`, `reset` `:118`, `exportData` `:252`, `importData` `:274`), facade `lib/constants/event_digests.dart:10`, model `lib/models/event_digest.dart`; backup `lib/services/backup_service.dart:187` (keys `:272–276`, absent → untouched `:586`).
- **Counting.** `lib/services/calendar_report_service.dart` — `ReportRequest` `:38`, `_samples` `:800`, `_Scoped.of` `:1090`; `lib/utils/calendar_report_builder.dart` — `foldTotals` `:47` (tasks' `sharedCounted` `:74`, `:99`), `_goalState` `:1127`, `_minutesOf` `:1580`, `_isMissed` `:2134`, `_textFor` `:2149`; `lib/models/calendar_report.dart` (`ReportSample` `:1642`); `lib/constants/category_kinds.dart:127` (`TargetPeriod`); `lib/constants/analytics_metrics.dart` (`lookbackDays` `:29`, `goalBehindMinElapsed` `:54`); `lib/constants/occurrence_descriptions.dart:59`; `lib/utils/task_count.dart:20`; `lib/services/folder_search_service.dart:63` (`normalizeForSearch`).
- **The Report's bloc and page** (the shape the Checks' follow). `lib/bloc/calendar_report/calendar_report_bloc.dart` (the calendar subscription `:71`, the request `:569`), `report_detail_bloc.dart`; `lib/pages/calendar_report_page.dart` (bloc creation `:94`, `RouteSubscription` `:628`, the bar `:685`); `lib/widgets/report_body.dart:60` (`ReportBand`), `agenda_period_nav.dart:39`, `report_analytics_cards.dart` (`ReportGoalStateGlyph` `:103`, `ReportGoalRow` `:219`), `report_detail_scroll.dart` (`ReportDetailReadRow` `:76`), `report_year_cards.dart:833` (`ReportYearStripPainter`), `form_rows/meter_and_stepper_rows.dart:19` (`FormMeterRow`), `category_goal_sheet.dart`; `lib/models/overview_period.dart:34`; `lib/constants/settings_keys.dart:303` (`reportPeriod`).
- **The view menu and navigation.** `lib/widgets/calendar_header_menus.dart` (`CalendarViewPage` `:14`, `_labelOf` `:76`, `_items` `:134`, `CalendarOverflowMenu` `:243`); mounts in `calendar_page.dart:1017`, `calendar_overview_page.dart:259`, `calendar_report_page.dart:688`, and the guide's (`calendar_guide_bar.dart:99`, `calendar_guide_try_screen.dart:238`, `calendar_guide_practice_page.dart:214`); `lib/services/app_navigator.dart` (`toCalendarReportDetail` `:873`, `toCalendarReport` `:956`, `switchToCalendarReport` `:1000`, `_isCalendarView` `:1011`, `switchCalendarView` `:1025`, `toDigestTarget` `:1173`, `_pageFor` `:1615`); `lib/models/nav_destination.dart:21`; `lib/widgets/app_drawer.dart:155`; tests `calendar_header_menus_test.dart`, `app_navigator_calendar_switch_test.dart`, `nav_destination_test.dart`; flow `tool/qa/flows/calendar/08_header.txt`.
- **Notifications.** `lib/services/alert_scheduler.dart` — `_nothingCanArm` `:594`, `reportDigestEnabled` `:615` (asked at `calendar_bloc.dart:1388` and `app_sync_apply_hooks.dart:406`), `digestEntries` `:1017`, `recentEntries` `:1121`, `_reconcile`'s services `:1386`, the plan merge `:1557`, the arm switch `:1593`, `_payloadForDigest` `:2566`, `_closedReport` `:2651`; `lib/utils/alert_planner.dart:17` (`PlannedEntry`), `digest_planner.dart` (`PlannedDigest` `:19`, the fire instant `:227`), `digest_notification_content.dart:69`; `lib/constants/alert_constants.dart` (`AlertKind` `:82`, `AlertRegistrationSource` `:100`); `lib/models/alert_payload.dart:77` (`reportPage` `:261`); `lib/services/alert_gateway.dart:259`, `android_alert_gateway.dart` (`scheduleDigest` `:2100`, the tap mapping `:1763`, the launch decode `:2568`); `lib/services/pending_navigation.dart:83`; `lib/main.dart:549`, `:596`; `lib/widgets/digest_editor_sheet.dart`; `lib/controllers/alert_permission_check.dart:30`; source-shape suites under `test/android/` and whatever `grep -rl readAsString test` names.
- **Nothing is retired**: no widget or constant is replaced by this rework.

## 7. Slices

Each ends on the gate and a commit; the review follows the commit.

| Slice | Builds | Tests it ships | Who |
| --- | --- | --- | --- |
| **S0 — data** (§4.1, §4.2, §4.12's "until S6") | the table, v59, the DAO, the model and its codec, `CheckMetrics`' data limits, the service and its facade, the backup key | the migration (fresh, from v58, re-run), upgrade chain and parity, the DAO (insert, unchanged save, version bumps, tombstone and resurrect, `hasNotifying`, nothing queued), the codec (round trip, every unreadable form, never written back), the service (cap, lifecycle reset, import and export), the backup key | implementer → reviewer |
| **S1 — the engine** (§4.3–§4.6, §4.7's report service) | the periods, the numbers and the pattern guard, the two report seams, the evaluator, the result models, `CalendarCheckReportService` | periods (every scale, week starts, year edges, DST days), numbers (every spelling, thousands, both modes, every guard), every measure against `foldTotals`, every row of §4.6's table, All and Any, hints, the start, left-out periods, streaks, timeframes, memo and chunks | implementer → reviewer |
| **S2 — the Checks page** (§4.8, §4.13) | the view menu's row, navigation, the drawer, restore, `CalendarChecksBloc`, the page, `CheckLabels`, the ARB keys, `checksScale`, ids; `08_header.txt` | bloc, page (states, three languages, text scale 2.0, 360 wide), menu, navigator, restore | designer (before) → implementer → reviewer + design-reviewer |
| **S3 — the editor** (§4.10 but the notices) | the three sheets, the preview, create / edit / delete / pause / duplicate through the bloc | each sheet's suite on the `ui-language` list, clearance, the bloc's writes | designer (before) → implementer → reviewer + design-reviewer |
| **S4 — a check's page** (§4.9) | the detail bloc and page, the strip, the evidence sheet, leaving a period out | bloc, page, sheet, the progressive best streak | implementer → reviewer + design-reviewer |
| **S5 — notifications** (§4.11) | the notice sheet and the editor's group, the planner, the content, the scheduler's case, the payload, the gateway's mapping, the intent, the widened pass rule | planner, content, scheduler (arm, re-arm on a changed verdict, a reminder dropped once secured, nothing armed for a paused or unreadable check), payload, the tap, `test/android` | implementer → reviewer |
| **S6 — sync** (§4.12) | the registry, the binding, v60, the merge, the hook, the rules | merge suite, outbox, requeue (20), v60, bindings' order, rules | implementer → reviewer |
| **S7 — the device pass and the docs** | the fixture's checks, `tool/qa/flows/calendar/` flows for the page, the editor and a check's page; the feature doc's addendum, the skill's rule lines, `subsystems.md`, `file-map.md`, `schema-lineage.md`, `semantics-ids.md`, the calendar rule's globs | `qa pass calendar`, then dark · de · 2.0; `qa pass alerts` | qa-runner · lead |

**S2 runs as two commits** (the lead, 2026-12-06 — one agent run each): **S2a, the way in** — the view menu's row, navigation, the drawer, restore, the page as a shell (its bar and the empty state) and `08_header.txt`; **S2b, the content** — `CalendarChecksBloc`, `checksScale`, `CheckLabels` and the ARB keys, the band, the groups, the rows and their marks. Until S3 the page's **+** and the empty state's "Add check" are drawn disabled, and until S4 a row opens nothing: each later slice wires its own way in.

**The plan as cut on 2026-12-07** (the lead; it supersedes the two-commit cut above, and each step is one agent run with its own gate and commit). **S2**: S2a the way in (built) · S2b the words and the constants — every ARB key the two spec files name in en, de and ro, every `SemanticsIds` entry of pages §7.1 and sheets §8, every named number of pages §6 and sheets §7 in `CheckMetrics`, and `CheckLabels` · S2c the bloc — `lib/bloc/calendar_checks/`, the facade's `changes` (AM), `SettingsKeys.checksScale` · S2d the face — the band, the groups, the row and its marks, the states; then its `reviewer` and `design-reviewer`. **S3**: S3a the primitives' new parameters (AE), the rule sheet and the number sheet · S3b the editor sheet, the bloc's writes and the page's ways in (+, the empty state's action, a row that needs a category). **S5**: S5a the pipeline — planner, content, the scheduler's case, the payload, the gateway's mapping, the intent, the tap · S5b the notice sheet, the editor's group and AH's ceiling for a month. **S7** also writes the guide's topic (AO) and runs `qa pass settings`, whose two drawer flows S2a's review updated. Builds run one after another on `main`; a review and its fix pass run in a worktree beside the next build and reach `main` as a patch, gated there.

### 7.1 As built

**S0 — data (`6f3191db`, 2026-12-06).** Gate: analyze clean, the suite `+20666 ~19` in seven chunks. As §4.1–§4.2 with these settled on the way:

- `notifies` is derived by `CalendarCheckService` into the companion on every write (not by the DAO, as §4.2 first said); an import keeps the incoming flag for a payload this build cannot read, so a newer build's flag survives a backup.
- Unreadable also covers a missing required field (`period`, `match`, `start`, `rules`; in a rule `cats`, `measure`, `cmp`, `target`; in `num` its `mode`, `key`, `use`), a `v` absent or below 1 and a `date` start without a day. Optional fields fall back: a missing notice is off, `contains` is `''`, a threshold 0, a bad `excused` day dropped. The reminder's offset clamps to 0 for a day, 6 for a week, 30 for a month or a year (`CheckNotice.maxReminderOffset`); the planner fits a shorter month.
- `create` and `save` refuse a draft that would not decode back (no rule, more than four, a number rule without its number), so no row is stored that nothing may write again. A refusal is `null` from `create` and `false` from `save` / `setEnabled`.
- `CalendarChecks.revision` moves only when the published list differs (`listEquals`), unlike `EventDigests`.
- `test/database/vocabulary_by_name_only_migration_test.dart` pinned the final `user_version` to v58 while upgrading to the current one; it now reads `DatabaseSchema.currentVersion`.
- For S6: a check written on a bound database keeps `owner_id` NULL (the bind's backfill walks `syncedTables`, which the table is not in yet) — NULL already reads as "mine" (`SyncDao.mineSql`), to be confirmed against a digest written after a bind; and `_seedFromRows` / `maxHlc` do not read the table until it is registered, which matters only for a database with no stored clock.

**S0's review and its fixes (`f298c58f`, 2026-12-07).** One `reviewer` read `6f3191db`; the nine fixes were built in a worktree while S1 was being built on `main`, carried over as a patch and gated there: analyze clean, the suite `+20770 ~19` in seven chunks. What changed, and what it supersedes above:

- **A restore that rolls back re-reads the checks** (`BackupService._rereadAfterRollback`). Before, the facade kept the archive's checks, and a save of one re-inserted a row the rollback had removed.
- **Every write stores the clock** (`persistClock()` inside the DAO's transaction). Elsewhere queueing is what stores it, and a check queues nothing until S6: after check-only writes, a restart and a wall clock set back, the next edit would have been stamped below its own row. This closes the second half of the S6 note above for databases *with* a stored clock too.
- **What is stored and published is the normalised check** — the decoder's reading of the draft's own payload — so saving a published check again is the DAO's unchanged save; a NaN or infinite number is a refusal, never a throw.
- **One decoding rule**, in `CalendarCheck.fromRow`'s comment: absent → the default; a number out of range → clamped; a wrong type, a wrong entry or an unknown enum name → unreadable. Changed by it: `cats` (an entry that is not a non-empty string used to be dropped, and an emptied list meant "every category"), `contains`, `startDay`, the notices' fields, and `excused` — a bad day is no longer dropped, which supersedes the second note above.
- **v59's statement is Drift's own text** — the `CHECK`s on `enabled`, `notifies` and `is_deleted`, the key as a trailing `PRIMARY KEY ("id")` — so a migrated table's stored SQL equals a fresh install's (a suite compares the two). The step was edited because it had shipped nowhere: a local commit, installed on no device. The digests' v42 step has the same difference and stays as shipped.
- **`save` takes `enabled` and the position from the live row** and trims the name; `setEnabled` is the one writer of `enabled`, so an editor's stale copy cannot resume a paused check.
- **An instance a reset or a database switch retired publishes nothing** (`_bornIn`, `_bornInLifecycle`).
- **The crdt guard's exemption ends by itself**: it holds only while `calendar_checks` is absent from `syncedTables`. The requeue test's exemption is still removed by hand in S6.
- Still for S6: `owner_id` stays NULL on rows written before the registration (it reads as mine); v60 or the bind's backfill sets it.

**S1 — the engine (`52432d47`, 2026-12-07).** Gate: analyze clean, the suite `+20737 ~19` in seven chunks, the Report's suites unmodified; the two seams are 39 added lines and no changed one. As §4.3–§4.7, with these settled on the way:

- **The API the pages are built on.** `CalendarCheckPeriods(period, weekStart:)`; `CheckScale { week, month, year }` and `CheckTimeframe.holding(scale, day, weekStart:)` with `stepped`, `periodsIn`, `slotOf`, `slotsOf`; `CheckPattern.problemOf` → `CheckPatternProblem { empty, tooLong, invalid, tooSlow }`; `CheckNumberReader`; the result models of `lib/models/calendar_check_report.dart` (`CheckRuleResult`, `CheckPeriodResult`, `CheckSummary`, `CheckMonthShare`, `CheckHistory` / `CheckHistoryYear`, `CheckEvidence`, `CheckPreviewRow`; `CheckBlock { needsCategory, unreadable, pattern }`, `CheckTally { kept, missed, open }`); `CalendarCheckEvaluator` (pure); `CalendarCheckReportService` — `summaries(checks, timeframe, input)`, `period(check, day, input)`, `history(check, input, years:)`, `evidence(check, day, input)`, `preview(rule, input, rows:)` over a `CheckReportInput` (the `ReportRequest` facts and `isMyCategory`).
- **A timeframe with nothing decided has no tally** — only left-out periods, or a timeframe before the check began: it is counted nowhere in the band's line. Otherwise any missed → missed, else any kept → kept, else an undecided running period → open.
- **`shareKept` and `bestStreak` are null until every year is read**, so a page never shows a figure that is still moving.
- **A period belongs to the calendar year of its middle day** (P), in the history as in a timeframe. Periods before the check's first are not listed; periods after today are listed as `future`.
- **An empty label stops a check** like a pattern with a problem (`CheckBlock.pattern`).
- **Evidence.** A rule's rows carry what each added: for days, 1 on a day's first occurrence; for a shared description's tasks, the ticked count on the period's first counted occurrence of that event; for a number, the text's own value (a planned occurrence only for the total and the two "times" uses). The preview lists occurrences that happened: no missed, planned or pending one.
- **A scan is 366 days at most** (the sampler's cap): the service samples a longer span in pieces — a year of weeks can reach 371 days.
- The memo's sizes are constants of the service (`memoSamplings`, `memoYears`); `CheckMetrics.previewRows` arrives with the sheet that shows them.
- **For S3:** a rule stores plain category ids of mine; a `*mine` / `*partner` allowlist entry would read as an unknown category and stop the check. **For S5:** `isMyCategory` reads `CalendarCategories` by default, so a pass that runs before the catalogue is published would see every rule as "needs a category" — the scheduler waits for its services, as it does for the digests.

**S1's review and its fixes (`7b06a456`, `98fbdae3`, 2026-12-07).** One `reviewer` read `52432d47`; its findings became decisions AI, AJ and AK and two fix passes built in worktrees, each carried to `main` as a patch and gated there (`+20827 ~19`, then `+20855 ~19`). What changed:

- **The matcher** (AI; `lib/utils/calendar_check_pattern.dart`, pure Dart, no `RegExp`). It reads JavaScript's spelling, always case-insensitive, `^` and `$` at line edges: literals and escaped metacharacters; `\t \n \r \f \v`, `\uXXXX`, `\xHH`; `\d \D \w \W \s \S`; `\b \B`; `.`; classes with ranges and class escapes, `[]` and `[^]`; `(…)`, `(?:…)`, `(?<name>…)`; `|`; `*`, `+`, `?`, `{n}`, `{n,}`, `{n,m}` and their lazy forms. Not readable (`invalid`): lookarounds, back-references and `\k<…>`, `\p{…}`, `\c`, digit escapes, inline flags, a `{` that is no repeat, a double or misplaced quantifier, an unbalanced group or class. `tooSlow`: a count above `patternMaxCount` (100) or a program above `patternMaxProgram` (2,000 instructions; honest patterns compile to 10–130). `problemOf` never throws; the order is empty, too long, invalid, too slow.
- **The budget.** `patternStepBudget` is 1,000,000 steps per text — a count, never a clock. Measured on 2,000-character texts: `(\d+)\s*min` 12.7k steps, `minutes:\s*(…)` 6.4k, `\w+\s*(\d+)\s*kg` 28k; word repeats are the dearest honest patterns (`(\w+\s?){12}x` 273k). The review's catastrophic forms stop at the budget in 16–24 ms on the desktop, an estimated 30–70 ms on a phone (not measured on one). A text that runs out has no value: a partial sum would undercount without saying so.
- **How it is proven.** Against Dart's `RegExp` as the oracle: 84 hand-written pairs and 4,000 seeded random cases in the suite (50,000 more, and 155,017 random accepted patterns, in scratch runs: no difference); 32 expressions bounded by construction; 39 refusals; a 5,000-string never-throws run. One known difference, pinned by a test: a class member with three or more case forms that fold alike (`[ϑ]` against `θ`, `[µ]` against `μ`); a literal is exact.
- **The fold** (AL). A literal unit that folds to several (`ß` → `ss`) is one atom, so `ß+` repeats `ss`. Not expressible: a range over accented letters (its endpoints stay as written and match nothing in a folded text); a class member that folds to several units; letters outside the search map (`ẞ`, every non-Latin script) keep case-only matching, and a custom `\b` still splits beside them where a label's Unicode boundary does not.
- **Label mode** keeps `RegExp`. Its second form (`35 minutes`) starts only where a run of digits does — a text of digits cost 105 ms per 2,000 characters before and 0.19 ms after, with the same matches — and its expression is built inside a catch, so no label can throw.
- **The verdicts** (AJ, AK, AN) and **which form a row takes**: `CheckRowForm { onePeriod, marks, monthShares }` from `CheckTimeframe.formOf(period, scale)` — the pages spec's table as code; a year of weeks is twelve month shares on the Checks page and 53 marks only on a check's page. `CalendarCheckPeriods.excusedStartsOf` and `judge(…, excusedStarts:)`; a month before the check began has no share.
- **Not acted on, carried forward.** For S2c: hand the service no fresh closures (its memo is keyed by value, and a new closure never hits), call `summaries` once for every check, and yield a frame first — a daily check kept five years is 1,825 judged periods on a first read. For S4: evidence rows are not summed for an average, a highest, a lowest or the two "times" uses; a planned row carries `added` too; `history(years:)` is read year by year. For S5: `period()` judged "as of" a later day reads today's unmarked tracked occurrence by the presence default (the digests' D45 rule, accepted); the places that still need a checks twin are `calendar_bloc.dart`'s digest pass and `alert_scheduler.dart`'s digest branches. For S6: `owner_id`, the apply hooks, `sync_status.dart`, the requeue test's exemption, `outboxSteps`.

**S2a — the way in (`85ef2fdd`, 2026-12-07), and the test it missed (`72ee2ed6`).** As §4.8's first paragraph and pages §2.1, §2.7, §2.8:

- `CalendarViewMenu` lists its pages from one loop and takes `pages` (all four by default); the guide's bar passes its three, so no guide can reach Checks. `toCalendarChecks` / `switchToCalendarChecks` are the Report's twins; `toCalendarOccurrence` and `toCalendarOccurrenceFromList` treat Checks as they treat the Report; the digest's target is untouched. The stored stack writes a kind's name, so appending the kind changes nothing for an older stack, and an older build drops only that entry.
- The page is a shell: the bar (+ disabled, the ⋮ wired as the Report's) and the empty state without the band; `checksScale`, the band and the 50-check tooltip arrive with S2c and S2d.
- **A red went through two gates.** The overview's header test counted three rows in the view menu. With `--reporter failures-only` the last lines of a run carry the failure count on whichever test printed last; that file was rerun alone, green, and the red was read as load. It came back in every run of that chunk. The failed test is the one line marked `[E]`: since then each chunk's output is saved and its `[E]` lines are read — the tail names nothing.

**S2a's review and its fixes (`54b1da39`, 2026-12-07; the suite `+20869 ~19`).** One `reviewer` read `85ef2fdd` and re-read `f298c58f`: no finding on data or navigation, eight small ones.

- **Fixed:** the settings suite's two drawer flows (the tenth row; Counters is read after a scroll; a Checks leg) — not yet run on a device, S7 runs them; `save` no longer sends `enabled` or the position at all, so `setEnabled` is the one writer at the statement and a stale cache cannot resume a pause; the clock is pinned on an edit and on a resurrect; the page's suite gained the bottom clearance, Romanian and German at 2.0 in both themes, and the settings round trip; the restore gained `[checks]` alone and `[calendar, overview, checks]`; the view menu at 2.0 in German and Romanian on 360 × 780; the Romanian empty line lost its "ea". Each new test was seen red against a mutation.
- **A menu row is 44 dp** (`AppTheme.menuItemHeight`), the app's menu geometry; the 48 dp rule is for a page's controls.
- **Left as they are, both older than this rework:** two calendar views that ask for a load while the calendar is stale start two loads (`LoadCalendarEvents` runs concurrently; the Report and the Overview do the same); two pages' export controllers would both answer one export state. Neither shows in use.
- **Moved to S7** (AO): the app guide's sentence about the drawer.

## 8. Definition of done

1. A check made in the editor is stored, listed, judged, edited, paused, duplicated and deleted, and survives a hot restart and a database switch with no stale facade.
2. For a seeded calendar the page's figures equal the Report's for the same span and categories — times, missed, tasks, and hours where the categories count them.
3. `minutes: 35`, `minutes 35`, `minutes=35`, `35 minutes`, `35,5`, `10,000` and a custom `(\d+)\s*min` are each read as the preview shows; `(a+)+` is refused with its reason and Done stays disabled. *(Since AI `(a+)+` reads, under the step budget; the refused ones are a pattern outside the grammar, `(?=a)`, and one too big to compile, `a{101}`. Since AL `Durată[\s:=-]*(\d+)` reads `durata: 35` as the label `Durată` does.)*
4. On a Thursday, "5 times a week" with five done reads Kept; "at most 1 missed" with two reads Missed; "5 days" with one day done reads Missed; three done with two planned reads On course.
5. A week left out is neither kept nor missed, and the streak on both sides of it joins.
6. A check on a deleted category reads "needs a category", shows no verdict and arms nothing.
7. A result armed for Sunday 20:00 reads the week as the calendar stands; marking Saturday present re-arms it with the new words; a reminder is gone once the check is secured; a tap opens the check; nothing is armed for a check with both notices off.
8. Every control is reachable one-handed at 360 wide with 48 dp targets; a dirty editor asks before leaving; no sheet changes height with its state; light and dark; en, de, ro; text scale 1.3 and 2.0 with no clipped label.
9. Every string is in the three ARBs and `untranslated.txt` is empty; every control a flow hits has a `SemanticsIds` entry.
10. The Report's, the goals', the digests' and the view menu's existing suites pass unchanged; `qa pass calendar` and `qa pass alerts` are green, and `qa pass settings` too (its two drawer flows walk the new row).
11. After S6, a check made on one device appears on the other with its history, a delete travels, and a row written before S6 is pushed once.

## 9. Deferred

- **Money as a measure** — the ledger's totals per category and period (`NoteMoneyLedgerService`), with the currency and the sign of an expense decided; a seventh `CheckMeasure`, a payload `v` bump only if an older build would drop its fields.
- **Attendance in percent** — kept ÷ tracked per period (`PresenceAdherence`), a measure with a 0–100 target.
- **Rolling windows and custom lengths** (E) — "any 7 days", "every 2 weeks": a period model beside `TargetPeriod`, and a history that is a curve, not rows.
- **A window with an end** — a challenge ("30 days of…"): `endDay` in the payload and a closed state on the page.
- **Values written as durations** — `1:30`, `1h 30m` read as 90: a second number grammar in `calendar_check_numbers.dart`.
- **The title as a number source** (I) — a switch on the number sheet.
- **Leaving out a span of days** — a holiday entered once: `excused` as ranges and a row in the editor.
- **Reordering by hand** (R) — `sort_order` is stored and synced; the page needs a reorder mode (`ReorderHandle`).
- **A colour or icon per check**, and checks marked on the calendar's day cells.
- **Suggested checks** on the empty page, from the calendar's most used categories and their usual weekly count.
- **Sharing a check's history as text** through `shareExport`.
- **Notifications**: a channel of their own beside `alerts_digest`; one merged notification when several checks close at the same minute; a Checks group in the Alerts hub with the upcoming and recent notices.
- **A "Try it" stage** for Checks in the guide (its text topic is S7's, AO), and a "turn this goal into a check" action on the category's goal row.
- ~~**A pattern run in an isolate with a time limit** (K), should the static guard prove too strict or too loose.~~ Closed by AI: the app's own matcher under a step budget.
- **A custom pattern beyond the Latin fold** — accents outside the search map (`ẞ`, non-Latin scripts), a Unicode `\b` and `\w`, and a class member with three or more case forms (§7.1, the matcher): each is a change to `calendar_check_pattern.dart` and its differential suite.
- **One calendar load at a time** — `LoadCalendarEvents` runs concurrently when two calendar views ask while the calendar is stale (the Report, the Overview and now Checks): a droppable handler, or "seen" set when the load starts. App-wide and older than this rework.
- **One period helper** — `CalendarReportBuilder`'s private `_periodStartOf` family moved onto `calendar_check_periods.dart`; left alone here because the builder's numbers must not move (A).
