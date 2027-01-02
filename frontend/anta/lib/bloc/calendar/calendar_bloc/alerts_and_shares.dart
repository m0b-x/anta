part of '../calendar_bloc.dart';

/// Runs one event's handler to its end before the next starts, in the
/// order they were added.
Stream<E> _oneAtATime<E>(Stream<E> events, Stream<E> Function(E) mapper) =>
    events.asyncExpand(mapper);

/// An event's alerts and its share, a partner's event copied as mine, and
/// the digests: the writes the editor and the sheets dispatch beside the
/// event itself.
mixin _CalendarBlocAlertsAndShares on _CalendarBlocLoading {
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
    if (current is! CalendarPageLoaded) {
      event.written?.complete(false);
      return;
    }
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
    if (!changed) {
      event.written?.complete(true);
      return;
    }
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
      event.written?.complete(false);
      return;
    }
    event.written?.complete(true);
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
    }, written: event.written);
  }

  /// The digest handlers' one shape, [_onToggleEventAlert]'s: the write, a
  /// full reconcile (D22), then the `occurrenceRevision` bump that makes the
  /// hub's consumer re-read. [write] answers whether it changed anything;
  /// [written] is [ToggleEventAlert.written]'s, for the toggle alone.
  Future<void> _writeDigest(
    Emitter<CalendarPageState> emit,
    String label,
    Future<bool> Function(DigestWriter writer) write, {
    Completer<bool>? written,
  }) async {
    if (state is! CalendarPageLoaded) {
      written?.complete(false);
      return;
    }
    final bool hasChanged;
    try {
      hasChanged = await write(await _digestWriter());
    } catch (e) {
      debugPrint('[CalendarBloc] Digest $label error: $e');
      written?.complete(false);
      return;
    }
    written?.complete(true);
    if (!hasChanged) return;
    unawaited(_reconcileAllAlerts(AlertReconcileReason.eventChanged));
    final latest = state;
    if (latest is! CalendarPageLoaded) return;
    emit(latest.copyWith(occurrenceRevision: latest.occurrenceRevision + 1));
  }
}
