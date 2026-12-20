part of '../calendar_bloc.dart';

/// One day of an event: its own description, its presence and whether it
/// is skipped.
mixin _CalendarBlocOccurrences on _CalendarBlocEventWrites {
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

  /// Whether [eventId] is an event a partner shares, as [state] holds it —
  /// the guard of the five handlers that write a skipped day or a day's
  /// text, whose services keep no events to ask and whose one caller this
  /// bloc is. The database fences turn such a write into nothing, but the
  /// service would still publish it to its facade and the handler emit it:
  /// a cancelled day or an edited text that the next load takes back. An
  /// event's own writes are refused by `CalendarEventService` itself.
  static bool _isPartners(CalendarPageLoaded state, String eventId) =>
      state.allEvents.any((e) => e.id == eventId && e.fromPartner);
}
