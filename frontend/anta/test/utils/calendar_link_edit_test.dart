import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_link_plan.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/utils/calendar_link_edit.dart';
import 'package:anta/utils/category_allowlist.dart';

/// The link edit's plan (§4.6 of `docs/calendar-linked-views-roadmap.md`):
/// editing the links changes what no page shows (D19), except through the
/// Start-with pick where the pages joined differ (D10). The cases named by
/// §4.8 carry its words.
void main() {
  const calendar = CalendarViewPage.calendar;
  const overview = CalendarViewPage.overview;
  const report = CalendarViewPage.report;
  const checks = CalendarViewPage.checks;
  const filterPages = [calendar, overview, report];

  CalendarCategory category(
    String id, {
    bool fromPartner = false,
    bool isHidden = false,
    bool isBuiltIn = false,
  }) => CalendarCategory(
    id: id,
    name: id,
    colorValue: 0xFF1E88E5,
    iconKey: 'event',
    sortOrder: 0,
    isBuiltIn: isBuiltIn,
    isHidden: isHidden,
    fromPartner: fromPartner,
  );

  /// Mine: Other and Gym (built-ins), c0, and the archived c-old.
  /// Theirs: p0 shown, p2 hidden on this phone.
  void publish() {
    CalendarCategories.updateCache([
      category('other', isBuiltIn: true),
      category('gym', isBuiltIn: true),
      category('c0'),
      category('c-old', isHidden: true),
      category('p0', fromPartner: true),
      category('p2', fromPartner: true),
    ]);
    CalendarCategories.updatePartnerHidden({'p2'});
  }

  void unpublish() {
    CalendarCategories.updatePartnerHidden(const {});
    CalendarCategories.updateCache(const []);
  }

  const mineIds = ['other', 'gym', 'c0', 'c-old'];
  const knownIds = {...mineIds, 'p0'};

  setUp(publish);
  tearDown(unpublish);

  CalendarLinkFilters rows({
    CalendarGridFilters grid = CalendarGridFilters.none,
    CalendarGridFilters? overviewRow,
    Set<String> legacy = const {},
    Set<String> reportList = const {},
  }) => (
    grid: grid,
    overview: overviewRow?.overviewStored,
    overviewLegacy: legacy,
    report: reportList,
  );

  CalendarViewLinks filterLinks(
    List<(CalendarViewPage, CalendarViewPage)> pairs, {
    List<CalendarViewLink> others = const [],
  }) => CalendarViewLinks.of([
    for (final (a, b) in pairs) CalendarViewLink(a, b, filters: true),
    ...others,
  ]);

  /// The five ways three pages group. A period link with Checks rides on
  /// the group of three: it moves no filter.
  final groupings = <String, CalendarViewLinks>{
    'nobody linked': CalendarViewLinks.none,
    'Calendar+Overview': filterLinks([(calendar, overview)]),
    'Calendar+Report': filterLinks([(calendar, report)]),
    'Overview+Report': filterLinks([(overview, report)]),
    'all three': filterLinks(
      [(calendar, overview), (overview, report)],
      others: [CalendarViewLink(calendar, checks, period: true)],
    ),
  };

  // The oracle: what a page shows from stored rows under given links,
  // written again here from §4.6 rather than taken from the planner.

  CalendarGridFilters overviewShows(
    CalendarViewLinks links,
    CalendarLinkFilters stored,
  ) {
    if (links.filterGroupOf(overview).contains(calendar)) {
      return stored.grid.narrowingAxes;
    }
    return stored.overview ??
        CalendarGridFilters(
          hiddenCategoryIds: CategoryAllowlist.hiddenOf(stored.overviewLegacy)!,
        );
  }

  Set<String> reportShows(CalendarViewLinks links, CalendarLinkFilters stored) {
    final group = links.filterGroupOf(report);
    if (group.length == 1) return stored.report;
    final hidden = group.contains(calendar)
        ? stored.grid.hiddenCategoryIds
        : overviewShows(links, stored).hiddenCategoryIds;
    return CategoryAllowlist.forReportOfHidden(hidden)!;
  }

  CalendarLinkFilters applied(
    CalendarLinkFilters stored,
    CalendarLinkPlan plan,
  ) => (
    grid: plan.grid ?? stored.grid,
    overview: plan.overview ?? stored.overview,
    overviewLegacy: stored.overviewLegacy,
    report: plan.report ?? stored.report,
  );

  /// A filter as a page shows it: hiding an id no known category holds
  /// hides nothing.
  CalendarGridFilters shown(CalendarGridFilters filters) => filters.copyWith(
    hiddenCategoryIds: filters.hiddenCategoryIds
        .where(knownIds.contains)
        .toSet(),
  );

  /// A Report's list as it shows: the categories of mine it ticks. Two
  /// lists are compared by that, never as raw sets.
  Set<String> ticksMine(Set<String> list) => {
    for (final id in mineIds)
      if (list.isEmpty || list.contains(id)) id,
  };

  Set<String> mineNotTicked(Set<String> list) =>
      mineIds.toSet().difference(ticksMine(list));

  /// D19 and D10 together, for one edit: after it, every page of each group
  /// of [after] shows the group's value V in its own terms.
  ///
  /// V is what the group's pages showed when it has one side, or when its
  /// sides agree ([differ] false: the fixture says which); with sides that
  /// differ, the narrowing axes of the side taken, or with the Report taken
  /// the owner's own side's axes with the Report's categories in its hidden
  /// set. Answers the plan.
  CalendarLinkPlan expectKeeps(
    CalendarViewLinks before,
    CalendarViewLinks after,
    CalendarLinkFilters stored, {
    required bool differ,
    CalendarViewPage? startWith,
    String reason = '',
  }) {
    final plan = CalendarLinkEdit.plan(
      before: before,
      after: after,
      stored: stored,
      startWith: startWith,
    );
    expect(plan, isNotNull, reason: reason);
    expect(plan!.links, after, reason: reason);
    // The comparisons below hide Missed only on the Overview's side, so a
    // row that kept it would pass them.
    expect(
      plan.overview?.missedOnly,
      isNot(true),
      reason: '$reason: the Overview never stores Missed only',
    );
    final now = applied(stored, plan);

    CalendarGridFilters? fullBefore(CalendarViewPage page) => switch (page) {
      calendar => stored.grid,
      overview => overviewShows(before, stored),
      _ => null,
    };

    var joined = false;
    final seen = <CalendarViewPage>{};
    for (final page in filterPages) {
      if (seen.contains(page)) continue;
      final group = after.filterGroupOf(page);
      seen.addAll(group);
      final owner = after.filterOwnerOf(page);
      final sides = <CalendarViewPage, List<CalendarViewPage>>{};
      for (final member in filterPages) {
        if (!group.contains(member)) continue;
        sides.putIfAbsent(before.filterOwnerOf(member), () => []).add(member);
      }
      final overviewOwnsRow = after.filterOwnerOf(overview) == overview;
      CalendarGridFilters asOverview(CalendarGridFilters f) =>
          overviewOwnsRow ? f.copyWith(missedOnly: false) : f;

      if (sides.length == 1 || !differ) {
        for (final member in group) {
          final why = '$reason: $member keeps what it showed';
          switch (member) {
            case calendar:
              expect(shown(now.grid), shown(stored.grid), reason: why);
            case overview:
              expect(
                shown(asOverview(overviewShows(after, now))),
                shown(asOverview(overviewShows(before, stored))),
                reason: why,
              );
            default:
              expect(
                ticksMine(reportShows(after, now)),
                ticksMine(reportShows(before, stored)),
                reason: why,
              );
          }
        }
        continue;
      }

      joined = true;
      final groupSides = sides.values.toList();
      bool isFull(List<CalendarViewPage> side) =>
          side.contains(calendar) || side.contains(overview);
      CalendarGridFilters sideFilter(List<CalendarViewPage> side) =>
          isFull(side)
          ? fullBefore(
              side.contains(calendar) ? calendar : overview,
            )!.narrowingAxes
          : CalendarGridFilters(
              hiddenCategoryIds: mineNotTicked(reportShows(before, stored)),
            );
      List<CalendarViewPage>? holding(CalendarViewPage? page) {
        for (final side in groupSides) {
          if (side.contains(page)) return side;
        }
        return null;
      }

      // The sides the sheet offers are what each showed: a side that came
      // out of another group shows what it took from that group.
      expect(
        [for (final side in plan.sides) side.pages],
        groupSides,
        reason: '$reason: the sides offered',
      );
      for (final (i, side) in groupSides.indexed) {
        final offered = plan.sides[i].filters;
        expect(
          isFull(side)
              ? shown(offered)
              : offered.copyWith(
                  hiddenCategoryIds: offered.hiddenCategoryIds
                      .where(mineIds.contains)
                      .toSet(),
                ),
          isFull(side) ? shown(sideFilter(side)) : sideFilter(side),
          reason: '$reason: what $side showed',
        );
      }

      final narrowing = [
        for (final side in groupSides)
          if (sideFilter(side).narrowingCount > 0) side,
      ];
      final taken =
          holding(startWith) ??
          (narrowing.length == 1 ? narrowing.single : null) ??
          holding(calendar) ??
          holding(overview)!;
      expect(plan.startWith, taken.first, reason: reason);

      final CalendarGridFilters value;
      if (isFull(taken)) {
        value = sideFilter(taken);
      } else {
        final own = fullBefore(owner)!.narrowingAxes;
        value = own.copyWith(
          hiddenCategoryIds: CategoryAllowlist.hiddenWithReport(
            own.hiddenCategoryIds,
            reportShows(before, stored),
          ),
        );
      }
      for (final member in group) {
        final why = '$reason: $member shows the side taken, $taken';
        switch (member) {
          case calendar:
            expect(shown(now.grid.narrowingAxes), shown(value), reason: why);
            expect(
              now.grid.withNarrowingAxesOf(CalendarGridFilters.none),
              stored.grid.withNarrowingAxesOf(CalendarGridFilters.none),
              reason: '$why, its layers and panel switch kept',
            );
          case overview:
            expect(
              shown(asOverview(overviewShows(after, now))),
              shown(asOverview(value)),
              reason: why,
            );
          default:
            expect(
              ticksMine(reportShows(after, now)),
              ticksMine(
                CategoryAllowlist.forReportOfHidden(value.hiddenCategoryIds)!,
              ),
              reason: why,
            );
        }
      }
    }
    expect(plan.sides.isNotEmpty, joined, reason: '$reason: the sides');
    if (!joined) expect(plan.startWith, isNull, reason: reason);
    return plan;
  }

  /// Every page shows something else, under every grouping: every edit that
  /// joins sides has to ask.
  final differing = rows(
    grid: const CalendarGridFilters(
      hiddenCategoryIds: {'gym', 'p0', 'gone'},
      priorities: {1},
      missedOnly: true,
      showHolidays: false,
      showMoney: false,
      panelShowsAll: true,
    ),
    overviewRow: const CalendarGridFilters(
      hiddenCategoryIds: {'c0', 'p2'},
      timing: CalendarEventTiming.timed,
      hideEnded: true,
    ),
    legacy: {'gym'},
    reportList: {'other', 'c-old'},
  );

  /// No row at all: everything agrees.
  final empty = rows();

  /// One filter spelled three ways — the Calendar with an id no category
  /// holds, the Overview by its old list, the Report by its own list —
  /// so every side agrees.
  final agreeing = rows(
    grid: const CalendarGridFilters(
      hiddenCategoryIds: {'c0', 'gone'},
      showFasting: false,
    ),
    legacy: {'other', 'gym', 'c-old', 'p0'},
    reportList: {'other', 'gym', 'c-old'},
  );

  // The three below differ under every grouping too. Of mine the Calendar
  // hides {gym}; the Overview by its row {c0}, by the old list {c0, c-old}
  // ({other, gym, p0} ticked); the Report's lists hide all of mine, or all
  // but other. The Calendar alone narrows by priority, so no two full
  // sides agree, and no pair of hidden sets of mine is equal — a Report
  // derived from one group included.

  /// The Overview by its old list: its row absent, the list filtering.
  final overviewByOldList = rows(
    grid: differing.grid,
    legacy: {'other', 'gym', 'p0'},
    reportList: {'other'},
  );

  /// A Report list that admits nothing.
  final reportAdmitsNothing = rows(
    grid: differing.grid,
    overviewRow: differing.overview,
    reportList: {CategoryAllowlist.noCategory},
  );

  /// A Report list that names no category of mine: an id no category holds
  /// and a partner's.
  final reportNamesNoneOfMine = rows(
    grid: differing.grid,
    overviewRow: differing.overview,
    reportList: {'gone', 'p0'},
  );

  group('the table: five groupings, before × after', () {
    final fixtures = {
      'every page differs': (stored: differing, differ: true),
      'the Overview by its old list': (stored: overviewByOldList, differ: true),
      'a Report that admits nothing': (
        stored: reportAdmitsNothing,
        differ: true,
      ),
      'a Report that names none of mine': (
        stored: reportNamesNoneOfMine,
        differ: true,
      ),
      'no row stored': (stored: empty, differ: false),
      'one filter spelled three ways': (stored: agreeing, differ: false),
    };
    for (final MapEntry(key: name, value: fixture) in fixtures.entries) {
      test('$name: every page of every group shows its value, for every '
          'pick', () {
        var cases = 0;
        for (final MapEntry(key: from, value: before) in groupings.entries) {
          for (final MapEntry(key: to, value: after) in groupings.entries) {
            for (final startWith in [null, ...CalendarViewPage.values]) {
              final reason = '$from → $to, start with $startWith';
              final plan = expectKeeps(
                before,
                after,
                fixture.stored,
                differ: fixture.differ,
                startWith: startWith,
                reason: reason,
              );
              // An absent row is the old list still in force: an Overview
              // whose group the edit leaves as it was keeps it absent.
              if (fixture.stored.overview == null &&
                  before.filterOwnerOf(overview) == overview &&
                  setEquals(
                    before.filterGroupOf(overview),
                    after.filterGroupOf(overview),
                  )) {
                expect(plan.overview, isNull, reason: '$reason: the row');
              }
              cases++;
            }
          }
        }
        expect(cases, 25 * 5);
      });
    }

    test('a fixture that differs asks exactly where an edit joins sides', () {
      bool joins(CalendarViewLinks before, CalendarViewLinks after) =>
          filterPages.any(
            (page) =>
                after
                    .filterGroupOf(page)
                    .where(filterPages.contains)
                    .map(before.filterOwnerOf)
                    .toSet()
                    .length >
                1,
          );
      var asked = 0;
      for (final before in groupings.values) {
        for (final after in groupings.values) {
          final plan = CalendarLinkEdit.plan(
            before: before,
            after: after,
            stored: differing,
          )!;
          expect(plan.sides.isNotEmpty, joins(before, after));
          if (plan.sides.isNotEmpty) asked++;
        }
      }
      expect(asked, 13);
    });
  });

  group('the cases of §4.8', () {
    test('A link is removed: each page keeps the filter it showed', () {
      final plan = expectKeeps(
        groupings['Calendar+Overview']!,
        CalendarViewLinks.none,
        differing,
        differ: true,
      );
      expect(plan.grid, isNull);
      expect(plan.report, isNull);
      expect(plan.overview, differing.grid.overviewStored);
      expect(plan.overview!.priorities, {1});
      expect(plan.overview!.missedOnly, isFalse);
      expect(plan.sides, isEmpty);

      final fromThree = expectKeeps(
        groupings['all three']!,
        CalendarViewLinks.none,
        differing,
        differ: true,
      );
      expect(fromThree.overview, differing.grid.overviewStored);
      expect(fromThree.report, {'other', 'c0', 'c-old'});
      expect(fromThree.grid, isNull);
    });

    test('The Report leaves a filter group: its own list becomes what it '
        'derived from the group', () {
      final plan = expectKeeps(
        groupings['Calendar+Report']!,
        CalendarViewLinks.none,
        differing,
        differ: true,
      );
      expect(plan.report, {'other', 'c0', 'c-old'});
      expect(plan.grid, isNull);
      expect(plan.overview, isNull);

      final fromOverview = expectKeeps(
        groupings['Overview+Report']!,
        CalendarViewLinks.none,
        differing,
        differ: true,
      );
      expect(fromOverview.report, {'other', 'gym', 'c-old'});
      expect(fromOverview.overview, isNull);
    });

    test('The Calendar leaves a group of three (Overview ⇄ Report stays): '
        "the Overview's row takes the Calendar's narrowing axes", () {
      final plan = expectKeeps(
        groupings['all three']!,
        groupings['Overview+Report']!,
        differing,
        differ: true,
      );
      expect(plan.overview, differing.grid.overviewStored);
      expect(plan.grid, isNull);
      expect(plan.report, isNull);
      expect(plan.sides, isEmpty);
      expect(
        reportShows(groupings['Overview+Report']!, applied(differing, plan)),
        {'other', 'c0', 'c-old'},
      );
    });

    test('Two sides whose hidden sets differ only by ids no category holds: '
        'they agree, nothing is asked or written', () {
      final stored = rows(
        grid: const CalendarGridFilters(
          hiddenCategoryIds: {'gym', 'gone'},
          priorities: {3},
        ),
        overviewRow: const CalendarGridFilters(
          hiddenCategoryIds: {'gym', 'p2'},
          priorities: {3},
        ),
      );
      final plan = expectKeeps(
        CalendarViewLinks.none,
        groupings['Calendar+Overview']!,
        stored,
        differ: false,
      );
      expect(plan.sides, isEmpty);
      expect(plan.startWith, isNull);
      expect((plan.grid, plan.overview, plan.report), (null, null, null));
    });

    test('A Report whose list is empty joins a side that filters by priority '
        'and hides none of mine: they agree, the side\'s filter stands', () {
      final stored = rows(
        grid: const CalendarGridFilters(
          hiddenCategoryIds: {'p0'},
          priorities: {2},
        ),
        overviewRow: const CalendarGridFilters(priorities: {2}),
      );
      for (final after in [
        groupings['Calendar+Report']!,
        groupings['Overview+Report']!,
      ]) {
        final plan = expectKeeps(
          CalendarViewLinks.none,
          after,
          stored,
          differ: false,
        );
        expect(plan.sides, isEmpty);
        expect((plan.grid, plan.overview, plan.report), (null, null, null));
      }
    });

    test("Start with the Overview's filters while the Calendar shows Missed "
        'only: the group starts without it', () {
      final stored = rows(
        grid: const CalendarGridFilters(
          priorities: {1},
          missedOnly: true,
          showFasting: false,
          panelShowsAll: true,
        ),
        overviewRow: const CalendarGridFilters(
          hiddenCategoryIds: {'c0'},
          timing: CalendarEventTiming.allDay,
        ),
      );
      final plan = expectKeeps(
        CalendarViewLinks.none,
        groupings['Calendar+Overview']!,
        stored,
        differ: true,
        startWith: overview,
      );
      expect(plan.startWith, overview);
      expect(
        plan.grid,
        const CalendarGridFilters(
          hiddenCategoryIds: {'c0'},
          timing: CalendarEventTiming.allDay,
          showFasting: false,
          panelShowsAll: true,
        ),
      );
      expect(plan.overview, isNull);
    });

    test("Start with the Report's categories: the owner's hidden set takes "
        'them for my categories; its other axes, its layers and the '
        "partner's part stay", () {
      final plan = expectKeeps(
        CalendarViewLinks.none,
        groupings['Calendar+Report']!,
        differing,
        differ: true,
        startWith: report,
      );
      expect(plan.startWith, report);
      expect(
        plan.grid,
        differing.grid.copyWith(hiddenCategoryIds: {'gone', 'p0', 'gym', 'c0'}),
      );
      expect(plan.report, isNull);

      final overOverview = expectKeeps(
        CalendarViewLinks.none,
        groupings['Overview+Report']!,
        differing,
        differ: true,
        startWith: report,
      );
      expect(
        overOverview.overview,
        differing.overview!.copyWith(hiddenCategoryIds: {'p2', 'gym', 'c0'}),
      );
      expect(overOverview.grid, isNull);
    });

    test('A link edit while no category is known: no plan where a conversion '
        'is needed, a plan where none is', () {
      unpublish();
      final hiding = rows(
        grid: const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
        reportList: {'c0'},
      );
      expect(
        CalendarLinkEdit.plan(
          before: CalendarViewLinks.none,
          after: groupings['Calendar+Report']!,
          stored: hiding,
        ),
        isNull,
      );
      expect(
        CalendarLinkEdit.plan(
          before: groupings['Calendar+Report']!,
          after: CalendarViewLinks.none,
          stored: hiding,
        ),
        isNull,
      );
      expect(
        CalendarLinkEdit.plan(
          before: CalendarViewLinks.none,
          after: groupings['Calendar+Overview']!,
          stored: rows(grid: hiding.grid, legacy: {'c0'}),
          startWith: overview,
        ),
        isNull,
        reason: "the Overview's old list is converted",
      );

      // Two hidden sets compared need no conversion: they are told apart,
      // and either side is taken as it stands.
      final twoRows = rows(
        grid: hiding.grid,
        overviewRow: const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
      );
      final asked = CalendarLinkEdit.plan(
        before: CalendarViewLinks.none,
        after: groupings['Calendar+Overview']!,
        stored: twoRows,
      );
      expect(asked, isNotNull);
      expect(asked!.sides, isNotEmpty);
      expect(asked.startWith, calendar);
      expect((asked.grid, asked.overview, asked.report), (null, null, null));
      final overviewTaken = CalendarLinkEdit.plan(
        before: CalendarViewLinks.none,
        after: groupings['Calendar+Overview']!,
        stored: twoRows,
        startWith: overview,
      )!;
      expect(
        overviewTaken.grid,
        const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
      );
      expect((overviewTaken.overview, overviewTaken.report), (null, null));

      final periodOnly = CalendarLinkEdit.plan(
        before: groupings['Calendar+Report']!,
        after: filterLinks(
          [(calendar, report)],
          others: [CalendarViewLink(overview, checks, period: true)],
        ),
        stored: hiding,
      );
      expect(periodOnly, isNotNull);
      expect(
        (periodOnly!.grid, periodOnly.overview, periodOnly.report),
        (null, null, null),
      );

      for (final before in groupings.values) {
        for (final after in groupings.values) {
          final plan = CalendarLinkEdit.plan(
            before: before,
            after: after,
            stored: empty,
          );
          expect(plan, isNotNull);
          expect(plan!.sides, isEmpty);
          expect(plan.grid, isNull);
          expect(plan.report, isNull);
        }
      }
    });
  });

  group('the preset', () {
    test('the one side that narrows anything; a layer narrows nothing', () {
      final stored = rows(
        grid: const CalendarGridFilters(showHolidays: false),
        overviewRow: const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
      );
      final plan = expectKeeps(
        CalendarViewLinks.none,
        groupings['Calendar+Overview']!,
        stored,
        differ: true,
      );
      expect(plan.startWith, overview);
      expect(
        plan.grid,
        const CalendarGridFilters(
          hiddenCategoryIds: {'c0'},
          showHolidays: false,
        ),
      );

      final reportNarrows = expectKeeps(
        CalendarViewLinks.none,
        groupings['Calendar+Report']!,
        rows(
          grid: const CalendarGridFilters(showHolidays: false),
          reportList: {'other'},
        ),
        differ: true,
      );
      expect(reportNarrows.startWith, report);
      expect(
        reportNarrows.grid,
        const CalendarGridFilters(
          hiddenCategoryIds: {'gym', 'c0', 'c-old'},
          showHolidays: false,
        ),
      );
    });

    test("several narrow: the Calendar's side, else the Overview's", () {
      final both = expectKeeps(
        CalendarViewLinks.none,
        groupings['Calendar+Overview']!,
        rows(
          grid: const CalendarGridFilters(priorities: {1}),
          overviewRow: const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
        ),
        differ: true,
      );
      expect(both.startWith, calendar);
      expect((both.grid, both.overview, both.report), (null, null, null));

      final noCalendar = expectKeeps(
        CalendarViewLinks.none,
        groupings['Overview+Report']!,
        rows(
          overviewRow: const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
          reportList: {'other'},
        ),
        differ: true,
      );
      expect(noCalendar.startWith, overview);
      expect(
        (noCalendar.grid, noCalendar.overview, noCalendar.report),
        (null, null, null),
      );
    });

    test('a pick naming a page outside the sides is the preset', () {
      for (final startWith in [checks, report]) {
        final plan = expectKeeps(
          CalendarViewLinks.none,
          groupings['Calendar+Overview']!,
          differing,
          differ: true,
          startWith: startWith,
        );
        expect(plan.startWith, calendar);
        expect(plan.grid, isNull);
      }
    });

    test('the sides in page order, each with what it showed as narrowing '
        'axes', () {
      final plan = CalendarLinkEdit.plan(
        before: CalendarViewLinks.none,
        after: groupings['all three']!,
        stored: differing,
      )!;
      expect(
        [for (final side in plan.sides) side.pages],
        [
          [calendar],
          [overview],
          [report],
        ],
      );
      expect(
        [for (final side in plan.sides) side.filters],
        [
          differing.grid.narrowingAxes,
          differing.overview,
          const CalendarGridFilters(hiddenCategoryIds: {'gym', 'c0'}),
        ],
      );

      final twoAndOne = CalendarLinkEdit.plan(
        before: groupings['Overview+Report']!,
        after: groupings['all three']!,
        stored: differing,
        startWith: report,
      )!;
      expect(
        [for (final side in twoAndOne.sides) side.pages],
        [
          [calendar],
          [overview, report],
        ],
      );
      expect(twoAndOne.startWith, overview);
    });

    test('a side that comes out of another group offers what it took from '
        'that group', () {
      final reportFromCalendar = CalendarLinkEdit.plan(
        before: groupings['Calendar+Report']!,
        after: groupings['Overview+Report']!,
        stored: differing,
      )!;
      expect(
        [for (final side in reportFromCalendar.sides) side.pages],
        [
          [overview],
          [report],
        ],
      );
      expect(
        [for (final side in reportFromCalendar.sides) side.filters],
        [
          differing.overview!.narrowingAxes,
          const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
        ],
        reason:
            'the Report offers what it derived from the Calendar, not '
            'its old list',
      );

      final overviewFromCalendar = CalendarLinkEdit.plan(
        before: groupings['Calendar+Overview']!,
        after: groupings['Overview+Report']!,
        stored: differing,
      )!;
      expect(
        [for (final side in overviewFromCalendar.sides) side.pages],
        [
          [overview],
          [report],
        ],
      );
      expect(
        [for (final side in overviewFromCalendar.sides) side.filters],
        [
          differing.grid.narrowingAxes,
          const CalendarGridFilters(hiddenCategoryIds: {'gym', 'c0'}),
        ],
        reason: "the Overview offers the Calendar's narrowing axes",
      );
      expect(overviewFromCalendar.sides.first.filters.missedOnly, isTrue);
    });
  });

  group('nothing is written that equals what is stored', () {
    test('a row that already holds the value is left alone', () {
      final stored = rows(
        grid: differing.grid,
        overviewRow: differing.grid,
        reportList: {'c-old', 'c0', 'other'},
      );
      final plan = expectKeeps(
        groupings['all three']!,
        CalendarViewLinks.none,
        stored,
        differ: true,
      );
      expect((plan.grid, plan.overview, plan.report), (null, null, null));
    });

    test("the Report taken where it agrees with the Calendar's row, the "
        'Overview differing: the grid is left alone', () {
      final stored = rows(
        grid: const CalendarGridFilters(hiddenCategoryIds: {'gym'}),
        overviewRow: const CalendarGridFilters(hiddenCategoryIds: {'c0'}),
        reportList: {'other', 'c0', 'c-old'},
      );
      final plan = expectKeeps(
        CalendarViewLinks.none,
        groupings['all three']!,
        stored,
        differ: true,
        startWith: report,
      );
      expect(
        [for (final side in plan.sides) side.pages],
        [
          [calendar],
          [overview],
          [report],
        ],
      );
      expect(plan.startWith, report);
      expect(plan.grid, isNull);
    });

    test('an Overview whose row is absent and whose old list already says '
        'the value keeps the row absent', () {
      final stored = rows(
        legacy: {'other', 'gym', 'c-old', 'p0'},
        reportList: {'other'},
      );
      final plan = expectKeeps(
        CalendarViewLinks.none,
        groupings['Overview+Report']!,
        stored,
        differ: true,
        startWith: overview,
      );
      expect(plan.startWith, overview);
      expect(plan.overview, isNull);

      final reportTaken = expectKeeps(
        CalendarViewLinks.none,
        groupings['Overview+Report']!,
        stored,
        differ: true,
        startWith: report,
      );
      expect(
        reportTaken.overview,
        const CalendarGridFilters(hiddenCategoryIds: {'gym', 'c0', 'c-old'}),
      );
    });

    test('an absent Overview row that comes to own a group is written, even '
        'as nothing', () {
      final plan = expectKeeps(
        groupings['Calendar+Overview']!,
        CalendarViewLinks.none,
        empty,
        differ: false,
      );
      expect(plan.overview, CalendarGridFilters.none);
    });

    test('links unchanged plan the links alone', () {
      for (final links in groupings.values) {
        final plan = CalendarLinkEdit.plan(
          before: links,
          after: links,
          stored: differing,
          startWith: report,
        )!;
        expect(plan.links, links);
        expect((plan.grid, plan.overview, plan.report), (null, null, null));
        expect(plan.sides, isEmpty);
        expect(plan.startWith, isNull);
      }
    });
  });

  test('three separate sides joined at once, by two links and by three', () {
    final pairs = filterLinks([
      (calendar, overview),
      (overview, report),
      (calendar, report),
    ]);
    for (final after in [groupings['all three']!, pairs]) {
      for (final startWith in [null, ...CalendarViewPage.values]) {
        final plan = expectKeeps(
          CalendarViewLinks.none,
          after,
          differing,
          differ: true,
          startWith: startWith,
          reason: 'start with $startWith',
        );
        expect(plan.sides, hasLength(3));
      }
    }
  });
}
