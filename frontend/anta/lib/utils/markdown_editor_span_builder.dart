import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import '../constants/markdown_constants.dart';
import 'editor_render_context.dart';
import 'ghost_text.dart';
import 'markdown_callout_syntax.dart';
import 'markdown_chunker.dart';
import 'markdown_color_syntax.dart';
import 'markdown_editor_emitter.dart';
import 'markdown_editor_inline_emitter.dart';
import 'markdown_editor_line_index.dart';
import 'markdown_editor_money_row.dart';
import 'markdown_editor_paint_spans.dart';
import 'markdown_editor_span_cache.dart';
import 'markdown_inline_grammar.dart';
import 'markdown_line_shape.dart';
import 'markdown_list_syntax.dart';
import 'markdown_money_syntax.dart';
import 'money_display_config.dart';

/// Live markdown rendering for the re_editor text mode (the "live
/// markdown rendering" editor setting, on by default).
///
/// This library owns the renderer's entry point and its line shapes —
/// [build]'s routing, the header / quote / rule / table / list-item /
/// fence branches, and the three positional predicates (fence role,
/// callout role, indeterminate task) it reads off
/// [MarkdownEditorLineIndex]. The rest
/// of the renderer lives beside it, one responsibility per library:
/// `editor_render_context.dart` carries the theme-derived values
/// ([EditorRenderContext]) so nothing here touches a `BuildContext`;
/// `markdown_editor_span_cache.dart` owns the two span memos, the money
/// parse memo and the generation key; `markdown_editor_emitter.dart`
/// turns a source range into leaves (ghost split, conceal/dim styles,
/// the debug code-unit inventory assert);
/// `markdown_editor_inline_emitter.dart` emits
/// [MarkdownInlineGrammar] tokens and owns the inline styles;
/// `markdown_editor_money_row.dart` builds the money-ledger row; and
/// `markdown_editor_paint_spans.dart` holds the custom-painted
/// placeholder runs (money chip, task checkbox, callout icon, bullet
/// square). Callers import this file alone.
///
/// Restyles one line at a time: headers at the preview's scale factors
/// (the re_editor fork gives a line whose root span sets a non-base
/// fontSize its own line height), bullets as the depth's
/// [MarkdownListSyntax.bulletGlyph] (`•` / `◦` / `▪`, cycling every
/// three levels; the `▪` painted as an [EditorBulletSquareSpan]), task
/// boxes as
/// custom-painted placeholder marks (checked / unchecked / indeterminate
/// when a parent's subtree is partially complete),
/// every blockquote `>` as a `┃` bar — one bar per `>`, so `>> a` reads
/// `┃┃ a` — with the quoted content italic and dimmed in a plain quote
/// but plain (ambient style) inside a callout block, matching the
/// preview,
/// `| a | b |` table rows monospace with tinted pipes (delimiter rows
/// dimmed whole),
/// `---` rules as dimmed `─` runs, `#tag` tokens tinted (render-only),
/// and `**bold**` / `*italic*` / `__bold__` / `_italic_` / `~~strike~~` /
/// `==highlight==` / `` `code` `` runs styled inline (code content at
/// [MarkdownConstants.inlineCodeScale], the preview's factor — the
/// fork's strut comes from the root span, so the line keeps its height).
/// `[text](url)`
/// links show their text tinted and underlined with the brackets + URL
/// concealed (render-only — tapping places the caret and the line
/// reveals raw for editing); bare `http(s)://` / `www.` URLs tint in
/// place with nothing concealed. Backslash escapes render the escaped
/// punctuation literally with the `\` concealed. Every one of those
/// inline constructs is found by [MarkdownInlineGrammar] — the one
/// tokenizer the preview reads too — so this surface only decides how
/// to *emit* a token, never what a token is; the line's shape (heading,
/// horizontal rule) comes from [MarkdownLineShape] for the same reason.
/// Callout blocks (a `> [!TIP] title` lead plus every contiguous quote
/// line under it) tint their bars with the type's accent: the lead
/// paints the type's icon in place of the `[` with `!TYPE]` concealed
/// and its title in accent + bold, and every body line renders plain in
/// the block's colour. Code-fence delimiter lines render monospace and
/// dimmed, fence interiors monospace over the inline-code background.
/// H5/H6 stay at base size but blend toward the primary colour (H6
/// additionally muted) so they read as headings. Ghost `{{ … }}`
/// runs compose with all of it: their markers stay concealed and the
/// inner text renders dimmed in whatever style surrounds it. Lines
/// covered by the selection of a focused editor (or of an in-note find
/// session, see [bindRevealWhenUnfocused]) render their markdown
/// markers raw (dimmed) so editing never happens on concealed characters
/// — except a task's box, which stays painted until the caret enters its
/// marker.
///
/// Hard invariant (shared with the ghost-text builder): the returned
/// span always contains exactly the source line's UTF-16 code units —
/// markers are concealed or substituted 1:1, never inserted or removed —
/// so caret/selection offsets stay in sync with the model.
///
/// Performance model: everything is O(visible lines). Built spans are
/// memoized per line text in an LRU (cleared when the
/// [EditorRenderContext] generation changes), so steady-state scrolling
/// and typing rebuild only the edited line and the caret's reveal
/// lines; returning the identical span instance also keeps re_editor's
/// paragraph cache on its fast path. Positional state (fence roles,
/// callout roles, indeterminate task parents) lives in
/// [MarkdownEditorLineIndex],
/// recomputed lazily per CodeLines instance and resumed at the first
/// changed segment, so a keystroke rescans ~one segment instead of the
/// whole document.
class MarkdownEditorSpanBuilder {
  static const double _quoteContentAlpha = 0.8;

  // The [EditorSpanCache.quoteStyle] slots: a plain quote's content, the
  // revealed bars, a plain quote's bars, then one per callout type.
  static const int _quoteContentSlot = 0;
  static const int _quoteRevealedBarSlot = 1;
  static const int _quotePlainBarSlot = 2;
  static const int _quoteCalloutBarSlot = 3;

  static const double _ruleAlpha = 0.3;

  /// Alpha of a table row's `|` separators, tinted with the primary
  /// colour so the columns read as structure without competing with the
  /// cell text.
  static const double _tablePipeAlpha = 0.55;
  static const double _h56PrimaryBlend = 0.35;
  static const double _h6Alpha = 0.7;

  /// Lines longer than this render raw — matches the spirit of
  /// re_editor's maxLengthSingleLineRendering guard. Public so the
  /// wrapper's tap interception can refuse zones on lines that render
  /// raw for length.
  static const int maxStyledLineLength = 4096;

  CodeLineEditingController? _controller;

  /// Positional state (fence roles, callout roles, indeterminate task
  /// parents, money balances) lives
  /// in the shared incremental index: one fused rebuild per [CodeLines]
  /// change, resumed at the first changed segment instead of rescanning
  /// the whole document per keystroke.
  final MarkdownEditorLineIndex _lineIndex = MarkdownEditorLineIndex(
    maxScannedLineLength: maxStyledLineLength,
  );

  final EditorSpanCache _cache = EditorSpanCache();

  MoneyDisplayConfig _moneyConfig = MoneyDisplayConfig.disabled;

  MarkdownColorPalette _colorPalette = MarkdownColorPalette.presets;

  /// Money parses this builder actually made (memo misses only). Debug
  /// builds only. Test-only; nothing in the app reads it.
  @visibleForTesting
  int get debugMoneyParseCount => _cache.debugMoneyParseCount;

  void bind(CodeLineEditingController controller) {
    _controller = controller;
  }

  FocusNode? _focusNode;

  /// Binds the editor's focus node, so the caret line reveals only while
  /// the user is editing: a note opened at 0:0 must show its first line
  /// rendered, with a tappable box, not raw. `null` unbinds; an unbound
  /// builder treats the editor as focused, the behaviour before focus was
  /// an input.
  void bindFocus(FocusNode? node) {
    _focusNode = node;
  }

  ValueListenable<bool>? _revealWhenUnfocused;

