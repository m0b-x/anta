import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../constants/calendar_cache_limits.dart';
import '../../constants/calendar_categories.dart';
import '../../constants/event_alerts.dart';
import '../../constants/event_digests.dart';
import '../../constants/public_holidays.dart';
import '../../models/calendar_event.dart';
import '../../models/calendar_grid_filters.dart';
import '../../models/event_alert.dart';
import '../../models/share_overview.dart';
import '../../services/alert_scheduler.dart';
import '../../services/calendar_event_service.dart';
import '../../services/category_profile_service.dart';
import '../../services/category_service.dart';
import '../../services/event_occurrence_service.dart';
import '../../services/event_presence_service.dart';
import '../../services/event_alert_service.dart';
import '../../services/event_digest_service.dart';
import '../../services/event_skip_service.dart';
import '../../services/event_template_service.dart';
import '../../services/event_window_index.dart';
import '../../services/note_money_ledger_service.dart';
import '../../services/public_holiday_service.dart';
import '../../services/share_service.dart';
import '../../utils/event_agenda.dart';
import 'calendar_event.dart';
import 'calendar_state.dart';

export 'calendar_event.dart';
export 'calendar_state.dart';

/// One window's worth of [EventAgenda.partitionForWindow] output, cached by
/// [CalendarBloc._partitionFor] alongside the exact inputs it was built from
/// — a [source] instance and a `[windowStart, windowEndExclusive)` span —
/// so a read can tell a stale entry from a fresh one with one `identical`
/// check and two `DateTime` comparisons, no deep comparison of either
/// collection.
typedef _DayCachePartition = ({
  List<CalendarEvent> source,
  DateTime windowStart,
  DateTime windowEndExclusive,
  List<CalendarEvent> dense,
  Map<DateTime, List<CalendarEvent>> sparseByDay,
  Map<DateTime, List<CalendarEvent>> oneTimeByDay,
});

/// [CalendarGridFilters.apply]'s output, cached by [CalendarBloc._visibleEvents]
/// beside the two instances it was derived from. Both are compared by
/// `identical`, which is sound for the same reason the partition's check is:
/// every handler that changes the event list or the filters builds a fresh
/// instance.
typedef _VisibleEvents = ({
  List<CalendarEvent> allEvents,
  CalendarGridFilters filters,
  DateTime todayUtc,
  List<CalendarEvent> visible,
});

class CalendarBloc extends Bloc<CalendarPageEvent, CalendarPageState> {
  /// Seed for the first resolution of [CalendarEventService], not a permanent
  /// binding.
  ///
  /// A `FutureOr` because the two callers need different things: DI hands over
  /// `getInstance()` unawaited so `registerFactory` can stay synchronous
  /// (`BlocProvider.create` requires it), while tests pass a
  /// `forTesting`-built instance directly. Every handler that needs the
  /// service is already `async`, and the two synchronous, build-time-callable
  /// methods — [eventsForDay] and [monthNetFor] — read `state`, never the
  /// service.
  final FutureOr<CalendarEventService> _seed;
  CalendarEventService? _service;

  /// Generation of the event store the current state was built from.
  ///
  /// Seeded from the current value rather than a sentinel, so [isStale] is
  /// false at construction and the page's first check cannot double-dispatch
  /// against DI's own `..add(LoadCalendarEvents())`.
  int _seenExternalRevision = CalendarEventService.externalRevision;

  /// True when the event store was replaced wholesale — a backup restore or a
  /// database switch — since this bloc last loaded.
  ///
  /// Read by `CalendarPage` when it appears, so a bloc that outlived the
  /// replacement reloads instead of rendering a store that no longer exists.
  bool get isStale =>
      _seenExternalRevision != CalendarEventService.externalRevision;

  /// Memoizes recurrence expansion per calendar day. The first lookup for a
  /// day runs the scan described at [_dayCandidates]; the result is cached so
  /// subsequent rebuilds (day selection, focus/format changes — none of
  /// which alter the result) are O(1) map lookups. Invalidated only when the
  /// event set or the filters change.
  ///
  /// Trimmed to the window by [_evictColdDayCacheEntries] on a genuine month
  /// change, and held to [CalendarCacheLimits.maxDayCacheEntries] by
  /// [_capOutsideWindow] on a miss — never cleared by the lookup itself. A
  /// clear inside [eventsForDay] would fire mid-build — between
  /// `eventLoader`'s and `_buildDayCell`'s lookups of the very day being
  /// painted — forcing a full re-expansion of the page the frame is already
  /// drawing; the cap drops only the oldest day outside the window.
  final Map<DateTime, List<CalendarEvent>> _dayCache = {};

  /// [_dayCache]'s twin for [allEventsForDay] — the unfiltered day, asked for
  /// by the day and timeline panels while `panelShowsAll` is on.
  ///
  /// A second map rather than a filtered/unfiltered key on the first: the two
  /// answers differ, both are read on the same frame, and one cache holding
  /// both would either collide or double every entry. It stays **empty** while
  /// nothing is filtered, because [allEventsForDay] delegates outright then.
  final Map<DateTime, List<CalendarEvent>> _unfilteredDayCache = {};

  /// Filters the next [CalendarPageLoaded] is built with.
  ///
  /// Held on the bloc, not just in the state, for two reasons: the page
  /// restores the persisted set before the first load can finish (so the
  /// dispatch would otherwise land on `CalendarPageInitial` and be dropped),
  /// and [_onLoad] emits a **fresh** `CalendarPageLoaded` — without this a
  /// backup restore or a database switch would silently clear whatever the
  /// user was filtering by.
  CalendarGridFilters _filters = CalendarGridFilters.none;

