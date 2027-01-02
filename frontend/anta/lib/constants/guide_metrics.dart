import 'dart:ui' show lerpDouble;

import 'package:material_ui/material_ui.dart' show Durations;
import 'package:flutter/widgets.dart';

import '../core/mac_layout.dart';
import 'form_metrics.dart';
import 'row_metrics.dart';

/// The calendar guide's own numbers.
///
/// The guide is a settings-kit page of read rows: the kit draws the cards and
/// the language's metrics name the rest. What is left is what only a page
/// someone reads has — running text, a page heading, a hub row whose glyph
/// can give way to a long word — and it lives here, as the ring screen's
/// numbers live in `AlarmMetrics`, rather than in `FormMetrics`, which should
/// not grow for one page.
abstract final class GuideMetrics {
  /// A paragraph someone reads rather than a caption under a control: the
  /// kit's 12 px description is too small for that, and running text needs
  /// more line spacing than a one-line row.
  static const double paragraphFontSize = 14;
  static const double paragraphLineHeight = 1.4;

  /// The page heading's and the lead's side inset inside the list's own
  /// padding: the text then starts where the cards' rows start, and on the Mac
  /// where the pane's title and the groups' labels do.
  static double get headingInset => MacLayout.active ? 4 : 16;

  /// Under a page's heading, above its lead: one thought, so less than the
  /// gap the list keeps above its first card.
  static const double headingGap = 8;

  /// Where a page's heading stops growing (D51): a 20 px heading at 2.0 is
  /// 40 px and four lines in German — a fifth of a 780 screen before the
  /// first instruction. At 1.5 it is 30 px; the lead and the rows below it
  /// keep the full scale, since they are what she reads.
  static const double headingMaxTextScale = 1.5;

  /// A hub row's padding, glyph and gaps, handed to its `ListTile` and read
  /// by the glyph rule's measurement, so the two cannot disagree. The values
  /// are Material 3's `ListTile` defaults: the row looks like Calendar
  /// settings' navigating rows. On the Mac the end and the chevron are those
  /// of the rows of Settings, and the glyph is a toolbar's.
  static EdgeInsetsDirectional get hubRowPadding =>
      EdgeInsetsDirectional.only(start: 16, end: MacLayout.active ? 12 : 24);
  static double get hubGlyphSize => MacLayout.active ? 18 : 24;
  static double get hubChevronSize => MacLayout.active ? 16 : 24;
  static const double hubTitleGap = 16;

  /// The settings kit's row title, which the kit keeps private: the glyph
  /// rule measures a hub title's words in the style the kit draws them in,
  /// or it would drop the glyphs too early or let a word break. A test holds
  /// the two together, so a change in the kit fails there first.
  static double get hubTitleFontSize => RowMetrics.titleFontSize;
  static const FontWeight hubTitleFontWeight = FontWeight.w400;

  /// The practice page's band under its bar: as tight as a banner can sit
  /// while its two lines still read as one block.
  static const double bannerVerticalPadding = 8;

  /// Each of the band's back and forward buttons: a step under the card's
  /// 48, still 48 tall (D87). The pair's 80 dp take the 32 the retired glyph
  /// and its gap held plus the 48 of the old skip, so the line keeps its
  /// width and the band its pinned height (D38 / D39).
  static const double bannerButtonWidth = 40;

  /// The band's read-back line: the ink a step back from the live line's, so
  /// an earlier step reads as already behind her (D90) — 7.88:1 light and
  /// 5.10:1 dark on `primaryContainer`, still past 4.5:1.
  static const double bannerReadBackAlpha = 0.78;

  /// The band's first line, "Nothing here is saved.": the kit's row title
  /// weight at the paragraph size, on a 20 px line so the two lines keep
  /// Material's body rhythm. It never changes, so it is the band's anchor.
  static const double bannerTitleFontSize = 14;
  static const FontWeight bannerTitleFontWeight = FontWeight.w500;
  static const double bannerTitleLineHeight = 20;

  /// Below Material's `MaterialBanner` 1.5 (D39): at 1.5 the German band
  /// still pushed the Day panel's presence button off a 360 × 780 phone in
  /// the month format. The band is chrome, a reminder rather than the
  /// content, and its one line that matters stays legible at 1.3.
  static const double bannerMaxTextScale = 1.3;

  /// How much of a typed title a demo caption quotes before "…": a caption
  /// slot sized for any title would be as tall as the longest one anybody
  /// could type, so titles are cut and the slot is sized for the cut.
  static const int captionTitleMaxChars = 24;

  /// A "Try it" card's body inset: the kit's own row inset, so the lead-in
  /// starts where a read row's title starts in the card below it.
  static const double cardInset = 16;

  /// The widest the coach line and the stage under it are, in the middle of a
  /// wider card on the Mac: what a phone of 412 gives them, so a stage is the
  /// picture it is there and keeps its height.
  static const double stageMaxWidth = 380;

