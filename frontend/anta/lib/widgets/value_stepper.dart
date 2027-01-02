import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/counter_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../services/page_seat.dart';
import '../services/unsaved_work_registry.dart';
import 'automation_id.dart';

/// −, a counter's value and +, on the Mac: the value is typed where it stands,
/// in place of the phone's dialog (K3 of `docs/macos-counters-charts.md`).
///
/// No part of it is a stop of Tab: the row it stands in has the keys, and has
/// the value typed by [asked].
class ValueStepper extends StatefulWidget {
  const ValueStepper({
    super.key,
    required this.id,
    this.asked,
    required this.name,
    required this.value,
    required this.step,
    required this.onStep,
    required this.onSet,
    this.onLeft,
  });

  /// Tells this one's `SemanticsIds` from those of the other rows.
  final String id;

  /// Opens the value to be typed as it takes this one's [id], for what asks by
  /// a key or by a menu of the row.
  final ValueListenable<String?>? asked;

  /// Whose value it is, for a screen reader.
  final String name;

  /// Null while it is not read: nothing is shown in its place, and nothing here
  /// counts from it or sets another over it.
  final int? value;

  /// What a press of − or + changes the value by.
  final int step;

  /// Counts a step up by 1, or down by -1.
  final ValueChanged<int> onStep;

  /// Stores a typed number, and completes once it is counted, for a quit waits
  /// for it. Called as this leaves the tree too, with its page or before it, so
  /// it must ask no context of either.
  final Future<void> Function(int value) onSet;

  /// The value is typed no more, by a key or a click that left the keys to
  /// nobody: they are the row's again.
  final VoidCallback? onLeft;

  @override
  State<ValueStepper> createState() => _ValueStepperState();
}

class _ValueStepperState extends State<ValueStepper> {
  final TextEditingController _text = TextEditingController();
  late final FocusNode _field = FocusNode(
    debugLabel: 'Counter value',
    onKeyEvent: _onKey,
  );

  /// The value that stood in the field as it opened; null while nothing is
  /// typed.
  int? _before;
  VoidCallback? _leaveRegistry;
  VoidCallback? _leaveSeat;

  bool get _isTyping => _before != null;

  @override
  void initState() {
    super.initState();
    _field.addListener(_onFocus);
    widget.asked?.addListener(_onAsked);
  }

