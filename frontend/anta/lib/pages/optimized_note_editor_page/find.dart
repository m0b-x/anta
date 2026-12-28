part of '../optimized_note_editor_page.dart';

/// Find in the note on the Mac: the commands the menu bar and its keys reach
/// it by, and where the keys are as the bar comes and goes. The phone opens
/// the same bar by the app bar's button ([_NoteEditorTaps._toggleSearch]).
mixin _NoteEditorFind on _NoteEditorToolbar {
  /// What a bar that is about to be mounted starts with
  /// ([NoteSearchBar.takesKeys], [NoteSearchBar.startsWithReplace]).
  bool _findTakesKeys = true;
  bool _findWithReplace = false;

  /// Whether Find Next led somewhere as the menu bar read it last.
  bool _readCanStep = false;

  /// Published among the note's others ([_NoteEditorCommands._commands]).
  late final Map<AppCommandId, AppCommandBinding> _findCommands = {
    AppCommandId.findInNote: AppCommandBinding(
      invoke: _findInNote,
      isEnabled: () => !_isLoading,
    ),
    AppCommandId.findAndReplace: AppCommandBinding(
      invoke: _findAndReplace,
      isEnabled: () => !_isLoading && _hasReplaceRow,
    ),
    AppCommandId.findNext: AppCommandBinding(
      invoke: () => _findStep(forward: true),
      isEnabled: _canFindStep,
    ),
    AppCommandId.findPrevious: AppCommandBinding(
      invoke: () => _findStep(forward: false),
      isEnabled: _canFindStep,
    ),
  };

  bool _canFindStep() =>
      _readCanStep = !_isLoading && _searchController.canStep;

  /// Whether something can be replaced: the note is one's own and its text
  /// shown.
  bool get _hasReplaceRow => !_showPreview && !_readOnly;

  void _findInNote() => _openFind(withReplace: false);

  void _findAndReplace() => _openFind(withReplace: true);

  void _openFind({required bool withReplace}) {
    if (_searchController.isSearching) {
      final bar = _searchBarKey.currentState;
      if (bar != null) {
        // With the keys in the bar the query is being written there, and what
        // is selected in the text was selected before it.
        if (!bar.hasKeys && !_showPreview) _searchController.lookForSelection();
        bar.takeKeys(withReplace: withReplace);
        return;
      }
    } else {
      _searchController.open(
        readsSelection: !_showPreview,
        onShown: _showMatchInPreview,
      );
    }
    setState(() {
      _findTakesKeys = true;
      _findWithReplace = withReplace;
    });
  }

  /// What the bar opens its list of matches through.
  Future<void> _openMatches(Future<void> Function() open) =>
      _openDoor((mayOpen) async {
        if (mayOpen()) await open();
      });

  /// Goes to the next match, or to the one before, and leaves the keys where
  /// they are. With the bar closed it comes with what was looked for last.
  void _findStep({required bool forward}) {
    if (!_searchController.canStep) return;
    var fromCaret = _contentFocusNode.hasFocus;
    if (!_searchController.isSearching) {
      fromCaret = true;
      _searchController.open(readsSelection: false);
      setState(() {
        _findTakesKeys = false;
        _findWithReplace = false;
      });
    } else if (_searchController.query.isEmpty) {
      fromCaret = true;
      _searchController.lookForLast();
    }
    _searchController.step(
      forward: forward,
      fromSelection: fromCaret,
      onShown: (wrapped) {
        if (!mounted) return;
        _showMatchInPreview();
        if (wrapped && _searchController.matchCount > 1) {
          NoteSearchBar.announceWrap(context, forward: forward);
        }
      },
    );
  }

  void _showMatchInPreview() {
    final match = _searchController.currentMatch;
    if (mounted && match != null) _navigateToSearchMatch(match.start);
  }

  /// Escape with the keys in the preview, whose scroller has them there.
  void _closeFind() => unawaited(_searchBarKey.currentState?.close());

  /// The search has ended, by the bar or by Escape in the text. The fork asks
  /// for the text's focus then, which it refuses under the preview
  /// ([_handKeysOver]): the preview has the keys there, and hands them back.
  void _onFindClosed() {
    if (!mounted) return;
    if (_showPreview) {
      _textHadKeys = true;
      _previewFocusNode.requestFocus();
    }
    setState(() {});
  }

  @override
  void _onSearchChanged() {
    super._onSearchChanged();
    // A step waits for the search that is out, so each letter of a query
    // without a match would have the menu bar set anew on its way out and on
    // its way back.
    if (_searchController.isSearchPending) return;
    if (_searchController.canStep != _readCanStep) {
      AppCommands.instance.refresh();
    }
  }
}
