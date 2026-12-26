import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/utils/re_editor_search_controller.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';

/// A secondary click in the note editor on desktop: the phone toolbar's
/// actions at the pointer, gone with whatever it was opened for — the
/// selection, the place under the pointer, the focus, the editor.
///
/// The fork's gesture path is chosen by `kIsAndroid` / `kIsIOS`, top-level
/// `final`s resolved once per test process, so `setUpAll` resolves them
/// under a desktop override exactly as
/// `modern_editor_wrapper_format_shortcuts_test.dart` does.
void main() {
  const fontSize = 16.0;
  const material = DefaultMaterialLocalizations();
  final l10n = AppLocalizationsEn();
  final desktop = TargetPlatformVariant(const {
    TargetPlatform.macOS,
    TargetPlatform.windows,
  });

  setUpAll(() {
    debugDefaultTargetPlatformOverride = TargetPlatform.macOS;
    expect(kIsAndroid, isFalse);
    expect(kIsIOS, isFalse);
    debugDefaultTargetPlatformOverride = null;
  });

  Widget hostOf(Widget body) => MaterialApp(
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: Scaffold(body: body),
  );

  Future<({CodeLineEditingController controller, FocusNode focusNode})>
  pumpEditor(
    WidgetTester tester, {
    bool readOnly = false,
    bool focused = true,
    Widget Function(Widget editor)? within,
  }) async {
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async => switch (call.method) {
        'Clipboard.hasStrings' => {'value': true},
        'Clipboard.getData' => {'text': 'pasted'},
        _ => null,
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );
    final controller = CodeLineEditingController.fromText(
      'do squat now\nand bench',
    );
    final searchController = ReEditorSearchController();
    final focusNode = FocusNode();
    addTearDown(() {
      focusNode.dispose();
      searchController.dispose();
      controller.dispose();
    });
    final editor = ModernEditorWrapper(
      controller: controller,
      focusNode: focusNode,
      scrollController: CodeScrollController(),
      searchController: searchController,
      editorFontSize: fontSize,
      onTextChanged: () {},
      readOnly: readOnly,
      wordWrap: false,
      showScrollIndicator: false,
    );
    await tester.pumpWidget(
      hostOf(
        // Off the overlay's origin, so a menu placed from the field's
        // corner instead of the pointer lands somewhere else.
        Padding(
          padding: const EdgeInsets.only(left: 60, top: 80),
          child: within?.call(editor) ?? editor,
        ),
      ),
    );
    await tester.pumpAndSettle();
    if (focused) focusNode.requestFocus();
    await tester.pump();
    return (controller: controller, focusNode: focusNode);
  }

  /// See `modern_editor_wrapper_format_shortcuts_test.dart`: the blink
  /// controller's delayed work has to elapse while the tree is alive.
  Future<void> teardownEditor(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
  }

  Future<void> selectSquat(
    WidgetTester tester,
    CodeLineEditingController controller,
  ) async {
    controller.selection = const CodeLineSelection(
      baseIndex: 0,
      baseOffset: 3,
      extentIndex: 0,
      extentOffset: 8,
    );
    await tester.pump();
  }

  /// A point on the first line, inside `squat` in the test font.
  Offset onSquat(WidgetTester tester) =>
      tester.getTopLeft(find.byType(CodeEditor)) +
      const Offset(16 + fontSize * 5, 16 + fontSize / 2);

  Future<void> rightClick(WidgetTester tester, Offset at) async {
    await tester.tapAt(
      at,
      buttons: kSecondaryButton,
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
  }

  final menu = find.byType(AdaptiveTextSelectionToolbar);

  testWidgets('a secondary click on a selection shows the actions at the '
      'pointer', (tester) async {
    final e = await pumpEditor(tester);
    await selectSquat(tester, e.controller);

    await rightClick(tester, onSquat(tester));

    expect(tester.takeException(), isNull);
    expect(e.controller.selectedText, 'squat');
    for (final label in [
      material.cutButtonLabel,
      material.copyButtonLabel,
      material.pasteButtonLabel,
      material.selectAllButtonLabel,
      l10n.bold,
      l10n.italic,
      l10n.shortcutHighlight,
    ]) {
      expect(find.text(label), findsOneWidget, reason: label);
    }
    final first = tester.getTopLeft(find.text(material.cutButtonLabel));
    final offset = first - onSquat(tester);
    expect(offset.dx, inInclusiveRange(0, 40));
    expect(offset.dy, inInclusiveRange(0, 40));
    await teardownEditor(tester);
  }, variant: desktop);

  testWidgets('Bold from the menu formats the selection and closes it', (
    tester,
  ) async {
    final e = await pumpEditor(tester);
    await selectSquat(tester, e.controller);
    await rightClick(tester, onSquat(tester));

    await tester.tap(find.text(l10n.bold), kind: PointerDeviceKind.mouse);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(e.controller.text, 'do **squat** now\nand bench');
    expect(menu, findsNothing);
    await teardownEditor(tester);
  }, variant: desktop);

  testWidgets('Select all keeps the menu up for the new selection', (
    tester,
  ) async {
    final e = await pumpEditor(tester);
    await rightClick(tester, onSquat(tester));
    expect(find.text(material.copyButtonLabel), findsNothing);

    await tester.tap(
      find.text(material.selectAllButtonLabel),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();

    expect(e.controller.selectedText, e.controller.text);
    expect(find.text(material.copyButtonLabel), findsOneWidget);
    await teardownEditor(tester);
  }, variant: desktop);

  testWidgets('a press in the text, an edit and a loss of focus each remove '
      'the menu', (tester) async {
    final e = await pumpEditor(tester);

    await rightClick(tester, onSquat(tester));
    expect(menu, findsOneWidget);
    // Left of the menu, which hangs to the right of the pointer.
    await tester.tapAt(
      onSquat(tester) - const Offset(fontSize * 3, 0),
      kind: PointerDeviceKind.mouse,
    );
    await tester.pumpAndSettle();
    expect(menu, findsNothing);

    await rightClick(tester, onSquat(tester));
    expect(menu, findsOneWidget);
    e.controller.replaceSelection('x');
    await tester.pumpAndSettle();
    expect(menu, findsNothing);

    await rightClick(tester, onSquat(tester));
    expect(menu, findsOneWidget);
    e.focusNode.unfocus();
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(tester.takeException(), isNull);
    await teardownEditor(tester);
  }, variant: desktop);

  testWidgets('Esc closes the menu and keeps the selection; a second one '
      'drops it', (tester) async {
    final e = await pumpEditor(tester);
    await selectSquat(tester, e.controller);
    await rightClick(tester, onSquat(tester));
    expect(menu, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    expect(e.controller.selectedText, 'squat');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(e.controller.selection.isCollapsed, isTrue);
    await teardownEditor(tester);
  }, variant: desktop);

  testWidgets('Esc closes a menu opened over a caret', (tester) async {
    final e = await pumpEditor(tester);
    await rightClick(tester, onSquat(tester));
    expect(e.controller.selection.isCollapsed, isTrue);
    expect(menu, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();

    expect(menu, findsNothing);
    await teardownEditor(tester);
  }, variant: desktop);

  // Cut on the caret an arrow leaves would take the whole line.
  testWidgets('an arrow key closes the menu with the selection it was opened '
      'for', (tester) async {
    final e = await pumpEditor(tester);
    await selectSquat(tester, e.controller);
    await rightClick(tester, onSquat(tester));
    expect(menu, findsOneWidget);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();

    expect(e.controller.selection.isCollapsed, isTrue);
    expect(menu, findsNothing);
    expect(e.controller.text, 'do squat now\nand bench');
    await teardownEditor(tester);
  }, variant: desktop);

  testWidgets('a resized window closes the menu', (tester) async {
    await pumpEditor(tester);
    await rightClick(tester, onSquat(tester));
    expect(menu, findsOneWidget);

    addTearDown(tester.view.reset);
    tester.view.physicalSize = tester.view.physicalSize * 0.8;
    await tester.pumpAndSettle();

    expect(menu, findsNothing);
    await teardownEditor(tester);
  }, variant: desktop);

  testWidgets('the menu goes with its editor', (tester) async {
    await pumpEditor(tester);
    await rightClick(tester, onSquat(tester));
    expect(menu, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 200));

    await tester.pumpWidget(hostOf(const SizedBox.shrink()));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    expect(menu, findsNothing);
  }, variant: desktop);

  testWidgets('a scroll of what the editor stands in closes the menu', (
    tester,
  ) async {
    final outer = ScrollController();
    addTearDown(outer.dispose);
    await pumpEditor(
      tester,
      within: (editor) => ListView(
        controller: outer,
        children: [
          SizedBox(height: 200, child: editor),
          const SizedBox(height: 2000),
        ],
      ),
    );
    await rightClick(tester, onSquat(tester));
    expect(menu, findsOneWidget);

    outer.jumpTo(40);
    await tester.pumpAndSettle();

    expect(menu, findsNothing);
    expect(tester.takeException(), isNull);
    await teardownEditor(tester);
  }, variant: desktop);

  // The event form's description: a form that brings the field it just
  // focused into view, a moment after the focus came.
  testWidgets('the scroll a right-click causes by focusing the editor leaves '
      'the menu open', (tester) async {
    final outer = ScrollController();
    final field = GlobalKey();
    addTearDown(outer.dispose);
    final e = await pumpEditor(
      tester,
      focused: false,
      within: (editor) => SingleChildScrollView(
        controller: outer,
        child: Column(
          children: [
            const SizedBox(height: 250),
            SizedBox(key: field, height: 200, child: editor),
            const SizedBox(height: 2000),
          ],
        ),
      ),
    );
    void reveal() => Future.delayed(
      const Duration(milliseconds: 320),
      () => Scrollable.ensureVisible(
        field.currentContext!,
        alignment: 0.5,
        duration: const Duration(milliseconds: 220),
      ),
    );
    e.focusNode.addListener(reveal);
    expect(e.focusNode.hasFocus, isFalse);

    await rightClick(tester, onSquat(tester));
    expect(e.focusNode.hasFocus, isTrue);
    await tester.pump(const Duration(milliseconds: 400));
    await tester.pumpAndSettle();
    e.focusNode.removeListener(reveal);

    expect(outer.offset, greaterThan(0));
    expect(menu, findsOneWidget);

    // A wheel under the hand still closes it.
    await tester.sendEventToBinding(
      PointerScrollEvent(
        position: tester.getCenter(find.byType(SingleChildScrollView).first),
        scrollDelta: const Offset(0, 40),
      ),
    );
    await tester.pumpAndSettle();
    expect(menu, findsNothing);
    await teardownEditor(tester);
  }, variant: desktop);

  testWidgets('a read-only note offers only what reads it', (tester) async {
    final e = await pumpEditor(tester, readOnly: true);
    await selectSquat(tester, e.controller);

    await rightClick(tester, onSquat(tester));

    expect(find.text(material.copyButtonLabel), findsOneWidget);
    expect(find.text(material.selectAllButtonLabel), findsOneWidget);
    expect(find.text(material.cutButtonLabel), findsNothing);
    expect(find.text(material.pasteButtonLabel), findsNothing);
    expect(find.text(l10n.bold), findsNothing);
    await teardownEditor(tester);
  }, variant: desktop);
}
