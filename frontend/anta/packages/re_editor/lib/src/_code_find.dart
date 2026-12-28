part of re_editor;

/// A move to a match by [by], 0 for the one at [index] or else the one find
/// stands at, that may have to wait for the search that is out. Once the text
/// is another than the one it was asked for [over] it comes too late: it would
/// select a match under what is being typed.
class _CodeFindStep {
  final int by;
  final int? index;
  final CodeLines over;
  final bool fromSelection;
  final ValueChanged<bool>? onShown;

  const _CodeFindStep(this.by,
      {required this.over,
      this.index,
      this.fromSelection = false,
      this.onShown});
}

/// The match a step leads to, and whether it lies round the end of the text.
class _CodeFindTarget {
  final int index;
  final bool wrapped;

  const _CodeFindTarget(this.index, {this.wrapped = false});
}

/// What a replacement wrote into [text], from [start] to [end]. It may hold the
/// pattern itself.
class _CodeFindWritten {
  final String text;
  final int start;
  final int end;

  const _CodeFindWritten(this.text, this.start, this.end);

  _CodeFindWritten.at(this.text, CodeLinePosition from, CodeLinePosition to)
      : start = _offsetOf(text, from),
        end = _offsetOf(text, to);

  /// The same in [changed], the text after another change. Null where that is
  /// not all behind it or all before it.
  _CodeFindWritten? movedInto(String changed) {
    if (changed.startsWith(text.substring(0, end))) {
      return _CodeFindWritten(changed, start, end);
    }
    if (changed.endsWith(text.substring(start))) {
      final int by = changed.length - text.length;
      return _CodeFindWritten(changed, start + by, end + by);
    }
    return null;
  }

  CodeLineSelection get place {
    final CodeLinePosition from = _positionOf(start);
    final CodeLinePosition to = _positionOf(end);
    return CodeLineSelection(
        baseIndex: from.index,
        baseOffset: from.offset,
        extentIndex: to.index,
        extentOffset: to.offset);
  }

  CodeLinePosition _positionOf(int offset) {
    final String before = text.substring(0, offset);
    return CodeLinePosition(
        index: '\n'.allMatches(before).length,
        offset: offset - before.lastIndexOf('\n') - 1);
  }

  static int _offsetOf(String text, CodeLinePosition position) {
    int start = 0;
    for (int line = 0; line < position.index; line++) {
      start = text.indexOf('\n', start) + 1;
    }
    return start + position.offset;
  }
}

/// Whether [match] is of what a replacement wrote at [written].
bool _isWritten(CodeLineSelection match, CodeLineSelection? written) =>
    written != null &&
    !match.start.isBefore(written.start) &&
    !match.end.isAfter(written.end);

