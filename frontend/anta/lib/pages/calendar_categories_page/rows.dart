part of '../calendar_categories_page.dart';

/// One category row on the browser's two-line content row: the handle, the
/// category's avatar, its name over its caption, and the ⋮.
///
/// A widget rather than a method on the page so a keystroke in the search
/// field rebuilds the rows without rebuilding their subtrees wholesale, and so
/// the row's own layout stays readable next to a page that owns five slices'
/// worth of behaviour.
class _CategoryRow extends StatelessWidget {
  final CalendarCategory category;
  final String caption;

  /// [caption] as the row's node says it.
  final String spokenCaption;
  final RowGroupPosition position;

  /// Whether the avatar wears the sign of a category I share. The compact
  /// row's bare glyph carries none: its caption's "Shared" says it.
  final bool shareSign;

  /// Index in the enclosing reorderable list, or `null` while a query is
  /// active and reorder is therefore off.
  final int? dragIndex;

  /// A live query: the handle greys in place and the row says nothing about
  /// reordering.
  final bool reorderLocked;

  /// The row's flash count; a change flashes the row.
  final int flash;

  /// Drawn as the drag proxy's card rather than inside its group.
  final bool lifted;

  final VoidCallback onTap;

  /// The row's "Move up" / "Move down" semantics actions; null where the row
  /// cannot move that way, which leaves the action off the node.
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final void Function(BuildContext anchor) onMenu;

  const _CategoryRow({
    super.key,
    required this.category,
    required this.caption,
    required this.spokenCaption,
    required this.shareSign,
    required this.position,
    required this.dragIndex,
    required this.reorderLocked,
    required this.flash,
    required this.lifted,
    required this.onTap,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final name = CalendarCategories.labelOf(category, l10n);
    final archived = category.isHidden;
    final compact = _compactLeading(context);
    final icon = CalendarIcons.forKey(category.iconKey) ?? Icons.event_rounded;

    // The handle sits inside the row's ink well: a short tap on it, meant as
    // the start of a drag, is taken here and does nothing rather than open
    // the editor. Its drag listeners are below this and untouched. Never
    // dimmed on an archived row — it is still a control to hold, and
    // `outline` at the disabled opacity measured 1.60:1.
    final handle = GestureDetector(
      onTap: () {},
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: ReorderHandle(
        index: dragIndex,
        enabled: !reorderLocked,
        label: l10n.categoryReorderLabel(name),
      ),
    );
    Widget leading = compact
        ? ExcludeSemantics(
            child: Icon(
              icon,
              size: RowMetrics.glyphSize,
              color: category.color,
            ),
          )
        : EventAvatar(
            icon: icon,
            color: category.color,
            badge: shareSign ? EventAvatarBadge.mine : null,
          );
    // Only the leading dims on an archived row: the section header already
    // says Archived, and dimmed text on an operable row would fail contrast.
    if (archived) {
      leading = Opacity(opacity: FormMetrics.disabledOpacity, child: leading);
    }

    final texts = _RowTexts(name: name, caption: caption);

    Widget body = InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: RowMetrics.twoLineMinHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: RowMetrics.reorderHandleLead),
          child: Row(
            children: [
              handle,
              leading,
              SizedBox(width: RowMetrics.gap),
              Expanded(child: texts),
            ],
          ),
        ),
      ),
    );
    // A long press anywhere on the row lifts it, as the handle does at once.
    final at = dragIndex;
    if (at != null && !lifted) {
      body = ReorderableDelayedDragStartListener(index: at, child: body);
    }

    // One node with the name, the caption, the state and the handle's name,
    // in that order; the ⋮ is a sibling node, which a merged row could keep
    // neither ordered nor operable. The handle's name promises a reorder, and
    // a screen reader cannot drag: the node carries it as two actions.
    final row = Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            identifier: lifted ? null : SemanticsIds.categoryRow(category.id),
            button: true,
            excludeSemantics: true,
            label: [
              name,
              spokenCaption,
              if (archived) l10n.categoryRowArchived,
              if (!reorderLocked) l10n.categoryReorderLabel(name),
            ].join('\n'),
            onTap: onTap,
            customSemanticsActions: {
              CustomSemanticsAction(label: l10n.categoryMoveUp): ?onMoveUp,
              CustomSemanticsAction(label: l10n.categoryMoveDown): ?onMoveDown,
            },
            child: body,
          ),
        ),
        Builder(
          builder: (anchor) => FormTrailingButton(
            icon: Icons.more_vert_rounded,
            tooltip: l10n.categoryActions,
            identifier: lifted
                ? null
                : SemanticsIds.categoryRowMenu(category.id),
            onPressed: () => onMenu(anchor),
          ),
        ),
      ],
    );

    final radius = Radius.circular(RowMetrics.groupRadius);
    final corners = BorderRadius.vertical(
      top: position.isFirst ? radius : Radius.zero,
      bottom: position.isLast ? radius : Radius.zero,
    );
    final content = ValueChangeHighlight(
      value: flash,
      borderRadius: corners,
      child: row,
    );

    if (lifted) {
      return Material(
        type: MaterialType.card,
        clipBehavior: Clip.antiAlias,
        color: colorScheme.rowGroup,
        borderRadius: corners,
        child: content,
      );
    }
    return ContentRowShell(
      position: position,
      dividerIndent: compact
          ? RowMetrics.reorderGlyphTextInset
          : RowMetrics.reorderAvatarTextInset,
      child: content,
    );
  }
}

