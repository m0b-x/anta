part of 'sync_engine.dart';

/// The reader's side of a share (`docs/cloud-sharing-foundations.md` §5,
/// §6): the rows the bound account's partner shares with it, read into the
/// same tables as the person's own under that partner's `owner_id`, kept
/// true to the owner's copy, and removed when they stop being shared.
///
/// A second, smaller pull, after a run's own pull and drain. Nothing here
/// may hurt that run: a failure of this read is logged and tried again
/// later, never a failure or a pause of the account's own sync — the rules
/// this depends on may not be deployed yet, a pair may end between two
/// calls. So its calls are not counted as the run's, which would let a
/// read of the pair end the run's back-off or lift its quota pause, and
/// its rows are not in the run's report. Only a halt goes through, since it
/// ends the run itself.
class _SharedReader {
  _SharedReader(this._e);

  final SyncEngine _e;

  /// The bindings of the shareable tables, parents first.
  late final List<SyncTableBinding<Object>> _tables = [
    for (final table in sharedTables) ?_e._bindingFor(table),
  ];

  /// How often a note that waits for its text is asked for on its own
  /// before it is left to the daily read ([_retryWaiting]): an hour of
  /// polls. A space that does not name the pair mostly does so again within
  /// minutes; one that never will must not cost a read a poll for good.
  static const int waitingTries = 12;

  /// The shared notes that wait for their text, by note id, as stored under
  /// [SyncDao.keySharedWaiting]: loaded by each [read].
  Map<String, ({int tries, SyncSpaceRef space})> _waiting = const {};

  /// What this [read] changed that a person is told of, gathered as its
  /// writes commit and handed to the hooks with its invalidations
  /// ([_changes]). Known from what the writes return — a merge
  /// that inserted, a removal that read its rows — so a page costs a read of
  /// its own only for what no write can say afterwards: the titles of the
  /// live events its tombstones delete, and the built-ins shared before it.
  final List<String> _newCategories = [];
  final List<SharedEventArrival> _newEvents = [];
  final Map<String, String> _left = {};

  /// The pair whose share this [read] forgot whole, read before it went:
  /// who ended it decides whether its leaves are told ([SharedReadChanges
  /// .endedPair]).
  String? _endedPair;

  /// Whether a read may go on: the app is in front, or the run was asked to
  /// read while it is away ([SyncEngine.readSharedWhileAway]) — a leave cuts
  /// every other read before its next page.
  bool get _inReach => _e._foreground || _e._awayRead;

