import 'package:flutter/painting.dart';

import '../constants/calendar_categories.dart';
import '../constants/calendar_colors.dart';
import '../constants/calendar_weekend.dart';
import '../constants/event_presence.dart';
import '../constants/fasting_calendar.dart';
import '../constants/public_holidays.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_event.dart';
import '../models/day_bar.dart';
import '../models/fasting_appearance.dart';
import '../models/partner_look.dart';
import 'day_rail_resolver.dart';
import 'resolver_chain.dart';
import 'note_money_ledger_service.dart';

/// Contract for anything that contributes bars to a calendar day cell.
///
/// Providers must be pure & cheap: [barsFor] is called by `TableCalendar`'s
/// `markerBuilder` for every visible cell on every rebuild. Avoid I/O,
/// allocations beyond what is needed, and do not call BLoCs from here.
abstract interface class DayBarProvider {
  Iterable<DayBar> barsFor(DateTime day, List<CalendarEvent> events);
}

/// Emits a weekend bar for Saturday/Sunday.
class WeekendDayBarProvider implements DayBarProvider {
  final AppLocalizations l10n;

  const WeekendDayBarProvider(this.l10n);

  @override
  Iterable<DayBar> barsFor(DateTime day, List<CalendarEvent> events) {
    if (!CalendarWeekend.isWeekend(day)) return const [];
    return [
      DayBar(
        key: 'weekend',
        color: CalendarColors.weekend,
        priority: 250,
        semanticLabel: l10n.dayBarWeekend,
      ),
    ];
  }
}

/// Emits a public-holiday bar when the date matches `PublicHolidays`.
class PublicHolidayDayBarProvider implements DayBarProvider {
  final AppLocalizations l10n;

  const PublicHolidayDayBarProvider(this.l10n);

  @override
  Iterable<DayBar> barsFor(DateTime day, List<CalendarEvent> events) {
    if (!PublicHolidays.isHoliday(day)) return const [];
    return [
      DayBar(
        key: 'holiday',
        color: CalendarColors.publicHoliday,
        priority: 150,
        semanticLabel: l10n.dayBarPublicHoliday,
      ),
    ];
  }
}

/// Emits one bar per tradition whose configured grid style is
/// [FastingDisplayStyle.bar], in that tradition's colour and at its
/// configured placement. Traditions using another style contribute nothing
/// here (the cell wash and the bold number are the day cell's job), which is
/// why the check is per tradition rather than a single global gate.
class FastingDayBarProvider implements DayBarProvider {
  final AppLocalizations l10n;

  /// Where the days and their look are read from; null reads the configured
  /// [FastingCalendar]. The guide's fasting card passes its own.
  final FastingLookup? lookup;

  const FastingDayBarProvider(this.l10n, {this.lookup});

  @override
  Iterable<DayBar> barsFor(DateTime day, List<CalendarEvent> events) {
    final source = lookup ?? FastingLookup.facade;
    final infos = source.on(day);
    if (infos.isEmpty) return const [];
    final bars = <DayBar>[];
    for (final info in infos) {
      final style = source.styleOf(info.tradition);
      if (style.style != FastingDisplayStyle.bar) continue;
      bars.add(
        DayBar(
          key: 'fasting:${info.tradition.name}',
          color: style.colorOr(CalendarColors.fasting),
          priority: style.priority,
          semanticLabel:
              style.titleOverride ??
              FastingCalendar.periodNameOf(info.period, l10n),
        ),
      );
    }
    return bars;
  }
}

