part of '../calendar_bloc.dart';

/// Loading the events — the first load, a change made elsewhere, a refresh
/// — and the view's own events: the selected day, the focused month, the
/// format and the filters.
mixin _CalendarBlocLoading on _CalendarBlocDayCache {
  /// Awaits one service's construction, logging rather than rethrowing.
  ///
  /// Lets the ten resolve through a single [Future.wait] without its
  /// fail-fast semantics turning one bad service into an empty calendar.
  static Future<void> _resolveQuietly(
    Future<Object?> init,
    String label,
  ) async {
    try {
      await init;
    } catch (e) {
      debugPrint('[CalendarBloc] $label unavailable: $e');
    }
  }

  /// Resolves every calendar service, then publishes the event set.
  ///
  /// This is where the calendar's first load lives now that the services are
  /// no longer constructed before `runApp`. Two properties it must keep:
  ///
  /// The ten `getInstance()` calls run through one [Future.wait] rather than
  /// sequentially — each is a separate round trip to the Drift isolate, so
  /// awaiting them in order makes the latencies add rather than overlap. That
  /// was the roadmap's complaint about the old DI block, and it applies just
  /// as much here.
  ///
  /// And no [CalendarPageLoaded] is ever emitted before all of them resolve.
  /// The static facades those services publish into are read synchronously
  /// from render paths and from `occursOn`, and an unconfigured read is silent
  /// — a skipped occurrence reappears, every category goes grey, and
  /// `PublicHolidays` falls back to fixed dates, which changes *which days a
  /// `Workdays` event occurs on*. Until then the page shows its spinner.
  Future<void> _onLoad(
    LoadCalendarEvents event,
    Emitter<CalendarPageState> emit,
  ) async {
    final today = _dateOnly(DateTime.now());
    final generation = ++_loadGeneration;
    _externalChangeBeforeLoaded = false;
    var events = await _resolveAndReload();
    // A newer load or external reload started meanwhile and will emit a
    // list read after this one.
    if (generation != _loadGeneration) return;
    if (_externalChangeBeforeLoaded) {
      _externalChangeBeforeLoaded = false;
      events = await _resolveAndReload();
      if (generation != _loadGeneration) return;
    }
    // Invalidated in the same turn as the emit, after the last await — the
    // create/update rule: a grid rebuild during the ledger refresh would
    // otherwise re-warm the cache from the list this load replaces.
    _invalidateDayCache();
    final previous = state;
    if (previous is! CalendarPageLoaded) {
      emit(
        CalendarPageLoaded(
          allEvents: List.unmodifiable(events),
          focusedDay: today,
          selectedDay: today,
          filters: _filters,
          holdsPartnerEvents: _holdsPartner(events),
          holdsSharedByMe: _holdsShared(events),
        ),
      );
      return;
    }
    // A re-load — a settings return, a removed holiday, a restore — keeps the
    // month, the day and the format the user is on, and bumps the membership
    // revision so the emit survives `Equatable` even when the store came back
    // value-equal (the facades it republished are what changed).
    emit(
      previous.copyWith(
        allEvents: List.unmodifiable(events),
        filters: _filters,
        membershipRevision: previous.membershipRevision + 1,
        holdsPartnerEvents: _holdsPartner(events),
        holdsSharedByMe: _holdsShared(events),
      ),
    );
  }

  /// A re-load in place, for a store changed behind the bloc: what a re-load
  /// does, and the occurrence revision too — a pull can bring descriptions
  /// and presence, which the agenda only rescans for on that bump. Before the
  /// first load has emitted it only raises [_externalChangeBeforeLoaded]: the
  /// load in flight may have read the table before the change landed, and
  /// re-reads once before emitting.
  ///
  /// A change announced with `cacheCurrent` skips the read and rebuilds from
  /// the service's cache — the sync hooks and the category delete brought it
  /// up to date before announcing — but only when it is the very next
  /// revision: one this bloc has not seen in between may be a restore or a
  /// switch, which only a read answers. Decided synchronously on entry and
  /// recorded before the first await, so a second light change queued behind
  /// this one finds the revision it follows already seen. A cache whose last
  /// read failed is never trusted. Pulled event rows still refresh the money
  /// ledger on the light path — an event may now link a note — which is one
  /// read of the linked notes, never of the store.
  Future<void> _onExternalChange(
    ExternalCalendarChange event,
    Emitter<CalendarPageState> emit,
  ) async {
    final light =
        event.cacheCurrent && event.revision == _seenExternalRevision + 1;
    if (state is! CalendarPageLoaded) {
      _externalChangeBeforeLoaded = true;
      return;
    }
    if (light) {
      _seenExternalRevision = event.revision;
      var service = _currentService();
      if (service != null && event.eventsMerged) {
        service = await _refreshLedgerOver(service);
      }
      final latest = state;
      if (service != null && latest is CalendarPageLoaded) {
        _emitFrom(service.events, latest, emit);
        return;
      }
    }
    final generation = ++_loadGeneration;
    final events = await _resolveAndReload();
    final latest = state;
    if (generation != _loadGeneration || latest is! CalendarPageLoaded) return;
    _emitFrom(events, latest, emit);
  }

  /// A page came back to a store the service's cache already holds: the
  /// cache re-emitted as a reload would emit it, with no read — and the
  /// ledger refreshed over it only when [RefreshCalendarView.refreshLedger]
  /// asks. A bloc whose store was replaced meanwhile, or whose cache failed
  /// its last read, loads instead.
  Future<void> _onRefreshView(
    RefreshCalendarView event,
    Emitter<CalendarPageState> emit,
  ) async {
    // Not loaded yet: the first load in flight may have read the store
    // before the write this answers, so it reads once more before emitting —
    // the flag an external change raises in the same window.
    if (state is! CalendarPageLoaded) {
      _externalChangeBeforeLoaded = true;
      return;
    }
    var service = _currentService();
    if (service == null) return _onLoad(const LoadCalendarEvents(), emit);
    if (event.refreshLedger) {
      service = await _refreshLedgerOver(service);
      if (service == null) return _onLoad(const LoadCalendarEvents(), emit);
    }
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    _emitFrom(service.events, latest, emit);
  }

  /// Refreshes the money ledger over [service]'s cache, then hands back the
  /// service still fit to emit from — its awaits may have let a switch or a
  /// failed read land, and then only a load will do (null).
  Future<CalendarEventService?> _refreshLedgerOver(
    CalendarEventService service,
  ) async {
    try {
      await (await NoteMoneyLedgerService.getInstance()).refresh(
        service.events,
      );
    } catch (e, st) {
      debugPrint('[CalendarBloc] Money ledger refresh error: $e\n$st');
    }
    return _currentService();
  }

  /// The emit every in-place reload shares: a fresh list — the Keep gate
  /// tells a reload by its identity — and both revisions bumped, since a
  /// pull can bring descriptions and presence the agenda only rescans for on
  /// the occurrence bump. The day cache is dropped in the same turn.
  void _emitFrom(
    List<CalendarEvent> events,
    CalendarPageLoaded latest,
    Emitter<CalendarPageState> emit,
  ) {
    _invalidateDayCache();
    emit(
      latest.copyWith(
        allEvents: List.unmodifiable(events),
        filters: _filters,
        membershipRevision: latest.membershipRevision + 1,
        occurrenceRevision: latest.occurrenceRevision + 1,
        holdsPartnerEvents: _holdsPartner(events),
        holdsSharedByMe: _holdsShared(events),
      ),
    );
  }

  /// The resolution every load shares: the ten services, the event store
  /// re-read, the money ledger refreshed over it. Returns the events.
  Future<List<CalendarEvent>> _resolveAndReload() async {
    CalendarEventService? service;
    final resolving = _resolveService();
    // Resolved in parallel but independently. `Future.wait` fails fast, so a
    // single bad service would otherwise reject the whole batch and blank the
    // calendar; each of these already degrades to an empty published cache on
    // its own, which is a far smaller lie than showing no events at all.
    await Future.wait<void>([
      _resolveQuietly(resolving, 'events'),
      _resolveQuietly(PublicHolidayService.getInstance(), 'holidays'),
      _resolveQuietly(CategoryService.getInstance(), 'categories'),
      _resolveQuietly(EventOccurrenceService.getInstance(), 'descriptions'),
      _resolveQuietly(EventPresenceService.getInstance(), 'presence'),
      _resolveQuietly(EventSkipService.getInstance(), 'skips'),
      _resolveQuietly(EventTemplateService.getInstance(), 'templates'),
      _resolveQuietly(EventAlertService.getInstance(), 'alerts'),
      _resolveQuietly(EventDigestService.getInstance(), 'digests'),
      _resolveQuietly(CategoryProfileService.getInstance(), 'profiles'),
    ]);
    try {
      final resolved = await resolving;
      service = resolved.service;
      // Constructing the service loaded the table already — on the first load
      // and again after a database switch. Reloading on top of that would read
      // `calendar_events` twice on the pre-first-paint path.
      if (!resolved.freshlyLoaded) await service.reload();
    } catch (e) {
      debugPrint('[CalendarBloc] Load error: $e');
    }
    _seenExternalRevision = CalendarEventService.externalRevision;
    try {
      await (await NoteMoneyLedgerService.getInstance()).refresh(
        service?.events ?? const <CalendarEvent>[],
      );
    } catch (e) {
      debugPrint('[CalendarBloc] Money ledger refresh error: $e');
    }
    // Read after the last await: a create, update or delete that emitted
    // during the ledger refresh is already in the store, and a list taken
    // before it would undo that emit.
    return service?.events ?? const <CalendarEvent>[];
  }

  void _onSelectDay(SelectCalendarDay event, Emitter<CalendarPageState> emit) {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    final focused = _dateOnly(event.focusedDay);
    // A picker jump, Today or an agenda row can move the grid by months with
    // no page turn following, so the month change pays for eviction here
    // exactly as it does in `_onChangeFocusedDay`.
    if (focused.year != current.focusedDay.year ||
        focused.month != current.focusedDay.month) {
      _evictColdDayCacheEntries(focused);
    }
    emit(
      current.copyWith(
        selectedDay: _dateOnly(event.day),
        focusedDay: focused,
        selectionSource: event.source,
      ),
    );
  }

  void _onChangeFocusedDay(
    ChangeFocusedDay event,
    Emitter<CalendarPageState> emit,
  ) {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    final focused = _dateOnly(event.focusedDay);
    // Mirrors `_onChangeFormat`'s no-op guard. A `SelectCalendarDay` already
    // moved `focusedDay`; the page settle that follows re-reports the same
    // month, and without this that second, equal-but-for-nothing emit rebuilds
    // the grid again (the panel is protected separately by `samePanelInputs`).
    if (focused == current.focusedDay) return;
    // Past the guard, this is a genuine month change — the only point that
    // pays for day-cache eviction.
    _evictColdDayCacheEntries(focused);
    emit(current.copyWith(focusedDay: focused));
  }

  void _onChangeFormat(
    ChangeCalendarFormat event,
    Emitter<CalendarPageState> emit,
  ) {
    final current = state;
    if (current is! CalendarPageLoaded || current.format == event.format) {
      return;
    }
    emit(current.copyWith(format: event.format));
  }

  /// Value-compares before emitting: the sheet returns a fresh instance every
  /// time it is applied, and an unchanged one must not throw away five memos
  /// and repaint 42 cells.
  ///
  /// [_filters] is recorded **before** the loaded-state guard, so the page's
  /// restore of the persisted set survives arriving while the first load is
  /// still in flight — that dispatch has nowhere else to land.
  void _onChangeCalendarFilters(
    ChangeCalendarFilters event,
    Emitter<CalendarPageState> emit,
  ) {
    _filters = event.filters;
    final current = state;
    if (current is! CalendarPageLoaded) return;
    if (event.filters == current.filters) return;
    _invalidateDayCache();
    emit(current.copyWith(filters: event.filters));
  }
}
