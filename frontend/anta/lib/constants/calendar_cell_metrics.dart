/// Geometry of the Mac Calendar's grid, whose rows share the window's height:
/// `docs/macos-calendar-spec.md`.
///
/// Plain constants, like `ShellMetrics`: nothing here is drawn outside the Mac
/// layout. The phone's cell keeps its numbers on `CalendarDayCell`.
abstract final class CalendarCellMetrics {
  /// The weekdays over the grid.
  static const double weekdayRowHeight = 24;
  static const double weekdayTextSize = 11;

  /// The week numbers' column before the seven.
  static const double weekNumberWidth = 28;
}
