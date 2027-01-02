part of '../generator_sheet.dart';

/// The sheet's draft and everything that changes it. Every change goes
/// through [_update], which plans the series once: the sheet is rebuilt on
/// each keyboard frame, and the plan with it would be.
abstract class _GeneratorDraft extends State<GeneratorSheet> {
  /// The config as edited. Its weekdays may be empty here and nowhere else:
  /// the last day can be turned off on the way to another ([_draft]).
  late GeneratorConfig _config;
  late final DateTime _today;
  late DateTime _start;

  /// The day pinned as the series' end, or null while How many decides. Kept
  /// while the middle is not a date, though nothing reads it then.
  DateTime? _until;

  late GeneratorPlan _plan;

  /// What the preview draws of [_plan], built with it: a build only reads it.
  late _PreviewContent _preview;

  /// Whether the count being typed is past the limit. The config never holds
  /// it: the field is the only place such a number stands, until it is left.
  bool _countPast = false;

  /// The counters' values as last read, by id.
  final Map<String, int> _counterReads = {};

  /// The language the dates are written in, the app's own.
  String? _locale;

  /// The widest a day can be written in the current language and text scale:
  /// what the Start and Until rows hold their height for.
  String _wideDate = '';
  Object? _wideDateKey;

  late final Map<_TextSlot, _TokenTextController> _texts;
  final Map<_TextSlot, FocusNode> _textFocus = {
    for (final slot in _TextSlot.values) slot: FocusNode(),
  };
  final _NumberField _countField = _NumberField(min: 1);
  final _NumberField _stepField = _NumberField(min: 1);
  final _NumberField _numberStartField = _NumberField(
    min: GeneratorConfig.minNumberStart,
  );
  final CheckKeyboardReveal _reveal = CheckKeyboardReveal();

  bool _moreOpen = false;

  /// Whether Reset has raised its message, whose Undo is this sheet's.
  bool _resetSaid = false;

  /// Held while the day picker is up, so a second tap during its opening
  /// animation cannot stack a second one.
  bool _pickerOpen = false;

  List<_NumberField> get _numberFields => [
    _countField,
    _stepField,
    _numberStartField,
  ];

