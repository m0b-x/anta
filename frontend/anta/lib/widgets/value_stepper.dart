import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:get_it/get_it.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/counter_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/counter.dart';
import '../services/page_seat.dart';
import '../services/unsaved_work_registry.dart';
import 'automation_id.dart';

/// The value that is being typed on a page of [ValueStepper]s, one at a time.
///
/// The page's and not the row's: a list that can be put in order builds a row
/// anew when one above it comes or goes, and the number typed so far is to be
/// typed on there, not stored by a row that leaves.
class ValueDraft extends ChangeNotifier {
  ValueDraft({
    required this.canStore,
    required this.scopeOf,
    required this.onLost,
  });

  /// Whether the page has its values now. While it does not, a quit cannot have
  /// the number stored, and has to ask.
  final ValueGetter<bool> canStore;

  /// Whose the value of the row is now, as the page last read it; null where it
  /// has none any more.
  final CounterScope? Function(String id) scopeOf;

  /// The number typed is gone with the value it was typed for, which is to be
  /// said.
  final VoidCallback onLost;

  final TextEditingController _text = TextEditingController();
  ({
    String id,
    int before,
    CounterScope? scope,
    Future<void> Function(int value) onSet,
  })?
  _typed;

  /// The stepper that shows the field; null while its row is out of view.
  _ValueStepperState? _shownIn;
  VoidCallback? _leaveRegistry;
  VoidCallback? _leaveSeat;

  /// Whether a value is being typed, in view or not, with the keys or without:
  /// for what would act on a row while one is.
  bool get isTyping => _typed != null;

  bool _isOf(String id) => _typed?.id == id;

  /// Whether the value is being typed in the box that is at [position].
  bool isTypedAt(Offset position) =>
      _typed != null && (_shownIn?._isInBox(position) ?? false);

  /// The number to store; null where what was typed is no whole number, or the
  /// one that was there: the value may be another by now, by a sync, and a
  /// number nobody typed is not to be put over it.
  int? get _number {
    final typed = int.tryParse(_text.text.trim());
    return typed == _typed?.before ? null : typed;
  }

  /// Begins with [value], the one of [id], the number selected. [onSet] is what
  /// stores another, and [seat] the page's.
  void _open(
    String id,
    int value, {
    required Future<void> Function(int value) onSet,
    required PageSeat? seat,
  }) {
    unawaited(_store());
    _typed = (id: id, before: value, scope: scopeOf(id), onSet: onSet);
    _text.value = TextEditingValue(
      text: '$value',
      selection: TextSelection(baseOffset: 0, extentOffset: '$value'.length),
    );
    if (GetIt.I.isRegistered<UnsavedWorkRegistry>()) {
      _leaveRegistry = GetIt.I<UnsavedWorkRegistry>().registerHolder(
        () => canStore() ? _leave() : Future.value(),
        isWritten: () => _typed == null || _number == null,
        onlyAtQuit: true,
      );
    }
    // The page is left once the number is counted, for the one beneath reads
    // its values as it is shown again. A guard that is taken back while it is
    // asked would be a yes at once.
    _leaveSeat = seat?.guard(
      isClean: () => _typed == null,
      ask: (_) async {
        final release = _leaveSeat;
        _leaveSeat = null;
        await _leave();
        release?.call();
        return true;
      },
    );
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    HardwareKeyboard.instance.addHandler(_onKeyElsewhere);
    notifyListeners();
  }

  /// Whether the field has no keys, as in a row that was built anew out of view:
  /// it hears of no click and no key then, and what stores any number typed has
  /// to store this one too.
  bool get _isLeftAlone => !(_shownIn?._field.hasFocus ?? false) && canStore();

  void _onPointer(PointerEvent event) {
    if (event is PointerDownEvent &&
        _isLeftAlone &&
        !isTypedAt(event.position)) {
      unawaited(_leave());
    }
  }

  /// Takes the key from nobody, whose it is.
  bool _onKeyElsewhere(KeyEvent event) {
    if (event is KeyDownEvent && _stores(event.logicalKey) && _isLeftAlone) {
      unawaited(_leave());
    }
    return false;
  }

  static bool _stores(LogicalKeyboardKey key) =>
      key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter ||
      key == LogicalKeyboardKey.tab;

  /// Ends the typing and stores the number, where there is one.
  Future<void> _store() {
    final typed = _typed;
    if (typed == null) return Future.value();
    final number = _number;
    _end();
    return number == null ? Future.value() : typed.onSet(number);
  }

  Future<void> _leave() {
    final stored = _store();
    notifyListeners();
    return stored;
  }

  void _giveUp() {
    _end();
    notifyListeners();
  }

  void _end() {
    if (_typed != null) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
      HardwareKeyboard.instance.removeHandler(_onKeyElsewhere);
    }
    _typed = null;
    _shownIn = null;
    _leaveRegistry?.call();
    _leaveRegistry = null;
    _leaveSeat?.call();
    _leaveSeat = null;
  }

  /// Keeps what is typed where the page, which has read its values again, has
  /// that one still, and of the scope it had. Otherwise the number cannot be
  /// stored any more: the typing ends, and [onLost] hears of it where there was
  /// one to store.
  void keep() {
    final typed = _typed;
    if (typed == null || scopeOf(typed.id) == typed.scope) return;
    final isLost = _number != null;
    _giveUp();
    if (isLost) onLost();
  }

  /// Stores the number: a page can go without having been asked.
  @override
  void dispose() {
    unawaited(_store());
    _text.dispose();
    super.dispose();
  }
}

