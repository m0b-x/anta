import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:re_editor/re_editor.dart';

/// Result states for replace operations
sealed class ReplaceResultState {
  const ReplaceResultState();
}

final class ReplaceSuccessState extends ReplaceResultState {
  final String newContent;
  final int replacementCount;
  final int cursorPosition;

  const ReplaceSuccessState({
    required this.newContent,
    required this.replacementCount,
    required this.cursorPosition,
  });
}

final class ReplaceFailureState extends ReplaceResultState {
  final String reason;

  const ReplaceFailureState(this.reason);
}

/// Search match representation for external use
class SearchMatch {
  final int start;
  final int end;
  final int lineNumber;

  const SearchMatch({
    required this.start,
    required this.end,
    required this.lineNumber,
  });

  int get length => end - start;
}

/// One row of the jump-to-match list: the match's line, a trimmed slice of
/// that line, and where inside the slice the hit sits so the UI can bold it.
class SearchMatchPreview {
  final int index;
  final int lineNumber;
  final String snippet;
  final int highlightStart;
  final int highlightEnd;
  final bool trimmedStart;
  final bool trimmedEnd;

  const SearchMatchPreview({
    required this.index,
    required this.lineNumber,
    required this.snippet,
    required this.highlightStart,
    required this.highlightEnd,
    required this.trimmedStart,
    required this.trimmedEnd,
  });
}

/// What a find looks for: the words as they were typed, and the options.
typedef _FindQuery = ({
  String query,
  bool caseSensitive,
  bool regex,
  bool wholeWord,
});

typedef _Replacement = ({CodeLines before, CodeLines after});

/// A search controller that wraps re_editor's CodeFindController
/// to leverage native search functionality for better performance.
///
/// This controller maintains the same API as the old NoteSearchController
/// so the UI doesn't need to change.
///
/// Also supports a "preview mode" for searching without CodeFindController,
/// useful when the editor is not mounted (e.g., preview mode).
class ReEditorSearchController extends ChangeNotifier {
  ReEditorSearchController({this.onSessionEnded});

  /// Hears that the search was closed from within the text, whose Escape ends
  /// the fork's session and knows nothing of the bar over it.
  ///
  /// With it the search and that session are one thing, opened by [open] and
  /// never by [openSearch]: what was looked for is kept for the next time, and
  /// the match stood at is selected in the text wherever the keys are. Null
  /// leaves the bar open over an ended session.
  final VoidCallback? onSessionEnded;

  /// What was looked for last, with its options, for as long as the host
  /// lives.
  _FindQuery? _last;

  /// What the fork looks for while [onSessionEnded] has a listener: its own
  /// value is gone as its session ends, and with an editor that is mounted
  /// anew.
  CodeFindOption? _standingOption;

  /// The text on both sides of each replacement. ⌘Z in the bar takes one back
  /// while the text's own history has that very step next, whoever led there:
  /// the words can be the same again with something typed on top.
  final List<_Replacement> _replacements = [];

  /// More than anybody takes back one by one, and fewer than the text itself
  /// remembers.
  static const int _maxReplacements = 100;

  CodeFindController? _findController;
  CodeLineEditingController? _editingController;
  bool _findControllerDisposed = false;

  bool _isSearching = false;
  bool _showReplace = false;
  bool _wholeWord = false;
  bool _caseSensitive = false;
  int _lastReplacementCount = 0;

  String _currentQuery = '';
  String _replacement = '';

  // Preview mode search state (when no CodeFindController)
  String _previewContent = '';
  List<SearchMatch> _previewMatches = [];
  int _previewMatchIndex = -1;

  // Debounce timer for preview mode search
  Timer? _searchDebounceTimer;
  static const _searchDebounceMs = 300;

  // Cache for the converted match list, keyed on find-result identity
  CodeFindResult? _cachedMatchesResult;
  List<SearchMatch>? _cachedMatches;

  // Snippet window used by [previewAt] for long lines
  static const int _snippetMaxLength = 140;
  static const int _snippetLeadingContext = 40;

