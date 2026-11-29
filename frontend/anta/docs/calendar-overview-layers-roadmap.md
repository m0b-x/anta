# Calendar overview — holidays and fasting beside the events (2026-11-29)

**Status: IMPLEMENTED 2026-11-29, uncommitted** — four slices, 53 files (5
new). Gate on the final tree: `dart analyze lib test` clean; the whole suite
`+19593 ~17` (19,513 before); `untranslated.txt` `{}`; the overview
benchmarks inside their bounds; `qa pass calendar -d emulator-5556` 36/36
green in 876 s with the new flow `35_overview_layers`. One review, twelve
findings, §10. Not verified: a 360-wide device, TalkBack's reading of a
tile's holiday count, the late partner-name read on a paired phone (§7.1).
The owner commits; the next session that opens this record corrects this
line from `git log`.

The owner asked on 2026-11-29 whether the Overview could show "the holidays,
fasting and other calendar features — holidays are extremely useful to me",
and for a mock if so. The mock is
<https://claude.ai/artifact/Qq7eNwxca1CeVRhVdu6KZE> (one direction: the options
sheet, List, Month, Year, light and dark). He answered "Okay, implement it!
Use fable 5.2 if you have any open decision": every decision below was taken
by the lead on Fable 5.2 on that delegation, the option not taken named
beside it so he can overturn it.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec (§4.1
storage, §4.2 the shared rows, §4.3 the facts, §4.4 List, §4.5 One per event,
§4.6 Month, §4.7 Year, §4.8 the sheet, §4.9 ids and copy) · §5 Behaviour (§5.1
must not change, §5.2 deliberately changes, §5.3 every case) · §6 Facts from
the tree · §7 Slices (§7.1 as built) · §8 Definition of done · §9 Deferred ·
§10 Review ledger.

## 1. How to run this

A Fable 5.2 session at `high` leads (briefs, the whole-suite gate, the
record); one Opus `implementer` per slice, one `reviewer` over the whole diff
after slice 3, one `qa-runner` for the device pass, `docs-writer` for the
placement in slice 4. Skills: `calendar-events`, `calendar-ui`, `ui-language`,
`l10n`, `flutter-principles`, `verify`; `qa-emulator` for slice 4.

- Read this record **by section**: the slice in §7 names its spec sections.
- An implementer runs only the suites its diff touches, one file at a time,
  in the foreground (`timeout 250 flutter test <file> --reporter
  failures-only`); the whole suite is the lead's, in the seven chunks of the
  Windows machine. Never two `flutter test` runs in one tree.
- No commit; the owner commits. No schema change, no migration, no backup
  version change anywhere in this record.

## 2. Why

