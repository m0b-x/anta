import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/app_settings/app_settings_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/import_export/import_export_event.dart';
import 'package:anta/bloc/import_export/import_export_state.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_bloc.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_event.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_state.dart';
import 'package:anta/bloc/optimized_note/optimized_note_bloc.dart';
import 'package:anta/bloc/optimized_note/optimized_note_event.dart';
import 'package:anta/bloc/search/search_bloc.dart';
import 'package:anta/constants/app_bar_metrics.dart';
import 'package:anta/constants/app_colors.dart';
import 'package:anta/constants/app_spacing.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/controllers/note_chart_door.dart';
import 'package:anta/controllers/partner_look_reader.dart';
import 'package:anta/models/app_user.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/content_item.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/movable_item.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/search_scope.dart';
import 'package:anta/pages/all_notes_page.dart';
import 'package:anta/pages/optimized_folder_content_page.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/auth_service.dart';
import 'package:anta/services/folder_search_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/mixed_reorder_service.dart';
import 'package:anta/services/move_history_service.dart';
import 'package:anta/services/move_history_store.dart';
import 'package:anta/services/navigation_history_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/recent_destinations_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/utils/bloc_helpers.dart';
import 'package:anta/widgets/app_drawer.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/widgets/folder_overflow_menu.dart';
import 'package:anta/widgets/folder_row.dart';
import 'package:anta/widgets/folder_sliver_app_bar.dart';
import 'package:anta/widgets/keyboard_inset_guard.dart';
import 'package:anta/widgets/label_swatch_strip.dart';
import 'package:anta/widgets/leading_nav_pair.dart';
import 'package:anta/widgets/note_row.dart';
import 'package:anta/widgets/search_surface.dart';
import 'package:anta/widgets/selection_action_bar.dart';
import 'package:anta/widgets/selection_app_bar.dart';
import 'package:anta/widgets/user_avatar.dart';

import '../services/support/body_index_support.dart';
import '../support/fake_share_service.dart';
import 'support/settings_platform_fakes.dart';
import 'support/shell_harness.dart';

