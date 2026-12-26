import 'dart:async';

import 'package:flutter/foundation.dart' show debugPrint;

import '../database/database.dart';
import '../database/daos/note_dao.dart';
import '../database/daos/content_chunk_dao.dart';
import '../models/item_label.dart';
import '../models/movable_item.dart';
import '../models/note_metadata.dart';
import '../constants/app_constants.dart';
import '../models/note_change.dart';
import '../utils/compression_utils.dart';
import '../utils/lru_cache.dart';
import '../utils/restartable_stream.dart';
import 'share_census.dart';

export '../models/note_change.dart';
export 'share_census.dart';

class NoteRepository {
  AppDatabase _db;

  late final LruCache<String, Note> _noteCache;
  late final LruCache<String, String> _contentCache;
  final Map<String?, List<Note>> _folderNotesCache = {};
  final Map<String?, int> _countCache = {};

  static const Duration _cacheExpiry = AppConstants.cacheExpiry;

  DateTime? _lastCacheClean;

  /// Stream controller for note changes (reactive updates)
  final _noteChangesController = StreamController<NoteChange>.broadcast();

  /// Fires when [rebindDatabase] pointed this repository at another database,
  /// so the watches already handed out resubscribe over it (R114).
  final _rebinds = StreamController<void>.broadcast();

  /// Stream of all note changes for reactive UI updates
  Stream<NoteChange> get noteChanges => _noteChangesController.stream;

  /// Stream of changes filtered by folder.
  /// For `moved` events, both the source and target folder receive the event
  /// so subscribers on either side can refresh.
  Stream<NoteChange> noteChangesForFolder(String? folderId) {
    return _noteChangesController.stream.where((change) {
      if (change.folderId == folderId) return true;
      if (change.type == NoteChangeType.moved &&
          change.sourceFolderId == folderId) {
        return true;
      }
      return false;
    });
  }

  NoteRepository({required AppDatabase database}) : _db = database {
    _noteCache = LruCache<String, Note>(maxSize: AppConstants.maxNoteCacheSize);
    _contentCache = LruCache<String, String>(
      maxSize: AppConstants.maxContentCacheSize,
      maxWeight: AppConstants.maxContentCacheCodeUnits,
      weigh: (content) => content.length,
    );
  }

  NoteDao get _noteDao => _db.noteDao;
  ContentChunkDao get _chunkDao => _db.contentChunkDao;

  /// The share facts the notes are flagged against, the folders' own
  /// (`FolderRepository.shareCensus`): one census per database.
  ShareCensus get shareCensus => ShareCensus.of(_db);

  /// Every [ShareCensus.forget] of the database read now, and every
  /// [rebindDatabase] ([ShareCensus.forgottenAcross]), so a page that
  /// outlives an in-process switch keeps hearing its share facts change.
  Stream<void> get shareFactsChanged => ShareCensus.forgottenAcross(
    database: () => _db,
    rebinds: _rebinds.stream,
  );

  /// The ids among [ids] of notes [owner] — the partner — shares with this
  /// account.
  Future<List<String>> partnersAmong(List<String> ids, String owner) =>
      _db.sharedRowDao.sharedAmongOf('notes', owner, ids);

  /// The ids among [ids] of folders [owner] shares — a note's target.
  Future<List<String>> partnersAmongFolders(List<String> ids, String owner) =>
      _db.sharedRowDao.sharedAmongOf('folders', owner, ids);

  /// Whether [folderId] names a live folder.
  Future<bool> isLiveFolder(String folderId) async {
    final folder = await _db.folderDao.getFolderById(folderId);
    return folder != null && !folder.isDeleted;
  }

  /// The live note [id]'s title and whole text, read in one transaction and
  /// cached nowhere — for a copy, which must not take the title of one
  /// version and the text of another, nor keep an empty body for a note
  /// removed between the two. Null for a note that is gone or deleted.
  Future<({String title, String content})?> readWhole(String id) {
    return _db.transaction(() async {
      final note = await _noteDao.getNoteById(id);
      if (note == null || note.isDeleted) return null;
      return (title: note.title, content: await _chunkDao.loadContent(id));
    });
  }

