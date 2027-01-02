import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../constants/calendar_templates.dart';
import '../constants/json_keys.dart';
import '../database/daos/event_template_dao.dart';
import '../database/database.dart';
import '../database/database_lifecycle.dart';
import '../models/calendar_event.dart';
import '../models/event_template.dart';
import '../models/recurrence_rule_codec.dart';

/// Owns `calendar_event_templates` and publishes it to the synchronous
/// [CalendarTemplates] facade.
///
/// Same shape as [CategoryService]: the whole (small) table is loaded once at
/// [getInstance] and republished after every mutation, so the pickers and the
/// editor's chip strip resolve a template during build with no `await`.
///
/// All CRDT stamping lives in [EventTemplateDao]; this layer never touches
/// `hlcTimestamp` / `deviceId` / `version` / `isDeleted`, and its cache holds
/// live templates only.
class EventTemplateService {
  static EventTemplateService? _instance;
  static const Uuid _uuid = Uuid();

  /// The first construction while it is in flight ([EventAlertService]'s
  /// pair), so two callers racing it share one load rather than each
  /// publishing its own.
  static Future<EventTemplateService>? _initializing;

  /// Bumped by every [reset]. With [DatabaseLifecycle.generation] it is how a
  /// construction tells, past each of its awaits, that it has been overtaken:
  /// this counter covers a switch that reached this service (and a restore's
  /// deliberate re-init), the lifecycle's covers a switch that landed before
  /// the construction had registered its handler and so never called [reset]
  /// here at all.
  static int _generation = 0;

  late EventTemplateDao _dao;

  EventTemplateService._();

  static Future<EventTemplateService> getInstance() =>
      _createOnce(AppDatabase.getInstance);

  /// Binds the singleton to an arbitrary [AppDatabase], bypassing
  /// [AppDatabase.getInstance]'s `path_provider` lookup and device-id file.
  ///
  /// Exists so tests can exercise the real DAO, the real CRDT stamping and the
  /// real facade against `NativeDatabase.memory()`. Never use it in app code —
  /// the singleton is what the [DatabaseLifecycle] reset contract is built on.
  @visibleForTesting
  static Future<EventTemplateService> forTesting(AppDatabase db) =>
      _createOnce(() async => db);

  /// One construction at a time, and never one a database switch overtook.
  ///
  /// A construction the switch overtook read the database that was just
  /// closed, so it discards itself and hands its caller the one the new
  /// database installs — otherwise [_instance] would hold a dead handle for
  /// the rest of the session and every picker would read through it.
  static Future<EventTemplateService> _createOnce(
    Future<AppDatabase> Function() open,
  ) {
    final existing = _instance;
    if (existing != null) return Future.value(existing);
    final pending = _initializing;
    if (pending != null) return pending;
    late final Future<EventTemplateService> creating;
    creating = () async {
      final generation = _generation;
      final lifecycle = DatabaseLifecycle.generation;
      bool overtaken() =>
          generation != _generation ||
          lifecycle != DatabaseLifecycle.generation;

      Future<EventTemplateService> restart() async {
        if (identical(_initializing, creating)) _initializing = null;
        final service = await _createOnce(open);
        // This construction may already have published the closing
        // database's templates on its way through `_load`.
        CalendarTemplates.updateCache(service._cache);
        return service;
      }

      try {
        final db = await open();
        if (overtaken()) return await restart();
        final service = EventTemplateService._();
        service._dao = db.eventTemplateDao;
        await service._load();
        if (overtaken()) return await restart();
        _instance = service;
        DatabaseLifecycle.registerResetHandler(reset);
        // A page still showing the templates of the database before a switch
        // hears that another instance answers now.
        _changes.add(null);
        return service;
      } finally {
        if (identical(_initializing, creating)) _initializing = null;
      }
    }();
    return _initializing = creating;
  }

