import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../controllers/shell_search.dart';
import '../l10n/app_localizations.dart';
import 'automation_id.dart';

/// The search field at the end of the Mac's toolbar line, drawn by the shell
/// over the bar beneath it, which keeps clear of it (`ToolbarEnds`).
///
/// Its height is the toolbar's to give, so its text stops growing with the
/// zoom where the toolbar's does.
class ShellSearchField extends StatefulWidget {
  const ShellSearchField({
    super.key,
    required this.search,
    this.isNarrow = false,
    this.leavesEscape = _never,
    this.onTab = _never,
  });

  final ShellSearch search;

  /// Whether its hint is one short word: what it looks through, which tells it
  /// from the search in a note's text beneath it, would be cut.
  final bool isNarrow;

  /// Takes the keys on by a Tab; false leaves that to the framework, which
  /// goes by where things stand and knows nothing of what a search is for.
  final ValueGetter<bool> onTab;

  /// Whether an Escape is somebody else's now, though the field has the keys.
  final ValueGetter<bool> leavesEscape;

  static bool _never() => false;

  @override
  State<ShellSearchField> createState() => _ShellSearchFieldState();
}

class _ShellSearchFieldState extends State<ShellSearchField> {
  ShellSearch get _search => widget.search;

  /// While an input method composes, the keys are its own.
  bool get _isComposing {
    final composing = _search.text.value.composing;
    return composing.isValid && !composing.isCollapsed;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent || _isComposing) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final isAlone =
        !keyboard.isMetaPressed &&
        !keyboard.isControlPressed &&
        !keyboard.isAltPressed &&
        !keyboard.isShiftPressed;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape when !widget.leavesEscape():
        _search.escape();
      case LogicalKeyboardKey.arrowDown
          when isAlone && (_search.toHits?.call() ?? false):
        break;
      case LogicalKeyboardKey.tab when isAlone && widget.onTab():
        break;
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final name = widget.isNarrow ? l10n.search : l10n.searchNotes;
    final colors = Theme.of(context).colorScheme;
    final textScaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: ShellMetrics.toolbarMaxTextScale);
    const corners = BorderRadius.all(
      Radius.circular(ShellMetrics.searchFieldRadius),
    );
    const textStyle = TextStyle(
      fontSize: ShellMetrics.searchFieldTextSize,
      letterSpacing: 0,
    );
    final field = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: TextField(
        controller: _search.text,
        focusNode: _search.focus,
        textInputAction: TextInputAction.search,
        style: textStyle.copyWith(color: colors.onSurface),
        cursorHeight: textScaler.scale(ShellMetrics.searchFieldCaretHeight),
        decoration: InputDecoration.collapsed(
          hintText: name,
          hintStyle: textStyle.copyWith(color: colors.onSurfaceVariant),
        ),
        onChanged: _search.onChanged,
        onSubmitted: _search.onSubmitted,
        // Return searches, and whoever pressed it goes on typing.
        onEditingComplete: () {},
        // Whatever is clicked takes the keys where it has a use for them; a
        // click on the ground leaves the caret where it is, as on every Mac.
        onTapOutside: (_) {},
      ),
    );
    final box = ListenableBuilder(
      listenable: Listenable.merge([_search.text, _search.focus]),
      builder: (context, field) {
        final isEmpty = _search.text.text.isEmpty;
        return DecoratedBox(
          decoration: BoxDecoration(
            color: colors.surfaceContainerHigh,
            borderRadius: corners,
          ),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: corners,
              border: _search.focus.hasFocus
                  ? Border.all(
                      color: colors.primary,
                      width: ShellMetrics.focusRingWidth,
                    )
                  : null,
            ),
            child: Row(
              children: [
                const SizedBox(width: ShellMetrics.searchFieldInset),
                Icon(
                  Icons.search_rounded,
                  size: ShellMetrics.searchFieldGlyph,
                  color: colors.onSurfaceVariant,
                ),
                const SizedBox(width: ShellMetrics.searchFieldGlyphGap),
                Expanded(
                  // The hint names the field, and its label once a query
                  // stands in the hint's place: both would be said twice.
                  child: MergeSemantics(
                    // As high as what takes the click, for who asks by ear.
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Semantics(
                        identifier: SemanticsIds.searchField,
                        label: isEmpty ? null : name,
                        child: field,
                      ),
                    ),
                  ),
                ),
                if (isEmpty)
                  const SizedBox(width: ShellMetrics.searchFieldInset)
                else
                  _ClearButton(onPressed: _search.clear),
              ],
            ),
          ),
        );
      },
      child: field,
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: ShellMetrics.toolbarMaxTextScale,
      child: TextFieldTapRegion(
        child: MouseRegion(
          cursor: SystemMouseCursors.text,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _search.focus.requestFocus,
            child: Material(type: MaterialType.transparency, child: box),
          ),
        ),
      ),
    );
  }
}

class _ClearButton extends StatelessWidget {
  const _ClearButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => AutomationId(
    identifier: SemanticsIds.searchClear,
    child: IconButton(
      icon: const Icon(Icons.cancel_rounded),
      iconSize: ShellMetrics.searchFieldGlyph,
      color: Theme.of(context).colorScheme.onSurfaceVariant,
      padding: EdgeInsets.zero,
      constraints: const BoxConstraints.tightFor(
        width: ShellMetrics.searchFieldHeight,
        height: ShellMetrics.searchFieldHeight,
      ),
      // Round like the field's end, which its hover would stick out of.
      style: IconButton.styleFrom(shape: const CircleBorder()),
      tooltip: AppLocalizations.of(context)!.clearSearch,
      onPressed: onPressed,
    ),
  );
}
