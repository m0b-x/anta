import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../constants/calendar_bounds.dart';
import '../../constants/calendar_links.dart';
import '../../constants/category_profiles.dart';
import '../../database/database_lifecycle.dart';
import '../../models/agenda_day_list.dart';
import '../../models/calendar_appearance.dart';
import '../../models/calendar_event.dart';
import '../../models/calendar_report.dart';
import '../../models/calendar_view_page.dart';
import '../../models/date_range.dart';
import '../../models/overview_period.dart';
import '../../models/overview_view.dart';
import '../../models/report_breakdown.dart';
import '../../models/report_cards.dart';
import '../../models/report_filter_group.dart';
import '../../models/report_look.dart';
import '../../models/report_period_choice.dart';
import '../../services/calendar_report_service.dart';
import '../../services/note_money_ledger_service.dart';
import '../../services/overview_view_service.dart';
import '../../services/settings_service.dart';
import '../../utils/category_allowlist.dart';
import '../../utils/event_agenda.dart';
import '../../utils/markdown_color_syntax.dart';
import '../calendar/calendar_bloc.dart';
import 'calendar_report_event.dart';
import 'calendar_report_state.dart';

export 'calendar_report_event.dart';
export 'calendar_report_state.dart';

/// The report page's bloc (U): routes the page's picks, listens to the
/// app-wide [CalendarBloc], and folds through its own
/// [CalendarReportService] — owned for the page's life (D30), so the memo
/// dies with the page.
///
/// Folds run in handlers only, never in a build. Events are handled one at a
/// time: a fold yields a frame before it runs (§4.7), and a step pressed in
/// that frame must start from the period the fold settled on.
class CalendarReportBloc extends Bloc<ReportEvent, ReportState> {
  /// [settings] may still be resolving — the page hands over
  /// `SettingsService.getInstance()` unawaited, as DI hands `CalendarBloc`
  /// its service, so `BlocProvider.create` stays synchronous. [clock] is
  /// what today is read from; tests pin it. [nextFrame] is what a fold
  /// waits on before it runs — the end of the next frame; a bloc suite with
  /// no binding passes one that completes at once. [views] is where a
  /// compared saved view is looked up, handed over unawaited like
  /// [settings]; null is a calendar with no saved views, so a view compare
  /// falls back to the previous period. After a database switch the bloc
  /// asks `OverviewViewService.getInstance()` for the new database's.
  CalendarReportBloc({
    required CalendarReportService service,
    required CalendarBloc calendar,
    required FutureOr<SettingsService> settings,
    FutureOr<OverviewViewService>? views,
    DateTime Function()? clock,
    Future<void> Function()? nextFrame,
  }) : _service = service,
       _calendarBloc = calendar,
       _settingsSeed = settings,
       _viewsSeed = views,
       _clock = clock ?? DateTime.now,
       _nextFrame = nextFrame ?? _endOfFrame,
       _linkedDate = LinkedDateFollower(
         CalendarViewPage.report,
         clock: clock ?? DateTime.now,
       ),
       super(const ReportLoading()) {
    // Listened to at once: a seed that fails before the first pick would
    // otherwise surface as an uncaught error.
    unawaited(_viewsReady);
    on<ReportEvent>(_onEvent, transformer: _oneAtATime);
    _calendarSubscription = calendar.stream.listen((state) {
      if (state is CalendarPageLoaded) add(ReportCalendarChanged(state));
    });
  }

  final CalendarReportService _service;
  final CalendarBloc _calendarBloc;
  final FutureOr<SettingsService> _settingsSeed;
  final FutureOr<OverviewViewService>? _viewsSeed;
  final DateTime Function() _clock;
  final Future<void> Function() _nextFrame;
  late final StreamSubscription<CalendarPageState> _calendarSubscription;

  /// The report's side of a linked period
  /// (`docs/calendar-linked-views-roadmap.md` §4.3), told here rather than
  /// by the page: only the bloc knows whether a period it shows is a step,
  /// a pick, Today, a look, midnight or an adoption. Built with the bloc, so
  /// it records the links' epoch the page opened under.
  final LinkedDateFollower _linkedDate;

  static Future<void> _endOfFrame() => SchedulerBinding.instance.endOfFrame;

  SettingsService? _settings;
  bool _settingsLoaded = false;
  CalendarPageLoaded? _calendar;
  late DateTime _today = _dayOf(_clock());
  OverviewPeriod? _period;
  OverviewPeriod? _home;

  /// A date adopted before the calendar had loaded, with the period it was
  /// placed on: placed again once the years are known ([_placeUnplaced]).
  ({DateTime day, OverviewPeriod period})? _unplaced;
  Set<String> _categoryIds = const {};

  /// The filter group the links put the report in, with its owner's stored
  /// filter as last read or written; null while no filter link joins it,
  /// and the report counts by its own list. In a group the list is derived
  /// from the owner's hidden set ([_deriveCategories]).
  ReportFilterGroup? _filterGroup;

