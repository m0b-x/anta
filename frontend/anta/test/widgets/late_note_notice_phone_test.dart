import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/app_navigator.dart';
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
    /// above comes.
    Future<(Editor, Future<void> Function())> uncovered(
      WidgetTester tester, {
      String? unstored,
    }) async {
      await app.pumpPhone(tester);
      final below = await app.openNote(tester, id: 'a');
      if (unstored != null) await below.type(tester, unstored);
      app.shelf.failsUpdates = unstored != null;
      final above = await app.openNote(
        tester,
        id: 'a',
        from: find.byType(OptimizedNoteEditorPage),
      );
      app.shelf.failsUpdates = false;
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
    /// held back until what this answers is called.
    Future<Future<void> Function()> coverAndUncover(WidgetTester tester) async {
      final navigator = AppNavigator.navigatorKey.currentState!;
      unawaited(
        navigator.push(
          MaterialPageRoute<void>(builder: (_) => const Scaffold()),
        ),
      );
      await tester.pumpAndSettle();
      await settle(tester);
      final gate = app.shelf.heldReads = Completer<void>();
      navigator.pop();
      await tester.pumpAndSettle();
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
}
