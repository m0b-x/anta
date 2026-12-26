import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../services/mac_window.dart';
import '../services/shell_controller.dart';
import 'shell_back_button.dart';

/// What the bars of one column of the Mac's shell keep clear of at each end of
/// the toolbar line, in logical pixels along the text's direction.
///
/// The shell gives each column its own: the leading one has the window's three
/// buttons and Show Sidebar over it while the sidebar is away. Nothing is
/// reserved at a [trailing] end yet, and a bar reads both all the same, so
/// that what comes to stand there moves no bar's code.
///
/// A page over the whole window is in no column and has the three buttons over
/// it too. Its route says so ([of]) rather than one of these around the
/// navigator, which would reach the panels as well.
class ToolbarEnds extends InheritedWidget {
  const ToolbarEnds({
    super.key,
    this.leading = 0,
    this.trailing = 0,
    required super.child,
  });

  final double leading;
  final double trailing;

  /// The ends reserved where [context] is: its column's, or on a page over the
  /// whole window the room of the window's own buttons. None on the phone, nor
  /// in a panel, a dialog or a menu, which stand in the middle of the window.
  ///
  /// Outside a column [context] is not told when the window enters or leaves
  /// full screen; a [ToolbarEndsInset] is.
  static ({double leading, double trailing}) of(BuildContext context) {
    final ends = context.dependOnInheritedWidgetOfExactType<ToolbarEnds>();
    if (ends != null) return (leading: ends.leading, trailing: ends.trailing);
    final inset = _isOverWindow(context)
        ? MacWindow.instance.leadingInset.value
        : 0.0;
    return (
      leading: inset == 0 ? 0 : inset + ShellMetrics.windowButtonsGap,
      trailing: 0,
    );
  }

  /// Whether [context] is in a column at all, whatever is reserved there.
  static bool _isInColumn(BuildContext context) =>
      context.getInheritedWidgetOfExactType<ToolbarEnds>() != null;

  /// Whether [context], in no column, is on a page of the Mac's whole window.
  static bool _isOverWindow(BuildContext context) =>
      MacLayout.active && ModalRoute.of(context) is PageRoute;

  /// What is left of [own], a bar's own room at an end, beyond the [reserved]
  /// one: the two are not added.
  static double beyond(double own, double reserved) =>
      math.max(0, own - reserved);

  @override
  bool updateShouldNotify(ToolbarEnds oldWidget) =>
      leading != oldWidget.leading || trailing != oldWidget.trailing;
}

/// The toolbar's own room in each column, by `docs/macos-seam-sizes.md`: from
/// the column's edges to its title and its last action, and between two
/// actions.
extension ColumnToolbar on ShellColumn {
  EdgeInsetsDirectional get toolbarPadding => switch (this) {
    ShellColumn.list => ShellMetrics.toolbarListPadding,
    ShellColumn.detail => ShellMetrics.toolbarDetailPadding,
  };

  double get toolbarGap => switch (this) {
    ShellColumn.list => ShellMetrics.toolbarListGap,
    ShellColumn.detail => ShellMetrics.toolbarDetailGap,
  };
}

