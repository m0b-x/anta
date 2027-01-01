import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_check_detail_state.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_check_metrics.dart';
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
import 'package:anta/services/alert_keep_notice.dart';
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
import 'package:anta/widgets/calendar_check_editor_sheet.dart';
import 'package:anta/widgets/calendar_check_period_sheet.dart';
import 'package:anta/widgets/calendar_check_strip.dart' show CheckMarkKind;
import 'package:anta/widgets/calendar_check_year_list.dart';
import 'package:anta/widgets/calendar_check_year_strip.dart';
import 'package:anta/widgets/event_detail_sheet.dart';
import 'package:anta/widgets/form_menu_item.dart';
import 'package:anta/widgets/form_rows.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/report_detail_scroll.dart';

import '../database/support/db_test_support.dart';
import '../support/permission_ask_probe.dart';
import 'support/calendar_check_editor_robot.dart';

/// A calendar bloc kept from the event store, which a widget test under
/// FakeAsync must not open.
class _QuietCalendarBloc extends CalendarBloc {
  _QuietCalendarBloc()
    : super(service: Completer<CalendarEventService>().future);

  /// The reloads asked of it, which it drops.
  var refreshes = 0;

  @override
  void add(CalendarPageEvent event) {
    if (event is RefreshCalendarView) refreshes++;
    if (event is LoadCalendarEvents || event is RefreshCalendarView) return;
    super.add(event);
  }
}

/// A store that is there and refuses every write: a save or a switch
/// answers false, a copy is not created, a delete throws.
class _RefusingStore implements CalendarCheckService {
  @override
  Future<CheckWriteOutcome> save(
    CalendarCheck check, {
    CalendarCheck? base,
  }) async => CheckWriteOutcome.refused;

  @override
  Future<CalendarCheck?> create(CalendarCheck draft) async => null;

  @override
  Future<CheckWriteOutcome> setEnabled(String id, bool enabled) async =>
      CheckWriteOutcome.refused;

  @override
  Future<void> delete(String id) async => throw StateError('refused');

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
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

/// A store that decides on the facade — its table here — as the real one
/// decides on its row, and publishes what it writes through the facade,
/// with no database under the widget tests' fake clock.
class _PublishingStore implements CalendarCheckService {
  @override
  Future<CheckWriteOutcome> save(
    CalendarCheck check, {
    CalendarCheck? base,
  }) async {
    final stored = CalendarChecks.byId(check.id);
    if (stored == null || !stored.isReadable) return CheckWriteOutcome.refused;
    return _write(
      stored,
      (base == null ? check : check.landOn(stored, from: base)).copyWith(
        enabled: stored.enabled,
        sortOrder: stored.sortOrder,
        createdAt: stored.createdAt,
      ),
    );
  }

  @override
  Future<CheckWriteOutcome> leaveOut(
    String id, {
    required DateTime start,
    required DateTime end,
    required bool leaveOut,
    required PeriodShape kind,
  }) async {
    final stored = CalendarChecks.byId(id);
    if (stored == null || !stored.isReadable) return CheckWriteOutcome.refused;
    if (stored.shape != kind) return CheckWriteOutcome.unchanged;
    final excused = stored.excusedWith(
      start: start,
      end: end,
      leaveOut: leaveOut,
    );
    if (excused.length > CheckMetrics.maxExcused) {
      return CheckWriteOutcome.refused;
    }
    return _write(stored, stored.copyWith(excused: excused));
  }

  CheckWriteOutcome _write(CalendarCheck stored, CalendarCheck check) {
    if (check == stored) return CheckWriteOutcome.unchanged;
    CalendarChecks.updateCache(
      List.unmodifiable([
        for (final live in CalendarChecks.all)
          live.id == check.id ? check : live,
      ]),
    );
    return CheckWriteOutcome.written;
  }

  @override
  Future<CalendarCheck?> create(CalendarCheck draft) async {
    final check = draft.copyWith(id: 'copy-${CalendarChecks.all.length}');
    CalendarChecks.updateCache(
      List.unmodifiable([...CalendarChecks.all, check]),
    );
    return check;
  }

  @override
  Future<CheckWriteOutcome> setEnabled(String id, bool enabled) async {
    final stored = CalendarChecks.byId(id);
    if (stored == null || !stored.isReadable) return CheckWriteOutcome.refused;
    if (stored.enabled == enabled) return CheckWriteOutcome.unchanged;
    CalendarChecks.updateCache(
      List.unmodifiable([
        for (final live in CalendarChecks.all)
          live.id == id ? live.copyWith(enabled: enabled) : live,
      ]),
    );
    return CheckWriteOutcome.written;
  }

  @override
  Future<void> delete(String id) async => CalendarChecks.updateCache(
    List.unmodifiable(CalendarChecks.all.where((check) => check.id != id)),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A [_PublishingStore] whose saves wait on [gate] while it is set: a write
/// held in the list's bloc, as an editor's Save still being written.
class _HeldStore extends _PublishingStore {
  Completer<void>? gate;

  @override
  Future<CheckWriteOutcome> save(
    CalendarCheck check, {
    CalendarCheck? base,
  }) async {
    await gate?.future;
    return super.save(check, base: base);
  }
}

/// A [_PublishingStore] whose pause or resume is taken and then loses the
/// check — a pull's delete landing before the answer is read.
class _GoneAtAnswerStore extends _PublishingStore {
  @override
  Future<CheckWriteOutcome> setEnabled(String id, bool enabled) async {
    final outcome = await super.setEnabled(id, enabled);
    await delete(id);
    return outcome;
  }
}

/// Every event the list's bloc is handed, in order.
class _ChecksEvents extends BlocObserver {
  final List<Object?> events = [];

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    if (bloc is CalendarChecksBloc) events.add(event);
  }

  /// How many times the list was asked again ([CalendarChecksBloc.askAgain]).
  int get asks => events
      .where((event) => event is ChecksResumed || event is ChecksDayChanged)
      .length;
}

/// The page's read seams, which a case can hold: once [hold] is called each
/// slice reads once and the next waits for [release], so a state marked
/// reading stays drawn while the case acts in it.
class _HeldRead {
  Completer<void>? _gate;
  var _ticks = 0;

  Future<void> nextFrame() => _gate?.future ?? Future.value();

  Duration sliceClock() =>
      _gate == null ? Duration.zero : CheckMetrics.readSlice * _ticks++;

  void hold() => _gate = Completer<void>();

  void release() {
    final gate = _gate;
    _gate = null;
    gate?.complete();
  }
}

/// Counts the routes that leave the navigator.
class _LeaveCounter extends NavigatorObserver {
  var count = 0;