The Overview lists events and nothing else. `CalendarOverviewPage` never reads
`PublicHolidays` or `FastingCalendar` (no match for either word under
`lib/pages/calendar_overview_page/`), so 1 January is an empty, disabled day in
Month mode (`build/qa/pass/calendar_20261127_…/…_05_overview_month.png`: "0
entries · Nothing this month") while the calendar page marks it and the
Upcoming panel lists it. The year view — the one place a person scans a whole
year for days off — shows none.

Everything needed is computed already: `PublicHolidays.holidayOn`,
`FastingCalendar.on`, `EventAgenda.fastingRunsInRange`, the day panel's
`FastingSummaryProvider`, the calendar grid's `FastingCalendar.cellStyleForUtcDay`
and `PublicHolidayDayBarProvider`. This is a rendering change behind two
switches, not a data change.

## 3. Decisions

All dated 2026-11-29, taken by the lead on the owner's delegation. A–H are the
mock's lettered questions, the recommended option each.

| # | Decision | Why · the option not taken |
| --- | --- | --- |
| D1 (A) | The two switches live in a second group, "Also show", in the options sheet behind the tune button. | The page keeps its chrome; the sheet already holds everything that shapes what is listed. Not taken: a chip row on the page (48 dp of every visit for something set once). |
| D2 (B) | Holidays default **on**, Fasting default **off**. | Holidays are about sixteen rows a year and are days off; fasting is long and personal, so it is asked for. Not taken: both off (the page as today until asked); both on. |
| D3 (C) | In List a fast is **one row per run** and the weekly rule is never listed: every `FastingRun` whose period is not `FastingPeriod.isWeeklyRule`, on its first marked day inside the listed period. | The weekly Wednesday/Friday days would add about a hundred rows a year; Month mode shows them. Not taken: every fast day a row; a "Fasting rows" menu as Upcoming has. |
| D4 (D) | Fasting is **not drawn in the Year tiles**. | With a tradition on, about half the year's dots would turn violet and bury the events. Not taken: violet on fast days with no event. |
| D5 (E) | A holiday's dot is amber **also over an event's colour**, and is never faded as missed. | The year view is where days off are scanned. Not taken: the event's colour wins and a holiday shows only on free days. |
| D6 (F) | **Counts are events only**, everywhere: the nav's count, the totals line, a month label, a day's read row, a tile's number, the list cap. | The numbers keep the meaning they have and keep agreeing with the Report. Not taken: "Holidays 3" on the totals line. |
| D7 (G) | Under **One per event** the facts are two trailing sections, "Holidays" then "Fasting": one row per holiday (per name) and one per fast (per tradition and period), each with how often it falls in the period and its first–last span. | With This year as the period that is the year's holiday list on one screen, drawn by the fold's own row. Not taken: leaving facts out under One per event. |
| D8 (H) | A **saved view remembers** the two switches, as it remembers Order and Rows; a view saved before reads as D2's defaults. | A view is a look. Not taken: the switches belong to the page and views ignore them. |
| D9 | **Missed only hides both layers** in List and Month — rows, bars, wash and pickable days — and the two switches dim in place there. Year mode, where Missed only is itself inert, follows the switches. | A holiday cannot be missed; a switch that shows on and does nothing is the dead switch D31 of the list record retired. Not taken: listing facts among the missed rows. |
| D10 | **Search narrows the facts** through the Upcoming panel's own grammar: a holiday by its label (and the words "Public holiday" / "Holidays"), a fast by its title, period, regime, tradition, description and keywords. | One grammar; "easter" finds Easter. The two private matchers of `upcoming_agenda_view.dart` are hoisted to one shared file both surfaces call. Not taken: facts ignore the query (they would sit unfiltered above a narrowed list). |
| D11 | The **month grid** marks a holiday with the calendar's holiday bar, **first in the stack**, then the events' bars, then a fasting bar only for a tradition whose look is "bar" — cut at the grid's `maxBars`, no "+N". A fast day wears the calendar grid's own fasting look (`FastingCalendar.cellStyleForUtcDay`: the wash or the bold number). | "The mini grid marks the days the way the calendar page does" (the mock). Holiday first so it is never the bar that is cut. Not taken: a fixed violet wash whatever Fasting settings choose. |
| D12 | A holiday or a fast day is **a day to pick** in Month mode. The picked day lists the day panel's rows: the holiday, then one row per tradition with that day's regime (the weekly rule included), then the events. | Picking a day is how the day's rule is read. Not taken: fast days stay dim and inert. |
| D13 | A fact row is a **read row**: no tap, no trailing button, no ink. It is marked on the entry (`AgendaDayListEntry.dayFactKey`), never inferred from a missing event id. | The drill-down sheets list holidays as their *subject* with a tap that focuses the day; the same shape must stay tappable there. |
| D14 | Day facts come **first in a day's group**, holiday before fasts. A day whose only rows are facts gets its card with an **empty count slot**; a month with only facts gets its label with "0 entries". | The day header stays a count of events (D6); "0 entries" over a holiday reads as an error, an empty slot does not. The month label keeps its count so its geometry never changes. |
| D15 | The Fasting switch is **disabled with its stored value** while no tradition is on (`FastingCalendar.isEnabled`), as the calendar's filter sheet does. | A row that appears between two openings moves everything under it. |
| D16 | The Overview **configures `FastingCalendar`** from the stored settings in its own `_loadSettings`. | Only `calendar_page.dart` called `configure`; an Overview restored at launch, or opened by a digest's tap, would list no fast until the calendar page had been built once. `configure` is a no-op when unchanged. |
| D17 | **Religious feasts get no row now.** The mock's third, dimmed switch is not built. | A control nobody can enable is noise. It joins the group when the feasts layer exists (§9). |
| D18 | A year tile's **spoken label names its holidays** ("Jan 2026, 9 entries, 4 holidays"). | An amber dot alone is colour-only information. |
| D19 | The sheet keeps its title, "List options". | Missed only already reaches Month from it; a rename buys nothing. |
| D20 | The tune button's **badge does not count the layers**. | It is badged "by the restrictions alone … a badge means something is hidden" (`chrome.dart`); a layer adds rows and hides nothing. |

## 4. The spec

Words: a **day fact** is a holiday or a fast listed beside the events — a
property of the day, not an event (`EventAgenda.holidayDaysInRange`'s own
phrase). The **layers** are the two switches. A layer is **live** when its
switch is on, and for fasting a tradition is on, and — in List and Month —
Missed only is off (D9).

### 4.1 Storage

- `OverviewListOptions` gains `showHolidays` (default `true`) and
  `showFasting` (default `false`), in `copyWith` and `props`. Both persist;
  `missedOnly` stays session-only.
- `SettingsKeys.calendarOverviewShowHolidays` =
  `'calendar_overview_show_holidays'`, `calendarOverviewShowFasting` =
  `'calendar_overview_show_fasting'`; `defaultCalendarOverviewShowHolidays =
  true`, `defaultCalendarOverviewShowFasting = false`.
- `getCalendarOverviewSettings` reads both in its one statement
  (`_decodeBool`), and in the same statement the six fasting keys the
  calendar page reads, through the same decoders, returned as
  `fastingTraditions`, `fastingAppearance`, `fastingGreatFasts`,
  `fastingSchedule` (D16). `setCalendarOverviewListOptions` writes the four
  option keys in its one `setValues`.
- `OverviewView`: `toJson` writes `holidays` and `fasting` (bools);
  `fromJson` reads an absent or non-bool `holidays` as `true` and `fasting`
  as `false`; `matches` compares both.

### 4.2 The shared rows (`agenda_day_list.dart`, `agenda_day_list_rows.dart`)

- `AgendaDayListEntry.dayFactKey` (`String?`, default null): `'holiday'` or
  `'fasting:<tradition.name>'` — the `DaySummaryEntry` keys — on a row a
  surface lists **beside** its events. `bool get isDayFact`. The drill-down
  lists (`AgendaListView.holidayDayEntries` / `fastingDayEntries`) leave it
  null.
- `buildAgendaDayListRows`: a day is listed when it has any entry; **counts
  read counted entries only** (`!isDayFact`): the month's missed, the day
  row's missed. `AgendaDayListDayRow.showCount` (default `true`) is `false`
  for a day with no counted entry.
- `AgendaDayListRowBuilder`: `readRow(showCount:)` leaves the value empty when
  false; `entryRow` and the per-event row are **inert** for a fact (no
  `onTap`, no trailing button); `AgendaDayListCategoryRow.countLabel`
  (`String?`) replaces the "N events" trailing when set.
- Geometry: a fact row is an `AgendaDayListEntryRow` with a caption, so it
  takes `AgendaRowExtentKind.entryCaption`; nothing new is measured.

### 4.3 The facts (`lib/utils/overview_day_facts.dart`, pure)

Static probes only (`PublicHolidays`, `FastingCalendar`,
`EventAgenda.fastingRunsInRange`), never an event, never a service.

- **A holiday row**: `Icons.celebration_rounded`
  (`CalendarFilterSummary.holidayIcon`), `CalendarColors.publicHoliday`,
  title `PublicHolidays.labelOf(info, l10n)`, caption
  `l10n.dayBarPublicHoliday`, key `'holiday'`.
- **A fast's run row** (List, Month's whole-month rows): the tradition's icon,
  colour and title as `FastingSummaryProvider` gives them (the title
  override included); caption "`<start – end>` · `<N days>`" through
  `AgendaListView.rangeLabel` and `upcomingFastingSpanDays`, or the day's
  regime when the run marks one day — the rule `_fastingEntries` of
  `agenda_list_view.dart` already has, kept as **one** definition both call.
  Key `'fasting:<tradition>'`.
