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
import 'cut_text_tooltip.dart';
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
    const padding = ShellMetrics.sidebarPadding;
    final sides = EdgeInsets.only(left: padding.left, right: padding.right);

    return Padding(
      padding: const EdgeInsets.all(ShellMetrics.sidebarInset),
      child: Material(
        // The mock's pair in both themes: this card on the shell's `surface`.
        color: colors.surfaceContainer,
        borderRadius: BorderRadius.circular(ShellMetrics.sidebarRadius),
        elevation: elevation,
        shadowColor: colors.shadow,
        child: Padding(
          padding: EdgeInsets.only(bottom: padding.bottom),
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
                  padding: sides.copyWith(bottom: ShellMetrics.sidebarInset),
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
                    builder: (context, folders, rows) => _EdgedList(
                      sides: sides,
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
                          focusNode: rows.focusOf(null),
                          onTap: () {
                            onRoot();
                            onPick?.call();
                          },
                        ),
                        if (folders != null) ...[
                          for (final top in folders.own)
                            ..._folderRows(context, top, folders, rows),
                          if (folders.partners.isNotEmpty) ...[
                            _PartnerLabel(folders: folders.partners),
                            for (final top in folders.partners)
                              ..._folderRows(context, top, folders, rows),
                          ],
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              Padding(
                padding: sides,
                child: _SyncRow(onPick: onPick),
              ),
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
    _WithFoldersState rows,
  ) sync* {
    final isUnfolded = folders.unfolded.contains(top.id);
    final hidesSelected =
        !isUnfolded && folders.topOver(_selectedFolder) == top.id;
    yield _folderRow(
      context,
      top,
      rows,
      selected: top.id == _selectedFolder || hidesSelected,
      fold: top.subfolders.isEmpty
          ? null
          : _Fold(
              identifier: SemanticsIds.sidebarFolderFold(top.id),
              isUnfolded: isUnfolded,
              onFold: (isUnfolded) => rows.fold(top.id, isUnfolded: isUnfolded),
            ),
    );
    if (!isUnfolded) return;
    for (final folder in top.subfolders) {
      yield _folderRow(
        context,
        folder,
        rows,
        top: top,
        selected: folder.id == _selectedFolder,
      );
    }
  }

  /// [top] is the folder this one is listed under, null for one of those.
  Widget _folderRow(
    BuildContext context,
    SidebarFolder folder,
    _WithFoldersState rows, {
    SidebarFolder? top,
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
    indent:
        ShellMetrics.sidebarChevronSize +
        ShellMetrics.sidebarRowGap +
        (top == null ? 0 : ShellMetrics.sidebarIndent),
    selected: selected,
    place: (top?.id, folder.name),
    isAskedFor: !rows.isUnfoldedByHand(top?.id),
    fold: fold,
    focusNode: rows.focusOf(folder.id),
    onOut: top == null ? null : () => rows.giveKeysTo(top.id),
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
/// first read has answered, and where the app has no folders to read. The
/// rows fold, and find one another for the keyboard, by the state itself.
class _WithFolders extends StatefulWidget {
  const _WithFolders({required this.selected, required this.builder});

  /// The folder whose section is selected.
  final String? selected;

  final Widget Function(
    BuildContext context,
    SidebarFoldersLoaded? folders,
    _WithFoldersState rows,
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

  /// Root's focus node, under null, and that of every folder that had a row
  /// here, by its id: one that goes may come back.
  final Map<String?, FocusNode> _focusNodes = {};

  /// What the rows show, until the next answer has said what they show then.
  SidebarFoldersLoaded? _shown;

  /// The folder that was unfolded by hand last, until something else is
  /// selected.
  String? _unfoldedByHand;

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
      _unfoldedByHand = null;
      _bloc?.add(SelectSidebarFolder(widget.selected));
    }
  }

  @override
  void dispose() {
    unawaited(_bloc?.close());
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void fold(String id, {required bool isUnfolded}) {
    _unfoldedByHand = isUnfolded ? id : null;
    _bloc?.add(FoldSidebarFolder(id, isUnfolded: isUnfolded));
  }

  /// Whether the rows under the folder of [id] are there because the person
  /// unfolded it, and not because one of them was selected.
  bool isUnfoldedByHand(String? id) => id != null && id == _unfoldedByHand;

  /// The node of the folder's row, or of Root's for null.
  FocusNode focusOf(String? folderId) =>
      _focusNodes[folderId] ??= FocusNode(debugLabel: 'sidebar folder');

  /// Has the row of [folderId] take the keys, in sight.
  void giveKeysTo(String folderId) {
    final row = focusOf(folderId)..requestFocus();
    if (row.context case final context?) _bringIntoView(context);
  }

  void _onFolders(SidebarFoldersState state) {
    final before = _shown;
    final now = _shown = state is SidebarFoldersLoaded ? state : null;
    if (before == null || now == null) return;
    _keepKeys(before, now);
    now.unfolded.difference(before.unfolded).forEach(_showUnfolded);
  }

  /// A row that goes, folded away or its folder deleted, leaves the keys to
  /// the one it was under. The framework would give them to what had them
  /// before, and that can be a page in another column.
  void _keepKeys(SidebarFoldersLoaded before, SidebarFoldersLoaded now) {
    final row = _focusNodes.entries
        .where((entry) => entry.value.hasPrimaryFocus)
        .firstOrNull
        ?.key;
    if (row == null || now.hasRow(row)) return;
    final top = before.topOver(row);
    focusOf(top != null && now.hasRow(top) ? top : null).requestFocus();
  }

  /// The first of what a folder unfolds can lie below the list's edge, and
  /// then nothing seems to come of it. Where the selection had it unfolded,
  /// the selected row has the last word, for it asks as it is built.
  void _showUnfolded(String folderId) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        if (focusOf(folderId).context case final row?) {
          _bringIntoView(row, withNext: true);
        }
      });

  @override
  Widget build(BuildContext context) {
    final bloc = _bloc;
    if (bloc == null) return widget.builder(context, null, this);
    return BlocListener<ImportExportBloc, ImportExportState>(
      listener: (context, state) {
        if (state is ImportExportImportSuccess) {
          bloc.add(const LoadSidebarFolders());
        }
      },
      child: BlocConsumer<SidebarFoldersBloc, SidebarFoldersState>(
        bloc: bloc,
        listener: (context, state) => _onFolders(state),
        builder: (context, state) => widget.builder(
          context,
          state is SidebarFoldersLoaded ? state : null,
          this,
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
  const _EdgedList({required this.sides, required this.children});

  /// Beside the rows and the line. The scroll view is as wide as the card, so
  /// that its bar stands in this and not on the counts, whose clicks it would
  /// take.
  final EdgeInsets sides;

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
    _hasMoreBelow.value =
        metrics.extentAfter > ShellMetrics.sidebarListClearance;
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
          child: ScrollbarTheme(
            data: ShellMetrics.rowsScrollbar,
            child: SingleChildScrollView(
              padding: widget.sides.copyWith(
                bottom: ShellMetrics.sidebarListClearance,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: widget.children,
              ),
            ),
          ),
        ),
      ),
      Align(
        alignment: Alignment.bottomCenter,
        child: Padding(
          padding: widget.sides,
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
      ),
    ],
  );
}

/// Scrolls the least that has the [row] whole in sight, clear of the list's
/// edges, and the one under it too for [withNext]. At once, for the user is
/// only then about to look there; what is in sight already is not moved.
void _bringIntoView(BuildContext row, {bool withNext = false}) {
  final box = row.findRenderObject()! as RenderBox;
  final Size(:width, :height) = box.size;
  const clear = ShellMetrics.sidebarListClearance;
  box.showOnScreen(
    rect: Rect.fromLTRB(
      0,
      -clear,
      width,
      (withNext ? 2 * height : height) + clear,
    ),
  );
}

/// Brings a row into view when it becomes the [selected] one, when that one
/// takes another [place], and when the sidebar comes back with it.
class _SelectedInView extends StatefulWidget {
  const _SelectedInView({
    required this.selected,
    required this.place,
    required this.isAskedFor,
    required this.child,
  });

  final bool selected;

  /// What the row's place in the list hangs on, null for one that never moves.
  final Object? place;

  /// False where a new row is there for the folder around it, which was
  /// unfolded by hand: the selected one among many would take the chevron from
  /// under the pointer.
  final bool isAskedFor;

  final Widget child;

  @override
  State<_SelectedInView> createState() => _SelectedInViewState();
}

class _SelectedInViewState extends State<_SelectedInView> {
  /// The shell stops the sidebar's tickers while it is away, which is the one
  /// word of it that reaches here. Null until the row is built.
  bool? _isSidebarShown;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final isShown = TickerMode.valuesOf(context).enabled;
    final hasCome = isShown && !(_isSidebarShown ?? !widget.isAskedFor);
    _isSidebarShown = isShown;
    if (hasCome) _reveal();
  }

  @override
  void didUpdateWidget(_SelectedInView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!oldWidget.selected || widget.place != oldWidget.place) _reveal();
  }

  void _reveal() {
    if (!widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _bringIntoView(context);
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
        // The partner's name can be longer than the sidebar is wide.
        child: CutTextTooltip(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: theme.textTheme.labelSmall?.copyWith(
              fontSize: ShellMetrics.sidebarSectionLabelSize,
              fontWeight: ShellMetrics.sidebarSectionLabelWeight,
              letterSpacing: 0,
              color: theme.colorScheme.onSurfaceVariant,
            ),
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
    this.place,
    this.isAskedFor = true,
    this.fold,
    this.focusNode,
    this.onOut,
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

  /// As in [_SelectedInView], both.
  final Object? place;
  final bool isAskedFor;

  /// The chevron in the first of [indent]; null leaves its place empty.
  final _Fold? fold;
  final FocusNode? focusNode;

  /// Gives the keys to the row this one is under, null where it is under none.
  final VoidCallback? onOut;

  /// Said wherever the pointer is on the row; null says the label where that
  /// is cut.
  final String? tooltip;
  final VoidCallback onTap;

  static const SingleActivator _unfolds = SingleActivator(
    LogicalKeyboardKey.arrowRight,
  );
  static const SingleActivator _folds = SingleActivator(
    LogicalKeyboardKey.arrowLeft,
  );

  /// → unfolds and ← folds, or goes out to the folder the row is under. They
  /// stop here on every row, with something to do or without: the framework
  /// would take the keys to another column.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    if (_unfolds.accepts(event, keyboard)) {
      fold?.onFold(true);
    } else if (_folds.accepts(event, keyboard)) {
      if (fold case final fold?) {
        fold.onFold(false);
      } else {
        onOut?.call();
      }
    } else {
      return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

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

    final name = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      semanticsLabel: count == null
          ? null
          : '$label, ${l10n.noteCountLabel(count)}',
      style: theme.textTheme.bodyMedium?.copyWith(
        fontSize: ShellMetrics.sidebarLabelSize,
        fontWeight: selected ? ShellMetrics.sidebarSelectedLabelWeight : null,
        // Material's is for its own font, and costs a name its last letter.
        letterSpacing: 0,
        color:
            labelColor ??
            (selected ? colors.onSecondaryContainer : colors.onSurface),
      ),
    );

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
          Expanded(child: tooltip == null ? CutTextTooltip(child: name) : name),
          if (count != null && showsCount) ...[
            const SizedBox(width: ShellMetrics.sidebarRowGap),
            ExcludeSemantics(
              child: Text(
                '$count',
                maxLines: 1,
                style: theme.textTheme.labelSmall?.copyWith(
                  fontSize: ShellMetrics.sidebarCountSize,
                  letterSpacing: 0,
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
      onKeyEvent: _onKey,
      child: Material(
        color: selected ? colors.secondaryContainer : Colors.transparent,
        borderRadius: radius,
        child: FocusRing(
          borderRadius: radius,
          child: InkWell(
            focusNode: focusNode,
            borderRadius: radius,
            onTap: onTap,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: ShellMetrics.sidebarRowHeight,
              ),
              child: Stack(
                fit: StackFit.passthrough,
                children: [content, ?fold?.chevron()],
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
      place: place,
      isAskedFor: isAskedFor,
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

  /// Drawn over the row's start, in the row's own ink well.
  Widget chevron() => _atStart(_Chevron(fold: this));

  /// The chevron to a screen reader and to a driver: beside the row's node,
  /// which merges all that is in it. It is named by what a press does, and
  /// the hint says of which folder.
  Widget node(BuildContext context, {required String folder}) {
    final l10n = AppLocalizations.of(context)!;
    return _atStart(
      Semantics(
        identifier: identifier,
        container: true,
        button: true,
        expanded: isUnfolded,
        label: isUnfolded ? l10n.hideSubfolders : l10n.showSubfolders,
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

/// The chevron itself, an ink well in the row's, which so keeps its hover and
/// shows no press; it takes no focus, for the row's keys are there for it.
/// That it is a control of its own shows as the pointer comes to it.
class _Chevron extends StatefulWidget {
  const _Chevron({required this.fold});

  final _Fold fold;

  @override
  State<_Chevron> createState() => _ChevronState();
}

class _ChevronState extends State<_Chevron> {
  bool _isPointedAt = false;

  @override
  Widget build(BuildContext context) {
    final _Fold(:isUnfolded, :onFold) = widget.fold;
    final colors = Theme.of(context).colorScheme;
    return InkWell(
      canRequestFocus: false,
      excludeFromSemantics: true,
      hoverColor: Colors.transparent,
      highlightColor: Colors.transparent,
      splashColor: Colors.transparent,
      onHover: (isPointedAt) => setState(() => _isPointedAt = isPointedAt),
      onTap: () => onFold(!isUnfolded),
      child: Icon(
        isUnfolded ? Icons.expand_more_rounded : Icons.chevron_right_rounded,
        size: ShellMetrics.sidebarChevronGlyph,
        color: _isPointedAt ? colors.onSurface : colors.onSurfaceVariant,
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
