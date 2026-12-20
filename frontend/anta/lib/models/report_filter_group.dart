import 'calendar_grid_filters.dart';
import 'calendar_view_page.dart';

/// What a Report in a filter group counts its categories by
/// (`docs/calendar-linked-views-roadmap.md` §4.2, §4.4): the group's `owner`
/// and the owner's stored filter, read in the Report's one settings
/// statement. A model, as [CalendarGridFilters] is, so the bloc keeps one
/// field for it.
///
/// `filters` is null only while the Overview owns the group and its row is
/// absent: its old allowlist, `legacyCategoryIds`, is then the group's, and
/// is converted where the catalogue is known (`CategoryAllowlist.hiddenOf`),
/// which the settings never wait for.
typedef ReportFilterGroup = ({
  CalendarViewPage owner,
  CalendarGridFilters? filters,
  Set<String> legacyCategoryIds,
});
