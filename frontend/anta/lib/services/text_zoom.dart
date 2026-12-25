import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../constants/settings_keys.dart';

/// How large the Mac app draws its text, over the platform's own scale: View ▸
/// Zoom In, Zoom Out and Actual Size. This machine's, whichever database is
/// open, so it is kept in the preferences.
///
/// Outside GetIt, like `MacWindow`: `MaterialApp.builder` reads it above
/// everything that is drawn.
class TextZoom extends ValueNotifier<double> {
  TextZoom() : super(actualSize);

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

  bool get canZoomIn => value < steps.last;
  bool get canZoomOut => value > steps.first;

  /// Takes up what an earlier launch kept. A value that is no step, another
  /// build's, is left aside. Never throws: the launch waits for it.
  Future<void> restore() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final kept = preferences.getDouble(SettingsKeys.macTextZoom);
      if (steps.contains(kept)) value = kept!;
    } catch (e, st) {
      debugPrint('[TextZoom] not restored: $e\n$st');
    }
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
      final preferences = await SharedPreferences.getInstance();
      await preferences.setDouble(SettingsKeys.macTextZoom, step);
    } catch (e, st) {
      debugPrint('[TextZoom] $step not kept: $e\n$st');
    }
  }
}
