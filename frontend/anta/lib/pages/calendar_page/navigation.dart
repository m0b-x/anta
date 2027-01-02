part of '../calendar_page.dart';

/// Where the grid stands and how much of the calendar it shows: one handler a
/// move, whether the header, the toolbar or the menu bar asks for it.
mixin _CalendarNavigation on _CalendarLinkedDate {
  /// Jumps to a date picked from the header title. The picker's wheels
  /// carry a day too, so this both focuses the month and selects the day —
  /// dispatching [SelectCalendarDay] so the panel below moves with it. Opens
  /// on the currently selected day. [anchor] is the Mac's title, which it hangs
  /// below; the menu bar's command has none.
  Future<void> _openMonthYearPicker(
    BuildContext context, {
    BuildContext? anchor,
  }) => _sheetGuard.run<void>(() => _monthYearPickerBody(context, anchor));

  Future<void> _monthYearPickerBody(
    BuildContext context,
    BuildContext? anchor,
  ) async {
    final bloc = context.read<CalendarBloc>();
    final state = bloc.state;
    if (state is! CalendarPageLoaded) return;
    final picked = await MonthYearPickerSheet.show(
      context,
      anchor: anchor,
      side: FormPopoverSide.below,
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
    final bloc = context.read<CalendarBloc>();
    if (bloc.state case CalendarPageLoaded(:final format)) {
      final weekStart = _appearance.weekStart;
      // A grid on the move, by a turn or a swipe, may not have told the bloc
      // yet: to it today can be where it stands already, and the grid would
      // slide on.
      if (_gridMoves) _slideTo(_gridPageOf(normalized, format, weekStart));
      // Home is shown as an arrival (D22): the focus move that follows finds
      // today's unit already recorded and reports nothing.
      final home = _gridUnitOf(normalized, format, weekStart);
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
  /// is going to, so that quick presses all count, else from the page of the
  /// day in focus: the package is told of that one before it slides there. The
  /// selected day stays.
  ///
  /// It is the pages that move, as under a swipe and under the package's own
  /// arrows, and the bloc hears of the month they show. Told of the target
  /// first, it would hear of each month passed on the way as a step back.
  void _turnPage(int pages) {
    final state = context.read<CalendarBloc>().state;
    if (_gridPages?.hasClients != true || state is! CalendarPageLoaded) return;
    _slideTo((_turningTo ?? _focusedPageOf(state)) + pages);
  }

  int _focusedPageOf(CalendarPageLoaded state) =>
      _gridPageOf(state.focusedDay, state.format, _appearance.weekStart);

  bool get _gridMoves {
    final grid = _gridPages;
    return grid != null &&
        grid.hasClients &&
        grid.position.isScrollingNotifier.value;
  }

  void _slideTo(int page) {
    _turnFollowsKeys = false;
    final grid = _gridPages!;
    final position = grid.position;
    final last = (position.maxScrollExtent / position.viewportDimension)
        .round();
    final target = page.clamp(0, last);
    final turn = ++_turns;
    _setTurn(target);
    unawaited(
      grid
          .animateToPage(
            target,
            duration: _CalendarTable.turnDuration,
            curve: _CalendarTable.turnCurve,
          )
          // Also where another move ends it.
          .whenComplete(() => _endTurn(turn, target)),
    );
  }

  /// Until the bloc knows of [page] it is still where a turn is going: to a
  /// key held down the grid would stand on the page it came from.
  Future<void> _endTurn(int turn, int page) async {
    if (turn != _turns || !mounted) return;
    if (_gridMoves) _setTurn(null);
    final isThere = await _tellOfPage(page);
    if (turn != _turns || !mounted) return;
    _setTurn(null);
    // Caught on its way. Two fingers can take the page back, of which nobody is
    // told, and the day that has the keys is one of the page that stays.
    if (!isThere) setState(() {});
  }

  void _setTurn(int? page) {
    _turningTo = page;
    _handleGridFocus();
  }

  /// The day the package names on [page] when it turns there from the one of
  /// the day in focus, and that day itself on its own page.
  DateTime _dayOnPage(CalendarPageLoaded state, int page) {
    final pages = page - _focusedPageOf(state);
    final DateTime(:year, :month, :day) = state.focusedDay;
    if (pages == 0) return state.focusedDay;
    return CalendarBounds.clamp(switch (state.format) {
      CalendarFormat.month => DateTime.utc(year, month + pages),
      CalendarFormat.twoWeeks => DateTime.utc(year, month, day + pages * 14),
      CalendarFormat.week => DateTime.utc(year, month, day + pages * 7),
    });
  }

  /// Tells the bloc of [page] where the grid has come to rest on it and the
  /// package has not: it passes the page beside a date it slides to without a
  /// word, and a turn back to that one brings it no new page to tell of. Where
  /// the keys turned the page the selected day is in focus then, as after a
  /// click on it. Answers whether the grid rests there.
  Future<bool> _tellOfPage(int page) async {
    // What the bloc was told meanwhile moves the grid as it is built.
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || _gridMoves) return false;
    final grid = _gridPages!;
    final bloc = context.read<CalendarBloc>();
    final state = bloc.state;
    if (!grid.hasClients || grid.page != page || state is! CalendarPageLoaded) {
      return false;
    }
    final selected = state.selectedDay;
    if (_turnFollowsKeys &&
        _gridPageOf(selected, state.format, _appearance.weekStart) == page) {
      bloc.add(ChangeFocusedDay(focusedDay: selected));
      // The pages passed on the way were told as moves of their own.
      _linkedDate.picked(selected);
      return true;
    }
    if (page == _focusedPageOf(state)) return true;
    bloc.add(ChangeFocusedDay(focusedDay: _dayOnPage(state, page)));
    return true;
  }

  /// Keeps a slide on its way to its page when the grid's width changes under
  /// it, as when the day column or the sidebar comes or goes. A slide runs to
  /// a point in pages of the width it began with: on pages of another it ends
  /// decades away. It is ended on its page instead. A swipe finds its page
  /// anew by itself.
  bool _keepPageOverWidth(ScrollMetricsNotification notification) {
    final width = notification.metrics.viewportDimension;
    final isChanged = _gridWidth != null && _gridWidth != width;
    _gridWidth = width;
    if (!isChanged || !_gridMoves) return false;
    final grid = _gridPages!;
    final state = context.read<CalendarBloc>().state;
    final isSwipe =
        _turningTo == null &&
        grid.position.userScrollDirection != ScrollDirection.idle;
    if (isSwipe || state is! CalendarPageLoaded) return false;
    grid.jumpToPage(_turningTo ?? _focusedPageOf(state));
    return false;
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

  /// A click the grid answers, anywhere in it: the rest of its run is the
  /// grid's, whose next one adds an event on [addsOn], and so are the keys.
  /// These from the click and not from the press, which takes them from a field
  /// once all have heard it.
  void _takeClick({DateTime? addsOn}) {
    if (!MacLayout.active) return;
    final clicks = SecondClick.instance;
    _gridClick = (run: clicks.run, count: clicks.count, addsOn: addsOn);
    _keysByClick = true;
    if (_gridKeys.hasPrimaryFocus) {
      _handleGridFocus();
    } else {
      _gridKeys.requestFocus();
    }
  }

  /// An event's title in a cell: its day, and its details by the road of its
  /// card in the day column, beside the title, whose context [anchor] is.
  void _openTitle(
    BuildContext context,
    CalendarEvent event,
    DateTime day,
    BuildContext anchor,
  ) {
    // The details refuse a second click by themselves; the day must not move
    // under them either.
    if (_sheetGuard.isOpen) return;
    _takeClick();
    _selectInGrid(day);
    unawaited(_sheets.openDetail(context, event, day, anchor: anchor));
  }

  /// "+N more": the day, and the column, which in its Day mode lists all of
  /// it. Not under a sheet that is on its way, as in [_openTitle].
  void _showDay(DateTime day) {
    if (_sheetGuard.isOpen) return;
    _takeClick();
    _selectInGrid(day);
    // It can come up under the pointer.
    if (DayColumnHidden.instance.value) SecondClick.instance.spend();
    DayColumnHidden.instance.value = false;
  }

  /// A click on a day beside what its cell names, or a press held there. A day
  /// of a neighbouring month turns the page to it: the click meant the day, and
  /// nothing it opens has to stay under the pointer, as a title's details do.
  /// Not under a sheet that is on its way, as in [_openTitle].
  void _clickDay(DateTime day) {
    if (_sheetGuard.isOpen) return;
    final clicked = EventAgenda.dateOnly(day);
    _takeClick(addsOn: clicked);
    _linkedDate.picked(clicked);
    context.read<CalendarBloc>().add(
      SelectCalendarDay(
        day: clicked,
        focusedDay: clicked,
        source: CalendarSelectionSource.grid,
      ),
    );
  }

  /// Another click of the run the grid has answered. The one after a click on a
  /// day adds an event there; the day is that click's, for the page it has
  /// turned can have brought another one under the pointer.
  void _clickAgain() {
    final last = _gridClick!;
    final day = last.addsOn;
    if (day == null || SecondClick.instance.count != last.count + 1) return;
    _addEvent(context, day);
  }

  /// A right click on a day, or on an event in it. Neither turns the page: the
  /// menu stands at the day that was clicked.
  void _openDayMenu(DateTime day, Offset at) {
    if (_sheetGuard.isOpen) return;
    _takeClick();
    _selectInGrid(day);
    unawaited(_showAddMenu(context, day, at));
  }

  void _openTitleMenu(CalendarEvent event, DateTime day, Offset at) {
    if (_sheetGuard.isOpen) return;
    _takeClick();
    _selectInGrid(day);
    unawaited(_sheets.openMenu(context, event, day, at: at));
  }

  /// Shows [format] round the day in focus. A turn on its way has arrived for
  /// it: the bloc is not told of that day before the pages rest, and the one
  /// they came from would be shown again.
  void _changeFormat(CalendarFormat format) {
    final bloc = context.read<CalendarBloc>();
    final state = bloc.state;
    if (_turningTo case final page? when state is CalendarPageLoaded) {
      // Its page is one of the old format's.
      _turns++;
      _setTurn(null);
      bloc.add(
        ChangeFocusedDay(
          focusedDay: _turnFollowsKeys
              ? state.selectedDay
              : _dayOnPage(state, page),
        ),
      );
    }
    bloc.add(ChangeCalendarFormat(format: format));
  }
}