  /// Points this repository at the database a switch opened and drops the
  /// caches, which belonged to the one that closed.
  ///
  /// The object itself survives the switch: the storage service, the search
  /// index, every mounted page and the sync apply hooks resolved it long ago
  /// and listen on [noteChanges], so a replacement registered in its place
  /// would leave all of them writing to a closed database and announcing on
  /// a stream nobody reads (A5 review R100/R101).
  /// The watches handed out before the switch are told last, after the
  /// handle and the caches: each resubscribes over the new database, so a
  /// page mounted before the switch is not left streaming from the closed
  /// one (A6 review R114).
  void rebindDatabase(AppDatabase database) {
    _db = database;
    invalidateAll();
    _rebinds.add(null);
  }

  Future<List<Note>> getNotesByIds(List<String> ids) {
    return _noteDao.getNotesByIds(ids);
  }

  Future<Note?> getNoteById(String id, {bool forceRefresh = false}) async {
    _cleanCacheIfNeeded();

    if (!forceRefresh) {
      final cached = _noteCache.get(id);
      if (cached != null) return cached;
    }

    final note = await _noteDao.getNoteById(id);
    if (note != null) {
      _noteCache.put(id, note);
    }
    return note;
  }

  Future<List<Note>> getNotesByFolder(
    String? folderId, {
    bool forceRefresh = false,
  }) async {
    _cleanCacheIfNeeded();

    if (!forceRefresh && _folderNotesCache.containsKey(folderId)) {
      return _folderNotesCache[folderId]!;
    }

    final notes = await _noteDao.getNotesByFolder(folderId);
    _folderNotesCache[folderId] = notes;

    for (final note in notes) {
      _noteCache.put(note.id, note);
    }

    return notes;
  }

  /// [notOwnedBy] leaves that account's notes out, uncached: only Recent
  /// asks it, and the cache is keyed by folder alone.
  Future<int> getNoteCount(
    String? folderId, {
    bool forceRefresh = false,
    String? notOwnedBy,
  }) async {
    if (notOwnedBy != null) {
      return _noteDao.getNoteCount(folderId, notOwnedBy: notOwnedBy);
    }
    if (!forceRefresh && _countCache.containsKey(folderId)) {
      return _countCache[folderId]!;
    }

    final count = await _noteDao.getNoteCount(folderId);
    _countCache[folderId] = count;
    return count;
  }

  Future<List<Note>> getNotesPaginated({
    String? folderId,
    required int limit,
    required int offset,
    required NoteSortField sortField,
    required bool ascending,
    String? notOwnedBy,
  }) async {
    final notes = await _noteDao.getNotesPaginated(
      folderId: folderId,
      limit: limit,
      offset: offset,
      sortField: sortField,
      ascending: ascending,
      notOwnedBy: notOwnedBy,
    );

    for (final note in notes) {
      _noteCache.put(note.id, note);
    }

    return notes;
  }

  Future<String> loadContent(String noteId, {bool forceRefresh = false}) async {
    if (!forceRefresh) {
      final cached = _contentCache.get(noteId);
      if (cached != null) return cached;
    }

    final content = await _chunkDao.loadContent(noteId);
    _contentCache.put(noteId, content);

    return content;
  }

  /// Content for many notes at once, serving whatever the LRU already holds
  /// and batching the rest into a single chunk read.
  ///
  /// Reads **and** writes `_contentCache`, which is behaviour-preserving: the
  /// N sequential [loadContent] calls this replaces each populated it too.
  ///
  /// A note whose content cannot be decoded is **absent** from the result
  /// rather than present as `''` — the DAO's contract, and the reason a caller
  /// must not paper over a missing key with `?? ''`. [loadContent] throws for
  /// such a note, and callers distinguish "unreadable" from "empty".
  Future<Map<String, String>> loadContentForNotes(List<String> noteIds) async {
    if (noteIds.isEmpty) return const {};

    final result = <String, String>{};
    final missing = <String>[];
    for (final id in noteIds) {
      final cached = _contentCache.get(id);
      if (cached != null) {
        result[id] = cached;
      } else {
        missing.add(id);
      }
    }
    if (missing.isEmpty) return result;

    final loaded = await _chunkDao.loadContentForNotes(missing);
    for (final entry in loaded.entries) {
      _contentCache.put(entry.key, entry.value);
      result[entry.key] = entry.value;
    }
    return result;
  }

