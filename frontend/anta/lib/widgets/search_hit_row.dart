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
import 'content_rows.dart';
import 'cut_text_tooltip.dart';
import 'flat_row.dart';
import 'label_dot.dart';
import 'row_share_mark.dart';

/// A text with the place in it that a query was found at.
@immutable
class MarkedText {
  const MarkedText(this.text, {this.start = 0, this.end = 0});

  /// What a row has room for of the text around [match]: it begins at most
  /// [SearchConstants.searchHitLead] characters before the hit, or the hit
  /// would be past the end of the one line it is shown on.
  factory MarkedText.excerpt(SearchMatch match) {
    // One for one, for the offsets to stay true.
    final text = match.text.replaceAll(_lineBreak, ' ');
    var from = match.startIndex - SearchConstants.searchHitLead;
    if (from <= 0) {
      return MarkedText(text, start: match.startIndex, end: match.endIndex);
    }
    // Not in the middle of a character of two code units.
    if ((text.codeUnitAt(from) & 0xFC00) == 0xDC00) from++;
    while (from < match.startIndex && text[from] == ' ') {
      from++;
    }
    final moved = _cut.length - from;
    return MarkedText(
      '$_cut${text.substring(from)}',
      start: match.startIndex + moved,
      end: match.endIndex + moved,
    );
  }

  /// [title] whole. The match of a long one is given within the piece of it
  /// around the hit.
  factory MarkedText.title(String title, SearchMatch? match) {
    final at = match == null ? -1 : title.indexOf(match.text);
    if (at < 0) return MarkedText(title);
    return MarkedText(
      title,
      start: at + match!.startIndex,
      end: at + match.endIndex,
    );
  }

  static const String _cut = '…';
  static final RegExp _lineBreak = RegExp(r'[\r\n\t]');

  final String text;
  final int start;
  final int end;

  /// With the mark behind the hit, whose letters are [ink].
  List<InlineSpan> spans(ColorScheme colors, Color ink) {
    if (start < 0 || start >= end || end > text.length) {
      return [TextSpan(text: text)];
    }
    return [
      TextSpan(text: text.substring(0, start)),
      TextSpan(
        text: text.substring(start, end),
        style: TextStyle(
          backgroundColor: colors.primary.withValues(
            alpha: ShellMetrics.searchHitTint,
          ),
          color: ink,
        ),
      ),
      TextSpan(text: text.substring(end)),
    ];
  }
}

/// A note that the search of the Mac's window found, drawn as the flat row of
/// a note is ([ContentRowShell.isFlat]): its title, then where it lives and
/// what was found in it.
class SearchHitRow extends StatelessWidget {
  const SearchHitRow({
    super.key,
    required this.hit,
    required this.folderName,
    required this.flat,
    required this.position,
    required this.partnerLook,
    required this.onTap,
    required this.onSecondaryClick,
  });

  final SearchResult hit;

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

  SearchMatch? _match(SearchMatchType type) =>
      hit.matches.where((match) => match.type == type).firstOrNull;

  /// What was found in the text, or how it begins where the query is in the
  /// title alone.
  MarkedText get _snippet {
    if (_match(SearchMatchType.content) case final match?) {
      return MarkedText.excerpt(match);
    }
    return MarkedText(
      _note.preview
          .split('\n')
          .map((line) => line.trim())
          .firstWhere((line) => line.isNotEmpty, orElse: () => ''),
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
    final title = _note.title.isEmpty
        ? MarkedText(l10n.untitledNote)
        : MarkedText.title(_note.title, _match(SearchMatchType.title));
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
                        CutTextTooltip(
                          child: Text.rich(
                            TextSpan(children: title.spans(colors, ink)),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: RowMetrics.titleFontSize,
                              fontWeight: FontWeight.w500,
                              color: ink,
                            ),
                          ),
                        ),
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
    final snippet = _snippet;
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
          ...snippet.spans(colors, ink),
        ],
      ),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    const gap = SizedBox(height: RowMetrics.lineGap);
    final hasFound = snippet.text.isNotEmpty;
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
