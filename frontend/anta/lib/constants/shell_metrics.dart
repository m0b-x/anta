import 'package:material_ui/material_ui.dart';

/// Geometry of the Mac's shell: the sidebar, the columns beside it, the
/// toolbars over them and the panels that stand in for sheets.
///
/// Plain constants, unlike the metrics the primitives share with the phone:
/// nothing here is drawn outside the Mac layout.
abstract final class ShellMetrics {
  /// The sidebar floats: its card is [sidebarWidth] wide, inset by
  /// [sidebarInset] in a zone of [sidebarZoneWidth].
  static const double sidebarWidth = 224;
  static const double sidebarZoneWidth = 240;
  static const double sidebarInset = 8;
  static const double sidebarRadius = 10;
  static const EdgeInsets sidebarPadding = EdgeInsets.fromLTRB(8, 10, 8, 8);

  static const double sidebarRowHeight = 28;
  static const double sidebarRowPadding = 8;
  static const double sidebarRowRadius = 6;
  static const double sidebarRowGap = 8;
  static const double sidebarGlyphSize = 16;
  static const double sidebarChevronSize = 12;

  /// Added per level of the folder tree.
  static const double sidebarIndent = 20;
  static const double sidebarLabelSize = 13;
  static const double sidebarCountSize = 11;

  static const double sidebarSectionLabelSize = 11;
  static const FontWeight sidebarSectionLabelWeight = FontWeight.w600;
  static const EdgeInsets sidebarSectionLabelPadding = EdgeInsets.fromLTRB(
    8,
    12,
    8,
    4,
  );

  static const double listWidth = 300;
  static const double dayColumnWidth = 320;
  static const double columnHairline = 1;

  /// The window width under which the shell shows one column fewer.
  static const double foldWidth = 1000;
  static const double windowMinWidth = 700;
  static const double windowMinHeight = 480;

  /// The widest a page of rows grows in a wide detail column.
  static const double contentMaxWidth = 640;

  /// The list column's rows are flat, with no card around them: the
  /// selection's fill is [listInset] from the column's edge and the row's
  /// content [listRowInset] inside that.
  static const double listInset = 8;
  static const double listRowInset = 10;
  static const double listRowRadius = 8;

  /// Also what `AppTheme` holds every icon button of the Mac to.
  static const double toolbarButtonSize = 28;
  static const double toolbarButtonRadius = 6;
  static const EdgeInsetsDirectional toolbarListPadding =
      EdgeInsetsDirectional.only(start: 18, end: 8);
  static const EdgeInsetsDirectional toolbarDetailPadding =
      EdgeInsetsDirectional.only(start: 22, end: 12);
  static const double toolbarListGap = 2;
  static const double toolbarDetailGap = 4;
  static const double toolbarSubtitleSize = 11;

  static const double searchFieldWidth = 200;
  static const double searchFieldHeight = 28;
  static const double searchFieldGlyph = 14;

  /// A panel is at most the window's height less [panelWindowMargin].
  static const double panelWidth = 480;
  static const double panelRadius = 16;
  static const double panelTop = 56;
  static const double panelWindowMargin = 80;

  /// The dim behind a panel, as strong as the one behind the phone's sheets.
  static const double panelScrimOpacity = 0.32;
  static const Duration panelFade = Duration(milliseconds: 150);

  /// The widest a dialog grows, whatever it asks: a chooser's list and a
  /// message's lines are read at one width. [dialogMinWidth] is Material's
  /// own floor, restated because a theme's constraints replace it whole.
  static const double dialogMaxWidth = 400;
  static const double dialogMinWidth = 280;

  /// The widest a message grows, a panel's width.
  static const double snackbarMaxWidth = panelWidth;

  /// What a context menu that has to pass the pointer's height keeps beside
  /// it: with its edge on the pointer, or a pixel off it, a second click that
  /// drifts picks the row at that height.
  static const double menuPointerGap = 4;

  static const double settingsPanelWidth = 760;
  static const double settingsPanelHeight = 560;
  static const double settingsColumnWidth = 220;

  static const double popoverWidth = 320;
  static const double popoverRadius = 14;
  static const double popoverHeaderHeight = 40;
}
