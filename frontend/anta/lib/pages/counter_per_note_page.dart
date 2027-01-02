import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:get_it/get_it.dart';

import '../bloc/counter_per_note/counter_per_note_bloc.dart';
import '../bloc/counter_per_note/counter_per_note_event.dart';
import '../bloc/counter_per_note/counter_per_note_state.dart';
import '../constants/app_colors.dart';
import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/counter.dart';
import '../repositories/note_repository.dart';
import '../services/counter_service.dart';
import '../widgets/app_command_scope.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/app_loading_bar.dart';
import '../widgets/automation_id.dart';
import '../widgets/column_empty_state.dart';
import '../widgets/counter_rows.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/info_chip.dart';
import '../widgets/note_picker_dialog.dart';
import '../widgets/unified_app_bars.dart';
import '../utils/custom_snackbar.dart';
import '../utils/waited_write.dart';

class CounterPerNotePage extends StatelessWidget {
  final Counter counter;

  const CounterPerNotePage({super.key, required this.counter});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      // The live singleton before GetIt's: GetIt holds the instance built at
      // launch, which a database switch leaves on the closed database. Handed
      // the singleton, the bloc follows each one that replaces it. Both doors
      // in — `AppNavigator.toCounterPerNote` and the launch replay — open the
      // service before building the page; GetIt's is a suite's.
      create: (_) => CounterPerNoteBloc(
        counterService:
            CounterService.instanceOrNull ?? GetIt.I<CounterService>(),
        noteRepository: GetIt.I<NoteRepository>(),
      )..add(CounterPerNoteOpened(counterId: counter.id)),
      child: MacLayout.active
          ? _CounterPerNoteRows(counter: counter)
          : _CounterPerNoteView(counter: counter),
    );
  }
}

/// What the page says where its values could not be read.
String _failureText(AppLocalizations l10n, CounterPerNoteFailure failure) =>
    switch (failure) {
      CounterPerNoteFailure.counterNotFound => l10n.counterNotFound,
      CounterPerNoteFailure.loadFailed => l10n.counterLoadError,
    };

class _CounterPerNoteView extends StatelessWidget {
  final Counter counter;

  const _CounterPerNoteView({required this.counter});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;

    return LoadingScaffold(
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      appBar: SettingsAppBar(title: l10n.counterPerNoteValues),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _addNote(context),
        child: const Icon(Icons.add_rounded),
      ),
      body: BlocBuilder<CounterPerNoteBloc, CounterPerNoteState>(
        builder: (context, state) {
          return switch (state) {
            CounterPerNoteInitial() || CounterPerNoteLoading() => const Center(
              child: CircularProgressIndicator(),
            ),
            CounterPerNoteError(:final failure) => _buildErrorState(
              context,
              l10n,
              colorScheme,
              _failureText(l10n, failure),
            ),
            CounterPerNoteLoaded() => _buildLoaded(context, state),
          };
        },
      ),
    );
  }

  Widget _buildErrorState(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
    String message,
  ) {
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
            message,
            style: TextStyle(fontSize: 16, color: colorScheme.onSurfaceVariant),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: () => context.read<CounterPerNoteBloc>().add(
              CounterPerNoteOpened(counterId: counter.id),
            ),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l10n.counterRetry),
          ),
        ],
      ),
    );
  }

  Widget _buildLoaded(BuildContext context, CounterPerNoteLoaded state) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final entries = state.entries;

    if (entries.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.note_outlined,
              size: 64,
              color: colorScheme.onSurfaceVariant.withValues(alpha: 0.4),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.counterPerNoteEmpty,
              style: TextStyle(
                fontSize: 16,
                color: colorScheme.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }

    return Column(
      children: [
        if (entries.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: () => _resetAll(context),
                icon: Icon(
                  Icons.restart_alt_rounded,
                  size: 18,
                  color: colorScheme.error,
                ),
                label: Text(
                  l10n.counterResetAllNotes,
                  style: TextStyle(color: colorScheme.error),
                ),
              ),
            ),
          ),
        Expanded(
          child: ReorderableListView.builder(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
            proxyDecorator: (child, index, animation) {
              return Material(
                elevation: 2,
                borderRadius: BorderRadius.circular(12),
                child: child,
              );
            },
            onReorderItem: (oldIndex, newIndex) {
              context.read<CounterPerNoteBloc>().add(
                CounterPerNoteReorder(oldIndex: oldIndex, newIndex: newIndex),
              );
            },
            itemCount: entries.length,
            itemBuilder: (_, index) {
              final entry = entries[index];
              return _NoteValueCard(
                key: ValueKey(entry.note.id),
                entry: entry,
                counter: state.counter,
                page: context,
              );
            },
          ),
        ),
      ],
    );
  }
}

