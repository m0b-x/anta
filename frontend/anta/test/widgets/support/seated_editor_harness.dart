import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppExitResponse;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/app_settings/app_settings_bloc.dart';
import 'package:anta/bloc/counter/counter_bloc.dart';
import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/bloc/optimized_note/optimized_note_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/folder.dart' as model;
import 'package:anta/models/folder_change.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/movable_item.dart';
import 'package:anta/models/note_change.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_commands.dart';
import 'package:anta/services/app_exit_flush.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/auth_service.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/database_manager.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/late_note_writer.dart';
import 'package:anta/services/loading_service.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/services/note_position_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/sync/open_note_registry.dart';
import 'package:anta/services/unsaved_work_registry.dart';
import 'package:anta/widgets/app_dialogs.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import '../../support/mac_layout_variant.dart';
import 'shell_harness.dart';

const String editorFolder = 'folder-1';

/// The notes' storage, in memory: what a page wrote is read off it, and a
/// gate holds a write or a title lookup until the test lets it go, all on the
/// fake clock.
class NoteShelf extends Fake implements NoteStorageService {
  /// The notes of each database a case has the app switch to, by its name.
  final Map<String, (Map<String, LazyNote>, Set<String>)> _shelves = {};
  Map<String, LazyNote> _rows = {};
  Set<String> _deleted = {};

  /// Turns to the notes of [database], which starts with the ones there are
  /// where it is the [first], and else empty.
  void _turnTo(String database, {bool first = false}) {
    final (rows, deleted) = _shelves[database] ??= first
        ? (_rows, _deleted)
        : ({}, {});
    _rows = rows;
    _deleted = deleted;
    isClosed = false;
  }

  /// Synchronous for no reason but the order: a listener hears of a merge in
  /// the call that made it.
  final _changes = StreamController<NoteChange>.broadcast(sync: true);
  int _created = 0;

  /// Every body a write carried, in the order the writes landed.
  final List<String> writes = [];

  /// Every title one carried, for a write leaves out the one it did not change.
  final List<String> titleWrites = [];

  Completer<void>? createGate;
  Completer<void>? updateGate;

  /// Holds what a write is answered once it is in the note, as the app's own
  /// does while it looks up who shares that.
  Completer<void>? answerGate;
  Completer<void>? titleGate;
  Completer<void>? loadGate;

  /// [loadGate] for a text that was read before the gate and is answered only
  /// after it, by when the row may hold another.
  Completer<void>? heldReads;

  final List<({String id, LazyNote? row})> _heldRows = [];

  /// Whether a read of [noteId] is held that was asked for before the note was
  /// changed last.
  bool hasOldRead(String noteId) => _heldRows.any(
    (read) => read.id == noteId && !identical(read.row, _rows[noteId]),
  );

  /// While true every write to a stored note fails, as on a full disk.
  bool failsUpdates = false;

  /// How many have failed so.
  int failedUpdates = 0;

  /// While true every note that would be created fails.
  bool failsCreates = false;

  /// While true no note can be read, though the database is open.
  bool failsReads = false;

  void _ensureReadable([int? sentOver]) {
    _ensureOpen(sentOver);
    if (failsReads) throw StateError('the row cannot be read');
  }

  /// While true the database under it is closed, and nothing is answered.
  bool get isClosed => _isClosed;
  bool _isClosed = false;
  set isClosed(bool value) {
    if (value) _connection++;
    _isClosed = value;
  }

  /// Counts the connections to a database. What was sent over one that has
  /// closed since fails, and is done in no database, whichever is open by then.
  int _connection = 0;

  void _ensureOpen([int? sentOver]) {
    if (isClosed || (sentOver ?? _connection) != _connection) {
      throw StateError('the database is closed');
    }
  }

  /// The ids of the notes a page created, oldest first.
  List<String> get created => [for (var i = 1; i <= _created; i++) 'new-$i'];

  String? bodyOf(String id) => _rows[id]?.content;

  String? titleOf(String id) => _rows[id]?.title;

  /// The bodies of the notes a page created.
  List<String?> get createdBodies => [for (final id in created) bodyOf(id)];

  /// What the app's caches answer, from before a merge that nobody has been told
  /// of: its text, and its row for whoever does not ask the database for that.
  /// None by default, as for a note the caches have let go of.
  final Map<String, String> _cachedBodies = {};
  final Map<String, NoteMetadata> _cachedRows = {};

  void _keepInCache(String id) {
    if (_rows[id] case final row?) {
      _cachedBodies[id] = row.content!;
      _cachedRows[id] = row.metadata;
    }
  }

  void _dropFromCache(String id) {
    _cachedBodies.remove(id);
    _cachedRows.remove(id);
  }

  LazyNote? _read(String id) {
    final row = _rows[id];
    final (metadata, body) = (_cachedRows[id], _cachedBodies[id]);
    if (row == null || metadata == null && body == null) return row;
    return LazyNote(
      metadata: metadata ?? row.metadata,
      content: body ?? row.content,
      isContentLoaded: true,
    );
  }

