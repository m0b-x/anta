import 'dart:async';

import 'package:flutter/foundation.dart' show setEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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
import '../constants/calendar_colors.dart';
import '../constants/calendar_weekend.dart';
import '../constants/fasting_calendar.dart';
import '../constants/public_holidays.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/dev_options.dart';
import '../models/calendar_grid_filters.dart';
import '../models/calendar_event.dart';
import '../models/calendar_selection_source.dart';
import '../models/day_bar.dart';
import '../models/day_cell_tint.dart';
import '../models/day_rail_mark.dart';
import '../models/partner_look.dart';
import '../models/share_settings.dart';
import '../bloc/calendar/alert_skip_action.dart';
import '../services/alert_keep_notice.dart';
import '../services/alert_removal_notice.dart';
import '../services/alert_skip_notice.dart';
import '../services/event_time_formatter.dart';
import '../services/quick_alarm_request.dart';
import '../services/app_navigator.dart';
import '../services/cell_tint_resolver.dart';
import '../services/day_bars_resolver.dart';
import '../services/day_rail_resolver.dart';
import '../services/note_money_ledger_service.dart';
import '../services/public_holiday_service.dart';
import '../services/settings_service.dart';
import '../services/share_service.dart';
import '../utils/calendar_days_of_week.dart';
import '../utils/calendar_week_start.dart';
import '../utils/custom_snackbar.dart';
import '../utils/event_agenda.dart';
import '../utils/keyboard_inset_tracker.dart';
import '../utils/markdown_color_syntax.dart';
import '../utils/quick_alarm.dart';
import '../utils/sheet_guard.dart';
import '../widgets/agenda_list_view.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/calendar_add_fab.dart';
import '../widgets/calendar_bottom_panel.dart';
import '../widgets/calendar_day_bars.dart';
import '../widgets/calendar_day_cell.dart';
import '../widgets/calendar_day_rail.dart';
import '../widgets/calendar_filter_chips.dart';
import '../widgets/calendar_filter_sheet.dart';
import '../widgets/calendar_header_menus.dart';
import '../widgets/filter_preset_sheet.dart';
import '../widgets/event_template_picker_sheet.dart';
import '../widgets/quick_alarm_sheet.dart';
import '../widgets/keyboard_coupled_size.dart';
import '../widgets/legacy_material_scope.dart';
import '../widgets/month_year_picker_sheet.dart';

/// Days in the grid window [gridDaysForMonth] returns — a fixed six-week
/// span, always a superset of what [TableCalendar] actually shows for one
/// month (4-6 rows depending on the month and week-start), so a prewarm can
/// never miss a day the real page paints.
@visibleForTesting
const int prewarmGridDayCount = 42;

/// Months either side of the focused one that [_CalendarViewState] warms —
/// radius 1, deliberately inside `CalendarBloc`'s radius-3 eviction window.
const List<int> _prewarmMonthOffsets = [-1, 1];

/// Whether a prewarm asked for around [capturedFocus] is still worth running
/// with the grid focused on [currentFocus] — i.e. whether the captured month
/// is itself still one of the months [_prewarmMonthOffsets] covers.
///
/// Whole months, the unit the window is defined in: a task queued at idle
/// priority waits out a fling and runs with a focus the grid has moved on
/// from, and warming a month nobody is looking at is 42 lookups the day cache
/// evicts before anything reads them.
@visibleForTesting
bool prewarmMonthIsNear(DateTime capturedFocus, DateTime currentFocus) {
  final months =
      (capturedFocus.year - currentFocus.year) * 12 +
      capturedFocus.month -
      currentFocus.month;
  return months == 0 || _prewarmMonthOffsets.contains(months);
}

/// The [prewarmGridDayCount]-day window `table_calendar`'s `PageView` pages
/// to for [monthAnchor] — same first-visible-day arithmetic as
/// `CalendarCore._getDaysBefore` (a pub.dev package, not forked; this is a
/// standalone reimplementation of a few lines of ISO-weekday math, not a call
/// into it). A fixed 42-day span from the correct start is always a superset
/// of the real page, whatever its row count.
@visibleForTesting
List<DateTime> gridDaysForMonth(
  DateTime monthAnchor,
  StartingDayOfWeek startingDayOfWeek,
) {
  final firstOfMonth = DateTime.utc(monthAnchor.year, monthAnchor.month);
  final startWeekdayNumber =
      StartingDayOfWeek.values.indexOf(startingDayOfWeek) + 1;
  final daysBefore = (firstOfMonth.weekday + 7 - startWeekdayNumber) % 7;
  final firstVisible = firstOfMonth.subtract(Duration(days: daysBefore));
  return [
    for (var i = 0; i < prewarmGridDayCount; i++)
      firstVisible.add(Duration(days: i)),
  ];
}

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

class _CalendarViewState extends State<_CalendarView> with RouteAware {
  /// Guards every gesture-driven sheet on this page against double opens.
  final SheetGuard _sheetGuard = SheetGuard();

  /// The ⋮ menu's `.ics` export, answered only when this page started it.
  final CalendarExportController _export = CalendarExportController();

  CalendarAppearance _appearance = const CalendarAppearance();

  /// How a partner's events are drawn on the grid and in the panel: the
  /// look re-read with the appearance on every settings return, the partner
  /// by [_readPartner].
  PartnerLook _partnerLook = const PartnerLook();

  /// Whether [_readPartner] asked since the last settings trip — once per
  /// trip, never per rebuild.
  bool _partnerAsked = false;

  /// Resolved markdown palette, so an event's description renders with the
  /// user's custom colours in the detail sheet.
  MarkdownColorPalette _colorPalette = MarkdownColorPalette.presets;

  /// An event's trip through its sheets, shared with the overview; it reads
  /// this page's slot, appearance, palette and Keep count as it goes.
  late final EventSheetsFlow _sheets = EventSheetsFlow(
    guard: _sheetGuard,
    appearance: () => _appearance,
    palette: () => _colorPalette,
    keepsHeard: () => _keepsHeard,
    partnerLook: () => _partnerLook,
  );

  /// Whether the bottom panel is expanded over the calendar grid. Transient
  /// on purpose: restoring a hidden calendar across app opens would read as
  /// "the calendar disappeared", so every visit starts with the grid shown.
  bool _panelExpanded = false;

  /// Whether the persisted filter set has been pushed into the bloc. See
  /// [_loadSettings] for why this is once-only.
  bool _filtersRestored = false;

  /// Whether the user changed the filters before the restore landed, and what
  /// they changed them to — the panel's `_filtersPicked` beside the set it
  /// picked (`calendar_bottom_panel.dart`).
  ///
  /// The restore and the write are independent, so a set read before the
  /// user's write would otherwise win on screen while the store kept the
  /// user's: the UI and the preference disagreeing until the next change.
  bool _filtersPicked = false;
  CalendarGridFilters _pickedFilters = CalendarGridFilters.none;

  /// Whether the add button shows its day label. Driven by the panel's scroll
  /// through a notifier rather than `setState`, because the only widget that
  /// cares is the button: a page-level rebuild on every scroll tick would
  /// dirty the 42-cell grid and the whole bottom panel, which is exactly what
  /// their `sameGridInputs` / `samePanelInputs` gates exist to avoid.
  final ValueNotifier<bool> _fabExtended = ValueNotifier(true);

  /// The last collapse decision, for the developer-options trace above the
  /// button. Written only while that option is on; null renders nothing.
  final ValueNotifier<String?> _fabTrace = ValueNotifier(null);

  /// Raw bottom view inset, republished once per keyboard animation frame.
  final ValueNotifier<double> _keyboardInset = ValueNotifier(0);

  /// Whether the grid renders as a single week. Flips on as the keyboard
  /// starts to open and off on the first frame it starts to close, so the
  /// grid gives space back while the keyboard is still sliding away.
  final ValueNotifier<bool> _gridCollapsed = ValueNotifier(false);

  /// Progress of the keyboard's own animation, or null when it is not
  /// animating and [KeyboardCoupledSize] should run its own tween.
  final ValueNotifier<double?> _collapseProgress = ValueNotifier(null);