  void preloadContent(List<String> noteIds) {
    for (final noteId in noteIds) {
      if (!_contentCache.containsKey(noteId)) {
        _chunkDao.loadContent(noteId).then((content) {
          _contentCache.put(noteId, content);
        });
      }
    }
  }

  bool isContentCached(String noteId) => _contentCache.containsKey(noteId);

  /// [chunkCount] is unused: the DAO stores the number of chunks [content]
  /// is cut into.
  Future<Note> createNote({
    required String folderId,
    required String title,
    required String content,
    required String preview,
    required int contentLength,
    int chunkCount = 0,
    required bool isCompressed,
    ItemLabel label = ItemLabel.none,
  }) async {
    final note = await _noteDao.createNote(
      folderId: folderId,
      title: title,
      preview: preview,
      contentLength: contentLength,
      chunkCount: chunkCount,
      isCompressed: isCompressed,
      label: label,
      content: content,
    );

    _noteCache.put(note.id, note);
    _contentCache.put(note.id, content);
    _invalidateFolderCache(folderId);

    // Emit change event for reactive updates
    _noteChangesController.add(
      NoteChange(
        type: NoteChangeType.created,
        noteId: note.id,
        folderId: folderId,
        note: note,
      ),
    );

    return note;
  }

  /// Repository-level wrapper around [NoteDao.importNote] that mirrors
  /// the cache-and-broadcast bookkeeping done by [createNote]. Kept
  /// distinct so the import path can preserve the originating
  /// timestamps without polluting the normal create surface. [chunkCount]
  /// as in [createNote].
  Future<Note> importNote({
    required String folderId,
    required String title,
    required String content,
    required String preview,
    required int contentLength,
    int chunkCount = 0,
    required bool isCompressed,
    ItemLabel label = ItemLabel.none,
    required DateTime createdAt,
    required DateTime updatedAt,
  }) async {
    final note = await _noteDao.importNote(
      folderId: folderId,
      title: title,
      preview: preview,
      contentLength: contentLength,
      chunkCount: chunkCount,
      isCompressed: isCompressed,
      label: label,
      createdAt: createdAt,
      updatedAt: updatedAt,
      content: content,
    );

    _noteCache.put(note.id, note);
    _contentCache.put(note.id, content);
    _invalidateFolderCache(folderId);

    _noteChangesController.add(
      NoteChange(
        type: NoteChangeType.created,
        noteId: note.id,
        folderId: folderId,
        note: note,
      ),
    );

    return note;
  }

  Future<Note?> updateNote({
    required String id,
    String? title,
    String? preview,
    int? contentLength,
    int? chunkCount,
    bool? isCompressed,
    String? content,
    String? onlyOver,
  }) async {
    final note = await _noteDao.updateNote(
      id: id,
      title: title,
      preview: preview,
      contentLength: contentLength,
      chunkCount: chunkCount,
      isCompressed: isCompressed,
      content: content,
      onlyOver: onlyOver,
    );
    // Only a body the DAO wrote: a refused save must not serve its text.
    if (content != null && note != null) _contentCache.put(id, content);

    if (note != null) {
      _noteCache.put(id, note);
      _invalidateFolderCache(note.folderId);

      // Emit change event for reactive updates
      _noteChangesController.add(
        NoteChange(
          type: NoteChangeType.updated,
          noteId: id,
          folderId: note.folderId,
          note: note,
        ),
      );
    }

    return note;
  }

  Future<void> deleteNote(String noteId) async {
    final note = await getNoteById(noteId);

    await _noteDao.softDeleteNoteWithChunks(noteId);

    _noteCache.remove(noteId);
    _contentCache.remove(noteId);
    if (note != null) {
      _invalidateFolderCache(note.folderId);

      // Emit change event for reactive updates
      _noteChangesController.add(
        NoteChange(
          type: NoteChangeType.deleted,
          noteId: noteId,
          folderId: note.folderId,
        ),
      );
    }
  }

