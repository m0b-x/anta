import 'dart:async';
import 'dart:io';

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_selection_source.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/pages/calendar_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/quick_alarm_request.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/sidebar_hidden.dart';
import 'package:anta/services/text_zoom.dart';
import 'package:anta/widgets/calendar_day_bars.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/calendar_title_cell.dart';
import 'package:anta/widgets/event_detail_sheet.dart';
import 'package:anta/widgets/overlay_snackbar.dart';

import '../../database/support/db_test_support.dart';
import 'layout_errors.dart';
import 'shell_harness.dart';

/// The real Calendar page seated in the Mac's content area, over the real
/// event service and an in-memory database.
///
/// Its days are in the past and never today, so a month has the same rows and
/// a cell the same look whenever the suite runs: [june] is a month of six
/// weeks with Monday first, [may] one of five and [february] one of four.
class SeatedCalendar {
  /// Registers the set-up and the tear-down of the suite that calls it.
  SeatedCalendar.register() {
    setUpAll(_setUpAll);
    tearDownAll(_tearDownAll);
    setUp(_setUp);
    tearDown(_tearDown);
  }

  static const Size wide = Size(1280, 800);
  static const Size small = Size(700, 480);

  static final DateTime june = DateTime.utc(2025, 6, 18);
  static final DateTime may = DateTime.utc(2025, 5, 14);
  static final DateTime february = DateTime.utc(2021, 2, 10);

  /// The day of [legDay] and [checkup].
  static final DateTime two = DateTime.utc(2025, 6, 18);

  /// The day of [dentist] alone.
  static final DateTime one = DateTime.utc(2025, 6, 11);

  /// The day of six events.
  static final DateTime six = DateTime.utc(2025, 6, 24);

  /// Whit Monday, a holiday, with three events on it.
  static final DateTime holiday = DateTime.utc(2025, 6, 9);

  static final CalendarEvent legDay = _event('leg', 'Leg day', two, 18 * 60);
  static final CalendarEvent checkup = _event('checkup', 'Checkup', two);
  static final CalendarEvent dentist = _event('dentist', 'Dentist', one, 540);

  static CalendarEvent _event(
    String id,
    String title,
    DateTime day, [
    int? startMinute,
  ]) => CalendarEvent(
    id: id,
    title: title,
    categoryId: 'gym',
    startDate: day,
    rule: const OneTimeRecurrence(),
    time: startMinute == null ? null : EventTime(startMinute: startMinute),
  );

  late Directory _tempDir;
  late AppDatabase db;
  late SettingsService settings;
  late CalendarBloc bloc;
  late ImportExportBloc _importExport;

  /// What the event form reads as it mounts, loaded already: a read it asked
  /// for itself would never come back under a test's clock.
  late MarkdownBarBloc _markdownBar;
  late ShellHarness shell;

