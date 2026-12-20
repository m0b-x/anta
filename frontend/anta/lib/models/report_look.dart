import 'overview_period.dart';

/// What the overview hands the report when its view menu opens it: the
/// period it shows and its allowlist (D35). Carried in process for one
/// visit, never persisted and never a notifier — the report is pushed with
/// it as a constructor argument. A model, so the report's bloc never imports
/// the navigator (D36.10).
///
/// A part the two pages share through a link is not handed
/// (`docs/calendar-linked-views-roadmap.md` D26): no period when they share
/// one — the report keeps its own and follows the shared date on its own
/// scale — and no categories when they share a filter, or while the
/// overview cannot say its list yet; the report then counts its own, its
/// group's in a filter group. A look with neither part is no look.
typedef ReportLook = ({OverviewPeriod? period, Set<String>? categoryIds});
