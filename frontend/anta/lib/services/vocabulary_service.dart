import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../constants/json_keys.dart';
import '../constants/vocabularies.dart';
import '../database/daos/vocabulary_dao.dart';
import '../database/database.dart';
import '../database/database_lifecycle.dart';
import '../models/vocabulary.dart';
import '../models/vocabulary_item.dart';
import '../models/vocabulary_learning.dart';
import '../models/vocabulary_line.dart';
import '../utils/vocabulary_matcher.dart';
import 'folder_search_service.dart';
import 'settings_service.dart';

/// Owns `vocabularies` / `vocabulary_items` and publishes them to the
/// synchronous [Vocabularies] facade.
///
/// Same shape as [EventTemplateService]: both (small) tables are read once at
/// [getInstance] and republished after every mutation, so the editor resolves
/// suggestions during a keystroke with no `await`.
///
/// All CRDT stamping lives in [VocabularyDao]; this layer never touches
/// `hlcTimestamp` / `deviceId` / `version` / `isDeleted`, and its cache holds
/// live rows only.
class VocabularyService {
  static VocabularyService? _instance;
  static const Uuid _uuid = Uuid();

  late VocabularyDao _dao;
  List<Vocabulary> _cache = const [];

  /// The database this instance was opened on: what is learned is read and
  /// written over it alone, never over the active one (D27).
  late AppDatabase _db;

  /// What was learned of this database's picks, published to [Vocabularies]
  /// after each change; the facade holds this same object.
  VocabularyLearning _learning = VocabularyLearning();

  /// The write of [_learning] in flight, and whether a pick came after the
  /// state it is writing: one write at a time, the latest state last.
  Future<void>? _learningWrite;
  bool _learningDirty = false;

  /// The clock a pick is stamped with.
  @visibleForTesting
  static DateTime Function() clock = DateTime.now;

  /// Whether anything is learned on the database open now: the settings
  /// page's "forget" row is disabled while nothing is. Shared by every
  /// instance, as [changes] is, and false between a reset and the next open.
  static ValueListenable<bool> get hasLearned => _hasLearned;
  static final ValueNotifier<bool> _hasLearned = ValueNotifier(false);

  VocabularyService._();

  /// The open in flight, shared by every caller that arrives before it
  /// finishes: two instances over one database would each hold a learning
  /// and a write loop, and the second's next pick would write over a pick
  /// the first had taken.
  static Future<VocabularyService>? _opening;

  /// Bumped by every [reset]. With [DatabaseLifecycle.generation] it is how
  /// an open tells, past its awaits, that a switch overtook it: this counter
  /// covers a switch that reached [reset], the lifecycle's one that landed
  /// before the first open had registered it.
  static int _generation = 0;

  /// Where [getInstance] takes the active database from, so a test can hand
  /// it one database and, after a switch, another.
  @visibleForTesting
  static Future<AppDatabase> Function() activeDatabase =
      AppDatabase.getInstance;

  static Future<VocabularyService> getInstance() =>
      _openOnce(() => activeDatabase());

  /// Binds the singleton to an arbitrary [AppDatabase], bypassing
  /// [AppDatabase.getInstance]'s `path_provider` lookup and device-id file.
  ///
  /// Exists so tests can exercise the real DAO, the real CRDT stamping and the
  /// real facade against `NativeDatabase.memory()`. Never use it in app code —
  /// the singleton is what the [DatabaseLifecycle] reset contract is built on.
  @visibleForTesting
  static Future<VocabularyService> forTesting(AppDatabase db) =>
      _openOnce(() async => db);