  /// A list shown in a filter group that the owner's filter does not hold
  /// yet — a pick's or a look's, until the write lands, which it cannot
  /// before any category is known (a digest's tap as the process's first
  /// calendar surface). No derive replaces it meanwhile ([_payOwed]).
  Set<String>? _owed;
  ReportCards _cards = ReportCards.defaults;
  CalendarAppearance _appearance = const CalendarAppearance();
  MarkdownColorPalette _palette = MarkdownColorPalette.presets;
  bool _hapticFeedback = false;
  String _currencySymbol = '';
  bool _currencySuffix = false;

  /// The Compare with choice, for this visit only (decision H): it starts at
  /// the previous period and no setting stores it.
  ReportCompare _compare = ReportCompare.previous;
  OverviewView? _compareView;

  /// The saved views, once [_viewsReady] has resolved; null before, without
  /// a seed, or when it failed.
  OverviewViewService? _views;
  late Future<void> _viewsReady = _resolveViews(_viewsSeed, _viewsGeneration);

  /// The database generation [_viewsReady] was asked under: a switch since
  /// closed the database its service reads, so the next view pick or resume
  /// asks for the new one's.
  int _viewsGeneration = DatabaseLifecycle.generation;

  List<OverviewView> get _savedViews => _views?.views ?? const [];

  /// The years of the last events and allowlist they were computed for —
  /// a scan of every event, so it is redone only when either moves.
  AgendaYearBounds _years = (first: 0, last: 0);
  List<CalendarEvent>? _yearsEvents;
  Set<String>? _yearsCategories;
  int? _yearsToday;

  /// What the last fold read and what it gave: a calendar state that moves
  /// none of it changes nothing.
  _FoldKey? _lastKey;
  CalendarReport? _lastReport;

  /// The last Ready emitted: what a refold dims over, and what a fold that
  /// throws falls back to.
  ReportReady? _lastReady;

  /// The service, for the page's test seam that proves no fold runs in a
  /// build.
  @visibleForTesting
  CalendarReportService get service => _service;

  /// The numbers of the report on screen under [scope] per [unit] period —
  /// a query, as `CalendarBloc.eventsForDay` is, so a detail page reads the
  /// report it was opened over and the page's state never sees a detail. A
  /// fold that throws leaves the last good report on screen, and this
  /// answers from it. Null before the first fold, and when the breakdown
  /// itself throws. A [unit] the span does not offer, or none, reads the
  /// chart's own (D5).
  ReportBreakdown? breakdown({
    required ReportScope scope,
    ReportTrendUnit? unit,
  }) {
    final report = _lastReport;
    if (report == null) return null;
    try {
      return _service.breakdown(report, scope: scope, unit: unit);
    } catch (e, st) {
      debugPrint('[CalendarReportBloc] breakdown failed: $e\n$st');
      return null;
    }
  }

  /// What a page over this bloc asks when it is back in front — the app
  /// resumed while it is the top route, or a route above it popped: a new
  /// day moves the periods holding today and asks the rest too; otherwise
  /// the report asks again for what changes with no calendar event (D32).
  /// One function for the report page and its detail pages, since a detail
  /// covers the report and the report underneath then asks nothing.
  ///
  /// [revealed] is the report page's own: it is in front again and adopts a
  /// date moved on a linked page, once the ask has read the links. A detail
  /// page never passes it — it reads the report it was opened over.
  void askAgain({bool revealed = false}) {
    // A page's resume or pop can land after the report's route closed it.
    if (isClosed) return;
    final today = _dayOf(_clock());
    final shown = state;
    if (shown is ReportShown && shown.today != today) {
      add(ReportDayChanged(today));
    } else {
      add(const ReportResumed());
    }
    if (revealed) add(const ReportRevealed());
  }

  static Stream<ReportEvent> _oneAtATime(
    Stream<ReportEvent> events,
    Stream<ReportEvent> Function(ReportEvent) mapper,
  ) => events.asyncExpand(mapper);

  static DateTime _dayOf(DateTime time) => EventAgenda.dateOnly(time);

