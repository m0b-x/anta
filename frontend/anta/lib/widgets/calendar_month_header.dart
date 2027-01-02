import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../utils/lru_cache.dart';
import '../utils/single_line_width.dart';
import 'automation_id.dart';
import 'calendar_toolbar.dart' show toolbarFocusLine;
import 'focus_ring.dart';
import 'form_sheet_presenter.dart' show TintedSheetAnchor;

/// The Mac Calendar's row over its grid, in the place of the calendar
/// package's header: the month's name, which opens Pick a date, the month's
/// net, and ‹ Today ›.
///
/// Its height is [ShellMetrics.calendarHeaderHeight] at every zoom, for the
/// grid's rows share what it leaves; so its text stops growing where a bar's
/// does.
class CalendarMonthHeader extends StatelessWidget {
  const CalendarMonthHeader({
    super.key,
    required this.month,
    this.net,
    required this.onPickDate,
    required this.onPrevious,
    required this.onToday,
    required this.onNext,
  });

  /// Any day of the month the grid shows.
  final DateTime month;

  /// The month's money as the phone's header words it, or null for none.
  final ({String text, Color color})? net;

  /// Given the name's own context, for what opens to hang below it.
  final ValueChanged<BuildContext> onPickDate;
  final VoidCallback onPrevious;
  final VoidCallback onToday;
  final VoidCallback onNext;

  static final Map<String, DateFormat> _fullFormats = {};
  static final Map<String, DateFormat> _shortFormats = {};

  /// The words a turned page does not make wider, kept for paging through a few
  /// years: the longest of a year's twelve names in each form, and Today. Only
  /// the net, another sum every month, is laid out as it comes.
  static final LruCache<Object, ({double full, double short, double today})>
  _wordWidths = LruCache(maxSize: 8);

  static ({double full, double short, double today}) _wordWidthsOf(
    BuildContext context,
    AppLocalizations l10n, {
    required int year,
    required DateFormat full,
    required DateFormat short,
    required TextStyle nameStyle,
    required TextStyle todayStyle,
  }) {
    final key = (
      year,
      l10n.localeName,
      MediaQuery.textScalerOf(context),
      MediaQuery.boldTextOf(context),
      nameStyle,
      todayStyle,
    );
    final known = _wordWidths.get(key);
    if (known != null) return known;
    double longest(DateFormat format) => [
      for (var month = DateTime.january; month <= DateTime.december; month++)
        singleLineWidth(
          context,
          format.format(DateTime.utc(year, month)),
          nameStyle,
        ),
    ].reduce(math.max);
    final widths = (
      full: longest(full),
      short: longest(short),
      today: singleLineWidth(context, l10n.upcomingToday, todayStyle),
    );
    _wordWidths.put(key, widths);
    return widths;
  }

