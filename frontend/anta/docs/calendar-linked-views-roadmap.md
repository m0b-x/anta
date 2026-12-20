# Linked calendar views — design record (2026-12-19)

**Status: BUILT and MERGED on 2026-12-21 (pull request #11, on the owner's word) — issue #10, branch `feature/10-linked-views`. Built: S1 (`0fb2abcf`, its review's fixes `afd1954c`) and S2 on the four pages — the Calendar and the Overview (`2f376548`, their review's fixes `6f2bc3c3`), the Report (`856b5cb9`) and Checks (`2065ddae`; the two's review's fixes `6c2f71dd`) — S4a (`1c2b3732`, its review's fixes `df2946b3`), S5a (`a056eb9a`, its review's fixes `882a9a31`), S5b (`25b98d82`, its review's fixes `e905a773`), S3 (`e107b2a2`) and S6 (`bde8600a`; the two's reviews, code and look, answered in `9fed3430`), S4b in two runs — the Filters sheet's Overview scope (`adfe03f5`), then the Overview's bar, List options and Missed only's move into the filter (`a595e7f7`; both runs' reviews, code and look, answered in `6eacae98`) — and S5c (`529769cb`; its review's fixes `14da4729`, and `a1e539ca`, where the filter group's chain forgets a settled tail and §4.8's last rows get their tests). The look of S3, S6 and S4b is specified (§10) and answered by the owner on 2026-12-20: no link mark on any bar (A — S6 is the title menu's rows alone), the Saved views glyph as it is (Q), the other twenty letters as proposed. S7: five device flows (`tool/qa/flows/calendar/43…47_link_*.txt`, `a5ab1cdd`), `qa pass calendar` green with them on 2026-12-20 (48 of 48; the alerts suite 5 of 5), and the docs (`b71cea5d`: the feature doc's 2026-12-19 → 20 addendum, `calendar-events` SKILL.md § Linked views with its `subsystems.md` section and `file-map.md` line, the `calendar-ui` id catalogue; the device pass's walk-through with this line). The final review of the whole branch (2026-12-21) found no blocker; its fixes are `ff361f10`: the Overview's Filter, Saved views and List options wait for the page's first settings read, and Today on a linked Report or Checks is told once its fold has landed (§4.3). Left, the owner's: the look on a phone — TalkBack on the disabled rows and on the Filter button, which no emulator shot can judge.**

Asked for by the owner on 2026-12-19: a calendar setting "where we could set several links between calendars" — "sync the calendar filters, period or only filters or period between overview and calendar, or analytics" — because "sometimes I also like to set a filter in the calendar, then I'd like to go to overview and see them in a year".

D1–D12 are the owner's answers of that day to twelve lettered questions. D13–D34 were taken by the lead for the cases those leave open; each names the option not taken, so it can be overturned in one line.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec (§4.1 the model, §4.2 groups and owners, §4.3 the shared date, §4.4 the shared filter, §4.5 the Overview's own filter, §4.6 editing links, §4.7 the surfaces, §4.8 every case) · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred · §10 The look (§10.1 pass A's decisions, §10.2 the page, §10.3 the link sheet, §10.4 the title's menu, §10.5 words and ids, §10.6 pass B's decisions, §10.7 the Overview's bar, List options and Filters sheet).

## 1. How to run this

- Switch to `feature/10-linked-views` first. Five sessions, grouped under the slices in §7; a session is started as "linked views, session N". For each slice, its row in §7 names the parts of §4 to read, §5 is read whole every time, and every §6 fact is re-grepped before it is edited.
- Skills: `calendar-events` (and, as the slice touches them, `references/subsystems.md` § Grid filters and presets and § Overview, drill-down, years; `references/surface-rules.md` § Overview, § Report, § Checks), `anta-context`, `flutter-principles`, `verify`, `delegation`. The visual slices add `ui-language`, `calendar-ui` and `ui-revamp`; any ARB edit adds `l10n`.
- Shape: a Fable lead at `high` briefs one `implementer` per slice and one `reviewer` on its commit. S3, S4b and S6 are visual: `designer` → the owner's yes on its lettered defaults → `implementer` → `reviewer` → `design-reviewer`. S7's device pass is a `qa-runner`.
- Gate per slice (`verify`): analyze clean, the whole suite green in its chunks, `gen-l10n` with an ARB change, §5 re-read against the diff. Commit on the branch at the green gate, push, then the review reads that commit.
- Every brief says: a suite that configures `CalendarLinks` resets it in `setUp` (a static facade leaks between tests); a real database write in a `testWidgets` body runs inside `runAsync`; blocs are built in `setUp`; format only the files you edit, by name; the final message is the report.

## 2. Why

The Calendar, the Overview, the Report and Checks each hold a filter and a period of their own, and the Overview ignores the grid's filters on purpose. So a filter set on the Calendar is set again by hand on the Overview to see the same events over a year, with fewer axes: the grid filters on eleven, the Overview on categories and Missed only. One hand-over exists today and it runs one way: a switch from the Overview to the Report carries the period and the categories (`calendar_overview_page.dart:264`).

## 3. Decisions

