import 'package:flutter/painting.dart';

/// Geometry of the Mac Calendar's grid, whose rows share the window's height:
/// `docs/macos-calendar-spec.md`.
///
/// Plain constants, like `ShellMetrics`: nothing here is drawn outside the Mac
/// layout but [barsBottomPadding]. The phone's cell keeps its numbers on
/// `CalendarDayCell`.
abstract final class CalendarCellMetrics {
  /// The most weeks a month has. Its cells have names or bars by these and not
  /// by its own, or turning it would change the look of the page.
  static const int mostWeeks = 6;

  /// Between a cell's bars and its bottom edge, in the phone's grid too.
  static const double barsBottomPadding = 4;

  /// How far a swipe goes sideways before it turns the Overview's month: clear
  /// of a click that shakes, and short for two fingers.
  static const double swipeDistance = 50;

  /// The weekdays over the grid.
  static const double weekdayRowHeight = 24;
  static const double weekdayTextSize = 11;

  /// Over titles a weekday stands above the numbers, this far from the edge
  /// of its column.
  static const double weekdayEndInset = 10;

  /// The week numbers' column before the seven.
  static const double weekNumberWidth = 28;

  /// The narrowest cell that names its events, at the text's own size: a title
  /// then has room for five to seven letters.
  static const double _titleMinWidth = 60;

  /// The most titles a day has in Month, and one more where that is the last.
  /// The longer rows of the other formats name as many as they hold.
  static const int monthTitleCap = 4;

  /// The day's number, centred in a box at the top end that is its disc or
  /// ring when the day is today, and grows with the text no further than it
  /// fits the ring.
  static const double numberSize = 13;
  static const double numberMaxTextScale = 1.15;
  static const double numberBox = 24;
  static const double todayRingWidth = 1.6;
  static const double todayTonalWash = 0.16;

  /// From a cell's edges to what stands in it, and at the start clear of the
  /// day rail's lane, in every cell of the page.
  static const double inset = 4;
  static const double insetLineRail = 7;
  static const double insetDotRail = 12;

  /// From the cell's top to the first line under the number.
  static const double contentTop = 29;

  /// What the lines leave free at the cell's bottom, and what each bar there
  /// takes from them on top of it.
  static const double contentBottom = 3;
  static const double bottomBarRoom = 4.5;
  static const int maxBottomBars = 2;

  static const double textSize = 11;
  static const double textHeight = 1.3;

  /// How much further in than a chip a holiday and "+N more" start.
  static const double textInset = 6;

  /// Under a holiday's line, before the first event.
  static const double holidayGap = 2;

  /// What an event's chip has over its line of text, and what is between two.
  static const double chipPadding = 3;
  static const double chipGap = 2;
  static const double chipRadius = 4;

  static const double stripeWidth = 3;
  static const double stripeHeight = 12;

  /// On both sides of the stripe.
  static const double stripeGap = 4;
  static const double hollowStroke = 1;

  /// Round the chip of the event whose details are open beside it.
  static const double openStroke = 1.5;

  /// The hairline round a stripe too pale for the ground, as the bars draw it.
  static const double stripeOutline = 0.4;

  /// An all-day event's ground, of its stripe's colour, and what is left of it
  /// on a day with a tint of its own, under which a title has to stay
  /// readable; a missed one has [missedGroundScale] of either.
  static const double allDayGround = 0.18;
  static const double allDayGroundOnTint = 0.1;
  static const double missedGroundScale = 0.5;

  /// The shape the day's tint and the selection share inside the cell.
  static const double cellMargin = 1.5;
  static const double cellRadius = 6;

  /// Where a tint in the fade style begins, as in the phone's cell.
  static const double fadeTintStart = 0.16;
  static const double selectedWash = 0.09;
  static const double selectedLine = 1;

  /// The selected day while its cell shows that the grid has the keys, in the
  /// line every control has for it, and the corners of that line round a cell
  /// with bars.
  static const double focusedWash = 0.16;
  static const double barsFocusRadius = 8;

  /// The pointer over a cell, and over what of it can be clicked.
  static const double cellHover = 0.04;
  static const double targetHover = 0.08;
  static const double targetPressed = 0.1;

  /// A day of a neighbouring month keeps its texts readable where its colours
  /// fade as the phone's do: at the phone's strength a text is 2.2 : 1.
  static const double outsideTextAlpha = 0.65;

  /// The day rail's lane: the most of a tall row it takes, and what it leaves
  /// of a low one.
  static const double railMaxHeight = 120;
  static const double railRowInset = 12;

  /// One line of a cell's text at [scaler], in whole pixels.
  static double lineHeight(TextScaler scaler) =>
      (scaler.scale(textSize) * textHeight).ceilToDouble();

  /// The narrowest cell that names its events at [scaler]: as many letters of
  /// a title at every size.
  static double titleMinWidth(TextScaler scaler) =>
      scaler.scale(_titleMinWidth);

  /// The lowest row that names events: the number's zone, one title and
  /// "+N more".
  static double titleMinRowHeight(TextScaler scaler) {
    final line = lineHeight(scaler);
    return contentTop + line + chipPadding + chipGap + line + contentBottom;
  }
}
