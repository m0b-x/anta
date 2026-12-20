import 'package:flutter/foundation.dart' show setEquals;

import '../models/calendar_grid_filters.dart';
import '../models/calendar_link_plan.dart';
import '../models/calendar_view_links.dart';
import '../models/calendar_view_page.dart';
import 'category_allowlist.dart';

/// Plans a link edit so that it changes what no page shows (D19 of
/// `docs/calendar-linked-views-roadmap.md`), except through the Start-with
/// pick where the pages being joined differ (D10); §4.6 is the spec, case
/// by case.
///
/// Shared by `SettingsService.setCalendarViewLinks`, which stores the plan
/// in one transaction, and the link sheet, which reads `sides` to know
/// whether to ask.
abstract final class CalendarLinkEdit {
  /// The edit from [before] to [after] over the rows in [stored], the side
  /// holding [startWith] taken where sides differ — the preset where it is
  /// null or names a page outside them.
  ///
  /// Pure but for the category catalogue, read through [CategoryAllowlist].
  /// Null when a conversion the edit needs has no answer, no category being
  /// known: stored over an empty catalogue, a converted filter would hide
  /// nothing. Conversions are made only where needed, so a period-only edit,
  /// or one that leaves the filter groups as they were, is planned with no
  /// catalogue at all.
  static CalendarLinkPlan? plan({
    required CalendarViewLinks before,
    required CalendarViewLinks after,
    required CalendarLinkFilters stored,
    CalendarViewPage? startWith,
  }) {
    try {
      return _Planner(before, after, stored).plan(startWith);
    } on _NoAnswer {
      return null;
    }
  }
}

/// A conversion with no answer: it unwinds the whole plan, so no half of
/// one is ever stored.
final class _NoAnswer implements Exception {
  const _NoAnswer();
}

T _answer<T>(T? value) => value ?? (throw const _NoAnswer());

const _calendar = CalendarViewPage.calendar;
const _overview = CalendarViewPage.overview;
const _report = CalendarViewPage.report;

/// The pages that have a filter: Checks is never in a filter group of more
/// than itself, and has no filter for an edit to move.
const _filterPages = [_calendar, _overview, _report];

final class _Planner {
  _Planner(this.before, this.after, this.stored);

  final CalendarViewLinks before;
  final CalendarViewLinks after;
  final CalendarLinkFilters stored;

  CalendarGridFilters? _overviewShowed;

  /// What the plan writes to each row; null leaves the row as it is.
  CalendarGridFilters? _grid;
  CalendarGridFilters? _overviewRow;
  Set<String>? _reportList;

  /// What the Overview showed under [before]: the Calendar's narrowing axes
  /// in its group, else its own row, or its old list converted while the
  /// row is absent.
  CalendarGridFilters get overviewShowed =>
      _overviewShowed ??= before.filterOwnerOf(_overview) == _calendar
      ? stored.grid.narrowingAxes
      : stored.overview ??
            CalendarGridFilters(
              hiddenCategoryIds: _answer(
                CategoryAllowlist.hiddenOf(stored.overviewLegacy),
              ),
            );

  /// What the Calendar or the Overview showed under [before].
  CalendarGridFilters fullShowed(CalendarViewPage page) =>
      page == _calendar ? stored.grid : overviewShowed;

  /// What the Report showed under [before]: its own list alone, else its
  /// group's categories.
  Set<String> get reportShowed {
    final owner = before.filterOwnerOf(_report);
    if (owner == _report) return stored.report;
    return _answer(
      CategoryAllowlist.forReportOfHidden(fullShowed(owner).hiddenCategoryIds),
    );
  }

  /// What a side holding the Calendar or the Overview showed: the pages of
  /// one old group showed one filter, the Calendar's whole where it is one.
  CalendarGridFilters sideShowed(List<CalendarViewPage> side) =>
      fullShowed(side.contains(_calendar) ? _calendar : _overview);

  /// The owner's own side kept: only the Overview can owe its row then,
  /// when what it showed was the Calendar's and it now owns a group.
  void keepOwnSide(CalendarViewPage owner) {
    if (owner == _overview && before.filterOwnerOf(_overview) != _overview) {
      _overviewRow = overviewShowed.overviewStored;
    }
  }

