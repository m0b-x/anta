import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:re_editor/re_editor.dart';

import '../constants/app_constants.dart';
import '../controllers/list_indent_action.dart';
import '../controllers/shortcut_applier.dart';
import '../core/mac_layout.dart';
import '../constants/app_spacing.dart';
import '../constants/font_constants.dart';
import '../constants/markdown_constants.dart';
import '../constants/note_text_metrics.dart';
import '../l10n/app_localizations.dart';
import '../utils/editor_input_policy.dart';
import '../utils/line_swipe_policy.dart';
import '../utils/lru_cache.dart';
import '../utils/markdown_color_syntax.dart';
import '../utils/markdown_editor_span_builder.dart';
import '../utils/markdown_plain_text.dart';
import '../utils/re_editor_search_controller.dart';
import 'editor_chunk_overlay.dart';
import 'scroll_progress_indicator.dart';

/// Wraps the CodeEditor with custom toolbar and scroll indicator.
class ModernEditorWrapper extends StatefulWidget {
  final CodeLineEditingController controller;
  final FocusNode focusNode;
  final CodeScrollController scrollController;
  final ReEditorSearchController searchController;
  final double editorFontSize;
  final VoidCallback onTextChanged;
  final bool showLineNumbers;
  final bool wordWrap;
  final bool showCursorLine;

  /// Whether tapping a task item's checkbox toggles it (live markdown
  /// rendering). Taps are claimed at pointer level via the editor's
  /// tap interceptor, so toggling never moves the caret or raises the
  /// keyboard, and re-tapping the same box re-toggles.
  final bool checkboxTapToggle;

  /// A note the partner shares (share surfaces §6.13): the editor takes no
  /// edit and raises no keyboard, while selection and Copy stay. Every
  /// opener still opens; a task box's tap goes to [onReadOnlyTaskTap]
  /// instead of toggling it.
  final bool readOnly;

  /// A task box tapped while [readOnly], so the host can say why it did
  /// not change.
  final VoidCallback? onReadOnlyTaskTap;

  /// Opens the url of a tapped `[text](url)` link (live markdown
  /// rendering). Null disables link tap-to-open.
  final ValueChanged<String>? onOpenLink;

  /// Opens the ledger detail for a tapped `$$` / `$?` money chip (live
  /// markdown rendering). Null disables money tap-to-detail.
  final void Function(int lineIndex)? onMoneyTap;

  /// Searches for a tapped `#tag` (live markdown rendering), receiving
  /// the tag with its leading `#` preserved — the same string the
  /// preview's tag recognizer passes. Null disables tag tap-to-search.
  final void Function(String tag)? onOpenTag;

  /// Opens the note a tapped `[[note]]` names (live markdown rendering),
  /// receiving the raw title between the brackets — untrimmed, the same
  /// string the preview's wiki-link recognizer passes. Null disables
  /// wiki-link tap-to-open.
  final void Function(String title)? onOpenWikiLink;

  /// Whether a line sits inside (or delimits) a ``` code fence — fence
  /// text renders raw, so taps there always fall through to editing.
  final bool Function(int lineIndex)? isFenceLine;

  /// The palette the span builder renders with, so tap zones resolve
  /// nested `{name:…}` runs exactly as drawn.
  final MarkdownColorPalette colorPalette;

  /// Whether a claimed tap confirms itself with a haptic. The host passes
  /// the app-wide haptic setting; with it off, a toggled box or an opened
  /// link gives no tactile click.
  final bool hapticsEnabled;

  /// The second reveal input beside focus — the host's in-note find
  /// session — so a tap on the match line resolves against the raw
  /// markers the renderer draws there. The host binds the same listenable
  /// into its span builder; null means focus alone decides.
  final ValueListenable<bool>? revealWhenUnfocused;

  /// Runs Ctrl/Cmd+B and Ctrl/Cmd+I with the toggled marker through the
  /// host's own guarded edit path, so a keyboard toggle is tracked,
  /// counted and revealed like the bar's. Null keeps the direct
  /// [ShortcutApplier.toggleWrap] for hosts with no such path.
  final ValueChanged<String>? onFormatShortcut;

  /// ⌘F with the keys in the text, on the Mac alone: Flutter has the key
  /// before the menu bar does. Null for a host without a find bar, whose text
  /// then lets the key go.
  final VoidCallback? onFind;

  final GlobalKey? lineNumbersKey;
  final GlobalKey? scrollIndicatorKey;

  /// Whether the scroll-progress rail is painted down the right edge. Off
  /// for short embedded editors, where a progress rail beside three lines
  /// of text reads as clutter.
  final bool showScrollIndicator;

  /// Whether the rail shows only while the text overflows the editor, so
  /// its appearance says "this scrolls now". For an editor that usually
  /// holds a paragraph (the event description sheet); the note editor
  /// keeps its rail permanently.
  final bool hideScrollIndicatorWhenNotScrollable;

  final EdgeInsets? editorPadding;

  /// Whether the text stops growing at a readable width and is centred past
  /// it ([NoteTextMetrics]). The margins are the editor's own padding, so a
  /// click in one still places the caret and the rail keeps the edge. The
  /// note's editor on the Mac; every other host's box is narrow already.
  final bool keepsReadableWidth;

  final double? editorLineHeight;

  final bool paintGround;

  /// Number of lines per chunk for debug visualization (matches preview mode)
  final int linesPerChunk;

  /// Whether to show colored backgrounds for chunks (debug mode)
  final bool showChunkColors;

  /// Whether to show borders around chunks (debug mode)
  final bool showChunkBorders;

  /// The dimmed line an empty document shows until the first keystroke, so
  /// a new note says where to type. Null shows nothing.
  final String? hint;

  /// What a screen reader calls the text field. Null, as for a note, leaves it
  /// with its text alone.
  final String? semanticsLabel;

  /// Whether [editorFontSize] is the base the system text size scales (the
  /// note editor, D3 of the editor UX review). Off for hosts whose editor
  /// sits in a box sized for its unscaled lines.
  final bool followsTextScale;

  /// The system text scale the editor follows at most: past it a phone
  /// line holds two or three words.
  static const double maxTextScale = 2.0;

  /// [base] under the system text size, clamped at [maxTextScale] — the
  /// one formula for the editor's font and for every width the host
  /// measures against it, so reflow and wrapping agree.
  static double scaledFontSize(BuildContext context, double base) =>
      MediaQuery.textScalerOf(
        context,
      ).clamp(maxScaleFactor: maxTextScale).scale(base);

