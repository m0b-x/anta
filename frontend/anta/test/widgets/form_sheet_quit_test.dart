import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/services/mac_window.dart';
import 'package:anta/services/quit_guard.dart';
import 'package:anta/widgets/digest_editor_sheet.dart';

import '../support/mac_layout_variant.dart';

/// A quit of the Mac app over open forms, through a real one: its own discard
/// question is what holds the quit, and what became of the form the answer.
void main() {
  const channel = MethodChannel(MacWindow.channelName);
  final navigatorKey = GlobalKey<NavigatorState>();

  /// Whether the question was up at each call that brought the window back.
  final shown = <bool>[];

  Finder byId(String id) => find.bySemanticsIdentifier(id);
  final question = find.text(AppLocalizationsEn().unsavedChanges);
  final form = find.byType(DigestEditorSheet);

  Future<void> pump(WidgetTester tester, {bool mac = true}) async {
    if (mac) useMacLayout(tester);
    shown.clear();
    final messenger = tester.binding.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == MacWindow.showMethod) {
        shown.add(question.evaluate().isNotEmpty);
      }
      return null;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigatorKey,
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: const Scaffold(body: Text('home')),
      ),
    );
  }

  /// Opens a digest over whatever is there, half made when [dirty].
  Future<void> openForm(WidgetTester tester, {bool dirty = true}) async {
    unawaited(
      DigestEditorSheet.show(
        tester.element(find.text('home', skipOffstage: false)),
      ),
    );
    await tester.pumpAndSettle();
    if (!dirty) return;
    await tester.enterText(
      find
          .descendant(
            of: byId(SemanticsIds.digestName),
            matching: find.byType(EditableText),
          )
          .last,
      'Week',
    );
    await tester.pumpAndSettle();
  }

  /// Asks to quit and collects the answer.
  Future<List<bool>> quit(WidgetTester tester) async {
    final answers = <bool>[];
    unawaited(QuitGuard.instance.mayQuit().then(answers.add));
    await tester.pumpAndSettle();
    return answers;
  }

  Future<void> answer(WidgetTester tester, String id) async {
    await tester.tap(byId(id));
    await tester.pumpAndSettle();
  }

  testWidgets('a clean form lets the app go, unasked and still open', (
    tester,
  ) async {
    await pump(tester);
    await openForm(tester, dirty: false);

    expect(await quit(tester), [true]);
    expect(form, findsOneWidget);
    expect(shown, isEmpty);
  });

  testWidgets('a dirty one shows the window and then asks: keep editing holds '
      'the quit, discard lets it go', (tester) async {
    await pump(tester);
    await openForm(tester);

    final kept = await quit(tester);
    expect(question, findsOneWidget);
    expect(shown, [false], reason: 'the window comes before the question');
    expect(kept, isEmpty);
    await answer(tester, SemanticsIds.unsavedKeepEditing);
    expect(kept, [false]);
    expect(form, findsOneWidget);
    expect(find.text('Week'), findsOneWidget);

    final discarded = await quit(tester);
    await answer(tester, SemanticsIds.unsavedDiscard);
    expect(discarded, [true]);
    expect(form, findsNothing);
    expect(QuitGuard.instance.isEmpty, isTrue);
  });

  testWidgets('of two dirty forms the upper is asked first, then the lower', (
    tester,
  ) async {
    await pump(tester);
    await openForm(tester);
    await openForm(tester);

    final answers = await quit(tester);
    expect(question, findsOneWidget);
    await answer(tester, SemanticsIds.unsavedDiscard);
    expect(form, findsOneWidget);
    expect(question, findsOneWidget, reason: "the lower one's own");
    expect(answers, isEmpty);

    await answer(tester, SemanticsIds.unsavedKeepEditing);
    expect(answers, [false]);
    expect(form, findsOneWidget);
  });

  testWidgets('under a question already open the quit is refused, and the '
      "question stays the user's", (tester) async {
    await pump(tester);
    await openForm(tester);
    await answer(tester, SemanticsIds.digestSheetClose);
    expect(question, findsOneWidget);

    expect(await quit(tester), [false]);
    expect(question, findsOneWidget);
    expect(shown, [true], reason: 'the window comes back to it');

    await answer(tester, SemanticsIds.unsavedDiscard);
    expect(form, findsNothing);
  });

  testWidgets('a clean form over a dirty one closes, and the dirty one is '
      'asked', (tester) async {
    await pump(tester);
    await openForm(tester);
    await openForm(tester, dirty: false);

    final answers = await quit(tester);
    expect(form, findsOneWidget);
    expect(find.text('Week'), findsOneWidget);
    expect(question, findsOneWidget);
    await answer(tester, SemanticsIds.unsavedKeepEditing);
    expect(answers, [false]);
    expect(form, findsOneWidget);
  });

  testWidgets('with anything else over a dirty form the quit is refused and '
      'nothing is closed', (tester) async {
    await pump(tester);
    await openForm(tester);
    unawaited(
      showDialog<void>(
        context: navigatorKey.currentContext!,
        builder: (_) => const Text('picker'),
      ),
    );
    await tester.pumpAndSettle();

    expect(await quit(tester), [false]);
    expect(question, findsNothing);
    expect(find.text('picker'), findsOneWidget);
    expect(form, findsOneWidget);
    expect(shown, [false]);
  });

  testWidgets('a form that a navigation closes under its question answers '
      'no', (tester) async {
    await pump(tester);
    await openForm(tester);
    final answers = await quit(tester);
    expect(question, findsOneWidget);

    navigatorKey.currentState!.popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();
    expect(form, findsNothing);
    expect(answers, [false]);
  });

  testWidgets('a form on its way out holds nothing', (tester) async {
    await pump(tester);
    await openForm(tester);
    navigatorKey.currentState!.pop();
    await tester.pump();
    expect(form, findsOneWidget, reason: 'still playing out');

    expect(await quit(tester), [true]);
  });

  testWidgets('off the Mac layout a dirty form registers nothing', (
    tester,
  ) async {
    await pump(tester, mac: false);
    await openForm(tester);

    expect(QuitGuard.instance.isEmpty, isTrue);
    expect(await quit(tester), [true]);
    expect(question, findsNothing);
  });
}
