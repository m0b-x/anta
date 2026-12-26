import 'dart:async';

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/sync/sync_bloc.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../core/di/injection.dart';
import '../l10n/app_localizations.dart';
import '../models/nav_destination.dart';
import '../services/app_navigator.dart';
import '../utils/sync_moment_format.dart';
import 'app_places.dart';
import 'automation_id.dart';
import 'drawer_sync_status.dart';
import 'focus_ring.dart';

/// The Mac's sidebar: the drawer's places made permanent (P1 of
/// `docs/macos-program.md`), the root browser under Folders, and the sync
/// status pinned last.
class AppSidebar extends StatelessWidget {
  const AppSidebar({
    super.key,
    required this.section,
    required this.onRoot,
    required this.onHide,
    this.onPick,
    this.elevation = 0,
  });

  /// The selected row; null is Root.
  final NavDestination? section;

  final VoidCallback onRoot;
  final VoidCallback onHide;

  /// Called when a row has opened what it stands for, the selected one and
  /// the sync row included: a sidebar over the content closes then.
  final VoidCallback? onPick;

  /// The shadow of a sidebar that lies over the content; beside it, none.
  final double elevation;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;

    return Padding(
      padding: const EdgeInsets.all(ShellMetrics.sidebarInset),
      child: Material(
        // The mock's pair in both themes: this card on the shell's `surface`.
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(ShellMetrics.sidebarRadius),
        elevation: elevation,
        shadowColor: colors.shadow,
        child: Padding(
          padding: ShellMetrics.sidebarPadding.copyWith(top: 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The window's own three buttons stand here, on the toolbars'
              // line. The strip drags through the window's one
              // `MacTitleBarArea`: a second one here would leave neither alone
              // in the gesture arena.
              SizedBox(
                height: AppBarMetrics.toolbarHeight - ShellMetrics.sidebarInset,
                child: Padding(
                  padding: const EdgeInsets.only(
                    bottom: ShellMetrics.sidebarInset,
                  ),
                  child: Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: SidebarToggleButton(
                      identifier: SemanticsIds.sidebarHide,
                      tooltip: l10n.menuHideSidebar,
                      onPressed: onHide,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Semantics(
                  identifier: SemanticsIds.sidebarList,
                  child: _EdgedList(
                    children: [
                      for (final group in AppPlaceGroup.values) ...[
                        _SectionLabel(group.label(l10n)),
                        for (final place in AppPlace.values)
                          if (place.group == group)
                            _SidebarRow(
                              identifier: place.sidebarId,
                              icon: place.icon,
                              label: place.title(l10n),
                              selected: place.kind == section?.kind,
                              onTap: () {
                                place.open(context);
                                onPick?.call();
                              },
                            ),
                      ],
                      _SectionLabel(l10n.folders),
                      _SidebarRow(
                        identifier: SemanticsIds.sidebarRoot,
                        icon: Icons.folder_rounded,
                        label: l10n.rootFolder,
                        selected: section == null,
                        onTap: () {
                          onRoot();
                          onPick?.call();
                        },
                      ),
                    ],
                  ),
                ),
              ),
              _SyncRow(onPick: onPick),
            ],
          ),
        ),
      ),
    );
  }
}

/// The sidebar's rows, scrolled in a window too low for them, with a line at
/// the bottom while more of them lie below: nothing else says so where a row
/// is not cut, for the sync row is pinned on the same ground.
///
/// Every row is built, and not the ones in sight alone: the selected one has
/// to be there to be brought into view.
class _EdgedList extends StatefulWidget {
  const _EdgedList({required this.children});

  final List<Widget> children;

  @override
  State<_EdgedList> createState() => _EdgedListState();
}

class _EdgedListState extends State<_EdgedList> {
  final ValueNotifier<bool> _hasMoreBelow = ValueNotifier(false);

  @override
  void dispose() {
    _hasMoreBelow.dispose();
    super.dispose();
  }

  bool _report(ScrollMetrics metrics) {
    _hasMoreBelow.value = metrics.extentAfter > 0;
    return false;
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (notification) => _report(notification.metrics),
        child: NotificationListener<ScrollNotification>(
          onNotification: (notification) => _report(notification.metrics),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: widget.children,
            ),
          ),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: ValueListenableBuilder<bool>(
          valueListenable: _hasMoreBelow,
          builder: (context, hasMoreBelow, _) => hasMoreBelow
              ? Divider(
                  height: ShellMetrics.sidebarListEdge,
                  thickness: ShellMetrics.sidebarListEdge,
                  color: Theme.of(context).colorScheme.rowDivider,
                )
              : const SizedBox.shrink(),
        ),
      ),
    ],
  );
}

