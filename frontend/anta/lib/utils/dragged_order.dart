import 'package:flutter/foundation.dart' show listEquals;

/// The order that drags gave one group of a list, folders or notes, drawn until
/// the group is read in it. The other group has nothing to do with it: it may
/// be read in any order meanwhile.
///
/// A read can set out before a drag is written and answer after it. So none is
/// an answer until the last drag is written, and one after that is late where
/// it brings an order from before. Any other is what is stored now: the drag's,
/// or one that another device made since.
class DraggedOrder {
  List<String>? _ids;

  /// How many drags are still to be written.
  int _writes = 0;

  /// The orders the group was drawn or read in while there were any.
  final List<List<String>> _past = [];

  bool get isPending => _ids != null;

  /// The group stands as [ids] now, where it stood as [before], and is about to
  /// be written so.
  void dragged(List<String> ids, {required List<String> before}) {
    _past.add(before);
    _ids = ids;
    _writes++;
  }

  /// One drag was written, the first of those that were not.
  void written() {
    if (_writes > 0) _writes--;
  }

  /// The order was not written, or another was asked for.
  void drop() {
    _ids = null;
    _writes = 0;
    _past.clear();
  }

  /// [rows], as they were read, in the order of the drag. Those that came in
  /// since join at the end, and one that left is not missed.
  List<T> arrange<T>(List<T> rows, String Function(T row) idOf) {
    final ids = _ids;
    if (ids == null) return rows;
    final read = {for (final row in rows) idOf(row): row};
    final asRead = read.keys.toList();
    final isDragged = _isSame(asRead, ids);
    final isPast = !isDragged && _past.any((order) => _isSame(asRead, order));
    if (_writes == 0 && !isPast) drop();
    if (isDragged || !isPending) return rows;
    if (!isPast) _past.add(asRead);
    final known = ids.toSet();
    return [
      for (final id in ids)
        if (read.containsKey(id)) read[id] as T,
      for (final row in rows)
        if (!known.contains(idOf(row))) row,
    ];
  }

  /// Whether the rows that are in both orders stand alike in them.
  static bool _isSame(List<String> one, List<String> other) {
    final inOne = one.toSet();
    final inOther = other.toSet();
    return listEquals(
      one.where(inOther.contains).toList(),
      other.where(inOne.contains).toList(),
    );
  }
}
