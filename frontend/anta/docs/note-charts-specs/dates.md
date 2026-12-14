# Note charts — a chart's dates and what a value leaves out (S10)

For `docs/note-charts-roadmap.md` §11 (BR–BZ, "The surfaces"). Grouped form rows on the sheet chrome (`ui-language`); every element is an existing primitive of `form_rows.dart`, and one existing primitive gains one parameter (§3, `FormCheckRow.captionTemplates`). Numbers are `FormMetrics` / `RowMetrics` unless `ChartMetrics` is named; tolerance ±1 dp where no test pins a value. L1–L28 are in `plot.md`, `pages.md`, `sheets.md`. Renders: the designer's scratch renders of 2026-12-14 (real fonts, 360 × 780, example day 14 December 2026), deleted after measuring; the numbers below are theirs.

## 1. Decisions taken by default

| | Decision | Not taken |
| --- | --- | --- |
| **L31** | The Dates sheet is a **sub-sheet with Done**, as a value's sheet is: a tap selects, Done returns the choice; ✕, the barrier and back return `null` and the chart keeps what it had. | Committing on the tap: one tap fewer, but Custom needs Done anyway, and two ways to commit in one sheet. |
| **L32** | An option is a **`FormCheckRow(exclusive: true)`**: the example day is the label, the count its caption, in a slot as tall as every caption it may show (`captionTemplates`, new on `FormCheckRow`, the twin of `FormSwitchRow.subtitleTemplates`). | The count as a trailing number: the radio shape has no slot for it, and a bare number needs a column heading. |
| **L33** | **The order is fixed** (§11.2's seven); a count never sorts, marks or preselects a row. | Sorting by count or marking the most found: rows would move when the counts land, and BX. |
| **L34** | **Custom's field is always drawn**, the last row of the options' group, enabled: focusing it selects Custom, a tap on Custom focuses it. | A field that opens under Custom (a content-tall sheet grows upward, moving every row); a disabled field (a tap that does nothing). |
| **L35** | **Under the field, one caption slot** says what the format writes ("Like 14-12-2026") or its problem, in `error` only while Custom is chosen; an empty field reads a neutral "No format yet". The letters' help line stands under it. | The example in the Custom row's own caption: away from the field the eye is on while typing. |
| **L36** | **Count words are short**: "38 dates found", "None found", "Counting…", "No notes yet", "Not counted"; no spinner. | "… in your notes": wrapped at German 1.3 in the render; a spinner per row. |
| **L37** | Title **Dates**; a section label **Written as** over the options, so the list reads as the answer to a question. | No label: a column of dates with nothing saying what they are. |
| **L38** | The setup's row becomes a **`FormPickerRow`** "Dates" with its value and a chevron; its `valueTemplates` are all nine values, so it is one height whatever is chosen. | Keeping `FormMenuRow`: it opens a menu, not a sheet. |
| **L39** | **The hint line is a group caption** under the options group, its sample line in `onSurface` inside the caption's grey. The sample value is `ChartMetrics.hintSampleValue` 92.5, written with the app language's decimal mark (de, ro `92,5`). | A row of its own; the sample in grey; a whole number. |
| **L40** | **The leave-out row is the third row of the key's group** (Found by · key · leave out); an input formatter refuses a ninth phrase or a phrase past 32 characters, so nothing is cut silently. | A group of its own (18 dp more, the preview further down); trimming at Done. |
| **L41** | The preview's count line gains **"3 lines left out"**, only when not zero. S10 adds the count to the preview (`skipped`); without it the row's proof is only the rows that vanish. | No count. |
| **L42** | An example with a month's name uses the **app language's** name (`December` / `Dezember` / `decembrie`; `MMM`: `Dec` / `Dez` / `dec`), from the engine's name table. | English always. |
| **L43** | The sheet opens on the row the stored `dates` names: null → Any date; equal to a premade string → that row; anything else → Custom holding it. Custom's text survives choosing another row while the sheet is open; Done returns the row chosen. | Custom forgetting its text on a switch. |
| **L44** | **A stored format this build cannot read** (BZ): the setup's row shows the raw format in `error` and the hint line says `chartDatesUnreadable`; the sheet opens on Custom with the problem. | Showing "Any date": the chart would look readable. |

## 2. Setup — `lib/widgets/chart_setup_sheet.dart`

The `FormMenuRow<bool>` of `chart_setup_sheet.dart:494–514` is replaced; nothing else in the group moves.

| Element | Primitive | Values |
| --- | --- | --- |
| Dates | `FormPickerRow(glyph: Icons.event_outlined, label: chartDates, value: …, valueTemplates: […], onTap: _openDates, identifier: SemanticsIds.chartSetupDates)` | value `chartDatesAny`, or the example day in the chart's format (§3 "The example"); templates: `chartDatesAny`, the seven examples, and the current custom example when there is one; unreadable (L44): the raw format, `valueColor: colorScheme.error` |
| Opening | `_openDates` | `_blur()`, the `_sheetOpen` guard `_openValue` has, `ChartDatesSheet.show(context, dates: _dates, counts: _noteIds.isEmpty ? null : widget.countDates(List.of(_noteIds)))`; a non-null result sets `_dates` (`setState`), dirty as any edit |
| Seam | `ChartSetupSheet.countDates` | `Future<Map<String, int>> Function(List<String> noteIds)`, wired where `readPreview` is wired, to `ChartDataService.dateCounts` |
| Hint line | `FormCaption(text:, span:, padding: FormMetrics.groupCaptionPadding)` after the options group, inside a `Semantics(identifier: SemanticsIds.chartSetupHint)` | a value found by label first in the list: `chartDatesHintLine(line)`, line = `<day> <sample> <label>` (`14.12.2026 92.5 kg`); no value, or the first by pattern: `chartDatesHintDate(date)`; the day is the chart's format, `dd.MM.yyyy` under Any date (BY); the sample (`line` / `date`) in `onSurface`, found by `indexOf` in the localised sentence, the rest caption grey; unreadable: `chartDatesUnreadable` with `error: true` |

- The caption wraps freely; it is the last thing in the body, so a change of its text moves nothing below it (measured: 26 dp at 1.0, 31 at 1.3, 80 at German 2.0 — two lines).
- Body padding stays `bodyBottom` 24 + clearance under the caption.

## 3. The Dates sheet — `lib/widgets/chart_dates_sheet.dart` (new)

Shape: **sub-sheet**, `ChartValueSheet.show`'s modal verbatim (`isScrollControlled`, `useSafeArea`, `pageGround`, `sheetRadius` top corners, `maxHeight` = height × `sheetHeightFactor`), unguarded, wrapped in `FormSheetSemanticsRefresh` (opened from a sheet). `static Future<({String? dates})?> show(BuildContext, {required String? dates, required Future<Map<String, int>>? counts, DateTime? today})` — `null` on cancel, `(dates: null)` for Any date; `today` for tests.

```
──── (handle)                                       FormSheetHandle
✕  Dates                                     Done   FormSheetHeader · headerHeight 48
WRITTEN AS                                          FormSectionLabel
┌──────────────────────────────────────────────┐
│ Any date                                     │   FormCheckRow exclusive · 62
│ Every way with a year                        │
│ 14.12.2026                                 ✓ │   label w500 when checked
│ 38 dates found                               │   caption slot (captionTemplates)
│ 14.12.26          · None found               │   × 7 premade, §11.2's order
│ 14/12/2026 · 12/14/2026 · 2026-12-14 ·       │
│ 14 December 2026 · December 14, 2026         │
│ Custom                                       │   FormCheckRow exclusive · 48
│ ▦  Format, like dd-MM-yyyy                   │   FormEntryRow · 48
└──────────────────────────────────────────────┘
Like 14-12-2026   |   No format yet   |   (problem, error)   FormCaptionSlot
d day · M month · MMM the month's name · yy or yyyy the year ·  FormCaption
anything else as written
```

| Element | Primitive · tokens | Values |
| --- | --- | --- |
| Header | `FormSheetHandle`, `FormSheetHeader(leadingIcon: Icons.close_rounded, leadingTooltip: cancel, title: chartDates, trailingInset: FormMetrics.headerActionInset, trailing: FormHeaderTextButton(eventDescriptionDone))`, `scrolled:` a `FormHeaderHairline` | Done disabled only while Custom is chosen and its format has a problem (empty included); enabled on an unchanged choice (returns it) |
| Body | `SingleChildScrollView`, padding `groupInset` 16 · `bodyTop` 8 · 16 · `bodyBottom` 24 + max(`viewInsets`, `viewPadding`) bottom | `Flexible` under the header, as the value's sheet |
| Section label | `FormSectionLabel(text: chartDatesWrittenAs)` | |
| Group | one `FormRowGroup(trailingGap: false)`: Any date, the seven, Custom, the field | so the slot stands 8 dp under the field, as the setup's hint stands under its group |
| Any date | `FormCheckRow(label: chartDatesAny, caption: chartDatesAnyCaption, exclusive: true, checked:, onChanged:, identifier: SemanticsIds.chartDatesAny)` | no glyph; plain divider indent |
| A premade | `FormCheckRow(label: <example>, caption: <count>, captionTemplates: <the count's templates>, exclusive: true, identifier: SemanticsIds.chartDatesPremade(i))`, i = 0…6 | count pending `chartDatesCounting`; `counts` null `chartDatesNoNotes`; the future failed `chartDatesNotCounted`; arrived `chartDatesFound(n)` (zero `=0` "None found"); templates: those three, `chartDatesFound` of 0, 1, 3, 20 and `ChartMetrics.datesCountTemplate` 9999 |
| Custom | `FormCheckRow(label: chartDatesCustom, exclusive: true, identifier: SemanticsIds.chartDatesCustom)` | a tap selects it and focuses the field |
| Field | `FormEntryRow(glyph: Icons.edit_calendar_outlined, hint: chartDatesCustomHint, hintMaxLines: ChartMetrics.keyHintMaxLines 2, maxLength: <S9's 24 limit>, autocorrect: false, textInputAction: done, scrollPadding: EdgeInsets.zero, identifier: SemanticsIds.chartDatesCustomField)` | focus selects Custom; each keystroke re-compiles (`NoteChartDateFormat.compile`), no debounce; a stored text is not cut by the cap (an over-long one shows its problem) |
| Example slot | `Padding(FormMetrics.groupCaptionPadding, FormCaptionSlot(candidates: every sentence below in caption style, child: …))` in `Semantics(identifier: SemanticsIds.chartDatesCustomExample)` | valid: `chartDatesCustomExample(example)`, the example in `onSurface` as the hint line's sample; empty: `chartDateFormatEmpty`, `onSurfaceVariant`; a problem: its sentence (§6), `error` while Custom is chosen, `onSurfaceVariant` otherwise, wrapped in `Semantics(liveRegion: true)` (the check number sheet's `_buildProblem`) |
| Help | `FormCaption(text: chartDatesLetters, padding: EdgeInsets.fromLTRB(sectionLabelInset, ChartMetrics.datesHelpGap 4, sectionLabelInset, 0))` | wraps freely; last in the body |

