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
import '../widgets/app_dialogs.dart';
import '../widgets/app_loading_bar.dart';
import '../widgets/info_chip.dart';

import '../widgets/unified_app_bars.dart';
import '../utils/custom_snackbar.dart';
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

class _CounterManagementPageState extends State<CounterManagementPage>
    with RouteAware {
  @override
  void initState() {
    super.initState();
    _nameNoteToCounters(context.read<CounterBloc>().state);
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

  /// Whether what [state] has for [counter] is the value this page counts. On
  /// the Mac the counters can still be another note's ([_nameNoteToCounters])
  /// while this page's is read, and until then nothing here sets a value over
  /// the number shown.
  bool _isRead(Counter counter, CounterLoaded state) =>
      !MacLayout.active ||
      widget.noteId == null ||
      counter.scope == CounterScope.global ||
      (state.loadedNoteId == widget.noteId &&
          state.counterValues.containsKey(counter.id));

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
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;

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
                isRead: _isRead(counter, state),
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

    bloc.add(
      AddCounter(
        name: result.name,
        startValue: result.startValue,
        step: result.step,
        scope: result.scope,
      ),
    );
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

  /// Whether [currentValue] is the page's own; its controls are off until it is.
  final bool isRead;

  const _CounterCard({
    super.key,
    required this.counter,
    required this.currentValue,
    required this.index,
    this.noteId,
    required this.isRead,
  });

  @override
  State<_CounterCard> createState() => _CounterCardState();
}

class _CounterCardState extends State<_CounterCard> {
  Counter get counter => widget.counter;
  int get index => widget.index;

  String? get _effectiveNoteId => widget.noteId;

  /// Whether the page has a value of this counter to show and change. Without
  /// a note a per-note counter has none: what the service keeps for it under
  /// no note is shown by no note either, so a Reset of it is not offered.
  bool get _hasValue =>
      counter.scope == CounterScope.global || _effectiveNoteId != null;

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
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onSelected: (action) => _handleAction(context, action),
                  itemBuilder: (ctx) => [
                    PopupMenuItem(
                      value: 'pin',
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
                        value: 'manage_notes',
                        child: ListTile(
                          leading: const Icon(Icons.list_alt_rounded),
                          title: Text(l10n.counterManageNoteValues),
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          visualDensity: VisualDensity.compact,
                        ),
                      ),
                    PopupMenuItem(
                      value: 'edit',
                      child: ListTile(
                        leading: const Icon(Icons.edit_rounded),
                        title: Text(l10n.editCounter),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    if (_hasValue)
                      PopupMenuItem(
                        value: 'reset',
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
                      value: 'delete',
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
            if (_hasValue)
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
      onTap: () => _openPerNotePage(context),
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

  /// The page beneath re-reads the values when this one pops (its
  /// `didPopNext`), so nothing waits on the push here.
  Future<void> _openPerNotePage(BuildContext context) =>
      AppNavigator.toCounterPerNote(context, counter: counter);

  Widget _buildStepper(BuildContext context, ColorScheme colorScheme) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        IconButton.outlined(
          icon: const Icon(Icons.remove_rounded),
          onPressed: widget.isRead
              ? () => context.read<CounterBloc>().add(
                  DecrementCounter(
                    counterId: counter.id,
                    noteId: _effectiveNoteId,
                  ),
                )
              : null,
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: widget.isRead ? () => _setValueDialog(context) : null,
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
          onPressed: widget.isRead
              ? () => context.read<CounterBloc>().add(
                  IncrementCounter(
                    counterId: counter.id,
                    noteId: _effectiveNoteId,
                  ),
                )
              : null,
        ),
      ],
    );
  }

  Future<void> _setValueDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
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
    context.read<CounterBloc>().add(
      SetCounterValue(
        counterId: counter.id,
        value: value,
        noteId: _effectiveNoteId,
      ),
    );
  }

  Future<void> _handleAction(BuildContext context, String action) async {
    final bloc = context.read<CounterBloc>();
    final l10n = AppLocalizations.of(context)!;

    switch (action) {
      case 'pin':
        bloc.add(PinCounter(counterId: counter.id));
        break;

      case 'manage_notes':
        await _openPerNotePage(context);
        break;

      case 'edit':
        final result = await AppDialogs.counterForm(context, existing: counter);
        if (result == null || !context.mounted) return;
        bloc.add(
          UpdateCounter(
            counter: counter.copyWith(
              name: result.name,
              startValue: result.startValue,
              step: result.step,
              scope: result.scope,
            ),
            previous: counter,
          ),
        );
        break;

      case 'reset':
        final confirmed = await AppDialogs.confirm(
          context,
          title: l10n.resetCounter,
          content: l10n.resetCounterConfirm,
          icon: Icons.restart_alt_rounded,
        );
        if (!confirmed || !context.mounted) return;
        final done = Completer<bool>();
        bloc.add(
          ResetCounter(
            counterId: counter.id,
            noteId: _effectiveNoteId,
            done: done,
          ),
        );
        await _report(done.future, l10n.counterResetSuccess, l10n);
        break;

      case 'delete':
        final confirmed = await AppDialogs.confirm(
          context,
          title: l10n.deleteCounter,
          content: l10n.deleteCounterConfirm,
          isDestructive: true,
          icon: Icons.delete_rounded,
        );
        if (!confirmed || !context.mounted) return;
        final done = Completer<bool>();
        bloc.add(DeleteCounter(counterId: counter.id, done: done));
        await _report(done.future, l10n.counterDeleteSuccess, l10n);
        break;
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
    final page =
        context
            .findAncestorStateOfType<_CounterManagementPageState>()
            ?.context ??
        context;
    final bool written;
    try {
      written = await outcome;
    } catch (_) {
      if (page.mounted) {
        CustomSnackbar.showError(page, l10n.categoryChangeFailed);
      }
      return;
    }
    if (written && page.mounted) CustomSnackbar.showSuccess(page, success);
  }
}
