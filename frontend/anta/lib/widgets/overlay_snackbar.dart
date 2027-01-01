import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../constants/form_metrics.dart';
import '../constants/shell_metrics.dart';
import '../constants/snackbar_metrics.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../services/app_navigator.dart';
import '../services/page_seat.dart';
import '../services/shell_controller.dart';
import 'form_sheet_presenter.dart';

/// What a message sits at the bottom of on the Mac (D20 of
/// `docs/macos-seam.md`). A kind and never a place: it is settled when the
/// message is raised, and where that is may move while it shows.
enum SnackbarArea {
  /// The pages beside the sidebar.
  content,

  /// The whole window, or the whole of the overlay a page has of its own; the
  /// only one off the Mac.
  window;

  /// The area of what [context] is in: [content] for a seated page and for
  /// the shell's own chrome, [window] for whatever lies over them.
  ///
  /// A context in no page is the navigator's own, through which a page that
  /// has left speaks: its message joins the pages while they are in front, or
  /// it would stand apart from every other message of theirs.
  ///
  /// A page that keeps its messages in its own column brings an overlay for
  /// them, and the whole of that one is their area.
  static SnackbarArea of(BuildContext context) {
    final shell = AppNavigator.shell;
    if (shell == null) return window;
    final overlay = Overlay.maybeOf(context);
    if (overlay != null &&
        overlay != AppNavigator.navigatorKey.currentState?.overlay) {
      return window;
    }
    return switch (PageSeat.of(context)) {
      ColumnSeat(:final controller) when identical(controller, shell) =>
        content,
      RouteSeat(:final route) when shell.isHome(route) => content,
      null when shell.isInFront => content,
      _ => window,
    };
  }
}

/// A message raised in the navigator's overlay rather than in a `Scaffold`:
/// the one way a confirmation shows above a modal sheet, and the one way a
/// bar keeps clearing the keyboard on a page that lays itself out around it.
///
/// `ScaffoldMessenger` hands a `SnackBar` to the page's `Scaffold`, and a
/// modal bottom sheet is a route above that page, so a bar raised while a
/// sheet is up is drawn under the sheet ("Template saved" after the editor's
/// Save as template, the Tier 2 device pass). An overlay entry inserted now
/// sits above every route of the moment. The shortcut editor's form errors
/// take the same road, over its docked toolbar.
///
/// The second reason is the keyboard. A `SnackBar` is laid out once, with a
/// fixed `margin`; a page whose `Scaffold` does not resize for the IME (the
/// note editor and the calendar page pad their own bodies) gets no lift from
/// the Scaffold, and a lift baked into the margin at show time stays where it
/// was when the keyboard goes down — a bar stranded mid-screen, which the
/// owner saw after "1 long line was formatted". This body reads the insets in
/// `build`, so it rides the keyboard up and down for as long as it shows.
///
/// The third is the Mac, where every message comes this way: read in `build`
/// too, its [SnackbarArea] is followed as the sidebar folds and the window is
/// resized.
///
/// The entry's widget owns the timer that takes it down, so a message still
/// up when the tree goes away leaves no timer behind — a widget test that
/// ends on a fresh confirmation would otherwise fail on it — and a message
/// raised over an earlier one cannot be cut short by the earlier one's timer.
///
/// Its look is `ThemeData.snackBarTheme`, the one the Scaffold's bars inherit,
/// so a message reads the same whichever road it took.
class OverlaySnackbar {
  static _ShownMessage? _current;

  /// The default distance from the cleared bottom edge for a message raised
  /// over a sheet: above a short sheet's header row.
  static const double sheetBottomOffset = 80;

  static void show(
    BuildContext context,
    String message, {
    Duration duration = const Duration(seconds: 4),
    double bottomOffset = sheetBottomOffset,
  }) {
    showContent(
      context,
      content: Text(message),
      duration: duration,
      bottomOffset: bottomOffset,
    );
  }

  /// Raises [content] the way [show] raises a message: [bottomOffset] above
  /// whichever of the keyboard and the system bars is taller at the moment of
  /// every build, with the close button unless [showCloseIcon] is false.
  /// [area] is [context]'s own unless given.
  static void showContent(
    BuildContext context, {
    required Widget content,
    required Duration duration,
    double bottomOffset = sheetBottomOffset,
    bool showCloseIcon = true,
    double verticalPadding = SnackbarMetrics.barVerticalPadding,
    SnackbarArea? area,
  }) {
    // A page that has left speaks through the navigator's context, which lies
    // above the overlay. On the Mac there is no Scaffold road to take it, and
    // on the phone none either while a page like the calendar is in front.
    final overlay = Overlay.maybeOf(context) ?? Navigator.of(context).overlay!;
    showContentIn(
      overlay,
      content: content,
      duration: duration,
      bottomOffset: bottomOffset,
      showCloseIcon: showCloseIcon,
      verticalPadding: verticalPadding,
      area: area ?? SnackbarArea.of(context),
    );
  }