  /// Reads what the partner of [bound]'s account shares with it — when
  /// there may be anything to read or to remove, and a read is due.
  ///
  /// An account that never paired, shares nothing and holds no shared row
  /// asks nothing: three local reads, no call. Otherwise the pair is asked
  /// of the server, and that answer drives three things:
  ///
  /// - **this account's own marks** follow it — every mark of a pair that
  ///   is not the account's is cleared (decision c), so a share never
  ///   outlives its pair on the owner's side either;
  /// - **the shared rows held** are removed, all of them, when there is no
  ///   pair any more or it is another one;
  /// - **each shareable table** is read from its cursor, and again from the
  ///   start, with what is no longer returned removed, when the server
  ///   counts fewer shared rows than this device holds — or once a day
  ///   whatever it counts.
  ///
  /// [asked]: the user asked for this run, which reads now whatever the
  /// interval says.
  Future<void> read(SyncBinding bound, {required bool asked}) async {
    _e._sharedReadFoundNoPartner = false;
    final source = _e._partners;
    // With no partner source nothing can ever be read: not owed.
    if (source == null) return _e._awayReadSettled();
    if (!_inReach) return;
    final db = _e._db;
    final touched = <SyncInvalidation>{};
    var stamps = false;
    // Every table read to its end, or nothing left to read: what the
    // Sharing page dates its "Updated" by.
    var completed = false;
    // The server or this device could not answer: the page's "Could not
    // check". A read the leave cut is neither this nor completed.
    var failed = false;
    // Past the never-paired return: only then is there a read to fail —
    // an account that never paired is never told "Could not check".
    var paired = false;
    // What a caller that asked while away is still owed
    // ([SyncEngine.awayReadOwed]): the read was cut, or failed for a cause
    // that passes by itself.
    var owed = false;
    try {
      final uid = bound.accountUid;
      final holder = await db.sharedRowDao.owner();
      if (holder == null &&
          !await db.syncDao.anyShareMark() &&
          !await source.pairedLocally(uid)) {
        _e._sharedReadPaired = false;
        return;
      }
      paired = true;
      _e._sharedReadPaired = true;
      if (!asked && !await _due(SyncDao.keySharedReadAt, _interval)) return;
      stamps = true;
      final partner = await source.activePartner(uid);
      await _e._checkHalt(bound);
      await _keepMarks(partner, touched);
      final forget =
          holder != null &&
          (partner == null ||
              holder != partner.partnerUid ||
              await db.syncDao.getValue(SyncDao.keySharedPair) !=
                  partner.pairId);
      if (forget) await _forget(touched);
      // Another pair's choices are not this one's: a built-in the new
      // partner shares must not start hidden by the old one's.
      if (forget || partner == null) {
        await _keepHiddenShared(touched, shared: const {});
      }
      if (partner == null) {
        _e._sharedReadFoundNoPartner = true;
        completed = true;
        return;
      }
      if (await db.sharedRowDao.owner() == null) {
        await db.sharedRowDao.begin(
          owner: partner.partnerUid,
          pair: partner.pairId,
          boundUid: uid,
        );
      }
      _waiting = await _storedWaiting();
      final whole =
          await _readsNewerWireNow() ||
          await _due(SyncDao.keySharedFullAt, SyncEngine.fullPullInterval);
      var complete = true;
      for (final table in _tables) {
        if (table is NotesBinding && !whole) {
          await _retryWaiting(bound, partner, table, touched);
        }
        final read = await _readTable(
          bound,
          partner,
          table,
          whole: whole,
          touched: touched,
        );
        if (!read) {
          complete = false;
          owed = true;
          break;
        }
      }
      await _keepHiddenShared(touched);
      if (whole && complete) {
        await db.syncDao.setValue(
          SyncDao.keySharedFullAt,
          '${_e._now().millisecondsSinceEpoch}',
        );
      }
      completed = complete;
    } on _Halted {
      stamps = false;
      rethrow;
    } on SyncGatewayException catch (error) {
      // Offline, the next run asks again; anything else waits the interval
      // out — rules not deployed yet answer the same every time.
      stamps = paired && error.failure != SyncGatewayFailure.offline;
      failed = paired;
      owed = error.failure.healsByItself;
      debugPrint('[SyncEngine] shared rows not read: $error');
    } catch (error, stack) {
      failed = paired;
      owed = SyncGatewayFailure.unknown.healsByItself;
      _warn('reading shared rows failed: $error\n$stack');
    } finally {
      // Only the read of a run that carries an away read answers for it: a
      // run in flight when that read was asked for is not the one that
      // makes it.
      // And only for the asks that run carries: another's stays raised.
      if (_e._awayRead && !owed) _e._awayReadSettled();
      if (stamps || failed) {
        try {
          final at = '${_e._now().millisecondsSinceEpoch}';
          if (stamps) await db.syncDao.setValue(SyncDao.keySharedReadAt, at);
          if (completed) {
            await db.syncDao.setValue(SyncDao.keySharedReadOkAt, at);
          }
          if (failed) {
            await db.syncDao.setValue(SyncDao.keySharedReadFailedAt, at);
          }
        } catch (error, stack) {
          _warn('the shared read was not stamped: $error\n$stack');
        }
      }
      // Before the hooks' pass: a read made to its end is what lets that
      // pass plan the check from now.
      if (completed) SyncEngine.onSharedReadCompleted?.call();
      await _e._puller.notifyRun(touched, shared: _changes());
    }
  }

  /// What [read] gathered, spent here so the next read starts empty: an
  /// event that arrived and left within the one read never was here for
  /// the person.
  SharedReadChanges _changes() {
    final endedPair = _endedPair;
    _endedPair = null;
    if (_newCategories.isEmpty && _newEvents.isEmpty && _left.isEmpty) {
      return SharedReadChanges.none;
    }
    final changes = SharedReadChanges(
      endedPair: endedPair,
      categoryIds: List.unmodifiable(_newCategories),
      events: List.unmodifiable([
        for (final event in _newEvents)
          if (!_left.containsKey(event.id)) event,
      ]),
      left: List.unmodifiable([
        for (final MapEntry(key: id, value: title) in _left.entries)
          (id: id, title: title),
      ]),
    );
    _newCategories.clear();
    _newEvents.clear();
    _left.clear();
    return changes;
  }

  /// How long a shared read is not repeated unasked: each one asks the
  /// server for the pair, a page and a count per shareable table.
  static const Duration _interval = SyncEngine.sharedReadInterval;

  /// Whether the time stored under [key] is at least [interval] old, or
  /// absent, or ahead of the clock.
  Future<bool> _due(String key, Duration interval) async {
    final at = int.tryParse(await _e._db.syncDao.getValue(key) ?? '');
    if (at == null) return true;
    final age = _e._now().difference(DateTime.fromMillisecondsSinceEpoch(at));
    return age >= interval || age.isNegative;
  }