  /// Tombstones a whole selection in one transaction.
  ///
  /// One change event per note still goes out: the search index and the
  /// browser's counts are keyed by note, and a single aggregate event would
  /// leave both guessing which rows moved.
  Future<void> deleteNotes(List<String> noteIds) async {
    if (noteIds.isEmpty) return;
    final existing = await _noteDao.getNotesByIds(noteIds);

    await _noteDao.softDeleteNotesWithChunks(noteIds);

    for (final noteId in noteIds) {
      _noteCache.remove(noteId);
      _contentCache.remove(noteId);
    }
    for (final folderId in {for (final note in existing) note.folderId}) {
      _invalidateFolderCache(folderId);
    }
    for (final note in existing) {
      _noteChangesController.add(
        NoteChange(
          type: NoteChangeType.deleted,
          noteId: note.id,
          folderId: note.folderId,
        ),
      );
    }
  }

  /// Writes one note's colour label, then invalidates the folder it lives in
  /// so the browser's next read sees the new dot.
  Future<Note?> setLabel({
    required String noteId,
    required ItemLabel label,
  }) async {
    final note = await _noteDao.updateNoteLabel(id: noteId, label: label);
    if (note != null) {
      _noteCache.put(noteId, note);
      _invalidateFolderCache(note.folderId);
      _noteChangesController.add(
        NoteChange(
          type: NoteChangeType.labelled,
          noteId: noteId,
          folderId: note.folderId,
          note: note,
        ),
      );
    }
    return note;
  }

  /// Labels a whole selection in one statement, then invalidates every folder
  /// the picked notes live in.
  ///
  /// One change event per note still goes out, for the reason [deleteNotes]
  /// gives: the browser's rows are keyed by note, and a single aggregate
  /// event would leave every subscriber guessing which ones moved.
  Future<int> setLabelForMany({
    required List<String> noteIds,
    required ItemLabel label,
  }) async {
    if (noteIds.isEmpty) return 0;
    final changed = await _noteDao.updateLabelForNotes(
      ids: noteIds,
      label: label,
    );

    for (final noteId in noteIds) {
      _noteCache.remove(noteId);
    }
    final updated = await _noteDao.getNotesByIds(noteIds);
    for (final folderId in {for (final note in updated) note.folderId}) {
      _invalidateFolderCache(folderId);
    }
    for (final note in updated) {
      _noteCache.put(note.id, note);
      _noteChangesController.add(
        NoteChange(
          type: NoteChangeType.labelled,
          noteId: note.id,
          folderId: note.folderId,
          note: note,
        ),
      );
    }
    return changed;
  }

  /// Which colours live notes actually carry, in palette order.
  ///
  /// Deliberately uncached: it is read when a search surface opens or comes
  /// back from a note, which is exactly when a label may just have changed,
  /// and it is one `SELECT DISTINCT` either way.
  Future<List<ItemLabel>> labelsInUse({Set<String>? folderIds}) {
    return _noteDao.labelsInUse(folderIds: folderIds);
  }

  /// The notes wearing one of [labels], newest first — the search surface's
  /// label-only listing.
  ///
  /// Uncached for the reason [labelsInUse] gives, and because the cache here
  /// is keyed by folder: this read crosses folders by design.
  Future<List<Note>> labelledNotes({
    required Set<ItemLabel> labels,
    Set<String>? folderIds,
    required int limit,
  }) {
    return _noteDao.labelledNotes(
      labels: labels,
      folderIds: folderIds,
      limit: limit,
    );
  }

  /// How many notes [labelledNotes] would list without its cap.
  Future<int> countLabelledNotes({
    required Set<ItemLabel> labels,
    Set<String>? folderIds,
  }) {
    return _noteDao.countLabelledNotes(labels: labels, folderIds: folderIds);
  }

  Future<Note?> moveNote({
    required String noteId,
    required String targetFolderId,
  }) async {
    final existing = await getNoteById(noteId);
    final sourceFolderId = existing?.folderId;

    final note = await _noteDao.moveNote(
      id: noteId,
      targetFolderId: targetFolderId,
    );

    if (note != null) {
      _noteCache.put(noteId, note);
      _invalidateFolderCache(sourceFolderId);
      _invalidateFolderCache(targetFolderId);

      _noteChangesController.add(
        NoteChange(
          type: NoteChangeType.moved,
          noteId: noteId,
          folderId: targetFolderId,
          sourceFolderId: sourceFolderId,
          note: note,
        ),
      );
    }

    return note;
  }

