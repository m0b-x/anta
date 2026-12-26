import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:material_ui/material_ui.dart';

import '../bloc/import_export/import_export_bloc.dart';
import '../bloc/import_export/import_export_state.dart';
import '../bloc/sidebar_folders/sidebar_folders_bloc.dart';
import '../bloc/sync/sync_bloc.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../controllers/partner_look_reader.dart';
import '../core/di/injection.dart';
import '../l10n/app_localizations.dart';
import '../models/nav_destination.dart';
import '../services/app_navigator.dart';
import '../utils/share_copy.dart';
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
                  child: _WithFolders(
                    selected: _selectedFolder,
                    builder: (context, folders, fold) => _EdgedList(
                      children: [
                        for (final group in AppPlaceGroup.values) ...[
                          _SectionLabel(group.label(l10n)),
                          for (final place in AppPlace.values)
                            if (place.group == group)
                              _SidebarRow(
                                identifier: place.sidebarId,
                                icon: place.icon,
                                label: place.title(l10n),
                                count: place == AppPlace.allNotes
                                    ? folders?.allNotesCount
                                    : null,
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
                          icon: Icons.folder_outlined,
                          iconColor: colors.primary,
                          label: l10n.rootFolder,
                          selected: section == null,
                          onTap: () {
                            onRoot();
                            onPick?.call();
                          },
                        ),
                        if (folders != null) ...[
                          for (final top in folders.own)
                            ..._folderRows(context, top, folders, fold),
                          if (folders.partners.isNotEmpty) ...[
                            _PartnerLabel(folders: folders.partners),
                            for (final top in folders.partners)
                              ..._folderRows(context, top, folders, fold),
                          ],
                        ],
                      ],
                    ),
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

  /// The folder whose section is selected, null for any other one.
  String? get _selectedFolder => switch (section) {
    NavDestination(kind: NavDestinationKind.folder, :final folderId) =>
      folderId,
    _ => null,
  };

  /// [top] and, while it is unfolded, the folders in it. Folded over the
  /// selected one it is the selected row itself, for something has to say
  /// where one is.
  Iterable<Widget> _folderRows(
    BuildContext context,
    SidebarFolder top,
    SidebarFoldersLoaded folders,
    void Function(String id, {required bool isUnfolded}) fold,
  ) sync* {
    final isUnfolded = folders.unfolded.contains(top.id);
    final hidesSelected =
        !isUnfolded &&
        top.subfolders.any((folder) => folder.id == _selectedFolder);
    yield _folderRow(
      context,
      top,
      indent: ShellMetrics.sidebarChevronSize + ShellMetrics.sidebarRowGap,
      selected: top.id == _selectedFolder || hidesSelected,
      fold: top.subfolders.isEmpty
          ? null
          : _Fold(
              identifier: SemanticsIds.sidebarFolderFold(top.id),
              isUnfolded: isUnfolded,
              onFold: (isUnfolded) => fold(top.id, isUnfolded: isUnfolded),
            ),
    );
    if (!isUnfolded) return;
    for (final folder in top.subfolders) {
      yield _folderRow(
        context,
        folder,
        indent:
            ShellMetrics.sidebarChevronSize +
            ShellMetrics.sidebarRowGap +
            ShellMetrics.sidebarIndent,
        selected: folder.id == _selectedFolder,
      );
    }
  }

  Widget _folderRow(
    BuildContext context,
    SidebarFolder folder, {
    required double indent,
    required bool selected,
    _Fold? fold,
  }) => _SidebarRow(
    // One that takes another place keeps the keyboard's focus there.
    key: ValueKey(folder.id),
    identifier: SemanticsIds.sidebarFolder(folder.id),
    icon: Icons.folder_outlined,
    iconColor: Theme.of(context).colorScheme.primary,
    label: folder.name,
    count: folder.noteCount,
    indent: indent,
    selected: selected,
    fold: fold,
    tooltip: folder.name,
    onTap: () {
      AppNavigator.toFolder(
        context,
        folderId: folder.id,
        title: folder.name,
        fromPartner: folder.fromPartner,
      );
      onPick?.call();
    },
  );
}

/// Has the sidebar's folders read and followed for as long as it is there,
/// hidden or not, and hands [builder] what is known of them: null until the
/// first read has answered, and where the app has no folders to read.
class _WithFolders extends StatefulWidget {
  const _WithFolders({required this.selected, required this.builder});

  /// The folder whose section is selected.
  final String? selected;

  final Widget Function(
    BuildContext context,
    SidebarFoldersLoaded? folders,
    void Function(String id, {required bool isUnfolded}) fold,
  )
  builder;

  @override
  State<_WithFolders> createState() => _WithFoldersState();
}

class _WithFoldersState extends State<_WithFolders> {
  late final SidebarFoldersBloc? _bloc =
      getIt.isRegistered<SidebarFoldersBloc>()
      ? getIt<SidebarFoldersBloc>()
      : null;

  @override
  void initState() {
    super.initState();
    _bloc
      ?..add(SelectSidebarFolder(widget.selected))
      ..add(const LoadSidebarFolders());
  }

  @override
  void didUpdateWidget(_WithFolders oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.selected != oldWidget.selected) {
      _bloc?.add(SelectSidebarFolder(widget.selected));
    }
  }

  @override
  void dispose() {
    unawaited(_bloc?.close());
    super.dispose();
  }

  void _fold(String id, {required bool isUnfolded}) =>
      _bloc?.add(FoldSidebarFolder(id, isUnfolded: isUnfolded));

  @override
  Widget build(BuildContext context) {
    final bloc = _bloc;
    if (bloc == null) return widget.builder(context, null, _fold);
    return BlocListener<ImportExportBloc, ImportExportState>(
      listener: (context, state) {
        if (state is ImportExportImportSuccess) {
          bloc.add(const LoadSidebarFolders());
        }
      },
      child: BlocBuilder<SidebarFoldersBloc, SidebarFoldersState>(
        bloc: bloc,
        builder: (context, state) => widget.builder(
          context,
          state is SidebarFoldersLoaded ? state : null,
          _fold,
        ),
      ),
    );
  }
}