- **Which runs**: `!run.period.isWeeklyRule`, and either the run begins inside
  the window (`run.start >= from`) or it began before the period
  (`run.start < periodStart`) and the window holds its **first marked day on
  or after `periodStart`** — so a fast is listed once: where it begins, or
  on the period's first marked day when it was already running. Windows are
  whole months cut to the period, never longer than
  `EventAgenda.maxRangeDays`. (As first written the second arm was "the
  window opens the period", `from == periodStart`; the review's F3 showed
  the hole — a fast thinned by the personal schedule can mark no day in the
  period's opening window, and was then listed nowhere.)
- **A day's rule rows** (Month's picked day): one row per `FastingInfo` on the
  day — title, regime — the weekly rule included.
- **The month's marks**: a holiday mask and a fast-day mask (bit `day − 1`,
  every fasting day, the weekly rule included) for the grid.
- **Order on one day**: the holiday, then the fasts in `FastingTradition`
  order.
- **Search** (D10): `lib/utils/day_fact_search.dart` holds the holiday match
  and the fasting match hoisted from `upcoming_agenda_view.dart`, which now
  calls them; a live query filters every product above through them, the
  fasting one as `fastingRunsInRange`'s `dayFilter`.

### 4.4 List, every occurrence

- A listed month's facts are resolved with its bucket, on navigation and in
  the list runs, never in build; the window is the month cut to the span,
  `periodStart` the span's start.
- The days listed are the union of the days with listed entries and the fact
  days, in reading order. A day's rows: its facts (D14), then its entries.
- Counts (D6): `keptCountOf`, the cap, `_listedKept` / `_listedMissed`, the
  totals — untouched, events only. The cap ends the list on its cut day as
  today; no fact is listed after it.
- Landing on today, the pinned label, the scrubber and the anchor read rows,
  so they treat a fact day as any day.

### 4.5 List, one per event

After the categories' groups: a section "Holidays" (`upcomingShowHolidays`)
with `countLabel` `upcomingHolidayCount(rows)`, then "Fasting"
(`upcomingShowFasting`) with `overviewFastCount(rows)`. A holiday folds by
its label, a fast by tradition and period; each is an `AgendaDayListEventRow`
— count the occurrences, `first`–`last` the first day to the last (a fast:
the first run's start to the last run's end), no missed. Within a section
the rows go by `first` ascending, by `last` descending under Newest first. A
section with no row is absent. Facts accumulate across list runs exactly as
the folded entries do.

### 4.6 Month

- Facts and marks for the shown month are resolved in `_recompute` (and
  cached per month for the grid's cache-only readers); the month is its own
  period.
- **Rows, no day picked**: the union of entry days and fact days; facts first
  in each group; the run rows of §4.3.
- **Rows, a day picked**: the holiday, the day's rule rows, then the picked
  entries as today. The read row's count is the events' (empty when the day
  has none).
- **Grid**: `hasEntry` also answers for a fact day (D12). `barsFor` answers
  the composed, cut list of D11. `AgendaMonthGrid` gains two optional,
  cache-only readers — the cell's `DayCellTint` and its
  `fastingNumberColor` — fed from `FastingCalendar.cellStyleForUtcDay` for
  the days of the fast mask; the cell takes the calendar page's
  `CalendarCellStyle` for the theme. A hollow marker over a washed cell takes
  its ground from `CalendarDayBars.groundOn`. Absent readers leave the day
  list sheet's and the Dates sheet's grids as they are.
- The nav's count, the totals and "Nothing this month" (shown only when the
  month lists no row at all) follow from the rows.

### 4.7 Year

- `AgendaYearTile` gains `holidayCount` (default 0) and a copy that marks a
  mask of days in one colour: those days join `markedMask`, leave
  `missedMask`, take the colour in `dayColors`; `count` and `missedCount`
  are untouched.
