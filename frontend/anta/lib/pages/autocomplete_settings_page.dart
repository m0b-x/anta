import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';

import '../constants/app_colors.dart';
import '../constants/app_theme.dart';
import '../constants/markdown_bar_metrics.dart';
import '../constants/semantics_ids.dart';
import '../controllers/vocabulary_suggestion_controller.dart';
import '../l10n/app_localizations.dart';
import '../models/editor_settings.dart';
import '../models/vocabulary_match_options.dart';
import '../services/app_navigator.dart';
import '../services/settings_service.dart';
import '../services/vocabulary_service.dart';
import '../utils/settings_search.dart';
import '../utils/vocabulary_trigger.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/form_rows.dart';
import '../widgets/markdown_bar.dart';
import '../widgets/settings_section_list.dart';
import '../widgets/unified_app_bars.dart';
import '../widgets/vocabulary_suggestion_bar.dart';

/// Every autocomplete option on one page, with a field at the bottom that
/// runs the real suggestions over the options as they stand (record §4.8,
/// D17): a person flips an option and watches the pills change, so no row
/// needs a description.
///
/// Every control writes at once. An editor under this page reads them again
/// when it is back in front (`didPopNext`), as it does for the Markdown
/// settings' fold.
class AutocompleteSettingsPage extends StatefulWidget {
  const AutocompleteSettingsPage({super.key});

  @override
  State<AutocompleteSettingsPage> createState() =>
      _AutocompleteSettingsPageState();
}

class _AutocompleteSettingsPageState extends State<AutocompleteSettingsPage> {
  SettingsService? _settings;
  VocabularyService? _service;
  bool _isLoading = true;

  /// The options as the editor reads them, so the try-it field is
  /// configured exactly as an editor would be.
  EditorSettings _options = EditorSettings();

  /// The lists re-read beneath the page — a sync pull, a restore, another
  /// database's service taking over after a switch.
  StreamSubscription<void>? _changes;

