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
    // A turn under way has not told the bloc yet: to it today can be where it
    // stands already, and the grid would slide on.
    if (_turningTo != null) _slideTo(_gridPages!.page!.round());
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

  /// Turns the grid by [pages] of its format, from the page a turn under way
  /// is going to, so that quick presses all count. The selected day stays.
  ///
  /// It is the pages that move, as under a swipe and under the package's own
  /// arrows, and the bloc hears of the month they show. Told of the target
  /// first, it would hear of each month passed on the way as a step back.
  void _turnPage(int pages) {
    final grid = _gridPages;
    if (grid == null || !grid.hasClients) return;
    _slideTo((_turningTo ?? grid.page!.round()) + pages);
  }

  void _slideTo(int page) {
    final grid = _gridPages!;
    final position = grid.position;
    final last = (position.maxScrollExtent / position.viewportDimension)
        .round();
    final target = page.clamp(0, last);
    _turningTo = target;
    unawaited(
      grid
          .animateToPage(
            target,
            duration: _CalendarTable.turnDuration,
            curve: _CalendarTable.turnCurve,
          )
          // Also where another move ends it, which may be the next turn's.
          .whenComplete(() {
            if (_turningTo == target) _turningTo = null;
          }),
    );
  }

  /// Selects [day] from something in its cell as a click on the cell does,
  /// which the package answers and never hears of this one: a neighbouring
  /// month's day turns no page.
  void _selectInGrid(DateTime day) {
    final bloc = context.read<CalendarBloc>();
    final state = bloc.state;
    if (state is! CalendarPageLoaded) return;
    var focused = day;
    if (state.format == CalendarFormat.month) {
      final DateTime(:year, :month) = state.focusedDay;
      final first = DateTime.utc(year, month);
      final last = DateTime.utc(year, month + 1, 0);
      if (day.isBefore(first)) focused = first;
      if (day.isAfter(last)) focused = last;
    }
    _linkedDate.picked(day);
    bloc.add(
      SelectCalendarDay(
        day: day,
        focusedDay: focused,
        source: CalendarSelectionSource.grid,
      ),
    );
  }

  /// An event's title in a cell: its day, and its details by the road of its
  /// card in the day column.
  void _openTitle(BuildContext context, CalendarEvent event, DateTime day) {
    // The details refuse a second click by themselves; the day must not move
    // under them either.
    if (_sheetGuard.isOpen) return;
    _selectInGrid(day);
    unawaited(_sheets.openDetail(context, event, day));
  }

  /// "+N more": the day and the column that lists all of it.
  void _showDay(DateTime day) {
    _selectInGrid(day);
    DayColumnHidden.instance.value = false;
  }

  void _changeFormat(CalendarFormat format) =>
      context.read<CalendarBloc>().add(ChangeCalendarFormat(format: format));
}