  /// Binds the host's "reveal without focus" signal — the in-note find
  /// session. Find applies its match as the selection only while the
  /// editor is unfocused (the search field holds focus), so without this
  /// a match inside concealed syntax (a link's url) would highlight
  /// nothing visible. Read at layout like the focus node; `null` unbinds.
  void bindRevealWhenUnfocused(ValueListenable<bool>? listenable) {
    _revealWhenUnfocused = listenable;
  }

  /// Applies the resolved money display configuration as one
  /// value-equal object. Called by the page on note load and when the
  /// settings change; a change to any span-visible field invalidates
  /// the span memos and the line index's ledger, same lifecycle as a
  /// theme change. When disabled, `$` lines render as plain text — see
  /// the guard in [_buildLine] and the positional branch in [build].
  /// (Start-balance changes skip the memo clear: positional keys carry
  /// the value, and op rows don't show it.)
  void configureMoney(MoneyDisplayConfig config) {
    if (config.enabled != _moneyConfig.enabled ||
        config.currencySymbol != _moneyConfig.currencySymbol ||
        config.currencySuffix != _moneyConfig.currencySuffix) {
      _cache.clearSpanMemos();
    }
    _moneyConfig = config;
    _lineIndex.configureMoney(
      enabled: config.enabled,
      startCents: config.startCents,
    );
  }

  /// Applies the resolved colour palette for `{name:text}` runs and
  /// `==name:text==` highlights. Called by the page on note load and
  /// after returning from settings. A palette change invalidates the
  /// span memos — same lifecycle as a theme or money-config change —
  /// because cached spans hold already-resolved colours.
  ///
  /// Comparison is one string compare on the palette's persisted source
  /// (with an `identical` short-circuit), so re-applying an unchanged
  /// palette costs nothing and never clears a warm cache.
  void configureColors(MarkdownColorPalette palette) {
    if (palette == _colorPalette) return;
    _colorPalette = palette;
    _cache.clearSpanMemos();
  }

  /// Returns the restyled span for [codeLine], or `null` when this line
  /// is not handled (caller falls back to the ghost-text builder).
  ///
  /// [context] is the theme generation every span is built under; the
  /// caller resolves it once per generation and hands the same instance
  /// to every line, and adopting a different one drops both span memos.
  ///
  /// Guards the code-unit invariant for *every* line shape in debug
  /// builds — [EditorSpanEmitter.emit] checks the ranges it emits, but
  /// the money row, the list-marker runs, the quote bars, the table
  /// pipes, the chrome runs and the painted placeholder spans (money
  /// chip, task box, callout icon) never go through it. The check lives
  /// entirely inside an `assert`, so release builds pay nothing.
  TextSpan? build({
    required EditorRenderContext context,
    required int index,
    required CodeLine codeLine,
  }) {
    final span = _route(context: context, index: index, codeLine: codeLine);
    assert(
      span == null ||
          span.toPlainText(includePlaceholders: true).length ==
              codeLine.text.length,
      'code-unit invariant: build returned '
      '${span.toPlainText(includePlaceholders: true).length} units for a '
      '${codeLine.text.length}-unit line: ${codeLine.text}',
    );
    return span;
  }

  /// [build]'s routing, split out so the debug inventory assert can wrap
  /// every path at one place: positional shapes first — fence roles,
  /// callout membership, setext headings, money display rows,
  /// indeterminate task parents, in that order — then the text-keyed
  /// memo, then [_buildLine] for the
  /// line shapes themselves. The order is the precedence: a fence wins
  /// over everything (a `> [!TIP]` inside a fence is code), and a
  /// callout line is never a money or task row.
  TextSpan? _route({
    required EditorRenderContext context,
    required int index,
    required CodeLine codeLine,
  }) {
    final controller = _controller;
    if (controller == null) return null;
    final text = codeLine.text;
    if (text.isEmpty || text.length > maxStyledLineLength) return null;

    _cache.adoptContext(context);

    // Fence status is positional, not textual — fence lines are styled
    // straight from their role and never touch the text-keyed cache.
    final fenceRole = _fenceRoleAt(controller, index);
    if (fenceRole != MarkdownFenceRole.none) {
      final fenceKey = (
        switch (fenceRole) {
          MarkdownFenceRole.delimiter =>
            EditorSpanCache.positionalFenceDelimiter,
          // A front matter line renders exactly as a comment line does.
          MarkdownFenceRole.comment ||
          MarkdownFenceRole.frontMatter => EditorSpanCache.positionalComment,
          _ => EditorSpanCache.positionalFenceInterior,
        },
        0,
        text,
      );
      final cached = _cache.positional(fenceKey);
      if (cached != null) return cached;
      final span = _buildFenceLine(text: text, role: fenceRole, ctx: context);
      _cache.putPositional(fenceKey, span);
      return span;
    }

    final selection = controller.selection;
    // [revealsLine] in short-circuit order: the focus read walks the
    // focus tree, so only a covered line — one or two per pass — pays it.
    final reveal =
        selectionCoversLine(selection, index) &&
        revealEnabled(
          focused: _focusNode?.hasFocus ?? true,
          findActive: _revealWhenUnfocused?.value ?? false,
        );

    // A trailing `\` is a hard break only while a non-blank line follows
    // it — at the end of a block CommonMark keeps it as text — so such a
    // line's rendering reads its neighbour. Every memo below keys on the
    // answer, and a literal tail never reaches the text-keyed memo.
    final literalTail =
        text.codeUnitAt(text.length - 1) == _kBackslash &&
        !_nextLineContinues(controller.codeLines, index);
    final hardBreaks = !literalTail;

    final callout = _lineIndex.calloutAt(controller.codeLines, index);
    if (callout != 0) {
      if (reveal) {
        // The caret rides along for a quoted task's box, which stays
        // painted past its marker exactly as the tap policy reads it.
        return _buildLine(
          text: text,
          ctx: context,
          reveal: true,
          caretOffset: caretOffsetOn(selection, index),
          callout: callout,
          hardBreaks: hardBreaks,
        );
      }
      final calloutKey = (
        EditorSpanCache.positionalCallout,
        (callout << 1) | (literalTail ? 1 : 0),
        text,
      );
      final cached = _cache.positional(calloutKey);
      if (cached != null) return cached;
      final span = _buildLine(
        text: text,
        ctx: context,
        reveal: false,
        callout: callout,
        hardBreaks: hardBreaks,
      );
      if (span != null) {
        _cache.putPositional(calloutKey, span);
      }
      return span;
    }

    // A setext heading is positional both ways: the text line is a
    // heading only while an underline follows it, the underline one only
    // while such a text line precedes it. Both key the positional memo,
    // never the text-keyed one, so the same `---` stays a rule — and the
    // same text plain — anywhere else.
    final setext = _setextAt(controller, index, text);
    if (setext != 0) {
      final underline = setext < 0;
      final level = underline ? -setext : setext;
      if (reveal) {
        return _buildSetext(
          text: text,
          level: level,
          underline: underline,
          ctx: context,
          reveal: true,
        );
      }
      final setextKey = (
        underline
            ? EditorSpanCache.positionalSetextUnderline
            : EditorSpanCache.positionalSetextText,
        level,
        text,
      );
      final cached = _cache.positional(setextKey);
      if (cached != null) return cached;
      final span = _buildSetext(
        text: text,
        level: level,
        underline: underline,
        ctx: context,
        reveal: false,
      );
      _cache.putPositional(setextKey, span);
      return span;
    }

    // `$$` money totals, `$?` net-change, `$^` entry-diff, and `$~`
    // checkpoint-span lines display a value computed from every op line
    // above — positional state from the shared index — so they style
    // through the positional memo with the value folded into the key,
    // mirroring fences. A `$` value slot in the label makes any row
    // display a computed value, so those join the positional path too;
    // the rest of the op lines (`$+ …`) are purely textual and stay on
    // the text-keyed path below.
    //
    // Reveal lines show raw `$$` / `$?` / `$^` / `$~` and paint no chip,
    // but the row's accent (and with it the label's colour) still reads
    // off the balance — a negative total is red on both sides of a caret
    // move, and a `$!` with no target above it stays warning-tinted — so
    // the balance is resolved for the reveal path too. Only the memo is
    // skipped there: a reveal build is never cached.
    if (_moneyConfig.enabled && MarkdownMoneySyntax.leadsWithMoney(text)) {
      final money = _cache.parseMoney(text);
      if (money != null && MarkdownMoneySyntax.needsBalance(money)) {
        final balance =
            _lineIndex.moneyValueAt(controller.codeLines, index) ?? 0;
        if (reveal) {
          return _buildLine(
            text: text,
            ctx: context,
            reveal: true,
            money: money,
            moneyBalance: balance,
          );
        }
        final moneyKey = (EditorSpanCache.positionalMoney, balance, text);
        final cached = _cache.positional(moneyKey);
        if (cached != null) return cached;
        final span = _buildLine(
          text: text,
          ctx: context,
          reveal: false,
          money: money,
          moneyBalance: balance,
        );
        if (span != null) {
          _cache.putPositional(moneyKey, span);
        }
        return span;
      }
    }

    // Task-parent aggregate state is positional too (it depends on the
    // child lines), so indeterminate parents style through the
    // positional memo, mirroring fences. Reveal lines are never memoized
    // and resolve the facet on their own path below.
    if (!reveal && _isTaskIndeterminate(controller, index)) {
      final taskKey = (
        EditorSpanCache.positionalTaskIndeterminate,
        literalTail ? 1 : 0,
        text,
      );
      final cached = _cache.positional(taskKey);
      if (cached != null) return cached;
      final span = _buildLine(
        text: text,
        ctx: context,
        reveal: false,
        taskIndeterminate: true,
        hardBreaks: hardBreaks,
      );
      if (span != null) {
        _cache.putPositional(taskKey, span);
      }
      return span;
    }

    if (!reveal && literalTail) {
      final tailKey = (EditorSpanCache.positionalLiteralBackslash, 0, text);
      final cached = _cache.positional(tailKey);
      if (cached != null) {
        return identical(cached, EditorSpanCache.unhandled) ? null : cached;
      }
      final span = _buildLine(
        text: text,
        ctx: context,
        reveal: false,
        hardBreaks: false,
      );
      _cache.putPositional(tailKey, span ?? EditorSpanCache.unhandled);
      return span;
    }

    if (!reveal) {
      final cached = _cache.styled(text);
      if (cached != null) {
        return identical(cached, EditorSpanCache.unhandled) ? null : cached;
      }
      final span = _buildLine(text: text, ctx: context, reveal: false);
      _cache.putStyled(text, span);
      return span;
    }
    // A collapsed caret past a task's marker keeps the box painted (see
    // [taskMarkerRevealed]), so that box needs its aggregate state here
    // too; a full reveal draws no box and skips the facet.
    final caret = caretOffsetOn(selection, index);
    return _buildLine(
      text: text,
      ctx: context,
      reveal: true,
      caretOffset: caret,
      taskIndeterminate:
          caret != null && _isTaskIndeterminate(controller, index),
      hardBreaks: hardBreaks,
    );
  }

