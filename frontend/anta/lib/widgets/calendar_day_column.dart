import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/shell_metrics.dart';

/// The frame of the day column beside the Mac Calendar's grid: its width, its
/// ground, and its line at the start and on top, which alone tells it from
/// the page in dark, where the two grounds are one.
///
/// Hidden, [child] stays mounted, so the agenda keeps its place, and is out of
/// the layout, the semantics and the keys' way. The tree is the same in both
/// states, or it would be built anew.
class CalendarDayColumn extends StatelessWidget {
  const CalendarDayColumn({
    super.key,
    required this.isHidden,
    required this.child,
  });

  final bool isHidden;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final line = BorderSide(
      color: colorScheme.rowDivider,
      width: ShellMetrics.columnHairline,
    );
    return Offstage(
      offstage: isHidden,
      child: TickerMode(
        enabled: !isHidden,
        child: ExcludeFocus(
          excluding: isHidden,
          child: Container(
            width: ShellMetrics.dayColumnWidth,
            decoration: BoxDecoration(
              color: colorScheme.pageGround,
              border: BorderDirectional(start: line, top: line),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}