/// Keeps a row whole in sight when it becomes the [selected] one, and when
/// the sidebar comes back with it: at once, for the user is only then about
/// to look at it. A row in sight already is not moved.
class _SelectedInView extends StatefulWidget {
  const _SelectedInView({required this.selected, required this.child});

  final bool selected;
  final Widget child;

  @override
  State<_SelectedInView> createState() => _SelectedInViewState();
}

class _SelectedInViewState extends State<_SelectedInView> {
  /// The shell stops the sidebar's tickers while it is away, which is the one
  /// word of it that reaches here.
  bool _isSidebarShown = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isShown = TickerMode.valuesOf(context).enabled;
    if (isShown && !_isSidebarShown) _reveal();
    _isSidebarShown = isShown;
  }

  @override
  void didUpdateWidget(_SelectedInView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected && !oldWidget.selected) _reveal();
  }

  void _reveal() {
    if (!widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !widget.selected) return;
      for (final policy in const [
        ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ScrollPositionAlignmentPolicy.keepVisibleAtStart,
      ]) {
        unawaited(Scrollable.ensureVisible(context, alignmentPolicy: policy));
      }
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Hide Sidebar in the sidebar's strip, Show Sidebar on the shell's toolbar
/// line: one glyph for both, as in the system's own apps. Mirrored for a
/// column at the content's other end ([isTrailing]).
class SidebarToggleButton extends StatelessWidget {
  const SidebarToggleButton({
    super.key,
    required this.identifier,
    required this.tooltip,
    this.isTrailing = false,
    this.toggled,
    required this.onPressed,
  });

  final String identifier;
  final String tooltip;
  final bool isTrailing;

  /// Whether the column is there, for one button that both hides and shows
  /// it. Null for a button that does only one of the two.
  final bool? toggled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final button = IconButton(
      tooltip: tooltip,
      iconSize: AppBarMetrics.glyphSize,
      onPressed: onPressed,
      icon: Builder(
        builder: (context) {
          final theme = IconTheme.of(context);
          return CustomPaint(
            size: Size.square(theme.size!),
            painter: _SidebarGlyph(theme.color!, isTrailing: isTrailing),
          );
        },
      ),
    );
    return AutomationId(
      identifier: identifier,
      child: toggled == null
          ? button
          : Semantics(toggled: toggled, child: button),
    );
  }
}

/// A window with its sidebar, drawn on the 24 grid and with the 2 wide stroke
/// of Material's rounded icons, which have no such glyph: a font of our own
/// would be shipped to the phone too.
class _SidebarGlyph extends CustomPainter {
  const _SidebarGlyph(this.color, {required this.isTrailing});

  final Color color;
  final bool isTrailing;

  static const double _grid = 24;
  static const double _stroke = 2;
  static final RRect _window = RRect.fromLTRBR(
    3,
    5,
    21,
    19,
    const Radius.circular(3),
  );

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = _stroke;
    final column = _window.width / 3;
    final divider = isTrailing ? _window.right - column : _window.left + column;
    canvas
      ..scale(size.width / _grid)
      ..drawRRect(_window, paint)
      ..drawLine(
        Offset(divider, _window.top),
        Offset(divider, _window.bottom),
        paint,
      );
  }

  @override
  bool shouldRepaint(_SidebarGlyph oldDelegate) =>
      color != oldDelegate.color || isTrailing != oldDelegate.isTrailing;
}

/// A heading, as the drawer's group labels are, in the Mac's sidebar size.
class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.label);

  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: ShellMetrics.sidebarSectionLabelPadding,
      child: Semantics(
        container: true,
        header: true,
        headingLevel: 2,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: theme.textTheme.labelSmall?.copyWith(
            fontSize: ShellMetrics.sidebarSectionLabelSize,
            fontWeight: ShellMetrics.sidebarSectionLabelWeight,
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
      ),
    );
  }
}

