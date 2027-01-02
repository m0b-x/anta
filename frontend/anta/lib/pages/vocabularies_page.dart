import 'dart:async';

import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/app_constants.dart';
import '../constants/app_spacing.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/vocabulary.dart';
import '../services/app_navigator.dart';
import '../services/shell_controller.dart' show UnstampedPage;
import '../services/vocabulary_service.dart';
import '../utils/custom_snackbar.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/column_empty_state.dart';
import '../widgets/content_rows.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/form_rows.dart';
import '../widgets/settings_reorder.dart';
import '../widgets/unified_app_bars.dart';
import 'vocabulary_editor_page.dart';

/// Management page for the editor's suggestion lists. Create, edit, switch
/// and reorder vocabularies; the terms themselves are edited in
/// [VocabularyEditorPage].
///
/// Order matters beyond looks: it is the tie-break the suggestion bar ranks by,
/// so dragging a list to the top makes it win ties everywhere.
///
/// Mutations go directly through [VocabularyService] (the same service-direct
/// pattern the category settings use); the in-memory `Vocabularies` cache is
/// updated by the service, so the editor reflects changes on its next open.
class VocabulariesPage extends StatefulWidget {
  const VocabulariesPage({super.key});

  @override
  State<VocabulariesPage> createState() => _VocabulariesPageState();
}

/// The items of a row's ⋮.
enum _ListAction { edit, toggle, byName, up, down, delete }

class _VocabulariesPageState extends State<VocabulariesPage> {
  VocabularyService? _service;
  List<Vocabulary> _vocabularies = const [];
  bool _isLoading = true;