  /// The folders this account shares with its partner: a note [put] into one
  /// is shared through it.
  final Set<String> sharedFolders = {};

  NoteMetadata put(
    String id,
    String body, {
    String title = '',
    String folderId = editorFolder,
  }) {
    final now = DateTime(2026, 12, 1);
    final metadata = NoteMetadata(
      id: id,
      folderId: folderId,
      title: title,
      preview: body,
      contentLength: body.length,
      chunkCount: 1,
      isCompressed: false,
      createdAt: now,
      updatedAt: now,
      sharedThroughFolderId: sharedFolders.contains(folderId) ? folderId : null,
    );
    _rows[id] = LazyNote(
      metadata: metadata,
      content: body,
      isContentLoaded: true,
    );
    return metadata;
  }

  /// A sync pull merged [body] into [id] from another device, under [title]
  /// where that renamed it, and announces it.
  void merge(String id, String body, {String? title}) =>
      announceMerged(commitMerge(id, body, title: title), body);

  /// [merge] as far as its transaction goes: stored, and nobody told yet. What
  /// it answers is for [announceMerged]. The note [isCached] where it is read as
  /// it was until then.
  NoteMetadata commitMerge(
    String id,
    String body, {
    String? title,
    bool isCached = false,
  }) {
    if (isCached) _keepInCache(id);
    // One that is alive again elsewhere is so here.
    _deleted.remove(id);
    return put(id, body, title: title ?? _rows[id]!.title);
  }

  /// What `NoteRepository.announceMerged` sends once the merge that stored
  /// [merged] with [body] has committed: whatever the row holds by now.
  void announceMerged(NoteMetadata merged, String body) {
    _dropFromCache(merged.id);
    _changes.add(
      NoteChange(
        type: NoteChangeType.updated,
        noteId: merged.id,
        folderId: merged.folderId,
        note: _rowOf(merged, deviceId: 'other'),
        remote: true,
        remoteContent: body,
      ),
    );
  }

  /// The end of a pull moves [id] out of a folder that is gone, to [folderId],
  /// and announces the row as of a merge, without the text it left alone.
  void refile(String id, String folderId) {
    final row = _rows[id]!;
    final moved = put(id, row.content!, title: row.title, folderId: folderId);
    _dropFromCache(id);
    _changes.add(
      NoteChange(
        type: NoteChangeType.updated,
        noteId: id,
        folderId: folderId,
        note: _rowOf(moved, deviceId: 'other'),
        remote: true,
      ),
    );
  }

  static Note _rowOf(NoteMetadata note, {String deviceId = 'this'}) => Note(
    id: note.id,
    folderId: note.folderId,
    title: note.title,
    preview: note.preview,
    contentLength: note.contentLength,
    chunkCount: note.chunkCount,
    isCompressed: note.isCompressed,
    position: 0,
    label: 0,
    createdAt: note.createdAt,
    updatedAt: note.updatedAt,
    hlcTimestamp: '',
    deviceId: deviceId,
    version: 2,
    isDeleted: false,
  );

  /// The list beside the note renames it: past the gate that holds a page's
  /// own write, and in none of the writes counted here.
  void renameInList(String id, String title) =>
      _changeInList(NoteChangeType.updated, id, title: title);

  @override
  Future<BulkMoveResult> moveNotes({
    required List<String> noteIds,
    required String targetFolderId,
  }) async {
    final moved = {for (final id in noteIds) id: _rows[id]!.metadata.folderId};
    for (final id in noteIds) {
      moveInList(id, targetFolderId);
    }
    return BulkMoveResult(moved: moved);
  }

  @override
  Future<NoteMetadata?> moveNote({
    required String noteId,
    required String targetFolderId,
  }) async {
    moveInList(noteId, targetFolderId);
    return _rows[noteId]!.metadata;
  }

  /// The list moves it to [folderId], or an Undo there brings it back.
  void moveInList(String id, String folderId) =>
      _changeInList(NoteChangeType.moved, id, folderId: folderId);

  /// The list has it in another place of its order, or in another colour: a
  /// change of nothing the page shows.
  void announceUnchanged(String id, NoteChangeType type) =>
      _changeInList(type, id);

  void _changeInList(
    NoteChangeType type,
    String id, {
    String? title,
    String? folderId,
  }) {
    final row = _rows[id]!;
    _cachedRows.remove(id);
    _announce(
      type,
      put(
        id,
        row.content!,
        title: title ?? row.title,
        folderId: folderId ?? row.metadata.folderId,
      ),
      from: row.metadata.folderId,
    );
  }

  /// A sync pull merged the delete of [id] from another device.
  void mergeDelete(String id) {
    _bury(id);
    _dropFromCache(id);
    _changes.add(
      NoteChange(
        type: NoteChangeType.deleted,
        noteId: id,
        folderId: editorFolder,
        remote: true,
      ),
    );
  }

  @override
  Stream<NoteChange> get changes => _changes.stream;

  @override
  Stream<void> get shareFactsChanged => const Stream.empty();

  @override
  Future<void> initialize() async {}

