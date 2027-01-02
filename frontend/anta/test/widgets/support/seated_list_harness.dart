import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/app_settings/app_settings_bloc.dart';
import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/bloc/optimized_folder/optimized_folder_bloc.dart';
import 'package:anta/bloc/optimized_note/optimized_note_bloc.dart';
import 'package:anta/bloc/sidebar_folders/sidebar_folders_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/settings_keys.dart';
import 'package:anta/database/daos/user_settings_dao.dart';
import 'package:anta/database/database.dart' as db;
import 'package:anta/database/database.dart' show AppDatabase;
import 'package:anta/models/content_item.dart';
import 'package:anta/models/export_format.dart';
import 'package:anta/models/folder.dart';
import 'package:anta/models/folder_change.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/movable_item.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/models/note_change.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/pages/all_notes_page.dart';
import 'package:anta/pages/optimized_folder_content_page.dart';
import 'package:anta/services/auth_service.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/folder_name_index.dart';
import 'package:anta/services/folder_search_service.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/mixed_reorder_service.dart';
import 'package:anta/services/move_history_service.dart';
import 'package:anta/services/move_history_store.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/recent_destinations_service.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/utils/position_plan.dart';
import 'package:anta/widgets/shell_search_field.dart';
import 'package:anta/widgets/toolbar_title.dart';

import 'shell_harness.dart';

/// The real folder page and note lists in the Mac's shell, over a
/// [NotesLibrary] in memory: no database is opened, so every answer comes on
/// the fake clock and a plain `pump` serves it.
///
/// The note editor is the real one too, for a row opens it, and stays empty:
/// what it reads past the storage services waits for a documents directory
/// that never answers.
class SeatedListHarness {
  /// Everything has the app's own place. Without [seatsNotes] a note lies over
  /// the window, as one does that a page over the window opened.
  SeatedListHarness({bool seatsNotes = true})
    : shell = ShellHarness(
        root: rootPage,
        places: {
          if (!seatsNotes) NavDestinationKind.note: (_) => PagePlace.root,
        },
      ) {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (_) => Completer<Object?>().future,
        );
    SharedPreferences.setMockInitialValues({});
    _settings.values
      ..clear()
      ..[SettingsKeys.confirmDelete] = 'true';
    SettingsService.forTesting(_settingsDatabase);