  /// The air over the coach line on the Mac. The phone's step buttons are tall
  /// enough to bring it.
  static double get cardTopInset => MacLayout.active ? 12 : 0;

  /// Coach line to stage: the stage belongs to the sentence that says where
  /// to tap on it.
  static const double coachToStage = 12;

  /// The done mark that leads a line read back (D90): a step under the
  /// paragraph's 14 px line so it reads as a mark on the sentence rather
  /// than a control, and a gap that keeps it off the first word. Both scale
  /// with the text, so the mark keeps its place beside the words.
  static const double coachDoneMarkSize = 14;
  static const double coachDoneMarkGap = 4;

  /// Where a card's coach line and its step buttons stop growing (D66), as the
  /// practice band's [bannerMaxTextScale] (D39): at 2.0 the German fasting
  /// line took seven lines, a 273 dp slot, and the line and the stage it
  /// points at never shared the screen. The stage below keeps the full
  /// scale; it is what she reads and taps.
  static const double coachMaxTextScale = 1.3;

  /// The stage: a patch of the page's ground inside the card — a step darker
  /// in dark, the same tone as the card in light, where the hairline alone
  /// draws its edge — its corners a step inside the card's, and the air its
  /// real widgets need from that hairline.
  static const double stageRadius = 12;
  static const double stagePadding = 12;

  /// The hairline round the stage: the ground alone barely separates from
  /// the card in dark (D29), and a line any heavier would read as a control.
  static const double stageOutline = 1;

  /// From this text scale up the stage runs edge to edge inside the card,
  /// its hairline only above and below (D29's alternative): inset twice, a
  /// 360 phone leaves its rows about 270 dp, and German breaks the real
  /// sheets' words — "Wiederhol|ung" at 2.0, "Wiederholungen" beside a
  /// switch already at 1.3 — which the full-width sheets never do. Below it
  /// the stage keeps its inset patch.
  static const double stageFullBleedTextScale = 1.3;

  /// The two-phone stage's flip (`docs/guide-hub-roadmap.md` D42, §11.8 D):
  /// the dot that says the phone not in view changed — a step under the
  /// label's 14 px so it reads as a mark on the word, not a control, and
  /// never scaled with the text. Its slot is always kept, so a dot that comes
  /// or goes never moves the label.
  static const double flipDotSize = 8;
  static const double flipDotGap = 6;

  /// Flip to the phone under it: the two belong together, so less than the
  /// coach line's [coachToStage].
  static const double flipToStage = 8;

  /// The flip is guide chrome, as the coach line is (§11.8 B): unclamped, the
  /// sync card's flip stood 120 dp tall at 2.0 in German.
  static const double flipMaxTextScale = coachMaxTextScale;

  /// The phone's bar: the app's 40 dp visible row height, so a bar with a
  /// 48 dp toggle grows only for that card.
  static const double phoneBarMinHeight = 40;

  /// The bar's mark — a phone glyph, or the partner's face — and the gap to
  /// its title: the size the partner's face wears on a row's share mark.
  static const double phoneMarkSize = 20;
  static const double phoneMarkGap = 8;

  /// The bar names the phone, as the flip does, so it stops growing with it:
  /// unclamped at 2.0 in German it took two 26 px lines and stood taller
  /// than the flip.
  static const double phoneBarMaxTextScale = coachMaxTextScale;

  /// How long a change takes to reach the other phone on a stage (D47): long
  /// enough to see that it travels, short enough not to bore. A wait, never
  /// an animation, so reduced motion has nothing to take away (§11.8 E).
  static const Duration syncBeat = Durations.extralong4;

  /// The lines the `pair` stage lets a refused code's message take under
  /// Sam's field: the sheet's own bound, so the stage shows the sentence as
  /// the sheet does — whole, four lines at 2.0 in German on a 360 phone.
  static const int pairErrorMaxLines = FormMetrics.fieldErrorMaxLines;

  /// The kinds and finding cards' month of dots: as large as the stage's
  /// width allows, in whole steps of the year tiles' size so the dots stay
  /// crisp, never under twice that size — a tile's matrix is a glance at one
  /// month of twelve, this one is the thing to watch — and never past four
  /// times it, where a dot would outgrow the rows around it.
  static const double stageMatrixMinScale = 2;
  static const double stageMatrixMaxScale = 4;

  /// The floor for a month of dots she taps (the kinds card): a day's hit
  /// tile is one pitch of the matrix, and at twice the tiles' size that is
  /// 20 dp, under WCAG 2.5.8's 24; three times is 30.
  static const double stageMatrixTapMinScale = 3;

  /// The alerts card's limit, under the editor's: two shows a notification
  /// beside an alarm, and the stage reserves a row for each alert it can
  /// hold — the editor's five made it taller than a phone's screen at 2.0.
  static const int demoAlertCap = 2;

  /// The setup card's sample week: the appearance page's preview, drawn on a
  /// stage narrower than that page — a 36 dp column a day on a 360 phone —
  /// cuts its Romanian "dum." off past 1.25. It is a picture of the grid, so
  /// it stops growing here, as the practice page's banner does.
  static const double sampleWeekMaxTextScale = 1.2;