  /// Moves a whole selection into [targetFolderId] through
  /// [NoteDao.moveNotes], then announces only the notes that moved.
  ///
  /// The moved rows are read back in one statement and their events go out
  /// back to back, so the browser's per-tick refresh coalesces them into one
  /// read per folder instead of one per note.
  Future<BulkMoveResult> moveNotes({
    required List<String> noteIds,
    required String targetFolderId,
  }) async {
    final result = await _noteDao.moveNotes(noteIds, targetFolderId);
    if (result.moved.isEmpty) return result;

    final moved = await _noteDao.getNotesByIds(result.moved.keys.toList());
    _invalidateFolderCache(targetFolderId);
    for (final source in result.moved.values.toSet()) {
      _invalidateFolderCache(source);
    }
    for (final note in moved) {
      _noteCache.put(note.id, note);
      _noteChangesController.add(
        NoteChange(
          type: NoteChangeType.moved,
          noteId: note.id,
          folderId: targetFolderId,
          sourceFolderId: result.moved[note.id],
          note: note,
        ),
      );
    }
    return result;
  }

  /// Writes the custom order a drag left in [folderId] through
  /// [NoteDao.applyOrder] and announces only the notes whose position
  /// changed, read back in one statement, for the reason [moveNotes] gives.
  Future<void> applyOrder({
    required String folderId,
    required List<String> loadedOrder,
    required bool descending,
    bool windowAtTop = false,
  }) async {
    final changed = await _noteDao.applyOrder(
      folderId: folderId,
      loadedOrder: loadedOrder,
      descending: descending,
      windowAtTop: windowAtTop,
    );
    _invalidateFolderCache(folderId);
    if (changed.isEmpty) return;
    final notes = await _noteDao.getNotesByIds(changed);
    for (final note in notes) {
      _noteCache.put(note.id, note);
      _noteChangesController.add(
        NoteChange(
          type: NoteChangeType.updated,
          noteId: note.id,
          folderId: folderId,
          note: note,
        ),
      );
    }
  }

  Future<List<Note>> searchNotes(String query, {String? folderId}) async {
    return _noteDao.searchNotes(query, folderId: folderId);
  }

  Future<int> searchNotesCount(
    String query, {
    String? folderId,
    String? notOwnedBy,
  }) {
    return _noteDao.searchNotesCount(
      query,
      folderId: folderId,
      notOwnedBy: notOwnedBy,
    );
  }

  /// Indexed uniqueness check. Always hits the database (no cache) because
  /// `_folderNotesCache` may be stale relative to a concurrent write, and
  /// the cost is a single indexed `LIMIT 1` lookup.
  Future<bool> noteTitleExistsInFolder({
    required String folderId,
    required String title,
    String? excludeId,
  }) {
    return _noteDao.noteTitleExistsInFolder(
      folderId: folderId,
      title: title,
      excludeId: excludeId,
    );
  }

  /// Every live note titled [title] (trimmed, ASCII case-insensitive) in any
  /// folder, for the wiki-link resolver. Always hits the database (no cache):
  /// the caches here are keyed by note id ([_noteCache]) and by folder
  /// ([_folderNotesCache], [_countCache]), and neither key can answer a
  /// question asked by title — the cost is a single indexed read.
  Future<List<Note>> getNotesByTitle(String title) {
    return _noteDao.getNotesByTitle(title);
  }

  Future<List<Note>> searchNotesPaginated(
    String query, {
    String? folderId,
    String? notOwnedBy,
    required int limit,
    required int offset,
  }) {
    return _noteDao.searchNotesPaginated(
      query,
      folderId: folderId,
      notOwnedBy: notOwnedBy,
      limit: limit,
      offset: offset,
    );
  }

  Stream<List<Note>> watchNotesByFolder(String? folderId) {
    return restartableStream(
      source: () => _noteDao.watchNotesByFolder(folderId),
      restarts: _rebinds.stream,
    ).map((notes) {
      for (final note in notes) {
        _noteCache.put(note.id, note);
      }
      _folderNotesCache[folderId] = notes;
      return notes;
    });
  }