  TextSpan? _buildLine({
    required String text,
    required EditorRenderContext ctx,
    required bool reveal,
    int? caretOffset,
    bool taskIndeterminate = false,
    MoneyLineMatch? money,
    int moneyBalance = 0,
    int callout = 0,
    bool hardBreaks = true,
  }) {
    final ghosts = GhostText.mightContain(text)
        ? GhostText.findGhosts(text)
        : const <GhostMatch>[];

    // Money lines (`$+ 12.50 label`, `$$` total, optionally
    // header-prefixed) — grammar shared with the preview via
    // [MarkdownMoneySyntax]. Rows that display a computed value arrive
    // pre-parsed from the positional path with their balance in both
    // reveal states; op lines parse here (purely textual). A `#`-led
    // line that fails the money parse falls through to the header
    // branch.
    if (_moneyConfig.enabled && MarkdownMoneySyntax.leadsWithMoney(text)) {
      final m = money ?? _cache.parseMoney(text);
      if (m != null) {
        return EditorMoneyRowBuilder.build(
          text: text,
          m: m,
          context: ctx,
          config: _moneyConfig,
          palette: _colorPalette,
          reveal: reveal,
          ghosts: ghosts,
          balance: moneyBalance,
        );
      }
    }

    // Heading shape comes from [MarkdownLineShape] — the one predicate
    // the preview and the line-height calculator read — so leading
    // indent (a frequent leftover of list Enter-continuation) and a
    // bare `###` classify identically on every surface.
    final heading = MarkdownLineShape.headingAt(text);
    if (heading != null) {
      return _buildHeader(
        text: text,
        heading: heading,
        ctx: ctx,
        reveal: reveal,
        ghosts: ghosts,
      );
    }

    // Before the list gate: `- - -` leads with a bullet marker but is a
    // rule (the list grammar refuses it too, this keeps the route
    // obvious).
    if (MarkdownLineShape.isHorizontalRule(text)) {
      return _buildRule(text: text, ctx: ctx, reveal: reveal);
    }

    // [MarkdownListSyntax.scanListShape] is the allocation-free
    // companion of [MarkdownListSyntax.parse] and is documented to stay
    // in lockstep with its three regexes, so this gate never hides a
    // list line — it only spares every other line (the caret line
    // included, which is rebuilt on each keystroke and never memoized)
    // the regexes plus the content substring [_buildListItem] never
    // reads. `test/utils/markdown_list_syntax_test.dart` pins the
    // lockstep over a corpus.
    if (MarkdownListSyntax.scanListShape(text) >= 0) {
      final item = MarkdownListSyntax.parse(text);
      if (item != null) {
        return _buildListItem(
          text: text,
          item: item,
          ctx: ctx,
          reveal: reveal,
          caretOffset: caretOffset,
          ghosts: ghosts,
          indeterminate: taskIndeterminate,
          hardBreaks: hardBreaks,
        );
      }
    }

    if (MarkdownCalloutSyntax.isBlockquoteLine(text)) {
      return _buildQuote(
        text: text,
        ctx: ctx,
        reveal: reveal,
        caretOffset: caretOffset,
        ghosts: ghosts,
        callout: callout,
        hardBreaks: hardBreaks,
      );
    }

    if (_leadsWithPipe(text) && MarkdownLineShape.isTableRow(text)) {
      return _buildTableRow(
        text: text,
        ctx: ctx,
        reveal: reveal,
        ghosts: ghosts,
      );
    }

    final hasCandidates = MarkdownInlineGrammar.hasCandidates(text);
    if (!hasCandidates && ghosts.isEmpty) return null;
    final children = <InlineSpan>[];
    var styled = false;
    if (hasCandidates) {
      styled = EditorInlineEmitter.append(
        text: text,
        start: 0,
        end: text.length,
        contextStyle: ctx.style,
        context: ctx,
        palette: _colorPalette,
        reveal: reveal,
        ghosts: ghosts,
        out: children,
        depth: 0,
        hardBreaks: hardBreaks,
      );
    } else {
      EditorSpanEmitter.emit(
        text: text,
        start: 0,
        end: text.length,
        style: ctx.style,
        baseColor: ctx.baseColor,
        ghosts: ghosts,
        out: children,
      );
    }
    if (!styled && ghosts.isEmpty) return null;
    return TextSpan(style: ctx.style, children: children);
  }