    GetIt.I
      ..registerSingleton<FolderStorageService>(library.folderStorage)
      ..registerSingleton<NoteStorageService>(library.noteStorage)
      ..registerSingleton<FolderSearchService>(_Search(library))
      ..registerSingleton<FolderNameIndex>(_Names())
      ..registerSingleton(RecentDestinationsService())
      ..registerSingleton<MixedReorderService>(library.reorders)
      ..registerSingleton<MoveHistoryService>(
        MoveHistoryService(store: InMemoryMoveHistoryStore()),
      )
      ..registerSingleton<AuthService>(NoOpAuthService())
      ..registerSingleton<UnsavedWorkRegistry>(UnsavedWorkRegistry())
      ..registerFactory(
        () => OptimizedFolderBloc(storageService: library.folderStorage),
      )
      ..registerFactory(
        () => OptimizedNoteBloc(storageService: library.noteStorage),
      )
      ..registerFactory(
        () => SidebarFoldersBloc(
          folders: library.folderStorage,
          notes: library.noteStorage,
        ),
      );
    addTearDown(GetIt.I.reset);
  }

  static const Widget rootPage = OptimizedFolderContentPage(title: 'ANTA');

  static final _SettingsDatabase _settingsDatabase = _SettingsDatabase();
  static _SettingsDao get _settings => _settingsDatabase.userSettingsDao;

  /// The stored settings, by `SettingsKeys` name.
  Map<String, String> get settings => _settings.values;

  final ShellHarness shell;
  final NotesLibrary library = NotesLibrary();

  ShellController get controller => shell.controller;

  /// The app's, for the layout that is on.
  static ThemeData themeOf(Brightness brightness) =>
      brightness == Brightness.dark ? AppTheme.dark() : AppTheme.light();

  static NavDestination folderPlace(String id) =>
      NavDestination.folder(folderId: id, title: id);

  static NavDestination notePlace(String id, {required String folderId}) =>
      NavDestination.note(noteId: id, folderId: folderId);

  /// Takes no theme but its [brightness]: one built before the Mac layout is
  /// on, as in the loop around a suite's cases, is the phone's.
  Future<void> pump(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    double textScale = 1,
    Brightness brightness = Brightness.light,
    ValueListenable<double>? leadingInset,
  }) async {
    await shell.pump(
      tester,
      surface: surface,
      locale: locale,
      leadingInset: leadingInset,
      builder: (context, child) => underBlocs(
        MediaQuery(
          data: MediaQuery.of(
            context,
          ).copyWith(textScaler: TextScaler.linear(textScale)),
          child: Theme(data: themeOf(brightness), child: child!),
        ),
      ),
    );
    await settle(tester);
  }

  /// [child] under the app's own blocs, which are above its navigator: a page
  /// over the window reads these, a seated one its own. For a suite that
  /// mounts [shell] itself, as a golden does.
  Widget underBlocs(Widget child) => MultiBlocProvider(
    providers: [
      BlocProvider(create: (_) => AppSettingsBloc()),
      BlocProvider(create: (_) => GetIt.I<OptimizedFolderBloc>()),
      BlocProvider(create: (_) => GetIt.I<OptimizedNoteBloc>()),
      BlocProvider<ImportExportBloc>(
        create: (_) => ImportExportBloc(service: _Imports(library)),
      ),
      BlocProvider<MarkdownBarBloc>(create: (_) => _QuietBar()),
      BlocProvider<CounterBloc>(create: (_) => _QuietCounters()),
    ],
    child: child,
  );

  /// Every read answers in microtasks, so a few frames past the longest
  /// debounce show what came of them. Not `pumpAndSettle`: a page that never
  /// loads would spin its indicator until that gives up.
  static Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  /// The window's search field, which is there while a notes list is.
  static final Finder searchField = find.descendant(
    of: find.byType(ShellSearchField),
    matching: find.byType(EditableText),
  );

  /// Clicks the window's search field and types [query] into it in place of
  /// what is there.
  static Future<void> search(WidgetTester tester, String query) async {
    await tester.tap(searchField, kind: PointerDeviceKind.mouse);
    await tester.enterText(searchField, query);
    await settle(tester);
  }

  static bool searchHasKeys(WidgetTester tester) =>
      tester.widget<EditableText>(searchField).focusNode.hasPrimaryFocus;

  /// Opens the menu of [row] at its centre, by the mouse's second button.
  static Future<void> openRowMenu(WidgetTester tester, Finder row) async {
    await tester.tap(
      row,
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await settle(tester);
  }

  /// Clicks [row] with [key] held, as a person picks it.
  static Future<void> clickWith(
    WidgetTester tester,
    LogicalKeyboardKey key,
    Finder row,
  ) async {
    await tester.sendKeyDownEvent(key);
    await tester.tap(row, kind: PointerDeviceKind.mouse);
    await tester.sendKeyUpEvent(key);
    await settle(tester);
  }

  /// How many rows the toolbar of the shown list says are picked, null while
  /// it says something else. In English.
  static int? pickedCount(WidgetTester tester) {
    final titles = find.byType(ToolbarTitle).evaluate();
    if (titles.isEmpty) return null;
    final said = RegExp(
      r'^(\d+) selected$',
    ).firstMatch((titles.first.widget as ToolbarTitle).subtitle);
    return said == null ? null : int.parse(said.group(1)!);
  }

  /// Starts a selection with [row], or adds it to the one there is.
  static Future<void> selectRow(WidgetTester tester, Finder row) async {
    await openRowMenu(tester, row);
    await tester.tap(
      find.bySemanticsIdentifier(SemanticsIds.rowActionSelect),
      kind: PointerDeviceKind.mouse,
    );
    await settle(tester);
  }

  Future<Element> openRoot(WidgetTester tester) async {
    controller.showRoot();
    await settle(tester);
    return tester.element(find.byWidget(rootPage, skipOffstage: false));
  }

  /// Seats the folder as a section, as one of the sidebar's two levels is.
  Future<Element> openFolder(WidgetTester tester, String id) =>
      _open(tester, folderPlace(id), folderPage(id));

  Future<Element> openAllNotes(WidgetTester tester) =>
      _open(tester, allNotesPlace, const AllNotesPage());

  Future<Element> openRecent(WidgetTester tester) =>
      _open(tester, recentPlace, const AllNotesPage(mode: AllNotesMode.recent));

  /// Seats [page] as the section [place] and answers its element, which finds
  /// it again under another page.
  Future<Element> _open(
    WidgetTester tester,
    NavDestination place,
    Widget page,
  ) async {
    unawaited(shell.open(place, page: page));
    await settle(tester);
    return tester.element(find.byWidget(page, skipOffstage: false));
  }

  OptimizedFolderContentPage folderPage(String id) =>
      OptimizedFolderContentPage(
        folderId: id,
        title: library.folders[id]!.name,
      );
}

/// The folders and notes a suite's pages show, with every read of a list kept
/// in the order it was asked for.
class NotesLibrary {
  NotesLibrary() {
    addFolder('training', 'Training');
    addFolder('money', 'Money');
    addFolder('winter', 'Winter block', parentId: 'training');
    addFolder('week', 'Week 1', parentId: 'winter');
    // Two pages of twenty and a rest, so a list has more to load twice.
    for (var i = 1; i <= 45; i++) {
      addNote('s$i', 'Session $i', folderId: 'training');
    }
    addNote('d1', 'Deload', folderId: 'week');
    addNote('w1', 'Warm-up', folderId: 'winter');
    addNote('m1', 'January', folderId: 'money');
  }

  static final DateTime _start = DateTime.utc(2026, 1, 1);

  final Map<String, Folder> folders = {};
  final Map<String, NoteMetadata> notes = {};

  /// The parent of each folder list read and its order, and the folder of each
  /// note list, with the page asked for, its size and its order.
  final List<String?> folderReads = [];
  final List<FoldersSortOrder> folderSorts = [];
  final List<({String? folderId, int page, int pageSize, NotesSortOrder sort})>
  noteReads = [];

  /// What the actions of a row wrote or sent, each as its name and what it was
  /// about.
  final List<String> acts = [];

  /// Holds an import or an export back until it is completed, which with an
  /// error has it fail.
  Completer<void>? transferGate;

  /// Hold back what lies above a folder, by its id, and the folder itself,
  /// until completed; the answer is of when it was asked for.
  final Map<String, Completer<void>> ancestorGates = {};
  final Map<String, Completer<void>> folderGates = {};

  /// Holds back every page of notes past the first until it is completed,
  /// which with an error has the read fail; so does [failsNextPages], at once.
  Completer<void>? nextPageGate;
  bool failsNextPages = false;

