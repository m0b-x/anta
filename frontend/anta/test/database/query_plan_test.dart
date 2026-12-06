import 'package:drift/drift.dart' show Variable;
import 'package:flutter_test/flutter_test.dart';
import 'package:anta/constants/event_presence.dart';
import 'package:anta/database/chunking/body_cut.dart';
import 'package:anta/database/chunking/content_chunker.dart';
import 'package:anta/database/crdt/crdt_write.dart';
import 'package:anta/database/daos/folder_dao.dart';
import 'package:anta/database/daos/note_dao.dart';
import 'package:anta/database/database.dart';
import 'package:anta/database/migrations/database_migrations.dart';
import 'package:anta/database/migrations/database_schema.dart';
import 'package:anta/models/item_label.dart';

import '../support/scale_fixtures.dart';
import 'support/db_test_support.dart';

/// Asserts *how* SQLite answers the app's hot queries, which is the half of
/// performance testing that is deterministic. Wall-clock assertions flake on a
/// busy machine and get loosened until they catch nothing; a query plan does
/// not care how fast the laptop is.
///
/// Every statement here is captured from the DAO as it actually ran, so these
/// tests can never drift into asserting about SQL the app does not issue.
///
/// The queries below lean on **partial** indexes (`WHERE is_deleted = 0`) and
/// **expression** indexes (`COALESCE(parent_id, '')`, `LOWER(TRIM(name))`).
/// Those are only usable when the query repeats the expression exactly, so a
/// harmless-looking rewrite can silently drop to a full scan with no visible
/// symptom until a user has thousands of rows.
void main() {
  late StatementCounter counter;
  late AppDatabase db;

  setUp(() async {
    counter = StatementCounter();
    db = await openTestDatabase(interceptor: counter);
  });
  tearDown(() async => db.close());

  /// Runs [operation], then explains the single statement it issued.
  ///
  /// `EXPLAIN QUERY PLAN` describes writes too — a `DELETE … WHERE` has to
  /// find its rows the same way a read does, so an unindexed delete is just as
  /// much a scan.
  Future<List<String>> planOf(
    Future<void> Function() operation, {
    String? containing,
  }) async {
    counter.reset();
    await operation();
    final statements = containing == null
        ? counter.captured
        : [
            for (final c in counter.captured)
              if (c.sql.contains(containing)) c,
          ];
    expect(
      statements,
      hasLength(1),
      reason: 'expected exactly one statement to explain, got: $statements',
    );
    return explainCaptured(db, statements.single);
  }

  Matcher usesIndex(String name) => contains(contains('USING INDEX $name'));

  /// A *covering* index is a different plan line — SQLite writes
  /// `USING COVERING INDEX`, which [usesIndex] deliberately does not match.
  /// The distinction is the whole point where it is asserted: a non-covering
  /// index still costs one rowid lookup per row returned.
  Matcher usesCoveringIndex(String name) =>
      contains(contains('USING COVERING INDEX $name'));

  final sortsInMemory = contains(contains('USE TEMP B-TREE FOR ORDER BY'));

  /// The single statement [operation] issued, for assertions about the SQL
  /// text itself rather than the plan SQLite picked for it.
  Future<String> sqlOf(Future<void> Function() operation) async {
    counter.reset();
    await operation();
    expect(counter.captured, hasLength(1));
    return counter.captured.single.sql;
  }

  group('folder browse', () {
    test('notes in a folder ordered by position walk the index', () async {
      final plan = await planOf(
        () => db.noteDao.getNotesPaginated(
          folderId: 'f1',
          limit: 50,
          offset: 0,
          sortField: NoteSortField.position,
          ascending: true,
        ),
      );
      expect(plan, usesIndex('idx_notes_position'));
      // The index supplies the order, so there is no sort step. This is the
      // whole point of idx_notes_position — and it was missing from every
      // fresh install until v25.
      expect(plan, isNot(sortsInMemory));
    });

    test('subfolders ordered by position walk the index', () async {
      final plan = await planOf(
        () => db.folderDao.getFoldersPaginated(
          parentId: 'p1',
          limit: 50,
          offset: 0,
          sortField: FolderSortField.position,
          ascending: true,
        ),
      );
      expect(plan, usesIndex('idx_folders_position'));
      expect(plan, isNot(sortsInMemory));
    });

    // The colour-label sort (roadmap Slice B) is the one ordering the app
    // issues that no index can supply: it leads with
    // `CASE WHEN label = 0 THEN 1 ELSE 0 END`, an expression, so SQLite has
    // to materialise the rows and sort them. These two tests exist to record
    // that this is *deliberate and already the norm* rather than an
    // oversight — `title` and `updated_at` have sorted in memory since the
    // browser shipped, so a partial `(folder_id, label, updated_at DESC)`
    // index was measured and rejected: with the CASE leading the ORDER BY
    // the planner does not even choose it, and the plan below is byte-for-byte
    // what it is without it.
    test(
      'sorting a folder by label has the shape the other sorts have',
      () async {
        Future<List<String>> planFor(NoteSortField field) => planOf(
          () => db.noteDao.getNotesPaginated(
            folderId: 'f1',
            limit: 50,
            offset: 0,
            sortField: field,
            ascending: true,
          ),
        );

        final label = await planFor(NoteSortField.label);
        expect(label, usesIndex('idx_notes_position'));
        expect(label, sortsInMemory);

        // The neighbour that makes the line above a statement about the
        // *feature* rather than about the label sort alone. If a future change
        // ever makes `title` index-ordered, this fails and the label sort is
        // owed the same treatment.
        expect(await planFor(NoteSortField.title), sortsInMemory);
      },
    );

    test('sorting every note by label scans rather than searching', () async {
      // `folderId: null` is the shape `AllNotesPage` would take if it ever
      // offered this sort. It has no folder predicate to search on, so the
      // plan degrades from SEARCH to SCAN — worth pinning, because that is
      // the version an index could not rescue either.
      final plan = await planOf(
        () => db.noteDao.getNotesPaginated(
          limit: 50,
          offset: 0,
          sortField: NoteSortField.label,
          ascending: true,
        ),
      );
      expect(plan, contains(contains('SCAN notes')));
      expect(plan, sortsInMemory);
    });

    /// The colour listing the search surface shows with nothing typed. It
    /// replaced a 300-row page read filtered in memory, so what it costs
    /// SQLite is the whole point of it existing.
    test(
      'listing every note of a colour walks the newest-first index',
      () async {
        final plan = await planOf(
          () => db.noteDao.labelledNotes(
            labels: const {ItemLabel.red, ItemLabel.teal},
            limit: 50,
          ),
        );

        // `idx_notes_updated` is `(updated_at DESC) WHERE is_deleted = 0`, so
        // the newest rows come off it in order and `LIMIT` stops the walk —
        // which is what makes the cap mean "rows shown".
        expect(plan, usesIndex('idx_notes_updated'));
        expect(
          plan,
          isNot(sortsInMemory),
          reason:
              'the index supplies the ordering; materialising every '
              'labelled row to sort it would defeat the LIMIT',
        );
        // The one thing it cannot supply is the `id` tiebreak among rows
        // sharing a second, which SQLite sorts per timestamp group rather than
        // over the whole result. Pinned because it is the honest shape of this
        // plan, not an oversight.
        expect(
          plan,
          contains(contains('USE TEMP B-TREE FOR LAST TERM OF ORDER BY')),
        );
      },
    );

    test(
      'a folder scope trades the ordering index for the folder one',
      () async {
        final plan = await planOf(
          () => db.noteDao.labelledNotes(
            labels: const {ItemLabel.red},
            folderIds: const {'f1', 'f2'},
            limit: 50,
          ),
        );

        // Scoped, the planner leads with the folder predicate and sorts what
        // survives it — `SEARCH … idx_notes_position (folder_id=?)` plus a full
        // `USE TEMP B-TREE FOR ORDER BY`. That is the right trade at this size
        // (a subtree is a fraction of the library, and searching beats scanning
        // the whole ordering index), and it is recorded rather than asserted
        // away: a scoped listing genuinely does sort in memory.
        expect(
          plan,
          contains(contains('SEARCH notes USING INDEX idx_notes_position')),
        );
        expect(plan, sortsInMemory);
        expect(plan, isNot(contains(contains('SCAN notes'))));
      },
    );

    test('sorting subfolders by label matches the name sort', () async {
      Future<List<String>> planFor(FolderSortField field) => planOf(
        () => db.folderDao.getFoldersPaginated(
          parentId: 'p1',
          limit: 50,
          offset: 0,
          sortField: field,
          ascending: true,
        ),
      );

      final label = await planFor(FolderSortField.label);
      expect(label, usesIndex('idx_folders_position'));
      expect(label, sortsInMemory);
      expect(await planFor(FolderSortField.name), sortsInMemory);
    });

    test('batched folder counts index both halves of the walk', () async {
      final plan = await planOf(
        () => db.folderDao.noteCountsWithDescendants(const ['f1', 'f2', 'f3']),
      );
      // The recursive step descends by parent_id, and the join counts by
      // folder_id. Both are partial indexes (`WHERE is_deleted = 0`), which
      // is why the CTE repeats that predicate on each side: drop either and
      // this becomes a full scan of both tables per folder row on screen.
      expect(
        plan,
        contains(contains('SEARCH f USING INDEX idx_folders_position')),
      );
      expect(
        plan,
        contains(contains('SEARCH n USING INDEX idx_notes_position')),
      );
      expect(plan, isNot(contains(contains('SCAN folders'))));
      expect(plan, isNot(contains(contains('SCAN notes'))));
    });
  });

  group('name uniqueness (expression indexes)', () {
    test('note title lookup uses idx_notes_folder_ltitle', () async {
      final plan = await planOf(
        () => db.noteDao.noteTitleExistsInFolder(
          folderId: 'f1',
          title: 'Leg day',
        ),
      );
      expect(plan, usesIndex('idx_notes_folder_ltitle'));
      expect(plan, isNot(contains(contains('SCAN notes'))));
    });

    test('root folder name lookup uses idx_folders_parent_lname', () async {
      // The root case is why the index is on COALESCE(parent_id, '') — SQLite
      // treats each NULL as distinct, so a plain (parent_id, …) index cannot
      // satisfy `parent_id IS NULL`.
      final plan = await planOf(
        () => db.folderDao.folderNameExistsInParent(
          parentId: null,
          name: 'Programs',
        ),
      );
      expect(plan, usesIndex('idx_folders_parent_lname'));
      expect(plan, isNot(contains(contains('SCAN folders'))));
    });

    test('nested folder name lookup uses the same index', () async {
      final plan = await planOf(
        () => db.folderDao.folderNameExistsInParent(
          parentId: 'p1',
          name: 'Week 1',
        ),
      );
      expect(plan, usesIndex('idx_folders_parent_lname'));
    });

    test('getNotesByTitle uses idx_notes_ltitle', () async {
      // The wiki-link resolver looks a title up across every folder, so the
      // folder-led idx_notes_folder_ltitle cannot serve it: SQLite can only
      // use an index from its leftmost column inward. v36 exists for this.
      final plan = await planOf(() => db.noteDao.getNotesByTitle('Leg day'));
      expect(plan, usesIndex('idx_notes_ltitle'));
      expect(plan, isNot(contains(contains('SCAN notes'))));
      // No ORDER BY on purpose — the expression index cannot supply one, so
      // asking for it would buy a temp B-tree. The caller ranks in Dart.
      expect(plan, isNot(sortsInMemory));
    });

    test('getNotesByTitle spells the index expression and predicate', () async {
      // The portable half, the same guard the calendar delta loads carry. The
      // plan above describes *this host's* SQLite; `idx_notes_ltitle` is both
      // partial and an expression index, so two silent rewrites would leave it
      // green while the shipped Android build fell back to a scan: a
      // `.equals(false)` predicate (Drift emits a bound `?`, which older
      // SQLite will not match against a partial index's `WHERE`), or any drift
      // in `LOWER(TRIM(title))` away from the index's own spelling.
      final sql = await sqlOf(() => db.noteDao.getNotesByTitle('Leg day'));
      expect(sql, contains('is_deleted = 0'));
      expect(sql, contains('LOWER(TRIM(title))'));
    });
  });

  group('note content', () {
    test('chunks for a note are indexed by (note_id, chunk_index)', () async {
      final plan = await planOf(
        () => db.contentChunkDao.getChunksForNote('n1'),
      );
      expect(plan, usesIndex('idx_content_chunks_note'));
      // Ordering comes from the index, so opening a long note never sorts.
      expect(plan, isNot(sortsInMemory));
    });

    test('the batched read walks the same index without sorting', () async {
      final plan = await planOf(
        () => db.contentChunkDao.loadContentForNotes(['n1', 'n2', 'n3']),
      );
      expect(plan, usesIndex('idx_content_chunks_note'));
      // `note_id` leads the ORDER BY precisely so the index supplies both the
      // grouping and the per-note chunk order. Drop it and SQLite has to sort
      // the whole result set in a temp B-tree.
      expect(plan, isNot(sortsInMemory));
    });

    test('the batched read keeps the literal tombstone filter', () async {
      final sql = await sqlOf(
        () => db.contentChunkDao.loadContentForNotes(['n1', 'n2']),
      );
      // The chunk index has been full since v47, so the plan no longer hangs
      // on this spelling; a bound `is_deleted = ?` was version-dependent
      // against the partial index it replaced, and the literal stays the one
      // spelling the chunk reads share.
      expect(sql, contains('is_deleted = 0'));
    });

    test('the chunk index is full, so a bound tombstone filter still '
        'seeks', () async {
      // `getChunksForNote` binds `is_deleted = ?` through Drift: under the
      // partial index before v47 only some SQLite versions proved that
      // implied the index's `WHERE`.
      final sql = await sqlOf(() => db.contentChunkDao.getChunksForNote('n1'));
      expect(sql, contains('"is_deleted" = ?'));
      final plan = await planOf(
        () => db.contentChunkDao.getChunksForNote('n1'),
      );
      expect(
        plan,
        contains(
          contains(
            'SEARCH content_chunks USING INDEX '
            'idx_content_chunks_note (note_id=?)',
          ),
        ),
      );
    });

    test('a tombstoned note\'s chunks are deleted through the index', () async {
      final plan = await planOf(
        () => db.contentChunkDao.deleteChunksForNotes(['n1', 'n2']),
      );
      // "COVERING" since v54: the table has a delete trigger (the fence
      // that keeps a shared note's text), so the rows to delete are found
      // through the index first, and the index alone answers that.
      expect(plan, contains(contains('INDEX idx_content_chunks_note')));
      expect(plan, isNot(contains(contains('SCAN content_chunks'))));
    });

    test('a body write reads the stored hashes through the same index, in '
        'order', () async {
      final plan = await planOf(
        () => db.contentChunkDao.planWrite('n1', BodyCut.inline('body')),
      );
      expect(plan, usesIndex('idx_content_chunks_note'));
      expect(plan, isNot(sortsInMemory));
    });

    test('the kept suffix is shifted through the same index', () async {
      final text = bigBody(60000);
      await db.contentChunkDao.writeChunks(
        noteId: 'n1',
        content: text,
        hlc: db.newStamp().hlc,
      );
      // Cuts depend only on the text before them, so dropping the first chunk
      // leaves every later one in place, each one index lower.
      final rest = text.substring(ContentChunker.cut(text).first);
      final write = await db.contentChunkDao.planWrite(
        'n1',
        BodyCut.inline(rest),
      );
      expect(write.plan.shift, -1);

      counter.reset();
      await db.contentChunkDao.applyWrite(
        write,
        hlc: db.newStamp().hlc,
        deviceId: db.deviceId,
        version: 1,
      );
      final shift = counter.captured.singleWhere(
        (c) => c.sql.contains('UPDATE "content_chunks"'),
      );
      // A batch records its SQL without the arguments; the shift binds the
      // note id and the first kept index.
      final plan = await queryPlan(db, shift.sql, [
        Variable<String>('n1'),
        Variable<int>(write.plan.shiftFrom),
      ]);
      expect(plan, usesIndex('idx_content_chunks_note'));
      expect(await db.contentChunkDao.loadContent('n1'), rest);
    });
  });

  group('calendar', () {
    test('events are read in start-date order without sorting', () async {
      final plan = await planOf(() => db.calendarEventDao.getAll());
      // A full read is correct here — the service caches every event in
      // memory. What matters is that the order arrives from the index rather
      // than from a sort.
      //
      // Since v27 the index is **partial** (`WHERE is_deleted = 0`) and
      // `getAll` restates that predicate. This is the canary for the two
      // drifting apart: SQLite will not use a partial index it cannot prove
      // the query implies, and the fallback — a scan plus a temp B-tree for
      // the ordering — is silent until a calendar gets big.
      expect(plan, usesIndex('idx_calendar_events_start_date'));
      expect(plan, isNot(sortsInMemory));

      // And the portable half: the predicate is a literal, not a bound
      // parameter. Newer SQLite proves `is_deleted = ?` implies the partial
      // index's `WHERE is_deleted = 0`; the version shipping to Android does
      // not, so the plan check above would pass here and scan on a phone.
      final sql = await sqlOf(() => db.calendarEventDao.getAll());
      expect(sql, contains('is_deleted = 0'));
    });

    test('tombstoning a single event is a primary-key update', () async {
      await db.calendarEventDao.upsert(_event('e1'));
      final plan = await planOf(
        () => db.calendarEventDao.softDeleteById('e1'),
        // The table's own write; the outbox entry beside it is an upsert of
        // its own (`DO UPDATE`), keyed and planned by `sync_outbox`.
        containing: 'UPDATE "calendar_events"',
      );
      // Deleting an event now *finds* a row and rewrites it rather than
      // dropping it, so the delete path has a plan worth guarding.
      expect(plan, contains(contains('SEARCH calendar_events')));
      expect(plan, isNot(contains(contains('SCAN'))));
    });

    test('the absence tombstone cascade is a prefix search', () async {
      await db.eventAbsenceDao.setStatus(
        'e1',
        DateTime.utc(2026, 8, 10),
        PresenceStatus.missed,
      );
      final plan = await planOf(
        () => db.eventAbsenceDao.tombstoneForEvent('e1'),
        containing: 'UPDATE calendar_event_absences',
      );
      // Same shape as the hard cascade it replaced: `event_id` is leftmost in
      // the PK, so the bulk tombstone rides the automatic index instead of
      // scanning every mark in the table.
      expect(plan, contains(contains('SEARCH calendar_event_absences')));
      expect(plan, isNot(contains(contains('SCAN'))));
    });

    test('resetting one day to the template is a primary-key update', () async {
      await db.eventOccurrenceDao.upsert(_occurrence('e1'));
      final plan = await planOf(
        () => db.eventOccurrenceDao.tombstone('e1', DateTime.utc(2026, 8, 10)),
        containing: 'UPDATE "calendar_event_occurrences"',
      );
      // Since v28 "reset this day" tombstones rather than deletes, so this is
      // the one write on the hot path that has to *find* a row. The composite
      // PK {event_id, day} is the index; declaring a separate one would be
      // redundant. Guards that decision.
      expect(plan, contains(contains('SEARCH calendar_event_occurrences')));
      expect(plan, isNot(contains(contains('SCAN'))));
    });

    test('the occurrence tombstone cascade is a prefix search', () async {
      await db.eventOccurrenceDao.upsert(_occurrence('e1'));
      final plan = await planOf(
        () => db.eventOccurrenceDao.tombstoneForEvent('e1'),
        containing: 'UPDATE calendar_event_occurrences',
      );
      // `event_id` is leftmost in the PK, so the bulk tombstone rides the
      // automatic index instead of scanning every materialized day in the
      // table — the same shape as the hard cascade it replaced.
      expect(plan, contains(contains('SEARCH calendar_event_occurrences')));
      expect(plan, isNot(contains(contains('SCAN'))));
    });

    test('re-stating a mark is a primary-key update', () async {
      await db.eventAbsenceDao.setStatus(
        'e1',
        DateTime.utc(2026, 8, 10),
        PresenceStatus.missed,
      );
      final plan = await planOf(
        () => db.eventAbsenceDao.setStatus(
          'e1',
          DateTime.utc(2026, 8, 10),
          PresenceStatus.present,
        ),
        containing: 'UPDATE "calendar_event_absences"',
      );
      // Since v37 flipping a day writes the opposite status in place instead of
      // tombstoning, so the ordinary toggle now *finds* a row on the hot path
      // rather than only the clear path doing so. The composite PK
      // {event_id, day} is the index; declaring a separate one would be
      // redundant.
      expect(plan, contains(contains('SEARCH calendar_event_absences')));
      expect(plan, isNot(contains(contains('SCAN'))));
    });

    test('clearing an occurrence mark is a primary-key update', () async {
      await db.eventAbsenceDao.setStatus(
        'e1',
        DateTime.utc(2026, 8, 10),
        PresenceStatus.missed,
      );
      final plan = await planOf(
        () => db.eventAbsenceDao.clearMark('e1', DateTime.utc(2026, 8, 10)),
        containing: 'UPDATE "calendar_event_absences"',
      );
      // Clearing a mark tombstones the row rather than deleting it, so this is
      // the one write that has to *find* a row on the hot path. The composite PK
      // {event_id, day} is the index; declaring a separate one would be
      // redundant.
      expect(plan, contains(contains('SEARCH calendar_event_absences')));
      expect(plan, isNot(contains(contains('SCAN'))));
    });

    test('the absence cascade for an event is a prefix search', () async {
      final plan = await planOf(() => db.eventAbsenceDao.deleteForEvent('e1'));
      // `event_id` is leftmost in the PK, which is what lets the per-event
      // cascade ride the same automatic index as the point lookup.
      expect(plan, contains(contains('SEARCH calendar_event_absences')));
      expect(plan, isNot(contains(contains('SCAN'))));
    });
  });

  // Both delta tables keep tombstones forever — that is the correct CRDT
  // policy, and it means a multi-year user's live rows sit among thousands of
  // dead ones. Each service re-reads every live row at startup and after every
  // event delete, so these two loads are the only place the tombstone pile has
  // a running cost. v31's answer is a partial index on exactly the columns the
  // load consumes, which is why `getActiveKeys` exists next to `getActive`.
  group('calendar delta loads', () {
    test('the skip load is answered entirely from its index', () async {
      final plan = await planOf(() => db.eventSkipDao.getActiveKeys());
      // COVERING is not a nicety here — it is the entire justification for
      // narrowing the projection. A plain index would still pay one rowid
      // lookup per live row, which is what made the same idea a *loss* on
      // `calendar_event_occurrences`, whose load also reads `description`.
      //
      // Note there is no `isNot(SCAN)` companion here, unlike the write-path
      // tests above: an index-only read of every live row is still reported as
      // a SCAN — of the index. Covering is the property that matters.
      expect(plan, usesCoveringIndex('idx_calendar_event_skips_active'));
    });

    test('the absence load is answered entirely from its index', () async {
      // v37 put `status` in both the projection and the index — the skip
      // table's stayed two columns, so the two are no longer symmetric. Widen
      // one without the other and this load silently stops covering: still
      // correct, still indexed, but one rowid lookup per live mark at every
      // startup and after every event delete.
      final plan = await planOf(() => db.eventAbsenceDao.getActiveKeys());
      expect(plan, usesCoveringIndex('idx_calendar_event_absences_active'));
    });

    // The plan assertions above describe the SQLite this run loaded. These
    // two hold on any version.
    //
    // Drift's `.equals(false)` emits `is_deleted = ?` with a bound `0`.
    // Whether SQLite can prove that implies a partial index's
    // `WHERE is_deleted = 0` is version-dependent: 3.53 uses the index, 3.50
    // drops to a scan. `package:sqlite3`'s build hook bundles one prebuilt
    // SQLite for the phone and the test host alike, and its version moves
    // with the lockfile — so a plan that holds today can turn on the next
    // one without a line of Dart changing. Asserting the literal is in the
    // SQL is version-independent: no version has to *infer* anything.
    test('the skip load spells the predicate as a literal', () async {
      final sql = await sqlOf(() => db.eventSkipDao.getActiveKeys());
      expect(sql, contains('is_deleted = 0'));
      expect(sql, isNot(contains('?')));
    });

    test('the absence load spells the predicate as a literal', () async {
      final sql = await sqlOf(() => db.eventAbsenceDao.getActiveKeys());
      expect(sql, contains('is_deleted = 0'));
      expect(sql, isNot(contains('?')));
    });

    // v31 adds no table and no column — an index-only migration, the v10
    // shape. That makes a v30 database structurally identical to a v31 one
    // minus these two indexes, so dropping them from a fresh database
    // reproduces v30 exactly and the step can be run for real against it.
    test(
      'v30 → v31 creates both delta indexes on an existing install',
      () async {
        // The fresh-install half: `createAllIndexes` must already produce them,
        // or upgraders end up faster than new users — the `idx_folders_position`
        // failure that v25 existed to repair.
        expect(
          await indexNames(db),
          allOf(
            contains('idx_calendar_event_skips_active'),
            contains('idx_calendar_event_absences_active'),
          ),
        );

        await db.customStatement('DROP INDEX idx_calendar_event_skips_active');
        await db.customStatement(
          'DROP INDEX idx_calendar_event_absences_active',
        );

        await DatabaseMigrations(db).runMigrations(
          db.createMigrator(),
          DatabaseSchema.v30EventSkips,
          DatabaseSchema.v31CalendarDeltaIndexes,
        );

        expect(
          await indexNames(db),
          allOf(
            contains('idx_calendar_event_skips_active'),
            contains('idx_calendar_event_absences_active'),
          ),
        );
      },
    );

    // v36 is the same index-only shape one more time: no table and no column,
    // so a v35 database is a fresh one minus this single index and dropping it
    // reproduces v35 exactly.
    test('v35 → v36 creates the title index on an existing install', () async {
      expect(await indexNames(db), contains('idx_notes_ltitle'));

      await db.customStatement('DROP INDEX idx_notes_ltitle');
      expect(await indexNames(db), isNot(contains('idx_notes_ltitle')));

      await DatabaseMigrations(db).runMigrations(
        db.createMigrator(),
        DatabaseSchema.v35CalendarFilterPresets,
        DatabaseSchema.v36NoteTitleIndex,
      );

      expect(await indexNames(db), contains('idx_notes_ltitle'));
    });
  });

  // Both v40 indexes are **partial**, and on different predicates: the alert
  // one on `is_deleted = 0`, the registration one on `state = 'pending'`. A
  // partial index is only usable when the query restates its `WHERE` clause,
  // so these assert the plan *and* the SQL text — the latter because the
  // shipped Android SQLite will not infer a partial index's predicate from a
  // bound parameter, and the host running `flutter test` will.
  group('event alerts', () {
    test('the per-event cascade finds its rows through the index', () async {
      final plan = await planOf(
        () => db.eventAlertDao.tombstoneForEvent('e1'),
        containing: 'calendar_event_alerts',
      );

      // Since v43 the update returns the ids it tombstoned. The search needs
      // only `event_id` and the row's key, both in the partial index, so
      // SQLite plans it as a covering index.
      expect(plan, usesCoveringIndex('idx_calendar_event_alerts_active'));
      expect(plan, isNot(contains(contains('SCAN calendar_event_alerts'))));
    });

    test('the cascade spells both predicates as literals', () async {
      final sql = await sqlOf(() => db.eventAlertDao.tombstoneForEvent('e1'));

      expect(sql, contains('is_deleted = 0'));
      expect(
        sql,
        contains('event_id = ?'),
        reason:
            'only the id is bound; the tombstone filter must stay literal '
            'or the partial index stops matching on the shipped SQLite',
      );
    });

    test('the pending read is indexed and needs no temp B-tree', () async {
      final plan = await planOf(() => db.alertRegistrationDao.pending());

      // Partial on `state = 'pending'` and keyed by `fire_at`: the filter and
      // the ordering come out of the same index, which is what keeps the
      // reconcile read O(pending) rather than O(every registration ever made).
      expect(plan, usesIndex('idx_alert_registrations_pending'));
      expect(plan, isNot(sortsInMemory));
    });

    test('the pending read spells its state predicate as a literal', () async {
      final sql = await sqlOf(() => db.alertRegistrationDao.pending());

      expect(sql, contains("state = 'pending'"));
      expect(sql, isNot(contains('?')));
    });

    // S15: the four probes a launch with nothing to arm runs instead of
    // loading the event store. Each answers one row and stops at the first
    // match; none may read `calendar_events` or sort.
    group('the nothing-can-arm probes', () {
      test(
        'the registry probe walks an index and finds the marker by key',
        () async {
          final plan = await planOf(
            () => db.alertRegistrationDao.mayHoldEntries(),
          );

          expect(
            plan,
            usesCoveringIndex('idx_alert_registrations_event'),
            reason: 'any row answers, so the smallest index will do',
          );
          expect(
            plan,
            contains(contains('SEARCH sync_metadata USING COVERING INDEX')),
          );
        },
      );

      test('the own-alert probe restates the partial index', () async {
        final plan = await planOf(() => db.eventAlertDao.hasEnabled());
        final sql = await sqlOf(() => db.eventAlertDao.hasEnabled());

        expect(plan, usesIndex('idx_calendar_event_alerts_active'));
        expect(sql, contains('is_deleted = 0'));
      });

      test(
        'the category and digest probes read only their own table',
        () async {
          for (final (probe, table) in [
            (db.categoryAlertDao.hasEnabled, 'calendar_category_alerts'),
            (db.eventDigestDao.hasEnabled, 'event_digests'),
          ]) {
            final plan = await planOf(probe);
            final tables = [
              for (final line in plan)
                if (line.startsWith('SCAN ') || line.startsWith('SEARCH '))
                  line.split(' ')[1],
            ];

            expect(tables, everyElement(isIn(['CONSTANT', table])));
            expect(plan, isNot(sortsInMemory));
          }
        },
      );

      test('no probe touches the event store', () async {
        for (final probe in <Future<bool> Function()>[
          db.alertRegistrationDao.mayHoldEntries,
          db.eventAlertDao.hasEnabled,
          db.categoryAlertDao.hasEnabled,
          db.eventDigestDao.hasEnabled,
        ]) {
          expect(await sqlOf(probe), isNot(contains('calendar_events')));
        }
      });
    });

    test('the per-event registration cascade uses its own index', () async {
      final plan = await planOf(
        () => db.alertRegistrationDao.deleteForEvent('e1'),
      );

      expect(plan, usesIndex('idx_alert_registrations_event'));
    });

    test('v39 → v40 creates all three on an existing install', () async {
      // The fresh-install half first: `createAllIndexes` must already produce
      // them, or upgraders end up faster than new users — the
      // `idx_folders_position` failure v25 existed to repair.
      const names = [
        'idx_calendar_event_alerts_active',
        'idx_alert_registrations_pending',
        'idx_alert_registrations_event',
      ];
      expect(await indexNames(db), containsAll(names));

      for (final name in names) {
        await db.customStatement('DROP INDEX $name');
      }

      await DatabaseMigrations(db).runMigrations(
        db.createMigrator(),
        DatabaseSchema.v39ItemLabels,
        DatabaseSchema.v40EventAlerts,
      );

      expect(await indexNames(db), containsAll(names));
    });
  });

  // v47 dropped `idx_folders_parent` and `idx_notes_folder`, strict prefixes
  // of the position indexes under the same predicate: the reads that used
  // them seek the position indexes on the same column instead.
  group('the reads the v47-dropped prefix indexes served', () {
    test('the descendant walk seeks the folder position index', () async {
      final plan = await planOf(() => db.folderDao.getAllDescendantIds('root'));
      expect(
        plan,
        contains(
          contains(
            'SEARCH folders USING INDEX idx_folders_position '
            '(parent_id=?)',
          ),
        ),
      );
      expect(
        plan,
        contains(
          contains('SEARCH f USING INDEX idx_folders_position (parent_id=?)'),
        ),
      );
    });

    test('the folder cascade finds its notes through the note position '
        'index', () async {
      final folder = await db.folderDao.createFolder(name: 'Log');
      final plan = await planOf(
        () => db.folderDao.softDeleteFolderWithDescendants(folder.id),
        containing: 'UPDATE notes',
      );
      expect(
        plan,
        contains(
          contains(
            'SEARCH notes USING COVERING INDEX idx_notes_position '
            '(folder_id=?)',
          ),
        ),
      );
    });

    // The cascade walks through tombstones (review B8), which the partial
    // position index does not hold: a tombstone step inside the recursion
    // searched every folder tombstone once per folder it reached.
    test('the folder cascade seeks its live subfolders through the folder '
        'position index and reads the tombstones in one pass of folders, '
        'looked up among the reached rows', () async {
      final folder = await db.folderDao.createFolder(name: 'Log');
      final plan = await planOf(
        () => db.folderDao.softDeleteFolderWithDescendants(folder.id),
        containing: 'WITH RECURSIVE',
      );
      expect(
        plan,
        contains(
          contains('SEARCH f USING INDEX idx_folders_position (parent_id=?)'),
        ),
      );
      expect(plan.where((line) => line.startsWith('SCAN f')), hasLength(1));
      expect(
        plan,
        contains(allOf(startsWith('SEARCH d USING'), endsWith('(id=?)'))),
      );
      expect(plan, isNot(contains(startsWith('SEARCH f USING AUTOMATIC'))));
    });
  });

  group('sync outbox', () {
    test('the queue\'s head is read in index order, never sorted', () async {
      final plan = await planOf(() => db.syncOutboxDao.pending(limit: 50));
      expect(plan, usesIndex('idx_sync_outbox_order'));
      expect(plan, isNot(sortsInMemory));
    });

    test('a resumed page is a range seek on the push-order index', () async {
      // The post-bind drain pages through every row of every synced table;
      // a page that scanned from the head, or sorted, would cost the whole
      // queue each time.
      final plan = await planOf(
        () => db.syncOutboxDao.pending(
          limit: 50,
          after: (hlc: 'h', table: 'notes', rowKey: 'k'),
        ),
      );
      expect(
        plan,
        contains(
          contains(
            'SEARCH sync_outbox USING INDEX idx_sync_outbox_order '
            '((hlc,table_name,row_key)>(?,?,?))',
          ),
        ),
      );
      expect(plan, isNot(sortsInMemory));
    });
  });
}

CalendarEventsCompanion _event(String id) {
  return CalendarEventsCompanion.insert(
    id: id,
    title: 'Leg day',
    category: 'gym',
    startDate: DateTime.utc(2026, 8, 1),
    ruleKind: 'daily',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );
}

EventOccurrenceDescriptionsCompanion _occurrence(String eventId) {
  return EventOccurrenceDescriptionsCompanion.insert(
    eventId: eventId,
    day: DateTime.utc(2026, 8, 10),
    description: 'squats felt heavy',
    createdAt: DateTime.now(),
    updatedAt: DateTime.now(),
  );
}
