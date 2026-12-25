part of '../generator_sheet.dart';

/// The sheet's draft and everything that changes it. Every change goes
/// through [_update], which plans the series once: the sheet is rebuilt on
/// each keyboard frame, and the plan with it would be.
abstract class _GeneratorDraft extends State<GeneratorSheet> {
  static const int _maxStep = 9999;

  /// The config as edited. Its weekdays may be empty here and nowhere else:
  /// the last day can be turned off on the way to another ([_draft]).
  late GeneratorConfig _config;
  late final DateTime _today;
  late DateTime _start;

  /// The day pinned as the series' end, or null while How many decides. Kept
  /// while the middle is not a date, though nothing reads it then.
  DateTime? _until;

  late GeneratorPlan _plan;
  List<int?> _counterValues = const [];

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
    final locale = Localizations.localeOf(context).toLanguageTag();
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
    GlobalKey? focused;
    for (final field in _numberFields) {
      if (field.focus.hasFocus) focused = field.row;
    }
    _reveal.insetChanged(context, focused);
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
    super.dispose();
  }

  // --- The draft -----------------------------------------------------------

  /// [config] brought under [maxLines], which may have been lowered in the
  /// settings since it was left: a value's copies first, then the values, so
  /// the sheet never opens on a series that is cut or empty.
  static GeneratorConfig _fitted(GeneratorConfig config, int maxLines) {
    final each = math.min(config.repeatEach, maxLines);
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
    _counterValues = _plan.simulateCounters({
      for (final counter in widget.counters)
        if (_counterReads[counter.id] case final value?)
          counter.id: (value: value, step: counter.step),
    });
  }

  void _update(VoidCallback change) {
    setState(() {
      change();
      _replan();
    });
    _showNumbers();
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
  _TextSlot? get _focusedText {
    for (final MapEntry(:key, :value) in _textFocus.entries) {
      if (value.hasFocus) return key;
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

  /// The strip comes and goes with the focus.
  void _onTextFocus() {
    if (mounted) setState(() {});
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
  }

  // --- The numbers ---------------------------------------------------------

  /// The most values the limit leaves room for.
  int get _maxCount => widget.maxLines ~/ _config.repeatEach;

  /// What How many reads: the count, or how many values the pinned end
  /// gives.
  int get _shownCount =>
      _activeUntil == null ? _config.count : _plan.valueCount;

  void _showNumbers() {
    _countField.show(_shownCount);
    _stepField.show(_config.step);
    _numberStartField.show(_config.numberStart);
  }

  void _onNumberFocus() {
    if (!mounted) return;
    for (final field in _numberFields) {
      if (field.focus.hasFocus) _reveal.afterFrame(context, field.row);
    }
    // A count typed past the limit is only cut in the preview until the
    // field is left.
    if (!_countField.focus.hasFocus && _config.count > _maxCount) {
      _update(() => _config = _config.copyWith(count: _maxCount));
    } else {
      _showNumbers();
    }
  }

  void _onCountTyped() {
    final typed = _countField.typed;
    if (typed == null || typed == _shownCount) return;
    _setCount(typed);
  }

  /// Any count the user gives ends a pinned Until: the last word wins.
  void _setCount(int count) => _update(() {
    _config = _config.copyWith(count: math.max(1, count));
    _until = null;
  });

  void _onStepTyped() {
    final typed = _stepField.typed;
    if (typed == null || typed == _config.step) return;
    _setStep(typed);
  }

  void _setStep(int step) =>
      _update(() => _config = _config.copyWith(step: step.clamp(1, _maxStep)));

  void _onNumberStartTyped() {
    final typed = _numberStartField.typed;
    if (typed == null || typed == _config.numberStart) return;
    _setNumberStart(typed);
  }

  void _setNumberStart(int number) =>
      _update(() => _config = _config.copyWith(numberStart: number));

  void _setEach(int each) => _update(
    () =>
        _config = _config.copyWith(repeatEach: each.clamp(1, widget.maxLines)),
  );

  // --- The days ------------------------------------------------------------

  Future<DateTime?> _pickDay({
    required DateTime initial,
    DateTime? first,
    DateTime? last,
  }) async {
    if (_pickerOpen) return null;
    _pickerOpen = true;
    // Or the picker's return would hand focus back to a field, and the
    // keyboard would scroll the sheet to it.
    _blur();
    try {
      final firstDate = first ?? CalendarBounds.earliest;
      final lastDate = last ?? CalendarBounds.latest;
      final picked = await CalendarDatePickerSheet.pickSingle(
        context,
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

  Future<void> _pickStart() async {
    final picked = await _pickDay(initial: _utc(_start));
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

  Future<void> _pickUntil() async {
    final start = _utc(_start);
    final picked = await _pickDay(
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

  /// Binds [id] at [index], or with null takes the binding away. The rows
  /// offer that for the last binding only: the config holds them as a list,
  /// and one taken from its front would hand `{c1}` the counter of `{c2}`.
  void _bindCounter(int index, String? id) {
    if (id != null && _boundCounter(index)?.id == id) return;
    final counters = List.of(_config.counters);
    if (id == null) {
      if (index < counters.length) counters.removeAt(index);
    } else if (index < counters.length) {
      counters[index] = counters[index].copyWith(counterId: id);
    } else {
      counters.add(CounterBinding(counterId: id));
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
        if (mounted) _restore(config, start, until);
      },
    );
  }
}
