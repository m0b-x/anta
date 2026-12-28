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

/// `find` is the session's own in the cases.
final _editor = find.byType(CodeEditor);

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

  Future<void> pump(
    WidgetTester tester, {
    bool keepsSelection = false,
    CodeEditorStyle style = const CodeEditorStyle(fontSize: kTestFontSize),
  }) async {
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
              style: style,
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

  testWidgets('a step that waits is dropped by another change of the text, '
      'typed or taken back', (tester) async {
    await pump(tester);
    await takeKeys(tester);
    find.find(_option);
    edit.selection = const CodeLineSelection.collapsed(index: 1, offset: 0);
    find.step(forward: true, fromSelection: true);
    edit.replaceSelection('x');
    await answered(tester);
    expect(find.value!.result!.matches, hasLength(3));
    expect(
      edit.selection,
      const CodeLineSelection.collapsed(index: 1, offset: 1),
    );

    edit.replaceSelection('y');
    find.step(forward: true, fromSelection: true);
    expect(find.isUpToDate, isFalse);
    edit.undo();
    await answered(tester);
    expect(find.isUpToDate, isTrue);
    expect(_matches, isNot(contains(edit.selection)));
    edit.replaceSelection('y');
    await answered(tester);
    expect(_matches, isNot(contains(edit.selection)));
    await end(tester);
  });

  testWidgets('a step lets go of what is being composed', (tester) async {
    await pump(tester);
    await takeKeys(tester);
    seed();
    edit.value = edit.value.copyWith(
      selection: const CodeLineSelection.collapsed(index: 1, offset: 3),
      composing: const TextRange(start: 0, end: 3),
    );
    find.step(forward: true, fromSelection: true);
    expect(edit.selection, _matches[1]);
    expect(edit.value.composing, TextRange.empty);
    await end(tester);
  });

  testWidgets('a replacement that holds the pattern itself is not the next '
      'match', (tester) async {
    await pump(tester);
    find.find(_option);
    await answered(tester);
    find.replaceInputController.text = 'front squat';
    for (final replaced in const [
      ['a front squat one', 'nothing', 'squat and squat', 'last'],
      ['a front squat one', 'nothing', 'front squat and squat', 'last'],
      ['a front squat one', 'nothing', 'front squat and front squat', 'last'],
    ]) {
      find.replaceMatch();
      await answered(tester);
      expect(edit.text, replaced.join('\n'));
    }
    await end(tester);
  });

  testWidgets('where it began past the first match, one that holds the pattern '
      'goes round to it behind the last', (tester) async {
    await pump(tester);
    find.find(_option);
    await answered(tester);
    find.replaceInputController.text = 'front squat';
    find.goToMatch(1);
    for (final replaced in const [
      ['a squat one', 'nothing', 'front squat and squat', 'last'],
      ['a squat one', 'nothing', 'front squat and front squat', 'last'],
      ['a front squat one', 'nothing', 'front squat and front squat', 'last'],
    ]) {
      find.replaceMatch();
      await answered(tester);
      expect(edit.text, replaced.join('\n'));
    }
    await end(tester);
  });

  testWidgets('and one that does not hold it goes back to the last above', (
    tester,
  ) async {
    await pump(tester);
    find.find(_option);
    await answered(tester);
    find.replaceInputController.text = 'row';
    find.goToMatch(2);
    find.replaceMatch();
    await answered(tester);
    expect(find.allMatchSelections, _matches.take(2));
    expect(find.currentMatchSelection, _matches[1]);
    await end(tester);
  });

  testWidgets('what a replacement wrote is known until a search is back, '
      'wherever the caret is by then and whatever else came', (tester) async {
    await pump(tester);
    await takeKeys(tester);
    find.find(_option);
    await answered(tester);
    find.replaceInputController.text = 'front squat';
    void writeAtTheEnd() {
      edit.selection = CodeLineSelection.collapsed(
        index: 3,
        offset: edit.codeLines[3].length,
      );
      edit.replaceSelection('!');
    }

    find.replaceMatch();
    writeAtTheEnd();
    await answered(tester);
    expect(find.currentMatchSelection, _matches[1]);

    // Not once it is: a search counts from the caret again.
    writeAtTheEnd();
    await answered(tester);
    expect(find.currentMatchSelection, _matches[2]);
    await end(tester);
  });

  for (final (where, at, typed, next) in [
    ('on lines above it', (0, 0), 'so\nmuch\n', _match(4, 0)),
    ('before it in its line', (0, 1), ' very', _match(2, 0)),
    ('behind it in its line', (0, 13), ' or\ntwo', _match(3, 0)),
    // Which leaves nothing to go on with but the caret.
    ('into it', (0, 4), 'xx', _match(0, 10)),
  ]) {
    testWidgets('and whatever is written $where', (tester) async {
      await pump(tester);
      find.find(_option);
      await answered(tester);
      find.replaceInputController.text = 'front squat';
      find.replaceMatch();
      edit.replaceSelection(
        typed,
        CodeLineSelection.collapsed(index: at.$1, offset: at.$2),
      );
      await answered(tester);
      expect(find.currentMatchSelection, next);
      await end(tester);
    });
  }

  testWidgets('and one of several lines', (tester) async {
    await pump(tester);
    find.find(_option);
    await answered(tester);
    find.goToMatch(1);
    find.replaceInputController.text = 'squat\nand a squat';
    find.replaceMatch();
    edit.replaceSelection(
      'new\nand quite some words ',
      const CodeLineSelection.collapsed(index: 2, offset: 0),
    );
    await answered(tester);
    expect(edit.codeLines[4].text, 'and a squat and squat');
    expect(find.currentMatchSelection, _match(4, 16));
    await end(tester);
  });

  testWidgets('but not the word itself typed before it', (tester) async {
    await pump(tester);
    edit.text = 'a squat';
    find.find(_option);
    await answered(tester);
    find.replaceInputController.text = 'front squat';
    find.replaceMatch();
    edit.replaceSelection(
      'squat ',
      const CodeLineSelection.collapsed(index: 0, offset: 2),
    );
    await answered(tester);
    expect(edit.text, 'a squat front squat');
    expect(find.currentMatchSelection, _match(0, 2));
    await end(tester);
  });

  testWidgets('nor a text that has no such line any more', (tester) async {
    await pump(tester);
    find.find(_option);
    await answered(tester);
    find.goToMatch(2);
    find.replaceInputController.text = 'front squat';
    find.replaceMatch();
    edit
      ..selectAll()
      ..replaceSelection('a squat');
    await answered(tester);
    expect(find.currentMatchSelection, _match(0, 2));
    await end(tester);
  });

  testWidgets('a step that waits passes over it too, from wherever the caret '
      'is by then', (tester) async {
    await pump(tester);
    await takeKeys(tester);
    find.find(_option);
    await answered(tester);
    find.replaceInputController.text = 'front squat';
    for (final (match, caret, forward, next, isRound) in [
      (0, (0, 0), true, _match(2, 0), false),
      (0, (1, 0), false, _match(2, 10), true),
      (0, (3, 0), true, _match(2, 0), true),
      (2, (0, 0), false, _match(2, 0), true),
      (1, (2, 0), true, _match(2, 16), false),
      (1, (3, 0), false, _match(2, 16), false),
      (2, (2, 6), true, _match(0, 2), true),
    ]) {
      find.goToMatch(match);
      find.replaceMatch();
      bool? wentRound;
      find.step(
        forward: forward,
        fromSelection: true,
        onShown: (wrapped) => wentRound = wrapped,
      );
      edit.selection = CodeLineSelection.collapsed(
        index: caret.$1,
        offset: caret.$2,
      );
      await answered(tester);
      expect((edit.selection, wentRound), (next, isRound), reason: '$match');
      edit.undo();
      await answered(tester);
      expect(edit.text, _lines.join('\n'));
    }
    await end(tester);
  });

  testWidgets('and shows it all the same where there is no other', (
    tester,
  ) async {
    await pump(tester);
    edit.text = 'a squat';
    find.find(_option);
    await answered(tester);
    find.replaceInputController.text = 'front squat';
    find
      ..replaceMatch()
      ..step(forward: true, fromSelection: true);
    await answered(tester);
    expect(edit.text, 'a front squat');
    expect(edit.selection, _match(0, 8));
    await end(tester);
  });

  testWidgets('nor once it is taken back, or something else is looked for', (
    tester,
  ) async {
    await pump(tester);
    await takeKeys(tester);
    find.find(_option);
    await answered(tester);
    find.replaceInputController.text = 'front squat';
    find.replaceMatch();
    edit.undo();
    edit.selection = const CodeLineSelection.collapsed(index: 3, offset: 4);
    edit.replaceSelection('!');
    await answered(tester);
    expect(find.currentMatchSelection, _matches[2]);

    find.goToMatch(0);
    find.replaceMatch();
    find.toggleCaseSensitive();
    await answered(tester);
    expect(find.currentMatchSelection, _match(0, 8));
    await end(tester);
  });

  testWidgets(
    'a step after a change waits too where nothing was found before',
    (tester) async {
      await pump(tester);
      await takeKeys(tester);
      find.find(_option.copyWith(pattern: 'zzz'));
      while (find.value!.searching) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 5)),
        );
      }
      expect(find.value!.result, isNull);
      edit.selection = const CodeLineSelection.collapsed(index: 1, offset: 0);
      edit.replaceSelection('a zzz ');
      find.step(forward: false, fromSelection: true);
      expect(find.value!.searching, isTrue);
      await answered(tester);
      expect(
        edit.selection,
        const CodeLineSelection(
          baseIndex: 1,
          baseOffset: 2,
          extentIndex: 1,
          extentOffset: 5,
        ),
      );
      await end(tester);
    },
  );

  testWidgets('a search that is out says so once it is asked to, until it is '
      'back or not needed, and selects nothing meanwhile', (tester) async {
    await pump(tester);
    seed(index: 1);
    await settle(tester);
    expect(edit.selection, _matches[1]);
    find.showSearching();
    expect(find.value!.searching, isFalse);

    const caret = CodeLineSelection.collapsed(index: 1, offset: 1);
    void write() {
      edit.selection = const CodeLineSelection.collapsed(index: 1, offset: 0);
      edit.replaceSelection('x');
    }

    write();
    expect(find.value!.searching, isFalse);
    find.showSearching();
    expect(find.value!.searching, isTrue);
    expect(find.value!.result!.matches, _matches);
    await settle(tester);
    expect(edit.selection, caret);

    edit.undo();
    expect(find.value!.searching, isFalse);
    find.step(forward: true, fromSelection: true);
    expect(edit.selection, _matches[2]);

    write();
    find.showSearching();
    await answered(tester);
    expect(find.value!.searching, isFalse);
    expect(find.allMatchSelections, _matches);

    write();
    find.findInputController.clear();
    find.showSearching();
    expect(find.value!.searching, isFalse);
    await end(tester);
  });

  testWidgets('nothing is replaced while the search after a change is out', (
    tester,
  ) async {
    await pump(tester);
    find.find(_option);
    await answered(tester);
    expect(find.isUpToDate, isTrue);
    find.replaceInputController.text = 'row';
    edit.selection = const CodeLineSelection.collapsed(index: 0, offset: 0);
    edit.replaceSelection('now ');
    final text = edit.text;
    expect(find.isUpToDate, isFalse);
    find.replaceMatch();
    expect(edit.text, text);
    find.replaceAllMatches();
    expect(edit.text, text);

    await answered(tester);
    find.replaceAllMatches();
    expect(edit.text, text.replaceAll('squat', 'row'));
    await end(tester);
  });

  testWidgets('a replacement taken back before the search over it is back '
      'leaves matches to go on with', (tester) async {
    await pump(tester);
    find.find(_option);
    await answered(tester);
    find.replaceInputController.text = 'row';
    find.replaceMatch();
    expect(find.isUpToDate, isFalse);
    edit.undo();
    await answered(tester);
    expect(edit.text, _lines.join('\n'));
    expect(find.isUpToDate, isTrue);
    expect(find.allMatchSelections, _matches);
    expect(find.currentMatchSelection, _matches[0]);
    find.replaceMatch();
    expect(edit.text, _lines.join('\n').replaceFirst('squat', 'row'));
    await end(tester);
  });

  testWidgets('the match find stands at has a line around it where the style '
      'names one', (tester) async {
    const ground = Color(0xFF112233);
    const line = Color(0xFF445566);
    Future<void> show(BorderSide? border) async {
      await pump(
        tester,
        style: CodeEditorStyle(
          fontSize: kTestFontSize,
          highlightColor: const Color(0xFF778899),
          currentHighlightColor: ground,
          currentHighlightBorder: border,
        ),
      );
      seed(index: 1);
      await settle(tester);
    }

    // The boxes of all three come first.
    final outlined = paints
      ..rrect()
      ..rrect()
      ..rrect()
      ..rrect(color: ground, style: PaintingStyle.fill)
      ..rrect(color: line, style: PaintingStyle.stroke, strokeWidth: 2);
    await show(null);
    expect(_editor, isNot(outlined));
    await show(
      const BorderSide(
        color: line,
        width: 2,
        strokeAlign: BorderSide.strokeAlignCenter,
      ),
    );
    expect(_editor, outlined);
    await show(null);
    expect(_editor, isNot(outlined));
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

  testWidgets(
    'or the one it is given, of what the search that is out finds and '
    'never past the last',
    (tester) async {
      await pump(tester);
      await takeKeys(tester);
      seed();
      find.showMatch(index: 2);
      expect(edit.selection, _matches[2]);
      expect(find.value!.result!.index, 2);

      for (final (index, shown) in const [(1, 1), (9, 2)]) {
        edit.selection = const CodeLineSelection.collapsed(index: 1, offset: 0);
        edit.replaceSelection('x');
        find.showMatch(index: index);
        expect(_matches, isNot(contains(edit.selection)));
        await answered(tester);
        expect(edit.selection, _matches[shown]);
        expect(find.value!.result!.index, shown);
      }
      await end(tester);
    },
  );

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
