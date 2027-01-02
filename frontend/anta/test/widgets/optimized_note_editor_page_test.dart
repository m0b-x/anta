import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart' show Value;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:re_editor/re_editor.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/bloc/optimized_note/optimized_note_bloc.dart';
import 'package:anta/bloc/optimized_note/optimized_note_event.dart';
import 'package:anta/bloc/optimized_note/optimized_note_state.dart';
import 'package:anta/constants/app_constants.dart';
import 'package:anta/constants/app_spacing.dart';
import 'package:anta/controllers/note_chart_door.dart';
import 'package:anta/controllers/note_editor_stats_tracker.dart';
import 'package:anta/controllers/partner_look_reader.dart';
import 'package:anta/controllers/shortcut_applier.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/constants/font_constants.dart';
import 'package:anta/constants/markdown_constants.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/crdt/hlc.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/calendar_appearance.dart';
import 'package:anta/models/counter.dart';
import 'package:anta/models/custom_markdown_shortcut.dart';
import 'package:anta/models/export_format.dart';
import 'package:anta/models/generator_config.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import '../database/support/db_test_support.dart' show openCountedTwin;
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/auth_service.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/folder_search_service.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_bloc.dart';
import 'package:anta/pages/optimized_folder_content_page.dart';
import 'package:anta/services/move_history_service.dart';
import 'package:anta/services/move_history_store.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/note_position_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/sync/app_sync_apply_hooks.dart';
import 'package:anta/services/sync/sync_apply_hooks.dart';
import 'package:anta/utils/markdown_editor_paint_spans.dart';
import 'package:anta/utils/share_leave_voice.dart';
import 'package:anta/widgets/generator_sheet.dart';
import 'package:anta/widgets/label_swatch_strip.dart';
import 'package:anta/widgets/leading_nav_pair.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/note_editor_chrome.dart';
import 'package:anta/widgets/note_overflow_menu.dart';
import 'package:anta/widgets/note_search_bar.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:anta/constants/row_metrics.dart';
import 'package:anta/database/daos/sync_dao.dart';
import 'package:anta/models/app_user.dart';
import 'package:anta/models/share_settings.dart';
import 'package:anta/services/folder_name_index.dart';
import 'package:anta/services/recent_destinations_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/services/sync/open_note_registry.dart';
import 'package:anta/widgets/content_rows.dart';
import 'package:anta/services/body_search_indexer.dart';
import 'package:anta/services/tag_catalog_service.dart';
import 'package:anta/constants/tag_catalog.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/vocabulary_suggestion_bar.dart';

import '../services/support/body_index_support.dart';
import '../support/fake_share_service.dart';
import '../support/mac_layout_variant.dart';

