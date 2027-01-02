import 'dart:async';

import 'package:fake_async/fake_async.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:anta/bloc/optimized_note/optimized_note_bloc.dart'
    show NoteWriteRefusedException, OptimizedNoteBloc;
import 'package:anta/bloc/optimized_note/optimized_note_event.dart';
import 'package:anta/constants/app_constants.dart';
import 'package:anta/controllers/note_save_coordinator.dart';
import 'package:anta/models/note_change.dart';
import 'package:anta/models/note_metadata.dart';
import 'package:anta/repositories/note_repository.dart' show NoteRepository;
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/late_note_writer.dart' show LateNoteTarget;
import 'package:anta/services/note_storage_service.dart';

import '../database/support/db_test_support.dart';

/// The editor's persistence contract, driven through a real
/// [AutoSaveService] with the timings shortened.
///
/// Three rules are the whole point of this file. A brand-new note is
/// written the moment it holds anything, so a process death never costs
/// the user the first paragraph. A title that collides with a sibling
/// never blocks the save — the content lands under the note's existing
/// title and the user is told once, not once per keystroke. And the
/// dirty flag the app bar watches is published outside the frame that
/// detected the change.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('early create', () {
    test('the first non-empty content persists the note', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.type('hello');
        async.flushMicrotasks();

        expect(h.creates, hasLength(1));
        expect(h.creates.single.folderId, 'folder-1');
        expect(h.creates.single.title, '');
        expect(h.creates.single.content, 'hello');
        expect(h.coordinator.isCreatingNewNote, isTrue);

        h.dispose();
      });
    });

    test('whitespace alone is not worth a note', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.type('   \n  ');
        async.flushMicrotasks();

        expect(h.events, isEmpty);
        expect(h.coordinator.isCreatingNewNote, isFalse);

        h.dispose();
      });
    });

    test('a title alone is enough', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.title = 'Named';
        h.coordinator.onContentChanged();
        async.flushMicrotasks();

        expect(h.creates.single.title, 'Named');
        expect(h.creates.single.content, '');

        h.dispose();
      });
    });

    test('further typing while the create is in flight creates once', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.type('hello');
        h.type('hello world');
        h.type('hello world again');
        async.flushMicrotasks();

        expect(h.creates, hasLength(1));

        h.dispose();
      });
    });

    test('typing through a title lookup still creates once', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        // A non-empty title sends the create through `titleExists`, so the
        // next two keystrokes land while that lookup is still in flight —
        // the window in which the coordinator used to dispatch one create
        // per keystroke.
        h.title = 'Named';
        h.type('a');
        h.type('ab');
        h.type('abc');
        async.flushMicrotasks();

        expect(h.creates, hasLength(1));
        expect(h.lookups, hasLength(1));
        expect(
          h.creates.single.content,
          'a',
          reason:
              'the create captures the content it saw before the lookup; '
              'the rest is picked up by auto-save once the id lands',
        );

        h.dispose();
      });
    });

    test('a pop mid-lookup waits for the create instead of dropping it', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.title = 'Named';
        h.type('draft');
        // No flush: the lookup is still pending, so the in-flight guard is
        // already raised when the page pops.
        var popped = false;
        unawaited(h.coordinator.saveBeforeExit().then((_) => popped = true));
        async.flushMicrotasks();

        expect(popped, isTrue);
        expect(h.creates, hasLength(1));
        expect(h.creates.single.content, 'draft');

        h.dispose();
      });
    });

    test('a colliding title creates the note untitled and warns', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();
        h.taken.add('taken');

        h.title = 'Taken';
        h.type('body');
        async.flushMicrotasks();

        expect(h.creates.single.title, '');
        expect(h.creates.single.content, 'body');
        expect(h.warnings, ['Taken']);
        expect(
          h.lookups.single.excludeId,
          isNull,
          reason: 'a note that does not exist yet excludes nothing',
        );

        h.dispose();
      });
    });

    test('content survives a lifecycle pause before the first keystroke '
        'reached the bloc', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        // Text present but never announced — the OS suspends us first.
        h.content = 'draft';
        h.coordinator.saveOnLifecyclePause();
        async.flushMicrotasks();

        expect(h.creates.single.content, 'draft');

        h.dispose();
      });
    });

    test('the created content keeps its leading whitespace', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        // An indented list item is the common case: trimming the text on
        // the way to the bloc silently re-levels the user's first line.
        h.type('  - a');
        async.flushMicrotasks();

        expect(h.creates.single.content, '  - a');

        h.dispose();
      });
    });

    test('a create that failed is started again by the next keystroke, and '
        'a title already reported as taken is not reported twice', () {
      fakeAsync((async) {
        final h = _Harness()
          ..createGate = Completer<void>()
          ..coordinator.start();
        h.taken.add('taken');
        h.title = 'Taken';
        h.type('a');
        async.flushMicrotasks();
        h.createGate!.completeError(StateError('disk full'));
        async.flushMicrotasks();
        expect(h.coordinator.isCreatingNewNote, isFalse);

        h.createGate = Completer<void>()..complete();
        h.type('ab');
        async.flushMicrotasks();

        expect(h.creates.map((c) => c.content), ['a', 'ab']);
        expect(h.coordinator.effectiveNoteId, 'new-id');
        expect(h.warnings, ['Taken']);

        h.dispose();
      });
    });

    test('a lifecycle pause mid-create does not release the pop early', () {
      fakeAsync((async) {
        final gate = Completer<void>();
        final h = _Harness()
          ..lookupGate = gate
          ..coordinator.start();

        // A non-empty title parks the create inside `titleExists`.
        h.title = 'Named';
        h.type('draft');
        async.flushMicrotasks();
        expect(h.lookups, hasLength(1));
        expect(h.creates, isEmpty, reason: 'the create is still in the lookup');

        // The OS suspends us mid-create. Nothing new may start, and the
        // future the pop joins must stay the one that is still running.
        h.coordinator.saveOnLifecyclePause();
        async.flushMicrotasks();

        var popped = false;
        unawaited(h.coordinator.saveBeforeExit().then((_) => popped = true));
        async.flushMicrotasks();

        expect(
          popped,
          isFalse,
          reason: 'the pop must wait for the create that is actually running',
        );
        expect(h.creates, isEmpty);

        gate.complete();
        async.flushMicrotasks();

        expect(popped, isTrue);
        expect(h.creates, hasLength(1));
        expect(h.creates.single.content, 'draft');

        h.dispose();
      });
    });
  });

  group('a synced change (record §3.9)', () {
    test('a held write leaves the text unsaved and lands once released', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.mayWrite = false;

        h.type('v1');
        async.elapse(_Harness.debounce);

        expect(h.updates, isEmpty);
        expect(h.coordinator.hasChanges.value, isTrue);
        expect(
          h.coordinator.saveStatus.value,
          SaveStatus.unsaved,
          reason: 'a deliberate hold is not a failure (L8)',
        );

        h.mayWrite = true;
        async.elapse(_Harness.debounce);

        expect(h.updates.single.content, 'v1');
        expect(h.coordinator.hasChanges.value, isFalse);
        h.dispose();
      });
    });

    test('leaving the page writes even while held', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.mayWrite = false;

        h.type('v1');
        unawaited(h.coordinator.saveBeforeExit());
        async.flushMicrotasks();

        expect(h.updates.single.content, 'v1');
        h.dispose();
      });
    });

    test('the baseline is the text last loaded or saved, never the live '
        'text', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.type('v1');
        expect(h.coordinator.isSavedContent('v0'), isTrue);
        expect(h.coordinator.isSavedContent('v1'), isFalse);
        async.elapse(_Harness.debounce);
        expect(h.coordinator.isSavedContent('v1'), isTrue);
        h.dispose();
      });
    });

    test('after a merge kept as a copy the next save writes the editor\'s '
        'text, even when it is the old baseline again', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.type('v1');
        h.type('v0');

        h.coordinator.adoptStoredContent('theirs');
        async.elapse(_Harness.debounce);

        expect(h.updates.single.content, 'v0');
        h.dispose();
      });
    });

    test('after a merge that is still to be told of the editor\'s text is '
        'written again, stored or not, on the deadline it has', () {
      for (final isTyped in const [true, false]) {
        fakeAsync((async) {
          final h = _Harness.existing()..coordinator.start();
          const short = Duration(milliseconds: 1);
          if (isTyped) {
            h.type('v1');
            async.elapse(_Harness.debounce - short);
          }
          h.coordinator.loseStoredContent();
          expect(h.coordinator.hasChanges.value, isTrue);
          expect(h.coordinator.saveStatus.value, SaveStatus.unsaved);
          async.elapse(isTyped ? short : _Harness.debounce);
          expect(h.updates.single.content, isTyped ? 'v1' : 'v0');
          expect(h.coordinator.hasChanges.value, isFalse);
          h.dispose();
        });
      }
    });

    test('a retarget points later saves at the new id, baselined on what '
        'its create wrote', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.type('v1');

        h.coordinator.retarget('note-2', title: 'Original', content: 'v1');
        async.elapse(_Harness.debounce);
        expect(h.updates, isEmpty, reason: 'the create already wrote v1');
        expect(h.coordinator.hasChanges.value, isFalse);

        h.type('v2');
        async.elapse(_Harness.debounce);

        expect(h.coordinator.effectiveNoteId, 'note-2');
        expect(h.updates.single.noteId, 'note-2');
        expect(h.updates.single.content, 'v2');
        h.dispose();
      });
    });

    test('a keystroke made while a write waits at the gate stays unsaved and '
        'lands in a second write (S4b-1 review H1)', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        final release = Completer<bool>();
        h.gate = (_) => release.future;

        h.type('v1');
        async.elapse(_Harness.debounce);
        // Typed while the write waits; its own debounce runs out meanwhile
        // and is dropped by the write in flight.
        h.type('v2');
        async.elapse(_Harness.debounce);
        expect(h.updates, isEmpty);

        h.gate = null;
        release.complete(true);
        async.flushMicrotasks();

        expect(h.updates.single.content, 'v1');
        expect(
          h.coordinator.hasChanges.value,
          isTrue,
          reason: 'v2 is on screen and not written: a reload must not run',
        );
        expect(h.coordinator.saveStatus.value, SaveStatus.unsaved);

        async.elapse(_Harness.debounce);
        expect(h.updates.map((u) => u.content), ['v1', 'v2']);
        expect(h.coordinator.hasChanges.value, isFalse);
        h.dispose();
      });
    });

    test('a held title-only write keeps the body a merge adopted meanwhile '
        'as the baseline (M6)', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        final release = Completer<bool>();
        h.gate = (_) => release.future;

        h.rename('Renamed');
        async.elapse(_Harness.debounce);
        // The page reloads the merged body in place, the title pending.
        h.type('theirs');
        h.coordinator.adoptStoredContent('theirs');
        h.gate = null;
        release.complete(true);
        async.flushMicrotasks();
        async.elapse(_Harness.debounce);

        expect(h.updates.single.title, 'Renamed');
        expect(h.updates.single.content, isNull);
        expect(h.coordinator.isSavedContent('theirs'), isTrue);
        expect(h.coordinator.hasChanges.value, isFalse);
        h.dispose();
      });
    });

    test('a plain flush is no exit: a write it makes keeps the hold, and so '
        'does every later one (M4)', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.mayWrite = false;

        h.type('v1');
        unawaited(h.coordinator.flush());
        async.flushMicrotasks();
        h.type('v2');
        async.elapse(_Harness.debounce);

        expect(h.updates, isEmpty);
        expect(h.leavingAsked, everyElement(isFalse));
        h.dispose();
      });
    });

    test('an exit that did not happen ends the exit\'s pass (M4)', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.type('v1');
        unawaited(h.coordinator.saveBeforeExit());
        async.flushMicrotasks();
        expect(h.leavingAsked, [true]);

        h.coordinator.exitAborted();
        h.mayWrite = false;
        h.type('v2');
        async.elapse(_Harness.debounce);

        expect(h.leavingAsked, [true, false]);
        expect(h.updates.map((u) => u.content), ['v1']);
        h.dispose();
      });
    });

    test('a second pause arriving before the first one\'s write lands still '
        'passes its own write (L9)', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.mayWrite = false;
        final landed = Completer<void>();
        h.updateGate = landed;

        h.type('v1');
        h.coordinator.saveOnLifecyclePause();
        async.flushMicrotasks();
        expect(h.updates.single.content, 'v1');

        h.type('v2');
        h.coordinator.saveOnLifecyclePause();
        h.updateGate = null;
        landed.complete();
        async.flushMicrotasks();

        expect(h.updates.map((u) => u.content), ['v1', 'v2']);
        expect(h.leavingAsked, [true, true]);
        h.dispose();
      });
    });

    test('a debounced write already at the gate when a pause begins is not '
        'the pause\'s: it is held, the pause\'s own write passes (L9)', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        final debounced = Completer<bool>();
        h.gate = (leaving) => leaving ? true : debounced.future;

        h.type('v1');
        async.elapse(_Harness.debounce);
        expect(h.leavingAsked, [false]);

        h.coordinator.saveOnLifecyclePause();
        debounced.complete(false);
        async.flushMicrotasks();

        expect(h.leavingAsked, [false, true]);
        expect(h.updates.single.content, 'v1');
        h.dispose();
      });
    });
  });

  group('updates', () {
    test('a change auto-saves against the note id', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.type('v1');
        async.elapse(_Harness.debounce);

        expect(h.updates, hasLength(1));
        expect(h.updates.single.noteId, 'note-1');
        expect(h.updates.single.content, 'v1');
        expect(
          h.updates.single.title,
          isNull,
          reason: 'an unchanged title is not resent',
        );
        expect(h.lookups, isEmpty);

        h.dispose();
      });
    });

    test('a save carries the metadata the page holds at that write, so the '
        'storage keeps its share flags without a census read', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        final held = NoteMetadata(
          id: 'note-1',
          folderId: 'folder-1',
          title: 'Original',
          preview: '',
          contentLength: 2,
          chunkCount: 1,
          isCompressed: false,
          createdAt: DateTime(2026, 11, 13),
          updatedAt: DateTime(2026, 11, 13),
          sharedThroughFolderId: 'shelf',
        );

        h.type('v1');
        async.elapse(_Harness.debounce);
        expect(h.updates.single.current, isNull);

        h.current = held;
        h.type('v2');
        async.elapse(_Harness.debounce);
        expect(h.updates.last.current, same(held));

        h.dispose();
      });
    });

    test('a unique new title is saved as typed', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.rename('Fresh');
        async.elapse(_Harness.debounce);

        expect(h.updates.single.title, 'Fresh');
        expect(h.lookups.single.title, 'Fresh');
        expect(
          h.lookups.single.excludeId,
          'note-1',
          reason: 'the note must not collide with itself',
        );
        expect(h.warnings, isEmpty);

        h.dispose();
      });
    });

    test('a title that only differs in case or padding is not looked up', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.rename('  original  ');
        async.elapse(_Harness.debounce);

        expect(h.lookups, isEmpty);
        expect(h.updates.single.title, '  original  ');

        h.dispose();
      });
    });

    test('a colliding title keeps the original one and warns once', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.taken.addAll(['taken', 'also taken']);

        h.rename('Taken');
        async.elapse(_Harness.debounce);

        expect(h.updates.single.title, 'Original');
        expect(h.updates.single.content, isNull);
        expect(h.warnings, ['Taken']);

        h.rename('Also Taken');
        async.elapse(_Harness.debounce);

        expect(h.updates.last.title, 'Original');
        expect(h.warnings, [
          'Taken',
        ], reason: 'the warning is one-shot until a unique title lands');

        h.rename('Unique');
        async.elapse(_Harness.debounce);
        expect(h.updates.last.title, 'Unique');

        h.rename('Taken');
        async.elapse(_Harness.debounce);
        expect(h.updates.last.title, 'Original');
        expect(h.warnings, [
          'Taken',
          'Taken',
        ], reason: 'a unique title re-arms the warning');

        h.dispose();
      });
    });

    test('clearing the title re-arms the duplicate warning', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.taken.add('taken');

        h.rename('Taken');
        async.elapse(_Harness.debounce);
        expect(h.warnings, ['Taken']);

        // An empty title has nothing to look up, so the one-shot guard was
        // never lowered — and retyping the same taken title said nothing.
        h.rename('');
        async.elapse(_Harness.debounce);
        expect(h.lookups, hasLength(1));

        h.rename('Taken');
        async.elapse(_Harness.debounce);

        expect(h.warnings, ['Taken', 'Taken']);

        h.dispose();
      });
    });

    test('retyping the original title re-arms the duplicate warning', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.taken.add('taken');

        h.rename('Taken');
        async.elapse(_Harness.debounce);
        expect(h.warnings, ['Taken']);

        h.rename('Original');
        async.elapse(_Harness.debounce);

        h.rename('Taken');
        async.elapse(_Harness.debounce);

        expect(h.warnings, ['Taken', 'Taken']);

        h.dispose();
      });
    });

    test('a note opened untitled falls back to an empty title', () {
      fakeAsync((async) {
        final h = _Harness.existing(originalTitle: null)..coordinator.start();
        h.taken.add('taken');

        h.rename('Taken');
        async.elapse(_Harness.debounce);

        expect(h.updates.single.title, '');

        h.dispose();
      });
    });

    test('forceSave writes the caller-supplied content immediately', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        unawaited(h.coordinator.forceSave(content: 'checkpoint'));
        async.flushMicrotasks();

        expect(h.updates.single.content, 'checkpoint');

        h.dispose();
      });
    });

    test('forceSave is inert for a note that was never created', () {
      fakeAsync((async) {
        final h = _Harness();

        unawaited(h.coordinator.forceSave(content: 'checkpoint'));
        async.flushMicrotasks();

        expect(h.events, isEmpty);

        h.dispose();
      });
    });
  });

  group('lifecycle pause', () {
    test(
      'an existing note is force-saved without waiting for the debounce',
      () {
        fakeAsync((async) {
          final h = _Harness.existing()..coordinator.start();

          h.type('v1');
          h.coordinator.saveOnLifecyclePause();
          async.flushMicrotasks();

          expect(h.updates.single.content, 'v1');

          h.dispose();
        });
      },
    );

    test('a brand-new note is created on the spot', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.content = 'draft';
        h.coordinator.saveOnLifecyclePause();
        async.flushMicrotasks();

        expect(h.creates.single.content, 'draft');

        h.dispose();
      });
    });

    test('an empty new note is not created', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.coordinator.saveOnLifecyclePause();
        async.flushMicrotasks();

        expect(h.events, isEmpty);

        h.dispose();
      });
    });
  });

  // Record D23: the page hands the Settings switch and slider through.
  group('configureAutoSave', () {
    test('the switch and the interval reach the service', () {
      final h = _Harness.existing();

      h.coordinator.configureAutoSave(enabled: false, intervalSeconds: 12);

      expect(h.autoSave.enabled, isFalse);
      expect(h.autoSave.debounceDelay, const Duration(seconds: 12));

      h.dispose();
    });

    test('the interval is clamped to the slider\'s 1-30 s', () {
      final h = _Harness.existing();

      h.coordinator.configureAutoSave(enabled: true, intervalSeconds: 0);
      expect(h.autoSave.debounceDelay, const Duration(seconds: 1));

      h.coordinator.configureAutoSave(enabled: true, intervalSeconds: 99);
      expect(h.autoSave.debounceDelay, const Duration(seconds: 30));

      h.dispose();
    });

    test('off: nothing is written on a timer, the exit flush writes', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.coordinator.configureAutoSave(enabled: false, intervalSeconds: 5);

        h.type('v1');
        async.elapse(_Harness.interval * 2);
        expect(h.updates, isEmpty);
        expect(h.coordinator.hasChanges.value, isTrue);
        expect(h.coordinator.saveStatus.value, SaveStatus.unsaved);

        unawaited(h.coordinator.saveBeforeExit());
        async.flushMicrotasks();

        expect(h.updates.single.content, 'v1');

        h.dispose();
      });
    });

    test('off: a lifecycle pause still writes', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.coordinator.configureAutoSave(enabled: false, intervalSeconds: 5);

        h.type('v1');
        h.coordinator.saveOnLifecyclePause();
        async.flushMicrotasks();

        expect(h.updates.single.content, 'v1');

        h.dispose();
      });
    });

    test('off: a new note is still created early', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();
        h.coordinator.configureAutoSave(enabled: false, intervalSeconds: 5);

        h.type('hello');
        async.flushMicrotasks();

        expect(h.creates.single.content, 'hello');

        h.dispose();
      });
    });
  });

  group('saveBeforeExit', () {
    test('an empty new note leaves nothing behind', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        unawaited(h.coordinator.saveBeforeExit());
        async.flushMicrotasks();

        expect(h.events, isEmpty);

        h.dispose();
      });
    });

    test('a new note with content is created before the page pops', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();
        h.taken.add('taken');

        h.title = 'Taken';
        h.content = 'draft';
        var popped = false;
        unawaited(h.coordinator.saveBeforeExit().then((_) => popped = true));
        async.flushMicrotasks();

        expect(popped, isTrue);
        expect(
          h.creates.single.title,
          '',
          reason: 'the title lookup completes before the caller pops',
        );
        expect(h.creates.single.content, 'draft');

        h.dispose();
      });
    });

    test('an existing note is flushed', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.type('v1');
        unawaited(h.coordinator.saveBeforeExit());
        async.flushMicrotasks();

        expect(h.updates.single.content, 'v1');

        h.dispose();
      });
    });

    test('a create already in flight is not repeated', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.type('draft');
        async.flushMicrotasks();
        unawaited(h.coordinator.saveBeforeExit());
        async.flushMicrotasks();

        expect(h.events, hasLength(1));

        h.dispose();
      });
    });
  });

  group('flushToStorage', () {
    /// Runs the flush and says whether it has completed.
    bool Function() flushing(_Harness h) {
      var done = false;
      unawaited(h.coordinator.flushToStorage().then((_) => done = true));
      return () => done;
    }

    test('an edited note: completes once its update has landed', () {
      fakeAsync((async) {
        final h = _Harness.existing()
          ..updateGate = Completer<void>()
          ..coordinator.start();
        h.type('v1');

        final done = flushing(h);
        async.flushMicrotasks();
        expect(h.updates.single.content, 'v1');
        expect(done(), isFalse);

        h.updateGate!.complete();
        async.flushMicrotasks();
        expect(done(), isTrue);

        h.dispose();
      });
    });

    test('a new note: completes once its create has landed, not at its '
        'dispatch', () {
      fakeAsync((async) {
        final h = _Harness()
          ..createGate = Completer<void>()
          ..coordinator.start();
        // Never announced, as when the quit beats the text listener.
        h.content = 'draft';

        final done = flushing(h);
        async.flushMicrotasks();
        expect(h.creates.single.content, 'draft');
        expect(done(), isFalse);

        h.createGate!.complete();
        async.flushMicrotasks();
        expect(done(), isTrue);
        expect(h.updates, isEmpty, reason: 'the create carried all of it');

        h.dispose();
      });
    });

    test('text typed after the create went out is written under the new id '
        'before it completes', () {
      fakeAsync((async) {
        final h = _Harness()
          ..createGate = Completer<void>()
          ..updateGate = Completer<void>()
          ..coordinator.start();
        h.type('first');
        async.flushMicrotasks();
        h.type('first and second');

        final done = flushing(h);
        h.createGate!.complete();
        async.flushMicrotasks();

        expect(h.creates.single.content, 'first');
        expect(h.updates.single.noteId, 'new-id');
        expect(h.updates.single.content, 'first and second');
        expect(done(), isFalse);

        h.updateGate!.complete();
        async.flushMicrotasks();
        expect(done(), isTrue);

        h.dispose();
      });
    });

    test('a create still inside its title lookup is joined', () {
      fakeAsync((async) {
        final h = _Harness()
          ..lookupGate = Completer<void>()
          ..createGate = (Completer<void>()..complete())
          ..coordinator.start();
        h.title = 'Named';
        h.type('draft');

        final done = flushing(h);
        async.flushMicrotasks();
        expect(h.creates, isEmpty);
        expect(done(), isFalse);

        h.lookupGate!.complete();
        async.flushMicrotasks();
        expect(h.creates, hasLength(1));
        expect(done(), isTrue);

        h.dispose();
      });
    });

    test('a create that fails still lets it complete, and leaves no '
        'unhandled error on the typing path', () {
      fakeAsync((async) {
        final h = _Harness()
          ..createGate = Completer<void>()
          ..coordinator.start();
        h.type('draft');
        async.flushMicrotasks();

        final done = flushing(h);
        h.createGate!.completeError(StateError('disk full'));
        async.flushMicrotasks();
        expect(done(), isTrue);

        h.dispose();
      });
    });

    test('a create that failed before the flush is started again, and its '
        'note adopted', () {
      fakeAsync((async) {
        final h = _Harness()
          ..createGate = Completer<void>()
          ..coordinator.start();
        h.type('draft');
        async.flushMicrotasks();
        h.createGate!.completeError(StateError('disk full'));
        async.flushMicrotasks();
        expect(h.creates, hasLength(1));

        h.createGate = Completer<void>()..complete();
        final done = flushing(h);
        async.flushMicrotasks();

        expect(done(), isTrue);
        expect(h.creates, hasLength(2));
        expect(h.creates.last.content, 'draft');
        expect(h.coordinator.effectiveNoteId, 'new-id');

        h.dispose();
      });
    });

    test('a create it joined and that fails is tried once more by the same '
        'flush', () {
      fakeAsync((async) {
        final h = _Harness()
          ..createGate = Completer<void>()
          ..coordinator.start();
        h.type('draft');
        async.flushMicrotasks();

        final done = flushing(h);
        final first = h.createGate!;
        h.createGate = Completer<void>()..complete();
        first.completeError(StateError('disk full'));
        async.flushMicrotasks();

        expect(done(), isTrue);
        expect(h.creates, hasLength(2));
        expect(h.coordinator.effectiveNoteId, 'new-id');

        h.dispose();
      });
    });

    test('a create whose title lookup threw is started again', () {
      fakeAsync((async) {
        final h = _Harness()
          ..failLookups = 1
          ..createGate = (Completer<void>()..complete())
          ..coordinator.start();
        h
          ..title = 'Named'
          ..content = 'draft';

        Object? error;
        unawaited(
          h.coordinator.flushToStorage().catchError((Object e) {
            error = e;
          }),
        );
        async.flushMicrotasks();
        expect(error, isStateError);
        expect(h.creates, isEmpty);

        final done = flushing(h);
        async.flushMicrotasks();
        expect(done(), isTrue);
        expect(h.creates.single.title, 'Named');
        expect(h.coordinator.effectiveNoteId, 'new-id');

        h.dispose();
      });
    });

    test('a body is being written from the moment it goes out until it has '
        'landed or failed, whatever is typed meanwhile, and none where the '
        'write is held or carries a title alone', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        void write() {
          unawaited(h.coordinator.flushToStorage().catchError((Object _) {}));
          async.flushMicrotasks();
        }

        for (final fails in const [false, true]) {
          h.failUpdates = fails;
          final held = Completer<bool>();
          h.gate = (_) => held.future;
          final gate = h.updateGate = Completer<void>();
          h.type('v1 $fails');
          write();
          expect(h.coordinator.isWritingBody, isFalse, reason: 'held');
          held.complete(true);
          async.flushMicrotasks();
          expect(h.coordinator.isWritingBody, isTrue);
          h.type('v0');
          expect(h.coordinator.isWritingBody, isTrue);
          gate.complete();
          async.flushMicrotasks();
          expect(h.coordinator.isWritingBody, isFalse, reason: 'over: $fails');
        }

        h
          ..gate = null
          ..failUpdates = false
          ..updateGate = null;
        write();
        h
          ..title = 'Another'
          ..coordinator.onContentChanged();
        final title = h.updateGate = Completer<void>();
        write();
        expect(h.updates.last.content, isNull);
        expect(h.coordinator.isWritingBody, isFalse, reason: 'a title alone');
        title.complete();
        async.flushMicrotasks();

        h.dispose();
      });
    });

    test('a title lookup that fails as the note is typed leaves no error '
        'behind, and the next keystroke creates the note', () {
      fakeAsync((async) {
        final h = _Harness()
          ..failLookups = 1
          ..createGate = (Completer<void>()..complete())
          ..title = 'Named'
          ..coordinator.start();
        h.type('d');
        async.flushMicrotasks();
        expect(h.creates, isEmpty);

        h.type('draft');
        async.flushMicrotasks();
        expect(h.creates.single.content, 'draft');
        expect(h.coordinator.effectiveNoteId, 'new-id');

        h.dispose();
      });
    });

    test('a create that landed is not started again', () {
      fakeAsync((async) {
        final h = _Harness()
          ..createGate = (Completer<void>()..complete())
          ..coordinator.start();
        h.type('draft');
        async.flushMicrotasks();

        final done = flushing(h);
        async.flushMicrotasks();
        expect(done(), isTrue);
        expect(h.events, hasLength(1));

        h.dispose();
      });
    });

    test('text typed while its own write is in flight is written too', () {
      fakeAsync((async) {
        final h = _Harness.existing()
          ..updateGate = Completer<void>()
          ..coordinator.start();
        h.type('v1');
        final done = flushing(h);
        async.flushMicrotasks();

        h.type('v2');
        final first = h.updateGate!;
        h.updateGate = null;
        first.complete();
        async.flushMicrotasks();

        expect(h.updates.map((u) => u.content), ['v1', 'v2']);
        expect(done(), isTrue);

        h.dispose();
      });
    });

    test('someone who never stops typing does not keep it', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        // Every write is met by another keystroke.
        var stroke = 0;
        h.gate = (_) {
          h.type('v${++stroke}');
          return true;
        };
        h.type('v0 edited');

        final done = flushing(h);
        async.flushMicrotasks();
        expect(done(), isTrue);

        h.dispose();
      });
    });

    test('an empty new note leaves nothing behind', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        final done = flushing(h);
        async.flushMicrotasks();
        expect(done(), isTrue);
        expect(h.events, isEmpty);

        h.dispose();
      });
    });

    test('its write passes a hold, as a pause\'s does, and a later debounced '
        'one does not', () {
      fakeAsync((async) {
        final h = _Harness.existing()
          ..mayWrite = false
          ..coordinator.start();
        h.type('v1');
        flushing(h);
        async.flushMicrotasks();
        expect(h.updates.single.content, 'v1');

        h.type('v2');
        async.elapse(_Harness.debounce);
        expect(h.leavingAsked, [true, false]);
        expect(h.updates, hasLength(1));

        h.dispose();
      });
    });

    test('a write that never completes counts as leaving only as long as its '
        'caller waits', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();
        h.content = 'draft';
        final done = flushing(h);
        async.flushMicrotasks();
        // The page adopts the id, and the create itself is never answered.
        h.coordinator.noteCreated('new-id');
        h.mayWrite = false;

        h.type('v1');
        async.elapse(_Harness.debounce);
        expect(h.leavingAsked, [true]);
        expect(h.updates.single.content, 'v1');

        async.elapse(AppConstants.unsavedWorkFlushLimit);
        h.type('v2');
        async.elapse(_Harness.debounce);
        expect(done(), isFalse);
        expect(h.leavingAsked, [true, false]);
        expect(h.updates, hasLength(1));

        h.dispose();
      });
    });

    test('a slow one still lands after the limit, and gives its privilege '
        'back once', () {
      fakeAsync((async) {
        final h = _Harness.existing()
          ..updateGate = Completer<void>()
          ..coordinator.start();
        h.type('v1');
        final done = flushing(h);
        async.elapse(AppConstants.unsavedWorkFlushLimit * 2);
        expect(done(), isFalse);

        h.updateGate!.complete();
        async.flushMicrotasks();
        expect(done(), isTrue);
        expect(h.coordinator.hasChanges.value, isFalse);

        // A flush after it has the privilege, and no later write does.
        h
          ..updateGate = null
          ..mayWrite = false
          ..type('v2');
        flushing(h);
        async.flushMicrotasks();
        h.type('v3');
        async.elapse(_Harness.debounce);
        expect(h.leavingAsked, [true, true, false]);

        h.dispose();
      });
    });

    test('behind a debounced write and a pause\'s own, it still waits for the '
        'text to land', () {
      fakeAsync((async) {
        final h = _Harness.existing()
          ..updateGate = Completer<void>()
          ..coordinator.start();
        h.type('v1');
        async.elapse(_Harness.debounce);
        expect(h.updates.single.content, 'v1');

        h.type('v2');
        h.coordinator.saveOnLifecyclePause();
        final done = flushing(h);
        final first = h.updateGate!;
        final second = h.updateGate = Completer<void>();
        first.complete();
        async.flushMicrotasks();
        expect(h.updates.last.content, 'v2');
        expect(done(), isFalse);

        second.complete();
        async.flushMicrotasks();
        expect(done(), isTrue);
        expect(h.updates, hasLength(2));

        h.dispose();
      });
    });

    test('with the saves disabled it writes nothing', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.type('v1');
        h.coordinator.disableSaves();

        final done = flushing(h);
        async.flushMicrotasks();
        expect(done(), isTrue);
        expect(h.events, isEmpty);

        h.dispose();
      });
    });
  });

  group('saveOnRequest', () {
    /// Runs it and gives its answer, null while there is none.
    bool? Function() asked(_Harness h) {
      bool? answer;
      unawaited(h.coordinator.saveOnRequest().then((it) => answer = it));
      return () => answer;
    }

    test(
      'is true once the text is stored, and where there is none to store',
      () {
        fakeAsync((async) {
          final h = _Harness.existing()
            ..updateGate = Completer<void>()
            ..coordinator.start();
          h.type('v1');
          final first = asked(h);
          async.flushMicrotasks();
          expect(first(), isNull);
          h.updateGate!.complete();
          async.flushMicrotasks();
          expect(first(), isTrue);
          final again = asked(h);
          async.flushMicrotasks();
          expect(again(), isTrue);
          expect(h.updates.single.content, 'v1');
          h.dispose();

          final blank = _Harness()..coordinator.start();
          final nothing = asked(blank);
          async.flushMicrotasks();
          expect(nothing(), isTrue);
          expect(blank.creates, isEmpty);
          blank.dispose();
        });
      },
    );

    test('is false where a write failed, a create or the lookup before it, '
        'and leaves no error behind', () {
      fakeAsync((async) {
        final written = _Harness.existing()
          ..failUpdates = true
          ..coordinator.start();
        written.type('v1');
        final update = asked(written);
        async.flushMicrotasks();
        expect(update(), isFalse);
        written.failUpdates = false;
        final again = asked(written);
        async.flushMicrotasks();
        expect(again(), isTrue);
        written.dispose();

        for (final lookupFails in [false, true]) {
          final h = _Harness()..coordinator.start();
          h
            ..title = 'Named'
            ..content = 'draft';
          if (lookupFails) h.failLookups = 1;
          final gate = h.createGate = Completer<void>();
          final create = asked(h);
          async.flushMicrotasks();
          if (!lookupFails) gate.completeError(StateError('disk full'));
          async.flushMicrotasks();
          expect(create(), isFalse, reason: 'lookup: $lookupFails');

          h.createGate = Completer<void>()..complete();
          final next = asked(h);
          async.flushMicrotasks();
          expect(next(), isTrue);
          expect(h.creates.last.content, 'draft');
          h.dispose();
        }
      });
    });

    test('says nothing against a text that is held, or refused by a deleted '
        'row', () {
      fakeAsync((async) {
        for (final isRefused in [false, true]) {
          final h = _Harness.existing()..coordinator.start();
          h
            ..mayWrite = isRefused
            ..refuseUpdates = isRefused
            ..type('v1');
          final save = asked(h);
          async.flushMicrotasks();
          expect(save(), isTrue);
          expect(h.coordinator.isWritten, isFalse);
          h.dispose();
        }
      });
    });

    test('asked again and again leaves the text all its retries', () {
      fakeAsync((async) {
        final h = _Harness.existing()
          ..failUpdates = true
          ..coordinator.start();
        h.type('v1');
        for (var i = 0; i < 6; i++) {
          asked(h);
          async.flushMicrotasks();
        }
        expect(h.updates, hasLength(6));

        // Short of the sweep that would write it as well.
        async.elapse(const Duration(seconds: 2 + 4 + 8));
        expect(h.updates, hasLength(9));
        h.dispose();
      });
    });
  });

  group('what a page that goes leaves unwritten', () {
    /// Takes it and lets the page go, then the write it still has out land.
    ({bool isWriting, bool title, bool body, bool landedLate}) leftBy(
      FakeAsync async,
      _Harness h,
    ) {
      final left = h.coordinator.takeUnwritten()!;
      final settled = left.settled();
      h.dispose();
      h.updateGate?.complete();
      late LateNoteTarget target;
      unawaited(settled.then((it) => target = it));
      async.flushMicrotasks();
      return (
        isWriting: left.isWriting,
        title: target.title,
        body: target.body,
        landedLate: target.landedLate,
      );
    }

    test('is no text where its write, still out, lands behind the page', () {
      fakeAsync((async) {
        final h = _Harness.existing()
          ..updateGate = Completer<void>()
          ..coordinator.start()
          ..type('v1');
        async.elapse(_Harness.debounce);
        expect(leftBy(async, h), (
          isWriting: true,
          title: false,
          body: false,
          landedLate: true,
        ));
      });
    });

    test('is a text that no write is out for', () {
      fakeAsync((async) {
        final h = _Harness.existing()
          ..coordinator.start()
          ..type('v1');
        expect(leftBy(async, h), (
          isWriting: false,
          title: false,
          body: true,
          landedLate: false,
        ));
      });
    });

    test('is a text that a merge went over, whether it had landed or was still '
        'to say so, and that is based on what it was before', () {
      for (final isOut in const [true, false]) {
        fakeAsync((async) {
          final h = _Harness.existing()..coordinator.start();
          final gate = h.updateGate = isOut ? Completer<void>() : null;
          h.type('v1');
          async.elapse(_Harness.debounce);
          h.coordinator.loseStoredContent();
          final left = h.coordinator.takeUnwritten()!;
          expect(left.isWriting, isOut);
          late LateNoteTarget target;
          unawaited(left.settled().then((it) => target = it));
          h.dispose();
          gate?.complete();
          async.flushMicrotasks();
          expect((target.body, target.landedLate), (true, false));
          expect(target.isBaseline(isOut ? 'v0' : 'v1'), isTrue);
        });
      }
    });

    test('is no text where one that a merge went over is written once more by '
        'a write still out, which lands behind the page', () {
      fakeAsync((async) {
        final h = _Harness.existing()
          ..coordinator.start()
          ..updateGate = Completer<void>();
        h.coordinator.loseStoredContent();
        async.elapse(_Harness.debounce);
        expect(leftBy(async, h), (
          isWriting: true,
          title: false,
          body: false,
          landedLate: true,
        ));
      });
    });

    test('is a title, over a text that landed before the page went', () {
      fakeAsync((async) {
        final h = _Harness.existing()
          ..coordinator.start()
          ..type('v1');
        async.elapse(_Harness.debounce);
        h
          ..updateGate = Completer<void>()
          ..rename('Named');
        async.elapse(_Harness.debounce);
        expect(leftBy(async, h), (
          isWriting: true,
          title: false,
          body: false,
          landedLate: false,
        ));
      });
    });
  });

  group('noteCreated', () {
    test('adopts the id and tracks, so the next change updates', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.type('hello');
        async.flushMicrotasks();
        expect(h.creates, hasLength(1));

        h.coordinator.noteCreated('note-9');
        expect(h.coordinator.effectiveNoteId, 'note-9');
        expect(h.coordinator.isCreatingNewNote, isFalse);

        h.type('hello world');
        async.elapse(_Harness.debounce);

        expect(h.updates.single.noteId, 'note-9');
        expect(h.updates.single.content, 'hello world');

        h.dispose();
      });
    });

    test('content typed while the create was in flight is still written', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.type('h');
        async.flushMicrotasks();
        expect(h.creates.single.content, 'h');

        // The rest of the word lands before the bloc reports the id, so
        // the auto-save baseline has to be what the create wrote ('h'),
        // not what the editor holds now.
        h.type('hello');
        h.coordinator.noteCreated('note-9');

        unawaited(h.coordinator.saveBeforeExit());
        async.flushMicrotasks();

        expect(h.updates, hasLength(1));
        expect(h.updates.single.noteId, 'note-9');
        expect(h.updates.single.content, 'hello');

        h.dispose();
      });
    });

    test('a title typed while the create was in flight is still written', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.type('body');
        async.flushMicrotasks();
        expect(h.creates.single.title, '');

        h.title = 'Named';
        h.coordinator.onContentChanged();
        h.coordinator.noteCreated('note-9');

        unawaited(h.coordinator.saveBeforeExit());
        async.flushMicrotasks();

        expect(h.updates.single.title, 'Named');

        h.dispose();
      });
    });
  });

  group('contentLoaded', () {
    test('the loaded text is a baseline, not an edit', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        // The page loads the stored text into the editor, which fires its
        // text listener exactly like a keystroke would.
        h.type('the stored text');
        h.coordinator.contentLoaded();
        async.elapse(_Harness.debounce * 10);

        expect(h.events, isEmpty, reason: 'reading a note must not rewrite it');
        expect(h.coordinator.hasChanges.value, isFalse);

        h.dispose();
      });
    });

    test('an edit after the load still saves', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.type('the stored text');
        h.coordinator.contentLoaded();

        h.type('the stored text, edited');
        async.elapse(_Harness.debounce);

        expect(h.updates.single.content, 'the stored text, edited');

        h.dispose();
      });
    });
  });

  group('hasChanges', () {
    test('markChanged flips it exactly once', () {
      fakeAsync((async) {
        final h = _Harness();
        final seen = <bool>[];
        h.coordinator.hasChanges.addListener(
          () => seen.add(h.coordinator.hasChanges.value),
        );

        h.coordinator.markChanged();
        h.coordinator.markChanged();

        expect(seen, [true]);
        expect(h.coordinator.hasChanges.value, isTrue);

        h.dispose();
      });
    });

    test('markChanged arms auto-save for a listener-bypassing edit', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        // A checkbox toggled through the tap interceptor: the document
        // moved without the page's text listener ever running.
        h.content = 'v0 [x]';
        h.coordinator.markChanged();
        async.elapse(_Harness.debounce);

        expect(h.updates.single.content, 'v0 [x]');
        expect(h.coordinator.hasChanges.value, isFalse);

        h.dispose();
      });
    });

    test('markChanged on a note that does not exist yet only flags it', () {
      fakeAsync((async) {
        final h = _Harness();

        h.coordinator.markChanged();
        async.elapse(_Harness.debounce * 10);

        expect(h.coordinator.hasChanges.value, isTrue);
        expect(h.events, isEmpty);

        h.dispose();
      });
    });

    test('a completed save clears it', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.type('v1');
        expect(h.coordinator.hasChanges.value, isTrue);

        async.elapse(_Harness.debounce);

        expect(h.coordinator.hasChanges.value, isFalse);
        expect(h.coordinator.saveStatus.value, SaveStatus.saved);

        h.dispose();
      });
    });

    testWidgets('a change detected mid-frame lands after it', (tester) async {
      final h = _Harness();
      addTearDown(h.dispose);
      bool? duringBuild;

      await tester.pumpWidget(
        Builder(
          builder: (context) {
            h.coordinator.markChanged();
            duringBuild = h.coordinator.hasChanges.value;
            return const SizedBox.shrink();
          },
        ),
      );

      expect(
        duringBuild,
        isFalse,
        reason: 'writing a listenable mid-build would rebuild during layout',
      );
      expect(h.coordinator.hasChanges.value, isTrue);
    });
  });

  group('saveStatus', () {
    test('follows the service outside a frame, with no delay', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        final seen = <SaveStatus>[];
        h.coordinator.saveStatus.addListener(
          () => seen.add(h.coordinator.saveStatus.value),
        );

        h.type('v1');
        expect(seen, [SaveStatus.unsaved]);

        async.elapse(_Harness.debounce);
        expect(seen, [SaveStatus.unsaved, SaveStatus.saving, SaveStatus.saved]);

        h.dispose();
      });
    });

    testWidgets('a status change detected mid-frame lands after it — the '
        'app bar\'s builder is already clean by then, and dirtying it '
        'during the build is what threw', (tester) async {
      final h = _Harness.existing()..coordinator.start();
      var editDuringBuild = false;
      late StateSetter rebuildEditor;
      SaveStatus? duringBuild;

      try {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Column(
              children: [
                // The app bar's indicator: built first, listening.
                ValueListenableBuilder<SaveStatus>(
                  valueListenable: h.coordinator.saveStatus,
                  builder: (context, status, _) => Text(status.name),
                ),
                // The editor below it, whose build is where the fork's
                // controller notified.
                StatefulBuilder(
                  builder: (context, setState) {
                    rebuildEditor = setState;
                    if (editDuringBuild) {
                      editDuringBuild = false;
                      h.type('v1');
                      duringBuild = h.coordinator.saveStatus.value;
                    }
                    return const SizedBox.shrink();
                  },
                ),
              ],
            ),
          ),
        );
        expect(find.text(SaveStatus.saved.name), findsOneWidget);

        editDuringBuild = true;
        rebuildEditor(() {});
        await tester.pump();

        expect(tester.takeException(), isNull);
        expect(duringBuild, SaveStatus.saved);
        expect(h.coordinator.saveStatus.value, SaveStatus.unsaved);

        await tester.pump();
        expect(find.text(SaveStatus.unsaved.name), findsOneWidget);
      } finally {
        // In the body, not a tear-down: the service's interval timer has to
        // be gone before the binding checks for pending timers.
        h.dispose();
      }
    });
  });

  group('a write the row refuses', () {
    test('stays unsaved, with no error status, no rung and no re-armed '
        'debounce (A6 review R115)', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.refuseUpdates = true;

        h.type('mine');
        async.elapse(_Harness.debounce);
        async.flushMicrotasks();

        expect(h.updates, hasLength(1));
        expect(h.coordinator.saveStatus.value, SaveStatus.unsaved);
        expect(h.coordinator.hasChanges.value, isTrue);

        // Past the whole retry ladder, short of the interval sweep: every
        // rung would land on the same tombstone, and the page's delete
        // handler owns the text from here.
        async.elapse(const Duration(seconds: 20));
        expect(h.updates, hasLength(1));
        expect(h.coordinator.saveStatus.value, SaveStatus.unsaved);

        h.dispose();
      });
    });

    test('is a text to keep elsewhere until one lands, and none once the '
        'saves are off', () {
      for (final saves in [true, false]) {
        fakeAsync((async) {
          final h = _Harness.existing()..coordinator.start();
          h
            ..refuseUpdates = true
            ..updateGate = Completer<void>()
            ..type('mine');
          async.elapse(_Harness.debounce);
          expect(h.coordinator.isRefused, isFalse);
          if (!saves) h.coordinator.disableSaves();
          h.updateGate!.complete();
          async.flushMicrotasks();
          expect(h.coordinator.isRefused, saves);

          h.refuseUpdates = false;
          unawaited(h.coordinator.forceSave());
          async.flushMicrotasks();
          expect(h.coordinator.isRefused, isFalse);
          h.dispose();
        });
      }
    });
  });

  group('the database of the note', () {
    test('gone and back: nothing is written or reads as saved while it is '
        'away, and what is held lands unasked, a turn after it is back', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.type('before');
        h.coordinator.loseStore();
        h.type('meanwhile');
        async.elapse(const Duration(minutes: 1));
        expect(h.updates, isEmpty);
        expect(h.coordinator.saveStatus.value, SaveStatus.error);

        h.coordinator.regainStore();
        expect(h.updates, isEmpty);
        async.flushMicrotasks();
        expect(h.updates.single.content, 'meanwhile');
        async.elapse(_Harness.debounce);
        expect(h.coordinator.saveStatus.value, SaveStatus.saved);

        h.type('after');
        async.elapse(_Harness.debounce);
        expect(h.updates.last.content, 'after');

        h.dispose();
      });
    });

    test('back with nothing held writes nothing, and one gone for good or a '
        'page closed on the way neither', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.coordinator
          ..regainStore()
          ..loseStore()
          ..regainStore();
        async.flushMicrotasks();
        expect(h.updates, isEmpty);
        expect(h.coordinator.saveStatus.value, SaveStatus.saved);

        h.coordinator.loseStore();
        h.type('v1');
        h.coordinator.regainStore();
        h.dispose();
        async.flushMicrotasks();
        expect(h.updates, isEmpty);
      });
    });
  });

  group('dispose', () {
    test('a pending save never reaches the bloc', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.type('v1');
        h.coordinator.dispose();
        async.elapse(_Harness.debounce * 10);

        expect(h.events, isEmpty);
      });
    });
  });

  /// The note renamed beside the page: what is announced of its row is told
  /// apart from the page's own writes, and what they hold is given up for it.
  group('adoptRename', () {
    test('is told from the page\'s own title and from a body write', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        expect(h.coordinator.adoptRename('Original'), isFalse);

        h.updateGate = Completer<void>();
        h.rename('Mine');
        async.elapse(_Harness.debounce);
        expect(h.updates.single.title, 'Mine');
        expect(h.coordinator.adoptRename('Mine'), isFalse);
        h.updateGate!.complete();
        async.flushMicrotasks();
        expect(h.coordinator.adoptRename('Mine'), isFalse);
        expect(h.coordinator.renames, 0);

        expect(h.coordinator.adoptRename('Listed'), isTrue);
        expect(h.coordinator.originalTitle, 'Listed');
        expect(h.coordinator.renames, 1);
        h.dispose();
      });
    });

    test('has the next body write carry no title, and one that is taken fall '
        'back to it', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.coordinator.adoptRename(h.title = 'Listed');
        async.elapse(_Harness.debounce);
        expect(h.updates, isEmpty);

        h.type('v1');
        async.elapse(_Harness.debounce);
        expect(h.updates.single.title, isNull);
        expect(h.updates.single.content, 'v1');

        h.taken.add('taken');
        h.rename('Taken');
        async.elapse(_Harness.debounce);
        expect(h.updates.last.title, 'Listed');
        h.dispose();
      });
    });

    test('drops the title of a write that waits for its lookup, and the write '
        'where that was all it held', () {
      for (final withBody in [true, false]) {
        fakeAsync((async) {
          final h = _Harness.existing()..coordinator.start();
          h.lookupGate = Completer<void>();
          h.rename('Mine');
          if (withBody) h.type('v1');
          async.elapse(_Harness.debounce);
          h.coordinator.adoptRename(h.title = 'Listed');
          h.lookupGate!.complete();
          async.elapse(_Harness.debounce);

          expect(
            [for (final write in h.updates) (write.title, write.content)],
            [if (withBody) (null, 'v1')],
          );
          h.dispose();
        });
      }
    });

    test('is written once more behind a title that was out as it came', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        final out = h.updateGate = Completer<void>();
        h.rename('Mine');
        async.elapse(_Harness.debounce);
        expect(h.coordinator.adoptRename(h.title = 'Listed'), isTrue);
        h.updateGate = null;
        expect(h.coordinator.adoptRename('Mine'), isFalse);
        out.complete();
        async.elapse(_Harness.debounce);
        expect(h.updates.map((write) => write.title), ['Mine', 'Listed']);
        h.dispose();
      });
    });

    test('a title that came by a merge is no rename later', () {
      final h = _Harness.existing();
      h.coordinator.rowMergedAs('Merged');
      expect(h.coordinator.adoptRename('Merged'), isFalse);
      expect(h.coordinator.adoptRename('Listed'), isTrue);
      h.dispose();
    });

    test('nor is one the row was read with under a typed one, which falls back '
        'to it where it is taken', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();
        h.coordinator.rowReadAs('Listed');
        expect(h.coordinator.adoptRename('Listed'), isFalse);
        expect(h.coordinator.renames, 0);

        h.taken.add('mine');
        h.rename('Mine');
        async.elapse(_Harness.debounce);
        expect(h.updates.single.title, 'Listed');
        expect(h.warnings, ['Mine']);
        h.dispose();
      });
    });

    test(
      'and the one the page opened with, typed again over it, is an edit',
      () {
        fakeAsync((async) {
          final h = _Harness.existing()..coordinator.start();
          final opened = h.title;
          h.rename('Mine');
          h.coordinator.rowReadAs('Listed');
          expect(h.coordinator.isSavedTitle('Listed'), isTrue);
          h.rename(opened);
          async.elapse(_Harness.debounce);
          expect(h.updates.single.title, opened);
          h.dispose();
        });
      },
    );

    /// The order the above relies on is the repository's: the change of a
    /// write is heard before the write is over, whoever else writes meanwhile.
    test('over the real repository, whichever write lands first', () async {
      final db = await openTestDatabase();
      final storage = NoteStorageService(
        repository: NoteRepository(database: db),
      );
      final pageBloc = OptimizedNoteBloc(storageService: storage);
      final listBloc = OptimizedNoteBloc(storageService: storage);
      for (final listFirst in [false, true]) {
        // One each: a title is refused where a sibling has it.
        final folder = await db.folderDao.createFolder(name: '$listFirst');
        final note = await storage.createNote(
          folderId: folder.id,
          title: 'Original',
          content: 'body',
        );
        var title = note.title;
        final coordinator = NoteSaveCoordinator(
          folderId: folder.id,
          noteId: note.id,
          originalTitle: title,
          title: () => title,
          content: () => 'body',
          titleExists: ({required title, excludeId}) async => false,
          dispatch: pageBloc.add,
          onDuplicateTitle: (_) {},
          autoSaveFactory: ({required onSave, required onChangeDetected}) =>
              AutoSaveService(
                onSave: onSave,
                onChangeDetected: onChangeDetected,
                debounceDelay: const Duration(milliseconds: 20),
              ),
        )..start();
        final heard = <String>[];
        final changes = storage.changes.listen((change) {
          if (change.type != NoteChangeType.updated) return;
          final row = change.note!.title;
          heard.add(row);
          if (coordinator.adoptRename(row)) title = row;
        });

        title = 'Mine alone ';
        coordinator.onContentChanged();
        await coordinator.forceSave();
        expect(heard, ['Mine alone ']);
        expect(coordinator.renames, 0);

        title = 'Mine';
        coordinator.onContentChanged();
        final rename = UpdateOptimizedNote(noteId: note.id, title: 'Listed');
        if (listFirst) listBloc.add(rename);
        final own = coordinator.forceSave();
        await pumpEventQueue(times: 1);
        if (!listFirst) listBloc.add(rename);
        await own;
        // Until the list's write has been heard and the page has nothing left
        // to write over it, however long that takes on this machine.
        for (var i = 0; i < 500; i++) {
          if (heard.contains('Listed') && coordinator.isWritten) break;
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }

        final row = await db.noteDao.getNoteById(note.id);
        expect(heard, containsAll(['Mine', 'Listed']));
        expect(row!.title, title, reason: 'heard $heard');
        if (!listFirst) expect(title, 'Listed');
        coordinator.dispose();
        await changes.cancel();
      }
      await pageBloc.close();
      await listBloc.close();
      await db.close();
    });
  });

  /// What deleting the note from the editor arms before it dispatches the
  /// delete: from that moment nothing this coordinator owns may write, or
  /// the write lands on a row that is already a tombstone — and an early
  /// create would put the note back outright.
  group('disableSaves', () {
    test('an armed debounce never fires', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.type('v1');
        h.coordinator.disableSaves();
        async.elapse(_Harness.debounce * 10);

        expect(h.events, isEmpty);
        h.dispose();
      });
    });

    test('the interval save stops too', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.type('v1');
        h.coordinator.disableSaves();
        async.elapse(_Harness.interval * 3);

        expect(h.events, isEmpty);
        h.dispose();
      });
    });

    test('later edits, forced saves and exits all dispatch nothing', () {
      fakeAsync((async) {
        final h = _Harness.existing()..coordinator.start();

        h.coordinator.disableSaves();
        h.type('v1');
        h.coordinator.markChanged();
        h.coordinator.saveOnLifecyclePause();
        unawaited(h.coordinator.forceSave());
        unawaited(h.coordinator.saveBeforeExit());
        async.elapse(_Harness.debounce * 10);
        async.flushMicrotasks();

        expect(h.events, isEmpty);
        expect(h.coordinator.hasChanges.value, isFalse);
        h.dispose();
      });
    });

    test('a brand-new note is not created on the way out', () {
      fakeAsync((async) {
        final h = _Harness()..coordinator.start();

        h.content = 'first paragraph';
        h.coordinator.disableSaves();
        h.coordinator.onContentChanged();
        unawaited(h.coordinator.saveBeforeExit());
        async.elapse(_Harness.debounce * 10);
        async.flushMicrotasks();

        expect(h.creates, isEmpty);
        expect(h.coordinator.effectiveNoteId, isNull);
        h.dispose();
      });
    });

    test('disabled from the start, a load, a create landing or a retarget '
        'tracks nothing and schedules nothing — a read-only page', () {
      fakeAsync((async) {
        final h = _Harness.existing();
        h.coordinator.disableSaves();
        h.coordinator.start();
        h.coordinator.contentLoaded();
        h.coordinator.retarget('note-2', title: 'Kept', content: 'v0');
        h.coordinator.noteCreated('note-3');
        h.coordinator.adoptStoredContent('v1');

        expect(async.periodicTimerCount, 0, reason: 'no interval armed');
        async.elapse(_Harness.interval * 3);
        expect(h.events, isEmpty);
        expect(h.coordinator.hasChanges.value, isFalse);
        h.dispose();
      });
    });

    test('a create already inside its title lookup is dropped', () {
      fakeAsync((async) {
        final h = _Harness()
          ..lookupGate = Completer<void>()
          ..coordinator.start();

        h.title = 'Squat day';
        h.coordinator.onContentChanged();
        async.flushMicrotasks();
        expect(h.lookups, hasLength(1), reason: 'the create is in flight');

        h.coordinator.disableSaves();
        h.lookupGate!.complete();
        async.flushMicrotasks();

        expect(h.creates, isEmpty);
        h.dispose();
      });
    });
  });
}

