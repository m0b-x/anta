import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/mac_layout.dart';
import 'app_bar_metrics.dart';
import 'app_theme.dart';
import 'row_metrics.dart';

/// Every number a form, a sheet and their menus are drawn to.
///
/// The numbers in the comments are the phone's; the Mac's answer beside them
/// (`AppBarMetrics` says how).
abstract final class FormMetrics {
  static const double sheetRadius = 28;

  /// The radius of the sheets from before the language
  /// (`FormSheetKind.olderRounded`).
  static const double olderSheetRadius = 16;

  /// The tallest any calendar sheet gets: the form sheets' fixed height, the
  /// box of both fillers and the clamp on every sub-sheet. One number, so the
  /// sheets in the detail loop never disagree about where the top edge sits.
  static const double sheetHeightFactor = 0.92;

  /// A form sheet's own drag (`FormSheetFrame`): the fling speed past which a
  /// downward drag on the chrome dismisses whatever its length, the share of
  /// the sheet's height a slower drag has to cover to dismiss, and the spring
  /// back to rest after one that fell short. The editor's numbers, hoisted so
  /// every form sheet dismisses alike.
  static const double sheetDismissVelocity = 700;
  static const double sheetDismissFraction = 0.25;
  static const Duration sheetSnapBackDuration = Duration(milliseconds: 150);

  /// The strip the grip sits in; a panel on the Mac is not dragged and has
  /// none.
  static double get handleStripHeight => MacLayout.active ? 0 : 22;
  static const double handleWidth = 32;
  static const double handleHeight = 4;
  static double get headerHeight => MacLayout.active ? 52 : 48;
  static double get headerTitleSize => MacLayout.active ? 15 : 17;

  /// The header's ✕ or back arrow: Material's button glyph on the phone, the
  /// toolbar's glyph on the Mac.
  static double get headerGlyphSize => MacLayout.active ? 18 : 24;

  /// Before that button and between it and the title. The phone's 48 dp
  /// target brings air of its own; the Mac's 28 one stands in on its own, so
  /// its glyph lines up with the form's inset.
  static double get headerLeadingInset => MacLayout.active ? 10 : 4;
  static double get headerLeadingGap => MacLayout.active ? 8 : 4;

  /// The lines the title may take once a header that opts in
  /// (`FormSheetHeader.stackTitleAtLargeText`) has set it on a line of its
  /// own under the ✕ and the action, because it did not fit beside them.
  static const int headerTitleMaxLines = 2;

  /// The air under a title on its own line before the body, so the body's
  /// first row does not read as the title's second line.
  static const double headerStackedTitleBottomPadding = 8;

  /// The least between that title and the action on one row, on the Mac: a
  /// title that only just fitted ended a point from Save.
  static const double headerTitleActionGap = 8;

  /// How far the header's text follows the text zoom on the Mac, where a bar's
  /// title stops too: past it a title and its action do not stand on one line
  /// of a popover in every language.
  static const double headerMaxTextScale = AppBarMetrics.titleMaxTextScale;

  /// How high the header's action is, a text or a filled one: the phone's
  /// touch target, a toolbar button's height on the Mac.
  static double get headerActionHeight =>
      MacLayout.active ? 28 : headerActionPhoneHeight;
  static FontWeight get headerActionFontWeight =>
      MacLayout.active ? FontWeight.w600 : headerActionPhoneFontWeight;

  /// The phone's, which the same button has on the Mac too where it stands
  /// outside a header.
  static const double headerActionPhoneHeight = 48;
  static const FontWeight headerActionPhoneFontWeight = FontWeight.w500;

  /// Beside the word of a filled action on the Mac, a form's Save; the phone's
  /// has Material's own.
  static const EdgeInsets headerFilledActionPadding = EdgeInsets.symmetric(
    horizontal: 14,
  );

  /// The header's text action — a sub-sheet's Done, the detail sheet's Edit.
  /// The trailing inset is tighter than the editor's 12 because a text
  /// button carries its own horizontal padding where a filled one does not.
  static double get headerActionFontSize => MacLayout.active ? 13 : 14;
  static const EdgeInsets headerActionPadding = EdgeInsets.symmetric(
    horizontal: 12,
  );
  static const double headerActionInset = 8;

  /// The most of the header a trailing action may take. Past it the label
  /// ellipsizes instead of pushing the row past the sheet — reached only by
  /// a large accessibility scale on a narrow phone, where a 28 px
  /// "Bearbeiten" beside a 48 dp close button otherwise overflows.
  static const double headerActionMaxShare = 0.6;

  /// Under the caption band a filler pins beneath its header — the day
  /// list's card line — so the chip row after it starts clear of the text.
  static const double headerCaptionBottomPadding = 8;
  static const double bodyTop = 8;

  /// Under a body's last group.
  static double get bodyBottom => MacLayout.active ? 16 : 24;

  /// A form row's floor. The browser's one-line row on the phone; the Mac's
  /// form rows stand taller than its list rows, since each holds a control.
  static double get rowMinHeight =>
      MacLayout.active ? 40 : RowMetrics.singleLineMinHeight;
  static double get twoLineRowMinHeight => RowMetrics.twoLineMinHeight;
  static double get titleRowMinHeight => MacLayout.active ? 52 : 56;

