part of re_editor;

/// Scrolls by a page and leaves the caret where it is.
class _MacScrollPageIntent extends Intent {
  final bool forward;
  const _MacScrollPageIntent(this.forward);
}

/// Extends the selection by a page.
class _MacExtendPageIntent extends Intent {
  final bool forward;
  const _MacExtendPageIntent(this.forward);
}

/// Moves the caret, or with [extend] the selection's end, to the edge of the
/// row it is drawn on, where the line's edge intents know the line alone.
class _MacRowEdgeIntent extends Intent {
  final bool forward;
  final bool extend;
  const _MacRowEdgeIntent(this.forward, {this.extend = false});
}

/// Extends the selection to the edge of the line, then line by line.
class _MacExtendLineIntent extends Intent {
  final bool forward;
  const _MacExtendLineIntent(this.forward);
}

class _MacDeleteToRowStartIntent extends CodeShortcutEditableIntent {
  const _MacDeleteToRowStartIntent();
}

/// Takes the rest of the line, or at its end the line break.
class _MacKillIntent extends CodeShortcutEditableIntent {
  const _MacKillIntent();
}

/// Puts back what [_MacKillIntent] took.
class _MacYankIntent extends CodeShortcutEditableIntent {
  const _MacYankIntent();
}

/// Breaks the line after the caret.
class _MacOpenLineIntent extends CodeShortcutEditableIntent {
  const _MacOpenLineIntent();
}

/// Hands the keys to the control after the text, or the one before it.
class _MacLeaveTextIntent extends Intent {
  final bool forward;
  const _MacLeaveTextIntent(this.forward);
}

/// One of each kind the action table takes in for [CodeEditor.macText]; an
/// action is found by its intent's type.
const List<Intent> _kMacIntents = [
  _MacScrollPageIntent(true),
  _MacExtendPageIntent(true),
  _MacRowEdgeIntent(true),
  _MacExtendLineIntent(true),
  _MacDeleteToRowStartIntent(),
  _MacKillIntent(),
  _MacYankIntent(),
  _MacOpenLineIntent(),
  _MacLeaveTextIntent(true),
];

/// The keys that never get as far as a selector, or must not. The app's own
/// shortcuts take the page keys for the nearest scrollable, and the Mac's
/// table the arrows; ⌃⇥ does come, and is here for its two directions to be
/// told apart by the key and not by the character a layout gives it. For the
/// last seven the system's own text view would write as well, before it names
/// the command: ⌃Y the piece it cut itself, ⌃O and the Returns a break, that of
/// ⌃↩ no line's end in a note.
const Map<ShortcutActivator, Intent> _kMacTextActivators = {
  SingleActivator(LogicalKeyboardKey.pageUp): _MacScrollPageIntent(false),
  SingleActivator(LogicalKeyboardKey.pageDown): _MacScrollPageIntent(true),
  SingleActivator(LogicalKeyboardKey.pageUp, shift: true):
      _MacExtendPageIntent(false),
  SingleActivator(LogicalKeyboardKey.pageDown, shift: true):
      _MacExtendPageIntent(true),
  SingleActivator(LogicalKeyboardKey.pageUp, alt: true):
      CodeShortcutCursorMovePageIntent(false),
  SingleActivator(LogicalKeyboardKey.pageDown, alt: true):
      CodeShortcutCursorMovePageIntent(true),
  SingleActivator(LogicalKeyboardKey.arrowLeft, meta: true):
      _MacRowEdgeIntent(false),
  SingleActivator(LogicalKeyboardKey.arrowRight, meta: true):
      _MacRowEdgeIntent(true),
  SingleActivator(LogicalKeyboardKey.arrowLeft, shift: true, meta: true):
      _MacRowEdgeIntent(false, extend: true),
  SingleActivator(LogicalKeyboardKey.arrowRight, shift: true, meta: true):
      _MacRowEdgeIntent(true, extend: true),
  SingleActivator(LogicalKeyboardKey.backspace, meta: true):
      _MacDeleteToRowStartIntent(),
  SingleActivator(LogicalKeyboardKey.tab, control: true):
      _MacLeaveTextIntent(true),
  SingleActivator(LogicalKeyboardKey.tab, control: true, shift: true):
      _MacLeaveTextIntent(false),
  SingleActivator(LogicalKeyboardKey.keyK, control: true): _MacKillIntent(),
  SingleActivator(LogicalKeyboardKey.keyY, control: true): _MacYankIntent(),
  SingleActivator(LogicalKeyboardKey.keyO, control: true): _MacOpenLineIntent(),
  SingleActivator(LogicalKeyboardKey.enter, alt: true):
      CodeShortcutNewLineIntent(),
  SingleActivator(LogicalKeyboardKey.numpadEnter, alt: true):
      CodeShortcutNewLineIntent(),
  SingleActivator(LogicalKeyboardKey.enter, control: true):
      CodeShortcutNewLineIntent(),
  SingleActivator(LogicalKeyboardKey.numpadEnter, control: true):
      CodeShortcutNewLineIntent(),
};