  /// One open at a time, and never one a database switch overtook.
  ///
  /// An overtaken open read the database that was just closed: it publishes
  /// nothing — no lists, no learning, no [changes] event — and registers no
  /// [reset], then opens again over what [database] answers now. Only the
  /// open that settles clears [_opening]: a reset during it may already have
  /// let a newer open take the slot.
  static Future<VocabularyService> _openOnce(
    Future<AppDatabase> Function() database,
  ) {
    final existing = _instance;
    if (existing != null) return Future.value(existing);
    final inFlight = _opening;
    if (inFlight != null) return inFlight;
    late final Future<VocabularyService> opening;
    opening = () async {
      final generation = _generation;
      final lifecycle = DatabaseLifecycle.generation;
      bool overtaken() =>
          generation != _generation ||
          lifecycle != DatabaseLifecycle.generation;

      try {
        final db = await database();
        if (!overtaken()) {
          final service = VocabularyService._()
            .._db = db
            .._dao = db.vocabularyDao;
          await service._load();
          final learning = await _readLearning(db);
          if (!overtaken()) {
            _instance = service;
            Vocabularies.updateCache(service._cache);
            service._publishLearning(learning);
            DatabaseLifecycle.registerResetHandler(reset);
            // A page still showing the lists of the database before a switch
            // hears that another instance answers now.
            _changes.add(null);
            return service;
          }
        }
      } finally {
        if (identical(_opening, opening)) _opening = null;
      }
      return _openOnce(database);
    }();
    return _opening = opening;
  }

  /// Drops the cached singleton and clears the static facade, so terms from a
  /// closed database cannot leak into the suggestion bar before the next
  /// [getInstance] republishes. Invoked by [DatabaseLifecycle].
  static void reset() {
    _generation++;
    _instance = null;
    _opening = null;
    Vocabularies.resetCache();
    _hasLearned.value = false;
  }

  /// Shared by every instance, so a subscription outlives the singleton a
  /// database switch replaces (S4a review L12).
  static final StreamController<void> _changes =
      StreamController<void>.broadcast();

  List<Vocabulary> get vocabularies => _cache;

  /// Fires after the lists were re-read from rows the service did not write
  /// — [reload] after a sync pull, [importData] and [clearAllForImport] after
  /// a restore — so an open vocabularies page shows them; the service's own
  /// writes do not fire it, their callers already refresh (S3c review F12).
  /// It also fires when a new instance — over a switched-to database — takes
  /// the singleton's place, so a listener re-resolves [getInstance] on every
  /// event rather than keeping the instance it subscribed through.
  Stream<void> get changes => _changes.stream;

  /// Re-reads the lists only: the learned value is this device's own, and
  /// reading it again after a pull would put an older value over a pick
  /// still being written.
  Future<void> reload() async {
    await _load();
    _changes.add(null);
  }

  // ── Learning ─────────────────────────────────────────────────────────

  /// Teaches the open instance that [candidate] was picked for
  /// [foldedQuery] (`VocabularyMatcher.foldQuery`, empty for nothing typed),
  /// republishes the usage at once and writes the whole value over the
  /// instance's own database. A no-op while no instance is open — between a
  /// database switch and the next open, a pick belongs to no database.
  static void recordPick(String foldedQuery, VocabularyCandidate candidate) {
    final service = _instance;
    if (service == null) return;
    service._learning.record(foldedQuery, candidate.foldedTerm, clock());
    service._publishLearning(service._learning);
    service._writeLearning();
  }

  /// Empties what the open instance learned: the facade at once, the row
  /// once the write lands. Static, as [recordPick] is, so a handle a later
  /// open replaced cannot delete the row while the open instance keeps the
  /// value and writes it back at its next pick. A no-op while no instance
  /// is open.
  static Future<void> forgetLearning() async {
    final service = _instance;
    if (service == null) return;
    service._publishLearning(VocabularyLearning());
    await service._writeLearning();
  }

