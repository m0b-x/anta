import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/services.dart' show HapticFeedback;
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../bloc/calendar_checks/calendar_checks_bloc.dart';
import '../bloc/import_export/import_export_bloc.dart';
import '../bloc/import_export/import_export_state.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_check_metrics.dart';
import '../constants/calendar_checks.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../controllers/calendar_export_controller.dart';
import '../l10n/app_localizations.dart';
import '../services/app_navigator.dart';
import '../services/calendar_check_report_service.dart';
import '../services/calendar_check_service.dart';
import '../services/settings_service.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/calendar_check_periods.dart';
import '../utils/custom_snackbar.dart';
import '../utils/report_labels.dart';
import '../widgets/agenda_period_nav.dart';
import '../widgets/automation_id.dart';
import '../widgets/calendar_check_editor_sheet.dart';
import '../widgets/calendar_check_list_row.dart';
import '../widgets/calendar_header_menus.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/form_rows.dart';
import '../widgets/report_refold_dim.dart';
import '../widgets/route_subscription.dart';

/// The calendar's fourth view (`docs/calendar-checks-roadmap.md` Q): the
/// standing rules over categories, judged per day, week, month or year.
///
/// Its bar, the band that picks the scale and steps the timeframe, and the
/// checks grouped by period, listed by the page's own bloc
/// ([CalendarChecksBloc]). The + and the empty page's action open the check
/// editor on a new check, a check that must be edited first opens it on
/// that check, and every other row opens the check's page.
class CalendarChecksPage extends StatelessWidget {
  const CalendarChecksPage({super.key})
    : _service = null,
      _settings = null,
      _readsStore = true,
      _checks = null,
      _clock = DateTime.now,
      _nextFrame = null,
      _sliceClock = null,
      _onLabelsBuilt = null;

  /// Hands the page the [service] it lists through, so a suite can count
  /// what it asks; the [settings] it reads, `SettingsService.getInstance()`
  /// when null; the [clock] today is read from; what a fold and a streak
  /// slice wait on ([nextFrame]) and what measures a slice ([sliceClock]).
  /// [checks] is the store the bloc waits on before it lists, as the bloc
  /// takes it; null lists the facade as the suite seeded it, opening no
  /// store, and answers every write false. [onLabelsBuilt] is called each
  /// time the page builds its labels — one [CheckLabels] and one
  /// [ReportLabels] — so a suite proves they are kept per locale and
  /// catalogue revision, never built per state.
  @visibleForTesting
  const CalendarChecksPage.forTesting({
    super.key,
    required CalendarCheckReportService service,
    FutureOr<SettingsService>? settings,
    FutureOr<CalendarCheckService>? checks,
    DateTime Function() clock = DateTime.now,
    Future<void> Function()? nextFrame,
    Duration Function()? sliceClock,
    VoidCallback? onLabelsBuilt,
  }) : _service = service,
       _settings = settings,
       _readsStore = false,
       _checks = checks,
       _clock = clock,
       _nextFrame = nextFrame,
       _sliceClock = sliceClock,
       _onLabelsBuilt = onLabelsBuilt;

  final CalendarCheckReportService? _service;
  final FutureOr<SettingsService>? _settings;
  final bool _readsStore;
  final FutureOr<CalendarCheckService>? _checks;
  final DateTime Function() _clock;
  final Future<void> Function()? _nextFrame;
  final Duration Function()? _sliceClock;
  final VoidCallback? _onLabelsBuilt;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (context) {
        final calendar = context.read<CalendarBloc>();
        // Restored at launch, Checks may be the first calendar surface to
        // open, and the list and the ⋮'s export read the calendar's events:
        // the report's rule.
        if (calendar.isStale) calendar.add(const LoadCalendarEvents());
        return CalendarChecksBloc(
          service: _service ?? CalendarCheckReportService(),
          calendar: calendar,
          settings: _settings ?? SettingsService.getInstance(),
          checks: _readsStore ? CalendarCheckService.getInstance() : _checks,
          clock: _clock,
          nextFrame: _nextFrame,
          sliceClock: _sliceClock,
        )..add(const ChecksOpened());
      },
      child: _ChecksView(clock: _clock, onLabelsBuilt: _onLabelsBuilt),
    );
  }
}

