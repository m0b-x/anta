part of '../calendar_bloc.dart';

/// Creating, restoring, updating and deleting an event, with the alerts and
/// the share a saved event carries.
mixin _CalendarBlocEventWrites on _CalendarBlocAlertsAndShares {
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

  /// What the delete takes is captured before it, and only for a caller that
  /// asked ([DeleteCalendarEvent.removed]): four reads no other delete needs.
  /// A capture that fails keeps the event, or its Undo would lose the rest.
  Future<void> _onDeleteEvent(
    DeleteCalendarEvent event,
    Emitter<CalendarPageState> emit,
  ) async {
    final current = state;
    if (current is! CalendarPageLoaded ||
        !current.allEvents.any((e) => e.id == event.eventId)) {
      event.removed?.complete(null);
      return;
    }
    final CalendarEventService service;
    RemovedEventNotice? notice;
    try {
      service = await _svc();
      if (event.removed != null) {
        notice = await _noticeOf(service, event.eventId);
      }
      await service.deleteById(event.eventId);
    } catch (e) {
      debugPrint('[CalendarBloc] Delete error: $e');
      event.removed?.complete(null);
      return;
    }
    event.removed?.complete(notice);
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

  /// The event of [id] as it is stored, with all its delete takes along; null
  /// when it is gone already.
  Future<RemovedEventNotice?> _noticeOf(
    CalendarEventService service,
    String id,
  ) async {
    final event = service.events.where((e) => e.id == id).firstOrNull;
    if (event == null) return null;
    final captured = await service.captureCascade(id);
    return (
      event: event,
      alerts: captured.alerts,
      marks: captured.marks,
      descriptions: captured.descriptions,
      skips: captured.skips,
      at: DateTime.now(),
    );
  }
}
