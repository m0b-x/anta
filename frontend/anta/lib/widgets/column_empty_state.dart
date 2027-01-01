import 'package:material_ui/material_ui.dart';

import '../constants/row_metrics.dart';
import '../constants/shell_metrics.dart';

/// What a column of the Mac's shell shows in place of a page's content where
/// there is none: one form for an empty list, for a detail with nothing open
/// and for a day without events, since they can stand side by side.
class ColumnEmptyState extends StatelessWidget {
  const ColumnEmptyState({
    super.key,
    required this.icon,
    required this.text,
    this.hint,
    this.action,
  });

  final IconData icon;
  final String text;

  /// What there is to do about it, in a line under [text].
  final String? hint;

  /// A way out of it, a `TextButton` under the words: Retry where a list could
  /// not be read.
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    TextStyle style(double size) => TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w400,
      color: colorScheme.onSurfaceVariant,
    );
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
              style: style(RowMetrics.titleFontSize),
            ),
            if (hint case final hint?) ...[
              const SizedBox(height: ShellMetrics.emptyHintGap),
              Text(
                hint,
                textAlign: TextAlign.center,
                style: style(RowMetrics.secondLineFontSize),
              ),
            ],
            if (action case final action?) ...[
              const SizedBox(height: ShellMetrics.emptyGap),
              action,
            ],
          ],
        ),
      ),
    );
  }
}
