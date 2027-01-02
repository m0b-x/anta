import 'dart:ui' show Locale, PlatformDispatcher;

import 'package:flutter/foundation.dart' show debugPrint, visibleForTesting;
import 'package:get_it/get_it.dart';

import '../../database/database.dart';
import '../../l10n/app_localizations.dart';
import '../../models/item_label.dart';
import '../../models/share_notice.dart';
import '../../repositories/folder_repository.dart';
import '../../repositories/note_repository.dart';
import '../alert_scheduler.dart';
import '../auth_service.dart';
import '../calendar_check_service.dart';
import '../calendar_event_service.dart';
import '../category_profile_service.dart';
import '../category_service.dart';
import '../chart_service.dart';
import '../counter_service.dart';
import '../event_alert_service.dart';
import '../event_digest_service.dart';
import '../event_occurrence_service.dart';
import '../event_presence_service.dart';
import '../event_skip_service.dart';
import '../event_template_service.dart';
import '../filter_preset_service.dart';
import '../note_storage_service.dart';
import '../overview_view_service.dart';
import '../pairing_gateway.dart';
import '../pairing_service.dart';
import '../settings_service.dart';
import '../share_service.dart';
import '../vocabulary_service.dart';
import 'conflict_copy_title.dart';
import 'open_note_registry.dart';
import 'sync_apply_hooks.dart';
import 'sync_table_binding.dart';

/// What one run merged into the calendar's tables, as [AppSyncApplyHooks]
/// heard it page by page: the tables whose rows changed — null when no page
/// was heard, and the reload then runs whole, as it did before it knew — and
/// the ids of the `calendar_events` rows among them.
typedef CalendarPullScope = ({Set<String>? tables, Set<String> eventIds});

/// The production [SyncApplyHooks]: what a pulled page does to the caches,
/// the change streams, the calendar, the alert planner and the counters
/// (record §3.5).
///
/// Every target is resolved per call, never held: the database-bound
/// singletons are rebuilt after a database switch, and an instance kept here
/// would answer for the closed one. Each cache effect runs on its own guard,
/// so one failing service — the alert scheduler on a build without a
/// gateway — is logged and the others still run; the conflict copy and the
/// language it is titled in do not.
class AppSyncApplyHooks implements SyncApplyHooks {
  final NoteRepository Function() _notes;
  final FolderRepository Function() _folders;
  final NoteStorageService Function() _noteStorage;
  final Future<CounterService> Function() _counters;
  final Future<void> Function(CalendarPullScope scope) _reloadCalendar;
  final Future<void> Function() _reloadAlerts;
  final Future<void> Function() _reconcileAlerts;
  final Future<bool> Function() _reportDigestOrCheckNotifies;
  final Future<void> Function() _reloadVocabularies;
  final Future<void> Function() _reloadCharts;
  final Future<void> Function() _refreshShareMarks;
  final Future<Set<String>> Function(Set<String> eventIds) _armedEvents;
  final Future<Set<String>> Function() _sharedCategories;
  final Future<PairEnding> Function(String? endedPair) _pairEnding;
  final void Function(ShareNotice notice) _notify;
  final Future<AppLocalizations> Function() _strings;
  final bool Function(String noteId) _editorClaimsFiling;
  final DateTime Function() _now;
  final bool Function() _checksLive;

  /// The strings a copy filed by this page would take, resolved in
  /// [beforePage] — outside the page's transaction, which is the only place
  /// a database-bound singleton may be reached from (R104) — and cleared in
  /// [afterPage], and again at every page's [beforePage]: a notes page that
  /// halted or threw never reaches [afterPage] (review X-14). Null only
  /// outside a notes page: a resolve that fails there fails the page.
  AppLocalizations? _pageStrings;

  /// The notes whose copy an open editor claimed in the page now merging. Each
  /// leaves by the announcement of its change or by a release, so that a claim
  /// never outlasts the page it was made in ([OpenNoteRegistry]).
  final Set<String> _claimed = {};

  /// The tables this run's pages changed rows in, and the event ids among
  /// them, gathered by [afterPage] and spent and cleared by [afterRun]: the
  /// calendar reloads what the run touched, never the whole calendar for one
  /// row (scalability record §5.6, S14).
  final Set<String> _runTables = {};
  final Set<String> _runEventIds = {};

