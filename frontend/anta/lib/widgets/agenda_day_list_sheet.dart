import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_bounds.dart';
import '../constants/calendar_categories.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/agenda_day_list.dart';
import '../models/agenda_day_list_mode.dart';
import '../models/calendar_appearance.dart';
import '../models/partner_look.dart';
import '../services/day_bars_resolver.dart';
import '../utils/agenda_day_list_index.dart';
import '../utils/agenda_month_store.dart';
import 'agenda_day_list_rows.dart';
import 'agenda_list_view.dart';
import 'agenda_month_grid.dart';
import 'agenda_period_nav.dart';
import 'agenda_year_grid.dart';
import 'agenda_year_pager.dart';
import 'form_rows.dart';
import 'month_year_picker_sheet.dart';

/// Drill-down behind an agenda summary card: every entry the card stands for,
/// in one of three presentations.
///
/// Two time scopes live here, and keeping them apart is what makes every
/// number on screen explainable:
///
/// * The **window** — what the card counts — backs list mode and the year
///   overview's default *Upcoming* tiles. Those read `AgendaDayListIndex` and
///   nothing else.
/// * **Calendar months** — complete months, past days included — back month
///   mode and the year overview's *Calendar year* pages, swiped or paged
///   year by year inside [yearBounds]. Those read the [AgendaMonthStore] and
///   nothing else, including for months the window overlaps, so a month
///   always shows all of itself rather than the window's slice of it.
///
/// Entries for the window arrive pre-resolved in [AgendaDayList] — no
/// `PublicHolidays`, no `FastingCalendar`, no `EventSummaryProvider`. Months
/// outside it come from [resolve] (rows) and [resolveMarks] (a year page's
/// tiles), caller-built closures applying exactly the card's own filters,
/// called **on navigation only** and cached for the life of the sheet. Only
/// its own chrome is localized here.
///
/// The sheet is a filler of the UI language (Tier 3 of
/// `docs/calendar-language-adoption-roadmap.md`, D4): the form sheet's fixed
/// box without its guard — route drag, **no `PopScope`**, never
/// `FormSheetFrame` — because back and the scrim must dismiss it with null
/// even while a year tile has drilled it into a month. The handle, the
/// header, the card's line and the mode chips are pinned; only the body
/// changes between List, Month and Year, so nothing moves under the finger
/// that switched it.
class AgendaDayListSheet extends StatefulWidget {
  final AgendaDayList list;

  /// Rows for a range the card never counted, resolved with the card's own
  /// filters. Called on navigation, never while building.
  final AgendaDayListResolver resolve;

  /// The marks-only twin of [resolve] behind the year pages. Optional: without
  /// it a page is folded from resolved rows.
  final AgendaDayMarkResolver? resolveMarks;

  /// The years the calendar-year scope may page to. Defaults to the whole
  /// navigable calendar; the agenda passes the years its events can be in.
  final AgendaYearBounds? yearBounds;

  /// Look & feel of the mini month calendar, passed down like every other
  /// calendar surface rather than re-read.
  final CalendarAppearance appearance;

  /// Date-only UTC today, resolved once by the caller.
  final DateTime today;

  /// The agenda window the card summarized. The index extends it to cover a
  /// stray entry rather than dropping one.
  final DateTime windowStart;
  final DateTime windowEnd;

  final AgendaDayListMode initialMode;

  /// Fired when the viewer picks a mode from the mode chips, so the panel
  /// can persist it. Drilling into a month from the year overview is a
  /// navigation step, not a choice of presentation, and does not fire.
  final ValueChanged<AgendaDayListMode>? onModeChanged;

  /// The app's haptic setting, for the year and month jumps.
  final bool hapticFeedback;

  /// How a partner's rows are drawn, passed down like [appearance].
  final PartnerLook partnerLook;

  const AgendaDayListSheet({
    super.key,
    required this.list,
    required this.resolve,
    this.resolveMarks,
    this.yearBounds,
    required this.appearance,
    required this.today,
    required this.windowStart,
    required this.windowEnd,
    this.initialMode = AgendaDayListMode.list,
    this.onModeChanged,
    this.hapticFeedback = false,
    this.partnerLook = const PartnerLook(),
  });

