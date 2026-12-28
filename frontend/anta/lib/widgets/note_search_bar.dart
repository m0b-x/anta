import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:re_editor/re_editor.dart' show CodeEditorTapRegion;

import '../constants/app_icon_sizes.dart';
import '../constants/app_spacing.dart';
import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../constants/font_constants.dart';
import '../constants/form_metrics.dart';
import '../constants/note_search_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../services/settings_service.dart';
import '../utils/re_editor_search_controller.dart';
import 'automation_id.dart';
import 'focus_ring.dart';
import 'form_menu_item.dart';
import 'note_match_list_sheet.dart';
import 'note_search_bar/mac_pill.dart';

part 'note_search_bar/mac_bar.dart';

class NoteSearchBar extends StatefulWidget {
  final ReEditorSearchController searchController;
  final VoidCallback? onClose;
  final Function(int offset)? onNavigateToMatch;
  final bool showReplaceField;
  final Function(String oldContent, String newContent)? onReplace;

  /// Says how many matches a replacement changed, where the bar does not say
  /// it itself: on the Mac its rows never grow by a line.
  final ValueChanged<int>? onReplaced;

  /// Goes to the next match, or to the one before, for a host whose menu bar
  /// does the same without the bar. Null leaves the step to the bar.
  final void Function({required bool forward})? onStep;

  /// Runs what opens the list of matches, for a host that lets one sheet open
  /// at a time and may drop it. Null opens it at every press.
  final Future<void> Function(Future<void> Function() open)? openThrough;

  /// Whether the query has the keys as the bar opens. Read as it is mounted,
  /// as [startsWithReplace] is.
  final bool takesKeys;

  /// Whether the replacement's row is there from the first frame.
  final bool startsWithReplace;

  const NoteSearchBar({
    super.key,
    required this.searchController,
    this.onClose,
    this.onNavigateToMatch,
    this.showReplaceField = false,
    this.onReplace,
    this.onReplaced,
    this.onStep,
    this.openThrough,
    this.takesKeys = true,
    this.startsWithReplace = false,
  });

  @override
  State<NoteSearchBar> createState() => NoteSearchBarState();

  /// Tells a screen reader that a step went round the end of the note, which
  /// is silent otherwise and reads as a stuck button.
  static void announceWrap(BuildContext context, {required bool forward}) {
    final l10n = AppLocalizations.of(context)!;
    SemanticsService.sendAnnouncement(
      View.of(context),
      forward ? l10n.wrappedToFirstMatch : l10n.wrappedToLastMatch,
      Directionality.of(context),
    );
  }
}

/// What a click may land on without taking the keys from the fields of the
/// find bar, on a desktop where a press outside a field ends its focus: the
/// bar's own rows, and what stands around the note beside them.
class NoteFindTapRegion extends TextFieldTapRegion {
  const NoteFindTapRegion({super.key, required super.child})
    : super(groupId: NoteSearchBar);
}

class _CloseSearchIntent extends Intent {
  const _CloseSearchIntent();
}

class _NextMatchIntent extends Intent {
  const _NextMatchIntent();
}

class _PreviousMatchIntent extends Intent {
  const _PreviousMatchIntent();
}

class _ReplaceMatchIntent extends Intent {
  const _ReplaceMatchIntent();
}