  /// The table whose [beforePage] has not had its [afterPage] yet. Only a page
  /// announced in such a pair is gathered: the puller's re-filed notes come
  /// with no [beforePage] of their own — after the run was told, or after a
  /// run that changed nothing and so was never told at all — and belong to
  /// no run, so they never widen the next one.
  String? _openPage;

  /// Whether a checks' service was live as the open `calendar_checks` page
  /// was announced, read in [beforePage] — before its transaction, the last
  /// moment a service cannot yet hold the page's rows — and spent by its
  /// [afterPage]. Null outside such a page.
  bool? _checksLiveAsOpened;

  /// Whether a `calendar_checks` page this run gathered opened with no
  /// checks' service live; gathered and spent with [_runTables], so it lives
  /// exactly as long as the run's tables do and the next run never sees it.
  bool _runChecksOpenedUnread = false;

  /// The defaults are the app's own targets; a test passes its in-memory
  /// repositories and recorders in their place.
  AppSyncApplyHooks({
    NoteRepository Function()? notes,
    FolderRepository Function()? folders,
    NoteStorageService Function()? noteStorage,
    Future<CounterService> Function()? counters,
    Future<void> Function(CalendarPullScope scope)? reloadCalendar,
    Future<void> Function()? reloadAlerts,
    Future<void> Function()? reconcileAlerts,
    Future<bool> Function()? reportDigestOrCheckNotifies,
    Future<void> Function()? reloadVocabularies,
    Future<void> Function()? reloadCharts,
    Future<void> Function()? refreshShareMarks,
    Future<Set<String>> Function(Set<String> eventIds)? armedEvents,
    Future<Set<String>> Function()? sharedCategories,
    Future<PairEnding> Function(String? endedPair)? pairEnding,
    void Function(ShareNotice notice)? notify,
    Future<AppLocalizations> Function()? strings,
    bool Function(String noteId)? editorClaimsFiling,
    DateTime Function()? now,
    bool Function()? checksLive,
  }) : _notes = notes ?? GetIt.I.get<NoteRepository>,
       _folders = folders ?? GetIt.I.get<FolderRepository>,
       _noteStorage = noteStorage ?? GetIt.I.get<NoteStorageService>,
       _counters = counters ?? CounterService.getInstance,
       _reloadCalendar = reloadCalendar ?? _appReloadCalendar,
       _reloadAlerts = reloadAlerts ?? _appReloadAlerts,
       _reconcileAlerts = reconcileAlerts ?? _appReconcileAlerts,
       _reportDigestOrCheckNotifies =
           reportDigestOrCheckNotifies ?? _appReportDigestOrCheckNotifies,
       _reloadVocabularies = reloadVocabularies ?? _appReloadVocabularies,
       _reloadCharts = reloadCharts ?? _appReloadCharts,
       _refreshShareMarks = refreshShareMarks ?? _appRefreshShareMarks,
       _armedEvents = armedEvents ?? _appArmedEvents,
       _sharedCategories = sharedCategories ?? _appSharedCategories,
       _pairEnding = pairEnding ?? _appPairEnding,
       _notify = notify ?? ShareService.notify,
       _strings = strings ?? _appStrings,
       _editorClaimsFiling =
           editorClaimsFiling ?? OpenNoteRegistry.claimsConflictFiling,
       _now = now ?? DateTime.now,
       _checksLive = checksLive ?? _appChecksLive;

  /// The hooks of the check that runs with the app closed
  /// (`SyncEngine.awayFromApp`, `docs/cloud-shared-freshness.md` §6): the
  /// app's own in everything but two. [notify] takes what the read would
  /// have told the person, since nobody listens there; and who ended a pair
  /// is asked with no pairing service built ([pairEndingRead]) — that
  /// isolate must be one call short of nothing that follows a pair.
  AppSyncApplyHooks.awayFromApp({
    required void Function(ShareNotice notice) notify,
  }) : this(notify: notify, pairEnding: pairEndingRead);