  @override
  Future<LazyNote?> loadNoteWithContent(String noteId) async {
    final sentOver = _connection;
    // Read, then held: what a page is answered can be older than the row. It is
    // of the database that was asked, whichever is open by then.
    final held = heldReads;
    final row = _read(noteId);
    final read = (id: noteId, row: row);
    if (held != null) _heldRows.add(read);
    await (held ?? loadGate)?.future;
    _heldRows.remove(read);
    await _untilOver();
    _ensureReadable(held == null ? sentOver : null);
    return held == null ? _read(noteId) : row;
  }

  @override
  Future<NoteMetadata?> getNoteMetadata(String noteId) async {
    final sentOver = _connection;
    await _untilOver();
    _ensureReadable(sentOver);
    _cachedRows.remove(noteId);
    return _deleted.contains(noteId) ? null : _rows[noteId]?.metadata;
  }

  @override
  Future<NoteMetadata?> resolveNoteByTitle(
    String title, {
    String? preferFolderId,
    bool fromPartner = false,
  }) async {
    for (final row in _rows.values) {
      if (row.title == title) return getNoteMetadata(row.id);
    }
    return null;
  }

  @override
  Future<bool> noteTitleExistsInFolder({
    required String folderId,
    required String title,
    String? excludeId,
  }) async {
    final sentOver = _connection;
    titlesLookedUpIn.add(folderId);
    await titleGate?.future;
    await _untilOver();
    _ensureOpen(sentOver);
    return takenTitles.contains(title);
  }

  /// The titles other notes have, in whichever folder is asked about.
  final Set<String> takenTitles = {};
  final List<String> titlesLookedUpIn = [];

  @override
  Future<NoteMetadata> createNote({
    required String folderId,
    required String title,
    required String content,
    ItemLabel label = ItemLabel.none,
  }) async {
    final sentOver = _connection;
    await createGate?.future;
    await _untilOver();
    _ensureOpen(sentOver);
    if (failsCreates) throw StateError('createNote failed');
    writes.add(content);
    return _announce(
      NoteChangeType.created,
      put('new-${++_created}', content, title: title, folderId: folderId),
    );
  }

  /// Tells of a write of this device's own, in the turn that landed it.
  NoteMetadata _announce(
    NoteChangeType type,
    NoteMetadata note, {
    String? from,
  }) {
    _changes.add(
      NoteChange(
        type: type,
        noteId: note.id,
        folderId: note.folderId,
        sourceFolderId: type == NoteChangeType.moved ? from : null,
        note: _rowOf(note),
      ),
    );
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
    final sentOver = _connection;
    await updateGate?.future;
    await _untilOver();
    _ensureOpen(sentOver);
    if (failsUpdates) {
      failedUpdates++;
      throw StateError('updateNote failed');
    }
    final row = _rows[noteId];
    if (row == null || _deleted.contains(noteId)) return null;
    if (onlyOver != null && row.content != onlyOver) return null;
    final body = content ?? row.content!;
    writes.add(body);
    if (title != null) titleWrites.add(title);
    _cachedRows.remove(noteId);
    if (content != null) _cachedBodies.remove(noteId);
    final written = _announce(
      NoteChangeType.updated,
      put(
        noteId,
        body,
        title: title ?? row.title,
        folderId: row.metadata.folderId,
      ),
    );
    if (answerGate case final gate?) {
      await gate.future;
      _ensureOpen(sentOver);
    }
    return written;
  }

  bool isDeleted(String id) => _deleted.contains(id);

  /// What the notes that are there hold, by their ids.
  Map<String, String> get live => _liveOf(_rows, _deleted);

  /// [live] of [database], whichever one is open.
  Map<String, String> liveIn(String database) {
    final (rows, deleted) = _shelves[database]!;
    return _liveOf(rows, deleted);
  }

  static Map<String, String> _liveOf(
    Map<String, LazyNote> rows,
    Set<String> deleted,
  ) => {
    for (final MapEntry(key: id, value: row) in rows.entries)
      if (!deleted.contains(id)) id: row.content ?? '',
  };

  /// Runs [act], a change made in the list, once what was sent to the database
  /// before it is through, a merge's transaction too.
  Future<void> inTurn(void Function() act) async {
    final sentOver = _connection;
    await updateGate?.future;
    await _untilOver();
    if (!isClosed && sentOver == _connection) act();
  }

  /// While a merge's transaction runs: whoever writes or reads waits for it.
  Completer<void>? transaction;

  Future<void> _untilOver() async {
    while (transaction != null) {
      await transaction!.future;
    }
  }

  /// The note as a list has it.
  NoteMetadata? storedMetadata(String id) =>
      _cachedRows[id] ?? _rows[id]?.metadata;

  /// Announces the delete another device made of [id], stored before by
  /// [buryUnannounced].
  void announceBuried(String id) {
    _dropFromCache(id);
    _changes.add(
      NoteChange(
        type: NoteChangeType.deleted,
        noteId: id,
        folderId: _rows[id]?.metadata.folderId,
        remote: true,
      ),
    );
  }