/// The first page-level test in the app.
///
/// What it buys: the editor page resolves five ambient async singletons in
/// `initState` (database, settings, note positions, dev options, vocabulary)
/// and three BLoCs from the tree, and the interesting bugs live in how those
/// *land relative to each other* — which is exactly what a unit test of any
/// one of them cannot see. Two orderings are pinned here (B2: the saved caret
/// survives whichever of content and position arrives last) plus B3 (editor
/// settings edited on a page pushed above this one apply on the way back).
///
/// Harness notes for reuse:
/// - `AppDatabase.getInstance()` needs `path_provider` and `SharedPreferences`
///   mocked; with both in place every singleton binds to the same real
///   database, so nothing has to be faked below the service layer.
/// - drift opens that database with `NativeDatabase.createInBackground`, so
///   its queries complete on a real isolate that `FakeAsync` cannot advance.
///   [settle] hands the real event loop back and then flushes the resulting
///   `setState`s into a frame; `pumpAndSettle` alone never gets there.
/// - The note BLoC is a real one with its `LoadNoteContent` handling
///   suppressed, so the test decides exactly when the content lands.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const folderId = 'folder-1';
  const noteId = 'note-1';
  const content = 'first line\nsecond line\nthird line here\nfourth';

  late Directory tempDir;
  late AppDatabase db;
  late NotePositionService positions;
  late SettingsService settings;
  late NoteRepository noteRepository;
  late NoteStorageService storageService;
  late _ThrowingStorage throwingStorage;
  late _FlakyStorage flakyStorage;
  late FolderSearchService searchService;
  late FolderStorageService folderService;
  late _TestExportService exportService;
  late ImportExportBloc exportBloc;
  late _TestNoteBloc noteBloc;
  late _RecordingBarBloc barBloc;
  late _FlakyCounterBloc counterBloc;
  late _CountingRegistry unsavedWork;

  final metadata = NoteMetadata(
    id: noteId,
    folderId: folderId,
    title: 'Training log',
    preview: 'first line',
    contentLength: content.length,
    chunkCount: 1,
    isCompressed: false,
    createdAt: DateTime(2026, 9, 1),
    updatedAt: DateTime(2026, 9, 1),
  );

  /// A sibling note, for the cases about the app-wide BLoC delivering one
  /// editor's state to another's listener.
  final otherMetadata = NoteMetadata(
    id: 'note-2',
    folderId: folderId,
    title: 'Groceries',
    preview: 'milk',
    contentLength: 4,
    chunkCount: 1,
    isCompressed: false,
    createdAt: DateTime(2026, 9, 1),
    updatedAt: DateTime(2026, 9, 1),
  );

  setUpAll(() async {
    tempDir = await Directory.systemTemp.createTemp('anta_note_editor_page');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
    db = await AppDatabase.getInstance();
    // drift opens lazily; pay for the open (and the device-id file) here
    // rather than inside a `FakeAsync` test body.
    await db.customSelect('SELECT 1').get();
    positions = await NotePositionService.getInstance();
    settings = await SettingsService.getInstance();
    noteRepository = NoteRepository(database: db);
    storageService = NoteStorageService(repository: noteRepository);
    await storageService.initialize();
    // A second service over the same database whose title lookup always
    // throws, for the case about the tap handler's own guard. Built here
    // like every other service: a `testWidgets` body cannot await one.
    throwingStorage = _ThrowingStorage(
      repository: NoteRepository(database: db),
    );
    await throwingStorage.initialize();
    // Over the page's own repository, so the merge announcements it emits
    // are the ones the page hears.
    flakyStorage = _FlakyStorage(repository: noteRepository);
    await flakyStorage.initialize();
    searchService = FolderSearchService(storageService: storageService);
    await searchService.initialize();
    folderService = FolderStorageService(
      repository: FolderRepository(database: db),
    );
    await folderService.initialize();
    // Everything the page's BLoCs need is built here, in real async:
    // inside `testWidgets` the database answers on a background isolate
    // that `FakeAsync` never lets run, so an `await` on one of these in a
    // test body deadlocks rather than failing.
    //
    // The BLoCs themselves live for the whole file rather than per test:
    // the page dispatches to two of them from `dispose`, and the binding
    // unmounts a leftover tree at the *start* of the next test — closing
    // them between tests turns any earlier failure into a confusing
    // "cannot add new events after calling close" cascade.
    noteBloc = _TestNoteBloc(storageService: storageService);
    barBloc = _RecordingBarBloc(
      barService: await MarkdownBarService.getInstance(),
    );
    counterBloc = _FlakyCounterBloc(
      counterService: await CounterService.getInstance(),
    );
    // A real export bloc over the real service, with only the share sheet
    // stubbed out: the editor's share has to reach `shareExport`, which is
    // exactly the call it used to make itself.
    exportService = _TestExportService(
      noteStorage: storageService,
      folderStorage: folderService,
      noteRepository: NoteRepository(database: db),
    );
    exportBloc = ImportExportBloc(service: exportService);
    GetIt.I.registerSingleton<NoteStorageService>(storageService);
    GetIt.I.registerSingleton<FolderStorageService>(folderService);
    // The drawer's avatar badge resolves this during its build, and the bar's
    // menu button can now open that drawer.
    GetIt.I.registerSingleton<AuthService>(NoOpAuthService());
    unsavedWork = _CountingRegistry();
    GetIt.I.registerSingleton<UnsavedWorkRegistry>(unsavedWork);
  });

  tearDownAll(() async {
    await noteBloc.close();
    await barBloc.close();
    await counterBloc.close();
    await exportBloc.close();
    await GetIt.I.reset();
    await db.close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    // A `BlocListener` only fires on a state *change*, so the shared note
    // BLoC has to drop back to its initial state between tests or the
    // second emit of an equal `OptimizedNoteContentLoaded` is a no-op.
    noteBloc.reset();
    await positions.deletePosition(noteId);
    await settings.setShowLineNumbers(false);
    await settings.setLiveMarkdownRendering(true);
    await settings.setHapticFeedback(true);
    // Off by default since 2026-10-30; the stats-strip cases turn it on.
    await settings.setShowStatsBar(SettingsKeys.defaultShowStatsBar);
    // Font sizes are per-database rows, and one case below writes the
    // editor's; clear both so the next test starts at the default.
    await db.userSettingsDao.deleteValue(SettingsKeys.editorFontSize);
    await db.userSettingsDao.deleteValue(SettingsKeys.previewFontSize);
  });

  /// Lets the page's real async work finish, then flushes whatever
  /// `setState`s it produced into frames. Both halves are needed: the
  /// database answers on a background isolate (real time only), and the
  /// widget tree advances only on `pump` (fake time only). One round
  /// carries roughly one round trip, so a chain of sequential reads needs
  /// several — the settings bundle is one statement now, but the money
  /// config, the colour palette and the stored position still queue up
  /// behind it. Prefer [settleUntil] over guessing a count.
  Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(const Duration(milliseconds: 5));
    }
  }

  /// [settle], stopping as soon as [ready] holds. Use it whenever the
  /// assertion is about something the page reaches asynchronously, so the
  /// test does not depend on a guessed round count.
  Future<void> settleUntil(WidgetTester tester, bool Function() ready) async {
    for (var i = 0; i < 200; i++) {
      if (ready()) return;
      await settle(tester, rounds: 1);
    }
    fail('the awaited condition never held');
  }

  /// Runs the registry's flush, as a quit does, and returns when it is done.
  Future<void> flushUnsavedWork(WidgetTester tester) async {
    var done = false;
    unawaited(unsavedWork.flushAll().then((_) => done = true));
    await settleUntil(tester, () => done);
  }

  /// Unmounts the page before the test body ends. The editor keeps a cursor
  /// blink timer and the page an auto-save interval timer; both are cancelled
  /// by `dispose`, and leaving either running trips the binding's
  /// pending-timer check.
  Future<void> teardownPage(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  /// Seeds the note's stored position. A database *write* is a drift
  /// transaction on the background isolate, so it can only run through
  /// [WidgetTester.runAsync] — awaiting one directly inside `testWidgets`
  /// deadlocks in `FakeAsync` rather than failing.
  Future<void> savePosition(
    WidgetTester tester,
    int lineIndex,
    int columnOffset,
  ) {
    return tester.runAsync(
      () => positions.savePosition(
        noteId,
        NotePositionData(
          isPreviewMode: false,
          previewScrollProgress: 0.0,
          editorLineIndex: lineIndex,
          editorColumnOffset: columnOffset,
        ),
      ),
    );
  }

  /// `skipOffstage: false` because pushing a route above the page moves it
  /// into the overlay's offstage half, which the default finder skips.
  final editorFinder = find.byType(ModernEditorWrapper, skipOffstage: false);

  ModernEditorWrapper editorOf(WidgetTester tester) =>
      tester.widget<ModernEditorWrapper>(editorFinder);

  /// The wrapper's `State` object. Identity is the remount test (B4): a
  /// changed `ValueKey` gives the editor a brand-new `State`, and with it
  /// a fresh `CodeEditor` torn down mid-initialization.
  State<ModernEditorWrapper> editorStateOf(WidgetTester tester) =>
      tester.state<State<ModernEditorWrapper>>(editorFinder);

  /// The caret's line, or -1 while the page is still on its loading
  /// placeholder and no editor exists to ask.
  int caretLine(WidgetTester tester) => editorFinder.evaluate().isEmpty
      ? -1
      : editorOf(tester).controller.selection.baseIndex;

  /// Mounts the page over a real navigator (so a route can be pushed above
  /// it) with the real observer `didPopNext` rides on.
  Future<void> pumpPage(WidgetTester tester) async {
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
          BlocProvider<MarkdownBarBloc>.value(value: barBloc),
          BlocProvider<CounterBloc>.value(value: counterBloc),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [AppNavigator.routeObserver],
          home: const OptimizedNoteEditorPage(
            folderId: folderId,
            noteId: noteId,
          ),
        ),
      ),
    );
  }

  /// Mounts the page and hands it the note's text, returning the editor's
  /// controller once both have landed.
  Future<CodeLineEditingController> loadNote(WidgetTester tester) async {
    await pumpPage(tester);
    noteBloc.emitContentLoaded(metadata, content);
    await tester.pump();
    await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
    await settle(tester);
    return editorOf(tester).controller;
  }

  /// [pumpPage] for a note that exists in the database. The reload cases
  /// read their note back through the service, so a metadata-only
  /// stand-in has nothing to read; everything else about the mount is
  /// [pumpPage]'s.
  Future<void> pumpPageFor(WidgetTester tester, NoteMetadata note) async {
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
          BlocProvider<MarkdownBarBloc>.value(value: barBloc),
          BlocProvider<CounterBloc>.value(value: counterBloc),
        ],
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          navigatorObservers: [AppNavigator.routeObserver],
          home: OptimizedNoteEditorPage(
            folderId: note.folderId,
            noteId: note.id,
            metadata: note,
          ),
        ),
      ),
    );
  }

  /// The page's app bar, whose `hasChanges` is the dirty indicator the save
  /// coordinator publishes.
  NoteAppBar appBar(WidgetTester tester) =>
      tester.widget<NoteAppBar>(find.byType(NoteAppBar, skipOffstage: false));

  /// The visible-column mapping the tap groups below address. The page
  /// (unlike the bare wrapper suites) renders through the markdown span
  /// builder, so a `[[title]]`'s brackets are concealed to ~0 width: the
  /// *visible* columns are what geometry can address, and the title's own
  /// glyphs start one visible column past `see `. Every tap lands in the
  /// middle of the rendered title, which is the whole tap zone, so the
  /// exact source offset it resolves to does not matter.
  const lineBox = FontConstants.defaultFontSize * MarkdownConstants.lineHeight;

  Offset visiblePoint(WidgetTester tester, int line, double column) {
    final origin = tester.getTopLeft(
      find.byType(CodeEditor, skipOffstage: false).first,
    );
    return origin +
        Offset(
          AppSpacing.lg + column * FontConstants.defaultFontSize,
          AppSpacing.lg + line * lineBox + lineBox / 2,
        );
  }

  NoteMetadata metadataFor(String text) => NoteMetadata(
    id: noteId,
    folderId: folderId,
    title: 'Training log',
    preview: text,
    contentLength: text.length,
    chunkCount: 1,
    isCompressed: false,
    createdAt: DateTime(2026, 9, 1),
    updatedAt: DateTime(2026, 9, 1),
  );

  /// Loads [text] into the page and parks the caret on line 1, so line 0
  /// — which carries the link in every case — is never the reveal line.
  Future<CodeLineEditingController> loadAndPark(
    WidgetTester tester,
    String text,
  ) async {
    await pumpPage(tester);
    noteBloc.emitContentLoaded(metadataFor(text), text);
    await tester.pump();
    await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
    await settle(tester);
    final controller = editorOf(tester).controller;
    controller.selection = const CodeLineSelection.collapsed(
      index: 1,
      offset: 0,
    );
    await tester.pump();
    return controller;
  }

  Finder pages() => find.byType(OptimizedNoteEditorPage, skipOffstage: false);

  /// Pops whatever the tap pushed, so the next test starts on one page.
  Future<void> popPushed(WidgetTester tester) async {
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  group('B2 — the saved position survives either load order', () {
    testWidgets('a long note shows its stored line in the editor\'s first '
        'frame', (tester) async {
      const int storedLine = 300;
      final longContent = List.generate(400, (i) => 'line $i').join('\n');
      await savePosition(tester, storedLine, 2);

      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadata, longContent);
      await tester.pump();
      // Stop on the first frame the editor exists: the mount gate waits
      // for the stored position, and the restore arms the fork's
      // layout-time centring before that frame is built, so this frame's
      // own layout must already sit on the stored line — no frame ever
      // paints the top of the note and jumps.
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);

      final render = CodeFieldRenderForTesting.of(
        tester.renderObject(find.byType(CodeEditor)),
      );
      expect(render.displayedLineIndices, contains(storedLine));
      expect(
        editorOf(tester).scrollController.verticalScroller.position.pixels,
        greaterThan(0.0),
      );
      expect(editorOf(tester).controller.selection.baseIndex, storedLine);
      expect(editorOf(tester).controller.selection.baseOffset, 2);
      await teardownPage(tester);
    });

    testWidgets('the body is blank while loading and appears fully formed '
        'in one frame', (tester) async {
      await pumpPage(tester);

      // Nothing has landed: no half-built chrome — no toolbar built from
      // default settings, no stats bar — just the blank body.
      expect(find.byType(MarkdownBar, skipOffstage: false), findsNothing);
      expect(editorFinder, findsNothing);

      // Everything but the content settles; the body must still be blank,
      // because the toolbar would otherwise reflow when the editor lands.
      await settle(tester);
      expect(find.byType(MarkdownBar, skipOffstage: false), findsNothing);
      expect(editorFinder, findsNothing);

      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);

      // The frame the editor first exists in already carries the toolbar
      // — the bar bloc's answer is part of the mount gate, so the two
      // never arrive in different frames.
      expect(find.byType(MarkdownBar, skipOffstage: false), findsOneWidget);
      // And it arrives through the fade, not a hard swap.
      expect(
        find.ancestor(of: editorFinder, matching: find.byType(FadeTransition)),
        findsWidgets,
      );
      await teardownPage(tester);
    });

    testWidgets('content lands before the saved position', (tester) async {
      await savePosition(tester, 2, 6);

      await pumpPage(tester);

      // No `settle` yet: nothing the page awaited has resolved, so the
      // position is still in flight when the content arrives.
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      // The editor deliberately does not exist yet — its `ValueKey`
      // depends on a setting that has not landed (B4) — so wait for the
      // mount rather than reading the controller through the tree.
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      expect(editorOf(tester).controller.text, content);
      final mounted = editorStateOf(tester);

      await settleUntil(tester, () => caretLine(tester) == 2);

      final selection = editorOf(tester).controller.selection;
      expect(selection.baseIndex, 2);
      expect(selection.baseOffset, 6);

      // And it was mounted exactly once: everything the first frame's key
      // depends on had already landed.
      await settle(tester);
      expect(identical(editorStateOf(tester), mounted), isTrue);
      await teardownPage(tester);
    });

    testWidgets('live rendering off: the editor still mounts once', (
      tester,
    ) async {
      await tester.runAsync(() => settings.setLiveMarkdownRendering(false));

      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);

      // The stored flag picks the key, and it picks it on the first
      // frame the editor exists — never `editor-md` first and then this.
      expect(editorOf(tester).key, const ValueKey('editor'));
      final mounted = editorStateOf(tester);

      await settle(tester);
      expect(editorOf(tester).key, const ValueKey('editor'));
      expect(identical(editorStateOf(tester), mounted), isTrue);
      await teardownPage(tester);
    });

    testWidgets('the saved position lands before the content', (tester) async {
      await savePosition(tester, 3, 4);

      await pumpPage(tester);

      // The position resolves while the page is still on its loading
      // placeholder — there is no editor yet, so the restore has to wait
      // for the content rather than clamp itself against an empty
      // document.
      await settle(tester);
      expect(editorFinder, findsNothing);

      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settleUntil(tester, () => caretLine(tester) == 3);

      final selection = editorOf(tester).controller.selection;
      expect(selection.baseIndex, 3);
      expect(selection.baseOffset, 4);
      await teardownPage(tester);
    });

    testWidgets('a restored position is consumed exactly once', (tester) async {
      await savePosition(tester, 1, 3);

      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settleUntil(tester, () => caretLine(tester) == 1);

      final controller = editorOf(tester).controller;
      expect(controller.selection.baseIndex, 1);

      // Park the caret somewhere else, then drive the content-loaded
      // listener a second time (through `reset`, because a BLoC never
      // re-emits an equal state). `_pendingPosition` was nulled on
      // consume, so nothing should drag the caret back to line 1.
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 2,
      );
      noteBloc.reset();
      await tester.pump();
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settle(tester);

      expect(controller.selection.baseIndex, isNot(1));
      expect(controller.selection.baseIndex, 0);
      await teardownPage(tester);
    });

    testWidgets('a note with no saved position keeps the caret at the top', (
      tester,
    ) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settle(tester);

      final selection = editorOf(tester).controller.selection;
      expect(selection.baseIndex, 0);
      expect(selection.baseOffset, 0);
      await teardownPage(tester);
    });
  });

  group('P2 — Enter on a list line', () {
    // 700 lines is three 256-line segments, so the structural edit has
    // untouched segments on both sides of the one it splits.
    const documentLines = 700;
    const listLine = 300;
    const emptyItemLine = 400;

    final longContent = List<String>.generate(documentLines, (i) {
      if (i == listLine) return '- squat 5x5';
      if (i == emptyItemLine) return '- ';
      return 'plain line $i';
    }).join('\n');

    final longMetadata = NoteMetadata(
      id: noteId,
      folderId: folderId,
      title: 'Training log',
      preview: 'plain line 0',
      contentLength: longContent.length,
      chunkCount: 1,
      isCompressed: false,
      createdAt: DateTime(2026, 9, 1),
      updatedAt: DateTime(2026, 9, 1),
    );

    List<List<CodeLine>> backingLists(CodeLineEditingController controller) => [
      for (final segment in controller.codeLines.segments) segment.codeLines,
    ];

    Future<CodeLineEditingController> loadLongNote(WidgetTester tester) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(longMetadata, longContent);
      await tester.pump();
      await settle(tester);
      final controller = editorOf(tester).controller;
      expect(controller.codeLines.length, documentLines);
      expect(controller.codeLines.segments, hasLength(3));
      return controller;
    }

    testWidgets('continues the list prefix onto the new line', (tester) async {
      final controller = await loadLongNote(tester);
      final before = backingLists(controller);

      controller.selection = CodeLineSelection.collapsed(
        index: listLine,
        offset: '- squat 5x5'.length,
      );
      await tester.pump();

      controller.applyNewLine();
      await settle(tester, rounds: 4);

      expect(controller.codeLines.length, documentLines + 1);
      expect(controller.codeLines[listLine].text, '- squat 5x5');
      expect(controller.codeLines[listLine + 1].text, '- ');
      expect(controller.codeLines[listLine + 2].text, 'plain line 301');
      expect(controller.selection.baseIndex, listLine + 1);
      expect(controller.selection.baseOffset, 2);

      // The split rebuilds only the segment line 300 sat in (into a head
      // and a tail); the segments before and after it are carried over by
      // reference, which is what the incremental line index reads as
      // "nothing to re-render here".
      final after = backingLists(controller);
      expect(after, hasLength(4));
      expect(identical(after.first, before.first), isTrue);
      expect(identical(after.last, before.last), isTrue);
      expect(identical(after[1], before[1]), isFalse);
      expect(identical(after[2], before[1]), isFalse);

      await teardownPage(tester);
    });

    testWidgets('the continuation is part of the Enter undo step', (
      tester,
    ) async {
      final controller = await loadLongNote(tester);

      controller.selection = CodeLineSelection.collapsed(
        index: listLine,
        offset: '- squat 5x5'.length,
      );
      await tester.pump();

      controller.applyNewLine();
      await settle(tester, rounds: 4);
      expect(controller.codeLines[listLine + 1].text, '- ');

      controller.undo();
      await tester.pump();

      expect(controller.codeLines.length, documentLines);
      expect(controller.codeLines[listLine].text, '- squat 5x5');
      expect(controller.codeLines[listLine + 1].text, 'plain line 301');

      await teardownPage(tester);
    });

    testWidgets('Enter on an empty item drops the item line', (tester) async {
      final controller = await loadLongNote(tester);
      final before = backingLists(controller);

      controller.selection = const CodeLineSelection.collapsed(
        index: emptyItemLine,
        offset: 2,
      );
      await tester.pump();

      controller.applyNewLine();
      await settle(tester, rounds: 4);

      expect(controller.codeLines.length, documentLines);
      expect(controller.codeLines[emptyItemLine].text, '');
      expect(controller.codeLines[emptyItemLine + 1].text, 'plain line 401');
      expect(controller.selection.baseIndex, emptyItemLine);
      expect(controller.selection.baseOffset, 0);

      // The split and the removal together rebuild only the segment line
      // 400 sat in: `removeLine`'s `sublines` head re-owns it and `addFrom`
      // merges the 1-line remainder plus the split tail into it, while the
      // segments on either side are carried over by reference. A full-text
      // re-parse would hand back three brand-new lists instead.
      final after = backingLists(controller);
      expect(after, hasLength(3));
      expect(identical(after.first, before.first), isTrue);
      expect(identical(after.last, before.last), isTrue);
      expect(identical(after[1], before[1]), isFalse);

      await teardownPage(tester);
    });

    testWidgets('dropping the empty item is part of the Enter undo step', (
      tester,
    ) async {
      final controller = await loadLongNote(tester);

      controller.selection = const CodeLineSelection.collapsed(
        index: emptyItemLine,
        offset: 2,
      );
      await tester.pump();

      controller.applyNewLine();
      await settle(tester, rounds: 4);
      expect(controller.codeLines[emptyItemLine].text, '');

      controller.undo();
      await tester.pump();

      expect(controller.codeLines.length, documentLines);
      expect(controller.codeLines[emptyItemLine].text, '- ');
      expect(controller.codeLines[emptyItemLine + 1].text, 'plain line 401');

      await teardownPage(tester);
    });
  });

  group('B5 — the page writes settings through SettingsService', () {
    testWidgets('a font-size tap writes only the editor row', (tester) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      expect(editorOf(tester).editorFontSize, FontConstants.defaultFontSize);

      // Driven through the toolbar's own callback rather than a tap: the
      // bar's font buttons live behind a horizontal scroll view whose
      // layout is not what this case is about.
      tester
          .widget<MarkdownBar>(find.byType(MarkdownBar, skipOffstage: false))
          .onIncreaseFontSize();
      await tester.pump();

      // The editor sees the new size immediately — the controller updates
      // its value before the (debounced) write.
      expect(editorOf(tester).editorFontSize, 18.0);

      // Two clocks to get past: the write's debounce timer was started
      // inside the test's fake clock, and the statement it then issues
      // completes on drift's background isolate, which only real time
      // advances.
      await tester.pump(
        SettingsService.defaultWriteDebounce + const Duration(milliseconds: 50),
      );
      await settle(tester);

      expect(await tester.runAsync(settings.getEditorFontSize), 18.0);
      // And only that row: zooming the editor must never write the
      // preview's size (B5's other half — the page used to write both).
      expect(
        await tester.runAsync(
          () => db.userSettingsDao.getValue(SettingsKeys.previewFontSize),
        ),
        isNull,
      );
      await teardownPage(tester);
    });
  });

  group('toolbar shortcuts land under the page\'s own guards', () {
    const listContent = 'first line\n- squat 5x5\nthird line';

    final listMetadata = NoteMetadata(
      id: noteId,
      folderId: folderId,
      title: 'Training log',
      preview: 'first line',
      contentLength: listContent.length,
      chunkCount: 1,
      isCompressed: false,
      createdAt: DateTime(2026, 9, 1),
      updatedAt: DateTime(2026, 9, 1),
    );

    /// A plain symmetric wrapper: with an empty selection the applier
    /// toggles the pair in with the caret between.
    CustomMarkdownShortcut wrapper(String text) => CustomMarkdownShortcut(
      id: 'test-wrap',
      label: 'test',
      iconCodePoint: 0xe000,
      iconFontFamily: 'MaterialIcons',
      beforeText: text,
      afterText: text,
    );

    /// A one-sided insert: the applier resolves it to [text] alone, so it
    /// is the simplest shortcut that goes through the resolved insert.
    CustomMarkdownShortcut insert(String text) => CustomMarkdownShortcut(
      id: 'test-insert',
      label: 'test',
      iconCodePoint: 0xe000,
      iconFontFamily: 'MaterialIcons',
      beforeText: text,
      afterText: '',
    );

    /// One of the H menu's items: the level is spelled by its marker.
    CustomMarkdownShortcut headerLevel(int level) => CustomMarkdownShortcut(
      id: 'header_level_$level',
      label: 'H$level',
      iconCodePoint: 0xe000,
      iconFontFamily: 'MaterialIcons',
      beforeText: '${'#' * level} ',
      afterText: '',
      insertType: 'header',
    );

    /// Fires the toolbar's own callback, the way B5 drives the font
    /// buttons — the bar's shortcut row is behind a horizontal scroll
    /// view whose layout is not what these cases are about.
    void press(WidgetTester tester, CustomMarkdownShortcut shortcut) {
      tester
          .widget<MarkdownBar>(find.byType(MarkdownBar, skipOffstage: false))
          .onShortcutPressed(shortcut);
    }

    Future<CodeLineEditingController> loadListNote(WidgetTester tester) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(listMetadata, listContent);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      return editorOf(tester).controller;
    }

    testWidgets('the insert is one undo step, not merged into the typing', (
      tester,
    ) async {
      final controller = await loadListNote(tester);

      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 'first line'.length,
      );
      controller.replaceSelection(' typed');
      await tester.pump();
      expect(controller.codeLines[0].text, 'first line typed');

      press(tester, wrapper('**'));
      await settle(tester, rounds: 3);
      expect(controller.codeLines[0].text, 'first line typed****');
      expect(
        controller.selection,
        const CodeLineSelection.collapsed(
          index: 0,
          offset: 'first line typed**'.length,
        ),
        reason: 'the caret lands between the pair',
      );

      controller.undo();
      await tester.pump();

      expect(
        controller.codeLines[0].text,
        'first line typed',
        reason: 'one undo reverts the shortcut, not the burst before it',
      );
      await teardownPage(tester);
    });

    testWidgets('the edit tracker never sees the insert as a typed Enter', (
      tester,
    ) async {
      final controller = await loadListNote(tester);

      // A one-newline insert at the end of a list line is exactly the
      // shape the tracker's Enter branch continues a list on: growth of
      // one, caret parked at column 0 of the new line, a list item above
      // it. Only the tracker's guard tells the two apart — and while the
      // insert landed in a microtask after the guard had been lowered, it
      // did not.
      controller.selection = const CodeLineSelection.collapsed(
        index: 1,
        offset: '- squat 5x5'.length,
      );
      await tester.pump();

      press(tester, insert('\n'));
      await settle(tester, rounds: 3);

      expect(controller.codeLines.length, 4);
      expect(controller.codeLines[1].text, '- squat 5x5');
      expect(
        controller.codeLines[2].text,
        '',
        reason: 'a shortcut insert is not an Enter: no list marker follows',
      );
      expect(controller.codeLines[3].text, 'third line');
      await teardownPage(tester);
    });

    testWidgets('the header shortcut cycles the caret line', (tester) async {
      final controller = await loadListNote(tester);

      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 0,
      );
      await tester.pump();

      // The bar's own button: it carries `# ` like the H1 menu item, but
      // it is the cycling one.
      const button = CustomMarkdownShortcut(
        id: 'default_header',
        label: 'header',
        iconCodePoint: 0xe000,
        iconFontFamily: 'MaterialIcons',
        beforeText: '# ',
        afterText: '',
        insertType: 'header',
      );
      press(tester, button);
      await settle(tester, rounds: 3);
      expect(controller.codeLines[0].text, '# first line');

      press(tester, button);
      await settle(tester, rounds: 3);
      expect(controller.codeLines[0].text, '## first line');
      expect(controller.codeLines[1].text, '- squat 5x5');
      await teardownPage(tester);
    });

    testWidgets('H3 picked on plain text gives a level-3 heading', (
      tester,
    ) async {
      final controller = await loadListNote(tester);

      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 5,
      );
      await tester.pump();

      press(tester, headerLevel(3));
      await settle(tester, rounds: 3);

      expect(controller.codeLines[0].text, '### first line');
      expect(
        controller.selection,
        const CodeLineSelection.collapsed(index: 0, offset: 9),
        reason: 'the caret keeps its place in the text',
      );
      await teardownPage(tester);
    });

    testWidgets('H3 picked on an H3 line removes the heading', (tester) async {
      final controller = await loadListNote(tester);

      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 0,
      );
      await tester.pump();

      press(tester, headerLevel(3));
      await settle(tester, rounds: 3);
      expect(controller.codeLines[0].text, '### first line');

      press(tester, headerLevel(3));
      await settle(tester, rounds: 3);
      expect(controller.codeLines[0].text, 'first line');
      await teardownPage(tester);
    });

    testWidgets('the H menu checks a setext heading and its pick removes it', (
      tester,
    ) async {
      final controller = await loadListNote(tester);
      controller.text = 'Week 3\n---\nafter';
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 2,
      );
      await tester.pump();
      int? checked() => tester
          .widget<MarkdownBar>(find.byType(MarkdownBar, skipOffstage: false))
          .currentHeadingLevel!();
      expect(checked(), 2);

      press(tester, headerLevel(2));
      await settle(tester, rounds: 3);
      expect(controller.text, 'Week 3\nafter');
      expect(checked(), isNull);
      await teardownPage(tester);
    });

    testWidgets('the H menu reads a setext pair only where it is a heading', (
      tester,
    ) async {
      final controller = await loadListNote(tester);
      int? checkedAt(String text, int index) {
        controller.text = text;
        controller.selection = CodeLineSelection.collapsed(
          index: index,
          offset: 0,
        );
        return tester
            .widget<MarkdownBar>(find.byType(MarkdownBar, skipOffstage: false))
            .currentHeadingLevel!();
      }

      await tester.pump();
      expect(checkedAt('Week 3\n===\nafter', 1), 1, reason: 'the underline');
      expect(checkedAt('```\nWeek 3\n---\n```', 1), isNull);
      expect(checkedAt('%%\nWeek 3\n---\n%%', 1), isNull);
      expect(checkedAt('---\ntags: a\n---\n# H', 1), isNull);
      expect(checkedAt('---\ntags: a\n---\n# H', 2), isNull);
      // S2 C5 / U1 C15 — the editor's own reader: a fenced `#` line is
      // code, and a text line past the render cap draws no heading.
      expect(checkedAt('```\n# x\n```', 1), isNull);
      expect(checkedAt('${'a' * 5000}\n===\nafter', 1), isNull);
      expect(checkedAt('${'a' * 5000}\n===\nafter', 0), isNull);
      await teardownPage(tester);
    });

    testWidgets('a level picked on a fenced # line is inert; a capped '
        'underline takes an ATX run', (tester) async {
      final controller = await loadListNote(tester);
      final long = 'a' * 5000;
      for (final (text, index, after) in [
        ('```\n# x\n```', 1, '```\n# x\n```'),
        ('$long\n===\nafter', 1, '$long\n## ===\nafter'),
      ]) {
        controller.text = text;
        controller.selection = CodeLineSelection.collapsed(
          index: index,
          offset: 0,
        );
        await tester.pump();
        press(tester, headerLevel(2));
        await settle(tester, rounds: 3);
        expect(controller.text, after, reason: text.substring(0, 3));
      }
      await teardownPage(tester);
    });

    testWidgets('a list shortcut toggles the line marker as one undo step', (
      tester,
    ) async {
      final controller = await loadListNote(tester);

      // Mid-line on the bullet item: the checkbox swaps the marker at the
      // line start instead of landing at the caret.
      controller.selection = const CodeLineSelection.collapsed(
        index: 1,
        offset: '- squat'.length,
      );
      await tester.pump();

      const checkbox = CustomMarkdownShortcut(
        id: 'default_checkbox',
        label: 'Checkbox',
        iconCodePoint: 0xe000,
        iconFontFamily: 'MaterialIcons',
        beforeText: '- [ ] ',
        afterText: '',
        isDefault: true,
      );
      press(tester, checkbox);
      await settle(tester, rounds: 3);
      expect(controller.codeLines[1].text, '- [ ] squat 5x5');

      press(tester, checkbox);
      await settle(tester, rounds: 3);
      expect(controller.codeLines[1].text, 'squat 5x5');

      controller.undo();
      await tester.pump();
      expect(
        controller.codeLines[1].text,
        '- [ ] squat 5x5',
        reason: 'one undo reverts one toggle',
      );
      await teardownPage(tester);
    });
  });

  group('#tag suggestions', () {
    late Folder tagFolder;
    late NoteMetadata tagged;

    setUp(() async {
      // Plain `async`, as the wiki group's: outside the fake clock a drift
      // round trip simply completes. The catalog reads the ledger the body
      // index drain writes, so the tag is drained in, never faked.
      TagCatalogService.reset();
      tagFolder = await db.folderDao.createFolder(name: 'Tagged');
      tagged = await storageService.createNote(
        folderId: tagFolder.id,
        title: 'Leg day',
        content: 'squats #legday',
      );
      await BodySearchIndexer(
        database: db,
        scheduler: inlineBodyIndexScheduler,
      ).drain();
    });

    tearDown(() async {
      TagCatalogService.reset();
      await db.noteDao.hardDeleteNote(tagged.id);
      await db.folderDao.hardDeleteFolder(tagFolder.id);
    });

    Finder bar() => find.byType(VocabularySuggestionBar, skipOffstage: false);

    List<String> offered(WidgetTester tester) => [
      for (final candidate
          in tester.widget<VocabularySuggestionBar>(bar()).session.suggestions)
        candidate.term,
    ];

    /// The caret at the end of the note's last line, `fourth`.
    void caretAtEnd(CodeLineEditingController controller) {
      controller.selection = CodeLineSelection.collapsed(
        index: 3,
        offset: controller.codeLines[3].text.length,
      );
    }

    testWidgets('typing #le offers the catalog\'s tag in the toolbar\'s '
        'box, and a tap writes it as one undo step', (tester) async {
      final controller = await loadNote(tester);
      final toolbar = tester.getSize(
        find.byType(MarkdownBar, skipOffstage: false),
      );
      caretAtEnd(controller);
      controller.replaceSelection(' #le');
      await tester.pump();
      // The catalog opens off the mount, never ahead of it.
      await settleUntil(tester, () => bar().evaluate().isNotEmpty);

      // Other cases' notes share this database; this one's tag is the pin.
      expect(offered(tester), contains('#legday'));
      expect(
        tester.getSize(find.byType(MarkdownBar, skipOffstage: false)),
        toolbar,
        reason: 'a session never moves the editor',
      );

      await tester.tap(
        find.descendant(
          of: bar(),
          matching: find.text('#legday', findRichText: true),
        ),
      );
      await settle(tester, rounds: 3);
      expect(controller.codeLines[3].text, 'fourth #legday ');
      expect(bar(), findsNothing);

      controller.undo();
      await tester.pump();
      expect(
        controller.codeLines[3].text,
        'fourth #le',
        reason: 'one undo reverts the completion, not the typing before it',
      );
      await teardownPage(tester);
    });

    testWidgets('a heading typed key by key never opens it; `#L` is a tag '
        'until a space after the # makes it a heading', (tester) async {
      final controller = await loadNote(tester);
      caretAtEnd(controller);

      /// Types [keys] one character at a time, asserting the bar after
      /// each: [open] says which of them leave it showing.
      Future<void> typeKeys(String keys, {required Set<String> open}) async {
        for (final key in keys.split('')) {
          controller.replaceSelection(key);
          await settle(tester, rounds: 3);
          expect(
            bar(),
            open.contains(key) ? findsOneWidget : findsNothing,
            reason: '"${controller.codeLines.last.text}"',
          );
        }
      }

      controller.replaceSelection('\n');
      // Let the catalog land first, so "shut" below is the grammar's.
      await settleUntil(
        tester,
        () => TagCatalog.all.any((tag) => tag.tag == 'legday'),
      );

      // A heading, typed the way a person types one: `#`, the space, then
      // the title. The bar never shows.
      await typeKeys('# Legs', open: const {});
      expect(controller.codeLines[4].text, '# Legs');

      // `#L` on a fresh line is a tag by the grammar, so it offers tags;
      // a space put between the `#` and the `L` makes it a heading.
      controller.replaceSelection('\n');
      await typeKeys('#', open: const {});
      await typeKeys('L', open: const {'L'});
      expect(offered(tester), contains('#legday'));
      controller.selection = const CodeLineSelection.collapsed(
        index: 5,
        offset: 1,
      );
      controller.replaceSelection(' ');
      await settle(tester, rounds: 3);
      expect(controller.codeLines[5].text, '# L');
      expect(bar(), findsNothing);
      await teardownPage(tester);
    });
  });

  group('undo baseline — the loaded note is the floor', () {
    MarkdownBar bar(WidgetTester tester) => tester.widget<MarkdownBar>(
      find.byType(MarkdownBar, skipOffstage: false),
    );

    testWidgets('a freshly opened note has nothing to undo', (tester) async {
      final controller = await loadNote(tester);

      expect(controller.canUndo, isFalse);
      expect(bar(tester).canUndo, isFalse, reason: 'the button is disabled');

      // The bug: seeding was a revocable write over the empty document the
      // controller is constructed with, so this used to wipe the note.
      controller.undo();
      await tester.pump();

      expect(controller.text, content);
      await teardownPage(tester);
    });

    testWidgets('typing enables undo and undoing lands on the loaded text', (
      tester,
    ) async {
      final controller = await loadNote(tester);

      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 'first line'.length,
      );
      controller.replaceSelection(' typed');
      await tester.pump();

      expect(controller.canUndo, isTrue);
      expect(
        bar(tester).canUndo,
        isTrue,
        reason: 'the first edit after a load rebuilds the toolbar',
      );

      controller.undo();
      await tester.pump();
      expect(controller.text, content);
      expect(controller.canUndo, isFalse);
      expect(bar(tester).canUndo, isFalse);
      expect(bar(tester).canRedo, isTrue);

      controller.undo();
      await tester.pump();
      expect(controller.text, content, reason: 'never below the baseline');
      await teardownPage(tester);
    });
  });

  group('the title fallback', () {
    // The folder opens an existing note with its metadata, whose title
    // seeds the page's title field; the folder lists a note saved without
    // a title as "Untitled Note", and the editor once called the same note
    // "New Note" on reopening, so one note carried two names (device pass,
    // 2026-10-21). "New Note" is for a page opened with no note id.
    Future<void> open(WidgetTester tester, NoteMetadata note) async {
      await pumpPageFor(tester, note);
      noteBloc.emitContentLoaded(note, content);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
    }

    testWidgets('a saved note reopened without a title is named as the '
        'folder lists it', (tester) async {
      await open(
        tester,
        NoteMetadata(
          id: noteId,
          folderId: folderId,
          title: '',
          preview: 'first line',
          contentLength: content.length,
          chunkCount: 1,
          isCompressed: false,
          createdAt: DateTime(2026, 9, 1),
          updatedAt: DateTime(2026, 9, 1),
        ),
      );
      final l10n = lookupAppLocalizations(const Locale('en'));
      expect(appBar(tester).title, l10n.untitledNote);
      expect(appBar(tester).title, isNot(l10n.newNote));
      await teardownPage(tester);
    });

    testWidgets('a titled note keeps its title', (tester) async {
      await open(tester, metadata);
      expect(appBar(tester).title, 'Training log');
      await teardownPage(tester);
    });
  });

  group('B1 — loading a note is not an edit', () {
    /// The page's auto-save runs on the shipped defaults, so a case about
    /// the debounce has to outlast the real one.
    const pastDebounce = Duration(seconds: 6);

    testWidgets('the loaded text is never written back', (tester) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      noteBloc.clearDispatched();

      // `loadText` fires the page's text listener exactly like a keystroke:
      // without a re-baseline the debounce rewrites the note it just read,
      // with a fresh updatedAt, version and HLC behind it.
      await tester.pump(pastDebounce);
      await settle(tester);

      expect(noteBloc.updates, isEmpty);
      expect(appBar(tester).hasChanges, isFalse);
      await teardownPage(tester);
    });

    testWidgets('an edit after the load still saves', (tester) async {
      final controller = await loadNote(tester);
      noteBloc.clearDispatched();

      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 'first line'.length,
      );
      controller.replaceSelection(' typed');
      await tester.pump();

      await tester.pump(pastDebounce);
      await settle(tester);

      expect(noteBloc.updates, hasLength(1));
      expect(noteBloc.updates.single.noteId, noteId);
      expect(noteBloc.updates.single.content, startsWith('first line typed'));
      await teardownPage(tester);
    });

    testWidgets('U2.3 a caret move is not an edit', (tester) async {
      final controller = await loadNote(tester);
      noteBloc.clearDispatched();

      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 3,
      );
      await tester.pump();
      controller.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 0,
        extentIndex: 0,
        extentOffset: 5,
      );
      await tester.pump();
      expect(appBar(tester).hasChanges, isFalse);

      await tester.pump(pastDebounce);
      await settle(tester);

      expect(noteBloc.updates, isEmpty);
      expect(appBar(tester).hasChanges, isFalse);
      await teardownPage(tester);
    });

    testWidgets('U2.3 a same-length replacement is still an edit', (
      tester,
    ) async {
      final controller = await loadNote(tester);
      noteBloc.clearDispatched();

      // 'f' -> 'F': the text length does not move, the lines instance does.
      controller.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 0,
        extentIndex: 0,
        extentOffset: 1,
      );
      await tester.pump();
      controller.replaceSelection('F');
      await tester.pump();

      expect(appBar(tester).hasChanges, isTrue);
      await tester.pump(pastDebounce);
      await settle(tester);
      expect(noteBloc.updates, hasLength(1));
      await teardownPage(tester);
    });

    testWidgets('an opened note reads as saved from the frame its editor '
        'appears — mounting the editor is not an edit either', (tester) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);

      // Well inside the debounce: the fork's controller handoff used to
      // announce itself to the page from the editor's `initState`, and the
      // note then wore the unsaved dot until the debounce found nothing to
      // write, five seconds after every open.
      expect(appBar(tester).hasChanges, isFalse);
      expect(appBar(tester).saveStatusNotifier!.value, SaveStatus.saved);
      await teardownPage(tester);
    });
  });

  group('B3 — one bloc, many editors', () {
    testWidgets('another note\'s content is not loaded over this one', (
      tester,
    ) async {
      await loadNote(tester);
      expect(editorOf(tester).controller.text, content);

      // The bloc is app-wide (main.dart registers one), and an editor
      // buried under another route stays mounted and listening.
      noteBloc.reset();
      await tester.pump();
      noteBloc.emitContentLoaded(otherMetadata, 'a completely different note');
      await tester.pump();
      await settle(tester);

      expect(editorOf(tester).controller.text, content);
      await teardownPage(tester);
    });
  });

  group('B7 — a route pushed over the editor flushes first', () {
    testWidgets('a pending edit is force-saved on push', (tester) async {
      final controller = await loadNote(tester);

      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 'first line'.length,
      );
      controller.replaceSelection(' typed');
      await tester.pump();
      noteBloc.clearDispatched();

      // The drawer's settings route leads to the database switcher, which
      // restarts the app: the debounce never gets to fire.
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('settings stand-in')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);

      expect(noteBloc.updates, hasLength(1));
      expect(noteBloc.updates.single.content, startsWith('first line typed'));

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await teardownPage(tester);
    });
  });

  // Record D23: off, the page writes nothing on a timer — neither the
  // debounce nor the sweep — whether it read the switch at open or on the
  // way back from Settings.
  group('D23 — auto-save off writes nothing on a timer', () {
    /// Past both the default debounce and the 30 s sweep.
    const pastSweep = Duration(seconds: 35);

    tearDown(() => settings.setAutoSaveEnabled(true));

    Future<void> typeIntoFirstLine(
      WidgetTester tester,
      CodeLineEditingController controller,
    ) async {
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 'first line'.length,
      );
      controller.replaceSelection(' typed');
      await tester.pump();
    }

    testWidgets('off at open: an edit is not written after 30 s', (
      tester,
    ) async {
      await tester.runAsync(() => settings.setAutoSaveEnabled(false));
      final controller = await loadNote(tester);
      noteBloc.clearDispatched();

      await typeIntoFirstLine(tester, controller);
      await tester.pump(pastSweep);
      await settle(tester);

      expect(noteBloc.updates, isEmpty);
      expect(appBar(tester).hasChanges, isTrue);
      await teardownPage(tester);
    });

    testWidgets('turned off behind the open editor: the way back reads it', (
      tester,
    ) async {
      final controller = await loadNote(tester);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('settings stand-in')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() => settings.setAutoSaveEnabled(false));

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // The reload is a service round trip started from `didPopNext`.
      await settle(tester);
      noteBloc.clearDispatched();

      await typeIntoFirstLine(tester, controller);
      await tester.pump(pastSweep);
      await settle(tester);

      expect(noteBloc.updates, isEmpty);
      expect(appBar(tester).hasChanges, isTrue);
      await teardownPage(tester);
    });
  });

  group('B3 — editor settings apply on the way back', () {
    testWidgets('a flag changed under a pushed route lands on pop', (
      tester,
    ) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settle(tester);
      expect(editorOf(tester).showLineNumbers, isFalse);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      // The editor keeps a cursor-blink timer running, so `pumpAndSettle`
      // would spin rather than settle: pump the transition by hand.
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('settings stand-in')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      await tester.runAsync(() => settings.setShowLineNumbers(true));
      // Still stale while the settings page is up — nothing has re-read.
      expect(editorOf(tester).showLineNumbers, isFalse);

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settleUntil(tester, () => editorOf(tester).showLineNumbers);

      expect(editorOf(tester).showLineNumbers, isTrue);
      await teardownPage(tester);
    });

    testWidgets('a route pushed over the editor and popped re-resolves the '
        'bar for the note once — a restored Markdown settings page has no '
        'awaiter to do it', (tester) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settle(tester);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('settings stand-in')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));

      barBloc.events.clear();

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);

      expect(barBloc.events.whereType<ResolveBarForNote>().toList(), const [
        ResolveBarForNote(noteId: noteId),
      ]);
      await teardownPage(tester);
    });

    testWidgets('live rendering toggled under a pushed route remounts the '
        'editor, and the remount neither edits the note nor dirties the app '
        'bar mid-build', (tester) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      final mounted = editorStateOf(tester);
      expect(appBar(tester).saveStatusNotifier!.value, SaveStatus.saved);

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('settings stand-in')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.runAsync(() => settings.setLiveMarkdownRendering(false));

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // The flag is the editor's key, so landing it is a remount: a new
      // `CodeEditor` attaches to the page's controller while the status is
      // `saved` and the app bar's builder is already clean. That is the
      // frame "setState() or markNeedsBuild() called during build" came
      // from.
      await settleUntil(
        tester,
        () => !identical(editorStateOf(tester), mounted),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(editorOf(tester).key, const ValueKey('editor'));
      expect(appBar(tester).hasChanges, isFalse);
      expect(appBar(tester).saveStatusNotifier!.value, SaveStatus.saved);
      await teardownPage(tester);
    });
  });

  group('the edit tracker reads the page\'s fence index', () {
    // Line 2 is a list item as far as the list grammar is concerned, and
    // inert markdown as far as the document is concerned — only the page's
    // own line index knows which, so this is the wiring under test.
    const fencedContent =
        'intro\n'
        '```\n'
        '- squat 5x5\n'
        'code\n'
        '```\n'
        'tail';

    final fencedMetadata = NoteMetadata(
      id: noteId,
      folderId: folderId,
      title: 'Training log',
      preview: 'intro',
      contentLength: fencedContent.length,
      chunkCount: 1,
      isCompressed: false,
      createdAt: DateTime(2026, 9, 1),
      updatedAt: DateTime(2026, 9, 1),
    );

    testWidgets('Enter on a list line inside a fence does not continue it', (
      tester,
    ) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(fencedMetadata, fencedContent);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      final controller = editorOf(tester).controller;

      controller.selection = const CodeLineSelection.collapsed(
        index: 2,
        offset: '- squat 5x5'.length,
      );
      await tester.pump();

      controller.applyNewLine();
      await settle(tester, rounds: 4);

      expect(controller.codeLines[2].text, '- squat 5x5');
      expect(
        controller.codeLines[3].text,
        '',
        reason: 'a fenced `- ` is code, not a list to grow a marker on',
      );
      expect(controller.codeLines[4].text, 'code');
      await teardownPage(tester);
    });

    testWidgets('Enter on a list line outside the fence still continues', (
      tester,
    ) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(fencedMetadata, '- squat 5x5\n```\ncode\n```');
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      final controller = editorOf(tester).controller;

      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: '- squat 5x5'.length,
      );
      await tester.pump();

      controller.applyNewLine();
      await settle(tester, rounds: 4);

      expect(controller.codeLines[1].text, '- ');
      await teardownPage(tester);
    });
  });

  group('C11 — the colour shortcut reflows what it inserted', () {
    /// One line far wider than any editor, so wrapping it in anything at
    /// all leaves a line the auto-break setting has to break.
    final wideContent = List<String>.filled(60, 'squat').join(' ');

    final wideMetadata = NoteMetadata(
      id: noteId,
      folderId: folderId,
      title: 'Training log',
      preview: 'squat',
      contentLength: wideContent.length,
      chunkCount: 1,
      isCompressed: false,
      createdAt: DateTime(2026, 9, 1),
      updatedAt: DateTime(2026, 9, 1),
    );

    const colorShortcut = CustomMarkdownShortcut(
      id: 'default_color_text',
      label: 'colour',
      iconCodePoint: 0xe000,
      iconFontFamily: 'MaterialIcons',
      beforeText: '{red:',
      afterText: '}',
    );

    testWidgets('an over-wide selection wrapped in a colour is broken up', (
      tester,
    ) async {
      await tester.runAsync(() => settings.setAutoBreakLongLines(true));
      addTearDown(
        () => tester.runAsync(
          () => settings.setAutoBreakLongLines(
            SettingsKeys.defaultAutoBreakLongLines,
          ),
        ),
      );

      await pumpPage(tester);
      noteBloc.emitContentLoaded(wideMetadata, wideContent);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      final controller = editorOf(tester).controller;
      expect(controller.codeLines.length, 1);

      controller.selection = CodeLineSelection(
        baseIndex: 0,
        baseOffset: 0,
        extentIndex: 0,
        extentOffset: wideContent.length,
      );
      await tester.pump();

      tester
          .widget<MarkdownBar>(find.byType(MarkdownBar, skipOffstage: false))
          .onShortcutPressed(colorShortcut);
      await settle(tester, rounds: 4);

      expect(
        controller.codeLines.length,
        greaterThan(1),
        reason: 'the colour path reflows like Bold does, not never',
      );
      expect(controller.text.replaceAll('\n', ' '), '{red:$wideContent}');
      await teardownPage(tester);
    });
  });

  group('wiki links — tap, resolve, navigate', () {
    late Folder wikiFolder;
    late NoteMetadata target;

    setUp(() async {
      // Plain `async` rather than `tester.runAsync`: a group `setUp` runs
      // outside the widget test's fake clock, so a drift round trip here
      // simply completes.
      wikiFolder = await db.folderDao.createFolder(name: 'Wiki targets');
      target = await storageService.createNote(
        folderId: wikiFolder.id,
        title: 'Squat Progression',
        content: 'target',
      );
    });

    tearDown(() async {
      await db.noteDao.hardDeleteNote(target.id);
      await db.folderDao.hardDeleteFolder(wikiFolder.id);
    });

    testWidgets('a resolved wiki link saves the position and pushes the '
        'editor for that note', (tester) async {
      final controller = await loadAndPark(
        tester,
        'see [[Squat Progression]] now\nsecond line',
      );
      expect(pages(), findsOneWidget);

      // `see ` is four visible columns, then the seventeen glyphs of the
      // title: column 12.5 is its middle.
      await tester.tapAt(visiblePoint(tester, 0, 12.5));
      await tester.pump();
      await settleUntil(tester, () => pages().evaluate().length == 2);

      final pushed = tester.widgetList<OptimizedNoteEditorPage>(pages()).last;
      expect(pushed.noteId, target.id);
      expect(pushed.folderId, target.folderId);
      // The tap is intercepted, so the caret it saved is the one the user
      // left behind, not one the tap moved.
      expect(controller.selection.baseIndex, 1);
      final stored = await tester.runAsync(() => positions.getPosition(noteId));
      expect(stored!.editorLineIndex, 1);

      await popPushed(tester);
      await teardownPage(tester);
    });

    testWidgets('an unresolved wiki link shows the snackbar and pushes '
        'nothing', (tester) async {
      await loadAndPark(tester, 'see [[Nope]] now\nx');

      // `see ` plus the four glyphs of `Nope`: column 6 is its middle.
      await tester.tapAt(visiblePoint(tester, 0, 6));
      await tester.pump();
      await settleUntil(
        tester,
        () => find
            .text(AppLocalizationsEn().wikiLinkNoteNotFound('Nope'))
            .evaluate()
            .isNotEmpty,
      );

      expect(pages(), findsOneWidget);
      await teardownPage(tester);
    });

    testWidgets('a wiki link to the open note itself does nothing', (
      tester,
    ) async {
      // The page's own note is not in the database in this file, so the
      // self-link case has to seed it — under the title the metadata
      // carries, which is what the link has to name.
      await tester.runAsync(() async {
        await db.noteDao.insertNote(
          NotesCompanion.insert(
            id: noteId,
            folderId: wikiFolder.id,
            title: 'Training log',
            hlcTimestamp: '0',
            deviceId: 'test',
            createdAt: DateTime(2026, 9, 1),
            updatedAt: DateTime(2026, 9, 1),
          ),
        );
      });

      final controller = await loadAndPark(
        tester,
        'see [[Training log]] now\nx',
      );

      // `see ` plus the twelve glyphs of `Training log`: column 10 is its
      // middle.
      await tester.tapAt(visiblePoint(tester, 0, 10));
      await tester.pump();
      await settle(tester);

      // The caret proves the tap was claimed rather than missed: a tap that
      // fell through to caret placement would have landed on line 0.
      expect(controller.selection.baseIndex, 1);
      expect(pages(), findsOneWidget, reason: 'no second editor on the row');
      expect(
        find.byType(SnackBar, skipOffstage: false),
        findsNothing,
        reason: 'a link that resolves is not a missing note',
      );

      await teardownPage(tester);
      // Later cases depend on the seeded note not existing.
      await tester.runAsync(() => db.noteDao.hardDeleteNote(noteId));
    });

    testWidgets('the title is trimmed before the lookup', (tester) async {
      await loadAndPark(tester, 'see [[  Squat Progression ]] now\nx');

      // `see ` plus the twenty glyphs of `  Squat Progression `: column 14
      // is its middle.
      await tester.tapAt(visiblePoint(tester, 0, 14));
      await tester.pump();
      await settleUntil(tester, () => pages().evaluate().length == 2);

      final pushed = tester.widgetList<OptimizedNoteEditorPage>(pages()).last;
      expect(pushed.noteId, target.id);

      await popPushed(tester);
      await teardownPage(tester);
    });

    testWidgets('an aliased link shows the alias and opens the title', (
      tester,
    ) async {
      await loadAndPark(tester, 'see [[Squat Progression|squats]] now\nx');

      // `see ` plus the six glyphs of the alias — the title is concealed
      // chrome: column 7 is the alias's middle.
      await tester.tapAt(visiblePoint(tester, 0, 7));
      await tester.pump();
      await settleUntil(tester, () => pages().evaluate().length == 2);

      final pushed = tester.widgetList<OptimizedNoteEditorPage>(pages()).last;
      expect(pushed.noteId, target.id);
      expect(pushed.targetHeading, isNull);

      await popPushed(tester);
      await teardownPage(tester);
    });

    testWidgets('a heading suffix opens the note and hands the heading on', (
      tester,
    ) async {
      await loadAndPark(tester, 'x\ny');

      editorOf(tester).onOpenWikiLink!(' Squat Progression # Warm-up ');
      await tester.pump();
      await settleUntil(tester, () => pages().evaluate().length == 2);

      final pushed = tester.widgetList<OptimizedNoteEditorPage>(pages()).last;
      expect(pushed.noteId, target.id);
      expect(pushed.targetHeading, 'Warm-up');

      await popPushed(tester);
      await teardownPage(tester);
    });

    testWidgets('a trailing .md resolves the note it names', (tester) async {
      await loadAndPark(tester, 'x\ny');

      editorOf(tester).onOpenWikiLink!('Squat Progression.md');
      await tester.pump();
      await settleUntil(tester, () => pages().evaluate().length == 2);

      final pushed = tester.widgetList<OptimizedNoteEditorPage>(pages()).last;
      expect(pushed.noteId, target.id);
      expect(pushed.targetHeading, isNull);

      await popPushed(tester);
      await teardownPage(tester);
    });

    testWidgets('a bare heading centres it in this note without moving the '
        'caret', (tester) async {
      final text = <String>[
        'see [[#Cool-down]] now',
        for (var i = 0; i < 120; i++) 'line $i',
        '## Cool-down',
        'end',
      ].join('\n');
      final controller = await loadAndPark(tester, text);
      final scroller = editorOf(tester).scrollController.verticalScroller;
      expect(scroller.position.pixels, 0.0);

      editorOf(tester).onOpenWikiLink!('#cool-down');
      await settle(tester);

      expect(scroller.position.pixels, greaterThan(0.0));
      final render = CodeFieldRenderForTesting.of(
        tester.renderObject(find.byType(CodeEditor)),
      );
      expect(render.displayedLineIndices, contains(121));
      expect(controller.selection.baseIndex, 1);
      expect(pages(), findsOneWidget);
      expect(find.byType(SnackBar, skipOffstage: false), findsNothing);
      await teardownPage(tester);
    });

    /// Mounts the page over this file's note with [heading] as its target,
    /// the way a `[[Note#heading]]` tap pushes it.
    Future<void> pumpPageWithHeading(WidgetTester tester, String heading) {
      return tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
            BlocProvider<MarkdownBarBloc>.value(value: barBloc),
            BlocProvider<CounterBloc>.value(value: counterBloc),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            navigatorObservers: [AppNavigator.routeObserver],
            home: OptimizedNoteEditorPage(
              folderId: folderId,
              noteId: noteId,
              targetHeading: heading,
            ),
          ),
        ),
      );
    }

    final headedContent = <String>[
      'top',
      for (var i = 0; i < 200; i++) 'line $i',
      '```',
      '## Cool-down',
      '```',
      for (var i = 0; i < 100; i++) 'more $i',
      '##   cool-DOWN  ',
      'end',
    ].join('\n');

    testWidgets('a target heading replaces the restored position in the '
        "editor's first frame", (tester) async {
      await savePosition(tester, 2, 1);
      await pumpPageWithHeading(tester, 'Cool-down');
      noteBloc.emitContentLoaded(metadata, headedContent);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);

      // The fenced `## Cool-down` is code, not a heading; the real one
      // matches trimmed and case-insensitively.
      const headingLine = 1 + 200 + 3 + 100;
      final render = CodeFieldRenderForTesting.of(
        tester.renderObject(find.byType(CodeEditor)),
      );
      expect(render.displayedLineIndices, contains(headingLine));
      expect(editorOf(tester).controller.selection.baseIndex, headingLine);

      // Later gate callers (a settings reload) never drag it back.
      editorOf(tester).controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 0,
      );
      await settle(tester);
      expect(editorOf(tester).controller.selection.baseIndex, 0);
      await teardownPage(tester);
    });

    testWidgets('a heading the note does not hold keeps the restored '
        'position', (tester) async {
      await savePosition(tester, 2, 1);
      await pumpPageWithHeading(tester, 'Nowhere');
      noteBloc.emitContentLoaded(metadata, headedContent);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settleUntil(tester, () => caretLine(tester) == 2);

      expect(editorOf(tester).controller.selection.baseOffset, 1);
      await teardownPage(tester);
    });

    testWidgets('a heading that holds a hash is found by the whole fragment '
        'before its last segment', (tester) async {
      await pumpPageWithHeading(tester, 'Week #3');
      noteBloc.emitContentLoaded(
        metadata,
        <String>[
          'top',
          '## 3',
          for (var i = 0; i < 150; i++) 'line $i',
          '## Week #3',
          'end',
        ].join('\n'),
      );
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);

      expect(editorOf(tester).controller.selection.baseIndex, 152);
      await teardownPage(tester);
    });

    testWidgets('a heading matches by the text it shows: markup and a '
        'closing hash run dropped', (tester) async {
      await pumpPageWithHeading(tester, 'squat DAY');
      noteBloc.emitContentLoaded(
        metadata,
        <String>[
          'top',
          for (var i = 0; i < 150; i++) 'line $i',
          '## **Squat** {red:day} ##',
          'end',
        ].join('\n'),
      );
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);

      expect(editorOf(tester).controller.selection.baseIndex, 151);
      await teardownPage(tester);
    });

    testWidgets('a setext heading is a target too, by its text line', (
      tester,
    ) async {
      await pumpPageWithHeading(tester, 'squat DAY');
      noteBloc.emitContentLoaded(
        metadata,
        <String>[
          'top',
          for (var i = 0; i < 150; i++) 'line $i',
          '**Squat** day',
          '---',
          'end',
        ].join('\n'),
      );
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);

      expect(editorOf(tester).controller.selection.baseIndex, 151);
      await teardownPage(tester);
    });

    testWidgets('a front matter property or a commented pair is no target', (
      tester,
    ) async {
      await pumpPageWithHeading(tester, 'tags: a');
      noteBloc.emitContentLoaded(
        metadata,
        <String>[
          '---',
          'tags: a',
          '---',
          '%%',
          'tags: a',
          '---',
          '%%',
          for (var i = 0; i < 150; i++) 'line $i',
          'tags: a',
          '===',
          'end',
        ].join('\n'),
      );
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);

      expect(editorOf(tester).controller.selection.baseIndex, 157);
      await teardownPage(tester);
    });

    // C1 fix pass P14 — the target reads the editor's heading reader, so a
    // match the editor draws as no heading (fenced, past the render cap)
    // keeps the restored position.
    testWidgets('a fenced or capped match is no target', (tester) async {
      final long = 'a' * 5000;
      await savePosition(tester, 2, 1);
      await pumpPageWithHeading(tester, long);
      noteBloc.emitContentLoaded(
        metadata,
        <String>[
          'top',
          for (var i = 0; i < 150; i++) 'line $i',
          '```',
          '# $long',
          '```',
          long,
          '===',
          '# $long',
          'end',
        ].join('\n'),
      );
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settleUntil(tester, () => caretLine(tester) == 2);

      expect(editorOf(tester).controller.selection.baseOffset, 1);
      await teardownPage(tester);
    });

    // One closing run comes off, never two: `## Foo # ##` shows `Foo #`.
    testWidgets('a heading whose content ends in a lone hash is not the '
        'target of its stem', (tester) async {
      await pumpPageWithHeading(tester, 'Foo');
      noteBloc.emitContentLoaded(
        metadata,
        <String>[
          'top',
          for (var i = 0; i < 150; i++) 'line $i',
          '## Foo # ##',
          '## Foo',
          'end',
        ].join('\n'),
      );
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);

      expect(editorOf(tester).controller.selection.baseIndex, 152);
      await teardownPage(tester);
    });

    testWidgets('a later gate call never drags the caret back to the target '
        'heading', (tester) async {
      await pumpPageWithHeading(tester, 'Cool-down');
      noteBloc.emitContentLoaded(metadata, headedContent);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      const headingLine = 1 + 200 + 3 + 100;
      expect(editorOf(tester).controller.selection.baseIndex, headingLine);

      editorOf(tester).controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 0,
      );
      // A settings change re-runs the page's ready gate; the latch is all
      // that keeps the heading from landing a second time. Up and back
      // down, so the stored size is the default again for later cases.
      final bar = tester.widget<MarkdownBar>(
        find.byType(MarkdownBar, skipOffstage: false),
      );
      bar.onIncreaseFontSize();
      await tester.pump();
      bar.onDecreaseFontSize();
      await tester.pump(
        SettingsService.defaultWriteDebounce + const Duration(milliseconds: 50),
      );
      await settle(tester);

      expect(editorOf(tester).controller.selection.baseIndex, 0);
      await teardownPage(tester);
    });

    testWidgets('a suffixed link to the open note centres the heading in '
        'place', (tester) async {
      await tester.runAsync(() async {
        await db.noteDao.insertNote(
          NotesCompanion.insert(
            id: noteId,
            folderId: wikiFolder.id,
            title: 'Training log',
            hlcTimestamp: '0',
            deviceId: 'test',
            createdAt: DateTime(2026, 9, 1),
            updatedAt: DateTime(2026, 9, 1),
          ),
        );
      });
      final text = <String>[
        'see [[Training log#Cool-down]] now',
        for (var i = 0; i < 120; i++) 'line $i',
        '## Cool-down',
        'end',
      ].join('\n');
      final controller = await loadAndPark(tester, text);
      final scroller = editorOf(tester).scrollController.verticalScroller;
      expect(scroller.position.pixels, 0.0);

      editorOf(tester).onOpenWikiLink!('Training log#Cool-down');
      await tester.pump();
      await settleUntil(tester, () => scroller.position.pixels > 0.0);

      final render = CodeFieldRenderForTesting.of(
        tester.renderObject(find.byType(CodeEditor)),
      );
      expect(render.displayedLineIndices, contains(121));
      expect(controller.selection.baseIndex, 1);
      expect(pages(), findsOneWidget);
      expect(find.byType(SnackBar, skipOffstage: false), findsNothing);

      await teardownPage(tester);
      await tester.runAsync(() => db.noteDao.hardDeleteNote(noteId));
    });

    testWidgets('a note whose own name holds a hash wins over its note part', (
      tester,
    ) async {
      final hashed = (await tester.runAsync(
        () => storageService.createNote(
          folderId: wikiFolder.id,
          title: 'Squat Progression#Warm-up',
          content: 'hashed',
        ),
      ))!;
      await loadAndPark(tester, 'x\ny');

      editorOf(tester).onOpenWikiLink!('Squat Progression#Warm-up');
      await tester.pump();
      await settleUntil(tester, () => pages().evaluate().length == 2);

      final pushed = tester.widgetList<OptimizedNoteEditorPage>(pages()).last;
      expect(pushed.noteId, hashed.id);
      expect(pushed.targetHeading, isNull);

      await popPushed(tester);
      await teardownPage(tester);
      await tester.runAsync(() => db.noteDao.hardDeleteNote(hashed.id));
    });

    testWidgets('a block reference opens the note with no heading', (
      tester,
    ) async {
      await loadAndPark(tester, 'x\ny');

      editorOf(tester).onOpenWikiLink!('Squat Progression^abc');
      await tester.pump();
      await settleUntil(tester, () => pages().evaluate().length == 2);

      final pushed = tester.widgetList<OptimizedNoteEditorPage>(pages()).last;
      expect(pushed.noteId, target.id);
      expect(pushed.targetHeading, isNull);

      await popPushed(tester);
      await teardownPage(tester);
    });
  });

  group('two editors on one note (C1) and tap races (B2, C11)', () {
    /// Real rows, not metadata stand-ins: the reload cases read the note
    /// back through the service on the way out of the pushed editor, and
    /// the tap cases resolve a title through it.
    late Folder stackFolder;
    late NoteMetadata host;
    late NoteMetadata linkTarget;

    const targetTitle = 'Deadlift Cues';

    setUp(() async {
      // Plain `async` rather than `tester.runAsync`, like the wiki group's:
      // a group `setUp` runs outside the widget test's fake clock, so a
      // drift round trip here simply completes.
      stackFolder = await db.folderDao.createFolder(name: 'Stacked editors');
      host = await storageService.createNote(
        folderId: stackFolder.id,
        title: 'Reload host',
        content: 'X',
      );
      linkTarget = await storageService.createNote(
        folderId: stackFolder.id,
        title: targetTitle,
        content: 'target',
      );
    });

    tearDown(() async {
      await db.noteDao.hardDeleteNote(host.id);
      await db.noteDao.hardDeleteNote(linkTarget.id);
      await db.folderDao.hardDeleteFolder(stackFolder.id);
    });

    /// Pushes a second editor over the one already mounted — what a
    /// `[[wiki link]]` back to an open note does, minus the tap.
    NavigatorState pushEditor(
      WidgetTester tester, {
      required String folderId,
      required String noteId,
      NoteMetadata? metadata,
    }) {
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => OptimizedNoteEditorPage(
            folderId: folderId,
            noteId: noteId,
            metadata: metadata,
          ),
        ),
      );
      return navigator;
    }

    /// The dirty flag of the page *under* whatever is on top: with two
    /// editors mounted there are two app bars, and the buried page's is the
    /// first one — the overlay renders the bottom route first.
    bool buriedHasChanges(WidgetTester tester) => tester
        .widgetList<NoteAppBar>(find.byType(NoteAppBar, skipOffstage: false))
        .first
        .hasChanges;

    testWidgets('a second editor for the same note leaves the buried page '
        'untouched', (tester) async {
      final buried = await loadNote(tester);
      buried.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 'first line'.length,
      );
      buried.replaceSelection('!');
      await tester.pump();
      expect(buried.canUndo, isTrue);

      buried.selection = const CodeLineSelection.collapsed(index: 1, offset: 3);
      await tester.pump();

      final navigator = pushEditor(tester, folderId: folderId, noteId: noteId);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      // The pushed page is still on its placeholder: its editor mounts
      // only once the content *it* asked for lands.
      expect(editorFinder, findsOneWidget);

      // That answer, for the very note the buried page is showing — the
      // shape the id guard alone cannot tell apart (C1). `reset` first
      // because a bloc drops a state equal to the one it holds.
      noteBloc.reset();
      await tester.pump();
      noteBloc.emitContentLoaded(metadata, content);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().length == 2);
      await settle(tester);

      final wrappers = tester
          .widgetList<ModernEditorWrapper>(editorFinder)
          .toList();
      expect(
        identical(wrappers.first.controller, buried),
        isTrue,
        reason: 'the overlay renders the bottom route first',
      );
      expect(
        wrappers.last.controller.text,
        content,
        reason: 'the page that asked is the one that adopted',
      );

      expect(buried.text, startsWith('first line!'));
      expect(buried.selection.baseIndex, 1);
      expect(buried.selection.baseOffset, 3);
      expect(
        buried.canUndo,
        isTrue,
        reason: 'an adoption here would have restarted the undo history',
      );

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await teardownPage(tester);
    });

    testWidgets('a return from a page above runs no statement of the notes '
        'or folders, and asks nothing of sharing — only the settings '
        're-read', (tester) async {
      // Sharing's statements all go through the service the page opens:
      // the return must not open it.
      var shareAsks = 0;
      OptimizedNoteEditorPage.shareService = () async {
        shareAsks++;
        return FakeShareService();
      };
      addTearDown(
        () => OptimizedNoteEditorPage.shareService = ShareService.getInstance,
      );
      await pumpPageFor(tester, host);
      noteBloc.emitContentLoaded(host, 'X');
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);

      // The page reads its notes and folders through GetIt at the moment
      // of the read, so for the return those two sit on a counted twin of
      // the database, warmed as the page's own were.
      final twin = (await tester.runAsync(() async {
        final (twinDb, counter) = await openCountedTwin();
        final notes = NoteStorageService(
          repository: NoteRepository(database: twinDb),
        );
        await notes.initialize();
        final folders = FolderStorageService(
          repository: FolderRepository(database: twinDb),
        );
        await folders.initialize();
        await notes.loadNoteWithContent(host.id);
        counter.reset();
        return (twinDb, counter, notes, folders);
      }))!;
      final (twinDb, counter, twinNotes, twinFolders) = twin;
      GetIt.I
        ..unregister<NoteStorageService>()
        ..registerSingleton<NoteStorageService>(twinNotes)
        ..unregister<FolderStorageService>()
        ..registerSingleton<FolderStorageService>(twinFolders);
      addTearDown(() async {
        GetIt.I
          ..unregister<NoteStorageService>()
          ..registerSingleton<NoteStorageService>(storageService)
          ..unregister<FolderStorageService>()
          ..registerSingleton<FolderStorageService>(folderService);
        await twinDb.close();
      });

      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('above')),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      counter.reset();
      shareAsks = 0;

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester, rounds: 24);

      expect(counter.statements, isEmpty);
      expect(shareAsks, 0, reason: 'the share service opened on the return');
      await teardownPage(tester);
    });

    testWidgets('returning to a buried editor reloads a note that changed '
        'underneath', (tester) async {
      await pumpPageFor(tester, host);
      noteBloc.emitContentLoaded(host, 'X');
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      final buried = editorOf(tester).controller;
      expect(buried.text, 'X');

      final navigator = pushEditor(
        tester,
        folderId: host.folderId,
        noteId: host.id,
        metadata: host,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      noteBloc.reset();
      await tester.pump();
      noteBloc.emitContentLoaded(host, 'X');
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().length == 2);
      await settle(tester);

      // What the editor on top would write, made directly through the
      // service so the case does not depend on that page's debounce.
      await tester.runAsync(
        () => storageService.updateNote(noteId: host.id, content: 'XY'),
      );
      expect(
        buried.text,
        'X',
        reason: 'the buried editor knows nothing about it yet',
      );

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      // The reload is a service round trip started from `didPopNext`.
      await settleUntil(tester, () => buried.text == 'XY');

      expect(buried.text, 'XY');
      expect(
        appBar(tester).hasChanges,
        isFalse,
        reason: 'adopting the row is not an edit of it',
      );
      await teardownPage(tester);
    });

    testWidgets('an unchanged round trip keeps caret and undo', (tester) async {
      await pumpPageFor(tester, host);
      noteBloc.emitContentLoaded(host, 'X');
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      final buried = editorOf(tester).controller;

      buried.selection = const CodeLineSelection.collapsed(index: 0, offset: 1);
      buried.replaceSelection('Y');
      await tester.pump();
      expect(buried.text, 'XY');
      expect(buried.canUndo, isTrue);
      expect(buriedHasChanges(tester), isTrue);
      final caret = buried.selection;

      // The push force-saves (B7), so the row and the editor agree by the
      // time the pop asks for a reload — which is the case under test: the
      // guards let it through and it finds nothing to adopt.
      final navigator = pushEditor(
        tester,
        folderId: host.folderId,
        noteId: host.id,
        metadata: host,
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settleUntil(tester, () => !buriedHasChanges(tester));
      expect(
        buriedHasChanges(tester),
        isFalse,
        reason: 'a dirty page skips the reload, which would pass vacuously',
      );
      expect(
        await tester.runAsync(() => storageService.loadNoteContent(host.id)),
        'XY',
        reason: 'the row the reload is about to read matches the editor',
      );

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);

      expect(buried.text, 'XY');
      expect(buried.selection.baseIndex, caret.baseIndex);
      expect(buried.selection.baseOffset, caret.baseOffset);
      expect(buried.canUndo, isTrue);

      // Not just the flag: the step itself is still there to take.
      buried.undo();
      await tester.pump();
      expect(buried.text, 'X');
      await teardownPage(tester);
    });

    testWidgets('two rapid taps on a wiki link push one editor', (
      tester,
    ) async {
      await loadAndPark(tester, 'see [[$targetTitle]] now\nsecond line');
      expect(pages(), findsOneWidget);
      noteBloc.clearDispatched();

      // Both taps get their whole round trip — the interceptor claims
      // every tap on the zone by design — so only the `isCurrent` check
      // after the awaits keeps the second one from pushing its own
      // editor (B2).
      final openWikiLink = editorOf(tester).onOpenWikiLink!;
      openWikiLink(targetTitle);
      openWikiLink(targetTitle);
      await tester.pump();
      await settleUntil(tester, () => pages().evaluate().length == 2);
      // Long enough for a second push to have landed if one were coming.
      await settle(tester);

      expect(pages(), findsNWidgets(2));
      final loads = noteBloc.dispatched.whereType<LoadNoteContent>().toList();
      expect(loads, hasLength(1));
      expect(loads.single.noteId, linkTarget.id);

      await popPushed(tester);
      await teardownPage(tester);
    });

    testWidgets('a throwing lookup shows the error snackbar and pushes '
        'nothing', (tester) async {
      await loadAndPark(tester, 'see [[$targetTitle]] now\nx');

      GetIt.I.unregister<NoteStorageService>();
      GetIt.I.registerSingleton<NoteStorageService>(throwingStorage);
      try {
        // `see ` is four visible columns, then the thirteen glyphs of the
        // title: column 10.5 is its middle.
        await tester.tapAt(visiblePoint(tester, 0, 10.5));
        await tester.pump();
        await settleUntil(
          tester,
          () => find
              .text(AppLocalizationsEn().linkOpenFailed)
              .evaluate()
              .isNotEmpty,
        );

        expect(pages(), findsOneWidget, reason: 'a throw pushes nothing');
      } finally {
        GetIt.I.unregister<NoteStorageService>();
        GetIt.I.registerSingleton<NoteStorageService>(storageService);
      }
      await teardownPage(tester);
    });
  });

  group("the app bar's leading pair and its menu", () {
    late Folder menuFolder;
    late NoteMetadata menuNote;

    setUp(() async {
      menuFolder = await db.folderDao.createFolder(name: 'Training plans');
      menuNote = await storageService.createNote(
        folderId: menuFolder.id,
        title: 'Squat day',
        content: 'warm up',
      );
    });

    tearDown(() async {
      // The delete case already took the note out of the FTS index, and
      // asking the external-content table to drop the same row twice is
      // what reads as a malformed database image.
      final note = await db.noteDao.getNoteById(menuNote.id);
      if (note != null && !note.isDeleted) {
        await db.noteDao.hardDeleteNote(menuNote.id);
      } else if (note != null) {
        await (db.delete(db.notes)..where((n) => n.id.equals(note.id))).go();
      }
      await db.folderDao.hardDeleteFolder(menuFolder.id);
    });

    /// The editor pushed over a route stamped as this note's folder — the
    /// stack "Open folder" is meant to walk back to, and a page for delete
    /// to pop onto. The folder page itself is a stand-in: what the helper
    /// reads is the stamp, not the widget.
    Future<void> pushEditorOverFolder(
      WidgetTester tester, {
      Folder? below,
    }) async {
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
            BlocProvider<MarkdownBarBloc>.value(value: barBloc),
            BlocProvider<CounterBloc>.value(value: counterBloc),
            BlocProvider<ImportExportBloc>.value(value: exportBloc),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            navigatorObservers: [AppNavigator.routeObserver],
            home: const Scaffold(body: Text('root')),
          ),
        ),
      );
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      final folder = NavDestination.folder(
        folderId: (below ?? menuFolder).id,
        title: (below ?? menuFolder).name,
      );
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('the folder below')),
          settings: RouteSettings(name: folder.kind.name, arguments: folder),
        ),
      );
      await tester.pumpAndSettle();
      navigator.push(
        MaterialPageRoute<void>(
          builder: (_) => OptimizedNoteEditorPage(
            folderId: menuFolder.id,
            noteId: menuNote.id,
            metadata: menuNote,
          ),
        ),
      );
      await tester.pumpAndSettle();
      noteBloc.emitContentLoaded(menuNote, 'warm up');
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
    }

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
    }

    /// [pushEditorOverFolder] for a note that does not exist yet: no id, no
    /// metadata, nothing to label until the early create lands.
    Future<void> pushNewNoteEditor(WidgetTester tester) async {
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
            BlocProvider<MarkdownBarBloc>.value(value: barBloc),
            BlocProvider<CounterBloc>.value(value: counterBloc),
            BlocProvider<ImportExportBloc>.value(value: exportBloc),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            navigatorObservers: [AppNavigator.routeObserver],
            home: OptimizedNoteEditorPage(folderId: menuFolder.id),
          ),
        ),
      );
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
    }

    /// Types [text] at the caret, the way the delete case does — the edit has
    /// to go through the controller for the save coordinator to see it.
    Future<void> type(WidgetTester tester, String text) async {
      final controller = editorOf(tester).controller;
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 0,
      );
      controller.replaceSelection(text);
      await tester.pump();
    }

    /// Opens the menu and its Label row, waiting for the fresh metadata read
    /// the handler does before it can show the sheet.
    Future<void> openLabelSheet(WidgetTester tester) async {
      await openMenu(tester);
      await tester.tap(find.text(AppLocalizationsEn().labelAction));
      await tester.pumpAndSettle();
      await settleUntil(
        tester,
        () => find.byType(LabelSwatchStrip).evaluate().isNotEmpty,
      );
      await tester.pumpAndSettle();
    }

    /// Takes notes an early create left behind back out of the database, so
    /// the folder this group hard-deletes in `tearDown` is empty.
    Future<void> discardNotes(WidgetTester tester, List<String> ids) async {
      for (final id in ids) {
        await tester.runAsync(() => db.noteDao.hardDeleteNote(id));
      }
    }

    testWidgets('the bar leads with the back arrow paired with the drawer', (
      tester,
    ) async {
      await pushEditorOverFolder(tester);

      expect(find.byType(LeadingNavPair), findsOneWidget);
      expect(find.byType(BackButtonIcon), findsOneWidget);
      expect(find.byIcon(Icons.menu_rounded), findsOneWidget);
      expect(find.byIcon(Icons.more_vert), findsOneWidget);

      await teardownPage(tester);
    });

    // The editor answers the Mac's Esc with a dismissal, which a page, unlike
    // a panel, must not follow. The test binding sends AppKit's selector for
    // a key the app left unhandled, as this one is.
    testWidgets('on the Mac Esc in the text leaves the note open', (
      tester,
    ) async {
      await pushEditorOverFolder(tester);
      final editor = tester.widget<CodeEditor>(find.byType(CodeEditor));
      editor.focusNode!.requestFocus();
      await settle(tester);
      expect(tester.testTextInput.hasAnyClients, isTrue);

      expect(await tester.sendKeyEvent(LogicalKeyboardKey.escape), isFalse);
      await settle(tester);
      expect(editorFinder.hitTestable(), findsOneWidget);
      expect(editor.focusNode!.hasFocus, isTrue);

      await teardownPage(tester);
    }, variant: const MacLayoutVariant());

    testWidgets('the drawer half opens the editor drawer', (tester) async {
      await pushEditorOverFolder(tester);

      final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold).last);
      expect(scaffold.isDrawerOpen, isFalse);

      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();

      expect(scaffold.isDrawerOpen, isTrue);

      await teardownPage(tester);
    });

    testWidgets('the menu opens on the note folder, then the note actions', (
      tester,
    ) async {
      await pushEditorOverFolder(tester);
      await openMenu(tester);

      final l10n = AppLocalizationsEn();
      // The item's type argument is private to the menu widget, so the rows
      // are counted by predicate rather than by `byType`.
      expect(
        find.byWidgetPredicate((widget) => widget is PopupMenuItem),
        findsNWidgets(8),
      );
      expect(find.text(menuFolder.name), findsOneWidget);
      expect(find.text(l10n.openFolder), findsOneWidget);
      expect(find.text(l10n.editTitle), findsOneWidget);
      expect(find.text(l10n.moveToFolder), findsOneWidget);
      expect(find.text(l10n.labelAction), findsOneWidget);
      expect(find.text(l10n.shareNote), findsOneWidget);
      expect(find.text(l10n.chart), findsOneWidget);
      expect(find.text(l10n.deleteNote), findsOneWidget);
      expect(find.text(l10n.settings), findsOneWidget);
      // Chart between Send a copy and Delete (note charts L26).
      expect(
        tester.getCenter(find.text(l10n.chart)).dy,
        inExclusiveRange(
          tester.getCenter(find.text(l10n.shareNote)).dy,
          tester.getCenter(find.text(l10n.deleteNote)).dy,
        ),
      );
      // Appearance sits with move, ahead of sharing and deleting.
      expect(
        tester.getCenter(find.text(l10n.labelAction)).dy,
        inExclusiveRange(
          tester.getCenter(find.text(l10n.moveToFolder)).dy,
          tester.getCenter(find.text(l10n.shareNote)).dy,
        ),
      );

      await tester.tapAt(const Offset(400, 8));
      await tester.pumpAndSettle();
      await teardownPage(tester);
    });

    testWidgets("the menu never names a folder that is a tombstone", (
      tester,
    ) async {
      // A tombstone a pull brought without its data is stored under its id
      // as its name; the row reads the generic label instead.
      await tester.runAsync(
        () => db.customStatement(
          'UPDATE folders SET name = id, is_deleted = 1 WHERE id = ?',
          [menuFolder.id],
        ),
      );
      await pushEditorOverFolder(tester);
      await openMenu(tester);

      expect(find.text(menuFolder.id), findsNothing);
      expect(find.text(AppLocalizationsEn().folders), findsOneWidget);

      await tester.tapAt(const Offset(400, 8));
      await tester.pumpAndSettle();
      await teardownPage(tester);
    });

    PopupMenuItem labelItem(WidgetTester tester) =>
        tester.widget(
              find.ancestor(
                of: find.text(AppLocalizationsEn().labelAction),
                matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
              ),
            )
            as PopupMenuItem;

    testWidgets('a brand-new note shows the Label row disabled (U2.8)', (
      tester,
    ) async {
      await pushNewNoteEditor(tester);
      await openMenu(tester);

      final l10n = AppLocalizationsEn();
      // Disabled, never removed: the menu keeps its shape before and after
      // the early create.
      expect(find.text(l10n.labelAction), findsOneWidget);
      expect(
        find.byWidgetPredicate((widget) => widget is PopupMenuItem),
        findsNWidgets(8),
      );
      expect(
        labelItem(tester).enabled,
        isFalse,
        reason: 'a note with no id has no row to carry a colour',
      );

      await tester.tap(find.text(l10n.labelAction), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(noteBloc.dispatched.whereType<SetOptimizedNoteLabel>(), isEmpty);
      expect(find.text(l10n.labelAction), findsOneWidget);

      await tester.tapAt(const Offset(400, 8));
      await tester.pumpAndSettle();
      await teardownPage(tester);
    });

    testWidgets('the Label row appears once the early create lands', (
      tester,
    ) async {
      await pushNewNoteEditor(tester);
      final created = <String>[];
      final sub = noteBloc.stream.listen((state) {
        if (state is OptimizedNoteCreated) created.add(state.metadata.id);
      });
      addTearDown(sub.cancel);

      await openMenu(tester);
      expect(labelItem(tester).enabled, isFalse);
      await tester.tapAt(const Offset(400, 8));
      await tester.pumpAndSettle();

      await type(tester, 'bench press');
      await settleUntil(
        tester,
        () =>
            noteBloc.dispatched.whereType<CreateOptimizedNote>().isNotEmpty &&
            created.isNotEmpty,
      );
      await settle(tester);

      await openMenu(tester);

      expect(
        find.text(AppLocalizationsEn().labelAction),
        findsOneWidget,
        reason: 'adopting the new id has to rebuild the bar that reads it',
      );
      expect(
        labelItem(tester).enabled,
        isTrue,
        reason: 'adopting the new id has to rebuild the bar that reads it',
      );

      await tester.tapAt(const Offset(400, 8));
      await tester.pumpAndSettle();
      await teardownPage(tester);
      await discardNotes(tester, created);
    });

    testWidgets('a quit right after the first words finds the new note in the '
        'database, with what was typed after its create went out', (
      tester,
    ) async {
      await pushNewNoteEditor(tester);
      final created = <String>[];
      final sub = noteBloc.stream.listen((state) {
        if (state is OptimizedNoteCreated) created.add(state.metadata.id);
      });
      addTearDown(sub.cancel);

      final controller = editorOf(tester).controller;
      controller.text = 'bench press';
      controller.text = 'bench press 5x5';
      await flushUnsavedWork(tester);

      expect(
        noteBloc.dispatched.whereType<CreateOptimizedNote>().single.content,
        'bench press',
      );
      final stored = await tester.runAsync(
        () => storageService.loadNoteWithContent(created.single),
      );
      expect(stored?.content, 'bench press 5x5');

      await teardownPage(tester);
      await discardNotes(tester, created);
    });

    testWidgets('a quit stores the caret of a note it has just created', (
      tester,
    ) async {
      await pushNewNoteEditor(tester);
      final created = <String>[];
      final sub = noteBloc.stream.listen((state) {
        if (state is OptimizedNoteCreated) created.add(state.metadata.id);
      });
      addTearDown(sub.cancel);

      editorOf(tester).controller
        ..text = 'warm up\nsquat 5x5'
        ..selection = const CodeLineSelection.collapsed(index: 1, offset: 5);
      await flushUnsavedWork(tester);

      final position = await tester.runAsync(
        () => positions.getPosition(created.single),
      );
      expect(position?.editorLineIndex, 1);
      expect(position?.editorColumnOffset, 5);

      await teardownPage(tester);
      await tester.runAsync(() => positions.deletePosition(created.single));
      await discardNotes(tester, created);
    });

    testWidgets('a quit within the auto-save delay finds the edit in the '
        'database; a page that is gone is asked no more', (tester) async {
      final before = unsavedWork.held;
      await pushEditorOverFolder(tester);
      expect(unsavedWork.held, before + 1);
      final controller = editorOf(tester).controller;
      controller.text = 'typed just before the quit';
      noteBloc.clearDispatched();
      await flushUnsavedWork(tester);

      final stored = await tester.runAsync(
        () => storageService.loadNoteWithContent(menuNote.id),
      );
      expect(stored?.content, 'typed just before the quit');

      await teardownPage(tester);
      expect(unsavedWork.held, before);
    });

    for (final (name, leave) in [
      ('a quit', flushUnsavedWork),
      (
        'a pause',
        (WidgetTester tester) async {
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.inactive,
          );
          await settle(tester);
          tester.binding.handleAppLifecycleStateChanged(
            AppLifecycleState.resumed,
          );
        },
      ),
    ]) {
      testWidgets('$name before the note has loaded keeps the stored reading '
          'position', (tester) async {
        await savePosition(tester, 2, 3);
        await pumpPage(tester);
        await settle(tester);

        await leave(tester);

        final position = await tester.runAsync(
          () => positions.getPosition(noteId),
        );
        expect(position?.editorLineIndex, 2);
        expect(position?.editorColumnOffset, 3);
        await teardownPage(tester);
      });
    }

    testWidgets('U2.2 a rename to a taken title warns in the dialog, and the '
        'reverted save puts the stored title back in the bar', (tester) async {
      // Drift runs outside the test's fake clock.
      final sibling = (await tester.runAsync(
        () => storageService.createNote(
          folderId: menuFolder.id,
          title: 'Bench day',
          content: '',
        ),
      ))!;
      addTearDown(
        () => tester.runAsync(() => db.noteDao.hardDeleteNote(sibling.id)),
      );
      await pushEditorOverFolder(tester);
      final l10n = AppLocalizationsEn();

      await tester.tap(find.text(menuNote.title));
      await tester.pumpAndSettle();

      final field = find.descendant(
        of: find.byType(AlertDialog),
        matching: find.byType(TextField),
      );
      expect(
        tester.widget<TextField>(field).controller!.selection,
        TextSelection(baseOffset: 0, extentOffset: menuNote.title.length),
        reason: 'the title opens selected whole, so typing replaces it',
      );

      await tester.enterText(field, 'Bench day');
      final warning = find.text(l10n.noteTitleAlreadyExists('Bench day'));
      await settleUntil(tester, () => warning.evaluate().isNotEmpty);

      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(l10n.save),
        ),
      );
      await tester.pumpAndSettle();
      expect(appBar(tester).title, 'Bench day');

      await tester.pump(const Duration(seconds: 6));
      await settleUntil(tester, () => appBar(tester).title == menuNote.title);
      expect(find.text('Bench day'), findsNothing);

      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      await teardownPage(tester);
    });

    testWidgets('picking a swatch dispatches SetOptimizedNoteLabel once', (
      tester,
    ) async {
      await pushEditorOverFolder(tester);
      noteBloc.clearDispatched();

      await openLabelSheet(tester);
      expect(find.byType(LabelSwatchStrip), findsOneWidget);

      await tester.tap(find.bySemanticsLabel(AppLocalizationsEn().labelRed));
      await tester.pumpAndSettle();
      await settle(tester);

      final picks = noteBloc.dispatched
          .whereType<SetOptimizedNoteLabel>()
          .toList();
      expect(picks, hasLength(1));
      expect(picks.single.noteId, menuNote.id);
      expect(picks.single.label, ItemLabel.red);
      expect(find.byType(LabelSwatchStrip), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('picking the current value dispatches nothing', (tester) async {
      await pushEditorOverFolder(tester);
      // Written *after* the push, so `widget.metadata` still says "none":
      // the sheet has to read the row rather than the value it was handed.
      await tester.runAsync(
        () => storageService.setNoteLabel(menuNote.id, ItemLabel.red),
      );
      noteBloc.clearDispatched();

      await openLabelSheet(tester);

      expect(
        tester.widget<LabelSwatchStrip>(find.byType(LabelSwatchStrip)).value,
        ItemLabel.red,
      );

      await tester.tap(find.bySemanticsLabel(AppLocalizationsEn().labelRed));
      await tester.pumpAndSettle();
      await settle(tester);

      expect(noteBloc.dispatched.whereType<SetOptimizedNoteLabel>(), isEmpty);
      expect(find.byType(LabelSwatchStrip), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('dismissing the sheet dispatches nothing', (tester) async {
      await pushEditorOverFolder(tester);
      noteBloc.clearDispatched();

      await openLabelSheet(tester);
      await tester.tapAt(const Offset(400, 8));
      await tester.pumpAndSettle();
      await settle(tester);

      expect(noteBloc.dispatched.whereType<SetOptimizedNoteLabel>(), isEmpty);
      expect(find.byType(LabelSwatchStrip), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('labelling a deleted note says so instead of opening the '
        'sheet', (tester) async {
      // A second editor over the same note — a `[[wiki link]]` back to A —
      // can delete it and pop onto this one, and a merge can tombstone it
      // outright. The row is still readable, so only the service's tombstone
      // guard stands between the menu and a write the DAO refuses in silence.
      await pushEditorOverFolder(tester);
      await tester.runAsync(() => storageService.deleteNote(menuNote.id));
      noteBloc.clearDispatched();

      await openMenu(tester);
      await tester.tap(find.text(AppLocalizationsEn().labelAction));
      await tester.pumpAndSettle();
      await settleUntil(
        tester,
        () =>
            find.text(AppLocalizationsEn().noteNotFound).evaluate().isNotEmpty,
      );

      expect(find.byType(LabelSwatchStrip), findsNothing);
      // The editor lays itself out around the keyboard, so its notices ride
      // the overlay road, never a Scaffold's SnackBar.
      expect(find.byType(OverlaySnackbarBody), findsOneWidget);
      expect(noteBloc.dispatched.whereType<SetOptimizedNoteLabel>(), isEmpty);

      await teardownPage(tester);
    });

    testWidgets('Open folder pops back to the page below', (tester) async {
      await pushEditorOverFolder(tester);
      await openMenu(tester);

      await tester.tap(find.text(AppLocalizationsEn().openFolder));
      await tester.pumpAndSettle();
      // The row saves before it pops, and that save is a real round trip.
      await settleUntil(tester, () => pages().evaluate().isEmpty);
      await tester.pumpAndSettle();

      expect(find.text('the folder below'), findsOneWidget);
      expect(pages(), findsNothing);
      await teardownPage(tester);
    });

    testWidgets('Open folder on a note under a tombstone opens the nearest '
        'live folder', (tester) async {
      final parent = (await tester.runAsync(
        () => db.folderDao.createFolder(name: 'Strength'),
      ))!;
      addTearDown(() => db.folderDao.hardDeleteFolder(parent.id));
      await tester.runAsync(
        () => db.customStatement(
          'UPDATE folders SET parent_id = ?, is_deleted = 1 WHERE id = ?',
          [parent.id, menuFolder.id],
        ),
      );
      await pushEditorOverFolder(tester, below: parent);
      await openMenu(tester);

      await tester.tap(find.text(AppLocalizationsEn().openFolder));
      await tester.pumpAndSettle();
      await settleUntil(tester, () => pages().evaluate().isEmpty);
      await tester.pumpAndSettle();

      expect(find.text('the folder below'), findsOneWidget);
      expect(pages(), findsNothing);
      await teardownPage(tester);
    });

    testWidgets('Open folder on a note under a tombstone with no live '
        'ancestor opens the root', (tester) async {
      await tester.runAsync(
        () => db.customStatement(
          'UPDATE folders SET is_deleted = 1 WHERE id = ?',
          [menuFolder.id],
        ),
      );
      // The tombstone's own page is on the stack: the row must not go back
      // to it.
      await pushEditorOverFolder(tester);
      await openMenu(tester);

      await tester.tap(find.text(AppLocalizationsEn().openFolder));
      await tester.pumpAndSettle();
      await settleUntil(tester, () => pages().evaluate().isEmpty);
      await tester.pumpAndSettle();

      expect(find.text('root'), findsOneWidget);
      expect(find.text('the folder below'), findsNothing);
      await teardownPage(tester);
    });

    testWidgets('deleting dispatches the delete, saves nothing, and pops', (
      tester,
    ) async {
      await pushEditorOverFolder(tester);
      final controller = editorOf(tester).controller;
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 'warm up'.length,
      );
      controller.replaceSelection(' more');
      await tester.pump();
      noteBloc.clearDispatched();

      await openMenu(tester);
      await tester.tap(find.text(AppLocalizationsEn().deleteNote));
      // The dialog waits on the "Confirm before delete" read, a real
      // database round trip (record D24).
      await settle(tester);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Delete'));
      await tester.pumpAndSettle();
      await settle(tester);

      final deletes = noteBloc.dispatched
          .whereType<DeleteOptimizedNote>()
          .toList();
      expect(deletes, hasLength(1));
      expect(deletes.single.noteId, menuNote.id);
      expect(
        pages(),
        findsNothing,
        reason: 'the page pops itself once the delete is dispatched',
      );
      // The unsaved edit above is deliberate: the exit save the page runs on
      // every other way out must not run on this one.
      expect(
        noteBloc.updates,
        isEmpty,
        reason: 'a save around the delete would write into a tombstone',
      );

      // Past the auto-save debounce, with the page still being torn down.
      await tester.pump(const Duration(seconds: 8));
      await settle(tester);
      expect(noteBloc.updates, isEmpty);

      await teardownPage(tester);
    });

    testWidgets('with "Confirm before delete" off, Delete dispatches at once '
        '(record D24)', (tester) async {
      await tester.runAsync(() => settings.setConfirmDelete(false));
      try {
        await pushEditorOverFolder(tester);
        noteBloc.clearDispatched();

        await openMenu(tester);
        await tester.tap(find.text(AppLocalizationsEn().deleteNote));
        await settle(tester);
        await tester.pumpAndSettle();
        await settle(tester);

        expect(find.byType(AlertDialog), findsNothing);
        expect(find.widgetWithText(FilledButton, 'Delete'), findsNothing);
        final deletes = noteBloc.dispatched
            .whereType<DeleteOptimizedNote>()
            .toList();
        expect(deletes, hasLength(1));
        expect(deletes.single.noteId, menuNote.id);
        expect(pages(), findsNothing);
      } finally {
        await tester.runAsync(() => settings.setConfirmDelete(true));
      }

      await teardownPage(tester);
    });

    testWidgets('two fast Back taps pop the editor once', (tester) async {
      // D-2: the handler awaits the exit save, and a second Back arriving
      // inside that await used to run the whole exit again — taking the
      // folder page underneath with it.
      await pushEditorOverFolder(tester);

      await tester.tap(find.byType(BackButtonIcon));
      await tester.pump(const Duration(milliseconds: 1));
      await tester.tap(find.byType(BackButtonIcon), warnIfMissed: false);
      await tester.pumpAndSettle();
      await settleUntil(tester, () => pages().evaluate().isEmpty);
      await tester.pumpAndSettle();

      expect(pages(), findsNothing);
      expect(find.text('the folder below'), findsOneWidget);
      expect(find.text('root'), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('Back with the drawer open closes the drawer and leaves the '
        'page able to exit', (tester) async {
      // A drawer adds a local-history entry to the route, but the page's
      // `PopScope(canPop: false)` still wins `popDisposition`, so the Back
      // reaches the exit handler; its pop must close the drawer and must not
      // leave the exit latch set on a page that is still showing.
      await pushEditorOverFolder(tester);

      final scaffold = tester.state<ScaffoldState>(find.byType(Scaffold).last);
      await tester.tap(find.byIcon(Icons.menu_rounded));
      await tester.pumpAndSettle();
      expect(scaffold.isDrawerOpen, isTrue);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(scaffold.isDrawerOpen, isFalse);
      expect(pages(), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await settleUntil(tester, () => pages().evaluate().isEmpty);
      await tester.pumpAndSettle();

      expect(pages(), findsNothing);
      expect(find.text('the folder below'), findsOneWidget);

      await teardownPage(tester);
    });

    testWidgets('U2.7 the app bar toggle focuses the open field; the row X '
        'is the one way out', (tester) async {
      await pushEditorOverFolder(tester);
      final toggle = find.descendant(
        of: find.byType(NoteAppBar),
        matching: find.byIcon(Icons.search),
      );
      final focusedField = find.descendant(
        of: find.byType(NoteSearchBar),
        matching: find.byWidgetPredicate(
          (w) => w is EditableText && w.focusNode.hasFocus,
        ),
      );

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byType(NoteSearchBar), findsOneWidget);

      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(focusedField, findsNothing);

      await tester.tap(toggle);
      await tester.pumpAndSettle();
      expect(find.byType(NoteSearchBar), findsOneWidget);
      expect(focusedField, findsOneWidget);

      await tester.tap(find.byTooltip(AppLocalizationsEn().closeSearch));
      await tester.pumpAndSettle();

      expect(find.byType(NoteSearchBar), findsNothing);
      expect(toggle, findsOneWidget);

      await teardownPage(tester);
    });

    testWidgets('sharing goes through the import/export bloc, not the '
        'share sheet', (tester) async {
      await pushEditorOverFolder(tester);
      exportService.shared.clear();

      await openMenu(tester);
      await tester.tap(find.text(AppLocalizationsEn().shareNote));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppLocalizationsEn().exportAsMarkdown));
      await tester.pumpAndSettle();
      await settleUntil(tester, () => exportService.shared.isNotEmpty);

      expect(exportService.shared, hasLength(1));
      expect(exportService.shared.single.format, ExportFormat.markdown);

      await teardownPage(tester);
    });

    testWidgets('Chart writes the note first, as Share does, then opens the '
        'door on its id and title', (tester) async {
      final tracked = <String>[];
      OptimizedNoteEditorPage.autoSaveFactory =
          ({required onSave, required onChangeDetected}) => _RecordingAutoSave(
            onSave: onSave,
            onChangeDetected: onChangeDetected,
            tracked: tracked,
          );
      addTearDown(() => OptimizedNoteEditorPage.autoSaveFactory = null);
      final door = _RecordingChartDoor(() => tracked.toList());
      final before = OptimizedNoteEditorPage.chartDoor;
      OptimizedNoteEditorPage.chartDoor = door;
      addTearDown(() => OptimizedNoteEditorPage.chartDoor = before);
      await pushEditorOverFolder(tester);

      await openMenu(tester);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.noteMenuChart),
        findsOneWidget,
      );
      await tester.tap(find.text(AppLocalizationsEn().chart));
      await tester.pumpAndSettle();
      await settleUntil(tester, () => door.opened.isNotEmpty);

      expect(door.opened, [(noteId: menuNote.id, title: menuNote.title)]);
      expect(door.savesAtOpen.single, contains('force'));

      await teardownPage(tester);
    });

    testWidgets("Chart opens nothing when the stored row turns out to be "
        "the partner's (M)", (tester) async {
      final rows = _PartnerRowStorage(repository: noteRepository);
      await tester.runAsync(rows.initialize);
      GetIt.I
        ..unregister<NoteStorageService>()
        ..registerSingleton<NoteStorageService>(rows);
      addTearDown(
        () => GetIt.I
          ..unregister<NoteStorageService>()
          ..registerSingleton<NoteStorageService>(storageService),
      );
      final door = _RecordingChartDoor(() => const []);
      final before = OptimizedNoteEditorPage.chartDoor;
      OptimizedNoteEditorPage.chartDoor = door;
      addTearDown(() => OptimizedNoteEditorPage.chartDoor = before);
      await pushEditorOverFolder(tester);

      await openMenu(tester);
      await tester.tap(find.text(AppLocalizationsEn().chart));
      await tester.pumpAndSettle();
      await settleUntil(tester, () => rows.answered > 0);
      await settle(tester);

      expect(door.opened, isEmpty);

      await teardownPage(tester);
    });
  });

  /// The ids an accessibility-tree driver targets. The editor's own nodes —
  /// one per visible line plus the text field — must survive the annotation,
  /// which is why it is an explicit-children container rather than a merge.
  group('editor quality of life (R2a)', () {
    const taskContent = '- [ ] squat 5x5\nplain line';
    // The item above lifts the nesting cap, so the bar's Indent can nest
    // the second one.
    const listContent = '- warm-up\n- squat 5x5\nthird line';
    final tallContent = List.generate(60, (i) => 'line $i').join('\n');

    Future<CodeLineEditingController> loadText(
      WidgetTester tester,
      String text,
    ) async {
      await pumpPage(tester);
      noteBloc.emitContentLoaded(metadataFor(text), text);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      return editorOf(tester).controller;
    }

    MarkdownBar bar(WidgetTester tester) => tester.widget<MarkdownBar>(
      find.byType(MarkdownBar, skipOffstage: false),
    );

    FocusNode focusOf(WidgetTester tester) => editorOf(tester).focusNode;

    /// Lets the debounced font-size write out (fake clock), then lets its
    /// statement complete (real clock), so no timer outlives the test.
    Future<void> flushFontSizeWrite(WidgetTester tester) async {
      await tester.pump(
        SettingsService.defaultWriteDebounce + const Duration(milliseconds: 50),
      );
      await settle(tester);
    }

    double scrollOffset(WidgetTester tester) =>
        editorOf(tester).scrollController.verticalScroller.offset;

    /// A focus change applies in a microtask after the first pump's frame,
    /// so whatever it rebuilds lands one frame later.
    Future<void> focusEditor(WidgetTester tester) async {
      focusOf(tester).requestFocus();
      await tester.pump();
      await tester.pump();
    }

    /// Asks the page's own span builder for line [index] as it would render
    /// now. The reveal predicate is read at call time, so this is what the
    /// editor lays out on its next pass.
    bool paintsBox(WidgetTester tester, int index) {
      final controller = editorOf(tester).controller;
      final span = controller.buildTextSpan(
        context: tester.element(find.byType(CodeEditor, skipOffstage: false)),
        index: index,
        textSpan: TextSpan(text: controller.codeLines[index].text),
        style: const TextStyle(fontSize: FontConstants.defaultFontSize),
      );
      var found = false;
      span.visitChildren((child) {
        if (child is EditorCheckboxSpan) found = true;
        return !found;
      });
      return found;
    }

    testWidgets('E5: an unfocused editor conceals the caret line and its box '
        'toggles without raising focus', (tester) async {
      final controller = await loadText(tester, taskContent);
      expect(
        controller.selection,
        const CodeLineSelection.collapsed(index: 0, offset: 0),
        reason: 'a note with no saved position opens at the top',
      );
      expect(focusOf(tester).hasFocus, isFalse);
      expect(paintsBox(tester, 0), isTrue, reason: 'nothing reveals line 0');

      final lineBox = CodeFieldRenderForTesting.of(
        tester.renderObject(find.byType(CodeEditor)),
      ).lineHeight;
      await tester.tapAt(
        tester.getTopLeft(find.byType(CodeEditor)) +
            Offset(AppSpacing.xl + 2, AppSpacing.lg + lineBox / 2),
      );
      await tester.pump();

      expect(controller.codeLines[0].text, '- [x] squat 5x5');
      expect(
        focusOf(tester).hasFocus,
        isFalse,
        reason: 'a toggle never focuses',
      );

      await focusEditor(tester);
      expect(
        paintsBox(tester, 0),
        isFalse,
        reason: 'with focus the caret line reveals its raw marker',
      );
      await teardownPage(tester);
    });

    testWidgets('E4: the bar\'s Paste focuses the editor and inserts at the '
        'caret', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async => call.method == 'Clipboard.getData'
            ? <String, Object?>{'text': 'pasted '}
            : null,
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final controller = await loadText(tester, content);
      expect(focusOf(tester).hasFocus, isFalse);

      bar(tester).onPaste!();
      await tester.pump();
      await tester.pump();

      expect(focusOf(tester).hasFocus, isTrue);
      expect(controller.codeLines[0].text, 'pasted first line');
      await teardownPage(tester);
    });

    CustomMarkdownShortcut heading(int level) => CustomMarkdownShortcut(
      id: 'header_level_$level',
      label: 'H$level',
      iconCodePoint: 0xe167,
      iconFontFamily: 'MaterialIcons',
      beforeText: '${'#' * level} ',
      afterText: '',
      isDefault: true,
      insertType: 'header',
    );

    // U2.1: a bar edit on an unfocused editor focuses it first, or the
    // edit lands with no caret on screen and no keyboard to go on with.
    testWidgets('U2.1: Bold, Indent and the H menu focus an unfocused editor '
        'and edit at the caret', (tester) async {
      final controller = await loadText(tester, listContent);
      controller.selection = const CodeLineSelection.collapsed(
        index: 1,
        offset: 11,
      );
      await tester.pump();

      Future<void> unfocus() async {
        focusOf(tester).unfocus();
        await tester.pump();
        await tester.pump();
        expect(focusOf(tester).hasFocus, isFalse);
      }

      await unfocus();
      bar(tester).onIndent!();
      await tester.pump();
      await tester.pump();
      expect(focusOf(tester).hasFocus, isTrue, reason: 'indent');
      expect(controller.codeLines[1].text, '  - squat 5x5');

      await unfocus();
      bar(tester).onShortcutPressed(
        const CustomMarkdownShortcut(
          id: 'default_bold',
          label: 'Bold',
          iconCodePoint: 0xe238,
          iconFontFamily: 'MaterialIcons',
          beforeText: '**',
          afterText: '**',
          isDefault: true,
        ),
      );
      await tester.pump();
      await tester.pump();
      expect(focusOf(tester).hasFocus, isTrue, reason: 'bold');
      expect(controller.codeLines[1].text, contains('**'));

      await unfocus();
      controller.selection = const CodeLineSelection.collapsed(
        index: 2,
        offset: 0,
      );
      bar(tester).onShortcutPressed(heading(2));
      await tester.pump();
      await tester.pump();
      expect(focusOf(tester).hasFocus, isTrue, reason: 'H menu');
      expect(controller.codeLines[2].text, '## third line');
      await teardownPage(tester);
    });

    // U1 T10: Body text is the caret line's own level picked again, the
    // path the bar's menu takes; both heading shapes come off.
    for (final (name, text, index, expected) in [
      (
        'an ATX heading with a closing run',
        'intro\n## Squat ##',
        1,
        'intro\nSquat',
      ),
      ('a setext heading', 'Squat\n===\nafter', 0, 'Squat\nafter'),
    ]) {
      testWidgets('U1: Body text removes $name', (tester) async {
        final controller = await loadText(tester, text);
        controller.selection = CodeLineSelection.collapsed(
          index: index,
          offset: 0,
        );
        await tester.pump();

        final level = bar(tester).currentHeadingLevel!();
        expect(level, isNotNull);
        bar(tester).onShortcutPressed(heading(level!));
        await tester.pump();
        await tester.pump();

        expect(controller.text, expected);
        await teardownPage(tester);
      });
    }

    testWidgets('E9: the bar indents and outdents a list line, caret kept', (
      tester,
    ) async {
      final controller = await loadText(tester, listContent);
      controller.selection = const CodeLineSelection.collapsed(
        index: 1,
        offset: 11,
      );
      await tester.pump();

      bar(tester).onIndent!();
      await tester.pump();
      expect(controller.codeLines[1].text, '  - squat 5x5');
      expect(
        controller.selection,
        const CodeLineSelection.collapsed(index: 1, offset: 13),
      );

      bar(tester).onOutdent!();
      await tester.pump();
      expect(controller.codeLines[1].text, '- squat 5x5');
      expect(
        controller.selection,
        const CodeLineSelection.collapsed(index: 1, offset: 11),
      );
      expect(controller.text, listContent, reason: 'nothing else moved');
      await teardownPage(tester);
    });

    testWidgets('a capped Indent and an Outdent at column 0 are no edit: the '
        'note stays saved', (tester) async {
      final controller = await loadText(tester, listContent);
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 9,
      );
      await tester.pump();

      // The first item opens its list, so the cap holds it at column 0.
      bar(tester).onIndent!();
      await tester.pump();
      bar(tester).onOutdent!();
      await tester.pump();

      expect(controller.text, listContent);
      expect(appBar(tester).hasChanges, isFalse);
      expect(appBar(tester).saveStatusNotifier!.value, SaveStatus.saved);
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      expect(noteBloc.updates, isEmpty, reason: 'no save was scheduled');
      await teardownPage(tester);
    });

    testWidgets('E16: a keyboard rising over a focused caret reveals it', (
      tester,
    ) async {
      addTearDown(tester.view.resetViewInsets);
      final controller = await loadText(tester, tallContent);
      await focusEditor(tester);
      controller.selection = const CodeLineSelection.collapsed(
        index: 15,
        offset: 0,
      );
      await tester.pump();
      expect(
        scrollOffset(tester),
        0,
        reason: 'line 15 fits without a keyboard',
      );

      tester.view.viewInsets = FakeViewPadding(
        bottom: 250 * tester.view.devicePixelRatio,
      );
      await tester.pump();
      await tester.pump();

      expect(
        scrollOffset(tester),
        greaterThan(0),
        reason: 'the shrunken body would leave line 15 behind the keyboard',
      );
      await teardownPage(tester);
    });

    testWidgets('E19: a new note opens focused', (tester) async {
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
            BlocProvider<MarkdownBarBloc>.value(value: barBloc),
            BlocProvider<CounterBloc>.value(value: counterBloc),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            navigatorObservers: [AppNavigator.routeObserver],
            home: const OptimizedNoteEditorPage(folderId: folderId),
          ),
        ),
      );
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);

      expect(focusOf(tester).hasFocus, isTrue);
      await teardownPage(tester);
    });

    testWidgets('E19: an existing note opens unfocused', (tester) async {
      await loadNote(tester);

      expect(focusOf(tester).hasFocus, isFalse);
      await teardownPage(tester);
    });

    testWidgets('E20: the haptics setting reaches the wrapper and the bar', (
      tester,
    ) async {
      await tester.runAsync(() => settings.setHapticFeedback(false));
      await loadNote(tester);

      expect(editorOf(tester).hapticsEnabled, isFalse);
      expect(bar(tester).hapticsEnabled, isFalse);
      await teardownPage(tester);
    });

    testWidgets('E25: a font-size step keeps a focused caret in view', (
      tester,
    ) async {
      final controller = await loadText(tester, tallContent);
      await focusEditor(tester);
      controller.selection = const CodeLineSelection.collapsed(
        index: 15,
        offset: 0,
      );
      await tester.pump();
      expect(scrollOffset(tester), 0);

      for (var i = 0; i < 4; i++) {
        bar(tester).onIncreaseFontSize();
        await tester.pump();
        await tester.pump();
      }

      expect(scrollOffset(tester), greaterThan(0));
      await flushFontSizeWrite(tester);
      await teardownPage(tester);
    });

    /// Line [index] as it would render now, concealed leaves left out.
    String visibleText(WidgetTester tester, int index) {
      final controller = editorOf(tester).controller;
      final span = controller.buildTextSpan(
        context: tester.element(find.byType(CodeEditor, skipOffstage: false)),
        index: index,
        textSpan: TextSpan(text: controller.codeLines[index].text),
        style: const TextStyle(fontSize: FontConstants.defaultFontSize),
      );
      final out = StringBuffer();
      span.visitChildren((child) {
        if (child is TextSpan &&
            child.text != null &&
            (child.style?.color?.a ?? 1) > 0) {
          out.write(child.text);
        }
        return true;
      });
      return out.toString();
    }

    testWidgets('Y1: a find match inside a concealed url reveals its line '
        'while the search field holds focus', (tester) async {
      const link = '[video](https://youtube.com/x)';
      final controller = await loadText(tester, '$link\nplain line');
      expect(visibleText(tester, 0), isNot(contains('youtube')));

      await tester.tap(find.byIcon(Icons.search));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(NoteSearchBar),
          matching: find.byType(TextField),
        ),
        'youtube',
      );
      await settle(tester);

      expect(focusOf(tester).hasFocus, isFalse);
      expect(controller.selection.startIndex, 0);
      expect(
        controller.selection.startOffset,
        link.indexOf('youtube'),
        reason: 'find selects its match',
      );
      expect(visibleText(tester, 0), contains('youtube'));
      expect(editorOf(tester).revealWhenUnfocused?.value, isTrue);

      // A query that finds nothing reveals nothing (U2.7).
      await tester.enterText(
        find.descendant(
          of: find.byType(NoteSearchBar),
          matching: find.byType(TextField),
        ),
        'zzz',
      );
      await settle(tester);
      expect(editorOf(tester).revealWhenUnfocused?.value, isFalse);

      tester.state<NoteSearchBarState>(find.byType(NoteSearchBar)).close();
      await tester.pumpAndSettle();
      expect(editorOf(tester).revealWhenUnfocused?.value, isFalse);
      await teardownPage(tester);
    });

    testWidgets('Y13: Ctrl+B runs under the page\'s guard as one undo step', (
      tester,
    ) async {
      final controller = await loadText(tester, 'do squat now');
      expect(editorOf(tester).onFormatShortcut, isNotNull);
      await focusEditor(tester);
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 'do squat now'.length,
      );
      controller.replaceSelection(' typed');
      await tester.pump();
      controller.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 3,
        extentIndex: 0,
        extentOffset: 8,
      );
      await tester.pump();

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyB);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await settle(tester, rounds: 3);

      expect(controller.codeLines[0].text, 'do **squat** now typed');
      expect(controller.selectedText, 'squat');

      controller.undo();
      await tester.pump();
      expect(
        controller.codeLines[0].text,
        'do squat now typed',
        reason: 'one undo reverts the toggle, not the typing before it',
      );
      await teardownPage(tester);
    }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

    testWidgets('E25: an unfocused editor is not scrolled by a font-size '
        'step', (tester) async {
      final controller = await loadText(tester, tallContent);
      controller.selection = const CodeLineSelection.collapsed(
        index: 15,
        offset: 0,
      );
      await tester.pump();

      for (var i = 0; i < 4; i++) {
        bar(tester).onIncreaseFontSize();
        await tester.pump();
        await tester.pump();
      }

      expect(scrollOffset(tester), 0);
      await flushFontSizeWrite(tester);
      await teardownPage(tester);
    });
  });

  // Slice L1 — the page-level pins the completion pass could not reach:
  // each one is a promise of a widget suite that only the page can keep.
  group('the page keeps its widgets\' promises (L1)', () {
    final en = AppLocalizationsEn();

    Widget host({
      Widget home = const OptimizedNoteEditorPage(
        folderId: folderId,
        noteId: noteId,
      ),
      Locale locale = const Locale('en'),
      double textScale = 1.0,
    }) => MultiBlocProvider(
      providers: [
        BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
        BlocProvider<MarkdownBarBloc>.value(value: barBloc),
        BlocProvider<CounterBloc>.value(value: counterBloc),
      ],
      child: MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        navigatorObservers: [AppNavigator.routeObserver],
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: child!,
        ),
        home: home,
      ),
    );

    Future<CodeLineEditingController> loadText(
      WidgetTester tester,
      String text, {
      Locale locale = const Locale('en'),
      double textScale = 1.0,
    }) async {
      await tester.pumpWidget(host(locale: locale, textScale: textScale));
      noteBloc.emitContentLoaded(metadataFor(text), text);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      return editorOf(tester).controller;
    }

    String statsText(WidgetTester tester) => tester
        .widget<Text>(
          find
              .descendant(
                of: find.byType(NoteEditorStatsBar),
                matching: find.byType(Text),
              )
              .first,
        )
        .data!;

    testWidgets('a 360 x 780 de screen at 2.0: the body follows the text '
        'scale, the strip stays legible, the bar keeps its height', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 780);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.view.resetViewInsets);
      expect(SettingsKeys.defaultAutoBreakLongLines, isTrue);
      // A settings write lands on drift's isolate, so it needs real time.
      await tester.runAsync(() => settings.setShowStatsBar(true));
      final controller = await loadText(
        tester,
        '',
        locale: const Locale('de'),
        textScale: 2.0,
      );
      const scaled = FontConstants.defaultFontSize * 2.0;
      expect(
        tester.widget<CodeEditor>(find.byType(CodeEditor)).style!.fontSize,
        scaled,
      );

      // The reflow measures with the width calculator, padded as the page
      // pads it: at the scaled size a line holds (360 - 16 - 16 - 16) / 32
      // = 9 cells, where an unscaled calculator would leave lines of up to
      // 19. Every third word is "satzx", so a calculator one cell wider
      // (one that lost the scrollbar padding) joins it into a 10-cell line.
      editorOf(tester).focusNode.requestFocus();
      await tester.pump();
      await tester.pump();
      controller.replaceSelection(
        List.generate(12, (i) => i % 3 == 2 ? 'satzx' : 'satz').join(' '),
      );
      await tester.pump();
      await tester.pump();
      final maxCells =
          ((360 - 2 * AppSpacing.lg - AppConstants.editorScrollbarPadding) /
                  scaled)
              .floor();
      expect(maxCells, 9);
      final lines = [
        for (var i = 0; i < controller.lineCount; i++)
          controller.codeLines[i].text,
      ];
      expect(lines.length, greaterThan(1), reason: 'the paste was reflowed');
      for (final line in lines) {
        expect(line.length, lessThanOrEqualTo(maxCells), reason: line);
      }
      expect(
        lines.any((line) => line.split(' ').length > 1),
        isTrue,
        reason:
            'a line holds two words: the width is the scaled one, not '
            'a fallback that breaks at every space',
      );

      // The strip follows the system size up to its own cap, inside its
      // fixed height.
      final strip = find.byType(NoteEditorStatsBar);
      expect(tester.getSize(strip).height, NoteEditorStatsBar.statsBarHeight);
      final stripText = find
          .descendant(of: strip, matching: find.byType(Text))
          .first;
      expect(
        MediaQuery.textScalerOf(tester.element(stripText)).scale(10),
        closeTo(10 * NoteEditorStatsBar.maxTextScale, 1e-9),
      );
      // A clipped or ellipsized line throws nothing, so the fit is read off
      // the paragraph itself.
      expect(
        tester.renderObject<RenderParagraph>(stripText).didExceedMaxLines,
        isFalse,
        reason: statsText(tester),
      );

      final bar = find.byType(MarkdownBar);
      final height = tester.getSize(bar).height;
      final bottom = tester.getBottomLeft(bar).dy;
      tester.view.viewInsets = const FakeViewPadding(bottom: 300);
      await tester.pump();
      await tester.pump();
      expect(tester.getSize(bar).height, height);
      expect(tester.getBottomLeft(bar).dy, bottom - 300);

      tester.view.resetViewInsets();
      await tester.pump();
      await tester.pump();
      expect(tester.getSize(bar).height, height);
      expect(tester.getBottomLeft(bar).dy, bottom);
      expect(tester.takeException(), isNull);
      await teardownPage(tester);
    });

    testWidgets('a new note shows the hint until the first keystroke, and '
        'the first line keeps its height when it goes', (tester) async {
      await tester.pumpWidget(
        host(home: const OptimizedNoteEditorPage(folderId: folderId)),
      );
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      final hint = find.text(en.editorHint);
      expect(hint, findsOneWidget);
      CodeFieldRenderForTesting field() => CodeFieldRenderForTesting.of(
        tester.renderObject(find.byType(CodeEditor)),
      );
      final before = field().lineHeightOfLine(0);

      editorOf(tester).controller.replaceSelection('a');
      await tester.pump();
      await tester.pump();

      expect(hint, findsNothing);
      expect(field().lineHeightOfLine(0), before);
      await settle(tester);
      await teardownPage(tester);
    });

    testWidgets('the strip counts graphemes once the tracker has reported', (
      tester,
    ) async {
      // '👍👍 ok' is 7 code units and 5 characters. The stored length is
      // the code-unit fallback, accepted before the first report; the
      // loading body is blank, so it never reaches this page's screen.
      const text = '👍👍 ok';
      expect(text.length, 7);
      await tester.runAsync(() => settings.setShowStatsBar(true));
      await loadText(tester, text);

      expect(statsText(tester), en.noteStats(5, 1));
      await teardownPage(tester);
    });

    testWidgets('the stored length never outlives the load', (tester) async {
      const text = '👍👍 ok';
      final note = metadataFor(text);
      await tester.runAsync(() => settings.setShowStatsBar(true));
      await pumpPageFor(tester, note);
      await tester.pump();
      expect(
        find.byType(NoteEditorStatsBar),
        findsNothing,
        reason: 'the loading body is blank',
      );

      noteBloc.emitContentLoaded(note, text);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      expect(
        tester
            .widget<NoteEditorStatsBar>(find.byType(NoteEditorStatsBar))
            .fallbackCharCount,
        isNull,
      );
      expect(statsText(tester), en.noteStats(5, 1));

      // Emptied, the note shows its own count, never the stored 7.
      final controller = editorOf(tester).controller;
      controller.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 0,
        extentIndex: 0,
        extentOffset: text.length,
      );
      controller.replaceSelection('');
      await tester.pump(
        NoteEditorStatsTracker.debounceDelay + const Duration(milliseconds: 50),
      );
      await tester.pump();
      expect(statsText(tester), en.noteStats(0, 1));
      await settle(tester);
      await teardownPage(tester);
    });

    testWidgets('a link prompt stays up past 4.5 s and is gone by 5.5 s', (
      tester,
    ) async {
      await loadText(tester, content);
      editorOf(tester).onOpenLink!('https://example.com/squat');
      await tester.pump();
      final prompt = find.text(en.linkOpenPrompt('example.com'));
      expect(prompt, findsOneWidget);

      await tester.pump(const Duration(milliseconds: 4500));
      expect(prompt, findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1000));
      expect(prompt, findsNothing);
      await teardownPage(tester);
    });
  });

  group('automation identifiers', () {
    testWidgets('the loaded editor carries body, toolbar and overflow', (
      tester,
    ) async {
      await loadNote(tester);

      expect(
        find.bySemanticsIdentifier(SemanticsIds.editorBody),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.editorToolbar),
        findsOneWidget,
      );
      expect(
        find.bySemanticsIdentifier(SemanticsIds.editorMore),
        findsOneWidget,
      );
      expect(
        find.descendant(
          of: find.bySemanticsIdentifier(SemanticsIds.editorBody),
          matching: find.byType(ModernEditorWrapper),
        ),
        findsOneWidget,
        reason: 'the id has to sit on the editing surface, not beside it',
      );

      await teardownPage(tester);
    });
  });

  group('a change merged from another device (record §3.9)', () {
    const body = 'first line\nsecond line\nthird';
    late Folder syncFolder;
    late NoteMetadata synced;
    late NoteMetadata sibling;

    setUp(() async {
      syncFolder = await db.folderDao.createFolder(name: 'Synced');
      synced = await storageService.createNote(
        folderId: syncFolder.id,
        title: 'Squat log',
        content: body,
      );
      sibling = await storageService.createNote(
        folderId: syncFolder.id,
        title: 'Other',
        content: 'other',
      );
    });

    tearDown(() async {
      final rows = await db.select(db.notes).get();
      for (final row in rows.where((n) => n.folderId == syncFolder.id)) {
        if (row.isDeleted) {
          // A merged tombstone left the FTS index already.
          await db.customStatement('DELETE FROM notes WHERE id = ?', [row.id]);
        } else {
          await db.noteDao.hardDeleteNote(row.id);
        }
      }
      await db.folderDao.hardDeleteFolder(syncFolder.id);
    });

    /// The engine's second step on its own: the merge has committed, and the
    /// page hears of it now. [mergeFromElsewhere] with `announce: false`
    /// leaves the window between the two open, which is where a write that
    /// lands on the merged row belongs.
    Future<void> announceMerge(
      WidgetTester tester,
      String id, {
      String? previousParent,
      String? mergedBody,
    }) async {
      await tester.runAsync(
        () => noteRepository.announceMerged(
          [id],
          previousParents: previousParent == null
              ? const {}
              : {id: previousParent},
          bodies: mergedBody == null ? const {} : {id: mergedBody},
        ),
      );
      await settle(tester);
    }

    /// What the engine does for a pulled page: the merge beneath the
    /// repository, then `announceMerged`, which emits with `remote` set.
    Future<void> mergeFromElsewhere(
      WidgetTester tester,
      String id, {
      String? text,
      bool delete = false,
      String? folderId,
      bool settleAfter = true,
      bool announce = true,
    }) async {
      await tester.runAsync(() async {
        final local = (await db.noteDao.getNoteById(id))!;
        final newer = HlcTimestamp(
          wallTime: DateTime.now().millisecondsSinceEpoch + 60000,
          logicalCounter: 0,
          nodeId: 'other-device',
        );
        await db.noteDao.mergeNoteDocument(
          local.copyWith(
            hlcTimestamp: newer.toString(),
            deviceId: 'other-device',
            folderId: folderId ?? local.folderId,
            isDeleted: delete,
            deletedAt: Value(delete ? DateTime.now() : null),
          ),
          delete ? null : text,
        );
        if (announce) {
          // The body the merge wrote rides with the announcement, as the
          // engine's `SyncAppliedRow` carries it (R4).
          await noteRepository.announceMerged(
            [id],
            previousParents: folderId == null ? const {} : {id: local.folderId},
            bodies: delete ? const {} : {id: text ?? ''},
          );
        }
      });
      if (settleAfter) await settle(tester);
    }

    Future<String?> storedBody(WidgetTester tester, String id) =>
        tester.runAsync(() => db.contentChunkDao.loadContent(id));

    /// Lets the auto-save debounce run out, then the write it starts land.
    Future<void> autosave(WidgetTester tester) async {
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
    }

    /// [autosave] until the page is clean. A write that waited at the gate
    /// takes a round of its own, and the keystroke it kept pending is only
    /// re-armed once that write has landed — so one round is not always one
    /// write.
    Future<void> autosaveUntilSaved(WidgetTester tester) async {
      for (var i = 0; i < 6 && appBar(tester).hasChanges; i++) {
        await autosave(tester);
      }
    }

    Future<CodeLineEditingController> open(WidgetTester tester) async {
      await pumpPageFor(tester, synced);
      noteBloc.emitContentLoaded(synced, body);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      return editorOf(tester).controller;
    }

    /// The editor pushed over a page of its own, so it has somewhere to
    /// leave to.
    Future<void> openOverAPage(WidgetTester tester) async {
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
            BlocProvider<MarkdownBarBloc>.value(value: barBloc),
            BlocProvider<CounterBloc>.value(value: counterBloc),
            BlocProvider<ImportExportBloc>.value(value: exportBloc),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            navigatorObservers: [AppNavigator.routeObserver],
            home: const Scaffold(body: Text('beneath')),
          ),
        ),
      );
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute<void>(
              builder: (_) => OptimizedNoteEditorPage(
                folderId: synced.folderId,
                noteId: synced.id,
                metadata: synced,
              ),
            ),
          );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      noteBloc.emitContentLoaded(synced, body);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
    }

    Future<List<Note>> copies(WidgetTester tester) async =>
        (await tester.runAsync(
          () => db.noteDao.getNotesByFolder(syncFolder.id),
        ))!.where((n) => n.title.startsWith('Squat log (conflict')).toList();

    void type(CodeLineEditingController controller, String text) {
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 0,
      );
      controller.replaceSelection(text);
    }

    /// The live notes in the folder that are neither the seeded two nor a
    /// conflict copy — a deleted note's text kept as a new note.
    Future<List<Note>> keptAsNew(WidgetTester tester) async =>
        (await tester.runAsync(
              () => db.noteDao.getNotesByFolder(syncFolder.id),
            ))!
            .where(
              (n) =>
                  n.id != sibling.id &&
                  n.id != synced.id &&
                  !n.title.startsWith('Squat log (conflict'),
            )
            .toList();

    /// Routes the page's storage through [flakyStorage] for this test.
    void useFlakyStorage() {
      flakyStorage
        ..failCreates = 0
        ..createGate = null
        ..loadGate = null
        ..loads = 0;
      GetIt.I.unregister<NoteStorageService>();
      GetIt.I.registerSingleton<NoteStorageService>(flakyStorage);
      addTearDown(() {
        flakyStorage
          ..failCreates = 0
          ..createGate = null
          ..loadGate = null
          ..loads = 0;
        GetIt.I.unregister<NoteStorageService>();
        GetIt.I.registerSingleton<NoteStorageService>(storageService);
      });
    }

    Finder shown(String text) => find.text(text);

    Future<void> until(WidgetTester tester, String text) =>
        settleUntil(tester, () => shown(text).evaluate().isNotEmpty);

    NavigatorState navigatorOf(WidgetTester tester) =>
        tester.state<NavigatorState>(find.byType(Navigator));

    Future<void> pushDialog(WidgetTester tester) async {
      final navigator = navigatorOf(tester);
      unawaited(
        navigator.push(
          DialogRoute<void>(
            context: navigator.context,
            builder: (_) => const AlertDialog(content: Text('a dialog')),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    Future<void> popTop(WidgetTester tester) async {
      navigatorOf(tester).pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
    }

    testWidgets('a clean editor reloads the merged text in place, the caret '
        'kept, with a quiet message', (tester) async {
      final controller = await open(tester);
      controller.selection = const CodeLineSelection.collapsed(
        index: 1,
        offset: 3,
      );
      await tester.pump();

      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'first line\nsecond line, edited\nthird',
      );
      await settleUntil(tester, () => controller.text.contains('edited'));

      expect(controller.text, 'first line\nsecond line, edited\nthird');
      expect(controller.selection.baseIndex, 1);
      expect(controller.selection.baseOffset, 3);
      expect(appBar(tester).hasChanges, isFalse);
      expect(find.text('Updated from another device'), findsOneWidget);
      expect(await copies(tester), isEmpty);
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    // S5 review — a large note's first load splits its lines off the UI
    // isolate; a merge announced before that load lands found no text to
    // compare against, and the pre-merge body the load carried was adopted.
    testWidgets('a merge announced while a large note loads is not buried', (
      tester,
    ) async {
      final preMerge = 'old line\n' * 40000;
      await pumpPageFor(tester, synced);

      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'merged elsewhere',
        settleAfter: false,
      );
      await tester.pump();
      noteBloc.emitContentLoaded(synced, preMerge);
      await tester.pump();
      // The split runs on a real isolate.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      final controller = editorOf(tester).controller;
      await settleUntil(tester, () => controller.text == 'merged elsewhere');

      expect(controller.text, 'merged elsewhere');
      expect(appBar(tester).hasChanges, isFalse);
      expect(await storedBody(tester, synced.id), 'merged elsewhere');
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    // The replay's data-safety branch: a keystroke made once the large load
    // has landed, while the replayed handler reads the row, makes the typed
    // text the newer one — the arriving body is filed as a copy, not adopted.
    testWidgets('a merge replayed after a large load files a copy when the '
        'user typed meanwhile', (tester) async {
      final preMerge = 'old line\n' * 40000;
      useFlakyStorage();
      final reading = Completer<void>();
      flakyStorage.loadGate = reading;
      await pumpPageFor(tester, synced);

      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'merged elsewhere',
        settleAfter: false,
      );
      await tester.pump();
      noteBloc.emitContentLoaded(synced, preMerge);
      await tester.pump();
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 500)),
      );
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      final controller = editorOf(tester).controller;
      await settleUntil(tester, () => flakyStorage.loads > 0);
      expect(controller.text, preMerge);

      type(controller, 'mine ');
      await tester.pump();
      flakyStorage.loadGate = null;
      reading.complete();
      await settleUntil(
        tester,
        () => shown(
          "Another device's version was saved as a copy",
        ).evaluate().isNotEmpty,
      );

      expect(controller.text, 'mine $preMerge');
      final filed = await copies(tester);
      expect(filed, hasLength(1));
      expect(
        await tester.runAsync(
          () => db.contentChunkDao.loadContent(filed.single.id),
        ),
        'merged elsewhere',
      );
      OverlaySnackbar.hide();
      await autosave(tester);
      expect(await storedBody(tester, synced.id), 'mine $preMerge');
      await teardownPage(tester);
    });

    testWidgets('a dirty editor keeps the typed text and files the arriving '
        'text as one conflict copy', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      expect(appBar(tester).hasChanges, isTrue);

      await mergeFromElsewhere(tester, synced.id, text: 'theirs');
      await settle(tester);

      expect(controller.text, 'mine $body');
      final filed = await copies(tester);
      expect(filed, hasLength(1));
      expect(
        await tester.runAsync(
          () => db.contentChunkDao.loadContent(filed.single.id),
        ),
        'theirs',
      );
      expect(
        find.text("Another device's version was saved as a copy"),
        findsOneWidget,
      );
      OverlaySnackbar.hide();
      await autosave(tester);
      expect(await storedBody(tester, synced.id), 'mine $body');
      await teardownPage(tester);
    });

    testWidgets('one conflict on an open dirty note leaves exactly one copy: '
        'the engine stands back and the editor files the arriving text '
        '(A5 review R106, R99)', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      // The autosave the engine's loser rule needs: the stored text is
      // queued for a push that has not drained when the newer remote lands.
      await autosave(tester);
      type(controller, 'and more ');
      await tester.pump();
      final loser = (await tester.runAsync(
        () => db.noteDao.getNoteById(synced.id),
      ))!;
      final losingText = (await storedBody(tester, synced.id))!;

      // The engine's page, in its order: the merge commits, the production
      // hook is offered the loser inside the transaction, and only then is
      // the page told. The hook files nothing — this page holds the note
      // with unsaved text and files the arriving body itself, and its next
      // save puts the live text back on the row, so a copy of the
      // intermediate autosave would be a second one (D3, R99).
      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'theirs',
        announce: false,
      );
      final hookCopy = await tester.runAsync(
        () =>
            AppSyncApplyHooks(
              notes: () => noteRepository,
              folders: () => FolderRepository(database: db),
              noteStorage: () => storageService,
              strings: () async => AppLocalizationsEn(),
              now: () => DateTime(2026, 10, 27, 9, 30),
            ).fileConflictCopy(
              SyncNoteConflict(loser: loser, loserContent: losingText),
            ),
      );
      await announceMerge(tester, synced.id, mergedBody: 'theirs');

      expect(hookCopy, isNull, reason: 'the editor files this one');
      expect(controller.text, 'and more mine $body');
      final filed = await copies(tester);
      expect(filed, hasLength(1));
      expect(
        await tester.runAsync(
          () => db.contentChunkDao.loadContent(filed.single.id),
        ),
        'theirs',
      );
      OverlaySnackbar.hide();
      await autosaveUntilSaved(tester);
      expect(await storedBody(tester, synced.id), 'and more mine $body');
      await teardownPage(tester);
    });

    /// Renames the note through the app-bar title dialog, which leaves the
    /// page dirty with nothing but the title pending.
    Future<void> renameFromAppBar(WidgetTester tester, String title) async {
      await tester.tap(find.text(synced.title));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        title,
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(AppLocalizationsEn().save),
        ),
      );
      await tester.pumpAndSettle();
    }

    /// The production hook as the engine builds it, asked for the copy
    /// inside the merge's transaction — through the real [OpenNoteRegistry],
    /// so the page's own claim is what answers.
    Future<String?> engineFilesCopy(
      WidgetTester tester,
      Note loser,
      String loserContent,
    ) async => (await tester.runAsync<String?>(
      () =>
          AppSyncApplyHooks(
            notes: () => noteRepository,
            folders: () => FolderRepository(database: db),
            noteStorage: () => storageService,
            strings: () async => AppLocalizationsEn(),
            now: () => DateTime(2026, 10, 27, 9, 30),
          ).fileConflictCopy(
            SyncNoteConflict(loser: loser, loserContent: loserContent),
          ),
    ));

    testWidgets('a pending title edit claims no copy: the engine files the '
        'body the merge overwrote (A7 review R129, M6)', (tester) async {
      final controller = await open(tester);
      await renameFromAppBar(tester, 'Squat log, renamed');
      expect(appBar(tester).hasChanges, isTrue);
      final loser = (await tester.runAsync(
        () => db.noteDao.getNoteById(synced.id),
      ))!;
      final losingText = (await storedBody(tester, synced.id))!;

      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'theirs',
        announce: false,
      );
      final hookCopy = await engineFilesCopy(tester, loser, losingText);
      await announceMerge(tester, synced.id, mergedBody: 'theirs');

      // The page has no body to defend and reloads the merged one in place,
      // so the body it lost is kept only if the engine files it.
      expect(hookCopy, isNotNull, reason: 'the page claims nothing');
      expect(controller.text, 'theirs');
      final filed = await copies(tester);
      expect(filed, hasLength(1));
      expect(
        await tester.runAsync(
          () => db.contentChunkDao.loadContent(filed.single.id),
        ),
        losingText,
      );
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    testWidgets('a page that claimed the copy files it even when its save '
        'landed first and left it reading clean (A7 review R129)', (
      tester,
    ) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      await autosave(tester);
      type(controller, 'and more ');
      await tester.pump();
      final loser = (await tester.runAsync(
        () => db.noteDao.getNoteById(synced.id),
      ))!;
      final losingText = (await storedBody(tester, synced.id))!;

      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'theirs',
        announce: false,
      );
      final hookCopy = await engineFilesCopy(tester, loser, losingText);
      // The window the claim is made for: the page's own save lands over the
      // merged row before the announcement reaches it, so nothing it reads
      // then says it was ever dirty.
      await autosaveUntilSaved(tester);
      expect(appBar(tester).hasChanges, isFalse);
      await announceMerge(tester, synced.id, mergedBody: 'theirs');

      expect(hookCopy, isNull, reason: 'the editor claimed this one');
      final filed = await copies(tester);
      expect(filed, hasLength(1));
      expect(
        await tester.runAsync(
          () => db.contentChunkDao.loadContent(filed.single.id),
        ),
        'theirs',
      );
      OverlaySnackbar.hide();
      await autosaveUntilSaved(tester);
      expect(await storedBody(tester, synced.id), 'and more mine $body');
      await teardownPage(tester);
    });

    testWidgets('a dirty editor files no copy when the merge re-stamped the '
        'body it last loaded (S4a review H1)', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();

      await mergeFromElsewhere(tester, synced.id, text: body);
      await settle(tester);

      expect(await copies(tester), isEmpty);
      expect(controller.text, 'mine $body');
      expect(appBar(tester).hasChanges, isTrue);
      await autosave(tester);
      expect(await storedBody(tester, synced.id), 'mine $body');
      await teardownPage(tester);
    });

    testWidgets('a dirty editor files no copy for a remote move, and follows '
        'the note to its folder', (tester) async {
      final elsewhere = await tester.runAsync(
        () => db.folderDao.createFolder(name: 'Elsewhere'),
      );
      addTearDown(
        () =>
            tester.runAsync(() => db.folderDao.hardDeleteFolder(elsewhere!.id)),
      );
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();

      await mergeFromElsewhere(
        tester,
        synced.id,
        text: body,
        folderId: elsewhere!.id,
      );
      await settleUntil(
        tester,
        () =>
            tester
                .widget<NoteOverflowMenu>(find.byType(NoteOverflowMenu))
                .folderName ==
            'Elsewhere',
      );

      final moved = (await tester.runAsync(
        () => db.noteDao.getNotesByFolder(elsewhere.id),
      ))!;
      expect(moved.map((n) => n.title), ['Squat log'], reason: 'no copy');
      expect(await copies(tester), isEmpty);
      expect(controller.text, 'mine $body');
      await autosave(tester);
      await tester.runAsync(() => db.noteDao.hardDeleteNote(synced.id));
      await teardownPage(tester);
    });

    testWidgets('an auto-save due while the merge is handled waits: the copy '
        "holds the other device's text, the note the user's (M4)", (
      tester,
    ) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      // The page's copy is held mid-create until the debounced save has had
      // every chance to land first.
      final read = Completer<void>();
      flakyStorage.createGate = read;
      GetIt.I.unregister<NoteStorageService>();
      GetIt.I.registerSingleton<NoteStorageService>(flakyStorage);
      try {
        await mergeFromElsewhere(
          tester,
          synced.id,
          text: 'theirs',
          settleAfter: false,
        );
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        read.complete();
        await settleUntil(tester, () => appBar(tester).hasChanges == false);
        await settle(tester);

        final filed = await copies(tester);
        expect(filed, hasLength(1));
        expect(await storedBody(tester, filed.single.id), 'theirs');
        expect(await storedBody(tester, synced.id), 'mine $body');
        expect(controller.text, 'mine $body');
      } finally {
        flakyStorage.createGate = null;
        GetIt.I.unregister<NoteStorageService>();
        GetIt.I.registerSingleton<NoteStorageService>(storageService);
      }
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    testWidgets('a copy that fails is shown, holds the auto-save, and is '
        'filed by the next save (M3)', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      flakyStorage.failCreates = 1;
      GetIt.I.unregister<NoteStorageService>();
      GetIt.I.registerSingleton<NoteStorageService>(flakyStorage);
      try {
        await mergeFromElsewhere(tester, synced.id, text: 'theirs');
        await settleUntil(
          tester,
          () => find
              .text(AppLocalizationsEn().syncNoteConflictCopyFailed)
              .evaluate()
              .isNotEmpty,
        );
        expect(await copies(tester), isEmpty);
        expect(await storedBody(tester, synced.id), 'theirs');
        OverlaySnackbar.hide();

        await autosave(tester);
        await settleUntil(tester, () => appBar(tester).hasChanges == false);

        final filed = await copies(tester);
        expect(filed, hasLength(1));
        expect(await storedBody(tester, filed.single.id), 'theirs');
        expect(await storedBody(tester, synced.id), 'mine $body');
        expect(controller.text, 'mine $body');
      } finally {
        GetIt.I.unregister<NoteStorageService>();
        GetIt.I.registerSingleton<NoteStorageService>(storageService);
      }
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    testWidgets('a clean editor whose note was deleted elsewhere closes, the '
        'message on the page beneath', (tester) async {
      await openOverAPage(tester);
      expect(pages(), findsOneWidget);

      await mergeFromElsewhere(tester, synced.id, delete: true);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);

      expect(pages(), findsNothing);
      expect(find.text('beneath'), findsOneWidget);
      expect(find.text('Deleted on another device'), findsOneWidget);
      OverlaySnackbar.hide();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    /// A delete reaching the editor under [above]: the route above stays,
    /// no notice shows over it, and the editor leaves once it is popped
    /// (S4a review H2, L6).
    Future<void> deleteWhileCovered(
      WidgetTester tester,
      Route<void> Function(NavigatorState navigator) above,
      String aboveText,
    ) async {
      await openOverAPage(tester);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      unawaited(navigator.push(above(navigator)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text(aboveText), findsOneWidget);

      await mergeFromElsewhere(tester, synced.id, delete: true);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);

      expect(find.text(aboveText), findsOneWidget, reason: 'not popped');
      expect(pages(), findsOneWidget);
      expect(find.text('Deleted on another device'), findsNothing);

      navigator.pop();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await settleUntil(tester, () => pages().evaluate().isEmpty);
      await tester.pump(const Duration(milliseconds: 500));

      expect(find.text(aboveText), findsNothing);
      expect(find.text('beneath'), findsOneWidget);
      expect(find.text('Deleted on another device'), findsOneWidget);
      OverlaySnackbar.hide();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }

    testWidgets('a delete under a dialog leaves the dialog up and closes the '
        'editor once the dialog is gone', (tester) async {
      await deleteWhileCovered(
        tester,
        (navigator) => DialogRoute<void>(
          context: navigator.context,
          builder: (_) => const AlertDialog(content: Text('a dialog')),
        ),
        'a dialog',
      );
    });

    testWidgets('a delete under another page leaves that page and closes the '
        'editor once it is current again', (tester) async {
      await deleteWhileCovered(
        tester,
        (_) => MaterialPageRoute<void>(
          builder: (_) => const Scaffold(body: Text('a page above')),
        ),
        'a page above',
      );
    });

    testWidgets('a dirty editor whose note was deleted elsewhere keeps its '
        'text as a new note and goes on saving into it', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();

      await mergeFromElsewhere(tester, synced.id, delete: true);
      // Waited for on screen: a read through `runAsync` while the page's
      // create transaction is still open in fake time would never return.
      await settleUntil(
        tester,
        () => find
            .text(AppLocalizationsEn().syncNoteKeptAsNew)
            .evaluate()
            .isNotEmpty,
      );
      OverlaySnackbar.hide();
      await settle(tester);
      final live = (await tester.runAsync(
        () => db.noteDao.getNotesByFolder(syncFolder.id),
      ))!;
      final kept = live.where((n) => n.id != sibling.id).single;

      expect(pages(), findsOneWidget);
      expect(kept.id, isNot(synced.id));
      expect(kept.title, startsWith('Squat log'));
      expect(await storedBody(tester, kept.id), 'mine $body');

      type(controller, 'more ');
      await tester.pump();
      await autosave(tester);

      expect(await storedBody(tester, kept.id), 'more mine $body');
      final old = await tester.runAsync(
        () => db.noteDao.getNoteById(synced.id),
      );
      expect(old!.isDeleted, isTrue, reason: 'the old id stays a tombstone');
      await teardownPage(tester);
    });

    testWidgets('a deleted note kept as new under a taken title at the limit '
        'is numbered on a whole character', (tester) async {
      const room = AppConstants.maxNoteTitleLength - 4;
      // The cut for " (2)" falls between the emoji's two code units.
      final long = '${'x' * (room - 1)}😀yyy';
      final renamed = await tester.runAsync(
        () => storageService.updateNote(noteId: synced.id, title: long),
      );
      synced = renamed!;
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();

      await mergeFromElsewhere(
        tester,
        synced.id,
        delete: true,
        announce: false,
      );
      // Taken once the merged delete freed it, before the page hears of it.
      await tester.runAsync(
        () => storageService.createNote(
          folderId: syncFolder.id,
          title: long,
          content: 'twin',
        ),
      );
      await announceMerge(tester, synced.id);
      await settleUntil(
        tester,
        () => find
            .text(AppLocalizationsEn().syncNoteKeptAsNew)
            .evaluate()
            .isNotEmpty,
      );
      OverlaySnackbar.hide();
      await settle(tester);
      final live = (await tester.runAsync(
        () => db.noteDao.getNotesByFolder(syncFolder.id),
      ))!;

      expect([
        for (final note in live) note.title,
      ], containsAll([long, '${'x' * (room - 1)} (2)']));
      await teardownPage(tester);
    });

    testWidgets("nothing happens for this device's own write or for another "
        "note's merge", (tester) async {
      final controller = await open(tester);

      await tester.runAsync(
        () => storageService.updateNote(noteId: synced.id, content: 'local'),
      );
      await settle(tester);
      await mergeFromElsewhere(tester, sibling.id, text: 'theirs');

      expect(controller.text, body);
      expect(find.text('Updated from another device'), findsNothing);
      expect(await copies(tester), isEmpty);
      await teardownPage(tester);
    });

    testWidgets('a second merge during a held save is waited for too: a copy '
        "holds the second merge's text, the note the user's (S4b-1 review "
        'H2)', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      useFlakyStorage();
      final first = Completer<void>();
      flakyStorage.createGate = first;

      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'theirs 1',
        settleAfter: false,
      );
      // The debounced save asks the gate while the first copy is held.
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'theirs 2',
        settleAfter: false,
      );
      final second = Completer<void>();
      flakyStorage.createGate = second;
      first.complete();
      await settle(tester);

      expect(
        await storedBody(tester, synced.id),
        'theirs 2',
        reason: 'the save still waits for the second merge to be handled',
      );

      flakyStorage.createGate = null;
      second.complete();
      await settleUntil(tester, () => appBar(tester).hasChanges == false);
      await settle(tester);

      final filed = await copies(tester);
      final bodies = [
        for (final copy in filed) await storedBody(tester, copy.id),
      ];
      expect(bodies, unorderedEquals(['theirs 1', 'theirs 2']));
      expect(await storedBody(tester, synced.id), 'mine $body');
      expect(controller.text, 'mine $body');
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    testWidgets('a delete arriving during a held save is waited for too: the '
        'save lands on the note that keeps the text, never on the tombstone '
        '(S4b-1 review H2)', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      useFlakyStorage();
      final held = Completer<void>();
      flakyStorage.createGate = held;

      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'theirs',
        settleAfter: false,
      );
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      noteBloc.clearDispatched();
      await mergeFromElsewhere(
        tester,
        synced.id,
        delete: true,
        settleAfter: false,
      );
      flakyStorage.createGate = null;
      held.complete();
      await until(tester, AppLocalizationsEn().syncNoteKeptAsNew);
      await settleUntil(tester, () => appBar(tester).hasChanges == false);
      await settle(tester);

      final kept = (await keptAsNew(tester)).single;
      expect(noteBloc.updates.where((u) => u.noteId == synced.id), isEmpty);
      expect(await storedBody(tester, kept.id), 'mine $body');
      expect((await copies(tester)).single.id, isNot(kept.id));
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    testWidgets('a save already in flight when the merge arrives cannot hide '
        'it: the copy holds the merged text, carried on the event', (
      tester,
    ) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      useFlakyStorage();
      final landed = Completer<void>();
      noteBloc.updateGate = landed;
      await tester.pump(const Duration(seconds: 6));
      await settleUntil(tester, () => noteBloc.updates.isNotEmpty);

      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'theirs',
        settleAfter: false,
      );
      // The write the page started before the merge commits after it.
      noteBloc.updateGate = null;
      landed.complete();
      // The row is read only once the copy is filed. The page files it in a
      // transaction it opens in the fake zone, which moves on pumps alone,
      // and a read issued while that transaction is open waits for it inside
      // `runAsync`, where nothing pumps: the case then sat until the run's
      // timeout (2026-11-14, 2026-11-27; three runs in thirteen alone on a
      // loaded machine). A counted `settle` here only made that unlikely.
      await until(tester, AppLocalizationsEn().syncNoteConflictCopyFiled);
      expect(await storedBody(tester, synced.id), 'mine $body');
      // Filing the copy after the write landed re-arms one more save of the
      // user's text, which the row already holds.
      await autosave(tester);
      await settleUntil(tester, () => appBar(tester).hasChanges == false);
      await settle(tester);

      final filed = await copies(tester);
      expect(filed, hasLength(1));
      expect(await storedBody(tester, filed.single.id), 'theirs');
      expect(await storedBody(tester, synced.id), 'mine $body');
      expect(controller.text, 'mine $body');
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    testWidgets("leaving with a deleted note's text unfiled tries the filing "
        'again: failing, the page stays and nothing reaches the tombstone; '
        'filed, the page leaves (M3)', (tester) async {
      await openOverAPage(tester);
      type(editorOf(tester).controller, 'mine ');
      await tester.pump();
      useFlakyStorage();
      flakyStorage.failCreates = 1000;
      final failed = AppLocalizationsEn().syncNoteKeptAsNewFailed;

      await mergeFromElsewhere(tester, synced.id, delete: true);
      await until(tester, failed);
      OverlaySnackbar.hide();
      await tester.pump();
      noteBloc.clearDispatched();

      unawaited(navigatorOf(tester).maybePop());
      await until(tester, failed);
      await settle(tester);

      expect(pages(), findsOneWidget);
      expect(noteBloc.updates, isEmpty, reason: 'no write to the tombstone');
      expect(await keptAsNew(tester), isEmpty);
      OverlaySnackbar.hide();
      await tester.pump();

      flakyStorage.failCreates = 0;
      unawaited(navigatorOf(tester).maybePop());
      await settleUntil(tester, () => pages().evaluate().isEmpty);
      await tester.pump(const Duration(milliseconds: 500));

      final kept = (await keptAsNew(tester)).single;
      expect(await storedBody(tester, kept.id), 'mine $body');
      expect(noteBloc.updates.where((u) => u.noteId == synced.id), isEmpty);
      OverlaySnackbar.hide();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('a delete arriving while the page is already leaving dirty '
        'still keeps the text as a new note (M3)', (tester) async {
      await openOverAPage(tester);
      type(editorOf(tester).controller, 'mine ');
      await tester.pump();
      final landed = Completer<void>();
      noteBloc.updateGate = landed;

      unawaited(navigatorOf(tester).maybePop());
      await settleUntil(tester, () => noteBloc.updates.isNotEmpty);
      expect(pages(), findsOneWidget, reason: 'the exit write is in flight');

      await mergeFromElsewhere(tester, synced.id, delete: true);
      await until(tester, AppLocalizationsEn().syncNoteKeptAsNew);
      noteBloc.updateGate = null;
      landed.complete();
      await settleUntil(tester, () => pages().evaluate().isEmpty);
      await tester.pump(const Duration(milliseconds: 500));

      final kept = (await keptAsNew(tester)).single;
      expect(await storedBody(tester, kept.id), 'mine $body');
      OverlaySnackbar.hide();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets("after a share the page's writes still wait for a failed "
        'copy: the share flushes, it does not leave (M4)', (tester) async {
      await openOverAPage(tester);
      final controller = editorOf(tester).controller;
      exportService.shared.clear();
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppLocalizationsEn().shareNote));
      await tester.pumpAndSettle();
      await tester.tap(find.text(AppLocalizationsEn().exportAsMarkdown));
      await tester.pumpAndSettle();
      await settleUntil(tester, () => exportService.shared.isNotEmpty);

      type(controller, 'mine ');
      await tester.pump();
      useFlakyStorage();
      flakyStorage.failCreates = 1000;
      await mergeFromElsewhere(tester, synced.id, text: 'theirs');
      await until(tester, AppLocalizationsEn().syncNoteConflictCopyFailed);
      OverlaySnackbar.hide();
      await autosave(tester);

      expect(
        await storedBody(tester, synced.id),
        'theirs',
        reason: 'the write waits for the copy',
      );
      expect(controller.text, 'mine $body');

      flakyStorage.failCreates = 0;
      await autosave(tester);
      await settleUntil(tester, () => appBar(tester).hasChanges == false);
      expect(await storedBody(tester, synced.id), 'mine $body');
      OverlaySnackbar.hide();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('a delete waiting behind a route that edited the page as it '
        'closed keeps the text as a new note instead of closing (M5)', (
      tester,
    ) async {
      await openOverAPage(tester);
      final controller = editorOf(tester).controller;
      await pushDialog(tester);
      await mergeFromElsewhere(tester, synced.id, delete: true);
      await tester.pump(const Duration(milliseconds: 500));
      await settle(tester);
      expect(pages(), findsOneWidget);

      // The dialog edits the page as it closes.
      type(controller, 'mine ');
      await popTop(tester);
      await until(tester, AppLocalizationsEn().syncNoteKeptAsNew);
      OverlaySnackbar.hide();
      await settle(tester);

      expect(pages(), findsOneWidget);
      expect(find.text('Deleted on another device'), findsNothing);
      final kept = (await keptAsNew(tester)).single;
      expect(await storedBody(tester, kept.id), 'mine $body');
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('a pending title edit is no body conflict: the merged body '
        'reloads in place and the title is saved on the next write (M6)', (
      tester,
    ) async {
      final controller = await open(tester);
      await tester.tap(find.text(synced.title));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.byType(TextField),
        ),
        'Squat log, renamed',
      );
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(AppLocalizationsEn().save),
        ),
      );
      await tester.pumpAndSettle();
      expect(appBar(tester).hasChanges, isTrue);
      controller.selection = const CodeLineSelection.collapsed(
        index: 1,
        offset: 3,
      );
      await tester.pump();

      const merged = 'first line\nsecond line, edited\nthird';
      await mergeFromElsewhere(tester, synced.id, text: merged);
      await settleUntil(tester, () => controller.text == merged);

      expect(controller.selection.baseIndex, 1);
      expect(controller.selection.baseOffset, 3);
      expect(await copies(tester), isEmpty);
      expect(appBar(tester).hasChanges, isTrue, reason: 'the title waits');

      OverlaySnackbar.hide();
      await autosave(tester);
      await settleUntil(tester, () => appBar(tester).hasChanges == false);
      final stored = await tester.runAsync(
        () => db.noteDao.getNoteById(synced.id),
      );
      expect(stored!.title, 'Squat log, renamed');
      expect(await storedBody(tester, synced.id), merged);
      await teardownPage(tester);
    });

    testWidgets("failed filings wait in order: a delete's keep-as-new joins "
        'behind a failed copy, and the copy is still filed (L7)', (
      tester,
    ) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      useFlakyStorage();
      // The copy at the event and its retry at the head of the delete fail.
      flakyStorage.failCreates = 2;

      await mergeFromElsewhere(tester, synced.id, text: 'theirs');
      await until(tester, AppLocalizationsEn().syncNoteConflictCopyFailed);
      OverlaySnackbar.hide();
      await mergeFromElsewhere(tester, synced.id, delete: true);
      await until(tester, AppLocalizationsEn().syncNoteKeptAsNew);
      OverlaySnackbar.hide();
      await settle(tester);

      type(controller, 'more ');
      await tester.pump();
      await autosave(tester);
      await settleUntil(tester, () => appBar(tester).hasChanges == false);
      await settle(tester);

      final filed = await copies(tester);
      expect(filed, hasLength(1));
      expect(await storedBody(tester, filed.single.id), 'theirs');
      final kept = (await keptAsNew(tester)).single;
      expect(await storedBody(tester, kept.id), 'more mine $body');
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    testWidgets('a copy that fails under a dialog shows its notice once the '
        'page is current again, and only once (L8)', (tester) async {
      await openOverAPage(tester);
      final controller = editorOf(tester).controller;
      type(controller, 'mine ');
      await tester.pump();
      await pushDialog(tester);
      useFlakyStorage();
      flakyStorage.failCreates = 1000;
      final failed = shown(AppLocalizationsEn().syncNoteConflictCopyFailed);

      await mergeFromElsewhere(tester, synced.id, text: 'theirs');
      expect(failed, findsNothing);

      await popTop(tester);
      await settleUntil(tester, () => failed.evaluate().isNotEmpty);
      OverlaySnackbar.hide();
      await tester.pump();

      await pushDialog(tester);
      await popTop(tester);
      await settle(tester);
      expect(failed, findsNothing);

      flakyStorage.failCreates = 0;
      await autosave(tester);
      await settleUntil(tester, () => appBar(tester).hasChanges == false);
      expect(await copies(tester), hasLength(1));
      OverlaySnackbar.hide();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('a keep-as-new filing that fails after its create re-uses '
        'that note on the retry (L11)', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      counterBloc.failNoteContexts = 1;
      addTearDown(() => counterBloc.failNoteContexts = 0);

      await mergeFromElsewhere(tester, synced.id, delete: true);
      await until(tester, AppLocalizationsEn().syncNoteKeptAsNewFailed);
      OverlaySnackbar.hide();
      await settle(tester);

      type(controller, 'more ');
      await tester.pump();
      await autosave(tester);
      await settleUntil(tester, () => appBar(tester).hasChanges == false);
      await settle(tester);

      final kept = await keptAsNew(tester);
      expect(kept, hasLength(1), reason: 'one note, created once');
      expect(await storedBody(tester, kept.single.id), 'more mine $body');
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    testWidgets('a write the tombstone refused leaves the text unsaved, so '
        'the delete behind it keeps it as a new note (M2)', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      // The delete has committed and its announcement has not arrived yet:
      // the debounced write lands on the tombstone, which refuses it.
      await mergeFromElsewhere(
        tester,
        synced.id,
        delete: true,
        announce: false,
      );
      await autosave(tester);

      expect(
        appBar(tester).hasChanges,
        isTrue,
        reason: 'a refused write must not read as saved',
      );

      await announceMerge(tester, synced.id);
      await until(tester, AppLocalizationsEn().syncNoteKeptAsNew);
      OverlaySnackbar.hide();
      await settle(tester);

      final kept = (await keptAsNew(tester)).single;
      expect(await storedBody(tester, kept.id), 'mine $body');
      expect(controller.text, 'mine $body');
      await teardownPage(tester);
    });

    testWidgets('leaving while a delete is still being handled waits for its '
        'filing instead of taking the text along (M1)', (tester) async {
      await openOverAPage(tester);
      final controller = editorOf(tester).controller;
      type(controller, 'mine ');
      await tester.pump();
      useFlakyStorage();
      final landed = Completer<void>();
      noteBloc.updateGate = landed;

      // The exit write passes the gate — nothing is being handled yet — and
      // the delete arrives while it is in flight.
      unawaited(navigatorOf(tester).maybePop());
      await settleUntil(tester, () => noteBloc.updates.isNotEmpty);
      final reading = Completer<void>();
      flakyStorage.loadGate = reading;
      await mergeFromElsewhere(
        tester,
        synced.id,
        delete: true,
        settleAfter: false,
      );
      // The handler is inside the read it takes before listing its filing,
      // so the list the exit used to read answers for a past moment.
      await settleUntil(tester, () => flakyStorage.loads > 0);
      noteBloc.updateGate = null;
      landed.complete();
      await settle(tester);

      expect(
        pages(),
        findsOneWidget,
        reason: 'the exit waits for the queued delete',
      );

      flakyStorage.loadGate = null;
      reading.complete();
      await until(tester, AppLocalizationsEn().syncNoteKeptAsNew);
      await settleUntil(tester, () => pages().evaluate().isEmpty);
      await tester.pump(const Duration(milliseconds: 500));

      final kept = (await keptAsNew(tester)).single;
      expect(await storedBody(tester, kept.id), 'mine $body');
      OverlaySnackbar.hide();
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    });

    testWidgets('a keystroke made while the save waits for a filing reaches '
        'the row once the filing lands (H1)', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      useFlakyStorage();
      final held = Completer<void>();
      flakyStorage.createGate = held;

      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'theirs',
        settleAfter: false,
      );
      // The debounced write asks the gate while the copy is held.
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      // Typed while that write waits: the `_isSaving` guard drops its own
      // debounce, so only the re-check after the write keeps it.
      type(controller, 'more ');
      await tester.pump();

      flakyStorage.createGate = null;
      held.complete();
      // One round for the write that was waiting, a second for the save the
      // keystroke is re-armed into once that one has landed.
      await autosaveUntilSaved(tester);

      expect(appBar(tester).hasChanges, isFalse);
      expect(await storedBody(tester, synced.id), 'more mine $body');
      expect(controller.text, 'more mine $body');
      expect(
        await storedBody(tester, (await copies(tester)).single.id),
        'theirs',
      );
      // The writes themselves, not only what they left behind: R1's whole
      // subject is an extra identical write — and its push and its outbox
      // row — which a body assertion cannot see (A6 review R120).
      expect(noteBloc.updates.map((u) => u.content).toList(), [
        'mine $body',
        'more mine $body',
      ]);
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });

    testWidgets('a merge arriving during the retry of a failed filing is '
        'filed behind it, and each filing runs once (L4/L10)', (tester) async {
      final controller = await open(tester);
      type(controller, 'mine ');
      await tester.pump();
      useFlakyStorage();
      flakyStorage.failCreates = 1;

      await mergeFromElsewhere(tester, synced.id, text: 'theirs 1');
      await until(tester, AppLocalizationsEn().syncNoteConflictCopyFailed);
      OverlaySnackbar.hide();
      await settle(tester);

      // The next write retries that filing and is held inside it; a second
      // merge arrives during the retry, which the outer wait has to pick up.
      final held = Completer<void>();
      flakyStorage.createGate = held;
      type(controller, 'more ');
      await tester.pump();
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      await mergeFromElsewhere(
        tester,
        synced.id,
        text: 'theirs 2',
        settleAfter: false,
      );
      flakyStorage.createGate = null;
      held.complete();
      await settle(tester);
      await autosaveUntilSaved(tester);
      await settle(tester);

      expect(appBar(tester).hasChanges, isFalse);
      final filed = await copies(tester);
      final bodies = [
        for (final copy in filed) await storedBody(tester, copy.id),
      ];
      expect(bodies, unorderedEquals(['theirs 1', 'theirs 2']));
      expect(await storedBody(tester, synced.id), 'more mine $body');
      expect(controller.text, 'more mine $body');
      OverlaySnackbar.hide();
      await teardownPage(tester);
    });
  });

  group('reopening the same note (a linked note from the calendar)', () {
    /// A real row: both opens read it back through the service, and the
    /// case is about the bloc's second answer for an unchanged row.
    late Folder folder;
    late NoteMetadata note;

    setUp(() async {
      folder = await db.folderDao.createFolder(name: 'Reopened');
      note = await storageService.createNote(
        folderId: folder.id,
        title: 'Gym log',
        content: 'squat 5x5',
      );
      noteBloc.answerLoads = true;
    });

    tearDown(() async {
      noteBloc.answerLoads = false;
      await db.noteDao.hardDeleteNote(note.id);
      await db.folderDao.hardDeleteFolder(folder.id);
    });

    testWidgets('the second open of an unedited note shows its text', (
      tester,
    ) async {
      // From the calendar nothing moves the shared bloc between two opens
      // of one note, so the second answer equals the first and `emit` used
      // to drop it — the page that waits on it stayed blank for good
      // (2026-10-30).
      await pumpPageFor(tester, note);
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      expect(editorOf(tester).controller.text, 'squat 5x5');
      await teardownPage(tester);

      await pumpPageFor(tester, note);
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      expect(editorOf(tester).controller.text, 'squat 5x5');
      await teardownPage(tester);
    });
  });

  group("a partner's note, read only (share surfaces §6.13)", () {
    const theirBody = '- [ ] eggs\nmilk\nbread';
    const maria = AppUser(uid: 'maria', displayName: 'Maria');
    final l10n = AppLocalizationsEn();
    late Folder theirFolder;
    late Folder mineFolder;
    late NoteMetadata stored;
    late NoteMetadata theirs;
    late FakeShareService share;
    late int shareAsks;

    setUp(() async {
      theirFolder = await db.folderDao.createFolder(name: 'Shopping lists');
      mineFolder = await db.folderDao.createFolder(name: 'My lists');
      stored = await storageService.createNote(
        folderId: theirFolder.id,
        title: 'Weekend',
        content: theirBody,
      );
      theirs = stored.copyWith(fromPartner: true);
      share = FakeShareService(
        availability: const ShareReady(
          ShareAudience(id: 'pair-1', displayName: 'Maria', members: [maria]),
        ),
      );
      shareAsks = 0;
      OptimizedNoteEditorPage.shareService = () async {
        shareAsks++;
        return share;
      };
      // Any folder page a case mounts names her through the same fake, so
      // no case reads "Your partner" by accident; one that wants the
      // unnamed partner hands in a fake without a name.
      PartnerLookReader.openService = () async => share;
      // The fake clock runs ahead of a probe's real database read: a leave's
      // bound measured on it would count every page in front as staying.
      ShareLeaveVoice.probeLimit = const Duration(hours: 1);
      addTearDown(
        () => ShareLeaveVoice.probeLimit = AppConstants.shareLeaveProbeLimit,
      );
    });

    tearDown(() async {
      OptimizedNoteEditorPage.shareService = ShareService.getInstance;
      PartnerLookReader.openService = ShareService.getInstance;
      noteBloc.answerLoads = false;
      // Disarms the fences before the rows go.
      await db.syncDao.deleteValue(SyncDao.keySharedOwner);
      noteRepository.shareCensus.forget();
      final rows = await db.select(db.notes).get();
      for (final row in rows.where(
        (n) => n.folderId == theirFolder.id || n.folderId == mineFolder.id,
      )) {
        if (row.isDeleted) {
          await db.customStatement('DELETE FROM notes WHERE id = ?', [row.id]);
        } else {
          await db.noteDao.hardDeleteNote(row.id);
        }
      }
      await db.folderDao.hardDeleteFolder(theirFolder.id);
      await db.folderDao.hardDeleteFolder(mineFolder.id);
      folderService.invalidateCache();
    });

    /// The editor pushed over a page of its own, opened with [opened] (the
    /// partner's note, flagged, unless a case says otherwise) and answered
    /// with [loaded].
    Future<void> openNote(
      WidgetTester tester, {
      NoteMetadata? opened,
      NoteMetadata? loaded,
      String body = theirBody,
    }) async {
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
            BlocProvider<MarkdownBarBloc>.value(value: barBloc),
            BlocProvider<CounterBloc>.value(value: counterBloc),
            BlocProvider<ImportExportBloc>.value(value: exportBloc),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            navigatorObservers: [AppNavigator.routeObserver],
            home: const Scaffold(body: Text('beneath')),
          ),
        ),
      );
      final note = opened ?? theirs;
      tester
          .state<NavigatorState>(find.byType(Navigator))
          .push(
            MaterialPageRoute<void>(
              builder: (_) => OptimizedNoteEditorPage(
                folderId: note.folderId,
                noteId: note.id,
                metadata: note,
              ),
            ),
          );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      noteBloc.emitContentLoaded(loaded ?? note, body);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
    }

    /// What the shared reader does: the partner's rows carry their owner,
    /// then the key that arms the fences.
    Future<void> handToPartner(WidgetTester tester) async {
      await tester.runAsync(() async {
        for (final (table, id) in [
          ('folders', theirFolder.id),
          ('notes', stored.id),
        ]) {
          await db.customStatement(
            "UPDATE $table SET owner_id = 'maria-uid' WHERE id = ?",
            [id],
          );
        }
        await db.syncDao.setValue(SyncDao.keySharedOwner, 'maria-uid');
        noteRepository.shareCensus.forget();
        // The rows changed beneath the repositories, as a shared read's do.
        folderService.invalidateCache();
      });
    }

    /// The partner's edit as a pull merges it, announced as remote.
    Future<void> partnerEdits(WidgetTester tester, String text) async {
      await tester.runAsync(() async {
        final local = (await db.noteDao.getNoteById(stored.id))!;
        await db.noteDao.mergeNoteDocument(
          local.copyWith(
            hlcTimestamp: HlcTimestamp(
              wallTime: DateTime.now().millisecondsSinceEpoch + 60000,
              logicalCounter: 0,
              nodeId: 'maria-device',
            ).toString(),
            deviceId: 'maria-device',
          ),
          text,
        );
        await noteRepository.announceMerged(
          [stored.id],
          bodies: {stored.id: text},
        );
      });
      await settle(tester);
    }

    Offset boxOnLine(WidgetTester tester, int line) {
      final lineBox = CodeFieldRenderForTesting.of(
        tester.renderObject(find.byType(CodeEditor)),
      ).lineHeight;
      return tester.getTopLeft(find.byType(CodeEditor)) +
          Offset(AppSpacing.xl + 2, AppSpacing.lg + lineBox * (line + 0.5));
    }

    PopupMenuItem<Object?> menuItem(WidgetTester tester, String label) =>
        tester.widget<PopupMenuItem<Object?>>(
          find.ancestor(
            of: find.text(label),
            matching: find.byWidgetPredicate((w) => w is PopupMenuItem),
          ),
        );

    Future<void> openMenu(WidgetTester tester) async {
      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
    }

    testWidgets('N2: it opens read-only — no bar, no keyboard, one line that '
        'says whose it is', (tester) async {
      await openNote(tester);

      expect(editorOf(tester).readOnly, isTrue);
      expect(tester.widget<CodeEditor>(find.byType(CodeEditor)).readOnly, true);
      expect(find.byType(MarkdownBar), findsNothing);
      final line = tester.widget<SharedReadOnlyLine>(
        find.byType(SharedReadOnlyLine),
      );
      expect(line.text, 'From Maria · Read only');
      expect(line.partner, maria);
      expect(line.identifier, SemanticsIds.sharedNoteLine);
      expect(
        tester.getRect(find.byType(SharedReadOnlyLine)).bottom,
        lessThanOrEqualTo(tester.getRect(find.byType(CodeEditor)).top),
      );
      final bar = appBar(tester);
      expect(bar.onTitleTap, isNull);
      expect(bar.saveStatusNotifier, isNull);
      expect(bar.hasChanges, isFalse);
      expect(bar.shared, isFalse);

      await tester.tapAt(visiblePoint(tester, 1, 2));
      await tester.pump();
      expect(tester.testTextInput.isVisible, isFalse);
      expect(editorOf(tester).controller.text, theirBody);

      await teardownPage(tester);
    });

    testWidgets('nothing a visit does writes the note: scrolling, taps, a box, '
        'the app backgrounded, a page above it, the way out', (tester) async {
      await openNote(tester);

      await tester.drag(find.byType(CodeEditor), const Offset(0, -200));
      await tester.pump();
      await tester.tapAt(visiblePoint(tester, 2, 1));
      await tester.tapAt(boxOnLine(tester, 0));
      await tester.pump();
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pump();
      }
      await settle(tester);
      final navigator = tester.state<NavigatorState>(find.byType(Navigator));
      navigator.push(
        MaterialPageRoute<void>(builder: (_) => const Text('above')),
      );
      await tester.pumpAndSettle();
      navigator.pop();
      await tester.pumpAndSettle();
      await settle(tester);
      // Auto-save's interval, had anything armed it.
      await tester.pump(const Duration(seconds: 40));
      await settle(tester);

      await tester.tap(find.byType(BackButtonIcon));
      await tester.pumpAndSettle();
      await settle(tester);

      expect(find.text('beneath'), findsOneWidget);
      expect(noteBloc.updates, isEmpty);
      expect(noteBloc.dispatched.whereType<DeleteOptimizedNote>(), isEmpty);
      expect(
        await tester.runAsync(() => db.contentChunkDao.loadContent(stored.id)),
        theirBody,
      );
      expect(find.text(l10n.saveStateError), findsNothing);

      await teardownPage(tester);
    });

    testWidgets('N3: a box does not tick, and the first tap of a visit says '
        'why — once', (tester) async {
      await openNote(tester);
      final said = l10n.sharedNoteReadOnly('Maria');

      await tester.tapAt(boxOnLine(tester, 0));
      await tester.pump();
      expect(editorOf(tester).controller.codeLines[0].text, '- [ ] eggs');
      expect(find.text(said), findsOneWidget);

      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text(said), findsNothing);
      await tester.tapAt(boxOnLine(tester, 0));
      await tester.pump();
      expect(editorOf(tester).controller.codeLines[0].text, '- [ ] eggs');
      expect(find.text(said), findsNothing);
      expect(noteBloc.updates, isEmpty);

      await teardownPage(tester);
    });

    testWidgets('the menu: what would write it stays in place disabled, and '
        'Copy to my notes follows Send a copy', (tester) async {
      final semantics = tester.ensureSemantics();
      await openNote(tester);
      await openMenu(tester);

      for (final label in [
        l10n.editTitle,
        l10n.moveToFolder,
        l10n.labelAction,
        l10n.shareNote,
        l10n.deleteNote,
      ]) {
        expect(menuItem(tester, label).enabled, isFalse, reason: label);
      }
      expect(menuItem(tester, l10n.sharedNoteCopy).enabled, isTrue);
      expect(menuItem(tester, l10n.settings).enabled, isTrue);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.sharedNoteCopy),
        findsOneWidget,
      );
      double top(String label) => tester.getTopLeft(find.text(label)).dy;
      final copyTop = top(l10n.sharedNoteCopy);
      expect(top(l10n.shareNote), lessThan(copyTop));
      expect(copyTop, lessThan(top(l10n.deleteNote)));
      // Never read into a chart (note charts M): absent, not off.
      expect(find.text(l10n.chart), findsNothing);
      expect(
        find.bySemanticsIdentifier(SemanticsIds.noteMenuChart),
        findsNothing,
      );

      await tester.tap(find.text(l10n.editTitle));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsNothing);

      semantics.dispose();
      await teardownPage(tester);
    });

    testWidgets('a note of mine, never paired: today\'s page — no line, no '
        'sign, today\'s menu, and nothing asked of sharing', (tester) async {
      await openNote(tester, opened: stored);

      expect(shareAsks, 0);
      expect(find.byType(SharedReadOnlyLine), findsNothing);
      expect(find.byType(MarkdownBar), findsOneWidget);
      expect(editorOf(tester).readOnly, isFalse);
      final bar = appBar(tester);
      expect(bar.shared, isFalse);
      expect(bar.onTitleTap, isNotNull);
      expect(bar.saveStatusNotifier, isNotNull);

      await openMenu(tester);
      expect(find.text(l10n.sharedNoteCopy), findsNothing);
      for (final label in [
        l10n.editTitle,
        l10n.moveToFolder,
        l10n.labelAction,
        l10n.shareNote,
        l10n.deleteNote,
      ]) {
        expect(menuItem(tester, label).enabled, isTrue, reason: label);
      }
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();

      await teardownPage(tester);
    });

    testWidgets('opened from a row drawn before it was the partner\'s, the '
        'load turns it read-only before the body shows', (tester) async {
      await openNote(tester, opened: stored, loaded: theirs);

      expect(editorOf(tester).readOnly, isTrue);
      expect(find.byType(MarkdownBar), findsNothing);
      expect(find.text('From Maria · Read only'), findsOneWidget);
      expect(appBar(tester).saveStatusNotifier, isNull);

      await tester.tapAt(boxOnLine(tester, 0));
      await tester.pump(const Duration(seconds: 40));
      await settle(tester);
      expect(noteBloc.updates, isEmpty);

      await teardownPage(tester);
    });

    testWidgets('N5: a change by the partner redraws in place — the scroll '
        'kept, nothing said', (tester) async {
      final long = [for (var i = 0; i < 120; i++) 'line $i'].join('\n');
      await tester.runAsync(
        () => storageService.updateNote(noteId: stored.id, content: long),
      );
      await openNote(tester, body: long);
      final scroller = editorOf(tester).scrollController.verticalScroller;
      scroller.jumpTo(600);
      await tester.pump();

      final edited = long.replaceFirst('line 0', 'line zero');
      await partnerEdits(tester, edited);
      await tester.pump();

      expect(editorOf(tester).controller.text, edited);
      expect(scroller.offset, 600);
      expect(find.text(l10n.syncNoteUpdatedElsewhere), findsNothing);
      expect(find.text(l10n.syncNoteConflictCopyFiled), findsNothing);
      expect(noteBloc.updates, isEmpty);

      await teardownPage(tester);
    });

    testWidgets('N6: when the note leaves, the page closes with one line', (
      tester,
    ) async {
      await openNote(tester);

      await tester.runAsync(
        () async => noteRepository.announceRemoved({stored.id: theirFolder.id}),
      );
      await settle(tester);
      await tester.pumpAndSettle();

      expect(pages(), findsNothing);
      expect(find.text('beneath'), findsOneWidget);
      expect(find.text('Maria no longer shares this note'), findsOneWidget);

      await teardownPage(tester);
    });

    // Fix pass item 5 at page level (ShareLeaveVoice): her note open above
    // her folder's page, the share ends — one voice, the page in front's.
    group('her note above her folder\'s page, the share ends', () {
      late FolderRepository folderRepository;
      late FolderStorageService pageFolders;
      late OptimizedFolderBloc folderBloc;

      setUp(() async {
        folderRepository = FolderRepository(database: db);
        pageFolders = FolderStorageService(repository: folderRepository);
        await pageFolders.initialize();
        folderBloc = OptimizedFolderBloc(storageService: pageFolders);
        GetIt.I
          ..unregister<FolderStorageService>()
          ..registerSingleton<FolderStorageService>(pageFolders)
          ..registerSingleton<FolderSearchService>(searchService)
          ..registerSingleton<MoveHistoryService>(
            MoveHistoryService(store: InMemoryMoveHistoryStore()),
          );
      });

      tearDown(() async {
        await folderBloc.close();
        GetIt.I
          ..unregister<MoveHistoryService>()
          ..unregister<FolderSearchService>()
          ..unregister<FolderStorageService>()
          ..registerSingleton<FolderStorageService>(folderService);
      });

      // Leg 6's computation left unpinned: her note's folder is not on the
      // stack, so Open folder replaces the page, and says the folder is
      // hers — the page must not wait for caches a write may have let go.
      testWidgets('Open folder from her note, her folder not below: the page '
          'it opens is told the folder is hers', (tester) async {
        await handToPartner(tester);
        pageFolders.invalidateCache();
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<OptimizedFolderBloc>.value(value: folderBloc),
              BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
              BlocProvider<MarkdownBarBloc>.value(value: barBloc),
              BlocProvider<CounterBloc>.value(value: counterBloc),
              BlocProvider<ImportExportBloc>.value(value: exportBloc),
            ],
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              navigatorObservers: [AppNavigator.routeObserver],
              home: const Scaffold(body: Text('beneath')),
            ),
          ),
        );
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(
              MaterialPageRoute<void>(
                builder: (_) => OptimizedNoteEditorPage(
                  folderId: theirs.folderId,
                  noteId: theirs.id,
                  metadata: theirs,
                ),
              ),
            );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        noteBloc.emitContentLoaded(theirs, theirBody);
        await tester.pump();
        await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
        await settle(tester);
        await openMenu(tester);
        expect(find.text(theirFolder.name), findsOneWidget, reason: 'named');

        await tester.tap(find.text(l10n.openFolder));
        await tester.pump();
        await settleUntil(
          tester,
          () => find
              .byType(OptimizedFolderContentPage, skipOffstage: false)
              .evaluate()
              .isNotEmpty,
        );

        final page = tester.widget<OptimizedFolderContentPage>(
          find.byType(OptimizedFolderContentPage, skipOffstage: false),
        );
        expect(page.folderId, theirFolder.id);
        expect(page.fromPartner, isTrue);
        await settle(tester);
        await teardownPage(tester);
      });

      /// Her folder's page, then her note's editor pushed over it. [restored]
      /// pushes both as a launch restore does: in one go, the folder's page
      /// with no word from its opener over cold caches, so it learns it is
      /// hers only after the editor above it opened. [between] opens what
      /// stands between the two.
      Future<void> openAboveHerFolder(
        WidgetTester tester, {
        bool restored = false,
        bool coldEditor = false,
        Future<void> Function()? between,
      }) async {
        await handToPartner(tester);
        pageFolders.invalidateCache();
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<OptimizedFolderBloc>.value(value: folderBloc),
              BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
              BlocProvider<MarkdownBarBloc>.value(value: barBloc),
              BlocProvider<CounterBloc>.value(value: counterBloc),
              BlocProvider<ImportExportBloc>.value(value: exportBloc),
            ],
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              navigatorObservers: [AppNavigator.routeObserver],
              home: const Scaffold(body: Text('beneath')),
            ),
          ),
        );
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => OptimizedFolderContentPage(
              folderId: theirFolder.id,
              title: theirFolder.name,
              fromPartner: restored ? null : true,
            ),
          ),
        );
        if (!restored) {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 500));
          await settle(tester);
        }
        if (between != null) await between();
        navigator.push(
          MaterialPageRoute<void>(
            builder: (_) => OptimizedNoteEditorPage(
              folderId: theirs.folderId,
              noteId: theirs.id,
              metadata: coldEditor ? stored : theirs,
            ),
          ),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        if (coldEditor) {
          // Its load never answers: it has not learned the note is hers.
          await settle(tester);
          return;
        }
        noteBloc.emitContentLoaded(theirs, theirBody);
        await tester.pump();
        await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
        await settle(tester);
      }

      /// What the shared reader does before it announces anything: every
      /// removal of the run is in the database first — her note, then her
      /// folder unless [folder] is false — through its door past the fences.
      Future<void> removeRows(WidgetTester tester, {bool folder = true}) =>
          tester.runAsync(
            () => db.sharedRowDao.writing(() async {
              await db.noteDao.hardDeleteNote(stored.id);
              if (folder) await db.folderDao.hardDeleteFolder(theirFolder.id);
            }),
          );

      const folderLine = 'Maria no longer shares this folder.';
      const noteLine = 'Maria no longer shares this note';
      const deletedLine = 'Deleted on another device';
      const notFoundLine = 'Note not found';
      // Said by a page that never read her name.
      const unnamedNoteLine = 'Your partner no longer shares this note';

      /// Every line seen on screen, frame by frame, for [frames] frames.
      Future<Set<String>> watchLines(
        WidgetTester tester, {
        Set<String>? into,
        int frames = 40,
      }) async {
        final seen = into ?? <String>{};
        for (var i = 0; i < frames; i++) {
          for (final line in [
            folderLine,
            noteLine,
            deletedLine,
            notFoundLine,
            unnamedNoteLine,
          ]) {
            if (find.text(line).evaluate().isNotEmpty) seen.add(line);
          }
          // Real time too: a leave asks the pages in front through reads.
          await tester.runAsync(
            () => Future<void>.delayed(const Duration(milliseconds: 2)),
          );
          await tester.pump(const Duration(milliseconds: 50));
        }
        return seen;
      }

      testWidgets('in one frame: only the page in front speaks', (
        tester,
      ) async {
        await openAboveHerFolder(tester);
        await removeRows(tester);

        await tester.runAsync(() async {
          folderRepository.announceRemoved({theirFolder.id: null});
          noteRepository.announceRemoved({stored.id: theirFolder.id});
        });
        final seen = await watchLines(tester);

        expect(seen, {noteLine});
        expect(find.text('beneath'), findsOneWidget);
        expect(find.byType(OptimizedFolderContentPage), findsNothing);

        await teardownPage(tester);
      });

      testWidgets('restored with cold caches, her folder learning it is hers '
          'after her note above it opened: one bar, the note\'s', (
        tester,
      ) async {
        await openAboveHerFolder(tester, restored: true);
        await removeRows(tester);
        expect(find.byType(OptimizedFolderContentPage), findsNothing);
        expect(
          find.byType(OptimizedFolderContentPage, skipOffstage: false),
          findsOneWidget,
        );

        await tester.runAsync(() async {
          folderRepository.announceRemoved({theirFolder.id: null});
          noteRepository.announceRemoved({stored.id: theirFolder.id});
        });
        final seen = await watchLines(tester);

        expect(seen, {noteLine});
        expect(find.text('beneath'), findsOneWidget);

        await teardownPage(tester);
      });

      /// A folder page of mine — the root — pushed over the top page.
      Future<void> openMine(WidgetTester tester) async {
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(
              MaterialPageRoute<void>(
                builder: (_) => const OptimizedFolderContentPage(
                  folderId: null,
                  title: 'ANTA',
                ),
              ),
            );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
      }

      testWidgets('a folder page of mine between her folder and her note '
          'changes nothing: the note speaks', (tester) async {
        await openAboveHerFolder(tester, between: () => openMine(tester));
        await removeRows(tester);

        await tester.runAsync(
          () async => folderRepository.announceRemoved({theirFolder.id: null}),
        );
        final before = await watchLines(tester, frames: 6);
        expect(before, isEmpty, reason: 'her note is in front');
        await tester.runAsync(
          () async =>
              noteRepository.announceRemoved({stored.id: theirFolder.id}),
        );
        final seen = await watchLines(tester);

        expect(seen, {noteLine});

        await teardownPage(tester);
      });

      testWidgets('a folder page of mine above her folder changes nothing: '
          'the folder speaks', (tester) async {
        await openAboveHerFolder(tester);
        await removeRows(tester);
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await openMine(tester);

        await tester.runAsync(
          () async => folderRepository.announceRemoved({theirFolder.id: null}),
        );
        final seen = await watchLines(tester, frames: 10);

        expect(seen, {folderLine});

        await teardownPage(tester);
      });

      testWidgets('in one frame, the note\'s removal announced first: still '
          'only the page in front speaks', (tester) async {
        await openAboveHerFolder(tester);
        await removeRows(tester);

        await tester.runAsync(() async {
          noteRepository.announceRemoved({stored.id: theirFolder.id});
          folderRepository.announceRemoved({theirFolder.id: null});
        });
        final seen = await watchLines(tester);

        expect(seen, {noteLine});
        expect(find.text('beneath'), findsOneWidget);
        expect(find.byType(OptimizedFolderContentPage), findsNothing);

        await teardownPage(tester);
      });

      testWidgets('the folder\'s leave lands while the note is still closing: '
          'one bar, the note\'s', (tester) async {
        await openAboveHerFolder(tester);
        await removeRows(tester);

        await tester.runAsync(
          () async =>
              noteRepository.announceRemoved({stored.id: theirFolder.id}),
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(
          find.byType(OptimizedNoteEditorPage),
          findsOneWidget,
          reason: 'its route is still going away',
        );
        await tester.runAsync(
          () async => folderRepository.announceRemoved({theirFolder.id: null}),
        );
        final seen = await watchLines(tester);

        expect(seen, {noteLine});
        expect(find.text('beneath'), findsOneWidget);

        await teardownPage(tester);
      });

      testWidgets('in two frames, the folder first: one bar, the note\'s, '
          'said when its own leave lands — nothing before it', (tester) async {
        await openAboveHerFolder(tester);
        await removeRows(tester);

        await tester.runAsync(
          () async => folderRepository.announceRemoved({theirFolder.id: null}),
        );
        final before = await watchLines(tester, frames: 6);
        expect(before, isEmpty, reason: 'the note is in front');
        await tester.runAsync(
          () async =>
              noteRepository.announceRemoved({stored.id: theirFolder.id}),
        );
        final seen = await watchLines(tester);

        expect(seen, {noteLine});
        expect(find.text('beneath'), findsOneWidget);

        await teardownPage(tester);
      });

      testWidgets('in two frames, the note first: the note\'s bar, then the '
          'folder\'s once it is in front — two closings, two bars', (
        tester,
      ) async {
        await openAboveHerFolder(tester);
        await removeRows(tester);

        await tester.runAsync(
          () async =>
              noteRepository.announceRemoved({stored.id: theirFolder.id}),
        );
        final first = await watchLines(tester, frames: 10);
        expect(first, {noteLine});
        // The folder page is in front once the note's route is gone.
        await settleUntil(
          tester,
          () => find
              .byType(OptimizedNoteEditorPage, skipOffstage: false)
              .evaluate()
              .isEmpty,
        );
        await tester.runAsync(
          () async => folderRepository.announceRemoved({theirFolder.id: null}),
        );
        final second = await watchLines(tester);

        expect(second, contains(folderLine));
        expect(find.text(folderLine), findsOneWidget);
        expect(find.text('beneath'), findsOneWidget);

        await teardownPage(tester);
      });

      testWidgets('her note closed by the person before the leave counts for '
          'nothing: the folder speaks', (tester) async {
        await openAboveHerFolder(tester);
        await removeRows(tester);
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        await tester.runAsync(
          () async => folderRepository.announceRemoved({theirFolder.id: null}),
        );
        final seen = await watchLines(tester, frames: 10);

        expect(seen, {folderLine});

        await teardownPage(tester);
      });

      testWidgets('her note closing by the person\'s back as the leave lands '
          'counts for nothing: the folder speaks', (tester) async {
        await openAboveHerFolder(tester);
        await removeRows(tester);
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        expect(find.byType(OptimizedNoteEditorPage), findsOneWidget);

        await tester.runAsync(
          () async => folderRepository.announceRemoved({theirFolder.id: null}),
        );
        final seen = await watchLines(tester, frames: 10);

        expect(seen, {folderLine});

        await teardownPage(tester);
      });

      testWidgets('a page above her folder that is no part of the leave: the '
          'folder\'s line is said on it', (tester) async {
        await openAboveHerFolder(tester);
        await removeRows(tester);
        // Her note's editor closed; a page of mine (Settings, say) on top.
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(
              MaterialPageRoute<void>(
                builder: (_) => const Scaffold(body: Text('Settings')),
              ),
            );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));

        await tester.runAsync(
          () async => folderRepository.announceRemoved({theirFolder.id: null}),
        );
        final seen = await watchLines(tester, frames: 10);

        expect(seen, {folderLine});
        expect(find.text('Settings'), findsOneWidget);

        await teardownPage(tester);
      });

      // Leg 6, B9: decided by who leaves, not by who is hers.
      testWidgets('her folder, a page of mine, her other folder that stays: '
          'the folder\'s bar, at once, over them', (tester) async {
        final other = (await tester.runAsync(() async {
          final folder = await db.folderDao.createFolder(name: 'Recipes');
          await db.customStatement(
            "UPDATE folders SET owner_id = 'maria-uid' WHERE id = ?",
            [folder.id],
          );
          return folder;
        }))!;
        await openAboveHerFolder(
          tester,
          between: () async {
            await openMine(tester);
            tester
                .state<NavigatorState>(find.byType(Navigator))
                .push(
                  MaterialPageRoute<void>(
                    builder: (_) => OptimizedFolderContentPage(
                      folderId: other.id,
                      title: other.name,
                      fromPartner: true,
                    ),
                  ),
                );
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 500));
            await settle(tester);
          },
        );
        // Her note's editor closed by the person: her other folder on top.
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        await settle(tester);
        await removeRows(tester);

        await tester.runAsync(() async {
          noteRepository.announceRemoved({stored.id: theirFolder.id});
          folderRepository.announceRemoved({theirFolder.id: null});
        });
        final seen = await watchLines(tester);

        expect(seen, {folderLine});
        expect(find.text('Recipes'), findsWidgets, reason: 'it stays');

        await teardownPage(tester);
        await tester.runAsync(() => db.folderDao.hardDeleteFolder(other.id));
      });

      for (final noteFirst in [true, false]) {
        testWidgets('an editor over cold caches that has not learned the note '
            'is hers, above her folder, both leave '
            '(${noteFirst ? 'the note' : 'the folder'} heard first): one bar, '
            'in the share\'s words — her name unread, so the stand-in\'s', (
          tester,
        ) async {
          await openAboveHerFolder(tester, coldEditor: true);
          await removeRows(tester);

          await tester.runAsync(() async {
            if (noteFirst) {
              noteRepository.announceRemoved({stored.id: theirFolder.id});
            }
            folderRepository.announceRemoved({theirFolder.id: null});
            if (!noteFirst) {
              noteRepository.announceRemoved({stored.id: theirFolder.id});
            }
          });
          final seen = await watchLines(tester);

          expect(seen, {unnamedNoteLine});
          expect(find.text('beneath'), findsOneWidget);

          await teardownPage(tester);
        });
      }
    });

    testWidgets('a leave under a dialog waits, and never closes the dialog', (
      tester,
    ) async {
      await openNote(tester);
      unawaited(
        showDialog<void>(
          context: tester.element(editorFinder),
          builder: (_) => const AlertDialog(content: Text('above')),
        ),
      );
      await tester.pumpAndSettle();

      await tester.runAsync(
        () async => noteRepository.announceRemoved({stored.id: theirFolder.id}),
      );
      await settle(tester);
      await tester.pumpAndSettle();
      expect(find.text('above'), findsOneWidget);
      expect(pages(), findsOneWidget);

      tester.state<NavigatorState>(find.byType(Navigator)).pop();
      await tester.pumpAndSettle();
      await settle(tester);
      await tester.pumpAndSettle();
      expect(pages(), findsNothing);
      expect(find.text('beneath'), findsOneWidget);

      await teardownPage(tester);
    });

    testWidgets('F3: a note of mine in a folder I share wears the sign beside '
        'its title from the first frame', (tester) async {
      final inShared = stored.copyWith(sharedThroughFolderId: theirFolder.id);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
            BlocProvider<MarkdownBarBloc>.value(value: barBloc),
            BlocProvider<CounterBloc>.value(value: counterBloc),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: OptimizedNoteEditorPage(
              folderId: inShared.folderId,
              noteId: inShared.id,
              metadata: inShared,
            ),
          ),
        ),
      );
      // The very first frame, before any read has answered.
      expect(appBar(tester).shared, isTrue);
      expect(find.byIcon(Icons.group_rounded), findsOneWidget);

      noteBloc.emitContentLoaded(inShared, theirBody);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      expect(appBar(tester).shared, isTrue);
      expect(appBar(tester).sharedLabel, 'Shared with Maria');
      expect(editorOf(tester).readOnly, isFalse);
      expect(find.byType(SharedReadOnlyLine), findsNothing);
      final title = tester.getTopRight(find.text('Weekend'));
      final sign = tester.getTopLeft(find.byIcon(Icons.group_rounded));
      expect(sign.dx - title.dx, RowMetrics.shareMarkGap);

      await teardownPage(tester);
    });

    // Review 2, finding 9: the bar said "Shared with your partner", then
    // "Shared with Maria" once a read answered.
    testWidgets('F6a: the partner already known, the first frame\'s bar names '
        'her', (tester) async {
      OptimizedNoteEditorPage.knownShare = () => share.availability;
      addTearDown(
        () =>
            OptimizedNoteEditorPage.knownShare = () =>
                ShareService.knownAvailability,
      );
      final semantics = tester.ensureSemantics();
      final inShared = stored.copyWith(sharedThroughFolderId: theirFolder.id);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
            BlocProvider<MarkdownBarBloc>.value(value: barBloc),
            BlocProvider<CounterBloc>.value(value: counterBloc),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: OptimizedNoteEditorPage(
              folderId: inShared.folderId,
              noteId: inShared.id,
              metadata: inShared,
            ),
          ),
        ),
      );
      // The very first frame, before any read has answered.
      expect(appBar(tester).sharedLabel, 'Shared with Maria');
      expect(
        find.bySemanticsLabel(RegExp('Shared with Maria')),
        findsOneWidget,
      );

      noteBloc.emitContentLoaded(inShared, theirBody);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      expect(appBar(tester).sharedLabel, 'Shared with Maria');
      semantics.dispose();

      await teardownPage(tester);
    });

    testWidgets('F3: with the sign switched off, or no pair, the note of '
        'mine wears none', (tester) async {
      final inShared = stored.copyWith(sharedThroughFolderId: theirFolder.id);
      share.mine = false;
      await openNote(tester, opened: inShared);
      expect(appBar(tester).shared, isFalse);
      expect(find.byIcon(Icons.group_rounded), findsNothing);
      await teardownPage(tester);

      share.mine = true;
      share.emit(const ShareNotPaired());
      // An equal load answer is no change to the bloc's listeners.
      noteBloc.reset();
      await openNote(tester, opened: inShared);
      expect(appBar(tester).shared, isFalse);
      await teardownPage(tester);

      // The pair back: the sign returns once the page has read it.
      share.emit(
        const ShareReady(
          ShareAudience(id: 'pair-1', displayName: 'Maria', members: [maria]),
        ),
      );
      noteBloc.reset();
      await openNote(tester, opened: inShared);
      expect(appBar(tester).shared, isTrue);
      await teardownPage(tester);
    });

    testWidgets('F3: the sign switched off and already read, the first frame '
        'draws none — no sign that shows and then goes', (tester) async {
      ShareService.publishLookForTesting(const ShareLook(markMine: false));
      addTearDown(() => ShareService.publishLookForTesting(null));
      share.mine = false;
      final inShared = stored.copyWith(sharedThroughFolderId: theirFolder.id);
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
            BlocProvider<MarkdownBarBloc>.value(value: barBloc),
            BlocProvider<CounterBloc>.value(value: counterBloc),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            home: OptimizedNoteEditorPage(
              folderId: inShared.folderId,
              noteId: inShared.id,
              metadata: inShared,
            ),
          ),
        ),
      );
      expect(appBar(tester).shared, isFalse);
      expect(find.byIcon(Icons.group_rounded), findsNothing);

      noteBloc.emitContentLoaded(inShared, theirBody);
      await tester.pump();
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      expect(appBar(tester).shared, isFalse);
      await teardownPage(tester);
    });

    testWidgets("a wiki link resolves on its note's side: in the partner's "
        'note to hers, in mine to mine', (tester) async {
      late NoteMetadata myPlan;
      late NoteMetadata herPlan;
      await tester.runAsync(() async {
        myPlan = await storageService.createNote(
          folderId: mineFolder.id,
          title: 'Plan',
          content: 'mine',
        );
        herPlan = await storageService.createNote(
          folderId: theirFolder.id,
          title: 'Plan',
          content: 'hers',
        );
      });
      await handToPartner(tester);
      await tester.runAsync(
        () => db.sharedRowDao.writing(
          () => db.customStatement(
            "UPDATE notes SET owner_id = 'maria-uid' WHERE id = ?",
            [herPlan.id],
          ),
        ),
      );

      OptimizedNoteEditorPage opened() =>
          tester.widgetList<OptimizedNoteEditorPage>(pages()).last;

      /// Makes [newer] the more recent namesake, so recency alone would pick
      /// it; only the side may decide.
      Future<void> newest(NoteMetadata newer, NoteMetadata older) =>
          tester.runAsync(() async {
            for (final (note, year) in [(newer, 2026), (older, 2025)]) {
              await db.sharedRowDao.writing(
                () => db.customStatement(
                  'UPDATE notes SET updated_at = ? WHERE id = ?',
                  [DateTime.utc(year).millisecondsSinceEpoch ~/ 1000, note.id],
                ),
              );
            }
            noteRepository.invalidateAll();
          });

      // Her note, opened where my namesake is the neighbour and the newer.
      await newest(myPlan, herPlan);
      await openNote(tester, opened: theirs.copyWith(folderId: mineFolder.id));
      editorOf(tester).onOpenWikiLink!('Plan');
      await settleUntil(tester, () => pages().evaluate().length == 2);
      expect(opened().noteId, herPlan.id);
      expect(opened().metadata!.fromPartner, isTrue);
      await teardownPage(tester);

      // My note, opened where her namesake is the neighbour and the newer.
      await newest(herPlan, myPlan);
      noteBloc.reset();
      await openNote(
        tester,
        opened: stored.copyWith(folderId: theirFolder.id, fromPartner: false),
      );
      editorOf(tester).onOpenWikiLink!('Plan');
      await settleUntil(tester, () => pages().evaluate().length == 2);
      expect(opened().noteId, myPlan.id);
      await teardownPage(tester);
    });

    testWidgets('a note gone before it could load closes the page with the '
        'gone line, never a blank page', (tester) async {
      noteBloc.answerLoads = true;
      Future<void> openGone(NoteMetadata note) async {
        await tester.pumpWidget(
          MultiBlocProvider(
            providers: [
              BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
              BlocProvider<MarkdownBarBloc>.value(value: barBloc),
              BlocProvider<CounterBloc>.value(value: counterBloc),
            ],
            child: MaterialApp(
              localizationsDelegates: AppLocalizations.localizationsDelegates,
              supportedLocales: AppLocalizations.supportedLocales,
              navigatorObservers: [AppNavigator.routeObserver],
              home: const Scaffold(body: Text('beneath')),
            ),
          ),
        );
        tester
            .state<NavigatorState>(find.byType(Navigator))
            .push(
              MaterialPageRoute<void>(
                builder: (_) => OptimizedNoteEditorPage(
                  folderId: note.folderId,
                  noteId: note.id,
                  metadata: note,
                ),
              ),
            );
        await tester.pump();
        await settleUntil(tester, () => pages().evaluate().isEmpty);
        await tester.pumpAndSettle();
      }

      await openGone(theirs.copyWith(id: 'gone-theirs'));
      expect(find.text('beneath'), findsOneWidget);
      expect(find.text('Maria no longer shares this note'), findsOneWidget);
      await teardownPage(tester);

      noteBloc.reset();
      noteBloc.answerLoads = true;
      await openGone(stored.copyWith(id: 'gone-mine'));
      expect(find.text('beneath'), findsOneWidget);
      expect(find.text(l10n.noteNotFound), findsOneWidget);
      await teardownPage(tester);
    });

    testWidgets("a partner's change keeps my selection while the text under "
        'it stands; one that touches it collapses it', (tester) async {
      await openNote(tester);
      final controller = editorOf(tester).controller;
      const milk = CodeLineSelection(
        baseIndex: 1,
        baseOffset: 0,
        extentIndex: 1,
        extentOffset: 4,
      );
      controller.selection = milk;
      await tester.pump();

      await partnerEdits(tester, '- [ ] eggs\nmilk\nbread and butter');
      await tester.pump();
      expect(controller.text, '- [ ] eggs\nmilk\nbread and butter');
      expect(controller.selection, milk);
      expect(controller.selectedText, 'milk');

      await partnerEdits(tester, '- [ ] eggs\noat milk\nbread and butter');
      await tester.pump();
      expect(
        controller.selection,
        const CodeLineSelection.collapsed(index: 1, offset: 0),
      );

      await teardownPage(tester);
    });

    testWidgets("the partner's note never starts the save machinery; a note "
        'of mine does', (tester) async {
      final tracked = <String>[];
      OptimizedNoteEditorPage.autoSaveFactory =
          ({required onSave, required onChangeDetected}) => _RecordingAutoSave(
            onSave: onSave,
            onChangeDetected: onChangeDetected,
            tracked: tracked,
          );
      addTearDown(() => OptimizedNoteEditorPage.autoSaveFactory = null);

      await openNote(tester);
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.paused,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
        await tester.pump();
      }
      await settle(tester);
      expect(tracked, isEmpty, reason: 'nothing tracked, nothing forced');
      await teardownPage(tester);

      noteBloc.reset();
      await openNote(tester, opened: stored);
      expect(tracked, contains('track'), reason: 'the control: mine is');
      await teardownPage(tester);
    });

    testWidgets('a read-only page has nothing unsaved: it claims no conflict '
        "filing, and the partner's change files no copy", (tester) async {
      await openNote(tester);

      expect(OpenNoteRegistry.claimsConflictFiling(stored.id), isFalse);
      await partnerEdits(tester, 'milk\nbread\ncoffee');
      await tester.pump();

      expect(editorOf(tester).controller.text, 'milk\nbread\ncoffee');
      final inFolder = (await tester.runAsync(
        () => db.noteDao.getNotesByFolder(theirFolder.id),
      ))!;
      expect([for (final n in inFolder) n.title], ['Weekend']);

      await teardownPage(tester);
    });

    /// Shares or un-shares the note's folder beneath the open page, as a
    /// share act or a merge does: the mark, then the census dropped.
    Future<void> markFolder(WidgetTester tester, String? pairId) async {
      await tester.runAsync(() async {
        await db.folderDao.setSharedPair(theirFolder.id, pairId);
        noteRepository.shareCensus.forget();
      });
      await settle(tester);
    }

    testWidgets('F3: the sign follows the folder shared and un-shared while '
        'the note is open', (tester) async {
      await openNote(tester, opened: stored);
      expect(appBar(tester).shared, isFalse);

      await markFolder(tester, 'pair-1');
      expect(appBar(tester).shared, isTrue);
      expect(appBar(tester).sharedLabel, 'Shared with Maria');

      await markFolder(tester, null);
      expect(appBar(tester).shared, isFalse);
      expect(noteBloc.updates, isEmpty);

      await teardownPage(tester);
    });

    testWidgets('F3: the sign follows "Mark what you share" switched off '
        'and back on above the page', (tester) async {
      addTearDown(() => ShareService.publishLookForTesting(null));
      await tester.runAsync(() async {
        await db.folderDao.setSharedPair(theirFolder.id, 'pair-1');
        noteRepository.shareCensus.forget();
      });
      await openNote(
        tester,
        opened: stored.copyWith(sharedThroughFolderId: theirFolder.id),
      );
      expect(appBar(tester).shared, isTrue);

      Future<void> visitAbove(ShareLook look) async {
        final navigator = tester.state<NavigatorState>(find.byType(Navigator));
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const Text('Sharing')),
        );
        await tester.pumpAndSettle();
        ShareService.publishLookForTesting(look);
        navigator.pop();
        await tester.pumpAndSettle();
        await settle(tester);
      }

      await visitAbove(const ShareLook(markMine: false));
      expect(appBar(tester).shared, isFalse);
      await visitAbove(const ShareLook(markMine: true));
      expect(appBar(tester).shared, isTrue);

      await teardownPage(tester);
    });

    group('Copy to my notes', () {
      setUp(() {
        GetIt.I.registerSingleton<FolderNameIndex>(
          FolderNameIndex(folderService: folderService),
        );
        GetIt.I.registerSingleton<RecentDestinationsService>(
          RecentDestinationsService(),
        );
      });

      tearDown(() async {
        await GetIt.I.unregister<FolderNameIndex>();
        await GetIt.I.unregister<RecentDestinationsService>();
      });

      Future<void> copyInto(
        WidgetTester tester,
        String folderName, {
        Future<void> Function()? beforeConfirm,
      }) async {
        await openMenu(tester);
        await tester.tap(find.text(l10n.sharedNoteCopy));
        await tester.pump();
        await settleUntil(
          tester,
          () => find.text(folderName).evaluate().isNotEmpty,
        );
        await settle(tester);
        await tester.pumpAndSettle();
        expect(
          find.text(theirFolder.name),
          findsNothing,
          reason: 'the partner\'s folders are no destination',
        );
        await tester.tap(find.text(folderName));
        await settle(tester);
        await tester.pumpAndSettle();
        await beforeConfirm?.call();
        // The picker's copy purpose: its button says the act, not "Move to".
        await tester.tap(
          find.descendant(
            of: find.byType(FilledButton),
            matching: find.text(l10n.pickCopyConfirm),
          ),
        );
        await tester.pump();
      }

      testWidgets('the page gone while the copy is written: the copy still '
          'opens, and the line is still said', (tester) async {
        await handToPartner(tester);
        noteBloc.answerLoads = true;
        await openNote(tester);

        await copyInto(tester, mineFolder.name);
        // Back, before drift has answered the write.
        tester.state<NavigatorState>(find.byType(Navigator)).pop();
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 500));
        expect(pages(), findsNothing);

        await settleUntil(tester, () => pages().evaluate().length == 1);
        await settle(tester);
        await tester.pump();
        final copy = tester.widget<OptimizedNoteEditorPage>(pages());
        expect(copy.metadata!.fromPartner, isFalse);
        expect(copy.folderId, mineFolder.id);
        // On the app's messenger, which draws it on the page in front.
        expect(find.text(l10n.sharedNoteCopied('Maria')), findsOneWidget);

        await tester.pump(const Duration(seconds: 4));
        await teardownPage(tester);
      });

      testWidgets('the note leaving while the picker is open copies nothing '
          "and says nothing: the page's own leave line is the one voice", (
        tester,
      ) async {
        await handToPartner(tester);
        await openNote(tester);

        await copyInto(
          tester,
          mineFolder.name,
          beforeConfirm: () async {
            await tester.runAsync(() async {
              await db.sharedRowDao.writing(
                () => db.customStatement(
                  'UPDATE notes SET is_deleted = 1 WHERE id = ?',
                  [stored.id],
                ),
              );
              noteRepository.announceRemoved({stored.id: theirFolder.id});
            });
            await settle(tester);
          },
        );
        await settle(tester);
        await tester.pumpAndSettle();
        await settle(tester);
        await tester.pumpAndSettle();

        expect(find.text(l10n.noteNotFound), findsNothing);
        expect(find.text('Maria no longer shares this note'), findsOneWidget);
        expect(pages(), findsNothing);
        final inMine = (await tester.runAsync(
          () => db.noteDao.getNotesByFolder(mineFolder.id),
        ))!;
        expect(inMine, isEmpty);

        await tester.pump(const Duration(seconds: 4));
        await teardownPage(tester);
      });

      testWidgets('the folder deleted between the pick and the copy says so '
          'plainly and copies nothing', (tester) async {
        await handToPartner(tester);
        await openNote(tester);

        await copyInto(
          tester,
          mineFolder.name,
          beforeConfirm: () =>
              tester.runAsync(() => folderService.deleteFolder(mineFolder.id)),
        );
        await settle(tester);
        await tester.pump();

        expect(find.text(l10n.sharedNoteCopyFolderGone), findsOneWidget);
        expect(find.textContaining('FolderGoneException'), findsNothing);
        expect(pages(), findsOneWidget);

        await tester.pump(const Duration(seconds: 4));
        await teardownPage(tester);
      });

      testWidgets('N8: the copy is a note of mine in the folder I pick, open '
          'on top, and one line says it no longer follows hers', (
        tester,
      ) async {
        await handToPartner(tester);
        noteBloc.answerLoads = true;
        await openNote(tester);

        await copyInto(tester, mineFolder.name);
        await settleUntil(tester, () => pages().evaluate().length == 2);
        await settle(tester);

        final copies = (await tester.runAsync(
          () => db.noteDao.getNotesByFolder(mineFolder.id),
        ))!;
        expect(copies.single.title, 'Weekend');
        expect(
          await tester.runAsync(
            () => db.contentChunkDao.loadContent(copies.single.id),
          ),
          theirBody,
        );
        final top = tester.widgetList<OptimizedNoteEditorPage>(pages()).last;
        expect(top.noteId, copies.single.id);
        expect(top.metadata!.fromPartner, isFalse);
        expect(
          find.text(l10n.sharedNoteCopied('Maria'), skipOffstage: false),
          findsOneWidget,
        );
        expect(noteBloc.updates.where((u) => u.noteId == stored.id), isEmpty);

        await teardownPage(tester);
      });

      testWidgets('a title the folder already holds says so and copies '
          'nothing', (tester) async {
        await tester.runAsync(
          () => storageService.createNote(
            folderId: mineFolder.id,
            title: 'Weekend',
            content: 'mine',
          ),
        );
        await handToPartner(tester);
        await openNote(tester);

        await copyInto(tester, mineFolder.name);
        await settle(tester);
        await tester.pump();

        expect(find.text(l10n.noteTitleAlreadyExists('Weekend')), findsOne);
        expect(pages(), findsOneWidget);
        final inMine = (await tester.runAsync(
          () => db.noteDao.getNotesByFolder(mineFolder.id),
        ))!;
        expect(inMine.single.title, 'Weekend');
        expect(
          await tester.runAsync(
            () => db.contentChunkDao.loadContent(inMine.single.id),
          ),
          'mine',
        );

        await tester.pump(const Duration(seconds: 4));
        await teardownPage(tester);
      });
    });
  });

  // The page's own `{cN}` path: the bar's press reaches `_handleShortcut`,
  // the picker's choice `_showCounterPicker`, over a real bloc and the real
  // service.
  group('counter numbers written into the note', () {
    late CounterService counters;
    late CounterBloc counting;
    late Folder counterFolder;
    late String sets;
    late String laps;
    late NoteMetadata created;
    late Zone outside;

    setUpAll(() async {
      outside = Zone.current;
      counting = CounterBloc(
        counterService: await CounterService.getInstance(),
      );
      counterFolder = await db.folderDao.createFolder(name: 'Counted notes');
    });

    tearDownAll(() => counting.close());

    setUp(() async {
      counters = await CounterService.getInstance();
      sets = await counters.addCounter(name: 'Sets', startValue: 0);
      laps = await counters.addCounter(
        name: 'Laps',
        startValue: 1,
        scope: CounterScope.perNote,
      );
      counting.add(const LoadCounters());
      await pumpEventQueue();
      // The row the early create would write: a case answers the page's
      // create with it when the case says so.
      final note = await db.noteDao.createNote(
        folderId: counterFolder.id,
        title: '',
      );
      created = NoteMetadata(
        id: note.id,
        folderId: counterFolder.id,
        title: '',
        preview: '',
        contentLength: 0,
        chunkCount: 0,
        isCompressed: false,
        createdAt: note.createdAt,
        updatedAt: note.updatedAt,
      );
    });

    tearDown(() async {
      await counters.deleteCounter(sets);
      await counters.deleteCounter(laps);
    });

    Future<CodeLineEditingController> mount(
      WidgetTester tester, {
      bool newNote = false,
      CounterBloc? counterBloc,
    }) async {
      await tester.pumpWidget(
        MultiBlocProvider(
          providers: [
            BlocProvider<OptimizedNoteBloc>.value(value: noteBloc),
            BlocProvider<MarkdownBarBloc>.value(value: barBloc),
            BlocProvider<CounterBloc>.value(value: counterBloc ?? counting),
          ],
          child: MaterialApp(
            localizationsDelegates: AppLocalizations.localizationsDelegates,
            supportedLocales: AppLocalizations.supportedLocales,
            navigatorObservers: [AppNavigator.routeObserver],
            home: newNote
                ? OptimizedNoteEditorPage(folderId: counterFolder.id)
                : const OptimizedNoteEditorPage(
                    folderId: folderId,
                    noteId: noteId,
                  ),
          ),
        ),
      );
      if (!newNote) {
        noteBloc.emitContentLoaded(metadata, content);
        await tester.pump();
      }
      await settleUntil(tester, () => editorFinder.evaluate().isNotEmpty);
      await settle(tester);
      final controller = editorOf(tester).controller;
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 0,
      );
      await tester.pump();
      return controller;
    }

    MarkdownBar barOf(WidgetTester tester) => tester.widget<MarkdownBar>(
      find.byType(MarkdownBar, skipOffstage: false),
    );

    CustomMarkdownShortcut naming(String text, List<String> ids) =>
        CustomMarkdownShortcut(
          id: 'test-counted',
          label: 'test',
          iconCodePoint: 0xe000,
          iconFontFamily: 'MaterialIcons',
          beforeText: text,
          afterText: '',
          counters: [for (final id in ids) CounterBinding(counterId: id)],
        );

    Future<void> press(WidgetTester tester, CustomMarkdownShortcut s) async {
      barOf(tester).onShortcutPressed(s);
      await settle(tester, rounds: 4);
    }

    /// What the service holds in memory for [id] on [note] (`''`: global).
    int? held(String id, String note) => note.isEmpty
        ? counters.getGlobalValue(id)
        : counters.cachedNoteValues(note)?[id];

    /// The row once the pending taps are written: the app forces the
    /// debounced write on pause, and so does the case before it reads the
    /// table.
    Future<int?> stored(WidgetTester tester, String id, String note) async {
      await tester.runAsync(counters.flush);
      return tester.runAsync<int?>(() => db.counterDao.getValue(id, note));
    }

    for (final perNote in [false, true]) {
      testWidgets('one counter named twice writes each of its counts, '
          '${perNote ? 'per note' : 'global'}', (tester) async {
        final id = perNote ? laps : sets;
        final note = perNote ? noteId : '';
        final start = perNote ? 1 : 0;
        final controller = await mount(tester);

        await press(tester, naming('Set {c1} / {c1} ', [id]));

        expect(
          controller.codeLines[0].text,
          'Set ${start + 1} / ${start + 2} first line',
        );
        expect(held(id, note), start + 2);
        expect((counting.state as CounterLoaded).counterValues[id], start + 2);
        expect(await stored(tester, id, note), start + 2);
        await teardownPage(tester);
      });
    }

    Future<void> pick(WidgetTester tester, String name) async {
      barOf(tester).onCounter!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.tap(find.text(name));
      await settle(tester, rounds: 4);
    }

    testWidgets('the counter picker writes the number it counted', (
      tester,
    ) async {
      final controller = await mount(tester);

      await pick(tester, 'Sets');

      expect(controller.codeLines[0].text, '1first line');
      expect(find.text('Not counted — nothing inserted'), findsNothing);
      expect(held(sets, ''), 1);
      expect(await stored(tester, sets, ''), 1);
      await teardownPage(tester);
    });

    testWidgets('the counter picker writes nothing when nothing was counted', (
      tester,
    ) async {
      final controller = await mount(tester);
      barOf(tester).onCounter!();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      // Gone beneath the open picker, as a sync pull can do.
      await tester.runAsync(() => counters.deleteCounter(sets));

      await tester.tap(find.text('Sets'));
      await settle(tester, rounds: 4);

      expect(controller.codeLines[0].text, 'first line');
      // Said, not silent: the person picked a counter and sees no number.
      expect(find.text('Not counted — nothing inserted'), findsOneWidget);
      await teardownPage(tester);
    });

    group('the Generator', () {
      tearDown(() async {
        await db.userSettingsDao.deleteValue(SettingsKeys.generatorConfig);
        await db.userSettingsDao.deleteValue(SettingsKeys.generatorMaxLines);
      });

      Finder control(String id) => find.byWidgetPredicate(
        (widget) => widget is Semantics && widget.properties.identifier == id,
      );

      GeneratorSheet sheetOf(WidgetTester tester) =>
          tester.widget<GeneratorSheet>(find.byType(GeneratorSheet));

      Future<void> sheetIn(WidgetTester tester) async {
        await settleUntil(
          tester,
          () => find.byType(GeneratorSheet).evaluate().isNotEmpty,
        );
        await tester.pump(const Duration(milliseconds: 400));
      }

      /// Taps the bar's bolt over a sheet last left as [config].
      Future<void> open(WidgetTester tester, GeneratorConfig config) async {
        await tester.runAsync(() => settings.setGeneratorConfig(config));
        barOf(tester).onGenerator!();
        await sheetIn(tester);
      }

      Future<void> leave(WidgetTester tester, String id) async {
        await tester.tap(control(id));
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 400));
        expect(find.byType(GeneratorSheet), findsNothing);
      }

      List<String> linesOf(CodeLineEditingController controller) =>
          controller.text.split('\n');

      testWidgets('Insert writes the series below the caret\'s line in one '
          'undo step, and gives the editor its focus', (tester) async {
        final controller = await mount(tester);
        controller.selection = const CodeLineSelection.collapsed(
          index: 0,
          offset: 'first line'.length,
        );
        await open(
          tester,
          const GeneratorConfig(
            beforeText: '- [ ] {n}',
            middle: GeneratorMiddle.none,
            count: 3,
          ),
        );
        await leave(tester, SemanticsIds.generatorInsert);

        expect(linesOf(controller).take(5), [
          'first line',
          '- [ ] 1',
          '- [ ] 2',
          '- [ ] 3',
          'second line',
        ]);
        expect(
          controller.selection,
          const CodeLineSelection.collapsed(index: 3, offset: 7),
        );
        expect(editorOf(tester).focusNode.hasFocus, isTrue);

        controller.undo();
        await tester.pump();
        expect(controller.text, content);
        await teardownPage(tester);
      });

      testWidgets('the counters count once per token in the order the text '
          'shows them; one that is gone leaves its token', (tester) async {
        final controller = await mount(tester);
        await open(
          tester,
          GeneratorConfig(
            beforeSeriesText: 'From {c1}',
            beforeText: '{c1} {c2} ',
            middle: GeneratorMiddle.none,
            count: 2,
            counters: [
              CounterBinding(counterId: sets),
              const CounterBinding(counterId: 'gone'),
            ],
          ),
        );
        expect(held(sets, ''), 0, reason: 'the preview only reads');
        await leave(tester, SemanticsIds.generatorInsert);

        expect(linesOf(controller).take(4), [
          'From 1',
          '2 {c2} ',
          '3 {c2} ',
          'first line',
        ]);
        expect(held(sets, ''), 3);
        expect(await stored(tester, sets, ''), 3);
        await teardownPage(tester);
      });

      testWidgets('leaving it writes nothing, counts nothing and keeps what '
          'was configured', (tester) async {
        final controller = await mount(tester);
        await open(
          tester,
          GeneratorConfig(
            beforeText: '{c1} ',
            count: 2,
            counters: [CounterBinding(counterId: sets)],
          ),
        );
        await tester.enterText(
          find.descendant(
            of: control(SemanticsIds.generatorBefore),
            matching: find.byType(EditableText),
          ),
          'Day {c1} ',
        );
        await leave(tester, SemanticsIds.generatorClose);

        expect(controller.text, content);
        expect(controller.canUndo, isFalse);
        expect(held(sets, ''), 0);
        final kept = await tester.runAsync(settings.getGeneratorConfig);
        expect(kept!.beforeText, 'Day {c1} ');
        expect(kept.count, 2);
        await teardownPage(tester);
      });

      testWidgets('the sheet gets the shortcuts the note\'s bar shows, in '
          'their order, without the Generator\'s own', (tester) async {
        final bars = (await tester.runAsync(MarkdownBarService.getInstance))!;
        final profile = bars.activeProfile;
        addTearDown(() => bars.updateShortcuts(profile.id, profile.shortcuts));
        await tester.runAsync(
          () => bars.updateShortcuts(profile.id, [
            for (final s in profile.shortcuts.reversed)
              s.copyWith(isVisible: s.id != 'default_italic'),
          ]),
        );
        await mount(tester);
        final all = [for (final s in barOf(tester).shortcuts) s.id];
        expect(all, containsAll(['default_italic', 'default_generator']));
        await open(tester, GeneratorConfig.fresh);

        expect(
          [for (final s in sheetOf(tester).barShortcuts) s.id],
          [
            for (final id in all)
              if (id != 'default_italic' && id != 'default_generator') id,
          ],
        );
        await leave(tester, SemanticsIds.generatorClose);
        await teardownPage(tester);
      });

      testWidgets('two quick taps open one sheet', (tester) async {
        await mount(tester);
        barOf(tester).onGenerator!();
        await open(tester, GeneratorConfig.fresh);

        expect(
          find.byType(GeneratorSheet, skipOffstage: false),
          findsOneWidget,
        );
        await leave(tester, SemanticsIds.generatorClose);
        await teardownPage(tester);
      });

      testWidgets('the note gets the month in the app\'s language, as the '
          'preview showed it', (tester) async {
        tester.platformDispatcher.localesTestValue = const [Locale('ro')];
        addTearDown(tester.platformDispatcher.clearLocalesTestValue);
        final controller = await mount(tester);
        final today = DateFormat('d MMMM yyyy', 'ro').format(DateTime.now());
        await open(
          tester,
          const GeneratorConfig(count: 1, dateFormat: 'd MMMM yyyy'),
        );
        await leave(tester, SemanticsIds.generatorInsert);

        expect(controller.codeLines[0].text, today);
        await teardownPage(tester);
      });

      for (final (shortcut, stored, expected) in [
        ('a Date button of its own pattern', 'yyyy/MM/dd', 'yyyy/MM/dd'),
        ('no Date button', null, ShortcutApplier.fallbackDateFormat),
      ]) {
        testWidgets('a config that names no format writes the bar\'s: '
            '$shortcut', (tester) async {
          final bars = (await tester.runAsync(MarkdownBarService.getInstance))!;
          final profile = bars.activeProfile;
          addTearDown(
            () => bars.updateShortcuts(profile.id, profile.shortcuts),
          );
          await tester.runAsync(
            () => bars.updateShortcuts(profile.id, [
              for (final s in profile.shortcuts)
                if (s.id != 'default_date')
                  s
                else if (stored != null)
                  s.copyWith(dateFormat: stored),
            ]),
          );
          final controller = await mount(tester);
          final today = DateFormat(expected, 'en').format(DateTime.now());

          await open(tester, const GeneratorConfig(count: 1));
          expect(sheetOf(tester).appDateFormat, expected);
          await leave(tester, SemanticsIds.generatorInsert);

          expect(controller.codeLines[0].text, today);
          await teardownPage(tester);
        });
      }

      testWidgets('the stored limit reaches the sheet and holds what is '
          'written, lowered below the lines last configured', (tester) async {
        await tester.runAsync(() => settings.setGeneratorMaxLines(5));
        final controller = await mount(tester);
        await open(
          tester,
          const GeneratorConfig(
            beforeText: '{n}.{k}',
            middle: GeneratorMiddle.none,
            count: 4,
            repeatEach: 2,
          ),
        );
        expect(sheetOf(tester).maxLines, 5);
        await leave(tester, SemanticsIds.generatorInsert);

        // Whole values only: a third would need a sixth line.
        expect(linesOf(controller).take(5), [
          '1.1',
          '1.2',
          '2.1',
          '2.2',
          'first line',
        ]);
        await teardownPage(tester);
      });

      // The sheet fits its counts to the limit itself; a series that runs to
      // a date is the one only the page's own plan holds to it.
      testWidgets('a series to a date stops at the stored limit', (
        tester,
      ) async {
        await tester.runAsync(() => settings.setGeneratorMaxLines(5));
        final controller = await mount(tester);
        await open(tester, GeneratorConfig.fresh);
        Navigator.of(tester.element(find.byType(GeneratorSheet))).pop(
          GeneratorRequest(
            config: const GeneratorConfig(repeatEach: 2, dateFormat: 'd'),
            start: DateTime(2026, 12, 1),
            until: DateTime(2026, 12, 31),
          ),
        );
        await settle(tester);

        expect(linesOf(controller).take(5), ['1', '1', '2', '2', 'first line']);
        await teardownPage(tester);
      });

      testWidgets('settings that cannot be read open it fresh, at the limit '
          'it ships with', (tester) async {
        final controller = await mount(tester);
        await tester.runAsync(() async {
          await settings.setGeneratorMaxLines(5);
          await settings.setGeneratorConfig(const GeneratorConfig(count: 3));
          // A row the database cannot map: reading it throws.
          await db.customStatement(
            'UPDATE user_settings SET updated_at = ? WHERE key = ?',
            ['unreadable', SettingsKeys.generatorConfig],
          );
        });
        await expectLater(
          tester.runAsync(
            () => settings.getGeneratorConfig().then(
              (_) => false,
              onError: (_) => true,
            ),
          ),
          completion(isTrue),
        );

        barOf(tester).onGenerator!();
        await sheetIn(tester);

        expect(sheetOf(tester).initial, GeneratorConfig.fresh);
        expect(sheetOf(tester).maxLines, SettingsKeys.defaultGeneratorMaxLines);
        expect(sheetOf(tester).appearance, const CalendarAppearance());
        await leave(tester, SemanticsIds.generatorInsert);
        expect(
          linesOf(controller),
          hasLength(content.split('\n').length + GeneratorConfig.fresh.count),
        );
        await teardownPage(tester);
      });

      testWidgets('a per-note counter counts on its note', (tester) async {
        final controller = await mount(tester);
        await open(
          tester,
          GeneratorConfig(
            beforeText: 'Lap {c1}',
            middle: GeneratorMiddle.none,
            count: 2,
            counters: [CounterBinding(counterId: laps)],
          ),
        );
        await leave(tester, SemanticsIds.generatorInsert);

        expect(linesOf(controller).take(3), ['Lap 2', 'Lap 3', 'first line']);
        expect(held(laps, noteId), 3);
        expect(await stored(tester, laps, noteId), 3);
        expect(counters.getGlobalValue(laps), 1);
        await teardownPage(tester);
      });

      testWidgets('in a note that has no id yet a per-note counter counts '
          'from its start, and the note holds it once it is created', (
        tester,
      ) async {
        noteBloc.holdCreates = true;
        final controller = await mount(tester, newNote: true);
        await open(
          tester,
          GeneratorConfig(
            beforeText: 'Lap {c1}',
            middle: GeneratorMiddle.none,
            count: 2,
            counters: [CounterBinding(counterId: laps)],
          ),
        );
        await leave(tester, SemanticsIds.generatorInsert);

        expect(controller.text, 'Lap 2\nLap 3');
        expect(
          noteBloc.dispatched.whereType<CreateOptimizedNote>(),
          hasLength(1),
        );

        noteBloc.emitCreated(created);
        await settle(tester);
        expect(held(laps, created.id), 3);
        expect(await stored(tester, laps, created.id), 3);
        await teardownPage(tester);
      });

      testWidgets('the button works again after an insert and after a '
          'cancel', (tester) async {
        final controller = await mount(tester);
        const config = GeneratorConfig(
          beforeText: 'row',
          middle: GeneratorMiddle.none,
          count: 1,
        );

        await open(tester, config);
        await leave(tester, SemanticsIds.generatorInsert);
        await open(tester, config);
        await leave(tester, SemanticsIds.generatorClose);
        expect(linesOf(controller).where((l) => l == 'row'), hasLength(1));

        await open(tester, config);
        await leave(tester, SemanticsIds.generatorInsert);
        expect(linesOf(controller).where((l) => l == 'row'), hasLength(2));
        await teardownPage(tester);
      });

      group('while its counters count', () {
        late _HeldCounterBloc holding;

        setUp(() async {
          holding = _HeldCounterBloc(counterService: counters)
            ..add(const LoadCounters());
          await pumpEventQueue();
        });

        tearDown(() => holding.close());

        GeneratorConfig counted() => GeneratorConfig(
          beforeText: 'Set {c1}',
          middle: GeneratorMiddle.none,
          count: 2,
          counters: [CounterBinding(counterId: sets)],
        );

        testWidgets('a count that throws writes nothing, and the button '
            'works again', (tester) async {
          final controller = await mount(tester, counterBloc: holding);
          await tester.runAsync(() => settings.setGeneratorConfig(counted()));
          Object? thrown;
          // Awaited here as the bar does not: an error it lets go ends the
          // test instead of reaching a matcher.
          final press = barOf(tester).onGenerator! as Future<void> Function();
          unawaited(press().catchError((Object e) => thrown = e));
          await sheetIn(tester);
          holding.beforeCount = Future.error(StateError('not counted'))
            ..ignore();
          await leave(tester, SemanticsIds.generatorInsert);
          expect(thrown, isStateError);
          expect(controller.text, content);

          holding.beforeCount = null;
          await open(tester, counted());
          await leave(tester, SemanticsIds.generatorInsert);
          expect(linesOf(controller).take(2), ['Set 1', 'Set 2']);
          await teardownPage(tester);
        });

        testWidgets('a page covered meanwhile gets neither the text nor the '
            'focus; what was counted stays counted', (tester) async {
          final controller = await mount(tester, counterBloc: holding);
          await open(tester, counted());
          final landed = Completer<void>();
          holding.beforeCount = landed.future;
          await leave(tester, SemanticsIds.generatorInsert);

          final navigator = Navigator.of(tester.element(editorFinder));
          unawaited(
            navigator.push(
              MaterialPageRoute<void>(builder: (_) => const Text('on top')),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          landed.complete();
          await settle(tester);

          expect(controller.text, content);
          expect(controller.canUndo, isFalse);
          expect(held(sets, ''), 2);
          expect(find.text('on top'), findsOneWidget);

          navigator.pop();
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 400));
          expect(controller.text, content);
          expect(editorOf(tester).focusNode.hasFocus, isFalse);
          await teardownPage(tester);
        });

        testWidgets('a page on its way out gets neither', (tester) async {
          final controller = await mount(tester, counterBloc: holding);
          controller.replaceSelection('mine ');
          await tester.pump();
          await open(tester, counted());
          final counting = Completer<void>();
          holding.beforeCount = counting.future;
          await leave(tester, SemanticsIds.generatorInsert);

          // The exit save is held, so the page is still on top.
          noteBloc.clearDispatched();
          final saved = Completer<void>();
          noteBloc.updateGate = saved;
          unawaited(Navigator.of(tester.element(editorFinder)).maybePop());
          await settleUntil(tester, () => noteBloc.updates.isNotEmpty);
          counting.complete();
          await settle(tester);

          expect(controller.text, 'mine $content');
          expect(editorOf(tester).focusNode.hasFocus, isFalse);
          expect(held(sets, ''), 2);
          noteBloc.updateGate = null;
          saved.complete();
          await settle(tester);
          await teardownPage(tester);
        });
      });
    });

    group('with the counters not loaded', () {
      late CounterBloc unloaded;

      setUp(() async {
        unloaded = CounterBloc(counterService: counters);
      });

      tearDown(() => unloaded.close());

      testWidgets('the counter button waits for a load in flight and opens '
          'the picker', (tester) async {
        final controller = await mount(tester, counterBloc: unloaded);

        barOf(tester).onCounter!();
        await settle(tester, rounds: 2);
        // The launch's load, or the one after a database switch.
        unloaded.add(const LoadCounters());
        // The bloc was built outside the test's fake zone: its handlers run
        // on real microtasks.
        await settle(tester, rounds: 4);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.text('Sets'));
        await settle(tester, rounds: 4);

        expect(controller.codeLines[0].text, '1first line');
        expect(find.text('Not counted — nothing inserted'), findsNothing);
        await teardownPage(tester);
      });

      testWidgets('the counter button says nothing was counted when the '
          'counters never load', (tester) async {
        final controller = await mount(tester, counterBloc: unloaded);

        barOf(tester).onCounter!();
        await settle(tester, rounds: 2);
        expect(find.text('Not counted — nothing inserted'), findsNothing);
        await tester.pump(const Duration(seconds: 2));
        await settle(tester, rounds: 4);

        expect(controller.codeLines[0].text, 'first line');
        expect(find.text('Not counted — nothing inserted'), findsOneWidget);
        await teardownPage(tester);
      });

      testWidgets('the counter button says the counters failed to load', (
        tester,
      ) async {
        // ignore: invalid_use_of_visible_for_testing_member
        unloaded.emit(const CounterError('counters unreadable'));
        final controller = await mount(tester, counterBloc: unloaded);

        barOf(tester).onCounter!();
        await settle(tester, rounds: 4);

        expect(controller.codeLines[0].text, 'first line');
        expect(find.text('Failed to load counters'), findsOneWidget);
        expect(find.text('Not counted — nothing inserted'), findsNothing);
        await teardownPage(tester);
      });

      testWidgets('a second tap during the wait opens no second picker', (
        tester,
      ) async {
        final controller = await mount(tester, counterBloc: unloaded);

        barOf(tester).onCounter!();
        barOf(tester).onCounter!();
        await settle(tester, rounds: 2);
        unloaded.add(const LoadCounters());
        await settle(tester, rounds: 4);
        await tester.pump(const Duration(milliseconds: 400));

        // Two pickers would draw two rows for the counter.
        expect(find.text('Sets', skipOffstage: false), findsOneWidget);
        await tester.tap(find.text('Sets'));
        await settle(tester, rounds: 4);
        await tester.pump(const Duration(milliseconds: 400));
        expect(controller.codeLines[0].text, '1first line');
        expect(find.text('Sets', skipOffstage: false), findsNothing);
        await teardownPage(tester);
      });

      testWidgets('a load that fails during the wait says so once and opens '
          'no picker', (tester) async {
        final controller = await mount(tester, counterBloc: unloaded);

        barOf(tester).onCounter!();
        barOf(tester).onCounter!();
        await settle(tester, rounds: 2);
        // ignore: invalid_use_of_visible_for_testing_member
        unloaded.emit(const CounterError('counters unreadable'));
        await settle(tester, rounds: 4);

        expect(controller.codeLines[0].text, 'first line');
        expect(find.text('Failed to load counters'), findsOneWidget);
        expect(find.text('Sets', skipOffstage: false), findsNothing);
        expect(find.text('Not counted — nothing inserted'), findsNothing);
        await teardownPage(tester);
      });
    });

    testWidgets('a quit right after a new note\'s first press finds the count '
        'on the note', (tester) async {
      await mount(tester, newNote: true);
      final landed = <String>[];
      final sub = noteBloc.stream.listen((state) {
        if (state is OptimizedNoteCreated) landed.add(state.metadata.id);
      });
      addTearDown(sub.cancel);

      barOf(tester).onShortcutPressed(naming('Set {c1} ', [laps]));
      for (
        var i = 0;
        i < 20 && noteBloc.dispatched.whereType<CreateOptimizedNote>().isEmpty;
        i++
      ) {
        await tester.pump();
      }
      expect(landed, isEmpty, reason: 'the quit comes before the create lands');

      // Read in the turn the quit is answered: the counters' own debounce
      // would write the row a moment later in an app that stays. The two
      // calls on the shared service run outside the test's fake zone, or
      // the queue they leave behind would never move for the next case.
      int? row;
      var answered = false;
      unawaited(
        flushBeforeAppExit(
              unsavedWork: unsavedWork,
              afterwards: [() => outside.run(counters.flush)],
            )
            .then(
              (_) => outside.run(
                () => db.counterDao.getValue(laps, landed.single),
              ),
            )
            .then((value) => row = value)
            .whenComplete(() => answered = true),
      );
      await settleUntil(tester, () => answered);

      expect(row, 2);
      await teardownPage(tester);
      await tester.runAsync(() => db.noteDao.hardDeleteNote(landed.single));
    });

    group('in a new note, before its create lands', () {
      setUp(() => noteBloc.holdCreates = true);

      testWidgets('a press writes start + step, and the note holds it once '
          'the create lands; the next press goes on from there', (
        tester,
      ) async {
        final controller = await mount(tester, newNote: true);
        final shortcut = naming('Set {c1} ', [laps]);

        await press(tester, shortcut);
        expect(controller.text, 'Set 2 ');
        expect(
          noteBloc.dispatched.whereType<CreateOptimizedNote>(),
          hasLength(1),
        );

        noteBloc.emitCreated(created);
        await settle(tester);
        expect(held(laps, created.id), 2);

        await press(tester, shortcut);
        expect(controller.text, 'Set 2 Set 3 ');
        expect(held(laps, created.id), 3);
        expect(await stored(tester, laps, created.id), 3);
        await teardownPage(tester);
      });

      testWidgets('two presses write start + step and start + 2·step', (
        tester,
      ) async {
        final controller = await mount(tester, newNote: true);
        final shortcut = naming('Set {c1} ', [laps]);

        await press(tester, shortcut);
        await press(tester, shortcut);
        expect(controller.text, 'Set 2 Set 3 ');

        noteBloc.emitCreated(created);
        await settle(tester);
        expect(held(laps, created.id), 3);

        await press(tester, shortcut);
        expect(controller.text, 'Set 2 Set 3 Set 4 ');
        expect(await stored(tester, laps, created.id), 4);
        await teardownPage(tester);
      });

      for (final pressFirst in [true, false]) {
        testWidgets('a press in the same turn as the create, '
            '${pressFirst ? 'before' : 'after'} it, neither skips nor '
            'repeats a number', (tester) async {
          final controller = await mount(tester, newNote: true);
          final shortcut = naming('Set {c1} ', [laps]);
          await press(tester, shortcut);

          if (pressFirst) {
            barOf(tester).onShortcutPressed(shortcut);
            noteBloc.emitCreated(created);
          } else {
            noteBloc.emitCreated(created);
            barOf(tester).onShortcutPressed(shortcut);
          }
          await settle(tester);

          expect(controller.text, 'Set 2 Set 3 ');
          expect(held(laps, created.id), 3);
          expect(await stored(tester, laps, created.id), 3);
          await teardownPage(tester);
        });
      }

      testWidgets('a note that is never created counts nothing', (
        tester,
      ) async {
        final controller = await mount(tester, newNote: true);

        await press(tester, naming('Set {c1} ', [laps]));
        expect(controller.text, 'Set 2 ');
        await teardownPage(tester);
        await tester.pump(const Duration(milliseconds: 350));

        final rows = await tester.runAsync(
          () => db.counterDao.getValuesForCounter(laps),
        );
        expect(rows, isEmpty);
        expect(counters.getGlobalValue(laps), 1);
      });
    });
  });
}

