part of '../calendar_overview_page.dart';

/// What narrows the page and where each choice is kept: the search, the
/// period and its steps, the list options, the filter and the saved views.
mixin _OverviewControls on _OverviewLinkedDate {
  /// Typing waits out the debounce; clearing applies at once, as the clear
  /// button promises.
  void _onQueryChanged(String raw) {
    _searchDebounce?.cancel();
    _unappliedQuery = raw;
    if (raw.isEmpty) {
      _applyQuery(raw);
      return;
    }
    _searchDebounce = Timer(
      OverviewListMetrics.searchDebounce,
      () => _applyQuery(raw),
    );
  }

  /// A query that parses to the one applied changes nothing — a trailing
  /// space, a letter's case.
  void _applyQuery(String raw) {
    if (!mounted) return;
    final previous = _query;
    _setQuery(raw);
    if (_query == previous) return;
    _rebuild();
    _land();
  }

  void _setQuery(String raw) {
    _unappliedQuery = null;
    _query = EventSearchQuery.parse(raw, localeName: _l10n?.localeName ?? '');
  }

  /// The Period menu's pick, live in every mode (D13 · A). A preset applies at
  /// once; Custom range… asks the Dates sheet for a span, seeded with the one
  /// shown, and changes nothing — the mode included — when it is cancelled.
  /// A period is the list's unit, so a pick outside the list opens the list
  /// on it; This year in year mode only pages to this year, which the tiles
  /// already show as a period.
  Future<void> _selectPeriod(OverviewPeriodChoice choice) async {
    final OverviewPeriod period;
    if (choice != OverviewPeriodChoice.custom) {
      period = OverviewPeriod.fromChoice(
        choice,
        today: _today,
        weekStart: _appearance.weekStart,
      );
    } else {
      final picked = await _pickRange();
      if (picked == null) return;
      period = picked;
    }
    final keepsMode =
        _mode == AgendaDayListMode.list ||
        (_mode == AgendaDayListMode.year &&
            choice == OverviewPeriodChoice.thisYear);
    if (keepsMode) {
      _setPeriod(period);
    } else {
      _listPeriod(period);
    }
  }

  /// The Dates sheet's range mode, seeded with the span shown; null when it
  /// is cancelled, already open, or the page has gone.
  Future<OverviewCustomPeriod?> _pickRange() async {
    if (_pickerOpen) return null;
    _pickerOpen = true;
    try {
      _blur();
      final picked = await CalendarDatePickerSheet.pickRange(
        context,
        initialRange: _shownPeriod.resolve(today: _today, yearBounds: _years),
        firstDate: DateTime.utc(_years.first, 1, 1),
        lastDate: DateTime.utc(_years.last, 12, 31),
        appearance: _appearance,
      );
      if (picked == null || !mounted) return null;
      return OverviewCustomPeriod(picked.start, picked.end);
    } finally {
      _pickerOpen = false;
    }
  }

  /// The nav's title in every mode (D19 · A): the Period menu, anchored to
  /// the title, its pick taken as [_selectPeriod] takes any.
  Future<void> _openPeriodMenu(BuildContext anchor) async {
    final l10n = AppLocalizations.of(context)!;
    _blur();
    final choice = await showFormMenu<OverviewPeriodChoice>(
      anchor,
      items: [
        for (final choice in OverviewPeriodChoice.values)
          FormMenuItem(
            value: choice,
            label: _periodLabel(l10n, choice),
            icon: _periodIcon(choice),
            identifier: _periodId(choice),
          ),
      ],
      selected: _shownPeriod.menuChoice(today: _today),
      menuWidth: FormMetrics.menuWidth,
      alignment: FormMenuAlignment.center,
    );
    if (choice == null || !mounted) return;
    await _selectPeriod(choice);
  }

  /// The list nav's neighbour of [_period] one step [direction] away, or
  /// null where its chevron is disabled.
  OverviewPeriod? _steppedPeriod(int direction) =>
      _period.stepped(direction: direction, today: _today, yearBounds: _years);

  /// A chevron of the list nav (D15a): a look at the neighbouring span,
  /// never persisted and never the home (D15c), landing as a pick does. A
  /// step back onto the home's own span is the home again (review 5), so the
  /// Period menu checks the preset, Today disables and a saved view matches.
  void _step(int direction) {
    final stepped = _steppedPeriod(direction);
    if (stepped == null) return;
    final home = _home.resolve(today: _today, yearBounds: _years);
    final span = stepped.resolve(today: _today, yearBounds: _years);
    final period = span == home ? _home : stepped;
    _click();
    setState(() {
      _period = period;
      _year = _firstYearOf(period);
      _recompute();
    });
    _land();
    _showLinked();
  }

  /// The list nav's Today slot (D15b): back to the period as picked — and
  /// the linked pages home with it (D22). The home is an arrival: a month
  /// picked as the home moves no date.
  void _goHome() {
    _click();
    _linkedDate.wentHome();
    setState(() {
      _period = _home;
      _year = _firstYearOf(_home);
      _recompute();
    });
    _land();
    _showLinked(arrival: true);
  }

  /// Turns the page to the list on [period] in one rebuild and one landing —
  /// [_selectMode] then [_setPeriod] would resolve and land twice — and keeps
  /// both the mode and the period for the next visit.
  void _listPeriod(OverviewPeriod period) {
    setState(() {
      _mode = AgendaDayListMode.list;
      _cameFromYear = false;
      _period = _home = period;
      _year = _firstYearOf(period);
      _selectedDay = null;
      _recompute();
    });
    _land();
    _showLinked();
    unawaited(_persistMode(AgendaDayListMode.list));
    unawaited(_persistPeriod(period));
  }

  /// Lists [period], landing per D7, and persists it — a preset is kept for
  /// the next visit, a custom span clears what was kept. Year mode jumps to the
  /// period's first year, resolved before the frame; the jump lands on the
  /// year already set, so the scroll's report of it leaves the period alone.
  /// A pick of the period already shown is still persisted: scrolling the
  /// years changes the period without writing it, so "This year" picked
  /// after scrolling back to this year is a choice the next visit must see
  /// (review 1).
  void _setPeriod(OverviewPeriod period) {
    _home = period;
    if (period == _period) {
      // The Today slot reads the home, which may just have moved.
      setState(() {});
      // The years' scroll sets the period from the year at its top, so it can
      // sit well inside the section the pick names: the pick still has to
      // bring that year's header back up, or nothing on the page does.
      if (_mode == AgendaDayListMode.year) {
        _yearScroll.jumpToYear(_firstYearOf(period));
      }
      _showLinked();
      unawaited(_persistPeriod(period));
      return;
    }
    final inYear = _mode == AgendaDayListMode.year;
    setState(() {
      _period = period;
      _year = _firstYearOf(period);
      if (inYear) _resolveYear(_year);
      _recompute();
    });
    if (inYear) _yearScroll.jumpToYear(_year);
    _land();
    _showLinked();
    unawaited(_persistPeriod(period));
  }

  Future<void> _persistPeriod(OverviewPeriod period) async {
    final settings = await SettingsService.getInstance();
    await settings.setCalendarOverviewPeriod(period, today: _today);
  }

  /// What the title's Period menu checks: the year of the page in Year and
  /// Month mode — a span stepped to in the list is no period of a month's
  /// nav — and the list's period in List mode.
  OverviewPeriod get _shownPeriod => switch (_mode) {
    AgendaDayListMode.year => OverviewYearPeriod(_year),
    AgendaDayListMode.month => OverviewYearPeriod(_month.year),
    AgendaDayListMode.list => _period,
  };

  /// What the switch to the Report hands it, for the visit (D35): Month
  /// mode's month, not its year (D36.8), unless the two share a period
  /// through a link, which the Report then follows on its own scale (D26);
  /// and the Report's own list — a held list as it stands, otherwise
  /// [CategoryAllowlist.forReportOfHidden] the hidden set, never a list
  /// that speaks of a partner's part, which the Report would read as every
  /// category of mine. No list when the two share a filter, since the
  /// Report counts its group's (D26). Outside a filter group, while no
  /// category is known and the hidden set holds anything, the Overview
  /// cannot say its list, and the switch hands no look at all: a period
  /// alone would open the Report on it under a list the Overview does not
  /// show. A look with neither part is no look either, and the Report then
  /// opens on its own.
  ReportLook? get _reportLook {
    const overview = CalendarViewPage.overview;
    const report = CalendarViewPage.report;
    final sharesFilter = CalendarLinks.sameFilterGroup(overview, report);
    final categoryIds = sharesFilter
        ? null
        : _heldList ??
              CategoryAllowlist.forReportOfHidden(_filter.hiddenCategoryIds);
    if (!sharesFilter && categoryIds == null) return null;
    final period = CalendarLinks.samePeriodGroup(overview, report)
        ? null
        : _mode == AgendaDayListMode.month
        ? OverviewMonthPeriod(_month.year, _month.month)
        : _shownPeriod;
    if (period == null && categoryIds == null) return null;
    return (period: period, categoryIds: categoryIds);
  }

  /// The ⋮ menu's List options. It speaks no list, so unlike the Filter
  /// button it never waits for the catalogue. It does wait for the first
  /// settings read — a switch flipped before it would store the defaults'
  /// other three options over the stored ones — and while the Filters sheet
  /// holds [_sheetGuard] on its way up ([_openFilter]), or it would open
  /// under that sheet.
  void _openOptions() {
    if (!_settingsLoaded || _sheetGuard.isOpen) return;
    _blur();
    unawaited(
      OverviewOptionsSheet.show(
        context,
        initial: _options,
        mode: _mode,
        onChanged: _setOptions,
        missedOnly: _filter.missedOnly,
      ),
    );
  }

  /// The options sheet's live writes. Order and Rows re-present the list and
  /// land it anew (D7); the two day-fact layers widen or narrow the rows
  /// shown and keep the list on its row — a fact re-presents nothing (layers
  /// record §4.8). All four are kept for the next visit.
  void _setOptions(OverviewListOptions next) {
    if (!mounted) return;
    final previous = _options;
    final represented =
        next.order != previous.order || next.rows != previous.rows;
    final layered =
        next.showHolidays != previous.showHolidays ||
        next.showFasting != previous.showFasting;
    final anchor = represented ? null : _anchorOfList();
    setState(() {
      _options = next;
      _layersMoved(previous, next);
      _recompute();
    });
    if (represented) {
      _land();
    } else if (anchor != null) {
      _aimList(anchor);
    }
    if (represented || layered) unawaited(_persistOptions(next));
  }

  /// Drops what was folded under [previous]'s layers once [next] holds
  /// others — every way the options change, a switch or a saved view, so no
  /// mode draws marks of the switches before. The month grid's marks read
  /// both layers (D9), and Missed only, which [_setFilter] answers for. The
  /// year tiles read Holidays alone, and go stale as under a new query
  /// whatever the mode shown, or a later switch to Year would draw tiles
  /// folded before the flip.
  void _layersMoved(OverviewListOptions previous, OverviewListOptions next) {
    final holidaysMoved = next.showHolidays != previous.showHolidays;
    if (holidaysMoved || next.showFasting != previous.showFasting) {
      _monthMarks.clear();
    }
    if (holidaysMoved) _staleTilesKeepingNear();
  }

  Future<void> _persistOptions(OverviewListOptions options) async {
    final settings = await SettingsService.getInstance();
    await settings.setCalendarOverviewListOptions(options);
  }

  /// The Calendar's Filters sheet in the Overview's scope (D6, D27): the
  /// narrowing axes, Missed only among them, and no Also show. Its answer
  /// sets the whole filter through [_setFilter], as a saved view does. It
  /// waits while a list is held for the catalogue, as its button does
  /// (§4.5).
  ///
  /// [_sheetGuard] is held from the tap, across the saved filters' bounded
  /// wait before the route as well, as the Calendar holds its own: Saved
  /// views, List options or a row tapped in that wait would otherwise open a
  /// sheet under this one. What the bloc emitted meanwhile was parked
  /// ([_onStateChanged]) and is adopted at the end, as after a row's trip.
  Future<void> _openFilter() async {
    if (!_settingsLoaded ||
        _shownList == null ||
        _heldList != null ||
        _pickerOpen) {
      return;
    }
    _pickerOpen = true;
    final CalendarGridFilters? picked;
    try {
      _blur();
      picked = await _sheetGuard.run<CalendarGridFilters?>(
        () => CalendarFilterSheet.show(
          context,
          filters: _filter,
          scope: CalendarFilterScope.overview,
          partnerLook: _partnerLook,
          chipRows: _appearance.savedFilterChipRows,
        ),
      );
    } finally {
      _pickerOpen = false;
    }
    if (!mounted) return;
    final settled = !_covered && !_sheetGuard.isOpen;
    final pending = settled ? _pendingState : null;
    if (pending != null) {
      _pendingState = null;
      _adopt(pending);
    }
    if (picked != null) {
      final missedOnly = _filter.missedOnly;
      if (_setFilter(picked)) {
        _rebuild();
      } else if (_filter.missedOnly != missedOnly) {
        _missedOnlyMoved();
      }
    }
    if (settled) _arriveLinked();
  }

  /// Missed only alone narrows the rows the store already holds: the cheap
  /// recompute, the list kept on its row, as the options sheet's switch ran
  /// it before the filter took it over. The year tiles and the narrowed list
  /// do not read it.
  void _missedOnlyMoved() {
    final anchor = _anchorOfList();
    setState(_recompute);
    if (anchor != null) _aimList(anchor);
  }

  /// How an allowlist reaches the filter — a saved view applied, a digest's
  /// look served, the old list read after the upgrade. Its hidden set is
  /// [CategoryAllowlist.hiddenOf] the list at this moment's catalogue (D9:
  /// converted once, so a category made later shows), beside [otherAxes] —
  /// the filter's own when null — and set through [_setFilter].
  ///
  /// While no category is known the list is held instead ([_heldList]): the
  /// scan narrows by it as it always did, nothing is stored, and [_take]
  /// converts it once the catalogue arrives — never a frame of unfiltered
  /// rows, never a denylist made from an empty catalogue. [oldList] marks a
  /// list held as the old list of the first read ([_heldListIsOld]); any
  /// other list clears the mark.
  bool _takeList(
    Set<String> list, {
    CalendarGridFilters? otherAxes,
    bool storeAlways = false,
    bool oldList = false,
  }) {
    final hidden = CategoryAllowlist.hiddenOf(list);
    return _setFilter(
      (otherAxes ?? _filter).copyWith(hiddenCategoryIds: hidden ?? const {}),
      held: hidden == null ? list : null,
      storeAlways: storeAlways,
      oldList: oldList,
    );
  }

  /// The one way the page's filter is set: [filter]'s narrowing axes, Missed
  /// only among them (D34), with [held] standing in for the hidden set while
  /// no category is known. The filter is stored when what its row keeps
  /// changed, or always with [storeAlways] — never while a list is held —
  /// and the settings' edit picks the row from the stored links
  /// ([_persistFilter]): the Overview's own keeps no Missed only (D28); in
  /// the Calendar's filter group the Calendar's row takes the axes, Missed
  /// only included, so a change of Missed only alone is stored there too.
  /// [oldList] with no list held is the old list converted, which only ever
  /// writes the Overview's own row. Only a stored change counts in
  /// [_filterChanges], which makes a return leave alone the row another page
  /// wrote: while the page owns its filter Missed only is not stored, and a
  /// toggle of it during the return's read must not keep that row out.
  ///
  /// Answers whether what the scan narrows by changed, which marks the store
  /// stale and asks for [_rebuild]. Missed only alone narrows the rows the
  /// store already holds, so the caller that can toggle it alone recomputes
  /// ([_missedOnlyMoved]).
  bool _setFilter(
    CalendarGridFilters filter, {
    Set<String>? held,
    bool storeAlways = false,
    bool oldList = false,
  }) {
    final next = filter.narrowingAxes;
    final narrows =
        next.overviewStored != _filter.overviewStored ||
        !setEquals(held, _heldList);
    final missedMoved = next.missedOnly != _filter.missedOnly;
    final followsCalendar = _followsCalendar;
    final storedMoved = narrows || (followsCalendar && missedMoved);
    _heldList = held;
    _heldListIsOld = held != null && oldList;
    _filter = next;
    if (storedMoved) _filterChanges++;
    if (narrows) _filterMoved();
    // The month grid's marks hide both layers under Missed only (D9).
    if (missedMoved) _monthMarks.clear();
    if (held == null && (storedMoved || storeAlways)) {
      _persistFilter(next, convertsOldList: oldList);
    }
    return narrows;
  }

  /// Whether the links put the page in the Calendar's filter group, whose
  /// filter is the Calendar's row (§4.2). Read from [CalendarLinks], which
  /// every settings read of the page configures before it takes a filter,
  /// for what the page holds in memory — whether Missed only counts as
  /// stored, whether a held old list is dropped; the row a write lands in
  /// is the stored links' to say ([_persistFilter]).
  bool get _followsCalendar =>
      CalendarLinks.filterOwnerOf(CalendarViewPage.overview) ==
      CalendarViewPage.calendar;

  /// Takes the filter a settings read found stored — a row another calendar
  /// page wrote while this one was covered included, a second Overview or a
  /// linked page's pick (§4.8 of `docs/calendar-linked-views-roadmap.md`) —
  /// unless a list is held for the catalogue, which no read drops. The
  /// Overview's own row keeps no Missed only (D28), so the page's own
  /// stands; the Calendar's, read while [followsCalendar], keeps it, and its
  /// Missed only is taken with the rest. Answers whether it changed.
  bool _takeStored(
    CalendarGridFilters stored, {
    required bool followsCalendar,
  }) {
    final next = followsCalendar
        ? stored.narrowingAxes
        : stored.narrowingAxes.copyWith(missedOnly: _filter.missedOnly);
    if (_heldList != null || next == _filter) return false;
    final narrows = next.overviewStored != _filter.overviewStored;
    final missedMoved = next.missedOnly != _filter.missedOnly;
    _filter = next;
    if (narrows) _filterMoved();
    if (missedMoved) _monthMarks.clear();
    return true;
  }

  /// A new filter re-derives [_shownList] and the labels, and the store
  /// built under the old one goes.
  void _filterMoved() {
    _categoryRevision = null;
    _refreshCategoryLabels();
    _storeStale = true;
  }

  /// Stores [filter] behind the page's earlier filter writes
  /// ([_filterWrites]), so they land in the order they were made and a
  /// return can wait for the last of them, through the settings' one edit
  /// ([SettingsService.setFilterGroupOverviewFilters]), which reads the
  /// stored links for the row — never the facade, whose links can be a link
  /// edit behind, and never the page's copy of the row. A write that landed
  /// on the Calendar's row hands the filter as written to the app-wide
  /// bloc, so a Calendar under this page is already right when revealed;
  /// one that threw is owed ([_owedFilter]) and dispatches nothing.
  ///
  /// [convertsOldList] writes only the Overview's own row (§4.4): met by
  /// the Calendar's group, the converted list is dropped unstored and the
  /// page takes the Calendar's row, unless its filter changed since.
  void _persistFilter(
    CalendarGridFilters filter, {
    bool convertsOldList = false,
  }) {
    final bloc = context.read<CalendarBloc>();
    final changes = _filterChanges;
    final queued = ++_filterWritesQueued;
    _owedFilter = null;
    final write = _filterWrites.then((_) async {
      try {
        final settings = await SettingsService.getInstance();
        final answer = await settings.setFilterGroupOverviewFilters(
          filter,
          ownRowOnly: convertsOldList,
        );
        if (answer.owner != CalendarViewPage.calendar) return;
        if (!convertsOldList) {
          bloc.add(ChangeCalendarFilters(filters: answer.filters));
        } else if (mounted &&
            changes == _filterChanges &&
            _takeStored(answer.filters, followsCalendar: true) &&
            !_covered) {
          _rebuild();
        }
      } catch (_) {
        if (queued == _filterWritesQueued) {
          _owedFilter = (filter: filter, convertsOldList: convertsOldList);
        }
        rethrow;
      }
    });
    _filterWrites = write.then<void>(
      (_) {},
      onError: (Object e, StackTrace st) {
        debugPrint('[CalendarOverviewPage] filter owed: $e\n$st');
      },
    );
  }

  /// The saved views sheet over the list as shown — year mode's year is the
  /// period there, as the Period menu reads it. Rebuilt on return so the bar
  /// button follows a save, a rename or a delete made inside. It waits while
  /// the Filters sheet holds [_sheetGuard] on its way up ([_openFilter]).
  Future<void> _openViews() async {
    final shown = _shownList;
    if (shown == null || !_settingsLoaded || _sheetGuard.isOpen) return;
    _blur();
    // A page left open across midnight would save and update through
    // yesterday's clock — This year stored as last year's number, since the
    // period the sheet writes is the one this page is holding. The resume
    // path's refresh, taken again at the press.
    if (_refreshToday()) {
      _storeStale = true;
      _rebuild();
    }
    await OverviewViewSheet.show(
      context,
      current: OverviewView(
        id: '',
        name: '',
        period: _shownPeriod,
        options: _options,
        categoryIds: shown,
        otherAxes: OverviewView.axesOf(_filter),
      ),
      today: _today,
      weekStart: _appearance.weekStart,
      onApply: _applyView,
    );
    // A save, a rename or a delete inside changes what the list matches.
    if (mounted) setState(_foldNav);
  }

  /// Applies [view] as the picks it holds would (D17c · A): the list on its
  /// period — which becomes the nav's home — with its options and its
  /// filter (its list's hidden set and its other axes, Missed only included:
  /// the whole filter), each persisted as its own pick persists, a custom
  /// span clearing the period key per D4. The query stays as typed.
  void _applyView(OverviewView view) {
    if (!mounted) return;
    _listLook(
      period: view.periodOn(today: _today, weekStart: _appearance.weekStart),
      categoryIds: view.categoryIds,
      otherAxes: view.otherAxes,
      options: view.options,
    );
  }

  /// Serves — and clears — the look a digest's tap published through
  /// `AppNavigator.toCalendarOverviewLook` (D13): the list on its span with
  /// its allowlist's hidden set and no other axis, exactly what the digest
  /// counted. The filter and the mode persist as picks; the span is a look
  /// and writes nothing, so a period the user kept survives the tap.
  ///
  /// Held until the settings are in — their period and filter would
  /// otherwise land over the look — and served by the one overview the
  /// navigator collapsed onto or pushed.
  void _serveOverviewLook() {
    if (!mounted || !_settingsLoaded) return;
    final look = AppNavigator.pendingOverviewLook.value;
    if (look == null) return;
    final route = ModalRoute.of(context);
    if (route != null && !AppNavigator.servesOverviewLook(route)) return;
    // Cleared before it is acted on, so a page mounting later cannot replay
    // a trip already made.
    AppNavigator.pendingOverviewLook.value = null;
    // The tap's landing wins over a date moved elsewhere before it (D25):
    // the arrival is taken here and not acted on, so the return that follows
    // a collapse finds nothing new to adopt.
    _linkedDate.arrive();
    _listLook(
      period: OverviewCustomPeriod(look.start, look.end),
      categoryIds: look.categoryIds,
    );
  }

  /// Turns the page to the list on [period] under the filter of
  /// [categoryIds] and [otherAxes] in one rebuild and one landing — the
  /// shared body of a saved view and a digest's look.
  ///
  /// With [options] it is a view, applied as its picks would be: the options
  /// taken, and the period persisted too, a custom span clearing its key per
  /// D4. Without, it is a look: it lands on exactly what the digest counted,
  /// so a typed query and every other axis, Missed only among them, are
  /// dropped, while Order and Rows stay the user's and the period key is left
  /// alone.
  void _listLook({
    required OverviewPeriod period,
    required Set<String> categoryIds,
    CalendarGridFilters otherAxes = CalendarGridFilters.none,
    OverviewListOptions? options,
  }) {
    final isView = options != null;
    final next = options ?? _options;
    final queryDropped =
        !isView && (_query.isNotEmpty || _searchController.text.isNotEmpty);
    if (queryDropped) {
      _searchDebounce?.cancel();
      _searchController.clear();
      _setQuery('');
    }
    final previous = _options;
    var filterChanged = false;
    setState(() {
      _mode = AgendaDayListMode.list;
      _cameFromYear = false;
      _period = _home = period;
      _year = _firstYearOf(period);
      _selectedDay = null;
      _options = next;
      _layersMoved(previous, next);
      filterChanged = _takeList(categoryIds, otherAxes: otherAxes);
      if (!filterChanged) _recompute();
    });
    // The filter narrows what the store scans, so a new one rebuilds the
    // store as a category pick does, and a dropped query refilters as a
    // cleared field does; the landing below then wins over its anchor.
    if (filterChanged || queryDropped) _rebuild();
    _land();
    // A view on a week, a month or a year is a move; a digest's custom span
    // is loose and reports nothing (D25).
    _showLinked();
    unawaited(_persistMode(AgendaDayListMode.list));
    if (options != null) {
      unawaited(_persistPeriod(period));
      unawaited(_persistOptions(options));
    }
  }

  static String _periodLabel(
    AppLocalizations l10n,
    OverviewPeriodChoice choice,
  ) {
    return switch (choice) {
      OverviewPeriodChoice.thisWeek => l10n.overviewPeriodThisWeek,
      OverviewPeriodChoice.thisMonth => l10n.overviewPeriodThisMonth,
      OverviewPeriodChoice.thisYear => l10n.upcomingPeriodWholeYear,
      OverviewPeriodChoice.last12Months => l10n.overviewPeriodLast12Months,
      OverviewPeriodChoice.last90Days => l10n.overviewPeriodLast90Days,
      OverviewPeriodChoice.allTime => l10n.overviewPeriodAllTime,
      OverviewPeriodChoice.custom => l10n.upcomingPeriodCustom,
    };
  }

  static IconData _periodIcon(OverviewPeriodChoice choice) {
    return switch (choice) {
      OverviewPeriodChoice.thisWeek => Icons.view_week_rounded,
      OverviewPeriodChoice.thisMonth => Icons.calendar_view_month_rounded,
      OverviewPeriodChoice.thisYear => Icons.today_rounded,
      OverviewPeriodChoice.last12Months => Icons.history_rounded,
      OverviewPeriodChoice.last90Days => Icons.history_rounded,
      OverviewPeriodChoice.allTime => Icons.all_inclusive_rounded,
      OverviewPeriodChoice.custom => Icons.date_range_rounded,
    };
  }

  static String _periodId(OverviewPeriodChoice choice) {
    return switch (choice) {
      OverviewPeriodChoice.thisWeek => SemanticsIds.overviewPeriodThisWeek,
      OverviewPeriodChoice.thisMonth => SemanticsIds.overviewPeriodThisMonth,
      OverviewPeriodChoice.thisYear => SemanticsIds.overviewPeriodThisYear,
      OverviewPeriodChoice.last12Months =>
        SemanticsIds.overviewPeriodLast12Months,
      OverviewPeriodChoice.last90Days => SemanticsIds.overviewPeriodLast90Days,
      OverviewPeriodChoice.allTime => SemanticsIds.overviewPeriodAllTime,
      OverviewPeriodChoice.custom => SemanticsIds.overviewPeriodCustom,
    };
  }
}
