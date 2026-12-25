part of '../form_rows.dart';

/// `(M) (T) (W) (T) (F) (S) (S)` — the seven weekdays, Monday first, each a
/// circle that is filled while its day is chosen: the Repeat sheet's weekly
/// days, the Generator's weekday filter.
///
/// The circles are smaller than the 48 dp target and their cells share the
/// row's width: seven full targets do not fit a 360 dp phone, so each cell is
/// taller instead.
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

  /// The line under the circles, a [FormCaption] on [captionPadding].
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

  static const double cellHeight = 64;
  static const double circleSize = 40;
  static const EdgeInsets rowPadding = EdgeInsets.symmetric(horizontal: 8);
  static const EdgeInsets captionPadding = EdgeInsets.fromLTRB(
    RowMetrics.groupInset,
    0,
    RowMetrics.groupInset,
    12,
  );

  @override
  double get dividerIndent => FormMetrics.dividerIndentPlain;

  @override
  Widget build(BuildContext context) {
    final letters = DateFormat.EEEEE(localeName);
    final names = DateFormat.EEEE(localeName);
    final monday = DateTime(2024, 1, 1);
    final toggle = enabled ? onToggle : null;
    Widget days = Padding(
      padding: rowPadding,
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

class _WeekdayCell extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final cell = InkWell(
      onTap: onTap,
      customBorder: const CircleBorder(),
      child: Semantics(
        button: true,
        selected: selected,
        enabled: enabled ? null : false,
        label: name,
        excludeSemantics: true,
        child: SizedBox(
          height: FormWeekdayRow.cellHeight,
          child: Center(
            child: Container(
              width: FormWeekdayRow.circleSize,
              height: FormWeekdayRow.circleSize,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? colorScheme.primary : null,
                border: selected
                    ? null
                    : Border.all(color: colorScheme.outlineVariant),
              ),
              child: Text(
                letter,
                style: TextStyle(
                  fontSize: FormMetrics.labelSize,
                  height: 20 / FormMetrics.labelSize,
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
    if (identifier case final id?) {
      return AutomationId(identifier: id, child: cell);
    }
    return cell;
  }
}
