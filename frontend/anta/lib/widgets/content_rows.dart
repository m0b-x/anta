import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../constants/form_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../models/app_user.dart';
import '../models/movable_item.dart';
import 'flat_row.dart';
import 'focus_ring.dart';
import 'form_menu_item.dart';
import 'form_sheet_presenter.dart';
import 'user_avatar.dart';

/// Where a row sits inside its rounded group, which is what decides its
/// corner radii and whether it draws a trailing divider.
enum RowGroupPosition {
  single,
  first,
  middle,
  last;

  bool get isFirst => this == RowGroupPosition.first || this == single;
  bool get isLast => this == RowGroupPosition.last || this == single;
}

/// The grouped-list container a folder or note row is drawn in.
///
/// Rows in one group share a single rounded rectangle: only the ends round
/// off, and every row but the last carries an inset divider, so a run of
/// rows reads as one card rather than a stack of them.
///
/// Only the ends are a clipped [Material]. A middle row has no corner to
/// round, so it is painted flat and hosts its ink on a transparent
/// [Material] — a clip path and a shape tween per row is what a long list
/// paid for corners that were never drawn.
class ContentRowShell extends StatelessWidget {
  final RowGroupPosition position;
  final bool isSelected;
  final bool isDropTarget;

  /// Where the divider under this row starts: past the leading glyph on a
  /// row that has one, at the group edge on a row that does not.
  final double dividerIndent;

  final Widget child;

  /// The colour-label stripe drawn on this row's leading edge, or null for a
  /// row that has no label or draws it as a trailing dot.
  ///
  /// Null is not "transparent": it is the whole [Stack] gone, so every
  /// unlabelled row — and every row at all while the dot style is on — keeps
  /// exactly the tree it had before the stripe existed.
  final Color? edgeStripe;

  /// The accessible name of that stripe, the same `<Colour> label` the dot
  /// carries so the two styles read identically to a screen reader.
  final String? edgeStripeSemantics;

  /// Drawn with no card around it, on the ground of the Mac's list column,
  /// where the selection is a rounded fill of its own. The page says so: a
  /// full-width page draws the same row as a card, on the Mac too. The phone
  /// has no such column and draws the card whatever this says.
  final bool isFlat;

  /// The flat row's place among its neighbours, by which the line under it is
  /// left out next to a filled or a ringed row.
  final FlatRow? flat;

  /// Called with the pointer's global position on a right-click, on the Mac
  /// only: the phone's way to a row's actions is the long press, which stays
  /// the child's own.
  final ValueChanged<Offset>? onSecondaryClick;