  /// The lists re-read beneath the page — a sync pull, a restore, another
  /// database's service taking over after a switch.
  StreamSubscription<void>? _changes;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _changes?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    final service = await VocabularyService.getInstance();
    if (!mounted) return;
    _changes = service.changes.listen((_) => unawaited(_reresolve()));
    setState(() {
      _service = service;
      _vocabularies = service.vocabularies;
      _isLoading = false;
    });
  }

  void _refresh() {
    final service = _service;
    if (service == null) return;
    setState(() => _vocabularies = service.vocabularies);
  }

  /// The singleton as it is now: after a database switch the instance this
  /// page loaded through answers for the closed database.
  Future<void> _reresolve() async {
    final service = await VocabularyService.getInstance();
    if (!mounted) return;
    setState(() {
      _service = service;
      _vocabularies = service.vocabularies;
    });
  }

  Future<void> _create() async {
    final created = await AppNavigator.push<Vocabulary>(
      context,
      const VocabularyEditorPage(),
      kind: UnstampedPage.vocabularyEditor,
    );
    if (created == null || !mounted) return;
    _refresh();
  }

  Future<void> _edit(Vocabulary vocabulary) async {
    final updated = await AppNavigator.push<Vocabulary>(
      context,
      VocabularyEditorPage(initial: vocabulary),
      kind: UnstampedPage.vocabularyEditor,
    );
    if (updated == null || !mounted) return;
    _refresh();
  }

  Future<void> _setEnabled(Vocabulary vocabulary, bool isEnabled) async {
    await _service?.setEnabled(vocabulary.id, isEnabled);
    if (!mounted) return;
    _refresh();
  }

  Future<void> _setByNameOnly(Vocabulary vocabulary, bool byNameOnly) async {
    await _service?.setByNameOnly(vocabulary.id, byNameOnly);
    if (!mounted) return;
    _refresh();
  }

  Future<void> _delete(Vocabulary vocabulary) async {
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.deleteVocabulary,
      content: l10n.deleteVocabularyConfirm(vocabulary.name),
      confirmText: l10n.delete,
      icon: Icons.delete_rounded,
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;
    await _service?.deleteVocabulary(vocabulary.id);
    if (!mounted) return;
    _refresh();
    CustomSnackbar.showSuccess(context, l10n.vocabularyDeleted);
  }

  /// [newIndex] counts against the list with the moved row already taken
  /// out, as `onReorderItem` reports it. A drop back into its own slot
  /// writes nothing: the write would only tick every row's clock.
  Future<void> _reorder(int oldIndex, int newIndex) async {
    if (oldIndex == newIndex) return;
    final ordered = List<Vocabulary>.from(_vocabularies);
    final moved = ordered.removeAt(oldIndex);
    ordered.insert(newIndex, moved);
    setState(() => _vocabularies = ordered);
    await _service?.reorder([for (final v in ordered) v.id]);
    if (!mounted) return;
    _refresh();
  }

  /// One slot up ([delta] -1) or down (+1): the menu's and the screen
  /// reader's way to do what the handle does, written as a drop is.
  Future<void> _moveBy(int index, int delta) {
    final to = index + delta;
    if (to < 0 || to >= _vocabularies.length) return Future.value();
    return _reorder(index, to);
  }

  /// The row's second line: its counts, then what sets it apart. The dot
  /// carries a no-break space before it, so a wrapped line never starts
  /// with one.
  String _captionFor(Vocabulary vocabulary, AppLocalizations l10n) {
    final sections = vocabulary.items.where((item) => item.isComment).length;
    return [
      l10n.vocabularyTermCount(vocabulary.termCount),
      if (sections > 0) l10n.vocabularySectionCount(sections),
      if (!vocabulary.isEnabled) l10n.vocabularyOff,
      if (vocabulary.byNameOnly) l10n.vocabularyByNameOnly,
    ].join(AppConstants.captionSeparator);
  }

  /// The row's ⋮. Every item is always listed and disabled in place where it
  /// would do nothing, so the menu never changes shape under the finger. The
  /// Mac's right-click has the same one: [at] is the pointer then, and [anchor]
  /// the page's, which outlives the row.
  Future<void> _openMenu(BuildContext anchor, int index, {Offset? at}) async {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final vocabulary = _vocabularies[index];
    final action = await showFormMenu<_ListAction>(
      anchor,
      at: at,
      items: [
        FormMenuItem(
          value: _ListAction.edit,
          label: l10n.edit,
          icon: Icons.edit_rounded,
          identifier: SemanticsIds.vocabularyMenuEdit,
        ),
        FormMenuItem(
          value: _ListAction.toggle,
          label: vocabulary.isEnabled
              ? l10n.vocabularySwitchOff
              : l10n.vocabularySwitchOn,
          icon: vocabulary.isEnabled
              ? Icons.toggle_off_outlined
              : Icons.toggle_on_outlined,
          identifier: SemanticsIds.vocabularyMenuToggle,
        ),
        // Inert on a list that is off, as the editor's switch is: such a
        // list is offered nowhere, by name or otherwise, and the flag keeps
        // its value for when it is switched on again.
        FormMenuItem(
          value: _ListAction.byName,
          label: l10n.vocabularyByNameOnly,
          icon: Icons.alternate_email_rounded,
          identifier: SemanticsIds.vocabularyMenuByName,
          enabled: vocabulary.isEnabled,
        ),
        FormMenuItem(
          value: _ListAction.up,
          label: l10n.vocabularyMoveUp,
          icon: Icons.arrow_upward_rounded,
          identifier: SemanticsIds.vocabularyMenuUp,
          enabled: index > 0,
        ),
        FormMenuItem(
          value: _ListAction.down,
          label: l10n.vocabularyMoveDown,
          icon: Icons.arrow_downward_rounded,
          identifier: SemanticsIds.vocabularyMenuDown,
          enabled: index < _vocabularies.length - 1,
        ),
        FormMenuItem(
          value: _ListAction.delete,
          label: l10n.deleteVocabulary,
          icon: Icons.delete_outline_rounded,
          identifier: SemanticsIds.vocabularyMenuDelete,
          color: colorScheme.error,
        ),
      ],
      selected: vocabulary.byNameOnly ? _ListAction.byName : null,
      menuWidth: FormMetrics.menuWidth,
    );
    if (action == null || !mounted) return;
    // The lists can be re-read while the menu is open — a sync pull, a
    // restore: the row is found again by its id, and a list that has gone
    // takes its menu's answer with it. The two switches still write what
    // their labels said, read when the menu opened.
    final now = _vocabularies.indexWhere((v) => v.id == vocabulary.id);
    if (now < 0) return;
    switch (action) {
      case _ListAction.edit:
        unawaited(_edit(_vocabularies[now]));
      case _ListAction.toggle:
        unawaited(_setEnabled(vocabulary, !vocabulary.isEnabled));
      case _ListAction.byName:
        unawaited(_setByNameOnly(vocabulary, !vocabulary.byNameOnly));
      case _ListAction.up:
        unawaited(_moveBy(now, -1));
      case _ListAction.down:
        unawaited(_moveBy(now, 1));
      case _ListAction.delete:
        unawaited(_delete(vocabulary));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final onMac = MacLayout.active;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      appBar: SettingsAppBar(
        title: l10n.vocabularies,
        identifier: SemanticsIds.vocabulariesTitle,
        actions: onMac
            ? [
                AutomationId(
                  identifier: SemanticsIds.vocabulariesAdd,
                  child: IconButton(
                    icon: const Icon(Icons.add_rounded),
                    tooltip: l10n.createVocabulary,
                    onPressed: _isLoading ? null : _create,
                  ),
                ),
              ]
            : null,
      ),
      floatingActionButton: onMac
          ? null
          : AutomationId(
              identifier: SemanticsIds.vocabulariesAdd,
              child: FloatingActionButton(
                heroTag: null,
                tooltip: l10n.createVocabulary,
                onPressed: _create,
                child: const Icon(Icons.add_rounded),
              ),
            ),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _vocabularies.isEmpty
            ? onMac
                  ? ColumnEmptyState(
                      icon: Icons.format_list_bulleted_rounded,
                      text: l10n.vocabulariesEmptyTitle,
                      hint: l10n.vocabulariesEmpty,
                    )
                  : const _EmptyState()
            : Semantics(
                identifier: SemanticsIds.vocabulariesList,
                child: CustomScrollView(
                  slivers: [
                    const SliverPadding(
                      padding: EdgeInsets.only(top: FormMetrics.bodyTop),
                    ),
                    SliverReorderableList(
                      itemCount: _vocabularies.length,
                      onReorderItem: _reorder,
                      proxyDecorator: _liftedRow,
                      itemBuilder: (context, index) => KeyedSubtree(
                        key: ValueKey(_vocabularies[index].id),
                        child: _rowAt(index, l10n),
                      ),
                    ),
                    // The FAB floats over the list's end: the last row
                    // scrolls clear of it. The Mac has none.
                    if (!onMac)
                      const SliverPadding(
                        padding: EdgeInsets.only(
                          bottom: AppSpacing.fabClearance,
                        ),
                      ),
                  ],
                ),
              ),
      ),
    );
  }

  Widget _rowAt(int index, AppLocalizations l10n, {bool lifted = false}) {
    final vocabulary = _vocabularies[index];
    final last = _vocabularies.length - 1;
    return _VocabularyRow(
      vocabulary: vocabulary,
      caption: _captionFor(vocabulary, l10n),
      position: lifted
          ? RowGroupPosition.single
          : _positionIn(index, _vocabularies.length),
      dragIndex: index,
      lifted: lifted,
      onTap: () => _edit(vocabulary),
      onMoveUp: lifted || index == 0
          ? null
          : () => unawaited(_moveBy(index, -1)),
      onMoveDown: lifted || index == last
          ? null
          : () => unawaited(_moveBy(index, 1)),
      onMenu: (anchor) => _openMenu(anchor, index),
      onSecondaryClick: (at) => unawaited(_openMenu(context, index, at: at)),
    );
  }

  static RowGroupPosition _positionIn(int index, int length) {
    if (length == 1) return RowGroupPosition.single;
    if (index == 0) return RowGroupPosition.first;
    if (index == length - 1) return RowGroupPosition.last;
    return RowGroupPosition.middle;
  }

  /// The lifted row: one card of its own, whatever its place in the group,
  /// under the shared proxy. Inset and top-aligned by hand rather than drawn
  /// in a single-position shell: the proxy's box is the dragged item's own,
  /// and a shell's group gap under a row that had none would squeeze it.
  Widget _liftedRow(Widget child, int index, Animation<double> animation) {
    if (index >= _vocabularies.length) return child;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: RowMetrics.groupInset),
      child: Align(
        alignment: Alignment.topCenter,
        child: reorderDragProxy(
          _rowAt(index, AppLocalizations.of(context)!, lifted: true),
          index,
          animation,
          // The card's own corner, so the shadow follows it.
          borderRadius: BorderRadius.all(
            Radius.circular(RowMetrics.groupRadius),
          ),
        ),
      ),
    );
  }
}

