import '../constants/calendar_colors.dart';
import '../constants/fasting_calendar.dart';
import '../constants/public_holidays.dart';
import '../l10n/app_localizations.dart';
import '../models/agenda_day_list.dart';
import '../models/fasting_appearance.dart';
import '../services/day_summary_resolver.dart';
import '../widgets/agenda_day_list_rows.dart';
import '../widgets/agenda_list_view.dart';
import 'calendar_filter_summary.dart';
import 'day_fact_search.dart';
import 'event_agenda.dart';
import 'event_search_query.dart';

/// A day fact the overview lists beside its events: a public holiday or a
/// fast's run (`docs/calendar-overview-layers-roadmap.md` §4.3).
class OverviewDayFact {
  /// The row, its [AgendaDayListEntry.dayFactKey] set; its day is the day it
  /// is listed on.
  final AgendaDayListEntry entry;

  /// The fact's true extent: a holiday's own day, or a fast's whole run —
  /// which may reach outside the window it was listed in, so a fast already
  /// running when the period opens still reads as its full length.
  final DateTime first;
  final DateTime last;

  /// What One per event folds the fact under: a holiday by its label
  /// (`'holiday:<label>'`), a fast by its tradition and period
  /// (`'fasting:<tradition>:<period>'`).
  final String foldKey;

  const OverviewDayFact({
    required this.entry,
    required this.first,
    required this.last,
    required this.foldKey,
  });
}

/// The overview's day facts, resolved from the static probes alone —
/// [PublicHolidays], [FastingCalendar] and [EventAgenda.fastingRunsInRange] —
/// never an event, a service or the wall clock, so every product here is a
/// pure function of its inputs and the configured facades.
abstract final class OverviewDayFacts {
  /// The One per event section ids, outside every category id's grammar.
  static const String holidaysGroupId = 'fact:holiday';
  static const String fastingGroupId = 'fact:fasting';

  /// The `DaySummaryEntry` key of a holiday row.
  static const String _holidayKey = 'holiday';

  /// Facts listed in [from]..[to] (date-only UTC, inclusive, a window of at
  /// most [EventAgenda.maxRangeDays]), ascending by day; on one day the
  /// holiday first, then the fasts in [FastingTradition] order.
  ///
  /// A fast is one row per run and the weekly rule is never listed (D3): the
  /// Wednesday and Friday days would add about a hundred rows a year. A run
  /// is listed once — in the window where it begins, or, when it was already
  /// running as the period opened, in the window that holds its first marked
  /// day on or after [periodStart], on that day. That window need not open
  /// the period: a fast the personal schedule thinned to one weekday may
  /// mark nothing in a short opening window, and was then listed nowhere
  /// (layers record §4.3). A run that began inside the period before [from]
  /// was listed where it began.
  static List<OverviewDayFact> inRange({
    required DateTime from,
    required DateTime to,
    required DateTime periodStart,
    required bool holidays,
    required bool fasting,
    required AppLocalizations l10n,
    EventSearchQuery query = EventSearchQuery.empty,
  }) {
    final facts = <OverviewDayFact>[];
    if (holidays) {
      final chrome = query.isEmpty
          ? 0
          : DayFactSearch.holidayChrome(l10n, query);
      for (final day in EventAgenda.holidayDaysInRange(from: from, to: to)) {
        if (query.isNotEmpty &&
            !DayFactSearch.holidayMatches(day, l10n, query, chrome: chrome)) {
          continue;
        }
        final entry = _holidayEntry(day, l10n);
        if (entry == null) continue;
        facts.add(
          OverviewDayFact(
            entry: entry,
            first: day,
            last: day,
            foldKey: '$_holidayKey:${entry.title}',
          ),
        );
      }
    }
    if (fasting) {
      final provider = FastingSummaryProvider(l10n);
      final dayFilter = query.isEmpty
          ? null
          : (DateTime day) => DayFactSearch.fastingMatches(day, l10n, query);
      final runs = EventAgenda.fastingRunsInRange(
        from: from,
        to: to,
        dayFilter: dayFilter,
      );
      for (final run in runs) {
        if (run.period.isWeeklyRule) continue;
        if (run.start.isBefore(from) &&
            (!run.start.isBefore(periodStart) ||
                _marksBefore(run, periodStart, from, dayFilter))) {
          continue;
        }
        final entry = _runEntry(provider, run, l10n);
        if (entry == null) continue;
        facts.add(
          OverviewDayFact(
            entry: entry,
            first: run.start,
            last: run.end,
            foldKey: '${entry.dayFactKey}:${run.period.name}',
          ),
        );
      }
    }
    // `List.sort` is not stable, so the insertion order breaks the last tie.
    final ordered = facts.indexed.toList()
      ..sort((a, b) {
        final byDay = a.$2.entry.day.compareTo(b.$2.entry.day);
        if (byDay != 0) return byDay;
        final byRank = _rankOf(a.$2.entry).compareTo(_rankOf(b.$2.entry));
        return byRank != 0 ? byRank : a.$1.compareTo(b.$1);
      });
    return [for (final (_, fact) in ordered) fact];
  }

