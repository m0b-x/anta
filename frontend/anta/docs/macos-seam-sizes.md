# ANTA for macOS — the Mac's set of sizes (2026-12-25)

The spec `docs/macos-seam.md` §4.6 points to: which constants take a Mac value, the sums that prove program §5.3's roles, the shell's new constants, and the call sites that need more than a number. Derived from the approved mock's CSS and from reading the primitives; nothing was rendered, so a line height marked ~ is an estimate until the design review measures it. The lettered defaults of §6 stand unless the owner or that review overrules one. Read by section.

Contents: 1. Constants that differ · 2. The sums · 3. New constants · 4. Floors · 5. Looked at and left equal · 6. Defaults I chose · 7. Traps for the builder · 8. For the design review after the build

## 1. Constants that differ

"Follows X" means the expression stays as it is and becomes a getter because X moved.

**`AppBarMetrics`**

| Constant | Phone | Mac | From |
|---|---|---|---|
| toolbarHeight | 48 | 52 | §5.3 |
| glyphSize | 22 | 18 | §5.3 |
| titleFontSize | 17 | 15 | §5.3 |
| titleFontWeight | w500 | w600 | §5.3 |

**`RowMetrics`**

| Constant | Phone | Mac | From |
|---|---|---|---|
| groupRadius | 14 | 10 | §5.3 |
| groupGap | 18 | 14 | mock, panel groups (Q) |
| singleLineMinHeight | 48 | 36 | §5.3 |
| twoLineMinHeight | 62 | 50 | §5.3 |
| twoLinePadding | h16 v9 | h16 v6 | the sum (B) |
| gap | 14 | 10 | mock `.lr`, `.fr` |
| glyphSize | 22 | 18 | mock list folder glyph |
| chevronSize | 18 | 12 | mock `.ch` |
| titleFontSize | 15 | 13 | §5.3 |
| secondLineFontSize | 13 | 11.5 | §5.3 |
| countFontSize | 14 | 11 | mock `.n` |
| countMinWidth | 26 | 22 | three digits at 11 (I) |
| dividerIndentWithGlyph | 52 | 44 | 16 + 18 + 10 |
| avatarTextInset | 70 | 56 | 16 + 30 + 10 |
| reorderAvatarTextInset | 106 | 72 | 4 + 28 + 30 + 10 |
| reorderGlyphTextInset | 88 | 60 | 4 + 28 + 18 + 10 |
| partnerAvatarRadius | 10 | 7.5 | mock badge, 15 disc |
| shareBadgeHalo | 2 | 1.5 | mock badge ring |
| shareMarkSize | 14 | 10 | mock badge glyph (L) |
| shareRingIconSize | 12 | 9 | follows the smaller ring |

**`FormMetrics`: rows**

| Constant | Phone | Mac | From |
|---|---|---|---|
| rowMinHeight | 48 (= RowMetrics) | 40 | §5.3; own value, stops following |
| twoLineRowMinHeight | 62 | 50 | follows RowMetrics |
| titleRowMinHeight | 56 | 52 | mock title row |
| titleRowVerticalPadding | 8 | 11 | (52 − 30) / 2 |
| titleFieldTopInset | 7 | 5 | centres a ~21 line on a 30 avatar |
| titleFontSize | 20 | 16 | mock |
| rowLeadingSize | 40 | 30 | mock `.av` |
| glyphSize | 22 (= RowMetrics) | 16 | mock `.fr > .i`; own value, stops following |
| subRowInset, dividerIndentGlyph | 52 (= RowMetrics) | 42 | 16 + 16 + 10; own value |
| dividerIndentTitle | 70 | 56 | 16 + 30 + 10 |
| gap | 14 | 10 | follows |
| chevronSize | 18 | 12 | follows |
| labelSize | 15 | 13 | follows |
| captionSize | 13 | 11.5 | follows |
| labelLineHeight | 20 | 17 | 13 × 1.3 (C) |
| captionLineHeight | 18 | 15 | 11.5 × 1.3 (C) |
| searchFieldPadding | v14 | v11.5 | follows, (40 − 17) / 2 |
| rowBusyIndicatorSize | 24 | 16 | the row glyph |
| counterSize | 12 | 11 | §5.3 small text (F) |
| trailingIconSize | 20 | 16 | the row glyph |
| trailingButtonSize | 48 | 28 | mock target, the floor |
| dragHandleSlot | 48 | 28 | follows |
| dragHandleGlyphSize | 24 | 18 | (E) |
| periodNavGlyphSize | 24 | 18 | mock toolbar glyph |