Future<void> _addNote(BuildContext context) async {
  final picked = await showNotePickerDialog(context);
  if (picked == null || !context.mounted) return;
  final bloc = context.read<CounterPerNoteBloc>();
  final state = bloc.state;
  if (state is CounterPerNoteLoaded &&
      state.entries.any((e) => e.note.id == picked.id)) {
    if (context.mounted) {
      final l10n = AppLocalizations.of(context)!;
      CustomSnackbar.show(context, l10n.noteAlreadyAdded);
    }
    return;
  }
  if (_saysRefused(context)) return;
  final done = Completer<bool>();
  bloc.add(CounterPerNoteAddNote(noteId: picked.id, done: done));
  waitedForByQuit(done.future).ignore();
}

/// Whether the values of [context]'s page are not there to be changed, which
/// is said. Not of a counter that is gone: the page says that itself.
bool _saysUnread(BuildContext context) => switch (context
    .read<CounterPerNoteBloc>()
    .state) {
  CounterPerNoteLoaded() ||
  CounterPerNoteError(failure: CounterPerNoteFailure.counterNotFound) => false,
  _ => _sayFailed(context),
};

/// Whether no value of a note can be changed on [context]'s page, which is
/// said: [_saysUnread], or the counter is a shared one by now and the change
/// would be everyone's.
///
/// Asked as the change is made, never as the question about it opens: a pull
/// can land before the one as before the other.
bool _saysRefused(BuildContext context) =>
    _saysUnread(context) ||
    context.read<CounterPerNoteBloc>().isShared && _sayFailed(context);

/// Always true, for the two above.
bool _sayFailed(BuildContext context) {
  CustomSnackbar.showError(
    context,
    AppLocalizations.of(context)!.categoryChangeFailed,
  );
  return true;
}

/// Counts the value of a note a step up or down.
void _count(BuildContext context, String noteId, int by) {
  if (_saysRefused(context)) return;
  context.read<CounterPerNoteBloc>().add(
    by > 0
        ? CounterPerNoteIncrement(noteId: noteId)
        : CounterPerNoteDecrement(noteId: noteId),
  );
}

Future<void> _resetAll(BuildContext context) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await AppDialogs.confirm(
    context,
    title: l10n.counterResetAllNotes,
    content: l10n.counterResetAllConfirm,
    icon: Icons.restart_alt_rounded,
  );
  if (!confirmed || !context.mounted || _saysRefused(context)) return;
  final done = Completer<bool>();
  context.read<CounterPerNoteBloc>().add(CounterPerNoteResetAll(done: done));
  await _reportOutcome(
    context,
    waitedForByQuit(done.future),
    l10n.counterResetAllSuccess,
  );
}