class _SidebarRow extends StatelessWidget {
  const _SidebarRow({
    required this.identifier,
    required this.icon,
    required this.label,
    this.labelColor,
    this.selected = false,
    this.tooltip,
    required this.onTap,
  });

  final String identifier;
  final IconData icon;
  final String label;
  final Color? labelColor;
  final bool selected;
  final String? tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(ShellMetrics.sidebarRowRadius);

    final surface = Material(
      color: selected ? colors.secondaryContainer : Colors.transparent,
      borderRadius: radius,
      child: FocusRing(
        borderRadius: radius,
        child: InkWell(
          borderRadius: radius,
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: ShellMetrics.sidebarRowHeight,
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: ShellMetrics.sidebarRowPadding,
              ),
              child: Row(
                children: [
                  Icon(
                    icon,
                    size: ShellMetrics.sidebarGlyphSize,
                    color: selected
                        ? colors.onSecondaryContainer
                        : colors.onSurfaceVariant,
                  ),
                  const SizedBox(width: ShellMetrics.sidebarRowGap),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium?.copyWith(
                        fontSize: ShellMetrics.sidebarLabelSize,
                        fontWeight: selected
                            ? ShellMetrics.sidebarSelectedLabelWeight
                            : null,
                        color:
                            labelColor ??
                            (selected
                                ? colors.onSecondaryContainer
                                : colors.onSurface),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    return _SelectedInView(
      selected: selected,
      child: MergeSemantics(
        child: Semantics(
          identifier: identifier,
          button: true,
          selected: selected,
          // Inside the merge, or the tooltip is a second node beside the row.
          child: tooltip == null
              ? surface
              : Tooltip(
                  message: tooltip,
                  // The label once more is nothing to a screen reader.
                  excludeFromSemantics: tooltip == label,
                  child: surface,
                ),
        ),
      ),
    );
  }
}

/// What sync is doing, one click from Sync & sharing, in the drawer account
/// row's words; the page's name until there is a status to say, signed out
/// included.
///
/// Its bloc lives as long as the window and, like the drawer's, only loads.
/// Its words are worked out from the clock — "14:05" is said of today alone —
/// and the drawer's are new at every opening, so here they are said again when
/// the app is back in front and when the day turns.
class _SyncRow extends StatefulWidget {
  const _SyncRow({this.onPick});

  final VoidCallback? onPick;

  @override
  State<_SyncRow> createState() => _SyncRowState();
}

class _SyncRowState extends State<_SyncRow> {
  late final AppLifecycleListener _lifecycle;
  Timer? _dayTurn;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _sayAgain);
    _awaitDayTurn();
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _dayTurn?.cancel();
    super.dispose();
  }

  void _sayAgain() => setState(_awaitDayTurn);

  void _awaitDayTurn() {
    final now = DateTime.now();
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    _dayTurn?.cancel();
    _dayTurn = Timer(tomorrow.difference(now), _sayAgain);
  }

  @override
  Widget build(BuildContext context) {
    if (!getIt.isRegistered<SyncBloc>()) return _row(context, null);
    return BlocProvider<SyncBloc>(
      create: (_) => getIt<SyncBloc>()..add(const LoadSyncStatus()),
      child: BlocBuilder<SyncBloc, SyncState>(
        builder: (context, state) => _row(
          context,
          state is SyncSignedIn && state.statusRead
              ? drawerSyncStatusLine(
                  AppLocalizations.of(context)!,
                  state.status,
                  formatMoment: (at) => formatSyncMoment(context, at),
                  formatQuotaReset: (reset) =>
                      formatSyncQuotaReset(context, reset),
                )
              : null,
        ),
      ),
    );
  }

  Widget _row(BuildContext context, ({String text, bool isError})? status) {
    final page = AppLocalizations.of(context)!.sharingSettings;
    return _SidebarRow(
      identifier: SemanticsIds.sidebarSync,
      icon: Icons.sync_rounded,
      label: status?.text ?? page,
      labelColor: status != null && status.isError
          ? Theme.of(context).colorScheme.error
          : null,
      // A status can be longer than the sidebar is wide, and none of them
      // names the page it opens; at a larger text size the page's own name is
      // cut too.
      tooltip: status == null ? page : '$page\n${status.text}',
      onTap: () {
        AppNavigator.toSyncSettings(context);
        widget.onPick?.call();
      },
    );
  }
}