/// The real export service with only its last step stubbed: it still
/// encodes and writes the file, so the assertion is about what the editor
/// asked the bloc to export rather than about a mock's bookkeeping.
class _TestExportService extends ImportExportService {
  _TestExportService({
    required super.noteStorage,
    required super.folderStorage,
    required super.noteRepository,
  });

  final List<ExportResult> shared = <ExportResult>[];

  @override
  Future<bool> shareExport(ExportResult result, {Rect? anchor}) async {
    shared.add(result);
    await cleanupExport(result);
    return true;
  }
}

/// The real auto-save, recording what the page's coordinator asks of it:
/// `track` for a start of tracking, `force` for a forced write.
class _RecordingAutoSave extends AutoSaveService {
  _RecordingAutoSave({
    required super.onSave,
    required super.onChangeDetected,
    required this.tracked,
  });

  final List<String> tracked;

  @override
  void startTracking(
    String title,
    String content, {
    required String Function() contentProvider,
  }) {
    tracked.add('track');
    super.startTracking(title, content, contentProvider: contentProvider);
  }

  @override
  Future<void> forceSave({String? title, String? content}) {
    tracked.add('force');
    return super.forceSave(title: title, content: content);
  }
}

/// The way to a note's chart, recorded: which note it was asked for, and
/// what the save machinery had been asked by then.
class _RecordingChartDoor extends NoteChartDoor {
  _RecordingChartDoor(this.saves);