/// The first page-level test for the browser.
///
/// It exists for the app-bar convention: root shows the drawer button,
/// anywhere below it shows one back arrow, and everything the two of them
/// used to share the corner with now lives in a single overflow menu — a
/// rule about *which* controls exist, which only a mounted page can answer.
///
/// Harness notes are the editor page suite's ([optimized_note_editor_page_test])
/// and travel with it: `path_provider` and `SharedPreferences` are mocked so
/// every singleton binds to one real database, drift answers on a background
/// isolate that `FakeAsync` cannot advance (hence [settle] rather than
/// `pumpAndSettle` alone), services and BLoCs are built in `setUpAll`, and
/// the page is unmounted before the test ends so no timer outlives it.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late AppDatabase db;
  late SettingsService settings;
  late FolderStorageService folderService;
  late NoteStorageService noteService;
  late FolderSearchService searchService;
  late OptimizedFolderBloc folderBloc;
  late OptimizedNoteBloc noteBloc;
  late ImportExportBloc exportBloc;

  late Folder folder;
  late Folder child;
  late Folder grandchild;
  late Folder notesOnly;

  // Installed before the BLoCs are built, because `BlocBase` captures
  // `Bloc.observer` in its constructor: an observer swapped in later never
  // sees an event from a BLoC that already exists.
  final events = _EventLog();

  setUpAll(() async {
    Bloc.observer = events;
    tempDir = await Directory.systemTemp.createTemp('anta_folder_page');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    db = await AppDatabase.getInstance();
    await db.customSelect('SELECT 1').get();
    settings = await SettingsService.getInstance();
    await settings.setFolderSwipeEnabled(true);

    folderService = FolderStorageService(
      repository: FolderRepository(database: db),
    );
    await folderService.initialize();
    noteService = NoteStorageService(repository: NoteRepository(database: db));
    await noteService.initialize();
    // The suite's own indexer, never the app's singleton: its drain would
    // run on timers this suite's `FakeAsync` never fires.
    searchService = FolderSearchService(
      storageService: noteService,
      indexer: bodyIndexerOver(db),
    );
    await searchService.initialize();

    GetIt.I.registerSingleton<NoteRepository>(NoteRepository(database: db));
    GetIt.I.registerSingleton<FolderRepository>(FolderRepository(database: db));
    GetIt.I.registerSingleton<FolderStorageService>(folderService);
    GetIt.I.registerSingleton<NoteStorageService>(noteService);
    GetIt.I.registerSingleton<FolderSearchService>(searchService);
    GetIt.I.registerSingleton<MoveHistoryService>(
      MoveHistoryService(store: InMemoryMoveHistoryStore()),
    );
    GetIt.I.registerSingleton<RecentDestinationsService>(
      RecentDestinationsService(),
    );
    GetIt.I.registerSingleton<MixedReorderService>(
      MixedReorderService(
        folderRepository: GetIt.I<FolderRepository>(),
        noteRepository: GetIt.I<NoteRepository>(),
      ),
    );
    // The drawer's avatar badge resolves this during its build; the rest of
    // the drawer only reaches for a BLoC from a row's `onTap`.
    GetIt.I.registerSingleton<AuthService>(NoOpAuthService());

    folderBloc = OptimizedFolderBloc(storageService: folderService);
    noteBloc = OptimizedNoteBloc(storageService: noteService);
    exportBloc = ImportExportBloc(
      service: ImportExportService(
        noteStorage: noteService,
        folderStorage: folderService,
        noteRepository: GetIt.I<NoteRepository>(),
      ),
    );

    folder = await db.folderDao.createFolder(name: 'Training');
    child = await db.folderDao.createFolder(
      name: 'Winter block',
      parentId: folder.id,
    );
    grandchild = await db.folderDao.createFolder(
      name: 'Week 1',
      parentId: child.id,
    );
    // Enough rows that the bar can actually be scrolled past its collapse
    // threshold on the default 800x600 surface.
    for (var i = 0; i < 15; i++) {
      await noteService.createNote(
        folderId: child.id,
        title: 'Session ${i + 1}',
        content: 'squat, bench, row',
      );
    }
    // A folder holding notes and nothing else, so the bottom bar's third
    // plural shape ("4 notes", no folder half) has somewhere to be read.
    notesOnly = await db.folderDao.createFolder(name: 'Loose notes');
    for (var i = 0; i < 3; i++) {
      await noteService.createNote(
        folderId: notesOnly.id,
        title: 'Loose ${i + 1}',
        content: 'jotted down',
      );
    }
    // One note that carries "down" in its title next to three that carry it
    // only in their body: the pair is what makes a search over this folder
    // show both the Titles and the In text sections.
    await noteService.createNote(
      folderId: notesOnly.id,
      title: 'down day',
      content: 'nothing much',
    );
    // Indexed up front, so the catch-up the search surface kicks as it
    // opens has nothing to drain inside the frames these cases pump.
    await searchService.buildIndex();
  });

  tearDownAll(() async {
    await folderBloc.close();
    await noteBloc.close();
    await exportBloc.close();
    await GetIt.I.reset();
    await db.close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    // One case changes the folder's note order, and the order is persisted
    // on the folder row: without this, that case would decide what the
    // sort row reads in every case declared after it.
    await folderService.updateFolderSortPreferences(
      folderId: folder.id,
      noteSortOrder: NotesSortOrder.updatedDesc.name,
      subfolderSortOrder: FoldersSortOrder.nameAsc.name,
    );
    // The reorder cases flip this folder to position order and persist it.
    await folderService.updateFolderSortPreferences(
      folderId: child.id,
      noteSortOrder: NotesSortOrder.updatedDesc.name,
      subfolderSortOrder: FoldersSortOrder.nameAsc.name,
    );
    await settings.setShowNotePreview(true);
  });

  final l10n = AppLocalizationsEn();

  /// Lets the page's real async work finish, then flushes the `setState`s it
  /// produced into frames — the database answers in real time, the widget
  /// tree advances only on `pump`.
  Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 5));
    }
  }

  Future<void> teardownPage(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  Future<void> pumpPage(
    WidgetTester tester, {
    String? folderId,
    String? title,
    List<NavigatorObserver> observers = const [],
    ThemeData? theme,
    TransitionBuilder? builder,
    bool seated = false,
  }) async {
    final page = OptimizedFolderContentPage(
      folderId: folderId,
      title: title ?? (folderId == null ? 'ANTA' : 'Training'),
    );
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<OptimizedFolderBloc>.value(value: folderBloc),
          BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
          BlocProvider<ImportExportBloc>.value(value: exportBloc),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [AppNavigator.routeObserver, ...observers],
          theme: theme,
          builder: builder,
          home: seated ? inAColumn(page) : page,
        ),
      ),
    );
    await settle(tester);
  }

  /// Pushes a real folder route, the way tapping a folder card does, so the
  /// ancestor menu has a stack to walk. The push future completes when the
  /// route is popped, so it is deliberately not awaited. Not settled by
  /// `pumpAndSettle`: the pushed page shows its spinner until its own rows
  /// arrive — it never draws the parent's — and those need real async.
  Future<void> pushFolder(WidgetTester tester, Folder target) async {
    AppNavigator.toFolder(
      tester.element(find.byType(OptimizedFolderContentPage).first),
      folderId: target.id,
      title: target.name,
    ).ignore();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await settle(tester);
    await tester.pumpAndSettle();
  }

  Future<void> openMenu(WidgetTester tester) async {
    await tester.tap(find.byType(FolderOverflowMenu));
    await tester.pumpAndSettle();
  }

  Future<void> dismissMenu(WidgetTester tester) async {
    await tester.tapAt(const Offset(400, 8));
    await tester.pumpAndSettle();
  }

  FolderSliverAppBar appBar(WidgetTester tester) =>
      tester.widget<FolderSliverAppBar>(find.byType(FolderSliverAppBar));

  FlexibleSpaceBarSettings barSettings(WidgetTester tester) => tester
      .widget<FlexibleSpaceBarSettings>(find.byType(FlexibleSpaceBarSettings));

  /// The opacity the framework is driving the *toolbar* copy of the title
  /// towards. `SliverAppBar.large` keeps that copy at 0 until the bar is
  /// fully collapsed, which is exactly the threshold under test — and the
  /// flexible space holds a second copy of the same string, so the toolbar
  /// one is addressed through [NavigationToolbar].
  double collapsedTitleOpacity(WidgetTester tester, String title) {
    return tester
        .widgetList<AnimatedOpacity>(
          find.ancestor(
            of: find.descendant(
              of: find.byType(NavigationToolbar),
              matching: find.text(title),
            ),
            matching: find.byType(AnimatedOpacity),
          ),
        )
        .first
        .opacity;
  }

  /// Depth-first, so the first hit is the scroll view's own: in search mode
  /// the field's `EditableText` puts a second [Scrollable] inside it.
  ScrollPosition scrollPosition(WidgetTester tester) => tester
      .state<ScrollableState>(
        find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      )
      .position;

  /// Where every note row currently sits on screen. Comparing two of these
  /// across the app-bar swap is the only way to say "nothing moved" that does
  /// not depend on which rows happen to be in view.
  Map<String, double> rowTops(WidgetTester tester) {
    final tops = <String, double>{};
    for (var i = 1; i <= 15; i++) {
      final finder = find.text('Session $i');
      if (finder.evaluate().isNotEmpty) {
        tops['Session $i'] = tester.getTopLeft(finder).dy;
      }
    }
    return tops;
  }

  /// The bar is a sliver, so what it takes from the list is its geometry
  /// rather than a box size.
  double barHeight(WidgetTester tester) {
    final sliver = tester.renderObject<RenderSliver>(
      find.byType(FolderSliverAppBar),
    );
    return sliver.geometry!.paintExtent;
  }

  /// Where the root's folder rows sit. The smart rows above them are the
  /// content selection mode used to remove, so these are what would jump.
  Map<String, double> folderRowTops(WidgetTester tester) {
    final tops = <String, double>{};
    for (final name in const ['Training', 'Loose notes']) {
      final finder = find.text(name);
      if (finder.evaluate().isNotEmpty) {
        tops[name] = tester.getTopLeft(finder).dy;
      }
    }
    return tops;
  }

  Future<void> enterSelection(WidgetTester tester) async {
    await openMenu(tester);
    await tester.tap(find.text(l10n.select));
    await tester.pumpAndSettle();
    await settle(tester);
  }

  Future<void> leaveSelection(WidgetTester tester) async {
    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();
    await settle(tester);
  }

  Future<void> longPressBack(WidgetTester tester) async {
    await tester.longPress(find.byType(BackButtonIcon));
    await tester.pumpAndSettle();
  }

  /// The menu's rows, top to bottom. The items' type argument is private to
  /// the menu widget, so they are collected by predicate.
  List<String> menuLabels(WidgetTester tester) {
    return tester
        .widgetList<Text>(
          find.descendant(
            of: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
            matching: find.byType(Text),
          ),
        )
        .map((text) => text.data ?? '')
        .toList();
  }

  group('leading controls', () {
    testWidgets('the root page keeps the drawer button and shows no back '
        'arrow', (tester) async {
      await pumpPage(tester);

      expect(appBar(tester).isRootPage, isTrue);
      expect(find.byIcon(Icons.menu_rounded), findsOneWidget);
      expect(find.byType(BackButtonIcon), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('the root drawer button still opens the drawer from inside '
        'the scroll view', (tester) async {
      await pumpPage(tester);
      expect(find.byType(AppDrawer), findsNothing);

      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();

      expect(
        tester.state<ScaffoldState>(find.byType(Scaffold).first).isDrawerOpen,
        isTrue,
      );

      await teardownPage(tester);
    });

    testWidgets('a nested folder pairs the back arrow with the drawer button', (
      tester,
    ) async {
      await pumpPage(tester, folderId: folder.id);

      expect(find.byType(LeadingNavPair), findsOneWidget);
      expect(find.byType(BackButtonIcon), findsOneWidget);
      expect(find.byIcon(Icons.menu_rounded), findsOneWidget);

      await teardownPage(tester);
    });

    testWidgets('the nested drawer button opens the drawer', (tester) async {
      await pumpPage(tester, folderId: folder.id);
      expect(find.byType(AppDrawer), findsNothing);

      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();

      expect(
        tester.state<ScaffoldState>(find.byType(Scaffold).first).isDrawerOpen,
        isTrue,
      );

      await teardownPage(tester);
    });

    for (final nested in [false, true]) {
      final page = nested ? 'a folder' : 'the root';
      testWidgets('in a column of the shell $page hosts no drawer and offers '
          'no way to one', (tester) async {
        await pumpPage(
          tester,
          folderId: nested ? folder.id : null,
          seated: true,
        );

        final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).first);
        expect(scaffold.drawer, isNull);
        expect(find.byType(LeadingNavPair), findsNothing);
        expect(find.byIcon(Icons.menu_rounded), findsNothing);
        expect(find.byType(FolderOverflowMenu), findsOneWidget);

        await teardownPage(tester);
      });
    }

    testWidgets('the bar carries exactly search and the overflow menu', (
      tester,
    ) async {
      await pumpPage(tester, folderId: folder.id);

      expect(find.byIcon(Icons.search), findsOneWidget);
      expect(find.byType(FolderOverflowMenu), findsOneWidget);
      expect(find.byIcon(Icons.sort), findsNothing);
      expect(find.byIcon(Icons.history), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('the bar reserves exactly what the pair draws', (tester) async {
      await pumpPage(tester, folderId: folder.id);

      expect(
        tester.getSize(find.byType(LeadingNavPair)).width,
        LeadingNavPair.width,
      );

      await teardownPage(tester);
    });

    testWidgets('the pair is gone in selection mode', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      expect(find.byType(LeadingNavPair), findsOneWidget);

      await enterSelection(tester);

      expect(find.byType(LeadingNavPair), findsNothing);
      expect(find.byIcon(Icons.menu_rounded), findsNothing);

      await leaveSelection(tester);
      await teardownPage(tester);
    });
  });

  group('the bar geometry', () {
    testWidgets('the expanded bar is the height the swap math pays for', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      expect(barHeight(tester), FolderSliverAppBar.expandedHeightNested);
      await teardownPage(tester);

      await pumpPage(tester);
      expect(barHeight(tester), FolderSliverAppBar.expandedHeightRoot);
      await teardownPage(tester);
    });

    testWidgets('the refresh spinner drops from under whichever bar this '
        'page wears', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      expect(
        tester
            .widget<RefreshIndicator>(find.byType(RefreshIndicator))
            .edgeOffset,
        FolderSliverAppBar.expandedHeightNested,
      );
      await teardownPage(tester);

      await pumpPage(tester);
      expect(
        tester
            .widget<RefreshIndicator>(find.byType(RefreshIndicator))
            .edgeOffset,
        FolderSliverAppBar.expandedHeightRoot,
      );
      await teardownPage(tester);
    });

    testWidgets('the eyebrow sits directly under the toolbar', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      final toolbar = tester.getRect(find.byType(NavigationToolbar).first);
      final eyebrow = tester.getRect(find.text('Training'));

      expect(toolbar.height, AppBarMetrics.toolbarHeight);
      expect(eyebrow.top, greaterThanOrEqualTo(toolbar.bottom));
      expect(
        eyebrow.bottom,
        lessThanOrEqualTo(toolbar.bottom + AppBarMetrics.eyebrowHeight),
      );

      await teardownPage(tester);
    });
  });

  group('the overflow menu', () {
    testWidgets('a nested folder lists its own actions in order', (
      tester,
    ) async {
      await pumpPage(tester, folderId: folder.id);
      await openMenu(tester);

      expect(menuLabels(tester), [
        l10n.sortBy,
        l10n.sortByUpdated,
        l10n.select,
        l10n.moveHistory,
        l10n.renameFolder,
        l10n.moveToFolder,
        l10n.shareFolder,
        l10n.importNoteOrFolder,
        l10n.deleteFolder,
        l10n.settings,
      ]);

      await tester.tapAt(const Offset(400, 8));
      await tester.pumpAndSettle();
      await teardownPage(tester);
    });

    testWidgets('the root menu drops the rows that need a folder', (
      tester,
    ) async {
      await pumpPage(tester);
      await openMenu(tester);

      expect(menuLabels(tester), [
        l10n.sortBy,
        l10n.sortByName,
        l10n.select,
        l10n.moveHistory,
        l10n.importNoteOrFolder,
        l10n.settings,
      ]);

      await tester.tapAt(const Offset(400, 8));
      await tester.pumpAndSettle();
      await teardownPage(tester);
    });

    testWidgets('the sort row reports the order the list is in', (
      tester,
    ) async {
      // The note-sort sheet is six rows plus a header, which does not fit
      // the 800x600 default surface.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpPage(tester, folderId: folder.id);
      await openMenu(tester);
      expect(find.text(l10n.sortByUpdated), findsOneWidget);

      await tester.tap(find.text(l10n.sortBy));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.sortNotes));
      await tester.pumpAndSettle();
      await tester.tap(find.text('${l10n.sortByTitle} (A-Z)'));
      await tester.pumpAndSettle();
      await settle(tester);

      await openMenu(tester);
      expect(find.text(l10n.sortByTitle), findsOneWidget);
      expect(find.text(l10n.sortByUpdated), findsNothing);

      await tester.tapAt(const Offset(400, 8));
      await tester.pumpAndSettle();
      await teardownPage(tester);
    });

    testWidgets('the note sort sheet offers Label and persists the choice', (
      tester,
    ) async {
      // Seven rows plus a header since the colour-label sort joined them,
      // which does not fit the 800x600 default surface.
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpPage(tester, folderId: folder.id);
      await openMenu(tester);
      await tester.tap(find.text(l10n.sortBy));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.sortNotes));
      await tester.pumpAndSettle();

      expect(find.text(l10n.sortByLabel), findsOneWidget);
      expect(find.byIcon(Icons.label_outline), findsOneWidget);

      await tester.tap(find.text(l10n.sortByLabel));
      await tester.pumpAndSettle();
      await settle(tester);

      // Read through the DAO rather than the service: the repository caches
      // folders, and what matters is the row the next launch will parse.
      // `runAsync` because drift answers in real time — an `await` on it from
      // inside the test's own `FakeAsync` zone never completes.
      final stored = await tester.runAsync(
        () => db.folderDao.getFolderById(folder.id),
      );
      expect(stored!.noteSortOrder, NotesSortOrder.labelAsc.name);

      // And the menu's trailing sort row now names it.
      await openMenu(tester);
      expect(find.text(l10n.sortByLabel), findsOneWidget);
      expect(find.text(l10n.sortByUpdated), findsNothing);

      await dismissMenu(tester);
      await teardownPage(tester);
    });

    /// Seven note orders plus a header come to roughly 450 dp, and
    /// `showModalBottomSheet` caps a sheet at 9/16 of the screen — 360 dp on
    /// a 360x640 phone. The rows have to be reachable by scrolling, not
    /// clipped off the bottom.
    testWidgets('the note sort sheet scrolls on a short phone rather than '
        'overflowing', (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpPage(tester, folderId: folder.id);
      await openMenu(tester);
      await tester.tap(find.text(l10n.sortBy));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.sortNotes));
      await tester.pumpAndSettle();

      expect(
        tester.takeException(),
        isNull,
        reason: 'a fixed Column taller than the cap overflows the sheet',
      );

      await tester.scrollUntilVisible(
        find.text(l10n.sortByLabel),
        120,
        scrollable: find.descendant(
          of: find.byType(BottomSheet),
          matching: find.byType(Scrollable),
        ),
      );
      await tester.tap(find.text(l10n.sortByLabel));
      await tester.pumpAndSettle();
      await settle(tester);

      final stored = await tester.runAsync(
        () => db.folderDao.getFolderById(folder.id),
      );
      expect(stored!.noteSortOrder, NotesSortOrder.labelAsc.name);

      await teardownPage(tester);
    });

    testWidgets('the folder sort sheet offers Label and persists the choice', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpPage(tester, folderId: folder.id);
      await openMenu(tester);
      await tester.tap(find.text(l10n.sortBy));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.sortFolders));
      await tester.pumpAndSettle();

      expect(find.text(l10n.sortByLabel), findsOneWidget);
      expect(find.byIcon(Icons.label_outline), findsOneWidget);

      await tester.tap(find.text(l10n.sortByLabel));
      await tester.pumpAndSettle();
      await settle(tester);

      final stored = await tester.runAsync(
        () => db.folderDao.getFolderById(folder.id),
      );
      expect(stored!.subfolderSortOrder, FoldersSortOrder.labelAsc.name);
      // The notes' own order is untouched — the two sheets write different
      // columns and the menu keeps reporting the note sort inside a folder.
      expect(stored.noteSortOrder, NotesSortOrder.updatedDesc.name);

      await teardownPage(tester);
    });

    /// The Mac's sheets do: its rows have a handle in that order alone, while
    /// a drag here turns to it from any.
    testWidgets('neither sort sheet offers the custom order', (tester) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await pumpPage(tester, folderId: folder.id);
      for (final sheet in [l10n.sortNotes, l10n.sortFolders]) {
        await openMenu(tester);
        await tester.tap(find.text(l10n.sortBy));
        await tester.pumpAndSettle();
        await tester.tap(find.text(sheet));
        await tester.pumpAndSettle();

        expect(find.text(l10n.sortByLabel), findsOneWidget);
        expect(find.text(l10n.sortByCustom), findsNothing);

        await tester.tapAt(const Offset(400, 8));
        await tester.pumpAndSettle();
      }
      await teardownPage(tester);
    });

    testWidgets('Select enters selection mode', (tester) async {
      await pumpPage(tester, folderId: folder.id);
      await openMenu(tester);

      await tester.tap(find.text(l10n.select));
      await tester.pumpAndSettle();

      expect(find.byType(FolderSliverAppBar), findsNothing);
      expect(find.byType(FolderOverflowMenu), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('Settings is not there in the shell, where there is no drawer '
        'to open', (tester) async {
      GetIt.I
        ..registerFactory(
          () => OptimizedFolderBloc(storageService: folderService),
        )
        ..registerFactory(() => OptimizedNoteBloc(storageService: noteService));
      addTearDown(() {
        GetIt.I
          ..unregister<OptimizedFolderBloc>()
          ..unregister<OptimizedNoteBloc>();
      });
      final shell = ShellHarness(
        root: const OptimizedFolderContentPage(folderId: null, title: 'ANTA'),
      );
      await shell.pump(
        tester,
        builder: (_, child) => MultiBlocProvider(
          providers: [
            BlocProvider<ImportExportBloc>.value(value: exportBloc),
            BlocProvider(create: (_) => AppSettingsBloc()),
          ],
          child: child!,
        ),
      );
      await settle(tester);
      await openMenu(tester);

      expect(find.text(l10n.refreshList), findsOneWidget);
      expect(find.text(l10n.settings), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('Settings opens the drawer through the page, not the menu '
        'route', (tester) async {
      await pumpPage(tester, folderId: folder.id);
      expect(find.byType(AppDrawer), findsNothing);
      await openMenu(tester);

      await tester.tap(find.text(l10n.settings));
      await tester.pumpAndSettle();

      expect(find.byType(AppDrawer), findsOneWidget);
      expect(
        tester.state<ScaffoldState>(find.byType(Scaffold).first).isDrawerOpen,
        isTrue,
      );

      await teardownPage(tester);
    });
  });

  group('the large title bar', () {
    testWidgets('a nested folder names its parent above the large title', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      expect(appBar(tester).eyebrow, 'Training');
      expect(find.text('Training'), findsOneWidget);

      await teardownPage(tester);
    });

    testWidgets('a folder under a tombstoned parent never names it', (
      tester,
    ) async {
      // The sync folder repair has not re-filed the child yet; a data-less
      // tombstone would carry its id for a name.
      await tester.runAsync(
        () => db.customStatement(
          'UPDATE folders SET is_deleted = 1 WHERE id = ?',
          [folder.id],
        ),
      );
      folderService.invalidateCache();
      addTearDown(() async {
        await db.customStatement(
          'UPDATE folders SET is_deleted = 0 WHERE id = ?',
          [folder.id],
        );
        folderService.invalidateCache();
      });
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      expect(appBar(tester).eyebrow, l10n.folders);
      expect(find.text('Training'), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('a folder directly under the root names the root', (
      tester,
    ) async {
      await pumpPage(tester, folderId: folder.id);

      expect(appBar(tester).eyebrow, l10n.folders);

      await teardownPage(tester);
    });

    testWidgets('the root page has no eyebrow and no ancestor menu', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(appBar(tester).eyebrow, isNull);
      expect(appBar(tester).onShowAncestors, isNull);

      await teardownPage(tester);
    });

    testWidgets('the root title is Folders, not the route title', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(appBar(tester).title, l10n.folders);
      expect(find.text('ANTA'), findsNothing);

      await teardownPage(tester);
    });

    // A review probe: FOLDERS / NOTES were level 2 under `AppBar`'s heading,
    // which had no level, and no label while the bar was expanded.
    testWidgets('the folder\'s name is the one level-1 heading, expanded and '
        'collapsed, over the level-2 sections', (tester) async {
      final semantics = tester.ensureSemantics();
      List<SemanticsData> headings() => find.semantics
          .byPredicate((node) {
            final data = node.getSemanticsData();
            return !node.isMergedIntoParent &&
                (data.flagsCollection.isHeader || data.headingLevel > 0);
          })
          .evaluate()
          .map((node) => node.getSemanticsData())
          .toList();
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      final expanded = headings();
      expect(expanded.map((h) => (h.label, h.headingLevel)).first, (
        'Winter block',
        1,
      ));
      expect(expanded.where((h) => h.headingLevel == 1), hasLength(1));
      expect(expanded.skip(1).map((h) => h.headingLevel), [2, 2]);
      expect(expanded.where((h) => h.label.isEmpty), isEmpty);

      final position = scrollPosition(tester);
      position.jumpTo(position.maxScrollExtent);
      await tester.pumpAndSettle();
      final collapsed = headings().where((h) => h.headingLevel == 1);
      expect(collapsed.map((h) => h.label), ['Winter block']);

      await teardownPage(tester);
      semantics.dispose();
    });

    testWidgets('scrolling past the threshold hands the title to the toolbar', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      expect(barSettings(tester).isScrolledUnder, isFalse);
      expect(collapsedTitleOpacity(tester, 'Winter block'), 0);

      final position = tester
          .state<ScrollableState>(
            find.descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            ),
          )
          .position;
      // The framework flips at `shrinkOffset > maxExtent - minExtent`, so
      // the threshold itself is still "expanded".
      final pastThreshold =
          FolderSliverAppBar.expandedHeightNested -
          FolderSliverAppBar.collapsedHeight +
          8;
      expect(position.maxScrollExtent, greaterThan(pastThreshold));
      position.jumpTo(pastThreshold);
      await tester.pumpAndSettle();

      expect(barSettings(tester).isScrolledUnder, isTrue);
      expect(collapsedTitleOpacity(tester, 'Winter block'), 1);

      await teardownPage(tester);
    });

    testWidgets('a list shorter than the screen leaves the bar expanded', (
      tester,
    ) async {
      await pumpPage(tester, folderId: grandchild.id, title: 'Week 1');

      expect(barSettings(tester).isScrolledUnder, isFalse);
      expect(collapsedTitleOpacity(tester, 'Week 1'), 0);

      await teardownPage(tester);
    });
  });

  group('the ancestor menu', () {
    testWidgets('long-pressing Back lists the ancestors nearest first and '
        'ends at the root', (tester) async {
      await pumpPage(tester, folderId: grandchild.id, title: 'Week 1');

      await longPressBack(tester);

      expect(menuLabels(tester), ['Winter block', 'Training', l10n.folders]);

      await dismissMenu(tester);
      await teardownPage(tester);
    });

    testWidgets('tapping the eyebrow opens the same menu', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      await tester.tap(find.text('Training'));
      await tester.pumpAndSettle();

      expect(menuLabels(tester), ['Training', l10n.folders]);

      await dismissMenu(tester);
      await teardownPage(tester);
    });

    testWidgets('a screen reader can reach it from the back button and from '
        'the eyebrow', (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      final backButton = tester.getSemantics(
        find.ancestor(
          of: find.byType(BackButtonIcon),
          matching: find.byType(IconButton),
        ),
      );
      final actionIds =
          backButton.getSemanticsData().customSemanticsActionIds ??
          const <int>[];
      expect(
        actionIds.map((id) => CustomSemanticsAction.getAction(id)?.label),
        contains(l10n.showAncestors),
      );
      expect(
        tester.getSemantics(find.text('Training')),
        isSemantics(isButton: true, label: 'Training'),
      );

      semantics.dispose();
      await teardownPage(tester);
    });

    testWidgets('the root row removes the intermediates and pops once', (
      tester,
    ) async {
      final observer = _RecordingObserver();
      await pumpPage(tester, observers: [observer]);
      await pushFolder(tester, folder);
      await pushFolder(tester, child);
      final top = observer.pushed.last;
      final intermediate = observer.pushed[observer.pushed.length - 2];
      observer.clear();

      await longPressBack(tester);
      await tester.tap(find.text(l10n.folders));
      await tester.pumpAndSettle();
      await settle(tester);

      expect(observer.removed, [intermediate]);
      expect(observer.popped, [top]);
      expect(find.byType(OptimizedFolderContentPage), findsOneWidget);
      expect(appBar(tester).isRootPage, isTrue);

      await teardownPage(tester);
    });

    testWidgets('an ancestor row pops to that folder', (tester) async {
      final observer = _RecordingObserver();
      await pumpPage(tester, observers: [observer]);
      await pushFolder(tester, folder);
      await pushFolder(tester, child);
      await pushFolder(tester, grandchild);
      observer.clear();

      await longPressBack(tester);
      await tester.tap(find.text('Training'));
      await tester.pumpAndSettle();
      await settle(tester);

      expect(observer.removed, hasLength(1));
      expect(observer.popped, hasLength(1));
      expect(appBar(tester).title, 'Training');
      expect(appBar(tester).isRootPage, isFalse);

      await teardownPage(tester);
    });
  });

  group('the selection-mode bar swap', () {
    // The tall sliver leaves the scroll view and the 48 dp selection bar
    // takes its place outside it, so an uncompensated offset would carry
    // every row up by the difference.
    final shift =
        FolderSliverAppBar.expandedHeightNested - SelectionAppBar.height;
    final rootShift =
        FolderSliverAppBar.expandedHeightRoot - SelectionAppBar.height;

    testWidgets('entering selection leaves the rows where they are, and '
        'leaving puts the offset back', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      scrollPosition(tester).jumpTo(300);
      await tester.pumpAndSettle();

      final before = rowTops(tester);
      expect(before, isNotEmpty);

      await enterSelection(tester);

      expect(scrollPosition(tester).pixels, 300 - shift);
      final after = rowTops(tester);
      final shared = before.keys.where(after.containsKey).toList();
      expect(shared, isNotEmpty);
      for (final row in shared) {
        expect(after[row], moreOrLessEquals(before[row]!), reason: row);
      }

      await leaveSelection(tester);

      expect(scrollPosition(tester).pixels, 300);

      await teardownPage(tester);
    });

    testWidgets('scrolling while selecting is kept, not thrown away', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      scrollPosition(tester).jumpTo(300);
      await tester.pumpAndSettle();

      await enterSelection(tester);
      scrollPosition(tester).jumpTo(300 - shift + 40);
      await tester.pumpAndSettle();

      await leaveSelection(tester);

      expect(scrollPosition(tester).pixels, 340);

      await teardownPage(tester);
    });

    testWidgets('a list shorter than the screen stays at the top through '
        'both swaps', (tester) async {
      await pumpPage(tester, folderId: grandchild.id, title: 'Week 1');
      expect(scrollPosition(tester).pixels, 0);

      await enterSelection(tester);
      expect(scrollPosition(tester).pixels, 0);

      await leaveSelection(tester);
      expect(scrollPosition(tester).pixels, 0);

      await teardownPage(tester);
    });

    testWidgets('entering selection at the top and scrolling gives the '
        'offset back with the bar', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      expect(scrollPosition(tester).pixels, 0);

      await enterSelection(tester);
      // Entering at zero has nothing to give back, so the shift clamps away;
      // the scroll that follows is real and must come back with the taller
      // bar's height added, not with the clamped-away pixels.
      expect(scrollPosition(tester).pixels, 0);
      scrollPosition(tester).jumpTo(150);
      await tester.pumpAndSettle();
      final before = rowTops(tester);
      expect(before, isNotEmpty);

      await leaveSelection(tester);

      expect(scrollPosition(tester).pixels, 150 + shift);
      final after = rowTops(tester);
      final shared = before.keys.where(after.containsKey).toList();
      expect(shared, isNotEmpty);
      for (final row in shared) {
        expect(after[row], moreOrLessEquals(before[row]!), reason: row);
      }

      await teardownPage(tester);
    });

    testWidgets('the root list does not jump when selection starts', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 240);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await pumpPage(tester);

      final position = scrollPosition(tester);
      expect(position.maxScrollExtent, greaterThan(rootShift + 40));
      position.jumpTo(rootShift + 40);
      await tester.pumpAndSettle();
      final before = folderRowTops(tester);
      expect(before, isNotEmpty);

      await enterSelection(tester);

      expect(scrollPosition(tester).pixels, 40);
      final after = folderRowTops(tester);
      for (final row in before.keys) {
        expect(
          after[row],
          moreOrLessEquals(before[row]!, epsilon: 1),
          reason: row,
        );
      }

      await leaveSelection(tester);
      expect(scrollPosition(tester).pixels, rootShift + 40);

      await teardownPage(tester);
    });
  });

  group('grouped rows', () {
    testWidgets('folders and notes are labelled when both are present', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      expect(find.text(l10n.folders.toUpperCase()), findsOneWidget);
      expect(find.text(l10n.notes.toUpperCase()), findsOneWidget);
      expect(find.byType(FolderRow), findsOneWidget);
      expect(find.byType(NoteRow), findsWidgets);
      // The label is what makes the group readable; with one group there is
      // nothing to tell apart, so it would only cost a line.
      expect(
        tester.getTopLeft(find.byType(FolderRow).first).dy,
        lessThan(tester.getTopLeft(find.byType(NoteRow).first).dy),
      );

      await teardownPage(tester);
    });

    testWidgets('a folder holding only folders is not labelled', (
      tester,
    ) async {
      await pumpPage(tester, folderId: folder.id);

      expect(find.byType(FolderRow), findsOneWidget);
      expect(find.byType(NoteRow), findsNothing);
      expect(find.text(l10n.folders.toUpperCase()), findsNothing);
      expect(find.text(l10n.notes.toUpperCase()), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('a folder row counts the notes below it, descendants '
        'included', (tester) async {
      await pumpPage(tester, folderId: folder.id);

      // Training holds no notes itself; all fifteen live two levels down.
      final row = tester.widget<FolderRow>(find.byType(FolderRow));
      expect(row.noteCount, 15);
      expect(
        find.descendant(of: find.byType(FolderRow), matching: find.text('15')),
        findsOneWidget,
      );

      await teardownPage(tester);
    });

    testWidgets('a note row shows the preview when the setting is on', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      expect(
        tester.widget<NoteRow>(find.byType(NoteRow).first).showPreview,
        isTrue,
      );
      expect(find.textContaining('squat, bench, row'), findsWidgets);

      await teardownPage(tester);
    });

    testWidgets('the preview line disappears when the setting is off', (
      tester,
    ) async {
      // Through `runAsync`: the test body itself runs in fake time, which the
      // settings write — a real database round trip — never returns in.
      await tester.runAsync(() => settings.setShowNotePreview(false));
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      expect(
        tester.widget<NoteRow>(find.byType(NoteRow).first).showPreview,
        isFalse,
      );
      expect(find.textContaining('squat, bench, row'), findsNothing);
      // The date it shared the line with stays.
      expect(find.byType(NoteRow), findsWidgets);

      await teardownPage(tester);
    });
  });

  group('the mock palette', () {
    Scaffold pageScaffold(WidgetTester tester) => tester.widget<Scaffold>(
      find
          .descendant(
            of: find.byType(OptimizedFolderContentPage),
            matching: find.byType(Scaffold),
          )
          .first,
    );

    /// The shell's own `Material` is the first one under it: everything the
    /// row draws inside is an `InkWell`, which adds no `Material` of its own.
    Color firstGroupColor(WidgetTester tester) => tester
        .widget<Material>(
          find
              .descendant(
                of: find.byType(ContentRowShell).first,
                matching: find.byType(Material),
              )
              .first,
        )
        .color!;

    for (final (name, theme, scheme) in [
      ('light', AppTheme.light(), AppTheme.lightScheme),
      ('dark', AppTheme.dark(), AppTheme.darkScheme),
    ]) {
      testWidgets('in $name the groups sit one tone above the ground', (
        tester,
      ) async {
        await pumpPage(tester, folderId: child.id, theme: theme);

        expect(pageScaffold(tester).backgroundColor, scheme.pageGround);
        expect(firstGroupColor(tester), scheme.rowGroup);
        // Not the same tone: an invisible step is the bug this replaced.
        expect(scheme.rowGroup, isNot(scheme.pageGround));

        await teardownPage(tester);
      });

      testWidgets('in $name the large bar sits on the same ground', (
        tester,
      ) async {
        await pumpPage(tester, folderId: child.id, theme: theme);

        final bar = tester.widget<SliverAppBar>(find.byType(SliverAppBar));
        expect(bar.backgroundColor, scheme.pageGround);
        // Both halves of "no tone change on scroll".
        expect(bar.surfaceTintColor, Colors.transparent);
        expect(bar.scrolledUnderElevation, 0);

        await teardownPage(tester);
      });
    }

    testWidgets('a folder row wears the one accent the mock has', (
      tester,
    ) async {
      await pumpPage(tester, folderId: folder.id, theme: AppTheme.light());

      final icon = tester.widget<Icon>(
        find.descendant(
          of: find.byType(FolderRow),
          matching: find.byIcon(Icons.folder_outlined),
        ),
      );
      expect(icon.color, AppTheme.lightScheme.primary);

      await teardownPage(tester);
    });
  });

  group('a long press on a row', () {
    /// The sheet's rows, top to bottom, so *Select* can be shown to be the
    /// first one rather than merely present.
    List<String> sheetRows(WidgetTester tester) => tester
        .widgetList<ListTile>(find.byType(ListTile))
        .map((tile) => (tile.title! as Text).data!)
        .toList();

    /// Leg 10: every entry of the sheet carries its id, once — what the
    /// device flows tap it by.
    void expectRowActionIds() {
      for (final identifier in [
        SemanticsIds.rowActionSelect,
        SemanticsIds.rowActionRename,
        SemanticsIds.rowActionMove,
        SemanticsIds.rowActionSendCopy,
        SemanticsIds.rowActionDelete,
      ]) {
        expect(
          find.bySemanticsIdentifier(identifier),
          findsOneWidget,
          reason: identifier,
        );
      }
    }

    testWidgets('a folder row opens a sheet that leads with Select and '
        'carries the four card actions', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      await tester.longPress(find.byType(FolderRow));
      await tester.pumpAndSettle();

      expect(sheetRows(tester), [
        l10n.select,
        l10n.rename,
        l10n.moveToFolder,
        l10n.shareFolder,
        l10n.delete,
      ]);
      expectRowActionIds();

      await tester.tap(find.text(l10n.select));
      await tester.pumpAndSettle();
      await settle(tester);

      expect(find.byType(SelectionAppBar), findsOneWidget);
      expect(find.byType(SelectionActionBar), findsOneWidget);
      expect(
        tester.widget<SelectionAppBar>(find.byType(SelectionAppBar)).count,
        1,
      );

      await leaveSelection(tester);
      await teardownPage(tester);
    });

    testWidgets('a note row opens the same sheet, and Select puts that note '
        'in the selection', (tester) async {
      await pumpPage(tester, folderId: notesOnly.id, title: 'Loose notes');

      await tester.longPress(find.text('Loose 1'));
      await tester.pumpAndSettle();

      // Chart between Send a copy and Delete (note charts L26); the rest in
      // their old order.
      expect(sheetRows(tester), [
        l10n.select,
        l10n.rename,
        l10n.moveToFolder,
        l10n.shareNote,
        l10n.chart,
        l10n.delete,
      ]);
      expectRowActionIds();
      expect(
        find.bySemanticsIdentifier(SemanticsIds.noteRowChart),
        findsOneWidget,
      );

      await tester.tap(find.text(l10n.select));
      await tester.pumpAndSettle();
      await settle(tester);

      expect(
        tester.widget<SelectionAppBar>(find.byType(SelectionAppBar)).count,
        1,
      );

      await leaveSelection(tester);
      await teardownPage(tester);
    });

    testWidgets('Chart closes the sheet and opens the door on the note', (
      tester,
    ) async {
      final door = _RecordingChartDoor();
      final before = NoteRow.chartDoor;
      NoteRow.chartDoor = door;
      addTearDown(() => NoteRow.chartDoor = before);
      await pumpPage(tester, folderId: notesOnly.id, title: 'Loose notes');
      final note = tester
          .widgetList<NoteRow>(find.byType(NoteRow))
          .firstWhere((row) => row.metadata.title == 'Loose 1')
          .metadata;

      await tester.longPress(find.text('Loose 1'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text(l10n.chart));
      await tester.pumpAndSettle();
      await tester.tap(find.text(l10n.chart));
      await tester.pumpAndSettle();

      expect(door.opened, [(noteId: note.id, title: 'Loose 1')]);
      expect(find.text(l10n.chart), findsNothing, reason: 'the sheet closed');
      expect(door.contexts.single.mounted, isTrue);

      await teardownPage(tester);
    });
  });

  group('the root smart rows', () {
    testWidgets('the root opens with All notes and Recent above its folders', (
      tester,
    ) async {
      await pumpPage(tester);

      final allNotes = find.text(l10n.allNotes);
      final recent = find.text(l10n.recent);
      expect(allNotes, findsOneWidget);
      expect(recent, findsOneWidget);
      expect(
        tester.getTopLeft(allNotes).dy,
        lessThan(tester.getTopLeft(recent).dy),
      );
      expect(
        tester.getTopLeft(recent).dy,
        lessThan(tester.getTopLeft(find.byType(FolderRow).first).dy),
      );

      await teardownPage(tester);
    });

    testWidgets('All notes carries the live global count', (tester) async {
      await pumpPage(tester);

      // Nineteen: fifteen sessions two levels down, three loose notes and
      // the one titled "down day". A bare number, as the mock draws it.
      expect(find.text('19'), findsOneWidget);

      await teardownPage(tester);
    });

    testWidgets('the folders below them are labelled, which a folder page '
        'holding only folders is not', (tester) async {
      await pumpPage(tester);

      expect(find.text(l10n.folders.toUpperCase()), findsOneWidget);

      await teardownPage(tester);
    });

    testWidgets('a nested folder has no smart rows', (tester) async {
      await pumpPage(tester, folderId: folder.id);

      expect(find.text(l10n.allNotes), findsNothing);
      expect(find.text(l10n.recent), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('All notes pushes a route stamped for launch restore', (
      tester,
    ) async {
      final history = NavigationHistoryService();
      await pumpPage(tester, observers: [NavigationHistoryObserver(history)]);

      await tester.tap(find.text(l10n.allNotes));
      await tester.pumpAndSettle();
      await settle(tester);

      expect(history.stack, [
        const NavDestination(NavDestinationKind.allNotes),
      ]);
      expect(find.byType(AllNotesPage), findsOneWidget);

      AppNavigator.pop(tester.element(find.byType(AllNotesPage)));
      await tester.pumpAndSettle();
      await settle(tester);
      history.dispose();
      await teardownPage(tester);
    });

    testWidgets('Recent pushes the same page in its capped mode', (
      tester,
    ) async {
      final history = NavigationHistoryService();
      await pumpPage(tester, observers: [NavigationHistoryObserver(history)]);

      await tester.tap(find.text(l10n.recent));
      await tester.pumpAndSettle();
      await settle(tester);

      expect(history.stack, [
        const NavDestination(NavDestinationKind.recentNotes),
      ]);
      expect(
        tester.widget<AllNotesPage>(find.byType(AllNotesPage)).mode,
        AllNotesMode.recent,
      );

      AppNavigator.pop(tester.element(find.byType(AllNotesPage)));
      await tester.pumpAndSettle();
      await settle(tester);
      history.dispose();
      await teardownPage(tester);
    });

    testWidgets('selection mode disables them — they stay drawn and cannot '
        'be tapped', (tester) async {
      await pumpPage(tester);
      await enterSelection(tester);

      // Still there: removing them would take ~164 dp out from above the
      // folder rows, which the bar swap does not pay for.
      expect(find.text(l10n.allNotes), findsOneWidget);
      expect(find.text(l10n.recent), findsOneWidget);
      expect(find.text(l10n.folders.toUpperCase()), findsOneWidget);
      expect(
        find.ancestor(
          of: find.text(l10n.allNotes),
          matching: find.byType(IgnorePointer),
        ),
        findsWidgets,
      );

      await tester.tap(find.text(l10n.recent));
      await tester.pumpAndSettle();
      await settle(tester);
      expect(find.byType(AllNotesPage), findsNothing);

      await leaveSelection(tester);
      await teardownPage(tester);
    });

    testWidgets('both are 48 tall and end in a chevron; only All notes '
        'carries a count', (tester) async {
      await pumpPage(tester);

      for (final label in [l10n.allNotes, l10n.recent]) {
        final row = find.ancestor(
          of: find.text(label),
          matching: find.byType(ContentRowShell),
        );
        expect(
          tester
              .getSize(
                find.descendant(of: row, matching: find.byType(InkWell)).first,
              )
              .height,
          RowMetrics.singleLineMinHeight,
          reason: label,
        );
        expect(
          find.descendant(of: row, matching: find.byIcon(Icons.chevron_right)),
          findsOneWidget,
          reason: label,
        );
      }

      final scheme = Theme.of(
        tester.element(find.text(l10n.allNotes)),
      ).colorScheme;
      for (final icon in [
        Icons.description_outlined,
        Icons.schedule_outlined,
      ]) {
        final glyph = tester.widget<Icon>(find.byIcon(icon));
        expect(glyph.size, RowMetrics.glyphSize);
        expect(glyph.color, scheme.primary);
      }

      // The count sits on All notes only; Recent's slot is reserved and
      // empty, which is what keeps the two rows the same shape.
      expect(
        find.descendant(
          of: find.ancestor(
            of: find.text(l10n.recent),
            matching: find.byType(ContentRowShell),
          ),
          matching: find.byWidgetPredicate(
            (w) => w is Text && w.data != null && int.tryParse(w.data!) != null,
          ),
        ),
        findsNothing,
      );

      await teardownPage(tester);
    });
  });

  group('the bottom bar', () {
    /// The bar itself: the closest [Container] over the first create button,
    /// which is the one carrying the height and the top hairline.
    Finder barOf(WidgetTester tester) => find
        .ancestor(
          of: find.byIcon(Icons.create_new_folder_outlined),
          matching: find.byType(Container),
        )
        .first;

    Rect buttonRect(WidgetTester tester, IconData icon) => tester.getRect(
      find.ancestor(of: find.byIcon(icon), matching: find.byType(IconButton)),
    );

    testWidgets('stands clear of the safe-area inset, with primary glyphs '
        'in tap targets and a 13 px count', (tester) async {
      // Physical pixels: the harness runs at devicePixelRatio 3, so this is
      // a 48 dp gesture bar.
      tester.view.viewPadding = const FakeViewPadding(bottom: 144);
      tester.view.padding = const FakeViewPadding(bottom: 144);
      addTearDown(tester.view.reset);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      final bar = barOf(tester);
      expect(tester.getSize(bar).height, RowMetrics.bottomBarHeight);
      // Lifted clear of the gesture bar rather than drawn under it: the bar
      // and the inset below it fill the bottom of the window.
      final screenHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;
      expect(
        screenHeight - tester.getTopLeft(bar).dy,
        RowMetrics.bottomBarHeight + 48,
      );

      final scheme = Theme.of(
        tester.element(find.byIcon(Icons.create_new_folder_outlined)),
      ).colorScheme;
      for (final icon in [
        Icons.create_new_folder_outlined,
        Icons.note_add_outlined,
      ]) {
        final button = tester.widget<IconButton>(
          find.ancestor(
            of: find.byIcon(icon),
            matching: find.byType(IconButton),
          ),
        );
        expect(button.iconSize, RowMetrics.bottomBarGlyphSize, reason: '$icon');
        expect(button.color, scheme.primary, reason: '$icon');
        expect(
          tester
              .getSize(
                find.ancestor(
                  of: find.byIcon(icon),
                  matching: find.byType(IconButton),
                ),
              )
              .height,
          RowMetrics.bottomBarButtonSize,
          reason: '$icon',
        );
      }

      final count = tester.widget<Text>(
        find.text(
          l10n.folderAndNoteCount(
            l10n.folderCountLabel(1),
            l10n.noteCountLabel(15),
          ),
        ),
      );
      expect(count.style!.fontSize, RowMetrics.bottomBarCountFontSize);
      expect(count.style!.color, scheme.onSurfaceVariant);
      expect(count.maxLines, 1);
      expect(count.overflow, TextOverflow.ellipsis);

      await teardownPage(tester);
    });

    testWidgets('a keyboard inset that outlived its keyboard floats the bar '
        'above an empty strip, and under the app guard it does not — the '
        'reported bug', (tester) async {
      // Physical pixels at devicePixelRatio 3: a 48 dp navigation bar, and a
      // 320 dp keyboard inset with no keyboard up and nothing focused, which
      // is what Android's embedding can hand back once the IME has gone. The
      // inset has eaten `padding`, as it does on a device.
      tester.view.viewPadding = const FakeViewPadding(bottom: 144);
      tester.view.padding = FakeViewPadding.zero;
      tester.view.viewInsets = const FakeViewPadding(bottom: 960);
      addTearDown(tester.view.reset);
      final screenHeight =
          tester.view.physicalSize.height / tester.view.devicePixelRatio;

      // The page on its own believes the inset: that is the screenshot.
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      expect(
        screenHeight - tester.getTopLeft(barOf(tester)).dy,
        RowMetrics.bottomBarHeight + 320,
      );
      await teardownPage(tester);

      // Under the guard `main.dart` mounts above the navigator, the bar is
      // back on the navigation bar and the list has its height back.
      await pumpPage(
        tester,
        folderId: child.id,
        title: 'Winter block',
        builder: (context, child) => KeyboardInsetGuard(child: child!),
      );
      final bar = barOf(tester);
      expect(
        screenHeight - tester.getTopLeft(bar).dy,
        RowMetrics.bottomBarHeight + 48,
      );
      expect(
        tester.getBottomLeft(find.byType(CustomScrollView)).dy,
        tester.getTopLeft(bar).dy,
        reason: 'the Scaffold shrinks its body by the same inset',
      );

      await teardownPage(tester);
    });

    testWidgets('clusters both create buttons at the left edge', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      final bar = tester.getRect(barOf(tester));
      final newFolder = buttonRect(tester, Icons.create_new_folder_outlined);
      final newNote = buttonRect(tester, Icons.note_add_outlined);

      expect(newFolder.left, bar.left + RowMetrics.bottomBarInset);
      expect(
        newNote.left,
        bar.left + RowMetrics.bottomBarInset + RowMetrics.bottomBarButtonSize,
      );
      expect(newFolder.width, RowMetrics.bottomBarButtonSize);
      expect(newNote.width, RowMetrics.bottomBarButtonSize);
      // Both sit on the bar's own centre line: the taller bar must not push
      // the targets against the hairline.
      expect(newFolder.center.dy, closeTo(bar.center.dy, 0.01));
      expect(newNote.center.dy, closeTo(bar.center.dy, 0.01));

      await teardownPage(tester);
    });

    testWidgets('the root clusters New folder and Import at the left edge', (
      tester,
    ) async {
      await pumpPage(tester);

      final bar = tester.getRect(barOf(tester));
      final newFolder = buttonRect(tester, Icons.create_new_folder_outlined);
      final import = buttonRect(tester, Icons.file_download_outlined);

      expect(newFolder.left, bar.left + RowMetrics.bottomBarInset);
      expect(
        import.left,
        bar.left + RowMetrics.bottomBarInset + RowMetrics.bottomBarButtonSize,
      );

      await teardownPage(tester);
    });

    testWidgets('the count rides the bar centre, not the gap left over', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      final bar = tester.getRect(barOf(tester));
      final count = tester.getRect(
        find.text(
          l10n.folderAndNoteCount(
            l10n.folderCountLabel(1),
            l10n.noteCountLabel(15),
          ),
        ),
      );

      expect(count.center.dx, closeTo(bar.center.dx, 0.01));
      // And clear of the buttons it is centred behind.
      expect(
        count.left,
        greaterThan(buttonRect(tester, Icons.note_add_outlined).right),
      );

      await teardownPage(tester);
    });

    testWidgets('the floating action button and its sheet are gone', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      expect(find.byType(FloatingActionButton), findsNothing);
      expect(find.byIcon(Icons.add), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('a nested folder offers New folder and New note', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      expect(find.byIcon(Icons.create_new_folder_outlined), findsOneWidget);
      expect(find.byIcon(Icons.note_add_outlined), findsOneWidget);
      // Import stays reachable from the overflow menu, not from the bar.
      expect(find.byIcon(Icons.file_download_outlined), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('the root offers Import in the slot a note cannot use', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(find.byIcon(Icons.create_new_folder_outlined), findsOneWidget);
      expect(find.byIcon(Icons.file_download_outlined), findsOneWidget);
      expect(find.byIcon(Icons.note_add_outlined), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('New folder opens the create dialog', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      await tester.tap(find.byIcon(Icons.create_new_folder_outlined));
      await tester.pumpAndSettle();

      expect(find.text(l10n.createFolder), findsWidgets);
      expect(find.byType(TextField), findsOneWidget);

      await tester.tap(find.text(l10n.cancel));
      await tester.pumpAndSettle();
      await teardownPage(tester);
    });

    testWidgets('the count reads both halves when both are present', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      expect(
        find.text(
          l10n.folderAndNoteCount(
            l10n.folderCountLabel(1),
            l10n.noteCountLabel(15),
          ),
        ),
        findsOneWidget,
      );

      await teardownPage(tester);
    });

    testWidgets('the count drops the note half when there are none', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(find.text(l10n.folderCountLabel(2)), findsOneWidget);

      await teardownPage(tester);
    });

    testWidgets('the count drops the folder half when there are none', (
      tester,
    ) async {
      await pumpPage(tester, folderId: notesOnly.id, title: 'Loose notes');

      expect(find.text(l10n.noteCountLabel(4)), findsOneWidget);

      await teardownPage(tester);
    });

    testWidgets('an empty folder says nothing rather than "no folders, no '
        'notes"', (tester) async {
      await pumpPage(tester, folderId: grandchild.id, title: 'Week 1');

      expect(find.text(l10n.folderCountLabel(0)), findsNothing);
      expect(find.text(l10n.noteCountLabel(0)), findsNothing);
      expect(find.text(l10n.createFromBarBelow), findsOneWidget);

      await teardownPage(tester);
    });
  });

  group('reordering stays inside its group', () {
    /// The one reorderable sliver over the whole list, headers included.
    SliverReorderableList reorderable(WidgetTester tester) => tester
        .widget<SliverReorderableList>(find.byType(SliverReorderableList));

    List<String> noteTitles(WidgetTester tester) => tester
        .widgetList<NoteRow>(find.byType(NoteRow))
        .map((row) => row.metadata.title)
        .toList();

    /// A surface tall enough to hold the folder, both labels and all fifteen
    /// notes at once, so the rendered order is the whole order.
    void useTallSurface(WidgetTester tester) {
      tester.view.physicalSize = const Size(1080, 3000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
    }

    /// Lets the reorder's position writes land before the case ends.
    ///
    /// `_handleReorderMixed` deliberately does not await them — the optimistic
    /// list is what the user sees. They are started inside the case's fake
    /// clock, though, so their continuations only run while that clock is
    /// still being pumped: let the case end first and the sixteen row writes
    /// are stranded mid-transaction, and the *next* case's very first query
    /// queues behind a lock nothing will ever release. Real time alone does
    /// not do it either — [settle] alternates the two, which is the point.
    Future<void> drainWrites(WidgetTester tester) async {
      await settle(tester, rounds: 60);
    }

    /// Ends a case that saved a sort only once the save has landed: a timed
    /// drain can be outrun under suite load, and a sort save stranded
    /// mid-transaction locks the next case's first query. Polls the stored
    /// row, alternating both clocks, and fails by name rather than hanging.
    ///
    /// Each read is bounded: while the save's transaction waits on the fake
    /// clock, a read in real time queues behind its lock, and awaiting it
    /// would stop the very pumps that let the save finish.
    Future<void> waitForNoteSort(
      WidgetTester tester,
      String folderId,
      NotesSortOrder order,
    ) async {
      for (var round = 0; round < 200; round++) {
        await settle(tester, rounds: 1);
        final stored = await tester.runAsync(
          () => db.folderDao
              .getFolderById(folderId)
              .timeout(const Duration(milliseconds: 20), onTimeout: () => null),
        );
        if (stored?.noteSortOrder == order.name) {
          await drainWrites(tester);
          return;
        }
      }
      fail('the folder\'s note sort never read ${order.name}');
    }

    testWidgets('a note dropped among the folders lands at the top of the '
        'notes instead', (tester) async {
      useTallSurface(tester);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await enterSelection(tester);

      final before = noteTitles(tester);
      expect(before, hasLength(15));
      // Rows: [Folders label][Week 1][Notes label][15 notes] — 18 in all, so
      // the last note is 17 and index 1 is inside the folder group.
      reorderable(tester).onReorderItem!(17, 1);
      await tester.pumpAndSettle();
      await settle(tester);

      final after = noteTitles(tester);
      expect(after.first, before.last);
      expect(after, [before.last, ...before.take(14)]);
      expect(
        tester.getTopLeft(find.byType(FolderRow).first).dy,
        lessThan(tester.getTopLeft(find.byType(NoteRow).first).dy),
        reason: 'the folder group must still come first',
      );

      await drainWrites(tester);
      await teardownPage(tester);
    });

    testWidgets('a folder dropped among the notes stays a folder row', (
      tester,
    ) async {
      useTallSurface(tester);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await enterSelection(tester);

      final before = noteTitles(tester);
      reorderable(tester).onReorderItem!(1, 16);
      await tester.pumpAndSettle();
      await settle(tester);

      expect(find.byType(FolderRow), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(FolderRow).first).dy,
        lessThan(tester.getTopLeft(find.byType(NoteRow).first).dy),
      );
      expect(noteTitles(tester), before, reason: 'the notes must not move');

      await drainWrites(tester);
      await teardownPage(tester);
    });

    testWidgets('a reorder inside the notes is kept', (tester) async {
      useTallSurface(tester);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await enterSelection(tester);

      final before = noteTitles(tester);
      // Third note to the front of its own group; nothing is clamped here.
      reorderable(tester).onReorderItem!(5, 3);
      await tester.pumpAndSettle();
      await settle(tester);

      expect(noteTitles(tester), [
        before[2],
        before[0],
        before[1],
        ...before.skip(3),
      ]);

      await drainWrites(tester);
      await teardownPage(tester);
    });

    // The positions a drag writes are read back in the folder's own custom
    // direction: written ascending under `positionDesc`, the list came back
    // reversed the moment the page reloaded. The rendered rows are read,
    // which a remounted page once pinned to its first frame's order.
    for (final order in [
      NotesSortOrder.positionAsc,
      NotesSortOrder.positionDesc,
    ]) {
      testWidgets('a reload reads the order the drag showed (${order.name})', (
        tester,
      ) async {
        await tester.runAsync(
          () => folderService.updateFolderSortPreferences(
            folderId: child.id,
            noteSortOrder: order.name,
            subfolderSortOrder: FoldersSortOrder.nameAsc.name,
          ),
        );
        useTallSurface(tester);
        await pumpPage(tester, folderId: child.id, title: 'Winter block');
        await enterSelection(tester);

        reorderable(tester).onReorderItem!(5, 3);
        await tester.pumpAndSettle();
        await settle(tester);
        final optimistic = noteTitles(tester);
        await drainWrites(tester);
        await teardownPage(tester);

        await pumpPage(tester, folderId: child.id, title: 'Winter block');
        await enterSelection(tester);
        expect(noteTitles(tester), optimistic);
        final reloaded = NoteStateHelper.getNotesForFolder(
          noteBloc.state,
          child.id,
        );
        expect([for (final note in reloaded!) note.title], optimistic);

        await teardownPage(tester);
      });
    }

    testWidgets('a note-only drag writes no folder row and keeps the '
        'subfolders\' sort', (tester) async {
      final weekBefore = await tester.runAsync(
        () => db.folderDao.getFolderById(grandchild.id),
      );
      useTallSurface(tester);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await enterSelection(tester);

      reorderable(tester).onReorderItem!(5, 3);
      await tester.pumpAndSettle();
      await settle(tester);
      await drainWrites(tester);

      final (week, parent) = (await tester.runAsync(
        () async => (
          await db.folderDao.getFolderById(grandchild.id),
          await db.folderDao.getFolderById(child.id),
        ),
      ))!;
      expect(week!.hlcTimestamp, weekBefore!.hlcTimestamp);
      expect(week.position, weekBefore.position);
      expect(parent!.subfolderSortOrder, FoldersSortOrder.nameAsc.name);
      expect(parent.noteSortOrder, NotesSortOrder.positionAsc.name);

      await teardownPage(tester);
    });

    testWidgets('the first drag after a title sort, with more pages unloaded, '
        'reloads with what the page showed on top', (tester) async {
      // Created T24 first, so the stored order is the reverse of the titles.
      final big = await tester.runAsync(() async {
        final folder = await db.folderDao.createFolder(name: 'Big');
        for (var i = 24; i >= 0; i--) {
          await noteService.createNote(
            folderId: folder.id,
            title: 'T${'$i'.padLeft(2, '0')}',
            content: '',
          );
        }
        await folderService.updateFolderSortPreferences(
          folderId: folder.id,
          noteSortOrder: NotesSortOrder.titleAsc.name,
          subfolderSortOrder: FoldersSortOrder.nameAsc.name,
        );
        return folder;
      });
      useTallSurface(tester);
      await pumpPage(tester, folderId: big!.id, title: 'Big');
      await enterSelection(tester);
      final shown = noteTitles(tester);
      expect(shown, hasLength(20), reason: 'one page of 25');

      // The last loaded row to the top: the rows are the notes, unlabelled.
      reorderable(tester).onReorderItem!(19, 0);
      await tester.pumpAndSettle();
      await settle(tester);
      final optimistic = noteTitles(tester);
      expect(optimistic.first, shown.last);
      await drainWrites(tester);
      await teardownPage(tester);

      await pumpPage(tester, folderId: big.id, title: 'Big');
      await enterSelection(tester);
      expect(noteTitles(tester).take(20), optimistic);

      await teardownPage(tester);
    });

    testWidgets('a drop that changes nothing leaves the page following the '
        'stored order', (tester) async {
      await tester.runAsync(
        () => folderService.updateFolderSortPreferences(
          folderId: child.id,
          noteSortOrder: NotesSortOrder.positionAsc.name,
          subfolderSortOrder: FoldersSortOrder.nameAsc.name,
        ),
      );
      useTallSurface(tester);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await enterSelection(tester);
      final before = noteTitles(tester);

      // The first note dropped on its own section label: clamped in place.
      reorderable(tester).onReorderItem!(3, 2);
      await tester.pumpAndSettle();
      await settle(tester);
      expect(noteTitles(tester), before);

      // Another device's reorder arrives: same notes, a new order.
      final reversed = before.reversed.toList();
      await tester.runAsync(() async {
        final notes = await db.noteDao.getNotesByFolder(child.id);
        final byTitle = {for (final note in notes) note.title: note.id};
        await db.noteDao.applyOrder(
          folderId: child.id,
          loadedOrder: [for (final title in reversed) byTitle[title]!],
          descending: false,
        );
      });
      noteBloc.add(RefreshNotes(folderId: child.id));
      await settle(tester, rounds: 30);

      expect(noteTitles(tester), reversed);

      await drainWrites(tester);
      await teardownPage(tester);
    });

    testWidgets('a failed write puts back the title sort and its order', (
      tester,
    ) async {
      final real = GetIt.I<MixedReorderService>();
      GetIt.I.unregister<MixedReorderService>();
      GetIt.I.registerSingleton<MixedReorderService>(
        _FailingReorderService(
          folderRepository: GetIt.I<FolderRepository>(),
          noteRepository: GetIt.I<NoteRepository>(),
        ),
      );
      addTearDown(() {
        GetIt.I.unregister<MixedReorderService>();
        GetIt.I.registerSingleton<MixedReorderService>(real);
      });
      await tester.runAsync(
        () => folderService.updateFolderSortPreferences(
          folderId: child.id,
          noteSortOrder: NotesSortOrder.titleAsc.name,
          subfolderSortOrder: FoldersSortOrder.nameAsc.name,
        ),
      );
      useTallSurface(tester);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await enterSelection(tester);
      final before = noteTitles(tester);

      reorderable(tester).onReorderItem!(5, 3);
      await tester.pumpAndSettle();
      await drainWrites(tester);

      expect(noteTitles(tester), before);
      final stored = await tester.runAsync(
        () => db.folderDao.getFolderById(child.id),
      );
      expect(stored!.noteSortOrder, NotesSortOrder.titleAsc.name);

      await teardownPage(tester);
    });

    /// Swaps in a reorder whose first write waits for the case to release
    /// it, then opens the title-sorted folder in selection mode.
    Future<_SlowReorderService> openWithSlowWrites(WidgetTester tester) async {
      final real = GetIt.I<MixedReorderService>();
      final slow = _SlowReorderService(
        folderRepository: GetIt.I<FolderRepository>(),
        noteRepository: GetIt.I<NoteRepository>(),
      );
      GetIt.I.unregister<MixedReorderService>();
      GetIt.I.registerSingleton<MixedReorderService>(slow);
      addTearDown(() {
        GetIt.I.unregister<MixedReorderService>();
        GetIt.I.registerSingleton<MixedReorderService>(real);
      });
      await tester.runAsync(
        () => folderService.updateFolderSortPreferences(
          folderId: child.id,
          noteSortOrder: NotesSortOrder.titleAsc.name,
          subfolderSortOrder: FoldersSortOrder.nameAsc.name,
        ),
      );
      useTallSurface(tester);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await enterSelection(tester);
      return slow;
    }

    testWidgets('a drop queued behind a write that succeeds is written after '
        'it, with no second flip', (tester) async {
      final slow = await openWithSlowWrites(tester);

      reorderable(tester).onReorderItem!(5, 3);
      await tester.pump();
      reorderable(tester).onReorderItem!(6, 3);
      await tester.pump();
      expect(slow.calls, hasLength(1), reason: 'the second drop waits');

      slow.release.complete();
      await tester.pumpAndSettle();
      await waitForNoteSort(tester, child.id, NotesSortOrder.positionAsc);

      expect(
        slow.calls,
        [
          {MovableItemKind.note},
          <MovableItemKind>{},
        ],
        reason: 'the first drop turned the sort to Custom, the second not',
      );

      await teardownPage(tester);
    });

    testWidgets('a drop queued behind a write is still written when the page '
        'is popped first', (tester) async {
      final slow = await openWithSlowWrites(tester);

      reorderable(tester).onReorderItem!(5, 3);
      await tester.pump();
      reorderable(tester).onReorderItem!(6, 3);
      await tester.pump();
      await teardownPage(tester);

      slow.release.complete();
      // The first drop's sort save is still in flight on the fake clock:
      // waited for, or the next case's first query queues behind its lock.
      await waitForNoteSort(tester, child.id, NotesSortOrder.positionAsc);

      expect(slow.calls, hasLength(2));
    });

    testWidgets('a write that fails after the page is popped still puts the '
        'title sort back', (tester) async {
      final slow = await openWithSlowWrites(tester);

      reorderable(tester).onReorderItem!(5, 3);
      await tester.pump();
      await waitForNoteSort(tester, child.id, NotesSortOrder.positionAsc);
      await teardownPage(tester);

      slow.release.completeError(StateError('database is locked'));
      await waitForNoteSort(tester, child.id, NotesSortOrder.titleAsc);

      expect(slow.calls, hasLength(1));
    });

    testWidgets('a drop made while a write is in flight waits for it, and is '
        'dropped when that write fails', (tester) async {
      final slow = await openWithSlowWrites(tester);
      final before = noteTitles(tester);

      reorderable(tester).onReorderItem!(5, 3);
      await tester.pump();
      reorderable(tester).onReorderItem!(6, 3);
      await tester.pump();
      expect(slow.calls, hasLength(1), reason: 'the second drop waits');

      slow.release.completeError(StateError('database is locked'));
      await tester.pumpAndSettle();
      await drainWrites(tester);

      expect(
        slow.calls,
        hasLength(1),
        reason: 'built on the failed drop, so dropped',
      );
      expect(noteTitles(tester), before);
      final stored = await tester.runAsync(
        () => db.folderDao.getFolderById(child.id),
      );
      expect(stored!.noteSortOrder, NotesSortOrder.titleAsc.name);

      await teardownPage(tester);
    });

    testWidgets('a section label cannot be dragged anywhere', (tester) async {
      useTallSurface(tester);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await enterSelection(tester);

      final before = noteTitles(tester);
      // No drag listener can produce this, but the handler must refuse it
      // rather than reorder whatever happened to be at that index.
      reorderable(tester).onReorderItem!(0, 10);
      await tester.pumpAndSettle();
      await settle(tester);

      expect(noteTitles(tester), before);
      expect(find.text(l10n.folders.toUpperCase()), findsOneWidget);

      await drainWrites(tester);
      await teardownPage(tester);
    });
  });

  group('search hosted in place', () {
    /// The page's own bloc, reached through the provider it wraps the
    /// scaffold in — the only way to read the scope a chipless root opened on.
    SearchBloc searchBloc(WidgetTester tester) =>
        BlocProvider.of<SearchBloc>(tester.element(find.byType(Scaffold)));

    /// Frames without waiting for an idle tree: a pass in flight paints a
    /// `CircularProgressIndicator`, which `pumpAndSettle` never outlasts. The
    /// 400 ms is a route transition's worth of fake time.
    Future<void> flush(WidgetTester tester) async {
      await tester.pump();
      await settle(tester, rounds: 20);
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester, rounds: 10);
    }

    Future<void> openSearch(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.search));
      await flush(tester);
    }

    Future<void> closeSearch(WidgetTester tester) async {
      await tester.tap(find.byType(BackButtonIcon));
      await flush(tester);
    }

    /// `SearchQueryChanged` is debounced 200 ms, so a plain [settle] — 60 ms
    /// of fake time — never reaches the quick pass.
    Future<void> type(WidgetTester tester, String query) async {
      await tester.enterText(find.byType(TextField), query);
      await tester.pump(const Duration(milliseconds: 250));
      await flush(tester);
    }

    /// The system back gesture, which is what has to find the search surface
    /// before it finds the route.
    Future<void> systemBack(WidgetTester tester) async {
      await tester
          .state<NavigatorState>(find.byType(Navigator).first)
          .maybePop();
      await flush(tester);
    }

    /// Section labels are upper-cased by [ContentSectionHeader], so they are
    /// read off the widget rather than found as text.
    List<String> sectionLabels(WidgetTester tester) => tester
        .widgetList<ContentSectionHeader>(find.byType(ContentSectionHeader))
        .map((header) => header.label)
        .toList();

    /// Every case in this group opens search, and search reads which colours
    /// are in use — so a colour left behind by one case would put chips in
    /// front of the next one. Cleared on both sides for that reason.
    Future<void> clearLabels() async {
      final page = await noteService.loadNotesPaginated(pageSize: 200);
      for (final note in page.notes) {
        if (note.label != ItemLabel.none) {
          await noteService.setNoteLabel(note.id, ItemLabel.none);
        }
      }
    }

    setUp(clearLabels);
    tearDown(clearLabels);

    /// Colours the first [labels].length notes of [folderId], outside fake
    /// async — a bare await on drift inside `testWidgets` never completes.
    Future<List<String>> paint(
      WidgetTester tester,
      List<ItemLabel> labels, {
      required String folderId,
    }) async {
      final ids = <String>[];
      await tester.runAsync(() async {
        final page = await noteService.loadNotesPaginated(
          folderId: folderId,
          pageSize: 50,
        );
        for (var i = 0; i < labels.length; i++) {
          await noteService.setNoteLabel(page.notes[i].id, labels[i]);
          ids.add(page.notes[i].id);
        }
      });
      return ids;
    }

    Finder labelChips(WidgetTester tester) => find.descendant(
      of: find.byType(SearchScopeChips),
      matching: find.byType(FilterChip),
    );

    testWidgets('a folder with no colours in it shows the scope pair alone', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      await openSearch(tester);

      expect(find.byType(SearchScopeChips), findsOneWidget);
      expect(labelChips(tester), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('the root grows the row it normally has none of, once a '
        'colour is in use', (tester) async {
      await pumpPage(tester);
      await openSearch(tester);
      expect(
        find.byType(SearchScopeChips),
        findsNothing,
        reason: 'the root has no second scope to offer',
      );
      await closeSearch(tester);

      await paint(tester, [ItemLabel.red], folderId: child.id);
      await openSearch(tester);

      expect(find.byType(SearchScopeChips), findsOneWidget);
      expect(labelChips(tester), findsOneWidget);
      expect(
        find.widgetWithText(ChoiceChip, l10n.everywhere),
        findsNothing,
        reason: 'the scope pair stays hidden at the root; only colours show',
      );
      // A Material 3 app bar centres a `bottom` narrower than itself, so a
      // shrink-wrapped row of one chip would float to the middle; it has to
      // start where the folder host's row starts.
      expect(
        tester.getTopLeft(labelChips(tester)).dx,
        AppSpacing.lg,
        reason: 'the dot row is laid out from the leading edge at the root',
      );

      await teardownPage(tester);
    });

    testWidgets('the chip row keeps its reserved height at 360 dp with seven '
        'colours in use, and scrolls instead', (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      await paint(tester, ItemLabel.assignable.toList(), folderId: child.id);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await openSearch(tester);

      expect(labelChips(tester), findsNWidgets(7));
      expect(
        tester.getSize(find.byType(SearchScopeChips)).height,
        SearchScopeChips.preferredHeight,
        reason:
            'the sliver bar committed to this height before the row was '
            'built; a taller row is cut off, not accommodated',
      );

      final scrollable = find.descendant(
        of: find.byType(SearchScopeChips),
        matching: find.byType(Scrollable),
      );
      expect(
        tester.widget<Scrollable>(scrollable).axisDirection,
        AxisDirection.right,
      );
      expect(
        tester.state<ScrollableState>(scrollable).position.maxScrollExtent,
        greaterThan(0),
        reason: 'nine chips do not fit 360 dp; they have to be reachable',
      );
      expect(tester.takeException(), isNull);

      await teardownPage(tester);
    });

    testWidgets('tapping a colour dispatches the whole set, and tapping it '
        'again empties it', (tester) async {
      await paint(tester, [ItemLabel.red, ItemLabel.teal], folderId: child.id);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await openSearch(tester);
      expect(labelChips(tester), findsNWidgets(2));
      events.clear();

      await tester.tap(labelChips(tester).first);
      await flush(tester);

      expect(events.of<SearchLabelsChanged>().last.labels, {ItemLabel.red});

      await tester.tap(labelChips(tester).last);
      await flush(tester);

      expect(events.of<SearchLabelsChanged>().last.labels, {
        ItemLabel.red,
        ItemLabel.teal,
      });

      await tester.tap(labelChips(tester).first);
      await flush(tester);

      expect(events.of<SearchLabelsChanged>().last.labels, {ItemLabel.teal});

      await teardownPage(tester);
    });

    testWidgets('a colour with an empty field heads its notes with the '
        'colour names and a count', (tester) async {
      await paint(tester, [
        ItemLabel.red,
        ItemLabel.red,
        ItemLabel.teal,
      ], folderId: child.id);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await openSearch(tester);
      expect(sectionLabels(tester), [l10n.recent]);

      await tester.tap(labelChips(tester).first);
      await flush(tester);
      await tester.tap(labelChips(tester).last);
      await flush(tester);

      // Names joined with a comma, count after them with the ` · ` the path
      // line uses: one separator doing both jobs read as a three-item list.
      expect(sectionLabels(tester), [l10n.labelledNotesHeader(3, 'Red, Teal')]);
      expect(find.byType(SearchResultRow), findsNWidgets(3));
      expect(searchBloc(tester).state.phase, SearchPhase.quick);
      expect(
        searchBloc(tester).state.labelledTotal,
        3,
        reason: 'the header counts the colours\' notes, not the rows listed',
      );

      // These rows stand in for the recents, so they read like them:
      // path · date, not a hit with its reason stripped out.
      expect(
        tester
            .widgetList<SearchResultRow>(find.byType(SearchResultRow))
            .every((row) => row.showDate),
        isTrue,
      );

      await teardownPage(tester);
    });

    testWidgets('the listing counts every note of the colour, past the rows '
        'it shows', (tester) async {
      await paint(tester, [
        ItemLabel.red,
        ItemLabel.red,
        ItemLabel.red,
      ], folderId: child.id);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await openSearch(tester);

      await tester.tap(labelChips(tester).first);
      await flush(tester);

      expect(sectionLabels(tester), [l10n.labelledNotesHeader(3, 'Red')]);
      expect(find.byType(SearchResultRow), findsNWidgets(3));

      await teardownPage(tester);
    });

    testWidgets('dropping the last colour with an empty field goes back to '
        'recents', (tester) async {
      await paint(tester, [ItemLabel.red], folderId: child.id);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await openSearch(tester);

      await tester.tap(labelChips(tester).first);
      await flush(tester);
      expect(sectionLabels(tester), isNot(contains(l10n.recent)));

      await tester.tap(labelChips(tester).first);
      await flush(tester);

      expect(sectionLabels(tester), [l10n.recent]);
      expect(searchBloc(tester).state.phase, SearchPhase.idle);

      await teardownPage(tester);
    });

    testWidgets('the search icon swaps the whole bar for a field, chips and '
        'recents', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      await openSearch(tester);

      expect(find.byType(FolderSliverAppBar), findsNothing);
      // No drawer while the field owns the bar: the arrow leaves search.
      expect(find.byType(LeadingNavPair), findsNothing);
      expect(find.byIcon(Icons.menu_rounded), findsNothing);
      expect(find.byType(TextField), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Winter block'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, l10n.everywhere), findsOneWidget);
      // The bar reserves a fixed height for the chips, so a taller row would
      // be cut off by the sliver's own extent rather than push it open.
      expect(
        tester.getSize(find.byType(SearchScopeChips)).height,
        lessThanOrEqualTo(SearchScopeChips.preferredHeight),
      );
      expect(sectionLabels(tester), [l10n.recent]);
      expect(find.byType(SearchResultRow), findsWidgets);
      // The list it replaced, and the bar that created into it, are both gone.
      expect(find.byType(NoteRow), findsNothing);
      expect(find.byType(FolderRow), findsNothing);
      expect(find.byIcon(Icons.create_new_folder_outlined), findsNothing);

      await teardownPage(tester);
    });

    /// The chip row lives in the search bar's `bottom`, whose height the
    /// sliver commits to before the row is built — so a row that arrives one
    /// frame late grows an already-visible bar by 60 dp under the user's
    /// thumb. The bloc reads the colours when the page mounts instead.
    testWidgets('the root\'s chip row is there on the first frame search is '
        'up', (tester) async {
      await paint(tester, [ItemLabel.red], folderId: child.id);
      await pumpPage(tester);

      await tester.tap(find.byIcon(Icons.search));
      await tester.pump();

      expect(
        find.byType(SearchScopeChips),
        findsOneWidget,
        reason:
            'the colours were primed as the page mounted; reading them when '
            'search opens is what made the bar jump',
      );
      expect(
        find.descendant(
          of: find.byType(SearchScopeChips),
          matching: find.byType(FilterChip),
        ),
        findsOneWidget,
      );

      await flush(tester);
      await teardownPage(tester);
    });

    testWidgets('a selected colour chip wears the picker\'s ring', (
      tester,
    ) async {
      await paint(tester, [ItemLabel.red], folderId: child.id);
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await openSearch(tester);

      final primary = Theme.of(
        tester.element(find.byType(SearchScopeChips)),
      ).colorScheme.primary;

      /// The 2 dp `primary` circle, told apart from the dot's own hairline
      /// by its colour and width.
      Finder ring() => find.descendant(
        of: labelChips(tester),
        matching: find.byWidgetPredicate((widget) {
          if (widget is! Container) return false;
          final decoration = widget.decoration;
          if (decoration is! BoxDecoration) return false;
          final border = decoration.border?.top;
          return border != null && border.color == primary && border.width == 2;
        }),
      );

      expect(ring(), findsNothing, reason: 'an unselected chip is a bare dot');
      final unselected = tester.getSize(labelChips(tester).first);

      await tester.tap(labelChips(tester).first);
      await flush(tester);

      expect(
        ring(),
        findsOneWidget,
        reason:
            'the fill alone is under 3:1 for the paler hues, so selection is '
            'said with the same ring the swatch picker draws',
      );
      expect(
        tester.getSize(labelChips(tester).first),
        unselected,
        reason: 'selecting a chip must not resize it',
      );

      await teardownPage(tester);
    });

    testWidgets('the root searches everywhere and offers no chips', (
      tester,
    ) async {
      await pumpPage(tester);

      await openSearch(tester);

      expect(find.byType(SearchScopeChips), findsNothing);
      expect(searchBloc(tester).state.scope, const SearchScope.everywhere());
      expect(find.text(l10n.searchAll), findsOneWidget);

      await teardownPage(tester);
    });

    testWidgets('typing shows hits grouped where the folder list was', (
      tester,
    ) async {
      await pumpPage(tester, folderId: notesOnly.id, title: 'Loose notes');

      await openSearch(tester);
      await type(tester, 'down');

      expect(sectionLabels(tester), [l10n.titlesSection, l10n.inTextSection]);
      expect(find.byType(SearchResultRow), findsNWidgets(4));
      expect(find.byType(NoteRow), findsNothing);

      await teardownPage(tester);
    });

    /// Backspacing "down" away one character at a time: the last non-empty
    /// keystroke is still inside its debounce when the field goes blank, and
    /// it used to land 200 ms later as a search for "dow" under an empty
    /// field.
    testWidgets('emptying the field while a keystroke is still debounced '
        'shows recents, not that keystroke', (tester) async {
      await pumpPage(tester, folderId: notesOnly.id, title: 'Loose notes');

      await openSearch(tester);
      await type(tester, 'down');
      expect(sectionLabels(tester), [l10n.titlesSection, l10n.inTextSection]);

      await tester.enterText(find.byType(TextField), 'dow');
      await tester.enterText(find.byType(TextField), '');
      await tester.pump(const Duration(milliseconds: 250));
      await flush(tester);

      expect(sectionLabels(tester), [l10n.recent]);
      expect(searchBloc(tester).state.query, isEmpty);
      expect(searchBloc(tester).state.hasResults, isFalse);

      await teardownPage(tester);
    });

    testWidgets('back leaves search before it leaves the folder', (
      tester,
    ) async {
      final observer = _RecordingObserver();
      await pumpPage(tester, observers: [observer]);
      await pushFolder(tester, folder);
      await openSearch(tester);
      await type(tester, 'Session');
      observer.clear();

      await systemBack(tester);

      expect(observer.popped, isEmpty);
      expect(find.byType(FolderSliverAppBar), findsOneWidget);
      expect(find.byType(SearchResultRow), findsNothing);

      await systemBack(tester);

      expect(observer.popped, hasLength(1));
      expect(appBar(tester).isRootPage, isTrue);

      await teardownPage(tester);
    });

    testWidgets('the folder list comes back at the offset it left', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      scrollPosition(tester).jumpTo(300);
      await tester.pumpAndSettle();
      final before = rowTops(tester);
      expect(before, isNotEmpty);

      await openSearch(tester);

      // Results open at their own top, not 300 px into someone else's list.
      expect(scrollPosition(tester).pixels, 0);

      await closeSearch(tester);

      expect(scrollPosition(tester).pixels, 300);
      final after = rowTops(tester);
      final shared = before.keys.where(after.containsKey).toList();
      expect(shared, isNotEmpty);
      for (final row in shared) {
        expect(after[row], moreOrLessEquals(before[row]!), reason: row);
      }

      await teardownPage(tester);
    });

    testWidgets('selection mode has no way in while search is up, and comes '
        'back when it closes', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');

      await openSearch(tester);

      // The overflow menu is the only door into selection, and long-press
      // needs a row: neither is on screen while results are.
      expect(find.byType(FolderOverflowMenu), findsNothing);
      expect(find.byType(NoteRow), findsNothing);

      await closeSearch(tester);
      await enterSelection(tester);

      expect(find.byType(SelectionAppBar), findsOneWidget);

      await leaveSelection(tester);
      await teardownPage(tester);
    });

    testWidgets('opening and closing search leaves the recorded location '
        'stack alone', (tester) async {
      final history = NavigationHistoryService();
      addTearDown(history.dispose);
      await pumpPage(tester, observers: [NavigationHistoryObserver(history)]);
      await pushFolder(tester, folder);

      final recorded = [
        NavDestination.folder(folderId: folder.id, title: folder.name),
      ];
      expect(history.stack, recorded);

      await openSearch(tester);
      expect(history.stack, recorded);

      await type(tester, 'Session');
      expect(history.stack, recorded);

      await closeSearch(tester);
      expect(history.stack, recorded);

      await teardownPage(tester);
    });

    testWidgets('coming back from a pushed route keeps the query and re-runs '
        'it', (tester) async {
      await pumpPage(tester, folderId: notesOnly.id, title: 'Loose notes');
      await openSearch(tester);
      await type(tester, 'down');

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      navigator
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('a note')),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      expect(find.text('a note'), findsOneWidget);

      navigator.pop();
      await flush(tester);

      expect(
        tester.widget<TextField>(find.byType(TextField)).controller!.text,
        'down',
      );
      expect(find.byType(SearchResultRow), findsNWidgets(4));
      expect(sectionLabels(tester), [l10n.titlesSection, l10n.inTextSection]);

      await teardownPage(tester);
    });

    testWidgets('returning from a recent keeps the recents list where it was', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      await openSearch(tester);
      expect(sectionLabels(tester), [l10n.recent]);

      final position = scrollPosition(tester);
      expect(position.maxScrollExtent, greaterThan(200));
      position.jumpTo(200);
      await tester.pump();

      final navigator = tester.state<NavigatorState>(
        find.byType(Navigator).first,
      );
      navigator
          .push(
            MaterialPageRoute<void>(
              builder: (_) => const Scaffold(body: Text('a note')),
            ),
          )
          .ignore();
      await tester.pumpAndSettle();
      navigator.pop();
      await flush(tester);

      // The refresh the pop runs re-reads the same recents. Replacing them
      // with a full-screen spinner for that round trip collapses the scroll
      // extent to zero, and the offset never comes back.
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byType(SearchResultRow), findsWidgets);
      expect(scrollPosition(tester).pixels, 200);

      await teardownPage(tester);
    });

    testWidgets('the keyboard opening does not take the focus it was opened '
        'for', (tester) async {
      tester.view.padding = const FakeViewPadding(bottom: 48);
      addTearDown(tester.view.reset);
      await pumpPage(tester, folderId: notesOnly.id, title: 'Loose notes');
      await openSearch(tester);

      final focusNode = tester
          .widget<TextField>(find.byType(TextField))
          .focusNode!;
      expect(focusNode.hasFocus, isTrue);

      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      tester.view.padding = FakeViewPadding.zero;
      await flush(tester);

      expect(focusNode.hasFocus, isTrue);
      expect(find.byType(TextField), findsOneWidget);

      await teardownPage(tester);
    });
  });

  group('colour labels', () {
    /// Every event both browser BLoCs receive, so a pick can be shown to
    /// dispatch once — and, when nothing changed, not at all. The page's own
    /// BLoCs are the real ones over the real database, so the event is the
    /// only place the "did it change?" decision is visible.
    setUp(events.clear);

    /// Puts every label back so a case that follows sees the rows it seeded.
    ///
    /// `runAsync` because drift answers in real time: an `await` on it from
    /// inside the test's own `FakeAsync` zone never completes.
    Future<void> clearLabels(
      WidgetTester tester,
      List<String> noteIds,
      List<String> folderIds,
    ) {
      return tester.runAsync(() async {
        for (final id in noteIds) {
          await noteService.setNoteLabel(id, ItemLabel.none);
        }
        for (final id in folderIds) {
          await folderService.setFolderLabel(id, ItemLabel.none);
        }
      });
    }

    /// Seeds labels straight through storage, outside the BLoCs, and answers
    /// with the ids it labelled — the rows are found by title because the
    /// suite's fixtures are seeded in `setUpAll` without keeping them.
    Future<List<String>> labelNotes(
      WidgetTester tester,
      String folderId,
      List<String> titles,
      ItemLabel label,
    ) async {
      final ids = <String>[];
      await tester.runAsync(() async {
        final page = await noteService.loadNotesPaginated(
          folderId: folderId,
          pageSize: 50,
        );
        for (final title in titles) {
          final note = page.notes.firstWhere((n) => n.title == title);
          ids.add(note.id);
          if (label != ItemLabel.none) {
            await noteService.setNoteLabel(note.id, label);
          }
        }
      });
      return ids;
    }

    /// The note rows actually on screen, in the order the list drew them.
    ///
    /// Fifteen notes sharing one creation millisecond order by id under the
    /// `updatedDesc` tiebreak, so which titles are above the fold is not
    /// something a test may assume.
    List<NoteRow> visibleNoteRows(WidgetTester tester) =>
        tester.widgetList<NoteRow>(find.byType(NoteRow)).toList();

    /// Labels rows already on screen and lets the reload they trigger land.
    Future<void> labelIds(
      WidgetTester tester,
      List<String> ids,
      ItemLabel label,
    ) async {
      await tester.runAsync(() async {
        for (final id in ids) {
          await noteService.setNoteLabel(id, label);
        }
      });
      await settle(tester);
    }

    ItemLabel ringedValue(WidgetTester tester) =>
        tester.widget<LabelSwatchStrip>(find.byType(LabelSwatchStrip)).value;

    /// A sheet's route animation, then the page's real async work.
    ///
    /// Deliberately not `pumpAndSettle`: a label write ends in a reload, and
    /// the refresh spinner that reload puts on screen never stops animating,
    /// so a settle after one would sit until the test's own timeout.
    Future<void> flushSheet(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
    }

    testWidgets('a row\'s long-press sheet leads with the strip, and only a '
        'changed colour is dispatched', (tester) async {
      final noteId = (await labelNotes(tester, notesOnly.id, [
        'Loose 1',
      ], ItemLabel.red)).single;

      await pumpPage(tester, folderId: notesOnly.id, title: 'Loose notes');
      await tester.longPress(find.text('Loose 1'));
      await flushSheet(tester);

      expect(find.byType(LabelSwatchStrip), findsOneWidget);
      expect(
        tester.getTopLeft(find.byType(LabelSwatchStrip)).dy,
        lessThan(tester.getTopLeft(find.text(l10n.select)).dy),
        reason: 'the strip is the sheet header, above the first action',
      );
      expect(ringedValue(tester), ItemLabel.red);

      events.clear();
      await tester.tap(find.bySemanticsLabel(l10n.labelBlue));
      await flushSheet(tester);

      final dispatched = events.of<SetOptimizedNoteLabel>();
      expect(dispatched, hasLength(1));
      expect(dispatched.single.noteId, noteId);
      expect(dispatched.single.label, ItemLabel.blue);

      // And again, picking the colour the row already wears.
      await tester.longPress(find.text('Loose 1'));
      await flushSheet(tester);
      expect(ringedValue(tester), ItemLabel.blue);

      events.clear();
      await tester.tap(find.bySemanticsLabel(l10n.labelBlue));
      await flushSheet(tester);

      expect(
        events.of<SetOptimizedNoteLabel>(),
        isEmpty,
        reason: 'a pick that changes nothing must not cost a write or a sync',
      );
      expect(find.byType(LabelSwatchStrip), findsNothing);

      await teardownPage(tester);
      await clearLabels(tester, [noteId], const []);
    });

    testWidgets('the bulk sheet rings the selection\'s common label, or none '
        'when they disagree', (tester) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      final rows = visibleNoteRows(tester).take(2).toList();
      expect(rows, hasLength(2));
      final ids = [for (final row in rows) row.metadata.id];
      final titles = [for (final row in rows) row.metadata.title];
      await labelIds(tester, ids, ItemLabel.red);

      await enterSelection(tester);

      // A red note and an unlabelled folder: the two disagree.
      await tester.tap(find.text(titles.first));
      await tester.tap(find.text('Week 1'));
      await flushSheet(tester);
      expect(
        tester.widget<SelectionAppBar>(find.byType(SelectionAppBar)).count,
        2,
      );

      await tester.tap(find.byIcon(Icons.label_outline));
      await flushSheet(tester);

      expect(ringedValue(tester), ItemLabel.none);
      await tester.tapAt(const Offset(400, 8));
      await flushSheet(tester);

      // Now two rows that agree.
      await tester.tap(find.text('Week 1'));
      await tester.tap(find.text(titles.last));
      await flushSheet(tester);

      await tester.tap(find.byIcon(Icons.label_outline));
      await flushSheet(tester);

      expect(
        ringedValue(tester),
        ItemLabel.red,
        reason: 'a uniformly red selection must not open on "no label"',
      );

      await tester.tapAt(const Offset(400, 8));
      await flushSheet(tester);
      await leaveSelection(tester);
      await teardownPage(tester);
      await clearLabels(tester, ids, const []);
    });

    testWidgets('a bulk pick sends one event per kind and leaves selection', (
      tester,
    ) async {
      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      final session = visibleNoteRows(tester).first.metadata;
      final sessionId = session.id;

      await enterSelection(tester);
      await tester.tap(find.text(session.title));
      await tester.tap(find.text('Week 1'));
      await flushSheet(tester);

      await tester.tap(find.byIcon(Icons.label_outline));
      await flushSheet(tester);

      events.clear();
      await tester.tap(find.bySemanticsLabel(l10n.labelGreen));
      await flushSheet(tester);

      final notes = events.of<SetOptimizedNotesLabel>();
      final folders = events.of<SetOptimizedFoldersLabel>();
      expect(notes, hasLength(1));
      expect(notes.single.noteIds, [sessionId]);
      expect(notes.single.label, ItemLabel.green);
      expect(folders, hasLength(1));
      expect(folders.single.folderIds, [grandchild.id]);
      expect(folders.single.label, ItemLabel.green);

      expect(
        find.byType(SelectionActionBar),
        findsNothing,
        reason: 'the pick is the end of the selection, not the start of one',
      );

      await teardownPage(tester);
      await clearLabels(tester, [sessionId], [grandchild.id]);
    });

    testWidgets('the bulk sheet clears the gesture bar even with no keyboard '
        'up', (tester) async {
      // A gesture bar and no keyboard. `FakeViewPadding` is in *physical*
      // pixels, so 96 over the test view's 3x ratio is the 32 dp the sheet
      // has to clear.
      tester.view.viewInsets = FakeViewPadding.zero;
      tester.view.padding = const FakeViewPadding(bottom: 96);
      tester.view.viewPadding = const FakeViewPadding(bottom: 96);
      addTearDown(tester.view.reset);

      await pumpPage(tester, folderId: child.id, title: 'Winter block');
      final session = visibleNoteRows(tester).first.metadata;

      await enterSelection(tester);
      await tester.tap(find.text(session.title));
      await flushSheet(tester);

      await tester.tap(find.byIcon(Icons.label_outline));
      await flushSheet(tester);

      expect(
        find.ancestor(
          of: find.byType(LabelSwatchStrip),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Padding &&
                widget.padding == const EdgeInsets.only(bottom: 32),
          ),
        ),
        findsOneWidget,
        reason:
            'padding by viewInsets alone is this app\'s most-repeated bug — '
            'with no keyboard up it is zero and the strip lands under the '
            'gesture bar',
      );

      await tester.tapAt(const Offset(400, 8));
      await flushSheet(tester);
      await leaveSelection(tester);
      await teardownPage(tester);
    });
  });

  /// Bulk actions used to blink the whole list away.
  ///
  /// Leaving selection mode drops the page's cached row list, and a refresh
  /// used to re-dispatch `LoadFoldersPaginated`, which emits a Loading state
  /// first — so the frame in between rendered the cold-start spinner where
  /// the rows had been, and the scroll offset went with it.
  ///
  /// Declared last on purpose: its fixtures are seeded into `Week 1`, which
  /// every earlier case reads as an empty folder, and the notes it adds move
  /// the descendant counts and the global note count two of them assert on.
  group('bulk actions leave the list where it was', () {
    late Folder bulkParent;

    setUpAll(() async {
      bulkParent = grandchild;
      // Six folders, so a full folder row is still on screen once the list
      // has been scrolled, and enough notes that it can be scrolled at all.
      for (var i = 1; i <= 6; i++) {
        await db.folderDao.createFolder(
          name: 'Bulk folder $i',
          parentId: bulkParent.id,
        );
      }
      for (var i = 1; i <= 18; i++) {
        await noteService.createNote(
          folderId: bulkParent.id,
          title: 'Bulk note $i',
          content: 'seeded',
        );
      }
    });

    /// [settle], with a frame-by-frame assertion that the browser's
    /// cold-start spinner never appears. It is the page's only
    /// [CircularProgressIndicator]: the pull-to-refresh one is built only
    /// while that gesture is running.
    Future<void> settleWithoutSpinner(WidgetTester tester) async {
      for (var i = 0; i < 40; i++) {
        // The first slices hand the real event loop a single turn each, so
        // the frame between a BLoC's first emission and the one that follows
        // its database round trip is actually drawn. A 5 ms slice swallows
        // the pair whole and no test could ever see the spinner.
        await tester.runAsync(
          () => Future<void>.delayed(
            i < 12 ? Duration.zero : const Duration(milliseconds: 5),
          ),
        );
        await tester.pump(const Duration(milliseconds: 16));
        expect(
          find.byType(CircularProgressIndicator),
          findsNothing,
          reason: 'frame ${i + 1} after the bulk action flashed a spinner',
        );
      }
    }

    /// The title of the first row of [T] sitting clear of both bars. Tapping
    /// one that is half under the selection bar or the action bar misses.
    String visibleRowTitle<T extends Widget>(
      WidgetTester tester,
      String Function(T row) titleOf,
    ) {
      for (final element in find.byType(T).evaluate()) {
        final finder = find.byWidget(element.widget);
        final rect = tester.getRect(finder);
        if (rect.top > 80 && rect.bottom < 460) {
          return titleOf(element.widget as T);
        }
      }
      fail('no $T is fully on screen');
    }

    /// Enters selection mode from a list already scrolled to [offset], picks
    /// one folder and one note that are on screen, and answers the titles.
    Future<(String, String)> selectOnePair(
      WidgetTester tester,
      double offset,
    ) async {
      scrollPosition(tester).jumpTo(offset);
      await tester.pumpAndSettle();

      await enterSelection(tester);

      final folderTitle = visibleRowTitle<FolderRow>(
        tester,
        (row) => row.folder.name,
      );
      final noteTitle = visibleRowTitle<NoteRow>(
        tester,
        (row) => row.metadata.title,
      );
      await tester.tap(find.text(folderTitle));
      await tester.pumpAndSettle();
      await tester.tap(find.text(noteTitle));
      await tester.pumpAndSettle();
      return (folderTitle, noteTitle);
    }

    testWidgets('a bulk label shows no spinner and keeps the offset', (
      tester,
    ) async {
      await pumpPage(tester, folderId: bulkParent.id, title: 'Week 1');
      final (folderTitle, noteTitle) = await selectOnePair(tester, 200);

      final before = {
        for (final title in [folderTitle, noteTitle])
          title: tester.getTopLeft(find.text(title)).dy,
      };

      await tester.tap(find.byIcon(Icons.label_outline));
      await tester.pumpAndSettle();

      final seen = <OptimizedFolderState>[];
      final sub = folderBloc.stream.listen(seen.add);
      await tester.tap(find.bySemanticsLabel(l10n.labelGreen));

      await settleWithoutSpinner(tester);
      await tester.runAsync(() => sub.cancel());

      expect(
        seen.whereType<OptimizedFolderLoading>(),
        isEmpty,
        reason:
            'the page has just dropped its optimistic list, so a Loading '
            'state reaching it is the spinner',
      );
      expect(
        scrollPosition(tester).pixels,
        200,
        reason: 'the list comes back to the offset it was labelled at',
      );
      for (final entry in before.entries) {
        expect(
          tester.getTopLeft(find.text(entry.key)).dy,
          moreOrLessEquals(entry.value, epsilon: 1),
          reason: entry.key,
        );
      }
      expect(find.byType(SelectionActionBar), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('a bulk delete shows no spinner and keeps the offset', (
      tester,
    ) async {
      await pumpPage(tester, folderId: bulkParent.id, title: 'Week 1');
      final (folderTitle, noteTitle) = await selectOnePair(tester, 200);

      await tester.tap(find.byIcon(Icons.delete_outline));
      // The dialog waits on the "Confirm before delete" read, a real
      // database round trip (record D24).
      await settle(tester);
      await tester.pumpAndSettle();

      final seen = <OptimizedFolderState>[];
      final sub = folderBloc.stream.listen(seen.add);
      await tester.tap(find.widgetWithText(FilledButton, l10n.delete));

      await settleWithoutSpinner(tester);
      await tester.runAsync(() => sub.cancel());

      expect(
        seen.whereType<OptimizedFolderLoading>(),
        isEmpty,
        reason:
            'the page has just dropped its optimistic list, so a Loading '
            'state reaching it is the spinner',
      );
      expect(
        scrollPosition(tester).pixels,
        200,
        reason: 'the list comes back to the offset it was deleted from',
      );
      expect(find.text(folderTitle), findsNothing);
      expect(find.text(noteTitle), findsNothing);
      expect(find.byType(SelectionActionBar), findsNothing);

      await teardownPage(tester);
    });
  });

  /// The ids an accessibility-tree driver targets. They are a contract with
  /// something outside this repository, so "the control still exists" is not
  /// enough — the id has to be on it.
  group('automation identifiers', () {
    testWidgets('the root page carries its smart rows and search', (
      tester,
    ) async {
      await pumpPage(tester);

      expect(
        find.bySemanticsIdentifier(SemanticsIds.drawerAllNotes),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.drawerRecent),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.searchOpen),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.createFolder),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.createNote),
        findsNothing,
        reason: 'a note cannot live at the root, so that half is the importer',
      );
      // The row's own text survives alongside the id.
      expect(
        find.descendant(
          of: find.bySemanticsIdentifier(SemanticsIds.drawerAllNotes),
          matching: find.text(l10n.allNotes),
        ),
        findsOneWidget,
      );

      await teardownPage(tester);
    });

    testWidgets('a folder page carries the nav pair and both create buttons', (
      tester,
    ) async {
      await pumpPage(tester, folderId: folder.id);

      expect(find.bySemanticsIdentifier(SemanticsIds.navBack), findsOneWidget);
      expect(find.bySemanticsIdentifier(SemanticsIds.navMenu), findsOneWidget);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.createFolder),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.createNote),
        findsOneWidget,
      );

      await teardownPage(tester);
    });

    testWidgets('the search field carries its id once opened', (tester) async {
      await pumpPage(tester);

      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.searchOpen));
      await settle(tester);

      expect(
        find.bySemanticsIdentifier(SemanticsIds.searchField),
        findsOneWidget,
        reason: 'tapping the tagged button has to reach the tagged field',
      );

      await teardownPage(tester);
    });

    testWidgets('the create-folder dialog carries confirm and cancel', (
      tester,
    ) async {
      await pumpPage(tester, folderId: folder.id);

      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.createFolder));
      await tester.pumpAndSettle();

      expect(
        find.bySemanticsIdentifier(SemanticsIds.sheetConfirm),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.sheetCancel),
        findsOneWidget,
      );

      await tester.tap(find.bySemanticsIdentifier(SemanticsIds.sheetCancel));
      await tester.pumpAndSettle();
      await settle(tester);

      await teardownPage(tester);
    });

    testWidgets('a tagged button keeps its id and its label on one node', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPage(tester, folderId: folder.id);

      // What an `adb shell uiautomator dump` shows as one row. A tooltip lands
      // on SemanticsData.tooltip, not label, and Android reads it as the
      // content description — so the Flutter Driver finder for these is
      // ByTooltipMessage, never BySemanticsLabel.
      for (final (identifier, tooltip) in <(String, String)>[
        (SemanticsIds.searchOpen, l10n.searchInFolder),
        (SemanticsIds.createFolder, l10n.newFolder),
      ]) {
        // getSemanticsData() is the merged view — what the platform, and so
        // `uiautomator dump`, actually receives for the node.
        final data = tester
            .getSemantics(find.bySemanticsIdentifier(identifier))
            .getSemanticsData();
        expect(data.identifier, identifier, reason: identifier);
        expect(data.tooltip, tooltip, reason: identifier);
        expect(
          data.hasAction(SemanticsAction.tap),
          isTrue,
          reason: '$identifier must stay tappable on the tagged node',
        );
        expect(
          find.byTooltip(tooltip),
          findsOneWidget,
          reason: 'the driver ByTooltipMessage finder must still resolve it',
        );
      }

      // A row with real text keeps a label, so BySemanticsLabel works there.
      await teardownPage(tester);
      handle.dispose();
    });

    testWidgets('a tagged row keeps a label a BySemanticsLabel finder sees', (
      tester,
    ) async {
      final handle = tester.ensureSemantics();
      await pumpPage(tester);

      final data = tester
          .getSemantics(find.bySemanticsIdentifier(SemanticsIds.drawerAllNotes))
          .getSemanticsData();
      expect(data.identifier, SemanticsIds.drawerAllNotes);
      expect(data.label, contains(l10n.allNotes));
      expect(find.bySemanticsLabel(data.label), findsWidgets);

      await teardownPage(tester);
      handle.dispose();
    });
  });

  group('the import/export listener (D46)', () {
    /// Hands the page [state] as the bloc would, then lets a dialog's or a
    /// bar's route build in.
    Future<void> hear(WidgetTester tester, ImportExportState state) async {
      // ignore: invalid_use_of_visible_for_testing_member
      exportBloc.emit(state);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
    }

    for (final operation in [
      ImportExportOperation.exportCalendar,
      ImportExportOperation.exportText,
    ]) {
      testWidgets('leaves ${operation.name} to the page that started it', (
        tester,
      ) async {
        await pumpPage(tester);
        await hear(tester, ImportExportInProgress(operation));
        expect(find.byType(AlertDialog), findsNothing);

        await hear(
          tester,
          ImportExportFailure(operation: operation, message: 'disk full'),
        );
        expect(find.textContaining('disk full'), findsNothing);
        // Not reset either: the reset is the starting page's too.
        expect(exportBloc.state, isA<ImportExportFailure>());

        await teardownPage(tester);
      });
    }

    testWidgets('still answers the browser\'s own exports', (tester) async {
      await pumpPage(tester);
      await hear(
        tester,
        const ImportExportInProgress(ImportExportOperation.exportNote),
      );
      expect(find.byType(AlertDialog), findsOneWidget);
      expect(find.text(l10n.exportingNote), findsOneWidget);

      await hear(
        tester,
        const ImportExportFailure(
          operation: ImportExportOperation.exportNote,
          message: 'disk full',
        ),
      );
      expect(find.text(l10n.exportingNote), findsNothing);
      expect(find.textContaining('disk full'), findsOneWidget);

      await teardownPage(tester);
    });

    for (final skipped in [0, 2]) {
      testWidgets('an import with $skipped files skipped says so only when '
          'some were', (tester) async {
        await pumpPage(tester);
        await hear(
          tester,
          ImportExportImportSuccess(
            operation: ImportExportOperation.importArchive,
            result: ConvertImportResult(
              foldersImported: 1,
              notesImported: 3,
              notesSkipped: skipped,
            ),
          ),
        );

        expect(find.textContaining(l10n.importedSummary(1, 3)), findsOneWidget);
        expect(
          find.textContaining(l10n.importSkippedFiles(2)),
          skipped == 0 ? findsNothing : findsOneWidget,
        );

        await teardownPage(tester);
      });
    }

    testWidgets('a picker that cannot open says the import failed and asks '
        'the bloc for nothing', (tester) async {
      final picker = FakeFilePicker()
        ..failure = PlatformException(code: 'ENTITLEMENT_NOT_FOUND')
        ..install();
      await pumpPage(tester);
      events.clear();

      await tester.tap(find.byTooltip(l10n.importNoteOrFolder));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(picker.picks, 1);
      expect(tester.takeException(), isNull);
      expect(find.text(l10n.importFileError), findsOneWidget);
      expect(events.of<ImportExportEvent>(), isEmpty);

      await teardownPage(tester);
    });

    for (final (name, failure) in [
      ('a cancelled picker', null),
      (
        'a second tap while the picker opens',
        PlatformException(code: 'already_active'),
      ),
    ]) {
      testWidgets('$name says nothing and asks the bloc for nothing', (
        tester,
      ) async {
        final picker = FakeFilePicker()
          ..failure = failure
          ..install();
        await pumpPage(tester);
        events.clear();

        await tester.tap(find.byTooltip(l10n.importNoteOrFolder));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 300));

        expect(picker.picks, 1);
        expect(tester.takeException(), isNull);
        expect(find.byType(SnackBar), findsNothing);
        expect(events.of<ImportExportEvent>(), isEmpty);

        await teardownPage(tester);
      });
    }
  });

  /// Record D24/D24a: "Confirm before delete" gates the rows' Delete, the
  /// selection bar's and the open folder's own. Its fixtures live in a root
  /// folder of their own, made here, so the deletes below touch nothing an
  /// earlier case counts.
  group('confirm before delete', () {
    late Folder gate;
    late Folder doomedOpen;
    late Folder keptOpen;

    setUpAll(() async {
      gate = await db.folderDao.createFolder(name: 'Delete gate');
      await db.folderDao.createFolder(name: 'Doomed folder', parentId: gate.id);
      doomedOpen = await db.folderDao.createFolder(
        name: 'Doomed open folder',
        parentId: gate.id,
      );
      keptOpen = await db.folderDao.createFolder(
        name: 'Kept open folder',
        parentId: gate.id,
      );
      for (var i = 1; i <= 4; i++) {
        await noteService.createNote(
          folderId: gate.id,
          title: 'Doomed note $i',
          content: 'gone soon',
        );
      }
    });

    setUp(events.clear);

    tearDown(() => settings.setConfirmDelete(true));

    /// Also makes the surface tall enough that the row sheet's last action,
    /// Delete, sits on screen rather than below the default 600 px.
    Future<void> setConfirm(WidgetTester tester, bool value) {
      tester.view.physicalSize = const Size(800, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      return tester.runAsync(() => settings.setConfirmDelete(value));
    }

    /// A sheet's or a dialog's route animation, then the page's real async
    /// work; no `pumpAndSettle`, since the reload a delete ends in can leave
    /// a spinner animating.
    Future<void> flush(WidgetTester tester) async {
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await settle(tester);
    }

    Future<void> deleteFromRow(WidgetTester tester, String title) async {
      await tester.longPress(find.text(title));
      await flush(tester);
      await tester.tap(find.text(l10n.delete).last);
      await flush(tester);
    }

    String noteIdOf(WidgetTester tester, String title) => tester
        .widget<NoteRow>(
          find.ancestor(of: find.text(title), matching: find.byType(NoteRow)),
        )
        .metadata
        .id;

    /// Swaps in a folder service that counts the note-count lookups only
    /// the confirm dialog needs, for the rest of the case.
    _CountingFolderStorageService spyOnCounts() {
      final real = GetIt.I<FolderStorageService>();
      final spy = _CountingFolderStorageService(
        repository: GetIt.I<FolderRepository>(),
      );
      GetIt.I.unregister<FolderStorageService>();
      GetIt.I.registerSingleton<FolderStorageService>(spy);
      addTearDown(() {
        GetIt.I.unregister<FolderStorageService>();
        GetIt.I.registerSingleton<FolderStorageService>(real);
      });
      return spy;
    }

    testWidgets('off: a note row\'s Delete dispatches without a dialog', (
      tester,
    ) async {
      await setConfirm(tester, false);
      await pumpPage(tester, folderId: gate.id, title: 'Delete gate');
      final id = noteIdOf(tester, 'Doomed note 1');

      await deleteFromRow(tester, 'Doomed note 1');

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(l10n.deleteNote), findsNothing);
      expect(events.of<DeleteOptimizedNote>().single.noteId, id);

      await teardownPage(tester);
    });

    testWidgets('on: a note row\'s Delete asks first', (tester) async {
      await setConfirm(tester, true);
      await pumpPage(tester, folderId: gate.id, title: 'Delete gate');

      await deleteFromRow(tester, 'Doomed note 2');

      expect(find.text(l10n.deleteNote), findsOneWidget);
      expect(events.of<DeleteOptimizedNote>(), isEmpty);

      await tester.tap(find.text(l10n.cancel));
      await flush(tester);
      expect(events.of<DeleteOptimizedNote>(), isEmpty);

      await teardownPage(tester);
    });

    testWidgets('off: a folder row\'s Delete skips the count and the dialog', (
      tester,
    ) async {
      await setConfirm(tester, false);
      final spy = spyOnCounts();
      await pumpPage(tester, folderId: gate.id, title: 'Delete gate');

      await deleteFromRow(tester, 'Doomed folder');

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(l10n.deleteFolder), findsNothing);
      expect(find.text(l10n.loadingContent), findsNothing);
      expect(spy.countLookups, 0);
      expect(events.of<DeleteOptimizedFolder>(), hasLength(1));
      expect(events.of<DeleteOptimizedFolder>().single.parentId, gate.id);

      await teardownPage(tester);
    });

    testWidgets('off: the open folder\'s Delete folder dispatches without a '
        'dialog', (tester) async {
      await setConfirm(tester, false);
      final spy = spyOnCounts();
      await pumpPage(tester, folderId: gate.id, title: 'Delete gate');
      await pushFolder(tester, doomedOpen);

      await openMenu(tester);
      await tester.tap(find.text(l10n.deleteFolder));
      await flush(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(l10n.loadingContent), findsNothing);
      expect(spy.countLookups, 0);
      final dispatched = events.of<DeleteOptimizedFolder>().single;
      expect(dispatched.folderId, doomedOpen.id);
      expect(dispatched.parentId, gate.id);
      // It leaves the deleted folder, as the confirmed path does; the pop
      // came after the setting's read, so its transition is still running.
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(OptimizedFolderContentPage), findsOneWidget);
      expect(
        tester
            .widget<OptimizedFolderContentPage>(
              find.byType(OptimizedFolderContentPage),
            )
            .folderId,
        gate.id,
      );

      await teardownPage(tester);
    });

    testWidgets('on: the open folder\'s Delete folder asks first', (
      tester,
    ) async {
      await setConfirm(tester, true);
      final spy = spyOnCounts();
      await pumpPage(tester, folderId: gate.id, title: 'Delete gate');
      await pushFolder(tester, keptOpen);

      await openMenu(tester);
      await tester.tap(find.text(l10n.deleteFolder));
      await flush(tester);

      expect(
        find.text(l10n.deleteFolderConfirm('Kept open folder')),
        findsOneWidget,
      );
      expect(spy.countLookups, 1);
      expect(events.of<DeleteOptimizedFolder>(), isEmpty);

      await tester.tap(find.text(l10n.cancel));
      await flush(tester);
      expect(events.of<DeleteOptimizedFolder>(), isEmpty);

      await teardownPage(tester);
    });

    testWidgets('on: a folder row\'s count that fails takes its loading dialog '
        'down and says so', (tester) async {
      await setConfirm(tester, true);
      final spy = spyOnCounts()..failCounts = true;
      await pumpPage(tester, folderId: gate.id, title: 'Delete gate');

      await deleteFromRow(tester, 'Kept open folder');

      expect(spy.countLookups, 1);
      expect(find.text(l10n.loadingContent), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text(l10n.error('${StateError('count failed')}')),
        findsOneWidget,
      );
      expect(events.of<DeleteOptimizedFolder>(), isEmpty);

      await teardownPage(tester);
    });

    testWidgets('on: the open folder\'s count that fails takes its loading '
        'dialog down and stays on the folder', (tester) async {
      await setConfirm(tester, true);
      final spy = spyOnCounts()..failCounts = true;
      await pumpPage(tester, folderId: gate.id, title: 'Delete gate');
      await pushFolder(tester, keptOpen);

      await openMenu(tester);
      await tester.tap(find.text(l10n.deleteFolder));
      await flush(tester);

      expect(spy.countLookups, 1);
      expect(find.text(l10n.loadingContent), findsNothing);
      expect(find.byType(AlertDialog), findsNothing);
      expect(
        find.text(l10n.error('${StateError('count failed')}')),
        findsOneWidget,
      );
      expect(events.of<DeleteOptimizedFolder>(), isEmpty);
      expect(
        tester
            .widget<OptimizedFolderContentPage>(
              find.byType(OptimizedFolderContentPage).last,
            )
            .folderId,
        keptOpen.id,
      );

      await teardownPage(tester);
    });

    testWidgets('off: Delete selected dispatches without a dialog', (
      tester,
    ) async {
      await setConfirm(tester, false);
      await pumpPage(tester, folderId: gate.id, title: 'Delete gate');
      final id = noteIdOf(tester, 'Doomed note 3');

      await enterSelection(tester);
      await tester.tap(find.text('Doomed note 3'));
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.delete_outline));
      await flush(tester);

      expect(find.byType(AlertDialog), findsNothing);
      expect(find.text(l10n.deleteSelectedConfirm(1)), findsNothing);
      expect(events.of<DeleteOptimizedNotes>().single.noteIds, [id]);

      await teardownPage(tester);
    });

    testWidgets('a second tap on Delete selected does not delete twice', (
      tester,
    ) async {
      await setConfirm(tester, false);
      await pumpPage(tester, folderId: gate.id, title: 'Delete gate');

      await enterSelection(tester);
      await tester.tap(find.text('Doomed note 4'));
      await tester.pumpAndSettle();
      // Both land while the first is still reading the setting.
      await tester.tap(find.byIcon(Icons.delete_outline));
      await tester.tap(find.byIcon(Icons.delete_outline));
      await flush(tester);

      expect(events.of<DeleteOptimizedNotes>(), hasLength(1));

      await teardownPage(tester);
    });
  });

  // Share surfaces §6.7: the look is read once a page holds something
  // shared, so an account that shares nothing never asks for it.
  testWidgets('an account that shares nothing reads no partner look, and '
      'draws no mark', (tester) async {
    var opened = 0;
    final open = PartnerLookReader.openService;
    PartnerLookReader.openService = () async {
      opened++;
      return FakeShareService();
    };
    addTearDown(() => PartnerLookReader.openService = open);

    await pumpPage(tester);
    await pushFolder(tester, child);

    expect(opened, 0);
    expect(find.byIcon(Icons.group_rounded), findsNothing);
    expect(find.byType(UserAvatar), findsNothing);

    await teardownPage(tester);
  });

  // Record §16.9 B3: whether the database is paired rides in the share
  // census the page reads at every load, so no menu or sheet asks before
  // it opens, and a page with a pair stored starts its look reader there.
  group('the share entry follows the census', () {
    late int opened;
    late FakeShareService service;

    const maria = ShareReady(
      ShareAudience(
        id: 'pair-1',
        displayName: 'Maria',
        members: [AppUser(uid: 'maria')],
      ),
    );

    void serve(FakeShareService fake) {
      service = fake;
      opened = 0;
      final open = PartnerLookReader.openService;
      PartnerLookReader.openService = () async {
        opened++;
        return fake;
      };
      addTearDown(() => PartnerLookReader.openService = open);
    }

    /// Stores [pairId], or drops the stored pair, and forgets the census as
    /// start-up's wiring does on every pairing write
    /// (`forgetShareCensusOnPairingWrites`).
    Future<void> storePair(String? pairId) async {
      if (pairId == null) {
        await db.userSettingsDao.deleteValue(SettingsKeys.pairingPairId);
      } else {
        await db.userSettingsDao.setValue(SettingsKeys.pairingPairId, pairId);
      }
      GetIt.I<FolderRepository>().shareCensus.forget();
    }

    tearDown(() => storePair(null));

    testWidgets('paired, nothing shared yet: the reader starts from the load, '
        'and the first menu and row sheet open on one tap with "Share with '
        'Maria"', (tester) async {
      serve(FakeShareService(availability: maria));
      await tester.runAsync(() => storePair('pair-1'));
      await pumpPage(tester, folderId: folder.id, title: 'Training');
      expect(opened, 1, reason: 'from the census the load read, not a tap');

      await openMenu(tester);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.folderMenuShare),
        findsOneWidget,
      );
      expect(find.text('Share with Maria'), findsOneWidget);
      await dismissMenu(tester);

      await tester.longPress(find.byType(FolderRow));
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsIdentifier(SemanticsIds.rowActionShare),
        findsOneWidget,
      );
      expect(opened, 1);

      await teardownPage(tester);
    });

    testWidgets('never paired: nothing asked at launch, on a list build, by '
        'a menu or by a row sheet', (tester) async {
      serve(FakeShareService(availability: maria));
      await pumpPage(tester, folderId: folder.id, title: 'Training');
      await pushFolder(tester, child);

      await openMenu(tester);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.folderMenuShare),
        findsNothing,
      );
      await dismissMenu(tester);
      await tester.longPress(find.byType(FolderRow).first);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsIdentifier(SemanticsIds.rowActionShare),
        findsNothing,
      );
      expect(opened, 0);

      await teardownPage(tester);
    });

    testWidgets('a pair made while the page is open brings the entry, and '
        'the pair ended takes it away', (tester) async {
      serve(FakeShareService(availability: maria));
      await pumpPage(tester, folderId: folder.id, title: 'Training');
      expect(opened, 0);

      await tester.runAsync(() => storePair('pair-1'));
      await settle(tester, rounds: 40);
      expect(opened, 1, reason: 'the census read again says paired');
      await openMenu(tester);
      expect(find.text('Share with Maria'), findsOneWidget);
      await dismissMenu(tester);

      await tester.runAsync(() => storePair(null));
      service.emit(const ShareNotPaired());
      await settle(tester, rounds: 40);
      await openMenu(tester);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.folderMenuShare),
        findsNothing,
      );
      await dismissMenu(tester);

      await teardownPage(tester);
    });
  });

  // Review of the browser's sharing, findings 3–5 (record §16.9 B3): a
  // folder page of an account that never paired builds the ⋮ button it
  // built before sharing existed, and nothing stands between a tap and
  // the menu.
  group('an account that never paired: the ⋮ button it always had', () {
    late int opened;

    void serve(Future<ShareService> Function() open) {
      opened = 0;
      final previous = PartnerLookReader.openService;
      PartnerLookReader.openService = () {
        opened++;
        return open();
      };
      addTearDown(() => PartnerLookReader.openService = previous);
    }

    testWidgets('its own semantics with the move-history badge, its tooltip '
        'on a long-press, the menu on one tap — no share service built', (
      tester,
    ) async {
      serve(() async => FakeShareService());
      final semantics = tester.ensureSemantics();
      final history = GetIt.I<MoveHistoryService>();
      history.addMove(
        itemType: MoveItemType.note,
        itemId: 'moved-note',
        itemName: 'Moved',
        sourceParentId: null,
        sourceParentName: null,
        targetParentId: folder.id,
        targetParentName: folder.name,
      );
      addTearDown(history.clearHistory);
      final showMenu = const DefaultMaterialLocalizations().showMenuTooltip;

      await pumpPage(tester, folderId: folder.id, title: 'Training');

      expect(
        tester.getSemantics(find.byIcon(Icons.more_vert)),
        isSemantics(
          identifier: SemanticsIds.folderMore,
          isButton: true,
          hasTapAction: true,
          tooltip: showMenu,
          label: '1',
        ),
        reason: 'the button itself, its badge spoken with it',
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.folderMore),
        findsOneWidget,
        reason: 'one node: the button, with its id',
      );

      await tester.longPress(find.byIcon(Icons.more_vert));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text(showMenu), findsOneWidget, reason: 'the tooltip');
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(find.text(l10n.sortBy), findsNothing);

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text(l10n.sortBy), findsOneWidget);
      expect(opened, 0, reason: 'nothing asked whether it is paired');
      await dismissMenu(tester);

      semantics.dispose();
      await teardownPage(tester);
    });

    testWidgets('a share service that would never answer cannot leave the '
        'menu dead: nothing is asked before it opens', (tester) async {
      serve(() => Completer<ShareService>().future);
      await pumpPage(tester, folderId: folder.id, title: 'Training');

      for (var tap = 0; tap < 2; tap++) {
        await tester.tap(find.byType(FolderOverflowMenu));
        await tester.pumpAndSettle();
        expect(find.text(l10n.sortBy), findsOneWidget, reason: 'tap $tap');
        await dismissMenu(tester);
      }
      expect(opened, 0);

      await teardownPage(tester);
    });
  });
}

