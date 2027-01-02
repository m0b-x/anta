import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter/services.dart' show TextInputFormatter;
import 'package:material_ui/material_ui.dart';

import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/markdown_constants.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/vocabulary_limits.dart';
import '../controllers/vocabulary_draft_controller.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/vocabulary.dart';
import '../models/vocabulary_editor_mode.dart';
import '../models/vocabulary_line.dart';
import '../services/page_seat.dart';
import '../services/quit_guard.dart';
import '../services/settings_service.dart';
import '../services/shell_controller.dart' show ShellSeat;
import '../services/vocabulary_service.dart';
import '../utils/custom_snackbar.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/form_rows.dart';
import '../widgets/settings_reorder.dart';
import '../widgets/unified_app_bars.dart';
import '../widgets/vocabulary_term_sheet.dart';

/// Full-screen form for creating or editing a [Vocabulary]: one draft
/// ([VocabularyDraftController]) and two views of it, chosen by the person
/// and remembered — the **List view**, sections as groups and terms as rows,
/// for someone who knows no syntax, and the **Text view**, the same lines as
/// text, for a list that arrives by paste or is typed straight down the page
/// (D16; record `docs/vocabulary-autocomplete-rework-roadmap.md` §4.9 and
/// §10.2 A).
///
/// **A page, not a bottom sheet.** Editing forty exercises is a full-screen
/// task: a sheet is capped at a fraction of the screen and does not shrink
/// for the keyboard. A `Scaffold` resizes for the keyboard on its own, which
/// is why there is no `viewInsets` arithmetic anywhere here — the composer
/// docks under the scroll view inside the resized body.
///
/// The save is a diff by the stored line (`VocabularyDao.saveItems`): a line
/// nobody edited keeps its stored text, and Save on a draft that differs in
/// nothing from what it opened on writes nothing at all.
///
/// Returns the saved vocabulary — the one it opened on after a Save that
/// wrote nothing — or `null` if left.
class VocabularyEditorPage extends StatefulWidget {
  final Vocabulary? initial;

  const VocabularyEditorPage({super.key, this.initial});

  @override
  State<VocabularyEditorPage> createState() => _VocabularyEditorPageState();
}

/// The items of a heading's ⋮.
enum _SectionAction { rename, toggle, up, down, deleteHeading, deleteAll }

class _VocabularyEditorPageState extends State<VocabularyEditorPage> {
  late final VocabularyDraftController _draft = VocabularyDraftController.of(
    widget.initial,
  );
  late final TextEditingController _name = TextEditingController(
    text: widget.initial?.name ?? '',
  )..addListener(_onNameChanged);
  final ScrollController _scroll = ScrollController();

  /// Null until the remembered view is read: the body waits for it rather
  /// than draw the List view and swap it a frame later.
  VocabularyEditorMode? _mode;

  /// The Text view's field; held only while that view is shown.
  _VocabularyTextController? _text;
  final FocusNode _textFocus = FocusNode();

  /// The Text view's text as the draft last read it.
  String _textHanded = '';

  final TextEditingController _composer = TextEditingController();
  final FocusNode _composerFocus = FocusNode();

  /// The section the composer adds to — null for the terms above every
  /// heading — while [_composerOpen].
  int? _composerSection;
  bool _composerOpen = false;

  /// The composer's caption: why the last line was not added.
  final ValueNotifier<String?> _composerWarning = ValueNotifier(null);

  /// The scroll offset when the view was switched, kept as room at the end
  /// of the scroll so the shorter view cannot clamp it: the chip row stays
  /// under the finger. Dropped once the offset next reaches the top.
  double _heldOffset = 0;

  /// The row the next frame scrolls into view: a term or a section just
  /// added.
  int? _revealRowKey;
  GlobalKey _revealKey = GlobalKey();

  bool _saving = false;

  /// Whether the page is in the pane of the Mac's Settings, where its seat
  /// asks before it goes.
  late final bool _isSeated = ShellSeat.of(context) != null;

  /// Set when the page leaves on purpose — a save, a confirmed discard — so
  /// the leave guard lets that pop through.
  bool _leaving = false;