/// What the system's key bindings send as selectors, for a read-only text:
/// it has no input connection, so no selector ever reaches it.
const Map<ShortcutActivator, Intent> _kMacReadOnlyActivators = {
  SingleActivator(LogicalKeyboardKey.keyA, control: true):
      CodeShortcutCursorMoveLineEdgeIntent(false),
  SingleActivator(LogicalKeyboardKey.keyE, control: true):
      CodeShortcutCursorMoveLineEdgeIntent(true),
  SingleActivator(LogicalKeyboardKey.keyB, control: true):
      CodeShortcutCursorMoveIntent(AxisDirection.left),
  SingleActivator(LogicalKeyboardKey.keyF, control: true):
      CodeShortcutCursorMoveIntent(AxisDirection.right),
  SingleActivator(LogicalKeyboardKey.keyP, control: true):
      CodeShortcutCursorMoveIntent(AxisDirection.up),
  SingleActivator(LogicalKeyboardKey.keyN, control: true):
      CodeShortcutCursorMoveIntent(AxisDirection.down),
  SingleActivator(LogicalKeyboardKey.keyV, control: true):
      CodeShortcutCursorMovePageIntent(true),
  SingleActivator(LogicalKeyboardKey.keyA, control: true, shift: true):
      CodeShortcutSelectionExtendLineEdgeIntent(false),
  SingleActivator(LogicalKeyboardKey.keyE, control: true, shift: true):
      CodeShortcutSelectionExtendLineEdgeIntent(true),
  SingleActivator(LogicalKeyboardKey.keyB, control: true, shift: true):
      CodeShortcutSelectionExtendIntent(AxisDirection.left),
  SingleActivator(LogicalKeyboardKey.keyF, control: true, shift: true):
      CodeShortcutSelectionExtendIntent(AxisDirection.right),
  SingleActivator(LogicalKeyboardKey.keyP, control: true, shift: true):
      CodeShortcutSelectionExtendIntent(AxisDirection.up),
  SingleActivator(LogicalKeyboardKey.keyN, control: true, shift: true):
      CodeShortcutSelectionExtendIntent(AxisDirection.down),
  SingleActivator(LogicalKeyboardKey.keyV, control: true, shift: true):
      _MacExtendPageIntent(true),
  SingleActivator(LogicalKeyboardKey.keyB, control: true, alt: true):
      CodeShortcutCursorMoveWordBoundaryIntent(false),
  SingleActivator(LogicalKeyboardKey.keyF, control: true, alt: true):
      CodeShortcutCursorMoveWordBoundaryIntent(true),
  SingleActivator(LogicalKeyboardKey.keyB,
          control: true, alt: true, shift: true):
      CodeShortcutSelectionExtendWordBoundaryIntent(true),
  SingleActivator(LogicalKeyboardKey.keyF,
          control: true, alt: true, shift: true):
      CodeShortcutSelectionExtendWordBoundaryIntent(false),
  SingleActivator(LogicalKeyboardKey.arrowUp, alt: true, shift: true):
      _MacExtendLineIntent(false),
  SingleActivator(LogicalKeyboardKey.arrowDown, alt: true, shift: true):
      _MacExtendLineIntent(true),
  SingleActivator(LogicalKeyboardKey.arrowUp, control: true):
      _MacScrollPageIntent(false),
  SingleActivator(LogicalKeyboardKey.arrowDown, control: true):
      _MacScrollPageIntent(true),
  SingleActivator(LogicalKeyboardKey.arrowLeft, control: true):
      _MacRowEdgeIntent(false),
  SingleActivator(LogicalKeyboardKey.arrowRight, control: true):
      _MacRowEdgeIntent(true),
  SingleActivator(LogicalKeyboardKey.arrowLeft, control: true, shift: true):
      _MacRowEdgeIntent(false, extend: true),
  SingleActivator(LogicalKeyboardKey.arrowRight, control: true, shift: true):
      _MacRowEdgeIntent(true, extend: true),
};

