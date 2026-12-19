import 'package:flutter_test/flutter_test.dart';

import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/widgets/calendar_header_menus.dart' as menus;

/// The links between the calendar's pages (`docs/calendar-linked-views-
/// roadmap.md` §4.1, §4.2): a pair in page order, D15's rules held by the
/// model, groups that chain (D16), the filter owner, and a codec that drops
/// what it cannot read one link at a time.
void main() {
  const calendar = CalendarViewPage.calendar;
  const overview = CalendarViewPage.overview;
  const report = CalendarViewPage.report;
  const checks = CalendarViewPage.checks;

  group('CalendarViewPage', () {
    test('keeps its stored names in their order', () {
      expect(CalendarViewPage.values.map((p) => p.name), [
        'calendar',
        'overview',
        'report',
        'checks',
      ]);
    });

    test('is the type the header menu re-exports', () {
      const menuPage = menus.CalendarViewPage.report;
      expect(menuPage, report);
    });
  });

  group('CalendarViewLink', () {
    test('holds its pair in page order, so either way round is one '
        'link', () {
      final link = CalendarViewLink(report, calendar, period: true);

      expect(link.first, calendar);
      expect(link.second, report);
      expect(link, CalendarViewLink(calendar, report, period: true));
      expect(link.otherOf(calendar), report);
      expect(link.otherOf(report), calendar);
    });

    test('is valid with two pages and a part, never Filters with '
        'Checks', () {
      expect(CalendarViewLink(calendar, overview, filters: true).isValid, true);
      expect(CalendarViewLink(checks, report, period: true).isValid, true);
      expect(CalendarViewLink(calendar, overview).isValid, false);
      expect(CalendarViewLink(calendar, calendar, period: true).isValid, false);
      expect(
        CalendarViewLink(checks, calendar, filters: true, period: true).isValid,
        false,
      );
    });
  });

  group('D15 in the list', () {
    test('a pair is linked once: the first link given for it wins', () {
      final links = CalendarViewLinks.of([
        CalendarViewLink(calendar, overview, filters: true),
        CalendarViewLink(overview, calendar, period: true),
      ]);

      expect(links.links, [
        CalendarViewLink(calendar, overview, filters: true),
      ]);
    });

    test('an invalid link is left out', () {
      final links = CalendarViewLinks.of([
        CalendarViewLink(calendar, overview),
        CalendarViewLink(checks, report, filters: true),
        CalendarViewLink(report, report, period: true),
      ]);

      expect(links, CalendarViewLinks.none);
      expect(links.isEmpty, true);
    });

    test('at most six links, the pairs of four pages', () {
      final all = [
        for (final a in CalendarViewPage.values)
          for (final b in CalendarViewPage.values)
            if (a.index < b.index) CalendarViewLink(a, b, period: true),
      ];

      expect(all, hasLength(CalendarViewLinks.maxLinks));
      expect(CalendarViewLinks.of(all).links, hasLength(6));
    });

    test('the order given does not matter: the list is kept in pair '
        'order', () {
      final a = CalendarViewLinks.of([
        CalendarViewLink(report, checks, period: true),
        CalendarViewLink(calendar, overview, filters: true),
      ]);
      final b = CalendarViewLinks.of([
        CalendarViewLink(overview, calendar, filters: true),
        CalendarViewLink(checks, report, period: true),
      ]);

      expect(a, b);
      expect(
        a.links.first,
        CalendarViewLink(calendar, overview, filters: true),
      );
    });

    test('withLink replaces its pair, without removes it, linkOf finds it '
        'either way round', () {
      final links = CalendarViewLinks.of([
        CalendarViewLink(calendar, overview, filters: true),
      ]).withLink(CalendarViewLink(overview, calendar, period: true));

      expect(links.links, [CalendarViewLink(calendar, overview, period: true)]);
      expect(
        links.linkOf(overview, calendar),
        CalendarViewLink(calendar, overview, period: true),
      );
      expect(links.linkOf(calendar, report), isNull);
      expect(links.without(overview, calendar), CalendarViewLinks.none);
    });
  });

  group('groups and owners', () {
    test('no link stored: every page is a group of its own and owns its '
        'filter', () {
      for (final page in CalendarViewPage.values) {
        expect(CalendarViewLinks.none.filterGroupOf(page), {page});
        expect(CalendarViewLinks.none.periodGroupOf(page), {page});
        expect(CalendarViewLinks.none.filterOwnerOf(page), page);
      }
    });

    test('links chain: Calendar ⇄ Overview and Overview ⇄ Report make one '
        'group of three (D16)', () {
      final links = CalendarViewLinks.of([
        CalendarViewLink(calendar, overview, filters: true, period: true),
        CalendarViewLink(overview, report, filters: true),
      ]);

      expect(links.filterGroupOf(report), {calendar, overview, report});
      expect(links.periodGroupOf(report), {report});
      expect(links.periodGroupOf(calendar), {calendar, overview});
      expect(links.filterGroupOf(checks), {checks});
    });

    test('filter and period groups are separate', () {
      final links = CalendarViewLinks.of([
        CalendarViewLink(calendar, overview, filters: true),
        CalendarViewLink(overview, checks, period: true),
      ]);

      expect(links.filterGroupOf(overview), {calendar, overview});
      expect(links.periodGroupOf(overview), {overview, checks});
    });

    test('the owner is the Calendar when it is in the group, otherwise the '
        'Overview (§4.2)', () {
      final withCalendar = CalendarViewLinks.of([
        CalendarViewLink(calendar, report, filters: true),
        CalendarViewLink(overview, report, filters: true),
      ]);
      final withoutCalendar = CalendarViewLinks.of([
        CalendarViewLink(overview, report, filters: true),
        CalendarViewLink(calendar, overview, period: true),
      ]);

      for (final page in [calendar, overview, report]) {
        expect(withCalendar.filterOwnerOf(page), calendar);
      }
      expect(withoutCalendar.filterOwnerOf(report), overview);
      expect(withoutCalendar.filterOwnerOf(overview), overview);
      expect(withoutCalendar.filterOwnerOf(calendar), calendar);
      expect(withoutCalendar.filterOwnerOf(checks), checks);
    });
  });

  group('the codec', () {
    test('round-trips', () {
      final links = CalendarViewLinks.of([
        CalendarViewLink(calendar, overview, filters: true, period: true),
        CalendarViewLink(report, checks, period: true),
      ]);

      expect(
        links.encode(),
        '[{"pages":["calendar","overview"],"share":["filters","period"]},'
        '{"pages":["report","checks"],"share":["period"]}]',
      );
      expect(CalendarViewLinks.decode(links.encode()), links);
    });

    test('absent, empty or junk reads as no links', () {
      for (final raw in [null, '', 'not json', '{"pages":[]}', '42', '[']) {
        expect(
          CalendarViewLinks.decode(raw),
          CalendarViewLinks.none,
          reason: '$raw',
        );
      }
    });

    test('a link naming an unknown page, sharing nothing, or sharing Filters '
        'with Checks is dropped; the others stay', () {
      const raw =
          '[{"pages":["calendar","agenda"],"share":["period"]},'
          '{"pages":["calendar","report"],"share":[]},'
          '{"pages":["overview","checks"],"share":["filters","period"]},'
          '{"pages":["calendar"],"share":["period"]},'
          '"junk",'
          '{"pages":["overview","calendar"],"share":["period"]}]';

      expect(CalendarViewLinks.decode(raw).links, [
        CalendarViewLink(calendar, overview, period: true),
      ]);
    });

    test('a row malformed at any depth reads as no links or drops only its '
        'entry, and never throws', () {
      const good = '{"pages":["calendar","overview"],"share":["period"]}';
      final kept = [CalendarViewLink(calendar, overview, period: true)];
      const entries = [
        '{"pages":[1,2],"share":["period"]}',
        '{"pages":["calendar",{"a":1}],"share":["period"]}',
        '{"pages":[null,"report"],"share":["period"]}',
        '{"pages":["calendar","report"],"share":"period"}',
        '{"pages":["calendar","report"],"share":{"period":true}}',
        '{"pages":["calendar","report"],"share":[null,1,{"a":1}]}',
        '{"pages":["calendar","report","checks"],"share":["period"]}',
        '{"pages":{"a":"calendar","b":"report"},"share":["period"]}',
        '{"pages":null,"share":null}',
        '{}',
        'null',
        '[]',
        'true',
        '7',
      ];

      for (final entry in entries) {
        expect(
          CalendarViewLinks.decode('[$entry]'),
          CalendarViewLinks.none,
          reason: entry,
        );
        expect(
          CalendarViewLinks.decode('[$entry,$good]').links,
          kept,
          reason: entry,
        );
      }
      for (final raw in ['true', 'null', 'false', '"calendar"', '{}']) {
        expect(
          CalendarViewLinks.decode(raw),
          CalendarViewLinks.none,
          reason: raw,
        );
      }
    });

    test('a part a later build adds is ignored and its link keeps the parts '
        'this build knows', () {
      const raw =
          '[{"pages":["calendar","overview"],"share":["period","x"]},'
          '{"pages":["calendar","report"],"share":["x"]}]';

      expect(CalendarViewLinks.decode(raw).links, [
        CalendarViewLink(calendar, overview, period: true),
      ]);
    });

    test('a pair stored twice keeps its first link', () {
      const raw =
          '[{"pages":["overview","calendar"],"share":["filters"]},'
          '{"pages":["calendar","overview"],"share":["period"]}]';

      expect(CalendarViewLinks.decode(raw).links, [
        CalendarViewLink(calendar, overview, filters: true),
      ]);
    });
  });
}
