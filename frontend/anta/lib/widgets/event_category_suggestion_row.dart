import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../constants/calendar_categories.dart';
import '../constants/calendar_icons.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_category.dart';
import 'form_rows.dart';

/// The event form's suggestion row, directly under Category: one chip with
/// the category the title suggests. An enabled chip always changes
/// something — it applies the suggestion, or puts back the category a tap
/// on it replaced — and a chip that would change nothing is disabled, never
/// hidden.
///
/// Listens to [suggestedId] itself, so a new suggestion rebuilds this row
/// and never the form. One height in every state: the row is laid out over
/// invisible copies drawn with the placeholder and with the widest labels
/// the list may suggest, so nothing below it moves while the person types.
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

  /// How many of the widest labels size the row besides the placeholder.
  static const int _templateCount = 2;

  /// The widest labels as last measured, for one catalogue, locale and text
  /// scale: a form rebuild measures nothing.
  static ({int revision, Locale locale, TextScaler scaler, List<String> ids})?
  _widestMemo;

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
    final templates = [
      _row(l10n, chip: _placeholder(l10n, identifier: null)),
      for (final category in _widestLabelled(context, l10n))
        _row(
          l10n,
          chip: _categoryChip(
            l10n,
            category,
            selected: false,
            onTap: null,
            identifier: null,
          ),
        ),
    ];
    final replaced = replacedId;
    return ValueListenableBuilder<String?>(
      valueListenable: suggestedId,
      builder: (context, id, _) {
        // Read at each suggestion, not with the templates: a category can
        // be archived while the form is open.
        CalendarCategory? suggested;
        for (final category in CalendarCategories.visible) {
          if (category.id == id) {
            suggested = category;
            break;
          }
        }
        Widget chip;
        String? hint;
        if (suggested == null) {
          // An archived or deleted suggestion reads as none.
          chip = _placeholder(
            l10n,
            identifier: SemanticsIds.eventCategorySuggestion,
          );
        } else {
          final pick = suggested.id;
          final current = pick == categoryId;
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
          chip = _categoryChip(
            l10n,
            suggested,
            selected: current,
            onTap: !current
                ? () => onApply(pick)
                : (putsBack ? onPutBack : null),
            identifier: SemanticsIds.eventCategorySuggestion,
          );
        }
        // One merged node with the chip's own, in every state, so the
        // chip's element survives a state change.
        chip = MergeSemantics(
          child: Semantics(hint: hint, child: chip),
        );
        return FormCaptionSlot(
          candidates: templates,
          child: _row(l10n, chip: chip),
        );
      },
    );
  }

  /// The [_templateCount] categories whose chips draw widest — measured, not
  /// counted: a label of fewer but wider letters can wrap where a longer one
  /// does not. The chip's text style on the ambient one, at the ambient
  /// scale and direction, plus the glyph a category draws with.
  static List<CalendarCategory> _widestLabelled(
    BuildContext context,
    AppLocalizations l10n,
  ) {
    final revision = CalendarCategories.revision;
    final locale = Localizations.localeOf(context);
    final scaler = MediaQuery.textScalerOf(context);
    final memo = _widestMemo;
    final List<String> ids;
    if (memo != null &&
        memo.revision == revision &&
        memo.locale == locale &&
        memo.scaler == scaler) {
      ids = memo.ids;
    } else {
      ids = _measureWidest(context, l10n, scaler);
      _widestMemo = (
        revision: revision,
        locale: locale,
        scaler: scaler,
        ids: ids,
      );
    }
    return [for (final id in ids) ?CalendarCategories.byId(id)];
  }

  static List<String> _measureWidest(
    BuildContext context,
    AppLocalizations l10n,
    TextScaler scaler,
  ) {
    final style = DefaultTextStyle.of(context).style.merge(
      const TextStyle(
        fontSize: FormMetrics.chipFontSize,
        fontWeight: FontWeight.w500,
      ),
    );
    final direction = Directionality.of(context);
    final widest = <({String id, double width})>[];
    for (final category in CalendarCategories.visible) {
      final painter = TextPainter(
        text: TextSpan(
          text: CalendarCategories.labelOf(category, l10n),
          style: style,
        ),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final width =
          painter.width +
          (CalendarIcons.forKey(category.iconKey) == null
              ? 0
              : FormMetrics.chipGlyphSize + FormMetrics.chipGlyphGap);
      painter.dispose();
      var at = widest.length;
      while (at > 0 && widest[at - 1].width < width) {
        at--;
      }
      if (at >= _templateCount) continue;
      widest.insert(at, (id: category.id, width: width));
      if (widest.length > _templateCount) widest.removeLast();
    }
    return [for (final entry in widest) entry.id];
  }

  static Widget _row(AppLocalizations l10n, {required Widget chip}) =>
      FormChipRow(
        glyph: Icons.auto_awesome_outlined,
        label: l10n.eventCategorySuggestion,
        chips: [chip],
      );

  static Widget _placeholder(
    AppLocalizations l10n, {
    required String? identifier,
  }) => FormChip(
    label: l10n.eventCategorySuggestionNone,
    selected: false,
    onTap: null,
    identifier: identifier,
  );

  static Widget _categoryChip(
    AppLocalizations l10n,
    CalendarCategory category, {
    required bool selected,
    required VoidCallback? onTap,
    required String? identifier,
  }) => FormChip(
    label: CalendarCategories.labelOf(category, l10n),
    glyph: CalendarIcons.forKey(category.iconKey),
    selected: selected,
    onTap: onTap,
    identifier: identifier,
  );
}