  const ModernEditorWrapper({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.scrollController,
    required this.searchController,
    required this.editorFontSize,
    required this.onTextChanged,
    this.showLineNumbers = false,
    this.wordWrap = true,
    this.showCursorLine = false,
    this.checkboxTapToggle = false,
    this.readOnly = false,
    this.onReadOnlyTaskTap,
    this.onOpenLink,
    this.onMoneyTap,
    this.onOpenTag,
    this.onOpenWikiLink,
    this.isFenceLine,
    this.colorPalette = MarkdownColorPalette.presets,
    this.hapticsEnabled = true,
    this.revealWhenUnfocused,
    this.onFormatShortcut,
    this.onFind,
    this.hint,
    this.semanticsLabel,
    this.followsTextScale = false,
    this.lineNumbersKey,
    this.scrollIndicatorKey,
    this.showScrollIndicator = true,
    this.hideScrollIndicatorWhenNotScrollable = false,
    this.editorPadding,
    this.keepsReadableWidth = false,
    this.editorLineHeight,
    this.paintGround = true,
    this.linesPerChunk = 10,
    this.showChunkColors = false,
    this.showChunkBorders = false,
  });

  /// Number of times a tap has been resolved against the markdown
  /// grammars since the counter was last reset. Only exists so tests can
  /// pin that a claimed tap resolves once (tap-down) and reuses the memo
  /// at tap-up; nothing in the app reads it.
  @visibleForTesting
  static int debugTapResolveCount = 0;

  /// Number of lines whose tap zones have been enumerated against the
  /// markdown grammars since the counter was last reset — memo misses
  /// only. Only exists so tests can pin that a repeat semantics flush
  /// over an unchanged document enumerates nothing; nothing in the app
  /// reads it.
  @visibleForTesting
  static int debugZoneResolveCount = 0;

  /// Number of times a line's tap zones have been enumerated for a mouse
  /// that hovers since the counter was last reset. Only exists so tests can
  /// pin that a mouse moving within one line runs the grammars once;
  /// nothing in the app reads it.
  @visibleForTesting
  static int debugHoverResolveCount = 0;

  @override
  State<ModernEditorWrapper> createState() => _ModernEditorWrapperState();
}

/// The action resolved for the tap currently claimed by the interceptor,
/// together with everything [_ModernEditorWrapperState._resolveTapAction]
/// read to produce it. Reused at tap-up only while all of it still holds.
class _TapClaim {
  const _TapClaim({
    required this.index,
    required this.offset,
    required this.lineText,
    required this.selection,
    required this.revealEnabled,
    required this.inFence,
    required this.action,
  });

  final int index;
  final int offset;
  final String? lineText;
  final CodeLineSelection selection;
  final bool revealEnabled;
  final bool inFence;
  final VoidCallback action;
}

/// The tap zones of the line a mouse rests on, with everything they were
/// enumerated from. A mouse asks with every movement, and a line's zones
/// change only when one of these does.
class _HoverZones {
  const _HoverZones({
    required this.index,
    required this.lineText,
    required this.revealed,
    required this.caretOffset,
    required this.inFence,
    required this.enabled,
    required this.zones,
  });

  final int index;
  final String? lineText;
  final bool revealed;
  final int? caretOffset;
  final bool inFence;
  final EditorTapZones enabled;
  final List<EditorTapZone> zones;
}

class _ModernEditorWrapperState extends State<ModernEditorWrapper> {
  late final SelectionToolbarController _toolbarController;

  /// The ghost two-tap state machine. Armed by a pointer-up over the
  /// editor and consumed by the next caret change, so only a *tap* (not
  /// arrow-key navigation, which fires no pointer event) can engage a
  /// ghost. The arming auto-expires so a stale tap can't trigger a
  /// much-later keyboard caret move.
  final GhostEngagement _ghostEngagement = GhostEngagement();
  Timer? _ghostTapExpiry;

  /// Reentrancy guard while we programmatically set the selection to
  /// activate a ghost.
  bool _activatingGhost = false;

  /// The pending tap claim (see [_claimTapAction] / [_consumeTapAction]).
  _TapClaim? _tapClaim;

  /// What [_wouldClaimTap] last enumerated: the one line under the mouse.
  _HoverZones? _hoverZones;

  /// Claims taps on checkbox boxes and concealed links at pointer level
  /// (via the fork's [CodeEditorTapInterceptor]) so the editor never
  /// moves the caret, never requests focus (no keyboard rise on an
  /// unfocused editor), and every tap fires — including re-taps on the
  /// same spot. The claim's action is memoized at tap-down and reused at
  /// tap-up while every input it was resolved from is unchanged, so the
  /// grammars run once per tap instead of twice; any change (a different
  /// position, the line's text, the selection, focus, the line's fence role)
  /// falls back to a fresh resolve, so a text change between down and up
  /// still can never fire the wrong action.
  late final CodeEditorTapInterceptor _tapInterceptor =
      CodeEditorTapInterceptor(
        shouldIntercept: (position) => _claimTapAction(position) != null,
        zonesOf: _semanticsZonesOf,
        wouldIntercept: MacLayout.active ? _wouldClaimTap : null,
        overTextOnly: MacLayout.active,
        onTap: (position) {
          // The tap was claimed — it must not double as a ghost-arming
          // tap, or the action's own controller notification could
          // re-activate a ghost the caret already sits in.
          _ghostEngagement.disarm();
          _ghostTapExpiry?.cancel();
          _consumeTapAction(position)?.call();
          // On desktop the editor's inner Listener dispatches this
          // pointer-up before this widget's outer Listener re-arms the
          // flag, so disarm once more after routing finishes.
          scheduleMicrotask(() {
            _ghostEngagement.disarm();
            _ghostTapExpiry?.cancel();
          });
        },
      );

  /// What a click on the Mac last opened, until [kMacClickInterval] has
  /// passed without another on it: the second and the third press of an
  /// impatient double click find it still set and open nothing. A box is not
  /// held back, each click on one being a toggle of its own.
  EditorTapAction? _justOpened;
  Timer? _justOpenedExpiry;

  static const Duration _ghostTapWindow = Duration(milliseconds: 350);

  /// Bound of [_zoneMemo] — the semantics path enumerates only the
  /// visible lines, so a few screens' worth of distinct line texts is
  /// all it ever needs to hold.
  static const int _zoneMemoSize = 256;

  /// The accessibility labels of the five tap zones, resolved once per
  /// locale instead of per enumerated zone — the interceptor itself has
  /// no [BuildContext], and rebuilding it per build would hand the fork
  /// a new instance on every frame.
  String? _zoneToggleTaskLabel;
  String? _zoneOpenLinkLabel;
  String? _zoneOpenWikiLinkLabel;
  String? _zoneOpenMoneyLabel;
  String? _zoneSearchTagLabel;

  /// The localizations the zone labels above came from, kept for the
  /// patterns that name a zone's content ("Toggle task: {task}"), which
  /// resolve per line rather than once per locale.
  AppLocalizations? _zoneL10n;