  Future<void> _onEvent(ReportEvent event, Emitter<ReportState> emit) async {
    switch (event) {
      case ReportOpened(:final look):
        await _open(look, emit);
      case ReportCalendarChanged(:final calendar):
        final newest = _calendarBloc.state;
        _calendar = newest is CalendarPageLoaded ? newest : calendar;
        _placeUnplaced();
        await _fold(emit);
      case ReportPeriodPicked(:final period):
        final picked = _clamped(period);
        final kept = _keptOf(picked);
        _period = _home = picked;
        final landed = await _fold(emit);
        _showMoved(picked);
        if (landed) {
          await _persist((s) => s.setCalendarReportPeriod(kept, today: _today));
        }
      case ReportStepped(:final direction):
        await _step(direction, emit);
      case ReportHomePressed():
        if (_home == null || _period == _home) return;
        // The group goes home (D22), and this page's home is an arrival: a
        // home that is a unit not holding today, told as a step, would move
        // the group's date into it.
        _linkedDate.wentHome();
        _period = _home;
        _showLinked(arrival: true);
        await _fold(emit);
      case ReportCategoriesPicked(:final categoryIds):
        _categoryIds = categoryIds;
        _oweToGroup(categoryIds);
        if (await _fold(emit)) {
          await _persist((s) => s.setCalendarReportCategories(categoryIds));
        }
      case ReportLookArrived(:final look):
        // A look with no list leaves the one shown: the stored one, or in a
        // filter group the derived one.
        final looksAt = look.categoryIds;
        final categoryIds = looksAt == null
            ? _categoryIds
            : CategoryAllowlist.forReport(looksAt);
        final categoriesChanged = !setEquals(categoryIds, _categoryIds);
        final period = look.period;
        // The look's list first: the years an adoption is clamped to are
        // counted under it. In a filter group it is a pick (D30).
        _categoryIds = categoryIds;
        if (looksAt != null) _oweToGroup(categoryIds);
        // An arrival first, so the follower knows the unit the page then
        // stands on; a look's period, which wins over it, is a move (D25)
        // from there — otherwise a look onto the unit the page last told
        // would pass for no change and leave the group's date elsewhere.
        _arrive();
        final looked = period == null ? null : _clamped(_reportable(period));
        if (looked != null) _period = _home = looked;
        final placed = _period;
        final landed = await _fold(emit);
        if (looked != null) _showMoved(looked);
        // A fold that put the old period back has shown neither the look nor
        // an adoption made before it: the next reveal owes the adoption.
        if (!landed && _period != placed) _linkedDate.arrivalFailed();
        if (landed && categoriesChanged) {
          await _persist((s) => s.setCalendarReportCategories(categoryIds));
        }
      case ReportComparePicked(:final compare, :final view):
        // Only a view is looked up in the service: one still resolving, or
        // never, must not hold the other choices or the events behind them.
        if (compare == ReportCompare.view) {
          _followDatabaseSwitch();
          await _viewsReady;
        }
        _compare = compare;
        _compareView = view;
        await _fold(emit);
      case ReportDayChanged(:final today):
        _moveTo(_dayOf(today));
        await _reread();
        await _fold(emit);
      case ReportResumed():
        await _resume(emit);
      case ReportRevealed():
        // Before the calendar has loaded nothing is asked, as on Checks: the
        // adoption is still there for the next reveal.
        if (!_settingsLoaded || _calendar == null) return;
        final before = _period;
        _arrive();
        final arrived = _period;
        if (arrived == before) return;
        if (!await _fold(emit) && _period != arrived) {
          _linkedDate.arrivalFailed();
        }
    }
  }

  /// Arrives on the shared date and does what it answers: the unit holding
  /// a date moved elsewhere, home when the group went home, else nothing;
  /// then tells the follower what the page shows, as an arrival.
  void _arrive() {
    switch (_linkedDate.arrive()) {
      case LinkedDateAdopt(:final day):
        final period = _period = _periodHolding(day);
        _unplaced = _calendar == null ? (day: day, period: period) : null;
      case LinkedDateGoHome():
        _period = _home;
        _unplaced = null;
      case LinkedDateStay():
        break;
    }
    _showLinked(arrival: true);
  }

  /// Places again, now that the events' years are known, a date adopted
  /// before the calendar had loaded: clamped then to [CalendarBounds] alone,
  /// its unit may lie where no chevron reaches (D24). Only while the page
  /// still shows what that adoption placed, and as an arrival, like the
  /// adoption itself.
  void _placeUnplaced() {
    final unplaced = _unplaced;
    _unplaced = null;
    if (unplaced == null || _period != unplaced.period) return;
    _period = _periodHolding(unplaced.day);
    _showLinked(arrival: true);
  }

  /// Tells the follower that the page shows [moved], the period the user
  /// moved it to, once its fold has run: a fold that put the old period back
  /// has told nothing, so the group never follows a period this page does
  /// not show; one that has not folded yet — no calendar loaded — still
  /// tells.
  void _showMoved(OverviewPeriod moved) {
    if (_period == moved) _showLinked();
  }

  /// The period that shows [date] adopted from a linked page, as a step
  /// would land: the kind of the period shown when it is a unit, else of the
  /// home, else the month, holding the date clamped to what the chevrons
  /// reach once the calendar has loaded ([OverviewPeriod.reachable]), and to
  /// [CalendarBounds] before (D24). The home itself when it is that span, so
  /// the menu checks its row and Today disables. Never persisted, and the
  /// home stays.
  OverviewPeriod _periodHolding(DateTime date) {
    final calendar = _calendar;
    final day = calendar == null
        ? CalendarBounds.clamp(date)
        : OverviewPeriod.reachable(date, _yearsFor(calendar));
    final kind = switch (_period) {
      OverviewWeekPeriod() ||
      OverviewMonthPeriod() ||
      OverviewYearPeriod() => _period,
      _ => _home,
    };
    final period = switch (kind) {
      OverviewWeekPeriod() => OverviewPeriod.thisWeek(
        today: day,
        weekStart: _appearance.weekStart,
      ),
      OverviewYearPeriod() => OverviewYearPeriod(day.year),
      _ => OverviewPeriod.thisMonth(today: day),
    };
    final home = _home;
    if (home == null) return period;
    final span = period.resolve(today: _today, yearBounds: _years);
    return span == home.resolve(today: _today, yearBounds: _years)
        ? home
        : period;
  }