  final KeyboardInsetTracker _insetTracker = KeyboardInsetTracker();

  bool _routeCovered = false;

  /// Memoized day-bar resolver. Its providers are stateless and depend only
  /// on the localization, the missed-display setting and the partner look,
  /// all of which change far less often than the grid rebuilds.
  DayBarsResolver? _barsResolver;
  AppLocalizations? _barsL10n;
  CalendarMissedDisplay? _barsMissedDisplay;

  bool? _barsRailActive;

  /// The two parts of the partner look the bars read: a new photo of the
  /// partner draws no bar differently, so it must not clear the grid's
  /// output caches with a new resolver.
  ({ShareEventLook look, String? name})? _barsPartner;

  /// The three layer flags the bar/tint/summary resolvers are composed from.
  /// A record so one comparison covers all three in every memo key.
  ({bool holidays, bool fasting, bool money})? _barsLayers;

  static ({bool holidays, bool fasting, bool money}) _layersOf(
    CalendarGridFilters filters,
  ) => (
    holidays: filters.showHolidays,
    fasting: filters.showFasting,
    money: filters.showMoney,
  );

  DayBarsResolver _resolverFor(AppLocalizations l10n, CalendarGridFilters f) {
    final missed = _appearance.missedDisplay;
    // A rail event is excluded from the bottom strip, but only while the rail
    // renders — turning the rail off must never silently drop events from the
    // grid — so the style is part of how the bars resolver is built, and
    // therefore part of its memo key. The layer flags are in it for the same
    // reason: they decide which providers exist.
    final railActive = _railStyle != DayRailStyle.none;
    final layers = _layersOf(f);
    final partner = (look: _partnerLook.look, name: _partnerLook.name);
    if (_barsResolver == null ||
        _barsL10n != l10n ||
        _barsMissedDisplay != missed ||
        _barsRailActive != railActive ||
        _barsLayers != layers ||
        _barsPartner != partner) {
      _barsResolver = DayBarsResolver.defaults(
        l10n,
        missedDisplay: missed,
        railActive: railActive,
        showHolidays: layers.holidays,
        showFasting: layers.fasting,
        showMoney: layers.money,
        partner: _partnerLook,
      );
      _barsL10n = l10n;
      _barsMissedDisplay = missed;
      _barsRailActive = railActive;
      _barsLayers = layers;
      _barsPartner = partner;
    }
    return _barsResolver!;
  }

  DayRailStyle get _railStyle => _appearance.dayRailStyle;

  int get _maxRailMarks => _appearance.maxDayRailMarks;

  /// Memoized rail resolver, on the same terms as [_resolverFor]: its one
  /// provider is stateless and reads only the localization and the
  /// missed-display setting. Rail *style* and *max* are paint-side widget
  /// parameters, deliberately not resolver inputs, so neither one reaches
  /// this memo key.
  ///
  /// That is not the same as saying they never clear [_railOutputCache]: both
  /// live in `CalendarAppearance.props`, so with `eventTint` on — the branch
  /// where `CellTintResolver.defaults` allocates rather than returning a
  /// canonicalized `const` — changing the rail's max rebuilds the *tint*
  /// resolver, which is part of the generation record, and all three caches
  /// clear together. One extra recompute on a settings return; not a
  /// correctness problem, and not an invariant to rely on.
  DayRailResolver? _railResolver;
  AppLocalizations? _railL10n;
  CalendarMissedDisplay? _railMissedDisplay;

  DayRailResolver _railResolverFor(AppLocalizations l10n) {
    final missed = _appearance.missedDisplay;
    if (_railResolver == null ||
        _railL10n != l10n ||
        _railMissedDisplay != missed) {
      _railResolver = DayRailResolver.defaults(l10n, missedDisplay: missed);
      _railL10n = l10n;
      _railMissedDisplay = missed;
    }
    return _railResolver!;
  }

  /// Memoized cell-wash resolver, rebuilt only when the appearance or the
  /// fasting layer changes — the wash has no holiday or money source, so the
  /// other two flags are not inputs here.
  ///
  /// `cellStyleLight`/`cellStyleDark` are paint-side, exactly like the rail's
  /// `railStyle`/`maxRailMarks` note above, and the resolver never sees them.
  /// They are still `CalendarAppearance` props, so picking one *does* miss
  /// this memo and drop the output caches. Harmless and deliberate: it costs
  /// one extra 42-cell recompute on a settings return, and keeping the memo
  /// key as the whole appearance is what makes it impossible to add a real
  /// resolver input and forget to invalidate.
  CellTintResolver? _tintResolver;
  CalendarAppearance? _tintAppearance;
  bool? _tintShowFasting;

  CellTintResolver _cellTintResolverFor(CalendarGridFilters filters) {
    final showFasting = filters.showFasting;
    if (_tintResolver == null ||
        _tintAppearance != _appearance ||
        _tintShowFasting != showFasting) {
      _tintResolver = CellTintResolver.defaults(
        _appearance,
        showFasting: showFasting,
      );
      _tintAppearance = _appearance;
      _tintShowFasting = showFasting;
    }
    return _tintResolver!;
  }

  /// Per-day memo of resolver **output** — `_resolverFor`/`_cellTintResolver`
  /// above only memoize the resolver *instances*, so a rebuild that changes
  /// nothing they read (a day tap, a format toggle — both ride
  /// `sameGridInputs` for other reasons) still re-ran `.resolve()` for all 42
  /// cells. Cleared wholesale whenever [_outputGeneration] no longer matches
  /// — see [_syncResolverOutputCache].
  final Map<DateTime, List<DayBar>> _barsOutputCache = {};
  final Map<DateTime, DayCellTint> _tintOutputCache = {};
  final Map<DateTime, List<DayRailMark>> _railOutputCache = {};

  /// Generation the three output caches above were last built against, or
  /// `null` before the first grid build.
  ///
  /// One int folding every input a cell's bars/tint can depend on —
  /// recomputed here, once per grid build (never once per cell) — so a
  /// rebuild whose cause is not one of these inputs (day selection, a format
  /// toggle, an unrelated settings-return rebuild) reuses every cached entry,
  /// and one that is drops the whole memo and starts over. Mirrors
  /// `CalendarBloc._syncHolidayGeneration`'s shape: a generation drops a
  /// cache, it never keys one — composing a tuple key per cell instead would
  /// grow the map on every facade tick rather than clearing it.
  ///
  /// `occurrenceRevision` is deliberately absent: no grid resolver reads
  /// `OccurrenceDescriptions`, only the day/timeline panel does
  /// (`EventSummaryProvider`). `selectedDay`/`focusedDay`/`format` are also
  /// absent — none of them is read by `DayBarsResolver`/`CellTintResolver` —
  /// which is exactly what lets a day tap or a month page reuse this memo
  /// instead of invalidating it.
  /// A record, not an `Object.hash` fold: a hash is a *probabilistically*
  /// incomplete key, and the whole failure this memo must not have is a cell
  /// left stale because its inputs changed without the key noticing. Records
  /// compare field by field, and `List`/`Set`/the two resolvers all inherit
  /// identity `==`, so this matches the identity semantics `sameGridInputs`
  /// already relies on while being exact.
  ({
    Object allEvents,
    Object filters,
    int membershipRevision,
    int presenceRevision,
    int holidayRevision,
    int categoryRevision,
    int fastingRevision,
    int? ledgerRevision,
    Object barsResolver,
    Object tintResolver,
    Object railResolver,
  })?
  _outputGeneration;

  void _syncResolverOutputCache(
    CalendarPageLoaded state,
    DayBarsResolver barsResolver,
    CellTintResolver tintResolver,
    DayRailResolver railResolver,
  ) {
    final generation = (
      allEvents: state.allEvents,
      filters: state.filters,
      membershipRevision: state.membershipRevision,
      presenceRevision: state.presenceRevision,
      holidayRevision: PublicHolidays.revision,
      categoryRevision: CalendarCategories.revision,
      fastingRevision: FastingCalendar.revision,
      ledgerRevision: NoteMoneyLedgerService.instanceOrNull?.revision,
      barsResolver: barsResolver,
      tintResolver: tintResolver,
      railResolver: railResolver,
    );
    if (_outputGeneration == generation) return;
    _outputGeneration = generation;
    _barsOutputCache.clear();
    _tintOutputCache.clear();
    _railOutputCache.clear();
  }