  /// Hold back every read of notes, and of what folders lie in one, that is
  /// asked for while they are set, until completed; with an error the read
  /// fails.
  Completer<void>? notesGate;
  Completer<void>? subfoldersGate;

  /// The folders whose notes were read whole, and what holds that read back:
  /// with an error it fails.
  final List<String> wholeReads = [];
  Completer<void>? wholeReadGate;

  /// Holds back the deletion of several notes until it is completed.
  Completer<void>? deleteGate;

  /// The rows that a move of several leaves where they are, for the folder
  /// they are moved to has one of the name.
  final Set<String> nameTaken = {};

  /// The reads of all folders, which are the sidebar's, and what holds one
  /// back that is asked for while it is set, until it is completed: with an
  /// error the read fails. The answer is of when it was asked for.
  int sidebarReads = 0;
  Completer<void>? sidebarGate;

  /// Whether the partner shares anything here. Root's folders of theirs are
  /// then read apart from the person's own, and wait for [partnerGate].
  bool holdsShared = false;
  Completer<void>? partnerGate;

  /// Whether that is held in memory: a write lets it go until the next load,
  /// and nothing seems shared meanwhile.
  bool censusKnown = true;

  /// The whole text of a note, by its id, where it is not its preview: a
  /// search finds it by that, and a quick one does not hand it over.
  final Map<String, String> texts = {};

  /// What was searched for, each as its pass and the query.
  final List<String> searches = [];

  /// The notes that were read by themselves, as a hit is for what it shows,
  /// and those whose text was.
  final List<String> singleReads = [];
  final List<String> textReads = [];

  /// The notes that neither of these can read, and what holds back the text of
  /// one, by its id, until it is completed.
  final Set<String> unreadableNotes = {};
  final Map<String, Completer<void>> textGates = {};

  /// Holds back every search that is asked for while it is set, until it is
  /// completed; the answer is of when it was asked for.
  Completer<void>? searchGate;

  /// Whether a search that is asked for now comes to nothing.
  bool failsSearches = false;

  /// While it is set the index of the texts is behind, and it is there once
  /// this is completed.
  Completer<void>? indexGate;

  /// The folders whose own row cannot be read.
  final Set<String> unreadable = {};

  late final FakeFolderStorage folderStorage = FakeFolderStorage._(this);
  late final FakeNoteStorage noteStorage = FakeNoteStorage._(this);
  late final RecordingReorders reorders = RecordingReorders._(this);

  void forgetReads() {
    folderReads.clear();
    noteReads.clear();
  }

  Folder addFolder(
    String id,
    String name, {
    String? parentId,
    bool fromPartner = false,
  }) => folders[id] = Folder(
    id: id,
    name: name,
    parentId: parentId,
    createdAt: _start,
    fromPartner: fromPartner,
  );

  /// Each note is a minute newer than the one before it, so the last one
  /// added stands first.
  NoteMetadata addNote(
    String id,
    String title, {
    required String folderId,
    bool fromPartner = false,
  }) {
    final at = _start.add(Duration(minutes: notes.length));
    return notes[id] = NoteMetadata(
      id: id,
      folderId: folderId,
      title: title,
      preview: 'squat, bench, row',
      contentLength: 17,
      chunkCount: 1,
      isCompressed: false,
      createdAt: at,
      updatedAt: at,
      fromPartner: fromPartner,
    );
  }

  /// Takes the partner's folder [id] away as the shared reader does, which
  /// removes the row and then says so.
  void partnerTakesBack(String id) {
    final folder = folders.remove(id)!;
    folderStorage._changes.add(
      FolderChange(
        type: FolderChangeType.deleted,
        folderId: id,
        parentId: folder.parentId,
        remote: true,
      ),
    );
  }

  /// A new name for the folder [id], by default another device's.
  void renameFolder(String id, String name, {bool remote = true}) =>
      _changeFolder(folders[id]!.copyWith(name: name), remote: remote);

  /// Another device's drag of the folder [id] to where [position] puts it.
  void placeFolder(String id, int position) =>
      _changeFolder(folders[id]!.copyWith(position: position), remote: true);

  void _changeFolder(Folder folder, {required bool remote}) {
    final id = folder.id;
    folders[id] = folder;
    folderStorage._changes.add(
      FolderChange(
        type: FolderChangeType.updated,
        folderId: id,
        parentId: folder.parentId,
        folder: db.Folder(
          id: id,
          name: folder.name,
          parentId: folder.parentId,
          position: folder.position,
          label: 0,
          createdAt: folder.createdAt,
          updatedAt: folder.createdAt,
          hlcTimestamp: '',
          deviceId: remote ? 'other' : 'this',
          version: 2,
          isDeleted: false,
        ),
        remote: remote,
      ),
    );
  }

  /// A move of the folder [id] into another, or to the top where [to] is null;
  /// by default another device's.
  void moveFolder(String id, {required String? to, bool remote = true}) {
    final folder = folders[id]!;
    folders[id] = Folder(
      id: id,
      name: folder.name,
      parentId: to,
      createdAt: folder.createdAt,
      noteSortOrder: folder.noteSortOrder,
      subfolderSortOrder: folder.subfolderSortOrder,
      position: folder.position,
      label: folder.label,
      fromPartner: folder.fromPartner,
      share: folder.share,
    );
    folderStorage._changes.add(
      FolderChange(
        type: FolderChangeType.moved,
        folderId: id,
        parentId: to,
        sourceParentId: folder.parentId,
        remote: remote,
      ),
    );
  }

