import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../bloc/calendar_checks/calendar_check_detail_bloc.dart';
import '../bloc/calendar_checks/calendar_checks_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_checks.dart';
import '../constants/semantics_ids.dart';
import '../controllers/event_sheets_flow.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/calendar_check_report.dart';
import '../models/calendar_event.dart';
import '../services/alert_keep_notice.dart';
import '../services/calendar_check_report_service.dart';
import '../services/settings_service.dart';
import '../utils/calendar_check_labels.dart';
import '../utils/markdown_color_syntax.dart';
import '../utils/sheet_guard.dart';
import '../widgets/calendar_check_detail_body.dart';
import '../widgets/calendar_check_period_sheet.dart';
import '../widgets/route_subscription.dart';
import '../widgets/unified_app_bars.dart';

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
/// top and when a page above it pops — or the day would never move. A check
/// deleted while the page is open pops it.
class CalendarCheckDetailPage extends StatefulWidget {
  const CalendarCheckDetailPage({super.key, required this.id})
    : _service = null,
      _nextFrame = null,
      _sliceClock = null;

  /// Hands the page's bloc the [service] it reads through, so a suite can
  /// count what it asks; what a slice waits on ([nextFrame]) and what
  /// measures one ([sliceClock]).
  @visibleForTesting
  const CalendarCheckDetailPage.forTesting({
    super.key,
    required this.id,
    required CalendarCheckReportService service,
    Future<void> Function()? nextFrame,
    Duration Function()? sliceClock,
  }) : _service = service,
       _nextFrame = nextFrame,
       _sliceClock = sliceClock;

  /// The check shown.
  final String id;

  final CalendarCheckReportService? _service;
  final Future<void> Function()? _nextFrame;
  final Duration Function()? _sliceClock;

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
    AlertKeepNotice.instance.addListener(_heardKeep);
  }

  @override
  void dispose() {
    AlertKeepNotice.instance.removeListener(_heardKeep);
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

  /// The Checks page underneath is covered and asks nothing
  /// ([CalendarChecksBloc.askAgain]).
  void _askAgain() => context.read<CalendarChecksBloc>().askAgain();

  /// Takes this page's route away — popped when it is on top, removed from
  /// under a route above it otherwise; nothing when its pop is already
  /// running. Gone is final and emitted once, so this runs once. Called
  /// from a listener, never during a build.
  void _leave() {
    final route = _route;
    if (!mounted || route == null || !route.isActive) return;
    final navigator = Navigator.of(context);
    if (route.isCurrent) {
      navigator.pop();
    } else {
      navigator.removeRoute(route);
    }
  }

  void _heardKeep() => _keepsHeard++;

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
        kind: state.check.period,
        eventOf: _eventOf,
        onLeaveOut: (leaveOut) => _leaveOut(period, leaveOut: leaveOut),
        onOpenEvent: (event, day) => unawaited(_openEvent(event, day)),
      );
    } finally {
      if (!_bloc.isClosed) _bloc.add(const CheckDetailPeriodClosed());
      _periodSheetOpen = false;
    }
  }

  /// The period sheet's one write (N): the live check with [period]'s
  /// start left out, or — counted again — with every stored day the period
  /// holds dropped, since a stored day need not be its start once the week
  /// start has moved. The list's bloc writes it (BX); this page's bloc
  /// hears it through the store, as every other write. False when the
  /// check is gone or this build cannot read it.
  Future<bool> _leaveOut(CheckPeriodResult period, {required bool leaveOut}) {
    final check = CalendarChecks.byId(widget.id);
    if (check == null || !check.isReadable || _checks.isClosed) {
      return Future.value(false);
    }
    final excused = leaveOut
        ? {...check.excused, period.start}
        : {
            for (final day in check.excused)
              if (day.isBefore(period.start) || day.isAfter(period.end)) day,
          };
    final done = Completer<bool>();
    _checks.add(
      ChecksSaveRequested(check.copyWith(excused: excused), done: done),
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
