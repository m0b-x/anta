import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/category_kinds.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart' show AppDatabase;
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/recurrence_rule.dart';
import 'package:anta/pages/calendar_check_detail_page.dart';
import 'package:anta/pages/calendar_checks_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/calendar_check_report_service.dart';
import 'package:anta/services/calendar_check_service.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/calendar_check_labels.dart';
import 'package:anta/utils/report_labels.dart';
import 'package:anta/widgets/calendar_check_period_sheet.dart';
import 'package:anta/widgets/form_rows.dart';

import '../database/support/db_test_support.dart';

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

/// Counts the list bloc's asks ([CalendarChecksBloc.askAgain]'s two
/// events) from the bloc's own event stream.
class _AskCounter extends BlocObserver {
  var count = 0;

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    if (bloc is CalendarChecksBloc &&
        (event is ChecksResumed || event is ChecksDayChanged)) {
      count++;
    }
  }
}

/// A store that takes every save and publishes it through the facade as the
/// real one does, with no database under the widget tests' fake clock.
class _PublishingStore implements CalendarCheckService {
  @override
  Future<bool> save(CalendarCheck check) async {
    if (CalendarChecks.byId(check.id) == null) return false;
    CalendarChecks.updateCache(
      List.unmodifiable([
        for (final live in CalendarChecks.all)
          live.id == check.id ? check : live,
      ]),
    );
    return true;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Counts the routes that leave the navigator.
class _LeaveCounter extends NavigatorObserver {
  var count = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) => count++;

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) =>
      count++;
}

