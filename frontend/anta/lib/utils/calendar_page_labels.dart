import 'package:material_ui/material_ui.dart';

import '../l10n/app_localizations.dart';
import '../models/calendar_view_links.dart';
import '../models/calendar_view_page.dart';

/// How the calendar's pages and their links are named, the one definition:
/// the view menu's title and rows, the link sheet and Linked views read it,
/// so a link never names a page otherwise than the menu does.
abstract final class CalendarPageLabels {
  static String pageLabel(AppLocalizations l10n, CalendarViewPage page) =>
      switch (page) {
        CalendarViewPage.calendar => l10n.calendar,
        CalendarViewPage.overview => l10n.calendarOverview,
        CalendarViewPage.report => l10n.reportTitle,
        CalendarViewPage.checks => l10n.calendarChecks,
      };

  static IconData pageIcon(CalendarViewPage page) => switch (page) {
    CalendarViewPage.calendar => Icons.calendar_month_rounded,
    CalendarViewPage.overview => Icons.grid_view_rounded,
    CalendarViewPage.report => Icons.bar_chart_rounded,
    CalendarViewPage.checks => Icons.fact_check_rounded,
  };

  /// [pages] named in a line: one alone, the last two joined by `linkPair`
  /// and any before them by ", " — "Calendar, Overview and Report".
  static String pageNames(AppLocalizations l10n, List<CalendarViewPage> pages) {
    final names = [for (final page in pages) pageLabel(l10n, page)];
    if (names.length < 2) return names.join();
    final last = l10n.linkPair(names[names.length - 2], names.last);
    return [...names.take(names.length - 2), last].join(', ');
  }

  /// What a link shares, as a link row's second line.
  static String partsLabel(AppLocalizations l10n, CalendarViewLink link) =>
      link.filters && link.period
      ? l10n.linkPartsBoth
      : link.filters
      ? l10n.linkPartFilters
      : l10n.linkPartPeriod;
}