- `_resolveYear` overlays each month's holiday mask in
  `CalendarColors.publicHoliday` when the Holidays layer is on (a live query:
  the matching holidays only). Fasting draws nothing (D4).
- The tile's semantics label appends `upcomingHolidayCount(n)` when `n > 0`
  (D18).
- A switch flipped in Year mode marks every held year's tiles stale and
  refolds the near ones, as a query does.

### 4.8 The sheet (`OverviewOptionsSheet`)

Under the existing group: `FormSectionLabel(calendarFilterSectionAlsoShow)`
and a second `FormRowGroup` of two `FormSwitchRow`s — Holidays
(`CalendarFilterSummary.holidayIcon`, `upcomingShowHolidays`) and Fasting
(`CalendarFilterSummary.fastingIcon`, `upcomingShowFasting`). Live-apply
through the same `_apply`. Both are disabled in place while Missed only is on
outside Year mode (D9); Fasting also while `FastingCalendar.isEnabled` is
false (D15). The first group keeps its rows, order and ids.

The page: a layer flip persists (as Order and Rows do) and **keeps the list
on its row** — it re-presents nothing, so it takes the anchor path, never a
landing.

### 4.9 Ids and copy

| Id | On |
| --- | --- |
| `overview-show-holidays`, `overview-show-fasting` | the sheet's two switches |
| `overview-fact-<key>-<yyyy-MM-dd>` (`:` of the key written `-`) | a fact row: `overview-fact-holiday-2026-12-01`, `overview-fact-fasting-orthodox-2026-11-29` |
| `overview-fact-event-<key>-<yyyy-MM-dd of first>` | a folded fact row |

One new string, `overviewFastCount`: en `{count, plural, one {1 fast} other
{{count} fasts}}`, de `{count, plural, one {1 Fastenzeit} other {{count}
Fastenzeiten}}`, ro `{count, plural, one {1 post} few {{count} posturi} other
{{count} de posturi}}`. Everything else is an existing key:
`calendarFilterSectionAlsoShow`, `upcomingShowHolidays`,
`upcomingShowFasting`, `dayBarPublicHoliday`, `upcomingHolidayCount`,
`upcomingFastingSpanDays`.

## 5. Behaviour

### 5.1 Must not change

1. Holidays and fasts enter **no count**: the nav's "N entries", the totals
   line, a month label's count, a day's read row, a tile's number and the
   year header, `OverviewListMetrics.maxEntries`, the Report, an export, a
   digest.
2. Built-in holidays stay computed, never stored; nothing here writes
   `public_holidays`, and `FastingSchedule.keeps` stays the one place a fast
   day is decided. No table, no migration, no backup version.
3. The Overview keeps ignoring `CalendarGridFilters`: its switches are its
   own two settings keys.
4. `AgendaMonthStore` is the events' store: its resolvers, buckets, masks,
   tallies and bars are untouched, and nothing resolves in build. The years
   scroll still resolves one year per frame.
5. `AgendaDayListRowBuilder` stays the one renderer of dated rows. The day
   list sheet, the Report's rows and the guide's stages draw exactly what
   they drew: every new input defaults to the old behaviour.
6. One geometry per row kind; the list's exact extents, the scrubber, the
   pinned label, the landing on today and the anchor hold.
7. A row tap on an event opens its detail sheet in place; presence from a
   row; Order, Rows, Missed only, Categories; the period, its stepping and
   its home; saved views' period, Order, Rows, Missed only and allowlist;
   the Back ladder; the band's heights.
8. The Upcoming panel's search results for holidays and fasts — the hoist
   moves code, not behaviour.
9. A digest's tap lands on what it counted: the look keeps the user's two
   switches as it keeps Order and Rows, and writes neither.
10. The calendar guide (its screen stage draws an Overview of its own) and
    `FastingLookup`'s demo path: untouched, never `configure`d from a guide.

### 5.2 Deliberately changes

- An Overview that has never seen the switches lists holidays (D2): List and
  Month gain holiday rows, the month grid holiday bars and pickable days, the
  year tiles amber dots.
- The options sheet is taller by a section label and two rows.
- The Overview calls `FastingCalendar.configure` (D16).
- A day's read row shows no count when the day lists no event.

### 5.3 Every case

