import 'dart:async';
import 'dart:io';
import 'dart:ui' show AppLifecycleState;

import 'package:fake_async/fake_async.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/database/database_lifecycle.dart';
import 'package:anta/models/item_label.dart';
import 'package:anta/models/note_change.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/services/duplicate_name_exception.dart';
import 'package:anta/services/folder_storage_service.dart';
import 'package:anta/services/late_note_writer.dart';
import 'package:anta/services/note_storage_service.dart';
import 'package:anta/services/sync/open_note_registry.dart';
import 'package:anta/services/unsaved_work_registry.dart';

/// What a page left unwritten, written behind it: where it lands, under which
/// title, what it is never written over, and what becomes of a write that
/// fails.
void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late _Notes notes;
  late _Folders folders;
  late UnsavedWorkRegistry unsavedWork;
  late LateNoteWriter writer;

  setUp(() {
    notes = _Notes()..put('a', 'alpha', title: 'Log');
    folders = _Folders();
    unsavedWork = UnsavedWorkRegistry();
    writer = LateNoteWriter(
      notes: notes,
      folders: folders,
      unsavedWork: unsavedWork,
    );
  });
  // Whatever a case left listening or held goes with its database.
  tearDown(DatabaseLifecycle.notifyDatabaseReplaced);

  /// Hands over a page whose note held 'alpha' under 'Log' when it last
  /// loaded or saved it. [created] is the note of one whose create had not
  /// answered as it went.
  Future<bool> write({
    String? noteId = 'a',
    String? created,
    String title = 'Log',
    String content = 'alpha typed',
    bool untold = false,
    bool landedLate = false,
    bool isWriting = false,
    Future<void>? until,
    VoidCallback? onKept,
  }) => writer.write(
    (
      title: title,
      content: content,
      isWriting: isWriting,
      settled: () async {
        await until;
        return (
          noteId: created ?? noteId,
          title: title != 'Log',
          body: content != 'alpha' && !landedLate,
          landedLate: landedLate,
          untold: untold,
          isBaseline: (String content) => content == 'alpha',
        );
      },
    ),
    noteId: noteId,
    folderId: 'f',
    onKept: onKept,
  );

  void openEditorOn(String id) {
    bool shows(String noteId) => noteId == id;
    bool claims(String noteId) => false;
    OpenNoteRegistry.register(claimsConflictFiling: claims, shows: shows);
    addTearDown(
      () => OpenNoteRegistry.unregister(
        claimsConflictFiling: claims,
        shows: shows,
      ),
    );
  }

  group('over the row the page knew', () {
    test('the text lands, the title left alone', () {
      fakeAsync((async) {
        write();
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
        expect(notes.updates, 1);
      });
    });

    test('the text lands on a note renamed since, which keeps its name', () {
      fakeAsync((async) {
        notes.put('a', 'alpha', title: 'Renamed elsewhere');
        write();
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Renamed elsewhere', 'alpha typed')});
      });
    });

    test('and with it a title that is its own old one, given away since, is '
        'not taken back', () {
      fakeAsync((async) {
        notes
          ..put('a', 'alpha', title: 'Renamed elsewhere')
          ..put('b', '', title: 'Log');
        writer.write((
          title: 'Log',
          content: 'alpha typed',
          isWriting: false,
          settled: () async => (
            noteId: 'a',
            title: true,
            body: true,
            landedLate: false,
            untold: false,
            isBaseline: (String content) => content == 'alpha',
          ),
        ), folderId: 'f');
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Renamed elsewhere', 'alpha typed'),
          'b': ('Log', ''),
        });
      });
    });

    test('a taken title keeps the old one, the text lands', () {
      fakeAsync((async) {
        notes.put('b', '', title: 'Taken');
        write(title: 'Taken');
        async.flushMicrotasks();
        expect(notes.rows['a'], ('Log', 'alpha typed'));
      });
    });

    test('an imported text is the page\'s own however its lines end', () {
      fakeAsync((async) {
        for (final (typed, stored) in const [
          ('one\ntwo\nthree typed', 'one\ntwo\nthree typed'),
          // As it is stored already: nothing is typed over it.
          ('one\ntwo\nthree', 'one\r\ntwo\rthree'),
        ]) {
          notes.put('a', 'one\r\ntwo\rthree', title: 'Log');
          writer.write((
            title: 'Log',
            content: typed,
            isWriting: false,
            settled: () async => (
              noteId: 'a',
              title: false,
              body: true,
              landedLate: false,
              untold: false,
              isBaseline: (String content) => content == 'one\ntwo\nthree',
            ),
          ), folderId: 'f');
          async.flushMicrotasks();
          expect(notes.rows, {'a': ('Log', stored)});
        }
      });
    });

    test('what the note holds already is not written again', () {
      fakeAsync((async) {
        write(content: 'alpha');
        async.flushMicrotasks();
        expect(notes.updates, 0);
        expect(notes.rows, hasLength(1));
      });
    });
  });

  group('a title alone', () {
    void rename() => write(title: 'Squat log', content: 'alpha');

    test('leaves the body alone, which another device changed', () {
      fakeAsync((async) {
        notes.put('a', 'merged', title: 'Log');
        rename();
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Squat log', 'merged')});
      });
    });

    test('goes to its note though the page never loaded the text', () {
      fakeAsync((async) {
        writer.write((
          title: 'Squat log',
          content: '',
          isWriting: false,
          settled: () async => (
            noteId: 'a',
            title: true,
            body: false,
            landedLate: false,
            untold: false,
            isBaseline: (String content) => content.isEmpty,
          ),
        ), folderId: 'f');
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Squat log', 'alpha')});
      });
    });

    test('is let go under an open editor, and where its note is deleted', () {
      fakeAsync((async) {
        openEditorOn('a');
        rename();
        notes
          ..put('b', 'beta', title: 'Log')
          ..deleted.add('b');
        write(noteId: 'b', title: 'Squat log', content: 'alpha');
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 0);
        expect(notes.rows, {'a': ('Log', 'alpha'), 'b': ('Log', 'beta')});
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });

    test('that is taken meanwhile leaves the old one', () {
      fakeAsync((async) {
        notes.put('b', '', title: 'Squat log');
        rename();
        async.flushMicrotasks();
        expect(notes.updates, 0);
        expect(notes.rows['a'], ('Log', 'alpha'));
      });
    });
  });

  group('else the text becomes a note beside the row, as where', () {
    test('the row was changed before the first read', () {
      fakeAsync((async) {
        notes.put('a', 'merged', title: 'Log');
        write();
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Log', 'merged'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
      });
    });

    test('the row was changed between two tries', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.flushMicrotasks();
        notes
          ..fails = false
          ..put('a', 'newer', title: 'Log');
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows, {
          'a': ('Log', 'newer'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
      });
    });

    test('the row changed under the write itself', () {
      fakeAsync((async) {
        final gate = notes.gate = Completer<void>();
        write();
        async.flushMicrotasks();
        notes.put('a', 'merged', title: 'Log');
        gate.complete();
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Log', 'merged'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
      });
    });

    test('an editor has the note open again', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.flushMicrotasks();
        notes.fails = false;
        openEditorOn('a');
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows, {
          'a': ('Log', 'alpha'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
      });
    });

    test('the page\'s own write landed under an editor that had the note open '
        'again, even when keeping the text fails first', () {
      fakeAsync((async) {
        notes.put('a', 'alpha typed', title: 'Log');
        openEditorOn('a');
        notes.failsCreates = true;
        var kept = 0;
        bool? isKept;
        write(landedLate: true, onKept: () => kept++).then((it) => isKept = it);
        async.flushMicrotasks();
        expect(notes.rows, hasLength(1));
        expect(isKept, isNull);

        notes.failsCreates = false;
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows, {
          'a': ('Log', 'alpha typed'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
        expect((isKept, kept), (true, 1));
        expect(notes.updates, 0);
      });
    });

    test('the page\'s own write landed under that of a page opened since, '
        'which is gone as well', () {
      fakeAsync((async) {
        final first = Completer<void>();
        final second = Completer<void>();
        write(landedLate: true, until: first.future);
        write(
          content: 'alpha anew',
          landedLate: true,
          isWriting: true,
          until: second.future,
        );
        notes.put('a', 'alpha typed', title: 'Log');
        first.complete();
        async.flushMicrotasks();
        notes.put('a', 'alpha anew', title: 'Log');
        second.complete();
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Log', 'alpha anew'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });

    test('a page opened since has gone with a write out, be it before the text '
        'is tried again or during its write', () {
      fakeAsync((async) {
        final landing = Completer<void>();
        void goWithWriteOut() => write(
          content: 'alpha anew',
          landedLate: true,
          isWriting: true,
          until: landing.future,
        );

        notes.fails = true;
        write();
        async.flushMicrotasks();
        goWithWriteOut();
        notes.fails = false;
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows, {
          'a': ('Log', 'alpha'),
          'new-1': ('Log (2)', 'alpha typed'),
        });

        final gate = notes.gate = Completer<void>();
        write(content: 'alpha typed again');
        async.flushMicrotasks();
        goWithWriteOut();
        gate.complete();
        async.flushMicrotasks();
        expect(notes.rows['new-2'], ('Log (3)', 'alpha typed again'));
      });
    });

    test('and not where that page has nothing out, for its text is the one '
        'beside it, or is of another note', () {
      fakeAsync((async) {
        notes.put('b', 'beta', title: 'Other');
        final landed = Completer<void>();
        write(landedLate: true, until: landed.future);
        write(content: 'alpha anew', until: landed.future);
        write(noteId: 'b', content: 'alpha', isWriting: true);
        notes.put('a', 'alpha typed', title: 'Log');
        landed.complete();
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Log', 'alpha typed'),
          'b': ('Other', 'beta'),
          'new-1': ('Log (2)', 'alpha anew'),
        });
      });
    });

    test('and none of two new notes, whose pages say no name', () {
      fakeAsync((async) {
        write(noteId: null, created: 'a');
        write(noteId: null, title: 'Two', content: 'two', isWriting: true);
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Log', 'alpha typed'),
          'new-1': ('Two', 'two'),
        });
      });
    });

    test('and not one that landed before an editor opened, or before the page '
        'went, or that was emptied', () {
      fakeAsync((async) {
        notes.put('a', 'alpha typed', title: 'Log');
        final gate = notes.readGate = Completer<void>();
        write(landedLate: true);
        async.flushMicrotasks();
        openEditorOn('a');
        gate.complete();
        async.flushMicrotasks();
        write(content: 'alpha', title: 'Renamed');
        write(content: '', landedLate: true);
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });

    test('an editor opened during the write, even when keeping the text '
        'fails first', () {
      fakeAsync((async) {
        final gate = notes.gate = Completer<void>();
        write();
        async.flushMicrotasks();
        openEditorOn('a');
        notes.failsCreates = true;
        gate.complete();
        async.flushMicrotasks();
        expect(notes.rows, hasLength(1));

        notes.failsCreates = false;
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows['new-1'], ('Log (2)', 'alpha typed'));
      });
    });

    test('the note was deleted', () {
      fakeAsync((async) {
        notes.deleted.add('a');
        write();
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Log', 'alpha'),
          'new-1': ('Log', 'alpha typed'),
        });
      });
    });
  });

  test('an empty text becomes no note and no notice beside a row that was '
      'changed, and its title is still written', () {
    fakeAsync((async) {
      var notices = 0;
      notes.put('a', 'merged', title: 'Log');
      for (final empty in const ['', ' \n']) {
        write(content: empty, onKept: () => notices++);
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'merged')});
      }

      write(content: '', title: 'Squat log', onKept: () => notices++);
      async.flushMicrotasks();
      expect(notes.rows, {'a': ('Squat log', 'merged')});

      notes.deleted.add('a');
      write(content: '', title: 'Squats', onKept: () => notices++);
      async.flushMicrotasks();
      expect(notes.rows, {'a': ('Squat log', 'merged')});
      expect(notices, 0);
      expect(unsavedWork.hasUnwritten, isFalse);
    });
  });

  group('its notice', () {
    test('is given once the text is a note, and only then', () {
      fakeAsync((async) {
        var notices = 0;
        bool? keptBeside;
        void notice() => notices++;
        write(onKept: notice).then((kept) => keptBeside = kept);
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
        expect(notices, 0);
        expect(keptBeside, isFalse);

        notes
          ..put('a', 'merged', title: 'Log')
          ..failsCreates = true;
        keptBeside = null;
        write(onKept: notice).then((kept) => keptBeside = kept);
        async.flushMicrotasks();
        expect(notices, 0);
        expect(keptBeside, isNull);

        notes.failsCreates = false;
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows, hasLength(2));
        expect(notices, 1);
        expect(keptBeside, isTrue);
      });
    });

    test('is given once for the note a page made and never spoke of', () {
      fakeAsync((async) {
        var notices = 0;
        write(content: 'alpha', untold: true, onKept: () => notices++);
        write(untold: true, onKept: () => notices++);
        async.elapse(const Duration(minutes: 1));
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
        expect(notices, 2);
      });
    });

    test('that throws makes no second note', () {
      fakeAsync((async) {
        notes.put('a', 'merged', title: 'Log');
        var notices = 0;
        write(
          onKept: () {
            notices++;
            throw StateError('no overlay');
          },
        );
        async.elapse(const Duration(minutes: 1));
        expect(notes.rows, {
          'a': ('Log', 'merged'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
        expect(notices, 1);
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });
  });

  group('a note never stored', () {
    test('is created, untitled where its title is taken', () {
      fakeAsync((async) {
        write(noteId: null, title: ' Squats ', content: '  - a');
        write(noteId: null, content: 'draft');
        async.flushMicrotasks();
        expect(notes.rows['new-1'], ('Squats', '  - a'));
        expect(notes.rows['new-2'], ('', 'draft'));
      });
    });

    test('goes to the nearest folder that is still there', () {
      fakeAsync((async) {
        folders.nearest = 'above';
        write(noteId: null, content: 'draft');
        async.flushMicrotasks();
        expect(notes.folderOf['new-1'], 'above');
      });
    });
  });

  group('a merge the page had not dealt with', () {
    var notices = 0;
    setUp(() => notices = 0);

    /// A page that had [held] last.
    LateMerge merge({
      String held = 'mine',
      bool claimed = false,
      Future<bool>? keptBeside,
    }) => (
      noteId: 'a',
      held: held,
      claimed: claimed,
      copy: (change, text) => (
        folderId: change.folderId ?? 'f',
        title: (copy) => copy == 1 ? 'Log' : 'Log, copy $copy',
        content: text,
        label: ItemLabel.none,
      ),
      keptBeside: keptBeside,
      onKept: () => notices++,
    );

    NoteChange changed(
      String? text, {
      String id = 'a',
      bool remote = true,
      NoteChangeType type = NoteChangeType.updated,
    }) =>
        NoteChange(type: type, noteId: id, remote: remote, remoteContent: text);

    /// The bodies made notes of over a row that holds [row].
    List<String> filedOver(
      FakeAsync async,
      String row, {
      String? arrived = 'theirs',
      bool claimed = false,
      bool? keptBeside,
      bool? filed,
    }) {
      final before = notes.rows.keys.toSet();
      notes.put('a', row, title: 'Log');
      writer.fileMerge(
        merge(
          claimed: claimed,
          keptBeside: keptBeside == null ? null : Future.value(keptBeside),
        ),
        changed('theirs'),
        arrived: arrived,
        filed: filed == null ? null : () async => filed,
      );
      async.flushMicrotasks();
      return [
        for (final MapEntry(:key, value: (_, body)) in notes.rows.entries)
          if (key != 'a' && !before.contains(key)) body,
      ];
    }

    test('has the text filed that the note does not hold, and never one that '
        'it does', () {
      fakeAsync((async) {
        expect(filedOver(async, 'mine'), ['theirs']);
        expect(filedOver(async, 'mine', claimed: true), ['theirs']);
        expect(filedOver(async, 'theirs'), isEmpty);
        expect(notices, 0);
        expect(filedOver(async, 'theirs', claimed: true), ['mine']);
        expect(notices, 1);
        // Another text over both: the page's own was the merge's to leave.
        expect(filedOver(async, 'newer'), isEmpty);
        expect(filedOver(async, 'newer', claimed: true), ['mine']);
      });
    });

    test('has nothing filed that is a note already', () {
      fakeAsync((async) {
        expect(filedOver(async, 'mine', filed: true), isEmpty);
        expect(filedOver(async, 'mine', filed: false), ['theirs']);
        expect(
          filedOver(async, 'theirs', claimed: true, keptBeside: true),
          isEmpty,
        );
        expect(filedOver(async, 'theirs', claimed: true, keptBeside: false), [
          'mine',
        ]);
        expect(filedOver(async, 'mine', arrived: null), isEmpty);
      });
    });

    test('of a note that is gone has the claimed text filed, and the filing '
        'the page had begun', () {
      fakeAsync((async) {
        notes.deleted.add('a');
        expect(filedOver(async, 'theirs'), isEmpty);
        expect(filedOver(async, 'theirs', claimed: true), ['mine']);
        expect(filedOver(async, 'theirs', filed: false), ['theirs']);
      });
    });

    for (final (which, claimed, filed) in const [
      ('the other device\'s text filed', false, ['theirs']),
      ('both texts filed where one was claimed', true, ['theirs', 'mine']),
    ]) {
      test('of a note that cannot be read is given up with the last try in a '
          'row, and has $which', () {
        fakeAsync((async) {
          notes.failsReads = true;
          expect(filedOver(async, 'mine', claimed: claimed), isEmpty);
          async.elapse(const Duration(seconds: 13));
          expect(notes.rows, hasLength(1));
          expect(unsavedWork.hasUnwritten, isTrue);
          async.elapse(const Duration(seconds: 1));
          expect([
            for (final MapEntry(:key, value: (_, body)) in notes.rows.entries)
              if (key != 'a') body,
          ], filed);
          expect(unsavedWork.hasUnwritten, isFalse);
        });
      });
    }

    test('of a note that is gone once it can be read again has the other '
        'device\'s text filed, which nobody could look for before', () {
      fakeAsync((async) {
        notes.failsReads = true;
        expect(filedOver(async, 'mine'), isEmpty);
        async.elapse(const Duration(seconds: 2));
        notes
          ..failsReads = false
          ..deleted.add('a');
        async.elapse(const Duration(seconds: 4));
        expect(notes.rows['new-1']!.$2, 'theirs');
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });

    test('has the claimed text filed though the page\'s title waits on for a '
        'note that cannot be read', () {
      fakeAsync((async) {
        notes.failsReads = true;
        final keptBeside = write(title: 'Renamed', content: 'alpha');
        writer.fileMerge(
          merge(claimed: true, keptBeside: keptBeside),
          changed('theirs'),
          arrived: null,
        );
        async.elapse(const Duration(seconds: 14));
        expect(notes.rows, {
          'a': ('Log', 'alpha'),
          'new-1': ('Log, copy 2', 'mine'),
        });
        expect(unsavedWork.hasUnwritten, isTrue);

        notes.failsReads = false;
        unawaited(unsavedWork.flushAll());
        async.flushMicrotasks();
        expect(notes.rows['a'], ('Renamed', 'alpha'));
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });

    test('is filed under the first free title, in a folder that is there', () {
      fakeAsync((async) {
        folders.nearest = 'above';
        expect(filedOver(async, 'mine'), ['theirs']);
        expect(notes.rows['new-1'], ('Log, copy 2', 'theirs'));
        expect(notes.folderOf['new-1'], 'above');
      });
    });

    test('is unwritten work until it is filed', () {
      fakeAsync((async) {
        notes.failsCreates = true;
        expect(filedOver(async, 'mine'), isEmpty);
        expect(unsavedWork.hasUnwritten, isTrue);

        notes.failsCreates = false;
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows['new-1'], ('Log, copy 2', 'theirs'));
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });

    for (final (which, row, claimed, over) in const [
      ('the other device\'s', 'mine', false, 'theirs'),
      ('the page\'s', 'theirs', true, 'mine'),
    ]) {
      test('$which found left out once is filed however often that is tried, '
          'whatever the note holds by then', () {
        fakeAsync((async) {
          notes.failsCreates = true;
          expect(filedOver(async, row, claimed: claimed), isEmpty);

          // Typed on, then a later merge over that, and then the very text.
          for (final later in ['mine, and more', 'newer', over]) {
            notes.put('a', later, title: 'Log');
            unawaited(unsavedWork.flushAll());
            async.flushMicrotasks();
            expect(unsavedWork.hasUnwritten, isTrue);
          }
          notes.failsCreates = false;
          unawaited(unsavedWork.flushAll());
          async.flushMicrotasks();
          expect(notes.rows.keys, ['a', 'new-1']);
          expect(notes.rows['new-1']!.$2, over);
          expect(unsavedWork.hasUnwritten, isFalse);
        });
      });
    }

    test('that a text of the page landed over since has the other device\'s '
        'filed, whichever of its texts that was', () {
      fakeAsync((async) {
        List<String> filed(String row, {required bool overwritten}) {
          final before = notes.rows.keys.toSet();
          notes.put('a', row, title: 'Log');
          writer.fileMerge(
            merge(),
            changed('theirs'),
            arrived: 'theirs',
            overwritten: (body) {
              expect(body, row);
              return overwritten;
            },
          );
          async.flushMicrotasks();
          return [
            for (final id in notes.rows.keys.toSet().difference(before))
              if (id != 'a') notes.rows[id]!.$2,
          ];
        }

        expect(filed('mine, earlier', overwritten: true), ['theirs']);
        expect(filed('mine, earlier', overwritten: false), isEmpty);
        expect(filed('theirs', overwritten: true), isEmpty);
      });
    });

    group('and that is still to be announced', () {
      void listen() => writer.awaitMerge(merge(claimed: true));

      test('has a flush wait for it, and then until its text is filed', () {
        fakeAsync((async) {
          notes.put('a', 'theirs', title: 'Log');
          listen();
          var flushed = false;
          unawaited(unsavedWork.flushAll().then((_) => flushed = true));
          async.elapse(const Duration(seconds: 1));
          expect(flushed, isFalse);

          final gate = notes.readGate = Completer<void>();
          notes.announce(changed('theirs'));
          async.flushMicrotasks();
          expect(flushed, isFalse);
          expect(unsavedWork.hasUnwritten, isTrue);

          gate.complete();
          async.flushMicrotasks();
          expect(flushed, isTrue);
          expect(notes.rows['new-1']!.$2, 'mine');
          expect(unsavedWork.hasUnwritten, isFalse);
        });
      });

      test('is unwritten no longer once it is released or taken back', () {
        fakeAsync((async) {
          for (final end in [
            () => OpenNoteRegistry.release('a'),
            () => expect(writer.takeBack('a', 'mine'), isTrue),
          ]) {
            listen();
            expect(unsavedWork.hasUnwritten, isTrue);
            var flushed = false;
            unawaited(unsavedWork.flushAll().then((_) => flushed = true));
            end();
            async.flushMicrotasks();
            expect(flushed, isTrue);
            expect(unsavedWork.hasUnwritten, isFalse);
          }
        });
      });

      test('is judged when it comes, once, and is unwritten until then', () {
        fakeAsync((async) {
          notes.put('a', 'mine', title: 'Log');
          listen();
          async.elapse(const Duration(hours: 1));
          expect(unsavedWork.hasUnwritten, isTrue);
          expect(async.pendingTimers, isEmpty);

          notes
            ..announce(changed('not of this note', id: 'b'))
            ..announce(changed('typed here', remote: false))
            ..announce(changed(null, type: NoteChangeType.moved));
          async.flushMicrotasks();
          expect(notes.rows, hasLength(1));

          notes
            ..announce(changed('theirs'))
            ..announce(changed('theirs, later'));
          async.flushMicrotasks();
          expect(notes.rows, {
            'a': ('Log', 'mine'),
            'new-1': ('Log, copy 2', 'theirs'),
          });
          expect(notes.isHeard, isFalse);
        });
      });

      test('and is a delete has the page\'s text filed', () {
        fakeAsync((async) {
          listen();
          notes
            ..deleted.add('a')
            ..announce(changed(null, type: NoteChangeType.deleted));
          async.flushMicrotasks();
          expect(notes.rows['new-1'], ('Log', 'mine'));
          expect(notices, 1);
        });
      });

      test('and is released is listened for no more', () {
        fakeAsync((async) {
          listen();
          OpenNoteRegistry.release('b');
          expect(notes.isHeard, isTrue);
          OpenNoteRegistry.release('a');
          expect(notes.isHeard, isFalse);
          notes.announce(changed('theirs'));
          async.flushMicrotasks();
          expect(notes.rows, hasLength(1));
        });
      });

      test('has the other text filed though an editor is open again, which '
          'hears of it, and not that the page\'s is over it', () {
        fakeAsync((async) {
          for (final (row, filed) in [('mine', 1), ('theirs', 1)]) {
            notes.rows.clear();
            notes.put('a', row, title: 'Log');
            listen();
            openEditorOn('a');
            notes.announce(changed('theirs'));
            async.flushMicrotasks();
            expect(notes.rows, hasLength(1 + filed));
            expect(notes.rows.values.map((row) => row.$2).toSet(), {
              'mine',
              'theirs',
            });
          }
        });
      });

      test('has nothing filed for a merge that brings what the page\'s text '
          'was based on: it changed something else', () {
        fakeAsync((async) {
          notes.put('a', 'mine', title: 'Log');
          for (final claimed in [true, false]) {
            final written = Completer<void>();
            writer.awaitMerge(
              merge(claimed: claimed),
              until: written.future,
              isKnown: (text) => text == 'old',
            );
            notes.announce(changed('old'));
            async.flushMicrotasks();
            expect(notes.rows, hasLength(1));
            written.complete();
            async.flushMicrotasks();
            expect(unsavedWork.hasUnwritten, isFalse);
          }
        });
      });

      test('is taken back by a page that shows the same text, and no other', () {
        fakeAsync((async) {
          expect(writer.takeBack('a', 'mine'), isFalse);
          listen();
          expect(writer.takeBack('b', 'mine'), isFalse);
          expect(writer.takeBack('a', 'mine, and more'), isFalse);
          expect(notes.isHeard, isTrue);
          expect(writer.takeBack('a', 'mine'), isTrue);
          expect(notes.isHeard, isFalse);
          expect(writer.takeBack('a', 'mine'), isFalse);
        });
      });

      test('has the other text filed where an earlier one of the page\'s is '
          'over it', () {
        fakeAsync((async) {
          notes.put('a', 'mine, earlier', title: 'Log');
          writer.awaitMerge(
            merge(claimed: true, keptBeside: Future.value(true)),
            overwritten: (body) => body == 'mine, earlier',
          );
          notes.announce(changed('theirs'));
          async.flushMicrotasks();
          expect(notes.rows, {
            'a': ('Log', 'mine, earlier'),
            'new-1': ('Log, copy 2', 'theirs'),
          });
        });
      });

      test('is one of several where a write of the page\'s is still out, and '
          'the claim is over with the first', () {
        fakeAsync((async) {
          final written = Completer<bool>();
          var landings = 0;
          notes.put('a', 'theirs', title: 'Log');
          writer.awaitMerge(
            merge(claimed: true, keptBeside: written.future),
            until: written.future,
            overwritten: (_) => landings > 0,
          );
          notes.announce(changed('theirs'));
          async.flushMicrotasks();
          expect(notes.isHeard, isTrue);
          expect(writer.takeBack('a', 'mine'), isFalse);

          notes
            ..put('a', 'theirs, later', title: 'Log')
            ..announce(changed('theirs, later'));
          async.flushMicrotasks();
          expect(notes.rows, hasLength(1), reason: 'the write is still out');

          landings++;
          notes.put('a', 'mine', title: 'Log');
          written.complete(false);
          async.flushMicrotasks();
          expect(
            [for (final (_, body) in notes.rows.values) body],
            ['mine', 'theirs', 'theirs, later'],
          );
          expect(notices, 0);
          expect(notes.isHeard, isFalse);
          expect(unsavedWork.hasUnwritten, isFalse);
        });
      });

      for (final (which, end) in [
        ('released', () => OpenNoteRegistry.release('a')),
        ('taken back', () => expect(writer.takeBack('a', 'mine'), isTrue)),
      ]) {
        test('is still listened for while a write of the page\'s is out, '
            'though the claim is $which', () {
          fakeAsync((async) {
            final written = Completer<void>();
            notes.put('a', 'mine', title: 'Log');
            writer.awaitMerge(merge(claimed: true), until: written.future);
            end();
            expect(notes.isHeard, isTrue);
            notes.announce(changed('theirs'));
            async.flushMicrotasks();
            expect(notes.rows['new-1']!.$2, 'theirs');
            expect(notices, 0);

            written.complete();
            async.flushMicrotasks();
            expect(notes.isHeard, isFalse);
            expect(unsavedWork.hasUnwritten, isFalse);
          });
        });
      }

      test('and is past already is judged by the note, at once', () {
        fakeAsync((async) {
          notes.put('a', 'theirs', title: 'Log');
          writer.awaitMerge(merge(claimed: true), isPast: true);
          expect(notes.isHeard, isFalse);
          async.flushMicrotasks();
          expect(notes.rows['new-1']!.$2, 'mine');
          expect(unsavedWork.hasUnwritten, isFalse);
        });
      });

      test('and was claimed by two pages is filed once, and the text of each '
          'that the note does not hold', () {
        fakeAsync((async) {
          notes.put('a', 'second', title: 'Log');
          writer
            ..awaitMerge(merge(claimed: true))
            ..awaitMerge(merge(held: 'second', claimed: true));
          notes.announce(changed('theirs'));
          async.flushMicrotasks();
          expect(
            [for (final (_, body) in notes.rows.values) body],
            ['second', 'theirs', 'mine'],
          );
          expect(notes.isHeard, isFalse);
          expect(unsavedWork.hasUnwritten, isFalse);
        });
      });

      group('and was not claimed', () {
        late Completer<void> announced;
        void listenOn() {
          announced = Completer<void>();
          writer.awaitMerge(merge(), until: announced.future);
        }

        test('has the other text filed where the page\'s is over it, and '
            'nothing where it is not', () {
          fakeAsync((async) {
            for (final (row, filed) in [('mine', 1), ('theirs', 0)]) {
              notes.rows.clear();
              notes.put('a', row, title: 'Log');
              listenOn();
              expect(unsavedWork.hasUnwritten, isTrue);
              notes.announce(changed('theirs'));
              announced.complete();
              async.flushMicrotasks();
              expect(notes.rows, hasLength(1 + filed));
              expect(unsavedWork.hasUnwritten, isFalse);
            }
          });
        });

        for (final (which, row, isFiled) in const [
          ('the last text of the first', 'mine', true),
          ('an earlier one of the first', 'mine, earlier', true),
          ('the last text of the second', 'second', true),
          ('an earlier one of the second', 'second, earlier', true),
          ('a text of neither', 'newer', false),
        ]) {
          test('is one wait for two pages, the first of which comes last, and '
              'the note holds $which', () {
            fakeAsync((async) {
              final announced = Completer<void>();
              notes.put('a', row, title: 'Log');
              writer
                ..awaitMerge(
                  merge(held: 'second'),
                  until: announced.future,
                  overwritten: (body) => body == 'second, earlier',
                )
                ..awaitMerge(
                  merge(),
                  until: announced.future,
                  overwritten: (body) => body == 'mine, earlier',
                );
              notes.announce(changed('theirs'));
              announced.complete();
              async.flushMicrotasks();
              expect(
                [for (final (_, body) in notes.rows.values) body],
                [row, if (isFiled) 'theirs'],
              );
              expect(notes.isHeard, isFalse);
              expect(unsavedWork.hasUnwritten, isFalse);
            });
          });
        }

        test('is listened for until the writes of both of two pages are over, '
            'the first of which comes last', () {
          fakeAsync((async) {
            final first = Completer<bool>();
            var landings = 0;
            notes.put('a', 'second', title: 'Log');
            writer
              ..awaitMerge(
                merge(keptBeside: first.future),
                until: first.future,
                overwritten: (_) => landings > 0,
              )
              ..awaitMerge(
                merge(held: 'second', keptBeside: Future.value(false)),
                until: Future.value(),
              );
            async.flushMicrotasks();
            expect(notes.isHeard, isTrue);
            notes
              ..put('a', 'theirs', title: 'Log')
              ..announce(changed('theirs'));
            async.flushMicrotasks();
            expect(notes.rows, hasLength(1));

            landings++;
            notes.put('a', 'mine', title: 'Log');
            first.complete(false);
            async.flushMicrotasks();
            expect(
              [for (final (_, body) in notes.rows.values) body],
              ['mine', 'theirs'],
            );
            expect(notes.isHeard, isFalse);
            expect(unsavedWork.hasUnwritten, isFalse);
          });
        });

        test('is filed once where another page of the note went with a '
            'claim', () {
          fakeAsync((async) {
            final announced = Completer<void>();
            notes.put('a', 'second', title: 'Log');
            writer
              ..awaitMerge(merge(claimed: true), overwritten: (_) => true)
              ..awaitMerge(
                merge(held: 'second'),
                until: announced.future,
                overwritten: (_) => true,
              );
            notes.announce(changed('theirs'));
            announced.complete();
            async.flushMicrotasks();
            expect(
              [for (final (_, body) in notes.rows.values) body],
              ['second', 'theirs', 'mine'],
            );
            expect(notes.isHeard, isFalse);
            expect(unsavedWork.hasUnwritten, isFalse);
          });
        });

        test('is judged for one that claimed it only once the writes of the '
            'other are over, and by the texts of both', () {
          fakeAsync((async) {
            final written = Completer<bool>();
            notes.put('a', 'theirs', title: 'Log');
            writer
              ..awaitMerge(
                merge(claimed: true, keptBeside: Future.value(false)),
              )
              ..awaitMerge(
                merge(held: 'second', keptBeside: written.future),
                until: written.future,
              );
            notes.announce(changed('theirs'));
            async.flushMicrotasks();
            expect(notes.rows, hasLength(1));

            notes.put('a', 'second', title: 'Log');
            written.complete(false);
            async.flushMicrotasks();
            expect(
              [for (final (_, body) in notes.rows.values) body],
              ['second', 'theirs', 'mine'],
            );
            expect(unsavedWork.hasUnwritten, isFalse);
          });
        });

        test('is over with the announcement, or another database, and has '
            'left a claim on the note alone', () {
          fakeAsync((async) {
            for (final end in [
              () => announced.complete(),
              () => DatabaseLifecycle.notifyDatabaseOpened(
                DatabaseLifecycle.newIdentity(),
              ),
            ]) {
              listenOn();
              expect(writer.takeBack('a', 'mine'), isFalse);
              expect(notes.isHeard, isTrue);
              end();
              async.flushMicrotasks();
              expect(notes.isHeard, isFalse);
              expect(unsavedWork.hasUnwritten, isFalse);
            }

            listen();
            listenOn();
            announced.complete();
            async.flushMicrotasks();
            expect(notes.isHeard, isTrue);
            expect(writer.takeBack('a', 'mine'), isTrue);
            expect(notes.isHeard, isFalse);
          });
        });
      });

      test('is listened for while the database is closed and opened again, and '
          'not in the next one', () {
        fakeAsync((async) {
          listen();
          DatabaseLifecycle.notifyDatabaseSwitching();
          expect(notes.isHeard, isTrue);
          DatabaseLifecycle.notifyDatabaseReplaced();
          expect(notes.isHeard, isFalse);
          notes.announce(changed('theirs'));
          async.flushMicrotasks();
          expect(notes.rows, hasLength(1));
        });
      });
    });
  });

  group('a write that fails', () {
    test('is tried again after 2, 4 and 8 seconds, then by every flush, '
        'until it lands', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 4);

        unawaited(unsavedWork.flushAll());
        async.flushMicrotasks();
        expect(notes.updates, 5);

        notes.fails = false;
        unawaited(unsavedWork.flushAll());
        async.flushMicrotasks();
        expect(notes.rows['a'], ('Log', 'alpha typed'));

        unawaited(unsavedWork.flushAll());
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 6);
      });
    });

    test('is tried again when the app goes to the background and when it '
        'comes back, and the app is watched no longer than that', () {
      fakeAsync((async) {
        void goTo(AppLifecycleState state) {
          binding.handleAppLifecycleStateChanged(state);
          async.flushMicrotasks();
        }

        goTo(AppLifecycleState.resumed);
        notes.fails = true;
        write();
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 4);

        goTo(AppLifecycleState.inactive);
        expect(notes.updates, 4);
        goTo(AppLifecycleState.hidden);
        expect(notes.updates, 5);
        goTo(AppLifecycleState.paused);
        goTo(AppLifecycleState.hidden);
        notes.fails = false;
        goTo(AppLifecycleState.inactive);
        expect(notes.updates, 6);
        expect(notes.rows['a'], ('Log', 'alpha typed'));

        goTo(AppLifecycleState.resumed);
        goTo(AppLifecycleState.inactive);
        goTo(AppLifecycleState.hidden);
        goTo(AppLifecycleState.inactive);
        goTo(AppLifecycleState.resumed);
        expect(notes.updates, 6);
      });
    });

    test('because its note cannot be read ends as a note of its own with the '
        'last try in a row, and waits on as a title alone or emptied', () {
      fakeAsync((async) {
        notes.failsReads = true;
        write();
        write(title: 'Renamed', content: 'alpha');
        write(content: '');
        async.elapse(const Duration(seconds: 13));
        expect(notes.rows, hasLength(1));
        async.elapse(const Duration(seconds: 1));
        expect(notes.rows, {
          'a': ('Log', 'alpha'),
          'new-1': ('Log (2)', 'alpha typed'),
        });
        expect(unsavedWork.hasUnwritten, isTrue);

        notes.failsReads = false;
        unawaited(unsavedWork.flushAll());
        async.flushMicrotasks();
        expect(notes.rows, {
          'a': ('Renamed', ''),
          'new-1': ('Log (2)', 'alpha typed'),
        });
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });

    test('has these tries at their time, however often it is tried in '
        'between', () {
      fakeAsync((async) {
        notes.failsReads = true;
        write();
        for (var second = 0; second < 13; second++) {
          unawaited(unsavedWork.flushAll());
          async.elapse(const Duration(seconds: 1));
        }
        expect(notes.rows, hasLength(1));
        async.elapse(const Duration(seconds: 1));
        expect(notes.rows['new-1'], ('Log (2)', 'alpha typed'));
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('has none of them left once a try in between lands', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.elapse(const Duration(seconds: 1));
        notes.fails = false;
        unawaited(unsavedWork.flushAll());
        async.flushMicrotasks();
        expect(notes.updates, 2);
        expect(async.pendingTimers, isEmpty);
      });
    });

    test('is unwritten work until it lands', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.elapse(const Duration(minutes: 1));
        expect(unsavedWork.hasUnwritten, isTrue);

        notes.fails = false;
        unawaited(unsavedWork.flushAll());
        async.flushMicrotasks();
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });
  });

  group('a flush', () {
    test('waits for a write under way and starts no second one', () {
      fakeAsync((async) {
        final gate = notes.gate = Completer<void>();
        write();
        var flushed = false;
        unawaited(unsavedWork.flushAll().then((_) => flushed = true));
        async.flushMicrotasks();
        expect(flushed, isFalse);

        gate.complete();
        async.flushMicrotasks();
        expect(flushed, isTrue);
        expect(notes.updates, 1);
      });
    });

    test('under way when the text is handed over waits for it too', () {
      fakeAsync((async) {
        final page = Completer<void>();
        final leave = unsavedWork.register(() => page.future);
        var flushed = false;
        unawaited(unsavedWork.flushAll().then((_) => flushed = true));
        final gate = notes.gate = Completer<void>();
        write();
        leave();
        page.complete();
        async.flushMicrotasks();
        expect(flushed, isFalse);

        gate.complete();
        async.flushMicrotasks();
        expect(flushed, isTrue);
        expect(notes.rows['a'], ('Log', 'alpha typed'));
      });
    });
  });

  test('the database closed and opened again, as for a rename, has what is '
      'held written', () {
    fakeAsync((async) {
      notes.fails = true;
      write();
      async.flushMicrotasks();
      DatabaseLifecycle.notifyDatabaseSwitching();
      async.elapse(const Duration(minutes: 1));
      expect(unsavedWork.hasUnwritten, isTrue);

      notes.fails = false;
      unawaited(unsavedWork.flushAll());
      async.flushMicrotasks();
      expect(notes.rows, {'a': ('Log', 'alpha typed')});
    });
  });

  group('a database switch', () {
    test('lets go of what is held, and of its timers', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.flushMicrotasks();
        DatabaseLifecycle.notifyDatabaseReplaced();
        expect(async.pendingTimers, isEmpty);

        notes.fails = false;
        unawaited(unsavedWork.flushAll());
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 1);
        expect(notes.rows, {'a': ('Log', 'alpha')});
      });
    });

    test('during a try stops it short of the write', () {
      fakeAsync((async) {
        final gate = notes.readGate = Completer<void>();
        write();
        async.flushMicrotasks();
        DatabaseLifecycle.notifyDatabaseReplaced();
        gate.complete();
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 0);
        expect(notes.rows, {'a': ('Log', 'alpha')});
      });
    });

    test('is heard again for a text held after it', () {
      fakeAsync((async) {
        DatabaseLifecycle.notifyDatabaseReplaced();
        notes.fails = true;
        write();
        async.flushMicrotasks();
        DatabaseLifecycle.notifyDatabaseReplaced();
        expect(async.pendingTimers, isEmpty);
      });
    });
  });

  group('a text may be in its note already', () {
    test('until the write its page left behind has answered, and in no other '
        'note', () {
      fakeAsync((async) {
        openEditorOn('a');
        notes.failsCreates = true;
        final landed = Completer<void>();
        write(landedLate: true, isWriting: true, until: landed.future);
        async.flushMicrotasks();
        expect(writer.isLanding('a'), isTrue);
        expect(writer.isLanding('b'), isFalse);
        landed.complete();
        async.flushMicrotasks();
        expect(writer.isLanding('a'), isFalse);

        // It goes beside the note, sooner or later.
        expect(unsavedWork.hasUnwritten, isTrue);
        notes.failsCreates = false;
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows['new-1'], ('Log (2)', 'alpha typed'));
      });
    });

    test('while its own write is out, landing or not, and not before', () {
      fakeAsync((async) {
        final read = notes.readGate = Completer<void>();
        write();
        async.flushMicrotasks();
        expect(writer.isLanding('a'), isFalse);

        final gate = notes.gate = Completer<void>();
        read.complete();
        async.flushMicrotasks();
        expect(writer.isLanding('a'), isTrue);
        notes.fails = true;
        gate.complete();
        async.flushMicrotasks();
        expect(writer.isLanding('a'), isFalse);

        notes.fails = false;
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
        expect(writer.isLanding('a'), isFalse);
      });
    });
  });

  group('while another database is open,', () {
    late int own;
    late int other;
    setUp(() {
      own = DatabaseLifecycle.identity.value;
      other = DatabaseLifecycle.newIdentity();
    });
    // The database of each case is deleted, and not the one it was over.
    tearDown(() => DatabaseLifecycle.notifyDatabaseGone(own));

    void leave() => DatabaseLifecycle.notifyDatabaseOpened(other);
    void comeBack() => DatabaseLifecycle.notifyDatabaseOpened(own);

    test('a text held waits, unwritten, and lands unasked once its own is '
        'back', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.flushMicrotasks();
        expect(notes.updates, 1);

        for (var times = 0; times < 2; times++) {
          leave();
          unawaited(unsavedWork.flushAll());
          async.flushMicrotasks();
          expect(async.pendingTimers, isEmpty);
          expect(notes.updates, 1 + times);
          expect(unsavedWork.hasUnwritten, isTrue);

          comeBack();
          async.flushMicrotasks();
          expect(notes.updates, 2 + times);
        }

        // The tries begin anew: the disk is another one's fault by now.
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 6);
        leave();
        notes.fails = false;
        comeBack();
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
        expect(unsavedWork.hasUnwritten, isFalse);
      });
    });

    test('a text on its way in the first is in no note of the other', () {
      fakeAsync((async) {
        final landed = Completer<void>();
        write(landedLate: true, isWriting: true, until: landed.future);
        async.flushMicrotasks();
        leave();
        expect(writer.isLanding('a'), isFalse);
        comeBack();
        expect(writer.isLanding('a'), isTrue);
        landed.complete();
        async.flushMicrotasks();
      });
    });

    test('a text handed over for the first waits for it', () {
      fakeAsync((async) {
        leave();
        writer.write(
          (
            title: 'Log',
            content: 'alpha typed',
            isWriting: false,
            settled: () async => (
              noteId: 'a',
              title: false,
              body: true,
              landedLate: false,
              untold: false,
              isBaseline: (String content) => content == 'alpha',
            ),
          ),
          folderId: 'f',
          database: own,
        );
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 0);
        expect(unsavedWork.hasUnwritten, isTrue);

        comeBack();
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
      });
    });

    test('a text is not passed over for a page of that one, though its note '
        'has the same id', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.flushMicrotasks();
        leave();
        notes.fails = false;
        write(content: 'alpha anew', isWriting: true);
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'alpha anew')});

        notes.put('a', 'alpha', title: 'Log');
        comeBack();
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
      });
    });

    test('what a try read there decides nothing, though its own is back', () {
      fakeAsync((async) {
        final gate = notes.readGate = Completer<void>();
        // The other database holds no such note.
        notes.deleted.add('a');
        write();
        async.flushMicrotasks();
        leave();
        comeBack();
        gate.complete();
        async.flushMicrotasks();
        expect(notes.rows, {'a': ('Log', 'alpha')});

        notes
          ..readGate = null
          ..deleted.clear();
        async.elapse(const Duration(seconds: 2));
        expect(notes.rows, {'a': ('Log', 'alpha typed')});
      });
    });

    test('a text is let go only once its own database is deleted', () {
      fakeAsync((async) {
        notes.fails = true;
        write();
        async.flushMicrotasks();
        leave();
        DatabaseLifecycle.notifyDatabaseGone(DatabaseLifecycle.newIdentity());
        expect(unsavedWork.hasUnwritten, isTrue);

        DatabaseLifecycle.notifyDatabaseGone(own);
        expect(unsavedWork.hasUnwritten, isFalse);
        expect(DatabaseLifecycle.identity.value, other);
        notes.fails = false;
        unawaited(unsavedWork.flushAll());
        async.elapse(const Duration(minutes: 1));
        expect(notes.updates, 1);
      });
    });

    group('a merge still to be announced is settled by the row once its own is '
        'back:', () {
      void listen({int? database}) => writer.awaitMerge((
        noteId: 'a',
        held: 'mine',
        claimed: true,
        copy: (change, text) => (
          folderId: 'f',
          title: (copy) => copy == 1 ? 'Kept' : 'Kept $copy',
          content: text,
          label: ItemLabel.none,
        ),
        keptBeside: null,
        onKept: null,
      ), database: database);

      for (final afterLeaving in [false, true]) {
        final when = afterLeaving ? 'after it left' : 'before it left';

        test('the text is kept where the note holds another, listened for '
            '$when', () {
          fakeAsync((async) {
            if (!afterLeaving) listen();
            leave();
            if (afterLeaving) listen(database: own);
            notes.put('a', 'theirs', title: 'Log');
            async.elapse(const Duration(minutes: 1));
            expect(notes.isHeard, isFalse);
            expect(notes.rows, hasLength(1));
            expect(unsavedWork.hasUnwritten, isTrue);

            comeBack();
            async.flushMicrotasks();
            expect(notes.rows, {
              'a': ('Log', 'theirs'),
              'new-1': ('Kept', 'mine'),
            });
            expect(unsavedWork.hasUnwritten, isFalse);
          });
        });

        test('nothing is where the note holds it, listened for $when', () {
          fakeAsync((async) {
            if (!afterLeaving) listen();
            leave();
            if (afterLeaving) listen(database: own);
            notes.put('a', 'mine', title: 'Log');
            comeBack();
            async.flushMicrotasks();
            expect(notes.rows, {'a': ('Log', 'mine')});
            expect(unsavedWork.hasUnwritten, isFalse);
          });
        });
      }
    });
  });

  // A page without the writer only logs what it lets go, and no test runs the
  // app's registrations.
  test('the app registers the writer', () {
    expect(
      File('lib/core/di/injection.dart').readAsStringSync(),
      contains('getIt.registerSingleton<LateNoteWriter>('),
    );
  });
}