/// The system's names for what a key does to a text, by the person's own key
/// bindings, and the intent of the same meaning. "Line" in a name is the
/// drawn row, "paragraph" the line. Extending by a word goes crosswise, as
/// in the shortcut table: those two intents have each other's direction.
/// Missing on purpose is whatever inserts text (`yank:`,
/// `insertNewlineIgnoringFieldEditor:`, `insertLineBreak:`): that text has
/// come as typing by the time the name does.
const Map<String, Intent> _kMacSelectorIntents = {
  'moveLeft:': CodeShortcutCursorMoveIntent(AxisDirection.left),
  'moveRight:': CodeShortcutCursorMoveIntent(AxisDirection.right),
  'moveBackward:': CodeShortcutCursorMoveIntent(AxisDirection.left),
  'moveForward:': CodeShortcutCursorMoveIntent(AxisDirection.right),
  'moveUp:': CodeShortcutCursorMoveIntent(AxisDirection.up),
  'moveDown:': CodeShortcutCursorMoveIntent(AxisDirection.down),
  'moveLeftAndModifySelection:':
      CodeShortcutSelectionExtendIntent(AxisDirection.left),
  'moveRightAndModifySelection:':
      CodeShortcutSelectionExtendIntent(AxisDirection.right),
  'moveBackwardAndModifySelection:':
      CodeShortcutSelectionExtendIntent(AxisDirection.left),
  'moveForwardAndModifySelection:':
      CodeShortcutSelectionExtendIntent(AxisDirection.right),
  'moveUpAndModifySelection:':
      CodeShortcutSelectionExtendIntent(AxisDirection.up),
  'moveDownAndModifySelection:':
      CodeShortcutSelectionExtendIntent(AxisDirection.down),
  'moveWordLeft:': CodeShortcutCursorMoveWordBoundaryIntent(false),
  'moveWordRight:': CodeShortcutCursorMoveWordBoundaryIntent(true),
  'moveWordBackward:': CodeShortcutCursorMoveWordBoundaryIntent(false),
  'moveWordForward:': CodeShortcutCursorMoveWordBoundaryIntent(true),
  'moveWordLeftAndModifySelection:':
      CodeShortcutSelectionExtendWordBoundaryIntent(true),
  'moveWordRightAndModifySelection:':
      CodeShortcutSelectionExtendWordBoundaryIntent(false),
  'moveWordBackwardAndModifySelection:':
      CodeShortcutSelectionExtendWordBoundaryIntent(true),
  'moveWordForwardAndModifySelection:':
      CodeShortcutSelectionExtendWordBoundaryIntent(false),
  'moveToLeftEndOfLine:': _MacRowEdgeIntent(false),
  'moveToRightEndOfLine:': _MacRowEdgeIntent(true),
  'moveToBeginningOfLine:': _MacRowEdgeIntent(false),
  'moveToEndOfLine:': _MacRowEdgeIntent(true),
  'moveToLeftEndOfLineAndModifySelection:':
      _MacRowEdgeIntent(false, extend: true),
  'moveToRightEndOfLineAndModifySelection:':
      _MacRowEdgeIntent(true, extend: true),
  'moveToBeginningOfLineAndModifySelection:':
      _MacRowEdgeIntent(false, extend: true),
  'moveToEndOfLineAndModifySelection:': _MacRowEdgeIntent(true, extend: true),
  'moveToBeginningOfParagraph:': CodeShortcutCursorMoveLineEdgeIntent(false),
  'moveToEndOfParagraph:': CodeShortcutCursorMoveLineEdgeIntent(true),
  'moveToBeginningOfParagraphAndModifySelection:':
      CodeShortcutSelectionExtendLineEdgeIntent(false),
  'moveToEndOfParagraphAndModifySelection:':
      CodeShortcutSelectionExtendLineEdgeIntent(true),
  'moveParagraphBackwardAndModifySelection:': _MacExtendLineIntent(false),
  'moveParagraphForwardAndModifySelection:': _MacExtendLineIntent(true),
  'moveToBeginningOfDocument:': CodeShortcutCursorMoveDocEdgeIntent(false),
  'moveToEndOfDocument:': CodeShortcutCursorMoveDocEdgeIntent(true),
  'moveToBeginningOfDocumentAndModifySelection:':
      CodeShortcutSelectionExtendPageEdgeIntent(false),
  'moveToEndOfDocumentAndModifySelection:':
      CodeShortcutSelectionExtendPageEdgeIntent(true),
  'scrollPageUp:': _MacScrollPageIntent(false),
  'scrollPageDown:': _MacScrollPageIntent(true),
  'pageUp:': CodeShortcutCursorMovePageIntent(false),
  'pageDown:': CodeShortcutCursorMovePageIntent(true),
  'pageUpAndModifySelection:': _MacExtendPageIntent(false),
  'pageDownAndModifySelection:': _MacExtendPageIntent(true),
  'deleteBackward:': CodeShortcutDeleteIntent(false),
  'deleteBackwardByDecomposingPreviousCharacter:':
      CodeShortcutDeleteIntent(false),
  'deleteForward:': CodeShortcutDeleteIntent(true),
  'deleteWordBackward:': ShortcutWordDeleteDirectionIntent(false),
  'deleteWordForward:': ShortcutWordDeleteDirectionIntent(true),
  'deleteToBeginningOfLine:': _MacDeleteToRowStartIntent(),
  'deleteToBeginningOfParagraph:': ShortcutLineDeleteDirectionIntent(false),
  'deleteToEndOfParagraph:': _MacKillIntent(),
  'transpose:': CodeShortcutTransposeCharactersIntent(),
  'selectNextKeyView:': _MacLeaveTextIntent(true),
  'selectPreviousKeyView:': _MacLeaveTextIntent(false),
};

