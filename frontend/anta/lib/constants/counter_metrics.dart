import 'package:flutter/widgets.dart';

/// The geometry of the two pages of counters on the Mac and of what they share
/// with the picker of a note (`docs/macos-counters-charts-spec.md` §5); the rows
/// are `RowMetrics`' and `ShellMetrics`' own. The phone draws none of it.
abstract final class CounterMetrics {
  /// The pin after a name.
  static const double pinGlyphSize = 12;
  static const double pinGap = 6;

  /// The box of a counter's value, over `ShellMetrics.toolbarButtonSize` high.
  /// It holds 99,999 at a zoom of 1.0, and what is wider grows to its start, so
  /// that the + after it never moves.
  static const double valueMinWidth = 56;
  static const EdgeInsets valuePadding = EdgeInsets.symmetric(horizontal: 6);
  static const double valueLineHeight = 20;
  static const FontWeight valueWeight = FontWeight.w600;

  /// Under the pointer, of `onSurface`.
  static const double hoverWash = 0.08;

  /// From the + to the row's ⋮.
  static const double menuGap = 4;

  /// A field of the counter's form is 36 high: a line of 20 in this.
  static const double fieldLineHeight = 20;
  static const EdgeInsets fieldPadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 8,
  );
}