class _Folders extends Fake implements FolderStorageService {
  /// The answer for every folder, null for the folder itself.
  String? nearest;

  @override
  Future<String> nearestLiveFolderId(String folderId) async =>
      nearest ?? folderId;
}

/// One folder's notes in memory, under the real service's title rule.
class _Notes extends Fake implements NoteStorageService {
  final Map<String, (String title, String content)> rows = {};
  final Map<String, String> folderOf = {};
  final Set<String> deleted = {};

  /// Updates asked for, the failed ones included.
  int updates = 0;
  bool fails = false;
  bool failsCreates = false;
  bool failsReads = false;
  Completer<void>? gate;
  Completer<void>? readGate;
  int _created = 0;

  final _changes = StreamController<NoteChange>.broadcast(sync: true);
  void announce(NoteChange change) => _changes.add(change);
  bool get isHeard => _changes.hasListener;

  @override
  Stream<NoteChange> get changes => _changes.stream;

  void put(String id, String content, {required String title}) =>
      rows[id] = (title, content);

  NoteMetadata _metadata(String id) => NoteMetadata(
    id: id,
    folderId: folderOf[id] ?? 'f',
    title: rows[id]!.$1,
    preview: '',
    contentLength: rows[id]!.$2.length,
    chunkCount: 1,
    isCompressed: false,
    createdAt: DateTime(2026),
    updatedAt: DateTime(2026),
  );

