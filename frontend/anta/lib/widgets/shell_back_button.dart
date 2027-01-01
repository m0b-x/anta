import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../services/app_navigator.dart';
import '../services/shell_controller.dart';
import 'focus_ring.dart';
import 'toolbar_ends.dart';

/// What a bar in a column of the Mac's shell puts on its toolbar line: before
/// its title the way back where its page lies on another, else nothing — never
/// a menu button, for the sidebar is the drawer there — and the title and the
/// actions at the column's own distances. The theme of a [ToolbarEndsInset]
/// does the rest.
///
/// The way back goes in the title's slot, with a title spacing of 0, and not
/// in the leading's: an `AppBar` asks a leading's width before it lays the
/// actions out, and tells its title what they left. So the label is measured
/// against that room in the layout that draws it.
class SeatedToolbar {
  const SeatedToolbar._(this._column, this._back);

  final ShellColumn _column;

  /// The way back's title, null within where the bar beneath has none to say;
  /// null itself on a column's first page.
  final ({String? title})? _back;

  /// What the way back says, for a bar that draws one by itself.
  ({String? title})? get back => _back;

  /// Where the title of a column's first page starts, beyond the reserved end
  /// the toolbar is inset by.
  double titleStart(BuildContext context) => ToolbarEnds.beyond(
    _column.toolbarPadding.start,
    ToolbarEnds.of(context).leading,
  );

  /// [title] for the bar's title slot, after the way back where the bar
  /// [impliesBack] and has no leading of its own; the slot of one has room of
  /// its own at both sides. Without [labelsBack] the way back is its chevron
  /// alone, whatever the room.
  Widget title(
    Widget? title, {
    required List<Widget>? actions,
    bool impliesBack = true,
    bool labelsBack = true,
    bool hasOwnLeading = false,
  }) => _SeatedTitle(
    toolbar: this,
    back: impliesBack && !hasOwnLeading ? _back : null,
    labelsBack: labelsBack,
    hasOwnLeading: hasOwnLeading,
    hasActions: actions != null && actions.isNotEmpty,
    child: title ?? const SizedBox.shrink(),
  );

  /// [actions] at the column's gap from one another.
  List<Widget>? actions(List<Widget>? actions) =>
      actions == null || actions.isEmpty
      ? actions
      : [
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: _column.toolbarGap,
            children: actions,
          ),
        ];
}

/// The title slot of a [SeatedToolbar]: the way back, where there is one, and
/// the bar's title.
class _SeatedTitle extends StatelessWidget {
  const _SeatedTitle({
    required this.toolbar,
    required this.back,
    required this.labelsBack,
    required this.hasOwnLeading,
    required this.hasActions,
    required this.child,
  });

  final SeatedToolbar toolbar;
  final ({String? title})? back;
  final bool labelsBack;
  final bool hasOwnLeading;
  final bool hasActions;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ends = ToolbarEnds.of(context);
    final column = toolbar._column;
    final back = this.back;
    return Padding(
      padding: EdgeInsetsDirectional.only(
        start: hasOwnLeading
            ? 0
            : back == null
            ? toolbar.titleStart(context)
            : ToolbarEnds.beyond(ShellMetrics.backInset, ends.leading),
        end: hasActions
            ? column.toolbarGap
            : ToolbarEnds.beyond(column.toolbarPadding.end, ends.trailing),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            if (back != null) ...[
              ShellBackButton(
                column: column,
                title: back.title,
                labelWidth: labelsBack
                    ? ShellBackButton.labelWidthOf(
                        context,
                        back.title,
                        room: constraints.maxWidth,
                      )
                    : 0,
              ),
              const SizedBox(width: ShellMetrics.backTitleGap),
            ],
            Flexible(child: child),
          ],
        ),
      ),
    );
  }
}

/// Builds a page's bar, telling it whether it is in a column of the Mac's
/// shell, and names the page to the one stacked over it.
class SeatedBar extends StatefulWidget {
  const SeatedBar({super.key, this.title, required this.builder});

  /// The page's name, said to its `ColumnEntry`; null says nothing, so a bar
  /// that takes another's place for a while — a search, a selection — leaves
  /// the page the name it had.
  final String? title;

  /// Handed null outside the columns, where the bar is the phone's.
  final Widget Function(BuildContext context, SeatedToolbar? seated) builder;

  @override
  State<SeatedBar> createState() => _SeatedBarState();
}

class _SeatedBarState extends State<SeatedBar> {
  /// A page never changes its seat, so it is looked for once.
  late final ColumnSeat? _seat = ShellSeat.of(context)?.seat;
  ColumnEntry? _below;

  @override
  void initState() {
    super.initState();
    final seat = _seat;
    if (seat == null) return;
    seat.moves.addListener(_look);
    _follow(seat.below);
    _announce();
  }

