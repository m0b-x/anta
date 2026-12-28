part of re_editor;

/// Test-only handle on the library-private editor render — the object
/// that owns the display window and, with it, the per-line height
/// contract every caret/handle/IME anchor resolves through.
///
/// The render's widget is private too, so a test cannot reach it by
/// type: [of] walks down from any ancestor [RenderObject] (the one under
/// `find.byType(CodeEditor)` will do) and returns the first code-field
/// render it finds.
@visibleForTesting
class CodeFieldRenderForTesting {
  final _CodeFieldRender _render;

  CodeFieldRenderForTesting._(this._render);

  /// The code-field render at or below [root], or null when [root]
  /// belongs to no editor.
  static CodeFieldRenderForTesting? maybeOf(RenderObject root) {
    if (root is _CodeFieldRender) {
      return CodeFieldRenderForTesting._(root);
    }
    CodeFieldRenderForTesting? found;
    root.visitChildren((RenderObject child) {
      found ??= maybeOf(child);
    });
    return found;
  }

  /// The code-field render at or below [root]. Throws when there is
  /// none, so a test that mis-targets its finder fails loudly.
  static CodeFieldRenderForTesting of(RenderObject root) {
    final CodeFieldRenderForTesting? found = maybeOf(root);
    if (found == null) {
      throw StateError('No code field render below $root.');
    }
    return found;
  }

  /// The base line height — a whole-viewport estimate, never a
  /// per-line anchor.
  double get lineHeight => _render.lineHeight;

  /// Line height of the paragraph at line [index]; see
  /// `_CodeFieldRender.lineHeightOfLine`.
  double lineHeightOfLine(int index) => _render.lineHeightOfLine(index);

  /// Line height of the paragraph under a viewport-local [localOffset];
  /// see `_CodeFieldRender.lineHeightAtOffset`.
  double lineHeightAtOffset(Offset localOffset) =>
      _render.lineHeightAtOffset(localOffset);

  /// Indices of the lines the render laid out for its current display
  /// window, in order — exactly what a frame painted from this layout
  /// shows.
  List<int> get displayedLineIndices => _render._displayParagraphs
      .map((CodeLineRenderParagraph p) => p.index)
      .toList(growable: false);

  /// Where the characters from [start] to [end] of line [index] are drawn,
  /// in global coordinates, one rect per run; empty for a line that is not
  /// laid out.
  List<Rect> rectsOf(int index, int start, int end) {
    final Offset origin = _render.localToGlobal(-_render.paintOffset);
    return [
      for (final CodeLineRenderParagraph p in _render._displayParagraphs)
        if (p.index == index)
          for (final Rect rect
              in p.getRangeRects(TextRange(start: start, end: end)))
            rect.shift(p.offset + origin),
    ];
  }
}

/// Replaces the monotonic clock the controller's typing undo grouping
/// reads, so a test can put a pause between two keystrokes without
/// sleeping; `null` restores the real clock. A test that sets it resets
/// it in a tear-down, since the clock is shared by every controller.
@visibleForTesting
set debugUndoGroupingClock(Duration Function()? clock) {
  _debugUndoGroupingClock = clock;
}

/// Replaces the clock a run of clicks is counted by, so a test can wait
/// between two without sleeping; `null` restores the real one.
@visibleForTesting
set debugClickClock(Duration Function()? clock) {
  _debugClickClock = clock;
}