  /// Tells the follower what [_period] shows: a week, month or year by its
  /// natural bounds — never `resolve`'s clamped ones, since D21 reads the
  /// unit's kind from its shape — and a rolling or custom span as loose,
  /// which reports nothing (D8). [arrival] for what the user did not move
  /// the page to.
  void _showLinked({bool arrival = false}) {
    final period = _period;
    if (period == null) return;
    final (first, last) = switch (period) {
      OverviewWeekPeriod(:final start, :final end) => (start, end),
      OverviewMonthPeriod(:final first, :final last) => (first, last),
      OverviewYearPeriod(:final year) => (
        DateTime.utc(year, 1, 1),
        DateTime.utc(year, 12, 31),
      ),
      OverviewRollingPeriod() || OverviewCustomPeriod() => () {
        final span = period.resolve(today: _today, yearBounds: _years);
        return (span.start, span.end);
      }(),
    };
    _linkedDate.shows(
      first,
      last,
      loose: period is OverviewRollingPeriod || period is OverviewCustomPeriod,
      arrival: arrival,
    );
  }

  Future<void> _open(ReportLook? look, Emitter<ReportState> emit) async {
    try {
      final settings = _settings = await _settingsSeed;
      final loaded = await settings.getCalendarReportSettings(today: _today);
      _appearance = loaded.appearance;
      _palette = loaded.palette;
      _hapticFeedback = loaded.hapticFeedback;
      _currencySymbol = loaded.currencySymbol;
      _currencySuffix = loaded.currencySuffix;
      _period = _home = loaded.period;
      // In a filter group the list is the group's, derived here and not only
      // at the fold: the opening's adoption below is clamped to the years
      // counted under the list. The report's own stored list stands in only
      // while none can be derived — no category is known yet.
      _filterGroup = loaded.filterGroup;
      _categoryIds = loaded.categoryIds;
      _deriveCategories();
      _cards = loaded.cards;
      CalendarLinks.configure(loaded.links);
    } catch (e, st) {
      // An unreadable store opens the report on its defaults rather than
      // leaving the page on Loading for good.
      debugPrint('[CalendarReportBloc] settings read failed: $e\n$st');
      _period = _home = OverviewPeriod.thisMonth(today: _today);
    }
    final lookPeriod = look?.period;
    OverviewPeriod? looked;
    if (look != null) {
      if (lookPeriod != null) {
        final period = looked = _clamped(_reportable(lookPeriod));
        // A look is for this visit; only a kept kind of period outlives it.
        if (period.encode(today: _today) != null) {
          await _persist(
            (s) => s.setCalendarReportPeriod(period, today: _today),
          );
        }
      }
      // The report's door: a list handed from the overview or a digest's tap
      // keeps only the part the report can hold. In a filter group it is a
      // pick (D30); a look with no list leaves the one there is.
      final looksAt = look.categoryIds;
      if (looksAt != null) {
        final categoryIds = _categoryIds = CategoryAllowlist.forReport(looksAt);
        await _persist((s) => s.setCalendarReportCategories(categoryIds));
        _oweToGroup(categoryIds);
      }
    }
    final current = _calendarBloc.state;
    if (current is CalendarPageLoaded) _calendar ??= current;
    // The opening's one arrival: the report takes what the shared date
    // asks, its stored default moving nobody. A look's period then wins over
    // it and is itself a move (D25), told from the unit the arrival left.
    _arrive();
    if (looked != null) _period = _home = looked;
    _settingsLoaded = true;
    if (_calendar == null) {
      emit(ReportLoading(period: _period));
    } else {
      await _fold(emit);
    }
    if (looked != null) _showMoved(looked);
  }

  Future<void> _resolveViews(
    FutureOr<OverviewViewService>? seed,
    int generation,
  ) async {
    if (seed == null) return;
    try {
      final views = await seed;
      // A switch that landed while this resolved has asked for another.
      if (generation == _viewsGeneration) _views = views;
    } catch (e, st) {
      // No saved views to compare with: a view pick falls back to the
      // previous period, as a deleted view does.
      debugPrint('[CalendarReportBloc] saved views load failed: $e\n$st');
    }
  }

