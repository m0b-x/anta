import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'support/editor_test_support.dart';

/// The place of a long text through a change of its style
/// ([CodeEditor.keepsPlaceThroughZoom]): the row at the top of the view is
/// still the one that has the same character, though every row is as high
/// and as long as the new size makes it.
void main() {
  setUpAll(resolveForkAsMac);

  const padding = EdgeInsets.only(top: 24, bottom: 72);

  Future<
    ({
      CodeLineEditingController controller,
      CodeScrollController scroll,
      ValueNotifier<double> fontSize,
    })
  >
  pump(
    WidgetTester tester, {
    required String text,
    bool keepsPlace = true,
    CodeLineSpanBuilder? spanBuilder,
  }) async {
    final controller = CodeLineEditingController(spanBuilder: spanBuilder)
      ..loadText(text);
    final scroll = CodeScrollController();
    final fontSize = ValueNotifier<double>(kTestFontSize);
    addTearDown(() {
      fontSize.dispose();
      scroll.dispose();
      controller.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 420,
              height: 280,
              child: ValueListenableBuilder(
                valueListenable: fontSize,
                builder: (context, size, _) => CodeEditor(
                  controller: controller,
                  scrollController: scroll,
                  autofocus: false,
                  padding: padding,
                  style: CodeEditorStyle(fontSize: size),
                  keepsPlaceThroughZoom: keepsPlace,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await settle(tester);
    return (controller: controller, scroll: scroll, fontSize: fontSize);
  }

  /// The line and the character that lead the row at the top of the view,
  /// and how much of that row is scrolled out.
  (int, int, double) topRow(
    WidgetTester tester,
    CodeLineEditingController controller,
  ) {
    final render = renderOfEditor(tester);
    for (final index in render.displayedLineIndices) {
      final length = controller.codeLines[index].length;
      for (var at = 0; at < length; at++) {
        final box = render.rectsOf(index, at, at + 1).firstOrNull;
        if (box != null && box.bottom > 0.01) {
          return (index, at, -box.top / box.height);
        }
      }
    }
    fail('nothing is drawn');
  }

  String long(int i) => 'p$i ${List.filled(20, 'word$i').join(' ')}';

  testWidgets('the same row leads the view through a zoom and back', (
    tester,
  ) async {
    final e = await pump(
      tester,
      text: [for (var i = 0; i < 300; i++) long(i)].join('\n'),
    );
    // Twice: the first jump lands where no line is laid out, and may leave
    // the first one a little below the top.
    for (final pixels in [2100.0, 2105.0]) {
      e.scroll.verticalScroller.jumpTo(pixels);
      await tester.pump();
    }
    final (line, offset, below) = topRow(tester, e.controller);
    expect(line, greaterThan(15));

    for (final size in [21.0, 28.0, 14.0, 10.0]) {
      e.fontSize.value = size;
      await tester.pump();
      final (nowLine, nowOffset, nowBelow) = topRow(tester, e.controller);
      expect(nowLine, line, reason: 'size $size');
      // The rows break elsewhere: the character that led is in the row that
      // leads now, and that row holds at most a view's width of them.
      expect(nowOffset, lessThanOrEqualTo(offset), reason: 'size $size');
      expect(nowOffset, greaterThan(offset - 420 / size), reason: '$size');
      expect(nowBelow, closeTo(below, 0.05), reason: 'size $size');
      final before = pixelsOf(e.scroll);
      await settle(tester);
      expect(pixelsOf(e.scroll), before, reason: 'nothing follows');
    }
    await teardownEditor(tester);
  });

  testWidgets('a text of one row a line stays to the row, with a heading '
      'above that is higher than a row', (tester) async {
    TextSpan heading({
      required BuildContext context,
      required int index,
      required CodeLine codeLine,
      required TextSpan textSpan,
      required TextStyle style,
    }) => index % 5 != 0
        ? textSpan
        : TextSpan(
            text: codeLine.text,
            style: style.copyWith(fontSize: style.fontSize! * 2),
          );

    final e = await pump(
      tester,
      text: [for (var i = 0; i < 300; i++) 'line $i'].join('\n'),
      spanBuilder: heading,
    );
    e.scroll.verticalScroller.jumpTo(1500);
    await tester.pump();
    final (line, _, _) = topRow(tester, e.controller);
    for (final size in [18.0, 28.0, 11.0, 14.0]) {
      e.fontSize.value = size;
      await tester.pump();
      expect(topRow(tester, e.controller).$1, line, reason: 'size $size');
    }
    await teardownEditor(tester);
  });

  testWidgets('the text\'s top stays its top, and its end is never passed', (
    tester,
  ) async {
    final e = await pump(
      tester,
      text: [for (var i = 0; i < 30; i++) 'line $i'].join('\n'),
    );
    e.fontSize.value = 28;
    await tester.pump();
    expect(pixelsOf(e.scroll), 0);

    final position = e.scroll.verticalScroller.position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
    e.fontSize.value = 10;
    await tester.pump();
    expect(position.pixels, position.maxScrollExtent);
    expect(renderOfEditor(tester).displayedLineIndices.last, 29);
    await teardownEditor(tester);
  });

  testWidgets('off, the scroll offset stays as it was', (tester) async {
    final e = await pump(
      tester,
      text: [for (var i = 0; i < 300; i++) 'line $i'].join('\n'),
      keepsPlace: false,
    );
    e.scroll.verticalScroller.jumpTo(1500);
    await tester.pump();
    e.fontSize.value = 28;
    await tester.pump();
    expect(pixelsOf(e.scroll), 1500);
    await teardownEditor(tester);
  });
}