  void _evictColdResolverOutputs(DateTime focusedDay) {
    final (start, endExclusive) = CalendarBloc.dayCacheWindowFor(focusedDay);
    bool cold(DateTime day, Object? _) =>
        day.isBefore(start) || !day.isBefore(endExclusive);
    _barsOutputCache.removeWhere(cold);
    _tintOutputCache.removeWhere(cold);
    _railOutputCache.removeWhere(cold);
  }

  @override
  void initState() {
    super.initState();
    _keyboardInset.addListener(_handleKeyboardInset);
    DevOptions.instance.addListener(_handleDevOptions);
    _loadSettings();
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

  /// How many Keeps this page has heard of, whichever calendar answered
  /// them.
  ///
  /// The reload a Keep is answered with reaches everything the bloc draws,
  /// and nothing of a detail-sheet trip that was already under way: the trip
  /// holds its own copy of the event ([EventSheetsFlow]) and saves that copy
  /// whole. A trip remembers this number as it starts, and a different one
  /// later is how it knows that the flag on its copy may no longer be the
  /// event's.
  int _keepsHeard = 0;

  /// The events the bloc held when a Keep was answered while the initial
  /// target was still to be served: the one list that shows the kept event
  /// as it was. Dropped once the target has been served.
  List<CalendarEvent>? _eventsBeforeKeep;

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

  /// Whether the `initialDay` / `initialEventId` request has been served.
  bool _initialTargetDone = false;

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
  void _openOccurrence(
    CalendarPageState state,
    DateTime? requested,
    String? eventId,
  ) {
    if (state is! CalendarPageLoaded) return;

    final day = requested == null
        ? state.selectedDay
        : DateTime.utc(requested.year, requested.month, requested.day);
    if (requested != null) {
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_sheets.openDetail(context, event, day));
    });
    // A request served by the page already on top pops nothing, and a day
    // already selected changes nothing on screen: without a frame asked
    // for, the callback above would wait for an unrelated one.
    WidgetsBinding.instance.ensureVisualUpdate();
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
      AppNavigator.routeObserver.subscribe(this, route);
    }
    _reloadIfStale();
  }

  @override
  void dispose() {
    AppNavigator.routeObserver.unsubscribe(this);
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
    // Coming back to the page is a fresh look at it: whatever the list was
    // doing before the settings trip, the label is the useful state now.
    _fabExtended.value = true;
  }

  /// Re-reads the event store when it was replaced underneath the bloc.
  ///
  /// `CalendarBloc` lives above `MaterialApp` and is never disposed, so a
  /// backup restore or a database switch leaves it holding events from a store
  /// that no longer exists — and because the day cache is dropped by the
  /// holiday generation check, the result is stale data freshly recomputed
  /// rather than an obvious blank. Gated on the revision so an ordinary
  /// drawer-open of the calendar does not pay for a reload.
  void _reloadIfStale() {
    final bloc = context.read<CalendarBloc>();
    if (bloc.isStale) bloc.add(const LoadCalendarEvents());
  }

  Future<void> _loadSettings() async {
    // Restored **once**, on the first load only. `_loadSettings` also runs on
    // every settings return, and re-applying the stored set there would race
    // an in-session change whose write has not landed yet — undoing a chip the
    // user just removed. The bloc records the filters even while it is still
    // `CalendarPageInitial`, so this can fire before the first load finishes.
    // Read before the trip, because the trip itself ends the wait either way.
    final restoring = !_filtersRestored;
    try {
      final settings = await SettingsService.getInstance();
      // One statement, not sixteen sequential single-row reads: every await
      // here is a separate round trip to the drift isolate, so their latencies
      // add, and resolving appearance after the first frame visibly
      // re-lays-out the grid.
      final loaded = await settings.getCalendarPageSettings();
      if (!mounted) return;
      // Static sync facade, mirroring PublicHolidays: configure() is a no-op
      // when unchanged, so the reload-on-settings-return path stays cheap.
      FastingCalendar.configure(
        traditions: loaded.fastingTraditions,
        appearance: loaded.fastingAppearance,
        orthodoxGreatFasts: loaded.fastingGreatFasts,
        schedule: loaded.fastingSchedule,
      );
      if (restoring) {
        // A change made while this read was out was made on the defaults, so
        // it is replayed field by field onto the stored set rather than
        // dropped or allowed to lose — the panel's `_replayOnto`, for the same
        // race.
        final restored = _filtersPicked
            ? _replayOnto(loaded.filters, picked: _pickedFilters)
            : loaded.filters;
        if (!restored.isEmpty || restored.panelShowsAll) {
          context.read<CalendarBloc>().add(
            ChangeCalendarFilters(filters: restored),
          );
        }
        // The pick the restore merged was never written — `_applyFilters` ran
        // before this read returned — so the store follows what the grid now
        // shows.
        if (_filtersPicked) unawaited(_persistFilters(restored));
      }
      setState(() {
        _appearance = loaded.appearance;
        _colorPalette = loaded.palette;
        _partnerLook = PartnerLook(
          look: loaded.share.eventLook,
          partner: _partnerLook.partner,
          name: _partnerLook.name,
          markMine: loaded.share.markMine,
          unpaired: _partnerLook.unpaired,
        );
      });
      // The pairing may have changed on the page this trip returned from.
      _partnerAsked = false;
      unawaited(_readPartner());
    } catch (e) {
      // A settings trip that fails leaves the page on its defaults; it must
      // not also take the session's writes with it.
      debugPrint('[CalendarPage] Settings load failed: $e');
    } finally {
      // Whichever way the trip ended, the filters are no longer waiting for
      // it: left false, `_applyFilters` would drop every filter write for the
      // rest of the session. A pick made before a failed read stays unwritten
      // — there is no stored set to replay it onto, and writing the defaults
      // it was made on would replace axes the user never chose.
      _filtersRestored = true;
    }
  }

  /// Reads who the partner is, once per settings trip and only while the
  /// calendar holds an event of theirs or one I share with them: an account
  /// that never paired opens no sharing for its calendar.
  Future<void> _readPartner() async {
    if (_partnerAsked) return;
    final state = context.read<CalendarBloc>().state;
    if (state is! CalendarPageLoaded ||
        !(state.holdsPartnerEvents || state.holdsSharedByMe)) {
      return;
    }
    _partnerAsked = true;
    final ShareAudience? audience;
    try {
      audience = (await ShareService.getInstance()).availability.audience;
    } catch (e, st) {
      // The rows keep the localized stand-in for the name and the person
      // glyph for the face until the next change of events asks again.
      debugPrint('[CalendarPage] partner not read: $e\n$st');
      _partnerAsked = false;
      return;
    }
    if (!mounted) return;
    final next = PartnerLook(
      look: _partnerLook.look,
      partner: audience?.members.firstOrNull,
      name: audience?.displayName,
      markMine: _partnerLook.markMine,
      unpaired: audience == null,
    );
    if (next != _partnerLook) setState(() => _partnerLook = next);
  }

  /// The one funnel for a filter change: the bloc renders it, and it is
  /// written back so the next app open sees it. Every surface that can change
  /// a filter — the sheet's Apply and each summary chip's `x` — goes through
  /// here, or the two would drift.
  void _applyFilters(BuildContext context, CalendarGridFilters filters) {
    _filtersPicked = true;
    _pickedFilters = filters;
    context.read<CalendarBloc>().add(ChangeCalendarFilters(filters: filters));
    // Before the restore lands, the change was made on the defaults: writing
    // it would replace the stored categories, range and layers with defaults
    // the user never chose. [_loadSettings] replays it onto the stored set and
    // writes the merge.
    if (!_filtersRestored) return;
    unawaited(_persistFilters(filters));
  }

  /// [stored] with every axis the user changed before the restore landed taken
  /// from [picked]. Those changes were made on the defaults, so an axis still
  /// at its default was not touched and the stored value stands — the panel's
  /// `_replayOnto`, field for field.
  static CalendarGridFilters _replayOnto(
    CalendarGridFilters stored, {
    required CalendarGridFilters picked,
  }) {
    const base = CalendarGridFilters.none;
    T pick<T>(T Function(CalendarGridFilters filters) field) =>
        field(picked) == field(base) ? field(stored) : field(picked);
    Set<E> pickSet<E>(Set<E> Function(CalendarGridFilters filters) field) =>
        setEquals(field(picked), field(base)) ? field(stored) : field(picked);
    return CalendarGridFilters(
      hiddenCategoryIds: pickSet((f) => f.hiddenCategoryIds),
      priorities: pickSet((f) => f.priorities),
      eventType: pick((f) => f.eventType),
      timing: pick((f) => f.timing),
      trackedOnly: pick((f) => f.trackedOnly),
      linkedNotesOnly: pick((f) => f.linkedNotesOnly),
      moneyOnly: pick((f) => f.moneyOnly),
      withDescriptionOnly: pick((f) => f.withDescriptionOnly),
      countedOnly: pick((f) => f.countedOnly),
      missedOnly: pick((f) => f.missedOnly),
      hideEnded: pick((f) => f.hideEnded),
      showHolidays: pick((f) => f.showHolidays),
      showFasting: pick((f) => f.showFasting),
      showMoney: pick((f) => f.showMoney),
      panelShowsAll: pick((f) => f.panelShowsAll),
    );
  }

  Future<void> _persistFilters(CalendarGridFilters filters) async {
    try {
      final settings = await SettingsService.getInstance();
      await settings.setCalendarGridFilters(filters);
    } catch (e) {
      // A preference that failed to save is not worth interrupting the user
      // over: the filter is already applied, it just will not survive a
      // restart.
      debugPrint('[CalendarPage] Filter persist failed: $e');
    }
  }

  /// Narrow projections of the bloc state, one per app-bar/FAB `buildWhen`.
  ///
  /// Each of those builders renders a single control that depends on a bit or
  /// two of the state; without a `buildWhen` they all rebuilt on every
  /// emission, including the occurrence and presence ticks that only concern
  /// the day panel.
  static bool _isLoaded(CalendarPageState state) => state is CalendarPageLoaded;

  /// How many filters are narrowing the grid — the app-bar badge's count, and
  /// the signal its `buildWhen` watches. Zero means the icon shows unfilled
  /// and no chip row is mounted.
  static int _activeFilterCount(CalendarPageState state) =>
      state is CalendarPageLoaded ? state.filters.activeCount : 0;

  static bool _hasEvents(CalendarPageState state) =>
      state is CalendarPageLoaded && state.allEvents.isNotEmpty;

  static DateTime? _selectedDayOf(CalendarPageState state) =>
      state is CalendarPageLoaded ? state.selectedDay : null;

  /// The grid's format as the view menu checks it. Month before the load,
  /// which is what the loaded state starts on.
  static CalendarFormat _formatOf(CalendarPageState state) =>
      state is CalendarPageLoaded ? state.format : CalendarFormat.month;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

    final scaffold = Scaffold(
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        titleSpacing: CalendarViewMenu.titleSpacing,
        excludeHeaderSemantics: true,
        title: BlocBuilder<CalendarBloc, CalendarPageState>(
          buildWhen: (previous, current) =>
              _isLoaded(previous) != _isLoaded(current) ||
              _formatOf(previous) != _formatOf(current),
          builder: (context, state) {
            return CalendarViewMenu(
              page: CalendarViewPage.calendar,
              onPageSelected: (page) => switch (page) {
                CalendarViewPage.report => AppNavigator.switchToCalendarReport(
                  context,
                ),
                CalendarViewPage.checks => AppNavigator.switchToCalendarChecks(
                  context,
                ),
                _ => AppNavigator.switchToCalendarOverview(context),
              },
              format: _formatOf(state),
              onFormatSelected: !_isLoaded(state)
                  ? null
                  : (format) => context.read<CalendarBloc>().add(
                      ChangeCalendarFormat(format: format),
                    ),
            );
          },
        ),
        // Flat like the browser bars. Material's scrolled-under state painted
        // a band behind the title whenever the panel list scrolled — and in
        // this Flutter it is a *colour* state (the default background resolves
        // to `surfaceContainer` while scrolled under), so a pinned colour is
        // what stops it; the zero elevation only drops the shadow.
        backgroundColor: Theme.of(context).colorScheme.surface,
        scrolledUnderElevation: 0,
        // The overview's bar geometry, so switching pages through the title
        // menu moves nothing: the leading glyph and the actions take their
        // size and colour from here, `onSurface` as the browser's bars draw
        // them.
        toolbarHeight: AppBarMetrics.toolbarHeight,
        iconTheme: IconThemeData(
          size: AppBarMetrics.glyphSize,
          color: Theme.of(context).colorScheme.onSurface,
        ),
        actionsIconTheme: IconThemeData(
          size: AppBarMetrics.glyphSize,
          color: Theme.of(context).colorScheme.onSurface,
        ),
        actions: [
          // Saved filters sit **left of** the filter button, in reading order:
          // you reach for a filter you already have before you build a new
          // one. It has no badge — a saved filter is not itself a restriction,
          // and a second count beside the filter badge would only compete
          // with it.
          BlocBuilder<CalendarBloc, CalendarPageState>(
            buildWhen: (previous, current) =>
                _isLoaded(previous) != _isLoaded(current),
            builder: (context, state) {
              return AutomationId(
                identifier: SemanticsIds.calendarSavedFiltersOpen,
                child: IconButton(
                  tooltip: l10n.filterPresetsTitle,
                  iconSize: AppBarMetrics.glyphSize,
                  icon: const Icon(Icons.bookmarks_outlined),
                  onPressed: !_isLoaded(state)
                      ? null
                      : () {
                          // Read at press time: this buildWhen tracks only
                          // whether the page has loaded, so a captured state
                          // would carry stale filters.
                          final current = context.read<CalendarBloc>().state;
                          if (current is! CalendarPageLoaded) return;
                          _openPresetSheet(context, current);
                        },
                ),
              );
            },
          ),
          BlocBuilder<CalendarBloc, CalendarPageState>(
            buildWhen: (previous, current) =>
                _isLoaded(previous) != _isLoaded(current) ||
                _activeFilterCount(previous) != _activeFilterCount(current),
            builder: (context, state) {
              final isLoaded = _isLoaded(state);
              final active = _activeFilterCount(state);
              return AutomationId(
                identifier: SemanticsIds.calendarFilterOpen,
                child: IconButton(
                  tooltip: l10n.filterCalendar,
                  isSelected: active > 0,
                  iconSize: AppBarMetrics.glyphSize,
                  // The badge rides the glyph, inside the button's 48 dp
                  // box: around the button Material puts a labelled badge
                  // 4 dp above its child, which a 48 dp bar's toolbar clip
                  // cuts off (the overview's tune button is built alike).
                  // Its count stays out of the button's merged node: a
                  // label there would replace the tooltip as what Android
                  // 9+ announces, and the button would be read as a bare
                  // number (a spoken count needs words of its own).
                  icon: ExcludeSemantics(
                    child: Badge.count(
                      count: active,
                      isLabelVisible: active > 0,
                      child: Icon(
                        active > 0
                            ? Icons.filter_alt_rounded
                            : Icons.filter_alt_outlined,
                      ),
                    ),
                  ),
                  onPressed: !isLoaded
                      ? null
                      : () {
                          // Read at press time, not from the builder's
                          // state: this buildWhen tracks only the count, so
                          // a set swapped for another of the same size
                          // would reach the sheet stale.
                          final current = context.read<CalendarBloc>().state;
                          if (current is! CalendarPageLoaded) return;
                          _openFilterSheet(context, current);
                        },
                ),
              );
            },
          ),
          BlocBuilder<CalendarBloc, CalendarPageState>(
            buildWhen: (previous, current) =>
                _hasEvents(previous) != _hasEvents(current),
            builder: (context, state) {
              return CalendarOverflowMenu(
                onAlerts: () => AppNavigator.toAlertsFromCalendar(context),
                onCategories: () => AppNavigator.toCalendarCategories(context),
                onExport: !_hasEvents(state)
                    ? null
                    : () {
                        // Read at selection time: this buildWhen only tracks
                        // whether the list is empty, so a captured state
                        // could carry a stale event list.
                        final current = context.read<CalendarBloc>().state;
                        if (current is! CalendarPageLoaded) return;
                        _export.start(context, current.allEvents);
                      },
                onGuide: () => AppNavigator.toCalendarGuide(context),
                onSettings: () => _openSettings(context),
              );
            },
          ),
        ],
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
      // `ScrollNotification`s.
      body: NotificationListener<Notification>(
        onNotification: (notification) {
          final extended = fabExtendedFor(notification);
          if (extended != null) _fabExtended.value = extended;
          if (DevOptions.instance.showAddButtonTrace) {
            final line = describeFabNotification(notification, extended);
            if (line != null) _fabTrace.value = line;
          }
          // Never swallow it: the panel's own scroll machinery listens too.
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
            return Column(
              children: [
                // Opt-in (off by default), then its own builder gated on the
                // filter set: the row is mounted only while the setting is on
                // and something is being hidden, and neither
                // the grid nor the panel rebuilds when a chip is removed —
                // that reaches them through the bloc, as any other filter
                // change does. The grid's height is fixed (rows are sized
                // from the cell metrics, not from what is left over), so the
                // row costs the bottom panel a few pixels and shifts nothing
                // above it.
                if (_appearance.showFilterChips)
                  BlocBuilder<CalendarBloc, CalendarPageState>(
                    buildWhen: (previous, current) =>
                        previous is! CalendarPageLoaded ||
                        current is! CalendarPageLoaded ||
                        !identical(previous.filters, current.filters),
                    builder: (context, state) {
                      if (state is! CalendarPageLoaded) {
                        return const SizedBox.shrink();
                      }
                      return CalendarFilterChips(
                        filters: state.filters,
                        onChanged: (filters) => _applyFilters(context, filters),
                        // Read at press time, like every callback under a
                        // narrowed buildWhen.
                        onOpenFilters: () {
                          final current = context.read<CalendarBloc>().state;
                          if (current is! CalendarPageLoaded) return;
                          _openFilterSheet(context, current);
                        },
                      );
                    },
                  ),
                // AnimatedSize collapses the grid to zero height when the
                // panel is expanded — the grid keeps its own state either way
                // and no manual layout math is involved.
                AnimatedSize(
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  alignment: Alignment.topCenter,
                  child: _panelExpanded
                      ? const SizedBox(width: double.infinity)
                      : RepaintBoundary(
                          child: KeyboardCoupledSize(
                            progress: _collapseProgress,
                            child: ValueListenableBuilder<bool>(
                              valueListenable: _gridCollapsed,
                              builder: (context, keyboardVisible, _) =>
                                  BlocBuilder<CalendarBloc, CalendarPageState>(
                                    buildWhen: (previous, current) =>
                                        previous is! CalendarPageLoaded ||
                                        current is! CalendarPageLoaded ||
                                        !previous.sameGridInputs(current),
                                    builder: (context, state) {
                                      if (state is! CalendarPageLoaded) {
                                        return const SizedBox(
                                          width: double.infinity,
                                        );
                                      }
                                      final barsResolver = _resolverFor(
                                        l10n,
                                        state.filters,
                                      );
                                      final tintResolver = _cellTintResolverFor(
                                        state.filters,
                                      );
                                      final railResolver = _railResolverFor(
                                        l10n,
                                      );
                                      _syncResolverOutputCache(
                                        state,
                                        barsResolver,
                                        tintResolver,
                                        railResolver,
                                      );
                                      return _CalendarTable(
                                        state: state,
                                        format: keyboardVisible
                                            ? CalendarFormat.week
                                            : state.format,
                                        formatLocked: keyboardVisible,
                                        appearance: _appearance,
                                        barsResolver: barsResolver,
                                        tintResolver: tintResolver,
                                        railResolver: railResolver,
                                        railStyle: _railStyle,
                                        railBasePosition:
                                            _appearance.dayRailBasePosition,
                                        maxRailMarks: _maxRailMarks,
                                        barsOutputCache: _barsOutputCache,
                                        tintOutputCache: _tintOutputCache,
                                        railOutputCache: _railOutputCache,
                                        onDayLongPressed: (day) =>
                                            _quickAddFromTemplate(context, day),
                                        sheetGuard: _sheetGuard,
                                      );
                                    },
                                  ),
                            ),
                          ),
                        ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: RepaintBoundary(
                    child: BlocBuilder<CalendarBloc, CalendarPageState>(
                      // The panel ignores focus/format, so month paging and a
                      // format toggle must not rebuild it — that is what used to
                      // re-run the agenda scan on every grid page turn.
                      buildWhen: (previous, current) =>
                          previous is! CalendarPageLoaded ||
                          current is! CalendarPageLoaded ||
                          !previous.samePanelInputs(current),
                      builder: (context, state) {
                        if (state is! CalendarPageLoaded) {
                          return const SizedBox.shrink();
                        }
                        return CalendarBottomPanel(
                          loaded: state,
                          appearance: _appearance,
                          partnerLook: _partnerLook,
                          expanded: _panelExpanded,
                          onToggleExpanded: () => setState(() {
                            _panelExpanded = !_panelExpanded;
                            // The panel just changed shape under the button;
                            // start it labelled, as a fresh list would.
                            _fabExtended.value = true;
                          }),
                          onEditEvent: (eventId, day) =>
                              _editEvent(context, eventId, day),
                          onShowEvent: (event, day) =>
                              _sheets.openDetail(context, event, day),
                          onOpenNote: (event) =>
                              _sheets.openLinkedNote(context, event),
                          colorPalette: _colorPalette,
                          showRecurrenceLabels:
                              _appearance.showRecurrenceLabels,
                          missedDisplay: _appearance.missedDisplay,
                          onSuppressHoliday: (day) =>
                              _removeHoliday(context, day),
                          onToggleMissed: (event, day, missed) =>
                              EventSheetsFlow.setOccurrencePresence(
                                context.read<CalendarBloc>(),
                                event.id,
                                day,
                                missed,
                              ),
                        );
                      },
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
      // The outer builder follows the developer options so the trace caption
      // appears the moment its toggle flips, without a page rebuild.
      floatingActionButton: ListenableBuilder(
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
                // Inert until the calendar services have resolved. The editor
                // reads `CalendarCategories`, which stays empty until then, so
                // an early tap would open a picker showing no categories and
                // default the event to the `other` fallback.
                selectedDay: _selectedDayOf(state),
                appearance: _appearance,
                extended: _fabExtended,
                trace: trace,
                onPressed: (day) => _sheets.openEditor(context, day: day),
                onLongPressed: (day) => _quickAddFromTemplate(context, day),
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
          // A new target day is the one moment the label is the whole point
          // of the button, wherever the list happened to be — and a day
          // panel that keeps its scroll position across the change would
          // otherwise leave a bare `+` naming nothing.
          listenWhen: (previous, current) =>
              _selectedDayOf(previous) != _selectedDayOf(current),
          listener: (context, state) => _fabExtended.value = true,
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
      child: _KeyboardInsetProbe(inset: _keyboardInset, child: scaffold),
    );
  }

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
    switch (choice) {
      case EventTemplateBlank():
        await _sheets.editorSheet(context, day: normalized);
      case EventTemplateQuickAlarm():
        await _quickAlarmBody(context, normalized);
      case EventTemplatePicked(:final template):
        final l10n = AppLocalizations.of(context)!;
        final bloc = context.read<CalendarBloc>();
        final event = template.buildEvent(
          id: const Uuid().v4(),
          startDate: normalized,
        );
        bloc.add(CreateCalendarEvent(event: event));
        // A rule can legitimately skip its own anchor (a weekly template whose
        // weekday set excludes the pressed day), so the confirmation names the
        // day it will actually land on rather than letting it look like
        // nothing happened.
        final firstDay = _firstOccurrenceOf(event, from: normalized);
        CustomSnackbar.showWithAction(
          context,
          message: firstDay == null || firstDay == normalized
              ? l10n.eventCreatedFromTemplate(event.title)
              : l10n.eventCreatedFromTemplateOn(
                  event.title,
                  DateFormat.MMMEd(l10n.localeName).format(firstDay),
                ),
          actionLabel: l10n.undo,
          onAction: () => bloc.add(DeleteCalendarEvent(eventId: event.id)),
        );
    }
  }

  /// The quick-alarm sheet from a gesture that owns no sheet slot yet — the
  /// tile's request. The picker's row calls the body directly, inside its
  /// own slot.
  Future<void> _quickAlarm(BuildContext context, DateTime day) =>
      _sheetGuard.run<void>(() => _quickAlarmBody(context, day));

  /// The quick-alarm sheet on [day] and what its draft becomes: one one-time
  /// event with one alert at start, created in the template-add pattern —
  /// dispatched at once, undone by deleting the event.
  Future<void> _quickAlarmBody(BuildContext context, DateTime day) async {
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

  Future<void> _openFilterSheet(
    BuildContext context,
    CalendarPageLoaded state,
  ) => _sheetGuard.run<void>(() => _filterSheetBody(context, state));

  Future<void> _filterSheetBody(
    BuildContext context,
    CalendarPageLoaded state,
  ) async {
    final filters = await CalendarFilterSheet.show(
      context,
      filters: state.filters,
      partnerLook: _partnerLook,
    );
    if (filters == null || !context.mounted) return;
    _applyFilters(context, filters);
  }

  /// Opens the saved-filter list. Applying one goes through the same
  /// [_applyFilters] funnel a sheet Apply does, so a preset is persisted as
  /// the live filter exactly like any other change — pick it today, reopen the
  /// app tomorrow, still filtered.
  Future<void> _openPresetSheet(
    BuildContext context,
    CalendarPageLoaded state,
  ) => _sheetGuard.run<void>(() => _presetSheetBody(context, state));

  Future<void> _presetSheetBody(
    BuildContext context,
    CalendarPageLoaded state,
  ) async {
    final picked = await FilterPresetSheet.show(
      context,
      current: state.filters,
    );
    if (picked == null || !context.mounted) return;
    _applyFilters(context, picked);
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

  /// Warms [CalendarBloc.eventsForDay] for the month before and after
  /// [focusedDay], so the first drag onto either neighbour is a cache hit
  /// instead of a cold scan across all its visible days. Read-only —
  /// dispatches nothing, calls `setState` on nothing — so, unlike the
  /// memoized lookup itself, it is safe to run outside build.
  ///
  /// **One task per month, at [Priority.idle], and both halves of that
  /// matter.** A post-frame callback would run on the UI thread before the
  /// next vsync, so paying 84 cold lookups there during a continuous swipe
  /// relocates jank rather than removing it. But idle priority alone only
  /// governs when a task *starts*: `SchedulerBinding` runs one queued task to
  /// completion per event-loop turn, so a single task covering both months
  /// would still block for both once it began. Queuing them separately halves
  /// that worst case and — because the scheduling strategy is re-consulted
  /// per task — lets the second month defer if a fling starts after the
  /// first. The default strategy skips idle tasks while transient callbacks
  /// are pending, so they wait out the drag and stay queued, never dropped.
  ///
  /// Each task re-checks [mounted] and the state independently: they land at
  /// least a frame apart, and either could change in between (a pop, a
  /// database switch, a fast page-to-page swipe).
  void _schedulePrewarm(DateTime focusedDay) {
    for (final monthOffset in _prewarmMonthOffsets) {
      SchedulerBinding.instance.scheduleTask(() {
        if (!mounted) return;
        final state = context.read<CalendarBloc>().state;
        if (state is! CalendarPageLoaded) return;
        // Idle tasks are deferred, never dropped, so a fling through ten
        // months leaves twenty of them queued and the ones that run after it
        // settles would warm months the grid has long left behind — 42
        // lookups each, every one outside the day cache's window, written
        // cold. The window is defined around the focus of the moment the
        // warming happens, not the moment it was asked for.
        if (!prewarmMonthIsNear(focusedDay, state.focusedDay)) return;
        _prewarmMonth(focusedDay, monthOffset);
      }, Priority.idle);
    }
  }

  /// The window this fills — radius 1 month around [focusedDay] — is
  /// strictly inside [CalendarBloc]'s day-cache eviction window (radius 3):
  /// same "months relative to focus" definition, different radii, so nothing
  /// warmed here is ever evicted before the grid gets to read it.
  void _prewarmMonth(DateTime focusedDay, int monthOffset) {
    final bloc = context.read<CalendarBloc>();
    final monthAnchor = DateTime.utc(
      focusedDay.year,
      focusedDay.month + monthOffset,
    );
    final startingDayOfWeek = startingDayOfWeekFor(_appearance.weekStart);
    for (final day in gridDaysForMonth(monthAnchor, startingDayOfWeek)) {
      bloc.eventsForDay(day);
    }
  }
}

class _CalendarTable extends StatelessWidget {
  /// Range the grid and the header's date picker both span, so jumping to a
  /// date can never land on a page the calendar refuses to show. Shared with
  /// the event editor's day pickers via [CalendarBounds] — a date the user
  /// can anchor an event on must also be a date they can browse to.
  static final DateTime _firstDay = CalendarBounds.earliest;
  static final DateTime _lastDay = CalendarBounds.latest;

  static final Map<String, DateFormat> _monthYearFormatCache = {};

  final CalendarPageLoaded state;
  final CalendarFormat format;
  final bool formatLocked;
  final CalendarAppearance appearance;

  /// Built once by [_CalendarViewState] and rebuilt only when its inputs
  /// change — the providers are stateless, and the grid rebuilds far more
  /// often than the localization or the missed-display setting does.
  final DayBarsResolver barsResolver;

  /// Same deal for the cell wash: its providers depend only on the
  /// appearance, which the page already reloads when settings change.
  final CellTintResolver tintResolver;

  /// And for the left-edge rail. [railStyle], [railBasePosition] and
  /// [maxRailMarks] are paint-side
  /// parameters the resolver never sees, so changing either repaints without
  /// dropping [railOutputCache].
  final DayRailResolver railResolver;
  final DayRailStyle railStyle;
  final DayRailBasePosition railBasePosition;
  final int maxRailMarks;

  /// Per-day memo of [barsResolver]/[tintResolver] **output**, owned by
  /// [_CalendarViewState] and kept valid by its
  /// `_syncResolverOutputCache` — this widget only reads and populates it,
  /// never decides when to drop it. Passed down (rather than rebuilt here)
  /// because this widget is reconstructed on every grid build, while the
  /// memo needs to survive across builds whose generation has not changed.
  final Map<DateTime, List<DayBar>> barsOutputCache;
  final Map<DateTime, DayCellTint> tintOutputCache;
  final Map<DateTime, List<DayRailMark>> railOutputCache;

  /// Long-press quick-add. The grid only reports the day; deciding what to do
  /// with it (pick a template, create, undo) belongs to the page, which owns
  /// the sheets and the bloc.
  final ValueChanged<DateTime> onDayLongPressed;

  /// The page's one in-flight sheet slot. Passed down because this widget is
  /// reconstructed on every grid build, so a flag it owned itself would reset
  /// under the very double tap it exists to catch.
  final SheetGuard sheetGuard;

  const _CalendarTable({
    required this.state,
    required this.format,
    required this.formatLocked,
    required this.appearance,
    required this.barsResolver,
    required this.tintResolver,
    required this.railResolver,
    required this.railStyle,
    required this.railBasePosition,
    required this.maxRailMarks,
    required this.barsOutputCache,
    required this.tintOutputCache,
    required this.railOutputCache,
    required this.onDayLongPressed,
    required this.sheetGuard,
  });

  StartingDayOfWeek get _startingDayOfWeek =>
      startingDayOfWeekFor(appearance.weekStart);

  /// Row height that guarantees the day-number chip zone and the marker
  /// strip never overlap, whatever the marker style and density.
  /// Row height for a grid whose marker strip is [stripHeight] tall.
  ///
  /// Takes the strip rather than computing it, because [build] needs the same
  /// number twice — once for the row and once for the rail's lane — and
  /// `_buildDayCell` runs 42 times per rebuild. Deriving it in both getters
  /// meant recomputing it per cell on the very path that dropping the rail's
  /// `LayoutBuilder` was meant to lighten.
  ///
  /// The formula itself lives on [CalendarDayCell.rowHeightFor], the one
  /// definition `CalendarAppearancePreview` shares — same rule as
  /// [CalendarDayCell.railLaneHeight] below, and for the same reason.
  static double _rowHeightFor(double stripHeight) =>
      CalendarDayCell.rowHeightFor(stripHeight);

  /// The lane the left-edge rail gets, which differs per style — see
  /// [CalendarDayCell.railLaneHeight], the one definition the settings
  /// preview shares. Passing it down also spares the rail a `LayoutBuilder`
  /// per visible cell.
  static double _railHeightFor(
    double rowHeight,
    double stripHeight,
    DayRailStyle railStyle,
  ) => CalendarDayCell.railLaneHeight(
    rowHeight: rowHeight,
    stripHeight: stripHeight,
    railStyle: railStyle,
  );

  /// Jumps to a date picked from the header title. The picker's wheels
  /// carry a day too, so this both focuses the month and selects the day —
  /// dispatching [SelectCalendarDay] so the panel below moves with it. Opens
  /// on the currently selected day.
  Future<void> _openMonthYearPicker(BuildContext context) =>
      sheetGuard.run<void>(() => _monthYearPickerBody(context));

  Future<void> _monthYearPickerBody(BuildContext context) async {
    final bloc = context.read<CalendarBloc>();
    final picked = await MonthYearPickerSheet.show(
      context,
      initialDate: state.selectedDay,
      firstDate: _firstDay,
      lastDate: _lastDay,
      accent: appearance.accentOr(Theme.of(context).colorScheme.primary),
    );
    if (picked == null) return;
    bloc.add(
      SelectCalendarDay(
        day: picked,
        focusedDay: picked,
        source: CalendarSelectionSource.navigation,
      ),
    );
  }

  void _goToToday(BuildContext context) {
    final today = DateTime.now();
    final normalized = DateTime.utc(today.year, today.month, today.day);
    context.read<CalendarBloc>().add(
      SelectCalendarDay(
        day: normalized,
        focusedDay: normalized,
        source: CalendarSelectionSource.navigation,
      ),
    );
  }

  /// Builds one day cell. [now] and [accent] are resolved once per grid
  /// build and threaded in: a month shows ~42 cells, and re-deriving either
  /// per cell allocated a `Color` and read the clock 42 times a frame.
  /// [cellStyle] rides along for the same reason — it is one `Brightness`
  /// read plus a field pick, but it is the same answer for all 42 cells.
  Widget _buildDayCell(
    DateTime day, {
    required bool isOutside,
    required DateTime now,
    required Color accent,
    required CalendarBloc bloc,
    required double railHeight,
    required CalendarCellStyle cellStyle,
  }) {
    // Both lookups are O(1): the fasting style is memoized inside the engine
    // and the day's events come from the bloc's day cache — the same
    // memoized call `eventLoader` makes for this cell.
    final key = DateTime.utc(day.year, day.month, day.day);
    // The normalized key is needed for the output memo below anyway, so the
    // fasting lookup takes it directly rather than re-deriving it (**5.4**).
    //
    // The filter's fasting layer gates it here as well as in the three
    // resolver factories: the strong display style paints the **day number**,
    // which reaches the cell down this path rather than through a provider, so
    // composing the providers out does not silence it. Skipping the lookup
    // outright rather than discarding its result also spares the probe.
    final fastingNumberColor = state.filters.showFasting
        ? FastingCalendar.cellStyleForUtcDay(key).numberColor
        : null;
    // Resolver output memo (3.3): valid for as long as `_outputGeneration`
    // says it is, so a rebuild the generation is unaffected by (a day tap, a
    // format toggle) serves this from cache instead of re-running
    // `tintResolver.resolve` for all 42 cells.
    final tint = tintOutputCache[key] ??= tintResolver.resolve(
      day,
      bloc.eventsForDay(day),
    );
    // The rail renders inside the cell, but `markerBuilder` runs first and
    // already filled this memo to build the rail's half of the marker node's
    // label, so this is a cache hit. With the rail off neither side runs at
    // all — the resolver's cost is not worth paying for a channel that paints
    // nothing.
    final railMarks = railStyle == DayRailStyle.none
        ? const <DayRailMark>[]
        : railOutputCache[key] ??= railResolver.resolve(
            day,
            bloc.eventsForDay(day),
          );
    return CalendarDayCell(
      day: day,
      isToday: isSameDay(day, now),
      isSelected: isSameDay(day, state.selectedDay),
      isOutside: isOutside,
      isWeekend: CalendarWeekend.isWeekend(day),
      todayStyle: appearance.todayStyle,
      highlightWeekends: appearance.highlightWeekends,
      accent: accent,
      tint: tint,
      cellStyle: cellStyle,
      fastingNumberColor: fastingNumberColor,
      railMarks: railMarks,
      railStyle: railStyle,
      railBasePosition: railBasePosition,
      maxRailMarks: maxRailMarks,
      railHeight: railHeight,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final calendarBloc = context.read<CalendarBloc>();
    final now = DateTime.now();
    final accent = appearance.accentOr(colorScheme.primary);
    // Once per build, not once per cell: the row and the rail's lane are two
    // views of the same marker-strip height, and `_buildDayCell` runs 42
    // times per rebuild.
    final stripHeight = CalendarDayBars.stripHeight(
      appearance.maxDayBars,
      appearance.markerStyle,
    );
    final rowHeight = _rowHeightFor(stripHeight);
    final railHeight = _railHeightFor(rowHeight, stripHeight, railStyle);
    // Paint-side, and resolved here for the same reason `accent` is: the
    // user picks it per theme, so it takes a `Brightness` read the 42 cells
    // would otherwise each repeat for one shared answer.
    final cellStyle = appearance.cellStyleFor(theme.brightness);
    // Outside-month fading belongs to the month format; a week or two-week row
    // shows every day at full strength. `table_calendar` picks `outsideBuilder`
    // purely on `day.month != focusedDay.month`, with no notion of the format,
    // so the gate lives here — over the cell *and* over its marker strip
    // below, or the day's number, chip, tint and stripe would fade while its
    // bars stayed opaque (`calendar_outside_fade_test.dart`).
    final fadesOutside = format == CalendarFormat.month;

    final calendar = TableCalendar<CalendarEvent>(
      firstDay: _firstDay,
      lastDay: _lastDay,
      focusedDay: state.focusedDay,
      selectedDayPredicate: (day) => isSameDay(state.selectedDay, day),
      calendarFormat: format,
      // The height animation belongs to `KeyboardCoupledSize` above, so the
      // package's own one is collapsed to a single frame. Not `Duration.zero`:
      // a zero-duration `AnimationController` publishes its end value
      // synchronously from inside `RenderAnimatedSize.performLayout`, which
      // then re-dirties itself mid-layout and throws.
      formatAnimationDuration: const Duration(milliseconds: 1),
      eventLoader: calendarBloc.eventsForDay,
      startingDayOfWeek: _startingDayOfWeek,
      weekendDays: CalendarWeekend.days,
      weekNumbersVisible: appearance.showWeekNumbers,
      rowHeight: rowHeight,
      daysOfWeekHeight: CalendarDaysOfWeek.height,
      locale: l10n.localeName,
      availableCalendarFormats: {
        CalendarFormat.month: l10n.calendarFormatMonth,
        CalendarFormat.twoWeeks: l10n.calendarFormatTwoWeeks,
        CalendarFormat.week: l10n.calendarFormatWeek,
      },
      headerStyle: HeaderStyle(
        formatButtonVisible: false,
        // The default chevrons claim 64dp each — a third of a phone's width
        // spent on two arrows the user can also swipe. Tightened to 40dp
        // touch targets so the month title and the Today button fit on the
        // same row without either of them shrinking.
        headerPadding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.xs,
          vertical: AppSpacing.xs,
        ),
        leftChevronMargin: EdgeInsets.zero,
        rightChevronMargin: EdgeInsets.zero,
        leftChevronPadding: AppSpacing.allSm,
        rightChevronPadding: AppSpacing.allSm,
        leftChevronIcon: Icon(
          Icons.chevron_left_rounded,
          color: colorScheme.onSurfaceVariant,
        ),
        rightChevronIcon: Icon(
          Icons.chevron_right_rounded,
          color: colorScheme.onSurfaceVariant,
        ),
      ),
      daysOfWeekStyle: CalendarDaysOfWeek.style(
        theme,
        highlightWeekends: appearance.highlightWeekends,
      ),
      calendarStyle: CalendarStyle(
        // Show leading/trailing days from adjacent months, faded so the
        // focused month still reads as the primary content (the fade itself
        // is applied by the cell/marker builders).
        outsideDaysVisible: true,
        weekNumberTextStyle: theme.textTheme.labelSmall!.copyWith(
          color: colorScheme.onSurfaceVariant.withValues(alpha: 0.7),
        ),
        // Default dot markers are replaced by markerBuilder bars below.
        markersMaxCount: 0,
      ),
      calendarBuilders: CalendarBuilders<CalendarEvent>(
        defaultBuilder: (context, day, focusedDay) => _buildDayCell(
          day,
          isOutside: false,
          now: now,
          accent: accent,
          bloc: calendarBloc,
          railHeight: railHeight,
          cellStyle: cellStyle,
        ),
        todayBuilder: (context, day, focusedDay) => _buildDayCell(
          day,
          isOutside: false,
          now: now,
          accent: accent,
          bloc: calendarBloc,
          railHeight: railHeight,
          cellStyle: cellStyle,
        ),
        selectedBuilder: (context, day, focusedDay) => _buildDayCell(
          day,
          isOutside: false,
          now: now,
          accent: accent,
          bloc: calendarBloc,
          railHeight: railHeight,
          cellStyle: cellStyle,
        ),
        outsideBuilder: (context, day, focusedDay) => _buildDayCell(
          day,
          isOutside: fadesOutside,
          now: now,
          accent: accent,
          bloc: calendarBloc,
          railHeight: railHeight,
          cellStyle: cellStyle,
        ),
        headerTitleBuilder: (context, day) {
          final title =
              (_monthYearFormatCache[l10n.localeName] ??= DateFormat.yMMMM(
                l10n.localeName,
              )).format(day);
          final ledger = NoteMoneyLedgerService.instanceOrNull;
          final monthNet = calendarBloc.monthNetFor(day);
          // Today sits to the left of the title, and the whole cluster
          // (button, title, net) centers as a block via mainAxisAlignment —
          // matching the original layout's feel rather than pinning the
          // title dead-center of the full header or the button flush right.
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AutomationId(
                identifier: SemanticsIds.calendarToday,
                child: IconButton(
                  tooltip: l10n.goToToday,
                  visualDensity: VisualDensity.compact,
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 36,
                    minHeight: 36,
                  ),
                  icon: const Icon(Icons.today_rounded, size: 20),
                  onPressed: () => _goToToday(context),
                ),
              ),
              const SizedBox(width: AppSpacing.xs),
              Flexible(
                child: AutomationId(
                  identifier: SemanticsIds.calendarMonthTitle,
                  child: Tooltip(
                    message: l10n.monthYearPickerTitle,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppSpacing.sm),
                      onTap: () => _openMonthYearPicker(context),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.xs,
                          vertical: AppSpacing.xs,
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Flexible(
                              child: Text(
                                title,
                                style: theme.textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Icon(
                              Icons.arrow_drop_down_rounded,
                              size: AppIconSizes.small,
                              color: colorScheme.onSurfaceVariant,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              if (ledger != null && monthNet != 0) ...[
                const SizedBox(width: AppSpacing.xs),
                Text(
                  'Δ ${ledger.formatNetSigned(monthNet)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontWeight: FontWeight.w600,
                    color: monthNet > 0
                        ? CalendarColors.moneyPositive
                        : CalendarColors.moneyNegative,
                  ),
                ),
              ],
            ],
          );
        },
        markerBuilder: (context, day, events) {
          // Resolver output memo (3.3) — see `_buildDayCell`'s tint lookup
          // for the identical reasoning.
          final key = DateTime.utc(day.year, day.month, day.day);
          final bars = barsOutputCache[key] ??= barsResolver.resolve(
            day,
            events,
          );
          final railLabel = railStyle == DayRailStyle.none
              ? null
              : CalendarDayRail.semanticsLabelFor(
                  marks: railOutputCache[key] ??= railResolver.resolve(
                    day,
                    events,
                  ),
                  style: railStyle,
                  maxMarks: maxRailMarks,
                  height: railHeight,
                  hasBase:
                      (tintOutputCache[key] ??= tintResolver.resolve(
                        day,
                        events,
                      )).edge !=
                      null,
                );
          if (bars.isEmpty && railLabel == null) {
            return const SizedBox.shrink();
          }
          // The cell's own answer, from the gate the builder table applies:
          // the two must agree, or a day fades by halves.
          final isOutside =
              fadesOutside &&
              (day.month != state.focusedDay.month ||
                  day.year != state.focusedDay.year);
          return Align(
            alignment: Alignment.bottomCenter,
            child: Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: CalendarDayBars(
                bars: bars,
                maxBars: appearance.maxDayBars,
                style: appearance.markerStyle,
                opacity: isOutside ? CalendarDayCell.outsideAlpha : 1.0,
                railLabel: railLabel,
                // Only a day with a hollow marker needs its ground; the
                // tint lookup is a cache hit, the cell built it first.
                ground: bars.any((bar) => bar.hollow)
                    ? CalendarDayBars.groundOn(
                        colorScheme.surface,
                        (tintOutputCache[key] ??= tintResolver.resolve(
                          day,
                          events,
                        )).wash,
                        cellStyle,
                      )
                    : null,
              ),
            ),
          );
        },
      ),
      onDaySelected: (selectedDay, focusedDay) {
        context.read<CalendarBloc>().add(
          SelectCalendarDay(
            day: selectedDay,
            focusedDay: focusedDay,
            source: CalendarSelectionSource.grid,
          ),
        );
      },
      onDayLongPressed: (selectedDay, focusedDay) =>
          onDayLongPressed(selectedDay),
      onPageChanged: (focusedDay) {
        context.read<CalendarBloc>().add(
          ChangeFocusedDay(focusedDay: focusedDay),
        );
      },
      onFormatChanged: formatLocked
          ? null
          : (next) {
              context.read<CalendarBloc>().add(
                ChangeCalendarFormat(format: next),
              );
            },
    );
    return LegacyMaterialScope(child: calendar);
  }
}

class _KeyboardInsetProbe extends StatefulWidget {
  const _KeyboardInsetProbe({required this.inset, required this.child});

  final ValueNotifier<double> inset;
  final Widget child;

  @override
  State<_KeyboardInsetProbe> createState() => _KeyboardInsetProbeState();
}

class _KeyboardInsetProbeState extends State<_KeyboardInsetProbe> {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    widget.inset.value = MediaQuery.viewInsetsOf(context).bottom;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