  /// Whether this build now reads the wire it once skipped documents of
  /// ([SyncDao.keySharedNewerWire]) — the app was updated since — in which
  /// case the mark is spent and every table is read again from the start:
  /// the cursor passed those documents, and nothing else brings them back.
  Future<bool> _readsNewerWireNow() async {
    final dao = _e._db.syncDao;
    final skipped = int.tryParse(
      await dao.getValue(SyncDao.keySharedNewerWire) ?? '',
    );
    if (skipped == null || skipped > _e._schema) return false;
    await dao.deleteValue(SyncDao.keySharedNewerWire);
    return true;
  }

  /// Clears this account's own marks of every pair but [partner]'s — all of
  /// them when it has none. Stamped writes, queued like any edit: the
  /// documents under them are sent again private by the next drain. The
  /// caches are told apart ([SyncInvalidation.shareMarks]): no page names
  /// the rows whose marks went.
  Future<void> _keepMarks(
    SharePartner? partner,
    Set<SyncInvalidation> touched,
  ) async {
    final db = _e._db;
    if (!await db.syncDao.anyShareMark()) return;
    final cleared = await db.folderDao.clearSharesExcept(partner?.pairId);
    if (cleared == 0) return;
    touched
      ..add(SyncInvalidation.folders)
      ..add(SyncInvalidation.calendar)
      ..add(SyncInvalidation.shareMarks);
  }

  /// Takes out of the person's hidden categories (`shareHiddenCategories`,
  /// §6.4 of `docs/cloud-share-surfaces-roadmap.md`) every id the partner
  /// no longer shares — [shared], else what this database holds as shared
  /// now — so a category shared again starts shown (D11), and a partner's
  /// event shared singly in a category that left is drawn again. Here,
  /// after the read, because every way a share ends passes through it: a
  /// category un-shared or deleted, a built-in's record gone, the pair
  /// ended. One statement when nothing is hidden. A setting of this phone,
  /// never a synced row.
  ///
  /// The read, the prune and the write are one transaction, as
  /// `ShareService`'s switch is: a switch flipped between the two would
  /// otherwise be written over. A failure here is logged and leaves the set
  /// as it stood — it is not the read's, whose stamps say what it did.
  Future<void> _keepHiddenShared(
    Set<SyncInvalidation> touched, {
    Set<String>? shared,
  }) async {
    final db = _e._db;
    try {
      if ((await SettingsService.shareHiddenCategoriesOf(db)).isEmpty) return;
      final pruned = await db.transaction(() async {
        final hidden = await SettingsService.shareHiddenCategoriesOf(db);
        if (hidden.isEmpty) return false;
        final Set<String> held;
        if (shared != null) {
          held = shared;
        } else {
          final owner = await db.sharedRowDao.owner();
          held = owner == null
              ? const {}
              : await db.sharedRowDao.sharedCategoryIds(owner);
        }
        final kept = hidden.intersection(held);
        if (kept.length == hidden.length) return false;
        await SettingsService.setShareHiddenCategoriesOf(db, kept);
        return true;
      });
      if (!pruned) return;
      // The calendar reload re-reads the catalogue, and the events whole:
      // one shared singly in a category that left was out of the cache, and
      // no page of this read names it.
      touched
        ..add(SyncInvalidation.calendar)
        ..add(SyncInvalidation.unhidden);
    } catch (error, stack) {
      _warn('the hidden categories were not pruned: $error\n$stack');
    }
  }

  /// Removes every shared row this database holds and tells the caches.
  Future<void> _forget(Set<SyncInvalidation> touched) async {
    _endedPair = await _e._db.syncDao.getValue(SyncDao.keySharedPair);
    final removed = await _e._db.sharedRowDao.removeAll();
    _waiting = const {};
    _left.addAll(removed.eventTitles);
    await announce(removed, touched);
  }

