part of '../calendar_categories_page.dart';

/// The bar's ⋮ menu and a row's options menu.
mixin _CategoriesMenus on _CategoriesOrder {
  // ── Menus ────────────────────────────────────────────────────────────

  Widget _barMenuButton() => Builder(
    builder: (anchor) => AutomationId(
      identifier: SemanticsIds.categoryBarMenu,
      child: IconButton(
        icon: const Icon(Icons.more_vert),
        iconSize: AppBarMetrics.glyphSize,
        tooltip: MaterialLocalizations.of(anchor).showMenuTooltip,
        onPressed: () => _openBarMenu(anchor),
      ),
    ),
  );

  Future<void> _openBarMenu(BuildContext anchor) async {
    final l10n = AppLocalizations.of(context)!;
    _dropKeyboard();
    final sort = await showFormMenu<bool>(
      anchor,
      items: [
        // Disabled, not hidden, while a query is live: it rewrites the whole
        // order, which the ranked list cannot show — the same reason the
        // handles go dead.
        FormMenuItem(
          value: true,
          label: l10n.sortCategoriesAlphabetically,
          icon: Icons.sort_by_alpha_rounded,
          identifier: SemanticsIds.categorySortAz,
          enabled: !_isFiltering,
        ),
      ],
      selected: null,
      menuWidth: FormMetrics.menuWidth,
    );
    if (sort != true || !mounted) return;
    // A manual order can take many drags to build and one tap to lose (H1).
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.categorySortConfirmTitle,
      content: l10n.categorySortConfirmBody,
      confirmText: l10n.sort,
      icon: Icons.sort_by_alpha_rounded,
    );
    if (!confirmed || !mounted) return;
    unawaited(_sortAlphabetically());
  }

  /// The row's ⋮. Every item is always listed and disabled in place where it
  /// would do nothing or must not happen, so the menu never changes shape
  /// under the finger. On the Mac, where no row has a long press and a screen
  /// reader no reorder to ask for, it has the two steps as well, and is the
  /// row's right-click: [at] is the pointer then, and [anchor] the page's. A
  /// right-click lists nothing that its kind of row never has, so Delete… is
  /// left out there on a built-in, and what the row has but not now is disabled.
  Future<void> _openRowMenu(
    BuildContext anchor,
    CalendarCategory category, {
    required bool firstInSection,
    bool lastInSection = false,
    Offset? at,
  }) async {
    final isMac = MacLayout.active;
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final inUse = _categories.where((c) => !c.isHidden).length;
    final audience = _share.audience;
    final partner = audience == null
        ? null
        : ShareCopy.partnerName(l10n, audience.displayName);
    final canShare = _share is ShareReady;
    _dropKeyboard();
    final action = await showFormMenu<_CategoryAction>(
      anchor,
      at: at,
      items: [
        // Reorder and filtering are mutually exclusive, and this writes the
        // whole order: offered while the handles are dead it would persist a
        // promotion the ranked list never shows.
        FormMenuItem(
          value: _CategoryAction.moveToTop,
          label: l10n.moveToTop,
          icon: Icons.vertical_align_top_rounded,
          identifier: SemanticsIds.categoryMenuMoveToTop,
          enabled: !_isFiltering && !firstInSection,
        ),
        if (isMac) ...[
          FormMenuItem(
            value: _CategoryAction.moveUp,
            label: l10n.categoryMoveUp,
            icon: Icons.arrow_upward_rounded,
            identifier: SemanticsIds.categoryMenuUp,
            enabled: !_isFiltering && !firstInSection,
          ),
          FormMenuItem(
            value: _CategoryAction.moveDown,
            label: l10n.categoryMoveDown,
            icon: Icons.arrow_downward_rounded,
            identifier: SemanticsIds.categoryMenuDown,
            enabled: !_isFiltering && !lastInSection,
          ),
        ],
        FormMenuItem(
          value: _CategoryAction.edit,
          label: l10n.edit,
          icon: Icons.edit_rounded,
          identifier: SemanticsIds.categoryMenuEdit,
        ),
        // Absent while not paired (D7); dimmed with its reason while the
        // database does not sync (D8). The ✓ says it is shared.
        if (partner != null)
          FormMenuItem(
            value: _CategoryAction.share,
            label: category.sharedByMe
                ? l10n.sharedWithPartner(partner)
                : l10n.shareWithPartner(partner),
            icon: Icons.group_rounded,
            identifier: SemanticsIds.categoryMenuShare,
            enabled: canShare,
            caption: canShare ? null : l10n.shareNeedsSync,
          ),
        // The last visible category stays: with nothing in use every picker
        // would open empty. The service refuses it too.
        FormMenuItem(
          value: _CategoryAction.archive,
          label: category.isHidden
              ? l10n.categoryRestore
              : l10n.categoryArchive,
          icon: category.isHidden
              ? Icons.unarchive_rounded
              : Icons.archive_rounded,
          identifier: SemanticsIds.categoryMenuArchive,
          enabled: category.isHidden || inUse > 1,
        ),
        // Built-ins can be archived; they still cannot be deleted.
        if (!isMac || !category.isBuiltIn)
          FormMenuItem(
            value: _CategoryAction.delete,
            label: l10n.categoryDeleteEllipsis,
            icon: Icons.delete_rounded,
            identifier: SemanticsIds.categoryMenuDelete,
            enabled: !category.isBuiltIn,
            color: colorScheme.error,
            dividerBefore: isMac,
          ),
      ],
      selected: partner != null && category.sharedByMe
          ? _CategoryAction.share
          : null,
      menuWidth: FormMetrics.menuWidth,
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _CategoryAction.moveToTop:
        unawaited(_moveToTop(category));
        _followMoved(category);
      case _CategoryAction.moveUp:
        unawaited(_moveBy(category, -1));
        _followMoved(category);
      case _CategoryAction.moveDown:
        unawaited(_moveBy(category, 1));
        _followMoved(category);
      case _CategoryAction.edit:
        unawaited(_edit(category));
      case _CategoryAction.share:
        unawaited(_setShared(category, !category.sharedByMe));
      case _CategoryAction.archive:
        unawaited(_setHidden(category, !category.isHidden));
      case _CategoryAction.delete:
        unawaited(_delete(category));
    }
  }

  /// Has the Mac's keys go with a row that its menu moved, and the list with
  /// them: the row that was worked on would stand out of view else, from where
  /// no key acts on it. By where it is on screen, which is before the store has
  /// answered.
  void _followMoved(CalendarCategory category) {
    final keys = _keys;
    if (keys == null) return;
    keys.cameTo(category.id);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) keys.reveal(() {});
    });
  }
}
