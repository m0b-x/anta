import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/bloc/calendar/calendar_bloc.dart';
import 'package:anta/bloc/calendar_checks/calendar_checks_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/calendar_checks.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart' show AppDatabase;
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_check.dart';
import 'package:anta/models/calendar_event.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/recurrence_rule.dart';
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
import 'package:anta/widgets/value_change_highlight.dart';

import '../database/support/db_test_support.dart';
import '../goldens/support/golden_fonts.dart';
import 'support/calendar_check_editor_robot.dart';
import 'support/calendar_check_rule_robot.dart';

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

/// A store that takes every create and edit and publishes it through the
/// facade as the real one does, with no database under the fake clock.
class _PublishingStore implements CalendarCheckService {
  int _made = 0;

  static void _publish(Iterable<CalendarCheck> checks) =>
      CalendarChecks.updateCache(List.unmodifiable(checks));

  @override
  Future<CalendarCheck?> create(CalendarCheck draft) async {
    final check = draft.copyWith(
      id: 'made-${_made++}',
      sortOrder: CalendarChecks.all.length,
    );
    _publish([...CalendarChecks.all, check]);
    return check;
  }

  @override
  Future<CheckWriteOutcome> save(
    CalendarCheck check, {
    CalendarCheck? base,
  }) async {
    final stored = CalendarChecks.byId(check.id);
    if (stored == null) return CheckWriteOutcome.refused;
    final landed = base == null ? check : check.landOn(stored, from: base);
    _publish([
      for (final live in CalendarChecks.all)
        live.id == check.id ? landed : live,
    ]);
    return CheckWriteOutcome.written;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// A row a save just created is revealed on the Checks page: scrolled into
/// view and flashed, the categories page's way — on the way back when a
/// page covered the list as the copy was made — and nothing else is.
void main() {
  late _QuietCalendarBloc calendar;
  late ImportExportBloc importExport;
  late AppDatabase db;

  setUpAll(loadGoldenFonts);

  setUp(() async {
    DatabaseLifecycle.notifyDatabaseSwitching();
    SettingsService.reset();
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
    // More rows than a 360 × 780 screen holds, all in one group.
    CalendarChecks.updateCache(
      List.unmodifiable([
        for (var i = 0; i < 20; i++)
          CalendarCheck(
            id: 'c$i',
            name: 'Check $i',
            rules: const [CheckRule(target: 3)],
            sortOrder: i,
            createdAt: DateTime.utc(2026, 1, 1).add(Duration(minutes: i)),
          ),
      ]),
    );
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
  /// time and pumped frames are interleaved.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 14; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 60));
    }
  }

  CalendarChecksBloc checksOf(WidgetTester tester) =>
      tester.element(byId(SemanticsIds.checksBody)).read<CalendarChecksBloc>();

  ScrollPosition positionOf(WidgetTester tester) => tester
      .state<ScrollableState>(
        find.descendant(
          of: find.byType(CustomScrollView),
          matching: find.byType(Scrollable),
        ),
      )
      .position;

  /// Whether [highlight]'s own box draws the flash's border.
  bool flashes(WidgetTester tester, Finder highlight) {
    final box = tester.widget<DecoratedBox>(
      find.descendant(of: highlight, matching: find.byType(DecoratedBox)).first,
    );
    return (box.decoration as BoxDecoration).border != null;
  }

  /// How many rows on screen draw the flash.
  int flashingRows(WidgetTester tester) => find
      .byType(ValueChangeHighlight)
      .evaluate()
      .where((element) => flashes(tester, find.byWidget(element.widget)))
      .length;

  Finder highlightOf(String id) => find.ancestor(
    of: byId(SemanticsIds.checksRow(id)),
    matching: find.byType(ValueChangeHighlight),
  );

  /// Pumps until the row of [id] flashes; whether it did.
  Future<bool> flashed(WidgetTester tester, String id) async {
    for (var i = 0; i < 40; i++) {
      if (highlightOf(id).evaluate().isNotEmpty &&
          flashes(tester, highlightOf(id))) {
        return true;
      }
      await tester.pump(const Duration(milliseconds: 50));
    }
    return false;
  }

  /// The row of [id] lies wholly inside the list's viewport.
  void expectOnScreen(WidgetTester tester, String id) {
    final row = tester.getRect(byId(SemanticsIds.checksRow(id)));
    final list = tester.getRect(find.byType(CustomScrollView));
    expect(row.top, greaterThanOrEqualTo(list.top));
    expect(row.bottom, lessThanOrEqualTo(list.bottom));
  }

  Future<void> open(WidgetTester tester, {bool reducedMotion = false}) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1.0;
    tester.view.physicalSize = const Size(360, 780);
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
          locale: const Locale('en'),
          navigatorKey: AppNavigator.navigatorKey,
          navigatorObservers: [AppNavigator.routeObserver],
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(disableAnimations: reducedMotion),
            child: child!,
          ),
          onGenerateInitialRoutes: (_) => [
            MaterialPageRoute<void>(
              settings: const RouteSettings(
                name: 'calendarChecks',
                arguments: NavDestination(NavDestinationKind.calendarChecks),
              ),
              builder: (_) => CalendarChecksPage.forTesting(
                service: CalendarCheckReportService(),
                checks: _PublishingStore(),
                clock: () => DateTime(2026, 12, 7, 10),
                sliceClock: () => Duration.zero,
              ),
            ),
          ],
          onGenerateRoute: (_) => null,
        ),
      ),
    );
    await settle(tester);
    await tester.pumpAndSettle();
  }

  /// + opens the editor; one rule, the name, Save — tapped here rather than
  /// through the robot, whose settle would run the whole flash out.
  Future<void> saveNew(WidgetTester tester, String name) async {
    await tester.tap(byId(SemanticsIds.checksAdd));
    await tester.pumpAndSettle();
    final robot = CheckEditorRobot(tester);
    await robot.tapAddRule();
    await CheckRuleRobot(tester).done();
    await robot.typeName(name);
    final save = byId(SemanticsIds.checkEditorSave);
    await tester.ensureVisible(save);
    await tester.pumpAndSettle();
    await tester.tap(save);
    await tester.pump();
  }

  CalendarCheck draft(String name) => CalendarCheck(
    id: '',
    name: name,
    rules: const [CheckRule(target: 3)],
    createdAt: DateTime.utc(2026, 12, 7),
  );

  testWidgets('a create from the + ends with its row on screen, flashing, '
      'and no other', (tester) async {
    await open(tester);
    expect(byId(SemanticsIds.checksRow('c19')), findsNothing);
    expect(flashingRows(tester), 0, reason: 'a mounted row never flashes');

    await saveNew(tester, 'Cardio');
    expect(await flashed(tester, 'made-0'), isTrue);
    expect(flashingRows(tester), 1);
    expectOnScreen(tester, 'made-0');

    await tester.pumpAndSettle();
    expect(flashes(tester, highlightOf('made-0')), isFalse, reason: 'fades');
    expect(tester.takeException(), isNull);
  });

  testWidgets('under reduced motion the row lands with no animation left '
      'running', (tester) async {
    await open(tester, reducedMotion: true);
    final position = positionOf(tester);
    final offsets = <double>{};
    void record() => offsets.add(position.pixels);
    position.addListener(record);
    addTearDown(() => position.removeListener(record));

    await saveNew(tester, 'Cardio');
    var flashedAny = false;
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      if (flashingRows(tester) > 0) flashedAny = true;
    }
    expectOnScreen(tester, 'made-0');
    expect(flashedAny, isFalse);
    // Jumps: the estimate, a pull back inside, the row ensured — never the
    // run of offsets a scroll animation passes through.
    expect(offsets, isNotEmpty);
    expect(offsets.length, lessThanOrEqualTo(3));
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('a create while a page covers the list is revealed on the way '
      'back', (tester) async {
    await open(tester);
    final bloc = checksOf(tester);
    unawaited(
      AppNavigator.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('a check')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    bloc.add(ChecksSaveRequested(draft('Cardio')));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(bloc.state, isA<ChecksReady>());
    expect(
      (bloc.state as ChecksReady).summaries.map((s) => s.check.id),
      contains('made-0'),
    );

    AppNavigator.navigatorKey.currentState!.pop();
    expect(await flashed(tester, 'made-0'), isTrue);
    await tester.pumpAndSettle();
    expectOnScreen(tester, 'made-0');
  });

  testWidgets('a create while a page covers the list moves nothing until '
      'the way back', (tester) async {
    // Reduced motion jumps at once: an animated scroll under a covering
    // page would wait on its muted ticker either way.
    await open(tester, reducedMotion: true);
    final bloc = checksOf(tester);
    final position = positionOf(tester);
    unawaited(
      AppNavigator.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('a check')),
        ),
      ),
    );
    await tester.pumpAndSettle();

    bloc.add(ChecksSaveRequested(draft('Cardio')));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(CalendarChecks.byId('made-0'), isNotNull);
    expect(position.pixels, 0, reason: 'held while covered');

    AppNavigator.navigatorKey.currentState!.pop();
    await tester.pumpAndSettle();
    expect(position.pixels, greaterThan(0));
    expectOnScreen(tester, 'made-0');
  });

  testWidgets('a newer reveal ends the older one: the row whose scroll it '
      'cut short never flashes', (tester) async {
    await open(tester);
    final bloc = checksOf(tester);
    final position = positionOf(tester);

    bool flashing(String id) =>
        highlightOf(id).evaluate().isNotEmpty &&
        flashes(tester, highlightOf(id));

    // At the end of the list the new rows are built under its edge, so the
    // first reveal's row is on hand when the second one cuts it short.
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    final start = position.pixels;

    bloc.add(ChecksSaveRequested(draft('One')));
    for (var i = 0; i < 40 && position.pixels == start; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(position.pixels, greaterThan(start), reason: 'the first scroll');
    expect(highlightOf('made-0'), findsOneWidget);

    bloc.add(ChecksSaveRequested(draft('Two')));
    var one = false;
    var two = false;
    for (var i = 0; i < 60; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 16));
      one = one || flashing('made-0');
      two = two || flashing('made-1');
    }
    await tester.pumpAndSettle();
    expect(one, isFalse);
    expect(two, isTrue);
    expectOnScreen(tester, 'made-1');
  });

  testWidgets('an edit reveals nothing', (tester) async {
    await open(tester);
    final position = positionOf(tester);
    expect(position.pixels, 0);

    final last = CalendarChecks.byId('c19')!;
    checksOf(tester).add(ChecksSaveRequested(last.copyWith(name: 'Renamed')));
    await settle(tester);
    await tester.pumpAndSettle();
    expect(CalendarChecks.byId('c19')!.name, 'Renamed');
    expect(position.pixels, 0);
    expect(flashingRows(tester), 0);
  });

  testWidgets('a list shorter than the screen still answers a drag', (
    tester,
  ) async {
    // The reveal gave the list a controller of its own, and a scroll view
    // with one is always scrollable only when it says so.
    CalendarChecks.updateCache(List.unmodifiable(CalendarChecks.all.take(2)));
    await open(tester);
    final position = positionOf(tester);
    expect(position.maxScrollExtent, 0);
    expect(position.physics.shouldAcceptUserOffset(position), isTrue);
  });
}
