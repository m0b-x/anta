import 'package:flutter/foundation.dart';

import '../constants/settings_keys.dart';
import 'settings_service.dart';

/// How large the Mac app draws its text, over the platform's own scale: View ▸
/// Zoom In, Zoom Out and Actual Size.
///
/// Outside GetIt, like `MacWindow`: `MaterialApp.builder` reads it above
/// everything that is drawn.
class TextZoom extends ValueNotifier<double> {
  TextZoom({AsyncValueSetter<double> keep = _keepInSettings})
    : _keep = keep,
      super(actualSize);

  /// What a zoom goes through, and its two ends.
  static const List<double> steps = [
    0.85,
    actualSize,
    1.15,
    1.3,
    1.5,
    1.75,
    2.0,
  ];
  static const double actualSize = SettingsKeys.defaultMacTextZoom;

  /// The app-wide instance.
  static final TextZoom instance = TextZoom();

  final AsyncValueSetter<double> _keep;

  bool get canZoomIn => value < steps.last;
  bool get canZoomOut => value > steps.first;

  /// Takes up what an earlier launch kept. A value that is no step, from
  /// another build or an edited database, is left aside.
  void restore(double kept) {
    if (steps.contains(kept)) value = kept;
  }

  void zoomIn() {
    if (canZoomIn) _pick(steps[steps.indexOf(value) + 1]);
  }

  void zoomOut() {
    if (canZoomOut) _pick(steps[steps.indexOf(value) - 1]);
  }

  void reset() => _pick(actualSize);

  Future<void> _pick(double step) async {
    if (step == value) return;
    value = step;
    try {
      await _keep(step);
    } catch (e, st) {
      debugPrint('[TextZoom] $step not kept: $e\n$st');
    }
  }

  static Future<void> _keepInSettings(double step) async =>
      (await SettingsService.getInstance()).setMacTextZoom(step);
}
