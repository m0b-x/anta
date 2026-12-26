import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:table_calendar/table_calendar.dart' show CalendarFormat;

import '../constants/app_bar_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../services/shell_controller.dart';
import '../utils/event_agenda.dart';
import '../utils/single_line_width.dart';
import 'agenda_list_view.dart';
import 'app_bar_heading.dart';
import 'automation_id.dart';
import 'calendar_add_fab.dart';
import 'calendar_header_menus.dart';
import 'click_areas.dart';
import 'toolbar_ends.dart';

/// What of the calendar's toolbar stands in the width it has, and where its
/// switch does, from the start of the bar's title slot.
typedef CalendarToolbarFit = ({
  bool hasTitle,
  bool hasSavedFilters,
  bool namesDay,
  double switchStart,
  double switchWidth,
});

/// Which parts of the calendar's toolbar give way in a slot of [width], in the
/// order of `docs/macos-calendar-spec.md` §1: the switch leaves [centre], then
/// the title goes, then Saved filters, then the add button's day. What is left
/// after them never goes; a slot too narrow even for that takes it from the
/// switch.
///
/// By the sum of the parts' own widths, never by the window's: a language, the
/// zoom and a folded sidebar all come to the same sum.
@visibleForTesting
CalendarToolbarFit fitCalendarToolbar({
  required double width,
  required double centre,
  required double start,
  required double end,
  required double titleWidth,
  required double switchWidth,
  required double addWidth,
}) {
  const button = ShellMetrics.toolbarButtonSize;
  const gap = ShellMetrics.toolbarPartGap;
  double group({required bool hasSavedFilters, required bool namesDay}) =>
      (hasSavedFilters ? button + ShellMetrics.toolbarDetailGap : 0) +
      button +
      ShellMetrics.toolbarDetailGap +
      button +
      ShellMetrics.toolbarActionGap +
      (namesDay ? addWidth : button) +
      ShellMetrics.toolbarActionGap +
      button;

  CalendarToolbarFit? fit({
    bool hasTitle = false,
    bool hasSavedFilters = false,
    bool namesDay = false,
  }) {
    final least = start + (hasTitle ? titleWidth + gap : 0);
    final most =
        width -
        end -
        group(hasSavedFilters: hasSavedFilters, namesDay: namesDay) -
        gap -
        switchWidth;
    if (most < least) return null;
    return (
      hasTitle: hasTitle,
      hasSavedFilters: hasSavedFilters,
      namesDay: namesDay,
      switchStart: (centre - switchWidth / 2).clamp(least, most),
      switchWidth: switchWidth,
    );
  }

  return fit(hasTitle: true, hasSavedFilters: true, namesDay: true) ??
      fit(hasSavedFilters: true, namesDay: true) ??
      fit(namesDay: true) ??
      fit() ??
      (
        hasTitle: false,
        hasSavedFilters: false,
        namesDay: false,
        switchStart: start,
        switchWidth: math.max(
          0,
          width -
              end -
              group(hasSavedFilters: false, namesDay: false) -
              gap -
              start,
        ),
      );
}

/// The line of `FocusRing` as the outline of a button the Mac's theme gives
/// none: `AppTheme` draws it on icon and text buttons alone.
WidgetStateProperty<BorderSide?> toolbarFocusLine(
  Color color, {
  double align = BorderSide.strokeAlignInside,
}) => WidgetStateProperty.resolveWith(
  (states) =>
      states.contains(WidgetState.focused) &&
          FocusManager.instance.highlightMode == FocusHighlightMode.traditional
      ? BorderSide(
          color: color,
          width: ShellMetrics.focusRingWidth,
          strokeAlign: align,
        )
      : null,
);

/// The bar's parts as keys. One that gives way would otherwise hand its place
/// to the next, which is then built anew: without the keys it had, and with a
/// menu left open that answers nobody.
enum _ToolbarPart { title, format, savedFilters, filter, more, add, dayColumn }