/// One list on the browser's two-line content row: the handle, the list's
/// glyph, its name over its caption, and the ⋮ — the categories page's row
/// without the avatar.
class _VocabularyRow extends StatelessWidget {
  final Vocabulary vocabulary;
  final String caption;
  final RowGroupPosition position;

  /// Index in the enclosing reorderable list.
  final int dragIndex;

  /// Drawn as the drag proxy's card rather than inside its group.
  final bool lifted;

  final VoidCallback onTap;

  /// The row's "Move up" / "Move down" semantics actions; null where the row
  /// cannot move that way, which leaves the action off the node.
  final VoidCallback? onMoveUp;
  final VoidCallback? onMoveDown;
  final void Function(BuildContext anchor) onMenu;

  /// [onMenu] at the pointer, on the Mac.
  final ValueChanged<Offset> onSecondaryClick;

  const _VocabularyRow({
    required this.vocabulary,
    required this.caption,
    required this.position,
    required this.dragIndex,
    required this.lifted,
    required this.onTap,
    required this.onMoveUp,
    required this.onMoveDown,
    required this.onMenu,
    required this.onSecondaryClick,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final reorderLabel = l10n.vocabularyReorderList(vocabulary.name);

    // The handle sits inside the row's ink well: a short tap on it, meant as
    // the start of a drag, is taken here and does nothing rather than open
    // the editor. Its drag listener is below this and untouched.
    final handle = GestureDetector(
      onTap: () {},
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      child: ReorderHandle(index: dragIndex, label: reorderLabel),
    );
    Widget glyph = Icon(
      Icons.format_list_bulleted_rounded,
      size: RowMetrics.glyphSize,
      color: colorScheme.onSurfaceVariant,
    );
    // Only the glyph dims on a list that is off: the caption says Off, and
    // dimmed text on an operable row would fail contrast.
    if (!vocabulary.isEnabled) {
      glyph = Opacity(opacity: FormMetrics.disabledOpacity, child: glyph);
    }

    Widget body = InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          minHeight: RowMetrics.twoLineMinHeight,
        ),
        child: Padding(
          padding: const EdgeInsets.only(left: RowMetrics.reorderHandleLead),
          child: Row(
            children: [
              handle,
              glyph,
              SizedBox(width: RowMetrics.gap),
              Expanded(
                child: _RowTexts(name: vocabulary.name, caption: caption),
              ),
            ],
          ),
        ),
      ),
    );
    // A long press anywhere on the row lifts it, as the handle does at once. On
    // the Mac the handle alone does: there is no finger to hold the row.
    if (!lifted && !MacLayout.active) {
      body = ReorderableDelayedDragStartListener(index: dragIndex, child: body);
    }

    // One node with the name, the caption and the handle's name, in that
    // order; the ⋮ is a sibling node, which a merged row could keep neither
    // ordered nor operable. The handle's name promises a reorder, and a
    // screen reader cannot drag: the node carries it as two actions.
    final row = Row(
      children: [
        Expanded(
          child: Semantics(
            container: true,
            identifier: lifted
                ? null
                : SemanticsIds.vocabularyRow(vocabulary.id),
            button: true,
            excludeSemantics: true,
            label: [vocabulary.name, caption, reorderLabel].join('\n'),
            onTap: onTap,
            customSemanticsActions: {
              CustomSemanticsAction(label: l10n.vocabularyMoveUp): ?onMoveUp,
              CustomSemanticsAction(label: l10n.vocabularyMoveDown):
                  ?onMoveDown,
            },
            child: body,
          ),
        ),
        Builder(
          builder: (anchor) => FormTrailingButton(
            icon: Icons.more_vert_rounded,
            tooltip: l10n.vocabularyListActions,
            identifier: lifted
                ? null
                : SemanticsIds.vocabularyRowMenu(vocabulary.id),
            onPressed: () => onMenu(anchor),
          ),
        ),
      ],
    );

    if (lifted) {
      return Material(
        type: MaterialType.card,
        clipBehavior: Clip.antiAlias,
        color: colorScheme.rowGroup,
        borderRadius: BorderRadius.all(
          Radius.circular(RowMetrics.groupRadius),
        ),
        child: row,
      );
    }
    return ContentRowShell(
      position: position,
      dividerIndent: RowMetrics.reorderGlyphTextInset,
      onSecondaryClick: onSecondaryClick,
      child: row,
    );
  }
}