  /// What an unbind that removed the rows another account shared runs
  /// (`SyncBindingService.onSharedRowsRemoved`): the screens reload as after
  /// a pull that removed them, and the alert pass that follows the calendar
  /// reload takes what was armed on them off the platform at once — "Stop
  /// syncing" leaves no later run to do it (share surfaces D31). No leave
  /// notice: the act was the person's own, and its confirmation said so.
  static Future<void> afterSharedRowsRemoved() =>
      AppSyncApplyHooks().afterRun(const {
        SyncInvalidation.notes,
        SyncInvalidation.folders,
        SyncInvalidation.calendar,
        SyncInvalidation.alerts,
      });

  /// What the app reloads when a check's run may have written behind it —
  /// it took the app for dead and read the share from an isolate of its own
  /// (`SharedRefreshApp.caughtUp`). Which tables it touched is unknown
  /// here, so everything a shared read can touch is read again whole: the
  /// note and folder caches are dropped, the share marks and the whole
  /// event store reloaded with the alert services, and an alert pass
  /// follows. One event-store load and one pass, after a stall of the main
  /// isolate long enough to miss three pings — never on an ordinary resume.
  static Future<void> afterWritesBehindTheApp() =>
      AppSyncApplyHooks().afterRun(const {
        SyncInvalidation.notes,
        SyncInvalidation.folders,
        SyncInvalidation.shareMarks,
        SyncInvalidation.calendar,
        SyncInvalidation.alerts,
      });

  @override
  Future<void> beforePage(String table) async {
    _pageStrings = null;
    _openPage = table;
    _checksLiveAsOpened = table == _checksTable ? _checksLive() : null;
    if (table == 'counters' || table == 'counter_values') {
      await _guard('counter flush', () async => (await _counters()).flush());
    }
    if (table == 'notes') {
      _releaseClaims();
      // Unguarded, unlike the cache effects: a language that cannot be read
      // must fail the page here, before its transaction opens, or
      // [fileConflictCopy] would reach a database-bound singleton from
      // inside it — the read R104 exists to move out (A7 review R139). The
      // page is merged again on the next run, so nothing is lost.
      _pageStrings = await _strings();
    }
  }

  @override
  void pageRolledBack(String table) {
    if (table == 'notes') _releaseClaims();
  }

  void _releaseClaims() {
    final claimed = _claimed.toList();
    _claimed.clear();
    claimed.forEach(OpenNoteRegistry.release);
  }

  @override
  Future<void> afterPage(String table, List<SyncAppliedRow> rows) {
    if (table != 'notes') return _applyPage(table, rows);
    return OpenNoteRegistry.whileAnnouncing(() async {
      try {
        await _applyPage(table, rows);
      } finally {
        // Left are those nothing was announced for.
        _releaseClaims();
      }
    }, notes: {for (final row in rows) row.rowKey});
  }

  Future<void> _applyPage(String table, List<SyncAppliedRow> rows) async {
    // The page is over, and so is what its language was resolved for: a
    // locale changed since would otherwise be served from here until the
    // next notes page (A7 review R147).
    if (table == 'notes') _pageStrings = null;
    final paired = _openPage == table;
    _openPage = null;
    final checksLiveAsOpened = _checksLiveAsOpened;
    _checksLiveAsOpened = null;
    final changed = [
      for (final row in rows)
        if (row.result == MergeResult.inserted ||
            row.result == MergeResult.applied)
          row,
    ];
    if (changed.isEmpty) return;
    if (paired) {
      _runTables.add(table);
      if (table == _eventsTable) {
        _runEventIds.addAll([for (final row in changed) row.rowKey]);
      }
      if (table == _checksTable && checksLiveAsOpened == false) {
        _runChecksOpenedUnread = true;
      }
    }
    // Rows that are gone outright cannot be re-read for where they stood,
    // which is how the announcements below place a change: they are told
    // apart, with the parent their removal recorded.
    final gone = {
      for (final row in changed)
        if (row.gone) row.rowKey: row.previousParent,
    };
    if (gone.isNotEmpty) {
      switch (table) {
        case 'notes':
          await _guard('note removals', () async {
            final folders = {
              for (final MapEntry(key: id, value: folder) in gone.entries)
                id: ?folder,
            };
            _notes().announceRemoved(folders);
            _claimed.removeAll(folders.keys);
          });
        case 'folders':
          await _guard(
            'folder removals',
            () async => _folders().announceRemoved(gone),
          );
      }
      changed.removeWhere((row) => row.gone);
      if (changed.isEmpty) return;
    }
    final ids = [for (final row in changed) row.rowKey];
    final inserted = {
      for (final row in changed)
        if (row.result == MergeResult.inserted) row.rowKey,
    };
    final previousParents = {
      for (final row in changed)
        if (row.moved) row.rowKey: row.previousParent,
    };
    switch (table) {
      case 'notes':
        await _guard('note changes', () async {
          final announced = await _notes().announceMerged(
            ids,
            inserted: inserted,
            previousParents: {
              for (final MapEntry(key: id, value: folder)
                  in previousParents.entries)
                id: ?folder,
            },
            bodies: {for (final row in changed) row.rowKey: ?row.content},
            tombstones: {
              for (final row in changed)
                if (row.tombstone) row.rowKey,
            },
          );
          // The editor hears of these a turn later: a release would come first.
          _claimed.removeAll(announced);
        });
      case 'folders':
        await _guard(
          'folder changes',
          () => _folders().announceMerged(
            ids,
            inserted: inserted,
            previousParents: previousParents,
          ),
        );
      case 'counters' || 'counter_values':
        // Right after the page, not at the end of the run: a tap between the
        // two was flushed over the merged count (S3c review H1). reload()
        // keeps the taps still pending and fires CounterService.changes,
        // which the counter blocs follow.
        await _guard(
          'counter reload',
          () async => (await _counters()).reload(),
        );
    }
  }

