import 'dart:math';

import 'package:anta/constants/font_constants.dart';
import 'package:anta/utils/editor_width_calculator.dart';
import 'package:anta/utils/markdown_chunker.dart';
import 'package:anta/utils/markdown_editor_line_index.dart';
import 'package:anta/utils/markdown_line_shape.dart';
import 'package:anta/utils/paste_line_breaker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:re_editor/re_editor.dart';

import '../goldens/support/golden_fonts.dart';

/// Guards the paste reformatter's contracts:
///
/// * it finds the pasted range in **line** coordinates (a caret position and
///   a code-unit count), never by joining the document into a flat string;
/// * it rewrites only `[start, end]` — every line outside it comes back
///   byte-identical and every untouched segment keeps its backing-list
///   identity, which is what the editor's incremental line index reads as
///   "nothing to re-render here";
/// * the reformat overwrites the paste's undo node, so paste + line-breaking
///   is a single undo step;
/// * `EditorWidthCalculator`'s ASCII pre-filter answers exactly what the
///   painter would, while keeping the painter off the fitting lines.
void main() {
  // Nothing is mounted: `run` takes the measured width as a parameter. The
  // binding is still needed because every width comes from a `TextPainter`
  // laid out through dart:ui. The test font advances every glyph by the font
  // size, so the widths below are exact multiples of it.
  TestWidgetsFlutterBinding.ensureInitialized();

  const double fontSize = 16.0;

  /// Ten glyphs of the test font.
  const double width = fontSize * 10;

  /// 48 code units — five width-lines' worth, with spaces to break at.
  const String longLine = 'alpha bravo charlie delta echo foxtrot golf hotel';

  EditorWidthCalculator newCalculator() => EditorWidthCalculator(
    config: EditorWidthConfig(
      editorContainerKey: GlobalKey(),
      fontSize: fontSize,
      fontFamily: FontConstants.editorFontFamily,
    ),
    editorPadding: EdgeInsets.zero,
  );

  String shortLine(int i) => 'row $i';

  List<List<CodeLine>> backingLists(CodeLineEditingController controller) => [
    for (final segment in controller.codeLines.segments) segment.codeLines,
  ];

  PasteLineBreakerResult runOn(
    CodeLineEditingController controller, {
    required int endIndex,
    required int endOffset,
    required int pastedLength,
    bool Function(int lineIndex)? lineInFenceBody,
    int Function(int lineIndex)? blockStateAt,
  }) {
    return PasteLineBreaker.run(
      controller: controller,
      calculator: newCalculator(),
      availableWidth: width,
      pasteEnd: CodeLinePosition(index: endIndex, offset: endOffset),
      pastedLength: pastedLength,
      lineInFenceBody: lineInFenceBody,
      blockStateAt: blockStateAt,
    );
  }

  setUp(() {
    EditorWidthCalculator.debugLayoutCount = 0;
  });

  group('range splice', () {
    // 700 lines is three 256-line segments, so the splice has untouched
    // segments on both sides of the range it rebuilds.
    const int documentLines = 700;
    const int rangeStart = 300;
    const int rangeEnd = 302;

    List<String> document() => List<String>.generate(
      documentLines,
      (i) => i >= rangeStart && i <= rangeEnd ? '$longLine $i' : shortLine(i),
    );

    test('rewrites only the pasted range', () {
      final lines = document();
      final controller = CodeLineEditingController.fromText(lines.join('\n'));
      expect(controller.codeLines.segments, hasLength(3));
      final before = backingLists(controller);

      final expected = newCalculator().breakLinesSmartly(
        lines.sublist(rangeStart, rangeEnd + 1),
        width,
      );
      expect(expected.linesModified, 3);
      expect(expected.lines.length, greaterThan(3));

      final result = runOn(
        controller,
        endIndex: rangeEnd,
        endOffset: lines[rangeEnd].length,
        pastedLength:
            lines[rangeStart].length +
            1 +
            lines[rangeStart + 1].length +
            1 +
            lines[rangeEnd].length,
      );

      expect(result.reformatted, isTrue);
      expect(result.linesModified, 3);

      final codeLines = controller.codeLines;
      expect(codeLines.length, documentLines - 3 + expected.lines.length);

      for (int i = 0; i < rangeStart; i++) {
        expect(codeLines[i].text, lines[i], reason: 'prefix line $i moved');
      }
      for (int i = 0; i < expected.lines.length; i++) {
        expect(codeLines[rangeStart + i].text, expected.lines[i]);
      }
      final suffixStart = rangeStart + expected.lines.length;
      for (int i = rangeEnd + 1; i < documentLines; i++) {
        expect(
          codeLines[suffixStart + i - rangeEnd - 1].text,
          lines[i],
          reason: 'suffix line $i moved',
        );
      }

      // The caret lands at the end of the reformatted block.
      expect(controller.selection.isCollapsed, isTrue);
      expect(controller.selection.baseIndex, suffixStart - 1);
      expect(controller.selection.baseOffset, expected.lines.last.length);

      // Only the segments the range sat in are rebuilt; the first and last
      // are carried over by reference.
      final after = backingLists(controller);
      expect(identical(after.first, before.first), isTrue);
      expect(identical(after.last, before.last), isTrue);
      expect(after.any((list) => identical(list, before[1])), isFalse);
    });

    test('nothing over-long leaves the value instance alone', () {
      final controller = CodeLineEditingController.fromText(
        List<String>.generate(20, shortLine).join('\n'),
      );
      final before = controller.value;

      final result = runOn(
        controller,
        endIndex: 19,
        endOffset: shortLine(19).length,
        pastedLength: 100,
      );

      expect(result.reformatted, isFalse);
      expect(result.linesModified, 0);
      expect(identical(controller.value, before), isTrue);
    });
  });

  group('lines the breaker must leave alone', () {
    test('a fence pair inside the range keeps its code line intact', () {
      final lines = <String>['```dart', longLine, '```', longLine];
      final text = lines.join('\n');
      final controller = CodeLineEditingController.fromText(text);

      final result = runOn(
        controller,
        endIndex: 3,
        endOffset: longLine.length,
        pastedLength: text.length,
      );

      expect(result.linesModified, 1);
      expect(controller.codeLines[0].text, '```dart');
      expect(controller.codeLines[1].text, longLine);
      expect(controller.codeLines[2].text, '```');
      expect(controller.codeLines[3].text, isNot(longLine));
    });

    test('a heading and a money row inside the range are never broken', () {
      const heading = '## a heading long enough to need several width lines';
      const moneyRow = r'$+ 25.50 groceries bought at the far side of town';
      // Both are line-led: a width split would strip the lead marker off
      // the tail and with it the construct's meaning.
      expect(MarkdownLineShape.isLineLedConstruct(heading), isTrue);
      expect(MarkdownLineShape.isLineLedConstruct(moneyRow), isTrue);

      final lines = <String>[heading, moneyRow, longLine];
      final text = lines.join('\n');
      final controller = CodeLineEditingController.fromText(text);

      final result = runOn(
        controller,
        endIndex: 2,
        endOffset: longLine.length,
        pastedLength: text.length,
      );

      expect(result.linesModified, 1);
      expect(controller.codeLines[0].text, heading);
      expect(controller.codeLines[1].text, moneyRow);
      expect(controller.codeLines[2].text, isNot(longLine));
    });

    test('a horizontal rule inside the range is never broken', () {
      // A rule is one unbroken run of markers, so it is over-wide with no
      // word boundary anywhere: the breaker used to cut it into six lines
      // of `----------`, six rules where there was one.
      const rule = '------------------------------------------------------';
      expect(MarkdownLineShape.isHorizontalRule(rule), isTrue);
      expect(MarkdownLineShape.isLineLedConstruct(rule), isTrue);

      final lines = <String>[rule, longLine];
      final text = lines.join('\n');
      final controller = CodeLineEditingController.fromText(text);

      final result = runOn(
        controller,
        endIndex: 1,
        endOffset: longLine.length,
        pastedLength: text.length,
      );

      expect(result.linesModified, 1);
      expect(controller.codeLines[0].text, rule);
    });

    test('a starred and an underscored rule count too', () {
      for (final rule in const <String>[
        '****************************************************',
        '____________________________________________________',
        '  --------------------------------------------------  ',
      ]) {
        expect(
          MarkdownLineShape.isLineLedConstruct(rule),
          isTrue,
          reason: 'not line-led: "$rule"',
        );
      }
      // A bullet is still a bullet — the rule test must not swallow one.
      expect(
        MarkdownLineShape.isLineLedConstruct('- a real list item'),
        isFalse,
      );
    });

    test('a list item inside the range is never broken', () {
      // A tail cut off an item would fall out of the list as plain text;
      // the editor wraps the item under its hanging indent instead.
      const items = <String>[
        '- a bullet item long enough to need several width lines',
        '  2. a nested ordered item that is far too long as well',
        '- [ ] a task item that would also overflow the width',
      ];
      final lines = <String>[...items, longLine];
      final text = lines.join('\n');
      final controller = CodeLineEditingController.fromText(text);

      final result = runOn(
        controller,
        endIndex: 3,
        endOffset: longLine.length,
        pastedLength: text.length,
      );

      expect(result.linesModified, 1);
      for (int i = 0; i < items.length; i++) {
        expect(controller.codeLines[i].text, items[i]);
      }
      expect(controller.codeLines[3].text, isNot(longLine));
    });
  });

  group('measuring an over-wide line', () {
    test('costs one layout for the width test and none to re-enter', () {
      // `breakLinesSmartly` has already proven the line is over-wide, so
      // the breaker takes its first loop test on trust. The pinned number
      // is what a regression that re-measures on entry would raise.
      final calculator = newCalculator();
      EditorWidthCalculator.debugLayoutCount = 0;
      final result = calculator.breakLinesSmartly([longLine], width);

      expect(result.linesModified, 1);
      expect(EditorWidthCalculator.debugLayoutCount, 26);
    });
  });

  group('a line-led lead through the breaker', () {
    const heading = '## a heading long enough to need several width lines';

    test('an indented heading stays whole', () {
      final result = newCalculator().breakLinesSmartly(['  $heading'], width);

      expect(result.linesModified, 0);
      expect(result.lines, ['  $heading']);
    });

    test('a no-break-space-led heading is prose and reflows', () {
      // Neither surface renders it as a heading, so keeping it whole
      // would leave one over-wide prose line.
      final result = newCalculator().breakLinesSmartly([
        '\u00a0$heading',
      ], width);

      expect(result.linesModified, 1);
    });

    test('a tab-indented heading stays whole', () {
      final result = newCalculator().breakLinesSmartly(['\t$heading'], width);

      expect(result.linesModified, 0);
    });

    test('a no-break-space-led dash run stays whole', () {
      // Prose on screen, but every cut tail would be a bare rule.
      final run = '\u00a0${'-' * 80}';
      expect(MarkdownLineShape.isLineLedConstruct(run), isFalse);

      final result = newCalculator().breakLinesSmartly([run], width);

      expect(result.linesModified, 0);
      expect(result.lines, [run]);
    });

    test('a no-break-space-led backtick line opens no fence', () {
      // No surface reads it as a fence, so the prose under it reflows.
      final result = newCalculator().breakLinesSmartly([
        '\u00a0```',
        longLine,
      ], width);

      expect(result.linesModified, 1);
      expect(result.lines.first, '\u00a0```');
    });
  });

  group('a setext pair through the breaker', () {
    final underline = '=' * 60;

    test('the text line and a long underline stay whole', () {
      final result = newCalculator().breakLinesSmartly([
        longLine,
        underline,
      ], width);

      expect(result.linesModified, 0);
      expect(result.lines, [longLine, underline]);
    });

    test('a text line above an underline outside the slice stays whole', () {
      final calculator = newCalculator();

      expect(
        calculator.breakLinesSmartly([longLine], width, nextLine: '---').lines,
        [longLine],
      );
      expect(
        calculator.breakLinesSmartly([longLine], width).linesModified,
        1,
        reason: 'with no underline after it the line is prose',
      );
    });

    test('a prose line above an unrelated line still reflows', () {
      final result = newCalculator().breakLinesSmartly([
        longLine,
        'next',
      ], width);

      expect(result.linesModified, 1);
    });
  });

  group('protected ranges through the breaker', () {
    test('an aliased wiki link is never split at its blanks', () {
      const alias = '[[Squat Progression|my squat log]]';
      final result = newCalculator().breakLinesSmartly([
        'see $alias for the plan',
      ], width);

      expect(result.linesModified, 1);
      expect(result.lines, contains(alias));
    });

    test('a url with balanced parens stays whole', () {
      const url = 'https://en.wikipedia.org/wiki/Squat_(exercise)';
      final result = newCalculator().breakLinesSmartly([
        'read $url before the squat session',
      ], width);

      expect(result.linesModified, 1);
      expect(result.lines, contains(url));
    });

    test('an inline comment is never split, so its text stays hidden', () {
      const comment = '%%a long private note%%';
      final result = newCalculator().breakLinesSmartly([
        'see $comment then more words',
      ], width);

      expect(result.linesModified, 1);
      expect(result.lines, contains(comment));
    });
  });

  // S2 C11 / P8 / P9 — the seed is the editor index's packed block state,
  // so a `%%` comment body or a front matter is kept as written and a
  // fence line inside a comment opens nothing.
  group('a paste into a comment or front matter body', () {
    int Function(int) statesOf(CodeLineEditingController controller) {
      final index = MarkdownEditorLineIndex(maxScannedLineLength: 4096);
      return (i) => index.blockStateAt(controller.codeLines, i);
    }

    for (final (name, lines) in [
      ('comment', ['%%', 'x', longLine, '%%', 'after']),
      ('comment holding a fence line', ['%%', '```', longLine, '%%', 'b']),
      ('front matter', ['---', 'k: v', 'note: $longLine', '---', 'after']),
    ]) {
      test('$name: the pasted lines stay whole', () {
        final controller = CodeLineEditingController.fromText(lines.join('\n'));
        final result = runOn(
          controller,
          endIndex: 2,
          endOffset: lines[2].length,
          pastedLength: lines[1].length + 1 + lines[2].length,
          blockStateAt: statesOf(controller),
        );

        expect(result.reformatted, isFalse);
        expect(controller.codeLines[2].text, lines[2]);
      });
    }

    // C1 fix pass C1 / P1 / T1 — a whole note pasted from line 0: the
    // index reads line 0 outside every block, so the breaker reads the
    // front matter itself. The long property sits above another, where no
    // setext guard keeps it whole.
    test('a paste from line 0 keeps the front matter it carries', () {
      final lines = [
        '---',
        'description: $longLine',
        'tags: x',
        '---',
        longLine,
      ];
      for (final seeded in [true, false]) {
        final controller = CodeLineEditingController.fromText(lines.join('\n'));
        final result = runOn(
          controller,
          endIndex: 4,
          endOffset: longLine.length,
          pastedLength: lines.join('\n').length,
          blockStateAt: seeded ? statesOf(controller) : null,
        );

        expect(result.reformatted, isTrue, reason: 'the body still wraps');
        final out = controller.codeLines;
        expect([for (int i = 0; i < 4; i++) out[i].text], lines.sublist(0, 4));
        expect(
          MarkdownChunker.frontMatterEnd(out.length, (i) => out[i].text),
          4,
        );
        expect(out.length, greaterThan(lines.length));
      }
    });

    test('a paste into a fence body still seeds from its opener', () {
      final lines = ['~~~', 'x', '```', longLine, '~~~'];
      final controller = CodeLineEditingController.fromText(lines.join('\n'));
      final result = runOn(
        controller,
        endIndex: 3,
        endOffset: longLine.length,
        pastedLength: 4 + longLine.length,
        blockStateAt: statesOf(controller),
      );
      expect(result.reformatted, isFalse);
    });

    test('the calculator steps comments and front matter like the index', () {
      final calc = newCalculator();
      expect(
        calc.breakLinesSmartly([
          '%%',
          '```',
          '%%',
          longLine,
        ], width).linesModified,
        1,
        reason: 'the ``` line was comment, so the prose after %% wraps',
      );
      expect(
        calc.breakLinesSmartly(['%%', longLine, '%%'], width).linesModified,
        0,
      );
      for (final seed in [
        MarkdownChunker.insideComment,
        MarkdownChunker.insideFrontMatter,
      ]) {
        expect(
          calc
              .breakLinesSmartly(['x', longLine], width, blockState: seed)
              .linesModified,
          0,
          reason: 'seed $seed',
        );
      }
      expect(
        calc
            .breakLinesSmartly(
              ['%%', longLine],
              width,
              blockState: MarkdownChunker.insideComment,
            )
            .linesModified,
        1,
        reason: 'the seeded comment closes at %%',
      );
    });
  });

  group('a paste into a fence body opened by ```` or ~~~', () {
    // The seed carries the real opener: a pasted ``` line closes neither
    // body, so the long code line after it stays whole.
    const notClosers = <String, List<String>>{
      '~~~': ['```', '````'],
      '````': ['```', '~~~', '~~~~'],
    };
    for (final MapEntry(key: opener, value: pasted) in notClosers.entries) {
      for (final delimiter in pasted) {
        test('$opener: a pasted $delimiter line is body, not the closer', () {
          final controller = CodeLineEditingController.fromText(
            [opener, 'x', delimiter, longLine, opener].join('\n'),
          );

          final result = runOn(
            controller,
            endIndex: 3,
            endOffset: longLine.length,
            pastedLength: delimiter.length + 1 + longLine.length,
            lineInFenceBody: (index) => index >= 1 && index <= 3,
          );

          expect(result.reformatted, isFalse);
          expect(controller.codeLines[3].text, longLine);
        });
      }
    }

    test('the calculator steps from the opener it is seeded with', () {
      final tilde = newCalculator().breakLinesSmartly(
        ['```', longLine],
        width,
        inCodeBlock: true,
        fenceOpener: MarkdownChunker.fenceOpenerOf('~~~'),
      );
      expect(tilde.linesModified, 0, reason: '``` closes no ~~~ body');

      final backtick = newCalculator().breakLinesSmartly(
        ['```', longLine],
        width,
        inCodeBlock: true,
      );
      expect(backtick.linesModified, 1, reason: 'the default seed is ```');
    });
  });

  group('a range that starts inside a fence body', () {
    // The reformatted range is a *slice* of the document, so a paste that
    // lands between two delimiters carries no opening ``` of its own. The
    // slice-local fence scan reads it as ordinary prose and hard-wraps
    // code the editor renders as a fence.
    List<String> document() => <String>['```dart', longLine, longLine, '```'];

    test('is left unbroken when the caller can say so', () {
      final controller = CodeLineEditingController.fromText(
        document().join('\n'),
      );

      final result = runOn(
        controller,
        endIndex: 2,
        endOffset: longLine.length,
        pastedLength: longLine.length + 1 + longLine.length,
        lineInFenceBody: (index) => index == 1 || index == 2,
      );

      expect(result.reformatted, isFalse);
      expect(controller.codeLines[1].text, longLine);
      expect(controller.codeLines[2].text, longLine);
    });

    test('is broken when the caller offers no fence index', () {
      // The "before" behaviour, kept as the default: a caller with no
      // fence index of its own still gets the slice-local reading.
      final controller = CodeLineEditingController.fromText(
        document().join('\n'),
      );

      final result = runOn(
        controller,
        endIndex: 2,
        endOffset: longLine.length,
        pastedLength: longLine.length + 1 + longLine.length,
      );

      expect(result.reformatted, isTrue);
      expect(controller.codeLines[1].text, isNot(longLine));
    });
  });

  group('where the caret lands after a reflow', () {
    test('it follows the pasted text, not the end of the block', () {
      // ` tail` was already on the line; the paste went in before it. Only
      // the pasted text is reflowed, so ` tail` stays joined to its last
      // piece, space and all, and the caret sits where the pasted text
      // ends — not past a suffix the user did not type.
      final controller = CodeLineEditingController.fromText(' tail');
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 0,
      );
      const pasted = 'wwww xxxx yyyy zzzz aaaa bbbb';
      controller.replaceSelection(pasted);
      expect(controller.selection.baseOffset, pasted.length);

      final result = PasteLineBreaker.run(
        controller: controller,
        calculator: newCalculator(),
        availableWidth: width,
        pasteEnd: controller.selection.extent,
        pastedLength: pasted.length,
      );

      expect(result.reformatted, isTrue);
      expect(
        [for (final line in controller.codeLines.toList()) line.text],
        ['wwww xxxx', 'yyyy zzzz', 'aaaa bbbb tail'],
      );
      expect(controller.selection.baseIndex, 2);
      expect(controller.selection.baseOffset, 'aaaa bbbb'.length);
    });

    test("a paste's trailing space survives and keeps the suffix apart", () {
      // `yyyy zzzzz ` is over the width only by its space: broken as is,
      // the break lands on that space, the piece drops it, and `next` was
      // glued to `zzzzz`.
      final controller = CodeLineEditingController.fromText('next');
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 0,
      );
      const pasted = 'wwww xxxx yyyy zzzzz ';
      controller.replaceSelection(pasted);

      final result = PasteLineBreaker.run(
        controller: controller,
        calculator: newCalculator(),
        availableWidth: width,
        pasteEnd: controller.selection.extent,
        pastedLength: pasted.length,
      );

      expect(result.reformatted, isTrue);
      expect(
        [for (final line in controller.codeLines.toList()) line.text],
        ['wwww xxxx', 'yyyy zzzzz next'],
      );
      expect(controller.selection.baseIndex, 1);
      expect(controller.selection.baseOffset, 'yyyy zzzzz '.length);
    });

    test('a last line the breaker skipped keeps the caret where it was', () {
      // The heading is line-led, so it comes back untouched — and a caret
      // sent to "the end of the last output line" would be sent to the end
      // of a line the reflow never rewrote.
      const heading = '## a heading long enough to need several width lines';
      final controller = CodeLineEditingController.fromText(
        '$longLine\n$heading',
      );

      final result = runOn(
        controller,
        endIndex: 1,
        endOffset: 10,
        pastedLength: longLine.length + 1 + 10,
      );

      expect(result.reformatted, isTrue);
      final lines = [
        for (final line in controller.codeLines.toList()) line.text,
      ];
      expect(lines.last, heading);
      expect(controller.selection.baseIndex, lines.length - 1);
      expect(controller.selection.baseOffset, 10);
    });
  });

  group('start line from a caret and a code-unit count', () {
    test('a multi-line paste ending mid-line starts where it began', () {
      final controller = CodeLineEditingController.fromText(
        '$longLine\n$longLine',
      );
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 12,
      );
      final beforeLength = controller.textLength;
      controller.replaceSelection('ab\ncd');
      final pastedLength = controller.textLength - beforeLength;
      expect(pastedLength, 5);
      expect(controller.codeLines.length, 3);
      expect(controller.codeLines[2].text, longLine);

      final result = PasteLineBreaker.run(
        controller: controller,
        calculator: newCalculator(),
        availableWidth: width,
        pasteEnd: controller.selection.extent,
        pastedLength: pastedLength,
      );

      // The range is [0, 1], and only its pasted span is reflowed: the
      // first half's own text stays whole and `ab` breaks off it, while
      // the second half's old text stays joined to `cd`, over-long or
      // not. The line the paste never reached stays whole.
      expect(result.linesModified, 1);
      expect(
        [for (final line in controller.codeLines.toList()) line.text],
        ['alpha bravo', 'ab', 'cd${longLine.substring(12)}', longLine],
      );
      expect(controller.selection.baseIndex, 2);
      expect(controller.selection.baseOffset, 2);
    });

    test('text before the paste on its first line is never broken', () {
      // The line already overflowed before the paste reached its end; a
      // reflow of the pasted text must not rewrap the user's own line.
      final controller = CodeLineEditingController.fromText(longLine);
      controller.selection = CodeLineSelection.collapsed(
        index: 0,
        offset: longLine.length,
      );
      const pasted = ' wwww xxxx yyyy zzzz aaaa';
      final beforeLength = controller.textLength;
      controller.replaceSelection(pasted);

      final result = PasteLineBreaker.run(
        controller: controller,
        calculator: newCalculator(),
        availableWidth: width,
        pasteEnd: controller.selection.extent,
        pastedLength: controller.textLength - beforeLength,
      );

      expect(result.reformatted, isTrue);
      expect(
        [for (final line in controller.codeLines.toList()) line.text],
        [longLine, 'wwww xxxx', 'yyyy zzzz', 'aaaa'],
      );
      expect(controller.selection.baseIndex, 3);
      expect(controller.selection.baseOffset, 'aaaa'.length);
    });
    test('a single-line paste covers the caret line only', () {
      final controller = CodeLineEditingController.fromText('hello\n$longLine');
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 5,
      );
      final beforeLength = controller.textLength;
      controller.replaceSelection(longLine);
      final pastedLength = controller.textLength - beforeLength;
      expect(pastedLength, longLine.length);
      expect(controller.selection.baseIndex, 0);

      final result = PasteLineBreaker.run(
        controller: controller,
        calculator: newCalculator(),
        availableWidth: width,
        pasteEnd: controller.selection.extent,
        pastedLength: pastedLength,
      );

      expect(result.linesModified, 1);
      expect(controller.codeLines.last.text, longLine);
    });
  });

  group('undo', () {
    test('paste + reformat is a single undo step', () {
      final controller = CodeLineEditingController.fromText('row 0');
      controller.selection = const CodeLineSelection.collapsed(
        index: 0,
        offset: 5,
      );
      final beforeLength = controller.textLength;
      controller.replaceSelection('\n$longLine');
      final pastedLength = controller.textLength - beforeLength;

      final result = PasteLineBreaker.run(
        controller: controller,
        calculator: newCalculator(),
        availableWidth: width,
        pasteEnd: controller.selection.extent,
        pastedLength: pastedLength,
      );
      expect(result.reformatted, isTrue);
      expect(controller.codeLines.length, greaterThan(2));

      controller.undo();

      expect(controller.text, 'row 0');
      expect(controller.codeLines.length, 1);
    });
  });

  group('the ASCII advance pre-filter', () {
    test('short ASCII lines never reach the painter', () {
      final calculator = newCalculator();
      for (int i = 0; i < 200; i++) {
        expect(calculator.lineExceedsWidth(shortLine(i), width), isFalse);
      }
      expect(EditorWidthCalculator.debugLayoutCount, 0);
    });

    test('a non-ASCII line falls through to the painter', () {
      final calculator = newCalculator();
      expect(calculator.lineExceedsWidth('héllo', width), isFalse);
      expect(EditorWidthCalculator.debugLayoutCount, 1);
    });

    test('an over-long ASCII line falls through to the painter', () {
      final calculator = newCalculator();
      expect(calculator.lineExceedsWidth(longLine, width), isTrue);
      expect(EditorWidthCalculator.debugLayoutCount, 1);
    });

    test('the fitting lines of a breaking pass cost no layouts', () {
      final calculator = newCalculator();
      calculator.breakLinesSmartly(
        List<String>.generate(20, (i) => '$longLine $i'),
        width,
      );
      final longOnly = EditorWidthCalculator.debugLayoutCount;
      expect(longOnly, greaterThan(0));

      EditorWidthCalculator.debugLayoutCount = 0;
      calculator.breakLinesSmartly(
        List<String>.generate(
          200,
          (i) => i % 10 == 0 ? '$longLine ${i ~/ 10}' : shortLine(i),
        ),
        width,
      );

      // The same 20 over-long lines, now with 180 fitting ones between
      // them — and those 180 reach the painter zero times.
      expect(EditorWidthCalculator.debugLayoutCount, longOnly);
    });

    test('a fitting remainder ends the break loop without a layout', () {
      final calculator = newCalculator();
      // One over-long ASCII line: every loop turn but the last has to
      // measure (the table only ever proves "fits"), and the last turn —
      // the fitting remainder — is settled by the table alone.
      calculator.breakLinesSmartly([longLine], width);
      final withPreFilter = EditorWidthCalculator.debugLayoutCount;

      EditorWidthCalculator.debugLayoutCount = 0;
      calculator.breakLinesSmartly(['é${longLine.substring(1)}'], width);
      final withoutPreFilter = EditorWidthCalculator.debugLayoutCount;

      expect(withPreFilter, lessThan(withoutPreFilter));
    });

    test('agrees with the painter on 200 random ASCII strings', () {
      final calculator = newCalculator();
      final random = Random(20260904);
      for (int i = 0; i < 200; i++) {
        final text = String.fromCharCodes(
          List<int>.generate(
            random.nextInt(24),
            (_) => 0x20 + random.nextInt(0x5F),
          ),
        );
        expect(
          calculator.lineExceedsWidth(text, width),
          calculator.measureTextWidth(text) > width,
          reason: 'disagreement on "$text"',
        );
      }
    });
  });

  /// The boxes of the test font are all one width, and none is drawn closer to
  /// another; a real font's letters are neither.
  group('with the letters of a real font', () {
    setUpAll(loadGoldenFonts);

    EditorWidthCalculator calculatorOf(double size) => EditorWidthCalculator(
      config: EditorWidthConfig(
        editorContainerKey: GlobalKey(),
        fontSize: size,
        fontFamily: 'Roboto',
      ),
      editorPadding: EdgeInsets.zero,
    );

    test('agrees with the painter on 200 random ASCII strings', () {
      final random = Random(7);
      final calculator = calculatorOf(fontSize);
      for (var i = 0; i < 200; i++) {
        final text = String.fromCharCodes([
          for (var c = 0; c < 1 + random.nextInt(60); c++)
            0x20 + random.nextInt(0x5F),
        ]);
        final painted = calculator.measureTextWidth(text);
        for (final room in [painted - 1, painted, painted + 1, 200.0]) {
          expect(
            calculator.lineExceedsWidth(text, room),
            painted > room,
            reason: '"$text" in $room',
          );
        }
      }
    });

    test('gives a paragraph as wide as the text one row for each line, and '
        'gives none of them away', () {
      const prose =
          'Warm up on the rower first and do not skip it again, then five sets '
          'of squats with a long rest between them, the bar no heavier than '
          'last week, because the knee still speaks up on the way down and '
          'there is no hurry at all. After that two easy sets on the bench, a '
          'walk home through the park, and something warm to eat before it '
          'gets late.';
      for (final size in const [15.0, 16.0, 20.8, 32.0]) {
        for (final room in const [355.0, 640.0, 995.0]) {
          final calculator = calculatorOf(size);
          final lines = calculator.breakLinesSmartly([
            prose,
          ], room - calculator.config.safetyMargin).lines;
          expect(lines.length, greaterThan(1));
          expect(lines.map((line) => line.trim()).join(' '), prose);
          for (final (index, line) in lines.indexed) {
            final painter = TextPainter(
              text: TextSpan(
                text: line,
                style: TextStyle(fontFamily: 'Roboto', fontSize: size),
              ),
              textDirection: TextDirection.ltr,
            )..layout(maxWidth: room);
            final reason = 'line $index at $size in $room';
            expect(painter.computeLineMetrics(), hasLength(1), reason: reason);
            painter.dispose();
            if (index == lines.length - 1) break;
            final next = lines[index + 1].trim().split(' ').first;
            expect(
              calculator.measureTextWidth('${line.trimRight()} $next'),
              greaterThan(room - calculator.config.safetyMargin),
              reason: '$reason ends a word early',
            );
          }
        }
      }
    });
  });

  group('the break-point search', () {
    /// The search as it read before the ASCII seed: `low` starts at 0 and
    /// every step asks the painter.
    int naiveBreakPoint(
      EditorWidthCalculator calculator,
      String text,
      double maxWidth,
    ) {
      int low = 0;
      int high = text.length;
      while (low < high) {
        final mid = (low + high + 1) ~/ 2;
        if (calculator.measureTextWidth(text.substring(0, mid)) <= maxWidth) {
          low = mid;
        } else {
          high = mid - 1;
        }
      }
      return low;
    }

    test('the ASCII seed never moves the break point', () {
      final calculator = newCalculator();
      final random = Random(20260905);
      for (int i = 0; i < 300; i++) {
        final length = 1 + random.nextInt(200);
        final text = String.fromCharCodes(
          List<int>.generate(
            length,
            // Spaces at ~1 in 6 so word boundaries actually occur.
            (_) => random.nextInt(6) == 0 ? 0x20 : 0x21 + random.nextInt(0x5E),
          ),
        );
        for (final maxWidth in const <double>[80, 200, 360]) {
          expect(
            calculator.findBreakPoint(text, maxWidth),
            naiveBreakPoint(calculator, text, maxWidth),
            reason: 'seeded search diverged at $maxWidth on "$text"',
          );
        }
      }
    });

    test('the seed collapses the search for a text barely over the width', () {
      final calculator = newCalculator();
      final text = 'x' * 200;
      // Wide enough for all but the last glyph: the provably-fitting ASCII
      // prefix is then the answer itself and the search has one step left,
      // where the unseeded search still has to bisect the whole length.
      const maxWidth = 199 * fontSize;

      EditorWidthCalculator.debugLayoutCount = 0;
      final seeded = calculator.findBreakPoint(text, maxWidth);
      final seededLayouts = EditorWidthCalculator.debugLayoutCount;

      EditorWidthCalculator.debugLayoutCount = 0;
      final naive = naiveBreakPoint(calculator, text, maxWidth);
      final naiveLayouts = EditorWidthCalculator.debugLayoutCount;

      expect(seeded, 199);
      expect(seeded, naive);
      expect(seededLayouts, lessThanOrEqualTo(1));
      expect(naiveLayouts, greaterThan(seededLayouts));
    });

    test('breaking an ASCII line no longer re-measures the whole line', () {
      const ascii =
          'abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi '
          'abcdefghi abcdefghi abcdefghi abcdefghi abcdefghi ';
      expect(ascii.length, 100);
      // The same line with its first code unit outside ASCII, which
      // disables the pre-filter and the seed for every prefix of it.
      final nonAscii = 'é${ascii.substring(1)}';
      expect(nonAscii.length, 100);

      final calculator = newCalculator();
      EditorWidthCalculator.debugLayoutCount = 0;
      calculator.breakLinesSmartly([ascii], width);
      final asciiLayouts = EditorWidthCalculator.debugLayoutCount;

      EditorWidthCalculator.debugLayoutCount = 0;
      calculator.breakLinesSmartly([nonAscii], width);
      final nonAsciiLayouts = EditorWidthCalculator.debugLayoutCount;

      // Pinned numbers, not just a comparison: a regression that
      // re-measures the whole line on entry, drops the loop's pre-filter,
      // or unseeds `findBreakPoint` shows up here as a bigger number. The
      // non-ASCII line runs the unaided path and is the "before" baseline.
      // Measured numbers, not just a comparison: a regression that
      // re-measures the whole line on entry, drops the loop's pre-filter,
      // or unseeds `findBreakPoint` shows up here as a bigger one. The
      // non-ASCII line runs the unaided path and is the baseline — the gap
      // is narrow because the binary search still asks the painter for
      // every "does this prefix fit", which only an exact prefix-width
      // source (not an upper bound) could remove.
      expect(asciiLayouts, lessThanOrEqualTo(56));
      expect(nonAsciiLayouts, greaterThan(asciiLayouts));
    });

    test('the reformatted corpus is byte-identical to the unseeded output', () {
      // Golden captured from the implementation before the entry-measure
      // removal and the `findBreakPoint` seed. Neither may move a single
      // code unit of the output. The task item has been left whole since
      // list items stopped being width-broken; every other line is
      // the original capture.
      final calculator = newCalculator();
      final result = calculator.breakLinesSmartly(_corpus, width);

      expect(result.linesModified, 9);
      expect(result.lines, _corpusGolden);
    });
  });
}