  /// What is announced of a merge whose rows cannot be read back.
  void announceUnread(String id, String? body) {
    _dropFromCache(id);
    _changes.add(
      NoteChange(
        type: body == null ? NoteChangeType.deleted : NoteChangeType.updated,
        noteId: id,
        remote: true,
        remoteContent: body,
      ),
    );
  }

  /// The ids of the notes a label was written to.
  final List<String> labelled = [];

  @override
  Future<NoteMetadata?> setNoteLabel(String noteId, ItemLabel label) async {
    labelled.add(noteId);
    return _rows[noteId]?.metadata;
  }

  @override
  Future<void> deleteNote(String noteId) async {
    buryUnannounced(noteId);
    _dropFromCache(noteId);
    _changes.add(
      NoteChange(
        type: NoteChangeType.deleted,
        noteId: noteId,
        folderId: _rows[noteId]?.metadata.folderId,
      ),
    );
  }

  /// Makes the row of [id] a tombstone nobody is told of: a page finds it by
  /// the write it refuses. [isCached] as in [commitMerge].
  void buryUnannounced(String id, {bool isCached = false}) {
    if (isCached) _keepInCache(id);
    _bury(id);
  }

  /// As the database has it, for a delete made here and for a merged one alike:
  /// the row stays, and its text is gone for good.
  void _bury(String id) {
    _deleted.add(id);
    final row = _rows[id];
    if (row == null) return;
    _rows[id] = LazyNote(
      metadata: row.metadata,
      content: '',
      isContentLoaded: true,
    );
  }

  @override
  Future<PaginatedNotes> loadNotesPaginated({
    String? folderId,
    int page = 1,
    int pageSize = 20,
    NotesSortOrder sortOrder = NotesSortOrder.updatedDesc,
    bool ownOnly = false,
  }) async => const PaginatedNotes(
    notes: [],
    currentPage: 1,
    totalPages: 1,
    totalCount: 0,
    hasMore: false,
  );

  /// A bloc's to call as it closes, and nothing in the real service either.
  @override
  void dispose() {}
}

class FolderShelf extends Fake implements FolderStorageService {
  /// The one folder there is to find by its id. None by default: a case that
  /// asks the shell for the note's folder names it first.
  model.Folder? known;

  /// The folders above every one that is asked for, the top one first: none
  /// for a folder the Mac's sidebar lists.
  List<model.Folder> above = const [];

  final _changes = StreamController<FolderChange>.broadcast(sync: true);

  /// Has a folder's own page, which none of its services are here for, fail
  /// as it mounts, before it has started anything.
  bool refusesListeners = false;

  @override
  Stream<FolderChange> get changes =>
      refusesListeners ? throw UnimplementedError('changes') : _changes.stream;

