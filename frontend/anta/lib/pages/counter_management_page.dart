import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/counter/counter_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/counter.dart';
import '../widgets/app_command_scope.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/app_loading_bar.dart';
import '../widgets/automation_id.dart';
import '../widgets/column_empty_state.dart';
import '../widgets/counter_rows.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/info_chip.dart';

import '../widgets/unified_app_bars.dart';
import '../utils/custom_snackbar.dart';
import '../utils/waited_write.dart';
import '../services/app_navigator.dart';
import '../services/page_seat.dart';

class CounterManagementPage extends StatefulWidget {
  /// The note the page was opened from, whose values its per-note counters
  /// show and count; null for none, as from the drawer and the sidebar.
  final String? noteId;

  const CounterManagementPage({super.key, this.noteId});

  @override
  State<CounterManagementPage> createState() => _CounterManagementPageState();
}

/// What the menu of a counter does, and the keys of the Mac with it.
enum _CounterAction { pin, manageNotes, edit, reset, moveUp, moveDown, delete }

class _CounterManagementPageState extends State<CounterManagementPage>
    with RouteAware {
  /// Held for what is stored as the page leaves the tree, when no context can
  /// be asked for it.
  late final CounterBloc _counters = context.read<CounterBloc>();

  /// The Mac's rows; null on the phone, which draws cards.
  CounterRowsController? _rows;

  /// On the Mac, tells the page that the app is in front again.
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    if (MacLayout.active) {
      _rows = CounterRowsController(
        onOpen: _openByKey,
        onMenu: (id, at) => _openMenu(id, at: at),
        onDelete: (id) => _actOn(id, _CounterAction.delete),
        onCount: _step,
        canStore: () => _counters.state is CounterLoaded,
        scopeOf: (id) => _counterOf(id)?.scope,
        onLost: _sayFailed,
      );
      _lifecycle = AppLifecycleListener(onResume: _askUnreadAgain);
    }
    _nameNoteToCounters(_counters.state);
  }

  /// On the Mac, points the app's one counter bloc at the note this page was
  /// opened from, or at none, while the page is shown and [state] is another's.
  ///
  /// On the phone the editor beneath has done so. Here that one names its note
  /// only while it is shown itself, which after a relaunch under this page it
  /// has never been; and another note, opened from over this page, leaves the
  /// counters with none as it goes.
  void _nameNoteToCounters(CounterState state) {
    if (!MacLayout.active ||
        state is! CounterLoaded ||
        state.loadedNoteId == widget.noteId ||
        !(PageSeat.of(context)?.isShown ?? true)) {
      return;
    }
    context.read<CounterBloc>().add(SetNoteContext(noteId: widget.noteId));
  }

  /// Reads the values of this page's note once more where they could not be
  /// read: the bloc is at that note already, so nothing else asks.
  void _askUnreadAgain() {
    final state = _counters.state;
    if (state is! CounterLoaded ||
        state.loadedNoteId != widget.noteId ||
        !(PageSeat.of(context)?.isShown ?? true)) {
      return;
    }
    final isUnread = state.counters.any(
      (counter) => _hasValue(counter) && _valueRead(counter, state) == null,
    );
    if (isUnread) _counters.add(RefreshCounters(noteId: widget.noteId));
  }

  /// Whether the page has a value of [counter] to show and change. Without a
  /// note a per-note counter has none: what the service keeps for it under no
  /// note is shown by no note either, so a Reset of it is not offered.
  bool _hasValue(Counter counter) =>
      counter.scope == CounterScope.global || widget.noteId != null;

  /// What [state] has for [counter], which [_hasValue] here; null while that is
  /// not the value this page counts. On the Mac the counters can still be
  /// another note's ([_nameNoteToCounters]) while this page's is read, and until
  /// then nothing here sets a value over the number shown.
  int? _valueRead(Counter counter, CounterLoaded state) =>
      switch (counter.scope) {
        CounterScope.global =>
          state.counterValues[counter.id] ?? counter.startValue,
        CounterScope.perNote =>
          state.loadedNoteId == widget.noteId
              ? state.counterValues[counter.id]
              : null,
      };

  /// The counter [id] as it is now, null where it is gone.
  Counter? _counterOf(String id) => switch (_counters.state) {
    CounterLoaded(:final counters) =>
      counters.where((counter) => counter.id == id).firstOrNull,
    _ => null,
  };

  /// Whether [counter] has another scope now than as it was asked about: a pull
  /// can land under an open question, and the answer was about a value this page
  /// does not have any more, or about one note's where it is everyone's now.
  bool _isRescoped(Counter counter) {
    final now = _counterOf(counter.id);
    return now != null && now.scope != counter.scope;
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute) {
      AppNavigator.listen(this, context);
    }
  }

  /// A per-note counter page writes through the service, which does not
  /// announce single value changes, and a restored chain pops that page with
  /// no one awaiting the push — so the values are re-read whenever a page
  /// above this one goes away, however it was opened.
  @override
  void didPopNext() {
    context.read<CounterBloc>().add(RefreshCounters(noteId: widget.noteId));
  }

  @override
  void dispose() {
    AppNavigator.unlisten(this);
    _lifecycle?.dispose();
    _rows?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    if (_rows case final rows?) return _buildMac(context, l10n, rows);

    return LoadingScaffold(
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      appBar: SettingsAppBar(
        title: l10n.counterSettings,
        identifier: SemanticsIds.settingsBarCounters,
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _showAddCounterDialog(context),
        child: const Icon(Icons.add),
      ),
      body: BlocConsumer<CounterBloc, CounterState>(
        listener: (_, state) => _nameNoteToCounters(state),
        builder: (context, state) {
          if (state is CounterError) {
            return _buildErrorState(context, l10n);
          }
          if (state is! CounterLoaded) {
            return const Center(child: CircularProgressIndicator());
          }

          final counters = state.counters;
          final values = state.counterValues;

          if (counters.isEmpty) {
            return _buildEmptyState(context, l10n);
          }

          return ReorderableListView.builder(
            buildDefaultDragHandles: false,
            padding: const EdgeInsets.only(
              left: 16,
              right: 16,
              top: 16,
              bottom: 96, // room for FAB
            ),
            itemCount: counters.length,
            onReorderItem: (oldIndex, newIndex) {
              context.read<CounterBloc>().add(
                ReorderCounters(oldIndex: oldIndex, newIndex: newIndex),
              );
            },
            itemBuilder: (context, index) {
              final counter = counters[index];
              final currentValue = values[counter.id] ?? counter.startValue;
              return _CounterCard(
                key: ValueKey(counter.id),
                counter: counter,
                currentValue: currentValue,
                index: index,
                noteId: widget.noteId,
                hasValue: _hasValue(counter),
                isRescoped: _isRescoped,
                onAction: _act,
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context, AppLocalizations l10n) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.pin_rounded,
            size: 64,
            color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.counterEmptyState,
            style: TextStyle(fontSize: 16, color: colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(BuildContext context, AppLocalizations l10n) {
    final colorScheme = Theme.of(context).colorScheme;
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            Icons.error_outline_rounded,
            size: 64,
            color: colorScheme.error.withValues(alpha: 0.6),
          ),
          const SizedBox(height: 16),
          Text(
            l10n.counterLoadError,
            style: TextStyle(fontSize: 16, color: colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => context.read<CounterBloc>().add(
              LoadCounters(noteId: widget.noteId),
            ),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l10n.counterRetry),
          ),
        ],
      ),
    );
  }

  Future<void> _showAddCounterDialog(BuildContext context) async {
    final bloc = context.read<CounterBloc>();
    final result = await AppDialogs.counterForm(context);
    if (result == null || !context.mounted) return;

    final done = Completer<bool>();
    bloc.add(
      AddCounter(
        name: result.name,
        startValue: result.startValue,
        step: result.step,
        scope: result.scope,
        done: done,
      ),
    );
    final stored = waitedForByQuit(done.future);
    _rows == null
        ? stored.ignore()
        : unawaited(_bringInAdded(result.name, stored));
  }

  /// On the Mac, has the counter [name] that was just sent to the store in view
  /// with the keys once it is [stored]. The one of that name that was not there
  /// before, for a pull can bring others meanwhile.
  Future<void> _bringInAdded(String name, Future<bool> stored) async {
    List<Counter> counters() => switch (_counters.state) {
      CounterLoaded(:final counters) => counters,
      _ => const [],
    };
    final known = {for (final counter in counters()) counter.id};
    try {
      await stored;
    } catch (_) {
      // The bloc has logged it.
      return;
    }
    if (!mounted || !(PageSeat.of(context)?.isShown ?? true)) return;
    final added = counters()
        .where((counter) => counter.name == name && !known.contains(counter.id))
        .lastOrNull;
    if (added != null) _rows!.bringIn(added.id);
  }

  /// Does [action] to [counter], with the phone's questions and messages.
  /// [isThere] says whether what it was asked of is there still, once a
  /// question is answered.
  Future<void> _act(
    _CounterAction action,
    Counter counter, {
    required ValueGetter<bool> isThere,
  }) async {
    final l10n = AppLocalizations.of(context)!;

    switch (action) {
      case _CounterAction.pin:
        _counters.add(PinCounter(counterId: counter.id));

      // The page re-reads the values when that one pops (`didPopNext`), so
      // nothing waits on the push here.
      case _CounterAction.manageNotes:
        await AppNavigator.toCounterPerNote(context, counter: counter);

      case _CounterAction.edit:
        final result = await AppDialogs.counterForm(context, existing: counter);
        if (result == null || !isThere()) return;
        final done = Completer<bool>();
        _counters.add(
          UpdateCounter(
            counter: counter.copyWith(
              name: result.name,
              startValue: result.startValue,
              step: result.step,
              scope: result.scope,
            ),
            previous: counter,
            done: done,
          ),
        );
        waitedForByQuit(done.future).ignore();

      case _CounterAction.reset:
        final confirmed = await AppDialogs.confirm(
          context,
          title: l10n.resetCounter,
          content: l10n.resetCounterConfirm,
          icon: Icons.restart_alt_rounded,
        );
        if (!confirmed || !isThere()) return;
        if (_isRescoped(counter)) {
          if (mounted) {
            CustomSnackbar.showError(context, l10n.categoryChangeFailed);
          }
          return;
        }
        final done = Completer<bool>();
        _counters.add(
          ResetCounter(
            counterId: counter.id,
            noteId: widget.noteId,
            done: done,
          ),
        );
        await _report(
          waitedForByQuit(done.future),
          l10n.counterResetSuccess,
          l10n,
        );

      case _CounterAction.moveUp:
        _move(counter.id, by: -1);

      case _CounterAction.moveDown:
        _move(counter.id, by: 1);

      case _CounterAction.delete:
        final confirmed = await AppDialogs.confirm(
          context,
          title: l10n.deleteCounter,
          content: l10n.deleteCounterConfirm,
          isDestructive: true,
          icon: Icons.delete_rounded,
        );
        if (!confirmed || !isThere()) return;
        final done = Completer<bool>();
        _counters.add(DeleteCounter(counterId: counter.id, done: done));
        await _report(
          waitedForByQuit(done.future),
          l10n.counterDeleteSuccess,
          l10n,
        );
    }
  }

  /// Says how a write went once the bloc has answered, never before, and
  /// nothing when the bloc attempted nothing. On the page's context, not the
  /// card's: a deleted counter's card may be gone by the time the answer
  /// comes.
  Future<void> _report(
    Future<bool> outcome,
    String success,
    AppLocalizations l10n,
  ) async {
    final bool written;
    try {
      written = await outcome;
    } catch (_) {
      if (mounted) CustomSnackbar.showError(context, l10n.categoryChangeFailed);
      return;
    }
    if (written && mounted) CustomSnackbar.showSuccess(context, success);
  }

  // ---------------------------------------------------------------------------
  // The Mac's rows
  // ---------------------------------------------------------------------------

  Widget _buildMac(
    BuildContext context,
    AppLocalizations l10n,
    CounterRowsController rows,
  ) => BlocConsumer<CounterBloc, CounterState>(
    listener: (_, state) {
      _nameNoteToCounters(state);
      if (state is CounterLoaded) rows.keepTyped();
    },
    builder: (context, state) => AppCommandScope(
      commands: rows.answers(onRename: (id) => _actOn(id, _CounterAction.edit)),
      child: LoadingScaffold(
        backgroundColor: Theme.of(context).colorScheme.rowGroup,
        appBar: SettingsAppBar(
          title: l10n.counterSettings,
          subtitle: state is CounterLoaded
              ? l10n.countersCount(state.counters.length)
              : '',
          identifier: SemanticsIds.settingsBarCounters,
          backgroundColor: Theme.of(context).colorScheme.rowGroup,
          actions: [
            AutomationId(
              identifier: SemanticsIds.counterAdd,
              child: IconButton(
                icon: const Icon(Icons.add_rounded),
                tooltip: l10n.addCounter,
                onPressed: () => _showAddCounterDialog(context),
              ),
            ),
          ],
        ),
        body: switch (state) {
          CounterError() => ColumnEmptyState(
            icon: Icons.error_outline_rounded,
            text: l10n.counterLoadError,
            action: TextButton(
              onPressed: () =>
                  _counters.add(LoadCounters(noteId: widget.noteId)),
              child: Text(l10n.counterRetry),
            ),
          ),
          CounterLoaded(:final counters) when counters.isEmpty =>
            ColumnEmptyState(
              icon: Icons.pin_rounded,
              text: l10n.counterEmptyStateMac,
            ),
          CounterLoaded() => CounterRows(
            controller: rows,
            rows: [
              for (final counter in state.counters)
                _rowOf(counter, state, l10n),
            ],
            onReorder: (from, to) =>
                _counters.add(ReorderCounters(oldIndex: from, newIndex: to)),
            onMenu: _openMenu,
          ),
          _ => const Center(child: CircularProgressIndicator()),
        },
      ),
    ),
  );

  CounterRowData _rowOf(
    Counter counter,
    CounterLoaded state,
    AppLocalizations l10n,
  ) {
    final isGlobal = counter.scope == CounterScope.global;
    final scope = isGlobal
        ? l10n.counterScopeGlobalDesc
        : l10n.counterScopePerNoteDesc;
    return CounterRowData(
      id: counter.id,
      icon: isGlobal ? Icons.public_rounded : Icons.note_alt_rounded,
      title: counter.name,
      secondLine: '$scope · ${l10n.counterStepLabel(counter.step)}',
      isPinned: counter.isPinned,
      value: _hasValue(counter)
          ? CounterRowValue(
              value: _valueRead(counter, state),
              step: counter.step,
              onStep: (by) => _step(counter.id, by),
              onSet: (value) => _setValue(counter, value),
            )
          : null,
      onOpen: isGlobal
          ? null
          : () => _actOn(counter.id, _CounterAction.manageNotes),
    );
  }

  void _actOn(String id, _CounterAction action) {
    if (_counterOf(id) case final counter?) {
      unawaited(
        _act(action, counter, isThere: () => mounted && _counterOf(id) != null),
      );
    }
  }

  void _openByKey(String id) {
    final counter = _counterOf(id);
    if (counter == null) return;
    _hasValue(counter)
        ? _rows!.edit(id)
        : _actOn(id, _CounterAction.manageNotes);
  }

  /// Counts the counter [id] a step up or down, once its value is read.
  void _step(String id, int by) {
    final state = _counters.state;
    final counter = _counterOf(id);
    if (state is! CounterLoaded ||
        counter == null ||
        !_hasValue(counter) ||
        _valueRead(counter, state) == null) {
      return;
    }
    _counters.add(
      by > 0
          ? IncrementCounter(counterId: id, noteId: widget.noteId)
          : DecrementCounter(counterId: id, noteId: widget.noteId),
    );
  }

  /// Stores a [value] typed for [counter] as it was then, under this page's
  /// note, and says it where it could not be stored, for a typed number is then
  /// gone from the screen.
  Future<void> _setValue(Counter counter, int value) async {
    final done = Completer<bool>();
    if (_counters.state is CounterLoaded &&
        _counterOf(counter.id)?.scope != counter.scope) {
      done.complete(false);
    } else {
      _counters.add(
        SetCounterValue(
          counterId: counter.id,
          value: value,
          noteId: widget.noteId,
          done: done,
        ),
      );
    }
    var isSet = false;
    try {
      isSet = await waitedForByQuit(done.future);
    } catch (_) {
      // The bloc has logged it.
    }
    if (!isSet && mounted) _sayFailed();
  }

  void _sayFailed() => CustomSnackbar.showError(
    context,
    AppLocalizations.of(context)!.categoryChangeFailed,
  );

  /// The place the counter [id] has one step [by] of it, null where that is no
  /// place of its own: the pinned ones stay above the others.
  ({int from, int to})? _placeBy(String id, {required int by}) {
    final state = _counters.state;
    if (state is! CounterLoaded) return null;
    return stepInGroup(
      [for (final counter in state.counters) (counter.id, counter.isPinned)],
      id,
      by: by,
    );
  }

  void _move(String id, {required int by}) {
    if (_placeBy(id, by: by) case (:final from, :final to)?) {
      _rows!.follow(id);
      _counters.add(ReorderCounters(oldIndex: from, newIndex: to));
    }
  }

  Future<void> _openMenu(String id, {BuildContext? anchor, Offset? at}) async {
    final counter = _counterOf(id);
    if (counter == null) return;
    final l10n = AppLocalizations.of(context)!;
    final action = await showCounterRowMenu<_CounterAction>(
      context,
      controller: _rows!,
      id: id,
      anchor: anchor,
      at: at,
      items: [
        FormMenuItem(
          value: _CounterAction.pin,
          icon: counter.isPinned
              ? Icons.push_pin_outlined
              : Icons.push_pin_rounded,
          label: counter.isPinned ? l10n.unpinCounter : l10n.pinCounter,
        ),
        if (counter.scope == CounterScope.perNote)
          FormMenuItem(
            value: _CounterAction.manageNotes,
            icon: Icons.list_alt_rounded,
            label: l10n.counterManageNoteValues,
          ),
        FormMenuItem(
          value: _CounterAction.edit,
          icon: Icons.edit_rounded,
          label: l10n.editCounter,
        ),
        if (_hasValue(counter))
          FormMenuItem(
            value: _CounterAction.reset,
            icon: Icons.restart_alt_rounded,
            label: l10n.resetCounter,
          ),
        FormMenuItem(
          value: _CounterAction.moveUp,
          icon: Icons.arrow_upward_rounded,
          label: l10n.vocabularyMoveUp,
          enabled: _placeBy(id, by: -1) != null,
        ),
        FormMenuItem(
          value: _CounterAction.moveDown,
          icon: Icons.arrow_downward_rounded,
          label: l10n.vocabularyMoveDown,
          enabled: _placeBy(id, by: 1) != null,
        ),
        FormMenuItem(
          value: _CounterAction.delete,
          icon: Icons.delete_rounded,
          label: l10n.deleteCounter,
          color: Theme.of(context).colorScheme.error,
          dividerBefore: true,
        ),
      ],
    );
    if (action != null) _actOn(id, action);
  }
}

// ---------------------------------------------------------------------------
// Counter card widget
// ---------------------------------------------------------------------------

class _CounterCard extends StatefulWidget {
  final Counter counter;
  final int currentValue;
  final int index;
  final String? noteId;

  /// [_CounterManagementPageState._hasValue] of the counter.
  final bool hasValue;

  /// [_CounterManagementPageState._isRescoped].
  final bool Function(Counter counter) isRescoped;

  final Future<void> Function(
    _CounterAction action,
    Counter counter, {
    required ValueGetter<bool> isThere,
  })
  onAction;

  const _CounterCard({
    super.key,
    required this.counter,
    required this.currentValue,
    required this.index,
    this.noteId,
    required this.hasValue,
    required this.isRescoped,
    required this.onAction,
  });

  @override
  State<_CounterCard> createState() => _CounterCardState();
}

class _CounterCardState extends State<_CounterCard> {
  Counter get counter => widget.counter;
  int get index => widget.index;

  String? get _effectiveNoteId => widget.noteId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final isGlobal = counter.scope == CounterScope.global;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: counter.isPinned
              ? colorScheme.primary.withValues(alpha: 0.5)
              : colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header row: name + actions
            Row(
              children: [
                // Drag handle for reordering
                ReorderableDragStartListener(
                  index: index,
                  child: Icon(
                    Icons.drag_handle_rounded,
                    color: colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(width: 8),
                // Scope icon
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: isGlobal
                        ? colorScheme.primaryContainer
                        : colorScheme.tertiaryContainer,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    isGlobal ? Icons.public_rounded : Icons.note_alt_rounded,
                    size: 20,
                    color: isGlobal
                        ? colorScheme.onPrimaryContainer
                        : colorScheme.onTertiaryContainer,
                  ),
                ),
                const SizedBox(width: 12),
                // Name + scope label
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (counter.isPinned)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Icon(
                                Icons.push_pin_rounded,
                                size: 14,
                                color: colorScheme.primary,
                              ),
                            ),
                          Expanded(
                            child: Text(
                              counter.name,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        isGlobal
                            ? l10n.counterScopeGlobalDesc
                            : l10n.counterScopePerNoteDesc,
                        style: TextStyle(
                          fontSize: 12,
                          color: colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                // Popup menu
                PopupMenuButton<_CounterAction>(
                  icon: Icon(
                    Icons.more_vert,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onSelected: _act,
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: _CounterAction.pin,
                      child: ListTile(
                        leading: Icon(
                          counter.isPinned
                              ? Icons.push_pin_outlined
                              : Icons.push_pin_rounded,
                        ),
                        title: Text(
                          counter.isPinned
                              ? l10n.unpinCounter
                              : l10n.pinCounter,
                        ),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    if (!isGlobal)
                      PopupMenuItem(
                        value: _CounterAction.manageNotes,
                        child: ListTile(
                          leading: const Icon(Icons.list_alt_rounded),
                          title: Text(l10n.counterManageNoteValues),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    PopupMenuItem(
                      value: _CounterAction.edit,
                      child: ListTile(
                        leading: const Icon(Icons.edit_rounded),
                        title: Text(l10n.editCounter),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    if (widget.hasValue)
                      PopupMenuItem(
                        value: _CounterAction.reset,
                        child: ListTile(
                          leading: const Icon(Icons.restart_alt_rounded),
                          title: Text(l10n.resetCounter),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    const PopupMenuDivider(),
                    PopupMenuItem(
                      value: _CounterAction.delete,
                      child: ListTile(
                        leading: Icon(
                          Icons.delete_rounded,
                          color: colorScheme.error,
                        ),
                        title: Text(
                          l10n.deleteCounter,
                          style: TextStyle(color: colorScheme.error),
                        ),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (widget.hasValue)
              _buildStepper(context, colorScheme)
            else
              _buildNotePickerPrompt(context, l10n, colorScheme),
            const SizedBox(height: 8),
            // Info chips row
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                InfoChip(
                  label: l10n.counterStepLabel(counter.step),
                  color: colorScheme.secondaryContainer,
                  textColor: colorScheme.onSecondaryContainer,
                ),
                InfoChip(
                  label: '${l10n.startValue}: ${counter.startValue}',
                  color: colorScheme.surfaceContainerHighest,
                  textColor: colorScheme.onSurfaceVariant,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotePickerPrompt(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
  ) {
    return InkWell(
      onTap: () => _act(_CounterAction.manageNotes),
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.tertiaryContainer.withValues(alpha: 0.3),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: colorScheme.outlineVariant.withValues(alpha: 0.5),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.touch_app_rounded,
              size: 18,
              color: colorScheme.tertiary,
            ),
            const SizedBox(width: 8),
            Text(
              l10n.counterSelectNoteToView,
              style: TextStyle(
                fontSize: 13,
                color: colorScheme.tertiary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStepper(BuildContext context, ColorScheme colorScheme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton.outlined(
          icon: const Icon(Icons.remove_rounded),
          onPressed: () => context.read<CounterBloc>().add(
            DecrementCounter(counterId: counter.id, noteId: _effectiveNoteId),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => _setValueDialog(context),
          child: Tooltip(
            message: AppLocalizations.of(context)!.counterSetValue,
            child: Container(
              constraints: const BoxConstraints(minWidth: 80),
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              decoration: BoxDecoration(
                color: colorScheme.primaryContainer,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '${widget.currentValue}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onPrimaryContainer,
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        IconButton.outlined(
          icon: const Icon(Icons.add_rounded),
          onPressed: () => context.read<CounterBloc>().add(
            IncrementCounter(counterId: counter.id, noteId: _effectiveNoteId),
          ),
        ),
      ],
    );
  }

  Future<void> _setValueDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final asked = counter;
    final raw = await AppDialogs.textInput(
      context,
      title: l10n.counterSetValue,
      initialValue: '${widget.currentValue}',
      keyboardType: const TextInputType.numberWithOptions(signed: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*'))],
    );
    if (raw == null || !context.mounted) return;
    final value = int.tryParse(raw.trim());
    if (value == null) return;
    if (widget.isRescoped(asked)) {
      CustomSnackbar.showError(context, l10n.categoryChangeFailed);
      return;
    }
    context.read<CounterBloc>().add(
      SetCounterValue(
        counterId: counter.id,
        value: value,
        noteId: _effectiveNoteId,
      ),
    );
  }

  void _act(_CounterAction action) =>
      unawaited(widget.onAction(action, counter, isThere: () => mounted));
}