  /// The title row's own geometry (`FormTitleRow`, and the Look sheet's Icon
  /// row, the same 56 dp avatar row with a label · value pair in the field's
  /// place): the air above and below its 40 dp avatar, which is what makes
  /// the row 56; the inset that drops the field's first 26 px line onto the
  /// avatar's centre line; and the gap between the field and the counter
  /// under it.
  static double get titleRowVerticalPadding => MacLayout.active ? 11 : 8;
  static double get titleFieldTopInset => MacLayout.active ? 5 : 7;
  static const double titleCounterTopInset = 2;

  /// The value a sheet leads with — the quick alarm's time — and the line it
  /// sits on.
  static double get heroValueSize => MacLayout.active ? 34 : 40;
  static double get heroValueLineHeight => MacLayout.active ? 42 : 46;

  /// The hero row (`FormHeroRow`): the two-line row's padding around a
  /// [heroValueLineHeight] line, the 2 dp line gap and an 18 px caption line.
  static double get heroRowMinHeight => MacLayout.active ? 72 : 84;

  /// The stepper row's value box (`FormStepperRow`). A floor rather than the
  /// text's own width, so the minus button does not slide under the thumb as
  /// "9 weeks" becomes "10 weeks".
  static const double stepperValueMinWidth = 96;

  /// The room between a typeable stepper value and the underline that says
  /// it can be typed into, above and below the digits alike so they keep
  /// the line a plain value sits on.
  static const double stepperFieldUnderlineGap = 2;

  /// The box a row's leading widget sits in — an `EventAvatar`'s diameter —
  /// so a row that carries one keeps the title row's 56 dp shape and its
  /// divider indent whatever the widget draws.
  static double get rowLeadingSize => MacLayout.active ? 30 : 40;

  /// The event title as the editor's field and the detail sheet's heading
  /// draw it, so Edit and Back never resize the one line the eye is on.
  static double get titleFontSize => MacLayout.active ? 16 : 20;
  static const double titleLineHeight = 1.3;

  /// A field's glyph: the browser's on the phone, a step under it on the Mac,
  /// where a form's glyphs name fields and a list's name the user's things.
  static double get glyphSize => MacLayout.active ? 16 : RowMetrics.glyphSize;
  static double get chevronSize => RowMetrics.chevronSize;
  static double get gap => RowMetrics.gap;
  static double get labelSize => RowMetrics.titleFontSize;

  /// The line a 15 px label sits on. The search row pads its field to the
  /// row's height around it, so a tap anywhere in the 48 dp row focuses the
  /// field rather than only its 20 px of text.
  static double get labelLineHeight => MacLayout.active ? 17 : 20;
  static EdgeInsets get searchFieldPadding =>
      EdgeInsets.symmetric(vertical: (rowMinHeight - labelLineHeight) / 2);

  /// How tall a row to type into stands on one line of text.
  static double entryRowHeight(TextScaler scaler) =>
      math.max(rowMinHeight, _labelLine(scaler) + searchFieldPadding.vertical);

  static double _labelLine(TextScaler scaler) =>
      scaler.scale(labelSize) * (labelLineHeight / labelSize);

  /// The room a text field keeps around its caret when it scrolls itself
  /// into view — `TextField`'s own default, named so a row can hand it on.
  static const EdgeInsets fieldScrollPadding = EdgeInsets.all(20);
  static double get captionSize => RowMetrics.secondLineFontSize;

  /// The line every caption sits on (`FormCaption` and the rows' own caption
  /// lines in `form_rows.dart`): tighter than the body's, so a title and its
  /// caption line fit one 48 dp target together — the period nav's title over
  /// its count.
  static double get captionLineHeight => MacLayout.active ? 15 : 18;

  /// The settings kit's rows on the browser's heights: a label line over a
  /// caption line inside this much air is a [twoLineRowMinHeight] row, and a
  /// one-line row still reaches [rowMinHeight] through the tile's minimum.
  static double get settingsRowVerticalPadding =>
      (twoLineRowMinHeight - labelLineHeight - captionLineHeight) / 2;

  /// Developer options' denser rows (`SettingsSectionStyle.compact`): a
  /// debugging page holds many switches and reads as a list of flags.
  static const double settingsCompactRowVerticalPadding = 8;

  /// A settings tile's sides: the group's inset at the start, the tighter
  /// row end where a switch or a value carries its own optical margin.
  static const EdgeInsetsDirectional settingsRowPadding =
      EdgeInsetsDirectional.only(
        start: RowMetrics.groupInset,
        end: rowEndPadding,
      );

  /// A settings row the kit draws without a tile — a segmented choice, a
  /// slider — padded as a tile pads its text, so the titles line up.
  static EdgeInsetsDirectional get settingsControlRowPadding =>
      EdgeInsetsDirectional.fromSTEB(
        RowMetrics.groupInset,
        settingsRowVerticalPadding,
        rowEndPadding,
        settingsRowVerticalPadding,
      );

