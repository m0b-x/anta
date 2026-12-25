part of '../form_rows.dart';

/// The add row's typing twin: `[glyph] field [trailing]` — a word list's
/// composer, the term sheet's fields. A sibling of [FormSearchRow], not a
/// generalisation of it: it never searches, keeps no clear button of its own
/// and can keep the keyboard up across submits.
///
/// The field is collapsed but padded to the row's height, so the whole row is
/// its target. A disabled row dims in place and takes no input; it is never
/// hidden, so nothing below it moves.
class FormEntryRow extends FormDividedRow {
  final IconData glyph;
  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hint;
  final bool enabled;

  /// Above one, the field grows with its lines to this many and then scrolls
  /// inside itself. The row stands at its one-line height until there is a
  /// second line, and the glyph and the row's end stay on the first: only the
  /// text typed moves.
  final int maxLines;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;

  /// Caps what can be typed; no counter is drawn — a row has no line for it.
  final int? maxLength;

  /// For a cap [maxLength] cannot express — the composer counts a line's
  /// text, not its keywords.
  final List<TextInputFormatter>? inputFormatters;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// The keyboard the field raises; null is the platform's text keyboard.
  final TextInputType? keyboardType;

  /// False turns off autocorrect and the suggestion strip, for a field read
  /// as typed — a label or a pattern a reader matches character for
  /// character.
  final bool autocorrect;

  /// Lets a long hint wrap to this many lines rather than be cut; null keeps
  /// it to the field's one. The field keeps the hint's height while text is
  /// typed, so the row never shrinks under the caret.
  final int? hintMaxLines;

  /// Every hint the row may show while it stays open — a key whose hint
  /// follows a mode. The row is as tall as the tallest of them, so a swap
  /// never moves what stands under it.
  final List<String>? hintTemplates;

  /// The room the field asks around its caret when typing scrolls it into
  /// view. A sheet that reveals the field itself hands its own here, so the
  /// first keystroke does not scroll again to a different place.
  final EdgeInsets scrollPadding;

  /// Enter submits and leaves the keyboard up, so a list can be typed term
  /// after term without reaching for the field again.
  final bool keepFocusOnSubmit;

  /// A second target at the row's end (the composer's Done), a sibling of the
  /// field's node.
  final FormTrailingButton? trailingButton;

  /// Keeps [trailingButton]'s slot while no button is shown, for a row whose
  /// button comes and goes with its text: the field never changes width under
  /// the caret. False, a row without a button ends at
  /// [FormMetrics.rowEndPadding].
  final bool reserveTrailingSlot;

  /// Lands on the field's own text-field node, which is what a device script
  /// types into by id.
  final String? identifier;

  const FormEntryRow({
    super.key,
    required this.glyph,
    required this.controller,
    required this.hint,
    this.focusNode,
    this.enabled = true,
    this.maxLines = 1,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.maxLength,
    this.inputFormatters,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.autocorrect = true,
    this.hintMaxLines,
    this.hintTemplates,
    this.scrollPadding = FormMetrics.fieldScrollPadding,
    this.keepFocusOnSubmit = false,
    this.trailingButton,
    this.reserveTrailingSlot = false,
    this.identifier,
  });

  @override
  double get dividerIndent => FormMetrics.dividerIndentGlyph;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textStyle = FormLabelValue.labelStyle(colorScheme.onSurface);
    final grows = maxLines > 1;
    InputDecoration decorationFor(String hint) => InputDecoration(
      isCollapsed: true,
      border: InputBorder.none,
      contentPadding: FormMetrics.searchFieldPadding,
      hintText: hint,
      // A field of several lines would let its hint take them all, and stand
      // taller empty than with a line typed in it.
      hintMaxLines: hintMaxLines ?? (grows ? 1 : null),
      hintStyle: textStyle.copyWith(color: colorScheme.onSurfaceVariant),
    );
    Widget field = TextField(
      controller: controller,
      focusNode: focusNode,
      enabled: enabled,
      minLines: grows ? 1 : null,
      maxLines: maxLines,
      textInputAction: textInputAction,
      textCapitalization: textCapitalization,
      keyboardType: keyboardType,
      autocorrect: autocorrect,
      enableSuggestions: autocorrect,
      scrollPadding: scrollPadding,
      maxLength: maxLength,
      buildCounter:
          (_, {required currentLength, required isFocused, maxLength}) => null,
      inputFormatters: inputFormatters,
      style: textStyle,
      decoration: decorationFor(hint),
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      // The default completion drops focus after a submit; an empty one keeps
      // the keyboard where the next term is typed.
      onEditingComplete: keepFocusOnSubmit ? () {} : null,
    );
    // As in FormSearchRow: the hint names the field while it is empty, the
    // label only once text replaces it, or TalkBack would say it twice.
    field = ListenableBuilder(
      listenable: controller,
      builder: (context, field) => MergeSemantics(
        child: Semantics(
          label: controller.text.isEmpty ? null : hint,
          child: field,
        ),
      ),
      child: field,
    );
    if (identifier case final id?) {
      field = AutomationId(identifier: id, child: field);
    }
    if (hintTemplates case final templates?) {
      // Empty twins of the field laid out under it, never seen, focused or
      // read: the slot is as tall as the tallest hint, and the field keeps
      // its top, so neither the text nor the glyph moves on a swap.
      field = Stack(
        children: [
          for (final template in templates)
            ExcludeSemantics(
              child: ExcludeFocus(
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0,
                    child: TextField(
                      style: textStyle,
                      decoration: decorationFor(template),
                    ),
                  ),
                ),
              ),
            ),
          field,
        ],
      );
    }
    final button = trailingButton;
    final Widget end = button != null
        ? IgnorePointer(ignoring: !enabled, child: button)
        : reserveTrailingSlot
        ? const SizedBox.square(dimension: FormMetrics.trailingButtonSize)
        : const SizedBox(width: FormMetrics.rowEndPadding);
    final firstLine = math.max(
      FormMetrics.rowMinHeight,
      MediaQuery.textScalerOf(context).scale(FormMetrics.labelSize) *
              textStyle.height! +
          FormMetrics.searchFieldPadding.vertical,
    );
    Widget onFirstLine(Widget child) => grows
        ? SizedBox(
            height: firstLine,
            child: Center(widthFactor: 1, child: child),
          )
        : child;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: FormMetrics.rowMinHeight),
      child: Padding(
        padding: const EdgeInsets.only(left: RowMetrics.groupInset),
        child: Row(
          crossAxisAlignment: grows
              ? CrossAxisAlignment.start
              : CrossAxisAlignment.center,
          children: [
            onFirstLine(FormGlyph(icon: glyph)),
            const SizedBox(width: FormMetrics.gap),
            Expanded(child: field),
            onFirstLine(end),
          ],
        ),
      ),
    );
    return enabled
        ? row
        : Opacity(opacity: FormMetrics.disabledOpacity, child: row);
  }
}
