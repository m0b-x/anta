import 'dart:async';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/constants/calendar_icons.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_grid_filters.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/filter_preset_service.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/app_dialogs.dart';
import 'package:anta/widgets/calendar_date_picker_sheet.dart';
import 'package:anta/widgets/calendar_filter_sheet.dart';
import 'package:anta/widgets/category_picker_sheet.dart';
import 'package:anta/widgets/event_editor_sheet.dart';
import 'package:anta/widgets/event_look_sheet.dart';
import 'package:anta/widgets/event_repeat_sheet.dart';
import 'package:anta/widgets/filter_check_list_sheet.dart';
import 'package:anta/widgets/filter_preset_sheet.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/icon_picker_sheet.dart';
import 'package:anta/widgets/month_year_picker_sheet.dart';
import 'package:anta/widgets/time_pad_sheet.dart';

import '../database/support/db_test_support.dart';
import 'support/seated_calendar_harness.dart';
import 'support/shell_harness.dart';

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

  group("an event's dates from its details", () {
    /// Opens the details of an event on two picked days.
    Future<void> openDetails(WidgetTester tester) async {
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
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(SeatedCalendar.june),
      );
      await calendar.click(
        tester,
        byId(SemanticsIds.calendarTitle('dates', SeatedCalendar.one)),
      );
    }

    Future<void> openDates(WidgetTester tester) async {
      await openDetails(tester);
      await tap(tester, byId(SemanticsIds.eventDetailAddDate));
      expect(
        find.descendant(
          of: calendar.popover,
          matching: find.byType(CalendarDatePickerSheet),
        ),
        findsOneWidget,
      );
    }

    testWidgets('stand where those did, which come back after them', (
      tester,
    ) async {
      await openDetails(tester);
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

    testWidgets('Escape leaves them for the details', (tester) async {
      await openDates(tester);
      await escape(tester);
      expect(calendar.details, findsOneWidget);
      expect(calendar.popover, findsOneWidget);
    });

    testWidgets('a click outside leaves nothing open', (tester) async {
      await openDates(tester);
      await clickOutside(tester);
      expect(calendar.popover, findsNothing);
      expect(calendar.details, findsNothing);
    });

    testWidgets('a quit over them goes through, and leaves nothing open', (
      tester,
    ) async {
      await openDates(tester);
      final answers = <bool>[];
      unawaited(QuitGuard.instance.mayQuit().then(answers.add));
      await calendar.settle(tester);
      expect(answers, [true]);
      expect(calendar.popover, findsNothing);
      expect(calendar.details, findsNothing);
      expect(QuitGuard.instance.isEmpty, isTrue);
    });
  });

  for (final (name, button, window) in [
    ('filter', SemanticsIds.calendarFilterOpen, CalendarFilterSheet),
    ('saved filters', SemanticsIds.calendarSavedFiltersOpen, FilterPresetSheet),
  ]) {
    testWidgets("on the phone the $name opened from the bar has the bar's "
        'colour on its ✕', (tester) async {
      await calendar.pumpPhone(tester);
      await calendar.click(tester, byId(button));
      final close = tester.element(
        find.descendant(
          of: find.byType(window),
          matching: find.byIcon(Icons.close_rounded),
        ),
      );
      expect(IconTheme.of(close).color, Theme.of(close).colorScheme.onSurface);
    });
  }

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

  group("the form's rows", () {
    final form = find.byType(EventEditorSheet);

    /// By its label: two of them have no id, and Ends loses its own with a
    /// value.
    Finder row(String label) => find.descendant(
      of: form,
      matching: find.widgetWithText(FormPickerRow, label),
    );

    /// Whether the keys are on the [row] itself, and not on a button of it.
    void expectKeysOn(WidgetTester tester, Finder row, {String? reason}) {
      expect(row, findsOneWidget, reason: reason);
      final ring = find.descendant(of: row, matching: find.byType(FocusRing));
      final well = find.descendant(of: ring, matching: find.byType(InkWell));
      expect(
        Focus.of(
          tester.element(
            find.descendant(of: well, matching: find.byType(Text)).first,
          ),
        ).hasPrimaryFocus,
        isTrue,
        reason: reason,
      );
      // And what is typed next goes into no field.
      expect(tester.testTextInput.hasAnyClients, isFalse, reason: reason);
    }

    testWidgets('each has its window beside the panel, and the keys once it '
        'closes', (tester) async {
      await calendar.pump(tester);
      await calendar.dispatch(
        tester,
        CreateCalendarEvent(
          event: SeatedCalendar.checkup.copyWith(
            id: 'series',
            startDate: SeatedCalendar.one,
            time: const EventTime(startMinute: 540, durationMinutes: 60),
            rule: const DailyRecurrence(),
            tracksPresence: true,
            assumeAbsent: true,
          ),
        ),
      );
      await calendar.dispatch(
        tester,
        SeatedCalendar.select(SeatedCalendar.june),
      );
      await calendar.click(
        tester,
        byId(SemanticsIds.calendarTitle('series', SeatedCalendar.one)),
      );
      await tap(tester, byId(SemanticsIds.eventDetailEdit));
      expect(form, findsOneWidget);
      for (final (label, window) in [
        ('Start date', CalendarDatePickerSheet),
        ('Starts', TimePadSheet),
        ('Ends', TimePadSheet),
        ('Repeat', EventRepeatSheet),
        ('Category', CategoryPickerSheet),
        ('Icon & color', EventLookSheet),
        ('Skipped days', CalendarDatePickerSheet),
        ('Absent from', CalendarDatePickerSheet),
      ]) {
        await tap(tester, row(label));
        expect(
          find.descendant(of: calendar.popover, matching: find.byType(window)),
          findsOneWidget,
          reason: label,
        );
        final place = tester.getRect(calendar.popover);
        expect(
          place,
          placeFormPopover(
            window: SeatedCalendar.wide,
            anchor: Rect.fromLTRB(
              tester.getRect(calendar.panel).left,
              tester.getRect(row(label)).top,
              tester.getRect(calendar.panel).right,
              tester.getRect(row(label)).bottom,
            ),
            size: place.size,
            isInPanel: true,
          ),
          reason: label,
        );
        await escape(tester);
        expect(calendar.popover, findsNothing);
        expectKeysOn(tester, row(label), reason: label);
      }
    });

    testWidgets('keep the keys as a pick gives one a button: an end time, the '
        "end of its repeat and the look's icon", (tester) async {
      await calendar.pump(tester);
      await calendar.click(tester, calendar.add);
      final title = find.descendant(
        of: form,
        matching: find.byType(EditableText),
      );
      expect(tester.testTextInput.hasAnyClients, isTrue);

      await tap(tester, byId(SemanticsIds.eventAllDay));
      await tap(tester, row('Ends'));
      await calendar.click(tester, byId(SemanticsIds.timePadOnTheHour));
      expect(calendar.popover, findsNothing);
      expect(
        find.descendant(
          of: row('Ends'),
          matching: find.byType(FormTrailingButton),
        ),
        findsOneWidget,
      );
      expectKeysOn(tester, row('Ends'));

      await tap(tester, row('Repeat'));
      await tap(tester, find.text('Daily').hitTestable());
      final end = find
          .descendant(
            of: find.byType(EventRepeatSheet),
            matching: find.widgetWithText(FormPickerRow, 'Ends'),
          )
          .hitTestable();
      await tap(tester, end);
      await calendar.click(
        tester,
        find
            .descendant(of: calendar.popover, matching: find.text('20'))
            .hitTestable(),
      );
      expect(
        find.descendant(of: end, matching: find.byType(FormTrailingButton)),
        findsOneWidget,
      );
      expectKeysOn(tester, end);
      await escape(tester);

      await tap(tester, row('Icon & color'));
      final icon = byId(SemanticsIds.lookIcon);
      await tap(tester, icon);
      await tester.enterText(
        find.descendant(
          of: find.byType(IconPickerSheet),
          matching: find.byType(TextField),
        ),
        'cake',
      );
      await calendar.settle(tester);
      await tap(
        tester,
        find
            .descendant(
              of: find.byType(IconPickerSheet),
              matching: find.byIcon(CalendarIcons.forKey('cake')!),
            )
            .first,
      );
      expect(find.byType(IconPickerSheet), findsNothing);
      expect(
        find.descendant(
          of: find.byType(EventLookSheet),
          matching: find.byType(FormTrailingButton),
        ),
        findsOneWidget,
      );
      expectKeysOn(tester, icon);
      await escape(tester);
      expect(
        tester
            .widgetList<EditableText>(title)
            .where((field) => field.controller.text.isNotEmpty),
        isEmpty,
      );
    });
  });

  testWidgets('a chip of the filter opens it below itself, and has the keys '
      'once it closes', (tester) async {
    await calendar.pump(tester);
    await calendar.dispatch(
      tester,
      const ChangeCalendarFilters(filters: first),
    );
    final chip = find.byType(InputChip);
    await calendar.click(
      tester,
      find.descendant(of: chip, matching: find.byType(Text)).first,
    );
    expectBelow(tester, CalendarFilterSheet, chip);
    await escape(tester);
    expect(calendar.popover, findsNothing);
    expect(
      Focus.of(
        tester.element(
          find.descendant(of: chip, matching: find.byType(Text)).first,
        ),
      ).hasPrimaryFocus,
      isTrue,
    );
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

    Future<void> emptyStore(WidgetTester tester) => calendar.real(
      tester,
      () => calendar.db.customStatement('DROP TRIGGER full'),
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

    testWidgets('asks nothing about a filter it kept and the store refused', (
      tester,
    ) async {
      await calendar.pump(tester);
      await chooseFirst(tester);
      await fillStore(tester);
      final asked = quit(tester);
      await calendar.settle(tester);
      expect(calendar.state.filters, first);
      expect(find.byType(AlertDialog), findsNothing);
      expect(asked.answer, AppExitResponse.exit);
      await emptyStore(tester);
      expect(await stored(tester), CalendarGridFilters.none);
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

    /// Has the filter [first] refused by a store that takes every other after
    /// it.
    Future<void> refuseFirst(WidgetTester tester) async {
      await calendar.pump(tester);
      await chooseFirst(tester);
      await fillStore(tester);
      await clickOutside(tester);
      expect(unsaved.hasUnwritten, isFalse);
      await emptyStore(tester);
    }

    Future<void> leaveSection(WidgetTester tester) async {
      unawaited(calendar.shell.open(allNotesPlace));
      await waitAWhile(tester);
      for (var i = 0; i < 12; i++) {
        await calendar.frame(tester, const Duration(milliseconds: 50));
      }
      expect(calendar.page, findsNothing);
    }

    /// Another database in the place of this one, as a switch leaves it.
    Future<SettingsService> switchDatabase(WidgetTester tester) async {
      late AppDatabase other;
      await calendar.real(tester, () async => other = await openTestDatabase());
      addTearDown(() => tester.runAsync(other.close));
      SettingsService.reset();
      final settings = SettingsService.forTesting(other);
      DatabaseLifecycle.notifyDatabaseOpened(DatabaseLifecycle.newIdentity());
      return settings;
    }

    Future<void> flush(WidgetTester tester) =>
        calendar.real(tester, unsaved.flushAll);

    testWidgets('tries a filter that was refused never again, nor does any '
        'flush before it, and the store keeps what it held', (tester) async {
      await calendar.real(
        tester,
        () => calendar.settings.setCalendarGridFilters(tracked),
      );
      await refuseFirst(tester);
      expect(calendar.state.filters, tracked.copyWith(priorities: {1}));
      await flush(tester);
      expect(await stored(tester), tracked);
      await leaveSection(tester);
      await flush(tester);
      expect(await stored(tester), tracked);
      final asked = quit(tester);
      await calendar.settle(tester);
      expect(find.byType(AlertDialog), findsNothing);
      expect(asked.answer, AppExitResponse.exit);
      expect(await stored(tester), tracked);
    });

    testWidgets('a filter that a restore put into the store after it refused '
        "the page's is what the page shows when it is opened again", (
      tester,
    ) async {
      await refuseFirst(tester);
      await calendar.real(
        tester,
        () => calendar.settings.setCalendarGridFilters(tracked),
      );
      await leaveSection(tester);
      await calendar.openCalendar(tester);
      expect(calendar.state.filters, tracked);
      final asked = quit(tester);
      await calendar.settle(tester);
      expect(asked.answer, AppExitResponse.exit);
      expect(await stored(tester), tracked);
    });

    testWidgets("a linked Overview's pick after a refused filter is in the "
        'store and on the grid', (tester) async {
      await calendar.real(
        tester,
        () => calendar.settings.setCalendarViewLinks(
          CalendarViewLinks.of([
            CalendarViewLink(
              CalendarViewPage.calendar,
              CalendarViewPage.overview,
              filters: true,
            ),
          ]),
          startWith: CalendarViewPage.calendar,
        ),
      );
      await refuseFirst(tester);
      // What the Overview does with a pick of its own.
      late CalendarGridFilters written;
      await calendar.real(tester, () async {
        final edit = await calendar.settings.setFilterGroupOverviewFilters(
          tracked,
        );
        expect(edit.owner, CalendarViewPage.calendar);
        written = edit.filters;
      });
      expect(written, tracked);
      await calendar.dispatch(tester, ChangeCalendarFilters(filters: written));
      await flush(tester);
      expect(await stored(tester), tracked);
      expect(calendar.state.filters, tracked);
    });

    for (final isRefused in [false, true]) {
      testWidgets('after a filter that was refused writes the next one alone, '
          '${isRefused ? 'refused' : 'taken'} in its turn', (tester) async {
        await refuseFirst(tester);
        if (isRefused) await fillStore(tester);
        await calendar.click(tester, byId(SemanticsIds.calendarFilterOpen));
        await tap(tester, byId(SemanticsIds.filterPriority));
        await tap(tester, byId(SemanticsIds.filterListRow('priority-2')));
        await clickOutside(tester);
        const both = CalendarGridFilters(priorities: {1, 2});
        expect(calendar.state.filters, both);
        expect(unsaved.hasUnwritten, isFalse);
        if (isRefused) await emptyStore(tester);
        await flush(tester);
        expect(
          await stored(tester),
          isRefused ? CalendarGridFilters.none : both,
        );
      });
    }

    testWidgets('writes nothing into a database switched to after the store '
        'refused it', (tester) async {
      await refuseFirst(tester);
      final other = await switchDatabase(tester);
      expect(unsaved.hasUnwritten, isFalse);
      await flush(tester);
      await calendar.real(tester, () async {
        expect(await other.getCalendarGridFilters(), CalendarGridFilters.none);
      });
      expect(await stored(tester), CalendarGridFilters.none);
    });

    for (final isRefused in [false, true]) {
      testWidgets('writes nothing into a database switched to with the write '
          'under way, which is ${isRefused ? 'refused' : 'taken'}', (
        tester,
      ) async {
        await calendar.pump(tester);
        await chooseFirst(tester);
        if (isRefused) await fillStore(tester);
        final release = await holdStore(tester);
        await calendar.press(tester, const Offset(120, 760));
        await waitAWhile(tester);
        expect(unsaved.hasUnwritten, isTrue);
        final other = await switchDatabase(tester);
        await release();
        await waitAWhile(tester);
        expect(unsaved.hasUnwritten, isFalse);
        if (isRefused) await emptyStore(tester);
        await flush(tester);
        await calendar.real(tester, () async {
          expect(
            await other.getCalendarGridFilters(),
            CalendarGridFilters.none,
          );
        });
        expect(
          await stored(tester),
          isRefused ? CalendarGridFilters.none : first,
        );
      });

      testWidgets('waits for a write its page was closed over, which is '
          '${isRefused ? 'refused' : 'taken'}', (tester) async {
        await calendar.pump(tester);
        await chooseFirst(tester);
        if (isRefused) await fillStore(tester);
        final release = await holdStore(tester);
        await calendar.press(tester, const Offset(120, 760));
        await waitAWhile(tester);
        await leaveSection(tester);
        final asked = quit(tester);
        await waitAWhile(tester);
        expect(asked.answer, isNull);
        await release();
        await calendar.settle(tester);
        expect(find.byType(AlertDialog), findsNothing);
        expect(asked.answer, AppExitResponse.exit);
        if (isRefused) await emptyStore(tester);
        expect(
          await stored(tester),
          isRefused ? CalendarGridFilters.none : first,
        );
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