/// The page's labels with what they were built for.
typedef _Labels = ({
  AppLocalizations l10n,
  int revision,
  CheckLabels checks,
  ReportLabels report,
});

class _ChecksView extends StatefulWidget {
  const _ChecksView({required this.clock, required this.onLabelsBuilt});

  /// What the band's title box is measured for before the settings land.
  final DateTime Function() clock;

  /// A suite's count of the labels built ([CalendarChecksPage.forTesting]).
  final VoidCallback? onLabelsBuilt;

  @override
  State<_ChecksView> createState() => _ChecksViewState();
}

class _ChecksViewState extends State<_ChecksView>
    with WidgetsBindingObserver, RouteAware {
  /// The ⋮ menu's `.ics` export, answered only when this page started it.
  final CalendarExportController _export = CalendarExportController();

  /// Each row's caption lines, measured from its own check's templates.
  final CalendarCheckCaptionLines _captionLines = CalendarCheckCaptionLines();

  /// Whether a page covers this one: a resume underneath asks nothing, and
  /// [didPopNext] asks once on the way back (the report's rule).
  bool _covered = false;

  /// Whether an editor this page asked for is opening or open: a second
  /// press meanwhile — two taps in one frame — opens nothing.
  bool _editing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !_covered) _askAgain();
  }

  @override
  void didPushNext() => _covered = true;

  /// A category renamed, a database switched or a week start moved under a
  /// page above this one: the ask lands it in the list.
  @override
  void didPopNext() {
    _covered = false;
    _askAgain();
  }

  /// Back in front ([CalendarChecksBloc.askAgain]).
  void _askAgain() => context.read<CalendarChecksBloc>().askAgain();

  void _blur() => FocusManager.instance.primaryFocus?.unfocus();

  /// The larger of the keyboard and the system inset, which the body pads
  /// its bottom by; read through the body's [context], so an inset that
  /// moves rebuilds the body alone.
  static double _bottomClearance(BuildContext context) => math.max(
    MediaQuery.viewInsetsOf(context).bottom,
    MediaQuery.viewPaddingOf(context).bottom,
  );

  /// The labels the band and the rows read, and what they were built for.
  _Labels? _labels;

  /// One [CheckLabels] and one [ReportLabels] per localizations in use and
  /// catalogue revision ([ChecksShown.categoriesRevision] of [list], the
  /// list drawn): a rename is the only state that builds them again.
  /// Without a list the last revision holds, or the live one at first.
  _Labels _labelsFor(AppLocalizations l10n, ChecksReady? list) {
    final revision =
        list?.categoriesRevision ??
        _labels?.revision ??
        CalendarCategories.revision;
    final kept = _labels;
    if (kept != null &&
        identical(kept.l10n, l10n) &&
        kept.revision == revision) {
      return kept;
    }
    widget.onLabelsBuilt?.call();
    return _labels = (
      l10n: l10n,
      revision: revision,
      checks: CheckLabels.fromCatalogue(l10n),
      report: ReportLabels(l10n),
    );
  }

  /// The list the body draws: a Ready, or the one a fold runs over.
  static ChecksReady? _listOf(ChecksState state) => switch (state) {
    ChecksReady() => state,
    ChecksFolding(:final previous) => previous,
    ChecksLoading() => null,
  };

  /// A fold runs over a list already drawn: the body dims after a delay.
  static bool _dimsOver(ChecksState state) =>
      state is ChecksFolding && state.previous != null;

  /// Whether the body draws [current] otherwise than [previous]: its dim,
  /// or what it reads of the list — the summaries, the timeframe, today,
  /// the week start, `empty` and the catalogue's revision. The haptics
  /// flag, `full` and `streaksPending` reach no row (RC3).
  static bool _bodyMoves(ChecksState previous, ChecksState current) {
    if (_dimsOver(previous) != _dimsOver(current)) return true;
    final before = _listOf(previous);
    final after = _listOf(current);
    if (identical(before, after)) return false;
    if (before == null || after == null) return true;
    return !listEquals(before.summaries, after.summaries) ||
        before.timeframe != after.timeframe ||
        before.today != after.today ||
        before.appearance.weekStart != after.appearance.weekStart ||
        before.empty != after.empty ||
        before.categoriesRevision != after.categoriesRevision;
  }

  /// Calendar settings can delete a category, which reassigns its events in
  /// SQL and refreshes the service's cache before its route pops, so the
  /// trip ends in a re-emit of that cache — as the report does.
  Future<void> _openSettings() async {
    final calendar = context.read<CalendarBloc>();
    await AppNavigator.toCalendarSettings(context);
    if (!mounted) return;
    calendar.add(const RefreshCalendarView(refreshLedger: true));
  }

  /// One export at a time: share_plus answers a pending share as
  /// unavailable when a second starts.
  void _exportEvents() {
    if (_export.isPending) return;
    final state = context.read<CalendarBloc>().state;
    if (state is! CalendarPageLoaded) return;
    _export.start(context, state.allEvents);
  }

  void _switchPage(CalendarViewPage page) {
    switch (page) {
      case CalendarViewPage.calendar:
        unawaited(AppNavigator.switchToCalendar(context));
      case CalendarViewPage.overview:
        unawaited(AppNavigator.switchToCalendarOverview(context));
      case CalendarViewPage.report:
        unawaited(AppNavigator.switchToCalendarReport(context));
      case CalendarViewPage.checks:
        break;
    }
  }

  /// The band's title as the scale menu, centred under the title (the
  /// pages spec's default B). Always the title's callback, so the band has
  /// its final shape from the first frame; it opens nothing while loading.
  Future<void> _openScaleMenu(BuildContext anchor) async {
    final bloc = context.read<CalendarChecksBloc>();
    final state = bloc.state;
    if (state is! ChecksShown) return;
    final l10n = AppLocalizations.of(context)!;
    _blur();
    final scale = await showFormMenu<CheckScale>(
      anchor,
      items: [
        FormMenuItem(
          value: CheckScale.week,
          label: l10n.calendarFormatWeek,
          icon: Icons.view_week_rounded,
          identifier: SemanticsIds.checksScaleWeek,
        ),
        FormMenuItem(
          value: CheckScale.month,
          label: l10n.dayListModeMonth,
          icon: Icons.calendar_view_month_rounded,
          identifier: SemanticsIds.checksScaleMonth,
        ),
        FormMenuItem(
          value: CheckScale.year,
          label: l10n.dayListModeYear,
          icon: Icons.calendar_today_rounded,
          identifier: SemanticsIds.checksScaleYear,
        ),
      ],
      selected: state.scale,
      menuWidth: FormMetrics.menuWidth,
      alignment: FormMenuAlignment.center,
    );
    if (scale == null || !mounted) return;
    // Every pick is sent: the bloc refuses one of the scale it is on when
    // it reaches the pick, after the picks queued before it, where the
    // state on screen may still show a scale a queued pick is leaving.
    final current = bloc.state;
    if (current is ChecksShown && current.scale != scale) _click();
    bloc.add(ChecksScalePicked(scale));
  }

  /// Opens the check editor on a new check, or on the live check with
  /// [editing] — read at the press, so one gone or no longer readable
  /// meanwhile opens nothing — and hands what it returns to the bloc. A
  /// write the store took says nothing, since the list shows it; one it
  /// refused says so once.
  ///
  /// The list is asked again once the editor has closed, on every path: a
  /// sheet never reaches [didPopNext], and a pattern its previews forgave
  /// or spent moves no store. After a write the ask comes once it has
  /// answered, behind the relist the store queued, so it finds the list
  /// that relist made and emits nothing.
  Future<void> _openEditor({String? editing}) async {
    if (_editing) return;
    final bloc = context.read<CalendarChecksBloc>();
    final state = bloc.state;
    final calendar = context.read<CalendarBloc>().state;
    if (state is! ChecksShown || calendar is! CalendarPageLoaded) return;
    final initial = editing == null ? null : CalendarChecks.byId(editing);
    if (editing != null && (initial == null || !initial.isReadable)) return;
    _editing = true;
    final CalendarCheckEditorResult? result;
    try {
      _blur();
      result = await CalendarCheckEditorSheet.show(
        context,
        initial: initial,
        input: CalendarChecksBloc.inputOf(
          calendar,
          today: state.today,
          weekStart: state.appearance.weekStart,
        ),
        appearance: state.appearance,
      );
    } finally {
      _editing = false;
    }
    if (result == null || !mounted) {
      bloc.askAgain();
      return;
    }
    final l10n = AppLocalizations.of(context)!;
    final done = Completer<bool>();
    final String refused;
    switch (result) {
      case CalendarCheckEditorSaved(:final check):
        bloc.add(ChecksSaveRequested(check, done: done));
        refused = l10n.calendarCheckSaveFailed;
      case CalendarCheckEditorDeleted(:final id):
        bloc.add(ChecksDeleteRequested(id, done: done));
        refused = l10n.calendarCheckDeleteFailed;
    }
    final written = await done.future;
    bloc.askAgain();
    if (written || !mounted) return;
    CustomSnackbar.showError(context, refused);
  }

  /// ◄ ([direction] -1) or ► (1), clicking only when the bloc's state, read
  /// at the press, takes the step: the press is acknowledged; the bloc may
  /// still refuse it.
  void _step(int direction) {
    final bloc = context.read<CalendarChecksBloc>();
    final state = bloc.state;
    if (state is! ChecksShown || state.empty) return;
    if (!(direction < 0 ? state.canStepBack : state.canStepForward)) return;
    _click();
    bloc.add(ChecksStepped(direction));
  }

  /// The Today slot, clicking only when it returns from elsewhere.
  void _goHome() {
    final bloc = context.read<CalendarChecksBloc>();
    final state = bloc.state;
    if (state is! ChecksShown || state.empty || state.isHome) return;
    _click();
    bloc.add(const ChecksHomePressed());
  }

  /// The overview's click (◄ ►, Today and a scale pick), behind the haptics
  /// setting. Best effort, judged from the state read at the press: the
  /// press is acknowledged; the bloc may still refuse it.
  void _click() {
    final state = context.read<CalendarChecksBloc>().state;
    if (state is ChecksShown && state.hapticFeedback) {
      HapticFeedback.selectionClick();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final hasEvents = context.select<CalendarBloc, bool>(
      (bloc) => switch (bloc.state) {
        CalendarPageLoaded(:final allEvents) => allEvents.isNotEmpty,
        _ => false,
      },
    );
    // No builder above the bar: a state rebuilds the band, and the body
    // only when the list it draws or its dim moves.
    return RouteSubscription(
      observer: this,
      child: BlocListener<ImportExportBloc, ImportExportState>(
        listener: _export.onState,
        child: Scaffold(
          backgroundColor: colorScheme.pageGround,
          // The body pads itself by the larger of the keyboard and the
          // system inset, so it must see the keyboard's.
          resizeToAvoidBottomInset: false,
          appBar: _buildBar(l10n, colorScheme, hasEvents),
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              BlocBuilder<CalendarChecksBloc, ChecksState>(
                builder: (context, state) => _buildBand(l10n, state),
              ),
              Expanded(
                child: BlocBuilder<CalendarChecksBloc, ChecksState>(
                  buildWhen: _bodyMoves,
                  builder: (context, state) {
                    final list = _listOf(state);
                    return ReportRefoldDim(
                      folding: _dimsOver(state),
                      child: list == null
                          ? _buildBody(context, const [])
                          : list.empty
                          ? _buildEmpty(context, l10n)
                          : _buildList(_labelsFor(l10n, list).checks, list),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildBar(
    AppLocalizations l10n,
    ColorScheme colorScheme,
    bool hasEvents,
  ) {
    return AppBar(
      titleSpacing: CalendarViewMenu.titleSpacing,
      excludeHeaderSemantics: true,
      title: CalendarViewMenu(
        page: CalendarViewPage.checks,
        onPageSelected: _switchPage,
      ),
      toolbarHeight: AppBarMetrics.toolbarHeight,
      iconTheme: IconThemeData(
        size: AppBarMetrics.glyphSize,
        color: colorScheme.onSurface,
      ),
      actionsIconTheme: IconThemeData(
        size: AppBarMetrics.glyphSize,
        color: colorScheme.onSurface,
      ),
      backgroundColor: colorScheme.pageGround,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      actions: [
        // The one part of the bar a state moves: null while loading, when
        // the + stays where it lives, disabled in place.
        BlocSelector<CalendarChecksBloc, ChecksState, bool?>(
          selector: (state) => state is ChecksShown ? state.full : null,
          builder: (context, full) => AutomationId(
            identifier: SemanticsIds.checksAdd,
            child: IconButton(
              tooltip: full == true
                  ? l10n.calendarCheckAddFull(CheckMetrics.maxChecks)
                  : l10n.calendarCheckAdd,
              iconSize: AppBarMetrics.glyphSize,
              icon: const Icon(Icons.add_rounded),
              onPressed: full == false ? _openEditor : null,
            ),
          ),
        ),
        CalendarOverflowMenu(
          identifier: SemanticsIds.checksMore,
          onAlerts: () => AppNavigator.toAlertsFromCalendar(context),
          onCategories: () => AppNavigator.toCalendarCategories(context),
          onExport: hasEvents ? _exportEvents : null,
          onGuide: () => AppNavigator.toCalendarGuide(context),
          onSettings: _openSettings,
        ),
      ],
    );
  }

  Widget _buildBand(AppLocalizations l10n, ChecksState state) {
    final labels = _labelsFor(l10n, _listOf(state));
    final shown = state is ChecksShown ? state : null;
    final timeframe = switch (state) {
      ChecksShown(:final timeframe) => timeframe,
      ChecksLoading(:final timeframe) => timeframe,
    };
    // While loading the bloc ignores every pick; with no check at all the
    // steps have nothing to show (§2.7).
    final steps = shown != null && !shown.empty;
    return _ChecksBand(
      timeframe: timeframe,
      year: (timeframe?.start ?? widget.clock()).year,
      home: shown == null
          ? null
          : CheckTimeframe.holding(
              shown.scale,
              shown.today,
              weekStart: shown.appearance.weekStart.weekday,
            ),
      labels: labels.report,
      countLine: state is ChecksReady && !state.empty
          ? labels.checks.countLineOf(state.summaries)
          : null,
      reading: state is ChecksFolding,
      onTitleTap: _openScaleMenu,
      onPrevious: steps && shown.canStepBack ? () => _step(-1) : null,
      onNext: steps && shown.canStepForward ? () => _step(1) : null,
      onToday: steps && !shown.isHome ? _goHome : null,
    );
  }

  /// The groups of [ready] (§2.3): per group a level-2 heading over its
  /// section label, then its rows as one keyed sliver.
  Widget _buildList(CheckLabels labels, ChecksReady ready) {
    final weekStart = ready.appearance.weekStart.weekday;
    return LayoutBuilder(
      builder: (context, constraints) {
        final groupWidth = constraints.maxWidth - 2 * RowMetrics.groupInset;
        return _buildBody(context, [
          for (final group in ready.groups) ...[
            SliverToBoxAdapter(
              child: _GroupHeading(
                text: switch (group.period) {
                  final period? => labels.periodGroup(period),
                  null => labels.pausedGroup,
                },
              ),
            ),
            _buildGroup(
              context,
              labels,
              ready,
              group,
              weekStart: weekStart,
              groupWidth: groupWidth,
            ),
          ],
        ]);
      },
    );
  }

  Widget _buildGroup(
    BuildContext context,
    CheckLabels labels,
    ChecksReady ready,
    ChecksGroup group, {
    required int weekStart,
    required double groupWidth,
  }) {
    final summaries = group.summaries;
    return SliverList.builder(
      key: ValueKey<Object>(group.period ?? 'paused'),
      itemCount: summaries.length,
      itemBuilder: (context, index) {
        final summary = summaries[index];
        return FormRowShell(
          key: ValueKey(summary.check.id),
          first: index == 0,
          last: index == summaries.length - 1,
          child: CalendarCheckListRow(
            summary: summary,
            timeframe: ready.timeframe,
            today: ready.today,
            weekStart: weekStart,
            labels: labels,
            captionLines: _captionLines.linesFor(
              context,
              summary: summary,
              timeframe: ready.timeframe,
              today: ready.today,
              labels: labels,
              groupWidth: groupWidth,
            ),
            // A check that cannot be judged until it is edited opens the
            // editor on it (AP); an unreadable one opens its page (AC).
            onOpen: CalendarCheckListRow.editsOnOpen(summary)
                ? () => _openEditor(editing: summary.check.id)
                : () => AppNavigator.toCalendarCheck(
                    context,
                    bloc: context.read<CalendarChecksBloc>(),
                    id: summary.check.id,
                  ),
            opensEditor: CalendarCheckListRow.editsOnOpen(summary),
          ),
        );
      },
    );
  }

  /// No check at all (`docs/calendar-checks-specs/pages.md` §2.7): what a
  /// check is, and the action that makes one.
  Widget _buildEmpty(BuildContext context, AppLocalizations l10n) {
    return _buildBody(context, [
      SliverList.list(
        children: [
          Semantics(
            identifier: SemanticsIds.checksEmpty,
            child: FormCaption(
              text: l10n.calendarCheckEmpty,
              padding: FormMetrics.groupCaptionPadding,
            ),
          ),
          const SizedBox(height: RowMetrics.groupGap),
          FormRowGroup(
            trailingGap: false,
            children: [
              FormActionRow(
                glyph: Icons.add_rounded,
                label: l10n.calendarCheckAdd,
                identifier: SemanticsIds.checksEmptyAdd,
                onTap: _openEditor,
              ),
            ],
          ),
        ],
      ),
    ]);
  }

  /// The body's scroll (§2.3): its id, the group inset, and the bottom
  /// clearance.
  Widget _buildBody(BuildContext context, List<Widget> slivers) {
    return Semantics(
      container: true,
      identifier: SemanticsIds.checksBody,
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: EdgeInsets.only(
              left: RowMetrics.groupInset,
              right: RowMetrics.groupInset,
              top: FormMetrics.bodyTop,
              bottom: FormMetrics.bodyBottom + _bottomClearance(context),
            ),
            sliver: SliverMainAxisGroup(slivers: slivers),
          ),
        ],
      ),
    );
  }
}

/// A group's section label as a level-2 heading (default K): TalkBack's
/// heading navigation walks the groups, and the label is spoken as written
/// rather than in its capitals.
class _GroupHeading extends StatelessWidget {
  const _GroupHeading({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    header: true,
    headingLevel: 2,
    label: text,
    child: ExcludeSemantics(child: FormSectionLabel(text: text)),
  );
}

/// The Checks page's band (§2.2): one [AgendaPeriodNav] whose title is the
/// scale menu and whose count line is the page's summary, `ReportBand`'s
/// shape. A null callback disables its control where it stands.
class _ChecksBand extends StatefulWidget {
  const _ChecksBand({
    required this.timeframe,
    required this.year,
    required this.home,
    required this.labels,
    required this.countLine,
    required this.reading,
    required this.onTitleTap,
    required this.onPrevious,
    required this.onNext,
    required this.onToday,
  });

  /// The timeframe titled; null until the settings have loaded.
  final CheckTimeframe? timeframe;

  /// The year the title's box is measured in: the timeframe's, or the
  /// clock's while there is none.
  final int year;

  /// The running timeframe, which the Today slot returns to and names.
  final CheckTimeframe? home;

  /// The page's kept labels, which title the timeframes.
  final ReportLabels labels;

  /// Null while nothing is known: the line is a no-break space, so the band
  /// keeps its height.
  final String? countLine;

  /// The bloc is reading a list (Folding): once that has lasted
  /// [CheckMetrics.readingCueDelay], the count line says so (BF).
  final bool reading;

  final ValueChanged<BuildContext>? onTitleTap;
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;
  final VoidCallback? onToday;

  @override
  State<_ChecksBand> createState() => _ChecksBandState();
}

class _ChecksBandState extends State<_ChecksBand> {
  /// A blank count line's text: a word's height at every scale, where an
  /// empty string's fell a pixel short at 1.3 (the report's band).
  static const String _blank = ' ';

  String? _templatesKey;
  List<String> _templates = const [];

  /// Armed when a read begins and cancelled when it ends, as the refold's
  /// dim is: a step during a read keeps the wait, since the page has been
  /// reading all along.
  Timer? _cueTimer;
  bool _cue = false;

  /// The count line is a live region from the moment the cue shows until
  /// the next read begins, so a screen reader hears "Reading…" and then
  /// the tally that answers it; a read that ends inside the delay never
  /// sets it, and an ordinary step stays silent (BM). Dropped in the frame
  /// a read begins: the line goes blank there, and a node that is no longer
  /// live announces nothing.
  bool _live = false;

  @override
  void initState() {
    super.initState();
    if (widget.reading) _armCue();
  }

  @override
  void didUpdateWidget(_ChecksBand oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.reading && !oldWidget.reading) {
      _live = false;
      _armCue();
    } else if (!widget.reading) {
      _cueTimer?.cancel();
      _cueTimer = null;
      _cue = false;
    }
  }

  void _armCue() {
    _cueTimer?.cancel();
    _cueTimer = Timer(CheckMetrics.readingCueDelay, () {
      if (mounted) setState(() => _cue = _live = true);
    });
  }

  @override
  void dispose() {
    _cueTimer?.cancel();
    super.dispose();
  }

  /// Every title the band may show — the year, the twelve month names, and
  /// for every month a week inside it and one across its end, days of two
  /// digits — so a step or a scale change never moves the body. Built once
  /// per locale and year.
  List<String> _titleTemplates(ReportLabels labels, int year) {
    final locale = labels.l10n.localeName;
    final key = '$locale $year';
    if (key == _templatesKey) return _templates;
    _templatesKey = key;
    final month = DateFormat.yMMMM(locale);
    return _templates = List.unmodifiable([
      DateFormat.y(locale).format(DateTime.utc(year)),
      for (var m = DateTime.january; m <= DateTime.december; m++) ...[
        month.format(DateTime.utc(year, m)),
        labels.weekSpan(DateTime.utc(year, m, 10), DateTime.utc(year, m, 28)),
        labels.weekSpan(
          DateTime.utc(year, m, 28),
          DateTime.utc(year, m + 1, 28),
        ),
      ],
    ]);
  }

  /// How the band titles [timeframe]: a week by its span ("Nov 30 – Dec
  /// 6"), a month and a year as the calendar names them.
  static String _titleOf(ReportLabels labels, CheckTimeframe timeframe) {
    final locale = labels.l10n.localeName;
    return switch (timeframe.scale) {
      CheckScale.week => labels.weekSpan(timeframe.start, timeframe.end),
      CheckScale.month => DateFormat.yMMMM(locale).format(timeframe.start),
      CheckScale.year => DateFormat.y(locale).format(timeframe.start),
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labels = widget.labels;
    final timeframe = widget.timeframe;
    final home = widget.home;
    return AgendaPeriodNav(
      title: timeframe == null ? '' : _titleOf(labels, timeframe),
      titleTemplates: _titleTemplates(labels, widget.year),
      // Never null: a null subtitle drops the count's line, and the band
      // would grow under the finger when the first list lands. The words
      // of a long read take the tally's line, short enough to draw unshrunk
      // at 2.0 (BM).
      subtitle: _cue ? l10n.calendarCheckReading : widget.countLine ?? _blank,
      subtitleLive: _live,
      previousTooltip: l10n.overviewPeriodPrevious,
      nextTooltip: l10n.overviewPeriodNext,
      todayTooltip: home == null
          ? l10n.today
          : l10n.overviewPeriodHome(_titleOf(labels, home)),
      titleTooltip: l10n.calendarCheckScaleTooltip,
      previousIdentifier: SemanticsIds.checksNavPrevious,
      nextIdentifier: SemanticsIds.checksNavNext,
      todayIdentifier: SemanticsIds.checksNavToday,
      titleIdentifier: SemanticsIds.checksNavTitle,
      onTitleTap: widget.onTitleTap,
      onPrevious: widget.onPrevious,
      onNext: widget.onNext,
      onToday: widget.onToday,
    );
  }
}
