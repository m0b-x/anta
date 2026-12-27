part of '../calendar_page.dart';

/// The grid's day resolvers — bars, rail marks and cell tints — memoized
/// per input, and the per-day memo of what they resolved.
mixin _CalendarResolvers on _CalendarViewBase {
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
      _titlesResolver = MacLayout.active
          ? DayTitlesResolver.defaults(
              l10n,
              missedDisplay: missed,
              showHolidays: layers.holidays,
              showFasting: layers.fasting,
              showMoney: layers.money,
              partner: _partnerLook,
            )
          : null;
      _barsL10n = l10n;
      _barsMissedDisplay = missed;
      _barsRailActive = railActive;
      _barsLayers = layers;
      _barsPartner = partner;
    }
    return _barsResolver!;
  }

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
    _titlesOutputCache.clear();
    _titleCells.clear();
  }

  void _evictColdResolverOutputs(DateTime focusedDay) {
    final (start, endExclusive) = CalendarBloc.dayCacheWindowFor(focusedDay);
    bool cold(DateTime day, Object? _) =>
        day.isBefore(start) || !day.isBefore(endExclusive);
    _barsOutputCache.removeWhere(cold);
    _tintOutputCache.removeWhere(cold);
    _railOutputCache.removeWhere(cold);
    _titlesOutputCache.removeWhere(cold);
    _titleCells.removeWhere((at, _) => cold(at.day, null));
  }
}
