import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart' show CodeEditorTapRegion;
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../services/auto_save_service.dart';
import '../services/app_navigator.dart';
import '../services/shell_controller.dart';
import 'app_bar_heading.dart';
import 'automation_id.dart';
import 'focus_ring.dart';
import 'leading_nav_pair.dart';
import 'note_search_bar.dart' show NoteFindTapRegion;
import 'search_field_app_bar.dart';
import 'shell_back_button.dart';
import 'split_panel.dart';
import 'toolbar_ends.dart';
import 'toolbar_title.dart';

enum AppBarStyle { main, settings }

class UnifiedAppBar extends StatelessWidget implements PreferredSizeWidget {
  final Widget? leading;
  final bool automaticallyImplyLeading;
  final Widget? title;
  final List<Widget>? actions;
  final double? elevation;
  final double? toolbarHeight;
  final double? leadingWidth;
  final AppBarStyle style;

  /// What the main-style bar sits on, for a host that owns a ground of its
  /// own. Supplying it also switches the scroll tint off, so the bar cannot
  /// drift off its page's colour the moment the list moves under it. Null
  /// leaves the bar on the theme's default surface, which is what the editor
  /// wants.
  final Color? backgroundColor;

  /// Set by a bar whose [title] carries its own heading semantics: `AppBar`'s
  /// wrapper would otherwise stay behind as a second, unlabelled heading.
  final bool excludeHeaderSemantics;

  /// False on a page of the Mac's list column that has its path under the bar:
  /// the way back is then its chevron alone, and [title] has the label's room.
  final bool labelsBack;

  /// The page's name as text, for the way back of a page stacked over it in a
  /// column of the Mac's shell: [title] is a widget and cannot say it. Null
  /// says nothing.
  final String? pageTitle;

  const UnifiedAppBar({
    super.key,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.title,
    this.actions,
    this.elevation,
    this.toolbarHeight,
    this.leadingWidth,
    this.backgroundColor,
    this.style = AppBarStyle.main,
    this.pageTitle,
  }) : excludeHeaderSemantics = false,
       labelsBack = true;

  const UnifiedAppBar.main({
    super.key,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.title,
    this.actions,
    this.elevation,
    this.toolbarHeight,
    this.leadingWidth,
    this.backgroundColor,
    this.excludeHeaderSemantics = false,
    this.pageTitle,
    this.labelsBack = true,
  }) : style = AppBarStyle.main;

  /// The settings family's bar: flat on [backgroundColor], or on
  /// `pageGround` — the ground the settings kit's list paints — when none is
  /// given.
  const UnifiedAppBar.settings({
    super.key,
    this.leading,
    this.automaticallyImplyLeading = true,
    this.title,
    this.actions,
    this.elevation,
    this.toolbarHeight,
    this.leadingWidth,
    this.backgroundColor,
    this.excludeHeaderSemantics = false,
    this.pageTitle,
  }) : style = AppBarStyle.settings,
       labelsBack = true;

  @override
  Size get preferredSize =>
      Size.fromHeight(toolbarHeight ?? AppBarMetrics.toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    // The browser's bar is a `SliverAppBar.large` that a gradient cannot
    // follow across 116 px of collapse, and the editor's bar is the shape it
    // settles into — so every bar is flat Material 3: the main style on the
    // surface unless its host hands over a ground of its own, the settings
    // style on the settings kit's `pageGround`. A ground also switches the
    // scrolled-under tint off, so the bar cannot drift off its page's colour.
    final ground =
        backgroundColor ??
        (style == AppBarStyle.settings ? colorScheme.pageGround : null);
    return SeatedBar(
      title: pageTitle,
      builder: (context, seated) {
        return ToolbarEndsInset(
          child: AppBar(
            leading: leading,
            leadingWidth: leadingWidth,
            automaticallyImplyLeading:
                automaticallyImplyLeading && seated == null,
            toolbarHeight: preferredSize.height,
            actionsIconTheme: seated == null
                ? IconThemeData(
                    size: AppBarMetrics.glyphSize,
                    color: colorScheme.onSurface,
                  )
                : null,
            // `AppBar`'s heading would take the way back in with the title.
            title: seated == null
                ? title
                : seated.title(
                    excludeHeaderSemantics || title == null
                        ? title
                        : Semantics(header: true, child: title),
                    actions: actions,
                    impliesBack: automaticallyImplyLeading,
                    labelsBack: labelsBack,
                    hasOwnLeading: leading != null,
                  ),
            titleSpacing: seated == null ? null : 0,
            excludeHeaderSemantics: excludeHeaderSemantics || seated != null,
            actions: seated == null ? actions : seated.actions(actions),
            elevation: elevation,
            backgroundColor: ground,
            surfaceTintColor: ground == null ? null : Colors.transparent,
            scrolledUnderElevation: ground == null ? null : 0,
          ),
        );
      },
    );
  }
}