  final List<String> Function() saves;
  final List<({String noteId, String title})> opened = [];
  final List<List<String>> savesAtOpen = [];

  @override
  Future<void> open(
    BuildContext context, {
    required String noteId,
    required String title,
  }) async {
    opened.add((noteId: noteId, title: title));
    savesAtOpen.add(saves());
  }
}

/// A [NoteStorageService] whose wiki-link lookup always fails, for the case
/// about the tap handler's own `try`. Everything else is the real service
/// over the real database.
class _ThrowingStorage extends NoteStorageService {
  _ThrowingStorage({required super.repository});

  @override
  Future<NoteMetadata?> resolveNoteByTitle(
    String title, {
    String? preferFolderId,
    bool fromPartner = false,
  }) async {
    throw StateError('resolveNoteByTitle failed');
  }
}

/// A [NoteStorageService] whose stored rows all read as the partner's, for
/// the page that opened on a row the list still called mine; [answered]
/// counts the reads it gave.
class _PartnerRowStorage extends NoteStorageService {
  _PartnerRowStorage({required super.repository});

  int answered = 0;

  @override
  Future<NoteMetadata?> getNoteMetadata(String noteId) async {
    final row = await super.getNoteMetadata(noteId);
    answered++;
    return row?.copyWith(fromPartner: true);
  }
}