  /// Gives the [known] folder another name, here or by a [remote] merge.
  void renameKnown(String name, {bool remote = false}) {
    final folder = known = known!.copyWith(name: name);
    _changes.add(
      FolderChange(
        type: FolderChangeType.updated,
        folderId: folder.id,
        folder: Folder(
          id: folder.id,
          name: name,
          position: 0,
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

  static model.Folder folder(String id) =>
      model.Folder(id: id, name: 'Name of $id', createdAt: DateTime(2026));

  /// What a folder asked for by its id waits for, once it is read: the answers
  /// come in the order these complete.
  final Map<String, Completer<void>> readGates = {};

  @override
  Future<model.Folder?> getFolderById(
    String folderId, {
    bool includeDeleted = true,
    bool forceRefresh = false,
  }) async {
    final folder = [
      ?known,
      ...listed,
    ].where((folder) => folder.id == folderId).firstOrNull;
    await readGates[folderId]?.future;
    return folder;
  }

  @override
  Future<List<model.Folder>> getAncestors(
    String folderId, {
    bool stopAtDeleted = false,
  }) async => above;

  /// The nearest live folder above every one that is asked for, '' for the
  /// root; null while each is there itself.
  String? nearest;

  /// Holds the answer to that while it is set.
  Completer<void>? nearestGate;

  /// How often it was asked: once for each way to a folder that was gone.
  int nearestAsked = 0;

  @override
  Future<String> nearestLiveFolderId(String folderId) async {
    nearestAsked++;
    await nearestGate?.future;
    return nearest ?? folderId;
  }

  /// What the folder picker lists in the folder it opens in.
  List<model.Folder> listed = const [];

  @override
  Future<List<model.Folder>> loadAllFoldersForParent(String? parentId) async =>
      parentId == known?.id ? listed : const [];
}

/// The real note editor in the Mac's shell, over a [NoteShelf].
///
/// The notes never touch a database. The page's settings, reading position
/// and toolbar do: their services are singletons on the app's own database
/// with no seam for a fake, so it is opened once in [open], outside the fake
/// clock, and answers only while [settle] lends the test real time.
///
/// A note lands where the app's own rules put it. Built with `seated: false`
/// the window has a page over it, from which a note is a route over that.
class SeatedEditorHarness {
  SeatedEditorHarness._(this._bars, this.counters);

  MarkdownBarBloc _bars;
  MarkdownBarBloc get bars => _bars;
  CounterBloc counters;

  late NoteShelf shelf;
  late FolderShelf folders;
  late ShellHarness shell;
  late UnsavedWorkRegistry unsavedWork;

  /// Not the app's own: a question that a failed case left open would refuse
  /// every quit after it.
  late QuitGuard _quitGuard;

  static late Directory _directory;
  static late AppDatabase _database;

  /// From `setUpAll`: the services that need real time to open.
  static Future<SeatedEditorHarness> open() async {
    _directory = await Directory.systemTemp.createTemp('anta_seated_editor');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => _directory.path,
        );
    final (bars, counters) = await _openServices();
    return SeatedEditorHarness._(bars, counters);
  }

  static Future<(MarkdownBarBloc, CounterBloc)> _openServices() async {
    _database = await AppDatabase.getInstance();
    await _database.customSelect('SELECT 1').get();
    await NotePositionService.getInstance();
    await SettingsService.getInstance();
    final counters = CounterBloc(
      counterService: await CounterService.getInstance(),
    )..add(const LoadCounters());
    await counters.stream.firstWhere((state) => state is CounterLoaded);
    return (
      MarkdownBarBloc(barService: await MarkdownBarService.getInstance()),
      counters,
    );
  }

  /// The database [open] opened, and every case begins with.
  static const String _home = 'gym_notes';

  /// Opens [database] before a page can. One that asks for the database on the
  /// fake clock is answered on the real one, and where the name has changed by
  /// then it begins the opening itself, on a clock that stands still meanwhile.
  /// So who has asked already goes first, and the name changes in the turn in
  /// which this asks.
  static Future<AppDatabase> _activate(String database) async {
    final databases = await DatabaseManager.getInstance();
    await Future<void>.delayed(Duration.zero);
    final named = databases.setActiveDatabaseName(database);
    final opened = AppDatabase.getInstance();
    await named;
    return opened;
  }

  /// The databases [switchTo] has taken the app to, out of [_home].
  final Set<String> _visited = {};
  bool get _isAway => _visited.isNotEmpty;

  /// Back where [begin] expects the app, the blocs of the pages with it.
  Future<void> _comeHome() async {
    await _bars.close();
    await counters.close();
    // [switchDatabase] has ended the identity of any of them, and no file.
    for (final name in {_home, ..._visited}) {
      AppDatabase.forgetDeleted(name);
    }
    await _activate(_home);
    final (bars, itsCounters) = await _openServices();
    _bars = bars;
    counters = itsCounters;
    _visited.clear();
  }

  /// From `tearDownAll`.
  Future<void> close() async {
    if (_isAway) await _comeHome();
    await _bars.close();
    await counters.close();
    await GetIt.I.reset();
    await _database.close();
    await _directory.delete(recursive: true);
  }

  /// From `setUp`: an empty shelf, holding the notes [notes] names.
  Future<void> begin({required Map<String, String> notes}) async {
    await GetIt.I.reset();
    if (_isAway) await _comeHome();
    shelf = NoteShelf();
    notes.forEach((id, body) => shelf.put(id, body, title: 'Title of $id'));
    unsavedWork = UnsavedWorkRegistry();
    _quitGuard = QuitGuard();
    // Lets go of what the case's writer holds or listens for.
    addTearDown(switchDatabase);
    await SettingsService.getInstance();
    await CounterService.getInstance();
    await MarkdownBarService.getInstance();
    final position = await NotePositionService.getInstance();
    for (final id in notes.keys) {
      await position.deletePosition(id);
    }
    folders = FolderShelf();
    GetIt.I
      ..registerSingleton<NoteStorageService>(shelf)
      ..registerSingleton<FolderStorageService>(folders)
      ..registerSingleton<AuthService>(NoOpAuthService())
      ..registerSingleton<UnsavedWorkRegistry>(unsavedWork)
      ..registerSingleton<LateNoteWriter>(
        LateNoteWriter(
          notes: shelf,
          folders: folders,
          unsavedWork: unsavedWork,
        ),
      )
      ..registerFactory<OptimizedNoteBloc>(
        () => OptimizedNoteBloc(storageService: shelf),
      );
  }

  /// The page the notes are asked for from: the list's, or the one over the
  /// window.
  String _asking = 'page list';

  /// Mounts the shell with [list] in the list column and nothing beside it;
  /// where a note is not to be [seated], under a page over the window. With no
  /// [list] a note has the content to itself, one level under the section's
  /// page. The rest is the window's, as [ShellHarness.app] takes it.
  Future<void> pump(
    WidgetTester tester, {
    required Size surface,
    bool seated = true,
    Widget? list = const StubPage('list'),
    ThemeData Function()? theme,
    Locale locale = const Locale('en'),
    TransitionBuilder? builder,
    ValueListenable<double>? leadingInset,
    bool debugBanner = true,
  }) async {
    shell = ShellHarness();
    useMacLayout(tester, surface: surface);
    final appWide = OptimizedNoteBloc(storageService: shelf);
    addTearDown(() => unawaited(appWide.close()));
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<OptimizedNoteBloc>.value(value: appWide),
          BlocProvider<MarkdownBarBloc>.value(value: _bars),
          BlocProvider<CounterBloc>.value(value: counters),
          BlocProvider(create: (_) => AppSettingsBloc()),
        ],
        child: shell.app(
          theme: theme?.call(),
          locale: locale,
          builder: builder,
          leadingInset: leadingInset,
          debugBanner: debugBanner,
        ),
      ),
    );
    if (list == null) {
      unawaited(shell.open(calendarPlace, page: const StubPage('section')));
      await tester.pump();
      _asking = 'page section';
      return;
    }
    unawaited(shell.open(allNotesPlace, page: list));
    await tester.pump();
    _asking = 'page list';
    if (seated) return;
    unawaited(shell.open(overWindowPlace, page: const StubPage('over it all')));
    await tester.pumpAndSettle();
    _asking = 'page over it all';
  }