  final _shareFacts = StreamController<void>.broadcast();

  /// Says that something about sharing changed, which every open folder page
  /// answers by a load, covered or not.
  void shareFactsMoved() => _shareFacts.add(null);

  DateTime _lastSave = _start.add(const Duration(days: 30));

  /// A save of the note [id] here, which makes it the newest there is.
  void saveNote(
    String id, {
    String? title,
    String? preview,
    ItemLabel? label,
  }) {
    _lastSave = _lastSave.add(const Duration(minutes: 1));
    _announce(
      NoteChangeType.updated,
      notes[id] = notes[id]!.copyWith(
        title: title,
        preview: preview,
        label: label,
        updatedAt: _lastSave,
      ),
      remote: false,
    );
  }

  /// Another device's edit of the note [id], as a merge announces it.
  void retitle(String id, String title) => _announce(
    NoteChangeType.updated,
    notes[id] = notes[id]!.copyWith(title: title),
  );

  /// Has the folder [id] show its rows in the order made by hand, which is the
  /// one they stand in now, each row [step] on from the one before it. The
  /// group that is left out keeps its sort.
  void sortByHand(
    String id, {
    int step = 1024,
    bool foldersToo = true,
    bool notesToo = true,
  }) {
    final isUp = step > 0;
    folders[id] = folders[id]!.copyWith(
      noteSortOrder: !notesToo
          ? null
          : (isUp ? NotesSortOrder.positionAsc : NotesSortOrder.positionDesc)
                .name,
      subfolderSortOrder: !foldersToo
          ? null
          : (isUp
                    ? FoldersSortOrder.positionAsc
                    : FoldersSortOrder.positionDesc)
                .name,
    );
    final inIt = [
      for (final folder in folders.values)
        if (folder.parentId == id) folder,
    ]..sort((a, b) => a.name.compareTo(b.name));
    for (final (index, folder) in inIt.indexed) {
      folders[folder.id] = folder.copyWith(position: index * step);
    }
    final newest = [
      for (final note in notes.values)
        if (note.folderId == id) note,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    for (final (index, note) in newest.indexed) {
      notes[note.id] = note.copyWith(position: index * step);
    }
  }

  /// Another device's drag of the note [id] to where [position] puts it.
  void placeNote(String id, int position) => _announce(
    NoteChangeType.updated,
    notes[id] = notes[id]!.copyWith(position: position),
  );

  /// Moves the note [id] to another folder, by default another device's act.
  void moveNote(String id, {required String to, bool remote = true}) {
    final from = notes[id]!.folderId;
    _announce(
      NoteChangeType.moved,
      notes[id] = notes[id]!.copyWith(folderId: to),
      from: from,
      remote: remote,
    );
  }

  /// Another device's deletion of the note [id].
  void removeNote(String id, {bool remote = true}) =>
      _announce(NoteChangeType.deleted, notes.remove(id)!, remote: remote);

  /// As the repository tells of it: with the row, which only a delete has none
  /// of.
  void _announce(
    NoteChangeType type,
    NoteMetadata note, {
    String? from,
    bool remote = true,
  }) => noteStorage._changes.add(
    NoteChange(
      type: type,
      noteId: note.id,
      folderId: note.folderId,
      sourceFolderId: from,
      note: type == NoteChangeType.deleted
          ? null
          : db.Note(
              id: note.id,
              folderId: note.folderId,
              title: note.title,
              preview: note.preview,
              contentLength: note.contentLength,
              chunkCount: note.chunkCount,
              isCompressed: note.isCompressed,
              position: note.position,
              label: 0,
              createdAt: note.createdAt,
              updatedAt: note.updatedAt,
              hlcTimestamp: '',
              deviceId: remote ? 'other' : 'this',
              version: 2,
              isDeleted: false,
            ),
      remote: remote,
    ),
  );
}

/// [FolderStorageService] over a [NotesLibrary]; a member the browser does not
/// use throws.
class FakeFolderStorage extends Fake implements FolderStorageService {
  FakeFolderStorage._(this._library);

  final NotesLibrary _library;
  final _changes = StreamController<FolderChange>.broadcast();

  @override
  Stream<FolderChange> get changes => _changes.stream;

  @override
  Stream<void> get shareFactsChanged => _library._shareFacts.stream;

  @override
  Future<List<Folder>> loadAllFolders() async {
    _library.sidebarReads++;
    final folders = [..._library.folders.values];
    if (_library.sidebarGate case final gate?) await gate.future;
    return folders;
  }

  @override
  bool get holdsShared => censusKnown && _library.holdsShared;

  @override
  Future<List<Folder>> loadPartnerTopFolders() async {
    if (_library.partnerGate case final gate?) await gate.future;
    return [
      for (final folder in _library.folders.values)
        if (folder.fromPartner && folder.parentId == null) folder,
    ];
  }

  @override
  bool get holdsPair => false;

  @override
  bool get censusKnown => _library.censusKnown;

  @override
  Future<bool> holdsSharedRead() async => true;

  @override
  bool? knownFromPartner(String id) => _library.folders[id]?.fromPartner;

  @override
  Future<void> initialize() async {}

  @override
  void invalidateCache() {}

