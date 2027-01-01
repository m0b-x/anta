import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/shell_metrics.dart';
import 'app_bar_heading.dart';

/// The title of a toolbar on the Mac with a line under it that says what the
/// page holds. The two are one block, which the bar centres; both are cut at
/// the bar's room, and the tooltip has them whole.
///
/// A heading of its own, so its bar sets `excludeHeaderSemantics`: the
/// [subtitle] is read after the page's name and is no part of it.
class ToolbarTitle extends StatelessWidget {
  const ToolbarTitle({
    super.key,
    required this.title,
    required this.subtitle,
    this.identifier,
  });

  final String title;

  /// Empty while it is not known yet: its line is kept, so the title does not
  /// move when it comes.
  final String subtitle;

  /// [AppBarHeading.identifier], on the name alone.
  final String? identifier;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: subtitle.isEmpty ? title : '$title\n$subtitle',
      excludeFromSemantics: true,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppBarHeading(
            identifier: identifier,
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppBarMetrics.titleFontSize,
                fontWeight: AppBarMetrics.titleFontWeight,
                height:
                    ShellMetrics.toolbarTitleLine / AppBarMetrics.titleFontSize,
                leadingDistribution: TextLeadingDistribution.even,
                letterSpacing: 0,
                color: colorScheme.onSurface,
              ),
            ),
          ),
          // A node beside the heading's: merged into the one around both, it
          // would be read before the name.
          Semantics(
            container: true,
            child: Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: ShellMetrics.toolbarSubtitleSize,
                fontWeight: FontWeight.w400,
                height:
                    ShellMetrics.toolbarSubtitleLine /
                    ShellMetrics.toolbarSubtitleSize,
                leadingDistribution: TextLeadingDistribution.even,
                letterSpacing: 0,
                color: colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
