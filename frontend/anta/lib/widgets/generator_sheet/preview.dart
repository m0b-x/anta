part of '../generator_sheet.dart';

/// What the preview shows of a plan, built once with it: the sheet is rebuilt
/// on every keyboard frame, and reads this.
class _PreviewContent {
  /// The first two rows and the last; empty for a series in one run.
  final List<GeneratorRow> rows;

  /// The start of a series whose separator breaks no line, or null for one
  /// that stands on lines of its own.
  final String? joined;
  final int lineCount;
  final bool isCut;

  const _PreviewContent._({
    required this.rows,
    required this.joined,
    required this.lineCount,
    required this.isCut,
  });

  factory _PreviewContent.of(
    GeneratorPlan plan, {
    required String separator,
    required List<int?> counterValues,
  }) {
    const shown = FormMetrics.generatorPreviewLines;
    final count = plan.rowCount;
    final ownLines = separator.contains('\n');
    return _PreviewContent._(
      rows: [
        if (ownLines)
          for (var i = 0; i < shown && i < count; i++)
            plan.rowAt(i == shown - 1 ? count - 1 : i, counterValues),
      ],
      joined: ownLines ? null : _joined(plan, separator, counterValues),
      lineCount: plan.lineCount,
      isCut: plan.isCut,
    );
  }

  /// Stands for a line break in a value, which is drawn on one line. A glyph
  /// of the icon font: a "↵" is the system font's to draw or not.
  static const IconData _lineBreakGlyph = Icons.keyboard_return_rounded;

  /// [text] as the preview draws it, each line break its mark.
  static TextSpan drawn(String text, ColorScheme colorScheme) {
    final mark = TextSpan(
      text: String.fromCharCode(_lineBreakGlyph.codePoint),
      style: TextStyle(
        fontFamily: _lineBreakGlyph.fontFamily,
        package: _lineBreakGlyph.fontPackage,
        color: colorScheme.onSurfaceVariant,
      ),
    );
    final lines = text.split(GeneratorPlan.lineBreak);
    return TextSpan(
      children: [
        TextSpan(text: lines.first),
        for (final line in lines.skip(1)) ...[
          const TextSpan(text: ' '),
          mark,
          TextSpan(text: ' $line'),
        ],
      ],
    );
  }

  /// [text] as a screen reader is told it: a break between two rows is only
  /// a pause, so one inside a row is a word.
  static String spoken(String text, AppLocalizations l10n) =>
      text.replaceAll(GeneratorPlan.lineBreak, ' ${l10n.newLine} ');

  /// More of a one-line series than three lines hold on any phone: the rest
  /// would be written and shaped on every keystroke and never seen.
  static const int _joinedMaxCharacters = 1000;

  static String _joined(
    GeneratorPlan plan,
    String separator,
    List<int?> counterValues,
  ) {
    final out = StringBuffer();
    for (var i = 0; i < plan.rowCount; i++) {
      if (out.length >= _joinedMaxCharacters) break;
      final row = plan.rowAt(i, counterValues);
      // The separator stands between two lines; the texts around them join
      // without one.
      if ((row.number ?? 1) > 1) out.write(separator);
      out.write(row.text);
    }
    return out.toString().characters.take(_joinedMaxCharacters).toString();
  }
}

/// The lines an insert would write, read back: the first two and the last,
/// numbered, in a card of one height whatever it shows
/// (`docs/bar-generator-roadmap.md` §3.6).
class _GeneratorPreview extends StatelessWidget {
  final _PreviewContent content;

  /// Whether the limit cuts what was asked for: the count says so, in
  /// `error` — with a pinned Until its row still names the day asked for.
  final bool isCut;

  /// The line limit, whose digits size the gutter once for every series.
  final int maxLines;

  /// What stands in the card while the series is empty.
  final String? emptyReason;

  const _GeneratorPreview({
    required this.content,
    required this.isCut,
    required this.maxLines,
    required this.emptyReason,
  });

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

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final _PreviewContent(:rows, :joined, :lineCount) = content;
    final lines = joined == null
        ? l10n.generatorLines(lineCount)
        : l10n.generatorItems(lineCount);
    final count = isCut ? l10n.generatorPreviewCut(lines) : lines;
    final reason = emptyReason;
    final spoken =
        reason ??
        [
          for (final text
              in joined == null ? rows.map((row) => row.text) : [joined])
            _PreviewContent.spoken(text, l10n),
        ].join('\n');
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
                  trailingColor: isCut ? colorScheme.error : null,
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
                    : joined == null
                    ? _PreviewRows(rows: rows, maxLines: maxLines)
                    : Text.rich(
                        _PreviewContent.drawn(joined, colorScheme),
                        maxLines: FormMetrics.generatorPreviewLines,
                        overflow: TextOverflow.ellipsis,
                        style: _textStyle(colorScheme),
                        strutStyle: _strut,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// One line box whatever is in it: a row without a number, an empty line, an
  /// emoji and a line break's mark each stood on a baseline of their own.
  static const StrutStyle _strut = StrutStyle(
    fontSize: FormMetrics.descriptionFontSize,
    height: FormMetrics.descriptionLineHeight / FormMetrics.descriptionFontSize,
    forceStrutHeight: true,
  );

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
    const strut = _GeneratorPreview._strut;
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
                    strutStyle: strut,
                  ),
                ),
                const SizedBox(width: FormMetrics.generatorPreviewGutterGap),
                Expanded(
                  child: Text.rich(
                    _PreviewContent.drawn(row.text, colorScheme),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _GeneratorPreview._textStyle(colorScheme),
                    strutStyle: strut,
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