  /// Which zone kinds this host has enabled, resolved once per widget
  /// configuration instead of per tap and per enumerated line.
  late EditorTapZones _enabledZones;

  /// The zone nodes of a line, keyed by the line's text. The semantics
  /// path runs once per visible line on every layout, and the zones of a
  /// line that is neither revealed, fenced nor over-long are a pure
  /// function of its text under a fixed [_enabledZones] and a fixed set
  /// of labels — so both of those drop the memo when they change.
  final LruCache<String, List<CodeEditorSemanticsZone>> _zoneMemo = LruCache(
    maxSize: _zoneMemoSize,
  );

  /// Bumped on every [ScrollMetricsNotification] the editor's scrollable
  /// dispatches. The fork moves the viewport with `correctBy` inside
  /// layout — the flat-space folds, and the layout-time centring a note
  /// opens with — and a correction never notifies the scroll controller's
  /// listeners; the metrics notification is the one signal it does send,
  /// so the progress indicator repaints off this instead of waiting for
  /// its periodic metrics check.
  final ValueNotifier<int> _scrollMetricsTick = ValueNotifier<int>(0);

  /// Whether the clipboard holds text, as the platform last answered —
  /// null before the first answer, which keeps Paste showing rather than
  /// popping it in a frame later on the common, non-empty clipboard. Each
  /// toolbar show asks again.
  final ValueNotifier<bool?> _clipboardHasStrings = ValueNotifier<bool?>(null);

  /// The markers Ctrl+B / Ctrl+I toggle — the shipped `default_bold` and
  /// `default_italic` shortcuts' own, so a keyboard and the bar write the
  /// same markdown.
  static const String _boldMarker = '**';
  static const String _italicMarker = '_';
  static const String _highlightMarker = '==';