class NoteSearchBarState extends State<NoteSearchBar>
    with SingleTickerProviderStateMixin {
  late final TextEditingController _searchController;
  late final TextEditingController _replaceController;
  late final FocusNode _searchFocus;
  late final FocusNode _replaceFocus;
  late final AnimationController _animController;

  Timer? _messageTimer;
  Timer? _navigateTimer;
  bool _showReplace = false;
  bool _hapticsEnabled = true;
  bool _entered = false;
  String? _message;

  /// What the last search that came back said, which the Mac's bar goes on
  /// showing while the next is out: arrows that go off and on with every
  /// letter would lose the keys to one of them, and the chip would change its
  /// width twice.
  bool _settledHasMatches = false;
  int? _settledCount;

  final OrderedTraversalPolicy _macTraversal = OrderedTraversalPolicy();

  /// Around the Mac's bar, no stop itself: whether the keys are in it.
  final FocusNode _keysNode = FocusNode(
    canRequestFocus: false,
    skipTraversal: true,
  );

  /// Whether anything was typed into a field since the last replacement: that
  /// field's own undo comes before the replacement's then.
  bool _hasTyped = false;

  ReEditorSearchController get _search => widget.searchController;

  @override
  void initState() {
    super.initState();
    _searchController = TextEditingController(text: _search.query);
    _replaceController = TextEditingController();
    _searchFocus = FocusNode();
    _replaceFocus = FocusNode();
    _animController = AnimationController(
      duration: NoteSearchMetrics.barAnimation,
      vsync: this,
    );
    _loadHaptics();

    if (MacLayout.active) {
      _showReplace = widget.startsWithReplace;
      _search.addListener(_followQuery);
      if (!widget.takesKeys) return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (MacLayout.active) {
        if (mounted) takeKeys(withReplace: _showReplace);
      } else {
        _searchFocus.requestFocus();
      }
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Entry animation honours the platform's reduce-motion setting, which is
    // only readable once there is a MediaQuery above us. On the Mac there is
    // none: the bar takes the place of another in one frame.
    if (!_entered && !MacLayout.active) {
      _entered = true;
      _animController.duration = MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : NoteSearchMetrics.barAnimation;
      _animController.forward();
    }
  }

  @override
  void didUpdateWidget(NoteSearchBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (MacLayout.active && !widget.showReplaceField && _replaceFocus.hasFocus) {
      _takeKeysFromReplacement();
    }
  }

  /// The replacement's row goes, under a preview or by its own menu entry, and
  /// with it the field that has the keys.
  void _takeKeysFromReplacement() {
    _searchFocus.requestFocus();
  }

  Future<void> _loadHaptics() async {
    final settings = await SettingsService.getInstance();
    final enabled = await settings.getHapticFeedback();
    if (mounted) setState(() => _hapticsEnabled = enabled);
  }

  @override
  void dispose() {
    _search.removeListener(_followQuery);
    _keysNode.dispose();
    _messageTimer?.cancel();
    _navigateTimer?.cancel();
    _animController
      ..stop()
      ..dispose();
    _searchController.dispose();
    _replaceController.dispose();
    _searchFocus.dispose();
    _replaceFocus.dispose();
    super.dispose();
  }

  void _selectionHaptic() {
    if (_hapticsEnabled) HapticFeedback.selectionClick();
  }

  void _onSearch(String value) {
    _search.search(value);
    _clearMessage();
    // Navigating on every keystroke scroll-animates the note once per
    // character; settle first, then reveal the first match.
    _navigateTimer?.cancel();
    if (value.isEmpty) return;
    _navigateTimer = Timer(NoteSearchMetrics.navigateDebounce, () {
      if (mounted) _navigateToCurrent();
    });
  }

  void _navigateToCurrent() {
    final match = _search.currentMatch;
    if (match != null) widget.onNavigateToMatch?.call(match.start);
  }

  void _next() => _step(forward: true);
  void _previous() => _step(forward: false);

  void _step({required bool forward}) {
    if (widget.onStep case final step?) {
      step(forward: forward);
      return;
    }
    final before = _search.currentMatchIndex;
    if (forward) {
      _search.nextMatch();
    } else {
      _search.previousMatch();
    }
    _afterStep(before, forward: forward);
  }

  /// Wrap-around gets its own haptic and its own screen-reader announcement
  /// ([NoteSearchBar.announceWrap]).
  void _afterStep(int before, {required bool forward}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final after = _search.currentMatchIndex;
      final wrapped =
          _search.matchCount > 1 && (forward ? after < before : after > before);
      if (wrapped) {
        if (_hapticsEnabled) HapticFeedback.lightImpact();
        NoteSearchBar.announceWrap(context, forward: forward);
      } else {
        _selectionHaptic();
      }
      _navigateToCurrent();
    });
  }

  Future<void> _openMatchList({bool focusJumpField = false}) {
    Future<void> open() => _showMatchList(focusJumpField: focusJumpField);
    return widget.openThrough?.call(open) ?? open();
  }

  Future<void> _showMatchList({required bool focusJumpField}) async {
    if (!_search.hasMatches) return;
    _selectionHaptic();
    final index = await NoteMatchListSheet.show(
      context,
      searchController: _search,
      hapticsEnabled: _hapticsEnabled,
      focusJumpField: focusJumpField,
    );
    if (!mounted) return;
    // Keep the field focused: the page's keyboard-inset math is gated on the
    // search bar owning focus. The Mac has no such keyboard, and the panel
    // gives the keys back to what had them.
    if (!MacLayout.active) _searchFocus.requestFocus();
    if (index == null) return;
    if (MacLayout.active) {
      _search.showMatchAt(
        index,
        onShown: () {
          if (mounted) _navigateToCurrent();
        },
      );
      return;
    }
    _search.goToMatch(index);
    _navigateToCurrent();
  }

  /// Leaves search the one way this bar knows how, the trailing X's path
  /// out, for a host that has to close it from outside.
  Future<void> close() => _close();

  /// Puts the caret back in the query field, for the app bar's toggle while
  /// the row is already open.
  void focusField() => _searchFocus.requestFocus();

  /// Whether a control of the bar has the keys.
  bool get hasKeys => _keysNode.hasFocus;

  /// Gives the keys to the query, or to the replacement where [withReplace]
  /// asks for its row and there is something to replace, with all that stands
  /// there selected.
  void takeKeys({required bool withReplace}) {
    if (withReplace && !_showReplace) setState(() => _showReplace = true);
    final replaces =
        withReplace &&
        widget.showReplaceField &&
        _searchController.text.isNotEmpty;
    _selectAllOf(replaces ? _replaceController : _searchController);
    (replaces ? _replaceFocus : _searchFocus).requestFocus();
  }

  /// Shows what is looked for where somebody else than the field has said it.
  void _followQuery() {
    if (_search.isSearching && _search.query != _searchController.text) {
      _searchController.text = _search.query;
      _selectAllOf(_searchController);
    }
  }

  Future<void> _close() async {
    _messageTimer?.cancel();
    _navigateTimer?.cancel();
    if (!MacLayout.active) {
      await _animController.reverse();
      if (!mounted) return;
    }
    _search.closeSearch();
    widget.onClose?.call();
  }

  /// Empties the query and keeps the field focused, so clearing leads back
  /// into a fresh search rather than out of it. Shared by the in-field clear
  /// button and the trailing button's clear step.
  void _clearQuery() {
    if (_searchController.text.isEmpty) return;
    _selectionHaptic();
    _searchController.clear();
    _onSearch('');
    _searchFocus.requestFocus();
  }

  /// One trailing button, Android search-view style: it empties a query that
  /// has one, and closes search once there is nothing left to clear.
  void _clearOrClose() {
    if (_searchController.text.isEmpty) {
      _close();
    } else {
      _clearQuery();
    }
  }

  void _clearMessage() {
    _messageTimer?.cancel();
    if (_message != null) setState(() => _message = null);
  }

  void _showMessage(String msg) {
    _messageTimer?.cancel();
    setState(() => _message = msg);
    _messageTimer = Timer(NoteSearchMetrics.messageDuration, () {
      if (mounted) setState(() => _message = null);
    });
  }

  void _sayReplaced(int count) {
    if (MacLayout.active) {
      widget.onReplaced?.call(count);
    } else {
      _showMessage(AppLocalizations.of(context)!.replacedCount(count));
    }
  }

  void _replaceCurrent() {
    _search.updateReplacement(_replaceController.text);
    _afterReplacing(
      _search.replaceCurrent(
        onShown: (wrapped) {
          if (mounted && wrapped && _search.matchCount > 1) {
            NoteSearchBar.announceWrap(context, forward: true);
          }
        },
      ),
    );
  }

  void _replaceAll() {
    if (!_search.hasMatches) return;
    _search.updateReplacement(_replaceController.text);
    _afterReplacing(_search.replaceAll());
  }

  void _afterReplacing(ReplaceResultState result) {
    if (result is ReplaceSuccessState) {
      _hasTyped = false;
      widget.onReplace?.call('', result.newContent);
      _sayReplaced(result.replacementCount);
    }
  }

  void _toggleReplaceRow() {
    setState(() => _showReplace = !_showReplace);
    if (MacLayout.active && !_showReplace && _replaceFocus.hasFocus) {
      _takeKeysFromReplacement();
    }
  }

  _SearchOptions get _options => _SearchOptions(
    caseSensitive: _search.caseSensitive,
    wholeWord: _search.wholeWord,
    useRegex: _search.useRegex,
    showReplace: _showReplace,
    showReplaceOption: widget.showReplaceField,
    onToggleCase: _search.toggleCaseSensitive,
    onToggleWholeWord: _search.toggleWholeWord,
    onToggleRegex: _search.toggleRegex,
    onToggleReplace: _toggleReplaceRow,
  );

  @override
  Widget build(BuildContext context) {
    if (MacLayout.active) return _buildMac();
    final colors = Theme.of(context).colorScheme;

    return SlideTransition(
      position: Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero)
          .animate(
            CurvedAnimation(
              parent: _animController,
              curve: Curves.easeOutCubic,
            ),
          ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.surfaceContainerHigh,
          border: Border(
            bottom: BorderSide(
              color: colors.outlineVariant,
              width: NoteSearchMetrics.barBorderWidth,
            ),
          ),
        ),
        child: SafeArea(
          bottom: false,
          child: FocusTraversalGroup(
            child: Shortcuts(
              shortcuts: const <ShortcutActivator, Intent>{
                SingleActivator(LogicalKeyboardKey.escape):
                    _CloseSearchIntent(),
                SingleActivator(LogicalKeyboardKey.enter): _NextMatchIntent(),
                SingleActivator(LogicalKeyboardKey.enter, shift: true):
                    _PreviousMatchIntent(),
              },
              child: Actions(
                actions: <Type, Action<Intent>>{
                  _CloseSearchIntent: CallbackAction<_CloseSearchIntent>(
                    onInvoke: (_) {
                      _close();
                      return null;
                    },
                  ),
                  _NextMatchIntent: CallbackAction<_NextMatchIntent>(
                    onInvoke: (_) {
                      if (_search.hasMatches) _next();
                      return null;
                    },
                  ),
                  _PreviousMatchIntent: CallbackAction<_PreviousMatchIntent>(
                    onInvoke: (_) {
                      if (_search.hasMatches) _previous();
                      return null;
                    },
                  ),
                },
                child: ValueListenableBuilder<TextEditingValue>(
                  valueListenable: _searchController,
                  builder: (context, value, _) => ListenableBuilder(
                    listenable: _search,
                    builder: (context, _) => _buildBar(value.text.isNotEmpty),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildBar(bool hasQuery) {
    final l10n = AppLocalizations.of(context)!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: NoteSearchMetrics.barHeight,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact =
                  constraints.maxWidth <
                  NoteSearchMetrics.compactWidthThreshold;
              final buttonWidth = compact
                  ? NoteSearchMetrics.iconButtonWidthCompact
                  : NoteSearchMetrics.iconButtonWidth;
              return Row(
                children: [
                  Expanded(
                    child: _QueryField(
                      controller: _searchController,
                      focusNode: _searchFocus,
                      hint: l10n.findInNote,
                      onChanged: _onSearch,
                      onSubmitted: (_) {
                        if (_search.hasMatches) _next();
                      },
                      trailing: hasQuery
                          ? _MatchCountChip(
                              currentIndex: _search.currentMatchIndex,
                              matchCount: _search.matchCount,
                              isSearchPending: _search.isSearchPending,
                              hasMatches: _search.hasMatches,
                              onTap: _search.hasMatches ? _openMatchList : null,
                              onLongPress: _search.hasMatches
                                  ? () => _openMatchList(focusJumpField: true)
                                  : null,
                            )
                          : null,
                    ),
                  ),
                  // Always mounted, disabled while idle: mounting them with the
                  // first keystroke would reflow the whole trailing cluster.
                  _IconBtn(
                    icon: Icons.keyboard_arrow_up_rounded,
                    tooltip: l10n.previous,
                    onPressed: _search.hasMatches ? _previous : null,
                    width: buttonWidth,
                  ),
                  _IconBtn(
                    icon: Icons.keyboard_arrow_down_rounded,
                    tooltip: l10n.next,
                    onPressed: _search.hasMatches ? _next : null,
                    width: buttonWidth,
                  ),
                  _OptionsMenu(options: _options),
                  _IconBtn(
                    icon: Icons.close_rounded,
                    tooltip: hasQuery ? l10n.clearSearch : l10n.closeSearch,
                    onPressed: _clearOrClose,
                    muted: true,
                    width: buttonWidth,
                  ),
                ],
              );
            },
          ),
        ),
        if (_showReplace && widget.showReplaceField)
          _ReplaceRow(
            controller: _replaceController,
            focusNode: _replaceFocus,
            hasMatches: _search.hasMatches,
            onReplaceCurrent: _replaceCurrent,
            onReplaceAll: _replaceAll,
            onChanged: (_) => _clearMessage(),
            message: _message,
          ),
      ],
    );
  }

  bool get _isComposing {
    final field = _searchFocus.hasFocus
        ? _searchController
        : _replaceFocus.hasFocus
        ? _replaceController
        : null;
    final composing = field?.value.composing;
    return composing != null && composing.isValid && !composing.isCollapsed;
  }

  static void _selectAllOf(TextEditingController field) => field.selection =
      TextSelection(baseOffset: 0, extentOffset: field.text.length);

  void _selectRestingFields() {
    if (!_searchFocus.hasFocus) _selectAllOf(_searchController);
    if (!_replaceFocus.hasFocus) _selectAllOf(_replaceController);
  }

  /// The Mac's bar: rows of the markdown bar's height in that bar's place, the
  /// close button at the far end and the replacement in a row of its own.
  ///
  /// It belongs to the text's tap region as well as to its own fields': a
  /// click on one of its buttons leaves the keys where they are, in a field
  /// or in the text.
  Widget _buildMac() {
    // While an input method composes in a field, Return and Escape are its
    // own. Return [inField] is that field's alone: the count stands in the
    // query's, and there it opens the list.
    _MacKeyAction<T> key<T extends Intent>(
      VoidCallback onInvoke, {
      FocusNode? inField,
    }) => _MacKeyAction<T>(
      isOn: () => !_isComposing && (inField?.hasFocus ?? true),
      onInvoke: onInvoke,
    );
    return NoteFindTapRegion(
      child: CodeEditorTapRegion(
        child: FocusTraversalGroup(
          policy: _macTraversal,
          child: Focus(
            focusNode: _keysNode,
            includeSemantics: false,
            child: Shortcuts(
              shortcuts: const {
                SingleActivator(LogicalKeyboardKey.escape):
                    _CloseSearchIntent(),
              },
              child: Actions(
                actions: {
                  _CloseSearchIntent: key<_CloseSearchIntent>(_close),
                  _NextMatchIntent: key<_NextMatchIntent>(() {
                    if (_takesStep) _next();
                  }, inField: _searchFocus),
                  _PreviousMatchIntent: key<_PreviousMatchIntent>(() {
                    if (_takesStep) _previous();
                  }, inField: _searchFocus),
                  _ReplaceMatchIntent: key<_ReplaceMatchIntent>(
                    _replaceCurrent,
                  ),
                  NextFocusIntent: _MacNextStopAction(_selectRestingFields),
                  PreviousFocusIntent: _MacPreviousStopAction(
                    _selectRestingFields,
                  ),
                  UndoTextIntent: _MacHistoryAction<UndoTextIntent>(
                    isFieldFirst: () => _hasTyped,
                    ofReplacement: _undoReplacement,
                  ),
                  RedoTextIntent: _MacHistoryAction<RedoTextIntent>(
                    isFieldFirst: () => _hasTyped,
                    ofReplacement: _redoReplacement,
                  ),
                },
                child: ListenableBuilder(
                  listenable: Listenable.merge([_searchController, _search]),
                  builder: (context, _) => _buildMacRows(context),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Whether Return in the query leads anywhere. While a search is out it
  /// does: the step waits for what is found.
  bool get _takesStep => _searchController.text.isNotEmpty && _search.canStep;

  bool _undoReplacement() {
    if (!_search.canUndoReplacement) return false;
    _search.undoReplacement();
    return true;
  }

  bool _redoReplacement() {
    if (!_search.canRedoReplacement) return false;
    _search.redoReplacement();
    return true;
  }

  Widget _buildMacRows(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final hasQuery = _searchController.text.isNotEmpty;
    if (!_search.isSearchPending) {
      _settledHasMatches = _search.hasMatches;
      _settledCount = hasQuery ? _search.matchCount : null;
    }
    final canStep = _settledHasMatches && hasQuery;
    void openMatchList() => _openMatchList(focusJumpField: true);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _MacRow(
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: _MacStop.query.around(
                      Shortcuts(
                        shortcuts: const {
                          SingleActivator(LogicalKeyboardKey.enter):
                              _NextMatchIntent(),
                          SingleActivator(LogicalKeyboardKey.numpadEnter):
                              _NextMatchIntent(),
                          SingleActivator(LogicalKeyboardKey.enter, shift: true):
                              _PreviousMatchIntent(),
                          SingleActivator(
                            LogicalKeyboardKey.numpadEnter,
                            shift: true,
                          ): _PreviousMatchIntent(),
                        },
                        child: _MacField(
                          controller: _searchController,
                          focusNode: _searchFocus,
                          glyph: Icons.search_rounded,
                          hint: l10n.findInNote,
                          action: TextInputAction.search,
                          identifier: SemanticsIds.editorFindField,
                          onChanged: (value) {
                            _hasTyped = true;
                            _onSearch(value);
                          },
                          trailing: hasQuery
                              ? _MacStop.count.around(
                                  AutomationId(
                                    identifier: SemanticsIds.editorFindCount,
                                    child: _MatchCountChip(
                                      currentIndex: _search.currentMatchIndex,
                                      matchCount: _search.matchCount,
                                      isSearchPending: _search.isSearchPending,
                                      hasMatches: _search.hasMatches,
                                      settledCount: _settledCount,
                                      onTap: _search.hasMatches
                                          ? openMatchList
                                          : null,
                                      onLongPress: _search.hasMatches
                                          ? openMatchList
                                          : null,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: NoteSearchMetrics.macFieldGap),
                  _MacStop.previous.around(
                    _IconBtn(
                      icon: Icons.keyboard_arrow_up_rounded,
                      tooltip: l10n.previous,
                      onPressed: canStep ? _previous : null,
                    ),
                  ),
                  const SizedBox(width: NoteSearchMetrics.macButtonGap),
                  _MacStop.next.around(
                    _IconBtn(
                      icon: Icons.keyboard_arrow_down_rounded,
                      tooltip: l10n.next,
                      onPressed: canStep ? _next : null,
                    ),
                  ),
                  const SizedBox(width: NoteSearchMetrics.macButtonGap),
                  _MacStop.options.around(
                    AutomationId(
                      identifier: SemanticsIds.editorFindOptions,
                      child: _OptionsMenu(options: _options),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: NoteSearchMetrics.macFieldGap),
            _MacStop.close.around(
              AutomationId(
                identifier: SemanticsIds.editorFindClose,
                child: _IconBtn(
                  icon: Icons.close_rounded,
                  tooltip: l10n.closeSearch,
                  onPressed: _close,
                ),
              ),
            ),
          ],
        ),
        if (_showReplace && widget.showReplaceField)
          _MacRow(
            children: [
              Flexible(
                child: _MacStop.replacement.around(
                  Shortcuts(
                    shortcuts: const {
                      SingleActivator(LogicalKeyboardKey.enter):
                          _ReplaceMatchIntent(),
                      SingleActivator(LogicalKeyboardKey.numpadEnter):
                          _ReplaceMatchIntent(),
                    },
                    child: _MacField(
                      controller: _replaceController,
                      focusNode: _replaceFocus,
                      glyph: Icons.find_replace_rounded,
                      hint: l10n.replaceWith,
                      action: TextInputAction.done,
                      onChanged: (_) => _hasTyped = true,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: NoteSearchMetrics.macReplaceGapBefore),
              _MacStop.replaceOne.around(
                _MacReplaceButton(
                  label: l10n.replaceOne,
                  onPressed: canStep ? _replaceCurrent : null,
                ),
              ),
              const SizedBox(width: NoteSearchMetrics.macReplaceGapBetween),
              _MacStop.replaceAll.around(
                _MacReplaceButton(
                  label: l10n.replaceAll,
                  spokenLabel: l10n.replaceAllMatches,
                  onPressed: canStep ? _replaceAll : null,
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _SearchOptions {
  final bool caseSensitive;
  final bool wholeWord;
  final bool useRegex;
  final bool showReplace;
  final bool showReplaceOption;
  final VoidCallback onToggleCase;
  final VoidCallback onToggleWholeWord;
  final VoidCallback onToggleRegex;
  final VoidCallback onToggleReplace;

  const _SearchOptions({
    required this.caseSensitive,
    required this.wholeWord,
    required this.useRegex,
    required this.showReplace,
    required this.showReplaceOption,
    required this.onToggleCase,
    required this.onToggleWholeWord,
    required this.onToggleRegex,
    required this.onToggleReplace,
  });

  /// Whether the button of the options shows that one is on. The Mac's leaves
  /// the replacement out, whose row is there to be seen: what the button has
  /// to tell is why a search finds nothing.
  bool get hasActive =>
      caseSensitive ||
      wholeWord ||
      useRegex ||
      (showReplace && showReplaceOption && !MacLayout.active);
}

/// The match counter, riding inside the field's trailing edge. Numbers only —
/// `noSearchResults` and `searching` survive as tooltip and semantics label
/// but are never laid out, since a sentence here is what starves the query.
///
/// Tap opens the match list, long-press opens it with the number field
/// focused; the tint, the caret and the confined ripple are what keep a chip
/// this small reading as a control rather than as text.
class _MatchCountChip extends StatelessWidget {
  final int currentIndex;
  final int matchCount;
  final bool isSearchPending;
  final bool hasMatches;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;

  /// How many the last search that came back found, for the room the Mac's
  /// chip keeps: the place of a match has fewer digits than their number, and
  /// a search that is out has none.
  final int? settledCount;

  const _MatchCountChip({
    required this.currentIndex,
    required this.matchCount,
    required this.isSearchPending,
    required this.hasMatches,
    this.settledCount,
    this.onTap,
    this.onLongPress,
  });

  static String labelOf(int currentIndex, int matchCount) {
    if (matchCount == 0) return '0';
    if (MacLayout.active) return '${currentIndex + 1}/$matchCount';
    final total = matchCount > NoteSearchMetrics.maxDisplayedMatches
        ? '${NoteSearchMetrics.maxDisplayedMatches}+'
        : '$matchCount';
    // Padded so the chip keeps its width while stepping 9 -> 10.
    return '${'${currentIndex + 1}'.padLeft(total.length)}/$total';
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    final Color background;
    final Color foreground;
    if (hasMatches) {
      // On the Mac the chip stands in a tinted field, not on the bar.
      background = MacLayout.active ? colors.surface : colors.rowGroup;
      foreground = colors.onSurfaceVariant;
    } else if (isSearchPending) {
      // Transparent while searching: the chip must not strobe between
      // keystrokes.
      background = Colors.transparent;
      foreground = colors.onSurfaceVariant;
    } else {
      background = colors.errorContainer;
      foreground = colors.onErrorContainer;
    }

    final String semanticsLabel;
    final String tooltip;
    if (isSearchPending) {
      semanticsLabel = l10n.searching;
      tooltip = l10n.searching;
    } else if (hasMatches) {
      semanticsLabel = l10n.matchPosition(currentIndex + 1, matchCount);
      tooltip = l10n.jumpToMatch;
    } else {
      semanticsLabel = l10n.noSearchResults;
      tooltip = l10n.noSearchResults;
    }

    return Semantics(
      button: onTap != null,
      liveRegion: true,
      label: semanticsLabel,
      hint: onTap != null ? l10n.jumpToMatch : null,
      onTap: onTap,
      onLongPress: onLongPress,
      onLongPressHint: onLongPress == null ? null : l10n.typeMatchNumber,
      excludeSemantics: true,
      child: Tooltip(
        message: tooltip,
        // Manual so long-press belongs to the number field, not the tooltip;
        // pointer hover still shows it on desktop.
        triggerMode: TooltipTriggerMode.manual,
        child: Material(
          color: background,
          borderRadius: BorderRadius.circular(
            NoteSearchMetrics.counterChipRadius,
          ),
          clipBehavior: Clip.antiAlias,
          child: FocusRing(
            borderRadius: BorderRadius.circular(
              NoteSearchMetrics.counterChipRadius,
            ),
            child: InkWell(
              onTap: onTap,
              onLongPress: onLongPress,
              overlayColor: MacLayout.active ? _macTint(foreground) : null,
              child: MacLayout.active
                  ? SizedBox(
                      height: NoteSearchMetrics.macCounterHeight,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: NoteSearchMetrics.counterPaddingH,
                        ),
                        child: Center(
                          widthFactor: 1,
                          child: _buildMacValue(foreground),
                        ),
                      ),
                    )
                  : Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: NoteSearchMetrics.counterPaddingH,
                        vertical: NoteSearchMetrics.counterPaddingV,
                      ),
                      child: _buildValue(foreground),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  static WidgetStateProperty<Color?> _macTint(Color foreground) =>
      WidgetStateProperty<Color?>.fromMap({
        WidgetState.pressed | WidgetState.focused: foreground.withValues(
          alpha: NoteSearchMetrics.macCounterPressedTint,
        ),
        WidgetState.hovered: foreground.withValues(
          alpha: NoteSearchMetrics.macCounterHoverTint,
        ),
      });

  Widget _buildMacValue(Color foreground) {
    final value = _buildValue(foreground);
    final count = settledCount;
    if (count == null || !isSearchPending && currentIndex + 1 >= count) {
      return value;
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        Visibility.maintain(
          visible: false,
          child: _buildLabel(labelOf(count - 1, count), foreground),
        ),
        value,
      ],
    );
  }

  Widget _buildValue(Color foreground) {
    if (isSearchPending) {
      return SizedBox(
        width: NoteSearchMetrics.counterCaretSize,
        height: NoteSearchMetrics.counterCaretSize,
        child: CircularProgressIndicator(strokeWidth: 2, color: foreground),
      );
    }
    return _buildLabel(labelOf(currentIndex, matchCount), foreground);
  }

  Widget _buildLabel(String label, Color foreground) {
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: NoteSearchMetrics.maxTextScaleForFixedExtent,
      child: Text(
        label,
        style: TextStyle(
          fontSize: NoteSearchMetrics.counterFontSize,
          color: foreground,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
    );
  }
}

/// The in-field clear affordance: a plain, muted X that empties the query and
/// sits just left of the counter chip, reading as part of the field.
class _ClearFieldButton extends StatelessWidget {
  final String tooltip;
  final bool compact;
  final VoidCallback onPressed;

  const _ClearFieldButton({
    required this.tooltip,
    required this.onPressed,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final w = compact
        ? NoteSearchMetrics.clearButtonWidthCompact
        : NoteSearchMetrics.clearButtonWidth;
    final h = compact
        ? NoteSearchMetrics.clearButtonHeightCompact
        : NoteSearchMetrics.clearButtonHeight;

    // shape: CircleBorder() keeps the ripple within the icon's orbit so the X
    // reads as part of the field, not a standalone button-within-a-pill.
    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: const Icon(Icons.close_rounded),
      iconSize: NoteSearchMetrics.clearButtonIconSize,
      constraints: BoxConstraints.tightFor(width: w, height: h),
      style: IconButton.styleFrom(
        foregroundColor: colors.onSurfaceVariant,
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const CircleBorder(),
      ),
    );
  }
}

class _ReplaceRow extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final bool hasMatches;
  final VoidCallback onReplaceCurrent;
  final VoidCallback onReplaceAll;
  final ValueChanged<String> onChanged;
  final String? message;

  const _ReplaceRow({
    required this.controller,
    required this.focusNode,
    required this.hasMatches,
    required this.onReplaceCurrent,
    required this.onReplaceAll,
    required this.onChanged,
    this.message,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Full-size labels: replacing is a deliberate, destructive-ish action and
    // these read as the primary controls of the row. The trimmed padding is
    // what keeps the field usable next to them on a small phone.
    final buttonStyle = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(
        Size(0, NoteSearchMetrics.touchTarget),
      ),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: AppSpacing.md),
      ),
      textStyle: const WidgetStatePropertyAll(
        TextStyle(fontSize: FontConstants.body, fontWeight: FontWeight.w600),
      ),
    );

    return Padding(
      // Starts where the search pill starts, so the two rows line up.
      padding: const EdgeInsetsDirectional.fromSTEB(
        AppSpacing.xs,
        0,
        AppSpacing.xs,
        AppSpacing.sm,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<TextEditingValue>(
            valueListenable: controller,
            builder: (context, value, _) => Row(
              children: [
                Expanded(
                  child: _SearchField(
                    controller: controller,
                    focusNode: focusNode,
                    hint: l10n.replaceWith,
                    icon: Icons.find_replace_rounded,
                    compact: true,
                    onChanged: onChanged,
                    suffix: value.text.isNotEmpty
                        ? _ClearFieldButton(
                            tooltip: l10n.clearSearch,
                            compact: true,
                            onPressed: () {
                              controller.clear();
                              onChanged('');
                            },
                          )
                        : null,
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                // Intrinsic width, not Flexible: three flex children would split
                // the row in thirds and starve the field.
                OutlinedButton(
                  onPressed: hasMatches ? onReplaceCurrent : null,
                  style: buttonStyle,
                  child: Text(
                    l10n.replaceOne,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: AppSpacing.xs),
                FilledButton(
                  onPressed: hasMatches ? onReplaceAll : null,
                  style: buttonStyle,
                  child: Text(
                    l10n.replaceAll,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
          if (message != null) _SuccessMessage(message: message!),
        ],
      ),
    );
  }
}

/// The query, typed straight onto the bar's own ground.
///
/// No pill: the bar *is* the field. A container here would put a second
/// surface inside a 48 dp strip and leave the text sitting on neither.
class _QueryField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? trailing;

  const _QueryField({
    required this.controller,
    required this.focusNode,
    required this.hint,
    this.onChanged,
    this.onSubmitted,
    this.trailing,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: NoteSearchMetrics.queryFontSize,
      color: colors.onSurface,
    );

    return Row(
      children: [
        Expanded(
          child: TextField(
            controller: controller,
            focusNode: focusNode,
            style: style,
            decoration: InputDecoration(
              hintText: hint,
              hintStyle: style.copyWith(color: colors.onSurfaceVariant),
              border: InputBorder.none,
              isDense: true,
              isCollapsed: true,
              contentPadding: const EdgeInsetsDirectional.only(
                start: NoteSearchMetrics.queryStartInset,
              ),
            ),
            onChanged: onChanged,
            onSubmitted: onSubmitted,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            keyboardType: TextInputType.text,
            textCapitalization: TextCapitalization.none,
            smartDashesType: SmartDashesType.disabled,
            smartQuotesType: SmartQuotesType.disabled,
            spellCheckConfiguration: SpellCheckConfiguration.disabled(),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: AppSpacing.sm),
          trailing!,
        ],
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final IconData? icon;
  final bool compact;
  final ValueChanged<String>? onChanged;
  final Widget? suffix;

  const _SearchField({
    required this.controller,
    required this.focusNode,
    required this.hint,
    this.icon = Icons.search_rounded,
    this.compact = false,
    this.onChanged,
    this.suffix,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      height: NoteSearchMetrics.fieldHeight,
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(NoteSearchMetrics.fieldRadius),
      ),
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        style: TextStyle(fontSize: FontConstants.body, color: colors.onSurface),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(
            color: colors.onSurfaceVariant,
            fontSize: FontConstants.body,
          ),
          prefixIcon: icon == null
              ? null
              : Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: AppSpacing.md,
                    end: AppSpacing.sm,
                  ),
                  child: Icon(
                    icon,
                    size: AppIconSizes.small,
                    color: colors.onSurfaceVariant,
                  ),
                ),
          prefixIconConstraints: BoxConstraints(
            minWidth: NoteSearchMetrics.touchTarget,
            minHeight: NoteSearchMetrics.fieldHeight,
          ),
          // No wrapping padding: the clear button's own inset already spaces
          // it evenly from the text and the flush counter chip.
          suffixIcon: suffix,
          // The suffix carries its own minimum width; a tight box here would
          // clip the counter as the total grows.
          suffixIconConstraints: BoxConstraints(
            minWidth: 0,
            minHeight: NoteSearchMetrics.fieldHeight,
          ),
          border: InputBorder.none,
          isDense: true,
          contentPadding: EdgeInsetsDirectional.only(
            start: icon == null ? (compact ? AppSpacing.md : AppSpacing.lg) : 0,
            top: AppSpacing.md,
            bottom: AppSpacing.md,
          ),
        ),
        onChanged: onChanged,
        textInputAction: TextInputAction.search,
        autocorrect: false,
        enableSuggestions: false,
        keyboardType: TextInputType.text,
        textCapitalization: TextCapitalization.none,
        smartDashesType: SmartDashesType.disabled,
        smartQuotesType: SmartQuotesType.disabled,
        spellCheckConfiguration: SpellCheckConfiguration.disabled(),
      ),
    );
  }
}

class _IconBtn extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool muted;

  /// Null for [NoteSearchMetrics.iconButtonWidth].
  final double? width;

  const _IconBtn({
    required this.icon,
    required this.tooltip,
    this.onPressed,
    this.muted = false,
    this.width,
  });

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return IconButton(
      onPressed: onPressed,
      tooltip: tooltip,
      icon: Icon(icon),
      iconSize: NoteSearchMetrics.iconSize,
      color: muted || MacLayout.active
          ? colors.onSurfaceVariant
          : colors.primary,
      disabledColor: colors.onSurface.withValues(alpha: 0.38),
      constraints: BoxConstraints.tightFor(
        width: width ?? NoteSearchMetrics.iconButtonWidth,
        height: NoteSearchMetrics.touchTarget,
      ),
      padding: EdgeInsets.zero,
      // Without this the framework pads every button back out to 48 square
      // and four of them eat the query's width on a phone.
      style: const ButtonStyle(tapTargetSize: MaterialTapTargetSize.shrinkWrap),
    );
  }
}

class _OptionsMenu extends StatelessWidget {
  final _SearchOptions options;

  const _OptionsMenu({required this.options});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;

    // No `constraints` here: on PopupMenuButton that sizes the popup, not the
    // button. The tap-target override is what keeps the trigger to the row's
    // 40 dp instead of the framework's padded 48.
    return Theme(
      data: theme.copyWith(
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      child: PopupMenuButton<String>(
        iconSize: NoteSearchMetrics.iconSize,
        padding: EdgeInsets.zero,
        // Colours the button under the pointer as its neighbours are there.
        iconColor: MacLayout.active ? colors.onSurfaceVariant : null,
        constraints: BoxConstraints(
          minWidth: AppTheme.menuWidth,
          maxWidth: MacLayout.active
              ? AppTheme.menuMaxWidth
              : AppTheme.menuWidth,
        ),
        icon: Stack(
          children: [
            Icon(
              Icons.tune_rounded,
              size: NoteSearchMetrics.iconSize,
              color: options.hasActive
                  ? colors.primary
                  : colors.onSurfaceVariant,
            ),
            if (options.hasActive)
              PositionedDirectional(
                end: 0,
                top: 0,
                child: Container(
                  width: NoteSearchMetrics.optionsDotSize,
                  height: NoteSearchMetrics.optionsDotSize,
                  decoration: BoxDecoration(
                    color: colors.primary,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
        tooltip: l10n.options,
        shape: MacLayout.active
            ? null
            : RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(
                  NoteSearchMetrics.sheetRadius,
                ),
              ),
        position: PopupMenuPosition.under,
        onSelected: (value) {
          switch (value) {
            case 'replace':
              options.onToggleReplace();
            case 'case':
              options.onToggleCase();
            case 'whole':
              options.onToggleWholeWord();
            case 'regex':
              options.onToggleRegex();
          }
        },
        itemBuilder: (context) => [
          if (options.showReplaceOption)
            _menuItem(
              'replace',
              l10n.findAndReplace,
              Icons.find_replace_rounded,
              options.showReplace,
              colors,
            ),
          _menuItem(
            'case',
            l10n.matchCase,
            Icons.text_fields_rounded,
            options.caseSensitive,
            colors,
          ),
          _menuItem(
            'whole',
            l10n.wholeWord,
            Icons.abc_rounded,
            options.wholeWord,
            colors,
          ),
          _menuItem(
            'regex',
            l10n.useRegex,
            Icons.code_rounded,
            options.useRegex,
            colors,
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _menuItem(
    String value,
    String label,
    IconData icon,
    bool active,
    ColorScheme colors,
  ) {
    if (MacLayout.active) {
      return _MacOptionItem(
        value: value,
        label: label,
        icon: icon,
        checked: active,
      );
    }
    return PopupMenuItem(
      value: value,
      child: Row(
        children: [
          Icon(
            icon,
            size: AppIconSizes.small,
            color: active ? colors.primary : colors.onSurfaceVariant,
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                color: active ? colors.primary : colors.onSurface,
                fontWeight: active ? FontWeight.w600 : FontWeight.normal,
              ),
            ),
          ),
          if (active)
            Icon(
              Icons.check_rounded,
              size: AppIconSizes.buttonIcon,
              color: colors.primary,
            ),
        ],
      ),
    );
  }
}

class _SuccessMessage extends StatelessWidget {
  final String message;

  const _SuccessMessage({required this.message});

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.sm),
      child: Semantics(
        liveRegion: true,
        child: Container(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.md,
            vertical: AppSpacing.xs,
          ),
          decoration: BoxDecoration(
            color: colors.primaryContainer,
            borderRadius: BorderRadius.circular(AppSpacing.sm),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.check_circle_outline_rounded,
                size: AppIconSizes.tiny,
                color: colors.onPrimaryContainer,
              ),
              const SizedBox(width: AppSpacing.xs),
              Text(
                message,
                style: TextStyle(
                  fontSize: FontConstants.caption,
                  color: colors.onPrimaryContainer,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