/// A button of a [NoteAppBar] that the Mac leaves out where the column is
/// narrow, for the title to have its room: the menu after it offers the same.
class SpareBarAction extends StatelessWidget {
  const SpareBarAction({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
}

class NoteAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;
  final bool hasChanges;

  /// Read-only by contract: the bar only listens. Typed as a
  /// [ValueListenable] so a coordinator can expose its status without
  /// handing the widget tree a notifier it could write to.
  final ValueListenable<SaveStatus>? saveStatusNotifier;
  final List<Widget>? actions;
  final VoidCallback? onBackPressed;

  /// Defaults to the enclosing [Scaffold]'s drawer, which is the editor's own.
  final VoidCallback? onMenuPressed;
  final VoidCallback? onTitleTap;

  /// A note of mine in a folder I share wears the share sign hugging its
  /// title (share surfaces §6.7, spec F6a); [sharedLabel] is what the sign
  /// says to a screen reader, "Shared with {name}".
  final bool shared;
  final String? sharedLabel;

  const NoteAppBar({
    super.key,
    required this.title,
    this.hasChanges = false,
    this.saveStatusNotifier,
    this.actions,
    this.onBackPressed,
    this.onMenuPressed,
    this.onTitleTap,
    this.shared = false,
    this.sharedLabel,
  });

  @override
  Size get preferredSize => Size.fromHeight(AppBarMetrics.toolbarHeight);

  @override
  Widget build(BuildContext context) {
    if (MacLayout.active) return _MacNoteBar(this);
    final titleText = Text(
      title,
      style: TextStyle(
        fontSize: AppBarMetrics.titleFontSize,
        fontWeight: AppBarMetrics.titleFontWeight,
      ),
      overflow: TextOverflow.ellipsis,
    );
    return UnifiedAppBar.main(
      automaticallyImplyLeading: false,
      pageTitle: title,
      toolbarHeight: AppBarMetrics.toolbarHeight,
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      leadingWidth: LeadingNavPair.width,
      leading: Builder(
        builder: (context) => LeadingNavPair(
          onBack: onBackPressed ?? () => AppNavigator.maybePop(context),
          onMenu: onMenuPressed ?? () => Scaffold.of(context).openDrawer(),
        ),
      ),
      // The title is the rename button, and says so to a screen reader.
      title: Semantics(
        button: onTitleTap != null,
        label: onTitleTap == null
            ? null
            : AppLocalizations.of(context)!.editTitle,
        child: GestureDetector(
          onTap: onTitleTap,
          child: Row(
            children: [
              Expanded(
                child: shared
                    ? Row(
                        children: [
                          Flexible(child: titleText),
                          const SizedBox(width: RowMetrics.shareMarkGap),
                          Semantics(
                            label: sharedLabel,
                            child: ExcludeSemantics(
                              child: Icon(
                                Icons.group_rounded,
                                size: RowMetrics.shareMarkSize,
                                color: Theme.of(
                                  context,
                                ).colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      )
                    : titleText,
              ),
              _SaveStatusIndicator(
                hasChanges: hasChanges,
                saveStatusNotifier: saveStatusNotifier,
              ),
            ],
          ),
        ),
      ),
      actions: actions,
    );
  }
}

/// The [NoteAppBar] of the Mac, in a column and over the whole window alike:
/// no menu button, for the sidebar is the drawer, the title and what is said of
/// the note together at the start, and one ground with the text under it.
///
/// Part of the editor to its tap region, and of the note's find bar to its
/// own: a click on the bar leaves the keys, the caret and the selection in the
/// text, or in the field that looks for something in it.
class _MacNoteBar extends StatelessWidget {
  const _MacNoteBar(this.bar);

  final NoteAppBar bar;

  @override
  Widget build(BuildContext context) => CodeEditorTapRegion(
    // Rebuilt as the page beneath comes or goes, which the title's place
    // depends on.
    child: NoteFindTapRegion(
      child: SeatedBar(
        builder: (context, _) => LayoutBuilder(
          builder: (context, room) {
            final seat = ShellSeat.of(context)?.seat;
            final isRoomy = room.maxWidth >= ShellMetrics.toolbarRoomyFrom;
            return UnifiedAppBar.settings(
              pageTitle: bar.title,
              backgroundColor: Theme.of(context).colorScheme.surface,
              // The title is the heading itself, and not the row it stands in.
              excludeHeaderSemantics: true,
              // A column draws its own way back; over the window it is the
              // arrow the settings' bars wear there, by the same id.
              leading: seat != null
                  ? null
                  : AutomationId(
                      identifier: SemanticsIds.navBack,
                      child: BackButton(
                        onPressed:
                            bar.onBackPressed ??
                            () => AppNavigator.maybePop(context),
                      ),
                    ),
              title: _MacNoteTitle(
                bar,
                isColumnsFirst: seat != null && seat.below == null,
              ),
              actions: [
                for (final action in bar.actions ?? const <Widget>[])
                  if (isRoomy || action is! SpareBarAction) action,
              ],
            );
          },
        ),
      ),
    ),
  );
}

/// The title of a [_MacNoteBar], its sharing sign and its save status, one
/// after the other from the start: of the three only the title gives way, and
/// a [SpareBarAction] before it.
class _MacNoteTitle extends StatelessWidget {
  const _MacNoteTitle(this.bar, {required this.isColumnsFirst});

  /// What the target reaches beyond the words at either side.
  static const double _reach = 4;

  /// The tints Material gives the buttons beside it.
  static const double _pressedTint = 0.10;
  static const double _hoveredTint = 0.08;

  final NoteAppBar bar;

  /// Whether the words themselves start where the column's bars start, the
  /// target reaching into the room before them. Drawn there only: the bar
  /// hears no click before its title's own start.
  final bool isColumnsFirst;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final after = SizedBox(width: isColumnsFirst ? 0 : _reach);
    final before = isColumnsFirst ? -_reach : 0.0;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: Transform.translate(
            offset: switch (Directionality.of(context)) {
              TextDirection.ltr => Offset(before, 0),
              TextDirection.rtl => Offset(-before, 0),
            },
            child: _target(context, colorScheme),
          ),
        ),
        if (bar.shared) ...[
          after,
          Semantics(
            label: bar.sharedLabel,
            child: ExcludeSemantics(
              child: Icon(
                Icons.group_rounded,
                size: RowMetrics.shareMarkSize,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
        if (bar.saveStatusNotifier != null || bar.hasChanges) ...[
          if (!bar.shared) after,
          _SaveStatusIndicator(
            hasChanges: bar.hasChanges,
            saveStatusNotifier: bar.saveStatusNotifier,
            gap: bar.shared ? AppBarMetrics.saveStatusGap : 0,
          ),
        ],
      ],
    );
  }

  Widget _target(BuildContext context, ColorScheme colorScheme) {
    final words = SizedBox(
      height: ShellMetrics.toolbarButtonSize,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: _reach),
        child: Align(
          widthFactor: 1,
          child: Text(
            bar.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppBarMetrics.titleFontSize,
              fontWeight: AppBarMetrics.titleFontWeight,
              color: colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
    final onTap = bar.onTitleTap;
    if (onTap == null) {
      return AppBarHeading(
        identifier: SemanticsIds.editorTitle,
        child: Tooltip(
          message: bar.title,
          excludeFromSemantics: true,
          child: words,
        ),
      );
    }
    final rename = AppLocalizations.of(context)!.editTitle;
    final radius = BorderRadius.circular(ShellMetrics.toolbarButtonRadius);
    return MergeSemantics(
      child: AppBarHeading(
        identifier: SemanticsIds.editorTitle,
        child: Semantics(
          button: true,
          label: bar.title,
          hint: rename,
          child: Tooltip(
            // The bar cuts a name it has no room for, and says it whole here.
            message: '${bar.title}\n$rename',
            excludeFromSemantics: true,
            child: FocusRing(
              borderRadius: radius,
              child: InkWell(
                borderRadius: radius,
                mouseCursor: SystemMouseCursors.click,
                overlayColor: WidgetStateProperty<Color?>.fromMap({
                  WidgetState.pressed | WidgetState.focused: colorScheme
                      .onSurface
                      .withValues(alpha: _pressedTint),
                  WidgetState.hovered: colorScheme.onSurface.withValues(
                    alpha: _hoveredTint,
                  ),
                }),
                onTap: onTap,
                child: ExcludeSemantics(child: words),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Animated save-status chip shown next to the note title.
///
/// Listens to the [SaveStatus] value notifier and cross-fades between
/// states.  Keeps the widget tree lightweight – only rebuilds this subtree
/// when the status actually changes.
///
/// The slot is a fixed square whatever the status: an 8 dp dot becoming a
/// 14 dp cloud would otherwise re-measure the title beside it and reflow a
/// long name mid-keystroke.
class _SaveStatusIndicator extends StatelessWidget {
  final bool hasChanges;
  final ValueListenable<SaveStatus>? saveStatusNotifier;

  /// Addresses the slot from a test that measures whether the title's room
  /// is really constant.
  static const Key slotKey = ValueKey('note-app-bar-save-status');

  /// Between what stands before the slot and the slot.
  final double gap;

  const _SaveStatusIndicator({
    required this.hasChanges,
    this.saveStatusNotifier,
    this.gap = AppBarMetrics.saveStatusGap,
  });

  @override
  Widget build(BuildContext context) {
    final notifier = saveStatusNotifier;
    if (notifier == null) {
      return _spoken(
        context,
        hasChanges ? SaveStatus.unsaved : null,
        _slot(hasChanges ? _dot(context) : const SizedBox.shrink()),
      );
    }

    return ValueListenableBuilder<SaveStatus>(
      valueListenable: notifier,
      builder: (context, status, _) {
        final effective = hasChanges && status == SaveStatus.saved
            ? SaveStatus.unsaved
            : status;
        return _spoken(
          context,
          effective,
          _slot(
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 250),
              layoutBuilder: (currentChild, previousChildren) {
                final allChildren = [...previousChildren, ?currentChild];
                final seenKeys = <Key>{};
                final uniqueChildren = <Widget>[];

                for (final child in allChildren.reversed) {
                  final key = child.key;
                  if (key != null && !seenKeys.contains(key)) {
                    seenKeys.add(key);
                    uniqueChildren.insert(0, child);
                  } else if (key == null) {
                    uniqueChildren.insert(0, child);
                  }
                }

                return Stack(
                  fit: StackFit.passthrough,
                  alignment: Alignment.center,
                  children: uniqueChildren,
                );
              },
              child: _buildIcon(context, effective),
            ),
          ),
        );
      },
    );
  }

  /// The glyph's spoken state — a glyph alone says nothing to TalkBack.
  /// Only a failed save is a live region: the others change on every
  /// pause in typing and would interrupt the reader each time.
  Widget _spoken(BuildContext context, SaveStatus? status, Widget child) {
    if (status == null) return child;
    final l10n = AppLocalizations.of(context)!;
    final label = switch (status) {
      SaveStatus.saved => l10n.saveStateSaved,
      SaveStatus.unsaved => l10n.saveStateUnsaved,
      SaveStatus.saving => l10n.saveStateSaving,
      SaveStatus.error => l10n.saveStateError,
    };
    final spoken = Semantics(
      container: true,
      label: label,
      liveRegion: status == SaveStatus.error,
      child: ExcludeSemantics(child: child),
    );
    // A pointer can rest on the glyph; a finger has the words read out.
    if (!MacLayout.active) return spoken;
    return Tooltip(message: label, excludeFromSemantics: true, child: spoken);
  }

  Widget _slot(Widget child) {
    return Padding(
      key: slotKey,
      padding: EdgeInsets.only(left: gap),
      child: SizedBox.square(
        dimension: AppBarMetrics.saveStatusSlotSize,
        child: Center(child: child),
      ),
    );
  }

  Widget _buildIcon(BuildContext context, SaveStatus status) {
    final colorScheme = Theme.of(context).colorScheme;

    switch (status) {
      case SaveStatus.saved:
        return _icon(
          key: const ValueKey('saved'),
          icon: Icons.cloud_done_outlined,
          // At half strength the glyph is 2.4:1, which the phone keeps.
          color: MacLayout.active
              ? colorScheme.onSurfaceVariant
              : colorScheme.onSurfaceVariant.withValues(alpha: 0.5),
        );
      case SaveStatus.unsaved:
        return _dot(context);
      case SaveStatus.saving:
        return _icon(
          key: const ValueKey('saving'),
          icon: Icons.sync,
          color: colorScheme.tertiary,
          spinning: true,
        );
      case SaveStatus.error:
        return _icon(
          key: const ValueKey('error'),
          icon: Icons.error_outline,
          color: colorScheme.error,
        );
    }
  }

  Widget _icon({
    required Key key,
    required IconData icon,
    required Color color,
    double size = AppBarMetrics.saveStatusSlotSize,
    bool spinning = false,
  }) {
    if (spinning) {
      return KeyedSubtree(
        key: key,
        child: _SpinningIcon(icon: icon, size: size, color: color),
      );
    }
    return Icon(icon, key: key, size: size, color: color);
  }

  Widget _dot(BuildContext context) {
    return Container(
      key: const ValueKey('dot'),
      width: AppBarMetrics.saveStatusDotSize,
      height: AppBarMetrics.saveStatusDotSize,
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary,
        shape: BoxShape.circle,
      ),
    );
  }
}

/// A continuously rotating icon used for the "Saving…" state.
class _SpinningIcon extends StatefulWidget {
  final IconData icon;
  final double size;
  final Color color;

  const _SpinningIcon({
    required this.icon,
    required this.size,
    required this.color,
  });

  @override
  State<_SpinningIcon> createState() => _SpinningIconState();
}

class _SpinningIconState extends State<_SpinningIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1000),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RotationTransition(
      turns: _controller,
      child: Icon(widget.icon, size: widget.size, color: widget.color),
    );
  }
}

class SettingsAppBar extends StatelessWidget implements PreferredSizeWidget {
  final String title;

  /// What the page holds, under its name on the Mac ([ToolbarTitle]), where a
  /// pane of Settings leaves it out: its header has one line. Empty while it
  /// is not known yet. The phone never draws it.
  final String? subtitle;
  final List<Widget>? actions;

  /// The page's own ground, for a page that paints one; null puts the bar
  /// on `pageGround`, the settings kit's ground ([UnifiedAppBar.settings]).
  final Color? backgroundColor;

  /// A `SemanticsIds` entry put on the title, so a device script can tell
  /// which page is on top without reading translated text.
  final String? identifier;

  const SettingsAppBar({
    super.key,
    required this.title,
    this.subtitle,
    this.actions,
    this.backgroundColor,
    this.identifier,
  });

  @override
  Size get preferredSize => Size.fromHeight(AppBarMetrics.toolbarHeight);

  /// In a pane of the Mac's Settings the bar is the pane's own.
  @override
  Widget build(BuildContext context) {
    if (SplitPanel.isAround(context)) {
      return PaneHeader(
        title: title,
        identifier: identifier,
        actions: actions,
      );
    }
    final scaffold = Scaffold.maybeOf(context);
    final subtitle = MacLayout.active ? this.subtitle : null;
    final Widget titleText = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: AppBarMetrics.titleFontSize,
        fontWeight: AppBarMetrics.titleFontWeight,
      ),
    );
    return UnifiedAppBar.settings(
      backgroundColor: backgroundColor,
      toolbarHeight: AppBarMetrics.toolbarHeight,
      pageTitle: title,
      leading: _impliedBack(context, scaffold),
      // An identifier always starts a node of its own, so the label would
      // leave the node `AppBar` marks as the heading; the title's own node is
      // the heading instead, with or without an id — a page without one (the
      // categories page, the guide) would otherwise hold its level-2 section
      // headers under a heading of no level.
      title: subtitle == null
          ? AppBarHeading(identifier: identifier, child: titleText)
          : ToolbarTitle(
              title: title,
              subtitle: subtitle,
              identifier: identifier,
            ),
      excludeHeaderSemantics: true,
      actions: actions,
    );
  }

  /// The arrow `AppBar` would imply, the only leading a settings bar draws
  /// (D3: back lands on the route beneath, never on a drawer), drawn
  /// here so it carries [SemanticsIds.navBack] — a device script then leaves
  /// every settings page by one id. Only where `AppBar` would draw a back
  /// arrow (a drawer implies its menu button, a full-screen dialog its close
  /// button, and both stay `AppBar`'s); it pops `null`, as that arrow does,
  /// but through [AppNavigator]: a raw pop from a column of the Mac's shell is
  /// asked of the home route and of every column's `PopScope`. In a column
  /// itself the bar beneath draws the way back ([SeatedToolbar]).
  static Widget? _impliedBack(BuildContext context, ScaffoldState? scaffold) {
    if (ShellSeat.of(context) != null) return null;
    if (scaffold?.hasDrawer ?? false) return null;
    final route = ModalRoute.of(context);
    if (!(route?.impliesAppBarDismissal ?? false)) return null;
    if (route is PageRoute && route.fullscreenDialog) return null;
    return AutomationId(
      identifier: SemanticsIds.navBack,
      child: BackButton(onPressed: () => AppNavigator.maybePop(context)),
    );
  }
}

/// The standalone search route's bar.
///
/// Field and clear button are [SearchBarField] and [SearchBarClearAction],
/// the same two the in-place `SearchFieldAppBar` wears, so the two search
/// surfaces cannot drift apart again.
class SearchAppBar extends StatelessWidget implements PreferredSizeWidget {
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onClear;

  const SearchAppBar({
    super.key,
    required this.controller,
    this.focusNode,
    required this.hintText,
    this.onChanged,
    this.onSubmitted,
    this.onClear,
  });

  @override
  Size get preferredSize => Size.fromHeight(AppBarMetrics.toolbarHeight);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final clear = onClear;
    final field = SearchBarField(
      controller: controller,
      focusNode: focusNode,
      hintText: hintText,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
    );
    final actions = <Widget>[
      if (clear != null)
        SearchBarClearAction(controller: controller, onClear: clear),
    ];

    return SeatedBar(
      builder: (context, seated) => ToolbarEndsInset(
        child: AppBar(
          automaticallyImplyLeading: seated == null,
          titleSpacing: seated == null ? null : 0,
          toolbarHeight: AppBarMetrics.toolbarHeight,
          backgroundColor: colorScheme.pageGround,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          actionsIconTheme: seated == null
              ? IconThemeData(
                  size: AppBarMetrics.glyphSize,
                  color: colorScheme.onSurface,
                )
              : null,
          // [SearchBarField] is the heading itself.
          excludeHeaderSemantics: true,
          title: seated == null ? field : seated.title(field, actions: actions),
          actions: seated == null ? actions : seated.actions(actions),
        ),
      ),
    );
  }
}