**The example** (BY): `today`, or the last day of the month before when `today.day <= 12`, written by the compiled format with the month's name in the app's language (L42). One helper, `chartDatesExample(today)`, shared by the sheet, the setup's row and the hint line. Premade order and strings are `NoteChartDateFormat.premade`, never a second list.

**Selected** (L32): the check glyph `check_rounded` 20 in `primary` (≈ 6.3:1 on light `rowGroup`, ≈ 9:1 dark — over 3:1) and the label at w500; the node says checked in a mutually exclusive group, as `FormCheckRow(exclusive)` already does. A screen reader hears "14.12.2026, 38 dates found, checked".

**Measured** (prototype, 360 × 780): at 1.0 option rows 62 dp, Custom and the field 48; the sheet stands at its clamp (717.6) at every scale and its body scrolls. The group spans 160.4 → 761.4 dp at 1.0: all nine choices and the field show unscrolled; the slot and the help line come up with the keyboard. At 1.3 a row is 69 and the field 54 (en and de alike). At 2.0 a row is 96 with a numeric label and 136 with a month's name (two label lines), Any date 132 (en, de) or 96 (ro), Custom 52, the field 108 (two hint lines — one line cut Romanian to "Format, de pildă …"); in German the 9999 template takes two caption lines, so German rows at 2.0 are 132 / 172. No overflow in any cell.

