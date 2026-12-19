import 'package:equatable/equatable.dart';

import '../models/calendar_view_links.dart';
import '../models/calendar_view_page.dart';

/// The links between the calendar's pages as the pages read them, and the
/// date each period group shares (`docs/calendar-linked-views-roadmap.md`
/// §4.1, §4.3).
///
/// A static facade like `FastingCalendar`, not a service: each page
/// configures it from its own one-statement settings read, since any of
/// them can be the first calendar surface of a process, and
/// `SettingsService.setCalendarViewLinks` republishes it. Nothing awaits
/// it, so `CalendarBloc._onLoad` waits on nothing new.
///
/// The shared dates live in memory only (D20): after a restart every page
/// opens on today. A page moves them only through a [LinkedDateFollower],
/// so the rule is written once.
abstract final class CalendarLinks {
  static CalendarViewLinks _links = CalendarViewLinks.none;
  static int _epoch = 0;

  /// The pages some period link joins: the one lookup an unlinked page
  /// pays.
  static Set<CalendarViewPage> _sharesPeriod = const {};

  /// Each period-linked page's group, named by its first page in
  /// [CalendarViewPage] order — the key its date is kept under.
  static Map<CalendarViewPage, CalendarViewPage> _periodGroup = const {};

  static final Map<CalendarViewPage, ({DateTime? date, int stamp})> _dates = {};

  /// Never reset, the epoch's moves included: a stamp names one move for
  /// the life of the process, so the stamp a follower last saw can never
  /// match a move it has not seen.
  static int _lastStamp = 0;

  static CalendarViewLinks get links => _links;

  /// Moves whenever the links change or are reset, and only then: what a
  /// page keys anything derived from [links] on. Every shared date is
  /// cleared with it.
  static int get epoch => _epoch;

  /// Replaces the links. A no-op when they are equal — every page's
  /// settings read calls this with what is almost always the same list, and
  /// a move here would clear the shared dates on every return. A change
  /// clears every shared date (§4.3), so no page follows a date a group
  /// that no longer exists set.
  static void configure(CalendarViewLinks links) {
    if (links == _links) return;
    _links = links;
    final groups = <CalendarViewPage, CalendarViewPage>{};
    for (final page in CalendarViewPage.values) {
      final group = links.periodGroupOf(page);
      if (group.length < 2) continue;
      groups[page] = CalendarViewPage.values.firstWhere(group.contains);
    }
    _periodGroup = Map.unmodifiable(groups);
    _sharesPeriod = Set.unmodifiable(groups.keys);
    _dates.clear();
    _epoch++;
  }

  /// Drops the links and every shared date.
  ///
  /// Part of the `DatabaseLifecycle` reset contract: the links are read
  /// from a settings row, so switching databases would otherwise keep the
  /// previous one's links joining the pages until each page read its
  /// settings again. Invoked from `SettingsService.reset`, beside
  /// `FastingCalendar.resetConfiguration`, for the same reason.
  static void resetConfiguration() {
    _links = CalendarViewLinks.none;
    _periodGroup = const {};
    _sharesPeriod = const {};
    _dates.clear();
    _epoch++;
  }

  /// Whether a period link joins [page] to another page.
  static bool sharesPeriod(CalendarViewPage page) =>
      _sharesPeriod.contains(page);

  /// The date [page]'s period group shares, date-only UTC; null means
  /// today and follows the clock — the date nobody moved, or one a Today or
  /// a step onto today's unit sent home — and is all a page with no period
  /// link ever reads. A page placing its unit on a change of scale reads
  /// it here.
  static DateTime? dateOf(CalendarViewPage page) =>
      _dates[_periodGroup[page]]?.date;

  /// Moves with every move of [dateOf]; 0 while nobody has moved it under
  /// the current links.
  static int stampOf(CalendarViewPage page) =>
      _dates[_periodGroup[page]]?.stamp ?? 0;

  /// Sets [page]'s group's date and returns the stamp it now carries. An
  /// unchanged date keeps its stamp unless [always]: Today sends the group
  /// home even when the date already is today (D22).
  static int _move(
    CalendarViewPage page,
    DateTime? date, {
    bool always = false,
  }) {
    final group = _periodGroup[page];
    if (group == null) return 0;
    final current = _dates[group];
    if (!always && (current?.date == date)) return current?.stamp ?? 0;
    final stamp = ++_lastStamp;
    _dates[group] = (date: date, stamp: stamp);
    return stamp;
  }
}

/// What a page does when it arrives ([LinkedDateFollower.arrive]).
sealed class LinkedDateArrival extends Equatable {
  const LinkedDateArrival();

  @override
  List<Object?> get props => const [];
}

/// Nothing to adopt: the page stays where it is.
final class LinkedDateStay extends LinkedDateArrival {
  const LinkedDateStay();
}

/// Show the unit holding [day] (date-only UTC), clamped where the page
/// cannot show it (D24); a loose span gives way to it (D8).
final class LinkedDateAdopt extends LinkedDateArrival {
  final DateTime day;

  const LinkedDateAdopt(this.day);

  @override
  List<Object?> get props => [day];
}

/// The group went home: show the page's own home period, a loose one
/// included (D22).
final class LinkedDateGoHome extends LinkedDateArrival {
  const LinkedDateGoHome();
}

