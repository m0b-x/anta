import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../bloc/import_export/import_export_bloc.dart';
import '../bloc/import_export/import_export_state.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../controllers/calendar_export_controller.dart';
import '../l10n/app_localizations.dart';
import '../services/app_navigator.dart';
import '../widgets/automation_id.dart';
import '../widgets/calendar_header_menus.dart';
import '../widgets/form_rows.dart';

/// The calendar's fourth view (`docs/calendar-checks-roadmap.md` Q): the
/// standing rules over categories, judged per day, week, month or year.
///
/// Its bar and its empty state, the way in (S2a). Both "add" controls are
/// drawn disabled until the editor exists (S3): nothing here creates a
/// check yet.
class CalendarChecksPage extends StatefulWidget {
  const CalendarChecksPage({super.key});

  @override
  State<CalendarChecksPage> createState() => _CalendarChecksPageState();
}

class _CalendarChecksPageState extends State<CalendarChecksPage> {
  /// The ⋮ menu's `.ics` export, answered only when this page started it.
  final CalendarExportController _export = CalendarExportController();

  @override
  void initState() {
    super.initState();
    // Restored at launch, Checks may be the first calendar surface to open,
    // and the ⋮'s export reads the calendar's events: the report's rule.
    final calendar = context.read<CalendarBloc>();
    if (calendar.isStale) calendar.add(const LoadCalendarEvents());
  }

  /// The larger of the keyboard and the system inset, which the body pads
  /// its bottom by.
  double get _bottomClearance => math.max(
    MediaQuery.viewInsetsOf(context).bottom,
    MediaQuery.viewPaddingOf(context).bottom,
  );

  /// Calendar settings can delete a category, which reassigns its events in
  /// SQL and refreshes the service's cache before its route pops, so the
  /// trip ends in a re-emit of that cache — as the report does.
  Future<void> _openSettings() async {
    final calendar = context.read<CalendarBloc>();
    await AppNavigator.toCalendarSettings(context);
    if (!mounted) return;
    calendar.add(const RefreshCalendarView(refreshLedger: true));
  }

  /// One export at a time: share_plus answers a pending share as
  /// unavailable when a second starts.
  void _exportEvents() {
    if (_export.isPending) return;
    final state = context.read<CalendarBloc>().state;
    if (state is! CalendarPageLoaded) return;
    _export.start(context, state.allEvents);
  }

  void _switchPage(CalendarViewPage page) {
    switch (page) {
      case CalendarViewPage.calendar:
        unawaited(AppNavigator.switchToCalendar(context));
      case CalendarViewPage.overview:
        unawaited(AppNavigator.switchToCalendarOverview(context));
      case CalendarViewPage.report:
        unawaited(AppNavigator.switchToCalendarReport(context));
      case CalendarViewPage.checks:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final hasEvents = context.select<CalendarBloc, bool>(
      (bloc) => switch (bloc.state) {
        CalendarPageLoaded(:final allEvents) => allEvents.isNotEmpty,
        _ => false,
      },
    );
    return BlocListener<ImportExportBloc, ImportExportState>(
      listener: _export.onState,
      child: Scaffold(
        backgroundColor: colorScheme.pageGround,
        // The body pads itself by the larger of the keyboard and the system
        // inset, so it must see the keyboard's.
        resizeToAvoidBottomInset: false,
        appBar: _buildBar(l10n, colorScheme, hasEvents),
        body: _buildEmpty(l10n),
      ),
    );
  }

  PreferredSizeWidget _buildBar(
    AppLocalizations l10n,
    ColorScheme colorScheme,
    bool hasEvents,
  ) {
    return AppBar(
      titleSpacing: CalendarViewMenu.titleSpacing,
      excludeHeaderSemantics: true,
      title: CalendarViewMenu(
        page: CalendarViewPage.checks,
        onPageSelected: _switchPage,
      ),
      toolbarHeight: AppBarMetrics.toolbarHeight,
      iconTheme: IconThemeData(
        size: AppBarMetrics.glyphSize,
        color: colorScheme.onSurface,
      ),
      actionsIconTheme: IconThemeData(
        size: AppBarMetrics.glyphSize,
        color: colorScheme.onSurface,
      ),
      backgroundColor: colorScheme.pageGround,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      actions: [
        AutomationId(
          identifier: SemanticsIds.checksAdd,
          child: IconButton(
            tooltip: l10n.calendarCheckAdd,
            iconSize: AppBarMetrics.glyphSize,
            icon: const Icon(Icons.add_rounded),
            // The editor arrives with S3; until then the button shows where
            // it lives, disabled in place.
            onPressed: null,
          ),
        ),
        CalendarOverflowMenu(
          identifier: SemanticsIds.checksMore,
          onAlerts: () => AppNavigator.toAlertsFromCalendar(context),
          onCategories: () => AppNavigator.toCalendarCategories(context),
          onExport: hasEvents ? _exportEvents : null,
          onGuide: () => AppNavigator.toCalendarGuide(context),
          onSettings: _openSettings,
        ),
      ],
    );
  }

  /// No check at all (`docs/calendar-checks-specs/pages.md` §2.7): what a
  /// check is, and the action that makes one.
  Widget _buildEmpty(AppLocalizations l10n) {
    return Semantics(
      container: true,
      identifier: SemanticsIds.checksBody,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.only(
              left: RowMetrics.groupInset,
              right: RowMetrics.groupInset,
              top: FormMetrics.bodyTop,
              bottom: FormMetrics.bodyBottom + _bottomClearance,
            ),
            sliver: SliverList.list(
              children: [
                Semantics(
                  identifier: SemanticsIds.checksEmpty,
                  child: FormCaption(
                    text: l10n.calendarCheckEmpty,
                    padding: FormMetrics.groupCaptionPadding,
                  ),
                ),
                const SizedBox(height: RowMetrics.groupGap),
                FormRowGroup(
                  trailingGap: false,
                  children: [
                    FormActionRow(
                      glyph: Icons.add_rounded,
                      label: l10n.calendarCheckAdd,
                      identifier: SemanticsIds.checksEmptyAdd,
                      // Wired with the + in S3.
                      onTap: null,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
