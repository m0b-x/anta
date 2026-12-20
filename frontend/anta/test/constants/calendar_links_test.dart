import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_links.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';

/// The facade and the one helper the shared date's rule is written in
/// (`docs/calendar-linked-views-roadmap.md` §4.3). The cases named by §4.8
/// carry its words; the rest name D21, D22 and the arrival rules.
void main() {
  const calendar = CalendarViewPage.calendar;
  const overview = CalendarViewPage.overview;
  const report = CalendarViewPage.report;
  const checks = CalendarViewPage.checks;

  final calendarAndOverview = CalendarViewLinks.of([
    CalendarViewLink(calendar, overview, period: true),
  ]);

  // A Saturday; the page's clock seam, moved by the midnight cases.
  var now = DateTime(2026, 12, 19, 10);
  DateTime clock() => now;

  LinkedDateFollower follow(CalendarViewPage page) =>
      LinkedDateFollower(page, clock: clock);

  DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);

  /// [follower] shows the month [m] of [y], as a step.
  void month(
    LinkedDateFollower follower,
    int y,
    int m, {
    bool arrival = false,
  }) => follower.shows(day(y, m, 1), day(y, m + 1, 0), arrival: arrival);

  void year(LinkedDateFollower follower, int y, {bool arrival = false}) =>
      follower.shows(day(y, 1, 1), day(y, 12, 31), arrival: arrival);

  setUp(() {
    now = DateTime(2026, 12, 19, 10);
    CalendarLinks.resetConfiguration();
  });

  group('the facade', () {
    test('configure with equal links is a no-op: the epoch and the dates '
        'stay', () {
      CalendarLinks.configure(calendarAndOverview);
      final epoch = CalendarLinks.epoch;
      final page = follow(calendar)..arrive();
      month(page, 2026, 12, arrival: true);
      month(page, 2027, 3);

      CalendarLinks.configure(
        CalendarViewLinks.decode(calendarAndOverview.encode()),
      );

      expect(CalendarLinks.epoch, epoch);
      expect(CalendarLinks.dateOf(overview), day(2027, 3, 19));
    });

    test('configure with other links moves the epoch and clears every '
        'shared date', () {
      CalendarLinks.configure(calendarAndOverview);
      final page = follow(calendar)..arrive();
      month(page, 2026, 12, arrival: true);
      month(page, 2027, 3);
      final epoch = CalendarLinks.epoch;

      CalendarLinks.configure(
        calendarAndOverview.withLink(
          CalendarViewLink(report, checks, period: true),
        ),
      );

      expect(CalendarLinks.epoch, epoch + 1);
      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(CalendarLinks.stampOf(calendar), 0);
    });

    test('resetConfiguration drops the links and the dates and moves the '
        'epoch', () {
      CalendarLinks.configure(calendarAndOverview);
      final page = follow(calendar)..arrive();
      month(page, 2026, 12, arrival: true);
      month(page, 2027, 3);
      final epoch = CalendarLinks.epoch;

      CalendarLinks.resetConfiguration();

      expect(CalendarLinks.links, CalendarViewLinks.none);
      expect(CalendarLinks.sharesPeriod(calendar), false);
      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(CalendarLinks.epoch, epoch + 1);
    });

    test('resetConfiguration with nothing configured is a no-op: the epoch '
        'stays', () {
      final epoch = CalendarLinks.epoch;

      CalendarLinks.resetConfiguration();
      CalendarLinks.configure(CalendarViewLinks.none);

      expect(CalendarLinks.epoch, epoch);
    });

    test('a change of the filters part alone clears the dates; the moved '
        'page carries its date over it', () {
      CalendarLinks.configure(calendarAndOverview);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      final overviewPage = follow(overview);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      year(overviewPage, 2027, arrival: true);
      final epoch = CalendarLinks.epoch;

      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, overview, filters: true, period: true),
        ]),
      );
      expect(CalendarLinks.epoch, epoch + 1);
      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(CalendarLinks.stampOf(calendar), 0);

      expect(grid.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(calendar), day(2027, 3, 19));
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
    });

    test('a group shares one date: links chain (D16)', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, overview, period: true),
          CalendarViewLink(overview, checks, period: true),
        ]),
      );
      final page = follow(checks)..arrive();
      month(page, 2026, 12, arrival: true);
      month(page, 2027, 2);

      expect(CalendarLinks.dateOf(calendar), day(2027, 2, 19));
      expect(CalendarLinks.dateOf(report), isNull);
      expect(CalendarLinks.sharesPeriod(report), false);
    });
  });

  group('samePeriodGroup (D26)', () {
    test('a direct period link joins the two', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(overview, report, period: true),
        ]),
      );

      expect(CalendarLinks.samePeriodGroup(overview, report), true);
      expect(CalendarLinks.samePeriodGroup(report, overview), true);
      expect(CalendarLinks.samePeriodGroup(overview, calendar), false);
    });

    test('a chain joins them: Overview ⇄ Calendar and Calendar ⇄ Report', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(overview, calendar, period: true),
          CalendarViewLink(calendar, report, period: true),
        ]),
      );

      expect(CalendarLinks.samePeriodGroup(overview, report), true);
      expect(CalendarLinks.samePeriodGroup(overview, checks), false);
    });

    test('a filters-only link shares no period', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(overview, report, filters: true),
        ]),
      );

      expect(CalendarLinks.samePeriodGroup(overview, report), false);
    });

    test('two groups are not one', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, overview, period: true),
          CalendarViewLink(report, checks, period: true),
        ]),
      );

      expect(CalendarLinks.samePeriodGroup(overview, report), false);
      expect(CalendarLinks.samePeriodGroup(report, checks), true);
    });

    test('No link stored: no two pages share, nor a page with itself', () {
      expect(CalendarLinks.samePeriodGroup(overview, report), false);
      expect(CalendarLinks.samePeriodGroup(report, report), false);
    });

    test('the same page shares with itself only while it is linked', () {
      CalendarLinks.configure(calendarAndOverview);

      expect(CalendarLinks.samePeriodGroup(overview, overview), true);
      expect(CalendarLinks.samePeriodGroup(report, report), false);
    });
  });

  group('sameFilterGroup and the owner (§4.2, D26)', () {
    test('a direct filter link: the Overview owns a group without the '
        'Calendar', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(overview, report, filters: true),
        ]),
      );

      expect(CalendarLinks.sharesFilters(report), true);
      expect(CalendarLinks.sharesFilters(calendar), false);
      expect(CalendarLinks.sameFilterGroup(overview, report), true);
      expect(CalendarLinks.sameFilterGroup(report, overview), true);
      expect(CalendarLinks.filterOwnerOf(report), overview);
      expect(CalendarLinks.filterOwnerOf(calendar), isNull);
    });

    test('the chain Calendar ⇄ Overview ⇄ Report: the owner is the '
        'Calendar', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, overview, filters: true),
          CalendarViewLink(overview, report, filters: true),
        ]),
      );

      expect(CalendarLinks.sameFilterGroup(calendar, report), true);
      expect(CalendarLinks.filterOwnerOf(report), calendar);
      expect(CalendarLinks.filterOwnerOf(overview), calendar);
    });

    test('a period-only link shares no filter, and No link stored shares '
        'none', () {
      expect(CalendarLinks.sameFilterGroup(overview, report), false);
      expect(CalendarLinks.sameFilterGroup(report, report), false);

      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(overview, report, period: true),
        ]),
      );

      expect(CalendarLinks.sharesFilters(report), false);
      expect(CalendarLinks.sameFilterGroup(overview, report), false);
      expect(CalendarLinks.filterOwnerOf(report), isNull);
    });

    test('a reset drops the filter groups', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, report, filters: true),
        ]),
      );
      CalendarLinks.resetConfiguration();

      expect(CalendarLinks.sharesFilters(report), false);
      expect(CalendarLinks.filterOwnerOf(report), isNull);
    });
  });

  group('§4.8', () {
    test('No link stored: every page is as today; the facade is never '
        'moved', () {
      final epoch = CalendarLinks.epoch;
      final page = follow(calendar);

      expect(page.arrive(), const LinkedDateStay());
      month(page, 2026, 12, arrival: true);
      month(page, 2027, 3);
      page.picked(day(2027, 3, 4));
      page.wentHome();

      expect(page.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(CalendarLinks.stampOf(calendar), 0);
      expect(CalendarLinks.epoch, epoch);

      // What the page did unlinked lived in its follower alone, and Today
      // cleared it: a period link made now starts from nobody's date
      // (§4.3, rule 3), not from the day tapped before Today.
      CalendarLinks.configure(calendarAndOverview);
      expect(page.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(CalendarLinks.stampOf(calendar), 0);
    });

    test('A page with no period link reports nothing and adopts nothing: a '
        'filter link alone shares no date', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, overview, filters: true),
        ]),
      );
      final page = follow(calendar)..arrive();
      month(page, 2026, 12, arrival: true);
      month(page, 2027, 3);

      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(follow(overview).arrive(), const LinkedDateStay());

      // The move was remembered, not told: a period link made now starts
      // from the month the page was moved to (§4.3, rule 3).
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, overview, filters: true, period: true),
        ]),
      );
      expect(page.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(calendar), day(2027, 3, 19));
      expect(follow(overview).arrive(), LinkedDateAdopt(day(2027, 3, 19)));
    });

    test('A fresh page opens, nobody moved the date: its own stored '
        'default; nothing reported that moves the date', () {
      CalendarLinks.configure(calendarAndOverview);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      final overviewPage = follow(overview);

      expect(overviewPage.arrive(), const LinkedDateStay());
      // A stored default that does not hold today is still no report.
      year(overviewPage, 2025, arrival: true);

      expect(CalendarLinks.dateOf(overview), isNull);
      expect(CalendarLinks.stampOf(overview), 0);
    });

    test('A fresh page opens after a move: it adopts; a stored loose period '
        'gives way to the unit holding the date', () {
      CalendarLinks.configure(calendarAndOverview);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      final stamp = CalendarLinks.stampOf(calendar);

      expect(follow(overview).arrive(), LinkedDateAdopt(day(2027, 3, 19)));

      // The Overview's stored Last 90 days, recorded before it arrives.
      final overviewPage = follow(
        overview,
      )..shows(day(2026, 9, 21), day(2026, 12, 19), arrival: true, loose: true);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      year(overviewPage, 2027, arrival: true);

      expect(CalendarLinks.dateOf(overview), day(2027, 3, 19));
      expect(CalendarLinks.stampOf(overview), stamp);
      expect(overviewPage.arrive(), const LinkedDateStay());
    });

    test('Today pressed where the page\'s home is a unit that does not hold '
        'today: still home for everybody; the home is shown as an arrival '
        'and moves no date', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, overview, period: true),
          CalendarViewLink(overview, report, period: true),
        ]),
      );
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      final overviewPage = follow(overview);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      year(overviewPage, 2027, arrival: true);
      final reportPage = follow(report);
      expect(reportPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      month(reportPage, 2027, 3, arrival: true);

      // The Report's home is Last month: November, which does not hold
      // today.
      reportPage.wentHome();
      month(reportPage, 2026, 11, arrival: true);

      expect(CalendarLinks.dateOf(report), isNull);
      expect(grid.arrive(), const LinkedDateGoHome());
      expect(overviewPage.arrive(), const LinkedDateGoHome());
      expect(reportPage.arrive(), const LinkedDateStay());
    });

    test('A page steps back onto the unit holding today: the date is none; '
        'the others go home, the Overview back to its Last 90 days '
        '(D33)', () {
      CalendarLinks.configure(calendarAndOverview);
      final overviewPage = follow(overview)..arrive();
      overviewPage.shows(
        day(2026, 9, 21),
        day(2026, 12, 19),
        arrival: true,
        loose: true,
      );
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      year(overviewPage, 2027, arrival: true);

      month(grid, 2027, 2);
      month(grid, 2026, 12);

      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(overviewPage.arrive(), const LinkedDateGoHome());
      overviewPage.shows(
        day(2026, 9, 21),
        day(2026, 12, 19),
        arrival: true,
        loose: true,
      );
      final stamp = CalendarLinks.stampOf(calendar);
      expect(overviewPage.arrive(), const LinkedDateStay());
      expect(grid.arrive(), const LinkedDateStay());
      expect(CalendarLinks.stampOf(calendar), stamp);
    });

    test('A scroll of the Overview\'s years passes today\'s year: the date '
        'goes home on the way and takes today\'s place in the year the '
        'scroll lands on (D33)', () {
      CalendarLinks.configure(calendarAndOverview);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2025, 3);
      final overviewPage = follow(overview);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2025, 3, 19)));
      year(overviewPage, 2025, arrival: true);

      // Away from today's year the date keeps its place in each year passed.
      year(overviewPage, 2024);
      expect(CalendarLinks.dateOf(overview), day(2024, 3, 19));

      year(overviewPage, 2025);
      year(overviewPage, 2026);
      expect(CalendarLinks.dateOf(overview), isNull);
      year(overviewPage, 2027);
      year(overviewPage, 2028);

      expect(CalendarLinks.dateOf(overview), day(2028, 12, 19));
      expect(grid.arrive(), LinkedDateAdopt(day(2028, 12, 19)));
    });

    test('The day of a stored date arrives: the date is today, so it is '
        'none from then on and follows the clock', () {
      CalendarLinks.configure(calendarAndOverview);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      grid.picked(day(2026, 12, 21));
      final overviewPage = follow(overview);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2026, 12, 21)));
      year(overviewPage, 2026, arrival: true);
      final stamp = CalendarLinks.stampOf(calendar);

      now = DateTime(2026, 12, 21, 8);

      // Settled without a move: a page that saw it adopts nothing.
      expect(overviewPage.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(CalendarLinks.stampOf(calendar), stamp);
      // A page that never saw it goes home.
      expect(follow(overview).arrive(), const LinkedDateGoHome());

      // Tapping the day is tapping today: nothing moves.
      grid.picked(day(2026, 12, 21));
      expect(CalendarLinks.stampOf(calendar), stamp);

      // The date follows the clock: a step keeps the new today's place.
      month(grid, 2027, 1);
      expect(CalendarLinks.dateOf(calendar), day(2027, 1, 21));
    });

    test('A page sits on its opening default and another route is pushed '
        'over it and popped: nothing is reported; the default moves nobody, '
        'opened or revealed', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, report, period: true),
        ]),
      );
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      // The Report's stored March 2025.
      final reportPage = follow(report)..arrive();
      month(reportPage, 2025, 3, arrival: true);

      expect(reportPage.arrive(), const LinkedDateStay());
      expect(grid.arrive(), const LinkedDateStay());
      expect(reportPage.arrive(), const LinkedDateStay());

      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(CalendarLinks.stampOf(calendar), 0);
    });

    test('Today pressed on one page: the date is none and every page of the '
        'group goes home, a loose home included', () {
      CalendarLinks.configure(calendarAndOverview);
      final overviewPage = follow(overview)..arrive();
      overviewPage.shows(
        day(2026, 9, 21),
        day(2026, 12, 19),
        arrival: true,
        loose: true,
      );
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      year(overviewPage, 2027, arrival: true);

      grid.wentHome();
      month(grid, 2026, 12, arrival: true);

      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(overviewPage.arrive(), const LinkedDateGoHome());
      expect(grid.arrive(), const LinkedDateStay());
    });

    test('Today pressed while the date already is today still sends the '
        'group home (D22)', () {
      CalendarLinks.configure(calendarAndOverview);
      final overviewPage = follow(overview)..arrive();
      // A span picked away from a This year home: a pick reports nothing.
      overviewPage.shows(
        day(2026, 9, 21),
        day(2026, 12, 19),
        arrival: true,
        loose: true,
      );
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);

      grid.wentHome();

      expect(overviewPage.arrive(), const LinkedDateGoHome());
    });

    test('The Overview on Last 90 days, then the Calendar steps: on return '
        'the Overview shows the unit holding the date (D8)', () {
      CalendarLinks.configure(calendarAndOverview);
      final overviewPage = follow(overview)..arrive();
      year(overviewPage, 2026, arrival: true);
      overviewPage.shows(day(2026, 9, 21), day(2026, 12, 19), loose: true);
      expect(CalendarLinks.stampOf(overview), 0, reason: 'loose: no report');

      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);

      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
    });

    test('The date is outside the Overview\'s year scroll: it shows its '
        'nearest year and reports nothing (D24)', () {
      CalendarLinks.configure(calendarAndOverview);
      final overviewPage = follow(overview)..arrive();
      year(overviewPage, 2026, arrival: true);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2101, 1);
      final stamp = CalendarLinks.stampOf(calendar);

      expect(overviewPage.arrive(), LinkedDateAdopt(day(2101, 1, 19)));
      year(overviewPage, 2100, arrival: true);
      expect(CalendarLinks.dateOf(overview), day(2101, 1, 19));
      expect(CalendarLinks.stampOf(overview), stamp);

      // Revealed again with nothing new: the clamp is never written back.
      expect(overviewPage.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(overview), day(2101, 1, 19));
      expect(CalendarLinks.stampOf(overview), stamp);

      // Nor across a links edit: the date it held comes back, not 2100.
      CalendarLinks.configure(
        calendarAndOverview.withLink(
          CalendarViewLink(calendar, overview, filters: true, period: true),
        ),
      );
      expect(overviewPage.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(overview), day(2101, 1, 19));
      expect(overviewPage.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(overview), day(2101, 1, 19));
    });

    test('A mode change on a clamped page is passed as an arrival and '
        'leaves the date alone (D24)', () {
      CalendarLinks.configure(calendarAndOverview);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2101, 1);
      final stamp = CalendarLinks.stampOf(calendar);
      final overviewPage = follow(overview);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2101, 1, 19)));
      year(overviewPage, 2100, arrival: true);

      // Year to Month mode: January 2101 is out of reach too, so the page
      // shows its last month, clamped.
      expect(overviewPage.date, day(2101, 1, 19));
      month(overviewPage, 2100, 12, arrival: true);
      // And back to Year.
      year(overviewPage, 2100, arrival: true);

      expect(CalendarLinks.dateOf(overview), day(2101, 1, 19));
      expect(CalendarLinks.stampOf(overview), stamp);
      expect(overviewPage.arrive(), const LinkedDateStay());
    });

    test('The links are edited while the Overview sits clamped on its last '
        'year: the Overview puts back the date it held, not its clamp '
        '(D24)', () {
      CalendarLinks.configure(calendarAndOverview);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2101, 6);
      final overviewPage = follow(overview);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2101, 6, 19)));
      year(overviewPage, 2100, arrival: true);

      CalendarLinks.configure(
        calendarAndOverview.withLink(
          CalendarViewLink(overview, checks, period: true),
        ),
      );

      // The Overview is revealed first: its date, not the year it shows.
      expect(overviewPage.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(overview), day(2101, 6, 19));
      expect(grid.arrive(), LinkedDateAdopt(day(2101, 6, 19)));
      expect(follow(checks).arrive(), LinkedDateAdopt(day(2101, 6, 19)));
    });

    test('The Overview\'s mode, the Checks scale or the grid format changes: '
        'the new one shows the unit holding the date; the date stays', () {
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, checks, period: true),
          CalendarViewLink(calendar, overview, period: true),
        ]),
      );
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      final stamp = CalendarLinks.stampOf(calendar);

      // The grid in Week: the week holding Friday March 19, Monday first.
      expect(grid.date, day(2027, 3, 19));
      grid.shows(day(2027, 3, 15), day(2027, 3, 21), arrival: true);
      final checksPage = follow(checks);
      expect(checksPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      checksPage.shows(day(2027, 3, 15), day(2027, 3, 21), arrival: true);
      // Week to year on Checks.
      year(checksPage, checksPage.date!.year, arrival: true);
      final overviewPage = follow(overview);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      year(overviewPage, 2027, arrival: true);
      // Year to Month mode on the Overview.
      final date = overviewPage.date!;
      month(overviewPage, date.year, date.month, arrival: true);

      expect(CalendarLinks.dateOf(calendar), day(2027, 3, 19));
      expect(CalendarLinks.stampOf(calendar), stamp);
    });

    test('A link is made while a page sits on another month: dates are '
        'cleared; the first page revealed that the user had moved says where '
        'it stands and the others follow', () {
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      final overviewPage = follow(overview)..arrive();
      year(overviewPage, 2026, arrival: true);
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(overview, report, period: true),
        ]),
      );
      follow(report)
        ..arrive()
        ..shows(day(2026, 6, 1), day(2026, 6, 30), arrival: true)
        ..shows(day(2026, 7, 1), day(2026, 7, 31));
      expect(CalendarLinks.dateOf(overview), day(2026, 7, 19));

      CalendarLinks.configure(calendarAndOverview);
      expect(CalendarLinks.dateOf(overview), isNull);

      expect(grid.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(calendar), day(2027, 3, 19));
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
    });

    test('A link is made while the Calendar has another day of its own month '
        'selected: the group starts on that day', () {
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      grid.picked(day(2026, 12, 25));

      CalendarLinks.configure(calendarAndOverview);

      expect(grid.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(calendar), day(2026, 12, 25));
      expect(follow(overview).arrive(), LinkedDateAdopt(day(2026, 12, 25)));
    });

    test('A live page revealed under a new epoch adopts nothing and says '
        'the unit the user moved it to; one on a loose arrival says '
        'nothing', () {
      final overviewPage = follow(overview)..arrive();
      overviewPage.shows(
        day(2026, 9, 21),
        day(2026, 12, 19),
        arrival: true,
        loose: true,
      );
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);

      CalendarLinks.configure(calendarAndOverview);

      expect(overviewPage.arrive(), const LinkedDateStay());
      expect(CalendarLinks.stampOf(overview), 0);
      expect(grid.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(overview), day(2027, 3, 19));
    });

    test('A link is removed: dates cleared; each page stays where it is', () {
      CalendarLinks.configure(calendarAndOverview);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      final overviewPage = follow(overview)..arrive();
      year(overviewPage, 2027, arrival: true);

      CalendarLinks.configure(CalendarViewLinks.none);

      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(grid.arrive(), const LinkedDateStay());
      expect(overviewPage.arrive(), const LinkedDateStay());
      month(grid, 2027, 4);
      expect(CalendarLinks.stampOf(calendar), 0);
    });

    test('Midnight passes: a date of none follows the clock', () {
      CalendarLinks.configure(calendarAndOverview);
      now = DateTime(2026, 12, 31, 23, 59);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);

      now = DateTime(2027, 1, 1, 0, 1);
      // This month rolls, as now: January holds the new today.
      month(grid, 2027, 1);
      expect(CalendarLinks.dateOf(calendar), isNull);

      // A step keeps the new today's place.
      month(grid, 2027, 2);
      expect(CalendarLinks.dateOf(overview), day(2027, 2, 1));
    });
  });

  group('D21: a step keeps the date\'s place', () {
    late LinkedDateFollower page;

    setUp(() {
      CalendarLinks.configure(calendarAndOverview);
      page = follow(calendar)..arrive();
      month(page, 2026, 12, arrival: true);
    });

    test('a year step keeps the month and the day', () {
      year(page, 2029);
      expect(CalendarLinks.dateOf(calendar), day(2029, 12, 19));
    });

    test('a month step keeps the day, clamped to the month', () {
      page.picked(day(2026, 12, 31));
      month(page, 2027, 2);
      expect(CalendarLinks.dateOf(calendar), day(2027, 2, 28));
    });

    test('a year step from February 29 clamps to the 28th', () {
      page.picked(day(2028, 2, 29));
      year(page, 2027);
      expect(CalendarLinks.dateOf(calendar), day(2027, 2, 28));
    });

    test('a week step keeps the weekday', () {
      // Saturday the 19th, weeks from Monday.
      page.shows(day(2027, 3, 1), day(2027, 3, 7));
      final moved = CalendarLinks.dateOf(calendar)!;
      expect(moved, day(2027, 3, 6));
      expect(moved.weekday, DateTime.saturday);
    });

    test('a week across a year boundary keeps the weekday', () {
      // Monday December 28 to Sunday January 3.
      page.shows(day(2026, 12, 28), day(2027, 1, 3));
      final moved = CalendarLinks.dateOf(calendar)!;
      expect(moved, day(2027, 1, 2));
      expect(moved.weekday, DateTime.saturday);
    });

    test('the 31st into a 30-day month clamps to the 30th', () {
      page.picked(day(2026, 12, 31));
      month(page, 2027, 4);
      expect(CalendarLinks.dateOf(calendar), day(2027, 4, 30));
    });

    test('on a DST day, local bounds and a local clock keep the place', () {
      // Sunday March 28 2027, the clocks' change in the EU.
      now = DateTime(2027, 3, 28, 12);
      final weekPage = follow(overview)..arrive();
      weekPage.shows(
        DateTime(2027, 3, 22),
        DateTime(2027, 3, 28),
        arrival: true,
      );

      weekPage.shows(DateTime(2027, 3, 29), DateTime(2027, 4, 4));
      final moved = CalendarLinks.dateOf(calendar)!;
      expect(moved, day(2027, 4, 4));
      expect(moved.weekday, DateTime.sunday);

      month(weekPage, 2027, 5);
      expect(CalendarLinks.dateOf(calendar), day(2027, 5, 4));

      weekPage.shows(DateTime(2027, 3, 22, 23), DateTime(2027, 3, 28, 1));
      expect(CalendarLinks.dateOf(calendar), isNull);
    });

    test('a step back across a span of days keeps the offset in it', () {
      // The grid's two weeks, Monday first. Saturday the 19th is the sixth
      // day of the fortnight from December 14, so the Saturday of the first
      // week here.
      page.shows(day(2026, 11, 2), day(2026, 11, 15));
      expect(CalendarLinks.dateOf(calendar), day(2026, 11, 7));
    });

    test('a unit holding today gives today: the date becomes none', () {
      month(page, 2027, 3);
      expect(CalendarLinks.dateOf(calendar), day(2027, 3, 19));
      year(page, 2026);
      expect(CalendarLinks.dateOf(calendar), isNull);
    });

    test('a unit that holds the date moves nothing', () {
      month(page, 2027, 3);
      final stamp = CalendarLinks.stampOf(calendar);
      year(page, 2027);
      expect(CalendarLinks.stampOf(calendar), stamp);
      expect(CalendarLinks.dateOf(calendar), day(2027, 3, 19));
    });

    test('the same unit shown again is a rebuild, not a report', () {
      month(page, 2027, 3);
      final stamp = CalendarLinks.stampOf(calendar);
      month(page, 2027, 3);
      expect(CalendarLinks.stampOf(calendar), stamp);
    });
  });

  group('the arrival rules', () {
    setUp(() => CalendarLinks.configure(calendarAndOverview));

    test('adopting is never a report: the unit holding the adopted date is '
        'recorded, not reported', () {
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      final stamp = CalendarLinks.stampOf(calendar);
      final overviewPage = follow(overview);

      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      year(overviewPage, 2027, arrival: true);

      expect(CalendarLinks.stampOf(overview), stamp);
      expect(grid.arrive(), const LinkedDateStay());
    });

    test('a page adopts a move once: revealed again with nothing new, it '
        'stays', () {
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      final overviewPage = follow(overview);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      year(overviewPage, 2027, arrival: true);

      expect(overviewPage.arrive(), const LinkedDateStay());
    });

    test('a page\'s own step is no move for it to adopt', () {
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);

      expect(grid.arrive(), const LinkedDateStay());
    });

    group('arrivalFailed', () {
      test('an adoption that could not be shown is owed again', () {
        final grid = follow(calendar)..arrive();
        month(grid, 2026, 12, arrival: true);
        month(grid, 2027, 3);
        final overviewPage = follow(overview);
        expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
        month(overviewPage, 2027, 3, arrival: true);
        month(grid, 2027, 5);
        final stamp = CalendarLinks.stampOf(overview);

        expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 5, 19)));
        // The page's fold failed: back on March, told as an arrival.
        month(overviewPage, 2027, 3, arrival: true);
        overviewPage.arrivalFailed();

        expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 5, 19)));
        expect(CalendarLinks.stampOf(overview), stamp);
        expect(overviewPage.arrive(), const LinkedDateStay());
      });

      test('a home that could not be shown is owed again', () {
        final grid = follow(calendar)..arrive();
        month(grid, 2026, 12, arrival: true);
        month(grid, 2027, 3);
        final overviewPage = follow(overview);
        expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
        month(overviewPage, 2027, 3, arrival: true);
        grid.wentHome();

        expect(overviewPage.arrive(), const LinkedDateGoHome());
        overviewPage.arrivalFailed();

        expect(overviewPage.arrive(), const LinkedDateGoHome());
      });

      test('nothing is owed when the arrival answered Stay', () {
        final grid = follow(calendar)..arrive();
        month(grid, 2026, 12, arrival: true);
        month(grid, 2027, 3);
        final overviewPage = follow(overview);
        expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
        month(overviewPage, 2027, 3, arrival: true);

        expect(overviewPage.arrive(), const LinkedDateStay());
        overviewPage.arrivalFailed();

        expect(overviewPage.arrive(), const LinkedDateStay());
      });

      test('nothing is owed once the page has moved past the answer', () {
        final grid = follow(calendar)..arrive();
        month(grid, 2026, 12, arrival: true);
        month(grid, 2027, 3);
        final overviewPage = follow(overview);
        expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
        month(overviewPage, 2027, 3, arrival: true);
        month(overviewPage, 2027, 4);

        overviewPage.arrivalFailed();

        expect(overviewPage.arrive(), const LinkedDateStay());
        expect(grid.arrive(), LinkedDateAdopt(day(2027, 4, 19)));
      });
    });

    test('a tapped day is the date itself; today sends it home; the date '
        'tapped again moves nothing', () {
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);

      grid.picked(DateTime(2026, 12, 3, 15, 30));
      expect(CalendarLinks.dateOf(calendar), day(2026, 12, 3));
      final stamp = CalendarLinks.stampOf(calendar);
      grid.picked(day(2026, 12, 3));
      expect(CalendarLinks.stampOf(calendar), stamp);

      grid.picked(day(2026, 12, 19));
      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(follow(overview).arrive(), const LinkedDateGoHome());
    });

    test('a fresh page on an arrival never moves the date at stamp 0, '
        'whatever the order of its first arrive and shows(arrival)', () {
      // Each sequence once under links made before the page, once under
      // links its own settings read makes after the follower exists.
      for (final linkedFirst in [true, false]) {
        for (final arriveFirst in [true, false]) {
          CalendarLinks.configure(CalendarViewLinks.none);
          if (linkedFirst) CalendarLinks.configure(calendarAndOverview);
          final overviewPage = follow(overview);
          if (!linkedFirst) CalendarLinks.configure(calendarAndOverview);
          final reason = 'linked first $linkedFirst, arrive first $arriveFirst';

          if (arriveFirst) {
            expect(
              overviewPage.arrive(),
              const LinkedDateStay(),
              reason: reason,
            );
          }
          year(overviewPage, 2025, arrival: true);
          expect(overviewPage.arrive(), const LinkedDateStay(), reason: reason);
          expect(overviewPage.arrive(), const LinkedDateStay(), reason: reason);

          expect(CalendarLinks.dateOf(overview), isNull, reason: reason);
          expect(CalendarLinks.stampOf(overview), 0, reason: reason);
        }
      }
    });

    test('date is the group\'s date, settled first: a stored date whose day '
        'has come reads as none, the stamp unmoved', () {
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      grid.picked(day(2026, 12, 22));
      final overviewPage = follow(overview);
      expect(overviewPage.date, day(2026, 12, 22));
      final stamp = CalendarLinks.stampOf(calendar);

      now = DateTime(2026, 12, 22, 0, 5);

      expect(overviewPage.date, isNull);
      expect(CalendarLinks.dateOf(calendar), isNull);
      expect(CalendarLinks.stampOf(calendar), stamp);
    });

    test('date is null on a page with no period link', () {
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);
      expect(grid.date, day(2027, 3, 19));

      expect(follow(report).date, isNull);
      CalendarLinks.configure(
        CalendarViewLinks.of([
          CalendarViewLink(calendar, overview, filters: true),
        ]),
      );
      expect(grid.date, isNull);
    });

    group('before a link exists', () {
      setUp(CalendarLinks.resetConfiguration);

      test('a day tapped on a page that shares no period is kept through a '
          'move that holds it and dropped by one that does not', () {
        final kept = follow(calendar)..arrive();
        month(kept, 2026, 12, arrival: true);
        // An outside day of the grid: tapped, and the focus follows to its
        // month.
        kept.picked(day(2027, 1, 2));
        month(kept, 2027, 1);
        CalendarLinks.configure(calendarAndOverview);
        kept.arrive();
        expect(CalendarLinks.dateOf(calendar), day(2027, 1, 2));

        CalendarLinks.resetConfiguration();
        final dropped = follow(calendar)..arrive();
        month(dropped, 2026, 12, arrival: true);
        dropped.picked(day(2026, 12, 25));
        month(dropped, 2027, 3);
        CalendarLinks.configure(calendarAndOverview);
        dropped.arrive();
        expect(CalendarLinks.dateOf(calendar), day(2027, 3, 19));
      });

      test('today tapped, Today pressed or a loose span picked after a tapped '
          'day, on a page that shares no period, leaves nothing to say', () {
        final tappedToday = follow(calendar)..arrive();
        month(tappedToday, 2026, 12, arrival: true);
        tappedToday
          ..picked(day(2026, 12, 25))
          ..picked(day(2026, 12, 19));
        final wentHome = follow(checks)..arrive();
        month(wentHome, 2026, 12, arrival: true);
        wentHome
          ..picked(day(2026, 12, 25))
          ..wentHome();
        final loose = follow(overview)..arrive();
        month(loose, 2026, 12, arrival: true);
        loose
          ..picked(day(2026, 12, 25))
          ..shows(day(2026, 9, 21), day(2026, 12, 19), loose: true);

        CalendarLinks.configure(
          CalendarViewLinks.of([
            CalendarViewLink(calendar, overview, period: true),
            CalendarViewLink(overview, checks, period: true),
          ]),
        );

        for (final page in [tappedToday, wentHome, loose]) {
          expect(page.arrive(), const LinkedDateStay());
        }
        expect(CalendarLinks.stampOf(calendar), 0);
      });

      final calendarAndChecks = CalendarViewLinks.of([
        CalendarViewLink(calendar, checks, period: true),
      ]);

      test('a page moved before any link and then shown on another scale '
          'still says where it stands once linked', () {
        final checksPage = follow(checks)..arrive();
        month(checksPage, 2026, 12, arrival: true);
        month(checksPage, 2026, 3);
        // The scale changed: the week holding where the user stood.
        checksPage.shows(day(2026, 3, 23), day(2026, 3, 29), arrival: true);

        CalendarLinks.configure(calendarAndChecks);

        expect(checksPage.arrive(), const LinkedDateStay());
        // Today is a Saturday, and so is the day it takes in that week.
        expect(CalendarLinks.dateOf(checks), day(2026, 3, 28));
      });

      test('an opening default shown on another scale has nothing to say '
          'once linked, a default off today included', () {
        final checksPage = follow(checks)..arrive();
        month(checksPage, 2026, 12, arrival: true);
        checksPage.shows(day(2026, 12, 14), day(2026, 12, 20), arrival: true);
        // A stored year that is not this one, then its January.
        final overviewPage = follow(overview)..arrive();
        year(overviewPage, 2025, arrival: true);
        month(overviewPage, 2025, 1, arrival: true);

        CalendarLinks.configure(
          calendarAndChecks.withLink(
            CalendarViewLink(overview, checks, period: true),
          ),
        );

        expect(checksPage.arrive(), const LinkedDateStay());
        expect(overviewPage.arrive(), const LinkedDateStay());
        expect(CalendarLinks.stampOf(checks), 0);
      });

      test('Today pressed before any link ends the move, whatever scale the '
          'page is shown on afterwards', () {
        final checksPage = follow(checks)..arrive();
        month(checksPage, 2026, 12, arrival: true);
        month(checksPage, 2026, 3);
        checksPage.wentHome();
        month(checksPage, 2026, 12, arrival: true);
        checksPage.shows(day(2026, 12, 14), day(2026, 12, 20), arrival: true);

        CalendarLinks.configure(calendarAndChecks);

        expect(checksPage.arrive(), const LinkedDateStay());
        expect(CalendarLinks.stampOf(checks), 0);
      });
    });

    test('a span that ends before it starts asserts and records nothing', () {
      CalendarLinks.configure(CalendarViewLinks.none);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);

      expect(
        () => grid.shows(day(2027, 5, 31), day(2027, 5, 1)),
        throwsA(isA<AssertionError>()),
      );

      // Under new links the page says the month it was moved to, not the
      // span it was handed.
      CalendarLinks.configure(calendarAndOverview);
      expect(grid.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(calendar), day(2027, 3, 19));
    });

    test('a step from a loose span reports the unit it lands on', () {
      final overviewPage = follow(overview)..arrive();
      overviewPage.shows(
        day(2026, 9, 21),
        day(2026, 12, 19),
        arrival: true,
        loose: true,
      );
      year(overviewPage, 2025);

      expect(CalendarLinks.dateOf(calendar), day(2025, 12, 19));
    });

    group('a move stays a move until the group puts the page there', () {
      final withChecks = calendarAndOverview.withLink(
        CalendarViewLink(overview, checks, period: true),
      );

      test('a home adopted on the unit the page already shows is no move '
          'to say under new links', () {
        // A saved view on March: a move, and the Overview's home from then.
        final overviewPage = follow(overview)..arrive();
        month(overviewPage, 2026, 3);
        final grid = follow(calendar)
          ..arrive()
          ..wentHome();
        expect(overviewPage.arrive(), const LinkedDateGoHome());
        month(overviewPage, 2026, 3, arrival: true);

        CalendarLinks.configure(withChecks);
        final stamp = CalendarLinks.stampOf(overview);

        expect(overviewPage.arrive(), const LinkedDateStay());
        expect(CalendarLinks.dateOf(overview), isNull);
        expect(CalendarLinks.stampOf(overview), stamp);
        expect(grid.arrive(), const LinkedDateStay());
      });

      test('a moved unit re-told as an arrival, nothing adopted between, is '
          'still said under new links', () {
        final overviewPage = follow(overview)..arrive();
        month(overviewPage, 2026, 3);
        // A re-read or a mode change telling the same month again.
        month(overviewPage, 2026, 3, arrival: true);

        CalendarLinks.configure(withChecks);

        expect(overviewPage.arrive(), const LinkedDateStay());
        expect(CalendarLinks.dateOf(overview), day(2026, 3, 19));
      });

      test('the page\'s own Today on a home it already shows is no move to '
          'say under new links', () {
        final overviewPage = follow(overview)..arrive();
        month(overviewPage, 2026, 3);
        overviewPage.wentHome();
        month(overviewPage, 2026, 3, arrival: true);

        CalendarLinks.configure(withChecks);
        final stamp = CalendarLinks.stampOf(overview);

        expect(overviewPage.arrive(), const LinkedDateStay());
        expect(CalendarLinks.dateOf(overview), isNull);
        expect(CalendarLinks.stampOf(overview), stamp);
      });
    });
  });
}