/// The Mac Calendar's one toolbar, over the grid and the day column alike: the
/// page's name, the grid's format, the filters, More, the add button and the
/// day column's toggle. The title slot of an `AppBar` without a spacing of its
/// own; `AppBar` stops the slot's text at [AppBarMetrics.titleMaxTextScale].
///
/// Nothing in it moves with the day picked or the day column put away: the add
/// button is as wide as its widest label, and the bar is the page's and no
/// column's.
class CalendarToolbar extends StatelessWidget {
  const CalendarToolbar({
    super.key,
    required this.format,
    required this.onFormatSelected,
    required this.selectedDay,
    required this.appearance,
    required this.onAdd,
    this.onAddMenu,
    required this.savedFilters,
    required this.filter,
    required this.more,
    required this.dayColumnToggle,
  });

  final CalendarFormat format;

  /// Null while the grid cannot take one yet: the switch stays, disabled.
  final ValueChanged<CalendarFormat>? onFormatSelected;

  /// The day the add button adds to and names. Null disables it.
  final DateTime? selectedDay;

  /// For the accent the add button is filled with.
  final CalendarAppearance appearance;

  final ValueChanged<DateTime> onAdd;

  /// A right click on the add button, with where it was.
  final void Function(DateTime day, Offset at)? onAddMenu;

  final Widget savedFilters;
  final Widget filter;

  /// Builds More, told whether Saved filters has moved into it.
  final Widget Function({required bool withSavedFilters}) more;

  final Widget dayColumnToggle;

  /// The parts' own widths, with what they were measured on. They change with
  /// the language and the zoom alone, while the bar is built for every day
  /// picked; one entry, for there is one bar.
  static ({String locale, TextScaler scaler, bool isBold, TextStyle style})?
  _widthInputs;
  static ({double title, double format, double add}) _widths = (
    title: 0,
    format: 0,
    add: 0,
  );

  static ({double title, double format, double add}) _widthsOf(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final inputs = (
      locale: l10n.localeName,
      scaler: MediaQuery.textScalerOf(context),
      isBold: MediaQuery.boldTextOf(context),
      style: _titleStyle(context),
    );
    if (inputs == _widthInputs) return _widths;
    _widthInputs = inputs;
    double widest(Iterable<String> labels, TextStyle style) => labels
        .map((label) => singleLineWidth(context, label, style))
        .reduce(math.max);
    return _widths = (
      title: singleLineWidth(context, l10n.calendar, inputs.style),
      format:
          CalendarFormat.values.length *
          (widest(
                CalendarFormat.values.map(
                  (format) => CalendarViewMenu.formatLabel(l10n, format),
                ),
                _switchLabelStyle(context),
              ) +
              ShellMetrics.toolbarSwitchPadding.horizontal),
      add:
          widest(
            _CalendarAddButton.widestLabels(l10n),
            _CalendarAddButton.labelStyle(context),
          ) +
          ShellMetrics.toolbarAddGlyph +
          ShellMetrics.toolbarAddGap +
          ShellMetrics.toolbarAddPadding.horizontal,
    );
  }

  static TextStyle _titleStyle(BuildContext context) {
    final theme = Theme.of(context);
    return theme.textTheme.titleLarge!.copyWith(
      fontSize: AppBarMetrics.titleFontSize,
      fontWeight: AppBarMetrics.titleFontWeight,
      color: theme.colorScheme.onSurface,
    );
  }