  Future<void> _setUpAll() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    _tempDir = await Directory.systemTemp.createTemp('anta_calendar_seated');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => _tempDir.path,
        );
  }

  Future<void> _tearDownAll() async {
    await (await AppDatabase.getInstance()).close();
    try {
      await _tempDir.delete(recursive: true);
    } catch (_) {}
  }

  Future<void> _setUp() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    AppNavigator.pendingCalendarOccurrence.value = null;
    QuickAlarmRequest.instance.clearForTesting();
    DayColumnHidden.instance.value = false;
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);
    final service = await CalendarEventService.getInstance();
    await service.tombstoneAll();
    bloc = CalendarBloc(service: service);
    await _dispatch(const LoadCalendarEvents());
    for (final event in [
      legDay,
      checkup,
      dentist,
      for (var i = 1; i <= 6; i++) _event('six$i', 'Six $i', six),
      for (var i = 1; i <= 3; i++) _event('whit$i', 'Whit $i', holiday),
    ]) {
      await _dispatch(CreateCalendarEvent(event: event));
    }
    await _dispatch(select(june));
    _markdownBar = MarkdownBarBloc(
      barService: await MarkdownBarService.getInstance(),
    );
    final barLoaded = _markdownBar.stream.firstWhere(
      (state) => state is MarkdownBarLoaded,
    );
    _markdownBar.add(const LoadMarkdownBar());
    await barLoaded;
    final notes = NoteRepository(database: db);
    _importExport = ImportExportBloc(
      service: ImportExportService(
        noteStorage: NoteStorageService(repository: notes),
        folderStorage: FolderStorageService(
          repository: FolderRepository(database: db),
        ),
        noteRepository: notes,
      ),
    );
    shell = ShellHarness();
  }

  Future<void> _tearDown() async {
    OverlaySnackbar.hide();
    await bloc.close();
    await _importExport.close();
    await _markdownBar.close();
    AppNavigator.pendingCalendarOccurrence.value = null;
    QuickAlarmRequest.instance.clearForTesting();
    DayColumnHidden.instance.value = false;
    CalendarLinks.resetConfiguration();
    SettingsService.reset();
    await db.close();
  }

  Future<void> _dispatch(CalendarPageEvent event) async {
    final next = bloc.stream.first.timeout(const Duration(seconds: 30));
    bloc.add(event);
    await next;
  }

  /// Replaces the bloc by a new one over the same store, as a launch does, or
  /// without [loads] by one that has yet to read it. It shares through [share]
  /// if one is given. Called before the page is pumped.
  Future<void> relaunch(
    WidgetTester tester, {
    bool loads = true,
    ShareService? share,
  }) => real(tester, () async {
    await bloc.close();
    bloc = CalendarBloc(
      service: await CalendarEventService.getInstance(),
      shareService: share == null ? null : () async => share,
    );
    if (loads) await _dispatch(const LoadCalendarEvents());
  });

  /// Makes the event [id] the partner's, linking [noteId] if one is given.
  /// Called before the page is pumped.
  Future<void> makePartners(
    WidgetTester tester,
    String id, {
    String? noteId,
  }) async {
    await real(tester, () async {
      final db = await AppDatabase.getInstance();
      await db.customStatement(
        "UPDATE calendar_events SET owner_id = 'partner', note_id = ? "
        'WHERE id = ?',
        [noteId, id],
      );
      await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
      await (await CalendarEventService.getInstance()).reload();
    });
    addTearDown(() async {
      final db = await AppDatabase.getInstance();
      await db.sharedRowDao.writing(
        () => db.customStatement(
          'UPDATE calendar_events SET owner_id = NULL, note_id = NULL, '
          'is_deleted = 1 WHERE id = ?',
          [id],
        ),
      );
      await db.syncDao.deleteValue(SyncDao.keySharedOwner);
    });
    await relaunch(tester);
  }

  static SelectCalendarDay select(DateTime day) => SelectCalendarDay(
    day: day,
    focusedDay: day,
    source: CalendarSelectionSource.navigation,
  );

  CalendarPageLoaded get state => bloc.state as CalendarPageLoaded;

  DateTime get selected => state.selectedDay;

  /// Mounts the shell alone, under the blocs `main.dart` puts above it and at
  /// the text [zoom] of the View menu.
  Future<void> pumpShell(
    WidgetTester tester, {
    Size surface = wide,
    Locale locale = const Locale('en'),
    double zoom = TextZoom.actualSize,
    bool isDark = false,
  }) async {
    await shell.pump(
      tester,
      surface: surface,
      locale: locale,
      // The window's three buttons, which a bar at 700 has over it.
      leadingInset: const AlwaysStoppedAnimation(79),
      builder: (context, child) => MultiBlocProvider(
        providers: [
          BlocProvider<CalendarBloc>.value(value: bloc),
          BlocProvider<ImportExportBloc>.value(value: _importExport),
          BlocProvider<MarkdownBarBloc>.value(value: _markdownBar),
        ],
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: zoom,
          maxScaleFactor: zoom,
          child: isDark ? Theme(data: AppTheme.dark(), child: child!) : child!,
        ),
      ),
    );
    await frame(tester);
  }

  /// Mounts the page as the phone has it, without the shell.
  Future<void> pumpPhone(WidgetTester tester) async {
    addTearDown(tester.view.reset);
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<CalendarBloc>.value(value: bloc),
          BlocProvider<ImportExportBloc>.value(value: _importExport),
          BlocProvider<MarkdownBarBloc>.value(value: _markdownBar),
        ],
        child: const MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: CalendarPage(),
        ),
      ),
    );
    await waitForGrid(tester);
    await settle(tester);
  }

  /// Whether the grid has the keys.
  bool get gridHasKeys =>
      FocusManager.instance.primaryFocus?.debugLabel == 'CalendarGrid';

  /// Hands the grid the keys as Tab does.
  Future<void> tabToGrid(WidgetTester tester) async {
    for (var i = 0; i < 40 && !gridHasKeys; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await frame(tester);
    }
    expect(gridHasKeys, isTrue);
    await settle(tester);
  }

  /// Opens the Calendar as its sidebar row does, and waits for its grid.
  Future<void> openCalendar(WidgetTester tester) async {
    unawaited(AppNavigator.toCalendar(shell.navigator.context));
    await waitForGrid(tester);
    await settle(tester);
  }

  /// Waits until the grid has what its days hold, by name or as bars.
  Future<void> waitForGrid(WidgetTester tester) => waitFor(
    tester,
    () =>
        find.byType(CalendarDayBars).evaluate().isNotEmpty ||
        find.byType(CalendarTitleCell).evaluate().isNotEmpty,
  );

  /// Opens the Calendar on [day] in [format], with what it reported meanwhile.
  /// Both are the bloc's before the page is built, so the page never slides
  /// from one arrangement to another here.
  Future<List<FlutterErrorDetails>> pump(
    WidgetTester tester, {
    Size surface = wide,
    DateTime? day,
    CalendarFormat format = CalendarFormat.month,
    Locale locale = const Locale('en'),
    double zoom = TextZoom.actualSize,
    bool isDark = false,
  }) => layoutErrorsDuring(() async {
    await real(tester, () async {
      if (day != null && day != selected) await _dispatch(select(day));
      if (format != state.format) {
        await _dispatch(ChangeCalendarFormat(format: format));
      }
    });
    await pumpShell(
      tester,
      surface: surface,
      locale: locale,
      zoom: zoom,
      isDark: isDark,
    );
    await openCalendar(tester);
  });

  /// Runs [body], a write or a read of the store, on real time.
  Future<void> real(WidgetTester tester, Future<void> Function() body) async {
    await tester.runAsync(body);
  }

  /// Joins the Calendar and the Overview by their period. Called before the
  /// page is pumped.
  Future<void> linkToOverview(WidgetTester tester) => real(
    tester,
    () => settings.setCalendarViewLinks(
      CalendarViewLinks.of([
        CalendarViewLink(
          CalendarViewPage.calendar,
          CalendarViewPage.overview,
          period: true,
        ),
      ]),
    ),
  );

  /// Dispatches [event] and waits until the page has drawn its answer.
  Future<void> dispatch(WidgetTester tester, CalendarPageEvent event) async {
    bloc.add(event);
    await settle(tester);
  }

  /// Clicks at [at] as a mouse does, or as [kind], at the test's own time, and
  /// draws nothing: of two, the second belongs to the first by it.
  Future<void> press(
    WidgetTester tester,
    Offset at, {
    PointerDeviceKind kind = PointerDeviceKind.mouse,
    int buttons = kPrimaryButton,
  }) async {
    final time = Duration(
      microseconds: tester.binding.clock.now().microsecondsSinceEpoch,
    );
    final gesture = await tester.createGesture(kind: kind, buttons: buttons);
    await gesture.down(at, timeStamp: time);
    await gesture.up(timeStamp: time);
    if (kind == PointerDeviceKind.mouse) await gesture.removePointer();
  }

  /// A [press], and all it leads to.
  Future<void> clickAt(
    WidgetTester tester,
    Offset at, {
    PointerDeviceKind kind = PointerDeviceKind.mouse,
    int buttons = kPrimaryButton,
  }) async {
    await press(tester, at, kind: kind, buttons: buttons);
    await settle(tester);
  }

  /// Clicks at [at] and, [apart] later, once more, or there and at [thenAt].
  /// The first has its answer and its frames before the second comes, as it
  /// has on a Mac.
  Future<void> pairAt(
    WidgetTester tester,
    Offset at, {
    Offset? thenAt,
    Duration apart = const Duration(milliseconds: 100),
  }) async {
    await press(tester, at);
    await answer(tester);
    await frame(tester, Duration.zero);
    await frame(tester, apart);
    await press(tester, thenAt ?? at);
    await settle(tester);
  }

  /// Beside the number of [day], where a cell has none of its titles.
  Offset beside(WidgetTester tester, DateTime day) =>
      tester.getTopLeft(slot(day)) + const Offset(12, 12);

  Future<void> click(
    WidgetTester tester,
    Finder target, {
    int buttons = kPrimaryButton,
  }) => clickAt(tester, tester.getCenter(target), buttons: buttons);

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  /// Runs the idle tasks the page queued, then pumps [duration].
  ///
  /// The page prewarms the neighbouring months as idle tasks, and a timed pump
  /// over a refused one spins for ever while an animation is pending; see
  /// `frame` in `calendar_page_linked_date_test.dart`.
  Future<void> frame(
    WidgetTester tester, [
    Duration duration = const Duration(milliseconds: 16),
  ]) async {
    final binding = tester.binding;
    final strategy = binding.schedulingStrategy;
    binding.schedulingStrategy =
        ({required int priority, required SchedulerBinding scheduler}) => true;
    try {
      while (binding.handleEventLoopCallback()) {}
    } finally {
      binding.schedulingStrategy = strategy;
    }
    await tester.pump(duration);
  }

  /// Lets the bloc and the database answer, which they do on real time, and
  /// draws nothing. A query of its own comes back after all that was asked of
  /// that store before it, however busy the machine is.
  Future<void> answer(WidgetTester tester) => real(tester, () async {
    await Future<void>.delayed(const Duration(milliseconds: 2));
    for (final store in [await AppDatabase.getInstance(), db]) {
      await store.customSelect('SELECT 1').get();
    }
  });

  /// An [answer], then two frames.
  Future<void> _turn(WidgetTester tester) async {
    await answer(tester);
    await frame(tester, const Duration(microseconds: 1));
    await frame(tester);
  }

  Future<void> waitFor(WidgetTester tester, bool Function() until) async {
    for (var turn = 0; turn < 120 && !until(); turn++) {
      await _turn(tester);
    }
    expect(until(), isTrue, reason: 'it never came');
  }

  /// What `pumpAndSettle` cannot be on this page: turns enough for a write and
  /// its reload, then time enough for a route, a page of the grid and the
  /// panel to have moved.
  Future<void> settle(WidgetTester tester) async {
    for (var turn = 0; turn < 8; turn++) {
      await _turn(tester);
    }
    for (var i = 0; i < 12; i++) {
      await frame(tester, const Duration(milliseconds: 50));
    }
    await _turn(tester);
  }

  Finder get page => find.byType(CalendarPage);

  /// The grid as the package builds it, under the page's own header.
  Finder get table => find.byType(TableCalendar<CalendarEvent>);

  /// The grid's rows with the weekday line over them.
  Finder get grid =>
      find.descendant(of: table, matching: find.byType(PageView));

  Finder get details => find.byType(EventDetailSheet);
  Finder get panel => find.bySemanticsIdentifier(SemanticsIds.panel);
  Finder get popover => find.bySemanticsIdentifier(SemanticsIds.popover);
  Finder get add => byId(SemanticsIds.calendarAddEvent);
  Finder get previous => byId(SemanticsIds.calendarPrevious);
  Finder get next => byId(SemanticsIds.calendarNext);

  /// The cell of [day] on the page of the grid that is shown, with titles or
  /// with bars.
  Finder cell(DateTime day) => find.byWidgetPredicate(
    (widget) => switch (widget) {
      CalendarDayCell(day: final drawn) ||
      CalendarTitleCell(day: final drawn) => isSameDay(drawn, day),
      _ => false,
    },
    description: 'the cell of $day',
  );

  /// What the grid gives [day], as high as its row: a [cell] with bars takes
  /// the top of it alone.
  Finder slot(DateTime day) =>
      find.byKey(ValueKey('CellContent-${day.year}-${day.month}-${day.day}'));

  /// The cell of [day] where the cells have titles.
  Finder titleCell(DateTime day) => find.byWidgetPredicate(
    (widget) => widget is CalendarTitleCell && isSameDay(widget.day, day),
    description: 'the cell with titles of $day',
  );

  /// [text] in the cell of [day].
  Finder inCell(DateTime day, String text) =>
      find.descendant(of: titleCell(day), matching: find.text(text));

  /// What lies over the [cell] of a page with bars: the package stacks the
  /// markers on the day.
  Finder bars(DateTime day) => find.descendant(
    of: find.ancestor(of: cell(day), matching: find.byType(Stack)).first,
    matching: find.byType(CalendarDayBars),
  );
}
