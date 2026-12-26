part of '../calendar_page.dart';

/// Where the grid stands and how much of the calendar it shows: one handler a
/// move, whether the header, the toolbar or the menu bar asks for it.
mixin _CalendarNavigation on _CalendarLinkedDate {
  /// Jumps to a date picked from the header title. The picker's wheels
  /// carry a day too, so this both focuses the month and selects the day —
  /// dispatching [SelectCalendarDay] so the panel below moves with it. Opens
  /// on the currently selected day.
  Future<void> _openMonthYearPicker(BuildContext context) =>
      _sheetGuard.run<void>(() => _monthYearPickerBody(context));

  Future<void> _monthYearPickerBody(BuildContext context) async {
    final bloc = context.read<CalendarBloc>();
    final state = bloc.state;
    if (state is! CalendarPageLoaded) return;
    final picked = await MonthYearPickerSheet.show(
      context,
      initialDate: state.selectedDay,
      firstDate: CalendarBounds.earliest,
      lastDate: CalendarBounds.latest,
      accent: _appearance.accentOr(Theme.of(context).colorScheme.primary),
    );
    if (picked == null) return;
    _linkedDate.picked(picked);
    bloc.add(
      SelectCalendarDay(
        day: picked,
        focusedDay: picked,
        source: CalendarSelectionSource.navigation,
      ),
    );
  }

  void _goToToday() {
    final today = DateTime.now();
    final normalized = DateTime.utc(today.year, today.month, today.day);
    _linkedDate.wentHome();
    // Home is shown as an arrival (D22): the focus move that follows finds
    // today's unit already recorded and reports nothing.
    final bloc = context.read<CalendarBloc>();
    if (bloc.state case CalendarPageLoaded(:final format)) {
      final home = _gridUnitOf(normalized, format, _appearance.weekStart);
      _linkedDate.shows(home.first, home.last, arrival: true);
    }
    bloc.add(
      SelectCalendarDay(
        day: normalized,
        focusedDay: normalized,
        source: CalendarSelectionSource.navigation,
      ),
    );
  }

  /// Turns the grid by [pages] of its format, onto the day the package itself
  /// focuses when one of them is swiped: the first of a month, the same
  /// weekday of a week. The selected day stays, as under a swipe.
  void _turnPage(int pages) {
    final bloc = context.read<CalendarBloc>();
    final state = bloc.state;
    if (state is! CalendarPageLoaded) return;
    final from = state.focusedDay;
    final to = switch (state.format) {
      CalendarFormat.month => DateTime.utc(from.year, from.month + pages),
      CalendarFormat.twoWeeks => DateTime.utc(
        from.year,
        from.month,
        from.day + pages * 2 * DateTime.daysPerWeek,
      ),
      CalendarFormat.week => DateTime.utc(
        from.year,
        from.month,
        from.day + pages * DateTime.daysPerWeek,
      ),
    };
    bloc.add(ChangeFocusedDay(focusedDay: CalendarBounds.clamp(to)));
  }

  void _changeFormat(CalendarFormat format) =>
      context.read<CalendarBloc>().add(ChangeCalendarFormat(format: format));
}