class _CodeFindControllerImpl extends ValueNotifier<CodeFindValue?>
    implements CodeFindController {
  late final CodeLineEditingController _controller;
  late final _IsolateTasker<_CodeFindPayload, _CodeFindMatches?> _tasker;
  late final TextEditingController _findInputController;
  late final FocusNode _findInputFocusNode;
  late final TextEditingController _replaceInputController;
  late final FocusNode _replaceInputFocusNode;
  late bool _shouldNotUpdateResults;
  late bool _replacingMatch;
  _CodeFindStep? _waitingStep;

  /// Whether a search is out. After a change of the text
  /// [CodeFindValue.searching] does not say so ([showSearching]).
  bool _isOut = false;

  /// The last replacement, until a search has said which match comes behind it:
  /// the caret can be elsewhere by then, and other lines above it.
  _CodeFindWritten? _written;

  @override
  CodeLineSelection? shownMatch;

  _CodeFindControllerImpl(CodeLineEditingController controller,
      [CodeFindValue? value])
      : super(value) {
    _controller = controller is _CodeLineEditingControllerDelegate
        ? controller.delegate
        : controller;
    _controller.addListener(_updateResult);
    _tasker = _IsolateTasker<_CodeFindPayload, _CodeFindMatches?>(
        'CodeFind', _run,
        latestWins: true);
    _findInputController = TextEditingController();
    _findInputController.addListener(_onFindPatternChanged);
    _findInputFocusNode = FocusNode();
    _replaceInputController = TextEditingController();
    _replaceInputFocusNode = FocusNode();
    _shouldNotUpdateResults = false;
    _replacingMatch = false;
    _updateResult();
  }

  @override
  void dispose() {
    super.dispose();
    _controller.removeListener(_updateResult);
    _findInputController.removeListener(_onFindPatternChanged);
    _findInputController.dispose();
    _findInputFocusNode.dispose();
    _replaceInputController.dispose();
    _replaceInputFocusNode.dispose();
    _tasker.close();
  }

  @override
  TextEditingController get findInputController => _findInputController;

  @override
  TextEditingController get replaceInputController => _replaceInputController;

  @override
  FocusNode get findInputFocusNode => _findInputFocusNode;

  @override
  FocusNode get replaceInputFocusNode => _replaceInputFocusNode;

  @override
  List<CodeLineSelection>? get allMatchSelections {
    final List<CodeLineSelection>? matches = value?.result?.matches;
    if (matches == null) {
      return null;
    }
    if (value!.result!.dirty) {
      return null;
    }
    final List<CodeLineSelection> selections = [];
    for (final CodeLineSelection match in matches) {
      final CodeLineSelection? selection = convertMatchToSelection(match);
      if (selection == null) {
        continue;
      }
      selections.add(selection);
    }
    return selections;
  }

  @override
  bool get isUpToDate {
    final CodeFindResult? result = value?.result;
    return result != null &&
        !result.dirty &&
        _controller.codeLines.equals(result.codeLines);
  }

  @override
  CodeLineSelection? get currentMatchSelection {
    final CodeLineSelection? currentMatch = value?.result?.currentMatch;
    if (currentMatch == null) {
      return null;
    }
    if (value!.result!.dirty) {
      return null;
    }
    return convertMatchToSelection(currentMatch);
  }

  @override
  void find(CodeFindOption option) {
    _findInputController.removeListener(_onFindPatternChanged);
    _findInputController.text = option.pattern;
    _findInputController.addListener(_onFindPatternChanged);
    if (value?.option == option) {
      return;
    }
    _waitingStep = null;
    value = (value ?? const CodeFindValue.empty())
        .copyWith(option: option, result: null, searching: true);
    _updateResult();
  }

  @override
  void step({
    required bool forward,
    bool fromSelection = false,
    ValueChanged<bool>? onShown,
  }) =>
      _take(_CodeFindStep(forward ? 1 : -1,
          over: _controller.codeLines,
          fromSelection: fromSelection,
          onShown: onShown));

  @override
  void showMatch({int? index, VoidCallback? onShown}) => _take(_CodeFindStep(0,
      over: _controller.codeLines,
      index: index,
      onShown: onShown == null ? null : (_) => onShown()));

  @override
  void showSearching() {
    if (_isOut) {
      value = value?.copyWith(result: value?.result, searching: true);
    }
  }

  void _take(_CodeFindStep step) {
    final CodeFindValue? current = value;
    if (current == null || current.option.pattern.isEmpty) {
      return;
    }
    if (_isOut) {
      _waitingStep = step;
      showSearching();
      return;
    }
    if (current.result != null) {
      _show(current, step);
    }
  }

  /// Makes [found] the value with [step] taken from it. Where the step leads
  /// is asked before the value is set: whoever hears of it may select the match
  /// find stood at, and the step would count from there. What stands at
  /// [written] is passed over, as by [_indexAfter].
  void _show(CodeFindValue found, _CodeFindStep step,
      {CodeLineSelection? written}) {
    final CodeFindResult result = found.result!;
    final _CodeFindTarget target = step.by == 0
        ? _CodeFindTarget(
            step.index?.clamp(0, result.matches.length - 1) ?? result.index)
        : step.fromSelection
            ? _besideSelection(result.matches,
                forward: step.by > 0, written: written)
            : _beside(result, forward: step.by > 0);
    final CodeFindValue shown = CodeFindValue(
        option: found.option,
        replaceMode: found.replaceMode,
        result: result.copyWith(index: target.index));
    _expandChunkIfNeeded(shown);
    value = shown;
    final CodeLineSelection? match = currentMatchSelection;
    if (match == null) {
      return;
    }
    shownMatch = match;
    // What an input method was composing is let go of, as by a click: its next
    // letter would be written over the same places of the match's line.
    _controller.value = _controller.value
        .copyWith(selection: match, composing: TextRange.empty);
    _controller.makePositionCenterIfInvisible(match.start);
    step.onShown?.call(target.wrapped);
  }

  static _CodeFindTarget _beside(CodeFindResult result,
      {required bool forward}) {
    final int count = result.matches.length;
    final int index = result.index + (forward ? 1 : -1);
    return _CodeFindTarget(index % count,
        wrapped: index < 0 || index >= count);
  }

  _CodeFindTarget _besideSelection(List<CodeLineSelection> matches,
      {required bool forward, CodeLineSelection? written}) {
    final CodeLineSelection from = _controller.unfoldLineSelection;
    // A match of no width lies after the caret that shows it, and before it.
    bool isShown(CodeLineSelection match) =>
        !match.start.isBefore(from.start) && !match.end.isAfter(from.end);
    bool isBeside(CodeLineSelection match) => forward
        ? !match.start.isBefore(from.end)
        : !match.end.isAfter(from.start);
    int nearest(bool Function(CodeLineSelection match) test) =>
        forward ? matches.indexWhere(test) : matches.lastIndexWhere(test);
    final int index = nearest((match) =>
        isBeside(match) && !isShown(match) && !_isWritten(match, written));
    if (index != -1) {
      return _CodeFindTarget(index);
    }
    final int round = nearest((match) => !_isWritten(match, written));
    return _CodeFindTarget(round == -1 ? matches.length - 1 : round,
        wrapped: true);
  }

  @override
  void findMode() {
    _findInputFocusNode.requestFocus();
    final String? autoFilled = _autoFilledPattern();
    _findInputController.removeListener(_onFindPatternChanged);
    if (autoFilled != null) {
      _findInputController.value = TextEditingValue(
          text: autoFilled,
          selection:
              TextSelection(baseOffset: 0, extentOffset: autoFilled.length));
    } else {
      _findInputController.selection = TextSelection(
          baseOffset: 0, extentOffset: _findInputController.text.length);
    }
    _findInputController.addListener(_onFindPatternChanged);
    final CodeFindValue preValue = value ?? const CodeFindValue.empty();
    value = preValue.copyWith(
        option: preValue.option.copyWith(pattern: _findInputController.text),
        result: null,
        searching: true);
    _updateResult();
  }

  @override
  void replaceMode() {
    _replaceInputFocusNode.requestFocus();
    final String? autoFilled = _autoFilledPattern();
    _findInputController.removeListener(_onFindPatternChanged);
    if (autoFilled != null) {
      _findInputController.value = TextEditingValue(
          text: autoFilled,
          selection:
              TextSelection(baseOffset: 0, extentOffset: autoFilled.length));
    } else {
      _findInputController.selection = TextSelection(
          baseOffset: 0, extentOffset: _findInputController.text.length);
    }
    _findInputController.addListener(_onFindPatternChanged);
    final CodeFindValue preValue = value ?? const CodeFindValue.empty();
    value = preValue.copyWith(
        option: preValue.option.copyWith(
          pattern: _findInputController.text,
        ),
        replaceMode: true,
        result: null,
        searching: true);
    _updateResult();
  }

  @override
  void focusOnFindInput() {
    _findInputFocusNode.requestFocus();
    _findInputController.selection = TextSelection(
        baseOffset: 0, extentOffset: _findInputController.text.length);
  }

  @override
  void focusOnReplaceInput() {
    _replaceInputFocusNode.requestFocus();
    _replaceInputController.selection = TextSelection(
        baseOffset: 0, extentOffset: _replaceInputController.text.length);
  }

  @override
  void toggleMode() {
    final CodeFindValue? preValue = value;
    if (preValue == null) {
      return;
    }
    value = preValue.copyWith(
        replaceMode: !preValue.replaceMode, result: preValue.result);
  }

  @override
  void close() {
    _waitingStep = null;
    value = null;
  }

  @override
  void toggleRegex() {
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    _waitingStep = null;
    value = value?.copyWith(
        option: option.copyWith(
          regex: !option.regex,
        ),
        result: null,
        searching: true);
    _updateResult();
  }

  @override
  void toggleCaseSensitive() {
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    _waitingStep = null;
    value = value?.copyWith(
        option: option.copyWith(
          caseSensitive: !option.caseSensitive,
        ),
        result: null,
        searching: true);
    _updateResult();
  }

  @override
  void toggleWholeWord() {
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    _waitingStep = null;
    value = value?.copyWith(
        option: option.copyWith(
          wholeWord: !option.wholeWord,
        ),
        result: null,
        searching: true);
    _updateResult();
  }

  @override
  void previousMatch() {
    final CodeFindResult? result = value?.result;
    if (result == null || result.dirty) {
      return;
    }
    final CodeFindValue newValue = value!.copyWith(result: result.previous);
    _expandChunkIfNeeded(newValue);
    value = newValue;
    if (result.matches.length == 1) {
      final CodeLineSelection? selection = currentMatchSelection;
      if (selection != null) {
        _controller.makePositionCenterIfInvisible(selection.start);
      }
    }
  }

  @override
  void nextMatch() {
    final CodeFindResult? result = value?.result;
    if (result == null || result.dirty) {
      return;
    }
    final CodeFindValue newValue = value!.copyWith(result: result.next);
    _expandChunkIfNeeded(newValue);
    value = newValue;
    if (result.matches.length == 1) {
      final CodeLineSelection? selection = currentMatchSelection;
      if (selection != null) {
        _controller.makePositionCenterIfInvisible(selection.start);
      }
    }
  }

  @override
  void goToMatch(int index) {
    final CodeFindResult? result = value?.result;
    if (result == null || result.dirty || result.matches.isEmpty) {
      return;
    }
    final int target = index.clamp(0, result.matches.length - 1);
    // Re-targeting the match the result already points at skips the
    // value update — nothing changed for listeners — but still scrolls:
    // "go to match N" is a navigation request, and the caller has no
    // other way to bring the current match back into view after the
    // user has scrolled away from it.
    if (target != result.index) {
      final CodeFindValue newValue =
          value!.copyWith(result: result.copyWith(index: target));
      _expandChunkIfNeeded(newValue);
      value = newValue;
    }
    final CodeLineSelection? selection = currentMatchSelection;
    if (selection != null) {
      _controller.makePositionCenterIfInvisible(selection.start);
    }
  }

  @override
  void replaceMatch() {
    final CodeFindResult? result = value?.result;
    // The match may stand elsewhere by now.
    if (result == null || !isUpToDate) {
      return;
    }
    if (currentMatchSelection == null) {
      _expandChunkIfNeeded(value!);
    }
    final CodeLineSelection? selection = currentMatchSelection;
    if (selection == null) {
      return;
    }
    final CodeLines preCodeLines = _controller.codeLines;
    // The search over the new text has to know what was written, and only
    // where it ends says that.
    _shouldNotUpdateResults = true;
    _controller.replaceSelection(_replaceInputController.text, selection);
    _shouldNotUpdateResults = false;
    _written = _CodeFindWritten.at(
        _controller.codeLines.asString(TextLineBreak.lf),
        result.currentMatch!.start,
        _controller.unfoldLineSelection.end);
    _updateResult();
    final CodeFindValue newValue = value!.copyWith(
        result: result.next
            .copyWith(dirty: !preCodeLines.equals(_controller.codeLines)));
    _expandChunkIfNeeded(newValue);
    value = newValue;
  }

  @override
  void replaceAllMatches() {
    final CodeFindResult? result = value?.result;
    if (result == null || result.matches.isEmpty || !isUpToDate) {
      return;
    }
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    final RegExp? regExp = option.regExp;
    if (regExp == null) {
      return;
    }
    _replacingMatch = true;
    final CodeLines preCodeLine = _controller.codeLines;
    _controller.replaceAll(regExp, _replaceInputController.text);
    value = value?.copyWith(
        result:
            result.copyWith(dirty: !preCodeLine.equals(_controller.codeLines)));
    _replacingMatch = false;
  }

  @override
  CodeLineSelection? convertMatchToSelection(CodeLineSelection match) {
    final CodeLineIndex baseIndex =
        _controller.lineIndex2Index(match.baseIndex);
    if (baseIndex.chunkIndex >= 0) {
      // This match is in a collapsed chunk, invisble
      return null;
    }
    final CodeLineIndex extentIndex;
    if (match.isSameLine) {
      extentIndex = baseIndex;
    } else {
      extentIndex = _controller.lineIndex2Index(match.extentIndex);
    }
    if (extentIndex.chunkIndex >= 0) {
      // This match is in a collapsed chunk, invisble
      return null;
    }
    return match.copyWith(
        baseIndex: baseIndex.index, extentIndex: extentIndex.index);
  }

  void _onFindPatternChanged() {
    final CodeFindOption? option = value?.option;
    if (option == null) {
      return;
    }
    if (_findInputController.text == option.pattern) {
      return;
    }
    _waitingStep = null;
    value = value?.copyWith(
        option: option.copyWith(
          pattern: _findInputController.text,
        ),
        result: null,
        searching: true);
    _updateResult();
  }

  String? _autoFilledPattern() {
    final CodeLineSelection selection = _controller.selection;
    if (selection.isCollapsed || !selection.isSameLine) {
      return null;
    }
    return _controller.selectedText;
  }

  void _updateResult() {
    if (_shouldNotUpdateResults) {
      return;
    }
    final CodeFindOption? option = value?.option;
    if (option == null || option.pattern.isEmpty) {
      _isOut = false;
      value = value?.copyWith(result: null, searching: false);
      return;
    }
    final bool optionChanged = value?.result?.option != option;
    if (optionChanged) {
      _written = null;
    }
    if (!optionChanged &&
        _controller.codeLines.equals(value?.result?.codeLines)) {
      _isOut = false;
      _written = null;
      final CodeFindResult result = value!.result!;
      // Taken back before the search after it was answered, a replacement
      // leaves the matches it was made in, and the run that is out will not
      // say so: its text is gone.
      value = value!.copyWith(
          result: result.dirty
              ? result.copyWith(
                  index: _indexAt(
                      result.matches, _controller.unfoldLineSelection),
                  dirty: false)
              : result,
          searching: false);
      _waitingStep = null;
      return;
    }
    // The isolate gets the text and sends back positions only; the result
    // is stamped here with the lines it was searched over, which never
    // cross to the isolate and back.
    final CodeLines codeLines = _controller.codeLines;
    final String text = codeLines.asString(TextLineBreak.lf);
    _written = _written?.movedInto(text);
    final CodeLineSelection? written = _written?.place;
    final _CodeFindPayload payload = _CodeFindPayload(
        text: text,
        selection: written == null
            ? _controller.unfoldLineSelection
            : CodeLineSelection.fromPosition(position: written.end),
        option: option,
        forwardMatch: !_replacingMatch && written == null,
        written: written);
    _isOut = true;
    _tasker.run(payload, (found) {
      // The text moved on while the run was out: its positions would paint
      // over other text. Nothing newer was queued behind it because the
      // listener found the current result already over the text (an undo
      // back to it), so that result stands; marking this one dirty instead
      // would swap it for a disabled one.
      if (!_controller.codeLines.equals(codeLines)) {
        return;
      }
      _isOut = false;
      _written = null;
      final CodeFindResult? result = found == null
          ? null
          : CodeFindResult(
              index: found.index,
              matches: found.matches,
              option: option,
              codeLines: codeLines,
              dirty: false);
      if (option == value?.option) {
        final CodeFindValue newValue =
            value!.copyWith(result: result, searching: false);
        final _CodeFindStep? waiting = _waitingStep;
        _waitingStep = null;
        if (waiting != null &&
            result != null &&
            waiting.over.equals(codeLines)) {
          _show(newValue, waiting, written: written);
          return;
        }
        if (optionChanged) {
          _expandChunkIfNeeded(newValue);
        }
        value = newValue;
      } else {
        value = value?.copyWith(result: null, searching: false);
      }
    });
  }

  void _expandChunkIfNeeded(CodeFindValue value) {
    _shouldNotUpdateResults = true;
    final CodeLineSelection? match = value.result?.currentMatch;
    if (match != null) {
      _expandChunkIfSelectionInvisible(match);
    }
    _shouldNotUpdateResults = false;
  }

  void _expandChunkIfSelectionInvisible(CodeLineSelection match) {
    if (match.isSameLine) {
      final CodeLineIndex start = _controller.lineIndex2Index(match.startIndex);
      if (start.chunkIndex < 0) {
        return;
      }
      _controller.expandChunk(start.index);
    } else {
      final CodeLineIndex start = _controller.lineIndex2Index(match.startIndex);
      final CodeLineIndex end = _controller.lineIndex2Index(match.endIndex);
      if (start.chunkIndex >= 0) {
        _controller.expandChunk(start.index);
      } else if (end.chunkIndex >= 0) {
        _controller.expandChunk(end.index);
      } else {
        return;
      }
    }
    // If the selection is in a nested chunk, we should expand the chunk from outside one by one
    _expandChunkIfSelectionInvisible(match);
  }

  @pragma('vm:entry-point')
  static _CodeFindMatches? _run(_CodeFindPayload payload) {
    final RegExp? regExp = payload.option.regExp;
    if (regExp == null) {
      return null;
    }
    final List<CodeLineSelection> selections =
        CodeFindPositions.map(payload.text, regExp.allMatches(payload.text));
    if (selections.isEmpty) {
      return null;
    }
    return _CodeFindMatches(
        index: payload.forwardMatch
            ? _indexAt(selections, payload.selection)
            : _indexAfter(selections, payload.selection,
                written: payload.written),
        matches: selections);
  }

  /// The last match that [selection] lies in or behind, else the first.
  static int _indexAt(
      List<CodeLineSelection> matches, CodeLineSelection selection) {
    int index = matches.length - 1;
    for (; index > 0; index--) {
      if (matches[index].contains(selection)) {
        break;
      }
      if (matches[index].endIndex < selection.startIndex) {
        break;
      }
      if (matches[index].endIndex == selection.startIndex &&
          matches[index].endOffset <= selection.startOffset) {
        break;
      }
    }
    return index;
  }

  /// The first match that [selection] lies in or before, else the last.
  ///
  /// What stands at [written] is a replacement, and may hold the pattern
  /// itself. It is passed over while there is another match. Behind the last
  /// one comes the text's first then, and not the one before it: that is a
  /// replacement too, the two would take turns, and what stands above the first
  /// of them would never have one.
  static int _indexAfter(
      List<CodeLineSelection> matches, CodeLineSelection selection,
      {CodeLineSelection? written}) {
    for (int index = 0; index < matches.length; index++) {
      final CodeLineSelection match = matches[index];
      if (_isWritten(match, written)) {
        continue;
      }
      if (match.contains(selection) ||
          match.startIndex > selection.endIndex ||
          (match.startIndex == selection.endIndex &&
              match.startOffset >= selection.endOffset)) {
        return index;
      }
    }
    if (!matches.any((match) => _isWritten(match, written))) {
      return matches.length - 1;
    }
    final int first =
        matches.indexWhere((match) => !_isWritten(match, written));
    return first == -1 ? matches.length - 1 : first;
  }
}