/// The real folder service, counting the note-count lookups a folder delete
/// makes only to word its confirm dialog.
class _CountingFolderStorageService extends FolderStorageService {
  _CountingFolderStorageService({required super.repository});

  int countLookups = 0;

  /// Set, every lookup throws: the read a loading dialog waits on failing.
  bool failCounts = false;

  @override
  Future<int> getNoteCountForDeletion(String folderId) {
    countLookups++;
    if (failCounts) return Future.error(StateError('count failed'));
    return super.getNoteCountForDeletion(folderId);
  }
}

/// Every BLoC event the page dispatched, in order.
class _EventLog extends BlocObserver {
  final List<Object?> events = [];

  void clear() => events.clear();

  List<T> of<T>() => events.whereType<T>().toList(growable: false);

  @override
  void onEvent(Bloc<dynamic, dynamic> bloc, Object? event) {
    events.add(event);
    super.onEvent(bloc, event);
  }
}

/// Records page routes only: the ancestor menu is itself a route, and its
/// dismissal would otherwise read as a navigation.
class _RecordingObserver extends NavigatorObserver {
  final List<Route<dynamic>> pushed = [];
  final List<Route<dynamic>> popped = [];
  final List<Route<dynamic>> removed = [];

  void clear() {
    pushed.clear();
    popped.clear();
    removed.clear();
  }

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) pushed.add(route);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) popped.add(route);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PageRoute) removed.add(route);
  }
}

