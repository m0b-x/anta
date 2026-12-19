part of '../calendar_page.dart';

/// The grid's side of a shared period (`docs/calendar-linked-views-roadmap.md`
/// §4.3): it reports the month or week it shows, and on arrival follows a
/// date moved on another page with the month or week alone — the selected
/// day and the day panel stay (D23).
///
/// Every move it makes itself is recorded as an arrival before it is
/// dispatched, so the emit it causes reaches [_followUnit] as the unit
/// already shown and reports nothing.
///
/// The unit is the stored format's. The week the keyboard forces on the grid
/// is layout: the month the grid returns to is what the group follows.
mixin _CalendarLinkedDate on _CalendarNotices {
  /// Whether an alert's day is still to be served here: it wins over an
  /// adoption and reports itself (D25).
  bool get _occurrenceWaiting =>
      (!_initialTargetDone && widget.initialDay != null) ||
      AppNavigator.pendingCalendarOccurrence.value != null;

  /// [LinkedDateFollower.arrive] as the page opens, as it is revealed and
  /// once its settings read has configured the links; held for the first
  /// loaded state when the bloc has not loaded yet.
  @override
  void _arriveLinked() {
    var arrival = _linkedDate.arrive();
    if (_occurrenceWaiting) arrival = const LinkedDateStay();
    final state = context.read<CalendarBloc>().state;
    if (state is! CalendarPageLoaded) {
      // The read that follows an opening arrives again and finds nothing
      // new: what the opening answered still waits for the bloc.
      if (arrival is! LinkedDateStay || _pendingArrival == null) {
        _pendingArrival = arrival;
      }
      return;
    }
    _landLinked(state, arrival);
  }

  void _landLinked(CalendarPageLoaded state, LinkedDateArrival arrival) {
    _linkedFormat = state.format;
    _focusLinked(state, switch (arrival) {
      LinkedDateAdopt(:final day) => day,
      LinkedDateGoHome() => _linkedToday(),
      LinkedDateStay() => null,
    });
  }

  /// Moves the focus onto [day] when the unit shown does not hold it — the
  /// month or week alone, through `ChangeFocusedDay` — or, with no [day],
  /// keeps it; either way the unit the grid lands on is recorded as an
  /// arrival, never reported. A day the grid cannot show is clamped (D24):
  /// only a week that straddles [CalendarBounds]' edge can give one.
  void _focusLinked(CalendarPageLoaded state, DateTime? day) {
    final weekStart = _appearance.weekStart;
    final shown = _gridUnitOf(state.focusedDay, state.format, weekStart);
    final target = day == null ? null : CalendarBounds.clamp(day);
    if (target == null ||
        (!target.isBefore(shown.first) && !target.isAfter(shown.last))) {
      _linkedDate.shows(shown.first, shown.last, arrival: true);
      return;
    }
    final unit = _gridUnitOf(target, state.format, weekStart);
    _linkedDate.shows(unit.first, unit.last, arrival: true);
    context.read<CalendarBloc>().add(ChangeFocusedDay(focusedDay: target));
  }

  /// Where a linked grid stands after a change that is no move (§4.3) — of
  /// format, or of the day its weeks start on: the unit holding the group's
  /// date, today's when it is none. A page that shares no period stays
  /// where the package put it, as it always has.
  void _replaceLinked(CalendarPageLoaded state) => _focusLinked(
    state,
    CalendarLinks.sharesPeriod(CalendarViewPage.calendar)
        ? _linkedDate.date ?? _linkedToday()
        : null,
  );

  /// The settings read gave the weeks another first day: the weeks are
  /// counted anew. An arrival that landed before the read placed its week
  /// by the default.
  @override
  void _linkedWeekStartChanged() {
    final state = context.read<CalendarBloc>().state;
    if (state is CalendarPageLoaded) _replaceLinked(state);
  }

  /// A new focus or format in the bloc: a page or a swipe reports the unit
  /// it shows, a change of format re-places it ([_replaceLinked]).
  void _followUnit(CalendarPageLoaded state) {
    final pending = _pendingArrival;
    if (pending != null) {
      _pendingArrival = null;
      _landLinked(state, pending);
      return;
    }
    final formatChanged =
        _linkedFormat != null && _linkedFormat != state.format;
    _linkedFormat = state.format;
    if (formatChanged) {
      _replaceLinked(state);
      return;
    }
    final shown = _gridUnitOf(
      state.focusedDay,
      state.format,
      _appearance.weekStart,
    );
    _linkedDate.shows(shown.first, shown.last);
  }

  static DateTime _linkedToday() {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }
}

/// The days the grid shows around [focused] in [format], inclusive, as
/// `table_calendar` pages them: the month; the week holding the day from
/// [weekStart]; or the two weeks holding it, counted in pairs from the week
/// of [CalendarBounds.earliest] — the package's pages, not a pair starting
/// on the focused week.
({DateTime first, DateTime last}) _gridUnitOf(
  DateTime focused,
  CalendarFormat format,
  CalendarWeekStart weekStart,
) {
  final day = DateTime.utc(focused.year, focused.month, focused.day);
  switch (format) {
    case CalendarFormat.month:
      return (
        first: DateTime.utc(day.year, day.month, 1),
        last: DateTime.utc(day.year, day.month + 1, 0),
      );
    case CalendarFormat.week:
      final first = DateTime.utc(
        day.year,
        day.month,
        day.day - weekdayColumnOf(day, weekStart),
      );
      return (
        first: first,
        last: DateTime.utc(first.year, first.month, first.day + 6),
      );
    case CalendarFormat.twoWeeks:
      final earliest = CalendarBounds.earliest;
      final anchor = DateTime.utc(
        earliest.year,
        earliest.month,
        earliest.day - weekdayColumnOf(earliest, weekStart),
      );
      final pairs = day.difference(anchor).inDays ~/ 14;
      final first = DateTime.utc(
        anchor.year,
        anchor.month,
        anchor.day + pairs * 14,
      );
      return (
        first: first,
        last: DateTime.utc(first.year, first.month, first.day + 13),
      );
  }
}
