# Calendar checks — the pages, the designer's spec (2026-12-06)

The look of `docs/calendar-checks-roadmap.md` §4.8 (the Checks page) and §4.9 (a check's page and its period sheet). The structure is the record's; this file decides the primitives, tokens, metrics, states, semantics and words. The owner's D: the implementer builds from this file and the `design-reviewer` measures the build against it — no mock in between. Every number is a named constant; the lettered defaults (§9) are the designer's and reversible. The editor and its sheets (§4.10) are a later run.

Renders (real Roboto, scratch test since deleted; composed from the real primitives with placeholder data, since no checks code exists) in the session scratchpad `designer-pages\`: `checks_fold_light_1.0`, `checks_dark_1.0` (the whole list), `checks_fold_light_1.3`, `checks_fold_de_light_2.0`, `forms_light_1.0` (the month and year row forms), `detail_light_1.0`, `detail_de_light_2.0`, `sheet_light_1.0`, `sheet_dark_1.0`, and `measurements.txt`. The prototype drew the marks with a local painter that is §2.6's spec; everything else was the real widget.

**Amended since.** This file is the spec as the designer wrote it. The record's later decisions (`docs/calendar-checks-roadmap.md` §3, from AB on) win wherever the two differ, and the record's §7.1 says what was built. The places a build or a review found stale here: §3 — what a check's page draws while it loads, when its check is blocked, before its first period and with nothing decided yet (BZ), and while a read lasts (CA); §3.2 — in the running period a rule already kept says its count (CC), and in every other form but the open one a rule row says its count first (CM); a paused or left-out meter's fill has an alpha of its own (DG), and the Now heading reserves its lines over every state word (DH); §3.4 — while a read lasts the section label that says "Reading…" keeps its ink (DF), and an axis that has to step prefers a short month name scaled down to a letter (DJ); §4 — the sample row's id carries its rule's index (CL, written in below and in §7.1), a number that is not summed is written bare (CN), a missed and a planned occurrence wear a state glyph before the chevron (DI), and a day's or a week's title names a year that is not this one (DB); §8 — a rule row's sentence is never cut on a check's page and its period sheet (DK); between an edit that changes a check's period and the read under the new one, everything drawn per period follows the period the drawn figures were read under (DE). Heights the look review measured where they differ from the ones written here: the Now rule row at English 1.3 is 126.8 dp (§3.2 says 103); the year strip's row is 186 dp at English 2.0 and 226 at German 2.0 (§3.4: 153 and 193); the Streak row is 130 dp at German 2.0.

## Contents

1. Precedents
2. The Checks page
3. A check's page
4. The period sheet
5. The states
6. Metrics
7. Semantics ids
8. Text scale and German
9. Lettered defaults
10. What to re-render after the build

## 1. Precedents — what each gives

| Precedent | What is kept |
| --- | --- |
| The Report page (`calendar_report_page.dart` :649–760) | the `Scaffold` on `pageGround`, `resizeToAvoidBottomInset: false`, the bar (`CalendarViewMenu` title, `AppBarMetrics`, `pageGround`, no scroll tint), `CalendarOverflowMenu`, the band fixed above the scroll |
| `ReportBand` (`report_body.dart` :60) | the band is one `AgendaPeriodNav` whose title is a menu (▾) and whose count line is the page's summary; `titleTemplates` so a step never moves the body; a no-break space while nothing is known |
| The Goals card (`report_analytics_cards.dart` :66–117, :219) | the state glyph at the label line's end (`labelTrailing`), never a trailing column; the glyph family (`check_circle` / `timelapse` / `hourglass_bottom` / `error_outline` / `radio_button_unchecked`) and its colour roles; nothing `error` red for pace; caption lines from templates, never values |
| The details spec (`calendar-report-details-spec.md`) | `FormMeterRow(leading: null)` for a row that names a period; `labelColor: primary` on the period holding today; `reportLabelEnd` (state glyph · `ReportMetrics.cueGap` · chevron); `reportDetailHint`; `ReportDetailReadRow` for read rows; `ReportDetailScroll`'s geometry; period lists as `FormRowShell` in a lazy sliver; "first figure bare" captions |
| `ReportYearStripPainter` (`report_year_cards.dart` :833) | tiles on a pitch of `(width + columnGap) / slots`, edges snapped to physical pixels, `ReportMetrics.whenCellRadius` corners, a hollow 1 dp `outline` tile for what is still ahead; the axis rule of `_YearAxis` (MMM, else the narrow letter, scaled down to its pitch, one line) |
| `FormMeterRow` (`meter_and_stepper_rows.dart` :19) | `chart:` — a self-sized widget in the meter's place — is how a row draws its marks; `captionLines:` fixes the height |

No form primitive changes and no new one: every row below is `FormMeterRow`, `FormRowGroup` / `FormRowShell`, `FormSectionLabel`, `FormActionRow`, `ReportDetailReadRow` or `AgendaPeriodNav` as they are. One new calendar widget draws the marks (§2.6).

## 2. The Checks page

`lib/pages/calendar_checks_page.dart`; top to bottom at 360 × 780.

### 2.1 Bar

| Element | Spec |
| --- | --- |
| AppBar | the Report's `_buildBar` shape: `titleSpacing: CalendarViewMenu.titleSpacing`, `excludeHeaderSemantics: true`, `toolbarHeight: AppBarMetrics.toolbarHeight`, `backgroundColor: pageGround`, `surfaceTintColor: transparent`, `scrolledUnderElevation: 0`, icon themes `AppBarMetrics.glyphSize` in `onSurface`. |
| Title | `CalendarViewMenu(page: CalendarViewPage.checks, …)`; the label "Checks". |
| + | `IconButton(icon: Icons.add_rounded, iconSize: AppBarMetrics.glyphSize, tooltip: calendarCheckAdd "Add check")`, id `checks-add`. At `CheckMetrics.maxChecks`: `onPressed: null` (38 %, in place) and the tooltip `calendarCheckAddFull` "You have 50 checks — delete one to add another". |
| ⋮ | `CalendarOverflowMenu(identifier: checks-more, …)` with the Report's five callbacks. |

### 2.2 The band — one `AgendaPeriodNav`, fixed above the scroll

| Part | Spec |
| --- | --- |
| Title | the timeframe: week `ReportLabels.weekSpan(start, end)` ("Nov 30 – Dec 6", de "30. Nov. – 6. Dez."), month `DateFormat.yMMMM`, year `DateFormat.y`. `titleTemplates`: `ReportBand`'s list without its menu labels — the year, the twelve `yMMMM`, and per month a same-year and a cross-year week span with two-digit days — so a step or a scale change never moves the body. |
| Title tap = the scale | `onTitleTap` opens `showFormMenu(alignment: FormMenuAlignment.center)` anchored to the title, `FormMetrics.menuWidth`, three `FormMenuChoiceItem` radio rows: Week (`Icons.view_week_rounded`, `calendarFormatWeek`, id `checks-scale-week`), Month (`Icons.calendar_view_month_rounded`, `dayListModeMonth`, `checks-scale-month`), Year (`Icons.calendar_today_rounded`, `dayListModeYear`, `checks-scale-year`). `titleTooltip` `calendarCheckScaleTooltip` "Week, month or year". A pick writes `SettingsKeys.checksScale` and opens the new scale's timeframe holding `min(shown timeframe's end, today)` (default B). |
| Count line | the summary (default A): `calendarCheckSummary` "{kept} kept · {missed} missed · {open} open", a figure at 0 dropped ("3 kept · 2 open"); `subtitleTemplate` "88 kept · 88 missed · 88 open" in the locale; a no-break space `' '` while loading or with no check. A check counts **kept** in a timeframe when every decided period in it is kept, **missed** when any is missed, **open** when none is decided; left-out periods pass; paused, needs-a-category and newer-version checks are not counted. *(Since record BF, 2026-12-07: once a read has lasted `CheckMetrics.readingCueDelay` the line reads `calendarCheckReading`, "Reading your events…", until the list lands. The nav fits its count line on one line by shrinking it, so `subtitleTemplate` does nothing without `compactSubtitle`, and the page passes none.)* |
| ◄ | `onPrevious` null (38 %) at the timeframe holding today − `CheckMetrics.historyYears`. Tooltip `overviewPeriodPrevious`. |
| ► | null on the running timeframe (record P) — disabled in place, never hidden. Tooltip `overviewPeriodNext`. |
| Today slot | null on the running timeframe; else returns to it. Tooltip `overviewPeriodHome(<running timeframe's title>)`. |
| Ids | `checks-nav-previous` / `-next` / `-today` / `-title`. |
| Height (measured, ±1) | **52 / 97 / 146 dp** at 1.0 / 1.3 / 2.0 (the Report's band is 74 / 93 / 142; at 1.3 the render's templates were German, an en build may measure 93). *As built (the design review, 2026-12-07): at 1.3 the band is 97 dp where a title template wraps to two lines — German — and 64 dp where none does — English.* The count line shrinks to fit at 2.0 as the nav's rule says (`checks_fold_de_light_2.0`). |

### 2.3 The body

`CustomScrollView` in a `Semantics(container: true, identifier: checks-body)` → `SliverPadding(left/right RowMetrics.groupInset, top FormMetrics.bodyTop, bottom FormMetrics.bodyBottom + max(viewInsets.bottom, viewPadding.bottom))`. Per group (record R), in the order Every day · Every week · Every month · Every year · Paused, a group drawn only when it holds a check: `FormSectionLabel` (`calendarCheckEveryDay` … `calendarCheckPausedSection`) then the rows as one keyed `SliverList.builder` of `FormRowShell(first, last)` (≤ 50 rows; the group look is `FormRowGroup`'s). Groups separated by the shell's `trailingGap` (`RowMetrics.groupGap`). No `Card`, no elevation. The page answers `RouteSubscription` as the Report does.

### 2.4 The check row — `CalendarCheckListRow` (a composition, `lib/widgets/calendar_check_list_row.dart`)

*(Specified as `CalendarCheckRow` in `calendar_check_row.dart`; built with `List` in both names, since `CalendarCheckRow` is the `calendar_checks` table's row class. A check's page keeps §3's `CalendarCheckRuleRow`.)*

One `FormMeterRow`:

| Part | Spec |
| --- | --- |
| `leading` | null — a check has no avatar (a colour or icon per check is deferred, record §9); text at `RowMetrics.groupInset`, hairline at `dividerIndentPlain` (16). |
| `label` | the check's name, else the derived name (`CheckLabels`); 15 / 500 `onSurface`, the primitive's two lines then an ellipsis. |
| `labelTrailing` | `reportLabelEnd(state: <the row's state glyph, §5>, opens: <the row opens>)` — glyph, `ReportMetrics.cueGap`, `FormChevron`. A newer-version row opens its page (default F), so every row carries the chevron. *(Since the design review, 2026-12-07: a row with no state — a past timeframe, record AP — keeps the glyph's slot as an empty box, so a name wraps the same with a glyph and without.)* |
| `caption` | §2.5's words; `captionLines` from templates (§2.5), never the value. |
| meter or marks | **form 1** — the timeframe holds one period of the check (equal scale, or the check's period is longer): `fraction` = one rule: value ÷ target (clamped; `atMost` alike, full at the limit); several rules: `all` satisfied ÷ rules, `any` the best rule's value ÷ target. **forms 2 and 3** — the timeframe holds several: `chart: CalendarCheckStrip` (§2.6) and no fraction. |
| `meterColor` | `primary`; `onSurfaceVariant` when the row's state is missed (lost or closed missed) — a full `primary` bar on a missed "at most" read as success in the render (`checks_dark_1.0`, the mobility row). |
| `onTap` | the check's page (`AppNavigator.toCalendarCheck(id)`); a needs-a-category row opens the editor on that check (record §4.8). |
| Semantics | the primitive's one node: `semanticsLabel` §7.2, `semanticsHint` `reportDetailHint` ("Opens details"; a needs-a-category row `calendarCheckOpensEditorHint` "Opens the editor"), `identifier: checks-row-<checkId>`. |
| Paused (record AA) | dimmed by parts, never by an `Opacity` over the row: `labelColor: onSurface` at `FormMetrics.switchedOffTextAlpha` (6.58 : 1 light, 7.15 dark), `meterColor` / the strip's kept and share fills at the same alpha (3.34 / 5.62), the caption at full `onSurfaceVariant` (an alpha of 0.72 on it measured 4.16 : 1 in light — under AA), the pause glyph at full `onSurfaceVariant`. Still a button. |

**Which form, per group and scale** — rows of one group share one form, so nothing jumps between them:

| Group \ scale | Week | Month | Year |
| --- | --- | --- | --- |
| Every day | form 2, 7 slots (the week's days from the week start) | form 2, 31 slots (slot = day of month − 1; past the month's length blank) | form 3, 12 month shares |
| Every week | form 1 | form 2, 5 slots (the month's weeks by middle day, left-aligned; a 4-week month leaves slot 5 blank) | form 3, 12 month shares |
| Every month | form 1 (the month holding the week's end, or today's while running) | form 1 | form 2, 12 slots |
| Every year | form 1 | form 1 | form 1 |
| Paused | the form of the check's period on that scale (a newer-version row: form 1 on a bare track) | | |

Slot counts are fixed per scale (default C), so a step from a 4-week month to a 5-week one, or from February to March, never moves a mark under the finger.

Heights (360, measured ±1; the row's two-line name adds one label line, 20 dp at 1.0):

| Row | 1.0 | 1.3 | 2.0 en | 2.0 de |
| --- | --- | --- | --- | --- |
| form 1, a running timeframe | 66 | 100.8 (two template lines) | 144 | 176 (three) |
| forms 2 / 3 | 78 (de 96, two lines) | 112.8 | 192 | 192–228 |
| a past timeframe, Paused | 66 | 77.4 | 104 | 140 |

*(As built since record BC — measured on `b38b2e5a` for a one-digit "times" check with a one-line name, pinned in `test/widgets/calendar_checks_page_test.dart`:)*

| Row | en 1.0 | en 1.3 | en 2.0 | de 2.0 |
| --- | --- | --- | --- | --- |
| form 1, the running week | 66 | 100.8 | 176 (three lines) | 176 |
| form 2, a daily check on the week | 78 | 112.8 | 152 (two) | 188 (three) |
| form 1, paused, on the running week | 66 | 100.8 (two) | 140 | 140 |
| form 1, a past week | 66 | 77.4 | 140 (two) | 104 (one) |

*(Six cells differ from the table above, which counted a paused row as a past one and took its 2.0 column from sample captions. A row is sized over every template its check can take (§2.5): a paused row on a running timeframe keeps the running templates behind "Paused · "; at English 2.0 "On course · 88 of 3 planned · 88 in a row" takes three lines and "Counts from Jan 28, 2026" two; German's past templates fit one. Record §7.1, "The face's fix pass A as built".)*

*(As built since the record's BK, BL and BN — `3a350a97`: a row is as tall as its name and the caption lines it reserves, or the caption it shows when that is taller, so a two-line name no longer takes its second line out of the reserve and no caption is cut. Measured for the running week, forms 1 / 2 / 3:)*

| Locale, scale, width | a one-line name | a two-line name |
| --- | --- | --- |
| en 1.0, both widths | 66 / 78 / 78 | 86 / 98 / 98 |
| en 1.3, 360 | 100.8 / 112.8 / 112.8 | 126.8 / 138.8 / 138.8 |
| en 1.3, 412 | 77.4 / 89.4 / 112.8 | 103.4 / 115.4 / 138.8 |
| en 2.0, 360 | 176 / 152 / 152 | 216 / 192 / 192 |
| en 2.0, 412 | 140 / 152 / 152 | 180 / 192 / 192 |
| de 1.0, 360 | 66 / 96 / 96 | 86 / 116 / 116 |
| de 1.0, 412 | 66 / 78 / 78 | 86 / 98 / 98 |
| de 1.3 | 100.8 / 112.8 / 112.8 | 126.8 / 138.8 / 138.8 |
| de 2.0, 360 | 176 / 188 / 188 | 216 / 228 / 228 |
| de 2.0, 412 | 140 / 152 / 188 | 180 / 192 / 228 |

*(A paused row and a period not counted wear the quiet meter (BN); "On course" counts no further than the target (BK). Record §7.1, "The face's third fix pass as built".)*

### 2.5 The row's words and its templates

Separator ` · `, first figure bare where the unit is the measure's (the details spec's F); state words are the record's (§4.13). Existing keys reused where the wording is identical: `reportOfTotal`, `reportGoalMoreBy` / `MoreToday`, `reportGoalAmountMoreBy`, `reportGoalDone`, `reportGoalPlanned`, `reportGoalLimit`, `reportGoalStreak`, `reportGoalMissed`, `reportHours`.

| State | Caption (en) |
| --- | --- |
| form 1, open | `3 of 5 · 2 more by Sunday` (hours `2.5 h of 5 h · 2.5 h more by Sunday`; the last day `one more today`) |
| on course | `On course · 5 of 5 planned` |
| behind | `Behind · 1 of 5` |
| kept / secured | `Kept · done for the week` |
| missed / lost | `Missed · 3 of 5`; an at-most rule `Missed · 2 · limit 1` |
| several rules | the state word, then `2 of 3 rules` (`Behind · 1 of 2 rules`) |
| forms 2 / 3, running | `Kept 3 of 4 days · today open` (`· this week open` / `· this month open`; a decided running period is counted and the tail dropped) |
| a past timeframe | form 1 `Kept · 5 of 5` / `Missed · 3 of 5` / `Not counted · 2 of 5`; forms 2 / 3 `Kept 3 of 4 weeks` |
| the streak | `· 4 in a row` appended when ≥ 2, only while the timeframe holds today |
| before the check began | `Counts from Mar 3` |
| paused | `Paused · ` + the caption the row would read, without the streak |
| needs a category | `Needs a category` |
| newer version | `Made by a newer version` |

**Templates.** One line count per group, at the group's caption width (`groupWidth − RowMetrics.groupInset − FormMetrics.rowEndPadding`: 300 dp at 360, 352 at 412), the most any template of the group's checks wraps to: every caption form above that the row can take, figures written in `ReportMetrics.goalTemplateDigit` with **the check's own target's digit count** (value one digit more), the streak as `ReportMetrics.goalTemplateStreak`, the locale's longest weekday name for "by {day}", the longest short date for a month or a year. Re-measured on a change of width, scale, locale, week start or the group's check definitions, never on a value — the Goals card's memo. Measured (360; 1.0 / 1.3 / 2.0): form 1 running en 1 / 2 / 2, de 1 / 2 / 3, ro 1 / 2 / 3; forms 2 / 3 en 1 / 2 / 2, de 2 / 2 / 3, ro 2 / 2 / 3; past and paused en 1 / 1 / 1, de 1 / 1 / 2. A three-digit hours template with page-wide 8s ran 2 lines at en 1.0 and left a blank line in every week row — hence the per-target digits.

*(Since record BC, 2026-12-07: the count is per row, over that check's own templates — one check with a long template added a blank line to every row of its group, 84 dp where the table above says 66. A check stopped by what it is — needs a category, a pattern that cannot be read, a newer version — is sized over its block's words alone; the target is written as the caption writes it, and only what varies in 8s. The layout is memoised on the width, the text scale, the style, the direction and the template strings. The measured counts above are those of a one-digit "times" check.)*

### 2.6 The marks — `CalendarCheckStrip` + `CalendarCheckStripPainter` (`lib/widgets/calendar_check_strip.dart`, new)

One widget, one painter, used by the row (forms 2 and 3) and by a check's page (§3.3). `CalendarCheckStrip({required List<CheckMark> marks, required int slots, bool dimmed = false, List<CheckStripLabel>? axis})`; `ExcludeSemantics` always — the row or the strip row speaks for it.

Geometry: height `CheckMetrics.markHeight` (16) at the text column's width; pitch `(width + ReportMetrics.columnGap) / slots`; a tile from its pitch's start to the next less one whole gap (`max(1 px, columnGap)` snapped), edges snapped to physical pixels; corners `ReportMetrics.whenCellRadius`; a `RepaintBoundary`. Tile widths at 360: 7 slots 41.1 dp, 5 → 58.4, 12 → 23.2, 31 → 7.7, 53 → 3.7. The painter repaints on a change of marks, slots, the four colours, `dimmed` or the pixel ratio.

| Mark | Drawn | Colour role | No-colour cue |
| --- | --- | --- | --- |
| kept | full tile, filled | `primary` (`dimmed`: at `switchedOffTextAlpha`) | a full block |
| missed | a stub `CheckMetrics.missedMarkHeight` (= `FormMetrics.meterHeight`, 4) on the tile's bottom edge | `onSurfaceVariant` | a low dash on the baseline |
| the running period, open | a ring `CheckMetrics.runningRingWidth` (2), stroked inside the tile; under a tile narrower than `CheckMetrics.ringMinTileWidth` (8) a 1 dp ring and a tick `runningTickHeight` (2) × the tile's width in the axis gap under it | `primary` | a hollow tile with a heavy edge |
| running, secured / lost | drawn as kept / missed | | |
| left out | a bar `CheckMetrics.excusedMarkThickness` (2) across the tile's middle | `outline` | a mid-height dash |
| after today | a 1 dp ring (`CheckMetrics.futureRingWidth`) — the year strip's "ahead" | `outline` | a hollow tile with a thin edge |
| before the check began, a blank slot | nothing | — | an empty slot |
| a month's share (form 3) | the tile in the track colour, filled from the bottom to `max(missedMarkHeight, share × height)`; a month with decided periods and none kept draws the missed stub on the track; the running month adds the running ring; a month after today the future ring; a month before the start nothing | fill `primary`, track `rowDivider` | the fill's height |

*(Since record BD, 2026-12-07, after both reviews of the build: the running month's share draws its track and fill inset by its ring's width and `CheckMetrics.runningKeylineWidth` (1), so the ring stands clear of a full share; a strip with no mark at all — a check that cannot be judged, a timeframe wholly before the check began — paints every slot as a track tile, where a strip with any mark keeps its blank slots blank; and the heavy ring or the thin ring with its tick is chosen once per paint from the unsnapped tile width, so every day of a month wears the same.)*

### 2.7 The empty state and the scoped empty state

No check at all: the band as above with a blank count line and ◄ ► and Today disabled; the body is `FormCaption(text: calendarCheckEmpty, padding: FormMetrics.groupCaptionPadding)` — "A check is a rule you keep — cardio 5 times a week, say. Each day, week, month or year it is kept or missed." — then `RowMetrics.groupGap`, then `FormRowGroup(trailingGap: false)[FormActionRow(glyph: Icons.add_rounded, label: calendarCheckAdd, identifier: checks-empty-add)]`; the caption carries `identifier: checks-empty`. A timeframe before a check began keeps the check's row in its group: "Counts from {date}", the strip's slots blank or the meter's bare track.

### 2.8 The view menu's and the drawer's rows

Fourth radio row of `CalendarViewMenu._items`, after Report: `Icons.fact_check_rounded`, label `calendarChecks` (Checks · Checks · Verificări), id `calendar-checks-open`. Drawer, after Report in the Calendar group: the same icon and title, subtitle `calendarChecksRowDesc` "Rules you keep, week by week" (de "Regeln, die du einhältst, Woche für Woche", ro "Reguli pe care le respecți, săptămână de săptămână"), id `drawer-calendar-checks`.

## 3. A check's page

`lib/pages/calendar_check_detail_page.dart`; `Scaffold(backgroundColor: pageGround, resizeToAvoidBottomInset: false)`; the body is `ReportDetailScroll`'s geometry (its own container id `check-detail-body`), groups separated by `RowMetrics.groupGap`.

### 3.1 Bar

`SettingsAppBar(title: <name or derived name>, identifier: check-detail-title)` — the level-1 heading, one line, ellipsis — with actions: **Edit** `IconButton(Icons.edit_outlined, AppBarMetrics.glyphSize, tooltip calendarCheckEdit "Edit check")`, id `check-detail-edit`; **⋮** `PopupMenuButton` of `FormMenuItemRow`s (id `check-detail-more`): Pause `Icons.pause_rounded` / Resume `Icons.play_arrow_rounded` (`check-detail-pause`, one id for both), Duplicate `Icons.content_copy_rounded` (`check-detail-duplicate`, disabled at 50), a divider, Delete `Icons.delete_outline_rounded` in `error` (`check-detail-delete`) → `AppDialogs.confirm(isDestructive: true)`, the digests' dialog (no third style). A newer-version check: Edit, Pause and Duplicate disabled in place, Delete live.

### 3.2 Now — `FormSectionLabel` + `FormRowGroup`

| Element | Spec |
| --- | --- |
| Label | the running period's name (`overviewPeriodThisWeek`, `overviewPeriodThisMonth`, `upcomingPeriodWholeYear`, new `calendarCheckToday`), and as its `trailing` the check's state word in the label's capitals — OPEN, ON COURSE, BEHIND, KEPT, MISSED, NOT COUNTED, PAUSED (default G). One node. |
| A rule row — `CalendarCheckRuleRow` (shared with §4) | `FormMeterRow(leading: EventAvatar(<the rule's first category's icon and colour>), compactLeading: FormGlyph(same))` — "Every category": `FormGlyph(Icons.category_rounded)` in `onSurfaceVariant` in both slots; `label` the rule's sentence (`CheckLabels`); `labelTrailing: reportLabelEnd(state: <the rule's glyph, §5>, opens: true)`; `caption`: open `3 of 5 · 2 more by Sunday`, secured `3 of 3 · done for the week`, lost `Missed · 2 · limit 1`, on course `On course · 5 of 5 planned`, behind `Behind · 1 of 5`; `captionLines` from the rule's templates at the glyph-row width (`ReportDetailScroll.glyphRowTextWidth`); `fraction` value ÷ target, `meterColor` `primary` (`onSurfaceVariant` when lost); `onTap` opens the running period's sheet (§4); id `check-detail-rule-<n>` (n 0–3). |
| Heights | 66 (86 with a two-line rule) / 103 / 144–180 dp. |

### 3.3 So far — `FormSectionLabel` + `FormRowGroup` of three `ReportDetailReadRow`s

| Row | glyph | label → value | id |
| --- | --- | --- | --- |
| Streak | `Icons.local_fire_department_rounded` | "Streak" → `4 weeks · best 11` (the best part `· best …` until the progressive best streak lands, measured on the same templates) | `check-detail-streak` |
| Kept | `Icons.pie_chart_outline_rounded` | "Kept" → `31 of 40 weeks · 78 %` | `check-detail-kept` |
| Since | `Icons.history_rounded` | "Since" → `DateFormat.yMMMMd` of the first period's start | `check-detail-since` |

Best streak is folded into the Streak row (default H). Templates `88 weeks · best 88`, `88 of 88 weeks · 100 %`, the locale's longest `yMMMMd`. 62 / 67.4 / 130 dp.

### 3.4 A year of periods

| Element | Spec |
| --- | --- |
| Nav | `AgendaPeriodNav(title: DateFormat.y, subtitle: null, onTitleTap: null)` inside the scroll at the groups' inset; ◄ null at the year of the check's first period, ► null on the running year, Today back to it (`overviewPeriodHome`). Ids `check-detail-nav-previous` / `-next` / `-today` / `-title`. A yearly check has no nav. 52 / 52 / 55 dp. |
| Strip row | `FormRowGroup` of one `FormMeterRow(leading: null, label: <the year's tally: "31 of 40 weeks kept">, caption: "8 missed · 1 not counted", captionLines from templates, chart: CalendarCheckStrip(axis: …), onTap: null)`, id `check-detail-strip`. Slots: weekly 53 (slot = the week's index in the year by its middle day; a 52-week year leaves the last blank), monthly 12, daily 12 month shares (form 3 — "365 days drawn as months"), yearly `CheckMetrics.historyYears + 1` years, oldest first. Axis under the strip, `ReportMetrics.yearAxisPadding` above it: month names on months and shares, at each month's first week on weeks, the year (`yy`) on years — `MMM`, else the narrow letter, scaled down to its pitch, one line, `RowMetrics.sectionLabelFontSize` in `onSurfaceVariant` (the Months card's axis rule; copied, `report_year_cards.dart` untouched). 100 / 115.4 / 153 dp (de 2.0 193 with its caption on two lines). |
| Section label | Days · Weeks · Months · Years (`reportDetailDays` … and new `calendarCheckYears`). |
| Period rows | newest first, from the year's last period up to today down to the year's first (or the check's first). `FormMeterRow(leading: null)`; label: day `DateFormat.MMMEd`, week `ReportLabels.weekSpan`, month `DateFormat.MMMM`, year `y`; `labelColor: primary` on the running period; `labelTrailing: reportLabelEnd(state glyph, opens: true)`; caption `{value} of {target} · {state word}` (several rules `2 of 3 rules · Kept`; left out `2 of 5 · Not counted`; running `3 of 5 · Open` / `On course`); `fraction` as §2.4's form 1, `onSurfaceVariant` when missed; `onTap` opens §4; id `check-detail-period-<yyyy-mm-dd>` of the period's start. A daily check's rows sit under a `FormSectionLabel` per month (`DateFormat.MMMM`, `trailing` "24 of 30 kept"), each month its own shell run. |
| Lazy, fixed extents | one `SliverVariedExtentList.builder` over the year's items (month labels and rows): a row's extent = `RowMetrics.twoLinePadding.vertical + scaler(labelLineHeight) × labelLines + scaler(captionLineHeight) × captionLines + meterGap + meterHeight`, plus `RowMetrics.dividerThickness` under every row but a run's last, which adds `RowMetrics.groupGap`; a label's = `scaler(14) + RowMetrics.sectionLabelBottomPadding`. `labelLines` and `captionLines` measured once per (width, scale, locale, kind) on templates (the widest period label of the kind; the caption forms above in 8s), never on a value. 66 / 77.4 / 104 dp; 140 at German 2.0. |

## 4. The period sheet — `CalendarCheckPeriodSheet`, a filler

| Element | Spec |
| --- | --- |
| Route | the filler shape (`sheet-chrome.md`): `showModalBottomSheet(isScrollControlled, useSafeArea, showDragHandle: false, backgroundColor: pageGround, shape: top sheetRadius)` → `FractionallySizedBox(heightFactor: FormMetrics.sheetHeightFactor)` → `Column(stretch)`; route drag, no `PopScope`, no `FormSheetFrame`; wrapped in `FormSheetSemanticsRefresh` (it opens the event's detail sheet over itself). Joins `sheet_bottom_clearance_test.dart`. |
| Header | `FormSheetHandle`, `FormSheetHeader(leadingIcon: close_rounded, leadingTooltip: close, title: <the period: day DateFormat.MMMMEEEEd, week weekSpan, month yMMMM, year y>, trailing: SizedBox.shrink(), trailingInset: FormMetrics.headerActionInset, leadingIdentifier: check-period-close)`; no hairline (a filler). Live-apply: the one write is the action row. |
| Body | `CustomScrollView`, padding `groupInset`, `bodyTop`, `bodyBottom + max(viewInsets.bottom, viewPadding.bottom)`. |
| 1 — the action | `FormRowGroup[FormActionRow(glyph: Icons.remove_circle_outline_rounded, label: calendarCheckLeaveOut {period, select} "Don't count this day / week / month / year", identifier: check-period-exclude)]`; left out: `Icons.add_circle_outline_rounded`, `calendarCheckCountAgain` "Count this week again". First, because it is about the whole period and nothing above it changes height (default I). Disabled in place while its write runs. 48 / 48 / 92 dp. |
| 2 — one group per rule | `FormRowGroup`: the rule's `CalendarCheckRuleRow` (§3.2) with `onTap: null`, the state glyph alone (no chevron), caption for a closed period `{value} of {target} · Kept` / `Missed` / `Not counted`; id `check-period-rule-<n>`; then its samples in day order. |
| A sample row | `FormMeterRow(leading: EventAvatar(<the event's look, EventSummaryProvider.colorFor>), compactLeading: FormGlyph, label: <title>, labelTrailing: FormChevron, caption: "{day} · {what it added}", captionLines from templates, no meter)` — day `DateFormat.MMMEd`; added: times / days `+1`, minutes `+35 min`, hours `+1.5 h`, tasks `+3 ticked`, a text number `+35`, missed (the measure) `+1 missed`; a missed occurrence `{day} · missed`; a planned one `{day} · planned · +1`; an occurrence of a number rule with no number `{day} · no number found` (default J). `onTap` → `EventSheetsFlow.openDetail`; id `check-period-sample-<rule>-<eventId>-<yyyy-mm-dd>` (CL: one occurrence can count under two rules); 62 / 67.4 / 130 dp (a two-line title adds a label line). Lazily built (`SliverList.builder` of `FormRowShell`). |
| A rule with no sample | the header row alone, then `FormCaption(calendarCheckNothingCounted "Nothing counted", padding: groupCaptionPadding)`, id `check-period-empty-<n>`. |

## 5. The states

Contrast computed from the tokens on `rowGroup` (light `#FEF7FF`, dark `#211F26`); a state indicator needs 3 : 1. Glyphs are `FormTrailingGlyph` (20 px) at the label line's end, then the chevron (`outline`, 4.33 / 5.14).

| State | Glyph | Colour role | Light | Dark | Without colour | Spoken |
| --- | --- | --- | --- | --- | --- | --- |
| Kept (closed, or secured) | `check_circle_rounded` | `primary` | 6.12 | 9.56 | filled check | "kept" |
| Missed (closed, or lost) | `error_outline_rounded` | `onSurface` | 16.23 | 12.57 | ring with "!" | "missed" |
| Open | `radio_button_unchecked_rounded` | `onSurfaceVariant` | 8.88 | 9.56 | empty ring | "open" |
| On course | `timelapse_rounded` | `onSurfaceVariant` | 8.88 | 9.56 | part-filled ring | "on course" |
| Behind | `hourglass_bottom_rounded` | `onSurfaceVariant` | 8.88 | 9.56 | hourglass | "behind" |
| Not counted | `remove_circle_outline_rounded` | `onSurfaceVariant` | 8.88 | 9.56 | ring with a bar | "not counted" |
| Paused | `pause_circle_outline_rounded` | `onSurfaceVariant` | 8.88 | 9.56 | pause ring | "paused" |
| Needs a category | `link_off_rounded` | `error` | 6.21 | 9.54 | broken link | "needs a category" |
| Made by a newer version | `system_update_alt_rounded` | `onSurfaceVariant` | 8.88 | 9.56 | tray arrow | "made by a newer version" |
| Mark: kept fill / share fill | — | `primary` | 6.12 (4.97 on the track) | 9.56 (7.20) | block / fill height | — |
| Mark: missed stub; missed meter | — | `onSurfaceVariant` | 8.88 (7.21 on the track) | 9.56 (7.20) | low dash | — |
| Mark: running ring | — | `primary` | 6.12 | 9.56 | heavy hollow | — |
| Mark: left out, after today | — | `outline` | 4.33 | 5.14 | mid dash / thin hollow | — |
| Paused label / fill | — | `onSurface` / `primary` at 0.72 | 6.58 / 3.34 | 7.15 / 5.62 | the pause glyph and word | — |
| The running period's label | — | `primary` | 6.12 | 9.56 | it is the first row; "Open" in its caption | — |

The track (`rowDivider`, 1.23 / 1.33) is decoration; no state is told by it alone. Section labels `onSurfaceVariant` on `pageGround` 8.13 / 10.91. Nothing is `error` red but a check that cannot be judged.

## 6. Metrics

New in `CheckMetrics` (`lib/constants/calendar_check_metrics.dart`, beside the data limits):

| Constant | Value | Used by |
| --- | --- | --- |
| `markHeight` | 16 | the strip's tiles (the year strip's `yearTileHeight`, named for checks) |
| `missedMarkHeight` | `FormMetrics.meterHeight` (4) | the missed stub; a share's floor |
| `excusedMarkThickness` | 2 | the left-out bar |
| `runningRingWidth` | 2 | the running ring |
| `futureRingWidth` | 1 | the after-today ring |
| `ringMinTileWidth` | 8 | under it the running mark is a 1 dp ring and a tick |
| `runningTickHeight` | 2 | the tick in the axis gap |
| `monthDaySlots` | 31 | a month of days |
| `monthWeekSlots` | 5 | a month of weeks |
| `yearWeekSlots` | 53 | a year of weeks on a check's page |

Reused, not renamed: `ReportMetrics.columnGap` (the marks' gap), `whenCellRadius` (their corners), `yearAxisPadding` (strip to axis), `cueGap`, `goalTemplateDigit`, `goalTemplateStreak`; `FormMetrics.switchedOffTextAlpha` (paused), `meterGap`, `meterHeight`, `bodyTop`, `bodyBottom`, `sheetHeightFactor`, `headerActionInset`, `groupCaptionPadding`, `menuWidth`; `RowMetrics.groupInset`, `groupGap`, `dividerIndentPlain`, `twoLinePadding`, `dividerThickness`, `sectionLabelFontSize`, `sectionLabelBottomPadding`; `AppBarMetrics.toolbarHeight`, `glyphSize`; `DateTime.daysPerWeek` and `DateTime.monthsPerYear` for the 7 and 12 slots, `CheckMetrics.historyYears + 1` for the years.

## 7. Semantics

### 7.1 Ids (new `SemanticsIds`, kebab-case; none renamed)

Checks page: `calendar-checks-open` (view menu), `drawer-calendar-checks`, `checks-add`, `checks-more`, `checks-nav-previous` / `-next` / `-today` / `-title`, `checks-scale-week` / `-month` / `-year`, `checks-body`, `checksRow(id)` → `checks-row-<checkId>`, `checks-empty`, `checks-empty-add`.

A check's page: `check-detail-title`, `check-detail-edit`, `check-detail-more`, `check-detail-pause`, `check-detail-duplicate`, `check-detail-delete`, `check-detail-body`, `checkDetailRule(n)` → `check-detail-rule-<n>`, `check-detail-streak`, `check-detail-kept`, `check-detail-since`, `check-detail-nav-previous` / `-next` / `-today` / `-title`, `check-detail-strip`, `checkDetailPeriod(start)` → `check-detail-period-<yyyy-mm-dd>`.

The sheet: `check-period-close`, `check-period-exclude`, `checkPeriodRule(n)` → `check-period-rule-<n>`, `checkPeriodSample(rule, eventId, day)` → `check-period-sample-<rule>-<eventId>-<yyyy-mm-dd>` (CL), `checkPeriodEmpty(n)` → `check-period-empty-<n>`.

### 7.2 Labels, hints, headings

- Bar titles are the level-1 headings (`CalendarViewMenu`; `SettingsAppBar`). The page's section labels (the groups; Now, So far, the period list's label) are level-2 headings: `Semantics(container: true, header: true, headingLevel: 2, label: <text as written, then the trailing>, child: ExcludeSemantics(FormSectionLabel(…)))` — the uppercase rule (default K). The sheet's labels stay plain.
- A check row: `{name}. {state word}: {caption spoken}` with units and the marks summed — "Cardio at least 5 times a week. Open: 3 of 5 times, 2 more by Sunday, 4 weeks in a row." / "Stretch 10 min a day. This week: 2 days kept, 1 missed, today open, 3 to come." Button; hint `reportDetailOpensHint` (Android only, `reportDetailHint`); needs a category `calendarCheckOpensEditorHint`.
- A rule row: "{sentence}: {value} of {target}, {state}". Period row: "{period}: {value} of {target}, {state}" (`reportDetailPeriodSpoken`), button + hint. Strip row: "2026, weeks: 31 kept, 8 missed, 1 not counted, 4 to come" — one node, not a button. Sample row: "{title}, {day}, added 1" / "missed" / "planned", button, hint `calendarCheckOpensEventHint` "Opens the event".
- The scale menu's rows are `menuItemRadio` nodes with their ids (`FormMenuChoiceItem`).

## 8. Text scale and German

| Surface | 1.3 | 2.0 | German |
| --- | --- | --- | --- |
| Band | 97 dp in German, 64 dp in English as built (§2.2); the title one line | 146 dp; the week span on two lines, the count line shrinks to fit (nav rule) | "30. Nov. – 6. Dez." two lines at 2.0 |
| Check rows | a running timeframe's caption reserves two lines (100.8 dp) | 144 en / 176–180 de; names wrap to their two lines then ellipsize (user text) | de forms 2 / 3 need two lines already at 1.0 (96 dp) |
| Strip | does not scale; the axis scales down to its pitch | the same | narrow letters on 53 weeks |
| Rule rows | the avatar until `compactLeadingTextScale` (1.6), then the glyph | a long rule sentence ellipsizes at two lines (`detail_de_light_2.0`: "Cardio · mindestens 5…") — spoken whole | |
| Read rows | 67.4 | 130 (values on two lines) | "4 Wochen · bester Lauf 11" two lines at 2.0 |
| Sheet | action 48, samples 67.4 | action 92 (two lines), samples 130 | "Diese Woche nicht zählen" two lines at 2.0 |

Every height above is a function of locale, scale, width and the check's definition, never of a value.

## 9. Lettered defaults (each reversible)

| # | Default taken | Not taken |
| --- | --- | --- |
| A | The summary is the band's count line ("3 kept · 1 missed · 5 open"), the Report's band idiom; no summary row. Counted per check (§2.2). | A read row under the band (record §4.8 item 3) — 48–94 dp more above every list, and a band unlike the Report's. |
| B | The scale is the nav title's menu (▾), the Report's Period menu shape; the band is 52 / 97 / 146 dp. The title itself names the scale (a span, a month, a year). | The overview's Week · Month · Year chip row above the nav — rendered 108 / 116 / 198 dp, a German 2.0 fold with one and a half rows. |
| C | Fixed slot counts per scale (7, 31, 5, 12; 53 on the page), blanks past a short month. | Slots fitted to the timeframe — marks change width as the month changes. |
| D | Height codes the mark (full = kept, low stub = missed, mid dash = left out, hollow = running / ahead) so it survives 3.7 dp tiles and colour blindness. | Colour-only tiles (kept vs missed by hue) — fails without colour; a glyph per tile — illegible below 12 dp. |
| E | A missed row's meter is `onSurfaceVariant`; every other state `primary`. | `primary` always, the glyph carrying the state (the Goals card's rule) — a full purple bar read as success on a missed "at most". |
| F | A newer-version row opens its page, where Delete is the one live action. | Opening nothing (record §4.8) — the row could then never be deleted. |
| G | The check's state word is the Now label's `trailing`, in capitals. | A row of its own under the rules — 48–62 dp repeating the rule rows' glyphs. |
| H | Streak and best streak share one read row ("4 weeks · best 11"). | Four read rows — 62 dp more for one figure. |
| I | The sheet's one action is its first group. | Last, after up to 31 samples; or the header's text button — a label that changes width beside the title. |
| J | A number rule's occurrence with no number is listed ("no number found"). | Listing only what added a value — the user cannot see why a run did not count. |
| K | Page section labels are level-2 headings. | Plain labels, as the Report's detail pages have — TalkBack's heading navigation skips the groups. |
| L | No colour per check: meters and marks in `primary`, avatars only on rule and sample rows. | The first category's colour on the check row — a several-category check has none. |
| M | Paused is dimmed by parts (label, fill), the caption at full ink. | `Opacity(0.72)` over the row — its caption measured 4.16 : 1 in light. |
| N | The record's decision R stands, but a two-line name makes its row taller than its group's others (the primitive's rule, as category names on the Goals card). | One-line names — the primitive has no line parameter; adding one is a primitive change. |

## 10. What the design-reviewer re-renders after the build

The Checks page at 360 × 780 and 412 × 915, light and dark, 1.0 / 1.3 / 2.0, en and de (2.0 German as the worst cell), on each scale: Week (every group, a paused, a needs-a-category and a newer-version row, a two-line name, a two-rule check), Month (31 day slots, 5 week slots — step from a 4-week to a 5-week month and compare the marks' rects: unchanged), Year (shares and 12 marks); a past timeframe; a timeframe before a check began; the empty page; + at 50 disabled. Measure: band 52 / 97 / 146 (±1, en may read 93 at 1.3), row heights of §2.4 per cell, every target ≥ 48 × 48, the strip's tile widths, contrast of §5 from the tokens. A check's page: weekly (53 slots, the running ring with its tick), daily (shares and month-labelled rows), yearly (no nav), a newer-version check; step a year and confirm the strip row and the nav do not move. The sheet: open, kept, missed and left-out periods, a rule with no sample, toggle the action and confirm no row moves; the clearance test; dark; German 2.0. Semantics: ids present, one node per row, the headings, the spoken summaries. On a device (`qa screenshot`): Android's non-linear 2.0, the IME absent on every surface, scroll restoration on back from a period sheet.