  /// Mounts the phone's app instead, a page under a page, on a list.
  Future<void> pumpPhone(WidgetTester tester) async {
    _asking = 'page list';
    final appWide = OptimizedNoteBloc(storageService: shelf);
    addTearDown(() => unawaited(appWide.close()));
    await tester.pumpWidget(
      MultiBlocProvider(
        providers: [
          BlocProvider<OptimizedNoteBloc>.value(value: appWide),
          BlocProvider<MarkdownBarBloc>.value(value: _bars),
          BlocProvider<CounterBloc>.value(value: counters),
          BlocProvider<ImportExportBloc>(
            create: (_) => ImportExportBloc(service: NoImportExport()),
          ),
        ],
        child: MaterialApp(
          navigatorKey: AppNavigator.navigatorKey,
          navigatorObservers: [AppNavigator.routeObserver],
          theme: AppTheme.light(),
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: const StubPage('list'),
        ),
      ),
    );
    await tester.pump();
  }

  /// Asks for the note [id], or a new one for null, by the call the app opens
  /// a note with, as from the page [from] is in, and by [row] where the list
  /// there shows an older one than is stored. Whether it comes is for the
  /// pages it would take the place of.
  Future<void> pickNote(
    WidgetTester tester, {
    required String? id,
    Finder? from,
    NoteMetadata? row,
  }) async {
    unawaited(
      AppNavigator.toNoteEditor(
        tester.element((from ?? find.text(_asking)).first),
        folderId: editorFolder,
        noteId: id,
        metadata: row ?? (id == null ? null : await shelf.getNoteMetadata(id)),
      ),
    );
    await tester.pump();
  }

  /// [pickNote], and answers the note's editor once it takes text, or at once
  /// where its text is not to be [loaded] yet ([NoteShelf.loadGate]).
  Future<Editor> openNote(
    WidgetTester tester, {
    required String? id,
    Finder? from,
    NoteMetadata? row,
    bool loaded = true,
  }) async {
    final before = _pages.evaluate().toSet();
    await pickNote(tester, id: id, from: from, row: row);
    bool isNew(Element page) => !before.contains(page);
    await settleUntil(tester, () => _pages.evaluate().any(isNew));
    final page = _pages.evaluate().singleWhere(isNew);
    final editor = Editor._(page as StatefulElement);
    if (!loaded) return editor;
    await settleUntil(tester, () => editor.isReady);
    // A route has slid in by then, and nothing has been typed yet.
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    return editor;
  }

  static final Finder _pages = find.byType(
    OptimizedNoteEditorPage,
    skipOffstage: false,
  );

  /// Every editor there is, covered or not.
  List<Editor> get editors => [
    for (final page in _pages.evaluate()) Editor._(page as StatefulElement),
  ];

  /// Lends the page's database real time, then draws what it answered. Each
  /// round moves the fake clock by [_round] alone, so an exit under test is
  /// over long before the auto-save's debounce.
  static Future<void> settle(WidgetTester tester, {int rounds = 12}) async {
    for (var i = 0; i < rounds; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump(_round);
    }
  }

  static const Duration _round = Duration(milliseconds: 5);

  static Future<void> settleUntil(
    WidgetTester tester,
    bool Function() ready,
  ) async {
    for (var i = 0; i < 200; i++) {
      if (ready()) return;
      await settle(tester, rounds: 1);
    }
    fail('the awaited condition never held');
  }

  /// Lets every timer a page could still write from run out: the debounce,
  /// the retries and the periodic sweep.
  static Future<void> outlastAutoSave(WidgetTester tester) async {
    await tester.pump(const Duration(seconds: 6));
    await settle(tester);
    await tester.pump(const Duration(seconds: 31));
    await settle(tester);
  }

  /// The window loses the keys and is then hidden, as macOS reports a ⌘H or a
  /// closed window: the states the page hears, and on `hidden` the flush
  /// `main.dart` starts beside them.
  Future<void> hideWindow(WidgetTester tester) async {
    windowLosesKeys(tester);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    unawaited(unsavedWork.flushAll());
    await settle(tester);
  }

  /// `inactive` alone: another app is in front.
  void windowLosesKeys(WidgetTester tester) {
    addTearDown(() => windowComesBack(tester));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
  }

  /// By the state between, which a listener insists on.
  void windowComesBack(WidgetTester tester) {
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
  }

