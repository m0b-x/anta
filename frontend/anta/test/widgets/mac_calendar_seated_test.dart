import 'dart:async';
import 'dart:ui' show Tristate;

import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/alert_hub_entry.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_panel_mode.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/upcoming_agenda_filters.dart';
import 'package:anta/pages/alerts_page.dart';
import 'package:anta/pages/calendar_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/navigation_history_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/page_seat.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/sidebar_hidden.dart';
import 'package:anta/widgets/agenda_list_view.dart';
import 'package:anta/widgets/automation_id.dart';
import 'package:anta/widgets/calendar_bottom_panel.dart';
import 'package:anta/widgets/calendar_day_bars.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/calendar_day_column.dart';
import 'package:anta/widgets/calendar_filter_chips.dart';
import 'package:anta/widgets/calendar_month_header.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/day_summary_panel.dart';
import 'package:anta/widgets/event_detail_sheet.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/event_template_picker_sheet.dart';
import 'package:anta/widgets/form_sheet_presenter.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';
import 'package:anta/widgets/quick_alarm_sheet.dart';
import 'package:anta/widgets/shared_event_sheet.dart';
import 'package:anta/widgets/upcoming_agenda_view.dart';

import '../support/fake_alert_delivery.dart';
import 'support/layout_errors.dart';
import 'support/seated_calendar_harness.dart';
import 'support/shell_harness.dart';