  /// Tells the screens of shared rows that were removed here — by this
  /// reader, or by the own pull making room for a row of the person's own
  /// (`SharedRowDao.evict`) — and of the shared folders that moved to the
  /// top level for it. Each removed row is announced as gone, with where it
  /// stood: nothing is left to read it back from, and an open list would
  /// otherwise go on showing it until the app is started again.
  ///
  /// Every one of them, a row that gave way to one of the person's own
  /// under the same key included: the own pull calls this before its page,
  /// so the page's "created" for the own row follows "gone" — and an editor
  /// open on the shared note learns it is gone before a save could write
  /// the partner's text into the person's own note.
  ///
  /// Each table is announced as a page of its own, so a calendar table
  /// reaches the scope the run's reload reads.
  Future<void> announce(
    SharedRemovals removals,
    Set<SyncInvalidation> touched,
  ) async {
    // The catalogue and the events re-read the set that went.
    if (removals.hiddenCleared) touched.add(SyncInvalidation.calendar);
    for (final MapEntry(key: table, value: gone) in removals.gone.entries) {
      // A row of the person's own held back under one of these may land now.
      if (gone.isNotEmpty) _e._puller._sharedRemoved = true;
      final rows = [
        for (final row in gone)
          SyncAppliedRow(
            rowKey: row.key,
            result: MergeResult.applied,
            tombstone: true,
            gone: true,
            previousParent: row.parent,
          ),
      ];
      if (rows.isEmpty) continue;
      final binding = _e._bindingFor(table);
      if (binding != null) touched.add(binding.invalidation);
      try {
        await _e._hooks.beforePage(table);
        await _e._hooks.afterPage(table, rows);
      } catch (error, stack) {
        _warn('announcing the removed shared $table failed: $error\n$stack');
      }
    }
    if (removals.placed.isEmpty) return;
    touched.add(SyncInvalidation.folders);
    try {
      await _e._hooks.afterPage('folders', [
        for (final id in removals.placed)
          SyncAppliedRow(
            rowKey: id,
            result: MergeResult.applied,
            tombstone: false,
            moved: true,
          ),
      ]);
    } catch (error, stack) {
      _warn('announcing the placed shared folders failed: $error\n$stack');
    }
  }

  /// Reads [table]'s shared rows; false when the app left the foreground
  /// before its end.
  ///
  /// From the cursor first. Then the server is asked how many rows are
  /// shared (decision f): fewer than this device holds means some left —
  /// a mark cleared, a row moved out, a cloud copy deleted — which no query
  /// can report, so the table is read again from the start and what is no
  /// longer returned is removed. [whole] reads it that way at once.
  ///
  /// A read from the start is exact for a row that stays shared: its
  /// document is at its old place in the order until a push of it commits
  /// and at a later one from then on, so a walk that had not reached the
  /// old place meets the new one.
  ///
  /// A count the server refuses or cannot answer — an index still building,
  /// most likely — skips this table's look for rows that left and nothing
  /// else: the tables after it are still read, and the daily read from the
  /// start finds what left.
  Future<bool> _readTable(
    SyncBinding bound,
    SharePartner partner,
    SyncTableBinding<Object> table, {
    required bool whole,
    required Set<SyncInvalidation> touched,
  }) async {
    final db = _e._db;
    final name = table.table;
    var fromStart = whole;
    while (true) {
      final seen = fromStart ? <String>{} : null;
      final complete = await _readPages(
        bound,
        partner,
        table,
        seen: seen,
        touched: touched,
      );
      if (!complete) return false;
      if (seen != null) {
        final removed = await db.sharedRowDao.removeAbsent(
          name,
          partner.partnerUid,
          seen,
        );
        _left.addAll(removed.eventTitles);
        await announce(removed, touched);
        if (table is NotesBinding) await _stopWaitingExcept(seen);
        return true;
      }
      await _e._checkHalt(bound);
      final int shared;
      try {
        shared = await _e._gateway.sharedCount(
          name,
          pair: partner.pairId,
          owner: partner.partnerUid,
        );
      } on SyncGatewayException catch (error) {
        if (error.failure == SyncGatewayFailure.offline) rethrow;
        debugPrint('[SyncEngine] the shared $name were not counted: $error');
        return true;
      }
      if (shared >= await db.sharedRowDao.countOf(name, partner.partnerUid)) {
        return true;
      }
      fromStart = true;
    }
  }

