import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../bloc/calendar_checks/calendar_check_detail_bloc.dart';
import '../bloc/calendar_checks/calendar_checks_bloc.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/calendar_checks.dart';
import '../constants/category_kinds.dart';
import '../constants/semantics_ids.dart';
import '../controllers/alert_permission_check.dart';
import '../controllers/check_editor_flow.dart';
import '../controllers/event_sheets_flow.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_check.dart';
import '../models/calendar_check_report.dart';
import '../models/calendar_event.dart';
import '../services/alert_keep_notice.dart';
import '../services/calendar_check_report_service.dart';
import '../services/settings_service.dart';
import '../services/shell_controller.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_notice_planner.dart';
import '../utils/custom_snackbar.dart';
import '../utils/markdown_color_syntax.dart';
import '../utils/sheet_guard.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/calendar_check_detail_body.dart';
import '../widgets/calendar_check_period_sheet.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/route_subscription.dart';
import '../widgets/unified_app_bars.dart';

/// The rows of a check's ⋮, in their order. Pause and Resume are one row,
/// whose action carries the switch it asks for, so the word the menu
/// showed and the value written cannot disagree.
enum _CheckAction { pause, resume, duplicate, delete }

/// [AppTheme.menuWidth] as the floor and sized to the labels up to
/// [AppTheme.menuMaxWidth], as the calendar's ⋮.
BoxConstraints get _menuConstraints => BoxConstraints(
  minWidth: AppTheme.menuWidth,
  maxWidth: AppTheme.menuMaxWidth,
);

/// A check's own page (`docs/calendar-checks-roadmap.md` §4.9, S): one
/// check through time, read by its own [CalendarCheckDetailBloc] under the
/// list's [CalendarChecksBloc], which the route provides and which is
/// required: the day, the week start, the look and the catalogue have that
/// one owner. So the page always opens over the Checks page — a tap from
/// outside opens that page and pushes this one once its list has landed —
/// and a check the store does not hold pops it at once.
///
/// While this page covers the Checks page, that page asks nothing on a
/// resume, so this one asks the list's bloc for it — on a resume while on
/// top and when a page above it pops — or the day would never move. In a
/// column of the Mac's it covers nothing: the list beside it asks for both.
/// A check deleted while the page is open pops it.
///
/// Its bar edits, pauses, copies and deletes the check (the pages spec
/// §3.1), every write through the list's bloc (CI): this page's bloc hears
/// each one through the store, as any other.
class CalendarCheckDetailPage extends StatefulWidget {
  const CalendarCheckDetailPage({super.key, required this.id})
    : _service = null,
      _nextFrame = null,
      _sliceClock = null,
      _afterSave = null;

  /// Hands the page's bloc the [service] it reads through, so a suite can
  /// count what it asks; what a slice waits on ([nextFrame]) and what
  /// measures one ([sliceClock]); and what a save or a resume of a check
  /// that counts asks in place of the permission check ([afterSave]).
  @visibleForTesting
  const CalendarCheckDetailPage.forTesting({
    super.key,
    required this.id,
    required CalendarCheckReportService service,
    Future<void> Function()? nextFrame,
    Duration Function()? sliceClock,
    Future<bool> Function(BuildContext context)? afterSave,
  }) : _service = service,
       _nextFrame = nextFrame,
       _sliceClock = sliceClock,
       _afterSave = afterSave;

  /// The check shown.
  final String id;

  final CalendarCheckReportService? _service;
  final Future<void> Function()? _nextFrame;
  final Duration Function()? _sliceClock;
  final Future<bool> Function(BuildContext context)? _afterSave;

  @override
  State<CalendarCheckDetailPage> createState() =>
      _CalendarCheckDetailPageState();
}

