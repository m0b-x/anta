import 'dart:io';

import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/chart_metrics.dart';
import 'package:anta/constants/editor_settings_metrics.dart';
import 'package:anta/constants/guide_metrics.dart';
import 'package:anta/constants/markdown_bar_metrics.dart';
import 'package:anta/constants/note_search_metrics.dart';
import 'package:anta/constants/picker_metrics.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/core/mac_layout.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/utils/settings_search.dart';
import 'package:anta/widgets/agenda_period_nav.dart';
import 'package:anta/widgets/color_swatch_picker.dart';
import 'package:anta/widgets/event_avatar.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/settings_section_list.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../support/mac_layout_variant.dart';

typedef _Size = (
  String name,
  Object? Function() read,
  Object? phone,
  Object? mac,
);

EdgeInsets _pad(double horizontal, double vertical) =>
    EdgeInsets.symmetric(horizontal: horizontal, vertical: vertical);

/// Every size whose Mac value differs (`docs/macos-seam-sizes.md` §1 and the
/// `FormMetrics` half of §3), with the values the widgets derive from them.
final List<_Size> _sizes = [
  (
    'AppBarMetrics.toolbarHeight',
    () => AppBarMetrics.toolbarHeight,
    48.0,
    52.0,
  ),
  ('AppBarMetrics.glyphSize', () => AppBarMetrics.glyphSize, 22.0, 18.0),
  (
    'AppBarMetrics.titleFontSize',
    () => AppBarMetrics.titleFontSize,
    17.0,
    15.0,
  ),
  (
    'AppBarMetrics.titleFontWeight',
    () => AppBarMetrics.titleFontWeight,
    FontWeight.w500,
    FontWeight.w600,
  ),
  ('RowMetrics.groupRadius', () => RowMetrics.groupRadius, 14.0, 10.0),
  ('RowMetrics.groupGap', () => RowMetrics.groupGap, 18.0, 14.0),
  (
    'RowMetrics.singleLineMinHeight',
    () => RowMetrics.singleLineMinHeight,
    48.0,
    36.0,
  ),
  (
    'RowMetrics.twoLineMinHeight',
    () => RowMetrics.twoLineMinHeight,
    62.0,
    50.0,
  ),
  (
    'RowMetrics.twoLinePadding',
    () => RowMetrics.twoLinePadding,
    _pad(16, 9),
    _pad(16, 6),
  ),
  ('RowMetrics.gap', () => RowMetrics.gap, 14.0, 10.0),
  ('RowMetrics.glyphSize', () => RowMetrics.glyphSize, 22.0, 18.0),
  ('RowMetrics.chevronSize', () => RowMetrics.chevronSize, 18.0, 12.0),
  ('RowMetrics.titleFontSize', () => RowMetrics.titleFontSize, 15.0, 13.0),
  (
    'RowMetrics.secondLineFontSize',
    () => RowMetrics.secondLineFontSize,
    13.0,
    11.5,
  ),
  ('RowMetrics.countFontSize', () => RowMetrics.countFontSize, 14.0, 11.0),
  ('RowMetrics.countMinWidth', () => RowMetrics.countMinWidth, 26.0, 22.0),
  (
    'RowMetrics.dividerIndentWithGlyph',
    () => RowMetrics.dividerIndentWithGlyph,
    52.0,
    44.0,
  ),
  ('RowMetrics.avatarTextInset', () => RowMetrics.avatarTextInset, 70.0, 56.0),
  (
    'RowMetrics.reorderAvatarTextInset',
    () => RowMetrics.reorderAvatarTextInset,
    106.0,
    72.0,
  ),
  (
    'RowMetrics.reorderGlyphTextInset',
    () => RowMetrics.reorderGlyphTextInset,
    88.0,
    60.0,
  ),
  (
    'RowMetrics.partnerAvatarRadius',
    () => RowMetrics.partnerAvatarRadius,
    10.0,
    7.5,
  ),
  ('RowMetrics.shareBadgeHalo', () => RowMetrics.shareBadgeHalo, 2.0, 1.5),
  ('RowMetrics.shareMarkSize', () => RowMetrics.shareMarkSize, 14.0, 10.0),
  (
    'RowMetrics.shareRingIconSize',
    () => RowMetrics.shareRingIconSize,
    12.0,
    9.0,
  ),
  ('FormMetrics.rowMinHeight', () => FormMetrics.rowMinHeight, 48.0, 40.0),
  (
    'FormMetrics.twoLineRowMinHeight',
    () => FormMetrics.twoLineRowMinHeight,
    62.0,
    50.0,
  ),
  (
    'FormMetrics.titleRowMinHeight',
    () => FormMetrics.titleRowMinHeight,
    56.0,
    52.0,
  ),
  (
    'FormMetrics.titleRowVerticalPadding',
    () => FormMetrics.titleRowVerticalPadding,
    8.0,
    11.0,
  ),
  (
    'FormMetrics.titleFieldTopInset',
    () => FormMetrics.titleFieldTopInset,
    7.0,
    5.0,
  ),
  ('FormMetrics.titleFontSize', () => FormMetrics.titleFontSize, 20.0, 16.0),
  ('FormMetrics.rowLeadingSize', () => FormMetrics.rowLeadingSize, 40.0, 30.0),
  ('FormMetrics.glyphSize', () => FormMetrics.glyphSize, 22.0, 16.0),
  ('FormMetrics.subRowInset', () => FormMetrics.subRowInset, 52.0, 42.0),
  (
    'FormMetrics.dividerIndentGlyph',
    () => FormMetrics.dividerIndentGlyph,
    52.0,
    42.0,
  ),
  (
    'FormMetrics.dividerIndentTitle',
    () => FormMetrics.dividerIndentTitle,
    70.0,
    56.0,
  ),
  ('FormMetrics.gap', () => FormMetrics.gap, 14.0, 10.0),
  ('FormMetrics.chevronSize', () => FormMetrics.chevronSize, 18.0, 12.0),
  ('FormMetrics.labelSize', () => FormMetrics.labelSize, 15.0, 13.0),
  ('FormMetrics.captionSize', () => FormMetrics.captionSize, 13.0, 11.5),
  (
    'FormMetrics.labelLineHeight',
    () => FormMetrics.labelLineHeight,
    20.0,
    17.0,
  ),
  (
    'FormMetrics.captionLineHeight',
    () => FormMetrics.captionLineHeight,
    18.0,
    15.0,
  ),
  (
    'FormMetrics.searchFieldPadding',
    () => FormMetrics.searchFieldPadding,
    _pad(0, 14),
    _pad(0, 11.5),
  ),
  (
    'FormMetrics.rowBusyIndicatorSize',
    () => FormMetrics.rowBusyIndicatorSize,
    24.0,
    16.0,
  ),
  ('FormMetrics.counterSize', () => FormMetrics.counterSize, 12.0, 11.0),
  (
    'FormMetrics.trailingIconSize',
    () => FormMetrics.trailingIconSize,
    20.0,
    16.0,
  ),
  (
    'FormMetrics.trailingButtonSize',
    () => FormMetrics.trailingButtonSize,
    48.0,
    28.0,
  ),
  (
    'FormMetrics.compactButtonDensity',
    () => FormMetrics.compactButtonDensity,
    VisualDensity.compact,
    VisualDensity.standard,
  ),
  ('FormMetrics.dragHandleSlot', () => FormMetrics.dragHandleSlot, 48.0, 28.0),
  (
    'FormMetrics.dragHandleGlyphSize',
    () => FormMetrics.dragHandleGlyphSize,
    24.0,
    18.0,
  ),
  (
    'FormMetrics.periodNavGlyphSize',
    () => FormMetrics.periodNavGlyphSize,
    24.0,
    18.0,
  ),
  (
    'FormMetrics.settingsRowVerticalPadding',
    () => FormMetrics.settingsRowVerticalPadding,
    12.0,
    9.0,
  ),
  (
    'FormMetrics.settingsControlRowPadding, above and below',
    () => FormMetrics.settingsControlRowPadding.vertical,
    24.0,
    18.0,
  ),
  (
    'FormMetrics.settingsListPadding',
    () => FormMetrics.settingsListPadding,
    const EdgeInsets.all(16),
    const EdgeInsets.fromLTRB(16, 0, 16, 16),
  ),
  (
    'FormMetrics.settingsChoiceLabelSize',
    () => FormMetrics.settingsChoiceLabelSize,
    14.0,
    12.0,
  ),
  (
    'FormMetrics.settingsChoicePadding',
    () => FormMetrics.settingsChoicePadding,
    12.0,
    10.0,
  ),
  (
    'FormMetrics.settingsChoiceVerticalPadding',
    () => FormMetrics.settingsChoiceVerticalPadding,
    0.0,
    5.0,
  ),
  (
    'FormMetrics.settingsChoiceGlyphSize',
    () => FormMetrics.settingsChoiceGlyphSize,
    18.0,
    14.0,
  ),
  (
    'FormMetrics.settingsChoiceGlyphGap',
    () => FormMetrics.settingsChoiceGlyphGap,
    8.0,
    6.0,
  ),
  (
    'FormMetrics.settingsChoiceDensity',
    () => FormMetrics.settingsChoiceDensity,
    VisualDensity.standard,
    const VisualDensity(vertical: -3),
  ),
  (
    'FormMetrics.settingsSliderWidth',
    () => FormMetrics.settingsSliderWidth,
    double.infinity,
    200.0,
  ),
  (
    'FormMetrics.settingsSliderThumbRadius',
    () => FormMetrics.settingsSliderThumbRadius,
    10.0,
    8.0,
  ),
  (
    'FormMetrics.settingsSliderOverlayRadius',
    () => FormMetrics.settingsSliderOverlayRadius,
    24.0,
    14.0,
  ),
  (
    'FormMetrics.settingsSliderHeight',
    () => FormMetrics.settingsSliderHeight,
    48.0,
    28.0,
  ),
  (
    'FormMetrics.switchTrackMargin',
    () => FormMetrics.switchTrackMargin,
    4.0,
    3.0,
  ),
  (
    'RowMetrics.sectionLabelTopPadding',
    () => RowMetrics.sectionLabelTopPadding,
    0.0,
    14.0,
  ),
  (
    'RowMetrics.sectionChevronSize',
    () => RowMetrics.sectionChevronSize,
    22.0,
    16.0,
  ),
  (
    'FormMetrics.settingsLeadingWidth',
    () => FormMetrics.settingsLeadingWidth,
    24.0,
    16.0,
  ),
  (
    'FormMetrics.settingsTitleGap',
    () => FormMetrics.settingsTitleGap,
    16.0,
    12.0,
  ),
  (
    'FormMetrics.settingsSubRowInset',
    () => FormMetrics.settingsSubRowInset,
    56.0,
    44.0,
  ),
  (
    'FormMetrics.handleStripHeight',
    () => FormMetrics.handleStripHeight,
    22.0,
    0.0,
  ),
  ('FormMetrics.headerHeight', () => FormMetrics.headerHeight, 48.0, 52.0),
  (
    'FormMetrics.headerTitleSize',
    () => FormMetrics.headerTitleSize,
    17.0,
    15.0,
  ),
  (
    'FormMetrics.headerActionFontSize',
    () => FormMetrics.headerActionFontSize,
    14.0,
    13.0,
  ),
  ('FormMetrics.heroValueSize', () => FormMetrics.heroValueSize, 40.0, 34.0),
  (
    'FormMetrics.heroValueLineHeight',
    () => FormMetrics.heroValueLineHeight,
    46.0,
    42.0,
  ),
  (
    'FormMetrics.heroRowMinHeight',
    () => FormMetrics.heroRowMinHeight,
    84.0,
    72.0,
  ),
  (
    'FormMetrics.descriptionFontSize',
    () => FormMetrics.descriptionFontSize,
    15.0,
    13.0,
  ),
  (
    'FormMetrics.descriptionLineHeight',
    () => FormMetrics.descriptionLineHeight,
    22.0,
    18.0,
  ),
  (
    'FormMetrics.descriptionCellPadding',
    () => FormMetrics.descriptionCellPadding,
    13.0,
    11.0,
  ),
  (
    'FormMetrics.descriptionActionTop',
    () => FormMetrics.descriptionActionTop,
    0.0,
    6.0,
  ),
  ('FormMetrics.swatchDiameter', () => FormMetrics.swatchDiameter, 44.0, 20.0),
  (
    'FormMetrics.swatchRowTopPadding',
    () => FormMetrics.swatchRowTopPadding,
    8.0,
    5.0,
  ),
  (
    'FormMetrics.swatchRowBottomPadding',
    () => FormMetrics.swatchRowBottomPadding,
    12.0,
    6.0,
  ),
  ('FormMetrics.chipHeight', () => FormMetrics.chipHeight, 32.0, 28.0),
  ('FormMetrics.chipFontSize', () => FormMetrics.chipFontSize, 14.0, 12.0),
  ('FormMetrics.chipTapTarget', () => FormMetrics.chipTapTarget, 48.0, 36.0),
  ('FormMetrics.chipGlyphSize', () => FormMetrics.chipGlyphSize, 18.0, 14.0),
  (
    'FormMetrics.chipRowPadding',
    () => FormMetrics.chipRowPadding,
    const EdgeInsets.fromLTRB(52, 8, 12, 12),
    const EdgeInsets.fromLTRB(42, 8, 12, 12),
  ),
  ('FormMetrics.menuRowHeight', () => FormMetrics.menuRowHeight, 44.0, 28.0),
  ('FormMetrics.menuIconSize', () => FormMetrics.menuIconSize, 20.0, 16.0),
  ('FormMetrics.menuRowGap', () => FormMetrics.menuRowGap, 12.0, 10.0),
  (
    'FormMetrics.menuRowPadding, above and below',
    () => FormMetrics.menuRowPadding.vertical,
    0.0,
    8.0,
  ),
  (
    'FormMetrics.menuCaptionRowVerticalPadding',
    () => FormMetrics.menuCaptionRowVerticalPadding,
    10.0,
    6.0,
  ),
  (
    'FormMetrics.menuCaptionRowHeight',
    () => FormMetrics.menuCaptionRowHeight,
    66.0,
    50.0,
  ),
  (
    'FormMetrics.headerGlyphSize',
    () => FormMetrics.headerGlyphSize,
    24.0,
    18.0,
  ),
  (
    'FormMetrics.headerLeadingInset',
    () => FormMetrics.headerLeadingInset,
    4.0,
    10.0,
  ),
  (
    'FormMetrics.headerLeadingGap',
    () => FormMetrics.headerLeadingGap,
    4.0,
    8.0,
  ),
  (
    'FormMetrics.trailingButtonInset',
    () => FormMetrics.trailingButtonInset,
    0.0,
    6.0,
  ),
  ('FormMetrics.switchScale', () => FormMetrics.switchScale, 1.0, 0.75),
  ('AppTheme.menuWidth', () => AppTheme.menuWidth, 236.0, 208.0),
  ('AppTheme.menuItemHeight', () => AppTheme.menuItemHeight, 44.0, 28.0),
  ('AppTheme.menuIconSize', () => AppTheme.menuIconSize, 20.0, 16.0),
  ('AppTheme.menuLabelSize', () => AppTheme.menuLabelSize, 15.0, 13.0),
  ('AppTheme.menuTrailingSize', () => AppTheme.menuTrailingSize, 13.0, 11.5),
  ('AppTheme.menuDividerHeight', () => AppTheme.menuDividerHeight, 13.0, 11.0),
  ('GuideMetrics.cardTopInset', () => GuideMetrics.cardTopInset, 0.0, 12.0),
  ('GuideMetrics.headingInset', () => GuideMetrics.headingInset, 16.0, 4.0),
  (
    'GuideMetrics.hubRowPadding',
    () => GuideMetrics.hubRowPadding,
    const EdgeInsetsDirectional.only(start: 16, end: 24),
    const EdgeInsetsDirectional.only(start: 16, end: 12),
  ),
  ('GuideMetrics.hubGlyphSize', () => GuideMetrics.hubGlyphSize, 24.0, 18.0),
  (
    'GuideMetrics.hubChevronSize',
    () => GuideMetrics.hubChevronSize,
    24.0,
    16.0,
  ),
  (
    'GuideMetrics.hubTitleFontSize',
    () => GuideMetrics.hubTitleFontSize,
    15.0,
    13.0,
  ),
  ('EventAvatar.radius', () => EventAvatar.radius, 20.0, 15.0),
  ('EventAvatar.iconSize', () => EventAvatar.iconSize, 24.0, 16.0),
  ('ColorSwatchDot.diameter', () => ColorSwatchDot.diameter, 44.0, 20.0),
  ('ColorSwatchDot.tapTarget', () => ColorSwatchDot.tapTarget, 48.0, 28.0),
  ('AgendaPeriodNav.slot', () => AgendaPeriodNav.slot, 48.0, 28.0),
  // The find bar's (`docs/macos-editor-spec.md` §4).
  (
    'NoteSearchMetrics.barHeight',
    () => NoteSearchMetrics.barHeight,
    48.0,
    36.0,
  ),
  (
    'NoteSearchMetrics.fieldHeight',
    () => NoteSearchMetrics.fieldHeight,
    40.0,
    28.0,
  ),
  (
    'NoteSearchMetrics.fieldRadius',
    () => NoteSearchMetrics.fieldRadius,
    20.0,
    14.0,
  ),
  (
    'NoteSearchMetrics.fieldMaxWidth',
    () => NoteSearchMetrics.fieldMaxWidth,
    double.infinity,
    320.0,
  ),
  (
    'NoteSearchMetrics.queryFontSize',
    () => NoteSearchMetrics.queryFontSize,
    15.0,
    13.0,
  ),
  (
    'NoteSearchMetrics.counterFontSize',
    () => NoteSearchMetrics.counterFontSize,
    12.0,
    11.0,
  ),
  ('NoteSearchMetrics.iconSize', () => NoteSearchMetrics.iconSize, 20.0, 18.0),
  (
    'NoteSearchMetrics.touchTarget',
    () => NoteSearchMetrics.touchTarget,
    44.0,
    28.0,
  ),
  (
    'NoteSearchMetrics.iconButtonWidth',
    () => NoteSearchMetrics.iconButtonWidth,
    40.0,
    28.0,
  ),
  (
    'NoteSearchMetrics.optionsDotSize',
    () => NoteSearchMetrics.optionsDotSize,
    8.0,
    6.0,
  ),
  (
    'NoteSearchMetrics.iconButtonWidthCompact',
    () => NoteSearchMetrics.iconButtonWidthCompact,
    36.0,
    28.0,
  ),
  // The markdown bar's (`docs/macos-editor-spec.md` §3).
  (
    'AppTheme.editorBarVerticalPadding',
    () => AppTheme.editorBarVerticalPadding,
    3.0,
    4.0,
  ),
  (
    'MarkdownBarMetrics.buttonSize',
    () => MarkdownBarMetrics.buttonSize,
    48.0,
    28.0,
  ),
  ('MarkdownBar.rowHeight', () => MarkdownBar.rowHeight, 48.0, 28.0),
  (
    'MarkdownBarMetrics.buttonGap',
    () => MarkdownBarMetrics.buttonGap,
    0.0,
    2.0,
  ),
  (
    'MarkdownBarMetrics.glyphSize',
    () => MarkdownBarMetrics.glyphSize,
    24.0,
    18.0,
  ),
  (
    'MarkdownBarMetrics.letterGlyphSize',
    () => MarkdownBarMetrics.letterGlyphSize,
    20.0,
    15.0,
  ),
  (
    'MarkdownBarMetrics.sidePadding',
    () => MarkdownBarMetrics.sidePadding,
    12.0,
    16.0,
  ),
  (
    'MarkdownBarMetrics.verticalPadding',
    () => MarkdownBarMetrics.verticalPadding,
    3.0,
    4.0,
  ),
  (
    'MarkdownBarMetrics.dividerHeight',
    () => MarkdownBarMetrics.dividerHeight,
    24.0,
    16.0,
  ),
  (
    'MarkdownBarMetrics.dividerGap',
    () => MarkdownBarMetrics.dividerGap,
    4.0,
    6.0,
  ),
  (
    'MarkdownBarMetrics.singleRowDividerGap',
    () => MarkdownBarMetrics.singleRowDividerGap,
    8.0,
    6.0,
  ),
  (
    'MarkdownBarMetrics.edgeFadeExtent',
    () => MarkdownBarMetrics.edgeFadeExtent,
    24.0,
    28.0,
  ),
  (
    'MarkdownBarMetrics.reorderChipMinHeight',
    () => MarkdownBarMetrics.reorderChipMinHeight,
    48.0,
    28.0,
  ),
  (
    'MarkdownBarMetrics.reorderChipLetterHeight',
    () => MarkdownBarMetrics.reorderChipLetterHeight,
    null,
    1.0,
  ),
  (
    'MarkdownBarMetrics.suggestionPillMinHeight',
    () => MarkdownBarMetrics.suggestionPillMinHeight,
    40.0,
    28.0,
  ),
  (
    'MarkdownBarMetrics.suggestionPillPadding',
    () => MarkdownBarMetrics.suggestionPillPadding,
    16.0,
    12.0,
  ),
  (
    'MarkdownBarMetrics.suggestionPillVerticalPadding',
    () => MarkdownBarMetrics.suggestionPillVerticalPadding,
    4.0,
    2.0,
  ),
  (
    'MarkdownBarMetrics.suggestionFontSize',
    () => MarkdownBarMetrics.suggestionFontSize,
    14.0,
    13.0,
  ),
  (
    'MarkdownBarMetrics.suggestionScopeGlyphSize',
    () => MarkdownBarMetrics.suggestionScopeGlyphSize,
    20.0,
    16.0,
  ),
  (
    'MarkdownBarMetrics.suggestionMaxTextScale',
    () => MarkdownBarMetrics.suggestionMaxTextScale,
    1.4,
    1.5,
  ),
  // The small windows' (`docs/macos-calendar-forms-spec.md` §2, §6, §7). The
  // time pad's phone values are the numbers `time_pad_sheet.dart` has in place.
  ('FormMetrics.bodyBottom', () => FormMetrics.bodyBottom, 24.0, 16.0),
  (
    'FormMetrics.headerActionHeight',
    () => FormMetrics.headerActionHeight,
    48.0,
    28.0,
  ),
  (
    'FormMetrics.headerActionFontWeight',
    () => FormMetrics.headerActionFontWeight,
    FontWeight.w500,
    FontWeight.w600,
  ),
  (
    'FormMetrics.weekdayCellHeight',
    () => FormMetrics.weekdayCellHeight,
    64.0,
    40.0,
  ),
  (
    'FormMetrics.weekdayCircleSize',
    () => FormMetrics.weekdayCircleSize,
    40.0,
    28.0,
  ),
  (
    'FormMetrics.weekdayLetterSize',
    () => FormMetrics.weekdayLetterSize,
    15.0,
    12.0,
  ),
  (
    'PickerMetrics.timePartSize',
    () => PickerMetrics.timePartSize,
    const Size(100, 84),
    const Size(72, 52),
  ),
  ('PickerMetrics.timePartRadius', () => PickerMetrics.timePartRadius, 16, 10),
  ('PickerMetrics.timeDigitSize', () => PickerMetrics.timeDigitSize, 45, 30),
  (
    'PickerMetrics.timeCaretSize',
    () => PickerMetrics.timeCaretSize,
    const Size(3, 44),
    const Size(2, 28),
  ),
  ('PickerMetrics.timeKeyGap', () => PickerMetrics.timeKeyGap, 8, 6),
  ('PickerMetrics.timeKeyRadius', () => PickerMetrics.timeKeyRadius, 16, 10),
  (
    'PickerMetrics.timeKeyMaxTextScale',
    () => PickerMetrics.timeKeyMaxTextScale,
    1.4,
    1.34,
  ),
  // `docs/macos-counters-charts-spec.md` §3.
  ('ChartMetrics.plotHeight', () => ChartMetrics.plotHeight, 200, 260),
  (
    'ChartMetrics.readoutValueHeight',
    () => ChartMetrics.readoutValueHeight,
    48,
    42,
  ),
  (
    'EditorSettingsMetrics.sectionTitleSize',
    () => EditorSettingsMetrics.sectionTitleSize,
    17.0,
    13.0,
  ),
  (
    'EditorSettingsMetrics.sectionGlyphSize',
    () => EditorSettingsMetrics.sectionGlyphSize,
    26.0,
    18.0,
  ),
  (
    'EditorSettingsMetrics.sectionLineMinHeight',
    () => EditorSettingsMetrics.sectionLineMinHeight,
    0.0,
    28.0,
  ),
  (
    'EditorSettingsMetrics.subsectionTitleSize',
    () => EditorSettingsMetrics.subsectionTitleSize,
    14.0,
    13.0,
  ),
  (
    'EditorSettingsMetrics.rowTextSize',
    () => EditorSettingsMetrics.rowTextSize,
    14.0,
    13.0,
  ),
  (
    'EditorSettingsMetrics.countSize',
    () => EditorSettingsMetrics.countSize,
    16.0,
    13.0,
  ),
  (
    'EditorSettingsMetrics.captionSize',
    () => EditorSettingsMetrics.captionSize,
    12.0,
    11.5,
  ),
  (
    'EditorSettingsMetrics.controlCaptionSize',
    () => EditorSettingsMetrics.controlCaptionSize,
    11.0,
    11.5,
  ),
  (
    'EditorSettingsMetrics.glyphSize',
    () => EditorSettingsMetrics.glyphSize,
    24.0,
    18.0,
  ),
  (
    'EditorSettingsMetrics.buttonGlyphSize',
    () => EditorSettingsMetrics.buttonGlyphSize,
    20.0,
    18.0,
  ),
  (
    'EditorSettingsMetrics.shortcutGlyphSize',
    () => EditorSettingsMetrics.shortcutGlyphSize,
    32.0,
    18.0,
  ),
  (
    'EditorSettingsMetrics.shortcutGlyphPadding',
    () => EditorSettingsMetrics.shortcutGlyphPadding,
    16.0,
    12.0,
  ),
  (
    'EditorSettingsMetrics.cardMinHeight',
    () => EditorSettingsMetrics.cardMinHeight,
    null,
    44.0,
  ),
  (
    'EditorSettingsMetrics.cardVerticalPadding',
    () => EditorSettingsMetrics.cardVerticalPadding,
    null,
    6.0,
  ),
  (
    'EditorSettingsMetrics.cardGap',
    () => EditorSettingsMetrics.cardGap,
    8.0,
    4.0,
  ),
  (
    'EditorSettingsMetrics.rowGap',
    () => EditorSettingsMetrics.rowGap,
    8.0,
    0.0,
  ),
  (
    'EditorSettingsMetrics.menuItemHeight',
    () => EditorSettingsMetrics.menuItemHeight,
    48.0,
    28.0,
  ),
  (
    'EditorSettingsMetrics.menuGlyphSize',
    () => EditorSettingsMetrics.menuGlyphSize,
    18.0,
    16.0,
  ),
  (
    'EditorSettingsMetrics.plainMenuGlyphSize',
    () => EditorSettingsMetrics.plainMenuGlyphSize,
    null,
    16.0,
  ),
  (
    'EditorSettingsMetrics.shortcutPageEnd',
    () => EditorSettingsMetrics.shortcutPageEnd,
    140.0,
    16.0,
  ),
  (
    'EditorSettingsMetrics.shortcutListEnd',
    () => EditorSettingsMetrics.shortcutListEnd,
    110.0,
    16.0,
  ),
  (
    'EditorSettingsMetrics.colorsPageEnd',
    () => EditorSettingsMetrics.colorsPageEnd,
    88.0,
    16.0,
  ),
  (
    'EditorSettingsMetrics.floatingLabelStyleSize',
    () => EditorSettingsMetrics.floatingLabelStyleSize,
    13.0 / 0.75,
    11.5 / 0.75,
  ),
  (
    'EditorSettingsMetrics.rowInsets',
    () => EditorSettingsMetrics.rowInsets,
    EdgeInsetsDirectional.zero,
    const EdgeInsetsDirectional.only(start: 8, end: 12),
  ),
  (
    'EditorSettingsMetrics.trailingGlyphSize',
    () => EditorSettingsMetrics.trailingGlyphSize,
    24.0,
    16.0,
  ),
  (
    'FormMetrics.settingsBannerGap',
    () => FormMetrics.settingsBannerGap,
    0.0,
    8.0,
  ),
  (
    'FormMetrics.aboutExtraInset at 2.0',
    () => FormMetrics.aboutExtraInset(const TextScaler.linear(2)),
    0.0,
    12.0,
  ),
  (
    'PickerMetrics.timeStaleAlpha',
    () => PickerMetrics.timeStaleAlpha,
    0.4,
    0.55,
  ),
  (
    'PickerMetrics.timeSuggestedAlpha',
    () => PickerMetrics.timeSuggestedAlpha,
    0.45,
    0.62,
  ),
];