  @override
  Future<void> afterRun(
    Set<SyncInvalidation> touched, {
    SharedReadChanges shared = SharedReadChanges.none,
  }) async {
    // Spent here, so the next run gathers from its own pages; a page
    // announced after this one without its own `beforePage` (the re-filed
    // notes) is gathered by none. A category that left the hidden set
    // brings back events no page named: the run's tables then read as
    // unknown, which reloads the event cache whole.
    final CalendarPullScope scope = (
      tables: _runTables.isEmpty || touched.contains(SyncInvalidation.unhidden)
          ? null
          : Set.unmodifiable(_runTables),
      eventIds: Set.unmodifiable(_runEventIds),
    );
    final checksOpenedUnread = _runChecksOpenedUnread;
    _runTables.clear();
    _runEventIds.clear();
    _runChecksOpenedUnread = false;
    _openPage = null;
    _checksLiveAsOpened = null;
    // Asked first: the reconcile below cancels what was armed on them.
    final leftArmed = await _leftArmed(shared.left);
    if (touched.contains(SyncInvalidation.notes)) {
      await _guard('note cache', () async => _notes().invalidateAll());
    }
    if (touched.contains(SyncInvalidation.folders)) {
      await _guard('folder cache', () async => _folders().invalidateAll());
    }
    // Before the calendar reload, whose signal tells the bloc the event
    // cache is current: the reload patches only the rows the pages named.
    if (touched.contains(SyncInvalidation.shareMarks)) {
      await _guard('share marks', _refreshShareMarks);
    }
    final notifiedBefore = await _checksNotifiedBefore(
      scope.tables,
      openedUnread: checksOpenedUnread,
    );
    if (touched.contains(SyncInvalidation.calendar)) {
      await _guard('calendar reload', () => _reloadCalendar(scope));
    } else if (touched.contains(SyncInvalidation.alerts)) {
      // The calendar reload already re-read the alert services.
      await _guard('alert reload', _reloadAlerts);
    }
    if ((touched.contains(SyncInvalidation.calendar) ||
            touched.contains(SyncInvalidation.alerts)) &&
        (notifiedBefore || await _replans(scope.tables))) {
      await _guard('alert reconcile', _reconcileAlerts);
    }
    // The counters reloaded after their own pages; the values of notes a pull
    // deleted are swept by the puller after a complete pull, not here.
    if (touched.contains(SyncInvalidation.vocabularies)) {
      await _guard('vocabulary reload', _reloadVocabularies);
    }
    // After the notes: a chart's page reads its points from their text, and
    // a chart list refilled before them would read what the pull replaced.
    if (touched.contains(SyncInvalidation.charts)) {
      await _guard('chart reload', _reloadCharts);
    }
    // Last, once the calendar holds what they name: a listener that opens
    // the Sharing page finds the rows.
    if (leftArmed.isNotEmpty) {
      await _guard('share notice', () async {
        final ending = await _endingOf(shared.endedPair);
        // A pair I ended took them: my own act, which its confirmation
        // spoke for (D30).
        if (shared.endedPair != null && !ending.byPartner) return;
        _notify(ShareLeftWithAlert(leftArmed, partnerName: ending.name));
      });
    }
    if (shared.categoryIds.isNotEmpty || shared.events.isNotEmpty) {
      await _guard('share notice', () async {
        final arrived = await _arrived(shared);
        if (!arrived.isEmpty) _notify(arrived);
      });
    }
  }

