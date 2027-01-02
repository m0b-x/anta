import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import 'package:anta/controllers/generator_inserter.dart';
import 'package:anta/core/mac_layout.dart';

/// The Generator's one write, against the real controller: which characters
/// the series replaces, where the caret ends, and that it is one undo entry.
/// What [GeneratorPlan.place] decides is `generator_series_test.dart`'s.
void main() {
  /// A controller over [marked], where `|` is the caret, or two of them the
  /// ends of a selection.
  CodeLineEditingController controllerAt(String marked) {
    final ends = <CodeLinePosition>[];
    final lines = marked.split('\n');
    for (var i = 0; i < lines.length; i++) {
      for (
        var at = lines[i].indexOf('|');
        at >= 0;
        at = lines[i].indexOf('|')
      ) {
        lines[i] = lines[i].replaceFirst('|', '');
        ends.add(CodeLinePosition(index: i, offset: at));
      }
    }
    final controller = CodeLineEditingController.fromText(lines.join('\n'));
    addTearDown(controller.dispose);
    controller.selection = CodeLineSelection(
      baseIndex: ends.first.index,
      baseOffset: ends.first.offset,
      extentIndex: ends.last.index,
      extentOffset: ends.last.offset,
    );
    return controller;
  }

  /// The document with `|` where the collapsed caret stands.
  String shown(CodeLineEditingController controller) {
    final caret = controller.selection;
    expect(caret.isCollapsed, isTrue);
    final lines = controller.text.split('\n');
    lines[caret.startIndex] = lines[caret.startIndex].replaceRange(
      caret.startOffset,
      caret.startOffset,
      '|',
    );
    return lines.join('\n');
  }

  void insert(
    CodeLineEditingController controller,
    String series, {
    String separator = '\n',
  }) => GeneratorInserter.insert(
    controller,
    series: series,
    separator: separator,
  );

  for (final (name, marked, series, separator, expected) in [
    (
      'under the heading the caret is on',
      '# Week|\nlast',
      'a\nb',
      '\n',
      '# Week\na\nb|\nlast',
    ),
    (
      'in place of a selection over lines',
      'x\none |two\nthree|\ny',
      'a\nb',
      '\n',
      'x\none \na\nb|\ny',
    ),
    (
      'a selection inside a line, its rest pushed below',
      'one |two| three',
      'a\nb',
      '\n',
      'one \na\nb|\n three',
    ),
    (
      'the text after the caret goes below',
      '|tail',
      'a\nb',
      '\n',
      'a\nb|\ntail',
    ),
    (
      'an empty task goes when the series brings its marker',
      'x\n- [ ] |',
      '- [ ] a\n- [ ] b',
      '\n',
      'x\n- [ ] a\n- [ ] b|',
    ),
    (
      'an empty task stays when it brings none',
      'x\n- [ ] |',
      'a\nb',
      '\n',
      'x\n- [ ] a\nb|',
    ),
    ('an indent is replaced', 'x\n    |\ny', 'a\nb', '\n', 'x\na\nb|\ny'),
    (
      'one line goes in at the caret',
      'on |, then',
      '1, 2, 3',
      ', ',
      'on 1, 2, 3|, then',
    ),
    (
      'values of two lines each, one under the other',
      '# Week|\nlast',
      '- [ ] a\n  x\n- [ ] b\n  x',
      '\n',
      '# Week\n- [ ] a\n  x\n- [ ] b\n  x|\nlast',
    ),
    (
      'values of two lines each in a run, below the text at the caret',
      'on |, then',
      'a\nb, a\nb',
      ', ',
      'on \na\nb, a\nb|\n, then',
    ),
    (
      'breaks of the series\' own at both edges, none added to them',
      'head|tail',
      '\na\n',
      '',
      'head\na\n|tail',
    ),
    ('the first line of the note', '|', 'a\nb', '\n', 'a\nb|'),
    ('the last line of the note', 'x\n|', 'a\nb', '\n', 'x\na\nb|'),
  ]) {
    test('$name: one undo entry, one redo', () {
      final controller = controllerAt(marked);
      final text = controller.text;
      final selection = controller.selection;

      insert(controller, series, separator: separator);
      expect(shown(controller), expected);

      controller.undo();
      expect(controller.text, text);
      expect(controller.selection, selection);
      controller.redo();
      expect(shown(controller), expected);
    });
  }

  test('a selection dragged upwards is replaced the same', () {
    final controller = controllerAt('|one\ntwo|');
    controller.selection = CodeLineSelection(
      baseIndex: controller.selection.extentIndex,
      baseOffset: controller.selection.extentOffset,
      extentIndex: controller.selection.baseIndex,
      extentOffset: controller.selection.baseOffset,
    );

    insert(controller, 'a\nb');

    expect(shown(controller), 'a\nb|');
  });

  // As a third click takes it.
  test('a paragraph selected with its line break keeps the next one on a line '
      'of its own on the Mac', () {
    MacLayout.debugActive = true;
    addTearDown(() => MacLayout.debugActive = null);
    final controller = controllerAt('|one\n|two');

    insert(controller, 'a, b', separator: ', ');

    expect(shown(controller), 'a, b|\ntwo');
  });

  test('typing before the insert stays its own undo step', () {
    final controller = controllerAt('x|');
    controller.replaceSelection('y');

    insert(controller, 'a\nb');
    controller.undo();

    expect(controller.text, 'xy');
  });

  test('an empty series leaves the selection it would replace', () {
    final controller = controllerAt('one |two|');
    final selection = controller.selection;

    insert(controller, '');

    expect(controller.text, 'one two');
    expect(controller.selection, selection);
    expect(controller.canUndo, isFalse);
  });
}
