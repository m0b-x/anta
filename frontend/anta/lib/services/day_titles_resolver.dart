import 'package:flutter/painting.dart';

import '../constants/public_holidays.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_event.dart';
import '../models/day_bar.dart';
import '../models/partner_look.dart';
import 'day_bars_resolver.dart';

/// One event as a cell of the Mac Calendar's grid names it.
class DayTitle {
  const DayTitle({
    required this.event,
    required this.color,
    required this.missed,
    required this.hollow,
    required this.partnerLabel,
  });

  final CalendarEvent event;

  /// Unfaded, as `DayRailMark.color` is: the cell knows how strong a missed
  /// event's stripe and its ground are.
  final Color color;

  final bool missed;

  /// Drawn by its outline alone: a partner's event in the Outlined look.
  final bool hollow;

  /// "From {name}" on a partner's event, in every look; null on mine.
  final String? partnerLabel;
}

/// What stands in one day's cell under its number, whatever of it the row then
/// has room for.
class DayTitles {
  const DayTitles({this.holiday, this.titles = const [], this.bars = const []});

  static const DayTitles empty = DayTitles();

  /// The holiday's own name, where the bars only say that there is one.
  final String? holiday;

  /// In the order the events arrived in, the day column's.
  final List<DayTitle> titles;

  /// What keeps a bar at the cell's bottom: fasting and the day's money.
  final List<DayBar> bars;
}

/// Resolves what a cell with titles says of its day, beside [DayBarsResolver],
/// [DayRailResolver] and `CellTintResolver` and on their terms: pure and
/// cheap, one call a day, its output kept in the page's memo.
///
/// Unlike the bars it skips no event the day rail draws: in a cell with room
/// for names the rail repeats one and takes no place from it. The weekend has
/// no bar here, for the column already says it.
///
/// It does not cap: `CalendarTitleCell` decides how many titles its row holds
/// and counts the rest.
class DayTitlesResolver {
  const DayTitlesResolver({
    required this.look,
    required this.under,
    required this.l10n,
    required this.showHolidays,
  });

  /// An event's colour, whether it was missed, and whose it is: the bars' own
  /// rules.
  final EventDayBarProvider look;

  /// The bars under the titles.
  final DayBarsResolver under;

  final AppLocalizations l10n;
  final bool showHolidays;

  /// The arguments are those of [DayBarsResolver.defaults], and a page builds
  /// the two alike: a cell says the same of a day whether it draws titles or
  /// bars.
  factory DayTitlesResolver.defaults(
    AppLocalizations l10n, {
    CalendarMissedDisplay missedDisplay = CalendarMissedDisplay.faded,
    bool showHolidays = true,
    bool showFasting = true,
    bool showMoney = true,
    PartnerLook? partner,
  }) => DayTitlesResolver(
    look: EventDayBarProvider(
      missedDisplay: missedDisplay,
      partnerLabel: partner?.label(l10n),
      hollowPartners: partner?.outlined ?? false,
    ),
    under: DayBarsResolver(
      providers: [
        if (showFasting) FastingDayBarProvider(l10n),
        if (showMoney) MoneyDayBarProvider(l10n),
      ],
    ),
    l10n: l10n,
    showHolidays: showHolidays,
  );

  DayTitles resolve(DateTime day, List<CalendarEvent> events) {
    final holiday = showHolidays ? PublicHolidays.holidayOn(day) : null;
    final bars = under.resolve(day, events);
    if (events.isEmpty && holiday == null && bars.isEmpty) {
      return DayTitles.empty;
    }
    return DayTitles(
      holiday: holiday == null ? null : PublicHolidays.labelOf(holiday, l10n),
      titles: [
        for (final event in events)
          if (look.lookOf(event, day) case final drawn?)
            DayTitle(
              event: event,
              color: drawn.color,
              missed: drawn.missed,
              hollow: event.fromPartner && look.hollowPartners,
              partnerLabel: event.fromPartner ? look.partnerLabel : null,
            ),
      ],
      bars: bars,
    );
  }
}