  bool get _hasFindController =>
      _findController != null && !_findControllerDisposed;

  /// Set the CodeFindController from findBuilder callback
  /// This should be called from the findBuilder in CodeEditor
  void setFindController(CodeFindController controller) {
    if (_findController != controller) {
      final standing = _isSearching ? _standingOption : null;
      _findController?.removeListener(_onFindControllerChanged);
      _findController = controller;
      _findControllerDisposed = false;
      _findController!.addListener(_onFindControllerChanged);

      // Restore search state if there's an active search
      if (standing != null) {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (_isSearching && identical(_findController, controller)) {
            controller.find(standing);
          }
          notifyListeners();
        });
      } else if (_isSearching && _currentQuery.isNotEmpty) {
        // Need to activate find mode first, then set the query
        SchedulerBinding.instance.addPostFrameCallback((_) {
          if (_findController != null && !_findControllerDisposed) {
            _findController!.findMode();
            _findController!.findInputController.text = _currentQuery;
            _handOverWholeWord();
            // Also restore case sensitivity if it was set
            if (_caseSensitive) {
              final value = _findController!.value;
              if (!(value?.option.caseSensitive ?? false)) {
                _findController!.toggleCaseSensitive();
              }
            }
            notifyListeners();
          }
        });
      } else {
        SchedulerBinding.instance.addPostFrameCallback((_) {
          notifyListeners();
        });
      }
    }
  }

  void clearFindController() {
    _findController?.removeListener(_onFindControllerChanged);
    _findController = null;
    _findControllerDisposed = true;
    _invalidateMatchCache();
  }

  void _invalidateMatchCache() {
    _cachedMatchesResult = null;
    _cachedMatches = null;
  }

  /// Initialize with the editing controller (for offset calculations)
  void initialize(CodeLineEditingController editingController) {
    _editingController = editingController;
  }

  void _onFindControllerChanged() {
    final ended = onSessionEnded;
    if (ended != null && _isSearching) {
      final option = _findController?.value?.option;
      if (option == null) {
        closeSearch();
        ended();
        return;
      }
      _standingOption = option;
    }
    notifyListeners();
  }

  /// The underlying CodeFindController for use with findBuilder
  CodeFindController? get findController => _findController;

  /// Current search query
  String get query => _currentQuery;

  /// Replacement text
  String get replacement => _replacement;

  /// List of matches converted to SearchMatch format.
  ///
  /// Converted with one prefix-sum pass over the lines and cached until the
  /// result carries a different match list or document: this runs on every
  /// search notification, and the naive form walked all lines per match.
  List<SearchMatch> get matches {
    // Use native CodeFindController if available
    if (_hasFindController) {
      final result = _findController?.value?.result;
      if (result == null) return const [];

      final cached = _cachedMatches;
      final cachedFor = _cachedMatchesResult;
      if (cached != null &&
          cachedFor != null &&
          identical(cachedFor.matches, result.matches) &&
          identical(cachedFor.codeLines, result.codeLines)) {
        return cached;
      }

      final starts = _lineStartOffsets();
      final converted = <SearchMatch>[
        for (final match in result.matches)
          SearchMatch(
            start: _offsetAt(starts, match.start),
            end: _offsetAt(starts, match.end),
            lineNumber: match.startIndex,
          ),
      ];
      _cachedMatchesResult = result;
      _cachedMatches = converted;
      return converted;
    }

    // Use preview mode matches
    return _previewMatches;
  }

  List<int> _lineStartOffsets() {
    final lines = _editingController?.codeLines;
    if (lines == null) return const [0];
    final starts = List<int>.filled(lines.length + 1, 0);
    var offset = 0;
    for (var i = 0; i < lines.length; i++) {
      starts[i] = offset;
      offset += lines[i].text.length + 1; // +1 for newline
    }
    starts[lines.length] = offset;
    return starts;
  }

  int _offsetAt(List<int> starts, CodeLinePosition pos) {
    if (pos.index < 0) return pos.offset;
    if (pos.index >= starts.length) return starts.last;
    return starts[pos.index] + pos.offset;
  }

  int _selectionToOffset(CodeLinePosition pos) {
    if (_editingController == null) return 0;
    final lines = _editingController!.codeLines;
    int offset = 0;
    for (int i = 0; i < pos.index && i < lines.length; i++) {
      offset += lines[i].text.length + 1; // +1 for newline
    }
    return offset + pos.offset;
  }

  /// Current match index (0-based)
  int get currentMatchIndex {
    if (_hasFindController) {
      final value = _findController?.value;
      return value?.result?.index ?? -1;
    }
    return _previewMatchIndex;
  }

  /// Total number of matches
  int get matchCount {
    if (_hasFindController) {
      final value = _findController?.value;
      return value?.result?.matches.length ?? 0;
    }
    return _previewMatches.length;
  }

  /// Whether there are any matches
  bool get hasMatches => matchCount > 0;

  /// Whether there might be more matches (re_editor doesn't limit)
  bool get hasMoreMatches => false;

  /// Case sensitive search option
  bool get caseSensitive {
    if (_hasFindController) {
      final value = _findController?.value;
      return value?.option.caseSensitive ?? false;
    }
    return _caseSensitive;
  }

  /// Regex search option
  bool get useRegex {
    if (!_hasFindController) return false;
    final value = _findController?.value;
    return value?.option.regex ?? false;
  }

  /// Whole word search option, on until it is switched off again: a session
  /// that ends leaves it where it is.
  bool get wholeWord => _wholeWord;

  /// Whether search is currently active
  bool get isSearching => _isSearching;

  /// Whether replace panel should be shown
  bool get showReplace => _showReplace;

  /// Last replacement count
  int get lastReplacementCount => _lastReplacementCount;

  /// Get the current match
  SearchMatch? get currentMatch {
    if (_hasFindController) {
      final value = _findController?.value;
      if (value?.result == null || value!.result!.matches.isEmpty) return null;

      final idx = value.result!.index;
      if (idx < 0 || idx >= value.result!.matches.length) return null;

      final match = value.result!.matches[idx];
      return SearchMatch(
        start: _selectionToOffset(match.start),
        end: _selectionToOffset(match.end),
        lineNumber: match.startIndex,
      );
    }

    // Preview mode
    if (_previewMatchIndex >= 0 &&
        _previewMatchIndex < _previewMatches.length) {
      return _previewMatches[_previewMatchIndex];
    }
    return null;
  }

  /// Whether a search is pending (re_editor handles this internally)
  bool get isSearchPending {
    if (!_hasFindController) return false;
    final value = _findController?.value;
    return value?.searching ?? false;
  }

  /// Update content for preview mode search
  /// Only performs search if we're actively searching to avoid unnecessary CPU usage
  void updateContent(String content) {
    if (identical(_previewContent, content) || _previewContent == content) {
      return;
    }
    _previewContent = content;
    // Only re-run preview search if we're actively searching
    if (_isSearching && _currentQuery.isNotEmpty) {
      _performPreviewSearch();
      // Only notify if we're not using the find controller
      // (otherwise the UI would show incorrect results)
      if (!_hasFindController) {
        notifyListeners();
      }
    }
  }

  /// Perform text search for preview mode
  void _performPreviewSearch() {
    if (_currentQuery.isEmpty) {
      _previewMatches = [];
      _previewMatchIndex = -1;
      return;
    }

    final searchText = _caseSensitive
        ? _previewContent
        : _previewContent.toLowerCase();
    final searchQuery = _caseSensitive
        ? _currentQuery
        : _currentQuery.toLowerCase();

    final matches = <SearchMatch>[];
    int index = 0;
    int lineNumber = 0;
    // A running newline count up to each match, in order: counting over a
    // fresh prefix per match was quadratic on a long note with many hits.
    int counted = 0;

    while (true) {
      index = searchText.indexOf(searchQuery, index);
      if (index == -1) break;
      // A cheap guard: a web engine's lower-casing may lengthen the text
      // (`İ` to two units) and put a hit past the content it is shown in;
      // the Dart VM's never changes a string's length.
      if (index + _currentQuery.length > _previewContent.length) break;

      for (; counted < index; counted++) {
        if (_previewContent.codeUnitAt(counted) == 0x0A) lineNumber++;
      }

      matches.add(
        SearchMatch(
          start: index,
          end: index + _currentQuery.length,
          lineNumber: lineNumber,
        ),
      );
      index += _currentQuery.length;
    }

    _previewMatches = matches;
    _previewMatchIndex = matches.isNotEmpty ? 0 : -1;
  }

  /// Search with the given query (debounced for preview mode)
  void search(String query) {
    _currentQuery = query;
    if (_hasFindController) {
      // Editor mode - use CodeFindController directly (already handles its own updates)
      _findController?.findInputController.text = query;
    } else {
      // Preview mode - debounce to avoid searching on every keystroke
      _searchDebounceTimer?.cancel();
      _searchDebounceTimer = Timer(
        Duration(milliseconds: _searchDebounceMs),
        () {
          _performPreviewSearch();
          notifyListeners();
        },
      );
    }
  }

  /// Execute search immediately without debouncing
  void searchImmediate(String query) {
    _currentQuery = query;
    _searchDebounceTimer?.cancel();
    if (_hasFindController) {
      _findController?.findInputController.text = query;
    } else {
      _performPreviewSearch();
      notifyListeners();
    }
  }

  /// Tells the fork's session of the whole-word switch, which outlives it:
  /// each new one starts with it off.
  void _handOverWholeWord() {
    final option = _findController?.value?.option;
    if (option != null && option.wholeWord != _wholeWord) {
      _findController!.toggleWholeWord();
    }
  }

  /// Update replacement text
  void updateReplacement(String replacement) {
    _replacement = replacement;
    if (_hasFindController) {
      _findController?.replaceInputController.text = replacement;
    }
  }

  /// Toggle case sensitivity
  void toggleCaseSensitive() {
    if (_hasFindController) {
      _findController?.toggleCaseSensitive();
    } else {
      _caseSensitive = !_caseSensitive;
      _performPreviewSearch();
    }
    notifyListeners();
  }

  /// Toggle regex mode
  void toggleRegex() {
    if (_hasFindController) {
      _findController?.toggleRegex();
    }
    notifyListeners();
  }

  /// Toggle whole word matching
  void toggleWholeWord() {
    _wholeWord = !_wholeWord;
    if (_hasFindController) _handOverWholeWord();
    notifyListeners();
  }

  /// Toggle show replace panel
  void toggleShowReplace() {
    _showReplace = !_showReplace;
    if (_hasFindController) {
      if (_showReplace) {
        _findController?.replaceMode();
      } else {
        _findController?.findMode();
      }
    }
    notifyListeners();
  }

  /// Open search
  void openSearch() {
    _isSearching = true;
    _lastReplacementCount = 0;
    if (_hasFindController) {
      _findController?.findMode();
      _handOverWholeWord();
    }
    notifyListeners();
  }

  /// Opens the search on what the bar is to show: the text selected in the
  /// note, else what was looked for last, else nothing. A host whose note
  /// shows no selection, its preview, says so by [readsSelection].
  ///
  /// [onShown] is told once the match it stands at is selected in the text.
  void open({required bool readsSelection, VoidCallback? onShown}) {
    _isSearching = true;
    _lastReplacementCount = 0;
    _lookFor(
      (readsSelection ? _selectedQuery(null) : null) ?? _last ?? _nothing,
      onShown: onShown,
    );
  }

  static const _FindQuery _nothing = (
    query: '',
    caseSensitive: false,
    regex: false,
    wholeWord: false,
  );

  /// Looks for the text selected in the note from now on, with the options as
  /// they are but for regex, which would read it as a pattern. Nothing
  /// selected leaves the search as it is.
  void lookForSelection() {
    final selected = _selectedQuery(_standing);
    if (selected != null && selected.query != _currentQuery) _lookFor(selected);
  }

  /// Puts what was looked for last back into a bar that stands empty.
  void lookForLast() {
    final last = _last;
    if (last != null) _lookFor(last);
  }

  void _lookFor(_FindQuery query, {VoidCallback? onShown}) {
    _currentQuery = query.query;
    _wholeWord = query.wholeWord;
    final option = CodeFindOption(
      pattern: query.query,
      caseSensitive: query.caseSensitive,
      regex: query.regex,
      wholeWord: query.wholeWord,
    );
    _standingOption = option;
    if (_hasFindController) {
      _findController!
        ..find(option)
        ..showMatch(onShown: onShown);
    }
    notifyListeners();
  }

  _FindQuery get _standing => (
    query: _currentQuery,
    caseSensitive: _standingOption?.caseSensitive ?? false,
    regex: _standingOption?.regex ?? false,
    wholeWord: _wholeWord,
  );

  /// The words selected on one line of the note, or a paragraph that three
  /// clicks took with its line break, unless find itself has selected them:
  /// those are what the query found, not what it looks for.
  _FindQuery? _selectedQuery(_FindQuery? options) {
    final editing = _editingController;
    if (editing == null) return null;
    final selection = editing.selection.withoutNextLine(editing.codeLines);
    if (selection.isCollapsed || !selection.isSameLine || _isFound(editing)) {
      return null;
    }
    return (
      query: editing.codeLines[selection.startIndex].text.substring(
        selection.startOffset,
        selection.endOffset,
      ),
      caseSensitive: options?.caseSensitive ?? false,
      regex: false,
      wholeWord: options?.wholeWord ?? false,
    );
  }

  /// Whether what is selected is a match of what was looked for last, where
  /// find has shown it. Other words can stand in that place by now. The whole
  /// text is asked, for a pattern may look past the lines it matches.
  bool _isFound(CodeLineEditingController editing) {
    final selection = editing.selection;
    if (selection != _findController?.shownMatch) return false;
    final match = _standingOption?.regExp?.matchAsPrefix(
      editing.codeLines.asString(TextLineBreak.lf),
      _selectionToOffset(selection.start),
    );
    return match != null && match.end == _selectionToOffset(selection.end);
  }

  void _remember() {
    if (_currentQuery.isNotEmpty) _last = _standing;
  }

  /// Whether [step] leads anywhere: to a match of what the bar looks for, or
  /// to what was looked for last while the bar is closed or stands empty.
  bool get canStep => _isSearching && _currentQuery.isNotEmpty
      ? hasMatches || isSearchPending
      : _last != null;

  /// Goes to the next match or the one before, selects it in the text and
  /// brings it into view wherever the keys are ([CodeFindController.step]).
  ///
  /// It goes on from the text's own selection with [fromSelection], and where
  /// that is no longer the match find has selected: a click in the text says
  /// where to go on.
  void step({
    required bool forward,
    bool fromSelection = false,
    ValueChanged<bool>? onShown,
  }) {
    _remember();
    if (!_hasFindController) return;
    final shown = _findController!.shownMatch;
    final moved = shown != null && _editingController?.selection != shown;
    _findController!.step(
      forward: forward,
      fromSelection: fromSelection || moved,
      onShown: onShown,
    );
  }

  /// Goes to the match at [index] as [step] goes to the next one.
  void showMatchAt(int index, {VoidCallback? onShown}) {
    if (_hasFindController) {
      _findController!.showMatch(index: index, onShown: onShown);
    } else {
      goToMatch(index);
    }
  }

  bool get canUndoReplacement {
    final text = _editingController;
    return _replacements.any(
      (step) =>
          step.after.equals(text?.codeLines) &&
          step.before.equals(text?.undoCodeLines),
    );
  }

  bool get canRedoReplacement {
    final text = _editingController;
    return _replacements.any(
      (step) =>
          step.before.equals(text?.codeLines) &&
          step.after.equals(text?.redoCodeLines),
    );
  }

  /// Takes the last replacement back, *All* as one step.
  void undoReplacement() {
    if (canUndoReplacement) _editingController!.undo();
  }

  void redoReplacement() {
    if (canRedoReplacement) _editingController!.redo();
  }

  /// Runs [replace], keeps the text on both sides of it and says whether that
  /// is another: a match can read as its replacement does.
  bool _isChangedBy(VoidCallback replace) {
    final before = _editingController?.codeLines;
    replace();
    final after = _editingController?.codeLines;
    final isChanged = before != null && !before.equals(after);
    if (onSessionEnded == null) return isChanged;
    _remember();
    if (!isChanged) return false;
    if (_replacements.length == _maxReplacements) _replacements.removeAt(0);
    _replacements.add((before: before, after: after!));
    return true;
  }

  /// Close search
  void closeSearch() {
    if (_isSearching && onSessionEnded != null) _remember();
    _replacements.clear();
    _isSearching = false;
    _showReplace = false;
    _replacement = '';
    _currentQuery = '';
    _previewMatches = [];
    _previewMatchIndex = -1;
    _invalidateMatchCache();
    if (_hasFindController) {
      _findController?.close();
    }
    notifyListeners();
  }

  /// Navigate to next match
  void nextMatch() {
    if (_hasFindController) {
      _findController?.nextMatch();
    } else if (_previewMatches.isNotEmpty) {
      _previewMatchIndex = (_previewMatchIndex + 1) % _previewMatches.length;
      notifyListeners();
    }
  }

  /// Navigate to previous match
  void previousMatch() {
    if (_hasFindController) {
      _findController?.previousMatch();
    } else if (_previewMatches.isNotEmpty) {
      _previewMatchIndex =
          (_previewMatchIndex - 1 + _previewMatches.length) %
          _previewMatches.length;
      notifyListeners();
    }
  }

  /// Go to specific match index
  void goToMatch(int index) {
    if (_hasFindController) {
      _findController?.goToMatch(index);
    } else if (index >= 0 && index < _previewMatches.length) {
      _previewMatchIndex = index;
      notifyListeners();
    }
  }

  /// Line slice around the match at [index], built on demand so a jump-to-match
  /// list can render thousands of hits without materializing every snippet.
  SearchMatchPreview? previewAt(int index) {
    if (index < 0 || index >= matchCount) return null;

    final String lineText;
    final int lineNumber;
    int startInLine;
    int endInLine;

    if (_hasFindController) {
      final result = _findController?.value?.result;
      if (result == null || index >= result.matches.length) return null;
      final lines = _editingController?.codeLines;
      final match = result.matches[index];
      if (lines == null || match.startIndex >= lines.length) return null;
      lineNumber = match.startIndex;
      lineText = lines[match.startIndex].text;
      startInLine = match.startOffset;
      endInLine = match.endIndex == match.startIndex
          ? match.endOffset
          : lineText.length;
    } else {
      final match = _previewMatches[index];
      final content = _previewContent;
      if (match.start > content.length) return null;
      final lineStart = match.start == 0
          ? 0
          : content.lastIndexOf('\n', match.start - 1) + 1;
      final newline = content.indexOf('\n', match.start);
      final lineEnd = newline == -1 ? content.length : newline;
      lineNumber = match.lineNumber;
      lineText = content.substring(lineStart, lineEnd);
      startInLine = match.start - lineStart;
      endInLine = match.end - lineStart;
    }

    startInLine = startInLine.clamp(0, lineText.length);
    endInLine = endInLine.clamp(startInLine, lineText.length);

    var sliceStart = 0;
    var sliceEnd = lineText.length;
    if (lineText.length > _snippetMaxLength) {
      sliceStart = max(0, startInLine - _snippetLeadingContext);
      sliceEnd = min(lineText.length, sliceStart + _snippetMaxLength);
      sliceStart = max(0, min(sliceStart, sliceEnd - _snippetMaxLength));
    }

    final snippet = lineText.substring(sliceStart, sliceEnd);
    return SearchMatchPreview(
      index: index,
      lineNumber: lineNumber,
      snippet: snippet,
      highlightStart: (startInLine - sliceStart).clamp(0, snippet.length),
      highlightEnd: (endInLine - sliceStart).clamp(0, snippet.length),
      trimmedStart: sliceStart > 0,
      trimmedEnd: sliceEnd < lineText.length,
    );
  }

  /// Whether the match find stands at is the one selected in the text.
  bool get _isMatchSelected {
    final match = _findController?.currentMatchSelection;
    final selection = _editingController?.selection;
    return match != null &&
        selection != null &&
        selection.start == match.start &&
        selection.end == match.end;
  }

  /// Replace current match
  ///
  /// With [onSessionEnded] it is replaced only while it is the one selected in
  /// the text. A click there says where to go on, for this as for [step]: the
  /// match after it is shown first, and the next call replaces that one.
  /// [onShown] is told of the match it goes on to, as by [step].
  ReplaceResultState replaceCurrent({ValueChanged<bool>? onShown}) {
    if (!hasMatches || !_hasFindController) {
      return const ReplaceFailureState('No match selected');
    }
    if (_waitsForSearch()) return const ReplaceFailureState('Search is out');
    final hasOwnBar = onSessionEnded != null;
    if (hasOwnBar && !_isMatchSelected) {
      step(forward: true, fromSelection: true, onShown: onShown);
      return const ReplaceFailureState('Shown first');
    }

    _findController!.replaceInputController.text = _replacement;
    final isChanged = _isChangedBy(_findController!.replaceMatch);
    // With the keys in the text nothing else goes on to the next match there.
    // It is the one behind what was written, which may hold the query itself.
    if (hasOwnBar) {
      _findController!.step(
        forward: true,
        fromSelection: true,
        onShown: onShown,
      );
    }
    _lastReplacementCount = isChanged ? 1 : 0;

    return ReplaceSuccessState(
      newContent: _editingController?.text ?? '',
      replacementCount: _lastReplacementCount,
      cursorPosition: 0,
    );
  }

  /// Whether what was found is not what the text holds now. The fork replaces
  /// nothing then, and the bar must not say that it did: the Mac's shows that
  /// a search is out.
  bool _waitsForSearch() {
    if (_findController!.isUpToDate) return false;
    if (onSessionEnded != null) _findController!.showSearching();
    return true;
  }

  /// Replace all matches
  ReplaceResultState replaceAll() {
    if (!hasMatches || !_hasFindController) {
      return const ReplaceFailureState('No matches to replace');
    }
    if (_waitsForSearch()) return const ReplaceFailureState('Search is out');

    final text = _editingController!.codeLines.asString(TextLineBreak.lf);
    // One that reads as its replacement already stays as it is.
    final count = matches
        .where((m) => text.substring(m.start, m.end) != _replacement)
        .length;
    _findController!.replaceInputController.text = _replacement;
    _isChangedBy(_findController!.replaceAllMatches);
    _lastReplacementCount = count;

    return ReplaceSuccessState(
      newContent: _editingController?.text ?? '',
      replacementCount: _lastReplacementCount,
      cursorPosition: 0,
    );
  }

  /// Replace current match and return new content (legacy API)
  String? replaceCurrentMatch(String replacement) {
    _replacement = replacement;
    final result = replaceCurrent();
    if (result is ReplaceSuccessState) {
      return result.newContent;
    }
    return null;
  }

  /// Replace all matches and return new content (legacy API)
  String replaceAllMatches(String replacement) {
    _replacement = replacement;
    final result = replaceAll();
    if (result is ReplaceSuccessState) {
      return result.newContent;
    }
    return _editingController?.text ?? '';
  }

  @override
  void dispose() {
    _searchDebounceTimer?.cancel();
    _findController?.removeListener(_onFindControllerChanged);
    // Don't dispose _findController - it's owned by CodeEditor
    super.dispose();
  }
}
