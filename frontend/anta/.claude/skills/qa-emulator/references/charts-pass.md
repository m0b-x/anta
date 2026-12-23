# The charts pass

Reference, not rules — the two saved suites of the note charts (issue #2, `docs/note-charts-roadmap.md`), as first run green on 2026-12-14 on `emulator-5556`.

```
$q pass charts -d emulator-5556         # 13 flows, a fresh charts.json seed before each: ≈ 170 s
$q pass charts_large -d emulator-5556   # 2 flows over a 306,000-character note: ≈ 31 s (07 ≈ 15 s, 08 ≈ 9 s)
```

## The fixtures

- `tool/qa/fixtures/charts.json` — four notes in a folder "Body log" and two charts, seeded through `BackupService.importFromJson`, so the pass also proves that a backup's `charts` restore onto an empty database with their notes. **Weight** (`qa-chart-weight`, one value by the label `kg`, goal 90, opens on 1Y): a note of 335 lines `- [x] dd.mm.yyyy :NN.Nkg`, the newest today at 92.5, the third day back missing on purpose, a gap of weeks in the summer. **Measurements** (`qa-chart-measurements`): chest and waist. The third note, "No numbers", is prose with no value, for the "nothing found" door; the fourth, "Targets", holds two values dated after today and no chart reads it.
- `tool/qa/fixtures/charts_large.json` — one note of some 306,000 characters with 400 dated lines (`- dd.mm.yyyy load NN.Nkg`, one a day, the newest today) and two charts on it: "Long log" (`qa-chart-long-log`, the label `kg`) and "Long log pattern" (`qa-chart-long-log-pattern`, the pattern `load (\d+[.,]\d)kg`, the same 400 values, the newest 76.7; issue #16, S16d).
- Dates are placeholders resolved at seed time against the host's clock (`tool/qa/src/placeholders.dart`): `{{dmy±N}}` (`14.12.2026`, what the notes hold), `{{epochday±N}}` (the day number in a Values row's id), `{{shortdate±N}}` (`Dec 14, 2026`, a preview row), `{{monthyear±N}}` (`DECEMBER 2026`, a Values header). Never run either suite across local midnight.

## The flows (`tool/qa/flows/charts/`)

`00_list` the drawer's Charts row and the list · `01_chart` Weight's page: chips, a read day, Values, a row opens the note · `02_create` a chart made from the list, its value's preview · `03_owner_line` the owner's line reads as one point a line (the preview's five newest rows, the missed day absent, "335 values") · `04_edit_delete` the row menu: rename, move, delete, the empty list · `05_doors` the Chart action in the editor's menu and in the row sheet · `06_page_edit` the page's Edit and its goal. `charts_large/07_large` brackets the open, the five chips and two cursor drags with `perf start` / `perf stop`; `charts_large/08_large_pattern` brackets the pattern chart's open and the All time and 1Y chips, then reads 76.7 in the newest Values row.

`08_dates` (issue #4) a chart's setup → the Dates sheet: a premade row's count, `dd.MM.yyyy` chosen and Done, then Custom with `ddMMyyyy` (its problem, Done held) and `dd-MM-yyyy`. Ids: `chart-setup-dates`, `chart-setup-hint`, `chart-dates-any`, `chart-dates-premade-<0…6>`, `chart-dates-custom`, `chart-dates-custom-field`, `chart-dates-custom-example`, `chart-dates-done`, `chart-dates-close`, `chart-value-skip`. Both suites green on `6286f044` on 2026-12-14: 8 of 8 and 1 of 1, `qa errors` clean; `07_large`'s `perf` line 2 ms at p50, 6 ms at p95. On `2defa6ee` on 2026-12-23 (issue #16, a debug build): 12 of 12 and 2 of 2; `07_large` 175 frames over 5,890 ms, build p50 4.0 / p90 6.6 / max 201 ms; `08_large_pattern` — the pattern's first measurement — 30 frames over 1,663 ms, build p50 3.9 / p90 47.6 / max 149 ms.

`09_timeframe` (issue #6) Weight on 1M, ◄ then ►, the window line's label → the Timeframe sheet → Last month and Done; then the setup's Opens on → Custom… → This year, Save, and the page opens on that year. Windows are matched by the shape of the label's spoken words ("Timeframe, from …", "Timeframe, November 2026", "Opens on, 2026"), never by a date. Ids: `chart-window-previous`, `chart-window-next`, `chart-range-custom`, `chart-timeframe-<this-week…last-year>`, `chart-timeframe-done`, `chart-timeframe-close`, `chart-timeframe-from`, `chart-timeframe-to`, `chart-setup-range`, `chart-setup-range-custom`. Written 2026-12-14 and not yet run on a device.

`10_after_today` (issue #12) the note Targets (three weigh-ins up to today, two dated after it, read by no seeded chart) charted through its row's Chart: the preview's "3 values" and "2 after today"; on 3M Values holds today's row and no later one; All lists both later days (`chart-value-{{epochday+5}}`, `{{epochday+12}}`); from 1M, ► reaches them. Written 2026-12-21 and not yet run on a device.

`11_after_today_option` (issue #12, record §13.6) the same chart of Targets, then its setup's last row After today (`chart-setup-later`, items `chart-setup-later-apart|alike|hidden`), each read on All: Not drawn — "Latest 93 on {{shortdate}}.", no "after today", no later Values row; Like the rest — "Latest 92 on {{shortdate+12}}.", no "after today", all three rows; 3M still "Latest 93" (CR); Dashed again — "2 after today.". Written 2026-12-22 and not yet run on a device.

`12_bars_and_buckets` (issue #14, record §14) Weight's setup: Type → Bars and Group by → Month (`chart-setup-kind`, items `chart-setup-kind-line|bar`; `chart-setup-bucket`, items `chart-setup-bucket-day|week|month`), saved — "Weight, 1 year. Latest 92.5, {{monthyear}}."; then back to Line and Day — "Latest 92.5 on {{shortdate}}." again. The average's disabled switch is in the shot only. Written 2026-12-22 and not yet run on a device.

`13_reference_lines` (issue #18, record §17) Weight's setup → Add line (`chart-setup-add-line`, scrolled to) → the line's sheet: "Start" and 95 (`chart-line-name`, `chart-line-number`, `chart-line-done`), the row `chart-setup-line-0` reads both, Save — the plot's sentence ends "Start: line at 95."; then one shot in `de` at 2.0, the locale and the scale put back. The key under the plot has no id and the plot's texts are out of semantics, so the line is read from the sentence. Both suites green on `5e0b7d8e` on 2026-12-23 (a debug build): 13 of 13 in 171 s and 2 of 2; `07_large` 181 frames over 5,650 ms, build p50 5.8 / p90 9.4 / max 358 ms; `08_large_pattern` 40 frames over 1,784 ms, build p50 8.2 / p90 39.8 / max 205 ms.

## Ids

`drawer-charts`, `charts-title`, `charts-list`, `chart-row-<chartId>`, `chart-row-menu-<chartId>` and the menu's `chart-menu-edit|rename|up|down|delete`; on a chart's page `chart-body`, `chart-range-1m|3m|6m|1y|all`, `chart-plot`, `chart-readout-latest` (the read day's close button — present only while a day is read), `chart-values`, `chart-value-<epochDay>`, `chart-edit`, `chart-more`; the sheets `chart-setup-*` and `chart-value-*`; the doors `note-menu-chart`, `note-row-chart`. The catalogue is the chart block of `lib/constants/semantics_ids.dart`.

## Facts and traps

- **A chip's selection is not readable by a step** (`expect` checks presence only): the plot's spoken sentence names the range ("Weight, 1 year. Latest …"), so a flow checks a chip through it.
- **A Values row opens its note at the top, not at the value's line** (record BB). A flow that expects the tapped day's line fails on any note longer than a screen: expect the note's first lines.
- **The saved flows shoot light, English, 1.0 only, and never the several-series chart's page**: the dark, `de` / `ro` and 2.0 shots of a look are hand-driven (`qa set theme=dark locale=de text-scale=2.0`, then `shot`), on the `charts.json` seed.
- **A date as an `--absent` target carries a comma** (`Dec 11, 2026`). `expect --absent` kept splitting at commas until 2026-12-14 and then matched " 2026" on every dated row; it no longer splits.
- **The cursor drags of `07_large` are fleet screen points** (1280 × 2856, density 2.625): y 1000 px is inside the plot's band; on another screen move both points onto the plot's row.
- **A value's sheet sits on the setup sheet**: `key back` there returns to the setup ("Edit chart", ✕, Save), not to the page — close each by its own ✕ (`chart-value-close`, then `chart-setup-close`); an untouched sheet never asks.
- **What the `perf` line of `07_large` can and cannot say.** On the QA build on this emulator an ordinary page push already has build frames of 40–50 ms and raster over 16.7 ms on a third of its frames (the Charts list's push, measured 2026-12-14: 10–12 frames, 5–6 over). Measured the same day: the 306 K note's chart opens with the same frames as the 335-line one (first open build max 106 ms against 98, second open 58 against 58); a cursor drag across a year builds in 5.3 ms at p50 and 13.2 ms at worst, raster 1.9 ms at p50 with 9 of 112 frames over; a chip has one build frame near 40 ms. So the line shows that size adds nothing and that a drag stays inside a frame's build budget; it cannot show "no dropped frame", which this emulator does not give any page.
- A system dialog of the guest ("Bluetooth keeps stopping") once sat over a pass's screenshots; the flows passed under it. Take one `shot` before a pass whose pictures matter and send `key back` if it is there.
