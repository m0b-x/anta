import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/vocabulary_limits.dart';
import '../controllers/vocabulary_draft_controller.dart';
import '../l10n/app_localizations.dart';
import '../models/vocabulary_line.dart';
import 'form_rows.dart';

/// What the term sheet hands back: the term's new parts and its section, or
/// its deletion.
class VocabularyTermEdit extends Equatable {
  final String text;

  /// The keywords field as typed, one piece: the line grammar splits it at
  /// its commas when the term is composed.
  final List<String> keywords;

  /// The heading's entry key; null for the terms above every heading.
  final int? sectionKey;

  final bool isDeleted;

  const VocabularyTermEdit({
    required this.text,
    required this.keywords,
    required this.sectionKey,
  }) : isDeleted = false;

  const VocabularyTermEdit.deleted()
    : text = '',
      keywords = const [],
      sectionKey = null,
      isDeleted = true;

  @override
  List<Object?> get props => [text, keywords, sectionKey, isDeleted];
}

/// One term of a word list, edited apart from the rest: its text, its
/// keywords, its section — the way to move a term between sections without
/// a drag (§10.0, ruling 4) — and its deletion.
///
/// A sub-sheet: it edits the list's draft through its return value and
/// asks nothing on cancel; the editor page's leave guard protects the draft.
class VocabularyTermSheet extends StatefulWidget {
  final VocabularyDraftController draft;
  final int termKey;

  const VocabularyTermSheet({
    super.key,
    required this.draft,
    required this.termKey,
  });

  static Future<VocabularyTermEdit?> show(
    BuildContext context, {
    required VocabularyDraftController draft,
    required int termKey,
  }) {
    FocusManager.instance.primaryFocus?.unfocus();
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<VocabularyTermEdit>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: colorScheme.pageGround,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FormMetrics.sheetRadius),
        ),
      ),
      // The Section menu can change the row it answers to while its route is
      // still leaving.
      builder: (context) => FormSheetSemanticsRefresh(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight:
                MediaQuery.sizeOf(context).height *
                FormMetrics.sheetHeightFactor,
          ),
          child: VocabularyTermSheet(draft: draft, termKey: termKey),
        ),
      ),
    );
  }

  @override
  State<VocabularyTermSheet> createState() => _VocabularyTermSheetState();
}

class _VocabularyTermSheetState extends State<VocabularyTermSheet> {
  late final VocabularyDraftEntry _entry = widget.draft.entryFor(
    widget.termKey,
  )!;
  late final TextEditingController _text = TextEditingController(
    text: _entry.line.text,
  );
  late final TextEditingController _keywords = TextEditingController(
    text: _entry.line.keywords.join(', '),
  );
  late int? _sectionKey = widget.draft.sectionOfTerm(widget.termKey)?.key;

  @override
  void dispose() {
    _text.dispose();
    _keywords.dispose();
    super.dispose();
  }

  /// Another entry's term, unless the line is still the entry's own: a
  /// list an older build saved can hold `Squat` beside `Squat ;; sq`, and
  /// either row must still close its sheet and change its section.
  bool _duplicates(VocabularyLine? line) =>
      line != null &&
      line != _entry.line &&
      widget.draft.hasTerm(line.text, exceptKey: widget.termKey);

  VocabularyLine? get _composed =>
      VocabularyDraftController.composeTerm(_text.text, [_keywords.text]);

  void _done() {
    final line = _composed;
    if (line == null || _duplicates(line)) return;
    Navigator.of(context).pop(
      VocabularyTermEdit(
        text: _text.text,
        keywords: [_keywords.text],
        sectionKey: _sectionKey,
      ),
    );
  }

  String _sectionLabel(VocabularyDraftSection section, AppLocalizations l10n) {
    final label = section.heading!.line.text;
    return label.isEmpty ? l10n.vocabularySectionName : label;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final sections = widget.draft.headedSections.toList();
    final current = widget.draft.sectionFor(_sectionKey);
    return ListenableBuilder(
      listenable: Listenable.merge([_text, _keywords]),
      builder: (context, _) {
        final line = _composed;
        final duplicate = _duplicates(line);
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const FormSheetHandle(),
            FormSheetHeader(
              leadingIcon: Icons.close_rounded,
              leadingTooltip: l10n.cancel,
              leadingIdentifier: SemanticsIds.vocabularyTermCancel,
              onLeading: () => Navigator.of(context).pop(),
              title: l10n.vocabularyEditTerm,
              stackTitleAtLargeText: true,
              trailingInset: FormMetrics.headerActionInset,
              trailing: FormHeaderTextButton(
                label: l10n.vocabularyDone,
                identifier: SemanticsIds.vocabularyTermDone,
                onPressed: line == null || duplicate ? null : _done,
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  RowMetrics.groupInset,
                  FormMetrics.bodyTop,
                  RowMetrics.groupInset,
                  FormMetrics.bodyBottom + clearance,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FormRowGroup(
                      children: [
                        FormTitleRow(
                          leading: const FormGlyph(
                            icon: Icons.short_text_rounded,
                          ),
                          controller: _text,
                          hint: l10n.vocabularyTermHint,
                          // A stored term longer than the cap is shown and
                          // saved whole (§10.0, ruling 5): the field's
                          // formatter would cut it at the first edit.
                          maxLength: math.max(
                            kVocabularyTermMaxLength,
                            _entry.line.text.length,
                          ),
                          counterFrom: kVocabularyTermCounterFrom,
                          counterLabel: l10n.eventTitleCount,
                          textCapitalization: TextCapitalization.sentences,
                          identifier: SemanticsIds.vocabularyTermText,
                          warning: duplicate ? l10n.vocabularyTermExists : null,
                        ),
                      ],
                    ),
                    FormRowGroup(
                      children: [
                        FormEntryRow(
                          glyph: Icons.key_rounded,
                          controller: _keywords,
                          hint: l10n.vocabularyKeywordsHint,
                          identifier: SemanticsIds.vocabularyTermKeywords,
                        ),
                        FormMenuRow<int>(
                          glyph: Icons.segment_rounded,
                          label: l10n.vocabularySectionLabel,
                          value: current?.heading == null
                              ? l10n.vocabularyNoSection
                              : _sectionLabel(current!, l10n),
                          // Entry keys start at 1, so 0 is no section.
                          selected: _sectionKey ?? 0,
                          items: [
                            FormMenuItem(
                              value: 0,
                              label: l10n.vocabularyNoSection,
                              identifier:
                                  SemanticsIds.vocabularyTermSectionNone,
                            ),
                            for (final section in sections)
                              FormMenuItem(
                                value: section.key!,
                                label: _sectionLabel(section, l10n),
                                identifier:
                                    SemanticsIds.vocabularyTermSectionChoice(
                                      section.index!,
                                    ),
                              ),
                          ],
                          onSelected: (key) => setState(
                            () => _sectionKey = key == 0 ? null : key,
                          ),
                          menuWidth: FormMetrics.menuWidth,
                          identifier: SemanticsIds.vocabularyTermSection,
                        ),
                      ],
                    ),
                    FormRowGroup(
                      trailingGap: false,
                      children: [
                        FormActionRow(
                          glyph: Icons.delete_outline_rounded,
                          label: l10n.vocabularyDeleteTerm,
                          destructive: true,
                          identifier: SemanticsIds.vocabularyTermDelete,
                          onTap: () => Navigator.of(
                            context,
                          ).pop(const VocabularyTermEdit.deleted()),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