/// One category in the Mac's list, mine or the partner's: its avatar and its
/// two lines, each on one line and whole in a tooltip where it is cut, then
/// [trailing].
///
/// The whole of it is the click's, and the texts are its one node, so that the
/// ⋮ in [trailing] stays a node of its own. The keys are the list's.
class _FlatCategoryRow extends StatelessWidget {
  const _FlatCategoryRow({
    super.key,
    required this.flat,
    required this.identifier,
    required this.name,
    required this.caption,
    required this.label,
    required this.avatar,
    this.isArchived = false,
    required this.position,
    this.flash = 0,
    this.lifted = false,
    required this.onTap,
    this.onMoveUp,
    this.onMoveDown,
    this.onSecondaryClick,
    this.trailing = const [],
  });

  final FlatRow flat;
  final String identifier;
  final String name;
  final String caption;

  /// The row's words as its node says them.
  final String label;
  final EventAvatar avatar;
  final bool isArchived;
  final RowGroupPosition position;

  /// The row's flash count; a change flashes the row.
  final int flash;

  /// Drawn as what is in the hand, without its place in the list.
  final bool lifted;
  final VoidCallback onTap;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final ValueChanged<Offset>? onSecondaryClick;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final corners = BorderRadius.circular(ShellMetrics.listRowRadius);
    final texts = Semantics(
      label: label,
      onTap: onTap,
      excludeSemantics: true,
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.categoryMoveUp): ?onMoveUp,
        CustomSemanticsAction(label: l10n.categoryMoveDown): ?onMoveDown,
      },
      child: Row(
        children: [
          Opacity(
            opacity: isArchived ? RowMetrics.archivedAvatarOpacity : 1,
            child: avatar,
          ),
          SizedBox(width: RowMetrics.gap),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                CutTextTooltip(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: RowMetrics.titleFontSize,
                      fontWeight: FontWeight.w500,
                      color: colors.onSurface,
                    ),
                  ),
                ),
                const SizedBox(height: RowMetrics.lineGap),
                CutTextTooltip(
                  child: Text(
                    caption,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: RowMetrics.secondLineFontSize,
                      color: colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    final content = ValueChangeHighlight(
      value: flash,
      borderRadius: corners,
      child: InkWell(
        excludeFromSemantics: true,
        canRequestFocus: false,
        onTap: onTap,
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: RowMetrics.twoLineMinHeight),
          child: Padding(
            padding: trailing.isEmpty
                ? ShellMetrics.listTwoLinePadding
                : ShellMetrics.listTwoLinePadding.copyWith(
                    right: ShellMetrics.listHandleGap,
                  ),
            child: Row(
              children: [
                Expanded(
                  child: lifted
                      ? texts
                      : FlatRowNode(
                          flat: flat,
                          identifier: identifier,
                          isSelected: false,
                          child: texts,
                        ),
                ),
                if (trailing.isNotEmpty) SizedBox(width: RowMetrics.gap),
                ...trailing,
              ],
            ),
          ),
        ),
      ),
    );
    if (lifted) {
      return Material(
        color: colors.rowGroup,
        borderRadius: corners,
        clipBehavior: Clip.antiAlias,
        child: content,
      );
    }
    return ContentRowShell(
      position: position,
      isFlat: true,
      flat: flat,
      dividerIndent:
          ShellMetrics.listRowInset +
          FormMetrics.rowLeadingSize +
          RowMetrics.gap,
      onSecondaryClick: onSecondaryClick,
      child: content,
    );
  }
}