  @override
  void didUpdateWidget(SeatedBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.title != oldWidget.title) _announce();
  }

  @override
  void dispose() {
    _seat?.moves.removeListener(_look);
    _follow(null);
    super.dispose();
  }

  void _look() {
    final below = _seat?.below;
    if (identical(below, _below)) return;
    setState(() => _follow(below));
  }

  void _follow(ColumnEntry? below) {
    _below?.title.removeListener(_renamed);
    _below = below;
    below?.title.addListener(_renamed);
  }

  void _renamed() => setState(() {});

  void _announce() {
    final entry = _seat?.entry;
    if (entry == null || widget.title == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) entry.title.value = widget.title ?? entry.title.value;
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _toolbar);

  SeatedToolbar? get _toolbar {
    final seat = _seat;
    if (seat == null) return null;
    final below = _below;
    return SeatedToolbar._(
      seat.column,
      below == null
          ? null
          : (
              title: switch (below.title.value) {
                '' => null,
                final title => title,
              },
            ),
    );
  }
}

/// The way back from a page stacked in a column: a chevron, and the title of
/// the page beneath where its bar has one to say and this one the room.
///
/// The title yields to the bar's own, so it may be cut or not drawn at all;
/// the tooltip and the semantics value say it whole (D39 of
/// `docs/macos-seam.md`, and [ShellMetrics.backTitleMinWidth] since).
class ShellBackButton extends StatelessWidget {
  const ShellBackButton({
    super.key,
    required this.column,
    this.identifier,
    this.title,
    required this.labelWidth,
  });

  final ShellColumn column;

  /// The `SemanticsIds` entry; null takes the shell's for [column].
  final String? identifier;

  /// The title of the page beneath, null where its bar has none to say.
  final String? title;

  /// The room [title] is drawn in ([labelWidthOf]); 0 leaves the chevron
  /// alone.
  final double labelWidth;

  /// How wide [title] is drawn in the bar [context] is in: as wide as it is,
  /// up to what the bar can spare. 0 where that is too little to read, or
  /// where the bar's own title would keep less than
  /// [ShellMetrics.backTitleMinWidth] of [room], which is what the reserved
  /// ends and the actions leave the two of them.
  static double labelWidthOf(
    BuildContext context,
    String? title, {
    required double room,
  }) {
    if (title == null) return 0;
    final scaler = _labelScaler(context);
    final ends = ToolbarEnds.of(context);
    final bar = MediaQuery.sizeOf(context).width - ends.leading - ends.trailing;
    final most = math
        .min(
          ShellMetrics.backLabelMaxWidth *
              scaler.scale(ShellMetrics.backLabelSize) /
              ShellMetrics.backLabelSize,
          bar * ShellMetrics.backLabelBarShare,
        )
        .floorToDouble();
    if (most < ShellMetrics.backLabelMinWidth) return 0;
    final painter = TextPainter(
      text: TextSpan(text: title, style: _labelStyle(context)),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: scaler,
    )..layout();
    final whole = painter.width.ceilToDouble();
    painter.dispose();
    final label = math.min(whole, most);
    final left = room - widthWith(label) - ShellMetrics.backTitleGap;
    return left < ShellMetrics.backTitleMinWidth ? 0 : label;
  }

  /// The bar's title's scale: a label above it would be the larger of the two.
  static TextScaler _labelScaler(BuildContext context) =>
      MediaQuery.textScalerOf(
        context,
      ).clamp(maxScaleFactor: AppBarMetrics.titleMaxTextScale);

  /// How wide the control is with a label of [labelWidth].
  static double widthWith(double labelWidth) =>
      ShellMetrics.backPadding.horizontal +
      ShellMetrics.backGlyphSize +
      (labelWidth == 0 ? 0 : ShellMetrics.backGap + labelWidth);

  /// Whole, so that the text is drawn as it was measured whatever style is
  /// around it.
  static TextStyle _labelStyle(BuildContext context) =>
      Theme.of(context).textTheme.bodyMedium!.copyWith(
        inherit: false,
        fontSize: ShellMetrics.backLabelSize,
        fontWeight: MediaQuery.boldTextOf(context)
            ? FontWeight.bold
            : FontWeight.w400,
      );

  @override
  Widget build(BuildContext context) {
    final back = AppLocalizations.of(context)!.back;
    final color = IconTheme.of(context).color;
    final radius = BorderRadius.circular(ShellMetrics.backRadius);
    final title = this.title;
    return MergeSemantics(
      child: Semantics(
        identifier:
            identifier ??
            switch (column) {
              ShellColumn.list => SemanticsIds.shellListBack,
              ShellColumn.detail => SemanticsIds.shellDetailBack,
            },
        button: true,
        label: back,
        value: title,
        child: Tooltip(
          message: title ?? back,
          excludeFromSemantics: true,
          child: FocusRing(
            borderRadius: radius,
            child: InkWell(
              borderRadius: radius,
              // What the buttons beside it are filled with, where an `InkWell`
              // has a fainter fill of its own.
              overlayColor: IconButton.styleFrom(
                foregroundColor: color,
              ).overlayColor,
              onTap: () => AppNavigator.maybePop<void>(context),
              child: ExcludeSemantics(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: ShellMetrics.backHeight,
                  ),
                  child: Padding(
                    padding: ShellMetrics.backPadding,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.chevron_left_rounded,
                          size: ShellMetrics.backGlyphSize,
                          color: color,
                        ),
                        if (title != null && labelWidth > 0) ...[
                          const SizedBox(width: ShellMetrics.backGap),
                          SizedBox(
                            width: labelWidth,
                            child: Text(
                              title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              textScaler: _labelScaler(context),
                              style: _labelStyle(
                                context,
                              ).copyWith(color: color),
                            ),
                          ),
                        ],
                      ],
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