  /// [showContent] into [overlay], taken from a page's context while the
  /// page stood: a message due after the page has left still has the
  /// navigator's overlay, over whatever page stands there then. [area] is
  /// that page's, taken with it.
  static void showContentIn(
    OverlayState overlay, {
    required Widget content,
    required Duration duration,
    required SnackbarArea area,
    double bottomOffset = sheetBottomOffset,
    bool showCloseIcon = true,
    double verticalPadding = SnackbarMetrics.barVerticalPadding,
  }) {
    hide();

    late final _ShownMessage shown;
    shown = _ShownMessage(
      OverlayEntry(
        builder: (context) => OverlaySnackbarBody(
          content: content,
          duration: duration,
          bottomOffset: bottomOffset,
          showCloseIcon: showCloseIcon,
          verticalPadding: verticalPadding,
          area: area,
          onDismiss: () => _remove(shown),
        ),
      ),
    );
    _current = shown;
    overlay.insert(shown.entry);
  }

  static void hide() {
    final shown = _current;
    if (shown == null) return;
    _remove(shown);
  }

  /// Takes a message down once, whichever of its timer, its close button and
  /// [hide] asks first: an entry removed twice is a framework assertion.
  static void _remove(_ShownMessage shown) {
    if (shown.removed) return;
    shown.removed = true;
    if (identical(_current, shown)) _current = null;
    shown.entry.remove();
    shown.entry.dispose();
  }
}

class _ShownMessage {
  final OverlayEntry entry;
  bool removed = false;

  _ShownMessage(this.entry);
}

/// The bar [OverlaySnackbar] draws. Public so a test can find the bar a
/// non-resizing page raised by type, as it finds a `SnackBar` elsewhere.
class OverlaySnackbarBody extends StatefulWidget {
  final Widget content;
  final Duration duration;
  final double bottomOffset;
  final bool showCloseIcon;
  final VoidCallback onDismiss;

  /// Above and below the row; [SnackbarMetrics.barVerticalPadding] unless
  /// the content carries its own target.
  final double verticalPadding;

  /// What the bar is centred in; it follows the sidebar only in
  /// [SnackbarArea.content].
  final SnackbarArea area;

  const OverlaySnackbarBody({
    super.key,
    required this.content,
    required this.duration,
    required this.bottomOffset,
    required this.onDismiss,
    this.showCloseIcon = true,
    this.verticalPadding = SnackbarMetrics.barVerticalPadding,
    this.area = SnackbarArea.window,
  });

  @override
  State<OverlaySnackbarBody> createState() => _OverlaySnackbarBodyState();
}

class _OverlaySnackbarBodyState extends State<OverlaySnackbarBody> {
  Timer? _timer;

  /// Where the pages start, on the Mac.
  ValueListenable<double>? _contentStart;

  /// Where the Mac's popover stands that is open while the message shows, or
  /// was last: closing, it leaves the message where that is.
  Rect? _popover;

  /// The window [_popover] was placed in.
  Size? _window;

  @override
  void initState() {
    super.initState();
    _timer = Timer(widget.duration, widget.onDismiss);
    _contentStart = AppNavigator.shell?.contentStart?..addListener(_onMoved);
    if (FormPopoverRoute.isAnyOpen) _popover = FormPopoverRoute.place.value;
    FormPopoverRoute.place.addListener(_onPopover);
  }