  @override
  Future<PaginatedFolders> loadFoldersPaginated({
    String? parentId,
    int page = 1,
    int pageSize = FolderStorageService.defaultPageSize,
    FoldersSortOrder sortOrder = FoldersSortOrder.nameAsc,
  }) async {
    _library.folderReads.add(parentId);
    _library.folderSorts.add(sortOrder);
    if (_library.subfoldersGate case final gate?) await gate.future;
    final all = [
      for (final folder in _library.folders.values)
        if (folder.parentId == parentId)
          if (!holdsShared || parentId != null || !folder.fromPartner) folder,
    ]..sort((a, b) => a.name.compareTo(b.name));
    switch (sortOrder) {
      case FoldersSortOrder.nameDesc:
        all.setAll(0, all.reversed.toList());
      case FoldersSortOrder.positionAsc:
        all.sort((a, b) => _byPosition(a.id, a.position, b.id, b.position));
      case FoldersSortOrder.positionDesc:
        all.sort((a, b) => _byPosition(a.id, -a.position, b.id, -b.position));
      default:
        break;
    }
    return PaginatedFolders(
      folders: all,
      currentPage: 1,
      totalPages: 1,
      totalCount: all.length,
      hasMore: false,
    );
  }

  @override
  Future<Folder?> getFolderById(
    String folderId, {
    bool includeDeleted = true,
    bool forceRefresh = false,
  }) async {
    if (_library.unreadable.contains(folderId)) {
      throw StateError('$folderId is not read');
    }
    final folder = _library.folders[folderId];
    if (_library.folderGates[folderId] case final gate?) await gate.future;
    return folder;
  }

  @override
  Future<List<Folder>> getAncestors(
    String folderId, {
    bool stopAtDeleted = false,
  }) async {
    final chain = <Folder>[];
    var parentId = _library.folders[folderId]?.parentId;
    while (parentId != null) {
      final parent = _library.folders[parentId];
      if (parent == null) break;
      chain.insert(0, parent);
      parentId = parent.parentId;
    }
    if (_library.ancestorGates[folderId] case final gate?) await gate.future;
    return chain;
  }

  @override
  Future<Map<String, List<String>>> folderPathSegments(
    Iterable<String> folderIds,
  ) async => {
    for (final id in folderIds)
      if (_library.folders[id] case final folder?)
        id: [
          for (final above in await getAncestors(id)) above.name,
          folder.name,
        ],
  };

  @override
  Future<Set<String>> subtreeIds(String folderId) async => {
    folderId,
    for (final folder in _library.folders.values)
      if (folder.parentId == folderId) ...await subtreeIds(folder.id),
  };

  @override
  Future<Map<String, int>> getNoteCountsWithDescendants(
    List<String> folderIds,
  ) async => {
    for (final id in folderIds) id: await getNoteCountForDeletion(id),
  };

  @override
  Future<int> getNoteCountForDeletion(String folderId) async {
    final ids = await subtreeIds(folderId);
    return _library.notes.values
        .where((note) => ids.contains(note.folderId))
        .length;
  }

  @override
  Future<bool> folderNameExistsInParent({
    required String? parentId,
    required String name,
    String? excludeId,
  }) async => false;

  @override
  Future<Folder> createFolder({
    required String name,
    String? parentId,
    ItemLabel label = ItemLabel.none,
  }) async {
    final folder = _library.addFolder(name, name, parentId: parentId);
    _changes.add(
      FolderChange(
        type: FolderChangeType.created,
        folderId: name,
        parentId: parentId,
      ),
    );
    return folder;
  }

  @override
  Future<Folder?> updateFolder({
    required String folderId,
    String? name,
    String? parentId,
  }) async {
    _library
      ..acts.add('rename $folderId $name')
      ..renameFolder(folderId, name!, remote: false);
    return _library.folders[folderId];
  }

  @override
  Future<Folder?> setFolderLabel(String folderId, ItemLabel label) async {
    _library
      ..acts.add('label $folderId ${label.name}')
      .._changeFolder(
        _library.folders[folderId]!.copyWith(label: label),
        remote: false,
      );
    return _library.folders[folderId];
  }

  @override
  Future<int> setLabelForFolders(
    List<String> folderIds,
    ItemLabel label,
  ) async {
    for (final id in folderIds) {
      await setFolderLabel(id, label);
    }
    return folderIds.length;
  }

  @override
  Future<List<Folder>> loadAllFoldersForParent(String? parentId) async => [
    for (final folder in _library.folders.values)
      if (folder.parentId == parentId) folder,
  ];

  @override
  Future<String> nearestLiveFolderId(String folderId) async => folderId;

  @override
  Future<List<String>> getDescendantIds(String folderId) async => [
    ...(await subtreeIds(folderId)).where((id) => id != folderId),
  ];

  @override
  Future<Folder?> moveFolder({
    required String folderId,
    required String? targetParentId,
  }) async {
    _library
      ..acts.add('move $folderId $targetParentId')
      ..moveFolder(folderId, to: targetParentId, remote: false);
    return _library.folders[folderId];
  }

  @override
  Future<BulkMoveResult> moveFolders({
    required List<String> folderIds,
    required String? targetParentId,
  }) async {
    final taken = folderIds.where(_library.nameTaken.contains).toSet();
    final moved = {
      for (final id in folderIds)
        if (!taken.contains(id)) id: _library.folders[id]!.parentId,
    };
    for (final id in moved.keys) {
      _library
        ..acts.add('move $id $targetParentId')
        ..moveFolder(id, to: targetParentId, remote: false);
    }
    return BulkMoveResult(moved: moved, duplicates: taken);
  }