  late final VoidCallback _releaseQuit;
  VoidCallback? _releaseSeat;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    _releaseQuit = QuitGuard.instance.register(
      isGone: () => _leaving || !mounted,
      isClean: () => !_draft.isDirty.value && !_saving,
      isFrontmost: () => PageSeat.of(context)?.isFrontmost ?? true,
      close: _leave,
      ask: _askBeforeQuit,
    );
    // The same question to what disposes the page in the Mac's Settings and
    // passes no `PopScope`: another row, or the panel that closes.
    _releaseSeat = PageSeat.of(context)?.guard(
      isClean: () => _leaving || (!_draft.isDirty.value && !_saving),
      ask: (_) => _askBeforeQuit(),
    );
    _scroll.addListener(_onScroll);
    unawaited(_loadMode());
  }

  @override
  void dispose() {
    _releaseQuit();
    _releaseSeat?.call();
    _scroll.removeListener(_onScroll);
    _scroll.dispose();
    _name.dispose();
    _text?.dispose();
    _textFocus.dispose();
    _composer.dispose();
    _composerFocus.dispose();
    _composerWarning.dispose();
    _draft.dispose();
    super.dispose();
  }

  Future<void> _loadMode() async {
    var mode = VocabularyEditorMode.list;
    try {
      mode = await (await SettingsService.getInstance())
          .getVocabularyEditorMode();
    } catch (e, st) {
      debugPrint('[VocabularyEditorPage] reading the view failed: $e\n$st');
    }
    if (!mounted) return;
    if (mode == VocabularyEditorMode.text) _openText();
    setState(() => _mode = mode);
  }

  void _onNameChanged() => _draft.setName(_name.text);

  void _onScroll() {
    if (_heldOffset > 0 && _scroll.offset <= 0) {
      setState(() => _heldOffset = 0);
    }
  }

  // ── Views ────────────────────────────────────────────────────────────

  void _openText() {
    _textHanded = _draft.toText();
    _text = _VocabularyTextController(text: _textHanded)
      ..addListener(_onTextEdited);
  }

  /// Per keystroke the count and dirty follow the text; the entries follow
  /// it only when the person leaves the view. A caret move notifies too, and
  /// parses nothing.
  void _onTextEdited() {
    final text = _text;
    if (text == null || text.text == _textHanded) return;
    _textHanded = text.text;
    _draft.editText(text.text);
  }

  void _setMode(VocabularyEditorMode mode) {
    if (mode == _mode || _mode == null) return;
    if (!_commitComposer()) return;
    _closeComposer();
    FocusManager.instance.primaryFocus?.unfocus();
    _heldOffset = _scroll.hasClients ? _scroll.offset : 0;
    final leaving = _text;
    if (mode == VocabularyEditorMode.text) {
      _openText();
    } else if (leaving != null) {
      _text = null;
      leaving.removeListener(_onTextEdited);
      _draft.applyText(leaving.text);
      // The field still holds it until the frame that drops the view.
      WidgetsBinding.instance.addPostFrameCallback((_) => leaving.dispose());
    }
    setState(() => _mode = mode);
    unawaited(_rememberMode(mode));
  }

  Future<void> _rememberMode(VocabularyEditorMode mode) async {
    try {
      await (await SettingsService.getInstance()).setVocabularyEditorMode(mode);
    } catch (e, st) {
      debugPrint('[VocabularyEditorPage] remembering the view failed: $e\n$st');
    }
  }

  // ── The composer ─────────────────────────────────────────────────────

  void _openComposer(int? sectionKey) {
    // A refused line moves with the dock, its text kept in the field.
    if (_composerOpen && _composerSection != sectionKey) {
      _commitComposer(atDoor: false);
    }
    setState(() {
      _composerOpen = true;
      _composerSection = sectionKey;
    });
    _composerWarning.value = null;
    _composerFocus.requestFocus();
  }

  /// Hides the dock and drops the keyboard; whatever the field still holds
  /// goes with it.
  void _closeComposer() {
    if (!_composerOpen) return;
    _clearComposerText();
    _composerWarning.value = null;
    _composerFocus.unfocus();
    setState(() {
      _composerOpen = false;
      _composerSection = null;
    });
  }

  /// Adds the composer's text, if it holds any, to its section: before a
  /// view switch, the term sheet, New section, a heading's menu, a drag and a
  /// save — the doors — so typed text is never left behind. False when a
  /// line was refused: its text stays in the field and its reason in the
  /// caption, and the door that asked does nothing more, or the line would go
  /// without a word.
  ///
  /// A heading with no label names nothing: Enter and ✓ ([atDoor] false)
  /// keep it refused, as typed; a door drops it as it would an empty field.
  bool _commitComposer({bool atDoor = true}) {
    if (!_composerOpen || _composer.text.trim().isEmpty) return true;
    final l10n = AppLocalizations.of(context)!;
    final added = _draft.addLine(_composerSection, _composer.text);
    switch (added.outcome) {
      case VocabularyAddOutcome.term:
        _clearComposerText();
        _reveal(added.key!);
        return true;
      case VocabularyAddOutcome.section:
        _clearComposerText();
        // A line that reads as a heading starts the section, and the next
        // terms go under it (§10.0, ruling 3).
        setState(() => _composerSection = added.key);
        _reveal(added.key!);
        return true;
      // A section that exists is in the list already: one line for both, so
      // the dock reserves one line and not the longer one, which stood three
      // lines tall at German 2.0.
      case VocabularyAddOutcome.termExists ||
          VocabularyAddOutcome.sectionExists:
        _composerWarning.value = l10n.vocabularyTermExists;
        return false;
      case VocabularyAddOutcome.none:
        if (!atDoor) return false;
        // Before Save's dirty check, which the text still counts toward.
        _clearComposerText();
        return true;
    }
  }

  void _clearComposerText() {
    _composer.clear();
    _draft.setComposerText('');
  }

  void _onComposerSubmitted(String text) {
    if (text.trim().isEmpty) {
      _closeComposer();
      return;
    }
    _commitComposer(atDoor: false);
  }

  void _onComposerDone() {
    if (_commitComposer(atDoor: false)) _closeComposer();
  }

  void _onComposerChanged(String text) {
    _draft.setComposerText(text);
    _composerWarning.value = null;
  }

  /// Scrolls the row of entry [key] to just above the dock once it is laid
  /// out, without animation: the dock never moves, the list jumps. Only in
  /// the List view: a line committed on the way to the Text view has no row
  /// there, and the jump to the end would take the chip row from under the
  /// finger.
  void _reveal(int key) {
    setState(() {
      _revealRowKey = key;
      _revealKey = GlobalKey();
    });
    void align({required bool retry}) {
      if (!mounted || _mode != VocabularyEditorMode.list) return;
      final target = _revealKey.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(target, alignment: 1.0);
        return;
      }
      // Past the lazily built rows: jump to the end, where a new section
      // stands, and align it on the next frame.
      if (!retry || !_scroll.hasClients) return;
      _scroll.jumpTo(_scroll.position.maxScrollExtent);
      WidgetsBinding.instance.addPostFrameCallback((_) => align(retry: false));
    }

    WidgetsBinding.instance.addPostFrameCallback((_) => align(retry: true));
  }

  // ── The List view's verbs ────────────────────────────────────────────

  Future<void> _openTerm(int key) async {
    if (!_commitComposer()) return;
    _closeComposer();
    final edit = await VocabularyTermSheet.show(
      context,
      draft: _draft,
      termKey: key,
    );
    if (edit == null || !mounted) return;
    if (edit.isDeleted) {
      _draft.deleteTerm(key);
    } else {
      _draft.editTerm(
        key,
        text: edit.text,
        keywords: edit.keywords,
        sectionKey: edit.sectionKey,
      );
    }
  }

  String _labelOf(VocabularyDraftSection section, AppLocalizations l10n) {
    final label = section.heading?.line.text ?? '';
    return label.isEmpty ? l10n.vocabularySectionName : label;
  }

  Future<void> _addSection() async {
    if (!_commitComposer()) return;
    _closeComposer();
    final l10n = AppLocalizations.of(context)!;
    final label = await AppDialogs.textInput(
      context,
      title: l10n.vocabularyNewSection,
      hintText: l10n.vocabularySectionName,
      allowEmpty: false,
      inputFormatters: [_SectionLabelFormatter()],
      warningFor: (text) =>
          _draft.hasHeading(text) ? l10n.vocabularySectionExists : null,
    );
    if (label == null || !mounted) return;
    final key = _draft.addSection(label);
    if (key == null) return;
    _openComposer(key);
    _reveal(key);
  }

  Future<void> _rename(int key) async {
    final heading = _draft.sectionFor(key)?.heading;
    if (heading == null) return;
    final l10n = AppLocalizations.of(context)!;
    final label = await AppDialogs.textInput(
      context,
      title: l10n.vocabularyRenameSection,
      hintText: l10n.vocabularySectionName,
      initialValue: heading.line.text,
      selectAll: true,
      allowEmpty: false,
      inputFormatters: [_SectionLabelFormatter()],
      warningFor: (text) => _draft.hasHeading(text, exceptKey: key)
          ? l10n.vocabularySectionExists
          : null,
    );
    if (label == null || !mounted) return;
    _draft.renameSection(key, label);
  }

  Future<void> _deleteSection(int key) async {
    final section = _draft.sectionFor(key);
    if (section == null) return;
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.vocabularyDeleteSection,
      content: l10n.vocabularyDeleteSectionConfirm(
        _labelOf(section, l10n),
        section.termCount,
      ),
      confirmText: l10n.delete,
      icon: Icons.delete_rounded,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    _draft.deleteSection(key);
    _closeComposerIfGone();
  }

  void _closeComposerIfGone() {
    if (_composerOpen && _draft.sectionFor(_composerSection) == null) {
      _closeComposer();
    }
  }

  /// The heading's ⋮. Every item is always listed and disabled in place
  /// where it would do nothing, so the menu never changes shape. It reads the
  /// section by [key] after the composer's commit, which can add a term to
  /// it or a section before it.
  Future<void> _openSectionMenu(BuildContext anchor, int key) async {
    if (!_commitComposer()) return;
    final section = _draft.sectionFor(key);
    if (section == null) return;
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final index = section.index!;
    final action = await showFormMenu<_SectionAction>(
      anchor,
      items: [
        FormMenuItem(
          value: _SectionAction.rename,
          label: l10n.vocabularyRenameSection,
          icon: Icons.edit_rounded,
          identifier: SemanticsIds.vocabularySectionRename,
        ),
        FormMenuItem(
          value: _SectionAction.toggle,
          label: section.isOff
              ? l10n.vocabularySwitchOn
              : l10n.vocabularySwitchOff,
          icon: section.isOff
              ? Icons.toggle_on_outlined
              : Icons.toggle_off_outlined,
          identifier: SemanticsIds.vocabularySectionToggle,
        ),
        FormMenuItem(
          value: _SectionAction.up,
          label: l10n.vocabularyMoveUp,
          icon: Icons.arrow_upward_rounded,
          identifier: SemanticsIds.vocabularySectionUp,
          enabled: index > 0,
        ),
        FormMenuItem(
          value: _SectionAction.down,
          label: l10n.vocabularyMoveDown,
          icon: Icons.arrow_downward_rounded,
          identifier: SemanticsIds.vocabularySectionDown,
          enabled: index < _draft.headedSections.length - 1,
        ),
        FormMenuItem(
          value: _SectionAction.deleteHeading,
          label: l10n.vocabularyDeleteHeading,
          icon: Icons.layers_clear_outlined,
          identifier: SemanticsIds.vocabularySectionDeleteHeading,
        ),
        FormMenuItem(
          value: _SectionAction.deleteAll,
          label: l10n.vocabularyDeleteSection,
          icon: Icons.delete_outline_rounded,
          identifier: SemanticsIds.vocabularySectionDeleteAll,
          color: colorScheme.error,
        ),
      ],
      selected: null,
      menuWidth: FormMetrics.menuWidth,
    );
    if (action == null || !mounted) return;
    switch (action) {
      case _SectionAction.rename:
        unawaited(_rename(key));
      case _SectionAction.toggle:
        _draft.setSectionOff(key, off: !section.isOff);
      case _SectionAction.up:
        _draft.moveSectionUp(key);
      case _SectionAction.down:
        _draft.moveSectionDown(key);
      case _SectionAction.deleteHeading:
        _draft.deleteHeading(key);
        _closeComposerIfGone();
      case _SectionAction.deleteAll:
        unawaited(_deleteSection(key));
    }
  }

  /// A drag has begun by the time this runs and cannot be refused, so a
  /// refused line keeps the dock and its text.
  void _onReorderStart(int index) {
    if (_commitComposer()) _closeComposer();
    FocusManager.instance.primaryFocus?.unfocus();
  }

  // ── Save and leave ───────────────────────────────────────────────────

  Future<void> _save() async {
    final name = _name.text.trim();
    if (_saving || name.isEmpty || !_commitComposer()) return;
    final initial = widget.initial;
    // Nothing differs from what the page opened on: a save would only
    // rewrite rows — and collapse a merge's twins nobody asked about.
    if (initial != null && !_draft.isDirty.value) {
      _leave(initial);
      return;
    }
    setState(() => _saving = true);
    final terms = _draft.linesForSave();
    final isEnabled = _draft.isEnabled.value;
    final byNameOnly = _draft.byNameOnly.value;
    Vocabulary saved;
    try {
      final service = await VocabularyService.getInstance();
      if (initial == null) {
        saved = await service.createVocabulary(
          name: name,
          terms: terms,
          isEnabled: isEnabled,
          byNameOnly: byNameOnly,
        );
      } else {
        await service.updateVocabulary(
          id: initial.id,
          name: name,
          terms: terms,
          isEnabled: isEnabled,
          byNameOnly: byNameOnly,
          // The lines this page opened on: a term a pull merged meanwhile is
          // in neither them nor the draft, and must survive the save (A1b
          // review R23).
          snapshot: _draft.storedLines,
        );
        saved = initial.copyWith(
          name: name,
          isEnabled: isEnabled,
          byNameOnly: byNameOnly,
        );
      }
    } catch (e, st) {
      debugPrint('[VocabularyEditorPage] save failed: $e\n$st');
      if (!mounted) return;
      setState(() => _saving = false);
      CustomSnackbar.showError(
        context,
        AppLocalizations.of(context)!.vocabularySaveFailed,
      );
      return;
    }
    if (!mounted) return;
    _leave(saved);
  }

  void _leave([Vocabulary? result]) {
    _leaving = true;
    // By the seat: in a column of the Mac's shell the route is the home's,
    // which refuses the pop.
    final seat = PageSeat.of(context);
    if (seat == null) {
      Navigator.of(context).pop(result);
      return;
    }
    seat.leave(result);
    // The only page of a section does not leave, and keeps its guard.
    if (seat.isShown) _leaving = false;
  }

  /// Asks, and leaves on a yes; whether it was one.
  Future<bool> _confirmLeave() async {
    final discard = await AppDialogs.confirmDiscard(context);
    if (!discard || !mounted) return false;
    _leave();
    return true;
  }

  /// Puts the same question to a quit. Refused outright while a save is in
  /// flight, as a pop is. Only its answer is a yes, not the page gone:
  /// something else may close both.
  Future<bool> _askBeforeQuit() async => !_saving && await _confirmLeave();

  // ── Build ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final mode = _mode;
    final onMac = MacLayout.active;

    final scaffold = Scaffold(
      backgroundColor: colorScheme.pageGround,
      appBar: SettingsAppBar(
        title: _isEditing ? l10n.editVocabulary : l10n.createVocabulary,
        identifier: SemanticsIds.vocabularyEditorTitle,
        actions: [
          if (onMac)
            ValueListenableBuilder<TextEditingValue>(
              valueListenable: _name,
              builder: (context, _, _) => FormHeaderTextButton(
                label: l10n.save,
                onPressed: _saveOrNull,
                identifier: SemanticsIds.vocabularyEditorSave,
              ),
            )
          else
            Center(
              child: Padding(
                padding: const EdgeInsetsDirectional.only(
                  end: FormMetrics.headerActionInset,
                ),
                child: MediaQuery.withClampedTextScaling(
                  maxScaleFactor: AppBarMetrics.actionMaxTextScale,
                  child: AutomationId(
                    identifier: SemanticsIds.vocabularyEditorSave,
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: _name,
                      builder: (context, _, _) => FilledButton(
                        onPressed: _saveOrNull,
                        child: Text(l10n.save),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
      body: mode == null
          ? const SizedBox.expand()
          : Column(
              children: [
                Expanded(child: _scrollBody(mode, l10n)),
                if (_composerOpen) _composerDock(l10n),
              ],
            ),
    );

    // The guard follows dirty alone; the page under it is not rebuilt. While
    // a save is in flight a pop does nothing: a discard there would leave
    // the save to write behind it. In the pane the seat asks for every way out
    // (G56 of `docs/macos-settings.md`).
    final guarded = ValueListenableBuilder<bool>(
      valueListenable: _draft.isDirty,
      builder: (context, dirty, child) => PopScope<Object?>(
        canPop: _isSeated || _leaving || (!dirty && !_saving),
        onPopInvokedWithResult: (didPop, _) {
          if (didPop || _isSeated || _saving) return;
          unawaited(_confirmLeave());
        },
        child: child!,
      ),
      child: scaffold,
    );
    return onMac
        ? _SaveKeys(action: () => _saveOrNull, child: guarded)
        : guarded;
  }

  /// What Save does now: null while it is off.
  VoidCallback? get _saveOrNull =>
      _saving || _name.text.trim().isEmpty ? null : _save;

  Widget _scrollBody(VocabularyEditorMode mode, AppLocalizations l10n) {
    final bottom = MediaQuery.paddingOf(context).bottom;
    const sides = EdgeInsets.symmetric(horizontal: RowMetrics.groupInset);
    return CustomScrollView(
      controller: _scroll,
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(
            RowMetrics.groupInset,
            FormMetrics.bodyTop,
            RowMetrics.groupInset,
            0,
          ),
          sliver: SliverList.list(
            children: [
              _DetailsGroup(
                draft: _draft,
                name: _name,
                autofocus: !_isEditing,
                mode: mode,
                onMode: _setMode,
              ),
              ValueListenableBuilder<int>(
                valueListenable: _draft.termCount,
                builder: (context, count, _) => FormSectionLabel(
                  text: l10n.vocabularyTerms,
                  trailing: '$count',
                ),
              ),
            ],
          ),
        ),
        if (mode == VocabularyEditorMode.list) ...[
          SliverPadding(
            padding: sides,
            sliver: ListenableBuilder(
              listenable: _draft,
              builder: (context, _) => SliverReorderableList(
                itemCount: _draft.rows.length,
                onReorderStart: _onReorderStart,
                onReorderItem: (from, to) => _draft.moveTerm(from, to),
                proxyDecorator: _liftedRow,
                itemBuilder: (context, index) {
                  final row = _draft.rows[index];
                  Widget child = _rowAt(row, index, l10n);
                  if (row.key == _revealRowKey) {
                    child = KeyedSubtree(key: _revealKey, child: child);
                  }
                  return KeyedSubtree(key: ValueKey(row.key), child: child);
                },
              ),
            ),
          ),
          SliverPadding(
            padding: sides,
            sliver: SliverToBoxAdapter(
              child: FormRowGroup(
                trailingGap: false,
                children: [
                  FormActionRow(
                    glyph: Icons.playlist_add_rounded,
                    label: l10n.vocabularyAddSection,
                    identifier: SemanticsIds.vocabularyAddSection,
                    onTap: _addSection,
                  ),
                ],
              ),
            ),
          ),
        ] else
          SliverPadding(
            padding: sides,
            sliver: SliverToBoxAdapter(
              child: _TextCell(
                controller: _text!,
                focusNode: _textFocus,
                label: l10n.vocabularyTerms,
                hint: l10n.vocabularyTermsHint,
              ),
            ),
          ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: SizedBox(height: FormMetrics.bodyBottom + bottom),
        ),
        // The held offset: room enough that the switched-to view cannot
        // clamp the scroll position, so the chip row keeps its place.
        SliverToBoxAdapter(child: SizedBox(height: _heldOffset)),
      ],
    );
  }

  Widget _rowAt(
    VocabularyDraftRow row,
    int index,
    AppLocalizations l10n, {
    bool lifted = false,
  }) {
    final section = row.section;
    switch (row) {
      case VocabularyHeadingRow():
        return FormRowShell(
          first: true,
          last: false,
          child: Builder(
            builder: (anchor) => _HeadingRow(
              section: section,
              label: _labelOf(section, l10n),
              onTap: () => _rename(section.key!),
              onMenu: () => _openSectionMenu(anchor, section.key!),
            ),
          ),
        );
      case VocabularyTermRow(:final entry):
        final term = _TermRow(
          row: row,
          dragIndex: index,
          lifted: lifted,
          onTap: () => _openTerm(entry.key),
          onMoveUp: lifted || row.isFirstInSection
              ? null
              : () => _draft.moveTermUp(entry.key),
          onMoveDown: lifted || row.isLastInSection
              ? null
              : () => _draft.moveTermDown(entry.key),
        );
        if (lifted) return term;
        return FormRowShell(
          first: section.heading == null && row.isFirstInSection,
          last: false,
          child: term,
        );
      case VocabularyAddRow():
        final sectionIndex = section.index;
        return FormRowShell(
          first: section.heading == null && section.termCount == 0,
          last: true,
          child: FormActionRow(
            glyph: Icons.add_rounded,
            label: l10n.vocabularyAddTerm,
            identifier: sectionIndex == null
                ? SemanticsIds.vocabularyAddTerm
                : SemanticsIds.vocabularySectionAdd(sectionIndex),
            onTap: () => _openComposer(section.key),
          ),
        );
    }
  }

  /// The lifted term: one card of its own under the shared proxy. The list's
  /// sliver padding already insets it, so it is only top-aligned: the proxy's
  /// box is the dragged item's own.
  Widget _liftedRow(Widget child, int index, Animation<double> animation) {
    final rows = _draft.rows;
    if (index >= rows.length || rows[index] is! VocabularyTermRow) {
      return child;
    }
    final colorScheme = Theme.of(context).colorScheme;
    return Align(
      alignment: Alignment.topCenter,
      child: reorderDragProxy(
        Material(
          type: MaterialType.card,
          clipBehavior: Clip.antiAlias,
          color: colorScheme.rowGroup,
          borderRadius: BorderRadius.all(
            Radius.circular(RowMetrics.groupRadius),
          ),
          child: _rowAt(
            rows[index],
            index,
            AppLocalizations.of(context)!,
            lifted: true,
          ),
        ),
        index,
        animation,
        // The card's own corner, so the shadow follows it.
        borderRadius: BorderRadius.all(
          Radius.circular(RowMetrics.groupRadius),
        ),
      ),
    );
  }

  Widget _composerDock(AppLocalizations l10n) {
    final colorScheme = Theme.of(context).colorScheme;
    final captionPadding = EdgeInsets.only(
      left: FormMetrics.dividerIndentGlyph,
      right: FormMetrics.rowEndPadding,
      bottom: FormMetrics.rowCaptionBottomPadding,
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colorScheme.pageGround,
        border: Border(top: BorderSide(color: colorScheme.rowDivider)),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          RowMetrics.groupInset,
          FormMetrics.bodyTop,
          RowMetrics.groupInset,
          FormMetrics.bodyTop + MediaQuery.paddingOf(context).bottom,
        ),
        child: FormRowShell(
          first: true,
          last: true,
          trailingGap: false,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // The hint names the section, so it follows a rename; the draft
              // tells only when lines change, never per keystroke.
              ListenableBuilder(
                listenable: _draft,
                builder: (context, _) {
                  final section = _draft.sectionFor(_composerSection);
                  return FormEntryRow(
                    glyph: Icons.add_rounded,
                    controller: _composer,
                    focusNode: _composerFocus,
                    hint: section?.heading == null
                        ? l10n.vocabularyNewTerm
                        : l10n.vocabularyAddTermTo(_labelOf(section!, l10n)),
                    textInputAction: TextInputAction.next,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: const [_ComposerCapFormatter()],
                    keepFocusOnSubmit: true,
                    onChanged: _onComposerChanged,
                    onSubmitted: _onComposerSubmitted,
                    identifier: SemanticsIds.vocabularyComposerField,
                    trailingButton: FormTrailingButton(
                      icon: Icons.check_rounded,
                      tooltip: l10n.vocabularyDone,
                      identifier: SemanticsIds.vocabularyComposerDone,
                      onPressed: _onComposerDone,
                    ),
                  );
                },
              ),
              // Always there, as tall as its one line, so the dock keeps its
              // height when a line is refused.
              FormCaptionSlot(
                candidates: [
                  FormCaption(
                    text: l10n.vocabularyTermExists,
                    padding: captionPadding,
                  ),
                ],
                child: ValueListenableBuilder<String?>(
                  valueListenable: _composerWarning,
                  builder: (context, warning, _) => warning == null
                      ? const SizedBox.shrink()
                      : FormCaption(
                          text: warning,
                          error: true,
                          padding: captionPadding,
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// ⌘↩, which saves as the header's Save does: a leaf of its own, as the
/// shortcut's page has it, so that what opens over the page does not build the
/// page again with it.
class _SaveKeys extends StatefulWidget {
  const _SaveKeys({required this.action, required this.child});

  /// Asked at the press; null while Save is off.
  final ValueGetter<VoidCallback?> action;
  final Widget child;

  @override
  State<_SaveKeys> createState() => _SaveKeysState();
}

class _SaveKeysState extends State<_SaveKeys> {
  ModalRoute<dynamic>? _route;
  late final FormPrimaryKeys _keys = FormPrimaryKeys(
    route: () => _route,
    action: () => widget.action(),
  );

  @override
  void initState() {
    super.initState();
    _keys.listen();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = ModalRoute.of(context);
  }

  @override
  void dispose() {
    _keys.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The name, the two switches and the view choice — the group's last row,
/// so the choice sits at one offset in both views.
class _DetailsGroup extends StatelessWidget {
  final VocabularyDraftController draft;
  final TextEditingController name;
  final bool autofocus;
  final VocabularyEditorMode mode;
  final ValueChanged<VocabularyEditorMode> onMode;

  const _DetailsGroup({
    required this.draft,
    required this.name,
    required this.autofocus,
    required this.mode,
    required this.onMode,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    return ListenableBuilder(
      listenable: Listenable.merge([draft.isEnabled, draft.byNameOnly]),
      builder: (context, _) {
        final enabled = draft.isEnabled.value;
        return FormRowGroup(
          children: [
            FormTitleRow(
              leading: const FormGlyph(
                icon: Icons.format_list_bulleted_rounded,
              ),
              controller: name,
              hint: l10n.vocabularyName,
              maxLength: kVocabularyNameMaxLength,
              counterFrom: kVocabularyNameCounterFrom,
              counterLabel: l10n.eventTitleCount,
              autofocus: autofocus,
              textCapitalization: TextCapitalization.sentences,
              identifier: SemanticsIds.vocabularyEditorName,
            ),
            FormSwitchRow(
              glyph: Icons.auto_awesome_outlined,
              label: l10n.vocabularyEnabled,
              value: enabled,
              onChanged: draft.setEnabled,
              identifier: SemanticsIds.vocabularyEditorEnabled,
            ),
            // Inert, its value kept, while the list is off: such a list is
            // offered nowhere, by name or otherwise.
            FormSwitchRow(
              glyph: Icons.alternate_email_rounded,
              label: l10n.vocabularyByNameOnly,
              value: draft.byNameOnly.value,
              onChanged: enabled ? draft.setByNameOnly : null,
              identifier: SemanticsIds.vocabularyEditorByName,
            ),
            FormChipRow(
              glyph: Icons.view_agenda_outlined,
              label: l10n.vocabularyEditAs,
              chips: [
                FormChip(
                  label: l10n.vocabularyViewList,
                  selected: mode == VocabularyEditorMode.list,
                  identifier: SemanticsIds.vocabularyEditorViewList,
                  onTap: () => onMode(VocabularyEditorMode.list),
                ),
                FormChip(
                  label: l10n.vocabularyViewText,
                  selected: mode == VocabularyEditorMode.text,
                  identifier: SemanticsIds.vocabularyEditorViewText,
                  onTap: () => onMode(VocabularyEditorMode.text),
                ),
              ],
            ),
          ],
        );
      },
    );
  }
}

/// A section's heading: its label by weight alone, its count (or Off), a tap
/// that renames it and a ⋮ — two nodes, the row and the menu.
class _HeadingRow extends StatelessWidget {
  final VocabularyDraftSection section;
  final String label;
  final VoidCallback onTap;
  final VoidCallback onMenu;

  const _HeadingRow({
    required this.section,
    required this.label,
    required this.onTap,
    required this.onMenu,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final index = section.index!;
    final nameless = section.heading!.line.text.isEmpty;
    final off = section.isOff
        ? colorScheme.onSurface.withValues(
            alpha: FormMetrics.switchedOffTextAlpha,
          )
        : null;
    return FormPickerRow(
      glyph: Icons.segment_rounded,
      glyphColor: off,
      label: label,
      // A heading with no label is still a section: its row says what it
      // lacks in the hint's ink until Rename gives it one.
      labelColor: nameless ? colorScheme.onSurfaceVariant : off,
      labelWeight: FontWeight.w500,
      // Under the bar's level-1 title, as the kit's section headers are.
      headingLevel: 2,
      value: section.isOff ? l10n.vocabularyOff : '${section.termCount}',
      showChevron: false,
      identifier: SemanticsIds.vocabularySection(index),
      onTap: onTap,
      trailingButton: FormTrailingButton(
        icon: Icons.more_vert_rounded,
        tooltip: l10n.vocabularySectionActions,
        identifier: SemanticsIds.vocabularySectionMenu(index),
        onPressed: onMenu,
      ),
    );
  }
}

/// A term: the handle, its text, its keywords as a caption. One node
/// carrying the text, the keywords and the handle's name, with the screen
/// reader's two moves — the lists page's row shape.
class _TermRow extends StatelessWidget {
  final VocabularyTermRow row;
  final int dragIndex;
  final bool lifted;
  final VoidCallback onTap;
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;

  const _TermRow({
    required this.row,
    required this.dragIndex,
    required this.lifted,
    required this.onTap,
    required this.onMoveUp,
    required this.onMoveDown,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final line = row.entry.line;
    final keywords = line.keywords.isEmpty ? null : line.keywords.join(', ');
    final reorderLabel = l10n.vocabularyReorderTerm(line.text);
    Widget body = FormPickerRow(
      handle: FormDragHandle(index: dragIndex, label: reorderLabel),
      label: line.text,
      // Off, not disabled: the handle stays full, it is still a control.
      labelColor: row.section.isOff
          ? colorScheme.onSurface.withValues(
              alpha: FormMetrics.switchedOffTextAlpha,
            )
          : null,
      caption: keywords,
      captionMaxLines: FormMetrics.termCaptionMaxLines,
      checkRowShape: keywords != null,
      showChevron: false,
      onTap: onTap,
    );
    // A long press anywhere on the row lifts it, as the handle does at once. On
    // the Mac the handle alone does: there is no finger to hold the row.
    if (!lifted && !MacLayout.active) {
      body = ReorderableDelayedDragStartListener(index: dragIndex, child: body);
    }
    return Semantics(
      container: true,
      identifier: lifted ? null : SemanticsIds.vocabularyTerm(row.lineIndex),
      button: true,
      excludeSemantics: true,
      label: [line.text, ?keywords, reorderLabel].join('\n'),
      onTap: onTap,
      customSemanticsActions: {
        CustomSemanticsAction(label: l10n.vocabularyMoveUp): ?onMoveUp,
        CustomSemanticsAction(label: l10n.vocabularyMoveDown): ?onMoveDown,
      },
      child: body,
    );
  }
}

/// The Text view's cell: the description cell's shape around one collapsed
/// field, the whole cell its target. A screen reader finds one node, the
/// field, named [label]: the hint is an example, and once text replaces it
/// nothing else would say what the field is.
class _TextCell extends StatelessWidget {
  final _VocabularyTextController controller;
  final FocusNode focusNode;
  final String label;
  final String hint;

  const _TextCell({
    required this.controller,
    required this.focusNode,
    required this.label,
    required this.hint,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final style = TextStyle(
      fontSize: FormMetrics.descriptionFontSize,
      height:
          FormMetrics.descriptionLineHeight / FormMetrics.descriptionFontSize,
    );
    return FormRowGroup(
      trailingGap: false,
      children: [
        FormIndentedRow(
          dividerIndent: FormMetrics.dividerIndentPlain,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: focusNode.requestFocus,
            excludeFromSemantics: true,
            child: Padding(
              padding: EdgeInsets.all(FormMetrics.descriptionCellPadding),
              child: AutomationId(
                identifier: SemanticsIds.vocabularyEditorText,
                child: Semantics(
                  label: label,
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    maxLines: null,
                    minLines: FormMetrics.textCellMinLines,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    style: style.copyWith(color: colorScheme.onSurface),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      border: InputBorder.none,
                      hintText: hint,
                      hintStyle: style.copyWith(
                        color: colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The Text view's controller: the same lines as text, drawn apart one line
/// at a time in the editor's ink tiers (§10.2 A) — a term in the field's
/// ink, a heading's label by weight, every marker at
/// [MarkdownConstants.syntaxMarkerAlpha], a tail (keywords, a heading's
/// flags) at [MarkdownConstants.hintTextAlpha]. A line of a switched-off
/// section draws nothing above [FormMetrics.switchedOffTextAlpha] and
/// nothing below its own tier: each piece takes the smaller of the two
/// alphas, never their product, which put a marker and a tail the person
/// edits under 4.5:1 on the cell's ground.
///
/// The split follows [VocabularyLine.parse]: a heading's opening run of
/// semicolons is its marker, and the first marker after it starts the tail;
/// whether a section is off is the grammar's own answer. The text's code
/// units are only styled, never changed, so the caret and the selection
/// keep their offsets.
class _VocabularyTextController extends TextEditingController {
  _VocabularyTextController({super.text});

  static const int _semicolon = 0x3B;

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final base = style ?? const TextStyle();
    final ink = base.color ?? Theme.of(context).colorScheme.onSurface;
    final composing = withComposing && value.isComposingRangeValid
        ? value.composing
        : TextRange.empty;
    final spans = <InlineSpan>[];

    void add(int start, int end, TextStyle segment) {
      if (end <= start) return;
      // The composing region keeps its underline across the tiers.
      final cuts = {
        start,
        end,
        composing.start,
        composing.end,
      }.where((at) => at >= start && at <= end).toList()..sort();
      for (var i = 0; i + 1 < cuts.length; i++) {
        final from = cuts[i];
        final to = cuts[i + 1];
        final underlined = from >= composing.start && to <= composing.end;
        spans.add(
          TextSpan(
            text: text.substring(from, to),
            style: underlined
                ? segment.copyWith(decoration: TextDecoration.underline)
                : segment,
          ),
        );
      }
    }

    var off = false;
    var lineStart = 0;
    while (true) {
      final newline = text.indexOf('\n', lineStart);
      final lineEnd = newline < 0 ? text.length : newline;
      final raw = text.substring(lineStart, lineEnd);
      final isHeading = VocabularyLine.isHeadingText(raw);
      if (isHeading) off = VocabularyLine.parse(raw).isOff;
      TextStyle tier(double alpha, {FontWeight? weight}) => base.copyWith(
        color: ink.withValues(
          alpha:
              ink.a *
              (off ? math.min(alpha, FormMetrics.switchedOffTextAlpha) : alpha),
        ),
        fontWeight: weight,
      );
      final marker = tier(MarkdownConstants.syntaxMarkerAlpha);
      final tail = tier(MarkdownConstants.hintTextAlpha);

      var at = lineStart;
      if (isHeading) {
        final open = lineStart + raw.indexOf(VocabularyLine.marker);
        add(at, open, tier(1));
        var run = open;
        while (run < lineEnd && text.codeUnitAt(run) == _semicolon) {
          run++;
        }
        add(open, run, marker);
        at = run;
      }
      final split = text.indexOf(VocabularyLine.marker, at);
      final textEnd = split < 0 || split >= lineEnd ? lineEnd : split;
      add(at, textEnd, tier(1, weight: isHeading ? FontWeight.w500 : null));
      var cursor = textEnd;
      while (cursor < lineEnd) {
        final next = text.indexOf(VocabularyLine.marker, cursor);
        final markerAt = next < 0 || next >= lineEnd ? lineEnd : next;
        add(cursor, markerAt, tail);
        if (markerAt >= lineEnd) break;
        add(markerAt, markerAt + VocabularyLine.marker.length, marker);
        cursor = markerAt + VocabularyLine.marker.length;
      }
      if (newline < 0) break;
      add(lineEnd, lineEnd + 1, base);
      lineStart = lineEnd + 1;
    }
    return TextSpan(style: base, children: spans);
  }
}

/// A section's name is a label, never a line: a run of semicolons is
/// written as one, so the marker can be neither typed nor pasted into it and
/// the dialog's warning judges what the draft stores — `Legs ;; off` would
/// warn about nothing and add nothing. The caret keeps its place among the
/// characters that stay.
class _SectionLabelFormatter extends TextInputFormatter {
  const _SectionLabelFormatter();

  static const int _semicolon = 0x3B;

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final text = newValue.text;
    if (!text.contains(VocabularyLine.marker)) return newValue;
    final kept = StringBuffer();
    // How many characters before each offset were dropped.
    final dropped = List<int>.filled(text.length + 1, 0);
    var count = 0;
    for (var i = 0; i < text.length; i++) {
      dropped[i] = count;
      final unit = text.codeUnitAt(i);
      if (unit == _semicolon && i > 0 && text.codeUnitAt(i - 1) == _semicolon) {
        count++;
      } else {
        kept.writeCharCode(unit);
      }
    }
    dropped[text.length] = count;
    int at(int offset) =>
        offset < 0 || offset > text.length ? offset : offset - dropped[offset];
    final selection = newValue.selection;
    return TextEditingValue(
      text: kept.toString(),
      selection: selection.copyWith(
        baseOffset: at(selection.baseOffset),
        extentOffset: at(selection.extentOffset),
      ),
    );
  }
}

/// The composer's cap counts what the term sheet caps — the line's text, a
/// term or a heading's label as [VocabularyLine.parse] reads it — never its
/// keywords. An edit that would leave the text longer than
/// [kVocabularyTermMaxLength] and longer than it was is refused whole, so a
/// paste is never cut silently, keywords first.
class _ComposerCapFormatter extends TextInputFormatter {
  const _ComposerCapFormatter();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final length = VocabularyLine.parse(newValue.text).text.length;
    if (length <= kVocabularyTermMaxLength) return newValue;
    return length > VocabularyLine.parse(oldValue.text).text.length
        ? oldValue
        : newValue;
  }
}