  /// Follows a database switch since [_viewsReady] was asked: the service it
  /// resolved is dropped — its cache belongs to the closed database — and
  /// the new database's is asked for; true when it did. Otherwise the
  /// resolved service is reused. With no seed there are no saved views to
  /// follow.
  bool _followDatabaseSwitch() {
    final generation = DatabaseLifecycle.generation;
    if (_viewsSeed == null || generation == _viewsGeneration) return false;
    _viewsGeneration = generation;
    _views = null;
    _viewsReady = _resolveViews(OverviewViewService.getInstance(), generation);
    return true;
  }

  Future<void> _step(int direction, Emitter<ReportState> emit) async {
    final period = _period;
    final home = _home;
    final calendar = _calendar;
    if (period == null || home == null || calendar == null) return;
    final years = _yearsFor(calendar);
    final stepped = period.stepped(
      direction: direction,
      today: _today,
      yearBounds: years,
    );
    if (stepped == null) return;
    // A step back onto the home's own span is the home again, so the menu
    // checks its row and Today disables (the overview's rule).
    final span = stepped.resolve(today: _today, yearBounds: years);
    final moved = _period =
        span == home.resolve(today: _today, yearBounds: years) ? home : stepped;
    await _fold(emit);
    _showMoved(moved);
  }

  /// The day moved under an open page: This week, This month and This year
  /// move on with it, as on the overview. A roll is an arrival: it moves no
  /// shared date, which follows the clock by itself while it is none. While
  /// the group holds a date — read after the day moved, which settles one
  /// whose day has come — a linked page keeps the unit holding it rather
  /// than roll off it; the home still rolls, and a loose span stays.
  void _moveTo(DateTime today) {
    if (today == _today) return;
    final before = _today;
    _today = today;
    _home = _home?.followingToday(before: before, today: today);
    final date = _linkedDate.date;
    final period = _period;
    _period = switch (period) {
      OverviewWeekPeriod() ||
      OverviewMonthPeriod() ||
      OverviewYearPeriod() when date != null => _periodHolding(date),
      _ => period?.followingToday(before: before, today: today),
    };
    _showLinked(arrival: true);
  }

  /// Re-reads the calendar's appearance, whose week start may have moved in
  /// the settings while the page was covered or the app away, with the
  /// palette, the haptic switch and the report's cards, which the settings
  /// move too. The cards need no fold: the next Ready carries them. The
  /// links are configured again from the row just read — the row is the
  /// truth, and the page never relies on its writer having republished it —
  /// and what the page then shows, This week re-derived included, is an
  /// arrival.
  Future<void> _reread() async {
    final settings = _settings;
    if (!_settingsLoaded || settings == null) return;
    try {
      final loaded = await settings.getCalendarReportSettings(today: _today);
      if (loaded.appearance.weekStart != _appearance.weekStart) {
        _followWeekStart(loaded.appearance.weekStart);
      }
      _cards = loaded.cards;
      _appearance = loaded.appearance;
      _palette = loaded.palette;
      _hapticFeedback = loaded.hapticFeedback;
      _currencySymbol = loaded.currencySymbol;
      _currencySuffix = loaded.currencySuffix;
      CalendarLinks.configure(loaded.links);
      // The owner's row as it stands, a write made under a cover included;
      // a link removed leaves the list shown as it is (D19). Derived at
      // once, so a placement the return makes before its fold is clamped
      // under the row just read.
      _filterGroup = loaded.filterGroup;
      if (_filterGroup == null) _owed = null;
      _deriveCategories();
    } catch (e, st) {
      debugPrint('[CalendarReportBloc] settings re-read failed: $e\n$st');
    }
    _showLinked(arrival: true);
  }

  Future<void> _resume(Emitter<ReportState> emit) async {
    if (!_settingsLoaded) return;
    await _reread();
    // Awaited only after a switch: a first service still resolving must not
    // hold the resume; the first fold after it lands reads it.
    if (_followDatabaseSwitch()) await _viewsReady;
    if (_owed != null) await _payOwed();
    final request = _request();
    if (request == null) {
      _recard(emit);
      return;
    }
    // No Folding here: a resume usually changes nothing, and the memo then
    // answers with the very report already shown — an equal state, which
    // emit drops.
    try {
      final report = _service.report(request.request);
      _lastKey = request.key;
      _lastReport = report;
      _emitReady(emit, report, request.years);
    } catch (e, st) {
      debugPrint('[CalendarReportBloc] fold on resume failed: $e\n$st');
      _recard(emit);
    }
  }

  /// The last Ready again under the cards just re-read: a resume that
  /// cannot fold still shows a list changed in the settings, which needs no
  /// fold. An unchanged list is an equal state, which emit drops.
  void _recard(Emitter<ReportState> emit) {
    final last = _lastReady;
    if (last == null) return;
    emit(_lastReady = last.withCards(_cards));
  }

  /// Writes a pick through [write]; a store that fails keeps the pick on
  /// screen for this visit and logs.
  Future<void> _persist(
    Future<void> Function(SettingsService settings) write,
  ) async {
    final settings = _settings;
    if (settings == null) return;
    try {
      await write(settings);
    } catch (e, st) {
      debugPrint('[CalendarReportBloc] settings write failed: $e\n$st');
    }
  }

