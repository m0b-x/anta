import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:anta/bloc/markdown_bar/markdown_bar_bloc.dart';
import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/database/database.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/services/markdown_bar_service.dart';
import 'package:anta/widgets/event_description_sheet.dart';

import '../support/mac_layout_variant.dart';

/// The Mac panel's two keys while a markdown editor has the keyboard. The
/// editor has shortcuts of its own for both — ⌘↩ is a new line, Esc closes
/// what it has open — so what holds for a plain text field
/// (`form_sheet_presenter_test.dart`) proves nothing here.
///
/// **Platform trap.** The fork resolves its platform flags once per test
/// process, so they are read under the macOS override before any editor is
/// built, and the phone's cases stay in `event_description_sheet_test.dart`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late MarkdownBarBloc barBloc;

  setUpAll(() async {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(kIsMacOS, isTrue);
    expect(kIsAndroid, isFalse);
    expect(kIsIOS, isFalse);
    debugDefaultTargetPlatformOverride = null;
    tempDir = await Directory.systemTemp.createTemp('anta_description_mac');
    SharedPreferences.setMockInitialValues({});
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => tempDir.path,
        );
  });

  tearDownAll(() async {
    await (await AppDatabase.getInstance()).close();
    try {
      await tempDir.delete(recursive: true);
    } catch (_) {}
  });

  setUp(() async {
    barBloc = MarkdownBarBloc(
      barService: await MarkdownBarService.getInstance(),
    );
  });

  tearDown(() => barBloc.close());

  final dialog = find.text('Unsaved changes');
  final sheet = find.byType(EventDescriptionSheet);

  CodeLineEditingController controllerOf(WidgetTester tester) =>
      tester.widget<CodeEditor>(find.byType(CodeEditor)).controller!;

  /// Opens the sheet with the caret in the editor, and records what it
  /// returns.
  Future<List<String?>> openSheet(
    WidgetTester tester, {
    int limit = 2000,
  }) async {
    final results = <String?>[];
    await tester.pumpWidget(
      BlocProvider<MarkdownBarBloc>.value(
        value: barBloc,
        child: MaterialApp(
          localizationsDelegates: AppLocalizations.localizationsDelegates,
          supportedLocales: AppLocalizations.supportedLocales,
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async => results.add(
                  await EventDescriptionSheet.show(
                    context,
                    initialText: 'squat',
                    heading: 'Leg day',
                    limit: limit,
                    grandfatheredLength: 5,
                  ),
                ),
                child: const Text('open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsIdentifier(SemanticsIds.panel), findsOneWidget);
    tester
        .widget<CodeEditor>(find.byType(CodeEditor))
        .focusNode!
        .requestFocus();
    await tester.pumpAndSettle();
    expect(tester.testTextInput.hasAnyClients, isTrue);
    return results;
  }

  Future<void> commandEnter(WidgetTester tester, {bool repeat = false}) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.metaLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    if (repeat) await tester.sendKeyRepeatEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft);
    await tester.pumpAndSettle();
  }

  /// Presses Esc and returns whether the app took the key. Where it did not,
  /// the test binding does what AppKit does with a text field's key: it
  /// sends the `cancelOperation:` selector.
  Future<bool> escape(WidgetTester tester) async {
    final handled = await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    return handled;
  }

  testWidgets('⌘↩ in the editor saves, without a new line', (tester) async {
    final results = await openSheet(tester);
    controllerOf(tester).text = 'squat 5x5';
    await tester.pump();
    await commandEnter(tester);

    expect(sheet, findsNothing);
    expect(results, ['squat 5x5']);
  }, variant: const MacLayoutVariant());

  testWidgets('⌘↩ in the editor types nothing while Save is held, held down '
      'or not', (tester) async {
    final results = await openSheet(tester, limit: 6);
    controllerOf(tester).text = 'over the limit';
    await tester.pump();
    await commandEnter(tester, repeat: true);

    expect(sheet, findsOneWidget);
    expect(controllerOf(tester).text, 'over the limit');
    expect(results, isEmpty);
  }, variant: const MacLayoutVariant());

  testWidgets('Esc in a clean editor leaves without a question', (
    tester,
  ) async {
    final results = await openSheet(tester);
    expect(await escape(tester), isFalse);

    expect(dialog, findsNothing);
    expect(sheet, findsNothing);
    expect(results, [null]);
  }, variant: const MacLayoutVariant());

  testWidgets('Esc in an edited editor asks', (tester) async {
    final results = await openSheet(tester);
    controllerOf(tester).text = 'squat 5x5';
    await tester.pump();
    expect(await escape(tester), isFalse);

    expect(dialog, findsOneWidget);
    expect(sheet, findsOneWidget);
    expect(results, isEmpty);
  }, variant: const MacLayoutVariant());

  testWidgets('Esc drops a selection first, and leaves on the next press', (
    tester,
  ) async {
    await openSheet(tester);
    controllerOf(tester).selectAll();
    await tester.pumpAndSettle();
    expect(await escape(tester), isTrue);
    expect(controllerOf(tester).selection.isCollapsed, isTrue);
    expect(sheet, findsOneWidget);

    expect(await escape(tester), isFalse);
    expect(sheet, findsNothing);
  }, variant: const MacLayoutVariant());

  testWidgets('Esc closes the editor\'s menu first', (tester) async {
    await openSheet(tester);
    await tester.tapAt(
      tester.getTopLeft(find.byType(CodeEditor)) + const Offset(30, 30),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(find.text('Paste'), findsOneWidget);

    await escape(tester);
    expect(find.text('Paste'), findsNothing);
    expect(sheet, findsOneWidget);
  }, variant: const MacLayoutVariant());
}