  @override
  void initState() {
    super.initState();
    _config = _fitted(widget.initial, widget.maxLines);
    _today = _dayOf(widget.today);
    _start = _today;
    _texts = {
      for (final slot in _TextSlot.values)
        slot: _TokenTextController(text: _textOf(_config, slot))
          ..addListener(() => _onText(slot)),
    };
    for (final node in _textFocus.values) {
      node.addListener(_onTextFocus);
    }
    _stepField.show(_config.step);
    _countField.show(_config.count);
    _numberStartField.show(_config.numberStart);
    _stepField.controller.addListener(_onStepTyped);
    _countField.controller.addListener(_onCountTyped);
    _numberStartField.controller.addListener(_onNumberStartTyped);
    for (final field in _numberFields) {
      field.focus.addListener(_onNumberFocus);
    }
    widget.onChanged(_draft);
    for (final id in {
      for (var i = 0; i < GeneratorConfig.maxCounters; i++)
        _boundCounter(i)?.id,
    }.nonNulls) {
      unawaited(_readCounter(id));
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final locale = GeneratorSheet.seriesLocaleOf(context);
    if (locale != _locale) {
      _locale = locale;
      _replan();
    }
    final dateKey = (
      locale,
      MediaQuery.textScalerOf(context),
      MediaQuery.boldTextOf(context),
    );
    if (dateKey != _wideDateKey) {
      _wideDateKey = dateKey;
      _wideDate = _widestDate();
    }
    GlobalKey? number;
    for (final field in _numberFields) {
      if (field.focus.hasFocus) number = field.row;
    }
    _reveal.insetChanged(context, number);
    if (_focusedText case final slot?) _revealCaret(slot, fromBelow: true);
  }

  @override
  void dispose() {
    for (final controller in _texts.values) {
      controller.dispose();
    }
    for (final node in _textFocus.values) {
      node.dispose();
    }
    for (final field in _numberFields) {
      field.dispose();
    }
    _reveal.dispose();
    // The messenger cannot be looked up any more, and the bar is the
    // overlay's: a sheet popped from outside leaves no dead Undo behind.
    if (_resetSaid) OverlaySnackbar.hide();
    super.dispose();
  }

  // --- The draft -----------------------------------------------------------

  /// [config] brought under [maxLines]: a value's copies first, then the
  /// values. On opening, because the limit may have been lowered in the
  /// settings since; after every change, because the count How many does not
  /// show — behind a pinned Until — is held to it as well.
  static GeneratorConfig _fitted(GeneratorConfig config, int maxLines) {
    final each = math.min(config.repeatEach, maxLines);
    if (each == config.repeatEach && config.count <= maxLines ~/ each) {
      return config;
    }
    return config.copyWith(
      repeatEach: each,
      count: math.min(config.count, maxLines ~/ each),
    );
  }

  static DateTime _dayOf(DateTime moment) =>
      DateTime(moment.year, moment.month, moment.day);

  /// [_config] as it is kept and inserted: a config without a weekday names
  /// no series, so an emptied set goes back to all seven.
  GeneratorConfig get _draft => _config.weekdays.isEmpty
      ? _config.copyWith(weekdays: GeneratorConfig.everyWeekday)
      : _config;

  bool get _isDate => _config.middle == GeneratorMiddle.date;

  /// The pinned end while the series reads it.
  DateTime? get _activeUntil => _isDate ? _until : null;

  GeneratorRequest get _request =>
      GeneratorRequest(config: _draft, start: _start, until: _activeUntil);

  void _replan() {
    _plan = GeneratorPlan.of(
      GeneratorRequest(config: _config, start: _start, until: _activeUntil),
      maxLines: widget.maxLines,
      appDateFormat: widget.appDateFormat,
      locale: _locale,
    );
    _preview = _PreviewContent.of(
      _plan,
      separator: _config.separator,
      counterValues: _plan.simulateCounters({
        for (final counter in widget.counters)
          if (_counterReads[counter.id] case final value?)
            counter.id: (value: value, step: counter.step),
      }),
    );
  }

  /// The one way the draft changes. Unless [typing] in a number's own field,
  /// a half-typed number is settled with it: an action reached without a
  /// touch — a screen reader's — takes no focus, and would leave the field
  /// blank beside a number that moved.
  void _update(VoidCallback change, {bool typing = false}) {
    setState(() {
      change();
      _config = _fitted(_config, widget.maxLines);
      _countPast =
          typing && _countField.focus.hasFocus && _isPast(_countField.typed);
      _replan();
    });
    // A field that is switched off with the focus in it hands that to the
    // text typed in before it, and the keyboard comes back up.
    if (_stepField.focus.hasFocus && _config.middle == GeneratorMiddle.none ||
        _numberStartField.focus.hasFocus &&
            _config.middle != GeneratorMiddle.number) {
      _blur();
    }
    _showNumbers(force: !typing);
    widget.onChanged(_draft);
  }

  void _blur() => FocusManager.instance.primaryFocus?.unfocus();

  // --- The texts -----------------------------------------------------------

  static String _textOf(GeneratorConfig config, _TextSlot slot) =>
      switch (slot) {
        _TextSlot.before => config.beforeText,
        _TextSlot.after => config.afterText,
        _TextSlot.beforeSeries => config.beforeSeriesText,
        _TextSlot.afterSeries => config.afterSeriesText,
      };

  /// The text field being typed in, null when none is.
  ///
  /// Asked of the sheet's focus scope rather than of the field: with a
  /// hardware keyboard the bar's heading menu takes the focus for as long as
  /// it is open, and its pick needs the bar, and the field, still there.
  _TextSlot? get _focusedText {
    for (final MapEntry(:key, :value) in _textFocus.entries) {
      if (value.enclosingScope?.focusedChild == value) return key;
    }
    return null;
  }

  void _onText(_TextSlot slot) {
    final text = _texts[slot]!.text;
    // The controller also speaks when only the caret moves.
    if (text == _textOf(_config, slot)) return;
    _update(
      () => _config = switch (slot) {
        _TextSlot.before => _config.copyWith(beforeText: text),
        _TextSlot.after => _config.copyWith(afterText: text),
        _TextSlot.beforeSeries => _config.copyWith(beforeSeriesText: text),
        _TextSlot.afterSeries => _config.copyWith(afterSeriesText: text),
      },
    );
  }

  /// The dock comes and goes with the focus; the field that takes it brings
  /// its own caret into view.
  void _onTextFocus() {
    if (mounted) setState(() {});
  }

  /// Brings the line typed in on the field [slot] clear of what stands over
  /// the form, by the field's own scroll padding. A field does so itself as
  /// it is typed in, but not for what its controller is handed, nor when the
  /// dock grows under a falling keyboard. That one asks [fromBelow]: only a
  /// line that ran under the view's foot comes back, so a form scrolled on
  /// past the field stays where it is as the keyboard closes.
  void _revealCaret(_TextSlot slot, {bool fromBelow = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final caret = _texts[slot]!.selection.extent;
      final field = _textFocus[slot]!.context
          ?.findAncestorStateOfType<EditableTextState>();
      if (field == null || caret.offset < 0) return;
      if (!fromBelow) field.bringIntoView(caret);
      final RenderEditable editable = field.renderEditable;
      final line = field.widget.scrollPadding.inflateRect(
        editable.getLocalRectForCaret(caret),
      );
      if (fromBelow) {
        final view = RenderAbstractViewport.of(editable);
        final foot = MatrixUtils.transformRect(
          editable.getTransformTo(view),
          line,
        ).bottom;
        if (foot <= view.paintBounds.bottom) return;
      }
      editable.showOnScreen(rect: line);
    });
  }

