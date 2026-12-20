import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/fasting_calendar.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/agenda_day_list_mode.dart';
import '../models/overview_list_options.dart';
import '../utils/calendar_filter_summary.dart';
import 'form_rows.dart';

/// The overview list's options behind the ⋮ menu's List options: the order
/// and the rows, then the day facts shown beside the events — holidays and
/// fasting (`docs/calendar-overview-layers-roadmap.md` §4.8) — a live-apply
/// sub-sheet of the UI language. What narrows the list is the page's Filters
/// sheet (D27 of `docs/calendar-linked-views-roadmap.md`).
///
/// Every control writes at once through [onChanged], and the page persists
/// what it keeps, so dismissing the sheet by ✕, the barrier or a drag keeps
/// what was set: there is no draft to confirm. Order and Rows shape the list
/// alone, so they stay in place but inert while the page shows another
/// presentation.
class OverviewOptionsSheet extends StatefulWidget {
  final OverviewListOptions initial;
  final AgendaDayListMode mode;
  final ValueChanged<OverviewListOptions> onChanged;

  /// The page's Missed only, an axis of its filter: it hides both layers
  /// outside Year mode, so their rows dim while it holds.
  final bool missedOnly;

  const OverviewOptionsSheet({
    super.key,
    required this.initial,
    required this.mode,
    required this.onChanged,
    this.missedOnly = false,
  });

  static Future<void> show(
    BuildContext context, {
    required OverviewListOptions initial,
    required AgendaDayListMode mode,
    required ValueChanged<OverviewListOptions> onChanged,
    bool missedOnly = false,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: colorScheme.pageGround,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FormMetrics.sheetRadius),
        ),
      ),
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.sizeOf(context).height * FormMetrics.sheetHeightFactor,
        ),
        child: OverviewOptionsSheet(
          initial: initial,
          mode: mode,
          onChanged: onChanged,
          missedOnly: missedOnly,
        ),
      ),
    );
  }

  @override
  State<OverviewOptionsSheet> createState() => _OverviewOptionsSheetState();
}

class _OverviewOptionsSheetState extends State<OverviewOptionsSheet> {
  late OverviewListOptions _options;
  final FormHeaderHairline _hairline = FormHeaderHairline();

  @override
  void initState() {
    super.initState();
    _options = widget.initial;
  }

  @override
  void dispose() {
    _hairline.dispose();
    super.dispose();
  }

  void _apply(OverviewListOptions next) {
    if (next == _options) return;
    setState(() => _options = next);
    widget.onChanged(next);
  }

  static String _orderLabel(AppLocalizations l10n, OverviewOrder order) {
    return switch (order) {
      OverviewOrder.oldestFirst => l10n.overviewOrderOldestFirst,
      OverviewOrder.newestFirst => l10n.overviewOrderNewestFirst,
    };
  }

  static String _rowsLabel(AppLocalizations l10n, OverviewRows rows) {
    return switch (rows) {
      OverviewRows.everyOccurrence => l10n.overviewRowsEveryOccurrence,
      OverviewRows.perEvent => l10n.overviewRowsPerEvent,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final listMode = widget.mode == AgendaDayListMode.list;
    final layersMuted =
        widget.missedOnly && widget.mode != AgendaDayListMode.year;
    // The larger of the keyboard inset and the system's bottom inset pads the
    // scroll view, never the whole body (`sheet_bottom_clearance_test.dart`).
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.close,
          leadingIdentifier: SemanticsIds.overviewOptionsClose,
          onLeading: () => Navigator.of(context).pop(),
          title: l10n.overviewListOptions,
          scrolled: _hairline.scrolled,
          trailingInset: FormMetrics.headerActionInset,
          // Nothing to confirm: every control has already written.
          trailing: const SizedBox.shrink(),
        ),
        Flexible(
          child: _hairline.watch(
            child: SingleChildScrollView(
              padding: EdgeInsets.fromLTRB(
                RowMetrics.groupInset,
                FormMetrics.bodyTop,
                RowMetrics.groupInset,
                FormMetrics.bodyBottom + clearance,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FormRowGroup(
                    children: [
                      FormMenuRow<OverviewOrder>(
                        glyph: Icons.swap_vert_rounded,
                        label: l10n.overviewOrder,
                        value: _orderLabel(l10n, _options.order),
                        selected: _options.order,
                        menuWidth: FormMetrics.menuWidth,
                        identifier: SemanticsIds.overviewOrder,
                        items: [
                          FormMenuItem(
                            value: OverviewOrder.oldestFirst,
                            label: _orderLabel(l10n, OverviewOrder.oldestFirst),
                            identifier: SemanticsIds.overviewOrderOldest,
                          ),
                          FormMenuItem(
                            value: OverviewOrder.newestFirst,
                            label: _orderLabel(l10n, OverviewOrder.newestFirst),
                            identifier: SemanticsIds.overviewOrderNewest,
                          ),
                        ],
                        onSelected: listMode
                            ? (order) => _apply(_options.copyWith(order: order))
                            : null,
                      ),
                      FormMenuRow<OverviewRows>(
                        glyph: Icons.view_list_rounded,
                        label: l10n.overviewRows,
                        value: _rowsLabel(l10n, _options.rows),
                        selected: _options.rows,
                        menuWidth: FormMetrics.menuWidth,
                        identifier: SemanticsIds.overviewRows,
                        items: [
                          FormMenuItem(
                            value: OverviewRows.everyOccurrence,
                            label: _rowsLabel(
                              l10n,
                              OverviewRows.everyOccurrence,
                            ),
                            identifier: SemanticsIds.overviewRowsEvery,
                          ),
                          FormMenuItem(
                            value: OverviewRows.perEvent,
                            label: _rowsLabel(l10n, OverviewRows.perEvent),
                            identifier: SemanticsIds.overviewRowsPerEvent,
                          ),
                        ],
                        onSelected: listMode
                            ? (rows) => _apply(_options.copyWith(rows: rows))
                            : null,
                      ),
                    ],
                  ),
                  // The day facts beside the events — they hide nothing, so
                  // they are not restrictions. Missed only hides both outside
                  // Year mode (D9), so they dim there in place rather than
                  // read on and do nothing; Fasting is inert until a
                  // tradition is configured, disabled with its stored value
                  // rather than omitted: a row that appears between two
                  // openings moves everything under it (D15).
                  FormSectionLabel(text: l10n.calendarFilterSectionAlsoShow),
                  FormRowGroup(
                    trailingGap: false,
                    children: [
                      FormSwitchRow(
                        glyph: CalendarFilterSummary.holidayIcon,
                        label: l10n.upcomingShowHolidays,
                        value: _options.showHolidays,
                        identifier: SemanticsIds.overviewShowHolidays,
                        onChanged: layersMuted
                            ? null
                            : (value) => _apply(
                                _options.copyWith(showHolidays: value),
                              ),
                      ),
                      FormSwitchRow(
                        glyph: CalendarFilterSummary.fastingIcon,
                        label: l10n.upcomingShowFasting,
                        value: _options.showFasting,
                        identifier: SemanticsIds.overviewShowFasting,
                        onChanged: layersMuted || !FastingCalendar.isEnabled
                            ? null
                            : (value) =>
                                  _apply(_options.copyWith(showFasting: value)),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
