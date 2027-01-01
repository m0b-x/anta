part of '../note_match_list_sheet.dart';

/// The list as one of the Mac's panels, as tall as its rows.
///
/// The keys stay in the number's field, whose arrows go through the rows: no
/// row takes them, since all there is to do with one is a Return away.
class _MacMatchPanel extends StatefulWidget {
  const _MacMatchPanel({required this.search, required this.focusesNumber});

  final ReEditorSearchController search;
  final bool focusesNumber;

  @override
  State<_MacMatchPanel> createState() => _MacMatchPanelState();
}

class _MacMatchPanelState extends State<_MacMatchPanel> {
  final ScrollController _scroll = ScrollController();
  final TextEditingController _number = TextEditingController();
  final FormHeaderHairline _hairline = FormHeaderHairline();

  ReEditorSearchController get _search => widget.search;

  double get _rowExtent => MediaQuery.textScalerOf(
    context,
  ).scale(NoteSearchMetrics.macMatchRowExtent);

  /// The row the number leads to, null while there is no match of it.
  int? get _target {
    final typed = int.tryParse(_number.text);
    return typed != null && typed >= 1 && typed <= _search.matchCount
        ? typed - 1
        : null;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _centre(_search.currentMatchIndex);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    _number.dispose();
    _hairline.dispose();
    super.dispose();
  }

  void _go() {
    if (_target case final index?) Navigator.pop(context, index);
  }

  void _onTyped() {
    setState(() {});
    if (_target case final index?) _centre(index);
  }

  void _move(int by) {
    final last = _search.matchCount - 1;
    // The last match can go before the frame that takes the field away.
    if (last < 0) return;
    final index = ((_target ?? _search.currentMatchIndex) + by).clamp(0, last);
    final number = '${index + 1}';
    setState(
      () => _number.value = TextEditingValue(
        text: number,
        // The next digit begins another number.
        selection: TextSelection(baseOffset: 0, extentOffset: number.length),
      ),
    );
    _sayRow(index);
    if (!_scroll.hasClients) return;
    final view = _scroll.position;
    final top = index * _rowExtent;
    _scrollTo(
      max(min(view.pixels, top), top + _rowExtent - view.viewportDimension),
    );
  }

  /// Tells a screen reader where ↑ or ↓ has led: the row is marked, but the
  /// keys stay in the number.
  void _sayRow(int index) {
    final preview = _search.previewAt(index);
    if (preview == null) return;
    final line = AppLocalizations.of(
      context,
    )!.matchAtLine(preview.lineNumber + 1);
    SemanticsService.sendAnnouncement(
      View.of(context),
      '$line, ${preview.snippet}',
      Directionality.of(context),
    );
  }

  void _centre(int index) {
    if (!_scroll.hasClients) return;
    _scrollTo(
      (index + 0.5) * _rowExtent - _scroll.position.viewportDimension / 2,
    );
  }