**`FormMetrics`: settings, sheet chrome, blocks**

| Constant | Phone | Mac | From |
|---|---|---|---|
| settingsRowVerticalPadding | 12 | 9 | follows, (50 − 17 − 15) / 2 |
| settingsControlRowPadding | v12 | v9 | follows |
| settingsLeadingWidth | 24 | 16 | mock glyph |
| settingsTitleGap | 16 | 12 | mock Settings gap |
| settingsSubRowInset | 56 | 44 | follows, 16 + 16 + 12 |
| handleStripHeight | 22 | 0 | a panel has no handle |
| headerHeight | 48 | 52 | mock panel header |
| headerTitleSize | 17 | 15 | mock |
| headerActionFontSize | 14 | 13 | §5.3 title size |
| heroValueSize | 40 | 34 | mock chart value (K) |
| heroValueLineHeight | 46 | 42 | mock (K) |
| heroRowMinHeight | 84 | 72 | 12 + 42 + 2 + 15 = 71 (K) |
| descriptionFontSize | 15 | 13 | §5.3 |
| descriptionLineHeight | 22 | 18 | (J) |
| descriptionCellPadding | 13 | 11 | 11 + 18 + 11 = 40 |
| swatchDiameter | 44 | 20 | mock |
| swatchRowTopPadding | 8 | 5 | mock |
| swatchRowBottomPadding | 12 | 6 | mock |

**`FormMetrics`: chips and menus**

| Constant | Phone | Mac | From |
|---|---|---|---|
| chipHeight | 32 | 28 | mock button |
| chipFontSize | 14 | 12 | mock |
| chipTapTarget | 48 | 36 | (D) |
| chipGlyphSize | 18 | 14 | mock |
| chipRowPadding | left 52 | left 42 | follows subRowInset |
| menuRowHeight | 44 | 28 | §5.3 |
| menuIconSize | 20 | 16 | mock `.mi` |
| menuRowGap | 12 | 10 | mock `.mi` |
| menuRowPadding, above and below | 0 | 4 | `macos-notes-spec.md` §8 |
| menuCaptionRowVerticalPadding | 10 | 6 | (H) |
| menuCaptionRowHeight | 66 | 50 | (H), ~ |

**`AppTheme` menu numbers**

| Constant | Phone | Mac | From |
|---|---|---|---|
| menuWidth | 236 | 208 | mock |
| menuItemHeight | 44 | 28 | §5.3 |
| menuIconSize | 20 | 16 | mock |
| menuLabelSize | 15 | 13 | §5.3; also sets the snackbar's text |
| menuTrailingSize | 13 | 11.5 | (G) |
| menuDividerHeight | 13 | 11 | mock, 5 + 1 + 5 |

## 2. The sums

- **Single-line row 36:** title line 19 (13 × the inherited 1.43) against glyph 18, vertical padding 0, so the 36 floor decides.
- **Two-line browser row 50:** 6 + 19 + 2 + 16 + 6 = 49, floor 50.
- **Two-line form row 50:** 6 + 17 + 2 + 15 + 6 = 46, floor 50.
- **Two-line settings row 50:** 9 + 17 + 15 + 9 = 50 exactly.
- **Form row 40:** 6 + 17 + 6 = 29, floor 40. Search row: 11.5 + 17 + 11.5 = 40 exactly (needs trap 1).
- **Title row 52:** 11 + 30 + 11 = 52 exactly.
- **Menu row 28:** line ~15–16, glyph 16, floor 28.
- **Toolbar 52:** title ~19 + subtitle ~15 = 34, inside 52.

## 3. New constants

**`ShellMetrics`** is the name `docs/macos-seam.md` §4.3 already uses. It is Mac-only, so everything in it is plain `const`.

