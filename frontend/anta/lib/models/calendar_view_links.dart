import 'dart:convert';

import 'package:equatable/equatable.dart';

import 'calendar_view_page.dart';

/// Two calendar pages and what they share: their filter, their period, or
/// both (`docs/calendar-linked-views-roadmap.md` D1, D2).
///
/// The pair is held in [CalendarViewPage] order whichever way it was given,
/// so Overview ⇄ Calendar and Calendar ⇄ Overview are one link.
final class CalendarViewLink extends Equatable {
  /// The earlier of the two pages in [CalendarViewPage] order.
  final CalendarViewPage first;

  /// The later of the two pages.
  final CalendarViewPage second;

  /// Whether the two pages show one filter (D3, D17, D18): the group's
  /// owner keeps it and the others read and write that one.
  final bool filters;

  /// Whether the two pages share one date, each on its own scale (D4).
  final bool period;

  factory CalendarViewLink(
    CalendarViewPage a,
    CalendarViewPage b, {
    bool filters = false,
    bool period = false,
  }) => a.index <= b.index
      ? CalendarViewLink._(a, b, filters, period)
      : CalendarViewLink._(b, a, filters, period);

  const CalendarViewLink._(this.first, this.second, this.filters, this.period);

  /// Whether D15 allows the link: two different pages, at least one part
  /// shared, and no filter shared with Checks, which has none (D5).
  bool get isValid =>
      first != second &&
      (filters || period) &&
      !(filters && joins(CalendarViewPage.checks));

  /// Whether [page] is one of the two: what chaining walks (D16) and what
  /// keeps Filters off a link with Checks (D5).
  bool joins(CalendarViewPage page) => first == page || second == page;

  /// The page across the link from [page], which must be one of its two.
  CalendarViewPage otherOf(CalendarViewPage page) =>
      page == first ? second : first;

  /// Whether this link joins the same two pages as [other], whatever each
  /// shares.
  bool samePairAs(CalendarViewLink other) =>
      first == other.first && second == other.second;

  @override
  List<Object?> get props => [first, second, filters, period];
}

/// The links between the calendar's pages, as stored under
/// `SettingsKeys.calendarViewLinks`.
///
/// Every list this class holds keeps D15: a pair once, at least one part
/// per link, no Filters with Checks, at most [maxLinks]. It is kept in pair
/// order whatever order the links were given in, so two lists that link
/// the same pages the same way are equal — `CalendarLinks.configure` relies
/// on that for its no-op.
final class CalendarViewLinks extends Equatable {
  /// D15's cap. With four pages there are six pairs, so the cap binds only
  /// once a page is appended to [CalendarViewPage].
  static const int maxLinks = 6;

  /// What an absent or unreadable row reads as: every page as it was before
  /// links existed. [CalendarViewLinks.of] returns this one for an empty
  /// list, so "no links" is one value.
  static const CalendarViewLinks none = CalendarViewLinks._([]);

  /// Unmodifiable and in pair order, so equal lists compare equal.
  final List<CalendarViewLink> links;

  static const String _pagesKey = 'pages';
  static const String _shareKey = 'share';
  static const String _filtersPart = 'filters';
  static const String _periodPart = 'period';

  const CalendarViewLinks._(this.links);

  /// [links] with D15 applied: an invalid link is left out, a pair given
  /// twice keeps its first link, and past [maxLinks] the rest are dropped.
  factory CalendarViewLinks.of(Iterable<CalendarViewLink> links) {
    final kept = <CalendarViewLink>[];
    for (final link in links) {
      if (kept.length == maxLinks) break;
      if (!link.isValid || kept.any(link.samePairAs)) continue;
      kept.add(link);
    }
    if (kept.isEmpty) return none;
    kept.sort(_byPair);
    return CalendarViewLinks._(List.unmodifiable(kept));
  }

  static int _byPair(CalendarViewLink a, CalendarViewLink b) {
    final byFirst = a.first.index.compareTo(b.first.index);
    return byFirst != 0 ? byFirst : a.second.index.compareTo(b.second.index);
  }

  /// Whether no page is linked: the settings writer then deletes the key,
  /// so "never linked" and "every link removed" leave one absence.
  bool get isEmpty => links.isEmpty;

