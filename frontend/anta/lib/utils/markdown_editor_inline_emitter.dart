import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import '../constants/markdown_constants.dart';
import 'editor_render_context.dart';
import 'ghost_text.dart';
import 'markdown_color_syntax.dart';
import 'markdown_editor_emitter.dart';
import 'markdown_inline_grammar.dart';
import 'markdown_link_patterns.dart';

/// The live editor's inline layer: an emitter over
/// [MarkdownInlineGrammar] tokens, and the styles those tokens apply.
///
/// It is the editor half of the one-grammar rule — the preview's
/// `_parseInline` is the other — so nothing here scans for a construct;
/// it only decides how a token is *emitted*, which is where the two
/// surfaces legitimately differ (the editor conceals markers, the
/// preview drops them).
///
/// Static, like [EditorSpanEmitter]: the build path allocates no
/// emitter and captures no closure per line.
class EditorInlineEmitter {
  const EditorInlineEmitter._();

  /// Alpha of the rounded chip painted behind inline `` `code` ``
  /// content.
  static const double _codeBackgroundAlpha = 0.08;

  /// Appends spans covering [start]..[end], styling every inline
  /// construct [MarkdownInlineGrammar] finds there — emphasis, strike,
  /// highlight, inline code, `[text](url)` links and images, `[[note]]`
  /// wiki links, `<…>` autolinks, bare URLs, `#tag` tokens,
  /// `{name:text}` colours, HTML entities, ghost runs, backslash escapes
  /// and a line-ending hard-break `\` — against
  /// [contextStyle]. The grammar is
  /// shared with the preview: this method never scans for a construct of
  /// its own, it only decides how each token is emitted (conceal vs drop
  /// is the one difference between the two surfaces), and it recurses
  /// into a container's inner range for the nested tokens. Gaps between
  /// tokens are plain text.
  ///
  /// Ghost runs come back as tokens and are emitted through the
  /// ghost-aware [EditorSpanEmitter.emit] like everything else, so their
  /// markers stay concealed inside whatever style surrounds them. They
  /// are not "styling" on their own — the caller falls back to the
  /// ghost-only builder when nothing else matched.
  ///
  /// Nesting is bounded by [MarkdownInlineGrammar.maxNestingDepth]: past
  /// it the tokenizer returns nothing, so the inner range emits plain
  /// through the gap path on both surfaces alike. Returns whether any
  /// non-ghost token was found.
  ///
  /// [hardBreaks] is false on a heading, a callout title and a money
  /// row, the single-line constructs that keep a trailing `\` as text
  /// on every surface.
  static bool append({
    required String text,
    required int start,
    required int end,
    required TextStyle contextStyle,
    required EditorRenderContext context,
    required MarkdownColorPalette palette,
    required bool reveal,
    required List<GhostMatch> ghosts,
    required List<InlineSpan> out,
    required int depth,
    bool hardBreaks = true,
  }) {
    final baseColor = context.baseColor;
    final primary = context.primary;
    final tokens = MarkdownInlineGrammar.tokenize(
      text,
      start: start,
      end: end,
      ghosts: ghosts,
      palette: palette,
      depth: depth,
    );
    // A trailing `\` is a hard break only at the end of the source line,
    // the one place the preview and the plain text drop it too.
    final hardBreak =
        hardBreaks &&
        depth == 0 &&
        end == text.length &&
        MarkdownInlineGrammar.endsWithHardBreak(text, start, end, tokens);
    final contentEnd = hardBreak ? end - 1 : end;
    if (tokens.isEmpty && !hardBreak) {
      EditorSpanEmitter.emit(
        text: text,
        start: start,
        end: end,
        style: contextStyle,
        baseColor: baseColor,
        ghosts: ghosts,
        out: out,
      );
      return false;
    }

    final markerStyle = reveal
        ? EditorSpanEmitter.dimStyle(contextStyle, baseColor)
        : EditorSpanEmitter.concealStyle(contextStyle);
    var styled = false;
    var plainFrom = start;
    for (final token in tokens) {
      if (plainFrom < token.start) {
        EditorSpanEmitter.emit(
          text: text,
          start: plainFrom,
          end: token.start,
          style: contextStyle,
          baseColor: baseColor,
          ghosts: ghosts,
          out: out,
        );
      }
      plainFrom = token.end;
      switch (token) {
        case InlineGhost():
          // [EditorSpanEmitter.emit] already splits ghosts out of any
          // range; a ghost token just marks where one is, and styles
          // nothing.
          EditorSpanEmitter.emit(
            text: text,
            start: token.start,
            end: token.end,
            style: contextStyle,
            baseColor: baseColor,
            ghosts: ghosts,
            out: out,
          );
        case InlineEscape():
          // The escaped punctuation renders literally with the `\`
          // concealed off-caret, dimmed on reveal. Never inside a ghost
          // by the grammar, so no ghost split is needed here.
          out.add(TextSpan(text: r'\', style: markerStyle));
          out.add(
            TextSpan(
              text: text.substring(token.charStart, token.end),
              style: contextStyle,
            ),
          );
          styled = true;
        case InlineEntity():
          // The decoded character stands in for the `&` 1:1 off-caret
          // and the rest of the entity is concealed; on reveal the whole
          // source reads dimmed, like any other construct's chrome.
          // Entities hold no ghost or atom, so no split is needed.
          out.add(
            reveal
                ? TextSpan(text: '&', style: markerStyle)
                : TextSpan(text: token.decoded, style: contextStyle),
          );
          EditorSpanEmitter.emitChrome(
            text,
            token.start + 1,
            token.end,
            markerStyle,
            out,
          );
          styled = true;
        case InlineComment():
          // A comment is chrome from `%%` to `%%`: concealed whole
          // off-caret, dimmed on reveal. The grammar never lets one hold
          // a ghost, so no split is needed.
          EditorSpanEmitter.emitChrome(
            text,
            token.start,
            token.end,
            markerStyle,
            out,
          );
          styled = true;
        case InlineCode():
          // Code spans are literal all the way down: no recursion, and
          // the chip is painted at the emit site (CodeDecoratedTextSpan)
          // rather than as a per-glyph background.
          EditorSpanEmitter.emitChrome(
            text,
            token.start,
            token.innerStart,
            markerStyle,
            out,
          );
          EditorSpanEmitter.emit(
            text: text,
            start: token.innerStart,
            end: token.innerEnd,
            style: codeStyle(contextStyle),
            baseColor: baseColor,
            ghosts: ghosts,
            out: out,
            decoration: codeDecoration(contextStyle, baseColor),
            ghostStyle: contextStyle,
          );
          EditorSpanEmitter.emitChrome(
            text,
            token.innerEnd,
            token.end,
            markerStyle,
            out,
          );
          styled = true;
        case InlineLink():
          // A link tints and underlines its text with `[` and `](url)`
          // concealed. An image is never loaded inline (owner decision),
          // so its `!` becomes the picture glyph 1:1 off-caret, the same
          // chrome is concealed, and the alt text reads dimmed as the
          // image's caption.
          final isImage = token.isImage;
          if (isImage) _emitImageBang(reveal, contextStyle, context, out);
          EditorSpanEmitter.emit(
            text: text,
            start: isImage ? token.bracketStart : token.start,
            end: token.textStart,
            style: markerStyle,
            baseColor: baseColor,
            ghosts: ghosts,
            out: out,
          );
          append(
            text: text,
            start: token.textStart,
            end: token.textEnd,
            contextStyle: isImage
                ? EditorSpanEmitter.dimStyle(contextStyle, baseColor)
                : _linkStyle(contextStyle, primary),
            context: context,
            palette: palette,
            reveal: reveal,
            ghosts: ghosts,
            out: out,
            depth: depth + 1,
          );
          EditorSpanEmitter.emit(
            text: text,
            start: token.textEnd,
            end: token.end,
            style: markerStyle,
            baseColor: baseColor,
            ghosts: ghosts,
            out: out,
          );
          styled = true;
        case InlineWikiLink():
          // `[[` and `]]` are concealed off-caret and dimmed on reveal,
          // exactly like a `[text](url)` link's brackets. The markers go
          // through [EditorSpanEmitter.emitChrome] because the grammar
          // admits no atom inside a wiki link — no ghost, escape or code
          // span may open there — so no run can ever split them.
          //
          // The title still goes through the ghost-aware
          // [EditorSpanEmitter.emit]: it is content, not chrome, and the
          // debug code-unit inventory that emit runs is exactly the net
          // a future grammar change would have to trip.
          //
          // It is emitted, never recursed into — the title is literal, so
          // a `#tag` or `*run*` in a note name is part of the name — and
          // takes the link *text* style so the two link forms read the
          // same on the line.
          //
          // An alias is shown in the title's place: the title and the
          // `|` join the concealed chrome, so the line reads the alias
          // while a tap still opens the title. An embed's `!` is the
          // image's picture glyph.
          if (token.isEmbed) {
            _emitImageBang(reveal, contextStyle, context, out);
          }
          EditorSpanEmitter.emitChrome(
            text,
            token.bracketStart,
            token.displayStart,
            markerStyle,
            out,
          );
          EditorSpanEmitter.emit(
            text: text,
            start: token.displayStart,
            end: token.displayEnd,
            style: _linkStyle(contextStyle, primary),
            baseColor: baseColor,
            ghosts: ghosts,
            out: out,
          );
          EditorSpanEmitter.emitChrome(
            text,
            token.displayEnd,
            token.end,
            markerStyle,
            out,
          );
          styled = true;
        case InlineAutolink():
          // `<` and `>` are concealed like a link's brackets and the
          // inside reads in the link style. Chrome via
          // [EditorSpanEmitter.emitChrome] for the wiki link's reason:
          // no atom may open inside the construct.
          EditorSpanEmitter.emitChrome(
            text,
            token.start,
            token.innerStart,
            markerStyle,
            out,
          );
          EditorSpanEmitter.emit(
            text: text,
            start: token.innerStart,
            end: token.innerEnd,
            style: _linkStyle(contextStyle, primary),
            baseColor: baseColor,
            ghosts: ghosts,
            out: out,
          );
          EditorSpanEmitter.emitChrome(
            text,
            token.innerEnd,
            token.end,
            markerStyle,
            out,
          );
          styled = true;
        case InlineColor():
          // `{name:` and `}` are concealed (transparent + ~0 size) so
          // the line keeps every source code unit.
          EditorSpanEmitter.emitChrome(
            text,
            token.start,
            token.innerStart,
            markerStyle,
            out,
          );
          append(
            text: text,
            start: token.innerStart,
            end: token.innerEnd,
            contextStyle: contextStyle.copyWith(
              color: token.spec.text(dark: context.isDark),
            ),
            context: context,
            palette: palette,
            reveal: reveal,
            ghosts: ghosts,
            out: out,
            depth: depth + 1,
          );
          EditorSpanEmitter.emitChrome(
            text,
            token.innerEnd,
            token.end,
            markerStyle,
            out,
          );
          styled = true;
        case InlineTag():
          EditorSpanEmitter.emit(
            text: text,
            start: token.start,
            end: token.end,
            style: contextStyle.copyWith(
              color: primary,
              fontWeight: FontWeight.w600,
            ),
            baseColor: baseColor,
            ghosts: ghosts,
            out: out,
            decoration: _tagDecoration(contextStyle, primary),
          );
          styled = true;
        case InlineUrl():
          EditorSpanEmitter.emit(
            text: text,
            start: token.start,
            end: token.end,
            style: _linkStyle(contextStyle, primary),
            baseColor: baseColor,
            ghosts: ghosts,
            out: out,
          );
          styled = true;
        case InlineEmphasis():
          EditorSpanEmitter.emitChrome(
            text,
            token.start,
            token.innerStart,
            markerStyle,
            out,
          );
          // `==name:text==` tints the highlight and conceals the
          // `name:` prefix as chrome alongside the `==` markers; an
          // unresolved name never reaches here (the tokenizer leaves it
          // as content) so nothing is ever silently eaten.
          final TextStyle runStyle;
          if (token.contentStart > token.innerStart) {
            EditorSpanEmitter.emitChrome(
              text,
              token.innerStart,
              token.contentStart,
              markerStyle,
              out,
            );
            runStyle = contextStyle.copyWith(
              backgroundColor: token.tintSpec!.highlight(dark: context.isDark),
            );
          } else {
            runStyle = _runStyle(contextStyle, token.kind, context.isDark);
          }
          append(
            text: text,
            start: token.contentStart,
            end: token.innerEnd,
            contextStyle: runStyle,
            context: context,
            palette: palette,
            reveal: reveal,
            ghosts: ghosts,
            out: out,
            depth: depth + 1,
          );
          EditorSpanEmitter.emitChrome(
            text,
            token.innerEnd,
            token.end,
            markerStyle,
            out,
          );
          styled = true;
      }
    }
    if (plainFrom < contentEnd) {
      EditorSpanEmitter.emit(
        text: text,
        start: plainFrom,
        end: contentEnd,
        style: contextStyle,
        baseColor: baseColor,
        ghosts: ghosts,
        out: out,
      );
    }
    if (hardBreak) {
      // The `\` of a hard break is chrome like an escape's: concealed
      // off-caret, dimmed on reveal.
      out.add(TextSpan(text: r'\', style: markerStyle));
      styled = true;
    }
    return styled;
  }

  /// The `!` leading an image or an embed: the picture glyph off-caret,
  /// the raw `!` dimmed on reveal — one code unit either way. The
  /// grammar never starts a token inside a ghost, so no split is needed.
  static void _emitImageBang(
    bool reveal,
    TextStyle contextStyle,
    EditorRenderContext context,
    List<InlineSpan> out,
  ) {
    out.add(
      TextSpan(
        text: reveal ? '!' : MarkdownLinkPatterns.imageGlyph,
        style: EditorSpanEmitter.dimStyle(contextStyle, context.baseColor),
      ),
    );
  }

  static TextStyle _linkStyle(TextStyle context, Color primary) =>
      context.copyWith(
        color: primary,
        decoration: TextDecoration.underline,
        decorationColor: primary,
      );

  /// The style a matched delimiter pair applies to its content. An
  /// untinted `==highlight==` keeps the legacy amber, which is what the
  /// palette's `yellow` preset resolves to; a tinted one never reaches
  /// here (the caller applies the resolved highlight instead).
  static TextStyle _runStyle(
    TextStyle context,
    InlineEmphasisKind kind,
    bool isDark,
  ) => switch (kind) {
    InlineEmphasisKind.boldItalic => context.copyWith(
      fontWeight: FontWeight.bold,
      fontStyle: FontStyle.italic,
    ),
    InlineEmphasisKind.bold => context.copyWith(fontWeight: FontWeight.bold),
    InlineEmphasisKind.italic => context.copyWith(fontStyle: FontStyle.italic),
    InlineEmphasisKind.strikethrough => context.copyWith(
      decoration: TextDecoration.lineThrough,
      decorationColor: context.color,
    ),
    InlineEmphasisKind.highlight => context.copyWith(
      backgroundColor: isDark
          ? MarkdownConstants.markBackgroundDark
          : MarkdownConstants.markBackgroundLight,
    ),
  };

  /// Stadium pill behind a `#tag` run. Radius past half the chip height
  /// clamps to a stadium; the vertical inset trims the strut-height box
  /// to ~1.06em so pills read uniform at every editor font size.
  static CodeTextDecoration _tagDecoration(TextStyle context, Color primary) {
    final size = context.fontSize ?? 16.0;
    return CodeTextDecoration(
      color: primary.withValues(
        alpha: MarkdownConstants.editorChipBackgroundAlpha,
      ),
      radius: size,
      horizontalPadding: size * 0.15,
      verticalInset: size * 0.22,
    );
  }

  /// The style code renders in — inline `` `code` `` content and the
  /// lines of a ``` fence: the surrounding style in monospace at
  /// [MarkdownConstants.inlineCodeScale], the font and factor the preview
  /// applies, so code reads as code on both surfaces.
  ///
  /// Safe only under a base-size root: the fork builds every paragraph
  /// with a `StrutStyle(forceStrutHeight: true)` derived from the
  /// **root** span's fontSize and the base family, so a caller keeps its line's
  /// root at the line style and passes this style to children — a
  /// smaller monospace child then cannot change the line's height, and
  /// reveal states differ in nothing but the markers.
  static TextStyle codeStyle(TextStyle context) => context.copyWith(
    fontFamily: 'monospace',
    fontSize: (context.fontSize ?? 16.0) * MarkdownConstants.inlineCodeScale,
  );

  /// Rounded chip behind code content (inline markers stay outside the
  /// chip). Its geometry comes from the *context* size, not the scaled
  /// code size, so the pill keeps the height of the line's text.
  static CodeTextDecoration codeDecoration(TextStyle context, Color baseColor) {
    final size = context.fontSize ?? 16.0;
    return CodeTextDecoration(
      color: baseColor.withValues(alpha: _codeBackgroundAlpha),
      radius: size * 0.25,
      horizontalPadding: size * 0.1,
      verticalInset: size * 0.16,
    );
  }
}