  /// The partner's events in [left] that an alert of this person's was
  /// armed on (D23); none when the registrations cannot be read — a notice
  /// missed costs less than a run failed.
  Future<List<ShareNoticeEvent>> _leftArmed(List<SharedEventLeave> left) async {
    if (left.isEmpty) return const [];
    try {
      final armed = await _armedEvents({for (final event in left) event.id});
      return [
        for (final event in left)
          if (armed.contains(event.id)) (id: event.id, title: event.title),
      ];
    } catch (error, stack) {
      debugPrint('[AppSyncApplyHooks] armed alerts not read: $error\n$stack');
      return const [];
    }
  }

  /// Who ended [endedPair] and the partner's name (D35). One that cannot
  /// be told is nobody's: an ended pair's leaves go unsaid then, as the
  /// pairing's own ended notice does, and an un-share's are said with
  /// "your partner".
  Future<PairEnding> _endingOf(String? endedPair) async {
    try {
      return await _pairEnding(endedPair);
    } catch (error, stack) {
      debugPrint('[AppSyncApplyHooks] pair ending not read: $error\n$stack');
      return (byPartner: false, name: null);
    }
  }

  /// What arrived, as the person is told it: every category newly held,
  /// and only the events shared one by one — an event whose category the
  /// partner shares, newly or before, came with it. The categories shared
  /// are read only when an event's category is not one of [shared]'s own.
  Future<ShareArrived> _arrived(SharedReadChanges shared) async {
    final newCategories = shared.categoryIds.toSet();
    final loose = [
      for (final event in shared.events)
        if (!newCategories.contains(event.category)) event,
    ];
    final categories = loose.isEmpty
        ? const <String>{}
        : await _sharedCategories();
    return ShareArrived(
      categoryIds: shared.categoryIds,
      events: [
        for (final event in loose)
          if (!categories.contains(event.category))
            (id: event.id, title: event.title),
      ],
    );
  }

  /// Whether this run's rows can change what the alert planner arms: every
  /// calendar row can, except a presence mark and a category's profile, which
  /// only a report digest's words and a check's verdict read, and a check,
  /// which arms only while one notifies — those re-plan under
  /// `AlertScheduler.reportDigestOrCheckNotifies`, the rule the scheduler, a
  /// local mark and a local write of a check apply. A run whose tables are
  /// unknown re-plans, as every run did.
  Future<bool> _replans(Set<String>? tables) async {
    if (tables == null || !tables.every(_underTheRule)) return true;
    return _ruleHolds();
  }

  /// [_replans]' rule as it stood before this run's reload, for a run that
  /// merged checks: a check that stopped notifying — its last notice off,
  /// paused, deleted on another device — needs the pass that takes its
  /// notice down, which a rule read only after the reload would not ask. A
  /// local write of a check asks on either side of the write alike.
  ///
  /// With no checks' service live as a checks page opened ([openedUnread]),
  /// or none live now, the answer is "notified", never read: a service built
  /// after that page's transaction opened — the Checks page opened mid-sync,
  /// a backup, a cold start's first pull, the first after a database
  /// switch — loaded the merged rows and would call them "before", leaving a
  /// silenced check's notice armed until the next launch or resume pass.
  Future<bool> _checksNotifiedBefore(
    Set<String>? tables, {
    required bool openedUnread,
  }) async {
    if (tables == null ||
        !tables.contains(_checksTable) ||
        !tables.every(_underTheRule)) {
      return false;
    }
    if (openedUnread || !_checksLive()) return true;
    return _ruleHolds();
  }