  /// Walks [table]'s shared rows page after page — from the start when
  /// [seen] is given, which collects the key of every document met, a
  /// skipped one included; else from the stored cursor, re-reading the
  /// gateway's overlap before it as a resumed pull does. False when the app
  /// left the foreground before the end.
  Future<bool> _readPages(
    SyncBinding bound,
    SharePartner partner,
    SyncTableBinding<Object> table, {
    required Set<String>? seen,
    required Set<SyncInvalidation> touched,
  }) async {
    final db = _e._db;
    final name = table.table;
    final key = SyncDao.keySharedCursor(name);
    final stored = seen != null ? null : await db.syncDao.getValue(key);
    var cursor = stored == null ? null : SyncCursor(stored);
    var resumed = cursor != null;
    SyncCursor? scan;
    while (true) {
      await _e._checkHalt(bound);
      if (!_inReach) return false;
      final page = await _e._gateway.sharedPage(
        name,
        pair: partner.pairId,
        owner: partner.partnerUid,
        after: cursor,
        limit: table.pullPageLimit,
        resumed: resumed,
        scan: scan,
      );
      seen
        ?..addAll(page.envelopes.map((envelope) => envelope.rowKey))
        ..addAll(page.skipped);
      final next = page.next;
      final moved = next != null && next.value != cursor?.value;
      if (page.envelopes.isNotEmpty) {
        await _apply(bound, partner, table, page, touched);
      } else if (moved) {
        // Nothing but skipped documents: no shared row is written, so this
        // needs no way past the fences. Recorded here alone, when the cursor
        // moved: the gateway's cursor passes every document a page lists,
        // skipped ones too, at the read that first meets them, so a page
        // that did not move it is an overlap re-read of documents already
        // recorded.
        await db.transaction(() async {
          await _stillReading(bound, partner);
          await db.sharedRowDao.noteUnheld(name, page.skipped);
          await db.syncDao.setValue(key, next.value);
        });
      }
      final rested = !moved && page.scan?.value == scan?.value;
      cursor = next ?? cursor;
      scan = page.scan;
      resumed = scan != null;
      if (!page.hasMore) return true;
      // More was promised, nothing came and nothing moved: there is no way
      // on. A read from the cursor is over for now; a walk from the start
      // has not seen every shared row, and must not say which ones left.
      if (page.envelopes.isEmpty && rested) return seen == null;
    }
  }