  /// Resolves to what the viewer picked, or null when dismissed.
  static Future<AgendaDayListResult?> show(
    BuildContext context,
    AgendaDayList list, {
    required AgendaDayListResolver resolve,
    AgendaDayMarkResolver? resolveMarks,
    AgendaYearBounds? yearBounds,
    required CalendarAppearance appearance,
    required DateTime today,
    required DateTime windowStart,
    required DateTime windowEnd,
    AgendaDayListMode initialMode = AgendaDayListMode.list,
    ValueChanged<AgendaDayListMode>? onModeChanged,
    bool hapticFeedback = false,
    PartnerLook partnerLook = const PartnerLook(),
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<AgendaDayListResult>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: colorScheme.pageGround,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FormMetrics.sheetRadius),
        ),
      ),
      // The form sheet's fixed box rather than a content-tall sub-sheet: a
      // sheet that changed height between List, Month and Year would move
      // under the finger (the Dates sheet's and the icon picker's shape).
      builder: (_) => FractionallySizedBox(
        heightFactor: FormMetrics.sheetHeightFactor,
        child: AgendaDayListSheet(
          list: list,
          resolve: resolve,
          resolveMarks: resolveMarks,
          yearBounds: yearBounds,
          appearance: appearance,
          today: today,
          windowStart: windowStart,
          windowEnd: windowEnd,
          initialMode: initialMode,
          onModeChanged: onModeChanged,
          hapticFeedback: hapticFeedback,
          partnerLook: partnerLook,
        ),
      ),
    );
  }

  @override
  State<AgendaDayListSheet> createState() => _AgendaDayListSheetState();
}

class _AgendaDayListSheetState extends State<AgendaDayListSheet> {
  late final AgendaDayListIndex _index;

  /// The card's entries, a partner's included: its tiles count what its
  /// list shows (the overview's Years mode alone counts only mine).
  late final AgendaMonthStore _store;
  late final AgendaYearBounds _years;

  late AgendaDayListMode _mode;
  late DateTime _month;
  late AgendaDayListMonth _monthBucket;
  DateTime? _selectedDay;
  bool _cameFromYear = false;
  AgendaDayListYearScope _yearScope = AgendaDayListYearScope.upcoming;

  /// The calendar year the year scope shows; opens on today's.
  late int _year;
  late PageController _yearPager;
  final Map<int, List<AgendaYearTile>> _tilesByYear = {};
  int _yearKept = 0;
  int _yearMissed = 0;
  DateTime? _highlightMonth;
  int _highlightToken = 0;
  Timer? _prewarm;

  /// The "From {name}" a partner's bar says, last folded into the store.
  String? _partnerBarLabel;

  /// Whether the first months were resolved ([didChangeDependencies]).
  bool _opened = false;

  static const Duration _pageDuration = Duration(milliseconds: 260);
  static const Duration _prewarmDelay = Duration(milliseconds: 250);

  /// How far month mode may page: the calendar's whole navigable domain, so
  /// a tile of any year opens its month.
  static final DateTime _firstMonth = AgendaMonthStore.monthOf(
    CalendarBounds.earliest,
  );
  static final DateTime _lastMonth = AgendaMonthStore.monthOf(
    CalendarBounds.latest,
  );

  final ScrollController _monthScroll = ScrollController();

  List<AgendaDayListRow> _rows = const [];
  List<AgendaYearTile> _windowTiles = const [];

  @override
  void initState() {
    super.initState();
    _index = AgendaDayListIndex.build(
      widget.list.entries,
      windowStart: widget.windowStart,
      windowEnd: widget.windowEnd,
    );
    _store = AgendaMonthStore(
      resolve: widget.resolve,
      resolveMarks: widget.resolveMarks,
      maxBars: AgendaMonthGrid.maxBarsFor(widget.appearance),
    );
    _years =
        widget.yearBounds ??
        (first: CalendarBounds.earliest.year, last: CalendarBounds.latest.year);
    _mode = widget.initialMode;
    _year = widget.today.year.clamp(_years.first, _years.last);
    _yearPager = PageController(
      initialPage: AgendaYearPager.indexOf(_year, _years.first),
    );
    _month = _initialMonth();
    _monthBucket = AgendaDayListMonth.build(_month, const []);
  }

