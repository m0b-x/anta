import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/filter_preset_service.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/app_dialogs.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_filter_sheet.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/event_look_sheet.dart';
import 'package:anta/widgets/event_repeat_sheet.dart';
import 'package:anta/widgets/filter_check_list_sheet.dart';
import 'package:anta/widgets/filter_preset_sheet.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';

import 'support/seated_calendar_harness.dart';

/// Where the Mac's Calendar page opens its small windows from, what it does
/// with what one kept, and that a quit waits for it to be stored
/// (`docs/macos-calendar-forms.md`, slice 5).
void main() {
  final calendar = SeatedCalendar.register();
  const tracked = CalendarGridFilters(trackedOnly: true);
  const first = CalendarGridFilters(priorities: {1});

  setUp(() async {
    FilterPresetService.reset();
    await FilterPresetService.forTesting(calendar.db);
  });

  tearDown(FilterPresetService.reset);

  Finder byId(String id) => calendar.byId(id);

  /// In the low left corner of the window, where no small window reaches.
  Future<void> clickOutside(WidgetTester tester) => calendar.clickAt(
    tester,
    Offset(120, tester.view.physicalSize.height - 40),
  );

  Future<void> escape(WidgetTester tester) async {
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await calendar.settle(tester);
  }

  Future<void> tap(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await calendar.settle(tester);
    await calendar.click(tester, target);
  }

  /// That [window] hangs below [control], its top a gap under it.
  void expectBelow(WidgetTester tester, Type window, Finder control) {
    expect(
      find.descendant(of: calendar.popover, matching: find.byType(window)),
      findsOneWidget,
    );
    expect(calendar.panel, findsNothing);
    final place = tester.getRect(calendar.popover);
    final at = tester.getRect(control);
    expect(
      place.top,
      moreOrLessEquals(at.bottom + ShellMetrics.popoverGap, epsilon: 0.51),
    );
    expect(place.left, lessThan(at.right));
    expect(place.right, greaterThan(at.left));
  }

  /// Chooses the priority 1 in the filter's check list, and leaves both open.
  Future<void> chooseFirst(WidgetTester tester) async {
    await calendar.click(tester, byId(SemanticsIds.calendarFilterOpen));
    await tap(tester, byId(SemanticsIds.filterPriority));
    await tap(tester, byId(SemanticsIds.filterListRow('priority-1')));
    expect(find.byType(FilterCheckListSheet), findsOneWidget);
  }

  group('from the toolbar', () {
    for (final size in [SeatedCalendar.wide, SeatedCalendar.small]) {
      testWidgets('at ${size.width.toInt()} the filter hangs below its button, '
          'and a click outside its step filters the grid', (tester) async {
        await calendar.pump(tester, surface: size);
        final button = byId(SemanticsIds.calendarFilterOpen);
        await calendar.click(tester, button);
        expectBelow(tester, CalendarFilterSheet, button);
        await escape(tester);

        await chooseFirst(tester);
        expect(calendar.state.filters, CalendarGridFilters.none);
        await clickOutside(tester);
        expect(calendar.popover, findsNothing);
        expect(calendar.state.filters, first);
        expect(calendar.selected, SeatedCalendar.june);
      });
    }

    testWidgets('the saved filters hang below theirs, and a pick is applied '
        'though the button has gone with a narrower window', (tester) async {
      late String id;
      await calendar.real(tester, () async {
        final presets = await FilterPresetService.getInstance();
        id = (await presets.create(name: 'Tracked', filters: tracked))!.id;
      });
      await calendar.pump(tester, locale: const Locale('de'), zoom: 2);
      final button = byId(SemanticsIds.calendarSavedFiltersOpen);
      await calendar.click(tester, button);
      expectBelow(tester, FilterPresetSheet, button);
      tester.view.physicalSize = SeatedCalendar.small;
      await calendar.settle(tester);
      expect(button, findsNothing);
      await tap(tester, byId(SemanticsIds.filterPresetRow(id)));
      expect(calendar.popover, findsNothing);
      expect(calendar.state.filters, tracked);
    });

    testWidgets('the month hangs below its title; Go to Date has no control '
        'and is a panel', (tester) async {
      await calendar.pump(tester);
      final title = byId(SemanticsIds.calendarMonthTitle);
      await calendar.click(tester, title);
      expectBelow(tester, MonthYearPickerSheet, title);
      await escape(tester);

      AppCommands.instance.invoke(AppCommandId.goToDate);
      await calendar.settle(tester);
      expect(calendar.popover, findsNothing);
      expect(
        find.descendant(
          of: calendar.panel,
          matching: find.byType(MonthYearPickerSheet),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets("an event's dates stand where its details did, which come back "
      'after them', (tester) async {
    await calendar.pump(tester);
    await calendar.dispatch(
      tester,
      CreateCalendarEvent(
        event: SeatedCalendar.checkup.copyWith(
          id: 'dates',
          startDate: SeatedCalendar.one,
          rule: SpecificDatesRecurrence(
            dates: {SeatedCalendar.one, SeatedCalendar.two},
          ),
        ),
      ),
    );
    await calendar.dispatch(tester, SeatedCalendar.select(SeatedCalendar.june));
    await calendar.click(
      tester,
      byId(SemanticsIds.calendarTitle('dates', SeatedCalendar.one)),
    );
    final place = tester.getRect(calendar.popover);
    await tap(tester, byId(SemanticsIds.eventDetailAddDate));
    expect(calendar.panel, findsNothing);
    expect(
      find.descendant(
        of: calendar.popover,
        matching: find.byType(CalendarDatePickerSheet),
      ),
      findsOneWidget,
    );
    expect(tester.getRect(calendar.popover).left, place.left);
    await calendar.click(
      tester,
      find
          .descendant(of: calendar.popover, matching: find.text('20'))
          .hitTestable(),
    );
    await calendar.click(tester, byId(SemanticsIds.datePickerSave));
    expect(calendar.details, findsOneWidget);
    expect(calendar.popover, findsOneWidget);
    late CalendarEvent event;
    await calendar.real(tester, () async {
      final service = await CalendarEventService.getInstance();
      event = service.events.firstWhere((event) => event.id == 'dates');
    });
    expect(event.explicitDates, {
      SeatedCalendar.one,
      SeatedCalendar.two,
      DateTime.utc(2025, 6, 20),
    });
  });

  testWidgets("the form's rows have their windows beside its panel, and both "
      'steps of a look go into it', (tester) async {
    await calendar.pump(tester);
    await calendar.click(tester, calendar.add);
    for (final (id, window) in [
      (SemanticsIds.eventDate, CalendarDatePickerSheet),
      (SemanticsIds.eventRepeat, EventRepeatSheet),
      (SemanticsIds.eventLook, EventLookSheet),
    ]) {
      await tap(tester, byId(id));
      expect(
        find.descendant(of: calendar.popover, matching: find.byType(window)),
        findsOneWidget,
        reason: id,
      );
      expect(calendar.panel, findsOneWidget);
      await escape(tester);
      expect(find.byType(EventEditorSheet), findsOneWidget);
    }
  });

  group('a quit over a small window', () {
    late UnsavedWorkRegistry unsaved;

    setUp(() {
      unsaved = UnsavedWorkRegistry();
      GetIt.I.registerSingleton<UnsavedWorkRegistry>(unsaved);
    });

    tearDown(() => GetIt.I.unregister<UnsavedWorkRegistry>());

    /// What `main.dart` answers ⌘Q with, over this suite's registry.
    _Quit quit(WidgetTester tester) {
      final asked = _Quit();
      unawaited(
        answerExitRequest(
          mayQuit: QuitGuard.instance.mayQuit,
          flush: () => flushBeforeAppExit(
            unsavedWork: unsaved,
            afterwards: const [],
            quitAnyway: () => AppDialogs.confirmQuitAnyway(
              AppNavigator.navigatorKey.currentContext ??
                  calendar.shell.navigator.context,
            ),
          ),
        ).then((answer) => asked.answer = answer),
      );
      return asked;
    }

    Future<CalendarGridFilters?> stored(WidgetTester tester) async {
      late CalendarGridFilters filters;
      await calendar.real(
        tester,
        () async => filters = await calendar.settings.getCalendarGridFilters(),
      );
      return filters;
    }

    /// Keeps the writes and reads of the store asked for after this waiting
    /// until what it returns is called.
    Future<Future<void> Function()> holdStore(WidgetTester tester) async {
      // Made on real time, where the store is: a future of the test's own
      // clock would never come to it.
      late Completer<void> gate;
      late Future<void> held;
      await calendar.real(tester, () async {
        gate = Completer<void>();
        held = calendar.db.transaction(() => gate.future);
        await Future<void>.delayed(const Duration(milliseconds: 2));
      });
      return () => calendar.real(tester, () {
        gate.complete();
        return held;
      });
    }

    /// The store takes no setting any more, as on a full disk.
    Future<void> fillStore(WidgetTester tester) => calendar.real(
      tester,
      () => calendar.db.customStatement(
        'CREATE TEMP TRIGGER full BEFORE INSERT ON user_settings '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      ),
    );

    /// Not `settle`, whose own queries would wait for a held store as well.
    Future<void> waitAWhile(WidgetTester tester) async {
      for (var i = 0; i < 20; i++) {
        await calendar.real(
          tester,
          () => Future<void>.delayed(const Duration(milliseconds: 2)),
        );
        await calendar.frame(tester);
      }
    }

    testWidgets('waits until the filters it kept are stored', (tester) async {
      await calendar.pump(tester);
      await chooseFirst(tester);
      final release = await holdStore(tester);

      final asked = quit(tester);
      await waitAWhile(tester);
      expect(calendar.popover, findsNothing);
      expect(calendar.state.filters, first);
      expect(unsaved.hasUnwritten, isTrue);
      expect(asked.answer, isNull);

      await release();
      await calendar.settle(tester);
      expect(asked.answer, AppExitResponse.exit);
      expect(find.byType(AlertDialog), findsNothing);
      expect(await stored(tester), first);
      expect(unsaved.hasUnwritten, isFalse);
    });

    testWidgets('that could not be stored asks; a no keeps the app, and the '
        'next quit stores them', (tester) async {
      await calendar.pump(tester);
      await chooseFirst(tester);
      await fillStore(tester);
      final refused = quit(tester);
      await calendar.settle(tester);
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(refused.answer, isNull);
      await escape(tester);
      expect(refused.answer, AppExitResponse.cancel);
      expect(calendar.state.filters, first);

      await calendar.real(
        tester,
        () => calendar.db.customStatement('DROP TRIGGER full'),
      );
      final next = quit(tester);
      await calendar.settle(tester);
      expect(next.answer, AppExitResponse.exit);
      expect(await stored(tester), first);
    });

    testWidgets('waits for the newest of two changes', (tester) async {
      await calendar.pump(tester);
      await chooseFirst(tester);
      final releaseFirst = await holdStore(tester);
      await calendar.press(tester, const Offset(120, 760));
      await waitAWhile(tester);
      expect(calendar.state.filters, first);

      // The second change is behind this, and this behind the first.
      final releaseSecond = await holdStore(tester);
      await calendar.press(
        tester,
        tester.getCenter(byId(SemanticsIds.calendarFilterOpen)),
      );
      await waitAWhile(tester);
      await calendar.press(
        tester,
        tester.getCenter(byId(SemanticsIds.filterReset)),
      );
      await waitAWhile(tester);
      await calendar.press(tester, const Offset(120, 760));
      await waitAWhile(tester);
      expect(calendar.state.filters, CalendarGridFilters.none);
      await releaseFirst();
      await waitAWhile(tester);
      expect(unsaved.hasUnwritten, isTrue);

      await releaseSecond();
      await calendar.settle(tester);
      expect(unsaved.hasUnwritten, isFalse);
      expect(await stored(tester), CalendarGridFilters.none);
    });

    for (final (name, leave) in <(String, Future<void> Function(WidgetTester))>[
      ('with its page gone', (t) => t.pumpWidget(const SizedBox())),
      (
        'in another database',
        (_) async => DatabaseLifecycle.notifyDatabaseOpened(
          DatabaseLifecycle.newIdentity(),
        ),
      ),
    ]) {
      testWidgets('neither asks for what the store refused nor writes it '
          'later, $name', (tester) async {
        await calendar.pump(tester);
        await chooseFirst(tester);
        await fillStore(tester);
        await clickOutside(tester);
        expect(unsaved.hasUnwritten, isTrue);
        await leave(tester);
        expect(unsaved.hasUnwritten, isFalse);
        await calendar.real(tester, () async {
          await calendar.db.customStatement('DROP TRIGGER full');
          await unsaved.flushAll();
        });
        expect(await stored(tester), CalendarGridFilters.none);
      });
    }

    testWidgets('holds nothing for a filter that was stored long before', (
      tester,
    ) async {
      await calendar.pump(tester);
      await chooseFirst(tester);
      await clickOutside(tester);
      expect(await stored(tester), first);
      expect(unsaved.hasUnwritten, isFalse);
      final asked = quit(tester);
      await calendar.settle(tester);
      expect(asked.answer, AppExitResponse.exit);
    });

    testWidgets('the phone hands none of it in', (tester) async {
      await calendar.pumpPhone(tester);
      await fillStore(tester);
      await chooseFirst(tester);
      await calendar.click(tester, byId(SemanticsIds.filterListDone));
      await calendar.click(tester, byId(SemanticsIds.filterApply));
      expect(calendar.state.filters, first);
      expect(unsaved.hasUnwritten, isFalse);
    });
  });
}

/// A quit, and what the app answered it with.
class _Quit {
  AppExitResponse? answer;
}