/// The drag handle at the end of a [_FlatCategoryRow], in the slot of
/// [ReorderHandle] and always there. [isLocked], it is off in place and its
/// tooltip says why; while it drags it has none, whose own recogniser the drag
/// would have to win from. Its node is the row's.
class _FlatHandle extends StatelessWidget {
  const _FlatHandle({required this.index, required this.isLocked});

  /// The row's place in the reorderable list; null where nothing is dragged.
  final int? index;
  final bool isLocked;

  @override
  Widget build(BuildContext context) {
    final glyph = Icon(
      Icons.drag_handle,
      size: FormMetrics.dragHandleGlyphSize,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    // The whole slot takes the press, and a click that was meant as a drag
    // opens nothing.
    final slot = GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: () {},
      child: SizedBox.square(
        dimension: FormMetrics.dragHandleSlot,
        child: isLocked
            ? Opacity(opacity: FormMetrics.disabledOpacity, child: glyph)
            : glyph,
      ),
    );
    if (isLocked) {
      return Tooltip(
        message: AppLocalizations.of(context)!.categoryReorderLockedHint,
        excludeFromSemantics: true,
        child: slot,
      );
    }
    final at = index;
    return at == null
        ? slot
        : ReorderableDragStartListener(index: at, child: slot);
  }
}

/// Whether a row's leading is the bare glyph rather than the avatar.
/// Decided by the text scale, never by the names: the 18 dp the glyph frees
/// is what keeps every built-in name whole at 2.0 on a small phone.
bool _compactLeading(BuildContext context) {
  final scaler = MediaQuery.textScalerOf(context);
  return scaler.scale(RowMetrics.titleFontSize) / RowMetrics.titleFontSize >=
      RowMetrics.compactLeadingTextScale;
}

/// A category row's name over its caption — mine and the partner's alike,
/// so the two sections' rows are one height at every scale.
class _RowTexts extends StatelessWidget {
  final String name;
  final String caption;

  const _RowTexts({required this.name, required this.caption});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: RowMetrics.twoLinePadding.vertical / 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            style: TextStyle(
              fontSize: RowMetrics.titleFontSize,
              fontWeight: FontWeight.w400,
              height: FormMetrics.labelLineHeight / RowMetrics.titleFontSize,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: RowMetrics.lineGap),
          Text(
            caption,
            style: TextStyle(
              fontSize: RowMetrics.secondLineFontSize,
              height:
                  FormMetrics.captionLineHeight / RowMetrics.secondLineFontSize,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the partner's categories on the browser's two-line content row:
/// its avatar in the partner's look, its name over its caption. Read-only —
/// no handle, no ⋮ — and inset at the group's own edge rather than at my
/// rows' avatar column, the jog that says it is not mine to arrange
/// (decision di).
class _PartnerCategoryRow extends StatelessWidget {
  final CalendarCategory category;
  final String caption;
  final PartnerLook look;
  final RowGroupPosition position;
  final VoidCallback onTap;

  const _PartnerCategoryRow({
    super.key,
    required this.category,
    required this.caption,
    required this.look,
    required this.position,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final name = CalendarCategories.labelOf(category, l10n);
    final compact = _compactLeading(context);
    // The bare glyph has no fill or ring to carry it, so in every look it
    // takes the ring's contrast rule itself: a dark colour on the dark group
    // read 2.11:1.
    final leading = compact
        ? Icon(
            CalendarIcons.forKey(category.iconKey) ?? Icons.event_rounded,
            size: RowMetrics.glyphSize,
            color: MarkerContrast.atLeast(category.color, colorScheme.rowGroup),
          )
        : sharedCategoryAvatar(category, look);

    // One node: the name and the caption. The header above says whose it
    // is, so the row does not (decision dk); nothing here moves.
    return ContentRowShell(
      position: position,
      dividerIndent: compact
          ? RowMetrics.dividerIndentWithGlyph
          : RowMetrics.avatarTextInset,
      child: Semantics(
        container: true,
        identifier: SemanticsIds.categoryPartnerRow(category.id),
        button: true,
        excludeSemantics: true,
        label: [name, caption].join('\n'),
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: RowMetrics.twoLineMinHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.only(
                left: RowMetrics.groupInset,
                right: FormMetrics.rowEndPadding,
              ),
              child: Row(
                children: [
                  leading,
                  SizedBox(width: RowMetrics.gap),
                  Expanded(
                    child: _RowTexts(name: name, caption: caption),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