/// −, a counter's value and +, on the Mac: the value is typed where it stands,
/// in place of the phone's dialog (K3 of `docs/macos-counters-charts.md`).
///
/// No part of it is a stop of Tab: the row it stands in has the keys, and has
/// the value typed by [asked].
class ValueStepper extends StatefulWidget {
  const ValueStepper({
    super.key,
    required this.id,
    required this.draft,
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

  /// Holds what is typed here, or in another of the page's.
  final ValueDraft draft;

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
  /// for it. It is the one that was here as the typing began which is called,
  /// and as the page leaves the tree too, so it must ask no context in the turn
  /// it is called in.
  final Future<void> Function(int value) onSet;

  /// The value is typed no more, by a key or a click that left the keys to
  /// nobody: they are the row's again, which shows its ring after a key.
  final void Function({required bool byKey})? onLeft;

  @override
  State<ValueStepper> createState() => _ValueStepperState();
}

class _ValueStepperState extends State<ValueStepper> {
  late final FocusNode _field = FocusNode(
    debugLabel: 'Counter value',
    onKeyEvent: _onKey,
  );
  final GlobalKey _fieldBox = GlobalKey(debugLabel: 'Counter value box');

  ValueDraft get _draft => widget.draft;
  bool get _isTyping => _draft._isOf(widget.id);

  @override
  void initState() {
    super.initState();
    _field.addListener(_onFocus);
    _draft.addListener(_onDraft);
    widget.asked?.addListener(_onAsked);
    if (!_isTyping) return;
    // Only from a row that goes in this same frame: to one that was out of view
    // and is scrolled back the keys are another's by now.
    if (_draft._shownIn != null) _typeOn();
    _draft._shownIn = this;
  }

  @override
  void didUpdateWidget(ValueStepper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.draft, _draft)) {
      oldWidget.draft.removeListener(_onDraft);
      _draft.addListener(_onDraft);
    }
    if (!identical(oldWidget.asked, widget.asked)) {
      oldWidget.asked?.removeListener(_onAsked);
      widget.asked?.addListener(_onAsked);
    }
  }

  /// Stores nothing: the row may be built anew, and is typed in again then.
  @override
  void dispose() {
    widget.asked?.removeListener(_onAsked);
    _draft.removeListener(_onDraft);
    if (identical(_draft._shownIn, this)) _draft._shownIn = null;
    _field.dispose();
    super.dispose();
  }

  void _onDraft() => setState(() {
    if (_isTyping) _draft._shownIn = this;
  });

  bool _isInBox(Offset position) {
    final box = _fieldBox.currentContext?.findRenderObject();
    return box is RenderBox &&
        box.attached &&
        box.size.contains(box.globalToLocal(position));
  }

  /// Takes the keys to a field that was open before this was built. By the
  /// field's own door, which leaves the caret where it was; and once the one
  /// before it is gone, which gives the keys away as it goes.
  void _typeOn() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && _isTyping) _editable?.requestKeyboard();
  });

  EditableTextState? get _editable =>
      _field.context?.findAncestorStateOfType<EditableTextState>();

  void _onAsked() {
    if (widget.asked?.value == widget.id) _edit();
  }

  /// Opens the value to be typed over.
  void _edit() {
    final value = widget.value;
    if (value == null || _isTyping) return;
    _draft._open(
      widget.id,
      value,
      onSet: widget.onSet,
      seat: PageSeat.of(context),
    );
    _field.requestFocus();
  }

  void _leaveToRow({bool byKey = true}) {
    if (!_isTyping) return;
    unawaited(_draft._leave());
    widget.onLeft?.call(byKey: byKey);
  }

  void _giveUp() {
    _draft._giveUp();
    widget.onLeft?.call(byKey: true);
  }

  /// The keys went elsewhere. Not where they left with the whole app, which has
  /// them back on the field as it is in front again.
  void _onFocus() {
    final state = WidgetsBinding.instance.lifecycleState;
    final isInFront = state == null || state == AppLifecycleState.resumed;
    if (!_field.hasFocus && _isTyping && isInFront) {
      unawaited(_draft._leave());
    }
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final VoidCallback act;
    switch (event.logicalKey) {
      case final key when ValueDraft._stores(key):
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
    final stepper = Row(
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
    // While it is off a click on it is still none on the row beneath.
    return GestureDetector(
      behavior: isRead ? null : HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: isRead ? null : () {},
      child: stepper,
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

  /// Every number of so many digits is one the store can hold.
  static const int _maxDigits = 18;

  /// Takes nothing that would make the number longer than that, rather than a
  /// part of it: a number that is cut is another one.
  static final TextInputFormatter _holdsLength =
      TextInputFormatter.withFunction(
        (before, after) => after.text.replaceFirst('-', '').length > _maxDigits
            ? before
            : after,
      );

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

  /// A press beside the number, in its box all the same.
  void _onBoxPress(TapUpDetails details) {
    _editable
      ?..renderEditable.selectPositionAt(
        from: details.globalPosition,
        cause: SelectionChangedCause.tap,
      )
      ..requestKeyboard();
  }

  Widget _buildField(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final box = DecoratedBox(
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
                    controller: _draft._text,
                    focusNode: _field,
                    textAlign: TextAlign.center,
                    style: _styleOf(colorScheme),
                    keyboardType: const TextInputType.numberWithOptions(
                      signed: true,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^-?\d*')),
                      _holdsLength,
                    ],
                    decoration: const InputDecoration.collapsed(hintText: null),
                    onTapOutside: (_) => _leaveToRow(byKey: false),
                    onSubmitted: (_) => _leaveToRow(),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // All of it is the field to a press, which else would be one outside, and
    // the row's beneath.
    return TextFieldTapRegion(
      key: _fieldBox,
      child: MouseRegion(
        cursor: SystemMouseCursors.text,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTapUp: _onBoxPress,
          child: box,
        ),
      ),
    );
  }
}