  @override
  Future<void> deleteFolders(List<String> folderIds) async {
    for (final id in folderIds) {
      await deleteFolder(id);
    }
  }

  @override
  Future<void> deleteFolder(String folderId) async {
    _library.acts.add('delete $folderId');
    // As the real one does: what lies in it goes too, and of the folders it
    // alone is told of, of the notes each.
    final inIt = await subtreeIds(folderId);
    final folder = _library.folders[folderId]!;
    final notes = [
      for (final note in _library.notes.values)
        if (inIt.contains(note.folderId)) note,
    ];
    _library.folders.removeWhere((id, _) => inIt.contains(id));
    for (final note in notes) {
      _library.notes.remove(note.id);
    }
    _changes.add(
      FolderChange(
        type: FolderChangeType.deleted,
        folderId: folderId,
        parentId: folder.parentId,
      ),
    );
    for (final note in notes) {
      _library.noteStorage._changes.add(
        NoteChange(
          type: NoteChangeType.deleted,
          noteId: note.id,
          folderId: note.folderId,
        ),
      );
    }
  }

  @override
  Future<Folder?> updateFolderSortPreferences({
    required String folderId,
    String? noteSortOrder,
    String? subfolderSortOrder,
    bool clearNoteSortOrder = false,
    bool clearSubfolderSortOrder = false,
  }) async => _library.folders[folderId] = _library.folders[folderId]!.copyWith(
    noteSortOrder: noteSortOrder,
    subfolderSortOrder: subfolderSortOrder,
  );
}

/// [FakeFolderStorage], of notes.
class FakeNoteStorage extends Fake implements NoteStorageService {
  FakeNoteStorage._(this._library);

  final NotesLibrary _library;
  final _changes = StreamController<NoteChange>.broadcast();

  @override
  Stream<NoteChange> get changes => _changes.stream;

  @override
  Stream<void> get shareFactsChanged => _library._shareFacts.stream;

  @override
  Future<void> initialize() async {}

  @override
  void preloadContent(List<String> noteIds) {}

  @override
  Future<List<ItemLabel>> labelsInUse({Set<String>? folderIds}) async =>
      ItemLabel.inPaletteOrder({
        for (final note in _library.notes.values)
          if (note.label != ItemLabel.none)
            if (folderIds?.contains(note.folderId) ?? true) note.label,
      });

  @override
  Future<PaginatedNotes> loadNotesPaginated({
    String? folderId,
    int page = 1,
    int pageSize = NoteStorageService.defaultPageSize,
    NotesSortOrder sortOrder = NotesSortOrder.updatedDesc,
    bool ownOnly = false,
  }) async {
    _library.noteReads.add((
      folderId: folderId,
      page: page,
      pageSize: pageSize,
      sort: sortOrder,
    ));
    if (_library.notesGate case final gate?) await gate.future;
    if (page > 1) {
      if (_library.failsNextPages) throw StateError('page $page is not read');
      if (_library.nextPageGate case final gate?) await gate.future;
    }
    final all = [
      for (final note in _library.notes.values)
        if (folderId == null || note.folderId == folderId) note,
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    switch (sortOrder) {
      case NotesSortOrder.updatedAsc:
        all.setAll(0, all.reversed.toList());
      case NotesSortOrder.titleAsc:
        all.sort((a, b) => a.title.compareTo(b.title));
      case NotesSortOrder.positionAsc:
        all.sort((a, b) => _byPosition(a.id, a.position, b.id, b.position));
      case NotesSortOrder.positionDesc:
        all.sort((a, b) => _byPosition(a.id, -a.position, b.id, -b.position));
      default:
        break;
    }
    final totalPages = (all.length / pageSize).ceil().clamp(1, 1 << 30);
    return PaginatedNotes(
      notes: all.skip((page - 1) * pageSize).take(pageSize).toList(),
      currentPage: page,
      totalPages: totalPages,
      totalCount: all.length,
      hasMore: page < totalPages,
    );
  }

  @override
  Future<List<NoteMetadata>> loadAllMetadataForFolder(String folderId) async {
    _library.wholeReads.add(folderId);
    final all = [
      for (final note in _library.notes.values)
        if (note.folderId == folderId) note,
    ];
    if (_library.wholeReadGate case final gate?) await gate.future;
    return all;
  }

  @override
  Future<int> getNoteCount(String? folderId) async => _library.notes.length;

  @override
  Future<NoteMetadata?> getNoteMetadata(String noteId) async {
    _library.singleReads.add(noteId);
    if (_library.unreadableNotes.contains(noteId)) throw StateError(noteId);
    return _library.notes[noteId];
  }

  @override
  Future<String> loadNoteContent(String noteId) async {
    _library.textReads.add(noteId);
    if (_library.textGates[noteId] case final gate?) await gate.future;
    if (_library.unreadableNotes.contains(noteId)) throw StateError(noteId);
    return _library.texts[noteId] ?? _library.notes[noteId]!.preview;
  }

  @override
  Future<LazyNote?> loadNoteWithContent(String noteId) async => LazyNote(
    metadata: _library.notes[noteId]!,
    content: 'squat, bench, row',
    isContentLoaded: true,
  );

  @override
  Future<bool> noteTitleExistsInFolder({
    required String folderId,
    required String title,
    String? excludeId,
  }) async => false;

  @override
  Future<NoteMetadata> createNote({
    required String folderId,
    required String title,
    required String content,
    ItemLabel label = ItemLabel.none,
  }) async {
    final note = _library.addNote(title, title, folderId: folderId);
    _library._announce(NoteChangeType.created, note, remote: false);
    return note;
  }

  @override
  Future<NoteMetadata?> updateNote({
    required String noteId,
    String? title,
    String? content,
    NoteMetadata? current,
    String? onlyOver,
  }) async {
    if (!_library.notes.containsKey(noteId)) return null;
    _library
      ..acts.add('rename $noteId $title')
      ..saveNote(noteId, title: title);
    return _library.notes[noteId];
  }

  @override
  Future<NoteMetadata?> setNoteLabel(String noteId, ItemLabel label) async {
    _library
      ..acts.add('label $noteId ${label.name}')
      ..saveNote(noteId, label: label);
    return _library.notes[noteId];
  }

  @override
  Future<int> setLabelForNotes(List<String> noteIds, ItemLabel label) async {
    for (final id in noteIds) {
      await setNoteLabel(id, label);
    }
    return noteIds.length;
  }

  @override
  Future<BulkMoveResult> moveNotes({
    required List<String> noteIds,
    required String targetFolderId,
  }) async {
    final taken = noteIds.where(_library.nameTaken.contains).toSet();
    final moved = {
      for (final id in noteIds)
        if (!taken.contains(id)) id: _library.notes[id]!.folderId,
    };
    for (final id in moved.keys) {
      _library
        ..acts.add('move $id $targetFolderId')
        ..moveNote(id, to: targetFolderId, remote: false);
    }
    return BulkMoveResult(moved: moved, duplicates: taken);
  }

  /// Answers as for a note that was taken back, so that no editor opens.
  @override
  Future<NoteMetadata?> copyToMine(String noteId, String targetFolderId) async {
    _library.acts.add('copy $noteId $targetFolderId');
    return null;
  }

  @override
  Future<void> deleteNotes(List<String> noteIds) async {
    if (_library.deleteGate case final gate?) await gate.future;
    for (final id in noteIds) {
      await deleteNote(id);
    }
  }

  @override
  Future<void> deleteNote(String noteId) async => _library
    ..acts.add('delete $noteId')
    ..removeNote(noteId, remote: false);

  @override
  void dispose() {}
}

/// The order made by hand, as the tables are read in it: rows at one position
/// stand by their ids.
int _byPosition(String a, int aPosition, String b, int bPosition) =>
    aPosition == bPosition ? a.compareTo(b) : aPosition.compareTo(bPosition);

/// Plans a drag as the real one does, over the positions the library holds,
/// and keeps the orders it was given and the rows it moved for each.
class RecordingReorders extends Fake implements MixedReorderService {
  RecordingReorders._(this._library);

