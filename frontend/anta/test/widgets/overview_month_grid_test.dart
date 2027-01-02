import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_bounds.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/day_bar.dart';
import 'package:anta/models/day_cell_tint.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/day_titles_resolver.dart';
import 'package:anta/utils/marker_contrast.dart';
import 'package:anta/widgets/calendar_day_bars.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/calendar_title_cell.dart';
import 'package:anta/widgets/overview_month_grid.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/mac_layout_variant.dart';

/// The month of the Mac's Overview on its own: what its cells are handed, what
/// it tells of a click and of the keys (`docs/macos-overview-spec.md` §2, §5).
/// In the real font, for what a cell has room for goes by its text.
void main() {
  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
  });

  /// As in a window of 1280 × 800, and in the smallest.
  const wide = Size(720, 680);
  const narrow = Size(380, 360);

  /// Six weeks from a Monday on, and five.
  final june = DateTime.utc(2025, 6);
  final july = DateTime.utc(2025, 7);
  DateTime day(int day) => DateTime.utc(2025, 6, day);

  const blue = Color(0xFF1E88E5);

  DayTitle title(String name) => DayTitle(
    event: CalendarEvent(
      id: name,
      title: name,
      categoryId: 'gym',
      startDate: june,
      rule: const OneTimeRecurrence(),
    ),
    color: blue,
    missed: false,
    hollow: false,
    partnerLabel: null,
  );

  DayBar bar(String name) =>
      DayBar(key: name, color: blue, priority: 0, semanticLabel: name);

  /// Two days with an event, one with more than fit, one of July, and one of
  /// May that no cell of June may show.
  final names = {
    day(10): ['Swim'],
    day(18): ['Run'],
    day(20): [for (var i = 1; i <= 9; i++) 'E$i'],
    DateTime.utc(2025, 7, 1): ['Away'],
    DateTime.utc(2025, 5, 31): ['Before'],
  };

  /// What the grid told its host, which does as the Overview will.
  final told = <String>[];
  setUp(told.clear);
  late DateTime month;
  DateTime? picked;

  /// The days a search or a filter has emptied since.
  final emptied = <DateTime>{};
  setUp(emptied.clear);

  /// The months a slow host has still to turn to.
  final waiting = <DateTime>[];
  setUp(waiting.clear);

  /// What the grid asked its host of the days.
  final asked = <String>[];
  setUp(asked.clear);

  /// Changes what is the host's own.
  late StateSetter change;

  String iso(DateTime day) => day.toIso8601String().substring(5, 10);

  Future<void> pump(
    WidgetTester tester, {
    Size size = wide,
    DateTime? from,
    DateTime? today,
    CalendarAppearance appearance = const CalendarAppearance(),
    Map<DateTime, DayCellTint> tints = const {},
    Map<DateTime, Color> fastingNumbers = const {},
    bool hasDayMenu = false,
    bool isSlow = false,
    bool isDark = false,
    double zoom = 1,
    Locale locale = const Locale('en'),
  }) async {
    useMacLayout(tester);
    month = from ?? june;
    picked = null;
    await tester.pumpWidget(
      MaterialApp(
        theme: isDark ? AppTheme.dark() : AppTheme.light(),
        themeAnimationDuration: Duration.zero,
        locale: locale,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: MediaQuery.withClampedTextScaling(
          minScaleFactor: zoom,
          maxScaleFactor: zoom,
          child: Scaffold(
            body: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TextField(),
                SizedBox.fromSize(
                  size: size,
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      change = setState;
                      return OverviewMonthGrid(
                        month: month,
                        today: today ?? DateTime.utc(2030),
                        pickedDay: picked,
                        appearance: appearance,
                        ground: Theme.of(context).colorScheme.pageGround,
                        canPick: (day) =>
                            names.containsKey(day) && !emptied.contains(day),
                        titlesFor: (day) {
                          asked.add('titles ${iso(day)}');
                          return DayTitles(
                            titles: [
                              if (!emptied.contains(day))
                                ...?names[day]?.map(title),
                            ],
                          );
                        },
                        barsFor: (day) => [
                          if (!emptied.contains(day)) ...?names[day]?.map(bar),
                        ],
                        tintFor: (day) {
                          asked.add('tint ${iso(day)}');
                          return tints[day] ?? DayCellTint.empty;
                        },
                        fastingNumberColorFor: (day) => fastingNumbers[day],
                        onDayPicked: (day) {
                          told.add('pick ${iso(day)}');
                          setState(() => picked = day);
                        },
                        onWholeMonth: () {
                          told.add('whole month');
                          setState(() => picked = null);
                        },
                        onMonthLeft: (day) {
                          told.add('leave for ${iso(day)}');
                          final to = DateTime.utc(day.year, day.month);
                          if (isSlow) {
                            waiting.add(to);
                            return;
                          }
                          setState(() {
                            month = to;
                            picked = null;
                          });
                        },
                        onMonthSwiped: (to) {
                          told.add('swipe to ${to.year}-${iso(to)}');
                          setState(() {
                            month = to;
                            picked = null;
                          });
                        },
                        onMorePressed: (day) {
                          told.add('more ${iso(day)}');
                          setState(() => picked = day);
                        },
                        onEventPressed: (event, day) =>
                            told.add('open ${event.title} ${iso(day)}'),
                        onEventMenu: (event, day, _) =>
                            told.add('menu of ${event.title} ${iso(day)}'),
                        onDayMenu: hasDayMenu
                            ? (day, _) => told.add('menu of ${iso(day)}')
                            : null,
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  final grid = find.byType(OverviewMonthGrid);

  Finder byDay(DateTime day) =>
      find.bySemanticsIdentifier(OverviewMonthGrid.dayIdentifier(day));

  SemanticsData spoken(WidgetTester tester, DateTime day) =>
      tester.getSemantics(byDay(day)).getSemanticsData();

  CalendarTitleCell cellOf(WidgetTester tester, DateTime day, {int at = 0}) =>
      tester
          .widgetList<CalendarTitleCell>(find.byType(CalendarTitleCell))
          .where((cell) => cell.day == day)
          .elementAt(at);

  /// At the foot of a cell, where no title is.
  Future<void> click(
    WidgetTester tester,
    DateTime day, {
    int buttons = kPrimaryButton,
  }) async {
    await tester.tapAt(
      tester.getRect(byDay(day)).bottomCenter - const Offset(0, 6),
      kind: PointerDeviceKind.mouse,
      buttons: buttons,
    );
    await tester.pump();
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pump();
  }

  /// The day that shows the line of the keys.
  Iterable<DateTime> lines(WidgetTester tester) => tester
      .widgetList<CalendarTitleCell>(find.byType(CalendarTitleCell))
      .where((cell) => cell.hasLine)
      .map((cell) => cell.day);

  Future<void> turnTo(
    WidgetTester tester,
    DateTime to, {
    DateTime? picks,
  }) async {
    change(() {
      month = to;
      picked = picks;
    });
    await tester.pump();
  }

  Color inkOf(WidgetTester tester, Finder number) =>
      tester.renderObject<RenderParagraph>(number).text.style!.color!;

  /// How [color] is told apart from the ground of the page.
  double contrastOf(WidgetTester tester, Color color) {
    final ground = Theme.of(tester.element(grid)).colorScheme.pageGround;
    return MarkerContrast.contrastRatio(
      Color.alphaBlend(color, ground).computeLuminance(),
      ground.computeLuminance(),
    );
  }

  /// The disc or the ring round a [number].
  Iterable<Decoration> marksRound(WidgetTester tester, Finder number) => tester
      .widgetList<DecoratedBox>(
        find.ancestor(
          of: number,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is DecoratedBox &&
                widget.decoration is BoxDecoration &&
                (widget.decoration as BoxDecoration).shape == BoxShape.circle,
          ),
        ),
      )
      .map((box) => box.decoration);

  group('the month', () {
    for (final (name, month, weeks, first) in [
      ('six weeks', june, 6, DateTime.utc(2025, 5, 26)),
      ('five weeks', july, 5, DateTime.utc(2025, 6, 30)),
    ]) {
      testWidgets('of $name shares the height among them, under weekdays of '
          '24', (tester) async {
        await pump(tester, from: month);
        final cells = find.byType(CalendarTitleCell);
        expect(cells, findsNWidgets(weeks * 7));
        expect(tester.widget<CalendarTitleCell>(cells.first).day, first);
        final at = tester.getRect(grid);
        final top = tester.getRect(cells.first);
        final last = tester.getRect(cells.last);
        expect(top.topLeft, at.topLeft + const Offset(0, 24));
        expect(top.height, closeTo((680 - 24) / weeks, 0.01));
        expect(top.width, closeTo(720 / 7, 0.01));
        expect(last.right, closeTo(at.right, 0.01));
        expect(last.bottom, closeTo(at.bottom, 0.01));
      });
    }

    testWidgets('begins on the day the appearance says, with the numbers of '
        'its weeks', (tester) async {
      await pump(
        tester,
        from: DateTime.utc(2027),
        appearance: const CalendarAppearance(
          weekStart: CalendarWeekStart.monday,
          showWeekNumbers: true,
        ),
      );
      // Friday the first is of the old year's last week.
      for (final number in ['53', '1', '2', '3', '4']) {
        final texts = find.text(number);
        expect(
          texts.evaluate().where(
            (text) =>
                text.findAncestorWidgetOfExactType<CalendarTitleCell>() == null,
          ),
          hasLength(1),
          reason: number,
        );
      }
      expect(tester.getTopLeft(find.byType(CalendarTitleCell).first).dx, 28);

      await pump(
        tester,
        appearance: const CalendarAppearance(
          weekStart: CalendarWeekStart.sunday,
        ),
      );
      final first = find.byType(CalendarTitleCell).first;
      expect(tester.widget<CalendarTitleCell>(first).day, june);
      expect(tester.getTopLeft(first).dx, 0);
    });

    testWidgets('has names where a cell has the room, by six weeks whatever '
        'it has, and bars where not', (tester) async {
      // A row of six needs 67 for a name.
      for (final (size, zoom, hasNames) in [
        (wide, 1.0, true),
        (const Size(420, 24 + 6 * 67), 1.0, true),
        (const Size(419, 24 + 6 * 67), 1.0, false),
        (const Size(420, 24 + 6 * 67 - 1), 1.0, false),
        (const Size(420, 24 + 6 * 67), 1.1, false),
        (narrow, 1.0, false),
      ]) {
        for (final month in [june, july]) {
          final reason = '$size at $zoom, $month';
          await pump(tester, size: size, zoom: zoom, from: month);
          expect(
            find.byType(CalendarTitleCell),
            hasNames ? findsWidgets : findsNothing,
            reason: reason,
          );
          expect(
            find.byType(CalendarDayCell),
            hasNames ? findsNothing : findsWidgets,
            reason: reason,
          );
          expect(tester.takeException(), isNull, reason: reason);
        }
      }
    });

    testWidgets('stands on the ground it is given, without a day rail', (
      tester,
    ) async {
      await pump(
        tester,
        appearance: const CalendarAppearance(dayRailStyle: DayRailStyle.dot),
      );
      final look = cellOf(tester, day(10)).look;
      final scheme = Theme.of(tester.element(grid)).colorScheme;
      expect(scheme.pageGround, isNot(scheme.surface));
      expect(look.surface, scheme.pageGround);
      expect(look.railStyle, DayRailStyle.none);
    });

    for (final size in [wide, narrow]) {
      testWidgets("at ${size.width} a neighbour's day is its number alone, "
          'answers nothing and is not spoken', (tester) async {
        final tint = DayCellTint(wash: blue.withValues(alpha: 0.2));
        await pump(
          tester,
          size: size,
          tints: {DateTime.utc(2025, 5, 31): tint, day(10): tint},
          hasDayMenu: true,
        );
        expect(find.text('Before'), findsNothing);
        final number = find.text('31');
        expect(number, findsOneWidget);
        if (size == wide) {
          final cell = cellOf(tester, DateTime.utc(2025, 5, 31));
          expect(cell.isOutside, isTrue);
          expect(cell.content, same(DayTitles.empty));
          expect(cell.tint, DayCellTint.empty);
          expect(cellOf(tester, day(10)).tint, tint);
          expect(
            tester.renderObject<RenderParagraph>(number).text.style!.color!.a,
            closeTo(0.65, 0.005),
          );
        } else {
          // A cell of June alone is asked for its tint.
          final tinted = tester
              .widgetList<CalendarDayCell>(find.byType(CalendarDayCell))
              .where((cell) => cell.tint != DayCellTint.empty);
          expect(tinted.single.day, day(10));
          expect(asked, isNot(contains('tint 05-31')));
          // The days of June that hold something.
          expect(find.byType(CalendarDayBars), findsNWidgets(3));
          expect(inkOf(tester, number).a, closeTo(0.65, 0.005));
        }
        expect(
          find.descendant(of: grid, matching: find.byType(Opacity)),
          findsNothing,
        );
        for (final buttons in [kPrimaryButton, kSecondaryButton]) {
          await tester.tapAt(
            tester.getCenter(number),
            kind: PointerDeviceKind.mouse,
            buttons: buttons,
          );
        }
        expect(told, isEmpty);
        expect(byDay(DateTime.utc(2025, 5, 31)), findsNothing);
        expect(find.bySemanticsLabel('31'), findsNothing);
      });
    }

    for (final size in [wide, narrow]) {
      for (final isDark in [false, true]) {
        testWidgets("at ${size.width}${isDark ? ' in dark' : ''} a "
            "neighbour's number can be read, a weekend's in its colour too", (
          tester,
        ) async {
          await pump(
            tester,
            size: size,
            from: july,
            isDark: isDark,
            appearance: const CalendarAppearance(highlightWeekends: true),
          );
          // Monday the 30th of June, and Sunday the 3rd of August.
          final plain = inkOf(tester, find.text('30').first);
          final weekend = inkOf(tester, find.text('3').last);
          expect(contrastOf(tester, plain), greaterThanOrEqualTo(4.5));
          expect(contrastOf(tester, weekend), greaterThanOrEqualTo(4.5));
          expect(plain.a, closeTo(0.65, 0.005));
          expect(
            weekend.r - weekend.g,
            greaterThan(0.1),
            reason: 'it is still red',
          );
        });
      }

      testWidgets("at ${size.width} today and the picked day keep their marks "
          "in a neighbour's cell", (tester) async {
        final today = DateTime.utc(2025, 5, 31);
        await pump(tester, size: size, today: day(10));
        final own = find.descendant(
          of: byDay(day(10)),
          matching: find.text('10'),
        );
        final mark = marksRound(tester, own).toList();
        final ink = inkOf(tester, own);
        expect(mark, hasLength(1));

        await pump(tester, size: size, today: today);
        final number = find.text('31');
        expect(marksRound(tester, number), mark);
        expect(inkOf(tester, number), ink);
        expect(
          find.ancestor(of: number, matching: find.byType(Opacity)),
          findsNothing,
        );

        await pump(tester, size: size);
        await turnTo(tester, june, picks: today);
        expect(
          find.ancestor(of: number, matching: find.byType(Opacity)),
          findsNothing,
        );
        if (size == wide) {
          expect(cellOf(tester, today).isSelected, isTrue);
        } else {
          expect(marksRound(tester, number), hasLength(1));
          expect(inkOf(tester, number).a, 1);
        }
      });

      testWidgets('at ${size.width} a fast writes the number in its colour', (
        tester,
      ) async {
        const violet = Color(0xFF6A1B9A);
        await pump(
          tester,
          size: size,
          fastingNumbers: {day(11): violet, DateTime.utc(2025, 5, 31): violet},
        );
        Finder numberOf(int of) =>
            find.descendant(of: byDay(day(of)), matching: find.text('$of'));
        expect(inkOf(tester, numberOf(11)), violet);
        expect(inkOf(tester, numberOf(12)), isNot(violet));
        expect(inkOf(tester, find.text('31')), isNot(violet));
      });

      testWidgets('at ${size.width} may have four weeks, or begin on a '
          'Saturday', (tester) async {
        await pump(tester, size: size, from: DateTime.utc(2027, 2));
        final first = find.bySemanticsIdentifier('overview-day-2027-02-01');
        final last = find.bySemanticsIdentifier('overview-day-2027-02-28');
        final at = tester.getRect(grid);
        expect(tester.getTopLeft(first), at.topLeft + const Offset(0, 24));
        expect(
          tester.getRect(last).bottomRight,
          offsetMoreOrLessEquals(at.bottomRight, epsilon: 0.01),
        );
        expect(
          tester.getSize(first).height,
          closeTo((size.height - 24) / 4, 0.01),
        );
        expect(
          find.byType(CalendarTitleCell),
          size == wide ? findsNWidgets(28) : findsNothing,
        );

        await pump(
          tester,
          size: size,
          appearance: const CalendarAppearance(
            weekStart: CalendarWeekStart.saturday,
          ),
        );
        expect(find.text('31'), findsOneWidget);
        expect(
          tester.getTopLeft(byDay(june)),
          offsetMoreOrLessEquals(
            at.topLeft + Offset(size.width / 7, 24),
            epsilon: 0.01,
          ),
        );
        expect(
          tester.getSize(byDay(june)).height,
          closeTo((size.height - 24) / 5, 0.01),
        );
      });

      testWidgets('at ${size.width} its text grows no further than its rows '
          'bear', (tester) async {
        double scaleAt(double zoom) {
          final cell = find.descendant(
            of: byDay(day(20)),
            matching: find.text('20'),
          );
          return MediaQuery.textScalerOf(tester.element(cell)).scale(10);
        }

        for (final (zoom, scaled) in [(1.3, 13.0), (2.0, 13.4)]) {
          await pump(tester, size: size, zoom: zoom);
          expect(tester.takeException(), isNull, reason: '$zoom');
          expect(scaleAt(zoom), closeTo(scaled, 0.001));
        }
      });
    }

    testWidgets('has the numbers of its weeks over bars too', (tester) async {
      await pump(
        tester,
        size: narrow,
        appearance: const CalendarAppearance(showWeekNumbers: true),
      );
      expect(find.byType(CalendarTitleCell), findsNothing);
      expect(tester.getTopLeft(byDay(day(2))).dx, 28);
      for (var number = 22; number <= 27; number++) {
        // The day of that number stands in a column of its own.
        final inColumn = find
            .text('$number')
            .evaluate()
            .where(
              (text) => tester.getCenter(find.byWidget(text.widget)).dx < 28,
            );
        expect(inColumn, hasLength(1), reason: '$number');
      }
    });

    testWidgets('has as many bars or dots as the appearance says and a row '
        'holds', (tester) async {
      CalendarDayBars busiest() => tester
          .widgetList<CalendarDayBars>(find.byType(CalendarDayBars))
          .firstWhere((strip) => strip.bars.length == 9);
      for (final (style, most, drawn) in [
        (CalendarMarkerStyle.bars, 1, 1),
        (CalendarMarkerStyle.bars, 2, 2),
        (CalendarMarkerStyle.dots, 2, 2),
        (CalendarMarkerStyle.dots, 5, 5),
      ]) {
        final reason = '$style, $most';
        await pump(
          tester,
          size: narrow,
          appearance: CalendarAppearance(markerStyle: style, maxDayBars: most),
        );
        expect(tester.takeException(), isNull, reason: reason);
        expect(busiest().style, style, reason: reason);
        expect(busiest().maxBars, drawn, reason: reason);
        final strip = tester.getRect(find.byWidget(busiest()));
        final row = tester.getRect(byDay(day(20)));
        expect(strip.top, greaterThanOrEqualTo(row.top + 38), reason: reason);
        expect(strip.bottom, lessThanOrEqualTo(row.bottom), reason: reason);
      }
    });

    testWidgets('marks today and the picked day', (tester) async {
      await pump(tester, today: day(18));
      await click(tester, day(10));
      for (var of = 1; of <= 30; of++) {
        final cell = cellOf(tester, day(of));
        expect(cell.isToday, of == 18);
        expect(cell.isSelected, of == 10);
      }
    });
  });

  group('the pointer', () {
    for (final size in [wide, narrow]) {
      testWidgets('at ${size.width} picks a day, and on the picked one brings '
          'the month back', (tester) async {
        await pump(tester, size: size);
        await click(tester, day(10));
        await click(tester, day(18));
        await click(tester, day(18));
        await click(tester, day(18));
        expect(told, ['pick 06-10', 'pick 06-18', 'whole month', 'pick 06-18']);
      });

      testWidgets('at ${size.width} does nothing on a day with no entry', (
        tester,
      ) async {
        await pump(tester, size: size);
        await click(tester, day(11));
        expect(told, isEmpty);
      });

      testWidgets('at ${size.width} lets the picked day go that has been '
          'emptied since, and then has nothing to pick', (tester) async {
        await pump(tester, size: size);
        await click(tester, day(10));
        change(() => emptied.add(day(10)));
        await tester.pump();
        final data = spoken(tester, day(10));
        expect(data.flagsCollection.isSelected, Tristate.isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        await click(tester, day(10));
        await click(tester, day(10));
        expect(told, ['pick 06-10', 'whole month']);
      });

      testWidgets('at ${size.width} lights up what it can pick and nothing '
          'else', (tester) async {
        await pump(tester, size: size);
        final scheme = Theme.of(tester.element(grid)).colorScheme;
        final lit = find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).color ==
                  scheme.onSurface.withValues(alpha: 0.04),
        );
        final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
        await mouse.addPointer(location: Offset.zero);
        await mouse.moveTo(tester.getCenter(byDay(day(18))));
        await tester.pump();
        expect(lit, findsOneWidget);
        expect(
          find.descendant(of: byDay(day(18)), matching: lit),
          findsOneWidget,
        );
        for (final at in [
          tester.getCenter(byDay(day(11))),
          tester.getCenter(find.text('31')),
        ]) {
          await mouse.moveTo(at);
          await tester.pump();
          expect(lit, findsNothing);
        }
      });

      testWidgets('at ${size.width} a right click is for the day, where the '
          'host has a menu for it', (tester) async {
        await pump(tester, size: size);
        await click(tester, day(10), buttons: kSecondaryButton);
        expect(told, isEmpty);
        await pump(tester, size: size, hasDayMenu: true);
        await click(tester, day(10), buttons: kSecondaryButton);
        await click(tester, day(11), buttons: kSecondaryButton);
        expect(told, ['menu of 06-10', 'menu of 06-11']);
      });
    }

    testWidgets('opens an event by its name, and the menu of it alone', (
      tester,
    ) async {
      await pump(tester, hasDayMenu: true);
      await tester.tap(find.text('Swim'), kind: PointerDeviceKind.mouse);
      await tester.tap(
        find.text('Swim'),
        kind: PointerDeviceKind.mouse,
        buttons: kSecondaryButton,
      );
      await tester.pump();
      expect(told, ['open Swim 06-10', 'menu of Swim 06-10']);
    });

    testWidgets('on "+N more" says so, of the picked day too', (tester) async {
      await pump(tester);
      final more = find.textContaining('more');
      expect(more, findsOneWidget);
      await tester.tap(more);
      await tester.pump();
      await tester.tap(more);
      expect(told, ['more 06-20', 'more 06-20']);
    });

    testWidgets('lights up a day that can be picked, and no other', (
      tester,
    ) async {
      await pump(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: Offset.zero);
      int boxes(DateTime day) => find
          .descendant(of: byDay(day), matching: find.byType(DecoratedBox))
          .evaluate()
          .length;
      for (final (day, lights) in [(day(10), true), (day(11), false)]) {
        final before = boxes(day);
        await mouse.moveTo(
          tester.getRect(byDay(day)).bottomCenter - const Offset(0, 6),
        );
        await tester.pump();
        expect(boxes(day) > before, lights, reason: '$day');
      }
    });
  });

  /// From the field over the grid.
  Future<void> tabIn(WidgetTester tester) async {
    await tester.showKeyboard(find.byType(TextField));
    await press(tester, LogicalKeyboardKey.tab);
  }

  group('a swipe', () {
    /// Two fingers on the trackpad that go [by], and before it [first].
    Future<void> swipe(
      WidgetTester tester,
      Offset by, {
      Offset first = Offset.zero,
    }) async {
      final fingers = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      final at = tester.getCenter(grid);
      await fingers.panZoomStart(at);
      await fingers.panZoomUpdate(at, pan: first);
      for (var step = 1; step <= 4; step++) {
        await fingers.panZoomUpdate(at, pan: first + by * (step / 4));
      }
      await fingers.panZoomEnd();
      await tester.pump();
    }

    for (final size in [wide, narrow]) {
      testWidgets('at ${size.width} to the left brings the next month, to the '
          'right the one before, once and without a slide', (tester) async {
        await pump(tester, size: size);
        await swipe(tester, const Offset(-300, 20));
        expect(told, ['swipe to 2025-07-01']);
        expect(find.bySemanticsLabel('July 2025'), findsOneWidget);
        expect(tester.hasRunningAnimations, isFalse);
        await swipe(tester, const Offset(300, 20));
        await swipe(tester, const Offset(60, 0));
        expect(told.skip(1), ['swipe to 2025-06-01', 'swipe to 2025-05-01']);

        told.clear();
        await pump(tester, size: size);
        for (final by in [-100.0, 100.0]) {
          await tester.dragFrom(
            tester.getCenter(grid),
            Offset(by, 0),
            kind: PointerDeviceKind.mouse,
          );
          await tester.pump();
        }
        expect(told, ['swipe to 2025-07-01', 'swipe to 2025-06-01']);
      });
    }

    testWidgets('that goes no further than 50, or more up or down than '
        'sideways, is none', (tester) async {
      await pump(tester);
      await swipe(tester, const Offset(-50, 0));
      await swipe(tester, const Offset(-60, 61));
      await swipe(tester, const Offset(60, -300));
      await swipe(tester, const Offset(-400, 0), first: const Offset(0, 60));
      expect(told, isEmpty);
      await swipe(tester, const Offset(-51, 50));
      expect(told, ['swipe to 2025-07-01']);
    });

    testWidgets('stays in the years the calendar has', (tester) async {
      await pump(tester, from: CalendarBounds.earliest);
      await swipe(tester, const Offset(100, 0));
      expect(told, isEmpty);
      await swipe(tester, const Offset(-100, 0));
      expect(told, ['swipe to 1900-02-01']);

      told.clear();
      await pump(tester, from: DateTime.utc(2100, 12));
      await swipe(tester, const Offset(-100, 0));
      expect(told, isEmpty);
      await swipe(tester, const Offset(100, 0));
      expect(told, ['swipe to 2100-11-01']);
    });

    testWidgets('that begins on a name opens nothing, and a click that shakes '
        'is a click', (tester) async {
      await pump(tester);
      await tester.drag(
        find.text('Swim'),
        const Offset(-80, 0),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      expect(told, ['swipe to 2025-07-01']);

      told.clear();
      await pump(tester);
      final mouse = await tester.startGesture(
        tester.getRect(byDay(day(10))).bottomCenter - const Offset(0, 6),
        kind: PointerDeviceKind.mouse,
      );
      await mouse.moveBy(const Offset(12, 0));
      await mouse.up();
      expect(told, ['pick 06-10']);
    });

    testWidgets('leaves the keys where a month the host turned has them', (
      tester,
    ) async {
      await pump(tester, today: DateTime.utc(2025, 7, 9));
      await tabIn(tester);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(lines(tester), [day(8)]);
      await swipe(tester, const Offset(-100, 0));
      expect(lines(tester), [DateTime.utc(2025, 7, 9)]);
      await swipe(tester, const Offset(-100, 0));
      expect(lines(tester), [DateTime.utc(2025, 8)]);
    });
  });

  group('the keys', () {
    testWidgets('stop once, on today, else on the first of the month', (
      tester,
    ) async {
      await pump(tester, today: day(18));
      await tabIn(tester);
      expect(lines(tester), [day(18)]);
      await press(tester, LogicalKeyboardKey.tab);
      expect(lines(tester), isEmpty);

      await pump(tester, today: july);
      await tabIn(tester);
      expect(lines(tester), [june]);
    });

    testWidgets('walk every day by the arrows and pick none, Return does what '
        'a click does, and Esc brings the month back', (tester) async {
      await pump(tester, today: day(18));
      await tabIn(tester);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(lines(tester), [day(19)]);
      await press(tester, LogicalKeyboardKey.enter);
      expect(told, isEmpty, reason: 'nothing is on the 19th');
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(lines(tester), [day(11)]);
      await press(tester, LogicalKeyboardKey.arrowDown);
      expect(told, isEmpty);

      await press(tester, LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.arrowUp);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.numpadEnter);
      await press(tester, LogicalKeyboardKey.escape);
      expect(told, ['pick 06-18', 'whole month', 'pick 06-10', 'whole month']);
      expect(lines(tester), [day(10)], reason: 'the keys stay where they were');
    });

    testWidgets('leave Esc to the page where no day is picked, and what has a '
        'modifier', (tester) async {
      await pump(tester, today: day(18));
      await tabIn(tester);
      expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isFalse);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
      await tester.pump();
      expect(lines(tester), [day(18)]);
      expect(told, isEmpty);
    });

    testWidgets('go over into the next month and the one before, where the '
        'day then has them', (tester) async {
      await pump(tester, today: day(30));
      await tabIn(tester);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(told, ['leave for 07-01']);
      expect(month, july);
      expect(lines(tester), [july]);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(told.last, 'leave for 06-24');
      expect(lines(tester), [day(24)]);
    });

    testWidgets('held down go on from where they are, before the month has '
        'turned', (tester) async {
      await pump(tester, today: day(30));
      await tabIn(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();
      expect(lines(tester), [DateTime.utc(2025, 7, 2)]);
    });

    testWidgets('come back to the day they left, whether the host turns at '
        'once or a frame later each time', (tester) async {
      await pump(tester, today: day(18));
      await turnTo(tester, june, picks: day(30));
      await turnTo(tester, june);
      await tabIn(tester);
      expect(lines(tester), [day(30)]);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
      await tester.pump();
      expect(month, june);
      expect(lines(tester), [day(30)]);

      told.clear();
      await pump(tester, today: day(18), isSlow: true);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(lines(tester), isEmpty, reason: 'the day is not there yet');
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(told, ['leave for 07-01', 'leave for 06-30']);
      expect(waiting, [july, june]);
      for (final to in waiting) {
        await turnTo(tester, to);
      }
      expect(lines(tester), [day(30)]);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      expect(lines(tester), [day(29)]);
    });

    testWidgets('pick nothing while the month is still to turn', (
      tester,
    ) async {
      await pump(tester, today: day(18), isSlow: true);
      await tabIn(tester);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.arrowDown);
      await press(tester, LogicalKeyboardKey.enter);
      expect(told, ['leave for 07-01']);
      await turnTo(tester, july);
      await press(tester, LogicalKeyboardKey.enter);
      expect(told, ['leave for 07-01', 'pick 07-01']);
    });

    testWidgets('follow a month the host turns and a day it picks', (
      tester,
    ) async {
      await pump(tester, today: day(18));
      await tabIn(tester);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await turnTo(tester, july);
      expect(lines(tester), [july]);
      await turnTo(tester, june);
      expect(lines(tester), [day(18)], reason: 'the 19th is forgotten');

      await turnTo(tester, june, picks: day(10));
      expect(lines(tester), [day(10)]);
      await turnTo(tester, june);
      expect(lines(tester), [day(10)]);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(lines(tester), [day(11)]);
      expect(told, isEmpty);
    });

    testWidgets('come back as they were from a menu or a panel', (
      tester,
    ) async {
      await pump(tester, today: day(18));
      Future<void> openAndClose() async {
        final page = tester.element(grid);
        showDialog<void>(
          context: page,
          builder: (_) => const Dialog(child: TextField(autofocus: true)),
        );
        await tester.pumpAndSettle();
        expect(lines(tester), isEmpty);
        Navigator.of(page).pop();
        await tester.pumpAndSettle();
      }

      await tabIn(tester);
      await openAndClose();
      expect(lines(tester), [day(18)]);

      await click(tester, day(10));
      await openAndClose();
      expect(lines(tester), isEmpty, reason: 'they came by a click');
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(lines(tester), [day(11)]);
    });

    testWidgets('let the picked day go by Return that has been emptied since', (
      tester,
    ) async {
      await pump(tester, today: day(18));
      await tabIn(tester);
      await press(tester, LogicalKeyboardKey.enter);
      change(() => emptied.add(day(18)));
      await tester.pump();
      await press(tester, LogicalKeyboardKey.enter);
      await press(tester, LogicalKeyboardKey.enter);
      expect(told, ['pick 06-18', 'whole month']);
    });

    testWidgets('held down pick once, and let go once', (tester) async {
      await pump(tester, today: day(18));
      await tabIn(tester);
      for (final (key, tells) in [
        (LogicalKeyboardKey.enter, 'pick 06-18'),
        (LogicalKeyboardKey.escape, 'whole month'),
      ]) {
        told.clear();
        expect(await tester.sendKeyDownEvent(key), isTrue);
        await tester.pump();
        expect(await tester.sendKeyRepeatEvent(key), isTrue);
        expect(await tester.sendKeyRepeatEvent(key), isTrue);
        await tester.sendKeyUpEvent(key);
        expect(told, [tells]);
      }
      // The next one is the page's again, and its repeats.
      const escape = LogicalKeyboardKey.escape;
      expect(await tester.sendKeyDownEvent(escape), isFalse);
      expect(await tester.sendKeyRepeatEvent(escape), isFalse);
      await tester.sendKeyUpEvent(escape);
    });

    testWidgets('go back out by Shift and Tab', (tester) async {
      await pump(tester, today: day(18));
      await tabIn(tester);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await tester.pump();
      expect(lines(tester), isEmpty);
      expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasPrimaryFocus,
        isTrue,
      );
    });

    testWidgets('with Shift, Control or Alt are not the grid\'s', (
      tester,
    ) async {
      await pump(tester, today: day(18));
      await tabIn(tester);
      for (final modifier in [
        LogicalKeyboardKey.shiftLeft,
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.altLeft,
      ]) {
        await tester.sendKeyDownEvent(modifier);
        for (final key in [
          LogicalKeyboardKey.arrowRight,
          LogicalKeyboardKey.enter,
        ]) {
          expect(
            await tester.sendKeyEvent(key),
            isFalse,
            reason: '${modifier.keyLabel} ${key.keyLabel}',
          );
        }
        await tester.sendKeyUpEvent(modifier);
        await tester.pump();
        expect(lines(tester), [day(18)], reason: modifier.keyLabel);
      }
      expect(told, isEmpty);
    });

    for (final size in [wide, narrow]) {
      testWidgets('at ${size.width} a step builds the two days it is between '
          'and nothing else', (tester) async {
        await pump(tester, size: size, today: day(18));
        await tabIn(tester);
        final look = size == wide ? cellOf(tester, day(18)).look : null;
        asked.clear();
        await press(tester, LogicalKeyboardKey.arrowRight);
        expect(
          asked,
          unorderedEquals([
            for (final day in ['06-18', '06-19']) ...[
              if (size == wide) 'titles $day',
              'tint $day',
            ],
          ]),
        );
        if (size == wide) {
          expect(lines(tester), [day(19)]);
          expect(cellOf(tester, day(19)).look, same(look));
        }
      });
    }

    testWidgets('stay in the years the calendar has', (tester) async {
      final last = CalendarBounds.latest;
      await pump(
        tester,
        from: DateTime.utc(last.year, last.month),
        today: last,
      );
      await tabIn(tester);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(told, isEmpty);
      expect(lines(tester), [last]);

      final first = CalendarBounds.earliest;
      await pump(tester, from: first, today: first);
      await tabIn(tester);
      await press(tester, LogicalKeyboardKey.arrowLeft);
      await press(tester, LogicalKeyboardKey.arrowUp);
      expect(told, isEmpty);
      expect(lines(tester), [first]);
    });

    testWidgets('are the grid\'s after a click, from that day on and without '
        'a line until an arrow', (tester) async {
      await pump(tester, today: day(18));
      await tester.showKeyboard(find.byType(TextField));
      await click(tester, day(10));
      expect(lines(tester), isEmpty);
      expect(
        spoken(tester, day(10)).flagsCollection.isFocused,
        Tristate.isTrue,
      );
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(lines(tester), [day(11)]);

      await tester.tap(find.text('Run'), kind: PointerDeviceKind.mouse);
      await tester.pump();
      expect(lines(tester), isEmpty);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(lines(tester), [day(19)]);
    });

    testWidgets('have their line round a cell with bars', (tester) async {
      await pump(tester, size: narrow, today: day(18));
      final scheme = Theme.of(tester.element(grid)).colorScheme;
      final line = find.descendant(
        of: byDay(day(18)),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is DecoratedBox &&
              widget.decoration is BoxDecoration &&
              (widget.decoration as BoxDecoration).border ==
                  Border.all(color: scheme.primary, width: 2),
        ),
      );
      expect(line, findsNothing);
      await tabIn(tester);
      expect(line, findsOneWidget);
      await press(tester, LogicalKeyboardKey.arrowRight);
      expect(line, findsNothing);
    });
  });

  group('what is spoken', () {
    for (final (locale, name, label) in [
      ('en', 'June 2025', 'Tuesday, June 10, 2025'),
      ('de', 'Juni 2025', 'Dienstag, 10. Juni 2025'),
      ('ro', 'iunie 2025', 'marți, 10 iunie 2025'),
    ]) {
      testWidgets('in $locale the month, and each day by its date, as no '
          'button, to be tapped where it can be picked', (tester) async {
        for (final size in [wide, narrow]) {
          await pump(tester, size: size, locale: Locale(locale));
          expect(find.bySemanticsLabel(name), findsOneWidget);
          final data = spoken(tester, day(10));
          expect(data.label, label);
          expect(data.hasAction(SemanticsAction.tap), isTrue);
          final empty = spoken(tester, day(11));
          expect(empty.hasAction(SemanticsAction.tap), isFalse);
          expect(empty.flagsCollection.isSelected, Tristate.none);
          for (final day in [data, empty]) {
            expect(day.flagsCollection.isButton, isFalse);
            // Neither on nor off, which a reader would say.
            expect(day.flagsCollection.isEnabled, Tristate.none);
          }
        }
      });
    }

    testWidgets('the names and the count of a day, as buttons of their own', (
      tester,
    ) async {
      await pump(tester);
      for (final (name, tells) in [
        (RegExp('^Swim'), 'open Swim 06-10'),
        (RegExp('more'), 'more 06-20'),
      ]) {
        final node = find.semantics.byLabel(name);
        expect(
          node.evaluate().single.getSemanticsData().flagsCollection.isButton,
          isTrue,
        );
        tester.semantics.tap(node);
        expect(told.last, tells);
      }
    });

    testWidgets('the picked day is selected, and the one with the keys has '
        'the focus', (tester) async {
      await pump(tester, size: narrow, today: day(18));
      await tabIn(tester);
      for (final (at, before) in [(18, 17), (19, 18)]) {
        final data = spoken(tester, day(at)).flagsCollection;
        expect(data.isFocused, Tristate.isTrue);
        final other = spoken(tester, day(before)).flagsCollection;
        expect(other.isFocused, Tristate.none);
        await press(tester, LogicalKeyboardKey.arrowRight);
      }
      tester.semantics.tap(find.semantics.byLabel('Tuesday, June 10, 2025'));
      await tester.pump();
      expect(told, ['pick 06-10']);
      expect(
        spoken(tester, day(10)).flagsCollection.isSelected,
        Tristate.isTrue,
      );
      expect(
        spoken(tester, day(18)).flagsCollection.isSelected,
        isNot(Tristate.isTrue),
      );
    });

    testWidgets('the bars of a day, beside it', (tester) async {
      await pump(tester, size: narrow);
      expect(find.bySemanticsLabel('Swim'), findsOneWidget);
      expect(find.bySemanticsLabel('Away'), findsNothing);
    });
  });
}
