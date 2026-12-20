part of '../calendar_overview_page.dart';

/// The overview's side of a shared period
/// (`docs/calendar-linked-views-roadmap.md` §4.3): it reports the unit its
/// mode shows — the year in the nav's title (D11), the month, the list's
/// week, month or year; a loose span reports nothing (D8) — and on arrival
/// shows the unit holding a date moved on another page.
///
/// What it does to adopt is a step: `_home` stays, nothing is persisted, and
/// the unit it lands on — clamped to the year scroll where it must be (D24)
/// — is recorded as an arrival, never reported, nor is the year scroll's
/// jump to it.
///
/// An adoption places every mode, not only the one showing: the list's
/// period takes the date whichever mode the page is revealed in, so what the
/// list shows afterwards never depends on that.
mixin _OverviewLinkedDate on _OverviewNavigation {
  /// Tells the follower what the mode shows. Every navigation calls it after
  /// its frame is set; the adopting paths pass [arrival].
  @override
  void _showLinked({bool arrival = false}) {
    if (!_settingsLoaded) return;
    switch (_mode) {
      case AgendaDayListMode.year:
        _linkedDate.shows(
          DateTime.utc(_year, 1, 1),
          DateTime.utc(_year, 12, 31),
          arrival: arrival,
        );
      case AgendaDayListMode.month:
        _linkedDate.shows(
          _month,
          DateTime.utc(_month.year, _month.month + 1, 0),
          arrival: arrival,
        );
      case AgendaDayListMode.list:
        // A unit by its natural bounds, never clipped to CalendarBounds: D21
        // reads its kind from its shape.
        final (first, last) = switch (_period) {
          OverviewWeekPeriod(:final start, :final end) => (start, end),
          OverviewMonthPeriod(:final first, :final last) => (first, last),
          OverviewYearPeriod(:final year) => (
            DateTime.utc(year, 1, 1),
            DateTime.utc(year, 12, 31),
          ),
          OverviewRollingPeriod() || OverviewCustomPeriod() => () {
            final span = _period.resolve(today: _today, yearBounds: _years);
            return (span.start, span.end);
          }(),
        };
        _linkedDate.shows(
          first,
          last,
          loose: _isLoose(_period),
          arrival: arrival,
        );
    }
  }

  static bool _isLoose(OverviewPeriod period) =>
      period is OverviewRollingPeriod || period is OverviewCustomPeriod;

  /// A change of mode is not a move (§4.3): on a page that shares a period
  /// Year or Month entered shows the unit holding the group's date, today's
  /// when it is none. Entering the list places nothing: the list's period
  /// is nobody's to rewrite from a mode change — a week looked away from is
  /// the same week on return, a home off today included, and a loose span
  /// stays (D8) — since an adoption and the page's own navigation in Year
  /// or Month already set it. A page that shares no period changes mode as
  /// it always has. Inside the mode change's own `setState`, before its
  /// recompute.
  @override
  void _takeLinkedMode() {
    if (!CalendarLinks.sharesPeriod(CalendarViewPage.overview)) return;
    if (_mode == AgendaDayListMode.list) return;
    _placeUnit(CalendarBounds.clamp(_linkedDate.date ?? _today));
  }

  /// Year and Month's Today slot: the group goes home (D22), and this page's
  /// home — today's year or month — is shown as an arrival, never a step.
  void _goHomeLinked() {
    _linkedDate.wentHome();
    if (_mode == AgendaDayListMode.year) {
      _linkedHomeYear = _today.year.clamp(
        _scrollYears.first,
        _scrollYears.last,
      );
      _goToYear(_today.year);
    } else {
      _goToMonth(AgendaMonthStore.monthOf(_today), home: true);
    }
  }

  /// The arrival of a page revealed by a pop, once its catch-up has run, or
  /// at the end of the row's trip the reveal came back into. Before the
  /// settings are in, the opening's own arrival ([_arriveOpening]) is still
  /// to come.
  @override
  void _arriveLinked() {
    if (!_settingsLoaded) return;
    switch (_linkedDate.arrive()) {
      case LinkedDateAdopt(:final day):
        _landLinked(() => _takeLinkedDay(day));
      case LinkedDateGoHome():
        _landLinked(_takeLinkedHome);
      case LinkedDateStay():
        break;
    }
  }

  /// The opening's arrival: the settings just taken, nothing laid out yet,
  /// so the fields alone — the rebuild that follows resolves, clamps and
  /// lands them as it does a stored period.
  void _arriveOpening() {
    switch (_linkedDate.arrive()) {
      case LinkedDateAdopt(:final day):
        _takeLinkedDay(day);
      case LinkedDateGoHome():
        _takeLinkedHome();
      case LinkedDateStay():
        break;
    }
  }

  /// Takes what [take] sets in one frame, resolved and landed as a step:
  /// the year scroll jumps (its report silenced), the month scrolls to its
  /// top, the list lands. [take] answers whether the mode's own unit moved;
  /// a period that changed under Year or Month still refolds the nav.
  void _landLinked(bool Function() take) {
    final period = _period;
    var moved = false;
    setState(() {
      moved = take();
      if (!moved && _period == period) return;
      if (moved && _mode == AgendaDayListMode.year) _resolveYear(_year);
      _recompute();
    });
    _showLinked(arrival: true);
    if (!moved) return;
    switch (_mode) {
      case AgendaDayListMode.year:
        _jumpToLinkedYear(_year);
      case AgendaDayListMode.month:
        _scrollMonthToTop();
      case AgendaDayListMode.list:
        _land();
    }
  }

  /// Jumps the year scroll onto an adopted [year], its report silenced. The
  /// scroll clamps to the span it last laid out, so a year the catch-up's
  /// events have just brought in waits for the layout that carries it —
  /// clamped now, the page would sit on its old last year (D24 clamps only
  /// what the page cannot show).
  void _jumpToLinkedYear(int year, {bool laidOut = false}) {
    if (!laidOut &&
        (year < _yearScroll.firstYear || year > _yearScroll.lastYear)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || _mode != AgendaDayListMode.year || _year != year) {
          return;
        }
        _jumpToLinkedYear(year, laidOut: true);
      });
      return;
    }
    _linkedArrival = true;
    try {
      _yearScroll.jumpToYear(year);
    } finally {
      _linkedArrival = false;
    }
  }

  /// A date moved on another page, the fields alone: the mode showing goes
  /// to the unit holding [date], and the list's period to its own kind
  /// holding it — a loose span gives way to the year (D8) — clamped to what
  /// the list's chevrons reach once the events' years are known
  /// ([OverviewPeriod.reachable], D24). Whether the mode showing moved.
  bool _takeLinkedDay(DateTime date) {
    final day = CalendarBounds.clamp(date);
    final known = _store != null;
    final period = _periodHolding(
      known ? OverviewPeriod.reachable(day, _years) : day,
    );
    _unplacedLinkedDay = known ? null : (day: day, period: period);
    if (_mode == AgendaDayListMode.list) return _placeList(period);
    final moved = _placeUnit(day);
    _period = period;
    return moved;
  }

  /// Places the list's period again once the first store has given the
  /// events' years: a date adopted before them was clamped to
  /// [CalendarBounds] alone, and its unit may lie where no chevron reaches
  /// (D24). Only while the list still shows what that adoption placed, and
  /// as an arrival, like the adoption itself. Inside [_rebuild], before the
  /// year the list opens Year mode on is derived.
  void _placeUnplacedLinked() {
    final unplaced = _unplacedLinkedDay;
    _unplacedLinkedDay = null;
    if (unplaced == null || _period != unplaced.period) return;
    final period = _periodHolding(
      OverviewPeriod.reachable(unplaced.day, _years),
    );
    if (period == _period) return;
    _period = period;
    if (_mode == AgendaDayListMode.list) _yearFromPeriod = true;
    _showLinked(arrival: true);
  }

  /// The group went home (D22): Year and Month on today's year and month,
  /// and the list on its home period, a loose one included — whichever mode
  /// is showing. Whether the mode showing moved.
  bool _takeLinkedHome() {
    _unplacedLinkedDay = null;
    if (_mode == AgendaDayListMode.list) return _placeList(_home);
    final moved = _placeUnit(_today);
    _period = _home;
    return moved;
  }

  /// [_period]'s own kind holding [day]: the week, the month or the year. A
  /// loose span gives way to the year (D8).
  OverviewPeriod _periodHolding(DateTime day) => switch (_period) {
    OverviewWeekPeriod() => OverviewPeriod.thisWeek(
      today: day,
      weekStart: _appearance.weekStart,
    ),
    OverviewMonthPeriod() => OverviewPeriod.thisMonth(today: day),
    OverviewYearPeriod() => OverviewYearPeriod(day.year),
    OverviewRollingPeriod() ||
    OverviewCustomPeriod() => OverviewYearPeriod(day.year),
  };

  /// Puts Year's year or Month's month on [day], the fields alone and the
  /// list's period untouched; whether it moved. Year clamps to the scroll's
  /// span once the events have given one (D24); before, the rebuild clamps.
  /// A day picked in a month the page leaves is dropped.
  bool _placeUnit(DateTime day) {
    if (_mode == AgendaDayListMode.year) {
      final year = _store == null
          ? day.year
          : day.year.clamp(_scrollYears.first, _scrollYears.last);
      final moved = year != _year || _yearFromPeriod;
      _year = year;
      _yearFromPeriod = false;
      return moved;
    }
    final month = AgendaMonthStore.monthOf(day);
    if (month == _month) return false;
    _month = month;
    _selectedDay = null;
    _year = _store == null
        ? day.year
        : day.year.clamp(_years.first, _years.last);
    _yearFromPeriod = false;
    return true;
  }

  /// Makes [period] the list's, and the year it opens Year mode on — at
  /// once when the events' years are known, otherwise by the rebuild, as a
  /// stored period's is. Whether it changed.
  bool _placeList(OverviewPeriod period) {
    if (period == _period) return false;
    _period = period;
    if (_store != null) {
      _year = _firstYearOf(period);
    } else if (period case OverviewYearPeriod(:final year)) {
      _year = year;
      _yearFromPeriod = false;
    } else {
      _yearFromPeriod = true;
    }
    return true;
  }
}