  /// Half-width, in months, of the window [_evictColdDayCacheEntries] keeps
  /// warm around the focused month — [dayCacheWindowFor]'s single
  /// definition, shared with `_CalendarViewState`'s neighbour-month prewarm
  /// *and* [_partitionFor]. The prewarm only ever fills the month immediately
  /// before/after (radius 1), strictly inside this radius, so nothing it just
  /// warmed is evicted — or falls outside the partition — before it can be
  /// read.
  static const int _dayCacheWindowMonths = 3;

  /// Cached [EventAgenda.partitionForWindow] split of the current
  /// [dayCacheWindowFor] window, consulted by [_dayCandidates] on a
  /// [_dayCache] miss for a day inside that window. `null` before the first
  /// such miss, and whenever anything it depends on changes.
  ///
  /// Built from [_visibleEvents] and the window bounds alone — never any
  /// skip/holiday state (every candidate the partition returns is still
  /// validated fresh through `occursOnUtcDay`, which is what actually
  /// consults those). [_partitionFor] guards every read with an
  /// `identical`-and-window check, so a stale entry cannot survive a changed
  /// source list or a moved window even if some caller forgot to invalidate;
  /// [_invalidateDayCache] additionally drops it outright, piggybacking on the
  /// same signal that already keeps [_dayCache] and [_monthNetCache] honest so
  /// a reason to invalidate one is a reason to invalidate all three.
  _DayCachePartition? _dayCachePartition;

  /// The filtered event list every grid read works from — see
  /// [_visibleEvents].
  _VisibleEvents? _visibleCache;

  /// The last event list [_scanShares] scanned, under which catalogue, and
  /// its answers: the service hands out one list per change of its cache,
  /// which several emits are built from. The catalogue's revision is part
  /// of the key because a category's share mark changes what
  /// [_holdsShared] answers with no event changing — that write is
  /// announced `cacheCurrent`, and the same list comes back.
  List<CalendarEvent>? _sharesScanned;
  int _sharesScannedRevision = -1;
  bool _partnerHeld = false;
  bool _sharedHeld = false;

  /// The service notes, as it maps its rows, whether the list may hold a
  /// partner's event or one with its own mark, and the catalogue whether a
  /// category of mine is shared: the events are walked only for a question
  /// one of those leaves open, so an account that shares nothing either way
  /// pays no pass at all.
  void _scanShares(List<CalendarEvent> events) {
    final revision = CalendarCategories.revision;
    if (identical(events, _sharesScanned) &&
        revision == _sharesScannedRevision) {
      return;
    }
    _sharesScanned = events;
    _sharesScannedRevision = revision;
    final service = _service;
    final askPartner = service?.mayHoldPartnerEvents ?? true;
    final askShared =
        CalendarCategories.anySharedByMe || (service?.mayHoldOwnMarks ?? true);
    var partner = false;
    var shared = false;
    if (askPartner || askShared) {
      for (final event in events) {
        if (event.fromPartner) {
          partner = true;
        } else if (askShared &&
            !shared &&
            CalendarCategories.shareOf(event) != null) {
          shared = true;
        }
        if ((partner || !askPartner) && (shared || !askShared)) break;
      }
    }
    _partnerHeld = partner;
    _sharedHeld = shared;
  }

  /// [CalendarPageLoaded.holdsPartnerEvents] for [events], scanned once
  /// per list.
  bool _holdsPartner(List<CalendarEvent> events) {
    _scanShares(events);
    return _partnerHeld;
  }

  /// [CalendarPageLoaded.holdsSharedByMe] for [events], from the same pass.
  bool _holdsShared(List<CalendarEvent> events) {
    _scanShares(events);
    return _sharedHeld;
  }

  /// Generation of [PublicHolidays] the memoized days were expanded against.
  ///
  /// `WorkdaysRecurrence` and `PublicHolidaysOnlyRecurrence` consult
  /// `PublicHolidays.isHoliday` from inside `occursOn`, so a profile switch or
  /// a suppression changes which days those events occur on without touching a
  /// single event row — no handler here can see it. Held as one generation
  /// rather than per entry (the shape [_monthNetCache] uses) because a holiday
  /// change invalidates every day at once, and because folding it into the key
  /// instead would grow the cache rather than clear it.
  int _dayCacheHolidayRevision = -1;

  /// The day the memoized days were expanded on, kept only while `hideEnded`
  /// is on: that axis reads the clock, and nothing dispatches at midnight.
  DateTime? _dayCacheToday;

  /// The ledger generation the memoized days were narrowed against, kept
  /// only while `moneyOnly` is on: the ledger rewrites itself from the note
  /// change stream with nothing dispatched.
  int _dayCacheLedgerRevision = -1;

  /// Memoizes the header's net money change per month. The scan is O(N) over
  /// the whole event list and the header rebuilds on every day tap, so it
  /// cannot run inline. Keyed by the month's first UTC day and paired with
  /// [NoteMoneyLedgerService.revision]: the ledger's per-note change stream
  /// rewrites entries outside every handler that calls [_invalidateDayCache],
  /// so the event set alone is not enough to keep a cached sum honest.
  final Map<DateTime, ({int revision, int net})> _monthNetCache = {};
  static const int _maxMonthNetEntries = 36;