/// One page instance's side of the shared date (§4.3): the one place the
/// rule is written, so each of the four pages only tells it what happened.
///
/// - [arrive] when the page opens and when it is revealed (`didPopNext`),
///   and do what it answers.
/// - [shows] whenever what the page shows changes — a step, a scroll, a
///   change of scale, format or mode, an alert's tap landing on a unit
///   (D25) — and with `arrival: true` for what [arrive] led to: the
///   opening unit, the unit holding an adopted date, home, or a clamp.
/// - [picked] for a tapped day, [wentHome] for Today.
///
/// Dates are date-only UTC; [shows] takes inclusive bounds, as
/// `CheckTimeframe`, `OverviewMonthPeriod.first` / `last` and
/// `OverviewCustomPeriod` hold them. A page with no period link reports
/// nothing, adopts nothing, and pays one set lookup per call.
final class LinkedDateFollower {
  LinkedDateFollower(this.page, {DateTime Function() clock = DateTime.now})
    : _clock = clock;

  final CalendarViewPage page;

  /// The page's own clock seam, so "today" here is the page's today.
  final DateTime Function() _clock;

  /// The last move this page made or adopted.
  int _seenStamp = 0;

  /// What the page last said it shows; null until it first says.
  ({DateTime first, DateTime last, bool loose})? _shown;

  /// Where the page should be as it opens or is revealed.
  ///
  /// It adopts when the group's date moved since this page last saw it —
  /// a fresh page after a move included — and adopting is never a report.
  /// With nothing to adopt it reports again what it shows, so the page on
  /// screen is always right: under links nobody has moved since they
  /// changed, a live page's unit becomes the group's date; one that adopted
  /// a date it had to clamp (D24) has nothing to say, and never writes the
  /// clamp back. A fresh page whose group nobody moved adopts nothing and
  /// opens on its own stored default.
  LinkedDateArrival arrive() {
    if (!CalendarLinks.sharesPeriod(page)) return const LinkedDateStay();
    final stamp = CalendarLinks.stampOf(page);
    if (stamp == 0) {
      final shown = _shown;
      if (shown != null) _report(shown);
      return const LinkedDateStay();
    }
    if (stamp == _seenStamp) return const LinkedDateStay();
    _seenStamp = stamp;
    final date = CalendarLinks.dateOf(page);
    return date == null ? const LinkedDateGoHome() : LinkedDateAdopt(date);
  }

  /// The page now shows `first .. last`, inclusive. A [loose] span — one
  /// no date can hold: Last 90 days, Last 12 months, All time, a custom
  /// span — reports nothing (D8). A unit reports when it changed and does
  /// not hold the group's date: the date moves into it by D21, keeping its
  /// place — the same month and day in another year, the same day in
  /// another month, the same offset in a span of days, so the same weekday
  /// in another week — clamped to the unit's last day; a unit holding today
  /// sends the date home. With [arrival] it is recorded and never reported:
  /// adopting, and the scroll or the rebuild it causes, is no move.
  ///
  /// Today on a page whose home is a unit is [wentHome] and then this, as a
  /// step: a home that is a unit is reported as one.
  void shows(
    DateTime first,
    DateTime last, {
    bool loose = false,
    bool arrival = false,
  }) {
    final shown = (first: _dayOf(first), last: _dayOf(last), loose: loose);
    if (shown == _shown) return;
    _shown = shown;
    if (arrival || !CalendarLinks.sharesPeriod(page)) return;
    _report(shown);
  }

  /// A tapped [day] is the date itself (D21); tapping today sends it home,
  /// and a day that already is the date moves nothing.
  void picked(DateTime day) {
    if (!CalendarLinks.sharesPeriod(page)) return;
    final today = _dayOf(_clock());
    final tapped = _dayOf(day);
    if (tapped == (CalendarLinks.dateOf(page) ?? today)) return;
    _seenStamp = CalendarLinks._move(page, tapped == today ? null : tapped);
  }

  /// Today: the group goes home, every page to its own home period, a
  /// loose one included (D22) — even when the date already is today, since
  /// a page may sit on a span it picked away from home.
  void wentHome() {
    if (!CalendarLinks.sharesPeriod(page)) return;
    _seenStamp = CalendarLinks._move(page, null, always: true);
  }

  void _report(({DateTime first, DateTime last, bool loose}) shown) {
    if (shown.loose) return;
    final today = _dayOf(_clock());
    final date = CalendarLinks.dateOf(page) ?? today;
    if (_holds(shown, date)) return;
    _seenStamp = CalendarLinks._move(
      page,
      _holds(shown, today) ? null : _keepPlace(date, shown),
    );
  }

  static bool _holds(
    ({DateTime first, DateTime last, bool loose}) unit,
    DateTime day,
  ) => !day.isBefore(unit.first) && !day.isAfter(unit.last);

  /// [date] moved into [unit] by D21. A unit is a year when it runs from
  /// January 1 to December 31 of one year and a month when it runs from a
  /// month's first day to its last; any other span — a week, the grid's
  /// two weeks — keeps the date's offset in days modulo its length.
  static DateTime _keepPlace(
    DateTime date,
    ({DateTime first, DateTime last, bool loose}) unit,
  ) {
    final first = unit.first;
    final last = unit.last;
    final oneYear = first.year == last.year;
    if (oneYear &&
        first.month == DateTime.january &&
        first.day == 1 &&
        last.month == DateTime.december &&
        last.day == 31) {
      return _clamped(first.year, date.month, date.day);
    }
    if (oneYear &&
        first.month == last.month &&
        first.day == 1 &&
        last.day == _lastDayOf(first.year, first.month)) {
      return _clamped(first.year, first.month, date.day);
    }
    final length = last.difference(first).inDays + 1;
    final offset = date.difference(first).inDays % length;
    return DateTime.utc(first.year, first.month, first.day + offset);
  }

  static DateTime _clamped(int year, int month, int day) {
    final lastDay = _lastDayOf(year, month);
    return DateTime.utc(year, month, day > lastDay ? lastDay : day);
  }

  static int _lastDayOf(int year, int month) =>
      DateTime.utc(year, month + 1, 0).day;

  static DateTime _dayOf(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day);
}