  static TextStyle _switchLabelStyle(BuildContext context) =>
      Theme.of(context).textTheme.labelLarge!.copyWith(
        fontSize: ShellMetrics.toolbarSwitchLabelSize,
        fontWeight: ShellMetrics.toolbarSwitchLabelWeight,
      );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final l10n = AppLocalizations.of(context)!;
      final widths = _widthsOf(context, l10n);
      final ends = ToolbarEnds.of(context);
      // On a page over the whole window the way back stands before the slot.
      final isSeated = ShellSeat.of(context) != null;
      final before = ends.leading + (isSeated ? 0 : kToolbarHeight);
      final width = constraints.maxWidth;
      final end = ToolbarEnds.beyond(
        ShellMetrics.toolbarDetailPadding.end,
        ends.trailing,
      );
      final start = isSeated
          ? ToolbarEnds.beyond(
              ShellMetrics.toolbarDetailPadding.start,
              ends.leading,
            )
          : ShellMetrics.backTitleGap;
      final fit = fitCalendarToolbar(
        width: width,
        centre: (before + width + ends.trailing) / 2 - before,
        start: start,
        end: end,
        titleWidth: widths.title,
        switchWidth: widths.format,
        addWidth: widths.add,
      );
      Widget part(_ToolbarPart part, Widget child) =>
          KeyedSubtree(key: ValueKey(part), child: child);
      return Row(
        children: [
          SizedBox(
            width: start,
            height: ShellMetrics.toolbarButtonSize,
            // The page keeps its heading where the bar has no room to draw
            // it, where the bar begins, so that it is read before the switch
            // as the title is. It has a width of its own: beside the window's
            // buttons the start is nothing, and a node without a width, or
            // before the slot's clip, is not spoken.
            child: fit.hasTitle
                ? null
                : OverflowBox(
                    alignment: AlignmentDirectional.centerStart,
                    minWidth: ShellMetrics.toolbarDetailGap,
                    maxWidth: ShellMetrics.toolbarDetailGap,
                    child: AppBarHeading(
                      child: Semantics(label: l10n.calendar),
                    ),
                  ),
          ),
          if (fit.hasTitle)
            SizedBox(
              key: const ValueKey(_ToolbarPart.title),
              width: widths.title,
              child: AppBarHeading(
                child: Text(
                  l10n.calendar,
                  style: _titleStyle(context),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                ),
              ),
            ),
          SizedBox(
            width: fit.switchStart - start - (fit.hasTitle ? widths.title : 0),
          ),
          SizedBox(
            key: const ValueKey(_ToolbarPart.format),
            width: fit.switchWidth,
            child: _formatSwitch(context, l10n),
          ),
          const Spacer(),
          if (fit.hasSavedFilters) ...[
            part(_ToolbarPart.savedFilters, savedFilters),
            const SizedBox(width: ShellMetrics.toolbarDetailGap),
          ],
          part(_ToolbarPart.filter, filter),
          const SizedBox(width: ShellMetrics.toolbarDetailGap),
          part(_ToolbarPart.more, more(withSavedFilters: !fit.hasSavedFilters)),
          const SizedBox(width: ShellMetrics.toolbarActionGap),
          _CalendarAddButton(
            key: const ValueKey(_ToolbarPart.add),
            day: selectedDay,
            appearance: appearance,
            width: fit.namesDay ? widths.add : null,
            onPressed: onAdd,
            onMenu: onAddMenu,
          ),
          const SizedBox(width: ShellMetrics.toolbarActionGap),
          part(_ToolbarPart.dayColumn, dayColumnToggle),
          SizedBox(width: end),
        ],
      );
    },
  );

  Widget _formatSwitch(BuildContext context, AppLocalizations l10n) {
    final onSelected = onFormatSelected;
    return SegmentedButton<CalendarFormat>(
      segments: [
        for (final option in CalendarFormat.values)
          ButtonSegment(
            value: option,
            // On the label, where the identifier merges into the segment's
            // node.
            label: Semantics(
              identifier: CalendarViewMenu.formatId(option),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  CalendarViewMenu.formatLabel(l10n, option),
                  maxLines: 1,
                  softWrap: false,
                ),
              ),
            ),
          ),
      ],
      selected: {format},
      showSelectedIcon: false,
      style: ButtonStyle(
        visualDensity: ShellMetrics.toolbarSwitchDensity,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: const WidgetStatePropertyAll(
          ShellMetrics.toolbarSwitchPadding,
        ),
        textStyle: WidgetStatePropertyAll(_switchLabelStyle(context)),
      ),
      onSelectionChanged: onSelected == null
          ? null
          : (selection) => onSelected(selection.first),
    );
  }
}

