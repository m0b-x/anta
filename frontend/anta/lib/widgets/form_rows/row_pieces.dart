part of '../form_rows.dart';

/// What a row does that opens a picker, a menu or a sheet of its own: [anchor]
/// is the row's context, for what opens to stand beside.
typedef FormRowOpener = void Function(BuildContext anchor);

/// Settles who has the keys before [control], or a row around it, opens
/// something over its form. Called by every row with an `onOpen`; a control of
/// another kind calls it itself.
///
/// The phone drops the focus, or a field would have it again as that closes and
/// raise the keyboard. The Mac hands it to [control] ([giveKeysTo]), which a
/// click alone does not: with none, Tab would start over at the sheet's ✕ after
/// each pick.
void settleFormFocus(BuildContext control) => MacLayout.active
    ? giveKeysTo(control)
    : FocusManager.instance.primaryFocus?.unfocus();

/// The tap of a row in [context]: its [onOpen] where it has one, else [onTap].
VoidCallback? _tapOf(
  BuildContext context,
  VoidCallback? onTap,
  FormRowOpener? onOpen, {
  required bool dropsFocus,
}) => onOpen == null
    ? onTap
    : () {
        if (dropsFocus || MacLayout.active) settleFormFocus(context);
        onOpen(context);
      };

/// What a row that can open something is built by: [builder] is given what its
/// opener takes for the anchor, and on the Mac the row wears a tint while the
/// popover beside it is open.
class _OpenerRow extends StatelessWidget {
  const _OpenerRow({required this.builder});

  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) =>
      MacLayout.active ? TintedSheetAnchor(builder: builder) : builder(context);
}

/// The ink well a row is, in its [FocusRing]. On the Mac the line says alone
/// that the row has the keys, without Material's grey under it, and the
/// pointer's tint is one that stands off the sheet round the group.
class _RowWell extends StatelessWidget {
  const _RowWell({super.key, required this.onTap, required this.child});

  final VoidCallback? onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return FocusRing(
      child: InkWell(
        onTap: onTap,
        focusColor: MacLayout.active ? Colors.transparent : null,
        hoverColor: MacLayout.active
            ? scheme.onSurface.withValues(
                alpha: scheme.brightness == Brightness.light
                    ? ShellMetrics.formRowHoverLight
                    : ShellMetrics.formRowHoverDark,
              )
            : null,
        child: child,
      ),
    );
  }
}

/// The width a one-line row leaves its trailing text: all of it but the gap
/// before it, so the text never overflows and the label takes what is left.
double _besideGap(double width) =>
    width > FormMetrics.gap ? width - FormMetrics.gap : 0;

/// [text] laid out as its `Text` lays it out under [context] — the ambient
/// default style and bold-text setting merged in, the text scale, the
/// direction — so a width read off it is the width the drawn text has: what
/// a row reads to decide, from its label alone, whether a control stands
/// beside the label or under it. [maxLines] clamps it with an ellipsis at
/// [maxWidth], as a clamped `Text` is drawn. The caller disposes it.
TextPainter measureFormText(
  BuildContext context,
  String text,
  TextStyle style, {
  int? maxLines,
  double maxWidth = double.infinity,
}) {
  var effective = DefaultTextStyle.of(context).style.merge(style);
  if (MediaQuery.boldTextOf(context)) {
    effective = effective.merge(const TextStyle(fontWeight: FontWeight.bold));
  }
  return TextPainter(
    text: TextSpan(text: text, style: effective),
    textDirection: Directionality.of(context),
    textScaler: MediaQuery.textScalerOf(context),
    locale: Localizations.maybeLocaleOf(context),
    maxLines: maxLines,
    ellipsis: maxLines == null ? null : '…',
  )..layout(maxWidth: maxWidth);
}

class FormLabelValue extends StatelessWidget {
  final String label;
  final String? value;

  final Widget? valueLeading;
  final Color? labelColor;
  final Color? valueColor;
  final FontWeight labelWeight;

  /// False keeps the pair on one line whatever the width: the label
  /// ellipsizes on its line and the value — one line too — is never dropped
  /// under it. For a list that sizes its rows by kind (the overview's exact
  /// extents), where a row's height must never depend on its text.
  final bool wrap;

  /// Every value the row can show while it stays open — a menu's answers.
  /// When any of them would drop under the label at the width the pair is
  /// given, the pair is drawn stacked whatever its own value, so an answer
  /// that fits beside the label never leaves a one-line row in a slot sized
  /// for one that does not. Null decides by the value alone; a [wrap] false
  /// pair never stacks and ignores them.
  final List<String>? valueTemplates;