  /// Brings the operating system back in line with one event's alerts.
  ///
  /// Injected rather than resolved, so a bloc test can watch the call without
  /// standing up a database and a scheduler; the default is the real one,
  /// which resolves its singleton itself and swallows every failure. The bloc
  /// stays thin either way — it knows *that* alerts must be reconciled, never
  /// what that means.
  final AlertReconciler _reconcileAlerts;

  /// Makes one event's alert rows match what the editor left it with.
  ///
  /// Injected for the same reason [_reconcileAlerts] is, and called for the
  /// same length of time: the bloc knows *that* a saved event carries a set of
  /// alerts, never what writing one costs. Unlike the reconcile this is
  /// **awaited** — the rows are what the next reconcile plans from, so a pass
  /// that started before they landed would arm the previous set.
  final AlertWriter _writeAlerts;

  /// Brings the operating system back in line after a digest changed — the
  /// whole horizon, since a digest belongs to no event (D22). Injected for
  /// [_reconcileAlerts]'s reason.
  final AllAlertsReconciler _reconcileAllAlerts;

  /// What the three digest events write through — the service by default,
  /// injected for [_writeAlerts]'s reason: a test watches the writes without
  /// opening a database.
  final Future<DigestWriter> Function() _digestWriter;

  /// What [SetEventShared] writes through, resolved per write: a database
  /// switch replaces the service. Injected for [_writeAlerts]'s reason.
  final Future<ShareService> Function() _shareService;

  CalendarBloc({
    required FutureOr<CalendarEventService> service,
    AlertReconciler? alertReconciler,
    AlertWriter? alertWriter,
    AllAlertsReconciler? allAlertsReconciler,
    Future<DigestWriter> Function()? digestWriter,
    Future<ShareService> Function()? shareService,
  }) : _seed = service,
       _reconcileAlerts = alertReconciler ?? AlertScheduler.reconcileEventById,
       _writeAlerts = alertWriter ?? EventAlertService.replaceForEventById,
       _reconcileAllAlerts =
           allAlertsReconciler ?? AlertScheduler.reconcileAllQuietly,
       _digestWriter = digestWriter ?? EventDigestService.getInstance,
       _shareService = shareService ?? ShareService.getInstance,
       super(const CalendarPageInitial()) {
    on<LoadCalendarEvents>(_onLoad);
    on<SelectCalendarDay>(_onSelectDay);
    on<ChangeFocusedDay>(_onChangeFocusedDay);
    on<ChangeCalendarFormat>(_onChangeFormat);
    on<ChangeCalendarFilters>(_onChangeCalendarFilters);
    on<CreateCalendarEvent>(_onCreateEvent);
    on<UpdateCalendarEvent>(_onUpdateEvent);
    on<RestoreRemovedEvent>(_onRestoreRemovedEvent);
    on<DeleteCalendarEvent>(_onDeleteEvent);
    on<SetOccurrenceDescription>(_onSetOccurrenceDescription);
    on<ClearOccurrenceDescription>(_onClearOccurrenceDescription);
    on<SetOccurrencePresence>(_onSetOccurrencePresence);
    on<SetOccurrenceSkipped>(_onSetOccurrenceSkipped);
    on<ClearOccurrenceSkipped>(_onClearOccurrenceSkipped);
    on<SetOccurrenceSkips>(_onSetOccurrenceSkips);
    on<ToggleEventAlert>(_onToggleEventAlert);
    // Each write carries the event's whole set, so two quick ones that
    // overtook each other would leave the older set stored.
    on<SetEventAlerts>(_onSetEventAlerts, transformer: _oneAtATime);
    on<CopySharedEvent>(_onCopySharedEvent);
    on<SetEventShared>(_onSetEventShared);
    on<CategoryAlertsChanged>(_onCategoryAlertsChanged);
    on<SaveEventDigest>(_onSaveEventDigest);
    on<DeleteEventDigest>(_onDeleteEventDigest);
    on<ToggleEventDigest>(_onToggleEventDigest);
    on<ExternalCalendarChange>(_onExternalChange);
    on<RefreshCalendarView>(_onRefreshView);
    _externalChanges = CalendarEventService.externalChanges.listen((change) {
      if (isClosed) return;
      add(
        ExternalCalendarChange(
          revision: change.revision,
          cacheCurrent: change.cacheCurrent,
          eventsMerged: change.eventsMerged,
        ),
      );
    });
  }

  late final StreamSubscription<void> _externalChanges;

  /// Bumped by every load and external reload; one that finds it moved on
  /// after its awaits lost the race and emits nothing.
  int _loadGeneration = 0;

  /// Set by an external change that arrives before the first load has
  /// emitted; that load may already have read the table, so it reads once
  /// more before emitting. A flag rather than a generation bump: a bump would
  /// make the first load lose its race and nothing would ever emit.
  bool _externalChangeBeforeLoaded = false;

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

  /// Whether the constructor's seed has already been consumed.
  ///
  /// Tracked separately from `_service != null` so a seed that **failed** is
  /// never awaited twice: a rejected future stays rejected, so retrying it
  /// would strand the bloc forever — every later create/update/delete silently
  /// no-op, and even a database switch could not recover it.
  bool _seedConsumed = false;

