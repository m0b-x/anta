import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_theme.dart';
import '../constants/counter_metrics.dart';
import '../constants/form_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../controllers/list_keys.dart';
import '../l10n/app_localizations.dart';
import '../models/counter.dart';
import '../services/app_commands.dart';
import 'automation_id.dart';
import 'content_rows.dart';
import 'cut_text_tooltip.dart';
import 'flat_row.dart';
import 'form_menu_item.dart';
import 'infinite_scroll_list.dart';
import 'list_column_body.dart';
import 'value_stepper.dart';

/// What a page of counters holds of its rows on the Mac: their keys, their
/// rings and the value that is typed in one of them. Counters and Values per
/// Note are one list of the same rows, each of other things.
class CounterRowsController {
  CounterRowsController({
    required ValueChanged<String> onOpen,
    required void Function(String id, Offset at) onMenu,
    required ValueChanged<String> onDelete,
    required void Function(String id, int by) onCount,
    required ValueGetter<bool> canStore,
    required CounterScope? Function(String id) scopeOf,
    required VoidCallback onLost,
  }) : _draft = ValueDraft(
         canStore: canStore,
         scopeOf: scopeOf,
         onLost: onLost,
       ) {
    keys = ListKeys(
      rings: rings,
      scroll: scroll,
      openId: () => null,
      onLoadMore: () {},
      onOpen: onOpen,
      onMenu: onMenu,
      onDelete: (id) {
        if (id != null) onDelete(id);
      },
      onCount: onCount,
    );
    _draft.addListener(AppCommands.instance.refresh);
  }

  final RingedRows rings = RingedRows();
  final ScrollController scroll = ScrollController();
  late final ListKeys keys;

  final ValueNotifier<String?> _asked = ValueNotifier(null);
  final ValueDraft _draft;

  /// The rows as they were built last.
  List<String> _ids = const [];

  /// The row that goes to another place, and the order it is in until then.
  ({String id, List<String> from})? _moving;
  bool _isDisposed = false;

  void _update(List<String> ids) {
    keys.update(ids, hasMore: false);
    _ids = ids;
    final moving = _moving;
    if (moving == null || listEquals(ids, moving.from)) return;
    _moving = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_isDisposed && rings.hasKeys(moving.id)) keys.reveal(() {});
    });
  }

  /// Keeps the row [id], which has the keys, in view as it goes to another
  /// place: out of it no key would act on the row. To be called as the move is
  /// asked for; the rows stand otherwise once the store has answered.
  void follow(String id) => _moving = (id: id, from: _ids);

  /// Gives the keys to the row [id], which the page has just now, and brings it
  /// into view: a list puts what is new at its end. A value that is typed by
  /// then keeps them.
  void bringIn(String id) => WidgetsBinding.instance
    ..addPostFrameCallback((_) {
      if (_isDisposed || _draft.isTyping || !_ids.contains(id)) return;
      keys
        ..cameTo(id)
        ..reveal(() {});
    })
    ..scheduleFrame();

  /// Has the value of the row [id] typed, by a key or a menu, once the row is
  /// in view.
  void edit(String id) {
    keys.cameTo(id);
    keys.reveal(
      () => _asked
        ..value = id
        ..value = null,
    );
  }

  /// To be called once the page has read its rows again: see [ValueDraft.keep].
  void keepTyped() => _draft.keep();

  /// What the menu bar does to the row that shows the ring of the keys: Delete
  /// what ⌘⌫ does, and Rename what the page has for it. Neither while a value
  /// is typed: the field has the keys then, and the row's ring with them.
  Map<AppCommandId, AppCommandBinding> answers({
    ValueChanged<String>? onRename,
  }) {
    bool isEnabled() => keys.marked != null && !_draft.isTyping;
    return {
      if (onRename != null)
        AppCommandId.rename: AppCommandBinding(
          isEnabled: isEnabled,
          invoke: () {
            if (_isUnseen) return;
            if (keys.marked case final id?) onRename(id);
          },
        ),
      AppCommandId.delete: AppCommandBinding(
        isEnabled: isEnabled,
        invoke: () {
          if (!_isUnseen) keys.delete();
        },
      ),
    };
  }

  /// Whether the window is closed or in the Dock. Nobody sees the row then, and
  /// the command only has the window back.
  static bool get _isUnseen =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.hidden;

  /// Stores the number that is typed, which needs the page's bloc still.
  void dispose() {
    _isDisposed = true;
    _draft.dispose();
    _asked.dispose();
    keys.dispose();
    scroll.dispose();
    rings.dispose();
  }
}

/// One row of a [CounterRows]: a counter, or a note that has a value of one.
@immutable
class CounterRowData {
  const CounterRowData({
    required this.id,
    required this.icon,
    required this.title,
    this.secondLine,
    required this.isPinned,
    this.value,
    this.onOpen,
  });

