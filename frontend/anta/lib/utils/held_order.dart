/// The order a list draws its rows in while they are not to move under the
/// person, whatever order they are read in meanwhile (N3 of
/// `docs/macos-notes.md`): every save of an open note reads its list again,
/// and most sorts would then take the note's row away.
///
/// Held, a row keeps its place and shows what was last read of it. One that
/// was not read again goes, and a new one comes in where the read has it among
/// the rows that are there; past them all, at the end, for a next page.
class HeldOrder<T> {
  HeldOrder(this._idOf);

  final String Function(T row) _idOf;

  List<T> _drawn = const [];

  /// What the rows drawn last were read by, told from another by identity.
  Object? _read;

  /// Whether the rows on hand are to be drawn as they were read.
  bool _isReleased = false;

  /// Whether the next read is to be, too.
  _Awaits _awaits = _Awaits.nothing;

  /// The row whose own write may still be on its way.
  String? _written;

  /// Draws the rows once as they were read: those on hand, and those of the
  /// next read, which is under way.
  ///
  /// That one may never be heard of, for it can bring what is there already.
  /// So the next write calls it off ([heard]), but for one of [written]: the
  /// note that has just left, whose last save may come after it. With
  /// [isAnswered] the read is sure to be heard of, and nothing calls it off.
  void release({String? written, bool isAnswered = false}) {
    _isReleased = true;
    _written = written;
    if (isAnswered) {
      _awaits = _Awaits.surely;
    } else if (_awaits == _Awaits.nothing) {
      _awaits = _Awaits.untilWrite;
    }
  }

  /// A write of the row [id] was announced, and is about to be read.
  void heard(String id) {
    if (_awaits == _Awaits.untilWrite && id != _written) {
      _awaits = _Awaits.nothing;
    }
  }

  /// The rows to draw of [rows], which [read] brought: in place while
  /// [isHeld], else as they are.
  ///
  /// [beyond] is asked of a row that was drawn and is not in [rows], and
  /// answers what to draw in its place; null lets it go.
  List<T> arrange(
    List<T> rows, {
    required Object? read,
    required bool isHeld,
    T? Function(T row)? beyond,
  }) {
    final asRead = !isHeld || _isReleased || _awaits != _Awaits.nothing;
    _isReleased = false;
    if (!identical(read, _read)) _awaits = _Awaits.nothing;
    _read = read;
    return _drawn = asRead || _drawn.isEmpty ? rows : _inPlace(rows, beyond);
  }

  List<T> _inPlace(List<T> rows, T? Function(T row)? beyond) {
    final ranks = <String, int>{};
    for (final (rank, row) in rows.indexed) {
      ranks.putIfAbsent(_idOf(row), () => rank);
    }
    // Each row once. A next page repeats one where another came in above it,
    // and a held order would carry the copy along for good.
    final known = <String>{};
    final placed = [
      for (final row in _drawn)
        if (ranks[_idOf(row)] case final rank? when known.add(_idOf(row)))
          rows[rank],
    ];
    for (final (rank, row) in rows.indexed) {
      if (known.add(_idOf(row))) {
        placed.insert(_placeOf(rank, among: placed, ranks: ranks), row);
      }
    }
    if (beyond == null) return placed;
    for (final (index, row) in _drawn.indexed) {
      if (!known.add(_idOf(row))) continue;
      if (beyond(row) case final kept?) {
        placed.insert(_placeAfter(_drawn.take(index), among: placed), kept);
      }
    }
    return placed;
  }

  /// Where the fewest rows of [among] stand on another side of a row read
  /// [rank]th than they were read on: not simply after the one read before it,
  /// which can be the very one that is held elsewhere. That one decides
  /// between places as good as each other.
  int _placeOf(
    int rank, {
    required List<T> among,
    required Map<String, int> ranks,
  }) {
    bool isBefore(T other) => ranks[_idOf(other)]! < rank;
    var wrong = among.where(isBefore).length;
    var fewest = wrong;
    var place = 0;
    for (final (index, other) in among.indexed) {
      wrong += isBefore(other) ? -1 : 1;
      final isReadBefore = ranks[_idOf(other)] == rank - 1;
      if (wrong < fewest || (wrong == fewest && isReadBefore)) {
        fewest = wrong;
        place = index + 1;
      }
    }
    return place;
  }

  /// Behind the nearest of the rows [before] that is still there.
  int _placeAfter(Iterable<T> before, {required List<T> among}) {
    for (final row in before.toList().reversed) {
      final index = among.indexWhere((other) => _idOf(other) == _idOf(row));
      if (index >= 0) return index + 1;
    }
    return 0;
  }
}

enum _Awaits { nothing, untilWrite, surely }
