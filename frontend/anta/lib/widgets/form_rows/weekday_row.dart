part of '../form_rows.dart';

/// `(M) (T) (W) (T) (F) (S) (S)` — the seven weekdays, Monday first, each a
/// circle that is filled while its day is chosen: the Repeat sheet's weekly
/// days, the Generator's weekday filter.
///
/// The circles are smaller than the 48 dp target and their cells share the
/// row's width: seven full targets do not fit a 360 dp phone, so each cell is
/// taller instead. On the Mac each is a button of the toolbar's size.
class FormWeekdayRow extends FormDividedRow {
  /// The chosen days, as [DateTime.monday] … `sunday`.
  final Set<int> weekdays;

  /// The locale the letters and the spoken day names are written in.
  final String localeName;

  /// Called with the tapped day. Null takes no tap and changes nothing in
  /// how the row is drawn, for a copy that only sizes a slot; a row the form
  /// has switched off passes [enabled] false.
  final ValueChanged<int>? onToggle;

  /// False draws the circles at the disabled opacity with no ink and no tap,
  /// each day's node marked disabled. The [caption] stays whole: it is what
  /// says why the row is off.
  final bool enabled;

  /// The line under the circles, a [FormCaption] on
  /// [FormMetrics.weekdayCaptionPadding].
  final Widget? caption;

  /// A `SemanticsIds` value for each day, whose name changes with the locale.
  final String Function(int weekday)? identifierOf;

  const FormWeekdayRow({
    super.key,
    required this.weekdays,
    required this.localeName,
    required this.onToggle,
    this.enabled = true,
    this.caption,
    this.identifierOf,
  });

  @override
  double get dividerIndent => FormMetrics.dividerIndentPlain;

  @override
  Widget build(BuildContext context) {
    final letters = DateFormat.EEEEE(localeName);
    final names = DateFormat.EEEE(localeName);
    final monday = DateTime(2024, 1, 1);
    final toggle = enabled ? onToggle : null;
    Widget days = Padding(
      padding: FormMetrics.weekdayRowPadding,
      child: Row(
        children: [
          for (var weekday = 1; weekday <= 7; weekday++)
            Expanded(
              child: _WeekdayCell(
                letter: letters.format(monday.add(Duration(days: weekday - 1))),
                name: names.format(monday.add(Duration(days: weekday - 1))),
                selected: weekdays.contains(weekday),
                enabled: enabled,
                identifier: identifierOf?.call(weekday),
                onTap: toggle == null ? null : () => toggle(weekday),
              ),
            ),
        ],
      ),
    );
    if (!enabled) {
      days = Opacity(opacity: FormMetrics.disabledOpacity, child: days);
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [days, ?caption],
    );
  }
}

class _WeekdayCell extends StatefulWidget {
  final String letter;
  final String name;
  final bool selected;
  final bool enabled;
  final String? identifier;
  final VoidCallback? onTap;

  const _WeekdayCell({
    required this.letter,
    required this.name,
    required this.selected,
    required this.enabled,
    required this.identifier,
    required this.onTap,
  });

  @override
  State<_WeekdayCell> createState() => _WeekdayCellState();
}

class _WeekdayCellState extends State<_WeekdayCell> {
  /// What the ink well knows of the pointer and the keys. The Mac draws it on
  /// the circle, as a picker's cell does; the phone leaves it to the ink.
  final WidgetStatesController _states = WidgetStatesController();

  @override
  void initState() {
    super.initState();
    if (!MacLayout.active) return;
    _states
      ..update(WidgetState.disabled, widget.onTap == null)
      ..addListener(_onStates);
  }

  @override
  void didUpdateWidget(_WeekdayCell oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Ahead of the ink well's own, which would be heard while this builds.
    if (!MacLayout.active) return;
    _states.removeListener(_onStates);
    _states.update(WidgetState.disabled, widget.onTap == null);
    if (widget.onTap == null) _states.update(WidgetState.pressed, false);
    _states.addListener(_onStates);
  }

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  void _onStates() => setState(() {});

  /// The pointer's tint and the focus line over the circle.
  Decoration? _mark(ColorScheme colorScheme, {required bool selected}) {
    final states = _states.value;
    if (!MacLayout.active || states.contains(WidgetState.disabled)) return null;
    final wash = states.contains(WidgetState.pressed)
        ? PickerMetrics.pressedWash
        : states.contains(WidgetState.hovered)
        ? PickerMetrics.hoverWash
        : 0.0;
    final isFocused =
        states.contains(WidgetState.focused) &&
        FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return BoxDecoration(
      shape: BoxShape.circle,
      color: (selected ? colorScheme.onPrimary : colorScheme.onSurface)
          .withValues(alpha: wash),
      border: !isFocused
          ? null
          : Border.all(
              color: selected ? colorScheme.onSurface : colorScheme.primary,
              width: PickerMetrics.focusLineWidth,
              strokeAlign: selected
                  ? PickerMetrics.selectedFocusAlign
                  : BorderSide.strokeAlignInside,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final _WeekdayCell(:letter, :name, :selected, :enabled) = widget;
    final colorScheme = Theme.of(context).colorScheme;
    final cell = InkWell(
      onTap: widget.onTap,
      customBorder: const CircleBorder(),
      statesController: MacLayout.active ? _states : null,
      overlayColor: MacLayout.active
          ? const WidgetStatePropertyAll(Colors.transparent)
          : null,
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled ? null : false,
        label: name,
        excludeSemantics: true,
        child: SizedBox(
          height: FormMetrics.weekdayCellHeight,
          child: Center(
            child: Container(
              width: FormMetrics.weekdayCircleSize,
              height: FormMetrics.weekdayCircleSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? colorScheme.primary : null,
                border: selected
                    ? null
                    : Border.all(color: colorScheme.outlineVariant),
              ),
              foregroundDecoration: _mark(colorScheme, selected: selected),
              child: Text(
                letter,
                textScaler: MacLayout.active
                    ? MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: PickerMetrics.maxTextScale)
                    : null,
                style: TextStyle(
                  fontSize: FormMetrics.weekdayLetterSize,
                  height: FormMetrics.labelLineHeight / FormMetrics.labelSize,
                  fontWeight: FontWeight.w500,
                  color: selected
                      ? colorScheme.onPrimary
                      : colorScheme.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (widget.identifier case final id?) {
      return AutomationId(identifier: id, child: cell);
    }
    return cell;
  }
}