  @override
  void didUpdateWidget(ValueStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.asked, widget.asked)) return;
    oldWidget.asked?.removeListener(_onAsked);
    widget.asked?.addListener(_onAsked);
  }

  /// A page that is left by a key, or a row that goes with it, takes the field
  /// along without a click elsewhere.
  @override
  void dispose() {
    unawaited(_store());
    widget.asked?.removeListener(_onAsked);
    _field.dispose();
    _text.dispose();
    super.dispose();
  }

  void _onAsked() {
    if (widget.asked?.value == widget.id) _edit();
  }

  /// Opens the value to be typed over, with the number selected.
  void _edit() {
    final value = widget.value;
    if (value == null || _isTyping) return;
    _text.value = TextEditingValue(
      text: '$value',
      selection: TextSelection(baseOffset: 0, extentOffset: '$value'.length),
    );
    setState(() => _before = value);
    if (GetIt.I.isRegistered<UnsavedWorkRegistry>()) {
      _leaveRegistry = GetIt.I<UnsavedWorkRegistry>().registerHolder(
        _leave,
        isWritten: () => !_isTyping,
      );
    }
    // The page is left once the number is counted, for the one beneath reads
    // its values as it is shown again. A guard that is taken back while it is
    // asked would be a yes at once.
    _leaveSeat = PageSeat.of(context)?.guard(
      isClean: () => !_isTyping,
      ask: (_) async {
        final release = _leaveSeat;
        _leaveSeat = null;
        await _leave();
        release?.call();
        return true;
      },
    );
    _field.requestFocus();
  }

  /// Ends the typing and stores what was typed, or nothing where that is no
  /// whole number, or the one that was there: the value may be another by now,
  /// by a sync, and a number nobody typed is not to be put over it.
  Future<void> _store() {
    final before = _before;
    if (before == null) return Future.value();
    _before = null;
    _leaveRegistry?.call();
    _leaveRegistry = null;
    _leaveSeat?.call();
    _leaveSeat = null;
    final typed = int.tryParse(_text.text.trim());
    if (typed == null || typed == before) return Future.value();
    return widget.onSet(typed);
  }

  Future<void> _leave() {
    final stored = _store();
    if (mounted) setState(() {});
    return stored;
  }

  void _leaveToRow() {
    if (!_isTyping) return;
    unawaited(_leave());
    widget.onLeft?.call();
  }

  void _giveUp() {
    _text.clear();
    _leaveToRow();
  }

  /// The keys went elsewhere. Not where they left with the whole app, which has
  /// them back on the field as it is in front again.
  void _onFocus() {
    final state = WidgetsBinding.instance.lifecycleState;
    final isInFront = state == null || state == AppLifecycleState.resumed;
    if (!_field.hasFocus && _isTyping && isInFront) unawaited(_leave());
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final VoidCallback act;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.enter ||
          LogicalKeyboardKey.numpadEnter ||
          LogicalKeyboardKey.tab:
        act = _leaveToRow;
      case LogicalKeyboardKey.escape:
        act = _giveUp;
      default:
        return KeyEventResult.ignored;
    }
    // A repeat is of the key that opened the field.
    if (event is KeyDownEvent) act();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final isRead = widget.value != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        _button(
          icon: Icons.remove_rounded,
          tooltip: l10n.counterSubtractStep(widget.step),
          identifier: SemanticsIds.counterLess(widget.id),
          onPressed: isRead ? () => widget.onStep(-1) : null,
        ),
        _isTyping ? _buildField(context) : _buildValue(context, l10n),
        _button(
          icon: Icons.add_rounded,
          tooltip: l10n.counterAddStep(widget.step),
          identifier: SemanticsIds.counterMore(widget.id),
          onPressed: isRead ? () => widget.onStep(1) : null,
        ),
      ],
    );
  }

  Widget _button({
    required IconData icon,
    required String tooltip,
    required String identifier,
    required VoidCallback? onPressed,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return AutomationId(
      identifier: identifier,
      child: ExcludeFocus(
        child: IconButton(
          icon: Icon(icon, size: RowMetrics.glyphSize),
          tooltip: tooltip,
          color: colorScheme.primary,
          hoverColor: _hoverOf(colorScheme),
          onPressed: onPressed,
        ),
      ),
    );
  }

  static Color _hoverOf(ColorScheme colorScheme) =>
      colorScheme.onSurface.withValues(alpha: CounterMetrics.hoverWash);

  static final BorderRadius _radius = BorderRadius.circular(
    ShellMetrics.toolbarButtonRadius,
  );

  static TextStyle _styleOf(ColorScheme colorScheme) => TextStyle(
    fontSize: RowMetrics.titleFontSize,
    height: CounterMetrics.valueLineHeight / RowMetrics.titleFontSize,
    leadingDistribution: TextLeadingDistribution.even,
    fontWeight: CounterMetrics.valueWeight,
    color: colorScheme.onSurface,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// The one box of the value and of the field in its place.
  Widget _box(Widget child) => ConstrainedBox(
    constraints: const BoxConstraints(
      minWidth: CounterMetrics.valueMinWidth,
      minHeight: ShellMetrics.toolbarButtonSize,
    ),
    child: Padding(
      padding: CounterMetrics.valuePadding,
      child: Center(widthFactor: 1, heightFactor: 1, child: child),
    ),
  );

  /// To a screen reader the value is what − and + move, and a tap types it.
  Widget _buildValue(BuildContext context, AppLocalizations l10n) {
    final colorScheme = Theme.of(context).colorScheme;
    final value = widget.value;
    final box = _box(
      Text(
        value == null ? '' : '$value',
        maxLines: 1,
        softWrap: false,
        style: _styleOf(colorScheme),
      ),
    );
    return Semantics(
      container: true,
      identifier: SemanticsIds.counterValue(widget.id),
      label: widget.name,
      slider: true,
      enabled: value != null,
      value: value == null ? null : '$value',
      increasedValue: value == null ? null : '${value + widget.step}',
      decreasedValue: value == null ? null : '${value - widget.step}',
      onIncrease: value == null ? null : () => widget.onStep(1),
      onDecrease: value == null ? null : () => widget.onStep(-1),
      onTap: value == null ? null : _edit,
      onTapHint: l10n.counterSetValue,
      child: ExcludeSemantics(
        child: value == null
            ? box
            : Tooltip(
                message: l10n.counterSetValue,
                child: InkWell(
                  borderRadius: _radius,
                  hoverColor: _hoverOf(colorScheme),
                  mouseCursor: SystemMouseCursors.text,
                  canRequestFocus: false,
                  onTap: _edit,
                  child: box,
                ),
              ),
      ),
    );
  }

  Widget _buildField(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.surface,
        borderRadius: _radius,
      ),
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border.all(
            color: colorScheme.primary,
            width: ShellMetrics.focusRingWidth,
          ),
          borderRadius: _radius,
        ),
        child: _box(
          IntrinsicWidth(
            child: AutomationId(
              identifier: SemanticsIds.counterValue(widget.id),
              child: MergeSemantics(
                child: Semantics(
                  label: widget.name,
                  child: TextField(
                    controller: _text,
                    focusNode: _field,
                    textAlign: TextAlign.center,
                    style: _styleOf(colorScheme),
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^-?\d*')),
                    ],
                    decoration: const InputDecoration.collapsed(hintText: null),
                    onTapOutside: (_) => _leaveToRow(),
                    onSubmitted: (_) => _leaveToRow(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
