import 'package:material_ui/material_ui.dart';

import 'app_bar_metrics.dart';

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

  /// A folder's chevron: the width it takes in the row, the glyph drawn over
  /// the middle of that, and what of the row's start folds and unfolds.
  static const double sidebarChevronSize = 12;
  static const double sidebarChevronGlyph = 16;
  static const double sidebarChevronTarget =
      sidebarRowPadding + sidebarChevronSize + sidebarRowGap;

  /// From a top folder to one in it.
  static const double sidebarIndent = 20;

  /// How deep the sidebar lists folders: a top one, and one directly in it.
  /// Those are sections; one below them lies over the list that opened it (N1
  /// of `docs/macos-notes.md`).
  static const int sidebarFolderLevels = 2;
  static const double sidebarLabelSize = 13;
  static const double sidebarCountSize = 11;

  /// The text zoom from which a count is spoken and no longer drawn: the name
  /// needs its room.
  static const double sidebarCountHiddenFrom = 1.3;

  /// The sidebar over the content, in a window too narrow for it: how long it
  /// slides, each way, and the shadow that tells it from the page beneath.
  static const Duration sidebarSlide = Duration(milliseconds: 150);
  static const double sidebarOverElevation = 8;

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

  /// The month's name and its arrows over the Mac Calendar's grid. Fixed at
  /// every zoom, for the grid's rows are computed from what it leaves.
  static const double calendarHeaderHeight = 44;

  /// The name's own padding brings its text under the page's title, 22 from
  /// the edge ([toolbarDetailPadding]).
  static const EdgeInsetsDirectional calendarHeaderPadding =
      EdgeInsetsDirectional.only(start: 14, end: 12);
  static const double calendarHeaderTitleSize = 22;
  static const FontWeight calendarHeaderTitleWeight = FontWeight.w600;
  static const double calendarHeaderTitleHeight = 36;
  static const double calendarHeaderTitlePadding = 8;
  static const double calendarHeaderTitleGap = 2;

  /// Between the month's name, its net and the arrows.
  static const double calendarHeaderGap = 8;
  static const double calendarTodayPadding = 12;

  /// Either side of the calendar bar's add button, and between its other
  /// parts at the least.
  static const double toolbarActionGap = 8;
  static const double toolbarPartGap = 12;

  static const double toolbarAddGlyph = 16;
  static const double toolbarAddGap = 4;
  static const EdgeInsetsDirectional toolbarAddPadding =
      EdgeInsetsDirectional.only(start: 8, end: 12);
  static const FontWeight toolbarAddLabelWeight = FontWeight.w600;

  /// The focus line of a filled button stands clear of its fill, which no
  /// line inside it can be told from: 2 wide, 2 outside the edge, as a
  /// [BorderSide.strokeAlign].
  static const double toolbarFilledFocusAlign = 3;

  /// A segmented switch as high as a toolbar's button. By its density, 28 of
  /// the stock 40: the widget ignores a minimum size.
  static const VisualDensity toolbarSwitchDensity = VisualDensity(vertical: -3);
  static const double toolbarSwitchLabelSize = 12;
  static const FontWeight toolbarSwitchLabelWeight = FontWeight.w500;
  static const EdgeInsets toolbarSwitchPadding = EdgeInsets.symmetric(
    horizontal: 10,
  );

  /// The day column's switch between its panels.
  static const EdgeInsets dayColumnSwitchInsets = EdgeInsets.fromLTRB(
    16,
    8,
    16,
    0,
  );

  /// The window width under which the shell shows one column fewer.
  static const double foldWidth = 1000;
  static const double windowMinWidth = 700;
  static const double windowMinHeight = 480;

  /// The widest a page of rows grows in a wide detail column.
  static const double contentMaxWidth = 640;

  /// What the groups of such a page keep from its edges.
  static const double pageColumnInset = 18;

  /// The list column's rows are flat, with no card around them: the
  /// selection's fill is [listInset] from the column's edge and the row's
  /// content [listRowInset] inside that.
  static const double listInset = 8;
  static const double listRowInset = 10;
  static const double listRowRadius = 8;

  /// The air above and below shows once larger text has the row grow.
  static const EdgeInsets listSingleLinePadding = EdgeInsets.symmetric(
    horizontal: listRowInset,
    vertical: 4,
  );
  static const EdgeInsets listTwoLinePadding = EdgeInsets.symmetric(
    horizontal: listRowInset,
    vertical: 6,
  );

  /// Where what stands over the rows starts, to be in line with their text.
  static const double listTextInset = listInset + listRowInset;

  /// The scrollbar of rows that stand [listInset] or [sidebarInset] from their
  /// column's edge: at that edge, and narrow enough to leave the line around a
  /// row alone, which Material's own lies over.
  static const double rowsScrollbarWidth = 7;
  static const ScrollbarThemeData rowsScrollbar = ScrollbarThemeData(
    thickness: WidgetStatePropertyAll(rowsScrollbarWidth),
    crossAxisMargin: 0,
  );

  /// From the pointer to what a selection is dragged by: clear of the arrow,
  /// and of the name of the folder it points at. With this air around what is
  /// in it, it is lower than a row.
  static const Offset dragChipOffset = Offset(12, 8);
  static const EdgeInsets dragChipPadding = EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 5,
  );

  /// How many rows a drag by a handle takes, over the corner of the lifted
  /// one's fill, and clear of the first letter of its title.
  static const Offset dragBadgeOffset = Offset(2, -12);
  static const EdgeInsets dragBadgePadding = EdgeInsets.symmetric(
    horizontal: 6,
    vertical: 2,
  );
  static const double dragBadgeTextSize = 11;

  /// How far the pointer goes with the button down before what is picked is
  /// lifted. The framework's own for a mouse is a single point, and a click
  /// that slips by one would drop the selection where it stands.
  static const double dragSlop = 4;

  /// What is picked while it is dragged.
  static const double draggedOpacity = 0.4;

  /// On either side of a row's drag handle: the slot ends this far inside the
  /// fill, in place of [listRowInset].
  static const double listHandleGap = 2;

  /// Also what `AppTheme` holds every icon button of the Mac to.
  static const double toolbarButtonSize = 28;
  static const double toolbarButtonRadius = 6;
  static const EdgeInsetsDirectional toolbarListPadding =
      EdgeInsetsDirectional.only(start: 18, end: 8);
  static const EdgeInsetsDirectional toolbarDetailPadding =
      EdgeInsetsDirectional.only(start: 22, end: 12);
  static const double toolbarListGap = 2;
  static const double toolbarDetailGap = 4;

  /// From this width on a note's toolbar has all its buttons: the detail's
  /// beside the list and the sidebar. In half a screen it is under it.
  static const double toolbarRoomyFrom = 460;
  static const double toolbarSubtitleSize = 11;

  /// How high the lines of a title and of the subtitle under it are.
  static const double toolbarTitleLine = 18;
  static const double toolbarSubtitleLine = 14;

  /// How far a toolbar's text follows the text zoom: where Material stops a
  /// bar's title. A title over a subtitle is 43 high there, in a bar of 52.
  static const double toolbarMaxTextScale = AppBarMetrics.titleMaxTextScale;

  /// Where a count on a toolbar's button stands: clear of the glyph, which
  /// Material's own place for it covers at this size.
  static const Offset toolbarBadgeOffset = Offset(8, -7);

  /// The path of a folder below the sidebar's levels, a line of its own under
  /// the list's toolbar; the least, for it grows with the text.
  static const double pathLineHeight = 28;

  /// Above a list's first row and below its last.
  static const double listTopPadding = 6;
  static const double listBottomPadding = 8;

  /// What a column says that has nothing to show: a glyph over a line of text.
  static const double emptyGlyphSize = 40;
  static const double emptyGap = 12;
  static const double emptyPadding = 32;
  static const double emptyHintGap = 4;

  /// Between the window's own three buttons and the bar of a page over the
  /// whole window.
  static const double windowButtonsGap = 12;

  /// The Show Sidebar button on the toolbar line: what lies between the
  /// window's own three buttons and it, and between it and the bar's content.
  static const double sidebarShowStart = windowButtonsGap;
  static const double sidebarShowEnd = 8;

  /// What the leading column's bar keeps clear of while the sidebar is away,
  /// beyond the window's buttons (`MacWindow.leadingInset`).
  static const double sidebarShowExtent =
      sidebarShowStart + toolbarButtonSize + sidebarShowEnd;

  /// The way back from a page stacked in a column: a chevron and the title of
  /// the page beneath.
  static const double backHeight = 28;
  static const double backRadius = 6;
  static const double backGlyphSize = 18;
  static const double backGap = 4;
  static const double backLabelSize = 13;

  /// The most the title takes, at text scale 1 and growing with it, and of its
  /// bar between the reserved ends; with less room than the least, the chevron
  /// stands alone.
  static const double backLabelMaxWidth = 140;
  static const double backLabelBarShare = 1 / 3;
  static const double backLabelMinWidth = 40;

  static const EdgeInsetsDirectional backPadding = EdgeInsetsDirectional.only(
    start: 4,
    end: 8,
  );

  /// Between the bar's start and the control, and between the control and the
  /// bar's own title.
  static const double backInset = 8;
  static const double backTitleGap = 4;

  /// The least room the bar's own title keeps beside the label of the way
  /// back; with less, the chevron stands alone.
  static const double backTitleMinWidth = 96;

  /// The search field at the end of the detail's toolbar, with
  /// [searchFieldEnd] to the window's edge and [searchFieldGap] to the bar. It
  /// gives way, down to [searchFieldNarrowWidth], where the page beside it
  /// would have less than [searchFieldRoomBeside] for its title and buttons.
  static const double searchFieldWidth = 200;
  static const double searchFieldNarrowWidth = 140;
  static const double searchFieldRoomBeside = 360;
  static const double searchFieldHeight = 28;
  static const double searchFieldRadius = searchFieldHeight / 2;
  static const double searchFieldEnd = 12;
  static const double searchFieldGap = 8;

  /// In it: the glyph of the search and of the clear button, which is a square
  /// of the field's height; the glyph's room before it and after it; the text.
  static const double searchFieldGlyph = 14;
  static const double searchFieldInset = 10;
  static const double searchFieldGlyphGap = 6;
  static const double searchFieldTextSize = 13;

  /// Grows with the text, and the Mac draws 2 more. A caret as high as the
  /// text's line meets the line around a field that has the keys.
  static const double searchFieldCaretHeight = 14;

  /// The strip under the toolbar of what a search found: its chip, a colour's
  /// target and the line between the two with the air on either side of it.
  static const EdgeInsets searchStripPadding = EdgeInsets.symmetric(
    horizontal: listTextInset,
    vertical: 4,
  );

  /// Where the strip starts without a chip: a colour has air round it in its
  /// target, and is to stand under the text of the bar all the same.
  static const double searchDotsStart = 10;
  static const EdgeInsets searchChipPadding = EdgeInsets.symmetric(
    horizontal: 10,
    vertical: 2,
  );
  static const double searchChipGlyphGap = 6;

  /// The most of the strip that the folder's name takes from the colours: with
  /// more of them than fit, one is cut by the column's edge and says so.
  static const double searchChipShare = 1 / 2;
  static const double searchLabelTarget = 28;
  static const double searchSeparatorHeight = 18;
  static const double searchSeparatorGap = 10;

  /// The most of a result's second line that the folder's name takes from the
  /// text that was found, and the zoom from which the two stand on lines of
  /// their own: the hit is cut off beside a name at larger text.
  static const double searchFolderShare = 1 / 3;
  static const double searchThreeLinesFrom = 1.5;

  /// How strong `primary` is behind a hit. The phone's `primaryContainer` is
  /// the fill of the open note's row.
  static const double searchHitTint = 0.20;

  /// A panel is at most the window's height less [panelWindowMargin].
  static const double panelWidth = 480;
  static const double panelRadius = 16;
  static const double panelTop = 56;
  static const double panelWindowMargin = 80;

  /// The dim behind a panel, as strong as the one behind the phone's sheets.
  static const double panelScrimOpacity = 0.32;
  static const Duration panelFade = Duration(milliseconds: 150);

  /// The line around a panel: in dark its ground and the dimmed window's are
  /// the same to the eye.
  static const double panelEdge = 1;

  /// The widest a dialog grows, whatever it asks: a chooser's list and a
  /// message's lines are read at one width. [dialogMinWidth] is Material's
  /// own floor, restated because a theme's constraints replace it whole.
  static const double dialogMaxWidth = 400;
  static const double dialogMinWidth = 280;

  /// The widest a message grows, a panel's width.
  static const double snackbarMaxWidth = panelWidth;

  /// What a message of three lines takes up from its bottom edge, a gap over
  /// it included: a popover that ends higher is clear of it. At the zoom 1.0,
  /// and scaled with it.
  static const double snackbarRoom = 80;

  /// What a context menu that has to pass the pointer's height keeps beside
  /// it: with its edge on the pointer, or a pixel off it, a second click that
  /// drifts picks the row at that height.
  static const double menuPointerGap = 4;

  static const double settingsPanelWidth = 760;
  static const double settingsPanelHeight = 560;
  static const double settingsColumnWidth = 220;

  /// The guides' panel is as high as the window lets it be, up to this: a
  /// guide's stage is taller than a pane of Settings.
  static const double guidePanelMaxHeight = 860;

  /// The least a panel wider than [panelWidth] keeps from the window's sides.
  static const double panelSideMargin = 24;

  /// Above and below the label of a row in that column: a long one wraps.
  static const double settingsRowVerticalInset = 4;

  /// The bar of a page beside it. The title of a page of the column starts
  /// over the labels of the page's groups.
  static const double paneHeaderHeight = 44;
  static const double paneTitleInset = 20;
  static const double paneHeaderEnd = 12;

  /// Around the search field over that column. `FormMetrics` has one of the
  /// like for the field of a page.
  static const EdgeInsets settingsColumnSearchInsets = EdgeInsets.fromLTRB(
    sidebarInset,
    10,
    sidebarInset,
    2,
  );

  /// Around the line under that column's rows, whose text starts where their
  /// glyphs do.
  static const EdgeInsets panelNoteInsets = EdgeInsets.fromLTRB(8, 12, 8, 0);

  /// Around what a pane begins with where no group's label is over it, whose
  /// own box is the air under the header elsewhere.
  static const EdgeInsets paneGroupInsets = EdgeInsets.fromLTRB(16, 4, 16, 16);

  static const double popoverWidth = 320;
  static const double popoverRadius = 14;

  /// How tall a popover is whose body fills it and has no height of its own.
  static const double popoverFillHeight = 464;

  /// Between a popover and what was clicked for it, and between it and the
  /// window's edges.
  static const double popoverGap = 8;
  static const double popoverWindowMargin = 8;

  /// How far from a popover's bottom its scrollbar ends.
  static const double popoverScrollbarInset = 8;

  /// How far a popover's top stands over its anchor's: its header then lies
  /// beside a low anchor, and not all of it below.
  static const double popoverAnchorLift = 20;

  /// The line around the sidebar over the content.
  static const double sidebarOverEdge = 1;

  /// How long what is put away is animated for the sake of a tooltip that was
  /// open on it: longer than the 75 ms a tooltip fades out in.
  static const Duration tooltipFade = Duration(milliseconds: 100);

  /// A message's ✕ is the toolbar's button, with this glyph. It would make
  /// the bar higher than its line of text does, so there the bar's padding is
  /// [snackbarCloseReach] less, above and below, and the text has it back.
  static const double snackbarCloseGlyph = 18;
  static const double snackbarCloseReach = 4;

  /// The line that marks the control with the keyboard's focus, inside the
  /// control's own shape. `primary` at this width holds 5.6:1 and more on the
  /// app's grounds, where a tint alone stayed under 1.5:1.
  static const double focusRingWidth = 2;

  /// How long the pointer rests on a control before its tooltip shows, as the
  /// system's help tags wait: a pointer crossing a toolbar names nothing.
  static const Duration tooltipWait = Duration(milliseconds: 600);

  /// The selected row's label: its fill alone is 1.13:1 on the light card, and
  /// weight is a cue that is not colour.
  static const FontWeight sidebarSelectedLabelWeight = FontWeight.w600;

  /// The line over the pinned sync row while rows of the list lie under it.
  static const double sidebarListEdge = 1;

  /// What the last row of the list keeps from the sync row, or that one reads
  /// as one row more; and what a row that is brought into view keeps from the
  /// list's edges.
  static const double sidebarListClearance = 8;

  /// The welcome page: a column of [dialogMaxWidth] in the middle of the
  /// window, [onboardingMargin] from its edges at the least.
  static const double onboardingMargin = 24;
  static const double onboardingGlyphSize = 64;
  static const double onboardingTitleSize = 22;
  static const double onboardingTextSize = 14;
  static const double onboardingTextLineHeight = 1.4;
  static const double onboardingGlyphGap = 16;
  static const double onboardingTitleGap = 8;
  static const double onboardingSectionGap = 24;
  static const double onboardingButtonWidth = 280;
  static const double onboardingButtonHeight = 36;
  static const double onboardingButtonRadius = 8;
  static const double onboardingButtonGap = 8;

  /// The vertical part shows once a zoomed label takes two lines.
  static const EdgeInsets onboardingButtonPadding = EdgeInsets.symmetric(
    horizontal: 16,
    vertical: 8,
  );

  /// What stays clear around a button that has the keys, for its focus line
  /// is drawn outside it.
  static const double onboardingFocusClearance = 8;

  /// The label of a row in a panel's column. [settingsRowVerticalInset] and its
  /// like grow with the text, so that a label of two lines stays one row.
  static const double settingsRowLineHeight = 1.2;

  /// The `onSurface` over the control whose popover is open.
  static const double openerTintOpacity = 0.08;

  /// The `onSurface` over a form's row under the pointer. In light it is twice
  /// as strong: at 4 % the row has the sheet's own colour, and its group a
  /// hole.
  static const double formRowHoverLight = 0.08;
  static const double formRowHoverDark = 0.04;

  // Files, databases and a step of Sync (`docs/macos-sync-files-spec.md`).

  /// How long work that holds the person up goes on before it is drawn: a
  /// loading dialog, a pane's first ring, a panel that cannot be closed. What
  /// ends sooner shows nothing.
  static const Duration busyDelay = Duration(milliseconds: 300);

  /// What the share picker stands beside after a right click: the click.
  static const Size sharePointSize = Size.square(1);

  /// A database's row: from the check of the one in use to its ⋮, and what
  /// stays after a row's last button.
  static const double databaseCheckGap = 6;
  static const double databaseRowEnd = 8;
}