/// A fixed reformat corpus: prose, an empty line, line-led constructs the
/// breaker must skip, a fence pair, and every protected range kind.
const List<String> _corpus = <String>[
  'row 0',
  'alpha bravo charlie delta echo foxtrot golf hotel',
  '',
  '## a heading long enough to need several width lines',
  r'$+ 25.50 groceries bought at the far side of town',
  '```dart',
  'final answer = compute(alpha, bravo, charlie, delta);',
  '```',
  'see [the docs](https://example.com/a/very/long/path) for more',
  'see [[the docs]] for more',
  'visit https://example.com/a/very/long/path/that/never/ends now',
  'this **bold run must not be split** across a width boundary',
  'trailing spaces here                                   ',
  'a `long inline code run that should stay whole` and more text',
  'short',
  'mixed 12345 67890 abcde fghij klmno pqrst uvwxy zabcd efghi',
  '- [ ] squat 5x5 @100kg and then some more text to force a break',
  '> quoted line long enough to need several width lines of space',
  '| a | b | c | d | e | f | g | h | i | j | k | l | m | n | o |',
  'x',
  'ends with a link [docs](https://example.com/end)',
];

const List<String> _corpusGolden = <String>[
  'row 0',
  'alpha',
  'bravo',
  'charlie',
  'delta echo',
  'foxtrot',
  'golf hotel',
  '',
  '## a heading long enough to need several width lines',
  r'$+ 25.50 groceries bought at the far side of town',
  '```dart',
  'final answer = compute(alpha, bravo, charlie, delta);',
  '```',
  'see',
  '[the docs](https://example.com/a/very/long/path)',
  'for more',
  'see',
  '[[the docs]]',
  'for more',
  'visit',
  'https://example.com/a/very/long/path/that/never/ends',
  'now',
  'this',
  '**bold run must not be split**',
  'across a',
  'width',
  'boundary',
  'trailing',
  'spaces',
  'here',
  'a',
  '`long inline code run that should stay whole`',
  'and more',
  'text',
  'short',
  'mixed',
  '12345',
  '67890',
  'abcde',
  'fghij',
  'klmno',
  'pqrst',
  'uvwxy',
  'zabcd',
  'efghi',
  '- [ ] squat 5x5 @100kg and then some more text to force a break',
  '> quoted line long enough to need several width lines of space',
  '| a | b | c | d | e | f | g | h | i | j | k | l | m | n | o |',
  'x',
  'ends with',
  'a link',
  '[docs](https://example.com/end)',
];
