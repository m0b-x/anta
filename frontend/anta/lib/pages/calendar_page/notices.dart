part of '../calendar_page.dart';

/// What other surfaces ask of the page and what it tells back: the quick
/// alarm and occurrence requests, the skip, removal and keep notices, and
/// the day or event the page was opened on.
mixin _CalendarNotices on _CalendarActions {
  /// Serves — and clears — a Quick Settings tile's or a launcher shortcut's
  /// request for the quick-alarm sheet (OS-5, **B9**), on today: the tile is
  /// "an alarm, now", whatever day the calendar happened to be showing. Taken
  /// only once the state can carry a create, so an early call leaves it
  /// pending for the loaded-state listener.
  void _serveQuickAlarmRequest() {
    if (!mounted) return;
    if (context.read<CalendarBloc>().state is! CalendarPageLoaded) return;
    if (!QuickAlarmRequest.instance.take()) return;
    final now = DateTime.now();
    unawaited(_quickAlarm(context, DateTime.utc(now.year, now.month, now.day)));
  }

  /// Serves — and clears — an upcoming notice's Skip (OS-3, **B6**): one
  /// bloc event that cancels the next fire, and a snackbar whose Undo is its
  /// exact inverse. Which event is `AlertSkipAction`'s decision; the request
  /// is taken only once the state can name the event, so an early call
  /// leaves it pending for the loaded-state listener.
  void _serveSkipNotice() {
    if (!mounted) return;
    final bloc = context.read<CalendarBloc>();
    final state = bloc.state;
    if (state is! CalendarPageLoaded) return;
    final payload = AlertSkipNotice.instance.take();
    if (payload == null) return;
    CalendarEvent? target;
    for (final event in state.allEvents) {
      if (event.id != payload.eventId) continue;
      target = event;
      break;
    }
    if (target == null) return;
    final now = DateTime.now();
    final action = AlertSkipAction.resolve(
      event: target,
      payload: payload,
      today: DateTime.utc(now.year, now.month, now.day),
    );
    if (action == null) return;
    bloc.add(action.apply);
    final l10n = AppLocalizations.of(context)!;
    CustomSnackbar.showWithAction(
      context,
      message: l10n.alertsSkippedSnack(target.title),
      actionLabel: l10n.undo,
      onAction: () => bloc.add(action.undo),
    );
  }

  /// Serves — and clears — the event an acknowledged alert deleted (**A3**).
  ///
  /// Two writes, both through the bloc: the reload is what drops the deleted
  /// event out of a state the page never saw change, and Undo hands the whole
  /// notice back, so the restore puts the event, its alerts, its presence
  /// marks, its day descriptions and its skipped days back under one stamp —
  /// the cascade took all four, and an Undo that carried only the alerts lost
  /// the other three for good, here and on every paired device.
  void _serveRemovalNotice() {
    if (!mounted) return;
    final notice = AlertRemovalNotice.instance.take();
    if (notice == null) return;
    final bloc = context.read<CalendarBloc>();
    // The delete went through the service, whose cache dropped the event:
    // re-emitting it is the whole reload.
    bloc.add(const RefreshCalendarView());
    final l10n = AppLocalizations.of(context)!;
    CustomSnackbar.showWithAction(
      context,
      message: l10n.eventAlertEventRemoved,
      actionLabel: l10n.undo,
      onAction: () => bloc.add(RestoreRemovedEvent(notice: notice)),
    );
  }

  /// Serves — and clears — a Keep taken on the alarm page.
  ///
  /// The write went through `CalendarEventService`, which tells nobody, so
  /// the bloc still holds the event with "remove after it rings" on and the
  /// day panel still says so. The reload is the whole answer: there is
  /// nothing to undo and nothing to announce — the alarm page said "kept".
  /// The service cached the write, so the reload is a re-emit with a fresh
  /// list, which is what [_predatesKeep] tells it by.
  ///
  /// Counted before it is taken. The notice is one flag for every calendar
  /// on the navigator — a note opened from the calendar leads to a second
  /// one through the drawer — and it goes to the first that hears it, the
  /// oldest, while the detail sheet that has to learn of the Keep is open on
  /// the one in front.
  void _serveKeepNotice() {
    if (!mounted) return;
    _keepsHeard++;
    if (!AlertKeepNotice.instance.take()) return;
    final bloc = context.read<CalendarBloc>();
    final state = bloc.state;
    if (!_initialTargetDone && state is CalendarPageLoaded) {
      _eventsBeforeKeep = state.allEvents;
    }
    bloc.add(const RefreshCalendarView());
  }

  /// Whether [state] may still hold an event as it was before a Keep taken
  /// on the alarm page: one is waiting to be served, or was served and its
  /// reload has not landed yet.
  ///
  /// The alarm page's Open event, pressed after Keep with no calendar on the
  /// stack, pushes this page with the kept event as its target while the
  /// app-wide bloc still holds that event from before the write. A detail
  /// sheet opened from that state says "Remove after it rings" about an
  /// event that was just kept, and an edit saved from it — or a task ticked
  /// in its description — writes the flag back.
  ///
  /// Told by the list, not by `membershipRevision`: a skip moves the
  /// revision and keeps the list, while every handler that replaces the list
  /// reads it from the service, where Keep's write already is.
  bool _predatesKeep(CalendarPageLoaded state) =>
      AlertKeepNotice.instance.hasPending ||
      identical(state.allEvents, _eventsBeforeKeep);

  /// Serves — and clears — a request published by
  /// `AppNavigator.toCalendarOccurrence` while this page was already on the
  /// stack.
  void _serveOccurrenceRequest() {
    if (!mounted) return;
    final request = AppNavigator.pendingCalendarOccurrence.value;
    if (request == null) return;
    // A calendar the overview pushed sits over another: the request is the
    // top one's, and this one leaves it standing for it.
    final route = ModalRoute.of(context);
    if (route != null && !AppNavigator.servesCalendarOccurrence(route)) {
      return;
    }
    // Cleared before it is acted on: `_openOccurrence` opens a sheet, and a
    // request left standing would be replayed by the next page to mount.
    AppNavigator.pendingCalendarOccurrence.value = null;
    _openOccurrence(
      context.read<CalendarBloc>().state,
      request.day,
      request.eventId,
    );
  }

  /// Selects the requested day and opens the requested event's detail sheet,
  /// exactly once.
  ///
  /// The selection is dispatched as `navigation`, not `grid` or `agendaRow`:
  /// arriving from a notification is not the user scrolling a list, and the
  /// agenda's anchor must not be truncated by it.
  void _applyInitialTarget(CalendarPageState state) {
    if (_initialTargetDone) return;
    if (state is! CalendarPageLoaded) return;
    // Left to the loaded-state listener, which serves it from the reload
    // the Keep is answered with.
    if (_predatesKeep(state)) return;
    _initialTargetDone = true;
    _eventsBeforeKeep = null;
    _openOccurrence(state, widget.initialDay, widget.initialEventId);
  }

  /// Selects [requested] and opens [eventId]'s detail sheet on it.
  ///
  /// Shared by the cold path (`initialDay` / `initialEventId`, served once)
  /// and the warm one (a request published while this page was already up,
  /// which can arrive again and again), so a tap lands in exactly the same
  /// place either way.
  ///
  /// On the Mac the details that are open give way: they stand beside a card
  /// of the day that is left here. So does an occurrence asked for before this
  /// one and still to be opened, for this one's day is shown by then. Neither
  /// for a page opened on nothing, which is told so by the first state it
  /// hears of, a click's.
  void _openOccurrence(
    CalendarPageState state,
    DateTime? requested,
    String? eventId,
  ) {
    if (state is! CalendarPageLoaded) return;
    Future<void>? left;
    if (MacLayout.active && (requested != null || eventId != null)) {
      _occurrencesAsked++;
      left = _sheets.leaveDetails();
    }
    final asked = _occurrencesAsked;

    final day = requested == null
        ? state.selectedDay
        : DateTime.utc(requested.year, requested.month, requested.day);
    if (requested != null) {
      // The alert's day is a move like a tapped one (D25), and wins over a
      // date adopted on the way here.
      _linkedDate.picked(day);
      context.read<CalendarBloc>().add(
        SelectCalendarDay(
          day: day,
          focusedDay: day,
          source: CalendarSelectionSource.navigation,
        ),
      );
    }

    if (eventId == null) return;
    CalendarEvent? target;
    for (final event in state.allEvents) {
      if (event.id != eventId) continue;
      target = event;
      break;
    }
    // An event deleted between the alert firing and the tap simply lands on
    // its day with nothing open — better than an error for something that is
    // genuinely gone.
    if (target == null) return;
    final event = target;
    // After the frame the selection lands in, so the sheet opens over the day
    // it describes rather than over the previous one.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (left != null) await left;
      if (!mounted || asked != _occurrencesAsked) return;
      unawaited(_sheets.openDetail(context, event, day));
    });
    // A request served by the page already on top pops nothing, and a day
    // already selected changes nothing on screen: without a frame asked
    // for, the callback above would wait for an unrelated one.
    WidgetsBinding.instance.ensureVisualUpdate();
  }
}
