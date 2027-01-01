@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/fasting_appearance.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/widgets/app_sidebar.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/calendar_title_cell.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/seated_calendar_harness.dart';
import 'support/golden_matrix.dart';

/// The Calendar as the Mac has it: the toolbar over the grid and the day
/// column, cells that name their events where they have the room, bars in the
/// smallest window, and an event's details beside its title.
///
/// The month is one of the past, June 2025: nothing in it is drawn against the
/// clock. Six weeks long, it has days of both its neighbours.
void main() {
  final calendar = SeatedCalendar.register();

  /// Twice a week, the selected day among them. The rail draws it too.
  final swim = CalendarEvent(
    id: 'swim',
    title: 'Swim',
    categoryId: 'mobility',
    startDate: DateTime.utc(2025, 5, 26),
    endDate: DateTime.utc(2025, 7, 4),
    rule: const WeeklyRecurrence(
      weekdays: {DateTime.monday, DateTime.wednesday},
    ),
    time: const EventTime(startMinute: 7 * 60 + 30, durationMinutes: 45),
    tracksPresence: true,
    showInDayRail: true,
  );

  /// What the harness has not: a series the rail draws with a day of it
  /// missed, something on a Sunday and on a neighbour's day, a fast.
  Future<void> addTheRest(WidgetTester tester) async {
    await calendar.real(tester, () async {
      await calendar.settings.setCalendarDayRailStyle(DayRailStyle.line);
      await calendar.settings.setCalendarHighlightWeekends(true);
      await calendar.settings.setFastingTraditions({FastingTradition.orthodox});
    });
    for (final event in [
      swim,
      SeatedCalendar.checkup.copyWith(
        id: 'brunch',
        title: 'Brunch with the neighbours',
        categoryId: 'other',
        startDate: DateTime.utc(2025, 6, 15),
      ),
      SeatedCalendar.legDay.copyWith(
        id: 'concert',
        title: 'Concert',
        categoryId: 'other',
        startDate: DateTime.utc(2025, 7, 5),
      ),
    ]) {
      await calendar.dispatch(tester, CreateCalendarEvent(event: event));
    }
    await calendar.dispatch(
      tester,
      SetOccurrencePresence(
        eventId: swim.id,
        day: SeatedCalendar.one,
        status: PresenceStatus.missed,
      ),
    );
    // A new event takes the grid to its first day.
    await calendar.dispatch(tester, SeatedCalendar.select(SeatedCalendar.june));
  }

  /// Mounts the page for [cell], with what it reported meanwhile.
  Future<List<Object>> pump(WidgetTester tester, GoldenCell cell) async {
    setGoldenSurface(tester, cell);
    await addTheRest(tester);
    return layoutErrorsDuring(() async {
      await tester.pumpWidget(
        calendar.underBlocs(goldenShellApp(cell, calendar.shell)),
      );
      await calendar.frame(tester);
      await calendar.openCalendar(tester);
    });
  }

  for (final cell in macGoldenCells) {
    final hasRoom = cell.size.width >= ShellMetrics.foldWidth;

    testWidgets('calendar page on the Mac, ${cell.label}', (tester) async {
      expect(await pump(tester, cell), isEmpty);
      expect(find.byType(AppSidebar), hasRoom ? findsOneWidget : findsNothing);
      expect(
        find.byType(CalendarTitleCell),
        hasRoom ? findsWidgets : findsNothing,
      );
      expect(
        find.byType(CalendarDayCell),
        hasRoom ? findsNothing : findsWidgets,
      );
      await expectGolden('calendar_page_mac', cell);
    });

    if (!hasRoom) continue;

    testWidgets('an event\'s details beside its title, ${cell.label}', (
      tester,
    ) async {
      final errors = await pump(tester, cell);
      errors.addAll(
        await layoutErrorsDuring(
          () => calendar.click(
            tester,
            calendar.byId(
              SemanticsIds.calendarTitle(
                SeatedCalendar.legDay.id,
                SeatedCalendar.two,
              ),
            ),
          ),
        ),
      );
      expect(errors, isEmpty);
      expect(calendar.popover, findsOneWidget);
      await expectGolden('calendar_popover_mac', cell);
    });
  }
}