  /// Around the settings kit's sections. On the Mac the first group's label
  /// stands right under the pane's header, with the air of its own box.
  static EdgeInsets get settingsListPadding => MacLayout.active
      ? const EdgeInsets.fromLTRB(
          RowMetrics.groupInset,
          0,
          RowMetrics.groupInset,
          RowMetrics.groupInset,
        )
      : const EdgeInsets.all(RowMetrics.groupInset);

  /// Between a settings row's text and the control drawn under it.
  static const double settingsControlGap = 8;

  /// A settings choice's label: on the Mac the toolbar's segmented switch's,
  /// on the phone Material's.
  ///
  /// Nothing on the phone reads this: its choice takes the theme's label.
  static double get settingsChoiceLabelSize => MacLayout.active ? 12 : 14;

  /// Either side of a choice's label. The phone's narrows as the text grows,
  /// as Material has it; the Mac's stays.
  ///
  /// Nothing on the phone reads this: its choice takes Material's own, and the
  /// kit measures by a copy of that.
  static double get settingsChoicePadding => MacLayout.active ? 10 : 12;

  /// The least air above and below a choice's label. One line at 1.0 has as
  /// much in the 28 by itself; a label of two, or a larger one, would stand
  /// from outline to outline.
  ///
  /// Nothing on the phone reads this: Material's choice has none.
  static double get settingsChoiceVerticalPadding => MacLayout.active ? 5 : 0;

  /// A glyph beside a choice's label.
  ///
  /// Nothing on the phone reads this: its choice takes Material's own, and the
  /// kit measures by a copy of that.
  static double get settingsChoiceGlyphSize => MacLayout.active ? 14 : 18;

  /// The gap after a choice's glyph.
  ///
  /// Nothing on the phone reads this: its choice takes Material's own, which
  /// narrows as the text grows.
  static double get settingsChoiceGlyphGap => MacLayout.active ? 6 : 8;

  /// What makes a choice 28 high on the Mac: the widget ignores a minimum size
  /// and takes its height from the stock 40 by its density.
  ///
  /// Nothing on the phone reads this: its choice takes the theme's density.
  static VisualDensity get settingsChoiceDensity => MacLayout.active
      ? const VisualDensity(vertical: -3)
      : VisualDensity.standard;

  /// A settings slider: as wide as its row on the phone, and on the Mac a
  /// control at the row's end.
  ///
  /// Nothing on the phone reads this: its slider fills the row by itself.
  static double get settingsSliderWidth =>
      MacLayout.active ? 200 : double.infinity;
  static const double settingsSliderTrackHeight = 4;

  /// Nothing on the phone reads this: its slider takes Material's thumb.
  static double get settingsSliderThumbRadius => MacLayout.active ? 8 : 10;

  /// Nothing on the phone reads this: its slider takes Material's overlay.
  static double get settingsSliderOverlayRadius => MacLayout.active ? 14 : 24;

  /// As high as the overlay round the thumb.
  ///
  /// Nothing on the phone reads this: its slider is as high by itself.
  static double get settingsSliderHeight => 2 * settingsSliderOverlayRadius;

  /// A settings row's full-width button (the Test alarm): air above and
  /// below its label and at its sides. Material's own has no vertical air
  /// and a fixed 40 dp minimum, so at text scale 2.0 its words touched the
  /// outline; the row adds the label's scaled line to this for its minimum.
  static const EdgeInsetsDirectional settingsButtonPadding =
      EdgeInsetsDirectional.symmetric(
        horizontal: rowEndPadding,
        vertical: settingsButtonVerticalPadding,
      );
  static const double settingsButtonVerticalPadding = 10;

  /// A settings tile's leading slot and the gap after it — the stock
  /// Material 3 tile's, a 24 dp glyph and 16 dp — held in the kit's
  /// `ListTileTheme`, so a row that measures its own text column
  /// (`SettingsYieldingTile`) starts its title where its neighbours do.
  static double get settingsLeadingWidth => MacLayout.active ? 16 : 24;
  static double get settingsTitleGap => MacLayout.active ? 12 : 16;

  /// The column a kit tile's title starts in, from the group's edge: a
  /// settings row that belongs to the row above it (a tradition's look row,
  /// its Multi-day fasts switch) carries no glyph of its own and starts its
  /// title here, under that row's title — with a glyph its text column was
  /// 144 dp at text scale 2.0 on a 360 dp phone, narrower than one German
  /// word. [subRowInset] is the form rows' column, four short of it.
  static double get settingsSubRowInset =>
      RowMetrics.groupInset + settingsLeadingWidth + settingsTitleGap;

  /// Narrower than this beside its title — at text scale 1.0, scaled with
  /// the text — a settings value is a column of broken words and goes under
  /// the description instead: a fixed width squeezed the holiday set to
  /// "Chr…" in German at 2.0.
  static const double settingsValueMinBesideWidth = 96;

  /// Between a settings row's description and a value that went under it.
  static const double settingsValueUnderGap = 4;