  Stream<Note?> watchNoteById(String id) {
    return restartableStream(
      source: () => _noteDao.watchNoteById(id),
      restarts: _rebinds.stream,
    ).map((note) {
      if (note != null) {
        _noteCache.put(note.id, note);
      }
      return note;
    });
  }

  Future<List<Note>> getNotesSince(String hlcTimestamp) {
    return _noteDao.getNotesSince(hlcTimestamp);
  }

  /// Drops the caches keyed by [folderId], and always the `null` key with it:
  /// that key holds the count of *every* note, which any write inside any
  /// folder can change. Without this the root browser's "All notes" row would
  /// keep answering with the total from before the write.
  void _invalidateFolderCache(String? folderId) {
    _folderNotesCache.remove(folderId);
    _countCache.remove(folderId);
    _countCache.remove(null);
  }

  void invalidateAll() {
    _noteCache.clear();
    _contentCache.clear();
    _folderNotesCache.clear();
    _countCache.clear();
  }

  /// Tells [noteChanges] about notes a sync pull merged beneath the
  /// repository, so the browser, the search index and an open editor hear of
  /// them as of a local write: each row is re-read (tombstones included), its
  /// cached copy and body dropped first so a listener reads the merged ones,
  /// then announced with `remote` set — `deleted` for a tombstone, `created`
  /// for an id in [inserted], `updated` otherwise, and for an id in
  /// [previousParents] a `moved` from that folder beside it, which the
  /// browser showing the old folder refreshes on.
  ///
  /// A note merged live over its own tombstone is announced as `updated`,
  /// not `created`: every listener treats the two alike, and the row is the
  /// same note with a history, not a new one.
  ///
  /// [bodies] is what the merge wrote, by id, and rides on each announcement
  /// as [NoteChange.remoteContent]: an editor holding the note compares
  /// against that text, never against a re-read here — a local save
  /// committing between the page and this call would answer the re-read with
  /// the user's own text, and the other device's would be gone on both (R4).
  /// Nothing is read back for a body the caller did not carry, which also
  /// keeps a pulled page of hundreds of bodies out of the content LRU (R6).
  ///
  /// Answers which were announced: every one there is a row for. Where the rows
  /// cannot be read — the database closed under the page, as a rename does — it
  /// is all of them, from what the merge handed over ([tombstones], [bodies]):
  /// the page is committed and does not come again, and an editor that never
  /// heard of it would write over what it brought.
  Future<Set<String>> announceMerged(
    List<String> ids, {
    Set<String> inserted = const {},
    Map<String, String> previousParents = const {},
    Map<String, String> bodies = const {},
    Set<String> tombstones = const {},
  }) async {
    if (ids.isEmpty) return const {};
    final List<Note> rows;
    try {
      rows = await _noteDao.getByIdsIncludingDeleted(ids);
    } catch (e, st) {
      debugPrint('[NoteRepository] merged notes not read back: $e\n$st');
      // Which folders they are in is not known.
      invalidateAll();
      for (final id in ids) {
        final isDeleted = tombstones.contains(id);
        _noteChangesController.add(
          NoteChange(
            type: isDeleted ? NoteChangeType.deleted : NoteChangeType.updated,
            noteId: id,
            remote: true,
            remoteContent: isDeleted ? null : bodies[id],
          ),
        );
      }
      return ids.toSet();
    }
    for (final note in rows) {
      final previous = _noteCache.get(note.id);
      _noteCache.remove(note.id);
      _contentCache.remove(note.id);
      _invalidateFolderCache(note.folderId);
      if (previous != null) _invalidateFolderCache(previous.folderId);
      final source = previousParents[note.id];
      if (source != null) _invalidateFolderCache(source);
    }
    for (final note in rows) {
      final source = previousParents[note.id];
      _noteChangesController.add(
        NoteChange(
          type: note.isDeleted
              ? NoteChangeType.deleted
              : inserted.contains(note.id)
              ? NoteChangeType.created
              : NoteChangeType.updated,
          noteId: note.id,
          folderId: note.folderId,
          note: note.isDeleted ? null : note,
          remote: true,
          remoteContent: note.isDeleted ? null : bodies[note.id],
        ),
      );
      if (source != null && !note.isDeleted) {
        _noteChangesController.add(
          NoteChange(
            type: NoteChangeType.moved,
            noteId: note.id,
            folderId: note.folderId,
            sourceFolderId: source,
            note: note,
            remote: true,
          ),
        );
      }
    }
    return {for (final note in rows) note.id};
  }