  /// Reads the learned value again — after a restore's commit, which may
  /// have written another one. A read that fails keeps what is held.
  ///
  /// A learning write in flight carries the value the restore replaced, and
  /// may land after the read: the value read is then written again behind
  /// it, so nothing of the replaced one is left to write. A pick taken
  /// meanwhile may be lost; the restored value is not. The read is not held
  /// until that write lands: it would read back exactly what the write
  /// carries.
  Future<void> reloadLearning() async {
    final String? raw;
    try {
      raw = await SettingsService.vocabularyLearningOf(_db);
    } catch (e) {
      debugPrint('[VocabularyService] Learning read error: $e');
      return;
    }
    if (!identical(_instance, this)) return;
    _publishLearning(VocabularyLearning.decode(raw));
    if (_learningWrite != null) _learningDirty = true;
  }

  /// [reloadLearning] on the open instance, if one is: a closed one is read
  /// afresh by the next open anyway.
  static Future<void> reloadOpenLearning() async {
    await _instance?.reloadLearning();
  }

  /// What [db] holds, or nothing learned when the read fails: the lists'
  /// own load has the same fallback.
  static Future<VocabularyLearning> _readLearning(AppDatabase db) async {
    try {
      return VocabularyLearning.decode(
        await SettingsService.vocabularyLearningOf(db),
      );
    } catch (e) {
      debugPrint('[VocabularyService] Learning read error: $e');
      return VocabularyLearning();
    }
  }

  /// Holds [learning]; publishes it only from the open instance, so one a
  /// switch has replaced never puts its database's picks into the facade.
  void _publishLearning(VocabularyLearning learning) {
    _learning = learning;
    if (!identical(_instance, this)) return;
    Vocabularies.updateUsage(learning);
    _hasLearned.value = !learning.isEmpty;
  }

  /// Starts the write loop, or marks the state it is writing as stale.
  Future<void> _writeLearning() {
    _learningDirty = true;
    return _learningWrite ??= _drainLearningWrites();
  }

  /// Writes the whole value until no pick came during the last write. A
  /// write that fails — the database closed under it at a switch — is
  /// dropped: the next pick writes everything again, and only ever over
  /// [_db].
  Future<void> _drainLearningWrites() async {
    try {
      while (_learningDirty) {
        _learningDirty = false;
        final value = _learning.isEmpty ? null : _learning.encode();
        try {
          await SettingsService.setVocabularyLearningOf(_db, value);
        } catch (e) {
          debugPrint('[VocabularyService] Learning write error: $e');
        }
      }
    } finally {
      _learningWrite = null;
    }
  }

  /// The learning write in flight, done when the latest state is written.
  @visibleForTesting
  Future<void> get learningWritten => _learningWrite ?? Future<void>.value();

