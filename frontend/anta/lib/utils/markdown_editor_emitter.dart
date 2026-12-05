import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import '../constants/markdown_constants.dart';
import 'editor_render_context.dart';
import 'ghost_text.dart';
import 'markdown_list_syntax.dart';

/// The live editor's leaf emission: the one place a source range turns
/// into spans, and the one place the surface's hard invariant is
/// checked.
///
/// Every line shape in the renderer funnels its content through [emit],
/// which splits the range around ghost runs (markers concealed, inner
/// text dimmed) and guards in debug builds that the spans appended for
/// `[start, end)` carry exactly `end - start` UTF-16 code units — a
/// placeholder run counting as the single unit it substitutes. Chrome
/// the grammar guarantees ghost-free goes through [emitChrome] instead,
/// which skips both the split and the walk.
///
/// Everything here is static: emission is a pure function of its
/// arguments, so the build path allocates no emitter and captures no
/// closure per line.
class EditorSpanEmitter {
  const EditorSpanEmitter._();

  /// Concealed markers keep their code units but paint nothing: fully
  /// transparent and collapsed to a ~0 width, so the caret still counts
  /// them and the reader never sees them.
  static const Color transparent = Color(0x00000000);
  static const double concealedFontSize = 0.01;

  /// Alpha for raw markers on a reveal (caret) line — the third ink tier,
  /// under ghosts and derived values. Ghost inner text no longer uses it:
  /// it takes [MarkdownConstants.hintTextAlpha], one tier up.
  static const double dimAlpha = MarkdownConstants.syntaxMarkerAlpha;

  /// Markers rendered raw on a reveal line: dimmed and de-emphasised so
  /// the content still leads while the source is editable.
  static TextStyle dimStyle(TextStyle context, Color baseColor) =>
      context.copyWith(
        color: baseColor.withValues(alpha: dimAlpha),
        fontWeight: FontWeight.normal,
      );

  /// Markers hidden off-caret: transparent and ~0 wide, never dropped.
  static TextStyle concealStyle(TextStyle context) =>
      context.copyWith(color: transparent, fontSize: concealedFontSize);

  static bool isSpace(int codeUnit) => codeUnit == 0x20 || codeUnit == 0x09;

  /// Emits a list item's leading [indent] drawn
  /// [MarkdownConstants.listIndentPerLevelEm] wide per grammar level
  /// ([MarkdownListSyntax.indentLevel]), so every glyph of one depth
  /// shares one column whatever mix of spaces and tabs got it there. The
  /// width comes from letter spacing alone: the spans hold the source
  /// indent unit for unit, so caret and search offsets stay 1:1, and both
  /// reveal states call this so the line never shifts on caret entry.
  ///
  /// The first unit stays unspaced because SkParagraph shifts a line
  /// whose first glyph is letter-spaced by half the spacing. A lone tab
  /// cannot avoid that, so at the line start ([startsLine]) its spacing
  /// is divided by 1.5: the half-spacing shift plus the full spacing then
  /// add up to the level's width. Behind a quote's bars the tab is not
  /// the line's first glyph and takes the plain division.
  static void listIndent({
    required String indent,
    required TextStyle style,
    required EditorRenderContext context,
    required bool startsLine,
    required List<InlineSpan> out,
  }) {
    final n = indent.length;
    if (n == 0) return;
    final level = MarkdownListSyntax.indentLevel(indent);
    if (level == 0) {
      out.add(TextSpan(text: indent, style: style));
      return;
    }
    final advances = context.listAdvances(style.fontStyle);
    var tabs = 0;
    for (var i = 0; i < n; i++) {
      if (indent.codeUnitAt(i) == 0x09) tabs++;
    }
    final natural = (n - tabs) * advances.space + tabs * advances.tab;
    final width =
        level *
        (style.fontSize ?? 16.0) *
        MarkdownConstants.listIndentPerLevelEm;
    final base = style.letterSpacing ?? 0.0;
    if (n == 1) {
      out.add(
        TextSpan(
          text: indent,
          style: style.copyWith(
            letterSpacing: base + (width - natural) / (startsLine ? 1.5 : 1.0),
          ),
        ),
      );
      return;
    }
    out.add(TextSpan(text: indent[0], style: style));
    out.add(
      TextSpan(
        text: indent.substring(1),
        style: style.copyWith(
          letterSpacing: base + (width - natural) / (n - 1),
        ),
      ),
    );
  }