/// Emits one bar per event on the day.
///
/// Each bar is colored by the event's explicit color override (falling back
/// to its category color) and ordered by the event's priority: P1 sorts
/// highest in the stack and wins the day cell's limited bar slots. The bar
/// [DayBar.priority] stays in `0..kMaxEventPriority-1`, which is below the
/// contextual holiday/weekend bands so events stay dominant.
///
/// This is the one hook with the full `(event, day)` key, so it is also where
/// presence (**v26**) is applied: a missed occurrence of a tracked event is
/// either dimmed or skipped entirely, per [missedDisplay]. Skipping happens
/// **before** the bar is added, so a hidden bar never consumes one of the
/// cell's `maxDayBars` slots. Both branches cost two static map probes, which
/// keeps the provider contract (pure & cheap, called for every visible cell
/// on every rebuild) intact.
///
/// When the day-cell rail is on, an event the rail already shows is skipped
/// here: each channel then means one thing (rail = recurring commitments and
/// whether they were kept; bars = everything else on the day), and the freed
/// `maxDayBars` slots go to the events nothing else renders. Membership comes
/// from the single shared [eventInDayRail] predicate — never a second copy, or
/// the two channels could disagree and drop an event from the grid entirely.
/// [railActive] defaults to `false`, so with the rail off the bars are exactly
/// what they always were: turning the rail off never silently hides an event.
class EventDayBarProvider implements DayBarProvider {
  final CalendarMissedDisplay missedDisplay;
  final bool railActive;

  /// Where presence is read from; null reads `EventPresence.isMissed`. The
  /// guide's practice calendar keeps its marks in memory and passes its own.
  final bool Function(CalendarEvent event, DateTime dayUtc)? isMissed;

  /// "From {name}", after a partner's title in the strip's label, so the
  /// cell says whose a bar is in every look; null leaves the title alone.
  final String? partnerLabel;

  /// Whether a partner's bars are drawn hollow — the Outlined look.
  final bool hollowPartners;

  const EventDayBarProvider({
    this.missedDisplay = CalendarMissedDisplay.faded,
    this.railActive = false,
    this.isMissed,
    this.partnerLabel,
    this.hollowPartners = false,
  });

  @override
  Iterable<DayBar> barsFor(DateTime day, List<CalendarEvent> events) {
    if (events.isEmpty) return const [];
    // Same-day order comes from the one shared comparator, exactly as the
    // day summary does — otherwise equal-priority stripes fall back to the
    // resolver's key tie-break (`event:<uuid>`) and the grid disagrees with
    // the panel about which event is on top. `events` already arrives
    // sorted by `EventAgenda.compareWithinDay`: `CalendarBloc.eventsForDay`
    // sorts once when a day's memo entry is built (3.3), so this trusts that
    // order instead of copying and re-sorting on every cell, every frame.
    final bars = <DayBar>[];
    for (final event in events) {
      if (railActive && eventInDayRail(event)) continue;
      final look = lookOf(event, day);
      if (look == null) continue;
      bars.add(
        barOf(
          key: event.barKey,
          color: look.missed
              ? look.color.withValues(alpha: CalendarColors.missedEventAlpha)
              : look.color,
          priority: event.priority - kMinEventPriority,
          title: event.title,
          fromPartner: event.fromPartner,
        ),
      );
    }
    return bars;
  }

  /// The colour [event] is drawn in on [day], at full strength, and whether
  /// it was missed; null when it was and such a day draws nothing. Public for
  /// `DayTitlesResolver`: a cell of the Mac's grid names an event by the rule
  /// that gives it a bar in a narrower one.
  ({Color color, bool missed})? lookOf(CalendarEvent event, DateTime day) {
    final missed =
        EventPresence.appliesTo(event) &&
        (isMissed ?? EventPresence.isMissed)(event, day);
    if (missed && missedDisplay == CalendarMissedDisplay.hidden) return null;
    return (
      color: event.colorValue != null
          ? Color(event.colorValue!)
          : CalendarCategories.resolve(event.categoryId).color,
      missed: missed,
    );
  }

  /// One occurrence's bar, a partner's labelled "{title}, From {name}" and
  /// drawn hollow under the Outlined look. Public because the overview's
  /// month grid folds pre-resolved entries rather than events, and must say
  /// whose a bar is by this same rule, not a copy of it.
  DayBar barOf({
    required String key,
    required Color color,
    required int priority,
    required String title,
    required bool fromPartner,
  }) {
    final label = partnerLabel;
    return DayBar(
      key: key,
      color: color,
      priority: priority,
      semanticLabel: fromPartner && label != null ? '$title, $label' : title,
      hollow: fromPartner && hollowPartners,
    );
  }
}

