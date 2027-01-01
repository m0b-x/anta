import 'package:material_ui/material_ui.dart';

import '../constants/row_metrics.dart';
import '../core/mac_layout.dart';

/// The text of an event's card, one for the day panel and the agenda. On the
/// Mac it is that of the rows in the window's other lists; null leaves the
/// phone's card the list tile's own.
abstract final class EventCardText {
  static TextStyle? title(ThemeData theme) => MacLayout.active
      ? theme.textTheme.bodyMedium?.copyWith(
          fontSize: RowMetrics.titleFontSize,
          fontWeight: FontWeight.w500,
          color: theme.colorScheme.onSurface,
        )
      : null;

  static TextStyle? secondLine(ThemeData theme) => MacLayout.active
      ? theme.textTheme.bodyMedium?.copyWith(
          fontSize: RowMetrics.secondLineFontSize,
          color: theme.colorScheme.onSurfaceVariant,
        )
      : null;

  /// The event's own description, under the second line.
  static TextStyle? description(ThemeData theme) =>
      secondLine(theme) ??
      theme.textTheme.bodySmall?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      );
}