/// "From {name}" over the partner's folders, as on Root's list. Who the
/// partner is is asked for only while there are some: an account that shares
/// nothing starts no read for it.
class _PartnerLabel extends StatefulWidget {
  const _PartnerLabel({required this.folders});

  final List<SidebarFolder> folders;

  @override
  State<_PartnerLabel> createState() => _PartnerLabelState();
}

class _PartnerLabelState extends State<_PartnerLabel> {
  final PartnerLookReader _look = PartnerLookReader();

  @override
  void initState() {
    super.initState();
    _look.start(asker: widget.folders);
  }

  /// Asks again after a failed start, for what was read since.
  @override
  void didUpdateWidget(_PartnerLabel oldWidget) {
    super.didUpdateWidget(oldWidget);
    _look.start(asker: widget.folders);
  }

  @override
  void dispose() {
    _look.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ValueListenableBuilder(
      valueListenable: _look,
      builder: (context, look, _) => _SectionLabel(
        l10n.shareFromPartner(ShareCopy.partnerName(l10n, look?.name)),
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
/// line: one glyph for both, as in the system's own apps.
class SidebarToggleButton extends StatelessWidget {
  const SidebarToggleButton({
    super.key,
    required this.identifier,
    required this.tooltip,
    required this.onPressed,
  });

  final String identifier;
  final String tooltip;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => AutomationId(
    identifier: identifier,
    child: IconButton(
      tooltip: tooltip,
      iconSize: AppBarMetrics.glyphSize,
      onPressed: onPressed,
      icon: Builder(
        builder: (context) {
          final theme = IconTheme.of(context);
          return CustomPaint(
            size: Size.square(theme.size!),
            painter: _SidebarGlyph(theme.color!),
          );
        },
      ),
    ),
  );
}

/// A window with its sidebar, drawn on the 24 grid and with the 2 wide stroke
/// of Material's rounded icons, which have no such glyph: a font of our own
/// would be shipped to the phone too.
class _SidebarGlyph extends CustomPainter {
  const _SidebarGlyph(this.color);

  final Color color;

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
    final divider = _window.left + _window.width / 3;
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
  bool shouldRepaint(_SidebarGlyph oldDelegate) => color != oldDelegate.color;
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
    super.key,
    required this.identifier,
    required this.icon,
    this.iconColor,
    required this.label,
    this.labelColor,
    this.count,
    this.indent = 0,
    this.selected = false,
    this.fold,
    this.tooltip,
    required this.onTap,
  });

  final String identifier;
  final IconData icon;

  /// The glyph's colour, selected or not; null is the text's.
  final Color? iconColor;
  final String label;
  final Color? labelColor;

  /// The notes in what the row opens; null says nothing of them.
  final int? count;

  /// What the glyph stands further in than a place's.
  final double indent;
  final bool selected;

  /// The chevron in the first of [indent]; null leaves its place empty.
  final _Fold? fold;
  final String? tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(ShellMetrics.sidebarRowRadius);
    final l10n = AppLocalizations.of(context)!;
    final count = this.count;
    final showsCount =
        MediaQuery.textScalerOf(context).scale(1) <
        ShellMetrics.sidebarCountHiddenFrom;

    final content = Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: ShellMetrics.sidebarRowPadding,
      ),
      child: Row(
        children: [
          if (indent > 0) SizedBox(width: indent),
          Icon(
            icon,
            size: ShellMetrics.sidebarGlyphSize,
            color:
                iconColor ??
                (selected
                    ? colors.onSecondaryContainer
                    : colors.onSurfaceVariant),
          ),
          const SizedBox(width: ShellMetrics.sidebarRowGap),
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              semanticsLabel: count == null
                  ? null
                  : '$label, ${l10n.noteCountLabel(count)}',
              style: theme.textTheme.bodyMedium?.copyWith(
                fontSize: ShellMetrics.sidebarLabelSize,
                fontWeight: selected
                    ? ShellMetrics.sidebarSelectedLabelWeight
                    : null,
                color:
                    labelColor ??
                    (selected ? colors.onSecondaryContainer : colors.onSurface),
              ),
            ),
          ),
          if (count != null && showsCount) ...[
            const SizedBox(width: ShellMetrics.sidebarRowGap),
            ExcludeSemantics(
              child: Text(
                '$count',
                maxLines: 1,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: ShellMetrics.sidebarCountSize,
                  fontFeatures: const [FontFeature.tabularFigures()],
                  color: selected
                      ? colors.onSecondaryContainer
                      : colors.onSurfaceVariant,
                ),
              ),
            ),
          ],
        ],
      ),
    );

    // The same widgets with a chevron and without: the last folder that goes
    // out of one must not take the keyboard's focus from its row.
    final surface = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: fold?.onKey,
      child: Material(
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
              child: Stack(
                fit: StackFit.passthrough,
                children: [content, ?fold?.chevron(colors)],
              ),
            ),
          ),
        ),
      ),
    );

    final row = MergeSemantics(
      child: Semantics(
        identifier: identifier,
        button: true,
        selected: selected,
        expanded: fold?.isUnfolded,
        onExpand: fold?.onExpand,
        onCollapse: fold?.onCollapse,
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
    );
    return _SelectedInView(
      selected: selected,
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          row,
          ?fold?.node(context, folder: label),
        ],
      ),
    );
  }
}

