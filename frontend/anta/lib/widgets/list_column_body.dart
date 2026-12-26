import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import 'focus_ring.dart';

/// The body of a list page in the Mac's list column, under its toolbar: what
/// stays in place above the list, and the list with the line that parts the
/// two while it is scrolled.
class ListColumnBody extends StatelessWidget {
  const ListColumnBody({
    super.key,
    required this.controller,
    this.pinned = const [],
    this.hasEdge = true,
    required this.child,
  });

  /// The one [child] scrolls by.
  final ScrollController controller;

  final List<Widget> pinned;

  /// False for a list that begins with a bar of its own.
  final bool hasEdge;

  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      // One child whatever is in it, so that the list keeps its place in the
      // tree, and with it its offset.
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: pinned,
      ),
      Expanded(
        child: Stack(
          fit: StackFit.expand,
          children: [
            child,
            if (hasEdge)
              Align(
                alignment: Alignment.topCenter,
                child: _ScrollEdge(controller: controller),
              ),
          ],
        ),
      ),
    ],
  );
}

/// Drawn over the list and taking no room of it, so that nothing moves as it
/// comes and goes.
class _ScrollEdge extends StatelessWidget {
  const _ScrollEdge({required this.controller});

  final ScrollController controller;

  bool get _isScrolled =>
      controller.hasClients &&
      controller.position.hasPixels &&
      controller.offset > 0;

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: ListenableBuilder(
      listenable: controller,
      builder: (context, _) => _isScrolled
          ? ColoredBox(
              color: Theme.of(context).colorScheme.rowDivider,
              child: const SizedBox(
                width: double.infinity,
                height: ShellMetrics.columnHairline,
              ),
            )
          : const SizedBox.shrink(),
    ),
  );
}

/// The folders above the one a list shows, under the list's toolbar: a line of
/// its own, for the toolbar has no room for a path beside a title and its
/// buttons (N13 of `docs/macos-notes.md`).
///
/// One target, which opens the menu of those folders: a name in it is too
/// small to be one, and the first to be cut.
class FolderPathLine extends StatelessWidget {
  const FolderPathLine({super.key, required this.names, required this.onTap});

  /// Root first, without the open folder.
  final List<String> names;

  /// Handed the context to anchor the menu to.
  final void Function(BuildContext anchorContext) onTap;

  @override
  Widget build(BuildContext context) {
    final path = names.join(' › ');
    final radius = BorderRadius.circular(ShellMetrics.toolbarButtonRadius);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: ShellMetrics.listInset),
      child: MergeSemantics(
        child: Semantics(
          identifier: SemanticsIds.shellListPath,
          button: true,
          hint: AppLocalizations.of(context)!.showAncestors,
          child: Tooltip(
            message: path,
            excludeFromSemantics: true,
            child: FocusRing(
              borderRadius: radius,
              child: Builder(
                builder: (anchorContext) => InkWell(
                  borderRadius: radius,
                  onTap: () => onTap(anchorContext),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: ShellMetrics.pathLineHeight,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: ShellMetrics.listRowInset,
                    ),
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: RowMetrics.pathLaneFontSize,
                        fontWeight: FontWeight.w400,
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