  final _TryIt _tryIt = _TryIt();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _changes?.cancel();
    _tryIt.dispose();
    super.dispose();
  }

  /// The service is opened before anything is shown: a closed one knows of
  /// no list and of nothing learned, which would draw a count of none and a
  /// disabled Forget row on a database that has both.
  ///
  /// A failed open still shows the page, on what it has: the default
  /// options where the settings could not be read, no lists where the
  /// service could not be opened.
  Future<void> _load() async {
    SettingsService? settings;
    var options = EditorSettings();
    try {
      settings = await SettingsService.getInstance();
      options = await settings.getEditorSettings();
    } catch (e, st) {
      debugPrint('[AutocompleteSettingsPage] settings not read: $e\n$st');
    }
    VocabularyService? service;
    try {
      service = await VocabularyService.getInstance();
    } catch (e, st) {
      debugPrint('[AutocompleteSettingsPage] lists not opened: $e\n$st');
    }
    if (!mounted) return;
    _changes = service?.changes.listen((_) => unawaited(_reresolve()));
    _tryIt.configure(options);
    setState(() {
      _settings = settings;
      _service = service;
      _options = options;
      _isLoading = false;
    });
  }

  /// The singleton as it is now: after a database switch the instance this
  /// page loaded through answers for the closed database.
  Future<void> _reresolve() async {
    try {
      final service = await VocabularyService.getInstance();
      if (!mounted) return;
      setState(() => _service = service);
    } catch (e, st) {
      debugPrint('[AutocompleteSettingsPage] lists not opened: $e\n$st');
    }
  }

  void _apply(EditorSettings options) {
    setState(() => _options = options);
    _tryIt.configure(options);
  }

  Future<void> _setEnabled(bool value) async {
    _apply(_options.copyWith(vocabularySuggestionsEnabled: value));
    await _settings?.setVocabularySuggestionsEnabled(value);
  }

  Future<void> _setTrigger(String value) async {
    _apply(_options.copyWith(vocabularyTriggerChar: value));
    await _settings?.setVocabularyTriggerChar(value);
  }

  Future<void> _setWhileTyping(bool value) async {
    _apply(_options.copyWith(vocabularySuggestWhileTyping: value));
    await _settings?.setVocabularySuggestWhileTyping(value);
  }

  Future<void> _setMaxSuggestions(int value) async {
    _apply(_options.copyWith(vocabularyMaxSuggestions: value));
    await _settings?.setVocabularyMaxSuggestions(value);
  }

  Future<void> _setSpaceAfter(bool value) async {
    _apply(_options.copyWith(vocabularySpaceAfterInsert: value));
    await _settings?.setVocabularySpaceAfterInsert(value);
  }

  Future<void> _setMatching(VocabularyMatching value) async {
    _apply(_options.copyWith(vocabularyMatching: value));
    await _settings?.setVocabularyMatching(value);
  }

  Future<void> _setOrder(VocabularyOrder value) async {
    _apply(_options.copyWith(vocabularyOrder: value));
    await _settings?.setVocabularyOrder(value);
  }

  Future<void> _confirmForget() async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.vocabularyForgetUsage,
      content: l10n.vocabularyForgetUsageConfirm,
      confirmText: l10n.reset,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    await VocabularyService.forgetLearning();
    // An open bar would keep the order just forgotten until a keystroke.
    if (mounted) _tryIt.suggestions.refresh();
  }

  /// The count is read again on the way back: the lists page writes through
  /// the service, whose own writes do not fire [VocabularyService.changes].
  Future<void> _openLists() async {
    await AppNavigator.toVocabularies(context);
    if (mounted) await _reresolve();
  }

  /// A row's leading glyph, at the disabled opacity while the row is: the
  /// tile greys its texts itself, but a glyph given a colour of its own
  /// keeps it.
  Widget _glyph(IconData icon, ColorScheme colorScheme, {bool enabled = true}) {
    return Icon(
      icon,
      color: enabled
          ? colorScheme.primary
          : colorScheme.primary.withValues(alpha: FormMetrics.disabledOpacity),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;

    return Scaffold(
      backgroundColor: colorScheme.pageGround,
      appBar: SettingsAppBar(
        title: l10n.vocabularySection,
        identifier: SemanticsIds.autocompleteSettingsTitle,
      ),
      // The dock takes the bottom inset itself, so it sits on the keyboard
      // when one is up and above the navigation bar when not.
      body: SafeArea(
        top: false,
        bottom: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  Expanded(
                    child: SettingsSectionList(
                      query: SettingsQuery.empty,
                      sections: [
                        _suggestionsSection(colorScheme, l10n),
                        _rankingSection(colorScheme, l10n),
                        _listsSection(colorScheme, l10n),
                      ],
                    ),
                  ),
                  _TryItDock(
                    tryIt: _tryIt,
                    enabled: _options.vocabularySuggestionsEnabled,
                    trigger: _options.vocabularyTriggerChar,
                  ),
                ],
              ),
      ),
    );
  }

  SettingsSectionData _suggestionsSection(
    ColorScheme colorScheme,
    AppLocalizations l10n,
  ) {
    final enabled = _options.vocabularySuggestionsEnabled;
    final offStyle = _offStyle(colorScheme, enabled);
    return SettingsSectionData(
      icon: Icons.auto_awesome_outlined,
      title: l10n.vocabularySectionSuggestions,
      entries: [
        SettingsEntry(
          title: l10n.vocabularySuggestTerms,
          identifier: SemanticsIds.autocompleteEnabled,
          builder: (context, title, description) => settingsSwitchRow(
            value: enabled,
            secondary: _glyph(Icons.auto_awesome_outlined, colorScheme),
            title: title,
            onChanged: _setEnabled,
          ),
        ),
        SettingsEntry(
          title: l10n.vocabularyTriggerLabel,
          identifier: SemanticsIds.autocompleteTrigger,
          titleStyle: offStyle,
          builder: (context, title, description) => settingsChoiceRow<String>(
            title: title,
            description: description,
            value: _options.vocabularyTriggerChar,
            labels: {
              for (final trigger in VocabularyTrigger.availableTriggers)
                trigger: trigger,
            },
            identifiers: {
              for (final (index, trigger)
                  in VocabularyTrigger.availableTriggers.indexed)
                trigger: SemanticsIds.autocompleteTriggerSegment(index),
            },
            enabled: enabled,
            onChanged: _setTrigger,
          ),
        ),
        SettingsEntry(
          title: l10n.vocabularySuggestWithoutTrigger(
            _options.vocabularyTriggerChar,
          ),
          identifier: SemanticsIds.autocompleteWithoutTrigger,
          builder: (context, title, description) => settingsSwitchRow(
            value: _options.vocabularySuggestWhileTyping,
            secondary: _glyph(
              Icons.short_text_rounded,
              colorScheme,
              enabled: enabled,
            ),
            title: title,
            onChanged: enabled ? _setWhileTyping : null,
          ),
        ),
        SettingsEntry(
          title: l10n.vocabularyShownCount,
          identifier: SemanticsIds.autocompleteCount,
          titleStyle: offStyle,
          builder: (context, title, description) => settingsChoiceRow<int>(
            title: title,
            description: description,
            value: _options.vocabularyMaxSuggestions,
            // Digits read the same in every language.
            labels: {
              for (final count in VocabularyMatchOptions.limitChoices)
                count: '$count',
            },
            enabled: enabled,
            onChanged: _setMaxSuggestions,
          ),
        ),
        SettingsEntry(
          title: l10n.vocabularySpaceAfter,
          identifier: SemanticsIds.autocompleteSpace,
          builder: (context, title, description) => settingsSwitchRow(
            value: _options.vocabularySpaceAfterInsert,
            secondary: _glyph(
              Icons.space_bar_rounded,
              colorScheme,
              enabled: enabled,
            ),
            title: title,
            onChanged: enabled ? _setSpaceAfter : null,
          ),
        ),
      ],
    );
  }

  SettingsSectionData _rankingSection(
    ColorScheme colorScheme,
    AppLocalizations l10n,
  ) {
    final enabled = _options.vocabularySuggestionsEnabled;
    final offStyle = _offStyle(colorScheme, enabled);
    return SettingsSectionData(
      icon: Icons.sort_rounded,
      title: l10n.vocabularySectionRanking,
      entries: [
        SettingsEntry(
          title: l10n.vocabularyMatching,
          identifier: SemanticsIds.autocompleteMatching,
          titleStyle: offStyle,
          builder: (context, title, description) =>
              settingsChoiceRow<VocabularyMatching>(
                title: title,
                description: description,
                value: _options.vocabularyMatching,
                labels: {
                  VocabularyMatching.starts: l10n.vocabularyMatchingStarts,
                  VocabularyMatching.smart: l10n.vocabularyMatchingSmart,
                  VocabularyMatching.loose: l10n.vocabularyMatchingLoose,
                },
                enabled: enabled,
                onChanged: _setMatching,
              ),
        ),
        SettingsEntry(
          title: l10n.vocabularyOrder,
          identifier: SemanticsIds.autocompleteOrder,
          titleStyle: offStyle,
          builder: (context, title, description) =>
              settingsChoiceRow<VocabularyOrder>(
                title: title,
                description: description,
                value: _options.vocabularyOrder,
                labels: {
                  VocabularyOrder.listed: l10n.vocabularyOrderListed,
                  VocabularyOrder.mostUsed: l10n.vocabularyOrderMostUsed,
                },
                enabled: enabled,
                onChanged: _setOrder,
              ),
        ),
        SettingsEntry(
          title: l10n.vocabularyForgetUsage,
          identifier: SemanticsIds.autocompleteForget,
          // Follows what is learned on its own: a pick in an editor enables
          // it, the reset disables it.
          builder: (context, title, description) =>
              ValueListenableBuilder<bool>(
                valueListenable: VocabularyService.hasLearned,
                builder: (context, learned, _) {
                  final canForget = enabled && learned && _service != null;
                  return ListTile(
                    enabled: canForget,
                    leading: _glyph(
                      Icons.history_toggle_off_rounded,
                      colorScheme,
                      enabled: canForget,
                    ),
                    title: title,
                    onTap: canForget ? _confirmForget : null,
                  );
                },
              ),
        ),
      ],
    );
  }

  /// Enabled while suggestions are off (ruling 2): the lists are prepared
  /// before the suggestions are switched on.
  SettingsSectionData _listsSection(
    ColorScheme colorScheme,
    AppLocalizations l10n,
  ) {
    final count = _service?.vocabularies.length ?? 0;
    return SettingsSectionData(
      icon: Icons.format_list_bulleted_rounded,
      title: l10n.vocabularySectionLists,
      entries: [
        SettingsEntry(
          title: l10n.vocabularies,
          identifier: SemanticsIds.autocompleteLists,
          builder: (context, title, description) => ListTile(
            leading: _glyph(Icons.format_list_bulleted_rounded, colorScheme),
            title: title,
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '$count',
                  style: const TextStyle(
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
                SizedBox(width: FormMetrics.gap),
                const FormChevron(),
              ],
            ),
            onTap: _openLists,
          ),
        ),
      ],
    );
  }

  /// A choice row's title while the switch above it is off; the kit dims
  /// the segments itself.
  TextStyle? _offStyle(ColorScheme colorScheme, bool enabled) => enabled
      ? null
      : TextStyle(
          color: colorScheme.onSurface.withValues(
            alpha: FormMetrics.disabledOpacity,
          ),
        );
}