/// The chevron of a folder that has others in it, and all that folds and
/// unfolds its row.
class _Fold {
  const _Fold({
    required this.identifier,
    required this.isUnfolded,
    required this.onFold,
  });

  final String identifier;
  final bool isUnfolded;
  final ValueChanged<bool> onFold;

  /// A row offers a screen reader the one of the two that it is not.
  VoidCallback? get onExpand => isUnfolded ? null : () => onFold(true);
  VoidCallback? get onCollapse => isUnfolded ? () => onFold(false) : null;

  static const SingleActivator _unfolds = SingleActivator(
    LogicalKeyboardKey.arrowRight,
  );
  static const SingleActivator _folds = SingleActivator(
    LogicalKeyboardKey.arrowLeft,
  );

  /// Neither arrow leaves the row, done already or not: the second press of
  /// one would else take the keys to another column.
  KeyEventResult onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    for (final (key, unfolds) in const [(_unfolds, true), (_folds, false)]) {
      if (!key.accepts(event, keyboard)) continue;
      onFold(unfolds);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  /// Drawn over the row's start. An ink well in the row's own, which so keeps
  /// its hover and shows no press, and it takes no focus: the row's keys are
  /// there for it.
  Widget chevron(ColorScheme colors) => _atStart(
    InkWell(
      canRequestFocus: false,
      excludeFromSemantics: true,
      hoverColor: Colors.transparent,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onTap: () => onFold(!isUnfolded),
      child: Icon(
        isUnfolded ? Icons.expand_more_rounded : Icons.chevron_right_rounded,
        size: ShellMetrics.sidebarChevronGlyph,
        color: colors.onSurfaceVariant,
      ),
    ),
  );

  /// The chevron to a screen reader and to a driver: beside the row's node,
  /// which merges all that is in it. It is named by what a press does, as
  /// Material names it, and the hint says of which folder.
  Widget node(BuildContext context, {required String folder}) {
    final l10n = MaterialLocalizations.of(context);
    return _atStart(
      Semantics(
        identifier: identifier,
        container: true,
        button: true,
        label: isUnfolded
            ? l10n.expandedIconTapHint
            : l10n.collapsedIconTapHint,
        hint: folder,
        onTap: () => onFold(!isUnfolded),
      ),
    );
  }

  static Widget _atStart(Widget child) => PositionedDirectional(
    start: 0,
    top: 0,
    bottom: 0,
    width: ShellMetrics.sidebarChevronTarget,
    child: child,
  );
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