  /// Stores another device's [body] in [id] the way a sync pull does: the
  /// editors hear that it is stored, and what of it once this answer is called.
  /// The note [isCached] as [NoteShelf.commitMerge] has it.
  Future<void> Function() mergeUntold(
    WidgetTester tester,
    String id,
    String body, {
    String? title,
    bool isCached = false,
  }) {
    final merged = shelf.commitMerge(
      id,
      body,
      title: title,
      isCached: isCached,
    );
    final told = Completer<void>();
    unawaited(
      OpenNoteRegistry.whileAnnouncing(() async {
        await told.future;
        shelf.announceMerged(merged, body);
      }, notes: {id}),
    );
    return () async {
      told.complete();
      await settle(tester);
    };
  }

  /// The answer the app gives a quit, from the same steps `main.dart` takes:
  /// the forms are asked, the unsaved work is flushed, and the user is told of
  /// what could not be. [anyway] is what they say to that; without one the
  /// case has no such question to expect, and fails on it. [meanwhile] runs
  /// once the flush has begun, before its answer is waited for.
  Future<AppExitResponse?> askToQuit(
    WidgetTester tester, {
    bool? anyway,
    Future<void> Function()? meanwhile,
  }) async {
    AppExitResponse? answer;
    var isFlushing = false;
    final unregister = unsavedWork.register(() async => isFlushing = true);
    unawaited(
      answerExitRequest(
        mayQuit: _quitGuard.mayQuit,
        flush: () => flushBeforeAppExit(
          unsavedWork: unsavedWork,
          afterwards: const [],
          guard: _quitGuard,
          quitAnyway: () => AppDialogs.confirmQuitAnyway(
            AppNavigator.navigatorKey.currentContext!,
          ),
        ),
      ).then((response) => answer = response),
    );
    final l10n = AppLocalizationsEn();
    final question = find.text(l10n.quitUnsavedTitle);
    await settleUntil(tester, () => isFlushing);
    unregister();
    await meanwhile?.call();
    await settleUntil(
      tester,
      () => answer != null || question.evaluate().isNotEmpty,
    );
    expect(question, anyway == null ? findsNothing : findsOneWidget);
    if (anyway == null) return answer;
    await tester.pumpAndSettle();
    expect(find.text(l10n.quitUnsavedBody), findsOneWidget);
    await tester.tap(find.text(anyway ? l10n.quitAnyway : l10n.cancel));
    await settleUntil(tester, () => answer != null);
    await tester.pumpAndSettle();
    return answer;
  }

  /// The app switches to the database [name], as for a download into a new one:
  /// the old one closed, that one opened, and the shelf on its notes. The first
  /// of a case has the notes [begin] put there; its pages are opened in it.
  Future<void> switchTo(WidgetTester tester, String name) async {
    final first = !_isAway;
    _visited.add(name);
    void closed() => shelf.isClosed = true;
    void opened(AppDatabase _) => shelf._turnTo(name, first: first);
    DatabaseLifecycle.registerResetHandler(closed);
    DatabaseLifecycle.registerSwitchedHandler(opened);
    // All of it in real time: a database opened on the fake clock is one the
    // next case could never close.
    await tester.runAsync(() => _activate(name));
    DatabaseLifecycle.unregisterSwitchedHandler(opened);
    await settle(tester);
  }

  /// The file of the database [name] is deleted, which is not open.
  Future<void> deleteDatabase(WidgetTester tester, String name) async {
    await tester.runAsync(
      () async => (await DatabaseManager.getInstance()).deleteDatabase(name),
    );
    shelf._shelves.remove(name);
  }

  /// Another database takes the place of the one the pages were opened in,
  /// which is deleted. Its services [begin] opens again for the case after
  /// this one.
  void switchDatabase() {
    DatabaseLifecycle.notifyDatabaseSwitching();
    DatabaseLifecycle.notifyDatabaseReplaced();
  }

  /// The pages' own database closes, as for a rename, until [reopenDatabase].
  void closeDatabase() {
    shelf.isClosed = true;
    DatabaseLifecycle.notifyDatabaseSwitching();
  }

  /// It is open again, under whichever name: nothing else says so to a page.
  void reopenDatabase() => shelf.isClosed = false;

  /// Unmounts the app before the body ends: a page's timers end in its
  /// `dispose`, and the binding counts what is left. The last pump is for a
  /// read still out then, whose loading bar waits on a timer of its own.
  static Future<void> unmount(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 500));
    await settle(tester);
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
    await tester.pump(LoadingService.showDelay);
  }
}

/// One mounted editor page.
class Editor {
  Editor._(this.page) : _state = page.state;

  final StatefulElement page;
  final State _state;

  bool get isMounted => _state.mounted;

  /// The widgets of [type] in this page alone, covered or not.
  Finder _in(Type type) => find.descendant(
    of: find.byElementPredicate(
      (element) => identical(element, page),
      skipOffstage: false,
    ),
    matching: find.byType(type, skipOffstage: false),
    skipOffstage: false,
  );

  Finder get _wrapper => _in(ModernEditorWrapper);

