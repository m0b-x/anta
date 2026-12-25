part of '../generator_sheet.dart';

/// The lines an insert would write, read back: the first two and the last,
/// numbered, in a card of one height whatever it shows
/// (`docs/bar-generator-roadmap.md` §3.6).
class _GeneratorPreview extends StatelessWidget {
  final GeneratorPlan plan;
  final List<int?> counterValues;

  /// Whether the series stands on lines of its own; otherwise it is one run
  /// of text, wrapped over the card, and its values are counted as items.
  final bool multiLine;

  /// The line limit, whose digits size the gutter once for every series.
  final int maxLines;

  /// What stands in the card while [plan] is empty.
  final String? emptyReason;

  const _GeneratorPreview({
    required this.plan,
    required this.counterValues,
    required this.multiLine,
    required this.maxLines,
    required this.emptyReason,
  });

  /// More of a one-line series than three lines hold on any phone: the rest
  /// would be shaped on every keystroke and never seen.
  static const int _joinedMaxCharacters = 1000;

  static TextScaler _scalerIn(BuildContext context) => MediaQuery.textScalerOf(
    context,
  ).clamp(maxScaleFactor: FormMetrics.generatorPreviewMaxTextScale);

  /// Whole pixels, as the text engine rounds a line up to them.
  static double _lineHeight(TextScaler scaler) =>
      (scaler.scale(FormMetrics.descriptionFontSize) *
              FormMetrics.descriptionLineHeight /
              FormMetrics.descriptionFontSize)
          .ceilToDouble();

  static double _labelHeight(BuildContext context) {
    final style = FormSectionLabel.textStyle(Theme.of(context))!;
    return (_scalerIn(context).scale(style.fontSize!) * style.height!)
            .ceilToDouble() +
        RowMetrics.sectionLabelBottomPadding;
  }

  static double _cardHeight(BuildContext context) =>
      _lineHeight(_scalerIn(context)) * FormMetrics.generatorPreviewLines +
      2 * FormMetrics.descriptionCellPadding;

  /// The preview's height at the text scale in use — the same for every
  /// series, so the sheet can decide whether to pin it before laying it out.
  static double heightIn(BuildContext context) =>
      _labelHeight(context) + _cardHeight(context);

  List<GeneratorRow> _rows() {
    final count = plan.rowCount;
    return [
      for (var i = 0; i < FormMetrics.generatorPreviewLines && i < count; i++)
        plan.rowAt(
          i == FormMetrics.generatorPreviewLines - 1 ? count - 1 : i,
          counterValues,
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final lines = multiLine
        ? l10n.generatorLines(plan.lineCount)
        : l10n.generatorItems(plan.lineCount);
    final count = plan.isCut ? l10n.generatorPreviewCut(lines) : lines;
    final reason = emptyReason;
    final rows = multiLine ? _rows() : const <GeneratorRow>[];
    final joined = multiLine
        ? ''
        : plan
              .render(counterValues)
              .characters
              .take(_joinedMaxCharacters)
              .toString();
    final spoken =
        reason ?? (multiLine ? rows.map((row) => row.text).join('\n') : joined);
    return Semantics(
      container: true,
      identifier: SemanticsIds.generatorPreview,
      label: '${l10n.preview}, $count\n$spoken',
      child: ExcludeSemantics(
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: _scalerIn(context)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: _labelHeight(context),
                child: FormSectionLabel(
                  text: l10n.preview,
                  trailing: count,
                  singleLine: true,
                ),
              ),
              Container(
                height: _cardHeight(context),
                padding: const EdgeInsets.symmetric(
                  horizontal: RowMetrics.groupInset,
                  vertical: FormMetrics.descriptionCellPadding,
                ),
                decoration: BoxDecoration(
                  color: colorScheme.rowGroup,
                  borderRadius: BorderRadius.circular(RowMetrics.groupRadius),
                ),
                child: reason != null
                    ? Center(child: FormCaption(text: reason, maxLines: 2))
                    : multiLine
                    ? _PreviewRows(rows: rows, maxLines: maxLines)
                    : Text(
                        joined,
                        maxLines: FormMetrics.generatorPreviewLines,
                        overflow: TextOverflow.ellipsis,
                        style: _textStyle(colorScheme),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static TextStyle _textStyle(ColorScheme colorScheme) => TextStyle(
    fontSize: FormMetrics.descriptionFontSize,
    height: FormMetrics.descriptionLineHeight / FormMetrics.descriptionFontSize,
    color: colorScheme.onSurface.withValues(
      alpha: MarkdownConstants.hintTextAlpha,
    ),
  );
}

/// [_GeneratorPreview]'s lines beside their numbers; a text around the
/// series has none.
class _PreviewRows extends StatelessWidget {
  final List<GeneratorRow> rows;
  final int maxLines;

  const _PreviewRows({required this.rows, required this.maxLines});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final numberStyle = TextStyle(
      fontSize: FormMetrics.counterSize,
      height: FormMetrics.descriptionLineHeight / FormMetrics.counterSize,
      color: colorScheme.onSurfaceVariant,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final widest = measureFormText(
      context,
      '0' * '$maxLines'.length,
      numberStyle,
    );
    final gutter = widest.width;
    widest.dispose();
    return Column(
      children: [
        for (final row in rows)
          SizedBox(
            height: _GeneratorPreview._lineHeight(
              MediaQuery.textScalerOf(context),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                SizedBox(
                  width: gutter,
                  child: Text(
                    row.number == null ? '' : '${row.number}',
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.end,
                    style: numberStyle,
                  ),
                ),
                const SizedBox(width: FormMetrics.generatorPreviewGutterGap),
                Expanded(
                  child: Text(
                    row.text,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _GeneratorPreview._textStyle(colorScheme),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