| Situation | What happens |
| --- | --- |
| No holiday profile holidays in the period | No holiday row; the switch stays enabled (a custom holiday may come). |
| No fasting tradition on | The Fasting switch is disabled with its stored value; nothing is listed or washed. |
| A tradition turned on in Fasting settings, reached from the Overview's ⋮ | `_loadSettings` runs on return, configures, and the store and the facts are rebuilt. |
| The Overview is the first calendar surface of the process | Fasting is configured by the Overview itself (D16); holidays by the `CalendarBloc`'s load, which the page already waits on. |
| A holiday on a day with events | List and Month: the holiday row first, then the events; the read row counts the events. Year: an amber dot. |
| A holiday on a day with nothing else | Its own card; empty count slot; in Month the day is pickable. |
| A month with only holidays | List: its label with "0 entries" over the holiday cards. Month: the cards, never "Nothing this month". |
| A period with no events but holidays | The cards are listed; the nav reads "0 entries". |
| A fast already running when the period begins | One row on the period's first marked day, captioned with the fast's true span and length. |
| A fast that spans three listed months | One row, in the month it begins (or the period's first); the later months list nothing for it. |
| A thinned fast (Fridays only) already running, the period opening on days it does not mark | One row on its first marked day inside the period, even when that day is in the period's second month. |
| A holiday-only day picked in Month, then Holidays switched off | The day stays picked over no rows and reads "0 entries", as a picked day a search emptied does; ✕ returns to the whole month. |
| A saved view applied that carries other switches | The list, Month's marks and the year tiles all follow the view's switches at once. |
| The partner's name or look arriving after the month is drawn | The events' bars are refolded under the new look and the holiday and fasting bars stay. |
| Month mode inside a long fast, no day picked | The fast's row on the month's first marked day; every fast day washed; any of them pickable. |
| A fast of one marked day (Yom Kippur, the Eve of Theophany, a personal day) | A row on that day captioned with its regime. |
| The weekly Wednesday/Friday rule | Never a row in List or in the whole-month rows; washed and pickable in Month; a rule row on a picked day. |
| Two traditions fast on one day | Two rows, in `FastingTradition` order; the cell wears what the calendar page's cell would. |
| A tradition whose look is "bar" | No wash; its bar after the events' bars if a slot is left; rows as any other. |
| A custom fast title | The row wears it (the provider's rule); search still finds the period's own name. |
| An observed (substitute) holiday | A row of its own with the "(observed)" label, as everywhere. |
| Missed only on (List, Month) | No fact anywhere; the two switches dim in place. Off again: they are back, the list on its row. |
| Missed only on, Year | Missed only is inert there; the dots follow the Holidays switch. |
| A search typed | Only matching facts stay, in every mode; "holiday" keeps them all. |
| One per event | Two trailing sections (D7); a section with nothing is absent. |
| Newest first | Days in reverse; within a day facts still lead; the fact sections by `last` descending. |
| The cap reached | The list ends on its cut day; no fact after it. |
| All time over many years | Facts resolve month by month with the list runs; a holiday folds to one row with its count under One per event. |
| A saved view from before | Applies with Holidays on, Fasting off (D8). |
| A view saved now, opened on an older build | The unknown keys are ignored there; a rename on that build drops them. |
| A digest's tap | The list on its span; the switches as the user left them. |
| A partner's events | Unchanged; facts are nobody's. |
| Text scale 2.0, German | The sheet scrolls; a fact row is one line of title and one of caption like any row. |
| Holidays changed by a sync while the page is open | Picked up with the next rebuild (a bloc state, a settings return); not pushed — see §9. |

## 6. Facts from the tree (`8924e205`, re-grep before editing)

- Options: `lib/models/overview_list_options.dart` (63 lines);
  `lib/constants/settings_keys.dart:230–253, 790–797`;
  `lib/services/settings_service/overview_and_report.dart:3–9` (keys),
  `:66–116` (read), `:236–246` (write);
  `lib/services/settings_service/calendar_page.dart:8–13, 218–251` (the
  fasting keys and decoders); `lib/models/overview_view.dart:104–116`
  (`matches`), `:145–219` (`toJson` / `fromJson`).
- Rows: `lib/models/agenda_day_list.dart:9–83`;
  `lib/widgets/agenda_day_list_rows.dart:41–51` (category row), `:121–134`
  (day row), `:152–223` (`buildAgendaDayListRows`), `:231–308` (the fold),
  `:460–461` (the category row's trailing), `:519–543` (`readRow`),
  `:556–603` (`entryRow`), `:609–626` (`_eventRow`).
- Agenda: `lib/widgets/agenda_list_view.dart:268–295` (`_fastingEntries`, the
  run caption), `:792–838` (the drill-down entries);
  `lib/widgets/upcoming_agenda_view.dart:672–694` (holiday match), `:786–817`
  (`_fastingMatches`); `lib/utils/event_agenda.dart:95–111` (`FastingRun`),
  `:695–711`, `:754–836`, `:244` (`maxRangeDays` 366);
  `lib/utils/event_search_query.dart:163, 188` (`maskOf`, `satisfied`).
- Facades: `lib/constants/public_holidays.dart:274, 299, 393`;
  `lib/constants/fasting_calendar.dart:69` (`isWeeklyRule`), `:92–117`
  (`FastingLookup`), `:225, 266, 340`;
  `lib/services/day_summary_resolver.dart:60–127` (the two summary
  providers); `lib/services/day_bars_resolver.dart:49–104` (the holiday and
  fasting bar providers); `lib/pages/calendar_page.dart:840` (the one
  `configure` call), `:1929–1962` (the cell's fasting inputs).
- The page (`lib/pages/calendar_overview_page/`): `state.dart:80, 188–189,
  221–261`; `queries.dart:47–57, 113–139, 143–149`; `data.dart:178–289`
  (`_rebuild`), `:364–433` (`_recompute`), `:472–486`, `:539–641`
  (`_buildListRows`); `years.dart:49–74` (`_resolveYear`); `body.dart:297–404`
  (the month body); `controls.dart:213–253` (`_openOptions`, `_setOptions`,
  `_persistOptions`), `:342–384` (`_listLook`); `loading.dart:24–46`
  (`_loadSettings`); `row_actions.dart:65–97` (`_rowBuilder`).
- Widgets: `lib/widgets/overview_options_sheet.dart:201–309`;
  `lib/widgets/agenda_month_grid.dart` (161 lines);
  `lib/widgets/agenda_year_grid.dart:15–93, 271–303`;
  `lib/widgets/calendar_filter_sheet.dart:682–704` (the "Also show"
  precedent); `lib/widgets/calendar_day_cell.dart:72–90`;
  `lib/constants/semantics_ids.dart:1319–1381`.
- Suites: `test/widgets/calendar_overview_page_test.dart`,
  `overview_options_sheet_test.dart`, `agenda_day_list_rows_test.dart`,
  `agenda_month_grid_test.dart`, `agenda_year_scroll_test.dart`,
  `overview_view_sheet_test.dart`, `agenda_day_list_sheet_test.dart`;
  `test/models/overview_view_test.dart`;
  `test/services/calendar_overview_settings_test.dart`,
  `overview_view_service_test.dart`; `test/utils/agenda_month_store_test.dart`;
  robots `test/widgets/support/overview_robot.dart`,
  `overview_options_robot.dart`; the benchmarks
  `test/widgets/overview_list_benchmark_test.dart`,
  `overview_years_benchmark_test.dart`.
- Device: `tool/qa/fixtures/calendar.json` (`holiday_profile: germany`,
  fasting `orthodox`); flows `tool/qa/flows/calendar/05_overview.txt`,
  `23_overview_list.txt`, `24_overview_views.txt`,
  `25_overview_presence_hidden.txt`; the next free number is 35.
- Nothing is retired: no widget or constant goes.

## 7. Slices

1. **Foundation — no visible change.** §4.1, §4.2, §4.3, the new string.
   Suites: the options, the settings read and write, the view's JSON and
   `matches`, the shared rows (counts skip facts, the empty count slot, the
   inert fact rows, `countLabel`), the facts (which runs, the already-running
   rule, the query, the fold), the hoisted search through the Upcoming
   panel's own suites.
2. **The sheet and List.** §4.4, §4.5, §4.8, §4.9; D16's configure.
3. **Month and Year.** §4.6, §4.7; flow `35_overview_layers.txt` and the four
   existing overview flows where a step now meets a holiday.
4. **Device pass, review, docs.** `qa pass calendar -d emulator-5556`, the
   matrix (dark · de · 2.0, 360 × 780 and 412 × 915) with screenshots beside
   the mock; one `reviewer` over the whole diff against §4 and §5; the docs
   (§8 item 12).

### 7.1 As built (appended per slice)

**Slice 1 (2026-11-29), one `implementer` run.** 18 files changed, 3 new
(`lib/utils/overview_day_facts.dart`, `lib/utils/day_fact_search.dart`,
`test/utils/overview_day_facts_test.dart`). Gate on the lead's run:
`dart analyze lib test` clean, the whole suite `+19541 ~17` in seven chunks
(19,513 before), `untranslated.txt` `{}`. As specified, plus:

- `DayFactSearch.holidayLabelOf` moved with the two matchers: the Upcoming
  panel's suggestion list read the same private label lookup.
- `AgendaListView.fastingRunCaption(l10n, run)` is the one run caption; it
  answers null for a run of one marked day and the caller keeps the regime.
- The fasting query matches a **day**: when any tradition on the day
  matches, every tradition's row on that day stays — the Upcoming panel's
  day filter, unchanged.
- A day's order is sorted explicitly (holiday, then `FastingTradition`
  index): `fastingRunsInRange` orders runs by when each closed.
- `masksOf` answers 0 for fasting while no tradition is on, without walking
  the month.

**For every suite that pumps the page.** `PublicHolidays` answers nine fixed
holidays while unconfigured (`public_holidays.dart:222–233`), and Holidays
is on by default (D2): a pre-existing suite keeps its expectations by having
its harness store the switch off — which is §8 item 1 pinned — and the new
groups turn it on. The two benchmark suites stay on the defaults: they
measure what ships.

**Slice 2 (2026-11-29), one `implementer` run.** The sheet's "Also show"
group, List in both row modes, D16, the ids. Gate on the lead's run:
`dart analyze lib test` clean, the whole suite `+19558 ~17`; no ARB touched.
As specified, plus:

- `_factsOf(months, span)` (`data.dart`) resolves facts for the months a run
  newly lists only, one window per month cut to the span; `_listedFacts`
  keeps what One per event folds; `_factRevisions` is the pair
  `(PublicHolidays.revision, FastingCalendar.revision)` the page last saw,
  compared in `_resumeUncovered`, which also makes D16's `configure` call —
  a settings trip from the overview ends there, not in `_loadSettings`.
- A folded fact row has no event id, so the list's anchor holds it by its
  section row (`fact:holiday` / `fact:fasting`).
- Tests configure fasting **through stored settings**: the page's own
  `configure` would overwrite a test-side one on open. The saved-views group
  stores Holidays on again in its `setUp` — its views are saved on the
  defaults, and a page with the switch off no longer matches them (D8 at
  work).
- `dart format` flags `data.dart` for one block this work did not touch
  (`_filteredBars … ??=`); the drift is at `8924e205`.

**Slice 3 (2026-11-29), one `implementer` run.** Month, Year, flow
`35_overview_layers.txt`. Gate on the lead's run: `dart analyze lib test`
clean, the whole suite `+19580 ~17`; the two overview benchmarks green on
the defaults (year mode over a hundred years: at most one year resolved in
a frame, a keyboard frame builds no tile; the list's far jump 13 row builds
against a budget of 18). As specified, plus:

- `_monthMarks` (`state.dart`) caches per month the two masks, the events'
  bar map the composition was built over, and the composed bars. A reader
  uses the composed bars only while the store still hands out that same
  map; a month resolved again (a presence mark) reads the events' bars
  alone until `_recompute` refolds, the masks kept.
- The wash is `CellTintResolver` over the one `FastingCellTintProvider` —
  the calendar grid's rule, no alpha re-derived, no edge stripe; the number
  colour is `FastingCalendar.cellStyleFor(day).numberColor`.
  `AgendaMonthGrid` takes the theme's cell style only when a tint reader is
  given, so its other hosts are untouched.
- The picked day's read row hides its count only when the day has no event
  **and** a fact; a picked day a search emptied still reads "0 entries".
- A Holidays flip marks the held year tiles stale in every mode, so a flip
  made in List is not undone by tiles folded before it.
- The flow cannot name the grid's or the tiles' marks (a cell is label-only,
  a tile's dots are excluded semantics): it walks List by id and shoots
  Month and Year.

**Slice 4 (2026-11-29): the review, the fix pass, the device pass, the
docs.** One `reviewer` over the whole diff (read-only, beside the lead's
suite run, so every finding is a trace through the code): §10 is its
ledger. One `implementer` fix pass; the lead's gate after it:
`dart analyze lib test` clean, the whole suite `+19593 ~17`,
`untranslated.txt` `{}`.

- `_layersMoved(previous, next)` (`controls.dart`) is the one invalidation
  for a change of the layers — the month marks dropped, the year tiles
  stale as under a new query (`_staleTilesKeepingNear`, `years.dart`, which
  `_rebuild`'s query branch now calls too) — and both `_setOptions` and
  `_listLook` call it.
- `_refoldBars` refolds the shown month's marks in the same turn and drops
  the other months' (`_foldMonthMarks` is declared in `state.dart` for it).
- `_MonthMarks` also holds each fast day's wash and number colour, resolved
  when the marks are folded; the grid's two readers read the cache alone.
- **The facts cost nothing worth caching**: a benchmark case added to
  `overview_list_benchmark_test.dart` (All time over eight years, 95 month
  windows, 131 facts, both switches on) measured `OverviewDayFacts.inRange`
  at 1 ms for all 95 windows; the relist with the switches on ran 7–18 ms
  over the one with them off, which is the extra rows. No memo.
- Device pass, first run (15:00): `qa pass calendar -d emulator-5556`
  35/36 green in 896 s — `05`, `23`, `24`, `25` green, `qa errors` clean.
  `35_overview_layers` was red twice on its own premise: the period All
  time ends at today, so the seed's holiday at today + 20 was never in the
  list. The flow now steps Last 90 days once with ►. The matrix by hand,
  light · en · 1.0 and dark · de · 2.0 (`build/qa/shots/20261129_1517*_layers_a_*`,
  `…_1519*_layers_b_*`: the list, the sheet, the list with Fasting on,
  Month, Year), read by the lead beside the mock: the "Also show" group,
  the holiday's row leading its day, the amber bar and the fasting wash,
  the amber dots — as drawn, no overflow at 2.0.
- Device pass, final run (15:53, on the fix pass's tree):
  `qa pass calendar -d emulator-5556` **36/36 green in 876 s**, flow 35
  with its five shots
  (`build/qa/pass/calendar_20261129_155257_166_emulator-5556/…_35_overview_layers_*`),
  `qa errors` clean, the guest stopped. The flow's `_holiday` shot catches
  the holiday's card at the fold: `scroll-to` stops as the row enters the
  tree, and the `expect` on its id and label is the proof, not the picture
  (the matrix's `layers_a_list` shows the row).
- Not verified: a 360-wide device (the harness has no size verb; the
  sheet's suite pins 360 × 780 at German 2.0); TalkBack's reading of a
  tile's holiday count; the late partner-name read on a paired phone (its
  `_refoldBars` path is the one the share-look test proves).
- Seen on the device, not this record's: the seed stores
  `holiday_profile: germany`, yet both the calendar page and the Overview
  show All Saints' Day, Epiphany and the Assumption and no Day of German
  Unity — the generic set. The Overview draws what `PublicHolidays`
  answers; why the seed's profile is not the one in effect is the
  fixture's or the import's to answer.

## 8. Definition of done

1. With both switches off the Overview draws exactly what it drew before, in
   every mode (the existing suites unchanged and green).
2. Holidays on: List lists each holiday on its day with "Public holiday";
   Month marks, lists and lets it be picked; Year shows the amber dot and
   says the count.
3. Fasting on with a tradition: one row per fast in List, never the weekly
   rule; Month washes every fast day and a picked day reads its rule.
4. No count moves when either switch flips (the nav, the totals, a month
   label, a tile's number).
5. A fact row has no tap and no button; its day's read row is empty of a
   count when the day has no event.
6. Missed only hides the facts and dims the switches; off, the list is on
   the row it was on.
7. A search narrows facts; "holiday" keeps every holiday.
8. A flipped switch survives a restart; a saved view carries both and an old
   view reads as the defaults.
9. The Overview as the first calendar surface lists fasts (D16).
10. Light and dark; en, de and ro; text scale 1.3 and 2.0; 360 × 780 and
    412 × 915: no overflow, no clipped label, the sheet's bottom clearance.
11. `dart analyze lib test` clean; the whole suite green; `untranslated.txt`
    empty; the benchmarks inside their bounds; `qa pass calendar` green and
    `qa errors` clean.
12. Docs: the calendar feature doc's addendum, `surface-rules.md` §
    Overview, the rule line in `calendar-events`, the ids in
    `calendar-ui/references/semantics-ids.md`, the flow in
    `device-pass.md`, the list record's pointer, the religious record's line
    for the third switch. (The docs index is a snapshot of 2026-10-11 and
    names neither overview record; it is left as it is.)

## 9. Deferred

- **Religious feasts in the group** (D17). When `ReligiousFeasts` exists
  (`docs/religious-calendar-roadmap.md` §4.2, slices S2–S4): a third
  `FormSwitchRow` after Fasting (`religiousFeastsTitle`, the feast glyph),
  `OverviewListOptions.showFeasts`, a third key, and the feasts as fact rows
  through `OverviewDayFacts` with key `'feast'` — one row per named feast,
  the rank as its caption, a bar at priority 155 in the month grid, a dot of
  `CalendarColors.religiousFeast` in the year tiles after the holiday's.
- **A holiday changed by a sync while the Overview is open** reaches the page
  with its next rebuild only. A listener on `PublicHolidays.revision` /
  `FastingCalendar.revision` (the Upcoming panel compares both in
  `upcoming_agenda_view.dart:374`) would push it; no report of it mattering.
- **`FastingCalendar.configure` after a database switch** (review F7). Both
  callers — `calendar_page.dart:822–845` and now the overview's
  `_loadSettings` / `_resumeUncovered` — await `SettingsService.getInstance()`
  and then the read; a switch landing between the two awaits lets
  `configure` run with the closed database's traditions. The race predates
  this record on the calendar page; the fix is one generation check both
  callers share, not a guard in one of them.
- **A "Fasting rows" choice** (every day · periods), D3's option not taken:
  `OverviewListOptions` would carry `AgendaFastingDisplay` and §4.3's "which
  runs" would read it.
- **Fasting in the year tiles**, D4's option not taken: a second mask in
  §4.7's copy, in the tradition's colour, on days with no event.

## 10. Review ledger (2026-11-29, one `reviewer`, read-only)

| # | Finding | Verdict | Outcome |
| --- | --- | --- | --- |
| F1 | Applying a saved view that carries other switches left Month's marks and the held year tiles folded under the old ones: `_listLook` set the options without the invalidation `_setOptions` has. | CONFIRMED | Fixed: `_layersMoved`, called by both; test "a saved view applied with other switches reaches the month grid and the tiles folded before it" (fail-first proved for the grid and for the tile). |
| F2 | `_refoldBars` (a late partner name, a share-look change) replaced the events' bar maps, so the month marks' composed bars no longer matched and the holiday and fasting bars vanished until the next navigation. | CONFIRMED | Fixed: the refold refolds the shown month's marks and drops the others; test in `overview_partner_look_test.dart` through the share-look path (fail-first proved). The late-name path is the same `_refoldBars` and has no test of its own: no suite fakes a `ShareService`. |
| F3 | A fast already running when the period opens was listed nowhere when the period's opening window held none of its marked days (a fast thinned to one weekday). The hole was in §4.3's rule itself. | CONFIRMED | Fixed: §4.3 "Which runs" rewritten; `_marksBefore`; two pure tests and one page test (Catholic Lent kept on Fridays, a period opening on 28 February). |
| F4 | A Holidays flip in Year kept far years' stale tiles on screen until their run. | PLAUSIBLE | Fixed with F1: the tiles go stale as under a new query, far years dropped. No test isolates it. |
| F5 | Facts are resolved again for every month a relist covers; unmeasured with Fasting on. | PLAUSIBLE | Measured (§7.1): 1 ms for 95 windows. No memo. |
| F6 | The grid's two fasting readers could resolve a cell style during build. | PLAUSIBLE | Fixed: resolved at fold time, read from `_MonthMarks`. |
| F7 | `FastingCalendar.configure` can run with a closed database's traditions when a database switch lands between the two awaits. | PLAUSIBLE | Deferred (§9): the calendar page has the same shape; one shared generation check is the fix. |
| F8 | A picked holiday-only day stays picked after Holidays is switched off. | PLAUSIBLE | Kept: it reads "0 entries", as a picked day a search emptied does at `8924e205` (§5.3). |
| F9 | The list's anchor lands one row off when a fact row appears above an anchored entry row. | PLAUSIBLE | Kept: the row that just appeared is then the one on screen, which is what the flip was for. |
| F10 | The docs and §7.1's slice 3 entry were missing. | — | Written after the review (§8 item 12, §7.1). |
| F11 | Missing tests: F1–F3; Newest first with facts; the cap with facts; a fast across three months; a month of holidays only; a digest's look; a settings trip; two traditions on one day; a custom fast title; and one test whose expected ids mirrored the code under test. | — | All added, the mirrored oracle replaced by literal ids. The cap case runs against the real cap (20,000): no seam shrinks it. |
| F12 | Two doc comments: a run-on on `_hasOccurrence`, a promise of a recompute on `_MonthMarks.events`. | — | Corrected. |

Found sound by the same read: no fact reaches a count in any mode; with
both switches off, or Missed only on, every path is `8924e205`'s; every new
parameter of the shared widgets defaults to the old behaviour; the Upcoming
panel's search hoist is code-identical; the hidden-missed picked day (D32)
is intact; `withHolidays` copies the colours; the years scroll still
resolves one year per run.