  /// The picked day's rows: the holiday, then one row per `FastingInfo` on
  /// the day — its title and regime, the weekly rule included, since picking
  /// a day is how its rule is read.
  static List<AgendaDayListEntry> onDay(
    DateTime day, {
    required bool holidays,
    required bool fasting,
    required AppLocalizations l10n,
    EventSearchQuery query = EventSearchQuery.empty,
  }) {
    final entries = <AgendaDayListEntry>[];
    if (holidays && _holidayMatches(day, l10n, query)) {
      final entry = _holidayEntry(day, l10n);
      if (entry != null) entries.add(entry);
    }
    if (fasting &&
        (query.isEmpty || DayFactSearch.fastingMatches(day, l10n, query))) {
      for (final entry in FastingSummaryProvider(
        l10n,
      ).summaryFor(day, const [])) {
        entries.add(
          AgendaDayListEntry(
            day: day,
            icon: entry.icon,
            color: entry.color,
            title: entry.title,
            subtitle: entry.subtitle,
            dayFactKey: entry.key,
          ),
        );
      }
    }
    return entries;
  }

  /// The month grid's marks for [month], bit `day - 1`: the holiday days,
  /// and every fasting day — the weekly rule included, since the grid is
  /// where those days are shown.
  static ({int holidays, int fasting}) masksOf(
    DateTime month, {
    required bool holidays,
    required bool fasting,
    required AppLocalizations l10n,
    EventSearchQuery query = EventSearchQuery.empty,
  }) {
    var holidayMask = 0;
    var fastingMask = 0;
    final markFasting = fasting && FastingCalendar.isEnabled;
    if (!holidays && !markFasting) return (holidays: 0, fasting: 0);
    final chrome = holidays && query.isNotEmpty
        ? DayFactSearch.holidayChrome(l10n, query)
        : 0;
    final length = DateTime.utc(month.year, month.month + 1, 0).day;
    for (var date = 1; date <= length; date++) {
      final day = DateTime.utc(month.year, month.month, date);
      final bit = 1 << (date - 1);
      if (holidays &&
          PublicHolidays.isHoliday(day) &&
          (query.isEmpty ||
              DayFactSearch.holidayMatches(day, l10n, query, chrome: chrome))) {
        holidayMask |= bit;
      }
      if (markFasting &&
          FastingCalendar.isFastingDay(day) &&
          (query.isEmpty || DayFactSearch.fastingMatches(day, l10n, query))) {
        fastingMask |= bit;
      }
    }
    return (holidays: holidayMask, fasting: fastingMask);
  }

  /// The two trailing sections of One per event (§4.5): "Holidays", then
  /// "Fasting", one row per [OverviewDayFact.foldKey] — how often it falls
  /// in the period, its first day to its last, never a missed count. Rows go
  /// by their first day, or by their last, newest first, under
  /// [newestFirst]; a section with no row is absent.
  static List<AgendaDayListRow> foldRows(
    List<OverviewDayFact> facts, {
    required bool newestFirst,
    required AppLocalizations l10n,
  }) {
    final holidayFolds = <String, _FactFold>{};
    final fastingFolds = <String, _FactFold>{};
    for (final fact in facts) {
      final folds = fact.entry.dayFactKey == _holidayKey
          ? holidayFolds
          : fastingFolds;
      (folds[fact.foldKey] ??= _FactFold(fact)).add(fact);
    }
    final rows = <AgendaDayListRow>[];
    void section(
      Map<String, _FactFold> folds, {
      required String id,
      required String label,
      required String Function(int count) countLabel,
    }) {
      if (folds.isEmpty) return;
      final group = folds.values.toList()
        ..sort((a, b) {
          final lead = newestFirst
              ? b.last.compareTo(a.last)
              : a.first.compareTo(b.first);
          if (lead != 0) return lead;
          final byTitle = a.titleFold.compareTo(b.titleFold);
          return byTitle != 0 ? byTitle : a.key.compareTo(b.key);
        });
      rows.add(
        AgendaDayListCategoryRow(
          categoryId: id,
          label: label,
          eventCount: group.length,
          countLabel: countLabel(group.length),
        ),
      );
      for (final fold in group) {
        rows.add(
          AgendaDayListEventRow(
            entry: fold.entry,
            count: fold.count,
            missed: 0,
            first: fold.first,
            last: fold.last,
          ),
        );
      }
    }

    section(
      holidayFolds,
      id: holidaysGroupId,
      label: l10n.upcomingShowHolidays,
      countLabel: l10n.upcomingHolidayCount,
    );
    section(
      fastingFolds,
      id: fastingGroupId,
      label: l10n.upcomingShowFasting,
      countLabel: l10n.overviewFastCount,
    );
    return rows;
  }

