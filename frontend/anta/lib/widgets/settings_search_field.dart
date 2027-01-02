import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../utils/settings_search.dart';
import 'automation_id.dart';
import 'form_rows.dart';
import 'settings_section_list.dart';

/// The words in the search field beside a pane of the Mac's panel. That field
/// is the only one there (G4 of `docs/macos-settings.md`): a page asks
/// [isAround] before it draws its own, and shows its rows by [queryFor].
class PaneSearch extends InheritedNotifier<ValueListenable<SettingsQuery>> {
  const PaneSearch({
    super.key,
    required ValueListenable<SettingsQuery> query,
    required super.child,
  }) : super(notifier: query);

  /// Whether the field beside the pane searches [context]'s page too. Never on
  /// the phone.
  static bool isAround(BuildContext context) =>
      context.getInheritedWidgetOfExactType<PaneSearch>() != null;

  /// What a page lists [sections] by: [own], the words in a field of its own,
  /// and where there are none those beside its pane. Words that no row of it
  /// has list all of them, for the column may have found the page by a word
  /// its rows have not (G19).
  static SettingsQuery queryFor(
    BuildContext context,
    List<SettingsSectionData> sections, {
    SettingsQuery own = SettingsQuery.empty,
  }) {
    final beside = context
        .dependOnInheritedWidgetOfExactType<PaneSearch>()
        ?.notifier
        ?.value;
    if (beside == null || beside.isEmpty || own.isNotEmpty) return own;
    final hasMatch = sections.any(
      (section) =>
          section.entries.isNotEmpty &&
          (matchesSettingsQuery(beside, [section.title]) ||
              section.entries.any(
                (entry) =>
                    matchSettingsEntry(
                      beside,
                      title: entry.title,
                      description: entry.description,
                      keywords: entry.keywords,
                    ) !=
                    null,
              )),
    );
    return hasMatch ? beside : SettingsQuery.empty;
  }
}

/// The search field used to filter long lists on settings pages: a 48 dp
/// target that grows with the text, its clear button a labelled 48 dp
/// button with an id of its own. Callers own the [controller] and decide
/// when the field is worth showing at all — see
/// `AppConstants.listSearchThreshold`.
///
/// In a pane of the Mac's panel it is a [PaneSearchField].
class SettingsSearchField extends StatefulWidget {
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String> onChanged;

  /// The `SemanticsIds` value a device script types into. Every page shares
  /// the default today; a page that needs its own passes it.
  final String identifier;

  const SettingsSearchField({
    super.key,
    required this.controller,
    required this.hint,
    required this.onChanged,
    this.identifier = SemanticsIds.settingsSearch,
  });

  /// The height the field lays out at under [context]'s text scale, for a
  /// host that pins it in a fixed-extent header (Markdown shortcuts): its
  /// text line plus the air that makes 48 dp at 1.0, never under 48.
  static double heightFor(BuildContext context) {
    final line =
        MediaQuery.textScalerOf(context).scale(FormMetrics.labelSize) *
        FormMetrics.labelLineHeight /
        FormMetrics.labelSize;
    return math.max(
      FormMetrics.rowMinHeight,
      line + FormMetrics.searchFieldPadding.vertical,
    );
  }

  @override
  State<SettingsSearchField> createState() => _SettingsSearchFieldState();
}

class _SettingsSearchFieldState extends State<SettingsSearchField> {
  late final FocusNode _focusNode;