  /// Merges one page of [table]'s shared rows in one transaction with its
  /// cursor, and tells the caches.
  ///
  /// Three kinds of document are passed over, each on purpose:
  ///
  /// - one that is not [partner]'s, or names another pair — the query pins
  ///   both, so this is a gateway that answered wrongly, and nothing of
  ///   another account's is stored on its word;
  /// - one a newer wire wrote (decision h): the highest such wire is
  ///   remembered, the person told to update, and the tables read again
  ///   once this build reads it ([_readsNewerWireNow]);
  /// - one whose merge refuses it — it would take the place of a row of
  ///   this person's own ([SharedRowRefused]), or it is malformed.
  ///
  /// Every one of the partner's met and not stored is recorded by key — a
  /// refused one as refused, the rest as known and not held
  /// ([SharedRowDao.noteUnheld]) — since the server's count still holds it
  /// ([_readTable]).
  ///
  /// A note whose text could not be read is kept as waiting, with the space
  /// its document lies in ([SyncDao.keySharedWaiting]); one that was stored
  /// stops waiting, in the same transaction. [retrying] counts a try
  /// against a note that still waits after this page — [_retryWaiting]'s
  /// own, where a page of the table's read that meets the note again costs
  /// nothing extra and counts as none.
  ///
  /// A page of notes is one transaction whatever its bodies weigh: what a
  /// partner shares is a folder, not a library, and the page is fifty notes
  /// at most.
  Future<void> _apply(
    SyncBinding bound,
    SharePartner partner,
    SyncTableBinding<Object> table,
    SyncPullPage page,
    Set<SyncInvalidation> touched, {
    bool retrying = false,
  }) async {
    final db = _e._db;
    final name = table.table;
    final envelopes = <SyncEnvelope>[];
    int? newer;
    // The documents of this page met and not stored — passed over, newer,
    // unreadable, waiting — which the count must still account for (share
    // surfaces P3).
    final unheld = [...page.skipped];
    for (final envelope in page.envelopes) {
      if (envelope.ownerId != partner.partnerUid ||
          envelope.sharedPair != partner.pairId) {
        _warn('a shared $name page held ${envelope.rowKey}, not shared so');
        continue;
      }
      final wire = envelope.wire;
      if (wire != null && wire > _e._schema) {
        if (newer == null || wire > newer) newer = wire;
        unheld.add(envelope.rowKey);
        continue;
      }
      envelopes.add(envelope);
    }
    const floor = CrdtMerge.everyStamp;
    List<PreparedNoteBody?>? prepared;
    var fetched = const <String, String>{};
    Set<String>? asked;
    await _e._hooks.beforePage(name);
    await _e._checkHalt(bound);
    if (table is NotesBinding) {
      final missing = await NotesBinding.missingChunks(
        db,
        envelopes,
        floor: floor,
      );
      fetched = await _fetchChunks(
        bound,
        partner,
        envelopes,
        page.spaces,
        missing.toSet(),
      );
      asked = missing.toSet();
      prepared = await table.readyBodies(
        db,
        envelopes,
        await table.prepareBodies(
          db,
          envelopes,
          floor: floor,
          fetched: fetched,
          asked: asked,
        ),
        floor: floor,
      );
    }
    final rows = <SyncAppliedRow>[];
    var changed = false;
    // The notes of this page as they stand after it: stored, or waiting.
    final stored = <String>[];
    final waits = <String, ({int tries, SyncSpaceRef space})>{};
    // What this page brought and took, kept once it commits.
    final newCategories = <String>[];
    final newEvents = <SharedEventArrival>[];
    final left = <String, String>{};
    // The live events this page stored, inserted or brought back.
    final liveEvents = <String>[];
    // The one writer the fences let at shared rows (`SharedRowFences`).
    await db.sharedRowDao.writing(() async {
      await _stillReading(bound, partner);
      // A tombstone carries no title, and its merge leaves the row none.
      final tombstones = table is CalendarEventsBinding
          ? [
              for (final envelope in envelopes)
                if (isTombstone(envelope)) envelope.rowKey,
            ]
          : const <String>[];
      final liveBefore = tombstones.isEmpty
          ? const <String, String>{}
          : await db.sharedRowDao.liveEventTitles(
              partner.partnerUid,
              tombstones,
            );
      Set<String>? builtInsBefore;
      for (final (i, envelope) in envelopes.indexed) {
        final MergeOutcome outcome;
        try {
          outcome = await db.transaction(
            () => table is NotesBinding
                ? table.mergeRemote(
                    db,
                    envelope,
                    floor: floor,
                    fetched: fetched,
                    asked: asked,
                    prepared: prepared?[i],
                    shared: true,
                  )
                : table.mergeShared(db, envelope),
          );
        } on SyncGatewayException {
          rethrow;
        } on ChunkRowsMoved {
          rethrow;
        } catch (error) {
          if (_abortsTransaction(error)) rethrow;
          final space = page.spaces[envelope.rowKey];
          if (error is SharedRowRefused) {
            if (error.builtIn && !isTombstone(envelope)) {
              // Read before this page records any: a built-in is never
              // stored, so its record is all that says it was shared.
              builtInsBefore ??= await db.sharedRowDao.sharedBuiltIns();
              if (!builtInsBefore.contains(envelope.rowKey)) {
                newCategories.add(envelope.rowKey);
              }
            }
            // Recorded, so the count of what could not be shown — and of
            // the built-ins received — follows the share as a stored row
            // would.
            await db.sharedRowDao.noteRefused(
              name,
              envelope.rowKey,
              live: !isTombstone(envelope),
              builtIn: error.builtIn,
            );
          } else {
            unheld.add(envelope.rowKey);
          }
          if (error is ChunksMissing && space != null) {
            waits[envelope.rowKey] = (
              tries:
                  (_waiting[envelope.rowKey]?.tries ?? 0) + (retrying ? 1 : 0),
              space: space,
            );
          }
          debugPrint(
            '[SyncEngine] shared $name/${envelope.rowKey} not stored: $error',
          );
          continue;
        }
        if (table is NotesBinding) stored.add(envelope.rowKey);
        if (isTombstone(envelope)) {
          final title = liveBefore[envelope.rowKey];
          if (title != null && outcome.result == MergeResult.applied) {
            left[envelope.rowKey] = title;
          }
        } else if (table is CalendarEventsBinding &&
            outcome.result == MergeResult.applied) {
          liveEvents.add(envelope.rowKey);
        } else if (outcome.result == MergeResult.inserted) {
          if (table is CalendarCategoriesBinding) {
            newCategories.add(envelope.rowKey);
          } else if (table is CalendarEventsBinding) {
            final event = table.decode(envelope);
            liveEvents.add(event.id);
            newEvents.add((
              id: event.id,
              title: event.title,
              category: event.category,
            ));
          }
        }
        rows.add(
          SyncAppliedRow(
            rowKey: envelope.rowKey,
            result: outcome.result,
            tombstone: isTombstone(envelope),
            moved: outcome.moved,
            previousParent: outcome.previousParent,
            content: outcome.mergedContent,
          ),
        );
        if (outcome.result == MergeResult.inserted ||
            outcome.result == MergeResult.applied) {
          changed = true;
        }
      }
      if (table is FoldersBinding) {
        for (final id in await db.sharedRowDao.placeFolders(
          partner.partnerUid,
        )) {
          changed = true;
          rows.add(
            SyncAppliedRow(
              rowKey: id,
              result: MergeResult.applied,
              tombstone: false,
              moved: true,
            ),
          );
        }
      }
      await db.sharedRowDao.noteStored(name, [
        for (final row in rows) row.rowKey,
      ]);
      await db.sharedRowDao.noteUnheld(name, unheld);
      final dao = db.syncDao;
      for (final noteId in stored) {
        if (_waiting.containsKey(noteId)) {
          await dao.deleteValue(SyncDao.keySharedWaiting(noteId));
        }
      }
      for (final MapEntry(key: noteId, value: wait) in waits.entries) {
        await dao.setValue(
          SyncDao.keySharedWaiting(noteId),
          '${wait.tries}|${wait.space.ownerUid}/${wait.space.spaceId}',
        );
      }
      final next = page.next;
      if (next != null) {
        await dao.setValue(SyncDao.keySharedCursor(name), next.value);
      }
      if (newer case final newest?) {
        final known = int.tryParse(
          await dao.getValue(SyncDao.keySharedNewerWire) ?? '',
        );
        if (known == null || newest > known) {
          await dao.setValue(SyncDao.keySharedNewerWire, '$newest');
        }
      }
    });
    if (stored.any(_waiting.containsKey) || waits.isNotEmpty) {
      _waiting = {
        for (final entry in _waiting.entries)
          if (!stored.contains(entry.key)) entry.key: entry.value,
        ...waits,
      };
    }
    _newCategories.addAll(newCategories);
    _newEvents.addAll(newEvents);
    // Removed earlier in this read and stored again, it never left: the
    // read that forgets an old pair stores again what the new one shares —
    // an insert, so it has arrived — and under the same pair a tombstone
    // met from the cursor can be followed by the row's return from the
    // start, which updates the row it had and is no arrival either.
    liveEvents.forEach(_left.remove);
    _left.addAll(left);
    if (changed) touched.add(table.invalidation);
    try {
      await _e._hooks.afterPage(name, List.unmodifiable(rows));
    } catch (error, stack) {
      _warn('afterPage for the shared $name failed: $error\n$stack');
    }
  }