  /// The demo grid's header: the calendar page's title row, tightened at the
  /// sides so the month name and its chevrons sit on one line, and with no
  /// air above or below, where the chevrons' padding round a 24 px glyph
  /// makes the 48 dp target the real page's 40 dp ones fall short of.
  static const double practiceHeaderInset = 4;
  static const double practiceChevronPadding = 12;

  /// The practice calendar in the Mac's pane: a phone 412 wide, as high as the
  /// pane, and never lower than a month of six weeks needs with the picked day
  /// named under it (635.4 in all three languages), where the pane scrolls. Much
  /// higher, and a window of the usual size hides the "+" that the tour asks
  /// for. [practicePictureInset] stands under the picture.
  static const Size practiceStageSize = Size(412, 640);
  static const double practicePictureInset = 16;

  /// That height at twice the text. The month needs 683 there; what sets it is
  /// 665.4 on the way, at 1.3, where the tour's line and the panel's bar have
  /// grown already, for the heights between lie on one line
  /// ([practiceStageHeight]).
  static const double practiceStageLargeTextHeight = 726;

  /// The least height of the picture at [textScale].
  static double practiceStageHeight(double textScale) => lerpDouble(
    practiceStageSize.height,
    practiceStageLargeTextHeight,
    (textScale - 1).clamp(0, 1),
  )!;

  /// The air under the demo grid's marker strip, as the calendar page and
  /// the appearance preview leave it, so the bars sit where the real grid
  /// draws them.
  static const double practiceMarkerInset = 4;

  /// The screen page's one stage (D77): the view's bar over the Calendar's
  /// grid and panel, the Overview or the Report, at one height whichever
  /// view, format or month is shown, so a switch through the title menu
  /// never moves the page. At 1.0 the month grid leaves the panel's mode
  /// bar and about one Day row under it, and the coach line and that mode
  /// bar share a 780 dp screen.
  static const double screenStageHeight = 668;

  /// The part of [screenStageHeight] that grows with the text: the panel's,
  /// whose mode bar and rows are the real ones. The bar and the grid above
  /// it keep their place, so only this share scales.
  static const double screenStagePanelShare = 128;

  /// The panel's share grows with the text up to this scale, 706 dp in all,
  /// and no further (D69's clamp): past it a taller stage would no longer
  /// leave the page around it in reach.
  static const double screenStageMaxTextScale = 1.3;

  /// The fasting card's day panel under its grid: the date and two rows at
  /// 1.0 — a fast with its rule and the weekend, the most a day here says
  /// unless several traditions are on — scrolling inside the slot past
  /// that, so a picked day changes the rows and never the card's height.
  static const double fastingPanelHeight = 220;

  /// A notes card's editor, in lines of the editor's default font at the
  /// current text scale (D20): a seed's four lines and the two a lesson
  /// adds, fixed from the first frame so typing never grows the card; a
  /// longer lesson scrolls inside it.
  static const int editorStageLines = 6;

  /// What the shortcuts card's own-button field takes
  /// (`docs/guide-hub-roadmap.md` D34): the New Shortcut page's limit for
  /// the field it stands for, so a text that fits here fits there.
  static const int makerMaxChars = 250;

  /// A guide hub's search field under its bar: the calendar guide's placing
  /// from before there were several hubs, shared so the top hub and every
  /// book's hub start their lists at one height.
  static const EdgeInsets searchFieldPadding = EdgeInsets.fromLTRB(
    16,
    0,
    16,
    4,
  );

  /// A guide row's inset and the gap from its glyph to its text, read by the
  /// read row and the example row alike (`docs/guide-hub-roadmap.md` §4):
  /// a card can hold both kinds, and their text must start on one edge, so
  /// the numbers live once rather than in each row.
  static const EdgeInsets readRowPadding = EdgeInsets.fromLTRB(16, 12, 16, 12);
  static const double readRowGlyphGap = 16;

  /// The markdown as typed: a step under the paragraph's 14 px, so the
  /// source reads as the raw material and the preview below it as the
  /// result. A line longer than the block scrolls sideways rather than
  /// wrapping, since a wrapped line would teach a line break she never typed.
  static const double exampleSourceFontSize = 13;

  /// Each example block's corners: the shortcut editor's preview box, the one
  /// place the app already shows markdown beside its result.
  static const double exampleRadius = 8;

  /// Each block's inner air: a step under the row's own 16 inset (the
  /// shortcut editor's box takes 16 on a page of its own), so the block reads
  /// as inside the row, and the source keeps the width beside the glyph
  /// column.
  static const double examplePadding = 12;

  /// From an eyebrow label to its block: the label belongs to the block, so
  /// less than the gap between the blocks.
  static const double exampleLabelGap = 4;

  /// Between the typed block and the shown one, and from the shown one to
  /// the caption: the two halves and the sentence are separate thoughts.
  static const double exampleBlockGap = 12;
}