  const ContentRowShell({
    super.key,
    required this.position,
    required this.child,
    this.dividerIndent = RowMetrics.dividerIndentPlain,
    this.isSelected = false,
    this.isDropTarget = false,
    this.edgeStripe,
    this.edgeStripeSemantics,
    this.isFlat = false,
    this.flat,
    this.onSecondaryClick,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final radius = Radius.circular(RowMetrics.groupRadius);
    final color = isSelected
        ? colorScheme.primaryContainer.withValues(alpha: 0.5)
        : colorScheme.rowGroup;
    final borderRadius = BorderRadius.vertical(
      top: position.isFirst ? radius : Radius.zero,
      bottom: position.isLast ? radius : Radius.zero,
    );

    final stripe = edgeStripe;
    // Wraps the row's content and never the divider: the stripe is a mark on
    // the row, and a group's hairline belongs to neither of the two rows it
    // separates. It sits above the selected tint and the ink because it is a
    // later child of the same Material, and stops 3dp in, well short of the
    // 16dp the content starts at. MergeSemantics folds the stripe's name into
    // the row's one node, which is what the dot gets for free by living
    // inside the InkWell — without it a screen reader stops twice per row.
    // The hairline is the dot's ring, for the dot's reason: yellow on a light
    // row needs an edge.
    final striped = stripe == null
        ? child
        : Stack(
            children: [
              child,
              Positioned(
                left: 0,
                top: RowMetrics.labelStripeInset,
                bottom: RowMetrics.labelStripeInset,
                width: RowMetrics.labelStripeWidth,
                child: Semantics(
                  label: edgeStripeSemantics,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: stripe,
                      border: Border.all(
                        color: AppColors.labelRing(
                          Theme.of(context).brightness,
                        ),
                        width: 1,
                      ),
                      borderRadius: const BorderRadius.horizontal(
                        right: Radius.circular(RowMetrics.labelStripeRadius),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );

    if (isFlat && MacLayout.active) {
      // Unmerged: a flat row says whether it is selected on the node around
      // it, and a node of the content's own would be a second stop without
      // that word.
      final place = flat;
      if (place == null) {
        // No list has the keys for this one, so it has them itself.
        return _flat(
          colorScheme,
          FocusRing(
            borderRadius: BorderRadius.circular(ShellMetrics.listRowRadius),
            child: striped,
          ),
        );
      }
      return ListenableBuilder(
        listenable: place.rings,
        builder: (context, content) => _flat(
          colorScheme,
          content!,
          isRinged: place.rings.isRinged(place.id),
          isBesideFilledOrRinged:
              place.isNextFilled ||
              place.rings.contains(place.id) ||
              place.rings.contains(place.nextId),
        ),
        // Always there as well: a row keeps its state as a selection begins.
        child: Opacity(
          opacity: place.isOff ? FormMetrics.disabledOpacity : 1,
          child: striped,
        ),
      );
    }

    final content = stripe == null ? striped : MergeSemantics(child: striped);

    final body = Container(
      foregroundDecoration: isDropTarget
          ? BoxDecoration(
              border: Border.all(color: colorScheme.primary, width: 2),
              borderRadius: borderRadius,
            )
          : null,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FocusRing(borderRadius: borderRadius, child: content),
          if (!position.isLast)
            Divider(
              height: 1,
              thickness: 1,
              indent: dividerIndent,
              endIndent: 0,
              color: colorScheme.rowDivider,
            ),
        ],
      ),
    );

    final hasCorners = position != RowGroupPosition.middle;

    return Padding(
      padding: EdgeInsets.only(
        left: RowMetrics.groupInset,
        right: RowMetrics.groupInset,
        bottom: position.isLast ? RowMetrics.groupGap : 0,
      ),
      child: _withSecondaryClick(
        hasCorners
            ? Material(
                type: MaterialType.card,
                clipBehavior: Clip.antiAlias,
                color: color,
                borderRadius: borderRadius,
                child: body,
              )
            : ColoredBox(
                color: color,
                child: Material(type: MaterialType.transparency, child: body),
              ),
      ),
    );
  }

  /// The row of the Mac's list column. Every one is clipped, selected or not:
  /// the pointer's hover fills the same rounded rectangle the selection does.
  /// The divider stays outside of it, so a selected row is not cut by one, and
  /// next to a filled or ringed row it keeps its point and is not painted.
  Widget _flat(
    ColorScheme colorScheme,
    Widget content, {
    bool isRinged = false,
    bool isBesideFilledOrRinged = false,
  }) {
    final borderRadius = BorderRadius.circular(ShellMetrics.listRowRadius);
    final isFilled = isSelected || isDropTarget;
    final ring = BoxDecoration(
      border: Border.all(
        color: colorScheme.primary,
        width: ShellMetrics.focusRingWidth,
      ),
      borderRadius: borderRadius,
    );
    return Padding(
      padding: EdgeInsets.only(
        left: ShellMetrics.listInset,
        right: ShellMetrics.listInset,
        bottom: position.isLast ? RowMetrics.groupGap : 0,
      ),
      child: _withSecondaryClick(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Material(
              type: MaterialType.card,
              clipBehavior: Clip.antiAlias,
              color: isFilled
                  ? colorScheme.secondaryContainer
                  : Colors.transparent,
              borderRadius: borderRadius,
              child: Container(
                foregroundDecoration: isDropTarget ? ring : null,
                // Always there, for the row under it keeps its state while a
                // ring comes and goes. The keys' own is not `FocusRing`'s: the
                // list has them and not the row.
                child: DecoratedBox(
                  position: DecorationPosition.foreground,
                  decoration: isRinged ? ring : const BoxDecoration(),
                  child: content,
                ),
              ),
            ),
            if (!position.isLast)
              Divider(
                height: 1,
                thickness: 1,
                indent: dividerIndent,
                endIndent: ShellMetrics.listRowInset,
                color: isFilled || isBesideFilledOrRinged
                    ? Colors.transparent
                    : colorScheme.rowDivider,
              ),
          ],
        ),
      ),
    );
  }

  /// On the press, as the Mac opens a context menu. Kept out of the semantics
  /// tree, where a recogniser of any button reads as a tap action.
  Widget _withSecondaryClick(Widget row) {
    final onClick = onSecondaryClick;
    if (onClick == null || !MacLayout.active) return row;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onSecondaryTapDown: (details) => onClick(details.globalPosition),
      child: row,
    );
  }
}

