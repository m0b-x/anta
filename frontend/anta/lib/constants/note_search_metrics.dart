import '../core/mac_layout.dart';

/// Layout metrics for the in-note find/replace bar and its match list sheet.
///
/// The Mac's bar takes the place of the markdown bar over the text and so is
/// that bar's height, with controls the size of the toolbar's.
class NoteSearchMetrics {
  /// The bar itself: one flat 48 dp strip, the height every app bar is.
  static double get barHeight => MacLayout.active ? 36.0 : 48.0;
  static const double barBorderWidth = 1.0;
  static double get queryFontSize => MacLayout.active ? 13.0 : 15.0;
  static const double queryStartInset = 16.0;

  /// The trailing controls: 20 px glyphs in 40 x 44 targets.
  static double get iconSize => MacLayout.active ? 18.0 : 20.0;
  static double get iconButtonWidth => MacLayout.active ? 28.0 : 40.0;
  static double get touchTarget => MacLayout.active ? 28.0 : 44.0;
  static double get iconButtonWidthCompact => MacLayout.active ? 28.0 : 36.0;

  /// The dot over the options' glyph while one of them is on.
  static double get optionsDotSize => MacLayout.active ? 6.0 : 8.0;

  // Match counter: a small tinted pill at the end of the query, sized by
  // its digits — it reads as a count, not as a control-sized cap.
  static const double counterChipRadius = 10.0;
  static double get counterFontSize => MacLayout.active ? 11.0 : 12.0;
  static const double counterPaddingH = 8.0;
  static const double counterPaddingV = 1.0;
  static const double counterCaretSize = 12.0;
  static const int maxDisplayedMatches = 999;

  /// The replace row's own field keeps a pill, since it is a second input
  /// under the bar rather than part of it.
  static double get fieldHeight => MacLayout.active ? 28.0 : 40.0;
  static double get fieldRadius => MacLayout.active ? 14.0 : 20.0;

  /// The widest a field of the bar gets, beyond which a query leaves its
  /// buttons far from the eye.
  static double get fieldMaxWidth => MacLayout.active ? 320.0 : double.infinity;

  // The Mac's two rows alone, whose field is a pill with its glyph and its
  // count inside.
  static const double macSidePadding = 16.0;
  // The theme's line of 1.5 is taller than the field from a zoom of 1.4 on,
  // and a line too tall for its field hangs from the top.
  static const double macFieldLineHeight = 1.2;
  static const double macFieldGlyphSize = 14.0;
  static const double macFieldGlyphStart = 10.0;
  static const double macFieldGlyphGap = 6.0;
  static const double macFieldGap = 4.0;
  static const double macButtonGap = 2.0;
  static const double macCounterHeight = 20.0;
  // The count's ground is lighter than the field around it: the tints of a
  // button on the bar would bring the two together.
  static const double macCounterHoverTint = 0.16;
  static const double macCounterPressedTint = 0.20;
  static const double macReplaceGapBefore = 8.0;
  static const double macReplaceGapBetween = 4.0;
  static const double macReplaceFontSize = 13.0;
  static const double macReplacePaddingH = 12.0;
  static const double macReplaceMaxTextScale = 1.3;

  // The Mac's panel of the matches: two lines of a snippet in a row, and a
  // field for its longest hint, "Nr. potrivire".
  static const double macMatchRowExtent = 48.0;
  static const double macNumberFieldWidth = 112.0;
  static const double macNumberFieldInset = 12.0;

  // In-field clear button on the replace row.
  static const double clearButtonWidth = 36.0;
  static const double clearButtonHeight = 36.0;
  static const double clearButtonIconSize = 18.0;
  static const double clearButtonWidthCompact = 32.0;
  static const double clearButtonHeightCompact = 32.0;

  // Below this width the controls narrow (never shorten) so the query stays
  // readable on a small phone.
  static const double compactWidthThreshold = 340.0;

  static const double sheetRadius = 16.0;
  static const double sheetHeightFactor = 0.6;
  static const double headerHeight = 56.0;
  static const double matchRowExtent = 64.0;
  static const double lineNumberWidth = 40.0;
  static const double currentMarkerWidth = 3.0;
  static const double candidateBorderWidth = 1.0;
  static const double grabberWidth = 32.0;
  static const double grabberHeight = 4.0;
  static const double maxTextScaleForFixedExtent = 1.5;

  // Jump-to-number field in the sheet header. The go button is wider than a
  // square icon button at the number field's expense — a bigger target for
  // the action that actually moves the note.
  static const double jumpFieldWidth = 88.0;
  static const double jumpFieldHeight = 40.0;
  static const double jumpFieldRadius = 12.0;
  static const int maxJumpDigits = 6;
  static const double jumpGoButtonWidth = 64.0;
  static const double jumpGoButtonHeight = 44.0;

  static const Duration barAnimation = Duration(milliseconds: 200);
  static const Duration navigateDebounce = Duration(milliseconds: 250);
  static const Duration messageDuration = Duration(seconds: 2);

  NoteSearchMetrics._();
}