  static bool _holidayMatches(
    DateTime day,
    AppLocalizations l10n,
    EventSearchQuery query,
  ) {
    if (query.isEmpty) return true;
    return DayFactSearch.holidayMatches(
      day,
      l10n,
      query,
      chrome: DayFactSearch.holidayChrome(l10n, query),
    );
  }

  static AgendaDayListEntry? _holidayEntry(
    DateTime day,
    AppLocalizations l10n,
  ) {
    final info = PublicHolidays.holidayOn(day);
    if (info == null) return null;
    return AgendaDayListEntry(
      day: day,
      icon: CalendarFilterSummary.holidayIcon,
      color: CalendarColors.publicHoliday,
      // Carries the "(observed)" suffix for a substitute day.
      title: PublicHolidays.labelOf(info, l10n),
      subtitle: l10n.dayBarPublicHoliday,
      dayFactKey: _holidayKey,
    );
  }

  /// [run]'s row: its tradition's entry on the run's day as the day panel
  /// draws it — the title override included — captioned with the run's span
  /// through [AgendaListView.fastingRunCaption], the Upcoming panel's rule.
  static AgendaDayListEntry? _runEntry(
    FastingSummaryProvider provider,
    FastingRun run,
    AppLocalizations l10n,
  ) {
    final key = 'fasting:${run.tradition.name}';
    for (final entry in provider.summaryFor(run.day, const [])) {
      if (entry.key != key) continue;
      return AgendaDayListEntry(
        day: run.day,
        icon: entry.icon,
        color: entry.color,
        title: entry.title,
        subtitle: AgendaListView.fastingRunCaption(l10n, run) ?? entry.subtitle,
        dayFactKey: key,
      );
    }
    return null;
  }

  /// Whether [run], already running as the period opened, marks a day in
  /// [periodStart]..[from] − 1 under [dayFilter] — then an earlier window
  /// listed it. The walk stops at the first such day, and a run that spans
  /// the period's start leaves no gap longer than its period's bridge, so
  /// it costs a handful of probes.
  static bool _marksBefore(
    FastingRun run,
    DateTime periodStart,
    DateTime from,
    bool Function(DateTime day)? dayFilter,
  ) {
    for (
      var day = periodStart;
      day.isBefore(from);
      day = DateTime.utc(day.year, day.month, day.day + 1)
    ) {
      if (dayFilter != null && !dayFilter(day)) continue;
      for (final info in FastingCalendar.on(day)) {
        if (info.tradition == run.tradition && info.period == run.period) {
          return true;
        }
      }
    }
    return false;
  }

  /// A day's order: the holiday, then the fasts by tradition.
  static int _rankOf(AgendaDayListEntry entry) {
    final key = entry.dayFactKey;
    if (key == _holidayKey) return 0;
    for (final tradition in FastingTradition.values) {
      if (key == 'fasting:${tradition.name}') return 1 + tradition.index;
    }
    return 1 + FastingTradition.values.length;
  }
}

/// One fact folded over the period, the event fold's twin.
class _FactFold {
  AgendaDayListEntry entry;
  final String key;
  DateTime first;
  DateTime last;
  int count = 0;

  _FactFold(OverviewDayFact fact)
    : entry = fact.entry,
      key = fact.foldKey,
      first = fact.first,
      last = fact.last;

  String get titleFold => entry.title.toLowerCase();

  void add(OverviewDayFact next) {
    count++;
    if (next.first.isBefore(first)) {
      first = next.first;
      entry = next.entry;
    }
    if (next.last.isAfter(last)) last = next.last;
  }
}
