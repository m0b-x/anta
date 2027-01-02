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

  String iso(DateTime day) => day.toIso8601String().substring(5, 10);

  Future<void> pump(
    WidgetTester tester, {
    Size size = wide,
    DateTime? from,
    DateTime? today,
    CalendarAppearance appearance = const CalendarAppearance(),
    Map<DateTime, DayCellTint> tints = const {},
    bool hasDayMenu = false,
    double zoom = 1,
    Locale locale = const Locale('en'),
  }) async {
    useMacLayout(tester);
    month = from ?? june;
    picked = null;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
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
                    builder: (context, setState) => OverviewMonthGrid(
                      month: month,
                      today: today ?? DateTime.utc(2030),
                      pickedDay: picked,
                      appearance: appearance,
                      ground: Theme.of(context).colorScheme.pageGround,
                      canPick: names.containsKey,
                      titlesFor: (day) =>
                          DayTitles(titles: [...?names[day]?.map(title)]),
                      barsFor: (day) => [...?names[day]?.map(bar)],
                      tintFor: (day) => tints[day] ?? DayCellTint.empty,
                      fastingNumberColorFor: (_) => null,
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
                        setState(() {
                          month = DateTime.utc(day.year, day.month);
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
                    ),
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
          CalendarDayCell drawn(DateTime day) => tester
              .widgetList<CalendarDayCell>(find.byType(CalendarDayCell))
              .firstWhere((cell) => cell.day == day);
          expect(drawn(DateTime.utc(2025, 5, 31)).tint, DayCellTint.empty);
          expect(drawn(day(10)).tint, tint);
          // The days of June that hold something.
          expect(find.byType(CalendarDayBars), findsNWidgets(3));
          expect(
            tester
                .widget<Opacity>(
                  find.ancestor(of: number, matching: find.byType(Opacity)),
                )
                .opacity,
            0.65,
          );
        }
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

  group('the keys', () {
    /// From the field over the grid.
    Future<void> tabIn(WidgetTester tester) async {
      await tester.showKeyboard(find.byType(TextField));
      await press(tester, LogicalKeyboardKey.tab);
    }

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
      testWidgets('in $locale the month, and each day as a button with its '
          'date', (tester) async {
        for (final size in [wide, narrow]) {
          await pump(tester, size: size, locale: Locale(locale));
          expect(find.bySemanticsLabel(name), findsOneWidget);
          final data = spoken(tester, day(10));
          expect(data.label, label);
          expect(data.flagsCollection.isButton, isTrue);
          expect(data.flagsCollection.isEnabled, Tristate.isTrue);
          expect(data.hasAction(SemanticsAction.tap), isTrue);
          final empty = spoken(tester, day(11));
          expect(empty.flagsCollection.isEnabled, Tristate.isFalse);
          expect(empty.hasAction(SemanticsAction.tap), isFalse);
        }
      });
    }

    testWidgets('the picked day is selected, and the one with the keys has '
        'the focus', (tester) async {
      await pump(tester, size: narrow);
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