| Group | Constants |
|---|---|
| Sidebar | sidebarWidth 224 · sidebarZoneWidth 240 · sidebarInset 8 · sidebarRadius 10 · sidebarPadding LTRB 8/10/8/8 |
| Sidebar row | sidebarRowHeight 28 · sidebarRowPadding 8 · sidebarRowRadius 6 · sidebarRowGap 8 · sidebarGlyphSize 16 · sidebarChevronSize 12 · sidebarIndent 20 per level · sidebarLabelSize 13 · sidebarCountSize 11 |
| Sidebar section label | sidebarSectionLabelSize 11 · sidebarSectionLabelWeight w600 · sidebarSectionLabelPadding LTRB 8/12/8/4 |
| Columns and window | listWidth 300 · dayColumnWidth 320 · columnHairline 1 · foldWidth 1000 · windowMinWidth 700 · windowMinHeight 480 · contentMaxWidth 640 |
| Flat list rows | listInset 8 · listRowInset 10 · listRowRadius 8 |
| Toolbar | toolbarButtonSize 28 · toolbarButtonRadius 6 · toolbarListPadding start 18, end 8 · toolbarDetailPadding start 22, end 12 · toolbarListGap 2 · toolbarDetailGap 4 · toolbarSubtitleSize 11 |
| Toolbar search | searchFieldWidth 200 · searchFieldHeight 28 · searchFieldGlyph 14 |
| Panel | panelWidth 480 · panelRadius 16 · panelTop 56 · panelWindowMargin 80 (max height = window − 80) |
| Settings panel | settingsPanelWidth 760 · settingsPanelHeight 560 · settingsColumnWidth 220 |
| Popover (extra, from the mock) | popoverWidth 320 · popoverRadius 14 · popoverHeaderHeight 40 |

**`FormMetrics`**: three new getters that existing primitives read. The phone value is today's look.

| Constant | Phone | Mac | Why |
|---|---|---|---|
| headerGlyphSize | 24 | 18 | the sheet header's ✕ |
| trailingButtonInset | 0 | 6 | lines a 16 glyph up with the 12 edge the chevrons use (O) |
| switchScale | 1.0 | 0.75 | track 39 × 24, box 45 × 30 (P) |

## 4. Floors

- **Text, 10 pt:** the smallest in these classes is 11 (section labels, path lane, counts, counters). The mock's own smallest is 10.5 (holiday line, year axis), in other classes.
- **Targets held at exactly 28:** trailingButtonSize, dragHandleSlot, the period-nav slot and swatch target that read it, menuRowHeight, menuItemHeight, toolbarButtonSize, sidebarRowHeight, searchFieldHeight.
- **Chip:** a 28 body in a 36 target.
- **At risk:** the scaled switch's box is 30 high, so it passes. A toolbar `IconButton` left on Material's default is 40 or 48, not 28 (trap 7).

## 5. Looked at and left equal

- **AppBarMetrics:** largeTitle*, eyebrow*, saveStatus*, actionMaxTextScale, activityBar*.
- **RowMetrics:** groupInset, dividerIndentPlain, sectionLabel*, singleLinePadding, lineGap, drawer*, reorderHandleLead, compactLeadingTextScale, labelDotSize, labelStripe*, shareMarkGap, partnerFaceInline*, sharedLine*, pathLaneFontSize, bottomBar*, dividerThickness, settings*Share, sliderReadingTemplatesMax, emptyState*, launchSlotTopShare.
- **FormMetrics, sheet:** sheetRadius and sheetHeightFactor (the panel presenter replaces them), sheetDismiss*, sheetSnapBackDuration, handleWidth, handleHeight, headerActionPadding, headerActionInset, headerActionMaxShare, headerStackedTitleBottomPadding, headerCaptionBottomPadding, bodyTop, bodyBottom.
- **FormMetrics, rows:** titleLineHeight, titleCounterTopInset, stepper*, pair*, rowEndPadding, rowCaptionBottomPadding, fieldScrollPadding, settingsRowPadding, settingsCompactRowVerticalPadding, settingsControlGap, settingsButton*, settingsValue*, settingsSearchPadding, settingsFoldDuration, valueDotSize, reorderHint*, swatchSpacing, descriptionCaptionBottomPadding, groupCaptionPadding, dividerIndentPlain, statusLineFactor, meter*, shareOutlineWidth, rowBusyIndicatorStroke.
- **FormMetrics, rest:** chipRadius, chipPadding, chipGlyphGap, chipBesideLabelMinEms, chipSpacing, menuRadius, menuPadding, menuWidth, menuMaxWidth, menuWidthStep, menuTransition, menuMarkerMaxScale, picker*, buttonGlyphSize, dialog*, periodNavTitlePadding, periodNavPadding, miniGrid*, scrubber*, rangeSummaryPadding, yearViewBottomGap, datePicker*, pickFlash*, the opacities, every line-count cap.
- **AppTheme:** menuVerticalPadding, menuElevation, menuMaxWidth.