  /// The labels of the rows this pair shares its form with: whether a value
  /// drops under the label is judged against the widest of [label] and
  /// these, so rows with a short and a long label stand stacked or beside
  /// together. Null judges by [label] alone; with no [valueTemplates] the
  /// pair's own value is the one judged. A [wrap] false pair ignores them.
  final List<String>? labelTemplates;

  /// Clamps a wrapping label to this many lines with an ellipsis, for a
  /// label the user wrote — a note's title — that may be one long word; null
  /// lets it wrap whole. A [wrap] false pair is one line whatever this says.
  final int? labelMaxLines;

  /// Keeps the value to one line with an ellipsis, in the room the label
  /// leaves beside it: for a value that carries a name the user wrote (the
  /// Filters sheet's saved filter), where a long one would drop under the
  /// label and the row's height would follow the name. Whether the value
  /// stands beside the label or under it is then decided by
  /// [valueTemplates] alone — the words the row must show whole — never by
  /// the value's own width.
  final bool valueSingleLine;

  /// The lines a wrapping value may take before it ellipsizes, null for as many
  /// as it needs; one that is kept to a line, by [wrap] or [valueSingleLine],
  /// ignores it.
  final int? valueMaxLines;

  const FormLabelValue({
    super.key,
    required this.label,
    this.value,
    this.valueLeading,
    this.labelColor,
    this.valueColor,
    this.labelWeight = FontWeight.w400,
    this.wrap = true,
    this.valueTemplates,
    this.labelTemplates,
    this.labelMaxLines,
    this.valueSingleLine = false,
    this.valueMaxLines = FormMetrics.valueMaxLines,
  }) : assert(
         (valueTemplates == null && labelTemplates == null) ||
             valueLeading == null,
         'the templates are measured as text alone',
       ),
       assert(
         !valueSingleLine || valueTemplates != null,
         'a single-line value is placed by its templates',
       );

  /// The label's style — [FormMetrics.labelSize] on its 20 px line — as one
  /// definition, so a row that has to measure a label the way it is drawn
  /// (the stepper row, deciding whether its label fits beside the stepper)
  /// measures the same text.
  static TextStyle labelStyle(
    Color color, {
    FontWeight weight = FontWeight.w400,
  }) {
    return TextStyle(
      fontSize: FormMetrics.labelSize,
      height: FormMetrics.labelLineHeight / FormMetrics.labelSize,
      fontWeight: weight,
      color: color,
    );
  }

  /// The value's style as [build] draws it, so [valueWidth] measures the
  /// same text.
  static TextStyle _valueStyle(Color color) => TextStyle(
    fontSize: FormMetrics.labelSize,
    height: FormMetrics.labelLineHeight / FormMetrics.labelSize,
    fontWeight: FontWeight.w400,
    color: color,
    fontFeatures: const [FontFeature.tabularFigures()],
  );