  @override
  Future<NoteMetadata?> getNoteMetadata(String noteId) async {
    await readGate?.future;
    if (failsReads) throw StateError('getNoteMetadata failed');
    return rows.containsKey(noteId) && !deleted.contains(noteId)
        ? _metadata(noteId)
        : null;
  }

  @override
  Future<LazyNote?> loadNoteWithContent(String noteId) async {
    if (failsReads) throw StateError('loadNoteWithContent failed');
    return LazyNote(
      metadata: _metadata(noteId),
      // A delete leaves the row and takes its text.
      content: deleted.contains(noteId) ? '' : rows[noteId]!.$2,
      isContentLoaded: true,
    );
  }

  @override
  Future<bool> noteTitleExistsInFolder({
    required String folderId,
    required String title,
    String? excludeId,
  }) async => rows.entries.any(
    (row) =>
        row.key != excludeId &&
        !deleted.contains(row.key) &&
        title.trim().isNotEmpty &&
        row.value.$1.toLowerCase() == title.trim().toLowerCase(),
  );

  Future<void> _refuseTaken(String title, {String? except}) async {
    if (!await noteTitleExistsInFolder(
      folderId: 'f',
      title: title,
      excludeId: except,
    )) {
      return;
    }
    throw DuplicateNameException(
      kind: DuplicateNameKind.note,
      name: title,
      parentId: 'f',
    );
  }

  @override
  Future<NoteMetadata> createNote({
    required String folderId,
    required String title,
    required String content,
    ItemLabel label = ItemLabel.none,
  }) async {
    if (failsCreates) throw StateError('createNote failed');
    await _refuseTaken(title);
    final id = 'new-${++_created}';
    folderOf[id] = folderId;
    put(id, content, title: title);
    return _metadata(id);
  }

  @override
  Future<NoteMetadata?> updateNote({
    required String noteId,
    String? title,
    String? content,
    NoteMetadata? current,
    String? onlyOver,
  }) async {
    updates++;
    await gate?.future;
    if (fails) throw StateError('updateNote failed');
    if (deleted.contains(noteId)) return null;
    if (title != null) await _refuseTaken(title, except: noteId);
    final row = rows[noteId]!;
    if (onlyOver != null && row.$2 != onlyOver) return null;
    put(noteId, content ?? row.$2, title: title ?? row.$1);
    return _metadata(noteId);
  }
}