  /// What the name's button is wider than its text.
  static double get _titleExtent =>
      2 * ShellMetrics.calendarHeaderTitlePadding +
      ShellMetrics.calendarHeaderTitleGap +
      AppBarMetrics.glyphSize;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: AppBarMetrics.titleMaxTextScale,
    child: SizedBox(
      height: ShellMetrics.calendarHeaderHeight,
      child: Padding(
        padding: ShellMetrics.calendarHeaderPadding,
        child: LayoutBuilder(
          builder: (context, constraints) =>
              _row(context, constraints.maxWidth),
        ),
      ),
    ),
  );

  Widget _row(BuildContext context, double width) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    final locale = l10n.localeName;
    final full = _fullFormats[locale] ??= DateFormat.yMMMM(locale);
    final short = _shortFormats[locale] ??= DateFormat.yMMM(locale);
    final titleStyle = theme.textTheme.titleLarge!.copyWith(
      fontSize: ShellMetrics.calendarHeaderTitleSize,
      fontWeight: ShellMetrics.calendarHeaderTitleWeight,
      color: theme.colorScheme.onSurface,
    );
    final todayStyle = theme.textTheme.labelLarge!.copyWith(
      fontSize: ShellMetrics.toolbarSwitchLabelSize,
      fontWeight: ShellMetrics.toolbarSwitchLabelWeight,
    );
    final words = _wordWidthsOf(
      context,
      l10n,
      year: month.year,
      full: full,
      short: short,
      nameStyle: titleStyle,
      todayStyle: todayStyle,
    );
    final todayWidth = words.today + 2 * ShellMetrics.calendarTodayPadding;
    final room =
        width -
        ShellMetrics.calendarHeaderGap -
        2 * (ShellMetrics.toolbarButtonSize + ShellMetrics.toolbarDetailGap) -
        todayWidth;
    // For the year's longest name and not for the one shown, so that turning a
    // page never swaps the form.
    final isFull = words.full + _titleExtent <= room;
    final netStyle = theme.textTheme.bodySmall!.copyWith(
      fontWeight: FontWeight.w600,
      color: net?.color,
    );
    final fittingNet = switch (net) {
      final net?
          when (isFull ? words.full : words.short) +
                  _titleExtent +
                  ShellMetrics.calendarHeaderGap +
                  singleLineWidth(context, net.text, netStyle) <=
              room =>
        net,
      _ => null,
    };
    return Row(
      children: [
        Expanded(
          child: Row(
            children: [
              Flexible(
                child: TintedSheetAnchor(
                  borderRadius: BorderRadius.circular(
                    ShellMetrics.toolbarButtonRadius,
                  ),
                  builder: (context) => _title(
                    context,
                    l10n,
                    spoken: full.format(month),
                    text: (isFull ? full : short).format(month),
                    style: titleStyle,
                  ),
                ),
              ),
              if (fittingNet != null) ...[
                const SizedBox(width: ShellMetrics.calendarHeaderGap),
                Text(fittingNet.text, maxLines: 1, style: netStyle),
              ],
            ],
          ),
        ),
        const SizedBox(width: ShellMetrics.calendarHeaderGap),
        _arrow(
          identifier: SemanticsIds.calendarPrevious,
          tooltip: l10n.previous,
          glyph: Icons.chevron_left_rounded,
          onPressed: onPrevious,
        ),
        const SizedBox(width: ShellMetrics.toolbarDetailGap),
        AutomationId(
          identifier: SemanticsIds.calendarToday,
          child: Tooltip(
            message: l10n.goToToday,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                foregroundColor: theme.colorScheme.onSurface,
                padding: const EdgeInsets.symmetric(
                  horizontal: ShellMetrics.calendarTodayPadding,
                ),
                minimumSize: Size.zero,
                fixedSize: Size(todayWidth, ShellMetrics.toolbarButtonSize),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                visualDensity: VisualDensity.standard,
                textStyle: todayStyle,
              ).copyWith(side: toolbarFocusLine(theme.colorScheme.primary)),
              onPressed: onToday,
              child: Text(l10n.upcomingToday, maxLines: 1, softWrap: false),
            ),
          ),
        ),
        const SizedBox(width: ShellMetrics.toolbarDetailGap),
        _arrow(
          identifier: SemanticsIds.calendarNext,
          tooltip: l10n.next,
          glyph: Icons.chevron_right_rounded,
          onPressed: onNext,
        ),
      ],
    );
  }

  Widget _title(
    BuildContext context,
    AppLocalizations l10n, {
    required String spoken,
    required String text,
    required TextStyle style,
  }) {
    const radius = BorderRadius.all(
      Radius.circular(ShellMetrics.toolbarButtonRadius),
    );
    return FocusRing(
      borderRadius: radius,
      child: AutomationId(
        identifier: SemanticsIds.calendarMonthTitle,
        child: Semantics(
          button: true,
          header: true,
          headingLevel: 2,
          label: spoken,
          child: Tooltip(
            message: l10n.monthYearPickerTitle,
            child: InkWell(
              borderRadius: radius,
              mouseCursor: SystemMouseCursors.click,
              onTap: () => onPickDate(context),
              child: SizedBox(
                height: ShellMetrics.calendarHeaderTitleHeight,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: ShellMetrics.calendarHeaderTitlePadding,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: ExcludeSemantics(
                          child: Text(
                            text,
                            style: style,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ),
                      const SizedBox(
                        width: ShellMetrics.calendarHeaderTitleGap,
                      ),
                      Icon(
                        Icons.arrow_drop_down_rounded,
                        size: AppBarMetrics.glyphSize,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _arrow({
    required String identifier,
    required String tooltip,
    required IconData glyph,
    required VoidCallback onPressed,
  }) => AutomationId(
    identifier: identifier,
    child: IconButton(
      tooltip: tooltip,
      iconSize: AppBarMetrics.glyphSize,
      icon: Icon(glyph),
      onPressed: onPressed,
    ),
  );
}