  /// Turns the editor's one-line-per-entry block into a clean list: trimmed,
  /// blank lines dropped, duplicates removed.
  ///
  /// Duplicates are judged **folded**, so "Bench press" typed twice with
  /// different capitalisation collapses to the first spelling — the same
  /// store-verbatim / match-folded rule the suggestion bar uses.
  ///
  /// What is de-duplicated is what the line means, not the line
  /// ([VocabularyLine]): a term by its folded text, a heading by its folded
  /// label, each kind apart, so "Legs" the term survives beside "Legs" the
  /// heading. The first line wins with its tail — `Bench Press ;; bp` after
  /// `Bench Press` is dropped, keywords and all, since one text is one
  /// suggestion. A kept line is stored trimmed and otherwise as typed: the
  /// save diffs by the stored line, so normalising it here would rewrite
  /// lines nobody edited.
  ///
  /// [stored] is the list the editor opened on, and a line of it is never
  /// dropped by what it means — only a repeat of a whole line is. A list
  /// saved by an older build, which de-duplicated by the whole line, or one
  /// a merge filled, can hold two lines that mean one thing now (`Squat` and
  /// `Squat ;; sq`, `;; Legs` and `;;Legs`). The save diffs by the stored
  /// line, so dropping one of them would tombstone its row and move the
  /// version of every line under it, on every device, for a list that was
  /// only opened: a list must survive being opened and saved. Only a line
  /// typed since gives way, to a kept line of the same meaning anywhere in
  /// the list.
  static List<String> parseTerms(
    String raw, {
    Iterable<String> stored = const [],
  }) {
    // The key the stored lines were de-duplicated by when they were saved.
    final storedKeys = {
      for (final line in stored) normalizeForSearch(line.trim()),
    };

    final wholes = <String>{};
    final kept = <({String line, VocabularyLine parsed, bool stored})>[];
    for (final line in const LineSplitter().convert(raw)) {
      final trimmed = line.trim();
      if (trimmed.isEmpty) continue;
      final whole = normalizeForSearch(trimmed);
      if (!wholes.add(whole)) continue;
      kept.add((
        line: trimmed,
        parsed: VocabularyLine.parse(trimmed),
        stored: storedKeys.contains(whole),
      ));
    }

    // A stored line claims its meaning wherever it stands, so a typed line
    // above it gives way as one below it does.
    final terms = <String>{};
    final headings = <String>{};
    for (final entry in kept) {
      if (!entry.stored) continue;
      final seen = entry.parsed.isHeading ? headings : terms;
      seen.add(normalizeForSearch(entry.parsed.text));
    }

    final lines = <String>[];
    for (final entry in kept) {
      if (!entry.stored) {
        final seen = entry.parsed.isHeading ? headings : terms;
        if (!seen.add(normalizeForSearch(entry.parsed.text))) continue;
      }
      lines.add(entry.line);
    }
    return lines;
  }

  /// Renders a term list back into the sheet's editable block, a blank line
  /// before each heading but on the first line (D21), so the text reads as
  /// sections. [parseTerms] drops blank lines, so nothing round-trips
  /// differently.
  static String formatTerms(List<String> terms) {
    final buffer = StringBuffer();
    for (var i = 0; i < terms.length; i++) {
      if (i > 0) {
        buffer.write(VocabularyLine.isHeadingText(terms[i]) ? '\n\n' : '\n');
      }
      buffer.write(terms[i]);
    }
    return buffer.toString();
  }

  Future<Vocabulary> createVocabulary({
    required String name,
    List<String> terms = const [],
    bool isEnabled = true,
    bool byNameOnly = false,
  }) async {
    final id = _uuid.v4();
    final sortOrder = await _dao.nextSortOrder();
    await _dao.upsertVocabulary(
      VocabulariesCompanion(
        id: Value(id),
        name: Value(name.trim()),
        isEnabled: Value(isEnabled),
        sortOrder: Value(sortOrder),
        byNameOnly: Value(byNameOnly),
      ),
    );
    await _dao.saveItems(vocabularyId: id, terms: terms);
    await _load();
    // Read back from this instance's own lists: the facade holds another
    // database's once a switch has replaced it.
    return _cache.where((vocabulary) => vocabulary.id == id).firstOrNull ??
        Vocabulary(
          id: id,
          name: name.trim(),
          isEnabled: isEnabled,
          sortOrder: sortOrder,
          byNameOnly: byNameOnly,
        );
  }

  /// [snapshot] is the term list the editor loaded, passed straight to
  /// [VocabularyDao.saveItems]: a term a pull merged under the open editor is
  /// in neither list and survives the save instead of being tombstoned
  /// everywhere (A1b review R23). A null [byNameOnly] keeps the stored flag,
  /// so a caller that does not show it never writes it.
  Future<void> updateVocabulary({
    required String id,
    required String name,
    required List<String> terms,
    required bool isEnabled,
    bool? byNameOnly,
    List<String>? snapshot,
  }) async {
    await _dao.upsertVocabulary(
      VocabulariesCompanion(
        id: Value(id),
        name: Value(name.trim()),
        isEnabled: Value(isEnabled),
        byNameOnly: Value.absentIfNull(byNameOnly),
      ),
    );
    await _dao.saveItems(vocabularyId: id, terms: terms, snapshot: snapshot);
    await _load();
  }