  /// Of the counter or of the note.
  final String id;
  final IconData icon;
  final String title;

  /// Null for a row of one line.
  final String? secondLine;
  final bool isPinned;

  /// Null for a counter that has no value where the row stands: a chevron is in
  /// its place, for the row opens the page that has them.
  final CounterRowValue? value;

  /// What a click on the row opens; null for a row that only takes the keys.
  final VoidCallback? onOpen;
}

/// The value a row shows and changes; see [ValueStepper].
@immutable
class CounterRowValue {
  const CounterRowValue({
    required this.value,
    required this.step,
    required this.onStep,
    required this.onSet,
  });

  final int? value;
  final int step;
  final ValueChanged<int> onStep;
  final Future<void> Function(int value) onSet;
}

/// The rows of a page of counters on the Mac, flat and in one column at the
/// start of the page, put in order by the handle at their end
/// (`docs/macos-counters-charts-spec.md` §1, §5).
class CounterRows extends StatelessWidget {
  const CounterRows({
    super.key,
    required this.controller,
    required this.rows,
    required this.onReorder,
    required this.onMenu,
  });

  final CounterRowsController controller;
  final List<CounterRowData> rows;

  /// The row at the first index goes to the second of the list without it.
  final ReorderCallback onReorder;

  /// Opens the menu of a row under [anchor], its ⋮, or at the pointer.
  final void Function(String id, {BuildContext? anchor, Offset? at}) onMenu;

  /// From the page's edge to what the row's own inset leaves of it, so that the
  /// content starts under the title of the bar.
  static final double _inset =
      ShellMetrics.toolbarDetailPadding.start - ShellMetrics.listTextInset;