/// A check's page, the shell (`docs/calendar-checks-roadmap.md` S4a): the
/// check's name as the bar's heading, the leave when the check is gone —
/// on top, covered, or already popping — the asks it makes for the covered
/// Checks page, and the German bar at 2.0. The route that opens it is
/// pinned beside the navigator's other calendar routes
/// (`app_navigator_calendar_switch_test.dart`).
void main() {
  late _QuietCalendarBloc calendar;
  late ImportExportBloc importExport;
  late AppDatabase db;
  late _LeaveCounter leaves;

  final en = AppLocalizationsEn();
  final now = DateTime(2026, 12, 7, 10); // a Monday

  final gym = CalendarEvent(
    id: 'e-gym',
    title: 'Gym',
    categoryId: 'gym',
    startDate: DateTime.utc(2025, 1, 1),
    rule: const DailyRecurrence(),
  );

  var created = 0;
  CalendarCheck check(String id, {String name = ''}) => CalendarCheck(
    id: id,
    name: name,
    period: TargetPeriod.week,
    rules: const [CheckRule(target: 3)],
    sortOrder: created,
    createdAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: created++)),
  );
  final named = check('named', name: 'Leg day');
  final unnamed = check('unnamed');

  void seed(List<CalendarCheck> checks) =>
      CalendarChecks.updateCache(List.unmodifiable(checks));

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
    CalendarChecks.resetCache();
    db = await openTestDatabase();
    SettingsService.forTesting(db);
    final notes = NoteRepository(database: db);
    importExport = ImportExportBloc(
      service: ImportExportService(
        noteStorage: NoteStorageService(repository: notes),
        folderStorage: FolderStorageService(
          repository: FolderRepository(database: db),
        ),
        noteRepository: notes,
      ),
    );
    calendar = _QuietCalendarBloc();
    // ignore: invalid_use_of_visible_for_testing_member
    calendar.emit(
      CalendarPageLoaded(
        allEvents: [gym],
        focusedDay: DateTime.utc(2026, 12, 7),
        selectedDay: DateTime.utc(2026, 12, 7),
      ),
    );
    leaves = _LeaveCounter();
    seed([named, unnamed]);
  });

  tearDown(() async {
    await calendar.close();
    await importExport.close();
    CalendarChecks.resetCache();
    SettingsService.reset();
    await db.close();
  });

  Finder byId(String id) => find.bySemanticsIdentifier(id);

  /// Drift answers on futures `FakeAsync` alone never completes, so real
  /// time and pumped frames are interleaved, as the settings suites do.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  /// The Checks page alone, as the first route. [settings] that never
  /// resolve keep its bloc — and so the check's page — loading.
  Future<void> openChecks(
    WidgetTester tester, {
    Locale locale = const Locale('en'),
    double? textScale,
    Size surface = const Size(360, 780),
    FutureOr<SettingsService>? settings,
    FutureOr<CalendarCheckService>? checks,
  }) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = surface;
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<CalendarBloc>.value(value: calendar),
          BlocProvider<ImportExportBloc>.value(value: importExport),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          locale: locale,
          navigatorKey: AppNavigator.navigatorKey,
          navigatorObservers: [AppNavigator.routeObserver, leaves],
          builder: (context, child) {
            final media = MediaQuery.of(context);
            return MediaQuery(
              data: media.copyWith(
                textScaler: textScale == null
                    ? media.textScaler
                    : TextScaler.linear(textScale),
              ),
              child: child!,
            );
          },
          home: CalendarChecksPage.forTesting(
            service: CalendarCheckReportService(),
            settings: settings,
            checks: checks,
            clock: () => now,
            nextFrame: () => Future.value(),
            sliceClock: () => Duration.zero,
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  CalendarChecksBloc listOf(WidgetTester tester) =>
      tester.element(byId(SemanticsIds.checksBody)).read<CalendarChecksBloc>();

  /// Pushes [id]'s page over the Checks page as the route does, with the
  /// bloc's seams: frames that end at once, slices that never end.
  Future<void> openCheck(WidgetTester tester, String id) async {
    final list = listOf(tester);
    unawaited(
      AppNavigator.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => BlocProvider.value(
            value: list,
            child: CalendarCheckDetailPage.forTesting(
              id: id,
              service: CalendarCheckReportService(),
              nextFrame: () => Future.value(),
              sliceClock: () => Duration.zero,
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  group('the bar', () {
    testWidgets('the name is the level-1 heading while loading', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openChecks(tester, settings: Completer<SettingsService>().future);
      expect(listOf(tester).state, isA<ChecksLoading>());
      await openCheck(tester, 'named');
      final data = tester
          .getSemantics(byId(SemanticsIds.checkDetailTitle))
          .getSemanticsData();
      expect(data.label, 'Leg day');
      expect(data.headingLevel, 1);
      handle.dispose();
    });

    testWidgets('the name is the level-1 heading once shown, and the body '
        'carries its id', (tester) async {
      final handle = tester.ensureSemantics();
      await openChecks(tester);
      await openCheck(tester, 'named');
      final data = tester
          .getSemantics(byId(SemanticsIds.checkDetailTitle))
          .getSemanticsData();
      expect(data.label, 'Leg day');
      expect(data.headingLevel, 1);
      expect(byId(SemanticsIds.checkDetailBody), findsOneWidget);
      handle.dispose();
    });

    testWidgets('an unnamed check is titled by its derived name', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await openChecks(tester);
      await openCheck(tester, 'unnamed');
      final derived = CheckLabels.fromCatalogue(en).displayName(unnamed);
      expect(derived, isNotEmpty);
      expect(
        tester
            .getSemantics(byId(SemanticsIds.checkDetailTitle))
            .getSemanticsData()
            .label,
        derived,
      );
      handle.dispose();
    });

    testWidgets('German at 2.0 on 360 × 780: no overflow', (tester) async {
      seed([check('long', name: 'Beintraining mit Kniebeugen ' * 3)]);
      await openChecks(tester, locale: const Locale('de'), textScale: 2.0);
      await openCheck(tester, 'long');
      expect(tester.takeException(), isNull);
      expect(find.byType(CalendarCheckDetailPage), findsOneWidget);
    });
  });

  group('the body (S4b)', () {
    testWidgets('while the list loads: empty, then the reading line once '
        'the wait lasts', (tester) async {
      await openChecks(tester, settings: Completer<SettingsService>().future);
      await openCheck(tester, 'named');
      expect(find.text(en.calendarCheckReading), findsOneWidget);
      expect(byId(SemanticsIds.checkDetailRule(0)), findsNothing);
    });

    testWidgets('once read: Now rule by rule, then So far', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      expect(find.text(en.calendarCheckReading), findsNothing);
      expect(byId(SemanticsIds.checkDetailRule(0)), findsOneWidget);
      final rule = tester.getTopLeft(byId(SemanticsIds.checkDetailRule(0)));
      for (final id in [
        SemanticsIds.checkDetailStreak,
        SemanticsIds.checkDetailKept,
        SemanticsIds.checkDetailSince,
      ]) {
        expect(
          tester.getTopLeft(byId(id)).dy,
          greaterThan(rule.dy),
          reason: id,
        );
      }
      expect(
        find.text(FormSectionLabel.capitals(en.overviewPeriodThisWeek)),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    });
  });

  group('gone', () {
    testWidgets('deleted while open: pops exactly once, the Checks page '
        'beneath', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      expect(leaves.count, 0);
      seed([unnamed]);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarCheckDetailPage), findsNothing);
      expect(byId(SemanticsIds.checksBody), findsOneWidget);
      expect(leaves.count, 1);
      seed(const []);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(leaves.count, 1);
    });

    testWidgets('deleted while open: the bar keeps the name while the route '
        'leaves', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      final page = find.byType(CalendarCheckDetailPage);
      final route = ModalRoute.of(tester.element(page))!;
      seed([unnamed]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(route.isActive, isFalse, reason: 'its pop has begun');
      expect(page, findsOneWidget);
      expect(
        find.descendant(of: page, matching: find.text('Leg day')),
        findsOneWidget,
      );
      await tester.pumpAndSettle();
      expect(page, findsNothing);
    });

    testWidgets('deleted while a page covers it: removed from under that '
        'page, which stays', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      unawaited(
        AppNavigator.navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('above')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      seed([unnamed]);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byType(CalendarCheckDetailPage), findsNothing);
      expect(find.text('above'), findsOneWidget);
      expect(leaves.count, 1);

      AppNavigator.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(byId(SemanticsIds.checksBody), findsOneWidget);
      expect(leaves.count, 2);
    });

    testWidgets('deleted while its own pop runs: nothing more leaves', (
      tester,
    ) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      AppNavigator.navigatorKey.currentState!.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(CalendarCheckDetailPage), findsOneWidget);
      seed([unnamed]);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));
      await tester.pumpAndSettle();
      expect(find.byType(CalendarCheckDetailPage), findsNothing);
      expect(byId(SemanticsIds.checksBody), findsOneWidget);
      expect(leaves.count, 1);
      expect(tester.takeException(), isNull);
    });

    testWidgets('an unknown id pops at once', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'nope');
      expect(find.byType(CalendarCheckDetailPage), findsNothing);
      expect(byId(SemanticsIds.checksBody), findsOneWidget);
      expect(leaves.count, 1);
      expect(tester.takeException(), isNull);
    });
  });

  group('the period sheet (S4c)', () {
    // The running week, Monday-first, and the one before it.
    final thisWeek = DateTime.utc(2026, 12, 7);
    final lastWeek = DateTime.utc(2026, 11, 30);

    Finder sheet() => find.byType(CalendarCheckPeriodSheet);

    String titleOf(WidgetTester tester) => tester
        .widget<FormSheetHeader>(
          find.descendant(of: sheet(), matching: find.byType(FormSheetHeader)),
        )
        .title;

    String weekSpan(DateTime start) =>
        ReportLabels(en).weekSpan(start, start.add(const Duration(days: 6)));

    Future<void> openPeriodRow(WidgetTester tester, DateTime start) async {
      final row = byId(SemanticsIds.checkDetailPeriod(start));
      await tester.scrollUntilVisible(
        row,
        200,
        scrollable: find
            .descendant(
              of: byId(SemanticsIds.checkDetailBody),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      await tester.tap(row);
      await settle(tester);
      await tester.pumpAndSettle();
    }

    testWidgets('a period row opens the sheet on its period', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      await openPeriodRow(tester, lastWeek);
      expect(sheet(), findsOneWidget);
      expect(titleOf(tester), weekSpan(lastWeek));
      expect(
        find.descendant(
          of: sheet(),
          matching: find.bySemanticsIdentifier(SemanticsIds.checkPeriodExclude),
        ),
        findsOneWidget,
        reason: 'the period\'s evidence has landed',
      );
    });

    testWidgets('a Now rule row opens the sheet on the running period', (
      tester,
    ) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      await tester.tap(byId(SemanticsIds.checkDetailRule(0)));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sheet(), findsOneWidget);
      expect(titleOf(tester), weekSpan(thisWeek));
      // Closed, the page is as it was, and opens it again.
      await tester.tap(byId(SemanticsIds.checkPeriodClose));
      await tester.pumpAndSettle();
      expect(sheet(), findsNothing);
      await tester.tap(byId(SemanticsIds.checkDetailRule(0)));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sheet(), findsOneWidget);
    });

    testWidgets('two presses in one frame open one sheet', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      final row = tester.widget<FormMeterRow>(
        find.byWidgetPredicate(
          (w) =>
              w is FormMeterRow &&
              w.identifier == SemanticsIds.checkDetailRule(0),
        ),
      );
      row.onTap!();
      row.onTap!();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sheet(), findsOneWidget);
    });

    testWidgets('leaving out adds the period\'s start, and the sheet '
        'flips', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await openPeriodRow(tester, lastWeek);
      expect(find.text(en.calendarCheckLeaveOut('week')), findsWidgets);
      await tester.tap(byId(SemanticsIds.checkPeriodExclude));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(CalendarChecks.byId('named')!.excused, {lastWeek});
      final action = tester.widget<FormActionRow>(
        find.byWidgetPredicate(
          (w) =>
              w is FormActionRow &&
              w.identifier == SemanticsIds.checkPeriodExclude,
        ),
      );
      expect(action.label, en.calendarCheckCountAgain('week'));
      expect(action.onTap, isNotNull);
    });

    testWidgets('counting again removes every day the period holds, its '
        'start or not', (tester) async {
      final outside = DateTime.utc(2026, 10, 1);
      seed([
        named.copyWith(
          excused: {
            DateTime.utc(2026, 12, 2), // inside last week, not its start
            lastWeek,
            outside,
          },
        ),
        unnamed,
      ]);
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await openPeriodRow(tester, lastWeek);
      expect(find.text(en.calendarCheckCountAgain('week')), findsWidgets);
      await tester.tap(byId(SemanticsIds.checkPeriodExclude));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(CalendarChecks.byId('named')!.excused, {outside});
    });

    testWidgets('a gone check answers false', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await openPeriodRow(tester, lastWeek);
      final opened = tester.widget<CalendarCheckPeriodSheet>(sheet());
      seed([unnamed]);
      expect(await opened.onLeaveOut(true), isFalse);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sheet(), findsNothing);
    });
  });

  group('asking the list again', () {
    late BlocObserver previous;
    late _AskCounter asks;

    setUp(() {
      previous = Bloc.observer;
      asks = _AskCounter();
      Bloc.observer = asks;
    });

    tearDown(() => Bloc.observer = previous);

    testWidgets('a resume on top asks once; covered, nothing; a page above '
        'popped asks', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      asks.count = 0;

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(asks.count, 1, reason: 'the Checks page beneath is covered');

      unawaited(
        AppNavigator.navigatorKey.currentState!.push(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('above')),
          ),
        ),
      );
      await tester.pumpAndSettle();
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();
      expect(asks.count, 1, reason: 'both pages covered');

      AppNavigator.navigatorKey.currentState!.pop();
      await tester.pumpAndSettle();
      expect(asks.count, 2);
    });
  });
}
