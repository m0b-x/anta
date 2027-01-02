import 'package:material_ui/material_ui.dart';

import '../core/mac_layout.dart';
import 'app_bar_metrics.dart';
import 'calendar_cell_metrics.dart';
import 'form_metrics.dart';
import 'shell_metrics.dart';

/// Geometry of the Mac's pickers of a date, a month and a time:
/// `docs/macos-calendar-forms-spec.md` §6.
///
/// The grids of days and of months are the Mac's alone, so their numbers are
/// plain constants; the phone has its own on `CalendarDayCell` and in its
/// wheels. The time pad is one surface on both, and its sizes answer by the
/// layout.
abstract final class PickerMetrics {
  /// How far the text of a picker's cells, keys, switches and paging row
  /// follows the text zoom.
  static const double maxTextScale = AppBarMetrics.titleMaxTextScale;

  /// A cell of either grid: the row it stands in, which is its target's
  /// height, and the shape in it, a disc for a day and a stadium for a month.
  static const double rowHeight = 36;
  static const double cellHeight = 28;
  static const double cellRadius = cellHeight / 2;
  static const double cellTextSize = 13;
  static const FontWeight cellTextWeight = FontWeight.w500;

  /// Of today's text and of a selected cell's.
  static const FontWeight cellMarkedTextWeight = FontWeight.w700;

  /// The accent behind today, and in the band between a range's ends.
  static const double todayWash = CalendarCellMetrics.todayTonalWash;
  static const double rangeWash = 0.16;

  /// Today in the ring style, and from the ring's edge to the fill of a cell
  /// that is selected too.
  static const double todayRingWidth = CalendarCellMetrics.todayRingWidth;
  static const double todayRingInset = 3.5;
  static const double outsideTextAlpha = CalendarCellMetrics.outsideTextAlpha;

  /// The pointer's tint: of `onSurface`, and of `onPrimary` over a fill.
  static const double hoverWash = CalendarCellMetrics.targetHover;
  static const double pressedWash = CalendarCellMetrics.targetPressed;

  /// The focus line, in `primary` inside a cell's edge. Round a selected cell,
  /// today's ring and every control of the time pad it is in `onSurface` and
  /// stands clear of the edge, as a [BorderSide.strokeAlign].
  static const double focusLineWidth = ShellMetrics.focusRingWidth;
  static const double selectedFocusAlign = ShellMetrics.toolbarFilledFocusAlign;

  /// The bar of a day that has events already, from the top of its row.
  static const Size busyBarSize = Size(14, 3);
  static const double busyBarTop = 30;

  /// The date grid's weeks, the same whatever the month, so that paging moves
  /// nothing under the pointer.
  static const int gridWeeks = 6;
  static const double gridHeight = gridWeeks * rowHeight;

  /// The weekdays over that grid, and the week numbers before it.
  static const double weekdayRowHeight = CalendarCellMetrics.weekdayRowHeight;
  static const double weekdayTextSize = CalendarCellMetrics.weekdayTextSize;
  static const double weekNumberWidth = CalendarCellMetrics.weekNumberWidth;
  static const double weekNumberTextSize = 11;

  /// What a month, a year and the list of the dates stand in: as tall as the
  /// month, so that going from one to another moves nothing. The others scroll.
  static const double dateViewHeight =
      pagingRowHeight + weekdayRowHeight + gridHeight;

  /// The grid of a year's months.
  static const int monthColumns = 3;
  static const int monthRows = 4;
  static const double monthCellWidth = 92;

  /// Kept free at each end of a month's stadium, whatever its name: one that is
  /// too long for the rest is drawn smaller.
  static const double monthCellPadding = 8;
  static const double monthsHeight = monthRows * rowHeight;

  /// The row that names the month or the year shown, between its chevrons.
  static const double pagingRowHeight = 36;
  static const double pagingTitleSize = 15;
  static const FontWeight pagingTitleWeight = FontWeight.w600;

  /// Before the title where it is a control; after it is the glyph's own air.
  static const double pagingTitlePadding = 6;

  /// The date window's switches, *Clear* beside its summary, and what each
  /// switch keeps free under it.
  static const double controlHeight = 28;
  static const double switchGap = 8;

  /// The lines the summary of a range or of several dates always has.
  static const int summaryLines = 2;

  /// Under the summary, over the switch of the views.
  static const double summaryGap = 4;

  /// Beside the word of *Clear*.
  static const EdgeInsets clearPadding = EdgeInsets.symmetric(horizontal: 8);

  /// Round what is wrong with a typed date: in line with the row's own text
  /// above it, and clear of the year below.
  static const EdgeInsets typedErrorPadding = EdgeInsets.fromLTRB(16, 4, 16, 4);

  /// The time pad's hour and minute. Their digits follow no text zoom.
  static Size get timePartSize =>
      MacLayout.active ? const Size(72, 52) : const Size(100, 84);
  static double get timePartRadius => MacLayout.active ? 10 : 16;
  static double get timeDigitSize => MacLayout.active ? 30 : 45;
  static const double timePartLineWidth = 2;

  /// The old value of the part that is typed into, until its first digit. The
  /// phone's is 2.5 : 1, under the 3 a large digit needs.
  static double get timeStaleAlpha => MacLayout.active ? 0.55 : 0.4;
  static Size get timeCaretSize =>
      MacLayout.active ? const Size(2, 28) : const Size(3, 44);

  /// The Mac's keys. The phone's are a share of the screen's height, and their
  /// text is of a size for each kind.
  static const double timeKeyHeight = 36;
  static const double timeKeyTextSize = 17;
  static const FontWeight timeKeyTextWeight = FontWeight.w500;
  static double get timeKeyGap => MacLayout.active ? 6 : 8;
  static double get timeKeyRadius => MacLayout.active ? 10 : 16;
  static double get timeKeyMaxTextScale =>
      MacLayout.active ? maxTextScale : 1.4;

  /// The half of the day beside the time while the pad only suggests it: as
  /// faint as 4.5 : 1 lets it be on the sheet's ground in light. The phone's is
  /// 2.8 : 1, and the gate is the owner's to lift.
  static double get timeSuggestedAlpha => MacLayout.active ? 0.62 : 0.45;

  /// The lines of what is wrong with a typed date, at the larger text zooms.
  static const int typedErrorLines = 2;

  /// How tall the Mac's month and year is at the most. A date window is placed
  /// for it, so that the step to it and back leaves the top where it was.
  static double monthYearHeight(TextScaler scaler) =>
      FormMetrics.headerHeight +
      FormMetrics.bodyTop +
      FormMetrics.entryRowHeight(scaler) +
      typedErrorPadding.vertical +
      typedErrorLines *
          scaler.scale(FormMetrics.captionSize) *
          (FormMetrics.captionLineHeight / FormMetrics.captionSize) +
      pagingRowHeight +
      monthsHeight +
      FormMetrics.bodyBottom;
}
