import 'dart:ui' show Locale;

import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:anta/constants/app_constants.dart';
import 'package:anta/database/chunking/chunk_hasher.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/share_notice.dart';
import 'package:anta/repositories/folder_repository.dart';
import 'package:anta/repositories/note_repository.dart';
import 'package:anta/services/calendar_event_service.dart';
import 'package:anta/services/counter_service.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/pairing_service.dart';
import 'package:anta/services/sync/app_sync_apply_hooks.dart';
import 'package:anta/services/sync/open_note_registry.dart';
import 'package:anta/services/sync/sync_apply_hooks.dart';
import 'package:anta/services/sync/sync_table_binding.dart';

import '../../database/support/db_test_support.dart';

/// The production hooks against an in-memory database: the real
/// repositories, storage service and counter service, recorders for the
/// calendar, the alerts and the vocabularies.
void main() {
  late AppDatabase db;
  late NoteRepository notes;
  late FolderRepository folders;
  late NoteStorageService storage;
  late CounterService counters;
  late List<String> calls;
  late AppSyncApplyHooks hooks;

  /// The notes an open editor is holding unsaved, for the copy D3 leaves to
  /// the editor (R99), and how often the copy's language was resolved (R104).
  late Set<String> editorNotes;
  late int stringsResolved;
  Object? stringsFailure;
  Object? calendarFailure;
  final now = DateTime(2026, 10, 24, 9, 5);

  setUpAll(() => initializeDateFormatting('en'));

  setUp(() async {
    db = await openTestDatabase();
    notes = NoteRepository(database: db);
    folders = FolderRepository(database: db);
    storage = NoteStorageService(repository: notes);
    counters = await CounterService.forTesting(db);
    calls = [];
    editorNotes = {};
    stringsResolved = 0;
    stringsFailure = null;
    calendarFailure = null;
    Future<void> Function() record(String name) =>
        () async => calls.add(name);
    hooks = AppSyncApplyHooks(
      notes: () => notes,
      folders: () => folders,
      noteStorage: () => storage,
      counters: () async => counters,
      reloadCalendar: (_) async {
        calls.add('calendar');
        if (calendarFailure != null) throw calendarFailure!;
      },
      reloadAlerts: record('alerts'),
      reconcileAlerts: record('reconcile'),
      reloadVocabularies: record('vocabularies'),
      reloadCharts: record('charts'),
      strings: () async {
        stringsResolved++;
        if (stringsFailure != null) throw stringsFailure!;
        return lookupAppLocalizations(const Locale('en'));
      },
      editorClaimsFiling: editorNotes.contains,
      now: () => now,
    );
  });

  tearDown(() async {
    await counters.flush();
    await db.close();
  });

  SyncAppliedRow row(
    String key,
    MergeResult result, {
    bool tombstone = false,
    bool moved = false,
    String? previousParent,
    String? content,
  }) => SyncAppliedRow(
    rowKey: key,
    result: result,
    tombstone: tombstone,
    moved: moved,
    previousParent: previousParent,
    content: content,
  );

  group('afterPage', () {
    test('announces each changed note as created, updated or deleted, and '
        'passes over the rest', () async {
      final inserted = await db.noteDao.createNote(folderId: 'f1', title: 'A');
      final applied = await db.noteDao.createNote(folderId: 'f1', title: 'B');
      final gone = await db.noteDao.createNote(folderId: 'f2', title: 'C');
      final kept = await db.noteDao.createNote(folderId: 'f1', title: 'D');
      await db.customStatement('UPDATE notes SET is_deleted = 1 WHERE id = ?', [
        gone.id,
      ]);
      final changes = <NoteChange>[];
      final subscription = notes.noteChanges.listen(changes.add);
      addTearDown(subscription.cancel);

      await hooks.afterPage('notes', [
        row(inserted.id, MergeResult.inserted),
        row(applied.id, MergeResult.applied),
        row(gone.id, MergeResult.applied, tombstone: true),
        row(kept.id, MergeResult.keptLocal),
        row('unseen', MergeResult.unchanged),
      ]);
      await pumpEventQueue();

      expect(
        {for (final c in changes) c.noteId: (c.type, c.folderId)},
        {
          inserted.id: (NoteChangeType.created, 'f1'),
          applied.id: (NoteChangeType.updated, 'f1'),
          gone.id: (NoteChangeType.deleted, 'f2'),
        },
      );
      expect(
        changes.firstWhere((c) => c.noteId == applied.id).note!.title,
        'B',
      );
      expect(changes.every((c) => c.remote), isTrue);
    });

    test('a local write is not remote; only a merged change is', () async {
      final changes = <NoteChange>[];
      final subscription = notes.noteChanges.listen(changes.add);
      addTearDown(subscription.cancel);

      final note = await storage.createNote(
        folderId: 'f1',
        title: 'Log',
        content: 'mine',
      );
      await hooks.afterPage('notes', [row(note.id, MergeResult.applied)]);
      await pumpEventQueue();

      expect(
        [for (final c in changes) (c.type, c.remote)],
        [(NoteChangeType.created, false), (NoteChangeType.updated, true)],
      );
    });

    test('a note merged into another folder is announced as moved from the '
        'old one beside the update', () async {
      final note = await db.noteDao.createNote(folderId: 'f1', title: 'Log');
      final outcome = await db.noteDao.mergeNoteDocument(
        note.copyWith(folderId: 'f2', hlcTimestamp: 'ffffffffffff:0000:remote'),
        'body',
      );
      expect((outcome.moved, outcome.previousParent), (true, 'f1'));
      final changes = <NoteChange>[];
      final subscription = notes.noteChanges.listen(changes.add);
      addTearDown(subscription.cancel);

      await hooks.afterPage('notes', [
        row(
          note.id,
          outcome.result,
          moved: outcome.moved,
          previousParent: outcome.previousParent,
        ),
      ]);
      await pumpEventQueue();

      expect(
        [
          for (final c in changes)
            (c.type, c.folderId, c.sourceFolderId, c.remote),
        ],
        [
          (NoteChangeType.updated, 'f2', null, true),
          (NoteChangeType.moved, 'f2', 'f1', true),
        ],
      );
    });

    test(
      'a folder merged out of the root is announced as moved from it',
      () async {
        final parent = await db.folderDao.createFolder(name: 'Parent');
        final folder = await db.folderDao.createFolder(name: 'Child');
        final outcome = await db.folderDao.mergeFolder(
          folder.copyWith(
            parentId: Value(parent.id),
            hlcTimestamp: 'ffffffffffff:0000:remote',
          ),
        );
        expect((outcome.moved, outcome.previousParent), (true, null));
        final changes = <FolderChange>[];
        final subscription = folders.folderChanges.listen(changes.add);
        addTearDown(subscription.cancel);

        await hooks.afterPage('folders', [
          row(
            folder.id,
            outcome.result,
            moved: outcome.moved,
            previousParent: outcome.previousParent,
          ),
        ]);
        await pumpEventQueue();

        expect(
          [
            for (final c in changes)
              (c.type, c.parentId, c.sourceParentId, c.remote),
          ],
          [
            (FolderChangeType.updated, parent.id, null, true),
            (FolderChangeType.moved, parent.id, null, true),
          ],
        );
      },
    );

    test(
      'a note merged live over its tombstone is announced as updated',
      () async {
        final note = await db.noteDao.createNote(folderId: 'f1', title: 'Log');
        await db.noteDao.softDeleteNote(note.id);
        final remote = (await db.noteDao.getNoteById(note.id))!.copyWith(
          isDeleted: false,
          hlcTimestamp: 'ffffffffffff:0000:remote',
        );
        final outcome = await db.noteDao.mergeNoteDocument(remote, 'back');
        final changes = <NoteChange>[];
        final subscription = notes.noteChanges.listen(changes.add);
        addTearDown(subscription.cancel);

        await hooks.afterPage('notes', [row(note.id, outcome.result)]);
        await pumpEventQueue();

        expect(outcome.result, MergeResult.applied);
        expect([for (final c in changes) c.type], [NoteChangeType.updated]);
      },
    );

    test(
      'drops a merged note\'s cached row and body before announcing',
      () async {
        final note = await storage.createNote(
          folderId: 'f1',
          title: 'Log',
          content: 'mine',
        );
        expect(await notes.loadContent(note.id), 'mine');
        // A pull replaced the row and its chunks beneath the repository.
        final merged = (await db.noteDao.getNoteById(
          note.id,
        ))!.copyWith(title: 'Merged', hlcTimestamp: 'ffffffffffff:0000:remote');
        await db.noteDao.mergeNoteDocument(merged, 'theirs');
        String? seenContent;
        final subscription = notes.noteChanges.listen((_) async {
          seenContent = await notes.loadContent(note.id);
        });
        addTearDown(subscription.cancel);

        await hooks.afterPage('notes', [row(note.id, MergeResult.applied)]);
        await pumpEventQueue();

        expect(seenContent, 'theirs');
        expect((await notes.getNoteById(note.id))!.title, 'Merged');
      },
    );

    test('the body a merged row carries is what the announcement hands the '
        'editor, and it is not cached (R4, R6)', () async {
      final note = await storage.createNote(
        folderId: 'f1',
        title: 'Log',
        content: 'mine',
      );
      final changes = <NoteChange>[];
      final subscription = notes.noteChanges.listen(changes.add);
      addTearDown(subscription.cancel);

      // The row still holds the local text — a save that committed after the
      // page did — and the page's own body is the one the editor must see.
      await hooks.afterPage('notes', [
        row(note.id, MergeResult.applied, content: 'theirs'),
      ]);
      await pumpEventQueue();

      expect(changes.single.remoteContent, 'theirs');
      expect(notes.isContentCached(note.id), isFalse);
    });

    test('announces each changed folder', () async {
      final inserted = await db.folderDao.createFolder(name: 'New');
      final gone = await db.folderDao.createFolder(name: 'Gone');
      await db.customStatement(
        'UPDATE folders SET is_deleted = 1 WHERE id = ?',
        [gone.id],
      );
      final changes = <FolderChange>[];
      final subscription = folders.folderChanges.listen(changes.add);
      addTearDown(subscription.cancel);

      await hooks.afterPage('folders', [
        row(inserted.id, MergeResult.inserted),
        row(gone.id, MergeResult.applied, tombstone: true),
      ]);
      await pumpEventQueue();

      expect(
        {for (final c in changes) c.folderId: c.type},
        {
          inserted.id: FolderChangeType.created,
          gone.id: FolderChangeType.deleted,
        },
      );
    });

    test('a row that is gone outright — a shared one that left, of which '
        'nothing is left to read — is announced as a remote deletion in the '
        'list it stood in, beside the rows that changed', () async {
      final kept = await db.folderDao.createFolder(name: 'Kept');
      final folderChanges = <FolderChange>[];
      final noteChanges = <NoteChange>[];
      final subscriptions = [
        folders.folderChanges.listen(folderChanges.add),
        notes.noteChanges.listen(noteChanges.add),
      ];
      addTearDown(() async {
        for (final subscription in subscriptions) {
          await subscription.cancel();
        }
      });
      SyncAppliedRow gone(String key, String? parent) => SyncAppliedRow(
        rowKey: key,
        result: MergeResult.applied,
        tombstone: true,
        gone: true,
        previousParent: parent,
      );

      await hooks.afterPage('folders', [
        gone('left-top', null),
        gone('left-inner', 'left-top'),
        row(kept.id, MergeResult.inserted),
      ]);
      await hooks.afterPage('notes', [gone('left-note', 'left-inner')]);
      await pumpEventQueue();

      expect(
        [
          for (final change in folderChanges)
            (change.folderId, change.type, change.parentId, change.remote),
        ],
        [
          ('left-top', FolderChangeType.deleted, null, true),
          ('left-inner', FolderChangeType.deleted, 'left-top', true),
          (kept.id, FolderChangeType.created, null, true),
        ],
      );
      expect(
        [
          for (final change in noteChanges)
            (change.noteId, change.type, change.folderId, change.remote),
        ],
        [('left-note', NoteChangeType.deleted, 'left-inner', true)],
      );
    });

    test('a counter page reloads the counters right after it, keeping a '
        'pending tap, and fires the changes signal', () async {
      final id = await counters.addCounter(name: 'Sets', startValue: 3);
      await counters.incrementGlobal(id);
      await db.counterDao.upsertValue(id, '', 8);
      var fired = 0;
      final subscription = counters.changes.listen((_) => fired++);
      addTearDown(subscription.cancel);

      await hooks.afterPage('counter_values', [
        row('$id|', MergeResult.applied),
      ]);
      await pumpEventQueue();

      expect(counters.getGlobalValue(id), 9);
      expect(fired, 1);
    });

    test('a counter page that changed nothing reloads nothing', () async {
      var fired = 0;
      final subscription = counters.changes.listen((_) => fired++);
      addTearDown(subscription.cancel);

      await hooks.afterPage('counters', [row('c1', MergeResult.keptLocal)]);
      await pumpEventQueue();

      expect(fired, 0);
    });

    test('announces nothing for the other tables', () async {
      final changes = <NoteChange>[];
      final subscription = notes.noteChanges.listen(changes.add);
      addTearDown(subscription.cancel);

      await hooks.afterPage('calendar_events', [
        row('e1', MergeResult.applied),
      ]);
      await pumpEventQueue();

      expect(changes, isEmpty);
      expect(calls, isEmpty);
    });
  });

  group('beforePage', () {
    test('flushes a pending counter tap before a counter page', () async {
      final id = await counters.addCounter(name: 'Sets', startValue: 3);
      await counters.incrementGlobal(id);
      expect((await db.counterDao.getValuesForNote(''))[id], 3);

      await hooks.beforePage('counter_values');

      expect((await db.counterDao.getValuesForNote(''))[id], 4);
    });

    test('leaves a pending tap alone before another table', () async {
      final id = await counters.addCounter(name: 'Sets', startValue: 3);
      await counters.incrementGlobal(id);

      await hooks.beforePage('notes');

      expect((await db.counterDao.getValuesForNote(''))[id], 3);
    });
  });

  group('afterRun', () {
    test(
      'the calendar reloads once, then the alerts are reconciled once',
      () async {
        await hooks.afterRun({
          SyncInvalidation.calendar,
          SyncInvalidation.alerts,
        });

        expect(calls, ['calendar', 'reconcile']);
      },
    );

    test('alerts alone reload the alert services, then reconcile', () async {
      await hooks.afterRun({SyncInvalidation.alerts});

      expect(calls, ['alerts', 'reconcile']);
    });

    test('vocabularies reload; notes and folders reach no recorder', () async {
      await hooks.afterRun({
        SyncInvalidation.notes,
        SyncInvalidation.folders,
        SyncInvalidation.vocabularies,
      });

      expect(calls, ['vocabularies']);
    });

    test('charts reload after the notes they read', () async {
      // The note branch drops a cache rather than calling a seam, so the
      // repository accessor — reached only there in `afterRun` — stands for
      // it.
      final ordered = AppSyncApplyHooks(
        notes: () {
          calls.add('notes');
          return notes;
        },
        folders: () => folders,
        noteStorage: () => storage,
        counters: () async => counters,
        reloadCharts: () async => calls.add('charts'),
        now: () => now,
      );

      await ordered.afterRun({SyncInvalidation.notes, SyncInvalidation.charts});

      expect(calls, ['notes', 'charts']);
    });

    test('the calendar alone still reconciles the alerts', () async {
      await hooks.afterRun({SyncInvalidation.calendar});

      expect(calls, ['calendar', 'reconcile']);
    });

    test('counters are left to their pages', () async {
      final id = await counters.addCounter(name: 'Sets', startValue: 3);
      await db.counterDao.upsertValue(id, '', 8);

      await hooks.afterRun({SyncInvalidation.counters});

      expect(counters.getGlobalValue(id), 3);
      expect(calls, isEmpty);
    });

    test('an alerts-only pull tells the open calendar too, through the real '
        'reload (R78, R85)', () async {
      // The app's own static, not the recorder: what it does after the two
      // alert services is what an open calendar page and the Alerts hub
      // hear, and only the dispatch order was pinned until now.
      final live = AppSyncApplyHooks(
        notes: () => notes,
        folders: () => folders,
        noteStorage: () => storage,
        counters: () async => counters,
        reconcileAlerts: () async => calls.add('reconcile'),
        strings: () async => lookupAppLocalizations(const Locale('en')),
        now: () => now,
      );
      var signalled = 0;
      final subscription = CalendarEventService.externalChanges.listen(
        (_) => signalled++,
      );
      addTearDown(subscription.cancel);

      await live.afterRun({SyncInvalidation.alerts});
      await pumpEventQueue();

      expect(signalled, 1);
      expect(calls, ['reconcile']);
    });

    test('one failing effect does not stop the others', () async {
      calendarFailure = StateError('no gateway');

      await hooks.afterRun({
        SyncInvalidation.calendar,
        SyncInvalidation.alerts,
        SyncInvalidation.vocabularies,
      });

      expect(calls, ['calendar', 'reconcile', 'vocabularies']);
    });
  });

  group('afterRun after a shared read: the notices (share surfaces §6.14)', () {
    late List<ShareNotice> notices;
    late Set<String> armed;
    late Set<String> partnerCategories;
    Object? noticeFailure;
    Object? armedFailure;
    late AppSyncApplyHooks sharing;
    late PairEnding Function(String? endedPair) ending;
    late List<String?> endingsAsked;

    setUp(() {
      notices = [];
      armed = {};
      partnerCategories = {};
      noticeFailure = null;
      armedFailure = null;
      ending = (_) => (byPartner: false, name: null);
      endingsAsked = [];
      sharing = AppSyncApplyHooks(
        pairEnding: (pair) async {
          endingsAsked.add(pair);
          return ending(pair);
        },
        notes: () => notes,
        folders: () => folders,
        noteStorage: () => storage,
        counters: () async => counters,
        reloadCalendar: (_) async => calls.add('calendar'),
        reloadAlerts: () async => calls.add('alerts'),
        reconcileAlerts: () async => calls.add('reconcile'),
        reloadVocabularies: () async => calls.add('vocabularies'),
        armedEvents: (ids) async {
          calls.add('armed ${(ids.toList()..sort()).join(',')}');
          if (armedFailure != null) throw armedFailure!;
          return armed.intersection(ids);
        },
        sharedCategories: () async {
          calls.add('categories');
          return partnerCategories;
        },
        notify: (notice) {
          calls.add('notice');
          if (noticeFailure != null) throw noticeFailure!;
          notices.add(notice);
        },
        strings: () async => lookupAppLocalizations(const Locale('en')),
        now: () => now,
      );
    });

    const calendar = {SyncInvalidation.calendar, SyncInvalidation.alerts};

    SharedEventArrival arrival(String id, String category) =>
        (id: id, title: 'Event $id', category: category);

    group('an event that left', () {
      const left = SharedReadChanges(
        left: [
          (id: 'e1', title: 'Night shift'),
          (id: 'e2', title: 'Gym'),
          (id: 'e3', title: 'Lunch'),
        ],
      );

      test('the registrations are asked before the reconcile cancels them; '
          'one notice names the armed ones, after the reloads', () async {
        armed = {'e1', 'e3', 'other'};

        await sharing.afterRun(calendar, shared: left);

        expect(calls, ['armed e1,e2,e3', 'calendar', 'reconcile', 'notice']);
        expect(notices, [
          const ShareLeftWithAlert([
            (id: 'e1', title: 'Night shift'),
            (id: 'e3', title: 'Lunch'),
          ]),
        ]);
      });

      test('an un-share names the partner as the pairing names them', () async {
        armed = {'e1'};
        ending = (_) => (byPartner: false, name: 'Maria');

        await sharing.afterRun(calendar, shared: left);

        expect(endingsAsked, [null]);
        expect(notices, [
          const ShareLeftWithAlert([
            (id: 'e1', title: 'Night shift'),
          ], partnerName: 'Maria'),
        ]);
      });

      group('with the pair forgotten (D35)', () {
        final forgotten = SharedReadChanges(
          left: left.left,
          endedPair: 'pair-1',
        );

        test('ended by the partner, or their account gone: told, with the '
            'name kept from the pair', () async {
          armed = {'e1'};
          ending = (pair) => (byPartner: true, name: 'Maria');

          await sharing.afterRun(calendar, shared: forgotten);

          expect(endingsAsked, ['pair-1']);
          expect(notices, [
            const ShareLeftWithAlert([
              (id: 'e1', title: 'Night shift'),
            ], partnerName: 'Maria'),
          ]);
        });

        test('ended by me — my Unpair — nothing is said, and the pass still '
            'takes the alerts off', () async {
          armed = {'e1'};
          ending = (pair) => (byPartner: false, name: 'Maria');

          await sharing.afterRun(calendar, shared: forgotten);

          expect(endingsAsked, ['pair-1']);
          expect(notices, isEmpty);
          expect(calls, contains('reconcile'));
        });

        test('who ended it cannot be read: nothing is said', () async {
          armed = {'e1'};
          ending = (_) => throw StateError('no pairing');

          await sharing.afterRun(calendar, shared: forgotten);

          expect(notices, isEmpty);
        });
      });

      test('the app\'s read: an alert whose time has passed, its row not '
          'swept yet, is armed no more; one still ahead is', () async {
        Future<void> arm(String eventId, int osId, DateTime fireAt) =>
            db.alertRegistrationDao.put(
              AlertRegistrationsCompanion.insert(
                osId: Value(osId),
                alertId: 'a$osId',
                eventId: eventId,
                day: 0,
                fireAt: fireAt.millisecondsSinceEpoch,
                backend: 'fake',
                createdAt: now,
                updatedAt: now,
              ),
            );
        final wall = DateTime.now();
        await arm('rang', 1, wall.subtract(const Duration(hours: 1)));
        await arm('ahead', 2, wall.add(const Duration(hours: 1)));

        expect(await AppSyncApplyHooks.armedEventsIn(db, {'rang', 'ahead'}), {
          'ahead',
        });
      });

      test('with no alert armed on any, nothing is said', () async {
        await sharing.afterRun(calendar, shared: left);

        expect(calls, ['armed e1,e2,e3', 'calendar', 'reconcile']);
        expect(notices, isEmpty);
      });

      test('registrations that cannot be read cost the notice, never the '
          'run', () async {
        armed = {'e1'};
        armedFailure = StateError('closed');

        await sharing.afterRun(calendar, shared: left);

        expect(calls, ['armed e1,e2,e3', 'calendar', 'reconcile']);
        expect(notices, isEmpty);
      });
    });

    group('what arrived', () {
      test('a category alone: its id, and no read of what is shared', () async {
        await sharing.afterRun(
          calendar,
          shared: const SharedReadChanges(categoryIds: ['climb']),
        );

        expect(calls, ['calendar', 'reconcile', 'notice']);
        expect(notices, [
          const ShareArrived(categoryIds: ['climb']),
        ]);
      });

      test('three categories at one read are one notice', () async {
        await sharing.afterRun(
          calendar,
          shared: const SharedReadChanges(categoryIds: ['a', 'b', 'c']),
        );

        expect(notices, [
          const ShareArrived(categoryIds: ['a', 'b', 'c']),
        ]);
      });

      test('a category with its events: the events are not listed', () async {
        await sharing.afterRun(
          calendar,
          shared: SharedReadChanges(
            categoryIds: const ['climb'],
            events: [arrival('e1', 'climb'), arrival('e2', 'climb')],
          ),
        );

        expect(calls, isNot(contains('categories')));
        expect(notices, [
          const ShareArrived(categoryIds: ['climb']),
        ]);
      });

      test('an event shared one by one is listed by its title, once the '
          'calendar reloaded', () async {
        await sharing.afterRun(
          calendar,
          shared: SharedReadChanges(events: [arrival('e1', 'general')]),
        );

        expect(calls, ['calendar', 'reconcile', 'categories', 'notice']);
        expect(notices, [
          const ShareArrived(events: [(id: 'e1', title: 'Event e1')]),
        ]);
      });

      test('a single event beside a category: both, the category\'s own '
          'events left out', () async {
        await sharing.afterRun(
          calendar,
          shared: SharedReadChanges(
            categoryIds: const ['climb'],
            events: [arrival('e1', 'climb'), arrival('e2', 'general')],
          ),
        );

        expect(notices, [
          const ShareArrived(
            categoryIds: ['climb'],
            events: [(id: 'e2', title: 'Event e2')],
          ),
        ]);
      });

      test('an event into a category already shared — their own, a built-in '
          'they share, or one hidden here — is no news', () async {
        partnerCategories = {'climb', 'gym'};

        await sharing.afterRun(
          calendar,
          shared: SharedReadChanges(
            events: [arrival('e1', 'climb'), arrival('e2', 'gym')],
          ),
        );

        expect(calls, ['calendar', 'reconcile', 'categories']);
        expect(notices, isEmpty);
      });

      test(
        'a built-in newly shared touches no cache and is still told',
        () async {
          await sharing.afterRun(
            const {},
            shared: const SharedReadChanges(categoryIds: ['gym']),
          );

          expect(calls, ['notice']);
          expect(notices, [
            const ShareArrived(categoryIds: ['gym']),
          ]);
        },
      );
    });

    test('what left and what arrived in one run: one notice of each, the '
        'alert first', () async {
      armed = {'old'};

      await sharing.afterRun(
        calendar,
        shared: SharedReadChanges(
          categoryIds: const ['climb'],
          events: [arrival('e1', 'general')],
          left: const [(id: 'old', title: 'Old shift')],
        ),
      );

      expect(notices, [
        const ShareLeftWithAlert([(id: 'old', title: 'Old shift')]),
        const ShareArrived(
          categoryIds: ['climb'],
          events: [(id: 'e1', title: 'Event e1')],
        ),
      ]);
    });

    test(
      'a run that changed nothing shared says nothing and asks nothing',
      () async {
        await sharing.afterRun(calendar);

        expect(calls, ['calendar', 'reconcile']);
        expect(notices, isEmpty);
      },
    );

    test('a poster that throws fails neither the run nor the other '
        'notice', () async {
      armed = {'old'};
      noticeFailure = StateError('closed');

      await sharing.afterRun(
        {...calendar, SyncInvalidation.vocabularies},
        shared: const SharedReadChanges(
          categoryIds: ['climb'],
          left: [(id: 'old', title: 'Old shift')],
        ),
      );

      expect(calls, [
        'armed old',
        'calendar',
        'reconcile',
        'vocabularies',
        'notice',
        'notice',
      ]);
    });
  });

  group('fileConflictCopy', () {
    Future<Note> loser() async {
      final note = await db.noteDao.createNote(
        folderId: 'f1',
        title: 'Squat log',
        label: ItemLabel.teal,
        content: 'theirs',
      );
      await db.noteDao.createNote(folderId: 'f1', title: 'Other');
      return note;
    }

    Future<List<Note>> copies() async => (await db.noteDao.getNotesByFolder(
      'f1',
    )).where((n) => n.title.startsWith('Squat log (')).toList();

    const stamp = 'Oct 24, 2026 09:05';

    test('files the losing text beside the note, stamped and queued, and '
        'returns its id', () async {
      final note = await loser();
      await db.syncOutboxDao.clear();

      final id = await hooks.fileConflictCopy(
        SyncNoteConflict(loser: note, loserContent: 'my unpushed set'),
      );

      final copy = (await copies()).single;
      expect(id, copy.id);
      expect(copy.title, 'Squat log (conflict copy, $stamp)');
      expect(await db.contentChunkDao.loadContent(copy.id), 'my unpushed set');
      expect(ItemLabel.fromStorage(copy.label), ItemLabel.teal);
      expect(copy.folderId, 'f1');
      expect(
        copy.position,
        2 * AppConstants.positionStride,
        reason: "the folder's next free position, one stride past the last",
      );
      final queued = [
        for (final e in await db.syncOutboxDao.pending())
          '${e.syncedTable}/${e.rowKey}',
      ];
      // Its one chunk too, ahead of it in the queue: the copy's body
      // travels as its own document (scalability record S6).
      expect(queued, [
        'content_chunks/${ChunkHasher.hash('my unpushed set')}',
        'notes/${copy.id}',
      ]);
    });

    test('files nothing for a note an open editor holds unsaved: that page '
        'files the arriving body itself (R99)', () async {
      final note = await loser();
      editorNotes.add(note.id);

      final id = await hooks.fileConflictCopy(
        SyncNoteConflict(loser: note, loserContent: 'my unpushed set'),
      );

      expect(id, isNull);
      expect(await copies(), isEmpty);
    });

    group('a claim an open editor made ends', () {
      late List<String> released;
      late Note note;

      /// [hooks] ask for a copy of [note], and the editor that has it takes
      /// that on.
      Future<void> claim() async {
        await hooks.beforePage('notes');
        final id = await hooks.fileConflictCopy(
          SyncNoteConflict(loser: note, loserContent: 'my unpushed set'),
        );
        expect(id, isNull);
        expect(released, isEmpty);
      }

      setUp(() async {
        released = [];
        final subscription = OpenNoteRegistry.released.listen(released.add);
        addTearDown(subscription.cancel);
        note = await loser();
        editorNotes.add(note.id);
      });

      test('by its announcement, with no release beside it', () async {
        final changes = <NoteChange>[];
        final subscription = notes.noteChanges.listen(changes.add);
        addTearDown(subscription.cancel);

        await claim();
        await hooks.afterPage('notes', [row(note.id, MergeResult.applied)]);
        await pumpEventQueue();
        expect(changes.single.noteId, note.id);
        expect(released, isEmpty);

        await db.customStatement(
          'UPDATE notes SET is_deleted = 1 WHERE id = ?',
          [note.id],
        );
        await claim();
        await hooks.afterPage('notes', [
          row(note.id, MergeResult.applied, tombstone: true),
        ]);
        await pumpEventQueue();
        expect(changes.last.type, NoteChangeType.deleted);
        expect(released, isEmpty);
      });

      test('by a release where its page is rolled back, once', () async {
        await claim();
        hooks.pageRolledBack('folders');
        expect(released, isEmpty);
        hooks.pageRolledBack('notes');
        expect(released, [note.id]);

        hooks.pageRolledBack('notes');
        await hooks.beforePage('notes');
        await hooks.afterPage('notes', const []);
        expect(released, hasLength(1));
      });

      test('by a release where its page kept the local text', () async {
        await claim();
        await hooks.afterPage('notes', [row(note.id, MergeResult.keptLocal)]);
        expect(released, [note.id]);
      });

      test('by an announcement of what was merged where its rows cannot be '
          'read, and by no release: the page is committed', () async {
        final changes = <NoteChange>[];
        final subscription = notes.noteChanges.listen(changes.add);
        addTearDown(subscription.cancel);
        await claim();
        await db.close();
        await hooks.afterPage('notes', [
          row(note.id, MergeResult.applied, content: 'theirs now'),
          row('gone', MergeResult.applied, tombstone: true),
        ]);
        await pumpEventQueue();
        expect(released, isEmpty);
        expect(
          [for (final c in changes) (c.noteId, c.type, c.remoteContent)],
          [
            (note.id, NoteChangeType.updated, 'theirs now'),
            ('gone', NoteChangeType.deleted, null),
          ],
        );
        expect(changes.every((change) => change.remote), isTrue);
        db = await openTestDatabase();
      });

      test('by a release where the merged note is not found to announce, '
          'though another of its page is', () async {
        await claim();
        final other = await db.noteDao.createNote(folderId: 'f1', title: 'O');
        await db.customStatement('DELETE FROM notes WHERE id = ?', [note.id]);
        await hooks.afterPage('notes', [
          row(note.id, MergeResult.applied),
          row(other.id, MergeResult.applied),
        ]);
        expect(released, [note.id]);
      });

      test('and a quit can wait for its page, from the commit to the '
          'announcement', () async {
        await claim();
        expect(OpenNoteRegistry.announcing(note.id), isNull);
        var announced = false;
        final subscription = notes.noteChanges.listen((_) => announced = true);
        addTearDown(subscription.cancel);
        final committed = <Set<String>?>[];
        final commits = OpenNoteRegistry.committed.listen(committed.add);
        addTearDown(commits.cancel);
        final page = hooks.afterPage('notes', [
          row(note.id, MergeResult.applied),
        ]);
        expect(committed, [
          {note.id},
        ], reason: 'an editor is to know before a text that waited can land');
        expect(
          OpenNoteRegistry.announcing('another'),
          isNull,
          reason: 'the page has no change of it',
        );
        await OpenNoteRegistry.announcing(note.id)!;
        expect(announced, isTrue);
        await page;
        expect(OpenNoteRegistry.announcing(note.id), isNull);
        final folders = hooks.afterPage('folders', [
          row(note.id, MergeResult.applied),
        ]);
        expect(OpenNoteRegistry.announcing(note.id), isNull);
        await folders;
        expect(committed, hasLength(1));
      });

      test('which is over once the last note of a full page has been heard of '
          'too', () async {
        final ids = [
          for (var i = 0; i < 50; i++)
            (await db.noteDao.createNote(folderId: 'f1', title: 'N$i')).id,
        ];
        final heard = <String>[];
        final subscription = notes.noteChanges.listen(
          (change) => heard.add(change.noteId),
        );
        addTearDown(subscription.cancel);
        final page = hooks.afterPage('notes', [
          for (final id in ids) row(id, MergeResult.applied),
        ]);
        await OpenNoteRegistry.announcing(ids.first)!;
        expect(heard, unorderedEquals(ids));
        await page;
      });

      test('by the next notes page at the latest', () async {
        await claim();
        await hooks.beforePage('notes');
        expect(released, [note.id]);
      });
    });

    test('files the incoming text even for a note an open editor holds: the '
        'merge kept that page\'s row, and the text that lost is one it never '
        'showed (scalability S8)', () async {
      final note = await loser();
      editorNotes.add(note.id);

      final id = await hooks.fileConflictCopy(
        SyncNoteConflict(
          loser: note,
          loserContent: 'their kept-out set',
          incoming: true,
        ),
      );

      final copy = (await copies()).single;
      expect(id, copy.id);
      expect(
        await db.contentChunkDao.loadContent(copy.id),
        'their kept-out set',
      );
      expect(await db.contentChunkDao.loadContent(note.id), 'theirs');
    });

    test('a copy is still filed for a note no editor holds', () async {
      final note = await loser();
      editorNotes.add('another-note');

      final id = await hooks.fileConflictCopy(
        SyncNoteConflict(loser: note, loserContent: 'my unpushed set'),
      );

      expect(id, isNotNull);
      expect(await copies(), hasLength(1));
    });

    test("resolves the copy's language before the page, never from inside "
        'its transaction (R104)', () async {
      final note = await loser();

      await hooks.beforePage('notes');
      expect(stringsResolved, 1, reason: 'outside the page transaction');

      await db.transaction(
        () => hooks.fileConflictCopy(
          SyncNoteConflict(loser: note, loserContent: 'my unpushed set'),
        ),
      );

      expect(stringsResolved, 1);
      expect(
        (await copies()).single.title,
        'Squat log (conflict copy, $stamp)',
      );
    });

    test('a language that cannot be read fails the page before its '
        'transaction, never from inside it (R139)', () async {
      stringsFailure = StateError('no locale');

      await expectLater(hooks.beforePage('notes'), throwsStateError);
      expect(stringsResolved, 1);
    });

    test('the page\'s language does not outlive the page (R147)', () async {
      await hooks.beforePage('notes');
      await hooks.afterPage('notes', const []);
      final note = await loser();

      await hooks.fileConflictCopy(
        SyncNoteConflict(loser: note, loserContent: 'my unpushed set'),
      );

      expect(stringsResolved, 2, reason: 'the next page resolves afresh');
    });

    test(
      'nor a notes page halted before its afterPage (review X-14)',
      () async {
        await hooks.beforePage('notes');
        // Halted: the engine goes on to the next page with no afterPage.
        await hooks.beforePage('folders');
        final note = await loser();

        await hooks.fileConflictCopy(
          SyncNoteConflict(loser: note, loserContent: 'my unpushed set'),
        );

        expect(stringsResolved, 2, reason: 'no page language survives a page');
      },
    );

    test('files inside the page transaction and rolls back with it', () async {
      final note = await loser();
      final conflict = SyncNoteConflict(loser: note, loserContent: 'one');

      await db.transaction(() => hooks.fileConflictCopy(conflict));
      expect(await copies(), hasLength(1));

      await expectLater(
        db.transaction(() async {
          await hooks.fileConflictCopy(conflict);
          throw StateError('the page failed');
        }),
        throwsStateError,
      );
      expect(await copies(), hasLength(1));
    });

    test('a failure reaches the caller', () async {
      final note = await loser();
      await db.close();

      await expectLater(
        hooks.fileConflictCopy(
          SyncNoteConflict(loser: note, loserContent: 'one'),
        ),
        throwsA(anything),
      );
      db = await openTestDatabase();
    });

    test('caches and announces nothing: the engine announces the id after '
        'the page committed', () async {
      final note = await loser();
      final changes = <NoteChange>[];
      final subscription = notes.noteChanges.listen(changes.add);
      addTearDown(subscription.cancel);

      final id = await hooks.fileConflictCopy(
        SyncNoteConflict(loser: note, loserContent: 'mine'),
      );
      await pumpEventQueue();

      expect(changes, isEmpty);
      expect(notes.isContentCached(id!), isFalse);

      await hooks.afterPage('notes', [row(id, MergeResult.inserted)]);
      await pumpEventQueue();

      expect(
        [for (final c in changes) (c.type, c.noteId)],
        [(NoteChangeType.created, id)],
      );
    });

    Future<Note> noteIn(String folderId) => db.noteDao.createNote(
      folderId: folderId,
      title: 'Squat log',
      content: 'theirs',
    );

    Future<void> tombstone(String folderId) => db.customStatement(
      'UPDATE folders SET is_deleted = 1 WHERE id = ?',
      [folderId],
    );

    Future<Note> copyOf(Note note) async {
      final id = await hooks.fileConflictCopy(
        SyncNoteConflict(loser: note, loserContent: 'mine'),
      );
      return (await db.noteDao.getNoteById(id!))!;
    }

    test(
      "files the copy in the nearest live ancestor when the loser's "
      'folder was deleted, even while the folder is cached as live',
      () async {
        final kept = await db.folderDao.createFolder(name: 'Training');
        final gone = await db.folderDao.createFolder(
          name: 'Old',
          parentId: kept.id,
        );
        final deeper = await db.folderDao.createFolder(
          name: 'Older',
          parentId: gone.id,
        );
        expect((await folders.getFolderById(deeper.id))!.isDeleted, isFalse);
        final note = await noteIn(deeper.id);
        await tombstone(gone.id);
        await tombstone(deeper.id);

        final copy = await copyOf(note);

        expect(copy.folderId, kept.id);
        expect(await db.contentChunkDao.loadContent(copy.id), 'mine');
      },
    );

    test('a page that rolls back leaves no folder it read cached as '
        'deleted (S4a review L11)', () async {
      final folder = await db.folderDao.createFolder(name: 'Training');
      final note = await noteIn(folder.id);

      await expectLater(
        db.transaction(() async {
          // The page merged the folder as deleted, then filed the copy.
          await tombstone(folder.id);
          expect((await copyOf(note)).folderId, '');
          throw StateError('the page failed');
        }),
        throwsStateError,
      );

      expect((await folders.getFolderById(folder.id))!.isDeleted, isFalse);
    });

    test('files the copy at the root when no ancestor is live', () async {
      final top = await db.folderDao.createFolder(name: 'Old');
      final folder = await db.folderDao.createFolder(
        name: 'Older',
        parentId: top.id,
      );
      final note = await noteIn(folder.id);
      await tombstone(top.id);
      await tombstone(folder.id);

      expect((await copyOf(note)).folderId, '');
    });

    test('a second copy the same minute takes a numbered title', () async {
      final note = await loser();
      final conflict = SyncNoteConflict(loser: note, loserContent: 'one');

      await hooks.fileConflictCopy(conflict);
      await hooks.fileConflictCopy(conflict);

      expect((await copies()).map((n) => n.title), {
        'Squat log (conflict copy, $stamp)',
        'Squat log (conflict copy, $stamp) (2)',
      });
    });

    test('a long title is cut so the copy fits the title column', () async {
      final note = await db.noteDao.createNote(
        folderId: 'f1',
        title: 'x' * 480,
        content: 'theirs',
      );
      final conflict = SyncNoteConflict(loser: note, loserContent: 'one');

      final first = await copyOf(note);
      final second = (await db.noteDao.getNoteById(
        (await hooks.fileConflictCopy(conflict))!,
      ))!;

      expect(first.title.length, AppConstants.maxNoteTitleLength);
      expect(first.title, endsWith(' (conflict copy, $stamp)'));
      expect(second.title.length, AppConstants.maxNoteTitleLength);
      expect(second.title, endsWith(' (conflict copy, $stamp) (2)'));
    });

    test('the cut keeps an emoji sequence whole', () async {
      const frame = ' (conflict copy, $stamp)';
      const room = AppConstants.maxNoteTitleLength - frame.length;
      // Two people joined by U+200D, five code units: the cut falls after
      // the first person and the joiner.
      final title = '${'x' * (room - 3)}\u{1F468}‍\u{1F469}zz';
      final note = await db.noteDao.createNote(
        folderId: 'f1',
        title: title,
        content: 'theirs',
      );

      expect((await copyOf(note)).title, '${'x' * (room - 3)}$frame');
    });

    test('an untitled note is named as the browser names it', () async {
      final note = await db.noteDao.createNote(
        folderId: 'f1',
        title: '',
        content: 'theirs',
      );

      expect(
        (await copyOf(note)).title,
        'Untitled Note (conflict copy, $stamp)',
      );
    });

    test('the date carries no slash in any language', () {
      for (final locale in AppLocalizations.supportedLocales) {
        final title = lookupAppLocalizations(
          locale,
        ).syncConflictCopyTitle('Log', now);
        expect(title, isNot(contains('/')), reason: locale.languageCode);
      }
    });
  });
}
