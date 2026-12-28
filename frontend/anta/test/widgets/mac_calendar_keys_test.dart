import 'dart:async';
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
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/models/calendar_panel_mode.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/sidebar_hidden.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/calendar_day_column.dart';
import 'package:anta/widgets/calendar_title_cell.dart';
import 'package:anta/widgets/event_editor_sheet.dart';

import 'support/seated_calendar_harness.dart';

/// What the keys do in the Mac's Calendar (`docs/macos-calendar.md`, C10, C11,
/// C22, C23, C29 and C30).
void main() {
  final calendar = SeatedCalendar.register();

  const wide = SeatedCalendar.wide;
  const small = SeatedCalendar.small;
  const left = LogicalKeyboardKey.arrowLeft;
  const right = LogicalKeyboardKey.arrowRight;
  const up = LogicalKeyboardKey.arrowUp;
  const down = LogicalKeyboardKey.arrowDown;

  final editor = find.byType(EventEditorSheet);

  DateTime june(int day) => DateTime.utc(2025, 6, day);

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await calendar.settle(tester);
  }

  /// Holds [key] down for as long as it takes to repeat [times] times, 30 a
  /// second.
  Future<void> hold(
    WidgetTester tester,
    LogicalKeyboardKey key,
    int times,
  ) async {
    await tester.sendKeyDownEvent(key);
    for (var i = 0; i < times; i++) {
      // In the app the bloc has heard of a month before the frame that passed
      // it is built. Here it answers on real time, so the day is drawn before
      // the grid moves on and the month is told before the next key.
      await calendar.answer(tester);
      await calendar.frame(tester, const Duration(microseconds: 1));
      await calendar.frame(tester, const Duration(milliseconds: 33));
      await calendar.answer(tester);
      await tester.sendKeyRepeatEvent(key);
    }
    await tester.sendKeyUpEvent(key);
    await calendar.settle(tester);
  }

  /// The day whose cell shows the line, in a grid with titles or with bars;
  /// null where none does.
  DateTime? lineDay(WidgetTester tester) {
    final titled = find.byWidgetPredicate(
      (widget) => widget is CalendarTitleCell && widget.hasLine,
    );
    if (titled.evaluate().isNotEmpty) {
      return tester.widget<CalendarTitleCell>(titled).day;
    }
    final line = find.byWidgetPredicate(
      (widget) =>
          widget is DecoratedBox &&
          widget.decoration ==
              BoxDecoration(
                borderRadius: BorderRadius.circular(8),
                border: Border.all(
                  color: AppTheme.light().colorScheme.primary,
                  width: ShellMetrics.focusRingWidth,
                ),
              ),
    );
    final cells = find.descendant(of: calendar.table, matching: line);
    if (cells.evaluate().isEmpty) return null;
    // Beside the day in the package's stack, and round the drawn cell. While a
    // page turns a day can have two.
    final at = tester.getRect(cells);
    Iterable<Rect> rectsOf(Finder places) => [
      for (var i = 0; i < places.evaluate().length; i++)
        tester.getRect(places.at(i)),
    ];
    final slots = find.byWidgetPredicate(
      (widget) => switch (widget.key) {
        ValueKey<String>(:final value) => value.startsWith('CellContent'),
        _ => false,
      },
    );
    for (final slot in slots.evaluate()) {
      final key = slot.widget.key! as ValueKey<String>;
      final places = rectsOf(find.byKey(key));
      if (places.every((place) => place.topLeft != at.topLeft)) continue;
      final [_, year, month, date] = key.value.split('-');
      final day = DateTime.utc(
        int.parse(year),
        int.parse(month),
        int.parse(date),
      );
      expect(rectsOf(calendar.cell(day)), contains(at));
      return day;
    }
    fail('the line is round no day');
  }

  /// Of the places [day] has in the grid, one a page that is shown, those that
  /// say it has the keys.
  int spokenTimes(WidgetTester tester, DateTime day) {
    final places = calendar.slot(day);
    return [
      for (var i = 0; i < places.evaluate().length; i++)
        if (tester
                .getSemantics(places.at(i))
                .getSemanticsData()
                .flagsCollection
                .isFocused ==
            Tristate.isTrue)
          i,
    ].length;
  }

  /// Whether the node of [day] says that it has the keys.
  bool isSpoken(WidgetTester tester, DateTime day) {
    expect(calendar.slot(day), findsOneWidget);
    return spokenTimes(tester, day) == 1;
  }

  /// Presses [key] and lets the turn of the page it starts run for 40 ms, short
  /// of the half-way at which the bloc hears of the next one.
  Future<void> pressInATurn(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await calendar.answer(tester);
    await calendar.frame(tester);
    await calendar.frame(tester, const Duration(milliseconds: 40));
    await calendar.answer(tester);
  }

  /// The selected day, its page and the line agree at rest.
  void expectStandsOn(WidgetTester tester, DateTime day) {
    expect(calendar.selected, day);
    expect(calendar.state.focusedDay, day);
    expect(calendar.slot(day), findsOneWidget);
    expect(lineDay(tester), day);
    expect(isSpoken(tester, day), isTrue);
  }

  for (final size in [wide, small]) {
    group('at ${size.width.toInt()} x ${size.height.toInt()}', () {
      for (final format in CalendarFormat.values) {
        testWidgets('the arrows walk the days of ${format.name}, and turn its '
            'pages', (tester) async {
          await calendar.pump(tester, surface: size, format: format);
          await calendar.tabToGrid(tester);
          expect(lineDay(tester), june(18));
          for (final (key, day) in [
            (right, june(19)),
            (down, june(26)),
            (left, june(25)),
            (up, june(18)),
            (up, june(11)),
            (up, june(4)),
            (up, DateTime.utc(2025, 5, 28)),
            (down, june(4)),
          ]) {
            await press(tester, key);
            expectStandsOn(tester, day);
          }
          expect(calendar.state.format, format);
          expect(calendar.panel, findsNothing);
        });
      }

      testWidgets('a held arrow loses no step over the end of a year, and '
          'comes back', (tester) async {
        final start = DateTime.utc(2025, 12, 2);
        await calendar.pump(tester, surface: size, day: start);
        await calendar.tabToGrid(tester);
        await hold(tester, down, 20);
        expectStandsOn(tester, start.add(const Duration(days: 21 * 7)));
        await hold(tester, up, 20);
        expectStandsOn(tester, start);
        await hold(tester, right, 60);
        expectStandsOn(tester, start.add(const Duration(days: 61)));
      });

      for (final isHidden in [false, true]) {
        testWidgets('Tab hands the grid the keys and takes them on, both ways, '
            'the day column ${isHidden ? 'hidden' : 'shown'}', (tester) async {
          DayColumnHidden.instance.value = isHidden;
          await calendar.pump(tester, surface: size);
          await calendar.tabToGrid(tester);
          await press(tester, LogicalKeyboardKey.tab);
          expect(calendar.gridHasKeys, isFalse);
          expect(lineDay(tester), isNull);
          expect(isSpoken(tester, june(18)), isFalse);
          expect(
            FocusManager.instance.primaryFocus?.context
                ?.findAncestorWidgetOfExactType<CalendarDayColumn>(),
            isHidden ? isNull : isNotNull,
          );
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await press(tester, LogicalKeyboardKey.tab);
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          expect(calendar.gridHasKeys, isTrue);
          expect(lineDay(tester), june(18));
          expect(calendar.selected, june(18));
        });
      }

      testWidgets('one page alone has the keys while they turn it', (
        tester,
      ) async {
        await calendar.pump(tester, surface: size, day: june(30));
        await calendar.tabToGrid(tester);
        // Each stands on both pages, faded on one.
        for (final (key, day) in [
          (right, DateTime.utc(2025, 7)),
          (left, june(30)),
        ]) {
          await pressInATurn(tester, key);
          expect(calendar.slot(day), findsNWidgets(2));
          expect(spokenTimes(tester, day), 1);
          expect(lineDay(tester), day);
          await calendar.settle(tester);
          expectStandsOn(tester, day);
        }
      });

      for (final key in [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
      ]) {
        testWidgets('${key.keyLabel} adds an event on the selected day, once '
            'however long it is held', (tester) async {
          await calendar.pump(tester, surface: size, day: june(11));
          await calendar.tabToGrid(tester);
          await tester.sendKeyDownEvent(key);
          await tester.sendKeyRepeatEvent(key);
          await calendar.frame(tester);
          await calendar.settle(tester);
          await tester.sendKeyUpEvent(key);
          expect(tester.widget<EventEditorSheet>(editor).defaultDate, june(11));
          // Under a panel the grid has no line, and no key.
          expect(lineDay(tester), isNull);
          expect(isSpoken(tester, june(11)), isFalse);
          await press(tester, LogicalKeyboardKey.escape);
          expect(editor, findsNothing);
          expect(calendar.gridHasKeys, isTrue);
          expect(lineDay(tester), june(11));
        });
      }
    });
  }

  group('the arrows', () {
    testWidgets('turn the page to a faded day', (tester) async {
      await calendar.pump(tester, day: june(30));
      await calendar.tabToGrid(tester);
      expect(calendar.cell(DateTime.utc(2025, 7, 1)), findsOneWidget);
      await press(tester, right);
      expectStandsOn(tester, DateTime.utc(2025, 7, 1));
      expect(calendar.cell(DateTime.utc(2025, 7, 20)), findsOneWidget);
      expect(calendar.cell(june(18)), findsNothing);
      await press(tester, left);
      expectStandsOn(tester, june(30));
      expect(calendar.cell(june(18)), findsOneWidget);
    });

    testWidgets('begin on the page where the header has left the selected day '
        'behind', (tester) async {
      await calendar.pump(tester);
      await calendar.click(tester, calendar.next);
      await calendar.click(tester, calendar.next);
      final first = DateTime.utc(2025, 8);
      await calendar.tabToGrid(tester);
      expect(calendar.selected, june(18));
      expect(lineDay(tester), first);
      expect(isSpoken(tester, first), isTrue);
      // Return acts where the line is.
      await press(tester, LogicalKeyboardKey.enter);
      expect(tester.widget<EventEditorSheet>(editor).defaultDate, first);
      await press(tester, LogicalKeyboardKey.escape);
      expect(calendar.selected, june(18));
      await press(tester, down);
      expectStandsOn(tester, first);
      await press(tester, down);
      expectStandsOn(tester, DateTime.utc(2025, 8, 8));
    });

    testWidgets("begin on the page the header's arrow is turning to", (
      tester,
    ) async {
      await calendar.pump(tester);
      await calendar.tabToGrid(tester);
      await tester.tap(calendar.next);
      await calendar.frame(tester);
      await calendar.frame(tester, const Duration(milliseconds: 50));
      await press(tester, right);
      expect(calendar.selected, DateTime.utc(2025, 7));
      expect(calendar.cell(DateTime.utc(2025, 7, 20)), findsOneWidget);
    });

    testWidgets('stop at both ends of the calendar', (tester) async {
      await calendar.pump(tester, day: CalendarBounds.latest);
      await calendar.tabToGrid(tester);
      for (final key in [right, down]) {
        await press(tester, key);
        expectStandsOn(tester, CalendarBounds.latest);
      }
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(CalendarBounds.earliest),
      );
      for (final key in [left, up]) {
        await press(tester, key);
        expectStandsOn(tester, CalendarBounds.earliest);
      }
      await press(tester, right);
      expectStandsOn(tester, DateTime.utc(1900, 1, 2));
    });

    testWidgets('leave the format its page: Week shows the week walked to', (
      tester,
    ) async {
      await calendar.pump(tester);
      await calendar.tabToGrid(tester);
      await hold(tester, down, 3);
      final day = DateTime.utc(2025, 7, 16);
      expectStandsOn(tester, day);
      await calendar.dispatch(
        tester,
        const ChangeCalendarFormat(format: CalendarFormat.week),
      );
      expectStandsOn(tester, day);
    });

    testWidgets('and a format chosen while they turn the page has their day', (
      tester,
    ) async {
      await calendar.pump(tester, day: june(25));
      await calendar.tabToGrid(tester);
      await pressInATurn(tester, down);
      final day = DateTime.utc(2025, 7, 2);
      expect(calendar.selected, day);
      expect(calendar.state.focusedDay, june(25), reason: 'not half-way yet');
      await calendar.click(
        tester,
        calendar.byId(SemanticsIds.calendarFormatWeek),
      );
      expect(calendar.state.format, CalendarFormat.week);
      expectStandsOn(tester, day);
      await press(tester, right);
      expectStandsOn(tester, DateTime.utc(2025, 7, 3));
    });

    testWidgets('whose page two fingers take back have a day on the one that '
        'stays', (tester) async {
      final start = DateTime.utc(2025, 5, 28);
      await calendar.pump(tester, day: start);
      await calendar.tabToGrid(tester);
      await pressInATurn(tester, down);
      // Not a day of May's page.
      expect(calendar.selected, june(4));
      final at = tester.getCenter(calendar.grid);
      final fingers = await tester.createGesture(
        kind: PointerDeviceKind.trackpad,
      );
      await fingers.panZoomStart(at);
      for (var i = 1; i <= 10; i++) {
        await fingers.panZoomUpdate(at, pan: Offset(i * 20, 0));
        await calendar.frame(tester);
      }
      await fingers.panZoomEnd();
      await calendar.settle(tester);
      expect(calendar.cell(DateTime.utc(2025, 5, 15)), findsOneWidget);
      expect(calendar.slot(june(4)), findsNothing);
      expect(lineDay(tester), start);
      expect(isSpoken(tester, start), isTrue);
      await press(tester, right);
      expectStandsOn(tester, start);
    });

    testWidgets('pick the day for the linked views', (tester) async {
      await calendar.linkToOverview(tester);
      await calendar.pump(tester);
      await calendar.tabToGrid(tester);
      await press(tester, right);
      expect(CalendarLinks.dateOf(CalendarViewPage.overview), june(19));
      await hold(tester, down, 11);
      final day = DateTime.utc(2025, 9, 11);
      expectStandsOn(tester, day);
      expect(CalendarLinks.dateOf(CalendarViewPage.overview), day);
    });

    testWidgets('with ⌘, ⌃, ⌥ or ⇧ are not its', (tester) async {
      await calendar.pump(tester);
      await calendar.tabToGrid(tester);
      for (final modifier in [
        LogicalKeyboardKey.metaLeft,
        LogicalKeyboardKey.controlLeft,
        LogicalKeyboardKey.altLeft,
        LogicalKeyboardKey.shiftLeft,
      ]) {
        await tester.sendKeyDownEvent(modifier);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.sendKeyUpEvent(modifier);
        await calendar.settle(tester);
        expect(calendar.panel, findsNothing, reason: modifier.keyLabel);
        expect(calendar.selected, june(18));
      }
    });
  });

  testWidgets('no other key adds, opens or moves anything', (tester) async {
    await calendar.pump(tester);
    await calendar.tabToGrid(tester);
    final before = calendar.state;
    for (final key in [
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.escape,
      LogicalKeyboardKey.home,
      LogicalKeyboardKey.end,
      LogicalKeyboardKey.pageUp,
      LogicalKeyboardKey.pageDown,
    ]) {
      await press(tester, key);
      expect(calendar.state, before, reason: key.keyLabel);
      expect(calendar.panel, findsNothing, reason: key.keyLabel);
      expect(calendar.gridHasKeys, isTrue, reason: key.keyLabel);
    }
  });

  group('after a click', () {
    for (final (name, target) in [
      ('beside a title', (WidgetTester t) => calendar.beside(t, june(11))),
      (
        'on "+N more"',
        (WidgetTester t) => t.getCenter(
          calendar.byId(SemanticsIds.calendarMoreEvents(SeatedCalendar.six)),
        ),
      ),
    ]) {
      testWidgets('$name the arrows go on from there, and the line comes with '
          'the first', (tester) async {
        await calendar.pump(tester);
        await calendar.clickAt(tester, target(tester));
        final day = calendar.selected;
        expect(day, isNot(june(18)));
        expect(calendar.gridHasKeys, isTrue);
        expect(lineDay(tester), isNull);
        expect(isSpoken(tester, day), isTrue);
        await press(tester, right);
        expectStandsOn(tester, day.add(const Duration(days: 1)));
        await calendar.clickAt(tester, calendar.beside(tester, june(12)));
        expect(lineDay(tester), isNull);
      });
    }

    testWidgets('on a title the keys are on the grid once its details are '
        'closed', (tester) async {
      await calendar.pump(tester);
      await calendar.click(
        tester,
        calendar.byId(SemanticsIds.calendarTitle('dentist', june(11))),
      );
      expect(calendar.details, findsOneWidget);
      final before = calendar.state;
      await press(tester, right);
      expect(calendar.state, before);
      await press(tester, LogicalKeyboardKey.escape);
      expect(calendar.gridHasKeys, isTrue);
      expect(lineDay(tester), isNull);
      await press(tester, right);
      expectStandsOn(tester, june(12));
    });

    testWidgets('the day column that comes with "+N more" leaves the keys '
        'where they are', (tester) async {
      DayColumnHidden.instance.value = true;
      await calendar.pump(tester);
      await calendar.click(
        tester,
        calendar.byId(SemanticsIds.calendarMoreEvents(SeatedCalendar.six)),
      );
      expect(DayColumnHidden.instance.value, isFalse);
      await press(tester, left);
      expectStandsOn(tester, june(23));
    });
  });

  testWidgets('the grid has a name, and the day that has the keys says so', (
    tester,
  ) async {
    await calendar.pump(tester);
    expect(isSpoken(tester, june(18)), isFalse);
    await calendar.tabToGrid(tester);
    final named = <SemanticsNode>[];
    void look(SemanticsNode node) {
      if (node.label == 'Calendar' &&
          node.childrenCount > 0 &&
          !node.getSemanticsData().flagsCollection.isHeader) {
        named.add(node);
      }
      node.visitChildren((child) {
        look(child);
        return true;
      });
    }

    look(
      tester
          .binding
          .renderViews
          .first
          .owner!
          .semanticsOwner!
          .rootSemanticsNode!,
    );
    expect(named, hasLength(1));
    await press(tester, right);
    expect(isSpoken(tester, june(18)), isFalse);
    expect(isSpoken(tester, june(19)), isTrue);
  });

  testWidgets('the arrows in the sidebar still walk the sidebar', (
    tester,
  ) async {
    await calendar.pump(tester);
    // Off the page that has just opened, and onto the sidebar's rows.
    await press(tester, right);
    final rows = <double>[];
    for (final key in [down, down, up, up]) {
      await press(tester, key);
      final focused = FocusManager.instance.primaryFocus!.context!;
      expect(
        focused.findAncestorWidgetOfExactType<AppSidebar>(),
        isNotNull,
        reason: 'after ${rows.length} rows',
      );
      rows.add(tester.getTopLeft(find.byWidget(focused.widget)).dy);
      expect(calendar.selected, june(18));
    }
    expect(rows[1], greaterThan(rows[0]));
    expect(rows[2], rows[0]);
    expect(rows[3], lessThan(rows[2]));
  });

  testWidgets("the agenda's search keeps its own arrows and Return", (
    tester,
  ) async {
    await calendar.real(
      tester,
      () => calendar.settings.setCalendarPanelMode(CalendarPanelMode.upcoming),
    );
    await calendar.pump(tester);
    final now = DateTime.now();
    await calendar.dispatch(
      tester,
      CreateCalendarEvent(
        event: SeatedCalendar.checkup.copyWith(
          id: 'daily',
          startDate: DateTime.utc(now.year, now.month, now.day),
          rule: const DailyRecurrence(),
        ),
      ),
    );
    // A click in the grid first, so that it is the grid that loses the keys.
    await calendar.clickAt(
      tester,
      tester.getTopLeft(calendar.table) + const Offset(20, 40),
    );
    final field = find.descendant(
      of: find.byType(CalendarDayColumn),
      matching: find.byType(TextField),
    );
    await calendar.click(tester, field);
    expect(calendar.gridHasKeys, isFalse);
    final before = calendar.state;
    await tester.enterText(field, 'check');
    for (final key in [left, left, up, down, LogicalKeyboardKey.enter]) {
      await press(tester, key);
      expect(calendar.gridHasKeys, isFalse, reason: key.keyLabel);
    }
    expect(calendar.state, before);
    expect(calendar.panel, findsNothing);
  });

  testWidgets('nothing answers in a page over the window', (tester) async {
    await calendar.pump(tester);
    await calendar.tabToGrid(tester);
    final before = calendar.state;
    unawaited(
      calendar.shell.navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('over')),
        ),
      ),
    );
    await calendar.settle(tester);
    for (final key in [right, down, LogicalKeyboardKey.enter]) {
      await press(tester, key);
    }
    expect(calendar.state, before);
    expect(calendar.panel, findsNothing);
    calendar.shell.navigator.pop();
    await calendar.settle(tester);
    expect(calendar.gridHasKeys, isTrue);
    expect(lineDay(tester), june(18));
  });

  testWidgets("on the phone's page no key and no second click does anything", (
    tester,
  ) async {
    await calendar.pumpPhone(tester);
    final day = calendar.cell(june(11));
    await calendar.click(tester, day);
    expect(calendar.selected, june(11));
    expect(calendar.gridHasKeys, isFalse);
    final before = calendar.state;
    await calendar.pairAt(tester, tester.getCenter(day));
    for (final key in [right, down, LogicalKeyboardKey.enter]) {
      await press(tester, key);
    }
    expect(calendar.state, before);
    expect(editor, findsNothing);
    expect(AppNavigator.shell, isNull);
  });
}