  final NotesLibrary _library;
  final List<List<String>> written = [];

  /// The rows that got another position, which is what a drag stores and what
  /// the other devices are told of.
  final List<Set<String>> moved = [];

  /// Holds the writes back until it is completed.
  Completer<void>? gate;

  @override
  Future<void> reorderMixed({
    required String? parentId,
    required List<ContentItem> items,
    required bool foldersDescending,
    required bool notesDescending,
    Set<MovableItemKind> windowAtTop = const {},
  }) async {
    if (gate case final gate?) await gate.future;
    written.add([for (final item in items) item.id]);
    final folders = _plan(
      {
        for (final folder in _library.folders.values)
          if (folder.parentId == parentId && !folder.fromPartner)
            folder.id: folder.position,
      },
      dragged: [
        for (final item in items)
          if (item is FolderItem) item.id,
      ],
      isDescending: foldersDescending,
      isOnTop: windowAtTop.contains(MovableItemKind.folder),
    );
    final notes = _plan(
      {
        for (final note in _library.notes.values)
          if (note.folderId == parentId && !note.fromPartner)
            note.id: note.position,
      },
      dragged: [
        for (final item in items)
          if (item is NoteItem) item.id,
      ],
      isDescending: notesDescending,
      isOnTop: windowAtTop.contains(MovableItemKind.note),
    );
    moved.add({...folders.keys, ...notes.keys});
    folders.forEach(
      (id, position) => _library.folders[id] = _library.folders[id]!.copyWith(
        position: position,
      ),
    );
    notes.forEach(
      (id, position) =>
          _library.notes[id] = _library.notes[id]!.copyWith(position: position),
    );
  }

  /// The new positions of the rows that need one, in a group that is [stored].
  static Map<String, int> _plan(
    Map<String, int> stored, {
    required List<String> dragged,
    required bool isDescending,
    required bool isOnTop,
  }) {
    if (dragged.isEmpty) return const {};
    final sign = isDescending ? -1 : 1;
    final current =
        [
          for (final MapEntry(key: id, value: position) in stored.entries)
            (id: id, position: position),
        ]..sort(
          (a, b) =>
              _byPosition(a.id, sign * a.position, b.id, sign * b.position),
        );
    return planGappedPositions(
      current: current,
      order: spliceLoadedOrder(
        displayOrder: [for (final row in current) row.id],
        loadedOrder: dragged,
        windowAtTop: isOnTop,
      ),
      descending: isDescending,
    );
  }
}

/// Finds notes by the service's own rules for a word and for a tag, those with
/// it in their title first and no more than it is asked for. As there, a quick
/// hit has only its title and its preview to show where, though it was found
/// in its whole text unless the index is behind.
class _Search extends Fake implements FolderSearchService {
  _Search(this._library);

