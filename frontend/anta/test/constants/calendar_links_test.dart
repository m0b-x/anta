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

    test('A fresh page opens after a move: it adopts', () {
      CalendarLinks.configure(calendarAndOverview);
      final grid = follow(calendar)..arrive();
      month(grid, 2026, 12, arrival: true);
      month(grid, 2027, 3);

      expect(follow(overview).arrive(), LinkedDateAdopt(day(2027, 3, 19)));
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
      month(grid, 2026, 12);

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

      expect(overviewPage.arrive(), LinkedDateAdopt(day(2101, 1, 19)));
      year(overviewPage, 2100, arrival: true);
      expect(CalendarLinks.dateOf(overview), day(2101, 1, 19));

      // Revealed again with nothing new: the clamp is never written back.
      expect(overviewPage.arrive(), const LinkedDateStay());
      expect(CalendarLinks.dateOf(overview), day(2101, 1, 19));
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
      grid.shows(day(2027, 3, 15), day(2027, 3, 21));
      final checksPage = follow(checks);
      expect(checksPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      checksPage.shows(day(2027, 3, 15), day(2027, 3, 21), arrival: true);
      // Week to year on Checks.
      year(checksPage, 2027);
      final overviewPage = follow(overview);
      expect(overviewPage.arrive(), LinkedDateAdopt(day(2027, 3, 19)));
      year(overviewPage, 2027, arrival: true);
      // Year to Month mode on the Overview.
      month(overviewPage, 2027, 3);

      expect(CalendarLinks.dateOf(calendar), day(2027, 3, 19));
      expect(CalendarLinks.stampOf(calendar), stamp);
    });

    test('A link is made while a page sits on another month: dates are '
        'cleared; the page revealed first reports what it shows and the '
        'others follow', () {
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

    test('A live page revealed under a new epoch adopts nothing and reports '
        'what it shows; one showing a loose span reports nothing', () {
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
  });
}
