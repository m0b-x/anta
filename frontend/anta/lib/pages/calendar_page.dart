import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable, setEquals;
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import 'package:table_calendar/table_calendar.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../bloc/import_export/import_export_bloc.dart';
import '../bloc/import_export/import_export_state.dart';
import '../controllers/alert_permission_check.dart';
import '../controllers/calendar_export_controller.dart';
import '../controllers/event_sheets_flow.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_icon_sizes.dart';
import '../constants/app_spacing.dart';
import '../constants/calendar_bounds.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_cell_metrics.dart';
import '../constants/calendar_colors.dart';
import '../constants/calendar_links.dart';
import '../constants/calendar_templates.dart';
import '../constants/calendar_weekend.dart';
import '../constants/fasting_calendar.dart';
import '../constants/public_holidays.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../database/database_lifecycle.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/dev_options.dart';
import '../models/calendar_grid_filters.dart';
import '../models/calendar_event.dart';
import '../models/calendar_selection_source.dart';
import '../models/event_template.dart';
import '../models/day_bar.dart';
import '../models/day_cell_tint.dart';
import '../models/day_rail_mark.dart';
import '../models/partner_look.dart';
import '../models/share_settings.dart';
import '../bloc/calendar/alert_skip_action.dart';
import '../services/alert_keep_notice.dart';
import '../services/alert_removal_notice.dart';
import '../services/alert_scheduler.dart';
import '../services/alert_skip_notice.dart';
import '../services/event_time_formatter.dart';
import '../services/quick_alarm_request.dart';
import '../services/app_commands.dart';
import '../services/app_navigator.dart';
import '../services/cell_tint_resolver.dart';
import '../services/day_bars_resolver.dart';
import '../services/day_rail_resolver.dart';
import '../services/day_titles_resolver.dart';
import '../services/note_money_ledger_service.dart';
import '../services/public_holiday_service.dart';
import '../services/settings_service.dart';
import '../services/share_service.dart';
import '../services/shell_controller.dart';
import '../services/sidebar_hidden.dart';
import '../services/unsaved_work_registry.dart';
import '../utils/calendar_days_of_week.dart';
import '../utils/calendar_week_start.dart';
import '../utils/custom_snackbar.dart';
import '../utils/event_agenda.dart';
import '../utils/keyboard_inset_tracker.dart';
import '../utils/markdown_color_syntax.dart';
import '../utils/quick_alarm.dart';
import '../utils/second_click.dart';
import '../utils/sheet_guard.dart';
import '../widgets/agenda_list_view.dart';
import '../widgets/app_command_scope.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/app_sidebar.dart';
import '../widgets/automation_id.dart';
import '../widgets/calendar_add_fab.dart';
import '../widgets/calendar_bottom_panel.dart';
import '../widgets/calendar_day_bars.dart';
import '../widgets/calendar_day_cell.dart';
import '../widgets/calendar_day_column.dart';
import '../widgets/calendar_day_rail.dart';
import '../widgets/calendar_filter_chips.dart';
import '../widgets/calendar_filter_sheet.dart';
import '../widgets/calendar_header_menus.dart';
import '../widgets/calendar_month_header.dart';
import '../widgets/calendar_title_cell.dart';
import '../widgets/calendar_toolbar.dart';
import '../widgets/click_areas.dart';
import '../widgets/filter_preset_sheet.dart';
import '../widgets/event_template_picker_sheet.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/form_sheet_presenter.dart';
import '../widgets/quick_alarm_sheet.dart';
import '../widgets/keyboard_coupled_size.dart';
import '../widgets/legacy_material_scope.dart';
import '../widgets/month_year_picker_sheet.dart';
import '../widgets/toolbar_ends.dart';

part 'calendar_page/state.dart';
part 'calendar_page/resolvers.dart';
part 'calendar_page/prewarm.dart';
part 'calendar_page/settings_and_filters.dart';
part 'calendar_page/actions.dart';
part 'calendar_page/notices.dart';
part 'calendar_page/linked_date.dart';
part 'calendar_page/navigation.dart';
part 'calendar_page/keys.dart';
part 'calendar_page/arrangement.dart';
part 'calendar_page/bar.dart';
part 'calendar_page/table.dart';

