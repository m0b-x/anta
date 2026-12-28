import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/constants/app_theme.dart';
import 'package:anta/pages/optimized_note_editor_page.dart';
import 'package:anta/services/settings_service.dart';
import 'package:anta/services/share_service.dart';
import 'package:anta/utils/re_editor_search_controller.dart';
import 'package:anta/widgets/markdown_bar.dart';
import 'package:anta/widgets/markdown_preview_bloc_view.dart';
import 'package:anta/widgets/modern_editor_wrapper.dart';
import 'package:anta/widgets/note_search_bar.dart';
import 'package:anta/widgets/overlay_snackbar.dart';
import 'package:anta/widgets/scroll_progress_indicator.dart';
import 'package:anta/widgets/unified_app_bars.dart';

import '../goldens/support/golden_fonts.dart';
import '../support/fake_share_service.dart';
import '../support/mac_layout_variant.dart';
import 'support/seated_editor_harness.dart';

/// What a mouse says over a note's text, and what its clicks then do: the
/// hand and the click are two questions to one rule, so most cases here ask
/// both of the same place (`docs/macos-editor-spec.md` §7).
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  CodeFieldRenderForTesting renderOf(WidgetTester tester) =>
      CodeFieldRenderForTesting.of(
        tester.renderObject(find.byType(CodeEditor)),
      );

  /// The middle of the [length] characters at [start] of [line], as drawn.
  Offset at(WidgetTester tester, int line, int start, [int length = 1]) =>
      renderOf(tester).rectsOf(line, start, start + length).first.center;

  /// The middle of [words] on [line] of [text].
  Offset over(WidgetTester tester, String text, int line, String words) =>
      at(tester, line, text.split('\n')[line].indexOf(words), words.length);

  Future<TestGesture> mouse(WidgetTester tester) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.addPointer(location: Offset.zero);
    addTearDown(gesture.removePointer);
    await tester.pump();
    return gesture;
  }

  MouseCursor? cursorNow() =>
      RendererBinding.instance.mouseTracker.debugDeviceActiveCursor(1);

  const hand = SystemMouseCursors.click;
  const beam = SystemMouseCursors.text;
  const arrow = SystemMouseCursors.basic;

  Future<MouseCursor?> cursorAt(
    WidgetTester tester,
    TestGesture gesture,
    Offset place,
  ) async {
    await gesture.moveTo(place);
    await tester.pump();
    return cursorNow();
  }

  group('the text alone', () {
    const text =
        'the caret is here\n'
        '- [ ] a task to do\n'
        'see [Anta](https://example.com) now\n'
        'see [[Squat]] now\n'
        'about #legs today\n'
        r'$$ what is left'
        '\n'
        r'+12 what came in'
        '\n'
        'a hint {{type here}} for it\n'
        '[ref](https://example.com/2)';
    const (int, int) task = (1, 3);
    const (int, int) link = (2, 6);
    const (int, int) wiki = (3, 7);
    const (int, int) tag = (4, 8);
    // The sign alone is the sum's button; its label is text like any other.
    const (int, int) money = (5, 1);
    const places = [task, link, wiki, tag, money];

    Future<
      ({
        CodeLineEditingController controller,
        FocusNode focusNode,
        List<String> done,
        void Function(void Function()) rebuild,
      })
    >
    pump(
      WidgetTester tester, {
      String body = text,
      bool isMac = true,
      Set<int> Function()? fenceLines,
      bool Function(String zone)? isOn,
      bool readOnly = false,
    }) async {
      if (isMac) useMacLayout(tester);
      final controller = CodeLineEditingController.fromText(body);
      final search = ReEditorSearchController();
      final scroll = CodeScrollController();
      final focusNode = FocusNode();
      addTearDown(() {
        focusNode.dispose();
        search.dispose();
        controller.dispose();
      });
      final done = <String>[];
      late StateSetter rebuild;
      bool on(String zone) => isOn?.call(zone) ?? true;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: StatefulBuilder(
              builder: (context, setState) {
                rebuild = setState;
                return ModernEditorWrapper(
                  controller: controller,
                  focusNode: focusNode,
                  scrollController: scroll,
                  searchController: search,
                  editorFontSize: 16,
                  onTextChanged: () {},
                  readOnly: readOnly,
                  onReadOnlyTaskTap: () => done.add('says why'),
                  checkboxTapToggle: on('task'),
                  onOpenLink: on('link') ? done.add : null,
                  onOpenWikiLink: on('wiki') ? done.add : null,
                  onOpenTag: on('tag') ? done.add : null,
                  onMoneyTap: on('money')
                      ? (line) => done.add('money $line')
                      : null,
                  isFenceLine: (line) =>
                      fenceLines?.call().contains(line) ?? false,
                );
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      return (
        controller: controller,
        focusNode: focusNode,
        done: done,
        rebuild: (void Function() change) => rebuild(change),
      );
    }

    Future<void> unmount(WidgetTester tester) async {
      await tester.pump(const Duration(milliseconds: 600));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
    }

    testWidgets('is under a hand where a click acts, and under an I-beam '
        'everywhere else', (tester) async {
      await pump(tester);
      final pointer = await mouse(tester);
      for (final (line, column) in places) {
        expect(
          await cursorAt(tester, pointer, at(tester, line, column)),
          hand,
          reason: 'line $line',
        );
      }
      for (final (line, words) in const [
        (0, 'caret'),
        (1, 'a task to do'),
        (2, 'now'),
        (3, 'see'),
        (4, 'today'),
        (6, 'what came in'),
        (7, 'type here'),
      ]) {
        expect(
          await cursorAt(tester, pointer, over(tester, text, line, words)),
          beam,
          reason: 'line $line, $words',
        );
      }
      await unmount(tester);
    });

    testWidgets('shows the hand exactly where a click is taken, along every '
        'row and into both margins', (tester) async {
      final editor = await pump(tester);
      final pointer = await mouse(tester);
      final field = tester.getRect(find.byType(CodeEditor));
      final lines = text.split('\n');
      final before = editor.controller.text;
      var hands = 0;
      for (var line = 0; line < lines.length; line++) {
        final y = at(tester, line, 0).dy;
        for (var x = field.left + 3; x < field.right - 20; x += 23) {
          // The caret is put back, for the click before took it along.
          editor.controller.selection = const CodeLineSelection.collapsed(
            index: 0,
            offset: 0,
          );
          editor.focusNode.unfocus();
          await tester.pump(const Duration(milliseconds: 600));
          final shape = await cursorAt(tester, pointer, Offset(x, y));
          final had = editor.done.length;
          final textThen = editor.controller.text;
          await pointer.down(Offset(x, y));
          await pointer.up();
          await tester.pump();
          final acted =
              editor.done.length > had || editor.controller.text != textThen;
          expect(shape, acted ? hand : beam, reason: 'line $line at $x');
          if (acted) hands++;
        }
      }
      expect(hands, greaterThan(8));
      expect(editor.controller.text.length, before.length);
      await unmount(tester);
    });

    testWidgets('leaves its margins and the space under it to the caret', (
      tester,
    ) async {
      final editor = await pump(tester);
      final pointer = await mouse(tester);
      final last = text.split('\n').length - 1;
      final box = renderOf(tester).rectsOf(1, 0, 1).first;
      final end = renderOf(tester).rectsOf(last, 0, 28).last;
      for (final (place, line) in [
        (Offset(box.left - 8, box.center.dy), 1),
        (Offset(end.right + 40, end.center.dy), last),
        (Offset(end.left + 60, end.bottom + 40), last),
      ]) {
        expect(await cursorAt(tester, pointer, place), beam);
        await pointer.down(place);
        await pointer.up();
        await tester.pump(const Duration(milliseconds: 600));
        expect(editor.done, isEmpty);
        expect(editor.controller.text, text);
        expect(editor.controller.selection.extentIndex, line);
      }
      await unmount(tester);
    });

    testWidgets('has no hand on the line that shows its source but over the '
        'box, until the caret is in it', (tester) async {
      final editor = await pump(tester);
      final pointer = await mouse(tester);
      editor.focusNode.requestFocus();
      await tester.pump(const Duration(milliseconds: 200));
      for (final (line, column) in places) {
        editor.controller.selection = CodeLineSelection.collapsed(
          index: line,
          offset: text.split('\n')[line].length,
        );
        await tester.pump(const Duration(milliseconds: 20));
        expect(
          await cursorAt(tester, pointer, at(tester, line, column)),
          (line, column) == task ? hand : beam,
          reason: 'line $line',
        );
      }
      final (line, column) = task;
      await cursorAt(tester, pointer, at(tester, line, column));
      editor.controller.selection = CodeLineSelection.collapsed(
        index: line,
        offset: 3,
      );
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      expect(cursorNow(), beam);
      await unmount(tester);
    });

    testWidgets('has no hand in a fence, and has it again when the fence is '
        'gone', (tester) async {
      var isFenced = true;
      final editor = await pump(
        tester,
        fenceLines: () => isFenced ? {for (var i = 0; i < 9; i++) i} : {},
      );
      final pointer = await mouse(tester);
      for (final (line, column) in places) {
        expect(
          await cursorAt(tester, pointer, at(tester, line, column)),
          beam,
          reason: 'line $line',
        );
      }
      final (line, column) = link;
      await cursorAt(tester, pointer, at(tester, line, column));
      isFenced = false;
      editor.rebuild(() {});
      await tester.pump();
      await pointer.moveBy(const Offset(1, 0));
      expect(cursorNow(), hand);
      await unmount(tester);
    });

    for (final (zone, (line, column)) in const [
      ('task', task),
      ('link', link),
      ('wiki', wiki),
      ('tag', tag),
      ('money', money),
    ]) {
      testWidgets('has no hand over a $zone whose click is off', (
        tester,
      ) async {
        await pump(tester, isOn: (kind) => kind != zone);
        final pointer = await mouse(tester);
        for (final place in places) {
          expect(
            await cursorAt(tester, pointer, at(tester, place.$1, place.$2)),
            place == (line, column) ? beam : hand,
            reason: 'line ${place.$1}',
          );
        }
        await unmount(tester);
      });
    }

    testWidgets('read only, has the hand where a click still does something', (
      tester,
    ) async {
      final editor = await pump(tester, readOnly: true);
      final pointer = await mouse(tester);
      for (final (line, column) in places) {
        final place = at(tester, line, column);
        expect(await cursorAt(tester, pointer, place), hand);
        await pointer.down(place);
        await pointer.up();
        await tester.pump(const Duration(milliseconds: 600));
      }
      expect(editor.done, hasLength(places.length));
      expect(editor.done.first, 'says why');
      expect(editor.controller.text, text);
      await unmount(tester);
    });

    testWidgets('is asked once for a hundred movements over one link, and '
        'leaves no trace', (tester) async {
      final editor = await pump(tester);
      final pointer = await mouse(tester);
      final haptics = <MethodCall>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          if (call.method.startsWith('Haptic')) haptics.add(call);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      final selection = editor.controller.selection;
      ModernEditorWrapper.debugHoverResolveCount = 0;
      ModernEditorWrapper.debugTapResolveCount = 0;
      final start = at(tester, 2, 5);
      for (var i = 0; i < 100; i++) {
        expect(
          await cursorAt(
            tester,
            pointer,
            start + Offset(i / 25, i.isOdd ? 2 : 0),
          ),
          hand,
        );
      }
      expect(ModernEditorWrapper.debugHoverResolveCount, 1);
      expect(ModernEditorWrapper.debugTapResolveCount, 0);
      expect(editor.done, isEmpty);
      expect(haptics, isEmpty);
      expect(editor.controller.selection, selection);
      expect(editor.focusNode.hasFocus, isFalse);
      await unmount(tester);
    });

    testWidgets('leaves a press its claim while the mouse goes on asking', (
      tester,
    ) async {
      final editor = await pump(tester);
      final pointer = await mouse(tester);
      final place = at(tester, 2, 6);
      await cursorAt(tester, pointer, place);
      ModernEditorWrapper.debugTapResolveCount = 0;
      await pointer.down(place);
      await tester.pump();
      await pointer.moveBy(const Offset(1, 0));
      await tester.pump();
      await pointer.up();
      await tester.pump();
      expect(editor.done, ['https://example.com']);
      expect(ModernEditorWrapper.debugTapResolveCount, 1);
      await unmount(tester);
    });

    testWidgets('opens a thing once for a double or a triple click, and '
        'again for a click after a while', (tester) async {
      final editor = await pump(tester);
      final pointer = await mouse(tester);
      Future<void> click((int, int) place) async {
        await pointer.moveTo(at(tester, place.$1, place.$2));
        await pointer.down(at(tester, place.$1, place.$2));
        await pointer.up();
        await tester.pump(const Duration(milliseconds: 150));
      }

      for (final place in [link, wiki, tag, money]) {
        final had = editor.done.length;
        for (var i = 0; i < 3; i++) {
          await click(place);
        }
        expect(editor.done, hasLength(had + 1), reason: 'line ${place.$1}');
      }
      // Another place is another click, however soon.
      await click(link);
      await click(wiki);
      expect(editor.done, hasLength(6));
      await tester.pump(kMacClickInterval);
      await click(wiki);
      expect(editor.done, hasLength(7));

      final open = editor.controller.text;
      await click(task);
      expect(editor.controller.text, contains('- [x] a task'));
      await click(task);
      expect(editor.controller.text, open);
      await click(task);
      expect(editor.controller.text, contains('- [x] a task'));
      await unmount(tester);
    });

    testWidgets('follows an edit under a mouse that rests', (tester) async {
      final editor = await pump(tester);
      final pointer = await mouse(tester);
      expect(await cursorAt(tester, pointer, at(tester, 4, 8)), hand);
      editor.controller.codeLines = editor.controller.codeLines.replaceLine(
        4,
        const CodeLine('about legs, today'),
      );
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump();
      expect(cursorNow(), beam);
      await unmount(tester);
    });

    testWidgets('shows no hand to a drag that selects over a link, nor with '
        'Shift held', (tester) async {
      await pump(tester);
      final pointer = await mouse(tester);
      await pointer.moveTo(over(tester, text, 0, 'caret'));
      await pointer.down(over(tester, text, 0, 'caret'));
      await tester.pump(const Duration(milliseconds: 20));
      expect(await cursorAt(tester, pointer, at(tester, 2, 6)), beam);
      await pointer.up();
      await tester.pump(const Duration(milliseconds: 600));
      await pointer.moveTo(at(tester, 3, 7));
      expect(cursorNow(), hand);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await pointer.moveBy(const Offset(1, 0));
      expect(cursorNow(), beam);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      await unmount(tester);
    });

    testWidgets('asks nothing for a touch, nor for a letter typed with no '
        'mouse over the text', (tester) async {
      final editor = await pump(tester);
      ModernEditorWrapper.debugHoverResolveCount = 0;
      await tester.tapAt(at(tester, 2, 6));
      await tester.pump(const Duration(milliseconds: 600));
      editor.controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 3,
      );
      editor.controller.replaceSelection('x');
      await tester.pump(const Duration(milliseconds: 20));
      expect(ModernEditorWrapper.debugHoverResolveCount, 0);
      await unmount(tester);
    });

    testWidgets('asks once a letter for the line that is typed in, under a '
        'mouse that rests on it, and nothing for one on another line', (
      tester,
    ) async {
      final editor = await pump(tester);
      final pointer = await mouse(tester);
      Future<int> asked({required int line}) async {
        await pointer.moveTo(at(tester, line, 3));
        await tester.pump(const Duration(milliseconds: 20));
        editor.controller.selection = const CodeLineSelection.collapsed(
          index: 0,
          offset: 3,
        );
        await tester.pump(const Duration(milliseconds: 20));
        ModernEditorWrapper.debugHoverResolveCount = 0;
        for (final letter in ['x', 'y', 'z']) {
          editor.controller.replaceSelection(letter);
          await tester.pump(const Duration(milliseconds: 20));
        }
        return ModernEditorWrapper.debugHoverResolveCount;
      }

      expect(await asked(line: 0), 3);
      expect(await asked(line: 4), 0);
      await unmount(tester);
    });

    testWidgets('off the Mac layout is the I-beam\'s whole, and its margins '
        'offer a click as they did', (tester) async {
      final editor = await pump(tester, isMac: false);
      final pointer = await mouse(tester);
      ModernEditorWrapper.debugHoverResolveCount = 0;
      for (final (line, column) in places) {
        expect(await cursorAt(tester, pointer, at(tester, line, column)), beam);
      }
      expect(ModernEditorWrapper.debugHoverResolveCount, 0);
      final box = renderOf(tester).rectsOf(1, 0, 1).first;
      await tester.tapAt(Offset(box.left - 8, box.center.dy));
      await tester.pump(const Duration(milliseconds: 600));
      expect(editor.controller.text, contains('- [x] a task'));
      await unmount(tester);
    });
  });

  group('in a note', () {
    late SeatedEditorHarness app;
    const settle = SeatedEditorHarness.settle;

    const note =
        'the first line\n'
        '- [ ] a task to do\n'
        'see [Anta](https://example.com) now\n'
        'see [[Nowhere]] now\n'
        'about #legs today\n'
        r'+12 what came in'
        '\n'
        r'$$ what is left'
        '\n'
        'a hint {{type here}} for it\n'
        'the last line';
    const acting = [(1, 3, 1), (2, 5, 3), (3, 6, 5), (4, 7, 3), (6, 0, 2)];

    setUpAll(() async {
      await loadGoldenFonts();
      await loadMacFontStandIn();
      app = await SeatedEditorHarness.open();
      // All three are off until the person turns them on.
      final settings = await SettingsService.getInstance();
      await settings.setMoneyLedgerEnabled(true);
      await settings.setPreviewModeEnabled(true);
      await settings.setShowPreviewScrollbar(true);
      await settings.flushPendingWrites();
    });
    tearDownAll(() => app.close());

    setUp(
      () => app.begin(
        notes: {
          'a': note,
          'long': [for (var i = 0; i < 200; i++) 'line $i'].join('\n'),
        },
      ),
    );

    void testNote(String name, WidgetTesterCallback body) =>
        testWidgets(name, (tester) async {
          try {
            await body(tester);
          } finally {
            await SeatedEditorHarness.unmount(tester);
          }
        });

    Future<Editor> mount(WidgetTester tester, {String id = 'a'}) async {
      await app.pump(
        tester,
        surface: const Size(1280, 800),
        theme: AppTheme.light,
      );
      final editor = await app.openNote(tester, id: id);
      await tester.pump();
      return editor;
    }

    Future<void> expectHands(WidgetTester tester, TestGesture pointer) async {
      for (final (line, start, length) in acting) {
        expect(
          await cursorAt(tester, pointer, at(tester, line, start, length)),
          hand,
          reason: 'line $line',
        );
      }
    }

    testNote('shows the hand over what the page opens, and the I-beam in the '
        'margins, under the last line and over ghost text', (tester) async {
      await mount(tester);
      final pointer = await mouse(tester);
      await expectHands(tester, pointer);
      final field = tester.getRect(find.byType(CodeEditor));
      final first = renderOf(tester).rectsOf(0, 0, 3).first;
      final last = renderOf(tester).rectsOf(8, 0, 3).first;
      for (final place in [
        Offset(field.left + 4, at(tester, 1, 0).dy),
        Offset(field.right - 40, at(tester, 2, 0).dy),
        Offset(first.center.dx, field.top + 4),
        last.center,
        last.center + const Offset(0, 50),
        over(tester, note, 7, 'type here'),
        over(tester, note, 1, 'task to do'),
      ]) {
        expect(await cursorAt(tester, pointer, place), beam, reason: '$place');
      }
    });

    testNote('shows it over the title, which a click renames', (tester) async {
      await mount(tester);
      final pointer = await mouse(tester);
      final title = find.descendant(
        of: find.byType(NoteAppBar),
        matching: find.text('Title of a'),
      );
      expect(await cursorAt(tester, pointer, tester.getCenter(title)), hand);
    });

    testNote('of a partner shows it where a click still acts', (tester) async {
      OptimizedNoteEditorPage.shareService = () async => FakeShareService(
        availability: const ShareReady(
          ShareAudience(id: 'pair', displayName: 'Maria', members: []),
        ),
      );
      addTearDown(
        () => OptimizedNoteEditorPage.shareService = ShareService.getInstance,
      );
      await mount(tester, id: 'long');
      final row = await app.shelf.getNoteMetadata('a');
      await app.openNote(
        tester,
        id: 'a',
        row: row!.copyWith(fromPartner: true),
      );
      final pointer = await mouse(tester);
      await expectHands(tester, pointer);
    });

    testNote('shows it past a message that stands over the text', (
      tester,
    ) async {
      final editor = await mount(tester);
      editor.tapWikiLink('Nowhere');
      await SeatedEditorHarness.settleUntil(
        tester,
        () => find.byType(OverlaySnackbarBody).evaluate().isNotEmpty,
      );
      await tester.pump();
      final pointer = await mouse(tester);
      await expectHands(tester, pointer);
      expect(
        await cursorAt(tester, pointer, over(tester, note, 8, 'last')),
        beam,
      );
      expect(find.byType(OverlaySnackbarBody), findsOneWidget);
    });

    testNote('keeps the paragraph a third click took, and the keys, through a '
        'click on its bar', (tester) async {
      final editor = await mount(tester);
      final pointer = await mouse(tester);
      final place = over(tester, note, 8, 'last');
      await pointer.moveTo(place);
      for (var i = 0; i < 3; i++) {
        await pointer.down(place);
        await pointer.up();
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pump(const Duration(milliseconds: 600));
      final text = tester
          .widget<ModernEditorWrapper>(find.byType(ModernEditorWrapper))
          .controller;
      expect(text.selectedText, 'the last line');
      final button = tester.getCenter(
        find.descendant(
          of: find.byType(MarkdownBar),
          matching: find.byTooltip('Bold'),
        ),
      );
      await pointer.moveTo(button);
      await pointer.down(button);
      await pointer.up();
      await tester.pump(const Duration(milliseconds: 600));
      expect(editor.focusNode.hasFocus, isTrue);
      expect(editor.text, endsWith('**the last line**'));
    });

    testNote('has the arrow over the scroll rail, and the I-beam in the '
        'field of the find', (tester) async {
      final editor = await mount(tester, id: 'long');
      final pointer = await mouse(tester);
      final rail = tester.getRect(find.byType(ScrollProgressIndicator));
      expect(
        await cursorAt(tester, pointer, Offset(rail.right - 5, rail.center.dy)),
        arrow,
      );
      await editor.openFind(tester);
      await settle(tester);
      final field = find.descendant(
        of: find.byType(NoteSearchBar),
        matching: find.byType(EditableText),
      );
      expect(
        await cursorAt(tester, pointer, tester.getCenter(field.first)),
        beam,
      );
    });

    group('its preview', () {
      final preview = find.byType(MarkdownPreviewBlocView);

      Future<void> show(WidgetTester tester, {String id = 'a'}) async {
        final editor = await mount(tester, id: id);
        editor.togglePreview();
        await tester.pump();
        await settle(tester);
        await tester.pump(const Duration(milliseconds: 500));
        expect(editor.isTextShown, isFalse);
      }

      /// The middle of [words], which the preview draws in one paragraph.
      Offset drawn(WidgetTester tester, String words) {
        for (final element
            in find
                .descendant(of: preview, matching: find.byType(RichText))
                .evaluate()) {
          final paragraph = element.renderObject! as RenderParagraph;
          final start = paragraph.text
              .toPlainText(includeSemanticsLabels: false)
              .indexOf(words);
          if (start < 0) continue;
          final boxes = paragraph.getBoxesForSelection(
            TextSelection(
              baseOffset: start,
              extentOffset: start + words.length,
            ),
          );
          if (boxes.isEmpty) continue;
          return paragraph.localToGlobal(boxes.first.toRect().center);
        }
        fail('nothing draws "$words"');
      }

      testNote('shows the hand over the box, a link, a wiki link, a tag, a '
          'money row and ghost text, and the I-beam over all the rest', (
        tester,
      ) async {
        await show(tester);
        final pointer = await mouse(tester);
        for (final words in const [
          '☐',
          'Anta',
          'Nowhere',
          '#legs',
          '0.00',
          'type here',
        ]) {
          expect(
            await cursorAt(tester, pointer, drawn(tester, words)),
            hand,
            reason: words,
          );
        }
        final view = tester.getRect(preview);
        for (final place in [
          drawn(tester, 'the first'),
          drawn(tester, 'a task to do'),
          drawn(tester, 'now'),
          drawn(tester, 'what came in'),
          drawn(tester, 'what is left'),
          Offset(view.left + 4, drawn(tester, 'Anta').dy),
          Offset(view.center.dx, view.top + 4),
          Offset(view.center.dx, view.bottom - 60),
        ]) {
          expect(
            await cursorAt(tester, pointer, place),
            beam,
            reason: '$place',
          );
        }
      });

      testNote('has the arrow over its scroll rail', (tester) async {
        await show(tester, id: 'long');
        final pointer = await mouse(tester);
        final view = tester.getRect(preview);
        expect(
          await cursorAt(
            tester,
            pointer,
            Offset(view.right - 5, view.center.dy),
          ),
          arrow,
        );
      });
    });
  });
}