  /// A list the cache no longer holds is left alone: the upsert takes a
  /// tombstoned row for a new one, so a switch flipped on a page a pull had
  /// already emptied would bring the deleted list back, on every device.
  Future<void> setEnabled(String id, bool isEnabled) async {
    if (!_holds(id)) return;
    await _dao.upsertVocabulary(
      VocabulariesCompanion(id: Value(id), isEnabled: Value(isEnabled)),
    );
    await _load();
  }

  /// Leaves a list the cache no longer holds alone, as [setEnabled] does.
  Future<void> setByNameOnly(String id, bool byNameOnly) async {
    if (!_holds(id)) return;
    await _dao.upsertVocabulary(
      VocabulariesCompanion(id: Value(id), byNameOnly: Value(byNameOnly)),
    );
    await _load();
  }

  bool _holds(String id) => _cache.any((vocabulary) => vocabulary.id == id);

  Future<void> deleteVocabulary(String id) async {
    await _dao.softDeleteVocabularyById(id);
    await _load();
  }

  Future<void> reorder(List<String> orderedIds) async {
    await _dao.reorderVocabularies(orderedIds);
    await _load();
  }

  // ── Cache load ───────────────────────────────────────────────────────

  /// A failed read keeps the lists as they were held and publishes nothing:
  /// an empty cache takes every suggestion away from the editor until the
  /// next reload — and a republish of what this instance holds would, when
  /// the read failed because the database closed under it at a switch, put
  /// the closed database's lists back into the facade the switch had just
  /// cleared. For the same reason only the open instance publishes: a reload
  /// or a mutation finishing on one a switch replaced keeps its lists to
  /// itself.
  Future<void> _load() async {
    try {
      final rows = await _dao.getAllVocabularies();
      final itemRows = await _dao.getAllItems();

      final itemsByVocabulary = <String, List<VocabularyItem>>{};
      for (final row in itemRows) {
        (itemsByVocabulary[row.vocabularyId] ??= <VocabularyItem>[]).add(
          VocabularyItem(
            id: row.id,
            vocabularyId: row.vocabularyId,
            term: row.term,
            sortOrder: row.sortOrder,
          ),
        );
      }

      _cache = List.unmodifiable([
        for (final row in rows)
          Vocabulary(
            id: row.id,
            name: row.name,
            isEnabled: row.isEnabled,
            sortOrder: row.sortOrder,
            byNameOnly: row.byNameOnly,
            items: List.unmodifiable(itemsByVocabulary[row.id] ?? const []),
          ),
      ]);
    } catch (e) {
      debugPrint('[VocabularyService] Load error: $e');
      return;
    }
    if (identical(_instance, this)) Vocabularies.updateCache(_cache);
  }

  // ── Backup export / import ───────────────────────────────────────────

  Future<List<Map<String, dynamic>>> exportData() async {
    final rows = await _dao.getAllVocabularies();
    final itemRows = await _dao.getAllItems();

    final itemsByVocabulary = <String, List<Map<String, dynamic>>>{};
    for (final row in itemRows) {
      (itemsByVocabulary[row.vocabularyId] ??= <Map<String, dynamic>>[]).add({
        'id': row.id,
        'term': row.term,
        'sortOrder': row.sortOrder,
        'createdAtMs': row.createdAt.millisecondsSinceEpoch,
        'updatedAtMs': row.updatedAt.millisecondsSinceEpoch,
        if (row.ownerId != null) 'ownerId': row.ownerId,
      });
    }

    return [
      for (final row in rows)
        {
          'id': row.id,
          'name': row.name,
          'isEnabled': row.isEnabled,
          'byNameOnly': row.byNameOnly,
          'sortOrder': row.sortOrder,
          'createdAtMs': row.createdAt.millisecondsSinceEpoch,
          'updatedAtMs': row.updatedAt.millisecondsSinceEpoch,
          if (row.ownerId != null) 'ownerId': row.ownerId,
          'items': itemsByVocabulary[row.id] ?? const <Map<String, dynamic>>[],
        },
    ];
  }

