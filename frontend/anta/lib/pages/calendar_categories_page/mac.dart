part of '../calendar_categories_page.dart';

/// The page as the Mac's shell has it: one toolbar with the search at its end,
/// over flat rows in a column at the start of the page's room, which has the
/// keys of the notes lists.
mixin _CategoriesMac on _CategoriesList {
  /// The partner's rows the list was last built from, in the order shown.
  List<CalendarCategory> _shownPartner = const [];

  /// For the page's initState; the phone has none of it.
  void _startKeys() {
    final search = _searchFocus = FocusNode();
    _keys = ListKeys(
      rings: _rings = RingedRows(),
      scroll: _scrollController,
      openId: () => null,
      onLoadMore: () {},
      onOpen: _openRow,
      onMenu: _openMenuAt,
      onDelete: _deleteRow,
      onAbove: search.requestFocus,
    );
  }

  void _stopKeys() {
    _keys?.dispose();
    _rings?.dispose();
    _searchFocus?.dispose();
  }

  _RowEntry? _entryOf(String? id) => _entries
      .whereType<_RowEntry>()
      .where((entry) => entry.category.id == id)
      .firstOrNull;

  void _openRow(String id) {
    if (_entryOf(id) case final entry?) {
      unawaited(_edit(entry.category));
    } else if (_shownPartner.where((c) => c.id == id).firstOrNull
        case final theirs?) {
      unawaited(_openPartner(theirs));
    }
  }

  /// The one of [id] that can be deleted or have another name: mine, and made
  /// by me.
  CalendarCategory? _madeByMe(String? id) => switch (_entryOf(id)) {
    _RowEntry(:final category) when !category.isBuiltIn => category,
    _ => null,
  };

  void _deleteRow(String? id) {
    if (_madeByMe(id) case final category?) unawaited(_delete(category));
  }

  void _toSearch() {
    _searchFocus!.requestFocus();
    _searchController.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _searchController.text.length,
    );
  }

  /// What the page answers the menu bar with. Rename and Delete are the row's
  /// that shows the keys, and the key's own rule says so of ⌘⌫: with the keys
  /// in the field it is the field's. A name is edited in the form.
  Map<AppCommandId, AppCommandBinding> _answers() {
    final keys = _keys!;
    return {
      AppCommandId.findInNote: AppCommandBinding(invoke: _toSearch),
      AppCommandId.rename: AppCommandBinding(
        isEnabled: () => _madeByMe(keys.marked) != null,
        invoke: () {
          if (_madeByMe(keys.marked) case final category?) {
            unawaited(_edit(category));
          }
        },
      ),
      AppCommandId.delete: AppCommandBinding(
        isEnabled: () =>
            AppCommands.hasKeys(keys.node) && _madeByMe(keys.marked) != null,
        // Of a hidden window nobody sees the row: the press only has it back.
        invoke: () {
          final state = WidgetsBinding.instance.lifecycleState;
          if (state != AppLifecycleState.hidden) keys.delete();
        },
      ),
    };
  }

  Widget _buildMac(BuildContext context) => AppCommandScope(
    commands: _answers(),
    child: Scaffold(
      backgroundColor: Theme.of(context).colorScheme.rowGroup,
      appBar: _buildToolbar(context),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : LayoutBuilder(
              builder: (context, constraints) =>
                  _buildMacBody(context, constraints.maxWidth),
            ),
    ),
  );

  PreferredSizeWidget _buildToolbar(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return SettingsAppBar(
      title: l10n.calendarCategories,
      subtitle: _isLoading ? '' : l10n.categoriesNSelected(_categories.length),
      backgroundColor: Theme.of(context).colorScheme.rowGroup,
      actions: [
        AutomationId(
          identifier: SemanticsIds.categoryAdd,
          child: IconButton(
            icon: const Icon(Icons.add_rounded),
            iconSize: AppBarMetrics.glyphSize,
            tooltip: l10n.createCategory,
            onPressed: _create,
          ),
        ),
        _barMenuButton(),
        Padding(
          padding: const EdgeInsetsDirectional.only(
            start: ShellMetrics.searchFieldGap - ShellMetrics.toolbarDetailGap,
          ),
          child: SizedBox(
            width: ShellMetrics.searchFieldWidth,
            child: PaneSearchField(
              controller: _searchController,
              focusNode: _searchFocus!,
              hint: l10n.search,
              label: l10n.searchCategories,
              identifier: SemanticsIds.categorySearch,
              onChanged: _onQueryChanged,
              onEnter: _keys!.enter,
              onLeave: _keys!.take,
            ),
          ),
        ),
      ],
    );
  }

  /// The list takes all of [width], so that the wheel works in all of it and
  /// its scrollbar is at the window's edge; the rows keep to a column of it.
  Widget _buildMacBody(BuildContext context, double width) {
    final l10n = AppLocalizations.of(context)!;
    final entries = _entries = _entriesFor(_matching(_categories, l10n));
    final partner = _shownPartner = _matching(_partner, l10n);
    _keys!.update([
      for (final entry in entries)
        if (entry is _RowEntry) entry.category.id,
      for (final category in partner) category.id,
    ], hasMore: false);
    _partnerRows.removeWhere((id, _) => !_partner.any((c) => c.id == id));

    Widget inColumn(Widget sliver) => SliverPadding(
      padding: EdgeInsetsDirectional.only(
        start: _columnInset,
        end: _columnInset + math.max(0, width - ShellMetrics.contentMaxWidth),
      ),
      sliver: sliver,
    );
    return ListColumnBody(
      keys: _keys!,
      child: CustomScrollView(
        controller: _scrollController,
        slivers: [
          const SliverPadding(
            padding: EdgeInsets.only(top: ShellMetrics.listTopPadding),
          ),
          if (entries.isEmpty && partner.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: ColumnEmptyState(
                icon: Icons.search_off_rounded,
                text: l10n.noCategoriesMatch,
              ),
            )
          else
            inColumn(
              _isFiltering
                  ? SliverList.builder(
                      itemCount: entries.length,
                      itemBuilder: (context, index) =>
                          _buildEntry(entries[index]),
                    )
                  : SliverReorderableList(
                      itemCount: entries.length,
                      onReorderItem: _onReorderEntry,
                      proxyDecorator: _liftedFlatRow,
                      itemBuilder: (context, index) =>
                          _buildEntry(entries[index], dragIndex: index),
                    ),
            ),
          if (partner.isNotEmpty) inColumn(_partnerSection(partner)),
          const SliverPadding(
            padding: EdgeInsets.only(bottom: ShellMetrics.listBottomPadding),
          ),
        ],
      ),
    );
  }

  /// What the rows keep from their column's edges beside their own: their text
  /// is then under the page's title.
  static final double _columnInset =
      ShellMetrics.toolbarDetailPadding.start - ShellMetrics.listTextInset;

  /// The row in the hand: on a ground of its own, over the ones it passes.
  Widget _liftedFlatRow(Widget child, int index, Animation<double> animation) {
    final entry = index < _entries.length ? _entries[index] : null;
    if (entry is! _RowEntry) return child;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ShellMetrics.listInset),
      child: Align(
        alignment: Alignment.topCenter,
        child: reorderDragProxy(
          _flatRowFor(entry, lifted: true),
          index,
          animation,
          borderRadius: BorderRadius.circular(ShellMetrics.listRowRadius),
        ),
      ),
    );
  }
}