  /// Emits the gap `[start, end)` between a bullet's marker and its
  /// content so the marker plus the gap is equally wide in both reveal
  /// states: a concealed line draws the bold depth glyph, a revealed one
  /// the raw [marker] code unit dimmed, and their advances differ (the
  /// designer measured a `◦` 9 dp wider than a `-` at 16 px, its face a
  /// fallback the editor font lacks), which moved the content and
  /// the hanging indent on caret entry. The narrower state's gap takes
  /// the difference as letter spacing — the gap is never a line's first
  /// glyph, so the spacing lands whole — and the wider state's is left as
  /// typed, so spacing is never negative.
  ///
  /// The glyph is measured upright because every caller draws it upright,
  /// even in a quote's italic; the raw marker in [style]'s own font style.
  static void bulletGap({
    required String text,
    required int start,
    required int end,
    required TextStyle style,
    required EditorRenderContext context,
    required int marker,
    required int level,
    required bool reveal,
    required List<InlineSpan> out,
  }) {
    if (end <= start) return;
    final glyph = context.listAdvances(FontStyle.normal).glyph(level);
    final raw = context.listAdvances(style.fontStyle).marker(marker, level);
    final extra = reveal ? glyph - raw : raw - glyph;
    out.add(
      TextSpan(
        text: text.substring(start, end),
        style: extra > 0
            ? style.copyWith(
                letterSpacing:
                    (style.letterSpacing ?? 0.0) + extra / (end - start),
              )
            : style,
      ),
    );
  }

  /// Whether [style] is the off-caret conceal style — transparent and
  /// collapsed to [concealedFontSize]. Concealed chrome paints nothing,
  /// so a ghost inside it must not be split out and tinted: at 0.01 px
  /// the dimmed run is still a coloured sliver, while the preview drops
  /// the chrome (and the ghost with it) outright.
  static bool _isConcealed(TextStyle style) =>
      style.color == transparent && style.fontSize == concealedFontSize;

  /// Emits [start]..[end] in [style], splitting around ghost runs so
  /// their markers render concealed and their inner text dimmed (with an
  /// underline when blank, so the empty slot stays findable) — the same
  /// treatment as the standalone ghost builder, but inheriting the
  /// surrounding markdown style. When [style] is already the conceal
  /// style the split is skipped: concealed chrome (a link's `](url)`,
  /// a `{name:` opener) paints nothing at all, ghosts included.
  ///
  /// [ghostStyle], when given, is the style a ghost inside the range
  /// derives from instead of [style]: inline code passes its prose style,
  /// so a ghost in a code span leaves the code font as the preview's
  /// does, the same way it leaves the chip.
  ///
  /// Guards the code-unit invariant in debug builds: the spans appended
  /// to [out] for `[start, end)` must total exactly `end - start` UTF-16
  /// code units (a placeholder run counting as the one unit it
  /// substitutes). The check lives entirely inside `assert`s, so release
  /// builds pay nothing and allocate nothing for it.
  static void emit({
    required String text,
    required int start,
    required int end,
    required TextStyle style,
    required Color baseColor,
    required List<GhostMatch> ghosts,
    required List<InlineSpan> out,
    CodeTextDecoration? decoration,
    TextStyle? ghostStyle,
  }) {
    var mark = 0;
    assert(() {
      mark = out.length;
      return true;
    }());
    _emitRange(
      text: text,
      start: start,
      end: end,
      style: style,
      baseColor: baseColor,
      ghosts: ghosts,
      out: out,
      decoration: decoration,
      ghostStyle: ghostStyle,
    );
    assert(
      _unitsAppendedFrom(out, mark) == (end > start ? end - start : 0),
      'code-unit invariant: emit appended '
      '${_unitsAppendedFrom(out, mark)} units for [$start, $end) of a '
      '${text.length}-unit line',
    );
  }