/// A [NoteStorageService] whose next [failCreates] creates throw, for the
/// conflict copy that fails once; whose creates wait for [createGate], for a
/// merge handler held mid-filing; and whose note reads wait for [loadGate]
/// and are counted in [loads], so a test can hold a remote-change handler at
/// the read it takes before it lists its filing. Everything else is the real
/// service.
class _FlakyStorage extends NoteStorageService {
  _FlakyStorage({required super.repository});

  int failCreates = 0;
  Completer<void>? createGate;
  Completer<void>? loadGate;
  int loads = 0;

  @override
  Future<LazyNote?> loadNoteWithContent(String noteId) async {
    loads++;
    final gate = loadGate;
    if (gate != null) await gate.future;
    return super.loadNoteWithContent(noteId);
  }

  @override
  Future<NoteMetadata> createNote({
    required String folderId,
    required String title,
    required String content,
    ItemLabel label = ItemLabel.none,
  }) async {
    final gate = createGate;
    if (gate != null) await gate.future;
    if (failCreates > 0) {
      failCreates--;
      throw StateError('createNote failed');
    }
    return super.createNote(
      folderId: folderId,
      title: title,
      content: content,
      label: label,
    );
  }
}

/// The real [CounterBloc], whose next [failNoteContexts] note-context
/// switches throw — a step of the keep-as-new filing that fails after its
/// create landed.
class _FlakyCounterBloc extends CounterBloc {
  _FlakyCounterBloc({required super.counterService});

