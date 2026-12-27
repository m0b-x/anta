import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import 'support/editor_test_support.dart';

const _lines = ['a squat one', 'nothing', 'squat and squat', 'last'];

const _option = CodeFindOption(
  pattern: 'squat',
  caseSensitive: false,
  regex: false,
);

CodeLineSelection _match(int line, int start) => CodeLineSelection(
  baseIndex: line,
  baseOffset: start,
  extentIndex: line,
  extentOffset: start + 5,
);

final _matches = [_match(0, 2), _match(2, 0), _match(2, 10)];

/// Going to a match and showing it in the text ([CodeFindController.step],
/// [CodeFindController.showMatch]), whoever has the keys, and the selection a
/// session leaves behind ([CodeEditor.keepsFindSelection]).
///
/// A result whose option and lines are the ones that stand is not looked for
/// again, so the cases seed `value`; the ones about a search that is out let
/// the real isolate answer.
void main() {
  late CodeLineEditingController edit;
  late CodeFindController find;
  late FocusNode keys;

  setUp(() {
    edit = CodeLineEditingController.fromText(_lines.join('\n'));
    find = CodeFindController(edit);
    keys = FocusNode();
  });

  Future<void> pump(WidgetTester tester, {bool keepsSelection = false}) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 400,
            height: 200,
            child: CodeEditor(
              controller: edit,
              findController: find,
              focusNode: keys,
              autofocus: false,
              padding: EdgeInsets.zero,
              style: const CodeEditorStyle(fontSize: kTestFontSize),
              keepsFindSelection: keepsSelection,
            ),
          ),
        ),
      ),
    );
    await settle(tester);
  }

  void seed({int index = 0}) => find.value = CodeFindValue(
    option: _option,
    replaceMode: false,
    result: CodeFindResult(
      index: index,
      matches: _matches,
      option: _option,
      codeLines: edit.codeLines,
      dirty: false,
    ),
  );

  Future<void> takeKeys(WidgetTester tester) async {
    keys.requestFocus();
    await settle(tester);
    expect(keys.hasFocus, isTrue);
  }

  /// Lends the isolate real time until it has answered over the text as it is.
  Future<void> answered(WidgetTester tester) async {
    bool isOut() =>
        find.value!.searching ||
        !edit.codeLines.equals(find.value!.result?.codeLines);
    for (var i = 0; i < 200 && isOut(); i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 5)),
      );
      await tester.pump();
    }
    await settle(tester);
  }

  Future<void> end(WidgetTester tester) async {
    await teardownEditor(tester);
    find.dispose();
    edit.dispose();
    keys.dispose();
  }

  testWidgets('a step selects its match in a text that has the keys, where '
      'nextMatch leaves the selection alone', (tester) async {
    await pump(tester);
    await takeKeys(tester);
    seed();
    await settle(tester);
    final caret = edit.selection;

    find.nextMatch();
    await settle(tester);
    expect(find.value!.result!.index, 1);
    expect(edit.selection, caret);

    find.step(forward: true);
    await settle(tester);
    expect(find.value!.result!.index, 2);
    expect(edit.selection, _matches[2]);
    expect(find.shownMatch, _matches[2]);
    expect(keys.hasFocus, isTrue);
    await end(tester);
  });

  testWidgets('a step from the selection goes to the match beside it and says '
      'when that is round the end', (tester) async {
    await pump(tester);
    await takeKeys(tester);
    final wrapped = <bool>[];
    void step({required bool forward}) =>
        find.step(forward: forward, fromSelection: true, onShown: wrapped.add);

    seed();
    edit.selection = const CodeLineSelection.collapsed(index: 1, offset: 0);
    step(forward: true);
    expect(edit.selection, _matches[1]);
    step(forward: true);
    expect(edit.selection, _matches[2]);
    step(forward: true);
    expect(edit.selection, _matches[0]);
    step(forward: false);
    expect(edit.selection, _matches[2]);
    expect(wrapped, [false, false, true, true]);

    // A caret in the middle of a match has it on neither side.
    edit.selection = const CodeLineSelection.collapsed(index: 2, offset: 3);
    step(forward: true);
    expect(edit.selection, _matches[2]);
    edit.selection = const CodeLineSelection.collapsed(index: 2, offset: 3);
    step(forward: false);
    expect(edit.selection, _matches[0]);
    await end(tester);
  });

  testWidgets('a step waits for the search that is out and is dropped by one '
      'that asks for something else', (tester) async {
    await pump(tester);
    await takeKeys(tester);
    find.find(_option);
    expect(find.value!.searching, isTrue);
    find.step(forward: true, fromSelection: true);
    await answered(tester);
    expect(find.value!.result!.matches, _matches);
    expect(edit.selection, _matches[0]);

    find.find(_option.copyWith(pattern: 'last'));
    find.step(forward: true);
    find.findInputController.text = 'nothing';
    await answered(tester);
    expect(find.value!.result!.matches, hasLength(1));
    expect(edit.selection, _matches[0]);
    await end(tester);
  });

  testWidgets('a step after an edit counts from the text as it is then', (
    tester,
  ) async {
    await pump(tester);
    await takeKeys(tester);
    find.find(_option);
    await answered(tester);
    edit.selection = const CodeLineSelection.collapsed(index: 1, offset: 0);
    edit.replaceSelection('squat ');
    find.step(forward: false, fromSelection: true);
    await answered(tester);
    expect(find.value!.result!.matches, hasLength(4));
    expect(edit.selection, _match(1, 0));
    await end(tester);
  });

  testWidgets('showMatch selects the match find stands at', (tester) async {
    await pump(tester);
    await takeKeys(tester);
    seed(index: 1);
    var isShown = false;
    find.showMatch(onShown: () => isShown = true);
    expect(edit.selection, _matches[1]);
    expect(isShown, isTrue);
    await end(tester);
  });

  for (final keeps in const [false, true]) {
    testWidgets(
      keeps
          ? 'a session that ends leaves its match selected where the host '
                'wants it'
          : 'a session that ends leaves a caret at the start of its match',
      (tester) async {
        await pump(tester, keepsSelection: keeps);
        seed(index: 1);
        await settle(tester);
        expect(edit.selection, _matches[1]);

        find.close();
        await settle(tester);
        expect(keys.hasFocus, isTrue);
        expect(
          edit.selection,
          keeps
              ? _matches[1]
              : const CodeLineSelection.collapsed(index: 2, offset: 0),
        );
        expect(find.shownMatch, keeps ? _matches[1] : isNull);
        await end(tester);
      },
    );
  }

  testWidgets('a search without a match gives its selection back all the '
      'same', (tester) async {
    await pump(tester, keepsSelection: true);
    seed(index: 1);
    await settle(tester);
    find.value = CodeFindValue(
      option: _option.copyWith(pattern: 'zzz'),
      replaceMode: false,
    );
    await settle(tester);
    expect(
      edit.selection,
      const CodeLineSelection.collapsed(index: 2, offset: 0),
    );
    await end(tester);
  });
}