  /// [value]'s width on one line as a pair under [context] draws it — its
  /// style, the text scale, the bold-text setting: what a row that reserves
  /// its height over a few of many values ranks them by, since the widest
  /// is the one that wraps first and characters are no measure of width
  /// (the check editor's notice rows, EP).
  static double valueWidth(BuildContext context, String value) {
    final painter = measureFormText(
      context,
      value,
      _valueStyle(Colors.transparent),
    );
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// Whether one of [templates] would drop under the label — the widest of
  /// [label] and [labelTemplates] — at [width]: the wrap's own test, on the
  /// label and the value as they are drawn.
  bool _anyDrops(
    BuildContext context,
    List<String> templates,
    TextStyle valueStyle,
    double width,
  ) {
    var labelWidth = 0.0;
    for (final text in [label, ...?labelTemplates]) {
      final labelPainter = measureFormText(
        context,
        text,
        labelStyle(Colors.transparent, weight: labelWeight),
      );
      labelWidth = math.max(labelWidth, math.min(labelPainter.width, width));
      labelPainter.dispose();
    }
    for (final template in templates) {
      final painter = measureFormText(context, template, valueStyle);
      final valueWidth = math.min(painter.width, width);
      painter.dispose();
      if (labelWidth + FormMetrics.gap + valueWidth - width >
          precisionErrorTolerance) {
        return true;
      }
    }
    return false;
  }

  /// How tall the tallest of [valueTemplates] stands once stacked under the
  /// label at [width], clamped as the value is: the floor of a stacked
  /// value's cell, so the row is one height whichever template it shows —
  /// one that wraps to two lines (a month's name at 2.0, the chart's Dates
  /// row) sizes the row for all. Measured rather than laid out under the
  /// value, so a row's text is still found once and spoken once; templates
  /// of one line give the value's own height and change nothing.
  double _tallestValue(BuildContext context, TextStyle style, double width) {
    var tallest = 0.0;
    for (final template in valueTemplates ?? const <String>[]) {
      final painter = measureFormText(
        context,
        template,
        style,
        maxLines: valueSingleLine ? 1 : valueMaxLines,
        maxWidth: width,
      );
      tallest = math.max(tallest, painter.height);
      painter.dispose();
    }
    return tallest;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final labelLines = wrap ? labelMaxLines : 1;
    final labelText = Text(
      label,
      maxLines: labelLines,
      overflow: labelLines == null ? null : TextOverflow.ellipsis,
      style: labelStyle(
        labelColor ?? colorScheme.onSurface,
        weight: labelWeight,
      ),
    );
    final valueString = value;
    if (valueString == null) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: FormMetrics.pairVerticalPadding,
        ),
        child: labelText,
      );
    }
    final valueStyle = _valueStyle(valueColor ?? colorScheme.onSurfaceVariant);
    final valueLines = wrap && !valueSingleLine ? valueMaxLines : 1;
    final valueText = Text(
      valueString,
      maxLines: valueLines,
      overflow: valueLines == null ? null : TextOverflow.ellipsis,
      style: valueStyle,
    );
    final leading = valueLeading;
    final valueCell = leading == null
        ? valueText
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              leading,
              const SizedBox(width: 8),
              Flexible(child: valueText),
            ],
          );
    if (!wrap) {
      return Padding(
        padding: const EdgeInsets.symmetric(
          vertical: FormMetrics.pairVerticalPadding,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) => Row(
            children: [
              Expanded(child: labelText),
              SizedBox(width: FormMetrics.gap),
              ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: _besideGap(constraints.maxWidth),
                ),
                child: valueCell,
              ),
            ],
          ),
        ),
      );
    }
    final templates =
        valueTemplates ?? (labelTemplates == null ? null : [valueString]);
    return Padding(
      padding: const EdgeInsets.symmetric(
        vertical: FormMetrics.pairVerticalPadding,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) =>
            templates != null &&
                _anyDrops(context, templates, valueStyle, constraints.maxWidth)
            // The geometry the wrap gives a value that dropped: the label,
            // the run spacing, the value at the start.
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                    child: labelText,
                  ),
                  const SizedBox(height: FormMetrics.pairRunSpacing),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: constraints.maxWidth,
                      minHeight: _tallestValue(
                        context,
                        valueStyle,
                        constraints.maxWidth,
                      ),
                    ),
                    child: valueCell,
                  ),
                ],
              )
            : valueSingleLine
            // The templates fit beside the label, so the label holds its
            // one line and the value takes what is left of it.
            ? Row(
                children: [
                  labelText,
                  SizedBox(width: FormMetrics.gap),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: valueCell,
                    ),
                  ),
                ],
              )
            : Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: FormMetrics.gap,
                runSpacing: FormMetrics.pairRunSpacing,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                    child: labelText,
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: constraints.maxWidth),
                    child: valueCell,
                  ),
                ],
              ),
      ),
    );
  }
}

class FormGlyph extends StatelessWidget {
  final IconData icon;
  final Color? color;

  const FormGlyph({super.key, required this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    return Icon(
      icon,
      size: FormMetrics.glyphSize,
      color: color ?? Theme.of(context).colorScheme.primary,
    );
  }
}

/// A glyph at a row's end in the chevron's place, on
/// [FormMetrics.trailingIconSize] — what a row wears when its end shows
/// what a tap does to the rows around it (a disclosure's ▾ / ▴, a fold
/// glyph) rather than that it opens somewhere, which is [FormChevron]'s.
class FormTrailingGlyph extends StatelessWidget {
  final IconData icon;
  final Color? color;

  const FormTrailingGlyph({super.key, required this.icon, this.color});

  @override
  Widget build(BuildContext context) {
    return Icon(
      icon,
      size: FormMetrics.trailingIconSize,
      color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
    );
  }
}

class FormChevron extends StatelessWidget {
  const FormChevron({super.key});

  @override
  Widget build(BuildContext context) {
    return Icon(
      Icons.chevron_right,
      size: FormMetrics.chevronSize,
      color: Theme.of(context).colorScheme.outline,
    );
  }
}

/// The colour dot before a row's value — a `valueLeading:` — which is how
/// Icon & color reads back the colour an event or a template wears.
///
/// One widget on [FormMetrics.valueDotSize], so a colour dot is the same dot
/// on every row that shows one. Kept out of semantics: the row announces its
/// value, and a colour has no name to add to it.
class FormValueDot extends StatelessWidget {
  final Color color;