  /// A tap on the markdown bar, for the field [slot]: what the shortcut
  /// editor's bar writes into its own two. A `{c1}` in a shortcut arrives as
  /// typed, and is then this sheet's token.
  void _applyShortcut(_TextSlot slot, CustomMarkdownShortcut shortcut) {
    final controller = _texts[slot]!;
    controller.value = TextFieldShortcut.apply(
      controller.value,
      shortcut,
      now: DateTime.now(),
    );
    _textFocus[slot]!.requestFocus();
    _revealCaret(slot);
  }

  /// A chip's tap: [text] over the selection of the field [slot], the caret
  /// behind it.
  void _insertText(_TextSlot slot, String text) {
    final controller = _texts[slot]!;
    final TextEditingValue(text: before, :selection) = controller.value;
    final at = selection.isValid
        ? selection
        : TextSelection.collapsed(offset: before.length);
    controller.value = TextEditingValue(
      text: before.replaceRange(at.start, at.end, text),
      selection: TextSelection.collapsed(offset: at.start + text.length),
    );
    _revealCaret(slot);
  }

  // --- The numbers ---------------------------------------------------------

  /// The most values the limit leaves room for.
  int get _maxCount => widget.maxLines ~/ _config.repeatEach;

  /// What How many reads: the count, or how many values the pinned end
  /// gives.
  int get _shownCount =>
      _activeUntil == null ? _config.count : _plan.valueCount;

  bool _isPast(int? count) => count != null && count > _maxCount;

  void _showNumbers({bool force = false}) {
    _countField.show(_shownCount, force: force);
    _stepField.show(_config.step, force: force);
    _numberStartField.show(_config.numberStart, force: force);
  }

  /// Settles a half-typed number for an action that changes no draft.
  void _commitNumbers() {
    if (_countPast) setState(() => _countPast = false);
    _showNumbers(force: true);
  }

