import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/constants/calendar_colors.dart';
import 'package:anta/constants/fasting_calendar.dart';
import 'package:anta/constants/public_holidays.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/fasting_appearance.dart';
import 'package:anta/models/fasting_schedule.dart';
import 'package:anta/utils/event_agenda.dart';
import 'package:anta/utils/event_search_query.dart';
import 'package:anta/utils/overview_day_facts.dart';
import 'package:anta/widgets/agenda_day_list_rows.dart';
import 'package:anta/widgets/agenda_list_view.dart';

/// The overview's day facts (`docs/calendar-overview-layers-roadmap.md`
/// §4.3, §4.5): which holidays and fasts a window lists, where, captioned
/// how, narrowed by a query, and folded per fact. Romania's holidays and the
/// Orthodox calendar give fixed 2026 dates; every expectation that a date
/// could get wrong is read off the engines.
void main() {
  final l10n = lookupAppLocalizations(const Locale('en'));
  DateTime d(int y, int m, int day) => DateTime.utc(y, m, day);

  setUpAll(() => initializeDateFormatting('en'));

  setUp(() {
    PublicHolidays.configure(
      profile: HolidayProfile.romania,
      overrides: const {},
      suppressed: const {},
    );
    FastingCalendar.configure(traditions: const {FastingTradition.orthodox});
  });

  tearDown(() {
    FastingCalendar.resetConfiguration();
    PublicHolidays.resetCache();
  });

  List<OverviewDayFact> factsIn(
    DateTime from,
    DateTime to, {
    DateTime? periodStart,
    bool holidays = true,
    bool fasting = true,
    EventSearchQuery query = EventSearchQuery.empty,
  }) => OverviewDayFacts.inRange(
    from: from,
    to: to,
    periodStart: periodStart ?? from,
    holidays: holidays,
    fasting: fasting,
    l10n: l10n,
    query: query,
  );

  EventSearchQuery parse(String raw) =>
      EventSearchQuery.parse(raw, localeName: 'en');

  group('inRange', () {
    test('lists the window\'s holidays ascending, each a holiday read row', () {
      final facts = factsIn(d(2026, 11, 1), d(2026, 12, 31), fasting: false);
      final days = EventAgenda.holidayDaysInRange(
        from: d(2026, 11, 1),
        to: d(2026, 12, 31),
      );
      expect([for (final fact in facts) fact.entry.day], days);
      expect(
        days,
        containsAll([d(2026, 11, 30), d(2026, 12, 1), d(2026, 12, 25)]),
      );
      for (final fact in facts) {
        final day = fact.entry.day;
        final label = PublicHolidays.labelOf(
          PublicHolidays.holidayOn(day)!,
          l10n,
        );
        expect(fact.entry.title, label);
        expect(fact.entry.subtitle, l10n.dayBarPublicHoliday);
        expect(fact.entry.icon, Icons.celebration_rounded);
        expect(fact.entry.color, CalendarColors.publicHoliday);
        expect(fact.entry.dayFactKey, 'holiday');
        expect(fact.entry.eventId, isNull);
        expect((fact.first, fact.last), (day, day));
        expect(fact.foldKey, 'holiday:$label');
      }
    });

    test('a fast that begins inside the window is listed at its start, '
        'captioned with its span', () {
      final facts = factsIn(d(2026, 11, 1), d(2026, 11, 30), holidays: false);
      final fast = facts.single;
      expect(fast.entry.day, d(2026, 11, 15));
      expect((fast.first, fast.last), (d(2026, 11, 15), d(2026, 12, 24)));
      expect(fast.entry.title, l10n.fastingNativityFast);
      expect(
        fast.entry.subtitle,
        '${AgendaListView.rangeLabel('en', d(2026, 11, 15), d(2026, 12, 24))}'
        ' · ${l10n.upcomingFastingSpanDays(40)}',
      );
      expect(fast.entry.dayFactKey, 'fasting:orthodox');
      expect(
        fast.entry.icon,
        FastingCalendar.iconFor(FastingTradition.orthodox),
      );
      expect(
        fast.entry.color,
        FastingCalendar.colorOf(FastingTradition.orthodox),
      );
      expect(fast.foldKey, 'fasting:orthodox:nativityFast');
    });

    test('a fast already running is listed only in the window that opens the '
        'period, on its first marked day, with its true span', () {
      final opening = factsIn(
        d(2026, 12, 1),
        d(2026, 12, 31),
        periodStart: d(2026, 12, 1),
        holidays: false,
      );
      final fast = opening.single;
      expect(fast.entry.day, d(2026, 12, 1));
      expect((fast.first, fast.last), (d(2026, 11, 15), d(2026, 12, 24)));
      expect(fast.entry.subtitle, contains(l10n.upcomingFastingSpanDays(40)));

      // The same window later in a period that opened in November: the fast
      // was listed where it began.
      expect(
        factsIn(
          d(2026, 12, 1),
          d(2026, 12, 31),
          periodStart: d(2026, 11, 1),
          holidays: false,
        ),
        isEmpty,
      );
    });

    test('a running fast the schedule thinned to Fridays is listed in the '
        'first window that marks it, once, with its true span', () {
      // Catholic Lent 2026 kept on Fridays only marks 20 Feb to 27 Mar, a
      // week apart (Good Friday is its own fast). A period opening on
      // Saturday 28 Feb marks nothing of it in its February window, so the
      // March window lists it.
      FastingCalendar.configure(
        traditions: const {FastingTradition.catholic},
        schedule: const FastingSchedule(
          weekdays: {DateTime.friday},
          weekdayScope: FastingWeekdayScope.allFasts,
        ),
      );
      final periodStart = d(2026, 2, 28);
      final february = factsIn(
        periodStart,
        d(2026, 2, 28),
        periodStart: periodStart,
        holidays: false,
      );
      final march = factsIn(
        d(2026, 3, 1),
        d(2026, 3, 31),
        periodStart: periodStart,
        holidays: false,
      );
      expect(february, isEmpty);
      final lent = march.singleWhere(
        (fact) => fact.foldKey == 'fasting:catholic:lent',
      );
      expect(lent.entry.day, d(2026, 3, 6));
      expect((lent.first, lent.last), (d(2026, 2, 20), d(2026, 3, 27)));
      // Opened a day earlier, on the Friday, the February window lists it and
      // March does not again.
      final early = d(2026, 2, 27);
      expect(
        [
          for (final fact in factsIn(
            early,
            d(2026, 2, 28),
            periodStart: early,
            holidays: false,
          ))
            (fact.foldKey, fact.entry.day),
        ],
        [('fasting:catholic:lent', early)],
      );
      expect(
        factsIn(
          d(2026, 3, 1),
          d(2026, 3, 31),
          periodStart: early,
          holidays: false,
        ).where((fact) => fact.foldKey == 'fasting:catholic:lent'),
        isEmpty,
      );
    });

    test('a fast that began inside the period before the window is a '
        'continuation, never listed again', () {
      FastingCalendar.configure(
        traditions: const {FastingTradition.catholic},
        schedule: const FastingSchedule(
          weekdays: {DateTime.friday},
          weekdayScope: FastingWeekdayScope.allFasts,
        ),
      );
      // The period opens before Lent: Lent begins in February's window.
      final periodStart = d(2026, 2, 1);
      final windows = [
        (d(2026, 2, 1), d(2026, 2, 28)),
        (d(2026, 3, 1), d(2026, 3, 31)),
        (d(2026, 4, 1), d(2026, 4, 30)),
      ];
      final listed = [
        for (final (from, to) in windows)
          for (final fact in factsIn(
            from,
            to,
            periodStart: periodStart,
            holidays: false,
          ))
            if (fact.foldKey == 'fasting:catholic:lent') fact.entry.day,
      ];
      expect(listed, [d(2026, 2, 20)]);
    });

    test('a custom fast title is the row\'s title', () {
      FastingCalendar.configure(
        traditions: const {FastingTradition.orthodox},
        appearance: const FastingAppearance(
          byTradition: {
            FastingTradition.orthodox: FastingTraditionStyle(
              titleOverride: 'My fast',
            ),
          },
        ),
      );
      final fast = factsIn(
        d(2026, 11, 1),
        d(2026, 11, 30),
        holidays: false,
      ).single;
      expect(fast.foldKey, 'fasting:orthodox:nativityFast');
      expect(fast.entry.title, 'My fast');
    });

    test('the weekly rule is never listed', () {
      // October 2026 holds no named Orthodox fast, only Wednesdays and
      // Fridays.
      expect(
        EventAgenda.fastingDaysInRange(
          from: d(2026, 10, 1),
          to: d(2026, 10, 31),
        ),
        isNotEmpty,
      );
      expect(
        factsIn(d(2026, 10, 1), d(2026, 10, 31), holidays: false),
        isEmpty,
      );
    });

    test('a one-day fast keeps the day\'s regime as its caption', () {
      final facts = factsIn(d(2026, 9, 1), d(2026, 9, 30), holidays: false);
      final cross = facts.singleWhere(
        (fact) => fact.foldKey == 'fasting:orthodox:exaltationOfCross',
      );
      expect(cross.entry.day, d(2026, 9, 14));
      expect((cross.first, cross.last), (d(2026, 9, 14), d(2026, 9, 14)));
      final info = FastingCalendar.on(d(2026, 9, 14)).single;
      expect(
        cross.entry.subtitle,
        FastingCalendar.regimeNameOf(info.regime, l10n),
      );
    });

    test('fasting with no tradition configured lists nothing', () {
      FastingCalendar.resetConfiguration();
      expect(
        factsIn(d(2026, 11, 1), d(2026, 12, 31), holidays: false),
        isEmpty,
      );
    });

    test('a query narrows the facts: "holiday" keeps every holiday, a '
        'holiday\'s own name only it', () {
      final all = factsIn(d(2026, 11, 1), d(2026, 12, 31), fasting: false);
      final byWord = factsIn(
        d(2026, 11, 1),
        d(2026, 12, 31),
        query: parse('holiday'),
      );
      expect(
        [for (final fact in byWord) fact.entry.day],
        [for (final fact in all) fact.entry.day],
      );

      final andrew = factsIn(
        d(2026, 11, 1),
        d(2026, 12, 31),
        query: parse('andrew'),
      );
      expect([for (final fact in andrew) fact.entry.day], [d(2026, 11, 30)]);

      final nativity = factsIn(
        d(2026, 11, 1),
        d(2026, 12, 31),
        query: parse('nativity'),
      );
      expect(
        [for (final fact in nativity) fact.foldKey],
        ['fasting:orthodox:nativityFast'],
      );
    });

    test('on one day the holiday comes first, then the fasts in tradition '
        'order', () {
      FastingCalendar.configure(
        traditions: const {
          FastingTradition.catholic,
          FastingTradition.orthodox,
        },
      );
      final facts = factsIn(d(2026, 12, 1), d(2026, 12, 31));
      final dec1 = [
        for (final fact in facts)
          if (fact.entry.day == d(2026, 12, 1)) fact.entry.dayFactKey,
      ];
      expect(dec1, ['holiday', 'fasting:orthodox', 'fasting:catholic']);
      // Ascending by day across the window.
      final days = [for (final fact in facts) fact.entry.day];
      expect(days, [...days]..sort());
    });
  });

  group('onDay', () {
    test(
      'the picked day\'s rows: the holiday, then each tradition\'s rule',
      () {
        FastingCalendar.configure(
          traditions: const {
            FastingTradition.catholic,
            FastingTradition.orthodox,
          },
        );
        final rows = OverviewDayFacts.onDay(
          d(2026, 12, 1),
          holidays: true,
          fasting: true,
          l10n: l10n,
        );
        expect(
          [for (final row in rows) row.dayFactKey],
          ['holiday', 'fasting:orthodox', 'fasting:catholic'],
        );
        final orthodox = rows[1];
        final info = FastingCalendar.on(
          d(2026, 12, 1),
        ).firstWhere((info) => info.tradition == FastingTradition.orthodox);
        expect(orthodox.title, l10n.fastingNativityFast);
        expect(
          orthodox.subtitle,
          FastingCalendar.regimeNameOf(info.regime, l10n),
        );
      },
    );

    test('the weekly rule is a row of its day', () {
      // 7 October 2026 is a Wednesday outside every named fast.
      final rows = OverviewDayFacts.onDay(
        d(2026, 10, 7),
        holidays: true,
        fasting: true,
        l10n: l10n,
      );
      expect(rows.single.dayFactKey, 'fasting:orthodox');
      expect(rows.single.title, l10n.fastingWeekdayFast);
    });

    test('a switch off or a query that misses leaves its rows out', () {
      expect(
        OverviewDayFacts.onDay(
          d(2026, 12, 1),
          holidays: false,
          fasting: true,
          l10n: l10n,
        ).map((row) => row.dayFactKey),
        ['fasting:orthodox'],
      );
      expect(
        OverviewDayFacts.onDay(
          d(2026, 12, 1),
          holidays: true,
          fasting: true,
          l10n: l10n,
          query: parse('nativity'),
        ).map((row) => row.dayFactKey),
        ['fasting:orthodox'],
      );
    });
  });

  group('masksOf', () {
    int maskOf(bool Function(DateTime day) test, int year, int month) {
      var mask = 0;
      final length = DateTime.utc(year, month + 1, 0).day;
      for (var date = 1; date <= length; date++) {
        if (test(DateTime.utc(year, month, date))) mask |= 1 << (date - 1);
      }
      return mask;
    }

    test('marks the holiday days and every fasting day, the weekly rule '
        'included', () {
      final masks = OverviewDayFacts.masksOf(
        d(2026, 10, 1),
        holidays: true,
        fasting: true,
        l10n: l10n,
      );
      expect(masks.fasting, maskOf(FastingCalendar.isFastingDay, 2026, 10));
      expect(masks.fasting & (1 << 6), isNonZero, reason: 'Wed 7 October');

      final december = OverviewDayFacts.masksOf(
        d(2026, 12, 1),
        holidays: true,
        fasting: true,
        l10n: l10n,
      );
      expect(december.holidays, maskOf(PublicHolidays.isHoliday, 2026, 12));
      expect(december.holidays & 1, isNonZero, reason: '1 December');
    });

    test('a switch off, no tradition or a query narrows the marks', () {
      expect(
        OverviewDayFacts.masksOf(
          d(2026, 12, 1),
          holidays: false,
          fasting: false,
          l10n: l10n,
        ),
        (holidays: 0, fasting: 0),
      );
      final andrew = OverviewDayFacts.masksOf(
        d(2026, 11, 1),
        holidays: true,
        fasting: true,
        l10n: l10n,
        query: parse('andrew'),
      );
      expect(andrew, (holidays: 1 << 29, fasting: 0));

      FastingCalendar.resetConfiguration();
      expect(
        OverviewDayFacts.masksOf(
          d(2026, 11, 1),
          holidays: false,
          fasting: true,
          l10n: l10n,
        ).fasting,
        0,
      );
    });
  });

  group('foldRows', () {
    // Two Decembers and the November between: every Romanian December
    // holiday twice, Saint Andrew once, the Nativity Fast once a year.
    List<OverviewDayFact> twoYears() => [
      ...factsIn(d(2025, 12, 1), d(2025, 12, 31)),
      ...factsIn(d(2026, 11, 1), d(2026, 12, 31), periodStart: d(2025, 12, 1)),
    ];

    List<String> describe(List<AgendaDayListRow> rows) => [
      for (final row in rows)
        switch (row) {
          AgendaDayListCategoryRow(:final categoryId, :final countLabel) =>
            'section $categoryId $countLabel',
          AgendaDayListEventRow(:final entry, :final count) =>
            'row ${entry.title} $count',
          _ => 'other',
        },
    ];

    String label(DateTime day) =>
        PublicHolidays.labelOf(PublicHolidays.holidayOn(day)!, l10n);

    test('two sections, holidays then fasting, one row per fact by its first '
        'day', () {
      final rows = OverviewDayFacts.foldRows(
        twoYears(),
        newestFirst: false,
        l10n: l10n,
      );
      expect(describe(rows), [
        'section ${OverviewDayFacts.holidaysGroupId} '
            '${l10n.upcomingHolidayCount(4)}',
        'row ${label(d(2026, 12, 1))} 2',
        'row ${label(d(2026, 12, 25))} 2',
        'row ${label(d(2026, 12, 26))} 2',
        'row ${label(d(2026, 11, 30))} 1',
        'section ${OverviewDayFacts.fastingGroupId} '
            '${l10n.overviewFastCount(1)}',
        'row ${l10n.fastingNativityFast} 2',
      ]);
      final sections = rows.whereType<AgendaDayListCategoryRow>().toList();
      expect(
        [for (final s in sections) (s.label, s.eventCount)],
        [(l10n.upcomingShowHolidays, 4), (l10n.upcomingShowFasting, 1)],
      );

      final christmas = rows.whereType<AgendaDayListEventRow>().firstWhere(
        (row) => row.entry.title == label(d(2026, 12, 25)),
      );
      expect(
        (christmas.first, christmas.last),
        (d(2025, 12, 25), d(2026, 12, 25)),
      );
      expect(christmas.entry.day, d(2025, 12, 25));
      expect(christmas.missed, 0);

      final fast = rows.whereType<AgendaDayListEventRow>().last;
      // The earlier year's run, already under way when its December opened
      // the period, still reads from its true start.
      expect((fast.first, fast.last), (d(2025, 11, 15), d(2026, 12, 24)));
      expect(fast.entry.day, d(2025, 12, 1));
      expect(fast.entry.isDayFact, isTrue);
    });

    test('newest first orders each section by its last day', () {
      final rows = OverviewDayFacts.foldRows(
        twoYears(),
        newestFirst: true,
        l10n: l10n,
      );
      expect(
        [
          for (final row in rows.whereType<AgendaDayListEventRow>())
            row.entry.title,
        ],
        [
          label(d(2026, 12, 26)),
          label(d(2026, 12, 25)),
          label(d(2026, 12, 1)),
          label(d(2026, 11, 30)),
          l10n.fastingNativityFast,
        ],
      );
    });

    test('a section with no row is absent', () {
      final holidaysOnly = OverviewDayFacts.foldRows(
        factsIn(d(2026, 12, 1), d(2026, 12, 31), fasting: false),
        newestFirst: false,
        l10n: l10n,
      );
      expect(
        holidaysOnly.whereType<AgendaDayListCategoryRow>().map(
          (s) => s.categoryId,
        ),
        [OverviewDayFacts.holidaysGroupId],
      );
      expect(
        OverviewDayFacts.foldRows(const [], newestFirst: false, l10n: l10n),
        isEmpty,
      );
    });
  });
}