  /// Republishes the facade after `CategoryService.deleteCategory`'s cascade
  /// moved this table's rows onto the fallback in SQL
  /// ([EventAlertService.refreshAfterCategoryRemoval]'s pair): the picker and
  /// the templates page both resolve a template's category at build time, and
  /// a cached row still naming the dead id goes on stamping it onto every
  /// event built from it.
  ///
  /// Waits for a construction still in flight rather than missing it, and
  /// never starts one: with no instance there is no cache to be stale.
  static Future<void> refreshAfterCategoryRemoval() => _reloadLive();

  /// Re-reads after a pull merged template rows, on
  /// [refreshAfterCategoryRemoval]'s terms: a pull never constructs the
  /// service, since the next [getInstance] reads the merged table anyway.
  static Future<void> refreshAfterSync() => _reloadLive();

  static Future<void> _reloadLive() async {
    var service = _instance;
    final pending = _initializing;
    if (service == null && pending != null) {
      try {
        service = await pending;
      } catch (_) {
        // That construction's failure is its own caller's to report; with no
        // instance there is nothing published to refresh.
      }
    }
    await service?.reload();
  }

  /// Drops the cached singleton and clears the static facade, so templates
  /// from a closed database cannot leak into the pickers before the next
  /// [getInstance] republishes. Invoked by [DatabaseLifecycle].
  static void reset() {
    _generation++;
    _instance = null;
    _initializing = null;
    CalendarTemplates.resetCache();
  }

  List<EventTemplate> _cache = const [];

  List<EventTemplate> get templates => _cache;

  /// Shared by every instance, so a subscription outlives the singleton a
  /// database switch replaces (`VocabularyService.changes`' pair).
  static final StreamController<void> _changes =
      StreamController<void>.broadcast();

  /// Fires after the templates were re-read from rows the service did not
  /// write — a pull, a category's removal, a restore — so an open templates
  /// page shows them; its own writes do not fire it, their callers already
  /// refresh. It also fires when a new instance takes the singleton's place,
  /// so a listener asks [getInstance] on every event rather than keeping the
  /// instance it subscribed through.
  Stream<void> get changes => _changes.stream;

  Future<void> reload() async {
    await _load();
    _changes.add(null);
  }

  /// A failed read keeps the templates as they were held and publishes
  /// nothing: an empty list reads as "no templates saved" in every picker
  /// until the next reload — and a republish of what this instance holds
  /// would, when the read failed because the database closed under it at a
  /// switch, put the closed database's templates back into the facade the
  /// switch had just cleared.
  Future<void> _load() async {
    try {
      final rows = await _dao.getAll();
      _cache = List.unmodifiable(rows.map(_rowToTemplate));
    } catch (e) {
      debugPrint('[EventTemplateService] Load error: $e');
      return;
    }
    CalendarTemplates.updateCache(_cache);
  }

  /// Creates a template, appending it to the end of the display order.
  ///
  /// The id on [draft] is ignored — a create always mints a fresh one, so a
  /// caller reusing a form model cannot overwrite an existing template by
  /// accident. Returns the stored template, read back through [_load] so the
  /// caller sees exactly what persisted.
  ///
  /// Throws `SharedRowException` for a draft in a category another account
  /// shares with this one ([EventTemplateDao.upsertTemplate]): nothing is
  /// stored, so there is no template to hand back.
  Future<EventTemplate> create(EventTemplate draft) async {
    final id = _uuid.v4();
    await _dao.upsertTemplate(
      _toCompanion(
        draft,
        idOverride: id,
        sortOrder: await _dao.nextSortOrder(),
      ),
    );
    await _load();
    return CalendarTemplates.byId(id) ?? draft;
  }

  Future<void> updateTemplate(EventTemplate template) async {
    await _dao.upsertTemplate(_toCompanion(template));
    await _load();
  }

  Future<void> deleteTemplate(String id) async {
    await _dao.softDeleteById(id);
    await _load();
  }

  // ── Backup export / import ───────────────────────────────────────────

