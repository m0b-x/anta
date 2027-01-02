import 'dart:ui' show PointerDeviceKind, SemanticsFlag;

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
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

  /// Puts the preview in the place of the text, and says where it stands.
  Future<(Finder, ScrollPosition)> showPreview(
    WidgetTester tester,
    Editor editor,
  ) async {
    editor.togglePreview();
    await tester.pump();
    await settle(tester);
    await tester.pump(const Duration(milliseconds: 500));
    final view = find.byType(MarkdownPreviewBlocView);
    final list = find.descendant(of: view, matching: find.byType(Scrollable));
    return (view, tester.state<ScrollableState>(list.first).position);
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
    final (view, position) = await showPreview(tester, editor);
    expect(editor.isTextShown, isFalse);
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

  testNote('the preview has a reader\'s keys: a row, a page and its ends, and '
      'no arrow takes the keys away from it', (tester) async {
    final (editor, _) = await mount(tester, 'long');
    final (view, position) = await showPreview(tester, editor);
    final keys = FocusManager.instance.primaryFocus;
    bool shows(int line) => find
        .descendant(
          of: view,
          matching: find.textContaining('line $line of', findRichText: true),
        )
        .hitTestable()
        .evaluate()
        .isNotEmpty;
    Future<void> press2(LogicalKeyboardKey key, LogicalKeyboardKey held) async {
      await tester.sendKeyDownEvent(held, platform: 'macos');
      await press(tester, key);
      await tester.sendKeyUpEvent(held, platform: 'macos');
    }

    await press2(LogicalKeyboardKey.arrowDown, LogicalKeyboardKey.metaLeft);
    expect(position.pixels, position.maxScrollExtent);
    expect(shows(199), isTrue);
    await press2(LogicalKeyboardKey.arrowUp, LogicalKeyboardKey.metaLeft);
    expect(position.pixels, position.minScrollExtent);
    expect(shows(0), isTrue);

    final font = tester.widget<Text>(
      find.descendant(of: view, matching: find.byType(Text)).first,
    );
    final row = font.textSpan!.style!.fontSize! * MarkdownConstants.lineHeight;
    final page = position.viewportDimension - row;
    await press(tester, LogicalKeyboardKey.arrowDown);
    await press(tester, LogicalKeyboardKey.arrowDown);
    expect(position.pixels, moreOrLessEquals(2 * row));
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(position.pixels, moreOrLessEquals(row));
    await press(tester, LogicalKeyboardKey.space);
    expect(position.pixels, moreOrLessEquals(row + page));
    await press2(LogicalKeyboardKey.space, LogicalKeyboardKey.shiftLeft);
    expect(position.pixels, moreOrLessEquals(row));
    for (final key in [
      LogicalKeyboardKey.arrowLeft,
      LogicalKeyboardKey.arrowRight,
    ]) {
      await press(tester, key);
      expect(position.pixels, moreOrLessEquals(row));
    }
    await press(tester, LogicalKeyboardKey.end);
    expect(shows(199), isTrue);
    await press(tester, LogicalKeyboardKey.home);
    expect(shows(0), isTrue);

    tester.widget<MarkdownBar>(find.byType(MarkdownBar)).onScrollToBottom!();
    await tester.pump();
    await settle(tester);
    expect(shows(199), isTrue);

    expect(FocusManager.instance.primaryFocus, same(keys));
    expect(rows.offset, 0);
    expect(
      find.semantics.byFlag(SemanticsFlag.isFocused),
      findsNothing,
      reason: 'the whole preview is no control',
    );
  });

  testNote('a click in the preview, which its text takes the keys with, leaves '
      'the reader\'s as they are', (tester) async {
    final (editor, _) = await mount(tester, 'long');
    final (view, position) = await showPreview(tester, editor);
    final keys = FocusManager.instance.primaryFocus;

    await tester.tapAt(
      tester.getTopLeft(view) + const Offset(300, 100),
      kind: PointerDeviceKind.mouse,
    );
    // It is one click once it can be no double one.
    await tester.pump(kDoubleTapTimeout);
    await settle(tester);
    final now = FocusManager.instance.primaryFocus;
    expect(now, isNot(same(keys)));
    expect(now!.ancestors, contains(keys));

    final start = position.pixels;
    await press(tester, LogicalKeyboardKey.arrowDown);
    final row = position.pixels - start;
    expect(row, greaterThan(0));
    await press(tester, LogicalKeyboardKey.space);
    // A page leaves one row of the last in sight.
    expect(
      position.pixels - start,
      moreOrLessEquals(position.viewportDimension),
    );
    await press(tester, LogicalKeyboardKey.home);
    expect(position.pixels, position.minScrollExtent);
    expect(FocusManager.instance.primaryFocus, same(now));
  });

  testNote('⌃O in a list breaks the line, and the caret is not in a marker', (
    tester,
  ) async {
    final (editor, text) = await mount(tester, 'items');
    text.selection = const CodeLineSelection.collapsed(index: 0, offset: 5);

    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.controlLeft,
      platform: 'macos',
    );
    await press(tester, LogicalKeyboardKey.keyO);
    await tester.sendKeyUpEvent(
      LogicalKeyboardKey.controlLeft,
      platform: 'macos',
    );

    expect(editor.text, '- one\n two\n- three');
    expect(text.selection.extentIndex, 0);
    expect(text.selection.extentOffset, 5);
  });

  testNote('⌘B after a third click makes that paragraph bold and leaves the '
      'next one alone', (tester) async {
    final (editor, text) = await mount(tester, 'items');
    text.selection = const CodeLineSelection(
      baseIndex: 0,
      baseOffset: 0,
      extentIndex: 1,
      extentOffset: 0,
    );

    await tester.sendKeyDownEvent(
      LogicalKeyboardKey.metaLeft,
      platform: 'macos',
    );
    await press(tester, LogicalKeyboardKey.keyB);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.metaLeft, platform: 'macos');

    expect(editor.text, '**- one two**\n- three');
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