  /// ATX heading, shaped by [MarkdownLineShape.headingAt]: the hashes
  /// and their separating space (`[hashStart, contentStart)` — empty
  /// content for a bare `###`) conceal as one chrome run, and the rest
  /// of the line renders inline at the level's scale.
  ///
  /// A heading inside a quote is read off the remainder past the `>` run:
  /// [heading]'s offsets are relative to [base] there, and [prefix]
  /// already holds the bars for `[0, base)`.
  TextSpan _buildHeader({
    required String text,
    required MarkdownHeadingMatch heading,
    required EditorRenderContext ctx,
    required bool reveal,
    required List<GhostMatch> ghosts,
    int base = 0,
    List<InlineSpan>? prefix,
  }) {
    final start = base + heading.hashStart;
    final headerStyle = _headingStyle(heading.level, ctx);
    // [start] is past any leading indent — kept visible (like list
    // indent) while the hashes + their space conceal, so an indented
    // header keeps its width and only the chrome disappears.
    final markerEnd = base + heading.contentStart;
    final contentEnd = base + heading.contentEnd;
    final chromeStyle = reveal
        ? EditorSpanEmitter.dimStyle(headerStyle, ctx.baseColor)
        : EditorSpanEmitter.concealStyle(headerStyle);
    final children = <InlineSpan>[
      ...?prefix,
      if (start > base)
        TextSpan(text: text.substring(base, start), style: headerStyle),
      TextSpan(text: text.substring(start, markerEnd), style: chromeStyle),
    ];
    EditorInlineEmitter.append(
      text: text,
      start: markerEnd,
      end: contentEnd,
      contextStyle: headerStyle,
      context: ctx,
      palette: _colorPalette,
      reveal: reveal,
      ghosts: ghosts,
      out: children,
      depth: 0,
      hardBreaks: false,
    );
    // A closing `##` (and the blanks around it) is chrome like the
    // leading hashes, so `## Week 3 ##` reads as `Week 3`.
    if (contentEnd < text.length) {
      children.add(
        TextSpan(text: text.substring(contentEnd), style: chromeStyle),
      );
    }
    // A quoted heading hangs past the bars like every other quote line
    // with content, in both reveal states, so its wrapped rows never
    // run under the bar.
    if (base > 0 && base < text.length) {
      return CodeHangingTextSpan(
        hangingChars: base,
        style: headerStyle,
        children: children,
      );
    }
    return TextSpan(style: headerStyle, children: children);
  }

  /// The style of a heading at [level], one scale for the ATX and the
  /// setext forms.
  TextStyle _headingStyle(int level, EditorRenderContext ctx) {
    final style = ctx.style;
    final baseSize = style.fontSize ?? 16.0;
    final headerStyle = style.copyWith(
      fontSize: baseSize * MarkdownConstants.editorHeaderScale(level),
      fontWeight: MarkdownConstants.headingWeight,
    );
    // H5/H6 keep the base size (sub-base line heights buy nothing in the
    // editor), so they distinguish themselves by colour instead: blended
    // toward primary, H6 additionally muted below H5.
    if (level < 5) return headerStyle;
    final blended = Color.lerp(ctx.baseColor, ctx.primary, _h56PrimaryBlend)!;
    return headerStyle.copyWith(
      color: level == 5 ? blended : blended.withValues(alpha: _h6Alpha),
    );
  }

  TextSpan _buildSetext({
    required String text,
    required int level,
    required bool underline,
    required EditorRenderContext ctx,
    required bool reveal,
  }) => underline
      ? _buildSetextUnderline(text: text, ctx: ctx, reveal: reveal)
      : _buildSetextText(text: text, level: level, ctx: ctx, reveal: reveal);

  /// A setext heading's text line: the whole line, indent included, at
  /// [level]'s scale with nothing concealed — its chrome is the next
  /// line — and no hard break, as on every heading.
  TextSpan _buildSetextText({
    required String text,
    required int level,
    required EditorRenderContext ctx,
    required bool reveal,
  }) {
    final ghosts = GhostText.mightContain(text)
        ? GhostText.findGhosts(text)
        : const <GhostMatch>[];
    final headerStyle = _headingStyle(level, ctx);
    final children = <InlineSpan>[];
    EditorInlineEmitter.append(
      text: text,
      start: 0,
      end: text.length,
      contextStyle: headerStyle,
      context: ctx,
      palette: _colorPalette,
      reveal: reveal,
      ghosts: ghosts,
      out: children,
      depth: 0,
      hardBreaks: false,
    );
    return TextSpan(style: headerStyle, children: children);
  }

  /// A setext underline: its `=` / `-` run substituted 1:1 with `─` and
  /// dimmed like a rule, at the base size, the indent and trailing blanks
  /// as typed. Never concealed, so the line keeps its height and its
  /// place under the caret; on reveal the raw markers show dimmed.
  TextSpan _buildSetextUnderline({
    required String text,
    required EditorRenderContext ctx,
    required bool reveal,
  }) {
    final style = ctx.style;
    if (reveal) {
      return TextSpan(
        style: style,
        children: [
          TextSpan(
            text: text,
            style: EditorSpanEmitter.dimStyle(style, ctx.baseColor),
          ),
        ],
      );
    }
    final marker = text.trimLeft().codeUnitAt(0);
    final units = List<int>.generate(text.length, (i) {
      final unit = text.codeUnitAt(i);
      return unit == marker ? 0x2500 : unit;
    });
    return TextSpan(
      style: style,
      children: [
        TextSpan(
          text: String.fromCharCodes(units),
          style: style.copyWith(
            color: ctx.baseColor.withValues(alpha: _ruleAlpha),
          ),
        ),
      ],
    );
  }

  /// The setext role of the line at [index]: the level as a negative
  /// number for an underline whose previous line is a setext text line
  /// outside any fence or comment, the level for a text line an
  /// underline follows, `0` otherwise. Both directions read the
  /// neighbour from [controller] — the line index stays forward-only.
  int _setextAt(CodeLineEditingController controller, int index, String text) {
    final lines = controller.codeLines;
    final own = MarkdownLineShape.setextUnderlineLevel(text);
    if (own != 0) {
      if (index == 0) return 0;
      final previous = lines[index - 1].text;
      return previous.length <= maxStyledLineLength &&
              MarkdownLineShape.isSetextTextLine(previous) &&
              _fenceRoleAt(controller, index - 1) == MarkdownFenceRole.none
          ? -own
          : 0;
    }
    if (index + 1 >= lines.length) return 0;
    final next = lines[index + 1].text;
    if (next.length > maxStyledLineLength) return 0;
    return MarkdownLineShape.setextLevelOf(text, next);
  }

