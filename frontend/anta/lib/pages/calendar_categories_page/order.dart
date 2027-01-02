part of '../calendar_categories_page.dart';

/// The display order: a drag, Move to top, the steps and Sort A–Z, and how
/// each is persisted.
mixin _CategoriesOrder on _CategoriesMutations {
  // ── Order ────────────────────────────────────────────────────────────

  /// Applies [ordered] optimistically, then persists it.
  ///
  /// [CategoryService.reorder] already serializes its writes onto a chain, so
  /// this must not build a second one — it just hands over its *current* full
  /// local order, which is what makes the last write the whole truth however
  /// the futures land — and what [_ordersUnderWay] keeps true of a step made
  /// while an earlier one is still on its way.
  ///
  /// A category that a pull added meanwhile is not on screen yet. It is
  /// numbered after those that are: left out, it would keep a place that one of
  /// them is given.
  Future<void> _persistOrder(List<CalendarCategory> ordered) {
    setState(() => _categories = ordered);
    return _guarded(() {
      final service = _service!;
      final ids = {
        for (final category in ordered) category.id,
        for (final category in service.categories) category.id,
      };
      _ordersUnderWay++;
      return service.reorder([...ids]).whenComplete(() => _ordersUnderWay--);
    });
  }

  /// Persists a new order of one section, [section], as the full list
  /// `reorder` numbers densely: the section's categories fill the slots its
  /// categories held, in their new order, and every row of the other section
  /// keeps its slot — so an archived category still comes back where it was
  /// when it is restored.
  ///
  /// [section] comes from the entries of the last build, and a pull can
  /// refresh [_categories] between that build and the drop: a section that no
  /// longer fills its slots one for one writes nothing, and the next build
  /// lists what is stored.
  Future<void> _persistSection(bool archived, List<CalendarCategory> section) {
    final slots = [
      for (final category in _categories)
        if (category.isHidden == archived) category.id,
    ];
    final held = {...slots};
    if (section.length != slots.length ||
        section.any((category) => !held.contains(category.id))) {
      return Future.value();
    }
    final next = section.iterator;
    final ordered = [
      for (final category in _categories)
        if (category.isHidden == archived)
          (next..moveNext()).current
        else
          category,
    ];
    return _persistOrder(ordered);
  }

  /// Turns a drop on the flat entry list into a reorder of the dragged row's
  /// own section.
  ///
  /// `onReorderItem` reports [newIndex] against the list with the dragged row
  /// already removed, so the section's bounds are measured there too. A drop
  /// past the other section's rows is refused — the row snaps back, nothing
  /// is written, since moving a category between sections is archiving and
  /// that has its own menu item; a drop on a header beside the row's own
  /// section lands at that section's nearest edge (the browser's rule).
  void _onReorderEntry(int oldIndex, int newIndex) {
    final entries = _entries;
    if (oldIndex < 0 || oldIndex >= entries.length) return;
    final moved = entries[oldIndex];
    if (moved is! _RowEntry) return;
    final archived = moved.category.isHidden;

    final remaining = [...entries]..removeAt(oldIndex);
    bool ownRow(_Entry entry) =>
        entry is _RowEntry && entry.category.isHidden == archived;
    final lower = remaining.indexWhere(ownRow);
    // Alone in its section: a drop anywhere leaves the order as it was, and
    // the write would only tick the clock and republish the catalogue.
    if (lower < 0) return;
    final upper = remaining.lastIndexWhere(ownRow);
    var target = newIndex;
    if (target < lower || target > upper + 1) {
      final between = target < lower
          ? remaining.sublist(target, lower)
          : remaining.sublist(upper + 1, math.min(target, remaining.length));
      if (between.any((entry) => entry is _RowEntry)) return;
      target = target.clamp(lower, upper + 1);
    }
    remaining.insert(target, moved);
    final section = [
      for (final entry in remaining)
        if (ownRow(entry)) (entry as _RowEntry).category,
    ];
    // A drop clamped back into the row's own slot (the first row on its own
    // header, an edge row on the neighbouring one) changes nothing, and the
    // write would only tick the clock and republish the catalogue.
    final current = [
      for (final entry in entries)
        if (ownRow(entry)) (entry as _RowEntry).category.id,
    ];
    if (listEquals(current, [for (final c in section) c.id])) return;
    _persistSection(archived, section);
  }

  /// One tap for the case a long drag exists to serve: promoting a category
  /// you have started using a lot. Dragging row forty to the top is miserable
  /// at any auto-scroll velocity. The top of the row's own section, as a
  /// drag would.
  Future<void> _moveToTop(CalendarCategory category) {
    final archived = category.isHidden;
    return _persistSection(archived, [
      category,
      for (final c in _categories)
        if (c.isHidden == archived && c.id != category.id) c,
    ]);
  }

  /// One slot up ([delta] -1) or down (+1) inside the row's own section: the
  /// screen reader's way to do what the handle does, written as a drop is.
  Future<void> _moveBy(CalendarCategory category, int delta) {
    final section = [
      for (final c in _categories)
        if (c.isHidden == category.isHidden) c,
    ];
    final from = section.indexWhere((c) => c.id == category.id);
    final to = from + delta;
    if (from < 0 || to < 0 || to >= section.length) return Future.value();
    section.insert(to, section.removeAt(from));
    return _persistSection(category.isHidden, section);
  }

  /// The escape hatch for anyone who reaches forty categories before caring
  /// about a manual order. Sorted on the same fold the search uses, so the
  /// result reads alphabetically in the user's own locale.
  Future<void> _sortAlphabetically() {
    final l10n = AppLocalizations.of(context)!;
    final folded = {
      for (final c in _categories)
        c.id: normalizeForSearch(CalendarCategories.labelOf(c, l10n)),
    };
    final ordered = List<CalendarCategory>.from(_categories)
      ..sort((a, b) {
        final byLabel = folded[a.id]!.compareTo(folded[b.id]!);
        return byLabel != 0 ? byLabel : a.id.compareTo(b.id);
      });
    return _persistOrder(ordered);
  }
}