  /// The waiting notes as stored: `<tries>|<owner uid>/<space id>` under
  /// each note's key. A value that does not read so is dropped.
  ///
  /// The same statement says whether the partner's tombstones an earlier
  /// build stored with their words were emptied
  /// ([SyncDao.keySharedTombstonesEmptied]); once per database they are,
  /// here — the one read every shared read makes with a partner, so the
  /// sweep costs no statement once it ran (review A6).
  Future<Map<String, ({int tries, SyncSpaceRef space})>>
  _storedWaiting() async {
    final waiting = <String, ({int tries, SyncSpaceRef space})>{};
    var emptied = false;
    for (final (key, value) in await _e._db.syncDao.valuesByPrefixes([
      SyncDao.sharedWaitingPrefix,
      SyncDao.keySharedTombstonesEmptied,
    ])) {
      if (key == SyncDao.keySharedTombstonesEmptied) {
        emptied = true;
        continue;
      }
      final bar = value.indexOf('|');
      final slash = value.indexOf('/', bar + 1);
      final tries = bar < 0 ? null : int.tryParse(value.substring(0, bar));
      if (tries == null || slash < 0) {
        await _e._db.syncDao.deleteValue(key);
        continue;
      }
      waiting[key.substring(SyncDao.sharedWaitingPrefix.length)] = (
        tries: tries,
        space: SyncSpaceRef(
          ownerUid: value.substring(bar + 1, slash),
          spaceId: value.substring(slash + 1),
        ),
      );
    }
    if (!emptied) await _emptyOldTombstones();
    return waiting;
  }

  /// [SharedRowDao.emptyTombstones], once, with its record in the same
  /// transaction. A failure is logged and tried again at the next read.
  Future<void> _emptyOldTombstones() async {
    final db = _e._db;
    try {
      await db.sharedRowDao.writing(() async {
        final owner = await db.sharedRowDao.owner();
        if (owner != null) await db.sharedRowDao.emptyTombstones(owner);
        await db.syncDao.setValue(SyncDao.keySharedTombstonesEmptied, '1');
      });
    } catch (error, stack) {
      _warn('the old shared tombstones were not emptied: $error\n$stack');
    }
  }