  /// Holds [categoryIds] — a pick's or a look's — for the owner's filter
  /// while the report is in a filter group: the next fold writes it
  /// ([_payOwed]) before it derives.
  void _oweToGroup(Set<String> categoryIds) {
    if (_filterGroup != null) _owed = categoryIds;
  }

  /// Writes [_owed] into the filter group's stored filter, through the
  /// settings' serialised edit, and holds the group it answers, so the next
  /// derive answers the list. The edit finds the owner in the stored links,
  /// never in the copy this bloc read last: the links may have changed under
  /// a cover since. When the Calendar owns the group the written filter goes
  /// to the app-wide bloc too, so the grid is right before any page reads
  /// its settings again. While no category is known, or no filter link
  /// joins the Report any more, the edit writes nothing and the list stays
  /// owed — the next [_reread] drops it in the second case; a store that
  /// fails keeps it owed and shown, as [_persist] keeps a pick.
  ///
  /// Awaited in the handler like every other write: events are handled one
  /// at a time, so a [_reread] never lands between the edit's read and its
  /// write.
  Future<void> _payOwed() async {
    final owed = _owed;
    final settings = _settings;
    if (owed == null || _filterGroup == null || settings == null) return;
    final ReportFilterGroup? written;
    try {
      written = await settings.setFilterGroupReportCategories(owed);
    } catch (e, st) {
      debugPrint('[CalendarReportBloc] filter group write failed: $e\n$st');
      return;
    }
    if (written == null) return;
    _owed = null;
    _filterGroup = written;
    if (written.owner == CalendarViewPage.calendar) {
      if (written.filters case final filters?) {
        _calendarBloc.add(ChangeCalendarFilters(filters: filters));
      }
    }
  }

  /// The report's list in a filter group: [CategoryAllowlist.forReportOfHidden]
  /// the owner's hidden set (§4.4 of `docs/calendar-linked-views-roadmap.md`),
  /// taken where a fold's request is built, so every read — open, return,
  /// resume — and a catalogue change derive it again. An equal list keeps
  /// the instance held: the years' memo and the fold key compare it. The
  /// list held stays while one is owed, and while none can be derived — no
  /// category is known yet.
  void _deriveCategories() {
    final group = _filterGroup;
    if (group == null || _owed != null) return;
    final hidden =
        group.filters?.hiddenCategoryIds ??
        CategoryAllowlist.hiddenOf(group.legacyCategoryIds);
    if (hidden == null) return;
    final derived = CategoryAllowlist.forReportOfHidden(hidden);
    if (derived == null || setEquals(derived, _categoryIds)) return;
    _categoryIds = derived;
  }

  /// What a pick of [picked] stores: a relative row (Last / Next week or
  /// month, Last year) its base preset, so the report reopens on This week,
  /// This month or This year (D18, D36.2); anything else itself, a span
  /// that is not kept clearing the key.
  OverviewPeriod _keptOf(OverviewPeriod picked) {
    final calendar = _calendar;
    if (calendar == null) return picked;
    final years = _yearsFor(calendar);
    final choice = ReportPeriodChoice.checkedFor(
      picked,
      today: _today,
      weekStart: _appearance.weekStart,
      years: years,
    );
    final base = switch (choice) {
      ReportPeriodChoice.lastWeek ||
      ReportPeriodChoice.nextWeek => ReportPeriodChoice.thisWeek,
      ReportPeriodChoice.lastMonth ||
      ReportPeriodChoice.nextMonth => ReportPeriodChoice.thisMonth,
      ReportPeriodChoice.lastYear => ReportPeriodChoice.thisYear,
      _ => null,
    };
    return base?.periodFor(
          today: _today,
          weekStart: _appearance.weekStart,
          years: years,
        ) ??
        picked;
  }

  /// This week — as the home and as the period shown — re-read on a week
  /// start just changed in the settings; a week paged away from today stays
  /// the seven days it is.
  void _followWeekStart(CalendarWeekStart weekStart) {
    OverviewPeriod? follow(OverviewPeriod? period) =>
        period is OverviewWeekPeriod &&
            period.menuChoice(today: _today) == OverviewPeriodChoice.thisWeek
        ? OverviewPeriod.thisWeek(today: _today, weekStart: weekStart)
        : period;
    _home = follow(_home);
    _period = follow(_period);
  }

