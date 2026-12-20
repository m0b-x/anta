/// The calendar pages' links and the date each period group shares, with the
/// one helper that moves it: [LinkedDateFollower] lives beside
/// [CalendarLinks] because only this library can move a shared date.
library;

import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

import '../models/calendar_view_links.dart';
import '../models/calendar_view_page.dart';
import '../utils/event_agenda.dart';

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

  /// Each filter-linked page's group owner ([CalendarViewLinks.filterOwnerOf]):
  /// a group has one owner, so it also names the group.
  static Map<CalendarViewPage, CalendarViewPage> _filterOwner = const {};

  static final Map<CalendarViewPage, ({DateTime? date, int stamp})> _dates = {};

  /// Never reset, the epoch's moves included: a stamp names one move for
  /// the life of the process, so the stamp a follower last saw can never
  /// match a move it has not seen.
  static int _lastStamp = 0;

  /// What the pages last read from their settings, or what
  /// `setCalendarViewLinks` last wrote: the list the title's menu and the
  /// link sheet describe.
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
    _filterOwner = Map.unmodifiable({
      for (final page in CalendarViewPage.values)
        if (links.filterGroupOf(page).length > 1)
          page: links.filterOwnerOf(page),
    });
    _dates.clear();
    _epoch++;
  }

  /// Drops the links and every shared date.
  ///
  /// Part of the `DatabaseLifecycle` reset contract: the links are read
  /// from a settings row, so switching databases would otherwise keep the
  /// previous one's links joining the pages until each page read its
  /// settings again. Invoked from `SettingsService.reset`, beside
  /// `FastingCalendar.resetConfiguration`, for the same reason. With no
  /// link and no date it is a no-op, so a reset on a database that never
  /// linked a page moves no epoch (§4.8, "No link stored").
  static void resetConfiguration() {
    if (_links.isEmpty && _dates.isEmpty) return;
    _links = CalendarViewLinks.none;
    _periodGroup = const {};
    _sharesPeriod = const {};
    _filterOwner = const {};
    _dates.clear();
    _epoch++;
  }

  /// Whether a period link joins [page] to another page.
  static bool sharesPeriod(CalendarViewPage page) =>
      _sharesPeriod.contains(page);

  /// Whether one period group holds both [a] and [b], a chain of links
  /// included: the Overview's switch then hands the Report no period, since
  /// the two already share the date and the Report shows it on its own
  /// scale (D26).
  static bool samePeriodGroup(CalendarViewPage a, CalendarViewPage b) {
    final group = _periodGroup[a];
    return group != null && group == _periodGroup[b];
  }

  /// Whether a filter link joins [page] to another page.
  static bool sharesFilters(CalendarViewPage page) =>
      _filterOwner.containsKey(page);

  /// The page whose stored filter is [page]'s group's (§4.2): the Calendar
  /// when it is in the group, otherwise the Overview; null while no filter
  /// link joins [page].
  static CalendarViewPage? filterOwnerOf(CalendarViewPage page) =>
      _filterOwner[page];

  /// Whether one filter group holds both [a] and [b], a chain of links
  /// included: the Overview's switch then hands the Report no categories,
  /// since the Report already counts the group's (D26).
  static bool sameFilterGroup(CalendarViewPage a, CalendarViewPage b) =>
      sharesFilters(a) && filterOwnerOf(a) == filterOwnerOf(b);

  /// The date [page]'s period group shares, date-only UTC; null means
  /// today and follows the clock — the date nobody moved, or one a Today or
  /// a step onto today's unit sent home — and is all a page with no period
  /// link ever reads. A stored date whose day has come is settled to null at
  /// the group's next follower call (D33), so a page reads
  /// [LinkedDateFollower.date], never this.
  @visibleForTesting
  static DateTime? dateOf(CalendarViewPage page) =>
      _dates[_periodGroup[page]]?.date;

  /// Moves with every move of [dateOf]; 0 while nobody has moved it under
  /// the current links. A page asks its follower, never this.
  @visibleForTesting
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

  /// Turns [page]'s group's date into null once it is [today], keeping its
  /// stamp: the date being today and the group at rest are one state (D33),
  /// and nobody moved it, so a page that saw its last move adopts nothing.
  static void _settle(CalendarViewPage page, DateTime today) {
    final group = _periodGroup[page];
    final current = _dates[group];
    if (group == null || current == null || current.date != today) return;
    _dates[group] = (date: null, stamp: current.stamp);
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
  /// The group's date itself, never the page's unit: each page places it on
  /// its own scale (D4), and a page that has to clamp still knows where the
  /// date was.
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
/// - [arrive] when the page opens, when it is revealed (`didPopNext`) and
///   after a settings read of its own has configured the links — a read
///   that lands after the opening, or a row that changed under a page that
///   was never covered — and do what it answers.
/// - [shows] whenever what the page shows changes — a step, a scroll, an
///   alert's tap landing on a unit (D25) — and with `arrival: true` for
///   what the user did not move it to: the opening unit, the unit holding
///   an adopted date, home, a clamp, or the unit holding [date] after a
///   change of scale, format or mode.
/// - [picked] for a tapped day, [wentHome] for Today.
/// - [arrivalFailed] when what [arrive] answered could not be shown.
///
/// Only moves are reported (§4.3, rule 1): an arrival is recorded and
/// moves nobody, opened or revealed. Dates are date-only UTC; [shows] takes
/// inclusive bounds, as `CheckTimeframe`, `OverviewMonthPeriod.first` /
/// `last` and `OverviewCustomPeriod` hold them. A page with no period link
/// reports nothing, adopts nothing, and pays one set lookup per call.
final class LinkedDateFollower {
  LinkedDateFollower(this.page, {DateTime Function() clock = DateTime.now})
    : _clock = clock;

  /// The page this follower speaks for: the facade finds its group, and so
  /// the date it reads and moves, by it.
  final CalendarViewPage page;

  /// The page's own clock seam, so "today" here is the page's today.
  final DateTime Function() _clock;

  /// The last move this page made or adopted.
  int _seenStamp = 0;

  /// The move the last [arrive] answered with an adoption or a home; null
  /// when it answered Stay. What [arrivalFailed] owes again.
  int? _answeredStamp;

  /// The links this page last arrived under: a reveal under others may say
  /// again where the page stands, once ([arrive]).
  int _seenEpoch = CalendarLinks.epoch;

  /// The group's date as this page last knew it, after its own move or an
  /// adoption — what it puts back when new links have cleared the dates. Null
  /// when it knew none. While the page shares no period it is the day the
  /// user last tapped, kept until the user moves the page off it: the unit
  /// the page shows is then what it would say.
  DateTime? _carried;

  /// What the page last said it shows; null until it first says.
  ({DateTime first, DateTime last, bool loose})? _shown;

  /// Whether the user moved the page to [_shown], rather than it arriving
  /// there: only a move is said again under new links. An adoption and a
  /// Today clear it, since the page then stands where the group put it, even
  /// when that is the unit it already shows — whose re-telling [shows]
  /// ignores. While the page shares no period only a Today clears it: with
  /// no group to place the page, another scale, format or mode shows where
  /// the user stands, so a link made afterwards still starts from there.
  bool _shownMoved = false;

  /// The group's date, date-only UTC, for a page placing its unit after a
  /// change of scale, format or mode; null means today and follows the
  /// clock, and is all a page with no period link reads. A page reads the
  /// date here and nowhere else: a stored date whose day has come is
  /// settled against this page's clock first, so it reads as none (D33).
  DateTime? get date {
    if (!CalendarLinks.sharesPeriod(page)) return null;
    CalendarLinks._settle(page, _today());
    return CalendarLinks.dateOf(page);
  }

  /// Where the page should be as it opens or is revealed.
  ///
  /// It adopts when the group's date moved since this page last saw it — a
  /// fresh page after a move included — and adopting is never a report.
  /// Otherwise it stays: a page on its opening default or a clamp (D24)
  /// moves nobody, however often it is revealed. The one exception is the
  /// first arrival under new links while nobody has moved the date (§4.3,
  /// rule 3): the page puts back the date it carried over the edit, or else
  /// the unit the user had moved it to, so a link made while a page sits on
  /// another month starts from that page. An adoption or a home answered
  /// here ends that unit's being a move: the page is about to stand where
  /// the group put it, and a home shown as an arrival moves nobody.
  LinkedDateArrival arrive() {
    _answeredStamp = null;
    final newLinks = CalendarLinks.epoch != _seenEpoch;
    _seenEpoch = CalendarLinks.epoch;
    if (!CalendarLinks.sharesPeriod(page)) return const LinkedDateStay();
    final today = _today();
    CalendarLinks._settle(page, today);
    final stamp = CalendarLinks.stampOf(page);
    if (stamp == 0) {
      if (newLinks) _sayAgain(today);
      return const LinkedDateStay();
    }
    if (stamp == _seenStamp) return const LinkedDateStay();
    _seenStamp = _answeredStamp = stamp;
    _shownMoved = false;
    final date = _carried = CalendarLinks.dateOf(page);
    return date == null ? const LinkedDateGoHome() : LinkedDateAdopt(date);
  }

  /// The page could not show what the last [arrive] answered: the fold that
  /// followed an adoption or a home failed and put the old period back. The
  /// answer is owed again — the stamp it saw is forgotten, so the next
  /// [arrive] adopts the group's date as if this one had not asked; without
  /// it no later reveal would, and the page would sit off the group's date
  /// for good. A Stay owes nothing, nor does an answer the page has moved
  /// past since.
  void arrivalFailed() {
    final answered = _answeredStamp;
    _answeredStamp = null;
    if (answered == null || answered != _seenStamp) return;
    _seenStamp = 0;
  }

  /// The page now shows `first .. last`, inclusive. A unit is passed by its
  /// natural bounds — the whole week, month or year, never clipped to
  /// `CalendarBounds` — since D21 reads the unit's kind from its shape. A
  /// [loose] span — one no date can hold: Last 90 days, Last 12 months, All
  /// time, a custom span — reports nothing (D8). A unit reports when it
  /// changed and does not hold the group's date: the date moves into it by
  /// D21, keeping its place — the same month and day in another year, the
  /// same day in another month, the same offset in a span of days, so the
  /// same weekday in another week — clamped to the unit's last day; a unit
  /// holding today sends the date home. With [arrival] it is recorded and
  /// never reported: adopting, and the scroll or the rebuild it causes, is
  /// no move. Nor is a change of scale, format or mode: the unit the page
  /// then shows, the one holding [date], is passed with `arrival: true`,
  /// which is also what keeps a clamped page from writing its clamp back
  /// through such a change (D24). [last] before [first] asserts and is
  /// otherwise ignored.
  void shows(
    DateTime first,
    DateTime last, {
    bool loose = false,
    bool arrival = false,
  }) {
    final from = EventAgenda.dateOnly(first);
    final to = EventAgenda.dateOnly(last);
    assert(!to.isBefore(from), 'a span ends before it starts: $from .. $to');
    if (to.isBefore(from)) return;
    final shown = (first: from, last: to, loose: loose);
    if (shown == _shown) return;
    _shown = shown;
    if (!CalendarLinks.sharesPeriod(page)) {
      // With no group to place it, a change of scale, format or mode starts
      // from where the user stands, so an arrival here never ends a move.
      if (!arrival) _shownMoved = true;
      final carried = _carried;
      final keeps = carried != null && !loose && _holds(shown, carried);
      if (!arrival && !keeps) _carried = null;
      return;
    }
    _shownMoved = !arrival;
    final today = _today();
    CalendarLinks._settle(page, today);
    if (!arrival) _report(shown, today);
  }

  /// A tapped [day] is the date itself (D21); tapping today sends it home,
  /// and a day that already is the date moves nothing. On a page that shares
  /// no period the day is kept as where the page stands, so an alert's day
  /// served before the links were read, or a day tapped before a link was
  /// made, is what the group starts from ([arrive]).
  void picked(DateTime day) {
    final today = _today();
    final tapped = EventAgenda.dateOnly(day);
    final date = tapped == today ? null : tapped;
    if (!CalendarLinks.sharesPeriod(page)) {
      _carried = date;
      return;
    }
    CalendarLinks._settle(page, today);
    if (date == CalendarLinks.dateOf(page)) return;
    _seenStamp = CalendarLinks._move(page, date);
    _carried = date;
  }

  /// Today: the group goes home, every page to its own home period, a
  /// loose one included (D22) — even when the date already is today, since
  /// a page may sit on a span it picked away from home.
  ///
  /// The page then shows its home as an arrival — `shows(home, arrival:
  /// true)`, or `loose: true` — never as a step: a home that is a unit not
  /// holding today, shown as a step, would move the date into it. What the
  /// page showed stops being a move here, so a home it already showed is
  /// never said again under new links.
  void wentHome() {
    _carried = null;
    _shownMoved = false;
    if (!CalendarLinks.sharesPeriod(page)) return;
    _seenStamp = CalendarLinks._move(page, null, always: true);
  }

  /// Says once, under new links nobody has moved, where the page stands:
  /// the date it carried, or else the unit the user moved it to.
  void _sayAgain(DateTime today) {
    final carried = _carried;
    if (carried != null) {
      _seenStamp = CalendarLinks._move(page, carried == today ? null : carried);
      _carried = CalendarLinks.dateOf(page);
      return;
    }
    final shown = _shown;
    if (shown != null && _shownMoved) _report(shown, today);
  }

  void _report(
    ({DateTime first, DateTime last, bool loose}) shown,
    DateTime today,
  ) {
    if (shown.loose) return;
    final date = CalendarLinks.dateOf(page) ?? today;
    if (!_holds(shown, date)) {
      _seenStamp = CalendarLinks._move(
        page,
        _holds(shown, today) ? null : _keepPlace(date, shown),
      );
    }
    _carried = CalendarLinks.dateOf(page);
  }

  DateTime _today() => EventAgenda.dateOnly(_clock());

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
}
