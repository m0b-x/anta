import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/constants/markdown_constants.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/markdown_preview_bloc_view.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import '../goldens/support/golden_fonts.dart';
import 'support/seated_editor_harness.dart';

/// The Mac's text keys in a note beside its list. What each key does to a
/// text is the fork's suite (`test/re_editor/mac_text_keys_test.dart`); here
/// is what the page around it adds: the list beside, the preview, the bars
/// the keys leave for, and the lists a line break goes on with.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late SeatedEditorHarness app;
  const settle = SeatedEditorHarness.settle;

  final long = [
    for (var i = 0; i < 200; i++) 'line $i of a long note',
  ].join('\n\n');

  setUpAll(() async {
    await loadGoldenFonts();
    await loadMacFontStandIn();
    app = await SeatedEditorHarness.open();
    final settings = await SettingsService.getInstance();
    await settings.setPreviewModeEnabled(true);
    await settings.flushPendingWrites();
  });
  tearDownAll(() => app.close());

  setUp(() => app.begin(notes: {'long': long, 'items': '- one two\n- three'}));

  void testNote(String name, WidgetTesterCallback body) =>
      testWidgets(name, (tester) async {
        try {
          await body(tester);
        } finally {
          await SeatedEditorHarness.unmount(tester);
        }
      });

  final rows = ScrollController();
  tearDownAll(rows.dispose);

  Future<(Editor, CodeLineEditingController)> mount(
    WidgetTester tester,
    String id,
  ) async {
    await app.pump(
      tester,
      surface: const Size(1280, 800),
      theme: AppTheme.light,
      list: Scaffold(
        body: ListView.builder(
          controller: rows,
          itemCount: 200,
          itemBuilder: (_, i) => SizedBox(height: 40, child: Text('row $i')),
        ),
      ),
    );
    final editor = await app.openNote(tester, id: id, from: find.text('row 0'));
    editor.focusNode.requestFocus();
    await tester.pump();
    await settle(tester);
    expect(editor.focusNode.hasFocus, isTrue);
    final text = tester.widget<ModernEditorWrapper>(
      find.byType(ModernEditorWrapper),
    );
    return (editor, text.controller);
  }

  Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key, platform: 'macos');
    await settle(tester);
  }

  Future<void> select(WidgetTester tester, String selector) async {
    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.textInput.name,
      SystemChannels.textInput.codec.encodeMethodCall(
        MethodCall('TextInputClient.performSelectors', [
          -1,
          [selector],
        ]),
      ),
      null,
    );
    await settle(tester);
  }

  testNote('Page Down scrolls the text by what is seen of it, and never the '
      'list beside', (tester) async {
    final (editor, text) = await mount(tester, 'long');
    final caret = text.selection;

    await press(tester, LogicalKeyboardKey.pageDown);

    final row = CodeFieldRenderForTesting.of(
      tester.renderObject(find.byType(CodeEditor)),
    ).lineHeight;
    final seen = tester.getSize(find.byType(CodeEditor)).height;
    expect(editor.scrolled, moreOrLessEquals(seen - row, epsilon: row));
    expect(rows.offset, 0);
    expect(text.selection, caret);
    await press(tester, LogicalKeyboardKey.pageUp);
    expect(editor.scrolled, 0);
  });

  testNote('Page Down scrolls the preview that took the text\'s place, to its '
      'end and no further, and the text has its keys after it', (tester) async {
    final (editor, _) = await mount(tester, 'long');
    editor.togglePreview();
    await tester.pump();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    expect(editor.isTextShown, isFalse);
    final view = find.byType(MarkdownPreviewBlocView);
    final position = tester
        .state<ScrollableState>(
          find.descendant(of: view, matching: find.byType(Scrollable)).first,
        )
        .position;
    final before = position.pixels;

    await press(tester, LogicalKeyboardKey.pageDown);

    final font = tester.widget<Text>(
      find.descendant(of: view, matching: find.byType(Text)).first,
    );
    final row =
        (font.textSpan!.style!.fontSize!) * MarkdownConstants.lineHeight;
    expect(
      position.pixels - before,
      moreOrLessEquals(position.viewportDimension - row),
    );
    expect(rows.offset, 0);

    for (var i = 0; i < 60; i++) {
      await press(tester, LogicalKeyboardKey.pageDown);
    }
    expect(position.pixels, position.maxScrollExtent);
    await press(tester, LogicalKeyboardKey.pageUp);
    expect(position.pixels, lessThan(position.maxScrollExtent));

    editor.togglePreview();
    await tester.pump();
    await settle(tester);
    expect(editor.focusNode.hasFocus, isTrue);
  });

  testNote('⌃⇥ goes to the bars of the note\'s own column and ⌃⇧⇥ the other '
      'way, and the caret waits', (tester) async {
    final (editor, text) = await mount(tester, 'items');
    text.selection = const CodeLineSelection.collapsed(index: 1, offset: 4);
    final page = tester.element(find.byType(OptimizedNoteEditorPage));

    // The text is the column's last control: after it the first one comes.
    for (final (selector, bar) in const [
      ('selectNextKeyView:', NoteAppBar),
      ('selectPreviousKeyView:', MarkdownBar),
    ]) {
      await select(tester, selector);

      final focused = FocusManager.instance.primaryFocus!;
      expect(editor.focusNode.hasFocus, isFalse);
      var isInPage = false;
      var isInBar = false;
      focused.context!.visitAncestorElements((element) {
        isInBar |= element.widget.runtimeType == bar;
        isInPage = identical(element, page);
        return !isInPage;
      });
      expect(isInPage, isTrue, reason: '$selector went to $focused');
      expect(isInBar, isTrue, reason: '$selector went to $focused');
      final column = tester.getRect(find.byWidget(page.widget));
      expect(focused.rect.left, greaterThanOrEqualTo(column.left));
      expect(
        focused.rect.right,
        lessThanOrEqualTo(column.right),
        reason: 'the button is in sight',
      );

      editor.focusNode.requestFocus();
      await tester.pump();
      await settle(tester);
      expect(text.selection.extentIndex, 1);
      expect(text.selection.extentOffset, 4);
      expect(editor.text, '- one two\n- three');
    }
  });

  testNote('⌃Y puts a line break back as it was, and begins no item', (
    tester,
  ) async {
    final (editor, text) = await mount(tester, 'items');
    text.selection = const CodeLineSelection.collapsed(index: 0, offset: 9);

    await select(tester, 'deleteToEndOfParagraph:');
    expect(editor.text, '- one two- three');
    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.controlLeft,
      platform: 'macos',
    );
    await press(tester, LogicalKeyboardKey.keyY);
    await tester.sendKeyUpEvent(
      LogicalKeyboardKey.controlLeft,
      platform: 'macos',
    );

    expect(editor.text, '- one two\n- three');
  });
}