  /// Breathing room on the height a value must fit beside its title: the
  /// text engine rounds a line's height, and a value a hair over the cap
  /// would be cut by that hair.
  static const double settingsValueCapTolerance = 0.5;

  /// A settings section folding open or shut: long enough to read as one
  /// motion, short enough that a fold never feels like waiting for the row
  /// you were reaching for.
  static const Duration settingsFoldDuration = Duration(milliseconds: 180);

  /// The held-back rows the Sync page lists before one "And n more" row: a
  /// screenful or two, enough to recognise what is stuck, never a list a
  /// rules change could grow into the hundreds.
  static const int syncHeldBackShown = 20;

  /// A held-back row's name lines: a long note title stays recognisable and
  /// the reason under it never goes below the fold of one row.
  static const int syncHeldBackTitleLines = 2;

  /// Around a settings page's search field above its list: the group's
  /// sides, air under the bar, and a short step down to the first header,
  /// whose own height is the rest of the gap.
  static const EdgeInsets settingsSearchPadding = EdgeInsets.fromLTRB(
    RowMetrics.groupInset,
    12,
    RowMetrics.groupInset,
    4,
  );
  static double get counterSize => MacLayout.active ? 11 : 12;

  /// The colour dot before a row's value — what Icon & color reads back —
  /// at the browser's label dot, so a colour dot is one size on every row
  /// that shows one.
  static const double valueDotSize = RowMetrics.labelDotSize;
  static double get trailingIconSize => MacLayout.active ? 16 : 20;
  static double get trailingButtonSize => MacLayout.active ? 28 : 48;

  /// After a row's trailing button: nothing on the phone, whose 48 dp target
  /// centres its glyph clear of the edge. The Mac's 28 target would leave its
  /// glyph 6 from the edge, so 6 more puts it on the chevrons' 12.
  static double get trailingButtonInset => MacLayout.active ? 6 : 0;

  /// The density of an icon button drawn tighter than Material's 48. The
  /// Mac's theme already holds every icon button to 28, and a button's own
  /// compact density would win over the theme's and take 8 off that floor.
  static VisualDensity get compactButtonDensity =>
      MacLayout.active ? VisualDensity.standard : VisualDensity.compact;

  /// What a row's switch is scaled by, in layout as well as in paint:
  /// Material's box is 40 high, so unscaled it would set the height of the
  /// Mac's 40 and 50 rows.
  static double get switchScale => MacLayout.active ? 0.75 : 1;

  /// Material's own air at either side of a switch's track, as the row draws
  /// it: a row that puts the track at an inset takes this off it.
  ///
  /// Nothing on the phone reads this: its rows align the switch's box.
  static double get switchTrackMargin => 4 * switchScale;

  /// The drag handle's target at a reorderable row's start — the trailing
  /// button's size mirrored, so a row that can be lifted keeps its two other
  /// targets exactly where every other row has them. The text column after
  /// it is [dividerIndentGlyph]: the glyph rows' column, so the search row
  /// and the action row above and below line up with the names.
  static double get dragHandleSlot => trailingButtonSize;

  /// The handle's ≡ inside [dragHandleSlot]: Material's default icon size,
  /// a step above [trailingIconSize] so the grip reads as something to hold
  /// rather than one more button.
  static double get dragHandleGlyphSize => MacLayout.active ? 18 : 24;

  /// The "clear the search to reorder" line under a reorderable list's search
  /// field: its lock glyph, the gap to the words and the air under them —
  /// a caption's scale, so the line reads as a note on the field above.
  static const double reorderHintGlyphSize = 14;
  static const double reorderHintGlyphGap = 6;
  static const double reorderHintBottomPadding = 8;

  /// A colour dot's painted circle (`ColorSwatchDot`), inside the trailing
  /// button's 48 dp target: 44, so the circles read as dots while a field of
  /// them still keeps Material's target floor.
  static double get swatchDiameter => MacLayout.active ? 20 : 44;

  /// Between the strip's dots — the Look sheet's own number, hoisted (Tier 3,
  /// D13): 2, so eighteen colours fit three runs of a phone's width.
  static const double swatchSpacing = 2;

  /// Above and below the strip inside its row (`FormSwatchRow`): each target
  /// already carries 2 dp of air around its circle, so the row needs less
  /// above than a text row and a little more below, where the next hairline
  /// would otherwise sit on the last run's targets.
  static double get swatchRowTopPadding => MacLayout.active ? 5 : 8;
  static double get swatchRowBottomPadding => MacLayout.active ? 6 : 12;

  /// Where a glyph row's text starts: the group's inset, [glyphSize] and
  /// [gap]. The Mac's own number because its [glyphSize] is.
  static double get subRowInset =>
      MacLayout.active ? 42 : RowMetrics.dividerIndentWithGlyph;
  static const double rowEndPadding = 12;
  static const double pairVerticalPadding = 6;
  static const double pairRunSpacing = 2;

  /// The lines a row's value may take before it ellipsizes — the value of a
  /// label · value pair, a description read back as a row. Two, so a long
  /// value still reads as a value and its row never turns into a paragraph.
  static const int valueMaxLines = 2;