  @override
  Widget build(BuildContext context) {
    controller._update([for (final row in rows) row.id]);
    return ListColumnBody(
      keys: controller.keys,
      child: CustomScrollView(
        controller: controller.scroll,
        slivers: [
          SliverConstrainedCrossAxis(
            maxExtent: ShellMetrics.contentMaxWidth,
            sliver: SliverPadding(
              padding: EdgeInsets.fromLTRB(
                _inset,
                ShellMetrics.listTopPadding,
                _inset,
                ShellMetrics.listBottomPadding,
              ),
              sliver: InfiniteScrollSliver<CounterRowData>(
                items: rows,
                hasMore: false,
                isLoadingMore: false,
                onLoadMore: () {},
                controller: controller.scroll,
                reorder: RowReorder(
                  idAt: (index) => index < rows.length ? rows[index].id : null,
                  onReorder: onReorder,
                  proxyDecorator: (child, _, _) =>
                      Material(type: MaterialType.transparency, child: child),
                ),
                itemBuilder: (context, row, index) => _CounterFlatRow(
                  key: ValueKey(row.id),
                  controller: controller,
                  row: row,
                  index: index,
                  nextId: index + 1 < rows.length ? rows[index + 1].id : null,
                  onMenu: onMenu,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _CounterFlatRow extends StatelessWidget {
  const _CounterFlatRow({
    super.key,
    required this.controller,
    required this.row,
    required this.index,
    required this.nextId,
    required this.onMenu,
  });

  final CounterRowsController controller;
  final CounterRowData row;
  final int index;
  final String? nextId;
  final void Function(String id, {BuildContext? anchor, Offset? at}) onMenu;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final CounterRowData(:id, :secondLine) = row;
    final keys = controller.keys;
    final flat = FlatRow(id: id, rings: controller.rings, nextId: nextId);
    final padding = secondLine == null
        ? ShellMetrics.listSingleLinePadding
        : ShellMetrics.listTwoLinePadding;
    return FlatRowNode(
      flat: flat,
      identifier: SemanticsIds.counterRow(id),
      isSelected: false,
      isButton: row.onOpen != null,
      child: ContentRowShell(
        position: switch (index) {
          0 when nextId == null => RowGroupPosition.single,
          0 => RowGroupPosition.first,
          _ when nextId == null => RowGroupPosition.last,
          _ => RowGroupPosition.middle,
        },
        isFlat: true,
        flat: flat,
        dividerIndent:
            ShellMetrics.listRowInset + RowMetrics.glyphSize + RowMetrics.gap,
        onSecondaryClick: (at) {
          // The field has the click, and a menu of its own for it.
          if (controller._draft.isTypedAt(at)) return;
          keys.cameTo(id);
          onMenu(id, at: at);
        },
        child: InkWell(
          focusColor: Colors.transparent,
          canRequestFocus: false,
          excludeFromSemantics: row.onOpen == null,
          onTap: () => keys.click(id, row.onOpen ?? () {}),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: secondLine == null
                  ? FormMetrics.rowMinHeight
                  : RowMetrics.twoLineMinHeight,
            ),
            child: Padding(
              padding: padding.copyWith(right: ShellMetrics.listHandleGap),
              child: Row(
                children: [
                  Icon(
                    row.icon,
                    size: RowMetrics.glyphSize,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  SizedBox(width: RowMetrics.gap),
                  // The row's own number to a screen reader, beside the
                  // stepper's: the keys count on the row.
                  Expanded(
                    child: Semantics(
                      value: switch (row.value?.value) {
                        final value? => '$value',
                        null => null,
                      },
                      child: _buildText(colorScheme),
                    ),
                  ),
                  SizedBox(width: RowMetrics.gap),
                  _buildValue(colorScheme),
                  const SizedBox(width: CounterMetrics.menuGap),
                  _buildMenuButton(context),
                  FlatRowHandle(index: index),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildText(ColorScheme colorScheme) {
    final title = Row(
      children: [
        Flexible(
          child: CutTextTooltip(
            child: Text(
              row.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: RowMetrics.titleFontSize,
                fontWeight: FontWeight.w500,
                color: colorScheme.onSurface,
              ),
            ),
          ),
        ),
        if (row.isPinned) ...[
          const SizedBox(width: CounterMetrics.pinGap),
          Icon(
            Icons.push_pin_rounded,
            size: CounterMetrics.pinGlyphSize,
            color: colorScheme.primary,
          ),
        ],
      ],
    );
    final secondLine = row.secondLine;
    if (secondLine == null) return title;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        title,
        const SizedBox(height: RowMetrics.lineGap),
        CutTextTooltip(
          child: Text(
            secondLine,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: RowMetrics.secondLineFontSize,
              color: colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildValue(ColorScheme colorScheme) {
    final value = row.value;
    // Centred where the + of the other rows stands.
    if (value == null) {
      return SizedBox(
        width: ShellMetrics.toolbarButtonSize,
        child: Icon(
          Icons.chevron_right,
          size: RowMetrics.chevronSize,
          color: colorScheme.outline,
        ),
      );
    }
    final keys = controller.keys;
    return ValueStepper(
      id: row.id,
      draft: controller._draft,
      asked: controller._asked,
      name: row.title,
      value: value.value,
      step: value.step,
      onStep: (by) {
        keys.cameTo(row.id);
        value.onStep(by);
      },
      onSet: value.onSet,
      onLeft: ({required byKey}) =>
          byKey ? keys.cameByKey(row.id) : keys.cameTo(row.id),
    );
  }

  /// The one stop of Tab beside the list itself, in the row that has the keys.
  Widget _buildMenuButton(BuildContext context) => ListenableBuilder(
    listenable: controller.rings,
    builder: (context, child) => Focus(
      canRequestFocus: false,
      skipTraversal: true,
      includeSemantics: false,
      descendantsAreTraversable: controller.rings.hasKeys(row.id),
      child: child!,
    ),
    child: AutomationId(
      identifier: SemanticsIds.counterMenu(row.id),
      child: Builder(
        builder: (anchor) => IconButton(
          icon: Icon(Icons.more_vert, size: RowMetrics.glyphSize),
          tooltip: AppLocalizations.of(context)!.options,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
          onPressed: () {
            controller.keys.cameTo(row.id);
            onMenu(row.id, anchor: anchor);
          },
        ),
      ),
    ),
  );
}

/// Where the row [id] stands among [rows], each with whether it is pinned, and
/// where it stands one step [by] of that; null where that step would leave the
/// list, or the pinned rows for the others.
({int from, int to})? stepInGroup(
  List<(String id, bool isPinned)> rows,
  String id, {
  required int by,
}) {
  final from = rows.indexWhere((row) => row.$1 == id);
  final to = from + by;
  if (from < 0 || to < 0 || to >= rows.length || rows[to].$2 != rows[from].$2) {
    return null;
  }
  return (from: from, to: to);
}

/// Opens [items] as the menu of the row [id] of [controller], under [anchor] or
/// at the pointer, and rings the row for as long as it is open. The row has the
/// keys before, whichever way it was asked for, so that they are on it again as
/// this completes with what was chosen: null for nothing and where [page] is
/// gone.
Future<T?> showCounterRowMenu<T>(
  BuildContext page, {
  required CounterRowsController controller,
  required String id,
  required List<FormMenuItem<T>> items,
  BuildContext? anchor,
  Offset? at,
}) async {
  T? chosen;
  await controller.rings.whileMenu(id, () async {
    chosen = await showFormMenu<T>(
      anchor ?? page,
      at: at,
      isChoice: false,
      selected: null,
      menuWidth: AppTheme.menuWidth,
      items: items,
    );
  });
  return page.mounted ? chosen : null;
}
