import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_constants.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/auto_save_service.dart';
import 'package:anta/services/sync/open_note_registry.dart';

import 'support/seated_editor_harness.dart';

/// On the phone, the notice of a text that became a new note behind its page,
/// over whatever is in front by then; what a page tries again as the app hides,
/// after which a phone may end it; and a note open twice.
///
/// A file of its own: re_editor works out its platform once a process, and
/// `mac_editor_seated_test.dart` needs the other answer.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeatedEditorHarness app;

  setUpAll(() async => app = await SeatedEditorHarness.open());
  tearDownAll(() => app.close());
  setUp(() => app.begin(notes: {'a': 'alpha', 'b': 'beta'}));

  final l10n = AppLocalizationsEn();
  const settle = SeatedEditorHarness.settle;

  /// Leaves the note with its write failing, under what [over] shows, and has
  /// the text become a note of its own there.
  void testNoticeOver(
    String name, {
    required Future<void> Function(WidgetTester tester) over,
  }) => testWidgets('is seen over $name', (tester) async {
    try {
      await app.pumpPhone(tester);
      final editor = await app.openNote(tester, id: 'a');
      await editor.type(tester, ' typed');
      app.shelf.failsUpdates = true;
      AppNavigator.navigatorKey.currentState!.removeRoute(
        ModalRoute.of(editor.page)!,
      );
      await settle(tester);
      expect(editor.isMounted, isFalse);
      await over(tester);
      app.shelf
        ..put('a', 'theirs')
        ..failsUpdates = false;
      await tester.pump(const Duration(seconds: 2));
      await settle(tester);
      expect(app.shelf.createdBodies, ['alpha typed']);
      expect(find.text(l10n.noteTextKeptAsNew), findsOneWidget);
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  testNoticeOver('the list', over: (_) async {});

  testNoticeOver(
    'another editor',
    over: (tester) => app.openNote(tester, id: 'b'),
  );

  testNoticeOver(
    'a page whose Scaffold keeps its size, as the calendar and the charts',
    over: (tester) async {
      unawaited(
        AppNavigator.navigatorKey.currentState!.pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => const Scaffold(
              resizeToAvoidBottomInset: false,
              body: Text('calendar'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    },
  );

  Future<void> hide(WidgetTester tester) async {
    for (final state in const [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await settle(tester);
  }

  Future<void> comeBack(WidgetTester tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    app.windowComesBack(tester);
    await settle(tester);
  }

  testWidgets('a text stored by another page of the note above is written over '
      'by none typed below it, where it could not be read on the way '
      'back', (tester) async {
    try {
      await app.pumpPhone(tester);
      final below = await app.openNote(tester, id: 'a');
      final above = await app.openNote(
        tester,
        id: 'a',
        from: find.byType(OptimizedNoteEditorPage),
      );
      await above.type(tester, ' above');
      app.shelf.failsReads = true;
      unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
      await SeatedEditorHarness.settleUntil(tester, () => !above.isMounted);
      await settle(tester);
      expect(app.shelf.bodyOf('a'), 'alpha above');
      expect(below.text, 'alpha');

      await below.type(tester, ' below');
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'alpha above');
      app.shelf.failsReads = false;
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'alpha below');
      expect(app.shelf.createdBodies, ['alpha above']);
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  group('a note open twice, whose page above stored a text and has gone before '
      'the one below has read it:', () {
    /// The page below, and what lets its read on the way back answer, which is
    /// held back. [unstored] is typed below and fails to be stored as the page
    /// above comes; [named] is given below before that one gives [title].
    Future<(Editor, Future<void> Function())> uncovered(
      WidgetTester tester, {
      String? unstored,
      String? named,
      String? title,
    }) async {
      await app.pumpPhone(tester);
      final below = await app.openNote(tester, id: 'a');
      if (named != null) {
        await below.rename(tester, named);
        await SeatedEditorHarness.outlastAutoSave(tester);
      }
      if (unstored != null) await below.type(tester, unstored);
      app.shelf.failsUpdates = unstored != null;
      final above = await app.openNote(
        tester,
        id: 'a',
        from: find.byType(OptimizedNoteEditorPage),
      );
      app.shelf.failsUpdates = false;
      if (named != null) expect(above.title, named);
      if (title != null) await above.rename(tester, title);
      await above.type(tester, ' above');
      final gate = app.shelf.heldReads = Completer<void>();
      unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
      await SeatedEditorHarness.settleUntil(tester, () => !above.isMounted);
      expect(app.shelf.bodyOf('a'), 'alpha above');
      return (
        below,
        () async {
          app.shelf.heldReads = null;
          gate.complete();
          await settle(tester);
        },
      );
    }

    final notices = [
      l10n.noteTextKeptAsNew,
      l10n.syncNoteConflictCopyFiled,
      l10n.syncNoteUpdatedElsewhere,
      l10n.syncNoteDeletedElsewhere,
    ];
    void expectSaid(String? notice) {
      for (final text in notices) {
        expect(
          find.text(text),
          text == notice ? findsOneWidget : findsNothing,
          reason: text,
        );
      }
    }

    void testUncovered(
      String name,
      Future<void> Function(WidgetTester tester) body,
    ) => testWidgets(name, (tester) async {
      try {
        await body(tester);
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    testUncovered('it stands beside what is typed below meanwhile', (
      tester,
    ) async {
      final (below, answer) = await uncovered(tester);
      await below.type(tester, ' below');
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'alpha above');

      await answer();
      expect(app.shelf.createdBodies, ['alpha above']);
      expectSaid(l10n.noteTextKeptAsNew);
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'alpha below');
      expect(below.text, 'alpha below');
      expect(app.shelf.created, hasLength(1));
    });

    testUncovered('it is shown in silence, though a word was typed below '
        'meanwhile and taken back', (tester) async {
      final (below, answer) = await uncovered(tester);
      await below.type(tester, ' below');
      await below.undo(tester);
      await SeatedEditorHarness.outlastAutoSave(tester);

      await answer();
      expect(below.text, 'alpha above');
      expectSaid(null);
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'alpha above');
      expect(app.shelf.created, isEmpty);
    });

    testUncovered('it is shown in silence under a title given below '
        'meanwhile', (tester) async {
      final (below, answer) = await uncovered(tester);
      await below.rename(tester, 'Below');
      await answer();
      expect(below.text, 'alpha above');
      expectSaid(null);
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'alpha above');
      expect(app.shelf.titleOf('a'), 'Below');
      expect(app.shelf.created, isEmpty);
    });

    for (final (what, named, title) in const [
      ('a title given above', null, 'Above'),
      ('the one of before, given back above', 'Below', 'Title of a'),
    ]) {
      testUncovered('$what is shown below as well, though a word was typed '
          'there first', (tester) async {
        final (below, answer) = await uncovered(
          tester,
          named: named,
          title: title,
        );
        await below.type(tester, ' below');
        await answer();
        expect(below.title, title);
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.titleOf('a'), title);
        expect(app.shelf.bodyOf('a'), 'alpha below');
      });
    }

    for (final isInOrder in const [true, false]) {
      testUncovered('what a second one stored is written on in, the read of '
          'before it answered ${isInOrder ? 'first' : 'last'}', (tester) async {
        await app.pumpPhone(tester);
        final below = await app.openNote(tester, id: 'a');
        final reads = <Completer<void>>[];
        for (final text in const [' one', ' two']) {
          final above = await app.openNote(
            tester,
            id: 'a',
            from: find.byType(OptimizedNoteEditorPage),
          );
          await above.type(tester, text);
          reads.add(app.shelf.heldReads = Completer<void>());
          unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
          await SeatedEditorHarness.settleUntil(tester, () => !above.isMounted);
          app.shelf.heldReads = null;
        }
        expect(app.shelf.bodyOf('a'), 'alpha one two');

        for (final read in isInOrder ? reads : reads.reversed) {
          read.complete();
          await settle(tester);
          if (read == reads.first) await below.type(tester, ' below');
          await SeatedEditorHarness.outlastAutoSave(tester);
        }
        expect(below.text, 'alpha one two below');
        expect(app.shelf.bodyOf('a'), 'alpha one two below');
        expect(app.shelf.created, isEmpty);
      });
    }

    testUncovered('what a second one stored stands beside what is typed '
        'below, though the row was looked at before it came', (tester) async {
      Future<void> above(String text, {Completer<void>? held}) async {
        final page = await app.openNote(
          tester,
          id: 'a',
          from: find.byType(OptimizedNoteEditorPage),
        );
        await page.type(tester, text);
        app.shelf.heldReads = held;
        unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
        await SeatedEditorHarness.settleUntil(tester, () => !page.isMounted);
      }

      await app.pumpPhone(tester);
      final below = await app.openNote(tester, id: 'a');
      final look = Completer<void>();
      final overtaken = Completer<void>();
      await above(' one', held: overtaken);
      await below.type(tester, ' below');
      // The read is no longer the page's text, so the row is looked at.
      app.shelf.heldReads = look;
      overtaken.complete();
      await settle(tester);
      app.shelf.heldReads = null;
      final second = Completer<void>();
      await above(' two', held: second);
      expect(app.shelf.bodyOf('a'), 'alpha one two');

      look.complete();
      await settle(tester);
      await SeatedEditorHarness.outlastAutoSave(tester);
      app.shelf.heldReads = null;
      second.complete();
      await settle(tester);
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.createdBodies, ['alpha one two']);
      expect(app.shelf.bodyOf('a'), 'alpha below');
      expect(below.text, 'alpha below');
    });

    for (final isNamed in const [false, true]) {
      testUncovered('a merge that brings back what the one below had loaded, '
          'stored before that has read it, is '
          '${isNamed ? 'shown there under a title given meanwhile' : 'filed '
                    'where what is typed there goes over it'}', (tester) async {
        final (below, answer) = await uncovered(tester);
        final tell = app.mergeUntold(tester, 'a', 'alpha');
        await answer();
        expect(below.text, 'alpha above');
        if (isNamed) {
          await below.rename(tester, 'Mine');
        } else {
          await below.type(tester, ' below');
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'alpha above below');
        }
        await tell();
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(below.text, isNamed ? 'alpha' : 'alpha above below');
        expect(app.shelf.bodyOf('a'), below.text);
        expect(app.shelf.createdBodies, [if (!isNamed) 'alpha']);
      });
    }

    testUncovered('it stands beside a text of the one below that could not be '
        'stored before', (tester) async {
      final (below, answer) = await uncovered(tester, unstored: ' below');
      await answer();
      expect(app.shelf.createdBodies, ['alpha above']);
      expect(below.text, 'alpha below');
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'alpha below');
      expect(app.shelf.created, hasLength(1));
    });

    testUncovered('the one below leaves a merge to file it, which goes over it '
        'in that moment', (tester) async {
      final (below, answer) = await uncovered(tester);
      await below.type(tester, ' below');
      expect(OpenNoteRegistry.claimsConflictFiling('a'), isFalse);
      app.shelf.merge('a', 'theirs');
      await answer();
      expect(app.shelf.createdBodies, ['theirs']);
      expectSaid(l10n.syncNoteConflictCopyFiled);
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'alpha below');
      expect(app.shelf.created, hasLength(1));

      await below.type(tester, ' again');
      expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
    });
  });

  group('a page above has gone before the note below has been read again:', () {
    /// Opens a page over the note, and lets it go again with the note's read
    /// held back until what this answers is called. [meanwhile] runs beneath
    /// that page.
    Future<Future<void> Function()> coverAndUncover(
      WidgetTester tester, {
      void Function()? meanwhile,
    }) async {
      final navigator = AppNavigator.navigatorKey.currentState!;
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const Scaffold()),
        ),
      );
      await tester.pumpAndSettle();
      await settle(tester);
      meanwhile?.call();
      final gate = app.shelf.heldReads = Completer<void>();
      navigator.pop();
      // A write that waits for this read turns its circle for as long.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await settle(tester);
      return () async {
        app.shelf.heldReads = null;
        gate.complete();
        await settle(tester);
      };
    }

    Future<Editor> openClaimed(WidgetTester tester) async {
      await app.pumpPhone(tester);
      final editor = await app.openNote(tester, id: 'a');
      await editor.type(tester, ' typed');
      expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
      return editor;
    }

    testWidgets('one that holds what it held keeps its caret and what can be '
        'redone, whatever its lines end in', (tester) async {
      try {
        app.shelf.put('a', 'one\r\ntwo\r\nthree');
        await app.pumpPhone(tester);
        final editor = await app.openNote(tester, id: 'a');
        await editor.type(tester, ' typed');
        await editor.undo(tester);
        await editor.moveCaret(tester, 2, line: 1);
        await (await coverAndUncover(tester))();
        expect((editor.caretLine, editor.caret), (1, 2));
        await editor.redo(tester);
        expect(editor.text, 'one\ntwo\nthree typed');
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    testWidgets('a merge it had claimed before is its to file still', (
      tester,
    ) async {
      try {
        final editor = await openClaimed(tester);
        final answer = await coverAndUncover(tester);
        await editor.type(tester, ' more');
        await answer();
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.bodyOf('a'), 'alpha typed more');

        app.shelf.merge('a', 'theirs');
        await settle(tester);
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.bodyOf('a'), 'alpha typed more');
        expect(app.shelf.createdBodies, ['theirs']);
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    for (final isClaimed in const [true, false]) {
      testWidgets('a merge it had ${isClaimed ? '' : 'not '}claimed, stored by '
          'then and told of later, is filed once and named another device\'s', (
        tester,
      ) async {
        try {
          final Editor editor;
          if (isClaimed) {
            editor = await openClaimed(tester);
            app.shelf.failsUpdates = true;
          } else {
            await app.pumpPhone(tester);
            editor = await app.openNote(tester, id: 'a');
          }
          late Future<void> Function() tell;
          final answer = await coverAndUncover(
            tester,
            meanwhile: () => tell = app.mergeUntold(tester, 'a', 'theirs'),
          );
          app.shelf.failsUpdates = false;
          await editor.type(tester, ' more');
          await answer();
          expect(app.shelf.createdBodies, ['theirs']);
          expect(find.text(l10n.syncNoteConflictCopyFiled), findsOneWidget);
          expect(find.text(l10n.noteTextKeptAsNew), findsNothing);
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(editor.text, 'alpha${isClaimed ? ' typed' : ''} more');
          expect(app.shelf.bodyOf('a'), editor.text);

          await tell();
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), editor.text);
          expect(app.shelf.created, hasLength(1));
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });
    }

    for (final isUndone in const [true, false]) {
      testWidgets(
        'a merge it had claimed, stored by then and told of later, is '
        'filed beside the text of a page that has '
        '${isUndone ? 'taken back what it had typed' : 'heard by then that '
                  'its own is stored'}',
        (tester) async {
          try {
            await app.pumpPhone(tester);
            final editor = await app.openNote(tester, id: 'a');
            await editor.type(tester, ' typed');
            final stored = app.shelf.answerGate = Completer<void>();
            if (!isUndone) {
              await tester.pump(const Duration(seconds: 6));
              await settle(tester);
              expect(app.shelf.bodyOf('a'), 'alpha typed');
            }
            expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
            if (isUndone) await editor.undo(tester);
            late Future<void> Function() tell;
            final answer = await coverAndUncover(
              tester,
              meanwhile: () {
                tell = app.mergeUntold(tester, 'a', 'theirs');
                app.shelf.answerGate = null;
                stored.complete();
              },
            );
            await answer();
            await tell();
            await SeatedEditorHarness.outlastAutoSave(tester);
            expect(editor.text, isUndone ? 'alpha' : 'alpha typed');
            expect(app.shelf.bodyOf('a'), editor.text);
            expect(app.shelf.createdBodies, ['theirs']);
          } finally {
            await SeatedEditorHarness.unmount(tester);
          }
        },
      );
    }

    testWidgets('a merge stored by then and told of later is filed once, '
        'though that fails at first', (tester) async {
      try {
        await app.pumpPhone(tester);
        final editor = await app.openNote(tester, id: 'a');
        late Future<void> Function() tell;
        final answer = await coverAndUncover(
          tester,
          meanwhile: () => tell = app.mergeUntold(tester, 'a', 'theirs'),
        );
        await editor.type(tester, ' more');
        app.shelf.failsCreates = true;
        await answer();
        await SeatedEditorHarness.outlastAutoSave(tester);
        await tell();
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.bodyOf('a'), 'theirs');
        app.shelf.failsCreates = false;
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.createdBodies, ['theirs']);
        expect(app.shelf.bodyOf('a'), 'alpha more');
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    for (final isOpening in const [true, false]) {
      testWidgets('a merged text read before the app is told of it, by a page '
          '${isOpening ? 'that opens' : 'uncovered'}, has no copy beside what '
          'is written on in it', (tester) async {
        try {
          await app.pumpPhone(tester);
          final Future<void> Function() tell;
          final Editor editor;
          if (isOpening) {
            tell = app.mergeUntold(tester, 'a', 'theirs');
            editor = await app.openNote(tester, id: 'a');
          } else {
            editor = await app.openNote(tester, id: 'a');
            late Future<void> Function() untold;
            final answer = await coverAndUncover(
              tester,
              meanwhile: () => untold = app.mergeUntold(tester, 'a', 'theirs'),
            );
            await answer();
            tell = untold;
          }
          expect(editor.text, 'theirs');
          await editor.type(tester, ' typed');
          await SeatedEditorHarness.outlastAutoSave(tester);
          await tell();
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(app.shelf.bodyOf('a'), 'theirs typed');
          expect(app.shelf.created, isEmpty);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });
    }

    for (final isOpening in const [true, false]) {
      for (final leaves in const [true, false]) {
        testWidgets('what is written on in a merged text, read before the app '
            'is told of it by a page ${isOpening ? 'that opens' : 'uncovered'}, '
            'is stored ${leaves ? 'by Back, which goes' : 'as the app hides'}, '
            'told of or not', (tester) async {
          try {
            await app.pumpPhone(tester);
            late Future<void> Function() tell;
            final Editor editor;
            if (isOpening) {
              tell = app.mergeUntold(tester, 'a', 'theirs');
              editor = await app.openNote(tester, id: 'a');
            } else {
              editor = await app.openNote(tester, id: 'a');
              final answer = await coverAndUncover(
                tester,
                meanwhile: () => tell = app.mergeUntold(tester, 'a', 'theirs'),
              );
              await answer();
            }
            await editor.type(tester, ' typed');
            if (leaves) {
              unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
              await SeatedEditorHarness.settleUntil(
                tester,
                () => !editor.isMounted,
              );
            } else {
              await hide(tester);
            }
            expect(app.shelf.bodyOf('a'), 'theirs typed');

            await tell();
            if (!leaves) await comeBack(tester);
            await SeatedEditorHarness.outlastAutoSave(tester);
            expect(app.shelf.bodyOf('a'), 'theirs typed');
            expect(app.shelf.created, isEmpty);
          } finally {
            await SeatedEditorHarness.unmount(tester);
          }
        });
      }
    }

    testWidgets('a merge that its text went over, and that is told of as it '
        'comes back, is filed, whatever came into the note since', (
      tester,
    ) async {
      try {
        await app.pumpPhone(tester);
        final below = await app.openNote(tester, id: 'a');
        await below.type(tester, ' typed');
        final write = app.shelf.updateGate = Completer<void>();
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        final tell = app.mergeUntold(tester, 'a', 'theirs');
        app.shelf.updateGate = null;
        write.complete();
        await settle(tester);
        expect(app.shelf.bodyOf('a'), 'alpha typed');

        // The note is read for it, and that takes until a page above has
        // written the note on and gone.
        final read = app.shelf.heldReads = Completer<void>();
        await tell();
        app.shelf.heldReads = null;
        final above = await app.openNote(
          tester,
          id: 'a',
          from: find.byType(OptimizedNoteEditorPage),
        );
        await above.type(tester, ' above');
        unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
        await SeatedEditorHarness.settleUntil(tester, () => !above.isMounted);
        await settle(tester);
        expect(below.text, 'alpha typed above');
        expect(app.shelf.created, isEmpty);

        read.complete();
        await settle(tester);
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.createdBodies, ['theirs']);
        expect(app.shelf.bodyOf('a'), 'alpha typed above');
        expect(below.text, 'alpha typed above');
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    testWidgets('a merge that comes under a text still on its way as the page '
        'goes is filed, though it brings back what that had loaded, and another '
        'was still to be told of', (tester) async {
      try {
        await app.pumpPhone(tester);
        final editor = await app.openNote(tester, id: 'a');
        final tell = app.mergeUntold(tester, 'a', 'theirs');
        await editor.type(tester, ' one');
        await SeatedEditorHarness.outlastAutoSave(tester);
        final write = app.shelf.updateGate = Completer<void>();
        await editor.type(tester, ' two');
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        AppNavigator.navigatorKey.currentState!.removeRoute(
          ModalRoute.of(editor.page)!,
        );
        await settle(tester);
        await tell();
        app.shelf.merge('a', 'alpha');
        await settle(tester);

        app.shelf.updateGate = null;
        write.complete();
        await settle(tester);
        expect(app.shelf.bodyOf('a'), 'alpha one two');
        expect(app.shelf.createdBodies, ['theirs', 'alpha']);
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    testWidgets('one that another device deleted, of which the app is told '
        'later, has what was typed into it kept as a new note, once', (
      tester,
    ) async {
      try {
        await app.pumpPhone(tester);
        final editor = await app.openNote(tester, id: 'a');
        final told = Completer<void>();
        final answer = await coverAndUncover(
          tester,
          meanwhile: () {
            app.shelf.buryUnannounced('a');
            unawaited(
              OpenNoteRegistry.whileAnnouncing(() async {
                await told.future;
                app.shelf.announceBuried('a');
              }, notes: {'a'}),
            );
          },
        );
        await editor.type(tester, ' typed');
        await answer();
        expect(app.shelf.createdBodies, ['alpha typed']);

        told.complete();
        await settle(tester);
        await editor.type(tester, ' on');
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.createdBodies, ['alpha typed on']);
        expect(editor.isMounted, isTrue);
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    testWidgets('a merge it had claimed before is still to come, where the '
        'page goes', (tester) async {
      try {
        final editor = await openClaimed(tester);
        final answer = await coverAndUncover(tester);
        AppNavigator.navigatorKey.currentState!.removeRoute(
          ModalRoute.of(editor.page)!,
        );
        await settle(tester);
        await answer();
        expect(editor.isMounted, isFalse);
        expect(app.shelf.bodyOf('a'), 'alpha typed');

        app.shelf.merge('a', 'theirs');
        await settle(tester);
        expect(app.shelf.bodyOf('a'), 'theirs');
        expect(app.shelf.createdBodies, ['alpha typed']);
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    testWidgets('what was typed into it is a new note where that one was '
        'deleted on this phone before it could be read', (tester) async {
      try {
        await app.pumpPhone(tester);
        final editor = await app.openNote(tester, id: 'a');
        app.shelf.failsReads = true;
        await (await coverAndUncover(tester))();
        await editor.type(tester, ' typed');
        await app.shelf.deleteNote('a');
        app.shelf.failsReads = false;
        for (var i = 0; i < 40 && app.shelf.created.isEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 250));
          await settle(tester, rounds: 1);
        }
        await settle(tester);
        expect(app.shelf.createdBodies, ['alpha typed']);
        expect(find.text(l10n.noteTextKeptAsNew), findsOneWidget);
        expect(find.text(l10n.syncNoteDeletedElsewhere), findsNothing);
        expect(editor.saveStatus, SaveStatus.saved);
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    testWidgets('one deleted on this phone meanwhile stays on the screen, and '
        'what is typed into it then is a new note', (tester) async {
      try {
        await app.pumpPhone(tester);
        final load = app.shelf.heldReads = Completer<void>();
        final editor = await app.openNote(tester, id: 'a', loaded: false);
        await tester.pump(const Duration(milliseconds: 500));
        final answer = await coverAndUncover(tester);
        await app.shelf.deleteNote('a');
        load.complete();
        await answer();
        expect(editor.isMounted, isTrue);
        expect(editor.text, 'alpha');
        expect(find.text(l10n.syncNoteDeletedElsewhere), findsNothing);

        await editor.type(tester, ' typed');
        await hide(tester);
        expect(app.shelf.createdBodies, ['alpha typed']);
        await comeBack(tester);
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });
  });

  for (final (isNamed, hasWritten) in const [
    (false, false),
    (false, true),
    (true, false),
    (true, true),
  ]) {
    testWidgets('a merge that a page of the note above wrote over, and that is '
        'told of once that has gone, is filed once${isNamed ? ', with a title '
                  'still to be written below' : ''}'
        '${hasWritten ? ', where the one below had written before' : ''}', (
      tester,
    ) async {
      try {
        await app.pumpPhone(tester);
        final below = await app.openNote(tester, id: 'a');
        final before = hasWritten ? 'alpha below' : 'alpha';
        if (hasWritten) {
          await below.type(tester, ' below');
          await SeatedEditorHarness.outlastAutoSave(tester);
        }
        final above = await app.openNote(
          tester,
          id: 'a',
          from: find.byType(OptimizedNoteEditorPage),
        );
        await above.type(tester, ' above');
        final gate = app.shelf.updateGate = Completer<void>();
        unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
        await settle(tester);
        final tell = app.mergeUntold(tester, 'a', 'theirs');
        app.shelf.updateGate = null;
        gate.complete();
        await SeatedEditorHarness.settleUntil(tester, () => !above.isMounted);
        await settle(tester);
        expect(app.shelf.bodyOf('a'), '$before above');
        expect(below.text, '$before above');

        if (isNamed) await below.rename(tester, 'Mine');
        await tell();
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.createdBodies, ['theirs']);
        expect(app.shelf.bodyOf('a'), '$before above');
        expect(app.shelf.titleOf('a'), isNamed ? 'Mine' : 'Title of a');
        expect(below.text, '$before above');
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });
  }

  testWidgets('a text that its note refuses as the page goes, for another '
      'device has deleted that, is kept though the app hides before the page '
      'has gone, once', (tester) async {
    try {
      await app.pumpPhone(tester);
      final editor = await app.openNote(tester, id: 'a');
      await editor.type(tester, ' typed');
      app.shelf.buryUnannounced('a');
      unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
      await settle(tester);
      expect(editor.isMounted, isTrue);
      expect(app.shelf.created, isEmpty);

      await hide(tester);
      expect(app.shelf.createdBodies, ['alpha typed']);
      await comeBack(tester);
      await tester.pumpAndSettle();
      await SeatedEditorHarness.settleUntil(tester, () => !editor.isMounted);
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.createdBodies, ['alpha typed']);
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  testWidgets('a merge told of while the note cannot be read, with a title '
      'still to be written, is filed and not shown in the place of the '
      'text', (tester) async {
    try {
      await app.pumpPhone(tester);
      final editor = await app.openNote(tester, id: 'a');
      await editor.rename(tester, 'Mine');
      app.shelf.failsReads = true;
      app.shelf.merge('a', 'theirs');
      await settle(tester);
      expect(app.shelf.createdBodies, ['theirs']);
      expect(editor.text, 'alpha');
      app.shelf.failsReads = false;
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  for (final (isNamed, isLater) in const [
    (false, false),
    (false, true),
    (true, false),
    (true, true),
  ]) {
    testWidgets('a merge that the page\'s text went over is '
        'filed${isNamed ? ' with a title still to be written' : ''}'
        '${isLater ? ', though a later one is in the note by then' : ''}', (
      tester,
    ) async {
      try {
        await app.pumpPhone(tester);
        final editor = await app.openNote(tester, id: 'a');
        await editor.type(tester, ' typed');
        final write = app.shelf.updateGate = Completer<void>();
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        final tell = app.mergeUntold(tester, 'a', 'theirs');
        app.shelf.updateGate = null;
        write.complete();
        await settle(tester);
        expect(app.shelf.bodyOf('a'), 'alpha typed');

        if (isNamed) await editor.rename(tester, 'Mine');
        final read = app.shelf.loadGate = Completer<void>();
        await tell();
        if (isLater) app.shelf.merge('a', 'theirs, later');
        app.shelf.loadGate = null;
        read.complete();
        await settle(tester);
        expect(app.shelf.createdBodies, ['theirs']);
        expect(editor.text, isLater ? 'theirs, later' : 'alpha typed');
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.bodyOf('a'), editor.text);
        expect(app.shelf.titleOf('a'), isNamed ? 'Mine' : 'Title of a');
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });
  }

  testWidgets('a merge that an earlier text of the page above went over is '
      'filed once that has gone, though its last one became a note of its '
      'own', (tester) async {
    try {
      await app.pumpPhone(tester);
      final below = await app.openNote(tester, id: 'a');
      final above = await app.openNote(
        tester,
        id: 'a',
        from: find.byType(OptimizedNoteEditorPage),
      );
      await above.type(tester, ' one');
      final write = app.shelf.updateGate = Completer<void>();
      await tester.pump(const Duration(seconds: 6));
      await settle(tester);
      final tell = app.mergeUntold(tester, 'a', 'theirs');
      app.shelf.updateGate = null;
      write.complete();
      await settle(tester);
      expect(app.shelf.bodyOf('a'), 'alpha one');

      await above.type(tester, ' two');
      AppNavigator.navigatorKey.currentState!.removeRoute(
        ModalRoute.of(above.page)!,
      );
      await settle(tester);
      expect(app.shelf.createdBodies, ['alpha one two']);

      await tell();
      expect(app.shelf.createdBodies, ['alpha one two', 'theirs']);
      expect(app.shelf.bodyOf('a'), 'alpha one');
      expect(below.isMounted, isTrue);
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  for (final (leaves, isImported) in const [
    (false, false),
    (true, false),
    (false, true),
    (true, true),
  ]) {
    testWidgets('a merge that changed the title alone, stored while a text of '
        'the page\'s was on its way, has no copy of the text before that'
        '${leaves ? ', nor behind the page' : ''}'
        '${isImported ? ', whatever its lines end in' : ''}', (tester) async {
      final before = isImported ? 'one\r\nalpha' : 'alpha';
      try {
        app.shelf.put('a', before, title: 'Title of a');
        await app.pumpPhone(tester);
        final editor = await app.openNote(tester, id: 'a');
        await editor.type(tester, ' typed');
        final write = app.shelf.updateGate = Completer<void>();
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        final tell = app.mergeUntold(tester, 'a', before, title: 'Theirs');
        app.shelf.updateGate = null;
        write.complete();
        await settle(tester);
        final read = app.shelf.loadGate = leaves ? Completer<void>() : null;
        await tell();
        if (leaves) {
          AppNavigator.navigatorKey.currentState!.removeRoute(
            ModalRoute.of(editor.page)!,
          );
          await settle(tester);
          app.shelf.loadGate = null;
          read!.complete();
        }
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.bodyOf('a'), endsWith('alpha typed'));
        expect(app.shelf.titleOf('a'), 'Theirs');
        expect(app.shelf.created, isEmpty);
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });
  }

  for (final (isToldFirst, hides) in const [
    (true, false),
    (false, false),
    (false, true),
  ]) {
    testWidgets(
      'a text that is in the note, which the page has yet to hear, is '
      'written once more where a merge of the title alone goes over it, told '
      'of ${isToldFirst ? 'before' : 'after'} that'
      '${hides ? ', and as the app hides in between' : ''}',
      (tester) async {
        try {
          await app.pumpPhone(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final stored = app.shelf.answerGate = Completer<void>();
          await tester.pump(const Duration(seconds: 6));
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
          final tell = app.mergeUntold(tester, 'a', 'alpha', title: 'Theirs');
          app.shelf.answerGate = null;
          if (isToldFirst) await tell();
          stored.complete();
          await settle(tester);
          if (hides) {
            await hide(tester);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
          }
          if (!isToldFirst) await tell();
          if (hides) await comeBack(tester);
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(editor.text, 'alpha typed');
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(app.shelf.titleOf('a'), 'Theirs');
          expect(app.shelf.created, isEmpty);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      },
    );
  }

  for (final isSent in const [true, false]) {
    testWidgets('a text in the note that its page '
        '${isSent ? 'went before hearing of' : 'left to be written'} is no '
        'page\'s to claim that was opened before it landed, and is kept beside '
        'once that is heard', (tester) async {
      try {
        await app.pumpPhone(tester);
        final gone = await app.openNote(tester, id: 'a');
        await gone.type(tester, ' one');
        final write = app.shelf.updateGate = Completer<void>();
        if (isSent) await tester.pump(const Duration(seconds: 6));
        AppNavigator.navigatorKey.currentState!.removeRoute(
          ModalRoute.of(gone.page)!,
        );
        await settle(tester);
        final editor = await app.openNote(tester, id: 'a');
        expect(editor.text, 'alpha');
        await editor.type(tester, ' two');
        final answer = app.shelf.answerGate = Completer<void>();
        app.shelf.updateGate = null;
        write.complete();
        await settle(tester);
        expect(app.shelf.bodyOf('a'), 'alpha one');
        expect(OpenNoteRegistry.claimsConflictFiling('a'), isFalse);

        app.shelf.answerGate = null;
        answer.complete();
        await settle(tester);
        expect(app.shelf.createdBodies, ['alpha one']);
        expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });
  }

  for (final isOpenedAgain in const [true, false]) {
    testWidgets(
      'a text that is in the note, which its page went before hearing, '
      'is kept where a merge of the title alone goes over it'
      '${isOpenedAgain ? ', by one that opens the note as it was before that '
                'and has the claim back' : ''}',
      (tester) async {
        try {
          await app.pumpPhone(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final stored = app.shelf.answerGate = Completer<void>();
          await tester.pump(const Duration(seconds: 6));
          await settle(tester);
          expect(app.shelf.bodyOf('a'), 'alpha typed');
          expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
          final tell = app.mergeUntold(
            tester,
            'a',
            'alpha',
            title: 'Theirs',
            isCached: true,
          );
          AppNavigator.navigatorKey.currentState!.removeRoute(
            ModalRoute.of(editor.page)!,
          );
          app.shelf.answerGate = null;
          stored.complete();
          await settle(tester);
          if (isOpenedAgain) {
            expect((await app.openNote(tester, id: 'a')).text, 'alpha typed');
            // A phone may end the app without a word from here on.
            await hide(tester);
            expect(app.shelf.bodyOf('a'), 'alpha typed');
            await comeBack(tester);
          }
          await tell();
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(app.shelf.titleOf('a'), 'Theirs');
          expect([
            app.shelf.bodyOf('a'),
            ...app.shelf.createdBodies,
          ], contains('alpha typed'));
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      },
    );
  }

  for (final isClaimed in const [true, false]) {
    testWidgets(
      'a merge ${isClaimed ? '' : 'not '}claimed, and told of while a '
      'text undone since is still being written, is filed, for that '
      'text goes over it',
      (tester) async {
        try {
          await app.pumpPhone(tester);
          final editor = await app.openNote(tester, id: 'a');
          await editor.type(tester, ' typed');
          final gate = app.shelf.updateGate = Completer<void>();
          await tester.pump(const Duration(seconds: 6));
          await settle(tester);
          await editor.undo(tester);
          expect(editor.text, 'alpha');
          if (isClaimed) {
            expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
          }
          app.shelf.merge('a', 'theirs');
          await settle(tester);
          app.shelf.updateGate = null;
          gate.complete();
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(app.shelf.createdBodies, ['theirs']);
          expect(editor.text, 'alpha');
          expect(app.shelf.bodyOf('a'), 'alpha');
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      },
    );
  }

  testWidgets('a merge read behind the one before it, and told of only later, '
      'has no copy beside what is written on in it', (tester) async {
    try {
      await app.pumpPhone(tester);
      final editor = await app.openNote(tester, id: 'a');
      final first = app.shelf.commitMerge('a', 'theirs');
      final second = app.shelf.commitMerge('a', 'theirs, later');
      final told = Completer<void>();
      unawaited(
        OpenNoteRegistry.whileAnnouncing(() async {
          await told.future;
          app.shelf.announceMerged(second, 'theirs, later');
        }, notes: {'a'}),
      );
      app.shelf.announceMerged(first, 'theirs');
      await settle(tester);
      expect(editor.text, 'theirs, later');
      await editor.type(tester, ' typed');
      await SeatedEditorHarness.outlastAutoSave(tester);
      told.complete();
      await settle(tester);
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'theirs, later typed');
      expect(app.shelf.live, hasLength(2));
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  testWidgets('another device\'s text that could not be filed is tried again '
      'as the app hides, and the page\'s own written over it, though it is '
      'typed back to what the note held', (tester) async {
    try {
      await app.pumpPhone(tester);
      final editor = await app.openNote(tester, id: 'a');
      await editor.type(tester, ' typed');
      expect(OpenNoteRegistry.claimsConflictFiling('a'), isTrue);
      final merge = app.shelf.commitMerge('a', 'theirs');
      await editor.replaceAll(tester, 'alpha');
      app.shelf.failsCreates = true;
      app.shelf.announceMerged(merge, 'theirs');
      await settle(tester);
      app.shelf.failsCreates = false;
      await hide(tester);
      expect(app.shelf.createdBodies, ['theirs']);
      expect(app.shelf.bodyOf('a'), 'alpha');
      await comeBack(tester);
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  testWidgets('another device\'s text that could not be filed is tried again '
      'as the app hides, by a page with nothing of its own to write', (
    tester,
  ) async {
    Future<void> hideAndComeBack() async {
      await hide(tester);
      await comeBack(tester);
    }

    try {
      await app.pumpPhone(tester);
      final editor = await app.openNote(tester, id: 'a');
      await editor.type(tester, ' typed');
      app.shelf.failsCreates = true;
      app.shelf.merge('a', 'theirs');
      await settle(tester);
      await hideAndComeBack();
      expect(app.shelf.bodyOf('a'), 'alpha typed');
      expect(app.shelf.created, isEmpty);

      app.shelf.failsCreates = false;
      await hideAndComeBack();
      expect(app.shelf.createdBodies, ['theirs']);
      expect(app.shelf.bodyOf('a'), 'alpha typed');
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  testWidgets('a merge told of before the note has loaded is what is written '
      'on in, though the note is moved after it, which is told of without the '
      'text, and a title is given meanwhile', (tester) async {
    try {
      await app.pumpPhone(tester);
      final load = app.shelf.heldReads = Completer<void>();
      final editor = await app.openNote(tester, id: 'a', loaded: false);
      await settle(tester, rounds: 3);
      app.shelf.heldReads = null;
      await editor.rename(tester, 'Mine');
      app.shelf
        ..merge('a', 'alpha theirs')
        ..refile('a', 'above');
      await settle(tester);

      load.complete();
      await settle(tester);
      expect(editor.text, 'alpha theirs');
      await editor.type(tester, ' mine');
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.live, {'a': 'alpha theirs mine', 'b': 'beta'});
      expect(app.shelf.titleOf('a'), 'Mine');
      expect(app.shelf.storedMetadata('a')!.folderId, 'above');
      // Where the page looks for the same title.
      expect(app.shelf.titlesLookedUpIn.last, 'above');
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  for (final (isNamed, isToldFirst) in const [
    (true, true),
    (true, false),
    (false, true),
    (false, false),
  ]) {
    testWidgets(
      'a merge told of ${isToldFirst ? 'before' : 'after'} the load of '
      'its note fails is shown${isNamed ? ', under a title given by '
                'then' : ''}',
      (tester) async {
        try {
          await app.pumpPhone(tester);
          final load = app.shelf.heldReads = Completer<void>();
          final editor = await app.openNote(tester, id: 'a', loaded: false);
          await settle(tester, rounds: 3);
          app.shelf.heldReads = null;
          if (isNamed) await editor.rename(tester, 'Mine');
          if (isToldFirst) app.shelf.merge('a', 'theirs');
          app.shelf.failsReads = true;
          load.complete();
          await settle(tester);
          app.shelf.failsReads = false;
          if (!isToldFirst) {
            expect(editor.isReady, isFalse);
            app.shelf.merge('a', 'theirs');
          }

          await SeatedEditorHarness.settleUntil(tester, () => editor.isReady);
          await settle(tester);
          expect(editor.text, 'theirs');
          await editor.type(tester, ' mine');
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(app.shelf.live, {'a': 'theirs mine', 'b': 'beta'});
          expect(app.shelf.titleOf('a'), isNamed ? 'Mine' : 'Title of a');
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      },
    );
  }

  testWidgets('a merge told of while the lines of the one before it are being '
      'split, for the load of its note has failed, is the one that is '
      'shown', (tester) async {
    final large = 'theirs\n' * (AppConstants.asyncLineBuildThreshold ~/ 6);
    try {
      await app.pumpPhone(tester);
      final load = app.shelf.heldReads = Completer<void>();
      final editor = await app.openNote(tester, id: 'a', loaded: false);
      await settle(tester, rounds: 3);
      app.shelf
        ..heldReads = null
        ..merge('a', large)
        ..failsReads = true;
      load.complete();
      await tester.pump();
      await tester.pump();
      app.shelf.failsReads = false;
      expect(editor.isReady, isFalse);
      app.shelf.merge('a', 'theirs, later');
      await SeatedEditorHarness.settleUntil(tester, () => editor.isReady);
      await settle(tester);
      // By `==`: a matcher would print the large text.
      expect(editor.text == 'theirs, later', isTrue);
      await editor.type(tester, ' mine');
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a') == 'theirs, later mine', isTrue);
      expect(app.shelf.created, isEmpty);
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  testWidgets('a page whose load failed is filled by the load of another page '
      'of the note, and is written on in', (tester) async {
    try {
      await app.pumpPhone(tester);
      app.shelf.failsReads = true;
      final below = await app.openNote(
        tester,
        id: 'a',
        row: app.shelf.storedMetadata('a'),
        loaded: false,
      );
      await settle(tester);
      expect(below.isReady, isFalse);
      app.shelf.failsReads = false;
      final above = await app.openNote(
        tester,
        id: 'a',
        from: find.byType(OptimizedNoteEditorPage),
      );
      expect(above.text, 'alpha');
      unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
      await SeatedEditorHarness.settleUntil(tester, () => !above.isMounted);
      await settle(tester);
      expect(below.text, 'alpha');
      await below.type(tester, ' below');
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'alpha below');
      expect(app.shelf.created, isEmpty);
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  testWidgets('a merge shown where the load of its note fails is written on in '
      'over no text that has landed over it since', (tester) async {
    try {
      await app.pumpPhone(tester);
      final load = app.shelf.heldReads = Completer<void>();
      final editor = await app.openNote(tester, id: 'a', loaded: false);
      await settle(tester, rounds: 3);
      app.shelf
        ..heldReads = null
        ..merge('a', 'theirs')
        // By the writer behind a page that has gone.
        ..put('a', 'alpha late', title: 'Title of a')
        ..failsReads = true;
      load.complete();
      await SeatedEditorHarness.settleUntil(tester, () => editor.isReady);
      await editor.type(tester, ' mine');
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'alpha late');

      app.shelf.failsReads = false;
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.bodyOf('a'), 'theirs mine');
      expect(app.shelf.createdBodies, ['alpha late']);
    } finally {
      await SeatedEditorHarness.unmount(tester);
    }
  });

  group('a note deleted before it has loaded, with a title given by then,', () {
    final large = 'alpha\n' * (AppConstants.asyncLineBuildThreshold ~/ 5);

    /// The note named and its load still out, which was read by then; what
    /// lets it answer.
    Future<(Editor, Completer<void>)> named(WidgetTester tester) async {
      await app.pumpPhone(tester);
      final load = app.shelf.heldReads = Completer<void>();
      final editor = await app.openNote(tester, id: 'a', loaded: false);
      await settle(tester, rounds: 3);
      app.shelf.heldReads = null;
      await editor.rename(tester, 'Mine');
      return (editor, load);
    }

    /// The new note holds [body] under that title and nothing but that, and
    /// what is typed from here on. By `==`: a matcher would print a large text.
    Future<void> expectKept(
      WidgetTester tester,
      Editor editor,
      String body,
    ) async {
      await SeatedEditorHarness.settleUntil(tester, () => editor.isReady);
      await settle(tester);
      expect(editor.text == body, isTrue);
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.live.keys, ['b', 'new-1']);
      expect(app.shelf.bodyOf('new-1') == body, isTrue);

      await editor.type(tester, ' mine');
      await SeatedEditorHarness.outlastAutoSave(tester);
      expect(app.shelf.live.keys, ['b', 'new-1']);
      expect(app.shelf.bodyOf('new-1') == '$body mine', isTrue);
      expect(app.shelf.titleOf('new-1'), 'Mine');
      expect(editor.title, 'Mine');
      expect(editor.saveStatus, SaveStatus.saved);
    }

    for (final isLarge in const [false, true]) {
      final held = isLarge ? large : 'alpha';
      final size = isLarge ? ', large,' : '';
      for (final isMerged in const [false, true]) {
        final body = isMerged ? '$held theirs' : held;
        testWidgets('on another device,$size is kept whole under '
            'it${isMerged ? ', with the text merged into it since the load '
                      'was read' : ''}', (tester) async {
          app.shelf.put('a', held, title: 'Title of a');
          try {
            final (editor, load) = await named(tester);
            if (isMerged) app.shelf.merge('a', body);
            app.shelf.mergeDelete('a');
            await settle(tester);
            expect(app.shelf.titleOf('new-1'), 'Mine');
            expect(find.text(l10n.syncNoteKeptAsNew), findsOneWidget);

            load.complete();
            await expectKept(tester, editor, body);
          } finally {
            await SeatedEditorHarness.unmount(tester);
          }
        });
      }
    }

    for (final isMerged in const [false, true]) {
      testWidgets('while its many lines are being split is kept whole under '
          'it${isMerged ? ', with the text merged into it meanwhile' : ''}', (
        tester,
      ) async {
        final body = isMerged ? '$large theirs' : large;
        app.shelf.put('a', large, title: 'Title of a');
        try {
          final (editor, load) = await named(tester);
          load.complete();
          // The answer is in, and the lines come from another isolate, which
          // has no real time before the next settle.
          await tester.pump();
          await tester.pump();
          expect(editor.isReady, isFalse);
          if (isMerged) app.shelf.merge('a', body);
          app.shelf.mergeDelete('a');
          await tester.pump();
          await expectKept(tester, editor, body);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });

      testWidgets('whose text lands while it is being kept is kept whole under '
          'it${isMerged ? ', with the text merged into it since that was '
                    'read' : ''}', (tester) async {
        final body = isMerged ? 'alpha theirs' : 'alpha';
        try {
          final (editor, load) = await named(tester);
          if (isMerged) app.shelf.merge('a', body);
          final create = app.shelf.createGate = Completer<void>();
          app.shelf.mergeDelete('a');
          await settle(tester);
          expect(app.shelf.created, isEmpty);
          load.complete();
          await settle(tester);
          app.shelf.createGate = null;
          create.complete();
          await expectKept(tester, editor, body);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });

      testWidgets('that cannot be kept at first is kept whole under it once it '
          'can${isMerged ? ', with the text merged into it since the load was '
                    'read' : ''}', (tester) async {
        final body = isMerged ? 'alpha theirs' : 'alpha';
        try {
          final (editor, load) = await named(tester);
          if (isMerged) app.shelf.merge('a', body);
          app.shelf.failsCreates = true;
          app.shelf.mergeDelete('a');
          await settle(tester);
          load.complete();
          await settle(tester);
          expect(editor.text, body);
          app.shelf.failsCreates = false;
          await SeatedEditorHarness.outlastAutoSave(tester);
          await expectKept(tester, editor, body);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });
    }

    for (final isMerged in const [false, true]) {
      testWidgets('on another device while that is being typed, is kept whole '
          'under it${isMerged ? ', with the text merged into it since the load '
                    'was read' : ''}', (tester) async {
        final body = isMerged ? 'alpha theirs' : 'alpha';
        try {
          await app.pumpPhone(tester);
          final load = app.shelf.heldReads = Completer<void>();
          final editor = await app.openNote(tester, id: 'a', loaded: false);
          await settle(tester, rounds: 3);
          app.shelf.heldReads = null;
          expect(await editor.openTitle(tester), isTrue);
          if (isMerged) app.shelf.merge('a', body);
          app.shelf.mergeDelete('a');
          await settle(tester);
          load.complete();
          await settle(tester);
          await Editor.enterTitle(tester, 'Mine');
          await expectKept(tester, editor, body);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });
    }

    for (final failsFirst in const [false, true]) {
      testWidgets('on another device, is kept under it and written on in where '
          'the load fails ${failsFirst ? 'before' : 'after'} that', (
        tester,
      ) async {
        try {
          final (editor, load) = await named(tester);
          Future<void> fail() async {
            app.shelf.failsReads = true;
            load.complete();
            await settle(tester);
            app.shelf.failsReads = false;
          }

          if (failsFirst) await fail();
          app.shelf.mergeDelete('a');
          await settle(tester);
          if (!failsFirst) await fail();
          await SeatedEditorHarness.settleUntil(tester, () => editor.isReady);
          await editor.type(tester, 'typed');
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(app.shelf.live, {'b': 'beta', 'new-1': 'typed'});
          expect(app.shelf.titleOf('new-1'), 'Mine');
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });
    }

    testWidgets('on another device, is kept under it where the load finds no '
        'note at all', (tester) async {
      try {
        await app.pumpPhone(tester);
        final load = app.shelf.heldReads = Completer<void>();
        final editor = await app.openNote(
          tester,
          id: 'gone',
          row: app.shelf.storedMetadata('a')!.copyWith(id: 'gone'),
          loaded: false,
        );
        await settle(tester, rounds: 3);
        app.shelf.heldReads = null;
        await editor.rename(tester, 'Mine');
        app.shelf.mergeDelete('gone');
        await settle(tester);
        expect(app.shelf.titleOf('new-1'), 'Mine');

        load.complete();
        await SeatedEditorHarness.settleUntil(tester, () => editor.isReady);
        await editor.type(tester, 'typed');
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.bodyOf('new-1'), 'typed');
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    testWidgets('on this phone is kept whole under it, once the title is '
        'refused', (tester) async {
      try {
        final (editor, load) = await named(tester);
        await app.shelf.deleteNote('a');
        await hide(tester);
        await comeBack(tester);
        expect(app.shelf.titleOf('new-1'), 'Mine');
        expect(find.text(l10n.noteTextKeptAsNew), findsOneWidget);

        load.complete();
        await expectKept(tester, editor, 'alpha');
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });

    for (final isMerged in const [false, true]) {
      testWidgets('leaves ${isMerged ? 'the text merged into it' : 'no text'} '
          'under it where the page goes before the load lands', (tester) async {
        try {
          final (editor, load) = await named(tester);
          if (isMerged) app.shelf.merge('a', 'alpha theirs');
          app.shelf.mergeDelete('a');
          await settle(tester);
          unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
          await SeatedEditorHarness.settleUntil(
            tester,
            () => !editor.isMounted,
          );
          load.complete();
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(app.shelf.live, {
            'b': 'beta',
            'new-1': isMerged ? 'alpha theirs' : '',
          });
          expect(app.shelf.titleOf('new-1'), 'Mine');
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });
    }

    testWidgets('leaves the text merged into it under it where the page goes '
        'while it is being kept', (tester) async {
      try {
        final (editor, load) = await named(tester);
        app.shelf.merge('a', 'alpha theirs');
        final create = app.shelf.createGate = Completer<void>();
        app.shelf.mergeDelete('a');
        await settle(tester);
        AppNavigator.navigatorKey.currentState!.removeRoute(
          ModalRoute.of(editor.page)!,
        );
        await settle(tester);
        expect(editor.isMounted, isFalse);
        app.shelf.createGate = null;
        create.complete();
        load.complete();
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.live, {'b': 'beta', 'new-1': 'alpha theirs'});
        expect(app.shelf.titleOf('new-1'), 'Mine');
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });
  });

  for (final opened in const ['a', 'b']) {
    final isTwin = opened == 'a';
    testWidgets('a merge under a page of ${isTwin ? 'the same' : 'another'} '
        'note, over one whose text could not be stored, is claimed by '
        '${isTwin ? 'neither, and what the upper stored is kept' : 'that '
                  'one'}', (tester) async {
      try {
        await app.pumpPhone(tester);
        final below = await app.openNote(tester, id: 'a');
        await below.type(tester, ' one');
        app.shelf.failsUpdates = true;
        final above = await app.openNote(
          tester,
          id: opened,
          from: find.byType(OptimizedNoteEditorPage),
        );
        // The tries of the page below run out while the disk fails.
        await tester.pump(const Duration(seconds: 16));
        await settle(tester);
        app.shelf.failsUpdates = false;
        await above.type(tester, ' two');
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        expect(app.shelf.bodyOf(opened), above.text);
        expect(app.shelf.bodyOf('a'), isTwin ? 'alpha two' : 'alpha');

        final isClaimed = OpenNoteRegistry.claimsConflictFiling('a');
        // What the engine files where no page has claimed that.
        final keptByEngine = isClaimed ? null : app.shelf.bodyOf('a');
        await app.mergeUntold(tester, 'a', 'theirs')();
        await tester.pump(const Duration(seconds: 6));
        await settle(tester);
        unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
        await SeatedEditorHarness.settleUntil(tester, () => !above.isMounted);
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(keptByEngine, isTwin ? 'alpha two' : isNull);
        expect(app.shelf.createdBodies, ['theirs']);
        expect(app.shelf.bodyOf('a'), 'alpha one');
        expect(below.text, 'alpha one');
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });
  }

  for (final isUpperStored in const [false, true]) {
    testWidgets(
      'a delete under two pages of a note, the lower with a text that '
      'could not be stored and the upper with one that '
      '${isUpperStored ? 'is' : 'could not be either'}, is claimed by neither, '
      'and each text is kept',
      (tester) async {
        try {
          await app.pumpPhone(tester);
          final below = await app.openNote(tester, id: 'a');
          await below.type(tester, ' one');
          app.shelf.failsUpdates = true;
          final above = await app.openNote(
            tester,
            id: 'a',
            from: find.byType(OptimizedNoteEditorPage),
          );
          // The tries of the page below run out while the disk fails.
          await tester.pump(const Duration(seconds: 16));
          await settle(tester);
          app.shelf.failsUpdates = !isUpperStored;
          await above.type(tester, ' two');
          await tester.pump(const Duration(seconds: 6));
          await settle(tester);

          expect(OpenNoteRegistry.claimsConflictFiling('a'), isFalse);
          // What the engine files then, from the row that the delete empties.
          final keptByEngine = app.shelf.bodyOf('a');
          expect(keptByEngine, isUpperStored ? 'alpha two' : 'alpha');
          app.shelf.mergeDelete('a');
          await settle(tester);
          app.shelf.failsUpdates = false;
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(above.isMounted, !isUpperStored);
          if (!isUpperStored) {
            unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
            await SeatedEditorHarness.settleUntil(
              tester,
              () => !above.isMounted,
            );
          }
          await SeatedEditorHarness.outlastAutoSave(tester);
          expect(below.text, 'alpha one');
          expect(
            app.shelf.createdBodies,
            unorderedEquals(['alpha one', if (!isUpperStored) 'alpha two']),
          );
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      },
    );
  }

  testWidgets(
    'a large note deleted on another device while its lines are being '
    'split leaves with its page, where nothing was given to keep',
    (tester) async {
      final large = 'alpha\n' * (AppConstants.asyncLineBuildThreshold ~/ 5);
      app.shelf.put('a', large, title: 'Title of a');
      try {
        await app.pumpPhone(tester);
        final load = app.shelf.heldReads = Completer<void>();
        final editor = await app.openNote(tester, id: 'a', loaded: false);
        await settle(tester);
        app.shelf.heldReads = null;
        load.complete();
        await tester.pump();
        await tester.pump();
        expect(editor.isReady, isFalse);
        app.shelf.mergeDelete('a');
        await SeatedEditorHarness.settleUntil(tester, () => !editor.isMounted);
        expect(find.text(l10n.syncNoteDeletedElsewhere), findsOneWidget);
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.live, {'b': 'beta'});
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    },
  );

  for (final (isNamed, isLarge) in const [
    (true, false),
    (false, false),
    (true, true),
    (false, true),
  ]) {
    testWidgets('a merge told of before the ${isLarge ? 'large ' : ''}note has '
        'loaded is what is written on in, though the load was read before '
        'it${isNamed ? ' and a title is given meanwhile' : ''}', (
      tester,
    ) async {
      final held = isLarge
          ? 'alpha\n' * (AppConstants.asyncLineBuildThreshold ~/ 5)
          : 'alpha';
      try {
        app.shelf.put('a', held, title: 'Title of a');
        await app.pumpPhone(tester);
        final load = app.shelf.heldReads = Completer<void>();
        final editor = await app.openNote(tester, id: 'a', loaded: false);
        await settle(tester, rounds: 3);
        app.shelf.heldReads = null;
        if (isNamed) await editor.rename(tester, 'Mine');
        final tell = app.mergeUntold(tester, 'a', '$held theirs');
        expect(app.shelf.hasOldRead('a'), isTrue);
        await tell();

        load.complete();
        await SeatedEditorHarness.settleUntil(tester, () => editor.isReady);
        await settle(tester);
        // By `==`: a matcher would print the large text.
        expect(editor.text == '$held theirs', isTrue);
        await editor.type(tester, ' mine');
        await SeatedEditorHarness.outlastAutoSave(tester);
        expect(app.shelf.bodyOf('a') == '$held theirs mine', isTrue);
        expect(app.shelf.titleOf('a'), isNamed ? 'Mine' : 'Title of a');
        expect(app.shelf.created, isEmpty);
      } finally {
        await SeatedEditorHarness.unmount(tester);
      }
    });
  }
}
