part of '../calendar_categories_page.dart';

/// What a category's own actions write: create, edit, share, hide, delete,
/// and the partner's look.
mixin _CategoriesMutations on _CategoriesLoading {
  // ── Mutations ────────────────────────────────────────────────────────

  /// Runs [write] and reconciles with the service afterwards, whether it
  /// succeeded or not.
  ///
  /// Every mutation here is fired from a menu callback and never awaited, so
  /// an escaping error would surface as an unhandled async error rather than
  /// anything the user can act on. Reconciling on failure says half of it —
  /// an optimistic order visibly springs back to what is actually stored —
  /// but only half: the sections render the stored flag, so a failed
  /// `setHidden` springs back to nothing at all, and a failed delete leaves
  /// the row exactly where the user left it. Hence the message — the
  /// category's words unless [failure] words it otherwise. Nothing on the
  /// page says that a write is under way, so a quit of the Mac waits for it.
  Future<bool> _guarded(
    Future<void> Function() write, {
    String Function(AppLocalizations l10n, Object error)? failure,
  }) async {
    try {
      await waitedForByQuit(write());
      return true;
    } catch (e) {
      debugPrint('[CalendarCategoriesPage] Write failed: $e');
      if (mounted) {
        final l10n = AppLocalizations.of(context)!;
        CustomSnackbar.showError(
          context,
          failure?.call(l10n, e) ?? l10n.categoryChangeFailed,
        );
      } else if (failure != null && _l10n != null) {
        // A share act the page asked for and did not live to hear.
        sayShareFailurePastSurface(_messenger, failure(_l10n!, e));
      }
      return false;
    } finally {
      if (mounted) _refresh();
    }
  }

  /// Refreshes whatever the sheet answers, then brings a created row into
  /// view and flashes it (K20): a new category lands at the end of In use,
  /// below the fold of any list long enough to need it.
  ///
  /// The sheet returns `null` when it was dismissed rather than saved — but a
  /// drag-close after a failed alert write pops past its `PopScope` and
  /// answers `null` with the category already written, and the row would then
  /// be listed only after the page was reopened. One `setState` is cheaper
  /// than trusting the answer.
  ///
  /// A category created shared is shared as soon as the editor returns,
  /// before the reveal and whether or not the page is left during it: the
  /// person chose it with the rest of the category.
  Future<void> _create() async {
    final result = await _oneSheet(
      () => CategoryEditorSheet.open(
        context,
        share: _share,
        openSyncSettings: widget.openSyncSettings,
        rereadShare: _rereadShare,
      ),
    );
    final shared = _afterEditor(result);
    if (!mounted) return shared;
    final created = result?.category;
    if (created != null) {
      _revealId = created.id;
      _revealKey = GlobalKey();
    }
    _refresh();
    if (created != null) await _reveal(created.id);
    await shared;
  }

  /// Scrolls the row of [id] into view, then flashes it.
  ///
  /// The list is a lazy sliver, so a row past the built range has no context
  /// to ensure visible: the position first moves to an estimate in proportion
  /// to the row's place in the list, which builds it, and only then is the
  /// row brought to the top of the viewport — `ensureVisible`'s own
  /// alignment, and the end away from the FAB over the bottom right; a row at
  /// the list's end stops short of the top and still clears the FAB through
  /// the `fabClearance` under the list.
  ///
  /// The extent past the built rows is itself an estimate the sliver refines
  /// as it lays them out, so the estimate can land past the true end for a
  /// few frames; the position is pulled back inside before the row is
  /// ensured, which would otherwise start from out of range.
  Future<void> _reveal(String id) async {
    final key = _revealKey;
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || key == null) return;
    final index = _entries.indexWhere(
      (entry) => entry is _RowEntry && entry.category.id == id,
    );
    // A live query the new name does not match: nothing to show.
    if (index < 0) return;
    _keys?.cameTo(id);
    final animate = !MediaQuery.disableAnimationsOf(context);
    final duration = animate ? Durations.medium2 : Duration.zero;
    if (key.currentContext == null && _scrollController.hasClients) {
      final position = _scrollController.position;
      final estimate =
          position.maxScrollExtent * index / math.max(1, _entries.length - 1);
      if (animate) {
        await position.animateTo(
          estimate,
          duration: duration,
          curve: Curves.easeInOut,
        );
      } else {
        position.jumpTo(estimate);
      }
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      if (position.pixels > position.maxScrollExtent) {
        position.jumpTo(position.maxScrollExtent);
      }
    }
    final target = key.currentContext;
    if (target != null && target.mounted) {
      await Scrollable.ensureVisible(
        target,
        duration: duration,
        curve: Curves.easeInOut,
      );
    }
    if (!mounted) return;
    setState(() => _flashes[id] = (_flashes[id] ?? 0) + 1);
  }

  Future<void> _edit(CalendarCategory category) async {
    final result = await _oneSheet(
      () => CategoryEditorSheet.open(
        context,
        initial: category,
        share: _share,
        shareEventCount: _counts[category.id] ?? 0,
        openSyncSettings: widget.openSyncSettings,
        rereadShare: _rereadShare,
      ),
    );
    if (!mounted) return;
    _refresh();
    await _afterEditor(result);
  }

  /// Writes the share the editor's draft asked for, now that the category
  /// is stored — with or without the page — and re-reads the share settings
  /// the editor's way to Sync & sharing may have changed.
  Future<void> _afterEditor(CategoryEditorResult? result) async {
    final share = result?.share;
    if (result != null && share != null) {
      await _setShared(result.category, share);
    }
    if (mounted) await _refreshLooks();
  }

  /// Shares [category] or stops sharing it at once, then offers Undo
  /// (decision ad of the share surfaces): reversible, so never a dialog
  /// (D6). The write never waits on the page; the offer needs it. A
  /// failure says so in the Sharing page's words.
  Future<void> _setShared(CalendarCategory category, bool on) async {
    var change = ShareChange.none;
    final wrote = await _guarded(() async {
      final service = _shareService ?? await widget.shareService();
      change = await service.setCategoryShared(category.id, on);
    }, failure: _shareFailure);
    if (!wrote || change.isEmpty || !mounted) return;
    final l10n = AppLocalizations.of(context)!;
    final generation = ShareService.databaseGeneration;
    CustomSnackbar.showWithAction(
      context,
      message: _shareMessage(l10n, change),
      actionLabel: l10n.undo,
      onAction: () {
        // An Undo belongs to the database it was offered in: built-in
        // category ids are the same in every database, so one tapped after
        // a switch would share in a database that never saw the act.
        if (ShareService.databaseGeneration != generation) return;
        unawaited(
          _guarded(() async {
            final service = _shareService ?? await widget.shareService();
            await service.undo(change);
          }, failure: _shareFailure),
        );
      },
    );
  }

  /// A share write's failure as the Sharing page says it.
  static String _shareFailure(AppLocalizations l10n, Object error) =>
      error is ShareRefused ? l10n.shareNeedsSync : l10n.shareChangeFailed;

  /// "Sharing Work with Maria", "No longer shared: Gym", or, when some of
  /// its events carry a share of their own, how many stay (C10).
  String _shareMessage(AppLocalizations l10n, ShareChange change) {
    String names(List<CalendarCategory> categories) => [
      for (final category in categories)
        CalendarCategories.labelOf(category, l10n),
    ].join(', ');
    if (change.sharedCategories.isNotEmpty) {
      return l10n.shareStarted(
        names(change.sharedCategories),
        ShareCopy.partnerName(l10n, _share.audience?.displayName),
      );
    }
    final what = names(change.unsharedCategories);
    return change.keptOnTheirOwn > 0
        ? l10n.shareStoppedSomeStay(what, change.keptOnTheirOwn)
        : l10n.shareStopped(what);
  }

  Future<void> _setHidden(CalendarCategory category, bool hidden) {
    return _guarded(() => _service!.setHidden(category.id, hidden));
  }

  /// The sheet writes before it pops and answers whether the DAO really
  /// deleted: only `true` is reported. `false` (a pull removed the row
  /// meanwhile) and a dismissal say nothing — the external-change signal
  /// already re-reads the page after any delete that did land.
  Future<void> _delete(CalendarCategory category) async {
    final l10n = AppLocalizations.of(context)!;
    _dropKeyboard();
    final deleted = await _oneSheet(
      () => CategoryDeleteSheet.show(
        context,
        category: category,
        share: _share,
      ),
    );
    if (deleted != true || !mounted) return;
    _refresh();
    // The cascade tombstoned the category's alerts and moved its events onto
    // the chosen category, which the calendar's badges and the Alerts hub
    // draw. Nullable: a host without the app's bloc has nothing to redraw.
    context.read<CalendarBloc?>()?.add(const CategoryAlertsChanged());
    await _refreshCounts();
    if (!mounted) return;
    CustomSnackbar.showSuccess(context, l10n.categoryDeleted);
  }

  /// Opens the sheet of the partner's [category] over a bloc of its own,
  /// built at the tap and closed once the sheet has: what it shows is read
  /// now, never kept from an earlier sheet. The bloc loads without a shared
  /// read — that ask belongs to the Sharing page's open alone — and the tap
  /// waits on that load, local reads only, so the sheet never opens on
  /// nothing. While a bloc is held, from the tap until the sheet has
  /// closed, another tap opens nothing. On the Mac it is one of the page's
  /// sheets ([_oneSheet]) from when it opens: nothing says that it still loads,
  /// so another one may open meanwhile, and this one then does not.
  Future<void> _openPartner(CalendarCategory category) async {
    if (_shareBloc != null || _hasSheet) return;
    final asked = _sheetsAsked;
    final bloc = ShareBloc(
      service: () async => _shareService ?? await widget.shareService(),
    )..add(const ShareLoadRequested());
    _shareBloc = bloc;
    try {
      await bloc.stream.firstWhere(
        (state) => state is ShareLoaded || state is ShareLoadFailed,
      );
      if (!mounted || bloc.state is! ShareLoaded) return;
      if (asked != _sheetsAsked) return;
      _dropKeyboard();
      await _oneSheet(
        () => SharedCategorySheet.show(
          context,
          anchor: _partnerRows[category.id]?.currentContext,
          bloc: bloc,
          categoryId: category.id,
          partner: _partnerLook,
        ),
      );
      // The sheet writes my alerts for the category; its "Alerts on" reads
      // them from the facade.
      if (mounted) setState(() {});
    } on StateError {
      // Closed with the page while it loaded.
    } finally {
      _shareBloc = null;
      unawaited(bloc.close());
    }
  }

  PartnerLook get _partnerLook {
    final audience = _share.audience;
    return PartnerLook(
      look: _look.eventLook,
      partner: audience?.members.firstOrNull,
      name: audience?.displayName,
      markMine: _look.markMine,
      unpaired: audience == null,
    );
  }
}