  /// Asks again for each note that waits for its text — its own document,
  /// by its path, and then its chunks — where reading the whole table from
  /// its start for one note would cost a read per shared note at every
  /// poll. At most [waitingTries] times a note; past that it is left to the
  /// daily read.
  ///
  /// A note whose document is gone, refused or no longer the pair's stopped
  /// being shared while it waited, and stops waiting.
  Future<void> _retryWaiting(
    SyncBinding bound,
    SharePartner partner,
    NotesBinding table,
    Set<SyncInvalidation> touched,
  ) async {
    for (final MapEntry(key: noteId, value: wait) in Map.of(_waiting).entries) {
      if (wait.tries >= waitingTries) continue;
      await _e._checkHalt(bound);
      SyncEnvelope? envelope;
      try {
        final page = await _e._gateway.readSharedRows(wait.space, table.table, [
          noteId,
        ], pair: partner.pairId);
        envelope = page.envelopes.firstOrNull;
      } on SyncGatewayException catch (error) {
        if (error.failure != SyncGatewayFailure.permissionDenied) rethrow;
      }
      if (envelope == null ||
          envelope.ownerId != partner.partnerUid ||
          envelope.sharedPair != partner.pairId) {
        await _stopWaiting([noteId]);
        continue;
      }
      await _apply(
        bound,
        partner,
        table,
        SyncPullPage(
          envelopes: [envelope],
          next: null,
          hasMore: false,
          spaces: {noteId: wait.space},
        ),
        touched,
        retrying: true,
      );
      // Stored, and it waits no more; still without its text, and the try
      // was counted. Anything else — a newer wire wrote it, the merge
      // refuses it — is not a wait for text and would be asked for at every
      // poll with no try ever counted: it stops here, and the reads from
      // the start meet it like any other document.
      if (_waiting[noteId]?.tries == wait.tries) await _stopWaiting([noteId]);
    }
  }

  Future<void> _stopWaiting(List<String> noteIds) async {
    for (final noteId in noteIds) {
      await _e._db.syncDao.deleteValue(SyncDao.keySharedWaiting(noteId));
    }
    _waiting = {
      for (final entry in _waiting.entries)
        if (!noteIds.contains(entry.key)) entry.key: entry.value,
    };
  }

  /// After a read of every shared note from the start: a note that waits
  /// and was not among them is no longer shared.
  Future<void> _stopWaitingExcept(Set<String> seen) => _stopWaiting([
    for (final noteId in _waiting.keys)
      if (!seen.contains(noteId)) noteId,
  ]);

  /// First inside every transaction of this reader: the binding is the one
  /// the run began under, and the database still reads [partner]'s rows —
  /// an unbind, or a removal of everything shared, committing between the
  /// page's read and its merge must not have rows land after it.
  Future<void> _stillReading(SyncBinding bound, SharePartner partner) async {
    await _e._puller._checkStillBound(bound);
    final db = _e._db;
    if (await db.sharedRowDao.owner() != partner.partnerUid ||
        await db.syncDao.getValue(SyncDao.keySharedPair) != partner.pairId) {
      throw const _Halted(SyncRunSkip.rebound);
    }
  }

  /// Reads, from the spaces their notes lie in, the chunks among [missing]
  /// that the live manifests of [envelopes] name — each from the space of a
  /// note that names it, since a hash is a document of its own in every
  /// space ([SyncGateway.readSharedChunks]). A chunk that fails its hash is
  /// left out, and so is everything of a space that refuses the read — it
  /// does not name the pair, yet or any more: the notes naming those chunks
  /// then fail their merge as waiting for their text, and the rest of the
  /// page lands.
  Future<Map<String, String>> _fetchChunks(
    SyncBinding bound,
    SharePartner partner,
    List<SyncEnvelope> envelopes,
    Map<String, SyncSpaceRef> spaces,
    Set<String> missing,
  ) async {
    if (missing.isEmpty) return const {};
    final bySpace = <SyncSpaceRef, Set<String>>{};
    final placed = <String>{};
    for (final envelope in envelopes) {
      final space = spaces[envelope.rowKey];
      final named = dataOf(envelope)[NotesBinding.chunksKey];
      if (space == null || isTombstone(envelope) || named is! List) continue;
      for (final hash in named.whereType<String>()) {
        if (missing.contains(hash) && placed.add(hash)) {
          bySpace.putIfAbsent(space, () => {}).add(hash);
        }
      }
    }
    final fetched = <String, String>{};
    const batch = SyncGateway.rowReadBatch;
    for (final MapEntry(key: space, value: hashes) in bySpace.entries) {
      final keys = hashes.toList();
      for (var at = 0; at < keys.length; at += batch) {
        await _e._checkHalt(bound);
        final SyncPullPage page;
        try {
          page = await _e._gateway.readSharedChunks(
            space,
            keys.skip(at).take(batch).toList(),
            pair: partner.pairId,
          );
        } on SyncGatewayException catch (error) {
          if (error.failure != SyncGatewayFailure.permissionDenied) rethrow;
          debugPrint(
            '[SyncEngine] the text in ${space.spaceId} is not shared: $error',
          );
          break;
        }
        for (final envelope in page.envelopes) {
          try {
            fetched[envelope.rowKey] = ContentChunksBinding.textOf(envelope);
          } on FormatException catch (error) {
            debugPrint('[SyncEngine] chunk ${envelope.rowKey} refused: $error');
          }
        }
      }
    }
    return fetched;
  }
}