## 6. Defaults I chose

| | Value | Reason | Otherwise |
|---|---|---|---|
| A | groupInset stays 16 | the mock's panel side is 16; 263 uses would lose `const` | 12, the mock's inner row inset |
| B | twoLinePadding v6 | browser rows inherit a 1.43 line height | 8, giving 53 |
| C | label and caption lines 17 / 15 | the mock's 1.3 | 18 / 16 |
| D | chipTapTarget 36 | wrapped chip runs keep 8 pt between bodies | 28, runs touch |
| E | dragHandleGlyphSize 18 | matches the list glyph | 16 |
| F | counterSize 11 | stays under the 11.5 caption | 12 |
| G | menuTrailingSize 11.5 | it is a second-line role | 13 |
| H | captioned menu item 6 / 50 | same floor as a two-line row | 10 / 58 |
| I | countMinWidth 22 | three digits at 11 | 26 |
| J | description line 18 | whole numbers that sum to 40 | 17 with padding 11.5 |
| K | hero row 34 / 42 / 72 | follows the chart's value | 40 / 46 / 84 |
| L | shareMarkSize 10 everywhere | one constant serves badge and bare sign | 12 for the bare sign, a new constant |
| M | FormMetrics.menuWidth stays 220 | 57 uses for 12 pt | 208 |
| N | bodyTop / bodyBottom stay 8 / 24 | 74 and 65 uses | 0 / 16, as the mock |
| O | trailingButtonInset 6 | aligns with the chevrons | 0 |
| P | switchScale 0.75 | closest to the mock's 40 × 24 | 1.0, two-line switch rows become 52 |
| Q | groupGap 14 | panels are the common case | 18 as the mock's Report, 10 as its lists |
| R | foldWidth 1000 | §5.1 says "about 1000" | any nearby number |
| S | title rows with an avatar stay 52 | drawn so in the mock | 50, the two-line height |

## 7. Traps for the builder

Each fix leaves the phone unchanged.

1. **Literal `20 /` line heights** must read `FormMetrics.labelLineHeight`: `event_repeat_sheet.dart:570`, `search_row.dart:45`, `row_pieces.dart:122`, `chips.dart:295`, `choice_rows.dart:129, 283, 406`. Otherwise a search row is 43.
2. **`settings_section_list.dart:296`** must read `FormMetrics.rowMinHeight`, or one-line settings rows are 36. Line 474 (section header) keeps `singleLineMinHeight`.
3. **`Switch`** keeps a 40 pt box even with macOS's shrink-wrapped target, so a two-line switch row is 40 + 12 = 52. Apply `switchScale` to the laid-out box, not only the paint.
4. **`FormCheckRow`'s checkbox** is explicitly padded to 48. Wrap it in a square of `trailingButtonSize`.
5. **`EventAvatar`** has its own `radius = 20` and `iconSize = 24`. The radius must read `rowLeadingSize / 2`; the glyph must be 16 on the Mac.
6. **`FormSheetHeader`'s ✕** uses the default 24 glyph at left 4. On the Mac: `headerGlyphSize`, a 28 button, inset 10, gap 8. Its literal w500 title should read `AppBarMetrics.titleFontWeight`.
7. **Toolbar `IconButton`s** need explicit constraints of `toolbarButtonSize`. I did not confirm which Material defaults file is live; both are larger than 28.
8. **Settings leading icons** take `ListTile`'s 24. The kit needs an `IconTheme` at `settingsLeadingWidth`.
9. **Flat list rows** in the 300 column sit at 8 + 10 in the mock, while `ContentRowShell` uses `groupInset`. They take `listInset` and `listRowInset`.
10. **A glyph-picker row with a caption** composes to 65 where the mock draws 48–50. That is structure; no number here fixes it.
11. **Const defaults and derived consts that break** when their source becomes a getter:
    - `settings_section_list.dart:323, 333, 485, 814, 815, 1086`
    - `form_rows/`: `choice_rows.dart:65`, `action_row.dart:36`, `title_rows.dart:307`, `row_pieces.dart:431`, `chips.dart:44`, `meter_and_stepper_rows.dart:764`
    - bars, menus, pickers: `selection_app_bar.dart:31`, `folder_sliver_app_bar.dart:163`, `sheet_header.dart:284`, `form_menu_item.dart:65`, `calendar_header_menus.dart:426`, `color_swatch_picker.dart:473, 476`, `agenda_period_nav.dart:42`
    - pages and calendar: `calendar_overview_page/chrome.dart:6`, `alerts_page.dart:1454`, `day_timeline_view.dart:533`, `description_views.dart:89`, `event_category_suggestion_row.dart:45, 81`, `calendar_check_detail_page.dart:49`, `calendar_guide_rows.dart:10`
    - charts and report: `series_plot_geometry.dart:348, 505, 587`, `report_totals_card.dart:156, 162`, `report_category_group.dart:485`, `GuideMetrics.hubTitleFontSize`
    - This list comes from grep and reading. `dart analyze lib` after the change is the authority. It also flags every `const` widget reading a moved constant, such as the `const BoxConstraints(minHeight: RowMetrics.twoLineMinHeight)` sites.