/// What the keys of a Mac's text do beyond the intents every desktop has,
/// and what ⌃K took: the editor's own, never the clipboard's.
class _CodeMacKeys {
  String _taken = '';

  /// The text and the caret as the last ⌃K left them: while both are the
  /// same objects still, the next one goes on with the piece.
  CodeLines? _linesAfterTaking;
  CodeLineSelection? _selectionAfterTaking;

  void take(CodeLineEditingController controller) {
    final CodeLines lines = controller.codeLines;
    final CodeLineSelection selection = controller.selection;
    final String rest =
        controller.extentLine.text.substring(selection.extentOffset);
    final String piece = !selection.isCollapsed
        ? controller.selectedText
        : rest.isEmpty
            ? '\n'
            : rest;
    controller.deleteLineForward();
    if (identical(controller.codeLines, lines)) {
      // The text's end, where there is nothing to take.
      return;
    }
    final bool goesOn = identical(lines, _linesAfterTaking) &&
        identical(selection, _selectionAfterTaking);
    _taken = goesOn ? _taken + piece : piece;
    _linesAfterTaking = controller.codeLines;
    _selectionAfterTaking = controller.selection;
  }

  void putBack(CodeLineEditingController controller) {
    if (_taken.isNotEmpty) {
      controller.restoreText(_taken);
    }
  }

  /// [CodeLineSelection.withoutNextLine] from here on, ahead of a command for
  /// the selected lines. Whether that is another selection.
  static bool leaveNextLineOut(CodeLineEditingController controller) {
    final CodeLineSelection selection = controller.selection;
    controller.selection = selection.withoutNextLine(controller.codeLines);
    return controller.selection != selection;
  }

  /// Breaks the line and stays before the break. As text put back and not as
  /// one typed: a list would go on in the new line, and the caret, on its way
  /// back over one character, end up in the marker.
  static void openLine(CodeLineEditingController controller) {
    final CodeLinePosition caret = controller.selection.start;
    controller.restoreText('\n');
    controller.selection = CodeLineSelection.fromPosition(position: caret);
    controller.makeCursorVisible();
  }

  static void scrollPage(_CodeShortcutActions actions,
      {required bool forward}) {
    if (actions.selectionOverlayController.isToolbarShown) {
      // It would stay where the text it was opened for has gone from.
      actions.selectionOverlayController.hideToolbar();
    }
    actions.inputController._render?.scrollByPage(forward: forward);
  }

