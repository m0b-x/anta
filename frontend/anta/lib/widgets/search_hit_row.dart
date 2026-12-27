import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/label_appearance.dart';
import '../constants/row_metrics.dart';
import '../constants/search_constants.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/label_style.dart';
import '../models/note_metadata.dart';
import '../models/partner_look.dart';
import '../services/folder_search_service.dart';
import '../utils/search_marks.dart';
import 'content_rows.dart';
import 'cut_text_tooltip.dart';
import 'flat_row.dart';
import 'label_dot.dart';
import 'row_share_mark.dart';

/// A note that the search of the Mac's window found, drawn as the flat row of
/// a note is ([ContentRowShell.isFlat]): its title, then where it lives and
/// what was found in it, with what was looked for marked in both.
class SearchHitRow extends StatelessWidget {
  const SearchHitRow({
    super.key,
    required this.hit,
    required this.marks,
    required this.folderName,
    required this.flat,
    required this.position,
    required this.partnerLook,
    required this.onTap,
    required this.onSecondaryClick,
  });

  final SearchResult hit;

  /// Of the query that found it.
  final SearchMarks marks;

  /// Null where it is not known.
  final String? folderName;
  final FlatRow flat;
  final RowGroupPosition position;

  /// How the page draws whose a row is ([RowShareMark]).
  final PartnerLook? partnerLook;
  final VoidCallback onTap;
  final ValueChanged<Offset> onSecondaryClick;

  static const String _factSeparator = ' · ';

  NoteMetadata get _note => hit.metadata;

  static List<InlineSpan> _spansOf(
    MarkedText marked,
    ColorScheme colors,
    Color ink,
  ) {
    final style = TextStyle(
      backgroundColor: colors.primary.withValues(
        alpha: ShellMetrics.searchHitTint,
      ),
      color: ink,
    );
    final spans = <InlineSpan>[];
    var at = 0;
    for (final mark in marked.marks) {
      spans
        ..add(TextSpan(text: marked.text.substring(at, mark.start)))
        ..add(TextSpan(text: mark.textInside(marked.text), style: style));
      at = mark.end;
    }
    return spans..add(TextSpan(text: marked.text.substring(at)));
  }

  /// [title], or what of it leaves its first mark in view on a line of [width]
  /// in [style]: a long one is cut at its start then, as the text below is.
  static MarkedText _withMarkInView(
    BuildContext context,
    MarkedText title,
    TextStyle style,
    double width,
  ) {
    final hit = title.marks.firstOrNull;
    final scaler = MediaQuery.textScalerOf(context);
    // No letter is wider than its size, which is enough to know of most.
    if (hit == null || hit.end * scaler.scale(style.fontSize!) <= width) {
      return title;
    }
    final painter = TextPainter(
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: scaler,
      locale: Localizations.maybeLocaleOf(context),
    );
    final drawn = DefaultTextStyle.of(context).style
        .merge(style)
        .merge(
          MediaQuery.boldTextOf(context)
              ? const TextStyle(fontWeight: FontWeight.bold)
              : null,
        );
    var shown = title;
    // With less before it at large text, where the whole lead fills the line.
    for (var lead = SearchConstants.searchHitLead; ; lead ~/= 2) {
      final upToHit = shown.text.substring(0, shown.marks.first.end);
      painter
        ..text = TextSpan(text: '$upToHit…', style: drawn)
        ..layout();
      if (painter.width <= width) break;
      shown = title.cutBefore(hit.start, lead: lead);
      if (lead == 0) break;
    }
    painter.dispose();
    return shown;
  }

