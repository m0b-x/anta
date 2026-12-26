import 'package:flutter/widgets.dart';

import '../core/mac_layout.dart';
import '../services/text_zoom.dart';

/// Draws [child] at the text size of View ▸ Zoom In and Zoom Out; off the
/// Mac's layout it is its [child].
///
/// Outside `QaTextScale`, whose override replaces the scale it finds: a QA run
/// that sets one gets that very scale, whatever the zoom.
class AppTextZoom extends StatelessWidget {
  const AppTextZoom({super.key, this.zoom, required this.child});

  /// Null for the app's own, [TextZoom.instance].
  final TextZoom? zoom;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!MacLayout.active) return child;
    return ValueListenableBuilder<double>(
      valueListenable: zoom ?? TextZoom.instance,
      builder: (context, factor, child) {
        final media = MediaQuery.of(context);
        return MediaQuery(
          data: factor == TextZoom.actualSize
              ? media
              : media.copyWith(
                  textScaler: TextScaler.linear(
                    media.textScaler.scale(1) * factor,
                  ),
                ),
          child: child!,
        );
      },
      child: child,
    );
  }
}
