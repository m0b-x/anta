import 'dart:async';

import 'package:flutter/widgets.dart';

import '../l10n/app_localizations.dart';
import '../models/item_label.dart';
import '../services/app_commands.dart';
import '../widgets/label_dot.dart';
import 'list_keys.dart';
import 'selection_controller.dart';

/// A row of a notes list and what can be done to it, whoever asks: its own
/// menu, a key, or the menu bar.
///
/// What asks something first is given an `isThere`, which says whether the row
/// is one of the list still: it may leave under the question.
abstract interface class ListRow {
  String get id;

  /// Whether it is the partner's, which nothing here changes or sends.
  bool get isTheirs;
  ItemLabel get label;

  void open(BuildContext context);
  void openMenu(Offset at);

  /// Answers whether the row was given another name.
  Future<bool> rename(BuildContext context, ValueGetter<bool> isThere);
  void move(BuildContext context, ValueGetter<bool> isThere);
  void setLabel(BuildContext context, ItemLabel label);
  void sendCopy(BuildContext context, ValueGetter<bool> isThere);
  void confirmDelete(BuildContext context, ValueGetter<bool> isThere);
}

/// What a list whose rows are picked does with all of them, by the functions
/// its toolbar calls.
@immutable
class PickedRows {
  const PickedRows({
    required this.selection,
    required this.commonLabel,
    required this.onMove,
    required this.onLabel,
    required this.onSendCopy,
    required this.onRenamed,
  });

  final SelectionController selection;

  /// The label they all have, null where they differ. Read with the menu bar.
  final ValueGetter<ItemLabel?> commonLabel;
  final VoidCallback onMove;
  final ValueChanged<ItemLabel> onLabel;
  final VoidCallback onSendCopy;

  /// The one that was picked has another name now.
  final VoidCallback onRenamed;
}

/// What a notes list of the Mac's list column answers the menu bar with for its
/// rows, and the one rule for which of them that is.
///
/// Everything here is asked at every read of the menu bar, so what the page
/// hands over must be cheap, and tell [AppCommands.refresh] as it changes.
class ListCommands {
  const ListCommands({
    required this.keys,
    required this.openId,
    required this.rowOf,
    required this.isListed,
    this.picked,
  });

  final ListKeys keys;

  /// The open note, whose row is the current one where the list has it.
  final ValueGetter<String?> openId;

  /// The row by its id, scrolled into view or not; null where there is none.
  final ListRow? Function(String id) rowOf;

  /// Whether a row is one of the list still, and not only drawn until the list
  /// is read again.
  final bool Function(String id) isListed;

  /// Null for a list whose rows are not picked.
  final PickedRows? picked;

  /// What is picked, for every command below: the rows of the selection where
  /// one stands, and that is none while the mode has none picked; else the row
  /// that shows the ring of the keys; else the open note's, but no row while
  /// the list is on its way to one. Never the folder whose list this is.
  ///
  /// A selection is meant with its rows out of view, or not read yet: how many
  /// they are stands in the toolbar and beside the list.
  bool get _isPicking => picked?.selection.isActive ?? false;

  bool get _hasAny =>
      _isPicking ? picked!.selection.count > 0 : _marked != null;

  ListRow? get _marked =>
      keys.isOnTheWay ? null : _mine(keys.marked ?? openId());

  /// That row where it is one alone.
  ListRow? get _only => !_isPicking
      ? _marked
      : picked!.selection.count == 1
      ? _mine(picked!.selection.items.single.id)
      : null;

  ListRow? _mine(String? id) {
    if (id == null || !isListed(id)) return null;
    final row = rowOf(id);
    return row == null || row.isTheirs ? null : row;
  }

  ItemLabel? get _label => _isPicking ? picked!.commonLabel() : _marked?.label;

  /// Whether nobody sees any row, the menu bar being there while the window is
  /// closed or in the Dock too. What would be done at once, and asked by
  /// nothing, only brings the window back then. The app is told a quarter of a
  /// second after the window went; sooner than that the row has just been seen.
  static bool get _isUnseen =>
      WidgetsBinding.instance.lifecycleState == AppLifecycleState.hidden;

  /// From a [context] of the page, whose build this is a part of.
  Map<AppCommandId, AppCommandBinding> answers(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // As a row's own menu has them, *No label* first.
    const labels = ItemLabel.values;

    void act(
      void Function(ListRow row, ValueGetter<bool> isThere) onRow, {
      required void Function(PickedRows picked) onPicked,
    }) {
      if (_isPicking) return onPicked(picked!);
      if (_marked case final row?) onRow(row, () => isListed(row.id));
    }

    return {
      AppCommandId.rename: AppCommandBinding(
        isEnabled: () => _only != null,
        invoke: () => unawaited(_rename(context)),
      ),
      AppCommandId.moveToFolder: AppCommandBinding(
        isEnabled: () => _hasAny,
        invoke: () => act(
          (row, isThere) => row.move(context, isThere),
          onPicked: (picked) => picked.onMove(),
        ),
      ),
      AppCommandId.setLabel: AppCommandBinding.submenu(
        isEnabled: () => _hasAny,
        children: () => [
          for (final label in labels)
            (
              label: label.displayName(l10n),
              invoke: () {
                if (_isUnseen) return;
                act(
                  (row, _) => row.setLabel(context, label),
                  onPicked: (picked) => picked.onLabel(label),
                );
              },
            ),
        ],
        checkedChild: () => switch (_label) {
          final label? => labels.indexOf(label),
          null => null,
        },
      ),
      AppCommandId.sendCopy: AppCommandBinding(
        isEnabled: () => _hasAny,
        invoke: () => act(
          (row, isThere) => row.sendCopy(context, isThere),
          onPicked: (picked) => picked.onSendCopy(),
        ),
      ),
      // With the keys anywhere else ⌘⌫ deletes to the start of the line there,
      // or does nothing. The key's own rule says of what this is, for it is
      // the same press.
      AppCommandId.delete: AppCommandBinding(
        isEnabled: () => AppCommands.hasKeys(keys.node) && _hasAny,
        invoke: () {
          if (!_isUnseen) keys.delete();
        },
      ),
    };
  }

  Future<void> _rename(BuildContext context) async {
    final row = _only;
    if (row == null) return;
    final isOfPicked = _isPicking;
    final isRenamed = await row.rename(context, () => isListed(row.id));
    if (isRenamed && isOfPicked) picked!.onRenamed();
  }
}