  bool get isReady => _wrapper.evaluate().isNotEmpty;

  ModernEditorWrapper get _editor =>
      _wrapper.evaluate().single.widget as ModernEditorWrapper;

  CodeLineEditingController get _controller => _editor.controller;

  String get text => _controller.text;

  FocusNode get focusNode => _editor.focusNode;

  NoteAppBar get _bar => _in(NoteAppBar).evaluate().single.widget as NoteAppBar;

  /// What the bar says of the note's text.
  SaveStatus get saveStatus => _bar.saveStatusNotifier!.value;

  String get title => _bar.title;

  /// Whether the bar has the sign of a note its folder shares.
  bool get isMarkedShared => _bar.shared;

  ScaffoldState get scaffold =>
      (_in(Scaffold).evaluate().first as StatefulElement).state
          as ScaffoldState;

  int get caret => _controller.selection.extentOffset;

  int get caretLine => _controller.selection.extentIndex;

  bool get canUndo => _controller.canUndo;

  bool get canRedo => _controller.canRedo;

  Future<void> undo(WidgetTester tester) async {
    _controller.undo();
    await tester.pump();
  }

  Future<void> redo(WidgetTester tester) async {
    _controller.redo();
    await tester.pump();
  }

  ScrollPosition get _scroll =>
      _editor.scrollController.verticalScroller.position;

  /// How far down the text is scrolled.
  double get scrolled => _scroll.pixels;

  /// How far down it can be, as far as the lines drawn so far tell.
  double get scrollable => _scroll.maxScrollExtent;

  Future<void> scrollTo(WidgetTester tester, double pixels) async {
    _scroll.jumpTo(pixels);
    await tester.pump();
  }

  /// The lines the editor has laid out for where it is scrolled to.
  Iterable<int> get linesShown => CodeFieldRenderForTesting.of(
    _in(CodeEditor).evaluate().single.renderObject!,
  ).displayedLineIndices;

  /// Taps the link to [title] by the call the text's own tap makes.
  void tapWikiLink(String title) => _editor.onOpenWikiLink!(title);

  /// Presses the bar's preview button, there once the setting allows it: an
  /// eye, and on the phone a pencil for as long as the text is shown.
  void togglePreview() => _in(IconButton)
      .evaluate()
      .map((button) => button.widget as IconButton)
      .singleWhere(
        (button) => switch (button.icon) {
          Icon(
            icon: Icons.visibility || Icons.visibility_outlined || Icons.edit,
          ) =>
            true,
          _ => false,
        },
      )
      .onPressed!();

  /// Whether the text is what the page shows, and not its preview.
  bool get isTextShown => !_wrapper
      .evaluate()
      .single
      .findAncestorWidgetOfExactType<Offstage>()!
      .offstage;

  /// Opens the find of the note shown by the command the menu bar runs.
  Future<void> openFind(WidgetTester tester) async {
    AppCommands.instance.invoke(AppCommandId.findInNote);
    await tester.pump();
    await tester.pump();
  }

  /// Asks for the Generator's sheet by the call its button in the bar makes.
  void openGenerator() =>
      (_in(MarkdownBar).evaluate().single.widget as MarkdownBar).onGenerator!();

  Future<void> moveCaret(
    WidgetTester tester,
    int offset, {
    int line = 0,
  }) async {
    _controller.selection = CodeLineSelection.collapsed(
      index: line,
      offset: offset,
    );
    await tester.pump();
  }

  /// Never by `pumpAndSettle`: the bar's sign turns for as long as a write is
  /// out.
  static Future<void> _slide(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
  }

  static final Finder _titleField = find.descendant(
    of: find.byType(Dialog),
    matching: find.byType(EditableText),
  );

  /// Presses the title in the bar. Whether its dialog comes: a page on its way
  /// out, or one that something has come over, opens nothing.
  Future<bool> openTitle(WidgetTester tester) async {
    tester.widget<NoteAppBar>(_in(NoteAppBar)).onTitleTap!();
    await _slide(tester);
    return _titleField.evaluate().isNotEmpty;
  }

  /// Gives the note [title] through the bar's rename dialog.
  Future<void> rename(WidgetTester tester, String title) async {
    expect(await openTitle(tester), isTrue);
    await enterTitle(tester, title);
  }

  /// What [rename] does once the dialog is there.
  static Future<void> enterTitle(WidgetTester tester, String title) async {
    await tester.enterText(_titleField, title);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await _slide(tester);
  }

  /// Types [text] at the end, by the path a keystroke takes once the input
  /// method has handed it over.
  Future<void> type(WidgetTester tester, String text) async {
    final last = _controller.codeLines.length - 1;
    _controller
      ..selection = CodeLineSelection.collapsed(
        index: last,
        offset: _controller.codeLines[last].text.length,
      )
      ..replaceSelection(text);
    await tester.pump();
  }

  /// Types [text] in the place of all there is, as an undo brings back what
  /// was there before.
  Future<void> replaceAll(WidgetTester tester, String text) async {
    _controller
      ..selectAll()
      ..replaceSelection(text);
    await tester.pump();
  }
}
