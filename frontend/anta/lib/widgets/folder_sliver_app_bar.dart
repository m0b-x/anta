import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../constants/form_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/folder.dart';
import '../services/app_navigator.dart';
import 'app_bar_heading.dart';
import 'automation_id.dart';
import 'leading_nav_pair.dart';
import 'shell_back_button.dart';
import 'toolbar_ends.dart';

/// Opens the ancestor breadcrumb under [anchorContext]'s widget.
///
/// Rows run from the nearest parent upwards and always end with the root
/// browser, so the list reads the way the taps that built it did — the same
/// order a long-press on a browser's Back button implies.
///
/// [onSelected] receives the chosen ancestor, or `null` for the root. A
/// dismissed menu calls nothing.
Future<void> showFolderAncestorMenu(
  BuildContext anchorContext, {
  required List<Folder> ancestors,
  required String rootLabel,
  required void Function(Folder? folder) onSelected,
}) async {
  final targets = <Folder?>[...ancestors.reversed, null];
  final glyphColor = Theme.of(anchorContext).colorScheme.onSurfaceVariant;
  final selected = await showMenu<int>(
    context: anchorContext,
    constraints: BoxConstraints.tightFor(width: AppTheme.menuWidth),
    positionBuilder: (_, constraints) =>
        _anchorUnder(anchorContext, constraints),
    items: [
      for (var i = 0; i < targets.length; i++)
        PopupMenuItem<int>(
          value: i,
          height: AppTheme.menuItemHeight,
          child: Padding(
            padding: FormMetrics.menuRowPadding,
            child: Row(
              children: [
                Icon(
                  targets[i] == null
                      ? Icons.home_outlined
                      : Icons.folder_outlined,
                  size: AppTheme.menuIconSize,
                  color: glyphColor,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    targets[i]?.name ?? rootLabel,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
    ],
  );
  if (selected == null) return;
  onSelected(targets[selected]);
}

RelativeRect _anchorUnder(BuildContext context, BoxConstraints constraints) {
  final fallback = RelativeRect.fromSize(Rect.zero, constraints.biggest);
  if (!context.mounted) return fallback;
  final anchor = context.findRenderObject();
  final overlay = Navigator.of(context).overlay?.context.findRenderObject();
  if (anchor is! RenderBox ||
      overlay is! RenderBox ||
      !anchor.attached ||
      !overlay.attached) {
    return fallback;
  }
  final under = Offset(0, anchor.size.height);
  return RelativeRect.fromRect(
    Rect.fromPoints(
      anchor.localToGlobal(under, ancestor: overlay),
      anchor.localToGlobal(
        anchor.size.bottomRight(Offset.zero) + under,
        ancestor: overlay,
      ),
    ),
    Offset.zero & overlay.size,
  );
}

/// The browser's app bar: a Material 3 large top app bar that opens tall with
/// the folder name and settles into the compact bar the note editor uses.
///
/// `SliverAppBar.large` builds [title] **twice** — once in the toolbar and
/// once inside the flexible space it supplies by default — so [title] stays a
/// single [Text] for the collapsed state and this widget draws the expanded
/// eyebrow-plus-headline itself. A second line, a `GlobalKey` or a `FocusNode`
/// in [title] would be duplicated or throw.
///
/// The root draws the drawer button alone, having nowhere to go back to;
/// every other folder draws a [LeadingNavPair], which is why [title] has
/// [LeadingNavPair.width] less room there once the bar is collapsed. In a
/// column of the Mac's shell neither does: a [SeatedToolbar] has the line.
class FolderSliverAppBar extends StatelessWidget {
  const FolderSliverAppBar({
    super.key,
    required this.title,
    required this.isRootPage,
    this.eyebrow,
    this.actions,
    this.onMenuPressed,
    this.onBackPressed,
    this.onShowAncestors,
  });

  /// Toolbar, the eyebrow's own line, the large title's line and the space
  /// below it — nothing between the toolbar and the eyebrow.
  static const double expandedHeightNested = 116;

  /// The root has no parent to name, so the eyebrow's line becomes the space
  /// the mock puts above a title that opens a screen.
  static const double expandedHeightRoot = 102;

  /// The status bar is added on top of this by the framework; every caller
  /// that reasons about the bar's extent — the swap compensation and the
  /// refresh indicator's inset — measures from here, with the page's
  /// [textScaler]: the two constants above are the bar at 1.0, and at a
  /// larger scale it grows by what the large title's line and the eyebrow's
  /// band gain, or the bottom-aligned headline pushes the eyebrow up under
  /// the toolbar.
  static double expandedHeightFor(
    bool isRootPage, [
    TextScaler textScaler = TextScaler.noScaling,
  ]) {
    final scaler = _largeTitleScaler(textScaler);
    const titleLine =
        AppBarMetrics.largeTitleFontSize * AppBarMetrics.largeTitleHeight;
    final titleGrowth =
        scaler.scale(AppBarMetrics.largeTitleFontSize) *
            AppBarMetrics.largeTitleHeight -
        titleLine;
    if (isRootPage) return expandedHeightRoot + titleGrowth;
    return expandedHeightNested +
        titleGrowth +
        eyebrowHeightFor(scaler) -
        AppBarMetrics.eyebrowHeight;
  }

  /// The eyebrow's band at [textScaler]: [AppBarMetrics.eyebrowHeight] scaled
  /// with the eyebrow's text, so its line is never cut by the toolbar above.
  static double eyebrowHeightFor(TextScaler textScaler) =>
      AppBarMetrics.eyebrowHeight *
      _largeTitleScaler(textScaler).scale(AppBarMetrics.eyebrowFontSize) /
      AppBarMetrics.eyebrowFontSize;

  static TextScaler _largeTitleScaler(TextScaler textScaler) =>
      textScaler.clamp(maxScaleFactor: AppBarMetrics.largeTitleMaxTextScale);

  /// The height the bar shares with every other bar in the app once
  /// collapsed, status bar excluded.
  ///
  /// `SliverAppBar.large` sizes its collapsed extent from its own 64 px
  /// default and ignores `toolbarHeight`, so this is handed to it explicitly
  /// — with the status bar added, which the large variant does not do for a
  /// supplied value — or the toolbar would float above a dead band.
  static double get collapsedHeight => AppBarMetrics.toolbarHeight;

  final String title;
  final bool isRootPage;

  /// The parent folder's name, drawn above the large title. Null at the root
  /// and while the ancestor chain is still loading.
  final String? eyebrow;

  final List<Widget>? actions;
  final VoidCallback? onMenuPressed;
  final VoidCallback? onBackPressed;

  /// Opens the ancestor breadcrumb. It is handed the context of whichever
  /// control raised it, so the menu is anchored under the thing that was
  /// touched.
  final void Function(BuildContext anchorContext)? onShowAncestors;

  @override
  Widget build(BuildContext context) {
    return SeatedBar(
      title: title,
      builder: (context, seated) =>
          ToolbarEndsInset(child: _bar(context, seated)),
    );
  }

  Widget _bar(BuildContext context, SeatedToolbar? seated) {
    final colorScheme = Theme.of(context).colorScheme;
    // The toolbar copy sits at opacity 0 until the bar collapses, and
    // `AppBar`'s own heading around it was then left with no label; each
    // copy is the level-1 heading while it is the one on screen, over the
    // list's level-2 FOLDERS / NOTES.
    final collapsedTitle = AppBarHeading(
      child: Text(
        title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: AppBarMetrics.titleFontSize,
          fontWeight: AppBarMetrics.titleFontWeight,
        ),
      ),
    );
    // With the extents and the flexible space given, the large variant differs
    // from the plain one in fading the whole title slot, and in a column the
    // way back stands there.
    final bar = seated == null ? SliverAppBar.large : SliverAppBar.new;
    return bar(
      pinned: true,
      automaticallyImplyLeading: false,
      expandedHeight: expandedHeightFor(
        isRootPage,
        MediaQuery.textScalerOf(context),
      ),
      toolbarHeight: AppBarMetrics.toolbarHeight,
      collapsedHeight:
          MediaQuery.paddingOf(context).top + AppBarMetrics.toolbarHeight,
      backgroundColor: colorScheme.pageGround,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      actionsIconTheme: seated == null
          ? IconThemeData(
              size: AppBarMetrics.glyphSize,
              color: colorScheme.onSurface,
            )
          : null,
      leadingWidth: seated != null || isRootPage ? null : LeadingNavPair.width,
      leading: seated != null
          ? null
          : isRootPage
          ? _menuButton()
          : _leadingPair(),
      titleSpacing: seated == null ? null : 0,
      excludeHeaderSemantics: true,
      title: seated == null
          ? collapsedTitle
          : seated.title(
              _FadedUntilCollapsed(child: collapsedTitle),
              actions: actions,
            ),
      actions: seated == null ? actions : seated.actions(actions),
      flexibleSpace: _FolderFlexibleSpace(
        title: title,
        eyebrow: eyebrow,
        isRootPage: isRootPage,
        onEyebrowTap: onShowAncestors,
      ),
    );
  }

  Widget _menuButton() {
    return Builder(
      builder: (context) => AutomationId(
        identifier: SemanticsIds.navMenu,
        child: IconButton(
          icon: const Icon(Icons.menu_rounded),
          iconSize: AppBarMetrics.glyphSize,
          tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
          onPressed: onMenuPressed ?? () => Scaffold.of(context).openDrawer(),
        ),
      ),
    );
  }

  Widget _leadingPair() {
    return Builder(
      builder: (context) => LeadingNavPair(
        onBack: onBackPressed ?? () => AppNavigator.pop(context),
        onMenu: onMenuPressed ?? () => Scaffold.of(context).openDrawer(),
        onBackLongPress: onShowAncestors,
        backLongPressLabel: AppLocalizations.of(context)!.showAncestors,
      ),
    );
  }
}

/// Shows [child] once the bar has collapsed, as `SliverAppBar.large` does its
/// whole title slot, whose duration and curve these are.
class _FadedUntilCollapsed extends StatelessWidget {
  const _FadedUntilCollapsed({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>()!;
    return AnimatedOpacity(
      opacity: settings.isScrolledUnder! ? 1 : 0,
      duration: const Duration(milliseconds: 500),
      curve: const Cubic(0.2, 0.0, 0.0, 1.0),
      child: child,
    );
  }
}

/// The expanded half of [FolderSliverAppBar].
///
/// Laid out the way the framework lays out its own large title: the toolbar's
/// height is reserved at the top, the rest is bottom-aligned and clipped, so
/// the headline slides up under the toolbar as the bar collapses. The child is
/// measured unconstrained ([OverflowBox]) because a shrinking flex child would
/// otherwise overflow rather than slide.
///
/// The eyebrow owns the first line under the toolbar and nothing separates
/// the two: a page names its parent immediately or not at all. Where there is
/// no parent to name, that line becomes the space above the title instead.
class _FolderFlexibleSpace extends StatelessWidget {
  const _FolderFlexibleSpace({
    required this.title,
    required this.isRootPage,
    this.eyebrow,
    this.onEyebrowTap,
  });

  final String title;
  final bool isRootPage;
  final String? eyebrow;
  final void Function(BuildContext anchorContext)? onEyebrowTap;

  @override
  Widget build(BuildContext context) {
    final settings = context
        .dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>()!;
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final parent = eyebrow;

    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: AppBarMetrics.largeTitleMaxTextScale,
      child: Column(
        children: [
          SizedBox(height: settings.minExtent),
          Expanded(
            child: ClipRect(
              child: OverflowBox(
                alignment: AlignmentDirectional.bottomStart,
                minHeight: 0,
                maxHeight: double.infinity,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (parent != null)
                      _Eyebrow(
                        label: parent,
                        onTap: onEyebrowTap,
                        color: colorScheme.onSurfaceVariant,
                      )
                    else if (isRootPage)
                      const SizedBox(
                        height: AppBarMetrics.largeTitleTopPaddingAtRoot,
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(
                        AppBarMetrics.largeTitlePadding,
                        0,
                        AppBarMetrics.largeTitlePadding,
                        AppBarMetrics.largeTitleBottomPadding,
                      ),
                      child: AppBarHeading(
                        child: Text(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: colorScheme.onSurface,
                            fontSize: AppBarMetrics.largeTitleFontSize,
                            fontWeight: FontWeight.w500,
                            height: AppBarMetrics.largeTitleHeight,
                            letterSpacing:
                                AppBarMetrics.largeTitleLetterSpacing,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The parent folder's name above the large title, and the screen-reader
/// reachable twin of the Back button's long-press: a long press alone is
/// invisible to TalkBack.
class _Eyebrow extends StatelessWidget {
  const _Eyebrow({required this.label, required this.color, this.onTap});

  final String label;
  final Color color;
  final void Function(BuildContext anchorContext)? onTap;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(color: color, fontSize: AppBarMetrics.eyebrowFontSize),
    );
    final tap = onTap;
    final height = FolderSliverAppBar.eyebrowHeightFor(
      MediaQuery.textScalerOf(context),
    );
    if (tap == null) {
      return SizedBox(
        height: height,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppBarMetrics.eyebrowPadding,
            ),
            child: text,
          ),
        ),
      );
    }
    return Builder(
      builder: (anchorContext) => SizedBox(
        height: height,
        child: Align(
          alignment: AlignmentDirectional.centerStart,
          child: InkWell(
            onTap: () => tap(anchorContext),
            borderRadius: BorderRadius.circular(6),
            child: Semantics(
              button: true,
              hint: AppLocalizations.of(anchorContext)!.showAncestors,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppBarMetrics.eyebrowPadding,
                ),
                child: text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
