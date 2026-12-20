part of '../settings_service.dart';

const List<String> _calendarOverviewKeys = [
  ..._calendarAppearanceKeys,
  SettingsKeys.calendarOverviewCategories,
  SettingsKeys.calendarOverviewFilters,
  SettingsKeys.calendarOverviewMode,
  SettingsKeys.calendarOverviewPeriod,
  SettingsKeys.calendarOverviewOrder,
  SettingsKeys.calendarOverviewRows,
  SettingsKeys.calendarOverviewShowHolidays,
  SettingsKeys.calendarOverviewShowFasting,
  SettingsKeys.calendarFastingTraditions,
  SettingsKeys.calendarFastingAppearance,
  SettingsKeys.calendarFastingStyle,
  SettingsKeys.calendarFastingOrthodoxGreatFasts,
  SettingsKeys.calendarFastingSchedule,
  SettingsKeys.calendarFastingWeekdays,
  SettingsKeys.hapticFeedback,
  SettingsKeys.markdownCustomColors,
  SettingsKeys.shareEventLook,
  SettingsKeys.shareMarkMine,
  SettingsKeys.calendarViewLinks,
  SettingsKeys.calendarGridFilters,
];

const List<String> _calendarReportKeys = [
  ..._calendarAppearanceKeys,
  SettingsKeys.reportPeriod,
  SettingsKeys.reportCategoryIds,
  SettingsKeys.reportCards,
  SettingsKeys.hapticFeedback,
  SettingsKeys.markdownCustomColors,
  SettingsKeys.moneyCurrencySymbol,
  SettingsKeys.moneyCurrencySuffix,
  SettingsKeys.calendarViewLinks,
  ..._filterGroupKeys,
];

/// The rows a filter group's stored filter can be in (§4.2 of
/// `docs/calendar-linked-views-roadmap.md`): the Calendar's, the Overview's,
/// and the Overview's old allowlist, its filter while its row is absent.
const List<String> _filterGroupKeys = [
  SettingsKeys.calendarGridFilters,
  SettingsKeys.calendarOverviewFilters,
  SettingsKeys.calendarOverviewCategories,
];

/// The Overview's own filter row as it stores it; null only while the row
/// is absent, when the old list is still to be converted.
CalendarGridFilters? _decodeOverviewFilters(Map<String, String> values) =>
    switch (values[SettingsKeys.calendarOverviewFilters]) {
      null => null,
      final raw => CalendarGridFilters.decode(raw).overviewStored,
    };

/// The Overview's old allowlist, read for its one conversion alone.
Set<String> _decodeOverviewLegacyCategories(Map<String, String> values) =>
    UpcomingAgendaFilters.decodeCategories(
      values[SettingsKeys.calendarOverviewCategories] ?? '',
    );

/// The filter group the Report counts by under [links], or null while no
/// filter link joins it. The owner's row decodes as the owner's own read
/// does it: the Calendar's whole, the Overview's as it stores it.
ReportFilterGroup? _decodeReportFilterGroup(
  Map<String, String> values,
  CalendarViewLinks links,
) {
  const report = CalendarViewPage.report;
  if (links.filterGroupOf(report).length < 2) return null;
  return _filterGroupOf(links.filterOwnerOf(report), values);
}

/// The rows an edit of a filter group's filter reads: the links, which name
/// the group's owner, and every row its filter can be in.
const List<String> _filterGroupEditKeys = [
  SettingsKeys.calendarViewLinks,
  ..._filterGroupKeys,
];

/// The rows a link edit plans over ([CalendarLinkEdit.plan]): a filter
/// group edit's, and the Report's own list.
const List<String> _calendarLinkKeys = [
  ..._filterGroupEditKeys,
  SettingsKeys.reportCategoryIds,
];

