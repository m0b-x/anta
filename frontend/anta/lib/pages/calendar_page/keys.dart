part of '../calendar_page.dart';

/// The keys on the Mac's grid. It is one stop for Tab, whose days the arrows
/// walk; while it has the keys, one day of the page it shows has them, its
/// line day.
mixin _CalendarKeys on _CalendarNavigation {
  static final Map<LogicalKeyboardKey, int> _daysByArrow = {
    LogicalKeyboardKey.arrowLeft: -1,
    LogicalKeyboardKey.arrowRight: 1,
    LogicalKeyboardKey.arrowUp: -DateTime.daysPerWeek,
    LogicalKeyboardKey.arrowDown: DateTime.daysPerWeek,
  };

  /// Follows the focus and what brought it, and the pages.
  @override
  void _handleGridFocus([FocusHighlightMode? _]) {
    final hasKeys = _gridKeys.hasPrimaryFocus;
    // Under a panel or a menu the grid stays the page's own focus, and has the
    // keys back as it had them. Gone from there, it may be Tab that returns.
    if (!hasKeys && _gridKeys.enclosingScope?.focusedChild != _gridKeys) {
      _keysByClick = false;
    }
    _gridFocus.value = (
      hasKeys: hasKeys,
      showsLine:
          hasKeys &&
          !_keysByClick &&
          FocusManager.instance.highlightMode == FocusHighlightMode.traditional,
      isTurning: _turningTo != null,
    );
  }

  /// Whether the grid shows the selected day, or the keys are taking it to that
  /// day's page. The header's arrows leave the day behind.
  bool _showsSelectedDay(CalendarPageLoaded state) =>
      _turningTo != null && _turnFollowsKeys ||
      _gridHolds(
        state.selectedDay,
        state.focusedDay,
        state.format,
        _appearance.weekStart,
      );

  /// The day that has the keys while the grid does: the selected one, or the
  /// page's own where that one is not shown.
  DateTime _lineDayOf(CalendarPageLoaded state) =>
      _showsSelectedDay(state) ? state.selectedDay : state.focusedDay;

  KeyEventResult _onGridKey(FocusNode _, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (event is KeyUpEvent ||
        keyboard.isMetaPressed ||
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed) {
      return KeyEventResult.ignored;
    }
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter) {
      final state = context.read<CalendarBloc>().state;
      if (event is KeyDownEvent && state is CalendarPageLoaded) {
        // Where the line is, if there is one: the header's arrows can have left
        // the selected day behind on a page that is not shown.
        _addEvent(
          context,
          _gridFocus.value.showsLine ? _lineDayOf(state) : state.selectedDay,
        );
      }
      return KeyEventResult.handled;
    }
    final days = _daysByArrow[key];
    if (days == null) return KeyEventResult.ignored;
    _keysByClick = false;
    _handleGridFocus();
    _walk(days);
    return KeyEventResult.handled;
  }

  /// Moves the selected day by [days], and the grid to the page that has the
  /// new one as a day of its own. Where the page shown does not hold the
  /// selected day, the first step is onto the page.
  void _walk(int days) {
    final state = context.read<CalendarBloc>().state;
    if (state is! CalendarPageLoaded ||
        _gridPages?.hasClients != true ||
        // The day must not move under a sheet on its way.
        _sheetGuard.isOpen) {
      return;
    }
    final CalendarPageLoaded(:selectedDay, :focusedDay, :format) = state;
    final weekStart = _appearance.weekStart;
    final page = _turningTo ?? _focusedPageOf(state);
    final shown = _dayOnPage(state, page);
    final day = _gridHolds(selectedDay, shown, format, weekStart)
        ? DateTime.utc(
            selectedDay.year,
            selectedDay.month,
            selectedDay.day + days,
          )
        : shown;
    if (day != CalendarBounds.clamp(day)) return;
    final target = _gridPageOf(day, format, weekStart);
    final isTurning = target != page || _turningTo != null;
    _linkedDate.picked(day);
    context.read<CalendarBloc>().add(
      SelectCalendarDay(
        day: day,
        // A day of another page would send the package there on its own.
        focusedDay: isTurning ? focusedDay : day,
        source: CalendarSelectionSource.grid,
      ),
    );
    if (!isTurning) return;
    // A turn on its way there goes on: begun anew by every step of a held key
    // it would never end.
    if (target != _turningTo) _slideTo(target);
    _turnFollowsKeys = true;
  }
}

/// Whether the page of [format] around [focused] has a cell for [day], one of
/// a neighbouring month's included.
bool _gridHolds(
  DateTime day,
  DateTime focused,
  CalendarFormat format,
  CalendarWeekStart weekStart,
) {
  final (:first, :last) = _gridUnitOf(focused, format, weekStart);
  if (format != CalendarFormat.month) {
    return !day.isBefore(first) && !day.isAfter(last);
  }
  return !day.isBefore(
        DateTime.utc(
          first.year,
          first.month,
          first.day - weekdayColumnOf(first, weekStart),
        ),
      ) &&
      !day.isAfter(
        DateTime.utc(
          last.year,
          last.month,
          last.day +
              DateTime.daysPerWeek -
              1 -
              weekdayColumnOf(last, weekStart),
        ),
      );
}