  @override
  void initState() {
    super.initState();
    _focusNode = FocusNode();
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (PaneSearch.isAround(context)) {
      return PaneSearchField(
        controller: widget.controller,
        focusNode: _focusNode,
        hint: widget.hint,
        identifier: widget.identifier,
        onChanged: widget.onChanged,
      );
    }
    final colors = Theme.of(context).colorScheme;
    final hasText = widget.controller.text.isNotEmpty;
    final textStyle = TextStyle(
      fontSize: FormMetrics.labelSize,
      height: FormMetrics.labelLineHeight / FormMetrics.labelSize,
      color: colors.onSurface,
    );

    // 48 dp at 1.0 and the text's own line plus the same air above it: a
    // fixed box clipped the text at 2.0. The field is padded to the box's
    // height so a tap anywhere in it focuses the field.
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: colors.surfaceContainerLow,
        shape: StadiumBorder(side: BorderSide(color: colors.outlineVariant)),
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: FormMetrics.rowMinHeight),
        child: Padding(
          // While empty the hint runs to the end, so it keeps the start's
          // inset there; the clear button brings its own.
          padding: EdgeInsetsDirectional.only(
            start: RowMetrics.groupInset,
            end: hasText ? 0 : RowMetrics.groupInset,
          ),
          child: Row(
            children: [
              Icon(
                Icons.search_rounded,
                size: FormMetrics.glyphSize,
                color: colors.onSurfaceVariant,
              ),
              SizedBox(width: FormMetrics.gap),
              Expanded(
                child: AutomationId(
                  identifier: widget.identifier,
                  // The hint is the merged node's only label and leaves when
                  // text replaces it, so the field keeps it as a label while
                  // it holds text — only then: while empty the visible hint
                  // already labels it, and TalkBack would say it twice. Always
                  // wrapped, so the field's subtree never remounts on the
                  // first letter.
                  child: Semantics(
                    label: hasText ? widget.hint : null,
                    child: TextField(
                      controller: widget.controller,
                      focusNode: _focusNode,
                      onTapOutside: (_) => _focusNode.unfocus(),
                      style: textStyle,
                      decoration: InputDecoration(
                        isCollapsed: true,
                        border: InputBorder.none,
                        contentPadding: FormMetrics.searchFieldPadding,
                        hintText: widget.hint,
                        // `onSurfaceVariant` at full strength: the old 60 %
                        // read 3.05:1 in light, under AA.
                        hintStyle: textStyle.copyWith(
                          color: colors.onSurfaceVariant,
                        ),
                      ),
                      onChanged: (value) {
                        setState(() {});
                        widget.onChanged(value);
                      },
                      textInputAction: TextInputAction.search,
                      autocorrect: false,
                      enableSuggestions: false,
                      smartDashesType: SmartDashesType.disabled,
                      smartQuotesType: SmartQuotesType.disabled,
                    ),
                  ),
                ),
              ),
              // No slot while empty: the hint takes the whole width to the
              // end inset, so a longer hint at 2.0 on a small phone is not
              // cut short by a button with nothing to clear. The
              // first letter shrinks the field from its end, away from the
              // caret, so nothing typed moves. Inside the field's tap region,
              // or `onTapOutside` would drop the focus and the keyboard on a
              // clear.
              if (hasText)
                TextFieldTapRegion(
                  child: FormTrailingButton(
                    icon: Icons.close_rounded,
                    tooltip: AppLocalizations.of(context)!.clearSearch,
                    color: colors.onSurfaceVariant,
                    identifier: SemanticsIds.settingsSearchClear,
                    onPressed: () {
                      widget.controller.clear();
                      setState(() {});
                      widget.onChanged('');
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The search field of the Mac's panel, over its column and over a list of a
/// page in its pane: the look of the window's own (`ShellSearchField`), whose
/// text stops growing with the zoom where the bars' does.
class PaneSearchField extends StatelessWidget {
  const PaneSearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.identifier,
    required this.onChanged,
    this.onEnter,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;
  final String identifier;
  final ValueChanged<String> onChanged;

  /// Goes to what was found, by Return or ↓; null where the keys stay.
  final VoidCallback? onEnter;

  /// Escape clears the words first, and only then is the panel's. It is the
  /// press that counts: no repeat of a key held down comes here.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final TextEditingValue(:text, :composing) = controller.value;
    if (event is! KeyDownEvent || composing.isValid && !composing.isCollapsed) {
      return KeyEventResult.ignored;
    }
    switch (event.logicalKey) {
      case LogicalKeyboardKey.escape when text.isNotEmpty:
        _clear();
      case LogicalKeyboardKey.arrowDown ||
              LogicalKeyboardKey.enter ||
              LogicalKeyboardKey.numpadEnter
          when onEnter != null:
        onEnter!();
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  void _clear() {
    controller.clear();
    onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const corners = BorderRadius.all(
      Radius.circular(ShellMetrics.searchFieldRadius),
    );
    final style = theme.textTheme.bodyLarge!.copyWith(
      fontSize: ShellMetrics.searchFieldTextSize,
      letterSpacing: 0,
      color: colors.onSurface,
    );
    final caret = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: ShellMetrics.toolbarMaxTextScale)
        .scale(ShellMetrics.searchFieldCaretHeight);
    final field = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      onKeyEvent: _onKey,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        textInputAction: TextInputAction.search,
        style: style,
        cursorHeight: caret,
        autocorrect: false,
        enableSuggestions: false,
        smartDashesType: SmartDashesType.disabled,
        smartQuotesType: SmartQuotesType.disabled,
        decoration: InputDecoration.collapsed(
          hintText: null,
          hint: ExcludeSemantics(
            child: Text(
              hint,
              style: style.copyWith(color: colors.onSurfaceVariant),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
        onChanged: onChanged,
        onEditingComplete: () {},
        onTapOutside: (_) {},
      ),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: ShellMetrics.toolbarMaxTextScale,
      child: TextFieldTapRegion(
        child: MouseRegion(
          cursor: SystemMouseCursors.text,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: focusNode.requestFocus,
            child: Material(
              type: MaterialType.transparency,
              child: ListenableBuilder(
                listenable: Listenable.merge([controller, focusNode]),
                builder: (context, field) => Container(
                  height: ShellMetrics.searchFieldHeight,
                  decoration: BoxDecoration(
                    color: colors.surfaceContainerHigh,
                    borderRadius: corners,
                  ),
                  foregroundDecoration: focusNode.hasFocus
                      ? BoxDecoration(
                          borderRadius: corners,
                          border: Border.all(
                            color: colors.primary,
                            width: ShellMetrics.focusRingWidth,
                          ),
                        )
                      : const BoxDecoration(),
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
                        child: MergeSemantics(
                          // As high as what takes the click.
                          child: Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: Semantics(
                              identifier: identifier,
                              label: hint,
                              child: field,
                            ),
                          ),
                        ),
                      ),
                      if (controller.text.isEmpty)
                        const SizedBox(width: ShellMetrics.searchFieldInset)
                      else
                        _PaneClearButton(onPressed: _clear),
                    ],
                  ),
                ),
                child: field,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// No stop of Tab, which goes from the field to what it found; the keyboard
/// clears by Escape.
class _PaneClearButton extends StatelessWidget {
  const _PaneClearButton({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ExcludeFocus(
    child: AutomationId(
      identifier: SemanticsIds.settingsSearchClear,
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
    ),
  );
}
