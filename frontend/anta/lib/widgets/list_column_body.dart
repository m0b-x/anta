import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../controllers/list_keys.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import 'focus_ring.dart';

/// The body of a list page in the Mac's list column, under its toolbar: what
/// stays in place above the list, and the list with the line that parts the
/// two while it is scrolled.
class ListColumnBody extends StatelessWidget {
  const ListColumnBody({
    super.key,
    required this.keys,
    this.pinned = const [],
    required this.child,
  });

  /// What the list in [child] does by its keys; it scrolls by their
  /// [ListKeys.scroll].
  final ListKeys keys;

  final List<Widget> pinned;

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
        child: ScrollEdge(
          controller: keys.scroll,
          onLaidOut: keys.laidOut,
          child: Focus.withExternalFocusNode(
            focusNode: keys.node,
            autofocus: true,
            includeSemantics: false,
            child: child,
          ),
        ),
      ),
    ],
  );
}

/// The line over [child] while it is scrolled, taking no room of it, so that
/// nothing moves as it comes and goes: for any page of the Mac under a toolbar,
/// whose [child] scrolls by [controller]. Off the Mac layout this is [child]
/// alone.
///
/// It takes all the room there is, so its height has to be bounded: straight in
/// a `Column` or in another scroll its layout throws, and there it goes in an
/// `Expanded`.
class ScrollEdge extends StatefulWidget {
  const ScrollEdge({
    super.key,
    required this.controller,
    this.onLaidOut,
    required this.child,
  });

  final ScrollController controller;

  /// What [child] shows of its rows may be another part of them now.
  final VoidCallback? onLaidOut;
  final Widget child;

  @override
  State<ScrollEdge> createState() => _ScrollEdgeState();
}

class _ScrollEdgeState extends State<ScrollEdge> {
  bool _isScrolled = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_look);
  }

  @override
  void didUpdateWidget(ScrollEdge oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (identical(oldWidget.controller, widget.controller)) return;
    oldWidget.controller.removeListener(_look);
    widget.controller.addListener(_look);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_look);
    super.dispose();
  }

  void _look() {
    final controller = widget.controller;
    final isScrolled =
        controller.hasClients &&
        controller.position.hasPixels &&
        controller.offset > 0;
    if (isScrolled != _isScrolled) setState(() => _isScrolled = isScrolled);
  }

  /// A list that comes to fit its column, by a taller window or by fewer rows,
  /// goes back to its top without its [ScrollController] telling anyone.
  bool _onMetrics(ScrollMetricsNotification notification) {
    _look();
    widget.onLaidOut?.call();
    return false;
  }

  @override
  Widget build(BuildContext context) {
    if (!MacLayout.active) return widget.child;
    return Stack(
      fit: StackFit.expand,
      children: [
        NotificationListener<ScrollMetricsNotification>(
          onNotification: _onMetrics,
          child: ScrollbarTheme(
            data: ShellMetrics.rowsScrollbar,
            child: widget.child,
          ),
        ),
        if (_isScrolled)
          Align(
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              child: ColoredBox(
                color: Theme.of(context).colorScheme.rowDivider,
                child: const SizedBox(
                  width: double.infinity,
                  height: ShellMetrics.columnHairline,
                ),
              ),
            ),
          ),
      ],
    );
  }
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

  static const String _separator = ' › ';

  /// Stands for the names a line has no room for.
  static const String _cut = '…';

  /// As much of the path as [width] holds in [style], cut at its start: the
  /// names nearest the folder say most about where it is. The last one is
  /// there whatever its length, for the line's own ellipsis to shorten.
  String _fitted(BuildContext context, TextStyle style, double width) {
    final painter = TextPainter(
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      locale: Localizations.maybeLocaleOf(context),
    );
    final drawn = DefaultTextStyle.of(context).style
        .merge(style)
        .merge(
          MediaQuery.boldTextOf(context)
              ? const TextStyle(fontWeight: FontWeight.bold)
              : null,
        );
    String shown = names.join(_separator);
    for (var from = 1; from < names.length; from++) {
      painter
        ..text = TextSpan(text: shown, style: drawn)
        ..layout();
      if (painter.width <= width) break;
      shown = [_cut, ...names.skip(from)].join(_separator);
    }
    painter.dispose();
    return shown;
  }

  @override
  Widget build(BuildContext context) {
    final path = names.join(_separator);
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    final style = TextStyle(
      fontSize: RowMetrics.pathLaneFontSize,
      fontWeight: FontWeight.w400,
      color: color,
    );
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
                  // The fills of the toolbar's buttons above it.
                  overlayColor: IconButton.styleFrom(
                    foregroundColor: color,
                  ).overlayColor,
                  onTap: () => onTap(anchorContext),
                  child: Container(
                    constraints: const BoxConstraints(
                      minHeight: ShellMetrics.pathLineHeight,
                    ),
                    // The air of the partner's line, which shows once larger
                    // text has the line grow.
                    padding: EdgeInsets.symmetric(
                      horizontal: ShellMetrics.listRowInset,
                      vertical: RowMetrics.sharedLinePadding.top,
                    ),
                    alignment: AlignmentDirectional.centerStart,
                    child: LayoutBuilder(
                      builder: (context, constraints) => Text(
                        _fitted(context, style, constraints.maxWidth),
                        semanticsLabel: path,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: style,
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
