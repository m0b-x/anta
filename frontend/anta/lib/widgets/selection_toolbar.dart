import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../services/shell_controller.dart';
import 'automation_id.dart';
import 'content_rows.dart';
import 'toolbar_ends.dart';
import 'toolbar_title.dart';
import 'unified_app_bars.dart';

/// The Mac's bar over a list while rows of it are picked. The list's [title]
/// stays, and under it is how many they are. What is done with them takes the
/// place of what is made in the list, all of it off while nothing is picked.
///
/// While the sidebar is away the bar begins after the window's own buttons,
/// and More has what it has no room for. With a way back before the title that
/// is all but the move: any button more, and the count would be cut in every
/// language.
class SelectionToolbar extends StatelessWidget implements PreferredSizeWidget {
  const SelectionToolbar({
    super.key,
    required this.title,
    required this.count,
    required this.onMove,
    required this.onLabel,
    required this.onSendCopy,
    required this.onDelete,
  });

  final String title;
  final int count;
  final VoidCallback onMove;
  final VoidCallback onLabel;
  final VoidCallback onSendCopy;
  final VoidCallback onDelete;

  @override
  Size get preferredSize => Size.fromHeight(AppBarMetrics.toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final seat = ShellSeat.of(context)!.seat;
    return ListenableBuilder(
      listenable: seat.moves,
      builder: (context, _) => _buildBar(context, hasBack: seat.below != null),
    );
  }

  Widget _buildBar(BuildContext context, {required bool hasBack}) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final isSidebarAway = ToolbarEnds.of(context).leading > 0;
    Widget button(
      String identifier,
      IconData icon,
      String tooltip,
      VoidCallback act, {
      Color? color,
    }) => AutomationId(
      identifier: identifier,
      child: IconButton(
        icon: Icon(icon),
        color: color,
        tooltip: tooltip,
        onPressed: count > 0 ? act : null,
      ),
    );
    return UnifiedAppBar.main(
      backgroundColor: colors.rowGroup,
      excludeHeaderSemantics: true,
      labelsBack: false,
      pageTitle: title,
      title: ToolbarTitle(title: title, subtitle: l10n.selectedCount(count)),
      actions: [
        button(
          SemanticsIds.selectionMove,
          Icons.drive_file_move_outline,
          l10n.moveSelected,
          onMove,
        ),
        if (!isSidebarAway) ...[
          button(
            SemanticsIds.selectionLabel,
            Icons.label_outline,
            l10n.labelSelected,
            onLabel,
          ),
          button(
            SemanticsIds.selectionSendCopy,
            Icons.share_outlined,
            l10n.shareSelected,
            onSendCopy,
          ),
        ],
        if (!isSidebarAway || !hasBack)
          button(
            SemanticsIds.selectionDelete,
            Icons.delete_outline,
            l10n.deleteSelected,
            onDelete,
            color: colors.error,
          ),
        if (isSidebarAway)
          Builder(
            builder: (anchor) => button(
              SemanticsIds.folderMore,
              Icons.more_vert,
              l10n.options,
              () => _showMore(anchor, hasDelete: hasBack),
            ),
          ),
      ],
    );
  }

  void _showMore(BuildContext anchor, {required bool hasDelete}) {
    final l10n = AppLocalizations.of(anchor)!;
    final button = anchor.findRenderObject()! as RenderBox;
    unawaited(
      showRowActionMenu(
        anchor,
        at: button.localToGlobal(button.size.bottomLeft(Offset.zero)),
        actions: [
          RowAction(
            icon: Icons.label_outline,
            label: l10n.labelAction,
            identifier: SemanticsIds.selectionLabel,
            onSelected: onLabel,
          ),
          RowAction(
            icon: Icons.share_outlined,
            label: l10n.shareSelected,
            identifier: SemanticsIds.selectionSendCopy,
            onSelected: onSendCopy,
          ),
          if (hasDelete)
            RowAction(
              icon: Icons.delete_outline,
              label: l10n.delete,
              identifier: SemanticsIds.selectionDelete,
              isDestructive: true,
              onSelected: onDelete,
            ),
        ],
      ),
    );
  }
}
