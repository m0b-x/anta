part of '../calendar_page.dart';

/// What the page's buttons and rows open: a template's quick add, the
/// quick alarm, the event editor, a holiday's removal and Settings.
mixin _CalendarActions on _CalendarFilters {
  /// Opens the event form. [occurrenceDay] is the day the user came from —
  /// only set when editing an existing event from a dated surface, which is
  /// what lets the sheet offer "this day" vs "all days". The FAB path leaves
  /// it null: a brand-new event has no occurrence yet.
  /// Long-press quick-add: pick a template, stamp it onto [day] immediately.
  ///
  /// Immediate creation is right *here specifically* because the two things
  /// that normally need confirming are already decided — the title is the
  /// template's name and the date is the day under the finger — so the whole
  /// interaction is press, tap, done. An undo action covers the mistake.
  ///
  /// With no templates yet, this falls through to the normal editor rather
  /// than showing an empty sheet: a long-press that appears to do nothing is
  /// worse than one that does the obvious thing.
  Future<void> _quickAddFromTemplate(BuildContext context, DateTime day) =>
      _sheetGuard.run<void>(() => _quickAddFromTemplateBody(context, day));

  /// Unguarded body of [_quickAddFromTemplate]: the picker and the editor it
  /// falls through to are one trip, already holding the sheet slot.
  Future<void> _quickAddFromTemplateBody(
    BuildContext context,
    DateTime day,
  ) async {
    final normalized = DateTime.utc(day.year, day.month, day.day);
    // Always the picker, templates or not: its quick-alarm row is the point
    // of the long press for a user who never saved a template (§5.8).
    final choice = await EventTemplatePickerSheet.show(context);
    if (choice == null || !context.mounted) return;
    await _addChosen(context, choice, normalized);
  }

  /// The Mac's right click on [day] or on the add button: what the phone's
  /// long press offers, as a menu at the global point [at].
  Future<void> _showAddMenu(BuildContext context, DateTime day, Offset at) =>
      _sheetGuard.run<void>(() async {
        final l10n = AppLocalizations.of(context)!;
        final choice = await showFormMenu<EventTemplateChoice>(
          context,
          at: at,
          isChoice: false,
          selected: null,
          menuWidth: AppTheme.menuWidth,
          items: [
            FormMenuItem(
              value: const EventTemplateBlank(),
              label: l10n.templateBlankEvent,
              identifier: SemanticsIds.calendarDayMenuNew,
            ),
            // The picker's own condition.
            if (AlertScheduler.deviceCanDeliver)
              FormMenuItem(
                value: const EventTemplateQuickAlarm(),
                label: l10n.quickAlarmRow,
                identifier: SemanticsIds.calendarDayMenuAlarm,
              ),
            for (final (index, template) in CalendarTemplates.all.indexed)
              FormMenuItem(
                value: EventTemplatePicked(template),
                label: template.name,
                identifier: SemanticsIds.calendarDayMenuTemplate(template.id),
                dividerBefore: index == 0,
              ),
          ],
        );
        if (choice == null || !context.mounted) return;
        await _addChosen(context, choice, EventAgenda.dateOnly(day));
      });

  /// What was chosen for [day], a UTC date, inside the sheet slot its picker
  /// holds.
  Future<void> _addChosen(
    BuildContext context,
    EventTemplateChoice choice,
    DateTime day,
  ) async {
    switch (choice) {
      case EventTemplateBlank():
        await _sheets.editorSheet(context, day: day);
      case EventTemplateQuickAlarm():
        await _quickAlarmBody(context, day);
      case EventTemplatePicked(:final template):
        _addFromTemplate(context, template, day);
    }
  }

  /// Stamps [template] onto [day], picked in the sheet above or from the menu
  /// bar's submenu.
  void _addFromTemplate(
    BuildContext context,
    EventTemplate template,
    DateTime day,
  ) {
    final l10n = AppLocalizations.of(context)!;
    final bloc = context.read<CalendarBloc>();
    final event = template.buildEvent(id: const Uuid().v4(), startDate: day);
    bloc.add(CreateCalendarEvent(event: event));
    // A rule can legitimately skip its own anchor (a weekly template whose
    // weekday set excludes the pressed day), so the confirmation names the
    // day it will actually land on rather than letting it look like
    // nothing happened.
    final firstDay = _firstOccurrenceOf(event, from: day);
    CustomSnackbar.showWithAction(
      context,
      message: firstDay == null || firstDay == day
          ? l10n.eventCreatedFromTemplate(event.title)
          : l10n.eventCreatedFromTemplateOn(
              event.title,
              DateFormat.MMMEd(l10n.localeName).format(firstDay),
            ),
      actionLabel: l10n.undo,
      onAction: () => bloc.add(DeleteCalendarEvent(eventId: event.id)),
    );
  }

  void _addEvent(BuildContext context, DateTime day) =>
      unawaited(_sheets.openEditor(context, day: day));

  /// Exports the events as the bloc holds them at the press: what draws More
  /// and the menu bar tracks only whether there are any.
  void _exportEvents(BuildContext context) {
    final current = context.read<CalendarBloc>().state;
    if (current is! CalendarPageLoaded) return;
    _export.start(context, current.allEvents);
  }

  /// The quick-alarm sheet from a gesture that owns no sheet slot yet — the
  /// tile's request. The picker's row calls the body directly, inside its
  /// own slot.
  Future<void> _quickAlarm(BuildContext context, DateTime day) =>
      _sheetGuard.run<void>(() => _quickAlarmBody(context, day));

  /// The quick-alarm sheet on [day] and what its draft becomes: one one-time
  /// event with one alert at start, created in the template-add pattern —
  /// dispatched at once, undone by deleting the event.
  ///
  /// Every way in ends here, so a device that cannot ring has none.
  Future<void> _quickAlarmBody(BuildContext context, DateTime day) async {
    if (!AlertScheduler.deviceCanDeliver) return;
    final draft = await QuickAlarmSheet.show(context, day: day);
    if (draft == null || !context.mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final bloc = context.read<CalendarBloc>();
    final eventId = const Uuid().v4();
    final event = buildQuickAlarmEvent(draft, id: eventId);
    final alert = buildQuickAlarmAlert(
      draft,
      eventId: eventId,
      id: const Uuid().v4(),
    );
    bloc.add(CreateCalendarEvent(event: event, alerts: [alert]));
    // The one path that arms an alarm without the editor's flow, so the one
    // that would otherwise promise a ring a phone with its notifications off
    // can never give. Awaited *before* the Undo bar and in its place:
    // `CustomSnackbar` opens by hiding whatever is on screen, so a check run
    // after the bar would take it down again a few hundred ms after Save —
    // and of the two messages the blocked alarm is the one that matters, since
    // an Undo for an alarm that cannot speak is the lesser news.
    if (await AlertPermissionCheck.afterSave(context) || !context.mounted) {
      return;
    }
    final now = DateTime.now();
    final today = DateTime.utc(now.year, now.month, now.day);
    final time = EventTimeFormatter.formatMinute(draft.startMinute, context);
    CustomSnackbar.showWithAction(
      context,
      message: draft.day == today
          ? l10n.quickAlarmSet(event.title, time)
          : l10n.quickAlarmSetOn(
              event.title,
              time,
              AgendaListView.shortDayLabel(l10n, draft.day, today),
            ),
      actionLabel: l10n.undo,
      actionIdentifier: SemanticsIds.snackbarUndo,
      onAction: () => bloc.add(DeleteCalendarEvent(eventId: eventId)),
    );
  }

  /// First day at or after [from] that [event] occurs on, or `null` if it does
  /// not fire within the agenda's usual range. Bounded so a rule that never
  /// matches cannot spin.
  static DateTime? _firstOccurrenceOf(
    CalendarEvent event, {
    required DateTime from,
  }) {
    for (var i = 0; i < EventAgenda.maxRangeDays; i++) {
      final day = from.add(Duration(days: i));
      if (event.occursOn(day)) return day;
    }
    return null;
  }

  /// Opens the editor on the bloc's own copy of [eventId], or on nothing once
  /// a reload has deleted it.
  ///
  /// A pencil can come from a list frozen at open — the summary cards'
  /// drill-down sheet, `AgendaDayListEdit` — and the editor saves what it was
  /// opened with: the copy the row carried would overwrite a newer remote
  /// one under a fresher HLC, or resurrect an event the same reload
  /// tombstoned. The **one** lookup on this path, and it reads `allEvents`:
  /// a narrower one in front of it would open nothing for an occurrence the
  /// grid filters are hiding.
  void _editEvent(BuildContext context, String eventId, DateTime day) {
    final state = context.read<CalendarBloc>().state;
    if (state is! CalendarPageLoaded) return;
    for (final current in state.allEvents) {
      if (current.id != eventId) continue;
      unawaited(
        _sheets.openEditor(context, initialEvent: current, occurrenceDay: day),
      );
      return;
    }
  }

  /// Removes the public holiday resolved for [day] for this occurrence
  /// only, after a confirmation dialog. Built-in removals are reversible —
  /// either immediately via the snackbar's Undo action or later from the
  /// "Removed holidays" list in Calendar Settings — since suppressing a
  /// specific dated row (rather than deleting it) is exactly what makes
  /// the removal survive an app restart or a backup restore.
  Future<void> _removeHoliday(BuildContext context, DateTime day) async {
    final info = PublicHolidays.holidayOn(day);
    if (info == null) return;
    final l10n = AppLocalizations.of(context)!;
    final label = PublicHolidays.labelOf(info, l10n);
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.removeHoliday,
      content: l10n.removeHolidayConfirm(label),
      confirmText: l10n.removeHoliday,
      isDestructive: true,
      icon: Icons.celebration_rounded,
    );
    if (!confirmed || !context.mounted) return;

    final holidayService = await PublicHolidayService.getInstance();
    await holidayService.removeOn(day);
    if (!context.mounted) return;
    // No event changed; the re-emit drops the days the holiday decided.
    context.read<CalendarBloc>().add(const RefreshCalendarView());

    final builtIn = info.builtIn;
    CustomSnackbar.showWithAction(
      context,
      message: l10n.holidayRemoved,
      actionLabel: l10n.undo,
      onAction: () async {
        if (builtIn != null) {
          await holidayService.restoreSuppressed(day, builtIn);
        } else {
          await holidayService.addCustom(day, info.customLabel ?? '');
        }
        if (!context.mounted) return;
        context.read<CalendarBloc>().add(const RefreshCalendarView());
      },
    );
  }

  Future<void> _openSettings(BuildContext context) async {
    final bloc = context.read<CalendarBloc>();
    await AppNavigator.toCalendarSettings(context);
    if (!mounted) return;
    // `didPopNext` already re-read the appearance settings. The category
    // delete this was written for — Settings -> Categories, which reassigns
    // the events to `other` behind the service's cache — refreshes the cache
    // before its route pops and announces it (C71), so the return re-emits
    // the cache rather than reading `calendar_events` a third time; a
    // restore or a switch made meanwhile still loads, through the bloc's
    // stale check. The ledger is refreshed as the reload did.
    bloc.add(const RefreshCalendarView(refreshLedger: true));
  }
}