  void _onNumberFocus() {
    if (!mounted) return;
    for (final field in _numberFields) {
      if (field.focus.hasFocus) _reveal.afterFrame(context, field.row);
    }
    if (_countPast && !_countField.focus.hasFocus) {
      setState(() => _countPast = false);
    }
    _showNumbers();
  }

  /// The controller also speaks when only the caret moves, so what is
  /// already known is passed over: it would unpin Until.
  void _onCountTyped() {
    final typed = _countField.typed;
    if (typed == null) {
      if (_countPast) setState(() => _countPast = false);
      return;
    }
    if (_isPast(typed) ? _countPast : !_countPast && typed == _shownCount) {
      return;
    }
    _setCount(typed, typing: true);
  }

  /// Any count the user gives ends a pinned Until: the last word wins.
  void _setCount(int count, {bool typing = false}) => _update(() {
    _config = _config.copyWith(count: count);
    _until = null;
  }, typing: typing);

  void _onStepTyped() {
    final typed = _stepField.typed;
    if (typed == null || typed == _config.step) return;
    _setStep(typed, typing: true);
  }

  void _setStep(int step, {bool typing = false}) =>
      _update(() => _config = _config.copyWith(step: step), typing: typing);

  void _onNumberStartTyped() {
    final typed = _numberStartField.typed;
    if (typed == null || typed == _config.numberStart) return;
    _setNumberStart(typed, typing: true);
  }

  void _setNumberStart(int number, {bool typing = false}) => _update(
    () => _config = _config.copyWith(numberStart: number),
    typing: typing,
  );

  void _setEach(int each) =>
      _update(() => _config = _config.copyWith(repeatEach: each));

  // --- The days ------------------------------------------------------------

  /// The phone's drop of the focus is the row's ([FormPickerRow.onOpen]): with
  /// it the picker's return hands none back to a field, whose keyboard would
  /// scroll the sheet to it.
  Future<DateTime?> _pickDay(
    BuildContext anchor, {
    required DateTime initial,
    DateTime? first,
    DateTime? last,
  }) async {
    if (_pickerOpen) return null;
    _pickerOpen = true;
    try {
      final firstDate = first ?? CalendarBounds.earliest;
      final lastDate = last ?? CalendarBounds.latest;
      final picked = await CalendarDatePickerSheet.pickSingle(
        context,
        anchor: anchor,
        initialDate: initial.isBefore(firstDate)
            ? firstDate
            : initial.isAfter(lastDate)
            ? lastDate
            : initial,
        firstDate: firstDate,
        lastDate: lastDate,
        appearance: widget.appearance,
      );
      return picked == null || !mounted ? null : _dayOf(picked);
    } finally {
      _pickerOpen = false;
    }
  }

  static DateTime _utc(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day);

  Future<void> _pickStart(BuildContext anchor) async {
    final picked = await _pickDay(anchor, initial: _utc(_start));
    if (picked == null) return;
    _update(() {
      _start = picked;
      final until = _until;
      if (until == null) return;
      final passed = _config.backwards
          ? picked.isBefore(until)
          : picked.isAfter(until);
      if (passed) _until = null;
    });
  }

  Future<void> _pickUntil(BuildContext anchor) async {
    final start = _utc(_start);
    final picked = await _pickDay(
      anchor,
      initial: _utc(_until ?? _plan.lastDate ?? _start),
      first: _config.backwards ? null : start,
      last: _config.backwards ? start : null,
    );
    if (picked == null) return;
    _update(() => _until = picked);
  }

  void _clearUntil() => _update(() => _until = null);

  void _toggleWeekday(int weekday) {
    final days = Set.of(_config.weekdays);
    if (!days.add(weekday)) days.remove(weekday);
    _update(() => _config = _config.copyWith(weekdays: days));
  }