/// Hands [child], a Material bar or its sliver, the [ToolbarEnds] as
/// horizontal padding, which an `AppBar` insets its toolbar by. Around the bar
/// alone: the page beneath it starts at the column's edge, or the window's.
///
/// A seated page's bar also gets what every bar of a column shares, as a
/// theme, so that a page's raw `AppBar` has it too where it says nothing else:
/// the title at the start whatever stands after it, where macOS centres one
/// beside fewer than two actions; the end the last action keeps; the glyphs of
/// Hide and Show Sidebar. Its text, the actions' too, follows the zoom up to
/// [ShellMetrics.toolbarMaxTextScale], and its tooltips all the way; a bar whose
/// `bottom` is to follow it further hands that the page's own scale.
///
/// [child] itself where nothing is ever reserved: on the phone and in a panel.
/// Elsewhere the padding is there at zero too, or the bar would be built anew,
/// and a search field in it lose its caret, when the sidebar goes or the
/// window enters full screen.
class ToolbarEndsInset extends StatelessWidget {
  const ToolbarEndsInset({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (ToolbarEnds._isInColumn(context)) return _inset(context);
    if (!ToolbarEnds._isOverWindow(context)) return child;
    return ListenableBuilder(
      listenable: MacWindow.instance.leadingInset,
      builder: (context, _) => _inset(context),
    );
  }

  Widget _inset(BuildContext context) {
    final (:leading, :trailing) = ToolbarEnds.of(context);
    final media = MediaQuery.of(context);
    final ends = EdgeInsetsDirectional.only(start: leading, end: trailing);
    final column = ShellSeat.of(context)?.seat.column;
    return MediaQuery(
      data: media.copyWith(
        padding: media.padding + ends.resolve(Directionality.of(context)),
        textScaler: column == null
            ? null
            : media.textScaler.clamp(
                maxScaleFactor: ShellMetrics.toolbarMaxTextScale,
              ),
      ),
      child: column == null ? child : _seated(context, column, trailing),
    );
  }

  Widget _seated(BuildContext context, ShellColumn column, double trailing) {
    final glyphs = IconThemeData(
      size: AppBarMetrics.glyphSize,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
    );
    return AppBarTheme(
      data: AppBarTheme.of(context).copyWith(
        centerTitle: false,
        iconTheme: glyphs,
        actionsIconTheme: glyphs,
        actionsPadding: EdgeInsetsDirectional.only(
          end: ToolbarEnds.beyond(column.toolbarPadding.end, trailing),
        ),
      ),
      child: TooltipTheme(data: _tooltips(context), child: child),
    );
  }

  /// What Material draws a desktop's tooltip at, which it says nowhere.
  static const double _tooltipFontSize = 12;

  /// A tooltip takes its text scale where it is raised, not where it is drawn:
  /// past the bar's clamp its text is made larger by as much as the clamp
  /// takes, for it stands over the page, and is where a cut title is whole.
  ///
  /// A menu or a dialog opened from the bar takes this theme along and not the
  /// clamp, so a tooltip in one would be too large past it: none has any.
  static TooltipThemeData _tooltips(BuildContext context) {
    final tooltips = TooltipTheme.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final theme = Theme.of(context);
    final style =
        tooltips.textStyle ??
        theme.textTheme.bodyMedium!.copyWith(
          color: theme.brightness == Brightness.dark
              ? Colors.black
              : Colors.white,
          fontSize: _tooltipFontSize,
        );
    final size = style.fontSize ?? _tooltipFontSize;
    final whole = scaler.scale(size);
    if (whole <= size * ShellMetrics.toolbarMaxTextScale) return tooltips;
    return tooltips.copyWith(
      textStyle: style.copyWith(
        fontSize: whole / ShellMetrics.toolbarMaxTextScale,
      ),
    );
  }
}

/// A page's own `AppBar` made fit for a column: clear of the [ToolbarEnds],
/// and its page named to the one stacked over it. For a column's first page
/// whose bar is none of `unified_app_bars.dart`: it draws no way back. A page
/// stacked over another needs one of those, which do.
class ToolbarEndsBar extends StatelessWidget implements PreferredSizeWidget {
  const ToolbarEndsBar({super.key, this.title, required this.child});

  /// The page's name, for a bar whose title is a widget ([ColumnEntry.title]
  /// of `shell_controller.dart`).
  final String? title;

  final PreferredSizeWidget child;

  /// The glyphs of a page's own bar: the phone's `onSurface` where the page
  /// is a route, and none of its own in a column — an icon theme the bar is
  /// given outranks the toolbar's, which draws them like Show Sidebar beside
  /// them.
  static IconThemeData? glyphs(BuildContext context) =>
      ShellSeat.of(context) != null
      ? null
      : IconThemeData(
          size: AppBarMetrics.glyphSize,
          color: Theme.of(context).colorScheme.onSurface,
        );

  @override
  Size get preferredSize => child.preferredSize;

  @override
  Widget build(BuildContext context) => SeatedBar(
    title: title,
    builder: (context, seated) {
      final bar = ToolbarEndsInset(child: child);
      if (seated == null) return bar;
      return AppBarTheme(
        data: AppBarTheme.of(
          context,
        ).copyWith(titleSpacing: seated.titleStart(context)),
        child: bar,
      );
    },
  );
}