/// Resets the value of one note once that is confirmed, and [isThere] still
/// shows it. [context] is the page's, which has more to say than a row that
/// went with the values.
Future<void> _resetNote(
  BuildContext context,
  String noteId, {
  required ValueGetter<bool> isThere,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await AppDialogs.confirm(
    context,
    title: l10n.resetCounter,
    content: l10n.resetCounterConfirm,
    icon: Icons.restart_alt_rounded,
  );
  if (!confirmed || !context.mounted) return;
  if (_saysRefused(context) || !isThere()) return;
  final done = Completer<bool>();
  context.read<CounterPerNoteBloc>().add(
    CounterPerNoteReset(noteId: noteId, done: done),
  );
  await _reportOutcome(
    context,
    waitedForByQuit(done.future),
    l10n.counterResetSuccess,
  );
}

/// Takes a note from the counter with its value, as [_resetNote].
Future<void> _removeNote(
  BuildContext context,
  String noteId, {
  required ValueGetter<bool> isThere,
}) async {
  final l10n = AppLocalizations.of(context)!;
  final confirmed = await AppDialogs.confirm(
    context,
    title: l10n.removeNote,
    content: l10n.removeNoteConfirm,
    icon: Icons.delete_outline_rounded,
  );
  if (!confirmed || !context.mounted) return;
  if (_saysUnread(context) || !isThere()) return;
  final done = Completer<bool>();
  context.read<CounterPerNoteBloc>().add(
    CounterPerNoteRemoveNote(noteId: noteId, done: done),
  );
  waitedForByQuit(done.future).ignore();
}

/// Says how a write went once the bloc has answered, never before, and
/// nothing when the bloc attempted nothing.
Future<void> _reportOutcome(
  BuildContext context,
  Future<bool> outcome,
  String success,
) async {
  final l10n = AppLocalizations.of(context)!;
  final bool written;
  try {
    written = await outcome;
  } catch (_) {
    if (context.mounted) {
      CustomSnackbar.showError(context, l10n.categoryChangeFailed);
    }
    return;
  }
  if (written && context.mounted) {
    CustomSnackbar.showSuccess(context, success);
  }
}

class _NoteValueCard extends StatelessWidget {
  final NoteValueEntry entry;
  final Counter counter;

  /// Outlives the card, for what is said once its question is answered.
  final BuildContext page;

  const _NoteValueCard({
    super.key,
    required this.entry,
    required this.counter,
    required this.page,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final note = entry.note;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: entry.isPinned
              ? colorScheme.primary.withValues(alpha: 0.5)
              : colorScheme.outlineVariant.withValues(alpha: 0.5),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                ReorderableDragStartListener(
                  index: _indexInParent(context),
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colorScheme.tertiaryContainer,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.drag_handle_rounded,
                      size: 20,
                      color: colorScheme.onTertiaryContainer,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          if (entry.isPinned)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Icon(
                                Icons.push_pin_rounded,
                                size: 18,
                                color: colorScheme.primary,
                              ),
                            ),
                          Expanded(
                            child: Text(
                              note.title.isEmpty
                                  ? l10n.untitledNote
                                  : note.title,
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
                      if (note.preview.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            note.preview,
                            style: TextStyle(
                              fontSize: 12,
                              color: colorScheme.onSurfaceVariant,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ),
                PopupMenuButton<String>(
                  icon: Icon(
                    Icons.more_vert,
                    color: colorScheme.onSurfaceVariant,
                  ),
                  onSelected: (action) => _handleAction(context, action),
                  itemBuilder: (_) => [
                    PopupMenuItem(
                      value: 'pin',
                      child: ListTile(
                        leading: Icon(
                          entry.isPinned
                              ? Icons.push_pin_outlined
                              : Icons.push_pin_rounded,
                        ),
                        title: Text(
                          entry.isPinned ? l10n.unpinCounter : l10n.pinCounter,
                        ),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
                    PopupMenuItem(
                      value: 'set',
                      child: ListTile(
                        leading: const Icon(Icons.edit_rounded),
                        title: Text(l10n.counterSetValue),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                      ),
                    ),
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
                    PopupMenuItem(
                      value: 'remove',
                      child: ListTile(
                        leading: Icon(
                          Icons.delete_outline_rounded,
                          color: colorScheme.error,
                        ),
                        title: Text(
                          l10n.removeNote,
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
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                IconButton.outlined(
                  icon: const Icon(Icons.remove_rounded),
                  onPressed: () => _count(context, note.id, -1),
                ),
                const SizedBox(width: 8),
                GestureDetector(
                  onTap: () => _setValueDialog(context),
                  child: Tooltip(
                    message: l10n.counterSetValue,
                    child: Container(
                      constraints: const BoxConstraints(minWidth: 80),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: colorScheme.primaryContainer,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${entry.value}',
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
                  onPressed: () => _count(context, note.id, 1),
                ),
              ],
            ),
            const SizedBox(height: 8),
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

  int _indexInParent(BuildContext context) {
    final state = context.read<CounterPerNoteBloc>().state;
    if (state is CounterPerNoteLoaded) {
      return state.entries.indexWhere((e) => e.note.id == entry.note.id);
    }
    return 0;
  }

  Future<void> _setValueDialog(BuildContext context) async {
    final l10n = AppLocalizations.of(context)!;
    final raw = await AppDialogs.textInput(
      page,
      title: l10n.counterSetValue,
      initialValue: '${entry.value}',
      keyboardType: const TextInputType.numberWithOptions(signed: true),
      inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'^-?\d*'))],
    );
    if (raw == null || !page.mounted) return;
    final value = int.tryParse(raw.trim());
    if (value == null || _saysRefused(page) || !context.mounted) return;
    context.read<CounterPerNoteBloc>().add(
      CounterPerNoteSetValue(noteId: entry.note.id, value: value),
    );
  }

  Future<void> _handleAction(BuildContext context, String action) async {
    switch (action) {
      case 'pin':
        context.read<CounterPerNoteBloc>().add(
          CounterPerNoteTogglePin(noteId: entry.note.id),
        );
        break;
      case 'set':
        await _setValueDialog(context);
        break;
      case 'reset':
        await _resetNote(page, entry.note.id, isThere: () => context.mounted);
        break;
      case 'remove':
        await _removeNote(page, entry.note.id, isThere: () => context.mounted);
        break;
    }
  }
}

enum _NoteValueAction { pin, set, reset, moveUp, moveDown, remove }

/// The page on the Mac, one level under Counters: the rows of that page, each a
/// note's (`docs/macos-counters-charts-spec.md` §5).
class _CounterPerNoteRows extends StatefulWidget {
  const _CounterPerNoteRows({required this.counter});

  final Counter counter;

  @override
  State<_CounterPerNoteRows> createState() => _CounterPerNoteRowsState();
}

class _CounterPerNoteRowsState extends State<_CounterPerNoteRows> {
  /// Held for a value that is stored as the page leaves the tree.
  late final CounterPerNoteBloc _values;
  late final CounterRowsController _rows = CounterRowsController(
    onOpen: (id) => _rows.edit(id),
    onMenu: (id, at) => _openMenu(id, at: at),
    onDelete: (id) => _act(id, _NoteValueAction.remove),
    onCount: _step,
    canStore: () => _values.state is CounterPerNoteLoaded,
    scopeOf: (id) => switch (_values.state) {
      CounterPerNoteLoaded(:final counter) when _entryOf(id) != null =>
        counter.scope,
      _ => null,
    },
    onLost: () => _sayFailed(context),
  );

  @override
  void initState() {
    super.initState();
    _values = context.read<CounterPerNoteBloc>();
  }

  @override
  void dispose() {
    _rows.dispose();
    super.dispose();
  }

  /// A read that failed says nothing about what is typed, which waits for the
  /// next.
  void _onValues(CounterPerNoteState state) {
    switch (state) {
      case CounterPerNoteLoaded() ||
          CounterPerNoteError(failure: CounterPerNoteFailure.counterNotFound):
        _rows.keepTyped();
      case _:
    }
  }

  List<NoteValueEntry> get _entries => switch (_values.state) {
    CounterPerNoteLoaded(:final entries) => entries,
    _ => const [],
  };

  /// What the note [id] has of the counter now, null where it has none.
  NoteValueEntry? _entryOf(String id) =>
      _entries.where((entry) => entry.note.id == id).firstOrNull;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final ground = Theme.of(context).colorScheme.rowGroup;
    return BlocConsumer<CounterPerNoteBloc, CounterPerNoteState>(
      listener: (_, state) => _onValues(state),
      builder: (context, state) {
        final hasValues =
            state is CounterPerNoteLoaded && state.entries.isNotEmpty;
        return AppCommandScope(
          commands: _rows.answers(),
          child: LoadingScaffold(
            backgroundColor: ground,
            appBar: SettingsAppBar(
              title: state is CounterPerNoteLoaded
                  ? state.counter.name
                  : widget.counter.name,
              subtitle: l10n.counterPerNoteValues,
              backgroundColor: ground,
              actions: [
                AutomationId(
                  identifier: SemanticsIds.counterNotesReset,
                  child: IconButton(
                    icon: const Icon(Icons.restart_alt_rounded),
                    tooltip: l10n.counterResetAllNotes,
                    onPressed: hasValues ? () => _resetAll(context) : null,
                  ),
                ),
                AutomationId(
                  identifier: SemanticsIds.counterNoteAdd,
                  child: IconButton(
                    icon: const Icon(Icons.add_rounded),
                    tooltip: l10n.addNote,
                    onPressed: () => _addNote(context),
                  ),
                ),
              ],
            ),
            body: switch (state) {
              CounterPerNoteInitial() || CounterPerNoteLoading() =>
                const Center(child: CircularProgressIndicator()),
              CounterPerNoteError(:final failure) => ColumnEmptyState(
                icon: Icons.error_outline_rounded,
                text: _failureText(l10n, failure),
                action: TextButton(
                  onPressed: () => _values.add(
                    CounterPerNoteOpened(counterId: widget.counter.id),
                  ),
                  child: Text(l10n.counterRetry),
                ),
              ),
              CounterPerNoteLoaded() when !hasValues => ColumnEmptyState(
                icon: Icons.note_alt_rounded,
                text: l10n.counterPerNoteEmpty,
              ),
              CounterPerNoteLoaded(:final counter, :final entries) =>
                CounterRows(
                  controller: _rows,
                  rows: [
                    for (final NoteValueEntry(:note, :value, :isPinned)
                        in entries)
                      CounterRowData(
                        id: note.id,
                        icon: Icons.description_rounded,
                        title: note.title.isEmpty
                            ? l10n.untitledNote
                            : note.title,
                        isPinned: isPinned,
                        value: CounterRowValue(
                          value: value,
                          step: counter.step,
                          onStep: (by) => _step(note.id, by),
                          onSet: (value) => _setValue(note.id, value),
                        ),
                      ),
                  ],
                  onReorder: (from, to) => _values.add(
                    CounterPerNoteReorder(oldIndex: from, newIndex: to),
                  ),
                  onMenu: _openMenu,
                ),
            },
          ),
        );
      },
    );
  }

  void _step(String id, int by) {
    if (_entryOf(id) != null) _count(context, id, by);
  }

  /// Stores a [value] typed for the note [id], and says it where it could not
  /// be stored, for a typed number is then gone from the screen. Not for a note
  /// that has none any more: it would have one again.
  Future<void> _setValue(String id, int value) async {
    final done = Completer<bool>();
    if (_values.state is CounterPerNoteLoaded && _entryOf(id) == null) {
      done.complete(false);
    } else {
      _values.add(CounterPerNoteSetValue(noteId: id, value: value, done: done));
    }
    var isSet = false;
    try {
      isSet = await waitedForByQuit(done.future);
    } catch (_) {
      // The bloc has logged it.
    }
    if (!isSet && mounted) _sayFailed(context);
  }

  ({int from, int to})? _placeBy(String id, {required int by}) => stepInGroup(
    [for (final entry in _entries) (entry.note.id, entry.isPinned)],
    id,
    by: by,
  );

  void _move(String id, {required int by}) {
    if (_placeBy(id, by: by) case (:final from, :final to)?) {
      _rows.follow(id);
      _values.add(CounterPerNoteReorder(oldIndex: from, newIndex: to));
    }
  }

  void _act(String id, _NoteValueAction action) {
    bool isThere() => _entryOf(id) != null;
    if (!isThere()) return;
    switch (action) {
      case _NoteValueAction.pin:
        _values.add(CounterPerNoteTogglePin(noteId: id));
      case _NoteValueAction.set:
        _rows.edit(id);
      case _NoteValueAction.reset:
        unawaited(_resetNote(context, id, isThere: isThere));
      case _NoteValueAction.moveUp:
        _move(id, by: -1);
      case _NoteValueAction.moveDown:
        _move(id, by: 1);
      case _NoteValueAction.remove:
        unawaited(_removeNote(context, id, isThere: isThere));
    }
  }

  Future<void> _openMenu(String id, {BuildContext? anchor, Offset? at}) async {
    final entry = _entryOf(id);
    if (entry == null) return;
    final l10n = AppLocalizations.of(context)!;
    final action = await showCounterRowMenu<_NoteValueAction>(
      context,
      controller: _rows,
      id: id,
      anchor: anchor,
      at: at,
      items: [
        FormMenuItem(
          value: _NoteValueAction.pin,
          icon: entry.isPinned
              ? Icons.push_pin_outlined
              : Icons.push_pin_rounded,
          label: entry.isPinned ? l10n.unpinCounter : l10n.pinCounter,
        ),
        FormMenuItem(
          value: _NoteValueAction.set,
          icon: Icons.edit_rounded,
          label: l10n.counterSetValue,
        ),
        FormMenuItem(
          value: _NoteValueAction.reset,
          icon: Icons.restart_alt_rounded,
          label: l10n.resetCounter,
        ),
        FormMenuItem(
          value: _NoteValueAction.moveUp,
          icon: Icons.arrow_upward_rounded,
          label: l10n.vocabularyMoveUp,
          enabled: _placeBy(id, by: -1) != null,
        ),
        FormMenuItem(
          value: _NoteValueAction.moveDown,
          icon: Icons.arrow_downward_rounded,
          label: l10n.vocabularyMoveDown,
          enabled: _placeBy(id, by: 1) != null,
        ),
        FormMenuItem(
          value: _NoteValueAction.remove,
          icon: Icons.delete_outline_rounded,
          label: l10n.removeNote,
          color: Theme.of(context).colorScheme.error,
          dividerBefore: true,
        ),
      ],
    );
    if (action != null) _act(id, action);
  }
}
