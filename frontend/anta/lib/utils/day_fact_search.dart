import '../constants/fasting_calendar.dart';
import '../constants/public_holidays.dart';
import '../l10n/app_localizations.dart';
import 'event_search_query.dart';

/// How a search query matches a day fact — a public holiday or a fasting
/// day — on every surface that lists them beside events: the Upcoming panel
/// and the overview. One grammar, so "easter" finds Easter on both.
abstract final class DayFactSearch {
  /// [day]'s holiday label, or `''` on a day that is no holiday.
  static String holidayLabelOf(DateTime day, AppLocalizations l10n) {
    final info = PublicHolidays.holidayOn(day);
    return info == null ? '' : PublicHolidays.labelOf(info, l10n);
  }

  /// Chrome every holiday surface renders but no holiday is named after: the
  /// row's own "Public holiday" subtitle, and the summary card's "Holidays"
  /// title. Folded once for a whole scan rather than once per day, then
  /// handed to [holidayMatches].
  static int holidayChrome(AppLocalizations l10n, EventSearchQuery query) =>
      query.maskOf(l10n.dayBarPublicHoliday) |
      query.maskOf(l10n.upcomingShowHolidays);

  /// Whether [day]'s holiday satisfies [query] — its terms against the
  /// holiday's label and [chrome] ([holidayChrome]), its date terms against
  /// the day itself.
  static bool holidayMatches(
    DateTime day,
    AppLocalizations l10n,
    EventSearchQuery query, {
    required int chrome,
  }) => query.satisfied(chrome | query.maskOf(holidayLabelOf(day, l10n)), day);

  /// Whether [day]'s fasting entries (across configured traditions) satisfy
  /// [query] — its terms against the displayed title (custom override or
  /// period name) and the regime subtitle, its date terms against the day
  /// itself. The masks accumulate across entries, so a two-term query can be
  /// answered by two different traditions on the same day.
  static bool fastingMatches(
    DateTime day,
    AppLocalizations l10n,
    EventSearchQuery query,
  ) {
    var mask = 0;
    for (final info in FastingCalendar.on(day)) {
      final style = FastingCalendar.styleOf(info.tradition);
      // The override **and** the computed name, never `??`. Mirroring the
      // display's fallback here is what made a period stop being searchable
      // the moment a user renamed it — the row is still that period.
      mask |= query.maskOf(style.titleOverride);
      mask |= query.maskOf(FastingCalendar.periodNameOf(info.period, l10n));
      mask |= query.maskOf(FastingCalendar.regimeNameOf(info.regime, l10n));
      // The summary card is titled with the tradition whenever the window
      // holds no single named period, so "Orthodox" is on screen and has to
      // be findable — it was folded nowhere before.
      mask |= query.maskOf(
        FastingCalendar.traditionNameOf(info.tradition, l10n),
      );
      // Rendered under every fasting row.
      mask |= query.maskOf(style.description);
      // Matched but never rendered: the other languages' names for the same
      // period, so "lent" finds Postul Paștelui and "orthodox" finds Ortodox.
      mask |= query.maskOf(FastingCalendar.searchKeywordsOf(info.period, l10n));
      mask |= query.maskOf(
        FastingCalendar.traditionKeywordsOf(info.tradition, l10n),
      );
      if (query.satisfied(mask, day)) return true;
    }
    return query.satisfied(mask, day);
  }
}
