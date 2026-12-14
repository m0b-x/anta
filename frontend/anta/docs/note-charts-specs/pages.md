# Note charts — the pages (S6)

Charts (the list), a chart's page and the drawer row, for `docs/note-charts-roadmap.md` §4.8. The plot and the readout are `plot.md`; the lettered decisions L1–L18 and the ink slots are there. Numbers are `ChartMetrics` unless another metrics class is named; tolerance ±1 dp where no test pins a value. Renders named below are the prototype's (2026-12-13).

## 1. Decisions taken by default

| | Decision | Why | Not taken |
| --- | --- | --- | --- |
| **L19** | **Charts takes the Vocabularies page's row** (handle, glyph, name over a caption, ⋮ with Edit · Rename · Move up · Move down · Delete) with **the Checks page's add** (a `+` in the bar) and its empty state. | §4.8 says "as the Checks page does them", and the Checks list has no reorder; Vocabularies is the app's reorderable list of the owner's own things. | A floating add button, as Vocabularies and Counters have: it covers the last row. |
| **L20** | **A chart's page is one card and a list**: range chips on the ground, the chart card (readout, plot, facts), then Values. A problem is a row under the card. | Nothing above the plot appears after loading, so nothing shifts when data lands. | The notice above the card; chips inside the card. |
| **L21** | **Values lists the days of the chosen range**, grouped by month under a section label with the month's count. | It is the plot's twin (§4.7); the month labels give a year of rows a rhythm, as the overview's list has. | Every day of the chart whatever the chip; one flat list. |
| **L22** | With several series a Values row names each series beside its value in words, and its tap opens the note of the first series (in the chart's order) that has a value that day. | A row keeps one height and needs no colour to be read. | A column per series (four do not fit 360 with a date). |
| **L23** | The glyph of Chart and Charts is **`Icons.show_chart_rounded`**. | The Report owns `bar_chart_rounded` in the same drawer. | `insights`, `timeline` (used for the average's switch). |

## 2. Charts — `lib/pages/charts_page.dart`

Idiom: the browser's content rows on `pageGround`, built as `lib/pages/vocabularies_page.dart` builds its list (`:259–505`): `SettingsAppBar`, a `SliverReorderableList` of `ContentRowShell` rows, `reorderDragProxy` for the lifted row. Render: `charts_light.png`, `charts_dark.png`, `charts_empty_light.png`.

```
Charts                                          +      SettingsAppBar · AppBarMetrics.toolbarHeight 48
┌──────────────────────────────────────────────────┐   FormMetrics.bodyTop 8 above
│ ≡  ⌁  Weight                                  ⋮ │   RowMetrics.twoLineMinHeight 62
│       Weight · 2 notes                           │
│ ─────────────────────────────────────────────── │   divider indent RowMetrics.reorderGlyphTextInset 88
│ ≡  ⌁  Measurements                            ⋮ │
│       Chest, Waist, Hips, Thigh · 1 note         │
└──────────────────────────────────────────────────┘
```

| Element | Primitive · token | Value · constant |
| --- | --- | --- |
| Bar | `SettingsAppBar(title: charts, identifier: chartsTitle)` | add: `IconButton(Icons.add_rounded)`, `AppBarMetrics.glyphSize` 22, tooltip `chartNew`; at `maxCharts` it stays in place, disabled, tooltip `chartNewFull(50)` — the Checks bar's rule (`calendar_checks_page.dart:626–638`) |
| Row shell | `ContentRowShell(position:, dividerIndent: RowMetrics.reorderGlyphTextInset)` | group inset 16, radius 14 from the shell |
| Handle | `ReorderHandle(index:, label: chartReorder(name))` behind the no-op tap guard | lead `RowMetrics.reorderHandleLead` 4; a long press anywhere on the row lifts it (`ReorderableDelayedDragStartListener`) |
| Glyph | `Icons.show_chart_rounded`, `RowMetrics.glyphSize` 22, `onSurfaceVariant` | `RowMetrics.gap` 14 to the text |
| Name | `RowMetrics.titleFontSize` 15 / `FormMetrics.labelLineHeight` 20, `onSurface` | wraps |
| Caption | `RowMetrics.secondLineFontSize` 13 / `FormMetrics.captionLineHeight` 18, `onSurfaceVariant` | `chartRowCaption`: the values' names joined by ", ", then " · " and `chartNotes(count)`; it wraps, never cut; the dot and the count are joined to the last name by no-break spaces (the Dart escape ` `, never a typed character), so "1 note" never stands alone on a line; `RowMetrics.lineGap` 2 under the name |
| ⋮ | `FormTrailingButton(Icons.more_vert_rounded, tooltip: chartActions)` | opens `showFormMenu` at `FormMetrics.menuWidth`: Edit (`edit_rounded`) · Rename (`drive_file_rename_outline_rounded`) · Move up · Move down · Delete (`delete_outline_rounded`, `error`); every item always listed, disabled in place where it does nothing |
| Tap | the row's ink | opens the chart's page |

- **Rename** is `AppDialogs.textInput` (`selectAll`, `allowEmpty: false`, `kSavedListNameMaxLength`). **Delete** asks `AppDialogs.confirm` (`chartDeleteTitle`, `chartDeleteBody(name)`, icon `delete_rounded`) as the Vocabularies page does. **Edit** opens the setup sheet.
- **Unreadable** (§4.2: "made by a newer version"): the stored name, or `chart` when it cannot be read; caption `chartNewerVersion`; the glyph at `FormMetrics.disabledOpacity`; no tap, no ink, no drag of its own; in the menu only Delete is live — §4.2: it "can only be deleted" — and the other four stay listed, disabled in place.
- **Empty**: the Checks page's empty state (`calendar_checks_page.dart:786–812`): `FormCaption(chartsEmpty, padding: FormMetrics.groupCaptionPadding)`, `RowMetrics.groupGap` 18, a `FormRowGroup` with `FormActionRow(Icons.add_rounded, chartNew)`.
- **Loading**: the bar and an empty body; the list reads no note (N), so it lands in a frame.
- Semantics: one node per row — name, caption and the handle's name, `button`, with Move up / Move down as custom actions; the ⋮ is its sibling (the Vocabularies row, `:455–486`). The bar's title is the page's level-1 heading through `SettingsAppBar`.
- Text scale: rows grow with their text. Measured at 1.0: 62 dp with a one-line caption, 76 with two (four English names); in German at 2.0 four names take four caption lines and nothing is cut (`charts_de_2.0.png`). At `RowMetrics.compactLeadingTextScale` nothing changes (the glyph is already the compact leading).

## 3. A chart — `lib/pages/chart_page.dart`

Idiom: a detail page on `pageGround`, shaped as `calendar_check_detail_page.dart` is (`SettingsAppBar`, edit and ⋮ always in place, a body that pads itself by `max(viewInsets.bottom, viewPadding.bottom)`), with one `rowGroup` card and grouped form rows. Render: `page_light_en_1.0.png`, `page_dark_en_1.0.png`, `page_light_de_1.3.png`, `page_light_de_2.0.png`, `page_cursor_light.png`, `page_light_en_412.png`.

```
Weight                                   ✎   ⋮         bar 48
[1M] [3M] [6M] [1Y] [All]                              chips, 48 dp targets
┌──────────────────────────────────────────────────┐   FormMetrics.bodyTop 8 above
│ 92.5                                       −2.5 │   readout  (plot.md §5)
│ Latest · Dec 13, 2026               to goal 90  │
│                                                  │   readoutPlotGap 8
│  ─────────────────────────────────────────  96  │   SeriesPlot (plot.md §2)
│  ─────────────────────────────────────────  94  │
│  ─────────────────────────────────────────  92  │
│  ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─ ─  ⚑ 90  │
│ 2026   Mar   May   Jul   Sep   Nov              │
│ ─────────────────────────────────────────────── │   hairline, rowDivider, indent 16
│ Change     Low        High       Average        │   facts
│ −3.5       92.5       96.7       94.5           │
└──────────────────────────────────────────────────┘
[ ⓘ 1 note not found                          › ]      notice group, only with a problem
DECEMBER 2026                            12 VALUES     FormSectionLabel
┌──────────────────────────────────────────────────┐
│ Sun 13                                  92.5  › │   FormPickerRow, 48
│ Sat 12                                  92.9  › │
```

Measured at 360 × 780, one series: the card runs from y 104 to 485 (381 dp) at 1.0, is 477.8 dp at 1.3 (de) and 595.4 dp at 2.0 (de); five Values rows show under it at 1.0.

| Element | Primitive · token | Value · constant |
| --- | --- | --- |
| Bar | `SettingsAppBar(title: name, identifier: chartTitle)` | edit: `IconButton(Icons.edit_outlined)`, tooltip `chartEdit`; ⋮: `PopupMenuButton` with one `FormMenuItemRow` Delete (`delete_outline_rounded`, `error`) at `AppTheme.menuItemHeight` — both always in place, as `calendar_check_detail_page.dart:389–415` |
| Range chips | five `FormChip`s in a `Wrap(spacing: FormMetrics.chipSpacing)` at `RowMetrics.groupInset` | labels `chartRange1M … chartRangeAll`; `selected` is the range; each a 48 dp target (`FormMetrics.chipTapTarget`); the row is 48 dp and wraps to two rows only at 2.0 (measured 96) |
| Chart card | `Material(color: rowGroup, borderRadius: RowMetrics.groupRadius, clipBehavior: Clip.antiAlias)` | padding `cardPaddingHorizontal` 16 · `cardPaddingTop` 12 · `cardPaddingBottom` 12 around readout, `readoutPlotGap` 8, plot |
| Hairline | `rowDivider`, 1 dp | indent `cardPaddingHorizontal`, to the card's trailing edge |
| Facts (one series) | label: caption style (13 / 18, `onSurfaceVariant`, one line, ellipsis) over value: `factValueSize` 17 / `factValueLineHeight` 22, weight 500, `onSurface`, tabular figures | padding `cardPaddingHorizontal` × `factsPaddingVertical` 10; four equal cells with `factGap` 8, or two per row with `factGap` 8 between the rows when any label or value is wider than a quarter cell (measured: de folds at 1.3, en at 2.0) |
| Facts (several series) | **one aligned table since `6205c0ff` (record BF)**: a header of Change · Low · High · Average in caption style, a row per series (mark, name, four right-aligned numbers, `ChartMetrics.factColumnGap` 12 between columns), "To goal {g}" on a caption line under its series; shown when the widest name fits its column or the column keeps `factNameMinWidth` 72. Where it does not (German at 200 %), the fallback is the look as first specified — per series, under its own hairline: mark (`legendMarkSize` 10) + `legendMarkGap` + 2, name in the label style (15 / 20, `onSurface`, one line), then `RowMetrics.lineGap` 2 and one caption-style line that wraps | the line: `Change {c} · Low {l} · High {h} · Average {a}` and ` · To goal {g}` with a goal; each fact's word and number are joined by a no-break space (` `), so the line breaks only at a dot; padding as the facts' |
| Notice | `FormRowGroup` of `FormPickerRow(glyph: Icons.error_outline_rounded, glyphColor: colorScheme.error, label: …)` | under the card, never above it (L20: nothing above the plot appears after loading; `states_c_light.png`); one row per kind present — `chartNotesNotFound(count)`, `chartNoteNotAvailable(title)` or `chartNotesNotAvailable(count)`, `chartPatternSlow(name)`; a tap opens the setup; `RowMetrics.groupGap` 18 above |
| Values header | `FormSectionLabel(text: month as yMMMM, trailing: chartValuesCount(n))` | a level-2 heading; `RowMetrics.groupGap` 18 above the first |
| Values row (one series) | `FormRowShell` + `FormPickerRow(label: day as "EEE d", value: number, dividerIndent: FormMetrics.dividerIndentPlain)` | `FormMetrics.rowMinHeight` 48; the tap opens the note (record BB: not at the line — the editor opens at a heading only) |
| Values row (several) | the same row with `captionSpan:` — `{name} {value}` for each series **measured that day** (record BF; a series without a value is left out), the name in caption ink and the value in `onSurface` 500, joined by " · ", wrapping | `FormMetrics.twoLineRowMinHeight` 62 or taller by the caption's lines |

- **The facts' words**: Change is signed; Low, High and Average are plain; "—" stands for a fact that needs two values. No fact is coloured (L10).
- **The plot's messages** (the page hands them to `SeriesPlot`, `plot.md` §4): no value yet — `chartNoValuesTitle`, `chartNoValuesLine`, button `chartEdit`; only values after today — `chartNoValuesTitle`, `chartOnlyFutureLine`, button `chartEdit`; no notes — `chartNoNotesTitle`, `chartNoNotesLine`, button `chartAddNote` (opens the setup); every note missing — `chartNoNotesTitle` is replaced by the notice rows' words, button `chartEdit`; nothing in the range — `chartNoneInRange` alone. The readout is empty and the facts read "—" in the first four.
- **Loading**: the bar with the name, the chips (live: a pick only moves the selection), the card with an empty readout, the spinner in the plot and "—" facts; no notice, no Values. When data lands the card's rect does not change; the notice and Values appear under it.
- **Values is lazy**: one `SliverList.builder` over a flat index of headers and rows, from month offsets computed once per data and range; `FormRowShell(first:, last:, trailingGap: last)` gives each month its card.
- **Range change**: the selection, the readout, the plot, the facts and Values swap in one frame; the cursor clears; the scroll offset is kept.
- **Bottom**: `FormMetrics.bodyBottom` 24 + the larger of the keyboard and the system inset, on the scroll view's padding.
- **Text scale**: the readout's number clamps at 1.3 (L15); chips, captions, facts, Values follow fully. German at 2.0 fits 360 with no overflow (`page_light_de_2.0.png`): chips on two rows, the goal's caption under the latest caption, facts 2 × 2, two date labels.
- Semantics: bar title level 1; each chip a button with `selected` and the spoken range (`chartRangeSpoken*`); the plot one node (`plot.md` §8); the facts excluded (the plot's sentence says them); each month label level 2; a Values row is one node "{full date}, {value}" with the hint `chartOpensNote` (Android: in `hint`).

## 4. The drawer

`Charts` under `Counters` in the Notes group of `lib/widgets/app_drawer.dart` (Counters is the `pin_rounded` row at `:203`): the same row widget and metrics as its siblings, glyph `Icons.show_chart_rounded`, label `charts`, `NavDestinationKind.charts`. No count, no badge. Existing rows and their order do not change.

## 5. `SemanticsIds` (kebab-case, added with the row)

Charts: `charts-title` · `charts-add` · `charts-list` · `charts-empty` · `charts-empty-add` · `chart-row-<id>` · `chart-row-menu-<id>` · `chart-menu-edit` · `chart-menu-rename` · `chart-menu-up` · `chart-menu-down` · `chart-menu-delete`.
A chart: `chart-title` · `chart-edit` · `chart-more` · `chart-delete` · `chart-body` · `chart-range-1m` · `-3m` · `-6m` · `-1y` · `-all` · `chart-plot` · `chart-readout-latest` · `chart-plot-action` · `chart-notice-not-found` · `chart-notice-not-available` · `chart-notice-pattern` · `chart-values` · `chart-value-<day>`.
Drawer: `drawer-charts`, in the form its siblings use.

## 6. Strings beyond §4.9

| Key (proposed) | en | de | ro |
| --- | --- | --- | --- |
| `chartRange1M` · `3M` · `6M` · `1Y` · `All` | 1M · 3M · 6M · 1Y · All | 1M · 3M · 6M · 1J · Alle | 1L · 3L · 6L · 1A · Tot |
| `chartRangeSpoken…` | 1 month · 3 months · 6 months · 1 year · All time | 1 Monat · 3 Monate · 6 Monate · 1 Jahr · Gesamter Zeitraum | 1 lună · 3 luni · 6 luni · 1 an · Tot timpul |
| `chartNew` | New chart | Neues Diagramm | Grafic nou |
| `chartNewFull(count)` | {count} charts at most | Höchstens {count} Diagramme | Cel mult {count} grafice |
| `chartEdit` | Edit chart | Diagramm bearbeiten | Editează graficul |
| `chartActions` | Chart actions | Diagrammaktionen | Acțiuni pentru grafic |
| `chartReorder(name)` | Reorder {name} | {name} verschieben | Reordonează {name} |
| `chartNotes(count)` | {count} note / notes | {count} Notiz / Notizen | {count} notiță / notițe / de notițe |
| `chartValuesCount(count)` | {count} value / values | {count} Wert / Werte | {count} valoare / valori / de valori |
| `chartNewerVersion` | Made by a newer version | Aus einer neueren Version | Dintr-o versiune mai nouă |
| `chartsEmpty` | A chart draws the numbers you keep in your notes — a weight on a line a day, say — over time. | Ein Diagramm zeichnet die Zahlen aus deinen Notizen über die Zeit — etwa ein Gewicht pro Zeile und Tag. | Un grafic desenează în timp numerele din notițele tale — de pildă o greutate pe rând, în fiecare zi. |
| `chartDeleteTitle` | Delete chart? | Diagramm löschen? | Ștergi graficul? |
| `chartDeleteBody(name)` | "{name}" is removed. Your notes stay as they are. | „{name}“ wird entfernt. Deine Notizen bleiben unverändert. | „{name}” este eliminat. Notițele tale rămân neschimbate. |
| `chartNoValuesTitle` | No values yet | Noch keine Werte | Încă nicio valoare |
| `chartNoValuesLine` | Lines with a date and a value in this chart's notes show here. | Zeilen mit Datum und Wert aus den Notizen dieses Diagramms erscheinen hier. | Rândurile cu o dată și o valoare din notițele acestui grafic apar aici. |
| `chartOnlyFutureLine` | Every value found is dated after today. | Alle gefundenen Werte liegen nach heute. | Toate valorile găsite au o dată de după azi. |
| `chartNoNotesTitle` | No notes yet | Noch keine Notizen | Încă nicio notiță |
| `chartNoNotesLine` | Add the notes this chart reads from. | Füge die Notizen hinzu, aus denen dieses Diagramm liest. | Adaugă notițele din care citește acest grafic. |
| `chartAddNote` | Add note | Notiz hinzufügen | Adaugă notiță |
| `chartNotesNotFound(count)` | {count} note / notes not found | {count} Notiz / Notizen nicht gefunden | {count} notiță negăsită / notițe negăsite / de notițe negăsite |
| `chartNoteNotAvailable(title)` | "{title}" is not available yet | „{title}“ ist noch nicht verfügbar | „{title}” nu este încă disponibilă |
| `chartNotesNotAvailable(count)` | {count} notes are not available yet | {count} Notizen sind noch nicht verfügbar | {count} notițe / de notițe nu sunt încă disponibile |
| `chartPatternSlow(name)` | The pattern of "{name}" takes too long | Das Muster von „{name}“ braucht zu lange | Tiparul pentru „{name}” durează prea mult |
| `chartOpensNote` | Opens the note | Öffnet die Notiz | Deschide notița |

Plural keys carry `one` / `other`, and `few` in Romanian; `rename`, `edit`, `delete`, `vocabularyMoveUp` / `vocabularyMoveDown` are reused as they stand.

## 7. Tests S6 ships with

- **Charts** (`test/widgets/charts_page_test.dart`, a fake `ChartsBloc`): rows in stored order; a tap opens the chart; each menu item's event; Move up off on the first row and Move down off on the last, both listed; rename through the dialog; delete only after the confirm; the unreadable row has no tap and no drag, and only Delete is live in its menu; the empty state's action; `+` disabled in place at `maxCharts`; a drag reorders; de at 2.0 on 360 × 780 with no overflow; every target 48 dp.
- **A chart** (`test/widgets/chart_page_test.dart`, a fake `ChartBloc`): loading → data leaves the card's rect unchanged; each chip sends its range and clears the cursor; the card's rect is equal at rest and while a day is read; the facts fold to 2 × 2 in de at 1.3 and stay four across in en at 1.0; one value shows "—" facts; each message state with its button's event; a notice row per problem kind opens the setup; Values is newest first, grouped by month with counts, and builds only what is on screen (a year of days pumps under 30 rows); a row's tap carries its note and line; several series: the readout's cells, the facts blocks, the Values caption; delete from the overflow after the confirm; de at 2.0 on 360 × 780 with no overflow.
- **Goldens** (`test/goldens/chart_page_golden_test.dart`, the matrix's three cells): the page with a year of weights and a goal.
- **Drawer**: the row sits under Counters and its siblings' order is unchanged (extend the drawer's suite).