  /// Resolves [CalendarEventService], reporting whether its cache is known to
  /// have just been read from the database.
  ///
  /// `freshlyLoaded` is what lets [_onLoad] skip its `reload()`: building the
  /// service runs `_load()` internally, so reloading on top of that reads
  /// `calendar_events` twice on the pre-first-paint path. Returned per call
  /// rather than held as a field, so a resolution inside a create/update
  /// handler cannot make a later load skip a re-read it genuinely needs.
  ///
  /// Only the **seed** path claims it. `getInstance()` may hand back an
  /// instance somebody else built, whose cache predates writes this bloc
  /// cannot see, so claiming freshness there would trade one redundant read on
  /// a rare path for silently stale events — the worse bargain by far. The
  /// database-switch path therefore still pays for a `reload()`.
  ///
  /// The seed is used for the first resolution only, and only while the store
  /// it came from is still current: [isStale] means a database switch left it
  /// bound to a closed database. After that — and after a seed that threw —
  /// every resolution goes through `getInstance()`, which is self-healing
  /// where a cached GetIt reference would not be.
  Future<({CalendarEventService service, bool freshlyLoaded})>
  _resolveService() async {
    final cached = _service;
    if (cached != null && !isStale) {
      return (service: cached, freshlyLoaded: false);
    }
    if (!_seedConsumed && !isStale) {
      _seedConsumed = true;
      try {
        return (service: _service = await _seed, freshlyLoaded: true);
      } catch (e) {
        debugPrint('[CalendarBloc] Seed resolution failed, retrying: $e');
      }
    }
    _seedConsumed = true;
    return (
      service: _service = await CalendarEventService.getInstance(),
      freshlyLoaded: false,
    );
  }

  Future<CalendarEventService> _svc() async =>
      (await _resolveService()).service;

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
    final (start, endExclusive) = dayCacheWindowFor(current.focusedDay);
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

