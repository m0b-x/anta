import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/database/database.dart' show AppDatabase;
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/alert_payload.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/event_alert.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/pages/calendar_check_detail_page.dart';
import 'package:anta/pages/calendar_checks_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_check_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/check_open_notice.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_wide_commands.dart';
import 'package:anta/services/text_zoom.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/widgets/column_empty_state.dart';
import 'package:anta/widgets/shell_search_field.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import 'support/calendar_check_editor_robot.dart';
import 'support/shell_harness.dart';

/// A calendar bloc kept from the event store, which a widget test under
/// FakeAsync must not open.
class _QuietCalendarBloc extends CalendarBloc {
  _QuietCalendarBloc()
    : super(service: Completer<CalendarEventService>().future);

  @override
  void add(CalendarPageEvent event) {
    if (event is LoadCalendarEvents || event is RefreshCalendarView) return;
    super.add(event);
  }
}

/// Checks in the Mac's window: its list in the list column with a check beside
/// it, how that one leaves, and the calendar over both
/// (`docs/macos-overview.md`, V1, V21, V31 and V32).
void main() {
  const checks = NavDestination(NavDestinationKind.calendarChecks);
  const list = ShellColumn.list;
  const detail = ShellColumn.detail;
  final now = DateTime(2026, 12, 7, 10);

  late _QuietCalendarBloc calendar;
  late AppDatabase db;
  late ShellHarness shell;

  CalendarCheck checkNamed(String id, String name) => CalendarCheck(
    id: id,
    name: name,
    rules: const [CheckRule(target: 3)],
    createdAt: DateTime.utc(2026, 1, 1),
  );

  void keep(List<CalendarCheck> checks) =>
      CalendarChecks.updateCache(List.unmodifiable(checks));

  final cardio = checkNamed('cardio', 'Cardio');
  final swim = checkNamed('swim', 'Swim');

  setUpAll(loadGoldenFonts);

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarChecks.resetCache();
    CheckOpenNotice.instance.clearForTesting();
    CheckOpenNotice.instance.clock = () => now;
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    calendar = _QuietCalendarBloc();
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(
      CalendarPageLoaded(
        allEvents: [
          CalendarEvent(
            id: 'e-gym',
            title: 'Gym',
            categoryId: 'gym',
            startDate: DateTime.utc(2026, 1, 1),
            rule: const DailyRecurrence(),
          ),
        ],
        focusedDay: DateTime.utc(2026, 12, 7),
        selectedDay: DateTime.utc(2026, 12, 7),
      ),
    );
    keep([cardio, swim]);
    shell = ShellHarness();
  });

  tearDown(() async {
    CheckOpenNotice.instance.clearForTesting();
    AppNavigator.pendingCalendarOccurrence.value = null;
    await calendar.close();
    CalendarChecks.resetCache();
    SettingsService.reset();
    await db.close();
  });

  /// Drift answers on futures `FakeAsync` alone never completes, so real
  /// time and pumped frames are interleaved.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
    await tester.pumpAndSettle();
  }

  Future<void> openChecks(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double zoom = 1,
  }) async {
    await shell.pump(
      tester,
      surface: surface,
      locale: locale,
      leadingInset: const AlwaysStoppedAnimation(79),
      builder: (context, child) => BlocProvider<CalendarBloc>.value(
        value: calendar,
        child: MediaQuery.withClampedTextScaling(
          minScaleFactor: zoom,
          maxScaleFactor: zoom,
          child: child!,
        ),
      ),
    );
    unawaited(
      shell.open(
        checks,
        page: CalendarChecksPage.forTesting(
          service: CalendarCheckReportService(),
          checks: _Store(),
          clock: () => now,
          sliceClock: () => Duration.zero,
        ),
      ),
    );
    await settle(tester);
  }

  Finder row(String id) =>
      find.bySemanticsIdentifier(SemanticsIds.checksRow(id));
  Finder noneOpen() => find.bySemanticsIdentifier(SemanticsIds.checksNoneOpen);

  Future<void> pick(WidgetTester tester, String id) async {
    await tester.tap(row(id));
    await settle(tester);
  }

  List<String> checksShown() => [
    for (final element in find.byType(CalendarCheckDetailPage).evaluate())
      (element.widget as CalendarCheckDetailPage).id,
  ];

  /// Lays a stand-in for the calendar of `AppNavigator.toCalendarOccurrence`
  /// over the check, as a click on one of its events asks for it.
  Future<void> coverByCalendar(WidgetTester tester) async {
    unawaited(
      AppNavigator.rootPush<void>(
        const StubPage('calendar'),
        kind: UnstampedPage.occurrence,
        from: detail,
      ),
    );
    await settle(tester);
  }

  testWidgets('the list has the list column and nothing beside it, no search '
      'field of the notes, and a check stands beside it, the next in its '
      'place', (tester) async {
    await openChecks(tester);
    expect(shell.controller.section, checks);
    expect(shell.controller.listsNotes, isFalse);
    expect(tester.getSize(find.byType(CalendarChecksPage)).width, 300);
    expect(find.byType(ShellSearchField), findsNothing);
    final l10n = AppLocalizations.of(tester.element(noneOpen()))!;
    final none = tester.widget<ColumnEmptyState>(
      find.descendant(of: noneOpen(), matching: find.byType(ColumnEmptyState)),
    );
    expect(
      (none.icon, none.text),
      (Icons.fact_check_outlined, l10n.noCheckOpen),
    );

    await pick(tester, 'cardio');
    expect(checksShown(), ['cardio']);
    expect(noneOpen(), findsNothing);
    await pick(tester, 'swim');
    expect(checksShown(), ['swim']);
    expect(shell.controller.stackOf(list), hasLength(1));
    expect(shell.controller.stackOf(detail), hasLength(1));
    expect(AppNavigator.routeObserver.pageRoutes, hasLength(1));
    expect(AppNavigator.canGoBack, isFalse);
    // What the next launch opens: the list, for a check is no place.
    expect(shell.history.stack, [checks]);
  });

  testWidgets('a check deleted elsewhere leaves the detail empty, and what '
      'lies over the window stays', (tester) async {
    await openChecks(tester);
    await pick(tester, 'cardio');
    unawaited(
      showDialog<void>(
        context: tester.element(find.byType(CalendarCheckDetailPage)),
        builder: (_) => const Text('a question'),
      ),
    );
    await settle(tester);
    keep([swim]);
    await settle(tester);
    expect(find.text('a question'), findsOneWidget);
    expect(shell.controller.section, checks);
    expect(shell.controller.stackOf(detail), isEmpty);
    shell.navigator.pop();
    await settle(tester);
    expect(noneOpen(), findsOneWidget);
    expect(row('swim'), findsOneWidget);
    expect(row('cardio'), findsNothing);
  });

  testWidgets('a copy that was saved leaves the list alone, with both on it', (
    tester,
  ) async {
    await openChecks(tester);
    await pick(tester, 'cardio');
    await tester.tap(find.bySemanticsIdentifier(SemanticsIds.checkDetailMore));
    await settle(tester);
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.checkDetailDuplicate),
    );
    await settle(tester);
    await CheckEditorRobot(tester).save();
    await settle(tester);
    expect(CalendarChecks.all, hasLength(3));
    expect(checksShown(), isEmpty);
    expect(noneOpen(), findsOneWidget);
    expect(shell.controller.section, checks);
    expect(find.byType(CalendarChecksPage), findsOneWidget);
    expect(AppNavigator.routeObserver.pageRoutes, hasLength(1));
  });

  testWidgets('a check beside its list leaves the asking to that one: one ask '
      'a resume, and one when a page over both goes', (tester) async {
    final previous = Bloc.observer;
    final asks = _Asks();
    Bloc.observer = asks;
    addTearDown(() => Bloc.observer = previous);
    await openChecks(tester);
    await pick(tester, 'cardio');
    asks.count = 0;
    Future<void> resume() async {
      tester.binding
        ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
        ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await settle(tester);
    }

    await resume();
    expect(asks.count, 1);
    await coverByCalendar(tester);
    await resume();
    expect(asks.count, 1, reason: 'both are covered');
    await AppNavigator.goBack();
    await settle(tester);
    expect(asks.count, 2);
    unawaited(shell.open(overWindowPlace));
    await settle(tester);
    shell.navigator.pop();
    await settle(tester);
    expect(asks.count, 3);
  });

  for (final width in [1280.0, 700.0]) {
    testWidgets('the calendar over a check has the list too at '
        '${width.toInt()}, and ⌘[ leads back to both; to the list alone '
        'where the check was deleted meanwhile', (tester) async {
      await openChecks(tester, surface: Size(width, 480));
      addTearDown(
        AppCommands.instance.publishBase(
          appWideCommands(window: MacWindow.instance, zoom: TextZoom.instance),
        ),
      );
      await pick(tester, 'cardio');
      final page = tester.element(find.byType(CalendarChecksPage));

      for (final isDeleted in [false, true]) {
        await coverByCalendar(tester);
        final start = width < ShellMetrics.foldWidth
            ? 0.0
            : ShellMetrics.sidebarZoneWidth + ShellMetrics.columnHairline;
        expect(
          tester.getRect(find.text('page calendar')).left,
          greaterThanOrEqualTo(start),
        );
        expect(
          tester.getRect(
            find.ancestor(
              of: find.text('page calendar'),
              matching: find.byType(StubPage),
            ),
          ),
          Rect.fromLTRB(start, 0, width, 480),
        );
        expect(find.byType(CalendarChecksPage), findsNothing);
        expect(checksShown(), isEmpty);
        expect(shell.controller.section, checks);
        expect(shell.history.stack, [checks]);
        if (isDeleted) {
          keep([swim]);
          await settle(tester);
          expect(find.text('page calendar'), findsOneWidget);
          expect(shell.controller.stackOf(detail), hasLength(1));
        }

        AppCommands.instance.invoke(AppCommandId.goBack);
        await settle(tester);
        expect(find.text('page calendar'), findsNothing);
        expect(
          tester.element(find.byType(CalendarChecksPage)),
          same(page),
          reason: 'the list is the one it was',
        );
        expect(checksShown(), isDeleted ? isEmpty : ['cardio']);
      }
      expect(noneOpen(), findsOneWidget);
      expect(AppNavigator.canGoBack, isFalse);
    });
  }

  testWidgets("its own row, and the platform's tap on a check, take the "
      'calendar off the list, and the tap opens its check', (tester) async {
    await openChecks(tester);
    await pick(tester, 'cardio');
    await coverByCalendar(tester);
    unawaited(shell.open(checks));
    await settle(tester);
    expect(find.text('page calendar', skipOffstage: false), findsNothing);
    expect(checksShown(), ['cardio'], reason: 'the detail keeps its check');

    await coverByCalendar(tester);
    unawaited(
      AppNavigator.toCalendarChecksFromPlatform(
        publish: () => CheckOpenNotice.instance.publish(
          AlertPayload(
            database: 'gym_notes',
            eventId: '',
            alertId: 'c1',
            dayUtcMs: DateTime.utc(2026, 12, 7).millisecondsSinceEpoch,
            osId: 12,
            mode: AlertMode.notify,
            title: 'Swim',
            timeLabel: '20:00',
            categoryId: 'gym',
            isDigest: true,
            page: AlertPayload.checksPage,
            checkId: 'swim',
          ),
          activeDatabase: 'gym_notes',
        ),
      ),
    );
    await settle(tester);
    expect(checksShown(), ['swim']);
    expect(shell.controller.stackOf(detail), hasLength(1));
    expect(AppNavigator.routeObserver.pageRoutes, hasLength(1));
  });

  for (final language in ['en', 'de', 'ro']) {
    testWidgets('the empty detail has room at 2.0 in $language, 700 wide and '
        '480 high', (tester) async {
      await openChecks(
        tester,
        surface: const Size(700, 480),
        locale: Locale(language),
        zoom: 2,
      );
      final l10n = lookupAppLocalizations(Locale(language));
      final said = tester.getRect(find.text(l10n.noCheckOpen));
      final page = tester.getRect(noneOpen());
      expect(page.expandToInclude(said), page);
      expect(tester.takeException(), isNull);
    });
  }
}

/// The store of checks as far as a copy goes.
class _Store extends Fake implements CalendarCheckService {
  @override
  Future<CalendarCheck?> create(CalendarCheck draft) async {
    final check = draft.copyWith(id: 'copy');
    CalendarChecks.updateCache(
      List.unmodifiable([...CalendarChecks.all, check]),
    );
    return check;
  }
}

/// Counts how often the list was asked again ([CalendarChecksBloc.askAgain]).
class _Asks extends BlocObserver {
  int count = 0;

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    if (event is ChecksResumed || event is ChecksDayChanged) count++;
  }
}
