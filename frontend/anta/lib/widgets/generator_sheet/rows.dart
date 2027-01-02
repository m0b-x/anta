part of '../generator_sheet.dart';

/// The form's rows (`docs/bar-generator-roadmap.md` §3.6). What the chosen
/// middle does not read is switched off in its place, and a row whose words
/// change with it stands in a slot sized for all of them, so no choice moves
/// what is under it.
mixin _GeneratorRows on _GeneratorDraft {
  static const String _ordinalToken = '{n}';
  static const String _copyToken = '{k}';

  /// The widest the typed numbers get.
  static const String _widestNumber = '0000';
  static const String _widestNumberStart = '000000';

  /// What a row that has nothing to read shows.
  static const String _nothing = '–';

  static String _counterToken(int index) => '{c${index + 1}}';

  /// The form; [covered] is how much of the scroll view's foot the keyboard
  /// stands on, where no dock ends the view above it.
  List<Widget> _buildForm(AppLocalizations l10n, {required double covered}) => [
    _buildLine(l10n, covered: covered),
    _buildSeries(l10n),
    FormRowGroup(
      trailingGap: _moreOpen,
      children: [
        FormActionRow(
          glyph: Icons.restart_alt_rounded,
          label: l10n.reset,
          identifier: SemanticsIds.generatorReset,
          onTap: _canReset ? _reset : null,
        ),
        FormActionRow.disclosure(
          glyph: _moreOpen
              ? Icons.expand_less_rounded
              : Icons.expand_more_rounded,
          label: _moreLabel(l10n),
          labelIndent: FormMetrics.dividerIndentGlyph,
          expanded: _moreOpen,
          identifier: SemanticsIds.generatorMoreOptions,
          onTap: _toggleMore,
        ),
      ],
    ),
    if (_moreOpen) ...[
      FormSectionLabel(text: l10n.generatorStep),
      _buildStepOptions(l10n),
      FormSectionLabel(text: l10n.generatorTextSection),
      _buildTextOptions(l10n, covered: covered),
      FormSectionLabel(text: l10n.counters),
      _buildCounters(l10n),
    ],
  ];

  // --- The line ------------------------------------------------------------

  Widget _buildLine(AppLocalizations l10n, {required double covered}) =>
      FormRowGroup(
        children: [
          _buildText(
            _TextSlot.before,
            glyph: Icons.align_horizontal_left_rounded,
            hint: l10n.generatorBefore,
            identifier: SemanticsIds.generatorBefore,
            covered: covered,
          ),
          FormIndentedRow(
            dividerIndent: FormMetrics.dividerIndentPlain,
            // The fields' own tap region: the switch keeps the keyboard up.
            child: TextFieldTapRegion(
              child: FormChipRow(
                indented: false,
                chips: [
                  for (final middle in GeneratorMiddle.values)
                    FormChip(
                      label: switch (middle) {
                        GeneratorMiddle.date => l10n.generatorMiddleDate,
                        GeneratorMiddle.number => l10n.generatorMiddleNumber,
                        GeneratorMiddle.none => l10n.generatorMiddleNone,
                      },
                      selected: _config.middle == middle,
                      identifier: SemanticsIds.generatorMiddle(middle.name),
                      onTap: () => _update(
                        () => _config = _config.copyWith(middle: middle),
                      ),
                    ),
                ],
              ),
            ),
          ),
          _buildText(
            _TextSlot.after,
            glyph: Icons.align_horizontal_right_rounded,
            hint: l10n.generatorAfter,
            identifier: SemanticsIds.generatorAfter,
            covered: covered,
          ),
        ],
      );

  /// One of the four text fields. Enter writes a line break, so the keyboard
  /// has no way on to the next one.
  Widget _buildText(
    _TextSlot slot, {
    required IconData glyph,
    required String hint,
    required String identifier,
    required double covered,
  }) {
    final controller = _texts[slot]!
      ..liveTokens = {
        if (slot.onLine) ...[_ordinalToken, _copyToken],
        for (var i = 0; i < GeneratorConfig.maxCounters; i++)
          if (_boundCounter(i) != null) _counterToken(i),
      };
    return FormEntryRow(
      glyph: glyph,
      controller: controller,
      focusNode: _textFocus[slot],
      hint: hint,
      identifier: identifier,
      autocorrect: false,
      maxLines: FormMetrics.generatorTextMaxLines,
      keyboardType: TextInputType.multiline,
      textInputAction: TextInputAction.newline,
      scrollPadding:
          FormMetrics.fieldScrollPadding + EdgeInsets.only(bottom: covered),
    );
  }

  // --- The series ----------------------------------------------------------

  Widget _buildSeries(AppLocalizations l10n) {
    final each = _config.repeatEach;
    // An empty series still has a value to come.
    final values = math.max(1, _shownCount);
    return FormRowGroup(
      children: [
        _buildStart(l10n),
        _buildStep(l10n),
        _buildTypedStepper(
          l10n,
          _countField,
          label: l10n.generatorCount,
          identifier: SemanticsIds.generatorCount,
          widestValue: _widestNumber,
          onDecrement: _shownCount > 1
              ? () => _setCount(_shownCount - 1)
              : null,
          onIncrement: _shownCount < _maxCount
              ? () => _setCount(_shownCount + 1)
              : null,
        ),
        _buildUntil(l10n),
        FormIndentedRow(
          dividerIndent: FormMetrics.dividerIndentPlain,
          child: FormStepperRow(
            label: l10n.generatorEach,
            value: l10n.generatorEachTimes(each),
            widestValue: l10n.generatorEachTimes(widget.maxLines),
            valueInLabelNode: true,
            fieldIdentifier: SemanticsIds.generatorEach,
            decrementTooltip: l10n.generatorLess(l10n.generatorEach),
            incrementTooltip: l10n.generatorMore(l10n.generatorEach),
            decrementIdentifier: SemanticsIds.generatorLess(
              SemanticsIds.generatorEach,
            ),
            incrementIdentifier: SemanticsIds.generatorMore(
              SemanticsIds.generatorEach,
            ),
            onDecrement: each > 1 ? () => _setEach(each - 1) : null,
            onIncrement: values * (each + 1) <= widget.maxLines
                ? () => _setEach(each + 1)
                : null,
          ),
        ),
      ],
    );
  }

  /// A stepper whose value can be typed; [live] false is the copy that only
  /// sizes a slot, with no field and no ids of its own.
  Widget _buildTypedStepper(
    AppLocalizations l10n,
    _NumberField field, {
    required String label,
    required String identifier,
    required String widestValue,
    String? widestLabel,
    bool live = true,
    bool enabled = true,
    VoidCallback? onDecrement,
    VoidCallback? onIncrement,
  }) => FormStepperRow(
    key: live ? field.row : null,
    label: label,
    value: widestValue,
    widestValue: widestValue,
    widestLabel: widestLabel,
    controller: live ? field.controller : null,
    focusNode: live ? field.focus : null,
    maxDigits: widestValue.length,
    enabled: enabled,
    fieldIdentifier: live ? identifier : null,
    decrementTooltip: l10n.generatorLess(label),
    incrementTooltip: l10n.generatorMore(label),
    decrementIdentifier: live ? SemanticsIds.generatorLess(identifier) : null,
    incrementIdentifier: live ? SemanticsIds.generatorMore(identifier) : null,
    onDecrement: onDecrement,
    onIncrement: onIncrement,
  );

  String _dayLabel(AppLocalizations l10n, DateTime day) =>
      DateUtils.isSameDay(day, _today)
      ? l10n.today
      : DateFormat.yMMMEd(_locale).format(day);

  /// The first day, or the first number: two rows in one slot as tall as
  /// either.
  Widget _buildStart(AppLocalizations l10n) {
    final number = _config.numberStart;
    Widget day({required bool live}) => FormPickerRow(
      label: l10n.generatorStart,
      value: _dayLabel(l10n, _start),
      valueTemplates: [l10n.today, _wideDate],
      dividerIndent: FormMetrics.dividerIndentPlain,
      identifier: live ? SemanticsIds.generatorStart : null,
      enabled: _isDate,
      onOpen: _pickStart,
    );
    Widget count({required bool live}) => _buildTypedStepper(
      l10n,
      _numberStartField,
      label: l10n.generatorStart,
      identifier: SemanticsIds.generatorNumberStart,
      widestValue: _widestNumberStart,
      live: live,
      onDecrement: number > GeneratorConfig.minNumberStart
          ? () => _setNumberStart(number - 1)
          : null,
      onIncrement: number < GeneratorConfig.maxNumberStart
          ? () => _setNumberStart(number + 1)
          : null,
    );
    return FormIndentedRow(
      dividerIndent: FormMetrics.dividerIndentPlain,
      child: FormCaptionSlot(
        alignment: AlignmentDirectional.centerStart,
        candidates: [day(live: false), count(live: false)],
        child: _config.middle == GeneratorMiddle.number
            ? count(live: true)
            : day(live: true),
      ),
    );
  }

  Widget _buildStep(AppLocalizations l10n) {
    final labels = [
      l10n.generatorStep,
      for (final unit in GeneratorUnit.values) _stepLabel(l10n, unit),
    ];
    final step = _config.step;
    final enabled = _config.middle != GeneratorMiddle.none;
    Widget row(String label, {required bool live}) => _buildTypedStepper(
      l10n,
      _stepField,
      label: label,
      identifier: SemanticsIds.generatorStep,
      widestValue: _widestNumber,
      // Without it the row changed height as the middle did: the words of
      // the unit decide where the stepper stands.
      widestLabel: labels.join(' '),
      live: live,
      enabled: enabled,
      onDecrement: step > 1 ? () => _setStep(step - 1) : null,
      onIncrement: step < GeneratorConfig.maxStep
          ? () => _setStep(step + 1)
          : null,
    );
    return FormIndentedRow(
      dividerIndent: FormMetrics.dividerIndentPlain,
      child: FormCaptionSlot(
        alignment: AlignmentDirectional.centerStart,
        candidates: [for (final label in labels) row(label, live: false)],
        child: row(
          _isDate ? _stepLabel(l10n, _config.unit) : l10n.generatorStep,
          live: true,
        ),
      ),
    );
  }

  static String _stepLabel(AppLocalizations l10n, GeneratorUnit unit) =>
      switch (unit) {
        GeneratorUnit.days => l10n.generatorStepDays,
        GeneratorUnit.weeks => l10n.generatorStepWeeks,
        GeneratorUnit.months => l10n.generatorStepMonths,
        GeneratorUnit.years => l10n.generatorStepYears,
      };

  /// The pinned end, or where the count ends the series.
  Widget _buildUntil(AppLocalizations l10n) {
    final pinned = _activeUntil;
    final day = pinned ?? _plan.lastDate;
    return FormPickerRow(
      label: l10n.generatorUntil,
      value: day == null ? _nothing : _dayLabel(l10n, day),
      valueTemplates: [l10n.today, _wideDate],
      dividerIndent: FormMetrics.dividerIndentPlain,
      identifier: SemanticsIds.generatorUntil,
      enabled: _isDate,
      onOpen: _pickUntil,
      trailingButton: pinned == null
          ? null
          : FormTrailingButton(
              icon: Icons.close_rounded,
              tooltip: l10n.generatorUntilClear,
              identifier: SemanticsIds.generatorUntilClear,
              onPressed: _clearUntil,
            ),
    );
  }

  // --- More options --------------------------------------------------------

  /// How many of the settings under More options differ from a fresh sheet.
  int get _changedOptions {
    const fresh = GeneratorConfig.fresh;
    var changed = 0;
    for (final differs in [
      _config.unit != fresh.unit,
      _config.backwards != fresh.backwards,
      !setEquals(_config.weekdays, fresh.weekdays),
      _config.dateFormat != fresh.dateFormat,
      _config.separator != fresh.separator,
      _config.beforeSeriesText != fresh.beforeSeriesText,
      _config.afterSeriesText != fresh.afterSeriesText,
      for (var i = 0; i < GeneratorConfig.maxCounters; i++)
        if (_boundCounter(i) != null) ...[
          true,
          _config.counters[i].op != CounterOp.increment,
        ],
    ]) {
      if (differs) changed++;
    }
    return changed;
  }

  String _moreLabel(AppLocalizations l10n) {
    if (_moreOpen) return l10n.generatorFewerOptions;
    final changed = _changedOptions;
    return changed == 0
        ? l10n.generatorMoreOptions
        : l10n.generatorMoreOptionsChanged(changed);
  }

  Widget _buildStepOptions(AppLocalizations l10n) {
    final units = {
      GeneratorUnit.days: l10n.generatorUnitDays,
      GeneratorUnit.weeks: l10n.generatorUnitWeeks,
      GeneratorUnit.months: l10n.generatorUnitMonths,
      GeneratorUnit.years: l10n.generatorUnitYears,
    };
    return FormRowGroup(
      children: [
        FormMenuRow<GeneratorUnit>(
          glyph: Icons.date_range_rounded,
          label: l10n.generatorUnit,
          value: units[_config.unit]!,
          valueTemplates: units.values.toList(),
          selected: _config.unit,
          menuWidth: FormMetrics.menuWidth,
          identifier: SemanticsIds.generatorUnit,
          items: [
            for (final MapEntry(:key, :value) in units.entries)
              FormMenuItem(
                value: key,
                label: value,
                identifier: SemanticsIds.generatorUnitItem(key.name),
              ),
          ],
          onSelected: _isDate
              ? (unit) => _update(() => _config = _config.copyWith(unit: unit))
              : null,
        ),
        FormSwitchRow(
          glyph: Icons.history_rounded,
          label: l10n.generatorBackwards,
          value: _config.backwards,
          identifier: SemanticsIds.generatorBackwards,
          onChanged: _config.middle == GeneratorMiddle.none
              ? null
              : (backwards) => _update(() {
                  _config = _config.copyWith(backwards: backwards);
                  // The end now lies on the wrong side of the start.
                  _until = null;
                }),
        ),
        _buildWeekdays(l10n),
      ],
    );
  }

  Widget _buildWeekdays(AppLocalizations l10n) {
    final enabled = _isDate && _config.unit == GeneratorUnit.days;
    final days = _config.weekdays;
    FormCaption caption(String text, {bool error = false}) => FormCaption(
      text: text,
      error: error,
      padding: FormMetrics.weekdayCaptionPadding,
    );
    return FormWeekdayRow(
      weekdays: days,
      localeName: l10n.localeName,
      enabled: enabled,
      identifierOf: SemanticsIds.generatorWeekday,
      onToggle: _toggleWeekday,
      caption: FormCaptionSlot(
        candidates: [
          caption(l10n.generatorEveryDay),
          caption(l10n.generatorWeekdaysOff),
          caption(l10n.weeklyDaysHint),
          caption(
            RecurrenceFormatter.formatWeekdays(
              GeneratorConfig.everyWeekday,
              l10n.localeName,
            ),
          ),
        ],
        child: !enabled
            ? caption(l10n.generatorWeekdaysOff)
            : days.isEmpty
            ? caption(l10n.weeklyDaysHint, error: true)
            : days.length == DateTime.daysPerWeek
            ? caption(l10n.generatorEveryDay)
            : caption(
                RecurrenceFormatter.formatWeekdays(days, l10n.localeName),
              ),
      ),
    );
  }

  Widget _buildTextOptions(AppLocalizations l10n, {required double covered}) {
    final appFormat = widget.appDateFormat;
    final format = _config.dateFormat ?? appFormat;
    // The bar's own format can be one the list does not offer.
    final formats = {
      ...MarkdownConstants.dateFormatChoices,
      appFormat,
      format,
    }.toList();
    String sample(String pattern) =>
        DateFormat(pattern, _locale).format(_start);
    final samples = [for (final pattern in formats) sample(pattern)];
    final separators = [
      ('\n', 'new-line', l10n.newLine),
      ('\n\n', 'blank-line', l10n.blankLine),
      ('', 'none', l10n.noSeparator),
      (' ', 'space', l10n.space),
      ('\u00A0', 'nbsp', l10n.nbspSpace),
      (', ', 'comma', l10n.comma),
      (' | ', 'pipe', l10n.pipe),
    ];
    return FormRowGroup(
      children: [
        FormMenuRow<String>(
          glyph: Icons.text_format_rounded,
          label: l10n.generatorDateFormat,
          value: sample(format),
          valueTemplates: samples,
          selected: format,
          menuWidth: FormMetrics.menuWidth,
          identifier: SemanticsIds.generatorFormat,
          items: [
            for (final (i, pattern) in formats.indexed)
              FormMenuItem(
                value: pattern,
                label: samples[i],
                identifier: SemanticsIds.generatorFormatItem(i),
              ),
          ],
          // The app's own is stored as none, so it keeps following the bar's
          // date button.
          onSelected: _isDate
              ? (pattern) => _update(
                  () => _config = _config.copyWith(
                    dateFormat: pattern,
                    clearDateFormat: pattern == appFormat,
                  ),
                )
              : null,
        ),
        FormMenuRow<String>(
          glyph: Icons.wrap_text_rounded,
          label: l10n.separator,
          value: [
            for (final (separator, _, label) in separators)
              if (separator == _config.separator) label,
            _config.separator,
          ].first,
          valueTemplates: [for (final (_, _, label) in separators) label],
          selected: _config.separator,
          menuWidth: FormMetrics.menuWidth,
          identifier: SemanticsIds.generatorSeparator,
          items: [
            for (final (separator, name, label) in separators)
              FormMenuItem(
                value: separator,
                label: label,
                identifier: SemanticsIds.generatorSeparatorItem(name),
              ),
          ],
          onSelected: (separator) =>
              _update(() => _config = _config.copyWith(separator: separator)),
        ),
        _buildText(
          _TextSlot.beforeSeries,
          glyph: Icons.vertical_align_top_rounded,
          hint: l10n.generatorBeforeSeries,
          identifier: SemanticsIds.generatorBeforeSeries,
          covered: covered,
        ),
        _buildText(
          _TextSlot.afterSeries,
          glyph: Icons.vertical_align_bottom_rounded,
          hint: l10n.generatorAfterSeries,
          identifier: SemanticsIds.generatorAfterSeries,
          covered: covered,
        ),
      ],
    );
  }

  Widget _buildCounters(AppLocalizations l10n) => FormRowGroup(
    trailingGap: false,
    children: [
      for (var i = 0; i < GeneratorConfig.maxCounters; i++) ...[
        _buildCounter(l10n, i),
        _buildCounterOp(l10n, i),
      ],
    ],
  );

  /// The second counter waits for the first, and the first cannot be taken
  /// away under a second that counts ([_bindCounter]). A name the user wrote
  /// may wrap: nothing is held open for the longest of them.
  Widget _buildCounter(AppLocalizations l10n, int index) {
    const none = '';
    final bound = _boundCounter(index);
    return FormMenuRow<String>(
      glyph: Icons.exposure_plus_1_rounded,
      label: l10n.generatorCounter(_counterToken(index)),
      value: bound?.name ?? l10n.generatorCounterNone,
      selected: bound?.id ?? none,
      menuWidth: FormMetrics.menuWidth,
      identifier: SemanticsIds.generatorCounter(index + 1),
      items: [
        FormMenuItem(
          value: none,
          label: l10n.generatorCounterNone,
          enabled: _boundCounter(index + 1) == null,
        ),
        for (final counter in widget.counters)
          FormMenuItem(value: counter.id, label: counter.name),
      ],
      onSelected: widget.counters.isEmpty || index > _config.counters.length
          ? null
          : (id) => _bindCounter(index, id == none ? null : id),
    );
  }

  Widget _buildCounterOp(AppLocalizations l10n, int index) {
    final ops = {
      CounterOp.increment: l10n.counterOpIncrement,
      CounterOp.keep: l10n.counterOpKeep,
      CounterOp.decrement: l10n.counterOpDecrement,
    };
    final bound = _boundCounter(index) != null;
    final op = bound ? _config.counters[index].op : CounterOp.increment;
    return FormMenuRow<CounterOp>(
      glyph: Icons.swap_vert_rounded,
      label: l10n.generatorOperation(_counterToken(index)),
      value: ops[op]!,
      valueTemplates: ops.values.toList(),
      selected: op,
      menuWidth: FormMetrics.menuWidth,
      identifier: SemanticsIds.generatorCounterOp(index + 1),
      items: [
        for (final MapEntry(:key, :value) in ops.entries)
          FormMenuItem(value: key, label: value),
      ],
      onSelected: bound ? (op) => _setCounterOp(index, op) : null,
    );
  }

  // --- Over the keyboard ---------------------------------------------------

  static double get _barHeight =>
      MarkdownBar.rowHeight + 2 * MarkdownBarMetrics.verticalPadding;

  static double _dockHeight(_Dock dock) => !dock.strip && !dock.bar
      ? 0
      : RowMetrics.dividerThickness +
            (dock.strip ? _TokenStrip.height : 0) +
            (dock.bar ? _barHeight : 0);

  /// What stands over the keyboard while [slot] is typed in, with [room] left
  /// for it and the form. The form keeps its least, or in landscape the dock
  /// would stand on the field it serves: the bar goes first, then the strip.
  _Dock _dockFor(_TextSlot? slot, double room) {
    if (slot != null) {
      final least = FormMetrics.generatorPinnedMinBody(
        MediaQuery.textScalerOf(context),
      );
      final strip = _hasLiveChip(slot);
      for (final bar in {widget.barShortcuts.isNotEmpty, false}) {
        final _Dock dock = (strip: strip, bar: bar);
        if (room - _dockHeight(dock) >= least) return dock;
      }
    }
    return (strip: false, bar: false);
  }

  /// A tap region of the text fields' own, so neither a chip nor a shortcut
  /// costs the one typed in its focus.
  Widget _buildDock(AppLocalizations l10n, _TextSlot slot, _Dock dock) {
    final colorScheme = Theme.of(context).colorScheme;
    void nothing() {}
    return TextFieldTapRegion(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Divider(
            height: RowMetrics.dividerThickness,
            thickness: RowMetrics.dividerThickness,
            color: colorScheme.rowDivider,
          ),
          if (dock.strip) _buildStrip(l10n, slot),
          if (dock.bar)
            Semantics(
              identifier: SemanticsIds.generatorBar,
              explicitChildNodes: true,
              // The shortcuts alone: what the utility buttons do is the
              // note's, and here they would stand dead.
              child: MarkdownBar(
                shortcuts: widget.barShortcuts,
                splitEnabled: false,
                utilityConfigs: const [],
                isPreviewMode: false,
                canUndo: false,
                canRedo: false,
                previewFontSize: FormMetrics.labelSize,
                onUndo: nothing,
                onRedo: nothing,
                onDecreaseFontSize: nothing,
                onIncreaseFontSize: nothing,
                onSettings: nothing,
                onShortcutPressed: (shortcut) => _applyShortcut(slot, shortcut),
                showSettings: false,
                showBackground: false,
                fadeGround: colorScheme.pageGround,
                showReorder: false,
              ),
            ),
        ],
      ),
    );
  }

  /// Whether any chip means something in [slot]: the texts around the series
  /// take a counter's token and nothing else.
  bool _hasLiveChip(_TextSlot slot) =>
      slot.onLine ||
      [
        for (var i = 0; i < GeneratorConfig.maxCounters; i++) _boundCounter(i),
      ].nonNulls.isNotEmpty;

  /// The chips for the field [slot]: the line markers for Before, then the
  /// tokens; what means nothing in [slot] is off in its place.
  Widget _buildStrip(AppLocalizations l10n, _TextSlot slot) {
    _StripChip chip(
      String label,
      String text, {
      String? token,
      required String identifier,
      required bool enabled,
    }) => _StripChip(
      label: label,
      token: token,
      identifier: identifier,
      onTap: enabled ? () => _insertText(slot, text) : null,
    );
    return _TokenStrip(
      slot: slot,
      chips: [
        for (final (name, label, text) in const [
          ('task', '- [ ]', '- [ ] '),
          ('bullet', '-', '- '),
          ('number', '$_ordinalToken.', '$_ordinalToken. '),
        ])
          chip(
            label,
            text,
            identifier: SemanticsIds.generatorMarker(name),
            enabled: slot == _TextSlot.before,
          ),
        chip(
          l10n.generatorTokenNumber(_ordinalToken),
          _ordinalToken,
          identifier: SemanticsIds.generatorToken('n'),
          enabled: slot.onLine,
        ),
        chip(
          l10n.generatorTokenCopy(_copyToken),
          _copyToken,
          identifier: SemanticsIds.generatorToken('k'),
          enabled: slot.onLine,
        ),
        for (var i = 0; i < GeneratorConfig.maxCounters; i++)
          chip(
            _boundCounter(i)?.name ??
                l10n.generatorTokenCounter(i + 1, _counterToken(i)),
            _counterToken(i),
            token: _boundCounter(i) == null ? null : _counterToken(i),
            identifier: SemanticsIds.generatorToken('c${i + 1}'),
            enabled: _boundCounter(i) != null,
          ),
      ],
    );
  }
}