  /// Blockquote and callout lines, shaped by
  /// [MarkdownCalloutSyntax.quoteMarkers]: every `>` is substituted 1:1
  /// with a `┃` bar (both a single code unit), so `>> a` reads `┃┃ a`
  /// and a depth-3 quote shows three bars. The single spaces between
  /// markers and the indent before them stay as source.
  ///
  /// [callout] is the packed role + type from
  /// [MarkdownEditorLineIndex.calloutAt] (`0` for a plain quote), which
  /// is what makes the three treatments positional rather than textual:
  ///
  ///   * **plain quote** — grey bars, content italic and dimmed;
  ///   * **callout lead** (`> [!TIP] title`) — bars in the type's accent
  ///     (palette shared with the preview via
  ///     [MarkdownConstants.calloutAccent]); off-caret the `[` becomes an
  ///     [EditorCalloutIconSpan] painting the type's icon and `!TYPE]`
  ///     conceals beside it, on reveal the whole `[!TYPE]` token shows
  ///     tinted so it stays readable while editing; the title renders
  ///     accent + bold, matching the preview's header. With no title the
  ///     type word is the title, title-cased over its own units; a fold
  ///     marker (`]-`, `]+`) conceals with the token (dimmed on reveal);
  ///   * **callout body** — bars in the *block's* accent and content in
  ///     the ambient style (not italic, not dimmed — preview parity). A
  ///     textually lead-shaped body line (`> [!NOTE]` under an open
  ///     block) is body text: no icon, no token tint.
  ///
  /// A heading or a list item past the `>` run (`> # Week`, `> - [ ] a`)
  /// renders as it would at the line start, behind the bars.
  ///
  /// On reveal the raw `>` shows dimmed; line height never changes. The
  /// icon is sized off the line's own font size and clamped under the
  /// line box exactly like the task checkbox. A line with content returns
  /// a [CodeHangingTextSpan] split at the content start, so its wrapped
  /// rows sit under the text instead of under the bars.
  ///
  /// The shapeless branch is unreachable by the grammar's own contract —
  /// [MarkdownCalloutSyntax.quoteMarkers] returns a shape for every line
  /// [MarkdownCalloutSyntax.isBlockquoteLine] accepts, and that predicate
  /// is what routes a line here. It is kept so a future break of that
  /// contract degrades to a plain line instead of throwing on a null.
  TextSpan _buildQuote({
    required String text,
    required EditorRenderContext ctx,
    required bool reveal,
    required List<GhostMatch> ghosts,
    int? caretOffset,
    int callout = 0,
    bool hardBreaks = true,
  }) {
    final style = ctx.style;
    final role = MarkdownEditorLineIndex.calloutRoleOf(callout);
    final blockType = MarkdownEditorLineIndex.calloutTypeOf(callout);
    final blockAccent = blockType == null
        ? null
        : MarkdownConstants.calloutAccent(blockType, dark: ctx.isDark);
    final children = <InlineSpan>[];
    final shape = MarkdownCalloutSyntax.quoteMarkers(text);
    final contentStyle = blockAccent == null
        ? _cache.quoteStyle(ctx, _quoteContentSlot) ??
              _cache.putQuoteStyle(
                _quoteContentSlot,
                style.copyWith(
                  fontStyle: FontStyle.italic,
                  color: ctx.baseColor.withValues(alpha: _quoteContentAlpha),
                ),
              )
        : style;
    if (shape == null) {
      EditorInlineEmitter.append(
        text: text,
        start: 0,
        end: text.length,
        contextStyle: contentStyle,
        context: ctx,
        palette: _colorPalette,
        reveal: reveal,
        ghosts: ghosts,
        out: children,
        depth: 0,
        hardBreaks: hardBreaks,
      );
      return TextSpan(style: style, children: children);
    }

    // The bars sit inside a quoted heading's root span, so a weight left
    // null would inherit the heading's; pinned, they keep the bar style
    // the preview draws.
    final barGround = _cache.quoteBarGround(ctx);
    final int barSlot = reveal
        ? _quoteRevealedBarSlot
        : blockType == null
        ? _quotePlainBarSlot
        : _quoteCalloutBarSlot + blockType.index;
    _emitQuoteBars(
      text: text,
      shape: shape,
      style: barGround,
      barStyle:
          _cache.quoteStyle(ctx, barSlot) ??
          _cache.putQuoteStyle(
            barSlot,
            reveal
                ? EditorSpanEmitter.dimStyle(barGround, ctx.baseColor)
                : barGround.copyWith(
                    color:
                        blockAccent ??
                        (ctx.isDark
                            ? Colors.grey.shade700
                            : Colors.grey.shade300),
                    fontWeight: blockAccent == null ? null : FontWeight.bold,
                  ),
          ),
      context: ctx,
      boldBars: blockAccent != null,
      reveal: reveal,
      out: children,
    );

    var contentStart = shape.contentStart;
    var probe = contentStart;
    while (probe < text.length && text.codeUnitAt(probe) == 0x20) {
      probe++;
    }
    // Only the block's lead line reads a token: a `[!x]` on a body line
    // is body text, not a second header in a foreign accent.
    final lead =
        role == MarkdownCalloutRole.lead &&
            probe < text.length &&
            text.codeUnitAt(probe) == 0x5B
        ? MarkdownCalloutSyntax.parseLead(text)
        : null;
    // Late, so a quote line without a lead never builds it.
    late final titleStyle = style.copyWith(
      color: blockAccent,
      fontWeight: FontWeight.bold,
    );
    if (lead != null) {
      final tokenAccent = MarkdownConstants.calloutAccent(
        lead.type,
        dark: ctx.isDark,
      );
      if (lead.tokenStart > contentStart) {
        children.add(
          TextSpan(
            text: text.substring(contentStart, lead.tokenStart),
            style: style,
          ),
        );
      }
      if (!reveal) {
        final baseSize = style.fontSize ?? 16.0;
        final lineBox =
            baseSize * (style.height ?? MarkdownConstants.lineHeight);
        var side = baseSize;
        if (side > lineBox * 0.85) side = lineBox * 0.85;
        children.add(
          EditorCalloutIconSpan(
            side: side,
            icon: MarkdownConstants.calloutIcon(lead.type),
            accent: tokenAccent,
            gap: lead.title.isEmpty
                ? side * MarkdownConstants.editorCalloutLabelGapScale
                : 0,
          ),
        );
        final conceal = EditorSpanEmitter.concealStyle(style);
        if (lead.title.isEmpty) {
          // No title: the type word itself is the title, painted over
          // its own units title-cased (`WARNING` → `Warning`), with the
          // `!`, the `]` and a fold marker concealed around it.
          final labelEnd = lead.labelStart + lead.label.length;
          children
            ..add(
              TextSpan(
                text: text.substring(lead.tokenStart + 1, lead.labelStart),
                style: conceal,
              ),
            )
            ..add(TextSpan(text: lead.label, style: titleStyle))
            ..add(
              TextSpan(
                text: text.substring(labelEnd, lead.chromeEnd),
                style: conceal,
              ),
            );
        } else {
          children.add(
            TextSpan(
              text: text.substring(lead.tokenStart + 1, lead.chromeEnd),
              style: conceal,
            ),
          );
        }
      } else {
        children.add(
          TextSpan(
            text: text.substring(lead.tokenStart, lead.tokenEnd),
            style: style.copyWith(
              color: tokenAccent,
              fontWeight: FontWeight.w600,
            ),
          ),
        );
        if (lead.chromeEnd > lead.tokenEnd) {
          children.add(
            TextSpan(
              text: text.substring(lead.tokenEnd, lead.chromeEnd),
              style: EditorSpanEmitter.dimStyle(style, ctx.baseColor),
            ),
          );
        }
      }
      if (lead.titleStart > lead.chromeEnd) {
        children.add(
          TextSpan(
            text: text.substring(lead.chromeEnd, lead.titleStart),
            style: style,
          ),
        );
      }
      contentStart = lead.titleStart;
    } else if (contentStart < text.length) {
      // A heading or a list item inside the quote is read off the
      // remainder past the `>` run and drawn as at the line start, every
      // offset shifted by that run; a quoted task's box is never
      // indeterminate (the task index reads unquoted lines only).
      final rest = text.substring(contentStart);
      final heading = MarkdownLineShape.headingAt(rest);
      if (heading != null) {
        return _buildHeader(
          text: text,
          heading: heading,
          ctx: ctx,
          reveal: reveal,
          ghosts: ghosts,
          base: contentStart,
          prefix: children,
        );
      }
      final quoted = MarkdownCalloutSyntax.quotedListItem(text, shape: shape);
      if (quoted != null) {
        // A tab separating the last `>` from the item is outside it.
        if (quoted.base > contentStart) {
          children.add(
            TextSpan(
              text: text.substring(contentStart, quoted.base),
              style: contentStyle,
            ),
          );
        }
        return _buildListItem(
          text: text,
          item: quoted.item,
          ctx: ctx,
          reveal: reveal,
          caretOffset: caretOffset,
          ghosts: ghosts,
          hardBreaks: hardBreaks,
          base: quoted.base,
          prefix: children,
          itemStyle: contentStyle,
        );
      }
    }
    if (contentStart < text.length) {
      EditorInlineEmitter.append(
        text: text,
        start: contentStart,
        end: text.length,
        contextStyle: lead != null ? titleStyle : contentStyle,
        context: ctx,
        palette: _colorPalette,
        reveal: reveal,
        ghosts: ghosts,
        out: children,
        depth: 0,
        hardBreaks: hardBreaks && lead == null,
      );
    }
    // Like a list item, a quote or callout line with content hangs its
    // wrapped rows at the content start, past the bars, in both reveal
    // states; the split falls after the bars' blank, a word boundary.
    if (shape.contentStart < text.length) {
      return CodeHangingTextSpan(
        hangingChars: shape.contentStart,
        style: style,
        children: children,
      );
    }
    return TextSpan(style: style, children: children);
  }

