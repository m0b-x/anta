import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/calendar_templates.dart';
import 'package:anta/constants/event_alerts.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/constants/event_skips.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_panel_mode.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/event_template.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/models/share_settings.dart';
import 'package:anta/models/upcoming_agenda_filters.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/event_alert_service.dart';
import 'package:anta/services/event_template_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/sidebar_hidden.dart';
import 'package:anta/utils/second_click.dart';
import 'package:anta/widgets/alert_editor_sheet.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_filter_sheet.dart';
import 'package:anta/widgets/day_timeline_view.dart';
import 'package:anta/widgets/event_description_sheet.dart';
import 'package:anta/widgets/event_detail_sheet.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/quick_alarm_sheet.dart';
import 'package:anta/widgets/shared_event_sheet.dart';
import 'package:anta/widgets/upcoming_agenda_view.dart';

import '../support/fake_alert_delivery.dart';
import 'support/seated_calendar_harness.dart';

/// What a second click and a right click do in the Mac's Calendar
/// (`docs/macos-calendar.md`, C10, C11, C20 to C22, C28 and C30).
void main() {
  final calendar = SeatedCalendar.register();

  const wide = SeatedCalendar.wide;
  const small = SeatedCalendar.small;

  final editor = find.byType(EventEditorSheet);
  final menu = find.byWidgetPredicate((widget) => widget is PopupMenuItem);

  EventEditorSheet form(WidgetTester tester) =>
      tester.widget<EventEditorSheet>(editor);

  Finder title(String id, DateTime day) =>
      calendar.byId(SemanticsIds.calendarTitle(id, day));

  Finder card(String id) => calendar.byId(SemanticsIds.eventRow(id));

  Future<void> rightClickAt(WidgetTester tester, Offset at) =>
      calendar.clickAt(tester, at, buttons: kSecondaryButton);

  Future<void> rightClick(WidgetTester tester, Finder target) =>
      rightClickAt(tester, tester.getCenter(target));

  /// The open menu, line by line.
  List<String> lines(WidgetTester tester) => [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: menu, matching: find.byType(Text)),
    ))
      text.data!,
  ];

  Future<void> escape(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await calendar.settle(tester);
  }

  Future<void> pick(WidgetTester tester, String id) =>
      calendar.click(tester, calendar.byId(id));

  Future<void> pickOffer(WidgetTester tester, EventOffer offer) =>
      pick(tester, SemanticsIds.calendarEventMenu(offer.name));

  CalendarEvent held(String id) =>
      calendar.state.allEvents.firstWhere((event) => event.id == id);

  /// Makes [event] and shows [day] with June in the grid.
  Future<void> add(
    WidgetTester tester,
    CalendarEvent event,
    DateTime day,
  ) async {
    await calendar.dispatch(tester, CreateCalendarEvent(event: event));
    await calendar.dispatch(tester, SeatedCalendar.select(day));
  }

  /// Makes a template of each of [names], and no other until the case ends.
  Future<void> makeTemplates(WidgetTester tester, List<String> names) async {
    await calendar.real(tester, () async {
      final templates = await EventTemplateService.getInstance();
      for (final name in names) {
        await templates.create(
          EventTemplate(id: '', name: name, categoryId: 'gym'),
        );
      }
    });
    addTearDown(() async {
      final templates = await EventTemplateService.getInstance();
      for (final made in [...CalendarTemplates.all]) {
        await templates.deleteTemplate(made.id);
      }
    });
  }

  for (final size in [wide, small]) {
    final at = '${size.width.toInt()} x ${size.height.toInt()}';

    group('at $at a second click', () {
      testWidgets('on a day adds an event there, and the first has selected '
          'it', (tester) async {
        await calendar.pump(tester, surface: size);
        final day = calendar.beside(tester, SeatedCalendar.one);
        await calendar.press(tester, day);
        await calendar.answer(tester);
        expect(calendar.selected, SeatedCalendar.one);
        await calendar.frame(tester, Duration.zero);
        expect(calendar.panel, findsNothing);
        await calendar.frame(tester, const Duration(milliseconds: 100));
        await calendar.press(tester, day);
        await calendar.settle(tester);
        expect(form(tester).defaultDate, SeatedCalendar.one);
        expect(form(tester).initialEvent, isNull);
        expect(calendar.selected, SeatedCalendar.one);
      });

      testWidgets('on a day whose first click turned the page adds the event '
          'on that day', (tester) async {
        await calendar.pump(tester, surface: size);
        final clicked = DateTime.utc(2025, 7, 2);
        await calendar.pairAt(tester, calendar.beside(tester, clicked));
        expect(form(tester).defaultDate, clicked);
        expect(calendar.selected, clicked);
        expect(calendar.state.focusedDay, clicked);
      });

      testWidgets('that comes too late, or elsewhere, is a click of its own', (
        tester,
      ) async {
        await calendar.pump(tester, surface: size);
        final day = calendar.beside(tester, SeatedCalendar.one);
        await calendar.pairAt(
          tester,
          day,
          apart: SecondClick.timeout + const Duration(milliseconds: 1),
        );
        expect(calendar.panel, findsNothing);
        expect(calendar.selected, SeatedCalendar.one);
        await calendar.pairAt(
          tester,
          day,
          thenAt: day + const Offset(SecondClickPlace.apart, 0),
        );
        expect(calendar.panel, findsNothing);
        await calendar.pairAt(
          tester,
          day,
          thenAt: calendar.beside(tester, SeatedCalendar.six),
        );
        expect(calendar.panel, findsNothing);
        expect(calendar.selected, SeatedCalendar.six);
      });

      testWidgets('on a card of the day column leaves what the first opened, '
          'and presses nothing in it', (tester) async {
        await calendar.pump(tester, surface: size);
        await calendar.pairAt(tester, tester.getCenter(card('leg')));
        expect(calendar.details, findsOneWidget);
        expect(calendar.popover, findsOneWidget);
        expect(EventSkips.isSkipped('leg', SeatedCalendar.two), isFalse);
        // The next click is one of its own, and the ground closes.
        await calendar.clickAt(
          tester,
          tester.getRect(calendar.popover).centerLeft - const Offset(20, 0),
        );
        expect(calendar.popover, findsNothing);
      });

      testWidgets('of the right button is no second click', (tester) async {
        await calendar.pump(tester, surface: size);
        final day = calendar.beside(tester, SeatedCalendar.one);
        await calendar.press(tester, day);
        await calendar.answer(tester);
        await calendar.frame(tester, const Duration(milliseconds: 100));
        await rightClickAt(tester, day);
        expect(calendar.panel, findsNothing);
        expect(menu, findsWidgets);
        await escape(tester);
      });
    });

    group('at $at a right click', () {
      testWidgets('on a day selects it and offers a new event, and no '
          'templates where there are none', (tester) async {
        bindAlertDelivery(canDeliver: false);
        await calendar.pump(tester, surface: size);
        final day = calendar.beside(tester, SeatedCalendar.one);
        await rightClickAt(tester, day);
        expect(calendar.selected, SeatedCalendar.one);
        expect(lines(tester), ['Add event']);
        expect(find.byType(PopupMenuDivider), findsNothing);
        await pick(tester, SemanticsIds.calendarDayMenuNew);
        expect(menu, findsNothing);
        expect(form(tester).defaultDate, SeatedCalendar.one);
      });

      testWidgets('on a day has the alarm where the device rings, and the '
          'templates under a line', (tester) async {
        bindAlertDelivery(canDeliver: true);
        await makeTemplates(tester, ['Push day', 'Pull day']);
        final [push, pull] = CalendarTemplates.all;
        await calendar.pump(tester, surface: size);
        await rightClickAt(tester, calendar.beside(tester, SeatedCalendar.one));
        expect(lines(tester), ['Add event', 'Alarm…', 'Push day', 'Pull day']);
        final divider = tester.getCenter(find.byType(PopupMenuDivider)).dy;
        expect(
          divider,
          greaterThan(
            tester
                .getCenter(calendar.byId(SemanticsIds.calendarDayMenuAlarm))
                .dy,
          ),
        );
        expect(
          divider,
          lessThan(
            tester
                .getCenter(
                  calendar.byId(SemanticsIds.calendarDayMenuTemplate(push.id)),
                )
                .dy,
          ),
        );

        // The template is stamped at once.
        await pick(tester, SemanticsIds.calendarDayMenuTemplate(pull.id));
        expect(calendar.panel, findsNothing);
        final made = calendar.state.allEvents.singleWhere(
          (event) => event.title == 'Pull day',
        );
        expect(made.startDate, SeatedCalendar.one);

        await rightClickAt(tester, calendar.beside(tester, SeatedCalendar.two));
        await pick(tester, SemanticsIds.calendarDayMenuAlarm);
        expect(find.byType(QuickAlarmSheet), findsOneWidget);
      });

      testWidgets('on the add button is for the selected day', (tester) async {
        bindAlertDelivery(canDeliver: false);
        await calendar.pump(tester, surface: size, day: SeatedCalendar.one);
        await rightClick(tester, calendar.add);
        expect(lines(tester), ['Add event']);
        await pick(tester, SemanticsIds.calendarDayMenuNew);
        expect(form(tester).defaultDate, SeatedCalendar.one);
      });

      testWidgets('on a card opens the menu of its event and leaves the day', (
        tester,
      ) async {
        await calendar.pump(tester, surface: size);
        final before = calendar.state;
        await rightClick(tester, card('leg'));
        expect(lines(tester), [
          'Edit',
          'Add description',
          'Add date',
          'Cancel this event',
        ]);
        expect(calendar.state, before);
        await pickOffer(tester, EventOffer.edit);
        expect(form(tester).initialEvent!.id, 'leg');
        expect(form(tester).occurrenceDay, SeatedCalendar.two);
      });
    });
  }

  group('a second click', () {
    testWidgets('on a title leaves its details open', (tester) async {
      await calendar.pump(tester);
      await calendar.pairAt(
        tester,
        tester.getCenter(title('dentist', SeatedCalendar.one)),
      );
      expect(calendar.selected, SeatedCalendar.one);
      expect(calendar.details, findsOneWidget);
      expect(editor, findsNothing);
    });

    testWidgets('on a title marks and skips nothing, wherever its details '
        'stand', (tester) async {
      await calendar.pump(tester);
      final events = [
        for (final day in [16, 17, 18, 19, 20, 23, 24, 25, 26, 27])
          SeatedCalendar.checkup.copyWith(
            id: 'series$day',
            title: 'Series $day',
            startDate: DateTime.utc(2025, 6, day),
            rule: const DailyRecurrence(),
            endDate: DateTime.utc(2025, 6, day),
            tracksPresence: true,
          ),
      ];
      for (final event in events) {
        calendar.bloc.add(CreateCalendarEvent(event: event));
      }
      await calendar.settle(tester);
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(SeatedCalendar.june),
      );
      var opened = 0;
      for (final event in events) {
        final name = title(event.id, event.startDate);
        if (name.evaluate().isEmpty) continue;
        final at = tester.getCenter(name);
        await calendar.pairAt(tester, at);
        expect(calendar.details, findsOneWidget, reason: event.id);
        expect(calendar.popover, findsOneWidget, reason: event.id);
        expect(editor, findsNothing, reason: event.id);
        expect(EventSkips.isSkipped(event.id, event.startDate), isFalse);
        expect(
          EventPresence.isMissed(held(event.id), event.startDate),
          isFalse,
        );
        opened++;
        await escape(tester);
      }
      expect(opened, greaterThan(2));
    });

    for (final isHidden in [true, false]) {
      testWidgets('on "+N more" selects the day and opens nothing, the day '
          'column ${isHidden ? 'hidden' : 'shown'}', (tester) async {
        DayColumnHidden.instance.value = isHidden;
        await calendar.pump(tester);
        // The last day of a week, which the column comes to lie over.
        final sunday = DateTime.utc(2025, 6, 22);
        for (var i = 0; i < 7; i++) {
          calendar.bloc.add(
            CreateCalendarEvent(
              event: SeatedCalendar.checkup.copyWith(
                id: 'sunday$i',
                title: 'Sunday $i',
                startDate: sunday,
              ),
            ),
          );
        }
        await calendar.waitFor(
          tester,
          () =>
              calendar.state.allEvents
                  .where((event) => event.id.startsWith('sunday'))
                  .length ==
              7,
        );
        await calendar.settle(tester);
        await calendar.dispatch(
          tester,
          SeatedCalendar.select(SeatedCalendar.june),
        );
        await calendar.pairAt(
          tester,
          tester.getCenter(
            calendar.byId(SemanticsIds.calendarMoreEvents(sunday)),
          ),
        );
        expect(calendar.selected, sunday);
        expect(DayColumnHidden.instance.value, isFalse);
        expect(calendar.panel, findsNothing);
      });
    }

    testWidgets('and a third are of one pair: one form, still open', (
      tester,
    ) async {
      await calendar.pump(tester);
      final day = calendar.beside(tester, SeatedCalendar.one);
      for (var i = 0; i < 3; i++) {
        await calendar.press(tester, day);
        await calendar.answer(tester);
        await calendar.frame(tester, Duration.zero);
        await calendar.frame(tester, const Duration(milliseconds: 100));
      }
      await calendar.settle(tester);
      expect(editor, findsOneWidget);
      expect(form(tester).defaultDate, SeatedCalendar.one);
    });

    testWidgets('after one that the turning pages took is the first of its '
        'pair', (tester) async {
      await calendar.pump(tester);
      final day = DateTime.utc(2025, 7, 9);
      await calendar.click(tester, calendar.next);
      final at = calendar.beside(tester, day);
      await calendar.click(tester, calendar.previous);
      // An older click on a day, which it must not be taken for either.
      await calendar.clickAt(
        tester,
        calendar.beside(tester, SeatedCalendar.one),
      );

      Future<void> inATurn(int milliseconds) async {
        await calendar.answer(tester);
        await calendar.frame(tester, Duration.zero);
        await calendar.frame(tester, Duration(milliseconds: milliseconds));
      }

      await calendar.press(tester, tester.getCenter(calendar.next));
      await inATurn(200);
      await calendar.press(tester, at);
      await inATurn(150);
      expect(calendar.selected, SeatedCalendar.one);
      expect(tester.getTopLeft(calendar.slot(day)), at - const Offset(12, 12));
      await calendar.press(tester, at);
      await inATurn(100);
      expect(calendar.selected, day);
      expect(calendar.panel, findsNothing);
      await calendar.press(tester, at);
      await calendar.settle(tester);
      expect(form(tester).defaultDate, day);
    });

    testWidgets('after one held down is a click of its own', (tester) async {
      await calendar.pump(tester);
      final day = calendar.beside(tester, SeatedCalendar.one);
      const held = Duration(milliseconds: 600);
      final time = Duration(
        microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
      );
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.down(day, timeStamp: time);
      await calendar.frame(tester, held);
      await calendar.answer(tester);
      expect(calendar.selected, SeatedCalendar.one, reason: 'while it is held');
      await gesture.up(timeStamp: time + held);
      await gesture.removePointer();
      await calendar.frame(tester, const Duration(milliseconds: 100));
      await calendar.press(tester, day);
      await calendar.settle(tester);
      expect(calendar.panel, findsNothing);
      expect(calendar.selected, SeatedCalendar.one);
    });

    testWidgets('where the first has closed a panel leaves the grid under it '
        'alone', (tester) async {
      await calendar.pump(tester);
      await calendar.clickAt(
        tester,
        calendar.beside(tester, SeatedCalendar.one),
      );
      await calendar.click(
        tester,
        calendar.byId(SemanticsIds.calendarFilterOpen),
      );
      final ground = calendar.beside(tester, DateTime.utc(2025, 6, 2));
      expect(tester.getRect(calendar.panel).contains(ground), isFalse);
      await calendar.pairAt(tester, ground);
      expect(calendar.panel, findsNothing);
      expect(calendar.selected, SeatedCalendar.one);
    });

    testWidgets("on the form's Delete leaves the question it asks open", (
      tester,
    ) async {
      await calendar.pump(tester);
      await rightClick(tester, card('leg'));
      await pickOffer(tester, EventOffer.edit);
      final delete = calendar.byId(SemanticsIds.eventDelete);
      await tester.ensureVisible(delete);
      await calendar.settle(tester);
      await calendar.pairAt(tester, tester.getCenter(delete));
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(editor, findsOneWidget);
      expect(held('leg').title, 'Leg day');
    });

    testWidgets('of a finger is a tap like the first', (tester) async {
      await calendar.pump(tester);
      final day = calendar.beside(tester, SeatedCalendar.one);
      for (var i = 0; i < 2; i++) {
        await calendar.press(tester, day, kind: PointerDeviceKind.touch);
        await calendar.answer(tester);
        await calendar.frame(tester, const Duration(milliseconds: 100));
      }
      await calendar.settle(tester);
      expect(calendar.selected, SeatedCalendar.one);
      expect(calendar.panel, findsNothing);
    });
  });

  group('a button held on', () {
    /// Holds the button on [target] for longer than the grid takes for a long
    /// press, and lets it go there, or [elsewhere].
    Future<void> hold(
      WidgetTester tester,
      Finder target, {
      Offset? elsewhere,
    }) async {
      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.down(tester.getCenter(target));
      await calendar.frame(tester, const Duration(milliseconds: 700));
      await calendar.settle(tester);
      expect(calendar.selected, SeatedCalendar.june, reason: 'while held');
      expect(calendar.details, findsNothing);
      if (elsewhere != null) await gesture.moveTo(elsewhere);
      await gesture.up();
      await gesture.removePointer();
      await calendar.settle(tester);
    }

    final faded = DateTime.utc(2025, 7, 2);

    for (final (name, day) in [
      ('a title', SeatedCalendar.one),
      ('a title in a faded day', faded),
    ]) {
      testWidgets('$name opens its details as it is let go', (tester) async {
        await calendar.pump(tester);
        await add(
          tester,
          SeatedCalendar.checkup.copyWith(id: 'held', startDate: day),
          SeatedCalendar.june,
        );
        await hold(tester, title('held', day));
        expect(calendar.selected, day);
        expect(calendar.state.focusedDay.month, 6);
        expect(calendar.details, findsOneWidget);
        expect(calendar.popover, findsOneWidget);
      });
    }

    testWidgets('"+N more" selects the day as it is let go', (tester) async {
      // Six events have room for no more than four of them there.
      await calendar.pump(tester, surface: const Size(1280, 700));
      final more = calendar.byId(
        SemanticsIds.calendarMoreEvents(SeatedCalendar.six),
      );
      await hold(tester, more);
      expect(calendar.selected, SeatedCalendar.six);
      expect(calendar.panel, findsNothing);
    });

    testWidgets('a title or "+N more", and let go elsewhere, does nothing', (
      tester,
    ) async {
      await calendar.pump(tester, surface: const Size(1280, 700));
      for (final target in [
        title('dentist', SeatedCalendar.one),
        calendar.byId(SemanticsIds.calendarMoreEvents(SeatedCalendar.six)),
      ]) {
        await hold(
          tester,
          target,
          elsewhere: calendar.beside(tester, DateTime.utc(2025, 6, 12)),
        );
        expect(calendar.selected, SeatedCalendar.june);
        expect(calendar.details, findsNothing);
      }
    });
  });

  group('a click on a faded day', () {
    for (final (name, day) in [
      ('before', DateTime.utc(2025, 5, 28)),
      ('after', DateTime.utc(2025, 7, 2)),
    ]) {
      testWidgets('$name the month turns the page to it', (tester) async {
        await calendar.pump(tester);
        await calendar.clickAt(tester, calendar.beside(tester, day));
        expect(calendar.selected, day);
        expect(calendar.state.focusedDay, day);
        expect(
          calendar.cell(DateTime.utc(2025, day.month, 15)),
          findsOneWidget,
        );
        expect(calendar.cell(SeatedCalendar.june), findsNothing);
      });
    }

    testWidgets('and on its "+N more" does not', (tester) async {
      await calendar.pump(tester);
      final outside = DateTime.utc(2025, 7, 2);
      for (var i = 0; i < 7; i++) {
        calendar.bloc.add(
          CreateCalendarEvent(
            event: SeatedCalendar.checkup.copyWith(
              id: 'july$i',
              startDate: outside,
            ),
          ),
        );
      }
      // Each of them takes the grid to its month as it is written.
      await calendar.waitFor(
        tester,
        () =>
            calendar.state.allEvents
                .where((event) => event.id.startsWith('july'))
                .length ==
            7,
      );
      await calendar.settle(tester);
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(SeatedCalendar.june),
      );
      await calendar.click(
        tester,
        calendar.byId(SemanticsIds.calendarMoreEvents(outside)),
      );
      expect(calendar.selected, outside);
      expect(calendar.state.focusedDay.month, 6);
      expect(calendar.cell(SeatedCalendar.june), findsOneWidget);
    });

    testWidgets('of the right button opens its menu where the day stands', (
      tester,
    ) async {
      await calendar.pump(tester);
      final outside = DateTime.utc(2025, 7, 2);
      await rightClickAt(tester, calendar.beside(tester, outside));
      expect(calendar.selected, outside);
      expect(calendar.cell(SeatedCalendar.june), findsOneWidget);
      await pick(tester, SemanticsIds.calendarDayMenuNew);
      expect(form(tester).defaultDate, outside);
    });
  });

  group('the menu of a day', () {
    testWidgets('with more templates than the window holds scrolls in it', (
      tester,
    ) async {
      await makeTemplates(tester, [for (var i = 0; i < 40; i++) 'Template $i']);
      await calendar.pump(tester);
      await rightClickAt(tester, calendar.beside(tester, SeatedCalendar.one));
      final last = calendar.byId(
        SemanticsIds.calendarDayMenuTemplate(CalendarTemplates.all.last.id),
      );
      expect(tester.getRect(last).bottom, greaterThan(wide.height));
      await tester.ensureVisible(last);
      await calendar.settle(tester);
      expect(tester.getRect(last).bottom, lessThan(wide.height));
    });
  });

  group('while a sheet is on its way', () {
    final one = SeatedCalendar.one;
    for (final (name, click) in [
      (
        'a click on a day',
        (WidgetTester t) => calendar.clickAt(t, calendar.beside(t, one)),
      ),
      (
        'a right click on a day',
        (WidgetTester t) => rightClickAt(t, calendar.beside(t, one)),
      ),
      (
        'a click on a title',
        (WidgetTester t) => calendar.click(t, title('dentist', one)),
      ),
      (
        'a right click on a title',
        (WidgetTester t) => rightClick(t, title('dentist', one)),
      ),
    ]) {
      testWidgets('$name moves and opens nothing', (tester) async {
        await calendar.pump(tester);
        await tester.tap(calendar.byId(SemanticsIds.calendarFilterOpen));
        await click(tester);
        expect(find.byType(CalendarFilterSheet), findsOneWidget);
        expect(calendar.panel, findsOneWidget);
        expect(menu, findsNothing);
        expect(calendar.selected, SeatedCalendar.june);
      });
    }
  });

  group('the menu of an event', () {
    final series = SeatedCalendar.checkup.copyWith(
      id: 'series',
      title: 'Physio',
      startDate: SeatedCalendar.one,
      rule: const DailyRecurrence(),
      endDate: SeatedCalendar.one,
      tracksPresence: true,
    );

    final picked = SeatedCalendar.checkup.copyWith(
      id: 'dates',
      startDate: SeatedCalendar.one,
      rule: SpecificDatesRecurrence(
        dates: {SeatedCalendar.one, SeatedCalendar.two},
      ),
    );

    testWidgets('on its title selects the day; a series can be missed, kept '
        'and skipped from it', (tester) async {
      await calendar.pump(tester);
      await add(tester, series, SeatedCalendar.june);
      final name = title('series', SeatedCalendar.one);
      await rightClick(tester, name);
      expect(calendar.selected, SeatedCalendar.one);
      expect(calendar.details, findsNothing);
      expect(lines(tester), [
        'Edit',
        'Add description',
        'Missed',
        'Skip this day',
      ]);
      await pickOffer(tester, EventOffer.mark);
      expect(EventPresence.isMissed(series, SeatedCalendar.one), isTrue);

      await rightClick(tester, name);
      expect(lines(tester), isNot(contains('Missed')));
      await pickOffer(tester, EventOffer.mark);
      expect(EventPresence.isMissed(series, SeatedCalendar.one), isFalse);

      await rightClick(tester, name);
      await pickOffer(tester, EventOffer.skip);
      expect(EventSkips.isSkipped('series', SeatedCalendar.one), isTrue);
      expect(name, findsNothing);
      expect(card('series'), findsNothing);
    });

    testWidgets('opens on a block of the timeline', (tester) async {
      await calendar.real(
        tester,
        () =>
            calendar.settings.setCalendarPanelMode(CalendarPanelMode.timeline),
      );
      await calendar.pump(tester);
      await rightClick(
        tester,
        find.descendant(
          of: find.byType(DayTimelineView),
          matching: find.text('Leg day'),
        ),
      );
      await pickOffer(tester, EventOffer.edit);
      expect(form(tester).initialEvent!.id, 'leg');
      expect(form(tester).occurrenceDay, SeatedCalendar.two);
    });

    testWidgets("opens on a row of the agenda, for the row's day", (
      tester,
    ) async {
      await calendar.real(tester, () async {
        await calendar.settings.setCalendarPanelMode(
          CalendarPanelMode.upcoming,
        );
        await calendar.settings.saveUpcomingAgendaFilters(
          const UpcomingAgendaFilters(
            eventDisplay: AgendaEventDisplay.everyOccurrence,
            followSelectedDay: true,
          ),
        );
      });
      await calendar.pump(tester);
      await rightClick(
        tester,
        find.descendant(
          of: find.byType(UpcomingAgendaView),
          matching: find.text('Six 1'),
        ),
      );
      expect(calendar.selected, SeatedCalendar.june);
      await pickOffer(tester, EventOffer.edit);
      expect(form(tester).initialEvent!.id, 'six1');
      expect(form(tester).occurrenceDay, SeatedCalendar.six);
    });

    testWidgets('of a one-time event cancels and restores it', (tester) async {
      await calendar.pump(tester);
      await rightClick(tester, card('leg'));
      await pickOffer(tester, EventOffer.cancel);
      expect(EventSkips.isSkipped('leg', SeatedCalendar.two), isTrue);
      expect(find.text('Undo'), findsOneWidget);
      await calendar.click(tester, find.text('Undo'));
      expect(EventSkips.isSkipped('leg', SeatedCalendar.two), isFalse);
    });

    testWidgets('writes the description of the day', (tester) async {
      await calendar.pump(tester);
      await rightClick(tester, card('leg'));
      await pickOffer(tester, EventOffer.editDescription);
      expect(find.byType(EventDescriptionSheet), findsOneWidget);
    });

    testWidgets('of picked dates has them', (tester) async {
      await calendar.pump(tester);
      await add(tester, picked, SeatedCalendar.one);
      await rightClick(tester, card('dates'));
      expect(lines(tester), [
        'Edit',
        'Add description',
        'Dates',
        'Add date',
        'Skip this day',
      ]);
      await pickOffer(tester, EventOffer.addDate);
      expect(find.byType(CalendarDatePickerSheet), findsOneWidget);
    });

    testWidgets('has the linked note', (tester) async {
      final note = await tester.runAsync(() async {
        GetIt.I.registerSingleton<NoteRepository>(
          NoteRepository(database: await AppDatabase.getInstance()),
        );
        return 'a note that is gone';
      });
      addTearDown(() => GetIt.I.unregister<NoteRepository>());
      await calendar.pump(tester);
      await add(
        tester,
        SeatedCalendar.checkup.copyWith(
          id: 'linked',
          startDate: SeatedCalendar.one,
          noteId: note,
        ),
        SeatedCalendar.one,
      );
      await rightClick(tester, card('linked'));
      expect(lines(tester).last, 'Linked note');
      await pickOffer(tester, EventOffer.openNote);
      expect(find.textContaining('no longer exists'), findsOneWidget);
    });

    // One list for both: what a sheet shows a row for, the menu has a line for.
    for (final (name, event) in [
      ('a one-time event', SeatedCalendar.dentist),
      ('a series', series),
      ('a linked series', series.copyWith(noteId: 'gone')),
      (
        'a tracked one-time event',
        SeatedCalendar.dentist.copyWith(id: 'done', tracksPresence: true),
      ),
      ('picked dates', picked),
    ]) {
      testWidgets('offers what the details of $name do', (tester) async {
        await calendar.pump(tester);
        if (event.id != 'dentist') {
          await add(tester, event, SeatedCalendar.one);
        } else {
          await calendar.dispatch(
            tester,
            SeatedCalendar.select(SeatedCalendar.one),
          );
        }
        final rows = {
          EventOffer.edit: SemanticsIds.eventDetailEdit,
          EventOffer.editDescription: SemanticsIds.eventDetailDescription,
          EventOffer.showDates: SemanticsIds.eventDetailDates,
          EventOffer.addDate: SemanticsIds.eventDetailAddDate,
          EventOffer.mark: SemanticsIds.eventDetailMissed,
          EventOffer.cancel: SemanticsIds.eventDetailCancel,
          EventOffer.skip: SemanticsIds.eventDetailSkip,
          EventOffer.openNote: SemanticsIds.eventDetailNote,
        };
        await calendar.click(tester, card(event.id));
        final shown = {
          for (final MapEntry(key: offer, value: id) in rows.entries)
            if (calendar.byId(id).evaluate().isNotEmpty) offer,
        };
        await escape(tester);
        await rightClick(tester, card(event.id));
        final offered = {
          for (final offer in rows.keys)
            if (calendar
                .byId(SemanticsIds.calendarEventMenu(offer.name))
                .evaluate()
                .isNotEmpty)
              offer,
        };
        expect(offered, shown);
        expect(offered.length, greaterThan(1));
        await escape(tester);
      });
    }

    for (final (name, shareAlerts, ownAlerts, noteId, offers) in [
      (
        "a partner's event",
        ShareAlerts.own,
        0,
        null,
        {SharedEventOffer.addAlert: true, SharedEventOffer.copy: true},
      ),
      (
        "a partner's event, its alerts off,",
        ShareAlerts.off,
        0,
        null,
        {SharedEventOffer.addAlert: false, SharedEventOffer.copy: true},
      ),
      (
        "a partner's event with every alert it may have",
        ShareAlerts.own,
        kMaxAlertsPerEvent,
        null,
        {SharedEventOffer.copy: true},
      ),
      (
        "a partner's event with a note that is here",
        ShareAlerts.own,
        0,
        _PartnersNotes.note.id,
        {
          SharedEventOffer.addAlert: true,
          SharedEventOffer.openNote: true,
          SharedEventOffer.copy: true,
        },
      ),
    ]) {
      testWidgets('of $name offers what its read sheet does', (tester) async {
        GetIt.I.registerSingleton<NoteStorageService>(_PartnersNotes());
        addTearDown(() => GetIt.I.unregister<NoteStorageService>());
        await calendar.makePartners(tester, 'leg', noteId: noteId);
        final alerts = [
          for (var i = 0; i < ownAlerts; i++)
            EventAlert(id: 'alert$i', eventId: 'leg', offsetMinutes: i),
        ];
        Future<void> setAlerts(List<EventAlert> next) async =>
            (await EventAlertService.getInstance()).replaceForEvent(
              'leg',
              next,
              knownIds: {for (final alert in alerts) alert.id},
            );
        await calendar.real(tester, () async {
          await calendar.settings.setShareAlerts(shareAlerts);
          if (alerts.isNotEmpty) await setAlerts(alerts);
        });
        addTearDown(() async {
          EventAlerts.configureShareAlerts(null);
          if (alerts.isNotEmpty) await setAlerts(const []);
        });
        await calendar.pump(tester, day: SeatedCalendar.two);
        expect(held('leg').fromPartner, isTrue);
        expect(EventAlerts.alertsFor('leg'), hasLength(ownAlerts));

        final name = title('leg', SeatedCalendar.two);
        await calendar.click(tester, name);
        expect(find.byType(SharedEventSheet), findsOneWidget);
        // The sheet's rows, by their words and whether they answer.
        final rows = <String, bool>{
          for (final row in tester.widgetList<FormActionRow>(
            find.byType(FormActionRow),
          ))
            row.label: row.onTap != null,
          for (final row in tester.widgetList<FormPickerRow>(
            find.byType(FormPickerRow),
          ))
            row.label: row.onTap != null,
        };
        final shown = {
          for (final (offer, label) in const [
            (SharedEventOffer.addAlert, 'Add alert'),
            (SharedEventOffer.openNote, 'Linked note'),
            (SharedEventOffer.copy, 'Copy to my calendar'),
          ])
            offer: ?rows[label],
        };
        expect(shown, offers);

        await escape(tester);
        await rightClick(tester, name);
        expect({
          for (final item in tester.widgetList<PopupMenuItem<Object?>>(menu))
            item.value: item.enabled,
        }, shown);
        await escape(tester);
      });
    }

    testWidgets("of a partner's event offers no change of it", (tester) async {
      await calendar.makePartners(tester, 'leg');
      await calendar.pump(tester, day: SeatedCalendar.two);
      await rightClick(tester, title('leg', SeatedCalendar.two));
      expect(lines(tester), ['Add alert', 'Copy to my calendar']);
      await pick(tester, SemanticsIds.calendarEventMenu('copy'));
      expect(editor, findsOneWidget);
      expect(form(tester).initialEvent!.id, isNot('leg'));
      expect(form(tester).initialEvent!.fromPartner, isFalse);
      expect(find.byType(AlertEditorSheet), findsNothing);
    });

    testWidgets('of an event that left under it says so', (tester) async {
      await calendar.pump(tester);
      await rightClick(tester, card('leg'));
      await calendar.dispatch(
        tester,
        const DeleteCalendarEvent(eventId: 'leg'),
      );
      await pickOffer(tester, EventOffer.edit);
      expect(editor, findsNothing);
      expect(find.textContaining('no longer exists'), findsOneWidget);
    });
  });

  testWidgets('a day with bars is not built anew under a click', (
    tester,
  ) async {
    await calendar.pump(tester, surface: small);
    final markers = calendar.bars(SeatedCalendar.one);
    final before = tester.element(markers);
    await calendar.clickAt(tester, calendar.beside(tester, SeatedCalendar.one));
    expect(calendar.selected, SeatedCalendar.one);
    expect(tester.element(markers), same(before));
  });

  testWidgets('a clicked day is a pick for the linked views', (tester) async {
    await calendar.linkToOverview(tester);
    await calendar.pump(tester);
    final day = DateTime.utc(2025, 7, 2);
    await calendar.clickAt(tester, calendar.beside(tester, day));
    expect(CalendarLinks.dateOf(CalendarViewPage.overview), day);
  });
}

/// The partner's one note that is here.
class _PartnersNotes extends Fake implements NoteStorageService {
  static final NoteMetadata note = NoteMetadata(
    id: 'shared-note',
    folderId: 'shared-folder',
    title: 'Plan',
    preview: '',
    contentLength: 0,
    chunkCount: 0,
    isCompressed: false,
    createdAt: SeatedCalendar.one,
    updatedAt: SeatedCalendar.one,
    fromPartner: true,
  );

  @override
  Future<NoteMetadata?> getNoteMetadata(String noteId) async =>
      noteId == note.id ? note : null;
}

/// Farther than a hand moves between two clicks of a pair.
abstract final class SecondClickPlace {
  static const double apart = 12;
}
