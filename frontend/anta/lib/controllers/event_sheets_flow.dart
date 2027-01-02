import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../constants/app_constants.dart';
import '../constants/app_theme.dart';
import '../constants/calendar_bounds.dart';
import '../constants/calendar_categories.dart';
import '../constants/event_alerts.dart';
import '../constants/event_presence.dart';
import '../constants/occurrence_descriptions.dart';
import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_event.dart';
import '../models/event_alert.dart';
import '../models/note_metadata.dart';
import '../models/partner_look.dart';
import '../models/recurrence_rule.dart';
import '../models/share_overview.dart';
import '../models/share_settings.dart';
import '../repositories/note_repository.dart';
import '../services/alert_scheduler.dart';
import '../services/app_navigator.dart';
import '../services/calendar_event_service.dart';
import '../services/category_suggestion_service.dart';
import '../services/note_storage_service.dart';
import '../services/pairing_service.dart';
import '../services/settings_service.dart';
import '../services/share_service.dart';
import '../utils/alert_countdown.dart';
import '../utils/custom_snackbar.dart';
import '../utils/mark_verb_labels.dart';
import '../utils/markdown_color_syntax.dart';
import '../utils/markdown_link_patterns.dart';
import '../utils/share_copy.dart';
import '../utils/sheet_guard.dart';
import '../utils/wiki_link_title.dart';
import '../widgets/alert_editor_sheet.dart';
import '../widgets/calendar_date_picker_sheet.dart';
import '../widgets/event_description_sheet.dart';
import '../widgets/event_detail_sheet.dart';
import '../widgets/event_editor_sheet.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/form_sheet_presenter.dart';
import '../widgets/overlay_snackbar.dart';
import '../widgets/shared_event_sheet.dart';
import 'alert_permission_check.dart';

/// An event's trip through its sheets — the detail sheet, and from it the
/// editor, the quick description edit, the dates picker, a skip, the linked
/// note or a wiki link — for every page that opens one: the calendar and the
/// overview (D14 · A), so a row tap on either lands on the same trip.
///
/// Owned by the page's state and holding no [BuildContext]: each entry takes
/// the caller's, so every sheet opens over the page that asked and every
/// write goes through `context.read<CalendarBloc>()`, the one path
/// persistence takes. What the trip reads off the page — its appearance, its
/// palette, how many Keeps it has heard of — comes through getters read when
/// needed, never copied at construction, because each changes under a trip
/// already under way.
class EventSheetsFlow {
  EventSheetsFlow({
    required SheetGuard guard,
    required CalendarAppearance Function() appearance,
    required MarkdownColorPalette Function() palette,
    required int Function() keepsHeard,
    PartnerLook Function()? partnerLook,
    FutureOr<ShareAvailability> Function()? shareAvailability,
  }) : _guard = guard,
       _appearance = appearance,
       _palette = palette,
       _keepsHeard = keepsHeard,
       _partnerLook = partnerLook ?? _noPartner,
       _shareAvailability = shareAvailability ?? _readShareAvailability;

  /// The page's one sheet slot, shared with the page's other sheets.
  final SheetGuard _guard;

  final CalendarAppearance Function() _appearance;

  /// Resolved markdown palette, so an event's description renders with the
  /// user's custom colours in the detail sheet.
  final MarkdownColorPalette Function() _palette;

  /// How many Keeps the page has heard of; see [_detailSheetLoop].
  final int Function() _keepsHeard;

  /// The page's look for a partner's event and the partner's name, which
  /// the read sheet of one draws and says. A page that draws no partner's
  /// event leaves it out.
  final PartnerLook Function() _partnerLook;

  static PartnerLook _noPartner() => const PartnerLook();

  /// Whether the database can share now, read as the editor opens and handed
  /// to it the way the busy-day lookup is (§6.1): the form itself never asks
  /// a service. A value when it is known at once, so the editor opens on
  /// the tap's own frame. Injected so a suite decides the answer.
  final FutureOr<ShareAvailability> Function() _shareAvailability;

  /// Not paired straight from the pairing service's cache when that is
  /// built and holds no pair — someone who never paired waits on nothing
  /// new and opens nothing for sharing (§9) — else the share service's
  /// answer. Nothing in memory tells a never-paired database from a paired
  /// one before either service is built, so that first ask still opens the
  /// share service, which builds the pairing one.
  static FutureOr<ShareAvailability> _readShareAvailability() {
    if (PairingService.pairedInMemory == false) return const ShareNotPaired();
    return _openShareAvailability();
  }

  /// The share service's answer, or not paired when sharing cannot be
  /// opened: the form then looks as it did before sharing existed, which is
  /// the honest reading of "no share is possible here".
  static Future<ShareAvailability> _openShareAvailability() async {
    try {
      return (await ShareService.getInstance()).availability;
    } catch (e) {
      debugPrint('[EventSheetsFlow] share availability not read: $e');
      return const ShareNotPaired();
    }
  }

  /// The event's own share mark as the service's cache holds it, which a
  /// share act refreshes as it writes; null when it cannot be read or the
  /// event has gone, and the caller keeps what it knew.
  static Future<bool?> _storedMarkOf(String id) async {
    try {
      final events = (await CalendarEventService.getInstance()).events;
      for (final event in events) {
        if (event.id == id) return event.markedShared;
      }
    } catch (e, st) {
      debugPrint('[EventSheetsFlow] share mark not read: $e\n$st');
    }
    return null;
  }

  /// Shows an event read-only first, then routes whatever the user chose
  /// there. Tapping a day-panel row used to drop straight into the edit form;
  /// now that descriptions are real content, the first thing a tap does is
  /// show them.
  ///
  /// Ticking a description checkbox there rewrites the description in place,
  /// so [current] tracks the latest version and the routed actions carry it —
  /// otherwise "edit" would reopen the form on the pre-tick text. A
  /// per-occurrence tick never touches [current]: it writes one day's row,
  /// leaving the event (and its template) exactly as it was.
  ///
  /// Editing re-enters rather than ending the trip: saving the form or backing
  /// out of it returns here, and so does a quick description edit. The three
  /// exits are the ones where reopening would describe something that is no
  /// longer there or in the way — opening the linked note (a full page), a
  /// delete, and a skip (the occurrence stops existing) — plus dismissing the
  /// sheet itself.
  ///
  /// A partner's event opens its read sheet instead, from every list, the
  /// grid, a search result and an alert tap alike — this door and
  /// [openEditor] are the only ways into an event's sheets (§6.9).
  ///
  /// [anchor] is the context of the title or the card that was clicked: on the
  /// Mac the details stand beside it, each time the trip comes back to them.
  /// An event that was asked for from elsewhere has none.
  Future<void> openDetail(
    BuildContext context,
    CalendarEvent event,
    DateTime day, {
    BuildContext? anchor,
  }) => _guard.run<void>(
    () => event.fromPartner
        ? _sharedSheetTrip(context, event, day, anchor: anchor)
        : _detailSheetLoop(context, event, day, anchor: anchor),
  );

