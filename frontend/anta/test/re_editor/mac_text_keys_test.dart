import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'support/editor_test_support.dart';

/// The keys of a text that behaves as a Mac's ([CodeEditor.macText]): the
/// commands the system names for a key nobody took, the page keys, ⌃K and
/// ⌃Y, and the edges of the drawn row. The same keys without it are the last
/// group.
void main() {
  setUpAll(resolveForkAsMac);

  const text =
      'one two three\n'
      'four five six\n'
      'seven eight nine';

  /// The road of a key no shortcut took: the engine names what the system's
  /// key bindings make of it.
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

  Future<void> press(
    WidgetTester tester,
    LogicalKeyboardKey key, {
    bool shift = false,
    bool meta = false,
    bool alt = false,
    bool control = false,
  }) async {
    final held = [
      if (shift) LogicalKeyboardKey.shiftLeft,
      if (meta) LogicalKeyboardKey.metaLeft,
      if (alt) LogicalKeyboardKey.altLeft,
      if (control) LogicalKeyboardKey.controlLeft,
    ];
    for (final modifier in held) {
      await tester.sendKeyDownEvent(modifier, platform: 'macos');
    }
    await tester.sendKeyEvent(key, platform: 'macos');
    for (final modifier in held.reversed) {
      await tester.sendKeyUpEvent(modifier, platform: 'macos');
    }
    await settle(tester);
  }

  void putCaret(MacEditor editor, int index, int offset) {
    editor.controller.selection = CodeLineSelection.collapsed(
      index: index,
      offset: offset,
    );
  }

  String after(MacEditor editor) => described(editor.controller.selection);

  group('each selector', () {
    // The caret is before "five".
    const moves = {
      'moveLeft:': '1:4-1:4',
      'moveBackward:': '1:4-1:4',
      'moveRight:': '1:6-1:6',
      'moveForward:': '1:6-1:6',
      'moveUp:': '0:5-0:5',
      'moveDown:': '2:5-2:5',
      'moveLeftAndModifySelection:': '1:5-1:4',
      'moveBackwardAndModifySelection:': '1:5-1:4',
      'moveRightAndModifySelection:': '1:5-1:6',
      'moveForwardAndModifySelection:': '1:5-1:6',
      'moveUpAndModifySelection:': '1:5-0:5',
      'moveDownAndModifySelection:': '1:5-2:5',
      'moveWordLeft:': '1:0-1:0',
      'moveWordBackward:': '1:0-1:0',
      'moveWordRight:': '1:9-1:9',
      'moveWordForward:': '1:9-1:9',
      'moveWordLeftAndModifySelection:': '1:5-1:0',
      'moveWordBackwardAndModifySelection:': '1:5-1:0',
      'moveWordRightAndModifySelection:': '1:5-1:9',
      'moveWordForwardAndModifySelection:': '1:5-1:9',
      'moveToLeftEndOfLine:': '1:0-1:0',
      'moveToBeginningOfLine:': '1:0-1:0',
      'moveToRightEndOfLine:': '1:13-1:13',
      'moveToEndOfLine:': '1:13-1:13',
      'moveToLeftEndOfLineAndModifySelection:': '1:5-1:0',
      'moveToBeginningOfLineAndModifySelection:': '1:5-1:0',
      'moveToRightEndOfLineAndModifySelection:': '1:5-1:13',
      'moveToEndOfLineAndModifySelection:': '1:5-1:13',
      'moveToBeginningOfParagraph:': '1:0-1:0',
      'moveToEndOfParagraph:': '1:13-1:13',
      'moveToBeginningOfParagraphAndModifySelection:': '1:5-1:0',
      'moveToEndOfParagraphAndModifySelection:': '1:5-1:13',
      'moveParagraphBackwardAndModifySelection:': '1:5-1:0',
      'moveParagraphForwardAndModifySelection:': '1:5-1:13',
      'moveToBeginningOfDocument:': '0:0-0:0',
      'moveToEndOfDocument:': '2:16-2:16',
      'moveToBeginningOfDocumentAndModifySelection:': '1:5-0:0',
      'moveToEndOfDocumentAndModifySelection:': '1:5-2:16',
      'scrollPageUp:': '1:5-1:5',
      'scrollPageDown:': '1:5-1:5',
      'pageUp:': '0:0-0:0',
      'pageDown:': '2:16-2:16',
      'pageUpAndModifySelection:': '1:5-0:0',
      'pageDownAndModifySelection:': '1:5-2:16',
    };
    for (final MapEntry(key: selector, value: expected) in moves.entries) {
      testWidgets('$selector moves the caret and writes nothing', (
        tester,
      ) async {
        final editor = await pumpMacEditor(tester, text: text);
        putCaret(editor, 1, 5);

        await select(tester, selector);

        expect(after(editor), expected);
        expect(editor.controller.text, text);
      });
    }

    const edits = {
      'deleteBackward:': 'fourfive six',
      'deleteBackwardByDecomposingPreviousCharacter:': 'fourfive six',
      'deleteForward:': 'four ive six',
      'deleteWordBackward:': 'five six',
      'deleteWordForward:': 'four  six',
      'deleteToBeginningOfLine:': 'five six',
      'deleteToBeginningOfParagraph:': 'five six',
      'deleteToEndOfParagraph:': 'four ',
      // What inserts has come as typing by the time its name does.
      'insertNewlineIgnoringFieldEditor:': 'four five six',
      'insertLineBreak:': 'four five six',
      'transpose:': 'fourf ive six',
      'yank:': 'four five six',
      'noSuchThing:': 'four five six',
    };
    for (final MapEntry(key: selector, value: expected) in edits.entries) {
      testWidgets('$selector makes one step of its own', (tester) async {
        final editor = await pumpMacEditor(tester, text: text);
        putCaret(editor, 1, 5);

        await select(tester, selector);

        expect(
          editor.controller.text,
          'one two three\n$expected\nseven eight nine',
        );
        editor.controller.undo();
        expect(editor.controller.text, text);
        // The clean-up of the undo's own reveal.
        await settle(tester);
      });
    }

    testWidgets('but a Return with Option or Control is one line break, and '
        'the keypad\'s with it', (tester) async {
      for (final key in [
        LogicalKeyboardKey.enter,
        LogicalKeyboardKey.numpadEnter,
      ]) {
        for (final (alt, control) in const [(true, false), (false, true)]) {
          final editor = await pumpMacEditor(tester, text: text);
          putCaret(editor, 1, 5);

          await press(tester, key, alt: alt, control: control);

          expect(
            editor.controller.text,
            'one two three\nfour \nfive six\nseven eight nine',
          );
        }
      }
    });

    testWidgets('⌃O breaks the line after the caret, in one step', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: text);
      putCaret(editor, 1, 5);

      await press(tester, LogicalKeyboardKey.keyO, control: true);

      const broken = 'one two three\nfour \nfive six\nseven eight nine';
      expect(editor.controller.text, broken);
      expect(after(editor), '1:5-1:5');
      editor.controller.undo();
      expect(editor.controller.text, text);
      await settle(tester);
    });

    testWidgets('and a paragraph at its edge goes on with the next one', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: text);
      putCaret(editor, 1, 5);

      await select(tester, 'moveParagraphForwardAndModifySelection:');
      await select(tester, 'moveParagraphForwardAndModifySelection:');
      expect(after(editor), '1:5-2:16');

      putCaret(editor, 1, 0);
      await select(tester, 'moveParagraphBackwardAndModifySelection:');
      expect(after(editor), '1:0-0:0');
    });

    testWidgets('waits while an input method composes', (tester) async {
      final editor = await pumpMacEditor(tester, text: text);
      putCaret(editor, 1, 5);
      editor.controller.composing = const TextRange(start: 0, end: 4);

      for (final selector in ['deleteToEndOfParagraph:', 'moveForward:']) {
        await select(tester, selector);
      }

      expect(editor.controller.text, text);
      expect(after(editor), '1:5-1:5');
      editor.controller.composing = TextRange.empty;
    });

    testWidgets('that moves the caret brings it into view', (tester) async {
      final editor = await pumpMacEditor(
        tester,
        text: List.generate(60, (i) => 'line $i').join('\n'),
      );
      putCaret(editor, 30, 2);
      editor.controller.makeCursorVisible();
      await settle(tester);
      editor.scroll.verticalScroller.jumpTo(0);
      await settle(tester);

      await select(tester, 'moveToEndOfParagraph:');

      expect(renderOfEditor(tester).displayedLineIndices, contains(30));
    });
  });

  // Three clicks on a paragraph take its line break with it, so that the
  // selection ends where the next one begins.
  group('a paragraph taken with its line break', () {
    for (final (name, selection) in const [
      (
        'from its start',
        CodeLineSelection(
          baseIndex: 1,
          baseOffset: 0,
          extentIndex: 2,
          extentOffset: 0,
        ),
      ),
      (
        'from its end',
        CodeLineSelection(
          baseIndex: 2,
          baseOffset: 0,
          extentIndex: 1,
          extentOffset: 0,
        ),
      ),
    ]) {
      testWidgets('is what ⌘D deletes, and the next one is not, $name', (
        tester,
      ) async {
        final editor = await pumpMacEditor(tester, text: text);
        editor.controller.selection = selection;

        await press(tester, LogicalKeyboardKey.keyD, meta: true);

        expect(editor.controller.text, 'one two three\nseven eight nine');
        expect(after(editor), '1:0-1:0');
        editor.controller.undo();
        expect(editor.controller.text, text);
        await settle(tester);
      });

      testWidgets('is what ⌥↑ and ⌥↓ move, over and over, $name', (
        tester,
      ) async {
        final editor = await pumpMacEditor(tester, text: text);
        editor.controller.selection = selection;

        await press(tester, LogicalKeyboardKey.arrowUp, alt: true);
        expect(
          editor.controller.text,
          'four five six\none two three\nseven eight nine',
        );
        expect(editor.controller.selectedText, 'four five six');
        for (var i = 0; i < 2; i++) {
          await press(tester, LogicalKeyboardKey.arrowDown, alt: true);
        }
        expect(
          editor.controller.text,
          'one two three\nseven eight nine\nfour five six',
        );
        expect(editor.controller.selectedText, 'four five six');
      });
    }

    testWidgets('that is empty is one too', (tester) async {
      final editor = await pumpMacEditor(tester, text: 'one\n\ntwo');
      editor.controller.selection = const CodeLineSelection(
        baseIndex: 1,
        baseOffset: 0,
        extentIndex: 2,
        extentOffset: 0,
      );

      await press(tester, LogicalKeyboardKey.keyD, meta: true);

      expect(editor.controller.text, 'one\ntwo');
    });

    testWidgets('and several of them, but a line the selection goes into '
        'stays with it', (tester) async {
      final editor = await pumpMacEditor(tester, text: text);
      editor.controller.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 4,
        extentIndex: 2,
        extentOffset: 0,
      );
      await press(tester, LogicalKeyboardKey.keyD, meta: true);
      expect(editor.controller.text, 'seven eight nine');

      editor.controller.undo();
      await settle(tester);
      editor.controller.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 4,
        extentIndex: 1,
        extentOffset: 1,
      );
      await press(tester, LogicalKeyboardKey.keyD, meta: true);
      expect(editor.controller.text, 'seven eight nine');
    });
  });

  group('a page', () {
    // Paragraphs of several rows, which the scroll offset counts at one row
    // each while they are out of sight.
    final long = [
      for (var i = 0; i < 40; i++)
        '$i ${'word ' * (i.isEven ? 3 : 24)}'.trimRight(),
    ].join('\n');

    /// The global rects of the first character of every line shown whole.
    Map<int, double> tops(WidgetTester tester) {
      final render = renderOfEditor(tester);
      return {
        for (final index in render.displayedLineIndices)
          index: render.rectsOf(index, 0, 1).first.top,
      };
    }

    /// How far the text has gone up between [before] and now.
    double moved(WidgetTester tester, Map<int, double> before) {
      final now = tops(tester);
      final common = before.keys.where(now.containsKey);
      expect(common, isNotEmpty, reason: 'a row stays for the eye');
      return before[common.first]! - now[common.first]!;
    }

    testWidgets('is what is seen less one row, down and up again', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: long);
      putCaret(editor, 0, 1);
      final row = renderOfEditor(tester).lineHeight;

      for (var i = 0; i < 3; i++) {
        final before = tops(tester);
        await press(tester, LogicalKeyboardKey.pageDown);
        expect(moved(tester, before), moreOrLessEquals(280 - row));
      }
      for (var i = 0; i < 2; i++) {
        final before = tops(tester);
        await press(tester, LogicalKeyboardKey.pageUp);
        expect(moved(tester, before), moreOrLessEquals(row - 280));
      }

      expect(after(editor), '0:1-0:1', reason: 'the caret stays');
    });

    testWidgets('comes twice where the key does before a frame is drawn', (
      tester,
    ) async {
      final keys = [
        ...List.filled(5, LogicalKeyboardKey.pageDown),
        ...List.filled(2, LogicalKeyboardKey.pageUp),
      ];
      await pumpMacEditor(tester, text: long);
      for (final key in keys) {
        await press(tester, key);
      }
      final apart = tops(tester);
      await teardownEditor(tester);

      await pumpMacEditor(tester, text: long);
      for (final key in keys) {
        await tester.sendKeyEvent(key, platform: 'macos');
      }
      await settle(tester);

      expect(tops(tester), apart);
    });

    testWidgets('ends at the text\'s end and at its top, and stays there', (
      tester,
    ) async {
      final editor = await pumpMacEditor(
        tester,
        text: long,
        padding: const EdgeInsets.only(top: 16, bottom: 72),
      );
      final position = editor.scroll.verticalScroller.position;
      final heard = <double>[];
      position.addListener(() => heard.add(position.pixels));

      for (var i = 0; i < 40; i++) {
        await press(tester, LogicalKeyboardKey.pageDown);
      }
      expect(position.pixels, position.maxScrollExtent);
      expect(
        heard.last,
        moreOrLessEquals(position.pixels),
        reason: 'the scroll rail is told where it ends',
      );
      expect(renderOfEditor(tester).displayedLineIndices.last, 39);
      expect(
        renderOfEditor(
          tester,
        ).rectsOf(39, 0, long.split('\n').last.length).last.bottom,
        moreOrLessEquals(280 - 72, epsilon: 1),
      );
      final end = tops(tester);
      await press(tester, LogicalKeyboardKey.pageDown);
      expect(tops(tester), end);

      for (var i = 0; i < 40; i++) {
        await press(tester, LogicalKeyboardKey.pageUp);
      }
      expect(position.pixels, 0);
      final top = tops(tester);
      await press(tester, LogicalKeyboardKey.pageUp);
      expect(tops(tester), top);
    });

    testWidgets('moves nothing where the text is shorter than the view', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: text);

      await press(tester, LogicalKeyboardKey.pageDown);

      expect(editor.scroll.verticalScroller.position.pixels, 0);
    });

    testWidgets('with Option takes the caret along, under the same x', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: long);
      putCaret(editor, 0, 3);
      await settle(tester);
      final row = renderOfEditor(tester).lineHeight;
      final from = renderOfEditor(tester).rectsOf(0, 3, 4).first;
      final before = tops(tester);

      await press(tester, LogicalKeyboardKey.pageDown, alt: true);

      expect(moved(tester, before), moreOrLessEquals(280 - row));
      final extent = editor.controller.selection.extent;
      expect(editor.controller.selection.isCollapsed, isTrue);
      final to = renderOfEditor(
        tester,
      ).rectsOf(extent.index, extent.offset, extent.offset + 1).first;
      expect(to.top, moreOrLessEquals(from.top, epsilon: 1));
      expect(to.left, moreOrLessEquals(from.left, epsilon: from.width));

      await press(tester, LogicalKeyboardKey.pageUp, alt: true);
      expect(after(editor), '0:3-0:3');
    });

    testWidgets('with Shift extends the selection, and at the end to it', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: long);
      putCaret(editor, 0, 3);

      await press(tester, LogicalKeyboardKey.pageDown, shift: true);
      final selection = editor.controller.selection;
      expect('${selection.baseIndex}:${selection.baseOffset}', '0:3');
      expect(selection.extentIndex, greaterThan(0));

      for (var i = 0; i < 40; i++) {
        await press(tester, LogicalKeyboardKey.pageDown, shift: true);
      }
      expect(after(editor), '0:3-39:${long.split('\n').last.length}');
      expect(renderOfEditor(tester).displayedLineIndices.last, 39);
    });

    testWidgets('works in a read-only text, and ⌃↓ and ⌃↑ are one too', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: long, readOnly: true);
      final position = editor.scroll.verticalScroller.position;

      await press(tester, LogicalKeyboardKey.pageDown);

      final page = position.pixels;
      expect(page, greaterThan(0));
      await press(tester, LogicalKeyboardKey.arrowUp, control: true);
      expect(position.pixels, 0);
      await press(tester, LogicalKeyboardKey.arrowDown, control: true);
      expect(position.pixels, page);
    });

    testWidgets('is not the list\'s around the editor', (tester) async {
      final around = ScrollController();
      addTearDown(around.dispose);
      final editor = await pumpMacEditor(
        tester,
        text: long,
        within: (editor) => SingleChildScrollView(
          controller: around,
          child: Column(children: [editor, const SizedBox(height: 3000)]),
        ),
      );

      await press(tester, LogicalKeyboardKey.pageDown);

      expect(around.offset, 0);
      expect(editor.scroll.verticalScroller.position.pixels, greaterThan(0));
    });
  });

  group('⌃K and ⌃Y', () {
    Future<void> kill(WidgetTester tester) =>
        press(tester, LogicalKeyboardKey.keyK, control: true);
    Future<void> yank(WidgetTester tester) =>
        press(tester, LogicalKeyboardKey.keyY, control: true);

    testWidgets('take the rest, then the break, and put it back as one', (
      tester,
    ) async {
      final clipboard = <Object?>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method.startsWith('Clipboard')) clipboard.add(call.method);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final editor = await pumpMacEditor(tester, text: text);
      putCaret(editor, 0, 3);

      await kill(tester);
      expect(editor.controller.text, 'one\nfour five six\nseven eight nine');
      await kill(tester);
      expect(editor.controller.text, 'onefour five six\nseven eight nine');
      await kill(tester);
      expect(editor.controller.text, 'one\nseven eight nine');

      putCaret(editor, 1, 16);
      await yank(tester);
      expect(
        editor.controller.text,
        'one\nseven eight nine two three\nfour five six',
      );
      expect(after(editor), '2:13-2:13');
      editor.controller.undo();
      expect(editor.controller.text, 'one\nseven eight nine');
      expect(clipboard, isEmpty);
      await settle(tester);
    });

    testWidgets('begin another piece where the caret has moved since', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: text);
      putCaret(editor, 0, 3);
      await kill(tester);
      putCaret(editor, 1, 4);
      await kill(tester);

      await yank(tester);
      await yank(tester);

      expect(
        editor.controller.text,
        'one\nfour five six five six\nseven eight nine',
      );
    });

    testWidgets('take a selection as one, and nothing at the text\'s end', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: text);
      editor.controller.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 3,
        extentIndex: 1,
        extentOffset: 4,
      );
      await kill(tester);
      expect(editor.controller.text, 'one five six\nseven eight nine');

      putCaret(editor, 1, 16);
      await kill(tester);
      expect(editor.controller.text, 'one five six\nseven eight nine');

      await yank(tester);
      expect(
        editor.controller.text,
        'one five six\nseven eight nine two three\nfour',
      );
    });

    testWidgets('say that the text put back is no paste', (tester) async {
      final editor = await pumpMacEditor(tester, text: text);
      putCaret(editor, 0, 3);
      await kill(tester);
      final seen = <bool>[];
      editor.controller.addListener(
        () => seen.add(editor.controller.isRestoringHistory),
      );

      await yank(tester);

      expect(seen, contains(true));
      expect(editor.controller.isRestoringHistory, isFalse);
    });
  });

  group('the drawn row\'s edge', () {
    // Ten of the test font's characters to a row of the narrow editor.
    const width = kTestFontSize * 10.5;
    const wrapped = '  aaaa bbb cccc ddd eeee fff';

    testWidgets('stops ⌘← and ⌘→ in a wrapped paragraph', (tester) async {
      final editor = await pumpMacEditor(tester, text: wrapped, width: width);
      putCaret(editor, 0, 18);

      await press(tester, LogicalKeyboardKey.arrowRight, meta: true);
      final rowEnd = editor.controller.selection.extentOffset;
      expect(rowEnd, inExclusiveRange(18, wrapped.length));
      await press(tester, LogicalKeyboardKey.arrowRight, meta: true);
      expect(editor.controller.selection.extentOffset, rowEnd);

      await press(tester, LogicalKeyboardKey.arrowLeft, meta: true);
      final rowStart = editor.controller.selection.extentOffset;
      expect(rowStart, inExclusiveRange(0, 18));
      expect(
        renderOfEditor(tester).rectsOf(0, rowStart, rowStart + 1).first.left,
        0,
        reason: 'the caret is at the left edge',
      );
      await press(tester, LogicalKeyboardKey.arrowLeft, meta: true);
      expect(editor.controller.selection.extentOffset, rowStart);

      await press(
        tester,
        LogicalKeyboardKey.arrowRight,
        meta: true,
        shift: true,
      );
      expect(after(editor), '0:$rowStart-0:$rowEnd');
    });

    testWidgets('on the first row is the indentation, then the line\'s', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: wrapped, width: width);
      putCaret(editor, 0, 5);

      await press(tester, LogicalKeyboardKey.arrowLeft, meta: true);
      expect(after(editor), '0:2-0:2');
      await press(tester, LogicalKeyboardKey.arrowLeft, meta: true);
      expect(after(editor), '0:0-0:0');
    });

    testWidgets('is where ⌘⌫ stops, and then it goes on', (tester) async {
      final editor = await pumpMacEditor(tester, text: wrapped, width: width);
      putCaret(editor, 0, 18);
      await press(tester, LogicalKeyboardKey.arrowLeft, meta: true);
      final rowStart = editor.controller.selection.extentOffset;
      putCaret(editor, 0, 18);

      await press(tester, LogicalKeyboardKey.backspace, meta: true);
      expect(editor.controller.text, wrapped.replaceRange(rowStart, 18, ''));
      expect(after(editor), '0:$rowStart-0:$rowStart');

      await press(tester, LogicalKeyboardKey.backspace, meta: true);
      expect(
        editor.controller.text,
        wrapped.replaceRange(rowStart - 1, 18, ''),
      );
      editor.controller
        ..undo()
        ..undo();
      expect(editor.controller.text, wrapped);
      await settle(tester);
    });

    testWidgets('is that of the text as it is, though no frame has shown it '
        'yet', (tester) async {
      final editor = await pumpMacEditor(tester, text: wrapped, width: width);
      putCaret(editor, 0, wrapped.length);
      // The letters go on into a row of their own.
      editor.controller.replaceSelection('fffffff');
      final longer = editor.controller.text;
      await press(tester, LogicalKeyboardKey.backspace, meta: true);
      expect(editor.controller.text, longer.substring(0, wrapped.length - 3));

      putCaret(editor, 0, editor.controller.text.length);
      editor.controller.applyNewLine();
      editor.controller.replaceSelection('new');
      await press(tester, LogicalKeyboardKey.backspace, meta: true);
      expect(
        editor.controller.text,
        '${longer.substring(0, wrapped.length - 3)}\n',
      );
      expect(after(editor), '1:0-1:0');
    });

    testWidgets('leaves ⌃A, ⌃E and ⌃K the paragraph\'s', (tester) async {
      final editor = await pumpMacEditor(tester, text: wrapped, width: width);
      putCaret(editor, 0, 18);

      await select(tester, 'moveToEndOfParagraph:');
      expect(after(editor), '0:${wrapped.length}-0:${wrapped.length}');
      await select(tester, 'moveToBeginningOfParagraph:');
      expect(after(editor), '0:2-0:2');
      putCaret(editor, 0, 18);
      await select(tester, 'deleteToEndOfParagraph:');
      expect(editor.controller.text, wrapped.substring(0, 18));
    });

    testWidgets('counts a hanging marker to the first row', (tester) async {
      const item = '- aaaa bbb cccc ddd eeee';
      final editor = await pumpMacEditor(
        tester,
        text: item,
        width: width,
        spanBuilder:
            ({
              required context,
              required index,
              required codeLine,
              required textSpan,
              required style,
            }) => CodeHangingTextSpan(
              hangingChars: 2,
              style: style,
              children: [
                TextSpan(text: codeLine.text.substring(0, 2)),
                TextSpan(text: codeLine.text.substring(2)),
              ],
            ),
      );
      putCaret(editor, 0, 4);
      await press(tester, LogicalKeyboardKey.arrowLeft, meta: true);
      expect(after(editor), '0:0-0:0');

      putCaret(editor, 0, 13);
      await press(tester, LogicalKeyboardKey.arrowLeft, meta: true);
      final rowStart = editor.controller.selection.extentOffset;
      expect(rowStart, inExclusiveRange(2, 13));
      expect(
        renderOfEditor(tester).rectsOf(0, rowStart, rowStart + 1).first.left,
        greaterThan(0),
        reason: 'under the text, not under the marker',
      );
    });

    testWidgets('and the paragraph\'s are the logical ones, right to left', (
      tester,
    ) async {
      const hebrew = 'שלום לכולם';
      final editor = await pumpMacEditor(tester, text: hebrew);
      putCaret(editor, 0, 5);

      await press(tester, LogicalKeyboardKey.arrowRight, meta: true);
      expect(after(editor), '0:10-0:10');
      await press(tester, LogicalKeyboardKey.arrowLeft, meta: true);
      expect(after(editor), '0:0-0:0');
      putCaret(editor, 0, 5);
      await select(tester, 'deleteToEndOfParagraph:');
      expect(editor.controller.text, 'שלום ');
      await press(tester, LogicalKeyboardKey.keyY, control: true);
      expect(editor.controller.text, hebrew);
    });
  });

  group('a read-only text', () {
    testWidgets('moves and selects by the system\'s keys, and writes nothing', (
      tester,
    ) async {
      final editor = await pumpMacEditor(tester, text: text, readOnly: true);
      putCaret(editor, 1, 5);

      await press(tester, LogicalKeyboardKey.keyE, control: true);
      expect(after(editor), '1:13-1:13');
      await press(tester, LogicalKeyboardKey.keyA, control: true);
      expect(after(editor), '1:0-1:0');
      await press(tester, LogicalKeyboardKey.keyN, control: true, shift: true);
      expect(after(editor), '1:0-2:0');

      for (final (key, control, alt, shift, expected) in const [
        (LogicalKeyboardKey.keyF, true, true, false, '1:9-1:9'),
        (LogicalKeyboardKey.keyB, true, true, false, '1:0-1:0'),
        (LogicalKeyboardKey.keyF, true, true, true, '1:5-1:9'),
        (LogicalKeyboardKey.keyB, true, true, true, '1:5-1:0'),
        (LogicalKeyboardKey.arrowUp, false, true, true, '1:5-1:0'),
        (LogicalKeyboardKey.arrowDown, false, true, true, '1:5-1:13'),
        (LogicalKeyboardKey.arrowLeft, true, false, false, '1:0-1:0'),
        (LogicalKeyboardKey.arrowRight, true, false, false, '1:13-1:13'),
        (LogicalKeyboardKey.arrowLeft, true, false, true, '1:5-1:0'),
        (LogicalKeyboardKey.arrowRight, true, false, true, '1:5-1:13'),
      ]) {
        putCaret(editor, 1, 5);
        await press(tester, key, control: control, alt: alt, shift: shift);
        expect(after(editor), expected, reason: '${key.debugName} $shift');
      }

      for (final key in [
        LogicalKeyboardKey.keyK,
        LogicalKeyboardKey.keyY,
        LogicalKeyboardKey.keyO,
      ]) {
        await press(tester, key, control: true);
      }
      await press(tester, LogicalKeyboardKey.backspace, meta: true);
      expect(editor.controller.text, text);
    });
  });

  group('⌃⇥', () {
    Future<List<FocusNode>> between(WidgetTester tester, bool readOnly) async {
      final nodes = [FocusNode(), FocusNode()];
      addTearDown(() {
        for (final node in nodes) {
          node.dispose();
        }
      });
      final editor = await pumpMacEditor(
        tester,
        text: text,
        readOnly: readOnly,
        within: (editor) => Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton(
              focusNode: nodes[0],
              onPressed: () {},
              child: const Text('before'),
            ),
            editor,
            TextButton(
              focusNode: nodes[1],
              onPressed: () {},
              child: const Text('after'),
            ),
          ],
        ),
      );
      editor.controller.selection = const CodeLineSelection(
        baseIndex: 1,
        baseOffset: 0,
        extentIndex: 1,
        extentOffset: 4,
      );
      return [nodes[0], editor.focusNode, nodes[1]];
    }

    testWidgets('leaves the text for the next control and the one before', (
      tester,
    ) async {
      final [before, editor, after] = await between(tester, false);

      await select(tester, 'selectNextKeyView:');
      expect(after.hasFocus, isTrue);
      await press(tester, LogicalKeyboardKey.tab, shift: true);
      expect(editor.hasFocus, isTrue);
      final controller = tester
          .widget<CodeEditor>(find.byType(CodeEditor))
          .controller!;
      expect(described(controller.selection), '1:0-1:4');
      expect(controller.text, text);

      await select(tester, 'selectPreviousKeyView:');
      expect(before.hasFocus, isTrue);
    });

    testWidgets('does so in a read-only text', (tester) async {
      final [before, editor, after] = await between(tester, true);

      await press(tester, LogicalKeyboardKey.tab, control: true);
      expect(after.hasFocus, isTrue);
      editor.requestFocus();
      await settle(tester);
      await press(tester, LogicalKeyboardKey.tab, control: true, shift: true);
      expect(before.hasFocus, isTrue);
    });
  });

  group('without it', () {
    testWidgets('no selector but Escape\'s is answered', (tester) async {
      final editor = await pumpMacEditor(tester, text: text, macText: false);
      putCaret(editor, 1, 5);

      for (final selector in [
        'moveToEndOfParagraph:',
        'deleteToEndOfParagraph:',
        'pageDown:',
        'selectNextKeyView:',
      ]) {
        await select(tester, selector);
      }

      expect(after(editor), '1:5-1:5');
      expect(editor.controller.text, text);
      expect(editor.focusNode.hasFocus, isTrue);
    });

    testWidgets('⌘← goes to the line\'s edge and ⌘⌫ takes all before', (
      tester,
    ) async {
      const wrapped = 'aaaa bbb cccc ddd eeee fff';
      final editor = await pumpMacEditor(
        tester,
        text: wrapped,
        width: kTestFontSize * 10.5,
        macText: false,
      );
      putCaret(editor, 0, 18);

      await press(tester, LogicalKeyboardKey.arrowRight, meta: true);
      expect(after(editor), '0:26-0:26');
      putCaret(editor, 0, 18);
      await press(tester, LogicalKeyboardKey.backspace, meta: true);
      expect(editor.controller.text, wrapped.substring(18));
    });
  });
}