  /// A popover that has closed is placed no more: in a window of another size
  /// what it left would put the message anywhere, past the edge included.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final window = MediaQuery.sizeOf(context);
    if (window != _window && !FormPopoverRoute.isAnyOpen) _popover = null;
    _window = window;
  }

  @override
  void dispose() {
    _contentStart?.removeListener(_onMoved);
    FormPopoverRoute.place.removeListener(_onPopover);
    _timer?.cancel();
    super.dispose();
  }

  void _onMoved() => setState(() {});

  void _onPopover() {
    final place = FormPopoverRoute.place.value;
    if (place != null) setState(() => _popover = place);
  }

  /// How far from the window's two edges the room starts that the bar is
  /// centred in: that of its area, and beside a popover that reaches down to
  /// the bar the wider part of the pages. Over the popover the bar would hide
  /// what has just changed there, the way back from it included.
  ({double start, double end}) _room(BuildContext context) {
    const edge = 16.0;
    final popover = _popover;
    final start =
        edge +
        (widget.area == SnackbarArea.content || popover != null
            ? _contentStart?.value ?? 0
            : 0);
    if (popover == null) return (start: start, end: edge);
    final window = MediaQuery.sizeOf(context);
    final height = MediaQuery.textScalerOf(
      context,
    ).scale(ShellMetrics.snackbarRoom);
    if (popover.bottom <= window.height - widget.bottomOffset - height) {
      return (start: start, end: edge);
    }
    final before = popover.left - ShellMetrics.popoverGap;
    final after = popover.right + ShellMetrics.popoverGap;
    return before - start > window.width - edge - after
        ? (start: start, end: window.width - before)
        : (start: after, end: edge);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final barTheme = theme.snackBarTheme;
    final shape = barTheme.shape;
    final borderRadius =
        shape is RoundedRectangleBorder && shape.borderRadius is BorderRadius
        ? shape.borderRadius as BorderRadius
        : BorderRadius.circular(FormMetrics.menuRadius);
    final side = shape is RoundedRectangleBorder
        ? shape.side
        : BorderSide(color: colorScheme.outlineVariant);
    final textStyle =
        barTheme.contentTextStyle ??
        TextStyle(
          color: colorScheme.onSurface,
          fontSize: AppTheme.menuLabelSize,
        );
    final isMac = MacLayout.active;
    final double closeBox = isMac ? ShellMetrics.toolbarButtonSize : 36;
    final double closeReach = isMac && widget.showCloseIcon
        ? ShellMetrics.snackbarCloseReach
        : 0;
    // The overlay sits in a full-bleed route that applies no system inset,
    // so the bar clears the taller of the keyboard and the navigation bar
    // itself — the clearance rule every overlay of this app follows. Read
    // here, in build, the insets re-anchor the bar on every keyboard move.
    final insets = MediaQuery.viewInsetsOf(context).bottom;
    final padding = MediaQuery.viewPaddingOf(context).bottom;
    final room = _room(context);
    return PositionedDirectional(
      bottom: math.max(insets, padding) + widget.bottomOffset,
      start: room.start,
      end: room.end,
      // A live region, as a `SnackBar` is: a screen reader announces the
      // message when it appears instead of needing to find it.
      child: _atItsWidth(
        Semantics(
          container: true,
          liveRegion: true,
          // Only the text and the close button take a tap; the rest of the
          // box lets it through to what lies under. The box sits over whatever
          // is near the bottom of the screen — a short sheet's header ✕ lay
          // under its top edge on the device pass, dead for as long as it
          // showed. Hence a transparency over a [PhysicalModel]: a coloured
          // [Material] absorbs every hit inside its box.
          //
          // The hairline is the transparency's shape: it paints on a foreground
          // layer that takes no hit, where a `DecoratedBox` would hit-test its
          // whole box and absorb the strip again.
          child: Material(
            type: MaterialType.transparency,
            shape: RoundedRectangleBorder(
              borderRadius: borderRadius,
              side: side,
            ),
            child: PhysicalModel(
              elevation: barTheme.elevation ?? AppTheme.menuElevation,
              borderRadius: borderRadius,
              color: barTheme.backgroundColor ?? colorScheme.menuSurface,
              child: Padding(
                padding: EdgeInsets.only(
                  left: 16,
                  top: widget.verticalPadding - closeReach,
                  bottom: widget.verticalPadding - closeReach,
                  right: widget.showCloseIcon ? 8 : 16,
                ),
                child: Row(
                  children: [
                    // A replace, as `SnackBar` does with its content: a merge
                    // into the Material's bodyMedium drew a taller line.
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(vertical: closeReach),
                        child: DefaultTextStyle(
                          style: textStyle,
                          child: widget.content,
                        ),
                      ),
                    ),
                    if (widget.showCloseIcon)
                      // Its own ink layer, painted above the model's colour.
                      Material(
                        type: MaterialType.transparency,
                        child: IconButton(
                          icon: Icon(
                            Icons.close,
                            color:
                                barTheme.closeIconColor ??
                                colorScheme.onSurfaceVariant,
                            size: isMac ? ShellMetrics.snackbarCloseGlyph : 20,
                          ),
                          // The app always provides its localizations; a bare
                          // MaterialApp (a host in a widget test) falls back to
                          // Material's own close tooltip instead of throwing.
                          tooltip:
                              AppLocalizations.of(context)?.close ??
                              MaterialLocalizations.of(
                                context,
                              ).closeButtonTooltip,
                          onPressed: widget.onDismiss,
                          padding: EdgeInsets.zero,
                          constraints: BoxConstraints(
                            minWidth: closeBox,
                            minHeight: closeBox,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// On the Mac [bar] is centred in its area, and as wide as that leaves it up
  /// to [ShellMetrics.snackbarMaxWidth].
  Widget _atItsWidth(Widget bar) => MacLayout.active
      ? Align(
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: ShellMetrics.snackbarMaxWidth,
            ),
            child: bar,
          ),
        )
      : bar;
}
