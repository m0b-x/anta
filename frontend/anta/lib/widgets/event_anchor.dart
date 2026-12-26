import 'package:material_ui/material_ui.dart';

import '../constants/calendar_cell_metrics.dart';
import '../utils/marker_contrast.dart';
import 'focus_ring.dart';
import 'form_sheet_presenter.dart';

/// An event in the Mac's day column, a card, a block or a chip, as what its
/// details open beside.
///
/// While they are open a line in the event's colour runs round it, as round
/// its title in the grid: a tall popover starts far over its card, and ends
/// beside others. The keys' line has the same corners. Neither takes any room.
class EventAnchor extends StatelessWidget {
  const EventAnchor({
    super.key,
    required this.color,
    required this.grounds,
    required this.radius,
    this.outline = 0,
    required this.builder,
  });

  /// The event's colour, as its stripe has it.
  final Color color;

  /// What the line lies between: the ground of what [builder] draws, and the
  /// one that lies on.
  final List<Color> grounds;

  final double radius;

  /// The width of the line [builder] draws there itself, which the open one is
  /// to be told from.
  final double outline;

  /// Draws the event. Its context is what `showFormSheet` takes for an anchor.
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius);
    return FormSheetAnchor(
      builder: (anchor, isOpen) => DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: isOpen
            ? BoxDecoration(
                borderRadius: corners,
                border: Border.all(
                  color: MarkerContrast.atLeastOnAll(color, grounds),
                  width: CalendarCellMetrics.openStroke + outline,
                ),
              )
            : const BoxDecoration(),
        child: FocusRing(borderRadius: corners, child: builder(anchor)),
      ),
    );
  }
}