typedef _Lookup = ({String title, String? excludeId});

class _Harness {
  _Harness({String? noteId, String? originalTitle, this.title = ''}) {
    coordinator = NoteSaveCoordinator(
      folderId: 'folder-1',
      noteId: noteId,
      originalTitle: originalTitle,
      title: () => title,
      content: () => content,
      titleExists: ({required String title, String? excludeId}) async {
        lookups.add((title: title, excludeId: excludeId));
        final gate = lookupGate;
        if (gate != null) await gate.future;
        if (failLookups > 0) {
          failLookups--;
          throw StateError('lookup failed');
        }
        return taken.contains(title.trim().toLowerCase());
      },
      dispatch: _dispatch,
      onDuplicateTitle: warnings.add,
      beforeWrite: ({required bool leaving}) {
        leavingAsked.add(leaving);
        final custom = gate;
        if (custom != null) return custom(leaving);
        return mayWrite || leaving;
      },
      current: () => current,
      autoSaveFactory: ({required onSave, required onChangeDetected}) =>
          autoSave = AutoSaveService(
            onSave: onSave,
            onChangeDetected: onChangeDetected,
            debounceDelay: debounce,
            saveInterval: interval,
          ),
    );
  }

  /// The service the factory built, so a test can read what reached it.
  late final AutoSaveService autoSave;