/// The "Folders" / "Notes" label above a group. Sits in the same list as the
/// rows so a single reorderable sliver can render both, and carries no drag
/// listener, which is what makes it undraggable.
///
/// It adds nothing above itself: the air between two groups is the previous
/// group's [RowMetrics.groupGap], so the first label in a list sits flush
/// under the title rather than a gap below it.
class ContentSectionHeader extends StatelessWidget {
  final String label;

  /// A `SemanticsIds` value for a header a device flow orders rows against —
  /// the categories page's In use and Archived, whose words are translated.
  final String? identifier;

  /// Over rows drawn flat ([ContentRowShell.isFlat]), whose text it starts
  /// with; nothing off the Mac layout.
  final bool isFlat;

  const ContentSectionHeader({
    super.key,
    required this.label,
    this.identifier,
    this.isFlat = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final header = Padding(
      padding: isFlat && MacLayout.active
          ? const EdgeInsets.fromLTRB(
              ShellMetrics.listTextInset,
              0,
              ShellMetrics.listTextInset,
              RowMetrics.sectionLabelBottomPadding,
            )
          : const EdgeInsets.fromLTRB(
              RowMetrics.groupInset + RowMetrics.sectionLabelInset,
              0,
              RowMetrics.groupInset,
              RowMetrics.sectionLabelBottomPadding,
            ),
      child: Text(
        label.toUpperCase(),
        style: theme.textTheme.labelSmall?.copyWith(
          fontSize: RowMetrics.sectionLabelFontSize,
          color: theme.colorScheme.onSurfaceVariant,
          letterSpacing: RowMetrics.sectionLabelLetterSpacing,
          fontWeight: RowMetrics.sectionLabelFontWeight,
        ),
      ),
    );
    // A heading with a level, as the settings kit's section labels are: the
    // level is what reaches TalkBack's heading navigation. It speaks the
    // label as written, as the kit's does: TalkBack can spell a short word
    // in capitals letter by letter.
    return Semantics(
      container: true,
      header: true,
      headingLevel: 2,
      identifier: identifier,
      label: label,
      child: ExcludeSemantics(child: header),
    );
  }
}

/// The trailing end of a folder or smart row: the descendant count, then the
/// chevron that says the row opens something.
///
/// The count keeps a reserved width whether or not it has arrived, so a late
/// answer never reflows the name beside it.
class RowCountChevron extends StatelessWidget {
  final int? count;

  /// What a flat row that can be put in another place has in the chevron's, as
  /// wide as that and the air around it: the count does not move.
  final FlatRowHandle? handle;