/// A list's name over its caption. The caption wraps as far as it needs:
/// clamped, German at 2.0 cut "Nur über den Namen" mid-word.
class _RowTexts extends StatelessWidget {
  final String name;
  final String caption;

  const _RowTexts({required this.name, required this.caption});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Padding(
      padding: EdgeInsets.symmetric(
        vertical: RowMetrics.twoLinePadding.vertical / 2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            name,
            style: TextStyle(
              fontSize: RowMetrics.titleFontSize,
              fontWeight: FontWeight.w400,
              height: FormMetrics.labelLineHeight / RowMetrics.titleFontSize,
              color: colorScheme.onSurface,
            ),
          ),
          const SizedBox(height: RowMetrics.lineGap),
          Text(
            caption,
            style: TextStyle(
              fontSize: RowMetrics.secondLineFontSize,
              height:
                  FormMetrics.captionLineHeight / RowMetrics.secondLineFontSize,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// No list yet: the glyph, a title and the line that says what a list is
/// for, centred in the room the FAB leaves. Scrolls rather than overflows at
/// a large text scale on a short phone.
class _EmptyState extends StatelessWidget {
  const _EmptyState();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final theme = Theme.of(context);
    return CustomScrollView(
      slivers: [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(RowMetrics.emptyStatePadding),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.format_list_bulleted_rounded,
                    size: RowMetrics.emptyStateGlyphSize,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(height: RowMetrics.emptyStateTitleGap),
                  Text(
                    l10n.vocabulariesEmptyTitle,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.titleMedium,
                  ),
                  const SizedBox(height: RowMetrics.emptyStateLineGap),
                  Text(
                    l10n.vocabulariesEmpty,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
