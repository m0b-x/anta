part of '../calendar_bloc.dart';

/// The grid's reads: a day's events, filtered and unfiltered, and a month's
/// net money change — with the caches behind them, what invalidates them
/// and what trims them to the window.
mixin _CalendarBlocDayCache on _CalendarBlocSharesScan {
  static const int _maxMonthNetEntries = 36;

  /// Amortized O(1) lookup over the in-memory cache populated by
  /// [CalendarEventService]. The first call for a given day validates only
  /// [_dayCandidates]' narrowed list through `occursOnUtcDay` and memoizes
  /// the result in [_dayCache]; later rebuilds reuse it. Stays synchronous so
  /// `TableCalendar.eventLoader` can call it directly during build.
  List<CalendarEvent> eventsForDay(DateTime day) {
    final current = state;
    if (current is! CalendarPageLoaded) return const [];
    _syncGenerations(current);
    final key = DateTime.utc(day.year, day.month, day.day);
    final cached = _dayCache[key];
    if (cached != null) return cached;
    // Sorted once, here, on the miss — not by every consumer that reads this
    // memoized list. `DayBarsResolver`/`DaySummaryResolver` used to copy and
    // re-sort by `EventAgenda.compareWithinDay` on every cell/panel build;
    // now that this list is stable for the entry's whole lifetime, they (and
    // every other reader of this method) can trust it arrives pre-sorted.
    // `allowsOccurrence` is the day-dependent tier — only consulted when an
    // axis actually needs the day, so the common case keeps the plain
    // `occursOnUtcDay` loop it has always had.
    final filters = current.filters;
    final perOccurrence = filters.hasOccurrenceAxis;
    final matches = [
      for (final e in _dayCandidates(current, key))
        if (e.occursOnUtcDay(key) &&
            (!perOccurrence || filters.allowsOccurrence(e, key)))
          e,
    ]..sort(EventAgenda.compareWithinDay);
    final result = List<CalendarEvent>.unmodifiable(matches);
    _dayCache[key] = result;
    _capOutsideWindow(_dayCache, current.focusedDay);
    return result;
  }

  /// Every event occurring on [day], **ignoring the filters** — what the day
  /// and timeline panels render while `panelShowsAll` is on.
  ///
  /// Delegates to [eventsForDay] whenever nothing is filtered, so the second
  /// memo only ever fills while the two answers actually differ. Deliberately
  /// does **not** go through the window partition: it is asked for one day (the
  /// selected one), and alternating two source lists through the partition's
  /// single slot would rebuild it twice a frame to save a scan that runs once.
  /// The [EventWindowIndex] has a slot per list, so it narrows this day too.
  List<CalendarEvent> allEventsForDay(DateTime day) {
    final current = state;
    if (current is! CalendarPageLoaded) return const [];
    if (current.filters.isEmpty) return eventsForDay(day);
    _syncGenerations(current);
    final key = DateTime.utc(day.year, day.month, day.day);
    final cached = _unfilteredDayCache[key];
    if (cached != null) return cached;
    final candidates = EventWindowIndex.of(
      current.allEvents,
    ).eventsPossiblyIn(key, key);
    final matches = [
      for (final e in candidates)
        if (e.occursOnUtcDay(key)) e,
    ]..sort(EventAgenda.compareWithinDay);
    final result = List<CalendarEvent>.unmodifiable(matches);
    _unfilteredDayCache[key] = result;
    _capOutsideWindow(_unfilteredDayCache, current.focusedDay);
    return result;
  }

  /// [CalendarPageLoaded.allEvents] narrowed by
  /// [CalendarPageLoaded.filters], memoized against both instances.
  ///
  /// **This is where every filter axis is applied — once per change, not once
  /// per candidate per day.** The day cache and the window partition are both
  /// built over this list, so an active filter makes the 42-cell grid strictly
  /// cheaper than an inactive one rather than costing it a predicate per
  /// candidate. It works only because every axis is a property of the event
  /// alone; anything needing the day (presence, skips) belongs in
  /// [eventsForDay], where `occursOnUtcDay` already lives.
  ///
  /// With no filter active [CalendarGridFilters.apply] hands back the very
  /// same list, so nothing downstream can tell this method is in the path.
  List<CalendarEvent> _visibleEvents(CalendarPageLoaded current) {
    // `hideEnded` is the one axis that reads the clock, so it is the one that
    // puts a date in the key. Without it here the memo would outlive a
    // midnight rollover — nothing dispatches at midnight, so an event that
    // ended *yesterday* would keep rendering until the next mutation happened
    // to invalidate. With the axis off, [_dateIndependent] keeps the key
    // stable and this costs neither a clock read nor a spurious rebuild.
    final todayUtc = current.filters.hideEnded
        ? EventAgenda.dateOnly(DateTime.now())
        : _dateIndependent;
    final cached = _visibleCache;
    if (cached != null &&
        identical(cached.allEvents, current.allEvents) &&
        identical(cached.filters, current.filters) &&
        cached.todayUtc == todayUtc) {
      return cached.visible;
    }
    final visible = current.filters.apply(
      current.allEvents,
      todayUtc: todayUtc,
    );
    _visibleCache = (
      allEvents: current.allEvents,
      filters: current.filters,
      todayUtc: todayUtc,
      visible: visible,
    );
    return visible;
  }

  /// Stands in for "this filter set does not depend on the date", so the
  /// [_visibleCache] key has a stable value to compare rather than a nullable
  /// field every read has to special-case.
  static final DateTime _dateIndependent = DateTime.utc(0);

  /// Candidates to validate through `occursOnUtcDay` for [key] — never a
  /// membership decision by itself. `occursOnUtcDay` remains the sole arbiter
  /// for every candidate this returns; nothing here reads
  /// `event.rule.occursOn`.
  ///
  /// Inside [dayCacheWindowFor]'s current window this is
  /// [EventAgenda.partitionForWindow]'s `dense` list plus its [key]-keyed
  /// sparse and one-time buckets — the same events a full scan would have
  /// reached, minus the ones whose rule provably cannot fire on [key]
  /// ([RecurrenceRule.candidateDaysIn]) and the one-time events whose single
  /// occurrence falls on some other day. Outside the window (a date picker,
  /// the day or timeline panel, a birthday decades away) the partition was
  /// never built to cover that day, so this is [_visibleEvents] narrowed by
  /// its [EventWindowIndex]: the recurring events plus the one-time events of
  /// [key]'s month.
  List<CalendarEvent> _dayCandidates(CalendarPageLoaded current, DateTime key) {
    final source = _visibleEvents(current);
    final (start, endExclusive) = CalendarBloc.dayCacheWindowFor(
      current.focusedDay,
    );
    if (key.isBefore(start) || !key.isBefore(endExclusive)) {
      return EventWindowIndex.of(source).eventsPossiblyIn(key, key);
    }
    final partition = _partitionFor(source, start, endExclusive);
    final sparseToday = partition.sparseByDay[key];
    final oneTimeToday = partition.oneTimeByDay[key];
    if (sparseToday == null && oneTimeToday == null) return partition.dense;
    return [...partition.dense, ...?sparseToday, ...?oneTimeToday];
  }

  /// Builds, or reuses, the [EventAgenda.partitionForWindow] split for the
  /// `[windowStart, windowEndExclusive)` window.
  ///
  /// Reuse requires both the window bounds and the [source] instance to match
  /// [_dayCachePartition] exactly; either differing means the cached split no
  /// longer describes the calendar this bloc would compute today, so it is
  /// rebuilt rather than patched — which is also what makes a filter change
  /// reach it, since [_visibleEvents] hands out a fresh list for a new filter.
  /// [partitionForWindow] takes an **inclusive** end, so the window's
  /// exclusive bound is converted once here.
  _DayCachePartition _partitionFor(
    List<CalendarEvent> source,
    DateTime windowStart,
    DateTime windowEndExclusive,
  ) {
    final existing = _dayCachePartition;
    if (existing != null &&
        identical(existing.source, source) &&
        existing.windowStart == windowStart &&
        existing.windowEndExclusive == windowEndExclusive) {
      return existing;
    }
    final split = EventAgenda.partitionForWindow(
      source,
      windowStart,
      windowEndExclusive.subtract(const Duration(days: 1)),
    );
    final built = (
      source: source,
      windowStart: windowStart,
      windowEndExclusive: windowEndExclusive,
      dense: split.dense,
      sparseByDay: split.sparseByDay,
      oneTimeByDay: split.oneTimeByDay,
    );
    _dayCachePartition = built;
    return built;
  }

  /// Net money change for [month]: the exact sum of what the visible day
  /// cells display. Mirrors the day bar/summary providers on both axes the
  /// two surfaces could diverge on: it folds [_visibleEvents], the same
  /// filtered list the cells are painted from, and dedupe is per (start day,
  /// note) — a note linked from events on two different days shows on both
  /// cells, so it counts twice here too, while a recurring event still never
  /// multiplies its note.
  ///
  /// Memoized in [_monthNetCache]; safe to call from `headerTitleBuilder`.
  int monthNetFor(DateTime month) {
    final current = state;
    if (current is! CalendarPageLoaded) return 0;
    // The money layer takes the header total with it: the cells show no money
    // bar while it is off, and this is the sum of exactly what they show.
    if (!current.filters.showMoney) return 0;
    final ledger = NoteMoneyLedgerService.instanceOrNull;
    if (ledger == null) return 0;
    _syncGenerations(current);
    final key = DateTime.utc(month.year, month.month, 1);
    final revision = ledger.revision;
    final cached = _monthNetCache[key];
    if (cached != null && cached.revision == revision) return cached.net;

    var sum = 0;
    Set<String>? seen;
    for (final event in _visibleEvents(current)) {
      final noteId = event.noteId;
      if (noteId == null) continue;
      final startUtc = DateTime.fromMillisecondsSinceEpoch(
        event.startDate.millisecondsSinceEpoch,
        isUtc: true,
      );
      if (startUtc.year != month.year || startUtc.month != month.month) {
        continue;
      }
      // Cells attribute money on the start day only when the event actually
      // occurs there; a rule that skips its own anchor (weekly with the
      // anchor's weekday deselected) shows on no cell, so it must not count.
      // The day-dependent axes are re-tested here for the same reason — the
      // header sums what the cells show, and a missed-only filter changes
      // that.
      final startDay = DateTime.utc(
        startUtc.year,
        startUtc.month,
        startUtc.day,
      );
      if (!event.occursOnUtcDay(startDay)) continue;
      if (!current.filters.allowsOccurrence(event, startDay)) continue;
      // The cells' rule, before their dedup: whose note counts for whose
      // event (`NoteMoneyLedgerService.ledgerForEvent`).
      final entry = ledger.ledgerForEvent(event);
      if (entry == null) continue;
      seen ??= <String>{};
      if (!seen.add('${startUtc.day}:$noteId')) continue;
      sum += entry.net;
    }

    if (_monthNetCache.length >= _maxMonthNetEntries) _monthNetCache.clear();
    _monthNetCache[key] = (revision: revision, net: sum);
    return sum;
  }

  /// Drops the memos when an input no handler can see has moved since they
  /// were built. Called from the read paths rather than from a handler
  /// because nothing dispatches on any of these: `PublicHolidayService`
  /// publishes straight into the static facade (and backup restore and a
  /// database switch reach it with no event in between), the clock rolls
  /// over at midnight, and the money ledger rewrites itself from the note
  /// change stream. The last two are read only while the filter axis that
  /// depends on them is on, so the common case pays one integer compare.
  void _syncGenerations(CalendarPageLoaded current) {
    var moved = false;
    final revision = PublicHolidays.revision;
    if (_dayCacheHolidayRevision != revision) {
      _dayCacheHolidayRevision = revision;
      moved = true;
    }
    if (current.filters.hideEnded) {
      final today = _dateOnly(DateTime.now());
      if (_dayCacheToday != today) {
        _dayCacheToday = today;
        moved = true;
      }
    }
    if (current.filters.moneyOnly) {
      final ledger = NoteMoneyLedgerService.instanceOrNull?.revision ?? -1;
      if (_dayCacheLedgerRevision != ledger) {
        _dayCacheLedgerRevision = ledger;
        moved = true;
      }
    }
    if (moved) _invalidateDayCache();
  }

  /// Drops every memoized day so the next [eventsForDay] recomputes against
  /// the current event set / filters. Called from the handlers that actually
  /// change those inputs — never from day/focus/format changes.
  ///
  /// Also drops [_dayCachePartition] and [_visibleCache]. Most of these call
  /// sites do not actually change either one's inputs (a skip and a
  /// holiday-generation bump both leave `allEvents` and the window untouched —
  /// [_partitionFor]'s per-call `occursOnUtcDay` validation is what makes
  /// those correct regardless), but dropping them here anyway means every
  /// existing and future reason to invalidate the day cache reaches all four
  /// memos for free, with nothing new to keep in sync.
  void _invalidateDayCache() {
    if (_dayCache.isNotEmpty) _dayCache.clear();
    if (_unfilteredDayCache.isNotEmpty) _unfilteredDayCache.clear();
    if (_monthNetCache.isNotEmpty) _monthNetCache.clear();
    _dayCachePartition = null;
    _visibleCache = null;
  }

  /// Evicts [_dayCache] entries outside [dayCacheWindowFor] — eviction, not
  /// invalidation: the entries kept are still correct, just unlikely to be
  /// read again soon, whereas [_invalidateDayCache] drops everything because
  /// the event set itself changed. Called only from [_onChangeFocusedDay],
  /// after its no-op guard, so a genuine month change pays for this and the
  /// page-settle re-report of the same month does not.
  ///
  /// The date pickers and the day/timeline panels also call [eventsForDay],
  /// on days that can land far outside the window with no focus change at
  /// all; [_capOutsideWindow] bounds those between two month changes.
  void _evictColdDayCacheEntries(DateTime focusedDay) {
    final (start, endExclusive) = CalendarBloc.dayCacheWindowFor(focusedDay);
    bool cold(DateTime day, Object? _) =>
        day.isBefore(start) || !day.isBefore(endExclusive);
    _dayCache.removeWhere(cold);
    // The panel's twin is only ever asked for the selected day, so it cannot
    // grow the way the grid's does — but it is pruned on the same signal
    // rather than left to accumulate a month per page turn.
    if (_unfilteredDayCache.isNotEmpty) _unfilteredDayCache.removeWhere(cold);
  }

  /// Holds [cache] to [CalendarCacheLimits.maxDayCacheEntries] after a miss
  /// by dropping its oldest day outside [dayCacheWindowFor] — one per miss,
  /// so a miss pays one removal, never a wholesale clear. The window's days
  /// are never chosen: the window holds far fewer days than the cap, so an
  /// older day outside it always exists once the cap is passed, and the day
  /// just added is the newest.
  static void _capOutsideWindow(
    Map<DateTime, List<CalendarEvent>> cache,
    DateTime focusedDay,
  ) {
    if (cache.length <= CalendarCacheLimits.maxDayCacheEntries) return;
    final (start, endExclusive) = CalendarBloc.dayCacheWindowFor(focusedDay);
    final oldest = cache.keys.firstWhere(
      (day) => day.isBefore(start) || !day.isBefore(endExclusive),
      orElse: () => endExclusive,
    );
    cache.remove(oldest);
  }
}