/// The pickers' numbers that only the Mac draws
/// (`docs/macos-calendar-forms-spec.md` §6).
const Map<String, (Object, Object)> _pickers = {
  'maxTextScale': (PickerMetrics.maxTextScale, 1.34),
  'rowHeight': (PickerMetrics.rowHeight, 36),
  'cellHeight': (PickerMetrics.cellHeight, 28),
  'cellRadius': (PickerMetrics.cellRadius, 14),
  'cellTextSize': (PickerMetrics.cellTextSize, 13),
  'cellTextWeight': (PickerMetrics.cellTextWeight, FontWeight.w500),
  'cellMarkedTextWeight': (PickerMetrics.cellMarkedTextWeight, FontWeight.w700),
  'todayWash': (PickerMetrics.todayWash, 0.16),
  'rangeWash': (PickerMetrics.rangeWash, 0.16),
  'todayRingWidth': (PickerMetrics.todayRingWidth, 1.6),
  'todayRingInset': (PickerMetrics.todayRingInset, 3.5),
  'outsideTextAlpha': (PickerMetrics.outsideTextAlpha, 0.65),
  'hoverWash': (PickerMetrics.hoverWash, 0.08),
  'pressedWash': (PickerMetrics.pressedWash, 0.1),
  'focusLineWidth': (PickerMetrics.focusLineWidth, 2),
  'selectedFocusAlign': (PickerMetrics.selectedFocusAlign, 3),
  'busyBarSize': (PickerMetrics.busyBarSize, Size(14, 3)),
  'busyBarTop': (PickerMetrics.busyBarTop, 30),
  'gridWeeks': (PickerMetrics.gridWeeks, 6),
  'gridHeight': (PickerMetrics.gridHeight, 216),
  'weekdayRowHeight': (PickerMetrics.weekdayRowHeight, 24),
  'weekdayTextSize': (PickerMetrics.weekdayTextSize, 11),
  'weekNumberWidth': (PickerMetrics.weekNumberWidth, 28),
  'weekNumberTextSize': (PickerMetrics.weekNumberTextSize, 11),
  'dateViewHeight': (PickerMetrics.dateViewHeight, 276),
  'monthColumns': (PickerMetrics.monthColumns, 3),
  'monthRows': (PickerMetrics.monthRows, 4),
  'monthCellWidth': (PickerMetrics.monthCellWidth, 92),
  'monthCellPadding': (PickerMetrics.monthCellPadding, 8),
  'monthsHeight': (PickerMetrics.monthsHeight, 144),
  'pagingRowHeight': (PickerMetrics.pagingRowHeight, 36),
  'pagingTitleSize': (PickerMetrics.pagingTitleSize, 15),
  'pagingTitleWeight': (PickerMetrics.pagingTitleWeight, FontWeight.w600),
  'pagingTitlePadding': (PickerMetrics.pagingTitlePadding, 6),
  'controlHeight': (PickerMetrics.controlHeight, 28),
  'switchGap': (PickerMetrics.switchGap, 8),
  'summaryLines': (PickerMetrics.summaryLines, 2),
  'summaryGap': (PickerMetrics.summaryGap, 4),
  'typedErrorLines': (PickerMetrics.typedErrorLines, 2),
  'clearPadding': (
    PickerMetrics.clearPadding,
    EdgeInsets.symmetric(horizontal: 8),
  ),
  'typedErrorPadding': (
    PickerMetrics.typedErrorPadding,
    EdgeInsets.fromLTRB(16, 4, 16, 4),
  ),
  'timePartLineWidth': (PickerMetrics.timePartLineWidth, 2),
  'timeKeyHeight': (PickerMetrics.timeKeyHeight, 36),
  'timeKeyTextSize': (PickerMetrics.timeKeyTextSize, 17),
  'timeKeyTextWeight': (PickerMetrics.timeKeyTextWeight, FontWeight.w500),
};