  /// The lines a received category's caption may take — its event count and,
  /// on a shared built-in, "joins your …": the longest, German and Romanian
  /// at 2.0, run four on a 360 dp phone, and the stacked row's own two cut
  /// the name of the category it joins (slice D §0).
  static const int receivedCaptionMaxLines = 4;

  /// The lines a field's inline refusal may take under it — the pairing
  /// sheet's "That code is not valid any more. Ask for a new one.": the
  /// decorator's one line cut it on a 360 phone at 1.0, and German at 2.0
  /// runs it to four. The sheet grows by the lines it shows.
  static const int fieldErrorMaxLines = 4;

  /// A caption line that belongs to the row above it (the next occurrences
  /// after "Next occurrence", the adherence lines under the presence chips):
  /// the pair's own 6 dp already separates it from the value, so only the
  /// bottom needs air.
  static const double rowCaptionBottomPadding = 10;

  /// The description cell shared by the editor (a re_editor surface) and the
  /// detail sheet (a markdown preview): 15 px over a 22 px line, 13 dp above
  /// and below, so one line is exactly a 48 dp row.
  static double get descriptionFontSize => MacLayout.active ? 13 : 15;
  static double get descriptionLineHeight => MacLayout.active ? 18 : 22;
  static double get descriptionCellPadding => MacLayout.active ? 11 : 13;

  /// The editor's buttons at that cell's end, from its top: a phone's target is
  /// as high as the one-line cell, and the Mac's 28 is centred on the first
  /// line.
  static double get descriptionActionTop => MacLayout.active ? 6 : 0;

  /// Under a description cell's caption — the editor's over-the-limit line,
  /// the detail sheet's inert-box line — so the two cells end alike.
  static const double descriptionCaptionBottomPadding = 12;

  /// One line of the description sheet's status band as a multiple of
  /// `bodySmall`'s scaled font size — a hair over the 1.33 the style draws
  /// with, so the lines the band reserves (the subject, a two-line caption or
  /// over-limit message) hold their text with air rather than clipping a
  /// descender at 200 %.
  static const double statusLineFactor = 1.4;

  /// The lines the time pad's caption band holds at every text scale: "Endet
  /// um 19:30 · 1 Std. 30 Min." wraps once at 200 % on a 360 dp phone, and
  /// a one-line band cut it to "1 Std. 30 Mi…". Two, never more — the
  /// caption is one clause, and the band is sized from the style alone so
  /// nothing under it moves as the digits change.
  static const int timePadCaptionLines = 2;

  /// The lines a period navigation title may take — the Dates sheet's
  /// "September 2026" over its grid, which drops the year when ellipsized at
  /// one line at 200 %. Two, so the row stays a row and never a paragraph.
  static const int periodTitleMaxLines = 2;

  /// The period nav's tappable title: its ink reaches past the text by a
  /// chip's air on the left and hugs the drop-down glyph on the right, so
  /// the glyph sits against the today slot rather than floating.
  static const EdgeInsets periodNavTitlePadding = EdgeInsets.fromLTRB(
    8,
    2,
    2,
    2,
  );

  /// Around the nav's row: the chevrons' own 48 dp targets carry the air at
  /// the sides and above, so only a sliver separates the row from what it
  /// heads.
  static const EdgeInsets periodNavPadding = EdgeInsets.fromLTRB(4, 0, 4, 4);

  /// The nav's chevrons and Today glyph: Material's button glyph, larger than
  /// a row's trailing 20 because they are the row's only controls.
  static double get periodNavGlyphSize => MacLayout.active ? 18 : 24;

  /// Either side of a mini month grid (`AgendaMonthGrid`, the overview's and
  /// the day list's Month mode): a sliver, so the seven columns keep nearly
  /// the whole width (Tier 3 D6).
  static const double miniGridSidePadding = 4;

  /// Under a mini grid's marker bars, lifting them off the cell's bottom
  /// edge.
  static const double miniGridMarkerGap = 4;

  /// A caption under a whole group rather than inside a row — the no-match
  /// line of a searchable list — set in like a section label above one.
  static const EdgeInsets groupCaptionPadding = EdgeInsets.fromLTRB(
    RowMetrics.sectionLabelInset,
    bodyTop,
    RowMetrics.sectionLabelInset,
    0,
  );

  static double get dividerIndentGlyph => subRowInset;
  static const double dividerIndentPlain = RowMetrics.dividerIndentPlain;
  static double get dividerIndentTitle => MacLayout.active ? 56 : 70;

  /// `FormMeterRow`'s track: thin enough to read as a share under the text,
  /// not as a bar chart beside it, and unscaled, so large text grows only
  /// the lines that hold words.
  static const double meterHeight = 4;

  /// Between a meter row's caption and its track: the track belongs to the
  /// row's numbers, so it sits a little apart from the words above it.
  static const double meterGap = 6;

  /// The lines `FormMeterRow`'s label takes before it ellipsizes: a name
  /// wraps once and no further. A list that sizes its rows from the widest
  /// label (a check's year) lays that label out on the same count.
  static const int meterLabelMaxLines = 2;

