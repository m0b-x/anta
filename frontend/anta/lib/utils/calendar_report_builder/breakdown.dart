part of '../calendar_report_builder.dart';

/// [CalendarReportBuilder.breakdownUnits] (D5): Day while the span fits the
/// chart's day columns, Week once it is longer than a week, Month once it
/// touches two calendar months.
Set<ReportTrendUnit> _breakdownUnits(DateRange span) {
  final days = span.end.difference(span.start).inDays + 1;
  return Set.unmodifiable({
    if (days <= ReportMetrics.trendDayUnitMaxDays) ReportTrendUnit.day,
    if (days > DateTime.daysPerWeek) ReportTrendUnit.week,
    if (span.start.year != span.end.year || span.start.month != span.end.month)
      ReportTrendUnit.month,
  });
}

/// [CalendarReportBuilder.foldBreakdown]: one walk of the settled samples —
/// scope, then period, then counted or ahead — and then
/// [CalendarReportBuilder.foldTotals] per period, per part and once over the
/// counted range, so no number here is counted by a rule of its own.
ReportBreakdown _foldBreakdown(
  ReportInput input,
  ReportScope scope,
  ReportTrendUnit unit,
) {
  final span = input.span;
  final today = input.today;
  final events = input.events;
  assert(
    CalendarReportBuilder._isDateOnly(span.start) &&
        CalendarReportBuilder._isDateOnly(span.end) &&
        CalendarReportBuilder._isDateOnly(today),
    'foldBreakdown requires a date-only UTC span and today',
  );
  assert(
    input.samples.every((s) => CalendarReportBuilder._isDateOnly(s.day)),
    'foldBreakdown requires date-only UTC sample days',
  );
  // The tense, the counted range and the counted / ahead split are fold's
  // own: a detail that drew the line elsewhere would disagree with its card.
  final tense = CalendarReport.tenseOf(span: span, today: today);
  final countedTo = CalendarReport.countedToOf(span: span, today: today);
  final DateRange counted = (start: span.start, end: countedTo);
  final DateRange? aheadRange =
      tense == ReportTense.current && today.isBefore(span.end)
      ? (start: CalendarReportBuilder._addDays(today, 1), end: span.end)
      : null;
  final samples = CalendarReportBuilder._settled(
    input.samples,
    today,
    graded: tense != ReportTense.future,
  );

  String categoryOf(CalendarEvent event) =>
      CalendarReportBuilder._categoryOf(input, event);

  bool eventInScope(CalendarEvent event) => switch (scope) {
    ReportScopeAll() || ReportScopeTag() => true,
    ReportScopeCategory(:final categoryId) => categoryOf(event) == categoryId,
    ReportScopeArea(:final area) => _countsTowards(
      CalendarReportBuilder._profileOf(input, categoryOf(event)),
      area,
    ),
    ReportScopeEvent(:final eventId) => event.id == eventId,
  };

  // A tag is keyed as the main walk keys it: the event's own tags once per
  // event, then the day's own text, lower-cased.
  final ownTags = <String, Set<String>>{};
  bool carriesTag(ReportSample sample, CalendarEvent event, String key) {
    final own = ownTags[event.id] ??= {
      for (final (:key, label: _) in CalendarReportBuilder._ownTagsOf(event))
        key,
    };
    if (own.contains(key)) return true;
    return extractTags(
      input.overrides[event.id]?[sample.day],
    ).any((label) => label.toLowerCase() == key);
  }

  final (:starts, :indexOf) = CalendarReportBuilder._bucketsOf(input, unit);
  final periods = [for (final _ in starts) _BreakdownTally()];
  final whole = _BreakdownTally();
  final byEvent = scope is ReportScopeCategory || scope is ReportScopeTag;
  final hasParts = scope is! ReportScopeEvent;
  final parts = <String, _BreakdownTally>{};
  _BreakdownTally? partOf(CalendarEvent event) => hasParts
      ? parts.putIfAbsent(
          byEvent ? event.id : categoryOf(event),
          _BreakdownTally.new,
        )
      : null;
  final categoryIds = <String>{};
  // The events with a kept counted day under the tag: a tag's money is
  // theirs, once per event, as the By tag card's is.
  final taggedKept = <String>{};

  for (final sample in samples) {
    final event = events[sample.eventId];
    if (event == null) continue;
    final bool isCounted;
    if (CalendarReportBuilder._contains(counted, sample.day)) {
      isCounted = !sample.pending;
    } else if (aheadRange != null &&
        CalendarReportBuilder._contains(aheadRange, sample.day)) {
      isCounted = false;
    } else {
      continue;
    }
    if (!eventInScope(event)) continue;
    if (scope case ReportScopeTag(
      :final key,
    ) when !carriesTag(sample, event, key)) {
      continue;
    }
    final period = periods[indexOf(sample.day)];
    final part = partOf(event);
    categoryIds.add(categoryOf(event));
    if (isCounted) {
      period.counted.add(sample);
      whole.counted.add(sample);
      part?.counted.add(sample);
      if (!CalendarReportBuilder._isMissed(sample, event)) {
        taggedKept.add(event.id);
      }
    } else {
      period.ahead++;
      whole.ahead++;
      part?.ahead++;
    }
  }

  // Money once per event, on its start day in the whole span (analytics P),
  // as the main walk reads it.
  for (final MapEntry(key: eventId, value: net) in input.money.entries) {
    final event = events[eventId];
    if (event == null || net == 0) continue;
    final start = CalendarReportBuilder._dateOnly(event.startDate);
    if (!CalendarReportBuilder._contains(span, start)) continue;
    if (!eventInScope(event)) continue;
    if (scope is ReportScopeTag && !taggedKept.contains(event.id)) continue;
    periods[indexOf(start)].money(net);
    whole.money(net);
    partOf(event)?.money(net);
    categoryIds.add(categoryOf(event));
  }

  ReportBreakdownCell cellOf(_BreakdownTally tally, DateRange? range) =>
      ReportBreakdownCell(
        totals: range == null
            ? ReportTotals.empty
            : CalendarReportBuilder.foldTotals(
                counted: range,
                events: events,
                samples: tally.counted,
                overrides: input.overrides,
                categoryOf: input.categoryOf,
                profiles: input.profiles,
              ),
        ahead: tally.ahead,
        spentCents: tally.spentCents,
        receivedCents: tally.receivedCents,
      );

  final buckets = <ReportBreakdownBucket>[];
  for (var i = 0; i < starts.length; i++) {
    final start = starts[i];
    final end = i + 1 < starts.length
        ? CalendarReportBuilder._addDays(starts[i + 1], -1)
        : span.end;
    final countedEnd = end.isAfter(countedTo) ? countedTo : end;
    final countedDays = start.isAfter(countedTo)
        ? 0
        : countedEnd.difference(start).inDays + 1;
    buckets.add(
      ReportBreakdownBucket(
        start: start,
        end: end,
        countedDays: countedDays,
        unitDays: switch (unit) {
          ReportTrendUnit.day => 1,
          ReportTrendUnit.week => DateTime.daysPerWeek,
          ReportTrendUnit.month => DateTime.utc(
            start.year,
            start.month + 1,
            0,
          ).day,
        },
        cell: cellOf(
          periods[i],
          countedDays == 0 ? null : (start: start, end: countedEnd),
        ),
      ),
    );
  }

  final order = <String, int>{
    for (final (i, id) in input.categoryOrder.indexed) id: i,
  };
  int byCatalogue(String a, String b) {
    final byOrder = (order[a] ?? order.length).compareTo(
      order[b] ?? order.length,
    );
    return byOrder != 0 ? byOrder : a.compareTo(b);
  }

  int byTitle(String a, String b) {
    final byFold = events[a]!.titleFold.compareTo(events[b]!.titleFold);
    return byFold != 0 ? byFold : a.compareTo(b);
  }

  final partIds = parts.keys.toList()..sort(byEvent ? byTitle : byCatalogue);
  return ReportBreakdown(
    scope: scope,
    unit: unit,
    units: _breakdownUnits(span),
    tense: tense,
    buckets: List.unmodifiable(buckets),
    total: cellOf(whole, counted),
    parts: List.unmodifiable([
      for (final id in partIds)
        ReportBreakdownPart(
          categoryId: byEvent ? null : id,
          eventId: byEvent ? id : null,
          cell: cellOf(parts[id]!, counted),
        ),
    ]),
    categoryIds: List.unmodifiable(categoryIds.toList()..sort(byCatalogue)),
  );
}

/// Balance's rule (`_balance`): a category's hours reach an area only when
/// its profile counts hours.
bool _countsTowards(EffectiveProfile profile, LifeArea area) =>
    profile.countsHours && profile.area == area;

/// One period's, one part's or the whole scope's samples and money while
/// [_foldBreakdown] walks.
class _BreakdownTally {
  final List<ReportSample> counted = [];
  int ahead = 0;
  int spentCents = 0;
  int receivedCents = 0;

  void money(int net) {
    if (net < 0) {
      spentCents -= net;
    } else {
      receivedCents += net;
    }
  }
}