/// The shell's own numbers (§3), which no layout but the Mac's reads.
const Map<String, (Object, Object)> _shell = {
  'sidebarWidth': (ShellMetrics.sidebarWidth, 224.0),
  'sidebarZoneWidth': (ShellMetrics.sidebarZoneWidth, 240.0),
  'sidebarInset': (ShellMetrics.sidebarInset, 8.0),
  'sidebarRadius': (ShellMetrics.sidebarRadius, 10.0),
  'sidebarPadding': (
    ShellMetrics.sidebarPadding,
    EdgeInsets.fromLTRB(8, 10, 8, 8),
  ),
  'sidebarRowHeight': (ShellMetrics.sidebarRowHeight, 28.0),
  'sidebarRowPadding': (ShellMetrics.sidebarRowPadding, 8.0),
  'sidebarRowRadius': (ShellMetrics.sidebarRowRadius, 6.0),
  'sidebarRowGap': (ShellMetrics.sidebarRowGap, 8.0),
  'sidebarGlyphSize': (ShellMetrics.sidebarGlyphSize, 16.0),
  'sidebarListClearance': (ShellMetrics.sidebarListClearance, 8.0),
  'openerTintOpacity': (ShellMetrics.openerTintOpacity, 0.08),
  'formRowHoverLight': (ShellMetrics.formRowHoverLight, 0.08),
  'formRowHoverDark': (ShellMetrics.formRowHoverDark, 0.04),
  'sidebarChevronSize': (ShellMetrics.sidebarChevronSize, 12.0),
  'sidebarChevronGlyph': (ShellMetrics.sidebarChevronGlyph, 16.0),
  'sidebarChevronTarget': (ShellMetrics.sidebarChevronTarget, 28.0),
  'sidebarIndent': (ShellMetrics.sidebarIndent, 20.0),
  'sidebarLabelSize': (ShellMetrics.sidebarLabelSize, 13.0),
  'sidebarCountSize': (ShellMetrics.sidebarCountSize, 11.0),
  'sidebarCountHiddenFrom': (ShellMetrics.sidebarCountHiddenFrom, 1.3),
  'sidebarSectionLabelSize': (ShellMetrics.sidebarSectionLabelSize, 11.0),
  'sidebarSectionLabelWeight': (
    ShellMetrics.sidebarSectionLabelWeight,
    FontWeight.w600,
  ),
  'sidebarSectionLabelPadding': (
    ShellMetrics.sidebarSectionLabelPadding,
    EdgeInsets.fromLTRB(8, 12, 8, 4),
  ),
  'listWidth': (ShellMetrics.listWidth, 300.0),
  'dayColumnWidth': (ShellMetrics.dayColumnWidth, 320.0),
  'columnHairline': (ShellMetrics.columnHairline, 1.0),
  'foldWidth': (ShellMetrics.foldWidth, 1000.0),
  'windowMinWidth': (ShellMetrics.windowMinWidth, 700.0),
  'windowMinHeight': (ShellMetrics.windowMinHeight, 480.0),
  'contentMaxWidth': (ShellMetrics.contentMaxWidth, 640.0),
  'pageColumnInset': (ShellMetrics.pageColumnInset, 18.0),
  'listInset': (ShellMetrics.listInset, 8.0),
  'listRowInset': (ShellMetrics.listRowInset, 10.0),
  'listRowRadius': (ShellMetrics.listRowRadius, 8.0),
  'listHandleGap': (ShellMetrics.listHandleGap, 2.0),
  'rowsScrollbarWidth': (ShellMetrics.rowsScrollbarWidth, 7.0),
  'dragSlop': (ShellMetrics.dragSlop, 4.0),
  'draggedOpacity': (ShellMetrics.draggedOpacity, 0.4),
  'dragChipOffset': (ShellMetrics.dragChipOffset, Offset(12, 8)),
  'dragChipPadding': (
    ShellMetrics.dragChipPadding,
    EdgeInsets.symmetric(horizontal: 10, vertical: 5),
  ),
  'dragBadgeOffset': (ShellMetrics.dragBadgeOffset, Offset(2, -12)),
  'dragBadgePadding': (
    ShellMetrics.dragBadgePadding,
    EdgeInsets.symmetric(horizontal: 6, vertical: 2),
  ),
  'dragBadgeTextSize': (ShellMetrics.dragBadgeTextSize, 11.0),
  'toolbarButtonSize': (ShellMetrics.toolbarButtonSize, 28.0),
  'toolbarButtonRadius': (ShellMetrics.toolbarButtonRadius, 6.0),
  'toolbarListPadding': (
    ShellMetrics.toolbarListPadding,
    EdgeInsetsDirectional.only(start: 18, end: 8),
  ),
  'toolbarDetailPadding': (
    ShellMetrics.toolbarDetailPadding,
    EdgeInsetsDirectional.only(start: 22, end: 12),
  ),
  'toolbarListGap': (ShellMetrics.toolbarListGap, 2.0),
  'toolbarDetailGap': (ShellMetrics.toolbarDetailGap, 4.0),
  'toolbarRoomyFrom': (ShellMetrics.toolbarRoomyFrom, 460.0),
  'toolbarSubtitleSize': (ShellMetrics.toolbarSubtitleSize, 11.0),
  'toolbarTitleLine': (ShellMetrics.toolbarTitleLine, 18.0),
  'toolbarSubtitleLine': (ShellMetrics.toolbarSubtitleLine, 14.0),
  'toolbarMaxTextScale': (ShellMetrics.toolbarMaxTextScale, 1.34),
  'toolbarBadgeOffset': (ShellMetrics.toolbarBadgeOffset, Offset(8, -7)),
  'pathLineHeight': (ShellMetrics.pathLineHeight, 28.0),
  'listTopPadding': (ShellMetrics.listTopPadding, 6.0),
  'listBottomPadding': (ShellMetrics.listBottomPadding, 8.0),
  'emptyGlyphSize': (ShellMetrics.emptyGlyphSize, 40.0),
  'emptyGap': (ShellMetrics.emptyGap, 12.0),
  'emptyPadding': (ShellMetrics.emptyPadding, 32.0),
  'emptyHintGap': (ShellMetrics.emptyHintGap, 4.0),
  'searchFieldWidth': (ShellMetrics.searchFieldWidth, 200.0),
  'searchFieldNarrowWidth': (ShellMetrics.searchFieldNarrowWidth, 140.0),
  'searchFieldRoomBeside': (ShellMetrics.searchFieldRoomBeside, 360.0),
  'searchFieldHeight': (ShellMetrics.searchFieldHeight, 28.0),
  'searchFieldRadius': (ShellMetrics.searchFieldRadius, 14.0),
  'searchFieldEnd': (ShellMetrics.searchFieldEnd, 12.0),
  'searchFieldGap': (ShellMetrics.searchFieldGap, 8.0),
  'searchFieldGlyph': (ShellMetrics.searchFieldGlyph, 14.0),
  'searchFieldInset': (ShellMetrics.searchFieldInset, 10.0),
  'searchFieldGlyphGap': (ShellMetrics.searchFieldGlyphGap, 6.0),
  'searchFieldTextSize': (ShellMetrics.searchFieldTextSize, 13.0),
  'searchFieldCaretHeight': (ShellMetrics.searchFieldCaretHeight, 14.0),
  'searchStripPadding': (
    ShellMetrics.searchStripPadding,
    EdgeInsets.symmetric(horizontal: 18, vertical: 4),
  ),
  'searchDotsStart': (ShellMetrics.searchDotsStart, 10.0),
  'searchChipPadding': (
    ShellMetrics.searchChipPadding,
    EdgeInsets.symmetric(horizontal: 10, vertical: 2),
  ),
  'searchChipGlyphGap': (ShellMetrics.searchChipGlyphGap, 6.0),
  'searchChipShare': (ShellMetrics.searchChipShare, 0.5),
  'searchLabelTarget': (ShellMetrics.searchLabelTarget, 28.0),
  'searchSeparatorHeight': (ShellMetrics.searchSeparatorHeight, 18.0),
  'searchSeparatorGap': (ShellMetrics.searchSeparatorGap, 10.0),
  'searchFolderShare': (ShellMetrics.searchFolderShare, 1 / 3),
  'searchThreeLinesFrom': (ShellMetrics.searchThreeLinesFrom, 1.5),
  'searchHitTint': (ShellMetrics.searchHitTint, 0.20),
  'panelWidth': (ShellMetrics.panelWidth, 480.0),
  'panelRadius': (ShellMetrics.panelRadius, 16.0),
  'panelTop': (ShellMetrics.panelTop, 56.0),
  'panelWindowMargin': (ShellMetrics.panelWindowMargin, 80.0),
  'settingsPanelWidth': (ShellMetrics.settingsPanelWidth, 760.0),
  'settingsPanelHeight': (ShellMetrics.settingsPanelHeight, 560.0),
  'settingsColumnWidth': (ShellMetrics.settingsColumnWidth, 220.0),
  'panelSideMargin': (ShellMetrics.panelSideMargin, 24.0),
  'settingsRowVerticalInset': (ShellMetrics.settingsRowVerticalInset, 4.0),
  'settingsRowLineHeight': (ShellMetrics.settingsRowLineHeight, 1.2),
  'paneHeaderHeight': (ShellMetrics.paneHeaderHeight, 44.0),
  'paneTitleInset': (ShellMetrics.paneTitleInset, 20.0),
  'paneHeaderEnd': (ShellMetrics.paneHeaderEnd, 12.0),
  'settingsColumnSearchInsets': (
    ShellMetrics.settingsColumnSearchInsets,
    EdgeInsets.fromLTRB(8, 10, 8, 2),
  ),
  'paneGroupInsets': (
    ShellMetrics.paneGroupInsets,
    EdgeInsets.fromLTRB(16, 4, 16, 16),
  ),
  'popoverWidth': (ShellMetrics.popoverWidth, 320.0),
  'popoverRadius': (ShellMetrics.popoverRadius, 14.0),
  'onboardingMargin': (ShellMetrics.onboardingMargin, 24.0),
  'onboardingGlyphSize': (ShellMetrics.onboardingGlyphSize, 64.0),
  'onboardingTitleSize': (ShellMetrics.onboardingTitleSize, 22.0),
  'onboardingTextSize': (ShellMetrics.onboardingTextSize, 14.0),
  'onboardingTextLineHeight': (ShellMetrics.onboardingTextLineHeight, 1.4),
  'onboardingGlyphGap': (ShellMetrics.onboardingGlyphGap, 16.0),
  'onboardingTitleGap': (ShellMetrics.onboardingTitleGap, 8.0),
  'onboardingSectionGap': (ShellMetrics.onboardingSectionGap, 24.0),
  'onboardingButtonWidth': (ShellMetrics.onboardingButtonWidth, 280.0),
  'onboardingButtonHeight': (ShellMetrics.onboardingButtonHeight, 36.0),
  'onboardingButtonRadius': (ShellMetrics.onboardingButtonRadius, 8.0),
  'onboardingButtonGap': (ShellMetrics.onboardingButtonGap, 8.0),
  'onboardingButtonPadding': (
    ShellMetrics.onboardingButtonPadding,
    EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  ),
  'onboardingFocusClearance': (ShellMetrics.onboardingFocusClearance, 8.0),
  'popoverFillHeight': (ShellMetrics.popoverFillHeight, 464.0),
};

