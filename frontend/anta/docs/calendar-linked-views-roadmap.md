# Linked calendar views — design record (2026-12-19)

**Status: PLAN — issue #10, branch `feature/10-linked-views`; nothing built. Next: session 1 (S1 and S2, §7).**

Asked for by the owner on 2026-12-19: a calendar setting "where we could set several links between calendars" — "sync the calendar filters, period or only filters or period between overview and calendar, or analytics" — because "sometimes I also like to set a filter in the calendar, then I'd like to go to overview and see them in a year".

D1–D12 are the owner's answers of that day to twelve lettered questions. D13–D32 were taken by the lead for the cases those leave open; each names the option not taken, so it can be overturned in one line.

Contents: §1 How to run this · §2 Why · §3 Decisions · §4 The spec (§4.1 the model, §4.2 groups and owners, §4.3 the shared date, §4.4 the shared filter, §4.5 the Overview's own filter, §4.6 editing links, §4.7 the surfaces, §4.8 every case) · §5 Behaviour · §6 Facts from the tree · §7 Slices · §8 Definition of done · §9 Deferred.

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
| D7 | **A quiet link mark on a linked page**; its tap says who shares and leads to the links. (owner) | A mark with "pause this link"; nothing on the page |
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
| D18 | **One stored filter per group**, kept by its owner page (§4.2); the others read and write that one. | A copy per page kept in step: copies part when one row arrives by sync or restore |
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
| D31 | One mark, the same glyph on the four pages, beside what is shared. A page with no link draws none and is pixel-identical to today. | A mark per shared part with its own wording |
| D32 | Untouched: every figure of the Report and Checks, a check's own categories, the Upcoming panel's filters, the day list sheet, the guide, exports. | — |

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

Per period group, in memory only: a date (none means today, and follows the clock) and a stamp that moves when the date does. Every linked page does three things, through one helper so the rule is written once (`LinkedDateFollower`: `arrive()`, `shows(start, end)`, `picked(day)`, `wentHome()`).

1. **It reports what it shows.** When its unit changes and does not already hold the date, the date moves into the unit by D21. A loose span reports nothing (D8). A tapped day is reported as that day. Today reports home (D22) when the page's home is loose; a home that is a unit is reported as a unit.
2. **It adopts on arrival** — when it opens and when it is revealed (`didPopNext`): if the group's stamp is not the one it last saw, it shows its unit holding the date, or goes home when the date is none. Adopting is never a report, and neither is the scroll or the rebuild it causes.
3. **A revealed page with nothing to adopt reports again**, so the page on screen is always right.

A change of scale, format or mode is not a move: the page shows, on the new one, the unit holding the date.

| Page | Its unit | A date arrives |
| --- | --- | --- |
| Calendar | the month of `focusedDay`, or the week span in a week format; a tapped day is the day | `ChangeFocusedDay` onto it when the shown unit does not hold it (D23). An occurrence request (`initialDay`, `pendingCalendarOccurrence`) wins and is itself reported |
| Overview, Year | the year in the nav's title (D11) | the scroll lands on that year, clamped to `_scrollYears` (D24); a page opening starts there |
| Overview, Month | `_month`; a picked day is the day | `_month` becomes the day's month; a picked day outside it is dropped |
| Overview, List | `_period` when it is a week, month or year | the same kind holding the day; a loose one becomes the year holding it. As a step: `_home` kept, nothing persisted, the list landed |
| Report | the period when it is a week, month or year | as a step: the kind of the period shown when it is a unit, else of the home, else the month; the home kept, nothing persisted |
| Checks | the timeframe | `CheckTimeframe.holding(scale, day)` |

Editing the links clears every shared date and moves an epoch; a live page revealed under a new epoch adopts nothing and reports what it shows. A page with no period link reports nothing, adopts nothing, and costs one set lookup.

### 4.4 The shared filter

The narrowing axes are `hiddenCategoryIds`, `priorities`, `eventType`, `timing`, `trackedOnly`, `linkedNotesOnly`, `moneyOnly`, `withDescriptionOnly`, `countedOnly`, `missedOnly`, `hideEnded`. `showHolidays`, `showFasting`, `showMoney` and `panelShowsAll` are the Calendar's own and survive every write another page makes.

- **Calendar** (always the owner of its group): reads and writes as today. Nothing in its funnel changes.
- **Overview in the Calendar's group**: reads the narrowing axes of `calendar_grid_filters` in its settings statement, when it opens and in `_resumeUncovered`, and adopts them when they differ from what it shows. It writes them by read-edit-write on the settings' chained future (the fold set's precedent), never from a page's copy, then dispatches `ChangeCalendarFilters` with the merged value on the app-wide bloc, so a Calendar under it is already right when revealed.
- **Report in a group**: its allowlist is derived from the owner's hidden set each time it reads (open, return, resume, a catalogue change): empty when nothing of mine is hidden, otherwise every category of mine, archived included, that is not hidden, through `CategoryAllowlist.forReport`. A pick on the Report persists its own key as today and also writes the hidden set into the owner's filter, leaving the owner's other axes and the partner's part of the hidden set as they stood.
- The two conversions live in `CategoryAllowlist`, the one reader of an allowlist: `hiddenOf(ids)` (every listed category the list does not tick; nothing when the list filters nothing) and `ofHidden(hidden)` (a group's entry where none of the group is hidden, ids otherwise). Pinned: `hiddenOf(ofHidden(h)) == h` over the listed catalogue, and both admit the same events of a known category.
- With the Report in a group whose owner filters on other axes, the Report still counts every priority and timing (D3).

### 4.5 The Overview's own filter (D6, D9, D27)

- The Overview narrows through `CalendarGridFilters.apply`, the grid's one definition, on the event list, once per change (a memo on the list's identity, the filter and, while Hide ended is on, the day), never inside a scan. Missed only keeps the page's occurrence-level path.
- Stored under `SettingsKeys.calendarOverviewFilters` (`calendar_overview_filters`): the narrowing axes in `CalendarGridFilters.encode`'s grammar, without Missed only (D28). Read only while the Overview owns its filter.
- **The first read after the upgrade**: while the new key is absent and `calendar_overview_categories` holds a list, the hidden set is `hiddenOf` that list, taken once the catalogue is published and then written to the new key. The old key is left as it is and never read again.
- The filter button opens `CalendarFilterSheet` in an Overview scope: no Also show group. A saved filter gives the Overview its narrowing axes and is matched on them; Update keeps the saved filter's Also show; Save as new stores Also show at its defaults.
- The badge counts the active narrowing axes, Missed only not in Year mode.
- Saved views: `categories` written as `ofHidden` of the hidden set, the other axes under one optional key (absent means none), `matches` comparing both. Applying a view or a digest's look sets the hidden set to `hiddenOf` its list at that moment.
- A switch to the Report hands `ofHidden` of the hidden set where D26 still hands categories.

### 4.6 Editing links

A link edit is one settings write that also keeps D19 and D10, planned by a pure function of the links before and after, the three stored filters and the Start-with pick:

- A group that splits, or whose owner leaves: every page keeps the filter it showed, written to its own key (the Overview's blob, the Report's list); a new owner's blob takes the group's value.
- A group that forms or grows from sides whose filters differ: the owner's filter takes the picked side's. A Report side gives its categories only.
- Sides that already agree need no pick.
- A changed `calendar_grid_filters` is dispatched to the app-wide bloc by the settings page.

### 4.7 The surfaces (structure; the look is the designer's)

- **Linked views page** (settings kit, `CalendarReportSettingsPage`'s precedent): a caption saying what a link does; one row per link ("Calendar ⇄ Overview", caption "Filters · Period"); Add link, disabled with a caption once the six pairs exist.
- **Link sheet** (a form sheet on `FormSheetFrame`, a draft with the dirty-leave guard, Save in the header): the two pages (read-only when editing); Share: Filters (disabled with a caption when a page is Checks) and Period; a caption naming who else the link joins (D16); Start with the filters of (D10), present only when saving would join sides that differ, preset to the side that filters; Remove link when editing. Save needs two pages and one part.
- **The link mark** (D7, D31) on the four pages, opening who shares and the way to Linked views.
- **The Overview's bar**: where the filter button goes and where Order, Rows, Holidays and Fasting live once Categories and Missed only have left the options sheet. Four bar actions clip the title at 360 dp and scale 2.0.
- New ids in `SemanticsIds` for every control a flow targets; every word through the three ARBs.

### 4.8 Every case

| Case | Answer |
| --- | --- |
| No link stored | Every page is as today; the facade is never moved |
| A fresh page opens, nobody moved the date | Its own stored default; nothing reported that moves the date |
| A fresh page opens after a move | It adopts; a stored loose period gives way to the unit holding the date |
| Today pressed on one page | The date is none: every page of the group goes home, a loose home included |
| The Overview on Last 90 days, then the Calendar steps | On return the Overview shows the year holding the date (D8) |
| The date is outside the Overview's year scroll | The Overview shows its nearest year and reports nothing (D24) |
| The Overview's mode, the Checks scale or the grid format changes | The new one shows the unit holding the date; the date stays |
| A link is made while a page sits on another month | Dates are cleared; the page revealed first reports what it shows and the others follow |
| A link is removed | Dates cleared; each page keeps the filter it showed (D19) and stays where it is |
| Midnight passes | A date of none follows the clock; "this" periods roll as now |
| Database switch, settings reset | `SettingsService.reset` clears the links and the dates |
| Every category of mine hidden on the Calendar | The linked Report counts nothing; unlinked in that state it shows every category, since its list cannot say "none" |
| An event of mine on an id no category holds | The grid draws it as Other; a linked Report leaves it out while anything is hidden. A moment (a sync race, a categories-only restore) |
| A category is archived | It stays shown until hidden, as on the grid; the Report's derived list holds it |
| A partner's categories in the hidden set | The Overview honours them as the grid does; the Report never counted a partner's and carries that part over untouched |
| The catalogue is not published at the Overview's first read | The old allowlist is held and converted when the catalogue arrives |
| A settings row arrives by sync or restore | Pages read the owner's row at the next open or return; no second copy can disagree |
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

Nothing is retired: no widget and no constant exists twice after this.

## 7. Slices

| # | Slice | Reads | Run by |
| --- | --- | --- | --- |
| S1 | The model, the codec, the settings key and its getter and setter, `CalendarLinks`, `LinkedDateFollower` with D21's rule, the reset wiring; unit suites. No UI | §4.1–§4.3, §4.8 | implementer, reviewer |
| S2 | The period link on the four pages and D26's period half; a suite per page driving the facade | §4.3, §4.8 | implementer, reviewer |
| S3 | Linked views page and the link sheet, the entry, the ARBs, the ids, their suites. Period links work on a phone from here | §4.7 | designer, implementer, reviewer, design-reviewer |
| S4a | The Overview's filter as data: the new key and the first read, `apply`, the two conversions, saved views, the looks | §4.4 (conversions), §4.5 | implementer, reviewer |
| S4b | The Overview's Filters sheet scope, its bar and options sheet, saved filters on the Overview | §4.5, §4.7; subsystems § Grid filters and presets | designer, implementer, reviewer, design-reviewer |
| S5 | The filter link: owners, the merged write, the Report's derived list, the link edit's plan and the Start-with row, D26's categories half | §4.2, §4.4, §4.6, §4.8 | implementer, reviewer |
| S6 | The link mark on the four pages | §4.7 | designer (with S3's run), implementer, reviewer, design-reviewer |
| S7 | Device pass (the calendar suite and new linked-views flows), the feature doc's addendum, the skill's rule lines and references, the pull request | §8 | qa-runner, docs-writer |

**Sessions** (planned with the owner, 2026-12-19): five. Four is the floor, by folding the fifth into the fourth; S4a is never paired, since it changes how the Overview narrows its events and that page, its saved views and the digest taps are where a regression is likeliest.

| Session | Slices | At its end |
| --- | --- | --- |
| 1 | S1, S2, then both designer passes, one after the other (S3 with S6; S4b) | Period links work under tests; both passes' lettered defaults are with the owner, so no later session waits on him |
| 2 | S3, S6 | Linked views page, the link sheet and the mark; period links work on a phone |
| 3 | S4a | The Overview filters on every axis as data; saved views and the looks converted |
| 4 | S4b, S5 | The Overview's Filters sheet and bar; filter links work |
| 5 | S7 | Device pass, the reviews answered, docs, the pull request |

## 8. Definition of done

1. No link stored: the Calendar's, the Report's and Checks' suites and goldens pass unchanged.
2. Calendar ⇄ Overview, both parts: a filter set on either shows on the other after a switch in either direction and after a restart; March 2027 on the Calendar is 2027 on the Overview; a year scrolled on the Overview is that year's same month on the Calendar.
3. Every row of §4.8 has a test that names it.
4. A link made, edited and removed changes what no page shows, except by the Start-with pick.
5. A saved view made before this build applies to the same rows as before; one made now round-trips its axes.
6. A digest's tap lands as before on an unlinked Overview.
7. Every new control is a 48 dp target reachable one-handed at 360 dp; light and dark; en, de and ro; scale 1.3 and 2.0 with nothing clipped — the Overview's bar title included.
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
