part of '../optimized_note_editor_page.dart';

/// The markdown bar's work: a shortcut and its counters, the Generator, ghost
/// text, the format keys, paste and indent, the bar switcher, and a dragged
/// order.
mixin _NoteEditorToolbar on _NoteEditorTaps {
  /// Adopts a dragged shortcut order locally before the bloc answers, so
  /// the row does not snap back for the length of the write.
  Future<void> _handleReorderComplete(
    List<CustomMarkdownShortcut> reorderedShortcuts,
  ) async {
    final bar = _bar;
    if (bar != null) {
      setState(() {
        _bar = bar.copyWith(currentShortcuts: reorderedShortcuts);
      });
    }
    context.read<MarkdownBarBloc>().add(
      UpdateShortcuts(
        profileId: _activeBarProfileId,
        shortcuts: reorderedShortcuts,
      ),
    );
  }

  /// Same for the utility half of the toolbar; the settings controller
  /// updates its value before writing, so nothing is re-read here.
  Future<void> _handleUtilityReorderComplete(
    List<UtilityButtonConfig> reorderedUtilities,
  ) => _editorSettings.setToolbarUtilityConfig(reorderedUtilities);

  /// A pick that counted nothing — the counters not loaded, the counter
  /// gone, a write that failed — writes nothing into the note and says so,
  /// or the person reads the missing number as a slow insert.
  ///
  /// A load in flight (the launch's, or the one after a database switch)
  /// lands within a second, so the button waits for it as the picker's own
  /// return from the counters page does, rather than call a press that
  /// would have worked a failure.
  ///
  /// One wait at a time ([_openDoor]): every tap in it would resume on the
  /// same load and stack a picker of its own, each able to count.
  Future<void> _showCounterPicker() => _openDoor(_pickCounter);

  Future<void> _pickCounter(ValueGetter<bool> mayOpen) async {
    final bloc = context.read<CounterBloc>();
    var counterState = bloc.state;
    if (counterState is! CounterLoaded && counterState is! CounterError) {
      try {
        counterState = await bloc.stream
            .where((s) => s is CounterLoaded || s is CounterError)
            .first
            .timeout(const Duration(seconds: 2), onTimeout: () => bloc.state);
      } on StateError {
        // The bloc closed under the wait — the page leaving, or a database
        // switch replacing it: there is nothing left to pick from.
        return;
      }
    }
    if (!mounted || !mayOpen()) return;
    if (counterState is CounterError) {
      CustomSnackbar.showError(
        _messageContext,
        AppLocalizations.of(context)!.counterLoadError,
        withToolbarOffset: _barIsDocked,
      );
      return;
    }
    if (counterState is! CounterLoaded) {
      _showNotCounted();
      return;
    }

    var managesCounters = false;
    final selected = await AppDialogs.counterPicker(
      context,
      counters: counterState.counters,
      counterValues: counterState.counterValues,
      noteId: _saves.effectiveNoteId,
      onManageCounters: () async {
        // In a column the counters lie over the note, where nothing is placed
        // under a dialog: the picker goes first.
        if (_isSeated) {
          managesCounters = true;
          Navigator.pop(context);
          return null;
        }
        await AppNavigator.toCounterManagement(
          context,
          noteId: _saves.effectiveNoteId,
        );
        if (!mounted) return null;
        final bloc = context.read<CounterBloc>();
        bloc.add(RefreshCounters(noteId: _saves.effectiveNoteId));
        final updated = await bloc.stream
            .where((s) => s is CounterLoaded)
            .first
            .timeout(const Duration(seconds: 2), onTimeout: () => bloc.state);
        if (updated is! CounterLoaded) return null;
        return (
          counters: updated.counters,
          counterValues: updated.counterValues,
        );
      },
    );

    if (managesCounters && mounted) {
      unawaited(
        AppNavigator.toCounterManagement(
          context,
          noteId: _saves.effectiveNoteId,
        ),
      );
      return;
    }
    if (selected == null || !mounted) return;

    final currentValue = await _mutateShortcutCounter(
      selected.id,
      CounterOp.increment,
    );
    if (!mounted) return;
    // Nothing was counted, so the note is not told a number.
    if (currentValue == null) {
      _showNotCounted();
      return;
    }
    _edits.runGuarded(() {
      _contentController.runRevocableOp(() {
        _contentController.replaceSelection(currentValue.toString());
      });
    });
    _onTextChanged();
  }

  void _showNotCounted() {
    CustomSnackbar.showError(
      _messageContext,
      AppLocalizations.of(context)!.counterPickerNotCounted,
      withToolbarOffset: _barIsDocked,
    );
  }

  /// Wraps the current editor selection as ghost text (`{{ … }}`). With
  /// no selection, inserts an empty `{{  }}` and parks the caret between
  /// the markers so the user can type the placeholder.
  void _insertGhostText() {
    final beforeLength = _contentController.textLength;
    _edits.runGuarded(
      () => MarkdownShortcutInserter.insertGhost(_contentController),
    );
    _onTextChanged();
    // Same reflow the generic shortcut path gets: wrapping a wide
    // selection in `{{ … }}` grows the line exactly as Bold does.
    _edits.reformatInserted(beforeLength: beforeLength);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _contentController.makeCursorVisible();
    });
  }

  /// Wraps the selection in [shortcut]'s before/after text, dropping a
  /// selected ghost placeholder into the slot when there is no selection —
  /// see [MarkdownShortcutInserter.insertWithGhostSlot].
  void _insertWithGhostSlot(CustomMarkdownShortcut shortcut) {
    final beforeLength = _contentController.textLength;
    _edits.runGuarded(
      () => MarkdownShortcutInserter.insertWithGhostSlot(
        _contentController,
        shortcut,
      ),
    );
    _onTextChanged();
    // Same reflow the generic shortcut path gets: `{name: … }` around a
    // wide selection is exactly as likely to overflow as Bold's markers.
    _edits.reformatInserted(beforeLength: beforeLength);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _contentController.makeCursorVisible();
    });
  }

  /// The heading level of the line the heading menu would rewrite — the
  /// selection's start line, as [ShortcutApplier.applyHeaderLevel] reads
  /// it — so the menu checks the level a second pick removes.
  int? _caretHeadingLevel() {
    final lines = _contentController.codeLines;
    final index = _contentController.selection.startIndex;
    if (index < 0 || index >= lines.length) return null;
    // An underline answers its heading's level, negated.
    final level = _render.headingLevelAt(index);
    return level == 0 ? null : level.abs();
  }

  /// Ctrl/Cmd+B and Ctrl/Cmd+I, through the bookkeeping the bar's Bold
  /// and Italic get in [_handleShortcut]: the tracker's guard, the length
  /// resync, the reflow of a wide wrap and the caret kept in view. Not the
  /// Mac's, whose keys do what the menu bar's lines do
  /// ([_NoteEditorCommands._runFormat]).
  void _toggleFormatShortcut(String marker) {
    final beforeLength = _contentController.textLength;
    _edits.runGuarded(
      () => ShortcutApplier.toggleWrap(_contentController, marker),
    );
    _onTextChanged();
    _edits.reformatInserted(beforeLength: beforeLength);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _contentController.makeCursorVisible();
    });
  }

  /// The bar's Paste. Focus first: on an unfocused editor the insert would
  /// land at a stale caret with none painted and the keyboard down, so the
  /// user could not see where the text went.
  void _pasteFromBar() {
    _contentFocusNode.requestFocus();
    _contentController.paste();
  }

  /// The bar's indent and outdent — the Tab edit a soft keyboard cannot
  /// send. Guarded like every other programmatic insert so the tracker
  /// never reads the indent's growth as typing or a paste.
  ///
  /// A tap that changes nothing (an Indent at the nesting cap, an Outdent
  /// at column 0) is no edit: it must not mark the note unsaved or
  /// schedule a save.
  void _shiftListIndent({required bool outdent}) {
    _focusContentFirst();
    final CodeLines before = _contentController.codeLines;
    _edits.runGuarded(
      () => ListIndentAction.apply(
        _contentController,
        outdent: outdent,
        isFenceLine: _render.lineInFence,
      ),
    );
    if (_contentController.codeLines == before) return;
    _onTextChanged();
  }

  /// Raises the caret and the keyboard before a bar edit, as the bar's
  /// Paste does: on an unfocused editor the edit would land at a stale,
  /// unpainted caret (U2.1).
  void _focusContentFirst() {
    if (!_contentFocusNode.hasFocus) _contentFocusNode.requestFocus();
  }

  Future<void> _handleShortcut(CustomMarkdownShortcut shortcut) async {
    _focusContentFirst();
    // Ghost text has bespoke insert behavior (on an empty selection the
    // caret lands inside the placeholder), so it bypasses the generic
    // applier — mirroring how the header shortcut has its own handling.
    if (shortcut.id == 'default_ghost') {
      _insertGhostText();
      return;
    }

    // Colour constructs wrap a selection like Bold, but on an empty
    // selection they drop a ghost placeholder into the slot so the
    // fill-in is visible and tappable instead of a bare caret.
    if (shortcut.id == 'default_color_text' ||
        shortcut.id == 'default_color_highlight') {
      _insertWithGhostSlot(shortcut);
      return;
    }

    // Counter mutations and date resolution are awaited *first*, with the
    // document untouched. The write below has to be synchronous: an insert
    // landing in a microtask would arrive after both wrappers around it had
    // returned, so the tracker would diff it as a paste (and a one-newline
    // insert at the end of a list line as an Enter, growing a marker), and
    // the reflow below would measure a length nothing had changed yet.
    final text = await ShortcutApplier.resolve(
      controller: _contentController,
      shortcut: shortcut,
      mutateCounter: _mutateShortcutCounter,
    );
    if (!mounted) return;

    // Store length before applying the shortcut to calculate inserted range
    final beforeLength = _contentController.textLength;

    // The guard keeps the tracker's paste heuristic out of the revocable
    // op — `replaceSelection` notifies synchronously, and a reformat
    // running mid-op would work off stale offsets and then be repeated
    // below. It also resyncs the length, so the next keystroke diffs
    // against what the shortcut actually left behind.
    //
    // The revocable op inside it makes the whole shortcut one undo entry
    // whatever the insert does — a wrap toggle is a replace plus a
    // selection, and an insert that wrote the value directly would
    // otherwise merge into the typing burst before it.
    _edits.runGuarded(() {
      _contentController.runRevocableOp(() {
        // A null resolution is a rewrite — a heading level, a line marker
        // or a wrapper toggled — rather than an insert at the selection.
        if (text == null) {
          ShortcutApplier.applyRewrite(
            _contentController,
            shortcut,
            isFenceLine: _render.lineInFence,
            headingLevelAt: _render.headingLevelAt,
          );
        } else {
          _contentController.replaceSelection(text);
        }
      });
    });

    _onTextChanged();

    // Reflow whatever the shortcut inserted, if it was wide enough to
    // need it and auto-break is on (the tracker checks both).
    _edits.reformatInserted(beforeLength: beforeLength);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _contentController.makeCursorVisible();
      }
    });
  }

  /// Opens the Generator's sheet and writes the series it hands back.
  ///
  /// The counters are awaited one by one with the document untouched, for
  /// the reason [_handleShortcut] gives, and where the series lands is read
  /// only then: a keystroke that arrived meanwhile has moved the caret with
  /// it, and a remote merge keeps it at its line and column, clamped, exactly
  /// as it does for a shortcut ([_adoptLoadedContent]).
  ///
  /// A page that is covered or leaving by then takes neither the text nor the
  /// focus, and the series is lost; what its counters already counted stays
  /// counted, as a shortcut's does.
  ///
  /// The door ([_openDoor]) is over with the series it writes, not with its
  /// sheet: anything opened while that is counted would have it lost.
  Future<void> _showGenerator() => _openDoor(_runGenerator);

  /// Whether a late write may still land here: the page is on top and not on
  /// its way out. Asked only of a mounted page.
  bool get _takesLateWrite => _isFrontmost && !_isExiting;

  Future<void> _runGenerator(ValueGetter<bool> mayOpen) async {
    var config = GeneratorConfig.fresh;
    var maxLines = SettingsKeys.defaultGeneratorMaxLines;
    var appearance = const CalendarAppearance();
    // A read that fails must not make the tap a dead one: the sheet opens
    // with the defaults of what was not read.
    try {
      final settings = await SettingsService.getInstance();
      config = await settings.getGeneratorConfig();
      maxLines = await settings.getGeneratorMaxLines();
      appearance = await settings.getCalendarAppearance();
    } catch (e) {
      debugPrint('[NoteEditor] Generator settings read error: $e');
    }
    if (!mounted || !mayOpen()) return;

    final counterState = context.read<CounterBloc>().state;
    final dateFormat = _barDateFormat;
    final request = await GeneratorSheet.show(
      context,
      initial: config,
      maxLines: maxLines,
      appDateFormat: dateFormat,
      counters: [
        if (counterState is CounterLoaded)
          for (final counter in counterState.counters)
            GeneratorCounterChoice(
              id: counter.id,
              name: counter.name,
              step: counter.step,
            ),
      ],
      readCounter: (id) => _mutateShortcutCounter(id, CounterOp.keep),
      onDraft: (draft) => unawaited(_keepGeneratorDraft(draft)),
      barShortcuts: [
        for (final shortcut in _shortcuts)
          if (shortcut.isVisible &&
              shortcut.insertType != CustomMarkdownShortcut.generatorType)
            shortcut,
      ],
      appearance: appearance,
    );
    if (request == null || !mounted || !_takesLateWrite) return;

    final plan = GeneratorPlan.of(
      request,
      maxLines: maxLines,
      appDateFormat: dateFormat,
      locale: GeneratorSheet.seriesLocaleOf(context),
    );
    if (plan.isEmpty) return;
    final counted = <int?>[];
    for (final index in plan.counterTokens) {
      final binding = request.config.counters[index];
      counted.add(await _mutateShortcutCounter(binding.counterId, binding.op));
      if (!mounted) return;
    }
    if (!mounted || !_takesLateWrite) return;
    final series = plan.render(counted);

    _focusContentFirst();
    final beforeLength = _contentController.textLength;
    _edits.runGuarded(
      () => GeneratorInserter.insert(
        _contentController,
        series: series,
        separator: request.config.separator,
      ),
    );
    _onTextChanged();
    _edits.reformatInserted(beforeLength: beforeLength);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _contentController.makeCursorVisible();
    });
  }

  /// The pattern the active bar's Date button writes, which a Generator that
  /// names no format of its own follows.
  String get _barDateFormat {
    for (final shortcut in _shortcuts) {
      if (shortcut.id != 'default_date') continue;
      return shortcut.dateFormat ?? ShortcutApplier.fallbackDateFormat;
    }
    return ShortcutApplier.fallbackDateFormat;
  }

  /// Keeps the Generator as it was left. A write that fails costs only that,
  /// so it is logged and the insert goes on without it.
  Future<void> _keepGeneratorDraft(GeneratorConfig draft) async {
    try {
      final settings = await SettingsService.getInstance();
      await settings.setGeneratorConfig(draft);
    } catch (e) {
      debugPrint('[NoteEditor] Generator config save error: $e');
    }
  }

  /// Resolves one `{cN}` binding for [ShortcutApplier.resolve] — see
  /// [CounterBloc.shortcutValue].
  Future<int?> _mutateShortcutCounter(String counterId, CounterOp op) async {
    if (!mounted) return null;
    return context.read<CounterBloc>().shortcutValue(
      counterId,
      op,
      noteId: _saves.effectiveNoteId ?? widget.noteId,
      unfiled: _unfiledCounterPresses,
    );
  }

  /// Opens the bar switcher bottom sheet and applies the selection.
  Future<void> _showBarSwitcher() => _openDoor((mayOpen) async {
    if (!mayOpen()) return;
    final result = await BarSwitcherSheet.show(
      context,
      currentProfileId: _activeBarProfileId,
      noteId: _saves.effectiveNoteId ?? widget.noteId,
    );
    if (result == null || !mounted) return;

    final noteId = _saves.effectiveNoteId ?? widget.noteId;

    if (result.clearedOverride) {
      if (noteId != null) {
        context.read<MarkdownBarBloc>().add(
          SetNoteBarAssignment(noteId: noteId, profileId: null),
        );
      }
      return;
    }

    if (result.profile != null) {
      final selected = result.profile!;
      if (noteId != null) {
        context.read<MarkdownBarBloc>().add(
          SetNoteBarAssignment(noteId: noteId, profileId: selected.id),
        );
      } else {
        context.read<MarkdownBarBloc>().add(
          SetActiveProfile(profileId: selected.id),
        );
      }
    }
  });

  /// Opens the markdown settings page.
  ///
  /// Nothing is re-read after the push: this is a page route, so
  /// [didPopNext] re-reads the settings and re-resolves the bar on the way
  /// back — the same path a restored Markdown settings page pops through.
  Future<void> _openMarkdownSettings() =>
      AppNavigator.toMarkdownSettings(context, allShortcuts: _shortcuts);
}
