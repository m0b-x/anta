import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/constants/calendar_cell_metrics.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/fasting_calendar.dart';
import 'package:anta/constants/public_holidays.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/fasting_appearance.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/day_titles_resolver.dart';
import 'package:anta/services/sidebar_hidden.dart';
import 'package:anta/widgets/calendar_day_bars.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/calendar_filter_sheet.dart';
import 'package:anta/widgets/calendar_title_cell.dart';
import 'package:anta/widgets/event_detail_sheet.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';
import 'support/layout_errors.dart';
import 'support/seated_calendar_harness.dart';

/// The Mac Calendar's grid where its cells name their events
/// (`docs/macos-calendar-spec.md` §3 to §5): when they do, and what a page of
/// them keeps while it turns. One cell on its own is
/// `calendar_title_cell_test.dart`.
void main() {
  final calendar = SeatedCalendar.register();

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  const wide = SeatedCalendar.wide;
  const small = SeatedCalendar.small;
  const month = CalendarFormat.month;
  const twoWeeks = CalendarFormat.twoWeeks;
  const week = CalendarFormat.week;

  final titles = find.byType(CalendarTitleCell);
  final bars = find.byType(CalendarDayCell);

  /// Puts nine events on [day], which has none.
  Future<void> addNine(WidgetTester tester, DateTime day) async {
    for (var i = 1; i <= 9; i++) {
      await calendar.dispatch(
        tester,
        CreateCalendarEvent(
          event: SeatedCalendar.checkup.copyWith(
            id: 'nine$i',
            title: 'Nine $i',
            startDate: day,
          ),
        ),
      );
    }
  }

  int named(WidgetTester tester, DateTime day, String prefix) => tester
      .widgetList<Text>(
        find.descendant(
          of: calendar.titleCell(day),
          matching: find.byType(Text),
        ),
      )
      .where((text) => text.data!.startsWith(prefix))
      .length;

  /// The narrowest window beside a sidebar whose cells have titles, at each
  /// text zoom: 60 wide at the text's own size, and as many letters at others.
  final narrowest = {
    1.0: const Size(1000, 800),
    1.3: const Size(1107, 800),
    2.0: const Size(1124, 800),
  };

  group('a page has titles', () {
    for (final MapEntry(key: zoom, value: surface) in narrowest.entries) {
      // At its own size the sidebar folds before the cells are too narrow.
      if (zoom == 1) continue;
      for (final isNarrower in [false, true]) {
        final width = surface.width - (isNarrower ? 1 : 0);
        testWidgets('${isNarrower ? 'or bars ' : ''}at ${width.round()} x 800 '
            'at a text zoom of $zoom: the least width grows with the text', (
          tester,
        ) async {
          expect(
            await calendar.pump(tester, surface: Size(width, 800), zoom: zoom),
            isEmpty,
          );
          expect(titles, isNarrower ? findsNothing : findsWidgets);
          expect(bars, isNarrower ? findsWidgets : findsNothing);
        });
      }
    }

    for (final (width, hasTitles) in [(768.0, true), (767.0, false)]) {
      testWidgets('${hasTitles ? '' : 'or bars '}at ${width.round()} x 800 '
          'beside the week numbers, which take 28 of the width', (
        tester,
      ) async {
        await calendar.real(
          tester,
          () => calendar.settings.setCalendarShowWeekNumbers(true),
        );
        await calendar.pump(tester, surface: Size(width, 800));
        expect(titles, hasTitles ? findsWidgets : findsNothing);
        expect(bars, hasTitles ? findsNothing : findsWidgets);
      });
    }

    testWidgets('or bars as the day column comes, and titles again as it '
        'goes', (tester) async {
      await calendar.pump(tester, surface: const Size(700, 800));
      for (final hasTitles in [false, true, false, true]) {
        expect(titles, hasTitles ? findsWidgets : findsNothing);
        expect(bars, hasTitles ? findsNothing : findsWidgets);
        expect(
          tester.getSize(calendar.slot(SeatedCalendar.june)).width,
          moreOrLessEquals(hasTitles ? 100 : 380 / 7, epsilon: 0.01),
        );
        expect(
          await layoutErrorsDuring(() async {
            DayColumnHidden.instance.value = !hasTitles;
            await calendar.settle(tester);
          }),
          isEmpty,
        );
      }
    });

    for (final (surface, format, isColumnHidden, hasTitles, why) in [
      (wide, month, false, true, 'cells of 103 in rows of 113'),
      (wide, twoWeeks, false, true, 'cells of 103'),
      (wide, week, false, true, 'cells of 103'),
      (const Size(1000, 800), month, false, true, 'cells of 63'),
      // The sidebar is folded from here on.
      (const Size(740, 800), month, false, true, 'cells of 60'),
      (const Size(739, 800), month, false, false, 'cells under 60'),
      (small, month, false, false, 'cells of 54 in rows of 60'),
      (small, month, true, false, 'rows of 60'),
      (small, twoWeeks, false, false, 'cells of 54'),
      (small, twoWeeks, true, true, 'cells of 100 in rows of 180'),
      (small, week, false, false, 'cells of 54'),
      (small, week, true, true, 'cells of 100'),
    ]) {
      testWidgets('${hasTitles ? '' : 'or bars '}at ${surface.width.round()} x '
          '${surface.height.round()} in ${format.name}, the day column '
          '${isColumnHidden ? 'hidden' : 'shown'}: $why', (tester) async {
        DayColumnHidden.instance.value = isColumnHidden;
        expect(
          await calendar.pump(tester, surface: surface, format: format),
          isEmpty,
        );
        expect(titles, hasTitles ? findsWidgets : findsNothing);
        expect(bars, hasTitles ? findsNothing : findsWidgets);
        expect(
          calendar.inCell(SeatedCalendar.two, 'Leg day'),
          hasTitles ? findsOneWidget : findsNothing,
        );
      });
    }

    // The bar, the header and the weekdays take 120; six rows share the rest.
    for (final (zoom, least) in [(1.0, 67), (1.3, 75), (2.0, 77)]) {
      for (final (height, hasTitles) in [
        (120.0 + 6 * least, true),
        (120.0 + 6 * least - 1, false),
      ]) {
        testWidgets('${hasTitles ? '' : 'or bars '}at a text zoom of $zoom in '
            'a window ${height.round()} high, by the height of six rows '
            'whatever the month has: $least is the least', (tester) async {
          // Four weeks, in rows half as high again.
          expect(
            await calendar.pump(
              tester,
              surface: Size(1280, height),
              day: SeatedCalendar.february,
              zoom: zoom,
            ),
            isEmpty,
          );
          expect(titles, hasTitles ? findsWidgets : findsNothing);
          expect(
            tester.getSize(calendar.slot(SeatedCalendar.february)).height,
            moreOrLessEquals((height - 120) / 4, epsilon: 0.01),
          );
        });
      }
    }

    testWidgets('and keeps them while a month of five weeks turns to one of '
        'six, each in rows of its own height', (tester) async {
      await calendar.pump(tester, day: SeatedCalendar.may);
      final heights = <int, Set<double>>{};
      final gesture = await tester.startGesture(
        tester.getCenter(calendar.grid),
      );
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(-30, 0));
        await calendar.frame(tester);
        expect(bars, findsNothing);
        for (final cell in tester.widgetList<CalendarTitleCell>(titles)) {
          if (cell.day.day != 14) continue;
          (heights[cell.day.month] ??= {}).add(cell.rowHeight.roundToDouble());
          expect(
            tester.getSize(calendar.titleCell(cell.day)).height,
            moreOrLessEquals(cell.rowHeight, epsilon: 0.01),
          );
        }
      }
      await gesture.up();
      await calendar.settle(tester);
      expect(heights, {
        5: {136.0},
        6: {113.0},
      });
    });
  });

  group('a day of nine events', () {
    final day = DateTime.utc(2025, 6, 3);
    final inMay = DateTime.utc(2025, 5, 20);

    for (final (surface, format, on, shown) in [
      (wide, month, day, 3),
      (wide, month, inMay, 4),
      (wide, twoWeeks, day, 9),
      (wide, week, day, 9),
      (small, twoWeeks, day, 6),
      (small, week, day, 9),
    ]) {
      testWidgets('names $shown at ${surface.width.round()} x '
          '${surface.height.round()} in ${format.name}'
          '${on == inMay ? ' of five weeks' : ''}', (tester) async {
        DayColumnHidden.instance.value = surface == small;
        await calendar.pump(tester, surface: surface, day: on, format: format);
        expect(await layoutErrorsDuring(() => addNine(tester, on)), isEmpty);
        expect(named(tester, on, 'Nine'), shown);
        expect(named(tester, on, '+'), shown == 9 ? 0 : 1);
        if (shown < 9) {
          expect(calendar.inCell(on, '+${9 - shown} more'), findsOneWidget);
        }
        // In the order of the day.
        final names = tester
            .widget<CalendarTitleCell>(calendar.titleCell(on))
            .content
            .titles;
        expect(
          names.map((title) => title.event),
          calendar.bloc.eventsForDay(on),
        );
      });
    }

    testWidgets('counts no holiday: it has its own line, first', (
      tester,
    ) async {
      await calendar.pump(tester);
      final info = PublicHolidays.holidayOn(SeatedCalendar.holiday)!;
      final name = PublicHolidays.labelOf(
        info,
        lookupAppLocalizations(const Locale('en')),
      );
      expect(calendar.inCell(SeatedCalendar.holiday, name), findsOneWidget);
      expect(named(tester, SeatedCalendar.holiday, 'Whit'), greaterThan(2));
      expect(named(tester, SeatedCalendar.holiday, '+'), 0);
    });

    testWidgets('says the same whatever the most bars and their style are', (
      tester,
    ) async {
      await calendar.real(tester, () async {
        await calendar.settings.setCalendarMaxDayBars(1);
        await calendar.settings.setCalendarMarkerStyle(
          CalendarMarkerStyle.dots,
        );
      });
      await calendar.pump(tester);
      expect(named(tester, SeatedCalendar.six, 'Six'), 3);
      expect(calendar.inCell(SeatedCalendar.six, '+3 more'), findsOneWidget);
      expect(find.byType(CalendarDayBars), findsNothing);
    });
  });

  for (final locale in ['en', 'de', 'ro']) {
    for (final zoom in [1.0, 1.3, 2.0]) {
      for (final (surface, isDark) in [
        (wide, false),
        (wide, true),
        (narrowest[zoom]!, false),
      ]) {
        testWidgets('in $locale at a text zoom of $zoom, '
            '${isDark ? 'dark' : 'light'}, nothing overflows at '
            '${surface.width.round()} x 800', (tester) async {
          final more = lookupAppLocalizations(
            Locale(locale),
          ).calendarMoreEvents;
          expect(
            await calendar.pump(
              tester,
              surface: surface,
              locale: Locale(locale),
              zoom: zoom,
              isDark: isDark,
            ),
            isEmpty,
          );
          final shown = named(tester, SeatedCalendar.six, 'Six');
          expect(shown, inInclusiveRange(2, 3));
          final count = tester
              .widgetList<Text>(
                find.descendant(
                  of: calendar.titleCell(SeatedCalendar.six),
                  matching: find.byType(Text),
                ),
              )
              .last
              .data;
          expect(
            count,
            surface == wide
                ? more(6 - shown)
                : anyOf(more(6 - shown), '+${6 - shown}'),
          );
        });
      }
    }
  }

  testWidgets('the weekdays stand at the end of their columns, over the '
      'numbers, and the week numbers between their own lines', (tester) async {
    await calendar.real(
      tester,
      () => calendar.settings.setCalendarShowWeekNumbers(true),
    );
    await calendar.pump(tester);
    final cell = tester.getRect(calendar.titleCell(DateTime.utc(2025, 6, 16)));
    expect(tester.getRect(find.text('Mon')).right, closeTo(cell.right - 10, 1));
    final number = find.descendant(
      of: calendar.table,
      matching: find.text('25'),
    );
    final box = tester.widget<DecoratedBox>(
      find
          .ancestor(of: number.first, matching: find.byType(DecoratedBox))
          .first,
    );
    final border =
        (box.decoration as BoxDecoration).border! as BorderDirectional;
    expect(border.top.width, 1);
    expect(border.end.width, 1);
    expect(border.start, BorderSide.none);
  });

  testWidgets('a cell is handed what its day is: today, a weekend, the first '
      'of a week from Sunday, its tint, its mark in the rail and a strong '
      'fast', (tester) async {
    const orthodox = FastingTradition.orthodox;
    await calendar.real(tester, () async {
      final settings = calendar.settings;
      await settings.setCalendarDayRailStyle(DayRailStyle.line);
      await settings.setCalendarEventTint(true);
      await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
      await settings.setFastingTraditions({orthodox});
      await settings.setFastingAppearance(
        const FastingAppearance().withStyle(
          orthodox,
          const FastingTraditionStyle(style: FastingDisplayStyle.strong),
        ),
      );
    });
    final DateTime(:year, :month, :day) = DateTime.now();
    await calendar.pump(tester);
    await calendar.dispatch(
      tester,
      CreateCalendarEvent(
        event: SeatedCalendar.checkup.copyWith(
          id: 'walk',
          title: 'Walk',
          startDate: DateTime.utc(year, month - 1),
          rule: const DailyRecurrence(),
          tracksPresence: true,
        ),
      ),
    );
    // A new event takes the grid to its first day.
    await calendar.dispatch(
      tester,
      SeatedCalendar.select(DateTime.utc(year, month, day)),
    );
    final cells = tester.widgetList<CalendarTitleCell>(titles).toList();
    expect(cells.length, greaterThanOrEqualTo(28));
    final fasts = <bool>{};
    for (final cell in cells) {
      final day = cell.day;
      final fast = FastingCalendar.cellStyleForUtcDay(day).numberColor;
      expect(
        (
          cell.isWeekend,
          cell.isFirstColumn,
          cell.tint.wash != null,
          cell.railMarks.length,
          cell.railLabel?.contains('Walk'),
          cell.fastingNumberColor,
        ),
        (
          day.weekday >= DateTime.saturday,
          day.weekday == DateTime.sunday,
          true,
          1,
          true,
          fast,
        ),
        reason: '$day',
      );
      fasts.add(fast != null);
    }
    // Some day of every month is one, and in Lent all of a month can be.
    expect(fasts, contains(true));
    // The clock can pass midnight on the way.
    final now = DateTime.now();
    expect(
      cells.singleWhere((cell) => cell.isToday).day,
      anyOf(
        DateTime.utc(year, month, day),
        DateTime.utc(now.year, now.month, now.day),
      ),
    );
  });

  group('while a page turns', () {
    /// The first of the month whose page each cell of the grid lies on, from
    /// the days of that page that are no other month's.
    void eachPage(
      WidgetTester tester,
      void Function(DateTime month, List<CalendarTitleCell> cells) look,
    ) {
      final pages = <int, List<CalendarTitleCell>>{};
      for (final element in titles.evaluate()) {
        final index = element
            .findAncestorWidgetOfExactType<IndexedSemantics>()!
            .index;
        (pages[index] ??= []).add(element.widget as CalendarTitleCell);
      }
      final first = CalendarBounds.earliest;
      for (final MapEntry(key: index, value: cells) in pages.entries) {
        look(DateTime.utc(first.year, first.month + index), cells);
      }
    }

    for (final (name, turn) in [
      ('an arrow', (WidgetTester tester) => tester.tap(calendar.next)),
      (
        'a date picked',
        (WidgetTester tester) async =>
            calendar.bloc.add(SeatedCalendar.select(DateTime.utc(2025, 7, 16))),
      ),
    ]) {
      testWidgets('$name leaves every cell what its page makes it, the '
          'selected one too', (tester) async {
        // Of June, and on the page of July as well.
        final last = DateTime.utc(2025, 6, 30);
        await calendar.pump(tester, day: last);
        await calendar.dispatch(
          tester,
          CreateCalendarEvent(
            event: SeatedCalendar.checkup.copyWith(id: 'last', startDate: last),
          ),
        );
        double strength(CalendarTitleCell cell) => tester
            .widget<Text>(
              find.descendant(
                of: find.byWidget(cell),
                matching: find.text('Checkup'),
              ),
            )
            .style!
            .color!
            .a;

        final both = <int, int>{};
        await turn(tester);
        for (var i = 0; i < 16; i++) {
          await calendar.answer(tester);
          await calendar.frame(tester, const Duration(milliseconds: 20));
          eachPage(tester, (month, cells) {
            for (final cell in cells) {
              expect(
                cell.isOutside,
                cell.day.month != month.month,
                reason: '${cell.day} on the page of $month',
              );
              expect(cell.isSelected, isSameDay(cell.day, calendar.selected));
              if (cell.day != last) continue;
              both.update(month.month, (seen) => seen + 1, ifAbsent: () => 1);
              expect(
                strength(cell),
                closeTo(month.month == 6 ? 1 : 0.65, 0.005),
              );
            }
          });
        }
        expect(both.keys, containsAll([6, 7]));
        await calendar.settle(tester);
      });
    }

    testWidgets('a day is resolved once, and again when something of it '
        'changed', (tester) async {
      await calendar.pump(tester);
      final seen = <DateTime, DayTitles>{};
      void look() {
        for (final cell in tester.widgetList<CalendarTitleCell>(titles)) {
          expect(
            cell.content,
            same(seen.putIfAbsent(cell.day, () => cell.content)),
            reason: '${cell.day}',
          );
        }
      }

      look();
      await tester.tap(calendar.next);
      for (var i = 0; i < 16; i++) {
        await calendar.answer(tester);
        await calendar.frame(tester, const Duration(milliseconds: 20));
        look();
      }
      await calendar.settle(tester);
      await calendar.click(tester, calendar.previous);
      look();
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(SeatedCalendar.one),
      );
      look();
      expect(seen.length, greaterThan(42));

      final before = seen[SeatedCalendar.two];
      await calendar.dispatch(
        tester,
        CreateCalendarEvent(
          event: SeatedCalendar.checkup.copyWith(id: 'new', title: 'New'),
        ),
      );
      final after = tester
          .widget<CalendarTitleCell>(calendar.titleCell(SeatedCalendar.two))
          .content;
      expect(after, isNot(same(before)));
      expect(after.titles, hasLength(3));
    });

    /// The days whose cells [act] has built, one for every time.
    Future<List<DateTime>> builtBy(
      WidgetTester tester,
      Future<void> Function() act,
    ) async {
      final built = <DateTime>[];
      debugOnRebuildDirtyWidget = (element, _) {
        if (element.widget case CalendarTitleCell(:final day)) built.add(day);
      };
      try {
        await act();
      } finally {
        debugOnRebuildDirtyWidget = null;
      }
      return built;
    }

    testWidgets('the cells of the month that comes are built, once each, and '
        'none of the one that goes, but for the days of the keys', (
      tester,
    ) async {
      await calendar.pump(tester);
      final built = await builtBy(tester, () async {
        await tester.tap(calendar.next);
        await calendar.settle(tester);
      });
      expect(calendar.state.focusedDay.month, 7);
      // The day that had them and the one that gets them are told as the turn
      // starts and ends, for the line they may show.
      final ofKeys = [SeatedCalendar.june, DateTime.utc(2025, 7)];
      // July's five weeks, from Monday the 30th of June.
      expect(built.where((day) => !ofKeys.contains(day)), [
        for (var i = 0; i < 35; i++)
          if (i != 1) DateTime.utc(2025, 6, 30 + i),
      ]);
      expect(built.toSet(), containsAll(ofKeys));
    });

    testWidgets('a step of the arrow keys builds the day it leaves and the '
        'one it comes to', (tester) async {
      DateTime june(int day) => DateTime.utc(2025, 6, day);
      await calendar.pump(tester);
      await calendar.clickAt(tester, calendar.beside(tester, june(11)));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await calendar.settle(tester);
      final built = await builtBy(tester, () async {
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await calendar.settle(tester);
      });
      expect(calendar.selected, june(13));
      expect(built, [june(12), june(13)]);
    });

    testWidgets('a cell it has kept goes with the theme, the language and the '
        'zoom', (tester) async {
      const english = Locale('en');
      final around = ValueNotifier((
        theme: AppTheme.light(),
        locale: english,
        zoom: 1.0,
      ));
      addTearDown(around.dispose);
      useMacLayout(tester, surface: wide);
      await tester.pumpWidget(
        calendar.shell.app(
          builder: (_, child) => calendar.underBlocs(
            ValueListenableBuilder(
              valueListenable: around,
              builder: (context, around, _) => Localizations.override(
                context: context,
                locale: around.locale,
                child: MediaQuery.withClampedTextScaling(
                  minScaleFactor: around.zoom,
                  maxScaleFactor: around.zoom,
                  child: Theme(data: around.theme, child: child!),
                ),
              ),
            ),
          ),
        ),
      );
      await calendar.frame(tester);
      await calendar.openCalendar(tester);
      final grid = tester.state(calendar.table);

      for (final next in [
        (theme: AppTheme.dark(), locale: english, zoom: 1.0),
        (theme: AppTheme.dark(), locale: const Locale('de'), zoom: 1.0),
        (theme: AppTheme.dark(), locale: const Locale('de'), zoom: 1.3),
      ]) {
        around.value = next;
        await calendar.settle(tester);
        final look = tester
            .widget<CalendarTitleCell>(calendar.titleCell(SeatedCalendar.two))
            .look;
        expect(look.surface, next.theme.colorScheme.surface);
        expect(
          look.moreWords(2),
          lookupAppLocalizations(next.locale).calendarMoreEvents(2),
        );
        expect(
          look.line,
          CalendarCellMetrics.lineHeight(TextScaler.linear(next.zoom)),
        );
      }
      expect(tester.state(calendar.table), same(grid));
    });
  });

  group('a click', () {
    Finder title(String id, DateTime day) =>
        calendar.byId(SemanticsIds.calendarTitle(id, day));

    testWidgets('on a title selects its day and opens its details, once '
        'however fast', (tester) async {
      await calendar.pump(tester);
      expect(calendar.selected, SeatedCalendar.june);
      final at = tester.getCenter(title('dentist', SeatedCalendar.one));
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
      await tester.tapAt(at, kind: PointerDeviceKind.mouse);
      await calendar.settle(tester);
      expect(calendar.selected, SeatedCalendar.one);
      expect(calendar.details, findsOneWidget);
      expect(
        tester.widget<EventDetailSheet>(calendar.details).event.id,
        'dentist',
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await calendar.settle(tester);
      expect(calendar.details, findsNothing);
      expect(calendar.selected, SeatedCalendar.one);
    });

    testWidgets("on a title of a neighbour's day turns no page", (
      tester,
    ) async {
      final outside = DateTime.utc(2025, 7, 2);
      await calendar.pump(tester);
      await calendar.dispatch(
        tester,
        CreateCalendarEvent(
          event: SeatedCalendar.checkup.copyWith(
            id: 'july',
            startDate: outside,
          ),
        ),
      );
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(SeatedCalendar.june),
      );
      await calendar.click(tester, title('july', outside));
      expect(calendar.details, findsOneWidget);
      expect(calendar.selected, outside);
      expect(calendar.state.focusedDay, DateTime.utc(2025, 6, 30));
    });

    for (final isHidden in [true, false]) {
      testWidgets('on "+N more" selects the day, with the day column '
          '${isHidden ? 'hidden, which it shows' : 'shown'}', (tester) async {
        DayColumnHidden.instance.value = isHidden;
        await calendar.pump(tester);
        await calendar.click(
          tester,
          calendar.byId(SemanticsIds.calendarMoreEvents(SeatedCalendar.six)),
        );
        expect(calendar.selected, SeatedCalendar.six);
        expect(DayColumnHidden.instance.value, isFalse);
        expect(calendar.byId(SemanticsIds.eventRow('six6')), findsOneWidget);
        expect(calendar.details, findsNothing);
      });
    }

    for (final (name, target) in [
      ('a title', () => title('dentist', SeatedCalendar.one)),
      (
        '"+N more"',
        () =>
            calendar.byId(SemanticsIds.calendarMoreEvents(SeatedCalendar.six)),
      ),
    ]) {
      testWidgets('on $name does nothing while a panel is on its way, which '
          'reads something first', (tester) async {
        DayColumnHidden.instance.value = true;
        await calendar.pump(tester);
        await tester.tap(calendar.byId(SemanticsIds.calendarFilterOpen));
        expect(find.byType(CalendarFilterSheet), findsNothing);
        await tester.tap(target(), kind: PointerDeviceKind.mouse);
        await calendar.settle(tester);
        expect(find.byType(CalendarFilterSheet), findsOneWidget);
        expect(calendar.details, findsNothing);
        expect(calendar.selected, SeatedCalendar.june);
        expect(DayColumnHidden.instance.value, isTrue);
      });
    }

    testWidgets('beside a title, on the number or on a holiday selects the '
        'day at once and opens nothing', (tester) async {
      await calendar.pump(tester);
      for (final (day, at) in [
        (SeatedCalendar.one, const Offset(50, 100)),
        (SeatedCalendar.two, const Offset(90, 16)),
        (SeatedCalendar.holiday, const Offset(40, 36)),
      ]) {
        await tester.tapAt(
          tester.getTopLeft(calendar.titleCell(day)) + at,
          kind: PointerDeviceKind.mouse,
        );
        // No wait for a second click, nor for a long press.
        await calendar.answer(tester);
        expect(calendar.selected, day);
        await calendar.settle(tester);
        expect(calendar.details, findsNothing);
      }
    });

    testWidgets('that goes on as a sideways drag turns the page, and opens '
        'nothing', (tester) async {
      await calendar.pump(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(title('checkup', SeatedCalendar.two)),
      );
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(-40, 0));
        await calendar.frame(tester);
      }
      await gesture.up();
      await calendar.settle(tester);
      expect(calendar.state.focusedDay.month, 7);
      expect(calendar.selected, SeatedCalendar.june);
      expect(calendar.details, findsNothing);
    });
  });

  group('to a screen reader', () {
    SemanticsNode node(WidgetTester tester, String label) =>
        tester.getSemantics(find.bySemanticsLabel(label));

    testWidgets('a day is its date with its titles inside it, and the one '
        'selected says so', (tester) async {
      await calendar.pump(tester);
      final two = node(tester, 'Wednesday, June 18, 2025');
      final data = two.getSemanticsData();
      expect(data.flagsCollection.isSelected, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      final inside = <String>[];
      two.visitChildren((child) {
        inside.add(child.label);
        return true;
      });
      expect(inside, ['Checkup, All day', 'Leg day, 6:00 PM']);
      expect(
        node(
          tester,
          'Wednesday, June 11, 2025',
        ).getSemanticsData().flagsCollection.isSelected,
        Tristate.none,
      );
    });

    testWidgets('the selected day says so in a cell with bars too', (
      tester,
    ) async {
      await calendar.pump(tester, surface: small);
      final data = node(tester, 'Wednesday, June 18, 2025').getSemanticsData();
      expect(data.flagsCollection.isSelected, Tristate.isTrue);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
    });
  });

  testWidgets('the layers and the missed look of the grid are its titles\' '
      'too', (tester) async {
    await calendar.pump(tester);
    await calendar.dispatch(
      tester,
      CreateCalendarEvent(
        event: SeatedCalendar.checkup.copyWith(
          id: 'walk',
          title: 'Walk',
          rule: const DailyRecurrence(),
          tracksPresence: true,
        ),
      ),
    );
    await calendar.dispatch(
      tester,
      SetOccurrencePresence(
        eventId: 'walk',
        day: SeatedCalendar.two,
        status: PresenceStatus.missed,
      ),
    );
    DayTitle walk(DateTime day) => tester
        .widget<CalendarTitleCell>(calendar.titleCell(day))
        .content
        .titles
        .singleWhere((title) => title.event.id == 'walk');
    expect(walk(SeatedCalendar.two).missed, isTrue);
    expect(walk(DateTime.utc(2025, 6, 19)).missed, isFalse);

    await calendar.dispatch(
      tester,
      const ChangeCalendarFilters(
        filters: CalendarGridFilters(showHolidays: false),
      ),
    );
    expect(
      tester
          .widget<CalendarTitleCell>(calendar.titleCell(SeatedCalendar.holiday))
          .content
          .holiday,
      isNull,
    );
  });
}
