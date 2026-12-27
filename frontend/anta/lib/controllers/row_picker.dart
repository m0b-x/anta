import '../models/movable_item.dart';
import 'selection_controller.dart';

/// A row of a list as [RowPicker] sees it. [ref] is null for one that nothing
/// picks, a partner's folder.
typedef PickableRow = ({String id, MovableItemRef? ref});

/// Picks rows of a list as the Mac does, with Command and with Shift, into the
/// page's [SelectionController].
///
/// A stretch is what lies between the row that was clicked last and the one
/// Shift is held over. It is made anew each time from what was picked before
/// it, so that a nearer row shortens it.
class RowPicker {
  RowPicker(this._selection);

  final SelectionController _selection;

  /// Where a stretch begins: the row that was clicked last, or that the keys
  /// went to. After it are the other rows of the stretch that is there, to its
  /// end: as one leaves the list, the next is the beginning.
  List<String> _from = const [];

  /// What was picked beside the stretch, while there is one.
  Set<MovableItemRef> _beside = const {};
  bool _isStretching = false;

  /// The row [id] was clicked with no key held, or has the keys now.
  void cameTo(String id) {
    _from = [id];
    _isStretching = false;
  }

  /// The keys went to [id] of [rows] because the row they were on is gone. A
  /// stretch begins where it did while any row of it is there.
  void follow(String id, {required List<PickableRow> rows}) {
    final there = {for (final row in rows) row.id};
    if (!_from.any(there.contains)) _from = [id];
  }

  /// Picks [row], or lets it go.
  ///
  /// [open] is the open note's row. It wears the fill of a picked one, so the
  /// click that begins a selection on another row picks it too.
  void toggle(PickableRow row, {MovableItemRef? open}) {
    final ref = row.ref;
    if (ref == null) return;
    cameTo(row.id);
    if (!_selection.isActive) {
      _selection.replaceAll({?open, ref});
      return;
    }
    final picked = _selection.items;
    if (!picked.remove(ref)) picked.add(ref);
    _selection.replaceAll(picked);
  }

  /// Picks all of [rows] from where the stretch begins to the row [id], in the
  /// order they stand in. With no row clicked yet it begins at the [open]
  /// note's, else it is [id] alone.
  void stretchTo(
    String id, {
    required List<PickableRow> rows,
    MovableItemRef? open,
  }) {
    final places = {for (final (place, row) in rows.indexed) row.id: place};
    final to = places[id];
    if (to == null) return;
    final from =
        _from.map((id) => places[id]).nonNulls.firstOrNull ??
        places[open?.id] ??
        to;
    if (!_isStretching) {
      _beside = _selection.isActive ? _selection.items : {?open};
    }
    _isStretching = true;
    final (first, last) = from < to ? (from, to) : (to, from);
    final stretch = rows.sublist(first, last + 1);
    _from = [for (final row in from < to ? stretch : stretch.reversed) row.id];
    _selection.replaceAll({..._beside, for (final row in stretch) ?row.ref});
  }

  /// Picks all of [refs].
  void pickAll(Iterable<MovableItemRef> refs) {
    _isStretching = false;
    _selection.replaceAll(refs);
  }

  /// The rows [ids] are no longer in the list.
  void left(Set<String> ids) {
    _from = [
      for (final id in _from)
        if (!ids.contains(id)) id,
    ];
    _beside = {
      for (final ref in _beside)
        if (!ids.contains(ref.id)) ref,
    };
    _selection.letGoOf((ref) => ids.contains(ref.id));
  }

  /// The selection is over. The next stretch begins where the last one went,
  /// which is the row that has the keys: also where all was picked after it.
  void ended() {
    if (_from.length > 1) _from = [_from.last];
    _beside = const {};
    _isStretching = false;
  }
}
