part of '../event_editor_sheet.dart';

/// The event's alerts, its category and its linked note: seeding, adding,
/// editing and removing an alert, the sheet's settings, the two pickers and
/// the category suggestion.
mixin _EventEditorAlertsAndLinks on _EventEditorSaving {
  /// Gives a brand-new event the alert the Calendar settings say it should
  /// start with (§5.1). Runs inside [_loadSheetSettings]'s `setState`.
  ///
  /// Three guards, each closing a way the seed could be a lie: an existing
  /// event's alerts are its own, a user who already added one has said what
  /// they want, and a default of `none` means new events get nothing at all.
  ///
  /// Reports whether it seeded, so the caller re-baselines the alert
  /// fingerprint for the seed and for nothing else.
  bool _seedDefaultAlert() {
    if (_isEditing || _alertsTouched || _alerts.isNotEmpty) return false;
    final hasDefault = _isAllDay
        ? _allDayAlertDefault != null
        : _timedAlertDefault != null;
    if (!hasDefault) return false;
    _alerts = [
      AlertEditorSheet.draft(
        eventId: '',
        allDay: _isAllDay,
        timedDefault: _timedAlertDefault,
        allDayDefault: _allDayAlertDefault,
      ),
    ];
    return true;
  }

  /// Opens the alert sheet on a brand-new alert, and keeps it only if the user
  /// saves. Never offers Remove there: closing the sheet already means "no".
  Future<void> _addAlert() async {
    _blur();
    if (_alerts.length >= kMaxAlertsPerEvent) return;
    final draft = AlertEditorSheet.draft(
      eventId: widget.initialEvent?.id ?? '',
      allDay: _isAllDay,
      timedDefault: _timedAlertDefault,
      allDayDefault: _allDayAlertDefault,
    );
    final result = await AlertEditorSheet.show(
      context,
      alert: draft,
      event: _alertPreviewEvent,
      canRemove: false,
      showRemoveAfter: _isOneTimeEvent,
      removeAfterAlert: _removeAfterAlert,
      sandbox: widget.sandbox,
    );
    if (!mounted) return;
    switch (result) {
      case null:
      case AlertEditorRemoved():
        return;
      case AlertEditorSaved(:final alert, :final removeAfterAlert):
        setState(() {
          _alertsTouched = true;
          _alerts = [..._alerts, alert];
          if (_isOneTimeEvent) _removeAfterAlert = removeAfterAlert;
        });
    }
  }

  Future<void> _editAlert(EventAlert alert) async {
    _blur();
    final result = await AlertEditorSheet.show(
      context,
      alert: alert,
      event: _alertPreviewEvent,
      showRemoveAfter: _isOneTimeEvent,
      removeAfterAlert: _removeAfterAlert,
      sandbox: widget.sandbox,
    );
    if (!mounted || result == null) return;
    setState(() {
      _alertsTouched = true;
      switch (result) {
        case AlertEditorRemoved():
          _alerts = [
            for (final a in _alerts)
              if (a.id != alert.id) a,
          ];
        case AlertEditorSaved(:final alert, :final removeAfterAlert):
          _alerts = [
            for (final existing in _alerts)
              if (existing.id == alert.id) alert else existing,
          ];
          if (_isOneTimeEvent) _removeAfterAlert = removeAfterAlert;
      }
    });
  }

  void _removeAlert(EventAlert alert) {
    setState(() {
      _alertsTouched = true;
      _alerts = [
        for (final a in _alerts)
          if (a.id != alert.id) a,
      ];
    });
  }

  Future<void> _loadSheetSettings() async {
    final settings = await SettingsService.getInstance();
    final palette = await settings.getColorPalette();
    final liveRendering = await settings.getLiveMarkdownRendering();
    final descriptionLimit = await settings.getEventDescriptionLimit();
    final railStyle = await settings.getCalendarDayRailStyle();
    final alertSettings = await settings.getAlertSettings();
    final haptics = await settings.getHapticFeedback();
    // Read only where a suggester could be used, so every other form reads
    // exactly what it read before suggestions.
    final ask = _isEditing ? null : widget.categorySuggester;
    final suggest = ask != null && await settings.getEventCategorySuggestions();
    if (!mounted) return;
    // Both reach the editor surface non-destructively: the span memos are
    // cleared and re_editor is nudged to rebuild its display paragraphs.
    // Money stays disabled (the builder's default) — the ledger is a
    // per-note concept, so `$` rows in a description are literal text.
    _descriptionSpanBuilder.configureColors(palette);
    final rerender =
        palette != _colorPalette || liveRendering != _liveMarkdownRendering;
    var seeded = false;
    setState(() {
      _colorPalette = palette;
      _liveMarkdownRendering = liveRendering;
      _hapticsEnabled = haptics;
      _descriptionLimit = descriptionLimit;
      _dayRailEnabled = railStyle != DayRailStyle.none;
      _timedAlertDefault = alertSettings.timedDefault;
      _allDayAlertDefault = alertSettings.allDayDefault;
      seeded = _seedDefaultAlert();
      _suggesting = suggest;
    });
    if (ask != null && suggest) unawaited(_startSuggesting(ask));
    // The seed is the settings' work, not the user's, so it is folded into
    // the alert baseline alone — never gated on the rest of the form, which a
    // keystroke may already have moved while this future was in flight.
    if (seeded) _initialAlertsFingerprint = _alertsFingerprint();
    if (rerender) {
      _descriptionController.forceRepaint();
      _relayDescriptionChange();
    }
  }

  Future<void> _pickCategory(BuildContext anchor) async {
    final picked = await CategoryPickerSheet.pickSingle(
      context,
      anchor: anchor,
      selectedId: _categoryId,
      sandbox: widget.sandbox,
    );
    if (!mounted) return;
    // The picker can make a category, picked or not: the suggestion is read
    // again over the catalogue as it is now.
    if (_suggesting) _readSuggestion();
    if (picked == null) return;
    setState(() {
      _setCategory(picked);
      _suggestionBase = null;
    });
  }

  /// Writes [id] as the form's category, as a pick does: the kind's presence
  /// defaults follow, and a birthday pre-fills its repeat. Runs inside the
  /// caller's `setState`.
  void _setCategory(String id) {
    _writeCategory(id);
    // Birthdays are inherently yearly. When the user tags a brand-new,
    // still-one-time event as a birthday, pre-fill a yearly recurrence so it
    // repeats every year with no extra taps. A recurrence the user already
    // configured is left untouched.
    if (id == kBirthdayCategoryId && _mode == _RepeatMode.oneTime) {
      _mode = _RepeatMode.recurring;
      _kind = RepeatKind.yearly;
      // Birthdays are the canonical occurrence-count use: with the birth
      // date as start, every occurrence shows the age. Pre-filled only on
      // the same fresh-event path as the yearly rule above; the style
      // follows yearly's default unless the user already chose one.
      _countOccurrences = true;
      if (!_countStyleTouched) {
        _countStyle = _defaultCountStyleFor(RepeatKind.yearly);
      }
    }
  }

  /// [_setCategory] without the birthday pre-fill: what a put-back writes,
  /// since it returns the form to what it held, never to a fresh pick.
  void _writeCategory(String id) {
    _categoryId = id;
    _applyKindPresenceDefaults();
  }

  /// Listens to the title and asks the opener for the model, once the
  /// settings say the form suggests. The listener is on from here so a title
  /// typed while the model builds is read the moment it arrives.
  Future<void> _startSuggesting(
    Future<CategorySuggester> Function() ask,
  ) async {
    _suggestionText = _titleController.text;
    _titleController.addListener(_onTitleForSuggestion);
    await _askForSuggester(ask);
  }

  /// Asks the opener for the model of the categories as they are now. The
  /// model in hand keeps answering until the next one arrives, and an answer
  /// a newer ask has overtaken is dropped — unless the form has no model
  /// yet: one built for the catalogue of a moment ago is better than none
  /// while the newer ask is in flight, or if it fails.
  Future<void> _askForSuggester(
    Future<CategorySuggester> Function() ask,
  ) async {
    final revision = CalendarCategories.revision;
    _suggesterRevision = revision;
    final CategorySuggester suggester;
    try {
      suggester = await ask();
    } catch (e, st) {
      // The form works without a suggestion; the row keeps what it shows.
      debugPrint('[EventEditorSheet] category suggester failed: $e\n$st');
      return;
    }
    if (!mounted) return;
    if (revision != _suggesterRevision && _suggester != null) return;
    _suggester = suggester;
    _readSuggestion();
  }

  /// A controller also notifies for a caret or selection move: only a change
  /// of the text restarts the pause.
  void _onTitleForSuggestion() {
    final text = _titleController.text;
    if (text == _suggestionText) return;
    _suggestionText = text;
    _suggestionTimer?.cancel();
    _suggestionTimer = Timer(
      CategorySuggestionMetrics.typingPause,
      _readSuggestion,
    );
  }

  void _readSuggestion() {
    if (!mounted) return;
    final suggester = _suggester;
    if (suggester != null) {
      _suggestedCategoryId.value = suggester
          .suggest(_titleController.text)
          ?.categoryId;
    }
    // The catalogue changed under the model — a category made in this
    // form's own picker, a pull that brought one — and a model built before
    // it cannot name it. Asked once per change: a failed ask is not retried
    // until the catalogue moves again.
    final ask = widget.categorySuggester;
    if (ask != null && _suggesterRevision != CalendarCategories.revision) {
      unawaited(_askForSuggester(ask));
    }
  }

  // The chip's writes follow one rule: a put-back returns the form to what
  // it would hold had the chip never been tapped, except for what the person
  // changed since. The base ([_suggestionBase]) is what it would hold.

  /// The chip's tap: applies [id] through the pick's own code, birthday
  /// pre-fill included. No blur — the person is typing the title, and the
  /// keyboard stays up.
  ///
  /// A second apply in one chain first undoes the chip's last write (the
  /// repeat, when the person left it alone), so the new category's pre-fill
  /// starts from the form as it was, and keeps the base category: a
  /// put-back after any number of applies returns the one the chip first
  /// replaced. A repeat the person changed in between becomes the base's —
  /// it is theirs now.
  void _applySuggestion(String id) {
    setState(() {
      final held = _suggestionBase;
      final String baseCategory;
      final _SuggestionRepeat baseRepeat;
      if (held == null) {
        baseCategory = _categoryId;
        baseRepeat = _repeatNow();
      } else {
        baseCategory = held.categoryId;
        if (_repeatFingerprint() == held.repeatPrint) {
          _restoreRepeat(held.repeat);
          baseRepeat = held.repeat;
        } else {
          baseRepeat = _repeatNow();
        }
      }
      _setCategory(id);
      _suggestionBase = (
        categoryId: baseCategory,
        repeat: baseRepeat,
        repeatPrint: _repeatFingerprint(),
      );
      _suggestionWrites++;
    });
  }

  /// The chip's second tap: the base category comes back without a
  /// pre-fill of its own, and the base repeat with it only while the repeat
  /// is still what the chip's last write left — a wrong suggestion undone
  /// leaves no yearly series behind, and a repeat the person set since is
  /// not taken from them.
  ///
  /// The base category is written even if it was archived since: that is
  /// what the form would hold had the chip never been tapped, as a form
  /// opened on it before it was archived still holds it.
  void _putBackSuggestion() {
    final base = _suggestionBase;
    if (base == null) return;
    setState(() {
      _writeCategory(base.categoryId);
      if (_repeatFingerprint() == base.repeatPrint) _restoreRepeat(base.repeat);
      _suggestionBase = null;
      _suggestionWrites++;
    });
  }

  _SuggestionRepeat _repeatNow() => (
    mode: _mode,
    kind: _kind,
    countOccurrences: _countOccurrences,
    countStyle: _countStyle,
  );

  void _restoreRepeat(_SuggestionRepeat repeat) {
    _mode = repeat.mode;
    _kind = repeat.kind;
    _countOccurrences = repeat.countOccurrences;
    _countStyle = repeat.countStyle;
  }

  /// Every part of the repeat the Repeat sheet and the count rows can
  /// change, as [_fingerprint] lists them: the test for "the person has
  /// touched the repeat since the chip wrote it".
  String _repeatFingerprint() {
    final weekdays = _weekdays.toList()..sort();
    return [
      _mode,
      _kind,
      _interval,
      weekdays,
      _endDate,
      _retroactive,
      _countOccurrences,
      _countStyle,
      _additionalDates,
    ].join('\u0000');
  }

  /// Resolve the display title for the currently linked note. If the note
  /// no longer exists — hard-deleted or soft-deleted — flag it so the tile
  /// shows a "missing" state instead of a blank label. The stale id is kept
  /// until the user explicitly removes or replaces the link.
  ///
  /// Uses [NoteRepository.getNotesByIds] rather than `getNoteById` because
  /// only the former filters out soft-deleted notes (the app deletes notes
  /// soft), so a deleted note correctly reads as missing here.
  Future<void> _loadLinkedNoteTitle() async {
    final id = _noteId;
    if (id == null) return;
    final notes = await GetIt.I<NoteRepository>().getNotesByIds([id]);
    if (!mounted) return;
    final note = notes.isEmpty ? null : notes.first;
    setState(() {
      if (note == null) {
        _noteMissing = true;
        _noteTitle = null;
      } else {
        _noteMissing = false;
        _noteTitle = note.title;
      }
    });
  }

  Future<void> _pickNote() async {
    // A partner's note never: its money lines would count for my event.
    final picked = await showNotePickerDialog(context, ownOnly: true);
    if (picked == null || !mounted) return;
    setState(() {
      _noteId = picked.id;
      _noteTitle = picked.title;
      _noteMissing = false;
    });
  }

  void _clearNote() {
    setState(() {
      _noteId = null;
      _noteTitle = null;
      _noteMissing = false;
    });
  }
}