  /// Ctrl+B / Ctrl+I (Cmd on macOS), bound on desktop only: a phone has
  /// no hardware keyboard to speak of, and the bar carries both toggles.
  late final Map<ShortcutActivator, VoidCallback>? _formatShortcuts =
      switch (defaultTargetPlatform) {
        TargetPlatform.windows || TargetPlatform.linux => {
          const SingleActivator(LogicalKeyboardKey.keyB, control: true): () =>
              _toggleFormat(_boldMarker),
          const SingleActivator(LogicalKeyboardKey.keyI, control: true): () =>
              _toggleFormat(_italicMarker),
        },
        TargetPlatform.macOS => {
          const SingleActivator(LogicalKeyboardKey.keyB, meta: true): () =>
              _toggleFormat(_boldMarker),
          const SingleActivator(LogicalKeyboardKey.keyI, meta: true): () =>
              _toggleFormat(_italicMarker),
        },
        _ => null,
      };

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    _enabledZones = _resolveEnabledZones();
    _toolbarController = MobileSelectionToolbarController(
      builder: _buildSelectionToolbar,
    );
  }

  /// Re-reads the five zone labels for the current locale. Every cached
  /// zone node carries a label, so a different locale invalidates the
  /// whole memo; an unchanged one costs five comparisons and nothing
  /// else.
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final l10n = AppLocalizations.of(context);
    final toggleLabel = l10n?.editorZoneToggleTask;
    final linkLabel = l10n?.editorZoneOpenLink;
    final wikiLabel = l10n?.editorZoneOpenWikiLink;
    final moneyLabel = l10n?.editorZoneOpenMoney;
    final tagLabel = l10n?.editorZoneSearchTag;
    if (toggleLabel == _zoneToggleTaskLabel &&
        linkLabel == _zoneOpenLinkLabel &&
        wikiLabel == _zoneOpenWikiLinkLabel &&
        moneyLabel == _zoneOpenMoneyLabel &&
        tagLabel == _zoneSearchTagLabel) {
      return;
    }
    _zoneToggleTaskLabel = toggleLabel;
    _zoneOpenLinkLabel = linkLabel;
    _zoneOpenWikiLinkLabel = wikiLabel;
    _zoneOpenMoneyLabel = moneyLabel;
    _zoneSearchTagLabel = tagLabel;
    _zoneL10n = l10n;
    _zoneMemo.clear();
  }

  /// Rebinds to a swapped-in controller: the page may hand the wrapper a
  /// different document (another note, or a reload) without remounting,
  /// and a listener left on the old controller would report the wrong
  /// document's edits. The pending tap claim and the ghost engagement
  /// both describe the old document, so both are dropped. A swapped
  /// search controller is unbound here; the new one re-binds itself
  /// through `findBuilder` on the next build. A host that enables or
  /// disables a zone kind — or repaints with another palette — changes
  /// what every line enumerates, so the zone memo goes with it.
  @override
  void didUpdateWidget(covariant ModernEditorWrapper oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onControllerChanged);
      widget.controller.addListener(_onControllerChanged);
      _tapClaim = null;
      _ghostTapExpiry?.cancel();
      _ghostEngagement.reset();
    }
    if (oldWidget.searchController != widget.searchController) {
      oldWidget.searchController.clearFindController();
    }
    if (oldWidget.checkboxTapToggle != widget.checkboxTapToggle ||
        oldWidget.readOnly != widget.readOnly ||
        (oldWidget.onOpenLink == null) != (widget.onOpenLink == null) ||
        (oldWidget.onMoneyTap == null) != (widget.onMoneyTap == null) ||
        (oldWidget.onOpenTag == null) != (widget.onOpenTag == null) ||
        (oldWidget.onOpenWikiLink == null) != (widget.onOpenWikiLink == null) ||
        oldWidget.colorPalette != widget.colorPalette) {
      _enabledZones = _resolveEnabledZones();
      _zoneMemo.clear();
    }
  }

  @override
  void dispose() {
    _ghostTapExpiry?.cancel();
    _justOpenedExpiry?.cancel();
    widget.searchController.clearFindController();
    widget.controller.removeListener(_onControllerChanged);
    _scrollMetricsTick.dispose();
    _clipboardHasStrings.dispose();
    super.dispose();
  }

  bool _onScrollMetrics(ScrollMetricsNotification notification) {
    _scrollMetricsTick.value++;
    return false;
  }

  /// Arms the ghost-tap check. Called from a [Listener] wrapping the
  /// editor, so it fires on every pointer release over the text area.
  void _onEditorPointerUp(PointerUpEvent event) {
    _ghostEngagement.arm();
    _ghostTapExpiry?.cancel();
    _ghostTapExpiry = Timer(_ghostTapWindow, _ghostEngagement.disarm);
  }

  /// Applies [GhostEngagement]'s verdict on the new caret position: the
  /// whole-run selection is set in a microtask so we never reenter the
  /// controller from within its own notification, and
  /// [_activatingGhost] keeps a second activation from starting while
  /// one is in flight.
  void _handleGhostCaretChange() {
    final controller = widget.controller;
    final selection = controller.selection;
    final decision = _ghostEngagement.caretChanged(
      selection: selection,
      lineText: _lineTextAt(selection.baseIndex),
    );
    switch (decision) {
      case GhostNone():
        return;
      case GhostEditInPlace():
        _ghostTapExpiry?.cancel();
      case GhostSelectRun(:final lineIndex, :final start, :final end):
        _ghostTapExpiry?.cancel();
        if (_activatingGhost) return;
        _activatingGhost = true;
        scheduleMicrotask(() {
          if (!mounted) {
            _activatingGhost = false;
            return;
          }
          controller.selection = CodeLineSelection(
            baseIndex: lineIndex,
            baseOffset: start,
            extentIndex: lineIndex,
            extentOffset: end,
          );
          _activatingGhost = false;
        });
    }
  }

  Widget _buildSelectionToolbar({
    required BuildContext context,
    required TextSelectionToolbarAnchors anchors,
    required CodeLineEditingController controller,
    required VoidCallback onDismiss,
    required VoidCallback onRefresh,
  }) {
    // This builder re-runs on every rebuild of the toolbar's overlay
    // entry, so the clipboard is asked once per fresh toolbar by the
    // host's initState, and the toolbar below rebuilds on the answer. A
    // re-show while the toolbar is up (a re-anchor, Select all, a handle
    // drag's end) rebuilds the same entry and keeps the last answer.
    return _SelectionToolbarShowHook(
      onShow: _refreshClipboardStatus,
      child: ValueListenableBuilder<bool?>(
        valueListenable: _clipboardHasStrings,
        builder: (context, hasStrings, _) => _selectionToolbar(
          context: context,
          anchors: anchors,
          controller: controller,
          canPaste: hasStrings ?? true,
          onDismiss: onDismiss,
          onRefresh: onRefresh,
        ),
      ),
    );
  }

  /// Asks the platform whether the clipboard holds text, for the
  /// selection toolbar's Paste. A failed ask keeps the previous answer.
  Future<void> _refreshClipboardStatus() async {
    try {
      final hasStrings = await Clipboard.hasStrings();
      if (!mounted) return;
      _clipboardHasStrings.value = hasStrings;
    } catch (e, st) {
      debugPrint('[ModernEditorWrapper] clipboard status: $e\n$st');
    }
  }

  Widget _selectionToolbar({
    required BuildContext context,
    required TextSelectionToolbarAnchors anchors,
    required CodeLineEditingController controller,
    required bool canPaste,
    required VoidCallback onDismiss,
    required VoidCallback onRefresh,
  }) {
    final isCollapsed = controller.selection.isCollapsed;
    final l10n = AppLocalizations.of(context);
    // A read-only note offers what reads it — Copy and Select all.
    final writes = !widget.readOnly;

    // Build button items based on selection state
    final buttonItems = <ContextMenuButtonItem>[
      // Cut and Copy only when text is selected
      if (!isCollapsed) ...[
        // Cut and Copy fill the clipboard themselves, so the next show
        // offers Paste without waiting on the platform.
        if (writes)
          ContextMenuButtonItem(
            label: MaterialLocalizations.of(context).cutButtonLabel,
            onPressed: () {
              controller.cut();
              _clipboardHasStrings.value = true;
              onDismiss();
            },
          ),
        ContextMenuButtonItem(
          label: MaterialLocalizations.of(context).copyButtonLabel,
          onPressed: () {
            controller.copy();
            _clipboardHasStrings.value = true;
            onDismiss();
          },
        ),
      ],
      if (canPaste && writes)
        ContextMenuButtonItem(
          label: MaterialLocalizations.of(context).pasteButtonLabel,
          onPressed: () {
            controller.paste();
            onDismiss();
          },
        ),
      // Select All is always available
      ContextMenuButtonItem(
        label: MaterialLocalizations.of(context).selectAllButtonLabel,
        onPressed: () {
          controller.selectAll();
          onRefresh();
        },
      ),
      // The formats a selection is most often made for, so the bar below is
      // not the only road to them (U2.12). They come after the platform's
      // own items so a narrow phone's overflow takes the formats, never
      // Paste or Select all; a host without the app's localizations (a
      // bare test harness) gets the platform items alone.
      if (!isCollapsed && writes && l10n != null)
        for (final (label, marker) in [
          (l10n.bold, _boldMarker),
          (l10n.italic, _italicMarker),
          (l10n.shortcutHighlight, _highlightMarker),
        ])
          ContextMenuButtonItem(
            label: label,
            onPressed: () {
              _applyToolbarFormat(marker);
              onDismiss();
            },
          ),
    ];

    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: anchors,
      buttonItems: buttonItems,
    );
  }

  void _onControllerChanged() {
    widget.onTextChanged();
    _handleGhostCaretChange();
  }

  /// Resolves the action for a tap-down and memoizes it as the pending
  /// claim, so [_consumeTapAction] can fire it at tap-up without running
  /// every grammar a second time. A failed claim clears the memo.
  VoidCallback? _claimTapAction(CodeLinePosition position) {
    final action = _resolveTapAction(position);
    _tapClaim = action == null
        ? null
        : _TapClaim(
            index: position.index,
            offset: position.offset,
            lineText: _lineTextAt(position.index),
            selection: widget.controller.selection,
            revealEnabled: _revealEnabled,
            inFence: widget.isFenceLine?.call(position.index) ?? false,
            action: action,
          );
    return action;
  }

  /// Whether [_claimTapAction] would claim a tap at [position], asked for a
  /// mouse that only moves over the text. It leaves the pending claim alone
  /// and answers from [EditorInputPolicy.zonesOf], which agrees with
  /// `resolveTap` offset by offset, so one enumeration serves the whole
  /// line until something it was read from changes.
  bool _wouldClaimTap(CodeLinePosition position) {
    final lineIndex = position.index;
    final lineText = _lineTextAt(lineIndex);
    final selection = widget.controller.selection;
    final revealed = MarkdownEditorSpanBuilder.revealsLine(
      focused: widget.focusNode.hasFocus,
      findActive: widget.revealWhenUnfocused?.value ?? false,
      selection: selection,
      index: lineIndex,
    );
    final caretOffset = revealed
        ? MarkdownEditorSpanBuilder.caretOffsetOn(selection, lineIndex)
        : null;
    final inFence = widget.isFenceLine?.call(lineIndex) ?? false;
    var hover = _hoverZones;
    if (hover == null ||
        hover.index != lineIndex ||
        hover.revealed != revealed ||
        hover.caretOffset != caretOffset ||
        hover.inFence != inFence ||
        !identical(hover.enabled, _enabledZones) ||
        hover.lineText != lineText) {
      ModernEditorWrapper.debugHoverResolveCount++;
      hover = _HoverZones(
        index: lineIndex,
        lineText: lineText,
        revealed: revealed,
        caretOffset: caretOffset,
        inFence: inFence,
        enabled: _enabledZones,
        zones: EditorInputPolicy.zonesOf(
          lineText: lineText,
          lineIndex: lineIndex,
          lineRevealed: revealed,
          inFence: inFence,
          zones: _enabledZones,
          caretOffset: caretOffset,
        ),
      );
      _hoverZones = hover;
    }
    return hover.zones.any(
      (zone) => position.offset >= zone.start && position.offset < zone.end,
    );
  }

  /// The renderer's reveal gate, from the same two inputs it reads:
  /// focus, and the host's find session.
  bool get _revealEnabled => MarkdownEditorSpanBuilder.revealEnabled(
    focused: widget.focusNode.hasFocus,
    findActive: widget.revealWhenUnfocused?.value ?? false,
  );

  /// The action for a claimed tap's tap-up. Reuses the memo from
  /// [_claimTapAction] when nothing it was resolved from moved, and
  /// re-resolves otherwise.
  VoidCallback? _consumeTapAction(CodeLinePosition position) {
    final claim = _tapClaim;
    _tapClaim = null;
    if (claim != null &&
        claim.index == position.index &&
        claim.offset == position.offset &&
        claim.selection == widget.controller.selection &&
        claim.revealEnabled == _revealEnabled &&
        claim.inFence == (widget.isFenceLine?.call(position.index) ?? false) &&
        claim.lineText == _lineTextAt(position.index)) {
      return claim.action;
    }
    return _resolveTapAction(position);
  }

  /// The text of [lineIndex], or null when it is out of range.
  String? _lineTextAt(int lineIndex) {
    final lines = widget.controller.codeLines;
    if (lineIndex < 0 || lineIndex >= lines.length) return null;
    return lines[lineIndex].text;
  }

  /// Which zone kinds this host has enabled — the one description that
  /// both the pointer path ([_resolveTapAction]) and the accessibility
  /// path ([_semanticsZonesOf]) resolve against, so the nodes a screen
  /// reader reaches are exactly the offsets a tap would be claimed on.
  EditorTapZones _resolveEnabledZones() => EditorTapZones(
    checkbox: widget.checkboxTapToggle,
    links: widget.onOpenLink != null,
    wikiLinks: widget.onOpenWikiLink != null,
    money: widget.onMoneyTap != null,
    tags: widget.onOpenTag != null,
    palette: widget.colorPalette,
  );

  /// The tap zones of [lineIndex] as labelled semantics zones, for the
  /// fork's child nodes under the editor's text field. Empty until the
  /// labels resolve (no [AppLocalizations] in scope), and empty on every
  /// line [EditorInputPolicy] enumerates nothing for — reveal lines (bar
  /// a box the caret leaves painted), fence lines, over-long lines.
  ///
  /// Runs once per visible line on every semantics flush, so the three
  /// pass-through rules are answered before any grammar is touched and
  /// what remains goes through [_zoneMemo]. Nothing calls this unless an
  /// assistive technology has enabled the semantics tree.
  List<CodeEditorSemanticsZone> _semanticsZonesOf(int lineIndex) {
    final toggleLabel = _zoneToggleTaskLabel;
    final linkLabel = _zoneOpenLinkLabel;
    final wikiLabel = _zoneOpenWikiLinkLabel;
    final moneyLabel = _zoneOpenMoneyLabel;
    final tagLabel = _zoneSearchTagLabel;
    final l10n = _zoneL10n;
    if (toggleLabel == null ||
        linkLabel == null ||
        wikiLabel == null ||
        moneyLabel == null ||
        tagLabel == null ||
        l10n == null) {
      return const [];
    }
    final lineText = _lineTextAt(lineIndex);
    if (lineText == null || lineText.isEmpty) return const [];
    final selection = widget.controller.selection;
    final revealed = MarkdownEditorSpanBuilder.revealsLine(
      focused: widget.focusNode.hasFocus,
      findActive: widget.revealWhenUnfocused?.value ?? false,
      selection: selection,
      index: lineIndex,
    );
    int? caretOffset;
    if (revealed) {
      caretOffset = MarkdownEditorSpanBuilder.caretOffsetOn(
        selection,
        lineIndex,
      );
      if (caretOffset == null) return const [];
    }
    if (widget.isFenceLine?.call(lineIndex) ?? false) return const [];
    if (lineText.length > MarkdownEditorSpanBuilder.maxStyledLineLength) {
      return const [];
    }
    // The caret line's zones hang on the caret's offset, not the text
    // alone, so that one line skips the memo.
    final memoized = revealed ? null : _zoneMemo.get(lineText);
    if (memoized != null) return memoized;

    ModernEditorWrapper.debugZoneResolveCount++;
    final zones = EditorInputPolicy.zonesOf(
      lineText: lineText,
      lineIndex: lineIndex,
      lineRevealed: revealed,
      inFence: false,
      zones: _enabledZones,
      caretOffset: caretOffset,
    );
    final nodes = zones.isEmpty
        ? const <CodeEditorSemanticsZone>[]
        : <CodeEditorSemanticsZone>[
            for (final zone in zones)
              switch (zone.action) {
                // Read-only, the box is named by its state and carries no
                // checked state, so no reader offers it as a toggle.
                EditorToggleTaskAction() when widget.readOnly =>
                  CodeEditorSemanticsZone(
                    start: zone.start,
                    end: zone.end,
                    label: zone.checked == true
                        ? _named(
                            _zonePlainText(
                              lineText,
                              zone.nameStart,
                              zone.nameEnd,
                            ),
                            l10n.sharedNoteTaskDone,
                            l10n.sharedNoteTaskDoneNamed,
                          )
                        : _named(
                            _zonePlainText(
                              lineText,
                              zone.nameStart,
                              zone.nameEnd,
                            ),
                            l10n.sharedNoteTaskOpen,
                            l10n.sharedNoteTaskOpenNamed,
                          ),
                  ),
                EditorToggleTaskAction() => CodeEditorSemanticsZone(
                  start: zone.start,
                  end: zone.end,
                  label: _named(
                    _zonePlainText(lineText, zone.nameStart, zone.nameEnd),
                    toggleLabel,
                    l10n.editorZoneToggleTaskNamed,
                  ),
                  checked: zone.checked,
                ),
                EditorOpenLinkAction(:final url) => CodeEditorSemanticsZone(
                  start: zone.start,
                  end: zone.end,
                  label: _named(
                    _linkZoneText(lineText, zone, url),
                    linkLabel,
                    l10n.editorZoneOpenLinkNamed,
                  ),
                  isLink: true,
                ),
                EditorOpenWikiLinkAction() => CodeEditorSemanticsZone(
                  start: zone.start,
                  end: zone.end,
                  label: _named(
                    lineText.substring(zone.nameStart, zone.nameEnd).trim(),
                    wikiLabel,
                    l10n.editorZoneOpenWikiLinkNamed,
                  ),
                  isLink: true,
                ),
                EditorOpenMoneyAction() => CodeEditorSemanticsZone(
                  start: zone.start,
                  end: zone.end,
                  label: moneyLabel,
                ),
                EditorOpenTagAction(:final tag) => CodeEditorSemanticsZone(
                  start: zone.start,
                  end: zone.end,
                  label: _named(tag, tagLabel, l10n.editorZoneSearchTagNamed),
                ),
              },
          ];
    if (!revealed) _zoneMemo.put(lineText, nodes);
    return nodes;
  }

  /// [pattern] filled with [content], or the bare [fallback] when there
  /// is nothing to name — a blank task reads "Toggle task", never
  /// "Toggle task: ".
  static String _named(
    String content,
    String fallback,
    String Function(String) pattern,
  ) => content.isEmpty ? fallback : pattern(content);

  /// The text a reader sees in `[from, to)` of [lineText], markers
  /// stripped by the one plain-text projection the note list uses.
  String _zonePlainText(String lineText, int from, int to) => from >= to
      ? ''
      : MarkdownPlainText.strip(
          lineText.substring(from, to),
          palette: _enabledZones.palette,
          money: false,
        );

  /// A link zone's visible text: the label of a `[text](url)`, else the
  /// address itself (an autolink, or a link with an empty label).
  String _linkZoneText(String lineText, EditorTapZone zone, String url) {
    final text = _zonePlainText(lineText, zone.nameStart, zone.nameEnd);
    return text.isNotEmpty ? text : url;
  }

  /// Resolves what a tap at [position] does instead of editing: toggle
  /// a task checkbox, open a concealed link, open the note a `[[note]]`
  /// names, open a money row's ledger detail, or search a `#tag`.
  /// Returns null when the tap should fall through to normal caret
  /// placement — on reveal lines (selection-covered, editor focused) the
  /// raw markdown is showing and taps mean editing, bar a task box the
  /// caret has not entered; fence lines render raw; and ghost
  /// runs pass through because ghost engagement rides the selection
  /// change (ghosts win).
  VoidCallback? _resolveTapAction(CodeLinePosition position) {
    ModernEditorWrapper.debugTapResolveCount++;
    final lineIndex = position.index;
    final onOpenLink = widget.onOpenLink;
    final onOpenWikiLink = widget.onOpenWikiLink;
    final onMoneyTap = widget.onMoneyTap;
    final onOpenTag = widget.onOpenTag;
    final selection = widget.controller.selection;
    final revealed = MarkdownEditorSpanBuilder.revealsLine(
      focused: widget.focusNode.hasFocus,
      findActive: widget.revealWhenUnfocused?.value ?? false,
      selection: selection,
      index: lineIndex,
    );
    final action = EditorInputPolicy.resolveTap(
      lineText: _lineTextAt(lineIndex),
      lineIndex: lineIndex,
      offset: position.offset,
      lineRevealed: revealed,
      inFence: widget.isFenceLine?.call(lineIndex) ?? false,
      zones: _enabledZones,
      caretOffset: revealed
          ? MarkdownEditorSpanBuilder.caretOffsetOn(selection, lineIndex)
          : null,
    );
    // The toggle's haptic rides in [_toggleTaskLine], beside the edit it
    // confirms; the four openers confirm here. Either way the tactile
    // click is the only feedback an intercepted tap gives — the caret and
    // the keyboard intentionally don't react.
    return switch (action) {
      null => null,
      EditorToggleTaskAction(:final lineIndex) =>
        widget.readOnly
            ? () => widget.onReadOnlyTaskTap?.call()
            : () => _toggleTaskLine(lineIndex),
      EditorOpenLinkAction(:final url) => () {
        if (_opensAgain(action)) return;
        _openerHaptic();
        onOpenLink?.call(url);
      },
      EditorOpenWikiLinkAction(:final title) => () {
        if (_opensAgain(action)) return;
        _openerHaptic();
        onOpenWikiLink?.call(title);
      },
      EditorOpenMoneyAction(:final lineIndex) => () {
        if (_opensAgain(action)) return;
        _openerHaptic();
        onMoneyTap?.call(lineIndex);
      },
      EditorOpenTagAction(:final tag) => () {
        if (_opensAgain(action)) return;
        _openerHaptic();
        onOpenTag?.call(tag);
      },
    };
  }

  /// Whether [action] is only a further click of the run that opened it (see
  /// [_justOpened]). A phone's taps are never held back.
  bool _opensAgain(EditorTapAction action) {
    if (!MacLayout.active) return false;
    final again = _justOpened == action;
    _justOpened = action;
    _justOpenedExpiry?.cancel();
    _justOpenedExpiry = Timer(kMacClickInterval, () => _justOpened = null);
    return again;
  }

  /// The four openers' confirmation, read when the tap fires so a setting
  /// changed mid-press is the one honoured.
  void _openerHaptic() {
    if (widget.hapticsEnabled) HapticFeedback.selectionClick();
  }

  /// Flips the task checkbox on [lineIndex] as one atomic, undoable
  /// value change. Interception means the tap never moved the selection,
  /// so it is simply kept — toggling never reads as editing.
  void _toggleTaskLine(int lineIndex) {
    final controller = widget.controller;
    final lines = controller.codeLines;
    if (lineIndex >= lines.length) return;
    final toggled = EditorInputPolicy.toggledTaskLine(lines[lineIndex].text);
    if (toggled == null) return;
    if (widget.hapticsEnabled) HapticFeedback.lightImpact();
    controller.runRevocableOp(() {
      controller.value = CodeLineEditingValue(
        codeLines: lines.replaceLine(
          lineIndex,
          lines[lineIndex].copyWith(text: toggled),
        ),
        selection: controller.selection,
      );
    });
  }

  /// Overrides re_editor's Tab / Shift-Tab so that, when the caret sits on
  /// a single list item, the whole item is indented / outdented at its
  /// start (the markdown-editor convention) instead of inserting spaces
  /// at the caret. Multi-line selections and non-list lines fall through
  /// to re_editor's default indent behavior.
  ///
  /// ⌘F of the text is the host's as well, so that the fork starts no session
  /// of its own under a bar that is not there.
  late final Map<Type, Action<Intent>> _shortcutOverrides = {
    if (widget.onFind != null)
      CodeShortcutFindIntent: CallbackAction<CodeShortcutFindIntent>(
        onInvoke: (intent) {
          widget.onFind?.call();
          return null;
        },
      ),
    CodeShortcutIndentIntent: CallbackAction<CodeShortcutIndentIntent>(
      onInvoke: (intent) {
        _onListIndent(outdent: false);
        return null;
      },
    ),
    CodeShortcutOutdentIntent: CallbackAction<CodeShortcutOutdentIntent>(
      onInvoke: (intent) {
        _onListIndent(outdent: true);
        return null;
      },
    ),
  };

  void _onListIndent({required bool outdent}) => ListIndentAction.apply(
    widget.controller,
    outdent: outdent,
    isFenceLine: widget.isFenceLine,
  );

  /// A horizontal swipe on the caret's list line nests it one level per
  /// swipe ([LineSwipePolicy]), so nesting costs one input on a phone,
  /// whose soft keyboard has no Tab.
  late final CodeEditorLineSwipeHandler _lineSwipeHandler =
      CodeEditorLineSwipeHandler(
        shouldHandle: (down) => _acceptsLineSwipe(down.index),
        onSwipe: _onLineSwipe,
      );

  bool _acceptsLineSwipe(int lineIndex) => LineSwipePolicy.accepts(
    hasFocus: widget.focusNode.hasFocus,
    selection: widget.controller.selection,
    lineIndex: lineIndex,
    lineText: _lineTextAt(lineIndex),
    isFenceLine: widget.isFenceLine,
  );

  /// Runs Tab's list edit on the swiped line. The policy is asked again
  /// because the edit acts on the selection's line, which must still be the
  /// one the finger went down on; [ListIndentAction.tryApply] never falls
  /// back to the fork's plain indent, since a swipe is not typing, and the
  /// click marks a level actually changed.
  void _onLineSwipe(int lineIndex, {required bool toRight}) {
    if (!_acceptsLineSwipe(lineIndex)) return;
    final changed = ListIndentAction.tryApply(
      widget.controller,
      outdent: !toRight,
      isFenceLine: widget.isFenceLine,
    );
    if (changed && widget.hapticsEnabled) {
      HapticFeedback.selectionClick();
    }
  }

  /// Runs a desktop format shortcut as [ShortcutApplier.toggleWrap], one
  /// undo entry. Key events reach the bindings only while focus sits in
  /// the editor, and this wrapper never builds the editor read-only; the
  /// focus check keeps a binding from editing a document the user has
  /// already left should either stop holding. A host's
  /// [ModernEditorWrapper.onFormatShortcut] takes the edit instead.
  void _toggleFormat(String marker) {
    if (!widget.focusNode.hasFocus) return;
    final onFormatShortcut = widget.onFormatShortcut;
    if (onFormatShortcut != null) {
      onFormatShortcut(marker);
      return;
    }
    ShortcutApplier.toggleWrap(widget.controller, marker);
  }

  /// The font the editor paints with: the host's size, scaled by the
  /// system text size when [ModernEditorWrapper.followsTextScale] says so.
  double _fontSize(BuildContext context) => widget.followsTextScale
      ? ModernEditorWrapper.scaledFontSize(context, widget.editorFontSize)
      : widget.editorFontSize;

  /// A selection toolbar format: the same edit as [_toggleFormat] without
  /// its key-event focus check — the toolbar only shows over a selection
  /// the user is holding in this editor.
  void _applyToolbarFormat(String marker) {
    final onFormatShortcut = widget.onFormatShortcut;
    if (onFormatShortcut != null) {
      onFormatShortcut(marker);
      return;
    }
    ShortcutApplier.toggleWrap(widget.controller, marker);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.keepsReadableWidth) {
      // Account for bottom system navigation bar (gesture bar on phones)
      final bottomSafeArea = MediaQuery.of(context).viewPadding.bottom;
      // Add small right padding for visible scrollbar (6-12px width)
      return _buildSurface(
        context,
        EdgeInsets.only(
          left: AppSpacing.xl,
          top: AppSpacing.lg,
          right: AppSpacing.xl + AppConstants.editorScrollbarPadding,
          bottom: AppSpacing.lg + bottomSafeArea,
        ),
      );
    }
    // Asked at layout: a window being resized or a sidebar folding moves the
    // margins under the same editor, and a keystroke asks nothing.
    return LayoutBuilder(
      builder: (context, constraints) => _buildSurface(
        context,
        NoteTextMetrics.padding(
          columnWidth: constraints.maxWidth,
          fontSize: _fontSize(context),
          hasLineNumbers: widget.showLineNumbers,
        ),
      ),
    );
  }

  /// The editor with what lies over it. [padding] is the text's distance
  /// from the surface's edges where the host asks for none of its own.
  Widget _buildSurface(BuildContext context, EdgeInsets padding) {
    final theme = Theme.of(context);
    final showDebugOverlay = widget.showChunkColors || widget.showChunkBorders;

    return Stack(
      children: [
        Listener(
          onPointerUp: _onEditorPointerUp,
          child: Container(
            decoration: widget.paintGround
                ? BoxDecoration(
                    color: theme.colorScheme.surface.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(8),
                  )
                : null,
            child: NotificationListener<ScrollMetricsNotification>(
              onNotification: _onScrollMetrics,
              // The caret line reveals only while focused, and the fork's
              // editable does not rebuild on a focus change by itself, so
              // its field would keep the stale reveal state until the next
              // caret move. Rebuilding the editor hands the field the new
              // focus, which relays the lines out.
              child: ListenableBuilder(
                listenable: widget.focusNode,
                builder: (context, _) => _buildCodeEditor(context, padding),
              ),
            ),
          ),
        ),
        // Chunk debug overlay - positioned behind scrollbar but above editor
        if (showDebugOverlay)
          Positioned.fill(
            child: IgnorePointer(
              child: EditorChunkOverlay(
                scrollController: widget.scrollController,
                editingController: widget.controller,
                linesPerChunk: widget.linesPerChunk,
                fontSize: _fontSize(context),
                lineHeight: MarkdownConstants.lineHeight,
                showColors: widget.showChunkColors,
                showBorders: widget.showChunkBorders,
                editorPadding: padding,
              ),
            ),
          ),
        // Scrollbar positioned on the right - uses IgnorePointer except for the thumb area
        if (widget.showScrollIndicator)
          Positioned(
            top: 8,
            bottom: 8,
            right: 0,
            child: KeyedSubtree(
              key: widget.scrollIndicatorKey,
              child: ScrollProgressIndicator(
                scrollController: widget.scrollController.verticalScroller,
                repaint: _scrollMetricsTick,
                hideWhenNotScrollable:
                    widget.hideScrollIndicatorWhenNotScrollable,
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCodeEditor(BuildContext context, EdgeInsets padding) {
    final theme = Theme.of(context);

    final isDark = theme.brightness == Brightness.dark;

    final Widget editor = CodeEditor(
      controller: widget.controller,
      focusNode: widget.focusNode,
      scrollController: widget.scrollController,
      // Enable mobile selection toolbar (copy/paste/cut/select all)
      toolbarController: _toolbarController,
      hint: widget.hint,
      semanticsLabel: widget.semanticsLabel,
      style: CodeEditorStyle(
        fontSize: _fontSize(context),
        fontFamily: FontConstants.editorFontFamily,
        fontHeight: widget.editorLineHeight ?? MarkdownConstants.lineHeight,
        textColor: theme.textTheme.bodyLarge?.color,
        hintTextColor: theme.colorScheme.onSurfaceVariant,
        backgroundColor: Colors.transparent,
        cursorColor: theme.colorScheme.primary,
        cursorWidth: 2.5,
        cursorLineColor: widget.showCursorLine
            ? theme.colorScheme.surfaceContainerLow
            : null,
        selectionColor: theme.colorScheme.primary.withValues(alpha: 0.3),
        // Light mode boxes every match in tertiary, a hue the primary
        // selection does not share; the dark current match is the opaque
        // tertiaryContainer, which keeps light text legible on it.
        highlightColor: isDark
            ? theme.colorScheme.primaryContainer
            : theme.colorScheme.tertiary.withValues(
                alpha: MacLayout.active
                    ? MarkdownConstants.macFindMatchAlphaLight
                    : MarkdownConstants.findMatchAlphaLight,
              ),
        currentHighlightColor: isDark
            ? theme.colorScheme.tertiaryContainer
            : MacLayout.active
            // Opaque: the match is selected as well, and the selection would
            // darken the ground under its letters.
            ? Color.alphaBlend(
                theme.colorScheme.tertiary.withValues(
                  alpha: MarkdownConstants.macFindMatchAlphaLight,
                ),
                theme.colorScheme.surface,
              )
            : theme.colorScheme.tertiary.withValues(
                alpha: MarkdownConstants.findCurrentMatchAlphaLight,
              ),
        currentHighlightBorder: MacLayout.active
            ? BorderSide(
                color: theme.colorScheme.tertiary,
                width: MarkdownConstants.macFindCurrentMatchLine,
                strokeAlign: BorderSide.strokeAlignCenter,
              )
            : null,
      ),
      wordWrap: widget.wordWrap,
      readOnly: widget.readOnly,
      autofocus: false,
      tapInterceptor:
          (widget.checkboxTapToggle ||
              widget.onOpenLink != null ||
              widget.onMoneyTap != null ||
              widget.onOpenTag != null ||
              widget.onOpenWikiLink != null)
          ? _tapInterceptor
          : null,
      lineSwipeHandler: _lineSwipeHandler,
      macText: MacLayout.active,
      keepsPlaceThroughZoom: MacLayout.active,
      keepsFindSelection: MacLayout.active,
      shortcutsActivatorsBuilder: !MacLayout.active
          ? null
          : widget.onFind == null
          ? const _MacTextActivators(hasFind: false)
          : const _MacTextActivators(hasFind: true),
      chunkAnalyzer: const NonCodeChunkAnalyzer(),
      // List-aware Tab / Shift-Tab: indent/outdent the whole list item
      // when the caret is on one; otherwise re_editor's default applies.
      shortcutOverrideActions: _shortcutOverrides,
      padding: widget.editorPadding ?? padding,
      indicatorBuilder: widget.showLineNumbers
          ? (context, editingController, chunkController, notifier) {
              final numbers = DefaultCodeLineNumber(
                controller: editingController,
                notifier: notifier,
              );
              return KeyedSubtree(
                key: widget.lineNumbersKey,
                child: widget.keepsReadableWidth
                    ? Padding(
                        padding: const EdgeInsets.only(
                          left: NoteTextMetrics.lineNumberInset,
                        ),
                        child: numbers,
                      )
                    : numbers,
              );
            }
          : null,
      scrollbarBuilder: (context, child, details) => child,
      findBuilder: (context, controller, readOnly) {
        widget.searchController.setFindController(controller);
        return const _HiddenFindPanel();
      },
    );
    final formatShortcuts = widget.readOnly ? null : _formatShortcuts;

    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      // Above the editor, so the fork's own shortcut layer — which binds
      // neither key — sees the events first and passes them up.
      child: formatShortcuts == null
          ? editor
          : CallbackShortcuts(bindings: formatShortcuts, child: editor),
    );
  }
}

/// The fork's keys for a text of the Mac's, without those the menu bar has or
/// nobody. One it answers never gets to the menu bar, and an override that is
/// not enabled does not let it go either: the fork then runs its own.
class _MacTextActivators extends DefaultCodeShortcutsActivatorsBuilder {
  const _MacTextActivators({required this.hasFind});

  /// Whether the host has a find bar. Without one a session would paint its
  /// matches with nothing to end it by.
  final bool hasFind;

  @override
  List<ShortcutActivator>? build(CodeShortcutType type) => switch (type) {
    // ⌥⌘F is the window's search of all notes, ⌘S the menu bar's Save, and
    // ⇧⌘/ the system's search of the Help menu; on a German keyboard it is
    // also what types the bulleted list's ⇧⌘7. The fork did nothing with the
    // last three.
    CodeShortcutType.replace ||
    CodeShortcutType.save ||
    CodeShortcutType.singleLineComment ||
    CodeShortcutType.multiLineComment => null,
    CodeShortcutType.find ||
    CodeShortcutType.findToggleMatchCase ||
    CodeShortcutType.findToggleRegex when !hasFind => null,
    _ => super.build(type),
  };
}

/// Runs [onShow] once when the selection toolbar mounts. The fork builds
/// the toolbar inside an overlay entry whose builder re-runs on every
/// entry rebuild; a state's [State.initState] runs once per inserted
/// entry, and a re-show of a toolbar still up rebuilds that entry in place.
class _SelectionToolbarShowHook extends StatefulWidget {
  const _SelectionToolbarShowHook({required this.onShow, required this.child});

  final Future<void> Function() onShow;
  final Widget child;

  @override
  State<_SelectionToolbarShowHook> createState() =>
      _SelectionToolbarShowHookState();
}

class _SelectionToolbarShowHookState extends State<_SelectionToolbarShowHook> {
  @override
  void initState() {
    super.initState();
    unawaited(widget.onShow());
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// A hidden find panel widget that implements PreferredSizeWidget.
/// This allows us to use re_editor's native search highlighting
/// while using our own NoteSearchBar UI for the search interface.
///
/// The fork hands the `findBuilder` a [CodeFindController]; the search UI
/// lives in the page's own `NoteSearchBar`, which the builder wires up
/// before returning, so this panel needs nothing from it.
class _HiddenFindPanel extends StatelessWidget implements PreferredSizeWidget {
  const _HiddenFindPanel();

  @override
  Size get preferredSize => Size.zero;

  @override
  Widget build(BuildContext context) {
    return const SizedBox.shrink();
  }
}
