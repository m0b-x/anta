import 'dart:async';

import 'package:flutter/foundation.dart' show VoidCallback, listEquals;

/// The order that drags gave one group of a list, folders or notes, drawn until
/// the group is read in it. The other group has nothing to do with it: it may
/// be read in any order meanwhile.
///
/// A read can set out before a drag is written and answer after it. So none is
/// an answer until the last drag is written, and one after that is late where
/// it brings an order from before. Any other is what is stored now: the drag's,
/// or one that another device made since.
///
/// An order from before can be what is stored, put back by another device, and
/// nothing more is read then. So none is late any more once [lateness] is over
/// since the last write.
class DraggedOrder {
  DraggedOrder({required this.onLapse});

  /// Has the group drawn again, as it was read.
  final VoidCallback onLapse;

  /// Many times what a read takes.
  static const Duration lateness = Duration(seconds: 3);

  List<String>? _ids;

  /// The drags that are still to be written.
  final Set<Object> _unwritten = Set.identity();
  Timer? _lapse;

  /// The orders the group was drawn or read in while there were any.
  final List<List<String>> _past = [];

  bool get isPending => _ids != null;

  /// The group stands as [ids] now, where it stood as [before], by [drag],
  /// which is about to be written.
  void dragged(
    List<String> ids, {
    required List<String> before,
    required Object drag,
  }) {
    _lapse?.cancel();
    _past.add(before);
    _ids = ids;
    _unwritten.add(drag);
  }

  /// [drag] was written. To one that a [drop] has let go of nothing here is
  /// owed any more.
  void written(Object drag) {
    if (!_unwritten.remove(drag) || _unwritten.isNotEmpty) return;
    _lapse = Timer(lateness, () {
      drop();
      onLapse();
    });
  }

  /// The order was not written, another was asked for, or the list is gone.
  void drop() {
    _lapse?.cancel();
    _ids = null;
    _unwritten.clear();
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
    if (_unwritten.isEmpty && !isPast) drop();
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