  /// A quote line's indent and `>` markers: the indent stays as source,
  /// every `>` substitutes 1:1 with `┃` (raw and dimmed on reveal), and
  /// the single space each marker may carry stays visible between the
  /// bars. Emits exactly `[0, shape.contentStart)`.
  ///
  /// The bars ([boldBars] for a callout) and the raw `>`s differ in
  /// advance — about 4 dp on a phone, whose bar comes from a wider
  /// fallback face — which moved the content on caret entry. As
  /// [EditorSpanEmitter.bulletGap] does for a bullet, the gap after the
  /// last marker takes the run's whole difference as letter spacing in
  /// the narrower state, never negative, so the content x is one value in
  /// both. A run followed directly by content (`>a`) has no gap to carry
  /// it and is left as typed.
  static void _emitQuoteBars({
    required String text,
    required MarkdownQuoteShape shape,
    required TextStyle style,
    required TextStyle barStyle,
    required EditorRenderContext context,
    required bool boldBars,
    required bool reveal,
    required List<InlineSpan> out,
  }) {
    final offsets = shape.markerOffsets;
    if (offsets[0] > 0) {
      out.add(TextSpan(text: text.substring(0, offsets[0]), style: style));
    }
    for (var i = 0; i < shape.depth; i++) {
      out.add(TextSpan(text: reveal ? '>' : '┃', style: barStyle));
      final gapStart = offsets[i] + 1;
      final last = i + 1 == shape.depth;
      final gapEnd = last ? shape.contentStart : offsets[i + 1];
      if (gapEnd > gapStart) {
        var gapStyle = style;
        if (last) {
          final advances = context.quoteAdvances(style.fontStyle);
          final bar = boldBars ? advances.boldBar : advances.bar;
          final extra =
              shape.depth *
              (reveal ? bar - advances.marker : advances.marker - bar);
          if (extra > 0) {
            gapStyle = style.copyWith(
              letterSpacing:
                  (style.letterSpacing ?? 0.0) + extra / (gapEnd - gapStart),
            );
          }
        }
        out.add(
          TextSpan(text: text.substring(gapStart, gapEnd), style: gapStyle),
        );
      }
    }
  }

  /// Horizontal rule: every `-` / `*` / `_` and every blank between them
  /// is substituted 1:1 with `─` (one code unit each) and dimmed, so the
  /// glyphs read as one solid line. Base font size is kept — like H5/H6,
  /// a sub-base line height buys nothing in the editor. On reveal the
  /// raw markers show dimmed.
  TextSpan _buildRule({
    required String text,
    required EditorRenderContext ctx,
    required bool reveal,
  }) {
    // The scans below stop only on a marker, which the rule test
    // guarantees; without it a blank line would run them off the text.
    assert(MarkdownLineShape.isHorizontalRule(text), 'not a rule: $text');
    final style = ctx.style;
    if (reveal) {
      return TextSpan(
        style: style,
        children: [
          TextSpan(
            text: text,
            style: EditorSpanEmitter.dimStyle(style, ctx.baseColor),
          ),
        ],
      );
    }
    // The blanks between markers are substituted too, so a spaced
    // `- - -` reads as one solid line like the preview's; the indent
    // and any trailing blanks stay as typed.
    var first = 0;
    while (EditorSpanEmitter.isSpace(text.codeUnitAt(first))) {
      first++;
    }
    var last = text.length - 1;
    while (EditorSpanEmitter.isSpace(text.codeUnitAt(last))) {
      last--;
    }
    final units = List<int>.generate(text.length, (i) {
      return i >= first && i <= last ? 0x2500 : text.codeUnitAt(i);
    });
    return TextSpan(
      style: style,
      children: [
        TextSpan(
          text: String.fromCharCodes(units),
          style: style.copyWith(
            color: ctx.baseColor.withValues(alpha: _ruleAlpha),
          ),
        ),
      ],
    );
  }

  /// Whether the first non-blank code unit of [text] is a `|` — the
  /// allocation-free gate in front of [MarkdownLineShape.isTableRow]'s
  /// regex, mirroring the list branch's `scanListShape` gate.
  static bool _leadsWithPipe(String text) {
    final n = text.length;
    var i = 0;
    while (i < n && EditorSpanEmitter.isSpace(text.codeUnitAt(i))) {
      i++;
    }
    return i < n && text.codeUnitAt(i) == 0x7C;
  }

  /// Tables-lite: a `| a | b |` row renders monospace with its pipes
  /// tinted, so columns line up and the structure reads at a glance
  /// without the editor ever laying out a real table (which would need
  /// the neighbouring lines, and change the line's height).
  ///
  /// The pipes are tinted, never concealed or substituted. Cells carry
  /// inline runs (`**bold**`, tags, links, ghosts) through the shared
  /// emitter, whose markers conceal on an unrevealed line as they do
  /// anywhere else, so an unrevealed row memoizes by line text like any
  /// inline line and a revealed one bypasses the memo. A delimiter
  /// row (`| --- | :-: |`) is structure rather than content and renders
  /// dimmed as a whole, like a horizontal rule.
  ///
  /// The cells come from [MarkdownLineShape.nextTableCellPipe], the
  /// preview's and the plain text's splitter too. Ghosts win over the
  /// cell split, as they do everywhere else: a `|` inside a `{{ … }}`
  /// run is that ghost's content, so `| {{a|b}} |` is one cell —
  /// splitting it would hand the emitter a straddling range, which the
  /// inline grammar asserts against in debug and renders the ghost's
  /// markers twice in release. An escaped `\|` stays in its cell, where
  /// the emitter conceals the `\` like any escape, and the alias pipe of
  /// `[[Title|alias]]` stays in the link, which renders its alias.
  TextSpan _buildTableRow({
    required String text,
    required EditorRenderContext ctx,
    required bool reveal,
    required List<GhostMatch> ghosts,
  }) {
    final style = ctx.style;
    final mono = style.copyWith(fontFamily: 'monospace');
    final children = <InlineSpan>[];
    if (MarkdownLineShape.isTableSeparator(text)) {
      EditorSpanEmitter.emit(
        text: text,
        start: 0,
        end: text.length,
        style: mono.copyWith(
          color: ctx.baseColor.withValues(alpha: _ruleAlpha),
        ),
        baseColor: ctx.baseColor,
        ghosts: ghosts,
        out: children,
      );
      return TextSpan(style: style, children: children);
    }
    final pipeStyle = mono.copyWith(
      color: ctx.primary.withValues(alpha: _tablePipeAlpha),
    );
    var from = 0;
    var seenPipe = false;
    for (
      var i = MarkdownLineShape.nextTableCellPipe(text, 0, ghosts);
      i >= 0;
      i = MarkdownLineShape.nextTableCellPipe(text, i + 1, ghosts)
    ) {
      if (i > from) {
        if (seenPipe) {
          _emitTableCell(
            text: text,
            start: from,
            end: i,
            mono: mono,
            ctx: ctx,
            reveal: reveal,
            ghosts: ghosts,
            out: children,
          );
        } else {
          children.add(TextSpan(text: text.substring(from, i), style: style));
        }
      }
      children.add(TextSpan(text: '|', style: pipeStyle));
      seenPipe = true;
      from = i + 1;
    }
    if (from < text.length) {
      _emitTableCell(
        text: text,
        start: from,
        end: text.length,
        mono: mono,
        ctx: ctx,
        reveal: reveal,
        ghosts: ghosts,
        out: children,
      );
    }
    return TextSpan(style: style, children: children);
  }