- **Keyboard**: `CheckKeyboardReveal` as in the value's sheet. When the field takes focus, `afterFrame(context, helpKey, keep: fieldKey)`: the help line's bottom goes to the top of the keyboard, the field never above the viewport. Measured at 1.0 over a 300 dp keyboard: field, slot and help take 114 dp of the 347.6 left (780 − 300 − 62.4 − 70); Custom and two options stand above it in view (`ddMMyyyy`: the problem in `error`, Done held).
- Choosing another option `unfocus()`es the field first; the keyboard drops; nothing else moves.
- The counts' future is awaited once; a late answer after dispose is ignored (`mounted`).
- Text scale: rows grow by their text; the header title is one word; no clamp anywhere.

**New constants**, all in `ChartMetrics`: `hintSampleValue` 92.5 (§2), `datesCountTemplate` 9999, `datesHelpGap` 4, `skipFieldMaxLength` 270 (§4, derived from S9's `skipMaxPhrases` and `skipPhraseMaxLength` — take S9's names for those and for the format's 24). No new `FormMetrics`.

**`FormCheckRow.captionTemplates`** (`lib/widgets/form_rows/choice_rows.dart`): `List<String>?`; when set and [caption] is not null, `_CheckRowLines` draws the caption inside a `FormCaptionSlot` whose candidates are the templates as `FormCaption`s with the same `maxLines`, so the row is one height in every state. Null keeps today's row bit for bit.

## 4. A value's sheet — `lib/widgets/chart_value_sheet.dart`

The key's group gains a third row, after the key (L40):

| Element | Primitive | Values |
| --- | --- | --- |
| Leave out | `FormEntryRow(glyph: Icons.playlist_remove_rounded, controller: _skip, focusNode: _skipFocus, hint: chartSkipHint, hintMaxLines: ChartMetrics.keyHintMaxLines, scrollPadding: EdgeInsets.zero, autocorrect: false, textInputAction: done, inputFormatters: [_skipFormatter], maxLength: ChartMetrics.skipFieldMaxLength, identifier: SemanticsIds.chartValueSkip)` | opens holding `series.skip.join(', ')`; the draft's `skip` is the text split at commas, trimmed, empties and repeats (case-folded) dropped; `_skipFormatter` refuses a change that leaves more than `ChartMetrics.skipMaxPhrases` 8 phrases or one past `skipPhraseMaxLength` 32; `skipFieldMaxLength` = 8 × 32 + 7 × 2 = 270 |
| Preview | unchanged box | recomputes `previewDebounce` 250 ms after the last keystroke in the row, as for the key; with L41 the count line appends ` · chartPreviewSkipped(n)` when not zero |

- Keyboard: the row joins the key's reveal — on focus, the preview's bottom to the keyboard's top, keeping the row. Measured: the key's top to the preview's bottom is 48 + 1 + 48 + 18 + 20 + 208 = 343 dp of the 347.6 free at 1.0, so with the key focused Found by scrolls out above and the whole preview still shows; with the row focused, 294.
- Heights: the row is 48 at 1.0 and 1.3, 108 in German at 2.0 (two-line hint). The sheet grows 49 dp at 1.0 (691 → 740), so it now stands at its 717.6 clamp at 1.0 too and the swatches sit 22 dp below the fold.

## 5. `SemanticsIds`

Setup: `chartSetupDates` `chart-setup-dates` (replaces `chartSetupDateOrder` `chart-setup-date-order`; the charts flow changes with it) · `chartSetupHint` `chart-setup-hint`.
Dates sheet: `chartDatesClose` `chart-dates-close` · `chartDatesDone` `chart-dates-done` · `chartDatesAny` `chart-dates-any` · `chartDatesPremade(i)` `chart-dates-premade-<0…6>` (§11.2's order) · `chartDatesCustom` `chart-dates-custom` · `chartDatesCustomField` `chart-dates-custom-field` · `chartDatesCustomExample` `chart-dates-custom-example`.
A value: `chartValueSkip` `chart-value-skip`.

## 6. Strings

Plurals: en and de `=1` / `other`, ro `one` / `few` / `other` with "de" from 20 up, as `chartPreviewValues`. The lead's wording, over the designer's: German `Daten` and Romanian `Date` also mean "data", so the row and the title name the format, and the count names no noun. The letters `d M MMM yy yyyy` and the formats are never translated (say so in each `@` description). `chartDatesLike`, `chartDayFirst`, `chartMonthFirst` go when nothing else reads them.

| Key | en | de | ro |
| --- | --- | --- | --- |
| `chartDates` | Dates | Datumsformat | Formatul datei |
| `chartDatesWrittenAs` | Written as | Geschrieben als | Scrise ca |
| `chartDatesAny` | Any date | Jedes Datum | Orice dată |
| `chartDatesAnyCaption` | Every way with a year | Jede Schreibweise mit Jahr | Orice scriere cu an |
| `chartDatesFound(count)` | =0 None found · =1 1 date found · {count} dates found | =0 Keine Treffer · =1 1 Treffer · {count} Treffer | =0 Niciuna găsită · one {count} găsită · few {count} găsite · other {count} găsite |
| `chartDatesCounting` | Counting… | Wird gezählt… | Se numără… |
| `chartDatesNoNotes` | No notes yet | Noch keine Notizen | Încă nicio notiță |
| `chartDatesNotCounted` | Not counted | Nicht gezählt | Nenumărate |
| `chartDatesCustom` | Custom | Eigenes Format | Personalizat |
| `chartDatesCustomHint` | Format, like dd-MM-yyyy | Format, etwa dd-MM-yyyy | Format, de pildă dd-MM-yyyy |
| `chartDatesCustomExample(example)` | Like {example} | Etwa {example} | De pildă {example} |
| `chartDatesLetters` | d day · M month · MMM the month's name · yy or yyyy the year · anything else as written | d Tag · M Monat · MMM der Monatsname · yy oder yyyy das Jahr · alles andere wie geschrieben | d ziua · M luna · MMM numele lunii · yy sau yyyy anul · restul așa cum e scris |
| `chartDateFormatEmpty` | No format yet | Noch kein Format | Încă niciun format |
| `chartDateFormatTooLong(max)` | At most {max} characters | Höchstens {max} Zeichen | one Cel mult {max} caracter · few … {max} caractere · other … {max} de caractere |
| `chartDateFormatLetter` | Use only the letters d, M and y | Nur die Buchstaben d, M und y | Doar literele d, M și y |
| `chartDateFormatNoDay` | No day: add d or dd | Kein Tag: d oder dd ergänzen | Lipsește ziua: adaugă d sau dd |
| `chartDateFormatNoMonth` | No month: add M, MM, MMM or MMMM | Kein Monat: M, MM, MMM oder MMMM ergänzen | Lipsește luna: adaugă M, MM, MMM sau MMMM |
| `chartDateFormatNoYear` | No year: add yy or yyyy | Kein Jahr: yy oder yyyy ergänzen | Lipsește anul: adaugă yy sau yyyy |
| `chartDateFormatRepeated` | A part is written twice | Ein Teil steht zweimal | O parte apare de două ori |
| `chartDateFormatTouching` | Put a mark between two numbers, like dd.MM | Zwischen zwei Zahlen ein Zeichen, etwa dd.MM | Pune un semn între două numere, de pildă dd.MM |
| `chartDatesUnreadable` | This date format can't be read | Dieses Datumsformat ist nicht lesbar | Acest format de dată nu poate fi citit |
| `chartDatesHintLine(line)` | Write lines like {line} | Zeilen so schreiben: {line} | Scrie rândurile așa: {line} |
| `chartDatesHintDate(date)` | Write dates like {date} | Datum so schreiben: {date} | Scrie datele așa: {date} |
| `chartSkipHint` | Leave out lines with: plan, goal… | Zeilen auslassen mit: Plan, Ziel… | Omite rândurile cu: plan, țintă… |
| `chartPreviewSkipped(count)` (L41) | =1 1 line left out · {count} lines left out | {count} ausgelassen (§6a) | one {count} rând omis · few {count} rânduri omise · other {count} de rânduri omise |

`cancel` and `eventDescriptionDone` are reused. `chartDateFormatTooLong` takes S9's limit, never a literal 24.

## 6a. As built, after its two reviews (2026-12-14)

- The sheet's title stacks at large text (`stackTitleAtLargeText`): "Datumsformat" and "Formatul datei" were cut beside ✕ and Done at 2.0.
- Measured on the build, where §3 and §4 guessed: German option rows at 2.0 are 96 / 136 (the count is one line since "{n} Treffer"); at 1.0 the value sheet's swatches are in view at rest; the leave-out row is 80 dp in English at 1.3, where its hint takes two lines — stable, since a hint never changes while the row is used.
- The setup's Dates row is one height at every scale because `FormLabelValue` keeps a stacked value as tall as its tallest template (L38 was true at 1.0 only before that).
- `chartPreviewSkipped` is "{n} ausgelassen" in German and "{n} omise" in Romanian: the longer forms were cut at 2.0 in a box §8 does not let grow; the count line's parts are joined by a no-break space and the dot, so no line begins with the dot.
- The hint line shows the whole sample line only when the reader, asked, reads it as one value on that day; otherwise the date alone. So a value whose leave-out phrases would skip its own example is never shown one.
- A line is "left out" when it holds a phrase, has a date and a digit and, in label mode, the label — the reader's own conditions for looking, without a scan.
- The sample in the hint line and in the example slot is also w500: `onSurface` on the caption's grey is 1.32:1 in dark.
- Accepted as they are: the leave-out field is one line and scrolls (a second line would move the preview while typing at 1.0); at 2.0 with the keyboard up, German and Romanian show the field and its problem and hide about a line of the help; the custom hint may break inside `dd-MM-yyyy` at German 2.0.
- For the device: TalkBack's reading of the options and of a problem as it appears; Gboard composing a 33rd letter in the leave-out row; the real keyboard's height at 2.0.

## 7. Tests S10 ships with

- **Dates sheet** (`test/widgets/chart_dates_sheet_test.dart`, `event_look_sheet_test.dart`'s shape, `today: DateTime(2026, 12, 14)`): Done returns the choice (Any → `(dates: null)`, a premade → its string, Custom → the trimmed text); ✕, barrier, back → `null`; opens on the stored choice for null, each premade and a custom string (L43); Custom's text survives a switch away and back; Done disabled for an empty custom and for each of the seven problems, each sentence shown, `error` only while Custom is chosen; focusing the field selects Custom and a tap on Custom focuses it; the example day for 3 December 2026 is 30 November; examples in de and ro carry `Dezember` / `decembrie`; **every option's rect is identical** while counting, with no notes, after a failure, at zero and at 38 — at 1.0 and German 2.0; the slot's rect is identical across valid, empty and every problem; a late count after the sheet closed throws nothing; the field's focus with a faked 300 dp keyboard (`tester.view.viewInsets`) leaves the field and the help line above it; German and Romanian at 2.0 on 360 × 780: no overflow, no cut label (`text_cuts.dart`), every target ≥ 48 dp; the options' nodes are checked / unchecked in one mutually exclusive group.
- **`form_rows_test.dart`**: `FormCheckRow.captionTemplates` keeps the row's height across its templates; null is unchanged.
- **Setup**: the Dates row shows Any date and each example; its height is the same for every value; it drops focus, opens the sheet once on a double tap, writes `dates` and marks dirty; `countDates` is asked with the chart's notes and not at all with none; the hint line for label, pattern and no value, the 92,5 of de; unreadable reads in `error`; `chart-setup-date-order` is gone.
- **A value's sheet**: the row opens with `skip` joined; the draft trims, drops empties and repeats; a ninth phrase and a 33rd character are refused; a keystroke recomputes the preview after 250 ms; the preview's rect does not change when the row is typed in; focus with a faked keyboard keeps the whole preview above it at 1.0.
- **Clearance**: `sheet_bottom_clearance_test.dart` gains the Dates sheet.
- **Design reviewer** re-renders: the Dates sheet light/dark × 1.0/1.3/2.0, de and ro at 2.0, counting / arrived / no notes, Custom valid / empty / `ddMMyyyy` with the keyboard; the setup's options group and hint line; the value's key group. Measures, ±1 dp: option rows 62 / Custom and field 48 at 1.0; the group's bottom at 761.4 dp (all nine choices and the field unscrolled); the slot's top 8 dp under the group; the hint line's top 8 dp under the group; the help line 4 dp under the slot; the setup's other rows exactly as §8.

## 8. Must not change

The setup's other rows, their order, ids and heights as rendered on 2026-12-14 at 1.0: the switch row 48 dp at 484.4, Opens on 48 dp right under the Dates row; at German 2.0 the switch 92, Opens on 52; the options group's `trailingGap: false`. The value's sheet: the name group, Found by and the key as they are (Found by 48, the key 48 at 1.0, 108 in German at 2.0), the preview box 208 dp at 1.0 and 380 at 2.0 in every state, the fold, goal and swatch group untouched, L24's reveal order. The chart page, its plot and its chooser are untouched by S10.
