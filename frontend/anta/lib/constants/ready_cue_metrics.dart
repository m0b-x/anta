import 'package:material_ui/material_ui.dart';

/// The numbers of `ReadyCue`, the one-time pulse on a button that has just
/// become the way to finish.
abstract final class ReadyCueMetrics {
  /// One beat: long enough to be seen at the edge of the eye, short enough
  /// to be over before a finger gets there.
  static const Duration duration = Duration(milliseconds: 500);
  static const Curve curve = Curves.easeOut;

  /// The wait before the beat: the button's own change from disabled to
  /// enabled — its label fading in from the disabled colour — is over by
  /// then, so the pulse plays on the button as it now is.
  static const Duration delay = Duration(milliseconds: 200);

  /// The child's scale at the middle of the beat; it starts and ends at 1.
  static const double peakScale = 1.08;

  /// The halo's alpha as it starts, held while it spreads through
  /// [haloHoldFraction] of [haloSpread] and fading to nothing by the end — a
  /// halo that fades from the start never visibly grows.
  static const double haloAlpha = 0.36;
  static const double haloHoldFraction = 0.4;

  /// How far past the button's visible shape the halo has grown by the end
  /// of the beat.
  static const double haloSpread = 6;

  /// A button's layout box is the tap target, [tapTargetHeight] high, and
  /// its visible shape [buttonHeight] within it: the halo starts from the
  /// shape, [haloInsetY] inside the box above and below, so it stands as far
  /// off the button on every side.
  static const double tapTargetHeight = kMinInteractiveDimension;
  static const double buttonHeight = 40;
  static const double haloInsetY = (tapTargetHeight - buttonHeight) / 2;
}