  const FormValueDot({super.key, required this.color});

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Container(
        width: FormMetrics.valueDotSize,
        height: FormMetrics.valueDotSize,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      ),
    );
  }
}

class FormTrailingButton extends StatelessWidget {
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final Color? color;

  /// The glyph while [onPressed] is null, for a button on a ground other
  /// than the surface — the practice band's `primaryContainer` — where the
  /// theme's disabled grey, an `onSurface` tint, reads as a foreign colour.
  final Color? disabledColor;

  /// A `SemanticsIds` value for a button a device script has to hit by id —
  /// the Saved filter row's bookmark, a preset's ⋮ — whose tooltip changes
  /// with the locale and, for the bookmark, with the state.
  final String? identifier;

  /// Narrower than the square for a pair that has to fit a pinned row — the
  /// practice band's back and forward (D87) — where two full targets would
  /// wrap the line beside them; the height stays the 48 dp target.
  double get width => _width ?? FormMetrics.trailingButtonSize;
  final double? _width;

  const FormTrailingButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.color,
    this.disabledColor,
    this.identifier,
    double? width,
  }) : _width = width;

  @override
  Widget build(BuildContext context) {
    final button = SizedBox(
      width: width,
      height: FormMetrics.trailingButtonSize,
      child: IconButton(
        tooltip: tooltip,
        iconSize: FormMetrics.trailingIconSize,
        color: color ?? Theme.of(context).colorScheme.outline,
        disabledColor: disabledColor,
        icon: Icon(icon),
        onPressed: onPressed,
      ),
    );
    if (identifier case final id?) {
      return AutomationId(identifier: id, child: button);
    }
    return button;
  }
}

/// A row's switch, laid out as well as drawn at [FormMetrics.switchScale]: a
/// paint-only scale would leave Material's box to set the row's height. For a
/// row of another kit too: on the Mac it is smaller than Material's.
///
/// Its box there is 45 wide round a track of 39, with 3 of Material's own air
/// at either side. The form rows align the box; a row whose spec puts the track
/// at an inset sets the box 3 nearer to the edge.
class FormSwitch extends StatelessWidget {
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// Padded for a switch that is a target of its own beside its row's, and
  /// shrunk for one whose whole row toggles it.
  final MaterialTapTargetSize tapTargetSize;

  const FormSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.tapTargetSize = MaterialTapTargetSize.padded,
  });

  /// The height of Material's switch at each of its target sizes, which has
  /// no public name.
  static const double _shrunkHeight = 40;
  static const double _paddedHeight = 48;

  @override
  Widget build(BuildContext context) {
    final toggle = Switch(
      value: value,
      onChanged: onChanged,
      materialTapTargetSize: tapTargetSize,
    );
    final scale = FormMetrics.switchScale;
    if (scale == 1) return toggle;
    final height = switch (tapTargetSize) {
      MaterialTapTargetSize.shrinkWrap => _shrunkHeight,
      MaterialTapTargetSize.padded => _paddedHeight,
    };
    return SizedBox(
      height: height * scale,
      child: FittedBox(child: toggle),
    );
  }
}

/// The drag handle of a row that can be lifted — the [FormCheckRow.handle]
/// slot: the shared [ReorderHandle] every reorderable list in the app wears,
/// centred in a [FormMetrics.dragHandleSlot] target, as one semantics node
/// carrying its accessible name and its id.
///
/// [label] is a semantics label and never a `Tooltip`: a tooltip brings a
/// long-press recogniser, and holding still on the handle before dragging
/// would let it win the arena and kill the reorder (the palette sheet's
/// note). [index] wires the handle to the enclosing reorderable list; while
/// [enabled] is false the handle greys **in place** and drags nothing, so a
/// list that is locked (a search is live) keeps every row where it was.
class FormDragHandle extends StatelessWidget {
  final int? index;
  final bool enabled;
  final String label;
  final String? identifier;

  const FormDragHandle({
    super.key,
    this.index,
    this.enabled = true,
    required this.label,
    this.identifier,
  });

  @override
  Widget build(BuildContext context) {
    final handle = SizedBox.square(
      dimension: FormMetrics.dragHandleSlot,
      child: Center(
        child: Semantics(
          label: label,
          child: ReorderHandle(index: enabled ? index : null, enabled: enabled),
        ),
      ),
    );
    if (identifier case final id?) {
      return AutomationId(identifier: id, child: handle);
    }
    return MergeSemantics(child: handle);
  }
}
