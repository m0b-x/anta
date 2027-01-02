import 'package:flutter/painting.dart';

import '../core/mac_layout.dart';
import 'app_theme.dart';
import 'form_metrics.dart';

/// The markdown bar's numbers — the editor's most tapped surface, so they
/// live in one place rather than as literals spread over its buttons, its
/// suggestion row and its reorder panel.
///
/// The numbers in the comments are the phone's; the Mac's answer beside them
/// (`AppBarMetrics` says how), and `docs/macos-editor-spec.md` §3 has its set.
abstract final class MarkdownBarMetrics {
  /// Every bar button's hit area, laid edge to edge: the 48 dp target with
  /// no dead band between two buttons. The row grew from 40 to this once
  /// (the review's D1); the suggestion row shares the height.
  static double get buttonSize => MacLayout.active ? 28 : 48;

  /// Between two buttons, each of which has a highlight of its own shape
  /// under the Mac's pointer.
  static double get buttonGap => MacLayout.active ? 2 : 0;

  /// An icon button's glyph: Material's 24 dp inside the 48 dp target
  /// (2026-10-30; it was 20, which left a checkbox with 15 dp of ink and the
  /// bar reading small). It does not follow the system text size, by
  /// design: a scaled glyph would outgrow the row the suggestion bar shares.
  static double get glyphSize => MacLayout.active ? 18 : 24;

  /// B, I and H, the shortcuts drawn as letters. 20 so a bold B's 14 dp cap
  /// matches the ink of `format_bold` at [glyphSize]; at 18 the letters read
  /// smaller than the icons beside them.
  static double get letterGlyphSize => MacLayout.active ? 15 : 20;

  /// The space between the bar's scrolled content and the screen's edges.
  static double get sidePadding => MacLayout.active ? 16 : 12;

  /// The band above and below the button row, inside the bar's surface,
  /// which the suggestion row keeps too.
  static double get verticalPadding => AppTheme.editorBarVerticalPadding;

  /// The bar decoration's border, so a menu opened from a bar button
  /// stands on the bar's top edge rather than 4 dp into its chrome. Keep it
  /// equal to `AppTheme.editorBarDecoration`'s border width.
  static const double hairline = 1;

  /// The hairline between the shortcut and the utility sections.
  static double get dividerHeight => MacLayout.active ? 16 : 24;

  /// The space on either side of that hairline in the split bar.
  static double get dividerGap => MacLayout.active ? 6 : 4;

  /// The same space in the single-row bar, which separates two kinds of
  /// button inside one scroll view rather than two sections.
  static double get singleRowDividerGap => MacLayout.active ? 6 : 8;

  /// How far an edge fade reaches into a scroller that has more content
  /// beyond that edge — the strip's only cue that it scrolls.
  /// On the Mac a whole button, which ends in blank ground on either side of
  /// its glyph: a shorter one could lie on that alone and show nothing.
  static double get edgeFadeExtent => MacLayout.active ? 28 : 24;

  /// The suggestion row: the gap after a scoped session's label, the gap
  /// between two pills (a form chip's, since the pills are outlined chips)
  /// and a pill's side padding.
  static const double suggestionScopeGap = 12;
  static const double suggestionPillGap = FormMetrics.chipSpacing;
  static double get suggestionPillPadding => MacLayout.active ? 12 : 16;

  /// A pill's term, and the name of a scope before the pills.
  static double get suggestionFontSize => MacLayout.active ? 13 : 14;

  /// Between a term and its list's name after it, on the Mac alone: the
  /// phone's stands under the term.
  static const double suggestionSourceGap = 6;

  /// The gap between a scoped session's Lists glyph and its list names.
  static const double suggestionScopeGlyphGap = 6;

  /// The scope label's Lists glyph. A prefix to 14 sp text, not a button, so
  /// it stays at 20 when [glyphSize] grew to 24 — at 24 it looms over the
  /// names it introduces.
  static double get suggestionScopeGlyphSize => MacLayout.active ? 16 : 20;

  /// The most of the strip the list names take before they ellipsize, so a
  /// long scope never pushes every pill out of sight.
  static const double suggestionScopeMaxShare = 0.45;

