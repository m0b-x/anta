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
/// actions at the pointer, gone with an edit, a press in the text or the
/// focus.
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

  Future<({CodeLineEditingController controller, FocusNode focusNode})>
  pumpEditor(WidgetTester tester, {bool readOnly = false}) async {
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
    await tester.pumpWidget(
      MaterialApp(
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          // Off the overlay's origin, so a menu placed from the field's
          // corner instead of the pointer lands somewhere else.
          body: Padding(
            padding: const EdgeInsets.only(left: 60, top: 80),
            child: ModernEditorWrapper(
              controller: controller,
              focusNode: focusNode,
              scrollController: CodeScrollController(),
              searchController: searchController,
              editorFontSize: fontSize,
              onTextChanged: () {},
              readOnly: readOnly,
              wordWrap: false,
              showScrollIndicator: false,
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    focusNode.requestFocus();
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