  /// What the page answers when a write asks for its metadata.
  NoteMetadata? current;

  /// A note that already exists, opened with a stored title.
  factory _Harness.existing({String? originalTitle = 'Original'}) => _Harness(
    noteId: 'note-1',
    originalTitle: originalTitle,
    title: originalTitle ?? '',
  )..content = 'v0';

  static const Duration debounce = Duration(milliseconds: 100);
  static const Duration interval = Duration(seconds: 30);

  late final NoteSaveCoordinator coordinator;

  /// Titles already used by a sibling note, lower-cased.
  final Set<String> taken = <String>{};

  /// When set, every `titleExists` lookup suspends on this completer, so a
  /// test can hold a create inside its round trip and drive what happens
  /// while it is parked there.
  Completer<void>? lookupGate;

  /// How many of the next `titleExists` lookups throw.
  int failLookups = 0;

  final List<OptimizedNoteEvent> events = <OptimizedNoteEvent>[];
  final List<_Lookup> lookups = <_Lookup>[];
  final List<String> warnings = <String>[];

  String title;
  String content = '';

  /// The page's gate: false holds every write but an exit's or a pause's
  /// own flush, as while a failed conflict copy waits to be filed.
  bool mayWrite = true;

  /// When set, answers the gate instead of [mayWrite] — a test that has to
  /// park a write at the gate returns a future from it.
  FutureOr<bool> Function(bool leaving)? gate;