/// A reorder whose write fails, the way a locked or full database would.
class _FailingReorderService extends MixedReorderService {
  _FailingReorderService({
    required super.folderRepository,
    required super.noteRepository,
  });

  @override
  Future<void> reorderMixed({
    required String? parentId,
    required List<ContentItem> items,
    required bool foldersDescending,
    required bool notesDescending,
    Set<MovableItemKind> windowAtTop = const {},
  }) async => throw StateError('database is locked');
}

/// A reorder whose first write hangs until the case completes [release]
/// (normally, or with an error), and which records each write's
/// `windowAtTop`. Later writes land at once and store nothing.
class _SlowReorderService extends MixedReorderService {
  _SlowReorderService({
    required super.folderRepository,
    required super.noteRepository,
  });

  final release = Completer<void>();
  final calls = <Set<MovableItemKind>>[];

  @override
  Future<void> reorderMixed({
    required String? parentId,
    required List<ContentItem> items,
    required bool foldersDescending,
    required bool notesDescending,
    Set<MovableItemKind> windowAtTop = const {},
  }) {
    calls.add(windowAtTop);
    return calls.length == 1 ? release.future : Future<void>.value();
  }
}

/// The way to a note's chart, recorded: which note it was asked for, and on
/// which context.
class _RecordingChartDoor extends NoteChartDoor {
  final List<({String noteId, String title})> opened = [];
  final List<BuildContext> contexts = [];

  @override
  Future<void> open(
    BuildContext context, {
    required String noteId,
    required String title,
  }) async {
    opened.add((noteId: noteId, title: title));
    contexts.add(context);
  }
}
