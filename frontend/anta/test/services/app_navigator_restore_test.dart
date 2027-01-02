import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';

import 'package:anta/bloc/charts/chart_bloc.dart';
import 'package:anta/bloc/charts/charts_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/folder.dart' as model;
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/models/saved_chart.dart';
import 'package:anta/pages/all_notes_page.dart';
import 'package:anta/pages/calendar_checks_page.dart';
import 'package:anta/pages/chart_page.dart';
import 'package:anta/pages/charts_page.dart';
import 'package:anta/pages/counter_management_page.dart';
import 'package:anta/pages/optimized_folder_content_page.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/models/restore_location_mode.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/chart_data_service.dart';
import 'package:anta/services/chart_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/navigation_history_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/shell_controller.dart';

import '../database/support/db_test_support.dart';
import '../widgets/support/shell_harness.dart';

/// Launch restore, against the real database and the app's own
/// [AppNavigator] — the half of the feature the observer suite cannot reach.
///
/// The replay is deliberately two-phase: phase 1 resolves the whole chain,
/// phase 2 pushes without ever awaiting a push. Both halves are asserted
/// through a recording observer rather than by settling the pages, because
/// what is under test is *which routes land and how they are stamped*, not
/// what a folder page paints. The routes are never built: the tree is torn
/// down before a frame that would build them.
void main() {
  late AppDatabase db;
  late SettingsService settings;
  late NoteRepository noteRepository;
  late NoteStorageService notes;
  late FolderStorageService folders;
  late NavigationHistoryService history;
  late _RecordingObserver observer;

  setUp(() async {
    db = await openTestDatabase();
    settings = SettingsService.forTesting(db);

    noteRepository = NoteRepository(database: db);
    notes = NoteStorageService(repository: noteRepository);
    await notes.initialize();
    folders = FolderStorageService(repository: FolderRepository(database: db));
    await folders.initialize();
    history = NavigationHistoryService(
      writeDebounce: const Duration(milliseconds: 10),
    );
    observer = _RecordingObserver();

    GetIt.I.registerSingleton<NoteRepository>(noteRepository);
    GetIt.I.registerSingleton<FolderStorageService>(folders);
    GetIt.I.registerSingleton<NoteStorageService>(notes);
    GetIt.I.registerSingleton<NavigationHistoryService>(history);
  });

  tearDown(() async {
    history.dispose();
    await GetIt.I.reset();
    SettingsService.reset();
    DatabaseLifecycle.notifyDatabaseSwitching();
    await db.close();
  });

  Future<void> pumpApp(WidgetTester tester) async {
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: AppNavigator.navigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        navigatorObservers: [
          AppNavigator.routeObserver,
          NavigationHistoryObserver(history),
          observer,
        ],
        home: const Scaffold(body: Text('root')),
      ),
    );
  }

  /// Tears the app down before any frame builds the restored pages — the
  /// suite is about routes, and building a folder page would drag in every
  /// bloc it reads.
  Future<void> teardownApp(WidgetTester tester) =>
      tester.pumpWidget(const SizedBox.shrink());

  /// Runs the replay for real: drift answers on futures `FakeAsync` would
  /// never complete, and no frame is pumped, so the pushed routes stay
  /// unbuilt.
  Future<void> restore(WidgetTester tester) =>
      tester.runAsync(() => AppNavigator.restoreLastLocation()).then((_) {});

  List<NavDestination> restoredDestinations() => [
    for (final route in observer.pushed)
      if (route.settings.arguments is NavDestination)
        route.settings.arguments as NavDestination,
  ];

  Widget pageOf(Route<dynamic> route, BuildContext context) {
    return (route as PageRouteBuilder<Object?>).pageBuilder(
      context,
      const AlwaysStoppedAnimation<double>(1),
      const AlwaysStoppedAnimation<double>(0),
    );
  }

  testWidgets('parked on Recent restores AllNotesPage in recent mode', (
    tester,
  ) async {
    await settings.saveLastLocationStack(const [
      NavDestination(NavDestinationKind.recentNotes),
    ]);
    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    expect(restoredDestinations(), const [
      NavDestination(NavDestinationKind.recentNotes),
    ]);
    final page = pageOf(
      observer.pushed.single,
      AppNavigator.navigatorKey.currentContext!,
    );
    expect(page, isA<AllNotesPage>());
    expect((page as AllNotesPage).mode, AllNotesMode.recent);

    await teardownApp(tester);
  });

  testWidgets('parked on Checks over the calendar restores both, Checks on '
      'top', (tester) async {
    const stack = [
      NavDestination(NavDestinationKind.calendar),
      NavDestination(NavDestinationKind.calendarChecks),
    ];
    await settings.saveLastLocationStack(stack);
    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    expect(restoredDestinations(), stack);
    final page = pageOf(
      observer.pushed.last,
      AppNavigator.navigatorKey.currentContext!,
    );
    expect(page, isA<CalendarChecksPage>());

    await teardownApp(tester);
  });

  // Opened from the drawer, Checks sits on the root alone: nothing is put
  // beneath it, so back leaves to the root.
  for (final (what, stack) in [
    ('alone', const [NavDestination(NavDestinationKind.calendarChecks)]),
    (
      'over the overview over the calendar',
      const [
        NavDestination(NavDestinationKind.calendar),
        NavDestination(NavDestinationKind.calendarOverview),
        NavDestination(NavDestinationKind.calendarChecks),
      ],
    ),
  ]) {
    testWidgets('parked on Checks $what restores that stack, Checks on top', (
      tester,
    ) async {
      await tester.runAsync(() => settings.saveLastLocationStack(stack));
      await pumpApp(tester);
      observer.clear();

      await restore(tester);

      expect(restoredDestinations(), stack);
      final page = pageOf(
        observer.pushed.last,
        AppNavigator.navigatorKey.currentContext!,
      );
      expect(page, isA<CalendarChecksPage>());

      await teardownApp(tester);
    });
  }

  testWidgets('parked on All notes restores it in all mode', (tester) async {
    await settings.saveLastLocationStack(const [
      NavDestination(NavDestinationKind.allNotes),
    ]);
    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    expect(restoredDestinations(), const [
      NavDestination(NavDestinationKind.allNotes),
    ]);
    final page = pageOf(
      observer.pushed.single,
      AppNavigator.navigatorKey.currentContext!,
    );
    expect(page, isA<AllNotesPage>());
    expect((page as AllNotesPage).mode, AllNotesMode.all);

    await teardownApp(tester);
  });

  testWidgets('a deleted folder truncates the chain at its parent', (
    tester,
  ) async {
    final training = await folders.createFolder(name: 'Training');
    final winter = await folders.createFolder(
      name: 'Winter block',
      parentId: training.id,
    );
    await settings.saveLastLocationStack([
      NavDestination.folder(folderId: training.id, title: 'Training'),
      NavDestination.folder(folderId: winter.id, title: 'Winter block'),
    ]);
    await folders.deleteFolder(winter.id);

    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    expect(restoredDestinations(), [
      NavDestination.folder(folderId: training.id, title: 'Training'),
    ]);

    await teardownApp(tester);
  });

  testWidgets('a folder title is refreshed rather than trusted', (
    tester,
  ) async {
    final training = await folders.createFolder(name: 'Training');
    await settings.saveLastLocationStack([
      NavDestination.folder(folderId: training.id, title: 'Old name'),
    ]);
    await folders.updateFolder(folderId: training.id, name: 'Renamed');

    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    expect(restoredDestinations(), [
      NavDestination.folder(folderId: training.id, title: 'Renamed'),
    ]);

    await teardownApp(tester);
  });

  testWidgets('a moved note is followed into its new folder', (tester) async {
    final training = await folders.createFolder(name: 'Training');
    final recipes = await folders.createFolder(name: 'Recipes');
    final note = await notes.createNote(
      folderId: training.id,
      title: 'Wednesday',
      content: 'squat',
    );
    await settings.saveLastLocationStack([
      NavDestination.folder(folderId: training.id, title: 'Training'),
      NavDestination.note(noteId: note.id, folderId: training.id),
    ]);
    await notes.moveNote(noteId: note.id, targetFolderId: recipes.id);

    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    // The note follows its move; the folder entry beneath it is *not*
    // re-resolved, so Back lands on the folder that was recorded.
    expect(restoredDestinations(), [
      NavDestination.folder(folderId: training.id, title: 'Training'),
      NavDestination.note(noteId: note.id, folderId: recipes.id),
    ]);

    await teardownApp(tester);
  });

  testWidgets("a restored partner's note hands the editor flagged metadata, "
      'so it opens read-only (§6.13)', (tester) async {
    final theirs = await folders.createFolder(name: 'Theirs');
    final note = await notes.createNote(
      folderId: theirs.id,
      title: 'Their plan',
      content: 'plan',
    );
    await settings.saveLastLocationStack([
      NavDestination.note(noteId: note.id, folderId: theirs.id),
    ]);
    await db.customStatement(
      "UPDATE notes SET owner_id = 'partner' WHERE id = ?",
      [note.id],
    );
    await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
    noteRepository.shareCensus.forget();

    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    final page = pageOf(
      observer.pushed.single,
      AppNavigator.navigatorKey.currentContext!,
    );
    expect(page, isA<OptimizedNoteEditorPage>());
    expect((page as OptimizedNoteEditorPage).metadata!.fromPartner, isTrue);

    await teardownApp(tester);
  });

  // Leg 6's door left unpinned: the page is handed whose the folder is from
  // the restore's own read — a cache let go before its first frame must not
  // draw one writable frame of hers (the frames themselves are pinned on
  // the popToFolder door in browser_partner_rows_test).
  testWidgets("a restored partner's folder hands the page its whose-it-is", (
    tester,
  ) async {
    final theirs = await folders.createFolder(name: 'Theirs');
    await settings.saveLastLocationStack([
      NavDestination.folder(folderId: theirs.id, title: 'Theirs'),
    ]);
    await db.customStatement(
      "UPDATE folders SET owner_id = 'partner' WHERE id = ?",
      [theirs.id],
    );
    await db.syncDao.setValue(SyncDao.keySharedOwner, 'partner');
    folders.invalidateCache();

    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    final page = pageOf(
      observer.pushed.single,
      AppNavigator.navigatorKey.currentContext!,
    );
    expect(page, isA<OptimizedFolderContentPage>());
    expect((page as OptimizedFolderContentPage).fromPartner, isTrue);

    await teardownApp(tester);
  });

  testWidgets('a soft-deleted note truncates', (tester) async {
    final training = await folders.createFolder(name: 'Training');
    final note = await notes.createNote(
      folderId: training.id,
      title: 'Wednesday',
      content: 'squat',
    );
    await settings.saveLastLocationStack([
      NavDestination.folder(folderId: training.id, title: 'Training'),
      NavDestination.note(noteId: note.id, folderId: training.id),
    ]);
    await notes.deleteNote(note.id);

    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    expect(restoredDestinations(), [
      NavDestination.folder(folderId: training.id, title: 'Training'),
    ]);

    await teardownApp(tester);
  });

  testWidgets('no push is awaited — every restored route lands in one pass', (
    tester,
  ) async {
    final training = await folders.createFolder(name: 'Training');
    final winter = await folders.createFolder(
      name: 'Winter block',
      parentId: training.id,
    );
    final note = await notes.createNote(
      folderId: winter.id,
      title: 'Wednesday',
      content: 'squat',
    );
    await settings.saveLastLocationStack([
      NavDestination.folder(folderId: training.id, title: 'Training'),
      NavDestination.folder(folderId: winter.id, title: 'Winter block'),
      NavDestination.note(noteId: note.id, folderId: winter.id),
    ]);

    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    // A Navigator push future completes when the route is *popped*, so
    // awaiting the first one would leave the rest queued behind the user's
    // next Back. All three exist the moment the replay returns.
    expect(observer.pushed, hasLength(3));
    expect(restoredDestinations().map((d) => d.kind), [
      NavDestinationKind.folder,
      NavDestinationKind.folder,
      NavDestinationKind.note,
    ]);
    for (final route in observer.pushed) {
      expect(route.isActive, isTrue);
    }

    await teardownApp(tester);
  });

  testWidgets('recording is unsealed even when the mode is off', (
    tester,
  ) async {
    await settings.setRestoreLocationMode(RestoreLocationMode.off);
    await settings.saveLastLocationStack(const [
      NavDestination(NavDestinationKind.calendar),
    ]);
    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    expect(observer.pushed, isEmpty);
    expect(history.isRecording, isTrue);

    await teardownApp(tester);
  });

  testWidgets('recording is unsealed when there is nothing to restore', (
    tester,
  ) async {
    await settings.saveLastLocationStack(const []);
    await pumpApp(tester);
    observer.clear();

    await restore(tester);

    expect(observer.pushed, isEmpty);
    expect(history.isRecording, isTrue);

    await teardownApp(tester);
  });

  testWidgets('a user push during resolution cancels the replay', (
    tester,
  ) async {
    final training = await folders.createFolder(name: 'Training');
    await settings.saveLastLocationStack([
      NavDestination.folder(folderId: training.id, title: 'Training'),
    ]);
    await pumpApp(tester);
    observer.clear();

    await tester.runAsync(() async {
      // Phase 1 is several database round-trips long. The user taps a folder
      // row inside that window; burying their page under the remembered
      // chain is the bug this guards.
      final replay = AppNavigator.restoreLastLocation();
      AppNavigator.navigatorKey.currentState!.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('the user tapped this')),
        ),
      );
      final userPush = observer.pushed.single;
      await replay;
      expect(observer.pushed, [userPush]);
    });

    expect(history.isRecording, isTrue);

    await teardownApp(tester);
  });

  // The sidebar's pages are placed in the shell, not pushed; every other one
  // is a route over it, as on the phone.
  group('on the Mac', () {
    /// The launch's own seat for the replay: the shell mounted, nothing over
    /// it. Only the routes pushed after it count.
    Future<ShellHarness> launch(
      WidgetTester tester, {
      Map<Enum, PlaceRule> places = const {},
    }) async {
      final shell = ShellHarness(history: history, places: places);
      await shell.pump(tester);
      shell.routes.pushed.clear();
      return shell;
    }

    List<Object?> pushedOver(ShellHarness shell) => [
      for (final route in shell.routes.pushed) route.settings.arguments,
    ];

    List<NavDestination?> columnOf(ShellHarness shell, ShellColumn column) => [
      for (final entry in shell.controller.stackOf(column)) entry.destination,
    ];

    List<NavDestination?> listOf(ShellHarness shell) =>
        columnOf(shell, ShellColumn.list);

    List<NavDestination?> detailOf(ShellHarness shell) =>
        columnOf(shell, ShellColumn.detail);

    testWidgets('a section survives a relaunch, with the note beside it', (
      tester,
    ) async {
      final training = await folders.createFolder(name: 'Training');
      final note = await notes.createNote(
        folderId: training.id,
        title: 'Wednesday',
        content: 'squat',
      );
      final notePlace = NavDestination.note(
        noteId: note.id,
        folderId: training.id,
      );
      final before = await launch(tester);
      await restore(tester);
      unawaited(before.open(recentPlace));
      unawaited(before.open(notePlace));
      await tester.runAsync(history.flush);
      await teardownApp(tester);

      history.dispose();
      history = NavigationHistoryService(
        writeDebounce: const Duration(milliseconds: 10),
      );
      GetIt.I.unregister<NavigationHistoryService>();
      GetIt.I.registerSingleton<NavigationHistoryService>(history);
      final after = await launch(tester);
      expect(after.controller.section, isNull);

      await restore(tester);

      expect(after.controller.section, recentPlace);
      final page = after.controller.stackOf(ShellColumn.list).single.page;
      expect((page as AllNotesPage).mode, AllNotesMode.recent);
      expect(detailOf(after), [notePlace]);
      expect(pushedOver(after), isEmpty);
      expect(history.stack, [recentPlace, notePlace]);

      await teardownApp(tester);
    });

    testWidgets("a phone's folder and note replay as its section, with the "
        'note beside it, and a deleted note does not', (tester) async {
      final training = await folders.createFolder(name: 'Training');
      final note = await notes.createNote(
        folderId: training.id,
        title: 'Wednesday',
        content: 'squat',
      );
      final stack = [
        NavDestination.folder(folderId: training.id, title: 'Training'),
        NavDestination.note(noteId: note.id, folderId: training.id),
      ];
      await settings.saveLastLocationStack(stack);
      final shell = await launch(tester);

      await restore(tester);

      expect(shell.controller.section, stack.first);
      expect(listOf(shell), [stack.first]);
      expect(detailOf(shell), [stack.last]);
      expect(pushedOver(shell), isEmpty);
      expect(history.stack, stack);
      await teardownApp(tester);

      await notes.deleteNote(note.id);
      final after = await launch(tester);
      await restore(tester);
      expect(listOf(after), [stack.first]);
      expect(detailOf(after), isEmpty);
      expect(pushedOver(after), isEmpty);

      await teardownApp(tester);
    });

    testWidgets('a road saved at a third level returns to it, a deleted folder '
        'and what lay over it do not', (tester) async {
      final chain = <NavDestination>[];
      for (final name in ['Training', 'Winter', 'Week', 'Monday']) {
        final folder = await folders.createFolder(
          name: name,
          parentId: chain.lastOrNull?.folderId,
        );
        chain.add(NavDestination.folder(folderId: folder.id, title: name));
      }
      final [_, winter, week, monday] = chain;

      Future<void> expectRoad(
        List<NavDestination> saved,
        List<NavDestination?> inList,
      ) async {
        await tester.runAsync(() => settings.saveLastLocationStack(saved));
        final shell = await launch(tester);
        await restore(tester);
        expect(listOf(shell), inList);
        expect(shell.controller.stackOf(ShellColumn.detail), isEmpty);
        expect(pushedOver(shell), isEmpty);
        await tester.runAsync(history.flush);
        await teardownApp(tester);

        history.dispose();
        history = NavigationHistoryService(
          writeDebounce: const Duration(milliseconds: 10),
        );
        GetIt.I.unregister<NavigationHistoryService>();
        GetIt.I.registerSingleton<NavigationHistoryService>(history);
      }

      await expectRoad([winter, week], [winter, week]);
      await expectRoad([winter, week, monday], [winter, week, monday]);
      // Opened from All notes or Root, which the road does not name.
      await expectRoad([allNotesPlace, week], [allNotesPlace, week]);
      await expectRoad([week], [null, week]);
      // Opened from a section that is no list: its own comes with it.
      await expectRoad([calendarPlace, week], [winter, week]);
      await expectRoad([calendarPlace, monday], [winter, week, monday]);
      // So is Charts, whose list holds no notes; a phone leaves the chart too,
      // where the folder was opened from a note over it.
      const chartsPlace = NavDestination(NavDestinationKind.charts);
      final chart = (await tester.runAsync(
        () async => (await ChartService.forTesting(db)).create(
          SavedChart(
            id: '',
            name: 'Weight',
            source: const NotesChartSource(noteIds: ['n1']),
            series: const [ChartSeries(name: 'Weight', key: 'kg')],
            createdAt: DateTime.utc(2026, 12, 1),
          ),
        ),
      ))!;
      await expectRoad([chartsPlace, week], [winter, week]);
      await expectRoad(
        [chartsPlace, NavDestination.chart(chartId: chart.id), week],
        [winter, week],
      );
      // And Checks, whose open check is no place.
      await expectRoad(
        [const NavDestination(NavDestinationKind.calendarChecks), week],
        [winter, week],
      );
      // The phone's, with every folder on the way.
      await expectRoad(chain, [winter, week, monday]);

      await tester.runAsync(() => folders.deleteFolder(week.folderId!));
      await expectRoad(chain, [winter]);
    });

    testWidgets("a phone's calendar views replay as the last one, what stood "
        'between and over them of Settings and the guides left out', (
      tester,
    ) async {
      const overview = NavDestination(NavDestinationKind.calendarOverview);
      const appearance = NavDestination(NavDestinationKind.calendarAppearance);
      await settings.saveLastLocationStack(const [
        calendarPlace,
        NavDestination(NavDestinationKind.settingsHub),
        NavDestination(NavDestinationKind.guideHub),
        overview,
        appearance,
      ]);
      final shell = await launch(tester);

      await restore(tester);

      expect(shell.controller.section, overview);
      expect(pushedOver(shell), isEmpty);

      await teardownApp(tester);
    });

    testWidgets('a chart over All notes, as a phone leaves it, replays beside '
        'that list', (tester) async {
      final chart = (await tester.runAsync(() async {
        final service = await ChartService.forTesting(db);
        return service.create(
          SavedChart(
            id: '',
            name: 'Weight',
            source: const NotesChartSource(noteIds: ['n1']),
            series: const [ChartSeries(name: 'Weight', key: 'kg')],
            createdAt: DateTime.utc(2026, 12, 1),
          ),
        );
      }))!;
      final place = NavDestination.chart(chartId: chart.id);
      await tester.runAsync(
        () => settings.saveLastLocationStack([
          allNotesPlace,
          const NavDestination(NavDestinationKind.calendarAppearance),
          place,
        ]),
      );
      final shell = await launch(tester);

      await restore(tester);

      expect(shell.controller.section, allNotesPlace);
      expect(listOf(shell), [allNotesPlace]);
      expect(detailOf(shell), [place]);
      expect(pushedOver(shell), isEmpty);

      await teardownApp(tester);
    });

    testWidgets('a chart returns beside the Charts list or over its note, with '
        'a note it opened, as either device leaves them, and a deleted one '
        'ends its road there', (tester) async {
      final note = await notes.createNote(
        folderId: (await folders.createFolder(name: 'Training')).id,
        title: 'Weight',
        content: '13.12.2026 92.5kg',
      );
      final folderPlace = NavDestination.folder(
        folderId: note.folderId,
        title: 'Training',
      );
      final notePlace = NavDestination.note(
        noteId: note.id,
        folderId: note.folderId,
      );
      final charts = (await tester.runAsync(() => ChartService.forTesting(db)))!;
      final chart = (await tester.runAsync(
        () => charts.create(
          SavedChart(
            id: '',
            name: 'Weight',
            source: NotesChartSource(noteIds: [note.id]),
            series: const [ChartSeries(name: 'Weight', key: 'kg')],
            createdAt: DateTime.utc(2026, 12, 1),
          ),
        ),
      ))!;
      const chartsPlace = NavDestination(NavDestinationKind.charts);
      final place = NavDestination.chart(chartId: chart.id);

      Future<void> expectRoad(
        List<NavDestination> saved,
        List<NavDestination> inList,
        List<NavDestination> inDetail,
      ) async {
        await tester.runAsync(() => settings.saveLastLocationStack(saved));
        final shell = await launch(tester);
        await restore(tester);
        expect(listOf(shell), inList);
        expect(detailOf(shell), inDetail);
        expect(pushedOver(shell), isEmpty);
        expect(history.stack, [...inList, ...inDetail]);
        await tester.runAsync(history.flush);
        await teardownApp(tester);

        history.dispose();
        history = NavigationHistoryService(
          writeDebounce: const Duration(milliseconds: 10),
        );
        GetIt.I.unregister<NavigationHistoryService>();
        GetIt.I.registerSingleton<NavigationHistoryService>(history);
      }

      await expectRoad([chartsPlace, place], [chartsPlace], [place]);
      await expectRoad(
        [chartsPlace, place, notePlace],
        [chartsPlace],
        [place, notePlace],
      );
      await expectRoad(
        [folderPlace, notePlace, place],
        [folderPlace],
        [notePlace, place],
      );

      await tester.runAsync(() => charts.delete(chart.id));
      await expectRoad([chartsPlace, place], [chartsPlace], const []);
      await expectRoad(
        [folderPlace, notePlace, place],
        [folderPlace],
        [notePlace],
      );
    });

    testWidgets("a note's counters return over it, with the note, and those of "
        'no note as their section', (tester) async {
      final note = await notes.createNote(
        folderId: (await folders.createFolder(name: 'Training')).id,
        title: 'Wednesday',
        content: 'squat',
      );
      final over = [
        NavDestination.note(noteId: note.id, folderId: note.folderId),
        NavDestination.counterManagement(noteId: note.id),
      ];
      await settings.saveLastLocationStack([allNotesPlace, ...over]);
      final shell = await launch(tester);
      await restore(tester);
      expect(listOf(shell), [allNotesPlace]);
      expect(detailOf(shell), over);
      final page = shell.controller.stackOf(ShellColumn.detail).last.page;
      expect((page as CounterManagementPage).noteId, note.id);
      expect(pushedOver(shell), isEmpty);
      await teardownApp(tester);

      final section = NavDestination.counterManagement();
      await tester.runAsync(() => settings.saveLastLocationStack([section]));
      final after = await launch(tester);
      await restore(tester);
      expect(after.controller.section, section);
      expect(listOf(after), isEmpty);
      expect(detailOf(after), [section]);
      await teardownApp(tester);
    });

    testWidgets('a place without a seat replays as a route over the shell', (
      tester,
    ) async {
      const alerts = NavDestination(NavDestinationKind.alerts);
      await settings.saveLastLocationStack(const [allNotesPlace, alerts]);
      final shell = await launch(
        tester,
        places: {NavDestinationKind.alerts: (_) => PagePlace.root},
      );

      await restore(tester);

      expect(listOf(shell), [allNotesPlace]);
      expect(detailOf(shell), isEmpty);
      expect(pushedOver(shell), [alerts]);

      await teardownApp(tester);
    });

    testWidgets('a deleted folder beneath a section is not reopened', (
      tester,
    ) async {
      final training = await folders.createFolder(name: 'Training');
      await settings.saveLastLocationStack([
        allNotesPlace,
        NavDestination.folder(folderId: training.id, title: 'Training'),
      ]);
      await folders.deleteFolder(training.id);
      final shell = await launch(tester);

      await restore(tester);

      expect(shell.controller.section, allNotesPlace);
      expect(pushedOver(shell), isEmpty);

      await teardownApp(tester);
    });

    group('with a list and its detail', () {
      /// A list section, a folder deeper where it is opened, a note beside a
      /// list and over a note.
      final places = <Enum, PlaceRule>{
        NavDestinationKind.allNotes: (_) => PagePlace.sectionList,
        NavDestinationKind.folder: (_) => PagePlace.deeper,
        NavDestinationKind.note: (from) =>
            from == ShellColumn.detail ? PagePlace.deeper : PagePlace.detail,
      };

      /// All notes with a folder over it, a note beside them and another over
      /// that.
      Future<List<NavDestination>> storeChain(WidgetTester tester) async {
        final training = await folders.createFolder(name: 'Training');
        final ids = [
          for (final title in ['Monday', 'Wednesday'])
            (await notes.createNote(
              folderId: training.id,
              title: title,
              content: 'squat',
            )).id,
        ];
        return [
          allNotesPlace,
          NavDestination.folder(folderId: training.id, title: 'Training'),
          for (final id in ids)
            NavDestination.note(noteId: id, folderId: training.id),
        ];
      }

      Future<ShellHarness> launchColumns(
        WidgetTester tester, {
        Widget root = const StubPage('root'),
      }) async {
        final shell = ShellHarness(
          history: history,
          places: places,
          root: root,
        );
        await shell.pump(tester);
        shell.routes.pushed.clear();
        return shell;
      }

      List<List<NavDestination?>> columns(ShellHarness shell) => [
        for (final column in ShellColumn.values)
          [
            for (final entry in shell.controller.stackOf(column))
              entry.destination,
          ],
      ];

      testWidgets('both stacks survive a relaunch as they were', (
        tester,
      ) async {
        final [section, folder, note, deeper] = await storeChain(tester);
        final before = await launchColumns(tester);
        await restore(tester);
        unawaited(before.open(section));
        unawaited(before.open(note));
        for (final (to, from) in [
          (folder, ShellColumn.list),
          (deeper, ShellColumn.detail),
        ]) {
          unawaited(
            AppNavigator.rootPush<void>(
              const StubPage('over'),
              destination: to,
              from: from,
            ),
          );
        }
        final stacks = [
          [section, folder],
          [note, deeper],
        ];
        expect(columns(before), stacks);
        await tester.runAsync(history.flush);
        await teardownApp(tester);

        history.dispose();
        history = NavigationHistoryService(
          writeDebounce: const Duration(milliseconds: 10),
        );
        GetIt.I.unregister<NavigationHistoryService>();
        GetIt.I.registerSingleton<NavigationHistoryService>(history);
        final after = await launchColumns(tester);
        await restore(tester);

        expect(columns(after), stacks);
        expect(pushedOver(after), isEmpty);
        expect(history.stack, [section, folder, note, deeper]);

        await teardownApp(tester);
      });

      testWidgets('a chain stops at a page that no longer resolves', (
        tester,
      ) async {
        final [section, folder, note, deeper] = await storeChain(tester);
        await settings.saveLastLocationStack([section, folder, note, deeper]);
        await notes.deleteNote(note.noteId!);
        final shell = await launchColumns(tester);

        await restore(tester);

        expect(columns(shell), [
          [section, folder],
          isEmpty,
        ]);

        await teardownApp(tester);
      });

      testWidgets('a page that waits for a guard is not overtaken by the ones '
          'recorded over it', (tester) async {
        final chain = await storeChain(tester);
        await settings.saveLastLocationStack(chain);
        final shell = await launchColumns(tester);
        final mayGo = Completer<bool>();
        var isClean = false;
        ColumnSeat(
          shell.controller,
          ShellColumn.list,
          shell.controller.stackOf(ShellColumn.list).single,
        ).guard(isClean: () => isClean, ask: (_) => mayGo.future);

        await restore(tester);
        expect(columns(shell), [
          [null],
          isEmpty,
        ]);

        isClean = true;
        await tester.runAsync(() async => mayGo.complete(true));
        expect(columns(shell), [
          [allNotesPlace],
          isEmpty,
        ]);
        expect(pushedOver(shell), isEmpty);

        await teardownApp(tester);
      });
    });

    // No route moves, so the revision alone can tell; back at Root by the
    // time the replay looks, the section alone could not.
    testWidgets('a sidebar row pressed during resolution cancels the replay', (
      tester,
    ) async {
      final training = await folders.createFolder(name: 'Training');
      await settings.saveLastLocationStack([
        NavDestination.folder(folderId: training.id, title: 'Training'),
      ]);
      final shell = await launch(tester);

      await tester.runAsync(() async {
        final replay = AppNavigator.restoreLastLocation();
        unawaited(shell.open(allNotesPlace));
        shell.controller.showRoot();
        await replay;
      });

      expect(shell.controller.section, isNull);
      expect(pushedOver(shell), isEmpty);
      expect(history.isRecording, isTrue);

      await teardownApp(tester);
    });

    // Root is what the launch shows already, so the click changes nothing on
    // the screen and is a choice all the same.
    testWidgets('Root pressed during resolution cancels the replay', (
      tester,
    ) async {
      await settings.saveLastLocationStack(const [allNotesPlace]);
      final shell = await launch(tester);

      await tester.runAsync(() async {
        final replay = AppNavigator.restoreLastLocation();
        await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sidebarRoot));
        await replay;
      });

      expect(shell.controller.section, isNull);
      expect(pushedOver(shell), isEmpty);
      expect(history.isRecording, isTrue);

      await teardownApp(tester);
    });

    // Its depth is read before it is seated: until then only the ask tells.
    testWidgets('a folder clicked during resolution cancels the replay, '
        'whichever is read first', (tester) async {
      final training = await folders.createFolder(name: 'Training');
      final money = await folders.createFolder(name: 'Money');
      final slow = _SlowFolders(FolderRepository(database: db));
      await tester.runAsync(slow.initialize);
      GetIt.I.unregister<FolderStorageService>();
      GetIt.I.registerSingleton<FolderStorageService>(slow);

      for (final held in [money, training]) {
        await tester.runAsync(
          () => settings.saveLastLocationStack([
            NavDestination.folder(folderId: training.id, title: 'Training'),
          ]),
        );
        final shell = await launch(tester);
        final page = tester.element(find.text('page root'));

        await tester.runAsync(() async {
          final gate = Completer<void>();
          slow.gates
            ..clear()
            ..[held.id] = gate;
          final replay = AppNavigator.restoreLastLocation();
          unawaited(
            AppNavigator.toFolder(page, folderId: money.id, title: 'Money'),
          );
          if (held == training) {
            await Future<void>.delayed(const Duration(milliseconds: 50));
            gate.complete();
          }
          await replay;
          if (held == money) gate.complete();
          await Future<void>.delayed(const Duration(milliseconds: 50));
        });

        expect(listOf(shell).map((place) => place?.folderId), [money.id]);
        expect(pushedOver(shell), isEmpty);
        await teardownApp(tester);
      }
    });

    testWidgets('a dialog open when the replay lands cancels it', (
      tester,
    ) async {
      await settings.saveLastLocationStack(const [allNotesPlace]);
      final shell = await launch(tester);
      unawaited(
        showDialog<void>(
          context: tester.element(find.text('page root')),
          builder: (_) => const AlertDialog(content: Text('dialog')),
        ),
      );
      await tester.pumpAndSettle();
      final pushed = shell.routes.pushed.length;

      await restore(tester);

      expect(shell.controller.section, isNull);
      expect(shell.routes.pushed, hasLength(pushed));
      expect(find.text('dialog'), findsOneWidget);
      expect(history.isRecording, isTrue);

      await teardownApp(tester);
    });
  });

  group('a chart\'s page', () {
    final draft = SavedChart(
      id: '',
      name: 'Weight',
      source: const NotesChartSource(noteIds: ['n1']),
      series: const [ChartSeries(name: 'Weight', key: 'kg')],
      createdAt: DateTime.utc(2026, 12, 1),
    );

    /// A chart in the store, the real one over the suite's database.
    Future<SavedChart> storedChart(WidgetTester tester) async =>
        (await tester.runAsync(() async {
          final service = await ChartService.forTesting(db);
          return service.create(draft);
        }))!;

    testWidgets('restored while its chart exists, it is rebuilt on top', (
      tester,
    ) async {
      final chart = await storedChart(tester);
      final stack = [
        const NavDestination(NavDestinationKind.allNotes),
        NavDestination.chart(chartId: chart.id),
      ];
      await tester.runAsync(() => settings.saveLastLocationStack(stack));
      await pumpApp(tester);
      observer.clear();

      await restore(tester);

      expect(restoredDestinations(), stack);
      final page = pageOf(
        observer.pushed.last,
        AppNavigator.navigatorKey.currentContext!,
      );
      expect(page, isA<ChartPage>());
      expect((page as ChartPage).chart.id, chart.id);

      await teardownApp(tester);
    });

    testWidgets('a deleted chart truncates the chain beneath it', (
      tester,
    ) async {
      final chart = await storedChart(tester);
      await tester.runAsync(() async {
        await (await ChartService.getInstance()).delete(chart.id);
        await settings.saveLastLocationStack([
          const NavDestination(NavDestinationKind.allNotes),
          NavDestination.chart(chartId: chart.id),
          const NavDestination(NavDestinationKind.settingsHub),
        ]);
      });
      await pumpApp(tester);
      observer.clear();

      await restore(tester);

      expect(restoredDestinations(), const [
        NavDestination(NavDestinationKind.allNotes),
      ]);

      await teardownApp(tester);
    });

    testWidgets('a chart this build cannot read truncates the chain too', (
      tester,
    ) async {
      await tester.runAsync(() async {
        await db.chartDao.upsertChart(
          const ChartsCompanion(
            id: Value('future'),
            name: Value('Weight'),
            payload: Value('{"v":9,"future":true}'),
            sortOrder: Value(0),
          ),
        );
        final service = await ChartService.forTesting(db);
        expect(service.charts.single.isReadable, isFalse);
        await settings.saveLastLocationStack([
          const NavDestination(NavDestinationKind.allNotes),
          NavDestination.chart(chartId: 'future'),
          const NavDestination(NavDestinationKind.settingsHub),
        ]);
      });
      await pumpApp(tester);
      observer.clear();

      await restore(tester);

      expect(restoredDestinations(), const [
        NavDestination(NavDestinationKind.allNotes),
      ]);

      await teardownApp(tester);
    });

    testWidgets('a Values row\'s note opens by its id alone, and one gone '
        'opens nothing', (tester) async {
      final note = (await tester.runAsync(() async {
        final folder = await folders.createFolder(name: 'Training');
        return notes.createNote(
          folderId: folder.id,
          title: 'Weight',
          content: '92.5kg',
        );
      }))!;
      await pumpApp(tester);
      observer.clear();
      final context = AppNavigator.navigatorKey.currentContext!;

      final found = await tester.runAsync(
        () => AppNavigator.toNoteById(context, note.id),
      );
      expect(found, isTrue);
      expect(restoredDestinations(), [
        NavDestination.note(noteId: note.id, folderId: note.folderId),
      ]);
      expect(
        (observer.pushed.last as MaterialPageRoute<Object?>).builder(context),
        isA<OptimizedNoteEditorPage>(),
      );

      final gone = await tester.runAsync(
        () => AppNavigator.toNoteById(context, 'no-such-note'),
      );
      expect(gone, isFalse);
      expect(restoredDestinations(), hasLength(1));

      await teardownApp(tester);
    });

    group('built', () {
      late _RecordingBlocObserver blocs;
      late BlocObserver before;

      setUp(() {
        before = Bloc.observer;
        blocs = _RecordingBlocObserver();
        Bloc.observer = blocs;
        ChartDataService.noteReads = 0;
      });

      tearDown(() => Bloc.observer = before);

      /// A note that holds one reading for [draft]'s key, and the chart over
      /// it, read inline so a pass needs no isolate.
      Future<(SavedChart, NoteMetadata)> chartOverANote(
        WidgetTester tester,
      ) async => (await tester.runAsync(() async {
        final folder = await folders.createFolder(name: 'Training');
        final note = await notes.createNote(
          folderId: folder.id,
          title: 'Weight',
          content: '13.12.2026 92.5kg',
        );
        ChartDataService.forTesting(repository: noteRepository);
        final service = await ChartService.forTesting(db);
        final chart = await service.create(
          draft.copyWith(source: NotesChartSource(noteIds: [note.id])),
        );
        return (chart!, note);
      }))!;

      /// Frames and real time, turn about: the page's blocs live on the
      /// fake clock, the database answers on the real one.
      Future<void> settle(WidgetTester tester) async {
        for (var i = 0; i < 5; i++) {
          await tester.pump(const Duration(milliseconds: 100));
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 20)),
          );
        }
      }

      testWidgets('parked on a chart under one of its notes, the chart '
          'reads nothing until the note is popped', (tester) async {
        final (chart, note) = await chartOverANote(tester);
        final stack = [
          NavDestination.chart(chartId: chart.id),
          NavDestination.note(noteId: note.id, folderId: note.folderId),
        ];
        await tester.runAsync(() => settings.saveLastLocationStack(stack));
        await pumpApp(tester);
        observer.clear();

        await restore(tester);
        expect(restoredDestinations(), stack);

        // The editor drags in every bloc it reads; a plain page stands in
        // for it before any frame builds either, so the chart's page is
        // still first built with a page already above it.
        final navigator = AppNavigator.navigatorKey.currentState!;
        navigator.replace(
          oldRoute: observer.pushed.last,
          newRoute: MaterialPageRoute<void>(
            builder: (_) => const Scaffold(body: Text('note')),
          ),
        );
        await settle(tester);

        expect(find.byType(ChartPage, skipOffstage: false), findsOneWidget);
        expect(ChartDataService.noteReads, 0);
        expect(blocs.events.whereType<ChartOpened>(), hasLength(1));

        navigator.pop();
        await settle(tester);
        expect(ChartDataService.noteReads, 1);

        await teardownApp(tester);
      });

      testWidgets('the page builds its own blocs, opens both and closes both '
          'once', (tester) async {
        final (chart, _) = await chartOverANote(tester);
        await pumpApp(tester);

        unawaited(
          AppNavigator.toChart(
            AppNavigator.navigatorKey.currentContext!,
            chart: chart,
          ),
        );
        await settle(tester);

        expect(find.byType(ChartPage), findsOneWidget);
        expect(blocs.events.whereType<ChartOpened>(), hasLength(1));
        expect(blocs.events.whereType<ChartsOpened>(), hasLength(1));
        expect(ChartDataService.noteReads, 1);
        expect(blocs.closed, isEmpty);

        await teardownApp(tester);
        await settle(tester);

        expect(blocs.closed.whereType<ChartBloc>(), hasLength(1));
        expect(blocs.closed.whereType<ChartsBloc>(), hasLength(1));
      });
    });

    testWidgets('parked on Charts, the list is rebuilt with nothing to check', (
      tester,
    ) async {
      const stack = [NavDestination(NavDestinationKind.charts)];
      await tester.runAsync(() => settings.saveLastLocationStack(stack));
      await pumpApp(tester);
      observer.clear();

      await restore(tester);

      expect(restoredDestinations(), stack);
      expect(
        pageOf(observer.pushed.last, AppNavigator.navigatorKey.currentContext!),
        isA<ChartsPage>(),
      );

      await teardownApp(tester);
    });

    testWidgets('parked on a chart opened from the list, both come back, in '
        'order', (tester) async {
      final chart = await storedChart(tester);
      final stack = [
        const NavDestination(NavDestinationKind.charts),
        NavDestination.chart(chartId: chart.id),
      ];
      await tester.runAsync(() => settings.saveLastLocationStack(stack));
      await pumpApp(tester);
      observer.clear();

      await restore(tester);

      expect(restoredDestinations(), stack);
      final context = AppNavigator.navigatorKey.currentContext!;
      final pages = [
        for (final route in observer.pushed.skip(observer.pushed.length - 2))
          pageOf(route, context),
      ];
      expect(pages.first, isA<ChartsPage>());
      expect(pages.last, isA<ChartPage>());
      expect((pages.last as ChartPage).chart.id, chart.id);

      await teardownApp(tester);
    });

    testWidgets('toCharts twice pushes the list once', (tester) async {
      await pumpApp(tester);
      observer.clear();

      final context = AppNavigator.navigatorKey.currentContext!;
      unawaited(AppNavigator.toCharts(context));
      unawaited(AppNavigator.toCharts(context));

      expect(restoredDestinations(), const [
        NavDestination(NavDestinationKind.charts),
      ]);

      await teardownApp(tester);
    });

    testWidgets('toChart twice pushes the page once', (tester) async {
      final chart = draft.copyWith(id: 'ch1');
      await pumpApp(tester);
      observer.clear();

      final context = AppNavigator.navigatorKey.currentContext!;
      unawaited(AppNavigator.toChart(context, chart: chart));
      unawaited(AppNavigator.toChart(context, chart: chart));

      expect(restoredDestinations(), [NavDestination.chart(chartId: 'ch1')]);

      // Another chart is another page.
      unawaited(
        AppNavigator.toChart(context, chart: chart.copyWith(id: 'ch2')),
      );
      expect(restoredDestinations(), [
        NavDestination.chart(chartId: 'ch1'),
        NavDestination.chart(chartId: 'ch2'),
      ]);

      await teardownApp(tester);
    });
  });
}

/// Every event a bloc was handed and every bloc closed, so a suite sees what
/// a page did with the blocs it built itself.
class _RecordingBlocObserver extends BlocObserver {
  final List<Object?> events = [];
  final List<BlocBase<dynamic>> closed = [];

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    super.onEvent(bloc, event);
    events.add(event);
  }

  @override
  void onClose(BlocBase<dynamic> bloc) {
    super.onClose(bloc);
    closed.add(bloc);
  }
}

/// Answers what lies above a folder once its gate is open.
class _SlowFolders extends FolderStorageService {
  _SlowFolders(FolderRepository repository) : super(repository: repository);

  final Map<String, Completer<void>> gates = {};

  @override
  Future<List<model.Folder>> getAncestors(
    String folderId, {
    bool stopAtDeleted = false,
  }) async {
    if (gates[folderId] case final gate?) await gate.future;
    return super.getAncestors(folderId, stopAtDeleted: stopAtDeleted);
  }
}

class _RecordingObserver extends NavigatorObserver {
  final List<Route<dynamic>> pushed = [];

  void clear() => pushed.clear();

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
  }
}
