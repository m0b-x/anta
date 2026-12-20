import 'calendar_grid_filters.dart';
import 'calendar_view_links.dart';
import 'calendar_view_page.dart';

/// Every stored filter a link edit can rewrite, as the pages' own reads
/// decode them (§4.6 of `docs/calendar-linked-views-roadmap.md`): a page's
/// filter lives in one of these rows according to the links, so a planner
/// that is to keep what each page shows needs all of them at once.
///
/// - `grid`: `calendar_grid_filters` whole, layers and panel switch
///   included; none while the row is absent.
/// - `overview`: `calendar_overview_filters` as the Overview stores it
///   ([CalendarGridFilters.overviewStored]); null while the row is absent,
///   which is when `overviewLegacy` is still the Overview's filter.
/// - `overviewLegacy`: `calendar_overview_categories`, the old allowlist,
///   read for that and never written.
/// - `report`: `calendar_report_categories`, the Report's own list, which it
///   counts by while no filter link joins it.
typedef CalendarLinkFilters = ({
  CalendarGridFilters grid,
  CalendarGridFilters? overview,
  Set<String> overviewLegacy,
  Set<String> report,
});

/// One side of a filter group that a link edit forms: pages that were one
/// group before the edit and so showed one filter (§4.6). What the link
/// sheet offers under "Start with the filters of" (D10).
///
/// - `pages`: in [CalendarViewPage] order; the first names the side.
/// - `filters`: what the side showed, as narrowing axes — a Report alone as
///   the categories its list leaves out of mine.
typedef CalendarLinkSide = ({
  List<CalendarViewPage> pages,
  CalendarGridFilters filters,
});

/// What a link edit stores (`CalendarLinkEdit.plan`): the links, and each
/// filter row that has to change for no page to change what it shows but
/// by the Start-with pick (D19, D10). A row left null keeps what it holds,
/// so an edit that moves no filter writes the links alone.
///
/// `sides` lists the sides the edit joins while they differ, the choice the
/// link sheet asks for, and is empty otherwise; `startWith` is then the
/// first page of the side the plan took, and null while `sides` is empty.
typedef CalendarLinkPlan = ({
  CalendarViewLinks links,
  CalendarGridFilters? grid,
  CalendarGridFilters? overview,
  Set<String>? report,
  List<CalendarLinkSide> sides,
  CalendarViewPage? startWith,
});