  /// The month grid's partner rule needs the locale, which `initState`
  /// cannot read; refolded only when its words change. The first months
  /// are resolved here, once the rule is in, so opening folds them once.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final label = widget.partnerLook.label(AppLocalizations.of(context)!);
    if (label != _partnerBarLabel) {
      _partnerBarLabel = label;
      _store.barRule = EventDayBarProvider(
        partnerLabel: label,
        hollowPartners: widget.partnerLook.outlined,
      );
    }
    if (_opened) return;
    _opened = true;
    if (_mode == AgendaDayListMode.month) _store.ensure([_month]);
    _recompute();
  }

  @override
  void dispose() {
    _prewarm?.cancel();
    _yearPager.dispose();
    _monthScroll.dispose();
    super.dispose();
  }

  /// The month a viewer who asked for month mode should land on: today's,
  /// pulled into the **window** first and only then into the browsable
  /// bounds — the window's own edge is the nearest month the card actually
  /// stands for.
  DateTime _initialMonth() {
    final todayMonth = AgendaMonthStore.monthOf(widget.today);
    final order = AgendaMonthStore.monthOrder(todayMonth);
    final first = _index.months.first;
    final last = _index.months.last;
    if (order < AgendaMonthStore.monthOrder(first)) return _clampMonth(first);
    if (order > AgendaMonthStore.monthOrder(last)) return _clampMonth(last);
    return _clampMonth(todayMonth);
  }

  DateTime _clampMonth(DateTime month) {
    final order = AgendaMonthStore.monthOrder(month);
    if (order <= AgendaMonthStore.monthOrder(_firstMonth)) return _firstMonth;
    if (order >= AgendaMonthStore.monthOrder(_lastMonth)) return _lastMonth;
    return DateTime.utc(month.year, month.month, 1);
  }

  /// Rebuilds everything the current (mode, month, scope, year, selected day)
  /// draws, so a frame never folds the entries again.
  void _recompute() {
    switch (_mode) {
      case AgendaDayListMode.list:
        _rows = buildAgendaDayListRows(
          _index.days,
          _index.entriesOn,
          groupByDay: true,
          withMonths: true,
          keptCountOf: _index.keptCountForDay,
        );
        _windowTiles = const [];
      case AgendaDayListMode.month:
        final bucket = _store.monthFor(_month);
        _monthBucket = bucket;
        final selected = _selectedDay;
        _rows = buildAgendaDayListRows(
          selected != null ? [selected] : bucket.days,
          bucket.entriesOn,
          groupByDay: selected == null,
          withMonths: false,
          keptCountOf: bucket.keptCountForDay,
        );
        _windowTiles = const [];
      case AgendaDayListMode.year:
        _rows = const [];
        switch (_yearScope) {
          case AgendaDayListYearScope.upcoming:
            _windowTiles = [
              for (final month in _index.months)
                AgendaYearTile.ofWindow(_index, month),
            ];
          case AgendaDayListYearScope.calendarYear:
            _windowTiles = const [];
            _tallyYear(_year);
        }
    }
  }

  /// The year's tiles, folded from marks and kept for the pager: a page that
  /// slides in under a finger reads them without folding anything. The whole
  /// year is ensured first, so an unresolved year is one resolver call.
  List<AgendaYearTile> _tilesFor(int year) {
    final cached = _tilesByYear[year];
    if (cached != null) return cached;
    final months = AgendaMonthStore.monthsOfYear(year);
    _store.ensureTallies(months);
    return _tilesByYear[year] = [
      for (final month in months)
        AgendaYearTile.ofTally(_store.tallyFor(month)),
    ];
  }

  void _tallyYear(int year) {
    var kept = 0;
    var missed = 0;
    for (final tile in _tilesFor(year)) {
      kept += tile.count;
      missed += tile.missedCount;
    }
    _yearKept = kept;
    _yearMissed = missed;
  }

  /// Warms the neighbouring years once the page has settled, so the next
  /// swipe or chevron finds its tiles ready. Cache-only work: nothing to
  /// repaint.
  void _schedulePrewarm() {
    _prewarm?.cancel();
    _prewarm = Timer(_prewarmDelay, () {
      if (!mounted || _mode != AgendaDayListMode.year) return;
      if (_yearScope != AgendaDayListYearScope.calendarYear) return;
      for (final year in [_year - 1, _year + 1]) {
        if (year < _years.first || year > _years.last) continue;
        _tilesFor(year);
      }
    });
  }

  void _click() {
    if (widget.hapticFeedback) HapticFeedback.selectionClick();
  }

  void _selectMode(AgendaDayListMode mode) {
    if (mode == _mode) return;
    final month = mode == AgendaDayListMode.month ? _initialMonth() : _month;
    if (mode == AgendaDayListMode.month) _store.ensure([month]);
    setState(() {
      _mode = mode;
      _month = month;
      _cameFromYear = false;
      _selectedDay = null;
      _recompute();
    });
    if (mode == AgendaDayListMode.year) _schedulePrewarm();
    widget.onModeChanged?.call(mode);
  }

  void _selectYearScope(AgendaDayListYearScope scope) {
    if (scope == _yearScope) return;
    setState(() {
      _yearScope = scope;
      _recompute();
    });
    _schedulePrewarm();
  }

  /// A year the pager settled on — a swipe, or the end of an animated jump.
  void _onYearPaged(int year) {
    if (year == _year) return;
    setState(() {
      _year = year;
      _recompute();
    });
    _schedulePrewarm();
  }

  /// Animates the pager to [year]; the page change lands in [_onYearPaged].
  void _goToYear(int year) {
    final target = year.clamp(_years.first, _years.last);
    if (target == _year) return;
    _click();
    if (_yearPager.hasClients) {
      _yearPager.animateToPage(
        AgendaYearPager.indexOf(target, _years.first),
        duration: _pageDuration,
        curve: Curves.easeOutCubic,
      );
    } else {
      _onYearPaged(target);
    }
  }

  /// The jump control behind both period titles: a picked date lands the
  /// year pages on its year with its month flashed, or month mode on its
  /// month.
  Future<void> _pickDate() async {
    final inMonthMode = _mode == AgendaDayListMode.month;
    final initial = inMonthMode
        ? _month
        : DateTime.utc(
            _year,
            _year == widget.today.year ? widget.today.month : 1,
            1,
          );
    final picked = await MonthYearPickerSheet.show(
      context,
      initialDate: initial,
      firstDate: inMonthMode
          ? CalendarBounds.earliest
          : DateTime.utc(_years.first, 1, 1),
      lastDate: inMonthMode
          ? CalendarBounds.latest
          : DateTime.utc(_years.last, 12, 31),
      accent: widget.appearance.accentOr(Theme.of(context).colorScheme.primary),
    );
    if (picked == null || !mounted) return;
    _click();
    if (inMonthMode) {
      _goToMonth(AgendaMonthStore.monthOf(picked));
      return;
    }
    setState(() {
      _highlightMonth = AgendaMonthStore.monthOf(picked);
      _highlightToken++;
    });
    _goToYear(picked.year);
  }

  void _openMonthFromYear(DateTime month) {
    final target = _clampMonth(month);
    _store.ensure([target]);
    setState(() {
      _mode = AgendaDayListMode.month;
      _month = target;
      _selectedDay = null;
      _cameFromYear = true;
      _recompute();
    });
  }

  void _backToYear() {
    setState(() {
      _mode = AgendaDayListMode.year;
      _cameFromYear = false;
      _selectedDay = null;
      _recompute();
    });
    _schedulePrewarm();
  }

  void _goToMonth(DateTime month) {
    final target = _clampMonth(month);
    if (AgendaMonthStore.monthOrder(target) ==
        AgendaMonthStore.monthOrder(_month)) {
      return;
    }
    _store.ensure([target]);
    setState(() {
      _month = target;
      _selectedDay = null;
      _recompute();
    });
    _scrollMonthToTop();
  }

  void _toggleSelectedDay(DateTime day) {
    if (_monthBucket.countForDay(day) == 0) return;
    setState(() {
      _selectedDay = _selectedDay == day ? null : day;
      _recompute();
    });
    _scrollMonthToTop();
  }

  void _scrollMonthToTop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _monthScroll.hasClients) _monthScroll.jumpTo(0);
    });
  }

  /// Guards the exit against a second tap landing while the route is still
  /// animating out: a second `pop` would take the page underneath with it.
  bool _popped = false;

  void _popDay(DateTime day) {
    if (_popped) return;
    _popped = true;
    Navigator.of(context).pop((focusDay: day, edit: null));
  }

  /// Pops with the entry's event named, not with its row's own edit action:
  /// that closure holds the [CalendarEvent] the row was built from, and the
  /// list here is frozen at open (see [AgendaDayListEdit]).
  void _popEdit(AgendaDayListEntry entry) {
    final eventId = entry.eventId;
    if (_popped || eventId == null) return;
    _popped = true;
    Navigator.of(
      context,
    ).pop((focusDay: null, edit: (eventId: eventId, day: entry.day)));
  }

  bool get _showsBack => _mode == AgendaDayListMode.month && _cameFromYear;

  /// Whether the sheet stands for a partner's own category — the rule the
  /// card it opened from applies; a shared built-in is mine.
  bool get _ofPartner => switch (widget.list.source) {
    AgendaDayListCategorySource(:final categoryId) =>
      CalendarCategories.resolve(categoryId).fromPartner,
    _ => false,
  };

  static String _modeLabel(AppLocalizations l10n, AgendaDayListMode mode) {
    return switch (mode) {
      AgendaDayListMode.list => l10n.dayListModeList,
      AgendaDayListMode.month => l10n.dayListModeMonth,
      AgendaDayListMode.year => l10n.dayListModeYear,
    };
  }

  static String _modeIdentifier(AgendaDayListMode mode) {
    return switch (mode) {
      AgendaDayListMode.list => SemanticsIds.dayListModeList,
      AgendaDayListMode.month => SemanticsIds.dayListModeMonth,
      AgendaDayListMode.year => SemanticsIds.dayListModeYear,
    };
  }

  static String _yearScopeLabel(
    AppLocalizations l10n,
    AgendaDayListYearScope scope,
  ) {
    return switch (scope) {
      AgendaDayListYearScope.upcoming => l10n.dayListScopeUpcoming,
      AgendaDayListYearScope.calendarYear => l10n.dayListScopeCalendarYear,
    };
  }

  static String _yearScopeIdentifier(AgendaDayListYearScope scope) {
    return switch (scope) {
      AgendaDayListYearScope.upcoming => SemanticsIds.dayListScopeUpcoming,
      AgendaDayListYearScope.calendarYear =>
        SemanticsIds.dayListScopeCalendarYear,
    };
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // The card's own line (D2), pinned under the header in every mode and
    // free to wrap: it is what says which card the sheet stands for.
    final caption = FormCaption(
      text: widget.list.subtitle,
      padding: const EdgeInsets.fromLTRB(
        RowMetrics.groupInset,
        0,
        RowMetrics.groupInset,
        FormMetrics.headerCaptionBottomPadding,
      ),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        _buildHeader(l10n),
        // A partner's category says whose it is first, as its card does;
        // spoken only, since the rows below already draw their look.
        if (_ofPartner)
          Semantics(
            container: true,
            label: '${widget.partnerLook.label(l10n)}\n${widget.list.subtitle}',
            excludeSemantics: true,
            child: caption,
          )
        else
          caption,
        FormChipRow(
          indented: false,
          chips: [
            for (final mode in AgendaDayListMode.values)
              FormChip(
                label: _modeLabel(l10n, mode),
                selected: _mode == mode,
                onTap: () => _selectMode(mode),
                identifier: _modeIdentifier(mode),
              ),
          ],
        ),
        Expanded(
          child: Semantics(
            container: true,
            identifier: SemanticsIds.dayListBody,
            // The keyboard inset is read under its own builder, so a frame of
            // the keyboard's dismissal re-lays the body out without
            // rebuilding the chrome above it.
            child: Builder(
              builder: (context) {
                final viewInsets = MediaQuery.viewInsetsOf(context).bottom;
                final viewPadding = MediaQuery.viewPaddingOf(context).bottom;
                return _buildBody(
                  l10n,
                  viewInsets > viewPadding ? viewInsets : viewPadding,
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  /// One leading icon, replaced and never joined (D5): the ✕ that pops null,
  /// or — while a year tile has drilled into a month — the ← back to the
  /// tiles, which is navigation inside the sheet and pops nothing.
  Widget _buildHeader(AppLocalizations l10n) {
    final showsBack = _showsBack;
    return FormSheetHeader(
      leadingIcon: showsBack ? Icons.arrow_back_rounded : Icons.close_rounded,
      leadingTooltip: showsBack ? l10n.dayListBackToYear : l10n.cancel,
      onLeading: showsBack ? _backToYear : () => Navigator.pop(context),
      leadingIdentifier: showsBack
          ? SemanticsIds.dayListBack
          : SemanticsIds.dayListClose,
      title: widget.list.title,
      // A row tap pops with its day and the pencil pops the edit intent:
      // nothing to confirm, so the trailing slot stays empty — with the
      // inset the two fillers this sheet copies pass beside theirs. No
      // hairline either: the caption and the chips sit between the header
      // and the scrolling body, and a rule under the title read as stray.
      trailing: const SizedBox.shrink(),
      trailingInset: FormMetrics.headerActionInset,
    );
  }

  Widget _buildBody(AppLocalizations l10n, double bottomClearance) {
    final rows = AgendaDayListRowBuilder(
      rows: _rows,
      today: widget.today,
      onEntryTap: (entry) => _popDay(entry.day),
      onEntryEdit: _popEdit,
      partnerLook: widget.partnerLook,
    );
    switch (_mode) {
      case AgendaDayListMode.list:
        final padding = EdgeInsets.fromLTRB(
          RowMetrics.groupInset,
          FormMetrics.bodyTop,
          RowMetrics.groupInset,
          FormMetrics.bodyBottom + bottomClearance,
        );
        if (_rows.isEmpty) {
          return ListView(
            padding: padding,
            children: [
              FormCaption(
                text: l10n.dayListEmptyRange,
                padding: FormMetrics.groupCaptionPadding,
              ),
            ],
          );
        }
        return ListView.builder(
          padding: padding,
          itemCount: _rows.length,
          itemBuilder: rows.build,
        );
      case AgendaDayListMode.month:
        final selected = _selectedDay;
        // With a day picked the rows are its entries alone (`_recompute`
        // groups by day only for the whole month), so the day's own read
        // row — the one carrying "Whole month" — is built in front of them
        // here, from the bucket's counts.
        final leadingRows = selected == null ? 0 : 1;
        return CustomScrollView(
          controller: _monthScroll,
          slivers: [
            SliverToBoxAdapter(child: _buildMonthNav(l10n)),
            SliverToBoxAdapter(child: _buildMonthGrid()),
            SliverPadding(
              // The group gap above the first group: the grid's last row of
              // cells ends flush, and a rounded group straight under it
              // read as part of the grid.
              padding: const EdgeInsets.fromLTRB(
                RowMetrics.groupInset,
                RowMetrics.groupGap,
                RowMetrics.groupInset,
                0,
              ),
              sliver: _rows.isEmpty
                  ? SliverToBoxAdapter(
                      child: FormCaption(
                        text: l10n.dayListEmptyMonth,
                        padding: FormMetrics.groupCaptionPadding,
                      ),
                    )
                  : SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) => selected != null && index == 0
                            ? _buildPickedDayRow(context, l10n, rows, selected)
                            : rows.build(context, index - leadingRows),
                        childCount: _rows.length + leadingRows,
                      ),
                    ),
            ),
            SliverToBoxAdapter(
              child: SizedBox(height: FormMetrics.bodyBottom + bottomClearance),
            ),
          ],
        );
      case AgendaDayListMode.year:
        return _buildYearBody(l10n, bottomClearance);
    }
  }

  /// The picked day's head in month mode: its read row with "Whole month" as
  /// the second target (D3), above its entries.
  Widget _buildPickedDayRow(
    BuildContext context,
    AppLocalizations l10n,
    AgendaDayListRowBuilder rows,
    DateTime day,
  ) {
    final kept = _monthBucket.keptCountForDay(day);
    return FormRowShell(
      first: true,
      last: false,
      child: rows.readRow(
        context,
        day: day,
        kept: kept,
        missed: _monthBucket.countForDay(day) - kept,
        trailingButton: FormTrailingButton(
          icon: Icons.close_rounded,
          tooltip: l10n.dayListWholeMonth,
          identifier: SemanticsIds.dayListWholeMonth,
          onPressed: () => _toggleSelectedDay(day),
        ),
      ),
    );
  }

  Widget _buildMonthNav(AppLocalizations l10n) {
    final order = AgendaMonthStore.monthOrder(_month);
    final todayMonth = AgendaMonthStore.monthOf(widget.today);
    return AgendaPeriodNav(
      title: AgendaListView.monthLabel(l10n.localeName, _month, withYear: true),
      month: _month,
      subtitle: agendaDayListCountLabel(
        l10n,
        _monthBucket.keptCount,
        _monthBucket.count - _monthBucket.keptCount,
      ),
      previousTooltip: l10n.dayListPreviousMonth,
      nextTooltip: l10n.dayListNextMonth,
      todayTooltip: l10n.dayListJumpToToday,
      titleTooltip: l10n.monthYearPickerTitle,
      onTitleTap: (_) => _pickDate(),
      onPrevious: order > AgendaMonthStore.monthOrder(_firstMonth)
          ? () => _goToMonth(DateTime.utc(_month.year, _month.month - 1, 1))
          : null,
      onNext: order < AgendaMonthStore.monthOrder(_lastMonth)
          ? () => _goToMonth(DateTime.utc(_month.year, _month.month + 1, 1))
          : null,
      onToday: order == AgendaMonthStore.monthOrder(todayMonth)
          ? null
          : () => _goToMonth(todayMonth),
      previousIdentifier: SemanticsIds.dayListNavPrevious,
      nextIdentifier: SemanticsIds.dayListNavNext,
      todayIdentifier: SemanticsIds.dayListNavToday,
      titleIdentifier: SemanticsIds.dayListNavTitle,
    );
  }

  Widget _buildMonthGrid() {
    return AgendaMonthGrid(
      month: _month,
      firstDay: _firstMonth,
      lastDay: DateTime.utc(_lastMonth.year, _lastMonth.month + 1, 0),
      today: widget.today,
      selectedDay: _selectedDay,
      appearance: widget.appearance,
      hasEntry: _store.hasEntry,
      barsFor: (day) => _store.barsFor(day)?[day.day],
      onDaySelected: _toggleSelectedDay,
      onPageChanged: _goToMonth,
    );
  }

  Widget _buildYearBody(AppLocalizations l10n, double bottomClearance) {
    final padding = EdgeInsets.fromLTRB(
      RowMetrics.groupInset,
      0,
      RowMetrics.groupInset,
      FormMetrics.bodyBottom + bottomClearance,
    );
    // The sheet's ground is `pageGround`; the tiles sit one tone off it as
    // the overview's do.
    final tileBackground = Theme.of(context).colorScheme.rowGroup;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FormChipRow(
          indented: false,
          chips: [
            for (final scope in AgendaDayListYearScope.values)
              FormChip(
                label: _yearScopeLabel(l10n, scope),
                selected: _yearScope == scope,
                onTap: () => _selectYearScope(scope),
                identifier: _yearScopeIdentifier(scope),
              ),
          ],
        ),
        if (_yearScope == AgendaDayListYearScope.upcoming)
          Expanded(
            child: AgendaYearGrid(
              tiles: _windowTiles,
              color: widget.list.color,
              appearance: widget.appearance,
              today: widget.today,
              onOpenMonth: _openMonthFromYear,
              padding: padding,
              tileBackground: tileBackground,
            ),
          )
        else ...[
          AgendaPeriodNav(
            title: '$_year',
            subtitle: agendaDayListCountLabel(l10n, _yearKept, _yearMissed),
            previousTooltip: l10n.datePickerPreviousYear,
            nextTooltip: l10n.datePickerNextYear,
            todayTooltip: l10n.dayListScopeThisYear,
            titleTooltip: l10n.monthYearPickerTitle,
            onTitleTap: (_) => _pickDate(),
            onPrevious: _year > _years.first
                ? () => _goToYear(_year - 1)
                : null,
            onNext: _year < _years.last ? () => _goToYear(_year + 1) : null,
            onToday: _year == widget.today.year
                ? null
                : () => _goToYear(widget.today.year),
            previousIdentifier: SemanticsIds.dayListNavPrevious,
            nextIdentifier: SemanticsIds.dayListNavNext,
            todayIdentifier: SemanticsIds.dayListNavToday,
            titleIdentifier: SemanticsIds.dayListNavTitle,
          ),
          Expanded(
            child: AgendaYearPager(
              controller: _yearPager,
              firstYear: _years.first,
              lastYear: _years.last,
              tilesFor: _tilesFor,
              color: widget.list.color,
              appearance: widget.appearance,
              today: widget.today,
              onOpenMonth: _openMonthFromYear,
              onYearChanged: _onYearPaged,
              padding: padding,
              tileBackground: tileBackground,
              highlightMonth: _highlightMonth,
              highlightToken: _highlightToken,
            ),
          ),
        ],
      ],
    );
  }
}
