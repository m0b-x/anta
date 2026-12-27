part of '../note_search_bar.dart';

/// The places of the bar's controls in its order for ⇥: what is typed into
/// before what is pressed, though the replacement stands under the buttons.
enum _MacStop {
  query,
  replacement,
  count,
  previous,
  next,
  options,
  close,
  replaceOne,
  replaceAll;

  Widget around(Widget child) => FocusTraversalOrder(
    order: NumericFocusOrder(index.toDouble()),
    child: child,
  );
}

/// One row of the Mac's find bar, on the ground and the line of the markdown
/// bar whose place it has: the text under it does not move as one takes over
/// from the other.
class _MacRow extends StatelessWidget {
  const _MacRow({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    decoration: AppTheme.editorBarDecoration(
      Theme.of(context).colorScheme,
      standsOverText: true,
    ),
    padding: const EdgeInsets.symmetric(
      horizontal: NoteSearchMetrics.macSidePadding,
    ),
    child: SizedBox(
      height: NoteSearchMetrics.barHeight,
      child: Row(children: children),
    ),
  );
}

/// A field of the Mac's bar: a pill with its glyph before the text and, where
/// there is one, its [trailing] after it.
///
/// It gives way before any button beside it, so it stands in a [Flexible].
class _MacField extends StatelessWidget {
  const _MacField({
    required this.controller,
    required this.focusNode,
    required this.glyph,
    required this.hint,
    required this.action,
    required this.onChanged,
    this.identifier,
    this.trailing,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final IconData glyph;
  final String hint;
  final TextInputAction action;
  final ValueChanged<String> onChanged;
  final String? identifier;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final radius = BorderRadius.circular(NoteSearchMetrics.fieldRadius);
    final style = TextStyle(
      fontSize: NoteSearchMetrics.queryFontSize,
      color: colors.onSurface,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: NoteSearchMetrics.fieldMaxWidth),
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: NoteSearchMetrics.maxTextScaleForFixedExtent,
        child: FocusRing(
          borderRadius: radius,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.surfaceContainerHigh,
              borderRadius: radius,
            ),
            child: SizedBox(
              height: NoteSearchMetrics.fieldHeight,
              child: Row(
                children: [
                  // To the pointer a part of the field, as it looks.
                  MouseRegion(
                    cursor: SystemMouseCursors.text,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: focusNode.requestFocus,
                      excludeFromSemantics: true,
                      child: Padding(
                        padding: const EdgeInsetsDirectional.only(
                          start: NoteSearchMetrics.macFieldGlyphStart,
                          end: NoteSearchMetrics.macFieldGlyphGap,
                        ),
                        child: SizedBox(
                          height: NoteSearchMetrics.fieldHeight,
                          child: Icon(
                            glyph,
                            size: NoteSearchMetrics.macFieldGlyphSize,
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: _input(style, colors)),
                  if (trailing case final widget?) ...[
                    const SizedBox(width: NoteSearchMetrics.macFieldGap),
                    widget,
                  ],
                  const SizedBox(width: NoteSearchMetrics.macFieldGap),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _input(TextStyle style, ColorScheme colors) {
    final field = TextField(
      controller: controller,
      focusNode: focusNode,
      groupId: NoteSearchBar,
      // A menu or a panel of the bar gives the keys back to the field, where
      // the next letter has to go on with the query and not replace it. The
      // roads that do select it say so themselves.
      selectAllOnFocus: false,
      style: style,
      textAlignVertical: TextAlignVertical.center,
      decoration: InputDecoration(
        hintText: hint,
        hintMaxLines: 1,
        hintStyle: style.copyWith(color: colors.onSurfaceVariant),
        border: InputBorder.none,
        isCollapsed: true,
      ),
      onChanged: onChanged,
      // Material's own answer to Return gives up the keys.
      onEditingComplete: () {},
      textInputAction: action,
      autocorrect: false,
      enableSuggestions: false,
      keyboardType: TextInputType.text,
      textCapitalization: TextCapitalization.none,
      smartDashesType: SmartDashesType.disabled,
      smartQuotesType: SmartQuotesType.disabled,
      spellCheckConfiguration: const SpellCheckConfiguration.disabled(),
    );
    return SizedBox(
      height: NoteSearchMetrics.fieldHeight,
      // One node of its own either way: a field without one lends its name to
      // the whole bar, and VoiceOver draws its frame around both rows.
      child: identifier == null
          ? MergeSemantics(child: field)
          : AutomationId(identifier: identifier!, child: field),
    );
  }
}

/// *Replace* and *All*, labels at the size of the field beside them.
///
/// Both draw their focus as every button of the Mac's theme does, but the
/// filled one's ground is the line's own colour, so its line runs around it.
class _MacReplaceButton extends StatelessWidget {
  const _MacReplaceButton({
    required this.label,
    required this.isFilled,
    required this.onPressed,
  });

  final String label;
  final bool isFilled;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final style = ButtonStyle(
      minimumSize: WidgetStatePropertyAll(
        Size(0, NoteSearchMetrics.touchTarget),
      ),
      maximumSize: WidgetStatePropertyAll(
        Size(double.infinity, NoteSearchMetrics.touchTarget),
      ),
      padding: const WidgetStatePropertyAll(
        EdgeInsets.symmetric(horizontal: NoteSearchMetrics.macReplacePaddingH),
      ),
      textStyle: WidgetStatePropertyAll(
        Theme.of(context).textTheme.labelLarge!.copyWith(
          fontSize: NoteSearchMetrics.macReplaceFontSize,
          fontWeight: FontWeight.w500,
        ),
      ),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      visualDensity: VisualDensity.standard,
      side: WidgetStateProperty.resolveWith(
        (states) =>
            states.contains(WidgetState.focused) &&
                FocusManager.instance.highlightMode ==
                    FocusHighlightMode.traditional
            ? BorderSide(
                color: colors.primary,
                width: ShellMetrics.focusRingWidth,
                strokeAlign: isFilled ? _outside : BorderSide.strokeAlignInside,
              )
            : null,
      ),
    );
    final words = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: NoteSearchMetrics.macReplaceMaxTextScale,
      child: isFilled
          ? FilledButton(onPressed: onPressed, style: style, child: words)
          : OutlinedButton(onPressed: onPressed, style: style, child: words),
    );
  }

  /// A line's width of ground between the button and its focus line.
  static const double _outside = 3;
}

/// A choice of the options' menu that is on or off by itself, and is told as
/// one: the menu's other items are one of several.
class _MacOptionItem extends PopupMenuItem<String> {
  _MacOptionItem({
    required String super.value,
    required String label,
    required IconData icon,
    required this.checked,
  }) : super(
         height: FormMetrics.menuRowHeight,
         child: FormMenuItemRow(icon: icon, label: label, checked: checked),
       );

  final bool checked;

  @override
  PopupMenuItemState<String, _MacOptionItem> createState() =>
      _MacOptionItemState();
}

class _MacOptionItemState extends PopupMenuItemState<String, _MacOptionItem> {
  @override
  Widget buildSemantics({required Widget child}) => Semantics(
    role: SemanticsRole.menuItemCheckbox,
    enabled: widget.enabled,
    checked: widget.checked,
    button: true,
    child: child,
  );
}

/// ⇥ and ⇧⇥ between the bar's controls. The field they lead to is selected, as
/// in any form of the Mac; [onTab] sees to that before the keys move.
class _MacNextStopAction extends NextFocusAction {
  _MacNextStopAction(this.onTab);

  final VoidCallback onTab;

  @override
  bool invoke(NextFocusIntent intent) {
    onTab();
    return super.invoke(intent);
  }
}

class _MacPreviousStopAction extends PreviousFocusAction {
  _MacPreviousStopAction(this.onTab);

  final VoidCallback onTab;

  @override
  bool invoke(PreviousFocusIntent intent) {
    onTab();
    return super.invoke(intent);
  }
}

/// ⌘Z and ⇧⌘Z in the bar: straight after a replacement in the note that one is
/// meant, else a step of the field with the keys.
class _MacHistoryAction<T extends Intent> extends Action<T> {
  _MacHistoryAction({required this.isFieldFirst, required this.ofReplacement});

  final ValueGetter<bool> isFieldFirst;

  /// Takes a replacement back or brings it again, and says whether there was
  /// one.
  final ValueGetter<bool> ofReplacement;

  @override
  void invoke(T intent) {
    if (!isFieldFirst()) {
      if (!ofReplacement()) callingAction?.invoke(intent);
      return;
    }
    // A field whose steps are used up does nothing and does not say so.
    if (!_changesField(intent)) ofReplacement();
  }

  bool _changesField(T intent) {
    final field = primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>();
    if (field == null) return false;
    final before = field.textEditingValue.text;
    callingAction?.invoke(intent);
    return field.textEditingValue.text != before;
  }
}

/// What a key of the bar does, unless an input method is composing in the
/// field that has the keys: Return, Escape and the arrows are its own then.
class _MacKeyAction<T extends Intent> extends Action<T> {
  _MacKeyAction({required this.isComposing, required this.onInvoke});

  final ValueGetter<bool> isComposing;
  final VoidCallback onInvoke;

  @override
  bool isEnabled(T intent) => !isComposing();

  @override
  void invoke(T intent) => onInvoke();
}