  /// The slot of a trip that has shown nothing yet: a partner's event is read
  /// up on first.
  Future<void>? _reading;

  /// Whether that trip is to end where it would show something.
  bool _isCalledOff = false;

  /// The route the trip stands at that holds nothing to lose, its details or a
  /// menu; known on the Mac alone.
  ModalRoute<dynamic>? _resting;

  void _startReading() {
    _reading = _guard.freed;
    _isCalledOff = false;
  }

  /// Waits for [answer], that of a route which has just been shown over
  /// [context] and holds nothing to lose.
  Future<T?> _restAt<T>(BuildContext context, Future<T?> answer) {
    _reading = null;
    return MacLayout.active ? _whileAt(context, answer) : answer;
  }

  Future<T?> _whileAt<T>(BuildContext context, Future<T?> answer) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    // A push is heard of in the call that makes it.
    for (final route in AppNavigator.routeObserver.mountedRoutes) {
      if (route.isCurrent && identical(route.navigator, navigator)) {
        _resting = route;
      }
    }
    try {
      return await answer;
    } finally {
      _resting = null;
    }
  }

  /// Ends the trip under way on the Mac where nothing can be lost by it, so
  /// that another event's details can take the place of its own: at them, at the
  /// menu of an event or a day, or before any. What lies over the details may be
  /// a form, and then they stay. Completes with the trip.
  Future<void> leaveDetails() async {
    final freed = _guard.freed;
    if (identical(_reading, freed)) {
      _isCalledOff = true;
    } else if (_resting case final route? when route.isCurrent) {
      route.navigator!.pop();
    } else {
      return;
    }
    await freed;
  }

  /// The Mac's context menu of [event] on [day], at the global point [at]:
  /// what its details offer, done without opening them first.
  Future<void> openMenu(
    BuildContext context,
    CalendarEvent event,
    DateTime day, {
    required Offset at,
  }) => _guard.run<void>(
    () => event.fromPartner
        ? _sharedMenuTrip(context, event, day, at)
        : _menuTrip(context, event, day, at),
  );

  Future<void> _menuTrip(
    BuildContext context,
    CalendarEvent event,
    DateTime day,
    Offset at,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final bloc = context.read<CalendarBloc>();
    final isMissed = EventPresence.isMissed(event, day);
    final hasDescription =
        OccurrenceDescriptions.descriptionFor(event, day)?.trim().isNotEmpty ??
        false;
    final offer = await showMenuAt(context, at, [
      for (final offer in eventOffersOn(event, day))
        _menuItem(offer, switch (offer) {
          EventOffer.edit => l10n.edit,
          EventOffer.editDescription =>
            hasDescription
                ? l10n.eventDescriptionEdit
                : l10n.eventDescriptionAdd,
          EventOffer.showDates => l10n.eventDatesLabel,
          EventOffer.addDate => l10n.eventAddDate,
          // The sheet's pair shows both states; a menu, the one to go to.
          EventOffer.mark =>
            isMissed
                ? markVerbLabel(l10n, effectiveFor(event))
                : l10n.eventPresenceMissed,
          EventOffer.cancel => l10n.eventCancelEvent,
          EventOffer.restore => l10n.eventRestoreEvent,
          EventOffer.skip => l10n.eventSkipOccurrence,
          EventOffer.openNote => l10n.eventLinkedNote,
        }),
    ]);
    if (offer == null || !context.mounted) return;
    // The menu can have stood open over a pull or a Keep.
    final current = _heldBy(bloc, event);
    if (current == null) {
      CustomSnackbar.showError(context, l10n.eventNoLongerExists);
      return;
    }
    switch (offer) {
      case EventOffer.edit:
        await editorSheet(context, initialEvent: current, occurrenceDay: day);
      case EventOffer.editDescription:
        await _quickEditDescription(context, bloc, current, day, null);
      case EventOffer.showDates:
      case EventOffer.addDate:
        final updated = await _editExplicitDates(
          context,
          current,
          anchor: null,
          view: _datesViewOf(isWholeSet: offer == EventOffer.showDates),
        );
        if (updated != null) _saveDates(bloc, current, updated);
      case EventOffer.mark:
        setOccurrencePresence(bloc, current.id, day, !isMissed);
      case EventOffer.cancel:
        // The mark the cancel clears, which its undo writes back.
        final mark = EventPresence.marksFor(current.id)[day];
        _setCancelled(bloc, current.id, day, true);
        CustomSnackbar.showWithAction(
          context,
          message: l10n.eventCancelled,
          actionLabel: l10n.undo,
          onAction: () =>
              _setCancelled(bloc, current.id, day, false, restore: mark),
        );
      case EventOffer.restore:
        _setCancelled(bloc, current.id, day, false);
      case EventOffer.skip:
        _skipOccurrence(context, bloc, current.id, day);
      case EventOffer.openNote:
        await openLinkedNote(context, current);
    }
  }

  /// A partner's event offers what [SharedEventSheet] does.
  Future<void> _sharedMenuTrip(
    BuildContext context,
    CalendarEvent event,
    DateTime day,
    Offset at,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final bloc = context.read<CalendarBloc>();
    final name = ShareCopy.partnerName(l10n, _partnerLook().name);
    _startReading();
    final note = await _readPartnersNote(event.noteId);
    if (!context.mounted || _isCalledOff) return;
    final offers = sharedEventOffersOn(
      ownAlerts: EventAlerts.alertsFor(event.id).length,
      shareAlerts: EventAlerts.shareAlerts,
      note: note,
    );
    final offer = await showMenuAt(context, at, [
      for (final MapEntry(key: offer, value: isEnabled) in offers.entries)
        _menuItem(offer, switch (offer) {
          SharedEventOffer.addAlert => l10n.eventAlertAdd,
          SharedEventOffer.openNote => l10n.eventLinkedNote,
          SharedEventOffer.copy => l10n.sharedEventCopy,
        }, isEnabled: isEnabled),
    ]);
    if (offer == null || !context.mounted) return;
    final current = _heldBy(bloc, event);
    if (current == null || !current.fromPartner) {
      _sayGone(context, name);
      return;
    }
    switch (offer) {
      case SharedEventOffer.addAlert:
        await _addAlertToShared(context, bloc, current, name);
      case SharedEventOffer.openNote:
        // Asked again: the note can have left under the open menu.
        final note = await _readPartnersNote(current.noteId);
        if (note == null || !context.mounted) return;
        await _openPartnersNote(context, note);
      case SharedEventOffer.copy:
        final copy = await _copyToMine(context, bloc, current, day);
        if (copy == null || !context.mounted) return;
        await _openCopy(context, copy, day, name);
    }
  }

  static FormMenuItem<T> _menuItem<T extends Enum>(
    T offer,
    String label, {
    bool isEnabled = true,
  }) => FormMenuItem(
    value: offer,
    label: label,
    enabled: isEnabled,
    identifier: SemanticsIds.calendarEventMenu(offer.name),
  );

  /// The menu of [items] at the global point [at], inside the slot its caller
  /// holds: an event's, and the page's own of a day. [leaveDetails] closes it.
  Future<T?> showMenuAt<T>(
    BuildContext context,
    Offset at,
    List<FormMenuItem<T>> items,
  ) => _restAt(
    context,
    showFormMenu<T>(
      context,
      at: at,
      isChoice: false,
      selected: null,
      menuWidth: AppTheme.menuWidth,
      items: items,
    ),
  );

  /// [event] as [bloc] holds it now, null once it does not. Before it has
  /// loaded it knows of none, which is not the same as knowing this one is
  /// gone.
  static CalendarEvent? _heldBy(CalendarBloc bloc, CalendarEvent event) {
    final state = bloc.state;
    if (state is! CalendarPageLoaded) return event;
    for (final held in state.allEvents) {
      if (held.id == event.id) return held;
    }
    return null;
  }

  /// One more alert of mine on a partner's [event], drafted from the defaults
  /// and written as its read sheet does both. The event can leave under the
  /// open form, and an alert on it would then be kept where nothing shows it.
  Future<void> _addAlertToShared(
    BuildContext context,
    CalendarBloc bloc,
    CalendarEvent event,
    String name,
  ) async {
    AlertSettings? defaults;
    try {
      defaults = await (await SettingsService.getInstance()).getAlertSettings();
    } catch (e, st) {
      debugPrint('[EventSheetsFlow] alert defaults not read: $e\n$st');
    }
    if (!context.mounted) return;
    final result = await AlertEditorSheet.show(
      context,
      alert: AlertEditorSheet.draft(
        eventId: event.id,
        allDay: event.allDay,
        timedDefault: defaults?.timedDefault,
        allDayDefault: defaults?.allDayDefault,
      ),
      event: event,
      canRemove: false,
    );
    if (result is! AlertEditorSaved || !context.mounted) return;
    final held = _heldBy(bloc, event);
    if (held == null || !held.fromPartner) {
      _sayGone(context, name);
      return;
    }
    final own = EventAlerts.alertsFor(event.id);
    bloc.add(
      SetEventAlerts(
        eventId: event.id,
        alerts: [...own, result.alert],
        knownIds: {for (final alert in own) alert.id},
      ),
    );
    unawaited(AlertPermissionCheck.afterSave(context));
  }

  /// A partner's event, read (§6.9): its sheet, writing my own alerts on it
  /// as they are made, then — after Copy to my calendar — the copy in the
  /// editor with one word that it is a copy, or — when the event left under
  /// the open sheet — one word that it did.
  Future<void> _sharedSheetTrip(
    BuildContext context,
    CalendarEvent event,
    DateTime day, {
    BuildContext? anchor,
  }) async {
    final bloc = context.read<CalendarBloc>();
    final l10n = AppLocalizations.of(context)!;
    final look = _partnerLook();
    final name = ShareCopy.partnerName(l10n, look.name);
    AlertSettings? alertSettings;
    ShareAlerts? shareAlerts;
    _startReading();
    try {
      final settings = await SettingsService.getInstance();
      alertSettings = await settings.getAlertSettings();
      shareAlerts = await settings.getShareAlerts();
    } catch (e, st) {
      // The sheet still opens: a new alert is drafted without the defaults
      // and the published setting answers what may ring.
      debugPrint('[EventSheetsFlow] shared sheet settings: $e\n$st');
    }
    if (!context.mounted || _isCalledOff) return;
    final exit = await _restAt(
      context,
      SharedEventSheet.show(
        context,
        anchor: anchor,
        event: event,
        day: day,
        partner: look,
        colorPalette: _palette(),
        changes: _followed(bloc, event.id),
        shareAlerts: shareAlerts,
        alertSettings: alertSettings,
        onAlertsChanged: (alerts, {required knownIds, required added}) {
          bloc.add(
            SetEventAlerts(
              eventId: event.id,
              alerts: alerts,
              knownIds: knownIds,
            ),
          );
          if (added) unawaited(AlertPermissionCheck.afterSave(context));
        },
        onCopy: () => _copyToMine(context, bloc, event, day),
        onOpenWikiLink: (title) =>
            _openWikiLink(context, title, fromPartner: true),
        resolveNote: _partnersNote,
      ),
    );
    if (!context.mounted) return;
    switch (exit) {
      case null:
        return;
      case SharedEventOpenNote(:final note):
        await _openPartnersNote(context, note);
      case SharedEventGone():
        _sayGone(context, name);
      case SharedEventCopied(:final copy):
        await _openCopy(context, copy, day, name);
    }
  }

  static Future<void> _openPartnersNote(
    BuildContext context,
    NoteMetadata note,
  ) => AppNavigator.toNoteEditor(
    context,
    folderId: note.folderId,
    noteId: note.id,
    metadata: note,
  );

  /// A partner's event left while its sheet or its menu was open: [name] is
  /// the partner's as it opened, for the pair can have ended with it.
  static void _sayGone(BuildContext context, String name) => _say(
    context,
    ShareCopy.sentence(AppLocalizations.of(context)!.shareGoneEvent(name)),
  );

  /// A message of the trip, over whichever of its sheets is open.
  ///
  /// It is raised with the page's context, and on the Mac a message sits in
  /// what raised it: while a panel lies over the window that is the window,
  /// and over the bare page and beside a popover the page's column.
  static void _say(
    BuildContext context,
    String message, {
    Duration duration = AppConstants.snackbarDuration,
  }) => OverlaySnackbar.showContent(
    context,
    content: Text(message),
    duration: duration,
    area: _isPanelOpen ? SnackbarArea.window : null,
  );

  /// Whether one of the Mac's panels lies over the window. Told by the routes:
  /// the slot is held for a popover and between two sheets as well.
  static bool get _isPanelOpen => AppNavigator.routeObserver.mountedRoutes.any(
    (route) => route is FormPanelRoute && route.isActive,
  );

  /// [copy] of an event of [name]'s, just made, in the editor.
  Future<void> _openCopy(
    BuildContext context,
    CalendarEvent copy,
    DateTime day,
    String name,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    void say() => _say(context, l10n.sharedEventCopied(name));
    final isMac = MacLayout.active;
    final editor = editorSheet(
      context,
      initialEvent: copy,
      occurrenceDay: day,
      onOpen: isMac ? say : null,
    );
    // Raised once the editor's route is in, on the overlay above it:
    // the copy is what the editor shows, and the line says it no longer
    // follows the partner's event. The Mac waits for the route itself, which
    // is not in yet where the share service has to be asked first.
    if (!isMac) say();
    await editor;
  }

  /// The note a partner's event links, flagged, when it lies here as the
  /// partner's — the only note that event's sheet may open (§6.9 item 2).
  /// A note of mine or one not on this phone answers null.
  static Future<NoteMetadata?> _partnersNote(String noteId) async {
    final note = await GetIt.I<NoteStorageService>().getNoteMetadata(noteId);
    return note != null && note.fromPartner ? note : null;
  }

  /// [_partnersNote] for a menu: no link and a lookup that throws offer no
  /// note, as the read sheet shows no row for either.
  static Future<NoteMetadata?> _readPartnersNote(String? noteId) async {
    if (noteId == null) return null;
    try {
      return await _partnersNote(noteId);
    } catch (e) {
      debugPrint('[EventSheetsFlow] linked note not read: $e');
      return null;
    }
  }

  /// The event [id] as [bloc] holds it after each change, or null once it
  /// holds it no more — what the read sheet follows while open.
  static Stream<CalendarEvent?> _followed(CalendarBloc bloc, String id) =>
      bloc.stream.where((state) => state is CalendarPageLoaded).map((state) {
        for (final event in (state as CalendarPageLoaded).allEvents) {
          if (event.id == id) return event;
        }
        return null;
      }).distinct();

  /// Copy to my calendar, made by the bloc as a create is, which answers
  /// once it holds the copy — so the editor it opens in finds it there
  /// (`_blocHolds`). Null when it could not be made — the sheet stays open,
  /// and says why.
  Future<CalendarEvent?> _copyToMine(
    BuildContext context,
    CalendarBloc bloc,
    CalendarEvent event,
    DateTime day,
  ) async {
    try {
      final done = Completer<CalendarEvent?>();
      bloc.add(CopySharedEvent(event: event, day: day, done: done));
      return await done.future;
    } catch (e, st) {
      debugPrint('[EventSheetsFlow] copy to my calendar failed: $e\n$st');
      if (context.mounted) {
        _say(context, AppLocalizations.of(context)!.error('$e'));
      }
      return null;
    }
  }

  /// The loop itself, unguarded so the trip it runs — detail, editor, quick
  /// description edit — can reopen freely inside the one slot [_guard] took
  /// at the top.
  Future<void> _detailSheetLoop(
    BuildContext context,
    CalendarEvent event,
    DateTime day, {
    BuildContext? anchor,
  }) async {
    final bloc = context.read<CalendarBloc>();
    var current = event;
    // The occurrence write is dispatched, not awaited, and the sheet pops in
    // the same turn — so the next sheet can mount before it lands. Carry the
    // text forward rather than letting it race the database.
    String? pendingOccurrence;
    // An alarm can ring over this trip, and a Keep taken on its page reaches
    // the bloc and nothing here: the open sheet goes on holding the event as
    // it opened on, "remove after it rings" still set, and whatever the trip
    // saves is the whole event. So a task ticked in that sheet, a description
    // edit, a date added or the editor's Save wrote the flag back — and the
    // event's next alarm removed the event the user had kept.
    var keepsSeen = _keepsHeard();

    // [held] as the trip may save it or hand it on. Once a Keep has been
    // heard of that the trip has not accounted for, the flag is taken from
    // the bloc's copy of the same event — the flag alone: after an edit of
    // its own the trip's copy is ahead of the bloc in everything else.
    CalendarEvent afterKeep(CalendarEvent held) {
      if (keepsSeen == _keepsHeard() || !held.removeAfterAlert) return held;
      final state = bloc.state;
      if (state is! CalendarPageLoaded) return held;
      for (final stored in state.allEvents) {
        if (stored.id != held.id) continue;
        return stored.removeAfterAlert
            ? held
            : held.copyWith(removeAfterAlert: false);
      }
      return held;
    }

    while (true) {
      // Every path back to the top of the loop already checks, but the check
      // has to be here for the analyzer to see it across the back edge.
      if (!context.mounted) return;
      final action = await _restAt(
        context,
        EventDetailSheet.show(
          context,
          anchor: anchor,
          event: current,
          day: day,
          colorPalette: _palette(),
          pendingOccurrenceDescription: pendingOccurrence,
          onEventChanged: (updated) {
            // On every call, not once: the sheet that is open builds each of
            // its writes from the event it was opened on.
            current = afterKeep(updated);
            bloc.add(UpdateCalendarEvent(event: current));
          },
          onOccurrenceChanged: (occurrenceDay, description) {
            pendingOccurrence = description;
            bloc.add(
              SetOccurrenceDescription(
                eventId: current.id,
                day: occurrenceDay,
                description: description,
              ),
            );
          },
          onPresenceChanged: (occurrenceDay, missed) =>
              setOccurrencePresence(bloc, current.id, occurrenceDay, missed),
          // A one-off's cancel writes in place, without closing the sheet.
          onCancelChanged: (occurrenceDay, cancelled, {restore}) =>
              _setCancelled(
                bloc,
                current.id,
                occurrenceDay,
                cancelled,
                restore: restore,
              ),
          onOpenWikiLink: (title) => _openWikiLink(context, title),
          resolveNoteTitle: _resolveNoteTitle,
        ),
      );
      if (action == null || !context.mounted) return;
      // What is handed on from here — to the quick edit, the dates picker,
      // the editor's switch — is the event as it is kept.
      current = afterKeep(current);
      switch (action) {
        case EventDetailAction.openNote:
          await openLinkedNote(context, current);
          return;
        case EventDetailAction.skipOccurrence:
          _skipOccurrence(context, bloc, current.id, day);
          return;
        case EventDetailAction.editDescription:
          final edited = await _quickEditDescription(
            context,
            bloc,
            current,
            day,
            pendingOccurrence,
          );
          current = edited.event;
          pendingOccurrence = edited.pending;
          if (!context.mounted) return;
        case EventDetailAction.addDate:
        case EventDetailAction.showDates:
          final updated = await _editExplicitDates(
            context,
            current,
            anchor: anchor,
            view: _datesViewOf(
              isWholeSet: action == EventDetailAction.showDates,
            ),
          );
          // Asked in the turn of the answer, before anything is waited for.
          final isLeft = FormPopoverRoute.isLeftFromOutside;
          if (!context.mounted) return;
          if (updated != null) {
            // The facade is not told of cleared skips in time, so the survival
            // check skips it too.
            final stranded = _saveDates(bloc, current, updated);
            current = updated;
            final survives = stranded
                ? updated.wouldOccurOnUtcDay(_utcDay(day))
                : updated.occursOn(day);
            if (!survives) return;
          }
          // A click beside the window, or a quit, is meant for the details
          // behind it too (`docs/macos-calendar-forms.md`, F34).
          if (isLeft) return;
        case EventDetailAction.edit:
          final result = await editorSheet(
            context,
            initialEvent: current,
            occurrenceDay: day,
            pendingOccurrenceDescription: pendingOccurrence,
            showBack: true,
          );
          if (!context.mounted) return;
          var reopen = false;
          switch (result) {
            case null:
            case EventEditorDeleted():
              break;
            case EventEditorBack():
              reopen = true;
            case EventEditorSaved():
              current = result.event;
              // The editor's switch is the user's later word. From here the
              // flag on the trip's copy is the one they saved — also while
              // that save is still on its way to the bloc, whose copy would
              // otherwise take a flag turned on again straight back off.
              keepsSeen = _keepsHeard();
              pendingOccurrence = _pendingAfterSave(
                result,
                current,
                day,
                pendingOccurrence,
              );
              reopen = _occurrenceSurvives(result, current, day);
          }
          if (!reopen) return;
      }
    }
  }

  /// What this day's text is after the editor saved, for the detail sheet the
  /// loop is about to reopen.
  ///
  /// Three cases the facade cannot answer in time: the event stopped
  /// separating its days (rows go dormant, the template governs again), the
  /// day's row was **deleted** by a reset (`occurrenceDescription` null against
  /// a non-null day), so the day now follows the template, or it was written.
  /// A null day means the editor left the table alone, and any text carried in
  /// from a checkbox tick still stands.
  static String? _pendingAfterSave(
    EventEditorSaved result,
    CalendarEvent saved,
    DateTime day,
    String? previous,
  ) {
    if (!OccurrenceDescriptions.appliesTo(saved)) return null;
    if (result.occurrenceDay != day) return previous;
    return result.occurrenceDescription ?? saved.description ?? '';
  }

  /// Whether [day] still has an occurrence to show after the save. The form
  /// can move the date, change the rule, pull in the end date, or cancel this
  /// very day in its skip picker — reopening the sheet on any of those would
  /// describe an occurrence that no longer exists.
  ///
  /// The skip set is read from the result rather than from `EventSkips`: it is
  /// dispatched asynchronously, so the facade may not carry it yet.
  static bool _occurrenceSurvives(
    EventEditorSaved result,
    CalendarEvent saved,
    DateTime day,
  ) {
    final skipped = result.skippedDays;
    if (skipped == null) return saved.occursOn(day);
    final utcDay = _utcDay(day);
    return !skipped.contains(utcDay) && saved.wouldOccurOnUtcDay(utcDay);
  }

  static DateTime _utcDay(DateTime day) =>
      DateTime.utc(day.year, day.month, day.day);

  /// Edits one description from the detail sheet, without the form.
  ///
  /// Writes exactly where a checkbox tick writes — no scope picker, so the two
  /// can never disagree about which text they are editing. A per-occurrence
  /// event therefore edits *this day* here and its template only in the full
  /// editor, which is what the caption says out loud.
  Future<({CalendarEvent event, String? pending})> _quickEditDescription(
    BuildContext context,
    CalendarBloc bloc,
    CalendarEvent event,
    DateTime day,
    String? pending,
  ) async {
    final l10n = AppLocalizations.of(context)!;
    final unchanged = (event: event, pending: pending);
    final perOccurrence = OccurrenceDescriptions.appliesTo(event);
    // Seeded from the raw text, never the detail sheet's trimmed render: a
    // Done with no edits must be able to compare equal below.
    final seed = perOccurrence
        ? (pending ?? OccurrenceDescriptions.descriptionFor(event, day) ?? '')
        : (event.description ?? '');
    final settings = await SettingsService.getInstance();
    final limit = await settings.getEventDescriptionLimit();
    if (!context.mounted) return unchanged;
    final edited = await EventDescriptionSheet.show(
      context,
      initialText: seed,
      heading: event.title,
      limit: limit,
      grandfatheredLength: seed.length,
      scopeCaption: perOccurrence
          ? l10n.eventDescriptionScopeThisDayHint
          : (event.rule is OneTimeRecurrence
                ? null
                : l10n.eventDescriptionAppliesAllOccurrences),
      colorPalette: _palette(),
    );
    // An unchanged Done must not write. On a day with no row of its own it
    // would materialise one identical to the template, forking that day from
    // the template forever; on the event it would bump the version and the
    // HLC for nothing.
    if (edited == null || edited == seed) return unchanged;
    if (perOccurrence) {
      // Empty is a deliberately blanked day, not a reset: the day stays
      // exactly as the user left it. Returning to the template is what the
      // editor's "reset this day" is for.
      bloc.add(
        SetOccurrenceDescription(
          eventId: event.id,
          day: day,
          description: edited,
        ),
      );
      return (event: event, pending: edited);
    }
    final updated = event.copyWith(
      description: edited,
      clearDescription: edited.isEmpty,
    );
    bloc.add(UpdateCalendarEvent(event: updated));
    return (event: updated, pending: pending);
  }

  static CalendarDatePickerView _datesViewOf({required bool isWholeSet}) =>
      isWholeSet ? CalendarDatePickerView.list : CalendarDatePickerView.month;

  /// Writes [updated], [current] with other dates, and answers whether that
  /// cleared its skips — the editor's rule (`strandsSkipsOf`): a set picked
  /// down to one date clears the skips a series left.
  static bool _saveDates(
    CalendarBloc bloc,
    CalendarEvent current,
    CalendarEvent updated,
  ) {
    final stranded = updated.strandsSkipsOf(current);
    bloc.add(UpdateCalendarEvent(event: updated));
    if (stranded) {
      bloc.add(SetOccurrenceSkips(eventId: updated.id, days: const {}));
    }
    return stranded;
  }

  /// Cancels a one-off or restores it: the same events the series' Skip this
  /// day and its undo dispatch. A restore writes back [restore], the mark the
  /// cancel cleared.
  static void _setCancelled(
    CalendarBloc bloc,
    String eventId,
    DateTime day,
    bool cancelled, {
    PresenceStatus? restore,
  }) {
    if (cancelled) {
      bloc.add(SetOccurrenceSkipped(eventId: eventId, day: day));
      return;
    }
    bloc.add(ClearOccurrenceSkipped(eventId: eventId, day: day));
    if (restore != null) {
      bloc.add(
        SetOccurrencePresence(eventId: eventId, day: day, status: restore),
      );
    }
  }

  /// Cancels one occurrence, with an undo. Routed through the flow rather
  /// than written from the sheet so every skip — this one and the editor's
  /// bulk picker — lands on the same path.
  void _skipOccurrence(
    BuildContext context,
    CalendarBloc bloc,
    String eventId,
    DateTime day,
  ) {
    final l10n = AppLocalizations.of(context)!;
    bloc.add(SetOccurrenceSkipped(eventId: eventId, day: day));
    CustomSnackbar.showWithAction(
      context,
      message: l10n.eventOccurrenceSkipped,
      actionLabel: l10n.undo,
      onAction: () =>
          bloc.add(ClearOccurrenceSkipped(eventId: eventId, day: day)),
    );
  }

  /// Opens the form and dispatches whatever it reports, then hands the result
  /// back so a caller that owns a sheet behind this one can decide what to do
  /// next. Every caller still gets the dispatch for free; only the detail
  /// sheet's loop reads the return value.
  ///
  /// A partner's event is never edited here: a pencil or an alert path that
  /// reaches this door opens the event's read sheet, and the form reports
  /// nothing (§6.9).
  Future<EventEditorResult?> openEditor(
    BuildContext context, {
    CalendarEvent? initialEvent,
    DateTime? day,
    DateTime? occurrenceDay,
    String? pendingOccurrenceDescription,
    bool showBack = false,
  }) => _guard.run<EventEditorResult?>(() async {
    if (initialEvent != null && initialEvent.fromPartner) {
      await _sharedSheetTrip(
        context,
        initialEvent,
        occurrenceDay ?? day ?? initialEvent.startDate,
      );
      return null;
    }
    return editorSheet(
      context,
      initialEvent: initialEvent,
      day: day,
      occurrenceDay: occurrenceDay,
      pendingOccurrenceDescription: pendingOccurrenceDescription,
      showBack: showBack,
    );
  });

  /// The detail sheet's Add date and All dates: the pinned set in the multi
  /// picker, saved back through [CalendarEvent.withExplicitDates] so this
  /// path and the editor's agree on the anchor and the one-time flags. Null
  /// when nothing changed. [anchor] is the details': the picker stands in
  /// their place, and they come back to it; an event's menu has none.
  Future<CalendarEvent?> _editExplicitDates(
    BuildContext context,
    CalendarEvent event, {
    required BuildContext? anchor,
    required CalendarDatePickerView view,
  }) async {
    final dates = event.explicitDates;
    if (dates == null) return null;
    final eventsForDay = context.read<CalendarBloc>().allEventsForDay;
    final picked = await CalendarDatePickerSheet.pickMulti(
      context,
      anchor: anchor,
      initialSelection: dates,
      firstDate: CalendarBounds.earliest,
      lastDate: CalendarBounds.latest,
      dayLoad: (day) => eventsForDay(day).length,
      appearance: _appearance(),
      initialView: view,
    );
    if (picked == null || setEquals(picked, dates)) return null;
    return event.withExplicitDates(picked);
  }

  /// Whether the bloc still holds an event with [id]. A state that has not
  /// loaded yet answers yes: it knows of no event at all, which is not the
  /// same as knowing this one is gone.
  static bool _blocHolds(BuildContext context, String id) {
    final state = context.read<CalendarBloc>().state;
    if (state is! CalendarPageLoaded) return true;
    return state.allEvents.any((event) => event.id == id);
  }

  /// Unguarded body of [openEditor], for the callers that already hold the
  /// sheet slot — the detail sheet's edit loop and the template quick-add.
  Future<EventEditorResult?> editorSheet(
    BuildContext context, {
    CalendarEvent? initialEvent,
    DateTime? day,
    DateTime? occurrenceDay,
    String? pendingOccurrenceDescription,
    bool showBack = false,
    VoidCallback? onOpen,
  }) async {
    // A pull can tombstone the event between the tap that opened the trip and
    // this one: the form would then save an event that no longer exists, and
    // the bloc refuses that write, so the sheet would ask for a title and
    // throw the answer away. Say so instead of opening it. The stored copy is
    // deliberately *not* adopted in its place — the trip's copy is ahead of
    // the bloc after an edit of its own (see `afterKeep`).
    if (initialEvent != null && !_blocHolds(context, initialEvent.id)) {
      CustomSnackbar.showError(
        context,
        AppLocalizations.of(context)!.eventNoLongerExists,
      );
      return null;
    }
    // The belt under [openEditor]'s routing: a partner's event saved or
    // deleted here would do nothing, and the trip would carry on as if it
    // had — the form is not for one (§6.9).
    if (initialEvent != null && initialEvent.fromPartner) return null;
    final asked = _shareAvailability();
    final ShareAvailability shareAvailability;
    if (asked is ShareAvailability) {
      shareAvailability = asked;
    } else {
      shareAvailability = await asked;
      if (!context.mounted) return null;
    }
    // The bloc's per-day lookup is already memoized and O(1), so handing it
    // to the picker costs nothing and lets the grid show which days are
    // already busy while the user schedules. The **unfiltered** one: the
    // picker's bar is a "taken" signal, and a filtered event still occurs, so
    // inheriting the grid's lens would show a busy day as free.
    final calendarBloc = context.read<CalendarBloc>();
    final eventsForDay = calendarBloc.allEventsForDay;
    // The mark the switch starts from and a Save is a flip against: Sync &
    // sharing, opened from the form, can clear it, and the form is told.
    var storedMark = initialEvent?.markedShared ?? false;
    final editor = EventEditorSheet.show(
      context,
      defaultDate: initialEvent?.startDate ?? day ?? DateTime.now(),
      initialEvent: initialEvent,
      occurrenceDay: occurrenceDay,
      pendingOccurrenceDescription: pendingOccurrenceDescription,
      dayLoad: (day) => eventsForDay(day).length,
      appearance: _appearance(),
      showBack: showBack,
      shareAvailability: shareAvailability,
      rereadShare: () async {
        final availability = await _shareAvailability();
        if (initialEvent != null) {
          storedMark = await _storedMarkOf(initialEvent.id) ?? storedMark;
        }
        return (availability: availability, markedShared: storedMark);
      },
      // A new event only: an existing one already has the category it was
      // given. The form asks only while the setting is on, and reads the
      // bloc's list as it is then.
      categorySuggester: initialEvent != null
          ? null
          : () {
              final state = calendarBloc.state;
              return CategorySuggestionService.modelFor(
                state is CalendarPageLoaded ? state.allEvents : const [],
              );
            },
    );
    onOpen?.call();
    final result = await editor;
    if (result == null || !context.mounted) return result;
    final bloc = context.read<CalendarBloc>();
    switch (result) {
      case EventEditorSaved(:final event, :final alerts, :final knownAlertIds):
        // Read before the dispatch: once the write lands, the facade answers
        // with the alerts being saved. Inherited ones included, as the saved
        // side is.
        final previousAlerts = initialEvent == null
            ? const <EventAlert>[]
            : EventAlerts.effectiveFor(initialEvent);
        // Only a flip writes: an edit that left the switch where it was
        // asks nothing of sharing, so it cannot fail on a database that
        // stopped syncing while the form was open.
        final flipped = result.shared != null && result.shared != storedMark;
        final shared = flipped ? result.shared : null;
        final shareOutcome = flipped ? Completer<ShareChange>() : null;
        if (initialEvent == null) {
          bloc.add(
            CreateCalendarEvent(
              event: event,
              alerts: alerts,
              knownAlertIds: knownAlertIds,
              shared: shared,
              shareOutcome: shareOutcome,
            ),
          );
        } else {
          bloc.add(
            UpdateCalendarEvent(
              event: event,
              alerts: alerts,
              knownAlertIds: knownAlertIds,
              shared: shared,
              shareOutcome: shareOutcome,
            ),
          );
        }
        // The event write lands first so a day override can never reference an
        // event the bloc has not seen yet.
        _dispatchOccurrenceResult(bloc, event.id, result);
        unawaited(
          _afterAlertsSaved(
            context,
            result,
            previousEvent: initialEvent,
            previousAlerts: previousAlerts,
          ),
        );
        if (shared != null && shareOutcome != null) {
          unawaited(
            _sayShare(
              context,
              bloc,
              event,
              shareOutcome.future,
              shared: shared,
              audience: shareAvailability.audience,
            ),
          );
        }
      case EventEditorDeleted(:final id):
        bloc.add(DeleteCalendarEvent(eventId: id));
      // Nothing was decided, so there is nothing to write.
      case EventEditorBack():
        break;
    }
    return result;
  }

  /// What a save that carried alerts is followed by: the permission check,
  /// then — unless that one had to say an alert cannot ring — how long until
  /// the next one ([AlertCountdown]), the confirmation a phone's own clock
  /// gives when an alarm is set.
  ///
  /// A user action: the alerts are already saved, so a refusal costs nothing
  /// but the ring. One message at most, and the blocked one wins — a
  /// countdown to an alert that will not sound is the wrong thing to read.
  ///
  /// The page's own bar while the page is what is on screen, where it takes
  /// turns with every other notice raised there. While one of the page's
  /// sheets holds the slot — a save made from the detail sheet reopens that
  /// sheet at once — a `Scaffold`'s bar is drawn under it, and the overlay is
  /// the one place the line can be read.
  ///
  /// The alerts are what the event will fire (**v42**): the ones it was saved
  /// with, then what it inherits from its category — read against the saved
  /// set, since the bloc may not have written it yet — so an event whose only
  /// alerts are its category's is followed like any other.
  ///
  /// Silent on a device that cannot deliver: the alerts are saved for the
  /// phone, and neither message is about it.
  Future<void> _afterAlertsSaved(
    BuildContext context,
    EventEditorSaved saved, {
    required CalendarEvent? previousEvent,
    required List<EventAlert> previousAlerts,
  }) async {
    if (!AlertScheduler.deviceCanDeliver) return;
    final own = saved.alerts ?? EventAlerts.alertsFor(saved.event.id);
    final alerts = [...own, ...EventAlerts.inheritedFor(saved.event, own: own)];
    if (alerts.isEmpty) return;
    if (await AlertPermissionCheck.afterSave(context)) return;
    try {
      final settings = await SettingsService.getInstance();
      final defaults = await settings.getAlertSettings();
      if (!context.mounted) return;
      final now = DateTime.now();
      final next = AlertCountdown.afterSave(
        event: saved.event,
        alerts: alerts,
        defaults: defaults,
        now: now,
        previousEvent: previousEvent,
        previousAlerts: previousAlerts,
        skippedDays: saved.skippedDays,
      );
      if (next == null) return;
      final message = AlertCountdown.message(
        next,
        now,
        AppLocalizations.of(context)!,
      );
      if (_guard.isOpen) {
        _say(context, message);
      } else {
        CustomSnackbar.show(context, message);
      }
    } catch (e) {
      debugPrint('[EventSheetsFlow] alert countdown skipped: $e');
    }
  }

  /// The editor's share switch as the save wrote it — the bloc marks the
  /// event only once its row is stored, and a save that failed shares
  /// nothing — said with Undo (§6.14's first row), on the road
  /// [_afterAlertsSaved] takes.
  ///
  /// Taking the own mark away from an event whose category is shared leaves
  /// the partner seeing it, so the line says that rather than "No longer
  /// shared". A write that changed nothing says nothing; one that failed
  /// says so in the app's words, never the exception's.
  Future<void> _sayShare(
    BuildContext context,
    CalendarBloc bloc,
    CalendarEvent event,
    Future<ShareChange> outcome, {
    required bool shared,
    required ShareAudience? audience,
  }) async {
    final ShareChange change;
    try {
      change = await outcome;
    } catch (e) {
      if (!context.mounted) return;
      final l10n = AppLocalizations.of(context)!;
      final message = e is ShareRefused && e.availability is ShareNotSyncing
          ? l10n.shareNeedsSync
          : l10n.shareChangeFailed;
      if (_guard.isOpen) {
        _say(context, message, duration: AppConstants.snackbarErrorDuration);
      } else {
        CustomSnackbar.showError(context, message);
      }
      return;
    }
    if (change.isEmpty || !context.mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final category = CalendarCategories.byId(event.categoryId);
    final String message;
    if (shared) {
      message = l10n.shareStarted(
        event.title,
        ShareCopy.partnerName(l10n, audience?.displayName),
      );
    } else if (category != null && category.sharedByMe) {
      message = l10n.shareStaysThroughCategory(
        event.title,
        CalendarCategories.labelOf(category, l10n),
      );
    } else {
      message = l10n.shareStopped(event.title);
    }
    CustomSnackbar.showWithAction(
      context,
      message: message,
      actionLabel: l10n.undo,
      actionIdentifier: SemanticsIds.snackbarUndo,
      onAction: () =>
          bloc.add(SetEventShared(eventId: event.id, shared: !shared)),
      // As in [_say]: on the Mac it says whose bottom the bar sits at.
      overSheet: MacLayout.active ? _isPanelOpen : _guard.isOpen,
    );
  }

  /// Single funnel for presence marks, whichever surface produced them — the
  /// detail sheet's segmented control or the day panel's quick toggle. Both
  /// write through the bloc, which bumps `occurrenceRevision` and deliberately
  /// leaves the day cache warm: a missed occurrence still occurs.
  ///
  /// The `bool missed` widget boundary stays: a toggle is what both surfaces
  /// offer. Since **v37** either side of it writes an explicit
  /// [PresenceStatus] — returning a day to the event's own default is
  /// `clearMark`, which no UI reaches.
  static void setOccurrencePresence(
    CalendarBloc bloc,
    String eventId,
    DateTime day,
    bool missed,
  ) {
    bloc.add(
      SetOccurrencePresence(
        eventId: eventId,
        day: day,
        status: missed ? PresenceStatus.missed : PresenceStatus.present,
      ),
    );
  }

  /// Routes the editor's occurrence outcome. The sheet never writes; it
  /// reports what the user did and the flow dispatches it, so persistence
  /// stays on one path.
  void _dispatchOccurrenceResult(
    CalendarBloc bloc,
    String eventId,
    EventEditorSaved result,
  ) {
    _dispatchSkipResult(bloc, eventId, result);
    final occurrenceDay = result.occurrenceDay;
    if (occurrenceDay == null) return;
    final description = result.occurrenceDescription;
    if (description == null) {
      bloc.add(
        ClearOccurrenceDescription(eventId: eventId, day: occurrenceDay),
      );
    } else {
      bloc.add(
        SetOccurrenceDescription(
          eventId: eventId,
          day: occurrenceDay,
          description: description,
        ),
      );
    }
  }

  /// Hands the editor's cancelled-days set to the bloc as one event, which
  /// diffs it against what is persisted so an unchanged day costs no write
  /// and no version bump — and a Save over thirty days costs one transaction
  /// rather than thirty.
  ///
  /// A null set means the picker was never opened — leave the table alone.
  void _dispatchSkipResult(
    CalendarBloc bloc,
    String eventId,
    EventEditorSaved result,
  ) {
    final next = result.skippedDays;
    if (next == null) return;
    bloc.add(SetOccurrenceSkips(eventId: eventId, days: next));
  }

  /// The linked note's title for the detail sheet's row, or null once the
  /// note is gone. The same lookup [openLinkedNote] makes, so the row and
  /// the tap agree on what "missing" means — `getNotesByIds` filters soft
  /// deletes where `getNoteById` does not.
  static Future<String?> _resolveNoteTitle(String noteId) async {
    final notes = await GetIt.I<NoteRepository>().getNotesByIds([noteId]);
    return notes.isEmpty ? null : notes.first.title;
  }

  /// Open the workout note linked to [event]. The folder is resolved from
  /// the note at tap time (not stored on the event), so the link survives
  /// the note being moved. The note opens in the standard editor, which
  /// restores its own persisted view (code-editing or markdown preview).
  ///
  /// Uses [NoteRepository.getNotesByIds] (not `getNoteById`) because only it
  /// filters out soft-deleted notes, so a deleted linked note reads as
  /// missing and surfaces a non-blocking error instead of opening a ghost.
  Future<void> openLinkedNote(BuildContext context, CalendarEvent event) async {
    final noteId = event.noteId;
    if (noteId == null) return;
    final l10n = AppLocalizations.of(context)!;
    final repository = GetIt.I<NoteRepository>();
    final notes = await repository.getNotesByIds([noteId]);
    final note = notes.isEmpty ? null : notes.first;
    // Flagged: a note the partner shares opens read-only (§6.13).
    final metadata = note == null
        ? null
        : await repository.flaggedMetadata(note);
    if (!context.mounted) return;
    if (note == null || metadata == null) {
      CustomSnackbar.showError(context, l10n.eventLinkedNoteMissing);
      return;
    }
    // Pass the metadata mapped from the row we already fetched: the editor
    // seeds its title bar from it, so a metadata-less push showed
    // "New note" instead of the note's real title.
    AppNavigator.toNoteEditor(
      context,
      folderId: note.folderId,
      noteId: note.id,
      metadata: metadata,
    );
  }

  /// Open the note a `[[title]]` in an event description names. Reached from
  /// the detail sheet, which has already begun closing (it popped with no
  /// action, its exit animation may still be running) by the time this runs —
  /// so the editor pushes over the page beneath and a snackbar for a title
  /// that resolves to nothing is actually visible.
  ///
  /// That push still reaches the page's [RouteAware], exactly as the
  /// linked-note button's does: a route the navigator has popped leaves the
  /// "present" range of its history while it animates out, so
  /// `RouteObserver<PageRoute>` reports the push against the page's own
  /// [PageRoute] rather than against the dismissing sheet (a [PopupRoute],
  /// which it would have ignored) — [RouteAware.didPushNext] and
  /// [RouteAware.didPopNext] pair up as usual and whatever the page suspends
  /// while covered stays suspended for the trip.
  ///
  /// The lookup takes the full trimmed title; only the "not found" message is
  /// bounded, because a note can genuinely be named by a long line and a
  /// snackbar cannot show one.
  ///
  /// No folder preference, unlike the editor's version of this: a calendar
  /// event belongs to no folder, so there is no neighbourhood for the link to
  /// prefer and the most recently updated match wins outright.
  ///
  /// Obsidian's suffixes resolve as they do in the editor: when the title as
  /// typed names no note, `Note#heading`, `Note^block` and `Note.md` open
  /// `Note`. An event has no note of its own, so `[[#heading]]` names nothing
  /// here.
  ///
  /// [fromPartner]: the link is in a partner's event, and resolves among the
  /// partner's notes only (§6.13).
  Future<void> _openWikiLink(
    BuildContext context,
    String rawTitle, {
    bool fromPartner = false,
  }) async {
    final target = MarkdownWikiTarget.parse(rawTitle);
    final title = target.title;
    if (title.isEmpty) return;
    final l10n = AppLocalizations.of(context)!;
    try {
      final storage = GetIt.I<NoteStorageService>();
      final (note, _) = await target.resolve(
        (lookup) =>
            storage.resolveNoteByTitle(lookup, fromPartner: fromPartner),
      );
      if (!context.mounted) return;
      if (note == null) {
        CustomSnackbar.show(
          context,
          l10n.wikiLinkNoteNotFound(WikiLinkTitle.forDisplay(title)),
        );
        return;
      }
      AppNavigator.toNoteEditor(
        context,
        folderId: note.folderId,
        noteId: note.id,
        metadata: note,
      );
    } catch (e) {
      // The sheet is already gone, so a failed lookup would otherwise read as
      // a tap that did nothing at all.
      if (!context.mounted) return;
      CustomSnackbar.showError(context, l10n.error('$e'));
    }
  }
}
