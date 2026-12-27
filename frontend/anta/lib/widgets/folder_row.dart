import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../bloc/import_export/import_export_bloc.dart';
import '../bloc/import_export/import_export_event.dart';
import '../bloc/optimized_folder/optimized_folder_bloc.dart';
import '../bloc/optimized_folder/optimized_folder_event.dart';
import '../constants/app_colors.dart';
import '../constants/label_appearance.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../controllers/list_commands.dart';
import '../controllers/selection_controller.dart';
import '../l10n/app_localizations.dart';
import '../models/folder.dart';
import '../models/item_label.dart';
import '../models/label_style.dart';
import '../models/movable_item.dart';
import '../models/partner_look.dart';
import '../services/app_navigator.dart';
import '../services/folder_storage_service.dart';
import '../services/move_coordinator.dart';
import '../services/settings_service.dart';
import '../utils/custom_snackbar.dart';
import '../utils/share_copy.dart';
import 'app_dialogs.dart';
import 'content_rows.dart';
import 'cut_text_tooltip.dart';
import 'flat_row.dart';
import 'folder_overflow_menu.dart' show FolderShareEntry;
import 'label_dot.dart';
import 'label_swatch_strip.dart';
import 'row_share_mark.dart';

/// One folder in the browser's list.
///
/// The count is handed in rather than fetched: a page of rows used to issue
/// two queries each, and the page now reads every row's descendant-inclusive
/// note count in a single statement. A null [noteCount] means "not answered
/// yet" and draws nothing — the trailing slot keeps its width either way, so
/// a late answer moves neither the name beside it nor the rows below.
class FolderRow extends StatelessWidget implements ListRow {
  final Folder folder;
  final String? parentId;
  final int? noteCount;
  final RowGroupPosition groupPosition;
  final VoidCallback onReturn;
  final bool isReorderMode;
  final int? index;

  /// True while a multi-selection drag is in flight on the parent list, so a
  /// selected passenger row can dim and follow the lifted one.
  final bool isMultiDragging;

  final SelectionController? selection;
  final void Function(MovableItemRef ref)? onLongPressItem;
  final void Function(MovableItemRef ref)? onTapInSelection;
  final Future<void> Function(Folder target, Set<MovableItemRef> dropped)?
  onAcceptDrop;

  /// How the page draws whose a row is ([RowShareMark]), read once by the
  /// page; null — an account that shares nothing — draws the row as it
  /// always was.
  final PartnerLook? partnerLook;

  /// The sheet's share entry for a folder of mine, as the page resolves it
  /// when the sheet opens; null leaves it out (`FolderShareEntry`).
  final FolderShareEntry? Function()? partnerShare;
  final VoidCallback? onPartnerShare;

  /// Draws the row flat, for a list in a column of the Mac's shell; null is
  /// the card.
  final FlatRow? flat;

  /// Opens the menu of a flat row, which takes no long press.
  final RowMenuOpener? onMenu;

  /// Handed a click on a flat row and what it opens, for the page to say what
  /// it means: a key can be held with it. Null opens the folder.
  final RowClick? onClick;

  /// Told as what is picked is lifted by this flat row and let go.
  final ValueChanged<bool>? onDrag;

  const FolderRow({
    super.key,
    required this.folder,
    required this.onReturn,
    required this.groupPosition,
    this.parentId,
    this.noteCount,
    this.isReorderMode = false,
    this.index,
    this.isMultiDragging = false,
    this.selection,
    this.onLongPressItem,
    this.onTapInSelection,
    this.onAcceptDrop,
    this.partnerLook,
    this.partnerShare,
    this.onPartnerShare,
    this.flat,
    this.onMenu,
    this.onClick,
    this.onDrag,
  });

  @override
  String get id => folder.id;

  @override
  bool get isTheirs => folder.fromPartner;

  @override
  ItemLabel get label => folder.label;

  /// Opens the folder, from a [context] of the page or of the row.
  @override
  void open(BuildContext context) => unawaited(
    AppNavigator.toFolder(
      context,
      folderId: folder.id,
      title: folder.name,
      fromPartner: folder.fromPartner,
    ).then((_) {
      if (context.mounted) onReturn();
    }),
  );

  MovableItemRef get _ref => MovableItemRef(
    kind: MovableItemKind.folder,
    id: folder.id,
    name: folder.name,
    currentParentId: parentId,
  );