  /// The `leaving` flag of every gate call, in order.
  final List<bool> leavingAsked = <bool>[];

  /// When set, every update's completer waits for it: the write stays in
  /// flight at the bloc until the test releases it.
  Completer<void>? updateGate;

  /// When set, every update is answered with the bloc's own refusal: the row
  /// is a tombstone a delete merged from another device (record §3.9, M2).
  bool refuseUpdates = false;

  /// Whether every update fails, as on a full disk.
  bool failUpdates = false;

  /// When set, a create is answered as the bloc answers one — the page
  /// adopts the id, then the completer — once this completes; with an error,
  /// the create failed. Left null, a create is never answered.
  Completer<void>? createGate;

  List<CreateOptimizedNote> get creates =>
      events.whereType<CreateOptimizedNote>().toList();

  List<UpdateOptimizedNote> get updates =>
      events.whereType<UpdateOptimizedNote>().toList();

  /// The bloc's stand-in: records the event and completes the update's
  /// completer, which is what unblocks the auto-save write.
  void _dispatch(OptimizedNoteEvent event) {
    events.add(event);
    if (event is CreateOptimizedNote) {
      createGate?.future.then(
        (_) {
          coordinator.noteCreated('new-id');
          event.completer?.complete();
        },
        onError: (Object e) {
          event.completer?.completeError(e, StackTrace.current);
        },
      );
      return;
    }
    if (event is! UpdateOptimizedNote) return;
    void answer() {
      if (refuseUpdates) {
        event.completer?.completeError(
          NoteWriteRefusedException(event.noteId),
          StackTrace.current,
        );
      } else if (failUpdates) {
        event.completer?.completeError(
          StateError('disk full'),
          StackTrace.current,
        );
      } else {
        event.completer?.complete();
      }
    }

    final held = updateGate;
    if (held == null) {
      answer();
    } else {
      held.future.then((_) => answer());
    }
  }

  void type(String next) {
    content = next;
    coordinator.onContentChanged();
  }

  void rename(String next) {
    title = next;
    coordinator.onContentChanged();
  }

  void dispose() => coordinator.dispose();
}