  /// Folds the report the current context asks for; false only when the
  /// fold threw. No refold when that is what was folded last — a calendar
  /// state that moved neither its events nor a revision never flickers the
  /// page — but the Ready is still re-emitted, since the key knows the span
  /// and not the pick: Last month picked after ◄ onto September is the same
  /// fold with a new home, and Today must follow it (D36.7). An equal state
  /// is dropped by emit.
  Future<bool> _fold(Emitter<ReportState> emit) async {
    // Awaited only while a list is owed: with none — every fold of a report
    // no filter link joins — the request is built in the caller's turn, as
    // it was before there were links.
    if (_owed != null) await _payOwed();
    final request = _request();
    if (request == null) return true;
    final last = _lastReport;
    if (request.key == _lastKey && last != null) {
      _emitReady(emit, last, request.years);
      return true;
    }
    final shown = _lastReady;
    emit(
      ReportFolding(
        previous: shown?.report,
        previousPeriod: shown?.period,
        previousCategoryIds: shown?.categoryIds ?? const {},
        previousCompare: shown?.compare ?? ReportCompare.previous,
        previousCompareView: shown?.compareView,
        period: _period!,
        home: _home!,
        categoryIds: _categoryIds,
        cards: _cards,
        appearance: _appearance,
        palette: _palette,
        hapticFeedback: _hapticFeedback,
        currencySymbol: _currencySymbol,
        currencySuffix: _currencySuffix,
        today: _today,
        years: request.years,
        compare: _compare,
        compareView: _compareView,
        views: _savedViews,
      ),
    );
    // Folding is drawn before the fold holds the isolate: the band titles
    // the pick at once, and a route's first frame never waits on a fold.
    await _nextFrame();
    if (isClosed) return false;
    try {
      final report = _service.report(request.request);
      _lastKey = request.key;
      _lastReport = report;
      _emitReady(emit, report, request.years);
      return true;
    } catch (e, st) {
      debugPrint('[CalendarReportBloc] fold failed: $e\n$st');
      // The pick is undone and the report it replaced comes back, so the
      // page never stays dimmed over a fold that will not land (D36.6).
      if (shown == null) {
        emit(ReportLoading(period: _period));
      } else {
        _period = shown.period;
        _home = shown.home;
        _categoryIds = shown.categoryIds;
        // A list still owed was not written and is no longer shown: nothing
        // holds it, and a later fold must not write and show a pick the page
        // has undone. With nothing shown yet the first fold is tried again
        // and keeps it.
        _owed = null;
        _compare = shown.compare;
        _compareView = shown.compareView;
        // Back on its old period, which is all the shared date learns of a
        // fold that did not land.
        _showLinked(arrival: true);
        // The pick is undone, the owner's cards are not: a list re-read
        // before this fold still re-arranges the report that comes back.
        emit(_lastReady = shown.withCards(_cards));
      }
      return false;
    }
  }

  void _emitReady(
    Emitter<ReportState> emit,
    CalendarReport report,
    AgendaYearBounds years,
  ) {
    final ready = ReportReady(
      report: report,
      period: _period!,
      home: _home!,
      categoryIds: _categoryIds,
      cards: _cards,
      appearance: _appearance,
      palette: _palette,
      hapticFeedback: _hapticFeedback,
      currencySymbol: _currencySymbol,
      currencySuffix: _currencySuffix,
      today: _today,
      years: years,
      compare: _compare,
      compareView: _compareView,
      views: _savedViews,
    );
    _lastReady = ready;
    emit(ready);
  }

  ({ReportRequest request, _FoldKey key, AgendaYearBounds years})? _request() {
    final calendar = _calendar;
    final period = _period;
    if (!_settingsLoaded || calendar == null || period == null) return null;
    _deriveCategories();
    final years = _yearsFor(calendar);
    final (:span, :previousSpan) = CalendarReportService.spansOf(
      period,
      today: _today,
      years: years,
    );
    _refreshCompareView();
    // The row dims Same period last year on a span whose year before is
    // before the calendar's first, so that is what folds: the previous
    // period for the rest of the visit, as after a deleted view.
    if (_compare == ReportCompare.lastYear &&
        span.start.year - 1 < years.first) {
      _compare = ReportCompare.previous;
      _compareView = null;
    }
    final compared = _compareView;
    final request = ReportRequest(
      span: span,
      previousSpan: previousSpan,
      categoryIds: _categoryIds,
      events: calendar.allEvents,
      today: _today,
      weekStart: _appearance.weekStart,
      occurrenceRevision: calendar.occurrenceRevision,
      membershipRevision: calendar.membershipRevision,
      presenceRevision: calendar.presenceRevision,
      compare: _compare,
      compareView: compared,
    );
    final key = _FoldKey(
      events: calendar.allEvents,
      occurrenceRevision: calendar.occurrenceRevision,
      membershipRevision: calendar.membershipRevision,
      presenceRevision: calendar.presenceRevision,
      span: span,
      previousSpan: previousSpan,
      categoryIds: _categoryIds,
      today: _today,
      weekStart: _appearance.weekStart,
      profilesRevision: CategoryProfiles.revision,
      ledgerRevision: NoteMoneyLedgerService.instanceOrNull?.revision ?? -1,
      compare: _compare,
      compareView: compared == null
          ? null
          : (
              id: compared.id,
              name: compared.name,
              categoryIds: compared.categoryIds,
            ),
    );
    return (request: request, key: key, years: years);
  }