  /// Tells [noteChanges] about notes that no longer exist here at all — ones
  /// another account shared, removed with their grant — each with the folder
  /// it lay in: [announceMerged] re-reads its rows, and of these nothing is
  /// left to read. Announced as a remote deletion, so a list showing one
  /// drops it and an editor holding one learns it is gone.
  void announceRemoved(Map<String, String> folders) {
    for (final MapEntry(key: id, value: folder) in folders.entries) {
      _noteCache.remove(id);
      _contentCache.remove(id);
      _invalidateFolderCache(folder);
      _noteChangesController.add(
        NoteChange(
          type: NoteChangeType.deleted,
          noteId: id,
          folderId: folder,
          remote: true,
        ),
      );
    }
  }

  /// Tells [noteChanges] about the notes a folder delete tombstoned beneath
  /// this repository (`FolderRepository.deleteFolder`), each with the folder
  /// it lay in — the local twin of [announceRemoved]: dropped from every
  /// cache, or [getNoteById] would keep serving them as live and the editor
  /// could open one, and announced as a local deletion, the way [deleteNotes]
  /// announces a selection.
  void announceCascadeDeleted(Map<String, String> noteFolders) {
    for (final MapEntry(key: id, value: folder) in noteFolders.entries) {
      _noteCache.remove(id);
      _contentCache.remove(id);
      _invalidateFolderCache(folder);
    }
    for (final MapEntry(key: id, value: folder) in noteFolders.entries) {
      _noteChangesController.add(
        NoteChange(type: NoteChangeType.deleted, noteId: id, folderId: folder),
      );
    }
  }

  /// Writes a sync conflict copy inside a pulled page's transaction: stamped
  /// and queued by the DAO like any new note, so it syncs, but nothing cached
  /// and nothing announced — a page that rolls back would leave a listener
  /// told of a row that does not exist. The engine lists the copy among the
  /// page's rows and [announceMerged] announces it once the page committed
  /// (record §3.9, S3c review F10). The body's derived columns are computed
  /// as `NoteStorageService.createNote` computes them.
  Future<Note> createMergedCopy({
    required String folderId,
    required String title,
    required String content,
    ItemLabel label = ItemLabel.none,
  }) {
    return _noteDao.createNote(
      folderId: folderId,
      title: title,
      preview: NoteMetadata.generatePreview(content),
      contentLength: content.length,
      isCompressed: CompressionUtils.shouldCompress(content),
      label: label,
      content: content,
    );
  }

  void _cleanCacheIfNeeded() {
    final now = DateTime.now();
    if (_lastCacheClean == null ||
        now.difference(_lastCacheClean!) > _cacheExpiry) {
      _folderNotesCache.clear();
      _countCache.clear();
      _lastCacheClean = now;
    }
  }

  /// [note] as the surfaces read it, flagged against [shares] — whether it
  /// is the partner's, and which folder's mark shares it when it is the
  /// person's own. Every door into the editor hands it flagged metadata: the
  /// page decides read-only from it before its first frame (§6.13).
  NoteMetadata noteToMetadata(
    Note note, [
    ShareSnapshot shares = ShareSnapshot.nothing,
  ]) {
    final fromPartner = shares.isPartner(note.ownerId);
    return NoteMetadata(
      id: note.id,
      folderId: note.folderId,
      title: note.title,
      preview: note.preview,
      contentLength: note.contentLength,
      chunkCount: note.chunkCount,
      isCompressed: note.isCompressed,
      createdAt: note.createdAt,
      updatedAt: note.updatedAt,
      position: note.position,
      label: ItemLabel.fromStorage(note.label),
      fromPartner: fromPartner,
      sharedThroughFolderId: fromPartner
          ? null
          : shares.sharedThrough(note.folderId),
    );
  }

  /// [noteToMetadata] against the census of this database, read once when
  /// none is held.
  Future<NoteMetadata> flaggedMetadata(Note note) async =>
      noteToMetadata(note, await shareCensus.read());

  /// Dispose resources
  void dispose() {
    _noteChangesController.close();
    _rebinds.close();
  }
}