  /// Replaces every vocabulary with [data]. Malformed rows are skipped, and
  /// counted for the restore to report: a list that cannot be read counts
  /// once, its items with it — a second list under an id already restored
  /// among them, the first kept, as the counters keep theirs; past that, an
  /// `items` that is not a list and each item that cannot be read count one
  /// each, and an item costs only itself. A list row that is not an object
  /// the restore counts itself.
  Future<int> importData(List<dynamic> data) async {
    await _dao.deleteAll();
    var skipped = 0;
    for (final raw in data) {
      if (raw is! Map) continue;
      final map = raw.cast<String, dynamic>();
      try {
        final id = map['id'] as String?;
        final name = map['name'] as String?;
        if (id == null || name == null) {
          skipped++;
          continue;
        }

        final createdMs = map['createdAtMs'] is int
            ? map['createdAtMs'] as int
            : DateTime.now().millisecondsSinceEpoch;
        final updatedMs = map['updatedAtMs'] is int
            ? map['updatedAtMs'] as int
            : createdMs;

        await _dao.importVocabulary(
          VocabulariesCompanion(
            id: Value(id),
            name: Value(name),
            isEnabled: Value(map['isEnabled'] as bool? ?? true),
            // Absent in a backup written before v58: offered everywhere, as
            // every list was then. Anything but `true` reads the same way —
            // a flag that is one tap to set again never costs a list, and
            // its terms with it, the restore.
            byNameOnly: Value(map['byNameOnly'] == true),
            sortOrder: Value(
              map['sortOrder'] is int ? map['sortOrder'] as int : 0,
            ),
            createdAt: Value(_fromMs(createdMs)),
            updatedAt: Value(_fromMs(updatedMs)),
            ownerId: Value(JsonKeys.ownerIdOf(map)),
          ),
        );

        final items = map['items'];
        if (items is! List) {
          if (items != null) skipped++;
          continue;
        }
        for (var i = 0; i < items.length; i++) {
          try {
            final rawItem = items[i];
            if (rawItem is! Map) {
              skipped++;
              continue;
            }
            final itemMap = rawItem.cast<String, dynamic>();
            final term = itemMap['term'] as String?;
            if (term == null || term.trim().isEmpty) {
              skipped++;
              continue;
            }

            final itemCreatedMs = itemMap['createdAtMs'] is int
                ? itemMap['createdAtMs'] as int
                : createdMs;
            final itemUpdatedMs = itemMap['updatedAtMs'] is int
                ? itemMap['updatedAtMs'] as int
                : itemCreatedMs;

            await _dao.importItem(
              VocabularyItemsCompanion(
                id: Value(itemMap['id'] as String? ?? _uuid.v4()),
                vocabularyId: Value(id),
                term: Value(term),
                sortOrder: Value(
                  itemMap['sortOrder'] is int ? itemMap['sortOrder'] as int : i,
                ),
                createdAt: Value(_fromMs(itemCreatedMs)),
                updatedAt: Value(_fromMs(itemUpdatedMs)),
                ownerId: Value(JsonKeys.ownerIdOf(itemMap)),
              ),
            );
          } catch (e) {
            skipped++;
            debugPrint('[VocabularyService] Import item error: $e');
          }
        }
      } catch (e) {
        skipped++;
        debugPrint('[VocabularyService] Import row error: $e');
      }
    }
    await _load();
    _changes.add(null);
    return skipped;
  }

  /// Empties the tables when a backup carries no vocabularies but the caller
  /// still wants the restore to be authoritative.
  Future<void> clearAllForImport() async {
    await _dao.deleteAll();
    await _load();
    _changes.add(null);
  }

  static DateTime _fromMs(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
}