  int failNoteContexts = 0;

  @override
  void add(CounterEvent event) {
    if (failNoteContexts > 0 &&
        event is SetNoteContext &&
        event.noteId != null) {
      failNoteContexts--;
      throw StateError('SetNoteContext failed');
    }
    super.add(event);
  }
}

/// The real [CounterBloc], whose counts wait for [beforeCount] — and throw
/// what it throws. The Generator's preview, which only reads, does not.
class _HeldCounterBloc extends CounterBloc {
  _HeldCounterBloc({required super.counterService});

  Future<void>? beforeCount;

  @override
  Future<int?> shortcutValue(
    String counterId,
    CounterOp op, {
    String? noteId,
    Map<String, int>? unfiled,
  }) async {
    if (op != CounterOp.keep) await beforeCount;
    return super.shortcutValue(counterId, op, noteId: noteId, unfiled: unfiled);
  }
}

/// The real [MarkdownBarBloc], keeping every event it was handed so a case
/// can count the page's dispatches.
class _RecordingBarBloc extends MarkdownBarBloc {
  _RecordingBarBloc({required super.barService});

  final events = <MarkdownBarEvent>[];

  @override
  void add(MarkdownBarEvent event) {
    events.add(event);
    super.add(event);
  }
}

/// The real [UnsavedWorkRegistry], counting who is registered: a page that
/// left without taking its flush back would answer it harmlessly, and only
/// the count shows it.
class _CountingRegistry extends UnsavedWorkRegistry {
  int held = 0;

