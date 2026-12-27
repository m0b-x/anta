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