/// The try-it field and the real suggestion controller behind it.
///
/// The controller reads a [CodeLineEditingController]; this one is never
/// attached to an editor and mirrors the field. Each change of the field
/// reaches it as one value — text, selection and composing region together
/// — because the controller judges typing by comparing that value with the
/// one before: written as two changes, a keystroke would read as a caret
/// move, and a word typed without the trigger would never open the bar.
///
/// Built without `onPick`, so a pill tapped here teaches the learned order
/// nothing, and without tags, which this field does not demonstrate.
class _TryIt {
  _TryIt() {
    suggestions = VocabularySuggestionController(
      controller: _editor,
      onInsert: _insert,
      offersTags: false,
    );
    field.addListener(_mirror);
    field.addListener(_trackText);
  }

  final TextEditingController field = TextEditingController();

  /// Whether the field holds text — what the ✕ follows, so a keystroke
  /// that leaves it as it was rebuilds no row.
  final ValueNotifier<bool> hasText = ValueNotifier<bool>(false);
  final CodeLineEditingController _editor = CodeLineEditingController();
  late final VocabularySuggestionController suggestions;

  void configure(EditorSettings options) {
    suggestions.configure(
      enabled: options.vocabularySuggestionsEnabled,
      trigger: options.vocabularyTriggerChar,
      options: options.vocabularyMatchOptions,
      spaceAfterInsert: options.vocabularySpaceAfterInsert,
      whileTyping: options.vocabularySuggestWhileTyping,
    );
  }

