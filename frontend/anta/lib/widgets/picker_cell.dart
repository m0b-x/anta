import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/form_metrics.dart';
import '../constants/picker_metrics.dart';
import '../constants/shell_metrics.dart';
import '../models/calendar_appearance.dart';
import '../utils/marker_contrast.dart';
import 'automation_id.dart';
import 'calendar_day_cell.dart';
import 'focus_ring.dart';

/// One day or one month of the Mac's small grids: `docs/macos-calendar-forms-
/// spec.md` §6, "The picker cell". The phone has `CalendarDayCell` and wheels.
///
/// What a click and the keys reach is the whole of the cell's place in its
/// grid; the disc or the stadium in it shows the state.
class PickerCell extends StatefulWidget {
  final String label;

  /// The person's own, as the calendar's grid has it.
  final Color accent;
  final bool isSelected;
  final bool isToday;
  final CalendarTodayStyle todayStyle;

  /// Belongs to the month before or after the one shown.
  final bool isOutside;

  /// Of the resting text in place of `onSurface`, for a weekend.
  final Color? textColor;

  /// What its grid draws behind it, over the sheet's own ground, for a day of a
  /// range.
  final Color? band;

  /// The focus line. The grid is the one that has the keys, one stop for Tab,
  /// and a cell takes none of its own.
  final bool hasLine;

  /// Null draws the cell disabled.
  final VoidCallback? onTap;

  /// What a screen reader is told in place of [label].
  final String? semanticsLabel;

  final bool _isDay;

  /// A disc at the top of its row, whose end is left to the bar of a busy day.
  const PickerCell.day({
    super.key,
    required this.label,
    required this.accent,
    required this.isSelected,
    required this.isToday,
    required this.todayStyle,
    required this.isOutside,
    required this.textColor,
    required this.band,
    required this.hasLine,
    required this.onTap,
  }) : semanticsLabel = null,
       _isDay = true;

  /// A stadium in the middle of its row.
  const PickerCell.month({
    super.key,
    required this.label,
    required this.accent,
    required this.isSelected,
    required this.isToday,
    required this.hasLine,
    required this.semanticsLabel,
    required this.onTap,
  }) : todayStyle = CalendarTodayStyle.tonal,
       isOutside = false,
       textColor = null,
       band = null,
       _isDay = false;

  @override
  State<PickerCell> createState() => _PickerCellState();
}

class _PickerCellState extends State<PickerCell> {
  bool _isHovered = false;
  bool _isPressed = false;

  /// The ink tells of a pointer that it lets go of as the cell goes off, which
  /// is while it is being built: what is drawn then shows no pointer anyway.
  void _follow(VoidCallback change) =>
      widget.onTap == null ? change() : setState(change);

  bool get _isFilledToday =>
      widget.isToday && widget.todayStyle == CalendarTodayStyle.filled;

  bool get _isFilled =>
      widget.onTap != null && (widget.isSelected || _isFilledToday);

  bool get _isRingToday =>
      widget.isToday && widget.todayStyle == CalendarTodayStyle.ring;

  /// Only the resting `onSurface` has contrast to spare for a neighbouring
  /// month's fade. A colour of its own, the accent or a weekend's, is drawn as
  /// it can be read on what the cell stands on, there as in the month.
  Color _textColor(ColorScheme scheme) {
    if (widget.onTap == null) {
      return scheme.onSurface.withValues(alpha: FormMetrics.disabledOpacity);
    }
    if (_isFilled) return CalendarDayCell.onAccent(widget.accent);
    final own = widget.isToday ? widget.accent : widget.textColor;
    if (own == null) {
      return widget.isOutside
          ? scheme.onSurface.withValues(alpha: PickerMetrics.outsideTextAlpha)
          : scheme.onSurface;
    }
    var ground = scheme.pageGround;
    if (widget.band case final band?) ground = Color.alphaBlend(band, ground);
    if (widget.isToday && !_isRingToday) {
      ground = Color.alphaBlend(_todayWash, ground);
    }
    return MarkerContrast.atLeast(
      Color.alphaBlend(own, ground),
      ground,
      ratio: MarkerContrast.textMinContrastRatio,
    );
  }

  Color get _todayWash =>
      widget.accent.withValues(alpha: PickerMetrics.todayWash);

  Decoration? _ground(BorderRadius radius) {
    if (widget.onTap == null) return null;
    final accent = widget.accent;
    if (widget.isSelected || _isFilledToday) {
      return BoxDecoration(borderRadius: radius, color: accent);
    }
    if (!widget.isToday) return null;
    return switch (widget.todayStyle) {
      CalendarTodayStyle.ring => BoxDecoration(
        borderRadius: radius,
        border: Border.all(color: accent, width: PickerMetrics.todayRingWidth),
      ),
      _ => BoxDecoration(borderRadius: radius, color: _todayWash),
    };
  }