  /// Live templates only, without CRDT identity. Backups are not a sync
  /// channel: identity is regenerated on restore.
  Future<List<Map<String, dynamic>>> exportData() async {
    final rows = await _dao.getAll();
    return [
      for (final row in rows)
        {
          'id': row.id,
          'name': row.name,
          'category': row.category,
          'sortOrder': row.sortOrder,
          'ruleKind': row.ruleKind,
          'rulePayload': row.rulePayload,
          'startMinute': row.startMinute,
          'durationMinutes': row.durationMinutes,
          'description': row.description,
          'iconKey': row.iconKey,
          'colorValue': row.colorValue,
          'tintIcon': row.tintIcon,
          'priority': row.priority,
          'retroactive': row.retroactive,
          'countOccurrences': row.countOccurrences,
          'countStyle': row.countStyle,
          'tracksPresence': row.tracksPresence,
          'assumeAbsent': row.assumeAbsent,
          'perOccurrenceDescriptions': row.perOccurrenceDescriptions,
          'createdAtMs': row.createdAt.millisecondsSinceEpoch,
          'updatedAtMs': row.updatedAt.millisecondsSinceEpoch,
          if (row.ownerId != null) 'ownerId': row.ownerId,
        },
    ];
  }

  /// Wipe-then-reinsert, mirroring [CalendarEventService.importData]. Audit
  /// timestamps are preserved from the backup; identity is stamped fresh by
  /// the DAO, so a tombstone never round-trips a restore. Malformed rows are
  /// skipped so one bad entry cannot hide the rest, and counted: the return
  /// is how many object rows were skipped, for the restore to report.
  Future<int> importData(List<dynamic> data) async {
    await _dao.deleteAll();
    // Parsed first, written once (**5.1**): the per-row `try` still guards
    // parsing, but the write is one batched transaction instead of one
    // awaited insert — and one WAL commit — per archived row.
    final companions = <EventTemplatesCompanion>[];
    var skipped = 0;
    for (final raw in data) {
      if (raw is! Map) continue;
      final map = raw.cast<String, dynamic>();
      try {
        final id = map['id'];
        final name = map['name'];
        final category = map['category'];
        if (id is! String || name is! String || category is! String) {
          skipped++;
          continue;
        }
        final now = DateTime.now();
        final createdAtMs = map['createdAtMs'];
        final updatedAtMs = map['updatedAtMs'];
        companions.add(
          EventTemplatesCompanion(
            id: Value(id),
            name: Value(name),
            category: Value(category),
            sortOrder: Value(_intOr(map['sortOrder'], 0)),
            ruleKind: Value(
              map['ruleKind'] is String
                  ? map['ruleKind'] as String
                  : RecurrenceCodec.kOneTime,
            ),
            rulePayload: Value(map['rulePayload'] as String?),
            startMinute: Value(map['startMinute'] as int?),
            durationMinutes: Value(map['durationMinutes'] as int?),
            description: Value(map['description'] as String?),
            iconKey: Value(map['iconKey'] as String?),
            colorValue: Value(map['colorValue'] as int?),
            tintIcon: Value(_boolOr(map['tintIcon'], true)),
            priority: Value(
              _intOr(
                map['priority'],
                kDefaultEventPriority,
              ).clamp(kMinEventPriority, kMaxEventPriority),
            ),
            retroactive: Value(_boolOr(map['retroactive'], false)),
            countOccurrences: Value(_boolOr(map['countOccurrences'], false)),
            countStyle: Value(
              map['countStyle'] is String
                  ? map['countStyle'] as String
                  : OccurrenceCountStyle.numbered.name,
            ),
            tracksPresence: Value(_boolOr(map['tracksPresence'], false)),
            assumeAbsent: Value(_boolOr(map['assumeAbsent'], false)),
            perOccurrenceDescriptions: Value(
              _boolOr(map['perOccurrenceDescriptions'], false),
            ),
            createdAt: Value(
              createdAtMs is int
                  ? DateTime.fromMillisecondsSinceEpoch(createdAtMs)
                  : now,
            ),
            updatedAt: Value(
              updatedAtMs is int
                  ? DateTime.fromMillisecondsSinceEpoch(updatedAtMs)
                  : now,
            ),
            ownerId: Value(JsonKeys.ownerIdOf(map)),
          ),
        );
      } catch (e) {
        skipped++;
        debugPrint('[EventTemplateService] Import row error: $e');
      }
    }
    await _dao.importAll(companions);
    await reload();
    return skipped;
  }

