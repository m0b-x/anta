part of '../calendar_bloc.dart';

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

/// What the calendar bloc holds between events: the service's seed, the
/// injected writers, the day, month and share caches, and the loads'
/// generation. [CalendarBloc] is this class with the mixins of the sibling
/// files applied in the order it lists them, and each of them sees only the
/// ones before it.
abstract class _CalendarBlocBase
    extends Bloc<CalendarPageEvent, CalendarPageState> {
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

  /// Bumped by every load and external reload; one that finds it moved on
  /// after its awaits lost the race and emits nothing.
  int _loadGeneration = 0;

  /// Set by an external change that arrives before the first load has
  /// emitted; that load may already have read the table, so it reads once
  /// more before emitting. A flag rather than a generation bump: a bump would
  /// make the first load lose its race and nothing would ever emit.
  bool _externalChangeBeforeLoaded = false;

  /// Whether the constructor's seed has already been consumed.
  ///
  /// Tracked separately from `_service != null` so a seed that **failed** is
  /// never awaited twice: a rejected future stays rejected, so retrying it
  /// would strand the bloc forever — every later create/update/delete silently
  /// no-op, and even a database switch could not recover it.
  bool _seedConsumed = false;

  // [CalendarBloc]'s constructor keeps the public parameters and their
  // defaults; it resolves them and hands them over to the fields here.
  _CalendarBlocBase({
    required FutureOr<CalendarEventService> seed,
    required AlertReconciler reconcileAlerts,
    required AlertWriter writeAlerts,
    required AllAlertsReconciler reconcileAllAlerts,
    required Future<DigestWriter> Function() digestWriter,
    required Future<ShareService> Function() shareService,
  }) : _seed = seed,
       _reconcileAlerts = reconcileAlerts,
       _writeAlerts = writeAlerts,
       _reconcileAllAlerts = reconcileAllAlerts,
       _digestWriter = digestWriter,
       _shareService = shareService,
       super(const CalendarPageInitial());
}

DateTime _dateOnly(DateTime date) {
  return DateTime.utc(date.year, date.month, date.day);
}
