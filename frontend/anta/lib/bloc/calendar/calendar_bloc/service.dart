part of '../calendar_bloc.dart';

/// Which [CalendarEventService] the handlers work on: the constructor's seed
/// once, then `getInstance()`, and whether its cache was just read.
mixin _CalendarBlocService on _CalendarBlocBase {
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

  /// The service whose cache this bloc may emit as it stands: the one it
  /// already resolved, while no restore or switch has replaced the store and
  /// its last read succeeded. Null when only a read will do.
  CalendarEventService? _currentService() {
    if (isStale) return null;
    final service = _service;
    if (service == null || service.lastLoadFailed) return null;
    return service;
  }
}
