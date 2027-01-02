import 'package:material_ui/material_ui.dart';

import '../core/mac_layout.dart';
import 'form_metrics.dart';
import 'row_metrics.dart';

/// The sizes of the Editor's pages in Settings: the buttons and shortcuts, one
/// shortcut, the text colors. They stand off the settings kit (G16 of
/// `docs/macos-settings.md`), so the kit's own numbers do not reach them; the
/// first value of each pair is the Mac's (§5 of `docs/macos-settings-spec.md`)
/// and the second the phone's, as it has always drawn it.
abstract final class EditorSettingsMetrics {
  /// A section's title, glyph and the least height of its line, which is the
  /// whole target of its fold.
  static double get sectionTitleSize =>
      MacLayout.active ? RowMetrics.titleFontSize : 17;
  static double get sectionGlyphSize =>
      MacLayout.active ? RowMetrics.glyphSize : 26;
  static double get sectionLineMinHeight => MacLayout.active ? 28 : 0;

  /// The heading inside the page of one shortcut, and its rows' own text.
  static double get subsectionTitleSize =>
      MacLayout.active ? RowMetrics.titleFontSize : 14;
  static double get rowTextSize =>
      MacLayout.active ? RowMetrics.titleFontSize : 14;

  /// How often a shortcut repeats, between its two buttons.
  static double get countSize =>
      MacLayout.active ? RowMetrics.titleFontSize : 16;

  static double get captionSize =>
      MacLayout.active ? RowMetrics.secondLineFontSize : 12;

  /// The second line of a control that holds both, tighter on the phone.
  static double get controlCaptionSize =>
      MacLayout.active ? RowMetrics.secondLineFontSize : 11;

  static double get glyphSize => MacLayout.active ? RowMetrics.glyphSize : 24;

  /// The glyph of a button inside a row, and the one a shortcut is shown by in
  /// its own page.
  static double get buttonGlyphSize =>
      MacLayout.active ? RowMetrics.glyphSize : 20;
  static double get shortcutGlyphSize =>
      MacLayout.active ? RowMetrics.glyphSize : 32;
  static double get shortcutGlyphPadding => MacLayout.active ? 12 : 16;

  /// A shortcut or a utility button: its card and what stands between two.
  /// Null leaves the tile Material's own height.
  static double? get cardMinHeight => MacLayout.active ? 44 : null;
  static double? get cardVerticalPadding => MacLayout.active ? 6 : null;
  static double get cardGap => MacLayout.active ? 4 : 8;

  /// Between two rows of a section: on the Mac a row's own height parts them.
  static double get rowGap => MacLayout.active ? 0 : 8;

  /// A line of the pages' plain popup menus, and its glyph.
  static double get menuItemHeight =>
      MacLayout.active ? FormMetrics.menuRowHeight : 48;
  static double get menuGlyphSize =>
      MacLayout.active ? FormMetrics.menuIconSize : 18;

  /// The glyph of a menu whose lines take it from the theme on the phone.
  static double? get plainMenuGlyphSize =>
      MacLayout.active ? FormMetrics.menuIconSize : null;

  /// What the end of a page leaves free, the phone's for its floating button.
  static double get shortcutPageEnd =>
      MacLayout.active ? RowMetrics.groupInset : 140;
  static double get shortcutListEnd =>
      MacLayout.active ? RowMetrics.groupInset : 110;
  static double get colorsPageEnd =>
      MacLayout.active ? RowMetrics.groupInset : 88;

  /// Under the formatting buttons that stand over *Before* (G26), the Mac's
  /// alone.
  static const double formattingBarGap = 8;

  /// What a field's label is drawn at once it stands in the outline: Material
  /// draws it at three quarters of its style, which takes the Mac's 13 under
  /// what can be read.
  static double get floatingLabelStyleSize =>
      RowMetrics.secondLineFontSize / 0.75;

  /// The − and the + beside a number of one shortcut's page: a pointer's
  /// target, the Mac's alone. On the phone each is its glyph and its padding.
  static const double stepButtonSize = 28;

  /// What a row that can have the keys keeps between its edge, where the focus
  /// line is, and what it shows. Its end is the kit's rows', so that the
  /// chevrons of both stand in one line. The phone's rows, which have no line,
  /// begin and end at the page's own inset.
  static EdgeInsetsDirectional get rowInsets => MacLayout.active
      ? const EdgeInsetsDirectional.only(
          start: RowMetrics.focusLineInset,
          end: FormMetrics.rowEndPadding,
        )
      : EdgeInsetsDirectional.zero;

  /// The chevron at a row's end, of a fold or of a row that opens a page: on
  /// the Mac the kit's.
  static double get trailingGlyphSize =>
      MacLayout.active ? RowMetrics.sectionChevronSize : 24;

  /// The second lines, the counters and the empty lists' words. The phone's
  /// 60 % is 4.28 : 1 in light and its 50 % less, under the 4.5 a small text
  /// needs; the Mac has the kit's color, and the phone's gate is the owner's
  /// to lift.
  static Color captionColor(ColorScheme colors, {double phoneAlpha = 0.6}) =>
      MacLayout.active
      ? colors.onSurfaceVariant
      : colors.onSurface.withValues(alpha: phoneAlpha);
}
