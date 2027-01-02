import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'support/editor_test_support.dart';

/// What the mouse does to a text that behaves as a Mac's
/// ([CodeEditor.macText]): runs of one, two and three clicks, the drags after
/// them, Shift, the time between two clicks, and the secondary click. The
/// clicks of every other desktop are the last group.
///
/// Time is the test's own through [debugClickClock]: the run is counted on a
/// clock of the machine, which the binding does not fake.
void main() {
  setUpAll(resolveForkAsMac);

  const text =
      'one two three\n'
      'four five six\n'
      '\n'
      'seven eight\n'
      'nine ten';

  var now = Duration.zero;
  setUp(() {
    now = const Duration(seconds: 5);
    debugClickClock = () => now;
  });
  tearDown(() => debugClickClock = null);

  /// Presses at [place], [after] the last press, and lets go unless [hold].
  Future<TestGesture> press(
    WidgetTester tester,
    Offset place, {
    Duration after = const Duration(milliseconds: 120),
    int buttons = kPrimaryButton,
    bool hold = false,
  }) async {
    now += after;
    final gesture = await tester.startGesture(
      place,
      kind: PointerDeviceKind.mouse,
      buttons: buttons,
    );
    await tester.pump(const Duration(milliseconds: 20));
    if (!hold) {
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 20));
    }
    return gesture;
  }

  Future<void> run(WidgetTester tester, Offset place, int clicks) async {
    now += const Duration(seconds: 2);
    for (var i = 0; i < clicks; i++) {
      await press(tester, place);
    }
  }

  group('a run of clicks', () {
    testWidgets('places the caret, takes the word, then the paragraph with '
        'its line break, and begins again', (tester) async {
      final e = await pumpMacEditor(tester, text: text);
      final place = characterAt(tester, 1, 6);
      final seen = <String>[];
      now += const Duration(seconds: 2);
      for (var i = 0; i < 5; i++) {
        await press(tester, place);
        seen.add(described(e.controller.selection));
      }
      expect(seen[1], '1:5-1:9');
      expect(seen[2], '1:0-2:0');
      expect(e.controller.selectedText, 'five');
      expect(seen[0], anyOf('1:6-1:6', '1:7-1:7'));
      expect(seen[3], seen[0]);
      expect(seen[4], seen[1]);
      await teardownEditor(tester);
    });

    testWidgets('takes a line break with every paragraph but the last, and '
        'an empty one is its line break', (tester) async {
      final e = await pumpMacEditor(tester, text: text);
      await run(tester, characterAt(tester, 0, 5), 3);
      expect(e.controller.selectedText, 'one two three\n');
      await run(tester, characterAt(tester, 4, 1), 3);
      expect(described(e.controller.selection), '4:0-4:8');
      expect(e.controller.selectedText, 'nine ten');
      final above = characterAt(tester, 1, 0);
      final below = characterAt(tester, 3, 0);
      await run(tester, Offset(above.dx, (above.dy + below.dy) / 2), 3);
      expect(e.controller.selectedText, '\n');
      await teardownEditor(tester);
    });

    testWidgets('takes a paragraph of several rows whole, wherever in it the '
        'click is, and nothing scrolls', (tester) async {
      final long = List.filled(60, 'word').join(' ');
      final e = await pumpMacEditor(tester, text: 'first\n$long\nlast');
      final place = characterAt(tester, 1, 40);
      await run(tester, place, 3);
      expect(described(e.controller.selection), '1:0-2:0');
      expect(pixelsOf(e.scroll), 0);
      await teardownEditor(tester);
    });

    testWidgets('may take 500 ms from one click to the next, and no longer', (
      tester,
    ) async {
      final e = await pumpMacEditor(tester, text: text);
      final place = characterAt(tester, 1, 6);
      const quick = Duration(milliseconds: 499);
      await press(tester, place, after: const Duration(seconds: 2));
      await press(tester, place, after: quick);
      expect(e.controller.selectedText, 'five');
      await press(tester, place, after: quick);
      expect(described(e.controller.selection), '1:0-2:0');

      await press(tester, place, after: const Duration(seconds: 2));
      await press(tester, place, after: kMacClickInterval);
      expect(e.controller.selection.isCollapsed, isTrue);
      await teardownEditor(tester);
    });

    testWidgets('ends where the next one is somewhere else, and with a drag', (
      tester,
    ) async {
      final e = await pumpMacEditor(tester, text: text);
      await run(tester, characterAt(tester, 1, 6), 2);
      await press(tester, characterAt(tester, 3, 1));
      expect(e.controller.selection.isCollapsed, isTrue);
      expect(e.controller.selection.extentIndex, 3);

      final place = characterAt(tester, 0, 1);
      final drag = await press(
        tester,
        place,
        after: const Duration(seconds: 2),
        hold: true,
      );
      await drag.moveBy(const Offset(40, 0));
      await drag.moveBy(const Offset(20, 0));
      await tester.pump();
      expect(e.controller.selection.isCollapsed, isFalse);
      await drag.up();
      await press(tester, place);
      expect(e.controller.selection.isCollapsed, isTrue);
      await tester.pump(const Duration(milliseconds: 200));
      await teardownEditor(tester);
    });

    testWidgets('goes on over a slip of the hand, on any of its clicks', (
      tester,
    ) async {
      final e = await pumpMacEditor(tester, text: text);
      final place = characterAt(tester, 1, 6);
      final seen = <String>[];
      now += const Duration(seconds: 2);
      for (var i = 0; i < 3; i++) {
        final slip = await press(tester, place, hold: true);
        await slip.moveBy(const Offset(3, 0));
        await tester.pump(const Duration(milliseconds: 20));
        await slip.up();
        await tester.pump(const Duration(milliseconds: 20));
        seen.add(described(e.controller.selection));
      }
      expect(seen.skip(1), ['1:5-1:9', '1:0-2:0']);
      await teardownEditor(tester);
    });

    testWidgets('leaves nothing behind where a press was cancelled', (
      tester,
    ) async {
      final e = await pumpMacEditor(tester, text: text);
      final place = characterAt(tester, 1, 6);
      await press(tester, place, after: const Duration(seconds: 2));
      final cancelled = await press(tester, place, hold: true);
      expect(e.controller.selectedText, 'five');
      await cancelled.cancel();
      await tester.pump(const Duration(milliseconds: 20));
      await press(tester, place);
      expect(
        e.controller.selection.isCollapsed,
        isTrue,
        reason: 'a first click, not the third',
      );

      await press(tester, place);
      expect(e.controller.selectedText, 'five');
      await (await press(
        tester,
        place,
        after: const Duration(seconds: 2),
        hold: true,
      )).cancel();
      final drag = await press(tester, characterAt(tester, 3, 1), hold: true);
      await drag.moveBy(const Offset(3, 0));
      await drag.moveTo(characterAt(tester, 3, 3));
      await tester.pump();
      final dragged = e.controller.selection;
      expect((dragged.baseIndex, dragged.extentIndex), (3, 3));
      expect(dragged.baseOffset, anyOf(1, 2), reason: 'by the letter');
      await drag.up();
      await tester.pump(const Duration(milliseconds: 200));
      await teardownEditor(tester);
    });

    testWidgets('does not count a click that was taken', (tester) async {
      final taps = <CodeLinePosition>[];
      final e = await pumpMacEditor(
        tester,
        text: text,
        interceptor: CodeEditorTapInterceptor(
          shouldIntercept: (at) => at.index == 1 && at.offset >= 5,
          onTap: taps.add,
        ),
      );
      final before = e.controller.selection;
      await run(tester, characterAt(tester, 1, 6), 3);
      expect(taps, hasLength(3));
      expect(e.controller.selection, before);
      await teardownEditor(tester);
    });
  });

  group('the drag after it', () {
    testWidgets('goes on by the word, both ways, and keeps the one that was '
        'clicked', (tester) async {
      final e = await pumpMacEditor(tester, text: text);
      final place = characterAt(tester, 1, 6);
      await press(tester, place, after: const Duration(seconds: 2));
      final drag = await press(tester, place, hold: true);
      // The first movement only begins a drag.
      await drag.moveBy(const Offset(3, 0));
      final seen = <String>[];
      for (final to in [
        characterAt(tester, 1, 11),
        characterAt(tester, 3, 1),
        characterAt(tester, 1, 1),
        characterAt(tester, 0, 9),
        place,
      ]) {
        await drag.moveTo(to);
        await tester.pump();
        seen.add(described(e.controller.selection));
      }
      expect(seen, ['1:5-1:13', '1:5-3:5', '1:9-1:0', '1:9-0:8', '1:5-1:9']);
      await drag.up();
      await tester.pump(const Duration(milliseconds: 200));
      await teardownEditor(tester);
    });

    testWidgets('goes on by the paragraph, down and up', (tester) async {
      final e = await pumpMacEditor(tester, text: text);
      final place = characterAt(tester, 1, 6);
      await press(tester, place, after: const Duration(seconds: 2));
      await press(tester, place);
      final drag = await press(tester, place, hold: true);
      await drag.moveBy(const Offset(3, 0));
      final seen = <String>[];
      for (final to in [
        characterAt(tester, 3, 2),
        characterAt(tester, 4, 1),
        characterAt(tester, 0, 9),
        place,
      ]) {
        await drag.moveTo(to);
        await tester.pump();
        seen.add(described(e.controller.selection));
      }
      expect(seen, ['1:0-4:0', '1:0-4:8', '2:0-0:0', '1:0-2:0']);
      await drag.up();
      await tester.pump(const Duration(milliseconds: 200));
      await teardownEditor(tester);
    });

    testWidgets('past the bottom scrolls on, paragraph by paragraph', (
      tester,
    ) async {
      final e = await pumpMacEditor(
        tester,
        text: [for (var i = 0; i < 60; i++) 'line $i'].join('\n'),
      );
      final place = characterAt(tester, 2, 1);
      await press(tester, place, after: const Duration(seconds: 2));
      await press(tester, place);
      final drag = await press(tester, place, hold: true);
      await drag.moveTo(const Offset(30, 260));
      await drag.moveTo(const Offset(30, 340));
      for (var i = 0; i < 12; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      expect(pixelsOf(e.scroll), greaterThan(0));
      final selection = e.controller.selection;
      expect((selection.baseIndex, selection.baseOffset), (2, 0));
      expect(selection.extentIndex, greaterThan(18));
      expect(selection.extentOffset, 0);
      await drag.up();
      await tester.pump(const Duration(milliseconds: 200));
      await teardownEditor(tester);
    });
  });

  testWidgets('with Shift extends the selection to the place, then to the '
      'word\'s edge, then to the paragraph\'s, after it and before it', (
    tester,
  ) async {
    final e = await pumpMacEditor(tester, text: text);
    Future<List<String>> shifted(int index, int offset) async {
      e.controller.selection = const CodeLineSelection.collapsed(
        index: 1,
        offset: 5,
      );
      now += const Duration(seconds: 2);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      final place = characterAt(tester, index, offset);
      final seen = <String>[];
      for (var i = 0; i < 3; i++) {
        await press(tester, place);
        seen.add(described(e.controller.selection));
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      return seen;
    }

    final after = await shifted(3, 8);
    expect(after[0], startsWith('1:5-3:'));
    expect(after.skip(1), ['1:5-3:11', '1:5-4:0']);
    final before = await shifted(0, 5);
    expect(before[0], startsWith('1:5-0:'));
    expect(before.skip(1), ['1:5-0:4', '1:5-0:0']);
    await teardownEditor(tester);
  });

  group('a secondary click', () {
    testWidgets('selects the word under it before the menu opens', (
      tester,
    ) async {
      final toolbar = _Toolbar();
      final e = await pumpMacEditor(tester, text: text, toolbar: toolbar);
      e.controller.selection = const CodeLineSelection(
        baseIndex: 0,
        baseOffset: 0,
        extentIndex: 0,
        extentOffset: 3,
      );
      await press(tester, characterAt(tester, 1, 6), buttons: kSecondaryButton);
      expect(e.controller.selectedText, 'five');
      expect(toolbar.openedFor, ['five']);
      await teardownEditor(tester);
    });

    testWidgets('keeps the selection it is on', (tester) async {
      final toolbar = _Toolbar();
      final e = await pumpMacEditor(tester, text: text, toolbar: toolbar);
      const chosen = CodeLineSelection(
        baseIndex: 0,
        baseOffset: 4,
        extentIndex: 1,
        extentOffset: 9,
      );
      e.controller.selection = chosen;
      await press(tester, characterAt(tester, 1, 6), buttons: kSecondaryButton);
      expect(e.controller.selection, chosen);
      expect(toolbar.openedFor, ['two three\nfour five']);
      await teardownEditor(tester);
    });

    testWidgets('puts the caret where there is no word: in a gap, past a '
        'line\'s end, on an empty line', (tester) async {
      final toolbar = _Toolbar();
      final e = await pumpMacEditor(tester, text: text, toolbar: toolbar);
      final end = renderOfEditor(tester).rectsOf(3, 10, 11).single;
      final above = characterAt(tester, 1, 0);
      final below = characterAt(tester, 3, 0);
      for (final (place, line) in [
        (characterAt(tester, 1, 4), 1),
        (Offset(end.right + 60, end.center.dy), 3),
        (Offset(above.dx, (above.dy + below.dy) / 2), 2),
      ]) {
        e.controller.selection = const CodeLineSelection(
          baseIndex: 0,
          baseOffset: 0,
          extentIndex: 0,
          extentOffset: 3,
        );
        await press(tester, place, buttons: kSecondaryButton);
        expect(e.controller.selection.isCollapsed, isTrue);
        expect(e.controller.selection.extentIndex, line);
      }
      expect(toolbar.openedFor, hasLength(3));
      await teardownEditor(tester);
    });

    testWidgets('works in a text that is only read', (tester) async {
      final toolbar = _Toolbar();
      final e = await pumpMacEditor(
        tester,
        text: text,
        toolbar: toolbar,
        readOnly: true,
      );
      await press(tester, characterAt(tester, 3, 7), buttons: kSecondaryButton);
      expect(e.controller.selectedText, 'eight');
      expect(toolbar.openedFor, ['eight']);
      await teardownEditor(tester);
    });
  });

  group('off, a desktop\'s clicks are as they were:', () {
    testWidgets('a third is a first', (tester) async {
      final e = await pumpMacEditor(tester, text: text, macText: false);
      final place = characterAt(tester, 1, 6);
      await press(tester, place);
      await press(tester, place);
      expect(e.controller.selectedText, 'five');
      await press(tester, place);
      expect(e.controller.selection.isCollapsed, isTrue);
      await teardownEditor(tester);
    });

    testWidgets('a secondary one puts the caret where it is', (tester) async {
      final toolbar = _Toolbar();
      final e = await pumpMacEditor(
        tester,
        text: text,
        toolbar: toolbar,
        macText: false,
      );
      await press(tester, characterAt(tester, 1, 6), buttons: kSecondaryButton);
      expect(e.controller.selection.isCollapsed, isTrue);
      expect(e.controller.selection.extentIndex, 1);
      expect(toolbar.openedFor, hasLength(1));
      await teardownEditor(tester);
    });
  });
}

/// The menu, as far as what it was opened for: the text selected then.
class _Toolbar implements SelectionToolbarController {
  final List<String> openedFor = [];

  @override
  void show({
    required BuildContext context,
    required CodeLineEditingController controller,
    required TextSelectionToolbarAnchors anchors,
    Rect? renderRect,
    required LayerLink layerLink,
    required ValueNotifier<bool> visibility,
    VoidCallback? onRefresh,
    VoidCallback? onDismiss,
  }) => openedFor.add(controller.selectedText);

  @override
  void hide(BuildContext context) {}
}
