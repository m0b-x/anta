part of '../calendar_categories_page.dart';

/// The list: its entries in their sections, each row with its caption, and
/// the partner's section.
mixin _CategoriesList on _CategoriesMenus {
  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // Short lists carry no search chrome; the threshold trips on its own as
    // the set grows. `_isFiltering` holds the field open once it is in use:
    // deleting a category can drop the count back under the threshold, and
    // retracting the field mid-query would strand the list filtered with
    // nothing left to clear it. The partner's rows count: they lengthen the
    // list the field searches as much as mine do.
    final showSearch =
        _isFiltering ||
        _categories.length + _partner.length > AppConstants.listSearchThreshold;
    final rows = _isFiltering
        ? [
            for (final ranked in rankCategories(_query, _categories, l10n))
              ranked.category,
          ]
        : _categories;
    final entries = _entriesFor(rows);
    _entries = entries;
    final partner = _isFiltering
        ? [
            for (final ranked in rankCategories(_query, _partner, l10n))
              ranked.category,
          ]
        : _partner;

    return Column(
      children: [
        if (showSearch)
          Padding(
            padding: FormMetrics.settingsSearchPadding,
            child: SettingsSearchField(
              controller: _searchController,
              hint: l10n.searchCategories,
              onChanged: _onQueryChanged,
              identifier: SemanticsIds.categorySearch,
            ),
          ),
        if (_isFiltering)
          ReorderLockedHint(text: l10n.categoryReorderLockedHint),
        // The list owns the nearest enclosing `Scrollable`, which is what
        // binds the reorderable sliver's edge auto-scroller to the thing that
        // actually scrolls. Nesting it in an outer scroll view with
        // `shrinkWrap: true` silently kills dragging past the fold.
        Expanded(
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              const SliverPadding(
                padding: EdgeInsets.only(top: FormMetrics.bodyTop),
              ),
              if (entries.isEmpty && partner.isEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: RowMetrics.groupInset,
                    ),
                    child: FormCaption(
                      text: l10n.noCategoriesMatch,
                      padding: FormMetrics.groupCaptionPadding,
                    ),
                  ),
                )
              else if (_isFiltering)
                SliverList.builder(
                  itemCount: entries.length,
                  itemBuilder: (context, index) => _buildEntry(entries[index]),
                )
              else
                SliverReorderableList(
                  itemCount: entries.length,
                  // An open keyboard halves the viewport, which halves the
                  // usable drag region. A query cannot be active during a
                  // drag, but focus with an empty field can.
                  onReorderStart: (_) => FocusScope.of(context).unfocus(),
                  onReorderItem: _onReorderEntry,
                  proxyDecorator: _liftedRow,
                  itemBuilder: (context, index) =>
                      _buildEntry(entries[index], dragIndex: index),
                ),
              // A sliver of its own after the reorderable one, so a drag can
              // never drop into it and no order of mine ever holds its rows
              // (decision di).
              if (partner.isNotEmpty) _partnerSection(partner),
              // The FAB floats over the list's end: the last row scrolls
              // clear of it.
              const SliverPadding(
                padding: EdgeInsets.only(bottom: AppSpacing.fabClearance),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// [rows] split into In use over Archived, each in [rows]' own order (the
  /// stored one, or the query's ranking), with a header over a section only
  /// while it holds a row.
  List<_Entry> _entriesFor(List<CalendarCategory> rows) {
    final inUse = [
      for (final c in rows)
        if (!c.isHidden) c,
    ];
    final archived = [
      for (final c in rows)
        if (c.isHidden) c,
    ];
    return [
      for (final (isArchived, section) in [(false, inUse), (true, archived)])
        if (section.isNotEmpty) ...[
          _HeaderEntry(archived: isArchived),
          for (var i = 0; i < section.length; i++)
            _RowEntry(section[i], _positionIn(i, section.length)),
        ],
    ];
  }

  static RowGroupPosition _positionIn(int index, int length) {
    if (length == 1) return RowGroupPosition.single;
    if (index == 0) return RowGroupPosition.first;
    if (index == length - 1) return RowGroupPosition.last;
    return RowGroupPosition.middle;
  }

  /// One entry of the list; [dragIndex] is the entry's index in the
  /// reorderable sliver, null while a query is live.
  Widget _buildEntry(_Entry entry, {int? dragIndex}) {
    final l10n = AppLocalizations.of(context)!;
    return switch (entry) {
      _HeaderEntry(:final archived) => KeyedSubtree(
        key: entry.key,
        child: ContentSectionHeader(
          label: archived
              ? l10n.categorySectionArchived
              : l10n.categorySectionInUse,
          identifier: archived
              ? SemanticsIds.categorySectionArchivedHeader
              : SemanticsIds.categorySectionInUseHeader,
        ),
      ),
      _RowEntry() => KeyedSubtree(
        key: entry.key,
        child: _rowFor(entry, dragIndex: dragIndex),
      ),
    };
  }

  Widget _rowFor(_RowEntry entry, {int? dragIndex, bool lifted = false}) {
    final category = entry.category;
    return _CategoryRow(
      key: !lifted && category.id == _revealId ? _revealKey : null,
      category: category,
      caption: _captionFor(category),
      spokenCaption: _captionFor(category, spoken: true),
      shareSign: _look.markMine && _sharedShown(category),
      position: entry.position,
      dragIndex: dragIndex,
      reorderLocked: _isFiltering,
      flash: _flashes[category.id] ?? 0,
      lifted: lifted,
      onTap: () => _edit(category),
      // Where the handle could drag, as far as the section goes.
      onMoveUp: lifted || _isFiltering || entry.position.isFirst
          ? null
          : () => unawaited(_moveBy(category, -1)),
      onMoveDown: lifted || _isFiltering || entry.position.isLast
          ? null
          : () => unawaited(_moveBy(category, 1)),
      onMenu: (anchor) => _openRowMenu(
        anchor,
        category,
        firstInSection: entry.position.isFirst,
      ),
    );
  }

  /// The row's second line: its use, then what sets it apart. A segment's
  /// own words are held together by the no-break space the strings carry,
  /// and the space before each dot is one too, so a wrapped line never
  /// starts with the dot.
  ///
  /// [spoken] names the partner where the line says only "Shared": the
  /// avatar's sign is excluded from the row's node, so nothing else tells
  /// a screen reader who it is shared with.
  String _captionFor(CalendarCategory category, {bool spoken = false}) {
    final l10n = AppLocalizations.of(context)!;
    // Read per build from the facade, which the editor republishes before it
    // pops — and [_refresh] rebuilds the rows when it does.
    final hasAlerts = EventAlerts.categoryAlertsFor(
      category.id,
    ).any((alert) => alert.enabled);
    return ShareCopy.caption([
      l10n.categoryEventCount(_counts[category.id] ?? 0),
      if (category.isBuiltIn) l10n.categoryCaptionBuiltIn,
      if (hasAlerts) l10n.categoryCaptionAlertsOn,
      // Last, so a caption that has no share reads and wraps as it did.
      if (_sharedShown(category))
        spoken
            ? l10n.sharedWithPartner(
                ShareCopy.partnerName(l10n, _share.audience?.displayName),
              )
            : l10n.categoryCaptionShared,
    ]);
  }

  /// Whether [category] shows as shared: its own mark, while paired.
  bool _sharedShown(CalendarCategory category) =>
      category.sharedByMe && _share.audience != null;

  /// "From {name}": its header, then [rows] in the order given — the
  /// catalogue's, or the query's ranking.
  Widget _partnerSection(List<CalendarCategory> rows) {
    final l10n = AppLocalizations.of(context)!;
    final look = _partnerLook;
    return SliverList.builder(
      itemCount: rows.length + 1,
      itemBuilder: (context, index) {
        if (index == 0) {
          return ContentSectionHeader(
            label: l10n.shareFromPartner(
              ShareCopy.partnerName(l10n, look.name),
            ),
            identifier: SemanticsIds.categorySectionPartnerHeader,
          );
        }
        final category = rows[index - 1];
        return _PartnerCategoryRow(
          key: ValueKey(category.id),
          category: category,
          caption: _partnerCaptionFor(category),
          look: look,
          position: _positionIn(index - 1, rows.length),
          onTap: () => _openPartner(category),
        );
      },
    );
  }

  /// A partner row's second line: its events here, then "Alerts on" when
  /// my alerts for it can ring — under "Category alerts too" and with one
  /// of them enabled (decision dj). Read per build from the facade, as
  /// [_captionFor] reads mine.
  String _partnerCaptionFor(CalendarCategory category) {
    final l10n = AppLocalizations.of(context)!;
    final ringing =
        _shareAlerts == ShareAlerts.category &&
        EventAlerts.categoryAlertsFor(
          category.id,
        ).any((alert) => alert.enabled);
    return ShareCopy.caption([
      l10n.categoryEventCount(_partnerCounts[category.id] ?? 0),
      if (ringing) l10n.categoryCaptionAlertsOn,
    ]);
  }

  /// The lifted row: one card of its own, whatever its place in its group,
  /// under the shared proxy (a hair of scale, a shadow). Inset and
  /// top-aligned by hand rather than drawn in a single-position shell: the
  /// proxy's box is the dragged item's own, and a shell's group gap under a
  /// row that had none would squeeze the card inside it.
  Widget _liftedRow(Widget child, int index, Animation<double> animation) {
    final entry = index < _entries.length ? _entries[index] : null;
    if (entry is! _RowEntry) return child;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: RowMetrics.groupInset),
      child: Align(
        alignment: Alignment.topCenter,
        child: reorderDragProxy(
          _rowFor(
            _RowEntry(entry.category, RowGroupPosition.single),
            lifted: true,
          ),
          index,
          animation,
          // The card's own corner, so the shadow follows it.
          borderRadius: const BorderRadius.all(
            Radius.circular(RowMetrics.groupRadius),
          ),
        ),
      ),
    );
  }
}