  /// The field's value, as one editor value. The line is replaced only when
  /// the text changed: an unchanged line keeps its identity, which is how
  /// the controller tells a caret move from an edit.
  void _mirror() {
    final value = field.value;
    final lines = _editor.codeLines;
    final codeLines = lines.first.text == value.text
        ? lines
        : lines.replaceLine(0, CodeLine(value.text));
    final selection = value.selection;
    _editor.value = CodeLineEditingValue(
      codeLines: codeLines,
      selection: selection.isValid
          ? CodeLineSelection(
              baseIndex: 0,
              baseOffset: selection.baseOffset,
              extentIndex: 0,
              extentOffset: selection.extentOffset,
            )
          : const CodeLineSelection.zero(),
      composing: value.composing,
    );
  }

  /// Writes the completion into the field inside the controller's own call,
  /// as the editor's `_applyVocabularyInsertion` does: a write after it
  /// returned would read as typing and could open the bar again on the term
  /// just written.
  void _insert(VocabularyInsertion insertion) {
    final text = field.text;
    field.value = TextEditingValue(
      text: text.replaceRange(insertion.start, insertion.end, insertion.text),
      selection: TextSelection.collapsed(
        offset: insertion.start + insertion.text.length,
      ),
    );
  }

  void _trackText() => hasText.value = field.text.isNotEmpty;

  void dispose() {
    field.removeListener(_mirror);
    field.removeListener(_trackText);
    suggestions.dispose();
    _editor.dispose();
    field.dispose();
    hasText.dispose();
  }
}

/// The field and the bar's slot under it, docked at the bottom of the page:
/// with the keyboard up it sits on the keyboard and the options scroll
/// above it, so a person can flip one and watch the pills without losing
/// either.
class _TryItDock extends StatelessWidget {
  final _TryIt tryIt;
  final bool enabled;
  final String trigger;

  const _TryItDock({
    required this.tryIt,
    required this.enabled,
    required this.trigger,
  });

  /// The bar's own height, reserved whether or not a session is open, so
  /// the field never moves when the pills come and go.
  static double get _barSlotHeight =>
      MarkdownBar.rowHeight + 2 * MarkdownBarMetrics.verticalPadding;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    return Container(
      decoration: AppTheme.editorBarDecoration(colorScheme),
      padding: EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ValueListenableBuilder<bool>(
            valueListenable: tryIt.hasText,
            builder: (context, hasText, _) => FormEntryRow(
              glyph: Icons.keyboard_outlined,
              controller: tryIt.field,
              hint: l10n.vocabularyTryHint(trigger),
              enabled: enabled,
              identifier: SemanticsIds.autocompleteTryField,
              reserveTrailingSlot: true,
              trailingButton: hasText
                  ? FormTrailingButton(
                      icon: Icons.close_rounded,
                      tooltip: l10n.vocabularyTryClear,
                      onPressed: tryIt.field.clear,
                    )
                  : null,
            ),
          ),
          SizedBox(
            height: _barSlotHeight,
            child: ValueListenableBuilder<VocabularySuggestionSession?>(
              valueListenable: tryIt.suggestions,
              builder: (context, session, _) => session == null
                  ? const SizedBox.shrink()
                  : VocabularySuggestionBar(
                      session: session,
                      onAccept: tryIt.suggestions.accept,
                      onDismiss: tryIt.suggestions.dismiss,
                      showBackground: false,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
