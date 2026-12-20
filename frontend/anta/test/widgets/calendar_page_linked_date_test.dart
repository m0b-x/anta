import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:table_calendar/table_calendar.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/calendar_links.dart';
import 'package:anta/constants/fasting_calendar.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/calendar_panel_mode.dart';
import 'package:anta/models/calendar_selection_source.dart';
import 'package:anta/models/calendar_view_links.dart';
import 'package:anta/models/calendar_view_page.dart';
import 'package:anta/models/fasting_appearance.dart';
import 'package:anta/pages/calendar_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/calendar_day_cell.dart';
import 'package:anta/widgets/upcoming_agenda_view.dart';

import '../database/support/db_test_support.dart';

/// The Calendar as a linked page (`docs/calendar-linked-views-roadmap.md`
/// §4.3): it reports the month it shows and the day tapped, and follows a
/// date moved elsewhere with the month alone — the selected day stays (D23).
/// The Overview's side is a bare [LinkedDateFollower], which is all a page is
/// to the shared date. Cases that §4.8 names carry its words.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AppDatabase testDb;
  late SettingsService settings;
  late CalendarEventService service;
  late CalendarBloc bloc;
  late ImportExportBloc importExportBloc;
  late BlocObserver observer;

  /// Which of an alert's landing and the settings read came first is decided
  /// inside one pump, so it is read off the moment the page dispatched the
  /// alert's day.
  late _SelectionWitness witness;

  const calendar = CalendarViewPage.calendar;
  final en = lookupAppLocalizations(const Locale('en'));
  final today = () {
    final now = DateTime.now();
    return DateTime.utc(now.year, now.month, now.day);
  }();
  final linked = CalendarViewLinks.of([
    CalendarViewLink(calendar, CalendarViewPage.overview, period: true),
  ]);

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_calendar_linked');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    await (await AppDatabase.getInstance()).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    AppNavigator.pendingCalendarOccurrence.value = null;
    testDb = await openTestDatabase();
    settings = SettingsService.forTesting(testDb);

    service = await CalendarEventService.getInstance();
    await service.tombstoneAll();
    // A bloc takes the observer it is built with.
    observer = Bloc.observer;
    witness = _SelectionWitness();
    Bloc.observer = witness;
    bloc = CalendarBloc(service: service);
    final loaded = bloc.stream.first.timeout(const Duration(seconds: 30));
    bloc.add(const LoadCalendarEvents());
    await loaded;

    final noteRepository = NoteRepository(database: testDb);
    importExportBloc = ImportExportBloc(
      service: ImportExportService(
        noteStorage: NoteStorageService(repository: noteRepository),
        folderStorage: FolderStorageService(
          repository: FolderRepository(database: testDb),
        ),
        noteRepository: noteRepository,
      ),
    );
  });

  tearDown(() async {
    await bloc.close();
    await importExportBloc.close();
    Bloc.observer = observer;
    SettingsService.reset();
    CalendarLinks.resetConfiguration();
    await testDb.close();
  });

  /// Runs the idle tasks the page queued, then pumps [duration].
  ///
  /// The page queues its month prewarm as idle tasks whenever the focused
  /// month moves, and arms the scheduler's zero-timer for them. In this
  /// Flutter `handleEventLoopCallback` re-arms that timer when it refuses a
  /// task for its priority, so a timed pump over a queued task spins for ever
  /// while an animation is pending, and a test that ends meets the timer as
  /// pending (`calendar_alert_countdown_test.dart`, `realTime`). Run under a
  /// strategy that lets them, the queue is empty before any time elapses.
  Future<void> frame(WidgetTester tester, Duration duration) async {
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

  /// Real turns until [until] holds, each followed by the frames a tap's
  /// page or route animation needs.
  ///
  /// The bloc was built in `setUp`, a real zone, so its states reach the
  /// page's listeners only on real turns. The wait is on the page's own
  /// signal, never a count: the day panel's loads never finish under the
  /// fake clock, so nothing here can settle. Bounded; the caller's `expect`
  /// says what never came.
  Future<void> waitFor(WidgetTester tester, bool Function() until) async {
    for (var turn = 0; turn < 120; turn++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 2)),
      );
      await frame(tester, const Duration(microseconds: 1));
      if (until()) return;
      await frame(tester, const Duration(milliseconds: 16));
    }
  }

  /// Makes the page's next settings read visible: a fasting tradition no
  /// test stores, which the read configures back off. A read the page makes
  /// changes nothing else a test can see when the links it brings are
  /// unchanged — and an arrival that waits for the bloc is exactly that.
  void armSettingsRead() =>
      FastingCalendar.configure(traditions: const {FastingTradition.jewish});

  bool settingsRead() => !FastingCalendar.isEnabled;

  Future<void> pumpCalendar(
    WidgetTester tester, [
    Widget page = const CalendarPage(),
  ]) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(800, 1400);
    armSettingsRead();
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<CalendarBloc>.value(value: bloc),
          BlocProvider<ImportExportBloc>.value(value: importExportBloc),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: const Locale('en'),
          navigatorObservers: [AppNavigator.routeObserver],
          home: page,
        ),
      ),
    );
  }

  /// The page pumped and its first settings read landed.
  Future<void> openCalendar(
    WidgetTester tester, [
    Widget page = const CalendarPage(),
  ]) async {
    await pumpCalendar(tester, page);
    await waitFor(tester, settingsRead);
    expect(settingsRead(), isTrue, reason: "the page's settings read landed");
  }

  CalendarPageLoaded loaded() => bloc.state as CalendarPageLoaded;

  DateTime focused() {
    final day = loaded().focusedDay;
    return DateTime.utc(day.year, day.month, day.day);
  }

  DateTime focusedMonth() => DateTime.utc(focused().year, focused().month, 1);

  DateTime monthOf(DateTime day) => DateTime.utc(day.year, day.month, 1);

  int stamp() => CalendarLinks.stampOf(calendar);

  DateTime? shared() => CalendarLinks.dateOf(calendar);

  /// [date] moved into [month] by D21: the same day, clamped to its length.
  DateTime inMonth(DateTime date, DateTime month) {
    final last = DateTime.utc(month.year, month.month + 1, 0).day;
    return DateTime.utc(
      month.year,
      month.month,
      date.day > last ? last : date.day,
    );
  }

  /// Whether the grid's pages stand still: the package reports a page while
  /// it is still sliding in, and a tap or a second chevron before the slide
  /// ends lands on the page leaving.
  bool gridAtRest(WidgetTester tester) {
    final pages = tester.widget<PageView>(
      find.descendant(
        of: find.byType(TableCalendar<CalendarEvent>),
        matching: find.byType(PageView),
      ),
    );
    final controller = pages.controller;
    if (controller == null || !controller.hasClients) return false;
    final page = controller.page;
    return page != null &&
        page == page.roundToDouble() &&
        !controller.position.isScrollingNotifier.value;
  }

  Future<void> chevron(WidgetTester tester, IconData icon) async {
    await waitFor(tester, () => gridAtRest(tester));
    final before = loaded().focusedDay;
    await tester.tap(find.byIcon(icon));
    await waitFor(
      tester,
      () => loaded().focusedDay != before && gridAtRest(tester),
    );
    expect(loaded().focusedDay, isNot(before), reason: 'the grid paged');
  }

  Future<void> next(WidgetTester tester) =>
      chevron(tester, Icons.chevron_right_rounded);

  Future<void> previous(WidgetTester tester) =>
      chevron(tester, Icons.chevron_left_rounded);

  Future<void> goToToday(WidgetTester tester) async {
    await tester.tap(find.byTooltip(en.goToToday));
    await waitFor(
      tester,
      () => loaded().selectedDay == today && focusedMonth() == monthOf(today),
    );
  }

  Future<void> tapDay(WidgetTester tester, DateTime day) async {
    final cell = find.byWidgetPredicate(
      (w) =>
          w is CalendarDayCell &&
          !w.isOutside &&
          w.day.year == day.year &&
          w.day.month == day.month &&
          w.day.day == day.day,
    );
    await waitFor(tester, () => gridAtRest(tester));
    // The package's own detector over the grid takes the tap, so the hit
    // never reaches the cell's box itself.
    await tester.tap(cell, warnIfMissed: false);
    await waitFor(tester, () => loaded().selectedDay == day);
    expect(loaded().selectedDay, day);
  }

  TableCalendar<CalendarEvent> grid(WidgetTester tester) =>
      tester.widget<TableCalendar<CalendarEvent>>(
        find.byType(TableCalendar<CalendarEvent>),
      );

  Future<void> changeFormat(WidgetTester tester, CalendarFormat format) async {
    await tester.runAsync(() async {
      final changed = bloc.stream.first.timeout(const Duration(seconds: 10));
      bloc.add(ChangeCalendarFormat(format: format));
      await changed;
    });
  }

  final covering = find.text('covering');

  /// Pushes a page over the Calendar; under [name] the cover passes for
  /// another calendar, the one an occurrence request is then for.
  Future<void> cover(WidgetTester tester, {String? name}) async {
    unawaited(
      Navigator.of(tester.element(find.byType(CalendarPage))).push(
        MaterialPageRoute<void>(
          settings: RouteSettings(name: name),
          builder: (_) => const Scaffold(body: Text('covering')),
        ),
      ),
    );
    await waitFor(tester, () => covering.evaluate().isNotEmpty);
  }

  /// Pops the covering route and waits for the page's own read on its
  /// return, which arrives again under whatever links it brings.
  Future<void> uncover(WidgetTester tester) async {
    armSettingsRead();
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await waitFor(tester, () => covering.evaluate().isEmpty && settingsRead());
    expect(settingsRead(), isTrue, reason: "the page's read on its return");
  }

  /// The bloc selecting and focusing [day] on its own, as a created or
  /// restored event does with its start day: no call of the page's.
  Future<void> selectFromBloc(
    WidgetTester tester,
    DateTime day, {
    DateTime? focus,
  }) async {
    await tester.runAsync(() async {
      final moved = bloc.stream
          .firstWhere(
            (s) =>
                s is CalendarPageLoaded &&
                s.selectedDay == day &&
                s.focusedDay == (focus ?? day),
          )
          .timeout(const Duration(seconds: 10));
      bloc.add(
        SelectCalendarDay(
          day: day,
          focusedDay: focus ?? day,
          source: CalendarSelectionSource.navigation,
        ),
      );
      await moved;
    });
  }

  /// An Upcoming row's tap, through the agenda's own callback, which the
  /// panel hands on as it does a row's.
  Future<void> upcomingRow(WidgetTester tester, DateTime day) async {
    tester
        .widget<UpcomingAgendaView>(find.byType(UpcomingAgendaView))
        .onDaySelected(day);
    await waitFor(tester, () => loaded().selectedDay == day);
    expect(loaded().selectedDay, day);
  }

  /// A day of this month other than today, so a tap on it is a real pick.
  final otherDay = DateTime.utc(
    today.year,
    today.month,
    today.day == 10 ? 11 : 10,
  );

  testWidgets('No link stored: nothing is reported and nothing adopted', (
    tester,
  ) async {
    final epoch = CalendarLinks.epoch;
    await openCalendar(tester);

    await next(tester);
    await tapDay(tester, DateTime.utc(today.year, today.month + 1, 12));
    final focus = focused();
    final selected = loaded().selectedDay;
    await cover(tester);
    LinkedDateFollower(
      CalendarViewPage.overview,
    ).picked(DateTime.utc(today.year - 1, 5, 20));
    await uncover(tester);
    expect(focused(), focus, reason: 'nothing adopted');
    expect(loaded().selectedDay, selected);
    await goToToday(tester);

    expect(CalendarLinks.epoch, epoch, reason: 'the facade is never moved');
    expect(CalendarLinks.sharesPeriod(calendar), isFalse);
    expect(stamp(), 0);
    expect(shared(), isNull);
  });

  testWidgets('a page outside every period group adopts nothing and moves no '
      "group's date", (tester) async {
    const report = CalendarViewPage.report;
    await tester.runAsync(
      () => settings.setCalendarViewLinks(
        CalendarViewLinks.of([
          CalendarViewLink(report, CalendarViewPage.checks, period: true),
        ]),
      ),
    );
    final reportSide = LinkedDateFollower(report);
    reportSide.picked(DateTime.utc(today.year - 1, 5, 20));
    final epoch = CalendarLinks.epoch;

    await openCalendar(tester);
    expect(focusedMonth(), monthOf(today), reason: 'nothing adopted');
    await next(tester);
    await tapDay(tester, DateTime.utc(today.year, today.month + 1, 12));
    final focus = focused();
    final selected = loaded().selectedDay;

    await cover(tester);
    final date = DateTime.utc(today.year - 2, 3, 3);
    reportSide.picked(date);
    final moved = CalendarLinks.stampOf(report);
    await uncover(tester);

    expect(focused(), focus, reason: 'nothing adopted');
    expect(loaded().selectedDay, selected);
    expect(CalendarLinks.sharesPeriod(calendar), isFalse);
    expect(CalendarLinks.stampOf(report), moved);
    expect(CalendarLinks.dateOf(report), date);
    expect(CalendarLinks.epoch, epoch);
  });

  testWidgets('The links row changes while the page is covered: it arrives '
      'again after its own read', (tester) async {
    await openCalendar(tester);
    await next(tester);
    final month = DateTime.utc(today.year, today.month + 1, 1);

    await cover(tester);
    // Through the DAO, as a sync or a restore writes it: nothing republishes.
    await tester.runAsync(
      () => testDb.userSettingsDao.setValue(
        SettingsKeys.calendarViewLinks,
        linked.encode(),
      ),
    );
    expect(CalendarLinks.sharesPeriod(calendar), isFalse);
    await uncover(tester);

    expect(CalendarLinks.sharesPeriod(calendar), isTrue);
    expect(focusedMonth(), month);
    expect(shared(), inMonth(today, month));
  });

  testWidgets('No link stored: a change of format leaves the grid where the '
      'package put it, as before', (tester) async {
    await openCalendar(tester);
    await next(tester);
    await previous(tester);
    final first = DateTime.utc(today.year, today.month, 1);
    expect(focused(), first, reason: 'a page back lands on the 1st');

    await changeFormat(tester, CalendarFormat.week);
    await waitFor(
      tester,
      () => grid(tester).calendarFormat == CalendarFormat.week,
    );

    expect(grid(tester).calendarFormat, CalendarFormat.week);
    expect(focused(), first);
    expect(stamp(), 0);
  });

  group('linked to the Overview by its period', () {
    late LinkedDateFollower overviewSide;

    setUp(() async {
      await settings.setCalendarViewLinks(linked);
      overviewSide = LinkedDateFollower(CalendarViewPage.overview);
    });

    testWidgets('A fresh page opens, nobody moved the date: its own month, '
        'nothing reported, opened or revealed', (tester) async {
      await openCalendar(tester);
      expect(focusedMonth(), monthOf(today));
      expect(stamp(), 0);

      // A page sits on its opening default and another route is pushed over
      // it and popped: nothing is reported.
      await cover(tester);
      await uncover(tester);
      expect(focusedMonth(), monthOf(today));
      expect(stamp(), 0);
      expect(shared(), isNull);
    });

    testWidgets('A fresh page opens after a move: it adopts the month and the '
        'selected day stays (D23)', (tester) async {
      final date = DateTime.utc(today.year - 1, 5, 20);
      overviewSide.picked(date);
      final moved = stamp();

      await openCalendar(tester);
      await waitFor(tester, () => focusedMonth() == monthOf(date));

      expect(focusedMonth(), monthOf(date));
      expect(loaded().selectedDay, today);
      expect(stamp(), moved, reason: 'adopting is never a report');
      expect(shared(), date);
    });

    testWidgets('a date arriving on a reveal moves the month alone: the '
        'selected day and the panel stay (D23)', (tester) async {
      await openCalendar(tester);
      await tapDay(tester, otherDay);

      await cover(tester);
      final date = DateTime.utc(today.year + 1, 2, 3);
      overviewSide.picked(date);
      final moved = stamp();
      await uncover(tester);
      await waitFor(tester, () => focusedMonth() == monthOf(date));

      expect(focusedMonth(), monthOf(date));
      expect(loaded().selectedDay, otherDay);
      expect(stamp(), moved);
      expect(shared(), date);
    });

    testWidgets('a chevron step reports its month, the date keeping its '
        'place (D21)', (tester) async {
      await openCalendar(tester);

      await next(tester);

      final month = DateTime.utc(today.year, today.month + 1, 1);
      expect(focusedMonth(), month);
      expect(shared(), inMonth(today, month));
      expect(overviewSide.arrive(), isA<LinkedDateAdopt>());
    });

    testWidgets('a tapped day is the date; a tap on today makes it none', (
      tester,
    ) async {
      await openCalendar(tester);

      await tapDay(tester, otherDay);
      expect(shared(), otherDay);

      await tapDay(tester, today);
      expect(shared(), isNull);
    });

    testWidgets('A page steps back onto the unit holding today: the date is '
        'none and the others go home (D33)', (tester) async {
      await openCalendar(tester);
      await next(tester);
      expect(shared(), isNotNull);

      await previous(tester);

      // The package focuses the 1st of the month it pages to: the month is
      // today's, so the unit holds today whatever day it focuses.
      expect(focusedMonth(), monthOf(today));
      expect(shared(), isNull);
      expect(overviewSide.arrive(), isA<LinkedDateGoHome>());
    });

    testWidgets('Today pressed on one page: every page of the group goes '
        'home, the Calendar\'s own home shown as an arrival', (tester) async {
      await openCalendar(tester);
      await next(tester);
      await next(tester);
      final moved = stamp();

      await goToToday(tester);

      expect(focusedMonth(), monthOf(today));
      expect(shared(), isNull);
      expect(stamp(), moved + 1, reason: 'Today alone moved the date');
      expect(overviewSide.arrive(), isA<LinkedDateGoHome>());
    });

    testWidgets('Today pressed on another page brings the focus back to '
        'today\'s month; the selected day stays (D23)', (tester) async {
      await openCalendar(tester);
      await next(tester);
      await tapDay(tester, DateTime.utc(today.year, today.month + 1, 12));
      final picked = loaded().selectedDay;

      await cover(tester);
      overviewSide.wentHome();
      final moved = stamp();
      await uncover(tester);
      await waitFor(tester, () => focusedMonth() == monthOf(today));

      expect(focusedMonth(), monthOf(today));
      expect(loaded().selectedDay, picked);
      expect(stamp(), moved);
      expect(shared(), isNull);
    });

    testWidgets('an occurrence request wins over the date and is itself the '
        'date (D25)', (tester) async {
      overviewSide.picked(DateTime.utc(today.year - 1, 5, 20));
      final target = DateTime.utc(today.year, today.month, today.day + 3);

      await openCalendar(tester, CalendarPage(initialDay: target));
      await waitFor(tester, () => loaded().selectedDay == target);

      expect(loaded().selectedDay, target);
      expect(focusedMonth(), monthOf(target));
      expect(shared(), target);
    });

    testWidgets('The grid format changes: the new one shows the unit holding '
        'the date; the date stays', (tester) async {
      final date = DateTime.utc(today.year, today.month + 1, 10);
      overviewSide.picked(date);
      await openCalendar(tester);
      await waitFor(tester, () => focusedMonth() == monthOf(date));
      // A step away and back leaves the focus on the month's 1st, whose week
      // does not hold the date; the step back moved the date into the month
      // by D21, onto itself.
      await next(tester);
      await previous(tester);
      expect(focused(), monthOf(date));
      expect(shared(), date);
      final moved = stamp();

      await changeFormat(tester, CalendarFormat.week);
      await waitFor(tester, () => focused() == date);

      expect(focused(), date, reason: 'the week shown holds the date');
      expect(shared(), date);
      expect(stamp(), moved);
    });

    testWidgets('The grid format changes at rest: the new one shows the week '
        'holding today; the date stays none', (tester) async {
      await openCalendar(tester);
      await next(tester);
      await previous(tester);
      expect(focused(), monthOf(today));
      expect(shared(), isNull);
      final moved = stamp();

      await changeFormat(tester, CalendarFormat.week);
      await waitFor(tester, () => _holds(_mondayWeekOf(focused()), today));

      expect(
        _holds(_mondayWeekOf(focused()), today),
        isTrue,
        reason: 'the week shown holds today',
      );
      expect(shared(), isNull);
      expect(stamp(), moved);
    });

    testWidgets('the two-weeks format reports the pair of weeks the grid '
        "pages by: a step keeps the date's place in it (D21)", (tester) async {
      await openCalendar(tester);
      await changeFormat(tester, CalendarFormat.twoWeeks);
      await waitFor(
        tester,
        () => grid(tester).calendarFormat == CalendarFormat.twoWeeks,
      );
      expect(shared(), isNull, reason: 'a change of format is no move');

      await next(tester);

      final date = DateTime.utc(today.year, today.month, today.day + 14);
      expect(shared(), date);
      expect(overviewSide.arrive(), LinkedDateAdopt(date));
    });

    testWidgets('A link is made while a page sits on another month: the page '
        'revealed first says where it stands', (tester) async {
      await tester.runAsync(
        () => settings.setCalendarViewLinks(CalendarViewLinks.none),
      );
      await openCalendar(tester);
      await next(tester);
      expect(stamp(), 0);

      await cover(tester);
      await tester.runAsync(() => settings.setCalendarViewLinks(linked));
      await uncover(tester);

      final month = DateTime.utc(today.year, today.month + 1, 1);
      expect(focusedMonth(), month);
      expect(shared(), inMonth(today, month));
    });

    testWidgets('A link is made while the Calendar has another day of its own '
        'month selected: the group starts on that day', (tester) async {
      await tester.runAsync(
        () => settings.setCalendarViewLinks(CalendarViewLinks.none),
      );
      await openCalendar(tester);
      await tapDay(tester, otherDay);
      expect(stamp(), 0);

      await cover(tester);
      await tester.runAsync(() => settings.setCalendarViewLinks(linked));
      await uncover(tester);

      expect(shared(), otherDay);
      expect(focusedMonth(), monthOf(today));
      expect(loaded().selectedDay, otherDay);
      expect(overviewSide.arrive(), LinkedDateAdopt(otherDay));
    });

    testWidgets('A link is removed: the date is cleared and the page stays '
        'where it is', (tester) async {
      final date = DateTime.utc(today.year - 1, 5, 20);
      overviewSide.picked(date);
      await openCalendar(tester);
      await waitFor(tester, () => focusedMonth() == monthOf(date));
      expect(focusedMonth(), monthOf(date));

      await cover(tester);
      await tester.runAsync(
        () => settings.setCalendarViewLinks(CalendarViewLinks.none),
      );
      await uncover(tester);

      expect(focusedMonth(), monthOf(date));
      expect(shared(), isNull);
      expect(stamp(), 0);
    });

    testWidgets('An alert\'s tap opens the Calendar before any page has read '
        'the links: the alert\'s day is the date, landing first', (
      tester,
    ) async {
      // Stored, but no page has read them yet.
      CalendarLinks.resetConfiguration();
      final target = DateTime.utc(today.year, today.month, today.day + 3);

      await pumpCalendar(tester, CalendarPage(initialDay: target));
      await waitFor(tester, () => settingsRead() && shared() == target);

      expect(
        witness.linksReadAtSelection.first,
        isFalse,
        reason: 'the alert landed before the settings read',
      );
      expect(CalendarLinks.sharesPeriod(calendar), isTrue);
      expect(shared(), target);
      expect(loaded().selectedDay, target);
      expect(focusedMonth(), monthOf(target));
      expect(overviewSide.arrive(), LinkedDateAdopt(target));
    });

    testWidgets('A date in a week format is placed again when the settings '
        'read brings another first day of the week', (tester) async {
      // A Sunday: the Monday week of the Saturday before it holds it, the
      // Sunday week does not.
      final june = DateTime.utc(today.year - 1, 6, 1);
      final sunday = DateTime.utc(
        june.year,
        june.month,
        june.day + (DateTime.sunday - june.weekday) % 7,
      );
      final saturday = DateTime.utc(sunday.year, sunday.month, sunday.day - 1);
      await tester.runAsync(() async {
        await settings.setCalendarWeekStart(CalendarWeekStart.sunday);
        bloc.add(const ChangeCalendarFormat(format: CalendarFormat.week));
        bloc.add(ChangeFocusedDay(focusedDay: saturday));
        await bloc.stream
            .firstWhere(
              (s) =>
                  s is CalendarPageLoaded &&
                  s.format == CalendarFormat.week &&
                  s.focusedDay == saturday,
            )
            .timeout(const Duration(seconds: 10));
      });
      overviewSide.picked(sunday);
      final moved = stamp();

      await openCalendar(tester);
      await waitFor(tester, () => _holds(_sundayWeekOf(focused()), sunday));

      expect(
        _holds(_sundayWeekOf(focused()), sunday),
        isTrue,
        reason: 'the week shown, from Sunday, holds the date',
      );
      expect(shared(), sunday);
      expect(stamp(), moved, reason: 'placing it again is no move');
    });

    testWidgets('A link that shares filters only: nothing is reported and '
        'nothing adopted', (tester) async {
      await tester.runAsync(
        () => settings.setCalendarViewLinks(
          CalendarViewLinks.of([
            CalendarViewLink(
              calendar,
              CalendarViewPage.overview,
              filters: true,
            ),
          ]),
        ),
      );
      overviewSide.picked(DateTime.utc(today.year - 1, 5, 20));
      await openCalendar(tester);
      expect(CalendarLinks.sharesPeriod(calendar), isFalse);
      expect(focusedMonth(), monthOf(today), reason: 'nothing adopted');

      await next(tester);
      await tapDay(tester, DateTime.utc(today.year, today.month + 1, 12));
      await cover(tester);
      overviewSide.wentHome();
      await uncover(tester);

      expect(
        focusedMonth(),
        DateTime.utc(today.year, today.month + 1, 1),
        reason: 'the page stays where the user moved it',
      );
      expect(stamp(), 0);
      expect(shared(), isNull);
    });

    testWidgets('the week the keyboard forces is layout: a step under it '
        "reports the stored format's month", (tester) async {
      await openCalendar(tester);
      tester.view.viewInsets = const FakeViewPadding(bottom: 320);
      await frame(tester, Duration.zero);
      expect(grid(tester).calendarFormat, CalendarFormat.week);
      expect(loaded().format, CalendarFormat.month);

      // A week at a time, until the week paged to lies in the next month.
      for (var step = 0; step < 6 && focusedMonth() == monthOf(today); step++) {
        await next(tester);
      }

      final month = focusedMonth();
      expect(month, isNot(monthOf(today)));
      expect(shared(), inMonth(today, month));
      final moved = stamp();

      tester.view.resetViewInsets();
      await waitFor(
        tester,
        () => grid(tester).calendarFormat == CalendarFormat.month,
      );
      expect(grid(tester).calendarFormat, CalendarFormat.month);
      expect(stamp(), moved, reason: 'the grid coming back moves nothing');
    });

    testWidgets('An Upcoming row tapped is a tapped day (D21): in the month '
        'shown that day is the date; in another month that day, not the '
        "date's old place there", (tester) async {
      await tester.runAsync(
        () => settings.setCalendarPanelMode(CalendarPanelMode.upcoming),
      );
      await openCalendar(tester);
      await waitFor(
        tester,
        () => find.byType(UpcomingAgendaView).evaluate().isNotEmpty,
      );

      await upcomingRow(tester, otherDay);
      expect(shared(), otherDay);

      final later = DateTime.utc(today.year, today.month + 1, 12);
      await upcomingRow(tester, later);
      expect(focusedMonth(), monthOf(later));
      expect(shared(), later);

      // A row on the day already selected changes no state in the bloc:
      // only the panel's call says it.
      overviewSide.picked(DateTime.utc(later.year, later.month, 20));
      await upcomingRow(tester, later);
      expect(shared(), later);
    });

    testWidgets('An event created on another month while a page covers the '
        'Calendar: nothing moves under the cover; on the way back the date is '
        "the event's day", (tester) async {
      await openCalendar(tester);
      final before = stamp();

      await cover(tester);
      final start = DateTime.utc(today.year, today.month + 2, 5);
      await selectFromBloc(tester, start);
      expect(stamp(), before, reason: 'nothing is said under a cover');
      expect(shared(), isNull);

      await uncover(tester);
      expect(shared(), start);
      expect(focusedMonth(), monthOf(start));
      expect(loaded().selectedDay, start);
      expect(overviewSide.arrive(), LinkedDateAdopt(start));
    });

    testWidgets('An event created under a cover while another page moved the '
        'date: on the way back the Calendar adopts that date, and a later emit '
        'of the same selection picks nothing (D23)', (tester) async {
      await openCalendar(tester);

      await cover(tester);
      final start = DateTime.utc(today.year, today.month + 2, 5);
      await selectFromBloc(tester, start);
      final date = DateTime.utc(start.year, start.month, 20);
      overviewSide.picked(date);
      final moved = stamp();
      await uncover(tester);

      expect(shared(), date);
      expect(stamp(), moved, reason: 'adopting is never a report');
      expect(focusedMonth(), monthOf(date));
      expect(loaded().selectedDay, start);

      await selectFromBloc(tester, start, focus: date);
      expect(shared(), date);
      expect(stamp(), moved);
    });

    testWidgets('A fresh page on a place kept from earlier in the session says '
        'where it stands: the day selected there', (tester) async {
      final kept = DateTime.utc(today.year, today.month + 2, 5);
      await selectFromBloc(tester, kept);

      await openCalendar(tester);

      expect(focusedMonth(), monthOf(kept));
      expect(loaded().selectedDay, kept);
      expect(shared(), kept);
      expect(overviewSide.arrive(), LinkedDateAdopt(kept));
    });

    testWidgets("A fresh page on today's month with today selected: its "
        'opening default moves nobody', (tester) async {
      await selectFromBloc(
        tester,
        DateTime.utc(today.year, today.month + 2, 5),
      );
      await selectFromBloc(tester, today);

      await openCalendar(tester);

      expect(focusedMonth(), monthOf(today));
      expect(stamp(), 0);
      expect(shared(), isNull);
    });

    testWidgets('An occurrence request left standing for another calendar '
        'costs no adoption: the date is adopted on the next arrival', (
      tester,
    ) async {
      await openCalendar(tester);

      await cover(tester, name: AppNavigator.occurrenceCalendarRouteName);
      final date = DateTime.utc(today.year - 1, 5, 20);
      overviewSide.picked(date);
      final moved = stamp();
      AppNavigator.pendingCalendarOccurrence.value = (
        day: DateTime.utc(today.year, today.month, today.day + 3),
        eventId: null,
      );
      await uncover(tester);
      expect(AppNavigator.pendingCalendarOccurrence.value, isNotNull);
      expect(focusedMonth(), monthOf(today), reason: 'the request still waits');

      // The calendar the request was for served it.
      AppNavigator.pendingCalendarOccurrence.value = null;
      await cover(tester);
      await uncover(tester);
      await waitFor(tester, () => focusedMonth() == monthOf(date));

      expect(focusedMonth(), monthOf(date));
      expect(shared(), date);
      expect(stamp(), moved);
    });

    group('before the bloc has loaded', () {
      setUp(() async {
        await bloc.close();
        bloc = CalendarBloc(service: service);
      });

      Future<void> load(WidgetTester tester) => tester.runAsync(() async {
        final loaded = bloc.stream
            .firstWhere((state) => state is CalendarPageLoaded)
            .timeout(const Duration(seconds: 30));
        bloc.add(const LoadCalendarEvents());
        await loaded;
      });

      testWidgets('A waiting adoption survives the settings read that lands '
          'before the bloc has loaded', (tester) async {
        final date = DateTime.utc(today.year - 1, 5, 20);
        overviewSide.picked(date);
        final moved = stamp();

        await openCalendar(tester);
        expect(bloc.state, isNot(isA<CalendarPageLoaded>()));

        await load(tester);
        await waitFor(tester, () => focusedMonth() == monthOf(date));

        expect(focusedMonth(), monthOf(date));
        expect(loaded().selectedDay, today);
        expect(stamp(), moved, reason: 'adopting is never a report');
        expect(shared(), date);
      });

      testWidgets('An alert\'s tap opens the Calendar before any page has '
          'read the links: the alert\'s day is the date, the read first', (
        tester,
      ) async {
        CalendarLinks.resetConfiguration();
        final target = DateTime.utc(today.year, today.month, today.day + 3);

        await openCalendar(tester, CalendarPage(initialDay: target));
        expect(CalendarLinks.sharesPeriod(calendar), isTrue);
        expect(bloc.state, isNot(isA<CalendarPageLoaded>()));
        expect(stamp(), 0, reason: 'nobody moved the date yet');

        await load(tester);
        await waitFor(tester, () => loaded().selectedDay == target);

        expect(
          witness.linksReadAtSelection.first,
          isTrue,
          reason: 'the settings read landed before the alert',
        );
        expect(shared(), target);
        expect(loaded().selectedDay, target);
        expect(focusedMonth(), monthOf(target));
        expect(overviewSide.arrive(), LinkedDateAdopt(target));
      });
    });
  });
}

/// Whether the Calendar's links had been read each time the page dispatched
/// a selection, in order.
final class _SelectionWitness extends BlocObserver {
  final List<bool> linksReadAtSelection = [];

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    if (event is SelectCalendarDay) {
      linksReadAtSelection.add(
        CalendarLinks.sharesPeriod(CalendarViewPage.calendar),
      );
    }
  }
}

typedef _Week = ({DateTime first, DateTime last});

_Week _weekOf(DateTime day, int startWeekday) {
  final first = DateTime.utc(
    day.year,
    day.month,
    day.day - (day.weekday - startWeekday) % 7,
  );
  return (
    first: first,
    last: DateTime.utc(first.year, first.month, first.day + 6),
  );
}

_Week _mondayWeekOf(DateTime day) => _weekOf(day, DateTime.monday);

_Week _sundayWeekOf(DateTime day) => _weekOf(day, DateTime.sunday);

bool _holds(_Week week, DateTime day) =>
    !day.isBefore(week.first) && !day.isAfter(week.last);