/// Maps a find's matches over a document's text — its lines joined by `\n`,
/// chunks expanded — to line selections in one forward pass.
///
/// The matches arrive in order and never overlap, so one cursor walks the
/// text once, counting line breaks as it goes. The old lookup re-walked the
/// lines from the top for every position: quadratic on a long note with
/// many hits. A position on a line break maps to the end of its line, as it
/// did.
@visibleForTesting
class CodeFindPositions {
  CodeFindPositions._();

  /// How many code units the last [map] stepped over — the pin that each
  /// is stepped once, never re-walked.
  static int lastSteps = 0;

  static List<CodeLineSelection> map(String text, Iterable<Match> matches) {
    final List<CodeLineSelection> selections = [];
    int cursor = 0;
    int line = 0;
    int lineStart = 0;
    for (final Match match in matches) {
      for (; cursor < match.start; cursor++) {
        if (text.codeUnitAt(cursor) == 0x0A) {
          line++;
          lineStart = cursor + 1;
        }
      }
      final int baseIndex = line;
      final int baseOffset = match.start - lineStart;
      for (; cursor < match.end; cursor++) {
        if (text.codeUnitAt(cursor) == 0x0A) {
          line++;
          lineStart = cursor + 1;
        }
      }
      selections.add(CodeLineSelection(
          baseIndex: baseIndex,
          baseOffset: baseOffset,
          extentIndex: line,
          extentOffset: match.end - lineStart));
    }
    lastSteps = cursor;
    return selections;
  }
}

class _CodeFindPayload {
  final String text;
  final CodeLineSelection selection;
  final CodeFindOption option;
  final bool forwardMatch;
  final CodeLineSelection? written;

  const _CodeFindPayload({
    required this.text,
    required this.selection,
    required this.option,
    required this.forwardMatch,
    this.written,
  });
}

/// What a find run sends back: positions, never the document.
class _CodeFindMatches {
  final int index;
  final List<CodeLineSelection> matches;

  const _CodeFindMatches({required this.index, required this.matches});
}
