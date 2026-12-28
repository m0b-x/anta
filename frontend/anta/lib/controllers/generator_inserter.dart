import 'package:re_editor/re_editor.dart';

import '../utils/generator_series.dart';
import 'shortcut_applier.dart';

/// Writes a rendered Generator series into the note
/// (`docs/bar-generator-roadmap.md` §3.2, "Placement").
///
/// [GeneratorPlan.place] decides what the series does to the lines it lands
/// between; this reads those lines off the editor and turns the answer into
/// one edit. The caller owns the guard around it and what follows, as with
/// `MarkdownShortcutInserter`.
class GeneratorInserter {
  GeneratorInserter._();

  /// Writes [series] over the selection of [controller] and leaves the caret
  /// behind its last character, as one undo entry. [separator] is the one the
  /// series was joined with. An empty series writes nothing, the selection
  /// included.
  static void insert(
    CodeLineEditingController controller, {
    required String series,
    required String separator,
  }) {
    if (series.isEmpty) return;
    final selection = ShortcutApplier.selectionToWrite(controller);
    final lines = controller.codeLines;
    final insertion = GeneratorPlan.place(
      series: series,
      separator: separator,
      textBefore: lines[selection.startIndex].text.substring(
        0,
        selection.startOffset,
      ),
      textAfter: lines[selection.endIndex].text.substring(selection.endOffset),
    );
    final startOffset = selection.startOffset - insertion.replaceBefore;
    // Split as the controller splits what it is handed, or the caret would
    // count other lines than the ones it wrote.
    final written = insertion.text
        .substring(0, insertion.caretOffset)
        .textLines;
    controller.runRevocableOp(() {
      controller.replaceSelection(
        insertion.text,
        CodeLineSelection(
          baseIndex: selection.startIndex,
          baseOffset: startOffset,
          extentIndex: selection.endIndex,
          extentOffset: selection.endOffset,
        ),
      );
      controller.selection = CodeLineSelection.collapsed(
        index: selection.startIndex + written.length - 1,
        offset: (written.length == 1 ? startOffset : 0) + written.last.length,
      );
    });
  }
}