| # | Decision | Not taken |
| --- | --- | --- |
| D1 | **A list of links.** A link joins two pages and shares Filters, Period, or both. (owner) | Two rows of ticks; a fixed grid of the six pairs |
| D2 | **Both ways.** A change on either page shows on the other. (owner) | A leader and a follower; a direction per link |
| D3 | **Calendar ⇄ Overview share every narrowing filter; the Report shares the categories only**, so its figures keep their counting rules. (owner) | Categories only everywhere; the Report on every axis |
| D4 | **A linked period is the same date, each page on its own scale**: the Calendar on March 2027 puts the Overview on 2027 and the Report and Checks on their own week, month or year holding it. (owner) | The same span on every page |
| D5 | **Checks shares the period only.** (owner) | Categories hiding checks that count none of them; Checks left out |
| D6 | **The Overview has the Calendar's Filters sheet as its own, linked or not.** (owner) | Only while linked |
| D7 | **No mark on a linked page's bar**: another icon would crowd the calendar (owner, 2026-12-20, on seeing the mock). The title's own menu says who shares and leads to the links (§10.4). | A quiet link mark on the page, his answer of 2026-12-19; a mark with "pause this link" |
| D8 | **A span no date can hold (Last 90 days, Last 12 months, All time, a custom span) stays on its page until the date moves on another page**; then the unit holding the new date replaces it. (owner) | The link waiting until the user leaves the span; the span travelling |
| D9 | **The Overview takes the Calendar's rule for categories, always**: a category made later shows until it is hidden. Applying a saved view shows exactly its categories at that moment. (owner) | The allowlist kept while unlinked |
| D10 | **The link sheet asks whose filters to start with** when the pages differ. (owner) | Always the first page; asking only when both are filtered |
| D11 | **What a page's title shows is the shared date**, so scrolling the Overview's years moves it. (owner) | Only chevrons, Today, a tile and a picked day |
| D12 | **Also show stays per page**: a link never shares Holidays, Fasting or Money. (owner) | Holidays and Fasting travelling |
| D13 | The word is **link** and the feature **Linked views** (de "Verknüpfte Ansichten", ro "Vizualizări legate"). | "Sync", which is the cloud's word in this app |
| D14 | The links live on their own settings page, **Linked views**, an entry after Report in Calendar settings' pages group. | A fold on the Calendar settings page: a growing list inside a fold |
| D15 | A pair is linked once; a link shares at least one part; Filters is not offered with Checks. At most six links, no switch per link. | An on/off switch per link: the two parts already are the switches |
| D16 | **Links chain**: Calendar ⇄ Overview and Overview ⇄ Report put all three in one group. The link sheet says who else is in it. | Sharing pair by pair, which cannot be both-ways and consistent |
| D17 | A filter link shares the eleven narrowing axes (§4.4) and never Also show, "All events in the day panel", the search text, Order, Rows, the Overview's mode, the grid's format or a scale. | — |
| D18 | **One stored filter per group**, kept by its owner page (§4.2); the others read and write that one. | A copy per page kept in step: copies part as soon as one write lands without the other — a failed write, a page that wrote from a stale copy |
| D19 | **Editing the links changes what no page shows**, except through D10's pick: a page that leaves a group keeps the filter it showed. | Each page falling back to what it held before the link |
| D20 | The shared date lasts for the session: after a restart every page opens on today, as now. | Keeping it: no page keeps a stepped period today |
| D21 | **A step keeps the date's place**: the same month and day in another year, the same day in another month, the same weekday in another week, clamped; a unit holding today gives today. A tapped day is the date itself. | The unit's first day: a year step would open the Calendar on January |
| D22 | **Today on a linked page sends the group home**, each page to its own home period, a loose one included. | Only the pressed page going home |
| D23 | The Calendar follows a shared date with its month or week alone; the selected day and the day panel stay. | Selecting the day: a step made elsewhere would move the panel and the Upcoming anchor |
| D24 | A date a page cannot show is clamped there and never written back. | Widening the Overview's year scroll |
| D25 | An alert's tap that lands a page on a unit (an occurrence, a report digest) is a move like any other. A digest's custom span is loose (D8). | The tap staying on its page |
| D26 | **Overview → Report on a switch**: unlinked it hands over the period and the categories as now. A part the two share through a group is no longer handed; the other part still is. | Handing both always: the look would put the Report on the Overview's year, against D4 |
| D27 | The Overview's Filters sheet is the Calendar's without Also show and without "All events in the day panel". Categories and Missed only leave its options sheet for it; Order, Rows, Holidays and Fasting stay. Saved filters work on both pages (§4.5). | Also show inside the Overview's sheet: the grid counts a layer turned off as a filter, the Overview's fasting is off by default |
| D28 | Missed only on the Overview is still not kept across a restart while the Overview owns its filter; it is kept when the Calendar owns it, as the Calendar keeps it today. Year mode's tiles ignore it as now. | Keeping it always |
| D29 | A saved Overview view keeps `categories` as the shown list and gains one optional key for the other axes; no payload version. An older build that rewrites a view drops the key, as with the layers' keys. | A versioned payload, read-only on older builds |
| D30 | A saved view or a digest's look applied on a linked Overview changes the group's filter: the filter is one. | A look that stays the Overview's own |
| D31 | A page's bar is pixel-identical to today's, linked or not, on the four pages; a link shows only inside the title's menu, and only while the page is linked. | One mark, the same glyph on the four pages, beside what is shared (the lead's, before D7 was answered again); a mark per shared part with its own wording |
| D32 | Untouched: every figure of the Report and Checks, a check's own categories, the Upcoming panel's filters, the day list sheet, the guide, exports. | — |
| D33 | **The date being today and the group being at rest are one state** (taken after S1's review, which read D8 and D21 the other way): a step onto the unit holding today, or a tap on today, makes the date none, and every page then shows its own home, a loose one included — so the Calendar on the current month always gives the other pages what they show with no link. | A page showing its unit holding today while its home is another span: after one excursion the Overview would sit on the year, off its Last 90 days, until Today is pressed — a state nothing on screen explains |
| D34 | **From S4b on Missed only is an axis of the Overview's filter**, and `OverviewListOptions` no longer holds it. A saved view keeps its `missedOnly` key, name and place: it is read into the view's filter and written from it, and the `filters` key never carries it. | Missed only inside the `filters` key as well: two sources in one payload, and an older build that rewrites a view would drop it |

## 4. The spec

### 4.1 The model

- `CalendarViewPage` (`calendar`, `overview`, `report`, `checks`) moves from the header-menu widget file to a model file and is re-exported there. Its names are now stored: appended, never renamed or reordered.
- `CalendarViewLink`: two pages, `filters`, `period`. Normalised so the pair is in enum order; equal pairs are one link.
- `CalendarViewLinks`: the list, `filterGroupOf(page)` and `periodGroupOf(page)` (the connected pages, the page alone when unlinked), `filterOwnerOf(page)`, `encode` / `decode`. Decode is tolerant: a link naming a page this build does not know, a link sharing nothing, or Filters with Checks is dropped; junk reads as no links.
- Stored as one JSON list under `SettingsKeys.calendarViewLinks` (`calendar_view_links`); the key is deleted when the list is empty. No table, no migration, no backup version: it rides the settings rows.
- `CalendarLinks`, a static facade beside `FastingCalendar`: `configure(links)` (a no-op when equal) called from each of the four pages' one-statement settings read, since any of them can be the first calendar surface of a process; republished by the settings writer; `resetConfiguration()` from `SettingsService.reset`. It also holds the shared dates (§4.3). It is not a service: `CalendarBloc._onLoad` awaits nothing new.

### 4.2 Groups and owners

A group is the pages connected by links that share one part. Filter groups and period groups are separate.

The owner of a filter group is the Calendar when it is a member, otherwise the Overview. The owner's stored filter is the group's: `calendar_grid_filters` for the Calendar, `calendar_overview_filters` for the Overview (§4.5).

### 4.3 The shared date

Per period group, in memory only: a date (none means today, and follows the clock) and a stamp that moves when the date does. None is also the group at rest: every page shows its own home (D33). Every linked page does three things, through one helper so the rule is written once (`LinkedDateFollower`: `arrive()`, `shows(first, last, {loose, arrival})`, `picked(day)`, `wentHome()`).

1. **It reports its moves.** When the user moves it to a unit that does not already hold the date, the date moves into the unit by D21; a unit holding today, or a tapped today, makes the date none, and so does a stored date whose day has come. A loose span reports nothing (D8). A tapped day is reported as that day. Today reports home (D22) whatever the page's home is, and always moves the stamp. A page offers Today only while it is itself away from its home: one clamped onto its home, or whose home holds the date, has none to press, and the page that moved the date does (not taken: Today enabled wherever the group is not at rest, a button that would change nothing on its own page). A move is told once it has landed: the Report and Checks fold a period before they show it, so a step, a pick, Today or a look's period is told after its fold, and a fold that failed and put the old period back has told nothing. What a page shows without the user having moved it there — its opening default, the unit holding an adopted date, its home, a clamp — is an arrival and reports nothing.
2. **It adopts on arrival** — when it opens, when it is revealed (`didPopNext`) and once a settings read of its own has configured the links (on a cold start they are not read yet when the page opens, and a row can change under a page that was never covered): if the group's stamp is not the one it last saw, it shows its unit holding the date, or goes home when the date is none. Adopting is never a report, and neither is the scroll or the rebuild it causes. An adoption the page could not show — the fold after it failed — is owed again at its next arrival (`arrivalFailed()`). A look that carries a period (a digest's tap, the Overview's switch) arrives first and then moves: it wins over a date moved elsewhere, and is told from the unit the arrival left (D25).
3. **An arriving page with nothing to adopt stays as it is.** Only under new links, while nobody has moved the date yet, does a page say again where it stands: it puts back the date it last held — a day tapped before the links existed is one — or the unit the user had moved it to. So a link made while a page sits on another month starts from that page, an alert's day served before the links were read is still the date, an opening default never moves anybody, and a clamp is never written back. The order in which a page makes its first calls does not matter.

A change of scale, format or mode is not a move: a linked page shows, on the new one, the unit holding the date, today's when it is none — read from its follower (`date`), the one place a page reads it — and passes it as an arrival, which is also what keeps a clamped page from writing its clamp back through such a change. So is a period the clock rolled at midnight, and a week counted from another first day; while the group holds a date, a linked page keeps the unit holding it at midnight instead of rolling off it, and only its home rolls. The Overview's list keeps its period through a look at Year or Month, a loose span included. An adoption places every mode of the Overview, not only the one showing — the list's period takes its own kind holding the date, the year for a loose span (D8), the home when the group went home — so what the list shows afterwards never depends on the mode the page was revealed in. A revealed Overview arrives once, after it has caught up with what changed under the cover (its parked events, the week start, the years its scroll reaches), and under an open row sheet at the sheet's end; its own Today in Year or Month lands the list on its home, as a Today on another page does. A unit is reported by its natural bounds — the whole week, month or year, never a span clipped to `CalendarBounds` — since D21 reads the unit's kind from its shape; a date such a week puts past the bounds is clamped where it is shown (D24). The Calendar's unit is its stored format's: the week the keyboard forces on the grid is layout.

| Page | Its unit | A date arrives |
| --- | --- | --- |
| Calendar | the month of `focusedDay`, or the week span in a week format; a selected day is the day, however it was selected — a grid tap, the picker, an Upcoming row, the day list sheet's day, an alert's occurrence, a created or restored event the grid jumps to. Under another route it says nothing; back in front with nothing to adopt, it says where it stands | `ChangeFocusedDay` onto it when the shown unit does not hold it (D23). An occurrence request (`initialDay`, `pendingCalendarOccurrence`) wins and is itself reported; while one waits, nothing is adopted |
| Overview, Year | the year in the nav's title (D11) | the scroll lands on that year, clamped to `_scrollYears` (D24); a page opening starts there |
| Overview, Month | `_month`; a picked day is the day | `_month` becomes the day's month; a picked day outside it is dropped |
| Overview, List | `_period` when it is a week, month or year | the same kind holding the day; a loose one becomes the year holding it. As a step: `_home` kept, nothing persisted, the list landed. The day is first clamped to what the chevrons reach — the events' years inside `CalendarBounds` (`OverviewPeriod.reachable`, D24) — and placed again once the first store gives the years |
| Report | the period when it is a week, month or year | as a step: the kind of the period shown when it is a unit, else of the home, else the month; the home kept, nothing persisted. The day is clamped as the list's is, and placed again once the calendar has loaded |
| Checks | the timeframe | `CheckTimeframe.holding(scale, day)` |

Editing the links clears every shared date and moves an epoch; the pages that were moved carry the date over it (rule 3). A page with no period link reports nothing and adopts nothing: it only remembers where the user moved it, through a change of scale, format or mode too, so a link made later still starts from it. The Calendar's bloc outlives its page, so a Calendar opened again stands where it was left and says so; only today's unit as its first stand is an arrival.

### 4.4 The shared filter

The narrowing axes are `hiddenCategoryIds`, `priorities`, `eventType`, `timing`, `trackedOnly`, `linkedNotesOnly`, `moneyOnly`, `withDescriptionOnly`, `countedOnly`, `missedOnly`, `hideEnded`. `showHolidays`, `showFasting`, `showMoney` and `panelShowsAll` are the Calendar's own and survive every write another page makes.

- **Calendar** (always the owner of its group): reads and writes as today. Nothing in its funnel changes.
- **Overview in the Calendar's group**: reads the narrowing axes of `calendar_grid_filters` in its settings statement, when it opens and in `_resumeUncovered`, and adopts them when they differ from what it shows. It writes them by read-edit-write on the settings' chained future (the fold set's precedent), never from a page's copy, then dispatches `ChangeCalendarFilters` with the merged value on the app-wide bloc, so a Calendar under it is already right when revealed. Every filter the Overview sets, linked or not, goes through one settings edit (`setFilterGroupOverviewFilters`) that reads the owner from the stored links, as the Report's does: the Calendar's row takes the narrowing axes, Missed only with them (D28), and the Overview's own row its stored axes — so the page never picks the row from the facade, and a filter still owed when a link edit moves the Overview out of the group lands on its own row, the page keeping what it showed (D19). A store that failed leaves the filter shown and owed; it is paid at the next return before the row is read, replaced by the next filter set, and like the Report's owed list it wins over a row written meanwhile (not taken: compare-and-set against the row last read — a second copy of the stored row kept in the page for a store that failed). A held old list is never converted in the group: it is dropped and the page takes the Calendar's row, the link edit's plan having read the stored list for what the Overview showed.
- **Report in a group**: it reads the owner's stored filter in its own settings statement and derives its list wherever it reads that row — the open, a return — and where a fold's request is built, which is how a catalogue change reaches it: `forReportOfHidden` the owner's hidden set, or the Overview's old list converted while its row is absent. It is derived before the opening places anything, since an adopted date is clamped to the years counted under the list. Its own stored list stands in only while none can be derived, no category being known yet. A pick persists its own key as today and is first written into the owner's filter, before the fold that counts it: `hiddenWithReport` replaces my part of the hidden set with what the pick leaves out and keeps every other id, axis and layer as it stood. That write is one read-edit-write in the settings (`setFilterGroupReportCategories`), one edit after another and through the owner's own setter, never from a page's copy — the owner itself is read from the stored links there, so a list still owed when the links change under a cover never reaches a row the Report has left; with the Calendar as owner the written filter is also dispatched as `ChangeCalendarFilters`, so a Calendar under the Report is right when revealed. What is dispatched is the stored row with the pick: an axis the grid showed but failed to store goes from the grid too, the stored filter being the group's (D18). A list that cannot be written — no category is known yet, the store failed — stays shown and owed, and no derive replaces it until it is written. A look's categories are a pick (D30).
- The two conversions live in `CategoryAllowlist`, the one reader of an allowlist. `hiddenOf(ids)`: every known category the list does not tick — mine, an archived one included, and the partner's shown ones — nothing when the list filters nothing, and no answer while no category is known and the list holds anything. `ofHidden(hidden)`: a group's entry where none of the group is hidden, its ids that are not hidden otherwise, the partner's group only while a category of theirs is known, and the one id `noCategory` (`*none`, which no category can hold) when every known category is hidden; like `hiddenOf` it gives no answer while no category is known and the set holds anything. Pinned: `hiddenOf(ofHidden(h)) == h` over every subset of the known categories, and both admit the same events of a known category. `forReportOfHidden(hidden)` is the Report's list under a hidden set — nothing when no category of mine is hidden, `noCategory` when every one is, my ids that are not hidden otherwise, never a partner's part: `ofHidden` with all of mine hidden and one of theirs shown is their part alone, which `forReport` reads as every category of mine.
- With the Report in a group whose owner filters on other axes, the Report still counts every priority and timing (D3).

### 4.5 The Overview's own filter (D6, D9, D27)

- The Overview narrows through `CalendarGridFilters.apply`, the grid's one definition, on the event list, never inside a scan, and keeps the narrowed list while nothing it read has moved: the events, the filter, the day under Hide ended, the money ledger's revision under Money only, the catalogue's under a hidden set. A presence bump or a facts revision then builds a new store over the same list. Missed only keeps the page's occurrence-level path.
- Stored under `SettingsKeys.calendarOverviewFilters` (`calendar_overview_filters`): the narrowing axes in `CalendarGridFilters.encode`'s grammar, without Missed only (D28). Read only while the Overview owns its filter. Once written the row is never empty (`{}` when nothing narrows), so a cleared filter never reads as absent and brings the old list back. A return reads the row back behind the page's own writes of it, and a filter the page changed since the return began stands. A return also follows the catalogue itself, so a held list is converted then whether or not a state was parked.
- **The first read after the upgrade**: while the new key is absent and `calendar_overview_categories` holds a list, the hidden set is `hiddenOf` that list, taken once the catalogue is published and then written to the new key. The old key is left as it is and never read again. Until the catalogue is published the list itself narrows the page — it is held — so no frame shows unfiltered rows and nothing is written from an empty catalogue; a saved view applied or a digest's look served in that window is held the same way. A list that turns out to filter nothing is still written, as `{}`: the conversion happens once. A row another page wrote while a covered Overview still held the old list — a linked Report's pick writes the Overview's row — is the filter: the return takes it and the list is never converted over it. An older backup, which holds the old list alone, needs nothing of its own: a restore runs only on the welcome page, onto a fresh database, so the new row is absent and the first read converts the restored list.
- The filter button opens `CalendarFilterSheet` in an Overview scope: no Also show group. A saved filter gives the Overview its narrowing axes and is matched on them; Update keeps the saved filter's Also show; Save as new stores Also show at its defaults.
- The badge counts the active narrowing axes, Missed only not in Year mode.
- Saved views: `categories` written as `ofHidden` of the hidden set, the other axes under one optional key, `filters` (absent means none), `matches` comparing both — the categories by what each list shows, so an id no category holds any more changes nothing. Applying a view sets the whole filter: `hiddenOf` its list at that moment and its other axes. A digest's look sets `hiddenOf` its list and clears the other axes, landing on what the digest counted. Missed only is an axis of the view's filter (D34): its `missedOnly` key, in its old name and place, is read into that filter and written from it.
- A switch to the Report hands `forReportOfHidden` of the hidden set where D26 still hands categories, a held list as it stands, and no look at all while neither can be said.
- While no category is known and the stored filter hides some, no list can say what the page shows: no saved view is in use, the Filter button and the saved views wait (disabled), the tiles wear the accent. The Filter button waits while an old list is still held as well: a sheet opened then knows no category, and its answer would be stored over a list it never showed (not taken: the sheet open on a held list, keeping the list and taking the other axes — the catalogue arriving under the open sheet converted the list and the answer then wiped it). List options never waits: it holds no category. The catalogue's arrival derives all of it.
- The Filters sheet is the hidden set's one control on the page. Its pick, like a conversion, rebuilds the set from the categories known at that moment, as on the grid: an id the catalogue does not hold then is not carried over.

### 4.6 Editing links

A link edit is one settings write that also keeps D19 and D10: `setCalendarViewLinks` reads the links and the stored filters, plans, and writes the links and every filter row the plan changes in one transaction, on the chain a filter group's edits run on (§4.4), so neither interleaves with the other. The plan is a pure function (`CalendarLinkEdit.plan`) of the links before and after, the stored filters — the Calendar's, the Overview's row or its old list, the Report's list — and the Start-with pick. The link sheet calls it too, to know whether to ask.

- **What a page showed** under the links before: the Calendar its own filter; the Overview the Calendar's narrowing axes in the Calendar's group, else its own row, or its old list converted while the row is absent; the Report its group's categories (`forReportOfHidden` the owner's hidden set), else its own list. These are the stored rows: a list a Report still owes its group (§4.4) is in none of them, and is not what the plan keeps.
- **A side** of a group after the edit is the pages of it that were one group before: they showed one filter. A group of one side — a split, a page left alone, an owner that left — takes what that side showed: the Overview's row is `overviewStored` of the Calendar's filter when the Calendar was its owner, the Report's list is what it derived. A page that already owned what it showed has nothing written.
- **Sides that agree need no pick** and write nothing. Two sides agree when they show the same: every narrowing axis equal, the hidden sets compared over the categories known now, so an id no category holds asks no question; while no category is known only equal sets agree, a comparison that cannot be made asking rather than refusing. A Report alone agrees with a side when writing its list into that side's hidden set would change nothing (`hiddenWithReport`), whatever the side's other axes (D3).
- **Sides that differ**: the owner's filter takes the picked side's. A side holding the Calendar or the Overview gives every narrowing axis, the owner's layers staying; the Overview's own side has no Missed only to give (D28), so the group starts without it. A Report alone gives its categories only: `hiddenWithReport` into the owner's hidden set, the owner's other axes as they stood. Picking the owner's own side writes nothing.
- **The pick** names a page of a side; none, or a page outside the sides, means the preset: the one side that narrows anything, and when several do the side holding the Calendar, else the Overview's (M).
- **No plan while a conversion it needs has no answer** — no category is known: nothing is stored. The sheet awaits the category service when it opens, so Save never meets it; an edit that needs no conversion, a period link among them, is planned regardless.
- A changed `calendar_grid_filters` is dispatched to the app-wide bloc by the settings page.

### 4.7 The surfaces (structure; the look is the designer's)

- **Linked views page** (settings kit, `CalendarReportSettingsPage`'s precedent): a caption saying what a link does; one row per link ("Calendar ⇄ Overview", caption "Filters · Period"); Add link, disabled with a caption once the six pairs exist.
- **Link sheet** (a form sheet on `FormSheetFrame`, a draft with the dirty-leave guard, Save in the header): the two pages (read-only when editing); Share: Filters (disabled with a caption when a page is Checks) and Period; a caption naming who else the link joins (D16); Start with the filters of (D10), present only when saving would join sides that differ, preset to the side that filters; Remove link when editing. Save needs two pages and one part.
- **The title's menu on a linked page** (D7, D31), on the four pages: who shares, and the way to Linked views. Nothing on the bar.
- **The Overview's bar**: where the filter button goes and where Order, Rows, Holidays and Fasting live once Categories and Missed only have left the options sheet. Four bar actions clip the title at 360 dp and scale 2.0.
- New ids in `SemanticsIds` for every control a flow targets; every word through the three ARBs.

### 4.8 Every case

| Case | Answer |
| --- | --- |
| No link stored | Every page is as today; the facade is never moved |
| A fresh page opens, nobody moved the date | Its own stored default; nothing reported that moves the date |
| A fresh page opens after a move | It adopts; a stored loose period gives way to the unit holding the date |
| Today pressed on one page | The date is none: every page of the group goes home, a loose home included |
| Today pressed where the page's home is a unit that does not hold today | Still home for everybody: the home is shown as an arrival and moves no date |
| A page steps back onto the unit holding today | The date is none: the others go home, the Overview back to its Last 90 days (D33) |
| The day of a stored date arrives | The date is today, so it is none from then on and follows the clock |
| A page sits on its opening default and another route is pushed over it and popped | Nothing is reported: the default moves nobody, opened or revealed |
| The Overview on Last 90 days, then the Calendar steps | On return the Overview shows the year holding the date (D8) |
| The date is outside the Overview's year scroll | The Overview shows its nearest year and reports nothing (D24) |
| The Overview's mode, the Checks scale or the grid format changes | The new one shows the unit holding the date, today's when it is none; the date stays |
| The Overview's list is on a week and the page looks at Year and returns | The same week: a mode change rewrites no period |
| A date arrives while the Overview shows Year or Month | The list's period takes it too: its own kind holding the date, the year for a loose span, the home when the group went home |
| An alert's tap opens the Calendar before any page has read the links | The alert's day is the date, whichever of its landing and the settings read comes first |
| The links row changes while a page is open (the Linked views page over it) | The page meets it at its next read — a return, a resume — and arrives again then: it says where it stands, or adopts. The row read is the truth; no page relies on the writer having republished it |
| A link is made while a page sits on another month | Dates are cleared; the first page revealed that the user had moved says where it stands and the others follow |
| The links are edited while the Overview sits clamped on its last year | The Overview puts back the date it held, not its clamp (D24) |
| A link is made while the Calendar has another day of its own month selected | The group starts on that day: a tapped day is where the page stands until the user moves it off |
| A page moved before any link, then shown on another scale | It still says where it stands once linked: with no period link a change of scale ends no move |
| A fresh Calendar on a place kept from earlier in the session, under links made meanwhile | It says where it stands and the others follow |
| An Upcoming row tapped on the Calendar | A tapped day (D21): its day is the date, in the month shown or in another |
| An event created on another month while a page covers the Calendar | Nothing moves under that page; back in front its day is the date, unless the group moved meanwhile — then the Calendar follows the group |
| The Overview's own Today in Year or Month | The list lands on its home too, as a Today on another page does (D22) |
| A date arrives under a cover with the events that reach it | The Overview shows the date's year, clamped only to the scroll its catch-up gives |
| A scroll of the Overview's years passes today's year | The date goes home on the way and takes today's place in the year the scroll lands on (D33). Not taken: reporting only the landing year — the title would show years the date is not in, and a drag has no landing |
| A link is removed | Dates cleared; each page keeps the filter it showed (D19) and stays where it is |
| The Report leaves a filter group | Its own list becomes what it derived from the group; a list it kept from before the link is replaced (D19). Not taken: falling back to the list it held before the link |
| The Calendar leaves a group of three (Overview ⇄ Report stays) | The Overview becomes the owner and its row takes the Calendar's narrowing axes, so the Overview and the Report show what they showed |
| Two sides whose hidden sets differ only by ids no category holds | They agree: no question is asked and nothing is written |
| A Report whose list is empty joins a side that filters by priority and hides none of mine | They agree: the Report shares categories only (D3), and the side's filter stands |
| Start with the Overview's filters while the Calendar shows Missed only | The Calendar's filter takes the Overview's narrowing axes, which hold no Missed only (D28): the group starts without it. Not taken: keeping the Calendar's Missed only under the Overview's axes — a filter neither page showed |
| Start with the Report's categories | The owner's hidden set takes them for my categories; its other axes, its layers and the partner's part stay |
| The Overview leaves the Calendar's group while the Calendar shows Missed only | Its row takes the other narrowing axes (D28). An Overview open under the edit keeps Missed only until the app restarts, as one it set itself; one opened later starts without it. Tested with S5c, when the Overview follows the Calendar |
| An unlinked Overview showing Missed only joins the Calendar's group | It takes the Calendar's stored Missed only. Its own was never stored (D28), so no row holds it and the plan has nothing to ask about. Not taken: writing the session's Missed only into the Calendar's filter at the join — a link edit would then change what the Calendar shows with no pick made |
| A link edit while no category is known | Nothing is stored unless the edit needs no conversion; the sheet waits for the catalogue before Save |
| Midnight passes | A date of none follows the clock; "this" periods roll as now, and a roll moves no date |
| Midnight passes with a date set | A linked page keeps the unit holding the date — Checks follows today while the date is still ahead of it — and its home rolls, so Today is offered; no date moves |
| A fold that fails after a step or a pick (the Report, Checks) | Nothing is told: the page is back on its old period, the group's date stays, and the next step that lands reports |
| A reveal whose fold fails | The adoption is owed to the next reveal |
| The Report is revealed before the calendar has loaded | Nothing is asked: the adoption is still there for the next reveal |
| A look onto the unit the Report last showed, after the date moved elsewhere | It arrives first and then moves the date into that unit (D25) |
| An Overview that shares no period with the Report hands its period on the switch | A look with a period: on a Report linked to another page it moves that group's date (D25, D26). Not taken: handing no period to a Report that is linked elsewhere |
| A date the Report's or the Overview's list chevrons cannot reach | The nearest unit inside the events' years, the chevron toward the years alive, nothing reported; an adoption answered before the years are known is placed again once they are (D24) |
| A restore changes the links and the week start at once | Checks places its week under the new links |
| Database switch, settings reset | `SettingsService.reset` clears the links and the dates |
| Every category of mine hidden on the Calendar | The linked Report counts nothing; unlinked in that state it shows every category, since its list cannot say "none" |
| An event of mine on an id no category holds | The grid draws it as Other; a linked Report leaves it out while anything is hidden. A moment (a sync race, a categories-only restore) |
| A category is archived | It stays shown until hidden, as on the grid; the Report's derived list holds it |
| A partner's categories in the hidden set | The Overview honours them as the grid does; the Report never counted a partner's and carries that part over untouched |
| A look's categories on a Report in a filter group (an unlinked Overview's switch, a digest's tap) | A pick: the owner's filter takes them, so every page of the group shows them (D30). Before any category is known they are shown and owed, and written once the catalogue arrives; a Report closed before that leaves the group as it was. Not taken: the look for the visit only — the Report would show one list and its group another |
| A look whose list names only categories that no longer exist, on a linked Report | It ticks none of mine, so the group hides every category of mine, as the Report counts none; the filter badge says so and the Filters sheet undoes it. Not taken: leaving the group alone — the Report and its group would disagree |
| A pick on a Report in a filter group whose fold fails | The group keeps the pick, written before the fold: the Calendar shows it and the Report's next fold tries it again. Unlinked, such a pick is not stored. A pick that could not be written either — the store failed, no category is known — is undone with the fold: nothing holds it. Not taken: writing the group after the fold lands — the fold would count a list the group does not hold, in the picker's spelling rather than the stored one's |
| A Report in a filter group while no category is known | It counts by its own stored list, as it would unlinked, until a derive lands. Not taken: every category — figures for categories the group hides |
| The catalogue is not published at the Overview's first read | The old allowlist is held and converted when the catalogue arrives |
| The Overview's row is written by a linked page while it still holds its old list | The row wins: the old list converts only while its row is absent, so a return that finds a row drops the list unconverted. A pick held in the same window still wins over the row |
| No category is known yet and the stored filter hides some | No list is claimed: nothing is in use, the options and the saved views wait, the switch hands the Report no look; the catalogue's arrival puts all of it right |
| An old list converted while a partner's category is hidden on this phone | It is not hidden, and shows once the phone shows it: a conversion speaks of the categories known then, as a pick on the grid's sheet does (D9). Not taken: carrying ids the catalogue does not hold |
| An old "all of mine" converted while unpaired | Nothing is hidden; a partner's categories that arrive later show, as a category made later does (D9). Converted while one of theirs is listed, theirs are hidden |
| A hidden set whose ids no category holds here (the pair ended) | The badge counts it, as the Calendar's does, and nothing is hidden; §9 |
| Every category of mine hidden while a partner's is shown | The switch hands a Report that counts nothing. Before the hidden set the same state handed the partner's part, which the Report read as every category of mine |
| A filter changed while a return still waits for an earlier write | The change stands and is what the row ends up holding |
| A filter the Overview still owes, then a link edit puts it in the Calendar's group | Paid at the return into the Calendar's row, Missed only with it: the last pick wins over the Start-with pick, as the Report's owed list does, and the Overview keeps what it showed. The plan read the stored rows, which never held it (§4.6). Not taken: dropping an owed filter at a join — a pick the user saw applied would vanish because its store had failed |
| A filter row is written while its page is covered (a linked page's pick, a second Overview, a link edit) | The page reads the owner's row at its next open or return; no second copy can disagree. Nothing else writes one under an open page: settings rows are not synced, and a restore runs only on the welcome page |
| An older build renames a saved view | The view loses the other axes and keeps its categories (D29) |
| Hide ended on a linked Overview | Ended events leave the year's list too: the filter is one (D17) |

## 5. Behaviour

**Must not change**

1. With no link stored, the Calendar, the Report and Checks behave and draw exactly as today; their suites and goldens pass unchanged. The Overview changes only as D6, D9, D27 and D28 say.
2. `calendar_grid_filters`: its format, `CalendarGridFilters.encode` / `decode` (no new field), the Calendar's `_applyFilters` funnel, the restore-once rule and `_replayOnto`.
3. `calendar_overview_categories` is never deleted or rewritten; `calendar_overview_mode`, `_period`, `_order`, `_rows` and the two layer keys keep their meaning and their persistence rules: a step never persists and never moves `_home`.
4. `overview_views`: every existing key's name and meaning, the 50 cap, the CRDT block, backup and `syncSchemaVersion`. No Drift schema change anywhere in this feature.
5. Digests: `DigestPlanner`, `EventDigests`, `OverviewLook`'s shape and the tap's landing (List mode, the span, the list, the period key left alone).
6. The Report: every figure; `CalendarReportBuilder` and `CalendarReportService` gain no seam; `calendar_report_period` and `calendar_report_categories`; the unlinked switch from the Overview (report record D35, D36.8).
7. Checks: every figure, a check's own categories, `calendar_checks_scale`, `CalendarChecksBloc` as the one writer.
8. `CalendarBloc`: `eventsForDay` stays pure and memoised, `_invalidateDayCache` in the emit's turn, no eleventh awaited service, `ChangeCalendarFilters` as it is.
9. The Overview: `AgendaMonthStore` resolves on navigation and never in build, the query is a post-filter, one row geometry per kind, the back ladder, Year tiles ignore Missed only (D16a).
10. Filters are render-time only: a filtered event still occurs, exports and counts.
11. A partner's rows: the denylist decides by `drawnIdOf`; nothing of theirs reaches a figure.
12. The guide — hub, topic pages, practice calendar, `CalendarFilterSheet.show(sandbox: true)` — neither configures nor follows a link.
13. The Upcoming panel's filters and the day list sheet.
14. No semantics id is renamed; `overview-options-open` and `overview-views-open` stay.
15. `NavDestinationKind`, `CalendarViewPage`: appended, never reordered.

**Deliberately changes**

- The Overview's filter: the full sheet, the Calendar's rule for a category made later, Categories and Missed only out of the options sheet.
- A part two linked pages share is no longer handed over by the Overview → Report switch (D26); `ReportLook`'s two fields become optional for it.
- The four pages' settings statements read the links key; the Overview's and the Report's read the two filter keys as well.
- One state of the unlinked switch: with every category of mine hidden and a partner's shown, the Report opens counting nothing, where it counted every category of mine (§4.8).

## 6. Facts from the tree (re-grep before editing)

- Calendar filters: the funnel `lib/pages/calendar_page/settings_and_filters.dart:126` (`_applyFilters`), restore `:20–88`, `_replayOnto` `:142`, persist `:170`; the bloc's copy `lib/bloc/calendar/calendar_bloc/state.dart:97`, handler `loading.dart:300`; `_visibleEvents` `day_cache.dart:86`; the model `lib/models/calendar_grid_filters.dart:55` (`apply` `:266`, `allows` `:196`, `lens` `:154`, `encode` `:338`, `decode` `:367`, the category test by drawn id `:227`); settings `lib/services/settings_service/calendar_page.dart:226`, `:263`.
- Calendar period: state `lib/bloc/calendar/calendar_state.dart:23`; events `calendar_event.dart:74` (`SelectCalendarDay`), `:93` (`ChangeFocusedDay`); `lib/pages/calendar_page/table.dart:125`, `:133` (`_goToToday`), `:494` (`onPageChanged`); `didPopNext` `lib/pages/calendar_page.dart:253`; the occurrence request `lib/pages/calendar_page/notices.dart:128`. Nothing of it is stored.
- Filters sheet: `lib/widgets/calendar_filter_sheet.dart:53`, `show` `:88` (a draft in, a draft out, no bloc); presets `lib/widgets/filter_preset_sheet.dart:59`, `lib/services/filter_preset_service.dart:180` (`matching`); chips `lib/widgets/calendar_filter_chips.dart:18`; words `lib/utils/calendar_filter_summary.dart:43`.
- Overview: parts under `lib/pages/calendar_overview_page/`; state `state.dart:45` (`_categoryIds`), `:63–80`; load `loading.dart:24`; return `data.dart:24` (`_resumeUncovered`, which reads back no mode, period or list on purpose); scan `data.dart:304`; year spans `data.dart:232`; options `controls.dart:213–253`; categories `controls.dart:278`; views `controls.dart:291–329`; the look `controls.dart:339–407`; period `controls.dart:44–202`; years `navigation.dart:66–92`; the bar `chrome.dart:15–62`; the switch `lib/pages/calendar_overview_page.dart:259–277`; `didPopNext` `:244`. Other readers of `_categoryIds`: `chrome.dart:21`, `data.dart:484`, `queries.dart:23`, `row_actions.dart:106`.
- Allowlist: `lib/utils/category_allowlist.dart:36` (`admits` `:65`, `filtersNothing` `:97`, `ticks` `:118`, `fromPicker` `:220`, `forReport` `:293`); the scan's filters `lib/utils/event_agenda.dart:417`.
- Overview settings: `lib/services/settings_service/overview_and_report.dart:3` (keys), `:104` (read), `:167–310` (writes). Views: `lib/models/overview_view.dart:105` (`matches`), `:150` (`toJson`), `:199` (`fromJson`); `lib/services/overview_view_service.dart:207`.
- Report: `lib/bloc/calendar_report/calendar_report_bloc.dart:184–277` (events, `_open`, the look), `:309` (`_step`); events `calendar_report_event.dart:19–93`; `lib/models/report_look.dart:8`; the page `lib/pages/calendar_report_page.dart:271` (`didPopNext`), `:319`, `:386`, `:760`.
- Checks: `lib/bloc/calendar_checks/calendar_checks_bloc.dart:204–242`; `lib/utils/calendar_check_periods.dart:378–395`; the page `lib/pages/calendar_checks_page.dart:218` (`didPopNext`), `:500–526`.
- Switching: `lib/services/app_navigator.dart:1054–1129` (`switchCalendarView` collapses onto a calendar view beneath, else pushes: pages stay alive under one another), `:1255` and `:1331` (the pending looks); the enum `lib/widgets/calendar_header_menus.dart:14`.
- Settings: `lib/pages/calendar_settings_page.dart:231`, `:251`, `:678` (`_reportEntry`); `lib/pages/calendar_report_settings_page.dart:30`; `lib/services/app_navigator.dart:897`; `lib/services/settings_service.dart:167` (`reset`); the facade precedent `lib/constants/fasting_calendar.dart:181–222`.
- Suites that pin today: `test/widgets/calendar_overview_page_test.dart`, `test/goldens/overview_page_golden_test.dart`, `test/widgets/overview_view_sheet_test.dart`, `test/models/overview_view_test.dart`, `test/services/calendar_overview_settings_test.dart`, `test/widgets/app_navigator_digest_tap_test.dart`, and the report's, the checks' and the filter sheet's own.

Retired in S4b with their controls: the ids `overview-categories` and `overview-missed-only` (§10.7), and on the guide's stage `try-screen-overview-options`, whose place `try-screen-overview-filter` takes as the bar's does. Nothing else is, and no widget and no constant exists twice after this.

## 7. Slices

| # | Slice | Reads | Run by |
| --- | --- | --- | --- |
| S1 | The model, the codec, the settings key and its getter and setter, `CalendarLinks`, `LinkedDateFollower` with D21's rule, the reset wiring; unit suites. No UI | §4.1–§4.3, §4.8 | implementer, reviewer |
| S2 | The period link on the four pages and D26's period half; a suite per page driving the facade | §4.3, §4.8 | implementer, reviewer |
| S3 | Linked views page and the link sheet, the entry, the ARBs, the ids, their suites. The sheet's Start-with rows read the plan and Save stores through it (S5b ran ahead), the page dispatching a changed grid filter. Period links work on a phone from here; a filter link shows on the Overview only after S5c | §4.6, §4.7 | designer, implementer, reviewer, design-reviewer |
| S4a | The Overview's filter as data: the new key and the first read, `apply`, the two conversions, saved views, the looks | §4.4 (conversions), §4.5 | implementer, reviewer |
| S4b | The Overview's Filters sheet scope, its bar and options sheet, saved filters on the Overview. Built in two runs: the sheet's scope with saved filters in it, then the page — the bar, the ⋮ entry, List options and Missed only's move into the filter (D34) | §4.5, §4.7; subsystems § Grid filters and presets | designer, implementer, reviewer, design-reviewer |
| S5a | The filter link on the Report: owners, the merged write, the Report's derived list, D26's categories half. Needs no control, so it does not wait for S3 or S4b | §4.2, §4.4, §4.8 | implementer, reviewer |
| S5b | The link edit's plan: the pure planner, the one settings write that keeps D19 and D10, the sheet's one settings read. Needs no control either | §4.2, §4.4, §4.6, §4.8 | implementer, reviewer |
| S5c | The filter link on the Overview in the Calendar's group. After S4b: Missed only has to live in the filter first | §4.4, §4.8 | implementer, reviewer |
| S6 | The title menu's linked rows on the four pages (§10.4); no mark | §4.7 | designer (with S3's run), implementer, reviewer, design-reviewer |
| S7 | Device pass (the calendar suite and new linked-views flows), the feature doc's addendum, the skill's rule lines and references, the pull request | §8 | qa-runner, docs-writer |

**Sessions** (planned with the owner, 2026-12-19): five. Four is the floor, by folding the fifth into the fourth; S4a is never paired, since it changes how the Overview narrows its events and that page, its saved views and the digest taps are where a regression is likeliest.

| Session | Slices | At its end |
| --- | --- | --- |
| 1 | S1, S2, then both designer passes, one after the other (S3 with S6; S4b) | Period links work under tests; both passes' lettered defaults are with the owner, so no later session waits on him |
| 2 | S3, S6 | Linked views page, the link sheet and the title menu's linked rows; period links work on a phone |
| 3 | S4a | The Overview filters on every axis as data; saved views and the looks converted |
| 4 | S4b, S5 (S5a and S5b ran ahead, with session 3: neither has a look to wait for) | The Overview's Filters sheet and bar; filter links work |
| 5 | S7 | Device pass, the reviews answered, docs, the pull request |

## 8. Definition of done

1. No link stored: the Calendar's, the Report's and Checks' suites and goldens pass unchanged.
2. Calendar ⇄ Overview, both parts: a filter set on either shows on the other after a switch in either direction and after a restart; March 2027 on the Calendar is 2027 on the Overview; a year scrolled on the Overview is that year's same month on the Calendar.
3. Every row of §4.8 has a test that names it.
4. A link made, edited and removed changes what no page shows, except by the Start-with pick.
5. A saved view made before this build applies to the same rows as before; one made now round-trips its axes.
6. A digest's tap lands as before on an unlinked Overview.
7. Every new control is a 48 dp target (a menu row takes the app's menu row height, `FormMetrics.menuRowHeight`) reachable one-handed at 360 dp; light and dark; en, de and ro; scale 1.3 and 2.0 with nothing clipped — the Overview's bar title included.
8. The link sheet asks before a dirty leave on ✕, back, the barrier and drag; nothing moves under the finger.
9. Every string is in the three ARBs and `untranslated.txt` is empty; every flow target has a `SemanticsIds` entry.
10. `qa pass calendar` is green with the new flows.

## 9. Deferred

- A guide topic for links (the guide is untouched, §5.12).
- A removable chip strip on the Overview; the badge is the signal for now.
- Pausing a link from the page (D7's second option); a switch per link (D15).
- Checks narrowing by linked categories (D5's second option).
- The same span on every page (D4), Also show travelling (D12), the date kept across restarts (D20).
- A payload version for saved views (D29).
- At text scale 2.0 the filter badge covers most of the funnel, on the Calendar's bar as before and so on the Overview's (S; seen on the emulator at de 2.0, 2026-12-20). A badge that keeps the glyph visible is one change to both bars at once, and it changes the Calendar's bar, which §5.1 keeps.
- A hidden set whose ids no category holds here still counts on the filter badge, on the Calendar as before and so on the Overview (§4.8). Counting only ids the catalogue holds would change the Calendar's badge, which §5.1 keeps; if wanted, it is one change to `CalendarGridFilters.activeCount`'s readers on both pages at once, and to the link edit's preset, which counts a side as filtering the same way (§4.6).

## 10. The look

Specified by the `designer` on 2026-12-19 from real-font renders (light and dark, en / de / ro, scale 1.0 / 1.3 / 2.0), before the build. The lettered rows are its defaults, the owner's to overturn in one line each. **He answered on 2026-12-20**: "I don't like another icon, I would feel as if the calendar UI is too clumped up, let's keep it minimalist, no icon" — so A's mark is not drawn and Q's fill is not taken; the other twenty stand. Every value is an existing `FormMetrics` / `RowMetrics` name unless it is called new; tolerance ±1 dp.

### 10.1 Decisions of the look, pass A (S3, S6)

| # | Decision | Not taken |
| --- | --- | --- |
| A | **No mark**: the four bars are the same linked or not. (owner, 2026-12-20) | The mark inside the page title, after the name and before the ▾, the designer's default; beside each shared control: two places per page, a new 48 dp target inside template-measured navs |
| B | Falls with A: no glyph is drawn on a bar. | `Icons.link_rounded`, 18 dp, `onSurfaceVariant` |
| C | The title's own menu says it: a page sharing a part carries a caption, and a Linked views row ends the pages. It stands without the mark (the lead's reading of "no icon", the owner's to overturn): the menu is drawn only on a tap, and it is the one place a linked page explains a filter or a period that moved by itself. | Nothing on a linked page at all; a separate 48 dp button with a sheet of its own |
| D | The menu's Linked views row exists only while the page is linked. | Always there: it would change today's menu |
| E | A link is named with words, "Calendar and Overview". | A ⇄ between the names: a text arrow risks Android's fallback fonts |
| F | The two pages are picked as four check rows; a row that cannot be picked is disabled and the caption under the group says why. | Two menu rows "Link … with …": four taps, the reasons hidden in menus |
| G | A new link starts with both parts ticked. | Neither ticked |
| H | The sheet is fixed at `FormMetrics.sheetHeightFactor`; the Start-with rows appear below the finger and nothing scrolls to them, the preset making an unseen pick safe. | A content-tall sheet, whose header would rise; an automatic scroll |
| I | With six links, Add link is disabled and its second line says why. | The reason in the intro's place |
| J | Remove link asks first. | Removing at once with an undo snackbar |
| K | The parts are headed "Share" / "Gemeinsam" / "În comun". | "Teilen" / "Partajează", cloud sharing's words |
| L | Every link row leads with the link glyph in `primary`. | No glyph |
| M | When both sides filter, Start with is preset to the side holding the Calendar, otherwise the Overview's: the future owner. | The side picked first |
| N | An edit that changed nothing: Save stays enabled and returns nothing, as the digest editor does. | Save disabled until something changes |

### 10.2 Linked views page (S3)

- Route: `Scaffold` on `pageGround`, `SettingsAppBar(title: linkedViewsTitle, identifier: settingsBarLinkedViews)`, `SafeArea(top: false)`, a spinner while loading — `CalendarReportSettingsPage`'s shape.
- Body: `SettingsSectionList(query: SettingsQuery.empty)` with one section: icon `link_rounded`, title `linkedViewsSection`, no `id` (it does not fold).
- Intro: `Padding(FormMetrics.settingsRowPadding.copyWith(bottom: FormMetrics.settingsRowVerticalPadding), Text(linkedViewsIntro))` in the kit's caption role. The kit draws an `intro:` with no inset; the fasting and sharing pages pad theirs this way.
- Link row: `SettingsEntry(title: linkPair(a, b), description: parts, identifier: linkedViewsLink('a-b'))` built as `ListTile(leading: Icon(link_rounded, primary), title, subtitle, trailing: Icon(chevron_right_rounded))`, its tap opening the sheet for editing. Rows in enum-pair order. 62 dp at 1.0, 73 at 1.3, 140 at de 2.0 where the names wrap.
- Add link: `SettingsEntry(title: linkedViewsAdd, identifier: linkedViewsAdd)` as a `ListTile` — a `FormActionRow` would put its label 4 dp left of the kit's titles. Leading `Icon(add_rounded, primary)`, title `primary` w500, 48 dp. With six links: `enabled: false` and the subtitle `linkedViewsAllLinked` set to `onSurfaceVariant`, so the reason stays at full strength (62 dp).
- Empty: the intro over Add link, nothing else.
- The entry on Calendar settings: a `SettingsEntry` after `_reportEntry` — title `linkedViewsTitle`, description `linkedViewsDescription`, keywords (the part names and "link"), identifier `calendarSettingsLinkedViewsOpen`, `_reportEntry`'s `ListTile` shape with `Icons.link_rounded`.

### 10.3 Link sheet (S3)

- Shape, `DigestEditorSheet`'s: `showModalBottomSheet(isScrollControlled, enableDrag: false, showDragHandle: false, transparent, elevation 0)` → `FormSheetSemanticsRefresh` → `FractionallySizedBox(heightFactor: FormMetrics.sheetHeightFactor)` → `FormSheetFrame`. Body: `Expanded(hairline.watch(Semantics(identifier: linkSheetBody, SingleChildScrollView(padding: LTRB(groupInset, bodyTop, groupInset, bodyBottom + max(viewInsets, viewPadding))))))`. The sheet joins `sheet_bottom_clearance_test.dart`.
- Header: `FormSheetHeader` — ✕ (`close_rounded`, tooltip `cancel`, `linkSheetClose`), title `linkSheetNew` or `linkSheetEdit`, `stackTitleAtLargeText: true`, `trailingInset: headerActionInset`, trailing `FormHeaderTextButton(save, identifier: linkSheetSave)`. Save's `onPressed` is null until two pages and one effective part are picked and the category load has settled — so Save never waits: it takes the link and the plan in one turn and pops once (not taken: Save enabled at once and awaiting the load, where two taps popped twice and a leave raced it) — and its `semanticsHint` names what it waits for (`linkSheetPickTwo`, `linkSheetPickOne`, `linkSheetPickPart`). ✕, back, the barrier and drag reach one `_leave()`, which asks (`AppDialogs.confirmDiscard`) only when the draft differs visibly from its start: pages, parts, and the Start-with pick while its rows are shown and the checked side is not the preset.
- A new link, top to bottom:
  1. `FormSectionLabel(linkSheetPages)`.
  2. `FormRowGroup(trailingGap: false)` of four `FormCheckRow`s with the view menu's glyphs (`calendar_month_rounded`, `grid_view_rounded`, `bar_chart_rounded`, `fact_check_rounded`), identifier `linkSheetPage(name)`. A row is disabled when two others are ticked, or one page is ticked and this pair is already linked, or nothing is ticked and this page is linked with all three others. A ticked row is never disabled.
  3. A `FormCaptionSlot` over every pages caption a draft can produce (an "already linked" list holds two pages at most, a "linked with every page" list two), its child `Semantics(identifier: linkSheetPagesCaption)` around `FormCaption(padding: groupCaptionPadding)`. Nothing ticked: `linkSheetPickTwo`, or `linkSheetLinkedWithAll(pages)` when a row is disabled. One ticked: `linkSheetPickOne`, or `linkSheetAlreadyLinked(page, pages)` when a row is disabled. Two: `linkSheetTwoPages`.
  4. `SizedBox(RowMetrics.groupGap)`.
- Editing replaces 1–4 with `FormRowGroup([FormReadTitleRow(leading: FormGlyph(link_rounded), title: linkPair)])`, identifier `linkSheetPair`.
- Both modes continue:
  5. `FormSectionLabel(linkSheetShare)`.
  6. `FormRowGroup(trailingGap: false)` of two `FormCheckRow`s. Filters (`filter_alt_outlined`, `linkSheetShareFilters`) is disabled and drawn unticked while Checks is picked; the draft keeps the wish, so unticking Checks brings it back, and Save never writes Filters with Checks. A row that cannot be ticked, here or among the pages, says why on its own node as a semantics hint — its caption's reason — since the caption is read only after the group. Period: `date_range_outlined`, `linkSheetSharePeriod`.
  7. A `FormCaptionSlot` (`linkSheetShareCaption`), always present, sized to its longest candidate a draft can produce — with Checks a side no joined page shares filters (44 dp at en 1.0, 188 dp at de 2.0 as built: the longest such caption, Checks' sentence with two joined pages, runs to two lines at 360, which the designer's 26 and 116 could not hold). Fewer than two pages: `linkSheetBothWays`. No part ticked: `linkSheetPickPart`; with Checks a side, `linkSheetChecksPeriodOnly` instead, Save's hint then too, so the words never point at a row that cannot be ticked. Otherwise `linkSheetChecksPeriodOnly` and a space when Checks is a side, then `linkSheetNoOtherPage` or `linkSheetAlsoJoins(list)` — the list is `linkSheetJoinedPage(page, inlineParts)` joined with ", " over the pages that would share a part through the chain without being one of the two.
  8. Only when Filters is effective and saving would join sides whose filters differ (D10): `SizedBox(groupGap)`, `FormSectionLabel(linkSheetStartWith)`, `FormRowGroup(trailingGap: false)` of two `FormCheckRow(exclusive: true)`, 62 dp, no glyph, identifier `linkSheetStartWith(ownerPage)`. A row's label names its side (one page, or its pages joined with ", " and `linkPair` for the last two); its caption is `calendar_filter_summary`'s words or `linkSheetNoFilters`. The side holding the first page in enum order comes first; the preset is the side that filters, and M when both do. A change of the pages or the parts clears the pick: it does not outlive the question it answered.
  9. Only when editing: `SizedBox(groupGap)`, then `FormRowGroup(trailingGap: false, [FormActionRow(glyph: link_off_rounded, label: linkSheetRemove, destructive: true, identifier: linkSheetRemove)])`. Its tap blurs, then `AppDialogs.confirm(title: linkRemoveConfirmTitle, content: linkRemoveConfirmBody(pair), confirmText: l10n.remove, isDestructive: true, icon: link_off_rounded, confirmIdentifier: linkSheetRemoveConfirm)`; a yes pops the sheet with a removed result.
- Fit: every state fits unscrolled at en 1.0 (body 647.6 dp). At de 2.0 the header stacks (body 588.6 dp) and the body scrolls, Save staying in the header. Check rows 48 dp, Start-with rows 62 dp.

### 10.4 The title's menu on a linked page (S6)

- No mark (A): `CalendarViewMenu`'s title row is today's tree and today's semantics, linked or not — no glyph, no new static, no `value`. Only the open menu differs.
- Input: a new optional `links` parameter (the linked pages and their parts). Null or empty builds today's tree; the guide never passes it.
- The menu: a page sharing a part with this one, through its filter or its period group, gets `caption: calendarViewLinkedCaption(parts)`; the current page's row gets none. After the pages come a `PopupMenuDivider(AppTheme.menuDividerHeight)` and `_LinkedViewsChoice` — `FormMenuItemRow(identifier: calendarViewLinkedViews, icon: link_rounded, label: linkedViewsTitle)` — which opens Linked views. On the Calendar the order is pages, Linked views, the formats group. Caption rows grow per `FormMetrics.menuCaptionRowVerticalPadding`.
- Room: the title is as wide as today on every page. The Overview's bar still holds three actions, for §10.6's reason. The Linked views row is a menu row, `FormMetrics.menuRowHeight` tall. With every page linked the Calendar's eight rows pass 780 dp at de and ro 2.0 and the menu scrolls, its last row reachable.

### 10.5 Words and ids of pass A

Reused: `save`, `cancel`, `remove`, the four page names. A string that names a page takes the page's own key or matches its value.

| Key | en | de | ro |
| --- | --- | --- | --- |
| `linkedViewsTitle` | Linked views | Verknüpfte Ansichten | Vizualizări legate |
| `linkedViewsDescription` | Shared filters or period for calendar pages | Gemeinsame Filter oder Zeitraum für Kalenderseiten | Filtre sau perioadă comune pentru paginile calendarului |
| `linkedViewsSection` | Links | Verknüpfungen | Legături |
| `linkedViewsIntro` | Linked pages share their filters, their period or both. A change on either page shows on the other. | Verknüpfte Seiten haben dieselben Filter, denselben Zeitraum oder beides. Eine Änderung auf einer Seite zeigt sich auf der anderen. | Paginile legate au în comun filtrele, perioada sau ambele. O schimbare pe o pagină se vede și pe cealaltă. |
| `linkPair(first, second)` | {first} and {second} | {first} und {second} | {first} și {second} |
| `linkPartFilters` | Filters | Filter | Filtre |
| `linkPartPeriod` | Period | Zeitraum | Perioadă |
| `linkPartsBoth` | Filters · Period | Filter · Zeitraum | Filtre · Perioadă |
| `linkPartFiltersInline` | filters | Filter | filtre |
| `linkPartPeriodInline` | period | Zeitraum | perioadă |
| `linkPartsBothInline` | filters and period | Filter und Zeitraum | filtre și perioadă |
| `linkedViewsAdd` | Add link | Verknüpfung hinzufügen | Adaugă o legătură |
| `linkedViewsAllLinked` | Every pair of pages is linked. | Alle Seitenpaare sind verknüpft. | Toate perechile de pagini sunt legate. |
| `linkSheetNew` | New link | Neue Verknüpfung | Legătură nouă |
| `linkSheetEdit` | Edit link | Verknüpfung bearbeiten | Editează legătura |
| `linkSheetPages` | Pages | Seiten | Pagini |
| `linkSheetPickTwo` | Pick two pages. | Wähle zwei Seiten. | Alege două pagini. |
| `linkSheetPickOne` | Pick one more page. | Wähle noch eine Seite. | Mai alege o pagină. |
| `linkSheetPickPart` | Tick Filters or Period. | Wähle Filter oder Zeitraum. | Bifează Filtre sau Perioadă. |
| `linkSheetAlreadyLinked(page, pages)` | Linked with {page} already: {pages}. | Schon mit {page} verknüpft: {pages}. | Deja legate cu {page}: {pages}. |
| `linkSheetLinkedWithAll(pages)` | Linked with every page already: {pages}. | Schon mit allen Seiten verknüpft: {pages}. | Deja legate cu toate paginile: {pages}. |
| `linkSheetTwoPages` | A link joins two pages. | Eine Verknüpfung verbindet zwei Seiten. | O legătură unește două pagini. |
| `linkSheetShare` | Share | Gemeinsam | În comun |
| `linkSheetBothWays` | A change on either page shows on the other. | Eine Änderung auf einer Seite zeigt sich auf der anderen. | O schimbare pe o pagină se vede și pe cealaltă. |
| `linkSheetChecksPeriodOnly` | Checks shares the period only. | Checks hat nur den Zeitraum gemeinsam. | Verificări are în comun doar perioada. |
| `linkSheetNoOtherPage` | No other page joins. | Keine weitere Seite kommt dazu. | Nicio altă pagină nu se alătură. |
| `linkSheetAlsoJoins(pages)` | Also joins {pages}. | Verbindet auch {pages}. | Leagă și {pages}. |
| `linkSheetJoinedPage(page, parts)` | {page} ({parts}) | {page} ({parts}) | {page} ({parts}) |
| `linkSheetStartWith` | Start with the filters of | Filter übernehmen von | Preia filtrele de la |
| `linkSheetNoFilters` | No filters | Keine Filter | Fără filtre |
| `linkSheetRemove` | Remove link | Verknüpfung entfernen | Elimină legătura |
| `linkRemoveConfirmTitle` | Remove this link? | Diese Verknüpfung entfernen? | Elimini această legătură? |
| `linkRemoveConfirmBody(pair)` | {pair} stop sharing. Each page keeps what it shows now. | {pair} sind nicht mehr verknüpft. Jede Seite behält, was sie gerade zeigt. | {pair} nu mai sunt legate. Fiecare pagină păstrează ce arată acum. |
| `calendarViewLinkedCaption(parts)` | Linked · {parts} | Verknüpft · {parts} | Legată · {parts} |
| `linkedViewsSaveFailed` | Couldn't save the links | Verknüpfungen konnten nicht gespeichert werden | Legăturile nu au putut fi salvate |

`SemanticsIds`, new: `calendarSettingsLinkedViewsOpen` (`calendar-settings-linked-views-open`), `settingsBarLinkedViews` (`settings-bar-linked-views`), `linkedViewsAdd` (`linked-views-add`), `linkedViewsLink(pair)` (`linked-views-link-<a>-<b>`, enum order), `linkSheetClose`, `linkSheetSave`, `linkSheetBody`, `linkSheetPage(page)` (`link-sheet-page-<page>`), `linkSheetPair`, `linkSheetPagesCaption`, `linkSheetShareFilters`, `linkSheetSharePeriod`, `linkSheetShareCaption`, `linkSheetStartWith(page)` (`link-sheet-start-with-<owner page of the side>`), `linkSheetRemove`, `linkSheetRemoveConfirm`, `calendarViewLinkedViews` (`calendar-view-linked-views`).

For the `design-reviewer` after the build: each of the four bars on a linked page pixel-identical to the committed goldens; the title's menu open on a linked page over en / de / ro × 1.0 / 1.3 / 2.0, light and dark; the page in its three states; every sheet state at de 2.0 dark, with the three the designer did not draw (one page ticked with an already-linked page disabled, the Remove confirm, the Calendar's menu with the formats group under the Linked views row); the sheet's clearance with 3-button navigation. Device-only: ro diacritics and "·" in Roboto on the phone.

### 10.6 Decisions of the look, pass B (S4b)

Lettered on from pass A's, so one letter names one decision. The designer also found that four bar actions cut even an unmarked title at en 2.0, de 1.3 and de 2.0 — P's reason, which stands without the mark — and that `Icons.link_rounded` is `CalendarFilterSummary.linkedNoteIcon` as well, the "Linked note" trait's glyph in the Filters sheet and the chips: it now leads only the Linked views rows (L, the settings entry, the menu's row) and is on no bar.

| # | Decision | Not taken |
| --- | --- | --- |
| O | The Overview's bar is [Saved views] [Filter] [⋮], the Calendar's order and slots, so the funnel sits at the same x on both pages. | [Filter] [Saved views] [⋮], today's slot for Saved views |
| P | List options becomes the first entry of the Overview's ⋮ menu, a divider under it, and stays the sheet behind `overview-options-open`. | A fourth bar action: the title is cut. A tune button on the chip row: it wraps at de 2.0 and the guide's card shares the row. Saved views inside ⋮: it would lose its state |
| Q | **The Saved views glyph stays as it is**, a shown view not visible on it: the fill changed an unlinked Overview and needed the owner's yes, and his answer of 2026-12-20 was to keep the bars as they are. | Filling the glyph while a view is shown (`isSelected` draws nothing on a bar button) |
| R | In Year mode the Filters sheet says nothing about Missed only and keeps it enabled; only the badge leaves it out. On a linked page it may be set for the Calendar. | Disabling it in Year mode, as today's switch is; a caption saying the tiles ignore it |
| S | The filter badge is the Calendar's, with no text-scale clamp. | Clamping both at `AppBarMetrics.actionMaxTextScale`: it changes the Calendar's pixels and belongs app-wide |
| T | A saved filter that narrows nothing stays enabled on the Overview, is never drawn selected, and narrows nothing when picked. | Drawing it disabled in scope |
| U | Saved filters' subtitles stay whole in scope, the Also show facets included. | Trimming them to the narrowing axes |
| V | The two "saved" things are told apart by words and place: Saved views on the bar with the double bookmark, Saved filters only inside the Filters sheet with the single one. | A new glyph for views |

### 10.7 The Overview's bar, List options and the scoped Filters sheet (S4b)

- Bar actions: today [tune] [bookmarks] [⋮], now [Saved views] [Filter] [⋮]. At 360 dp three actions start at x = 216; the title — 22 dp narrower than the marked one the designer measured to end at 190.9 at de 2.0 — is whole at every scale in en, de and ro.
- Filter button, the Calendar's: `IconButton(iconSize: AppBarMetrics.glyphSize, isSelected: n > 0, icon: ExcludeSemantics(Badge.count(count: n, isLabelVisible: n > 0, child: Icon(n > 0 ? filter_alt_rounded : filter_alt_outlined))))`, tooltip `filterOverview`, inside `AutomationId(SemanticsIds.overviewFilterOpen)`. It opens `CalendarFilterSheet.show(..., scope: CalendarFilterScope.overview)`. Spoken by its tooltip; the count stays out of the node, as on the Calendar.
- n is the count of active narrowing axes — the hidden set, priorities, eventType, timing and the seven traits, one each — as a getter `CalendarGridFilters.narrowingCount` (no field: `encode` / `decode` untouched), Missed only subtracted in Year mode in `chrome.dart`. Never `activeCount`, which counts the layer axes.
- Saved views button: as today — glyph, `isSelected`, id and tooltip (Q); only its slot moves (O).
- `CalendarOverflowMenu` gains an optional `VoidCallback? onListOptions`. Non-null: `FormMenuItemRow(icon: tune_rounded, label: l10n.overviewListOptions, identifier: SemanticsIds.overviewOptionsOpen)` first, then `PopupMenuDivider(height: AppTheme.menuDividerHeight)`. Null: today's menu. Only the Overview passes it.
- List options sheet: Group [Order, Rows] · `FormSectionLabel(calendarFilterSectionAlsoShow)` · Group `trailingGap: false` [Holidays, Fasting]; 334 dp at en 1.0, 488 at de 2.0, 356 at ro 1.3, each before the system's bottom inset. Still a live-apply sub-sheet with ✕ and an empty trailing slot, titled "List options". `categoryIds`, `onCategoriesChanged` and `partnerLook` leave it; a `bool missedOnly`, the filter's value, keeps today's dimming (`layersMuted = missedOnly && mode != year`). Order and Rows stay inert outside List mode.
- Filters sheet: `CalendarFilterScope { calendar, overview }`, default `calendar`. `overview` omits the Also show label and its group (Holidays, Fasting, Money, All events in the day panel) and draws nothing else differently; the gap closes itself, the Events group's trailing gap being the one Also show had above Reset. 632 dp at en 1.0 with no saved filter and 665 with a chip row — no scroll in the 717.6 clamp — 721 at ro 1.3, 1073 at de 2.0.
- Saved filters in scope: a chip is selected when the preset's narrowing axes equal the draft's and are not empty. The Saved filter row names the first preset matching on narrowing axes, else "None" — "None" too while the draft narrows nothing, as T has it. Update needs a base, a draft that narrows, and narrowing that differs from the base's; it writes the narrowing axes and keeps the base's Also show. Save as new needs a draft that narrows and no matching preset; it stores Also show at its defaults. Reset needs a draft that narrows. Scope matching compares narrowing axes, never the `lens`.
- Retired with their controls, in the same slice: the ids `overview-categories` and `overview-missed-only` and their flow steps. A flow that taps `overview-options-open` taps `calendar-more` first.
- Words: one new key, `filterOverview` — "Filter overview" / "Übersicht filtern" / "Filtrează sumarul". Id: `overviewFilterOpen` (`overview-filter-open`).

For the `design-reviewer` after the build: the bar over en / de / ro × 1.0 / 1.3 / 2.0, light and dark (the title whole, the actions from x = 216, the Saved views glyph as today); the Overview's ⋮ open and the Calendar's unchanged; List options in List and Year mode with Missed only on and off; the scoped sheet at en 1.0 (632 ±1 dp with no saved filter, unscrolled) and de 2.0, a chip matched on narrowing axes only, Update and Save as new in both states; the Calendar's sheet and `show(sandbox: true)` pixel-identical; the badge in Year mode with Missed only alone — none, the funnel outlined.