  /// The width of a meter's marker — a second share drawn upright across
  /// the track, last year's beside this one's: thin enough to read as a
  /// mark, never as a second bar.
  static const double meterMarkerWidth = 2;

  /// The `rowGroup` band on each side of the marker, so it stays apart from
  /// the fill it crosses (the marker against `primary` is 1.00:1 in dark).
  static const double meterMarkerRing = 1;

  /// The ring of a partner's outlined `EventAvatar`, stroked inside its box:
  /// 2.0 sat heavier than the icon's own strokes, 1.0 read as a hairline on
  /// the dark ground.
  static const double shareOutlineWidth = 1.5;

  /// How far the marker reaches past the track above and below: into
  /// [meterGap] and the row's padding, so the row's height never changes.
  static const double meterMarkerOverhang = 3;

  /// A chip's height while its label's line fits it, which is up to 160 %
  /// text; past that it is the chip's minimum and the chip grows with the
  /// line, so a label is never cut.
  static double get chipHeight => MacLayout.active ? 28 : 32;
  static const double chipRadius = 8;
  static double get chipFontSize => MacLayout.active ? 12 : 14;
  static double get chipTapTarget => MacLayout.active ? 36 : 48;
  static const EdgeInsets chipPadding = EdgeInsets.symmetric(horizontal: 14);

  /// A chip's leading glyph (`FormChip.glyph`) and its air to the label:
  /// Material's chip avatar size and gap.
  static double get chipGlyphSize => MacLayout.active ? 14 : 18;
  static const double chipGlyphGap = 8;

  /// The label a one-line chip must have room for before it stands beside
  /// its row's label rather than under it, in ems of the chip's own text:
  /// about eight letters, a name such as "Birthday". With less — text past
  /// 140 % on a 360 dp phone — a chip beside the label would be an ellipsis
  /// and little else, so it takes the line under it.
  static const double chipBesideLabelMinEms = 4.5;
  static EdgeInsets get chipRowPadding =>
      EdgeInsets.fromLTRB(subRowInset, 8, 12, 12);
  static const double chipSpacing = 8;

  /// The seven days of `FormWeekdayRow`: circles under the 48 dp target in
  /// cells that share the row's width, since seven full targets do not fit a
  /// 360 dp phone — so a cell is taller than the target instead. The Mac's
  /// cell is as high as a row, its circle a button's size.
  static double get weekdayCellHeight => MacLayout.active ? 40 : 64;
  static double get weekdayCircleSize => MacLayout.active ? 28 : 40;
  static double get weekdayLetterSize => MacLayout.active ? 12 : labelSize;
  static const EdgeInsets weekdayRowPadding = EdgeInsets.symmetric(
    horizontal: 8,
  );
  static const EdgeInsets weekdayCaptionPadding = EdgeInsets.fromLTRB(
    RowMetrics.groupInset,
    0,
    RowMetrics.groupInset,
    12,
  );

  /// The fewest saved-filter chips a run must hold: each chip is clamped to
  /// this share of the row, so a long name ellipsizes rather than taking a
  /// run to itself, and the runs the user set
  /// (`CalendarAppearance.savedFilterChipRows`) always hold "No filter" and
  /// at least one saved filter whatever the names.
  static const int savedFilterChipsPerRunMin = 2;

  static double get menuRowHeight => MacLayout.active ? 28 : 44;
  static double get menuIconSize => MacLayout.active ? 16 : 20;
  static const double menuRadius = 12;

  /// Between a menu row's glyph, its label and a trailing value, in a menu
  /// that draws its own rows (the note's ⋮) — the space `FormMenuItemRow`
  /// keeps.
  static double get menuRowGap => MacLayout.active ? 10 : 12;

  /// Above and below what a one-line menu row draws. On the Mac the row is no
  /// higher than its label from a text zoom of 1.9 on, or once the label takes
  /// two lines, and one entry could not be told from the next; the phone's has
  /// that air by its height.
  static EdgeInsets get menuRowPadding =>
      EdgeInsets.symmetric(vertical: MacLayout.active ? 4 : 0);

  /// The lines a label or a trailing value of the ⋮ menus' own rows wraps to
  /// before it is cut: at German 2.0 one line kept only the first word or
  /// two ("In meine N…"), and "In meine Notizen kopieren" needs three in the
  /// 180 dp the menu leaves it. A folder's long name stops there.
  static const int menuLabelLines = 3;

  /// The folder picker's reason line under its list — why the share pick's
  /// button is off: on the dialog's 24 dp title and action inset.
  static const EdgeInsets pickerReasonPadding = EdgeInsets.fromLTRB(
    24,
    8,
    24,
    0,
  );

  /// The lines the picker's reason slot is laid out for, at the locale and
  /// scale in use and whatever the folder's name wraps to: entering and
  /// leaving a shared folder, or typing a search, changes the text, never
  /// where the list ends. A longer reason is cut there — the address bar
  /// above names the folder in full, and the line's semantics read it whole.
  static const int pickerReasonLines = 2;

