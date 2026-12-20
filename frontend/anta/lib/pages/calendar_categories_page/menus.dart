part of '../calendar_categories_page.dart';

/// The bar's ⋮ menu and a row's options menu.
mixin _CategoriesMenus on _CategoriesOrder {
  // ── Menus ────────────────────────────────────────────────────────────

  Future<void> _openBarMenu(BuildContext anchor) async {
    final l10n = AppLocalizations.of(context)!;
    FocusManager.instance.primaryFocus?.unfocus();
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
  /// under the finger.
  Future<void> _openRowMenu(
    BuildContext anchor,
    CalendarCategory category, {
    required bool firstInSection,
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final inUse = _categories.where((c) => !c.isHidden).length;
    final audience = _share.audience;
    final partner = audience == null
        ? null
        : ShareCopy.partnerName(l10n, audience.displayName);
    final canShare = _share is ShareReady;
    FocusManager.instance.primaryFocus?.unfocus();
    final action = await showFormMenu<_CategoryAction>(
      anchor,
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
        FormMenuItem(
          value: _CategoryAction.delete,
          label: l10n.categoryDeleteEllipsis,
          icon: Icons.delete_rounded,
          identifier: SemanticsIds.categoryMenuDelete,
          enabled: !category.isBuiltIn,
          color: colorScheme.error,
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
}