  /// Every weekday with a two-digit day in every month, ranked as the rows
  /// draw them: characters are no measure of width.
  String _widestDate() {
    final format = DateFormat.yMMMEd(_locale);
    var widest = '';
    var width = 0.0;
    for (var month = DateTime.january; month <= DateTime.december; month++) {
      for (var day = 0; day < DateTime.daysPerWeek; day++) {
        final text = format.format(DateTime(_today.year, month, 20 + day));
        final drawn = FormLabelValue.valueWidth(context, text);
        if (drawn <= width) continue;
        widest = text;
        width = drawn;
      }
    }
    return widest;
  }

  // --- The counters --------------------------------------------------------

  /// The counter `{c1}` ([index] 0) or `{c2}` counts, null while none is
  /// bound — or a deleted one: its binding is kept as it stands, since the
  /// list may only be short of it, and its token stays as typed.
  GeneratorCounterChoice? _boundCounter(int index) {
    if (index >= _config.counters.length) return null;
    final id = _config.counters[index].counterId;
    for (final counter in widget.counters) {
      if (counter.id == id) return counter;
    }
    return null;
  }

  /// Binds [id] at [index], or with null takes the binding away, and with it
  /// one behind it whose counter is gone: the config holds them as a list, and
  /// what moved up would count for `{c1}`. The rows offer None to the first
  /// only while the second shows none.
  ///
  /// A counter picked over one that is gone starts from Increment, which is
  /// what the row beside it reads: the old operation was never shown.
  void _bindCounter(int index, String? id) {
    final bound = _boundCounter(index);
    if (bound?.id == id) return;
    final counters = List.of(_config.counters);
    if (id == null) {
      counters.removeRange(index, counters.length);
    } else if (index == counters.length) {
      counters.add(CounterBinding(counterId: id));
    } else {
      counters[index] = bound == null
          ? CounterBinding(counterId: id)
          : counters[index].copyWith(counterId: id);
    }
    _update(() => _config = _config.copyWith(counters: counters));
    if (id != null) unawaited(_readCounter(id));
  }

  void _setCounterOp(int index, CounterOp op) {
    final counters = List.of(_config.counters);
    counters[index] = counters[index].copyWith(op: op);
    _update(() => _config = _config.copyWith(counters: counters));
  }

  Future<void> _readCounter(String id) async {
    final int? value;
    try {
      value = await widget.readCounter(id);
    } catch (e, st) {
      debugPrint('[GeneratorSheet] Counter $id not read: $e\n$st');
      return;
    }
    if (!mounted || value == null) return;
    setState(() {
      _counterReads[id] = value!;
      _replan();
    });
  }

  // --- More options -------------------------------------------------------

  void _toggleMore() {
    if (_moreOpen &&
        (_focusedText == _TextSlot.beforeSeries ||
            _focusedText == _TextSlot.afterSeries)) {
      _blur();
    }
    _commitNumbers();
    setState(() => _moreOpen = !_moreOpen);
  }

  // --- Reset ---------------------------------------------------------------

  GeneratorConfig get _fresh => _fitted(GeneratorConfig.fresh, widget.maxLines);

  bool get _canReset => _config != _fresh || _start != _today || _until != null;

  void _restore(GeneratorConfig config, DateTime start, DateTime? until) {
    _update(() {
      _config = config;
      _start = start;
      _until = until;
    });
    for (final MapEntry(key: slot, value: controller) in _texts.entries) {
      controller.text = _textOf(config, slot);
    }
  }

  void _reset() {
    _blur();
    final l10n = AppLocalizations.of(context)!;
    final (config, start, until) = (_config, _start, _until);
    _restore(_fresh, _today, null);
    _resetSaid = true;
    CustomSnackbar.showWithAction(
      context,
      message: l10n.generatorResetDone,
      actionLabel: l10n.undo,
      actionIdentifier: SemanticsIds.snackbarUndo,
      overSheet: true,
      onAction: () {
        _resetSaid = false;
        if (mounted) _restore(config, start, until);
      },
    );
  }
}
