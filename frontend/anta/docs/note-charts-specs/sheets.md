# Note charts — setup, a value's sheet and the doors (S7)

**Amended by `lines.md` §9 (issue #20, 2026-12-24):** the setup's 7-day average switch is the trend's row of a Lines group between Values and Reference lines, and a new chart starts with every computed line off.

For `docs/note-charts-roadmap.md` §4.8. Both sheets speak grouped form rows on the sheet chrome (`ui-language`); every row is an existing primitive of `form_rows.dart`, and no new primitive is proposed. Numbers are `FormMetrics` unless `ChartMetrics` is named; tolerance ±1 dp where no test pins a value. Decisions L1–L18 are in `plot.md`, L19–L23 in `pages.md`. Renders named below are the prototype's (2026-12-13).

## 1. Decisions taken by default

| | Decision | Why | Not taken |
| --- | --- | --- | --- |
| **L24** | In a value's sheet **Found in your notes stands right under the key**, before the fold, the goal and the colour; when the key takes focus the sheet scrolls so the key and the preview stand together above the keyboard. | It is where a way of writing is tried; at the bottom the keyboard would cover it while typing. | The preview last. |
| **L25** | The preview is **five read rows and a two-line count slot in a box of one height**. The spinner shows only for the first read; a later recompute keeps the last result until the new one lands. | 250 ms after each keystroke a spinner would flash on every pause. | A spinner on every recompute; a box that sizes to its content. |
| **L26** | **Chart** enters both doors **after Share (and Copy, where a shared note has it) and before Delete**. | It sits with what one does with a note, clear of the destructive entry; nothing existing moves. | Last, after Settings. |
| **L27** | The chooser is **the browser's row action sheet** (`showRowActionSheet`): a row per chart, then New chart. | One idiom for both doors; the editor's menu closes first. | A second-level popup menu. |
| **L28** | A value's **colour is one of the four slots** (`plot.md` §6), each used once per chart; a slot another value holds is dimmed in place. A new value takes the first free slot. | Two series in one ink cannot be told apart. | A free colour picker. |

## 2. Setup — `lib/widgets/chart_setup_sheet.dart`

Shape: **form sheet** on `FormSheetFrame` (typed text, fixed `sheetHeightFactor` 0.92, drag to dismiss); ✕, back and the barrier reach one `_leave()` that asks `AppDialogs.confirmDiscard` only when dirty. Pattern: `event_editor_redesign_test.dart`'s sheet. Render: `setup_sheet_light.png`.

```
✕  New chart                                 [ Save ]   FormSheetHeader · headerHeight 48
┌──────────────────────────────────────────────────┐
│ (⌁)  Weight                                      │   FormTitleRow · titleRowMinHeight 56
└──────────────────────────────────────────────────┘
NOTES
┌──────────────────────────────────────────────────┐
│ ▤  Weight log 2026                             ✕ │   FormPickerRow + trailing button
│ ▤  Note not found                              ✕ │
│ +  Add note                                      │   FormActionRow
└──────────────────────────────────────────────────┘
VALUES
┌──────────────────────────────────────────────────┐
│ ⌁  Weight                                kg    ✕ │   glyph in the value's ink
│ +  Add value                                     │
└──────────────────────────────────────────────────┘
┌──────────────────────────────────────────────────┐
│ ≈  7-day average                            (●)  │   FormSwitchRow
│ ▦  Dates like 03/04                   Day first  │   FormMenuRow
│ ◷  Opens on                                  1Y  │   FormMenuRow
└──────────────────────────────────────────────────┘
```

| Element | Primitive | Values |
| --- | --- | --- |
| Header | `FormSheetFrame` / `FormSheetHeader` | leading `Icons.close_rounded` (`cancel`); title `chartNew` or `chartEdit`; trailing a stock `FilledButton` `save`, disabled while the name is blank or the chart has no value, its semantics hint saying which (`chartSaveNeedsName`, `chartSaveNeedsValue`) |
| Name | `FormTitleRow` | leading: a `rowLeadingSize` 40 circle in `secondaryContainer` with `Icons.show_chart_rounded` (`glyphSize` 22, `onSecondaryContainer`), excluded from semantics; hint `chartNameHint`; `maxLength` `kSavedListNameMaxLength`; autofocus on a new chart opened from the list; opened from a note it holds the note's title cut to the limit by whole characters, selected |
| Section labels | `FormSectionLabel` | `notes`, `values` |
| A note | `FormPickerRow(glyph: Icons.description_outlined, label: title, showChevron: false, trailingButton: FormTrailingButton(Icons.close_rounded, tooltip: remove))` | a read row, `onTap: null` (§4.8 names add and remove only); a missing note: label `chartNoteNotFound` in `onSurfaceVariant`; one whose text has not arrived: its title with `caption: chartNotAvailableYet`; one the resolver has not named yet, or failed to: label `chartNotAvailableYet` in `onSurfaceVariant`; a title clamps at `ChartMetrics.noteTitleMaxLines` 2 with an ellipsis |
| Add note | `FormActionRow(Icons.add_rounded, chartAddNote)` | the picker; disabled in place at `ChartLimits.maxNotes` 8 |
| A value | `FormPickerRow(glyph: Icons.show_chart_rounded, glyphColor: the slot's ink, label: name, value: the label or the pattern, showChevron: false, trailingButton: … close_rounded, remove)` | the row's tap opens the value's sheet; the value is one line, ellipsis |
| Add value | `FormActionRow(Icons.add_rounded, chartAddValue)` | a value's sheet for a new value; disabled in place at `ChartLimits.maxSeries` 4 |
| 7-day average | `FormSwitchRow(glyph: Icons.ssid_chart_rounded, label: chartAverage)` | the smooth line, beside the value rows' zigzag (`timeline_rounded` drew too faint to read) |
| Dates | since §11 of the record a `FormPickerRow` that opens the Dates sheet — `dates.md` §2; the date-order menu this row was is gone | |
| Opening range | `FormMenuRow(glyph: Icons.history_rounded, label: chartOpensOn, value: …)` | items the five `chartRangeSpoken…`; the row's value is the chip's short form |

- Glyphs name their fields and all draw through `FormGlyph` in the rows' ink (`primary`): the smooth line for the average, the sheet's one calendar for the date order, the clock that runs back for how far the chart opens (`setup_sheet_light.png`). Only a value's glyph takes another ink — its slot's.
- Groups: `FormRowGroup`s on `pageGround` with `RowMetrics.groupInset` 16, body `bodyTop` 8 / `bodyBottom` 24 + the larger of the keyboard and the system inset on the scroll view's padding.
- Every picker, menu and sub-sheet the form opens drops focus first (`_blur()`).
- The form wraps its box in `FormSheetSemanticsRefresh`: it opens a sheet of its own.
- A removed note or value leaves at once (no confirm); the leave guard covers the mistake.
- Text scale: rows grow by their text; German at 2.0 — the menu rows' values wrap under their labels as `FormMenuRow` already does; the header stacks its title (`stackTitleAtLargeText`) as the event editor's does.

## 3. A value's sheet — `lib/widgets/chart_value_sheet.dart`

Shape: **sub-sheet** — content-tall under the `sheetHeightFactor` clamp, unguarded, a `TextButton` Done that returns the draft, `null` on ✕, the barrier and back. Opened from the setup's loop it keeps ✕ (it is a new level, not a re-entry). Pattern: `event_look_sheet.dart` and its test. Render: `value_sheet_light.png`, `value_sheet_dark.png`, `value_sheet_nothing.png`, `value_sheet_problem.png`, `value_sheet_loading.png`.

```
✕  Value                                       Done
┌──────────────────────────────────────────────────┐
│ ▱  Weight                                        │   FormEntryRow — name
└──────────────────────────────────────────────────┘
┌──────────────────────────────────────────────────┐
│ ⌕  Found by                               Label  │   FormMenuRow
│ ≡  kg                                            │   FormEntryRow — the key
└──────────────────────────────────────────────────┘
FOUND IN YOUR NOTES
┌──────────────────────────────────────────────────┐
│ Dec 13, 2026                               92.5  │   5 × previewRowHeight 30
│ Dec 12, 2026                               92.9  │
│ Dec 11, 2026                               93.1  │
│ Dec 10, 2026                               92.8  │
│ Dec 8, 2026                                92.7  │
│ 342 values · 2 lines without a date · 1 after…   │   count slot, two caption lines
└──────────────────────────────────────────────────┘
┌──────────────────────────────────────────────────┐
│ Σ  Several on one day                      Last  │   FormMenuRow
│ ⚐  90                                            │   FormEntryRow — goal
│ (●) ■ ● ■                                        │   FormSwatchRow
└──────────────────────────────────────────────────┘
```

| Element | Primitive | Values |
| --- | --- | --- |
| Header | `FormSheetHandle`, `FormSheetHeader` | leading `close_rounded` (`cancel`); title `chartValue`; trailing `FormHeaderTextButton(done)`, disabled while the name or the key is blank, the pattern's shape has a problem, or the goal reads as no number; a pattern that runs out on the notes does not hold it |
| Name | `FormEntryRow(glyph: Icons.label_outline_rounded, hint: chartValueNameHint)` | `maxLength` `kSavedListNameMaxLength` |
| Found by | `FormMenuRow(glyph: Icons.manage_search_rounded, label: chartFoundBy, value: …)` | items `chartByLabel`, `chartByPattern` |
| Key | `FormEntryRow(glyph: Icons.short_text_rounded, hint: …)` | hint `chartLabelHint` by label, `chartPatternHint` by pattern, up to two lines, the row as tall as the taller (`hintTemplates`); the row and its glyph do not change with the mode; a switch to pattern with no pattern typed starts from `CheckPattern.seedFrom(label)`, and each mode keeps its own key; no autocorrect, no capitalisation |
| Section label | `FormSectionLabel(chartFoundInNotes)` | |
| Preview | one `FormRowGroup` holding the box below | `SemanticsIds.chartValuePreview` |
| Several on one day | `FormMenuRow(glyph: Icons.functions_rounded, label: chartSeveralADay, value: …)` | items the five folds of §4.9 |
| Goal | `FormEntryRow(glyph: Icons.flag_outlined, hint: goal)` | decimal keyboard without a sign (a value carries none, §4.4); empty is no goal; the input keeps digits, `.` and `,`, at most `ChartMetrics.goalMaxLength` 15; read as a value in a note is (U: `10,000` is 10000, `92,5` is 92.5); a stored goal opens in the locale's number format, at most two decimals |
| Colour | `FormSwatchRow` | four targets of `ChartMetrics.swatchTargetSize` 48, side by side with no gap; see below |

**The preview box** (L25) — one height in every state: its content is always laid out and the other states are drawn over it (`Visibility(maintainSize: true, …)` under a centred overlay).

| Part | Token | Value · constant |
| --- | --- | --- |
| Padding | — | `ChartMetrics.previewPadding` 16 · 6 · 16 · 10 |
| A reading (five rows, newest first) | day: label role (15 / 20, `onSurface`), `yMMMd`; value: value role (15, `onSurfaceVariant`, tabular figures) | each `ChartMetrics.previewRowHeight` 30, or the scaled label line + 10 when that is taller; fewer than `previewRows` readings leave the rest of the rows empty |
| Count line | caption style, two lines at most, three from a text scale of 1.6 | `ChartMetrics.previewCountGap` 6 above; a slot of `ChartMetrics.previewCountLines` 2 scaled caption lines, `previewCountLinesLarge` 3 from `previewCountLargeFrom` 1.6; `chartPreviewValues(n)`, ` · chartPreviewNoDate(n)` and ` · chartPreviewAfterToday(n)`, each only when not zero |
| Nothing found | label size, `onSurfaceVariant`, centred over the rows | `chartNothingFound`; the count line stays under it with its parts that are not zero |
| A pattern's problem | caption style in `colorScheme.error`, centred, wraps | the checks' words for a pattern's shape; running out on the notes is `chartPatternRanOut` |
| First read | `CircularProgressIndicator` `rowBusyIndicatorSize` 24, stroke `rowBusyIndicatorStroke` 2, centred | later recomputes keep the last state drawn |

Measured at 1.0: the box is 208 dp (6 + 150 + 6 + 36 + 10), the same in all four states, and the whole sheet 691 dp on a 780 dp screen, under the 717 dp clamp. At a larger scale the sheet stands at the clamp and its body scrolls (the box is 380 dp at 2.0; `value_sheet_de_1.3.png`, `value_sheet_de_2.0.png`, `setup_sheet_de_2.0.png`, none with an overflow).

**The swatches** (L28). Each 48 dp target holds a mark of `ChartMetrics.swatchMarkSize` 28 in its slot's ink — a circle for slots 1 and 3, a square with a 7 dp corner for slots 2 and 4. The selected one gains a 2 dp `rowGroup` ring inside a 2 dp `onSurface` ring (36 dp across). A slot held by another value of the chart is drawn at `disabledOpacity` and takes no tap. Each is a button named `chartColour(n)` with its `selected` state; the ring is the state's indicator (`onSurface` on `rowGroup`, 16.2:1 / 12.6:1).

- Keyboard (L24): when the key takes focus, `Scrollable.ensureVisible` brings the preview card's bottom edge to the bottom of what the keyboard leaves, then a second call keeps the key's row in view — so the key always shows, and the preview as far as it fits under it. Measured at 1.0 on 360 × 780: Found by, the key and the preview card span 343 dp, and 347.6 dp are free over a 300 dp keyboard (780 − 300 − the sheet's 62.4 top − 70 of handle and header), so all three show with 4.6 dp to spare (`value_sheet_keyboard.png`). From 1.3 up the preview is taller than the room and its last rows sit under the keyboard.
- The preview recomputes 250 ms after the last keystroke in the key, on a mode change and on a fold change; nothing else in the sheet moves when it does.
- The sheet joins `sheet_bottom_clearance_test.dart`; bottom clearance is the larger of the keyboard and the system inset on the scroll view's padding.
- Text scale: rows grow by their text; the preview's rows and count slot grow with it and stay one height across states at each scale.

## 4. The doors

| Door | Where | Entry |
| --- | --- | --- |
| Editor overflow | `lib/widgets/note_overflow_menu.dart` — today: folder · Edit title · Move to folder · Label · Share · (Copy) · Delete · Settings | a `FormMenuChoiceItem`-style entry `Icons.show_chart_rounded` + `chart`, after Share / Copy, before Delete (L26) |
| Note row's sheet | `lib/widgets/note_row.dart` — today: Select · Edit · Move · Share · (Copy) · Delete (`:366–411`) | `RowAction(icon: Icons.show_chart_rounded, label: chart)`, after Share / Copy, before Delete |

Absent on a partner's note (M); every existing entry keeps its place and order. No chart names the note: the setup opens with the note filled in. One does: its page. Several: the chooser — `showRowActionSheet(title: charts, actions: […])` with one `RowAction(icon: Icons.show_chart_rounded, label: name)` per chart in the list's order, then `RowAction(icon: Icons.add_rounded, label: chartNew)`.

## 5. `SemanticsIds`

Setup: `chart-setup-close` · `chart-setup-save` · `chart-setup-name` · `chart-setup-note-<index>` · `chart-setup-note-remove-<index>` · `chart-setup-add-note` · `chart-setup-value-<index>` · `chart-setup-value-remove-<index>` · `chart-setup-add-value` · `chart-setup-average` · `chart-setup-date-order` · `chart-setup-range`.
A value: `chart-value-name` · `chart-value-mode` · `chart-value-key` · `chart-value-preview` · `chart-value-fold` · `chart-value-goal` · `chart-value-colour-<slot>` · `chart-value-done`.
Doors: `note-menu-chart` · `note-row-chart` · `chart-chooser-<id>` · `chart-chooser-new`.

## 6. Strings beyond §4.9

| Key (proposed) | en | de | ro |
| --- | --- | --- | --- |
| `chartNameHint` | Chart name | Name des Diagramms | Numele graficului |
| `chartAddValue` | Add value | Wert hinzufügen | Adaugă valoare |
| `chartNotAvailableYet` | Not available yet | Noch nicht verfügbar | Încă indisponibilă |
| `chartDatesLike`, `chartDayFirst`, `chartMonthFirst` | removed with the date-order row; the Dates strings are `dates.md` §6 | | |
| `chartOpensOn` | Opens on | Öffnet mit | Se deschide cu |
| `chartValue` | Value | Wert | Valoare |
| `chartValueNameHint` | Name | Name | Nume |
| `chartFoundBy` | Found by | Gefunden über | Găsită după |
| `chartByLabel` · `chartByPattern` | Label · Pattern | Bezeichnung · Muster | Etichetă · Tipar |
| `chartLabelHint` | Label, like kg | Bezeichnung, etwa kg | Etichetă, de pildă kg |
| `chartPatternHint` | Pattern | Muster | Tipar |
| `chartSeveralADay` | Several on one day | Mehrere an einem Tag | Mai multe într-o zi |
| `chartNothingFound` | Nothing found yet | Noch nichts gefunden | Încă nimic găsit |
| `chartPreviewValues(count)` | {count} value / values | {count} Wert / Werte | {count} valoare / valori / de valori |
| `chartPreviewNoDate(count)` | {count} line / lines without a date | {count} Zeile / Zeilen ohne Datum | {count} rând / rânduri / de rânduri fără dată |
| `chartPreviewAfterToday(count)` | {count} after today | {count} nach heute | {count} după azi |
| `chartColour(number)` | Colour {number} | Farbe {number} | Culoarea {number} |

`chartNew`, `chartEdit`, `chartAddNote` are `pages.md`'s; `cancel`, `save`, `remove`, `notes` and the five folds are reused or §4.9's. The check pattern's problem strings are reused as they stand.

## 7. Tests S7 ships with

- **Setup** (`test/widgets/chart_setup_sheet_test.dart`): Save returns the draft, disabled while the name is blank; ✕, the barrier and back return `null` and ask only when dirty; a note row's ✕ removes it and the row itself takes no tap; Add note goes through the picker (a fake); "Note not found" and "Not available yet" rows; Add note disabled in place at 8 and Add value at 4; a value row opens the value's sheet and takes its draft; the switch and both menus write the draft; focus is dropped before each menu and sheet; de at 2.0 on 360 × 780 with no overflow and no clipped label; every target 48 dp.
- **A value's sheet** (`test/widgets/chart_value_sheet_test.dart`): Done returns the draft, ✕ / barrier / back `null`; Done disabled for a blank name, a blank key and a pattern's shape problem, not for a pattern that runs out; **the preview's rect is identical** across rows, fewer than five rows, nothing found, a problem and the first read, at 1.0 and in de at 2.0; a recompute keeps the last rows drawn; the count line leaves out its zero parts; a mode change swaps the hint and moves nothing; a used slot is disabled in place and the first free slot is preselected; the key's focus scrolls the preview above a faked keyboard (`tester.view.viewInsets`); the clearance test gains both sheets.
- **Doors**: the editor's menu and the row's sheet list Chart after Share and before Delete with every other entry in its old order; absent on a partner's note; none / one / several charts open the setup, the page, the chooser; the chooser's New chart opens the setup with the note filled in.