  /// Every row subscribes, labelled or not, so the root widget type never
  /// changes with the label and a folder's first label rebuilds the row in
  /// place rather than remounting its [DragTarget] under a drag.
  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<LabelStyle>(
      valueListenable: LabelAppearance.style,
      builder: (context, style, _) => _buildRow(
        context,
        LabelRowDecoration.resolve(context, label: folder.label, style: style),
      ),
    );
  }

  Widget _buildRow(BuildContext context, LabelRowDecoration decoration) {
    final isSelecting = selection != null && selection!.isActive;
    final isSelected = selection != null && selection!.contains(_ref);
    final colorScheme = Theme.of(context).colorScheme;
    final look = partnerLook;
    final mark = look == null
        ? null
        : RowShareMark.forFolder(folder, look, AppLocalizations.of(context)!);
    Widget labelled(Widget content) => mark?.labelled(content) ?? content;
    final flat = this.flat;
    final isFlat = flat != null;
    Widget inFull(Text text) => isFlat ? CutTextTooltip(child: text) : text;

    Widget buildRow({bool isDropTarget = false}) => ContentRowShell(
      position: groupPosition,
      isSelected: isSelected,
      isDropTarget: isDropTarget,
      isFlat: isFlat,
      flat: flat,
      dividerIndent: isFlat
          ? ShellMetrics.listRowInset + RowMetrics.glyphSize + RowMetrics.gap
          : RowMetrics.dividerIndentWithGlyph,
      edgeStripe: decoration.stripeColor,
      edgeStripeSemantics: decoration.stripeSemantics,
      onSecondaryClick: onMenu == null ? null : openMenu,
      child: InkWell(
        hoverColor: isFlat && (isSelected || isDropTarget)
            ? flatRowFilledHover(colorScheme)
            : null,
        focusColor: isFlat ? Colors.transparent : null,
        canRequestFocus: !isFlat,
        onTap: isFlat && onClick != null
            ? () => onClick!(() => open(context))
            : isSelecting
            ? () => onTapInSelection?.call(_ref)
            : () => open(context),
        onLongPress: isFlat
            ? null
            : () {
                if (isSelecting) {
                  onTapInSelection?.call(_ref);
                } else {
                  _showActionSheet(context);
                }
              },
        child: labelled(
          ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: RowMetrics.singleLineMinHeight,
            ),
            child: Padding(
              padding: !isFlat
                  ? RowMetrics.singleLinePadding
                  : isReorderMode
                  ? ShellMetrics.listSingleLinePadding.copyWith(
                      right: ShellMetrics.listHandleGap,
                    )
                  : ShellMetrics.listSingleLinePadding,
              child: Row(
                children: [
                  isSelected && !isFlat
                      ? Icon(
                          Icons.check_circle,
                          size: RowMetrics.glyphSize,
                          color: colorScheme.primary,
                        )
                      : Icon(
                          Icons.folder_outlined,
                          size: RowMetrics.glyphSize,
                          color: AppColors.folderIcon(context),
                        ),
                  SizedBox(width: RowMetrics.gap),
                  Expanded(
                    child: inFull(
                      Text(
                        folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: RowMetrics.titleFontSize,
                          fontWeight: FontWeight.w400,
                          color: isFlat && (isSelected || isDropTarget)
                              ? colorScheme.onSecondaryContainer
                              : colorScheme.onSurface,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: RowMetrics.gap),
                  _buildTrailing(context, decoration, mark),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    Widget wrapDraggable(Widget row) {
      if (flat != null) {
        return PickedRowDrag(
          items: isSelected ? selection!.items : null,
          isDragged: isMultiDragging && isSelected,
          onDrag: onDrag,
          flat: flat,
          child: row,
        );
      }
      if (!(isSelecting && isSelected)) return row;
      return SelectionDraggable(items: selection!.items, child: row);
    }

    Widget result = wrapDraggable(buildRow());

    if (onAcceptDrop != null) {
      final idle = result;
      result = DragTarget<Set<MovableItemRef>>(
        onWillAcceptWithDetails: (details) {
          final takes = !details.data.any(
            (r) => r.kind == MovableItemKind.folder && r.id == folder.id,
          );
          if (takes) flat?.rings.dropTarget = flat.id;
          return takes;
        },
        onLeave: flat == null ? null : (_) => flat.rings.dropTarget = null,
        onAcceptWithDetails: (details) {
          flat?.rings.dropTarget = null;
          onAcceptDrop!(folder, details.data);
        },
        builder: (context, candidate, rejected) {
          if (candidate.isEmpty) return idle;
          return wrapDraggable(buildRow(isDropTarget: true));
        },
      );
    }

    if (isMultiDragging && isSelected && !isFlat) {
      result = AnimatedScale(
        duration: const Duration(milliseconds: 150),
        scale: 0.96,
        child: AnimatedOpacity(
          duration: const Duration(milliseconds: 150),
          opacity: 0.55,
          child: result,
        ),
      );
    }

    if (flat != null) {
      return FlatRowNode(
        flat: flat,
        identifier: SemanticsIds.browserRow(folder.id),
        isSelected: isSelected,
        child: result,
      );
    }
    // A container, not a merge: the drag handle stays a node of its own.
    return Semantics(
      container: true,
      identifier: SemanticsIds.browserRow(folder.id),
      child: result,
    );
  }

  /// The count — or the drag handle — after [mark]'s sign or face, which
  /// stands before it as one more fact of the row (§16.8).
  Widget _buildTrailing(
    BuildContext context,
    LabelRowDecoration decoration,
    RowShareMark? mark,
  ) {
    final count = flat != null
        ? RowCountChevron(
            count: noteCount,
            handle: isReorderMode ? FlatRowHandle(index: index ?? 0) : null,
          )
        : isReorderMode
        ? Semantics(
            container: true,
            identifier: SemanticsIds.browserDragHandle(index ?? 0),
            child: ReorderableDragStartListener(
              index: index ?? 0,
              child: Icon(
                Icons.drag_handle,
                size: RowMetrics.glyphSize,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          )
        : RowCountChevron(count: noteCount);
    final sign = mark?.trailing(context);
    final trailing = sign == null
        ? count
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              sign,
              const SizedBox(width: RowMetrics.shareMarkGap),
              count,
            ],
          );

    if (!decoration.showsDot) return trailing;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        LabelDot(label: folder.label),
        SizedBox(width: RowMetrics.gap),
        trailing,
      ],
    );
  }

  /// The rename / move / share / delete sheet a long-press raises, with
  /// *Select* at the top where the page offers a selection mode — the row's
  /// own menu button is gone, so this is the only way into either.
  /// The partner's folder raises the same sheet with every write disabled —
  /// Select too, which leads only to writes — and the reason said once at
  /// its top in place of the colour strip, a label being a write (§16.8).
  Future<void> _showActionSheet(BuildContext context) async {
    await showRowActionSheet(
      context,
      title: folder.name,
      headerBuilder: (sheetContext) => folder.fromPartner
          ? SharedReadOnlyLine(
              partner: partnerLook?.partner,
              text: _onlyTheirs(sheetContext),
              banded: false,
            )
          : LabelSwatchStrip(
              value: folder.label,
              onChanged: (label) {
                Navigator.of(sheetContext).pop();
                setLabel(context, label);
              },
            ),
      actions: _actions(context, isThere: () => context.mounted),
    );
  }

  /// Why nothing on the partner's folder writes.
  String _onlyTheirs(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return l10n.shareOnlyPartnerChanges(
      ShareCopy.partnerName(l10n, partnerLook?.name),
    );
  }

  /// The row's own menu at the pointer, on the Mac. What a menu cannot hold,
  /// the sheet's strip, is an entry of it. The partner's folder has no action
  /// that is on, and says so: a click that opened nothing would look broken.
  @override
  void openMenu(Offset at) => onMenu?.call(
    at,
    (page, isThere) => folder.fromPartner
        ? [
            RowAction.reason(
              label: _onlyTheirs(page),
              identifier: SemanticsIds.rowActionReason,
            ),
          ]
        : _actions(
            page,
            isThere: isThere,
            onLabel: () => unawaited(
              flat?.rings.whileMenu(
                folder.id,
                () => _chooseLabel(page, at: at, isThere: isThere),
              ),
            ),
          ),
  );

  Future<void> _chooseLabel(
    BuildContext context, {
    required Offset at,
    required ValueGetter<bool> isThere,
  }) async {
    final label = await showLabelMenu(context, at: at, value: folder.label);
    if (label == null || !context.mounted || !isThere()) return;
    setLabel(context, label);
  }

  @override
  void setLabel(BuildContext context, ItemLabel label) {
    if (label == folder.label) return;
    context.read<OptimizedFolderBloc>().add(
      SetOptimizedFolderLabel(folderId: folder.id, label: label),
    );
  }

  /// What the sheet and the menu offer, from a [context] that outlives what is
  /// chosen, while [isThere] says the folder is still in the list. [onLabel]
  /// is the menu's, for the sheet has its colour strip.
  List<RowAction> _actions(
    BuildContext context, {
    required ValueGetter<bool> isThere,
    VoidCallback? onLabel,
  }) {
    final l10n = AppLocalizations.of(context)!;
    final enterSelection = onLongPressItem;
    final theirs = folder.fromPartner;
    final share = partnerShare?.call();
    return [
      if (enterSelection != null || theirs)
        RowAction(
          icon: Icons.check_circle_outline,
          label: l10n.select,
          identifier: SemanticsIds.rowActionSelect,
          enabled: !theirs,
          onSelected: () => enterSelection?.call(_ref),
        ),
      RowAction(
        icon: Icons.edit_rounded,
        label: l10n.rename,
        identifier: SemanticsIds.rowActionRename,
        enabled: !theirs,
        onSelected: () => unawaited(rename(context, isThere)),
      ),
      if (onLabel != null)
        RowAction(
          icon: Icons.label_outline_rounded,
          label: l10n.labelAction,
          identifier: SemanticsIds.rowActionLabel,
          enabled: !theirs,
          onSelected: onLabel,
        ),
      RowAction(
        icon: Icons.drive_file_move_outlined,
        label: l10n.moveToFolder,
        identifier: SemanticsIds.rowActionMove,
        enabled: !theirs,
        onSelected: () => move(context, isThere),
      ),
      if (share != null && !theirs)
        RowAction(
          icon: Icons.group_rounded,
          label: share.label,
          identifier: SemanticsIds.rowActionShare,
          enabled: share.enabled,
          caption: share.caption,
          checked: share.checked,
          onSelected: () => onPartnerShare?.call(),
        ),
      RowAction(
        icon: Icons.share_rounded,
        label: l10n.shareFolder,
        identifier: SemanticsIds.rowActionSendCopy,
        enabled: !theirs,
        onSelected: () => sendCopy(context, isThere),
      ),
      RowAction(
        icon: Icons.delete_rounded,
        label: l10n.delete,
        identifier: SemanticsIds.rowActionDelete,
        isDestructive: true,
        enabled: !theirs,
        onSelected: () => confirmDelete(context, isThere),
      ),
    ];
  }

  @override
  void move(BuildContext context, ValueGetter<bool> isThere) => unawaited(
    MoveCoordinator.moveFolder(
      context,
      folder: folder,
      currentParentId: parentId,
      isThere: isThere,
    ),
  );

  /// Sent as it is, for a folder's copy has one format and nothing is asked.
  @override
  void sendCopy(BuildContext context, ValueGetter<bool> isThere) => context
      .read<ImportExportBloc>()
      .add(ExportFolderRequested(folderId: folder.id, share: true));

  @override
  Future<bool> rename(BuildContext context, ValueGetter<bool> isThere) async {
    final l10n = AppLocalizations.of(context)!;
    final name = await AppDialogs.textInput(
      context,
      title: l10n.renameFolder,
      hintText: l10n.enterNewName,
      initialValue: folder.name,
    );
    if (name == null || name.trim().isEmpty) return false;
    if (!context.mounted || !isThere()) return false;
    final trimmed = name.trim();
    if (trimmed.toLowerCase() == folder.name.trim().toLowerCase()) {
      return false;
    }
    final exists = await GetIt.I<FolderStorageService>()
        .folderNameExistsInParent(
          parentId: parentId,
          name: trimmed,
          excludeId: folder.id,
        );
    if (!context.mounted || !isThere()) return false;
    if (exists) {
      CustomSnackbar.showError(context, l10n.folderNameAlreadyExists(trimmed));
      return false;
    }
    context.read<OptimizedFolderBloc>().add(
      UpdateOptimizedFolder(folderId: folder.id, name: trimmed),
    );
    return true;
  }

  /// Asks first unless "Confirm before delete" is off (record D24); off, the
  /// note count only the dialog shows is not looked up either.
  @override
  void confirmDelete(BuildContext context, ValueGetter<bool> isThere) async {
    final l10n = AppLocalizations.of(context)!;
    final settings = await SettingsService.getInstance();
    final confirm = await settings.getConfirmDelete();
    if (!context.mounted || !isThere()) return;
    if (confirm) {
      // The dialog cannot be dismissed, so it is popped through the
      // navigator taken now, whatever the count does: a read that throws, or
      // a row unmounted during it, must not leave it up for good.
      final navigator = Navigator.of(context);
      AppDialogs.showLoading(context, message: l10n.loadingContent);
      int? noteCount;
      Object? failure;
      try {
        noteCount = await GetIt.I<FolderStorageService>()
            .getNoteCountForDeletion(folder.id);
      } catch (e, st) {
        debugPrint('[FolderRow] delete note count failed: $e\n$st');
        failure = e;
      } finally {
        navigator.pop();
      }
      if (!context.mounted || !isThere()) return;
      if (noteCount == null) {
        CustomSnackbar.showError(context, l10n.error('$failure'));
        return;
      }

      final confirmed = await AppDialogs.confirm(
        context,
        title: l10n.deleteFolder,
        content: noteCount > 0
            ? l10n.deleteFolderWithNotesConfirm(folder.name, noteCount)
            : l10n.deleteFolderConfirm(folder.name),
        confirmText: l10n.delete,
        isDestructive: true,
      );
      if (!confirmed || !context.mounted || !isThere()) return;
    }
    context.read<OptimizedFolderBloc>().add(
      DeleteOptimizedFolder(folderId: folder.id, parentId: parentId),
    );
  }
}