  /// A pill's body: shorter than the row so the outline reads as a chip,
  /// grown by its text past that inside the [buttonSize] tap target.
  static double get suggestionPillMinHeight => MacLayout.active ? 28 : 40;

  /// The band above and below a pill's text. Two lines get the row's 48
  /// less twice this — 40 px of text, which holds a term and its list's
  /// name up to [suggestionMaxTextScale]; more padding would lower that
  /// clamp, less would let the text touch the outline.
  static double get suggestionPillVerticalPadding => MacLayout.active ? 2 : 4;

  /// The line height of every text in the suggestion row; tight, so a
  /// term and its list's name fit one pill.
  static const double suggestionLineHeight = 1.1;

  /// The largest text scale the suggestion row follows. Coupled with
  /// [suggestionPillVerticalPadding]: a two-line pill at this clamp is 47
  /// of the row's 48 px, and a clamp past about 1.45 would overflow it or,
  /// unpinned, grow the row the markdown bar shares. The Mac's one line
  /// leaves room for a little more.
  static double get suggestionMaxTextScale => MacLayout.active ? 1.5 : 1.4;

  /// The gap after the `H1`…`H6` label that leads a heading term: the
  /// smallest that keeps it from reading as part of the word.
  static const double suggestionHeadingLabelGap = 4;

  /// The reorder panel's ceiling as a share of the height above the
  /// keyboard, so the editor it sits under always keeps the other half.
  static const double reorderPanelMaxShare = 0.5;

  /// The most of the reorder panel's cap its header may take before its
  /// title scrolls, so the chips below always keep the rest.
  static const double reorderHeaderMaxShare = 0.5;

  /// The padding around each section of reorder chips.
  static const EdgeInsets reorderSectionPadding = EdgeInsets.all(12);

  /// The gap between two reorder chips, along a run and between runs.
  static const double reorderChipSpacing = 8;

  /// The drop marker's width: the bar a dragged chip shows before its
  /// target. It stands in the spacing before that chip, as tall as the
  /// chip, and takes no width of its own, so no run reflows mid-drag.
  static const double reorderDropMarkerWidth = 4;

  /// The drop marker's corner radius.
  static const double reorderDropMarkerRadius = 2;

  /// The reorder panel's header: its padding, its drag glyph and the gap
  /// between the glyph, the title and Done.
  static const EdgeInsets reorderHeaderPadding = EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 10,
  );
  static const double reorderHeaderGlyphSize = 20;
  static const double reorderHeaderGap = 8;

  /// The Utilities label over the panel's second section.
  static const EdgeInsets reorderSectionLabelPadding = EdgeInsets.only(
    left: 16,
    top: 8,
  );
  static const double reorderSectionLabelFontSize = 12;

  /// A reorder chip is a long-press target, so it is never shorter than a
  /// bar button.
  static double get reorderChipMinHeight => buttonSize;

  /// A reorder chip's padding, corner, glyphs, label and the gaps between
  /// its drag handle, its glyph and its label.
  static const EdgeInsets reorderChipPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 10,
  );
  static const double reorderChipRadius = 10;
  static const double reorderChipGlyphSize = 18;
  static const double reorderChipLetterSize = 16;

  /// The line of such a letter, null for the text's own. That one is higher
  /// than the label's beside it, which the Mac's chip, with no least height to
  /// hide it in, would show.
  static double? get reorderChipLetterHeight => MacLayout.active ? 1 : null;
  static const double reorderChipLabelFontSize = 13;
  static const double reorderChipHandleGap = 6;
  static const double reorderChipLabelGap = 8;

  /// A utility chip's drag handle, quieter than the glyph beside it.
  static const double reorderChipHandleAlpha = 0.6;

  /// The chip left in place while its copy is dragged.
  static const double reorderDraggedOpacity = 0.3;

  /// The copy under the finger, lifted off the panel.
  static const double reorderFeedbackElevation = 8;
  static const double reorderFeedbackRadius = 12;

  /// How near the panel's top or bottom edge a drag starts scrolling it,
  /// and the most it scrolls per tick at the edge itself.
  static const double reorderEdgeScrollZone = 60;
  static const double reorderAutoScrollStep = 12;
}
