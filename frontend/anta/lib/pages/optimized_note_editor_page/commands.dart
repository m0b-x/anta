part of '../optimized_note_editor_page.dart';

/// What the Mac's menu bar does to the note. Each line runs what its key in the
/// text and its button run: Flutter has a key before the menu bar does, so the
/// two are roads into one method.
mixin _NoteEditorCommands on _NoteEditorFind {
  /// Published by `build`, find's four among them: a page answers through one
  /// scope.
  late final Map<AppCommandId, AppCommandBinding> _commands = {
    ..._findCommands,
    // Also with nothing to write: a line that is off answers its key with a
    // beep, and this one is pressed out of habit. In the preview as well, where
    // a box can be ticked.
    AppCommandId.save: AppCommandBinding(
      invoke: () => unawaited(_save()),
      isEnabled: () => !_isLoading && !_readOnly && _isInItsDatabase(),
    ),
    AppCommandId.sendCopy: AppCommandBinding(
      invoke: _showExportFormatDialog,
      isEnabled: () =>
          !_isLoading && !_readOnly && _isStorable && _isInItsDatabase(),
    ),
    AppCommandId.undo: _inText(
      const CodeShortcutUndoIntent(),
      isEnabled: () => _isWritable && _historyState.canUndo,
    ),
    AppCommandId.redo: _inText(
      const CodeShortcutRedoIntent(),
      isEnabled: () => _isWritable && _historyState.canRedo,
    ),
    AppCommandId.cut: _inText(
      const CodeShortcutCutIntent(),
      isEnabled: () => _isWritable,
    ),
    AppCommandId.copy: _inText(
      const CodeShortcutCopyIntent(),
      isEnabled: () => _isTextShown,
    ),
    AppCommandId.paste: _inText(
      const CodeShortcutPasteIntent(),
      isEnabled: () => _isWritable,
    ),
    AppCommandId.selectAll: _inText(
      const CodeShortcutSelectAllIntent(),
      isEnabled: () => _isTextShown,
    ),
    for (final (id, shortcutId) in const [
      (AppCommandId.bold, 'default_bold'),
      (AppCommandId.italic, 'default_italic'),
      (AppCommandId.checkbox, 'default_checkbox'),
      (AppCommandId.bulletedList, 'default_bullet_list'),
      (AppCommandId.numberedList, 'default_numbered_list'),
    ])
      id: AppCommandBinding(
        invoke: () => _runBuiltIn(shortcutId),
        isEnabled: () => _isWritable,
      ),
    AppCommandId.yourShortcuts: AppCommandBinding.submenu(
      children: () => [
        for (final shortcut in _shortcuts)
          if (!shortcut.isDefault && shortcut.isVisible)
            (label: shortcut.label, invoke: () => _pressShortcut(shortcut)),
      ],
      isEnabled: () => _isWritable,
    ),
    AppCommandId.previewNote: AppCommandBinding(
      invoke: _togglePreviewMode,
      isEnabled: () => !_isLoading && _canPreview,
      isChecked: () => !_isLoading && _showPreview,
    ),
  };

  bool get _isTextShown => !_isLoading && !_showPreview;

  /// Whether what a command writes would be the person's own, and seen.
  bool get _isWritable => _isTextShown && !_readOnly;

  /// Whether the note has a row to be sent by, or gets one from the flush that
  /// goes before the sending: an empty new note does not.
  bool get _isStorable => _saves.effectiveNoteId != null || !_saves.isBlank;

  /// Whether the menu bar was last told that a new note is [_isStorable].
  bool _toldStorable = false;

  /// Writes now what auto-save would write a little later. A new note that
  /// could not be created is tried again, which else takes another letter. What
  /// fails is said: of a new note the bar shows no more than that it is unsaved.
  /// Over another page it would read as that one's, and auto-save goes on.
  Future<void> _save() async {
    if (await _saves.saveOnRequest() || !mounted || !_isShown) return;
    CustomSnackbar.showError(
      _messageContext,
      AppLocalizations.of(context)!.saveStatusError,
      withToolbarOffset: _barIsDocked,
    );
  }

  /// One of Edit's six, by the intent its key has in the text and so through
  /// the same action. It wants the keys there ([AppCommands.hasKeys]).
  AppCommandBinding _inText(
    Intent intent, {
    required ValueGetter<bool> isEnabled,
  }) => AppCommandBinding(
    invoke: () {
      final text = _contentFocusNode.context;
      if (text != null) Actions.maybeInvoke(text, intent);
    },
    isEnabled: () => AppCommands.hasKeys(_contentFocusNode) && isEnabled(),
  );

  /// Does what the button of [shortcut] does in the bar.
  Future<void> _pressShortcut(CustomMarkdownShortcut shortcut) =>
      shortcut.insertType == CustomMarkdownShortcut.generatorType
      ? _showGenerator()
      : _handleShortcut(shortcut);

  /// Presses the built-in button [id] of this note's bar, hidden or not, or
  /// the shipped one where the bar has none.
  Future<void> _runBuiltIn(String id) => _handleShortcut(
    _shortcuts
        .followedBy(DefaultMarkdownShortcuts.shortcuts)
        .firstWhere((shortcut) => shortcut.id == id),
  );

  /// ⌘B and ⌘I in the text, and the formats of its menu. They name the marker
  /// the shipped button writes; a restored bar may have another under its id.
  void _runFormat(String marker) => unawaited(
    _runBuiltIn(
      DefaultMarkdownShortcuts.shortcuts
          .firstWhere((shortcut) => shortcut.beforeText == marker)
          .id,
    ),
  );

  /// Nothing rebuilds the page when a new note's first word follows a space, or
  /// is taken back before the note is created. One that is stored stays so.
  @override
  void _onTextChanged() {
    super._onTextChanged();
    if (!MacLayout.active || _saves.effectiveNoteId != null) return;
    if (_isStorable == _toldStorable) return;
    _toldStorable = !_toldStorable;
    AppCommands.instance.refresh();
  }

  /// Nor does anything when the note's database closes or is back.
  @override
  void _onDatabaseReplaced() {
    super._onDatabaseReplaced();
    if (MacLayout.active) AppCommands.instance.refresh();
  }
}