/// [_calendarLinkKeys] decoded as each page's own read decodes its row.
({CalendarViewLinks links, CalendarLinkFilters filters}) _decodeLinkSettings(
  Map<String, String> values,
) => (
  links: CalendarViewLinks.decode(values[SettingsKeys.calendarViewLinks]),
  filters: (
    grid: CalendarGridFilters.decode(values[SettingsKeys.calendarGridFilters]),
    overview: _decodeOverviewFilters(values),
    overviewLegacy: _decodeOverviewLegacyCategories(values),
    report: UpcomingAgendaFilters.decodeCategories(
      values[SettingsKeys.reportCategoryIds] ?? '',
    ),
  ),
);

ReportFilterGroup _filterGroupOf(
  CalendarViewPage owner,
  Map<String, String> values,
) {
  if (owner == CalendarViewPage.calendar) {
    return (
      owner: owner,
      filters: CalendarGridFilters.decode(
        values[SettingsKeys.calendarGridFilters],
      ),
      legacyCategoryIds: const <String>{},
    );
  }
  return (
    owner: owner,
    filters: _decodeOverviewFilters(values),
    legacyCategoryIds: _decodeOverviewLegacyCategories(values),
  );
}

const List<String> _calendarChecksKeys = [
  ..._calendarAppearanceKeys,
  SettingsKeys.checksScale,
  SettingsKeys.hapticFeedback,
  SettingsKeys.calendarViewLinks,
];

/// The Checks page's stored scale; absent, or a name a later version wrote,
/// is the week (AX).
CheckScale _decodeChecksScale(String? raw) =>
    CheckScale.values.asNameMap()[raw] ?? CheckScale.week;

/// [OverviewPeriod.decode] with the report's own default, This month: that
/// decoder falls back to this year for an absent or unknown value, and the
/// report has no All time (D18), so either reads as this month here.
OverviewPeriod _decodeReportPeriod(
  String? raw, {
  required DateTime today,
  required CalendarWeekStart weekStart,
}) {
  final fallback = OverviewPeriod.thisMonth(today: today);
  if (raw == null) return fallback;
  final period = OverviewPeriod.decode(raw, today: today, weekStart: weekStart);
  return switch (period) {
    OverviewRollingPeriod(preset: OverviewRollingPreset.allTime) => fallback,
    OverviewYearPeriod() when period.encode(today: today) != raw => fallback,
    _ => period,
  };
}

// Calendar settings page - which sections are folded shut.
Set<String> _decodeCollapsedSections(String? raw) {
  if (raw == null || raw.isEmpty) return const {};
  final ids = <String>{};
  for (final part in raw.split(',')) {
    final id = part.trim();
    if (id.isNotEmpty) ids.add(id);
  }
  return ids;
}