  /// The pointer's tint and the focus line, over the cell. The line stands clear
  /// of a fill and of today's ring, which one inside the edge would be taken
  /// for.
  Decoration? _mark(ColorScheme scheme, BorderRadius radius) {
    if (widget.onTap == null) return null;
    final isLineOutside = _isFilled || _isRingToday;
    final wash = _isPressed
        ? PickerMetrics.pressedWash
        : _isHovered
        ? PickerMetrics.hoverWash
        : 0.0;
    return BoxDecoration(
      borderRadius: radius,
      color:
          (_isFilled
                  ? CalendarDayCell.onAccent(widget.accent)
                  : scheme.onSurface)
              .withValues(alpha: wash),
      border: !widget.hasLine
          ? null
          : Border.all(
              color: isLineOutside ? scheme.onSurface : scheme.primary,
              width: PickerMetrics.focusLineWidth,
              strokeAlign: isLineOutside
                  ? PickerMetrics.selectedFocusAlign
                  : BorderSide.strokeAlignInside,
            ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(PickerMetrics.cellRadius);
    final isMarked =
        widget.onTap != null && (widget.isSelected || widget.isToday);
    final text = Padding(
      padding: EdgeInsets.symmetric(
        horizontal: widget._isDay ? 0 : PickerMetrics.monthCellPadding,
      ),
      child: Center(
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            widget.label,
            maxLines: 1,
            softWrap: false,
            textScaler: MediaQuery.textScalerOf(
              context,
            ).clamp(maxScaleFactor: PickerMetrics.maxTextScale),
            style: TextStyle(
              fontSize: PickerMetrics.cellTextSize,
              fontWeight: isMarked
                  ? PickerMetrics.cellMarkedTextWeight
                  : PickerMetrics.cellTextWeight,
              color: _textColor(scheme),
            ),
          ),
        ),
      ),
    );
    final ground = _ground(radius);
    final shape = switch (widget) {
      // The fill within a ring: selected, and it is today.
      PickerCell(isSelected: true, isToday: true, onTap: _?) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          border: Border.all(
            color: widget.accent,
            width: PickerMetrics.todayRingWidth,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(PickerMetrics.todayRingInset),
          child: DecoratedBox(decoration: ground!, child: text),
        ),
      ),
      _ => DecoratedBox(
        decoration: ground ?? const BoxDecoration(),
        child: text,
      ),
    };
    return InkWell(
      onTap: widget.onTap,
      canRequestFocus: false,
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      onHover: (isHovered) => _follow(() => _isHovered = isHovered),
      onHighlightChanged: (isPressed) => _follow(() => _isPressed = isPressed),
      child: Semantics(
        button: true,
        selected: widget.isSelected,
        enabled: widget.onTap == null ? false : null,
        label: widget.semanticsLabel ?? widget.label,
        excludeSemantics: true,
        child: Align(
          alignment: widget._isDay ? Alignment.topCenter : Alignment.center,
          child: SizedBox(
            width: widget._isDay
                ? PickerMetrics.cellHeight
                : PickerMetrics.monthCellWidth,
            height: PickerMetrics.cellHeight,
            child: DecoratedBox(
              position: DecorationPosition.foreground,
              decoration: _mark(scheme, radius) ?? const BoxDecoration(),
              child: shape,
            ),
          ),
        ),
      ),
    );
  }
}

/// The row over one of these grids: ‹ title [today] ›, where nothing moves as a
/// page is turned. Null turns a button off in its place.
class PickerPagingRow extends StatelessWidget {
  final String title;
  final String previousTooltip;
  final String nextTooltip;
  final String todayTooltip;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onToday;

  /// Makes the title a control, and is given its own context for what opens
  /// from it.
  final ValueChanged<BuildContext>? onTitleTap;
  final String? titleTooltip;

  final String? previousIdentifier;
  final String? nextIdentifier;
  final String? todayIdentifier;

  const PickerPagingRow({
    super.key,
    required this.title,
    required this.previousTooltip,
    required this.nextTooltip,
    required this.todayTooltip,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
    this.onTitleTap,
    this.titleTooltip,
    this.previousIdentifier,
    this.nextIdentifier,
    this.todayIdentifier,
  });

  static Widget _button({
    required String tooltip,
    required IconData glyph,
    required VoidCallback? onPressed,
    required String? identifier,
  }) {
    final button = IconButton(
      tooltip: tooltip,
      iconSize: AppBarMetrics.glyphSize,
      icon: Icon(glyph),
      onPressed: onPressed,
    );
    return identifier == null
        ? button
        : AutomationId(identifier: identifier, child: button);
  }

  Widget _title(BuildContext context) {
    final theme = Theme.of(context);
    final text = Text(
      title,
      maxLines: 1,
      softWrap: false,
      style: theme.textTheme.titleMedium?.copyWith(
        fontSize: PickerMetrics.pagingTitleSize,
        fontWeight: PickerMetrics.pagingTitleWeight,
      ),
    );
    final onTap = onTitleTap;
    if (onTap == null) {
      return FittedBox(fit: BoxFit.scaleDown, child: text);
    }
    const radius = BorderRadius.all(
      Radius.circular(ShellMetrics.toolbarButtonRadius),
    );
    return FocusRing(
      borderRadius: radius,
      child: Tooltip(
        message: titleTooltip ?? '',
        child: Semantics(
          button: true,
          child: Builder(
            builder: (title) => InkWell(
              borderRadius: radius,
              onTap: () => onTap(title),
              child: SizedBox(
                height: PickerMetrics.controlHeight,
                child: Padding(
                  padding: const EdgeInsetsDirectional.only(
                    start: PickerMetrics.pagingTitlePadding,
                  ),
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        text,
                        Icon(
                          Icons.arrow_drop_down_rounded,
                          size: AppBarMetrics.glyphSize,
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: PickerMetrics.maxTextScale,
    child: SizedBox(
      height: PickerMetrics.pagingRowHeight,
      child: Row(
        children: [
          _button(
            tooltip: previousTooltip,
            glyph: Icons.chevron_left_rounded,
            onPressed: onPrevious,
            identifier: previousIdentifier,
          ),
          Expanded(
            child: Center(child: Builder(builder: _title)),
          ),
          _button(
            tooltip: todayTooltip,
            glyph: Icons.today_rounded,
            onPressed: onToday,
            identifier: todayIdentifier,
          ),
          _button(
            tooltip: nextTooltip,
            glyph: Icons.chevron_right_rounded,
            onPressed: onNext,
            identifier: nextIdentifier,
          ),
        ],
      ),
    ),
  );
}