**Outside these four classes**, for their own workstreams: `ChartMetrics` (plot 200 → 260), `ReportMetrics` (tile figure 28 → 22), `CalendarCheckMetrics` (rows 60 / 56), `MarkdownBarMetrics` (button 48 → 28, bar 36). The label strip and search-scope strip hold their own literals.

## 8. For the design review after the build

- **Measure at scale 1.0, light and dark:** the six heights in section 2, plus switch, check, search and description rows, the panel header, a captioned menu item, and a wrapped chip run.
- **Repeat at 1.3 and 2.0, and in German.** Every height here is a floor, so rows should grow. The toolbar title with a subtitle is the tightest: 34 in 52 reaches 52 at about 1.5.
- **Check the phone goldens are unchanged.** That proves the phone's values did not move.

## 9. As built (S6, `454c6099`)

What the build changed from the sections above, and what it left to others. Each deviation is reversible.

- **Two getters more than §3 names:** `FormMetrics.headerLeadingInset` 4 → 10 and `headerLeadingGap` 4 → 8, the numbers of trap 6.
- **Trap 7 is one Mac-only `iconButtonTheme`** (28, shrink-wrapped, standard density), not constraints per toolbar. It reaches the period nav and the sheet's ✕ as well; an icon button with constraints or a style of its own is outside it. The settings kit pins `VisualDensity.standard` on the Mac for the same reason: the platform's compact default takes 4 to 8 off.
- **`listInset` and `listRowInset` exist and nothing reads them:** `ContentRowShell` also draws the cards of full-width pages, so they belong with the 300 column (W2).
- **A default that moved is resolved inside**, through a nullable parameter (the rows, `SeriesPlotGeometry`'s factories); `FormMenuChoiceItem` only lost its `const`.
- **Traps 9 and 10 stand:** a captioned picker row and a picker row with a switch are 65. Structure, not a number.
- **A tighter icon button reads `FormMetrics.compactButtonDensity`** (`26e69066`): compact on the phone, standard on the Mac, where a button's own compact density would win over the theme's and take 8 off its 28.
- **Left to their surfaces:** the `SwitchListTile`s of the settings kit and the raw `Switch`es in `alerts_page`, `calendar_report_settings_page`, `shortcut_editor_page` and `markdown_settings_page` are unscaled; `FolderSliverAppBar`'s `expandedHeightNested` 116 and `expandedHeightRoot` 102 are literals that hold the phone's 48, and its menu gap is a literal 12; `toolbarButtonRadius` is not applied, so an icon button keeps the round highlight; `calendar_bottom_panel.dart`'s `expandExtent` still reserves 40 for the expand button, which is 28 on the Mac, so the mode bar's labels turn to icons 12 early (W4).
- **For §8's review, beyond its list:** the heights were asserted in the box font; a captioned menu item drew at 40 against the estimate of 50. A trailing button outside the form primitives gets no `trailingButtonInset`, so its glyph sits 6 from the edge where a chevron sits 12 (`charts_page.dart:595`, `calendar_categories_page/rows.dart:158`, `guide_share_rows.dart:270`, `settings_search_field.dart:150`, `event_read_rows.dart:355`, `event_editor_sheet/description_views.dart:271, 282`).
