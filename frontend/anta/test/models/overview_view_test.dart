import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_category.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/overview_list_options.dart';
import 'package:anta/models/overview_period.dart';
import 'package:anta/models/overview_view.dart';
import 'package:anta/models/upcoming_agenda_filters.dart';
import 'package:anta/utils/category_allowlist.dart';

void main() {
  final today = DateTime(2026, 10, 13);

  OverviewView roundTrip(OverviewView view) => OverviewView.fromJson(
    jsonDecode(jsonEncode(view.toJson(today: today))),
    id: view.id,
    name: view.name,
    today: today,
    weekStart: CalendarWeekStart.monday,
    sortOrder: view.sortOrder,
  );

  OverviewView read(Object? json) => OverviewView.fromJson(
    json,
    id: 'v',
    name: 'View',
    today: today,
    weekStart: CalendarWeekStart.monday,
  );

  group('round trips', () {
    test('a year', () {
      const view = OverviewView(
        id: 'a',
        name: 'Last year',
        period: OverviewYearPeriod(2025),
        sortOrder: 3,
      );
      expect(roundTrip(view), view);
    });

    test('a rolling preset with every option set', () {
      const view = OverviewView(
        id: 'b',
        name: 'Missed lately',
        period: OverviewRollingPeriod(OverviewRollingPreset.last90Days),
        options: OverviewListOptions(
          order: OverviewOrder.newestFirst,
          rows: OverviewRows.perEvent,
        ),
        categoryIds: {'work', 'gym'},
        otherAxes: CalendarGridFilters(missedOnly: true),
      );
      expect(roundTrip(view), view);
    });

    test('the two layers, both away from their defaults', () {
      const view = OverviewView(
        id: 'l',
        name: 'Fasts only',
        period: OverviewYearPeriod(2026),
        options: OverviewListOptions(showHolidays: false, showFasting: true),
      );
      final json = view.toJson(today: today);
      expect(json['holidays'], isFalse);
      expect(json['fasting'], isTrue);
      expect(roundTrip(view), view);
    });

    /// D29: a whole group is two more strings of the same sorted list — the
    /// synced payload keeps its shape, and an old list reads as it did.
    test('an allowlist holding a group\'s entry', () {
      const view = OverviewView(
        id: 'g',
        name: 'Only mine',
        period: OverviewYearPeriod(2026),
        categoryIds: {
          CategoryAllowlist.mineEntry,
          'p-night',
          CategoryAllowlist.partnerEntry,
        },
      );
      expect(roundTrip(view), view);
      expect(view.toJson(today: today)['categories'], [
        CategoryAllowlist.mineEntry,
        CategoryAllowlist.partnerEntry,
        'p-night',
      ]);
      expect(
        read({
          'categories': ['gym', 'work'],
        }).categoryIds,
        {'gym', 'work'},
      );
    });

    test('a custom span', () {
      final view = OverviewView(
        id: 'c',
        name: 'Q1',
        period: OverviewCustomPeriod(
          DateTime.utc(2026, 1, 1),
          DateTime.utc(2026, 3, 31),
        ),
      );
      final back = roundTrip(view);
      expect(back, view);
      expect(back.toJson(today: today)['period'], {
        'kind': 'custom',
        'start': '2026-01-01',
        'end': '2026-03-31',
      });
    });

    test('a view saved on this year applies as this year in a later one '
        '(review 4)', () {
      const view = OverviewView(
        id: 'e',
        name: 'This year',
        period: OverviewYearPeriod(2026),
      );
      final json = jsonDecode(jsonEncode(view.toJson(today: today)));
      expect((json as Map)['period'], {'kind': 'thisYear'});

      final nextYear = OverviewView.fromJson(
        json,
        id: 'e',
        name: 'This year',
        today: DateTime(2027, 2, 1),
        weekStart: CalendarWeekStart.monday,
      );

      expect(nextYear.period, const OverviewYearPeriod(2027));
      expect(
        nextYear.matches(
          OverviewPeriod.thisYear(today: DateTime(2027, 2, 1)),
          OverviewListOptions.defaults,
          const {},
          today: DateTime(2027, 2, 1),
          weekStart: CalendarWeekStart.monday,
        ),
        isTrue,
      );
    });

    test('a view saved on a paged year keeps its number', () {
      const view = OverviewView(
        id: 'f',
        name: '2024',
        period: OverviewYearPeriod(2024),
      );
      final json = jsonDecode(jsonEncode(view.toJson(today: today)));
      expect((json as Map)['period'], {'kind': 'year', 'year': 2024});

      final later = OverviewView.fromJson(
        json,
        id: 'f',
        name: '2024',
        today: DateTime(2027, 2, 1),
        weekStart: CalendarWeekStart.monday,
      );

      expect(later.period, const OverviewYearPeriod(2024));
    });

    // October 13, 2026 is a Tuesday: this week starts on Monday the 12th.
    test('a view saved on this week rolls into a later week, on the week '
        'start read then', () {
      final view = OverviewView(
        id: 'w',
        name: 'This week',
        period: OverviewPeriod.thisWeek(
          today: today,
          weekStart: CalendarWeekStart.monday,
        ),
      );
      final json = jsonDecode(jsonEncode(view.toJson(today: today)));
      expect((json as Map)['period'], {'kind': 'thisWeek'});
      expect(roundTrip(view), view);

      final later = OverviewView.fromJson(
        json,
        id: 'w',
        name: 'This week',
        today: DateTime(2026, 11, 4),
        weekStart: CalendarWeekStart.sunday,
      );
      expect(later.period, OverviewWeekPeriod(DateTime.utc(2026, 11, 1)));
      expect(later.rollsWithToday, isTrue);
      // A rename on that later day keeps it rolling.
      expect(
        later
            .copyWith(name: 'Week')
            .toJson(today: DateTime(2026, 11, 4))['period'],
        {'kind': 'thisWeek'},
      );
    });

    test('a view saved on this month rolls into a later month', () {
      final view = OverviewView(
        id: 'mo',
        name: 'This month',
        period: OverviewPeriod.thisMonth(today: today),
      );
      final json = jsonDecode(jsonEncode(view.toJson(today: today)));
      expect((json as Map)['period'], {'kind': 'thisMonth'});
      expect(roundTrip(view), view);

      final later = OverviewView.fromJson(
        json,
        id: 'mo',
        name: 'This month',
        today: DateTime(2027, 1, 2),
        weekStart: CalendarWeekStart.monday,
      );
      expect(later.period, const OverviewMonthPeriod(2027, 1));
    });

    test('a view saved on a paged week or month keeps its dates', () {
      final week = OverviewView(
        id: 'pw',
        name: 'Last week',
        period: OverviewWeekPeriod(DateTime.utc(2026, 10, 5)),
      );
      final weekJson = jsonDecode(jsonEncode(week.toJson(today: today)));
      expect((weekJson as Map)['period'], {
        'kind': 'week',
        'start': '2026-10-05',
      });

      const month = OverviewView(
        id: 'pm',
        name: 'September',
        period: OverviewMonthPeriod(2026, 9),
      );
      final monthJson = jsonDecode(jsonEncode(month.toJson(today: today)));
      expect((monthJson as Map)['period'], {
        'kind': 'month',
        'year': 2026,
        'month': 9,
      });

      for (final (view, json) in [(week, weekJson), (month, monthJson)]) {
        final later = OverviewView.fromJson(
          json,
          id: view.id,
          name: view.name,
          today: DateTime(2027, 2, 1),
          weekStart: CalendarWeekStart.sunday,
        );
        expect(later.period, view.period);
        expect(later.rollsWithToday, isFalse);
      }
    });
  });

  group('forward compatibility', () {
    test('an unknown period kind is this year', () {
      final view = read({
        'period': {'kind': 'fiscalQuarter', 'quarter': 2},
      });
      expect(view.period, const OverviewYearPeriod(2026));
    });

    test('an unknown preset or a malformed span is this year', () {
      expect(
        read({
          'period': {'kind': 'preset', 'preset': 'last7Days'},
        }).period,
        const OverviewYearPeriod(2026),
      );
      expect(
        read({
          'period': {'kind': 'custom', 'start': 'soon', 'end': '2026-03-31'},
        }).period,
        const OverviewYearPeriod(2026),
      );
    });

    test('a malformed week or month is this year', () {
      for (final period in [
        {'kind': 'week'},
        {'kind': 'week', 'start': 'monday'},
        {'kind': 'month', 'year': 2026},
        {'kind': 'month', 'year': 2026, 'month': 13},
        {'kind': 'month', 'year': '2026', 'month': 9},
      ]) {
        final view = read({'period': period});
        expect(view.period, const OverviewYearPeriod(2026), reason: '$period');
        expect(view.rollsWithToday, isNull, reason: '$period');
      }
    });

    test('absent options are the defaults', () {
      final view = read({
        'period': {'kind': 'year', 'year': 2024},
      });
      expect(view.period, const OverviewYearPeriod(2024));
      expect(view.options, OverviewListOptions.defaults);
      expect(view.categoryIds, isEmpty);
    });

    /// D8: a view saved before the layers existed reads as D2's defaults.
    test('absent layers read as holidays on, fasting off', () {
      final view = read({
        'period': {'kind': 'year', 'year': 2024},
        'rows': 'perEvent',
      });
      expect(view.options.showHolidays, isTrue);
      expect(view.options.showFasting, isFalse);
    });

    test('a layer that is not a bool is its default', () {
      for (final junk in <Object?>['true', 1, null, const <Object?>[]]) {
        final view = read({
          'period': {'kind': 'year', 'year': 2024},
          'holidays': junk,
          'fasting': junk,
        });
        expect(view.options.showHolidays, isTrue, reason: '$junk');
        expect(view.options.showFasting, isFalse, reason: '$junk');
      }
    });

    test('an extra key is ignored', () {
      final view = read({
        'period': {'kind': 'year', 'year': 2024, 'extra': true},
        'rows': 'perEvent',
        'someFutureKey': [1, 2],
      });
      expect(view.period, const OverviewYearPeriod(2024));
      expect(view.options.rows, OverviewRows.perEvent);
    });

    test('anything not a map is this year with the defaults', () {
      for (final junk in [null, 'text', 42, const <Object?>[]]) {
        final view = read(junk);
        expect(view.period, const OverviewYearPeriod(2026));
        expect(view.options, OverviewListOptions.defaults);
      }
    });
  });

  group('matches', () {
    const view = OverviewView(
      id: 'm',
      name: 'Gym',
      period: OverviewYearPeriod(2026),
      options: OverviewListOptions(rows: OverviewRows.perEvent),
      categoryIds: {'gym'},
    );

    bool matches(
      OverviewView view,
      OverviewPeriod period,
      OverviewListOptions options,
      Set<String> categoryIds,
    ) => view.matches(
      period,
      options,
      categoryIds,
      today: today,
      weekStart: CalendarWeekStart.monday,
    );

    test('the same list matches', () {
      expect(
        matches(
          view,
          const OverviewYearPeriod(2026),
          const OverviewListOptions(rows: OverviewRows.perEvent),
          {'gym'},
        ),
        isTrue,
      );
    });

    test('another period, option or allowlist does not', () {
      expect(
        matches(
          view,
          const OverviewYearPeriod(2025),
          view.options,
          view.categoryIds,
        ),
        isFalse,
      );
      expect(
        matches(
          view,
          view.period,
          const OverviewListOptions(),
          view.categoryIds,
        ),
        isFalse,
      );
      expect(matches(view, view.period, view.options, const {}), isFalse);
    });

    test('another holidays or fasting layer does not', () {
      expect(
        matches(
          view,
          view.period,
          view.options.copyWith(showHolidays: false),
          view.categoryIds,
        ),
        isFalse,
      );
      expect(
        matches(
          view,
          view.period,
          view.options.copyWith(showFasting: true),
          view.categoryIds,
        ),
        isFalse,
      );
    });

    test('a rolling view matches the list of the day it is read on', () {
      final saved = read({
        'period': {'kind': 'thisWeek'},
      });
      final nextWeek = OverviewPeriod.thisWeek(
        today: DateTime(2026, 10, 21),
        weekStart: CalendarWeekStart.monday,
      );
      expect(
        saved.matches(
          nextWeek,
          OverviewListOptions.defaults,
          const {},
          today: DateTime(2026, 10, 21),
          weekStart: CalendarWeekStart.monday,
        ),
        isTrue,
      );
      expect(
        saved.matches(
          saved.period,
          OverviewListOptions.defaults,
          const {},
          today: DateTime(2026, 10, 21),
          weekStart: CalendarWeekStart.monday,
        ),
        isFalse,
        reason: 'the snapshot is last week by then',
      );
    });
  });

  group('periodOn', () {
    // October 13, 2026 is a Tuesday; eight days later is Wednesday the 21st.
    final later = DateTime(2026, 10, 21);

    test('a view saved on this week reads as the week of the day asked', () {
      final saved = read({
        'period': {'kind': 'thisWeek'},
      });
      expect(saved.period, OverviewWeekPeriod(DateTime.utc(2026, 10, 12)));
      expect(
        saved.periodOn(today: later, weekStart: CalendarWeekStart.monday),
        OverviewWeekPeriod(DateTime.utc(2026, 10, 19)),
      );
      expect(
        saved.periodOn(today: later, weekStart: CalendarWeekStart.sunday),
        OverviewWeekPeriod(DateTime.utc(2026, 10, 18)),
      );
    });

    test('this month and this year roll too', () {
      final month = read({
        'period': {'kind': 'thisMonth'},
      });
      expect(
        month.periodOn(
          today: DateTime(2027, 1, 2),
          weekStart: CalendarWeekStart.monday,
        ),
        const OverviewMonthPeriod(2027, 1),
      );
      final year = read({
        'period': {'kind': 'thisYear'},
      });
      expect(
        year.periodOn(
          today: DateTime(2027, 1, 2),
          weekStart: CalendarWeekStart.monday,
        ),
        const OverviewYearPeriod(2027),
      );
    });

    test('a pinned view or one just picked is its period as is', () {
      final pinned = read({
        'period': {'kind': 'week', 'start': '2026-10-05'},
      });
      expect(
        pinned.periodOn(today: later, weekStart: CalendarWeekStart.monday),
        OverviewWeekPeriod(DateTime.utc(2026, 10, 5)),
      );
      final picked = OverviewView(
        id: 'p',
        name: 'Picked',
        period: OverviewWeekPeriod(DateTime.utc(2026, 10, 12)),
      );
      expect(picked.rollsWithToday, isNull);
      expect(
        picked.periodOn(today: later, weekStart: CalendarWeekStart.monday),
        picked.period,
      );
      final custom = read({
        'period': {
          'kind': 'custom',
          'start': '2026-01-01',
          'end': '2026-03-31',
        },
      });
      expect(
        custom.periodOn(today: later, weekStart: CalendarWeekStart.monday),
        custom.period,
      );
    });
  });

  group('the other axes (D29)', () {
    const axes = CalendarGridFilters(
      priorities: {1, 2},
      eventType: AgendaEventType.recurring,
      timing: CalendarEventTiming.allDay,
      trackedOnly: true,
      linkedNotesOnly: true,
      moneyOnly: true,
      withDescriptionOnly: true,
      countedOnly: true,
      hideEnded: true,
    );
    const plain = OverviewView(
      id: 'x',
      name: 'Gym',
      period: OverviewYearPeriod(2025),
      options: OverviewListOptions(rows: OverviewRows.perEvent),
      categoryIds: {'gym'},
    );
    final withAxes = plain.copyWith(otherAxes: axes);

    tearDown(() => CalendarCategories.updateCache(const []));

    test('a blob with no key reads as before and re-encodes identically', () {
      final blob = jsonEncode(plain.toJson(today: today));
      expect(blob, isNot(contains('"filters"')));
      final decoded = OverviewView.fromJson(
        jsonDecode(blob),
        id: 'x',
        name: 'Gym',
        today: today,
        weekStart: CalendarWeekStart.monday,
      );
      expect(decoded.otherAxes, CalendarGridFilters.none);
      expect(decoded, plain);
      expect(jsonEncode(decoded.toJson(today: today)), blob);
    });

    test('the axes round-trip under one key', () {
      final json = withAxes.toJson(today: today);
      expect(json['filters'], axes.encode());
      expect(roundTrip(withAxes), withAxes);
    });

    test('a category, Missed only or a layer is never kept there; Missed only '
        'keeps its own key (D34)', () {
      final view = plain.copyWith(
        otherAxes: axes.copyWith(
          hiddenCategoryIds: {'work'},
          missedOnly: true,
          showHolidays: false,
          showMoney: false,
          panelShowsAll: true,
        ),
      );
      expect(view.toJson(today: today)['filters'], axes.encode());
      expect(view.toJson(today: today)['missedOnly'], isTrue);
      expect(roundTrip(view).otherAxes, axes.copyWith(missedOnly: true));
      expect(
        read({
          'filters': const CalendarGridFilters(
            hiddenCategoryIds: {'work'},
            missedOnly: true,
            countedOnly: true,
          ).encode(),
        }).otherAxes,
        const CalendarGridFilters(countedOnly: true),
      );
    });

    test('junk under the key is none, never a throw', () {
      for (final junk in [42, true, 'not json', '[1]', '', null, const {}]) {
        expect(read({'filters': junk}).otherAxes, CalendarGridFilters.none);
      }
    });

    bool matches(
      OverviewView view,
      Set<String> categoryIds, {
      CalendarGridFilters otherAxes = CalendarGridFilters.none,
    }) => view.matches(
      view.period,
      view.options,
      categoryIds,
      otherAxes: otherAxes,
      today: today,
      weekStart: CalendarWeekStart.monday,
    );

    test('a view with axes matches only the same axes', () {
      expect(matches(withAxes, {'gym'}, otherAxes: axes), isTrue);
      expect(matches(withAxes, {'gym'}), isFalse);
      expect(
        matches(withAxes, {'gym'}, otherAxes: axes.copyWith(hideEnded: false)),
        isFalse,
      );
      expect(matches(plain, {'gym'}), isTrue);
      expect(matches(plain, {'gym'}, otherAxes: axes), isFalse);
    });

    test('An older build renames a saved view: it loses the other axes and '
        'keeps its categories', () {
      // The keys a build from before the other axes knew: it rewrites a
      // view through them alone.
      const olderKeys = {
        'period',
        'order',
        'rows',
        'missedOnly',
        'holidays',
        'fasting',
        'categories',
      };
      final json = withAxes.toJson(today: today)
        ..removeWhere((key, _) => !olderKeys.contains(key));
      final renamed = OverviewView.fromJson(
        jsonDecode(jsonEncode(json)),
        id: 'x',
        name: 'Gym, renamed',
        today: today,
        weekStart: CalendarWeekStart.monday,
      );
      expect(renamed.otherAxes, CalendarGridFilters.none);
      expect(renamed.categoryIds, {'gym'});
      expect(renamed.options, plain.options);
      expect(renamed.period, plain.period);
      // The list it was saved over, its axes still on, is no longer it.
      expect(matches(renamed, {'gym'}, otherAxes: axes), isFalse);
      expect(matches(renamed, {'gym'}), isTrue);
    });

    test('a layer and the categories in the axes passed are not compared '
        'there; Missed only is, as an axis since D34', () {
      expect(
        matches(
          withAxes,
          {'gym'},
          otherAxes: axes.copyWith(
            hiddenCategoryIds: {'work'},
            showFasting: false,
          ),
        ),
        isTrue,
      );
      expect(
        matches(withAxes, {'gym'}, otherAxes: axes.copyWith(missedOnly: true)),
        isFalse,
      );
    });

    test('under a known catalogue a list is compared by what it shows', () {
      CalendarCategories.updateCache([
        for (final id in ['other', 'gym', 'work'])
          CalendarCategory(
            id: id,
            name: id,
            colorValue: 0xFF1E88E5,
            iconKey: 'event',
            sortOrder: 0,
            isBuiltIn: false,
          ),
      ]);
      expect(
        matches(plain, {'gym', 'gone'}),
        isTrue,
        reason: 'an id no category holds any more changes nothing',
      );
      expect(
        matches(plain.copyWith(categoryIds: const {}), {
          CategoryAllowlist.mineEntry,
        }),
        isTrue,
        reason: 'another spelling of every category',
      );
      expect(matches(plain, {'work'}), isFalse);
    });

    test('with no catalogue the raw sets are compared, as before', () {
      expect(matches(plain, {'gym', 'gone'}), isFalse);
      expect(matches(plain, {'gym'}), isTrue);
    });
  });

  // D34 of `docs/calendar-linked-views-roadmap.md`: Missed only is an axis
  // of the Overview's filter, and a view keeps it under its own key.
  group('Missed only in the view\'s filter (D34)', () {
    const missed = CalendarGridFilters(missedOnly: true);
    const plain = OverviewView(
      id: 'm',
      name: 'Missed',
      period: OverviewYearPeriod(2025),
      categoryIds: {'gym'},
    );

    test('a view saved before this build reads its Missed only into the '
        'filter and writes it back byte for byte', () {
      // What a build that kept Missed only in the list options wrote.
      final blob = jsonEncode({
        'period': {'kind': 'year', 'year': 2025},
        'order': 'oldestFirst',
        'rows': 'everyOccurrence',
        'missedOnly': true,
        'holidays': true,
        'fasting': false,
        'categories': ['gym'],
      });
      final view = read(jsonDecode(blob));
      expect(view.otherAxes, missed);
      expect(jsonEncode(view.toJson(today: today)), blob);
    });

    test('a view saved now round-trips, its key in the same place, and the '
        'filters key never carries it', () {
      final view = plain.copyWith(otherAxes: missed);
      final json = view.toJson(today: today);
      expect(json.keys.toList(), [
        'period',
        'order',
        'rows',
        'missedOnly',
        'holidays',
        'fasting',
        'categories',
      ]);
      expect(json['missedOnly'], isTrue);
      expect(roundTrip(view), view);
      expect(plain.toJson(today: today)['missedOnly'], isFalse);
    });

    test('matches compares it as before', () {
      bool matches(OverviewView view, CalendarGridFilters otherAxes) =>
          view.matches(
            view.period,
            view.options,
            view.categoryIds,
            otherAxes: otherAxes,
            today: today,
            weekStart: CalendarWeekStart.monday,
          );
      final view = plain.copyWith(otherAxes: missed);
      expect(matches(view, missed), isTrue);
      expect(matches(view, CalendarGridFilters.none), isFalse);
      expect(matches(plain, missed), isFalse);
      expect(
        matches(view, missed.copyWith(hiddenCategoryIds: {'x'})),
        isTrue,
        reason: 'the hidden set is the list, compared apart',
      );
    });

    test('axesOf keeps Missed only and the saved-view axes, nothing else', () {
      expect(
        OverviewView.axesOf(
          const CalendarGridFilters(
            hiddenCategoryIds: {'work'},
            missedOnly: true,
            countedOnly: true,
            showHolidays: false,
            panelShowsAll: true,
          ),
        ),
        const CalendarGridFilters(missedOnly: true, countedOnly: true),
      );
    });
  });
}