  /// The pages among them: a menu, a dialog or a sheet closing is none.
  var pages = 0;

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    count++;
    if (route is PageRoute) pages++;
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    count++;
    if (route is PageRoute) pages++;
  }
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
    bool dark = false,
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
          darkTheme: AppTheme.dark(),
          themeMode: dark ? ThemeMode.dark : ThemeMode.light,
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
  /// bloc's seams: frames that end at once, slices that never end — or
  /// [read]'s, which a case can hold mid-read — and [afterSave] in place of
  /// the permission check.
  Future<void> openCheck(
    WidgetTester tester,
    String id, {
    _HeldRead? read,
    Future<bool> Function(BuildContext context)? afterSave,
  }) async {
    final list = listOf(tester);
    unawaited(
      AppNavigator.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => BlocProvider.value(
            value: list,
            child: CalendarCheckDetailPage.forTesting(
              id: id,
              service: CalendarCheckReportService(),
              nextFrame: read?.nextFrame ?? () => Future.value(),
              sliceClock: read?.sliceClock ?? () => Duration.zero,
              afterSave: afterSave,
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

  // The Checks page is restored at launch with no calendar page under it, so
  // a check's page may be the only one to serve an alarm's Keep: the
  // Report page's rule, step for step.
  group('an alarm\'s Keep', () {
    setUp(AlertKeepNotice.instance.clearForTesting);
    tearDown(AlertKeepNotice.instance.clearForTesting);

    testWidgets('a Keep heard asks the calendar to reload', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      final before = calendar.refreshes;
      AlertKeepNotice.instance.publish();
      await tester.pump();
      expect(calendar.refreshes - before, 1);
    });

    testWidgets('one pending when the page opens is served after its first '
        'frame', (tester) async {
      await openChecks(tester);
      AlertKeepNotice.instance.publish();
      await tester.pump();
      final before = calendar.refreshes;
      await openCheck(tester, 'named');
      expect(calendar.refreshes - before, 1);
      expect(
        AlertKeepNotice.instance.hasPending,
        isTrue,
        reason: 'never taken here',
      );
    });

    testWidgets('none pending asks nothing', (tester) async {
      await openChecks(tester);
      final before = calendar.refreshes;
      await openCheck(tester, 'named');
      expect(calendar.refreshes, before);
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
      // The reveal's jump is laid out on the next frame: tapped before it,
      // the row is where the scroll found it, which may be under the edge.
      await tester.pump();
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

    testWidgets('a gone check is refused', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await openPeriodRow(tester, lastWeek);
      final opened = tester.widget<CalendarCheckPeriodSheet>(sheet());
      seed([unnamed]);
      final answer = opened.onLeaveOut(true);
      await settle(tester);
      expect(await answer, CheckLeaveOutOutcome.refused);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sheet(), findsNothing);
    });

    /// [count] left-out days, one a day from 2020 on: long before the
    /// check's first period.
    Set<DateTime> leftOut(int count) => {
      for (var i = 0; i < count; i++) DateTime.utc(2020).add(Duration(days: i)),
    };

    FormActionRow action(WidgetTester tester) => tester.widget<FormActionRow>(
      find.byWidgetPredicate(
        (w) =>
            w is FormActionRow &&
            w.identifier == SemanticsIds.checkPeriodExclude,
      ),
    );

    testWidgets('at the cap of left-out days, leaving out writes nothing, is '
        'refused once and gives the row back', (tester) async {
      final log = _ChecksEvents();
      final previous = Bloc.observer;
      Bloc.observer = log;
      addTearDown(() => Bloc.observer = previous);
      seed([
        named.copyWith(excused: leftOut(CheckMetrics.maxExcused)),
        unnamed,
      ]);
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await openPeriodRow(tester, lastWeek);
      await tester.tap(byId(SemanticsIds.checkPeriodExclude));
      await settle(tester);
      await tester.pump();
      expect(log.events.whereType<ChecksLeaveOutRequested>(), hasLength(1));
      expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
      expect(action(tester).onTap, isNotNull);
      expect(action(tester).label, en.calendarCheckLeaveOut('week'));
      expect(
        CalendarChecks.byId('named')!.excused,
        leftOut(CheckMetrics.maxExcused),
      );
      OverlaySnackbar.hide();
      await tester.pumpAndSettle();
    });

    testWidgets('one day under the cap, leaving out writes', (tester) async {
      seed([
        named.copyWith(excused: leftOut(CheckMetrics.maxExcused - 1)),
        unnamed,
      ]);
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await openPeriodRow(tester, lastWeek);
      await tester.tap(byId(SemanticsIds.checkPeriodExclude));
      await settle(tester);
      await tester.pumpAndSettle();
      final excused = CalendarChecks.byId('named')!.excused;
      expect(excused, hasLength(CheckMetrics.maxExcused));
      expect(excused, contains(lastWeek));
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
      expect(action(tester).label, en.calendarCheckCountAgain('week'));
    });

    testWidgets('at the cap of left-out days, this period\'s start among '
        'them, counting again is taken and leaves one fewer', (tester) async {
      final others = leftOut(CheckMetrics.maxExcused - 1);
      seed([
        named.copyWith(excused: {...others, lastWeek}),
        unnamed,
      ]);
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await openPeriodRow(tester, lastWeek);
      expect(
        CalendarChecks.byId('named')!.excused,
        hasLength(CheckMetrics.maxExcused),
      );
      expect(action(tester).label, en.calendarCheckCountAgain('week'));
      await tester.tap(byId(SemanticsIds.checkPeriodExclude));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(CalendarChecks.byId('named')!.excused, others);
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
      expect(action(tester).label, en.calendarCheckLeaveOut('week'));
    });

    CheckDetailShown shownOf(WidgetTester tester) =>
        tester.widget<CalendarCheckPeriodSheet>(sheet()).states.state
            as CheckDetailShown;

    // The store's check made monthly under last week's sheet (DZ): the
    // store is ahead of the page's bloc until the read under the month
    // lands, and the sheet still speaks of a week.
    for (final heard in [false, true]) {
      testWidgets('a press while the check is monthly, '
          '${heard ? 'the bloc reading under the month' : 'before the bloc '
                    'has heard'}: nothing written, nothing said; the sheet '
          'closes once the read lands', (tester) async {
        final read = _HeldRead();
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'named', read: read);
        await openPeriodRow(tester, lastWeek);
        // Taken while live: a press already on its way when the store moved.
        final press = action(tester).onTap!;
        final states = tester.widget<CalendarCheckPeriodSheet>(sheet()).states;
        read.hold();
        seed([named.copyWith(period: TargetPeriod.month), unnamed]);
        if (heard) {
          await tester.pump();
          expect(shownOf(tester).reading, isTrue);
          expect(shownOf(tester).check.period, TargetPeriod.month);
          expect(shownOf(tester).kind, TargetPeriod.week);
        }
        press();
        await settle(tester);
        expect(CalendarChecks.byId('named')!.excused, isEmpty);
        expect(find.text(en.calendarCheckSaveFailed), findsNothing);
        expect(sheet(), findsOneWidget, reason: 'the read is held');

        read.release();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(sheet(), findsNothing);
        expect(CalendarChecks.byId('named')!.excused, isEmpty);
        expect(CalendarChecks.byId('named')!.period, TargetPeriod.month);
        expect(find.text(en.calendarCheckSaveFailed), findsNothing);
        expect((states.state as CheckDetailShown).kind, TargetPeriod.month);
      });
    }

    testWidgets('the period edited through the list\'s bloc: while the read '
        'under the month runs the sheet keeps the week\'s words, its action '
        'held; once it lands the sheet is gone and the page is on the '
        'month', (tester) async {
      final read = _HeldRead();
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named', read: read);
      await openPeriodRow(tester, lastWeek);
      final states = tester.widget<CalendarCheckPeriodSheet>(sheet()).states;
      read.hold();
      // The write an editor's Save sends.
      final done = Completer<bool>();
      tester
          .element(find.byType(CalendarCheckDetailPage))
          .read<CalendarChecksBloc>()
          .add(
            ChecksSaveRequested(
              CalendarChecks.byId(
                'named',
              )!.copyWith(period: TargetPeriod.month),
              done: done,
            ),
          );
      await settle(tester);
      await tester.pumpAndSettle();
      expect(done.isCompleted, isTrue);
      expect(CalendarChecks.byId('named')!.period, TargetPeriod.month);
      expect(shownOf(tester).reading, isTrue);
      expect(shownOf(tester).check.period, TargetPeriod.month);
      expect(titleOf(tester), weekSpan(lastWeek));
      expect(action(tester).label, en.calendarCheckLeaveOut('week'));
      expect(action(tester).onTap, isNull);

      read.release();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sheet(), findsNothing);
      expect((states.state as CheckDetailShown).kind, TargetPeriod.month);
      expect(find.byType(CalendarCheckDetailPage), findsOneWidget);
    });

    // The review's probe (R3, point 1): the press is queued behind an edit
    // the store has not taken yet, so at the press the store still says a
    // week and the sheet's row is live.
    testWidgets('a press queued behind an edit to the period still being '
        'written is judged after it: the check ends monthly with nothing '
        'left out (EI)', (tester) async {
      final store = _HeldStore();
      await openChecks(tester, checks: store);
      await openCheck(tester, 'named');
      await openPeriodRow(tester, lastWeek);
      final gate = store.gate = Completer<void>();
      final done = Completer<bool>();
      tester
          .element(find.byType(CalendarCheckDetailPage))
          .read<CalendarChecksBloc>()
          .add(
            ChecksSaveRequested(
              CalendarChecks.byId(
                'named',
              )!.copyWith(period: TargetPeriod.month),
              done: done,
            ),
          );
      await tester.pump();
      expect(
        action(tester).onTap,
        isNotNull,
        reason: 'the store has not moved',
      );
      await tester.tap(byId(SemanticsIds.checkPeriodExclude));
      await tester.pump();

      store.gate = null;
      gate.complete();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(done.isCompleted, isTrue);
      final stored = CalendarChecks.byId('named')!;
      expect(stored.period, TargetPeriod.month);
      expect(stored.excused, isEmpty);
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
      expect(sheet(), findsNothing);
    });

    for (final overEvent in [false, true]) {
      testWidgets('an alarm\'s Keep with the period sheet open'
          '${overEvent ? ' and an event\'s sheet over it' : ''}: the '
          'calendar asked to reload once, the notice left standing, the '
          'sheets open', (tester) async {
        AlertKeepNotice.instance.clearForTesting();
        addTearDown(AlertKeepNotice.instance.clearForTesting);
        await openChecks(tester);
        await openCheck(tester, 'named');
        await openPeriodRow(tester, lastWeek);
        if (overEvent) {
          await tester.tap(
            byId(SemanticsIds.checkPeriodSample(0, gym.id, lastWeek)),
          );
          await settle(tester);
          await tester.pumpAndSettle();
          expect(find.byType(EventDetailSheet), findsOneWidget);
        }
        final before = calendar.refreshes;
        AlertKeepNotice.instance.publish();
        await tester.pump();
        expect(calendar.refreshes - before, 1);
        expect(AlertKeepNotice.instance.hasPending, isTrue);
        await tester.pumpAndSettle();
        expect(sheet(), findsOneWidget);
        expect(
          find.byType(EventDetailSheet),
          overEvent ? findsOneWidget : findsNothing,
        );
      });
    }

    testWidgets('an event\'s sheet over the period sheet when the check goes: '
        'the period sheet and the page leave from under it, nothing thrown; '
        'the event\'s sheet stays, over the Checks page', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await openPeriodRow(tester, lastWeek);
      await tester.tap(
        byId(SemanticsIds.checkPeriodSample(0, gym.id, lastWeek)),
      );
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.byType(EventDetailSheet), findsOneWidget);
      seed([unnamed]);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sheet(), findsNothing);
      expect(find.byType(CalendarCheckDetailPage), findsNothing);
      expect(tester.takeException(), isNull);
      // The event is the calendar's, not the check's: its sheet is left to
      // the user, and closes onto the Checks page.
      expect(find.byType(EventDetailSheet), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(EventDetailSheet), findsNothing);
      expect(byId(SemanticsIds.checksBody), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('the bar\'s actions (S4c-2)', () {
    late _ChecksEvents log;
    late BlocObserver previous;

    setUp(() {
      previous = Bloc.observer;
      log = _ChecksEvents();
      Bloc.observer = log;
    });

    tearDown(() => Bloc.observer = previous);

    Finder editor() => find.byType(CalendarCheckEditorSheet);
    Finder page() => find.byType(CalendarCheckDetailPage);

    IconButton editButton(WidgetTester tester) => tester.widget<IconButton>(
      find.descendant(
        of: byId(SemanticsIds.checkDetailEdit),
        matching: find.byType(IconButton),
      ),
    );

    PopupMenuButton<Object?> moreButton(WidgetTester tester) =>
        tester.widget<PopupMenuButton<Object?>>(
          find.descendant(
            of: byId(SemanticsIds.checkDetailMore),
            matching: find.byWidgetPredicate((w) => w is PopupMenuButton),
          ),
        );

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(byId(SemanticsIds.checkDetailMore));
      await tester.pumpAndSettle();
    }

    /// The open menu's row [id]: its label and whether both the item and
    /// its row are live.
    ({String label, IconData? icon, bool enabled}) row(
      WidgetTester tester,
      String id,
    ) {
      final rowFinder = find.byWidgetPredicate(
        (w) => w is FormMenuItemRow && w.identifier == id,
      );
      final drawn = tester.widget<FormMenuItemRow>(rowFinder);
      final item = tester.widget<PopupMenuItem<Object?>>(
        find.ancestor(
          of: rowFinder,
          matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
        ),
      );
      expect(drawn.enabled, item.enabled, reason: '$id drawn as it acts');
      return (label: drawn.label, icon: drawn.icon, enabled: item.enabled);
    }

    Future<void> pick(WidgetTester tester, String id) async {
      await openMenu(tester);
      await tester.tap(byId(id));
      await settle(tester);
      await tester.pumpAndSettle();
    }

    Future<void> hideMessage(WidgetTester tester) async {
      OverlaySnackbar.hide();
      await tester.pumpAndSettle();
    }

    List<T> sent<T>() => log.events.whereType<T>().toList();

    testWidgets('Edit and ⋮ carry their ids and tooltips, live once a '
        'readable check is shown', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      final edit = editButton(tester);
      expect(edit.tooltip, en.calendarCheckEdit);
      expect(edit.onPressed, isNotNull);
      expect((edit.icon as Icon).icon, Icons.edit_outlined);
      expect(edit.iconSize, AppBarMetrics.glyphSize);
      final more = moreButton(tester);
      expect(more.enabled, isTrue);
      expect(more.iconSize, AppBarMetrics.glyphSize);

      await openMenu(tester);
      expect(row(tester, SemanticsIds.checkDetailPause), (
        label: en.calendarCheckPause,
        icon: Icons.pause_rounded,
        enabled: true,
      ));
      expect(row(tester, SemanticsIds.checkDetailDuplicate), (
        label: en.calendarCheckDuplicate,
        icon: Icons.content_copy_rounded,
        enabled: true,
      ));
      expect(row(tester, SemanticsIds.checkDetailDelete), (
        label: en.delete,
        icon: Icons.delete_outline_rounded,
        enabled: true,
      ));
      final delete = tester.widget<FormMenuItemRow>(
        find.byWidgetPredicate(
          (w) =>
              w is FormMenuItemRow &&
              w.identifier == SemanticsIds.checkDetailDelete,
        ),
      );
      expect(delete.color, AppTheme.light().colorScheme.error);
      // In order: Pause, Duplicate, a divider, Delete.
      double top(String id) => tester.getTopLeft(byId(id)).dy;
      expect(
        top(SemanticsIds.checkDetailPause),
        lessThan(top(SemanticsIds.checkDetailDuplicate)),
      );
      expect(
        top(SemanticsIds.checkDetailDuplicate),
        lessThan(top(SemanticsIds.checkDetailDelete)),
      );
      expect(find.byType(PopupMenuDivider), findsOneWidget);
    });

    testWidgets('Edit opens the editor on the live check, and its save '
        'reaches the list\'s bloc', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      final renamed = named.copyWith(name: 'Leg day, heavy');
      seed([renamed, unnamed]);
      await settle(tester);

      await tester.tap(byId(SemanticsIds.checkDetailEdit));
      await tester.pumpAndSettle();
      expect(
        tester.widget<CalendarCheckEditorSheet>(editor()).initial,
        renamed,
      );
      final robot = CheckEditorRobot(tester);
      await robot.typeName('Squats');
      await robot.save();
      await settle(tester);
      await tester.pumpAndSettle();

      final save = sent<ChecksSaveRequested>().single;
      expect(save.check.id, 'named');
      expect(save.check.name, 'Squats');
      expect(CalendarChecks.byId('named')!.name, 'Squats');
      expect(editor(), findsNothing);
      expect(page(), findsOneWidget);
      expect(leaves.pages, 0);
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
    });