  /// One table cell, `[start, end)`: inline runs through the shared
  /// emitter in the monospace cell style. A cell holding nothing but
  /// spacing skips the tokenizer — the commonest cell content in a
  /// hand-aligned table.
  void _emitTableCell({
    required String text,
    required int start,
    required int end,
    required TextStyle mono,
    required EditorRenderContext ctx,
    required bool reveal,
    required List<GhostMatch> ghosts,
    required List<InlineSpan> out,
  }) {
    var blank = true;
    for (var i = start; i < end; i++) {
      if (!EditorSpanEmitter.isSpace(text.codeUnitAt(i))) {
        blank = false;
        break;
      }
    }
    if (blank) {
      EditorSpanEmitter.emit(
        text: text,
        start: start,
        end: end,
        style: mono,
        baseColor: ctx.baseColor,
        ghosts: ghosts,
        out: out,
      );
      return;
    }
    EditorInlineEmitter.append(
      text: text,
      start: start,
      end: end,
      contextStyle: mono,
      context: ctx,
      palette: _colorPalette,
      reveal: reveal,
      ghosts: ghosts,
      out: out,
      depth: 0,
    );
  }

  /// A list item, bullet, ordered or task. Inside a quote [item] was read
  /// off the remainder past the `>` run ([MarkdownCalloutSyntax.quotedListItem]):
  /// its offsets are relative to [base], [prefix] already holds the bars
  /// for `[0, base)`, and [itemStyle] is the quote's content style.
  TextSpan _buildListItem({
    required String text,
    required MarkdownListItem item,
    required EditorRenderContext ctx,
    required bool reveal,
    required int? caretOffset,
    required List<GhostMatch> ghosts,
    bool indeterminate = false,
    bool hardBreaks = true,
    int base = 0,
    List<InlineSpan>? prefix,
    TextStyle? itemStyle,
  }) {
    final style = itemStyle ?? ctx.style;
    final baseColor = ctx.baseColor;
    final primary = ctx.primary;
    final children = prefix ?? <InlineSpan>[];
    EditorSpanEmitter.listIndent(
      indent: item.indent,
      style: style,
      context: ctx,
      startsLine: prefix == null,
      out: children,
    );
    var contentStyle = style;
    final indentEnd = base + item.indent.length;
    final contentStart = base + item.contentStart;

    switch (item.kind) {
      case MarkdownListKind.bullet:
        final markerEnd = indentEnd + item.marker.length;
        children.add(
          !reveal && EditorBulletSquareSpan.drawsLevel(item.level)
              ? EditorBulletSquareSpan(
                  advance: ctx.listAdvances(FontStyle.normal).glyph(item.level),
                  fontSize: style.fontSize ?? 16.0,
                  color: primary,
                )
              : TextSpan(
                  text: reveal
                      ? item.marker
                      : MarkdownListSyntax.bulletGlyph(item.level),
                  style: reveal
                      ? EditorSpanEmitter.dimStyle(style, baseColor)
                      // Upright even in a quote's italic, as the preview
                      // draws it.
                      : style.copyWith(
                          color: primary,
                          fontWeight: FontWeight.bold,
                          fontStyle: FontStyle.normal,
                        ),
                ),
        );
        EditorSpanEmitter.bulletGap(
          text: text,
          start: markerEnd,
          end: contentStart,
          style: style,
          context: ctx,
          marker: item.marker.codeUnitAt(0),
          level: item.level,
          reveal: reveal,
          out: children,
        );
      case MarkdownListKind.ordered:
        final markerEnd =
            indentEnd + item.marker.length + item.delimiter.length;
        children.add(
          TextSpan(
            text: '${item.marker}${item.delimiter}',
            // Upright in a quote's italic too, as the preview draws it.
            style: style.copyWith(
              color: primary,
              fontWeight: FontWeight.w600,
              fontStyle: FontStyle.normal,
            ),
          ),
        );
        if (markerEnd < contentStart) {
          children.add(
            TextSpan(
              text: text.substring(markerEnd, contentStart),
              style: style,
            ),
          );
        }
      case MarkdownListKind.task:
        final bracketStart = base + item.bracketStart;
        final boxEnd = bracketStart + 3;
        // Only the marker's own conceal state follows the caret: the
        // content after it reveals with the line either way.
        if (reveal &&
            taskMarkerRevealed(
              item,
              caretOffset == null ? null : caretOffset - base,
            )) {
          children.add(
            TextSpan(
              text: text.substring(indentEnd, boxEnd),
              style: EditorSpanEmitter.dimStyle(style, baseColor),
            ),
          );
        } else {
          children.add(
            TextSpan(
              text: text.substring(indentEnd, bracketStart),
              style: EditorSpanEmitter.concealStyle(style),
            ),
          );
          // The box substitutes 1:1 for the `[` code unit as a
          // placeholder run (fork's CodeInlinePaintSpan): custom-painted,
          // sized off the line's own font size, and centered on the line
          // box by the paragraph layout itself — no font-metric fudging.
          // Clamped under the strut height so the line never grows.
          final baseSize = style.fontSize ?? 16.0;
          final lineBox =
              baseSize * (style.height ?? MarkdownConstants.lineHeight);
          var side = baseSize * MarkdownConstants.editorCheckboxScale;
          if (side > lineBox * 0.85) side = lineBox * 0.85;
          children.add(
            EditorCheckboxSpan(
              side: side,
              // A custom state's own mark wins over the aggregate: the
              // index counts it as an open task, but a cancelled parent
              // must still read cancelled.
              visual: item.checked
                  ? EditorCheckboxVisual.checked
                  : item.state != ' '
                  ? EditorCheckboxVisual.custom
                  : indeterminate
                  ? EditorCheckboxVisual.indeterminate
                  : EditorCheckboxVisual.unchecked,
              accent: primary,
              border: baseColor.withValues(
                alpha: MarkdownConstants.uncheckedCheckboxOpacity,
              ),
              mark: ctx.onAccent,
              state: item.checked || item.state == ' ' ? '' : item.state,
            ),
          );
          children.add(
            TextSpan(
              text: text.substring(bracketStart + 1, boxEnd),
              style: EditorSpanEmitter.concealStyle(style),
            ),
          );
        }
        if (boxEnd < contentStart) {
          children.add(
            TextSpan(text: text.substring(boxEnd, contentStart), style: style),
          );
        }
        // A cancelled `[-]` reads like a done task; the other custom
        // states leave their content plain.
        if (item.checked || item.state == '-') {
          final checkedColor = baseColor.withValues(
            alpha: MarkdownConstants.checkedTextOpacity,
          );
          contentStyle = style.copyWith(
            color: checkedColor,
            decoration: TextDecoration.lineThrough,
            decorationColor: checkedColor,
          );
        }
    }

    if (contentStart < text.length) {
      EditorInlineEmitter.append(
        text: text,
        start: contentStart,
        end: text.length,
        contextStyle: contentStyle,
        context: ctx,
        palette: _colorPalette,
        reveal: reveal,
        ghosts: ghosts,
        out: children,
        depth: 0,
        hardBreaks: hardBreaks,
      );
      // Hanging indent: the fork lays out the marker prefix and the
      // content as two paragraphs, so soft-wrapped continuation lines
      // align under the content (Obsidian-style; a quote's bars are part
      // of the prefix). Code units and span order are untouched — this
      // only tags the root span.
      return CodeHangingTextSpan(
        hangingChars: contentStart,
        style: ctx.style,
        children: children,
      );
    }
    return TextSpan(style: ctx.style, children: children);
  }