/// Emits a single money bar when calendar-linked notes attribute a
/// non-zero net ledger change to the day.
///
/// Attribution rule: an event contributes its linked note's `net` only on
/// the UTC date of its `startDate`, so recurring occurrences can never
/// double-count a note; notes are additionally deduplicated per day. Reads
/// the [NoteMoneyLedgerService] cache synchronously — no data means no bar.
class MoneyDayBarProvider implements DayBarProvider {
  final AppLocalizations l10n;

  const MoneyDayBarProvider(this.l10n);

  @override
  Iterable<DayBar> barsFor(DateTime day, List<CalendarEvent> events) {
    if (events.isEmpty) return const [];
    final service = NoteMoneyLedgerService.instanceOrNull;
    if (service == null) return const [];
    final key = DateTime.utc(day.year, day.month, day.day);
    var sum = 0;
    Set<String>? seen;
    for (final event in events) {
      final noteId = event.noteId;
      if (noteId == null) continue;
      // Re-derive the start date's UTC day via epoch milliseconds so the
      // key matches `CalendarEventService._dateOnlyUtc` in every timezone.
      final startUtc = DateTime.fromMillisecondsSinceEpoch(
        event.startDate.millisecondsSinceEpoch,
        isUtc: true,
      );
      if (DateTime.utc(startUtc.year, startUtc.month, startUtc.day) != key) {
        continue;
      }
      // The rule before the dedup: an event of mine that may not count a
      // partner's note must not take the note's place from the partner's
      // own event on the same day.
      final ledger = service.ledgerForEvent(event);
      if (ledger == null) continue;
      seen ??= <String>{};
      if (!seen.add(noteId)) continue;
      sum += ledger.net;
    }
    if (sum == 0) return const [];
    return [
      DayBar(
        key: 'money',
        color: sum > 0
            ? CalendarColors.moneyPositive
            : CalendarColors.moneyNegative,
        priority: 90,
        semanticLabel: l10n.moneyDaySummaryTitle(service.formatNetSigned(sum)),
      ),
    ];
  }
}

/// Chains a list of [DayBarProvider]s and returns a sorted, deduplicated
/// list of bars for a given day.
///
/// To add a new bar type, implement [DayBarProvider] and pass it into the
/// constructor — no other call sites need to change.
///
/// Note: this resolver does **not** cap the returned list. The
/// [CalendarDayBars] widget decides how many bars to render and renders a
/// "+N" overflow indicator for the remainder, controlled by the user's
/// `calendarMaxDayBars` setting.
class DayBarsResolver {
  final List<DayBarProvider> providers;

  const DayBarsResolver({required this.providers});

  /// Default resolver bundling weekend + public holiday + event categories.
  ///
  /// The three layer flags **compose the provider list** rather than gating
  /// anything downstream: a layer turned off is a provider that was never
  /// built, so the bar it would have emitted costs nothing to leave out. They
  /// come from `CalendarGridFilters`, and the day panel's
  /// `DaySummaryResolver.defaults` takes the same three, so an annotation
  /// hidden on the grid is hidden in the panel too. [fastingLookup] reaches
  /// the fasting provider; null is the configured `FastingCalendar`.
  /// [partner] is the page's look for a partner's events; null draws them
  /// as mine and labels them by title alone.
  factory DayBarsResolver.defaults(
    AppLocalizations l10n, {
    CalendarMissedDisplay missedDisplay = CalendarMissedDisplay.faded,
    bool railActive = false,
    bool showHolidays = true,
    bool showFasting = true,
    bool showMoney = true,
    bool Function(CalendarEvent event, DateTime dayUtc)? isMissed,
    FastingLookup? fastingLookup,
    PartnerLook? partner,
  }) {
    return DayBarsResolver(
      providers: [
        EventDayBarProvider(
          missedDisplay: missedDisplay,
          railActive: railActive,
          isMissed: isMissed,
          partnerLabel: partner?.label(l10n),
          hollowPartners: partner?.outlined ?? false,
        ),
        if (showHolidays) PublicHolidayDayBarProvider(l10n),
        if (showFasting) FastingDayBarProvider(l10n, lookup: fastingLookup),
        WeekendDayBarProvider(l10n),
        if (showMoney) MoneyDayBarProvider(l10n),
      ],
    );
  }

  List<DayBar> resolve(DateTime day, List<CalendarEvent> events) =>
      resolveChain(providers.map((p) => p.barsFor(day, events)));
}