/// The Calendar page in the Mac's content area: its grid beside the day
/// column, and what is still the phone's page (`docs/macos-calendar.md`). A
/// case named "today: …" pins a gap that a later slice flips.
void main() {
  final calendar = SeatedCalendar.register();
  final en = lookupAppLocalizations(const Locale('en'));

  const wide = SeatedCalendar.wide;
  const small = SeatedCalendar.small;
  const month = CalendarFormat.month;
  const twoWeeks = CalendarFormat.twoWeeks;
  const week = CalendarFormat.week;
  const calendarPlace = NavDestination(NavDestinationKind.calendar);
  const allNotesPlace = NavDestination(NavDestinationKind.allNotes);
  const alertsPlace = NavDestination(NavDestinationKind.alerts);

  final modeBar = find.byType(PanelModeBar);
  final panel = find.byType(CalendarBottomPanel);
  final bar = find.byType(AppBar);
  final editor = find.byType(EventEditorSheet);

  Finder row(String eventId) => calendar.byId(SemanticsIds.eventRow(eventId));

  SemanticsData semantics(WidgetTester tester, Finder target) =>
      tester.getSemantics(target).getSemanticsData();

  /// The name of the focused control: its id, else its tooltip.
  String stop() {
    final context = FocusManager.instance.primaryFocus?.context;
    if (context == null) return 'nothing';
    if (calendar.gridHasKeys) return 'the grid';
    String? id;
    String? tooltip;
    context.visitAncestorElements((element) {
      switch (element.widget) {
        case Semantics(:final properties) when properties.identifier != null:
          id = properties.identifier;
        case Tooltip(:final message?):
          tooltip ??= message;
        default:
      }
      return id == null && element.widget is! Scaffold;
    });
    if (id case final name?) return name;
    // A segment's id is on its label or its glyph, inside the button.
    void look(Element element) {
      if (element.widget case Semantics(:final properties)) {
        id ??= properties.identifier;
      }
      element.visitChildren(look);
    }

    look(context as Element);
    return id ?? tooltip ?? '${FocusManager.instance.primaryFocus!.debugLabel}';
  }

  bool isInDayColumn() =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorWidgetOfExactType<CalendarDayColumn>() !=
      null;

  /// Everything Tab stops on, once around, or what of it is [where].
  Future<List<String>> tabStops(
    WidgetTester tester, {
    bool Function()? where,
  }) async {
    final stops = <String>[];
    String? first;
    for (var i = 0; i < 40; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await calendar.frame(tester);
      final name = stop();
      if (name == first) break;
      first ??= name;
      if (where?.call() ?? true) stops.add(name);
    }
    return stops;
  }

  /// Opens the Calendar on an agenda long enough to scroll: an event of every
  /// day from today, each a row.
  Future<void> pumpAgenda(WidgetTester tester) async {
    await calendar.real(tester, () async {
      await calendar.settings.setCalendarPanelMode(CalendarPanelMode.upcoming);
      await calendar.settings.saveUpcomingAgendaFilters(
        const UpcomingAgendaFilters(
          eventDisplay: AgendaEventDisplay.everyOccurrence,
        ),
      );
    });
    await calendar.pump(tester);
    final now = DateTime.now();
    await calendar.dispatch(
      tester,
      CreateCalendarEvent(
        event: SeatedCalendar.dentist.copyWith(
          id: 'daily',
          startDate: DateTime.utc(now.year, now.month, now.day),
          rule: const DailyRecurrence(),
        ),
      ),
    );
  }

  ScrollPosition agenda(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(UpcomingAgendaView),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is Scrollable &&
                    widget.axisDirection == AxisDirection.down,
              ),
            )
            .first,
      )
      .position;

  group('the page in the content area', () {
    for (final (format, day, weeks) in [
      (month, SeatedCalendar.june, 6),
      (month, SeatedCalendar.may, 5),
      (month, SeatedCalendar.february, 4),
      (twoWeeks, SeatedCalendar.june, 2),
      (week, SeatedCalendar.june, 1),
    ]) {
      for (final (surface, page) in [
        (wide, const Rect.fromLTRB(241, 0, 1280, 800)),
        (small, const Rect.fromLTRB(0, 0, 700, 480)),
      ]) {
        // The grid has what the day column leaves, down to the window's
        // edge, under the bar and a header of 44, and its rows share what the
        // weekday line of 24 leaves them.
        final grid = Size(page.width - 320, page.height - 52 - 44);
        final rowHeight = (grid.height - 24) / weeks;

        testWidgets('at ${surface.width.round()} x ${surface.height.round()}, '
            '${format.name}, $weeks ${weeks == 1 ? 'week' : 'weeks'}, a row is '
            '${rowHeight.toStringAsFixed(1)} high beside a day column of 320', (
          tester,
        ) async {
          expect(
            await calendar.pump(
              tester,
              surface: surface,
              day: day,
              format: format,
            ),
            isEmpty,
          );
          expect(tester.getRect(calendar.page), page);
          expect(tester.getSize(bar), Size(page.width, 52));
          expect(tester.getRect(calendar.table), Offset(page.left, 96) & grid);
          expect(tester.getSize(calendar.grid), grid);
          final slot = tester.getSize(calendar.slot(day));
          expect(slot.height, moreOrLessEquals(rowHeight, epsilon: 0.01));
          expect(slot.width, moreOrLessEquals(grid.width / 7, epsilon: 0.01));
          expect(
            tester.getRect(find.byType(CalendarDayColumn)),
            Rect.fromLTRB(page.right - 320, 52, page.right, page.bottom),
          );
          // The column's line is at its start and on top.
          expect(
            tester.getRect(panel),
            Rect.fromLTRB(page.right - 319, 53, page.right, page.bottom),
          );
        });
      }
    }

    /// How far the markers of [day] stay under the day's circle, and over the
    /// bottom of its cell.
    (double, double) clearance(WidgetTester tester, DateTime day) {
      final cell = tester.getRect(calendar.cell(day));
      final strip = tester.getRect(calendar.bars(day));
      expect(strip.height, greaterThan(0));
      return (
        strip.top -
            cell.top -
            CalendarDayCell.chipTop -
            CalendarDayCell.chipSize,
        cell.bottom - strip.bottom,
      );
    }

    /// Shows the row of chips, which takes 48 of the rows' height, and leaves
    /// the days as many entries as they had.
    Future<void> showChips(WidgetTester tester) => calendar.dispatch(
      tester,
      const ChangeCalendarFilters(
        filters: CalendarGridFilters(timing: CalendarEventTiming.allDay),
      ),
    );

    for (final style in CalendarMarkerStyle.values) {
      for (final most in [3, 6]) {
        for (final zoom in [1.0, 1.3, 2.0]) {
          testWidgets('at 700 x 480, six weeks, up to $most ${style.name} at '
              'a text zoom of $zoom stand between the day\'s circle and the '
              'bottom of its cell', (tester) async {
            await calendar.real(tester, () async {
              await calendar.settings.setCalendarMaxDayBars(most);
              await calendar.settings.setCalendarMarkerStyle(style);
            });
            await calendar.pump(tester, surface: small, zoom: zoom);
            final (over, under) = clearance(tester, SeatedCalendar.six);
            expect(over, greaterThanOrEqualTo(-0.01));
            expect(under, moreOrLessEquals(4, epsilon: 0.01));

            await showChips(tester);
            expect(
              tester.getSize(calendar.cell(SeatedCalendar.six)).height,
              moreOrLessEquals((480 - 52 - 48 - 44 - 24) / 6, epsilon: 0.01),
            );
            final (overWithChips, underWithChips) = clearance(
              tester,
              SeatedCalendar.six,
            );
            expect(overWithChips, greaterThanOrEqualTo(-0.01));
            expect(underWithChips, inInclusiveRange(0, 4));
          });
        }
      }
    }

    for (final (surface, format, rowHeight) in [
      (const Size(739, 800), month, 680 / 6),
      (small, twoWeeks, 180.0),
      (small, week, 360.0),
    ]) {
      for (final (most, zoom, height) in [
        (3, 1.0, 62.0),
        (6, 1.0, 76.0),
        // Higher by what "+N" has grown.
        (3, 1.3, 63.0),
        (3, 2.0, 63.0),
      ]) {
        testWidgets('in a row of ${rowHeight.round()} in ${format.name}, up to '
            '$most bars at a text zoom of $zoom stand under their own number, '
            'in a cell of ${height.round()} at its top, and all of the row is '
            'the day', (tester) async {
          await calendar.real(
            tester,
            () => calendar.settings.setCalendarMaxDayBars(most),
          );
          await calendar.pump(
            tester,
            surface: surface,
            format: format,
            day: SeatedCalendar.six,
            zoom: zoom,
          );
          final slot = tester.getRect(calendar.slot(SeatedCalendar.six));
          expect(slot.height, moreOrLessEquals(rowHeight, epsilon: 0.01));
          final cell = tester.getRect(calendar.cell(SeatedCalendar.six));
          expect(cell.topLeft, slot.topLeft);
          expect(cell.width, moreOrLessEquals(slot.width, epsilon: 0.01));
          expect(cell.height, height);
          final (over, under) = clearance(tester, SeatedCalendar.six);
          expect(over, greaterThanOrEqualTo(-0.01));
          expect(under, 4);
          expect(
            tester
                .widget<CalendarDayBars>(calendar.bars(SeatedCalendar.six))
                .maxBars,
            most,
          );

          final beside = DateTime.utc(2025, 6, 25);
          await calendar.clickAt(
            tester,
            tester.getRect(calendar.slot(beside)).bottomCenter -
                const Offset(0, 6),
          );
          expect(calendar.selected, beside);
        });
      }
    }

    /// Swipes the grid on to its next page and calls [look] after each step,
    /// on both sides of the moment that page's month becomes the shown one.
    Future<void> swipeOn(WidgetTester tester, VoidCallback look) async {
      final gesture = await tester.startGesture(
        tester.getCenter(calendar.grid),
      );
      for (var i = 0; i < 12; i++) {
        await gesture.moveBy(const Offset(-30, 0));
        await calendar.frame(tester);
        look();
      }
      await gesture.up();
      await calendar.settle(tester);
    }

    testWidgets('a page is sized for the month it shows while May turns to '
        'June', (tester) async {
      await calendar.pump(tester, surface: small, day: SeatedCalendar.may);
      await showChips(tester);
      // May Day, a holiday in the first of five weeks.
      final five = DateTime.utc(2025, 5, 1);
      CalendarDayBars bars(DateTime day) =>
          tester.widget<CalendarDayBars>(calendar.bars(day));
      expect(bars(five).maxBars, 3);

      final months = <int>{};
      await swipeOn(tester, () {
        if (calendar.cell(SeatedCalendar.six).evaluate().isEmpty) return;
        months.add(calendar.state.focusedDay.month);
        expect(bars(five).maxBars, 3);
        expect(bars(SeatedCalendar.six).maxBars, 1);
        expect(
          clearance(tester, SeatedCalendar.six).$1,
          greaterThanOrEqualTo(-0.01),
        );
      });
      expect(months, {5, 6});
    });

    testWidgets('the rail says what the page it is on has room for while '
        'May turns to June', (tester) async {
      await calendar.real(tester, () async {
        await calendar.settings.setCalendarDayRailStyle(DayRailStyle.dot);
        await calendar.settings.setCalendarMaxDayRailMarks(5);
        // For a cell of 55, which the rows of May have and those of June not.
        await calendar.settings.setCalendarMarkerStyle(
          CalendarMarkerStyle.dots,
        );
      });
      final may = SeatedCalendar.may;
      final june = SeatedCalendar.june;
      await calendar.pump(tester, surface: small, day: may);
      for (var i = 1; i <= 6; i++) {
        await calendar.dispatch(
          tester,
          CreateCalendarEvent(
            event: SeatedCalendar.checkup.copyWith(
              id: 'kept$i',
              title: 'Kept $i',
              startDate: DateTime.utc(2025, 5),
              rule: const DailyRecurrence(),
              tracksPresence: true,
            ),
          ),
        );
      }
      await showChips(tester);
      String? label(DateTime day) =>
          tester.widget<CalendarDayBars>(calendar.bars(day)).railLabel;
      expect(label(may), endsWith('Kept 4, +2'));

      final months = <int>{};
      await swipeOn(tester, () {
        if (calendar.cell(june).evaluate().isEmpty) return;
        months.add(calendar.state.focusedDay.month);
        expect(label(may), endsWith('Kept 4, +2'));
        expect(label(june), endsWith('Kept 3, +3'));
      });
      expect(months, {5, 6});
    });

    for (final (name, turn) in [
      ('an arrow', (WidgetTester tester) => tester.tap(calendar.next)),
      (
        'a date picked',
        (WidgetTester tester) async =>
            calendar.bloc.add(SeatedCalendar.select(DateTime.utc(2025, 7, 16))),
      ),
    ]) {
      testWidgets('a day and its bars keep one strength while $name turns the '
          'page', (tester) async {
        // The phone's cell and its bars are two widgets; a cell with titles is
        // one.
        await calendar.pump(tester, surface: small);
        // Inside the page of June, outside on that of July.
        await calendar.dispatch(
          tester,
          CreateCalendarEvent(
            event: SeatedCalendar.checkup.copyWith(
              id: 'last',
              startDate: DateTime.utc(2025, 6, 30),
            ),
          ),
        );
        // Away from it: a selected day never fades, on whichever page it is.
        await calendar.dispatch(
          tester,
          SeatedCalendar.select(SeatedCalendar.june),
        );
        final inFocus = <int>{};
        await turn(tester);
        for (var i = 0; i < 16; i++) {
          await calendar.answer(tester);
          await calendar.frame(tester, const Duration(milliseconds: 20));
          for (final element in find.byType(CalendarDayCell).evaluate()) {
            final cell = element.widget as CalendarDayCell;
            late Element stack;
            element.visitAncestorElements((ancestor) {
              stack = ancestor;
              return ancestor.widget is! Stack;
            });
            for (final bars in collectAllElementsFrom(
              stack,
              skipOffstage: true,
            ).map((element) => element.widget).whereType<CalendarDayBars>()) {
              expect(
                bars.opacity,
                cell.isOutside ? CalendarDayCell.outsideAlpha : 1,
                reason: 'on ${cell.day}, ${calendar.state.focusedDay} in focus',
              );
            }
            if (isSameDay(cell.day, SeatedCalendar.six)) {
              inFocus.add(calendar.state.focusedDay.month);
            }
          }
        }
        expect(inFocus, contains(7), reason: 'June left before July came');
        await calendar.settle(tester);
      });
    }

    testWidgets('pushed over the whole window, the grid stands beside the day '
        'column too, whose command the page answers', (tester) async {
      await calendar.pumpShell(tester);
      expect(
        await layoutErrorsDuring(() async {
          unawaited(
            calendar.shell.navigator.push(
              MaterialPageRoute<void>(builder: (_) => const CalendarPage()),
            ),
          );
          await calendar.waitForGrid(tester);
          await calendar.settle(tester);
        }),
        isEmpty,
      );
      expect(tester.getRect(calendar.page), Offset.zero & wide);
      expect(
        tester.getRect(calendar.table),
        const Rect.fromLTRB(0, 96, 960, 800),
      );
      expect(
        tester.getRect(find.byType(CalendarDayColumn)),
        const Rect.fromLTRB(960, 52, 1280, 800),
      );
      AppCommands.instance.invoke(AppCommandId.hideDayColumn);
      await calendar.settle(tester);
      expect(panel, findsNothing);
      expect(tester.getSize(calendar.table).width, 1280);
    });

    for (final surface in [wide, small]) {
      testWidgets('at ${surface.width.round()} x ${surface.height.round()} '
          'nothing overflows while the format changes', (tester) async {
        await calendar.pump(tester, surface: surface);
        final height = surface.height - 52 - 44 - 24;
        for (final (format, weeks) in [
          (twoWeeks, 2),
          (week, 1),
          (month, 6),
          (week, 1),
          (twoWeeks, 2),
          (month, 6),
        ]) {
          expect(
            await layoutErrorsDuring(
              () => calendar.dispatch(
                tester,
                ChangeCalendarFormat(format: format),
              ),
            ),
            isEmpty,
          );
          expect(
            tester.getSize(calendar.slot(SeatedCalendar.june)).height,
            moreOrLessEquals(height / weeks, epsilon: 0.01),
          );
          expect(tester.getSize(panel).height, surface.height - 53);
        }
      });
    }

    testWidgets('a month of five weeks turned to one of six gives its rows '
        'their own height, and nothing overflows', (tester) async {
      await calendar.pump(tester, surface: small, day: SeatedCalendar.may);
      expect(
        await layoutErrorsDuring(() => calendar.click(tester, calendar.next)),
        isEmpty,
      );
      expect(
        tester.getSize(calendar.cell(SeatedCalendar.june)).height,
        moreOrLessEquals(360 / 6, epsilon: 0.01),
      );
    });

    for (final locale in [const Locale('en'), const Locale('de')]) {
      for (final zoom in [1.3, 2.0]) {
        for (final surface in [wide, small]) {
          testWidgets('at a text zoom of $zoom in ${locale.languageCode} '
              'everything fits ${surface.width.round()} x '
              '${surface.height.round()}, an empty day too, and the rows keep '
              'their height', (tester) async {
            expect(
              await calendar.pump(
                tester,
                surface: surface,
                locale: locale,
                zoom: zoom,
              ),
              isEmpty,
            );
            final height = surface.height - 52 - 44 - 24;
            expect(
              await layoutErrorsDuring(() async {
                for (final mode in CalendarPanelMode.values) {
                  await calendar.click(
                    tester,
                    calendar.byId(SemanticsIds.panelMode(mode.name)),
                  );
                  expect(tester.widget<PanelModeBar>(modeBar).mode, mode);
                  for (final (format, weeks) in [(week, 1), (month, 6)]) {
                    await calendar.dispatch(
                      tester,
                      ChangeCalendarFormat(format: format),
                    );
                    expect(
                      tester.getSize(calendar.slot(SeatedCalendar.june)).height,
                      moreOrLessEquals(height / weeks, epsilon: 0.01),
                    );
                  }
                  await calendar.dispatch(
                    tester,
                    SeatedCalendar.select(DateTime.utc(2025, 6, 17)),
                  );
                  await calendar.dispatch(
                    tester,
                    SeatedCalendar.select(SeatedCalendar.june),
                  );
                }
              }),
              isEmpty,
            );
          });
        }
      }
    }
  });

  group('the day column', () {
    final column = find.byType(CalendarDayColumn);
    // Looked for as an id only while a test runs, with its semantics.
    late final toggle = calendar.byId(SemanticsIds.calendarDayColumnToggle);
    final hiddenPanel = find.byType(CalendarBottomPanel, skipOffstage: false);

    testWidgets("has the panel's three modes in a switch of 28 and no button "
        'that expands it', (tester) async {
      await calendar.pump(tester);
      expect(find.byTooltip(en.panelExpand), findsNothing);
      expect(
        find.descendant(of: modeBar, matching: find.byType(IconButton)),
        findsNothing,
      );
      final at = tester.getRect(
        find.descendant(
          of: modeBar,
          matching: find.byType(SegmentedButton<CalendarPanelMode>),
        ),
      );
      expect(at, const Rect.fromLTRB(977, 61, 1264, 89));
      for (final mode in CalendarPanelMode.values) {
        expect(
          calendar.byId(SemanticsIds.panelMode(mode.name)),
          findsOneWidget,
        );
      }
    });

    for (final (surface, width) in [(wide, 1039.0), (small, 700.0)]) {
      testWidgets('at ${surface.width.round()} x ${surface.height.round()} its '
          'button puts it away and brings it back: the grid takes the width, '
          'and nothing in the bar moves', (tester) async {
        await calendar.pump(tester, surface: surface);
        // Where Saved filters is in the bar at all, which the box font leaves
        // no room for at 700.
        List<Rect> controls() => [
          for (final id in [
            SemanticsIds.calendarFormatMonth,
            if (surface == wide) SemanticsIds.calendarSavedFiltersOpen,
            SemanticsIds.calendarFilterOpen,
            SemanticsIds.calendarMore,
            SemanticsIds.calendarAddEvent,
            SemanticsIds.calendarDayColumnToggle,
          ])
            tester.getRect(calendar.byId(id)),
        ];
        final before = controls();

        final shown = semantics(tester, toggle);
        expect(shown.tooltip, en.menuHideDayColumn);
        expect(shown.flagsCollection.isToggled, Tristate.isTrue);
        expect(shown.flagsCollection.isButton, isTrue);
        expect(shown.hasAction(SemanticsAction.tap), isTrue);

        expect(
          await layoutErrorsDuring(() => calendar.click(tester, toggle)),
          isEmpty,
        );
        expect(tester.getSize(calendar.table).width, width);
        expect(
          tester.getSize(calendar.cell(SeatedCalendar.june)).width,
          moreOrLessEquals(width / 7, epsilon: 0.01),
        );
        expect(controls(), before);
        final hidden = semantics(tester, toggle);
        expect(hidden.tooltip, en.menuShowDayColumn);
        expect(hidden.flagsCollection.isToggled, Tristate.isFalse);

        await calendar.click(tester, toggle);
        expect(tester.getSize(calendar.table).width, width - 320);
        expect(tester.getSize(column).width, 320);
        expect(controls(), before);
      });
    }

    testWidgets("its cards have the text of the window's other rows, in Day as "
        'in Upcoming', (tester) async {
      await pumpAgenda(tester);
      final now = DateTime.now();
      await calendar.dispatch(
        tester,
        CreateCalendarEvent(
          event: SeatedCalendar.dentist.copyWith(
            id: 'said',
            startDate: DateTime.utc(now.year, now.month, now.day),
            description: 'Slowly',
          ),
        ),
      );
      for (final mode in [CalendarPanelMode.upcoming, CalendarPanelMode.day]) {
        await calendar.click(
          tester,
          calendar.byId(SemanticsIds.panelMode(mode.name)),
        );
        final card = find.ancestor(
          of: find.text('Slowly', findRichText: true),
          matching: find.byType(Card),
        );
        expect(
          [
            for (final text in tester.renderObjectList<RenderParagraph>(
              find.descendant(of: card, matching: find.byType(RichText)),
            ))
              if (text.text.style case final style?
                  when style.fontFamily != Icons.add.fontFamily)
                (style.fontSize, style.fontWeight),
          ],
          [
            (13, FontWeight.w500),
            (11.5, FontWeight.w400),
            (11.5, FontWeight.w400),
          ],
          reason: mode.name,
        );
      }
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('an empty day has one look in its three modes, clear of the '
          'edges, in ${locale.languageCode} at a zoom of 2', (tester) async {
        await calendar.pump(tester, surface: small, locale: locale, zoom: 2);
        await calendar.dispatch(
          tester,
          SeatedCalendar.select(DateTime.utc(2025, 6, 12)),
        );
        final room = tester.getRect(column);
        for (final mode in CalendarPanelMode.values) {
          expect(
            await layoutErrorsDuring(
              () => calendar.click(
                tester,
                calendar.byId(SemanticsIds.panelMode(mode.name)),
              ),
            ),
            isEmpty,
          );
          expect(find.byType(ColumnEmptyState), findsOneWidget);
          final words = find.descendant(
            of: find.byType(ColumnEmptyState),
            matching: find.byType(Text),
          );
          // What there is to do about it too, but for a day's own list.
          expect(words, findsNWidgets(mode == CalendarPanelMode.day ? 1 : 2));
          for (var i = 0; i < words.evaluate().length; i++) {
            expect(
              tester.widget<Text>(words.at(i)).textAlign,
              TextAlign.center,
            );
            final at = tester.getRect(words.at(i));
            expect(at.left, greaterThanOrEqualTo(room.left + 32));
            expect(at.right, lessThanOrEqualTo(room.right - 32));
          }
        }
      });
    }

    testWidgets('put away, it is mounted still, with no semantics and no keys, '
        'and its agenda keeps its place', (tester) async {
      await pumpAgenda(tester);
      // More than the switch: the agenda's own controls are stops too.
      expect(
        await tabStops(tester, where: isInDayColumn),
        hasLength(greaterThan(CalendarPanelMode.values.length)),
      );
      agenda(tester).jumpTo(200);
      await calendar.settle(tester);
      final state = tester.state(panel);

      await calendar.click(tester, toggle);
      expect(panel, findsNothing);
      expect(tester.state(hiddenPanel), same(state));
      for (final mode in CalendarPanelMode.values) {
        expect(calendar.byId(SemanticsIds.panelMode(mode.name)), findsNothing);
      }
      expect(await tabStops(tester, where: isInDayColumn), isEmpty);
      expect(
        await tabStops(tester),
        contains(SemanticsIds.calendarDayColumnToggle),
      );

      await calendar.click(tester, toggle);
      expect(tester.state(panel), same(state));
      expect(agenda(tester).pixels, 200);
    });

    testWidgets("the menu's command is the button's own handler, checked while "
        'the column is away, and answered only while the page is shown', (
      tester,
    ) async {
      AppCommandBinding? command() =>
          AppCommands.instance.bindingOf(AppCommandId.hideDayColumn);
      await calendar.pump(tester);
      expect(command()!.isChecked(), isFalse);

      AppCommands.instance.invoke(AppCommandId.hideDayColumn);
      await calendar.settle(tester);
      expect(panel, findsNothing);
      expect(command()!.isChecked(), isTrue);
      expect(semantics(tester, toggle).tooltip, en.menuShowDayColumn);

      await calendar.click(tester, toggle);
      expect(command()!.isChecked(), isFalse);

      final entry = calendar.shell.cover(const StubPage('over'));
      await calendar.settle(tester);
      expect(command(), isNull);
      ColumnSeat(calendar.shell.controller, ShellColumn.detail, entry).leave();
      await calendar.settle(tester);
      expect(command(), isNotNull);

      unawaited(calendar.shell.open(allNotesPlace));
      await calendar.settle(tester);
      expect(command(), isNull);
    });

    testWidgets('put away by the command, it takes along a tooltip open in it, '
        "and Escape closes a panel opened next", (tester) async {
      await calendar.pump(tester, day: SeatedCalendar.holiday);
      final bin = find.descendant(
        of: panel,
        matching: find.byTooltip(en.removeHoliday),
      );
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await mouse.addPointer(location: tester.getCenter(calendar.page));
      addTearDown(mouse.removePointer);
      await mouse.moveTo(tester.getCenter(bin));
      await calendar.frame(tester, ShellMetrics.tooltipWait);
      await calendar.settle(tester);
      expect(find.text(en.removeHoliday), findsOneWidget);

      AppCommands.instance.invoke(AppCommandId.hideDayColumn);
      await calendar.settle(tester);
      expect(panel, findsNothing);
      expect(find.text(en.removeHoliday), findsNothing);

      await mouse.moveTo(
        tester.getCenter(calendar.byId(SemanticsIds.calendarMonthTitle)),
      );
      await mouse.down(
        tester.getCenter(calendar.byId(SemanticsIds.calendarMonthTitle)),
      );
      await mouse.up();
      await calendar.settle(tester);
      expect(find.byType(MonthYearPickerSheet), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await calendar.settle(tester);
      expect(find.byType(MonthYearPickerSheet), findsNothing);
    });

    testWidgets('is away from the first frame of a page that opens after it '
        'was put away', (tester) async {
      DayColumnHidden.instance.value = true;
      await calendar.pump(tester);
      expect(panel, findsNothing);
      expect(tester.getSize(calendar.table).width, 1039);

      unawaited(calendar.shell.open(allNotesPlace));
      await calendar.settle(tester);
      unawaited(AppNavigator.toCalendar(calendar.shell.navigator.context));
      await calendar.waitFor(tester, () {
        expect(panel, findsNothing);
        return calendar.table.evaluate().isNotEmpty;
      });
      await calendar.settle(tester);
      expect(tester.getSize(calendar.table).width, 1039);
    });
  });

  group('the add button', () {
    for (final isAway in [false, true]) {
      testWidgets('is in the bar, over no day at 700 x 480 with the day column '
          '${isAway ? 'away' : 'there'}, and none floats over the page', (
        tester,
      ) async {
        DayColumnHidden.instance.value = isAway;
        await calendar.pump(tester, surface: small);
        final add = tester.getRect(calendar.add);
        expect((add.top, add.height), (12, 28));
        expect(find.byType(FloatingActionButton), findsNothing);
        final last = DateTime.utc(2025, 7, 6);
        await calendar.click(tester, calendar.cell(last));
        expect(calendar.selected, last);
        expect(editor, findsNothing);
        expect(tester.getRect(calendar.add), add);
      });
    }

    testWidgets('its lists end 16 under their last row, with no room kept for '
        'a button over them', (tester) async {
      await pumpAgenda(tester);
      Finder list(Type view) => find.descendant(
        of: find.byType(view),
        matching: find.byType(ListView),
      );
      final tails = <Type, double>{
        UpcomingAgendaView: tester
            .widget<AgendaListView>(find.byType(AgendaListView))
            .padding
            .bottom,
      };
      await calendar.click(
        tester,
        calendar.byId(SemanticsIds.panelMode(CalendarPanelMode.day.name)),
      );
      tails[DaySummaryPanel] = tester
          .widget<ListView>(list(DaySummaryPanel))
          .padding!
          .resolve(TextDirection.ltr)
          .bottom;
      // The lists' own 16 and the 16 in the place of the button's 88.
      expect(tails, {UpcomingAgendaView: 32, DaySummaryPanel: 32});
    });

    testWidgets('opens a new event on the selected day as a panel, and no '
        'templates on a long press', (tester) async {
      await calendar.pump(tester);
      await calendar.click(tester, calendar.add);
      expect(
        find.descendant(of: calendar.panel, matching: editor),
        findsOneWidget,
      );
      expect(
        tester.widget<EventEditorSheet>(editor).defaultDate,
        SeatedCalendar.june,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await calendar.settle(tester);
      expect(editor, findsNothing);

      await tester.longPress(calendar.add);
      await calendar.settle(tester);
      expect(find.byType(EventTemplatePickerSheet), findsNothing);
    });
  });

  // With titles: `mac_calendar_titles_test.dart`.
  group('a cell with no room for titles', () {
    /// Reads what the markers of [day] say and count.
    (int, int, String) marks(WidgetTester tester, DateTime day) {
      final bars = calendar.bars(day);
      final widget = tester.widget<CalendarDayBars>(bars);
      return (
        widget.bars.length,
        widget.maxBars,
        tester.getSemantics(bars).label,
      );
    }

    testWidgets('names no event on the grid, only its number and bars', (
      tester,
    ) async {
      await calendar.pump(tester, surface: small);
      for (final title in ['Dentist', 'Leg day', 'Six 1', 'Whit 1']) {
        expect(
          find.descendant(of: calendar.table, matching: find.text(title)),
          findsNothing,
        );
      }
      expect(marks(tester, SeatedCalendar.one), (1, 3, 'Dentist'));
      expect(marks(tester, SeatedCalendar.two), (2, 3, 'Checkup, Leg day'));
    });

    testWidgets('with six events draws two bars and "+4": the count takes the '
        'third place', (tester) async {
      await calendar.pump(tester, surface: small, format: twoWeeks);
      expect(marks(tester, SeatedCalendar.six), (6, 3, 'Six 1, Six 2, +4'));
      expect(
        find.descendant(
          of: calendar.bars(SeatedCalendar.six),
          matching: find.text('+4'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('on a holiday counts it among its bars, after the events: '
        'three of them leave it unseen in "+2"', (tester) async {
      await calendar.pump(tester, surface: small, day: SeatedCalendar.holiday);
      expect(marks(tester, SeatedCalendar.holiday), (
        4,
        3,
        'Whit 1, Whit 2, +2',
      ));
    });

    testWidgets('is a day to semantics, with a tap and a long press, no id, '
        'and its events beside it', (tester) async {
      await calendar.pump(tester, surface: small);
      final data = semantics(tester, calendar.cell(SeatedCalendar.one));
      expect(data.label, 'Wednesday, June 11, 2025');
      expect(data.identifier, isEmpty);
      expect(data.hasAction(SemanticsAction.tap), isTrue);
      expect(data.hasAction(SemanticsAction.longPress), isTrue);
      expect(data.flagsCollection.isButton, isFalse);
    });
  });

  group('the bar', () {
    testWidgets('at 700 x 480 starts after the button that shows the sidebar', (
      tester,
    ) async {
      await calendar.pump(tester, surface: small);
      expect(
        tester.getRect(find.byType(SegmentedButton<CalendarFormat>)).left,
        greaterThanOrEqualTo(
          tester.getRect(calendar.byId(SemanticsIds.shellSidebarShow)).right,
        ),
      );
    });

    testWidgets('holds the switch, Saved filters, Filter, More, the add button '
        "and the day column's button, and no way back", (tester) async {
      await calendar.pump(tester);
      expect(
        [
          for (final id in tester.widgetList<AutomationId>(
            find.descendant(of: bar, matching: find.byType(AutomationId)),
          ))
            id.identifier,
        ],
        [
          SemanticsIds.calendarSavedFiltersOpen,
          SemanticsIds.calendarFilterOpen,
          SemanticsIds.calendarMore,
          SemanticsIds.calendarAddEvent,
          SemanticsIds.calendarDayColumnToggle,
        ],
      );
      expect(tester.widget<AppBar>(bar).automaticallyImplyLeading, isFalse);
      expect(calendar.byId(SemanticsIds.calendarViewMenu), findsNothing);
      for (final (id, tooltip) in [
        (SemanticsIds.calendarSavedFiltersOpen, en.filterPresetsTitle),
        (SemanticsIds.calendarFilterOpen, en.filterCalendar),
      ]) {
        expect(semantics(tester, calendar.byId(id)).tooltip, tooltip);
      }
    });

    testWidgets('its switch shows the format and changes it', (tester) async {
      await calendar.pump(tester);
      Set<CalendarFormat> shown() => tester
          .widget<SegmentedButton<CalendarFormat>>(
            find.byType(SegmentedButton<CalendarFormat>),
          )
          .selected;
      expect(shown(), {month});
      for (final (id, format, weeks) in [
        (SemanticsIds.calendarFormatWeek, week, 1),
        (SemanticsIds.calendarFormatTwoWeeks, twoWeeks, 2),
        (SemanticsIds.calendarFormatMonth, month, 6),
      ]) {
        await calendar.click(tester, calendar.byId(id));
        expect(calendar.state.format, format);
        expect(shown(), {format});
        expect(
          tester.getSize(calendar.cell(SeatedCalendar.june)).height,
          moreOrLessEquals(680 / weeks, epsilon: 0.01),
        );
      }
    });

    testWidgets('More holds Alerts, Categories, Export, the guide and the '
        'settings', (tester) async {
      await calendar.pump(tester);
      await calendar.click(tester, calendar.byId(SemanticsIds.calendarMore));
      for (final id in [
        SemanticsIds.calendarAlertsOpen,
        SemanticsIds.calendarMenuCategories,
        SemanticsIds.calendarExport,
        SemanticsIds.calendarGuideOpen,
        SemanticsIds.calendarSettingsOpen,
      ]) {
        expect(calendar.byId(id), findsOneWidget, reason: id);
      }
    });

    testWidgets('a filter puts its count on Filter and a row of chips of 48 '
        'over the grid, whose rows pay for it, and none over the day column', (
      tester,
    ) async {
      await calendar.pump(tester);
      Finder badge(String count) =>
          find.descendant(of: bar, matching: find.text(count));
      expect(badge('0'), findsNothing);
      await calendar.dispatch(
        tester,
        const ChangeCalendarFilters(
          filters: CalendarGridFilters(timing: CalendarEventTiming.timed),
        ),
      );
      expect(badge('1'), findsOneWidget);
      expect(
        tester.getRect(find.byType(CalendarFilterChips)),
        const Rect.fromLTRB(241, 52, 960, 100),
      );
      expect(
        tester.getSize(calendar.cell(SeatedCalendar.june)).height,
        moreOrLessEquals((680 - 48) / 6, epsilon: 0.01),
      );
      expect(tester.getSize(panel).height, 747);
      expect(calendar.inCell(SeatedCalendar.two, 'Leg day'), findsOneWidget);
      expect(calendar.inCell(SeatedCalendar.two, 'Checkup'), findsNothing);
    });
  });

  group('the header', () {
    testWidgets("stands in the package's place, its arrows named buttons of "
        '28', (tester) async {
      await calendar.pump(tester);
      expect(
        tester
            .widget<TableCalendar<CalendarEvent>>(calendar.table)
            .headerVisible,
        isFalse,
      );
      expect(
        tester.getRect(find.byType(CalendarMonthHeader)),
        const Rect.fromLTRB(241, 52, 960, 96),
      );
      for (final (arrow, tooltip) in [
        (calendar.previous, en.previous),
        (calendar.next, en.next),
      ]) {
        final data = semantics(tester, arrow);
        expect(tester.getSize(arrow), const Size(28, 28));
        expect(data.flagsCollection.isButton, isTrue);
        expect(data.hasAction(SemanticsAction.tap), isTrue);
        expect(data.tooltip, tooltip);
      }
    });

    testWidgets('its month opens Pick a date below it, which Escape closes', (
      tester,
    ) async {
      await calendar.pump(tester);
      final title = calendar.byId(SemanticsIds.calendarMonthTitle);
      expect(semantics(tester, title).tooltip, en.monthYearPickerTitle);
      await calendar.click(tester, title);
      final picker = find.byType(MonthYearPickerSheet);
      expect(
        find.descendant(of: calendar.popover, matching: picker),
        findsOneWidget,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await calendar.settle(tester);
      expect(picker, findsNothing);
      expect(calendar.selected, SeatedCalendar.june);
    });

    testWidgets('Today selects today and turns the grid to it', (tester) async {
      await calendar.pump(tester);
      final today = calendar.byId(SemanticsIds.calendarToday);
      expect(semantics(tester, today).tooltip, en.goToToday);
      expect(tester.getSize(today).height, 28);
      await calendar.click(tester, today);
      final now = DateTime.now();
      expect(calendar.selected, DateTime.utc(now.year, now.month, now.day));
      expect(isSameDay(calendar.state.focusedDay, now), isTrue);
      expect(calendar.cell(calendar.selected), findsOneWidget);
    });

    for (final (format, next) in [
      (month, DateTime.utc(2025, 7)),
      (twoWeeks, DateTime.utc(2025, 7, 2)),
      (week, DateTime.utc(2025, 6, 25)),
    ]) {
      testWidgets('its arrows turn a page of ${format.name} and leave the '
          'selected day', (tester) async {
        await calendar.pump(tester, format: format);
        await calendar.click(tester, calendar.next);
        expect(calendar.state.focusedDay, next);
        expect(calendar.selected, SeatedCalendar.june);
        await calendar.click(tester, calendar.previous);
        expect(calendar.cell(SeatedCalendar.june), findsOneWidget);
        expect(calendar.selected, SeatedCalendar.june);
      });
    }
  });

  group('the pointer', () {
    testWidgets('a click selects a day at once and the panel shows it', (
      tester,
    ) async {
      await calendar.pump(tester);
      expect(row('leg'), findsOneWidget);
      await calendar.click(tester, calendar.cell(SeatedCalendar.one));
      expect(calendar.selected, SeatedCalendar.one);
      expect(row('dentist'), findsOneWidget);
      expect(row('leg'), findsNothing);
    });

    testWidgets('a click on the selected day changes nothing', (tester) async {
      await calendar.pump(tester);
      final one = calendar.cell(SeatedCalendar.one);
      await calendar.click(tester, one);
      final before = calendar.state;
      await calendar.click(tester, one);
      expect(calendar.state, before);
      expect(calendar.panel, findsNothing);
    });

    testWidgets('a click on a day of the next month selects it and turns the '
        'page to it', (tester) async {
      await calendar.pump(tester);
      final outside = DateTime.utc(2025, 7, 2);
      await calendar.click(tester, calendar.cell(outside));
      expect(calendar.selected, outside);
      expect(calendar.state.focusedDay, outside);
      expect(calendar.cell(SeatedCalendar.june), findsNothing);
      expect(calendar.cell(DateTime.utc(2025, 7, 18)), findsOneWidget);
    });

    testWidgets('holding the mouse on a day selects it and opens nothing', (
      tester,
    ) async {
      await calendar.pump(tester);
      final gesture = await tester.startGesture(
        tester.getCenter(calendar.cell(SeatedCalendar.one)),
        kind: PointerDeviceKind.mouse,
      );
      await calendar.frame(tester, const Duration(milliseconds: 600));
      await gesture.up();
      await calendar.settle(tester);
      expect(find.byType(EventTemplatePickerSheet), findsNothing);
      expect(calendar.panel, findsNothing);
      expect(calendar.selected, SeatedCalendar.one);
    });

    /// Drags over the grid's first shown week, by hand or on the trackpad.
    Future<void> drag(
      WidgetTester tester,
      PointerDeviceKind kind,
      Offset by,
    ) async {
      final from = tester.getCenter(calendar.cell(SeatedCalendar.june));
      if (kind == PointerDeviceKind.trackpad) {
        final gesture = await tester.createGesture(kind: kind);
        await gesture.panZoomStart(from);
        for (var i = 1; i <= 10; i++) {
          await gesture.panZoomUpdate(from, pan: by * (i / 10));
          await calendar.frame(tester);
        }
        await gesture.panZoomEnd();
      } else {
        final gesture = await tester.startGesture(from, kind: kind);
        for (var i = 0; i < 10; i++) {
          await gesture.moveBy(by / 10);
          await calendar.frame(tester);
        }
        await gesture.up();
      }
      await calendar.settle(tester);
    }

    for (final kind in [
      PointerDeviceKind.touch,
      PointerDeviceKind.mouse,
      PointerDeviceKind.trackpad,
    ]) {
      for (final (name, by) in [
        ('up', const Offset(0, -120)),
        ('down', const Offset(0, 120)),
      ]) {
        testWidgets('a drag $name by ${kind.name} changes nothing', (
          tester,
        ) async {
          await calendar.pump(tester, format: twoWeeks);
          final before = calendar.state;
          await drag(tester, kind, by);
          expect(calendar.state, before);
        });
      }

      for (final (name, by, page) in [
        ('left', const Offset(-600, 0), DateTime.utc(2025, 7, 2)),
        ('right', const Offset(600, 0), DateTime.utc(2025, 6, 4)),
      ]) {
        final turns = kind != PointerDeviceKind.mouse;
        testWidgets('a drag to the $name by ${kind.name} '
            '${turns ? 'turns the page' : 'does nothing'}', (tester) async {
          await calendar.pump(tester, format: twoWeeks);
          await drag(tester, kind, by);
          expect(calendar.state.format, twoWeeks);
          expect(calendar.state.focusedDay, turns ? page : SeatedCalendar.june);
          expect(calendar.selected, SeatedCalendar.june);
        });
      }
    }

    for (final (name, by, turns) in [
      ('down', const Offset(0, 120), false),
      ('up', const Offset(0, -120), false),
      ('a little sideways', const Offset(300, 0), false),
      ('far sideways', const Offset(900, 0), true),
    ]) {
      testWidgets('a wheel rolled $name ${turns ? 'turns' : 'leaves'} the '
          'month', (tester) async {
        await calendar.pump(tester);
        final wheel = TestPointer(1, PointerDeviceKind.mouse);
        wheel.hover(tester.getCenter(calendar.cell(SeatedCalendar.june)));
        await tester.sendEventToBinding(wheel.scroll(by));
        await calendar.settle(tester);
        expect(calendar.state.format, month);
        expect(
          calendar.state.focusedDay,
          turns ? DateTime.utc(2025, 7) : SeatedCalendar.june,
        );
      });
    }
  });

  group('the keys', () {
    // Not on to the grid: → never takes the keys out of the sidebar.
    testWidgets('the arrow keys of a page just opened move the focus in the '
        'sidebar, not the selected day', (tester) async {
      await calendar.pump(tester);
      final stops = <String>[];
      for (final key in [
        LogicalKeyboardKey.arrowRight,
        LogicalKeyboardKey.arrowDown,
        LogicalKeyboardKey.arrowRight,
      ]) {
        await tester.sendKeyEvent(key);
        await calendar.settle(tester);
        stops.add(stop());
        expect(calendar.selected, SeatedCalendar.june);
        expect(calendar.state.focusedDay, SeatedCalendar.june);
      }
      expect(stops, [
        SemanticsIds.sidebarCalendar,
        SemanticsIds.sidebarCalendarOverview,
        SemanticsIds.sidebarCalendarOverview,
      ]);
    });

    testWidgets('a click on a day hands the grid the keys', (tester) async {
      await calendar.pump(tester);
      expect(calendar.gridHasKeys, isFalse);
      await calendar.click(tester, calendar.cell(SeatedCalendar.one));
      expect(calendar.gridHasKeys, isTrue);
    });

    testWidgets('Tab goes through the sidebar, the bar, the header, the grid '
        'as one stop and the panel', (tester) async {
      await calendar.pump(tester);
      final stops = await tabStops(tester);
      expect(
        stops.skipWhile((name) => name != SemanticsIds.calendarFormatMonth),
        [
          SemanticsIds.calendarFormatMonth,
          SemanticsIds.calendarFormatTwoWeeks,
          SemanticsIds.calendarFormatWeek,
          SemanticsIds.calendarSavedFiltersOpen,
          SemanticsIds.calendarFilterOpen,
          SemanticsIds.calendarMore,
          SemanticsIds.calendarAddEvent,
          SemanticsIds.calendarDayColumnToggle,
          SemanticsIds.calendarMonthTitle,
          SemanticsIds.calendarPrevious,
          SemanticsIds.calendarToday,
          SemanticsIds.calendarNext,
          'the grid',
          for (final mode in CalendarPanelMode.values)
            SemanticsIds.panelMode(mode.name),
          SemanticsIds.eventRow('checkup'),
          SemanticsIds.eventRow('leg'),
        ],
      );
    });
  });

  group("an event's details", () {
    testWidgets("open from the day panel's card as a popover before it, and "
        'not as a panel', (tester) async {
      await calendar.pump(tester);
      await calendar.click(tester, row('leg'));
      expect(
        find.descendant(of: calendar.popover, matching: calendar.details),
        findsOneWidget,
      );
      expect(calendar.panel, findsNothing);
      final surface = tester.getRect(calendar.popover);
      final card = tester.getRect(row('leg'));
      expect(surface.right, card.left - ShellMetrics.popoverGap);
      expect(surface.top, card.top - ShellMetrics.popoverAnchorLift);
      expect(surface.width, ShellMetrics.popoverWidth);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await calendar.settle(tester);
      expect(calendar.details, findsNothing);
      expect(calendar.selected, SeatedCalendar.june);
    });

    testWidgets('a click on another card, or on a day, only closes them', (
      tester,
    ) async {
      await calendar.pump(tester);
      for (final beside in [
        row('checkup'),
        calendar.cell(SeatedCalendar.june.subtract(const Duration(days: 2))),
      ]) {
        await calendar.click(tester, row('leg'));
        expect(calendar.details, findsOneWidget);
        final at = tester.getRect(beside).centerLeft + const Offset(24, 0);
        expect(tester.getRect(calendar.popover).contains(at), isFalse);
        await calendar.clickAt(tester, at);
        expect(calendar.details, findsNothing);
        expect(calendar.selected, SeatedCalendar.june);
      }
    });

    testWidgets('two clicks in one frame open one of them', (tester) async {
      await calendar.pump(tester);
      await tester.tap(row('leg'), kind: PointerDeviceKind.mouse);
      await tester.tap(
        row('checkup'),
        kind: PointerDeviceKind.mouse,
        warnIfMissed: false,
      );
      await calendar.settle(tester);
      expect(calendar.details, findsOneWidget);
      expect(
        find.descendant(of: calendar.details, matching: find.text('Leg day')),
        findsOneWidget,
      );
    });

    testWidgets('Edit puts the form in their place, and leaving it brings '
        'them back', (tester) async {
      await calendar.pump(tester);
      await calendar.click(tester, row('leg'));
      await calendar.click(tester, calendar.byId(SemanticsIds.eventDetailEdit));
      expect(calendar.details, findsNothing);
      expect(
        find.descendant(of: calendar.panel, matching: editor),
        findsOneWidget,
      );
      expect(calendar.panel, findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await calendar.settle(tester);
      expect(editor, findsNothing);
      expect(calendar.details, findsOneWidget);
    });

    testWidgets('a message beside them stands in the middle of the content '
        'area', (tester) async {
      bindAlertDelivery(canDeliver: true);
      final now = DateTime.now();
      final tomorrow = SeatedCalendar.legDay.copyWith(
        id: 'tomorrow',
        startDate: DateTime.utc(now.year, now.month, now.day + 1),
      );
      await calendar.pump(tester, day: tomorrow.startDate);
      await calendar.dispatch(tester, CreateCalendarEvent(event: tomorrow));
      await calendar.click(tester, row('tomorrow'));
      await calendar.click(tester, calendar.byId(SemanticsIds.eventDetailEdit));
      Navigator.of(tester.element(editor)).pop(
        EventEditorSaved(
          tomorrow,
          alerts: const [EventAlert(id: 'a1', eventId: 'tomorrow')],
        ),
      );
      final countdown = find.textContaining(RegExp(r'^Reminder in \d'));
      await calendar.waitFor(tester, () => countdown.evaluate().isNotEmpty);
      await calendar.settle(tester);

      expect(calendar.details, findsOneWidget);
      expect(countdown.hitTestable(), findsOneWidget);
      final message = tester.getRect(
        find.ancestor(of: countdown, matching: find.byType(Material)).first,
      );
      expect(message.center.dx, moreOrLessEquals((241 + 1280) / 2, epsilon: 1));
      expect(calendar.popover, findsOneWidget);
    });
  });

  group('coming back', () {
    testWidgets('after another section the day, the format, the filters and '
        "the panel's mode are kept", (tester) async {
      await calendar.pump(tester);
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(SeatedCalendar.one),
      );
      await calendar.dispatch(
        tester,
        const ChangeCalendarFormat(format: twoWeeks),
      );
      await calendar.dispatch(
        tester,
        const ChangeCalendarFilters(
          filters: CalendarGridFilters(timing: CalendarEventTiming.timed),
        ),
      );
      await calendar.click(
        tester,
        calendar.byId(SemanticsIds.panelMode(CalendarPanelMode.timeline.name)),
      );

      unawaited(calendar.shell.open(allNotesPlace));
      await calendar.settle(tester);
      expect(calendar.page, findsNothing);
      await calendar.openCalendar(tester);

      expect(calendar.selected, SeatedCalendar.one);
      expect(calendar.state.format, twoWeeks);
      expect(find.byType(CalendarFilterChips), findsOneWidget);
      expect(
        tester.widget<PanelModeBar>(modeBar).mode,
        CalendarPanelMode.timeline,
      );
    });

    testWidgets('after another section the agenda starts from its top: the '
        'page is built anew', (tester) async {
      await pumpAgenda(tester);
      expect(agenda(tester).maxScrollExtent, greaterThan(200));
      agenda(tester).jumpTo(200);
      await calendar.settle(tester);

      unawaited(calendar.shell.open(allNotesPlace));
      await calendar.settle(tester);
      await calendar.openCalendar(tester);
      expect(agenda(tester).pixels, 0);
    });

    testWidgets('an agenda that starts on the selected day starts there '
        'again', (tester) async {
      await calendar.real(tester, () async {
        await calendar.settings.setCalendarPanelMode(
          CalendarPanelMode.upcoming,
        );
        await calendar.settings.saveUpcomingAgendaFilters(
          const UpcomingAgendaFilters(followSelectedDay: true),
        );
      });
      await calendar.pump(tester);
      await calendar.click(tester, calendar.cell(SeatedCalendar.one));
      unawaited(calendar.shell.open(allNotesPlace));
      await calendar.settle(tester);
      await calendar.openCalendar(tester);
      expect(
        tester
            .widget<UpcomingAgendaView>(find.byType(UpcomingAgendaView))
            .anchorDay,
        SeatedCalendar.one,
      );
    });

    /// The most bars a day may draw, which the page reads with its settings.
    int most(WidgetTester tester) => tester
        .widget<CalendarDayBars>(calendar.bars(SeatedCalendar.six))
        .maxBars;

    testWidgets('from a page over the window it reads its settings again', (
      tester,
    ) async {
      await calendar.pump(tester, surface: small);
      expect(most(tester), 3);
      unawaited(
        calendar.shell.navigator.push(
          MaterialPageRoute<void>(builder: (_) => const StubPage('over')),
        ),
      );
      await calendar.settle(tester);
      await calendar.real(
        tester,
        () => calendar.settings.setCalendarMaxDayBars(1),
      );
      calendar.shell.navigator.pop();
      await calendar.settle(tester);
      expect(most(tester), 1);
      expect(calendar.selected, SeatedCalendar.june);
    });

    testWidgets('from a page over it in its column it reads its settings '
        'again', (tester) async {
      await calendar.pump(tester, surface: small);
      final entry = calendar.shell.cover(const StubPage('over'));
      await calendar.settle(tester);
      expect(calendar.page.hitTestable(), findsNothing);
      await calendar.real(
        tester,
        () => calendar.settings.setCalendarMaxDayBars(1),
      );
      ColumnSeat(calendar.shell.controller, ShellColumn.detail, entry).leave();
      await calendar.settle(tester);
      expect(most(tester), 1);
    });

    /// Puts the calendar out of sight each way there is, and answers what
    /// brings it back.
    final ways = <String, Future<void> Function() Function(WidgetTester)>{
      'a page over the window': (tester) {
        unawaited(
          calendar.shell.navigator.push(
            MaterialPageRoute<void>(builder: (_) => const StubPage('over')),
          ),
        );
        return () async => calendar.shell.navigator.pop();
      },
      'a page over it in its column': (tester) {
        final entry = calendar.shell.cover(const StubPage('over'));
        return () async => ColumnSeat(
          calendar.shell.controller,
          ShellColumn.detail,
          entry,
        ).leave();
      },
      'another section': (tester) {
        unawaited(calendar.shell.open(allNotesPlace));
        return () => calendar.openCalendar(tester);
      },
    };
    for (final MapEntry(key: name, value: leave) in ways.entries) {
      testWidgets('from $name it loads the events a restore put in the place '
          'of its own', (tester) async {
        await calendar.pump(tester);
        expect(row('leg'), findsOneWidget);
        final back = leave(tester);
        await calendar.settle(tester);
        await calendar.real(tester, () async {
          final service = await CalendarEventService.getInstance();
          final [event] = [
            for (final event in await service.exportData())
              if (event['id'] == 'leg') event,
          ];
          await service.importData([
            {...event, 'id': 'restored'},
          ]);
        });
        await calendar.waitFor(tester, () => calendar.bloc.isStale);

        await back();
        await calendar.waitFor(
          tester,
          () => row('restored').evaluate().isNotEmpty,
        );
        expect(calendar.bloc.isStale, isFalse);
        expect(row('leg'), findsNothing);
      });

      testWidgets('from $name it turns to the date a linked page moved to, and '
          'keeps its day', (tester) async {
        await calendar.real(
          tester,
          () => calendar.settings.setCalendarViewLinks(
            CalendarViewLinks.of([
              CalendarViewLink(
                CalendarViewPage.calendar,
                CalendarViewPage.overview,
                period: true,
              ),
            ]),
          ),
        );
        await calendar.pump(tester);
        final back = leave(tester);
        await calendar.settle(tester);
        LinkedDateFollower(
          CalendarViewPage.overview,
        ).picked(DateTime.utc(2024, 5, 20));
        await calendar.settle(tester);
        expect(
          isSameDay(calendar.state.focusedDay, SeatedCalendar.june),
          isTrue,
        );

        await back();
        await calendar.settle(tester);
        final shown = calendar.state.focusedDay;
        expect((shown.year, shown.month), (2024, 5));
        expect(calendar.selected, SeatedCalendar.june);
      });
    }

    testWidgets('today: from a popover over it, it does not', (tester) async {
      await calendar.pump(tester, surface: small);
      await calendar.click(tester, row('leg'));
      await calendar.real(
        tester,
        () => calendar.settings.setCalendarMaxDayBars(1),
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await calendar.settle(tester);
      expect(calendar.details, findsNothing);
      expect(most(tester), 3);
    });

    testWidgets('after a relaunch the filters and the mode are kept, and the '
        'day and the format are today and Month', (tester) async {
      await calendar.real(tester, () async {
        await calendar.settings.saveLastLocationStack([calendarPlace]);
        await calendar.settings.setCalendarPanelMode(
          CalendarPanelMode.timeline,
        );
        await calendar.settings.setCalendarGridFilters(
          const CalendarGridFilters(timing: CalendarEventTiming.timed),
        );
      });
      await calendar.relaunch(tester);
      GetIt.I.registerSingleton<NavigationHistoryService>(
        calendar.shell.history,
      );
      addTearDown(() => GetIt.I.unregister<NavigationHistoryService>());
      await calendar.pumpShell(tester);
      await calendar.real(tester, AppNavigator.restoreLastLocation);
      await calendar.waitForGrid(tester);
      await calendar.settle(tester);

      expect(calendar.shell.controller.section, calendarPlace);
      expect(isSameDay(calendar.selected, DateTime.now()), isTrue);
      expect(calendar.state.format, month);
      expect(calendar.state.filters.activeCount, 1);
      expect(
        tester.widget<PanelModeBar>(modeBar).mode,
        CalendarPanelMode.timeline,
      );
    });
  });

  group('an event opened from another page', () {
    testWidgets('from Alerts lands on its day, the details open over the '
        "calendar in Alerts' place", (tester) async {
      await calendar.pumpShell(tester);
      unawaited(
        calendar.shell.open(
          alertsPlace,
          page: AlertsPage.forTesting(
            loadEntries: () async => [
              AlertHubEntry(
                event: SeatedCalendar.dentist,
                alert: const EventAlert(id: 'a1', eventId: 'dentist'),
                day: SeatedCalendar.one,
                fireAt: DateTime(2025, 6, 11, 8, 45),
              ),
            ],
          ),
        ),
      );
      await calendar.settle(tester);
      await calendar.click(tester, find.text('Dentist'));
      await calendar.settle(tester);

      expect(calendar.shell.controller.section, calendarPlace);
      expect(find.byType(AlertsPage), findsNothing);
      expect(calendar.selected, SeatedCalendar.one);
      expect(
        find.descendant(of: calendar.panel, matching: calendar.details),
        findsOneWidget,
      );
    });

    testWidgets('lands on its day in a calendar that was left behind', (
      tester,
    ) async {
      await calendar.pump(tester);
      unawaited(calendar.shell.open(alertsPlace));
      await calendar.settle(tester);
      expect(calendar.page, findsNothing);
      unawaited(
        AppNavigator.toCalendarOccurrence(
          day: SeatedCalendar.one,
          eventId: 'dentist',
        ),
      );
      await calendar.settle(tester);
      expect(calendar.shell.controller.path, [calendarPlace]);
      expect(calendar.selected, SeatedCalendar.one);
      expect(
        find.descendant(of: calendar.panel, matching: calendar.details),
        findsOneWidget,
      );
    });

    testWidgets('with the calendar shown, turns it to the day and opens the '
        'details', (tester) async {
      await calendar.pump(tester);
      unawaited(
        AppNavigator.toCalendarOccurrence(
          day: SeatedCalendar.may,
          eventId: 'dentist',
        ),
      );
      await calendar.settle(tester);
      expect(calendar.page, findsOneWidget);
      expect(calendar.selected, SeatedCalendar.may);
      expect(calendar.cell(SeatedCalendar.may), findsOneWidget);
      expect(
        find.descendant(of: calendar.panel, matching: calendar.details),
        findsOneWidget,
      );
      expect(AppNavigator.pendingCalendarOccurrence.value, isNull);
    });

    for (final surface in [SeatedCalendar.wide, SeatedCalendar.small]) {
      testWidgets('clicked in another section, opens over that one at '
          '${surface.width.toInt()}, serves the next click, and leads back', (
        tester,
      ) async {
        const report = NavDestination(NavDestinationKind.calendarReport);
        await calendar.pumpShell(tester, surface: surface);
        unawaited(calendar.shell.open(report));
        await calendar.settle(tester);
        Future<void> click(DateTime day, String id) async {
          unawaited(
            AppNavigator.toCalendarOccurrence(
              day: day,
              eventId: id,
              from: ShellColumn.detail,
            ),
          );
          await calendar.waitForGrid(tester);
          await calendar.settle(tester);
        }

        await click(SeatedCalendar.one, 'dentist');
        expect(calendar.shell.controller.section, report);
        expect(calendar.shell.history.stack, [report]);
        expect(find.text('page calendarReport'), findsNothing);
        expect(calendar.selected, SeatedCalendar.one);
        expect(calendar.details, findsOneWidget);
        final page = tester.element(calendar.page);

        await click(SeatedCalendar.two, 'leg');
        expect(tester.element(calendar.page), same(page));
        expect(calendar.selected, SeatedCalendar.two);
        expect(calendar.details, findsOneWidget);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await calendar.settle(tester);
        expect(calendar.details, findsNothing);
        expect(await AppNavigator.goBack(), isTrue);
        await calendar.settle(tester);
        expect(calendar.page, findsNothing);
        expect(find.text('page calendarReport'), findsOneWidget);
        expect(AppNavigator.routeObserver.pageRoutes, hasLength(1));
      });
    }

    testWidgets('with a page over the calendar that may go, takes it away', (
      tester,
    ) async {
      await calendar.pump(tester);
      calendar.shell.cover(const StubPage('over'));
      await calendar.settle(tester);
      unawaited(
        AppNavigator.toCalendarOccurrence(
          day: SeatedCalendar.one,
          eventId: 'dentist',
        ),
      );
      await calendar.settle(tester);
      expect(find.text('page over'), findsNothing);
      expect(calendar.selected, SeatedCalendar.one);
      expect(calendar.details, findsOneWidget);
    });

    /// Shows [_Unsaved] over the calendar, with a page of its own over it, or as
    /// a section of its own.
    Future<_UnsavedState> showUnsaved(
      WidgetTester tester, {
      required bool isOver,
    }) async {
      if (isOver) {
        await calendar.pump(tester);
        calendar.shell.cover(const _Unsaved());
        await calendar.settle(tester);
        calendar.shell.cover(const StubPage('over'));
      } else {
        await calendar.pumpShell(tester);
        unawaited(calendar.shell.open(alertsPlace, page: const _Unsaved()));
      }
      await calendar.settle(tester);
      return tester.state(find.byType(_Unsaved, skipOffstage: false));
    }

    /// Goes from [page], which was kept and now has nothing to lose, to the
    /// calendar, which nothing that was asked for in between is to reach.
    Future<void> goToCalendar(
      WidgetTester tester,
      _UnsavedState page, {
      required bool isOver,
    }) async {
      page.isClean = true;
      if (isOver) {
        calendar.shell.controller.leaveToFirst(ShellColumn.detail);
        await calendar.settle(tester);
      } else {
        await calendar.openCalendar(tester);
      }
      expect(page.mounted, isFalse);
      expect(calendar.page, findsOneWidget);
      expect(calendar.selected, SeatedCalendar.june);
      expect(calendar.panel, findsNothing);
    }

    for (final (name, go, arrived) in [
      (
        'an occurrence',
        () => AppNavigator.toCalendarOccurrence(
          day: SeatedCalendar.one,
          eventId: 'dentist',
        ),
        calendar.details,
      ),
      (
        'the quick alarm',
        AppNavigator.toCalendarQuickAlarm,
        find.byType(QuickAlarmSheet),
      ),
    ]) {
      Future<_UnsavedState> askPast(
        WidgetTester tester, {
        required bool isOver,
      }) async {
        final page = await showUnsaved(tester, isOver: isOver);
        unawaited(go());
        await calendar.settle(tester);
        expect(page.asked, 1);
        expect(arrived, findsNothing);
        expect(calendar.selected, SeatedCalendar.june);
        return page;
      }

      for (final (where, isOver) in [
        ('over the calendar', true),
        ('in its place', false),
      ]) {
        testWidgets('with unsaved input $where $name waits, and arrives when '
            'the page may go', (tester) async {
          final page = await askPast(tester, isOver: isOver);
          page.answer(mayGo: true);
          await calendar.settle(tester);
          expect(page.mounted, isFalse);
          expect(calendar.shell.controller.path, [calendarPlace]);
          expect(arrived, findsOneWidget);
          expect(
            find.descendant(of: calendar.panel, matching: arrived),
            findsOneWidget,
          );
        });

        testWidgets('with unsaved input $where that is kept $name is dropped '
            'for good', (tester) async {
          final page = await askPast(tester, isOver: isOver);
          page.answer(mayGo: false);
          await calendar.settle(tester);
          expect(page.mounted, isTrue);
          expect(arrived, findsNothing);

          await goToCalendar(tester, page, isOver: isOver);
          expect(arrived, findsNothing);
        });
      }
    }

    /// Asks for [event] as a notification of its day does.
    Future<void> askFor(WidgetTester tester, CalendarEvent event) async {
      unawaited(
        AppNavigator.toCalendarOccurrence(
          day: event.startDate,
          eventId: event.id,
        ),
      );
      await calendar.settle(tester);
    }

    String shown(WidgetTester tester) =>
        tester.widget<EventDetailSheet>(calendar.details).event.id;

    for (final (where, isOver) in [
      ('over the calendar', true),
      ('in its place', false),
    ]) {
      testWidgets('of two events asked for past a page $where, the second '
          'under its question, the newest arrives', (tester) async {
        final page = await showUnsaved(tester, isOver: isOver);
        await askFor(tester, SeatedCalendar.legDay);
        expect(find.text('leave it?'), findsOneWidget);
        await askFor(tester, SeatedCalendar.dentist);
        expect(find.text('leave it?'), findsOneWidget);
        expect(calendar.details, findsNothing);

        page.answer(mayGo: true);
        await calendar.settle(tester);
        expect(page.asked, 1);
        expect(page.mounted, isFalse);
        expect(calendar.shell.controller.path, [calendarPlace]);
        expect(calendar.selected, SeatedCalendar.one);
        expect(shown(tester), 'dentist');
      });

      for (final mayGo in [true, false]) {
        testWidgets('the quick alarm asked for under the question of a page '
            '$where, for which an event waits, '
            '${mayGo ? 'arrives in place of that' : 'is dropped with that '
                      'where the page is kept'}', (tester) async {
          final page = await showUnsaved(tester, isOver: isOver);
          await askFor(tester, SeatedCalendar.dentist);
          unawaited(AppNavigator.toCalendarQuickAlarm());
          await calendar.settle(tester);
          expect(find.text('leave it?'), findsOneWidget);

          page.answer(mayGo: mayGo);
          await calendar.settle(tester);
          expect(page.asked, 1);
          expect(page.mounted, !mayGo);
          if (!mayGo) await goToCalendar(tester, page, isOver: isOver);
          expect(calendar.shell.controller.path, [calendarPlace]);
          expect(
            find.byType(QuickAlarmSheet),
            mayGo ? findsOneWidget : findsNothing,
          );
          expect(calendar.details, findsNothing);
        });
      }
    }

    group('while the details of another are open', () {
      testWidgets('beside their card, takes their place', (tester) async {
        await calendar.pump(tester);
        await calendar.click(
          tester,
          calendar.byId(SemanticsIds.eventRow('leg')),
        );
        expect(calendar.popover, findsOneWidget);
        await askFor(tester, SeatedCalendar.dentist);
        expect(calendar.popover, findsNothing);
        expect(calendar.selected, SeatedCalendar.one);
        expect(calendar.panel, findsOneWidget);
        expect(shown(tester), 'dentist');
      });

      testWidgets('in a panel, takes their place, and a day alone closes '
          'them', (tester) async {
        await calendar.pump(tester);
        await askFor(tester, SeatedCalendar.legDay);
        expect(shown(tester), 'leg');
        await askFor(tester, SeatedCalendar.dentist);
        expect(calendar.panel, findsOneWidget);
        expect(shown(tester), 'dentist');

        unawaited(
          AppNavigator.toCalendarOccurrence(
            day: SeatedCalendar.may,
            eventId: null,
          ),
        );
        await calendar.settle(tester);
        expect(calendar.selected, SeatedCalendar.may);
        expect(calendar.details, findsNothing);
        expect(calendar.panel, findsNothing);
      });

      testWidgets('with their form over them, leaves that as it is', (
        tester,
      ) async {
        await calendar.pump(tester);
        await calendar.click(
          tester,
          calendar.byId(SemanticsIds.eventRow('leg')),
        );
        await calendar.click(
          tester,
          calendar.byId(SemanticsIds.eventDetailEdit),
        );
        final form = tester.state(find.byType(EventEditorSheet));
        await askFor(tester, SeatedCalendar.dentist);
        expect(tester.state(find.byType(EventEditorSheet)), same(form));
        expect(calendar.details, findsNothing);

        // Which leads back to them, as ever.
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await calendar.settle(tester);
        expect(shown(tester), 'leg');
      });

      testWidgets('or none are, the newer of two asked for in one frame '
          'arrives alone', (tester) async {
        await calendar.pump(tester);
        for (final day in [SeatedCalendar.june, SeatedCalendar.one]) {
          for (final event in [SeatedCalendar.legDay, SeatedCalendar.dentist]) {
            unawaited(
              AppNavigator.toCalendarOccurrence(
                day: event.startDate,
                eventId: event.id,
              ),
            );
          }
          expect(calendar.selected, day);
          await calendar.settle(tester);
          expect(calendar.selected, SeatedCalendar.one);
          expect(shown(tester), 'dentist');
        }
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await calendar.settle(tester);
        expect(calendar.details, findsNothing);
      });
    });

    group('while an event of the day is about to show', () {
      final item = find.byWidgetPredicate((widget) => widget is PopupMenuItem);
      final theirs = find.byType(SharedEventSheet);

      testWidgets('its menu, takes the place of that', (tester) async {
        await calendar.pump(tester);
        await calendar.click(tester, row('leg'), buttons: kSecondaryButton);
        expect(item, findsWidgets);
        await askFor(tester, SeatedCalendar.dentist);
        expect(item, findsNothing);
        expect(calendar.selected, SeatedCalendar.one);
        expect(shown(tester), 'dentist');
      });

      for (final (whose, at) in [
        (
          'the day',
          (WidgetTester tester) => calendar.beside(tester, SeatedCalendar.june),
        ),
        (
          'the add button',
          (WidgetTester tester) => tester.getCenter(calendar.add),
        ),
      ]) {
        testWidgets('the menu of $whose, takes the place of that', (
          tester,
        ) async {
          await calendar.pump(tester);
          await calendar.clickAt(tester, at(tester), buttons: kSecondaryButton);
          expect(item, findsWidgets);
          await askFor(tester, SeatedCalendar.dentist);
          expect(item, findsNothing);
          expect(calendar.selected, SeatedCalendar.one);
          expect(shown(tester), 'dentist');
        });
      }

      for (final (what, buttons) in [
        ('its details', kPrimaryButton),
        ('its menu', kSecondaryButton),
      ]) {
        testWidgets("a partner's, $what, which are read up on first, never "
            'come', (tester) async {
          final note = Completer<NoteMetadata?>();
          GetIt.I.registerSingleton<NoteStorageService>(_HeldNote(note.future));
          addTearDown(() => GetIt.I.unregister<NoteStorageService>());
          await calendar.makePartners(tester, 'leg', noteId: 'theirs');
          await calendar.pump(tester, day: SeatedCalendar.june);

          // The details read the settings, which wait for the store, and the
          // menu the note.
          final settings = Completer<void>();
          unawaited(calendar.db.transaction(() => settings.future));
          await calendar.press(
            tester,
            tester.getCenter(row('leg')),
            buttons: buttons,
          );
          unawaited(
            AppNavigator.toCalendarOccurrence(
              day: SeatedCalendar.one,
              eventId: 'dentist',
            ),
          );
          settings.complete();
          note.complete(null);
          await calendar.settle(tester);
          expect(theirs, findsNothing);
          expect(item, findsNothing);
          expect(calendar.selected, SeatedCalendar.one);
          expect(shown(tester), 'dentist');

          // The next click on it finds the way free.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await calendar.dispatch(
            tester,
            SeatedCalendar.select(SeatedCalendar.june),
          );
          await calendar.click(tester, row('leg'), buttons: buttons);
          expect(buttons == kPrimaryButton ? theirs : item, findsWidgets);
        });
      }
    });

    group('from a page over the window', () {
      Future<void> pushOver(
        WidgetTester tester,
        Widget page, {
        bool isCalendarShown = false,
      }) async {
        if (isCalendarShown) {
          await calendar.pump(tester);
        } else {
          await calendar.pumpShell(tester);
          unawaited(calendar.shell.open(alertsPlace));
        }
        unawaited(calendar.shell.open(overWindowPlace, page: page));
        await calendar.settle(tester);
        calendar.shell.routes.pushed.clear();
      }

      testWidgets('takes the content column, that page and its list gone', (
        tester,
      ) async {
        await pushOver(tester, const StubPage('sharing'));
        unawaited(
          showFormSheet<void>(
            calendar.shell.navigator.context,
            kind: FormSheetKind.subSheet,
            builder: (_) => const Text('events'),
          ),
        );
        await calendar.settle(tester);
        unawaited(
          AppNavigator.toCalendarOccurrenceFromList(
            day: SeatedCalendar.one,
            eventId: 'dentist',
          ),
        );
        await calendar.settle(tester);
        expect(find.text('events'), findsNothing);
        expect(find.text('page sharing'), findsNothing);
        expect(calendar.shell.routes.pushed, isEmpty);
        expect(calendar.shell.controller.path, [calendarPlace]);
        expect(calendar.selected, SeatedCalendar.one);
        expect(
          find.descendant(of: calendar.panel, matching: calendar.details),
          findsOneWidget,
        );
      });

      testWidgets('that asks before it goes has the quick alarm open over it, '
          'and is there after it', (tester) async {
        await pushOver(
          tester,
          const PopScope(canPop: false, child: StubPage('typed')),
          isCalendarShown: true,
        );
        unawaited(AppNavigator.toCalendarQuickAlarm());
        await calendar.settle(tester);
        final sheet = find.descendant(
          of: calendar.panel,
          matching: find.byType(QuickAlarmSheet),
        );
        expect(sheet, findsOneWidget);
        expect(calendar.shell.routes.pushed, isEmpty);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await calendar.settle(tester);
        expect(sheet, findsNothing);
        expect(find.text('page typed'), findsOneWidget);
      });

      for (final isCalendarShown in [false, true]) {
        final where = isCalendarShown ? ' with the calendar beneath it' : '';

        testWidgets('that asks before it goes opens over it$where', (
          tester,
        ) async {
          await pushOver(
            tester,
            const PopScope(canPop: false, child: StubPage('typed')),
            isCalendarShown: isCalendarShown,
          );
          await askFor(tester, SeatedCalendar.dentist);
          expect(shown(tester), 'dentist');
          expect(calendar.shell.routes.pushed, hasLength(1));
          expect(find.text('page typed', skipOffstage: false), findsOneWidget);

          // And the next is served by the one it opened.
          await askFor(tester, SeatedCalendar.legDay);
          expect(shown(tester), 'leg');
          expect(calendar.shell.routes.pushed, hasLength(1));
        });

        testWidgets('that has a sheet open opens over both$where', (
          tester,
        ) async {
          await pushOver(
            tester,
            const StubPage('typed'),
            isCalendarShown: isCalendarShown,
          );
          unawaited(
            showFormSheet<void>(
              tester.element(find.text('page typed')),
              kind: FormSheetKind.form,
              builder: (_) => const Text('a form'),
            ),
          );
          await calendar.settle(tester);
          await askFor(tester, SeatedCalendar.dentist);
          expect(shown(tester), 'dentist');
          expect(calendar.shell.routes.pushed, hasLength(1));
          for (final text in ['page typed', 'a form']) {
            expect(find.text(text, skipOffstage: false), findsOneWidget);
          }
        });
      }
    });
  });
}

/// A store of notes that finds one only when the test says so.
class _HeldNote extends Fake implements NoteStorageService {
  _HeldNote(this.note);

  final Future<NoteMetadata?> note;

  @override
  Future<NoteMetadata?> getNoteMetadata(String noteId) => note;
}

/// A page with input to lose: it asks in a dialog before it goes, which the
/// test answers.
class _Unsaved extends StatefulWidget {
  const _Unsaved();

  @override
  State<_Unsaved> createState() => _UnsavedState();
}

class _UnsavedState extends State<_Unsaved> {
  bool isClean = false;
  int asked = 0;
  late final VoidCallback _release;

  /// Closes the question, with whether the page [mayGo].
  void answer({required bool mayGo}) =>
      Navigator.of(context, rootNavigator: true).pop(mayGo);

  @override
  void initState() {
    super.initState();
    _release = PageSeat.of(context)!.guard(
      isClean: () => isClean,
      ask: (_) async {
        asked++;
        final mayGo = await showDialog<bool>(
          context: context,
          builder: (_) => const AlertDialog(title: Text('leave it?')),
        );
        return isClean = mayGo!;
      },
    );
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => const Scaffold(body: Text('unsaved'));
}