class _CalendarCheckDetailPageState extends State<CalendarCheckDetailPage>
    with WidgetsBindingObserver, RouteAware {
  /// Built here, never in a build, so the route's first frame already shows
  /// the check's name; closed with the page.
  late final CalendarCheckDetailBloc _bloc;

  /// Whether a page covers this one: a resume underneath asks nothing, and
  /// [didPopNext] asks once on the way back (the report's rule).
  bool _covered = false;

  /// The route the page sits in, from [RouteSubscription]: what a gone
  /// check takes away, even under a route above it.
  ModalRoute<dynamic>? _route;

  /// The bar's labels and what they were built for: a rename is the only
  /// state that builds them again.
  ({AppLocalizations l10n, int revision, CheckLabels labels})? _labels;

  /// Whether a period's sheet is open or opening: two presses in one frame
  /// would open two.
  bool _periodSheetOpen = false;

  /// Guards the event sheets a period sheet's row opens against a double
  /// tap.
  final SheetGuard _sheetGuard = SheetGuard();

  /// What a taken save or resume of a check that counts asks:
  /// [AlertPermissionCheck.afterSave] outside a suite.
  late final Future<bool> Function(BuildContext context) _afterSave =
      widget._afterSave ?? AlertPermissionCheck.afterSave;

  /// Edit's and Duplicate's trip through the check editor, the Checks
  /// page's own sequence; its latch holds one editor between the two.
  late final CheckEditorFlow _editor = CheckEditorFlow(afterSave: _afterSave);

  /// How many Keeps this page has heard of; an event's trip compares it at
  /// its start and after each step, as on the calendar.
  int _keepsHeard = 0;

  /// The markdown palette an event's description renders in, read from the
  /// settings when an event's sheet opens: the page holds no other setting.
  MarkdownColorPalette _palette = MarkdownColorPalette.presets;

  /// The trip through an event's sheets, as the Report's: the look is the
  /// list's, which the shown state carries.
  late final EventSheetsFlow _sheets = EventSheetsFlow(
    guard: _sheetGuard,
    appearance: () => switch (_bloc.state) {
      CheckDetailShown(:final appearance) => appearance,
      _ => const CalendarAppearance(),
    },
    palette: () => _palette,
    keepsHeard: () => _keepsHeard,
  );

  /// The calendar's events by id, built once per event list.
  ({List<CalendarEvent> events, Map<String, CalendarEvent> byId})? _eventIndex;

  /// The two blocs the period sheet reads and writes through, held here: a
  /// check gone takes this page away while its sheet still draws a frame.
  late final CalendarChecksBloc _checks;
  late final CalendarBloc _calendar;

  @override
  void initState() {
    super.initState();
    _checks = context.read<CalendarChecksBloc>();
    _calendar = context.read<CalendarBloc>();
    _bloc = CalendarCheckDetailBloc(
      id: widget.id,
      checks: _checks,
      calendar: _calendar,
      service: widget._service ?? CalendarCheckReportService(),
      nextFrame: widget._nextFrame,
      sliceClock: widget._sliceClock,
    )..add(const CheckDetailOpened());
    WidgetsBinding.instance.addObserver(this);
    // The Report's rule: the Checks page is restored at launch with no
    // calendar page under it, so this may be the only page to serve a Keep.
    AlertKeepNotice.instance.addListener(_serveKeepNotice);
    if (AlertKeepNotice.instance.hasPending) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _serveKeepNotice());
    }
  }

  @override
  void dispose() {
    AlertKeepNotice.instance.removeListener(_serveKeepNotice);
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_bloc.close());
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_covered) _askAgain();
  }

  @override
  void didPushNext() => _covered = true;

  @override
  void didPopNext() {
    _covered = false;
    _askAgain();
  }

  /// For the Checks page underneath, which is covered and asks nothing
  /// ([CalendarChecksBloc.askAgain]). One beside this page is shown whenever
  /// this one is, and asks itself.
  void _askAgain() {
    if (ShellSeat.of(context) != null) return;
    context.read<CalendarChecksBloc>().askAgain();
  }

  /// Takes this page's route away — popped when it is on top, removed from
  /// under a route above it otherwise; nothing when its pop is already
  /// running, so a copy taken and its check gone meanwhile leave once.
  /// Called from a listener or after a write, never during a build.
  ///
  /// Beside the Mac's list that route is the shell's, and the page leaves its
  /// column instead: the detail is empty then, and whatever lies over the page
  /// or the window stays.
  void _leave() {
    if (!mounted) return;
    if (ShellSeat.of(context)?.seat case final seat?) {
      seat.leave();
      return;
    }
    final route = _route;
    if (route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    if (route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  /// The alarm page's Keep changed an event behind the calendar's back:
  /// counted, so an event's sheet open here learns of it, and the events
  /// reloaded while the notice still stands — else a trip through that
  /// sheet reads the stale copy and can write "remove after it rings" back.
  /// Never takes the notice, as the Report page: a calendar pushed over
  /// this page must still find it standing.
  void _serveKeepNotice() {
    if (!mounted) return;
    _keepsHeard++;
    if (!AlertKeepNotice.instance.hasPending) return;
    _calendar.add(const RefreshCalendarView());
  }

  // --- The bar ---------------------------------------------------------------

  /// Whether [state] shows a check this build can read: Edit, Pause and
  /// Duplicate are live only then, Delete whenever the page holds a check
  /// (AC). A state that only marks a read under way holds nothing.
  static bool _canChange(CheckDetailState state) =>
      state is CheckDetailShown && state.check.isReadable;

  void _edit() => unawaited(_editor.open(context, editing: widget.id));

  /// A copy the store took is listed on the Checks page, so this page
  /// leaves for it; an editor left, or a save refused — the flow says so —
  /// keeps the page.
  Future<void> _duplicate() async {
    final taken = await _editor.open(context, copying: widget.id);
    if (taken && mounted) _leave();
  }

  /// Asks for [enabled], the opposite of what the menu showed, while the
  /// live check is there and readable at the press. A taken resume of a
  /// check that counts asks for the permission as a save does (S5): a
  /// paused check's save asked nothing, so this is the first moment its
  /// notices can arm. Counts as the store holds it after the answer, as the
  /// editor's flow judges a save: the copy at the press may be behind an
  /// edit or a pull, and a check gone meanwhile asks nothing.
  Future<void> _setEnabled(bool enabled) async {
    final check = CalendarChecks.byId(widget.id);
    if (check == null || !check.isReadable || _checks.isClosed) return;
    final done = Completer<bool>();
    _checks.add(ChecksEnabledRequested(check.id, enabled, done: done));
    final written = await done.future;
    final stored = CalendarChecks.byId(widget.id);
    // On the list's today, as the planner judges it: a check that has ended
    // arms nothing once resumed (EW).
    final counts =
        stored != null &&
        switch (_checks.state) {
          ChecksShown(:final today, :final appearance) =>
            CheckNotifyingRule.counts(
              stored,
              today: today,
              weekStart: appearance.weekStart.weekday,
            ),
          _ => CheckNotifyingRule.counts(stored),
        };
    if (written && enabled && mounted && counts) {
      unawaited(_afterSave(context));
    }
    if (written || !mounted) return;
    CustomSnackbar.showError(
      context,
      AppLocalizations.of(context)!.calendarCheckSaveFailed,
    );
  }

  /// Asks first, in the editor's words. A delete the store took says
  /// nothing here: this page's bloc hears the check gone and the page
  /// leaves, as for a delete made anywhere else.
  Future<void> _delete() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.calendarCheckDeleteTitle,
      content: l10n.calendarCheckDeleteBody,
      confirmText: l10n.delete,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    if (CalendarChecks.byId(widget.id) == null || _checks.isClosed) return;
    final done = Completer<bool>();
    _checks.add(ChecksDeleteRequested(widget.id, done: done));
    final written = await done.future;
    if (written || !mounted) return;
    CustomSnackbar.showError(context, l10n.calendarCheckDeleteFailed);
  }

  void _select(_CheckAction action) {
    switch (action) {
      case _CheckAction.pause:
        unawaited(_setEnabled(false));
      case _CheckAction.resume:
        unawaited(_setEnabled(true));
      case _CheckAction.duplicate:
        unawaited(_duplicate());
      case _CheckAction.delete:
        unawaited(_delete());
    }
  }

  /// Read as the menu opens: the switch's word from [check], the one the
  /// page holds in whatever state — paused only when readable and switched
  /// off, since one this build cannot read is held off unread — and
  /// whether the list has room for a copy. A check that has ended judges
  /// nothing more and notifies nothing (EW), so its switch is held in place.
  List<PopupMenuEntry<_CheckAction>> _menuItems(
    AppLocalizations l10n,
    CalendarCheck? check,
  ) {
    final state = _bloc.state;
    final live = _canChange(state);
    final switchable = live && !(state is CheckDetailShown && state.ended);
    final paused = check != null && check.isReadable && !check.enabled;
    final canCopy = live && CalendarChecks.all.length < CheckMetrics.maxChecks;
    return [
      PopupMenuItem<_CheckAction>(
        value: paused ? _CheckAction.resume : _CheckAction.pause,
        height: AppTheme.menuItemHeight,
        enabled: switchable,
        child: FormMenuItemRow(
          identifier: SemanticsIds.checkDetailPause,
          icon: paused ? Icons.play_arrow_rounded : Icons.pause_rounded,
          label: paused ? l10n.calendarCheckResume : l10n.calendarCheckPause,
          enabled: switchable,
        ),
      ),
      PopupMenuItem<_CheckAction>(
        value: _CheckAction.duplicate,
        height: AppTheme.menuItemHeight,
        enabled: canCopy,
        child: FormMenuItemRow(
          identifier: SemanticsIds.checkDetailDuplicate,
          icon: Icons.content_copy_rounded,
          label: l10n.calendarCheckDuplicate,
          enabled: canCopy,
        ),
      ),
      PopupMenuDivider(height: AppTheme.menuDividerHeight),
      PopupMenuItem<_CheckAction>(
        value: _CheckAction.delete,
        height: AppTheme.menuItemHeight,
        child: FormMenuItemRow(
          identifier: SemanticsIds.checkDetailDelete,
          icon: Icons.delete_outline_rounded,
          label: l10n.delete,
          color: Theme.of(context).colorScheme.error,
        ),
      ),
    ];
  }

  /// Edit and ⋮, always in place: held in place, never hidden, while the
  /// state cannot take them; ⋮ is live from the first frame with a check,
  /// since Delete is.
  List<Widget> _actions(
    AppLocalizations l10n,
    CheckDetailState state,
    CalendarCheck? check,
  ) => [
    AutomationId(
      identifier: SemanticsIds.checkDetailEdit,
      child: IconButton(
        tooltip: l10n.calendarCheckEdit,
        iconSize: AppBarMetrics.glyphSize,
        icon: const Icon(Icons.edit_outlined),
        onPressed: _canChange(state) ? _edit : null,
      ),
    ),
    AutomationId(
      identifier: SemanticsIds.checkDetailMore,
      child: PopupMenuButton<_CheckAction>(
        icon: const Icon(Icons.more_vert),
        iconSize: AppBarMetrics.glyphSize,
        enabled: check != null,
        constraints: _menuConstraints,
        onOpened: () => FocusManager.instance.primaryFocus?.unfocus(),
        onSelected: _select,
        itemBuilder: (_) => _menuItems(l10n, check),
      ),
    ),
  ];

  /// A period row or a Now rule row: its sheet, over this page, while the
  /// bloc carries that period's evidence.
  Future<void> _openPeriod(CheckPeriodResult period) async {
    final state = _bloc.state;
    if (_periodSheetOpen || state is! CheckDetailShown) return;
    _periodSheetOpen = true;
    try {
      _bloc.add(CheckDetailPeriodOpened(period.start));
      await CalendarCheckPeriodSheet.show(
        context,
        states: _bloc,
        period: period,
        kind: state.kind,
        eventOf: _eventOf,
        onLeaveOut: (leaveOut) =>
            _leaveOut(period, kind: state.kind, leaveOut: leaveOut),
        onOpenEvent: (event, day) => unawaited(_openEvent(event, day)),
      );
    } finally {
      if (!_bloc.isClosed) _bloc.add(const CheckDetailPeriodClosed());
      _periodSheetOpen = false;
    }
  }

  /// The period sheet's one write (N), sent as what is wanted — never a
  /// copy of the check made at the press, which, queued behind an edit
  /// still being written, would be written last and undo it (EI). The
  /// list's bloc routes it to the store, which decides on the row as the
  /// table holds it when the write's turn comes (EK); this page's bloc
  /// hears it through the store, as every other write.
  Future<CheckLeaveOutOutcome> _leaveOut(
    CheckPeriodResult period, {
    required PeriodShape kind,
    required bool leaveOut,
  }) {
    if (_checks.isClosed) return Future.value(CheckLeaveOutOutcome.refused);
    final done = Completer<CheckLeaveOutOutcome>();
    _checks.add(
      ChecksLeaveOutRequested(
        widget.id,
        start: period.start,
        end: period.end,
        leaveOut: leaveOut,
        kind: kind,
        done: done,
      ),
    );
    return done.future;
  }

  CalendarEvent? _eventOf(String id) {
    final calendar = _calendar.state;
    if (calendar is! CalendarPageLoaded) return null;
    final events = calendar.allEvents;
    var index = _eventIndex;
    if (index == null || !identical(index.events, events)) {
      index = _eventIndex = (
        events: events,
        byId: {for (final event in events) event.id: event},
      );
    }
    return index.byId[id];
  }

  Future<void> _openEvent(CalendarEvent event, DateTime day) async {
    if (_sheetGuard.isOpen) return;
    try {
      _palette = await (await SettingsService.getInstance()).getColorPalette();
    } catch (e, st) {
      debugPrint('[CalendarCheckDetailPage] palette not read: $e\n$st');
    }
    if (!mounted) return;
    await _sheets.openDetail(context, event, day);
  }

  CheckLabels _labelsFor(AppLocalizations l10n, CheckDetailState state) {
    final revision = state is CheckDetailShown
        ? state.categoriesRevision
        : CalendarCategories.revision;
    final kept = _labels;
    if (kept != null &&
        identical(kept.l10n, l10n) &&
        kept.revision == revision) {
      return kept.labels;
    }
    final labels = CheckLabels.fromCatalogue(l10n);
    _labels = (l10n: l10n, revision: revision, labels: labels);
    return labels;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    return RouteSubscription(
      observer: this,
      onRoute: (route) => _route = route,
      child: BlocConsumer<CalendarCheckDetailBloc, CheckDetailState>(
        bloc: _bloc,
        listenWhen: (_, state) => state is CheckDetailGone,
        listener: (_, _) => _leave(),
        // Gone rebuilds nothing: the page stays as last drawn, its name in
        // the bar, while its route leaves.
        buildWhen: (_, state) => state is! CheckDetailGone,
        builder: (context, state) {
          final check = switch (state) {
            CheckDetailLoading(:final check) => check,
            CheckDetailShown(:final check) => check,
            CheckDetailGone() => null,
          };
          final labels = _labelsFor(l10n, state);
          return Scaffold(
            backgroundColor: colorScheme.pageGround,
            // The body pads itself by the larger of the keyboard and the
            // system inset, as the Report's detail pages do.
            resizeToAvoidBottomInset: false,
            appBar: SettingsAppBar(
              title: check == null ? '' : labels.displayName(check),
              identifier: SemanticsIds.checkDetailTitle,
              actions: _actions(l10n, state, check),
            ),
            body: Semantics(
              container: true,
              identifier: SemanticsIds.checkDetailBody,
              child: CalendarCheckDetailBody(
                state: state,
                labels: labels,
                bottomClearance: math.max(
                  MediaQuery.viewInsetsOf(context).bottom,
                  MediaQuery.viewPaddingOf(context).bottom,
                ),
                onOpenPeriod: _openPeriod,
                onYearStepped: (direction) =>
                    _bloc.add(CheckDetailYearStepped(direction)),
                onYearHome: () => _bloc.add(const CheckDetailYearHome()),
              ),
            ),
          );
        },
      ),
    );
  }
}