  @override
  VoidCallback register(UnsavedWorkFlush flush) {
    held++;
    final leave = super.register(flush);
    return () {
      held--;
      leave();
    };
  }
}

/// A real [OptimizedNoteBloc] whose content load is inert, so the test owns
/// the moment the note's text reaches the page. Everything else — the state
/// classes, the listener wiring, the page's own handling — stays real.
class _TestNoteBloc extends OptimizedNoteBloc {
  _TestNoteBloc({required super.storageService});

  /// Every event the page dispatched, in order. The save cases assert on
  /// what the page *asked* for rather than on what the database ended up
  /// with, so they stay independent of whether the seeded note exists.
  final List<OptimizedNoteEvent> dispatched = <OptimizedNoteEvent>[];

  List<UpdateOptimizedNote> get updates =>
      dispatched.whereType<UpdateOptimizedNote>().toList();

  /// When set, an update reaches the real handler only once it completes:
  /// the page's write stays in flight until the test releases it.
  Completer<void>? updateGate;

  /// When set, the page's content load reaches the real handler, which
  /// reads the row and answers through the real state — for a case about
  /// the answer itself rather than the moment it lands.
  bool answerLoads = false;

  /// When set, the page's early create stays here rather than reaching the
  /// real handler, so a case says when it lands, and as which note
  /// ([emitCreated]).
  bool holdCreates = false;

  void clearDispatched() => dispatched.clear();

  @override
  void add(OptimizedNoteEvent event) {
    dispatched.add(event);
    if (event is LoadNoteContent && !answerLoads) return;
    if (event is CreateOptimizedNote && holdCreates) return;
    final gate = updateGate;
    if (gate != null && event is UpdateOptimizedNote) {
      gate.future.then((_) => super.add(event));
      return;
    }
    super.add(event);
  }

  void reset() {
    dispatched.clear();
    updateGate = null;
    answerLoads = false;
    holdCreates = false;
    emit(OptimizedNoteInitial());
  }

  /// The early create's answer, as the real handler gives it.
  void emitCreated(NoteMetadata metadata) =>
      emit(OptimizedNoteCreated(metadata: metadata));

  void emitContentLoaded(NoteMetadata metadata, String content) {
    emit(
      OptimizedNoteContentLoaded(
        note: LazyNote(
          metadata: metadata,
          content: content,
          isContentLoaded: true,
        ),
      ),
    );
  }
}