  /// Start (inclusive) and end (exclusive) of the months [_dayCache] keeps
  /// warm around [focusedDay]'s month: [_dayCacheWindowMonths] before and
  /// after. Deliberately not extended to [_monthNetCache]: that cache is
  /// keyed by month and already capped at 36 entries — six times this
  /// window's width — and `headerTitleBuilder` reads it exactly once per
  /// build, so the double-lookup-in-one-frame race this method exists to
  /// close cannot happen there. Pruning it to this window on every page turn
  /// would trade a cache that already survives a multi-year paging session
  /// for one that forgets everything past three months, with no matching bug
  /// to justify it.
  static (DateTime start, DateTime endExclusive) dayCacheWindowFor(
    DateTime focusedDay,
  ) {
    final start = DateTime.utc(
      focusedDay.year,
      focusedDay.month - _dayCacheWindowMonths,
    );
    final endExclusive = DateTime.utc(
      focusedDay.year,
      focusedDay.month + _dayCacheWindowMonths + 1,
    );
    return (start, endExclusive);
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
    final (start, endExclusive) = dayCacheWindowFor(focusedDay);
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
    final (start, endExclusive) = dayCacheWindowFor(focusedDay);
    final oldest = cache.keys.firstWhere(
      (day) => day.isBefore(start) || !day.isBefore(endExclusive),
      orElse: () => endExclusive,
    );
    cache.remove(oldest);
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

  /// The service whose cache this bloc may emit as it stands: the one it
  /// already resolved, while no restore or switch has replaced the store and
  /// its last read succeeded. Null when only a read will do.
  CalendarEventService? _currentService() {
    if (isStale) return null;
    final service = _service;
    if (service == null || service.lastLoadFailed) return null;
    return service;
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

  Future<void> _onCreateEvent(
    CreateCalendarEvent event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded) {
      event.shareOutcome?.complete(ShareChange.none);
      return;
    }
    final normalized = event.event.copyWith(
      startDate: _dateOnly(event.event.startDate),
    );
    final CalendarEventService service;
    try {
      service = await _svc();
      await service.upsert(normalized);
    } catch (e) {
      debugPrint('[CalendarBloc] Create error: $e');
      event.shareOutcome?.complete(ShareChange.none);
      return;
    }
    await _persistAlerts(normalized.id, event.alerts, event.knownAlertIds);
    try {
      await (await NoteMoneyLedgerService.getInstance()).refresh(
        service.events,
      );
    } catch (e) {
      debugPrint('[CalendarBloc] Money ledger refresh error: $e');
    }
    // Unawaited, and deliberately the bloc's whole involvement with alerts:
    // the write has landed, the user is owed the emit now, and the platform
    // pass is best-effort — a launch or a resume reconciles again.
    unawaited(
      _reconcileAlerts(normalized.id, AlertReconcileReason.eventChanged),
    );
    // Invalidated in the same turn as the emit, never before an await:
    // `eventsForDay` reads `state`, so a grid rebuild during the ledger
    // refresh re-warmed the cache from the list without this event and the
    // emit then served the stale days (seen on device 2026-09-25). The state
    // is re-read for the same reason: handlers run concurrently, and a day
    // tap or a format change that landed during the awaits must survive.
    _invalidateDayCache();
    final latest = state;
    if (latest is CalendarPageLoaded) {
      emit(
        latest.copyWith(
          allEvents: service.events,
          selectedDay: normalized.startDate,
          focusedDay: normalized.startDate,
          holdsPartnerEvents: _holdsPartner(service.events),
          holdsSharedByMe: _holdsShared(service.events),
        ),
      );
    }
    await _writeShare(normalized.id, event.shared, event.shareOutcome);
  }

  /// A3's Undo. Not a create: `CalendarEventService.restoreCascade` writes the
  /// event, its alerts, its absence marks, its day descriptions and its skips
  /// under **one** HLC, where `_onCreateEvent` would put back the event and
  /// the alerts and leave the other three row sets tombstoned for good.
  ///
  /// All three child revisions bump beside `allEvents`: the restore moves
  /// membership (the skips), the day panel's descriptions and the presence
  /// marks at once, and the agenda has to rescan.
  Future<void> _onRestoreRemovedEvent(
    RestoreRemovedEvent event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    final notice = event.notice;
    final restored = notice.event.copyWith(
      startDate: _dateOnly(notice.event.startDate),
    );
    final CalendarEventService service;
    try {
      service = await _svc();
      await service.restoreCascade(
        restored,
        marks: notice.marks,
        descriptions: notice.descriptions,
        skips: notice.skips,
        alerts: notice.alerts,
      );
    } catch (e) {
      debugPrint('[CalendarBloc] Restore error: $e');
      return;
    }
    try {
      await (await NoteMoneyLedgerService.getInstance()).refresh(
        service.events,
      );
    } catch (e) {
      debugPrint('[CalendarBloc] Money ledger refresh error: $e');
    }
    unawaited(_reconcileAlerts(restored.id, AlertReconcileReason.eventChanged));
    _invalidateDayCache();
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(
      latest.copyWith(
        allEvents: service.events,
        holdsPartnerEvents: _holdsPartner(service.events),
        holdsSharedByMe: _holdsShared(service.events),
        selectedDay: restored.startDate,
        focusedDay: restored.startDate,
        membershipRevision: latest.membershipRevision + 1,
        occurrenceRevision: latest.occurrenceRevision + 1,
        presenceRevision: latest.presenceRevision + 1,
      ),
    );
  }

  Future<void> _onUpdateEvent(
    UpdateCalendarEvent event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    // The [DeleteCalendarEvent] guard, read the other way round:
    // `CalendarEventService.upsert` clears `is_deleted` under a fresh stamp,
    // so a save from a sheet that was still open when a pull tombstoned the
    // event would resurrect it on every device and the remote delete would
    // lose. An event the bloc no longer holds has nothing here to write.
    if (current is! CalendarPageLoaded ||
        !current.allEvents.any((e) => e.id == event.event.id)) {
      event.shareOutcome?.complete(ShareChange.none);
      return;
    }
    final normalized = event.event.copyWith(
      startDate: _dateOnly(event.event.startDate),
    );
    final CalendarEventService service;
    try {
      service = await _svc();
      await service.upsert(normalized);
    } catch (e) {
      debugPrint('[CalendarBloc] Update error: $e');
      event.shareOutcome?.complete(ShareChange.none);
      return;
    }
    await _persistAlerts(normalized.id, event.alerts, event.knownAlertIds);
    try {
      await (await NoteMoneyLedgerService.getInstance()).refresh(
        service.events,
      );
    } catch (e) {
      debugPrint('[CalendarBloc] Money ledger refresh error: $e');
    }
    unawaited(
      _reconcileAlerts(normalized.id, AlertReconcileReason.eventChanged),
    );
    _invalidateDayCache();
    final latest = state;
    if (latest is CalendarPageLoaded) {
      emit(
        latest.copyWith(
          allEvents: service.events,
          holdsPartnerEvents: _holdsPartner(service.events),
          holdsSharedByMe: _holdsShared(service.events),
        ),
      );
    }
    await _writeShare(normalized.id, event.shared, event.shareOutcome);
  }

  /// Persists an editor's alert set, between the event write and the reconcile.
  ///
  /// That order is the whole contract: the row has to exist before an alert
  /// can point at it, and the plan the reconcile derives is read from these
  /// rows — so a pass that overtook this write would arm the previous set and
  /// only correct itself at the next launch. A `null` set means the dispatch
  /// site never showed alerts, which is not the same as showing none.
  Future<void> _persistAlerts(
    String eventId,
    List<EventAlert>? alerts,
    Set<String>? knownIds,
  ) async {
    if (alerts == null) return;
    try {
      await _writeAlerts(eventId, alerts, knownIds: knownIds);
    } catch (e) {
      debugPrint('[CalendarBloc] Alert write error: $e');
    }
  }

  Future<void> _onDeleteEvent(
    DeleteCalendarEvent event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    final hasEvent = current.allEvents.any((e) => e.id == event.eventId);
    if (!hasEvent) return;
    final CalendarEventService service;
    try {
      service = await _svc();
      await service.deleteById(event.eventId);
    } catch (e) {
      debugPrint('[CalendarBloc] Delete error: $e');
      return;
    }
    _invalidateDayCache();
    // The delete cascaded the alert rows and the registry rows, but the
    // platform still holds the entries — cancelling them is exactly what this
    // pass is for.
    unawaited(
      _reconcileAlerts(event.eventId, AlertReconcileReason.eventChanged),
    );
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(
      latest.copyWith(
        allEvents: service.events,
        holdsPartnerEvents: _holdsPartner(service.events),
        holdsSharedByMe: _holdsShared(service.events),
      ),
    );
  }

  /// Writes one occurrence's description override.
  ///
  /// Deliberately does **not** invalidate the day cache: that cache answers
  /// "which events occur on this day", and description text is not one of its
  /// inputs. Ticking a checkbox therefore no longer wipes 512 memoized days,
  /// which is what the whole-event update path used to do. It also skips the
  /// money-ledger refresh — descriptions never feed the ledger.
  ///
  /// Bumping `occurrenceRevision` is what makes the emit survive: the state is
  /// `Equatable`, so an otherwise-identical copy would be dropped, and the
  /// agenda's identity-based row memo would keep serving stale text.
  ///
  /// A day's description is also what its reminder and Missed notice expand
  /// to (OS-4), so the edit re-arms the event's entries like a rename does.
  Future<void> _onSetOccurrenceDescription(
    SetOccurrenceDescription event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    if (_isPartners(current, event.eventId)) return;
    try {
      final service = await EventOccurrenceService.getInstance();
      await service.setDescription(event.eventId, event.day, event.description);
    } catch (e) {
      debugPrint('[CalendarBloc] Occurrence write error: $e');
      return;
    }
    unawaited(
      _reconcileAlerts(event.eventId, AlertReconcileReason.eventChanged),
    );
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(latest.copyWith(occurrenceRevision: latest.occurrenceRevision + 1));
  }

  /// Deletes one occurrence's override, returning that day to the event's
  /// template. Same cache reasoning as [_onSetOccurrenceDescription].
  Future<void> _onClearOccurrenceDescription(
    ClearOccurrenceDescription event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    if (_isPartners(current, event.eventId)) return;
    try {
      final service = await EventOccurrenceService.getInstance();
      await service.clearDescription(event.eventId, event.day);
    } catch (e) {
      debugPrint('[CalendarBloc] Occurrence clear error: $e');
      return;
    }
    unawaited(
      _reconcileAlerts(event.eventId, AlertReconcileReason.eventChanged),
    );
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(latest.copyWith(occurrenceRevision: latest.occurrenceRevision + 1));
  }

  /// Drops the day memos when — and **only** when — a presence mark is
  /// currently deciding membership.
  ///
  /// Presence is a rendering concern: a missed day still occurs, so normally
  /// "which events occur on this day" is unchanged and invalidating would wipe
  /// 512 memoized days for nothing. `missedOnly` is the exception it takes to
  /// break that: with it on, [eventsForDay] consults
  /// [CalendarGridFilters.allowsOccurrence], so a mark written afterwards
  /// changes what the memoized day contains. Gated on the filter rather than
  /// unconditional, so ticking a checkbox with no filter on stays as cheap as
  /// it has always been.
  void _invalidateIfPresenceIsMembership(CalendarPageLoaded current) {
    if (current.filters.hasOccurrenceAxis) _invalidateDayCache();
  }

  /// Records an explicit presence status for one occurrence.
  ///
  /// Same cache reasoning as [_onSetOccurrenceDescription], modulo
  /// [_invalidateIfPresenceIsMembership]: presence is a **rendering** concern
  /// unless a filter has made it a membership one. Nothing outside that gate
  /// may consult presence — the moment a bare presence check lands in
  /// [eventsForDay], `EventAgenda` or `.ics`, those surfaces start disagreeing
  /// about what exists.
  ///
  /// One handler for both directions since **v37**: marking a day present
  /// writes a row rather than tombstoning one, so the two halves of the old
  /// pair differ in nothing but the value they store.
  Future<void> _onSetOccurrencePresence(
    SetOccurrencePresence event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    try {
      final service = await EventPresenceService.getInstance();
      await service.setStatus(event.eventId, event.day, event.status);
    } catch (e) {
      debugPrint('[CalendarBloc] Presence write error: $e');
      return;
    }
    // Presence arms nothing, but a report digest's words count attendance
    // and a check's verdict is judged from it: a Sunday-night mark must
    // reach Monday's notification. Asked only when such a digest is on or a
    // check notifies, so a mark costs no pass otherwise. (A skip needs no
    // such line: its event-scoped reconcile is already a full re-plan.)
    if (AlertScheduler.reportDigestOrCheckNotifies) {
      unawaited(_reconcileAllAlerts(AlertReconcileReason.eventChanged));
    }
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    _invalidateIfPresenceIsMembership(latest);
    emit(
      latest.copyWith(
        occurrenceRevision: latest.occurrenceRevision + 1,
        presenceRevision: latest.presenceRevision + 1,
      ),
    );
  }

  /// Cancels one occurrence.
  ///
  /// The **inverse** of [_onSetOccurrencePresence] on the one axis that
  /// matters:
  /// a skip changes membership, so it *must* invalidate the day cache. Leaving
  /// it warm would keep serving an occurrence `occursOn` now denies, and the
  /// two would disagree for up to 512 memoized days.
  ///
  /// It bumps [CalendarPageLoaded.membershipRevision] rather than
  /// `occurrenceRevision`, because the agenda has to rescan rather than
  /// repaint — see the field's own note.
  Future<void> _onSetOccurrenceSkipped(
    SetOccurrenceSkipped event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    if (_isPartners(current, event.eventId)) return;
    try {
      final service = await EventSkipService.getInstance();
      await service.markSkipped(event.eventId, event.day);
    } catch (e) {
      debugPrint('[CalendarBloc] Skip write error: $e');
      return;
    }
    _invalidateDayCache();
    // Alerts follow the skip rule, never the presence one: a cancelled
    // occurrence does not exist, so whatever the OS holds for it has to go.
    unawaited(
      _reconcileAlerts(event.eventId, AlertReconcileReason.occurrenceChanged),
    );
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(latest.copyWith(membershipRevision: latest.membershipRevision + 1));
  }

  /// Restores one cancelled occurrence. Same cache reasoning as
  /// [_onSetOccurrenceSkipped], in the other direction: the occurrence comes
  /// back, so the memoized days that omit it are just as wrong.
  Future<void> _onClearOccurrenceSkipped(
    ClearOccurrenceSkipped event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    if (_isPartners(current, event.eventId)) return;
    try {
      final service = await EventSkipService.getInstance();
      await service.unskip(event.eventId, event.day);
    } catch (e) {
      debugPrint('[CalendarBloc] Skip clear error: $e');
      return;
    }
    _invalidateDayCache();
    unawaited(
      _reconcileAlerts(event.eventId, AlertReconcileReason.occurrenceChanged),
    );
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(latest.copyWith(membershipRevision: latest.membershipRevision + 1));
  }

  /// Applies a whole cancelled-days set — the editor's Save — as one write.
  ///
  /// [_onSetOccurrenceSkipped]'s cache, alert and revision rules exactly
  /// once, however many days moved; a Save that changed nothing writes
  /// nothing and emits nothing, so the grid and the agenda do not rescan.
  Future<void> _onSetOccurrenceSkips(
    SetOccurrenceSkips event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    if (_isPartners(current, event.eventId)) return;
    final bool changed;
    try {
      final service = await EventSkipService.getInstance();
      changed = await service.setSkips(event.eventId, event.days);
    } catch (e) {
      debugPrint('[CalendarBloc] Skip set error: $e');
      return;
    }
    if (!changed) return;
    _invalidateDayCache();
    unawaited(
      _reconcileAlerts(event.eventId, AlertReconcileReason.occurrenceChanged),
    );
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(latest.copyWith(membershipRevision: latest.membershipRevision + 1));
  }

  static DateTime _dateOnly(DateTime date) {
    return DateTime.utc(date.year, date.month, date.day);
  }

  /// Whether [eventId] is an event a partner shares, as [state] holds it —
  /// the guard of the five handlers that write a skipped day or a day's
  /// text, whose services keep no events to ask and whose one caller this
  /// bloc is. The database fences turn such a write into nothing, but the
  /// service would still publish it to its facade and the handler emit it:
  /// a cancelled day or an edited text that the next load takes back. An
  /// event's own writes are refused by `CalendarEventService` itself.
  static bool _isPartners(CalendarPageLoaded state, String eventId) =>
      state.allEvents.any((e) => e.id == eventId && e.fromPartner);

  /// Flips one alert on or off from the hub.
  ///
  /// Goes through the same [AlertWriter] the editor's save uses — the whole
  /// set, with one alert changed — so there is still exactly one write path
  /// for an event's alerts, and the same awaited-then-reconcile order. The set
  /// is read from the [EventAlerts] facade, which is configured by the time
  /// this state is `CalendarPageLoaded`.
  ///
  /// Bumps `occurrenceRevision`: an alert changes no membership, but the row
  /// badges are drawn from the facade inside memoized rows, and that revision
  /// is what re-renders them.
  Future<void> _onToggleEventAlert(
    ToggleEventAlert event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    final alerts = EventAlerts.alertsFor(event.eventId);
    var changed = false;
    final next = <EventAlert>[];
    for (final alert in alerts) {
      if (alert.id == event.alertId && alert.enabled != event.enabled) {
        changed = true;
        next.add(alert.copyWith(enabled: event.enabled));
      } else {
        next.add(alert);
      }
    }
    if (!changed) return;
    try {
      // Bounded by the very set the toggle was built from: a pull landing
      // between the facade read and the DAO's `SELECT` must not have its
      // delete undone — nor its alert tombstoned — by a switch that never
      // drew the row. `next` carries exactly the ids of `alerts`, so the
      // removal half is a no-op either way.
      await _writeAlerts(
        event.eventId,
        next,
        knownIds: {for (final alert in alerts) alert.id},
      );
    } catch (e) {
      debugPrint('[CalendarBloc] Alert toggle error: $e');
      return;
    }
    unawaited(
      _reconcileAlerts(event.eventId, AlertReconcileReason.eventChanged),
    );
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(latest.copyWith(occurrenceRevision: latest.occurrenceRevision + 1));
  }

  /// Writes my own alerts on one event and nothing of the event — the read
  /// sheet of a partner's event, whose event row is the partner's. The same
  /// [AlertWriter], then the reconcile, then the badge revision, in
  /// [_onToggleEventAlert]'s order and for its reasons.
  Future<void> _onSetEventAlerts(
    SetEventAlerts event,
    Emitter<CalendarPageState> emit,
  ) async {
    if (state is! CalendarPageLoaded) return;
    try {
      await _writeAlerts(event.eventId, event.alerts, knownIds: event.knownIds);
    } catch (e, st) {
      debugPrint('[CalendarBloc] Alert write error: $e\n$st');
      return;
    }
    unawaited(
      _reconcileAlerts(event.eventId, AlertReconcileReason.eventChanged),
    );
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(latest.copyWith(occurrenceRevision: latest.occurrenceRevision + 1));
  }

  /// Runs one event's handler to its end before the next starts, in the
  /// order they were added.
  static Stream<E> _oneAtATime<E>(
    Stream<E> events,
    Stream<E> Function(E) mapper,
  ) => events.asyncExpand(mapper);

  /// Copy to my calendar, handled as [_onCreateEvent] handles a create —
  /// the ledger refreshed, the copy's alerts reconciled (it inherits its
  /// category's), the day cache dropped in the emit's turn — then
  /// [CopySharedEvent.done] answered once the state holds the copy.
  Future<void> _onCopySharedEvent(
    CopySharedEvent event,
    Emitter<CalendarPageState> emit,
  ) async {
    if (state is! CalendarPageLoaded) {
      event.done.complete(null);
      return;
    }
    final CalendarEventService service;
    final CalendarEvent copy;
    try {
      service = await _svc();
      copy = await service.copyToMine(event.event, event.day);
    } catch (e, st) {
      debugPrint('[CalendarBloc] Copy error: $e');
      event.done.completeError(e, st);
      return;
    }
    try {
      await (await NoteMoneyLedgerService.getInstance()).refresh(
        service.events,
      );
    } catch (e) {
      debugPrint('[CalendarBloc] Money ledger refresh error: $e');
    }
    unawaited(_reconcileAlerts(copy.id, AlertReconcileReason.eventChanged));
    _invalidateDayCache();
    final latest = state;
    // The reader's day and month stay where they are: the copy is made from
    // the occurrence on screen, unlike a create, which jumps to its date.
    if (latest is CalendarPageLoaded) {
      emit(
        latest.copyWith(
          allEvents: service.events,
          holdsPartnerEvents: _holdsPartner(service.events),
          holdsSharedByMe: _holdsShared(service.events),
        ),
      );
    }
    event.done.complete(copy);
  }

  /// Routes the share switch to the share service and hands back what it
  /// wrote. Nothing is emitted here: the service announces the mark as an
  /// external change with a current cache, and that reload is the emit.
  Future<void> _onSetEventShared(
    SetEventShared event,
    Emitter<CalendarPageState> emit,
  ) => _writeShare(event.eventId, event.shared, event.outcome);

  /// Sets [eventId]'s own mark to [shared] — nothing when it is null — and
  /// answers [outcome] with what was written or with the error. The create
  /// and update handlers call it only once their row is stored, which is
  /// the order a mark needs: written first, it found no row and did nothing.
  Future<void> _writeShare(
    String eventId,
    bool? shared,
    Completer<ShareChange>? outcome,
  ) async {
    if (shared == null) {
      outcome?.complete(ShareChange.none);
      return;
    }
    try {
      final change = await (await _shareService()).setEventShared(
        eventId,
        shared,
      );
      outcome?.complete(change);
    } catch (e, st) {
      debugPrint('[CalendarBloc] Share write error: $e\n$st');
      outcome?.completeError(e, st);
    }
  }

  /// Re-renders what draws a category's alerts after the category editor
  /// wrote them: the same `occurrenceRevision` bump [_onToggleEventAlert]
  /// ends with, and for the same reason — no membership changed.
  void _onCategoryAlertsChanged(
    CategoryAlertsChanged event,
    Emitter<CalendarPageState> emit,
  ) {
    final current = state;
    if (current is! CalendarPageLoaded) return;
    emit(current.copyWith(occurrenceRevision: current.occurrenceRevision + 1));
  }

  /// Creates [SaveEventDigest.digest] when it has no id yet — the service
  /// mints the id and the position — else writes it back in place.
  ///
  /// An edit whose digest is gone is refused, [_onDeleteEventDigest]'s rule
  /// and the service's: a pull can tombstone the open row from another
  /// device, and an upsert would resurrect it under a stamp that beats that
  /// tombstone for good.
  ///
  /// A save equal to the stored digest writes nothing: an unchanged upsert
  /// would still bump `version` and could win a merge over a real edit made
  /// on another device. A create the service refuses (the cap) emits
  /// nothing: the hub hides Add digest at the cap and the sheet refuses
  /// first, so a refusal here is a race nobody needs told about.
  Future<void> _onSaveEventDigest(
    SaveEventDigest event,
    Emitter<CalendarPageState> emit,
  ) async {
    final digest = event.digest;
    await _writeDigest(emit, 'save', (writer) async {
      if (digest.id.isEmpty) return await writer.create(digest) != null;
      final live = EventDigests.byId(digest.id);
      if (live == null || live == digest) return false;
      await writer.update(digest);
      return true;
    });
  }

  Future<void> _onDeleteEventDigest(
    DeleteEventDigest event,
    Emitter<CalendarPageState> emit,
  ) async {
    await _writeDigest(emit, 'delete', (writer) async {
      if (EventDigests.byId(event.id) == null) return false;
      await writer.delete(event.id);
      return true;
    });
  }

  /// The switch alone ([DigestWriter.setEnabled]): never the payload, so a
  /// digest a newer build wrote is not re-encoded by this one.
  Future<void> _onToggleEventDigest(
    ToggleEventDigest event,
    Emitter<CalendarPageState> emit,
  ) async {
    await _writeDigest(emit, 'toggle', (writer) async {
      final digest = EventDigests.byId(event.id);
      if (digest == null || digest.enabled == event.enabled) return false;
      await writer.setEnabled(event.id, event.enabled);
      return true;
    });
  }

  /// The digest handlers' one shape, [_onToggleEventAlert]'s: the write, a
  /// full reconcile (D22), then the `occurrenceRevision` bump that makes the
  /// hub's consumer re-read. [write] answers whether it changed anything.
  Future<void> _writeDigest(
    Emitter<CalendarPageState> emit,
    String label,
    Future<bool> Function(DigestWriter writer) write,
  ) async {
    if (state is! CalendarPageLoaded) return;
    try {
      if (!await write(await _digestWriter())) return;
    } catch (e) {
      debugPrint('[CalendarBloc] Digest $label error: $e');
      return;
    }
    unawaited(_reconcileAllAlerts(AlertReconcileReason.eventChanged));
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(latest.copyWith(occurrenceRevision: latest.occurrenceRevision + 1));
  }

  @override
  Future<void> close() async {
    await _externalChanges.cancel();
    return super.close();
  }
}
