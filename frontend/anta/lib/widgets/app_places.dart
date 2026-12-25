import 'package:material_ui/material_ui.dart';

import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/nav_destination.dart';
import '../services/app_navigator.dart';

/// The labels the places are listed under.
enum AppPlaceGroup {
  calendar,
  notes;

  String label(AppLocalizations l10n) => switch (this) {
    AppPlaceGroup.calendar => l10n.calendar,
    AppPlaceGroup.notes => l10n.notes,
  };
}

/// The app's places in order, the one list the phone's drawer and the Mac's
/// sidebar both read, so neither gains a place the other forgets.
enum AppPlace {
  calendar(
    group: AppPlaceGroup.calendar,
    kind: NavDestinationKind.calendar,
    icon: Icons.calendar_month_rounded,
    drawerId: SemanticsIds.drawerCalendar,
    sidebarId: SemanticsIds.sidebarCalendar,
    open: AppNavigator.toCalendar,
  ),
  overview(
    group: AppPlaceGroup.calendar,
    kind: NavDestinationKind.calendarOverview,
    icon: Icons.grid_view_rounded,
    drawerId: SemanticsIds.drawerCalendarOverview,
    sidebarId: SemanticsIds.sidebarCalendarOverview,
    open: AppNavigator.toCalendarOverview,
  ),
  report(
    group: AppPlaceGroup.calendar,
    kind: NavDestinationKind.calendarReport,
    icon: Icons.bar_chart_rounded,
    drawerId: SemanticsIds.drawerCalendarReport,
    sidebarId: SemanticsIds.sidebarCalendarReport,
    open: AppNavigator.toCalendarReport,
  ),
  checks(
    group: AppPlaceGroup.calendar,
    kind: NavDestinationKind.calendarChecks,
    icon: Icons.fact_check_rounded,
    drawerId: SemanticsIds.drawerCalendarChecks,
    sidebarId: SemanticsIds.sidebarCalendarChecks,
    open: AppNavigator.toCalendarChecks,
  ),
  categories(
    group: AppPlaceGroup.calendar,
    kind: NavDestinationKind.calendarCategories,
    icon: Icons.category_rounded,
    drawerId: SemanticsIds.drawerCalendarCategories,
    sidebarId: SemanticsIds.sidebarCalendarCategories,
    open: AppNavigator.toCalendarCategories,
  ),
  alerts(
    group: AppPlaceGroup.calendar,
    kind: NavDestinationKind.alerts,
    icon: Icons.notifications_active_rounded,
    drawerId: SemanticsIds.drawerAlerts,
    sidebarId: SemanticsIds.sidebarAlerts,
    open: AppNavigator.toAlerts,
  ),
  allNotes(
    group: AppPlaceGroup.notes,
    kind: NavDestinationKind.allNotes,
    icon: Icons.description_rounded,
    sidebarId: SemanticsIds.sidebarAllNotes,
    open: AppNavigator.toAllNotes,
  ),
  recent(
    group: AppPlaceGroup.notes,
    kind: NavDestinationKind.recentNotes,
    icon: Icons.schedule_rounded,
    sidebarId: SemanticsIds.sidebarRecent,
    open: AppNavigator.toRecentNotes,
  ),
  counters(
    group: AppPlaceGroup.notes,
    kind: NavDestinationKind.counterManagement,
    icon: Icons.pin_rounded,
    drawerId: SemanticsIds.drawerCounters,
    sidebarId: SemanticsIds.sidebarCounters,
    open: AppNavigator.toCounterManagement,
  ),
  charts(
    group: AppPlaceGroup.notes,
    kind: NavDestinationKind.charts,
    icon: Icons.show_chart_rounded,
    drawerId: SemanticsIds.drawerCharts,
    sidebarId: SemanticsIds.sidebarCharts,
    open: AppNavigator.toCharts,
  );

  const AppPlace({
    required this.group,
    required this.kind,
    required this.icon,
    this.drawerId,
    required this.sidebarId,
    required this.open,
  });

  final AppPlaceGroup group;
  final NavDestinationKind kind;
  final IconData icon;

  /// Null for the two note lists, whose rows on the phone are the root
  /// browser's and not the drawer's.
  final String? drawerId;
  final String sidebarId;
  final Future<void> Function(BuildContext context) open;

  String title(AppLocalizations l10n) => switch (this) {
    AppPlace.calendar => l10n.calendar,
    AppPlace.overview => l10n.calendarOverview,
    AppPlace.report => l10n.reportTitle,
    AppPlace.checks => l10n.calendarChecks,
    AppPlace.categories => l10n.calendarCategories,
    AppPlace.alerts => l10n.alertsTitle,
    AppPlace.allNotes => l10n.allNotes,
    AppPlace.recent => l10n.recent,
    AppPlace.counters => l10n.counterSettings,
    AppPlace.charts => l10n.charts,
  };

  /// The drawer row's second line, which a sidebar row has no room for.
  String? drawerSubtitle(AppLocalizations l10n) => switch (this) {
    AppPlace.calendar => l10n.calendarDesc,
    AppPlace.overview => l10n.calendarOverviewDesc,
    AppPlace.report => l10n.calendarReportRowDesc,
    AppPlace.checks => l10n.calendarChecksRowDesc,
    AppPlace.categories => l10n.calendarCategoriesRowDesc,
    AppPlace.alerts => l10n.alertsRowDesc,
    AppPlace.allNotes || AppPlace.recent => null,
    // The hub's one-line subtitle: the page's own wraps to an 80 dp row and
    // pushes About below the fold on 360 × 780.
    AppPlace.counters => l10n.settingsRowCountersDesc,
    AppPlace.charts => l10n.chartsRowDesc,
  };
}
