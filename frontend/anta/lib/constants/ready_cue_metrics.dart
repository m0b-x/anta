import 'package:material_ui/material_ui.dart';

/// The numbers of `ReadyCue`, the one-time pulse on a button that has just
/// become the way to finish.
abstract final class ReadyCueMetrics {
  /// One beat: long enough to be seen at the edge of the eye, short enough
  /// to be over before a finger gets there.
  static const Duration duration = Duration(milliseconds: 500);
  static const Curve curve = Curves.easeOut;

  /// The child's scale at the middle of the beat; it starts and ends at 1.
  static const double peakScale = 1.08;

  /// The halo's alpha as it starts; it fades to nothing by the end.
  static const double haloAlpha = 0.24;

  /// How far past the child the halo has grown by the end of the beat.
  static const double haloSpread = 6;
}
