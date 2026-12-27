import 'dart:math' as math;

import 'package:flutter/painting.dart';

import 'font_constants.dart';
import 'shell_metrics.dart';

/// Where a note's text stands in a column that can be far wider than a line
/// should be (`docs/macos-editor-spec.md` §5).
///
/// One function for the editor, the blocks a developer has drawn under it, the
/// paste reflow and the preview, because the reflow writes its breaks into the
/// note: a width of its own would leave lines cut where nobody sees them end.
abstract final class NoteTextMetrics {
  /// The least the text keeps from its column's edges; it clears the scroll
  /// rail and the rail's hit width.
  static const double minSide = 22;

  static const double top = 24;

  /// Under the last line, scrolled to the end: more than a message of one line
  /// takes there, which would lie on the words being typed otherwise.
  static const double bottom = 72;

  /// The line numbers' distance from the column's edge.
  static const double lineNumberInset = 16;

  /// Between the line numbers and the text. It is the editor's own left
  /// padding then: the numbers are drawn outside it.
  static const double lineNumberGap = 16;

  /// The widest the text grows, set in a font of [fontSize]. It follows the
  /// font, so a line holds as many words at every zoom; a font smaller than
  /// the default does not narrow it.
  static double maxTextWidth(double fontSize) =>
      ShellMetrics.contentMaxWidth *
      math.max(1, fontSize / FontConstants.defaultFontSize);

  /// The text's padding in a column [columnWidth] wide: centred, or, with
  /// [hasLineNumbers], at the left beside them, as in a code editor. The
  /// numbers then count into the width the text may take.
  static EdgeInsets padding({
    required double columnWidth,
    required double fontSize,
    bool hasLineNumbers = false,
  }) {
    final room = columnWidth - maxTextWidth(fontSize);
    if (hasLineNumbers) {
      final right = math.max(minSide, room - lineNumberInset - lineNumberGap);
      return EdgeInsets.fromLTRB(lineNumberGap, top, right, bottom);
    }
    final side = math.max(minSide, room / 2);
    return EdgeInsets.fromLTRB(side, top, side, bottom);
  }
}
