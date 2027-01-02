import 'package:material_ui/material_ui.dart';

import '../constants/editor_settings_metrics.dart';
import '../constants/form_metrics.dart';
import '../constants/row_metrics.dart';
import '../core/mac_layout.dart';

/// Gives the Editor's pages in Settings the Mac's sizes where they take them
/// from the theme: text, fields, tiles, glyphs. What the pages write down
/// themselves is `EditorSettingsMetrics`'. The phone gets [child] alone.
class EditorSettingsScale extends StatefulWidget {
  const EditorSettingsScale({super.key, required this.child});

  final Widget child;

  @override
  State<EditorSettingsScale> createState() => _EditorSettingsScaleState();
}

class _EditorSettingsScaleState extends State<EditorSettingsScale> {
  /// Made once for each theme it is given: a build of the page is no reason
  /// for a new one, which every widget beneath would rebuild for.
  ThemeData? _scaled;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MacLayout.active) _scaled = _scale(Theme.of(context));
  }

  static ThemeData _scale(ThemeData theme) {
    final text = theme.textTheme;
    TextStyle? row(TextStyle? style) => style?.copyWith(
      fontSize: RowMetrics.titleFontSize,
      height: FormMetrics.labelLineHeight / FormMetrics.labelSize,
    );
    final caption = text.bodySmall?.copyWith(
      fontSize: RowMetrics.secondLineFontSize,
      height: FormMetrics.captionLineHeight / FormMetrics.captionSize,
    );
    return theme.copyWith(
      textTheme: text.copyWith(
        bodyLarge: row(text.bodyLarge),
        bodyMedium: row(text.bodyMedium),
        bodySmall: caption,
        titleMedium: row(text.titleMedium),
        titleSmall: row(text.titleSmall),
        labelLarge: row(text.labelLarge),
      ),
      iconTheme: theme.iconTheme.copyWith(size: RowMetrics.glyphSize),
      listTileTheme: ListTileThemeData(
        minTileHeight: FormMetrics.rowMinHeight,
        minVerticalPadding: FormMetrics.settingsRowVerticalPadding,
        minLeadingWidth: FormMetrics.settingsLeadingWidth,
        horizontalTitleGap: FormMetrics.settingsTitleGap,
        visualDensity: VisualDensity.standard,
        subtitleTextStyle: caption?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
      inputDecorationTheme: InputDecorationThemeData(
        isDense: true,
        floatingLabelStyle: TextStyle(
          fontSize: EditorSettingsMetrics.floatingLabelStyleSize,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => switch (_scaled) {
    final scaled? => Theme(data: scaled, child: widget.child),
    null => widget.child,
  };
}
