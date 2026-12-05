import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_icons.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_category.dart';
import '../utils/marker_contrast.dart';
import 'form_rows.dart';

/// The event form's suggestion row, directly under Category: one chip with
/// the category the title suggests, its glyph in the category's colour. An
/// enabled chip always changes something — it applies the suggestion, or
/// puts back the category a tap on it replaced — and a chip that would
/// change nothing is disabled, never hidden.
///
/// One row tall, and one height in every state: the chip stands beside the
/// label and shortens a name it has no room for, so nothing below it moves
/// while the person types and no line is held for a name that may never be
/// suggested. Where the label leaves a chip no room worth having — large
/// text — the chip takes the line under the label; that is decided from the
/// label alone, never from what is suggested.
///
/// Only the chip listens to [suggestedId]: a new suggestion rebuilds neither
/// the row around it nor the form.
class EventCategorySuggestionRow extends FormDividedRow {
  /// The suggested category's id, or null while the title suggests none.
  final ValueListenable<String?> suggestedId;

  /// The form's category as it stands.
  final String categoryId;

  /// The category a put-back would return to, or null when the chip has not
  /// written [categoryId]: it is what lets a second tap undo, and what the
  /// applied chip's hint names.
  final String? replacedId;

  final ValueChanged<String> onApply;
  final VoidCallback onPutBack;

  /// From the row's start to its label: the glyph's column.
  static const double _labelStart = FormMetrics.glyphSize + FormMetrics.gap;

  const EventCategorySuggestionRow({
    super.key,
    required this.suggestedId,
    required this.categoryId,
    required this.replacedId,
    required this.onApply,
    required this.onPutBack,
  });

  @override
  double get dividerIndent => FormMetrics.dividerIndentGlyph;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final labelStyle = FormLabelValue.labelStyle(
      Theme.of(context).colorScheme.onSurface,
    );
    final painter = measureFormText(
      context,
      l10n.eventCategorySuggestion,
      labelStyle,
    );
    final labelWidth = painter.width;
    painter.dispose();
    // The least a chip is worth beside the label: its own frame and glyph,
    // and room for a short name at the text scale in use.
    final chipFloor =
        FormMetrics.chipPadding.horizontal +
        FormMetrics.chipGlyphSize +
        FormMetrics.chipGlyphGap +
        MediaQuery.textScalerOf(context).scale(FormMetrics.chipFontSize) *
            FormMetrics.chipBesideLabelMinEms;
    const glyph = FormGlyph(icon: Icons.auto_awesome_outlined);
    const gap = SizedBox(width: FormMetrics.gap);
    final label = Padding(
      padding: const EdgeInsets.symmetric(
        vertical: FormMetrics.pairVerticalPadding,
      ),
      child: Text(l10n.eventCategorySuggestion, style: labelStyle),
    );
    final chip = ValueListenableBuilder<String?>(
      valueListenable: suggestedId,
      builder: (context, id, _) => _chip(context, l10n, id),
    );
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: FormMetrics.rowMinHeight),
      child: Padding(
        padding: const EdgeInsetsDirectional.only(
          start: RowMetrics.groupInset,
          end: FormMetrics.rowEndPadding,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final besideLabel =
                constraints.maxWidth -
                _labelStart -
                labelWidth -
                FormMetrics.gap;
            if (besideLabel >= chipFloor) {
              return Row(
                children: [
                  glyph,
                  gap,
                  label,
                  gap,
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      heightFactor: 1,
                      child: chip,
                    ),
                  ),
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    glyph,
                    gap,
                    Expanded(child: label),
                  ],
                ),
                Padding(
                  padding: const EdgeInsetsDirectional.only(start: _labelStart),
                  child: chip,
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _chip(BuildContext context, AppLocalizations l10n, String? id) {
    // Read at each suggestion, not with the row: a category can be archived
    // while the form is open.
    CalendarCategory? suggested;
    for (final category in CalendarCategories.visible) {
      if (category.id == id) {
        suggested = category;
        break;
      }
    }
    final Widget chip;
    String? hint;
    if (suggested == null) {
      // An archived or deleted suggestion reads as none.
      chip = FormChip(
        label: l10n.eventCategorySuggestionNone,
        selected: false,
        onTap: null,
        singleLine: true,
        identifier: SemanticsIds.eventCategorySuggestion,
      );
    } else {
      final pick = suggested.id;
      final current = pick == categoryId;
      final replaced = replacedId;
      final putsBack = current && replaced != null;
      // "Selected" alone does not say a tap undoes.
      if (putsBack) {
        hint = l10n.eventCategorySuggestionPutBackHint(
          CalendarCategories.labelOf(
            CalendarCategories.resolve(replaced),
            l10n,
          ),
        );
      }
      final colorScheme = Theme.of(context).colorScheme;
      chip = FormChip(
        label: CalendarCategories.labelOf(suggested, l10n),
        glyph: CalendarIcons.forKey(suggested.iconKey),
        // A category's colour is one value for both themes and a glyph is
        // all stroke, so it takes the graphics floor against the ground the
        // chip draws it on.
        glyphColor: MarkerContrast.atLeast(
          suggested.color,
          current ? colorScheme.secondaryContainer : colorScheme.rowGroup,
        ),
        selected: current,
        onTap: !current ? () => onApply(pick) : (putsBack ? onPutBack : null),
        singleLine: true,
        identifier: SemanticsIds.eventCategorySuggestion,
      );
    }
    // One merged node with the chip's own, in every state, so the chip's
    // element survives a state change.
    return MergeSemantics(
      child: Semantics(hint: hint, child: chip),
    );
  }
}