  /// The picker's drill-in chevron, at a list tile's scale beside its 24 dp
  /// folder glyph rather than the language rows' [chevronSize].
  static const double pickerChevronSize = 22;

  /// The glyph in a dialog's filled button: Material's own size for an icon
  /// beside a button's label.
  static const double buttonGlyphSize = 18;

  /// Above and below a menu item that carries a caption under its label —
  /// the Sharing page's Alerts menu — so the two lines read as one choice
  /// with air between choices, where the one-line row's 44 dp has none.
  static double get menuCaptionRowVerticalPadding => MacLayout.active ? 6 : 10;

  /// What a captioned menu item is taken to be at text scale 1 when the menu
  /// decides above or below its anchor: the label over a caption of one or
  /// two lines, measured 58–76 dp at 280 wide (slice C §1). An estimate, like
  /// [menuRowHeight]'s; the route shifts a taller menu to stay on screen.
  static double get menuCaptionRowHeight => MacLayout.active ? 50 : 66;

  /// The text scale a confirm dialog's title and its action labels stop
  /// growing at: past them a German or Romanian title, or a one-word label
  /// in a button, broke mid-word at 200 % (review D3-3). The body keeps the
  /// full scale and scrolls.
  static const double dialogTitleMaxTextScale = 1.2;
  static const double dialogActionMaxTextScale = 1.6;

  /// Between a progress dialog's line and its bar (the database import).
  static const double dialogProgressGap = 16;
  static const EdgeInsets menuPadding = EdgeInsets.symmetric(vertical: 6);

  /// Material's popup menu duration, so a menu on a route of the language's
  /// own opens and closes at the pace of every other menu.
  static const Duration menuTransition = Duration(milliseconds: 300);

  /// The step a label-sized menu's width rounds up to — the framework's
  /// `_kMenuWidthStep`, so a menu on a route of the language's own is as
  /// wide as its `showMenu` siblings.
  static const double menuWidthStep = 56;

  /// The largest text scale at which the heading menu's `#` marker is
  /// shown. Past it the marker's column squeezes the longest label (German
  /// "Überschrift 6" at 2.0) into mid-word breaks at the menu's 280 cap,
  /// and a decoration never costs a word (WCAG 1.4.4).
  static const double menuMarkerMaxScale = 1.3;

  /// A short choice menu's floor — the editor's Priority, the filter sheet's
  /// Repeat and Time of day: three to five glyph-and-word rows. Content grows
  /// it up to [menuMaxWidth].
  static const double menuWidth = 220;

  /// The widest a row's menu may grow past its own floor when a label needs
  /// it — the header menus' cap, shared: at 200 % "Wiederkehrend" does not
  /// fit 220 and broke mid-word on the device.
  static const double menuMaxWidth = AppTheme.menuMaxWidth;

  /// The scrubber's touch lane along a list's right edge: a 48 dp target a
  /// thumb finds without aiming at the 4 dp thumb itself.
  static const double scrubberLaneWidth = 48;

  /// The scrollbar's thumb under the lane — thin, it marks the place and the
  /// lane takes the touch.
  static const double scrubberThumbWidth = 4;

  /// The gap between the scrubber's bubble and its lane, so the finger in
  /// the lane never covers the label it is steering.
  static const double scrubberBubbleInset = 12;

  /// The bubble is a small floating surface, rounded like a menu.
  static const double scrubberBubbleRadius = menuRadius;
  static const EdgeInsets scrubberBubblePadding = EdgeInsets.symmetric(
    horizontal: 12,
    vertical: 8,
  );

  /// The bubble leaves at the scrollbar's own pace; Flutter names no public
  /// constant for the scrollbar's fade, so the value is named here.
  static const Duration scrubberBubbleFade = Duration(milliseconds: 300);

  /// The Dates sheet's range summary — the span and its day count — on the
  /// sheet body's side inset.
  static const EdgeInsets rangeSummaryPadding = EdgeInsets.symmetric(
    horizontal: 16,
  );

  /// Under the Dates sheet's year tiles: the whole gap when a footer follows
  /// (several dates), else the gap over the bottom clearance.
  static const double yearViewBottomGap = 8;

  /// Around the Dates sheet's segmented switches — Month / Year / List and
  /// the event picker's One date / Several dates — so the two stack as one
  /// rhythm under the header.
  static const EdgeInsets datePickerSwitchPadding = EdgeInsets.fromLTRB(
    16,
    4,
    16,
    8,
  );

  /// The event picker's One date / Several dates labels may wrap to this
  /// many lines rather than be cut, on a screen narrower than 360 dp.
  static const int datePickerCountMaxLines = 2;

  /// The text scale the One date / Several dates labels stop growing at:
  /// at 2.0 on a 360 dp phone the second label wrapped and the switch stood
  /// 80 dp high, which pushed a week of the grid under the footer; at this
  /// scale both labels hold one line in en, de and ro there.
  static const double datePickerCountMaxTextScale = 1.3;

  /// The flash that marks where a jump landed — the overview's year tile, the
  /// date picker's day after the wheel: how long it takes to fade, so the eye
  /// finds the place.
  static const Duration pickFlashDuration = Duration(milliseconds: 1200);