    testWidgets('a refused edit is said once, and the page stays', (
      tester,
    ) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      await tester.tap(byId(SemanticsIds.checkDetailEdit));
      await tester.pumpAndSettle();
      final robot = CheckEditorRobot(tester);
      await robot.typeName('Squats');
      await robot.save();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sent<ChecksSaveRequested>(), hasLength(1));
      expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
      expect(page(), findsOneWidget);
      await hideMessage(tester);
    });

    testWidgets('two presses of Edit in one frame open one editor', (
      tester,
    ) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      final edit = editButton(tester);
      edit.onPressed!();
      edit.onPressed!();
      await tester.pumpAndSettle();
      expect(editor(), findsOneWidget);
    });

    testWidgets('the editor\'s Delete reaches the list\'s bloc and the page '
        'leaves on the check gone', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await tester.tap(byId(SemanticsIds.checkDetailEdit));
      await tester.pumpAndSettle();
      await CheckEditorRobot(tester).delete();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sent<ChecksDeleteRequested>().single.id, 'named');
      expect(page(), findsNothing);
      expect(byId(SemanticsIds.checksBody), findsOneWidget);
      expect(leaves.pages, 1);
      expect(find.text(en.calendarCheckDeleteFailed), findsNothing);
    });

    testWidgets('Pause on an enabled check asks for paused; then Resume asks '
        'for enabled', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await pick(tester, SemanticsIds.checkDetailPause);
      expect(
        sent<ChecksEnabledRequested>().single,
        const ChecksEnabledRequested('named', false),
      );
      expect(CalendarChecks.byId('named')!.enabled, isFalse);

      await openMenu(tester);
      expect(row(tester, SemanticsIds.checkDetailPause), (
        label: en.calendarCheckResume,
        icon: Icons.play_arrow_rounded,
        enabled: true,
      ));
      await tester.tap(byId(SemanticsIds.checkDetailPause));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(
        sent<ChecksEnabledRequested>().last,
        const ChecksEnabledRequested('named', true),
      );
      expect(CalendarChecks.byId('named')!.enabled, isTrue);
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
    });

    testWidgets('a paused check reads Resume', (tester) async {
      seed([named.copyWith(enabled: false), unnamed]);
      await openChecks(tester);
      await openCheck(tester, 'named');
      await openMenu(tester);
      expect(
        row(tester, SemanticsIds.checkDetailPause).label,
        en.calendarCheckResume,
      );
    });

    testWidgets('a refused pause is said once', (tester) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      await pick(tester, SemanticsIds.checkDetailPause);
      expect(sent<ChecksEnabledRequested>(), hasLength(1));
      expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
      expect(page(), findsOneWidget);
      await hideMessage(tester);
    });

    group('a resume asks for the permission as a save does (S5)', () {
      const evening = CheckNotice(on: true, minute: 1200);

      /// The bar's Pause or Resume on [stored], seeded first, through
      /// [checks]; how many times the permission was asked.
      Future<int> toggle(
        WidgetTester tester,
        CalendarCheck stored, {
        required CalendarCheckService checks,
      }) async {
        seed([stored, unnamed]);
        var asked = 0;
        await openChecks(tester, checks: checks);
        await openCheck(
          tester,
          stored.id,
          afterSave: (_) async {
            asked++;
            return false;
          },
        );
        await pick(tester, SemanticsIds.checkDetailPause);
        return asked;
      }

      testWidgets('asked once after a taken resume of a check that counts', (
        tester,
      ) async {
        final paused = named.copyWith(enabled: false, result: evening);
        expect(await toggle(tester, paused, checks: _PublishingStore()), 1);
        expect(CalendarChecks.byId('named')!.enabled, isTrue);
      });

      for (final canDeliver in [true, false]) {
        testWidgets('what a resume asks for on '
            '${PermissionAskProbe.deviceName(canDeliver: canDeliver)}', (
          tester,
        ) async {
          seed([named.copyWith(enabled: false, result: evening), unnamed]);
          await openChecks(tester, checks: _PublishingStore());
          await openCheck(tester, 'named');
          final probe = PermissionAskProbe.bind(tester, canDeliver: canDeliver);
          await pick(tester, SemanticsIds.checkDetailPause);

          await probe.expectAnswer();
          expect(CalendarChecks.byId('named')!.enabled, isTrue);
        });
      }

      testWidgets('never asked for a pause', (tester) async {
        final loud = named.copyWith(result: evening);
        expect(await toggle(tester, loud, checks: _PublishingStore()), 0);
        expect(CalendarChecks.byId('named')!.enabled, isFalse);
      });

      testWidgets('never asked for a resume of a check that cannot send: a '
          'reminder alone under "at most" rules (EC)', (tester) async {
        final mute = named.copyWith(
          enabled: false,
          rules: const [
            CheckRule(target: 3, comparison: CheckComparison.atMost),
          ],
          reminder: evening,
        );
        expect(await toggle(tester, mute, checks: _PublishingStore()), 0);
        expect(CalendarChecks.byId('named')!.enabled, isTrue);
      });

      // A check that has ended holds its switch in the menu, so no resume
      // of it reaches the ask; one with a last day still to come asks.
      for (final (endDay, asks) in [
        (DateTime.utc(2026, 11, 29), 0),
        (DateTime.utc(2026, 12, 31), 1),
      ]) {
        testWidgets('a paused check that ends ${endDay.month}/${endDay.day}: '
            'Resume asks $asks times (EW)', (tester) async {
          final paused = named.copyWith(
            enabled: false,
            result: evening,
            endDay: endDay,
          );
          expect(
            await toggle(tester, paused, checks: _PublishingStore()),
            asks,
          );
          expect(CalendarChecks.byId('named')!.enabled, asks == 1);
        });
      }

      testWidgets('never asked for a resume whose check is gone at the '
          'answer: the store\'s check is judged, not the copy at the press', (
        tester,
      ) async {
        final paused = named.copyWith(enabled: false, result: evening);
        expect(await toggle(tester, paused, checks: _GoneAtAnswerStore()), 0);
        expect(CalendarChecks.byId('named'), isNull);
      });

      testWidgets('never asked after a refused resume, which is said once', (
        tester,
      ) async {
        final paused = named.copyWith(enabled: false, result: evening);
        expect(await toggle(tester, paused, checks: _RefusingStore()), 0);
        expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
        await hideMessage(tester);
      });
    });

    testWidgets('Duplicate opens "New check" filled from the check; a taken '
        'save leaves for the Checks page, which lists both', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await pick(tester, SemanticsIds.checkDetailDuplicate);
      final sheet = tester.widget<CalendarCheckEditorSheet>(editor());
      expect(sheet.initial, isNull);
      expect(
        sheet.template,
        named.copyWith(name: en.calendarCheckCopyName('Leg day')),
      );
      expect(
        find.descendant(of: editor(), matching: find.text(en.calendarCheckNew)),
        findsOneWidget,
      );
      final robot = CheckEditorRobot(tester);
      expect(robot.name, en.calendarCheckCopyName('Leg day'));
      await robot.save();
      await settle(tester);
      await tester.pumpAndSettle();

      final save = sent<ChecksSaveRequested>().single;
      expect(save.check.id, isEmpty);
      expect(save.check.rules, named.rules);
      expect(page(), findsNothing);
      expect(leaves.pages, 1);
      expect(byId(SemanticsIds.checksBody), findsOneWidget);
      expect(byId(SemanticsIds.checksRow('named')), findsOneWidget);
      expect(byId(SemanticsIds.checksRow('copy-2')), findsOneWidget);
    });

    testWidgets('Duplicate left by ✕ keeps the page and writes nothing', (
      tester,
    ) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await pick(tester, SemanticsIds.checkDetailDuplicate);
      await CheckEditorRobot(tester).close();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sent<ChecksSaveRequested>(), isEmpty);
      expect(page(), findsOneWidget);
      expect(leaves.pages, 0);
    });

    testWidgets('a refused copy keeps the page and is said once', (
      tester,
    ) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      await pick(tester, SemanticsIds.checkDetailDuplicate);
      await CheckEditorRobot(tester).save();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sent<ChecksSaveRequested>(), hasLength(1));
      expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
      expect(page(), findsOneWidget);
      expect(leaves.pages, 0);
      await hideMessage(tester);
    });

    testWidgets('Duplicate is disabled in place with the list full', (
      tester,
    ) async {
      seed([
        named,
        for (var i = 1; i < CheckMetrics.maxChecks; i++) check('k$i'),
      ]);
      await openChecks(tester);
      await openCheck(tester, 'named');
      await openMenu(tester);
      expect(row(tester, SemanticsIds.checkDetailDuplicate).enabled, isFalse);
      expect(row(tester, SemanticsIds.checkDetailPause).enabled, isTrue);
    });

    testWidgets('Delete asks first: cancelled sends nothing; confirmed sends '
        'the delete and the page leaves', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await pick(tester, SemanticsIds.checkDetailDelete);
      expect(find.text(en.calendarCheckDeleteTitle), findsOneWidget);
      expect(find.text(en.calendarCheckDeleteBody), findsOneWidget);
      await tester.tap(byId(SemanticsIds.sheetCancel));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sent<ChecksDeleteRequested>(), isEmpty);
      expect(page(), findsOneWidget);

      await pick(tester, SemanticsIds.checkDetailDelete);
      await tester.tap(byId(SemanticsIds.sheetConfirm));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sent<ChecksDeleteRequested>().single.id, 'named');
      expect(page(), findsNothing);
      expect(leaves.pages, 1);
      expect(find.text(en.calendarCheckDeleteFailed), findsNothing);
    });

    testWidgets('a refused delete is said once with the delete\'s words', (
      tester,
    ) async {
      await openChecks(tester);
      await openCheck(tester, 'named');
      await pick(tester, SemanticsIds.checkDetailDelete);
      await tester.tap(byId(SemanticsIds.sheetConfirm));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sent<ChecksDeleteRequested>(), hasLength(1));
      expect(find.text(en.calendarCheckDeleteFailed), findsOneWidget);
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
      expect(page(), findsOneWidget);
      await hideMessage(tester);
    });

    Future<void> expectHeldButDelete(WidgetTester tester) async {
      expect(editButton(tester).onPressed, isNull);
      expect(byId(SemanticsIds.checkDetailEdit), findsOneWidget);
      expect(moreButton(tester).enabled, isTrue);
      await openMenu(tester);
      expect(row(tester, SemanticsIds.checkDetailPause).enabled, isFalse);
      expect(row(tester, SemanticsIds.checkDetailDuplicate).enabled, isFalse);
      expect(row(tester, SemanticsIds.checkDetailDelete).enabled, isTrue);
    }

    testWidgets('before the first shown state: Edit, Pause and Duplicate '
        'held in place, Delete live', (tester) async {
      await openChecks(tester, settings: Completer<SettingsService>().future);
      await openCheck(tester, 'named');
      await expectHeldButDelete(tester);
    });

    testWidgets('a check made by a newer version: Edit, Pause and Duplicate '
        'held in place, Delete live and sent', (tester) async {
      seed([
        CalendarCheck(
          id: 'newer',
          rules: const [],
          isReadable: false,
          createdAt: DateTime.utc(2026, 1, 1),
        ),
      ]);
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'newer');
      await expectHeldButDelete(tester);
      await tester.tap(byId(SemanticsIds.checkDetailDelete));
      await tester.pumpAndSettle();
      await tester.tap(byId(SemanticsIds.sheetConfirm));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sent<ChecksDeleteRequested>().single.id, 'newer');
      expect(page(), findsNothing);
    });

    group('the Pause row says what the check is', () {
      testWidgets('a newer version\'s check read through fromRow: Pause, '
          'disabled; Delete live', (tester) async {
        final newer = CalendarCheck.fromRow(
          id: 'newer',
          name: '',
          payload: '{"v":${CalendarCheck.payloadVersion + 1}}',
          createdAt: DateTime.utc(2026, 1, 1),
        );
        expect(newer.isReadable, isFalse);
        expect(newer.enabled, isFalse);
        seed([newer]);
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'newer');
        await openMenu(tester);
        expect(row(tester, SemanticsIds.checkDetailPause), (
          label: en.calendarCheckPause,
          icon: Icons.pause_rounded,
          enabled: false,
        ));
        expect(row(tester, SemanticsIds.checkDetailDelete).enabled, isTrue);
      });

      testWidgets('a paused check before the first shown state: Resume, '
          'disabled', (tester) async {
        seed([named.copyWith(enabled: false), unnamed]);
        await openChecks(tester, settings: Completer<SettingsService>().future);
        await openCheck(tester, 'named');
        await openMenu(tester);
        expect(row(tester, SemanticsIds.checkDetailPause), (
          label: en.calendarCheckResume,
          icon: Icons.play_arrow_rounded,
          enabled: false,
        ));
      });

      testWidgets('the value the row showed is the value written, the store\'s '
          'switch moved while the menu was open', (tester) async {
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'named');
        await openMenu(tester);
        expect(
          row(tester, SemanticsIds.checkDetailPause).label,
          en.calendarCheckPause,
        );
        seed([named.copyWith(enabled: false), unnamed]);
        await tester.pump();
        await tester.tap(byId(SemanticsIds.checkDetailPause));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(
          sent<ChecksEnabledRequested>().single,
          const ChecksEnabledRequested('named', false),
        );
        expect(CalendarChecks.byId('named')!.enabled, isFalse);
      });
    });

    group('a copy\'s name', () {
      testWidgets('a name at the cap: the name is cut by whole characters, '
          'never the mark', (tester) async {
        // A surrogate pair, then a letter with a combining mark, right
        // where the cut falls.
        const accented = 'é';
        final long =
            '${'a' * 51}\u{1F44D}$accented'
            '${'b' * (CheckMetrics.nameMaxLength - 53)}';
        expect(long.characters.length, CheckMetrics.nameMaxLength);
        seed([named.copyWith(name: long), unnamed]);
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'named');
        await pick(tester, SemanticsIds.checkDetailDuplicate);
        final name = CheckEditorRobot(tester).name;
        final suffix = en.calendarCheckCopyName('').characters.length;
        expect(name.characters.length, CheckMetrics.nameMaxLength);
        expect(
          name,
          en.calendarCheckCopyName(
            long.characters
                .take(CheckMetrics.nameMaxLength - suffix)
                .toString(),
          ),
        );
        expect(name, endsWith(en.calendarCheckCopyName('').trim()));
      });

      testWidgets('an unnamed check\'s copy opens unnamed', (tester) async {
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'unnamed');
        await pick(tester, SemanticsIds.checkDetailDuplicate);
        expect(CheckEditorRobot(tester).name, isEmpty);
      });

      testWidgets('✕ on a named copy nobody touched leaves without asking', (
        tester,
      ) async {
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'named');
        await pick(tester, SemanticsIds.checkDetailDuplicate);
        await CheckEditorRobot(tester).close();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(editor(), findsNothing);
        expect(find.byType(AlertDialog), findsNothing);
        expect(sent<ChecksSaveRequested>(), isEmpty);
      });
    });

    group('the check gone under its editor', () {
      testWidgets('Duplicate open, Save: the copy is created and listed', (
        tester,
      ) async {
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'named');
        await pick(tester, SemanticsIds.checkDetailDuplicate);
        seed([unnamed]);
        await settle(tester);
        await tester.pumpAndSettle();
        expect(page(), findsNothing, reason: 'left from under the sheet');
        expect(editor(), findsOneWidget);
        await CheckEditorRobot(tester).save();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(sent<ChecksSaveRequested>().single.check.id, isEmpty);
        expect(CalendarChecks.all, hasLength(2));
        expect(byId(SemanticsIds.checksRow('copy-1')), findsOneWidget);
        expect(find.text(en.calendarCheckSaveFailed), findsNothing);
      });

      testWidgets('Edit open, Save: sent and refused, nothing comes back, '
          'said once over the Checks page (CT, EM), the list asked again '
          'once', (tester) async {
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'named');
        await tester.tap(byId(SemanticsIds.checkDetailEdit));
        await tester.pumpAndSettle();
        seed([unnamed]);
        await settle(tester);
        await tester.pumpAndSettle();
        expect(page(), findsNothing);
        final before = log.asks;
        final robot = CheckEditorRobot(tester);
        await robot.typeName('Squats');
        await robot.save();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(sent<ChecksSaveRequested>().single.check.id, 'named');
        expect(CalendarChecks.byId('named'), isNull);
        expect(log.asks - before, 1);
        expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
        expect(byId(SemanticsIds.checksBody), findsOneWidget);
        expect(editor(), findsNothing);
        expect(tester.takeException(), isNull);
        await hideMessage(tester);
      });
    });

    testWidgets('a rename pulled while the editor is open: the form keeps what '
        'it shows, and a Save with Every changed keeps the rename (EH)', (
      tester,
    ) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await tester.tap(byId(SemanticsIds.checkDetailEdit));
      await tester.pumpAndSettle();
      final robot = CheckEditorRobot(tester);
      seed([named.copyWith(name: 'Leg day, heavy'), unnamed]);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(robot.name, 'Leg day', reason: 'nothing moves under the finger');

      await robot.pickPeriod(TargetPeriod.month);
      await robot.save();
      await settle(tester);
      await tester.pumpAndSettle();
      final save = sent<ChecksSaveRequested>().single;
      expect(save.base, named);
      final stored = CalendarChecks.byId('named')!;
      expect(stored.name, 'Leg day, heavy');
      expect(stored.period, TargetPeriod.month);
      expect(page(), findsOneWidget);
    });

    testWidgets('the ⋮ menu open when the check goes: the page leaves from '
        'under it, and a row picked then sends nothing', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await openMenu(tester);
      seed([unnamed]);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(page(), findsNothing);
      expect(byId(SemanticsIds.checkDetailPause), findsOneWidget);
      await tester.tap(byId(SemanticsIds.checkDetailPause));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(byId(SemanticsIds.checkDetailPause), findsNothing);
      expect(sent<ChecksEnabledRequested>(), isEmpty);
      expect(find.text(en.calendarCheckSaveFailed), findsNothing);
      expect(byId(SemanticsIds.checksBody), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('the Delete dialog open when the check goes: nothing sent, '
        'nothing thrown', (tester) async {
      await openChecks(tester, checks: _PublishingStore());
      await openCheck(tester, 'named');
      await pick(tester, SemanticsIds.checkDetailDelete);
      seed([unnamed]);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(page(), findsNothing);
      // The dialog stands over the Checks page; confirming it finds no page.
      await tester.tap(byId(SemanticsIds.sheetConfirm));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(byId(SemanticsIds.sheetConfirm), findsNothing);
      expect(sent<ChecksDeleteRequested>(), isEmpty);
      expect(find.text(en.calendarCheckDeleteFailed), findsNothing);
      expect(tester.takeException(), isNull);
    });

    group('a store that answers false', () {
      testWidgets('for pause: said once', (tester) async {
        await openChecks(tester, checks: _RefusingStore());
        await openCheck(tester, 'named');
        await pick(tester, SemanticsIds.checkDetailPause);
        expect(sent<ChecksEnabledRequested>(), hasLength(1));
        expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
        expect(page(), findsOneWidget);
        await hideMessage(tester);
      });

      testWidgets('for a copy\'s save: said once, the page stays', (
        tester,
      ) async {
        await openChecks(tester, checks: _RefusingStore());
        await openCheck(tester, 'named');
        await pick(tester, SemanticsIds.checkDetailDuplicate);
        await CheckEditorRobot(tester).save();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(sent<ChecksSaveRequested>(), hasLength(1));
        expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
        expect(page(), findsOneWidget);
        await hideMessage(tester);
      });

      testWidgets('for delete: said once in the delete\'s words', (
        tester,
      ) async {
        await openChecks(tester, checks: _RefusingStore());
        await openCheck(tester, 'named');
        await pick(tester, SemanticsIds.checkDetailDelete);
        await tester.tap(byId(SemanticsIds.sheetConfirm));
        await settle(tester);
        await tester.pumpAndSettle();
        expect(sent<ChecksDeleteRequested>(), hasLength(1));
        expect(find.text(en.calendarCheckDeleteFailed), findsOneWidget);
        expect(page(), findsOneWidget);
        await hideMessage(tester);
      });
    });

    group('once the editor has closed the list is asked again once', () {
      testWidgets('Edit left by ✕', (tester) async {
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'named');
        await tester.tap(byId(SemanticsIds.checkDetailEdit));
        await tester.pumpAndSettle();
        final before = log.asks;
        await CheckEditorRobot(tester).close();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(log.asks - before, 1);
      });

      testWidgets('Edit saved: behind the relist the store queued', (
        tester,
      ) async {
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'named');
        await tester.tap(byId(SemanticsIds.checkDetailEdit));
        await tester.pumpAndSettle();
        final from = log.events.length;
        final robot = CheckEditorRobot(tester);
        await robot.typeName('Squats');
        await robot.save();
        await settle(tester);
        await tester.pumpAndSettle();
        final after = log.events.sublist(from);
        final asks = [
          for (final (i, event) in after.indexed)
            if (event is ChecksResumed || event is ChecksDayChanged) i,
        ];
        final relist = after.lastIndexWhere((e) => e is ChecksStoreChanged);
        expect(relist, isNonNegative);
        expect(asks, [greaterThan(relist)]);
      });

      testWidgets('Edit refused: once, and the refusal still says so', (
        tester,
      ) async {
        await openChecks(tester);
        await openCheck(tester, 'named');
        await tester.tap(byId(SemanticsIds.checkDetailEdit));
        await tester.pumpAndSettle();
        final before = log.asks;
        final robot = CheckEditorRobot(tester);
        await robot.typeName('Squats');
        await robot.save();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(log.asks - before, 1);
        expect(find.text(en.calendarCheckSaveFailed), findsOneWidget);
        await hideMessage(tester);
      });

      testWidgets('Duplicate left by ✕', (tester) async {
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'named');
        await pick(tester, SemanticsIds.checkDetailDuplicate);
        final before = log.asks;
        await CheckEditorRobot(tester).close();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(log.asks - before, 1);
      });

      testWidgets('Duplicate taken: the flow\'s one, then the Checks page\'s '
          'own as the page leaves over it', (tester) async {
        await openChecks(tester, checks: _PublishingStore());
        await openCheck(tester, 'named');
        await pick(tester, SemanticsIds.checkDetailDuplicate);
        final before = log.asks;
        await CheckEditorRobot(tester).save();
        await settle(tester);
        await tester.pumpAndSettle();
        expect(page(), findsNothing);
        expect(log.asks - before, 2);
      });
    });

    group('looks', () {
      /// Every label of the bar and the open menu: drawn whole, on screen.
      void expectWhole(WidgetTester tester, List<String> labels) {
        final screen = Offset.zero & tester.view.physicalSize;
        for (final label in labels) {
          final text = find.text(label);
          expect(text, findsOneWidget, reason: label);
          final paragraph = tester.renderObject<RenderParagraph>(text);
          expect(paragraph.didExceedMaxLines, isFalse, reason: label);
          final rect = tester.getRect(text);
          expect(screen.contains(rect.topLeft), isTrue, reason: label);
          expect(rect.right, lessThanOrEqualTo(screen.right), reason: label);
        }
      }

      testWidgets('German at 2.0 on 360 × 780: the bar and the open menu, '
          'nothing overflows, no label cut', (tester) async {
        final de = lookupAppLocalizations(const Locale('de'));
        await openChecks(tester, locale: const Locale('de'), textScale: 2.0);
        await openCheck(tester, 'named');
        expect(tester.takeException(), isNull);
        await openMenu(tester);
        expect(tester.takeException(), isNull);
        expectWhole(tester, [
          de.calendarCheckPause,
          de.calendarCheckDuplicate,
          de.delete,
        ]);
      });

      testWidgets('dark: a paused check\'s menu reads Resume, Delete in '
          'error', (tester) async {
        seed([named.copyWith(enabled: false), unnamed]);
        await openChecks(tester, dark: true);
        await openCheck(tester, 'named');
        await openMenu(tester);
        expect(
          row(tester, SemanticsIds.checkDetailPause).label,
          en.calendarCheckResume,
        );
        final delete = tester.widget<FormMenuItemRow>(
          find.byWidgetPredicate(
            (w) =>
                w is FormMenuItemRow &&
                w.identifier == SemanticsIds.checkDetailDelete,
          ),
        );
        expect(delete.color, AppTheme.dark().colorScheme.error);
        expect(tester.takeException(), isNull);
      });

      testWidgets('Romanian', (tester) async {
        final ro = lookupAppLocalizations(const Locale('ro'));
        await openChecks(tester, locale: const Locale('ro'));
        await openCheck(tester, 'named');
        expect(editButton(tester).tooltip, ro.calendarCheckEdit);
        await openMenu(tester);
        expectWhole(tester, [
          ro.calendarCheckPause,
          ro.calendarCheckDuplicate,
          ro.delete,
        ]);
      });

      testWidgets('the guidelines with the menu closed and open', (
        tester,
      ) async {
        final handle = tester.ensureSemantics();
        await openChecks(tester);
        await openCheck(tester, 'named');
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        await openMenu(tester);
        await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
        await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
        await expectLater(tester, meetsGuideline(textContrastGuideline));
        handle.dispose();
      });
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

  group('custom timeframes (T6)', () {
    CalendarCheck shaped(
      String id, {
      TargetPeriod period = TargetPeriod.week,
      int every = 1,
      bool once = false,
      DateTime? startDay,
      DateTime? endDay,
    }) => CalendarCheck(
      id: id,
      name: 'Gym $id',
      period: period,
      every: every,
      once: once,
      start: once ? CheckStart.date : CheckStart.firstEvent,
      startDay: startDay,
      endDay: endDay,
      rules: const [CheckRule(target: 3)],
      sortOrder: created,
      createdAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: created++)),
    );

    DateTime day(int y, int m, int d) => DateTime.utc(y, m, d);

    // Today is Monday 7 December 2026; Gym happens every day since 2025.
    final twoWeeks = shaped(
      'two-weeks',
      every: 2,
      startDay: day(2026, 1, 5),
      endDay: day(2027, 3, 31),
    );
    final threeDays = shaped(
      'three-days',
      period: TargetPeriod.day,
      every: 3,
      startDay: day(2026, 1, 1),
    );
    final twoYears = shaped(
      'two-years',
      period: TargetPeriod.year,
      every: 2,
      startDay: day(2025, 1, 1),
    );
    final ended = shaped('ended', endDay: day(2026, 6, 17));
    final none = shaped('none', endDay: day(2024, 3, 1));
    CalendarCheck once(String id, DateTime from, DateTime to) => shaped(
      id,
      period: TargetPeriod.day,
      once: true,
      startDay: from,
      endDay: to,
    );
    final before = once('before', day(2027, 1, 4), day(2027, 4, 3));
    final during = once('during', day(2026, 11, 1), day(2027, 1, 29));
    final after = once('after', day(2026, 9, 1), day(2026, 11, 29));
    final all = [
      twoWeeks,
      threeDays,
      twoYears,
      ended,
      none,
      before,
      during,
      after,
    ];

    final labels = CheckLabels.fromCatalogue(en);

    Future<void> openOn(
      WidgetTester tester,
      CalendarCheck stored, {
      Locale locale = const Locale('en'),
      double? textScale,
      FutureOr<CalendarCheckService>? checks,
    }) async {
      seed(all);
      await openChecks(
        tester,
        locale: locale,
        textScale: textScale,
        checks: checks,
      );
      await openCheck(tester, stored.id);
    }

    Finder heading(String text) => find.text(FormSectionLabel.capitals(text));

    String valueOf(WidgetTester tester, String id) => tester
        .widget<ReportDetailReadRow>(
          find.byWidgetPredicate(
            (w) => w is ReportDetailReadRow && w.identifier == id,
          ),
        )
        .value;

    Finder scrollable() => find
        .descendant(
          of: byId(SemanticsIds.checkDetailBody),
          matching: find.byType(Scrollable),
        )
        .first;

    Future<void> reveal(WidgetTester tester, Finder target) async {
      await tester.scrollUntilVisible(target, 200, scrollable: scrollable());
      await tester.pump();
    }

    Finder sheet() => find.byType(CalendarCheckPeriodSheet);

    String sheetTitle(WidgetTester tester) => tester
        .widget<FormSheetHeader>(
          find.descendant(of: sheet(), matching: find.byType(FormSheetHeader)),
        )
        .title;

    testWidgets('every 2 weeks with an end: This period, an Until row, a '
        'strip of its periods over the months, rows headed Periods and '
        'labelled by their range', (tester) async {
      await openOn(tester, twoWeeks);
      expect(heading(en.calendarCheckThisPeriod), findsOneWidget);
      expect(byId(SemanticsIds.checkDetailStreak), findsOneWidget);
      // The day chosen, as the editor shows it — not the last day of the
      // two weeks that hold it.
      expect(
        valueOf(tester, SemanticsIds.checkDetailUntil),
        labels.longDate(day(2027, 3, 31)),
      );
      await reveal(tester, byId(SemanticsIds.checkDetailStrip));
      final strip = tester.widget<CalendarCheckYearStripRow>(
        find.byType(CalendarCheckYearStripRow),
      );
      // The most two-week periods a year can list, a running one listed out
      // of place among them.
      expect(strip.marks.slots, 27);
      final kinds = {
        for (final mark in strip.marks.marks) mark.slot: mark.kind,
      };
      expect(
        kinds[strip.marks.marks.map((m) => m.slot).reduce(math.max)],
        CheckMarkKind.future,
        reason: 'periods to come, up to the year\'s end',
      );
      // The weekly strip's axis: every month, at its first period's slot.
      expect(strip.marks.axis.map((a) => a.short), [
        'Jan',
        'Feb',
        'Mar',
        'Apr',
        'May',
        'Jun',
        'Jul',
        'Aug',
        'Sep',
        'Oct',
        'Nov',
        'Dec',
      ]);
      expect(
        find.descendant(
          of: find.byType(CalendarCheckYearStripRow),
          matching: find.byType(CheckYearAxis),
        ),
        findsOneWidget,
      );
      expect(heading(en.calendarCheckPeriodsSection), findsOneWidget);
      final running = day(2026, 12, 7);
      await reveal(tester, byId(SemanticsIds.checkDetailPeriod(running)));
      final row = tester.widget<CalendarCheckPeriodRow>(
        find.byWidgetPredicate(
          (w) => w is CalendarCheckPeriodRow && w.period.start == running,
        ),
      );
      expect(row.period.end, day(2026, 12, 20));
      expect(row.kind, twoWeeks.shape);
      expect(
        tester
            .widget<FormMeterRow>(
              find.descendant(
                of: find.byWidget(row),
                matching: find.byType(FormMeterRow),
              ),
            )
            .label,
        labels.range(running, day(2026, 12, 20), today: running, row: true),
      );
    });

    testWidgets('every 3 days: the daily form — month shares, rows under '
        'month labels', (tester) async {
      await openOn(tester, threeDays);
      expect(byId(SemanticsIds.checkDetailNavTitle), findsOneWidget);
      await reveal(tester, byId(SemanticsIds.checkDetailStrip));
      final strip = tester.widget<CalendarCheckYearStripRow>(
        find.byType(CalendarCheckYearStripRow),
      );
      expect(strip.marks.slots, DateTime.monthsPerYear);
      expect(strip.marks.axis, hasLength(DateTime.monthsPerYear));
      expect(heading(en.calendarCheckPeriodsSection), findsOneWidget);
      expect(heading(labels.monthName(2026, 12)), findsOneWidget);
    });

    testWidgets('every 2 years: no nav, the rows are the periods', (
      tester,
    ) async {
      await openOn(tester, twoYears);
      expect(byId(SemanticsIds.checkDetailNavTitle), findsNothing);
      await reveal(
        tester,
        byId(SemanticsIds.checkDetailPeriod(day(2025, 1, 1))),
      );
      expect(
        find.byType(CalendarCheckPeriodRow),
        findsOneWidget,
        reason: 'one period, 2025 – 2026',
      );
    });

    testWidgets('an ended weekly check: Ended in place of Now, the streak '
        'read back, Until, the nav on its last year, Pause held in place', (
      tester,
    ) async {
      await openOn(tester, ended);
      expect(byId(SemanticsIds.checkDetailEnded), findsOneWidget);
      expect(
        valueOf(tester, SemanticsIds.checkDetailEnded),
        labels.longDate(day(2026, 6, 21)),
      );
      expect(byId(SemanticsIds.checkDetailRule(0)), findsNothing);
      expect(heading(en.overviewPeriodThisWeek), findsNothing);
      expect(byId(SemanticsIds.checkDetailStreak), findsOneWidget);
      expect(
        valueOf(tester, SemanticsIds.checkDetailUntil),
        labels.longDate(day(2026, 6, 17)),
        reason: 'the day chosen; Ended names its week\'s last day',
      );
      expect(byId(SemanticsIds.checkDetailNavTitle), findsOneWidget);

      await tester.tap(byId(SemanticsIds.checkDetailMore));
      await tester.pumpAndSettle();
      final pause = find.byWidgetPredicate(
        (w) =>
            w is FormMenuItemRow &&
            w.identifier == SemanticsIds.checkDetailPause,
      );
      expect(pause, findsOneWidget, reason: 'held in place, never hidden');
      expect(tester.widget<FormMenuItemRow>(pause).enabled, isFalse);
      expect(
        tester
            .widget<PopupMenuItem<Object?>>(
              find.ancestor(
                of: pause,
                matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
              ),
            )
            .enabled,
        isFalse,
      );
    });

    Future<void> openExtra(WidgetTester tester, CalendarCheck extra) async {
      seed([...all, extra]);
      await openChecks(tester);
      await openCheck(tester, extra.id);
    }

    testWidgets('Until is the day chosen, not its period\'s last day', (
      tester,
    ) async {
      await openExtra(
        tester,
        shaped(
          'fortnight',
          every: 2,
          startDay: day(2026, 11, 30),
          endDay: day(2027, 3, 14),
        ),
      );
      expect(valueOf(tester, SemanticsIds.checkDetailUntil), 'March 14, 2027');
    });

    testWidgets("Ended is the last period's end, Until the day chosen", (
      tester,
    ) async {
      // Wednesday 25 November: its week ends on Sunday the 29th.
      await openExtra(tester, shaped('mid-week', endDay: day(2026, 11, 25)));
      expect(
        valueOf(tester, SemanticsIds.checkDetailEnded),
        'November 29, 2026',
      );
      expect(
        valueOf(tester, SemanticsIds.checkDetailUntil),
        'November 25, 2026',
      );
    });

    testWidgets('a last day before the first period: ended, no year, no '
        'error', (tester) async {
      await openOn(tester, none);
      expect(tester.takeException(), isNull);
      expect(byId(SemanticsIds.checkDetailEnded), findsOneWidget);
      expect(
        valueOf(tester, SemanticsIds.checkDetailEnded),
        labels.longDate(day(2024, 3, 1)),
      );
      expect(byId(SemanticsIds.checkDetailStrip), findsNothing);
      expect(byId(SemanticsIds.checkDetailNavTitle), findsNothing);
    });

    void timeframeIs(WidgetTester tester, CalendarCheck check) {
      expect(heading(en.calendarCheckTimeframe), findsOneWidget);
      expect(
        valueOf(tester, SemanticsIds.checkDetailFrom),
        labels.longDate(check.startDay!),
      );
      expect(
        valueOf(tester, SemanticsIds.checkDetailUntil),
        labels.longDate(check.endDay!),
      );
      expect(
        valueOf(tester, SemanticsIds.checkDetailLength),
        labels.lengthValue(90),
      );
      expect(byId(SemanticsIds.checkDetailWhatCounted), findsOneWidget);
      for (final id in [
        SemanticsIds.checkDetailStreak,
        SemanticsIds.checkDetailKept,
        SemanticsIds.checkDetailStrip,
        SemanticsIds.checkDetailNavTitle,
      ]) {
        expect(byId(id), findsNothing, reason: '$id: no So far, no year');
      }
      expect(heading(en.calendarCheckSoFar), findsNothing);
    }

    FormPickerRow whatCounted(WidgetTester tester) =>
        tester.widget<FormPickerRow>(
          find.byWidgetPredicate(
            (w) =>
                w is FormPickerRow &&
                w.identifier == SemanticsIds.checkDetailWhatCounted,
          ),
        );

    testWidgets('one-time, before its first day: Counts from, the '
        'Timeframe, What counted held in place', (tester) async {
      await openOn(tester, before);
      expect(byId(SemanticsIds.checkDetailSince), findsOneWidget);
      expect(byId(SemanticsIds.checkDetailRule(0)), findsNothing);
      timeframeIs(tester, before);
      expect(whatCounted(tester).enabled, isFalse);
    });

    testWidgets('one-time, during: Now over its rules, the Timeframe; What '
        'counted opens the one period\'s sheet, which has no action', (
      tester,
    ) async {
      await openOn(tester, during);
      expect(heading(en.calendarCheckStartThisPeriod('other')), findsOneWidget);
      expect(byId(SemanticsIds.checkDetailRule(0)), findsOneWidget);
      timeframeIs(tester, during);
      expect(whatCounted(tester).enabled, isTrue);
      await reveal(tester, byId(SemanticsIds.checkDetailWhatCounted));
      await tester.tap(byId(SemanticsIds.checkDetailWhatCounted));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(sheet(), findsOneWidget);
      expect(
        sheetTitle(tester),
        labels.range(
          day(2026, 11, 1),
          day(2027, 1, 29),
          today: day(2026, 12, 7),
        ),
      );
      expect(
        find.descendant(
          of: sheet(),
          matching: byId(SemanticsIds.checkPeriodRule(0)),
        ),
        findsOneWidget,
        reason: 'the evidence has landed',
      );
      expect(byId(SemanticsIds.checkPeriodExclude), findsNothing);
    });

    testWidgets('one-time, after: Ended with the verdict\'s word over its '
        'last figures, no separate Ended row', (tester) async {
      await openOn(tester, after);
      expect(heading(en.calendarCheckStateEnded), findsOneWidget);
      expect(byId(SemanticsIds.checkDetailRule(0)), findsOneWidget);
      expect(byId(SemanticsIds.checkDetailEnded), findsNothing);
      expect(
        find.text(FormSectionLabel.capitals(en.calendarCheckStateKept)),
        findsOneWidget,
      );
      timeframeIs(tester, after);
      expect(whatCounted(tester).enabled, isTrue);
    });

    testWidgets('one-time, after, switched off: the verdict\'s word, never '
        'Paused', (tester) async {
      seed([
        for (final check in all)
          check.id == after.id ? after.copyWith(enabled: false) : check,
      ]);
      await openChecks(tester);
      await openCheck(tester, after.id);
      expect(heading(en.calendarCheckStateEnded), findsOneWidget);
      expect(
        find.text(FormSectionLabel.capitals(en.calendarCheckStateKept)),
        findsOneWidget,
      );
      expect(
        find.text(FormSectionLabel.capitals(en.calendarCheckStatePaused)),
        findsNothing,
      );
    });

    testWidgets('a custom period\'s sheet: its range as the title, the '
        'other branch\'s words, and the press carries the shape', (
      tester,
    ) async {
      await openOn(tester, twoWeeks, checks: _PublishingStore());
      final previous = day(2026, 11, 23);
      await reveal(tester, byId(SemanticsIds.checkDetailPeriod(previous)));
      await tester.tap(byId(SemanticsIds.checkDetailPeriod(previous)));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(
        sheetTitle(tester),
        labels.range(previous, day(2026, 12, 6), today: day(2026, 12, 7)),
      );
      expect(find.text(en.calendarCheckLeaveOut('other')), findsWidgets);
      await tester.tap(byId(SemanticsIds.checkPeriodExclude));
      await settle(tester);
      await tester.pumpAndSettle();
      expect(CalendarChecks.byId(twoWeeks.id)!.excused, {previous});
      expect(
        tester
            .widget<FormActionRow>(
              find.byWidgetPredicate(
                (w) =>
                    w is FormActionRow &&
                    w.identifier == SemanticsIds.checkPeriodExclude,
              ),
            )
            .label,
        en.calendarCheckCountAgain('other'),
      );
    });

    testWidgets('a range title wraps in the sheet\'s header in German at '
        '2.0, never clipped', (tester) async {
      await openOn(
        tester,
        twoWeeks,
        locale: const Locale('de'),
        textScale: 2.0,
      );
      final row = byId(SemanticsIds.checkDetailPeriod(day(2026, 12, 7)));
      await reveal(tester, row);
      await tester.tap(row);
      await settle(tester);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      final title = find.descendant(
        of: find.byType(FormSheetHeader),
        matching: find.byWidgetPredicate(
          (w) => w is Text && w.data == sheetTitle(tester),
        ),
      );
      final paragraph = tester.renderObject<RenderParagraph>(
        find.descendant(of: title, matching: find.byType(RichText)),
      );
      expect(paragraph.didExceedMaxLines, isFalse);
    });

    // Every state at 360 wide in en, de and ro at 1.0 and 2.0: nothing
    // overflows, the date rows reserve one count of lines — the templates',
    // whatever date each shows — and the period rows are one height.
    for (final stored in all) {
      for (final locale in const ['en', 'de', 'ro']) {
        for (final scale in const [1.0, 2.0]) {
          testWidgets('${stored.id} in $locale at $scale: no overflow, rows '
              'sized by templates', (tester) async {
            await openOn(
              tester,
              stored,
              locale: Locale(locale),
              textScale: scale,
            );
            expect(tester.takeException(), isNull);
            final dates = find.byWidgetPredicate(
              (w) =>
                  w is ReportDetailReadRow &&
                  const {
                    SemanticsIds.checkDetailUntil,
                    SemanticsIds.checkDetailEnded,
                    SemanticsIds.checkDetailFrom,
                  }.contains(w.identifier),
            );
            expect({
              for (final row in tester.widgetList<ReportDetailReadRow>(dates))
                row.captionLines,
            }, hasLength(lessThanOrEqualTo(1)));
            final rows = find.byType(CalendarCheckPeriodRow);
            expect(
              {
                for (final element in rows.evaluate())
                  tester.getSize(find.byWidget(element.widget)).height,
              }.length,
              lessThanOrEqualTo(1),
            );
          });
        }
      }
    }
  });
}