  /// The compared view as the views service holds it now — renamed or
  /// recategorized in the overview since the pick, it folds as it is — or,
  /// once it is gone, the previous period for the rest of the visit.
  void _refreshCompareView() {
    if (_compare != ReportCompare.view) return;
    final id = _compareView?.id;
    final current = _views?.views.where((view) => view.id == id).firstOrNull;
    if (current == null) {
      _compare = ReportCompare.previous;
      _compareView = null;
    } else {
      _compareView = current;
    }
  }

  AgendaYearBounds _yearsFor(CalendarPageLoaded calendar) {
    if (!identical(calendar.allEvents, _yearsEvents) ||
        !identical(_categoryIds, _yearsCategories) ||
        _today.year != _yearsToday) {
      _yearsEvents = calendar.allEvents;
      _yearsCategories = _categoryIds;
      _yearsToday = _today.year;
      _years = CalendarReportService.yearsOf(
        calendar.allEvents,
        categoryIds: _categoryIds,
        today: _today,
      );
    }
    return _years;
  }

  /// The overview's All time has no place in the report (D18): it arrives
  /// as Last 12 months, the longest span the report's menu offers.
  static OverviewPeriod _reportable(OverviewPeriod period) => switch (period) {
    OverviewRollingPeriod(preset: OverviewRollingPreset.allTime) =>
      const OverviewRollingPeriod(OverviewRollingPreset.last12Months),
    _ => period,
  };

  /// A custom span longer than the range scan reaches
  /// ([EventAgenda.maxRangeDays]) keeps its last that many days, so a span
  /// holding today keeps today and its Ahead (D33), and the band titles the
  /// span the service actually folds.
  static OverviewPeriod _clamped(OverviewPeriod period) {
    if (period is! OverviewCustomPeriod) return period;
    final length = period.end.difference(period.start).inDays + 1;
    if (length <= EventAgenda.maxRangeDays) return period;
    final end = period.end;
    return OverviewCustomPeriod(
      DateTime.utc(
        end.year,
        end.month,
        end.day - (EventAgenda.maxRangeDays - 1),
      ),
      end,
    );
  }

  @override
  Future<void> close() async {
    await _calendarSubscription.cancel();
    return super.close();
  }
}

/// Everything a fold reads, by identity where the calendar compares by
/// identity: two equal keys fold to the same report. The profiles' and the
/// ledger's revisions move with no calendar revision, so without them a
/// profile edit would be served the old fold on the next calendar change.
class _FoldKey {
  const _FoldKey({
    required this.events,
    required this.occurrenceRevision,
    required this.membershipRevision,
    required this.presenceRevision,
    required this.span,
    required this.previousSpan,
    required this.categoryIds,
    required this.today,
    required this.weekStart,
    required this.profilesRevision,
    required this.ledgerRevision,
    required this.compare,
    required this.compareView,
  });

  final List<CalendarEvent> events;
  final int occurrenceRevision;
  final int membershipRevision;
  final int presenceRevision;
  final DateRange span;
  final DateRange? previousSpan;
  final Set<String> categoryIds;
  final DateTime today;
  final CalendarWeekStart weekStart;
  final int profilesRevision;
  final int ledgerRevision;
  final ReportCompare compare;

  /// What the fold and its words read of the compared view, as the service
  /// holds it: a rename or a category edit since the last fold refolds, a
  /// reorder or a list-option edit in the overview does not, nor does the
  /// same pick again.
  final ({String id, String name, Set<String> categoryIds})? compareView;

  static bool _sameView(
    ({String id, String name, Set<String> categoryIds})? a,
    ({String id, String name, Set<String> categoryIds})? b,
  ) => a == null || b == null
      ? a == b
      : a.id == b.id &&
            a.name == b.name &&
            setEquals(a.categoryIds, b.categoryIds);

  @override
  bool operator ==(Object other) =>
      other is _FoldKey &&
      identical(events, other.events) &&
      occurrenceRevision == other.occurrenceRevision &&
      membershipRevision == other.membershipRevision &&
      presenceRevision == other.presenceRevision &&
      span == other.span &&
      previousSpan == other.previousSpan &&
      setEquals(categoryIds, other.categoryIds) &&
      today == other.today &&
      weekStart == other.weekStart &&
      profilesRevision == other.profilesRevision &&
      ledgerRevision == other.ledgerRevision &&
      compare == other.compare &&
      _sameView(compareView, other.compareView);

  @override
  int get hashCode => Object.hash(
    identityHashCode(events),
    occurrenceRevision,
    membershipRevision,
    presenceRevision,
    span,
    previousSpan,
    Object.hashAllUnordered(categoryIds),
    today,
    weekStart,
    profilesRevision,
    ledgerRevision,
    compare,
    compareView?.id,
    compareView?.name,
    Object.hashAllUnordered(compareView?.categoryIds ?? const {}),
  );
}