  /// Code-fence lines mirror the preview's treatment: ``` delimiter
  /// lines dimmed, interior lines plain, both in the inline-code style
  /// ([EditorInlineEmitter.codeStyle], monospace at the code scale) over
  /// the inline-code chip. The root keeps the line style, so the strut —
  /// and the line's height — is the prose line's. The chip is the faint
  /// per-glyph ground, never a block background: an empty interior line
  /// has no glyphs to paint one behind, and inserting characters is
  /// forbidden. Nothing is concealed, so the styling holds on reveal
  /// lines too (same rule as tags), and ghosts compose on delimiter and
  /// interior lines alike.
  ///
  /// A `%%` block comment's lines — markers and body — render dimmed in
  /// the prose font in both reveal states: concealing a whole line would
  /// not make it vanish (its height stays), so dim is the honest reading
  /// of "hidden", and nothing differs between reveal states.
  TextSpan _buildFenceLine({
    required String text,
    required MarkdownFenceRole role,
    required EditorRenderContext ctx,
  }) {
    final style = ctx.style;
    final ghosts = GhostText.mightContain(text)
        ? GhostText.findGhosts(text)
        : const <GhostMatch>[];
    final lineStyle = switch (role) {
      MarkdownFenceRole.delimiter =>
        EditorInlineEmitter.codeStyle(style).copyWith(
          color: ctx.baseColor.withValues(
            alpha: MarkdownConstants.syntaxMarkerAlpha,
          ),
        ),
      MarkdownFenceRole.comment || MarkdownFenceRole.frontMatter =>
        EditorSpanEmitter.dimStyle(style, ctx.baseColor),
      _ => EditorInlineEmitter.codeStyle(style),
    };
    final children = <InlineSpan>[];
    EditorSpanEmitter.emit(
      text: text,
      start: 0,
      end: text.length,
      style: lineStyle,
      baseColor: ctx.baseColor,
      ghosts: ghosts,
      out: children,
      decoration:
          role == MarkdownFenceRole.comment ||
              role == MarkdownFenceRole.frontMatter
          ? null
          : EditorInlineEmitter.codeDecoration(style, ctx.baseColor),
    );
    return TextSpan(style: style, children: children);
  }

  /// Whether the selection covers (reveals) [index]. Public and static
  /// so the wrapper's tap interception uses the exact same reveal
  /// predicate as the rendering — the two must never disagree.
  static bool selectionCoversLine(CodeLineSelection selection, int index) {
    final a = selection.baseIndex;
    final b = selection.extentIndex;
    return a < b ? (index >= a && index <= b) : (index >= b && index <= a);
  }

  /// Whether [index] renders revealed: the selection covers it *and*
  /// [revealEnabled] holds. An unfocused editor still carries a selection
  /// (a note opens at 0:0, a restored position lands anywhere), and that
  /// line must not show raw markers nobody is editing. Shared with the
  /// wrapper's tap interception for the same reason as
  /// [selectionCoversLine].
  static bool revealsLine({
    required bool focused,
    bool findActive = false,
    required CodeLineSelection selection,
    required int index,
  }) =>
      selectionCoversLine(selection, index) &&
      revealEnabled(focused: focused, findActive: findActive);

  /// Whether a covered line may reveal at all: while the editor holds
  /// focus, or while an in-note find session is active — find selects its
  /// match only while the search field holds focus, and a match inside
  /// concealed syntax must still show.
  static bool revealEnabled({
    required bool focused,
    required bool findActive,
  }) => focused || findActive;

  /// The collapsed caret's offset when it sits on [index], else `null` —
  /// a range selection over the line, or a caret on another line. The
  /// input [taskMarkerRevealed] reads on a revealed line.
  static int? caretOffsetOn(CodeLineSelection selection, int index) =>
      selection.isCollapsed && selection.extentIndex == index
      ? selection.extentOffset
      : null;

  /// Whether a revealed task line shows its `- [ ]` marker raw. Only while
  /// the caret is inside the marker — `[indent, contentStart)`, where the
  /// next keystroke edits it — or a range selection covers the line;
  /// otherwise the box stays painted and tappable, so the item just typed
  /// can be ticked without leaving the line. Half-open on purpose: Enter
  /// leaves the caret at contentStart of a fresh `- [ ] `, and a closed
  /// range would draw that marker raw until the first letter painted the
  /// box, sliding the text left under the caret. The one predicate both
  /// the rendering and `EditorInputPolicy`'s box zone read.
  static bool taskMarkerRevealed(MarkdownListItem item, int? caretOffset) =>
      caretOffset == null ||
      (caretOffset >= item.indent.length && caretOffset < item.contentStart);

  /// Whether [index] is inside (or delimiting) a ``` code fence. Public
  /// so the wrapper's tap interception can refuse to treat fence text as
  /// a link or checkbox; rendering resolves roles via [_fenceRoleAt].
  bool lineInFence(int index) {
    final controller = _controller;
    if (controller == null) return false;
    return _fenceRoleAt(controller, index) != MarkdownFenceRole.none;
  }

  /// Whether [index] is a line *inside* a ``` code fence, excluding the
  /// two delimiter lines. Public alongside [lineInFence] so a caller that
  /// acts on fence bodies only — the delimiters still behave like
  /// markdown — does not have to reason about roles it cannot see.
  bool lineInFenceBody(int index) {
    final controller = _controller;
    if (controller == null) return false;
    return _fenceRoleAt(controller, index) == MarkdownFenceRole.interior;
  }

  /// The packed [MarkdownChunker.blockStateAfter] state the line at
  /// [index] is read in, from the shared index
  /// ([MarkdownEditorLineIndex.blockStateAt]): which fence, comment or
  /// front matter is open there. Public so a paste seeds its reflow with
  /// the editor's own reading of the lines above it.
  int blockStateAt(int index) {
    final controller = _controller;
    if (controller == null) return MarkdownChunker.outsideBlock;
    return _lineIndex.blockStateAt(controller.codeLines, index);
  }

  /// The heading the editor draws on the line at [index]: an ATX line's
  /// level, a setext text line's level, a setext underline's level
  /// negated, or `0`. Read with the rendering's own rules — a line past
  /// [maxStyledLineLength] renders raw, and a line with a block role is
  /// never a heading — so the heading tools (the H menu's check, the
  /// level rewrite, the `[[Note#heading]]` target) act on exactly the
  /// headings the user sees.
  int headingLevelAt(int index) {
    final controller = _controller;
    if (controller == null) return 0;
    final lines = controller.codeLines;
    if (index < 0 || index >= lines.length) return 0;
    final text = lines[index].text;
    if (text.isEmpty || text.length > maxStyledLineLength) return 0;
    if (_fenceRoleAt(controller, index) != MarkdownFenceRole.none) return 0;
    final atx = MarkdownLineShape.headingAt(text)?.level;
    if (atx != null) return atx;
    return _setextAt(controller, index, text);
  }

  /// The callout role of the line at [index] — whether it leads a
  /// `> [!TYPE]` block, sits in one's body, or belongs to none. Public
  /// alongside [lineInFence] for the same reason: membership is
  /// positional, so a caller that reads a line as markdown cannot work
  /// it out from the line's own text.
  MarkdownCalloutRole calloutRoleAt(int index) {
    final controller = _controller;
    if (controller == null) return MarkdownCalloutRole.none;
    return _lineIndex.calloutRoleAt(controller.codeLines, index);
  }

  /// Fence-awareness: grammar and positional state come from the shared
  /// incremental index ([MarkdownChunker.isFenceDelimiter] +
  /// [MarkdownEditorLineIndex]). Delimiter and interior lines carry
  /// distinct roles so they can style differently; both are positional,
  /// so neither touches the memo.
  MarkdownFenceRole _fenceRoleAt(
    CodeLineEditingController controller,
    int index,
  ) => _lineIndex.fenceRoleAt(controller.codeLines, index);

  /// Whether the line after [index] continues its paragraph — the
  /// condition under which the line's trailing `\` is a hard break, read
  /// through [MarkdownChunker.continuesParagraph] as the preview and the
  /// plain text read it. The line after next takes part (a setext text
  /// line ends the paragraph), and the memo keys on the answer, so a
  /// change two lines down still reaches this line's span.
  static bool _nextLineContinues(CodeLines lines, int index) =>
      index + 1 < lines.length &&
      MarkdownChunker.continuesParagraph(
        lines[index].text,
        lines[index + 1].text,
        index + 2 < lines.length ? lines[index + 2].text : null,
      );

  static const int _kBackslash = 0x5C; // \

  /// Whether the task line at [index] renders its unchecked box as
  /// indeterminate: its subtree holds at least one checked and at least
  /// one unchecked task. Aggregation lives in the shared index.
  bool _isTaskIndeterminate(CodeLineEditingController controller, int index) =>
      _lineIndex.taskIndeterminate(controller.codeLines, index);
}