  /// An answer that cannot be read re-plans: a pass too many costs time, a
  /// pass too few a stale digest or notice.
  Future<bool> _ruleHolds() async {
    try {
      return await _reportDigestOrCheckNotifies();
    } catch (error, stack) {
      debugPrint(
        '[AppSyncApplyHooks] report digest or notifying check read failed: '
        '$error\n$stack',
      );
      return true;
    }
  }

  /// Files the losing text as a new note through
  /// `NoteRepository.createMergedCopy`, which stamps and queues it like any
  /// local note, so the other devices receive it too, but caches and
  /// announces nothing: the engine announces the returned id after the page
  /// committed. It keeps the loser's folder and label and takes the folder's
  /// next free position under D3's title ([conflictCopyTitle]). A folder
  /// deleted meanwhile — the same pull may have tombstoned it — would hide
  /// the copy with it, so the copy goes to the nearest live ancestor, else
  /// the root (`folderId` empty, the wire's own default).
  ///
  /// Files nothing when an open editor claims the copy ([OpenNoteRegistry]):
  /// that page files the *arriving* body as the copy and its next save puts
  /// the live text back on the row, so one conflict leaves the one copy D3
  /// promises rather than two — this one would hold an intermediate autosave
  /// the live text supersedes (record §3.9, R99). A claim, not a question
  /// about the page's state: this runs inside the merge's transaction and
  /// the editor acts only once it committed, so an answer re-derived there
  /// could differ from the one acted on here (A7 review R129).
  ///
  /// An [SyncNoteConflict.incoming] copy is never asked about: the merge kept
  /// the local row, so an open page hears of no change to its note and its
  /// text stays; the text that lost is one it never showed, and the copy
  /// reaches it as any other inserted note. Asking would latch a claim the
  /// page then files on with nothing to file (scalability record S8).
  ///
  /// Safe inside the page's transaction, so a copy that fails can roll the
  /// page back: it only reads and writes this database (the folders, the
  /// title check, the insert — drift nests the insert as a savepoint) and
  /// touches no UI; the language was resolved in [beforePage], outside it.
  /// Unguarded, unlike the cache effects: a failure must reach the engine,
  /// or the losing text would be gone without a trace.
  @override
  Future<String?> fileConflictCopy(SyncNoteConflict conflict) async {
    final loser = conflict.loser;
    if (!conflict.incoming && _editorClaimsFiling(loser.id)) {
      _claimed.add(loser.id);
      return null;
    }
    final storage = _noteStorage();
    // Past the cache: a folder merged as deleted earlier in this run is still
    // cached as live until [afterRun], and this read runs inside the page's
    // transaction, so it must not cache what it reads either.
    final folderId = await _folders().nearestLiveFolderId(loser.folderId);
    // [beforePage] resolved them; the fallback is the call that came without
    // a page at all, never one inside this transaction (R139).
    final strings = _pageStrings ?? await _strings();
    final now = _now();
    var title = conflictCopyTitle(strings, loser.title, now);
    for (
      var n = 2;
      await storage.noteTitleExistsInFolder(folderId: folderId, title: title);
      n++
    ) {
      title = conflictCopyTitle(strings, loser.title, now, copy: n);
    }
    final copy = await _notes().createMergedCopy(
      folderId: folderId,
      title: title,
      content: conflict.loserContent,
      label: ItemLabel.fromStorage(loser.label),
    );
    return copy.id;
  }

  Future<void> _guard(String what, Future<void> Function() effect) async {
    try {
      await effect();
    } catch (error, stack) {
      debugPrint('[AppSyncApplyHooks] $what failed: $error\n$stack');
    }
  }

  static const _eventsTable = 'calendar_events';

  /// A check's own table: it arms only its own notices, so it re-plans under
  /// the rule beside the two below (see [_replans]).
  static const _checksTable = 'calendar_checks';

  /// The two tables whose rows arm nothing (see [_replans]).
  static const _reportOnlyTables = {
    'calendar_event_absences',
    'calendar_category_profiles',
  };

  static bool _underTheRule(String table) =>
      table == _checksTable || _reportOnlyTables.contains(table);

