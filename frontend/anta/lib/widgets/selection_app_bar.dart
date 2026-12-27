import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../services/shell_controller.dart';
import 'unified_app_bars.dart';

/// App bar shown while the folder content page is in selection mode.
///
/// It is a box app bar, not a sliver: selection mode drops
/// `FolderSliverAppBar` entirely, because a large title that scrolls away
/// would take the selection count with it. It hands [UnifiedAppBar.main] the
/// page's own ground, which is what the collapsed browser bar sits on too — and
/// the list's toolbar in a column of the Mac's shell — so the swap is visually
/// seamless.
class SelectionAppBar extends StatelessWidget implements PreferredSizeWidget {
  final int count;
  final bool allSelected;
  final VoidCallback onCancel;
  final VoidCallback onSelectAll;
  final VoidCallback onDeselectAll;

  const SelectionAppBar({
    super.key,
    required this.count,
    required this.allSelected,
    required this.onCancel,
    required this.onSelectAll,
    required this.onDeselectAll,
  });

  /// What the page's swap compensation measures the tall sliver against.
  static double get height => AppBarMetrics.toolbarHeight;

  @override
  Size get preferredSize => Size.fromHeight(height);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return UnifiedAppBar.main(
      automaticallyImplyLeading: false,
      toolbarHeight: height,
      backgroundColor: ShellSeat.of(context) == null
          ? colorScheme.pageGround
          : colorScheme.rowGroup,
      leading: IconButton(
        icon: const Icon(Icons.close_rounded),
        iconSize: AppBarMetrics.glyphSize,
        onPressed: onCancel,
        tooltip: MaterialLocalizations.of(context).cancelButtonLabel,
      ),
      title: Text(
        '$count',
        style: TextStyle(
          fontSize: AppBarMetrics.titleFontSize,
          fontWeight: AppBarMetrics.titleFontWeight,
        ),
      ),
      actions: [
        IconButton(
          icon: Icon(
            allSelected ? Icons.deselect_rounded : Icons.select_all_rounded,
          ),
          iconSize: AppBarMetrics.glyphSize,
          onPressed: allSelected ? onDeselectAll : onSelectAll,
        ),
      ],
    );
  }
}