void main() {
  const mac = MacLayoutVariant();

  Future<void> pump(WidgetTester tester, Widget child) => tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      home: Scaffold(
        body: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(width: 480, child: child),
        ),
      ),
    ),
  );

  double heightOf<T>(WidgetTester tester) =>
      tester.getSize(find.byType(T)).height;

  test('with the gate off every size is the phone\'s', () {
    expect(MacLayout.active, isFalse);
    for (final (name, read, phone, _) in _sizes) {
      expect(read(), phone, reason: name);
    }
  });

  testWidgets('with it on every size is the Mac\'s', (tester) async {
    for (final (name, read, _, onMac) in _sizes) {
      expect(read(), onMac, reason: name);
    }
  }, variant: mac);

  // A metrics class has a getter only where a size follows the layout, its own
  // or through another; one that does not is `const`. Elsewhere in the folder
  // a getter counts when it names the gate itself.
  test('every getter that follows the layout is in the table', () {
    final classStart = RegExp(r'^[a-z ]*\bclass (\w+)', multiLine: true);
    final getter = RegExp(
      r'^  static [^;={]*?\bget\s+(\w+)\s*(=>[^;]*;|\{.*?^  \})',
      multiLine: true,
      dotAll: true,
    );
    final following = <String>{};
    for (final file in Directory('lib/constants').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      final source = file.readAsStringSync();
      final classes = classStart.allMatches(source).toList();
      for (final match in getter.allMatches(source)) {
        if (!file.path.endsWith('_metrics.dart') &&
            !match[2]!.contains('MacLayout.active')) {
          continue;
        }
        final owner = classes.lastWhere((c) => c.start < match.start)[1];
        following.add('$owner.${match[1]}');
      }
    }
    final listed = {
      for (final (name, _, _, _) in _sizes) name.split(',').first,
    };

    expect(following, contains('AppTheme.menuWidth'));
    expect(following.difference(listed), isEmpty);
  });

  group('an icon button that asks for compact', () {
    Future<Size> sizeOf(
      WidgetTester tester, {
      BoxConstraints? constraints,
    }) async {
      await pump(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: IconButton(
            visualDensity: FormMetrics.compactButtonDensity,
            constraints: constraints,
            icon: const Icon(Icons.close, size: 18),
            onPressed: () {},
          ),
        ),
      );
      return tester.getSize(find.byType(IconButton));
    }

    // The folder picker's back button.
    const small = BoxConstraints(minWidth: 32, minHeight: 32);

    testWidgets('is the phone\'s 40', (tester) async {
      expect(await sizeOf(tester), const Size.square(40));
      expect(await sizeOf(tester, constraints: small), const Size.square(40));
    });

    testWidgets('is never under 28 on the Mac', (tester) async {
      expect(await sizeOf(tester), const Size.square(28));
      expect(await sizeOf(tester, constraints: small), const Size.square(32));
    }, variant: mac);
  });

  test('the shell\'s numbers', () {
    for (final MapEntry(key: name, value: (actual, expected))
        in _shell.entries) {
      expect(actual, expected, reason: name);
    }
  });

  test('the pickers\' numbers', () {
    for (final MapEntry(key: name, value: (actual, expected))
        in _pickers.entries) {
      expect(actual, expected, reason: name);
    }
  });

  testWidgets('the insets are the sums they stand for', (tester) async {
    const inset = RowMetrics.groupInset;
    expect(
      RowMetrics.dividerIndentWithGlyph,
      inset + RowMetrics.glyphSize + RowMetrics.gap,
    );
    expect(
      FormMetrics.subRowInset,
      inset + FormMetrics.glyphSize + FormMetrics.gap,
    );
    for (final text in [
      RowMetrics.avatarTextInset,
      FormMetrics.dividerIndentTitle,
    ]) {
      expect(text, inset + FormMetrics.rowLeadingSize + FormMetrics.gap);
    }
    final handle = RowMetrics.reorderHandleLead + FormMetrics.dragHandleSlot;
    expect(
      RowMetrics.reorderAvatarTextInset,
      handle + FormMetrics.rowLeadingSize + RowMetrics.gap,
    );
    expect(
      RowMetrics.reorderGlyphTextInset,
      handle + RowMetrics.glyphSize + RowMetrics.gap,
    );
  }, variant: mac);

  group('drawn on the Mac,', () {
    testWidgets('a form row is 40 and a two-line one 50', (tester) async {
      await pump(
        tester,
        FormPickerRow(glyph: Icons.repeat, label: 'Repeat', onTap: () {}),
      );
      expect(heightOf<FormPickerRow>(tester), 40);

      await pump(
        tester,
        FormCheckRow(
          label: 'Gym',
          caption: 'Every week',
          checked: false,
          onChanged: (_) {},
        ),
      );
      expect(heightOf<FormCheckRow>(tester), 50);
    }, variant: mac);

    testWidgets('a switch lays out at 45 x 30, so its rows keep 40 and 50, '
        'and still takes a tap', (tester) async {
      final writes = <bool>[];
      FormSwitchRow row({String? subtitle}) => FormSwitchRow(
        label: 'All day',
        subtitle: subtitle,
        value: false,
        onChanged: writes.add,
      );

      await pump(tester, row());
      expect(heightOf<FormSwitchRow>(tester), 40);
      final box = find.ancestor(
        of: find.byType(Switch),
        matching: find.byType(FittedBox),
      );
      expect(tester.getSize(box), const Size(45, 30));
      await tester.tap(box);
      expect(writes, [true]);

      await pump(tester, row(subtitle: 'No time of its own'));
      expect(heightOf<FormSwitchRow>(tester), 50);
    }, variant: mac);

    // By the room it leaves the text: the row always has its caption, which
    // makes it taller than an unscaled switch, so its height tells nothing.
    testWidgets('a picker row\'s own switch lays out at 45 x 36', (
      tester,
    ) async {
      await pump(
        tester,
        FormPickerSwitchRow(
          glyph: Icons.notifications_none,
          label: 'Digest',
          caption: '08:00',
          value: true,
          onTap: () {},
          onChanged: (_) {},
        ),
      );
      expect(
        tester.getRect(find.byType(FormPickerSwitchRow)).right -
            tester.getRect(find.byType(FormPickerRow)).right,
        45 + FormMetrics.rowEndPadding,
      );
      expect(
        tester.getSize(
          find.ancestor(
            of: find.byType(Switch),
            matching: find.byType(FittedBox),
          ),
        ),
        const Size(45, 36),
      );
    }, variant: mac);

    testWidgets('a switch standing alone is the picker row\'s, and still takes '
        'a tap', (tester) async {
      final writes = <bool>[];
      await pump(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: FormSwitch(value: false, onChanged: writes.add),
        ),
      );
      expect(tester.getSize(find.byType(FormSwitch)), const Size(45, 36));
      await tester.tap(find.byType(FormSwitch));
      expect(writes, [true]);
    }, variant: mac);

    testWidgets('a check row is 40, its box in the 28 slot 6 from the edge', (
      tester,
    ) async {
      await pump(
        tester,
        FormCheckRow(label: 'Gym', checked: true, onChanged: (_) {}),
      );
      final row = tester.getRect(find.byType(FormCheckRow));
      final box = tester.getRect(find.byType(Checkbox));
      expect(row.height, 40);
      expect(box.size, const Size.square(28));
      expect(row.right - box.right, 6);
    }, variant: mac);

    testWidgets('a trailing button\'s glyph ends where a chevron does', (
      tester,
    ) async {
      await pump(
        tester,
        FormPickerRow(
          label: 'Gym',
          onTap: () {},
          showChevron: false,
          trailingButton: FormTrailingButton(
            icon: Icons.close_rounded,
            tooltip: 'Remove',
            onPressed: () {},
          ),
        ),
      );
      final row = tester.getRect(find.byType(FormPickerRow));
      expect(
        tester.getSize(find.byType(FormTrailingButton)),
        const Size.square(28),
      );
      expect(
        row.right - tester.getRect(find.byIcon(Icons.close_rounded)).right,
        FormMetrics.rowEndPadding,
      );
    }, variant: mac);

    testWidgets('a search row is 40 exactly', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await pump(
        tester,
        FormSearchRow(
          controller: controller,
          hint: 'Search',
          clearTooltip: 'Clear',
          onChanged: (_) {},
        ),
      );
      expect(heightOf<FormSearchRow>(tester), 40);
    }, variant: mac);

    testWidgets('a title row is 52 around the 30 avatar', (tester) async {
      await pump(
        tester,
        const FormReadTitleRow(
          leading: EventAvatar(icon: Icons.event, color: Colors.blue),
          title: 'Leg day',
        ),
      );
      expect(heightOf<FormReadTitleRow>(tester), 52);
      expect(tester.getSize(find.byType(EventAvatar)), const Size.square(30));
    }, variant: mac);

    testWidgets('the sheet header is 52, its 18 glyph in a 28 button at 10', (
      tester,
    ) async {
      await pump(
        tester,
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: 'Cancel',
          onLeading: () {},
          title: 'New event',
          trailing: const SizedBox.shrink(),
        ),
      );
      final header = tester.getRect(find.byType(FormSheetHeader));
      final button = tester.getRect(find.byType(IconButton));
      expect(header.height, 52);
      expect(button.size, const Size.square(28));
      expect(button.left - header.left, 10);
      expect(tester.getSize(find.byType(Icon)), const Size.square(18));
      expect(tester.getRect(find.text('New event')).left - button.right, 8);
      expect(
        tester.widget<Text>(find.text('New event')).style?.fontWeight,
        FontWeight.w600,
      );
    }, variant: mac);

    testWidgets('a menu item is 28', (tester) async {
      await pump(
        tester,
        Builder(
          builder: (context) => FormPickerRow(
            label: 'View',
            onTap: () => showFormMenu<int>(
              context,
              items: const [
                FormMenuItem(value: 0, label: 'Month', icon: Icons.event),
              ],
              selected: 0,
              menuWidth: FormMetrics.menuWidth,
            ),
          ),
        ),
      );
      await tester.tap(find.text('View'));
      await tester.pumpAndSettle();

      expect(heightOf<FormMenuChoiceItem<int>>(tester), 28);
    }, variant: mac);

    testWidgets('a settings row is 40, a two-line one 50, and its text '
        'starts at 44', (tester) async {
      await pump(
        tester,
        SizedBox(
          height: 400,
          child: SettingsSectionList(
            query: SettingsQuery.empty,
            sections: [
              SettingsSectionData(
                icon: Icons.tune,
                title: 'Editor',
                entries: [
                  SettingsEntry(
                    title: 'Toolbar',
                    builder: (context, title, description) => ListTile(
                      leading: const Icon(Icons.edit_outlined),
                      title: title,
                    ),
                  ),
                  SettingsEntry(
                    title: 'Haptics',
                    description: 'On every tap',
                    builder: (context, title, description) => ListTile(
                      leading: const Icon(Icons.vibration),
                      title: title,
                      subtitle: description,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      );
      final tiles = find.byType(ListTile);
      expect(tester.getSize(tiles.at(0)).height, 40);
      expect(tester.getSize(tiles.at(1)).height, 50);
      final icon = tester.getRect(find.byIcon(Icons.edit_outlined));
      expect(icon.size, const Size.square(16));
      expect(
        tester.getRect(find.text('Toolbar', findRichText: true)).left -
            tester.getRect(tiles.at(0)).left,
        FormMetrics.settingsSubRowInset,
      );
    }, variant: mac);

    testWidgets('a bar\'s icon button is 28 without asking for it', (
      tester,
    ) async {
      await pump(
        tester,
        Align(
          alignment: Alignment.topLeft,
          child: IconButton(
            iconSize: AppBarMetrics.glyphSize,
            icon: const Icon(Icons.search),
            onPressed: () {},
          ),
        ),
      );
      expect(tester.getSize(find.byType(IconButton)), const Size.square(28));
    }, variant: mac);
  });

  group('the theme', () {
    double? labelSize(ThemeData theme) => theme.popupMenuTheme.labelTextStyle
        ?.resolve(const <WidgetState>{})
        ?.fontSize;

    testWidgets('follows the layout and stays one instance on each', (
      tester,
    ) async {
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        // The phone's is built first and read again last: neither layout may
        // hand the other its sizes.
        MacLayout.debugActive = false;
        final phone = theme();
        expect(labelSize(phone), 15);
        expect(phone.snackBarTheme.contentTextStyle?.fontSize, 15);
        expect(phone.iconButtonTheme.style, isNull);

        MacLayout.debugActive = true;
        final onMac = theme();
        expect(labelSize(onMac), 13);
        expect(onMac.snackBarTheme.contentTextStyle?.fontSize, 13);
        expect(
          onMac.iconButtonTheme.style?.minimumSize?.resolve(const {}),
          const Size.square(ShellMetrics.toolbarButtonSize),
        );
        expect(onMac.colorScheme, phone.colorScheme);
        expect(theme(), same(onMac));

        MacLayout.debugActive = false;
        expect(theme(), same(phone));
      }
    }, variant: mac);

    test('carries the platform it is read under, whichever came first', () {
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      for (final theme in [AppTheme.light, AppTheme.dark]) {
        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        final onMac = theme();
        expect(onMac.platform, TargetPlatform.macOS);
        expect(onMac.visualDensity, VisualDensity.compact);

        debugDefaultTargetPlatformOverride = null;
        final phone = theme();
        expect(phone.platform, TargetPlatform.android);
        expect(phone.visualDensity, VisualDensity.standard);
        expect(theme(), same(phone));

        debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
        expect(theme(), same(onMac));
      }
    });
  });
}
