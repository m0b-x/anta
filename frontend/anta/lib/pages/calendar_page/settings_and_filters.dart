part of '../calendar_page.dart';

/// What the page reads when it opens and after a trip away — the settings
/// and the partner's look — and the grid filters: applied, replayed,
/// kept, and the two sheets that pick them.
mixin _CalendarFilters on _CalendarPrewarm {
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
      CalendarLinks.configure(loaded.links);
      if (restoring) {
        // What the store refused is on the grid still, and newer than what the
        // store holds.
        final bloc = context.read<CalendarBloc>();
        final stored = _FilterClaim.shownBy(bloc) ?? loaded.filters;
        // A change made while this read was out was made on the defaults, so
        // it is replayed field by field onto the stored set rather than
        // dropped or allowed to lose — the panel's `_replayOnto`, for the same
        // race.
        final restored = _filtersPicked
            ? _replayOnto(stored, picked: _pickedFilters)
            : stored;
        if (!restored.isEmpty || restored.panelShowsAll) {
          bloc.add(ChangeCalendarFilters(filters: restored));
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
      // The links may be new to this page — on a cold start they were not
      // read when it opened, and a row can change under a page that was
      // never covered — so it arrives again under them (§4.3): what an
      // alert's tap or the user moved it to is where the group starts. A
      // new first day of the week just taken is met there too.
      _arriveLinked();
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

  Future<void> _persistFilters(CalendarGridFilters filters) =>
      _FilterClaim.store(filters, context.read<CalendarBloc>());

  /// The Filters sheet on the filters as they are at the press. Whoever draws
  /// a control for it tracks less than the set, a count or whether the page
  /// has loaded, and a captured state would reach the sheet stale. [anchor] is
  /// the Mac's toolbar button or a chip, which the sheet hangs below; what has
  /// none there gets a panel.
  void _openCurrentFilters(BuildContext context, {BuildContext? anchor}) {
    final current = context.read<CalendarBloc>().state;
    if (current is! CalendarPageLoaded) return;
    unawaited(_openFilterSheet(_openerOf(context), current, anchor));
  }

  /// The saved filters, on the same terms.
  void _openCurrentPresets(BuildContext context, {BuildContext? anchor}) {
    final current = context.read<CalendarBloc>().state;
    if (current is! CalendarPageLoaded) return;
    unawaited(_openPresetSheet(_openerOf(context), current, anchor));
  }

  /// What a sheet asked for at [control] is opened from. On the phone that is
  /// the control: one in the bar hands its icon theme on, which gives the
  /// sheet's ✕ its colour. On the Mac it is the page: a narrower window takes
  /// the control away, and what the sheet answers is applied all the same.
  BuildContext _openerOf(BuildContext control) =>
      MacLayout.active ? context : control;

  Future<void> _openFilterSheet(
    BuildContext context,
    CalendarPageLoaded state,
    BuildContext? anchor,
  ) => _sheetGuard.run<void>(() => _filterSheetBody(context, state, anchor));

  Future<void> _filterSheetBody(
    BuildContext context,
    CalendarPageLoaded state,
    BuildContext? anchor,
  ) async {
    final filters = await CalendarFilterSheet.show(
      context,
      anchor: anchor,
      side: FormPopoverSide.below,
      filters: state.filters,
      partnerLook: _partnerLook,
      chipRows: _appearance.savedFilterChipRows,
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
    BuildContext? anchor,
  ) => _sheetGuard.run<void>(() => _presetSheetBody(context, state, anchor));

  Future<void> _presetSheetBody(
    BuildContext context,
    CalendarPageLoaded state,
    BuildContext? anchor,
  ) async {
    final picked = await FilterPresetSheet.show(
      context,
      anchor: anchor,
      side: FormPopoverSide.below,
      current: state.filters,
    );
    if (picked == null || !context.mounted) return;
    _applyFilters(context, picked);
  }
}

/// A filter change on its way to the store. On the Mac it is unsaved work until
/// the store has it: a quit writes what a small window keeps in the turn in
/// which it leaves, and would end the app over the write
/// (`docs/macos-calendar-forms.md`, F21 and F33).
///
/// No page holds it, for the filter stays on the grid when the page that chose
/// it goes. What the store refused is written again only over what it was
/// refused over and while the grid still shows it, so that it never replaces a
/// newer one: of another page, a linked view or a restored backup.
class _FilterClaim {
  _FilterClaim._(this._filters, this._bloc);

  /// The one that is unsaved work, null once it is stored or given up.
  static _FilterClaim? _newest;

  final CalendarGridFilters _filters;
  final CalendarBloc _bloc;
  final int _database = DatabaseLifecycle.identity.value;

  /// What the store held as it refused them, null where it could not say.
  CalendarGridFilters? _refusedOver;

  /// Their write while it is under way.
  Future<void>? _write;

  /// Takes them back out of the [UnsavedWorkRegistry].
  VoidCallback? _release;

  /// Writes [filters], which [bloc] has been told of.
  static Future<void> store(CalendarGridFilters filters, CalendarBloc bloc) {
    final claim = _FilterClaim._(filters, bloc);
    if (MacLayout.active && GetIt.I.isRegistered<UnsavedWorkRegistry>()) {
      _newest?._end();
      _newest = claim;
      claim._release = GetIt.I<UnsavedWorkRegistry>().registerHolder(
        () => claim._write ?? claim._run(claim._again),
        isWritten: () => !claim._isOwed,
      );
    }
    return claim._run(claim._once);
  }

  /// What [bloc] shows and the store does not have, null where there is none.
  static CalendarGridFilters? shownBy(CalendarBloc bloc) => switch (_newest) {
    final claim? when identical(claim._bloc, bloc) && claim._isOwed =>
      claim._filters,
    _ => null,
  };

  bool get _isItsDatabase => _database == DatabaseLifecycle.identity.value;

  bool get _isOwed =>
      _release != null &&
      _isItsDatabase &&
      switch (_bloc.state) {
        CalendarPageLoaded(:final filters) => filters == _filters,
        _ => false,
      };

  Future<void> _run(Future<void> Function() write) =>
      _write = write().whenComplete(() => _write = null);

  Future<void> _once() async {
    try {
      final settings = await SettingsService.getInstance();
      // A database switched to in the turn of the press is not the filter's.
      if (_isItsDatabase) await settings.setCalendarGridFilters(_filters);
    } catch (e) {
      // A preference that failed to save is not worth interrupting the user
      // over: the filter is already applied, it just will not survive a
      // restart. Only a quit that would lose it asks.
      debugPrint('[CalendarPage] Filter persist failed: $e');
      if (_isItsDatabase && _release != null) {
        return _readRefusedOver();
      }
    }
    _end();
  }

  Future<void> _readRefusedOver() async {
    try {
      final settings = await SettingsService.getInstance();
      final stored = await settings.getCalendarGridFilters();
      if (_isItsDatabase) _refusedOver = stored;
    } catch (e) {
      debugPrint('[CalendarPage] Stored filter not read: $e');
    }
  }

  Future<void> _again() async {
    if (!_isOwed) return _end();
    try {
      final settings = await SettingsService.getInstance();
      final stored = _refusedOver == null
          ? null
          : await settings.getCalendarGridFilters();
      if (!_isOwed || stored != _refusedOver) return _end();
      await settings.setCalendarGridFilters(_filters);
    } catch (e) {
      debugPrint('[CalendarPage] Filter persist failed again: $e');
      return;
    }
    _end();
  }

  void _end() {
    if (identical(_newest, this)) _newest = null;
    _release?.call();
    _release = null;
  }
}