  /// Every table the calendar reload has a service for. The checks are
  /// among them so a run that merged one reloads the check service alone,
  /// never the event cache whole.
  static const _calendarTables = {
    'calendar_categories',
    'calendar_category_profiles',
    'calendar_event_templates',
    _eventsTable,
    'calendar_event_occurrences',
    'calendar_event_absences',
    'calendar_event_skips',
    'calendar_event_alerts',
    'calendar_category_alerts',
    'event_digests',
    _checksTable,
    'calendar_filter_presets',
    'overview_views',
  };

  /// The tables of the other cache classes, which the calendar reload has no
  /// service for. A table in neither set is one added since, and the reload
  /// runs whole rather than miss it.
  static const _otherTables = {
    'notes',
    'folders',
    'counters',
    'counter_values',
    'vocabularies',
    'vocabulary_items',
  };

  /// The calendar services whose tables the run touched, in the record's
  /// order — categories and templates before the events that name them, the
  /// day rows after — each on its own guard, then the signal a bloc already
  /// showing the calendar reloads on, announced `cacheCurrent` when the
  /// events step left the event cache current, so the bloc does not read the
  /// store a second time.
  ///
  /// Categories reload on every calendar run: the reload seeds the built-in
  /// categories, the only path that seeds them after a bind. The events step
  /// patches the merged ids into a loaded cache
  /// ([CalendarEventService.applyMerged]). The profiles, templates, filter
  /// presets and overview views reload only a live instance: nothing has
  /// read them otherwise, and the next `getInstance` reads the merged table.
  /// A run whose tables are unknown, or that holds a table neither set
  /// names, reloads every service and the whole event cache, as every run
  /// did before the hooks knew.
  static Future<void> _appReloadCalendar(CalendarPullScope scope) async {
    final heard = scope.tables;
    final tables =
        heard != null &&
            heard.every(
              (t) => _calendarTables.contains(t) || _otherTables.contains(t),
            )
        ? heard
        : null;
    bool touched(String table) => tables == null || tables.contains(table);
    var eventsCurrent = true;
    await _reloadEach({
      'categories': () async => (await CategoryService.getInstance()).reload(),
      if (touched('calendar_category_profiles'))
        'profiles': CategoryProfileService.refreshAfterSync,
      if (touched('calendar_event_templates'))
        'templates': EventTemplateService.refreshAfterSync,
      if (touched(_eventsTable))
        'events': () async {
          eventsCurrent = false;
          eventsCurrent = tables == null
              ? await CalendarEventService.refreshAfterSync()
              : await CalendarEventService.applyMerged(scope.eventIds);
        },
      if (touched('calendar_event_occurrences'))
        'occurrences': () async =>
            (await EventOccurrenceService.getInstance()).reload(),
      if (touched('calendar_event_absences'))
        'presence': () async =>
            (await EventPresenceService.getInstance()).reload(),
      if (touched('calendar_event_skips'))
        'skips': () async => (await EventSkipService.getInstance()).reload(),
      if (touched('calendar_event_alerts') ||
          touched('calendar_category_alerts'))
        'alerts': () async => (await EventAlertService.getInstance()).reload(),
      if (touched('event_digests'))
        'digests': () async =>
            (await EventDigestService.getInstance()).reload(),
      if (touched(_checksTable))
        'checks': () async =>
            (await CalendarCheckService.getInstance()).reload(),
      if (touched('calendar_filter_presets'))
        'filter presets': FilterPresetService.refreshAfterSync,
      if (touched('overview_views'))
        'overview views': OverviewViewService.refreshAfterSync,
    });
    CalendarEventService.notifyExternalChange(
      cacheCurrent: eventsCurrent,
      eventsMerged: touched(_eventsTable),
    );
  }

  /// The alert services and the checks, then the same signal the calendar
  /// reload ends on: an alerts-only pull arms new alerts, and an open
  /// calendar page or Alerts hub would otherwise keep the badges it was
  /// built with until an unrelated change forced an emit — the phone ringing
  /// for something the screen does not show (R78). The event cache is
  /// untouched by an alert row or a check, so the signal vouches for it.
  static Future<void> _appReloadAlerts() async {
    await _reloadEach({
      'alerts': () async => (await EventAlertService.getInstance()).reload(),
      'digests': () async => (await EventDigestService.getInstance()).reload(),
      'checks': () async => (await CalendarCheckService.getInstance()).reload(),
    });
    CalendarEventService.notifyExternalChange(cacheCurrent: true);
  }

