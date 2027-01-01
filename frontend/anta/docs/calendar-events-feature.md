# Calendar & Events — Feature Reference

A deep, implementation-aware description of the calendar/events subsystem in
`anta`, written as of schema **v14**; the **Addendum (schema
v15–v18)** at the end of this document covers everything added since —
panel modes, the upcoming agenda, the day timeline, `.ics` export, and the
priority-scale inversion. This document focuses on the **events** feature
plus the **public-holiday** subsystem it depends on. Everything below is
grounded in the actual code paths in [lib/](../lib/) — file references are
linked. Since 2026-09-26 the `calendar-events` skill is the rulebook and this
file is the history: read the section or addendum you need, never the whole file.

> Schema lineage relevant to this subsystem: **v10** created the calendar
> tables; **v11** added the Until bound + time-of-day columns; **v12** added
> `description`; **v13** added holiday profiles; **v14** added the optional
> event ↔ note link (`note_id`); **v15** added the data-driven
> `calendar_categories` table (user-creatable categories); **v16** added
> `color_value` / `tint_icon` / `priority` columns; **v17** added the
> `suppressed` flag on `public_holidays`; **v18** inverted the stored
> priority scale (data-only: `p -> 6 - p`, see the Addendum); **v24** added
> the sparse `calendar_event_occurrences` table (per-occurrence description
> overrides, §6.6); **v33** added `calendar_categories.is_hidden` (§2.3);
> **v34** added the nullable `calendar_events.show_in_day_rail` (per-event
> day-rail override, NULL = auto — see the v34 addendum). The
> recurrence **interval** ("every N …") shipped without a migration — it rides
> inside the existing `rule_payload`.

---

## 1. Product purpose

The calendar lives inside an offline-first personal tracker. It is **not** a
general-purpose calendar (no meetings, no invites; sync between your own devices and with a partner is being added in phases — `docs/cloud-sync-roadmap.md`). Its purpose is to
let one person:

- **Plan recurring commitments** — schedule repeating sessions (3×/week, every
  workday, weekends only, etc.) so the calendar answers "what should I do
  today?". Training was the original case and is still the densest one.
- **Annotate the year** — mark holidays, fasting periods, birthdays,
  competitions, deload windows, measurements, rest days.
- **Stay context-rich on your own devices** — every event is local SQLite,
  without an account; an optional Google sign-in adds sync (`docs/cloud-sync-roadmap.md`); the JSON backup survives a device wipe either way.

Design principle: the calendar must be useful **the second the user installs
the app**, with zero setup. That is why public holidays are pre-seeded and
why one-time events are the default.

---

## 2. Domain model

### 2.1 [`CalendarEvent`](../lib/models/calendar_event.dart)

The single value object representing an event. It is `Equatable` and
immutable; mutation is done through `copyWith`.

| Field           | Type                       | Notes                                                                                              |
| --------------- | -------------------------- | -------------------------------------------------------------------------------------------------- |
| `id`            | `String`                   | UUID v4, generated client-side. Stable across edits.                                               |
| `title`         | `String`                   | User-entered, ≤ 120 chars (UI-enforced). Trimmed on save.                                          |
| `categoryId`    | `String`                   | Id of a `CalendarCategory` (built-in enum-name like `gym`, or a custom UUID). Resolved to color/icon/label at render time; an unknown id falls back to `other`. |
| `startDate`     | `DateTime` (date-only UTC) | Anchors recurrence math. For one-time events this *is* the event date.                             |
| `rule`          | `RecurrenceRule`           | Sealed hierarchy — see §3.                                                                         |
| `endDate`       | `DateTime?` (date-only UTC) | Optional inclusive upper bound for recurring rules. `null` = "no end".                            |
| `time`          | `EventTime?`               | Optional time-of-day annotation (start minute + optional duration). `null` = all-day.             |
| `description`   | `String?`                  | **v12**. Free-form markdown, length capped by the `eventDescriptionLimit` setting (§6.6). `null`/empty = none. Stored verbatim. |
| `noteId`        | `String?`                  | **v14**. Optional link to a workout note (`notes.id`). Folder resolved at navigation time.        |
| `iconKey`       | `String?`                  | Key into the `CalendarIcons` catalog. `null` = use category default.                                  |
| `allDay`        | `bool` (derived)           | Computed as `time == null`. The persisted `all_day` column mirrors this on write only.            |

`CalendarEvent.occursOn(day)` is the central query. It:

1. Normalizes both `startDate` and `day` to date-only UTC.
2. Short-circuits to `false` if `endDate != null && target.isAfter(endDateUtc)`
   (the **Until** bound, applied at the model layer because it is orthogonal to
   the rule shape).
3. Otherwise delegates to `rule.occursOn(target, start)`.

### 2.2 Categories (data-driven since v15)

`CalendarEvent.categoryId` is a `String` referencing a row in the
`calendar_categories` table. Categories are **user-creatable**: built-ins are
seeded with stable ids equal to the historical `CalendarEventCategory` enum
names (`'gym'`, `'cardio'`, …) — which is exactly what `calendar_events.category`
already stored — so the migration needs **no event-data rewrite**. Each
category carries:

- A label — built-ins resolve a localized label by id
  (`CalendarCategories.labelOf` → `l10n.eventCategory*`); custom categories show
  their stored `name` verbatim.
- A color (`color_value`, 32-bit ARGB int) and an icon (`icon_key` into
  `CalendarIcons`).

The `CalendarEventCategory` enum survives only as the **built-in seed catalog**
and the source of localized built-in labels. Runtime lookups go through the
synchronous `CalendarCategories` facade (`byId`/`resolve`/`all`/`labelOf`/
`iconFor`), mirroring the `PublicHolidays` cache so render paths stay O(1) with
no `await`. An unknown id resolves to a fallback (`other`) so deleting a custom
category never corrupts its events; `CategoryService.deleteCategory` also
reassigns those events to `other` in a transaction. Built-ins cannot be
deleted. CRUD lives in `CategoryService`; the UI is `CategoryEditorSheet`
(name + icon + color) and `CalendarCategoriesPage` (§2.4), plus the add button
and the create-what-you-typed empty state in `CategoryPickerSheet` (§2.5). The calendar filter is a
hidden-id set (`CalendarPageLoaded.filters.hiddenCategoryIds`), so new categories are
visible by default.

One built-in carries editor behavior: selecting **Birthday**
(`kBirthdayCategoryId`, a cake-iconed yearly category) on a still-one-time
event pre-fills a `YearlyRecurrence` so birthdays repeat every year with no
extra taps. It never overrides a recurrence the user already configured.

### 2.3 Hiding a category (v33) — archiving, not filtering

`calendar_categories.is_hidden` retires a category the user has stopped using
without deleting it. A hidden category is dropped from the pickers, the
calendar filter sheet and the agenda chips, but **events already carrying it
still render on the calendar in their own colour**. Deleting stays the way to
remove data, and it is what reassigns events to `other`.

That behaviour is a consequence of the shape rather than a special case:
`CalendarCategories.updateCache` builds `visible` as a **second** unmodifiable
list beside `all`, which keeps every row. Narrowing `all` instead would make
`resolve()` fall through to `fallback` and repaint the category's entire
history grey — the exact opposite of what hiding is for.

Three rules follow:

- **Choosing surfaces render `visible`.** Anything that offers a category to
  pick or to filter by.
- **Any surface holding a selection renders `visiblePlus(keep)`** — `visible`
  plus its own selected ids — through that one helper, never a per-surface
  re-derivation. The event editor must still list the category its event
  already carries, or opening an old event quietly offers to reassign it; the
  agenda's allowlist chips must still show a hidden id sitting in
  `UpcomingAgendaFilters.categoryIds`, or the user cannot un-select a filter
  they can no longer see. It returns `visible` itself when nothing hidden is
  kept, so the common case allocates nothing and stays identity-stable for
  widget memos.
- **The management page shows everything**, hidden rows dimmed.

Hiding leaves `sort_order` untouched, so **unhiding restores the category to
the position it held** — the behavioural edge hiding has over deleting and
re-creating. Built-ins can be hidden; they still cannot be deleted.

`is_hidden` is **not** `CalendarGridFilters.hiddenCategoryIds`. The latter is
transient bloc state that resets to `{}` on every load and is render-time only
by design (the deliberate inverse of skips — see the v30 addendum). It is never seeded from
the persisted flag: two sources of truth for "hidden" that can disagree leave
no way to tell which the user meant. If "hidden also means off the grid" is
ever wanted, it ships as its own persisted **filter** setting.

The migration is one `ALTER TABLE … ADD COLUMN` with a `PRAGMA table_info`
guard, and the column is deliberately **plain**: `calendar_categories` carries
no CRDT fields, and giving it `hlc_timestamp` / `device_id` / `version` belongs
to the cloud-sync roadmap's category phase rather than riding in on a hide
flag. Backup gains an additive `isHidden` key with **no version bump** (the v19
/ v20 precedent) — a pre-v33 archive cannot describe a hidden category because
none existed, so restoring everything visible is exactly what it recorded. The
flag is read by *type test* rather than a cast, so a junk value costs the flag
rather than the whole category row.

Design record: `docs/category-scaling-roadmap.md`, which also owns the wider
plan for keeping the set usable at ~40 categories (searchable icon picker,
persisted reorder, search, usage counts, bounded filter surfaces).

### 2.4 Managing categories at scale

[`CalendarCategoriesPage`](../lib/pages/calendar_categories_page.dart) is the
one surface that lists **every** category, hidden rows included and dimmed to
`Opacity(0.5)` like the shortcuts list. It stays **service-direct** — no
`CategoryBloc`: search and order are local UI state, mutations go through
`CategoryService`, and the facade's `revision` bump is what the calendar reacts
to on return.

- **Reorder.** `ReorderableListView.builder` writing through
  `CategoryService.reorder`. **Every mutation on that service — create, update,
  hide, reorder, delete — is serialized onto one chain**, not just reorder: each
  ends in a `_load()` that republishes the whole facade, so two racing writes
  can republish out of order even when both land. The page therefore does the
  optimistic `setState` and hands over its *current* full local order, never a
  second chain and never a delta. Two details that are load-bearing rather than
  incidental: `updateCategory` leaves `sort_order`, `is_built_in` and
  `is_hidden` **absent** (callers hold a model captured earlier; order belongs
  to the drag and the archive flag to `setHidden` — a stale value undoes the
  drag and breaks the dense `0..N-1` ordering, or silently un-archives a
  category the user just retired from the un-awaited menu write), and the chain's
  tail starts **null** rather than a completed `Future`, because a
  `Future.value()` built in a field initializer schedules its continuations on
  the zone it was born in and would deadlock every widget test that awaits a
  mutation under `FakeAsync`. Because the local order leads
  the persisted `sort_order` until that write lands, an empty query renders the
  local list **directly** rather than through `rankCategories`, whose
  `sortOrder` tiebreak would snap the row back mid-drag. Escapes from a long
  drag: **Move to top** in the row menu and **Sort A–Z** in the app bar's
  overflow, both one `reorder()` call.
- **The list must own the nearest enclosing `Scrollable`** — `Column` +
  `Expanded`, never a `shrinkWrap` list inside an outer scroll view. Edge
  auto-scroll binds to `Scrollable.of(context)`, and an inner viewport with no
  extent silently disables dragging past the fold. The search field is a fixed
  header above it, and a drag start unfocuses it so an open keyboard cannot
  halve the drag region.
- **Search and reorder are mutually exclusive.** Above
  `AppConstants.listSearchThreshold` (12) the page shows a
  `SettingsSearchField` ranked by `rankCategories`; while a query is active the
  list falls back to a plain `ListView` and the drag handle greys **in place**,
  so clearing the query does not shift every row sideways.
- **Usage counts** come from one `GROUP BY` per page entry, exposed as
  `CalendarEventService.countByCategory()` — on the **event** service, since
  counting events is that domain's job and reaching this page always means the
  singleton is warm — never a count per row;
  `test/database/query_count_test.dart` is the guard. They are advisory:
  rendered in the row subtitle, refreshed after a delete, and folded into the
  delete confirmation, which at `count > 0` says what will move and suggests
  hiding instead.
- **Mutations fired from a menu callback are never awaited**, so each goes
  through one `_guarded` wrapper that catches and then reconciles with the
  service. A failed write springs the optimistic row back to what is stored
  rather than escaping as an unhandled async error.
- **The reorder chrome is shared.** `ReorderHandle`, `reorderDragProxy` and
  `ReorderLockedHint` live in
  [settings_reorder.dart](../lib/widgets/settings_reorder.dart), used by this
  page and by both reorderable lists in `markdown_settings_page.dart` —
  extracted for the same reason `SettingsSearchField` was. `ReorderHandle`
  keeps `index` (wire it to the list, or null when the list supplies its own
  default handles) separate from `enabled` (the visual grey).
- **Create moved to the app bar** (`IconButton.filledTonal`) from the FAB, so
  it never scrolls away and never collides with the list; creating *during
  capture* stays in `CategoryPickerSheet`.

[`IconPickerSheet`](../lib/widgets/icon_picker_sheet.dart) is searchable on the
same grammar: membership via `matchesSettingsQuery` over
`CalendarIcons.searchTextOf` — the prebuilt folded index, so a keystroke is a
`contains` over static strings and the filter stays synchronous and
undebounced — ordering via `FuzzyRank`, tie-broken by catalog position. An
empty query keeps the grouped sections; an active one renders one flat ranked
`Wrap`. The localized group labels are folded once per sheet open and joined
into the match set, which is how the deliberately unlocalized English keywords
stay reachable in de/ro.

The catalog is **216 entries across 24 groups**, and three things keep it
usable at that size:

- **An exact term outranks every `FuzzyRank` tier.**
  `CalendarIcons.isExactTerm(key, foldedTerm)` is true when the term *is* one of
  the entry's terms — its key read with underscores as spaces, or a whole
  keyword — rather than a fragment of one, and the picker ranks those in a band
  above `FuzzyRank.tierPrefix`. Without it a one-character query is useless:
  `FuzzyRank` scores a prefix of the whole search text, so `a` would rank
  `ac_unit`, `alarm` and `attach_money` above the **letter A**, whose text
  begins with "letter".
- **Recently used.** A section pinned above the catalog holding the last 12
  picked keys, newest first, persisted as CSV through `SettingsService`
  (`getRecentIconKeys` / `recordRecentIconKey`) under
  `SettingsKeys.recentIconKeys`. Unknown keys are dropped on read — an icon may
  be *retired* even though keys are additive-only — and duplicates collapse. It
  is hidden while a query is active, because search results are already the
  shortlist it exists to provide. It is a picker **section**, not an
  `IconGroupId`: the enum stays exactly the groups `groups` declares, and a test
  enforces that.
- **Letters and digits are ordinary entries.** `letter_a`…`letter_z` and
  `digit_0`…`digit_9` carry an `IconData` with **no font family**, so `Icon`
  paints the character in the ambient font and every surface that already
  renders an `IconData` — `DaySummaryEntry.icon`, the day bars, the row avatars
  — works unchanged. There is no `CategoryGlyph` and no `letterFor`. It also
  keeps them out of `--tree-shake-icons`, which subsets only the fonts a const
  `IconData` names; a release build with them present tree-shakes
  `MaterialIcons-Regular.otf` to a byte-identical size. Never give one a
  `fontFamily`.

Every tile carries a `Tooltip` of its key read with underscores as spaces —
216 unnamed buttons is what a screen reader would otherwise get.

### 2.5 Choosing categories at scale

[`CategoryPickerSheet`](../lib/widgets/category_picker_sheet.dart) serves two
arities off one sheet, mirroring `CalendarDatePickerSheet`:

```
CategoryPickerSheet.pickSingle(context, selectedId:)  → String?
CategoryPickerSheet.pickMulti (context, selected:)    → Set<String>?
```

Both render `visiblePlus(initialSelection)` — a hidden category the selection
already carries stays listed, subtitled *Hidden* so it does not read as an
ordinary row. The kept set is the selection the sheet **opened with**, not the
live one: keyed to the live set, un-ticking an archived row deleted it from the
list in the very next build, so the user could not change their mind and the
offered count could fall back under the search threshold mid-query. Both search
through the shared `rankCategories`, above
`AppConstants.listSearchThreshold` (12). There is **no autofocus**: the sheet's
job is picking, and raising the keyboard on every open pushes the list up and
costs a tap to dismiss. `heightFactor` is 0.85 now that a search field sits
above the rows. The title row carries the same `IconButton.filledTonal` add
button the management page's app bar does, and a query that matches nothing
offers to create what was typed — *Create "Dentist"* — through
`CategoryEditorSheet.show(context, initialName:)`.

That editor grows a **soft** duplicate guard: a trimmed name folding equal to
an existing category's label shows a helper line under the field (*"Dentist"
already exists*, or *… but is hidden* when the match is archived — usually
where a user first learns hiding exists) **without blocking Save**. Never a
hard block: a custom *Cardio* beside the built-in one may be exactly what
someone wants. It scans `all`, not `visible`, precisely so the hidden case is
reachable.

**`pickMulti` is semantics-free** — a set in, a set out — so it serves both
filter sheets without knowing which it is:
`UpcomingAgendaFilters.categoryIds` is an **allowlist** (empty = all) and
`CalendarFilterSheet._hidden` a **denylist** (empty = show all); the caller
inverts. **Unlike `CalendarDatePickerSheet.pickMulti` an empty result is not
collapsed to `null`** — empty is a real, meaningful state on both sides, and
swallowing it would make clearing the last row look like a dismissal. The date
sheet's collapse is the thing to not copy by reflex.

Above the same threshold both
[`agenda_filters_sheet.dart`](../lib/widgets/agenda_filters_sheet.dart) and
[`calendar_filter_sheet.dart`](../lib/widgets/calendar_filter_sheet.dart) swap
their per-category `FilterChip` `Wrap` for one shared `CategoryFilterTile`
(leading an overlapping cluster of up to three category colour discs, title
*All categories* or the first names plus *+N more*, trailing chevron) that
opens the sub-sheet. Below it they keep today's chips — short sets are
genuinely better as chips, one tap and no navigation, and a user on the nine
built-ins sees zero change.

Two things about that row are deliberate, both from a 2026-08-30 pass over
device screenshots. **It does not repeat the section label above it**: the
callers already head the section (*Categories* / *Event categories*), and a
card titled the same thing 35dp below was the one place in either sheet that
named itself twice — it read as a rendering bug. The label says what the
section is; the row's title line says what it is *set to*, and there is no
subtitle. And the **leading is a colour cluster, not `category_rounded`**:
every other category surface in the app identifies a category by a coloured
disc, so a lone monochrome glyph made this the one row that looked like
generic settings furniture. The cluster draws from the selection, or from the
whole offered set when `selectsAll` holds (they are all selected, so it is
honest), falling back to the glyph only when nothing is selected at all.
**No surface re-adds a chip row for the selection beneath the tile**: twenty
allowlisted categories would rebuild the exact wall the tile removes, the
subtitle already names them, and the agenda panel's removable
`Categories (N)` chip already undoes them (`restrictiveFilterCount` counts
categories as **one** restriction — that is the pattern, not a rounding
error). `CalendarFilterSheet` keeps its Select all / Clear all header buttons, so the
common "show everything again" reset never needs the sub-sheet. They are one
toggle on `allSelected` (`_hidden.isEmpty`), and their **asymmetry is
deliberate**: Clear all *unions* the visible ids into the denylist, so hiding
everything cannot accidentally un-hide an archived category already denied;
Select all *empties* the denylist outright, archived denials included, because
showing everything is exactly what it says — an archived category's events
already render on the grid in their own colour, and nothing here touches
`is_hidden`. The hazard the union guards is one-directional and has no mirror.
Making Select all subtract only the visible ids instead strands an archived
denial: `_hidden` never empties, the toggle never flips back, and the button
becomes a permanent no-op. (The union is in fact unreachable through the button
— Clear all only appears once `_hidden` is empty — but it is the correct
defensive shape and costs nothing.)

**Bulk selection in the picker (2026-08-30).** Multi mode carries a row under
the search field: `categoriesNSelected` over the whole selection on the left,
**Select all / Select none** on the right, each operating on the *listed* rows
— the filtered set while a query is live, since bulk-editing rows the search
has hidden would change what the user cannot see. Without it, narrowing fifty
categories to two costs forty-eight taps: the allowlist inversion opens every
row already checked, so the picker's very first state is a column of identical
ticked boxes with no count and no way out but one tap per row. Each button is
**disabled where it would be a no-op** (which is exactly Select all in that
opening state), or the enabled tint promises a change that costs a tap to
discover is absent. The agenda's own reset under the tile is worded as a
**verb** — `upcomingClearCategories` is *Show all categories*, not *All
categories*, which was byte-identical to `categoriesAllSelected`, the line the
tile shows when nothing is filtered; the same words sat twice within 100dp
meaning both "your current state" and "tap to return to that state".

Every one of these sheets also carries a `Divider` above its pinned footer.
Content previously bled under the button with no edge, divider or fade, so the
last row was simply sliced and nothing said the list continued.

**Each caller owns both halves of its own inversion.** The agenda's allowlist
seeds the sub-sheet with every offered id when `categoryIds` is empty (empty
already means "all", and the tile above says so — opening it unchecked would
show one state two contradictory ways), and collapses a result covering
everything on offer back to `{}` rather than freezing today's catalog into an
explicit list that would silently exclude every category created afterwards.
The calendar filter inverts its denylist the same way, in the same place. None
of this leaks into `pickMulti`, which stays semantics-free.

A sheet opening a sheet is established here (`EventEditorSheet` →
`CategoryPickerSheet`, `CategoryEditorSheet` → `IconPickerSheet`), and it
preserves `AgendaFiltersSheet`'s invariant: the sub-sheet returns into the
**local draft**, so nothing re-runs the agenda scan behind the sheet until
Apply.

---

## 3. Recurrence engine — [`RecurrenceRule`](../lib/models/recurrence_rule.dart)

A sealed-class hierarchy. Each subtype implements a pure
`bool occursOn(DateTime target, DateTime start, {bool retroactive = false})`
where both date arguments are date-only UTC. The table below describes the
default (`retroactive == false`) behaviour; see §3.3 for what the flag lifts.

| Rule                          | Semantics                                                              |
| ----------------------------- | ---------------------------------------------------------------------- |
| `OneTimeRecurrence`           | Occurs iff `target == start`.                                          |
| `DailyRecurrence(interval)`   | Occurs iff `target >= start && (target - start).inDays % interval == 0`. |
| `WeeklyRecurrence(weekdays, interval)` | Occurs iff `target >= start`, `weekdays.contains(target.weekday)`, and `(weekIndex(target) - weekIndex(start)) % interval == 0`. |
| `MonthlyRecurrence(interval)` | Occurs iff `target.day == start.day` and the whole-month delta is a multiple of `interval` (clamped — Feb 30 → no occurrence). |
| `YearlyRecurrence(interval)`  | Occurs iff `target.month == start.month && target.day == start.day` and `(target.year - start.year) % interval == 0` (Feb 29 in non-leap years → skip). |
| `WorkdaysRecurrence`          | Occurs iff `target >= start`, weekday is Mon–Fri, and **not** a public holiday. |
| `WeekendsRecurrence`          | Occurs iff `target >= start` and weekday is Sat/Sun.                    |
| `PublicHolidaysOnlyRecurrence`| Occurs iff `target >= start` and `PublicHolidays.isHoliday(target)`.    |

**Interval ("every N …").** `Daily`, `Weekly`, `Monthly`, and `Yearly` carry
an `interval` field (default `1`, asserted `>= 1`). `interval == 1`
short-circuits to the original behaviour. Weekly interval phase is counted on
a **fixed Monday-aligned grid** (epoch `2000-01-03`, an ISO Monday) rather
than from each event's start, so an A/B "every 2 weeks" split stays
phase-consistent regardless of the anchor's weekday. The fixed cadences
(`Workdays`, `Weekends`, `PublicHolidaysOnly`) have no interval. All math is
O(1) modular arithmetic on date-only UTC values — no DST hazard, no
allocation on the per-day render path.

### 3.1 Persistence shape

Rules serialize as `(ruleKind: String, rulePayload: String?)`. The payload is
a small JSON object that is **only written when it carries something**:

- `weekdays` — populated by `Weekly` (e.g. `{"weekdays":[1,3,5]}`).
- `interval` — written by any periodic rule **only when `> 1`** (e.g.
  `{"interval":2}`, or `{"weekdays":[1,4],"interval":2}` for an A/B split).

Decoding is defensive: a missing/`<1`/malformed `interval` falls back to `1`,
and legacy payloads (which never carried it) decode unchanged. New rule kinds
add a string constant to `CalendarEventService`'s `_kXxx` set and a case to
`_decodeRule` / `_ruleKind`.

The split-column representation (kind + JSON payload) is deliberately more
forgiving than a single JSON blob: corrupt payloads still let the rule kind
through, and adding a new kind — or a new payload field like `interval` — is a
no-migration change.

### 3.2 Until / `endDate` bound

Added in schema v11. Lives **on `CalendarEvent`, not `RecurrenceRule`**, because
it is orthogonal to every rule shape and would otherwise need to be wired into
each subtype's `occursOn`. The wrapper at `CalendarEvent.occursOn` keeps the
rule subclasses pure and easy to test.

UI rules:

- Editor only shows the "Ends on" picker when `_mode == recurring`.
- `firstDate` of the picker is clamped to the event's start date.
- If the user pushes the start past the existing end date, the end date is
  silently dropped (rather than producing an event with zero occurrences).
- `_onSave` writes `effectiveEnd = recurring ? _endDate : null`, so a
  one-time event can never carry a stale end date.

### 3.3 Scope / `retroactive` (schema v19)

By default a rule never fires before its anchor. `CalendarEvent.retroactive`
lifts that guard, so the rule's periodic phase extends backwards through time —
a yearly check-up added today also shows in every previous year. The editor
presents it as two chips under "Occurrences": **From this date on** (default)
vs **Every year** (yearly rules) / **Always** (everything else).

Like `endDate`, the flag lives **on `CalendarEvent`, not the rules** — it is
orthogonal to every rule shape. Unlike `endDate` it cannot be enforced purely
in the wrapper (the guard is inside each rule), so `occursOn` takes it as a
named parameter and each subtype's guard became
`if (!retroactive && day.isBefore(start))` via the shared `_beforeStart`
helper.

**Why the guard and not a back-projected anchor.** The tempting alternative —
leave the rules untouched and hand them a `start` shifted backwards by whole
periods — is wrong. `MonthlyRecurrence` compares `target.day == start.day`, so
reconstructing a day-31 anchor in a 30-day month rolls over into the next month
and corrupts the phase; a Feb-29 anchor rolls to Mar 1 in non-leap years. The
guard has no such failure mode: every phase test is already correct for a
negative delta, because Dart's `%` is Euclidean and `_weekIndex` floors toward
negative infinity by design.

Scope rules and interactions:

- Only rules with `supportsRetroactive == true` are affected. `OneTime` and
  `SpecificDates` have exact membership and return `false` for it, which is
  what makes the editor hide the chips for one-time events.
- `_onSave` writes `recurring && _retroactive`, mirroring the `endDate` guard,
  so a one-time event can never carry a stale `true`.
- `endDate` still clamps the forward side — a retroactive event is unbounded
  only backwards.
- **`.ics` export stays forward-only.** RFC 5545 cannot express occurrences
  before `DTSTART`, so `IcsSerializer._firstOccurrenceOf` deliberately queries
  the rule without the flag rather than emitting something no consumer could
  represent.
- The agenda scans forward from today, so retroactive occurrences never enter
  it; the day cache and `eventLoader` are unaffected (they already call
  `occursOn` per day).
- Backup keeps version 7: the column is additive and older backups import as
  `false`, which is exactly the behaviour those events had.

### 3.4 Occurrence count / `countOccurrences` + `countStyle` (schema v20–v21)

`CalendarEvent.countOccurrences` is a **display-only** flag: each occurrence
of a periodic rule carries a count label derived from the start date, shaped
by `CalendarEvent.countStyle` (`OccurrenceCountStyle`):

The two values differ in **exactly one thing — where counting starts** — and
the UI says so outright ("Count from 1" / "Count from 0"). Everything else
about them follows from that:

- **`numbered`** = count from 1 (default below yearly) — "Day 1" / "Week 3":
  the start day is occurrence one. Numbering is calendar-based, not
  sequence-based: an every-2-days rule reads "Day 1, Day 3, Day 5" and a
  Mon/Wed/Fri weekly rule labels all three sessions of a week "Week N" — the
  training-program reading.
- **`elapsed`** = count from 0 (default for yearly) — "0 years" / "26 years":
  the start day is zero, so a birth-date anchor makes every later occurrence
  the **age**.

Both render on the start day and both suppress only genuinely pre-start
(retroactive) days, so the origin really is the single difference — that
symmetry is what makes the choice explainable in a chip label. The editor's
live example shows the **first three occurrences** under the current
selection ("Day 1 · Day 2 · Day 3" against "0 years · 1 year · 2 years"), so
the origin is visible before saving rather than discovered on the calendar.

The default is **frequency-dependent** (`_defaultCountStyleFor`), and that
matters: a yearly counted event is an anniversary, and counting one from 1 is
off by one against how everyone reads a birthday — someone born in 2000 has
their 27th *occurrence* in 2026 but turns 26, so "Year 27" reads as a bug
even though it counts correctly. The editor tracks whether the user has
actually tapped a chip (`_countStyleTouched`); until they have, the style
re-resolves when the frequency changes — the same "only re-anchor an implicit
default" rule `_pickDate` applies to the weekday set. A saved event that was
already counting is treated as an explicit choice and never rewritten by the
editor; the one-off repair of rows written under the old flat `numbered`
default was done as a **v23 data migration** instead, scoped to yearly rules
(shorter cadences were already correct).

Mechanics:

- The math is `RecurrenceRule.elapsedPeriods(day, start)` — O(1) date
  arithmetic per rule (days diff / Monday-grid week index diff / month diff /
  year diff), `null` for rules without a periodic unit (one-time, specific
  dates, workdays, weekends, holidays-only). It never touches `occursOn`.
- Formatting is `RecurrenceFormatter.countLabel(event, day, l10n)` — the
  single entry point both surfaces use; it owns the flag check, the style
  switch and the ≤ 0 suppression (`eventElapsedDays/Weeks/Months/Years` ICU
  plurals, `eventNumberedDays/Weeks/Months/Years` unit labels).
- Surfaces: the count label **leads** the day-panel/agenda row subtitle
  ("Week 3 · Weekly · All day" — the count is the headline fact and trailing
  segments ellipsize first), and the detail sheet's next-occurrence chips
  append it ("Sat, May 10 · 30 years").
- Editor: a "Count occurrences" switch shown only for the periodic kinds
  (the `_kindSupportsInterval` set); when on, two style chips appear with a
  live three-sample example line ("Day 1 · Day 2 · Day 3") rendered from
  the same l10n keys, so the choice explains itself. `_onSave` writes
  `recurring && _kindSupportsInterval && _countOccurrences`, mirroring the
  `retroactive` guard. Picking the birthday built-in on a still-one-time
  event pre-fills counting **with the elapsed style** together with the
  yearly rule.
- `.ics` export ignores both fields (RFC 5545 has no equivalent) and backup
  keeps version 7 — additive columns; older backups import as off/numbered.
- v21 is a separate migration from v20 only because v20 had already run on
  devices when the style choice was added; **v23** likewise repairs data v21
  had already written (`count_occurrences = 1 AND rule_kind = 'yearly' AND
  count_style = 'numbered'` → `elapsed`). Both are cases of the same rule:
  never edit a migration that has shipped, add the next one.

---

## 4. Public-holiday subsystem

The calendar engine consults
[`PublicHolidays.isHoliday(day)`](../lib/constants/public_holidays.dart) for
two recurrence rules (`WorkdaysRecurrence`, `PublicHolidaysOnlyRecurrence`)
and also for visual rendering on calendar tiles.

### 4.1 Built-ins are computed, not stored (schema v22)

A profile's holidays are a **pure function of (profile, year)** — that is
what [`HolidaySeeds.forYear`](../lib/constants/public_holidays.dart) is, and
it always was; until v22 the app merely *ran* that function ahead of time and
persisted the results as rows for a rolling 6-year window.

Persisting derived data bought nothing and cost correctness: any year outside
the window had no movable feasts at all (Good Friday in 1991 or 2099 simply
did not exist), and a profile switch had to delete and re-seed rows to stay
honest. So v22 deleted the seeding pass. `PublicHolidays` now computes a
year on first touch and **memoizes** it (bounded at 12 years, cleared
wholesale — rebuilding a year costs microseconds, so an LRU would be more
bookkeeping than it saves), exactly the shape `FastingCalendar` already uses.

Every year in [`CalendarBounds`](../lib/constants/calendar_bounds.dart)
(1900–2100) now resolves fully, Easter-derived feasts included, at a cost of
one Easter computus plus ~15 date constructions per year touched — a month
view touches at most two. There is **no window setting to tune and no
performance cliff to warn about**; both would be configuration over a
non-problem.

Resolution order in `PublicHolidays.holidayOn`:

1. **Overrides** — the user's custom holidays (and any legacy stored
   built-in row) win, so a custom entry can sit on a date the profile
   already claims.
2. **Computed** — `HolidaySeeds.forYear(profile, year)`, unless the date +
   holiday name appears in the suppression set.
3. **Fixed-date fallback** — only while the service has not initialized
   (`_profile == null`), so tests and the first frame still render something
   sensible. Movable feasts are unavailable in that state by nature.

### 4.2 Legislative accuracy: validity years and substitute days

Holidays are law, not arithmetic, so a pure generator needs two corrections
that a naive "compute the date every year" pass gets wrong. Both live inside
`HolidaySeeds`; neither needs a schema change, a setting, or a network call.

**Validity years.** Each holiday created or moved by legislation carries an
inline `if (year >= NNNN)` guard, so browsing a past year does not show an
anachronism. Without them, extending the range to 1900 (§6.5) showed
Juneteenth in 1991 and German Unity Day in 1980. Covered: US (MLK 1986,
Uniform Monday Holiday Act 1971 for Presidents'/Memorial/Columbus,
Thanksgiving 1942, Veterans Day 1954, Juneteenth 2021), UK (New Year 1974,
Early May 1978, spring/summer bank holidays 1971), Germany (Unity Day 1990),
Romania (National Day 1990, Pentecost/Assumption 2008, St Andrew 2012,
Unification Day 2016, Children's Day 2017, Good Friday 2018). The guard sits
next to the date it governs so each region's history reads in one place.

This is a **best-effort curated set covering the clear cases**, not an
exhaustive legislative history — the 1971–1977 US move of Veterans Day to
October is knowingly not modelled, for instance. `generic` and `europe` are
deliberately unguarded: they are curated convenience sets rather than
jurisdictions, so dating them by statute would be false precision.

**Substitute days.** A holiday falling on a weekend earns a statutory day off
elsewhere, and the two rules differ by country, so `forYear` dispatches per
profile after building the base set:

- **UK** — moves *forward* to the next weekday that is not already a bank
  holiday. Order matters: Christmas takes the first free weekday and Boxing
  Day the next, which is what produces the Mon/Tue pair when Christmas falls
  on a Saturday (2021 → 27th and 28th) and the single Tuesday when it falls
  on a Sunday (2022 → 27th, because Monday is Boxing Day itself).
- **US** — Saturday shifts *back* to the Friday before, Sunday *forward* to
  the Monday after. A Saturday New Year is observed on 31 December of the
  **previous** year, so that date is emitted into the prior year's map.
- **Germany, Romania, generic, europe** — no statutory substitution; the day
  is simply lost when it lands on a weekend.

Both the real date and the substitute are emitted, because you want to see
Christmas on Christmas *and* see which weekday is actually off. They are
distinguished by `HolidayOccurrence.observed` → `PublicHolidayInfo.observed`,
which `PublicHolidays.labelOf` renders through the `publicHolidayObserved`
ARB key ("Christmas Day (observed)") — otherwise two identical rows in one
week would be unexplainable. Suppression keys on `(date, name_key)`, so a
substitute can be removed independently of the holiday itself.

### 4.3 The table holds only user deltas

`public_holidays` now stores exclusively what **cannot** be recomputed:

- **Custom holidays** — `name_key = 'custom'` (the `kCustomPublicHolidayKey`
  sentinel) with a non-null `custom_label` and `profile = 'custom'`, so they
  survive every profile switch. Indistinguishable from built-ins for
  recurrence and rendering.
- **Suppressions** — `suppressed = 1` rows (v17), the only durable record
  that a built-in was removed from one specific date.

The v22 migration deletes every other row (`suppressed = 0 AND name_key !=
'custom'`), which is lossless because each one is reproducible. `importData`
applies the same filter: plain built-in rows in an older backup are skipped
rather than restored, since importing them would pin a stale copy of some
other profile's holidays over the computed set. Backup stays **version 7** —
the export shape is unchanged, and a new backup restored into an older build
simply gets re-seeded by that build's seeder.

### 4.4 Removing and restoring a built-in

Removing a holiday (day-summary panel delete action →
`PublicHolidayService.removeOn`) hard-deletes custom rows and **writes a
suppression row** for the computed built-in on that date — with built-ins no
longer stored, that row is the only thing that can persist "not on this
date"; without it the next resolve would hand the holiday straight back.

Restoring (`restoreSuppressed`, backing the "Removed holidays" list in
Calendar Settings via `RemovedHolidaysSheet`, plus the day panel's Undo
snackbar) **deletes** the suppression row rather than clearing its flag: the
holiday itself is computed, so dropping the marker is what brings it back,
and clearing the flag would leave a stored duplicate of derived data behind.

Suppressions are keyed per `(date, name_key)`, so restoring one holiday on a
day that carries two does not resurrect the other. A profile switch deletes
the previous profile's rows including its suppressions — a day removed from
the German set says nothing about the Romanian one.

### 4.5 Religious fasting engine

[`FastingCalendar`](../lib/constants/fasting_calendar.dart) computes fasting
days for four traditions — **Orthodox, Catholic, Muslim, Jewish** — enabled
per user via toggles in Calendar Settings (`SettingsService
.getFastingTraditions`, CSV under `calendar_fasting_traditions`, empty = off,
unknown names dropped for forward compat, cleared by reset-to-defaults).

**Nothing is persisted beyond that setting.** Fasts are fully deterministic
from (year, tradition), so the engine mirrors `PublicHolidays`: a static
sync facade, `configure(traditions)` called from the calendar page's
settings load (no-op when unchanged), then `on(day)` / `isFastingDay(day)`
during builds. Years build lazily (O(365) per tradition, bounded cache of
12 year-maps) and every later lookup is an O(1) map hit — nothing heavy
ever runs inside a cell build or the `eventLoader` path.

The raw date math lives in
[`LiturgicalComputus`](../lib/utils/liturgical_computus.dart) — deliberately
**dependency-free** (no Flutter imports) so a plain `dart run` script can
assert it against externally known dates (it was validated against
2000–2038 Easters both computus, Ramadan 1445–1447, and the Hebrew calendar
anchors RH 5761/5784–5786, Yom Kippur, Pesach, the postponed Tzom Gedaliah
5785, 10 Tevet, Ta'anit Esther). It provides: Gregorian Easter
(Meeus/Anonymous), Orthodox Easter (Meeus Julian + century-aware Julian→
Gregorian offset, shared with `PublicHolidayService` which now delegates to
it), Fliegel–Van Flandern JDN↔Gregorian, the tabular ("Kuwaiti") Islamic
calendar (civil epoch JDN 1948440, ±1 day vs moon sighting — the standard
software caveat), and the full arithmetic Hebrew calendar (molad + all
dechiyot; every public fast is a fixed offset from Rosh Hashanah or from
Pesach, which is always RH(next year) − 163 because Nisan–Elul never vary).

Per-day output is a `FastingInfo(tradition, period, regime)`:

- **Periods** name the fast (Great Lent, Nativity Fast, Ramadan, Yom
  Kippur, …) — localized via sealed switch (`periodNameOf`), never `byKey`.
- **Regimes** are the day's rule: `strict` (post aspru), `oil` (dezlegare la
  vin și ulei), `fish`, `dairy` (Cheesefare), `penitential` (Catholic
  Lent/Advent weekdays), `daylight` (dawn-to-sunset: Ramadan, Jewish minor
  fasts), `full` (Yom Kippur, Tisha B'Av).
- Orthodox rules follow the common printed Romanian calendar: the four
  great fasts with their weekday patterns (Mon/Wed/Fri strict, Tue/Thu
  wine & oil, weekend dispensations), fish on Annunciation/Palm Sunday/
  Transfiguration/Entry into the Temple/St John, first week and Holy Week
  strict, the Dec 20–24 tightening, the three strict single days (Jan 5,
  Aug 29, Sep 14), Cheesefare Wed/Fri as dairy, year-round Wed/Fri fast
  suppressed in the harți weeks (Christmastide, Publican & Pharisee week,
  Bright Week, Trinity week). Apostles' Fast starts Pascha+57 and can
  vanish entirely in late-Pascha years.
- Jewish fasts carry their Shabbat deferrals (17 Tammuz / Tisha B'Av /
  Gedaliah → Sunday, Ta'anit Esther → Thursday).

**Display is configured per tradition**, not globally — Orthodox can tint
the cell in violet while Ramadan draws a green bar. The config model is
[`FastingAppearance`](../lib/models/fasting_appearance.dart), which owns
`FastingTradition`, `FastingDisplayStyle`, `FastingRowPlacement` and
`FastingTraditionStyle` (the same shape as `CalendarAppearance`: enums with
forward-compatible `fromName`, `Equatable`, `copyWith` with `clearX` flags
for the nullable overrides). Each tradition carries:

| Field | Meaning |
| --- | --- |
| `style` | `tint` (default) / `bar` / `strong` / `none` |
| `colorValue` | ARGB override, null = the shared `CalendarColors.fasting` violet |
| `iconKey` | `CalendarIcons` key, null = the tradition's built-in icon |
| `placement` | `first` / `beforeHolidays` / `afterHolidays` (default) / `last` |
| `titleOverride` | replaces the computed period name in the row, null = keep it |
| `description` | extra markdown line under the regime, null = none |

`titleOverride` replaces the period name **outright** (someone who types
"Post" wants it on every Orthodox day, not the specific fast's name) and is
also what the day bar's `semanticLabel` announces. `description` is handed to
`DaySummaryEntry.description`, so it renders through the same clamped
`MarkdownInlineText` path event descriptions use and inherits their rules for
free — money disabled, no tap recognizers, two lines with an ellipsis. Both
text fields normalize blank input to null inside `copyWith`, so clearing a
field *is* the reset and no `clearX` flag is needed for them.

`FastingRowPlacement` exists so the UI never exposes a raw priority — the
enum carries the `DaySummaryEntry.priority` / `DayBar.priority` it maps to
(10 / 120 / 160 / 260), keeping the band layout (events 0–99, holiday 150,
weekend 250) an implementation detail.

How each style reaches the screen:

- `tint` / `strong` — resolved by **`FastingCalendar.cellStyleFor(day)`**
  into a `FastingCellStyle(tint, numberColor)` and handed to
  `CalendarDayCell` as two plain nullable `Color`s. The cell knows nothing
  about traditions or styles, and the resolution (highest placement wins per
  slot; both slots can be filled by different traditions) lives in one
  place. Memoized in a bounded 512-entry day map so `defaultBuilder` never
  re-derives colours for ~42 cells a frame.
- `bar` — `FastingDayBarProvider` emits **one bar per tradition** that asked
  for it, in that tradition's colour at its placement. The check is per
  tradition, not a global gate.
- the day panel always gets one `FastingSummaryProvider` row per active
  tradition — configured icon, colour and placement — titled with the period
  and subtitled with the regime ("Postul Crăciunului · Dezlegare la pește").

Appearance is **display-only**: `configure()` drops just the cheap per-day
cell-style memo when it changes and never touches the computed year maps,
which only invalidate when traditions or the Orthodox scope options move.

Persistence is one key, `calendar_fasting_appearance`, holding a **JSON**
object keyed by tradition name. It started as a delimited
`tradition:style|argb|icon|placement;…` record, which was safe only while
every field was an enum name, an integer or an icon key — the moment free
text (title, description) entered, any separator the user typed would have
corrupted the row, and hand-rolled escaping is exactly the thing that
silently eats one person's data. `decode` still reads the delimited form
(detected by the leading `{`) so nothing written before the switch is lost.

Whatever the shape: every field degrades to its default independently,
unknown traditions are dropped, malformed JSON yields defaults instead of
throwing (a corrupt settings row must never keep the calendar from opening),
and when the key is absent the retired global `calendar_fasting_style` seeds
every tradition. Round-trip (including text carrying `;` `:` `|` `"` `\` and
newlines), legacy decoding, migration and junk-degradation were all verified
with a throwaway harness.

**Editing UX**: each enabled tradition gets an indented "Appearance" row
under its switch, summarising `style · placement`, opening
[`FastingStyleSheet`](../lib/widgets/fasting_style_sheet.dart). The sheet
applies **live** via `onChanged` (the settings page persists on every tap)
rather than gating behind Save — it is a settings surface, so dismissing
must never mean "discard". It leads with a preview showing both halves at
once: a sample day cell carrying the grid treatment next to the day-panel
row it produces, title/description included. Colour and icon reuse the app's
existing colour picker (`ColorSwatchPicker`, see the 2026-09-02 addenda) / `IconPickerSheet`; the preview resolves its
icon from the sheet's own draft, because the engine only learns about a
change after the page has persisted and reconfigured it, and it renders the
description as plain text — pulling the markdown builder into a settings
sheet to show two lines is not worth the dependency.

The two text fields debounce their `onChanged` by 400 ms (discrete controls
still write through immediately) so typing a description does not queue one
settings write per keystroke, and the pending write is flushed in `dispose`
— leaving inside the debounce window must not lose the last keystrokes. The
same shape as the agenda search field in `CalendarBottomPanel`.

**Orthodox scope option** (shown only while Orthodox is enabled):

- *Multi-day fasts* (`calendar_fasting_orthodox_great_fasts`, default on) —
  turning it off drops the four great fasts, the strict single days and
  Cheesefare, leaving only the weekly rule, which then applies year-round.

**The personal schedule** ("Your practice" on the Fasting settings page since the settings rework's S4, 2026-10-31 — "My practice" on Calendar settings before; `FastingScheduleSheet`; its row disabled, never hidden, until
**any** tradition is enabled) is one `FastingSchedule` persisted as JSON under
`calendar_fasting_schedule`:

- *Weekdays* — default Wednesday+Friday, but any set works (some keep only
  Wednesday, some add Monday) and clearing them all disables the weekly rule.
  The harți (fast-free) weeks still suppress whatever days are chosen.
- *Weekday scope* (2026-08-22) — `weeklyOnly` (default, and everything that
  shipped before it) gates only the year-round weekly rule, so Great Lent
  keeps its Thursdays; `allFasts` gates every mark, so a Wed/Fri practice
  keeps Great Lent on Wednesdays and Fridays only. Subtract-only like
  everything else here: it removes days, never invents one, and `forceDates`
  still wins on a weekday that is turned off.
- *Months* — which months the practice is kept in, default all twelve. **A
  month turned off is never marked, whatever the fast** (2026-10-26). Until
  then a month scope mirrored the weekday one, `weeklyOnly` by default, and a
  December turned off still filled with the Nativity Fast — read as a bug
  twice; `decode` ignores the `monthScope` key and `encode` keeps writing it
  as `allFasts`, the value under which those builds draw this engine's grid.
- *Exception dates* — `skipDates` (never marked) and `forceDates` (always
  marked, emitted as `FastingPeriod.personalFast` attributed to the first
  enabled tradition); each is capped at 200 and the two are kept disjoint,
  force winning — over a month turned off too.

**Where the practice is applied (2026-10-26):** every `_build<Tradition>`
returns the tradition's own calendar untouched by the practice — the Orthodox
weekly rule on every unclaimed, non-harți day, the Catholic abstinence on every
unclaimed Friday — and `FastingSchedule.keeps(day, weeklyRule:)` is the **one**
place it subtracts: a month turned off or a skipped date refuses the day; a
weekday turned off refuses the weekly rule (`FastingPeriod.isWeeklyRule`:
`weekdayFast`, `fridayAbstinence`) and, under `allFasts`, everything else.
`_buildYear`'s `merge` probes it once per produced entry (no second
traversal); `_applyForcedDays` adds the forced dates after. Never read the
schedule inside a tradition builder again — that is how a month turned off
could still fill with a great fast.

The schedule may **subtract** from a tradition's own weekly rule but never
**invent** days it does not have, by construction: the Catholic builder only
ever emits Fridays, so dropping Friday silences the year-round abstinence
while adding Monday marks nothing Catholic. Lent/Advent Fridays and Good Friday
are seasonal, not weekly, and survive either way.

Migration: an absent `calendar_fasting_schedule` falls back to the retired
`calendar_fasting_weekdays` CSV, which is read but never written again. That
CSV's **absent** (traditional default) vs **empty string** (deliberate "none")
distinction is resolved in `SettingsService.getFastingSchedule`, which passes
the raw value — `''` included — as `legacyWeekdayCsv`; `FastingSchedule.decode`
treats `null` and `''` differently and must keep doing so.

---

## 5. Persistence layer

### 5.1 Schema (v14)

#### [`CalendarEvents`](../lib/database/tables/calendar_events_table.dart)

| Column              | Type     | Null | Notes                                                                |
| ------------------- | -------- | ---- | -------------------------------------------------------------------- |
| `id`                | TEXT     | PK   | UUID v4.                                                             |
| `title`             | TEXT     | NN   | ≤ 120 chars enforced in UI.                                          |
| `category`          | TEXT     | NN   | Stores enum `name`, decoded with fallback to `other`.                |
| `start_date`        | INTEGER  | NN   | Epoch ms. Date-only UTC by convention.                               |
| `all_day`           | INTEGER  | NN   | Boolean. Write-time mirror of `time == null`; ignored on read.       |
| `icon_key`          | TEXT     | YES  | Optional icon override.                                              |
| `rule_kind`         | TEXT     | NN   | `oneTime` / `daily` / `weekly` / `monthly` / `yearly` / `workdays` / `weekends` / `holidaysOnly`. |
| `rule_payload`      | TEXT     | YES  | JSON; carries `weekdays` (weekly) and/or `interval` (when > 1).      |
| `end_date`          | INTEGER  | YES  | **v11**. Inclusive Until bound (epoch ms).                           |
| `start_minute`      | INTEGER  | YES  | **v11**. Time-of-day start (minutes since local midnight).           |
| `duration_minutes`  | INTEGER  | YES  | **v11**. Optional event duration in minutes.                         |
| `description`       | TEXT     | YES  | **v12**. Free-form markdown notes; length is a UI setting, not a schema constraint (§6.6). Acts as the **template** when per-occurrence descriptions are on. |
| `note_id`           | TEXT     | YES  | **v14**. Optional link to a workout note (`notes.id`).               |
| `retroactive`       | INTEGER  | NN   | **v19**. Boolean, default 0. Lifts the rule's pre-start guard (§3.3).|
| `count_occurrences` | INTEGER  | NN   | **v20**. Boolean, default 0. Occurrences carry a count label (§3.4). |
| `count_style`       | TEXT     | NN   | **v21**. `numbered` / `elapsed` — label shape; column default `numbered`, editor default is frequency-dependent (§3.4). |
| `created_at`        | INTEGER  | NN   | Epoch ms (UTC).                                                      |
| `updated_at`        | INTEGER  | NN   | Epoch ms (UTC).                                                      |

#### [`PublicHolidaysTable`](../lib/database/tables/public_holidays_table.dart)

| Column         | Type     | Null | Notes                                                  |
| -------------- | -------- | ---- | ------------------------------------------------------ |
| `date`         | INTEGER  | PK   | Epoch ms at UTC midnight. Composite PK with `name_key`. |
| `name_key`     | TEXT     | PK   | Built-in enum name or `custom`.                        |
| `profile`      | TEXT     | NN   | **v13**. Owning `HolidayProfile.name`, or `custom`.    |
| `custom_label` | TEXT     | YES  | Required iff `name_key == 'custom'`.                   |
| `suppressed`   | INTEGER  | NN   | **v17**. Boolean; marks a built-in removed from a date. |

Since **v22** the table holds only user deltas — custom rows and
suppressions (§4.3). Built-ins are computed, never stored.

### 5.2 Migrations

[`DatabaseMigrations`](../lib/database/migrations/database_migrations.dart)
follows the project rule that migration SQL is **frozen at the migration's
moment in time** — never relies on the live Drift declaration. This avoids
regressions when columns are added later.

Calendar-relevant steps:

- **v9 → v10**: Creates `calendar_events` and `public_holidays` with raw
  `CREATE TABLE` and adds the calendar indexes.
- **v10 → v11**: Adds three nullable columns
  (`end_date`, `start_minute`, `duration_minutes`) via `ALTER TABLE … ADD
  COLUMN`. Idempotent: introspects `PRAGMA table_info(calendar_events)` and
  skips any column already present.
- **v11 → v12**: Adds the nullable `description` column (same idempotent
  `PRAGMA table_info` guard).
- **v12 → v13**: Holiday-profile support (rebuilds `public_holidays`); not a
  `calendar_events` change.
- **v13 → v14**: Adds the nullable `note_id` column (same idempotent guard).
  `NULL` preserves the historical "no linked note" semantics, so existing
  rows are unchanged.

Fresh installs use `m.createAll()` from the live Drift declaration, which
already includes every column above — no migration runs. The recurrence
`interval` needed **no migration**: it is encoded inside the existing
`rule_payload` JSON.

### 5.3 [`CalendarEventDao`](../lib/database/daos/calendar_event_dao.dart)

Thin Drift DAO: `getAll`, `upsert`, `tombstoneEventCascade`, `tombstoneAll`
(since 2026-10-23, readiness R4: "Delete all events" tombstones every live
own row across the five event tables under one HLC and returns the event ids
whose alarm registrations the service then drops; `deleteAll` survives for
the backup import alone). No recurrence-aware queries — recurrence math is
always done in Dart against the in-memory cache.

### 5.4 [`CalendarEventService`](../lib/services/calendar_event_service.dart)

Singleton (registered with `DatabaseLifecycle` so it resets when the user
switches DBs). Responsibilities:

- **Load on init** — pulls all rows once into `List<CalendarEvent> _cache`.
- **Synchronous reads** — `events` getter returns the unmodifiable cache so
  `CalendarBloc.eventsForDay` can expand recurrences with no async hops. The
  bloc additionally **memoizes** the per-day result (see §6.1), so each
  distinct day is scanned at most once per event-set / filter generation.
- **Mutations** — `upsert` and `deleteById` go through the DAO and then
  patch the in-memory cache so the calendar UI sees the change instantly.
- **Date-only normalization** — `startDate` and `endDate` are forced through
  `_dateOnlyUtc` on every write so equality / ordering is timezone-stable.
- **Backup parity** — `exportData()` and `importData()` mirror the row shape
  for inclusion in the app-global backup (see §7).
- **Rule serialization** — kind/payload codec, isolated in this service so
  the rest of the app stays in domain types.

### 5.5 [`PublicHolidayService`](../lib/services/public_holiday_service.dart)

Companion singleton:

- **Seeds** the 6-year window on first launch and on every subsequent launch
  via `insertIfMissing`.
- **Publishes** a `Map<DateTime, PublicHolidayInfo>` to
  `PublicHolidays._cache` plus the inclusive `(minYear, maxYear)` window.
- **Mutates** via `addCustom` (writes `name_key=custom` rows) and
  `removeOn(date)` (suppresses any holiday on that day).
- **Backup parity** — `exportData()` / `importData()` round-trip every row
  shape verbatim (see §7).

---

## 6. UI surfaces

### 6.1 Calendar page

Backed by `table_calendar 3.2.0`. Tile rendering consults
`PublicHolidays.holidayOn` for holiday badges and
`CalendarBloc.eventsForDay(day)` to draw event chips.
`CalendarBloc.eventsForDay` is synchronous and **memoized**: the first call
for a day iterates the cached event list and calls `event.occursOn(day)`,
then stores the result in a bounded per-day map (`_dayCache`,
`CalendarCacheLimits.maxDayCacheEntries` 512; since S13 of the scalability
roadmap a miss past the cap evicts the oldest day outside the seven-month
window, never a wholesale clear, and a day outside the window validates only
the candidates `EventWindowIndex` returns — the recurring events plus that
month's one-time events). The cache is invalidated **only**
by the handlers that change the inputs to the expansion —
`LoadCalendarEvents`, `CreateCalendarEvent`, `UpdateCalendarEvent`,
`DeleteCalendarEvent`, and `ChangeCalendarFilters`. Day-selection, focus,
and format changes deliberately keep the cache warm, so the common case
(tapping around a month, toggling month/2-week/week) is an O(1) map lookup
per cell instead of an O(N) recurrence scan. The same cached path also feeds
the bottom day-summary panel, so there is a single recurrence-expansion code
path (the old uncached `CalendarPageLoaded.selectedEvents` getter was
removed).

**Header** (`headerTitleBuilder`, chevrons still table_calendar's). Three
controls share one row between the chevrons:

- the **month title opens
  [`MonthYearPickerSheet`](../lib/widgets/month_year_picker_sheet.dart)** —
  see below. Its wheels carry a day too, so a pick is a full date: the page
  dispatches `SelectCalendarDay` (focus **and** select), moving the panel
  below with it, and opens the sheet on the current `selectedDay`.
- the **Today button** stays the original plain, unfilled icon button,
  positioned to the left of the title.
- the **month net** (`Δ`, money-ledger sum for the focused month) sits after
  the title. Today, title, and net form one cluster centered as a block via
  `mainAxisAlignment.center` — the title is not dead-center of the full
  header, matching the pre-existing layout feel.

The default chevron padding/margin is overridden to 40dp touch targets
(table_calendar's default claims 64dp each, a third of a phone's width for
two arrows the user can also swipe). Only the title text is `Flexible` with
an ellipsis under pressure — the Today button and the net stay at their
intrinsic size.

#### [`MonthYearPickerSheet`](../lib/widgets/month_year_picker_sheet.dart)

A full-date picker for jumping the calendar — distinct from
`CalendarDatePickerSheet` (§6.5), which is the grid used for event date entry.
One screen, no drill-down (a day → month → year drill was built here once and
rejected outright), with two input modes behind a toggle pinned top-right:

- **Wheels** (default): three `ListWheelScrollView`s side by side — day |
  month | year (the dd/mm/yyyy order, so both modes read the same way) — that
  scroll up/down independently, so a flick crosses days, months or decades
  without leaving the screen. `Apply` commits the centred rows. The **day
  wheel is bounded by the month** (`_daysInMonth`, `day 0` of next month —
  leap-aware); when the month or year moves the day is clamped back inside it
  (`_clampDayToMonth`: Jan 31 → Feb → 28/29) and the day wheel is realigned by
  a post-frame `jumpToItem`, because its child count shrinks in the same
  build. Kept intentionally quiet after an over-designed version was rejected:
  one faint `surfaceContainerHighest` band marks the selected row, a
  `ShaderMask` fades the top/bottom edges so it reads as a wheel and not a
  clipped list, and the only accent is the selected label's colour.
- **Typed**: a single text field, canonical form `dd/mm/yyyy` (the hint), with
  forgiving parsing (`_parse`). Separators and order are free-form:
  `15/08/2026`, `15.8.2026`, `2026-08-15` all give the 15th (a 4-digit year on
  either end fixes d/m/Y vs Y/m/d — the month is the middle number). Shorter
  forms work too: `08/2026` keeps the wheel's day, `15 august 2026` /
  `15 aug` read the day next to a named month, a bare `2026` keeps month+day,
  a bare number `>12` is taken as a day. Impossible days (`31/02`) clamp to
  the month length. Unparseable input and out-of-range years surface as field
  errors instead of silently doing nothing.

`Apply` commits either mode; `Today` moves the wheels to the current date
(animated) rather than closing, so it composes with a manual tweak. The
mode-toggle icon shows a keyboard in wheel mode and `calendar_month` in typed
mode (a `filledTonal` button — the earlier `view_day` icon was rejected).
Month names come from `intl` + `toBeginningOfSentenceCase` (locales like
Romanian spell them lowercase), never an ARB matrix. The mode switch is
wrapped in `AnimatedSize`, because typed mode is shorter than the wheels and a
fixed height would overflow with the keyboard up; the keyboard inset is read
from the **sheet's** context, not the caller's, since only that one rebuilds
when the keyboard opens.

### 6.2 Day list

Tapping a date opens a list of that day's events. Each tile is colored by
category, optionally overridden with a custom icon. When fasting traditions
are enabled (§4.4) the list also carries one violet row per tradition naming
the fast and the day's rule. The whole bottom panel sits inside a
`SafeArea(top: false)` so its last rows clear the device's system
navigation bar instead of rendering underneath it.

Rows carry the event's **description** below the scheduling line, rendered as
markdown and clamped to two lines with an ellipsis (`MarkdownInlineText`, §6.6),
plus a small notes icon next to the title when one exists. The agenda inherits
this by construction — both surfaces render `EventSummaryProvider` entries, and
that sharing is deliberate.

Tapping a row — in the day panel **or** the timeline, which render the same
day and so must agree — opens the **read-only**
[`EventDetailSheet`](../lib/widgets/event_detail_sheet.dart) — since
2026-09-26 the editor's twin (design record
[`event-detail-sheet-redesign-roadmap.md`](event-detail-sheet-redesign-roadmap.md),
the addendum of that date): the same chrome, the editor's groups in the
editor's order with the editor's glyphs — the title row with the category as
its caption, the description in full, WHEN, OCCURRENCES, ALERTS, DETAILS —
under the read rule that a row exists only while it carries a fact.
Editing is one button away: `EventDetailAction.edit` opens the full editor
sheet and `.editDescription` opens a dedicated full-screen sheet for just
that field (§6.6 and the 2026-08-31 addendum) — both reopen this sheet on
return, so a follow-up glance costs no extra tap. `.skipOccurrence` cancels
the occurrence with Undo, and opening the linked note routes through the
page's existing resolver.
"Read-only" has one exception: description checkboxes on **single-occurrence**
events (or with per-day descriptions on) toggle in place and write back
through `onEventChanged` / `onOccurrenceChanged` (§6.6).

### 6.3 [`EventEditorSheet`](../lib/widgets/event_editor_sheet.dart)

A bottom-sheet form (`heightFactor: 0.92`) in the app's **grouped-row
grammar** since the 2026-09-25 redesign (design record:
[`event-editor-redesign-roadmap.md`](event-editor-redesign-roadmap.md); the
row primitives live in [`form_rows.dart`](../lib/widgets/form_rows.dart) on
`RowMetrics` and `SurfaceRoles`). The route is transparent and
`enableDrag: false`; the sheet paints its own `pageGround` ground with a 28 dp
top radius, a 22 dp handle strip and a 48 dp header — one leading icon,
a **left-aligned** title, a stock `FilledButton(Save)` — with a hairline that
appears under the header once the body has scrolled. Rows sit in rounded
`rowGroup` cards with hairlines between them; there is no `Card`, no
elevation, no per-field label line and no hint paragraph anywhere. A row's
glyph names its field; only the title row's `EventAvatar` (the agenda card's
disc) previews the event. A `label … value` pair is a `Wrap`, so a long value
drops under its label instead of ellipsizing.

**Capture group** (no label):
1. **Title** — beside the event avatar; wraps (`maxLines: null`, newlines
   denied, Done on the keyboard), `maxLength: 120` with a counter from 100
   characters. Autofocused on a **new** event only (D4).
2. **Category** — `CategoryPickerSheet.pickSingle`; the birthday built-in
   still pre-fills yearly recurrence with counting on a still-one-time event.
3. **Icon & color** — value `Default`/`Custom` beside a dot in the event
   colour; opens [`EventLookSheet`](../lib/widgets/event_look_sheet.dart):
   an Icon row previewing the draft (reset via `refresh_rounded`), the whole
   palette (`ColorSwatchPicker(collapsible: false)`) and the Tint row,
   disabled rather than hidden without a colour. Done returns an
   `EventLookDraft`, cancel changes nothing.
4. **Description cell** — the same re_editor surface as before (§6.6), now
   **one line (48 dp) to ten lines (246 dp), then scrolling inside**: a
   `_DescriptionBox` render object lays the editor out and reads the fork's
   `CodeScrollController.contentHeight` inside its own layout pass (up to
   three passes), relaid out off the `_descriptionRevision` relay, so the
   box is right in the frame of the keystroke. Empty it reads `Add description`; the expand icon (and the preview
   toggle while live rendering is off) are overlay buttons; the counter shows
   from 90 % of the limit and turns red over it, with the over-limit line
   under the cell and Save disabled (grandfather rule unchanged). The scope
   strip (All days / This day, Reset day) sits above the editor. Past ten
   lines a scroll rail shows in the button gutter, and the form follows the
   caret while the cell is being typed in (addendum 2026-09-30).

**WHEN** (`eventSectionWhen`):
5. **Date rows** — one date: a `Date` row through the single picker; two
   or three one-off dates: one row per date with a ✕ each (D9), re-picked
   through the multi picker on tap; four or more: one bundled `Dates ·
   10 dates · Sep 25 – Oct 16, 2026` row that opens the multi picker's month
   grid, so the group keeps one height from four dates to three hundred;
   recurring: `Start date`. An **Add date** action row follows for one-time
   events.
6. **All day** switch, then `Starts` / `Ends` sub-rows (the end's ✕ clears
   it; `Ends next day` past midnight), both under `ValueChangeHighlight`.
7. **Repeat** — value `Does not repeat` for both one-time shapes, else the
   `RecurrenceFormatter` label (with ` · also before` and ` · until {date}`);
   opens [`EventRepeatSheet`](../lib/widgets/event_repeat_sheet.dart): a
   radio group of the eight kinds plus a dependent group (Repeat every
   stepper, weekday circles with a caption reading the picked days back or
   the error, Ends with its ✕, the two-line "Also before the start date"
   switch). The sheet edits a plain `EventRepeatDraft`, never a
   `RecurrenceRule`, keeps a **constant height for every kind** (an invisible
   weekly template sizes the dependent area) and disables Done while weekly
   has no weekday; `_buildRule()` and `_initRecurrenceFrom` remain the only
   encoder and decoder.

**OCCURRENCES** (`recurrenceScopeLabel`, only while the rule has many
occurrences): Count occurrences with its style chips and live example, Track
presence with the Assume present / Assume absent chips and the `Absent from`
sub-row (editing only), the Day rail **menu** (while the rail is drawn),
Separate description per day (switching it on while editing a day reveals the
scope strip and scrolls it into view), and Skipped days when editing.

**ALERTS** (`eventAlerts`): one row per alert whose value is `Reminder` or
`Alarm` (D13) with a ✕; Add alert (hidden at the cap); Remove after it rings
for a one-time event with an alarm.

**DETAILS** (`eventSectionDetails`): Priority as a **menu** behind a fixed
flag glyph (D12); Linked note (`None`, an empty value while the title loads,
the title, or `Not found` in red with the full `eventLinkedNoteMissing`
sentence as its semantics label).

**Actions** (no label): Save as template, then Delete event (editing only,
confirmation unchanged).

**Leaving with unsaved changes (D20).** Close, back, the system back gesture,
the barrier tap and the sheet's own drag all run one guard: a form whose
`_fingerprint()` still matches the one captured at the end of `initState`
leaves at once; a dirty one gets an `AlertDialog` (`unsavedChanges` ·
`keepEditing` / `discardChanges`) between the gesture and the pop. Back still
pops `EventEditorBack` and close `null`; Save never goes through the guard.
Because the route's own drag pops without consulting `PopScope`, the sheet
owns the gesture on its handle strip and header: the content follows the
finger through a `Transform.translate`, a fling over 700 px/s or an offset past
a quarter of the sheet's height dismisses (dirty forms snap back first, then
ask), anything else snaps back. The Repeat and Icon & color sheets stay
unguarded — each is one tap to redo.

`_canSave` requires a non-empty title, for weekly at least one weekday, and
both description scopes within their limits.

### 6.4 Validation rules currently enforced by the editor

- Title trim non-empty.
- Weekly weekday set non-empty.
- Until date ≥ start date (clamped via `firstDate`).
- Start date moving forward past Until silently clears Until.
- The multi-date picker cannot confirm an empty set (Save is disabled), so a
  one-time event always keeps at least one date.
- The Repeat sheet cannot confirm a weekly draft without a weekday (Done is
  disabled), and `_canSave` keeps its own check regardless.
- A dirty form asks before it is left (close, back, system back, barrier tap,
  drag); a clean one leaves silently.

### 6.5 [`CalendarDatePickerSheet`](../lib/widgets/calendar_date_picker_sheet.dart)

The in-app replacement for `showDatePicker`, so date entry happens on the same
grid as the rest of the calendar. Two modes:

- `pickSingle` → `DateTime?`; tapping a day confirms immediately.
- `pickMulti` → `Set<DateTime>?`; days toggle, and Save returns the edited
  set. Never returns empty. Since 2026-09-25 (later) it is the **Dates sheet**:
  three views over one set (Month to pick, Year to see and travel, List to
  review and remove), a summary line under the header in every view, and a
  footer that repeats the picked dates forward — see the addendum of that
  date at the end of this document.

It renders through `CalendarDayCell` / `CalendarDayBars` with the user's
`CalendarAppearance` (week start, accent, today style, week numbers), so it
cannot drift from the real grid, and it reuses the same collision-free row
height formula. An optional `dayLoad` callback draws a neutral "busy" bar on
days that already carry events — the calendar page passes
`CalendarBloc.eventsForDay`, which is the memoized O(1) lookup, so the picker
issues **no** extra queries.

This sheet picks **days**. Jumping the calendar to another month/year is a
different job with a different surface —
[`MonthYearPickerSheet`](../lib/widgets/month_year_picker_sheet.dart) (§6.1),
which the header's month title opens (`_openMonthYearJump`), exactly like the
calendar page's own header. In single mode its Apply confirms the
wheeled/typed date outright (the wheels carry a full date; re-tapping it on
the grid would be redundant); in multi mode it only jumps the grid there —
day toggling stays a grid gesture so a navigation intent can never edit the
set. Do **not** re-inline month/year *stages* into this sheet itself: that
was tried and turned a date-entry surface into a navigation maze. Linking
out to the dedicated jump surface is the sanctioned composition.

The appearance is **passed in** (page → editor sheet → picker), not re-read:
`getCalendarAppearance()` is one bulk read since 2026-09-01 (it was eleven sequential settings reads before), and resolving it
after the first frame visibly re-lays-out the grid because week start and row
height both move. The page already holds a current copy and refreshes it when
returning from settings. The colour palette threads the same way (page →
bottom panel → rows) for the same reason plus staleness: a panel-local load
would happen once in `initState` and never see an edit.
`CalendarAppearance.showRecurrenceLabels` (a Calendar Settings switch,
default on) rides the same object and threads page → bottom panel →
`EventSummaryProvider` / `AgendaListView`: off, row subtitles drop the
repeat-pattern segment ("Daily", "Every 2 weeks", …) — for timed routines it
reads as redundant next to the time. Count labels (§3.4) and times stay.

Its mode enum is `CalendarDatePickerMode` — **not** `DatePickerMode`, which
`material.dart` already exports; the collision compiles inside the declaring
file and breaks any file importing both.

The multi mode deliberately knows nothing about *why* the dates matter (it
takes a set, returns a set). That is what lets the same surface later drive
per-occurrence skip dates without a UI rewrite.

#### Navigable range — [`CalendarBounds`](../lib/constants/calendar_bounds.dart)

**1900-01-01 … 2100-12-31**, one constant shared by the grid
(`_CalendarTable._firstDay/_lastDay`), both day pickers and the month/year
jump wheel. Single source of truth on purpose: a date the user can anchor an
event on must also be a date they can browse to, and the two drifting apart
is what made a 1991 birth year unreachable while the age count depended on
it.

The **1900 floor is the computus domain floor**, not a guess: the Julian
calendar's lag behind the Gregorian became 13 days in 1900 (12 through the
1800s), and that 13 is exactly what
`LiturgicalComputus.julianToGregorianOffset` returns for the 1900–2099
window, degrading to a flat 13 below it. Flooring at 1900 means every
Orthodox-Easter-derived holiday and fasting date stays correct instead of
silently landing a day off. Do not lower it without fixing that function.

Range width is **free at runtime**, which is why the old narrow windows
bought nothing:

- `TableCalendar` pages months through a lazy `PageView`; only the visible
  month is built (2412 months in range, ~1 built).
- The year wheel is a `ListWheelChildBuilderDelegate` — 201 rows, built as
  they scroll into view.
- `FastingCalendar` computes a year on first touch (O(365) of O(1) date
  math) and memoizes it, bounded at 12 years.
- `PublicHolidays.holidayOn` answers years outside the seeded window
  (current year + 5) from a **static fixed-date map** — one map probe, no
  database, no seeding. Browsing 1991 shows its fixed holidays (Christmas,
  New Year…) and no Easter-derived ones, exactly as it already did for any
  past year inside the old 2000 floor.

### 6.6 Markdown in descriptions

Descriptions are stored as **raw markdown source** and rendered on demand.
Nothing pre-rendered is persisted or cached in the database.

- **Rows** (day panel, agenda) use
  [`MarkdownInlineText`](../lib/widgets/markdown_inline_text.dart): the same
  `LineBasedMarkdownBuilder` as the preview — there is one grammar in this app
  and this adds no second one — with display-only adjustments. Headings render
  at body size via the new `LineMarkdownStyle.flattenHeadings`, blank lines are
  dropped and only the first 3 lines are kept, and **every tap callback is
  null**, which is what keeps the builder from allocating a single
  `TapGestureRecognizer` and makes the spans inert, cacheable and safe to drop.
  A process-wide memo (128 entries, oldest-inserted evicted first) is keyed on
  the raw source and invalidated wholesale when the render config
  (`brightness`, `fontSize`, colour, `palette.source`, `primary`) changes. The
  **hit path allocates nothing** — this runs in `build` for every visible row
  on every scrolling frame, so the config is compared field-by-field instead of
  through a composed key string, and the line-collapsing pass only runs on a
  miss.
- **Detail sheet** (and the editor's fallback preview) use
  `SimpleMarkdownPreview` — full fidelity, no flattening.
- **The editor sheet's description is a real re_editor surface.** It builds a
  `ListAwarePasteController` over a `CodeLineEditingController` whose
  `spanBuilder` is a sheet-owned `MarkdownEditorSpanBuilder`, hosted in the
  note editor's `ModernEditorWrapper` (`showScrollIndicator: false`). That is
  what makes live rendering, tap-to-toggle checkboxes, list continuation, Tab
  indent, ghost runs and the selection toolbar behave identically in both
  places without a second implementation. The whole stack is created and
  destroyed with the sheet; a ≤ few-dozen-line description makes the span
  builder's incremental line index and LRU memos effectively free. The global
  **live markdown rendering** setting is honoured, and a late-resolving
  setting is applied with `configureColors` + `forceRepaint()` — **never** by
  remounting the editor, which crashes re_editor's controller-delegate handoff
  mid-initialization (the same rule the note editor documents for money
  config). The editor box is height-bounded (120–260 px) because a
  `CodeEditor` owns its own scroller and cannot be unbounded inside the
  sheet's `SingleChildScrollView`; taking focus scrolls it into view, since a
  `CodeEditor` is not an `EditableText` and nothing does that automatically.
- **`EventDescriptionSheet` (2026-08-31) reuses that exact stack full-screen**,
  away from the 120–260 px box and the form's own `SingleChildScrollView` —
  two nested scrollers fighting a drag is what made writing there feel bad,
  not any gap in markdown capability. The editor is `Expanded`, the sheet's
  only scrollable. Two entry points re-resolve which text they are editing
  rather than carrying a payload, so a quick edit and a checkbox tick can
  never target different places: the editor sheet's expand icon (seeded
  from the **active scope only** — `_scope` stays behind in the form, which
  keeps the sheet pure and the copy-on-write logic in one place) and the
  detail sheet's description-card pencil (`EventDetailAction
  .editDescription`). Its markdown bar is **permanently docked, not
  focus-gated** like the inline field below — the description is the whole
  screen, so a stable footer beats a vanishing one — which is why its
  `max(viewInsets.bottom, viewPadding.bottom)` clearance wraps the **whole
  sheet** rather than a scrollable, the `CalendarFilterSheet` shape of that
  rule. Money stays disabled **by omission**: neither `ModernEditorWrapper`
  nor the span builder constructor takes a money parameter here, so never
  add one by copying the note editor's wiring. See the 2026-08-31 addendum
  for the full mechanics (quick-edit routing, the back-button reopen loop,
  the blank-vs-reset distinction).
- **The markdown bar appears on description focus**, below the sheet's scroll
  view (so the form never shifts), reduced to `splitEnabled: false`, no
  settings / reorder, and undo+redo+paste as its only utility buttons.
  Shortcuts come from the app-wide `MarkdownBarBloc`'s active profile, with
  **counter-bound shortcuts filtered out** — `{c1}` resolves against a note
  context an event does not have. Ghost / colour-slot shortcuts route through
  the shared
  [`MarkdownShortcutInserter`](../lib/controllers/markdown_shortcut_inserter.dart),
  extracted from the note editor so both surfaces keep one implementation.
- **Checkboxes toggle only where "checked" has one meaning.** In the editor
  sheet, tapping a task box edits the buffer and persists on Save like any
  other keystroke. In the read-only detail sheet, tapping is enabled when
  `event.rule is OneTimeRecurrence` (the tick edits the event directly) **or**
  per-occurrence descriptions are on (the tick materialises `widget.day` and
  leaves every other day alone) — a repeating event with the setting off is
  the one case left with no unambiguous target, since the description is one
  shared string and a checked box would read as checked on every occurrence.
  Those events keep inert boxes; a one-line caption
  (`eventDescriptionTickAllOccurrences`, 2026-08-31) renders under the
  description **only when it actually contains a task box**, pointing at the
  quick-edit pencil (§6.2) and per-occurrence descriptions as the way to
  affect one day instead of the whole series — otherwise the dead boxes
  would be the only unresponsive thing left on a sheet that is read-only
  apart from them. The task-box test goes through
  `MarkdownListSyntax.parse(line)?.kind == MarkdownListKind.task`, the
  shared grammar, never a second regex, and only runs in that inert case.
  Detail-sheet toggles update local state immediately and coalesce
  into **one** `UpdateCalendarEvent` after 600 ms (flushed on close, on
  routing to edit, and in `dispose` so a drag-dismiss never loses a tap),
  because every write invalidates the bloc's day cache. The sheet renders and
  rewrites the **same trimmed string**, since the builder reports absolute
  source offsets for the `[ ]` / `[x]` bracket.
- **Description length is a setting, enforced by refusing to save.**
  `SettingsKeys.eventDescriptionLimit` (default 2000, slider 500–10000 in
  steps of 500, under Calendar Settings → Events, included in reset-to-
  defaults) replaces the old hardcoded `TextField(maxLength: 2000)`, which
  re_editor has no equivalent for. It is **never** enforced by truncation —
  the description is markdown the user typed, and dropping its tail silently
  is worse than refusing. Over budget: the counter above the field turns red,
  a line explains why, and Save is disabled. A **grandfather rule** keeps the
  guard from locking anyone out: a description is also allowed at any length
  it already had when the sheet opened (`_initialDescriptionLength`), so
  lowering the limit blocks *growth*, not editing. The getter/setter clamp to
  the slider bounds, so a corrupted value can never make every event
  unsavable. Both the counter and the Save button track the controller
  through `ListenableBuilder`s rather than keystroke-wide `setState` — but via
  the sheet's `_descriptionRevision` relay, **never the controller directly**:
  `_CodeEditorState.initState` wraps the controller in its own delegate and
  that `delegate =` setter calls `notifyListeners()` synchronously *while the
  framework is building*, so any builder mounted above the editor throws
  "setState() called during build" on the first frame. The relay is a
  `ValueNotifier<int>` that defers a mid-frame notification to a post-frame
  callback; keystrokes arrive outside the frame and take the fast path. Since
  v24 **each description scope carries its own budget and its own
  grandfather** (`_initialTemplateLength` / `_initialDayLength`), and
  `_canSave` checks both — reading only the live controller would let
  over-limit day text through while the template view is on screen.
  `EventDescriptionSheet` (2026-08-31) takes the limit and the grandfathered
  length as plain parameters (`SettingsService.getEventDescriptionLimit()`
  and the seed's own length, read at open time), so the same rule holds one
  level removed from the form.
- **Descriptions can be per-occurrence (v24; opted into per event since
  v28).** `CalendarEvent.perOccurrenceDescriptions` — an editor switch above
  the description field; the v24 global setting is gone (see the v28
  addendum) — turns the event's `description` into a **template**: a day with no row of its own
  renders the template, and the first edit or tick on a day materialises a row
  in `calendar_event_occurrences` seeded from it (copy-on-write). The table
  holds **only user deltas**, exactly like `public_holidays` since v22, so a
  daily event costs zero rows until it is touched.
  - **One resolution entry point**: `OccurrenceDescriptions.descriptionFor(event, day)`
    (`lib/constants/occurrence_descriptions.dart`). Never resolve a description
    for a day any other way, or the template fallback drifts between the day
    panel, the agenda, the detail sheet and search.
  - **The gate is the event's flag plus `rule is OneTimeRecurrence`, and
    nothing else.** An event
    firing on one day has nothing to separate; a `SpecificDatesRecurrence` is a
    list of distinct occasions and *does* participate. Never gate on the
    editor's `_RepeatMode`, which files specific-dates under `oneTime`.
  - **A row that exists always wins, including when empty.** `overrideFor`
    returns non-null (possibly `''`) for a present row and `null` only for a
    missing one — that is what keeps a deliberately blanked day blank instead
    of falling back. "Reset this day" **tombstones** the row (since v28); it
    never writes `''`. This also makes the notes-icon badge per-day-correct
    for free. The quick-edit sheet's Done follows the same rule (2026-08-31
    addendum): emptying a per-occurrence description writes `''`, a
    deliberate blank that still beats the template, never a tombstone —
    that stays the editor's "reset this day" alone.
  - **Reversible in both directions.** Turning the setting on moves nothing;
    turning it off leaves rows dormant rather than deleting them. Rules that
    change so a day no longer occurs keep their row — a stored delta is the
    only durable record of a deliberate act. Deleting an event cascades
    (one transaction in `CalendarEventService.deleteById`/`tombstoneAll` —
    the latter is "Delete all events", a tombstoning wipe since readiness R4).
  - **Static facade published by the service, not a page.** `EventOccurrenceService`
    publishes the cache at `getInstance()` — the
    `PublicHolidayService` shape, deliberately not `FastingCalendar`'s, whose
    post-first-frame `configure` would render templates for one frame and then
    flip every row on a cold start into the calendar. `reset()` must clear the
    singleton **and** the facade.
  - **Agenda search needs two passes.** `EventAgenda._matches` runs in the
    candidate pre-filter, *before* the day is known, so it is a deliberate
    **superset** test (title OR template OR *any* override); `_matchesOnDay`
    then narrows per day inside the scan. Testing only the superset would emit
    every occurrence of an event whose hit lives on one day.
  - **Writes skip the day cache.** `SetOccurrenceDescription` /
    `ClearOccurrenceDescription` bump `CalendarPageLoaded.occurrenceRevision`
    and deliberately do **not** call `_invalidateDayCache()` — that cache
    answers "which events occur on this day", and description text is not an
    input. (Ticking a box used to wipe all 512 entries via the whole-event
    update; it no longer does.) The revision is load-bearing twice over: the
    state is `Equatable`, so an otherwise-identical copy would be dropped, and
    `AgendaListView`'s identity-based row memo would keep serving stale text.
    `UpcomingAgendaView` forwards it but must never rescan on it.
  - **Editor scope control**: a `SegmentedButton` ("All days" / "This day")
    above the description, shown only when `initialEvent != null && occurrenceDay != null &&
    enabled && rule-has-many-occurrences`. **One controller throughout** —
    only its text is swapped, with the inactive scope buffered in a plain
    `String`. Swapping controllers would orphan `ModernEditorWrapper`'s
    listener (it binds in `initState` and has no `didUpdateWidget`), the span
    builder and the search controller, and drag re_editor through a delegate
    handoff nothing else in this app exercises. Every swap goes through the
    fork's `loadText` (2026-09-05; it replaced the `text = …; clearHistory();`
    pair): `set text` runs as a revocable op, so a revocable swap would let
    undo pull the *other* scope's text into the active one and Save persist it.
    Flipping the form to one-time hides the control and calls
    `_syncScopeToRule`, which parks the day text unwritten — never merge an
    occurrence's text into the template. The sheet never persists: it reports
    `(occurrenceDay, occurrenceDescription)` on `EventEditorSaved` and the page
    dispatches, event write first.
- **Money is always disabled** in descriptions (`MoneyDisplayConfig.disabled`).
  A ledger balance is a per-note concept; a `$+ 50` line in an event
  description would render a balance derived from nothing, so those lines stay
  literal text.
- The colour palette threads from `SettingsService.getColorPalette()` through
  the calendar page / bottom panel, so `{name:text}` runs show the user's
  custom colours. It is value-equal on its persisted `source`, which is what
  makes it a legal cache-key component.

---

## 7. Backup & restore

The app-global backup is owned by
[`BackupService`](../lib/services/backup_service.dart). It serializes every
persisted store into a single JSON document with a `version` number.

**Backup version 4** (introduced when user-creatable categories were added)
adds a `calendarCategories` array alongside the existing `calendarEvents` and
`publicHolidays`. Categories are imported **before** events on restore so each
event's `categoryId` resolves. A v3 (or earlier) backup imports cleanly — the
missing `calendarCategories` key just leaves the seeded built-ins in place.

Each category row gained an additive `isHidden` boolean with schema v33 and
**no backup version bump** — an archive written before the flag existed cannot
describe a hidden category, so its absence correctly restores everything
visible (§2.3). It is read by type test rather than a cast, so a junk value
costs the flag rather than the whole row.

**Backup version 3** includes:

```jsonc
{
  "version": 3,
  "calendarEvents": [
    {
      "id": "…", "title": "…", "category": "gym",
      "startDateMs": 1717113600000,
      "allDay": true, "iconKey": null,
      "ruleKind": "weekly", "rulePayload": "{\"weekdays\":[1,3,5]}",
      "endDateMs": null,
      "startMinute": null, "durationMinutes": null,
      "createdAtMs": 1717100000000, "updatedAtMs": 1717100000000
    }
  ],
  "publicHolidays": [
    { "dateMs": 1735689600000, "nameKey": "newYear", "customLabel": null },
    { "dateMs": 1735776000000, "nameKey": "custom",  "customLabel": "Birthday" }
  ]
}
```

### 7.1 Round-trip discipline

- **Calendar events** mirror the row shape exactly. Reserved
  `startMinute` / `durationMinutes` are written even though application
  code doesn't set them — so a future version that introduces time-of-day
  events can still import an old backup without losing data.
- **Public holidays** mirror the row shape exactly. Custom rows survive
  verbatim. Built-ins are also dumped, but the seeder will re-fill any
  missing built-in for the seeded window on next start.

### 7.2 Backward compatibility on import

`BackupService.importFromJson()` reads new keys with `data['…'] as List?`,
so v1/v2 backups (no `calendarEvents` / `publicHolidays`) load cleanly and
leave existing calendar/holiday data in place. A v3 backup loaded by an
older binary simply ignores the unknown keys.

### 7.3 Behavior the user should know

- Restoring a v3 backup **deletes all** existing calendar events and
  holidays first, then inserts the backup contents — same destructive
  pattern used by other restore paths.
- After restore, the public-holiday seeder runs again on next start and
  re-adds any built-in row missing from the seeded window. **A built-in
  the user had deleted will come back after restore.** This is a known
  limitation; fixing it requires a tombstone column.

---

## 8. Concurrency & threading

- All database operations go through Drift, which serializes I/O on a
  background isolate.
- The in-memory caches (`CalendarEventService._cache`,
  `PublicHolidays._cache`) are mutated only on the UI isolate after a write
  resolves, so there is no read/write race.
- `CalendarBloc.eventsForDay` is synchronous and called from build methods.
  It writes into `_dayCache` during build, which is safe: Dart is
  single-threaded so a build and a bloc event handler never interleave, and
  the cached lists are `List.unmodifiable(...)`.

---

## 9. Localization

All user-visible strings live in the three ARB files
([app_en.arb](../lib/l10n/app_en.arb),
[app_de.arb](../lib/l10n/app_de.arb),
[app_ro.arb](../lib/l10n/app_ro.arb)).

Calendar-relevant key families:

- `eventCategory*` — category labels.
- `recurrence*` — rule kind labels, the formatted weekday list, the
  interval-aware summaries (`recurrenceEveryDays/Weeks/Months/Years`,
  `recurrenceEveryWeeksOn`) and the stepper strings
  (`recurrenceIntervalLabel`, `recurrenceUnit*`, `recurrenceInterval{In,De}crement`).
- `publicHoliday*` — named built-in holidays.
- `eventTitle`, `eventType`, `eventDate`, `repeatMode`, `repeatOnce`,
  `repeatRecurring`, `frequency`, `weekdays`, `weeklyDaysHint`, `startsOn`,
  `pickCategory`, `pickIcon`, `iconLabel`, `iconCustom`, `iconDefault`,
  `resetToDefault`.
- **v11 additions** — `eventUntilLabel`, `eventUntilNone`, `eventUntilHint`,
  plus the time-of-day strings (`eventAllDay`, `eventStartTime`,
  `eventEndTime*`, `eventCrossesMidnight`).
- **v12 additions** — `eventDescription`, `eventDescriptionHint`.
- **v14 additions** — `eventLinkedNote`, `eventLinkNoteHint`,
  `eventLinkedNoteMissing`, `eventOpenLinkedNote`, `eventRemoveNoteLink`.

The interval summaries use ICU `plural` so the `=1` form collapses to the
plain label ("Weekly") while `other` reads "Every N weeks"; Romanian adds the
`few` form. Plural placeholders must stay intact across all three ARBs.

After editing ARBs, re-run `flutter gen-l10n` to refresh
`AppLocalizations`.

---

## 10. Reserved / forward-compat surfaces

### 10.1 `start_minute` / `duration_minutes` (shipped)

Reserved in schema v11 and **now in active use**. The time-of-day path:

- [`EventTime`](../lib/models/calendar_event.dart) value object holds
  `startMinute` (minutes since local midnight, `[0, 1440)`) and an optional
  `durationMinutes` (`>= 1`; may exceed the remaining day to cross midnight).
- `CalendarEvent.time` is the single source of truth; `allDay` is derived as
  `time == null` and `all_day` is a write-time mirror used only for SQL.
- `_eventToCompanion` / `_rowToEvent` round-trip `start_minute` /
  `duration_minutes`; backup carries them too.
- The editor sheet shows a start/end time section whenever "All-day" is off.

### 10.2 `allDay`

Derived, not stored as the source of truth: `time == null`. The `all_day`
column (present since v10) is kept in sync on write purely so future SQL
filters can use it without decoding `time`.

---

## 11. Known limitations

| Limitation                                                         | Impact   | Mitigation                                                                             |
| ------------------------------------------------------------------ | -------- | -------------------------------------------------------------------------------------- |
| No skip-this-occurrence (exceptions)                                | Medium   | Would need an `event_exceptions(event_id, date)` table; checked in `occursOn`. The multi-date `CalendarDatePickerSheet` (§6.5) is already the UI for it. |
| Retroactive events export forward-only to `.ics`                    | Low      | RFC 5545 has no pre-`DTSTART` occurrences; the clamp is deliberate (§3.3).            |
| `.ics` exports the template, never per-occurrence descriptions       | Low      | A **scope call, not a format limit**: RFC 5545 supports it via a second `VEVENT` with the same `UID` plus `RECURRENCE-ID`, and `EXDATE`/`RDATE` already prove per-day components are cheap here (§6.6). |
| No "mark done" / completion log                                    | Medium   | Would need a `completions(event_id, date)` table; surfaces as a check on the day card. |
| Linked note opens read-through only                                 | Low      | The link is one-way (event → note); a note does not list events that reference it.     |
| Movable feasts have no out-of-window fallback                      | Low      | Acceptable; users only see seeded window.                                              |
| ~~No reminders / notifications~~ — **resolved, §12**                | —        | Shipped as **event alerts** (schema v40): see §12 below and `docs/event-alerts-roadmap.md`. |
| Recurrence math has no automated test coverage                     | Medium   | Pure, deterministic logic; high-value target for unit tests (interval phase, Feb-29, day-31 skips). |

---

## 12. Event alerts (schema v40)

Plan of record: `docs/event-alerts-roadmap.md` — decisions A1–A15 (§1), the
domain model (§2), the architecture (§3), persistence (§4), the UI surfaces
(§5) and the platform notes (§6). This section is the behaviour summary; the
roadmap is where a change to any of it is argued.

**An alert is a property of an event**: *when* the phone should speak up
relative to an occurrence, and *how*. Up to five per event
(`kMaxAlertsPerEvent`), each a row in `calendar_event_alerts`, each in one of
two tiers:

- a **Reminder** (`AlertMode.notify`) — a notification with Snooze and Done
  that silent mode and Focus apply to; a tap opens the event on its day;
- an **Alarm** (`AlertMode.ring`) — plays on the alarm stream until it is
  stopped or snoozed, full-screen on a locked phone, heads-up on an unlocked
  one; a tap opens the alarm page.

An alert carries **both** offset sets — `offsetMinutes` for a timed event,
`daysBefore` + `dayMinute` for an all-day one — and the planner picks by the
derived `CalendarEvent.allDay`, so flipping an event between the two is
non-destructive. `dayMinute == null` means "the Calendar-settings default"
(09:00 out of the box), so changing that setting moves every alert that never
chose a time. `EventAlert.describe(l10n, event)` is **the** formatter for
"10 min before" / "At start" / "On the day, 09:00" — the editor row, the alert
sheet's chips, the detail row, the badge tooltip and the notification body all
read it, and a second switch anywhere would be a second answer.

**Which sound an alarm plays (2026-09-21, reworked 2026-09-22).**
`EventAlert.sound` and the `alert_sound` setting hold one of three things, and
`AlertSound` (`lib/models/alert_sound.dart`) is the **one** place that knows
how to read them: `null` on an alert = follow the setting; `system:default`
(and `''`, the setting's shipped "nothing chosen") = the phone's **current**
default alarm sound, stored as the literal rather than as the default URI so it
keeps following the Clock app — on an alert *regardless* of the setting, the
column being nullable; and a `content://` URI picked out of the phone. **The
app ships no sound of its own**: the bundled WAV was dropped on 2026-09-22
(it only added to the install size, and the phone already has alarm sounds),
so the phone's default is both the shipped setting and where decoding lands
for anything a build or a device cannot read — every URI after a restore from
another phone — never silence and never an exception, and the row says so
rather than showing a URI. The `AlertSoundSheet` chooser is shared by the
Sound row in `AlertEditorSheet` (alarm tier only — the reminder tier's channel
sound was frozen by Android at creation) and by the Alarm sound row in
Calendar settings; it always offers the phone's default and hides *Choose
from phone* where `AlertGateway.supportsSoundPicker` is false. A picked sound
is armed with its `content://` URI **verbatim** (OS-1, 2026-09-22): the local
`alarm` fork's `AudioService` opens a URI through
`MediaPlayer.setDataSource(Context, Uri)` and falls back to the phone's
default alarm when the device cannot open it, so nothing is copied into
`filesDir` any more and the `alert_sounds` directory older builds kept is
deleted once. **Ring volume**
follows the phone's own alarm slider (the ring is armed with no volume at
all, which is how `alarm` says "leave the stream alone"); only a slider below
`kAlertRingFloorVolume` is overridden. Both the sound and that volume bucket
ride the **arm signature** recorded in `alert_registrations.backend`, which is
what makes the diff re-arm a standing alarm whose instant never moved — see
`docs/event-alerts-roadmap.md` §5.2 and "Ring volume".

**How the phone treats an alarm (OS-1, 2026-09-22).** The Alarm tier is
armed by the local fork `packages/alarm/` (base `alarm` 5.13.2; the
`re_editor` rule — owned, upstream watched, cherry-picks recorded in
`docs/event-alerts-os-integration-roadmap.md`), whose `AlarmScheduler`
arms every exact alarm with `AlarmManager.setAlarmClock`. That is what makes
the phone treat it as an alarm: exempt from Doze and the standby buckets by
the platform's own definition, shown as the device's next alarm (status-bar
icon, lock-screen line, Quick Settings, `getNextAlarmClock()`), and openable
— the entry's show intent carries `com.gdelataillade.alarm.action.SHOW`,
`MainActivity` records it from `onCreate` and `onNewIntent`, and the app
lands on the **Alerts hub** (`OpenAlertsHubIntent`, the payload-less
`AlertIntent` that dedupes on a constant key; `AppNavigator.toAlertsFromPlatform`
collapses onto a live hub rather than stacking two). The Reminder tier
stays on `flutter_local_notifications`' `exactAllowWhileIdle` — a reminder
must never become the phone's next alarm. The fallback tier's channel is
`alerts_alarm_v2`, created with the phone's default alarm sound on the alarm
stream; the soundless `alerts_alarm` is deleted at initialize.

**Native snooze (OS-2, 2026-09-22).** Every alarm-tier entry is armed with
`androidSnoozeDuration` (the Snooze-length setting, read once per pass by
the scheduler and carried in the payload) and a Snooze button labelled by
the alarm page's own `alarmSnoozeMinutes` plural, so a heads-up ring — the
phone in use, ANTA not in front — can be deferred from the plugin's own
notification with no Dart running. The plugin re-arms the same id at the
new instant and records an `AlarmMoved(cause: snooze)`; the gateway
subscribes to `Alarm.events` **before** `Alarm.init(acknowledgeEventsAutomatically:
false)`, keeps every snooze move keyed by `(id, recordedAt)` (the stream is
at-least-once) and acknowledges every other event on arrival, and
`AlertScheduler._reconcile` drains them through `AlertGateway.takeMoves()`
**first, inside the serialized chain**: the row is rewritten under the same
os id as `kind = snooze`, `pending`, `fireAt = nextRingAt`, then the move is
acknowledged so the plugin's durable marker can go. A move is applied only
to a `pending` or `fired` alarm-tier row towards an instant still ahead; one
already applied writes nothing; an unknown id — another database's alarm —
is acknowledged and dropped. While Dart is up, the ring's disappearance
from `Alarm.ringing` is told apart from a Stop by `Alarm.scheduled` still
holding the id — sound because both plugin subjects deliver asynchronously
and set their `value` at `add`, so both are current before either listener
runs (the fork's `alarm_snooze_test.dart` pins it; a sync subject would
turn every native Snooze into a dismissal) — reaches `main.dart` as
`AlertRingEndCause.snoozed`, closes an open alarm page, settles nothing and
removes nothing, and provokes the reconcile that writes the move down. **Two
asymmetries to know (OS-2 review):** the snooze length is capped one step
under `kLateFireGrace` (`maxAlertSnoozeMinutes` 25), because a native snooze
taken with no Dart running leaves the registry row at the original instant
and the snoozed ring is what launches the app — at that launch the row is
exactly the snooze length late, and at the grace it would be reported missed
and cancelled as a stray while it rings; and a natively snoozed platform
entry still carries its original payload (`snooze: false`), so it is
protected by its registry row alone — an event import that hard-deletes
registrations between the snooze and its ring loses it at the next
reconcile, where an in-app snooze (`snooze: true`) would survive. Re-arming
it under the same id from `_applyMove` would cancel and re-arm the plugin's
entry and report a spurious stop, so this stays documented, not fixed. The existing rules then do the rest: a
`kind = snooze` row is never the plan's to cancel, the hub shows it with
*Cancel snooze* and the original instant, and the alarm page's Stop still
cancels a standing snooze of the same alert. The snooze length rides the
arm signature (`~<minutes>` after `~clock`), so a changed setting re-arms
every standing alarm in place on the next pass and never a reminder.

**Upcoming-alarm notice (OS-3, 2026-09-22, B6).** Google Clock's "Upcoming
alarm · Dismiss", for ANTA: a quiet notification titled "Alarm at {time}"
with the event's title as its body, posted `fireAt − lead` ahead of every
**planned, alarm-tier** fire — never for a snooze, a test ring or a
reminder, and never when the instant is already behind now — with two
foreground actions, **Skip** and **Open**. The lead is
`alert_notice_lead_minutes` (Alert settings — its own page since the settings rework's S3, 2026-10-31 — under the Snooze
slider; default 120, 0–1440 in steps of 30, `0` reads "Off"), and it rides
the arm signature as `~n<lead>` after the snooze token, so a change — off
included — re-arms every standing alarm and thereby moves or removes its
notice. **The notice is the alarm's shadow, never a registration**: no DAO
row, an id derived from the alarm's (`noticeNotificationId`, salted apart
from both the live entry and its Missed notice), a payload that is the
alarm's own plus `notice: true`, armed by `AndroidAlertGateway.schedule`
right after the alarm itself (the scheduler decides the instant through the
pure `noticeInstantFor` and hands it over as `noticeAt`; null takes a
standing notice down), cancelled by `cancel(osId)` and `stopRinging(osId)`,
and **filtered out of `pendingEntries()`** so the OS-truth pass never sees
an id it did not plan. It is posted on `alerts_reminder` with `silent: true`
— a channel's importance is frozen, so quiet is asked of the notification.
A tap on the body or on **Open** is the ordinary `OpenEventIntent`; **Skip**
is a `SkipNextFireIntent` (keyed `skip:<osId>`, so a cold start's double
delivery still collapses while the same notice's Open stays distinct) that
never runs in the background isolate: it opens the app, `main.dart` publishes
it on `AlertSkipNotice` and opens the calendar on the occurrence's day, and
`CalendarPage` — once its state is loaded — resolves it through
`AlertSkipAction` into exactly one bloc event: `SetOccurrenceSkipped` for a
recurring event (the handler's own reconcile takes the alarm off the
platform) or the hub's `ToggleEventAlert` off for a one-time one, with a
"Skipped {title} · Undo" snackbar whose Undo is the exact inverse
(`ClearOccurrenceSkipped` / the toggle back on). A request older than five
minutes is dropped rather than applied to the *next* occurrence.

**Alarm log and richer content (OS-4, 2026-09-22, B7).** "Did it ring?" is
answered from the phone's own record: `alert_registrations` keeps settled
rows for a week already, and `AlertRegistrationState.missed` names the one
verdict it lacked — written where the Missed notice is posted, in the
late-fire pass (the 30 min–24 h band, alarm tier, event still present) and
by `settleEndedRing` for a ring that timed out unanswered; every other row of
that band stays `cancelled`, `fromName` still decodes an unknown value to
`cancelled`, and the OS-truth loop skips its `cancelled` overwrite for any
row the same pass already settled (`verdicts`). The hub's **Recent** section
lists `AlertScheduler.recentEntries()` — one query
(`AlertRegistrationDao.recent`, `state NOT IN ('pending','cancelled')` over
the retention window, newest `updated_at` first, guarded by
`query_count_test`), events and alerts resolved from the two in-memory
facades, the test ring left out, a row whose event is gone kept under the
`alertsHistoryRemoved` title — as `AlertHistoryEntry` rows with one outcome
each: `missed` wins whatever the kind, then a `kind = snooze` row reads
`snoozed`, `stopped` reads stopped, and `fired` reads rang for a ring alert
or **delivered** for a reminder (a notification does not ring; the
delivery-evidence band marks its row `fired` all the same). A `fired` row
younger than `kLateFireGrace` is a ring in progress — the ring handler marked
it a moment ago — and is not history yet, so a hub opened mid-ring does not
list the ringing alarm under Recent. The live rows and their switch are
byte-for-byte what they were; Recent is additive, re-read on the same
`registryRevision`, and rendered under a header after them (the empty state
shows above it when there is history but nothing armed).
**Richer content:** `AlertPayload.excerpt` — the first non-empty line of
**the day's own description** (`OccurrenceDescriptions.descriptionFor(event,
day)`, so a per-day row wins over the template, which is why the scheduler
resolves `EventOccurrenceService` and `CategoryService` beside skips,
holidays and alerts before it composes anything) as plain text, ≤ 120
chars, from `alertExcerptFor` (`lib/utils/alert_excerpt.dart`, a projection
over the line-shape, list, money, callout and inline grammar modules, never
a second scanner: fences, table rows and rules are skipped, quote and
callout markers stripped) — is stamped in `_payloadFor` on the UI isolate
like `timeLabel`. Because the excerpt is armed, a day's description edit
(`SetOccurrenceDescription` / `ClearOccurrenceDescription`) now reconciles
its event like a rename does — it is no longer a rendering-only event. The
alarm notification takes the event's resolved colour as `iconColor`, and a
reminder, the fallback alarm and a Missed notice take it as `color`, the
category or event icon as a large icon (64 px, painted once per schedule
into a `ByteArrayAndroidBitmap`, memoized per icon and colour so a pass
paints each glyph once, never on a frame, and abandoned after two seconds
so a snapshot that never completes cannot park the scheduler's chain) and
`BigTextStyleInformation(excerpt)` when the excerpt is non-empty. The
background isolate's re-post of a snoozed reminder carries none of this —
it cannot rasterize, and it never did.

**Session chip (OS-5, 2026-09-23, B8).** Stopping an alarm says a session has
begun, and the phone can keep that on the shade: `SessionChip`
(`lib/services/session_chip.dart`, a process-global like `AlertRemovalNotice`)
posts one ongoing notification through `AlertGateway.showSessionChip` when a
ring-tier alarm is acknowledged — from the alarm page's Stop and from the
top of `AlertAcknowledgement.apply`, which every other acknowledgement route
runs through — and once per ring however many routes fire for the same
one: the dedupe on the os id is claimed before the first await, because a
Stop on the platform's notification and the ring-end settle `main.dart`
runs for it are concurrent (the page's own Stop reaches `apply` afterwards,
sequentially, for an event set to be removed). Never for a reminder, a test
alarm or another database's alarm (the same positive database check as
A3). The chip counts from the acknowledgement (`setUsesChronometer`), says
*Until 19:30* when the event has a duration (`sessionEndFor`, the
constructor form of the day plus the end minute, so the day the clocks
change does not shift it) and *Session in progress* otherwise, and carries
*Open note* — the event's linked note when it has one and is not in the
trash (`linkedSessionNote`, through `getNotesByIds`, the one lookup that
leaves tombstones out, with the metadata the editor seeds its title from),
else the event on its day (`OpenSessionIntent`, drained like every other
platform intent; `AppNavigator.toNoteFromPlatform` collapses onto a live
editor of the same note the way the calendar collapses onto itself, else
root-pushes under the note's own restore stamp) — and *Done*, a broadcast to
`SessionChipReceiver` that takes the chip down with no Dart involved. Its
notification id is negative (`-0x53455353`), which no masked os, notice or
Missed id can ever equal. On
Android 16 the notification asks to be promoted
(`NotificationCompat.Builder.setRequestPromotedOngoing`, AndroidX Core
1.17 — the platform `Notification.Builder` in the installed API 36 jar has no
such method, which is why the chip is built with the compat classes) with a
`NotificationCompat.ProgressStyle` bar — elapsed over the event's duration,
refreshed every minute by Dart while the app is up (`showSessionChip`
answers whether the chip still stands, and the native side refuses a
refresh of a chip *Done* already took down, which is how Dart learns of a
Done that ran with no Dart and stops re-posting over it), indeterminate
when the end is unknown — but only when
`NotificationManagerCompat.canPostPromotedNotifications()` says the user
allows it — which needs the manifest's
`android.permission.POST_PROMOTED_NOTIFICATIONS` ("Show live updates", a
`normal|appop` permission granted at install and switchable per app);
below 16, when the user has switched it off, and on a build without the
declaration, the same notification stands as a plain ongoing chronometer on
`alerts_reminder`, silent. It comes down on
Done, at the event's end (a Dart timer while the app is up; otherwise
`SessionChip.clearIfStale` at the next launch, from the end instant the
activity keeps in its own preferences — no database, no Dart), and on the
next ring.

**Quick alarm (parent Session 6, 2026-09-23, §5.8 there).** The fewest taps
between "I need an alarm" and one that is armed: a long press on the
calendar's add button opens `EventTemplatePickerSheet` **whatever the
template count** (it used to fall through to the editor with none saved),
whose first neutral row, *Alarm…*, above *Blank event*, opens
`QuickAlarmSheet` (`lib/widgets/quick_alarm_sheet.dart`) — a big time
(tap → `TimePadSheet`), a caption naming the day it will land on, three
`ChoiceChip` presets (*In 20 min*, *In 1 hour*, *Tonight 21:00*), a name
field defaulting to "Alarm", the Type segmented control with Alarm selected
and the *Remove after it rings* switch on, hidden for a reminder. The sheet
is a form over the pure `lib/utils/quick_alarm.dart` and reports a
`QuickAlarmDraft`; the page mints the event and its alert
(`buildQuickAlarmEvent`: one-time, `categoryId: 'other'`, `iconKey:
'alarm'`, `EventTime(startMinute)`, `removeAfterAlert` for the alarm tier
only; `buildQuickAlarmAlert`: at start, in the draft's tier, the default
sound), dispatches `CreateCalendarEvent(event, alerts: [alert])` at once —
the template-add pattern — and shows "Alarm set for 07:00" (with the day
when it is not today) with an Undo that deletes the event. The arithmetic
is what a clock app does and is table-tested: the opening time is the next
quarter hour strictly after now, the *In N* presets round **up** to the
whole minute, *Tonight* is disabled once 21:00 has passed, and a time
already gone on the opened day rolls to today or tomorrow
(`quickAlarmDayFor`). Every moment is built in the `DateTime(y, m, d, 0,
minute)` constructor form, so midnight rolls over and the day the clocks
change keeps wall-clock time. The template-alerts half of Session 6 (a v41
`alerts` column on `calendar_event_templates`) is still open.

**Tile and shortcut (OS-5, B9, 2026-09-23).** The same sheet from outside
the app: `QuickAlarmTileService` (a Quick Settings tile — an action, kept
`STATE_ACTIVE` so no ROM dims it, `unlockAndRun` on a locked phone,
`startActivityAndCollapse(PendingIntent)` from API 34) and a static
launcher shortcut (`res/xml/shortcuts.xml`, referenced from the activity's
`android.app.shortcuts` meta-data) both start `MainActivity` with
`com.alexzamfir.anta.QUICK_ALARM`, which it reports like the alarm-clock
show intent (`consumeQuickAlarmRequest`, once, for a cold start; a
`quickAlarm` push for a warm one) and the gateway turns into the
payload-less `QuickAlarmIntent`. `main.dart`'s drain calls
`AppNavigator.toCalendarQuickAlarm()`: the calendar collapsed onto when live
or root-pushed under its stamp, then a `QuickAlarmRequest`
(`lib/services/quick_alarm_request.dart`, the `AlertSkipNotice` shape,
five-minute freshness) published for it, which `CalendarPage` serves on
**today** once its state is loaded, through the sheet guard. The tile's and
the shortcut's labels are Android string resources (`res/values*/strings.xml`
in the three app locales): the system draws them with no Dart running, so
they are the one set of user-visible strings `AppLocalizations` cannot own.

**The alert surfaces, redrawn (2026-10-05; record
[alert-surfaces-redesign-roadmap.md](alert-surfaces-redesign-roadmap.md)).**
What a user meets when an alert comes changed in four ways. **The alarm
page** is built for where a hand and an eye are at ring time: with the phone
in use Android draws the ring's own heads-up across the top of the page,
where the time used to be, so everything now sits low — the time this ring
was due on the phone's own clock, the event named as its detail sheet names
it (its time, the first line of its description), and Stop over Snooze
pinned at the bottom, Snooze on the edge, where a stray grab costs minutes
and not an event. Keep stays where it was once pressed, nothing moves under
the thumb, and another database's alarm offers the switch to it instead of
claiming that Stop removes anything. An alarm whose event was kept since it
was armed (the same alarm snoozed on its notification, a second alarm of
the event) reads "The event will be kept", Keep off, from its first drawing;
Stop decides the removal at the press and may only narrow it, so a Keep
whose write fails while Stop is in flight does not widen it back. **Every
notification is written in one grammar**: the event's title, then what it
is and the time it is about
("Alarm · 18:00 – 19:30", "Reminder · 18:00", "Alarm at 06:50", "Missed ·
06:50"), the description's first line added when it is expanded (cut at 120
characters, never between the halves of a surrogate pair), the event's
colour and avatar on every kind but the ring (the avatar a file, named for
its glyph, colour, size, the disc's alpha and the glyph's size), and the
button that settles first (Done · Snooze 10 min). A reminder snoozed with
the app closed comes back in the app's language, with its colour and
avatar. The language an entry is written in is read again on every
scheduling pass, through the settings singleton and never by asking which
database is active, which would carry out a stored switch under the running
app. **Quiet stays quiet**: the upcoming notice, Missed and the session chip
are posted on a new low channel ("Quiet notices", created with no sound and
no vibration, which Android freezes with the importance), because Android 16
bundles an app's loose notifications — two quiet ones together sounded, and
a reminder beside one was silenced; on Android 16 and above a reminder now
carries a group key with no summary, so one that fires beside another still
sounds and peeks. **Keep reaches the calendar**: the day panel no longer
says "removed after it rings" about an event just kept, and a detail sheet
already open when the Keep lands no longer writes the flag back with its
next save — after a Keep the calendar's trip takes the flag from the bloc's
copy before it saves or hands the event to the editor. **A ring is not
re-armed under itself**: a scheduling pass leaves an alarm in flight alone,
one that is ringing or whose standing instant has just passed, because
arming over a ring stopped it and the binding took that for a Stop on its
notification. And while any ring is in progress a pass settles no row past
its instant, whatever its lateness (2026-10-10): the fork's service holds an
alarm that comes due during a ring and promotes it when the ring ends, and
the 30-minute band alone read such a row as rang and cancelled its entry out
of the queue; a late row waits for the first pass with nothing ringing. This supersedes, in the paragraphs above, the notice's
title and body the other way round, `alerts_reminder` for the notice and the
chip, the chip's *Open note* before *Done*, and "Richer content"'s 64 px
in-memory icon, its big text being the excerpt alone, and its last
sentence (the re-post now carries all of it, from a file). The rules are in
the `calendar-events` skill, the mechanisms
in `COPILOT_CONTEXT.md`; the decisions, what was seen on the emulator and
what is still owed are the record's.

**Where it is edited.** The *Alerts* rows sit inside the editor's Time zone
(`event_editor_sheet.dart`): one `_PickerTile` per alert, an "Add alert" chip
that disappears at the cap, and — only while the event is one-time and carries
an alarm — a *Remove after it rings* switch. Tapping a row opens
`AlertEditorSheet` (`lib/widgets/alert_editor_sheet.dart`), a draft-and-Save
sheet with Type, When and a footer removal. **Nothing writes there**: the
editor reports its complete alert set on `EventEditorSaved.alerts` and
`CalendarBloc` persists it through `EventAlertService.replaceForEvent` — after
the event upsert, before the reconcile, because the reconcile plans from the
rows. A new event is seeded from `alert_default_timed` / `alert_default_all_day`
(Alert settings' Defaults, since 2026-10-31; `none` means "seed nothing", and **`none` is what
both ship as since 2026-09-21** — an alert is opt-in, so a new event has none
until the user adds one or names a default), and an existing one from the
synchronous `EventAlerts` facade.

**Where it shows.** A 14 dp badge beside the title on day-panel and agenda rows
(`EventAlertBadges`) — `alarm_rounded` in `primary`, `notifications_active_rounded`
in `onSurfaceVariant`, tooltip = the describe string — read synchronously from
`EventAlerts.hasAlarm` / `hasReminder`. The detail sheet lists one row per
alert under the time, each with the next `fire_at` the registry holds, resolved
**once** in `initState` and never in `build`. An event that removes itself says
so in its subtitle ("removed after it rings"), composed in
`EventSummaryProvider._subtitleFor` and mirrored by `AgendaSearchText` so the
agenda stays findable by what it shows.

**Remove after it rings (A3).** `CalendarEvent.removeAfterAlert` is the event's
own promise to delete itself once its **alarm** is stopped — Stop on the alarm
page, or Stop on the platform's own alarm notification, which with the phone in
use is the only Stop there is (`AlertGateway.ringEnded` → `main.dart`). **The
reminder tier never removes** (2026-09-17 review): a tap on a "10 min before"
reminder is someone looking at the event, and removing on it cancelled the very
alarm the switch was set for; its Done runs in a background isolate with no
database regardless of whether the app is in front. `apply` also re-reads the
flag off the **event**, not the payload, so "Keep the event" holds even when
the Stop that follows comes from the notification. `AlertAcknowledgement.apply`
soft-deletes the event (cascading its alerts and registrations), publishes it on
`AlertRemovalNotice`, and the calendar shows **"Event removed · Undo"**; Undo is
an ordinary `CreateCalendarEvent` carrying the captured alerts, which resurrects
the tombstone by the DAO's existing rule. The alarm page's "Keep the event"
clears the flag before Stop. The flag is cleared on save wherever it cannot take
effect — a recurring event, or one with nothing that rings.

**Permissions** (reworked 2026-09-20; the mechanism is the **Permissions**
section of `COPILOT_CONTEXT.md`). What the operating system allows belongs to
the general permission system, not to the alert gateway. A launch dialog
explains what is missing and raises the system prompt only from its Continue;
the calendar page's save path still asks for `POST_NOTIFICATIONS` **once**, the
first time an alert is saved (`SettingsKeys.alertNotificationsAsked` latches
it), never from a reconcile. A denial leaves the alert saved and registered,
and every save made while something essential is missing says so in a snackbar
with a Review action. The state is read live and fixed on the Permissions page
(drawer → App); Calendar settings keeps one row that links there.

**The countdown after a save** (2026-10-11). When the editor's Save changed
what the phone does next, the calendar says how long until the next alert —
"Alarm in 2 h 50 min", "Reminder in 3 days 4 h" — the confirmation a phone's
own clock gives when an alarm is set. `_afterAlertsSaved` in
`calendar_page.dart` runs the permission check first and raises **one message
at most**: the blocked notice wins, since a countdown to an alert that will not
sound is the wrong thing to read. Everything it decides is the pure
`AlertCountdown` (`lib/utils/alert_countdown.dart`), over `AlertPlanner`:

- **Which fire**: the soonest of the event's enabled alerts, looked for 366
  days ahead (`lookAheadDays`) rather than the scheduler's 30 — the question is
  about the event, not about what is armed today. A day the same edit cancelled
  is passed over from the result's `skippedDays`, since the skip writes are
  dispatched and the facade may not carry them yet.
- **Whether to speak**: the alert set is not the one the event was opened with,
  or the next fire is at another instant (the time, date or rule moved under
  untouched alerts). A rename is silent; so is an event with nothing ahead.
- **The wording**: the next alert's tier, then the wait — under a day rounded
  **up** to the minute (so it agrees with clock subtraction and never reads
  zero) through `EventTimeFormatter.formatDuration`, from a day on in days and
  hours to the nearest hour (`eventAlertCountdown`, `…Days`, `…DaysHours`).

Where it is raised follows `SheetGuard.isOpen` at the moment it is shown. With
no sheet of the page's up it is the page's own bar (`CustomSnackbar.show`,
close icon included), so it takes turns with every other notice raised there.
A save made from the detail sheet reopens that sheet at once, over anything the
page's `Scaffold` shows, and the trip holds the slot throughout — there it is
an `OverlaySnackbar`. The quick alarm keeps its own "set for {time} · Undo"
line. Guards:
`test/utils/alert_countdown_test.dart`,
`test/widgets/calendar_alert_countdown_test.dart`.

**The Alerts hub** (`lib/pages/alerts_page.dart`, drawer row under CALENDAR,
`NavDestinationKind.alerts`) is a **view over events' alerts, never a list of
its own**: nothing is created there and every row leads back to its event (a
tap is `AppNavigator.toCalendarOccurrence`, the reminder-tap route). Rows come
from `AlertScheduler.hubEntries()` and answer two questions at once — what the
phone *will* do (every `pending` registration still ahead, read from the
registry so a fire the horizon's `total` cap pushed out is not promised) and
what it *could* do (each **disabled** alert's next occurrence, planned on the
spot, because a registry-only list would make the hub's own switch a one-way
door). Grouped by the fire instant's day through `AgendaListView.dayHeaderLabel`.
The `Switch` dispatches `ToggleEventAlert`, which writes the whole alert set
with one `enabled` flipped through the same `AlertWriter` the editor's save
uses, then reconciles the event and bumps `occurrenceRevision` so the row
badges re-render. A **snoozed** row shows the snoozed instant with the planned
one struck through beneath it, and trades the switch for *Cancel snooze*
(`AlertScheduler.cancelSnooze`) — disabling the alert would leave the snooze
armed, since a snooze is never the plan's to cancel. Long-press on a
`removeAfterAlert` event cancels the alarm by deleting the event (A3), behind a
confirm and with the same Undo the calendar shows. Two banners — notifications
denied, full-screen alarms denied — each with *Turn on* through the gateway,
re-read on every resume. The page re-reads on a `CalendarBloc` emit and on
`AlertScheduler.registryRevision`, a process-global counter bumped after every
turn of the scheduler's serialized chain, which is how a Stop on the alarm
page or a resume reconcile reaches a hub that is already open. With
notifications denied an alarm still **plays** but posts nothing, so a dark
screen stays dark — the banner says so (emulator pass, 2026-09-17).

**Hard rules from the 2026-09-17 review** (each was a shipped defect; the
record is in `docs/event-alerts-roadmap.md` §8, "Review after Session 5").
`MainActivity` must **never** carry `android:showWhenLocked` /
`turnScreenOn`: as manifest attributes they hold for the activity's whole life
and put every note over a PIN keyguard whenever the phone is woken with ANTA in
front. The `alarm` package raises both at runtime for the length of a ring; the
notification fallback does the same through the `setShowWhenLocked` method on
the `com.alexzamfir.anta/alerts` channel. `Alarm.set` needs
`allowSameSecondScheduling: true` — its default *stops every other alarm due in
the same second*, and alerts are minute-granular, so two events at 07:00
disarmed each other on alternate reconciles. `addPostFrameCallback` does not
request a frame: anything that must happen while the app may be idle (the
alert navigation drain) pairs it with `ensureVisualUpdate()`. A snooze is the
user's and never the plan's to cancel **unless what it postpones is gone** —
its event deleted or its alert removed (`AlertScheduler._isOrphanedSnooze`; a
disabled alert does not count). `AlertScheduler.snooze` stops the ring
*first* and can rebuild the snooze from the payload alone, which is what makes
another database's alarm snoozable. A ring that ends outside the app — the
notification's Stop, the Silence-after timeout — arrives on
`AlertGateway.ringEnded`; `main.dart` settles it (`settleEndedRing`: row,
re-arm, a Missed notice for an unanswered one) and the alarm page closes
itself. A past-due row in a process that was alive at the fire instant, or
came up within `kRingStartGrace` (30 s) after it — the process the alarm's
own broadcast started (`AlertGateway.processStartedAt`; the window since
2026-10-10, alert-surfaces record C39) — is marked `fired`, never reported
Missed: it rang natively with no Dart up. A reminder row more than a day past its instant
also has its platform entry cancelled (2026-09-22): the notification plugin
re-fires at boot whatever came due while the phone was off, and a delivered
notification is not *pending*, so nothing else would clear it from the shade.
An all-day alert with no `dayMinute` reads
`EventAlerts.defaultDayMinute` everywhere it is shown or exported — the number
the planner is handed — and `.ics` all-day alarms are **relative** triggers
(`PT9H`, `-PT4H`) so they follow every occurrence. `EventAlertDao.
replaceForEvent` writes nothing for a kept alert whose content is unchanged.

**What never rings**, and the device-local registry that backs it, are in the
roadmap's §2.6 and §2.3 — both are summarised in `COPILOT_CONTEXT.md`'s
Calendar v40 bullet. The past also costs nothing to plan (2026-09-22): the
planner walks only the days a rule can name (`RecurrenceRule.candidateDaysIn`,
the agenda's own pruning) and skips an event whose end date is behind today,
so a database full of finished sessions with alerts on them adds no
`occursOnUtcDay` work to a reconcile.

---

## 13. File map (quick reference)

| Concern                  | Path                                                                              |
| ------------------------ | --------------------------------------------------------------------------------- |
| Domain model             | [lib/models/calendar_event.dart](../lib/models/calendar_event.dart)               |
| Category model           | [lib/models/calendar_category.dart](../lib/models/calendar_category.dart)         |
| Category cache facade     | [lib/constants/calendar_categories.dart](../lib/constants/calendar_categories.dart) |
| Category service          | [lib/services/category_service.dart](../lib/services/category_service.dart)        |
| Category table / DAO       | [lib/database/tables/calendar_categories_table.dart](../lib/database/tables/calendar_categories_table.dart), [lib/database/daos/calendar_category_dao.dart](../lib/database/daos/calendar_category_dao.dart) |
| Category UI                | [lib/widgets/category_editor_sheet.dart](../lib/widgets/category_editor_sheet.dart), [lib/pages/calendar_categories_page.dart](../lib/pages/calendar_categories_page.dart), [lib/widgets/category_picker_sheet.dart](../lib/widgets/category_picker_sheet.dart) |
| Recurrence rules         | [lib/models/recurrence_rule.dart](../lib/models/recurrence_rule.dart)             |
| Occurrence override facade | [lib/constants/occurrence_descriptions.dart](../lib/constants/occurrence_descriptions.dart) |
| Occurrence override service | [lib/services/event_occurrence_service.dart](../lib/services/event_occurrence_service.dart) |
| Occurrence table / DAO   | [lib/database/tables/event_occurrences_table.dart](../lib/database/tables/event_occurrences_table.dart), [lib/database/daos/event_occurrence_dao.dart](../lib/database/daos/event_occurrence_dao.dart) |
| Holiday enum + facade    | [lib/constants/public_holidays.dart](../lib/constants/public_holidays.dart)       |
| Drift table (events)     | [lib/database/tables/calendar_events_table.dart](../lib/database/tables/calendar_events_table.dart) |
| Drift table (holidays)   | [lib/database/tables/public_holidays_table.dart](../lib/database/tables/public_holidays_table.dart) |
| DAO (events)             | [lib/database/daos/calendar_event_dao.dart](../lib/database/daos/calendar_event_dao.dart) |
| DAO (holidays)           | [lib/database/daos/public_holiday_dao.dart](../lib/database/daos/public_holiday_dao.dart) |
| Schema constants         | [lib/database/migrations/database_schema.dart](../lib/database/migrations/database_schema.dart) |
| Migrations               | [lib/database/migrations/database_migrations.dart](../lib/database/migrations/database_migrations.dart) |
| Calendar indexes         | [lib/database/migrations/database_indexes.dart](../lib/database/migrations/database_indexes.dart) |
| Service (events)         | [lib/services/calendar_event_service.dart](../lib/services/calendar_event_service.dart) |
| Service (holidays)       | [lib/services/public_holiday_service.dart](../lib/services/public_holiday_service.dart) |
| Backup integration       | [lib/services/backup_service.dart](../lib/services/backup_service.dart)           |
| Editor UI                | [lib/widgets/event_editor_sheet.dart](../lib/widgets/event_editor_sheet.dart)     |
| Alert model + facade     | [lib/models/event_alert.dart](../lib/models/event_alert.dart), [lib/constants/event_alerts.dart](../lib/constants/event_alerts.dart) |
| Alert service / DAO      | [lib/services/event_alert_service.dart](../lib/services/event_alert_service.dart), [lib/database/daos/event_alert_dao.dart](../lib/database/daos/event_alert_dao.dart) |
| Alert planner / scheduler | [lib/utils/alert_planner.dart](../lib/utils/alert_planner.dart), [lib/services/alert_scheduler.dart](../lib/services/alert_scheduler.dart) |
| Alert platform seam      | [lib/services/alert_gateway.dart](../lib/services/alert_gateway.dart), [lib/services/android_alert_gateway.dart](../lib/services/android_alert_gateway.dart) |
| Permissions              | [lib/services/permission_service.dart](../lib/services/permission_service.dart), [lib/services/permission_gateway.dart](../lib/services/permission_gateway.dart), [lib/services/android_permission_gateway.dart](../lib/services/android_permission_gateway.dart), [lib/pages/permissions_page.dart](../lib/pages/permissions_page.dart), [lib/widgets/permission_prompt_dialog.dart](../lib/widgets/permission_prompt_dialog.dart) |
| Alert UI                 | [lib/widgets/alert_editor_sheet.dart](../lib/widgets/alert_editor_sheet.dart), [lib/widgets/event_alert_badge.dart](../lib/widgets/event_alert_badge.dart), [lib/pages/alarm_page.dart](../lib/pages/alarm_page.dart), [lib/pages/alerts_page.dart](../lib/pages/alerts_page.dart) |
| Alert removal + Undo     | [lib/services/alert_removal_notice.dart](../lib/services/alert_removal_notice.dart), [lib/controllers/alert_ring_controller.dart](../lib/controllers/alert_ring_controller.dart) |
| Category icons & colors  | [lib/constants/calendar_icons.dart](../lib/constants/calendar_icons.dart), [lib/constants/calendar_colors.dart](../lib/constants/calendar_colors.dart) |
| L10n                     | [lib/l10n/app_en.arb](../lib/l10n/app_en.arb), [lib/l10n/app_de.arb](../lib/l10n/app_de.arb), [lib/l10n/app_ro.arb](../lib/l10n/app_ro.arb) |

---

## Addendum (schema v15–v18): panel system, agenda, timeline, `.ics`, priority scale

Written 2026-08. Everything in this section shipped after the v14 snapshot
above; where the two disagree, this section wins.

### Bottom panel system

The area under the grid is now a mode-switched panel owned by
[lib/widgets/calendar_bottom_panel.dart](../lib/widgets/calendar_bottom_panel.dart):

- **`CalendarPanelMode`** ([lib/models/calendar_panel_mode.dart](../lib/models/calendar_panel_mode.dart)):
  `day` (the original day summary), `timeline`, `upcoming`. Persisted by name
  (`calendar_panel_mode`, forward-compatible fallback to `day`).
- `CalendarBottomPanel` owns the mode **and** the agenda filters *below* the
  page, so agenda keystrokes rebuild only the panel subtree — never the
  `TableCalendar` grid. It loads its persisted state once in `initState`;
  nothing on the settings page edits it, so it does not participate in the
  page's reload-on-return path.
- **Expand toggle** (in the mode bar): collapses the grid to zero height via
  `AnimatedSize` on the page so the panel can take the whole screen.
  Deliberately transient — restoring a hidden calendar across app opens
  would read as "the calendar disappeared".

### Upcoming agenda (search across events)

- Pure scan module [lib/utils/event_agenda.dart](../lib/utils/event_agenda.dart):
  `occurrencesInRange` expands recurrences over a clamped range
  (`maxRangeDays = 366`) using the same `CalendarEvent.occursOnUtcDay` as the
  bloc's day cache (the allocation-free hot-path variant of `occursOn`, which
  requires an already date-only UTC day); **never runs inside `eventLoader`**.
  Before the day loop it **prunes candidates** whose `[startDate, endDate]` span
  cannot intersect the window and **buckets one-time events by day** (so they
  cost zero `occursOn`), leaving only real candidates in the O(days ×
  candidates) scan — `SpecificDatesRecurrence` is the one rule left unpruned
  because it has no pre-start guard. Every survivor is still validated through
  `occursOnUtcDay`, so pruning only ever drops non-occurrences.
  `holidayDaysInRange` walks the same resolved range; `compareWithinDay` is the
  **single comparator** for same-day event order (also used by
  `EventSummaryProvider`, with `DaySummaryResolver.resolve` made stable so the
  order survives).
- Filters are one value object,
  [lib/models/upcoming_agenda_filters.dart](../lib/models/upcoming_agenda_filters.dart)
  (range preset / custom range / priority set / query / holidays + fasting
  toggles / event-type / **category allowlist** / collapse-recurring /
  collapse-fasting / follow-selected-day), persisted
  via `SettingsService.getUpcomingAgendaFilters` / `saveUpcomingAgendaFilters`.
  The query write is debounced 500 ms and flushed on dispose. **Empty priority
  set means "all"** — the filter off, never "nothing matches" (the category
  allowlist `categoryIds` works the same way: empty = every category, sorted-CSV
  codec). An elapsed custom range is dropped on load.
- **Category allowlist**: a chip section inside the filters sheet, multi-select
  over `CalendarCategories.all` (read on every build so a database switch cannot
  leave it stale), with an "All categories" reset. Applied in the scan's
  candidate pre-filter (`categoryIds.isNotEmpty && !contains`), **composed on top
  of** the inherited calendar-global `filters.hiddenCategoryIds` — both apply, so a
  globally-hidden category stays hidden even if allowlisted. O(events), same tier
  as the priority/hidden checks; a stale allowlisted id (deleted category) is
  harmless since no event carries it.
- **Collapse recurring** (`collapseRecurring`, off by default): a switch in the
  filters sheet that, when on, shows each recurring event **once** — its next
  in-window occurrence — instead of one row per occurring day. Applied as a
  **post-filter** on the scan's `result` (two passes: tally per recurring id,
  then keep the first-seen occurrence carrying that tally as
  `EventOccurrence.occurrenceCountInWindow`; one-time events untouched), so
  `occursOn` counts are unchanged. The row's recurrence label ("Daily",
  "Weekly") carries the cadence and a "N× in window" badge says what it stands
  in for. Being an opt-in toggle, it collapses *all* recurring events
  (specific-dates included), not just high-frequency ones — the toggle is the
  escape hatch. See
  [upcoming-agenda-dense-recurrence-roadmap.md](upcoming-agenda-dense-recurrence-roadmap.md).
- **Event presentation** (`eventDisplay`, an `AgendaEventDisplay` of
  `everyOccurrence` / `perEvent` / `summary`, **`everyOccurrence` by default**,
  2026-08-23): the events layer's twin of `fastingDisplay`, replacing the
  `collapseRecurring` bool for the same reason — three mutually exclusive
  presentations, where a second flag would have encoded "collapse *and*
  summarize". Persisted by name under `calendar_upcoming_event_display`; when
  absent the retired `calendar_upcoming_collapse_recurring` boolean is read
  once (`true` → `perEvent`, `false` → `everyOccurrence`) and never written
  again. Condensing the events layer is **entirely opt-in** — an install that
  never touched it opens on exactly the rows it always had.
  - **`perEvent`** is the shipped collapse: the post-filter described above,
    one row per recurring event carrying `occurrenceCountInWindow`.
  - **`summary`** is one card per **category** — a category is to events what a
    tradition is to fasting, the thing that gives a row its colour, icon and
    identity. `EventAgenda.categorySummariesOf` folds the scan's own output
    into one `EventCategorySummary` per category (its occurrences, the count of
    **distinct** events behind them, first/last day), so it is a **post-pass**
    costing **zero** `occursOn` calls and can only ever describe occurrences the
    scan — and its filters, and the search query — already produced. The scan
    runs uncollapsed in this mode (`collapseRecurring: false`), because the card
    wants both numbers and the collapse pass would throw the occurrence tally
    away. Categories are ordered by first in-window occurrence, matching the
    time ordering of everything else in the agenda.
  - The card's subtitle leads with **distinct events** (a daily event across
    ninety days is one event, not ninety), adds the occurrence tally only when
    it exceeds that count, then the range: *"12 events · 47× in window ·
    Aug 23 – Sep 21"*. `AgendaEventSummaryRow` is not an `AgendaEntryRow`, so
    the entry counts exclude it like its two siblings, and in summary mode
    `buildAgendaRows` walks an **empty occurrence cursor** — the cards are a
    fold of the same list, so leaving the rows in would show everything twice.
- **Summary cards sort on `(priority, insertion index)`, never priority alone.**
  `List.sort` is not stable in Dart and cards legitimately share a band — every
  event category sits in the event band (0), two fasting traditions share 160 —
  so a bare priority sort let identical input reshuffle between rebuilds. Events
  lead, then the holiday card (150), then fasting (160), matching the day panel.
- **The drill-down can edit (2026-08-23).** `AgendaDayListEntry.onEdit` is an
  optional trailing action: event rows open the editor with it, while a holiday
  or fasting day has nothing to open and leaves it null, which is also what
  keeps those rows free of an empty action strip. The sheet **resolves an
  intent rather than running it** — `Future<({DateTime? focusDay, VoidCallback?
  edit})?>` — so the editor opens after the sheet has closed instead of stacked
  on top of it, the same contract `EventDetailSheet` follows. That keeps the
  sheet dumb: still no facade reads, and its one string (the edit tooltip) is
  passed in.
- **Fasting presentation** (`fastingDisplay`, an `AgendaFastingDisplay` of
  `everyDay` / `periods` / `summary`, **`periods` by default**): a
  `SegmentedButton` in the filters sheet's Display section, shown only when
  `FastingCalendar.isEnabled`. It replaced the `collapseFasting` bool on
  2026-08-23 — three mutually exclusive presentations of one thing, where a
  second bool stacked on the first would have encoded "collapse *and*
  summarize". Persisted by name under `calendar_upcoming_fasting_display`;
  when that key is **absent** the retired `calendar_upcoming_collapse_fasting`
  boolean is read once as a fallback (`true` → `periods`, `false` →
  `everyDay`) and never written again, so no configuration resets on update
  and no migration pass was needed.
  - **`periods`** is the shipped collapse, structurally different from
    collapse-recurring — fasting days never enter the event scan, and a Lent is
    a *run of one period*, not a repeated id. `EventAgenda.fastingRunsInRange`
    groups the in-window days **per (tradition, period)** — never by the
    boolean `isFastingDay`, which is wrong in both directions: a period the
    personal weekday/month scope sparsified would shatter into one-day rows,
    and two different periods that happen to touch would fuse into one span. A
    **multi-day** period (`greatLent`, `apostlesFast`, `dormitionFast`,
    `nativityFast`, `cheesefareWeek`, `lent`, `advent`, `ramadan` — the ones
    whose days can legitimately be sparse) bridges a gap of up to **7 days**;
    everything else, the year-round weekly fasts included, keeps strict
    contiguity, because bridging the weekly rule would fuse a whole window into
    one meaningless span. Each run's edges are then walked **outward past the
    window** under the same gap rule (capped at `maxRangeDays` *steps* per
    direction, via the memoized `FastingCalendar.on` — never `occursOn`), so a
    clipped period still reports its true extent. `FastingRun.dayCount` counts
    the days actually **marked**, not the calendar distance between the edges —
    for a contiguous run they agree, for a sparse one only the count is honest.
    `buildAgendaRows` emits one row per run on its first in-window day, taking
    the provider entry matching the run's tradition (entries are keyed
    `fasting:<tradition>`, and several runs may open on the same day) with its
    subtitle swapped for "Nov 15 – Dec 24 · 40 days"; a run of one marked day
    keeps the day's regime instead.
  - **`summary`** is one card for the whole window, **per enabled tradition**
    (not per fast — a window holding Lent *and* the weekly rule would otherwise
    be right back at several cards). `EventAgenda.fastingSummariesInRange`
    walks the window once, accumulating one `FastingSummary` per tradition:
    the weekday set actually marked, first/last marked day, the marked-day
    count, and the distinct span periods present in first-seen order. Every
    number is **window-scoped** — unlike a run, which reports a period's true
    extent because it *is* the period, a summary describes "fasting in this
    window", and claiming days outside it would make the card disagree with the
    list it summarizes. Traditions with no marked day produce nothing, and the
    result follows `FastingTradition` declaration order (matching
    `FastingCalendar.on`). `buildAgendaRows` emits the cards **before the first
    month/day header** as `AgendaFastingSummaryRow`s — deliberately *not*
    `AgendaEntryRow`s, so the panel's "N entries" count leaves them out with no
    extra logic: a card summarizes entries rather than being one. The entry is
    synthesized in the agenda layer (icon/colour/description/priority from the
    tradition's `FastingTraditionStyle`, exactly as a run row resolves them),
    with the title preferring `titleOverride`, then the window's single named
    fast, then the tradition's name. The subtitle is three fragments joined by
    `' · '`: the weekday pattern (all 7 → `recurrenceDaily`, Mon–Fri →
    `recurrenceWorkdays`, Sat–Sun → `recurrenceWeekends`, else abbreviated
    locale weekday names joined with `', '` — Monday-first, no conjunction,
    whose placement is locale-dependent), the span (exact `rangeLabel` up to
    **62 days**, a `monthRangeLabel` beyond it), and `upcomingFastingSpanDays`.
    Tapping the card focuses its first in-window day.
  - **`everyDay`** is the uncollapsed listing, one row per marked day.
  - The query filter is handed to the run walk **and** the summary scan, so
    neither can claim days the search excluded. `fastingDisplay` stays out of
    `restrictiveFilterCount` and the summary-chip row for the same reason
    `collapseRecurring` does: it condenses rows, it never hides content.
- **Holiday presentation** (`holidayDisplay`, an `AgendaHolidayDisplay` of
  `everyDay` / `summary`, **`everyDay` by default**, 2026-08-23): the two-value
  twin of `fastingDisplay`, with no `periods` analogue because a holiday is a
  single day and has no run to collapse into. A second `SegmentedButton` under
  the fasting one in the filters sheet's Display section — **ungated**, since
  holidays are always available where fasting waits on `FastingCalendar
  .isEnabled`. Persisted by name under `calendar_upcoming_holiday_display`; a
  new axis rather than a replacement, so unlike the fasting key it has no
  legacy value to fall back on and no migration.
  - **No scan of its own.** `_recomputeHolidays` is untouched: the days are
    already resolved, query-filtered and ascending, so `summary` is a pure
    *rendering* choice over the same list. `holidayDisplay` in the view's
    `_rowsFor` memo key is the whole mechanism — `didUpdateWidget` needs no
    branch for it, and flipping the control costs zero `occursOn` calls.
  - In `summary` mode `buildAgendaRows` walks an **empty** holiday cursor (so
    no day header or entry row is emitted for a holiday-only day) and builds
    one `AgendaHolidaySummaryRow` from the same `holidayDays` list. Icon,
    colour, key and priority mirror `PublicHolidaySummaryProvider` exactly;
    the title is the existing `upcomingShowHolidays` ("Holidays") and the
    subtitle is `"<upcomingHolidayCount> · <rangeLabel(first, last)>"`.
- **Summary cards sort by `DaySummaryEntry.priority`**, not by a hardcoded
  order: the public holiday sits at 150 and fasting defaults to
  `FastingRowPlacement.afterHolidays` (160), so the holiday card leads — and a
  tradition the user placed `first` (10) outranks it, exactly as it does in the
  day panel. One ranking rule for both surfaces instead of two.
- **The drill-down** (`agenda_day_list_sheet.dart`, 2026-08-23) is shared by
  both summary cards: an `IconButton` on the card's right (`onShowAll`,
  `upcomingShowAllDays`) opens `AgendaDayListSheet`, which lists every day the
  card stands for and pops the tapped one; the view routes it back through
  `onDaySelected`, already tagged `CalendarSelectionSource.agendaRow` by the
  panel, so choosing a day never re-anchors the list it came from. Rules:
  - **Its scope is the card's scope** — the agenda window. A sheet reaching
    further would contradict the number the user just tapped. This is also why
    `FastingSummary` carries `days`: re-walking the window in the sheet would
    drop the scan's `dayFilter` and quietly disagree with `dayCount`. The two
    are the same list by construction (`days.length` *is* the count).
  - **The sheet is deliberately dumb** — no `PublicHolidays`, no
    `FastingCalendar`, no `AppLocalizations`. It renders a pre-resolved
    `AgendaDayList` (the card's own title + subtitle, plus `AgendaDayListEntry`
    rows), which is what lets one sheet serve both cards and a third source
    later. The entry builders live beside `_fastingSummaryEntry` in
    `agenda_list_view.dart`, and are called **on press**, never per frame.
  - Row titles differ per source on purpose: a holiday list leads with the
    **name** (every row is a different holiday, `labelOf` carrying the
    "(observed)" suffix) and a fasting list with the **date** (every row
    belongs to the same fast, so only the date varies). Both dates go through
    the existing `AgendaListView.dayHeaderLabel`, inheriting its locale cache
    and its Today/Tomorrow labels; the fasting subtitle reuses
    `FastingSummaryProvider` filtered to the tradition, exactly as
    `_fastingEntries` does for run rows.
- **Three independently-suppressible layers.** The sheet presents them as three
  peer toggles — **Events / Holidays / Fasting** — with All / Recurring /
  One-time as a `SegmentedButton` *under* Events. The model underneath is
  unchanged: one mutually-exclusive `AgendaEventType` axis where **Events off ⇔
  `none`**, applied in the scan's candidate pre-filter (`recurring` =
  `rule is! OneTimeRecurrence`, so specific-dates counts as recurring; `none`
  short-circuits the event scan to empty, which is how "upcoming holidays
  without events" is expressed). The `upcomingEventTypeNone` ARB key is gone —
  the state is now reached by switching Events off, and the *summary* chip for
  it reads `upcomingEventsHidden` ("No events"). Holidays and fasting are day
  annotations toggled independently and interleaved by `buildAgendaRows`'
  three-cursor ascending merge (`EventAgenda.fastingDaysInRange` mirrors
  `holidayDaysInRange` and reuses `FastingSummaryProvider`). The **fasting chip
  is hidden** unless a tradition is configured (`FastingCalendar.isEnabled`),
  and the priority + category sections hide while Events is off. Both annotation
  scans respect the text query (matched against their localized labels).
- **The window starts today, unless `followSelectedDay` is on** (default off).
  The anchor is **panel-owned state** (`_CalendarBottomPanelState._agendaAnchor`
  → `UpcomingAgendaView.anchorDay`), not `CalendarPageLoaded.selectedDay`,
  because the selection and the window are two different things. `_syncAnchor`
  holds every rule: following off ⇒ the anchor is today (which also picks up a
  date rollover on the next rebuild); no `previous` ⇒ resolve from scratch
  (filters loaded, or the toggle just flipped on); an
  `CalendarSelectionSource.agendaRow` selection **never** re-anchors; anything
  else follows a selection that actually changed. A custom range still overrides
  the anchor entirely, and the rescan stays guarded (`anchorChanged =
  !hasCustomRange && anchor moved`), so an anchor move under a pinned range
  costs nothing. Not persisted: reopening starts from today. The four
  wall-clock reads that must **stay** on `now()` — the picker's initial range,
  the Today/Tomorrow row headers, `withoutElapsedRange`, and the drill-down
  sheet's own `today`, resolved once per open in `_showDayList` — are not
  anchor material. The rule behind the list is the useful one: a **per-open**
  or per-build clock read is fine, a **per-row** one is not.
- **`SelectCalendarDay` carries a `CalendarSelectionSource`**
  ([lib/models/calendar_selection_source.dart](../lib/models/calendar_selection_source.dart)):
  `grid` (a day cell), `agendaRow` (a row in the agenda) or `navigation`
  (initial load, "today", the month/year picker). Required on the event, so a
  new dispatch site has to decide rather than silently inheriting a default that
  would make the agenda re-anchor on its own rows again. It rides on
  `CalendarPageLoaded.selectionSource` and is **excluded from both
  `sameGridInputs` and `samePanelInputs`** — nothing renders from it, so
  re-selecting the same day from a different surface must not repaint 42 cells;
  a source change that matters always arrives with a `selectedDay` change, which
  both tests already catch.
- **The anchor rescan stays cheap and unsurprising** (2026-08 regression fix,
  [calendar-anchor-perf-regression-2026-08.md](calendar-anchor-perf-regression-2026-08.md)):
  a query-only change debounces the scan ~200 ms (the field stays live); an
  anchor-driven rescan is synchronous and scrolls the agenda to the top so the
  tapped day becomes the first row; and the panel's `BlocBuilder` uses
  `CalendarPageLoaded.samePanelInputs` (every input **except** `focusedDay` /
  `format`), so month paging no longer rebuilds the panel or re-runs the scan —
  paired with `_onChangeFocusedDay`'s no-op guard against the page-settle emit.
- **Filter chrome lives in a sheet, not the panel** (2026-08-22 redesign,
  [upcoming-agenda-redesign-roadmap.md](upcoming-agenda-redesign-roadmap.md)).
  [agenda_filters_sheet.dart](../lib/widgets/agenda_filters_sheet.dart) holds
  Period / Show / Priority / Categories / Display, edits a **local draft** and
  returns it on Apply (never live-applies — that would rescan behind the sheet);
  its Reset restores every sheet-owned field but **preserves `query`**, which
  the sheet does not own. Inline the panel keeps only: the search field, a
  `Badge.count` on the tune button, one horizontally-scrolling row of removable
  summary chips, and the header line. `filtersExpanded` and its settings key are
  retired (the orphaned stored value is inert; no migration).
- **Summary chips show only what is *narrowing* the list** — custom-or-non-default
  window, event type, priorities, categories. `UpcomingAgendaFilters
  .restrictiveFilterCount` is the single definition the badge and the chip row
  share. Layer additions (holidays, fasting) and the collapse switches are
  deliberately excluded: they add or condense rows, so they can never answer
  "why is this missing", which is the question the row exists for. Each chip's
  body opens the sheet and its "×" (tooltip `upcomingRemoveFilter`) resets that
  one filter.
- **The Period axis is one mutually-exclusive choice across six chips**
  (2026-08-29; since the 2026-09-27 Tier 1 addendum the six are the items of
  one `FormMenuRow`, the rules below unchanged): the three rolling presets (`UpcomingAgendaFilters.rangePresets`
  = 7 / 30 / 90 days counted forward from the anchor), two calendar-year
  windows, and Custom. The year windows are
  `AgendaPeriodMode { rollingDays, wholeYear, restOfYear }` on the filters
  model — an enum rather than more `rangePresets` entries because they are
  *anchored*, not counted: `wholeYear` is 1 Jan – 31 Dec of the anchor's year
  and **reaches into the past on purpose** (a birthday in March is still
  findable in August, which is what the mode exists for), `restOfYear` runs
  from the anchor to 31 December. `presetWindow(anchor)` derives both on every
  read rather than storing dates, so unlike a pinned custom range neither can
  go stale — there is no `withoutElapsedRange` equivalent to write. A year is
  at most 366 days, exactly `EventAgenda.maxRangeDays`, so `resolveRange` never
  clips December off a window the header claims to show, and the scan gains no
  new worst case (a query already reached 366 days). Picking a year chip clears
  any pinned range; picking a preset returns to `rollingDays` and keeps its
  `rangeDays`, so dropping the year view returns to the rolling window the user
  last chose. Persisted by name in `calendar_upcoming_period_mode`; an absent
  key is `rollingDays`, which is what every existing install meant.
  `AgendaFiltersSheet.periodModeLabel` is shared with the panel's summary chip
  so the sheet and the chip that undoes it cannot name a window differently.
  In `didUpdateWidget` the anchor-driven rescan is suppressed while `wholeYear`
  is active and the anchor stays inside its year — the window did not move, so
  a grid tap must not pay for a 365-day rescan.
- **The Custom period chip is an `InputChip`** whose delete "×" (tooltip
  `upcomingClearRange`) clears the range back to the anchored preset window; the
  "×" shows only while a range is active. `showCheckmark: false` keeps the
  `date_range` avatar as the chip's identity instead of swapping in a checkmark.
  It now lives in the sheet's Period section, labelled with the active range.
  *(Superseded 2026-09-27: the chip is the "Custom range…" item of the Period
  menu; picking any other item clears the range, and the panel's summary chip
  is the one "×" left — the Tier 1 addendum.)*
- **The header line carries the anchor chip.** While the anchor drives the
  window and sits off today (`!hasCustomRange && anchorDay != today`), an
  `InputChip` reads `upcomingAnchorFrom` ("from Aug 25") and its "×"
  (`upcomingResetAnchor`) returns the window to today. With `followSelectedDay`
  off the anchor is always today, so the chip never appears.
- Text matching folds case *and* diacritics through the note search's
  `normalizeForSearch`, so "sarbatoare" finds "Sărbătoare" here exactly as in
  note search. Holiday labels match localized.
- Rendering: [lib/widgets/upcoming_agenda_view.dart](../lib/widgets/upcoming_agenda_view.dart)
  (controlled; owns nothing persistent) over
  [lib/widgets/agenda_list_view.dart](../lib/widgets/agenda_list_view.dart)
  (row list memoized on input identity + locale; holiday days interleave so a
  holiday-only day still gets a header; rows reuse `EventSummaryProvider`, so
  agenda and day panel cannot drift). `AgendaRow` has **three** variants:
  `AgendaMonthHeaderRow` (emitted only when the built rows span ≥ 2 months, with
  `showYear` when the window crosses one), `AgendaDayHeaderRow`, and
  `AgendaEntryRow` (carrying `occurrenceCount`). **Every entry row is an
  `_AgendaCard`** — the roomier `Card` + accent-stripe + `ListTile` +
  `CircleAvatar` layout, holidays and fasting included (those get
  `trailing: null`, having no event to edit or open). Two restylings were tried
  on 2026-08-22 and both reverted: a denser card interior, and slim tinted
  annotation rows for the `entry.event == null` entries. The bigger card is the
  intended look on every row type — do not restyle without asking. All four
  `DateFormat` skeletons the agenda uses are cached per locale on
  `AgendaListView` (`rangeLabel`, `anchorLabel`, `monthLabel`,
  `dayHeaderLabel`) — never construct one per row. Note `buildAgendaRows` now
  formats dates for a collapsed fasting span, so a bare unit test of it must
  `initializeDateFormatting` first; in the app the localization delegates
  already have.

### Day timeline

[lib/widgets/day_timeline_view.dart](../lib/widgets/day_timeline_view.dart) +
pure layout [lib/utils/day_timeline_layout.dart](../lib/utils/day_timeline_layout.dart):
the only surface rendering `EventTime.durationMinutes`. Overlapping events
pack into side-by-side columns **per overlap cluster**; all-day events pin to
a chip strip above the grid; a "now" line shows on today. Blocks use
`colorValue ?? category.color` (the `EventDayBarProvider` rule). All vertical
placement goes through one `_offsetOf` helper so gridlines, blocks and the
now-line cannot drift.

### `.ics` export

[lib/utils/ics_serializer.dart](../lib/utils/ics_serializer.dart) →
`ImportExportService.exportCalendar` → `ExportCalendarRequested` on
`ImportExportBloc` → `shareExport`. Floating local time (the app stores no
timezone); `DTSTART` moves to the first *real* occurrence so `BYDAY`/interval
phase can't drift; workdays emit `BYDAY=MO..FR` + `EXDATE`s for holidays;
holidays-only and specific-date sets emit `RDATE`s; expansions bounded by
730 days. `ExportFormat` was deliberately **not** extended (it would leak
into note-format pickers); `.ics` is registered with `sweepStaleExports`.
Entry point: calendar app-bar overflow menu.

### Priority scale (v18): 1 is highest

- Stored priorities read like **P1..P5 — lower number = higher priority**.
  The v18 migration flips existing rows (`p -> 6 - p`) inside the upgrade
  transaction, flips the persisted agenda priority filter, and folds the
  retired `calendar_upcoming_min_priority` threshold key into
  `calendar_upcoming_priorities`.
- **Backup version is now 7**; backups < 7 carry the old 5-is-highest values
  and are flipped on import in `BackupService.importFromJson`.
- Display lives in one place:
  [lib/constants/event_priorities.dart](../lib/constants/event_priorities.dart)
  (`iconFor`: double-up / up / drag-handle / down / double-down;
  `labelOf`: Highest..Lowest). The editor picks priority with icon+label
  ChoiceChips (the numeric stepper died with the flip — a "+" that lowers
  priority cannot be made unambiguous); the agenda's filter chips carry the
  same icons; agenda row badges show the label for non-Normal priorities.
- Ranking sites all agree: `EventAgenda.compareWithinDay` (ascending),
  day bars / day summary map `event.priority - kMinEventPriority` into the
  0-is-top band, and the `.ics` `PRIORITY` maps 1→1, 3→5, 5→9 (RFC 5545
  shares the 1-is-highest direction).

### Navigation fix that lives here

Opening an event's linked note (and last-location restore) now passes
`NoteRepository.noteToMetadata(row)` to the editor, so the title bar shows
the real note title instead of "New note".

## Addendum (schema v26): presence tracking

Recurring events can opt in to **presence tracking** (`tracks_presence`, v26
additive column; editor switch at the end of the When section, shown when
the rule has many occurrences, save mirror `recurring && flag` like
`retroactive`'s). A missed day is one live row in `calendar_event_absences`
— PK `{event_id, day}`, plus the five notes/folders CRDT columns, stamped in
`EventAbsenceDao` (`db.generateHlc()`, `db.deviceId`, read-then-write
`version + 1`). Un-marking **tombstones** the row; re-marking resurrects it
with `created_at` intact — a last-writer-wins element set, cloud-ready from
birth (cloud-sync phase-02 — now **v31** — wires transport; absences
**sync**, and since v28 per-occurrence descriptions do too).

- **One read entry point**: `EventPresence`
  (`lib/constants/event_presence.dart`) — `appliesTo(event)` is
  `tracksPresence` alone since analytics S1 (2026-11-04; before it
  `&& rule is! OneTimeRecurrence` — a tracked one-off now carries marks,
  while `shapeOf` and `PresenceAdherence.compute` keep that gate inline),
  `isMissed(eventId, day)` is an O(1) probe safe inside
  `DayBarProvider.barsFor`. Published by `EventPresenceService` (the
  `EventOccurrenceService` shape minus the global flag — opt-in is per
  event); `reset()` clears the singleton **and** the facade.
- **Presence is render-only.** It never changes `occursOn`, the bloc's day
  cache, `EventAgenda` scans, `countOccurrences` labels, or `.ics`.
  `SetOccurrenceMissed` / `ClearOccurrenceMissed` bump `occurrenceRevision`
  and never `_invalidateDayCache()`.
- **Display**: `CalendarMissedDisplay` (`faded` | `hidden`) on
  `CalendarAppearance` (`SettingsKeys.calendarMissedDisplay`, default
  `faded`, Calendar Settings → Events, in reset-to-defaults). Grid bars fade
  with `CalendarColors.missedEventAlpha` or are skipped before consuming a
  `maxDayBars` slot; the agenda (mode in its row-memo key; a day whose only
  occurrence is hidden loses its header, though the panel-level count still
  counts hidden occurrences) and the timeline (all-day chips included,
  filtered before layout) follow the setting; the **day summary panel always
  shows missed rows, faded** — it is the toggle surface. Marking: a trailing
  `IconButton` on presence-tracked day-panel rows (replaces the chevron), or
  the Present/Missed `SegmentedButton` in the detail sheet (immediate write
  + haptic, no debounce).
- `DaySummaryEntry` carries `presenceTracked` / `missed` (both in `props` —
  the agenda's identity-based row memo depends on them).
- **Backup**: additive `eventAbsences` key — live rows only, no CRDT fields
  (backups are not a sync channel; `importAbsence` regenerates identity
  while preserving `createdAt`/`updatedAt`), no version bump, and the same
  absent-key-with-present-`calendarEvents` clear rule as occurrences.
- Since v27, a single-event delete tombstones the event and bulk-tombstones
  its absences in one transaction; occurrence descriptions are still
  hard-deleted (device-local), and bulk wipes stay hard.
- Design record: `docs/presence-tracking-roadmap.md`.

## Addendum (schema v27): `calendar_events` CRDT + agenda/detail fixes

`calendar_events` carries the five CRDT columns since v27 — with
`DEFAULT ''` on `hlc_timestamp`/`device_id` (an `ALTER TABLE` on a populated
table demands a default; the migration backfills real identity in one
`UPDATE` bound to `generateHlc()`/`deviceId`, and every write path stamps,
so `''` never survives a write). Layering is unchanged: the domain
`CalendarEvent` has no CRDT field; everything lives in `CalendarEventDao`.

- `upsert` — read-then-write: miss → `version 1`; hit → fresh HLC/device,
  `version + 1`, `createdAt` masked, and **explicit `isDeleted: false` +
  `deletedAt: null`** — an id-reusing restore over a tombstone must
  resurrect, never update an invisible row. `importData`'s hard wipe stays
  hard forever as the second belt.
- Single-event delete = `softDeleteById` (the `softDeleteNote` shape) +
  `EventAbsenceDao.tombstoneForEvent` (bulk, one shared HLC) + the
  occurrence cascade (hard here; tombstoning since v28), in one transaction.
  `deleteAll` and import wipes stay hard — "Delete all events" promises
  permanence; cloud-sync phase-02 (now **v31**) owns the synced-wipe
  decision and needs only `owner_id` + transport.
- `reassignCategory` — one `customUpdate`: `version = version + 1`, one
  shared HLC, `Variable<DateTime>` binds, `AND is_deleted = 0`.
- `getAll()` filters `is_deleted = 0` behind the now-**partial**
  `idx_calendar_events_start_date`; the migration `DROP`s the full index
  first (`IF NOT EXISTS` would strand upgraders on the full one). One
  filtered read path → grid, panels, agenda, timeline, backup export and
  `.ics` agree for free. A real v26→v27 migration test pins the backfill,
  the index swap and idempotence.

Agenda: rows are built once by the pure top-level `buildAgendaRows`
(`agenda_list_view.dart`; pure *given* the `EventPresence` /
`OccurrenceDescriptions` facades — memos over it must key
`occurrenceRevision`). `UpcomingAgendaView` owns the six-key memo and
derives the panel header count from the `AgendaEntryRow`s it renders —
exact in hidden mode, counting visible entries (holiday entries
individually). `AgendaListView` is a stateless renderer of `rows`. The day
summary panel's count is deliberately unchanged — it always shows missed
rows, so its count already matches its screen.

Detail sheet: the Date row shows the opened occurrence day (`widget.day`;
the presence chips directly beneath mark that date), and a Start date row
(`eventDate`; until 2026-09-26 a label-less `Icons.event_repeat_rounded`
row reading "Repeats since {date}") follows the Repeat row for recurring
events whose series anchor differs.

Design record: `docs/calendar-cloud-readiness-roadmap.md`.

## Addendum (schema v28): per-event description scope + occurrence CRDT

The v24 global per-occurrence-descriptions setting is gone. Each recurring
event carries `per_occurrence_descriptions` (default 0, the
`tracks_presence` twin): on, the event keeps a separate description per day
with its own description as the template; off, one shared description
updates everywhere. The v28 migration converted intent settings-driven —
exactly when the stored value of the frozen literal
`'event_per_occurrence_descriptions'` was `'true'`, every live repeating
event was flagged on (`WHERE rule_kind != 'oneTime' AND is_deleted = 0`),
so a global-ON user saw zero change; the `SettingsKeys` constants and the
service's whole flag half (`enabled`/`setEnabled`/`_readEnabled` and the
post-import re-reads) are deleted, and the settings-page entry is gone.

- **The gate lives in the facade**: `OccurrenceDescriptions.appliesTo` =
  `event.perOccurrenceDescriptions && rule is! OneTimeRecurrence`. Because
  `descriptionFor` calls it, the detail sheet, day-panel badge, agenda
  narrowing and both row surfaces followed the flag with no widget edits.
- **The editor reads its draft, never the saved row**: `_scopeGateOpen`
  (= rule-has-many-occurrences && the sheet's `_perOccurrenceDescriptions`
  state) gates `_scopeControlVisible`, `_resolveOccurrenceOutcome` and
  `_syncScopeToRule`'s early-out. The switch sits in Details directly above
  the description field; flipping it off mid-edit parks the day text
  exactly like flipping to one-time, and Save mirrors `recurring && flag`.
- **`calendar_event_occurrences` carries the five CRDT columns** (the
  second populated-table conversion: `DEFAULT ''` identity + one-statement
  backfill). `EventOccurrenceDao` is the `EventAbsenceDao` shape plus
  `description`: `getActive`, read-then-write `upsert` (explicit
  `isDeleted: false` + `deletedAt: null` on the update branch — re-writing
  a reset day resurrects its row, `created_at` intact), `tombstone`
  (= "reset this day"), `tombstoneForEvent`, `importOccurrence` (fresh
  identity, audit timestamps preserved); the hard variants serve
  wipes/import only.
- **A single event delete tombstones all three tables** — event, absences,
  occurrences — in one transaction, one statement each.
- **Backups**: the flag rides the event map additively; version stays 7.
  Pre-v28 backups restore with every flag off and rows dormant — the flag
  was never in the settings allowlist, and an archive that never carried
  intent is not mined for it; enabling an event restores its imported day
  texts.
- Phase-02 (renumbered **v31**) syncs occurrences —
  `keyLastEventOccurrenceHlc = 'last_event_occurrence_hlc'`, delta feeds in
  the notes shape.

Design record: `docs/description-scope-roadmap.md`.

---

## Addendum (schema v29): event templates

Reusable presets: everything an event needs **except a date**. Applying one to
a day stamps out a `CalendarEvent` anchored there.

- **A separate entity from categories, deliberately.** A category is a
  taxonomy — one row per kind of thing — while a user wants several presets
  inside one ("Push day" and "Leg day" both under Gym). Folding defaults into
  `calendar_categories` would cap that at one preset per category forever.
- **`calendar_event_templates`** (PK `id`) carries category, `rule_kind` /
  `rule_payload`, `start_minute` / `duration_minutes`, description, icon,
  colour, `tint_icon`, priority, `retroactive`, `count_occurrences` /
  `count_style`, `tracks_presence`, `per_occurrence_descriptions`,
  `sort_order`, audit timestamps and the five CRDT columns **from birth** (the
  v27 retrofit priced the alternative: five ALTERs plus a backfill; a table
  that starts empty gets the shape for free, with no `DEFAULT ''` deviation).
- **`name` doubles as the stamped title** — no `title` column. Categories set
  the one-label precedent; a separate column is additive later.
- **No `note_id`**: a linked note is per-instance, and stamping one note onto
  many events would break the money ledger's per-(day, note) attribution.
- **Nullable means "defer to the default at apply time"**, and only where
  `null` already means that on the event: `icon_key`, `color_value`,
  `start_minute` / `duration_minutes` (null time = all-day, which is why there
  is **no `all_day` column**), `description`, `rule_payload`.
- **`SpecificDatesRecurrence` collapses to one-time on capture** — absolute
  dates are meaningless in a template.
- **`EventTemplate.buildEvent` clears the repeat-only flags for a one-time
  rule** (`retroactive`, `countOccurrences`, `tracksPresence`,
  `perOccurrenceDescriptions`), matching the editor's own save guards.
- **No index**: the read path is one `getAll()` into memory at startup over a
  table of dozens of rows (the v24 occurrences precedent).
- **`RecurrenceCodec`** (`lib/models/recurrence_rule_codec.dart`) is now the
  one encoding of a rule into `rule_kind` / `rule_payload`;
  `CalendarEventService` delegates to it. Two hand-written copies would drift
  the first time a rule kind is added, and a template that encodes `weekly`
  differently from an event is a rule that silently changes meaning when
  applied.
- **Two entry points, and only two.** Primary: **long-press a day cell** →
  `EventTemplatePickerSheet` → **immediate create** plus an Undo snackbar,
  because the two things that normally need confirming — title and date — are
  already decided. When the rule does not fire on the pressed day (a weekly
  template whose weekday set excludes it) the snackbar names the day it will
  actually land on instead of letting it look like nothing happened. Secondary:
  **"Save as template"** at the bottom of the event editor's scroll body, above
  Delete — the inline header keeps one leading icon (`close`, or `back` on
  the detail-sheet reopen loop, 2026-08-31 — see §6.3) | title | Save.
- **Backups**: additive key `eventTemplates`, version stays 7. Strand rule
  keyed to **categories**, not events: an absent key alongside a present
  `calendarCategories` clears the table, because the category import just wiped
  the id space templates point into. Imported after categories.
- `ImportExportService.archiveVersion` stays **1** — the notes `.zip` carries
  no calendar data.

## Addendum (schema v30): skip this occurrence

Cancelling a single occurrence of a recurring event. **Not** the same thing as
marking one missed, and the difference is the whole design:

| | missed (v26) | skipped (v30) |
| --- | --- | --- |
| gate | `tracksPresence` opt-in | any recurring event |
| layer | rendering | **membership** |
| `occursOn` | still true | **false** |
| day cache | must **not** invalidate | **must** invalidate |
| revision | `occurrenceRevision` | **`membershipRevision`** |
| `.ics` | exports as an occurrence | exports as an `EXDATE` |

- **A new table, not a `status` column on `calendar_event_absences`.** A
  discriminator would make "a live row means missed" — the invariant three
  surfaces and the backup strand rule are built on — conditional on every
  reader remembering to filter it. The roadmap's floated `status` column
  remains available *within* the absence table for partial/late.
- **The filter lives in `CalendarEvent.occursOn`, and only there.** That is the
  one choke point the day cache, `EventAgenda`, `monthNetFor`, the detail
  sheet's upcoming chips and the date pickers already go through, so a skip
  reaches all of them without any of them knowing skips exist. Reading a static
  facade from the model layer follows the precedent `RecurrenceRule.occursOn`
  already set with `PublicHolidays`.
- **This is the deliberate inverse of the hidden-category filter**, which is
  render-time only, forever: hiding a category changes what you are looking at,
  cancelling an occurrence changes what is there. Both rules must stay stated
  side by side.
- **The `OneTimeRecurrence` gate was lifted by analytics S1 (2026-11-04,
  decision B of `docs/calendar-analytics-roadmap.md`)**: a one-off can be
  cancelled from its detail sheet (a skip on its start day, restorable in
  place), so `EventSkips.appliesTo` is `true` and `occursOn` subtracts the
  skip for every shape. What used to keep a stale row from hiding a
  one-time event is now done at the write sites — a save that makes a rule
  one-time or moves a one-off's start day clears its skips
  (`CalendarEvent.strandsSkipsOf`, the editor and the Dates sheet) — and
  once by the v45 sweep for rows older builds had left.
- **`membershipRevision` cannot ride `occurrenceRevision`.** That revision
  contractually means "the overlay changed, do **not** rescan";
  `UpcomingAgendaView` forwards it into its row memo but never re-runs its
  scan on it. A skip must rescan. It is also load-bearing for the emit itself:
  after a skip `allEvents` is value-equal, so without a bump `Equatable` drops
  the state and the grid keeps drawing an occurrence that no longer exists.
- **Counts are unaffected**, and correctly so: `RecurrenceFormatter.countLabel`
  is elapsed-*period* arithmetic from `startDate`, so a cancelled Week 3 leaves
  Week 4 as Week 4. This mirrors decision 3 of the presence roadmap.
- **`markSkipped` also clears any absence mark on the day** — an occurrence
  that does not exist cannot have been missed, and leaving the mark would
  resurface it the moment the skip is undone.
- **`.ics` needs explicit handling.** `IcsSerializer` queries `event.rule`
  directly so it can drop `retroactive`, which drops the skip filter with it.
  Three sites: `_firstOccurrenceOf` skips cancelled days so `DTSTART` is always
  real; `_exceptionDates` emits an `EXDATE` per cancelled day **only for rules
  that actually emit an `RRULE`** (`_hasRrule`); `_additionalDates` filters
  cancelled days out of the `RDATE` list, since an RDATE that is also an EXDATE
  is noise.
- **UI, two entry points, both routed through the page** so persistence stays
  on one path: "Skip this day" in the detail sheet (returns
  `EventDetailAction.skipOccurrence`, page dispatches with Undo — the sheet
  cannot write, because the occurrence it describes is about to stop existing),
  and a **"Skipped days"** `_PickerTile` in the editor's When zone (editing +
  recurring only) opening `CalendarDatePickerSheet.pickMulti`. The sheet stays
  write-free: `EventEditorSaved.skippedDays` (null = untouched) is diffed
  against the facade by `calendar_page.dart`.
- **`pickMulti` gained `allowEmpty`** (default false, preserving its contract).
  Skips are the first caller where an empty set is legitimate — clearing it is
  how the user restores every occurrence.
- **Backups**: additive key `eventSkips`, version stays 7, standard event-keyed
  strand rule. Getting this wrong is worst of the three: a stale skip does not
  render a wrong colour, it **hides** occurrences of whatever event later takes
  the id. Same reason `EventSkips.resetCache()` in the reset contract matters
  more here than for presence.

## Addendum: day-cell tint layers

The day cell's background is now a general, settings-driven **tint layer**
system rather than a single hardcoded fasting wash.

- `CellTintProvider` / `CellTintResolver`
  (`lib/services/cell_tint_resolver.dart`) mirror `DayBarProvider` /
  `DayBarsResolver`, including the purity contract: `tintFor` runs for every
  visible cell on every rebuild, so static facade probes only — no I/O, no
  BLoC, no recurrence expansion.
- The cell paints at most one **wash** plus one **edge stripe**, both arriving
  with alpha already applied. `CalendarDayCell` stays a dumb painter and never
  learns which source won.
- **Event tint**: exactly one event contributes — the top one by
  `EventAgenda.compareWithinDay`, the same event the panel lists first.
  Averaging a day's colours yields a hue no event on it actually has. Colour
  follows the day-bar rule (`colorValue ?? category.color`) and ignores
  `tintIcon`, like every other grid surface. **Alpha encodes priority**
  (`CalendarColors.eventTintAlphaByPriority`, P1 strongest) — that is the whole
  point of the feature, so the ramp must stay monotonic.
- A missed occurrence keeps the wash it won but fades by `missedEventAlpha`; a
  hidden one cannot claim it at all.
- **Conflict is a user setting**, `CalendarTintConflict { eventWins,
  fastingWins, both }`. Under `both` the winner paints the wash and the
  runner-up a 3px left stripe at `CalendarColors.cellEdgeAlpha` — two stacked
  washes blend into a third colour belonging to neither source. A non-uniform
  `Border` cannot carry a `borderRadius`, hence the `Stack`.
- **Off by default** (`calendar_event_tint`): it repaints most cells on a busy
  calendar and competes with the marker strip the user already reads.
- Adding a source (holiday, money, training block) is implementing
  `CellTintProvider` and picking a band in `CellTintResolver.defaults` — no
  call site changes.

## Addendum: presence adherence, and calendar perf

- **Adherence stats** ship as a pure util, `PresenceAdherence.compute` — see
  the addendum in `docs/presence-tracking-roadmap.md`.
- **`monthNetFor` moved into `CalendarBloc`** and is memoized per month, paired
  with `NoteMoneyLedgerService.revision`. It used to be an un-memoized O(all
  events) scan running from `headerTitleBuilder` on every grid rebuild. The
  revision pairing is load-bearing: the ledger's per-note change stream
  rewrites entries **outside** every handler that invalidates the day cache.
- **`EventDayBarProvider` now sorts by `EventAgenda.compareWithinDay`** and
  `DayBarsResolver.resolve` uses the stable insertion-index sort
  `DaySummaryResolver` already had. Equal-priority stripes previously fell back
  to the resolver's `event:<uuid>` tie-break, so the grid and the day panel
  disagreed about which event was on top. **Visible change**, intended.
- `_buildDayCell` no longer calls `DateTime.now()` and `accentOr` per cell (42×
  a frame); both are hoisted into the grid build. The bar and tint resolvers
  are memoized on `_CalendarViewState`.
- `CalendarColors.moneyPositive` / `moneyNegative` replace the literals
  duplicated across three money surfaces, and `category_editor_sheet.dart` now
  stopped keeping its own swatch copy; it now renders `ColorSwatchPicker` (see
  the 2026-09-02 addendum).

## Addendum (2026-08-24): keyboard-aware grid, agenda card layout

- **The soft keyboard collapses the month grid to a week.** Typing in the
  agenda search field used to leave the agenda invisible: the grid is the
  non-flexible child of the page `Column`, so the `Expanded` bottom panel
  absorbed the entire keyboard shrink. The grid now renders
  `CalendarFormat.week` while the keyboard is up. This is an **ephemeral
  render-time override** — no `ChangeCalendarFormat` is dispatched, so
  `CalendarBloc.state.format` stays the user's pick and the filter sheet keeps
  showing it. (Since 2026-09-02 the collapse only runs while the calendar is
  actually showing: `_handleKeyboardInset` returns early under
  `_routeCovered`, set in a `didPushNext` override and cleared in
  `didPopNext`, so a keyboard opened in the note editor no longer collapses
  the buried grid. The gate covers the keyboard-inset pathway only —
  BLoC-driven rebuilds still land — and sheets are `PopupRoute`s, which a
  `RouteObserver<PageRoute>` never reports, so sheet keyboards keep the
  coupled collapse they exist for.)
- **The body does not resize for the keyboard.** The page `Scaffold` sets
  `resizeToAvoidBottomInset: false`, so the `Column`'s constraints never
  change when the keyboard opens and overflow is structurally impossible —
  the keyboard covers the bottom of the panel, and the grid's week-collapse
  progressively reveals agenda content above it. The compensation is extra
  bottom padding on the panel modes' scrollables, so scroll extent grows and
  everything stays reachable. (It lived in `CalendarBottomPanel.build` as one
  `MediaQuery.viewInsetsOf` read threading `bottomInset` into all three modes
  until 2026-09-02; now each of the four leaf padding sites — agenda sliver
  padding, day-summary empty state and list, timeline scroll — reads the
  inset inside its own `Builder`, so an inset frame rebuilds those subtrees
  alone, never the mode bar, headers or entry construction. See
  [calendar-perf-followups-2026-09.md](calendar-perf-followups-2026-09.md).)
  The FAB intentionally gets no inset handling: it sits behind the keyboard,
  where it was unusable anyway. A short-screen regression test pumps every
  frame of the collapse and restore — stepped and ramped, both directions —
  asserting no overflow; it goes red if the resize flag is flipped back.
- **`_KeyboardInsetProbe` still sits above the `Scaffold`.** Its original
  reason was that `ScaffoldState.build` strips the bottom inset from the
  body's `MediaQuery` whenever `resizeToAvoidBottomInset` is true — a read
  below it saw `0` forever, and the first implementation silently did
  nothing. With resize now off, body-level reads work (the panel's leaf
  padding `Builder`s use four), but the probe stays: it reads the inset in
  `didChangeDependencies` and publishes it as a `ValueNotifier<double>` so
  the **grid** subtree gets its week-collapse signal without depending on
  `MediaQuery` at all, and the probe's `build` returns `child` unchanged so
  an inset frame never rebuilds from the top. (It published a thresholded `bool` until the 2026-08-25
  coupling work below; `didChangeDependencies` always fired once per inset
  frame, and the `> 0` comparison was the only thing throwing the fraction
  away.)
- **The keyboard rebuilds the panel's padding, never its scan.** An inset
  frame rebuilt `CalendarBottomPanel` and its whole mode child until
  2026-09-02; now the inset read lives in the leaf padding `Builder`s and
  only those subtrees rebuild. Either way `sameGridInputs` /
  `samePanelInputs` are untouched and the agenda's `_rowsFor` memo absorbs
  what does rebuild. Tests assert
  `CalendarEvent.debugOccursOnCalls == 0`, `identical` `AgendaListView.rows`
  across a show+hide, and `DaySummaryResolver.debugDefaultsBuilds == 0`.
- **`onFormatChanged` is nulled while collapsed** — table_calendar's own way
  to disable the vertical-swipe format gesture — so a swipe cannot rewrite the
  chosen format even when the user was already on week.
- **One animation, not two.** The page's own 250 ms `AnimatedSize` (which
  exists for `_panelExpanded`) goes unstable once the child resizes on
  consecutive layouts and from then on tracks it 1:1 — exactly one frame
  diverges. A test pins `<= 1` divergent frame, so a future change layering a
  second real tween fails loudly. Which animator *is* the one changed on
  2026-08-25; see below.
- **Agenda cards no longer clip their date range.** `_AgendaCard` wrapped its
  `ListTile` in `IntrinsicHeight` so the 4px category stripe could stretch.
  `_RenderListTile.computeMinIntrinsicHeight` measures title/subtitle at the
  **full** tile width, ignoring the leading `CircleAvatar` and the trailing
  icon strip, so the tile got a tight height that `performLayout` — which lays
  text out at `tileWidth - titleStart - adjustedTrailingWidth` — then
  exceeded; `size = constraints.constrain(tileSize)` clamped it back and
  `Card`'s `Clip.antiAlias` sliced the wrapped second line in half. The stripe
  is now a `Positioned(left: 0, top: 0, bottom: 0, width: 4)` strip in a
  `Stack` behind the tile, which stretches without constraining it.
- **Summary subtitles put the date range on its own line.** `secondaryLine`
  renders the range as a separate ellipsized `Text` instead of joining it into
  the `' · '` string, with
  `isThreeLine: description != null || range != null`. Both lines carry
  `maxLines: 1` + `TextOverflow.ellipsis` as a safety net. Tests must assert
  the pieces (`'2 holidays'`, `'Aug 15 – Nov 1'`), never the old joined
  string.
- **Which test protects which half.** The two range-line tests in
  `test/widgets/agenda_summary_card_layout_test.dart` pass *even with the
  `IntrinsicHeight` put back*, because both subtitle lines are `maxLines: 1`
  and so can no longer wrap — Part B alone hides the symptom for summary
  cards. Only a **wrapping description** (`MarkdownInlineText`, `maxLines: 2`)
  still grows the tile and re-triggers the clip, which is what
  `'a wrapping description grows the card instead of clipping'` covers. It was
  verified by reintroducing the bug and watching exactly that test go red. If
  the stripe/`Stack` structure is ever refactored, that is the test to trust.

## Addendum (2026-08-25): keyboard-coupled grid motion

The collapse above worked but read as robotic, for two structural reasons:
`table_calendar`'s inner `AnimatedSize` ran it on `Curves.linear` (the package
default the page never overrode), and the `> 0` inset threshold meant the grid
could not begin expanding until the keyboard had **finished** leaving — about
250 ms of keyboard followed by 200 ms of grid, one after the other. The fix is
not a curve override: the page now owns the animation and drives it from the
keyboard's own per-frame inset.

- **`KeyboardInsetTracker`** (`lib/utils/keyboard_inset_tracker.dart`) is a
  pure state machine fed one inset per frame. It emits a `collapsed` flag and
  a `progress` fraction, and owns direction, peak tracking, peak learning and
  jump detection. It has its own unit suite; nothing about it needs a widget.
- **The collapse flag is asymmetric, and that is the whole point.** It flips
  true on the first *rising* frame and false on the first *falling* one, so
  the grid starts giving space back while the keyboard is still on screen.
  Waiting for zero is what serialized the two animations.
- **`KeyboardCoupledSize`** (`lib/widgets/keyboard_coupled_size.dart`) is a
  `RenderShiftedBox` modelled on Flutter's `RenderAnimatedSize`. It animates a
  **gap** added to the child's natural height rather than tweening between two
  sizes.
- **The child is never given a bounded height.** This is the constraint that
  shapes the whole design: `table_calendar` divides a bounded height across
  its rows (`calendar_core.dart`'s `constrainedRowHeight`), so wrapping it in
  a `SizedBox` whose height shrinks squashes all six weeks into an accordion
  instead of showing fewer of them. The box sizes and clips itself; the child
  lays out at whatever height it wants.
- **Continuity is measured, not computed.** When the child's height changes
  between layouts the gap is seeded to `oldChildHeight + oldGap -
  newChildHeight`, so the painted height is unchanged across the frame the
  format flipped, and then relaxes to zero. Because it reads the child rather
  than reimplementing the package's row-count formula, the same mechanism
  covers month↔week, the filter sheet's format toggle, the vertical-swipe
  gesture, and 4/5/6-row month swipes — which previously tweened on the
  package's 200 ms linear curve and now use the house one.
- **Coupled progress is `inset / peak`.** The hide path divides by the peak
  this cycle actually observed. The show path has no peak of its own yet, so
  it borrows the one **learned from the previous completed cycle this app
  run** (not persisted — a settings key for this would be over-engineering).
- **Three fallbacks to a timed 250 ms `easeOutCubic` tween**, because coupling
  is only honest when there is motion to couple to: the first keyboard of an
  app run (no learned peak), an inset that arrives or vanishes in a single
  frame (Android < 30 does not animate it), and a coupled transition that has
  been idle for 150 ms — an IME panel swap, a resume with the stuck inset
  `main.dart` unfocuses against, or a learned peak that overshoots the real
  one and would otherwise strand the grid part-collapsed.
- **`formatAnimationDuration` is 1 ms, never `Duration.zero`.** Zero looks
  like the obvious way to silence the package's animator, but a zero-duration
  `AnimationController` publishes its end value *synchronously* from inside
  `RenderAnimatedSize.performLayout`, which then re-dirties itself mid-layout
  and throws. 1 ms completes on the next frame with no such edge. The cost is
  that the child's resize lands one frame after the format flip, which the
  gap absorbs.
- **Reduce motion snaps.** `MediaQuery.disableAnimationsOf` zeroes the gap on
  any child resize. Note the page's outer `AnimatedSize` is Flutter's own and
  does **not** honour that setting, so the reduce-motion test asserts on
  `KeyboardCoupledSize` rather than on the outer box.
- **Tests.** `test/utils/keyboard_inset_tracker_test.dart` covers the state
  machine; the widget suite gained a `rampKeyboard` helper (the old helpers
  step the inset 0→320 in one frame, which is now precisely the API < 30
  fallback and stays tested as such) plus coupled show/hide, both fallbacks
  and reduce motion. The headline hide test asserts the grid grows while the
  inset is still non-zero and lands **exactly** on the month height by the end
  of a 160 ms ramp — inside the 250 ms fallback, so arriving exactly is what
  proves the motion was inset-driven. Both coupled tests were watched go red
  against the restored `> 0` threshold before being kept.

## Addendum (2026-08-25): sheets and the system navigation bar

`showModalBottomSheet(useSafeArea: true)` reads like it protects both edges. It
does not — the route wraps the sheet in `SafeArea(bottom: false)`, so the top
is guarded and the bottom deliberately is not. A sheet is anchored to the
bottom edge of the screen, so its content runs underneath the gesture pill or
the three-button bar, and the last row of a scrollable is what vanishes.

Five sheets already worked around this individually. An audit found **six more
that did not**: `EventDetailSheet` (reported: the description and occurrence
chips), `AgendaDayListSheet`, `CalendarDatePickerSheet`, `FastingScheduleSheet`,
`FastingStyleSheet` and `RemovedHolidaysSheet` — each carrying a `const`
bottom padding of 16–24 px, which is less than a nav bar and, being `const`,
structurally incapable of responding to one.

- **The rule, now uniform:** pad by
  `max(viewInsets.bottom, viewPadding.bottom)` — the keyboard inset or the
  system inset, whichever is larger. `viewPadding` rather than `padding`
  because the latter is already net of the keyboard, and the two cases are
  mutually exclusive in practice.
- **Where it goes:** onto the **scrollable's** bottom padding, so content still
  scrolls the full height of the sheet and simply gains room to clear the bar.
  Wrap the **whole sheet** in a `Padding` only when a fixed footer sits below
  the scroll view, where the footer itself is what must clear the bar —
  `CalendarFilterSheet` (Cancel/Apply) and `CalendarDatePickerSheet` (the
  multi-select count and Clear button).
- **`MonthYearPickerSheet` is the exception and is already correct**: a real
  `SafeArea` inside the sheet plus a route-level `viewInsets` padding for typed
  mode. Equivalent result, so it was left alone.
- **Test:** `test/widgets/sheet_bottom_clearance_test.dart` asserts the resolved
  padding responds to a faked 48 px nav bar, and that it stays at the designed
  value with no nav bar (the clearance is additive, not a floor). Verified by
  restoring the `const` padding and watching it go red.

Not covered here, and still unpadded: `MoneyDetailSheet`, `MoveHistorySheet`,
`NoteMatchListSheet` and `BarSwitcherSheet` — outside the calendar, so outside
this pass.

## Addendum (2026-08-24): the event search grammar

Supersedes the scope described under "Upcoming agenda (search across
events)" above: search was a **single folded needle** matched by substring
against event title and descriptions only. Category, dates and multi-word
queries did not work. The folding behaviour described there is unchanged —
it is still the note search's `normalizeForSearch`.

- **The grammar is its own pure module**,
  [lib/utils/event_search_query.dart](../lib/utils/event_search_query.dart).
  `EventSearchQuery.parse(raw, {localeName})` splits on whitespace, folds each
  token **once**, dedupes into `terms` (a repeated word is one constraint)
  capped at `maxTerms = 30` and addressed by an `int` bitmask, then groups them
  into `clauses` that each carry an optional `EventSearchDate`.
  `parse('')` returns the `const empty`: no allocation, `satisfied` trivially
  true, so an empty query costs exactly what it did before.
- **Match semantics.** An occurrence of event `E` on day `D` matches iff
  **every** clause is satisfied. A clause is satisfied when *either* all its
  text terms appear as substrings of `E.title`, `E`'s description resolved for
  `D`, or `E`'s localized category label — a term may be answered by a
  different field than its clause-mate — *or* the clause carries a date that
  matches `D`. So `aug 26` returns everything on Aug 26 **plus** anything whose
  text contains both "aug" and "26"; `gym aug 26` requires both clauses.
- **Dates never go through `DateTime.tryParse`** — its rollover is the same
  hazard [fasting_schedule.dart](../lib/models/fasting_schedule.dart) warns
  about. Month names come from `DateFormat.MMMM(locale).dateSymbols` (MONTHS,
  STANDALONE, SHORT and STANDALONESHORT), folded, punctuation-stripped, matched
  by unique ≥3-character prefix and cached per locale; day+month parses in both
  orders (`aug 26`, `26 aug`, German `26. august`); ISO `2026-08-26` is
  validated by a UTC round-trip. Bare numbers (`26`), bare years (`2026`),
  two-letter fragments and impossible dates (`2026-02-30`, `feb 30`, `aug 44`)
  all degrade to plain text rather than silently narrowing the window.
- **`EventAgenda` stays context-free.** It never takes `AppLocalizations`;
  the view resolves a `Map<String, String>` of category id → localized label
  and passes it in. A `Set` of *matched* ids — the obvious first design —
  cannot express **which** term a category answered, which is exactly what AND
  semantics needs, so the map is the right shape. Labels are folded once per
  scan, never per event or per occurrence.
- **The hot loop did not get slower.** Per-event state is one
  `_EventQueryMatch`: `base` (title | category), `template` folded **only** for
  the bits `base` left open — so a title hit still costs no description fold,
  the 4.1 invariant — plus `varies` and `always`. `matchesQuery` is one map
  lookup and an `always` short-circuit per (event, day), and a live
  per-occurrence override still **replaces** the template contribution,
  empty included. The 4.1 budget test
  (`test/utils/event_agenda_description_fold_test.dart`) passes with its
  **original** numbers; only its `scan()` helper changed, to wrap the raw
  string in `EventSearchQuery.parse`.
- **Parsed once per rescan.** `_syncQuery()` is a no-op while text and locale
  stand still, so all three recompute paths can call it. `_recompute()` moved
  from `initState` into `didChangeDependencies` behind
  `_refreshSearchCatalog()` (locale + `CalendarCategories.revision`), so mount
  still runs exactly one scan, a keyboard or theme dependency change rescans
  nothing, and a category renamed behind the panel's back is now picked up.
- **All three layers agree.** Holiday and fasting filtering run the *same*
  clause test against their own localized labels instead of the private
  `contains` calls they each used to carry.
- Date narrowing is a per-day post-check, like `collapseRecurring` — it costs
  **zero** extra `occursOn` calls, and there is a guard asserting that.
- `CalendarEvent.titleFold` was deliberately **not** re-purposed as a
  diacritic-folded field: it is lowercase-only *and* load-bearing as
  `compareWithinDay`'s sort key, so a second derived field would allocate for
  every event ever constructed to save one fold per event per already-debounced
  scan.

## Addendum (2026-08-25): agenda search — coverage, reach, language, typos

The grammar above was sound; what it was *pointed at* was not. Reported as
"searching `fast` works but `lent` and `orthodox` find nothing", the
investigation found four independent causes, only one of which is about string
matching:

1. **Coverage.** The scan folded `title | category label | description` and
   nothing else, while rows *display* recurrence patterns, times / "All day",
   priority words, regime names, "Public holiday", and summary cards titled
   "Holidays" / "Orthodox". The one field beyond title/description that *was*
   searchable — the category label — is never rendered on an event row, the
   exact inverse of what a user expects.
2. **Reach.** Search filtered the days already in the window and never looked
   past it. English `fastingGreatLent` **is** "Great Lent", so `lent` was never
   a string problem: Great Lent is in February and the default window is 30
   days. Search was a filter, not a finder.
3. **Language.** The same period is "Fastenzeit" / "Postul Paștelui". Typing
   `lent` under `ro` could never work against visible text alone.
4. **Typos.** `orthodx` matched nothing, with no recovery affordance.

Plus two outright defects: `_fastingMatches` folded
`titleOverride ?? periodName`, mirroring the display's `??` — so **renaming a
period made it unsearchable** — and `traditionNameOf` was folded nowhere
despite being the summary card's own title.

The governing principle now: **if a row displays a piece of text, typing that
text finds the row.**

- **The searchable-text seam.** `occurrencesInRange` takes an optional
  `String Function(CalendarEvent)? labelTextOf`, invoked **at most once per
  candidate event** and only when title+category have not already settled the
  query. Fold order is `base` → **labels** → `template`, so a recurrence-label
  hit costs no description fold. `EventAgenda.debugLabelFolds` mirrors
  `debugDescriptionFolds` for pinning that budget. `EventAgenda` stays
  `AppLocalizations`-free: the closure is built by the view, exactly as
  `categoryLabels` already was.
- **`AgendaSearchText.forEvent`** (`lib/services/`) composes precisely what
  `EventSummaryProvider._subtitleFor` renders — recurrence pattern (with the
  "· also before" suffix), time or "All day", priority word above the default.
- **`countLabel` is deliberately excluded.** "Week 3" / "26 years" is a
  function of `(event, day)`, so folding it would break the `always`
  short-circuit that both the description-fold and `occursOn` budgets depend
  on. This is the one place the principle is knowingly not met.
- **Auto-widen.** A non-empty query with no pinned custom range scans
  `EventAgenda.maxRangeDays` (366) instead of `filters.rangeDays`. This is what
  actually fixes `lent`. A pinned custom range still wins — that is an explicit
  instruction, and so is a calendar-year window — widening that one would push
  it *forward* off the year the user asked for, losing the months the search
  most needs. The header renders `_resolved`, so it reports the widened window
  honestly with no extra work, and the debounce budget test moves from
  `0`-then-`30` to `0`-then-`366`.
- **Annotation parity.** `_fastingMatches` folds the override **and** the
  period name (OR, never `??`), the regime, the tradition name, and the style
  description. `_recomputeHolidays` folds `dayBarPublicHoliday` and the
  `upcomingShowHolidays` card title once per scan, not per day.
- **Hidden localized keywords**, following the settings search's proven
  `swipeKeywords` pattern: `FastingCalendar.traditionKeywordsOf` and
  `searchKeywordsOf` (nullable — minor periods carry none) return
  comma-separated synonyms that are matched but never rendered, each locale
  carrying the *other* languages' terms. That is what makes `lent` find
  "Postul Paștelui".
- **"Did you mean" on zero results.** `FuzzyRank` (`lib/utils/fuzzy_rank.dart`)
  is the vocabulary bar's 4-tier scorer — prefix › word-start › substring ›
  ordered subsequence — extracted unchanged and now shared, with
  `VocabularyMatcher` delegating to it (its existing tests are the proof of
  behaviour preservation). On an empty result only, it ranks a catalogue of
  loaded titles, category labels, enabled traditions and their periods, and the
  window's holidays, offering the top three as chips that replace the query.
  Kept strictly separate from the filtering grammar, which stays exact
  substring: fuzziness suggests, it never decides what matches.

## Addendum (schema v34): day rail markers

The cell wash picks **exactly one** event per day, deliberately — averaging a
day's colours yields a hue that belongs to no event on it. That is fine for a
day with one presence-tracked commitment and useless for a day with three,
which is precisely the shape recurring commitments (gym, physio, language
class) take. The **day rail** is a second channel that is multi-source by
construction: a vertical rail on the left edge of the cell, one mark per
commitment, each mark carrying whether it was kept. Design record:
[day-rail-markers-roadmap.md](day-rail-markers-roadmap.md).

### Schema

`calendar_events.show_in_day_rail INTEGER` — **nullable, no default**, the
schema's first nullable bool. Migration `_migrateV33ToV34` is the usual
`PRAGMA table_info` guard + `ALTER TABLE`, with **no backfill**: NULL is a
meaningful value, not a missing one. `ImportExportService.archiveVersion`
stays **1** and the backup version stays **7** — the column is additive, and an
older archive imports as NULL, which is the pre-feature behaviour exactly.
`calendar_event_templates` deliberately did **not** get the column: a
template-created event defaults to NULL = auto, which is already right.

### Membership: one predicate, three states

`eventInDayRail` (`lib/services/day_rail_resolver.dart`) is **the** definition,
read by both the rail provider and the bar provider's exclusion:

```dart
// as built at v34
event.rule is! OneTimeRecurrence && (event.showInDayRail ?? event.tracksPresence)
// since analytics S1 (2026-11-04): a tracked one-off joins the rail; an
// untracked one-off ignores a stored true; false still forces any event out
if (forced == false) return false;
if (event.rule is OneTimeRecurrence) return EventPresence.appliesTo(event);
return forced ?? EventPresence.appliesTo(event);
```

- `NULL` (default, and every pre-v34 row) — **auto**: presence-tracked
  events are in, nothing else (recurring only until analytics S1 let a
  one-off track presence). No event changed behaviour.
- `true` — force in. The recurrence guard is part of the predicate, so a
  one-time event can never enter the rail whatever the column says.
- `false` — force out.

The editor's control is a three-way `SegmentedButton` (Auto / Always / Never)
inside the same `_ruleHasManyOccurrences` gate as the presence switch — the
predicate excludes one-time rules, so offering the choice there would be
offering a no-op. Auto persists as **NULL**, via `copyWith`'s
`clearShowInDayRail` flag; a plain `copyWith` cannot express "set this nullable
field back to null", and writing `false` instead would freeze today's auto
answer into an explicit one.

### The third provider chain

`DayRailProvider` / `DayRailResolver` mirror `DayBarProvider` /
`DayBarsResolver` and `CellTintProvider` / `CellTintResolver`, purity contract
included: `marksFor` runs for every visible cell on every rebuild, so static
facade probes only. One provider ships, `EventDayRailProvider`.

- **Model.** `DayRailMark` = `DayBar` plus `bool missed`, same field names, so
  the two provider suites share fixture builders. It shares the `event:<uuid>`
  keyspace on purpose — the mark that survives the cap is then the same event
  that wins the wash.
- **Ordering.** Events arrive pre-sorted by `EventAgenda.compareWithinDay`;
  the provider never re-sorts, and `resolve` is `DayBarsResolver.resolve`'s
  body with the type changed — `putIfAbsent` dedup, stable priority sort with
  the insertion-index tie-break.
- **The resolver does not cap.** `CalendarDayRail` caps, exactly as
  `CalendarDayBars` does, and additionally clamps the visible count against its
  measured height at paint time so a short row can never overflow.
- **Missed.** `CalendarMissedDisplay` is reused with no rail-specific setting.
  `hidden` is filtered at the **top** of the per-event loop, before any add, so
  a hidden miss never consumes a rail slot. `faded` dims by
  `CalendarColors.missedEventAlpha` and, in `dot` style, additionally draws the
  mark hollow. Missed state also rides the mark's `semanticLabel`
  (`calendarRailMarkMissedLabel`, "{title}, missed") — colour is never the only
  carrier.

### A rail event leaves the bottom strip — but only while the rail renders

`EventDayBarProvider` gains `final bool railActive` (default `false`) and skips
events for which `eventInDayRail` is true. Each channel then means one thing —
rail = recurring commitments and whether you kept them, bars = everything else
today — and it frees the `maxDayBars` slots tracked events used to burn, which
is the second face of the same complaint. `railActive` is threaded from
`DayBarsResolver.defaults` and comes from
`appearance.dayRailStyle != DayRailStyle.none`, so **turning the rail off never
silently drops events from the grid**.

### Geometry, and where it lives in the cell

**Reworked 2026-09-01 — the unified edge lane.** The rail shipped with two
parallel lanes in the cell's left gutter and went unused because that read as
clutter; `line` now lives *in* the tint edge stripe's lane and the stripe
becomes the lane's bottom band. The design record is the addendum at the end of
[day-rail-markers-roadmap.md](day-rail-markers-roadmap.md); this is the running
behaviour.

**`line` — the edge lane.** `CalendarDayCell.edgeLaneLeft` (1.5) /
`edgeLaneWidth` (3) / `edgeLaneInset` (5.5). Those are the tint stripe's own
numbers (`left: 0, top: 4, bottom: 4, width: 3` inside the tinted container's
1.5px margin) restated in **cell** coordinates, because the rail is positioned
by the outer `Stack`, which has no margin. The two must agree to the pixel or
the lane splits in half the moment a fasting day also carries marks.

**`dot` — the inset lane, unchanged.** `CalendarDayCell.railLeft` (5),
`top: 4`, width 5. A 5px circle (1px of it spent on the hollow missed outline)
cannot be drawn 3px wide, so that style cannot share the stripe's lane and the
cell goes on drawing the stripe itself.

Three consequences of the move, all `line`-only:

- **The chip stops shrinking.** The edge lane ends at 4.5 and a 34px chip's
  leftmost point is 8.71 at 360dp (5.86 at 320dp), so `chipDiameterFor` is
  `railStyle == dot ? railChipSize : chipSize`. The rail's default style no
  longer costs the day number 4px on every cell.
- **The lane gets the whole row.** The bottom marker strip insets 6px, so it
  never reaches the edge lane — `line` takes `rowHeight - edgeLaneInset * 2`
  (~51px) where the inset lane still owes the strip its clearance
  (`rowHeight - 8 - stripHeight`, ~38px). `CalendarDayCell.railLaneHeight` is
  the one definition of both, shared by the grid and the settings preview.
- **The fasting stripe becomes `CalendarDayRail.baseColor`**, taking an **equal
  half** of the lane (`baseShare` = 0.5, via `baseBandFor`) while the marks
  subdivide the other half. Equal because the two are one question each — "is
  this a fasting day" and "what is on it" — and neither is a sub-answer of the
  other; hierarchy is carried by **weight** instead, the band at
  `CalendarColors.cellEdgeAlpha` (0.55) against marks at full alpha. It is
  **not a slot**: capacity is computed against the marks' half, so a fasting day
  never shows one fewer commitment than the same day without a fast. With no
  marks at all it takes the whole lane and is pixel-identical to the stripe it
  replaces. Exactly one of the cell and the rail draws that colour — the cell's
  `Positioned` stripe survives only while `railStyle != line` — and it reaches
  the rail **unfaded**, so the lane's outside-month fade applies once.
- **`DayRailBasePosition { bottom, top }` picks which end it takes**
  (`CalendarAppearance.dayRailBasePosition`, key
  `calendar_day_rail_base_position`, default `bottom` — commitments lead,
  reading downward from the day number). The setting **moves the split, never
  resizes it**, and the marks keep their priority order within their own half at
  either end; reversing them with the band would make the rail's first mark
  denote a different event depending on a purely visual choice. With no band the
  marks take the whole lane, so the setting can never cost a day that has no
  fast. Its settings row is revealed on all three preconditions —
  `dayRailStyle == line`, `eventTint`, `tintConflict == both` — because that is
  exactly when a band exists to place.

The rail still cannot join the tint `Stack` (that one is built only when the day
is tinted, and the lane needs cell coordinates). `CalendarDayCell.build` wraps
whatever the cell turned out to be in an **outer** `Stack`, now when
`railStyle != none && (railMarks.isNotEmpty || laneBase != null)` — the second
clause matters: without it, switching the rail on would delete the fasting cue
from every day that carries no marks. An untinted day with no marks stays the
single bare `Align` it has always been.

`_rowHeight` is unchanged — the rail is vertical. Capacity depends on the lane
height, which the caller passes (no `LayoutBuilder`), and `CalendarDayRail`
clamps the visible count against it: at the 44px usable height of a 52px
minimum row, `dot` fits five.

### Styles, cap, overflow

`DayRailStyle { none, line, dot }`, default **`none`** — opt-in like
`eventTint`, `highlightWeekends` and `showWeekNumbers`; no first-run nudge, no
conditional default. `line` is **one unbroken bar**: colour bands butted against
each other with no gap, dividing the lane height, and only the lane's two outer
ends rounded (1.5px radius, carried on the first and last band rather than by a
`ClipRRect`, which would cost a clip layer on a 42-cell path). A low-contrast
band outlines **the whole lane** through one `Container(foregroundDecoration:)`,
because a per-band border would draw a horizontal hairline at every boundary —
the separated look the single bar exists to avoid. `dot` is stacked 5px circles
with 3px gaps, centred, unchanged.

`calendar_max_day_rail_marks` is its **own** setting (1–5, default 3), not a
share of `maxDayBars` (1–6): different geometry, different capacity, different
content. It is clamped in the setter *and* the decoder. Overflow renders
`n - 1` marks plus a neutral `onSurfaceVariant` last mark — for `line`, a full
band at `cellEdgeAlpha`: it lost the half-height cue when the bands closed up,
and stepping it back to the base band's weight gives the lane exactly two levels
of emphasis (marks at full alpha, everything that is context behind them at
0.55). For `dot`, a smaller hollow dot. The exact `+N` goes into
the **semantics label only**; there is no room beside a 3px rail to draw a
number, which makes that label the only place the count exists at all.

### Accessibility

**Relocated 2026-09-02 — the label rides the marker strip.** The rail shipped
emitting its own merged `Semantics(container: true)` over
`ExcludeSemantics(child: strip)`, mirroring `CalendarDayBars`, and that node
was silent in the real grid: `table_calendar` 3.2.1 wraps every custom-built
cell in `Semantics(excludeSemantics: true)` (`cell_content.dart`, both the
`prioritizedBuilder` and the `defaultBuilder` paths), so a node built inside
the cell is merged away and dropped. The rail-only semantics test was green
the whole time because it pumped the bare widget, never the package.

Now `CalendarDayRail` emits **no semantics** at all. The pure static
`CalendarDayRail.semanticsLabelFor` composes the label from the same `_split`
arithmetic the painter draws from — one definition, so the label can never
claim a mark the lane did not paint now that the two live in different
subtrees — and `CalendarDayBars.railLabel` carries it **rail-first** on the
marker strip's merged node. That strip is built in `markerBuilder`, a
**sibling** of `CellContent` in the cell's `Stack` and outside the exclusion,
which makes it a day's **only** marker node. Still one merged node, never one
per mark, and the `+N` still exists only in the label. A rail-only day —
common, because with the rail on `EventDayBarProvider` drops every event the
rail claimed — keeps the node alive with a real-rect strip-height `SizedBox`
that paints nothing: a zero-size render object is dropped from the semantics
tree, so the label would otherwise be built and thrown away all over again. A
base-only lane still contributes no node (`semanticsLabelFor` returns
`null`); it is the tint stripe wearing a different widget. Guards:
`test/widgets/calendar_day_rail_grid_semantics_test.dart` pumps the **real
package**, so a future `table_calendar` that stops excluding — or starts
excluding the markers too — fails there instead of in a screen reader, and
`calendar_day_rail_semantics_test.dart` keeps pinning label content.

### Perf

A third per-day output memo, `_railOutputCache`, beside `_barsOutputCache` and
`_tintOutputCache`, cleared by the same `_outputGeneration` record — which
gains a `railResolver` identity field. The rail renders inside the cell, but
since the 2026-09-02 label relocation `markerBuilder` resolves first — it
runs while table_calendar assembles the cell's `Stack`, before `CellContent`
builds, and fills the rail and tint memos with `??=` to compose the marker
node's label — so `_buildDayCell`'s lookups beside the tint one are cache
hits. With the rail off neither side calls the resolver at all. Also since
2026-09-02, all three output memos are pruned to ±3 months around the focused
month on genuine month change (`_evictColdResolverOutputs`, in the same
`BlocListener` as the neighbour prewarm, mirroring
`CalendarBloc._evictColdDayCacheEntries`); before that they were only cleared
wholesale on generation mismatch, so they grew without bound across month
paging. See
[calendar-perf-followups-2026-09.md](calendar-perf-followups-2026-09.md).

Rail **style** and **max** are paint-side widget parameters, deliberately not
resolver inputs, so changing either repaints without dropping the mark caches.
`_resolverFor`'s memo key gained `railActive`, because the bar exclusion above
changes how that resolver is constructed.

### Shared contrast helper

`MarkerContrast` (`lib/utils/marker_contrast.dart`) now owns the 1.6:1 ratio,
the bounded luminance memo and `outlineFor`, extracted from `CalendarDayBars`
and consumed by both marker surfaces. It was retuned once already (2026-08-23,
ratio not delta); a second copy would silently keep the version that was wrong.

### Settings surface

Calendar settings → Appearance, with the marker options rather than the tint
options: a `SegmentedButton` for the style; revealed when the style is not
`none`, the capacity slider; and revealed on all three of `line` + `eventTint` +
`tintConflict == both`, the `DayRailBasePosition` `SegmentedButton`.
`_AppearancePreview` composes its sample cells by hand, so it was extended
manually — the "overflowing" sample carries one mark over the cap and a missed
one, because faded-and-hollow is the part that cannot be pictured from the
setting's copy, and the two tinted samples carry rail marks, so under those same
three conditions the preview is already showing the split the position row
moves.

### Known gap (pre-existing, not introduced here)

`BackupService._exportSettings` is a hardcoded allowlist with **zero**
`calendar_*` entries, so no calendar appearance setting round-trips through a
JSON backup today — the rail's two keys included. Matching the existing
behaviour is correct for this feature; closing the gap is its own change.

## Addendum (2026-08-31): editing event descriptions

The editor sheet's description was a `ModernEditorWrapper` bounded to
120–260 px **inside** the form's own `SingleChildScrollView` — two nested
scrollers fighting one drag, which is what made writing there feel bad. Not
a markdown-capability gap: the description already rendered through the same
`MarkdownEditorSpanBuilder` the note editor uses, at full syntax parity. The
fix is a dedicated full-height sheet that gives the editor the only
scrollable on screen, reached from two places that previously had none or
only the full form.

### `EventDescriptionSheet` — pure text-in/text-out

[`lib/widgets/event_description_sheet.dart`](../lib/widgets/event_description_sheet.dart),
`FractionallySizedBox(heightFactor: 0.92)`:

```dart
static Future<String?> show(
  BuildContext context, {
  required String initialText,
  required String heading,
  required int limit,
  required int grandfatheredLength,
  String? scopeCaption,
  MarkdownColorPalette colorPalette = MarkdownColorPalette.presets,
})
```

Returns the edited text, `null` when cancelled. It never touches a service,
never persists, and knows nothing about scope, occurrences or events — the
caller resolves which text it is and dispatches the result. Header:
`[✕] <event title over "Description"> [Done]` — stacked, not a
`title · Description` breadcrumb, because a phone leaves ~180 dp between the
close icon and Done and a one-line breadcrumb ellipsises away the half that
names the sheet; stacked, the event title truncates and the label never does,
and the pair still fits inside the row's existing button height. Below it a
**height-reserved status band** carries the optional scope caption on the left
and the live `eventDescriptionCount` on the right (red + w600 over budget);
over budget `eventDescriptionTooLong` takes the caption's slot rather than
adding a row. The band reserves two `bodySmall` lines, scaled with the user's
text size, so that swap never resizes the editor — a status line that reflows
the text under the caret at exactly the moment the user is fighting the limit
is the worst time to move it. The editor fills the rest of the height with
**no border** (see below); the markdown bar docks at the bottom.

- **The bar is permanently docked, not focus-gated** — the editor sheet
  gates its inline bar on focus so the form never shifts, but here the
  description is the entire content, so a stable bar beats a vanishing one.
  It is the same reduced bar as the editor sheet's: `splitEnabled: false`, no
  settings/reorder, undo+redo+paste, counter-bound shortcuts filtered
  (`s.effectiveCounters.isEmpty`), shortcuts through
  `MarkdownShortcutInserter` + `ShortcutApplier` inside `runRevocableOp` with
  a post-frame `makeCursorVisible()`.
- **Because the bar is a fixed footer, the clearance pads the bar** —
  `max(viewInsets.bottom, viewPadding.bottom)` on the footer, **never on the
  whole body** (corrected 2026-09-03). Wrapping the body was the original
  shape and it is the blank-sheet bug: the sheet's box is a fixed 0.92 of the
  screen and never shrinks for the keyboard, so `Padding(bottom: clearance)`
  around the `Column` makes the content `0.92 · H − clearance`, which a tall
  IME, split screen, or a stale Android inset frame drives to zero. The
  `Column` then paints nothing and hit-tests nothing — a blank ~92% sheet that
  ignores taps, indistinguishable from the release `RenderErrorBox`. Padded on
  the footer, the editor's `Expanded` absorbs the loss and the header stays on
  screen and tappable. The same correction applies to every fixed-footer sheet
  in the subsystem (`EventEditorSheet`'s markdown bar,
  `CalendarDatePickerSheet`'s multi-select row); the form sheets
  (`CategoryEditorSheet`, `EventTemplateEditorSheet`) simply moved the
  clearance onto their scroll view's bottom padding, the shape the picker
  sheets already used. `test/widgets/sheet_bottom_clearance_test.dart` carries
  a case that drives the inset past the sheet's own height.
- **The editor carries no border, deliberately.** A bounded 120–260 px field
  inside a form earns an outline; a full-height writing surface does not — it
  reads as a form field, nests a box inside the sheet's own box, and spends
  horizontal room on a sheet whose entire purpose is room. The note editor,
  this app's other full-height editor, has no border either. The editor's own
  `AppSpacing.lg` text padding does the insetting; the 4 dp outer pad exists
  only to line that 16 dp up with the sheet's 20 dp gutter.
- **Traps carried over from the editor sheet's inline field, all
  load-bearing**:
  `ListAwarePasteController(delegate: CodeLineEditingController(spanBuilder:))`;
  the seed written with `loadText`, never `set text` (2026-09-05 — the
  fork's non-undoable load, which replaced `text = …; clearHistory();`); a
  `ValueNotifier<int>` relay
  (`_revision`) with post-frame deferral instead of any `ListenableBuilder`
  on the controller directly — the bar's undo/redo enablement rides that
  relay too, not just the counter and Done; a late-resolving setting applied
  with `forceRepaint()`, never a remount.
- **Money is disabled by omission, and that is worth stating as a rule of
  its own**: there is no money parameter on `ModernEditorWrapper` or on the
  span builder constructor here. The builder defaults to
  `MoneyDisplayConfig.disabled` and stays there only as long as nobody calls
  `configureMoney` on it. Copying the note editor's money wiring into a
  description surface is exactly how that invariant gets broken.
- **The palette arrives already resolved** — the page holds a current copy —
  and is applied with `configureColors` in `initState`; unlike the editor
  sheet there is no late colour swap to repaint for, only
  `liveMarkdownRendering` resolves async.
- **It focuses the editor itself in a post-frame callback.**
  `ModernEditorWrapper` hardcodes `CodeEditor(autofocus: false)` with no
  parameter to change it, and a `CodeEditor` is not an `EditableText`, so
  nothing focuses it automatically.
- **Deliberately no placeholder text.** `eventDescriptionHint` was never
  wired to anything — it is an unused ARB key — and there is no hint
  mechanism on a `CodeEditor`; rendering one needs a hand-aligned overlay,
  and a misaligned placeholder is worse than none.

### Entry point A — the detail sheet's quick edit

[`lib/widgets/event_detail_sheet.dart`](../lib/widgets/event_detail_sheet.dart):

- `EventDetailAction` gains `editDescription` (now `edit`, `editDescription`,
  `openNote`, `skipOccurrence`). It carries **no payload** on purpose: the
  page re-resolves which text is being edited using exactly the rule a
  checkbox tick uses, so a quick edit and a tick can never write to
  different places.
- The affordance is a pencil `IconButton` on the **description card's own
  header row**, not the sheet header (which stays
  `close | centred title | Edit`) — a fourth control up there would say
  nothing about which field it opens. It keeps a full 48 dp tap target with a
  20 dp glyph rather than going `visualDensity: compact`: this app is used
  one-handed mid-session, so the *icon* carries the light weight, not the
  target. The gaps around that label row are trimmed (16→8 above, 4→0 below)
  to give back what the button's own padding already contributes — otherwise
  "Description" sits in a visibly looser band than "Next occurrences", which
  is the same kind of label.
- The empty state changed: the old inert `eventDetailsNoDescription` text
  ("No notes for this event") is replaced by a **tappable row** reading
  `eventDescriptionAdd` ("Add description") that fires the same action, filled
  with the same tonal wash the populated description card uses so it reads as
  that card waiting to be filled rather than as a disabled input — which is
  what a bare outline on a full-width row looks like. (A dashed border would
  say it better still; Flutter has none and the app has no painter for one.)
  `eventDetailsNoDescription` is now an unused ARB key, left in place.
- A new caption, `eventDescriptionTickAllOccurrences`, renders under the
  description when the task boxes are inert (repeating event, per-occurrence
  descriptions off, §6.6) **and** the description actually contains a task
  box — with editing gone from this sheet the dead boxes were otherwise the
  only unresponsive thing on it; it doubles as discovery for the v28 switch.
  The task-box test goes through
  `MarkdownListSyntax.parse(line)?.kind == MarkdownListKind.task` — the
  shared grammar, never a second regex — and only runs in the inert case.
- A new parameter, `pendingOccurrenceDescription` (`String?`), mirrors the
  editor sheet's: the page reopens this sheet in the same turn it dispatches
  an occurrence write, so reading the facade would still show pre-edit text.
  It beats `OccurrenceDescriptions.descriptionFor` when set, and the caller
  drops it once `OccurrenceDescriptions.appliesTo` goes false, so a dormant
  row can never render as if it were the template.

### Entry point B — expand from the editor sheet

[`lib/widgets/event_editor_sheet.dart`](../lib/widgets/event_editor_sheet.dart):

- The description header row gains an expand `IconButton`
  (`Icons.open_in_full_rounded`, `eventDescriptionExpand`), shown in preview
  mode too — expanding is itself an edit action and always opens the
  editing surface.
- Seeded from `_descriptionController.text` — **the active scope only**. The
  `_scope` control stays behind in the form and the sheet never sees it,
  which is what keeps the sheet pure and the two-buffer copy-on-write logic
  in exactly one place (§6.6). `grandfatheredLength` is the active scope's
  own (`_initialDayLength` / `_initialTemplateLength`); the caption reuses
  `eventDescriptionScopeThisDayHint` / `eventDescriptionScopeAllDaysHint`.
- On return: `loadText(result)` inside a `setState` — the active scope's
  buffer *is* the controller, so there is nothing to mirror; a non-undoable
  load for the same reason a scope swap uses one (§6.6). Cancel
  changes nothing. **The expanded sheet does not save the event** — it edits
  the in-flight controller and the form still saves; nothing about
  `_resolveOccurrenceOutcome`'s copy-on-write contract changes.

### Navigation — back button and the reopen loop

- `EventEditorResult` gains a third sealed variant, `EventEditorBack`,
  alongside `EventEditorSaved` / `EventEditorDeleted`.
- `EventEditorSheet` gains `final bool showBack` (default `false`), set only
  on the detail-sheet path. **Back replaces close rather than joining it** —
  the header stays one leading icon (§6.3's `close | title | Save` shape is
  structurally unchanged; only the leading icon and its tooltip, `l10n.back`
  vs `l10n.cancel`, differ). Back and close **discard identically** — there
  is no dirty tracking in this sheet — so two adjacent buttons differing
  only in where you land is a distinction too fine for a second icon.
- A `PopScope` (net-new here) maps the Android system back gesture to the
  same `EventEditorBack`, only while `showBack` holds. Drag-dismiss bypasses
  `PopScope` entirely and still pops `null`, which closes the whole
  stack — the deliberate escape hatch out of the loop.
- `calendar_page.dart`'s `_openDetailSheet` is now a **loop**: `edit` and
  `editDescription` re-enter it; `openNote`, `skipOccurrence`, a delete, and
  dismissing the sheet all exit. `_openEditorSheet` now returns
  `Future<EventEditorResult?>` instead of `Future<void>` (it still dispatches
  everything itself; only the loop reads the value) and gained `showBack`;
  of its five callers, only the detail-sheet path passes `showBack: true`.
- Two static rules on the page are worth stating as invariants:
  - **`_pendingAfterSave`** decides what the day's text is for the reopened
    sheet. `null` once `OccurrenceDescriptions.appliesTo(saved)` goes false
    (the row went dormant, the template governs again); the previous
    pending when the editor left the table alone (`occurrenceDay == null`);
    otherwise `result.occurrenceDescription ?? saved.description ?? ''` —
    because a non-null day paired with a **null** description is a reset
    that *deleted* the row, so the day now follows the template, and
    carrying stale text there would show text the user just deleted.
  - **`_occurrenceSurvives`** decides whether `day` still has an occurrence
    after the save. The form can move the date, change the rule, pull in
    `endDate`, or cancel that very day from its own skip picker; reopening
    on any of those would describe an occurrence that is gone. It reads the
    skip set **from the result** (`result.skippedDays?.contains(day)`)
    rather than from `EventSkips`, because the skip dispatch is async and
    the facade may not carry it yet, then falls back to
    `saved.occursOn(day)`. `CalendarBloc.eventsForDay` is the wrong call
    here — it applies the hidden-category filter and would report a
    filtered-out event as gone.

### Quick-edit routing (`_quickEditDescription`)

- Seeded from the **raw** text —
  `pending ?? OccurrenceDescriptions.descriptionFor(...) ?? ''`, or
  `event.description ?? ''` — never the detail sheet's trimmed render, so an
  unedited Done can compare equal.
- **An unchanged Done writes nothing.** On a day with no row of its own it
  would otherwise materialise one identical to the template, forking that
  day forever; on the event it would bump `version` and the HLC for nothing.
- Per-occurrence goes through `SetOccurrenceDescription`; otherwise
  `UpdateCalendarEvent` with `clearDescription: edited.isEmpty` — the same
  two branches a checkbox tick uses.
- **Emptying a per-occurrence quick edit writes `''` — a deliberately
  blanked day — and is not a reset.** The row stays and keeps winning over
  the template; returning to the template is what the editor's "reset this
  day" (which tombstones, §6.6) is for. This is the one place the two
  operations are easy to confuse, so it is worth stating plainly here too.
- No scope picker, deliberately: a per-occurrence event edits *this day*
  here, and its template only in the full editor — which is what the
  caption under the field says out loud.
- The limit comes from `SettingsService.getEventDescriptionLimit()` read at
  tap time; the grandfathered length is the seed's own length, so the text
  is always confirmable at a length it already had (§6.6's grandfather
  rule, one level removed from the form). Cancel is never disabled.

### Localization

Six new keys, present in en/de/ro: `eventDescriptionEdit`,
`eventDescriptionAdd`, `eventDescriptionExpand`, `eventDescriptionDone`,
`eventDescriptionAppliesAllOccurrences`, `eventDescriptionTickAllOccurrences`.
Reused as-is: `eventDescription`, `eventDescriptionCount`,
`eventDescriptionTooLong`, `eventDescriptionScopeThisDayHint`,
`eventDescriptionScopeAllDaysHint`, `back`, `close`.

### Unchanged, and it has to stay that way

The detail sheet stays read-only apart from checkbox toggling — no editor is
mounted in it. Checkbox gating (§6.6) is untouched.
`OccurrenceDescriptions.descriptionFor` stays the one resolution entry
point. A present occurrence row always wins, including when empty, and
"reset this day" tombstones rather than writing `''`. Occurrence writes bump
`occurrenceRevision` and never invalidate the day cache.
`SimpleMarkdownPreview.onCheckboxTap` stays `null` on read-only surfaces.

## Addendum (2026-09-01): folding the calendar settings page

The page had grown to five cards and 22 rows, twelve of them in Appearance
alone, and there is no jumping between them — reaching Events means scrolling
past every appearance control. Two changes, one shared and one local.

### Sections fold, and remember it

[`lib/widgets/settings_section_list.dart`](../lib/widgets/settings_section_list.dart)
grew an optional fold. `SettingsSectionData` takes an `id`; `SettingsSectionList`
takes `collapsedSections` (a `Set<String>` the page owns) and
`onToggleSection`. A section folds only when it has an `id` **and** the list was
given a callback, so `developer_options_page` and `sync_settings_page` render
byte-identically — they pass neither. (`settings_page.dart`, the renamed
controls page, adopted the fold on 2026-09-01 with its own
`SettingsKeys.appSettingsCollapsedSections`.)

Three invariants worth keeping:

- **A fold may never swallow a search hit.** While `query` is non-empty every
  surviving section renders open and drops its chevron. The stored fold is not
  touched, so it returns when the query is cleared. A row that matched but sat
  inside a shut card would make the search field lie.
- **A folded section builds nothing below its header** — not `Opacity`, not
  `Offstage`, not `AnimatedCrossFade` (which builds both children and would
  keep `_AppearancePreview` and every slider alive). The point is to stop
  paying for the rows, not just to hide them.
- **The `id` is persisted, so it is frozen.** Never derive it from the
  localized title or from the list index; renaming or reordering a section
  must not reopen a card the user shut.

Chrome: the header becomes an `InkWell` clipped to the card's top corners,
with `Semantics(button: true, expanded: …)`, a chevron on `AnimatedRotation`
(0 → 0.5 turns, 180 ms) and — **only while shut** — a muted
`settingsSectionCollapsedCount` ("4 options"), because a folded title alone
says nothing about how much is behind it. The body sits in an `AnimatedSize`
(180 ms, `easeOutCubic`, `alignment: topCenter`) so the cards below slide
rather than jump.

Persistence is `SettingsKeys.calendarSettingsCollapsedSections`
(`calendar_settings_collapsed_sections`, CSV of ids) through
`SettingsService.getCalendarSettingsCollapsedSections` /
`set…`. It is deliberately **not** in `_calendarPageKeys` or
`_calendarAppearanceKeys`: it changes nothing the calendar draws, and the
grid's pre-first-frame bulk read should not carry a settings-page view
preference. `_resetToDefaults` cleared it — the page ships open, and leaving a
card shut after a reset hid rows the user just asked to see restored. Ids
today (the settings rework's S5, 2026-11-01): `calendar`, `pages`, `filtering`,
`events`; the page has no reset any more (D7), the alerts and fasting
sections moved to their own pages, and a saved set still holding the old
`categories` / `appearance` / `fasting` / `alerts` ids keeps them harmlessly.

### Rows moved to the section they belong to

- **Section order** is now Calendar → **Categories** → Appearance → Fasting →
  Events. What the calendar *is* comes before how it *looks*; categories used
  to sit behind a dozen appearance rows, a long way down for the one row that
  opens a page of its own.
- **Event templates** moved from Categories to **Events**, first row. A
  template is a saved event, not a category — it only ever lived next to the
  categories row because both navigate. Its `addFromTemplate` keyword moved
  with it, so settings search is unchanged.
- **Missed events (faded / hidden)** moved from Events to **Appearance**,
  between the day-bar cap and the day-rail rows. It is a drawing rule for the
  markers above it and the rail below it — both resolvers read
  `EventPresence.isMissed` — not a property of an event, and it is read
  together with the two rows it now sits between.

Nothing else changed: no setting gained or lost a key, no default moved, and
every row keeps its title, description and keywords, so a saved search still
finds what it found before.

### Tests

[`test/widgets/settings_section_fold_test.dart`](../test/widgets/settings_section_fold_test.dart)
— nine cases over the shared widget: open/shut rendering including the intro,
the count only while shut, toggling reports the id, a fold never swallows a
search hit, no chevron while filtering, the fold returns when the query
clears, and both "cannot fold" paths (no callback, no `id`).

---

## Addendum (2026-09-01): grid filters

**Status: shipped.** The calendar's filter grew from one axis (a
category denylist) to seven, in one value object —
[`CalendarGridFilters`](../lib/models/calendar_grid_filters.dart) — replacing
`CalendarPageLoaded.hiddenCategoryIds`. `ChangeHiddenCategories` is gone;
`ChangeCalendarFilters` carries the whole set.

### The axes

Three **kinds** of axis, and the difference is load-bearing.

**Event-level narrowing** — a property of the event alone, so it is applied
once per filter change (see below):

| Axis | Field | Off value |
| --- | --- | --- |
| Categories | `hiddenCategoryIds` | `{}` (denylist — empty shows all) |
| Priority | `priorities` | `{}` (allowlist — **empty means every priority**) |
| Repeat | `eventType` (`AgendaEventType`, shared with the agenda) | `all` |
| Time of day | `timing` (`CalendarEventTiming`) | `all` |
| Tracked | `trackedOnly` (`EventPresence.appliesTo`) | `false` |
| Linked note | `linkedNotesOnly` (`noteId != null`) | `false` |
| With money | `moneyOnly` (linked note carries ledger entries) | `false` |
| With description | `withDescriptionOnly` | `false` |
| Counted | `countedOnly` (`countOccurrences`) | `false` |
| Ended | `hideEnded` (`endDateUtc` before today) | `false` |

**Occurrence-level narrowing** — needs the day too, so it can only run inside
`eventsForDay`, per day, on a cache miss:

| Axis | Field | Off value |
| --- | --- | --- |
| Missed | `missedOnly` (`EventPresence.isMissed`) | `false` |

**Layers** — not event filters at all. Each **composes the provider list** of
`DayBarsResolver.defaults` / `DaySummaryResolver.defaults` /
`CellTintResolver.defaults`, so turning one off removes the annotation from
the grid and the day panel together, and costs nothing to leave out:

| Layer | Field | Default |
| --- | --- | --- |
| Holidays | `showHolidays` | `true` |
| Fasting | `showFasting` (also takes the day rail's base band, which *is* the runner-up wash) | `true` |
| Money | `showMoney` (bar + day-panel row, **and the header's month total** — that total is the sum of exactly what the cells show) | `true` |

**Provider composition is not the whole story for fasting.** The `strong`
display style paints the **day number**, which reaches `CalendarDayCell`
through `_buildDayCell`'s own `FastingCalendar.cellStyleForUtcDay` lookup
rather than through any provider — so composing the three providers out left
a fourth fasting cue shouting on every fasting day. `_buildDayCell` gates that
lookup on `showFasting` as well (and skips the probe entirely when the layer
is off). Any future annotation that reaches a cell outside the resolver chain
needs the same treatment.

Plus one control that **widens** rather than narrows: `panelShowsAll` exempts
the day and timeline panels from every axis above, so the month can stay
narrowed while tapping a day still lists everything on it. It is deliberately
absent from `activeCount` and gets no summary chip — it can never be the
reason something is missing. `cleared()` (the sheet's Reset) keeps it for the
same reason.

`eventType` reuses the agenda's enum rather than declaring a second one: both
name the same question, and `SpecificDatesRecurrence` must count as recurring
on both surfaces. Its agenda-only `none` value is unreachable from this sheet
but is handled (it hides every event), so adding a fourth segment later needs
no model change.

### Why it costs the grid nothing

**Every axis reads the event alone — never the `(event, day)` pair.** That is
the whole design constraint, and it is what lets `CalendarBloc._visibleEvents`
apply the filter **once per change** instead of once per candidate per day:
the day cache *and* `EventAgenda.partitionForWindow`'s split are both built
over the narrowed list, so an active filter leaves the 42-cell path with fewer
candidates than an inactive one. The category check that used to run per
candidate inside `eventsForDay` is gone from that loop entirely.

`CalendarGridFilters.apply` returns **the same list instance** when nothing is
active, so with no filter on, nothing downstream — the partition's `identical`
guard, `sameGridInputs`, `samePanelInputs` — can tell the method is in the
path.

The memo is invalidated by `_invalidateDayCache()` alongside the others, and
`_onChangeCalendarFilters` **value-compares** before emitting: the sheet hands
back a fresh instance on every Apply, and an unchanged one must not throw away
five memos and repaint the grid.

Its key is `(allEvents, filters, todayUtc)`, and the third field is not
decoration: `hideEnded` reads the wall clock, **nothing dispatches at
midnight**, and a key of the first two alone would keep serving a list
computed against yesterday until some unrelated mutation happened to
invalidate. The date enters the key only while `hideEnded` is on — otherwise
`_dateIndependent` stands in, so the common case pays neither a clock read nor
a rollover rebuild.

### The occurrence tier, and the presence trap

`missedOnly` is the one axis that needs the day, so it runs inside
`eventsForDay` through `CalendarGridFilters.allowsOccurrence` — and **only**
when `hasOccurrenceAxis` holds, so the common case keeps the plain
`occursOnUtcDay` loop it has always had. `monthNetFor` re-tests the same
predicate on the event's start day, because the header sums what the cells
show.

**The trap it walks into:** the two presence handlers deliberately do *not*
invalidate the day cache — presence changes painting, not membership, and
wiping 512 memoized days on every checkbox tick is exactly what that decision
avoids. `missedOnly` makes presence a membership question, so both handlers now
call `_invalidateIfPresenceIsMembership`, which invalidates **only while an
occurrence axis is active**. A future day-dependent axis (cancelled-only, say)
must extend `hasOccurrenceAxis`, or it ships a permanently stale grid.

### The panel opt-out

`CalendarBottomPanel._panelEvents` picks between `CalendarBloc.eventsForDay`
and `allEventsForDay` on `panelShowsAll`, and both panel modes call it — a
timeline showing an event the day list omits would be the two disagreeing about
what is on the day.

`allEventsForDay` has its own memo (`_unfilteredDayCache`) and **delegates
outright when nothing is filtered**, so the second map stays empty in the
common case. It deliberately skips the window partition: it is asked for one
day (the selected one), and alternating two source lists through the
partition's single slot would rebuild it twice a frame to save a scan that runs
once.

### Persistence

**Persisted**, under one key — `SettingsKeys.calendarGridFilters`, a JSON blob,
the shape `calendar_fasting_schedule` already established for a compound
setting rather than fifteen rows. Only non-default fields are written, so an
absent field reads as its default (a layer's default being **on**) and a build
that adds an axis still understands an older blob; anything malformed decodes
to "nothing filtered" rather than throwing, because a corrupt preference must
never stop the calendar from painting. Clearing every axis deletes the row, so
"never filtered" and "filtered then cleared" leave the same absence behind.

Two things make it survive:

- **The bloc holds `_filters` as a field**, not only in the state. `_onLoad`
  emits a *fresh* `CalendarPageLoaded`, so without it a backup restore or a
  database switch would silently clear the filter; and the page's restore can
  land while the bloc is still `CalendarPageInitial`, where a
  state-only handler would drop it. `_onChangeCalendarFilters` therefore
  records the filters **before** its loaded-state guard.
- **`CalendarPage` restores once**, in `_loadSettings`, behind
  `_filtersRestored`. That method also runs on every settings return, and
  re-applying the stored set there would race an in-session change whose write
  has not landed — undoing a chip the user just removed.

Writes funnel through `CalendarPage._applyFilters`, which both dispatches and
persists; the sheet's Apply and every summary chip's `x` go through it, or the
rendered filter and the stored one would drift.

### UI

- **Sheet** ([`calendar_filter_sheet.dart`](../lib/widgets/calendar_filter_sheet.dart)):
  the `AgendaFiltersSheet` shape — a header with a Reset that is disabled
  while nothing is active, a scrolling body of labelled sections, a pinned
  Cancel/Apply footer, and a **local draft** so a chip tap cannot re-filter
  the grid behind it. Section order is View range → **Categories** →
  Priority → Repeat → Time of day → Only show: categories stay second, where
  they have always been, so the new axes never push the familiar one below
  the fold. "Only show" is a chip per trait; "Show" is a chip per layer, each
  **on** by default (the fasting chip appears only while
  `FastingCalendar.isEnabled`, matching the agenda sheet); the panel opt-out is
  a `SwitchListTile` last, because it is the one control that hands a surface
  back rather than hiding one. The two category header resets keep their
  documented asymmetry (Select all empties the denylist, Clear all unions the
  visible ids in).
- **Badge**: the app-bar filter button is a `Badge.count` over
  `CalendarGridFilters.activeCount` — the same "count only the restrictions"
  definition `UpcomingAgendaFilters.restrictiveFilterCount` uses.
- **Chip row** ([`calendar_filter_chips.dart`](../lib/widgets/calendar_filter_chips.dart)):
  one removable `InputChip` per active axis, between the app bar and the grid,
  mounted **only** while something is hidden. It answers "why is my event
  missing" without opening anything, and each `x` undoes one axis. Its own
  `BlocBuilder` gates on the filter set alone, and the grid's row height is
  computed from the cell metrics rather than from leftover space, so the row
  costs the bottom panel a few pixels and shifts nothing above it. Labels and
  icons come from `CalendarFilterSheet`'s statics — never a second switch, or
  a chip could name an axis differently from the sheet that set it. A **layer**
  chip exists only while its layer is off and reads `"Without {layer}"`, since
  a chip wearing the layer's bare name would say the opposite of what it means.
  The fasting chip is rendered here **regardless** of
  `FastingCalendar.isEnabled`, unlike the sheet's: turning every tradition off
  while the layer is hidden would otherwise strand a denial that still counts
  toward the badge with no control left to clear it — the same stranding hazard
  the category header's Select all exists to avoid.

### Tests

[`test/models/calendar_grid_filters_test.dart`](../test/models/calendar_grid_filters_test.dart)
pins the pure rules — each axis, the AND composition, the empty-means-all
reading of `priorities`, the `appliesTo` gate on `trackedOnly`, "ending today
is not ended", the identity-preserving `apply` (including that layers and
`missedOnly` never touch the event list), that a layer counts only while it is
off and `panelShowsAll` never counts, `cleared()` keeping the panel opt-out,
and the codec: a full round trip, an absent field taking its default, junk and
wrong-typed fields degrading to `none`, and out-of-range priorities dropped on
read. [`test/bloc/calendar_filter_test.dart`](../test/bloc/calendar_filter_test.dart)
pins the grid side: every axis reaching `eventsForDay` on **both** its paths
(the window partition and the full-list fallback, anchored on the clock so the
window's three-month reach is not a literal), a warm day recomputed after a
filter change, an equal filter set neither re-emitting nor breaking the
identity `sameGridInputs` relies on, **both halves of the presence gate** (a
mark reaching a warm day while `missedOnly` is on, and leaving the memo
untouched otherwise), `allEventsForDay` ignoring every axis and delegating
outright when nothing is filtered, and the filters surviving both a reload and
a dispatch that beats the first load.

---

## Addendum (2026-09-01): saved filters (schema v35)

**Status: shipped.** A filter combination can be named and kept. The calendar's
app bar gained a bookmarks button **left of** the filter button — reading
order: you reach for a filter you already have before you build a new one —
which opens a searchable list of saved filters; the filter sheet gained a save
action beside its Reset.

### The app bar now carries four actions

Saved filters, filters, settings, overflow. Four fixed 48dp buttons squeeze the
title to an ellipsis on a narrow phone, and the usual remedy — folding one into
the overflow — would bury a button that exists precisely to be one tap away.

`ScrollableAppBarActions` (`lib/widgets/scrollable_app_bar_actions.dart`,
deleted with the 2026-09-26 header) gives the three **icon buttons** a width budget (`reservedForTitle` = 152, what
is kept back for the leading button and a readable title) and scrolls them
inside it when they do not fit. At 360dp — the width this app is designed
against — the budget exceeds the content, so it renders exactly as a plain
`Row` would with nothing to scroll; below that it scrolls instead of
overflowing.

Two details that are the design, not incidental:

- **The overflow menu is not one of its children.** It sits after the widget,
  so the `⋮` stays flush against the trailing edge where every platform puts
  it, and never moves when the group is dragged.
- **`reverse` is off**, so the group rests showing its leading buttons — saved
  filters and filters, the two quick-loop actions. The **settings gear is last
  and is what scrolls out of sight**, which is the right thing to lose: it
  opens a page rather than a sheet and is not part of any repeated loop.

The page's `NotificationListener<UserScrollNotification>` sees this scroller,
but `fabExtendedFor` ignores horizontal ones — so dragging the actions cannot
collapse the add button. Any page reusing this widget needs the same guard.
Pinned by `test/widgets/scrollable_app_bar_actions_test.dart` (deleted with the widget):
nothing to scroll at 800dp or 360dp, a real scroll extent at 280dp with the
budget (not the screen) as the viewport, the trailing action reachable by
dragging, and the overflow neither moving nor being inside the group.

### Storage: a table, not a settings list

`calendar_filter_presets` ([table](../lib/database/tables/calendar_filter_presets_table.dart),
[DAO](../lib/database/daos/filter_preset_dao.dart)) is the
`calendar_event_templates` (v29) shape, for the same reason: a preset is a
named, ordered, individually editable record with its own audit trail, not a
preference. That is also what makes it back up and restore like every other
user-created row. The five CRDT columns are the v29 block byte-for-byte,
present from birth — no `DEFAULT ''` deviation, because a table that starts
empty has no existing row to satisfy — and all stamping lives in the DAO.

**The whole filter set is one `filters` TEXT column**, holding exactly the
string `CalendarGridFilters.encode()` already writes to
`SettingsKeys.calendarGridFilters`. Fifteen columns would grow with every new
axis and duplicate a codec that already exists and is already tested; a blob
costs one decode per preset on a table holding a handful of rows. The codec is
forward- and backward-compatible by construction (absent field ⇒ that field's
default), so a preset saved by an older build still applies after an axis is
added, and one saved by a **newer** build degrades rather than throwing.

Two consequences worth keeping:

- **Export is verbatim.** `exportData` copies the stored blob rather than
  re-encoding a decoded model — a decode/re-encode round trip would silently
  drop any axis the running build does not know about, which is exactly what
  the forward-compatible codec exists to preserve. Pinned by a test.
- **An unparseable blob keeps its row.** It decodes to "nothing filtered" and
  the named preset survives, rather than being deleted on the user's behalf.

No strand rule on import: a preset's only foreign reference is the category ids
inside its blob, and an id no category answers to already hides nothing
wherever the filter is read. So the backup key (`calendarFilterPresets`,
additive, **no version bump**) behaves like `vocabularies` — an absent key
leaves existing presets in place.

`FilterPresetService` deliberately publishes **no static facade**: nothing
renders a preset during someone else's build, so the calendar's
lazily-constructed-services rule is satisfied by awaiting the owner, and the
two surfaces that need presets (the preset sheet, the filter sheet's save
button) both do. It keeps a cache anyway, so a reopen costs no query.
`maxPresets` (50) is a findability cap, not a storage one, and `create`
**refuses** past it rather than throwing on a path the user reached by tapping
Save.

### One description, three surfaces

[`CalendarFilterSummary`](../lib/utils/calendar_filter_summary.dart) is now the
single grammar for naming an active axis. `facetsOf` returns one
`CalendarFilterFacet` per active axis — icon, label, and the filter set *with
that axis removed*, precomputed rather than a callback — and three surfaces
consume it:

- the summary chip row above the grid (label + the `x`'s target),
- a saved preset's subtitle (`describe`, " · " joined),
- the name the save dialog opens on (`suggestName`, the first two axes).

The icon/label statics moved off `CalendarFilterSheet` into this util, so the
dependency runs widget → util rather than widget → widget, and a chip can no
longer name an axis differently from the sheet that set it or clear a
different one than it names. The category facet **names** the categories while
there are one or two of them and counts past that, which is what makes an
auto-suggested name read like "Gym · Tracked" rather than "Categories (1) ·
Tracked".

### UI

- **Save** is an `IconButton` beside Reset in the filter sheet's header — both
  are whole-draft actions, and a save button in the scroll body is one the
  user has to go looking for. It saves the **draft**, not the applied filters
  (making someone Apply before they could save would be a step with no reason
  behind it), and it is disabled both while nothing is filtered and once this
  exact set already has a name. The icon carries that state:
  `bookmark_add_outlined` → `bookmark_added_rounded`, with the preset's name
  in the tooltip. `_savedName` is re-resolved on **every** draft edit, so a
  draft that drifts back onto a saved combination shows as saved again.
- **The naming dialog** is shared by save and rename, so the two cannot
  disagree about what a legal name is. It opens with the suggestion
  **selected**, so typing replaces it and Save keeps it. A name already in use
  raises a **soft warning that never blocks Save** — the category editor's
  rule, reused deliberately: presets are keyed by id, so a duplicate name is
  confusing rather than corrupting, and blocking would break "rename A, then
  reuse A's old name". Both save paths pass the existing names, or the warning
  would be a property of which sheet you happened to save from. It reuses
  `categoryNameExists` rather than adding a fourth translation of the same
  sentence, with the error colour overridden so a non-blocking remark does not
  paint the field red.
- **The sheet can save the live filter itself**, as a row at the top of the
  list. The other way to save is three steps away (close, open the filter
  sheet, find the bookmark), and this sheet is exactly where a user notices
  "the filter I am using is not in this list". It is offered only when the
  live filter is **non-empty and unsaved** — the same two conditions the
  filter sheet's bookmark enforces — and hidden while a query is active, since
  a search is a find and an action row among its results is noise. Saving from
  here does **not** close the sheet: the filter is already applied, so there
  is nothing to pick, and the new row appearing marked in use is the
  confirmation. **The row keeps the list alive on its own**: with no presets
  yet and a filter applied, falling through to the empty state would hide the
  one action that state is asking for (a bug the widget test caught).
- **The header carries "Show everything"**, which clears every filter and
  closes. The most common answer to "which lens am I using" is *none*, and
  until this it was the one answer the sheet could not give: clearing meant
  closing, opening the filter sheet, Reset, Apply — the same out-of-reach
  argument the inline save row rests on. It sits in the **header** rather than
  as a list row so the list keeps meaning "things you saved", mirroring the
  filter sheet's own title + Reset, and it is **disabled rather than hidden**
  when nothing is filtered so the header cannot change height between two
  openings. Two things it must keep: the label is **"Show everything"**, not
  "Clear" or "Reset" — in a sheet full of saved filters either of those reads
  as an offer to delete them — and it pops **`current.cleared()`, never
  `CalendarGridFilters.none`**, because `panelShowsAll` is a preference about
  the day panel rather than something being hidden. A separate imperative
  string (`calendarFilterShowAll`) exists for it; `calendarFilterShowsEverything`
  stays the *descriptive* form used for a filter set that hides nothing.
- **"Update to current filter" is disabled when the live filter is empty**, as
  well as when the preset already holds it. The filter sheet's bookmark
  already rules that an empty set is not a preset; letting Update turn a
  working preset into one would be that same rule disagreeing with itself, and
  the action's only outcome would be silently destroying a preset.
- **The sheet** ([filter_preset_sheet.dart](../lib/widgets/filter_preset_sheet.dart))
  is a search field over rows of *name + what it filters*. Search matches the
  name **and** the description, folded through the note search's
  `normalizeForSearch` — so a preset is findable by what it does ("tracked")
  as well as by what it was called — and the field is never autofocused, the
  rule every searchable sheet here follows. Rename / "Update to current
  filter" / Delete live in a per-row menu and **never pop the sheet**: it stays
  open while you tidy the list and closes only when you actually pick
  something. The row holding exactly the current filters is marked in use
  (check icon, primary tint) by **value** equality, not by id.
- Applying a preset goes through `CalendarPage._applyFilters`, the same funnel
  a sheet Apply uses, so picking one persists it as the live filter.

### Tests

[`test/database/filter_preset_test.dart`](../test/database/filter_preset_test.dart)
pins the migration (fresh install has it, an upgrader gets it, re-running is
safe with rows present) and the DAO's CRDT stamping (identity on insert,
version bump + `created_at` kept on update, tombstone rather than delete,
double-delete a no-op, an upsert resurrecting a tombstoned id, `nextSortOrder`
counting tombstones).
[`test/services/filter_preset_service_test.dart`](../test/services/filter_preset_service_test.dart)
pins the blob round trip, `matching` answering on value (including that the
panel opt-out is part of a preset's identity), the limit refusing rather than
throwing, and the backup cases — replace-not-merge, an unknown axis surviving
a restore, a malformed row skipped, an unparseable blob keeping its row.
[`test/widgets/filter_preset_sheet_test.dart`](../test/widgets/filter_preset_sheet_test.dart)
pins the sheet: the empty state, search by name and by description, the
no-hits state, tapping popping **filters** (not a row), dismissing popping
nothing, the in-use marker, all four states of the save-the-live-filter row
(offered, not offered while empty, not offered once saved, hidden while
searching), that saving from it does not close the sheet, and that a duplicate
name warns but still saves.

## Addendum (2026-09-02): one colour palette, and one picker

Five surfaces each carried their own colour row — the accent picker in
[`calendar_settings_page.dart`](../lib/pages/calendar_settings_page.dart), the
[category editor](../lib/widgets/category_editor_sheet.dart), the
[fasting style sheet](../lib/widgets/fasting_style_sheet.dart), the
[template editor](../lib/widgets/event_template_editor_sheet.dart) and the
[event editor](../lib/widgets/event_editor_sheet.dart) — with five private
`_ColorDot`-shaped widgets between them (`_ColorSwatch`, two `_ColorDot`s,
`_EventColorDot` and `_AccentColorDot`: 40px here, 44px there, three
different selected-border treatments) and the same
`for (final swatch in CalendarColors.swatchPalette)` loop copied five times. A
colour mixed on the wheel was kept in exactly one of them, as a capped
most-recent-first list under `recent_event_colors` that only the event editor
read; picking the same shade for a category meant mixing it again.

### The palette

`CalendarColors.swatchPalette` (18 built-ins) is unchanged and stays const:
built-ins are **never stored**, so editing that list still reaches every
existing install. The user's own swatches live beside it in
`SettingsKeys.calendarCustomColors` — comma-separated ARGB ints, insertion
order, capped at `SettingsKeys.maxCustomCalendarColors` (24).

[`CalendarPalette`](../lib/constants/calendar_palette.dart) is the synchronous
facade over the two halves, the `CalendarCategories` pattern again: `defaults`,
`custom`, `all` (built-ins first), `isDefault`, `contains`, and a
`ValueNotifier<int> listenable` that doubles as the revision counter. The
notifier is what lets a colour added inside a bottom sheet repaint the row that
opened it and every other picker already on screen, with no caller plumbing a
reload.

[`CalendarPaletteService`](../lib/services/calendar_palette_service.dart) owns
the writes. It holds **no database reference** — it goes through
`SettingsService`, which is what keeps it correct across a database switch,
like `NavigationHistoryService` — serializes every mutation onto one chain so
two taps from two sheets cannot land out of order, and republishes the facade
after each. `add`/`update`/`remove`/`resetToDefaults` all return a bool saying
whether anything changed, so the caller can explain a refusal (duplicate,
built-in, palette full) instead of silently doing nothing.

**Deleting a swatch removes it from the palette, never from what is painted
with it.** Events, categories, templates and fasting styles store raw ARGB
ints; a deleted colour keeps rendering wherever it was chosen and simply stops
being offered. The picker still shows it, selected, as an orphan dot.

`recent_event_colors` is retired. `_foldLegacyRecents` reads it once on first
load, folds its non-built-in entries into the palette, and clears the row —
so a colour the user mixed last week is waiting for them, and one they then
delete cannot come back on the next launch.

### The picker

[`ColorSwatchPicker`](../lib/widgets/color_swatch_picker.dart) is the one
colour row: an optional leading `ColorSwatchDefault` dot (the theme accent, the
category colour, the fasting default — each surface says what "no colour of my
own" means there), the palette, the orphan dot when the current value is in
neither half, a wheel dot that **adds what it picks to the palette
permanently** and selects it, and a palette dot that opens the management
sheet. Long-pressing one of the user's own swatches offers recolour, delete and
manage in place; built-ins have no long-press. `onChanged` reports the result,
never which affordance produced it, so each surface has one handler instead of
four.

[`ColorPaletteSheet`](../lib/widgets/color_palette_sheet.dart) is the
management surface — add, recolour, delete (confirmed), and *Reset colors*,
which drops the custom half only. It applies live like the other settings
sheets: every tap persists and republishes, so there is nothing to save and
dismissing is never a discard. Reached from any picker's palette dot and from
the **Colors** row under the accent picker in calendar settings, whose subtitle
counts the user's own swatches off the same facade.

Until the settings rework's S5 removed it (2026-11-01, D7), the calendar settings page's own *Reset to defaults* deliberately left the
palette alone: those swatches are shared with categories, templates and events,
so a page-scoped reset must not delete them. The palette has its own reset,
next to the colours it removes.

### Persistence and backup

The key rides the backup settings allow-list (next to
`markdown_custom_colors`, and for the same reason: authored content, not a
device preference). `importFromJson` resets and immediately re-initialises the
service after writing the settings map, the way it already resets
`MarkdownBarService`, so an open picker repaints once with the restored
palette rather than falling back to the built-ins.

Not to be confused with `MarkdownColorPalette` (`markdown_custom_colors`),
which is name→colour pairs for `{name:text}` syntax and shares nothing with
this beyond the word "palette".

### Tests

[`test/services/calendar_palette_service_test.dart`](../test/services/calendar_palette_service_test.dart)
pins the parts that are not just a list: a built-in can never be stored or
deleted, the cap refuses rather than evicting, concurrent adds all land,
`update` keeps the swatch's position, reset drops only the user half, and the
legacy fold runs exactly once — including that a colour deleted after the fold
stays deleted across a reopen.
[`test/widgets/color_swatch_picker_test.dart`](../test/widgets/color_swatch_picker_test.dart)
pins what the five hand-rolled rows used to each own: the default dot carries
the selection while the value is null, a value outside the palette still
renders selected, only custom swatches offer the long-press menu, and an
add/delete anywhere repaints a picker already on screen.
[`test/services/backup_service_calendar_round_trip_test.dart`](../test/services/backup_service_calendar_round_trip_test.dart)
gained a swatch and clears its settings row with the table wipe — verified to
fail when the key is dropped from the export list, since nothing else in that
test would notice a colour going missing.

### Addendum (2026-09-02, later the same day): the picker itself

`ColorWheelDialog` is gone; [`ColorPickerSheet`](../lib/widgets/color_picker_sheet.dart)
replaces it, same `static Future<int?> show(context, {initialColor})` contract,
so the swatch picker, the palette sheet and `markdown_colors_page.dart` changed
only the name they call.

**Square + hue slider, not a wheel.** On a wheel hue and saturation are
polar-coupled — a drag toward "less saturated" drifts the hue — and full
saturation lives in a thin rim, which is exactly where people aim. The
saturation/brightness square gives two independent Cartesian axes over its
whole area, and the hue axis is a real Material `Slider` over a spectrum track
(`_SpectrumTrackShape`), which is what buys keyboard arrows, focus and slider
semantics without re-implementing them on a painted strip.

**A sheet, not a dialog.** The hex field summons the keyboard, which covers a
centred `AlertDialog`; a sheet rises with it. It also retires the
`IntrinsicWidth`/`LayoutBuilder` conflict the old dialog sized its wheel
around — sheet content gets real width constraints, so the square is sized
from `LayoutBuilder` instead of MediaQuery arithmetic.

Controls, top to bottom: square → hue → (before · after · hex · copy) →
Cancel/Select. Coarse controls high, the keyboard-summoning field lowest, the
actions at the thumb. The **before/after pair only exists when replacing a
colour**, and tapping the "current" dot reverts the edit in progress. The hex
field takes `#RRGGBB` or `RRGGBB`, applies live on six valid digits, and shows
an inline error otherwise; its `maxLength` is **9, not 7**, deliberately — the
length formatter rejects an over-long paste wholesale with no keystroke and no
explanation, so the field has to be long enough to *accept* a pasted 8-digit
ARGB in order to explain that this picker has no alpha.

**No alpha, ever.** Day-cell washes, stripes and missed-state fades each apply
their own `withValues(alpha:)`; a user opacity would multiply into those and
the rendered day would disagree with the swatch. Six digits in, `0xFF` out.

Rejected on the way in: RGB/HSV numeric fields (hex already is the precise
path), a shade ramp (spatially duplicates the square's left edge and bottom
row), and a "recently picked" row — the palette *is* the recents now, which is
what `_foldLegacyRecents` was for.

**Palette sheet reorder.** Custom rows live in a `SliverReorderableList` inside
a `CustomScrollView` — slivers rather than a `shrinkWrap` list inside another
scroll view, which silently kills drag auto-scroll (the trap the categories
page documents). Order is persisted by `CalendarPaletteService.move`, which is
just the CSV order, so **no format change** and the cap cannot be breached by a
reorder. Row order is picker-dot order, which is the point: the colours reached
for most can be moved to where the thumb lands first. The section label now
carries an `n / 24` counter, because the cap was previously invisible until it
refused an add.

Two traps found by the tests here, both worth keeping:
- `Semantics` with `onIncrease` **must** also declare `increasedValue` and
  `decreasedValue`, or the framework asserts on every frame of the picker.
- A `Tooltip` on a drag handle adds a long-press recognizer that wins the
  gesture arena against the immediate drag listener — hold still, then drag,
  and the reorder is dead. The handle carries a `Semantics(label:)` instead,
  which is also why the app's other three reorderable lists have bare handles.

Tests: [`test/widgets/color_picker_sheet_test.dart`](../test/widgets/color_picker_sheet_test.dart)
pins the hex paths (typed, hash-less, 8-digit refused, unparseable changing
nothing), cancel returning null, the before/after pair and its revert, the hue
drag moving the hex, clipboard copy, and a 360×640 layout that must not
overflow. The reorder is pinned in
[`test/widgets/color_palette_sheet_test.dart`](../test/widgets/color_palette_sheet_test.dart)
by a real incremental drag, and `move`'s no-op/out-of-range/set-preserving
behaviour in the service suite.

### Addendum (2026-09-02): the wheel comes back, as an option

The square stays the default; the hue/saturation **wheel** returns as an
opt-in second geometry inside the same `ColorPickerSheet`, because a lot of
people have used a wheel for years and reach for one by habit. Both live in
one sheet — the preview pair, the hex field, the copy button and the actions
are a single implementation shared by both shapes.

- **The switch** is a two-segment icon-only `SegmentedButton` at the trailing
  end of the title row (`Icons.gradient_rounded` / `Icons.donut_large_rounded`,
  tooltips carrying the localized names, which are also their semantics
  labels). It sits in the title row because it is a view control, not a colour
  control, and because that costs the sheet no vertical space — which matters
  at 360×640. The title `Text` is `Expanded` with an ellipsis: without that,
  the added segments overflow the row in German.
- **The choice persists** (`ColorPickerMode` in `lib/models/`,
  `SettingsKeys.colorPickerMode`, default `square`) — "some people prefer the
  wheel" is a standing preference, not a per-pick one — and rides the backup
  allow-list next to the other display preferences. `show()` resolves it
  **before** presenting the sheet, so the picker can never open square and
  flip to wheel a frame later; the read and the write are both totally
  guarded, since no settings failure is worth turning a colour pick into a
  sheet that will not open.
- **The wheel owns hue, so its slider carries brightness.** One slider row in
  both modes with identical metrics (`trackHeight: 20`, thumb 11, overlay 22):
  square mode's track is the hue spectrum with a degree formatter, wheel
  mode's is `black → HSV(hue, sat, 1)` with a percent formatter, so the track
  previews exactly what dragging it does. `_SpectrumTrackShape` generalized
  into `_GradientTrackShape(colors)` to serve both.
- **No layout jump.** `_GeometryBox` computes one height from the square's
  existing formula — `(width / 1.5).clamp(140, 240)` — and both shapes render
  inside it, the disc taking the short side and centred. The hex row and the
  actions do not move by a pixel across a switch, which
  `test/widgets/color_picker_sheet_test.dart` pins by comparing rects. Only
  the geometry cross-fades (150 ms, `AnimatedSwitcher` with a stacking
  `layoutBuilder` so no size can interpolate); the slider row swaps instantly,
  because animating a control someone is reaching for is disorientation rather
  than polish.
- **Wheel interaction:** a drag past the rim keeps tracking with saturation
  pegged at 100% rather than dropping the gesture — an overshooting finger is
  still pointing at a hue. A touch within half a pixel of the centre sets
  saturation 0 and **leaves the hue alone**, since `atan2` is undefined there
  and a snap to 0° would visibly jump the slider track and the hex. The thumb
  is the square's ring, not the old wheel's filled dot, which hid the colour
  it pointed at. Arrow keys are polar: left/right walk the hue, up/down the
  saturation, Shift ×5.
- **Semantics:** the wheel's increase/decrease actions step **saturation**,
  not hue — hue wraps, and a value that rolls 359 → 0 reads as broken to a
  screen reader. `increasedValue`/`decreasedValue` are declared alongside, the
  trap already documented for the square.

Unchanged on purpose, and worth not "improving" by accident: the square's
formula, painter, thumb, focus ring and arrow-key mapping; the whole hex-field
contract including `maxLength: 9`; no alpha anywhere; the before/after pair and
its revert; `show()`'s `Future<int?>` contract, so none of the three call sites
changed.

### Addendum (2026-09-02): review fixes

A deep review of the three layers above found seventeen items; the ones that
changed behaviour, and the invariants they leave behind:

- **A failed read must never look like an empty palette.** `_load` used to
  collapse any error — including one thrown by the legacy fold *after* a
  successful read — into `_custom = []`, and `_commit` rewrites the whole row
  from memory, so the next colour the user picked would persist that emptiness
  over their real swatches. The service now carries `_loaded`, every mutation
  refuses while it is false, and `_commit` asserts on it. The two guards in
  `_load` are separate for the same reason: a fold that fails must not discard
  a set that was read.
- **The legacy fold writes the destination before clearing the source.** The
  other order loses the colours outright if the write fails between the two,
  and the fold is once-only by design, so nothing would ever recover them.
- **`getInstance()` holds an in-flight future.** Two callers racing the first
  initialization each built a service and each published it, and the loser's
  writes — full-row rewrites from its own copy — silently dropped the winner's
  colours. Every other service in the app caches a read model where a second
  instance is merely stale; this one owns a list.
- **No widget holds the service.** Both the picker row and the management
  sheet cached the singleton for their lifetime, which outlives it: a backup
  restore and a database switch both replace the service, and a write through
  the stale one either targeted a closed database or overwrote the restored
  palette. They resolve it per use now, and `DatabaseLifecycle.registerResetHandler`
  is idempotent so the restore's reset-and-re-init cannot stack duplicate
  handlers.
- **A recolour made in the management sheet moves the selection too.**
  `CalendarPalette.updateCache` takes an optional `(previous, next)` and
  publishes it as `lastRecolor` for exactly that revision; the picker row
  listens and follows. Before, editing a swatch from the sheet — reachable
  from inside the row via the palette dot — left the event on a shade the
  palette no longer offered.
- **The gradient slider's tinted thumb actually renders.** `Slider` resolves
  `widget.thumbColor ?? widget.activeColor ?? theme.thumbColor`, so passing an
  `activeColor` shadowed the tint and painted the app accent over the hue
  spectrum. The tint is passed on the widget now; the custom track shape
  ignores active/inactive colours anyway.
- **The hex field is validated by an anchored pattern**, not by stripping a
  `#` and trusting `int.tryParse` — which takes a sign, so `-12345` and
  `12#3456` both applied a colour. **Typing a grey keeps the hue in force**:
  `HSVColor.fromColor` reports hue 0 for anything achromatic, so typing
  `000000` used to swing the wheel to red.
- **A drag takes focus from the hex field**, not just a tap: `onTapDown` only
  fires past the 100 ms tap deadline, so a quick flick left the field
  mirroring a stale colour until the keyboard was dismissed.
- **Tap targets and names.** `ColorSwatchDot` lays out at 48 with a 44 circle
  centred in it (a 44 target is under Material's floor and a colour row is a
  field of small round things), every swatch carries its hex as an accessible
  name — a screen reader read eighteen identical "button, not selected"
  before — and the per-call `dotSize` is gone, so all five surfaces match.
- **A long palette collapses.** 18 built-ins plus up to 24 of the user's own
  is nine runs of circles in the middle of a form; the row measures its width,
  shows three runs, and offers the rest behind one tap — with the selected
  swatch always among the visible ones, since a control must not hide the
  thing it is reporting. Nothing collapses when everything fits.
- `eventColorCategoryDefault` replaced `categoryDefault` as the "use the
  category's colour" tooltip in both editors — that key reads "Built-in
  category", which described nothing on a colour row and was also the dot's
  only accessible name.

The review also confirmed clean: `_serialize` survives a throwing action,
`_normalize` cannot leak a built-in or a duplicate into storage, the reorder
index semantics match `onReorderItem`, the legacy fold is genuinely once-only,
`% 360` is safe for negative hues, `Select` always returns what the preview dot
painted, and the `AnimatedSwitcher` cross-fade cannot swallow a hit test.

## Addendum (2026-09-02): the day-list drill-down grows list / month / year modes

`AgendaDayListSheet` (`lib/widgets/agenda_day_list_sheet.dart`) picked up a
`SegmentedButton<AgendaDayListMode>` under its header, so the drill-down
behind a summary card is no longer only the flat list described above:

- **List** is that same flat list, now grouped under day headers
  (`AgendaListView.dayHeaderLabel`) with a month header above them when the
  entries span two or more calendar months — mirroring the agenda's own
  `AgendaMonthHeaderRow` rule. This supersedes the "row titles differ per
  source" claim above: entries now carry the same title/subtitle/icon/colour
  the agenda row shows for that occurrence (event summary, holiday name,
  fasting title), and the date lives **only** in the day/month headers, never
  in the row.
- **Month** is a mini `TableCalendar` scoped to the sheet's window (own
  chevron nav, disabled at the window's first/last month), with the tapped
  month's entries listed below, grouped by day. Tapping a *marked* day narrows
  the list to that day; a "Whole month" action (always mounted via
  `Visibility(maintainState: true)`, so the section header never resizes)
  restores it. Tapping an unmarked day is a no-op — `enabledDayPredicate` +
  `disabledBuilder` keep table_calendar from treating it as a real selection.
- **Year** is one tile per calendar month of the window (up to 13, since the
  window can span at most 366 days), each showing the month label, its entry
  count, and a small dot-matrix calendar (`MonthDotMatrixPainter` in
  `lib/widgets/month_dot_matrix.dart`) — marked days in the list's colour,
  unmarked days faint, days outside the window fainter still, today ringed.
  Tapping a tile enters month mode on that month with a back arrow in the
  header (`_cameFromYear`); the arrow and a `PopScope` on system back both
  return to year mode instead of closing the sheet or falling through to the
  flat list.

All three modes read one `AgendaDayListIndex`
(`lib/utils/agenda_day_list_index.dart`) built once in `initState` — a pure,
Flutter-free index over the (possibly window-extending) entries: the ascending
month list, per-day and per-month entry lookups, and per-month `markedMask` /
`windowMask` bitmasks (bit `day - 1`) the dot-matrix painter reads directly
instead of re-deriving. `AgendaDayListMode` (`lib/models/agenda_day_list_mode.dart`)
is persisted like `calendarUpcomingEventDisplay`: `SettingsKeys.calendarDayListMode`
/ `defaultCalendarDayListMode`, `SettingsService.getAgendaDayListMode()` /
`setAgendaDayListMode()`, loaded and written by `CalendarBottomPanel` alongside
its other display settings, reset wherever `calendarUpcomingEventDisplay` is.
`onModeChanged` fires **only** from the segmented button — drilling into a
month from a year tile, or backing out of one, is navigation within the
sheet, not a change of presentation, and does not persist.

`AgendaDayListSheet.show` dropped its `editTooltip` parameter; the sheet reads
`l10n.upcomingEditEvent` itself. The sheet still reads no facade — entries
arrive pre-resolved — but it now localizes its own chrome (mode labels, nav
tooltips, empty state) instead of localizing nothing.

### Addendum (2026-09-02, iteration 2): earlier months and free month browsing

The sheet grew a second time scope. The first — the **window** — is what the
card counts and stays exactly as above for **list mode** and for the year
overview's default **Upcoming** tiles. The second is the **calendar month**:
whole months, past days included, which now back **month mode** and the year
overview's new **This year** tiles.

The split is absolute, and it is what makes each number explainable. Month mode
and This year read `_resolvedMonths` and never the window index — *including*
for months the window overlaps, so the first and last window months show all of
themselves rather than the window's slice, and their header counts say so. List
mode and the Upcoming tiles read the window index and never resolve anything.

- **How the wider data arrives.** `AgendaDayList` carries an
  `AgendaDayListSource` (`AgendaDayListCategorySource(categoryId)` /
  `AgendaDayListHolidaySource` / `AgendaDayListFastingSource(tradition)`) —
  the card's *identity*, not its contents — and `AgendaDayListSheet.show` takes
  a `required AgendaDayListResolver resolve`, a
  `List<AgendaDayListEntry> Function(DateTime start, DateTime end)` the agenda
  layer builds from that source in `UpcomingAgendaView._resolverFor`. Same
  rows, same filters, wider time: the category branch re-runs
  `EventAgenda.occurrencesInRange` with the card's `hiddenCategoryIds`,
  priorities, parsed query, `eventType` and `categoryIds: {categoryId}`; the
  holiday branch goes through the shared `_holidayDaysIn`; the fasting branch
  through `_fastingDaysIn`, which reads the *same*
  `EventAgenda.fastingSummariesInRange` the card was built from. Every input is
  snapshotted at open time — the sheet is modal, so that is the state the card
  was built from, and a rebuild underneath it must not make a browsed month
  disagree with the window above it. The three converters moved onto
  `AgendaListView` as public statics (`eventDayEntries`, `holidayDayEntries`,
  `fastingDayEntries`) so the on-press build and the resolver fold through one
  piece of code.
- **When it is resolved.** On navigation only, never in `build`.
  `_ensureMonths(months)` collects the uncached ones, groups **contiguous runs**
  and issues one `resolve(runStart, runEnd)` per run, then stores an
  `AgendaDayListMonth` for **every** requested month — an empty bucket
  included, so a month with nothing in it is never resolved twice. Entering
  month mode resolves one month; switching the scope to This year resolves
  Jan 1 – Dec 31 in a single call (365/366 days, inside
  `EventAgenda.maxRangeDays`); paging and tile taps hit the cache. `_recompute`
  turns the active state into `_rows` / `_monthBars` / `_yearTiles` and the
  current `_monthBucket`, so a frame paints and folds nothing, and `occursOn`
  is still never touched per frame.
- **`AgendaDayListMonth`** (same file as `AgendaDayListIndex`) is the pure
  per-month bucket the two calendar-scoped surfaces read: `count`,
  `markedMask`, `daysInMonth`, ascending `days` (only days carrying entries),
  `entriesOn` / `countForDay`. It debug-asserts every entry falls inside its
  month.
- **Bounds.** Computed once in `initState`: earliest = the first day of the
  month twelve months before `min(today's month, first window month)`; latest =
  the last day of `max(last window month, December of today's year)`. The
  chevrons, `TableCalendar.firstDay/lastDay` and `_clampMonth` all use them, so
  swipe and chevrons stop at the same place. A tile tapped in either scope
  always lands inside them by construction.
- **UI.** The year body gained a two-chip scope row **above the grid, inside
  the body** — `dayListScopeUpcoming` / `dayListScopeThisYear`, styled like the
  filter sheet's Period chips — so the fixed header (title, subtitle, segmented
  button) is identical in all three modes. The month nav row gained an
  `Icons.today_rounded` button in a reserved 40 dp slot (`dayListJumpToToday`,
  "This month"), disabled while already on today's month, so the title beside
  it never shifts. Month mode dropped the out-of-window `isOutside` fade: every
  day the grid draws is now a real day of the month, and days of neighbouring
  months stay hidden by `outsideDaysVisible: false`. A This-year tile's dot
  matrix passes a full `windowMask` — a complete month has nothing to fade.
  There are no loading indicators: resolution is synchronous and cheap.
- **The scope is session-only.** It is not persisted and resets to Upcoming on
  every open, because the number on the card is the window's and the sheet must
  open on that number. The *mode* stays persisted as before. Neither a scope
  switch nor a tile drill-down fires `onModeChanged`.

### Addendum (2026-09-02, fix batch 3): presence in the drill-down

**The bug.** A presence-tracked event's missed occurrences rendered, counted
and marked in the drill-down exactly like attended ones, so a daily gym event
looked attended every day of the month. `AgendaListView.eventDayEntries` mapped
`DaySummaryEntry` → `AgendaDayListEntry` and dropped `entry.missed`; the sheet
never saw `CalendarMissedDisplay` at all.

**Where presence is resolved.** In the agenda layer, at conversion time — the
same place `buildAgendaRows` already resolves it, and the only place that may:
the sheet still reads no facade. `eventDayEntries` takes a
`required CalendarMissedDisplay missedDisplay` (threaded from
`UpcomingAgendaView.missedDisplay` through the new `AgendaListView.missedDisplay`
prop for the on-press build, and snapshotted in `_resolverFor` for a browsed
month) and applies the same `!hideMissed || !entry.missed` rule the rows do:

- `hidden` — the occurrence is dropped **before** it becomes an entry. Nothing
  downstream sees it: no row, no bar, no mask bit, no count, and its day goes
  back to reading as empty in the mini calendar.
- `faded` — the occurrence is kept, carrying `AgendaDayListEntry.missed`, and
  is drawn dimmed to `CalendarColors.missedEventAlpha` everywhere: list and
  month rows (an `Opacity` around the `ListTile`, mirroring `_AgendaCard`),
  month-grid bars (the colour faded, mirroring `day_bars_resolver.dart`), and
  dot-matrix squares in a `missedColor` of the list colour at the same alpha.

**Counts are attendance counts.** Every number the sheet prints — year tiles,
the month nav, the section header, day headers — counts the entries that were
**not** missed. Where missed ones exist (faded only), the month nav and the
section header append `l10n.dayListMissedCount(n)` after a ` · `
("1 entry · 1 missed"); a tile prints the kept count alone and puts the missed
tally in its `Semantics` label. The sheet **header** (the card's title and
subtitle) is untouched — it is the card's, and says what the card said.
`AgendaDayListIndex` and `AgendaDayListMonth` grew `keptCountForMonth` /
`keptCountForDay` / `keptCount` alongside the untouched totals, plus a
`missedMask` whose bit is set only when a day carries entries and **every** one
of them was missed — one attended entry wins the square back. A missed-only day
stays openable: the user has to be able to see that it was missed.

Review fixes that shipped with it:

- **Month mode opens on a month the card covers.** `_initialMonth` clamps
  today's month into the **window months** first and only then into the
  browsable bounds, so a card pinned to 2020 opens on that window's edge rather
  than on today's month, which is inside the bounds but empty.
- **`AgendaDayList.color`** is now required and set from the card's own entry at
  each `showDayList` call site. It tints the tiles, the counts and the dot
  matrix. The old `_listColor` read the *first entry's* colour, so one event
  with a colour override recoloured the whole year overview — and an empty card
  had no colour at all.
- **The mini calendar reads the cell's own month.** `_marker` and
  `enabledDayPredicate` look the cell's month up in `_resolvedMonths` /
  `_barsByMonth` (**cache only** — resolving from a builder would scan while a
  frame is being built) and the predicate tests a mask bit instead of
  allocating a `DateTime` per cell per frame. A page animation draws two months
  at once, and keying the bars off the focused month blanked the outgoing one
  mid-swipe.
- **Empty days look inert.** A day of the month with nothing on it renders
  through the existing `isOutside` fade — except today, which keeps its own
  styling. A missed-only day counts as non-empty.
- **Touch targets.** The header's back arrow and the nav row's today button
  dropped `visualDensity: compact` and sit in 48x48 slots (the header's are
  fixed in **both** dimensions, so the fixed header's rect is identical across
  modes and with or without the arrow — pinned by a test).
- **The year scope is a `SegmentedButton<AgendaDayListYearScope>`** (the enum
  moved into `lib/models/agenda_day_list_mode.dart`). The two `ChoiceChip`s it
  replaced measured 336-378 dp against the 288-328 dp a phone offers and wrapped
  to a second row in every locale.
- **The dot matrix earned its contrast.** Marked and missed fills route through
  `MarkerContrast` (the same 1.6:1 rule `CalendarDayBars` uses) and take a 1 px
  hairline when they fail it. `MonthDotMatrix.unmarkedAlpha` is **0.45** and
  `outsideAlpha` **0.22**: measured against `surfaceContainerHigh` in both
  schemes of the app's `deepPurple` seed, an unmarked square is 1.67:1 (light) /
  2.02:1 (dark) — the 0.25 it replaced was 1.32:1 / 1.47:1, i.e. invisible. The
  measurement lives in `month_dot_matrix_test.dart` so the numbers cannot drift.
- **The `PopScope` is gone.** The back arrow is the only step back to the year
  overview; the barrier, a drag-down and the Android back gesture all dismiss
  the sheet and return null, exactly like every sibling sheet.
- Smaller: `_resolveRun` debug-asserts its run is at most twelve months and at
  most `EventAgenda.maxRangeDays` long; `AgendaDayListIndex.build` computes the
  window masks by arithmetic on the day numbers rather than a `DateTime.utc` per
  day; a `_YearTile` carries its own `daysInMonth`; and the sheet no longer
  re-exports `lib/models/agenda_day_list.dart`.

## Addendum (v37): assume-absent defaults

Presence (v26) treated attendance as **implicit**: `calendar_event_absences`
held only "missed" rows, so a tracked event with no marks read as attended on
every occurrence. v37 makes that a per-event choice, so an event can instead
default to **missed until confirmed** — the reading a habit you are trying to
build actually needs, and the fix for the drill-down calling whole months
"fully present" for an event nobody had touched.

**Three columns, one migration, no backfill.**

- `calendar_event_absences.status` TEXT NOT NULL DEFAULT `'missed'` —
  `PresenceStatus` (`missed` | `present`), unknown or absent decoding to
  `missed` through `PresenceStatus.fromName`, which **never throws** (a startup
  `_load` that did would silently clear every mark in the database). No `CHECK`,
  matching every other additive column here. This is the column the presence
  roadmap reserved in 2026-08 for exactly this.
- `calendar_events.assume_absent` INTEGER NOT NULL DEFAULT 0 and
  `calendar_events.assume_absent_from` INTEGER NULL (date-only UTC, read back
  through `CalendarEventService._dateOnlyUtc` like `start_date`/`end_date` —
  skip it and the boundary shifts a day west of UTC).
- `calendar_event_templates.assume_absent` INTEGER NOT NULL DEFAULT 0.

Every default is what a pre-v37 row already meant, so the migration is four
guarded `ALTER TABLE`s and nothing else. It also **drops and recreates**
`idx_calendar_event_absences_active` as `(event_id, day, status)
WHERE is_deleted = 0` — the v27 index-swap idiom, because `CREATE INDEX IF NOT
EXISTS` alone would strand upgraders on the two-column definition. That matters:
`EventAbsenceDao.getActiveKeys` projects the status too, so an un-swapped index
still answers the load but no longer *covering*, costing one rowid lookup per
live mark at every startup and after every event delete. The skip table's index
stayed two columns — **the two delta tables are no longer symmetric**.

**The contract**: `EventPresence.isMissed(CalendarEvent event, DateTime dayUtc)`
— the signature took the event id until v37. An explicit mark wins in both
directions; with none, the answer is
`CalendarEvent.assumesAbsentOn(day)` =
`assumeAbsent && (assumeAbsentFromUtc == null || !day.isBefore(from))`. It is
allocation-free, debug-asserts date-only UTC, and **reads no clock** — an
unconfirmed future day of an assume-absent event is missed exactly like a past
one, which is what keeps the whole read path free of a midnight rollover.
`assumeAbsentFromUtc` is a derived `late final` beside `endDateUtc` and is
**not** in `props`; both stored fields are.

**Nothing else about presence moved.** `occursOn`, the bloc's day cache,
`EventAgenda` scans, count labels, `.ics` and `CalendarMissedDisplay` are
untouched; backup stays **version 7** (the three keys are additive, and an
archive without them restores false / NULL / missed). The one bloc change is
`SetOccurrencePresence({eventId, day, status})` replacing
`SetOccurrenceMissed` + `ClearOccurrenceMissed` — keeping "Clear" would have
named a write that now *inserts* a `present` row. It bumps `occurrenceRevision`
**and** `presenceRevision`, calls `_invalidateIfPresenceIsMembership`, and
never drops the day cache. `EventAbsenceDao.clearMark` is the only tombstoning
path left, and it means "no answer yet", not "present".

**Flipping the default bumps no revision.** It rides `allEvents` identity,
which `sameGridInputs` compares by reference and `_onUpdateEvent` rebuilds —
value-comparing it would leave the grid one edit behind the editor.

**Editor** (`event_editor_sheet.dart`), inside the existing
`_ruleHasManyOccurrences` block and gated on `_tracksPresence`, directly under
the Track-presence card: a compact `SegmentedButton<bool>` — *Assume present* /
*Assume absent* — plus one `bodySmall` hint that follows the selection ("Days
count as attended unless you mark them missed." / "Days count as missed until
you mark them present."). No section header; the two labels are self-describing.

Below it, **only while `_assumeAbsent && _isEditing`**, an "Absent from"
`_PickerTile`: the formatted date, or `eventAssumeAbsentFromStart` ("Start of
event") with a chevron, and a clear `IconButton` once a date is set. Rules:

- **It is seeded once**, on selecting Assume absent for an event that was
  *saved* assume-present with no boundary — from `EventEditorSheet.occurrenceDay`
  (the occurrence whose detail sheet the user came through), falling back to
  today. An event already on the inverted default keeps whatever it has,
  including none, so changing your mind twice inside one session cannot cut the
  event's past off behind you.
- **A new event never sees it.** There is no history for a boundary to protect,
  and offering one only invites a date before the event exists.
- **Both fields ride the opt-in.** `effectiveAssumeAbsent =
  effectiveTracksPresence && _assumeAbsent`, and the from-date clears with it
  via `clearAssumeAbsentFrom` (the `clearShowInDayRail` idiom) — so an event
  edited down to one-time, or with tracking switched off, persists neither.
- `EventTemplate` carries the **flag only**, cleared for a one-time or untracked
  template in `buildEvent`; a stamped-out event starts today with no boundary.

**Converting an event never rewrites mark rows.** Marks on or after the
boundary become redundant but harmless; marks before it keep meaning what they
meant when they were written, and flipping back leaves every one in place.
There is no data pass and there must never be one.

**The consequence to keep in mind**: under `CalendarMissedDisplay.hidden` an
unconfirmed assume-absent event vanishes from the grid, the agenda and the
timeline — every unmarked day is missed. The day summary panel's exemption (it
always renders missed rows, faded) is the only surface left that can mark it,
which is what makes that exemption load-bearing rather than an inconsistency to
tidy up. In the drill-down the counts finally mean confirmation: an assume-absent
month reads `0/N` until days are actually ticked.

**v38 is a repair, not a feature.** An intermediate build of v37 reached the
owner's phone with the default spelled as one `presence_default TEXT` column on
events and templates. A database it stamped reads as 37, so the real v37 step
never runs for it and the typed event query fails on the missing
`assume_absent` — the service swallows that into an empty list, which presents
as "all my events are gone" with every row intact. `_migrateV37ToV38` re-runs
the idempotent v37 body, carries an `'absent'` value into `assume_absent`, and
drops the stray column; a correct v37 database passes through untouched. The
`'absent'` spelling is a best-effort reconstruction — nothing in the repo can
confirm what that build wrote — and it fails safe: an unmatched value leaves
`assume_absent = 0`, the pre-feature reading, never a lost row.

One consequence of durable marks worth knowing: since v37, un-marking a
mis-tap on an assume-present event writes a `present` row rather than
tombstoning, and that row is indistinguishable from a deliberate confirmation.
Flip the event to assume-absent across that day later and it keeps reading
attended. This follows from "explicit always wins" and is accepted; it is the
one place a correction and a confirmation collapse into the same row. The
lesson is the same one the guards already encode: a migration must be safe to
run against a database that is *partly* what it expects.

Design record: the assume-absent addendum in
`docs/presence-tracking-roadmap.md`.

## Addendum (2026-09-14): the add button per theme, and the panel ground

An emulator pass in both themes found the page's chrome fighting its content
in three places, none of them structural. All three shipped together; the
design record is the "Calendar Add Button Mocks" canvas (nine phone
artboards, light and dark, three button treatments and the layered panel).

**The add button was the only heavy object on the page.** `CalendarAddFab`
overrode the FAB's colour to raw `primary` and left Material's elevation at 6,
on a page whose bars, cards and segmented control are all flat. In dark the
primary role is a pale tint, so the button was the brightest thing on screen —
brighter than the today ring it sits under. The fix is **per theme**, through
the pure `calendarAddFabColors(scheme:, appearance:)`:

- **Light keeps the filled look.** `appearance.accentOr(primary)` with the
  glyph picked by `ThemeData.estimateBrightnessForColor`, exactly as before: a
  saturated primary on a pale ground is what a filled FAB is for, and it is
  the one place on the page that colour appears at full strength.
- **Dark takes the container tone.** The scheme's own `primaryContainer` /
  `onPrimaryContainer` pair for the theme accent — what Material gives a FAB
  when nothing overrides it. A user-picked accent has no container role, so
  it gets a 0.90-lightness glyph of its own hue over a fill of that hue at
  **the lightest of 0.32 / 0.28 / 0.24 that clears 4.5:1** under the glyph.
  One fixed stop cannot serve every hue: at 0.32 a purple sits a clear tone
  above the surface while teal or cyan, luminous hues, leave the glyph under
  3:1; at 0.24 the teal reads but the purple sinks into the surface. The
  fill steps down only as far as the glyph needs.
- **Elevation is 2 in every state** (`CalendarAddFab.elevation`; rest, focus,
  pressed, disabled — hover +2), the least that still separates the button
  from rows scrolling under it.

The split is deliberate and was chosen over "tonal in both": on light's
layered panel ground (below) the pale container tone had barely 1.1:1 against
the ground and the page's one primary action stopped being findable at a
glance. Guards: `test/widgets/calendar_add_fab_test.dart` pins both themes,
the elevation, and the glyph contrast on every built-in swatch.

**Light had no layering.** Grid, panel and day card all sat on `surface`, and
the card's default `surfaceContainerLow` fill was one tone away, so it barely
separated. `CalendarBottomPanel` now paints `SurfaceRoles.pageGround` behind
everything it hosts and its cards — `DaySummaryPanel`'s rows and every
`_AgendaCard` — are `rowGroup`: the browser's exact pairing, one tone between
card and ground in both themes. The grid stays on `surface`, so in light it
reads as a sheet over the panel; in dark the ground *is* `surface` and only
the cards lift, from `surfaceContainerLow` to `surfaceContainer`. The
divider between grid and panel stays: in dark the tone does not change and
the line is still what separates them. The timeline's blocks are 16 % tints
of their event colour and need nothing.

**The app bar tinted on scroll.** Material's scrolled-under state painted a
band behind the title whenever the panel list scrolled. The first fix tried,
`scrolledUnderElevation: 0`, left the band in place: in the current Flutter
the scrolled-under look is a **colour state** — the app bar's default
background resolves to `surfaceContainer` while content is scrolled under it,
whatever the elevation — so the calendar bar now pins
`backgroundColor: surface` as well, exactly what `UnifiedAppBar` does for the
browser bars. Verified by pixel sampling on the emulator: app bar and grid
both `#FEF7FF` (light) / `#141218` (dark) at rest and mid-scroll.

Out of scope and noted for later: in dark, the card avatar paints the
category colour as a glyph over that same colour at 16 %, which for a deep
purple category lands near 1.3:1. It predates this change and lives in the
same two card files.

## Addendum (2026-09-14, later): the add button's collapse rule, rewritten

The owner reported the button "sporadically becomes only a plus" with no
logic they could follow. The review found the rule was internally consistent
and wrong in two ways that together produce exactly that report.

**What the old rule did.** `fabExtendedFor` consumed `UserScrollNotification`:
`reverse` → collapse, `forward` or `idle` → extend. Flutter dispatches that
notification only when the *drag direction* changes, and `idle` arrives the
moment the finger lifts (`beginActivity` sets it when the new activity is not
scrolling; a fling keeps the old direction until it ends, then goes idle). So:

- on an ordinary drag the button collapsed while the finger was moving and
  popped back the instant it stopped — a flicker that reads as random;
- when the list went away mid-scroll (a mode switch, a row tap that
  re-anchored the agenda, a day change that rebuilt the panel) the idle never
  came, and the button stayed a bare `+` with nothing left to re-extend it —
  a short day panel that cannot scroll never emits anything, so it stayed
  that way until the user happened to scroll something vertical.

**What it does now.** The rule reads where the content *is*, never the
finger. `fabExtendedFor` takes the base `Notification` and decides:

| Notification | Decision |
| --- | --- |
| any on a non-vertical axis | leave alone |
| `ScrollMetricsNotification` at the top (within `fabTopSlack` = 8 px) | extend |
| `ScrollMetricsNotification` off the top | leave alone (a lazy list grows its extent while being read) |
| `OverscrollNotification` past the top | extend |
| `ScrollUpdateNotification` at the top | extend |
| `ScrollUpdateNotification` moving content down (delta > 0) | collapse |
| `ScrollUpdateNotification` moving content up (delta < 0) | extend |
| `UserScrollNotification`, start, end | leave alone |

In the reader's words: the label shows while the list is at the top or
coming back toward it, hides once they have read down into it, and stays
hidden until they come back up. A fresh list (mode switch) mounts at pixels 0
and re-extends the button through its own first metrics notification, so no
mode plumbing is needed. Three explicit resets to extended cover what no
notification can: a **`selectedDay` change** (a `BlocListener` — a day panel
that keeps its scroll position across the change would otherwise leave a `+`
naming nothing, on the one occasion the label is the whole point),
**`didPopNext`**, and the **panel expand toggle**.

**Two additions while there.** A **long press** on the button runs the
day-cell quick-add from a template for the same day — the same affordance,
reachable by the thumb already on the button. That required the button's
tooltip to become a manual-trigger `Tooltip` wrapped *outside* a
`GestureDetector`: the FAB's own `tooltip:` claims the long press to show
itself, and the outer detector would never fire. And a **developer option**,
*Trace the calendar add button* (Developer Options → Visualization), captions
the button with the last notification the rule saw and what it decided
(`describeFabNotification`, e.g. `update ↓ v 142px → collapse`), through a
page-owned `ValueNotifier<String?>` written only while the option is on and
excluded from the button's semantics. Turn it on, scroll, and every state
change has a visible cause.

Guards: `test/widgets/calendar_add_fab_test.dart` tables the rule
(collapse past the slack, extend on the way up, metrics at top vs mid-read,
overscroll both ends, the finger lifting changing nothing, horizontal
ignored), the long press, and the trace caption; the page-level reset on a
day change is pinned in `test/widgets/calendar_page_jump_test.dart`.

## Addendum (2026-09-24): times are typed on the time pad

The owner found start/end entry "too finicky": they skipped the clock dial every time
for the keyboard mode, and the keyboard mode fought back. Reading Flutter 3.47.4's
`material/time_picker.dart` explained it — switching to keyboard mode focuses nothing
(`_autofocusHour` stays null), both boxes open pre-filled and capped at two characters
with the caret after the old value (the fields are multiline, so select-all-on-focus
never applies on any platform), so **the first digit typed was silently dropped** in
the hour box and again in the minutes box the hour jumped to; the keyboard's ✓ only
hid the keyboard and OK was one more tap. Moving a start from 09:00 to 18:30 took
twelve actions.

**What replaced it.** `TimePadSheet.pick(context, initialMinute:, title:, caption:,
periodAfter:)` (`lib/widgets/time_pad_sheet.dart`) → `Future<int?>` (minute of day,
`null` on dismiss), an in-app keypad in a bottom sheet — no system keyboard, so nothing
to focus, nothing arriving late, no layout jump — and **every `showTimePicker` is gone**:
event start/end, template start/end, the alert editor's time of day and the quick
alarm's big time. The dial went with it by decision (two input modes means choosing a
mode every time). Every typing rule lives in the pure `TimePadEntry`
(`lib/utils/time_pad_entry.dart`), table-tested; the sheet is a shell over it:

- Dim digits are the current value; typing replaces them, never deletes first.
- An hour that can only be one digit moves on at once (3–9 on a 24-hour clock, 2–9 on a
  12-hour one); otherwise two digits. A digit that cannot extend the hour **starts the
  minutes** (`1 3 0` = 1:30 on a 12-hour clock, `2 4 5` = 02:45 on a 24-hour one).
- Keys that cannot lead to a valid time are **disabled**, so there is no error state and
  no layout shift; a minute starts with 0–5.
- The second minute digit, `:00` or `:30` **finishes and closes the sheet** — there is no
  OK step. An hour the user did not retype keeps its value, so "move to the half hour" is
  one key. Done finishes early (untyped parts keep their value; a lone minute digit `3`
  reads as `:30`, the way `18:3_` reads).
- On a 12-hour clock the entry does not auto-finish on a *guessed* period: once an hour
  was typed, the minutes end in an "AM or PM?" prompt and the AM/PM key finishes it (Done
  takes the outlined suggestion — nearest the opening value, or for `periodAfter` the
  first time after it: the end after the start, an alarm after now).
- Backspace steps back across the parts; tapping the hour or minutes box retypes just
  that part; a hardware keyboard types digits, `:`/`.` to the minutes, Enter, Esc.
- The 12/24-hour choice is the stock picker's: the locale's `timeOfDayFormat` under
  `MediaQuery.alwaysUse24HourFormat`. The caption callback receives the pad's own
  formatter so the sheet never mixes conventions.

**Captions, and why there are no duration chips.** The start sheet says where the end
lands (`TimePadCaptions.endsAfter`: "Ends 19:30 · 1 h 30 min", "… next day"), the end
sheet says the length (`TimePadCaptions.afterStart`: "1 h 30 min after 18:00", plus
"Ends next day" across midnight), the quick alarm says the day it lands on. Duration
chips were prototyped and dropped: the owner uses "all sorts of durations", so a fixed
set would be noise above the keypad; the length is shown live instead, and the event
editor's End row subtitle now carries it ("End time · 1 h 45 min"; the template editor
appends it to the end time). `EventTimeFormatter.formatDuration` is the one duration
formatter (`eventDuration*` keys).

**The read-back.** Because the sheet closes itself, the row it wrote to flashes
(`ValueChangeHighlight`, a one-shot primary outline + tint on any change of its `value`,
skipped under reduced motion) — on the event and template time rows, the alert time row
and the quick alarm's big time. That exposed a formatter bug: `EventTimeFormatter.
formatMinute` / `formatRangeOfContext` (and three direct `formatTimeOfDay` calls in the
alerts hub and the detail sheet) documented honouring the device's 24-hour setting but
never passed `alwaysUse24HourFormat`, so an English phone set to 24-hour typed 18:30 and
read back "6:30 PM". They pass it now; de/ro and 12-hour devices are unchanged, and the
agenda's fixed `HH:mm` (`formatRange`) is untouched.

**Other invariants.** The pad reads the haptic setting through `SettingsService` (light
impact per key when on), so widget tests that open it bind `SettingsService.forTesting`.
Keys carry `SemanticsIds.timePadDigit(n)` / `time-pad-*` ids so a device pass can type in
any language. The pad pads its scroll view by `max(viewInsets, viewPadding)` and is in
`sheet_bottom_clearance_test.dart`. The event and template editors keep their
end-before-start rule (an earlier end means the next day).

Guards: `test/utils/time_pad_entry_test.dart` (every rule above, both clocks),
`test/widgets/time_pad_sheet_test.dart` (auto-finish, `:30`, Done, disabled keys,
backspace, the AM/PM finish, the live caption, hardware keys, cancel, both caption
builders), `test/widgets/quick_alarm_sheet_test.dart` (the pad from the big time).

## Addendum 2026-09-25 — the event editor redesign

The editor sheet moved to the grouped-row grammar the rest of the app adopted
in navigation round 2 (`RowMetrics`, `SurfaceRoles`, the new
`lib/widgets/form_rows.dart`). The full spec and the owner's decisions D1–D20
are in `docs/event-editor-redesign-roadmap.md`; §6.3 above describes the
shipped layout. What changed, in one place:

- **Structure.** Capture group (title beside the agenda's `EventAvatar`,
  Category, Icon & color, the description cell) · WHEN · OCCURRENCES · ALERTS
  · DETAILS · actions. Section labels are the round-2 uppercase labels; every
  hint paragraph and per-field label line is gone; the header title is
  left-aligned; the 48 dp drag band became a 22 dp handle strip drawn by the
  sheet.
- **Two sub-sheets.** `EventRepeatSheet` replaced the one-time/recurring
  segmented control, the frequency chips, the interval stepper, the weekday
  chips, the Until tile and the "From this date on / Always" chips; it edits a
  plain `EventRepeatDraft` at a constant height. `EventLookSheet` replaced the
  inline expansion tile; the Tint row is disabled, never hidden, without a
  colour, and `ColorSwatchPicker` gained `collapsible`.
- **Menus.** Priority (fixed `flag_outlined` glyph, `EventPriorities.iconFor`
  only in the items) and Day rail are `FormMenuRow` menus, right-aligned with
  the group and flipping above the row when there is no room.
- **One-off dates** are rows with a ✕ each up to three, and one bundled row
  (count and span) from four on that opens the month grid (D9 amended for
  scale after the first review); a single date re-picks through the single
  picker, and Add date follows in every shape.
- **The description cell** is one to ten lines, sized in its own layout pass
  from the fork's new `CodeScrollController.contentHeight` (soft wraps
  counted) rather than fixed at 120–260 dp; the fork's `forceRepaint()` now
  defers its recompute to the next layout; `ModernEditorWrapper` gained `editorPadding`,
  `editorLineHeight` and `paintGround` so an embedded field can draw its own
  margins.
- **Leaving asks (D20).** One fingerprint over every field the result carries,
  the alert list and the effective skipped days included; the seeded default
  alert never counts because the baseline is re-taken when it lands in a
  still-clean form. The route runs `enableDrag: false`
  and the sheet owns the drag on its handle and header so the gesture reaches
  the same guard as ✕, back, system back and the barrier tap.
- **Strings.** New keys `eventCategory`, `eventDateLabel`, `eventStarts`,
  `eventEnds`, `eventEndTimeRemove`, `eventRepeat`, `recurrenceDoesNotRepeat`,
  `recurrenceEnds`, `never`, `recurrenceEndDateRemove`,
  `recurrenceBeforeStart`, `recurrenceBeforeStartHint`,
  `recurrenceBeforeStartYearlyHint`, `recurrenceUntilSuffix`,
  `eventLookDefault`, `eventLookCustom`, `eventLinkedNoteNone`,
  `eventLinkedNoteNotFound`, `eventDescriptionResetDayShort`,
  `eventTitleCount`; `eventDate`
  retitled "Start date"; twenty-one keys the old layout alone used were
  removed (`eventSectionWhat`, `repeatRecurring`, `eventDatesLabel`,
  `eventUntilLabel`, `eventUntilNone`, the hint strings, `pickCategory`,
  `iconDefault`, `eventAlertRingsUntilStopped`, `eventAlertNotification`,
  `eventDescriptionEmpty`, `eventDescriptionHint`, `frequency`, `weekdays`).
- **Data.** Nothing persisted changed: for the same choices the popped
  `EventEditorResult` is what it was, occurrence descriptions, skipped days and
  alerts included.
- **Guards.** `test/widgets/event_editor_redesign_test.dart`,
  `event_repeat_sheet_test.dart`, `event_look_sheet_test.dart`, the six older
  editor suites (updated to the new controls, every assertion kept) and
  `sheet_bottom_clearance_test.dart` (both sub-sheets added).

## Addendum (2026-09-25, later): the Dates sheet — month, year, list, and repeat

**The report.** With four or more one-off dates the set was invisible:
the editor's bundled row read count and span, the picker showed one month
at a time, and the detail sheet ran the recurring "next occurrences" scan —
366 days, five chips, from today — so a car inspection pinned to 2026, 2027
and 2028 showed one chip and past dates never showed at all. Placing one
event on dates months or years apart was a crawl through the month grid,
with the wheel behind the month title as the only fast travel, and no way to
say "and the same again next month".

**Decisions (delegated to the lead agent by the owner, 2026-09-25).**
A1 — the multi picker grows into three views of one set rather than a chip
rail above the grid. B1 — reuse is a *stamp* into explicit dates, not a new
"every year on these dates" rule: the app's rules are open-ended patterns
with their own semantics (end date, retroactive, counting, RRULE export), and
explicit dates already give per-date removal, skips, presence, per-day
descriptions and RDATE export. C1 — a stamped day that does not exist (a
31st in a short month, Feb 29 outside a leap year) is skipped and said so in
the caption, matching the monthly rule's silence, never clamped. D1 — the
detail sheet lists the whole pinned set, past muted, capped with an "All N
dates" chip, and gains Add date. E — "Session 3 of 10" as a count style for
pinned dates is deferred (§8 of the editor redesign roadmap).

**The sheet** (`CalendarDatePickerSheet`, multi mode only; single mode is the
bare grid it was):

- **Header** ✕ · Pick dates · Today · Save, then a **summary line** —
  `CalendarDatePickerSheet.summaryLabel(l10n, sorted)`, "4 dates · Sep 25 –
  Oct 16, 2026", both years named when the span crosses one, `yMMMEd` for a
  single date, `datePickerSelectedCount(0)` for none — with Clear beside it.
  Clear moved up from the footer, which the repeat action now owns.
- **A `SegmentedButton<CalendarDatePickerView>`** (`month` / `year` /
  `list`, labels reused from `dayListMode*`). `pickMulti` takes
  `initialView` (default month); the editor's bundled Dates row opens the
  list, Add date and the per-date rows open the month.
- **Month** is the grid as before: tap toggles, the title opens the wheel
  jump, `dayLoad` draws the busy bar.
- **Year** is twelve `YearMonthTile`s — the agenda drill-down's tile,
  extracted to `lib/widgets/year_month_tile.dart` (with its `gridDelegate`)
  so the two surfaces cannot drift — each a `MonthDotMatrix` with the picked
  days as the marked mask, every day in the window mask, no missed mask, and
  the count in the accent when non-zero. A year strip with chevrons pages
  inside `CalendarBounds`. Overview and travel only: a square is too small to
  toggle, so a tile opens its month on the grid.
- **List** is every picked date ascending, grouped under a
  `FormSectionLabel` per month (`yMMMM`) in `FormRowGroup`s of
  `FormPickerRow`s — `MMMEd` label, "3 of 10" value
  (`datePickerListIndex`), a ✕ each (`eventRemoveDate`), past dates in
  `onSurfaceVariant`, today in `primary`; a row tap opens its month on the
  grid. Empty reads `datePickerListEmpty`. The months are the lazy unit
  (`ListView.builder` over one item per month, each its label plus group),
  so three hundred dates build a dozen visible groups, not three hundred
  rows; the sorted selection is computed once per build and shared with the
  summary line.
- **Footer**, in a `FormRowGroup`, carrying the bottom clearance (the
  element on that edge, per the sheet clearance rule): a `FormActionRow`
  "Repeat the picked dates…" (`datePickerRepeatPicked`, inert while nothing
  is picked) that expands in place into a `SegmentedButton<DateStampUnit>`
  (Week / Month / Year), a Times stepper (1–24, `datePickerRepeatTimesValue`
  "3 more", tooltips `datePickerRepeatFewer` / `More`), a caption and
  Cancel / Add. The caption is the whole contract: "Adds 3 dates · through
  Mar 15, 2029" (`datePickerRepeatAdds`), suffixed "2 skipped, no such day"
  (`datePickerRepeatSkipped`) when the projection dropped days, or "Nothing
  to add" in `error` with Add disabled. Add unions the projection into the
  selection and switches to the list so the result is seen.
- **`DateStamp.project(dates, unit, times, {lastDate})`**
  (`lib/utils/date_stamp.dart`, pure, table-tested) is the projection: every
  picked date, `times` steps forward, weeks by seven days, months and years
  keeping the day-of-month and returning `null` for a day the target month
  lacks (never a rolled-over `DateTime` — the anchor-corruption rule). It
  only adds: dates already picked are not re-added and not counted as
  skipped; missing days and days past `lastDate` are.

**The editor.** The bundled Dates row's value is two lines: the summary
(now through `summaryLabel`, one grammar with the sheet) and
`eventDatesNext` · `eventDatesAhead` ("Next Fri, Oct 2 · 3 of 10 ahead") or
`eventDatesAllPast`, from one `DateTime.now()` read at build. The group's
height is still constant from four dates up. Tapping the bundled row opens
the sheet on the **list** view; Add date and the two-target rows open the
month. The Repeat row's value reads `recurrenceSpecificDates(n)` ("10
dates") when extra dates exist instead of "Does not repeat", which
contradicted the row above it; the Repeat sheet itself is unchanged and
still opens on "Does not repeat", since a pinned set is not a kind there.

**The detail sheet.** For a `SpecificDatesRecurrence` the "Next
occurrences" scan is skipped (`_computeUpcoming` returns empty for any
`explicitDates != null`) and a **Dates** block renders instead: the label
row with "3 of 10 ahead" / "All in the past" at the trailing edge, then
chips for the whole set up to `_maxListedDates` (8) — past dates in
`onSurfaceVariant`, the sheet's own day outlined in `primary`, `MMMEd` in
the current year and `yMMMEd` otherwise — or, past eight, the next
`_datesPreview` (3) ahead (the most recent three when none are ahead) plus
an `ActionChip` "All 10 dates" (`eventDetailsAllDates`). The "Repeats since"
row is gated off for pinned dates. **Add date** (`TextButton.icon`, the
existing `eventAddDate`) shows for any event with `explicitDates`, one-time
included — that is the reuse path from any occurrence.

**Two new actions, one write path.** `EventDetailAction.addDate` (the
button, opens the month view) and `showDates` (the All chip, opens the list
view). `calendar_page.dart`'s `_detailSheetLoop` routes both through
`_editExplicitDates`: `pickMulti` seeded with `event.explicitDates`, the
page's `dayLoad` and appearance, and on a changed set
`CalendarEvent.withExplicitDates(picked)` dispatched as `UpdateCalendarEvent`;
the loop reopens the detail sheet unless the day it was opened for is no
longer in the set. `explicitDates` is `{startDateUtc}` for one-time, the
rule's set for pinned dates, null for a periodic rule.
`withExplicitDates` normalizes to date-only UTC, anchors `startDate` on the
earliest, clears `endDate`, `retroactive` and `countOccurrences` always (a
pinned set is the editor's one-time mode), and when the set collapses to one
date drops `tracksPresence`, `assumeAbsent` (+ `assumeAbsentFrom`),
`perOccurrenceDescriptions` and `showInDayRail` (to NULL, *auto*) exactly as
the editor's `effective*` save guards do, while `removeAfterAlert` survives
only for a single date. The occurrence rows are never touched — the same
"dormant, never deleted" rule the editor follows.

**Strings.** `datePickerListEmpty`, `datePickerListIndex`,
`datePickerPreviousYear`, `datePickerNextYear`, `datePickerRepeatPicked`,
`datePickerRepeatTimes`, `datePickerRepeatWeek` / `Month` / `Year`,
`datePickerRepeatTimesValue`, `datePickerRepeatFewer` / `More`,
`datePickerRepeatAdds`, `datePickerRepeatSkipped`, `datePickerRepeatNothing`,
`datePickerRepeatApply`, `eventDatesNext`, `eventDatesAhead`,
`eventDatesAllPast`, `eventDetailsAllDates` — en/de/ro together.

**Data.** No schema, codec, backup or `.ics` change: a stamped set is a
`SpecificDatesRecurrence` like any other, and the detail-sheet path writes
the same shape the editor does.

**Guards.** `test/utils/date_stamp_test.dart`,
`test/models/calendar_event_explicit_dates_test.dart`,
`test/widgets/calendar_date_picker_views_test.dart`,
`test/widgets/event_detail_dates_test.dart`; `event_editor_redesign_test.dart`
updated for the two-line row, the list-view open and the Repeat value;
`sheet_bottom_clearance_test.dart`'s multi case now measures the footer;
`agenda_day_list_sheet_test.dart` unchanged across the tile extraction.

**A bloc fix the device pass surfaced.** The first event saved through
this flow reached the database and the Upcoming agenda but not the grid or
the Day panel, until an unrelated create refreshed them. Cause, in
`CalendarBloc._onCreateEvent` and `_onUpdateEvent`: `_invalidateDayCache()`
ran *before* the awaited money-ledger refresh, and `eventsForDay` reads
`state` — so any grid rebuild inside that await re-warmed `_dayCache` from
the list without the event, and the emit then served those stale days. The
invalidation now sits in the same synchronous turn as the emit, after every
await (`_onDeleteEvent` already had that shape). Pre-existing and
independent of the Dates sheet. `test/bloc/calendar_bloc_day_cache_race_test.dart`
plays the rebuild — it reads the day through the cache at every microtask
hop while the create or update runs — and fails on the old ordering.

**Device pass (iPhone 17 Pro Max simulator, English, light).** Month, Year
and List views, the repeat panel (four dates stamped weekly three times →
"Adds 9 dates · through Oct 23, 2026"), the editor's two-line Dates row and
"13 dates" Repeat value, the detail sheet's Dates block with its All-dates
chip into the list view and Add date into the month view, and the reopen
after a save. `qa errors` stayed clean.

**Deferred.** The count style for pinned dates (E). A brief highlight on
the rows a stamp just added. The device pass in German, Romanian and dark.

## Addendum (2026-09-26): the calendar overview page, year paging in the drill-down, and the card's look

**The report.** Three asks arrived together: the year overview behind an
agenda summary card — "one of the most loved parts of the app" — should
reach further than this year, with left/right yearly navigation; the same
view should exist standalone, independent of the calendar's date and the
agenda's window, over one or more chosen categories, searchable; and a
freshly created event with a custom colour showed up in the Upcoming panel
"with its default icon colour". A device pass reproduced the third exactly:
in the *one card per category* presentation the Gym card, standing for a
single red "Colour test" event, painted the category's blue dumbbell.

**Decisions (taken by the lead agent, 2026-09-26; the owner delegated the
build).** A — a *page*, not a wider sheet: the drill-down is a card's scope
and must open on the card's number, while a standalone surface has no
window and no anchor, so a whole calendar year is its unit. B — reached
from two places, like calendar settings: a drawer row under *Calendar* and
an icon in the calendar's scrollable action group, before the gear. C —
categories are an **allowlist** with the agenda's inversion (empty = all;
the picker opens with every row ticked and a full result collapses back to
empty, so categories created later are not silently excluded). D — the
page **owns no data and edits nothing**: rows come from the app-wide
`CalendarBloc`, and a row tap opens the calendar on that occurrence (the
alerts hub's rule) rather than duplicating the editor loop. E — with several
categories on one tile, each marked day paints its **top entry's** colour
(the grid's wash rule); with one category the count wears that category's
colour, otherwise the appearance accent. F — the year and the search are
session-only; the allowlist and the mode persist. G — the page ignores the
grid's filter set: its own allowlist is the control. H — a category card
adopts the icon and colour its events **share**, and keeps the category's
look the moment two events disagree.

**What shipped.**

- **Shared components** (`lib/utils/agenda_month_store.dart`,
  `lib/widgets/agenda_day_list_rows.dart`, `agenda_period_nav.dart`,
  `agenda_month_grid.dart`, `agenda_year_grid.dart`) — the drill-down's
  month cache and its three bodies, extracted so the sheet and the page
  render one piece of code. `AgendaMonthStore` keeps the resolve-on-
  navigation contract (one resolver call per contiguous run, empty buckets
  cached, bars folded on arrival, cache-only `hasEntry`/`barsFor`).
  `MonthDotMatrix` gained `dayColors` / `dayMissedAlpha`.
- **The drill-down** (`AgendaDayListSheet`) keeps its header, its two
  scopes and its pop guards; the year scope is now `upcoming` /
  `calendarYear` with an `AgendaPeriodNav` under the scope selector, one
  resolve per year, and month mode bounded by `CalendarBounds` so a tile of
  any year opens its month.
- **`CalendarOverviewPage`** (`lib/pages/calendar_overview_page.dart`):
  search field · `CategoryFilterTile` · `SegmentedButton` (Year / Month /
  List) · body. Year mode is twelve tiles with per-day colours and a year
  nav; List mode is the year under month and day headers; Month mode is the
  mini grid with month nav across years and a tapped day narrowing the rows.
  `CalendarOverviewPage.forTesting(openOccurrence:)` is the test seam.
  Strings: `calendarOverview`, `calendarOverviewDesc`,
  `dayListScopeCalendarYear`, `overviewEmptyYear` (en/de/ro);
  `dayListScopeThisYear` became the year nav's this-year tooltip. Settings:
  `calendar_overview_categories`, `calendar_overview_mode` (default `year`),
  read together with the appearance by
  `SettingsService.getCalendarOverviewSettings()`.
- **The card's look** — `_cardLook` in `agenda_list_view.dart`, over the
  new `EventSummaryProvider.colorFor` (the one icon-colour rule).

**Review findings fixed in the same change** (four read-only review passes:
agenda/drill-down, bloc/page, event look, performance):

- `CalendarBloc._onLoad` invalidated the day cache *before* its last await
  — the shape the 2026-09-25 create/update fix removed — so a reload could
  serve pre-reload days; it now invalidates beside the emit. A re-load also
  keeps `selectedDay`/`focusedDay`/`format`/`selectionSource` and bumps
  `membershipRevision`, so a removed holiday or a settings return no longer
  snaps the grid to today and a value-equal store cannot make `Equatable`
  drop the emit (`calendar_load_test.dart`, `calendar_bloc_day_cache_race_test.dart`).
- Six async handlers emitted from a `current` captured before their awaits;
  each now re-reads `state` after the last await. `_onSelectDay` evicts
  cold day-cache entries on a month jump. `_syncGenerations` also drops the
  memos at the date rollover under `hideEnded` and at a ledger change under
  `moneyOnly`.
- The agenda's row memo and rescan triggers never saw `CalendarCategories`,
  `PublicHolidays` or `FastingCalendar` republish — a renamed category kept
  its old label in every row until the next filter change. `didUpdateWidget`
  now re-reads all three generations and the memo key carries the category
  one (`upcoming_agenda_view_test.dart`, "facade changes").
- `perEvent` collapse plus hidden missed occurrences dropped a recurring
  event entirely when its first in-window day was missed;
  `occurrencesInRange(hideMissed:)` skips such occurrences in the collapse
  pass (`event_agenda_test.dart`).
- "Did you mean" chips could outlive the range they were computed for; the
  memo is keyed on the rows. `UpcomingAgendaFilters._decodeDate` no longer
  rolls Feb 31 into March.
- Look consistency: `DaySummaryEntry.stripeAccent` (the row stripe follows
  the bar rule while the avatar follows the tint rule), the alerts hub, the
  templates' avatars and the timeline's all-day chip now share
  `EventSummaryProvider.colorFor`; the look sheet's icon picker highlights
  in the draft accent. Left as is: the OS alarm page and notification tint
  by `colorValue` alone (no `tintIcon` in the payload); the disabled tint
  switch keeps showing the stored value (D14 of the editor redesign).

**Observed, not changed.** In the one-card presentation the panel header
reads "0 entries" beside cards standing for many occurrences — pinned by
`upcoming_agenda_view_test.dart` ("the card is not counted among the
entries") as the 2026-08-23 decision; worth a second look.

**Guards.** `test/utils/agenda_month_store_test.dart`,
`test/widgets/calendar_overview_page_test.dart`, the look cases in
`agenda_rows_test.dart`, the per-day colours in `month_dot_matrix_test.dart`,
year paging and the wider bounds in `agenda_day_list_sheet_test.dart`, the
codec case in `upcoming_agenda_filters_test.dart`.

### Addendum (2026-09-26, later): years as pages, the jump picker, bounded years, marks-only tiles

**The ask.** A date picker inside the year view to reach a date directly;
performance that feels instant; no scrolling through years that hold
nothing ("if an element starts from 2021, we should not scroll 2020"); and
the remaining debt from the four review passes.

**What shipped, on both year surfaces** (the overview page and the
drill-down's calendar-year scope):

- **Years are pages.** `AgendaYearPager` (`lib/widgets/agenda_year_pager.dart`)
  is a `PageView.builder` over the year bounds: swipe between years, or let
  the chevrons and the picker animate the controller (260 ms, ease-out).
  The page count *is* the bounds, so a fling never overshoots into an
  empty decade.
- **The period title is the jump control.** `AgendaPeriodNav` takes
  `onTitleTap`/`titleTooltip`; the title wears a drop-down glyph and opens
  `MonthYearPickerSheet` — the calendar header's own picker — bounded by
  the year bounds (year and list modes) or the whole calendar (month mode).
  A pick lands the pager on its year and **flashes the month's tile**
  (`AgendaYearGrid.highlightMonth`/`highlightToken` → `_TileFlash`: a 1.2 s
  accent ring that also scrolls the tile into view), or month mode on its
  month. Jumps click (`HapticFeedback.selectionClick`) when the app's
  haptic setting is on — read with the overview's own settings and handed
  to the drill-down through the panel and the agenda view.
- **Year bounds come from the events.** `EventAgenda.yearBoundsOf` — over
  `passesEventFilters`, the pre-filter `occurrencesInRange` was already
  applying, now one definition — runs from the earliest year a passing
  event starts in (a retroactive series reaches the calendar's floor, since
  before its start is where it was asked to fire) to the latest year one can
  still fire in (an open-ended series reaches the calendar's ceiling, a
  bounded one its end, pinned dates their last date), always including
  today. Holiday and fasting cards page the whole calendar: they exist
  every year.
- **Marks-only tiles.** `AgendaDayMark` (day, colour, missed) and
  `AgendaMonthTally` are what a year page is built from; `AgendaMonthStore`
  grew a tally tier (`ensureTallies` / `tallyFor` / `cachedTally`) behind an
  optional `AgendaDayMarkResolver`, with a tally derived for free from a
  month whose rows are already cached. `AgendaListView.eventDayMarks` /
  `holidayDayMarks` / `fastingDayMarks` are the converters; the agenda's
  `_markResolverFor` and the overview's `_resolveMarks` run the very same
  scan as the row resolvers, minus the rows. One `_MonthAccumulator` folds
  marks and entries alike, so a bucket and a tally cannot count differently,
  and `AgendaDayListMonth.dayColors` comes out of the same pass.
- **Prewarming.** After a page settles (250 ms), both surfaces resolve the
  neighbouring years' tallies as cache-only work, so the next swipe or
  chevron finds its tiles ready; a fling past the warm years resolves in
  the pager's builder, the one documented exception to "never in build".
  The overview keeps its tiles per year and drops them only when a resolver
  input changes; mode switches cross-fade (150 ms).

**Debt closed in the same change.**

- Search folds survive keystrokes: `EventSearchQuery.maskOfFolded`,
  `AgendaSearchText.forEventCached` (one string per event and locale) and
  `EventAgenda`'s per-event fold cache (template description and row labels,
  keyed on the event and the source string's identity; the debug fold
  counters now count cache misses, and `debugClearFoldCaches` exists for the
  budget tests). A keystroke pause over ten thousand events now costs one
  `contains` per term per candidate, not a normalization of every
  description.
- `saveUpcomingAgendaFilters` writes its thirteen keys in **one transaction**
  (`UserSettingsDao.setValues`, a drift `batch`) — two unawaited saves can
  no longer interleave key by key.
- `AlertPayload.tintIcon` (additive key, absent reads as `true`) and
  `AlertPayload.iconColorValue` carry the in-app icon rule to the alarm page
  and the Android notification's tint and large icon.
- `PublicHolidays.holidayOn` and `FastingCalendar.on` skip the `DateTime.utc`
  allocation when handed a date-only UTC day — which every hot caller does.
- The one-card header now counts what the cards stand for (`30 entries`
  beside a card of thirty occurrences), the custom-range picker seeds the
  same span the preset covers, and the two `unawaited_return_in_try_block`
  warnings in `LabelAppearanceService` are gone: `dart analyze lib` is clean.

**Left as is, on purpose.** Return-to-Upcoming rescans (one scan per mode
switch, a few milliseconds at ten thousand events); the per-day sort inside
the scan (a k-way merge would halve it, not worth the surface); the date
picker's own `DateFormat` construction per build.

**Guards.** Tallies and the tally tier in `agenda_month_store_test.dart` and
`agenda_day_list_index_test.dart`; `yearBoundsOf` and the cross-scan fold
caches in `event_agenda_test.dart` and the two fold-budget suites; the pager,
bounds, prewarming, marks resolver and picker in
`agenda_day_list_sheet_test.dart` and `calendar_overview_page_test.dart`;
the tint flag in `alert_payload_test.dart`; the batched save in
`user_settings_batch_test.dart`.

---

## Addendum (2026-09-26): the skill ledger — narrative moved out of `calendar-events`

On 2026-09-26 the `calendar-events` skill was cut from 14.7k words to a rulebook
(rules, file map, recipes; see `.claude/skills/calendar-events/SKILL.md`). Most of
its narrative paragraphs duplicated the addenda above. The ones below had no
counterpart in this file — some are also told in
`calendar-performance-roadmap-2026-08.md`, `category-scaling-review-fixes.md` and
`COPILOT_CONTEXT.md` — so they are preserved here verbatim, grouped as the skill
had them. Each describes the tree on the day it was written; the rule it carries
is in the skill in one or two lines. Two claims were corrected on the way in: the
editor's scope swap goes through the fork's `loadText` (not `clearHistory()`), and
the general settings page is `SettingsPage`.

### Schema lineage

- Schema lineage (current: **v40**). Latest: **v40** event alerts — `calendar_event_alerts` (up to five per event, one row each: `mode` `notify`/`ring`, **both** offset sets — `offset_minutes` for timed, `days_before` + `day_minute` for all-day, the planner picking by the derived `event.time == null` — plus `sound`, `enabled`, and the five CRDT columns with **no** `DEFAULT ''` on the identity pair, the `calendar_event_skips` rule for a new table), `alert_registrations` (**device-local**: no CRDT block, hard deletes, never exported, never synced — the mirror of what this phone's OS holds, rebuildable by any reconcile, with `day`/`fire_at` as plain epoch-**ms** ints because one is a date-only UTC day and the other a local instant), and `calendar_events.remove_after_alert` (guarded `ALTER TABLE`, no backfill). Additive backup key `eventAlerts` with the standard event-keyed **strand rule** — an absent key alongside a present `calendarEvents` *clears* the table, and here a stranded row does not draw wrong, it rings — plus `removeAfterAlert` riding `calendarEvents`; **no** version bump (7 stays 7), and `alert_registrations` is never in a backup. Three indexes through `DatabaseIndexes.createAlertIndexes`: `idx_calendar_event_alerts_active (event_id) WHERE is_deleted = 0`, `idx_alert_registrations_pending (fire_at) WHERE state = 'pending'`, `idx_alert_registrations_event (event_id)`. See `docs/event-alerts-roadmap.md` → **v39** `notes.label` + `folders.label` (the one optional colour label an item carries; `NOT NULL DEFAULT 0` = `ItemLabel.none`, additive backup key, no index) → **v38** repair step — `_migrateV37ToV38` re-runs the idempotent v37 body and converts/drops a stray `presence_default` column that an intermediate build stamped as 37 on the owner's phone (a correct v37 database passes through untouched; no new column, no backup change) → **v37** assume-absent presence defaults — `calendar_event_absences.status` (`PresenceStatus` `missed`/`present`, `DEFAULT 'missed'`, unknown → missed, never throws) so a live row carries the answer instead of the absence of one, plus `calendar_events.assume_absent` + `assume_absent_from` (nullable date-only UTC, NULL = whole event) and `calendar_event_templates.assume_absent`. Four guarded `ALTER TABLE`s, **no backfill** (every default is what a pre-v37 row already meant), no backup bump, and a **drop-and-recreate** of `idx_calendar_event_absences_active` as `(event_id, day, status) WHERE is_deleted = 0` — the v27 index-swap idiom, because `IF NOT EXISTS` alone strands upgraders on the two-column index and silently costs `getActiveKeys` its covering read; the skip index stayed two columns, so the two delta tables are no longer symmetric. See the hard rule below and the v37 addendum in `docs/calendar-events-feature.md` → **v36** `idx_notes_ltitle` (index-only: the cross-folder wiki-link title lookup; no table, column or backup change) → **v35** `calendar_filter_presets` (saved calendar filters — CRDT-shaped from birth, the whole filter set in one JSON `filters` column, additive backup key `calendarFilterPresets`, no version bump, **no** strand rule; see the hard rule below) → **v34** `calendar_events.show_in_day_rail` → **v33** `calendar_categories.is_hidden` (archive flag — a hidden category leaves `CalendarCategories.visible` but stays in `all` so its events keep their own colour; plain column, no CRDT block; additive backup key `isHidden`, no version bump, absent means visible — see the hard rule below and `docs/category-scaling-roadmap.md`) → **v32** `vocabularies` + `vocabulary_items` (editor autocomplete lists) → **v31** `idx_calendar_event_skips_active` + `idx_calendar_event_absences_active` (partial covering indexes on the delta tables; index-only — no table, column or backup change — created by `DatabaseIndexes.createCalendarDeltaIndexes()`, which is **separate from** `createCalendarIndexes()` because the latter runs inside the v9→v10 migration where neither delta table exists yet) → **v29** `calendar_event_templates` (reusable event presets — CRDT-shaped from birth, additive backup key `eventTemplates`, no version bump, strand rule keyed to *categories*) → **v30** `calendar_event_skips` (cancelled occurrences — additive backup key `eventSkips`, no version bump, standard event-keyed strand rule). Earlier: **v26** `tracks_presence` + `calendar_event_absences`, **v27** `calendar_events` CRDT, **v28** `per_occurrence_descriptions` + occurrence CRDT. **v24** sparse `calendar_event_occurrences` (per-occurrence description overrides — see the hard rules below; additive backup key `eventOccurrences`, **no** version bump, but an absent key alongside a present `calendarEvents` must *clear* the table). v10 calendar tables → v11 `end_date` + time-of-day → v12 `description` → v13 holiday profiles → v14 `note_id` event↔note link → v15 data-driven `calendar_categories` → v16 `color_value`/`tint_icon`/`priority` → v17 `suppressed` holidays → v18 **priority scale inverted** (data-only `p -> 6 - p`; backup version bumped to 7, older backups flip priorities on import) → v19 `retroactive` (additive, default 0 — **no** backup bump; old backups import as forward-only, which is what they were) → v22 **computed holidays** (no column change: deletes seeded built-in rows from `public_holidays`, leaving only custom + suppressed — see the hard rule below) → v23 **yearly counts from zero** (data-only: `count_style` `numbered` → `elapsed` for counting yearly events, repairing v21's flat default) → v20 `count_occurrences` + v21 `count_style` (both additive, defaults 0/`'numbered'`, **no** backup bump — display-only occurrence labels via `RecurrenceRule.elapsedPeriods` + the single `RecurrenceFormatter.countLabel(event, day, l10n)` entry point, never touching `occursOn`: the two styles differ in **exactly one thing, the counting origin**, and the chips say so ("Count from 1" / "Count from 0"): `numbered` = count from 1 ("Day 1", "Week 3" — start day is occurrence one, all sessions of a week share "Week N"); `elapsed` = count from 0 ("0 years", "26 years" — a birth-date anchor yields the age). **Both render on the start day**; both suppress only pre-start retroactive days — keep that symmetry or the chip labels stop being true. The editor default is **frequency-dependent** (`_defaultCountStyleFor`: yearly → `elapsed`, shorter → `numbered`) — counting a yearly event from 1 is off by one against a birthday's reading (born 2000 → 27th occurrence in 2026, but age 26), so never make `numbered` the flat default again; `_countStyleTouched` re-resolves it on frequency change only until the user taps a chip, a saved counting event counts as an explicit choice, and the rows written under the old flat default were repaired by the **v23** data migration (yearly only). The live example renders the first three occurrences, so it must start at 0 for `elapsed` and 1 for `numbered`. the label leads the row subtitle and suffixes the detail sheet's occurrence chips; editor guard mirrors `retroactive`'s — `recurring && _kindSupportsInterval && _countOccurrences` — with style chips + a live three-sample example line; the birthday built-in pre-fills counting with the **elapsed** style alongside the yearly rule). The recurrence **interval** rides inside `rule_payload` JSON with no migration — keep it that way (write only when `> 1`, decode with clamped fallback to `1`; never add an `interval` column).

### Bloc, caches, settings, grid

- `TableCalendar.eventLoader` stays a pure O(1) lookup through `CalendarBloc.eventsForDay` (memoized per-day cache, cap `CalendarCacheLimits.maxDayCacheEntries` 512, past which a miss evicts the oldest day outside the seven-month window; outside the window the candidates come from `EventWindowIndex`, S13). `EventAgenda.occurrencesInRange` narrows every range scan through the same index — recurring events plus the touched months' one-time events, in list order — and `occursOnUtcDay` stays the sole arbiter. Never dispatch events, call services, or expand recurrences inside the loader. If you add a bloc handler that mutates events or the category filter, call `_invalidateDayCache()` **in the same synchronous turn as the emit, after the last await** — `eventsForDay` reads `state`, so a grid rebuild inside an await between the invalidation and the emit re-warms the cache from the old list and the emit then serves stale days (the create/update fix of 2026-09-25); never invalidate from day/focus/format handlers. **Holidays are the exception no handler can see**: `WorkdaysRecurrence` and `PublicHolidaysOnlyRecurrence` read `PublicHolidays.isHoliday` from inside `occursOn`, and `PublicHolidayService` publishes straight into the static facade, so backup restore and a database switch change membership with nothing dispatched. `PublicHolidays.revision` (bumped in **both** `configure` and `resetCache`, mirroring `EventSkips`) is folded in as a **generation** by `_syncHolidayGeneration()`, called at the top of `eventsForDay` *and* `monthNetFor` — the latter also calls `occursOn`, so it must not rely on the former running first. A generation, never a cache key: the point is to drop the cache, not grow it.

- **The eight calendar services are constructed lazily, not at app start.** `PublicHolidayService`, `CategoryService`, `CalendarEventService`, `EventOccurrenceService`, `EventPresenceService`, `EventSkipService`, `EventTemplateService` and `EventAlertService` (v40) are **not** in `injection.dart` — resolve them with `await X.getInstance()`, never `GetIt.I<>` (GetIt holds the *object*, so after a database switch it hands back one bound to the closed database; `getInstance()` is self-healing). `CalendarBloc._onLoad` resolves all eight through one `Future.wait` — each wrapped so a single failure cannot reject the batch — and **never emits `CalendarPageLoaded` before they resolve**. That invariant is the safety argument for the whole arrangement: the facades are read synchronously from render paths and from `occursOn`, and an unconfigured read is *silent* — cancelled occurrences reappear, every category goes grey, and `PublicHolidays` falls back to fixed dates, which changes **which days a `Workdays` event occurs on**. A new surface that reads any facade must either live under `CalendarPageLoaded` or await the owning service itself. Anything outside the body builder needs its own guard (the FAB is inert while `selectedDay` is null for exactly this reason). `CalendarPageLoading` exists but is **deliberately never emitted** — `Initial` already renders the spinner, and emitting it on a re-load would flash one over a populated calendar.

- **`CalendarEventService.externalRevision` is bumped in exactly two places** — the end of `importData()` and `reset()` — because a backup restore and a database switch are the only mutations no dispatch can observe. Never bump it from `upsert`/`deleteById`/`deleteAll`/`reload`; the bloc drives those and already emits. `CalendarBloc.isStale` compares it, `_CalendarViewState` re-dispatches on `didChangeDependencies`/`didPopNext` via the existing `AppNavigator.routeObserver`, and `_openSettings` dispatches **unconditionally** because a category delete reassigns events behind the cache without bumping anything. `RouteObserver<PageRoute>` never fires for the sheets (`PopupRoute`), which is what keeps a sheet dismissal from triggering a reload.

- **`_didInitialLoad` guards the reload, and the guard is "first load only", not "cache is warm."** After lazy registration the first `_onLoad` *is* the first read, so `reload()` there would read `calendar_events` twice; every later dispatch must still re-read.

- **Batch note content through `NoteRepository.loadContentForNotes`**, never a loop — the money ledger's fan-out runs on every event create and edit, not just on load. In its result **an absent key means "unreadable" and `''` means "no content"**: a note whose chunks fail to decode is dropped so callers can skip it rather than fold `''` and claim a balance of zero. Never paper over a missing key with `?? ''`.

- **The grid and the day panel subscribe separately.** `CalendarPageLoaded.sameGridInputs` drives the grid's `buildWhen` and is every prop **except** `occurrenceRevision`. It is *not* "everything except the overlay revision": `DayBarsResolver` and `CellTintResolver` both read `EventPresence.isMissed`, so presence is a grid input, which is why **`presenceRevision`** exists and is bumped by the presence handler (`SetOccurrencePresence`, one since v37) *alongside* `occurrenceRevision` (additive — no existing consumer's semantics changed). A **presence default** is the exception that proves it: flipping `assumeAbsent` bumps neither counter and reaches the grid purely through `allEvents` identity, so never value-compare that list. Descriptions bump `occurrenceRevision` only; no grid surface reads `OccurrenceDescriptions`. A new presence write path that forgets the bump ships a permanently stale marker — `test/bloc/calendar_grid_rebuild_test.dart` is the guard. `sameGridInputs` compares `allEvents`/`filters` by **identity**, which is sound only because every handler that changes either builds a fresh instance: it may over-rebuild, never under-rebuild.

- **Narrowing a `buildWhen` makes a captured state stale.** The app-bar filter icon, the export menu and the FAB each have one now, so their callbacks read `context.read<CalendarBloc>().state` at press time — the filter button's `buildWhen` watches only the count, so a set swapped for another of the same size would reach the sheet stale (until 2026-09-26 the sheet also needed `format`, which now lives in the title's view menu).

- **`CalendarPage._loadSettings` is one statement**, via `SettingsService.getCalendarPageSettings()` (previously 16-18 sequential single-row reads, 11 inside `getCalendarAppearance` alone). Every setting has a pure decoder taking the raw stored string, shared by the single-row getter and the bulk path so the two cannot drift — add new calendar settings the same way, and add the key to `_calendarAppearanceKeys` / `_calendarPageKeys`. **Use `UserSettingsDao.getValuesFor(keys)`, never `getAllSettings()`**: `user_settings` also holds a `note_position_<id>` row per note, so a full-table read scales with the note count (measured 56 ms vs 2 ms at 10k notes) on the one path that runs before the first frame. `UserSettings.value` is non-nullable, so `map[key] == null` **is** "row absent" and `containsKey` is unnecessary; but the absent-vs-empty distinction still lives in the decoders for `getFastingSchedule` *and* `getFastingAppearance`.

- **Outside-month days are faded through colours, not `Opacity`** — with one deliberate exception. `CalendarDayCell._fade` and `CalendarDayBars.opacity` **multiply** alpha (tint colours already carry their own) against the shared `CalendarDayCell.outsideAlpha`. `_onAccent` must keep estimating brightness on the **un-faded** accent or the day number inverts on a pale one. **The `isSelected || filledToday` branch keeps a composite `Opacity`**: the number is painted on top of an opaque chip, and fading the two independently destroys their contrast and washes the digit out. Every other branch paints on transparency, where per-colour alpha and `Opacity` are equivalent — never reintroduce a whole-cell wrapper there, it allocated an offscreen layer per outside day, twice per cell.

- **Marker contrast is a ratio, never a luminance delta (fixed 2026-08-23).** `CalendarDayBars` outlines a marker whose contrast against `colorScheme.surface` falls below `_minContrastRatio` (1.6:1, WCAG `(L+0.05)/(L'+0.05)`, matching `MarkdownColorPalette._contrastRatio`). It previously compared raw luminance *deltas* against a 0.22 threshold, which means opposite things at the two ends of the scale — against white (lum 0.948) a 0.09 gap is an invisible 1.05:1, against a near-black surface (lum 0.007) the same gap is a readable 2.06:1 — so, tuned on white, it outlined **six of the twelve** built-in marker colours in dark mode and none in light, exactly backwards from the pale-colour case it exists for. The stroke is **1px `strokeAlignCenter`**, never the old `width: 0.5` inset: half a logical pixel is half a *device* pixel at dpr 1.0 (desktop), which paints as a grey smear rather than a line, and an inset border ate a third of a 3px bar's fill; centred keeps the fill and its 0.5px overhang per side still fits the 1.5px inter-bar gap, so `stripHeight` is unchanged. `computeLuminance()` is memoized per colour (bounded 64, cleared wholesale) because the grid asks for one per marker per cell on every rebuild — the same "static probes only" rule the 42-cell path lives under.

- The `CalendarRecurrence` enum and `event.recurrence` field are gone — always use `event.rule` (sealed `RecurrenceRule`).

### Categories, filters, holidays, dates

- **`CalendarIcons` has one source, `groups`.** Entries are `CalendarIconEntry(key, icon, keywords)`; the lookup map, the key→group map and a prebuilt folded search index are derived from it once on first touch, so `forKey` stays O(1) on render paths and search is `contains` over prebuilt strings (`matchesSettingsQuery(..., preFolded: true)`). Icon **keywords are English, in code, unlocalized** — a documented exception, since they are match-only and per-locale reach comes from the localized group labels (`CalendarIcons.groupLabel`). **Icon keys are persisted in four places: additive only** — to retire an icon drop it from `groups` but keep the key resolvable. One ranking function, `lib/utils/category_search.dart`, serves every searchable category list: membership by `matchesSettingsQuery`, order by `FuzzyRank`, icon-only hits demoted a band below name hits, sorted explicitly on `(band, sortOrder, id)` because `List.sort` is not stable in Dart. Whole-page category data is single-statement — `CalendarEventDao.countByCategory()` is one `GROUP BY`, guarded by `query_count_test`. **`CalendarCategoriesPage` is service-direct and owns the nearest enclosing `Scrollable`** (`Column` + `Expanded(ReorderableListView.builder)`) — a `shrinkWrap` list inside an outer scroll view silently kills edge auto-scroll past the fold. **Reorder and filtering are mutually exclusive** (plain `ListView`, handle greyed in place), and an **empty query renders the local order directly, never through `rankCategories`** — its `sortOrder` tiebreak still holds pre-drag values until the optimistic write lands. Long-drag escapes are *Move to top* and *Sort A–Z*, both one `reorder()`. Counts come from **`CalendarEventService.countByCategory()`**, not `CategoryService` — counting events is the event domain's job. Menu-fired mutations are unawaited, so each goes through the page's one `_guarded` catch-then-reconcile wrapper. The reorder chrome (`ReorderHandle` / `reorderDragProxy` / `ReorderLockedHint`) is shared from `lib/widgets/settings_reorder.dart` with both `markdown_settings_page.dart` lists — extend it there, never re-copy it into a third page. `IconPickerSheet` searches on the same grammar (prebuilt index + `FuzzyRank`, group labels folded once per open), over **216 entries in 24 groups**. **`IconGroupId` is exactly the groups `groups` declares** (a value with no entries is a heading `groupIdOf` can never return; a test enforces it), so **"Recently used" is a picker section, not a group** — last 12 keys, newest first, CSV under `SettingsKeys.recentIconKeys` via `SettingsService.getRecentIconKeys`/`recordRecentIconKey`, unknown keys dropped on read, hidden while a query is active. Every tile needs its `Tooltip` (the key with underscores as spaces) or the sheet is hundreds of unnamed buttons. **Letters and digits (`letter_a`…`letter_z`, `digit_0`…`digit_9`) are ordinary entries whose `IconData` names no font family** — that is what paints the character in the ambient font *and* what keeps them out of `--tree-shake-icons`; never give one a `fontFamily`, and re-run a **release** build if the mechanism is touched, because the failure it guards is release-only. **`CalendarIcons.isExactTerm(key, foldedTerm)` outranks every `FuzzyRank` tier**: `FuzzyRank` scores a prefix of the whole search text, so without it no one-character query can ever reach a letter glyph. **`CategoryPickerSheet` is the one choosing surface**, in two arities mirroring the date sheet — `pickSingle(selectedId:) → String?`, `pickMulti(selected:) → Set<String>?` — both over `visiblePlus(initialSelection)` (the *opening* selection, never the live one, or un-ticking an archived row deletes it from the list under the finger that un-ticked it), both searchable through `rankCategories` above the 12-row threshold, **never autofocused**, with an empty state that creates what was typed (`CategoryEditorSheet.show(initialName:)`). The editor's duplicate warning is **soft and never blocks Save**, and scans `all` so it can say a match is hidden. `pickMulti` is **semantics-free**: `UpcomingAgendaFilters.categoryIds` is an allowlist (empty = all), `CalendarFilterSheet._hidden` a denylist (empty = show all), and the caller inverts. Above the same threshold both filter sheets rendered the shared **`CategoryFilterTile`** instead of a chip per category and kept chips below it (since 2026-09-27 both filter sheets are one picker row whatever the count — the Filters sheet since its redesign, the agenda sheet since Tier 1 — and only the overview page still renders the tile, until Tier 4); **never re-add a chip row for the selection under the tile**, and **`CalendarFilterSheet`'s two header resets are deliberately asymmetric** — Clear all *unions* the visible ids in (hiding everything must not accidentally un-hide an archived denial), Select all *empties* the denylist outright (showing everything is exactly what it says, and an archived category's events already render in their own colour). The hazard is one-directional; do not "fix" it into symmetry. Making Select all subtract only the visible ids strands an archived denial — `_hidden` never empties, the `allSelected` (`_hidden.isEmpty`) toggle never flips, and the button becomes a permanent no-op. **Each caller owns both halves of its own inversion**: the agenda seeds the sub-sheet with every offered id when `categoryIds` is empty (empty already means "all" and the tile says so) and collapses an all-offered result back to `{}` rather than freezing today's catalog into a list that silently excludes every category created later. Both searchable surfaces keep the search field open while a query is live (`_isFiltering || length > threshold`) — a delete or a de-select can drop the set under the threshold, and retracting the field would strand the list filtered. `UpcomingAgendaView`'s label map is `visiblePlus(filters.categoryIds)`, and the kept set is part of its memo key.

- **The calendar grid filter is `CalendarGridFilters` (2026-09-01), fifteen fields in one value object** on `CalendarPageLoaded.filters`, dispatched as `ChangeCalendarFilters` (`ChangeHiddenCategories` is gone) and **persisted** as one JSON blob under `SettingsKeys.calendarGridFilters`. Three kinds of field, and the difference is the whole design: **event-level** narrowing (`hiddenCategoryIds` denylist / `priorities` **empty = every priority** / `eventType` — the agenda's own `AgendaEventType`, never a second enum / `timing` / `trackedOnly` = `EventPresence.appliesTo`, not the bare flag / `linkedNotesOnly` / `moneyOnly` / `withDescriptionOnly` / `countedOnly` / `hideEnded`), applied by `CalendarBloc._visibleEvents` **once per change** over `CalendarGridFilters.apply` so both `_dayCache` and the window partition are built from the narrowed list and an active filter makes the 42-cell path *cheaper*; **occurrence-level** (`missedOnly` alone, via `allowsOccurrence`), which needs the day and therefore runs inside `eventsForDay` — gated on `hasOccurrenceAxis` so the common case keeps its plain `occursOnUtcDay` loop, re-tested in `monthNetFor`, and **the reason the presence handler calls `_invalidateIfPresenceIsMembership`**: presence is a painting concern until this axis makes it a membership one, so it invalidates *only while the axis is active* (a future day-dependent axis must extend `hasOccurrenceAxis` or it ships a stale grid); and **layers** (`showHolidays`/`showFasting`/`showMoney`, default on) which are not event filters at all but **compose the provider lists** of `DayBarsResolver.defaults`, `DaySummaryResolver.defaults` and `CellTintResolver.defaults`, so an annotation off the grid is off the day panel too (fasting also takes the day rail's base band — the band *is* the runner-up wash). **Composition is not the whole story**: the `strong` fasting style paints the day *number*, which reaches `CalendarDayCell` through `_buildDayCell`'s own `cellStyleForUtcDay` lookup rather than a provider, so that lookup is gated on `showFasting` too — any future annotation reaching a cell outside the resolver chain needs the same. `showMoney` also zeroes `monthNetFor`, since the header total is the sum of exactly what the cells show. `panelShowsAll` **widens**: `CalendarBottomPanel._panelEvents` swaps `eventsForDay` for `allEventsForDay` (its own memo, delegating outright when nothing is filtered, and deliberately *not* going through the partition — one day is not worth thrashing its single slot), and both panel modes call it or the timeline and the day list disagree about the same day. It is excluded from `activeCount`, gets no chip, and survives `cleared()`. Still **render-time only** — nothing reaches `occursOn`, so a filtered event still occurs, exports and counts; `apply` returns **the same list instance** when no event-level axis is active, which is what keeps every `identical` guard downstream unchanged; the memo key is `(allEvents, filters, todayUtc)` because `hideEnded` reads the wall clock and **nothing dispatches at midnight** — the date joins the key only while that axis is on, so the common case pays neither a clock read nor a rollover rebuild; `_invalidateDayCache()` drops all five memos and `_onChangeCalendarFilters` **value-compares** first (the sheet returns a fresh instance on every Apply) while recording `_filters` **before** the loaded-state guard — the bloc field is what makes a restore that beats the first load land, and what stops `_onLoad`'s fresh `CalendarPageLoaded` from clearing the filter on a backup restore or database switch. `CalendarPage._loadSettings` restores **once** (`_filtersRestored`) because it also runs on every settings return, and `_applyFilters` is the one funnel that dispatches *and* writes. The agenda inherits **only** `filters.hiddenCategoryIds`. UI: `CalendarFilterSheet` (draft-and-Apply; **Categories first** → Priority → Repeat → Time of day → Only show → Show → the panel switch — the View range section left for the title's view menu on 2026-09-26), a `Badge.count` over `activeCount`, and `CalendarFilterChips` — one removable chip per active axis above the grid, labelled through `CalendarFilterSheet`'s statics, with a layer chip reading `"Without {layer}"` because a chip wearing the layer's bare name says the opposite of what it means.

- Never mutate `public_holidays` outside `PublicHolidayService` — the static `PublicHolidays` state is only republished by `_load()`; direct DAO writes desync the sync facade.

- Date normalization anywhere in calendar code: `DateTime.utc(y, m, d)` to match `CalendarEvent.occursOn`. All occurrence math is O(1) modular arithmetic on date-only UTC — no per-day allocation, no DST-sensitive math. **Hot callers that already hold a normalized day call `occursOnUtcDay` (cached `startDateUtc`/`endDateUtc`, no re-normalization); `occursOn` is the normalizing public wrapper.** `EventSkips.isSkipped` and `EventPresence.isMissed` **require** a date-only UTC day (debug-asserted, allocation-free) — never hand them a raw `DateTime`. **`EventPresence.isMissed(CalendarEvent event, DateTime dayUtc)` is the one entry point for "was this occurrence missed", and since v37 it answers in two steps**: an explicit `calendar_event_absences` row wins outright in *both* directions (a `present` mark beats an assume-absent event, a `missed` mark beats an assume-present one), and only with no mark does it fall through to the event's own default, `CalendarEvent.assumesAbsentOn(day)` = `assumeAbsent && (assumeAbsentFromUtc == null || !day.isBefore(from))`. It takes the **event**, not an id, precisely because of that fallback — all nine read sites already held one. Neither half may read the wall clock: an unconfirmed *future* day of an assume-absent event is missed exactly like a past one, which is what keeps every read path free of a clock and of a midnight rollover. Converting an event **never** rewrites mark rows, flipping the default bumps neither revision (it rides `allEvents` identity), and under `CalendarMissedDisplay.hidden` an unconfirmed assume-absent event vanishes everywhere except the day panel — that exemption is load-bearing, never "clean it up". The `CalendarEvent` constructor is **non-`const`** (the cached UTC fields are `late final`); do not re-add `const`.

### Add button, alerts hub, navigation, l10n

- **The add button is `CalendarAddFab`, and scroll content clears it rather than the button hiding.** `AppSpacing.fabClearance` (88 = 56 button + 16 Scaffold margin + 16 gap) is added to the bottom padding of **every** panel-mode scrollable (agenda / day panel / timeline) — a new panel mode must do the same, or its last row's trailing actions sit under the FAB and cannot be tapped (the 2026-08-23 report). Collapsing on scroll alone is not a fix: it only moves the problem to the moment the user stops. The button is **extended and day-aware** because it targets `selectedDay`, not today — the label (`AgendaListView.shortDayLabel`: Today / Tomorrow / "Aug 23") is the only thing on screen saying where a new event lands; it renders **collapsed and disabled** while `selectedDay` is null. Colour is **per theme** through the pure `calendarAddFabColors`: light is filled (`appearance.accentOr(colorScheme.primary)`, glyph by `ThemeData.estimateBrightnessForColor` — the `CalendarDayCell._onAccent` guard, because a user-picked accent makes `onPrimary` wrong), dark is the container tone (`primaryContainer` pair for the theme accent; a custom accent's own hue: 0.90 glyph over the lightest of 0.32 / 0.28 / 0.24 that clears 4.5:1 — luminous hues like teal step down, purple stays up). Elevation is `CalendarAddFab.elevation` = 2 in every state, never Material's 6. The bottom panel paints `SurfaceRoles.pageGround` and its cards `rowGroup` (both `DaySummaryPanel` and `_AgendaCard`); the app bar pins `backgroundColor: surface` + `scrolledUnderElevation: 0` (the scrolled-under band is a colour state, so the pinned colour is what removes it). The collapse rides a **`ValueNotifier` on `_CalendarViewState`, never `setState`**: a page-level rebuild per scroll tick would dirty the 42-cell grid and the whole panel, defeating `sameGridInputs`/`samePanelInputs`. The page's `NotificationListener<Notification>` delegates to the pure `fabExtendedFor`, which **reads where the content is, never the finger** (2026-09-14): collapse when a `ScrollUpdateNotification` moves content down past `fabTopSlack`, extend when it moves back up or sits at the top, extend on a `ScrollMetricsNotification` at the top (fresh list) and on overscroll past the top, ignore everything else — `UserScrollNotification` is **not** an input (the old `idle → extend` mapping is what made the button flicker and get stuck as a bare `+`). Resets to extended: `selectedDay` change, `didPopNext`, panel expand toggle. It **ignores horizontal scrollables** — the agenda's summary-chip row, the timeline's hour track and the month pager. Long press = `_quickAddFromTemplate` for the same day (manual-trigger `Tooltip` outside a `GestureDetector`, never the FAB's own `tooltip:`). `DevOptions.showAddButtonTrace` captions the button with the last decision.

- **The Alerts hub (`lib/pages/alerts_page.dart`) owns no data.** It lists `AlertScheduler.hubEntries()` (pending registrations + each disabled alert's next planned fire), writes only through the app-wide `CalendarBloc` (`ToggleEventAlert` → the editor's `AlertWriter` with one `enabled` flipped → `reconcileEvent` → `occurrenceRevision` bump; `DeleteCalendarEvent` for the A3 long-press cancel), and builds its body only under `CalendarPageLoaded` so the facades its rows read are configured. It re-reads on a bloc emit and on `AlertScheduler.registryRevision`; never poll, and never add an alert-creation affordance there — an alert is a property of an event.

- Navigation: `AppNavigator.toCalendar` stays a normal `push` (previous page remains on the stack). Calendar options live on `CalendarSettingsPage` (the last row of the calendar's ⋮ menu since the 2026-09-26 header; it was a gear in the app bar), never on the general `SettingsPage` (then `ControlsSettingsPage`). The calendar and the overview switch through the title's view menu and `AppNavigator.returnOrPush` — see the header addendum below.

- No generic `AppLocalizations.byKey` — pick localized strings via sealed `switch` on the enum/rule type.

### Agenda, detail sheet, appearance

- **The agenda re-reads the facades on every rebuild (2026-09-26).** A renamed or recoloured category, a holiday profile or a fasting schedule change reaches the panel only as a rebuild — the bloc's reload used to emit a value-equal state that `Equatable` dropped — so `UpcomingAgendaView.didUpdateWidget` runs `_refreshSearchCatalog()` (category revision + locale + the allowlist) and `_annotationsMoved()` (`PublicHolidays.revision`, `FastingCalendar.revision`) and rescans on either, and `_rowsFor`'s memo key carries `CalendarCategories.revision`. The "did you mean" memo is keyed on the rows it accompanies. **The collapse pass honours hidden presence**: `occurrencesInRange(hideMissed:)` skips a missed occurrence in both the tally and the first-seen choice, so a `perEvent` row never vanishes because its first day was missed; the view passes `missedDisplay == hidden`, and that pairing is the one case a presence tick (`occurrenceRevision`) or the display setting rescans for. `UpcomingAgendaFilters._decodeDate` rejects a day the month does not have (Feb 31 no longer rolls into March).

- **Checkbox toggling is gated on unambiguous meaning.** In the editor sheet it is free (persisted on Save). In the read-only `EventDetailSheet` it needs either `event.rule is OneTimeRecurrence` (the tick edits the event) or per-occurrence descriptions on (the tick materialises `widget.day` and leaves every other day alone). With the setting off, a repeating event still keeps inert boxes — one shared string would read as ticked on every occurrence. Shared-scope toggles coalesce into one `UpdateCalendarEvent` (600 ms; flushed on close, before routing to edit, and in `dispose`); per-occurrence toggles go through `onOccurrenceChanged`, which is **deliberately a separate callback** — `onEventChanged` feeds `initialEvent` into the editor, so routing a day's text through it would hand the editor a template field holding one occurrence's text. Render and rewrite the **same trimmed string** — the builder reports absolute source offsets. `SimpleMarkdownPreview.onCheckboxTap` must stay null on read-only surfaces or they start allocating recognizers.

- `CalendarAppearance` and the colour palette are **passed down from `CalendarPage`** (page → editor sheet → picker; page → bottom panel → rows), never re-read in the leaf. Resolving `getCalendarAppearance()` after first frame visibly re-lays-out the grid; the page also already refreshes both on settings return, so a leaf-local load would go stale. (It is **one** statement over 11 keys since the bulk-read change — it was eleven sequential reads before, never the "seven" older comments claimed.)

- `CalendarAppearance` (`lib/models/calendar_appearance.dart`) bundles every look & feel option: `CalendarTodayStyle` (tonal/ring/filled), `CalendarMarkerStyle` (bars/dots), `CalendarWeekStart` (monday/saturday/sunday), optional accent ARGB (`null` = theme primary via `accentOr`), `highlightWeekends`, `showWeekNumbers`, `maxDayBars`, `showRecurrenceLabels` (default on; off drops the repeat-pattern segment from day-panel/agenda row subtitles — threads page → bottom panel → `EventSummaryProvider`/`AgendaListView`, count labels and times unaffected). Loaded via `SettingsService.getCalendarAppearance()`; enums parse with forward-compatible fallbacks (`fromName`).

- Day cells are rendered by `CalendarDayCell` (`lib/widgets/calendar_day_cell.dart`): the day number lives in a fixed 34px chip anchored to the **top** of the cell; markers own the bottom strip. The page computes `rowHeight` from `CalendarDayCell.chipZoneHeight + CalendarDayBars.stripHeight(maxBars, style)` so highlights and markers can never overlap — never revert to table_calendar's default whole-cell decorations.

- `CalendarDayBars` renders both marker styles; new marker styles must extend it and `stripHeight`. Week-start labels come from `intl` weekday names anchored on 2024-01-01 (Monday) + `toBeginningOfSentenceCase` — no ARB weekday matrix.

- The settings page hosts a live `_AppearancePreview` built from the same `CalendarDayCell`/`CalendarDayBars` widgets the grid uses — keep it that way so the preview can't drift from reality.

### Drill-down rows and the overview page

- [lib/widgets/agenda_day_list_rows.dart](../lib/widgets/agenda_day_list_rows.dart) (`AgendaDayListRow` / `buildAgendaDayListRows` / `AgendaDayListRowView` / `agendaDayListCountLabel`), [lib/widgets/agenda_period_nav.dart](../lib/widgets/agenda_period_nav.dart) (`AgendaPeriodNav`: chevron | title + count | today slot | chevron, one row for months and years), [lib/widgets/agenda_month_grid.dart](../lib/widgets/agenda_month_grid.dart) (`AgendaMonthGrid`, the mini `TableCalendar` over cache-only `hasEntry`/`barsFor`, plus `maxBarsFor`/`rowHeightFor`) and [lib/widgets/agenda_year_grid.dart](../lib/widgets/agenda_year_grid.dart) (`AgendaYearTile.ofWindow` / `.ofMonth(perDayColors:)` + `AgendaYearGrid`) — the drill-down's three bodies, extracted 2026-09-26 so the sheet and the overview page render one piece of code. `MonthDotMatrix.dayColors` (index `day − 1`, missed days faded through `dayMissedAlpha`) is what lets a tile of several categories paint every day in its **top entry's** colour; the sheet passes none and keeps the card colour.

- [lib/pages/calendar_overview_page.dart](../lib/pages/calendar_overview_page.dart) — **the calendar overview (2026-09-26)**: the drill-down's Year / Month / List presentations standalone, over whole calendar years paged with `AgendaPeriodNav` (bounded by `CalendarBounds`), a category **allowlist** (`CategoryFilterTile` → `CategoryPickerSheet.pickMulti`, empty = all, the agenda's inversion rule) and a debounced search (`EventSearchQuery`). Reached from the drawer (`SemanticsIds.drawerCalendarOverview`) and the calendar app bar (`SemanticsIds.calendarOverviewOpen`) via `AppNavigator.toCalendarOverview`; `NavDestinationKind.calendarOverview` restores it. **It owns no data**: events come from the app-wide `CalendarBloc` (adopted from `state` in `didChangeDependencies`, re-adopted through a `BlocListener` on `allEvents` identity and the three revisions, spinner until `CalendarPageLoaded`), every resolver input funnels through `_rebuild` (a fresh `AgendaMonthStore`, resolved for the shown presentation), and every row tap leads back to the calendar through `AppNavigator.toCalendarOccurrence` (the alerts hub's rule) — no editor, no detail sheet, no pencils (`AgendaListView.eventDayEntries` takes a nullable `onEditEvent` and stamps `AgendaDayListEntry.eventId` for exactly this). Persisted: the allowlist (`calendar_overview_categories`) and the mode (`calendar_overview_mode`, default `year`) through `SettingsService.getCalendarOverviewSettings()` (one bulk read with the appearance); the year and the search are session-only. It ignores the grid's `CalendarGridFilters` on purpose — its own allowlist is the control. `test/widgets/calendar_overview_page_test.dart` drives it through `CalendarOverviewPage.forTesting(openOccurrence:)`.

## Addendum (2026-09-26, later): the event detail sheet in the editor's language

Design record: [`event-detail-sheet-redesign-roadmap.md`](event-detail-sheet-redesign-roadmap.md)
(decisions E1–E15; the owner approved the argued proposal whole and delegated
its three lettered questions, so the recommended option stands on each).
Design source: the canvas "Event editor layout", page **Detail sheet**, the
D boards.

**Why.** The editor was redesigned the day before, and the detail sheet — the
surface the editor is reached *from* and reopened *to* on every trip through
`_detailSheetLoop` — still wore everything that redesign retired: Flutter's
48 dp drag band on a 16 dp-radius plain surface, a centred title with a
filled Edit, loose `_InfoRow` icon-and-text lines with no groups, an
`OutlinedButton`, two `TextButton.icon`s, a tonal card for the description
and Material `Chip`s for dates and next occurrences, with the description —
the thing the sheet exists to show — below eight fact rows and three buttons.

**The sheet.** `EventDetailSheet` is the editor's **read-only twin**: the
sub-sheet shape (`useSafeArea`, as tall as its content, clamped at
`FormMetrics.sheetHeightFactor`, the route's own drag, no discard guard
because a pending tick is flushed on every exit), `close · Event ·
FormHeaderTextButton(Edit)` with the header's scroll hairline, then the
editor's groups in the editor's order with the editor's glyphs, under **the
read rule** — a row exists only while it carries a fact, a group with no rows
is absent, the capture group and WHEN always exist:

- the capture group: a title row that is the day-panel row's twin
  (`EventAvatar`, the title at `FormMetrics.titleFontSize` so Edit and Back
  never resize it, the category as its caption) and the editor's description
  cell read back — `SimpleMarkdownPreview(scrollable: false)` in the cell's
  geometry, the pencil where the editor's expand button sits, an empty cell
  one target for the quick edit, the inert-box caption inside the cell;
- WHEN: Date (the opened occurrence with the count label); for a pinned set
  **one bundled Dates row** through `CalendarDatePickerSheet.datesValue` (the
  editor's `_datesValue` moved next to `summaryLabel` so both read one
  grammar) opening the Dates sheet's list, and Add date for any event with
  `explicitDates`; Time as one row (`EventTimeFormatter.formatRangeOfContext`
  — the device's 12h/24h, as the alert rows and the editor's Starts / Ends
  read it — plus the duration, or All day); Repeat with the editor's
  exact value, "until" included; Start date only when it differs from the
  opened day; Next occurrence with a `then …` caption of the following three,
  scanning from the day **after** the opened occurrence (today for a past
  one);
- OCCURRENCES (recurring and pinned only): the presence chip pair on a
  labelled `FormChipRow` with the two adherence lines as its caption, Skip
  this day as an action row;
- ALERTS: one row per alert — the kind, then the registry's next fire once
  it answers — tapping opens the editor; `removeAfterAlert` as a label-only
  fact row;
- DETAILS: Priority only when non-default; Linked note with the note's title
  through the page's `resolveNoteTitle` callback (the sheet never touches a
  repository, so a widget test needs no service locator), with the editor's
  three states (empty while loading, the title, "Not found" in `error` with
  `eventLinkedNoteMissing` as the semantics label).

`EventDetailAction`, every callback and `_detailSheetLoop`'s switch are
unchanged; `_close` stays the single exit. Ids: `event-detail-description`
/ `-present` / `-missed` / `-skip` / `-add-date` / `-dates` / `-note` beside
the existing `-edit` / `-close`. Keys: four retired
(`eventDetailsNextOccurrences`, `eventDetailsNoDescription`,
`eventDetailsSeriesStart`, `eventDetailsAllDates`), four added (`eventTime`,
`eventDetailsNext`, `eventDetailsThen`, `eventPresence`).

**Primitives that came with it** (`form_rows.dart`, `form_metrics.dart`):
`FormHeaderTextButton` (replacing the three hand-rolled Done / Edit buttons
of the Repeat sheet, the Icon & color sheet and this one),
`FormPickerRow.caption`, `FormChipRow(glyph:, label:)`,
`FormChip.identifier`, a `MergeSemantics` on every id-less picker row (one
announcement per row), `FormSheetHeader` capping its trailing slot at
`FormMetrics.headerActionMaxShare` with the label ellipsizing past it, and
the numbers a second surface now reads — `sheetHeightFactor` (the editor's
fixed height and every sub-sheet's clamp), `headerAction*`, `title*`,
`description*`, `rowCaptionBottomPadding` — which the editor and both
sub-sheets were pointed at in the same change (a rename, no behaviour
change; their suites ran unmodified).

**Deviations from the record, and why.**
- A pinned set never gets per-date rows (E7a): the editor's exist for their
  ✕; a reader has nothing to do per date. The Date row for the opened day
  sits above the bundled row at two dates and at three hundred.
- The row reads "Next occurrence", not the board's "Next" (E7b): German has
  no one-word form that reads as a row label.
- The description cell's lines are 23.25 px, not the editor's 22: the shared
  `LineBasedMarkdownBuilder` pins `MarkdownConstants.lineHeight` (1.55) in
  every span style it emits, and nothing lets a caller ask for 22 / 15. The
  editor's own preview toggle has the same difference. A `lineHeight` on
  `LineMarkdownStyle` threaded through the ten span styles is the fix, and
  it belongs to the markdown engine, not to this sheet — deferred (E6 stands
  amended by the record's status). Nothing moves in place: the two cells sit
  on two different routes.
- The next-occurrence scan starts the day **after** the opened occurrence.
  Found on the device pass: opened on today's occurrence, the record's
  from-today scan made the Date row and the Next occurrence row say the same
  day. `_maxOccurrences` is 4 (the next plus the caption's three).
- The header caps its trailing action at 60 % of its width. Found by the new
  suite's German-at-2.0-on-360 case: a 28 px "Bearbeiten" beside a 48 dp
  close button overflowed the row by 9 px under the test font; the cap and
  a one-line ellipsis make the header unable to overflow at any scale, and
  the editor's Save label carries the same ellipsis.

**Device pass (2026-09-26).** iOS simulator (iPhone 17 Pro Max, iOS 26.2):
`qa run --fresh --seed tool/qa/fixtures/calendar.json`, `qa flows calendar`
eight of eight green including the new `07_detail.txt`; the D boards matched
the device for the weekly session (the hero), the one-time event (a short
sheet with the month grid behind it), the pinned set and the birthday; the
five-alert walk read its values under their labels and scrolled inside the
0.92 clamp; Missed and Present wrote and the adherence lines moved; the
barrier, a downward drag on the handle and the system back gesture all
popped `null`; the sheet's top edge measured identical before and after the
async facts arrived; the dark / German / text-scale-2.0 matrix showed values
under labels, the chips under their label, nothing clipped; `qa errors`
clean. Android emulator (`Medium_Phone_API_36.1`, API 36, through the agent
layer): the same eight flows green, the hero and the settled matrix matched
iOS. Android's error buffer held five debug-only
`RenderSliverFixedExtentBoxAdaptor.computeMaxScrollOffset` precision
assertions from a horizontal `SliverFillViewport` at page 1520 — the month
pager of `table_calendar` over the 1900–2100 bounds at the emulator's
fractional 411.43 dp width — raised while the flows drove the grid and the
Dates sheet, none by this sheet (with the buffer cleared, opening, toggling,
scrolling and re-theming the sheet added nothing). Pre-existing and
Android-only; recorded here for a separate look.

**Independent review (a fresh `fable-max` subagent briefed with the record
and the diff).** Six confirmed findings, all resolved: (1) the empty
description cell's ink well was only as wide as its placeholder (a loose
`Stack` sizes a non-positioned child to its text) — now
`StackFit.passthrough`, one merged button node, and a test that taps between
the words and the pencil; (2) the Time row read the neutral 24-hour skeleton
while the alert rows under it and the editor's Starts / Ends honour the
device's clock, so Edit → Back flipped the format on the one row the eye is
on — now `formatRangeOfContext`, as the record specified, with the widget
harness pinned to a 24-hour `MediaQuery`; (3) the page's new `_resolveNoteTitle`
had been inserted under `_openLinkedNote`'s doc comment and taken it — moved
above it; (4) the note lookup awaited unguarded inside an `unawaited` future
— a throwing repository now leaves the loading state instead of an unhandled
async error, the rule the alert lookup follows; (5) the 1.25 px-per-line
difference above, recorded as deferred; (6) the presence test never asserted
that the adherence line moved with the tap — it does now. Nits fixed with
them: the `@eventDetailsNext` description, a literal 12 replaced by
`FormMetrics.descriptionCaptionBottomPadding` in both description cells, a
double blank line and an over-long line in the Repeat sheet, a missing blank
line in `SemanticsIds`.

**Tests.** `test/widgets/event_detail_sheet_test.dart` (the chrome, the read
rule, every WHEN value, the presence chips, Skip, the alert rows, the linked
note's three states, German at text scale 2.0 on 360 × 780, the ids);
`event_detail_dates_test.dart` rewritten for the bundled row;
`event_detail_description_test.dart` and the wiki-link suite unchanged in
intent (one finder); both clearance cases; `form_rows_test.dart` gained the
header button, the picker caption, the labelled chip row and the chip id.

---

## Addendum (2026-09-26, later): the header — a view menu and one ⋮

Design record: [`calendar-header-roadmap.md`](calendar-header-roadmap.md)
(decisions D1–D14). Design source: the canvas "Calendar Header Mocks".

**Why.** The calendar's app bar had grown to five buttons — saved filters,
filter, overview, settings and the ⋮ — and at 390 dp the title read
"Calend…": `ScrollableAppBarActions` (the 2026-09-01 saved-filters
addendum) kept 152 dp for the leading button and the title, and four icons
plus the ⋮ left 74 dp for a 22 px "Calendar". The overview had added the
fifth that same day. The grid's Month / 2 weeks / Week sat as the first
section of the *filter* sheet, behind Apply, though it hides nothing and
is never persisted; and the Alerts hub, whose every entry belongs to an
event, was reachable from the drawer only. The owner asked to fold the
overview ("the calendar set to yearly") into a dropdown on the title and to
move settings into the menu, then approved three recommendations on top:
the format into the same menu, Alerts into the ⋮, the same header on the
overview.

**The title is a view menu.** `CalendarViewMenu`
(`lib/widgets/calendar_header_menus.dart`) is the app-bar title of both
pages — "Calendar ▾" and "Overview ▾", the month title's glyph — and opens
under itself: Calendar / Overview, the current page checked, and on the
calendar a divider and Month / 2 weeks / Week, the grid's `CalendarFormat`
checked. Every row is a `menuItemRadio` with its checked state (a subclass
of `PopupMenuItem` overriding `buildSemantics`, the `CheckedPopupMenuItem`
idiom), so a screen reader hears which view is on; the title is one button
node carrying its label, the "Switch view" tooltip and its id — and the
header and route name too, with `AppBar.excludeHeaderSemantics` on both
pages: the device dump showed `AppBar`'s own header annotation left without
a label over the button, and Android names a route by the first named
node's label, so both pages would have opened to silence. A format
applies at once through `ChangeCalendarFormat` — the bloc's no-op guard and
the keyboard's week lock are untouched, and a vertical swipe on the grid
still changes it too; the title's `BlocBuilder` watches the format, so the
check follows either way. Before the load the format rows are disabled,
never hidden. The filter sheet lost its "View range" section and returns a
bare `CalendarGridFilters?` (`CalendarFilterResult` is gone); categories are
its first section now.

**The ⋮.** `CalendarOverflowMenu` holds Alerts · Export events (.ics) ·
divider · Calendar settings on both pages, in the app's overflow-menu
anatomy (44 dp rows, 20 px glyphs in `onSurfaceVariant`, the theme's 15/400
label, 13 dp dividers) with `AppTheme.menuWidth` as floor and the new
`AppTheme.menuMaxWidth` (280) as cap: "Ereignisse exportieren (.ics)" does
not fit 236. Labels wrap as far as they need to — a row grows past 44 dp
only then — because at 200 % text a German or Romanian label outgrows even
280 and was being cut off. Glyphs follow the app: `share_rounded` for the
export (the folder and note menus' share), the drawer's
`notifications_active_rounded` for Alerts, and one outlined family for the
formats. The settings row says "Calendar settings" because every other
⋮ in the app ends with a Settings row that opens the app's settings. Both
menus are popup routes (a `MenuAnchor`'s items expose no semantics on iOS)
and drop focus in `onOpened`, which the SDK calls before the route is
pushed, so closing a menu can never hand focus back to the agenda search.
The ⋮ glyph is `Icons.more_vert` on every platform, as in the folder and
note menus (the old one was adaptive: ⋯ on iOS).

**Switching never stacks.** `AppNavigator.switchToCalendar`,
`switchToCalendarOverview` and the ⋮'s `toAlertsFromCalendar` go through
`returnOrPush`: when the page asked for sits **directly beneath** the
current one it is returned to with one pop, otherwise it is pushed, as the
old ▦ button did. Only the page directly beneath — collapsing onto one
further down would throw away pages the user walked through (hub →
calendar → overview keeps the hub). The Alerts row needs the rule too: a
hub row leads to the calendar, so hub → calendar → Alerts used to stack a
second hub.

**Exports answer once.** Both pages can now start the `.ics` export and can
be mounted at the same time, and `ImportExportBloc` is app-wide, so the old
"answer every calendar export" listener would have shown one export's
snackbar twice. `CalendarExportController` (`lib/controllers/`) holds a
pending flag per page: a page answers only for the export it started,
resets the bloc once, and ignores other operations while it waits. A
*failure* still also reaches the folder page's app-wide listener, which
shows its own error snackbar and loading dialog for every operation — that
predates this change and is left for its own look (the record's §8).

**The overview follows the settings.** It re-reads its appearance on
`didPopNext` — the calendar's settings are one ⋮ away from it or from a
calendar above it — leaving the allowlist and the mode alone (only it
writes them, and a month drilled into from a tile is not persisted), and it
reloads events after its own settings trip, as the calendar does after its
own (a deleted category reassigns events behind the service's cache).

**Deleted.** `ScrollableAppBarActions` and its suite (two buttons never
scroll), `_CalendarMenuAction`, the page's own export listener, the ARB key
`calendarViewRange`. New key: `calendarViewMenuTooltip`. This supersedes the
format's home in the filter sheet as the 2026-08-24 keyboard addendum and
the 2026-09-01 filter and saved-filters addenda describe it, the scrolling
action group of the latter, and the overview's app-bar entry point (B) in
the overview addendum above.

**Tests.** `test/widgets/calendar_header_menus_test.dart` (rows, checks,
radio semantics, ids, the title's header, route name and Android hint and
their iOS counterparts, callbacks, disabled format rows, the focus drop —
checked after the menu closes, since an open popup holds focus anyway — the
anatomy in both themes, a label wrapping at 200 %, a German ⋮ between 236
and 280, a Romanian title ellipsizing before its glyph),
`calendar_header_test.dart` (the page's bar and its route name, a format
applied from the menu and one taken elsewhere, the filter sheet without a
format, the ⋮ rows, Export handing the events over and answering once,
German at 360 dp beside the back button),
`app_navigator_calendar_switch_test.dart` (return vs push, a deeper page
survives, a pick inside the page's own menu pops the page and not the menu,
the wrappers' kinds), `test/controllers/calendar_export_controller_test.dart`
(one answer for two listeners, failures, other operations, strangers'
exports), the overview suite (its header, the switch back to a calendar
beneath, the accent re-read on return — its harness now registers the route
observer and puts the blocs above the app), and the filter-sheet suite on
the new return type. One harness note: a bloc built in `setUp` lives outside
the test's fake-async zone, so its emissions reach the page's builders only
after `tester.runAsync` lets the real zone run — `calendar_header_test`'s
`deliver`.

**Device pass** (Android emulator, Pixel 9 Pro, 427 dp, QA build, calendar
seed): `qa flows calendar` — nine flows, all green, `05_overview` now through
the view menu and back through the overview's own, `08_header` new (the view
menu and its formats, Week applied, every ⋮ row opening its page and back);
the matrix dark / German / Romanian at text scale 2.0 — the title reads in
full, the view rows report checked / unchecked, "Ereignisse exportieren
(.ics)" and "Prezentare generală" wrap and read in full (only
"Kalendereinstellungen", one word wider than the menu at that size, breaks
mid-word); the dump shows the title as one `header` button carrying its
hint, with no empty header above it. Re-run on the final build after the
reviews. `qa errors` clean throughout.

**Reviews.** Two fresh subagents, read-only. The code review found no high
or medium defects — one vacuous test (the ⋮'s focus check, now made after
the menu closes and proven by a mutation run), two coverage gaps (closed but
one, the overview's reload after its own settings trip) and doc drift, all
fixed. The design review found no deviation from the record and nothing to
revert, and three accessibility defects — "Switch view" never spoken by
TalkBack, labels cut off at 200 %, evidence older than the route-name fix —
all fixed, with its glyph recommendations taken. The record lists each.

## Addendum (2026-09-27): the filter sheet in the editor's language

Design record: [`calendar-filters-redesign-roadmap.md`](calendar-filters-redesign-roadmap.md)
(the decision table D1–D24, the spec screen by screen, the slices and the
definition of done — this addendum points at it rather than repeating it).
Design source: the canvas "Calendar Filters Mocks"
(`https://claude.ai/artifact/YJwZnZns6WrFxg5HkGQuLP`).

**Why.** The Filters sheet was the one calendar surface the owner still
called "clouded": on the QA seed, thirty-eight tappable controls in one
scroll — checkmarked colour-avatar chips for the categories, an "Any" chip
and five priority chips, two `SegmentedButton`s, seven "Only show" chips,
three "Show" chips, a `SwitchListTile` with a helper sentence, a Cancel /
Apply bar — four control styles for three mental models (seven AND-ed
narrowing toggles, three on-by-default layers, one widening switch) with no
seam between them. Saving a filter was a bookmark in that sheet; using one
was a second sheet behind a second app-bar button, so the sheet could never
say which saved filter was on. Both sheets still wore the chrome the
2026-09-25 editor redesign retired, and neither was in the bottom-clearance
suite.

**The canvas.** Three directions were drawn against the detail sheet they
had to sit beside: A, every boolean a switch row (1,045 dp — the same
eighteen things in a nicer coat, a third below the fold on every open); B,
labelled chip rows (sixteen chips are a wall again, and a filled chip says
"on" less clearly than a switch); C, a two-level summary — a *set* is a
picker row that reads its value back and opens a check-list sub-sheet, a
three-way choice is a menu row, a boolean is a switch row. A fourth,
"lenses first" (the preset list as the top level), was argued and set
aside as a different product. The owner chose C and delegated every one of
the seven open decisions to the recommended option ("implement it, max
effort"); the record marks each as delegated.

**The sheet.** Twelve rows, 731 dp on a 390-wide phone, so the top level
never scrolls and the month row stays visible above it. Apply is the
header's text action and the draft is kept — one repaint per visit, where
live apply would have repainted 42 cells behind a sheet that hides them;
✕, drag, back and the barrier pop `null`, and there is no discard guard
because the sheet holds no typed text (the old Cancel dropped the draft
silently too). Reset is the last action row, dimmed while the draft is
empty, and keeps the sheet open: the header has one trailing slot and Apply
owns it. Presets got a row on top — `Saved filter … None ›`, reading the
preset the draft matches, its bookmark saving the draft — and kept their
app-bar button, so the sheet finally says which lens is on while a lens
switch stays one tap. Two groups replaced three vocabularies: EVENTS holds
what narrows (Categories, Priority, Repeat, Time of day, Only show); ALSO
SHOW holds what is drawn in addition — the three layers and "All events in
the day panel", which is `panelShowsAll` with its key and polarity unchanged
and its helper sentence gone. Categories are always one picker row (a
five-line wall of chips on the seed was the reason), Fasting is shown at
38 % with its stored value when no tradition is configured (a row that
appears between two openings moves everything under it), and every set
reads back through one rule, `CalendarFilterSummary.namesReadBack` — two
names, then "+N more" — hoisted from `CategoryFilterTile` so the tile and
the rows cannot disagree; a value that ellipsizes hides the count, "+N
more" never does. "Hide ended" became "Not ended" so every trait reads as
"Only show … X". The sheet takes the sub-sheet shape (content-tall, clamped
at `FormMetrics.sheetHeightFactor`, the route's own drag), and the
clearance rides the scroll view's padding; every new or migrated sheet
joined `sheet_bottom_clearance_test.dart`.

**The sub-sheets.** One `FilterCheckListSheet` serves Priority and Only
show: ✕ · title · Done, one group of `FormCheckRow`s wearing the values'
own icons (the priority glyphs, the chip strip's facet icons), Done
returning the checked ids with an empty set a real answer ("Any",
"Everything"). The shared `CategoryPickerSheet` migrated in place, both
modes, contracts untouched — it was opened by the Categories row, and the
adoption rule says a sheet moves when a change opens it and touches its
chrome; a filter-only copy would have duplicated the search, bulk, archived
and create logic that four other callers rely on. Its bulk actions are two
action rows disabled where they would be no-ops, not the board's one
flipping row: a label that flips under the finger is what the language
forbids, and the two disabled-where-no-op buttons are what the tests
already asserted. `FilterPresetSheet` migrated in place too: "No filter"
as the first row, checked while nothing is filtered, replaces the header's
"Show everything" and pops `current.cleared()` (never `none`, since
`panelShowsAll` is a preference); each preset is a two-line radio row with
its ⋮ (Rename · Update to current filter · Delete); the save row is
disabled rather than hidden while empty, already saved, or a query is live;
the empty-state paragraph went — "No filter ✓" over a dimmed save row
already says what to do, and a paragraph under an empty list is the hint
text the language forbids.

**The menus.** `FormMenuRow` moved from `MenuAnchor` to a popup route (D12)
because the `calendar-ui` skill recorded that `MenuAnchor` items expose no
semantics nodes on iOS and said to fix it before a third menu; Repeat and
Time of day were the third and fourth, and the editor's Priority and Day
rail ride the same fix. The header menus' item anatomy (`_ChoiceItem`,
`_MenuRow`) moved out into `form_menu_item.dart` as `FormMenuChoiceItem` /
`FormMenuItemRow` so there is one copy, and the anchor rule — right edge
on the group's, under the row while it fits above the bottom inset, else
above it — is one shared `formMenuPosition`. Every item is a
`menuItemRadio` node carrying its id and checked state on both platforms;
`09_filters.txt` picks one by id.

**Where the tree diverged from the record (D22–D24).** D22: an answer that
ticks every listed row of the picker empties the denylist outright,
archived denials included, while any other answer is the plain inverse —
the picker never lists a *denied* archived category (a hidden one reaches
it only inside a selection), so the plain inverse could never clear such a
denial and the Categories row would keep reading a count with nothing left
to un-tick; the old header's `_selectAll` did exactly this, and the rule
now lives where the sub-sheet's Select all arrives. D23: four primitive-
level additions the sketches left out — `FormSearchRow.clearTooltip`
(`form_rows.dart` carries no localizations), `FormCheckRow.trailingButton`
(the preset rows' ⋮, the check shrinking to its glyph before the button as
the board draws), `FormMetrics.groupCaptionPadding` (a caption under a
whole group: the two no-match lines), `FormMenuItemRow.color` (the
destructive Delete). D24: a `FormMenuRow` menu is at least `menuWidth`
wide and grows to `FormMetrics.menuMaxWidth`, the header menus' 280 cap —
found on the device (below). The tolerant `_decodePriorities` (D17) reads
a JSON array of integers or numeric strings as well as the comma string the
encoder writes: the QA fixture's "Top priority" preset stores `[1, 2]` and
used to decode to "Shows everything".

**Device pass (Pixel 9 Pro emulator, through the agent).** The ten flows
green from a fresh seeded launch, the new `09_filters.txt` walking every
row by id, both sub-sheets, a menu pick, a preset loaded from the sheet,
Apply and the badge, the presets from the bar, then Reset. Two defects the
matrix (dark · de · 200 %) showed, both fixed: "Wiederkehrend" broke
mid-word in the 220 dp Repeat menu, so the menu's width became a floor
grown to the cap (D24); and the ALSO SHOW label rendered "AUßERDEM
ANZEIGEN" — Dart's `toUpperCase` is the simple case mapping and leaves ß
alone, so `FormSectionLabel` now writes it SS. One flow line differs from
the record's draft: a preset row's caption is `CalendarFilterSummary.
describe()`, which §4.1 keeps and which counts several priorities as
"Priority (2)" where the board drew "Highest, High"; the flow expects the
former. Everything else matched the boards: the 38 % states, the menu's
right alignment and its flip above the editor's Priority row at the bottom
of its form, values dropping under their labels at 200 % German with
nothing clipped, the header tappable, nothing under the navigation bar.

**Review.** A fresh subagent read the diff. Confirmed and fixed: the
search row's collapsed field laid out at its 20 px line, so a tap 4–14 px
from the row's edges focused nothing — the field is now padded to the row's
48 dp (`FormMetrics.searchFieldPadding`) and drops the keyboard on an
outside tap, as `SettingsSearchField` did; `_pickCategories` rebuilt the
denylist from the category list captured when the sheet was built, so a
category created inside the picker and then un-ticked was never denied —
it re-reads the catalog after the picker returns; and D22's "every listed
row ticked" test fired on an empty picker (every category archived), which
emptied the archived denials — it is guarded on a non-empty visible list.
Taken as well: a check row's caption clamps at two lines (a preset's
description at 200 % German ran four); `FormMetrics.menuWidth` names the
short choice menu's floor the filter sheet and the editor's Priority both
read; and four doc lines still describing the `MenuAnchor` world.

**Follow-ups, not taken.** The menu rows sit outside `_subRouteOpen` (a
popup route is modal; only a multi-touch could double it). The presets
sub-sheet opened from the row acts on the un-applied draft, by D4 — the
bookmark saves the draft as the old header's did — and the copy stays. A
denylist holding only deleted-category ids reads every category's name
with a badge of 1: pre-existing model behaviour, a decode/apply concern
rather than this sheet's. A disabled checkbox row is dimmed twice (the row's
38 % over the checkbox's own disabled colour) — latent, no such row exists
today. And the preset caption's "Priority (2)" where the board drew the
names is a `describe()` change, if the owner wants it, not a sheet change.

## Addendum (2026-09-27): Tier 1 of the language adoption — the agenda filters sheet and seven chrome-only sheets

Design record `docs/calendar-language-tier-1-roadmap.md` (D1–D22, the spec
per surface, the slice ledger), the first tier of
`docs/calendar-language-adoption-roadmap.md` — the owner's max-effort plan
for every calendar surface still outside the 2026-09-25 language, one tier
per session, the owner committing between tiers. Every design question was
delegated ("implement it, max effort"), so the recommended option stands
throughout. Mocks for the one surface with layout questions are on the
Design canvas "Agenda Filters Mocks"
(https://claude.ai/artifact/FGLdxuNj5a3ATaDCpiaKYo).

**The agenda filters sheet is the Filters sheet's twin now.** The same
enum, the same picker, the same check-list sheet had been wearing the old
coat — forty tappable controls on the QA seed — so it took the sub-sheet
shape (content-tall clamped at `FormMetrics.sheetHeightFactor`, ✕ ·
Filters · Apply as the header's text action, ✕ / drag / back / barrier pop
`null`, no guard: the panel owns the query) and the Filters sheet's
grammar: eleven rows in five groups — Period · Start from selected day |
EVENTS: Events · Categories · Priority | ALSO SHOW: Holidays · Fasting |
DISPLAY: Event rows · Fasting rows · Holiday rows | Reset filters. The
choices that mattered: **Events is one `FormMenuRow` over the whole
`AgendaEventType` axis** (All / Recurring / One-time / No events) rather than
the old Events switch with a segmented sub-choice — the model is one axis
"so it can never encode the contradictory neither state", and the row says
so; under "No events" the Categories and Priority rows draw at 38 % and are
inert (they used to vanish) through the new `FormPickerRow.enabled`, because
an `onTap: null` alone draws a *read* row, not a dimmed one. **Period is one
menu of six** (7 / 30 / 90 days, Rest of year, This year, Custom range…);
the custom item still opens Material's `showDateRangePicker` — the Dates
sheet has no range mode and building one is a feature, not chrome
(deferred in the record) — a dismissed dialog changes nothing, a stored
`rangeDays` outside the presets reads back and checks no item
(`FormMenuRow<_PeriodChoice?>`, an enhanced enum carrying `mode` / `days`
and asserting its presets equal `UpcomingAgendaFilters.rangePresets`).
Categories and Priority are the Filters sheet's rows verbatim
(`namesReadBack`, "All" / "Any"), the allowlist inversion and its doc
comment unchanged; the three display axes are menu rows with the values'
own glyphs; **Fasting and Fasting rows draw at 38 % with their stored values
while no tradition is configured** — the language's disabled-never-hidden,
so the sheet's rows never move between two openings; Reset filters is the
last action row (`calendarFilterReset`), 38 % while the draft equals the
default with the query ignored, and still resets to
`const UpcomingAgendaFilters().copyWith(query: _draft.query)`. Group order
follows the twin (what narrows, then what is drawn in addition) with the
window first because it is the agenda's own axis and the anchor switch
belongs to the window it moves. Heights: 666 dp of content, so on a
390 × 844 phone the top level scrolls by exactly the bottom clearance
(40 dp with a three-button bar, 16 with gesture navigation) and on the
427 dp emulator or a 412 × 915 phone fits whole — the Filters record's
"never scrolls" had omitted the bar in the same arithmetic. The panel is
untouched but for one id (`agenda-filter-open` on the tune button); the
summary chips still read `periodModeLabel`, and the "no events" glyph is
one everywhere (`CalendarFilterSummary.eventTypeIcon(none)` aligned to the
chip's `event_busy_rounded`). `CategoryFilterTile` left the sheet and stays
in the tree for the overview page, which Tier 4 handles.

**Seven sheets took the chrome, their content untouched**, in three shapes
none of which is new: the **sub-sheet** for the time pad (Done stays the
header's action, now a text button — the pad has no confirm key of its
own, the keys that complete an entry pop by themselves), the month/year
picker (Apply in the header; Today and a **"Type the date" switch row**
replace the tonal toggle with its two flipping tooltips and the Today ·
Cancel · Apply bar; the route-level `Padding(viewInsets)` is gone, the
clearance rides the scroll view), the template picker (content-tall
instead of 0.7; a `FormPickerRow` with a leading `EventAvatar` and the
summary as its caption per template — the primitive gained `leading:`,
and a leading + caption row takes the check row's 62 dp two-line shape so
the avatar centres on both lines — then the quick-alarm row and the blank
row as action rows, order kept) and the sound sheet (`FormCheckRow
(exclusive:)`s with the phone's name for a stored sound as the caption,
`useSafeArea` at last; the phone-picker row stays *absent* where the
platform has no picker — a capability, not a state that changes under the
finger); the **form sheet's box without its guard** for the two fillers —
the Dates sheet (0.86 → the 0.92 box; `FormSheetHeader` with Save as a text
button in multi mode and an empty slot in single; **Today left the header**
for a fixed 48 dp slot after the title in the month grid's own header row
and in the year view's ‹ year › row, `AgendaPeriodNav`'s grammar) and the
icon picker (0.85 → the box; a **pinned** `FormSearchRow` group between the
header and the grid so the field never moves while results change;
`FormSectionLabel`s; the no-match state a `FormCaption`, the "Clear search"
button gone because the row's ✕ clears) — because a content-tall filler
would change height between Month / Year / List or jump on every keystroke,
and "constant-height sub-sheets" outranks content-tall; and the **form
sheet** for the description sheet, which **gained the editor's discard
guard** — the one lost-text path left in the calendar: typed text used to
leave silently on ✕, drag, back and the barrier. Its dirty check compares
against the text as `loadText` left it (a normalised line ending must not
make an untouched sheet ask), the dialog is the editor's, shared as
`AppDialogs.confirmDiscard`, Done never asks, and the event title moved
from the centred two-line header into the status band's first line (the
band now reserves three lines while a subject is shown, so the over-limit
message can wrap without moving the editor under the caret).

**The form sheet's drag-and-guard shell is a primitive now**:
`FormSheetFrame` (`lib/widgets/form_sheet_frame.dart`, exported from
`form_rows.dart`) owns `PopScope(canPop: false)`, the finger-following
drag, the snap-back and the dismiss threshold (`FormMetrics.
sheetDismissVelocity` 700, a quarter of the height, `sheetSnapBackDuration`
150 ms), the `Material(pageGround, radius)`; a clean fling pops through
`onDismiss`, a dirty one snaps back and asks through `onLeave`, which the
sheet owns with its own latch. The editor rides on it with its "leaving
with unsaved changes" suite unchanged; the description sheet is the second
reader — the day-old lesson of the Filters record, that chrome copied into
one screen is re-derived by the next. Also new: `FormMenuRow.onSelected`
nullable (38 %, inert, `enabled: false`, no menu), `FormCaption.maxLines`,
`FormMetrics.rowLeadingSize`; ids for every Tier 1 control (`agenda-filter-*`
with an id per menu item, `date-picker-today`, `month-year-*`,
`description-*`, `template-pick-*`, `icon-pick-*`, `sound-*`); the flows
`10_agenda_filters.txt` and `11_tier1_sheets.txt`. Copy: `upcomingPeriod`
and `monthYearPickerTypedEntry` added, `upcomingPeriodCustom` retitled
"Custom range…", and `upcomingFiltersReset`, `upcomingSectionPeriod`,
`upcomingSectionShow`, `upcomingClearRange`, `upcomingClearCategories`,
`monthYearPickerManualEntry`, `monthYearPickerWheelEntry` retired.

**Must-not-change, and it did not**: the agenda model and its thirteen
settings keys, `show`'s contract, the panel's chips / badge / search /
persistence, the range picker's bounds and `now()` read, the picker's
answers; every one of the seven sheets' entry points, results and callers;
the re_editor rules of the description sheet; the sound values and the
gateway calls; the editor's behaviour across the hoist.

**Device pass.** On the Pixel emulator through the agent: the twelve saved
flows green (`00_open` … `11_tier1_sheets`, the two new ones walking every
Tier 1 surface by id), `qa errors` clean after the dark / German / 200 %
matrix, every id of the record seen on its control in the `look` dumps, and
nine findings at 200 % German, all fixed the same day (D24): the Dates
sheet's weekday row was clipped (it had the package's default style — the
page's style is now shared through `CalendarDaysOfWeek`), its month title
dropped the year (it wraps to two lines now, in a box measured over the
year's twelve titles so paging never moves the grid, on a 48 dp row with
the chevron margins zeroed), the time pad's caption ellipsized (two lines
at scale, measured), the month/year wheels' bold month ellipsized
(`FittedBox`) and the sheet resized when typed entry replaced the wheels
(the typed field now occupies the wheels' height). Accepted as the
language's own limits, not defects: a `FormSheetHeader` title ellipsizes at
200 % beside a long action or past ~20 characters even alone (the editor's
own title does the same — a two-line header is the owner's call), menu items
are the language's 44 dp (`FormMetrics.menuRowHeight`, Filters D12), the
description band's scope caption clamps at two lines by spec.

**Review.** A fresh subagent read the whole diff against the record and
confirmed no behaviour, layout or semantics defect. Taken from its nits:
`FormMetrics.sheetDismissFraction` names the frame's quarter-height
threshold; the frame's drag surface is excluded from semantics (its drag
callbacks had read as a scrollable "Edit event" node) and the time pad's
`Focus` root no longer absorbs the header's title; the `periodModeLabel`
comment and six reused keys' `@` descriptions stopped naming chips; and the
description band's reservation was corrected (D23) — slice 4 had reserved
three lines whenever a subject was shown, which left two empty lines above
the event name on a one-time event, so the band now reserves from its static
inputs only (three lines with both a subject and a scope caption, else two)
and, over the limit, the explanation replaces the whole band text. The Look
sheet's ✕, Icon and Colour rows gained ids on the way (`look-close`,
`look-icon`, `look-color`) so flow 11 stops counting labels.

**Deferred** (the record's §8): a range mode for the Dates sheet; the
deletion of `CategoryFilterTile` with the overview page in Tier 4; a
two-line header at large text scales; `YearMonthTile`'s labels at 200 %; and
three things seen outside the tier — the alert editor's title wrapping
mid-word at 200 % German (Tier 2), the editor's scope-chip reset ellipsizing
to "T…", the description editor's body ignoring the text scale (re_editor
draws at its own size). The day-list's mini month grid
(`agenda_month_grid.dart`) still carries the package's weekday style and
its own row height — Tier 3 gives it `CalendarDaysOfWeek`.

## Addendum (2026-09-29): saved filters — reorder, Move to top, named captions

Design record: [`calendar-saved-filters-roadmap.md`](calendar-saved-filters-roadmap.md)
(the decision table D1–D10, the spec, the must-not-change list, the slices
and the definition of done — this addendum points at it rather than
repeating it). Design source: the canvas "Saved Filters Mocks"
(`https://claude.ai/artifact/9XMircZAa27BqnkfuTQekh`), twelve boards in the
tokens of the 2026-09-27 filters boards; the owner chose its option A.

**Why.** The saved-filters sheet already spoke the grouped-row language
(2026-09-27, D14 of the filters record), but it could not be *ordered*:
presets listed in the order they were saved, `sort_order` had existed since
v35 "so it can become reorderable without a migration", and no DAO, service
or UI path wrote it — while every other list in the app reorders. Two
smaller warts rode along: the caption counted ("Priority (2)") where the
Filters sheet's rows name ("Highest, High"), and three reorder strings in
the ARBs were read nowhere.

**What shipped.**

- **Drag handles always on** (D1, the owner's choice over an Edit mode and
  over a ⋮-only Move up / Move down): every preset row wears a
  `FormDragHandle` at its leading edge — the shared `ReorderHandle` of
  `settings_reorder.dart`, so the app's reorderable lists read as one
  system — in a 48 dp slot (`FormMetrics.dragHandleSlot`), the text moved
  to the glyph column (52) and the hairline with it. A long press anywhere
  on the row lifts it too (the categories page's pair). While a search
  query is live the handles grey to 38 % in place, the rows stop being
  draggable and Move to top dims: a render index no longer maps to a stored
  position, the rule every reorderable list in the app follows.
- **Move to top in the ⋮** (D2): Rename · Update to current filter · Move
  to top · Delete, the third dimmed while the preset already leads or a
  query is live.
- **Captions and the suggested name name the sets** (D3):
  `CalendarFilterSummary.facetsOf(named: true)` reads priorities and
  categories back through `namesReadBack` ("Highest, High", "Gym, Strength
  +3 more"); `describe` and `suggestName` use it, the chip strip keeps its
  one-word-wide counts. The flow's caption expectation moved from
  "Priority (2)" to "Highest, High".
- **The body is one `ReorderableListView` that owns its scrolling** (D5):
  the "No filter" group as its header, the search row, the preset rows and
  the save row as its items — each in a `FormRowShell`, the row-at-a-time
  twin of `FormRowGroup` (same tokens, corners on the ends only, a hairline
  under every row but the last) — the no-match caption as its footer. It
  shrink-wraps under the sub-sheet's clamp, so the sheet stays content-tall,
  and is still the one `Scrollable`, so a drag past the fold auto-scrolls
  (a reorderable list nested in a scroll view loses exactly that — the
  categories page's note). Only a preset carries a drag listener; a drop is
  clamped into the preset run, so a drag can never leave the group. Flutter's
  `SliverReorderableList` wraps each item in a semantics *container* with
  move up / down / to start / to end actions, so the row, its handle and
  its ⋮ stay three nodes and a screen reader reorders for free.
- **Persistence is one no-read transaction** (D6): `FilterPresetDao.reorder`
  writes `sort_order = i, updated_at, hlc_timestamp, device_id, version =
  version + 1 WHERE id = ? AND is_deleted = 0 AND sort_order != ?` — dense
  `0..N-1`, unchanged rows untouched (their `version` and HLC keep), a
  tombstone or an unknown id a no-op; `query_count_test` pins that it never
  issues a `SELECT`. `FilterPresetService.reorder` runs on a serialized
  write chain (`_serialize`, the `CategoryService` shape, its tail starting
  `null`), and every other preset mutation now goes through the same chain,
  so two quick drags land in the order they were issued. The sheet applies
  an order optimistically and reconciles with the service afterwards, so a
  failed write visibly springs back.
- **Ids and copy** (D8, D9): `filter-preset-handle-<id>` on each handle,
  `filter-preset-move-top` on the menu item; `filterPresetReorder` "Drag to
  reorder" is the handle's accessible name (a label, never a tooltip — a
  tooltip's long-press recogniser would win the arena and kill the drag);
  `moveToTop` reused; `reorderMode`, `longPressToReorder` and
  `dragToReorder` retired from the three ARBs.
- **The QA seed** carries a second preset ("Tracked"), and
  `09_filters.txt` moves it to the top from the ⋮ and shoots the reordered
  list; a drag cannot be scripted by label, so the widget suite pins it.

**Tests.** `form_rows_test.dart` (the handle as a third node at the row's
start with the text at 52, a locked handle greyed in place, the shell's
corners and hairlines), `filter_preset_test.dart` (dense positions, moved
rows bump `version` and take a fresh HLC, unchanged rows keep both,
tombstones and unknown ids are no-ops), `query_count_test.dart` (no read,
at most one statement per row), `filter_preset_service_test.dart` (the order
survives a reload, racing reorders land in issue order, a failed write does
not poison the chain, a later save still appends), `filter_preset_sheet_test.dart`
(handles with ids, a drag on the handle and a long press on the row both
reorder and persist, a drop past the save row lands last and one past the
top lands first, a drag past the fold scrolls the list, a live search locks
handles and Move to top, Move to top in place and disabled while first, the
caption names several priorities), `calendar_filter_summary_test.dart`
(the two registers), the clearance case reading the list's padding, the
fixture test pinning both presets.

**Device pass** (iPhone 17 Pro Max simulator, 2026-09-29, through the
harness): `qa run --fresh --seed tool/qa/fixtures/calendar.json`, then
`qa flows calendar` twelve for twelve (`09_filters.txt` now moves the seed's
second preset to the top from its ⋮ and shoots the reordered list); a real
drag by the handle (`qa drag id:filter-preset-handle-… id:filter-preset-handle-…`)
swapped the two presets and the dump read them back in the new order; the
matrix `qa set theme=dark locale=de text-scale=2.0` showed every id on its
node ("Zum Neuordnen ziehen" on the handles, "Höchste, Hoch" as the caption,
"Aktuellen Filter speichern" wrapping to two lines on the dimmed save row),
the handle, the check and the ⋮ at their 48 dp; `qa errors` clean before
and after. Shots under `build/qa/shots/…12_saved_light`, `…12_saved_dragged`
and `…12_saved_de_dark_200`, beside the canvas's boards.

**Review.** A fresh reviewer read the record and the diff and confirmed no
defect in the shipped code. Two test gaps it confirmed were closed the same
day: the service's "failed write" case never failed a write (an unknown id
updates no rows) — it now blocks the update with a trigger, expects the
throw, checks the cache is untouched, drops the trigger and reorders
again; and no widget case dragged with the search row on screen, the one
place the sheet's index offset matters — two cases now seed thirteen
presets and drag past each end, the distance measured from the layout.
Nits taken: every item's key comes from `_Item.key`, with a private
`_FixedRowKey` type so a preset id could never collide with the search or
save row's key; `importData` rides the write chain like every other
mutation; the seeded priorities in the sheet suite stay within `1..5`; a
case pins that every preset row carries the list's reorder actions for a
screen reader. Recorded as inherent in the record's §8: those actions are
also announced on the search and save rows and while a search locks the
list, and do nothing there; a clamped drop animates into the offered slot
before moving into the clamped one; a lifted end row shows its own 14 dp
corner beside the proxy's 12. The record's D6 said the sheet reconciles "on
failure" — it reconciles after every write, the categories page's shape —
and now says so. Final gate after the fixes: `dart analyze lib test` clean,
the sheet suite green three runs in a row, `flutter test` 6172 passed / 7
skipped.

## Addendum (2026-09-30): the description says when it scrolls, and the form follows the caret

**Why.** Two reports about the editor's description cell. It grows from one
line to ten and then scrolls inside (D11 of the editor record), and nothing
on screen said that the eleventh line existed: the rail was switched off
for "short embedded editors", where a permanent one beside three lines
read as clutter. And writing more than a few lines was done half blind:
the cell grows downward under the keyboard and the docked markdown bar,
the editor keeps the caret inside **its own** box and nothing else, so on a
360 x 780 phone the sixth line was typed behind the bar until the form was
dragged up by hand. An `EditableText` reveals its caret in its ancestors
after every change; a `CodeEditor` is not one.

**What shipped.**

- **A scroll rail that exists only while there is something to scroll.**
  `ScrollProgressIndicator.hideWhenNotScrollable`: the note editor's rail,
  faded out (its own 150 ms) and ignoring touches while the content fits
  its viewport, so its appearance is the message. An overflow under
  `ScrollIndicatorConstants.minScrollableExtent` (1 px) counts as fitting
  — the description box settles within half a pixel of its content.
  - In the editor's cell the rail is the cell's own, not the wrapper's
    (whose rail would sit on the last characters of every line, the box
    having no padding to hold it): it lives in the button gutter the cell
    always has, so **the text never rewraps when it appears**; it starts
    under the expand button (and the preview toggle) so it never takes a
    touch meant for one, and it shares the text box's stack
    (`StackFit.passthrough`, so the surface keeps the column's width) so
    it ends where the box ends whether or not the counter sits below. Dragging it
    scrubs the description, as in the note editor. It reads the editor's
    scroller, or the preview's while live rendering is off and the
    rendered text is showing (`SimpleMarkdownPreview.scrollController`).
  - In `EventDescriptionSheet` it is the wrapper's rail on the same rule
    (`ModernEditorWrapper.hideScrollIndicatorWhenNotScrollable`).
- **The form follows the caret.** Every notification of the description's
  controller, while it has focus, schedules one post-frame
  `CodeScrollController.revealInAncestors(selection.extent)` — new in the
  fork: the caret line's rect, clipped to the editor's box, handed to
  `showOnScreen`. The form moves the least it takes to show that line with
  `FormMetrics.descriptionCellPadding` around it, with `EditableText`'s own
  timing (100 ms, `fastOutSlowIn`), and not at all while the line is on
  screen. Past ten lines the editor scrolls inside and the form rests.
  - **Also when the form itself changes height** — the keyboard brought
    back by a tap after the system back dismissed it, or growing into an
    emoji panel: neither moves the caret or the focus. `_onFormMetrics`
    listens to the form's own `ScrollMetricsNotification` (depth 0,
    vertical, a new `viewportDimension` only) rather than to the inset,
    because the docked bar applies the inset through an `AnimatedSize` and
    the form is still shrinking after the inset is final.
  - **Retried when the caret is not in the editor's box yet.** After a
    paste that ends past the tenth line, or Enter on the box's last line,
    the editor scrolls to the caret in a post-frame retry of its own,
    registered after the sheet's; the fork answers false until then, and
    the sheet looks again for `_caretRevealRetries` (3) frames.
  - **Never against a finger.** While the form is being dragged or is
    flinging (`userScrollDirection`), nothing is revealed: the animation
    would replace the drag and snap the form back under it.
  - **Never unfocused.** A load, a reset or the full editor folding back
    into an unfocused cell moves nothing. (A scope swap made while the
    description has focus does reveal the caret of the text it loads.)
  - The focus reveal that centres the cell is unchanged; it is followed by
    one caret reveal, for a cell taller than what the keyboard leaves, and
    the viewport-height reveals stand down until it has run, so the form
    does not move twice while the keyboard rises.
- The description surface is `id:event-description` (a container above the
  editor's own node).

**QA harness.** The agent could not type into a re_editor surface at all:
the editor runs the delta model and its `updateEditingValue` is an empty
override, so `qa type` reported the text and changed nothing. `_type` now
sends a delta-model client what a keyboard sends — one insertion per run,
a lone `\n` insertion per line break — and `key enter` is that line break
there; `--replace` / `clear` are refused for such a client (it keeps only
its caret line in the text channel). Flow `12_description.txt` types twelve
lines and shoots the cell and the full editor.

**Tests.** `test/re_editor/reveal_in_ancestors_test.dart` (below the fold,
above it, already visible, margin, animated, a line the editor has not
scrolled to), the `hideWhenNotScrollable` group of
`test/widgets/scroll_progress_indicator_test.dart`, the group "a long
description" of `test/widgets/event_editor_redesign_test.dart` (the rail's
threshold, place and drag; the text's width; the preview's rail and
width; the form following ten lines typed above a keyboard and resting
past them while the editor scrolls inside; a paste past the tenth line; a
keyboard that rises under a focused cell; a finger on the form never
pulled back; nothing moving for a visible line or an unfocused load) and
one case in
`test/widgets/event_description_sheet_test.dart`.

**Not covered on a device.** A driver build never raises the soft keyboard
(the agent owns the text channel), so the caret follow is pinned by the
widget suite, which raises one through the view's insets; the rail was
checked on the simulator in light, dark and German at 200 %.

## Addendum (2026-10-02): Tier 2 of the language adoption — the alert sheet, the quick alarm and the template form

Record: `docs/calendar-language-tier-2-roadmap.md` (D1–D14, the spec, the
slice ledger). Plan: `docs/calendar-language-adoption-roadmap.md`. Canvas:
"Editor Satellites Mocks",
https://claude.ai/artifact/X4dZF5d2DsmLrK5GvadzuW. Rules: the
`calendar-events` skill ("The alert sheet and the quick alarm", the
template bullet) and `ui-language` (the primitives).

**Why.** The migrated event editor opened three sheets in the older chrome
— the stock drag band, a centred title, a filled Save, `Card`s,
`ChoiceChip`s, `SegmentedButton`s, `SwitchListTile`s — so the seam sat in
the app's most-used flow. A device walk before any code found more than
chrome: three clocks (the alert editor's Time of day was 24-hour only while
its own time pad followed the phone), two tier orders, rows that appeared
and disappeared with the tier, a full-screen warning that arrived after the
sheet had opened and pushed everything down, a custom offset that rewrote
the alert the moment it was opened, and a template editor with no test.

**The owner's four decisions** (asked as lettered options on the canvas,
each answered with the recommended one):

1. *The template editor is its own form sheet, not a mode of the event
   editor.* A template has no date, no alerts, no note and no skips, so a
   mode would have hidden about fifteen rows behind a flag and added a
   second result type and a second save path to the app's most-used form.
   The twin is built from the editor's rows and the editor's own
   sub-sheets, and its regressions land in the twin.
2. *An alert's When is one menu row* ending in "Custom…", which opens a
   small sub-sheet. Inline chips took three lines and Custom revealed two
   more rows under the finger; the menu costs one more tap per preset and
   the sheet never changes height.
3. *The quick alarm leads with the time* at 40 px, the day under it. It is
   the one value checked at a glance.
4. *The template form reaches parity with the editor*: count-style chips, a
   markdown description with the editor's limit, weekly needing a weekday.

**How it was built, and why that order.** Slice 0 came first and changed no
app code: a driver per sheet ("robot", `test/widgets/support/`) was put
between the suites and the widgets, the alert and quick-alarm suites were
moved onto their robots with names, order and expectations untouched, and
a 75-test suite pinned what the template editor wrote. Each later slice
rebuilt a sheet and rewrote only its robot; a test body changed only where
the record names a deliberate change. That is the proof that the sheets
write what they wrote: the same assertions, before and after. Slice 0 also
found what nobody had looked for — a close during an in-flight save still
created the template, the time rows raised a framework error in debug
builds, and a template made in its own editor could store what the event
editor refuses.

**What shipped.**

- *The alert sheet* (`AlertEditorSheet`): a sub-sheet, ✕ · Alert · Done.
  Type is a labelled chip row, Reminder then Alarm, whose caption reads the
  choice back in a slot as tall as its tallest text — the late full-screen
  warning takes that slot, so nothing moves when the permission answer
  arrives. When is a menu row; Custom… opens `AlertOffsetSheet` over the
  pure `AlertOffset`, and writes only on Done. On the Reminder tier the
  sound row and the remove-after switch stay in place at 38 %. The call,
  its six parameters and its three outcomes are untouched, for the editor
  and for Calendar settings' defaults.
- *The quick alarm* (`QuickAlarmSheet`): the time in a `FormHeroRow`, the
  presets a chip row, the title row with the alarm's avatar, the shared
  Type row, the switch. What Save creates is byte-for-byte what it created.
- *The template form* (`EventTemplateEditorSheet`): a form sheet on
  `FormSheetFrame` with the editor's groups, the description as a row that
  opens the full description sheet, Repeat through the Repeat sheet's new
  template variant, the discard guard.
- *Shared*: `FormStepperRow`, `FormTitleRow`, `FormHeroRow`,
  `FormCaptionSlot`, `FormIndentedRow`, `FormValueDot`,
  `FormHeaderHairline`, `FormChipRow(indented:)`, a `FormChip` that can be
  disabled in place and whose height is a minimum; `AlertTypeRow`;
  `EventAlert.describe` reading the phone's clock in widgets.

**Three corrections worth remembering.**

- *Remove after it rings is the event's flag, not the alert's.* The first
  spec had the sheet return `false` whenever the tier was Reminder. That
  would have disarmed an event each time a reminder was edited beside an
  alarm, because the editor adopts whatever the sheet hands back. The
  implementer kept the old pass-through and pinned it: the result is
  `false` only when this sheet turned an alarm into a reminder.
- *A rule the user did not change goes back as the object it arrived as.*
  The Repeat sheet cannot show every rule a template may hold (an interval
  past 99; a stored count on a Workdays rule). Marking the rule "touched"
  on any Done would have rewritten such a template on an untouched edit and
  made a clean form ask to discard; it is touched only by a Done that
  changed the draft.
- *A chip's 32 dp is a minimum.* The Type and unit chips replaced segmented
  buttons that scaled with the text; at 200 % the chips cut their labels.
  The same cut had been shipping in the editor's count-style and assume
  chips and in the detail sheet's presence chips. Above 160 % a chip now
  grows with its label; below, nothing changed.

**What two reviews and a device pass found after the rebuilds.** The hero
row changed height with the time's length once the value was fitted (a
12-hour clock at large text: "9:30 AM" to "10:20 AM" moved the presets
under the finger) — the row now holds its line open at full size. A
header's hairline stayed on after the keyboard closed over a body that no
longer scrolled — `FormHeaderHairline` listens to the scroll metrics too.
The Repeat stepper's tooltips said the opposite of what each button does
("Less frequent" on the button that makes an event more frequent), in all
three locales and since the editor's redesign. The title row's field was
one text line tall inside its 56 dp row and lost its accessible name once
it held text — true of the editor's title as well. On the device, Calendar
settings went blank in German at 200 % (a trailing dropdown consuming its
tile), on the way to the default alerts and the templates page.

**Deliberately left.** Template alerts (the schema half of the alerts
roadmap's session 6); a typed custom offset; the templates page's rows and
delete confirm (Tier 4); the two wordings for seven days ("A week before"
in the menu, "7 days before" in the rows); the quick alarm growing with the
keyboard, as every content-tall sheet with a field does.

## Addendum 2026-10-03 — Tier 3 of the UI language: the agenda day list and the setup sheets

Record: `docs/calendar-language-tier-3-roadmap.md` (D1–D22, the spec per
surface, the slice ledger). Plan: `docs/calendar-language-adoption-roadmap.md`.
Canvas: "Day List Mocks",
https://claude.ai/artifact/483vfCNb6m6GwBvq441pvW. Rules: the
`calendar-events` skill (the day list, the category editor, the fasting
sheets, the colour bullet), `ui-language` (the primitives, the filler shape)
and `calendar-ui` (the ids, the nav).

**Why.** Eight surfaces, each reached from a migrated one — the Upcoming
summary cards open the day list, the category picker opens the category
editor, the Look sheet embeds the swatch strip and opens the colour picker,
The Fasting settings page (the settings rework's S4, 2026-10-31, reached from one row on Calendar settings, the hub and the guide) opens the two fasting sheets, and Calendar settings the removed-holidays
sheet, the appearance page opens the palette — still spoke the older chrome
(the stock drag band, centred or oversized titles, `Card`s, `ListTile`s,
`ChoiceChip`s, `FilterChip`s, `SegmentedButton`s, outlined fields, a bottom
Cancel / Select bar). None carried a semantics id or was walked by a saved
flow, and three had no widget suite. The device walk before any code found
more than chrome. The day list had no close button and two segmented buttons
of different widths; its month count sat about 100 px short of the day
counts because an invisible "Whole month" kept its width; and at German
200 % the period title cut to "Oktober 20…", the weekday row was clipped
through the middle and **two-digit day numbers wrapped and lost their second
digit**. The category editor drew its name counter in the warning colour and
moved every swatch one place in edit mode. The fasting chips widened when
selected and reflowed the run under the finger. The fasting style's default
swatch could not be told from the #8E24AA swatch beside it. Removed holidays
had no close, and at German 200 % its Restore button squeezed a holiday's
name into an 80 px column. The palette had two add controls and announced
all eighteen built-ins as "Built-in color". The swatch strip came in three
densities. And eight messages were raised through `CustomSnackbar` from
inside a sheet — drawn on the page under it, where nobody saw them.

**The owner's three decisions** (asked as lettered options on the canvas,
each answered with the recommended one; D4–D22 were taken as recommended):

1. *List / Month / Year is a standalone chip row pinned under the header*,
   and the year scope a second chip row at the top of the year body — the
   grammar Tier 2 set for a short exclusive choice. A menu row would cost a
   tap per switch and scroll away with the body; keeping the two segmented
   buttons would have made this the one sheet still drawing them.
2. *The card's own line* (its count and window) *stays, as a caption pinned
   under the header* in every mode: it is what says which card the sheet
   stands for, and a second line inside the 48 dp header was rejected in
   Tier 1.
3. *Every day is one group* — a read row ("Today · 2 entries") over one
   picker row per entry — rather than uppercase day labels: the read row
   keeps 15 px text where an 11 px section label would wrap a long German
   date over three lines at 200 %.

**How it was built.** Tier 2's method. Slice 0 changed no app code: eight
robots (`test/widgets/support/`: `DayListRobot`, `CategoryEditorRobot`,
`FastingScheduleRobot`, `FastingStyleRobot`, `RemovedHolidaysRobot`,
`PaletteRobot`, `SwatchRobot`, `ColorPickerRobot`) went between the suites
and the widgets, the existing suites moved onto them with names, order and
expectations unchanged, and three new suites pinned what the category
editor, the fasting style sheet and the removed-holidays sheet did. Each
rebuild rewrote only its robot; a test body changed only where the record's
§4.2 names a deliberate change. Slice 1 built the primitives, the ids and
the copy; slices 2–5 rebuilt the surfaces; slice 6 swept what was left of the
old UI and four dead keys.

**What shipped.**

- *The day list* (`AgendaDayListSheet`) is a **filler**: the form sheet's
  fixed box at `FormMetrics.sheetHeightFactor` without its guard, the Dates
  sheet's and the icon picker's shape (its 0.88 retired), so the sheet never
  changes height between List, Month and Year. Route drag, **no `PopScope`
  and never `FormSheetFrame`**: back and the scrim still pop `null` while a
  year tile has drilled into a month. The header is ✕ (`cancel`) · the
  card's title · an empty trailing slot — a row tap pops with its day and
  the pencil pops the edit intent, so there is nothing to confirm — and the
  ✕ is **replaced** by ← "Back to months" while drilled, never joined. Under
  it, pinned, sit the card's subtitle as a caption that wraps freely and the
  List / Month / Year chips. The header carries no hairline: with the
  caption and the chips between it and the scrolling body, a rule under the
  title read as stray. Every day is one group — its read row
  (`FormPickerRow(onTap: null)`: `dayHeaderLabel` and the attendance count)
  over one picker row per entry, with the `EventAvatar` leading, the agenda
  row's subtitle as the caption, the pencil as the second target and no
  chevron (a tap selects a day; it navigates nowhere), a missed entry faded
  at `CalendarColors.missedEventAlpha`. Month separators are section labels
  when the listed days span more than one month. In month mode a picked
  day's read row carries ✕ "Whole month" as its second target, and the
  month-level header is gone — the nav already carries the month's count,
  and that header was the row an invisible button misaligned. Empty states
  are the picker's no-match caption. Behind the rows nothing changed: the
  two scopes, `_initialMonth`, the `AgendaMonthStore`, the resolvers, the
  prewarm, the haptics, the jump picker, the `_popped` guard, and the mode
  persisted by a chip pick alone. `AgendaDayListRowView` stays in the tree for the overview
  page only (D10: the overview is a page, and its idiom is Tier 4's call);
  `buildAgendaDayListRows` and `agendaDayListCountLabel` stay shared. Ids:
  `day-list-close` / `-back`, `day-list-mode-list` / `-month` / `-year`,
  `day-list-scope-upcoming` / `-calendar-year`, `day-list-whole-month`,
  `day-list-body`, the nav's `day-list-nav-previous` / `-next` / `-today` /
  `-title`, and each summary card's "Show every day" button
  `agenda-card-days-<key>` — the card itself is not restyled.
- *The shared pieces*, which the overview page took in the same change with
  no behaviour change there. `AgendaPeriodNav` gained four optional
  identifiers (null on every nav but the day list's) and a title that may
  take two lines (`FormMetrics.periodTitleMaxLines`) in a box as tall as
  the tallest title the row will show: the new optional `month:` names the
  month a month nav heads, and the box is measured over that year's twelve
  titles — the Dates sheet's idiom — so paging never moves the grid; a year
  nav passes nothing and measures its one title. The twelve are laid out
  once per key and remembered in a bounded static cache (the review, below),
  so a rebuild lays out only the shown title. Its count is a node of its own
  and shrinks to fit one line (both from the device pass, below).
  `AgendaMonthGrid` reads the page's weekday row through
  `CalendarDaysOfWeek` (Tier 1's deferral) and its row height through
  `CalendarDayCell.rowHeightFor` instead of a copy of the formula. And
  **`CalendarDayCell` draws its day number on one line, fitted into the
  chip** (`FittedBox(scaleDown)`, never wrapped, the chip's geometry
  unchanged): the page's own cells wrapped at 200 % too — a wrapping `Text`
  in a fixed 34 px chip, with no text-scale clamp anywhere on the page — so
  the fix landed in the cell, for the page, the Dates sheet, the appearance
  preview and the mini grid at once.
- *The category editor* (`CategoryEditorSheet`) is an unguarded sub-sheet in
  the quick alarm's shape: ✕ · Create / Edit category · Save as a
  `FormHeaderTextButton` (the filled Save stays the event editor's), over
  one group. A custom category's name is a `FormTitleRow` with the draft's
  avatar as its live preview and the counter from `kCategoryNameCounterFrom`
  (30, of `kCategoryNameMaxLength` 40). The duplicate warning ("… already
  exists", or "… already exists but is hidden") is the row's own line in the
  error colour under the field (`FormTitleRow(warning:)`), sharing the
  counter's line, and still never blocks Save. A built-in's localized name
  is a read row with "Built-in category" as its caption — its stored name is
  never the field's to edit. Then the Icon row, which drops the focus before
  the picker opens, and the swatch strip with no default dot. **No delete
  was added**: the categories page's row menu owns delete (Tier 4's
  surface), and the master's line had described a control the editor never
  had. The save is still written inside the sheet before the pop; a failure
  re-enables Save and says so over the sheet.
- *The fasting schedule* (`FastingScheduleSheet`) still applies live: ✕
  with the `close` tooltip, an empty trailing slot, dismissing never
  discards. The weekdays and the months are standalone rows of multi-select
  chips whose width never changes with their state; under each, Select all
  and None are action rows disabled in place when they would change
  nothing; each scope is a labelled chip pair whose caption is a
  `FormCaptionSlot` over both hints, showing the selected scope's, so the
  rows below never move (the scope row stays with all twelve months
  ticked). The exception dates are two picker rows — Dates I don't fast ("Days off" until 2026-10-31, N111), Extra fast
  days — reading the count back and opening the Dates sheet additively as
  before; at the cap of 200 the row reads "Limit reached" and is disabled
  whole. Each is followed by one sub-row per date with a ✕.
- *The fasting style* (`FastingStyleSheet`) applies live too. The preview
  leads, drawn on its group with no `Card`, its sample number fitted on one
  line so the 44 × 52 cell cannot overflow at any scale. Then Show on the
  grid and Order in the day panel as two menu rows (the placement hint
  went: a row reading "After holidays" needs no sentence); the Icon row with
  a reset as its second target while an icon is set; the strip, whose
  default dot now draws its glyph (`format_color_reset_rounded`) so the
  fasting violet is told apart from the #8E24AA beside it; Custom title, a
  row opening `AppDialogs.textInput` with the computed period name as the
  field's hint ("Default" is the row's value while none is set, and a ✕
  clears one); and Description, a row opening `EventDescriptionSheet` on
  `kFastingDescriptionMaxLength` (500), its markdown read back as plain text
  clamped at two lines. A confirmed dialog or Done writes at once and a
  cancel writes nothing, so the 400 ms debounce and its dispose flush went
  with the inline fields. What is persisted did not change.
- *Removed holidays* (`RemovedHolidaysSheet`): ✕ · Removed holidays · an
  empty slot; one group of read rows — the holiday's name, its date — with
  Restore as the second target. A restore that throws re-reads the list (a
  delete that threw may or may not have landed) and says
  `holidayRestoreFailed` over the sheet.
- *The palette* (`ColorPaletteSheet`): YOUR COLORS carries "n of 24" as its
  label's own trailing count; each custom colour is a row on `FormRowShell`
  — drag handle, swatch, hex, a delete button — that recolours on a tap and
  lifts by its handle or a long press anywhere; one Add color row closes the
  run, disabled in place at the cap (the header `+` and the body's second
  add button are gone); BUILT-IN COLORS is a read-only strip of the same
  dots, each announced by its hex; Reset colors is a destructive action row
  last, dimmed while nothing is custom, and says `colorPaletteResetDone`
  once it has run. Delete and reset keep `AppDialogs.confirm(isDestructive:
  true)` — the open app-wide dialog decision.
- *The swatch strip* (`ColorSwatchPicker`) has one geometry in every sheet
  that embeds it — the Look sheet's, hoisted as `FormSwatchRow`
  (`FormMetrics.swatchSpacing`, every colour shown, never collapsed) — while
  the appearance page keeps its own spacing and its collapse. Its long-press
  menu is a popup of `FormMenuItemRow`s (Edit color · Delete color · Manage
  colors) hung from the dot at the preset ⋮'s floor, and **its delete now
  asks first**, as the palette's always did. It drops the focus before every
  sheet and menu it opens, raises its two refusals (the palette full, the
  colour already in it) through `OverlaySnackbar` over whichever sheet
  embeds it, and its default, add and manage dots carry `swatch-default` /
  `-add` / `-manage`.
- *The colour picker* (`ColorPickerSheet`) took the chrome only: ✕ · Custom
  color · Select in the header, the Square / Wheel choice a chip row at the
  top of the body (the icon-only segmented toggle in the title row and the
  Cancel / Select bar are gone), the before/after dots on 48 dp targets,
  "Copied" over the sheet. The geometry box, the slider, the hex field and
  every picking rule are untouched, so the markdown colours page — its one
  caller outside the calendar — is unaffected, and is now pinned by
  `test/pages/markdown_colors_page_test.dart`.
- *Messages and focus.* All eight `CustomSnackbar` sites inside a sheet
  moved to `OverlaySnackbar`, and the focus is dropped before every picker,
  dialog and sheet these surfaces open.

**Primitives.** `FormSwatchRow` (the strip as a row of a group: plain
indent, the strip's own air, and a `Semantics(identifier:)` container —
never a merge over its dots — carrying `look-color` on the Look sheet and
`swatch-row` elsewhere); `FormSectionLabel(trailing:)` (a count in the
label's own capitals at its end, one node with the label);
`FormPickerRow(handle:)` (a `FormDragHandle` in a 48 dp slot flush with the
row's start and the content at the glyph column — the saved filters'
geometry; with a `leading`, as on the palette's rows, the text starts past
it and the hairline takes the title indent) and
`FormPickerRow(captionMaxLines:)` (a glyph row's caption clamped like a
value); `FormTitleRow(warning:)`. Five
`FormMetrics` names: `swatchDiameter` (44), `swatchSpacing` (2),
`swatchRowTopPadding` (8), `swatchRowBottomPadding` (12),
`headerCaptionBottomPadding` (8). Two constants files in the
`event_title.dart` pattern: `lib/constants/category_name.dart`
(`kCategoryNameMaxLength`, `kCategoryNameCounterFrom`) and
`lib/constants/fasting_style_limits.dart` (`kFastingTitleMaxLength` 120,
`kFastingDescriptionMaxLength` 500). `ColorSwatchDot` takes `identifier:`,
and its bare form — the palette's built-ins — lays out in the 48 dp
footprint with its hex as its node's label. The Look sheet's `_PaletteRow`
and `_LookMetrics` are gone, and the strip's own drawing numbers live in a
private `_SwatchMetrics`. Every height factor these sheets carried of their
own (0.88, 0.85, 0.6 and three of 0.86), every generic `AppSpacing` read and
every `CustomSnackbar` call left the nine sheet files.

**Copy.** Two keys added in three locales: `colorPaletteResetDone` ("Palette
reset") and `holidayRestoreFailed` ("Couldn't restore the holiday"). Four
retired, each after a grep found no reader: `colorPaletteEditHint`,
`fastingPlacementHint`, `categoryColor`, `colorPaletteBuiltIn`;
`colorPaletteDesc` (the appearance page's search keywords) and
`colorShowAll` (the collapsed strip's "more" dot, still the appearance
page's) keep their readers. `fastingColorDefault` and `calendarCellStyleDesc`
lost their British "colour" — the app's English is American everywhere
else. `resetToDefault` was defined twice in every ARB, the later "Reset to
Default" in effect; one entry is left, "Reset to default" (ro "Resetează la
implicit", de unchanged), read at five places: the Markdown Shortcuts
page's reset item, the Look sheet's icon reset, the fasting style's icon
reset and title clear, and the event editor's Absent-from clear.

**QA.** The fixture gained a suppressed German built-in (Christmas Day on a
relative day, `{{today+60}}` — the placeholder grammar has no fixed
calendar date, and `suppressedHolidays()` lists a suppressed built-in
whatever its date) and one custom colour (#3F51B5), so the removed-holidays
row, the palette's rows and the swatch menu are reachable;
`test/qa/calendar_fixture_test.dart` pins both. Six flows joined:
`17_day_list` (the agenda's event rows set to one card per category, the
Strength card's days opened by its id, List · Month with today picked and
Whole month · Year in both scopes · a tile drilled and ← back · List, then
the agenda's filters reset), `18_category_editor` (the Strength edit form
and its icon picker, the create form's duplicate warning),
`19_fasting_schedule` (through Calendar settings' Fasting row onto the Fasting
settings page since 2026-10-31; a weekday toggled twice, the weekday scope's two
hints, the exception rows, Dates I don't fast into the Dates sheet and out),
`20_fasting_style` (the grid menu's four items, the title dialog's hint and
its Cancel), `21_removed_holidays` (the seeded suppression restored and the
empty caption — it consumes the seed, so a lone re-run needs `qa relaunch
--fresh --seed`) and `22_palette` (the custom row's three ids, Add color
into both picker modes, the Look sheet's swatch menu by long press). The
QA tool's `scroll-to` now settles on the agent path until no frame is
scheduled (`_flingSettleMs`, 2500 ms at most, returning the moment the
frames stop): the swipe op settled for at most 500 ms and a fling under iOS
physics outlived it, so the row a flow had found ended at the viewport's
edge and the next tap's pointer-down stopped the list instead of pressing
the row (`15_templates` on the iPhone 17 Pro simulator, which on that
874 dp screen also scrolls its name back before an `expect`).

**Device pass** (the iPhone 17 Pro simulator, 2026-10-03): the seventeen
saved flows green after the tool's fix above and the scroll-back in
`15_templates` (15 of 17 before — `16_alert_defaults` had failed only
because `15_templates` left the app on the settings page), then all
twenty-three green twice, `qa errors` clean after both runs and after the
matrix, and every id of the record seen on its control in the dumps. The
matrix — dark, German, 200 % and then 130 % — shot every surface: "Oktober
2026" on two lines over its count, the weekday row and every two-digit
number whole, "Weihnachten" with its date and Restore whole, the schedule's
chips whole and its scope chips growing in place. **Found and fixed** in
`AgendaPeriodNav`, with two cases in its suite: the count had no node of
its own under the day list's `day-list-body` container (in the
Calendar-year scope the body itself was announced as "33 entries · 1
missed", before the scope chips), and at German 200 % it cut to "32
Einträge · 1 verpa…" between the chevrons and the today slot. It is now a
node of its own and shrinks to fit — the cell's `FittedBox(scaleDown)`
idiom — inside a box of its one-line height, so a month with a longer count
is no taller. Not verifiable on the simulator: anything Android-only (the
navigation bar's colour, Gboard's inset).

**Review.** A fresh read-only reviewer read the working tree against
`a13c8ff` and confirmed no defect: every line of the record's
must-not-change list held against the old and the new code, every new
primitive parameter is optional (existing callers build the same tree),
every id is present, unique and on its control, no retired key has a
reader. Of its ten gaps, three went to a fix round the same day. The month
nav laid out its year's twelve titles — thirteen `TextPainter`s with the
shown one — on every rebuild, and every `setState` of the day list or the
overview rebuilds it; the tallest of the twelve now lives in a static
`LruCache` (`lib/utils/lru_cache.dart`, `AgendaPeriodNav.yearTitleCacheSize`
32) keyed on everything that lays them out — locale, year, width, text
scaler, style, direction and line limit — static so that it outlives one
opening of the sheet and serves the overview's nav too.
`FormPickerRow.handle`'s doc described the no-`leading` geometry only. And
the strip's two refusals took the overlay bar's 4 s default where the
palette sheet shows the same two messages for
`AppConstants.snackbarErrorDuration` (3 s). Noted and left: the day list's ✕
pops outside the `_popped` guard, as every sub-sheet's ✕ does (a route
animating out ignores pointers); the German 200 % day-list case proves the
two-line box, not a whole title (the device pass proved that); the hex
field's id folds its decorator's label into the field's node (the
`FormSearchRow` precedent); the overview's weekday row and nav title
changed with the shared widgets, by design. The fixed build was re-checked
on the simulator: `00_open` and `17_day_list` green, "Oktober 2026" on two
lines over "8 Einträge" with the row's height unchanged, the year count its
own node.

**Tests.** `flutter test` went from 6670 passed / 7 skipped (the baseline
on the Mac) to 6810 / 7 / 0 (6807 after the device pass, three more from
the fix round). The new ones: the three new sheet suites,
`agenda_period_nav_test.dart`, `agenda_month_grid_test.dart` and
`test/pages/markdown_colors_page_test.dart`; new cases in the day-list,
schedule, palette, strip, picker, `form_rows_test` and clearance suites —
every sheet of the tier has its clearance case; and German at 2.0 on a
360 × 780 surface with no layout error for every sheet.
`PublicHolidayService` cannot be faked and reads on a background isolate,
so the removed-holidays suite drains every read through `runAsync` (its
robot owns that) and makes a restore throw with a `BEFORE DELETE` trigger
it installs and drops.

**Deferred** (the record's §8): the overview page's rows, its own copy of
the old month header and its Year / Month / List order (Tier 4, with
`AgendaDayListRowView`); the confirm dialog's style (the open app-wide
decision); a two-line header at 200 % (the owner's open call since Tier 1 —
"Kategorie bearbeiten" ellipsizes); the Upcoming year tile reading "Nov 2026
· 0" for a window that ends on the 1st (the agenda's window, raised for
Tier 4); the jump picker's day wheel; the colour picker's outlined hex
field; the appearance page's own strip and preview; the Text colors page;
Calendar settings' "Holiday set" row; the Markdown Shortcuts page at German
200 %; "Termin" beside "Ereignis" in the German copy; `OverlaySnackbar`'s
fixed 80 dp offset, which keeps "Holiday restored" over the one-row sheet's
header for its 2 s (app-wide, so `21_removed_holidays` waits it out);
`YearMonthTile`'s titles ellipsizing beside their counts at German 1.3 and
2.0; and three clamps kept by the language's own rules — the fasting
preview's one-line sample title, the day list's two-line entry captions and
the sheet headers' titles.

## Addendum 2026-10-11 — the overview's List mode: a period, the day list's rows, exact extents, a scrubber

**The report.** The owner asked for the overview's List mode to become "a
lot more useful": a date picker that selects ranges, "more things that help
with a huge list view", and a deep performance review. The record is
`docs/calendar-overview-list-roadmap.md` (D1–D11 delegated to the lead, the
recommended option each; T1–T11 the lead's technical decisions; §9 the
ledger per slice); the mock https://claude.ai/artifact/GpAs4MTkY1Vc4gY9wyBhnq
(revision 2, after the owner found the first revision's centered period
nav between two chip rows out of place and asked that every component
respect the language). An independent review before the design (§1.3,
R1–R21) confirmed, among others, that a row tap from the view-menu path
popped the overview itself (`_collapseOnto` → `navigator.pop()`), that a
store run longer than twelve months was only asserted and silently
truncated in release, that every keystroke dropped every cache and
re-expanded the year's recurrences, and that the rows had no extents (a
far `jumpTo` laid out 6 346 rows in 13 s at 10 000 events).

**What shipped** (seven slices on `a4f783a`, uncommitted on the day):

- **The chrome in the language.** The title's view menu carries a second
  radio group Year · Month · List (`CalendarViewMenu(presentation:,
  onPresentationSelected:)`, the calendar's own pattern for its formats); a
  tune button before the ⋮ opens `OverviewOptionsSheet`, a live-apply
  sub-sheet with Order (oldest / newest first), Rows (every occurrence /
  one per event) and Missed only, the badge counting restrictions; one
  filter group — `FormSearchRow`, a Categories picker row reading back
  through `namesReadBack`, and a Period `FormMenuRow` (This year · Last 12
  months · Last 90 days · All time · Custom range…) — with the listed count
  as the group's caption slot. List mode carries no nav; year and month
  modes keep theirs. The `SegmentedButton`, the raw `TextField`,
  `CategoryFilterTile` with `_CategoryAvatarCluster`, `AgendaDayListRowView`
  and `overviewEmptyYear` are gone.
- **The period** (`lib/models/overview_period.dart`): a year, a rolling
  preset or a custom span, resolved to a date-only UTC `DateRange`; All time
  reaches from the first event year to today (the list is the log; the
  future is the agenda's); a preset persists (`calendar_overview_period`),
  a custom span or a year set by year mode is session-only; year paging
  sets the period to that year, a rolling or custom period survives a mode
  switch and year mode shows its first year.
- **The range picker**: `CalendarDatePickerSheet.pickRange` — a third mode
  of the Dates sheet (✕ · Period · Apply, the span and its day count in a
  two-line caption slot, Month and Year views only, two taps on the grid
  or two tiles on the year view for whole months, the band at the avatar's
  alpha behind the chips, `CalendarDayCell.chipTop` named for it). The
  Upcoming agenda's "Custom range…" opens it instead of Flutter's Material
  dialog (now seeded empty when no range is pinned). The span grammar
  lives in `lib/utils/date_span_label.dart`.
- **The rows**: `AgendaDayListRowBuilder` — the day list sheet's three row
  builders hoisted, so the sheet and the page render one piece of code;
  month section labels carry their counts on the page; three additive
  primitive changes (`FormLabelValue.wrap`, `FormPickerRow.singleLine`,
  `FormSectionLabel.singleLine`, the stacked caption honouring
  `captionMaxLines`) give every page row one geometry per kind.
- **Exact extents**: `_RowExtents` measured from an `Offstage` probe before
  the list's first build, a `ListView.custom` whose delegate reports the
  exact max scroll offset, `_ListLayout` prefix sums; the far jump went
  from 13 237 ms / 6 346 row builds to 45 ms / 15 builds; the pinned month
  label (shown once the group's own row has passed the top); anchoring by
  the first visible row across emits; landing on today on open, on a
  switch into List and on every period / query / order / rows change.
- **The query as a post-filter**: `EventQueryMatcher`
  (`lib/utils/event_query_matcher.dart`, extracted from the scan's
  candidate pass and per-day match with its fold caches; the scan calls it
  too, parity proven on the six fold-budget and agenda suites); the store
  is query-free, filtered buckets serve list, month and year modes; a
  keystroke pause costs 0 `occursOn` calls (385 before, after a full
  rescan of the year).
- **Long periods**: `AgendaMonthStore` chunks every run at twelve months;
  the page resolves `OverviewListMetrics.syncMonths` (24) in the frame and
  `batchMonths` (12) per event-loop turn under a generation token, paused
  while a page covers the overview; "Loading more…" as the tail; the cap
  at `maxEntries` (20 000) listed entries with its own caption. All time
  over eight years of 10 000 events: 59 ms in the frame, 51 ms in the turns.
- **The scrubber**: `ListScrubber` (`lib/widgets/list_scrubber.dart`), a
  48 dp translucent lane along the right edge whose vertical drag maps to
  the scroll extent, a month bubble on `menuSurface`, the list's
  `Scrollbar` owned (thumb visible while scrubbing, `interactive: false`);
  numbers in `FormMetrics.scrubber*`.
- **The row tap**: `AppNavigator.toCalendarOccurrence` pushes an unstamped
  calendar (`occurrenceCalendarRouteName`) over the overview instead of
  collapsing onto the one beneath; a second tap is served by that calendar
  in place (`servesCalendarOccurrence`, `ensureVisualUpdate` after the
  post-frame registration); launch restore never replays it. Back returns
  to the list anchored where it was.
- **The small fixes**: R3 (the fade's `RangeError`), R5 (`occurrenceRevision`
  while searching), R7 (the prewarm only in year mode for a year period),
  R15 (one rebuild on return), R16 (a month header always), R17 (`_today`
  re-read), R18 (the keyboard drops on drag), R19 (pending work cancelled
  under a cover), month mode's section header on the builder (its 25 px
  overflow gone).

**Guards.** `OverviewRobot` and `OverviewOptionsRobot` in
`test/widgets/support/`; `calendar_overview_page_test.dart` (the `list
mode`, `resolution between frames` and `the scrubber` groups beside the
header group), `overview_options_sheet_test.dart`, `list_scrubber_test.dart`,
`agenda_day_list_rows_test.dart`, `overview_period_test.dart`,
`calendar_overview_settings_test.dart`, `event_query_matcher_test.dart`,
the range group of `calendar_date_picker_views_test.dart`, the chunking
cases of `agenda_month_store_test.dart`, three clearance cases, and
`overview_list_benchmark_test.dart` (tag `benchmark`: scan and build
budgets asserted, timings printed). Flows: `05_overview` through the menu's
ids, `23_overview_list` new. The suite went from `+7317 ~7 -1` to
`+7498 ~8 -1` over the slices (the one failure the known Windows-only
`host_devices_test` case).

**Left on purpose** (the record's §8): the detail sheet over the list
without navigation (the calendar's detail loop and its twelve page-private
dependencies would have to move into a shared controller); a stepping nav
for a span; `toCalendarQuickAlarm` matching stamped calendars only; store
eviction; lazy bars; lighter entries; fading through colours instead of
`Opacity`; a cross-year search index; sharing a period as text;
collapsible months; per-category totals; more presets; saved views.

## Addendum 2026-10-13 — the overview after the first phone use: the mode chips, the Period row in every mode, the detail sheet over the list

**Why.** The owner committed the List-mode rework (`c4f5697`) and opened it
on the phone: the twelve-month tiles seemed gone, the Period row was
disabled, and back after a row tap landed on a calendar. Three delegated
decisions had each traded a visible thing for a tidier one. D8 · A had put
the Year · Month · List switch into the title's view menu — and the mode
persists, so a page left in List, or dropped into Month by a tile tap, had
no way back on screen. D11 · A had disabled the Period row in Month mode and
let it only page the year in Year mode. D1 · A had pushed a calendar to host
the detail sheet, so one back closed the sheet onto that calendar. The
record's §2.3 holds the three decisions that replaced them (D12–D14, the
recommended option each).

**What changed.**

1. **The switch is a chip row on the page.** A `FormChipRow` under the bar at
   `FormMetrics.bodyTop` — the day list sheet's own row — Year · Month · List
   in the page's order, the ids `overview-view-*` unchanged; the title menu
   carries pages only and `CalendarViewMenu` lost `presentation`. The page
   overflowed by 50 px at 360 × 780 × 2.0 with the keyboard up, so the row
   folds in sync with the keyboard inset over its own height
   (`_chipRowHeight`, `bodyTop + chipTapTarget`; the keyboard-coupled grid's
   precedent) through a `Builder` above the `Scaffold`, and leaves semantics
   and hit testing once folded; it follows the page's own keyboard only
   (`ModalRoute.isCurrent`), so the editor's keyboard leaves the row whole
   behind its sheet. The parts are built before that `Builder`, so a
   keyboard frame rebuilds no tiles and no rows.
2. **The Period row is live in every mode.** In List mode a pick lists it as
   before; This year in Year mode pages to this year as before; every other
   pick outside List mode resolves the period first (the Dates sheet's range
   mode for Custom range…, a cancel changing nothing) and then lists it in one
   `setState` (`_listPeriod`), landing per D7 and persisting both the mode and
   the period.
3. **A row tap opens the detail sheet over the list.** The calendar page's
   trip through an event's sheets — the detail loop with its `afterKeep`
   guard, the editor's save path with its one message, the quick description
   edit, the explicit dates, skip, the linked note and wiki links — moved
   whole into `EventSheetsFlow` (`lib/controllers/event_sheets_flow.dart`),
   owned by both pages, holding no `BuildContext`, writing only through
   `context.read<CalendarBloc>()`, one `SheetGuard` slot per page
   (`lib/utils/sheet_guard.dart`). The overview blurs, finds the event by id
   in the bloc's list and opens the sheet in place; a per-event row opens on
   its last day; the list stays mounted under the modal sheet, the bloc's
   states parked while the trip holds the guard and adopted once when it
   ends, so a tick in the sheet re-resolves nothing (the review's finding 7).
   The overview serves `AlertKeepNotice` — it counts the Keep and, while the
   notice is still pending, reloads the bloc, never taking the notice: a
   calendar beneath has taken it first when the flag is down, and otherwise
   the flag waits for the calendar an Open event pushes, whose deferral of
   its initial target the review's finding 1 showed a taking overview would
   have defeated; `getCalendarOverviewSettings`
   returns the markdown palette the sheet reads. `AppNavigator.toCalendarOccurrence`
   stays the alert paths' and still pushes an unstamped calendar over an
   overview.

**The lesson.** A control the owner looks at on every visit belongs on the
page; a menu is for what is set once. And the "rework of its own" the
2026-10-11 addendum deferred was one slice once someone noticed that the
overview already reads the app-wide bloc. The gate, the device pass and the
review's findings: the record's status line and §9.

## Addendum 2026-10-13 (second) — the overview's List mode steps through time, counts per category, keeps saved views and marks presence from its rows

**Why.** The same day the owner took three items out of the rework's
Deferred section and added a fourth: chevrons that shift the period by
its own length, the kept count per category under the count, named views
that bring an exact list back in one tap, and marking a day present or
missed without the detail sheet. The decisions (record §2.4, D15–D18) were
delegated to the lead; the recommended option stands for each.

**What changed.**

1. **The period band.** List mode draws the `AgendaPeriodNav` Year and
   Month modes already have, under the filter group: ◄ the period's label
   with the count as its subtitle, the Today slot, ►. A step shifts the
   period by its own inclusive length (`OverviewPeriod.stepped`): This year
   to the neighbouring year, a rolling preset or a custom span to the span
   of that length beside it — a stepped preset is a custom span and is
   shown as one, Custom range… checked in the Period row; All time does
   not step. The Today slot returns to the period as picked (`_home`, set
   by every pick and never by a step or by Year-mode paging); a step never
   persists, so a closed app reopens on the pick. The title opens the
   range picker. The three navs share one title box
   (`AgendaPeriodNav.titleTemplates`: the presets, a year, two spans on
   the locale's widest month, the year's twelve month titles), so a mode
   switch moves nothing. The band folds with the keyboard as the chips do.
2. **Per-category totals.** A two-line caption slot under the nav in every
   mode: the kept count per category in catalog order, three named then
   "+N more"; under Missed only (List and Month) the missed ones instead;
   Year mode counts from the tiles' marks. The slot's geometry never
   changes.
3. **Saved views.** `overview_views` (schema v41), the saved filters' shape
   one for one: a Drift table with the v29 CRDT block and soft deletes, a
   DAO, `OverviewViewService` (fifty views at most), the backup key
   `overviewViews` (additive; an absent key leaves the table; the archive
   version unchanged), `OverviewViewSheet` with the saved filters' chrome
   behind a bar button beside the tune button, selected while the shown
   list equals a saved view. A view holds the period (a custom span
   included; "This year" stays rolling through its own kind, a paged year
   pins its number), Order, Rows, Missed only and the categories allowlist
   — not the query, not the mode; applying one switches to List mode and
   persists each part as a pick would.
4. **Mark presence** *(retired 2026-10-17 — the addendum of that date: the
   day panel's button on the row)*. A session-only switch in the options
   sheet; while
   on, a tap on an entry row in List mode (every-occurrence rows) or Month
   mode toggles the day's presence through `SetOccurrencePresence` —
   explicit statuses, the day panel's words as the row's hint, the row's
   dimming and the header's counts as feedback, a long press still opening
   the sheet (`FormPickerRow` gained `onLongPress` and `hint`); the tune
   button reads selected while marking can act, and the switch is disabled
   while the missed display is hidden (a mark would remove its row with no
   way back). A mark re-resolves only its month (`AgendaMonthStore.forget`
   and the page's pending marks): the review found that dropping the whole
   store on a presence bump shrank a long period's list under the finger,
   so a second tap could mark the wrong day. A skip is not presence; the
   `isMissed` rules are untouched.

**What the device pass taught.** The Period row's value is one line now
(`FormMenuRow.singleLine`): a stepped span wrapped it under its label at
200 % and the whole band moved under the finger that had just tapped ◄.
In Month mode the Period row reads the month's year, as Year mode reads
its year. And the overlay snackbar's box, a coloured `Material`, had been
swallowing every tap inside it — on a short sub-sheet that strip covered
the header's ✕ right after "Saved as …", so the sheet could not be closed
until the message timed out; the box lets taps through now outside its
text and its ✕. The Romanian title became "Sumar": with three bar actions
"Prezentare generală" no longer fit at text scale 1.0. And the flow's
second failure uncovered a Flutter framework bug: a sheet that resizes
while the dialog above it is still animating out keeps its nodes' old
semantics geometry, so TalkBack and the harness aim at where the ✕ was;
`FormSheetSemanticsRefresh` on the views and the saved filters sheets
re-marks the subtree once the route above has left (the ui-language
skill's `references/sheet-chrome.md` has the mechanism).

**The price at the extreme cell:** at German 200 % on a 360 × 780 phone
the band leaves the list a 50 dp viewport (the record's §8). The review,
the device pass and the gate: the record's status line and §9.

## Addendum 2026-10-14 — the overview's third follow-up: one period control, the filter rows off the page

**Why.** After a day with the mode chips the owner found Year mode
crowded and asked for the year's months to be seen better, and for the
"datepicker" (the nav band) and the period picker to become one control.
The tree agreed: on a 360 × 780 phone the chrome above the first month
tile was 404 dp — the chip row, three filter rows, a nav whose title box
was two lines in every mode because the List nav's date-span templates
were measured into all three, and a two-line totals slot — against the
504 dp the twelve tiles need, so the last row of months sat below the
fold (the 952 dp emulator had hidden it). The decisions (record §2.5,
D19–D25) were answered with the recommended option each; the mock is
"Overview mock" (https://claude.ai/artifact/GSMUfABr93vsP1cyknoGsp).

**What changed.**

1. **The nav's title is the Period menu** (D19). In every mode a tap on
   the title opens the Period row's five items — This year, Last 12
   months, Last 90 days, All time, Custom range… — anchored under the
   title through the same `showFormMenu` the form rows open theirs with
   (`FormMenuRow._open`'s body, hoisted into `form_menu_item.dart`). A
   pick does what the row's did: in List mode it is the period; This year
   in Year mode pages to this year; any other pick outside List mode
   switches to List on that period. The Period row is gone, and with it
   the month/year jump picker the title used to open in Year and Month
   mode (D25): ◄ ► page, the Year chip's tiles are the month jump, and
   Custom range…'s year view picks whole months. `AgendaPeriodNav.onTitleTap`
   now hands the title's own context to the caller so a menu can be
   anchored to it; the day list's navs ignore it.
2. **The title box is measured per mode** (D20). Year's box is the year's
   one line, Month's the twelve month titles (the day list's rule), List's
   the span templates — so Year and Month are one line at text 1.0 and
   only a List span wraps. A mode switch may change the band's height;
   inside a mode nothing moves.
3. **Search is summoned** (D21). A search button ends the chip row; a tap
   reveals the Search row above the band and focuses it, the row's ✕
   clears, the button again closes the row and clears the query (a
   keystroke still waiting on the debounce included). The button reads
   selected while a query is set. The chips and the band still fold under
   the keyboard, so while typing the button is away and the keyboard's
   back comes first.
4. **Categories live in the options sheet** (D22), its first row, with
   the read-back the page's row had ("All", two names, "+N more") and the
   same picker over it; the tune badge counts the allowlist as a
   restriction, in every mode, since the tiles honour it. The totals line
   on the page reads the chosen categories back.
5. **The totals are one line** (D23): three names then "+N more", an
   ellipsis past the width.

The page in Year mode now has 206 dp above the first tile (the status
bar, the bar, the chip row, a 52 dp nav, a 26 dp totals line) and the
twelve months fit a 780 dp screen with 70 dp to spare; Month mode's grid
starts at 206 too, List mode's pinned label at 226. Ids:
`overview-search-open` added, `overview-period` retired (the menu's items
keep `overview-period-*`), `overview-categories` on the sheet's row; flows
05, 23 and 24 walk the menu from the title. The review, the device pass
and the gate: the record's status line and §9.

## Addendum (2026-10-15): the overview's Year mode as one scroll of years

**The ask.** "Multiple years in the year [mode]… months separated by years
in a continuous scroll… really performant and clean." The record is
`docs/calendar-overview-list-roadmap.md` §2.6 (D26–D30, every recommended
option taken on the owner's "choose for me"), §3.14 the spec, §9 the
ledger; the mock is "Overview years mock"
(https://claude.ai/artifact/HW9tTTqBo1xanRoRr29PUb).

**What shipped (uncommitted).**

- **Years are sections, not pages.** `AgendaYearScroll`
  (`lib/widgets/agenda_year_scroll.dart`) replaces `AgendaYearPager` on the
  overview page only: a `CustomScrollView` whose `SliverFixedExtentList`
  holds one section per year of the span, oldest first, each a flat header
  (`_YearHeader`: the year at `OverviewListMetrics.yearHeaderFontSize`
  22 / 500, the year's `agendaDayListCountLabel` at the right,
  `yearHeaderHeight` 48 measured once per text scale, blank while
  unresolved) over the twelve tiles in rows (`YearMonthTile.columnsFor`,
  the grid delegate's own rule; tiles `Expanded` to the delegate's width
  and 116 tall) and a `yearSectionGap` of 16. The extent is one number per
  width and text scale, so any year is an O(1) jump, the scrubber's
  mapping is arithmetic and the first frame opens on today's year through
  `initialScrollOffset`. The day list sheet keeps the pager, its flash and
  its picker; both surfaces build tiles through one `AgendaYearTileBuilder`.
- **The nav is live.** The title is the year whose header has crossed half
  its height past the top (`AgendaYearScrollController.yearAtOffset`), still
  the Period menu; ◄ ► and Today `animateToYear` (260 ms, ease-out cubic);
  This year jumps through `_setPeriod` as before; a landing reports the top
  year in the same turn.
- **Marks resolve per visible year, one per frame.** The section builder
  reads the page's `AgendaYearTileSource` only; a viewport-driven queue
  (`_wantedYears`: the top year, the visible years, the two neighbours)
  resolves one year per post-frame run under `_resolveGeneration`
  (`_yearFrameOwed` keeps a frame that drew a scan free of another), the
  opening year and a landing's target synchronously before their frame,
  nothing while a landing animates or a page covers the overview; a year
  scrolled past never resolves. A section listens to the source and
  rebuilds alone when its year's version moves; the keyboard rebuilds no
  tile (the tail filler is a `SliverLayoutBuilder`, the delegate one
  instance).
- **The span.** `EventAgenda.yearSpansOf` returns the full bounds and the
  ceiled ones in one pass: the scroll runs from the first event year to
  next year, an open-ended series contributing the later of that ceiling
  and its start year, a bounded series its end, a pinned date its last
  year (D28); List mode, Month mode and the range picker keep the full
  bounds.
- **The scrubber** (D29): the list's lane in Year mode when the span holds
  two or more years, the year in its bubble, a step through `_goToYear`;
  `overviewYearScrubberLabel` "Scroll by year".
- **Ids:** `overview-years`, `overview-year-<yyyy>`; flows 05, 23 and 24
  wait on them and expect the lane.
- **Budgets** (`overview_years_benchmark_test.dart`, untagged counts): a
  hundred-year span opens with at most three sections built and three
  years resolved; a far jump builds at most three; a twenty-year fling
  resolves at most one year per frame; a keyboard animation builds
  nothing; a keystroke scans nothing.

## Addendum (2026-10-15): category alerts and digests — alerts inherited from a category, and one bundled notification on a cadence

Record: `docs/category-alerts-and-digests-roadmap.md` (D1–D23, the S1–S5 ledger in §9); mock https://claude.ai/artifact/3BRnAxW21fH7WsjdD1tPat. Schema v42.

**What the owner gets.** A category carries alerts of its own — "Birthdays: the day before at 09:00, and on the day" — and every event in that category inherits them, the ones that exist and the ones to come, with one switch per event to opt out. And a *digest*: one notification on a cadence (daily, weekly, monthly) that bundles the events of a span for a set of categories — "Birthdays · 3 events this month · Oct 4 · Ana, Oct 12 · Mihai, …" — delivered on Android in the inbox style, its tap opening the overview's list on that span with those categories.

**Category alerts are evaluated, never copied (D2).** `calendar_category_alerts` holds the v40 alert row shape keyed by `category_id`, with the v29 CRDT block; nothing is written onto events. `EventAlerts.effectiveFor(event)` is the one read for what an event's alerts are: its own rows plus the category's projected onto it (`CategoryAlert.toEventAlert(eventId)`, which sets the in-memory `EventAlert.categoryId`), minus an inherited alert that would fire at the same instant as an own one — the key is the offset set the event's shape uses, a timed event `(mode, offsetMinutes)`, an all-day one `(mode, daysBefore, dayMinute ?? the settings default)` (D4 as corrected by the S1 review) — the category resolved the way rendering resolves it (`CalendarCategories.resolve(id).id`, unknown → `other`). `hasAlarm` / `hasReminder` take the event. `calendar_events.category_alerts` (default on) is the per-event opt-out (D3); `replaceForEvent` never stores a projected alert. `EventAlerts.inheritedFor(event, own:)` is the inherited tail alone, for the editor's draft and the hub's imagined rows. A paused category alert (`enabled = 0`, the category editor's master switch) is skipped by the hub and invisible on its events.

**Digests (D8–D11).** `event_digests` is the `overview_views` shape plus `enabled`: `EventDigest {name, cadence daily/weekly/monthly, anchor (ISO weekday 1–7 / day 1–28 / 0), minute, leadDays 0–7 (the sheet offers 0 and 1), categoryIds (empty = every category, archived included — as the overview lists), includeEmpty, enabled, sortOrder}`, one payload codec, forward-compatible: an unreadable or empty payload or an unknown cadence decodes `enabled = false` — nothing arms what nobody configured. The span starts on the fire day plus the lead and lasts one unit (D9): "monthly on the 1st" is the calendar month, "weekly on Sunday evening, from the next day" the week ahead, "monthly on the 25th" the 25th to the 24th. `DigestPlanner` (`lib/utils/digest_planner.dart`) is pure, `now` injected: the next two fires per digest (`kDigestHorizon = (perDigest: 2, maxDigests: 10)`, the first ten enabled in order), `fireAt` through the wall-clock constructor, entries through `EventAgenda.occurrencesInRange` with the allowlist alone, every occurrence a line; an empty span is not armed unless `includeEmpty`.

**Words at arm time.** `digestNotificationContent` (`lib/utils/digest_notification_content.dart`) writes every string on the UI isolate when the entry is armed, through `AlertLabels` (`entryDayLabel` MMMEd, `entryDateLabel` MMMd, `spanLabel`) and the phone's language: the title is the digest's name, else the one category's label, else "Events" / "N categories" (`digestTitleOf` — the same rule the hub and the sheet use); the text is `digestCountPeriod` ("3 events this month", the `=0` form when empty) then the entries inline on dates alone; the expanded lines are "{Sat 4 Oct} · {title}" with `RecurrenceFormatter.countLabel` appended where the event counts, at most five (`kDigestMaxLines`), then "+N more" as the summary. The period phrase is today / tomorrow / this week / next week (weekly, when the span starts on the app's `CalendarWeekStart`, never the locale's) / this month / next month (monthly, when `spanStart.day == 1`), else "from {start} to {end}". `AlertNotificationKind.digest` places those strings and formats nothing.

**Delivery (D12, D16).** Android: a fourth channel `alerts_digest` at default importance (sound, no heads-up; the id and importance frozen, the name rewritten from the current strings at every start), `alertDigestDetails` with `InboxStyleInformation`, category `event`, the single category's avatar as the large icon, no actions, the reminders' group rule (`kAlertGroupKey`, no summary) on Android 16+, `exactAllowWhileIdle`. `AlertGateway.scheduleDigest` is abstract; the no-op binding answers true like `schedule`; Darwin binds it in the alerts roadmap's Phase 4. A digest row past its instant is `fired` in every band — never `cancelled`, never an OS cancel (which would pull a digest the owner keeps on the shade), never `missed`, never a notice or a snooze. The signature of a digest entry hashes its words, tint, glyph, allowlist and span (`digestArmSignature`), so any change re-arms it on the next pass.

**The registry keys on the event now.** A registration's identity is `(alert_id, event_id, day, kind)` and the row carries `source` (`event | category | digest`); a category-sourced fire seeds its os id with the event (`"$db|$alertId|$eventId|$dayIso|$kind"`), a digest with `"$db|$digestId|$spanStartIso|digest"`, an event-sourced fire exactly as before — standing entries and snoozes survived the upgrade untouched. A category-sourced payload carries `inherited` (`inh`): the background Snooze re-post seeds with the event when set, and `cancelSnoozeForAlert` matches the event too, so one event's Stop never cancels another event's snooze of the same category alert and two inherited reminders snoozed on one day are two entries. `AlertScheduler` builds `alertsByEvent` from `effectiveFor`, resolves `EventDigestService` quietly, reads the week start once per pass, plans digests after the alerts over one `PlannedEntry` interface (`PlannedFire`, `PlannedDigest`), and never throws on an entry type it does not know.

**The tap (D13).** A digest's payload carries `isDigest`, `digestId`, the span and the allowlist; `_handleResponse` and the cold-start path enqueue `OpenOverviewIntent`, the drain calls `AppNavigator.toCalendarOverviewLook(start, end, categoryIds)`, which sets `pendingOverviewLook` and collapses onto a live overview or root-pushes one under its stamp; the overview serves the look once settings are loaded (a look wins over them), clears the live query and the session-only Missed only, lands in List mode on the custom span with the allowlist, persists the mode and the allowlist and **never the period** (`encode` would delete the stored key — the saved "Last 90 days" survives), and keeps Order and Rows. `_listLook` is the shared body; `_applyView` still persists a view's period as a pick. While a ring is in progress the intent waits in the queue.

**Surfaces.** The category editor (built-ins and customs) gains an Alerts group: a two-line row per category alert — the all-day wording as the title, "Timed events: {timed wording} · {tier}" as the caption, a trailing master switch — tap → `AlertEditorSheet.show(forCategory: true)` with two When rows (`alertsDefaultTimed`, `alertsDefaultAllDay`), no remove-after, and the sheet's Remove row for removal; Add alert under five; the hint "Every event in this category gets these alerts."; Save writes the category, then `replaceForCategory` when touched, then the shared `AlertPermissionCheck.afterSave` (the first alert on the phone may need `POST_NOTIFICATIONS`) and `reconcileAllQuietly` unawaited, and dispatches `CategoryAlertsChanged` itself; ✕, back and the scrim hand back a category the save did write. The event editor lists the enabled inherited alerts as two-line read-only rows ("From Birthdays · Reminder", the wording for the event's shape, re-read on a category pick), Add alert counting own rows only, remove-after reading own alarms only, and a Category alerts switch last in the group that dims the rows at 38 % where they stand — nothing moves under the finger. The detail sheet lists `effectiveFor`. The categories page draws a bell on a row whose category has an enabled alert (a 24 dp slot on every row, spoken by TalkBack). The Alerts hub, now on `pageGround` so the kit group reads against the page: a Digests group on the UI language between the banners and the day groups (`FormPickerSwitchRow` — the one primitive this rework added to `form_rows.dart`, a two-line picker row with a trailing switch, shared with the category editor's alert rows — per digest, "Monthly on the 1st, 09:00 · next Sat 1 Nov", tap → the sheet; a switched-off digest dims and drops its "next"; a digest saved by a newer version shows "Saved by a newer version of the app" with its switch disabled; Add digest under ten; the empty state under the group, centred only when the page holds nothing at all), the fires of enabled digests among the day groups ("Birthdays · 3 events this month", no switch of their own, one id per fire), deliveries under Recent ("Delivered · Monthly on the 1st, 09:00" — the registry holds no count and the describe is the digest's current settings); an inherited alert's row reads "… · From Birthdays" and its switch is the event's opt-out, read from the bloc state at press time, kept with the switch off for an opted-out event (`hubEntries` imagines it) so the way back stays. The hub's toggle writes the digest's `enabled` column alone (`EventDigestService.setEnabled`), never the payload, so fields a newer build wrote survive; a clean Save writes nothing. The digest sheet: a plain Name field (hint = the derived title), Categories (none picked = every category), Every (Day · Week · Month), On (the weekdays in the app's week order / the 1st–28th, the ordinal an ICU `select` in the English ARB; absent for daily), At (`TimePadSheet`), Covers (from that day / from the next day), Also when empty, the caption "Next: Sat 1 Nov, 09:00 · 3 events this month" — the draft's first planned fire, so it honours Also when empty exactly as the hub does, "Nothing to send yet" when none is within twelve — memoized on the draft in a slot sized for every phrase the locale can produce, Delete through the kit's destructive confirm; the limit message for a new digest when ten exist; the service owns a new digest's id and position.

**Backup and sync.** Keys `categoryAlerts` (the `eventTemplates` rule: present → imported, absent beside `calendarCategories` → cleared, absent without categories → untouched; imported right after the categories) and `eventDigests` (the `overviewViews` rule: absent → untouched); the event's `categoryAlerts` flag rides in its JSON, absent → on; the archive version stays 7. Both tables carry the CRDT block and sync as `overview_views` does; `alert_registrations` stays device-local. `CalendarBloc._onLoad` awaits `EventDigestService` with the eight calendar services — nine since v42. `CategoryService.deleteCategory` tombstones the category's alerts inside its own transaction and requests a reconcile unawaited after its chain.

**Strings.** `alertsDigestChannel(+Desc)`, `digestAllCategories`, `digestCategoriesCount`, `digestCountPeriod`, the `digestPeriod*` phrases, `digestMoreCount`, `digestOnDayOfMonth` (an ICU `select` on the day digits; the ordinal lives in the English ARB), the sheet's rows, `categoryAlertsHint`, `categoryAlertTimedCaption`, `categoryHasAlerts`, `eventAlertFromCategory`, `eventCategoryAlerts(+Desc)` — never a key whose wording an existing key already carries (`eventAlerts`, `eventAlertAdd`, `alertsDefaultTimed`, `alertsDefaultAllDay`, `calendarCategories`, `filterPresetName`, `panelModeDay`, `calendarFormatWeek`, `calendarFormatMonth` are reused).

**Not in this change.** A background re-plan job (the horizon's gap is unchanged; its own record if wanted), per-occurrence alert overrides, alarm-tier digests, digests over holidays and fasting, iOS (the alerts roadmap's Sessions 8–9 bind `scheduleDigest` with the rest).

## Addendum (2026-10-17): the overview's day rows carry the day panel's presence button

**The ask.** The owner found the overview's "Mark presence" switch
"always disabled, never on" — it was live only in Month mode or in List
mode with every-occurrence rows, and the overview lands in Year mode —
and asked to mark presence from Month view the way the calendar's day
panel does: tap the day, and the event's card carries a presence toggle
when the event tracks presence. The record is
`docs/calendar-overview-list-roadmap.md` §2.7 (D31 · A) and §3.15.

**What changed.** Every day row of the overview — Month mode's, and the
list's under Every occurrence — whose event tracks presence
(`EventPresence.appliesTo`) ends in the day panel's button: `event_busy`
while the day is present ("Mark as missed"), `event_available` while it is
missed ("Mark as present"); a press writes the opposite explicit status
through `EventSheetsFlow.setOccurrencePresence`, the row fades or un-fades
and the day's counts follow once the bloc's `presenceRevision` comes back,
and the mark re-resolves its month alone, as before. The row's tap opens
the detail sheet, always. The switch, the tap-to-mark mode, the long press
and the row's hint are gone: `OverviewListOptions` holds Order, Rows and
Missed only, and the sheet's last row is Missed only. The button is not
offered where no row is a day (Year mode, One per event) nor while the
calendar's missed display is hidden — a mark would take its row away with
nothing on the overview left to undo it, the rule the switch already kept.
The entry model carries `presenceTracked` from the one conversion site
(`AgendaListView.eventDayEntries`); `AgendaDayListRowBuilder` draws the
button from it, the pencil outranking it in the slot (the day list sheet's
rows are unchanged); `FormPickerRow` lost the long press and the hint D18
had added for the switch; the button's id is
`overview-row-presence-<eventId>-<yyyy-MM-dd>`, and flow 23 presses it.

## Addendum (2026-10-17, later): the picked day under the hidden missed display

**The ask.** The owner's phone runs the calendar's missed display on
`hidden`. Their screenshot of the overview's Month mode showed a daily
"Gym Presence" event with a bar on exactly its kept days — none on its
missed days, none on any day after today — tomorrow not pickable, and no
button on the picked day's one row: "I can't mark it present for
tomorrow; the dedicated presence button doesn't appear." Under `hidden`
`AgendaListView.eventDayEntries` drops a missed or assumed-absent
occurrence before it becomes a row, so such a day had no entry, the mini
grid's `hasEntry` left it inert, and the D31 rule above withheld the
button from the rows that did exist. The record is
`docs/calendar-overview-list-roadmap.md` §2.8 (D32 · A) and §3.16.

**What changed.** The picked day in Month mode is the calendar day
panel's twin — `DaySummaryPanel` lists missed occurrences dimmed but
always, even under `hidden`, because the panel is where they are marked
and un-marked. The picked day's rows come from a one-day scan over the
loaded events converted with `faded` (`_pickedDayEntries`: the allowlist
in the scan, the live query and Missed only applied after), never from
the month's bucket, so a hidden missed or assumed-absent occurrence is
listed faded with "Mark as present"; the read row's counts come from the
same entries. A per-month occurrence mask, folded from the scan before
conversion and rewritten whenever a month is resolved again, makes every
day with any occurrence a day to pick — enabled and full-strength in the
grid, bars or not — while a day with none stays inert and faded; under a
live query only days with a matching entry are pickable. The button is
offered on the picked day's rows under every display; a mark missed
fades the row in place instead of removing it, and the bloc's bump
re-resolves the month so the day's bar and the nav's count follow. The
whole-month rows (still no button under `hidden`), the bars, the counts,
Year mode, List mode and `eventDayEntries` itself are untouched. Flow
`25_overview_presence_hidden` walks it from the seed and leaves the
appearance on Faded.

## Addendum (2026-10-29): the calendar review's fix passes

The calendar was read whole for the first time —
`docs/calendar-review-2026-10-26.md`, 171 ids in its §3.2 — and fixed in
two passes, `7d8ccdc2` (data, grid, overview, agenda) and `abbeced8` (the
editor, the alert sheets, templates, categories, settings). Behaviour that
changed, each under its id there: a week or two-week row no longer fades
an adjacent-month cell (C17); editing the shared description of a
per-occurrence event no longer forks the day the editor was opened from
(C44); a save under a remote delete no longer resurrects the event (C45);
a whole-set alert replace tombstones only the ids the sheet opened with
(C46, C58); Removed · Undo restores presence marks, per-day descriptions
and skipped days with the event (C112, C149); the detail sheet drops its
ALERTS group when the only alert is off (C118); after a quick-alarm save a
blocked alarm's permission notice replaces the Undo bar (C148). The data
semantics above — soft deletes, the CRDT fields, the `eventId|dayEpochMs`
keys, backup format 7 — are unchanged; the record's ledger, not this file,
says which ids are deferred.

## Addendum (2026-10-29): the calendar guide page

The ⋮ of the calendar and the overview gained a row below the divider,
before Calendar settings: "How the calendar works" opens
`CalendarGuidePage` (`lib/pages/calendar_guide_page.dart`,
`AppNavigator.toCalendarGuide`, `NavDestinationKind.calendarGuide`), a
settings-kit page with a search field and six sections of read-only rows
that explain the calendar to a first-time user in the app's own words —
every label the text names is an ARB placeholder filled with the live
string, never retyped, so a rename reaches the guide in every language.
The design record is `docs/calendar-guide-page.md`: D1–D12 the decisions,
§3 the five-area newcomer review (N1–N157, nothing of it built), §4 the
proposals for the owner. The device pass is 27 flows (`26_guide`). No data
semantics changed.

## Addendum (2026-10-29, later): ten fires per alert

`kAlertHorizon.perAlert` is 10 (2 since v40). The planner already cut the
plan soonest-first across every alert (`alert_planner.dart`, the sort then
`sublist(0, total)`), so `days` 30 and `total` 48 keep one chatty alert from
starving the rest; two per alert had meant a daily reminder fell silent
after its second fire unless the app was opened, because nothing re-plans
while it is closed (`docs/calendar-guide-page.md` N125, P16; the owner's
Q5). Visible: the Alerts hub lists up to ten rows for a repeating alert.
Unchanged: the arm signature, the registry identity, the digest horizon;
the `alert_scheduler_test` cases that tell a two-fire story pin
`AlertHorizon(perAlert: 2, …)` explicitly, and the hub's listing test pins
the shipped 10.

## Addendum (2026-10-29, later): the hands-on guide — a hub, topic pages, "Try it" cards and a practice calendar

The guide page of the morning became a hub the same day (`docs/calendar-
guide-page.md` §7, the owner's letters D13–D20 and the designer's defaults
D21–D37): `CalendarGuidePage` lists the Practice calendar, The calendar
screen, a "How do I…" card of seven task pages and Good to know, each a
kit row with a chevron and a plain push (`CalendarGuideTopicPage(topic)`,
never stamped — a relaunch lands on the hub); its search keeps only the
rows `matchSettingsEntry` matches, one section per page with the page's
own row first. A topic page is a settings-kit page whose bar names the
guide, with the page title as a heading, a lead, one **"Try it" card**
first and a "How it works" card of the read rows (D4 / D7 unchanged;
the rows redistributed per §8.2 table 4, the six new Events rows of
§8.1, the eight kinds rows and six categories rows of §8.2). A card is
a lead-in, a stage of the **real** widgets of that task under
`sandbox: true` (slice 0's seams on the editor, the category picker, the
Look sheet, the filter sheet, the category editor, the icon picker, and
`AlarmPage.preview`), and a live caption in a `FormCaptionSlot` sized over
every string the card can show, so text changes and geometry never; the
demo state is the page's, not the card's. `CalendarGuidePracticePage` is a
calendar that saves nothing: the real bar (`CalendarViewMenu`, Start
over, the funnel with its badge, `CalendarOverflowMenu` whose rows only
caption), a `primaryContainer` band whose first line never changes and
whose second is the live caption, a `TableCalendar` over a page-owned
`GuideDemoCalendar` (six seed events, its own presence map, skips and
per-day descriptions, a per-day map rebuilt on changes), the panel modes
and the add button into the sandboxed editor, the detail sheet, the
template picker (read-only) and the filter sheet. Where a shared widget
read a static cache by event id it took a read seam whose default is the
static read (`isMissed` on `DayBarsResolver.defaults`, `DayTimelineView`,
`EventDetailSheet.show`, `PresenceAdherence.compute`;
`EventEditorSheet.show(initialSkippedDays:, initialAlerts:)`;
`CalendarViewMenu(namesRoute:)`; `PanelModeBar.onToggleExpanded` nullable).
Every string of the rework is in the ARBs (`calendarGuide*`, 181 keys);
the guide's suites run each case over a statement interceptor on the test
database and assert nothing was written. The device pass is still 27
flows: `26_guide` walks the hub, the practice page and a card. No data
semantics changed; `PublicHolidayService.getInstance()` gained an
in-flight guard and `MarkdownBarService` / `PublicHolidayService` a
`forTesting`.

## Addendum (2026-10-29, evening): the guide coaches — one line per card, a tour on the practice calendar, the prose cut

The owner's read of the hands-on guide, the same evening: a "Try it"
card reported what had just happened and never said what to do next
("how is she supposed to know that she has to tap the event in the
panel?"), and the pages were long paragraphs under one card. The record's
§7.5 (`docs/calendar-guide-page.md`, D40–D50) answers both.

- **The coach line.** Every card's lead and the caption under its stage
  are replaced by one line above the stage, in a `FormCaptionSlot` sized
  over every line it can show: the first undone step's instruction ("You
  can open an event by tapping it in the list below."), or — after an
  action that is no step and shows nothing on the stage — that action's
  report alone until the next action; a skip button (`try-<topic>-skip-step`;
  the kinds stage already owned `try-kinds-skip`) that only clears a
  standing report; a closing line once every step is done. The machine
  is `GuideCoach` (`lib/models/calendar_guide_coach.dart`), a done set
  over `CalendarGuideTopic.steps` — a step done early is not asked again.
  A result the stage can show is never narrated; the two it could not
  (the attendance stats, the holiday count) became caption slots inside
  their stages. A step change made while a sheet is up is applied when
  the sheet closes, since `ModalBarrier` blocks the live region.
- **The practice tour.** The band's second line coaches five steps (tap a
  day with a bar, tap the event in the panel, Edit and Save, +, the
  funnel) and ends on its own closing line; Start over resets the tour
  with the demo; `practice-skip`. The dated reports are gone and the band
  is 72 / 111 / 111 dp at de 1.0 / 1.3 / 2.0 on 360 (72 / 134 / 134).
- **The prose.** "How it works" keeps only what no stage can show: 27
  read rows of two sentences across the nine pages (48 before), one-line
  leads, a one-line hub intro; 42 row keys and 28 caption keys retired,
  the coach lines trimmed to about 70 English characters.

The device pass stays 27 flows (`26_guide` expects the two skips and the
Templates row). No data semantics changed; nothing a demo does writes.

## Addendum (2026-10-30): the guide's second review — two practice lessons, the screen page's real views, a fasting page

The owner's read of the coached guide, the next morning: the practice
calendar is "Practice calendar events" and needs a twin for filtering;
The calendar screen page was "near useless" and should show the real
views; a fasting page was missing; and "if we update our widgets that we
normally use in the app the update should be automatic" — no copies. The
record's §7.6 (`docs/calendar-guide-page.md`, D53–D69) answers all four.

- **Two lessons, one page.** `CalendarGuidePracticePage(lesson:)` over
  `GuidePracticeLesson { events, filtering }`: the lesson picks the
  title, the seed (six events; twelve for filtering, one per funnel axis
  the demo can hold — the money axis reads the note ledger), the band's
  tour and the container id; the `practice-*` control ids are shared. The
  filtering tour marks its steps from what the sandboxed filter sheet
  returns (`funnel`, `category`, `trait`, `reset` — the last earned only
  after the first two), inside the band's pinned 72 / 111 / 111 dp.
- **The screen page's three cards over one demo.** `CalendarGuideTopic.cards`
  (`GuideCardSpec`) lets a page hold several "Try it" cards; the screen
  page's `screen` (the calendar bar over the month grid), `panel` (the
  mode bar over Day / Timeline / Upcoming) and `overview` (the chip row,
  the period nav, Year / Month / List — Month on open, one month listed)
  share a `GuideScreenWorld`, so one picked day. Nothing on them edits.
- **The wiring shared, not copied.** `GuideCalendarGrid`, `GuideDemoPanel`
  and `GuideCalendarBar` are lifted from the practice page and drawn by
  the cards; `OverviewModeChips` is lifted from the overview page, which
  draws it too; the overview card's tiles come from a real
  `AgendaMonthStore` and the one `AgendaYearTile.ofTally`; `GuideStageSlot`
  gives a fixed slot whose inner scrollables hand a finger's overscroll
  to the page (without it a 480 px slot held two thirds of a 780 screen).
  What stays two copies is `_CalendarTable`'s bloc-bound `TableCalendar`
  wiring against `GuideCalendarGrid` — the calendar page's hot path, the
  owner's call (record §6).
- **The fasting page** (`CalendarGuideTopic.fasting`, "Fasting days"): the
  month grid washed and barred by the real fasting providers, the four
  traditions as a chip row under it, Appearance into the real
  `FastingStyleSheet` (now `sandbox:`, reaching its icon picker and swatch
  strip), My practice into the real `FastingScheduleSheet`, Multi-day
  fasts, a day panel for the picked day; four read rows. The engine
  gained pure seams the static path itself calls —
  `FastingCalendar.computeYear` and `resolveCellStyle` — and a
  `FastingLookup` (`lookup:` on the three fasting providers,
  `fastingLookup:` on their `defaults` factories; the `facade` reads the
  engine live), so the card never calls `configure` and the suites pin
  `FastingCalendar.revision`.
- **Read seams added:** `DayTimelineView.onEventTap` and
  `AgendaDayListRowBuilder.onEntryTap` nullable (an inert block or row),
  `DaySummaryPanel` without a chevron on a row with no tap,
  `GuideCalendarGrid(tintResolver:, numberColorFor:)`, `AgendaYearGrid(controller:)`.
  The coach line clamps its text scale at 1.3 like the band, and the
  panel card's slot follows the same clamp.

The device pass is 28 flows: `27_guide_lessons` (the filtering lesson,
the fasting page) joins `26_guide`, which now walks the screen page's
three cards. Gate: analyze clean, suite +11264 ~10 −1 (the Windows-only
`host_devices_test` case), `qa pass calendar -d emulator-5556` 28 / 28,
`qa errors` empty. No data semantics changed; nothing a demo does
writes. The strings are `calendarGuide*` keys in the three ARBs (§8.4 of
the record).

## Addendum (2026-10-31): the Report page and report digests

The owner asked on 2026-10-30 for an "analytics mode" of the calendar — pick
a week, a month or a year, pick categories, see what happened — that could
also arrive as a scheduled weekly report, and then for the same report to
serve birthdays, to-dos and "nice events" as well as training. The design
record is `docs/calendar-report-roadmap.md`: the owner delegated every
lettered decision ("free will … the focus on this feature is quality"), the
lead D-numbered them (D1–D24), added its own as the build taught them
(D25–D44), and ran one Opus designer before the page, one implementer and
one reviewer per slice, a design reviewer and the device pass after S3.
Built overnight 2026-10-30 → 31; S0–S2 are `08470643`, the rest one commit.

**Placement.** A third page under the title's view menu — Calendar ·
Overview · Report (`CalendarViewPage.report`, a stamped
`NavDestinationKind.calendarReport`) — not a fourth overview mode:
`AgendaDayListMode` is shared with the day-list sheet and the guide's
practice card, and the coach copy says "three ways to see the same events".
`AppNavigator.switchCalendarView` collapses between the three views with one
transition; the overview's menu hands the report its period and categories.

**Periods.** `OverviewWeekPeriod` / `OverviewMonthPeriod` joined the year in
`OverviewPeriod` (D25): a stepped week or month is the true neighbour, never
a length-stepped rolling preset (which would land Last month on 31 Aug –
30 Sep); `thisWeek` / `thisMonth` encode only while they hold today, and a
saved view re-resolves through `OverviewView.periodOn`. The report's Period
menu has ten rows (This week / month / year, Last 12 months, Last 90 days,
Last / Next week / month, Custom) and no All time; a custom span over 366
days keeps its last 366 days (D33); the stored period and allowlist are
`calendar_report_period` / `calendar_report_categories`.

**Counting.** Events = what happened; missed is never inside it, so the
group headers sum to the tile (D26). Today's unmarked tracked occurrence is
pending — out of every tile, listed under Ahead (D31, because
`assumesAbsentOn` treats today like a past day). Tasks are counted per the
text the user sees (`countTasks` over `MarkdownListSyntax`, D27). Deltas
compare like with like (D28). The allowlist matches the stored category id,
as the overview and the planner do; grouping resolves (D32). A wholly
future period is a plan: Planned · Hours · Tasks and Categories only.

**The page.** Page → `CalendarReportBloc` → `CalendarReportService` (owned,
one memo of whole folds keyed on every input the fold reads) → the pure
`CalendarReportBuilder` → one `CalendarReport` read by the page, the digest
words and the share. Totals (D37's three-stage column rule measured on
templates), Categories (one foldable group per category, a `FormMeterRow`
header, four rows then "n more ▾" in place and "Show less ▴", the groups
past the seventh in the "More categories" filler sheet), Over time (one
accent series, the routines' missed part in `outlineVariant`), Missed (the
presence button on every row, unfaded — 0.35 measured 2.17:1), Ahead, and
the footer (Show as list · Share report · Send me this report weekly /
monthly). One `Scrollable`; one `SliverList` per group (`ReportGroupStack` —
a list per card re-anchored a later group's rows by index after a fold);
"Show less" jumps the scroll by the removed rows' extent before the frame
so "n more" stays under the finger; the page ends in `EndSlackSliver`
(D39–D42) so a mark, a header close or "Show less" near the end never
slides the content under the finger, a look change releases it and a
keyboard's shrink is credited per layout. Row taps open the detail sheet in
place through `EventSheetsFlow`; `AlertKeepNotice` is counted, never taken.

**Report digests.** `DigestCadence.weeklyReport` / `monthlyReport` (D41),
appended so an older build reads them as monthly-but-disabled (the digests
record's seam). The span is the last whole week (from the user's week
start) or the calendar month that ended before the fire day; the words are
folded through one `CalendarReportService` per reconcile pass from the
span's last day on (D43), else "Last week's report is ready", and the next
pass — a presence mark requests `reconcileAllQuietly` only when an enabled
report digest exists — rewrites them through the arm signature. The
payload's additive `pg` key routes the tap to the report for that span and
those categories; an older payload lands on the overview's List. The
editor's Shows row (Upcoming · The week just ended · The month just ended)
drives the cadence; the report's footer opens the editor pre-filled.

**Share.** Markdown through `ReportMarkdown.render` — every word and number
from `ReportLabels` — written as `anta_report_<from>-<to>.md` by
`ImportExportBloc`'s `ExportTextRequested` and shared through `shareExport`.

**Verified.** Analyze clean; the whole suite green but for the Windows-only
`host_devices_test` and four clock-dependent guide and alert tests that read
`DateTime.now()` and fail on a Saturday (recorded, outside this feature);
`qa pass calendar -d emulator-5558` with the new `28_report` flow (the
owner's own emulator held the default port); the design review confirmed
every number of the designer's spec (§4.8) with real-font renders across
the matrix. Deferred (§9 of the record): a midnight re-plan for report
digests, a signed slack, `FormRowShell`'s conditional gap padding (an
app-wide primitive change), the day list sheet's double activation, and
the four Saturday tests.

## Addendum (2026-11-01 → 02): the guide's third review — the coach reads back, no instruction ends at a door, one screen stage with the real Report, a Dentist she can see, a month she can tap

The owner's third review of the coached guide (record §7.7, D70–D101;
the owner's letter, the lead's arguments and the two designers' lettered
defaults are there) changed five things, each its own slice with an
implementer and a reviewer, committed at its boundary (`ee319f0f`,
`05008ff0`, `7d299a5e`, `eab6269e`):

- **The coach is a stepper (D70, D87–D94, D101).** Every "Try it" card's
  line and the practice band's carry a back and a forward button: back
  shows an earlier step's line muted with a check mark, forward returns
  toward the live line and at the live line is the old skip. The done set
  of `GuideCoach` is untouched; `back` / `forward` / `reading` are a cursor
  over the steps before the live one, and every mutator snaps it live.
  The card's pair is two 48 dp `FormTrailingButton`s where the skip sat;
  the band's is 40 × 48 in place of its decorative glyph, so the band
  keeps 72 / 111 / 111 dp and its 248 dp line (a named exception in the
  guide's tap-target guideline). One semantics node per line: a live
  region at the live line, "Done" then the line while reading back.
  `FormTrailingButton` gained `width`.
- **No instruction ends at a door (D71, D72).** The filtering tour's
  first step was marked when the funnel's sheet *closed*, and the band
  sits under the sheet's modal barrier, so "tap Categories, untick one"
  could only be read after she had left — the owner's "do I just open
  and close it randomly?". The `funnel` step and the events tour's and
  card's `opened` steps are gone; their words moved into the next line,
  which carries her through the sheet to its Apply or Save. A dismissed
  or unchanged sheet clears a standing report and advances nothing.
- **The calendar screen is one stage (D73, D74, D77–D86).** The three
  cards became one `GuideCardSpec('screen')` whose stage is shaped like
  the screen: each view's real bar on top (`GuideCalendarBar` with
  `page`, optional formats, `actions`, a ground) switching the body
  through the real `CalendarViewMenu` between the Calendar (the month
  grid pinned on `surface`, the mode bar and the panel taking the rest —
  128 / 376 / 438 dp under the bar across month / two weeks / week at
  1.0), the Overview (`GuideOverviewView`, the old card's wiring as a
  helper the demo owns, reopening on the picked day's month) and the
  Report (`GuideReportView`), inside a flush 668 dp `GuideStageSlot`
  whose only growing part is the panel's 128 dp share up to 1.3; the
  hairlines are painted in front. The tour is `panel`, `more`,
  `overview`, `mode`, `period`, `report`. The Report is real over the
  demo's events: `ReportRequest` gained four optional readers
  (`isMissed`, `marksFor`, `skipsFor`, `descriptionsFor`; null = today's
  static read; the samples drop a reader's skipped days; `report()`
  refuses readers by assert because its memo keys on the calendar's
  revisions — a demo folds through `sampleInput`), `spansOf` and
  `yearsOf` moved from the bloc into the service, and the report page's
  band and body were lifted into `ReportBand` / `ReportBody`
  (`lib/widgets/report_body.dart`) with nullable callbacks (null = an
  inert row, a disabled-not-hidden control) that the page and the stage
  both draw. The hub's search keys every page on every coach line of
  every card.
- **The kinds card (D75, D76, D95–D100).** The Dentist wears the first
  visible category instead of `Other`'s grey, and the month of squares
  answers a tap: `MonthDotMatrix.onDayTap` and `selectedIndex` /
  `selectedColor` (a detached `onSurface` ring outside the square) exist
  only when passed, so the year tiles paint as before; the stage runs the
  matrix at a 3× floor so a hit tile is at least 30 dp; a tap picks the
  day, Skip enables when the event falls on it, the Date row and the real
  picker stay the accessible path. `GuideCardDemo.needsCategories` /
  `adoptCategories` feed a sole-card demo the owner's categories after a
  cold relaunch onto the guide.

The flow `26_guide` walks the stage Calendar → Overview → Report → back
through the real menu's ids and expects the stepper's back button beside
every skip; `27_guide_lessons` is unchanged in its ids. Gate at
`eab6269e`: analyze clean, suite +12402 ~11 −1 (the Windows-only
`host_devices_test` case), format and `untranslated.txt` clean. The
device pass and the design review are recorded in §7.7's G6 note. No
data semantics changed; nothing a demo does writes. The strings are
`calendarGuide*` keys in the three ARBs (§8.5 of the record).

## Addendum (2026-11-04 → 05): the analytics — kinds, measures, goals, insights, the year in review

The record is `docs/calendar-analytics-roadmap.md` (the owner's eight
answers in §4, decisions A–Z and AA–CC, the model in §6, the as-built notes
per slice in §12.2, the designer's specs for S3–S6 in
`docs/calendar-analytics-specs/`). It extends the Report page of the
2026-10-31 addendum and never replaces it: one page, one pure builder, one
model, read by the page, the digest and the share.

- **A category has a kind, and the kind gives it a measure, a verb, an area
  and a suggested goal.** The category editor gains a Kind section (a
  grouped picker over the catalogue: Health, Work, Money, People, Home,
  Leisure, Other; Custom last) and a Measure & goal section (Measure with
  Auto's resolution as its caption, Counts as, Mark — the verb —, Area, and
  a Goal row opening the goal sheet: kind, value in the measure's unit,
  period, "Remove goal"). The profile is stored in
  `calendar_category_profiles` (v44, synced, backup v8), one row per
  category, absent until the owner sets a kind; `effective()` fills every
  unset field from the kind, so the fold never asks twice.
- **One mark for every shape.** A one-off under a marking kind is tracked
  and assumes absent: it can be marked done, attended, taken, paid, met or
  renewed from the detail sheet, the day rail and the day list, and
  cancelled where a routine has its own cancel. The presence gate stays
  `EventPresence.appliesTo` plus `CalendarEvent.withExplicitDates`; nothing
  about routines changed.
- **The report page grew nine cards and a footer row** (every card absent
  without content, so a calendar that never set a kind reads the
  2026-10-31 page): **Goals** (one meter row per goal — pace, left,
  streak; on a whole year "41 of 52 weeks met · longest streak 11"),
  **Insights** (the top three of a rule library, each with a glyph by
  severity and a tap to its target), **Due soon** (overdue, due, unmarked,
  upcoming — six rows then "n more" in place), **Totals** as before plus a
  saved view's second card under Compare with, **Records** and **Months**
  on a whole calendar year (busiest month and week, the most social month,
  the biggest spend, the longest trip, streak and gap; a twelve-tile strip
  per category in the `primary` ramp, months still ahead hollow, the kept
  span as its caption), **By tag** (`#` words from titles and descriptions
  as groups with a noun from the first profiled category's kind — "6
  evenings · last Fri 24", "2 trips · 5 days", "3 services · 1,240" —
  closed by default, four shown then "n more"), **Over time** with a
  last-year tick under Compare: Same period last year, **When** (a 7 × 24
  heatmap of kept timed days, Sleep left out, the caption "Busiest: Tuesday
  · 18:00–19:00"), **Balance** (hours by life area, shares that sum to 100,
  a last-year marker under Compare), then Missed and Ahead; the footer's
  first row **Compare with** (Previous period · Same period last year ·
  each saved overview view). The period menu gains **Last year**.
  Settings → Calendar → **Report cards** lists the cards with a switch and
  a drag handle each; an off card is absent, never collapsed.
- **The digest and the share carry the judgments.** The weekly / monthly
  report digest adds, after its unchanged summary line, "Goals · Gym 2 of 3
  · Work 42 h (over 40) · …" (three by severity), "Due · Car service overdue
  32 days · Dentist in 18 days" (two) and the top insight; Share report
  writes every card's section in the page's order and the saved view's
  column. No new alert kind was added (decision F).
- **How it holds together.** The fold is one pure pass that also produces
  the compared span (a memo entry like any other; the benchmark bound is
  1.75× the cold service); every row's height comes from measured
  templates, never from its value, so a refold never moves the finger; the
  refold anchor is the nearest section label above the viewport, and the
  end slack arms whenever the cards above it change shape; every word —
  caption, template, spoken label, digest item, shared line — is
  `ReportLabels`', in en, de and ro. The guide is untouched (decision V):
  its screen stage renders the real report over a seed with no profiles.
- **Device pass**: flows `30_category_kind`, `31_category_goal`,
  `32_report_cards`, `33_report_year` and `34_report_cards` join the
  calendar suite (S9 runs them; the two design reviews' device buckets are
  in the record's S5 and S6 notes).

## Addendum (2026-11-29): holidays and fasting in the Overview

The Overview listed events and nothing else: 1 January was an empty, inert
day in Month mode and a grey dot in Year, while the calendar page marked it
and the Upcoming panel listed it. The owner asked for the holidays, fasting
"and other calendar features" there — "holidays are extremely useful to me"
— approved one mock (<https://claude.ai/artifact/Qq7eNwxca1CeVRhVdu6KZE>) and
delegated every open decision. The record is
`docs/calendar-overview-layers-roadmap.md` (D1–D20, the option not taken
beside each; §5.3 walks every case; §7.1 is what was built).

- **The option.** The options sheet gains a second group, "Also show":
  Holidays (on by default) and Fasting (off by default; disabled with its
  stored value while no tradition is on, as the calendar's filter sheet
  does). They are `OverviewListOptions.showHolidays` / `showFasting`, stored
  under `calendar_overview_show_holidays` / `calendar_overview_show_fasting`
  and in a saved view's JSON as `holidays` / `fasting` (absent reads as the
  defaults). No table, no migration, no backup version. The tune button's
  badge does not count them: it counts what is hidden.
- **Day facts.** A holiday or a fast listed beside the events is a *day
  fact*: an `AgendaDayListEntry` whose `dayFactKey` is `'holiday'` or
  `'fasting:<tradition>'`, **counted nowhere and opening nothing**. The flag
  is explicit because the drill-down sheets list holidays as their subject,
  with a tap that focuses the day — a missing event id says nothing.
  `lib/utils/overview_day_facts.dart` builds the facts from the static
  probes alone (`PublicHolidays`, `FastingCalendar`,
  `EventAgenda.fastingRunsInRange`); `AgendaMonthStore` stays the events'
  store and no count anywhere moved.
- **List.** A holiday is a row in its day's card ("Public holiday" as its
  caption), facts before events; a day with only facts gets a card whose
  count slot is empty. A fast is **one row per run** — the weekly
  Wednesday/Friday rule is never listed (about a hundred rows a year) — on
  its first marked day inside the period: where it begins, or the period's
  first marked day when it was already running, captioned with its true
  span and length. Under One per event the facts are two trailing sections,
  "Holidays" and "Fasting", one row per holiday name and per fast, with how
  often it falls in the period and its first–last span.
- **Month.** The mini grid marks the days the way the calendar page does:
  the holiday's bar first in the stack (never the one cut at `maxBars`),
  then the events', then a fasting bar for a tradition whose look is "bar";
  a fast day wears the calendar grid's own fasting look — the wash or the
  bold number of `FastingCalendar.cellStyleForUtcDay`. A holiday or a fast
  day is a day to pick, and the picked day lists the day panel's rows: the
  holiday, the day's rule per tradition (the weekly rule included), then
  the events.
- **Year.** A holiday's dot is amber, also over an event's colour and never
  faded as missed; the tile's number is still the events', and its spoken
  label names the holidays ("Jan 2026, 9 entries, 4 holidays"). Fasting is
  not drawn there: with a tradition on, about half the year would turn
  violet.
- **Missed only and search.** Missed only hides both layers in List and
  Month — rows, bars, wash, pickable days — and dims the two switches in
  place; in Year, where it is inert, the dots follow the switch. A search
  narrows the facts through the Upcoming panel's own grammar, whose two
  matchers moved to `lib/utils/day_fact_search.dart` for both surfaces.
- **`FastingCalendar.configure` from the Overview.** Only the calendar page
  called it, so an Overview restored at launch or opened by a digest's tap
  would have listed no fast until the calendar page had been built once.
  The Overview now makes the same call from its own settings read, in
  `_loadSettings` and in `_resumeUncovered` (where a settings trip ends).
- **Tests.** `PublicHolidays` answers nine fixed holidays while
  unconfigured, and Holidays is on by default: a suite that pumps the page
  stores the switch off in its harness unless the layers are its subject.
  The tests configure fasting through stored settings — the page's own
  `configure` would overwrite a test-side one on open.
- **Device pass**: flow `35_overview_layers` joins the calendar suite.
- **Not built**: a third switch for religious feasts (it joins the group
  with the feasts layer — the record's §9 and
  `docs/religious-calendar-roadmap.md` §4.5); a "Fasting rows" choice;
  fasting in the year tiles.

## Addendum (2026-11-29 → 30): the Report's detail pages

The Report's cards summarised and stopped: a bar per month with no number,
a strip of twelve tints, a heatmap, an area's share. The owner asked for
the level under them — "I'd like to have that section when I click on it
get me to a page that says how many did I miss and got each month. Same
with every relevant section" — and delegated every decision. The record is
`docs/calendar-report-details-roadmap.md` (§3 the audit card by card, D1–D26
with the option not taken beside each, §6 every case, §9.1 what was built);
the designer's spec is `docs/calendar-report-details-spec.md`.

- **What opens what.** Nine of the thirteen cards gained a way down; the
  four that are already lists (Insights, Due soon, Missed, Ahead) did not.
  A Totals tile, the Over time card, a Balance row, a Months strip and the
  new "Over time" row that closes an open Categories or By tag group open
  the **Over time page**; a Goals row opens the **Goal page**; the When
  card opens the **When page**; a Records row opens the overview's list on
  the record's days. A goal's and a strip's tap no longer reveal the
  Categories group (analytics S4 G, superseded for those rows); an
  insight's still does. One callback carries it all,
  `ReportBody.onDetail(ReportDetailSubject)`; a surface that passes none —
  the guide's stage — draws and behaves exactly as before.
- **The cue.** Whatever opens ends its name line in a chevron — a meter
  row's label, a tile's label, the When card's caption line — and the Over
  time card wears it in its top row after the peak figure, where it costs
  no height in any cell. Never a trailing column: measured, it took a
  caption line from the Goals rows and shortened every meter.
- **The Over time page** is a subject's measure per period, then by part.
  Subjects (`ReportScope`): the whole report, a category, a life area, a
  tag, an event. Measures (the Show menu): Events · Attendance · Hours ·
  Tasks · Money, the ones the subject has nothing of disabled in place.
  Units (the By menu): Day up to 31 days, Week past 7, Month across two
  calendar months, opening on the chart's own — so its rows are the
  chart's columns. Every period of the span is a row, oldest first, zero
  periods included; a period after today reads what is ahead; a row opens
  the overview's list on its days exactly when its caption shows a figure.
  Under the periods the subject's parts by the same measure — categories
  for the whole report and for an area, events for a category or a tag —
  each opening its own page: the way down to one event's months.
- **The numbers are the card's.** A period's figures are the report's own
  totals rule applied to that period's days
  (`CalendarReportBuilder.foldBreakdown` over `foldTotals`): kept, missed,
  attended and hours sum to the tiles, and under the chart's unit kept and
  missed are its columns. Folded on demand and never in the main fold;
  `CalendarReport`, the fold, the service's memo key and the benchmark's
  bound are untouched. The service keeps each report's input **by the
  report object**, so a breakdown counts the report it was asked for and
  nothing newer, scans nothing, and dies with its report.
- **The Goal page**: the goal's own row as the Goals card draws it, the
  target in the category editor's words, the year's tally, and one row per
  period of the span — its days, value over target, the state's glyph — or
  for a *max gap* goal the last time and the longest gap. **The When page**:
  the heatmap, then hours and share per weekday and per hour that holds
  time.
- **Nothing moves with the numbers.** Every row's caption lines come from
  templates, widened to the page's largest figure; the summary rows are a
  label over such a caption, so a step from October to the year moves
  nothing. An empty subject's page is one sentence and its footer.
- **The page.** `CalendarReportDetailPage`, pushed with no destination
  stamp (never restored at launch) under the report's own bloc, with the
  report's band — ◄ ► step the shared bloc, so the report underneath is on
  the same period on the way back. Its own small bloc (`ReportDetailBloc`)
  holds the Show and By picks and re-asks the breakdown when the report
  refolds.
- **A crash older than this work.** Wiring the cards made a rare dropped
  semantics frame (the report record's D44) deterministic, and bisecting
  it found the cause: the report page read `ModalRoute.of(context)` in
  `didChangeDependencies` to subscribe to the route observer, so every
  push over it rebuilt the whole page in the push frame, which Flutter
  3.44 turns into a null semantics geometry when the page is scrolled.
  `lib/widgets/route_subscription.dart` — a leaf that owns that dependency
  — is the fix for both report pages; seven other pages carry the same
  pattern (the record's §11).
- **Tests.** Seven invariants tie the breakdown to the report, each
  checked against `fold` of the same input; the page suite pins every
  entry point, that a push rebuilds nothing of the page, and when each
  page asks again. The whole suite went from 19,513 to 19,884.
- **Device pass**: flows `36_report_details` and `37_report_goal` join the
  calendar suite; `33_report_year` follows a strip to its page.
- **Not built** (the record's §11): last year's marker per period;
  sharing a breakdown; the event's sheet from its own page; a goal's
  periods before the span.

## Addendum (2026-12-01): a title suggests its category

The owner creates many events and found choosing the category every time
tedious, even with the list in his own order: "when I create a reminder I
tend to write reminder in the title". He asked for an option, off by
default, that recommends the category from what he types, shown under the
Category row, with the algorithm proposed first and built to be
"performant, scalable and very good". He approved the proposal and three
decisions in one round (A–C below), then asked that nothing around the
engine be left unfinished. There is no separate record: this addendum is
it, the model's contract is in the doc comments of
`lib/utils/category_suggester.dart`, and every number is in
`CategorySuggestionMetrics` beside its reason.

- **The option.** Calendar settings → Events → "Suggest a category"
  (`SettingsKeys.eventCategorySuggestions`, off by default). One
  `user_settings` key: no table, no migration, no backup version.
- **The row.** While the option is on, a *new* event's form carries a row
  directly under Category: "Suggestion" and one chip
  (`EventCategorySuggestionRow`, id `event-category-suggestion`).
  - Nothing to suggest, or the model not here yet: the chip reads "None",
    dimmed.
  - A category other than the form's: its label, and its glyph in the
    category's colour. A tap applies
    it through the pick's own code — the kind's presence defaults, the
    birthday pre-fill — flashes the Category row and leaves the keyboard
    up.
  - The category the form already has: the chip is filled. If a tap on it
    put the category there, a second tap puts back the one the form had
    before the chip was first tapped — also after a second suggestion was
    applied over the first — and the repeat, when the birthday pre-fill
    set it and nobody has changed it since. A put-back never pre-fills.
    Otherwise the chip is disabled.

  An enabled chip always changes something. The row is one row tall and
  keeps one height in every state: the chip stands beside the label and
  shortens a name it has no room for (the follow-up below; as first built
  it was laid out over invisible copies of the list's widest labels).
- **What it never does.** It never sets the category by itself. It is
  absent for an existing event, in the guide's sandbox and in the template
  form. With the option off the form asks for nothing, listens to nothing
  and builds nothing.
- **The model** is a naive Bayes classifier over the title's words,
  learned from the person's own events oldest first, with four departures
  — each for a failure the plain form has on a personal calendar:
  - *A word remembers its last uses.* Each new use leaves 0.85 of the
    older ones, so a word's memory is about its last seven uses. A changed
    habit is followed within eight events; the weight a word can carry is
    bounded, which keeps the next two rules meaningful on a calendar of
    any size; and a word typed once a year is not forgotten in between —
    time fades nothing, only newer uses do.
  - *A category's name is an example worth eight events* — for a built-in
    in every language the app speaks ("Geburtstag" on an English phone),
    for the fallback never ("Other" is not a topic). It takes effect where
    the category came to be in the replay — a custom one at its creation
    time (`CalendarCategory.createdAt`, read from the row for this), a
    built-in before every event — and fades what the word was filed under
    before to a quarter: titles written before the category existed could
    not have chosen it. Titles filed elsewhere afterwards wear the name
    down like any habit, also when nothing was ever filed under the
    category, and a handful silence it. Two categories that answer to one
    name stand level until the filings tell them apart.
  - *A word never seen says nothing.* Its share is shrunk all the way to
    the prior, so a person's name moves no category.
  - *Within one title a word speaks as far as its filings agree*, measured
    against the title's most decisive word: a friend's name filed under
    four categories no longer votes four ways against "Ziua".

  The same title, filed before, is evidence of its own, so an exact repeat
  is suggested after one event. A word the model does not know borrows, at
  a discount, from the nearest one it does: a plural or an inflected form
  ("reminders", "dentistul"), a word still being typed ("birthd"), or one
  with a single slip in it — a letter replaced, swapped with its
  neighbour, dropped or doubled, the first letter kept ("biryhday"). A
  slip is read only as a category's name or a word the person keeps
  using: against a word typed twice, a neighbour one letter away is
  likelier a word of its own. A name of several words is offered while
  its last word is typed.
- **When it speaks.** Only when the winner holds 60 % of the vote *and*
  something stands behind it: its own name in the title, the same title
  filed under it before, or a word filed under it more than once. Below
  that the chip says "None" — a wrong chip costs more attention than none.
- **Where the model comes from.**
  `CategorySuggestionService.modelFor(events)` builds it in memory from the
  calendar bloc's events — the person's own, never a partner's, and the
  unarchived categories only — over the newest 5,000 by creation time,
  found by counting events per creation day rather than by sorting the
  calendar. Up to 300 events are learned where they stand; more leave for
  an isolate (`Isolate.run`, the house way for heavy pure work), so no
  build costs a frame. The last model is kept while the events list is the
  identical instance and the catalogue reads the same — compared by what
  it says, because `CalendarCategories.revision` moves on every republish
  and a pull that changed no category must not cost a build; a build that
  failed is not kept. Nothing is stored, exported or synced, and a
  switched database misses the memo by itself. The form opens nothing:
  `EventSheetsFlow.editorSheet` hands it `categorySuggester` for a new
  event, and the form asks only once its settings read the option on — and
  again when the catalogue moves under it, as when a category is made in
  its own picker.
- **Cost, measured** (`category_suggester_benchmark_test.dart`, the
  owner's desktop, a debug run): a build from 5,000 events over 200
  categories takes 52 ms and a read 4 µs. A read costs by the words of the
  title and the categories they were filed under — never by the number of
  events, nor by the size of the catalogue.
- **Quality, measured** (`category_suggester_evaluation_test.dart`): a
  seeded person with nine categories, three languages, names shared across
  categories, a share of events left on the default out of haste and two
  pairs of real words one letter apart filed under different categories,
  replayed in order with the model asked about each title before it learns
  it. Three figures: of every suggestion, the form's own category
  included, 97.5 to 99.4 % name the category the person meant; of the
  chips that offer *another* category, 98.1 to 99.5 %; and 70 to 80 % of
  the events that belong off the default get the right offer. For a person
  who leaves one event in five on the default the first figure is 94.6 %
  — the model learns that such titles stay there, and the misses are
  filled chips, not offers. With a slip in one title in five: 98 %, 98 %
  and 77 %; reading slips wins two points of that reach for one more wrong
  offer in six hundred events. That suite's floors sit just under these
  numbers, so a constant is changed against it.
- **Decisions, and the option not taken.**
  - **A** (owner) The model above — not an on-device embedding or language
    model (tens of megabytes, slower, and it does not know the person's
    words), not a vote of the most similar past titles (it loses
    "reminder ⇒ Reminder" once the title holds another known word), not a
    curated keyword list per built-in (offered, declined).
  - **B** (owner) A tap applies — not a category that changes while he
    types.
  - **C** (owner) The row keeps its place, dimmed, with nothing to
    suggest — not a row that comes and goes and moves the form under the
    keyboard.
  - **D** New events only — an existing event's category was chosen.
  - **E** Recency by uses, not by time — a half-life in days forgets the
    birthdays entered in one sitting two years ago.
  - **F** Rebuilt, never updated in place — a rebuild is bounded by the
    cap and exact; a model patched event by event is one more thing that
    can drift from the events.
  - **G** The tokenizer is the search's (`searchTokens`) — one-letter
    words and bare numbers are not read, so "1:1 Ioana" is its name alone.
  - **H** A second tap undoes the apply, the pre-filled repeat included.
  - **I** No haptic on the chip — none of the form's rows makes one.
  - **J** A category counts from its creation time — not from its first
    event, which left an unused category's name standing for ever against
    the titles the person kept filing elsewhere.
  - **K** A slip is read only as a name or a habitual word, and a real
    word one letter from such a word still borrows its category the first
    time it is typed ("Shipping" beside a weekly "Shopping") — once, since
    from then on the model knows it. Not read at all, a mistyped
    "Biryhday" gets no chip; read against every word, two filings of
    "Concert" would claim "Concern".
  - **L** A large build leaves for an isolate — not slices on the UI
    isolate, where the ordering and the model's own sorting stayed
    unsliced.
  - **M** The row arrives with the form's settings, a frame or two after
    the sheet opens, as a new event's default alert does — not read by
    the opener before it opens the sheet.
- **Not found, by design**: a slip in a word's first letter, two slips in
  one word, and two letters swapped in the very middle of a six-letter
  word.
- **Review** (one independent reviewer, sixteen findings and eight gaps in
  the tests, every one answered): the chip's writes rebuilt on one rule —
  a put-back returns the form to what it would be had the chip never been
  tapped, except for what the person changed since; decisions J to L; the
  memo by the catalogue's content; the chip's put-back said to a screen
  reader; the row sized by measured width; and the evaluation counting
  every answer, where it had counted only the offers.
- **Tests.** The model's rules one case each
  (`category_suggester_test.dart`), the replay and its floors, the
  benchmark (tagged, off by default), the service
  (`category_suggestion_service_test.dart`: the catalogue, the order, the
  cap, the memo, a category's age, a build past the inline size), the form
  (`event_editor_category_suggestion_test.dart`: absent with the option
  off, the chip's four states, two applies and a put-back, a repeat the
  person changed, the height at 1.0 and 2.0, German at 2.0) and the
  switch. The whole suite went from 19,889 to 19,999.
- **Device pass**: flow `38_category_suggestion` joins the calendar suite
  (39 of 39 green on 2026-12-01): the switch on, "Birthday Ana" typed, the
  chip read and tapped, the Category row reading Birthday.
- **Follow-up, the same day** (the owner's phone, two complaints).
  - *The chip's glyph was always white.* It was drawn in the chip's ink.
    It now wears the category's colour, taken through
    `MarkerContrast.atLeast` against the ground the chip draws it on (the
    group under an outlined chip, `secondaryContainer` under a filled
    one): a category's colour is one value for both themes and a glyph is
    all stroke, so a navy glyph is lifted on the dark ground and a pale
    yellow one darkened on the light. The label keeps its ink.
    `FormChip.glyphColor` carries it.
  - *The row took too much room.* It was 80 dp with an empty band under
    the chip: the row was sized over the two widest labels of the list,
    and one long category name in his list made every state hold a second
    line. The row is now one row (48 dp) in every state: the chip stands
    beside the label on one line and shortens a name it has no room for
    with an ellipsis (`FormChip.singleLine`) — a screen reader hears the
    name whole, and the Category row shows it whole once applied. Only
    where the label leaves the chip less than its frame, its glyph and
    `FormMetrics.chipBesideLabelMinEms` of text — past about 140 % text on
    a 360 dp phone — does the chip take the line under the label, and
    that is read off the label (`measureFormText`), so no suggestion and
    no catalogue changes the row's height.
  - **N** The glyph alone takes the colour — not the chip's outline or
    fill (a chip in each category's colour reads as a set of different
    controls) and not a small `EventAvatar` disc (at 18 dp the wash is a
    smudge).
  - **O** A long name is shortened, the row stays one line — not a line
    held for the longest name (the complaint), not a chip that wraps
    inside itself (the row would change height with what is suggested),
    and not the chip moved into the Category row: on a 360 dp phone
    "Category", a chip and the value do not fit one line even with short
    names. Decision C stands: the row keeps its place with nothing to
    suggest.
  - Tests: the form's suite gains the glyph's colour on both grounds and,
    with real fonts, the one line at 1.0 and 1.3 with a name too long for
    the chip, and the chip under the label at 2.0; `form_rows_test.dart`
    gains the two chip parameters. Rendered with real fonts at 1.0, 1.3
    and 2.0, light and dark, before the gate.

## Addendum (2026-12-06 → 08): checks — rules judged per calendar period

A check is a commitment set once and judged for every day, week, month or
year since it began: one to four rules — categories, what is counted
(times, days, hours, minutes, missed sessions, ticked tasks, or a number
read from the text by a label or a custom pattern), at least or at most a
target, an optional text filter — joined by All or Any, counted by the
Report's own rules so the two never disagree. Each period is kept, missed,
left out or still open, with a streak and the share kept; a result and a
reminder can notify, ten checks at most. Checks are the calendar's fourth
view, beside Goals and the Report, which they leave unchanged.

- **Schema.** v59 creates `calendar_checks` (the `event_digests` row plus
  `notifies`, the rules and notices in one versioned JSON payload, born
  with its CRDT columns, stamped and not queued); v60 puts it on the wire
  as the twentieth synced table, queueing every row written meanwhile.
  Backup key `calendarChecks`, absent → untouched.
- **Records.** The design record is `docs/calendar-checks-roadmap.md` (the
  decisions A–ER, §4 the spec, §5 the must-not-change list, §7.1 as built
  per slice and fix run); the look is in `docs/calendar-checks-specs/`
  (`pages.md`, `sheets.md`).

## Addendum (2026-12-11): checks — custom timeframes

A check's period was one of four calendar units, for good. Asked for "a
custom timeframe, for the next year for example, or for the next 3
months", and for "every X day from X to Y, with X and Y to be optional",
a check now takes three things, alone or together:

- **A custom length.** Every N days, weeks, months or years (999 days,
  99 weeks, 99 months, 10 years at most): whole calendar units counted
  from the unit that holds a stored day, days from the day itself.
- **A last day.** A repeating check can end. Its last period is the one
  that holds the day and is judged whole; afterwards the check has
  ended: it keeps its history, is listed under Ended, plans no notice
  after its last result and frees its place among the ten from the
  second day after.
- **A one-time timeframe.** "Doesn't repeat" is one period from a first
  through a last day, ten years at most, with a page of its own shape
  and no streak.

The editor's Period group is now Repeats · Counts from · Until over a
sentence that reads the choice back; a length or a duration is typed in
one sub-sheet. The Checks page lists Custom periods, One-time and Ended
beside the four older groups, and a check's page draws a custom period
by its length in days.

- **Storage.** No schema step. The payload is version 2 only for a check
  that uses a custom length, a last day or a one-time timeframe; a check
  that uses none writes version 1's bytes, so an older build still reads
  it. An older build lists a version-2 check as made by a newer version
  and leaves it alone. Sync, backup and the Firestore rules do not move.
- **Records.** `docs/calendar-checks-roadmap.md` §11 (the decisions
  ES–FX, §11.3 the spec, §11.4 the must-not-change list, §11.6 as built
  with every review finding and its answer); the look is
  `docs/calendar-checks-specs/timeframes.md`.

## Addendum (2026-12-15): easier picks — saved filters, the date wheel, several dates

Asked for "UI easier to use with fewer clicks" in three places (issue
#8). Each decision names what was not taken.

**The Filters sheet**

- **A · Two rows in the sheet.** Under the saved-filter chips: Update
  "{name}" and Save as new filter, always there, disabled rather than
  hidden. Not a menu on Apply (one more tap on every such Apply), not a
  long press on a chip (nobody finds it).
- **B · The base lives while the sheet is open.** Update writes to the
  saved filter the sheet opened on, or the one last picked in it. A sheet
  opened later on the changed filters has none — the owner's rule: change
  and close, and it is no longer that filter. Not stored: a remembered
  base would let a filter built days later overwrite one by accident.
- **C · Reset, "No filter" and an open on no filters mean no base.** Not
  kept through a Reset: what is built after it is a new filter.
- **D · Update is one tap with an Undo, and only writes the saved
  filter.** Not a confirmation dialog (a tap more, every time); not
  "update and apply" (the sheet is draft-and-Apply, and a button that
  also closes it would be the one exception).
- **E · Save as new replaces the bookmark icon** on the Saved filter
  row: one labelled action. Not both, which would be two doors to one
  act.
- **F · Update stays enabled when the draft equals another saved
  filter**, as the list's own Update does. Not blocked: two filters on
  one lens were always allowed.

**The date picker**

- **H · The wheel returns to the grid.** In a single-date pick its Apply
  shows the month with the day marked and ringed once; a tap confirms.
  Not navigation alone: the mark is what says where the wheel landed.
- **I · Set-and-close is a setting, off** (Calendar settings → Events),
  for every single-date pick. Not a setting of the event form alone: the
  behaviour is the sheet's, and one picker that behaved two ways by
  caller would have to be learned twice.
- **L · Several dates on the first pick is a switch in the picker**, on
  the Date row of a one-time event with one date. Not the multi sheet
  for every pick (one date would cost a tap more), not a long press on a
  day.
- **M · Back to One date keeps the earliest day.** Not a disabled
  segment while several are picked: a control that does nothing reads as
  broken.

**The cue**

- **Q · One pulse with a halo, once**, when a confirming button first
  becomes usable: the dates sheet's Save at the first pick, the event
  form's Save at the first title. Never on a form that opened saveable,
  nothing under reduced motion. Not a repeating or attention-holding
  animation, and not on the range pickers' Apply (left for a later ask).

No schema step, no backup or sync field; one settings key
(`date_picker_wheel_sets_date`). The anatomy is in
`.claude/skills/calendar-events/references/subsystems.md` (§ Grid filters
and presets; § Recurrence, dates, times; § Event editor and sub-sheets).

## Addendum (2026-12-19 → 20): linked views — pages that share filters, the period or both

The Calendar, the Overview, the Report and Checks each held a filter and
a period of their own. Asked for a setting "where we could set several
links between calendars" (issue #10), a link now joins two of the four
pages and shares their Filters, their Period or both; the pages that
links connect form a group, one kind of group per part.

- **Making one.** Calendar settings → Linked views lists the links and
  adds one through a sheet: two pages, what they share and — only when
  the pages to be joined show different filters — whose filters the
  group starts with. Checks shares the period only. A linked page's
  title menu says who shares with it and leads to the page; no bar
  carries a mark.
- **The period.** One date per group, in memory: a page reports where
  its user moved it, and the others show their own unit holding that
  date when they are next in front — a month on the Calendar is its
  year on the Overview. Today on one page sends the group home. Nothing
  of it is stored; a restart starts at today.
- **The filter.** A group's filter is its owner's stored one: the
  Calendar's when the Calendar is a member, else the Overview's. Only
  the narrowing axes are shared; Holidays, Fasting, Money and the
  panel's All events stay the Calendar's own. The Report takes the
  group's categories and still counts every priority and timing.
- **The Overview, linked or not.** It filters on every axis the grid
  does, through the same Filters sheet without its Also show group,
  opened from a Filter button on its bar. Categories and Missed only
  left the options sheet, which is now List options in the ⋮. An older
  category list is converted once, and a saved view made before
  applies to the same rows.
- **Storage.** No schema step and no backup version: the links are one
  JSON list under the settings key `calendar_view_links`, the
  Overview's filter is `calendar_overview_filters`, and
  `calendar_overview_categories` is read once and never rewritten.
- **Records.** `docs/calendar-linked-views-roadmap.md` (D1–D34; §4 the
  spec, with every case as a table in §4.8; §5 the must-not-change
  list; §10 the look). The rules a change must keep are in
  `.claude/skills/calendar-events/SKILL.md` § Linked views.

## Addendum (2026-12-26 → 27): the Mac draws the Calendar page differently

With `MacLayout.active` the page is a toolbar, a grid that fills the
height and a day column beside it; a cell wide and high enough names its
events, and an event's details open in a popover. The data, the filters
and the phone's page are the same. The record is `docs/macos-calendar.md`
(§6 what a change has to know), the look `docs/macos-calendar-spec.md`.