  /// Clears every template. Used when restoring a backup that carried
  /// categories but no template key: the category import wipes and reinserts,
  /// so keeping the previous database's templates would strand them against a
  /// category id space that no longer exists.
  Future<void> clearAllForImport() async {
    await _dao.deleteAll();
    await reload();
  }

  static int _intOr(Object? value, int fallback) =>
      value is int ? value : fallback;

  static bool _boolOr(Object? value, bool fallback) =>
      value is bool ? value : fallback;

  EventTemplate _rowToTemplate(EventTemplateRow row) {
    return EventTemplate(
      id: row.id,
      name: row.name,
      categoryId: row.category,
      rule: RecurrenceCodec.decode(row.ruleKind, row.rulePayload),
      time: _decodeTime(row.startMinute, row.durationMinutes),
      description: row.description,
      iconKey: row.iconKey,
      colorValue: row.colorValue,
      tintIcon: row.tintIcon,
      priority: row.priority.clamp(kMinEventPriority, kMaxEventPriority),
      retroactive: row.retroactive,
      countOccurrences: row.countOccurrences,
      countStyle: OccurrenceCountStyle.values.firstWhere(
        (style) => style.name == row.countStyle,
        orElse: () => OccurrenceCountStyle.numbered,
      ),
      tracksPresence: row.tracksPresence,
      assumeAbsent: row.assumeAbsent,
      perOccurrenceDescriptions: row.perOccurrenceDescriptions,
      sortOrder: row.sortOrder,
    );
  }

  /// Mirrors `CalendarEventService._decodeTime`: a null or out-of-range start
  /// minute means all-day, and a non-positive duration means "no end".
  static EventTime? _decodeTime(int? startMinute, int? durationMinutes) {
    if (startMinute == null) return null;
    if (startMinute < EventTime.minStartMinute ||
        startMinute >= EventTime.minutesPerDay) {
      return null;
    }
    final duration = (durationMinutes != null && durationMinutes > 0)
        ? durationMinutes
        : null;
    return EventTime(startMinute: startMinute, durationMinutes: duration);
  }

  EventTemplatesCompanion _toCompanion(
    EventTemplate template, {
    String? idOverride,
    int? sortOrder,
  }) {
    final time = template.time;
    return EventTemplatesCompanion(
      id: Value(idOverride ?? template.id),
      name: Value(template.name),
      category: Value(template.categoryId),
      sortOrder: Value(sortOrder ?? template.sortOrder),
      ruleKind: Value(RecurrenceCodec.kindOf(template.rule)),
      rulePayload: Value(RecurrenceCodec.payloadOf(template.rule)),
      startMinute: Value(time?.startMinute),
      durationMinutes: Value(time?.durationMinutes),
      description: Value(template.description),
      iconKey: Value(template.iconKey),
      colorValue: Value(template.colorValue),
      tintIcon: Value(template.tintIcon),
      priority: Value(template.priority),
      retroactive: Value(template.retroactive),
      countOccurrences: Value(template.countOccurrences),
      countStyle: Value(template.countStyle.name),
      tracksPresence: Value(template.tracksPresence),
      assumeAbsent: Value(template.assumeAbsent),
      perOccurrenceDescriptions: Value(template.perOccurrenceDescriptions),
    );
  }
}