class CalendarPage extends StatelessWidget {
  /// Day to select as soon as the page has loaded, or null for the bloc's own
  /// selection. Date-only UTC, like every other day in this subsystem.
  final DateTime? initialDay;

  /// Event whose detail sheet opens on [initialDay] once the page has loaded.
  ///
  /// The landing spot for a tapped reminder (**A12**). Both are one-shot: a
  /// rebuild, a settings return or a reload must not reopen a sheet the user
  /// has already dismissed.
  final String? initialEventId;

  const CalendarPage({super.key, this.initialDay, this.initialEventId});

  @override
  Widget build(BuildContext context) {
    return _CalendarView(
      initialDay: initialDay,
      initialEventId: initialEventId,
    );
  }
}

class _CalendarView extends StatefulWidget {
  final DateTime? initialDay;
  final String? initialEventId;

  const _CalendarView({this.initialDay, this.initialEventId});

  @override
  State<_CalendarView> createState() => _CalendarViewState();
}

class _CalendarViewState extends _CalendarViewBase
    with
        _CalendarResolvers,
        _CalendarPrewarm,
        _CalendarFilters,
        _CalendarActions,
        _CalendarNotices,
        _CalendarLinkedDate,
        _CalendarNavigation,
        _CalendarKeys,
        _CalendarArrangement,
        _CalendarBar {
  @override
  void initState() {
    super.initState();
    DayColumnHidden.instance.addListener(_handleDayColumn);
    _gridKeys.addListener(_handleGridFocus);
    FocusManager.instance.addHighlightModeListener(_handleGridFocus);
    _keyboardInset.addListener(_handleKeyboardInset);
    DevOptions.instance.addListener(_handleDevOptions);
    _loadSettings();
    _arriveLinked();
    // `CalendarBloc` is app-wide and is loaded at launch, so by the time this
    // page mounts its state is usually *already* `CalendarPageLoaded` — a
    // listener alone would never fire. The post-frame pass covers that case,
    // the listener covers a genuinely cold calendar, and `_initialTargetDone`
    // keeps whichever wins from being the second one.
    if (widget.initialDay != null || widget.initialEventId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _applyInitialTarget(context.read<CalendarBloc>().state);
      });
    }
    // A warm alert tap collapses onto this page instead of pushing a second
    // one, so the request arrives through the notifier rather than through
    // the constructor. Unlike `initialDay` it can arrive any number of times.
    AppNavigator.pendingCalendarOccurrence.addListener(_serveOccurrenceRequest);
    if (AppNavigator.pendingCalendarOccurrence.value != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _serveOccurrenceRequest();
      });
    }
    // A3's Undo (§3.5). The removal happens on the alarm page or on the tap
    // that launched the app, so the notice is usually already waiting by the
    // time this page exists — hence the post-frame pass beside the listener,
    // the same pair the occurrence request uses.
    AlertRemovalNotice.instance.addListener(_serveRemovalNotice);
    if (AlertRemovalNotice.instance.hasPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _serveRemovalNotice();
      });
    }
    // B6's Skip (OS-3), the same pair again — and, unlike the removal, it
    // needs the event list, so a request that arrives before the bloc has
    // loaded is left waiting for the listener below.
    AlertSkipNotice.instance.addListener(_serveSkipNotice);
    if (AlertSkipNotice.instance.hasPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _serveSkipNotice();
      });
    }
    // The alarm page's Keep, the same pair: it is pressed over this page or
    // with no calendar open at all, so it is as likely to be waiting as to
    // arrive.
    AlertKeepNotice.instance.addListener(_serveKeepNotice);
    if (AlertKeepNotice.instance.hasPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _serveKeepNotice();
      });
    }
    // B9's tile and shortcut (OS-5), the same pair once more: the sheet
    // dispatches through the bloc, so it too waits for the loaded state.
    QuickAlarmRequest.instance.addListener(_serveQuickAlarmRequest);
    if (QuickAlarmRequest.instance.hasPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _serveQuickAlarmRequest();
      });
    }
  }

  /// Folds one keyboard animation frame into the format decision and the
  /// grid's height driver. Neither notifier rebuilds this page: the format
  /// flip rebuilds the grid subtree alone, and the progress goes straight to
  /// a render object.
  void _handleKeyboardInset() {
    if (_routeCovered) return;
    _insetTracker.update(_keyboardInset.value);
    _collapseProgress.value = _insetTracker.progress;
    _gridCollapsed.value = _insetTracker.collapsed;
  }

  /// Drops the add button's trace line when its developer option goes off.
  ///
  /// From the listener rather than from the `ListenableBuilder`'s builder: a
  /// notifier written during `build` only survives because its one listener is
  /// a descendant of the element being built, and a second listener would turn
  /// it into "setState() called during build".
  void _handleDevOptions() {
    if (DevOptions.instance.showAddButtonTrace) return;
    _fabTrace.value = null;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      AppNavigator.listen(this, context);
    }
    _reloadIfStale();
  }

  @override
  void dispose() {
    // One that is still under way lets go of them itself.
    if (_filterWrite == null) _letGoOfFilters();
    AppNavigator.unlisten(this);
    DayColumnHidden.instance.removeListener(_handleDayColumn);
    FocusManager.instance.removeHighlightModeListener(_handleGridFocus);
    _gridKeys.dispose();
    _gridFocus.dispose();
    DevOptions.instance.removeListener(_handleDevOptions);
    _fabExtended.dispose();
    _fabTrace.dispose();
    AppNavigator.pendingCalendarOccurrence.removeListener(
      _serveOccurrenceRequest,
    );
    AlertRemovalNotice.instance.removeListener(_serveRemovalNotice);
    AlertSkipNotice.instance.removeListener(_serveSkipNotice);
    AlertKeepNotice.instance.removeListener(_serveKeepNotice);
    QuickAlarmRequest.instance.removeListener(_serveQuickAlarmRequest);
    _keyboardInset.removeListener(_handleKeyboardInset);
    _keyboardInset.dispose();
    _gridCollapsed.dispose();
    _collapseProgress.dispose();
    super.dispose();
  }

  @override
  void didPushNext() {
    _routeCovered = true;
  }

  /// Called when a route pushed above the calendar is popped.
  ///
  /// `RouteObserver<PageRoute>` only fires between two page routes, so the
  /// editor, detail, filter and picker sheets — all `PopupRoute`s — do not
  /// reach here. Settings, backup and database pages do.
  @override
  void didPopNext() {
    _routeCovered = false;
    _handleKeyboardInset();
    _loadSettings();
    _reloadIfStale();
    _arriveLinked();
    // Coming back to the page is a fresh look at it: whatever the list was
    // doing before the settings trip, the label is the useful state now.
    _fabExtended.value = true;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final scaffold = Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: ToolbarEndsBar(
        title: l10n.calendar,
        child: AppBar(
          // In a column a local history entry would else draw an arrow here.
          automaticallyImplyLeading: ShellSeat.of(context) == null,
          // [CalendarToolbar] counts on it where the way back is the bar's own.
          leadingWidth: MacLayout.active ? kToolbarHeight : null,
          titleSpacing: MacLayout.active ? 0 : CalendarViewMenu.titleSpacing,
          excludeHeaderSemantics: true,
          // The Mac's bar is all in the title's slot, where one layout can say
          // what gives way to what.
          title: MacLayout.active ? _toolbar(l10n) : _viewMenu(),
          // Flat like the browser bars. Material's scrolled-under state painted
          // a band behind the title whenever the panel list scrolled — and in
          // this Flutter it is a *colour* state (the default background
          // resolves to `surfaceContainer` while scrolled under), so a pinned
          // colour is what stops it; the zero elevation only drops the shadow.
          backgroundColor: Theme.of(context).colorScheme.surface,
          scrolledUnderElevation: 0,
          // The overview's bar geometry, so switching pages through the title
          // menu moves nothing: the leading glyph and the actions take their
          // size and colour from here, `onSurface` as the browser's bars draw
          // them.
          toolbarHeight: AppBarMetrics.toolbarHeight,
          iconTheme: ToolbarEndsBar.glyphs(context),
          actionsIconTheme: ToolbarEndsBar.glyphs(context),
          actions: MacLayout.active
              ? null
              : [
                  // Saved filters sit **left of** the filter button, in reading
                  // order: you reach for a filter you already have before you
                  // build a new one. It has no badge — a saved filter is not
                  // itself a restriction, and a second count beside the filter
                  // badge would only compete with it.
                  _savedFiltersButton(l10n),
                  _filterButton(l10n),
                  _moreButton(),
                ],
        ),
      ),
      // Three nested builders rather than one. The outer switches between
      // loading/error/loaded and so only rebuilds when that changes; the grid
      // and the panel then subscribe separately, because the panel needs
      // every emission while the grid needs none of the occurrence-description
      // ticks the panel generates. Each half sits under its own
      // RepaintBoundary so a panel repaint cannot dirty the 42-cell grid's
      // layer.
      // Catches scroll traffic from whichever panel mode is mounted, so the
      // add button's collapse needs no plumbing through the panel.
      // `fabExtendedFor` owns the rules — it reads where the content *is*
      // (updates, overscroll, a list mounting or reshaping), never the
      // finger, and ignores horizontal scrollables (the agenda's chip row,
      // the timeline's hour track, the grid's month pager). The listener is
      // typed to the base class because metrics notifications are not
      // `ScrollNotification`s. The Mac's add button is in the toolbar and
      // collapses for nothing.
      body: NotificationListener<Notification>(
        onNotification: MacLayout.active
            ? null
            : (notification) {
                final extended = fabExtendedFor(notification);
                if (extended != null) _fabExtended.value = extended;
                if (DevOptions.instance.showAddButtonTrace) {
                  final line = describeFabNotification(notification, extended);
                  if (line != null) _fabTrace.value = line;
                }
                // Never swallow it: the panel's own scroll machinery listens
                // too.
                return false;
              },
        child: BlocBuilder<CalendarBloc, CalendarPageState>(
          buildWhen: (previous, current) =>
              previous.runtimeType != current.runtimeType ||
              (previous is CalendarPageError &&
                  current is CalendarPageError &&
                  previous.message != current.message),
          builder: (context, state) {
            if (state is CalendarPageLoading || state is CalendarPageInitial) {
              return const Center(child: CircularProgressIndicator());
            }
            if (state is CalendarPageError) {
              return Center(child: Text(state.message));
            }
            return MacLayout.active
                ? _gridBesideDay(l10n)
                : _gridOverPanel(l10n);
          },
        ),
      ),
      // The outer builder follows the developer options so the trace caption
      // appears the moment its toggle flips, without a page rebuild.
      floatingActionButton: MacLayout.active
          ? null
          : ListenableBuilder(
              listenable: DevOptions.instance,
              builder: (context, _) {
                final trace = DevOptions.instance.showAddButtonTrace
                    ? _fabTrace
                    : null;
                return BlocBuilder<CalendarBloc, CalendarPageState>(
                  buildWhen: (previous, current) =>
                      _selectedDayOf(previous) != _selectedDayOf(current),
                  builder: (context, state) {
                    return CalendarAddFab(
                      // Inert until the calendar services have resolved. The
                      // editor reads `CalendarCategories`, which stays empty
                      // until then, so an early tap would open a picker
                      // showing no categories and default the event to the
                      // `other` fallback.
                      selectedDay: _selectedDayOf(state),
                      appearance: _appearance,
                      extended: _fabExtended,
                      trace: trace,
                      onPressed: (day) => _addEvent(context, day),
                      onLongPressed: (day) =>
                          _quickAddFromTemplate(context, day),
                    );
                  },
                );
              },
            ),
    );

    // Export feedback and the focused-month cache upkeep each funnel through
    // a listener of their own: the export's so the menu action only has to
    // dispatch (answering only for an export this page started, since the
    // bloc is app-wide and the overview exports too), the cache's so the grid
    // never has to know its caches are being warmed and trimmed around it.
    return MultiBlocListener(
      listeners: [
        BlocListener<ImportExportBloc, ImportExportState>(
          listener: _export.onState,
        ),
        BlocListener<CalendarBloc, CalendarPageState>(
          // Serves `initialDay` / `initialEventId` when the calendar was not
          // yet loaded at mount. Once-only through `_initialTargetDone`, which
          // the post-frame pass in `initState` shares.
          listenWhen: (previous, current) =>
              !_initialTargetDone && current is CalendarPageLoaded,
          listener: (context, state) => _applyInitialTarget(state),
        ),
        BlocListener<CalendarBloc, CalendarPageState>(
          // A partner's first event can arrive with a pull long after the
          // settings trip that found none; a read that failed is asked
          // again on the next change of events, never in a loop.
          listenWhen: (previous, current) =>
              !_partnerAsked &&
              current is CalendarPageLoaded &&
              current.holdsPartnerEvents &&
              (previous is! CalendarPageLoaded ||
                  !identical(previous.allEvents, current.allEvents)),
          listener: (context, state) => unawaited(_readPartner()),
        ),
        BlocListener<CalendarBloc, CalendarPageState>(
          // A Skip that arrived before the event list did (OS-3).
          listenWhen: (previous, current) =>
              current is CalendarPageLoaded &&
              AlertSkipNotice.instance.hasPending,
          listener: (context, state) => _serveSkipNotice(),
        ),
        BlocListener<CalendarBloc, CalendarPageState>(
          // A tile or shortcut tap that arrived before the load (OS-5).
          listenWhen: (previous, current) =>
              current is CalendarPageLoaded &&
              QuickAlarmRequest.instance.hasPending,
          listener: (context, state) => _serveQuickAlarmRequest(),
        ),
        BlocListener<CalendarBloc, CalendarPageState>(
          // What the page's commands answer with, which no rebuild of the
          // page tells the menu bar of.
          listenWhen: (previous, current) =>
              _isLoaded(previous) != _isLoaded(current) ||
              _formatOf(previous) != _formatOf(current) ||
              _hasEvents(previous) != _hasEvents(current),
          listener: (context, state) => AppCommands.instance.refresh(),
        ),
        BlocListener<CalendarBloc, CalendarPageState>(
          // A new target day is the one moment the label is the whole point
          // of the button, wherever the list happened to be — and a day
          // panel that keeps its scroll position across the change would
          // otherwise leave a bare `+` naming nothing.
          listenWhen: (previous, current) =>
              _selectedDayOf(previous) != _selectedDayOf(current),
          listener: (context, state) => _fabExtended.value = true,
        ),
        BlocListener<CalendarBloc, CalendarPageState>(
          // What the grid shows, for the period its links share: a new
          // month or week, a new format, a new selected day, or the first
          // loaded state an arrival was waiting for.
          listenWhen: (previous, current) =>
              current is CalendarPageLoaded &&
              (_pendingArrival != null ||
                  previous is! CalendarPageLoaded ||
                  previous.focusedDay != current.focusedDay ||
                  previous.selectedDay != current.selectedDay ||
                  previous.format != current.format),
          listener: (context, state) =>
              _followUnit(state as CalendarPageLoaded),
        ),
        BlocListener<CalendarBloc, CalendarPageState>(
          // Month-level, not day-level: the neighbours only move when the
          // focused month does, so a day tap inside the same month would
          // re-warm a window that is already warm.
          listenWhen: (previous, current) =>
              current is CalendarPageLoaded &&
              (previous is! CalendarPageLoaded ||
                  previous.focusedDay.year != current.focusedDay.year ||
                  previous.focusedDay.month != current.focusedDay.month),
          listener: (context, state) {
            if (state is CalendarPageLoaded) {
              _evictColdResolverOutputs(state.focusedDay);
              _schedulePrewarm(state.focusedDay);
            }
          },
        ),
      ],
      child: AppCommandScope(
        commands: _commands(),
        child: _KeyboardInsetProbe(inset: _keyboardInset, child: scaffold),
      ),
    );
  }
}
