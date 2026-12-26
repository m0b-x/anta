import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../services/app_navigator.dart';
import '../services/shell_controller.dart';
import 'toolbar_ends.dart';

/// What a bar in a column of the Mac's shell draws before its title: the way
/// back where its page lies on another, else nothing. Never a menu button,
/// for the sidebar is the drawer there.
///
/// `AppBar` gives a leading the width it is told and no other, so [width]
/// goes with [control], measured.
class SeatedLeading {
  const SeatedLeading._(this.control, this.width);

  final Widget? control;
  final double? width;

  /// The gap before the bar's title and where the title stands, null for the
  /// bar's own: a title follows the way back, where macOS would centre it.
  double? get titleSpacing =>
      control == null ? null : ShellMetrics.backTitleGap;
  bool? get centerTitle => control == null ? null : false;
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
  final Widget Function(BuildContext context, SeatedLeading? leading) builder;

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
  Widget build(BuildContext context) =>
      widget.builder(context, _leading(context));

  SeatedLeading? _leading(BuildContext context) {
    final seat = _seat;
    if (seat == null) return null;
    final below = _below;
    if (below == null) return const SeatedLeading._(null, null);
    final title = switch (below.title.value) {
      '' => null,
      final title => title,
    };
    final labelWidth = ShellBackButton.labelWidthOf(context, title);
    return SeatedLeading._(
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: Padding(
          padding: const EdgeInsetsDirectional.only(
            start: ShellMetrics.backInset,
          ),
          child: ShellBackButton(
            column: seat.column,
            title: title,
            labelWidth: labelWidth,
          ),
        ),
      ),
      ShellMetrics.backInset + ShellBackButton.widthWith(labelWidth),
    );
  }
}

/// The way back from a page stacked in a column: a chevron, and the title of
/// the page beneath where its bar has one to say and this one the room.
///
/// The title yields to the bar's own, so it may be cut or not drawn at all;
/// the tooltip and the semantics value say it whole (D39 of
/// `docs/macos-seam.md`).
class ShellBackButton extends StatelessWidget {
  const ShellBackButton({
    super.key,
    required this.column,
    this.title,
    required this.labelWidth,
  });

  final ShellColumn column;

  /// The title of the page beneath, null where its bar has none to say.
  final String? title;

  /// The room [title] is drawn in ([labelWidthOf]); 0 leaves the chevron
  /// alone.
  final double labelWidth;

  /// How wide [title] is drawn in the bar [context] is around: as wide as it
  /// is, up to what the bar can spare, and 0 where that is too little to read.
  static double labelWidthOf(BuildContext context, String? title) {
    if (title == null) return 0;
    final scaler = MediaQuery.textScalerOf(context);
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
    return math.min(whole, most);
  }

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
        identifier: switch (column) {
          ShellColumn.list => SemanticsIds.shellListBack,
          ShellColumn.detail => SemanticsIds.shellDetailBack,
        },
        button: true,
        label: back,
        value: title,
        child: Tooltip(
          message: title ?? back,
          excludeFromSemantics: true,
          child: InkWell(
            borderRadius: radius,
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
                            style: _labelStyle(context).copyWith(color: color),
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
    );
  }
}