  /// The date picker's day flash: the ring's stroke and the fill's alpha at
  /// full strength, the year tile flash's own.
  static const double pickFlashRingWidth = 2;
  static const double pickFlashFillAlpha = 0.12;

  /// The air between the picked day's chip and the ring around it: a ring
  /// drawn on the chip's own edge is the chip's colour on the chip's circle,
  /// and nothing is seen. With [pickFlashRingWidth] it spends the whole
  /// `CalendarDayCell.chipTop` above the chip, so the ring meets the cell's
  /// top edge and is never clipped by it.
  static const double pickFlashRingGap = 2;

  /// The share of [pickFlashDuration] the day flash holds at full strength
  /// before it fades — the time the wheel's sheet takes to slide off the
  /// grid, so the fade is not spent behind it.
  static const double pickFlashHoldFraction = 0.25;

  static const double disabledOpacity = 0.38;

  /// The spinner that stands in a settings row's leading glyph while its
  /// request runs: the glyph's box, so the row does not move.
  static double get rowBusyIndicatorSize => MacLayout.active ? 16 : 24;
  static const double rowBusyIndicatorStroke = 2;

  /// A row whose own switch is off: still a control, so lighter than
  /// [disabledOpacity] — the Alerts hub's switched-off alert rows' 50 %.
  static const double switchedOffOpacity = 0.5;

  /// The text and glyph alpha of a row switched off by its own menu (a word
  /// list's section) rather than dimmed whole: [switchedOffOpacity]'s 0.5
  /// measures about 3.3:1 on the light `rowGroup`, under AA for a row that is
  /// still operable; 0.72 holds 4.5:1 in both themes.
  static const double switchedOffTextAlpha = 0.72;

  /// The lines a word-list term's keywords caption may take before it
  /// ellipsizes, so a term with many keywords stays a two-line row.
  static const int termCaptionMaxLines = 2;

  /// The lines a word list's Text view field shows at least, so the view
  /// reads as a text cell, not a one-line field, before anything is typed.
  static const int textCellMinLines = 8;

  /// The lines the Generator's preview always holds — the first two of the
  /// series and its last — so the card is one height whatever it shows.
  static const int generatorPreviewLines = 3;

  /// The text scale the Generator's preview stops growing at: it is pinned
  /// over a form that is typed into with the keyboard up, and at 2.0 it would
  /// leave the fields no room on a phone.
  static const double generatorPreviewMaxTextScale = 1.4;

  /// Between a preview line's number and its text.
  static const double generatorPreviewGutterGap = 10;

  /// The least of the Generator's form that must show between the pinned
  /// preview and what stands over the keyboard: a text row, a second line of
  /// it, and [generatorPinnedEdge] of what follows. With less the preview
  /// scrolls with the form, and the rows over the keyboard give way. It grows
  /// with the text scale and never with what is typed, or the preview would
  /// leave under the hand.
  static double generatorPinnedMinBody(TextScaler scaler) =>
      entryRowHeight(scaler) + _labelLine(scaler) + generatorPinnedEdge;

  /// How much of the next row says that the form goes on.
  static const double generatorPinnedEdge = 16;

  /// The widest a chip that carries a counter's own name gets in the strip
  /// over the keyboard: about twenty letters and the token, so the chips
  /// after it stay within a swipe.
  static const double generatorCounterChipMaxWidth = 200;

  /// The lines a text field of the Generator grows to before it scrolls
  /// inside itself: a value's few lines are read whole, and the field still
  /// stands between the pinned preview and the bar over the keyboard.
  static const int generatorTextMaxLines = 4;

  /// Over a banner that begins a settings page, under its search field: on the
  /// Mac, whose list has no air of its own at the top, what makes the two 12
  /// apart.
  static double get settingsBannerGap =>
      MacLayout.active ? 12 - settingsSearchPadding.bottom : 0;

  /// The least air About keeps at its text's sides and over its icon on the
  /// Mac. Material takes a dialog's [dialogInset] down to a third as the text
  /// grows to 2.0, which put the words on the edge.
  static const double aboutMinInset = 20;
  static const double dialogInset = 24;

  /// What About adds to Material's air at [scaler] to keep [aboutMinInset];
  /// nothing at 1.0, and nothing on the phone.
  static double aboutExtraInset(TextScaler scaler) {
    if (!MacLayout.active) return 0;
    final grown = (scaler.scale(labelSize) / labelSize - 1).clamp(0.0, 1.0);
    return math.max(0, aboutMinInset - dialogInset * (1 - grown * 2 / 3));
  }

  // The pictures in the rows of Sync and Sharing.

  /// The account's and the partner's picture: the disc, and the person in it
  /// where there is no photo. The Mac's disc paints over both sides of the
  /// kit's [settingsLeadingWidth], so that its title starts with the others.
  static double get settingsAvatarSize => MacLayout.active ? 24 : 40;
  static double get settingsAvatarGlyphSize => MacLayout.active ? 14 : 20;
}