  final NotesLibrary _library;

  @override
  Future<void> catchUpIndex() async {}

  @override
  Future<void> whenIndexed() async => _library.indexGate?.future;

  @override
  Future<({List<SearchResult> results, bool incomplete})>
  quickSearchWithCoverage(
    String query, {
    Set<String>? folderIds,
    Set<ItemLabel> labels = const {},
    int limit = FolderSearchService.quickHitLimit,
    bool caseSensitive = false,
  }) {
    final quick = QuickQuery.parse(query);
    final isBehind = _library.indexGate != null;
    return _find(
      'quick',
      query,
      folderIds,
      labels,
      limit,
      isHit: (note) =>
          quick.holds(note.title, isBehind ? note.preview : _textOf(note)),
      shown: (note) => note.preview,
    );
  }

  @override
  Future<({List<SearchResult> results, bool incomplete})> searchWithCoverage(
    String query, {
    SearchFilter? filter,
    int limit = FolderSearchService.fullHitLimit,
    bool caseSensitive = false,
  }) {
    // The name of a tag is a word of the query as well.
    final words = tokenizeForSearch(query);
    final tags = splitQueryTags(query).tags;
    return _find(
      'full',
      query,
      filter?.folderIds,
      filter?.labels ?? const {},
      limit,
      isHit: (note) {
        final text = _textOf(note);
        final carried = tagProjection(text);
        return tags.every((tag) => carried.contains(' #$tag ')) &&
            searchScore(note.title, text, words) != null;
      },
      shown: _textOf,
    );
  }

  String _textOf(NoteMetadata note) => _library.texts[note.id] ?? note.preview;

  Future<({List<SearchResult> results, bool incomplete})> _find(
    String pass,
    String query,
    Set<String>? folderIds,
    Set<ItemLabel> labels,
    int limit, {
    required bool Function(NoteMetadata note) isHit,
    required String Function(NoteMetadata note) shown,
  }) async {
    _library.searches.add('$pass $query');
    final fails = _library.failsSearches;
    final inTitle = QuickQuery.parse(query).titleHolds;
    final hits = [
      for (final note in _library.notes.values)
        if (folderIds?.contains(note.folderId) ?? true)
          if (labels.isEmpty || labels.contains(note.label))
            if (isHit(note)) note,
    ];
    final results = [
      for (final note in [
        ...hits.where((note) => inTitle(note.title)),
        ...hits.where((note) => !inTitle(note.title)),
      ].take(limit))
        SearchResult(
          metadata: note,
          matches: FolderSearchService.matchesIn(
            query,
            title: note.title,
            text: shown(note),
          ),
          relevanceScore: 1,
        ),
    ];
    final isBehind = _library.indexGate != null;
    if (_library.searchGate case final gate?) await gate.future;
    if (fails) throw StateError('no search');
    return (results: results, incomplete: isBehind);
  }
}

/// The folder picker's index, which nobody searches here.
class _Names extends Fake implements FolderNameIndex {}

/// Imports a file as one note, and exports to no file.
class _Imports extends Fake implements ImportExportService {
  _Imports(this._library);

  final NotesLibrary _library;

  @override
  Future<ConvertImportResult> importFile({
    required String filePath,
    required String targetFolderId,
  }) async {
    if (_library.transferGate case final gate?) await gate.future;
    _library.addNote(filePath, filePath, folderId: targetFolderId);
    return const ConvertImportResult(notesImported: 1);
  }

  @override
  Future<ExportResult> exportNote({
    required NoteMetadata metadata,
    required ExportFormat format,
  }) async {
    if (_library.transferGate case final gate?) await gate.future;
    return ExportResult(filePath: metadata.id, format: format);
  }

  @override
  Future<ExportResult> exportFolder({
    required String folderId,
    ExportFormat noteFormat = ExportFormat.json,
  }) async => ExportResult(filePath: folderId, format: noteFormat);

  @override
  Future<ExportResult> exportItems({
    required Set<String> noteIds,
    required Set<String> folderIds,
    required ExportFormat noteFormat,
  }) async => ExportResult(
    filePath: [...folderIds, ...noteIds].join('+'),
    format: noteFormat,
  );

  @override
  Future<bool> shareExport(ExportResult result, {Rect? anchor}) async {
    _library.acts.add('send ${result.filePath} ${result.format!.name}');
    return true;
  }
}

/// The bar and the counters of an editor nobody types in.
class _QuietBar extends MarkdownBarBloc {
  _QuietBar() : super(barService: _BarService());

  @override
  void add(MarkdownBarEvent event) {}
}

class _BarService extends Fake implements MarkdownBarService {}

class _QuietCounters extends CounterBloc {
  _QuietCounters() : super(counterService: _Counters());

  @override
  void add(CounterEvent event) {}
}

class _Counters extends Fake implements CounterService {
  @override
  Stream<void> get changes => const Stream.empty();
}

/// The one table the settings service reads, as a map.
class _SettingsDatabase extends Fake implements AppDatabase {
  @override
  final _SettingsDao userSettingsDao = _SettingsDao();
}

class _SettingsDao extends Fake implements UserSettingsDao {
  final Map<String, String> values = {};

  @override
  Future<String?> getValue(String key) async => values[key];

  @override
  Future<void> setValue(String key, String value) async => values[key] = value;

  @override
  Future<Map<String, String>> getValuesFor(Iterable<String> keys) async => {
    for (final key in keys) key: ?values[key],
  };
}