  /// Chrome the grammar guarantees ghost-free — delimiter runs, backtick
  /// fences, `{name:` and `}` — emitted as one span: the substring is
  /// the range, so the code-unit inventory holds by construction and
  /// the ghost split + debug inventory walk of [emit] would be wasted.
  static void emitChrome(
    String text,
    int start,
    int end,
    TextStyle style,
    List<InlineSpan> out,
  ) {
    if (start < end) {
      out.add(TextSpan(text: text.substring(start, end), style: style));
    }
  }

  /// UTF-16 code units carried by `out[from..]`, counting each
  /// placeholder run as the single source unit it substitutes. Only ever
  /// invoked from an `assert`.
  static int _unitsAppendedFrom(List<InlineSpan> out, int from) {
    var units = 0;
    for (var i = from; i < out.length; i++) {
      units += _unitsOf(out[i]);
    }
    return units;
  }

  static int _unitsOf(InlineSpan span) {
    if (span is PlaceholderSpan) return 1;
    if (span is TextSpan) {
      var units = span.text?.length ?? 0;
      final children = span.children;
      if (children != null) {
        for (final child in children) {
          units += _unitsOf(child);
        }
      }
      return units;
    }
    return 0;
  }

  static void _emitRange({
    required String text,
    required int start,
    required int end,
    required TextStyle style,
    required Color baseColor,
    required List<GhostMatch> ghosts,
    required List<InlineSpan> out,
    CodeTextDecoration? decoration,
    TextStyle? ghostStyle,
  }) {
    if (start >= end) return;
    if (ghosts.isEmpty || _isConcealed(style)) {
      out.add(_plainSpan(text.substring(start, end), style, decoration));
      return;
    }
    var pos = start;
    for (final g in ghosts) {
      if (g.end <= pos) continue;
      if (g.start >= end) break;
      if (g.start > pos) {
        out.add(_plainSpan(text.substring(pos, g.start), style, decoration));
      }
      final ghostGround = ghostStyle ?? style;
      final ghostColor = baseColor.withValues(
        alpha: MarkdownConstants.hintTextAlpha,
      );
      var innerStyle = ghostGround.copyWith(color: ghostColor);
      if (_ghostBlank(text, g)) {
        innerStyle = innerStyle.copyWith(
          decoration: TextDecoration.underline,
          decorationColor: ghostColor,
        );
      }
      final concealed = concealStyle(ghostGround);
      _emitClamped(text, g.start, g.innerStart, pos, end, concealed, out);
      _emitClamped(text, g.innerStart, g.innerEnd, pos, end, innerStyle, out);
      _emitClamped(text, g.innerEnd, g.end, pos, end, concealed, out);
      pos = g.end < end ? g.end : end;
      if (pos >= end) return;
    }
    if (pos < end) {
      out.add(_plainSpan(text.substring(pos, end), style, decoration));
    }
  }

  /// A plain emitted segment: an ordinary [TextSpan], or a
  /// [CodeDecoratedTextSpan] when the run paints a chip behind itself
  /// (tags, inline code). Ghost segments inside a decorated run keep
  /// plain spans — the ghost treatment wins there.
  static InlineSpan _plainSpan(
    String text,
    TextStyle style,
    CodeTextDecoration? decoration,
  ) => decoration == null
      ? TextSpan(text: text, style: style)
      : CodeDecoratedTextSpan(decoration: decoration, text: text, style: style);

  static void _emitClamped(
    String text,
    int from,
    int to,
    int lo,
    int hi,
    TextStyle style,
    List<InlineSpan> out,
  ) {
    final a = from > lo ? from : lo;
    final b = to < hi ? to : hi;
    if (a < b) {
      out.add(TextSpan(text: text.substring(a, b), style: style));
    }
  }

  static bool _ghostBlank(String text, GhostMatch g) {
    for (var i = g.innerStart; i < g.innerEnd; i++) {
      if (!isSpace(text.codeUnitAt(i))) return false;
    }
    return true;
  }
}
