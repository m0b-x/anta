part of '../form_rows.dart';

class FormActionRow extends FormDividedRow {
  final IconData glyph;
  final String label;
  final VoidCallback? onTap;

  /// [FormPickerRow.onOpen], for an action that opens something ("Add alert").
  final FormRowOpener? onOpen;

  /// [FormPickerRow.dropsFocus].
  final bool dropsFocus;
  final bool destructive;
  final String? identifier;

  /// Whether what a [FormActionRow.disclosure] row folds is open; null for
  /// an action.
  final bool? expanded;

  /// What a screen reader hears in place of [label] — "2 more in Gym",
  /// where the label alone does not say which group grows.
  final String? semanticsLabel;

  /// Keeps the label on one line with an ellipsis: for a label that carries
  /// a name the user wrote, where a second line would make the row's height
  /// depend on which name it shows.
  final bool singleLine;

  /// The glyph trails the label instead of leading it.
  final bool _trailingGlyph;

  final double? _dividerIndent;

  const FormActionRow({
    super.key,
    required this.glyph,
    required this.label,
    this.onTap,
    this.onOpen,
    this.dropsFocus = true,
    this.destructive = false,
    this.identifier,
    double? dividerIndent,
    this.singleLine = false,
  }) : assert(onTap == null || onOpen == null, 'a row has one tap'),
       _dividerIndent = dividerIndent,
       expanded = null,
       semanticsLabel = null,
       _trailingGlyph = false;

  /// `label ▾` — a row that shows or hides the rows of a group it ends ("2
  /// more", "Show less"): the label at the title column, under the rows'
  /// text it extends, the glyph at the row's end in the chevron's place, so
  /// it reads as the group's continuation rather than as one more action.
  ///
  /// [labelIndent] is where the label starts, and the hairline under it: the
  /// glyph indent in a group whose other rows carry a glyph and no avatar,
  /// and the title column where none is given.
  const FormActionRow.disclosure({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
    this.expanded,
    this.semanticsLabel,
    this.identifier,
    double? labelIndent,
  }) : destructive = false,
       onOpen = null,
       dropsFocus = true,
       _dividerIndent = labelIndent,
       singleLine = false,
       _trailingGlyph = true;

  @override
  double get dividerIndent =>
      _dividerIndent ??
      (_trailingGlyph
          ? FormMetrics.dividerIndentTitle
          : FormMetrics.dividerIndentGlyph);

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final color = destructive ? colorScheme.error : colorScheme.primary;
    final tap = _tapOf(context, onTap, onOpen, dropsFocus: dropsFocus);
    final enabled = tap != null;
    final text = Expanded(
      child: FormLabelValue(
        label: label,
        labelColor: color,
        labelWeight: FontWeight.w500,
        wrap: !singleLine,
      ),
    );
    final row = ConstrainedBox(
      constraints: BoxConstraints(minHeight: FormMetrics.rowMinHeight),
      child: Padding(
        padding: _trailingGlyph
            ? EdgeInsets.only(
                left: dividerIndent,
                right: FormMetrics.rowEndPadding,
              )
            : const EdgeInsets.only(
                left: RowMetrics.groupInset,
                right: FormMetrics.rowEndPadding,
              ),
        child: Row(
          children: _trailingGlyph
              ? [
                  text,
                  SizedBox(width: FormMetrics.gap),
                  FormTrailingGlyph(icon: glyph, color: color),
                ]
              : [
                  FormGlyph(icon: glyph, color: color),
                  SizedBox(width: FormMetrics.gap),
                  text,
                ],
        ),
      ),
    );
    if (_trailingGlyph) {
      // One node carrying the spoken label and the fold state; the visible
      // label alone would not say which group it opens.
      return Semantics(
        container: true,
        button: true,
        enabled: enabled,
        expanded: expanded,
        label: semanticsLabel ?? label,
        identifier: identifier,
        onTap: tap,
        child: ExcludeSemantics(
          child: Opacity(
            opacity: enabled ? 1 : FormMetrics.disabledOpacity,
            child: FocusRing(
              child: InkWell(onTap: tap, child: row),
            ),
          ),
        ),
      );
    }
    // An ink well with no tap is nothing to a screen reader: the row faded
    // to 38 % and was read out as plain text, with no word that it is an
    // action or that it is off. Said here, and inside the merge below, so
    // the role and the state land on the row's one node beside its label.
    final well = Semantics(
      button: true,
      enabled: enabled,
      child: Opacity(
        opacity: enabled ? 1 : FormMetrics.disabledOpacity,
        child: FocusRing(
          child: InkWell(onTap: tap, child: row),
        ),
      ),
    );
    if (identifier case final id?) {
      return AutomationId(identifier: id, child: well);
    }
    return well;
  }
}