/// The overview's and the report's own choices — categories, mode, period,
/// cards, list options — the Checks page's scale, the links between the
/// calendar's pages, with the recent icons and the settings pages' folded
/// sections.
mixin _OverviewAndReportSettings on _CalendarPageSettings {
  /// Everything the calendar overview page needs before it can paint, in one
  /// statement — the appearance through the same decoder the calendar page
  /// uses, the page's own settings, the haptic switch its jumps obey, the
  /// palette its detail sheets render descriptions in, and how a partner's
  /// events are drawn. The fasting settings come through the calendar
  /// page's decoders because the overview configures `FastingCalendar`
  /// itself: opened at launch or from a digest, it may run before the
  /// calendar page ever has; the links between the calendar's pages ride
  /// along for the same reason, for `CalendarLinks`. [today] (date-only,
  /// defaulting to the wall clock's) is what a stored `thisYear` means.
  /// `filters` is null only while its row is absent — the old allowlist,
  /// `legacyCategoryIds`, is then still to be converted; an empty or
  /// unreadable row is no filter. The old list is read for that conversion
  /// alone and never written (§5.3 of `docs/calendar-linked-views-roadmap.md`).
  ///
  /// While the stored links put the Overview in the Calendar's filter group
  /// (`followsCalendar`), the group's filter is the Calendar's row (§4.4):
  /// `filters` is then its narrowing axes, Missed only among them (D28), and
  /// neither the Overview's own row nor the old list is read — so no
  /// conversion can run there. Decided here, from the links of the same
  /// row set, so the page never pairs one statement's filter with another's
  /// links.
  Future<
    ({
      CalendarAppearance appearance,
      MarkdownColorPalette palette,
      Set<String> legacyCategoryIds,
      CalendarGridFilters? filters,
      bool followsCalendar,
      AgendaDayListMode mode,
      OverviewPeriod period,
      OverviewListOptions listOptions,
      bool hapticFeedback,
      ShareLook share,
      Set<FastingTradition> fastingTraditions,
      FastingAppearance fastingAppearance,
      bool fastingGreatFasts,
      FastingSchedule fastingSchedule,
      CalendarViewLinks links,
    })
  >
  getCalendarOverviewSettings({DateTime? today}) async {
    final values = await _db.userSettingsDao.getValuesFor(
      _calendarOverviewKeys,
    );
    final links = CalendarViewLinks.decode(
      values[SettingsKeys.calendarViewLinks],
    );
    final followsCalendar =
        links.filterOwnerOf(CalendarViewPage.overview) ==
        CalendarViewPage.calendar;
    return (
      appearance: _decodeCalendarAppearance(values),
      palette: _decodeColorPalette(values[SettingsKeys.markdownCustomColors]),
      legacyCategoryIds: followsCalendar
          ? const <String>{}
          : _decodeOverviewLegacyCategories(values),
      filters: followsCalendar
          ? CalendarGridFilters.decode(
              values[SettingsKeys.calendarGridFilters],
            ).narrowingAxes
          : _decodeOverviewFilters(values),
      followsCalendar: followsCalendar,
      mode: AgendaDayListMode.fromName(
        values[SettingsKeys.calendarOverviewMode] ??
            SettingsKeys.defaultCalendarOverviewMode,
      ),
      period: OverviewPeriod.decode(
        values[SettingsKeys.calendarOverviewPeriod],
        today: today ?? DateTime.now(),
        weekStart: _decodeCalendarWeekStart(
          values[SettingsKeys.calendarWeekStart],
        ),
      ),
      // Missed only is session-only by decision, so it always opens off.
      listOptions: OverviewListOptions(
        order: OverviewOrder.fromName(
          values[SettingsKeys.calendarOverviewOrder] ??
              SettingsKeys.defaultCalendarOverviewOrder,
        ),
        rows: OverviewRows.fromName(
          values[SettingsKeys.calendarOverviewRows] ??
              SettingsKeys.defaultCalendarOverviewRows,
        ),
        showHolidays: _decodeBool(
          values[SettingsKeys.calendarOverviewShowHolidays],
          SettingsKeys.defaultCalendarOverviewShowHolidays,
        ),
        showFasting: _decodeBool(
          values[SettingsKeys.calendarOverviewShowFasting],
          SettingsKeys.defaultCalendarOverviewShowFasting,
        ),
      ),
      hapticFeedback: _decodeBool(
        values[SettingsKeys.hapticFeedback],
        SettingsKeys.defaultHapticFeedback,
      ),
      share: _decodeShareLook(values),
      fastingTraditions: _decodeFastingTraditions(
        values[SettingsKeys.calendarFastingTraditions],
      ),
      fastingAppearance: _decodeFastingAppearance(
        values[SettingsKeys.calendarFastingAppearance],
        values[SettingsKeys.calendarFastingStyle],
      ),
      fastingGreatFasts: _decodeBool(
        values[SettingsKeys.calendarFastingOrthodoxGreatFasts],
        true,
      ),
      fastingSchedule: _decodeFastingSchedule(
        values[SettingsKeys.calendarFastingSchedule],
        values[SettingsKeys.calendarFastingWeekdays],
      ),
      links: links,
    );
  }

  /// Stores [filters] as the Overview keeps them
  /// ([CalendarGridFilters.overviewStored]), and the literal `{}` when
  /// nothing narrows: once written the row is never empty, so no store that
  /// drops an empty value can turn "cleared" back into "absent" and bring
  /// the old allowlist back.
  Future<void> setCalendarOverviewFilters(CalendarGridFilters filters) async {
    final encoded = filters.overviewStored.encode();
    await _db.userSettingsDao.setValue(
      SettingsKeys.calendarOverviewFilters,
      encoded.isEmpty ? '{}' : encoded,
    );
  }

  Future<void> setCalendarOverviewMode(AgendaDayListMode mode) async {
    await _db.userSettingsDao.setValue(
      SettingsKeys.calendarOverviewMode,
      mode.name,
    );
  }

  /// Stores [period] as [OverviewPeriod.encode] spells it, or clears the key
  /// for a period that is not kept (a custom span, a past year), so the next
  /// launch opens on this year rather than on a look that has gone stale.
  Future<void> setCalendarOverviewPeriod(
    OverviewPeriod period, {
    DateTime? today,
  }) async {
    final encoded = period.encode(today: today ?? DateTime.now());
    if (encoded == null) {
      await _db.userSettingsDao.deleteValue(
        SettingsKeys.calendarOverviewPeriod,
      );
    } else {
      await _db.userSettingsDao.setValue(
        SettingsKeys.calendarOverviewPeriod,
        encoded,
      );
    }
  }

  /// What the calendar report remembers (D35), in one statement: its period,
  /// its allowlist, its cards (W) and the calendar's appearance — whose week
  /// start This week and the trend's columns follow, and which the range
  /// picker draws its grid in — with the palette a row's detail sheet
  /// renders the description in, the haptic switch a presence mark obeys and
  /// the ledger's global currency, which the report's amounts are written in
  /// (a note's own currency is not the report's: its sums cross notes), and
  /// the links between the calendar's pages, which the report configures
  /// [CalendarLinks] from, since it can be the first calendar surface of a
  /// process. [today] (date-only) is what a stored `thisWeek` or `thisMonth`
  /// means. `filterGroup` is the group the links put the Report in and its
  /// owner's stored filter, read from the same row as the links; null while
  /// no filter link joins the Report, which then counts by `categoryIds`.
  Future<
    ({
      OverviewPeriod period,
      Set<String> categoryIds,
      ReportCards cards,
      CalendarAppearance appearance,
      MarkdownColorPalette palette,
      bool hapticFeedback,
      String currencySymbol,
      bool currencySuffix,
      CalendarViewLinks links,
      ReportFilterGroup? filterGroup,
    })
  >
  getCalendarReportSettings({required DateTime today}) async {
    final values = await _db.userSettingsDao.getValuesFor(_calendarReportKeys);
    final appearance = _decodeCalendarAppearance(values);
    final links = CalendarViewLinks.decode(
      values[SettingsKeys.calendarViewLinks],
    );
    return (
      period: _decodeReportPeriod(
        values[SettingsKeys.reportPeriod],
        today: today,
        weekStart: appearance.weekStart,
      ),
      categoryIds: UpcomingAgendaFilters.decodeCategories(
        values[SettingsKeys.reportCategoryIds] ?? '',
      ),
      cards: ReportCards.decode(values[SettingsKeys.reportCards]),
      appearance: appearance,
      palette: _decodeColorPalette(values[SettingsKeys.markdownCustomColors]),
      hapticFeedback: _decodeBool(
        values[SettingsKeys.hapticFeedback],
        SettingsKeys.defaultHapticFeedback,
      ),
      currencySymbol:
          values[SettingsKeys.moneyCurrencySymbol] ??
          SettingsKeys.defaultMoneyCurrencySymbol,
      currencySuffix: _decodeBool(
        values[SettingsKeys.moneyCurrencySuffix],
        SettingsKeys.defaultMoneyCurrencySuffix,
      ),
      links: links,
      filterGroup: _decodeReportFilterGroup(values, links),
    );
  }

  /// The tail of the filter group edits — [setFilterGroupReportCategories],
  /// [setFilterGroupOverviewFilters] and the link edits of
  /// [setCalendarViewLinks] — so each one reads the
  /// rows the previous one wrote. The tail swallows an edit's error: the
  /// edit's own future carries it to its caller, and the next edit must
  /// still run. Null while no edit is in flight: never a completed future in
  /// the initializer, and forgotten once it settles while it is still the
  /// tail ([_runFilterGroupEdit]). A settled future kept from another zone —
  /// a widget test's `setUp`, a `runAsync` — would queue every later edit
  /// made under the test's fake clock where `FakeAsync` never drains
  /// (`CategoryService._serialize`); in the app forgetting it only frees a
  /// finished future.
  Future<void>? _filterGroupEdits;

  /// Runs [edit] behind every filter group edit queued before it and
  /// answers [edit]'s own future, its error included; the tail it leaves
  /// swallows that error, so the next edit still runs.
  Future<T> _runFilterGroupEdit<T>(Future<T> Function() edit) {
    final run = (_filterGroupEdits ?? Future<void>.value()).then((_) => edit());
    final tail = run.then<void>((_) {}, onError: (_) {});
    _filterGroupEdits = tail;
    unawaited(
      tail.then((_) {
        if (identical(_filterGroupEdits, tail)) _filterGroupEdits = null;
      }),
    );
    return run;
  }

  /// Writes the Report's [categoryIds] into the stored filter of the group
  /// it is in — my part of its hidden set replaced
  /// ([CategoryAllowlist.hiddenWithReport]), every other axis, the layers
  /// and the partner's part as they stood; over the Overview's old list
  /// converted while its row is absent — through the owner's own setter.
  /// Answers the group as written, or null when nothing was: no filter link
  /// joins the Report in the stored row, or no category is known yet.
  ///
  /// The owner is read with the rows rather than named by the caller: a
  /// list the Report still owes can be paid after the links changed under a
  /// cover, and a page's copy of them would then write into the row of a
  /// page it is no longer linked with. The edits run one after another, so
  /// two pages cannot interleave a read and a write
  /// ([setCalendarSettingsSectionCollapsed]'s precedent).
  Future<ReportFilterGroup?> setFilterGroupReportCategories(
    Set<String> categoryIds,
  ) {
    return _runFilterGroupEdit(() async {
      final values = await _db.userSettingsDao.getValuesFor(
        _filterGroupEditKeys,
      );
      final stored = _decodeReportFilterGroup(
        values,
        CalendarViewLinks.decode(values[SettingsKeys.calendarViewLinks]),
      );
      if (stored == null) return null;
      final filters = stored.filters;
      final hidden =
          filters?.hiddenCategoryIds ??
          CategoryAllowlist.hiddenOf(stored.legacyCategoryIds);
      if (hidden == null) return null;
      final next = CategoryAllowlist.hiddenWithReport(hidden, categoryIds);
      if (next == null) return null;
      final written = (filters ?? const CalendarGridFilters()).copyWith(
        hiddenCategoryIds: next,
      );
      if (stored.owner == CalendarViewPage.calendar) {
        await setCalendarGridFilters(written);
      } else {
        await setCalendarOverviewFilters(written);
      }
      return (
        owner: stored.owner,
        filters: stored.owner == CalendarViewPage.calendar
            ? written
            : written.overviewStored,
        legacyCategoryIds: stored.legacyCategoryIds,
      );
    });
  }

  /// Stores the Overview's [filters] in the row that holds its filter
  /// (§4.4): while the stored links put it in the Calendar's filter group,
  /// the Calendar's — the eleven narrowing axes, Missed only among them
  /// (D28), over the row as it stands, its layers and panel switch kept,
  /// through the Calendar's own setter — otherwise its own, as
  /// [setCalendarOverviewFilters] keeps it. Answers whose row that is and
  /// the row after the edit: the Calendar's as written, for the caller to
  /// dispatch to the app-wide bloc, or the Overview's as stored.
  ///
  /// [ownRowOnly] is the old list's conversion (§4.5), which only ever
  /// writes the Overview's own row: in the Calendar's group nothing is
  /// written, and the answer is the Calendar's row as it stands, for the
  /// page to take in the list's place.
  ///
  /// Read-edit-write on the filter group's chain, the owner read with the
  /// row ([setFilterGroupReportCategories]' reason): a filter the Overview
  /// still owes after a link edit under a cover lands on the row of the
  /// group it is in then, never on one it has left.
  Future<({CalendarViewPage owner, CalendarGridFilters filters})>
  setFilterGroupOverviewFilters(
    CalendarGridFilters filters, {
    bool ownRowOnly = false,
  }) {
    return _runFilterGroupEdit(() async {
      final values = await _db.userSettingsDao.getValuesFor(const [
        SettingsKeys.calendarViewLinks,
        SettingsKeys.calendarGridFilters,
      ]);
      final links = CalendarViewLinks.decode(
        values[SettingsKeys.calendarViewLinks],
      );
      if (links.filterOwnerOf(CalendarViewPage.overview) !=
          CalendarViewPage.calendar) {
        await setCalendarOverviewFilters(filters);
        return (
          owner: CalendarViewPage.overview,
          filters: filters.overviewStored,
        );
      }
      final grid = CalendarGridFilters.decode(
        values[SettingsKeys.calendarGridFilters],
      );
      if (ownRowOnly) return (owner: CalendarViewPage.calendar, filters: grid);
      final written = grid.withNarrowingAxesOf(filters.narrowingAxes);
      await setCalendarGridFilters(written);
      return (owner: CalendarViewPage.calendar, filters: written);
    });
  }

  /// Stores [period] as [OverviewPeriod.encode] spells it, or clears the key
  /// for a span that is not kept, so the report reopens on This month rather
  /// than on a look that has gone stale.
  Future<void> setCalendarReportPeriod(
    OverviewPeriod period, {
    required DateTime today,
  }) async {
    final encoded = period.encode(today: today);
    if (encoded == null) {
      await _db.userSettingsDao.deleteValue(SettingsKeys.reportPeriod);
    } else {
      await _db.userSettingsDao.setValue(SettingsKeys.reportPeriod, encoded);
    }
  }

  /// What the Checks page reads before it lists, in one statement: its
  /// scale, the calendar's appearance — whose week start places a week
  /// timeframe — the haptic switch its picks obey, and the links between the
  /// calendar's pages, which Checks configures [CalendarLinks] from, since it
  /// can be the first calendar surface of a process.
  Future<
    ({
      CheckScale scale,
      CalendarAppearance appearance,
      bool hapticFeedback,
      CalendarViewLinks links,
    })
  >
  getCalendarChecksSettings() async {
    final values = await _db.userSettingsDao.getValuesFor(_calendarChecksKeys);
    return (
      scale: _decodeChecksScale(values[SettingsKeys.checksScale]),
      appearance: _decodeCalendarAppearance(values),
      hapticFeedback: _decodeBool(
        values[SettingsKeys.hapticFeedback],
        SettingsKeys.defaultHapticFeedback,
      ),
      links: CalendarViewLinks.decode(values[SettingsKeys.calendarViewLinks]),
    );
  }

  Future<void> setCalendarChecksScale(CheckScale scale) async {
    await _db.userSettingsDao.setValue(SettingsKeys.checksScale, scale.name);
  }

  /// The links between the calendar's pages and every stored filter a link
  /// edit plans over, in one statement, each decoded as its page's own read
  /// decodes it. For a caller outside the pages' statements — the link
  /// sheet asks [CalendarLinkEdit.plan] whether to offer Start with — so it
  /// configures no [CalendarLinks], which only the pages and the writer do.
  /// With them, the haptic switch Linked views' taps obey.
  Future<
    ({
      CalendarViewLinks links,
      CalendarLinkFilters filters,
      bool hapticFeedback,
    })
  >
  getCalendarLinkSettings() async {
    final values = await _db.userSettingsDao.getValuesFor(const [
      ..._calendarLinkKeys,
      SettingsKeys.hapticFeedback,
    ]);
    final decoded = _decodeLinkSettings(values);
    return (
      links: decoded.links,
      filters: decoded.filters,
      hapticFeedback: _decodeBool(
        values[SettingsKeys.hapticFeedback],
        SettingsKeys.defaultHapticFeedback,
      ),
    );
  }

  /// Stores [links] as a link edit that changes what no page shows (D19),
  /// except through the side [startWith] names where the pages joined differ
  /// (D10; the preset where it is null): the links, and every filter row
  /// [CalendarLinkEdit.plan] changes, are read and written in one
  /// transaction, on the chain [setFilterGroupReportCategories] runs on, so
  /// neither interleaves with the other. The key is deleted when there are
  /// no links, so "never linked" and "every link removed" leave the same
  /// absence; each filter row is written in its own setter's grammar.
  ///
  /// Once the transaction has committed the links are republished to
  /// [CalendarLinks], so a page revealed after the edit already follows
  /// them before it reads its settings again; a write that throws leaves
  /// the rows and the facade as they were and reaches the caller.
  ///
  /// Answers the plan stored; a changed `grid` is the caller's to dispatch
  /// to the app-wide calendar bloc. Null when it could not be planned — a
  /// conversion it needs has no answer while no category is known — and
  /// nothing was stored.
  Future<CalendarLinkPlan?> setCalendarViewLinks(
    CalendarViewLinks links, {
    CalendarViewPage? startWith,
  }) {
    return _runFilterGroupEdit(() async {
      final plan = await _db.transaction(() async {
        final stored = _decodeLinkSettings(
          await _db.userSettingsDao.getValuesFor(_calendarLinkKeys),
        );
        final plan = CalendarLinkEdit.plan(
          before: stored.links,
          after: links,
          stored: stored.filters,
          startWith: startWith,
        );
        if (plan == null) return null;
        if (links.isEmpty) {
          await _db.userSettingsDao.deleteValue(SettingsKeys.calendarViewLinks);
        } else {
          await _db.userSettingsDao.setValue(
            SettingsKeys.calendarViewLinks,
            links.encode(),
          );
        }
        if (plan.grid case final grid?) await setCalendarGridFilters(grid);
        if (plan.overview case final overview?) {
          await setCalendarOverviewFilters(overview);
        }
        if (plan.report case final report?) {
          await setCalendarReportCategories(report);
        }
        return plan;
      });
      if (plan != null) CalendarLinks.configure(links);
      return plan;
    });
  }

  Future<void> setCalendarReportCategories(Set<String> ids) async {
    await _db.userSettingsDao.setValue(
      SettingsKeys.reportCategoryIds,
      UpcomingAgendaFilters.encodeCategories(ids),
    );
  }

  /// Stores [cards] in [ReportCards.encode]'s grammar, or clears the key
  /// when they are the defaults, so a card a later version adds lands in
  /// its own place for an owner who never reordered.
  Future<void> setReportCards(ReportCards cards) async {
    if (cards == ReportCards.defaults) {
      await _db.userSettingsDao.deleteValue(SettingsKeys.reportCards);
    } else {
      await _db.userSettingsDao.setValue(
        SettingsKeys.reportCards,
        cards.encode(),
      );
    }
  }

  /// Stores the order, the rows and the two layers in one batch; Missed only
  /// is never persisted.
  Future<void> setCalendarOverviewListOptions(
    OverviewListOptions options,
  ) async {
    await _db.userSettingsDao.setValues({
      SettingsKeys.calendarOverviewOrder: options.order.name,
      SettingsKeys.calendarOverviewRows: options.rows.name,
      SettingsKeys.calendarOverviewShowHolidays: options.showHolidays
          .toString(),
      SettingsKeys.calendarOverviewShowFasting: options.showFasting.toString(),
    });
  }

  /// The icon keys picked most recently, newest first.
  ///
  /// **Unknown keys are dropped on read**, the forward-compatible parsing
  /// every calendar setting uses: icon keys are additive-only but an icon may
  /// be *retired* from the catalog, and a retired key must leave this list
  /// rather than render an empty tile. Duplicates are collapsed for the same
  /// reason the writer de-duplicates — a list written by an older build is
  /// still input.
  Future<List<String>> getRecentIconKeys() async {
    final raw = await _db.userSettingsDao.getValue(SettingsKeys.recentIconKeys);
    if (raw == null || raw.isEmpty) return const [];
    final keys = <String>[];
    final seen = <String>{};
    for (final part in raw.split(',')) {
      final key = part.trim();
      if (key.isEmpty || !seen.add(key)) continue;
      if (CalendarIcons.forKey(key) == null) continue;
      keys.add(key);
      if (keys.length == SettingsService.recentIconLimit) break;
    }
    return keys;
  }

  /// Moves [key] to the front of the recent list, capped at
  /// [SettingsService.recentIconLimit]. Re-picking an icon promotes it rather than adding a
  /// second copy.
  Future<void> recordRecentIconKey(String key) async {
    final trimmed = key.trim();
    if (trimmed.isEmpty) return;
    final current = await getRecentIconKeys();
    final next = <String>[
      trimmed,
      for (final existing in current)
        if (existing != trimmed) existing,
    ];
    if (next.length > SettingsService.recentIconLimit) {
      next.removeRange(SettingsService.recentIconLimit, next.length);
    }
    await _db.userSettingsDao.setValue(
      SettingsKeys.recentIconKeys,
      next.join(','),
    );
  }

  Future<Set<String>> getCalendarSettingsCollapsedSections() async {
    return _decodeCollapsedSections(
      await _db.userSettingsDao.getValue(
        SettingsKeys.calendarSettingsCollapsedSections,
      ),
    );
  }

  Future<void> setCalendarSettingsCollapsedSections(Set<String> ids) async {
    await _db.userSettingsDao.setValue(
      SettingsKeys.calendarSettingsCollapsedSections,
      ids.join(','),
    );
  }

  /// The tail of the fold edits, so each one reads the set the previous one
  /// wrote.
  Future<void> _collapsedSectionEdits = Future<void>.value();

  /// Folds or unfolds [id] in the stored set and returns the set written.
  ///
  /// Four pages share the one row, each holding its own copy of it; a page
  /// that wrote its copy back would drop the folds a child page stored since
  /// that copy was read (a toggle landing before `didPopNext`'s reload). The
  /// edit reads the row instead, and the edits run one after another so two
  /// pages cannot interleave a read and a write.
  Future<Set<String>> setCalendarSettingsSectionCollapsed(
    String id, {
    required bool collapsed,
  }) {
    final edit = _collapsedSectionEdits.then((_) async {
      final ids = {...await getCalendarSettingsCollapsedSections()};
      if (collapsed) {
        ids.add(id);
      } else {
        ids.remove(id);
      }
      await setCalendarSettingsCollapsedSections(ids);
      return ids;
    });
    _collapsedSectionEdits = edit.then<void>((_) {}, onError: (_) {});
    return edit;
  }

  Future<Set<String>> getAppSettingsCollapsedSections() async {
    return _decodeCollapsedSections(
      await _db.userSettingsDao.getValue(
        SettingsKeys.appSettingsCollapsedSections,
      ),
    );
  }

  Future<void> setAppSettingsCollapsedSections(Set<String> ids) async {
    await _db.userSettingsDao.setValue(
      SettingsKeys.appSettingsCollapsedSections,
      ids.join(','),
    );
  }
}