  /// The link joining [a] and [b], in either order, or null.
  CalendarViewLink? linkOf(CalendarViewPage a, CalendarViewPage b) {
    final pair = CalendarViewLink(a, b);
    for (final link in links) {
      if (link.samePairAs(pair)) return link;
    }
    return null;
  }

  /// These links with [link] in place of whatever its pair held before;
  /// an invalid [link] is left out as [CalendarViewLinks.of] leaves it.
  CalendarViewLinks withLink(CalendarViewLink link) =>
      CalendarViewLinks.of([link, ...links.where((l) => !l.samePairAs(link))]);

  /// These links without the one joining [a] and [b].
  CalendarViewLinks without(CalendarViewPage a, CalendarViewPage b) {
    final pair = CalendarViewLink(a, b);
    return CalendarViewLinks.of(links.where((l) => !l.samePairAs(pair)));
  }

  /// The pages sharing a filter with [page], itself included: links chain
  /// (D16), so Calendar ⇄ Overview and Overview ⇄ Report make one group of
  /// three. A page no filter link joins is a group of its own.
  Set<CalendarViewPage> filterGroupOf(CalendarViewPage page) =>
      _groupOf(page, (link) => link.filters);

  /// The pages sharing a period with [page], itself included; chained as
  /// [filterGroupOf] is.
  Set<CalendarViewPage> periodGroupOf(CalendarViewPage page) =>
      _groupOf(page, (link) => link.period);

  /// The page whose stored filter is [page]'s group's (§4.2, D18): the
  /// Calendar when it is in the group, otherwise the Overview. A page whose
  /// group is itself alone owns its own filter, so the Report unlinked is
  /// its own owner.
  CalendarViewPage filterOwnerOf(CalendarViewPage page) {
    final group = filterGroupOf(page);
    if (group.length == 1) return page;
    if (group.contains(CalendarViewPage.calendar)) {
      return CalendarViewPage.calendar;
    }
    // Checks shares no filter and the Report alone is a group of one, so a
    // group of two or more without the Calendar holds the Overview.
    return CalendarViewPage.overview;
  }

  Set<CalendarViewPage> _groupOf(
    CalendarViewPage page,
    bool Function(CalendarViewLink link) shares,
  ) {
    final group = {page};
    final pending = [page];
    while (pending.isNotEmpty) {
      final at = pending.removeLast();
      for (final link in links) {
        if (!shares(link) || !link.joins(at)) continue;
        final other = link.otherOf(at);
        if (group.add(other)) pending.add(other);
      }
    }
    return Set.unmodifiable(group);
  }

  /// One JSON list, a link an object:
  /// `[{"pages":["calendar","overview"],"share":["filters","period"]}]`.
  /// An empty list is never stored: the settings writer deletes the key.
  String encode() => jsonEncode([
    for (final link in links)
      {
        _pagesKey: [link.first.name, link.second.name],
        _shareKey: [
          if (link.filters) _filtersPart,
          if (link.period) _periodPart,
        ],
      },
  ]);

  /// Reads what [encode] wrote, tolerantly: a link naming a page this build
  /// does not know, sharing nothing it knows, or sharing Filters with
  /// Checks is dropped, and the others stay; anything that is not a JSON
  /// list reads as no links. A part a later build adds is ignored, so its
  /// link keeps the parts this build knows.
  static CalendarViewLinks decode(String? raw) {
    if (raw == null || raw.isEmpty) return none;
    final Object? json;
    try {
      json = jsonDecode(raw);
    } on FormatException {
      return none;
    }
    if (json is! List) return none;
    final pages = CalendarViewPage.values.asNameMap();
    final read = <CalendarViewLink>[];
    for (final entry in json) {
      if (entry is! Map) continue;
      final names = entry[_pagesKey];
      final share = entry[_shareKey];
      if (names is! List || names.length != 2 || share is! List) continue;
      final a = pages[names[0]];
      final b = pages[names[1]];
      if (a == null || b == null) continue;
      read.add(
        CalendarViewLink(
          a,
          b,
          filters: share.contains(_filtersPart),
          period: share.contains(_periodPart),
        ),
      );
    }
    return CalendarViewLinks.of(read);
  }

  @override
  List<Object?> get props => [links];
}