  Widget _title(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colors,
    Color ink,
  ) {
    final style = TextStyle(
      fontSize: RowMetrics.titleFontSize,
      fontWeight: FontWeight.w500,
      color: ink,
    );
    if (_note.title.isEmpty) {
      return Text(
        l10n.untitledNote,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
    }
    final title = marks.mark(_note.title);
    return LayoutBuilder(
      builder: (context, constraints) {
        final shown = _withMarkInView(
          context,
          title,
          style,
          constraints.maxWidth,
        );
        final whole = identical(shown, title) ? null : _note.title;
        return CutTextTooltip(
          whole: whole,
          child: Text.rich(
            TextSpan(children: _spansOf(shown, colors, ink)),
            semanticsLabel: whole,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<LabelStyle>(
    valueListenable: LabelAppearance.style,
    builder: (context, style, _) => _buildRow(
      context,
      LabelRowDecoration.resolve(context, label: _note.label, style: style),
    ),
  );

  Widget _buildRow(BuildContext context, LabelRowDecoration decoration) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    final isFilled = flat.isCurrent;
    final ink = isFilled ? colors.onSecondaryContainer : colors.onSurface;
    final mark = RowShareMark.forNote(_note, partnerLook, l10n);
    final isThreeLines =
        MediaQuery.textScalerOf(context).scale(1) >=
        ShellMetrics.searchThreeLinesFrom;

    final row = ContentRowShell(
      position: position,
      isSelected: isFilled,
      isFlat: true,
      flat: flat,
      dividerIndent: ShellMetrics.listRowInset,
      edgeStripe: decoration.stripeColor,
      edgeStripeSemantics: decoration.stripeSemantics,
      onSecondaryClick: onSecondaryClick,
      child: InkWell(
        hoverColor: isFilled ? flatRowFilledHover(colors) : null,
        focusColor: Colors.transparent,
        canRequestFocus: false,
        onTap: onTap,
        child: _labelled(
          mark,
          ConstrainedBox(
            constraints: BoxConstraints(minHeight: RowMetrics.twoLineMinHeight),
            child: Padding(
              padding: ShellMetrics.listTwoLinePadding,
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _title(context, l10n, colors, ink),
                        ..._facts(
                          colors,
                          ink,
                          mark?.inlineFace(
                            ground: isFilled ? colors.rowGroup : null,
                          ),
                          isThreeLines: isThreeLines,
                        ),
                      ],
                    ),
                  ),
                  if (decoration.showsDot) ...[
                    SizedBox(width: RowMetrics.gap),
                    LabelDot(label: _note.label),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return FlatRowNode(
      flat: flat,
      identifier: SemanticsIds.browserRow(_note.id),
      isSelected: isFilled,
      child: row,
    );
  }

  static Widget _labelled(RowShareMark? mark, Widget content) =>
      mark?.labelled(content) ?? content;

  /// The folder's name and what was found, on one line or on two. The
  /// partner's [face], when there is one, leads them.
  List<Widget> _facts(
    ColorScheme colors,
    Color ink,
    InlineSpan? face, {
    required bool isThreeLines,
  }) {
    final excerpt = marks.excerptOf(hit);
    final name = folderName;
    final style = TextStyle(
      fontSize: RowMetrics.secondLineFontSize,
      color: colors.onSurfaceVariant,
    );
    final folder = name == null
        ? null
        : CutTextTooltip(
            child: Text.rich(
              TextSpan(
                children: [
                  ?face,
                  TextSpan(
                    text: name,
                    style: TextStyle(fontWeight: FontWeight.w500, color: ink),
                  ),
                ],
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: style,
            ),
          );
    Widget found({required bool isJoined}) => Text.rich(
      TextSpan(
        children: [
          if (folder == null) ?face,
          if (isJoined) const TextSpan(text: _factSeparator),
          ..._spansOf(excerpt, colors, ink),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    const gap = SizedBox(height: RowMetrics.lineGap);
    final hasFound = excerpt.text.isNotEmpty;
    if (folder == null) {
      return [
        if (hasFound || face != null) ...[gap, found(isJoined: false)],
      ];
    }
    if (isThreeLines || !hasFound) {
      return [
        gap,
        folder,
        if (hasFound) ...[gap, found(isJoined: false)],
      ];
    }
    return [
      gap,
      LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: constraints.maxWidth * ShellMetrics.searchFolderShare,
              ),
              child: folder,
            ),
            Expanded(child: found(isJoined: true)),
          ],
        ),
      ),
    ];
  }
}