  const RowCountChevron({super.key, this.count, this.handle});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    // The outline is 4.33:1 on the light ground of the Mac's list column.
    final color = MacLayout.active
        ? colorScheme.onSurfaceVariant
        : colorScheme.outline;
    final value = count;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        ConstrainedBox(
          constraints: BoxConstraints(minWidth: RowMetrics.countMinWidth),
          child: Text(
            value == null ? '' : '$value',
            textAlign: TextAlign.end,
            maxLines: 1,
            style: TextStyle(
              fontSize: RowMetrics.countFontSize,
              color: color,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ),
        if (handle case final handle?)
          handle
        else ...[
          SizedBox(width: RowMetrics.gap),
          Icon(Icons.chevron_right, size: RowMetrics.chevronSize, color: color),
        ],
      ],
    );
  }
}

/// The drag handle of a flat row, with the air on its near side; the row's own
/// padding is the air on the other.
class FlatRowHandle extends StatelessWidget {
  /// The row's place in the reorderable list.
  final int index;

  const FlatRowHandle({super.key, required this.index});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: ShellMetrics.listHandleGap),
    child: Semantics(
      container: true,
      identifier: SemanticsIds.browserDragHandle(index),
      child: ReorderableDragStartListener(
        index: index,
        // The whole slot takes the press, not the glyph's own box alone.
        child: ColoredBox(
          color: Colors.transparent,
          child: SizedBox.square(
            dimension: FormMetrics.dragHandleSlot,
            child: Icon(
              Icons.drag_handle,
              size: FormMetrics.dragHandleGlyphSize,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ),
    ),
  );
}

/// One row of a row's long-press sheet, or one entry of its menu on the Mac.
class RowAction {
  final IconData? icon;
  final String label;
  final bool isDestructive;
  final VoidCallback onSelected;

  /// A `SemanticsIds` value for an action a device flow takes — Select is
  /// the only road into the browser's selection, and its word is translated.
  final String? identifier;

  /// Off, the action is drawn dimmed and takes no tap — on the partner's
  /// row, where it would write (share surfaces §6.12): disabled, never
  /// hidden.
  final bool enabled;

  /// One line under the label that says why it is off, at full strength.
  final String? caption;

  /// A tick at the row's end — a folder shared by its own mark.
  final bool checked;

  /// Whether it is words and no action ([RowAction.reason]).
  final bool isReason;

  const RowAction({
    required IconData this.icon,
    required this.label,
    required this.onSelected,
    this.isDestructive = false,
    this.identifier,
    this.enabled = true,
    this.caption,
    this.checked = false,
  }) : isReason = false;

  /// [label] in the place of the actions, for a menu: why the row has none.
  /// The sheet has them all, dimmed, and says why at its top.
  const RowAction.reason({required this.label, required this.identifier})
    : icon = null,
      onSelected = _nothing,
      isDestructive = false,
      enabled = false,
      caption = null,
      checked = false,
      isReason = true;

  static void _nothing() {}
}

/// The sheet a long-press on a folder or note row raises, now that neither
/// draws a per-row overflow button.
///
/// The bottom padding is `max(viewInsets, viewPadding)`: either alone leaves
/// the last row under the keyboard or under the gesture bar.
///
/// Content-tall under [FormMetrics.sheetHeightFactor], as every sub-sheet
/// is: Material's default cap of 9/16 of the screen left a note's Delete,
/// the sixth action under the colour strip, below a 360 × 780 phone's edge.
///
/// [headerBuilder], when given, draws between the title's divider and the
/// first action, with a divider of its own beneath. It is a *builder* rather
/// than a widget because the header is interactive — the colour-label strip
/// closes the sheet when a swatch is picked — and only the sheet's own
/// context can pop it.
Future<void> showRowActionSheet(
  BuildContext context, {
  required String title,
  required List<RowAction> actions,
  Widget Function(BuildContext sheetContext)? headerBuilder,
}) {
  final colorScheme = Theme.of(context).colorScheme;
  return showFormSheet<void>(
    context,
    kind: FormSheetKind.olderTall,
    builder: (sheetContext) {
      final media = MediaQuery.of(sheetContext);
      final bottomInset = math.max(
        media.viewInsets.bottom,
        media.viewPadding.bottom,
      );
      return ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: media.size.height * FormMetrics.sheetHeightFactor,
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.only(bottom: bottomInset),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (!MacLayout.active)
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 12),
                  decoration: BoxDecoration(
                    color: colorScheme.onSurfaceVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Text(
                  title,
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.onSurface,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const Divider(),
              if (headerBuilder != null) ...[
                // A container that keeps each swatch a node of its own, so a
                // flow can wait for the band before it taps one.
                Semantics(
                  container: true,
                  explicitChildNodes: true,
                  identifier: SemanticsIds.rowActionLabels,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: headerBuilder(sheetContext),
                  ),
                ),
                const Divider(),
              ],
              for (final action in actions)
                _OneNodeWhenOff(
                  off: !action.enabled,
                  child: Semantics(
                    container: action.identifier != null,
                    identifier: action.identifier,
                    // A tile with no tap drops its button flag: an off action
                    // still says it is a button, and that it is off.
                    button: action.enabled ? null : true,
                    enabled: action.enabled ? null : false,
                    child: ListTile(
                      enabled: action.enabled,
                      leading: Icon(
                        action.icon,
                        // A disabled destructive row reads as off, not as red.
                        color: action.isDestructive && action.enabled
                            ? colorScheme.error
                            : null,
                      ),
                      title: Text(
                        action.label,
                        style: action.isDestructive && action.enabled
                            ? TextStyle(color: colorScheme.error)
                            : null,
                      ),
                      subtitle: action.caption == null
                          ? null
                          : Text(
                              action.caption!,
                              style: TextStyle(
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                      trailing: action.checked
                          ? Icon(
                              Icons.check_rounded,
                              color: colorScheme.primary,
                            )
                          : null,
                      onTap: action.enabled
                          ? () {
                              Navigator.of(sheetContext).pop();
                              action.onSelected();
                            }
                          : null,
                    ),
                  ),
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      );
    },
  );
}

/// Opens [actions] as a context menu with a corner at the global position
/// [at]: the Mac's form of [showRowActionSheet], for a right-click.
///
/// Labels only, as the Mac's context menus are: no icon, caption or tick, and
/// a line before a destructive one that follows one that is not. An action
/// that is off is left out, where the sheet dims it, for the menu has no
/// caption to say why it is off: a row all of whose actions are off passes a
/// [RowAction.reason], and with nothing left at all the menu does not open.
/// The chosen action runs once the menu is closing, as it does from the sheet,
/// and not at all when the row of [context] has left under the open menu (a
/// sync took its note): its callbacks speak for a row that is gone. Where
/// [context] is a page's, [isThere] says whether the row is still one of its
/// list.
Future<void> showRowActionMenu(
  BuildContext context, {
  required Offset at,
  required List<RowAction> actions,
  ValueGetter<bool>? isThere,
}) async {
  final offered = [
    for (final action in actions)
      if (action.enabled || action.isReason) action,
  ];
  if (offered.isEmpty) return;
  final colorScheme = Theme.of(context).colorScheme;
  final chosen = await showFormMenu<RowAction>(
    context,
    at: at,
    isChoice: false,
    selected: null,
    menuWidth: AppTheme.menuWidth,
    items: [
      for (final (index, action) in offered.indexed)
        if (action.isReason)
          FormMenuItem.reason(
            value: action,
            label: action.label,
            identifier: action.identifier,
            color: colorScheme.onSurfaceVariant,
          )
        else
          FormMenuItem(
            value: action,
            label: action.label,
            identifier: action.identifier,
            color: action.isDestructive ? colorScheme.error : null,
            dividerBefore:
                action.isDestructive &&
                index > 0 &&
                !offered[index - 1].isDestructive,
          ),
    ],
  );
  if (!context.mounted || !(isThere?.call() ?? true)) return;
  chosen?.onSelected();
}

/// The actions of one row, for a menu a page opens on it: [page] outlives the
/// row, which a lazy list drops as it is scrolled away, and [isThere] says
/// whether what the row stands for is still in the list.
typedef RowActionsBuilder =
    List<RowAction> Function(BuildContext page, ValueGetter<bool> isThere);

/// A click on a flat row, which [open]s it unless the page has it mean
/// something else.
typedef RowClick = void Function(VoidCallback open);

/// Opens the menu of a flat row at the pointer's global position [at].
typedef RowMenuOpener = void Function(Offset at, RowActionsBuilder actions);

/// Opens the menu of the flat row [id] from its [page], and rings the row for
/// as long as it is open.
///
/// From the page's own context, for a row that is scrolled away under its open
/// menu is unmounted, and is still in the list: [isThere] says so.
void openRowMenu(
  BuildContext page, {
  required String id,
  required RingedRows rings,
  required Offset at,
  required RowActionsBuilder actions,
  required ValueGetter<bool> isThere,
}) => unawaited(
  rings.whileMenu(
    id,
    () => showRowActionMenu(
      page,
      at: at,
      actions: actions(page, isThere),
      isThere: isThere,
    ),
  ),
);

/// A row's actions on either layout, for a surface that does not ask which one
/// it is on: the context menu at the pointer when the Mac hands over a position
/// ([ContentRowShell.onSecondaryClick]'s), the sheet in every other case. A row
/// of the Mac's list column takes no long press, and has [openRowMenu].
///
/// The menu has no room for [headerBuilder]'s controls: what they do has to
/// be reachable another way on the Mac.
///
/// The menu drops the chosen action once [context] is unmounted. A lazy list
/// unmounts a row that is only pushed out of its built range, so a page
/// passes a context that outlives its rows — its own.
Future<void> showRowActions(
  BuildContext context, {
  required String title,
  required List<RowAction> actions,
  Widget Function(BuildContext sheetContext)? headerBuilder,
  Offset? at,
}) => at != null && MacLayout.active
    ? showRowActionMenu(context, at: at, actions: actions)
    : showRowActionSheet(
        context,
        title: title,
        actions: actions,
        headerBuilder: headerBuilder,
      );

/// An off action of [showRowActionSheet] as one node: a tile with no tap
/// keeps a node of its own for its label, and the button and "off" flags
/// set around it would stand apart from it — or, with no identifier to make
/// them a container, merge into the sheet. Merged, it is announced as a
/// button that is off, by its label.
class _OneNodeWhenOff extends StatelessWidget {
  final bool off;
  final Widget child;

  const _OneNodeWhenOff({required this.off, required this.child});

  @override
  Widget build(BuildContext context) =>
      off ? MergeSemantics(child: child) : child;
}

/// "From {name} · Read only": the one line that says a page or a sheet shows
/// the partner's folder or note, and why nothing on it writes (share surfaces
/// §6.13, decision fc). Pinned under the note editor's bar and a partner
/// folder page's, and — [banded] off — in a partner row's long-press sheet.
///
/// Its text is known before the first frame, so its height is fixed for the
/// visit; a long name or an address wraps, up to
/// [RowMetrics.sharedLineMaxLines].
class SharedReadOnlyLine extends StatelessWidget {
  /// The partner the face draws; null draws the person glyph.
  final AppUser? partner;

  final String text;

  /// The band behind the line, one tone off the page ground; off inside a
  /// sheet, whose own ground already sets it apart.
  final bool banded;

  /// Whether the ground under the line is the row group's, as a list's is in a
  /// column of the Mac's shell. That is the dark band's own tone, which would
  /// not show on it. The line starts there with the text of the flat rows.
  final bool onRowGroup;

  /// A `SemanticsIds` value for the line's one node.
  final String? identifier;

  const SharedReadOnlyLine({
    super.key,
    required this.partner,
    required this.text,
    this.banded = true,
    this.onRowGroup = false,
    this.identifier,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final band = onRowGroup || colorScheme.brightness == Brightness.light
        ? colorScheme.surfaceContainerHigh
        : colorScheme.surfaceContainer;
    return Semantics(
      container: true,
      identifier: identifier,
      label: text,
      child: ExcludeSemantics(
        child: ColoredBox(
          color: banded ? band : Colors.transparent,
          child: Padding(
            padding: onRowGroup
                ? RowMetrics.sharedLinePadding.copyWith(
                    left: ShellMetrics.listTextInset,
                    right: ShellMetrics.listTextInset,
                  )
                : RowMetrics.sharedLinePadding,
            child: Row(
              children: [
                UserAvatar(
                  user: partner ?? const AppUser(uid: ''),
                  radius: RowMetrics.partnerAvatarRadius,
                ),
                const SizedBox(width: RowMetrics.sharedLineGap),
                Expanded(
                  child: Text(
                    text,
                    maxLines: RowMetrics.sharedLineMaxLines,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: RowMetrics.secondLineFontSize,
                      fontWeight: FontWeight.w400,
                      color: colorScheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A row that is lifted by its handle, with the [count] of those that go with
/// it, itself among them. Alone it is [child] as it is.
///
/// On the Mac the number is at the row's start: at its end is the handle that
/// is held.
class DraggedCountBadge extends StatelessWidget {
  final int count;
  final Widget child;

  const DraggedCountBadge({
    super.key,
    required this.count,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return child;
    final colorScheme = Theme.of(context).colorScheme;
    final isMac = MacLayout.active;
    return Material(
      color: Colors.transparent,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          child,
          Positioned(
            top: isMac ? ShellMetrics.dragBadgeOffset.dy : 0,
            left: isMac ? ShellMetrics.dragBadgeOffset.dx : null,
            right: isMac ? null : 12,
            child: Container(
              padding: isMac
                  ? ShellMetrics.dragBadgePadding
                  : const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: colorScheme.primary,
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                '$count',
                // Larger it would lie on the first letter of the title.
                textScaler: isMac
                    ? MediaQuery.textScalerOf(
                        context,
                      ).clamp(maxScaleFactor: ShellMetrics.toolbarMaxTextScale)
                    : null,
                style: TextStyle(
                  color: colorScheme.onPrimary,
                  fontWeight: FontWeight.bold,
                  fontSize: isMac ? ShellMetrics.dragBadgeTextSize : 12,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A row of the Mac's list, by which all that is picked, [items], is dragged
/// onto a folder: as soon as the pointer moves with the button down. Escape
/// gives the drag up, with what is picked as it was.
///
/// Around every row, picked or not, and in one shape through a drag: a row
/// that is built anew as it is picked loses its hover and the keys. [items]
/// is null on one that is not picked, which nothing lifts.
class PickedRowDrag extends StatefulWidget {
  final Set<MovableItemRef>? items;

  /// Whether what is picked is under way, by this row or by another.
  final bool isDragged;

  /// Told as a drag by this row begins, and as it ends, by when the row can
  /// be gone from the list.
  final ValueChanged<bool>? onDrag;

  final FlatRow flat;
  final Widget child;

  const PickedRowDrag({
    super.key,
    required this.items,
    required this.isDragged,
    required this.onDrag,
    required this.flat,
    required this.child,
  });

  @override
  State<PickedRowDrag> createState() => _PickedRowDragState();
}

class _PickedRowDragState extends State<PickedRowDrag> {
  /// The press on the row that a drag begins with.
  int? _pointer;

  /// A mouse has the whole row to take it by, and the chip would start a
  /// column's width away from it at the row's corner.
  static Offset _besidePointer(
    Draggable<Object> draggable,
    BuildContext context,
    Offset position,
  ) => -ShellMetrics.dragChipOffset;

  void _began() {
    FocusManager.instance.addEarlyKeyEventHandler(_onKey);
    widget.onDrag?.call(true);
  }

  /// Told too when the row was scrolled away under its drag, which goes on
  /// without it.
  void _ended() {
    FocusManager.instance.removeEarlyKeyEventHandler(_onKey);
    // A folder that left under the drag heard of no leaving, and would have
    // the lines beside it hidden when it comes back.
    widget.flat.rings.dropTarget = null;
    widget.onDrag?.call(false);
  }

  /// Before whoever has the keys: the Escape that gives the drag up is not to
  /// end the selection too.
  KeyEventResult _onKey(KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (_pointer case final pointer?) {
      GestureBinding.instance.cancelPointer(pointer);
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (event) => _pointer = event.pointer,
    child: Opacity(
      opacity: widget.isDragged ? ShellMetrics.draggedOpacity : 1,
      child: _PointerDraggable(
        data: widget.items,
        maxSimultaneousDrags: widget.items == null ? 0 : 1,
        dragAnchorStrategy: _besidePointer,
        onDragStarted: _began,
        onDragCompleted: _ended,
        onDraggableCanceled: (_, _) => _ended(),
        feedback: Material(
          color: Colors.transparent,
          child: DragFeedbackChip(count: widget.items?.length ?? 0),
        ),
        child: widget.child,
      ),
    ),
  );
}

/// Lifts past [ShellMetrics.dragSlop], so that a click that slips stays one.
class _PointerDraggable extends Draggable<Set<MovableItemRef>> {
  const _PointerDraggable({
    required super.data,
    required super.maxSimultaneousDrags,
    required super.dragAnchorStrategy,
    required super.onDragStarted,
    required super.onDragCompleted,
    required super.onDraggableCanceled,
    required super.feedback,
    required super.child,
  });

  @override
  MultiDragGestureRecognizer createRecognizer(
    GestureMultiDragStartCallback onStart,
  ) => _PointerDragRecognizer()..onStart = onStart;
}

class _PointerDragRecognizer extends MultiDragGestureRecognizer {
  _PointerDragRecognizer() : super(debugOwner: null);

  @override
  MultiDragPointerState createNewPointerState(PointerDownEvent event) =>
      _PointerDragState(event.position, event.kind, gestureSettings);

  @override
  String get debugDescription => 'pointer drag';
}

class _PointerDragState extends MultiDragPointerState {
  _PointerDragState(super.initialPosition, super.kind, super.gestureSettings);

  @override
  void checkForResolutionAfterMove() {
    if (pendingDelta!.distance > ShellMetrics.dragSlop) {
      resolve(GestureDisposition.accepted);
    }
  }

  @override
  void accepted(GestureMultiDragStartCallback starter) =>
      starter(initialPosition);
}

/// A selected card by which all that is selected, [items], is dragged onto a
/// folder, after a long press.
class SelectionDraggable extends StatelessWidget {
  final Set<MovableItemRef> items;
  final Widget child;

  const SelectionDraggable({
    super.key,
    required this.items,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    return LongPressDraggable<Set<MovableItemRef>>(
      data: items,
      delay: const Duration(milliseconds: 250),
      feedback: Material(
        color: Colors.transparent,
        child: DragFeedbackChip(count: items.length),
      ),
      childWhenDragging: Opacity(opacity: 0.4, child: child),
      child: child,
    );
  }
}

/// Floating chip displayed under the user's finger while a selection batch
/// is being dragged onto a target folder. Beside the Mac's pointer it is
/// smaller, for the name of the folder under it to be read.
class DragFeedbackChip extends StatelessWidget {
  final int count;

  const DragFeedbackChip({super.key, required this.count});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isMac = MacLayout.active;
    return Card(
      elevation: 8,
      margin: isMac ? EdgeInsets.zero : null,
      color: colorScheme.primary,
      child: Padding(
        padding: isMac
            ? ShellMetrics.dragChipPadding
            : const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.drag_indicator, color: colorScheme.onPrimary, size: 18),
            const SizedBox(width: 8),
            Text(
              '$count',
              style: TextStyle(
                color: colorScheme.onPrimary,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
