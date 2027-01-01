import 'package:material_ui/material_ui.dart';

import '../constants/row_metrics.dart';
import '../constants/shell_metrics.dart';

/// What a column of the Mac's shell shows in place of a page's content where
/// there is none: one form for an empty list and for a detail with nothing
/// open, since the two can stand side by side.
class ColumnEmptyState extends StatelessWidget {
  const ColumnEmptyState({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(ShellMetrics.emptyPadding),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: ShellMetrics.emptyGlyphSize,
              color: colorScheme.outline,
            ),
            const SizedBox(height: ShellMetrics.emptyGap),
            Text(
              text,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: RowMetrics.titleFontSize,
                fontWeight: FontWeight.w400,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
