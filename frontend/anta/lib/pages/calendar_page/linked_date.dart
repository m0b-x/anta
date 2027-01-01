part of '../calendar_page.dart';

/// The grid's side of a shared period (`docs/calendar-linked-views-roadmap.md`
/// §4.3): it reports the month or week it shows and the day selected in it,
/// and on arrival follows a date moved on another page with the month or
/// week alone — the selected day and the day panel stay (D23).
///
/// Every move it makes itself is recorded as an arrival before it is
/// dispatched, so the emit it causes reaches [_followUnit] as the unit
/// already shown and reports nothing. A day the user picks — on the grid,
/// in the picker, on an agenda row, or an alert's — is told at its call
/// site, since a tap on the day already selected changes no state; a
/// selection the bloc makes on its own, a created or restored event's day,
/// is told from the emit ([_standLinked]), where the call site's day is
/// told a second time and moves nothing.
///
/// Nothing is told while another page covers this one: a date must not move
/// under another page because an event was made from it. The arrival on the
/// way back says it — where the page stands when nobody moved the date
/// meanwhile; otherwise the group's date wins and the selection made under
/// the cover is passed over.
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
  /// loaded state when the bloc has not loaded yet. Not asked at all while
  /// an alert's day waits: the day wins (D25), and an adoption asked for
  /// now would be spent on a page that may leave the request standing for
  /// another calendar and never serve it.
  @override
  void _arriveLinked() {
    if (_occurrenceWaiting) return;
    final arrival = _linkedDate.arrive();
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

  /// A Stay says where the page stands ([_standLinked]); an adoption or
  /// home wins over whatever the bloc selected meanwhile, which is marked
  /// as told without being picked — or the next emit would pick it over
  /// the adopted date whenever both lie in one unit (D23).
  void _landLinked(CalendarPageLoaded state, LinkedDateArrival arrival) {
    final day = switch (arrival) {
      LinkedDateAdopt(:final day) => day,
      LinkedDateGoHome() => _linkedToday(),
      LinkedDateStay() => null,
    };
    if (day == null) {
      _standLinked(state);
      return;
    }
    _linkedFormat = state.format;
    _linkedSelection = EventAgenda.dateOnly(state.selectedDay);
    _focusLinked(state, day);
  }

  /// Moves the focus onto [day] when the unit shown does not hold it — the
  /// month or week alone, through `ChangeFocusedDay` — or, with no [day],
  /// keeps it; either way the unit the grid lands on is recorded as an
  /// arrival, never reported. A day the grid cannot show is clamped (D24):
  /// only a week that straddles [CalendarBounds]' edge can give one.
  void _focusLinked(CalendarPageLoaded state, DateTime? day) {
    final weekStart = _linkedWeekStart = _appearance.weekStart;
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

  /// A new focus, format or selection in the bloc: what an arrival that
  /// waited for the first loaded state answered, else where the page now
  /// stands ([_standLinked]).
  void _followUnit(CalendarPageLoaded state) {
    final pending = _pendingArrival;
    if (pending != null) {
      _pendingArrival = null;
      _landLinked(state, pending);
      return;
    }
    _standLinked(state);
  }

  /// Tells the follower where the grid stands: the selected day, when it
  /// moved since it was last told and the unit shown holds it, then the
  /// unit as a move, which reports only when it does not hold the date. A
  /// change of format or of the weeks' first day — met here, since every
  /// settings read ends in an arrival — re-places the grid instead
  /// ([_replaceLinked]): neither is a move, and a day selected meanwhile is
  /// told first, so the grid is placed on it.
  ///
  /// A page instance's first stand on a unit holding today is its opening
  /// default and is told as an arrival, so it moves nobody (§4.3, rule 1);
  /// a day other than today selected in it is still picked. A page that
  /// opens on a place kept from earlier in the session — the bloc's focus
  /// and selection outlive the page — says that place.
  ///
  /// Under a cover it says nothing: the arrival on the way back stands
  /// again, on whatever the bloc did meanwhile.
  void _standLinked(CalendarPageLoaded state) {
    if (_routeCovered) return;
    final opening = _linkedSelection == null;
    final weekStart = _appearance.weekStart;
    final layoutChanged =
        (_linkedFormat != null && _linkedFormat != state.format) ||
        (_linkedWeekStart != null && _linkedWeekStart != weekStart);
    _linkedFormat = state.format;
    _linkedWeekStart = weekStart;
    final selected = EventAgenda.dateOnly(state.selectedDay);
    final selectionMoved = selected != _linkedSelection;
    _linkedSelection = selected;
    final shown = _gridUnitOf(state.focusedDay, state.format, weekStart);
    final today = _linkedToday();
    final home = opening && _linkedHolds(shown, today);
    if (selectionMoved &&
        _linkedHolds(shown, selected) &&
        !(home && selected == today)) {
      _linkedDate.picked(selected);
    }
    if (layoutChanged) {
      _replaceLinked(state);
      return;
    }
    _linkedDate.shows(shown.first, shown.last, arrival: home);
  }

  static DateTime _linkedToday() => EventAgenda.dateOnly(DateTime.now());

  static bool _linkedHolds(
    ({DateTime first, DateTime last}) unit,
    DateTime day,
  ) => !day.isBefore(unit.first) && !day.isAfter(unit.last);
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
      final start = _gridStart(weekStart);
      final first = DateTime.utc(
        start.year,
        start.month,
        start.day + _gridPageOf(day, format, weekStart) * 14,
      );
      return (
        first: first,
        last: DateTime.utc(first.year, first.month, first.day + 13),
      );
  }
}

/// The number `table_calendar` gives the page that holds [focused] in
/// [format]: months are counted from that of [CalendarBounds.earliest], weeks
/// and pairs of them from [_gridStart].
int _gridPageOf(
  DateTime focused,
  CalendarFormat format,
  CalendarWeekStart weekStart,
) {
  final earliest = CalendarBounds.earliest;
  int daysIn() => DateTime.utc(
    focused.year,
    focused.month,
    focused.day,
  ).difference(_gridStart(weekStart)).inDays;
  return switch (format) {
    CalendarFormat.month =>
      (focused.year - earliest.year) * DateTime.monthsPerYear +
          focused.month -
          earliest.month,
    CalendarFormat.twoWeeks => daysIn() ~/ 14,
    CalendarFormat.week => daysIn() ~/ DateTime.daysPerWeek,
  };
}

/// The first day of the first week the grid shows.
DateTime _gridStart(CalendarWeekStart weekStart) {
  final earliest = CalendarBounds.earliest;
  return DateTime.utc(
    earliest.year,
    earliest.month,
    earliest.day - weekdayColumnOf(earliest, weekStart),
  );
}
