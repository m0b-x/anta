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
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: BoxConstraints(maxWidth: NoteSearchMetrics.fieldMaxWidth),
    child: MacPill(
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
                    color: Theme.of(context).colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: MacPillInput(
              controller: controller,
              focusNode: focusNode,
              groupId: NoteSearchBar,
              hint: hint,
              identifier: identifier,
              action: action,
              onChanged: onChanged,
            ),
          ),
          if (trailing case final widget?) ...[
            const SizedBox(width: NoteSearchMetrics.macFieldGap),
            widget,
          ],
          const SizedBox(width: NoteSearchMetrics.macFieldGap),
        ],
      ),
    ),
  );
}

/// *Replace* and *All*, labels at the size of the field beside them. Neither
/// is the filled one, which on the Mac is what Return does.
class _MacReplaceButton extends StatelessWidget {
  const _MacReplaceButton({
    required this.label,
    required this.onPressed,
    this.spokenLabel,
  });

  final String label;
  final VoidCallback? onPressed;

  /// For a [label] that says what it does only beside the other button.
  final String? spokenLabel;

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
              )
            : null,
      ),
    );
    return MediaQuery.withClampedTextScaling(
      maxScaleFactor: NoteSearchMetrics.macReplaceMaxTextScale,
      child: OutlinedButton(
        onPressed: onPressed,
        style: style,
        child: Text(
          label,
          semanticsLabel: spokenLabel,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ),
    );
  }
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

/// What a key of the bar does while [isOn]; it is somebody else's otherwise.
class _MacKeyAction<T extends Intent> extends Action<T> {
  _MacKeyAction({required this.isOn, required this.onInvoke});

  final ValueGetter<bool> isOn;
  final VoidCallback onInvoke;

  @override
  bool isEnabled(T intent) => isOn();

  @override
  void invoke(T intent) => onInvoke();
}
