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
  /// went to.
  String? _from;

  /// What was picked beside the stretch, while there is one.
  Set<MovableItemRef> _beside = const {};
  bool _isStretching = false;

  /// The row [id] was clicked with no key held, or has the keys now.
  void cameTo(String id) {
    _from = id;
    _isStretching = false;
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
    int placeOf(String? id) => rows.indexWhere((row) => row.id == id);
    final to = placeOf(id);
    if (to < 0) return;
    var from = placeOf(_from);
    if (from < 0) from = placeOf(open?.id);
    if (from < 0) from = to;
    if (!_isStretching) {
      _beside = _selection.isActive ? _selection.items : {?open};
    }
    _from = rows[from].id;
    _isStretching = true;
    final (first, last) = from < to ? (from, to) : (to, from);
    _selection.replaceAll({
      ..._beside,
      for (final row in rows.getRange(first, last + 1)) ?row.ref,
    });
  }

  /// Picks all of [refs].
  void pickAll(Iterable<MovableItemRef> refs) {
    _isStretching = false;
    _selection.replaceAll(refs);
  }

  /// The row [id] is no longer in the list.
  void left(String id) {
    if (_from == id) _from = null;
    _beside = {
      for (final ref in _beside)
        if (ref.id != id) ref,
    };
    _selection.letGoOf((ref) => ref.id == id);
  }

  /// The selection is over; where the next stretch begins stays.
  void ended() {
    _beside = const {};
    _isStretching = false;
  }
}