/// The toolbar's one filled button, in the colours of the phone's floating one
/// (`calendarAddFabColors`): it names the day it adds to.
class _CalendarAddButton extends StatelessWidget {
  const _CalendarAddButton({
    super.key,
    required this.day,
    required this.appearance,
    required this.width,
    required this.onPressed,
    required this.onMenu,
  });

  /// Null disables the button: there is nothing to add to before the load.
  final DateTime? day;

  final CalendarAppearance appearance;

  /// The room kept for the widest of the labels, whichever is shown. Null
  /// draws the glyph alone.
  final double? width;

  final ValueChanged<DateTime> onPressed;
  final void Function(DateTime day, Offset at)? onMenu;

  static final Map<String, DateFormat> _spokenDayFormats = {};

  /// Every shape a label can take, each at its longest.
  static Iterable<String> widestLabels(AppLocalizations l10n) => [
    l10n.upcomingToday,
    l10n.upcomingTomorrow,
    for (var month = DateTime.january; month <= DateTime.december; month++)
      AgendaListView.anchorLabel(
        l10n.localeName,
        DateTime.utc(2001, month, 28),
      ),
  ];

  static TextStyle labelStyle(BuildContext context) =>
      Theme.of(context).textTheme.labelLarge!.copyWith(
        fontSize: ShellMetrics.toolbarSwitchLabelSize,
        fontWeight: ShellMetrics.toolbarAddLabelWeight,
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final scheme = Theme.of(context).colorScheme;
    final colors = calendarAddFabColors(scheme: scheme, appearance: appearance);
    final day = this.day;
    final width = this.width;
    final words = day == null
        ? l10n.addEvent
        : '${l10n.addEvent}, '
              '${(_spokenDayFormats[l10n.localeName] ??= DateFormat.yMMMMEEEEd(l10n.localeName)).format(day)}';
    const glyph = Icon(Icons.add_rounded, size: ShellMetrics.toolbarAddGlyph);
    final named = day != null && width != null;
    final button = AutomationId(
      identifier: SemanticsIds.calendarAddEvent,
      child: Tooltip(
        message: words,
        child: SecondaryClickArea(
          onPressed: switch ((onMenu, day)) {
            (final onMenu?, final day?) => (at) => onMenu(day, at),
            _ => null,
          },
          child: FilledButton(
            style:
                FilledButton.styleFrom(
                  backgroundColor: colors.background,
                  foregroundColor: colors.foreground,
                  padding: named
                      ? ShellMetrics.toolbarAddPadding
                      : EdgeInsets.zero,
                  minimumSize: Size.zero,
                  fixedSize: Size(
                    named ? width : ShellMetrics.toolbarButtonSize,
                    ShellMetrics.toolbarButtonSize,
                  ),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  visualDensity: VisualDensity.standard,
                  textStyle: labelStyle(context),
                ).copyWith(
                  side: toolbarFocusLine(
                    scheme.onSurface,
                    align: ShellMetrics.toolbarFilledFocusAlign,
                  ),
                ),
            onPressed: day == null ? null : () => onPressed(day),
            child: Semantics(
              label: words,
              excludeSemantics: true,
              child: named
                  ? Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        glyph,
                        const SizedBox(width: ShellMetrics.toolbarAddGap),
                        Text(
                          AgendaListView.shortDayLabel(
                            l10n,
                            day,
                            EventAgenda.dateOnly(DateTime.now()),
                          ),
                          maxLines: 1,
                          softWrap: false,
                        ),
                      ],
                    )
                  : glyph,
            ),
          ),
        ),
      ),
    );
    if (width == null || named) return button;
    return SizedBox(
      width: width,
      child: Align(alignment: AlignmentDirectional.centerEnd, child: button),
    );
  }
}
