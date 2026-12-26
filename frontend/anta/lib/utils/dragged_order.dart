import 'package:flutter/foundation.dart' show listEquals;

/// The order a drag gave one group of a list, folders or notes, drawn until
/// the group is read in it. The other group has nothing to do with it: it may
/// be read in any order meanwhile.
class DraggedOrder {
  List<String>? _ids;

  bool get isPending => _ids != null;

  /// The group stands as [ids] now, and is about to be written so.
  void dragged(List<String> ids) => _ids = ids;

  /// The order was not written, or another was asked for.
  void drop() => _ids = null;

  /// [rows], as they were read, in the order of the drag. Those that came in
  /// since join at the end, and one that left is not missed.
  ///
  /// The drag is over once the rows it knew are read in its order.
  List<T> arrange<T>(List<T> rows, String Function(T row) idOf) {
    final ids = _ids;
    if (ids == null) return rows;
    final known = ids.toSet();
    final read = {for (final row in rows) idOf(row): row};
    final dragged = [
      for (final id in ids)
        if (read.containsKey(id)) id,
    ];
    final asRead = [
      for (final id in read.keys)
        if (known.contains(id)) id,
    ];
    if (listEquals(dragged, asRead)) {
      _ids = null;
      return rows;
    }
    return [
      for (final id in dragged) read[id] as T,
      for (final row in rows)
        if (!known.contains(idOf(row))) row,
    ];
  }
}