  void _scrollTo(double offset) => _scroll.jumpTo(
    offset.clamp(
      _scroll.position.minScrollExtent,
      _scroll.position.maxScrollExtent,
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight:
            MediaQuery.sizeOf(context).height *
            NoteSearchMetrics.sheetHeightFactor,
      ),
      child: ListenableBuilder(
        listenable: _search,
        builder: (context, _) {
          final count = _search.matchCount;
          final said = FormCaption(text: l10n.matchCountLabel(count));
          final range = FormCaption(
            text: l10n.enterMatchNumber(1, count),
            error: true,
          );
          final isOutOfRange = _number.text.isNotEmpty && _target == null;
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FormSheetHeader(
                leadingIcon: Icons.close_rounded,
                leadingTooltip: l10n.close,
                onLeading: () => Navigator.pop(context),
                title: l10n.matchesForQuery(_search.query),
                scrolled: _hairline.scrolled,
                trailingInset: RowMetrics.groupInset,
                trailing: count == 0
                    ? const SizedBox.shrink()
                    : _jump(l10n, count),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  RowMetrics.groupInset,
                  0,
                  RowMetrics.groupInset,
                  FormMetrics.headerCaptionBottomPadding,
                ),
                child: count == 0
                    ? FormCaption(text: l10n.noSearchResults)
                    : FormCaptionSlot(
                        candidates: [said, range],
                        child: Semantics(
                          liveRegion: isOutOfRange,
                          child: isOutOfRange ? range : said,
                        ),
                      ),
              ),
              if (count > 0) Flexible(child: _rows(context, count)),
            ],
          );
        },
      ),
    );
  }

  Widget _jump(AppLocalizations l10n, int count) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Flexible(
        child: CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowDown): () => _move(1),
            const SingleActivator(LogicalKeyboardKey.arrowUp): () => _move(-1),
          },
          child: SizedBox(
            width: MediaQuery.textScalerOf(context)
                .clamp(
                  maxScaleFactor: NoteSearchMetrics.maxTextScaleForFixedExtent,
                )
                .scale(NoteSearchMetrics.macNumberFieldWidth),
            child: MacPill(
              child: MacPillInput(
                controller: _number,
                autofocus: widget.focusesNumber,
                hint: l10n.matchNumberHint,
                spokenHint: l10n.enterMatchNumber(1, count),
                sideInset: NoteSearchMetrics.macNumberFieldInset,
                keyboardType: TextInputType.number,
                action: TextInputAction.go,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter('$count'.length),
                ],
                onChanged: (_) => _onTyped(),
                onSubmitted: (_) => _go(),
              ),
            ),
          ),
        ),
      ),
      const SizedBox(width: NoteSearchMetrics.macFieldGap),
      FormTrailingButton(
        icon: Icons.arrow_forward_rounded,
        tooltip: l10n.goToMatchNumber,
        color: Theme.of(context).colorScheme.onSurfaceVariant,
        onPressed: _target == null ? null : _go,
      ),
    ],
  );

  Widget _rows(BuildContext context, int count) {
    final l10n = AppLocalizations.of(context)!;
    final rowExtent = _rowExtent;
    final lastLine = _search.previewAt(count - 1)?.lineNumber ?? 0;
    final lineStyle = TextStyle(
      fontSize: FormMetrics.captionSize,
      fontWeight: FontWeight.w500,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final lineWidth = _widthOf('${lastLine + 1}', lineStyle, context);
    final padding = EdgeInsets.fromLTRB(
      RowMetrics.groupInset,
      0,
      RowMetrics.groupInset,
      FormMetrics.bodyBottom,
    );
    return SizedBox(
      height: count * rowExtent + padding.vertical,
      child: _hairline.watch(
        child: ListView.builder(
          controller: _scroll,
          padding: padding,
          itemCount: count,
          itemExtent: rowExtent,
          itemBuilder: (context, index) {
            final preview = _search.previewAt(index);
            if (preview == null) return const SizedBox.shrink();
            final isLast = index == count - 1;
            return FormRowShell(
              first: index == 0,
              last: isLast,
              trailingGap: false,
              child: _MacMatchRow(
                preview: preview,
                height: isLast ? rowExtent : rowExtent - 1,
                lineWidth: lineWidth,
                lineStyle: lineStyle,
                spokenLine: l10n.matchAtLine(preview.lineNumber + 1),
                isCurrent: index == _search.currentMatchIndex,
                isTarget: index == _target,
                corners: BorderRadius.vertical(
                  top: _corner(index == 0),
                  bottom: _corner(isLast),
                ),
                onTap: () => Navigator.pop(context, index),
              ),
            );
          },
        ),
      ),
    );
  }

  static Radius _corner(bool isEnd) =>
      isEnd ? Radius.circular(RowMetrics.groupRadius) : Radius.zero;

  static double _widthOf(String text, TextStyle style, BuildContext context) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }
}

class _MacMatchRow extends FormDividedRow {
  const _MacMatchRow({
    required this.preview,
    required this.height,
    required this.lineWidth,
    required this.lineStyle,
    required this.spokenLine,
    required this.isCurrent,
    required this.isTarget,
    required this.corners,
    required this.onTap,
  });

  final SearchMatchPreview preview;
  final double height;

  /// The room for the number of the last line a match stands in, which a word
  /// before it would only cut.
  final double lineWidth;
  final TextStyle lineStyle;
  final String spokenLine;
  final bool isCurrent;

  /// Whether the number in the field leads here.
  final bool isTarget;
  final BorderRadius corners;
  final VoidCallback onTap;

  @override
  double get dividerIndent =>
      RowMetrics.groupInset + lineWidth + FormMetrics.gap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      selected: isCurrent,
      label: spokenLine,
      value: preview.snippet,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: isCurrent ? colors.secondaryContainer : Colors.transparent,
        child: InkWell(
          canRequestFocus: false,
          onTap: onTap,
          child: Container(
            height: height,
            foregroundDecoration: isTarget
                ? BoxDecoration(
                    border: Border.all(
                      color: colors.primary,
                      width: NoteSearchMetrics.candidateBorderWidth,
                    ),
                    borderRadius: corners,
                  )
                : isCurrent
                ? BoxDecoration(
                    border: BorderDirectional(
                      start: BorderSide(
                        color: colors.primary,
                        width: NoteSearchMetrics.currentMarkerWidth,
                      ),
                    ),
                  )
                : null,
            padding: const EdgeInsets.symmetric(
              horizontal: RowMetrics.groupInset,
            ),
            child: Row(
              children: [
                SizedBox(
                  width: lineWidth,
                  child: Text(
                    '${preview.lineNumber + 1}',
                    textAlign: TextAlign.end,
                    maxLines: 1,
                    style: lineStyle.copyWith(
                      color: isCurrent
                          ? colors.onSecondaryContainer
                          : colors.onSurfaceVariant,
                    ),
                  ),
                ),
                SizedBox(width: FormMetrics.gap),
                Expanded(
                  child: _Snippet(
                    preview: preview,
                    isCurrent: isCurrent,
                    fontSize: FormMetrics.labelSize,
                    lineHeight:
                        FormMetrics.labelLineHeight / FormMetrics.labelSize,
                    // The accent on its own tint is 4.3:1 on this ground.
                    matchColor: isCurrent ? colors.onSecondaryContainer : null,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