  /// [AlertScheduler.reportDigestOrCheckNotifies] over loaded digest and
  /// check facades: each is read once and stays published, so this is a
  /// facade read on every run after the first.
  static Future<bool> _appReportDigestOrCheckNotifies() async {
    await EventDigestService.getInstance();
    await CalendarCheckService.getInstance();
    return AlertScheduler.reportDigestOrCheckNotifies;
  }

  static bool _appChecksLive() => CalendarCheckService.isLive;

  static Future<void> _reloadEach(
    Map<String, Future<void> Function()> reloads,
  ) async {
    for (final MapEntry(key: what, value: reload) in reloads.entries) {
      try {
        await reload();
      } catch (error) {
        debugPrint('[AppSyncApplyHooks] $what reload failed: $error');
      }
    }
  }

  static Future<void> _appReconcileAlerts() async {
    final scheduler = await AlertScheduler.getInstance();
    await scheduler.reconcileAll(AlertReconcileReason.sync);
  }

  static Future<void> _appReloadVocabularies() async =>
      (await VocabularyService.getInstance()).reload();

  static Future<void> _appReloadCharts() async =>
      (await ChartService.getInstance()).reload();

  /// The two caches that hold a share mark of the person's own rows; each
  /// refreshes only a live instance, so a calendar nobody opened stays
  /// unread.
  static Future<void> _appRefreshShareMarks() => _reloadEach({
    'category marks': CategoryService.refreshShareMarks,
    'event marks': CalendarEventService.refreshShareMarks,
  });

  static Future<Set<String>> _appArmedEvents(Set<String> eventIds) async =>
      armedEventsIn(await AppDatabase.getInstance(), eventIds);

  /// Which of [eventIds] an alert of [db] is still armed for — the rule
  /// `ShareService.armedOnPartner` counts by: one that already rang is
  /// not what a leave takes off.
  @visibleForTesting
  static Future<Set<String>> armedEventsIn(
    AppDatabase db,
    Set<String> eventIds,
  ) => AlertScheduler.eventsWithAlertAhead(db, eventIds);

  /// [PairingService.endingOf] — the pairing of this database, resolved as
  /// the account closer resolves it.
  static Future<PairEnding> _appPairEnding(String? endedPair) async {
    final pairing = await PairingService.getInstance(
      GetIt.I<AuthService>(),
      GetIt.I<PairingGateway>(),
    );
    return pairing.endingOf(endedPair);
  }

  /// [_appPairEnding] as one read, over the same identity and gateway and
  /// the open database's settings ([PairingService.endingRead]).
  static Future<PairEnding> pairEndingRead(String? endedPair) async =>
      PairingService.endingRead(
        endedPair,
        auth: GetIt.I<AuthService>(),
        gateway: GetIt.I<PairingGateway>(),
        settings: await SettingsService.getInstance(),
      );

  /// Every category the partner shares with this database now: their own
  /// held here and the built-ins they share.
  static Future<Set<String>> _appSharedCategories() async {
    final db = await AppDatabase.getInstance();
    final owner = await db.sharedRowDao.owner();
    if (owner == null) return const {};
    return db.sharedRowDao.sharedCategoryIds(owner);
  }

  /// The app's stored language, else the device's when it is one of ours,
  /// else English — the `alertGatewayStrings` shape, for a surface with no
  /// `BuildContext`.
  static Future<AppLocalizations> _appStrings() async {
    String? stored;
    try {
      stored = await (await SettingsService.getInstance()).getLocaleCode();
    } catch (error) {
      debugPrint('[AppSyncApplyHooks] stored language not read: $error');
    }
    for (final code in [
      stored,
      PlatformDispatcher.instance.locale.languageCode,
    ]) {
      if (code == null) continue;
      final supported = AppLocalizations.supportedLocales.any(
        (locale) => locale.languageCode == code,
      );
      if (supported) return lookupAppLocalizations(Locale(code));
    }
    return lookupAppLocalizations(const Locale('en'));
  }
}