  CalendarLinkPlan plan(CalendarViewPage? startWith) {
    var sides = const <CalendarLinkSide>[];
    CalendarViewPage? taken;
    final placed = <CalendarViewPage>{};
    for (final page in _filterPages) {
      if (!placed.add(page)) continue;
      final members = after.filterGroupOf(page);
      placed.addAll(members);
      final owner = after.filterOwnerOf(page);
      // Keyed by the old group's owner, which names that group; in page
      // order, so the sides come out ordered by their first page.
      final bySide = <CalendarViewPage, List<CalendarViewPage>>{};
      for (final member in _filterPages) {
        if (!members.contains(member)) continue;
        bySide.putIfAbsent(before.filterOwnerOf(member), () => []).add(member);
      }
      // One side takes what it showed. The Calendar owns every group it is
      // in, before as after, so only the Overview or the Report can come to
      // own what another page kept.
      if (bySide.length == 1) {
        if (bySide.keys.single == owner) continue;
        if (owner == _overview) {
          _overviewRow = overviewShowed.overviewStored;
        } else if (owner == _report) {
          _reportList = reportShowed;
        }
        continue;
      }
      final groupSides = bySide.values.toList();
      if (_allAgree(groupSides)) {
        keepOwnSide(owner);
        continue;
      }
      sides = [
        for (final side in groupSides)
          (pages: List.unmodifiable(side), filters: _filtersOf(side)),
      ];
      // Sides that differ hold the Calendar or the Overview, so the last
      // fallback is never reached.
      final side =
          _holding(sides, startWith) ??
          _onlyNarrowing(sides) ??
          _holding(sides, _calendar) ??
          _holding(sides, _overview) ??
          sides.first;
      taken = side.pages.first;
      _take(owner, side);
    }
    final grid = _grid;
    final overview = _overviewRow;
    final report = _reportList;
    return (
      links: after,
      grid: grid == stored.grid ? null : grid,
      overview: overview == stored.overview ? null : overview,
      report: report == null || setEquals(report, stored.report)
          ? null
          : report,
      sides: List.unmodifiable(sides),
      startWith: taken,
    );
  }

  /// The owner's row takes [side]'s filter: every narrowing axis of a side
  /// holding the Calendar or the Overview, the Calendar's layers and panel
  /// switch staying; a Report alone's categories into the owner's hidden
  /// set, its other axes as they stood.
  void _take(CalendarViewPage owner, CalendarLinkSide side) {
    if (side.pages.contains(owner)) {
      keepOwnSide(owner);
      return;
    }
    // A side holding the Calendar or the Overview that is not the owner's
    // own is the Overview's, joining the Calendar: in a group without the
    // Calendar the Overview is the owner.
    if (_isFull(side.pages)) {
      _grid = stored.grid.withNarrowingAxesOf(side.filters);
      return;
    }
    final own = fullShowed(owner);
    final hidden = _answer(
      CategoryAllowlist.hiddenWithReport(own.hiddenCategoryIds, reportShowed),
    );
    if (owner == _calendar) {
      _grid = stored.grid.copyWith(hiddenCategoryIds: hidden);
    } else {
      _overviewRow = own.copyWith(hiddenCategoryIds: hidden).overviewStored;
    }
  }

  CalendarGridFilters _filtersOf(List<CalendarViewPage> side) => _isFull(side)
      ? sideShowed(side).narrowingAxes
      : CalendarGridFilters(
          hiddenCategoryIds: _answer(
            CategoryAllowlist.hiddenWithReport(const {}, reportShowed),
          ),
        );

  bool _allAgree(List<List<CalendarViewPage>> sides) {
    for (var i = 0; i < sides.length; i++) {
      for (var j = i + 1; j < sides.length; j++) {
        if (!_agree(sides[i], sides[j])) return false;
      }
    }
    return true;
  }

  /// Whether two sides show the same: every narrowing axis equal, the
  /// hidden sets over the categories known now, so an id no category holds
  /// asks no question; a Report alone agrees when writing its list into the
  /// other side's hidden set would change nothing, whatever that side's
  /// other axes (D3). With no category known, hidden sets that are not equal
  /// count as differing: the edit then asks, and taking either side converts
  /// nothing.
  bool _agree(List<CalendarViewPage> a, List<CalendarViewPage> b) {
    if (!_isFull(a)) return _reportAgrees(b);
    if (!_isFull(b)) return _reportAgrees(a);
    final left = sideShowed(a).narrowingAxes;
    final right = sideShowed(b).narrowingAxes;
    if (left.copyWith(hiddenCategoryIds: const {}) !=
        right.copyWith(hiddenCategoryIds: const {})) {
      return false;
    }
    return CategoryAllowlist.sameShown(
      left.hiddenCategoryIds,
      right.hiddenCategoryIds,
    );
  }

  bool _reportAgrees(List<CalendarViewPage> full) {
    final hidden = sideShowed(full).hiddenCategoryIds;
    return setEquals(
      _answer(CategoryAllowlist.hiddenWithReport(hidden, reportShowed)),
      hidden,
    );
  }

  static bool _isFull(List<CalendarViewPage> side) =>
      side.contains(_calendar) || side.contains(_overview);

  static CalendarLinkSide? _holding(
    List<CalendarLinkSide> sides,
    CalendarViewPage? page,
  ) {
    for (final side in sides) {
      if (side.pages.contains(page)) return side;
    }
    return null;
  }

  /// The preset's first answer (M): the one side that narrows anything.
  static CalendarLinkSide? _onlyNarrowing(List<CalendarLinkSide> sides) {
    final narrowing = [
      for (final side in sides)
        if (side.filters.narrowingCount > 0) side,
    ];
    return narrowing.length == 1 ? narrowing.single : null;
  }
}