  static void extendPage(_CodeShortcutActions actions,
      {required bool forward}) {
    final CodeLineEditingController controller = actions.editingController;
    final CodeLinePosition? to = actions.inputController._render
        ?.goByPage(controller.selection.extent, forward: forward);
    if (to != null) {
      _extendTo(controller, to);
    }
  }

  static void extendLine(CodeLineEditingController controller,
      {required bool forward}) {
    final CodeLinePosition extent = controller.selection.extent;
    final int last = controller.codeLines.length - 1;
    final int index;
    if (forward) {
      index = extent.offset < controller.extentLine.length
          ? extent.index
          : min(extent.index + 1, last);
    } else {
      index = extent.offset > 0 ? extent.index : max(extent.index - 1, 0);
    }
    _extendTo(
        controller,
        CodeLinePosition(
            index: index,
            offset: forward ? controller.codeLines[index].length : 0));
    controller.makeCursorVisible();
  }

  /// On the line's first row this is the line's own edge, with its stop
  /// where the text begins after the indentation.
  static void goToRowEdge(
      _CodeShortcutActions actions, _MacRowEdgeIntent intent) {
    final CodeLineEditingController controller = actions.editingController;
    final CodeLinePosition extent = controller.selection.extent;
    final TextRange? row = actions.inputController._render?.rowAt(extent);
    if (row == null) {
      return;
    }
    if (intent.forward && row.end >= controller.extentLine.length) {
      intent.extend
          ? controller.extendSelectionToLineEnd()
          : controller.moveCursorToLineEnd();
      return;
    }
    if (!intent.forward && row.start == 0) {
      intent.extend
          ? controller.extendSelectionToLineStart()
          : controller.moveCursorToLineStart();
      return;
    }
    // One offset is this row's end and the next one's start; the affinity
    // says which.
    final CodeLinePosition to = CodeLinePosition(
      index: extent.index,
      offset: intent.forward ? row.end : row.start,
      affinity:
          intent.forward ? TextAffinity.upstream : TextAffinity.downstream,
    );
    if (intent.extend) {
      _extendTo(controller, to);
    } else {
      controller.selection = CodeLineSelection.fromPosition(position: to);
    }
    controller.makeCursorVisible();
  }

  /// At the row's start it takes the character before it, as at the line's.
  static void deleteToRowStart(_CodeShortcutActions actions) {
    final CodeLineEditingController controller = actions.editingController;
    final CodeLineSelection selection = controller.selection;
    final TextRange? row =
        actions.inputController._render?.rowAt(selection.extent);
    if (row == null || row.start == 0 || !selection.isCollapsed) {
      controller.deleteLineBackward();
    } else if (selection.extentOffset <= row.start) {
      controller.runRevocableOp(controller.deleteBackward);
    } else {
      controller.replaceSelection(
          '',
          CodeLineSelection(
            baseIndex: selection.extentIndex,
            baseOffset: row.start,
            extentIndex: selection.extentIndex,
            extentOffset: selection.extentOffset,
          ));
    }
  }

  /// Goes round among the controls of the text's own scope: from the last of
  /// them the plain way on leads out of it, to whatever stands beside.
  static void leaveText(FocusNode text, {required bool forward}) {
    final BuildContext? context = text.context;
    if (context == null) {
      return;
    }
    final FocusTraversalPolicy policy = FocusTraversalGroup.of(context);
    final FocusNode? first =
        policy.findFirstFocus(text, ignoreCurrentFocus: true);
    final FocusNode last =
        policy.findLastFocus(text, ignoreCurrentFocus: true);
    if (forward) {
      text == last ? first?.requestFocus() : text.nextFocus();
    } else {
      text == first ? last.requestFocus() : text.previousFocus();
    }
    // The way back scrolls towards the start alone, and the last button of a
    // row that is wider than its place lies past the end.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      final BuildContext? context =
          FocusManager.instance.primaryFocus?.context;
      if (context == null || !context.mounted || text.hasPrimaryFocus) {
        return;
      }
      for (final ScrollPositionAlignmentPolicy policy in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        Scrollable.ensureVisible(context, alignmentPolicy: policy);
      }
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  static void _extendTo(
      CodeLineEditingController controller, CodeLinePosition to) {
    controller.selection = controller.selection.copyWith(
        extentIndex: to.index,
        extentOffset: to.offset,
        extentAffinity: to.affinity);
  }
}
