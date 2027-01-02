import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../constants/counter_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/shell_metrics.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/counter.dart';
import '../services/app_navigator.dart';
import '../services/quit_guard.dart';
import '../utils/own_route.dart';
import 'app_dialogs.dart';
import 'form_rows.dart';

/// Result returned from [showCounterFormDialog].
class CounterFormResult {
  final String name;
  final int startValue;
  final int step;
  final CounterScope scope;

  const CounterFormResult({
    required this.name,
    required this.startValue,
    required this.step,
    required this.scope,
  });
}

/// Shows a dialog to create or edit a counter.
///
/// Returns a [CounterFormResult] if the user confirms, or `null` if cancelled.
/// Pass [existing] to pre-fill the form for editing.
Future<CounterFormResult?> showCounterFormDialog(
  BuildContext context, {
  Counter? existing,
}) async {
  final nameController = TextEditingController(text: existing?.name ?? '');
  final startController = TextEditingController(
    text: '${existing?.startValue ?? 1}',
  );
  final stepController = TextEditingController(text: '${existing?.step ?? 1}');
  var scope = existing?.scope ?? CounterScope.global;

  // The numbers the form may save, or null while a field holds none it can
  // keep: a step of 0 moves nothing, and an unreadable field used to be
  // saved as 1 (review C12). Read from the controllers at Save and after
  // the dialog, never from the last frame — the text can change between a
  // frame and the tap.
  ({int start, int step})? numbers() {
    final start = int.tryParse(startController.text);
    final step = int.tryParse(stepController.text);
    if (start == null || step == null || step == 0) return null;
    return (start: start, step: step);
  }

  // What a counter is called, or empty while the form has no name for it:
  // Save used to close the form then, and keep nothing (K28).
  String name() => nameController.text.trim();

  ({String name, String start, String step, CounterScope scope}) shown() => (
    name: nameController.text,
    start: startController.text,
    step: stepController.text,
    scope: scope,
  );
  final opened = shown();

  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) {
        final l10n = AppLocalizations.of(ctx)!;
        final theme = Theme.of(ctx);
        final start = int.tryParse(startController.text);
        final step = int.tryParse(stepController.text);
        final startError = start == null ? l10n.counterNumberInvalid : null;
        final stepError = switch (step) {
          null => l10n.counterNumberInvalid,
          0 => l10n.counterStepZero,
          _ => null,
        };
        final errorStyle = theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.error,
        );
        final isMac = MacLayout.active;
        final fieldStyle = isMac
            ? TextStyle(
                fontSize: RowMetrics.titleFontSize,
                height:
                    CounterMetrics.fieldLineHeight / RowMetrics.titleFontSize,
              )
            : null;
        final fieldPadding = isMac ? CounterMetrics.fieldPadding : null;
        // The theme's own would take from the height the padding makes.
        final fieldDensity = isMac ? VisualDensity.standard : null;
        Widget segmentLabel(String text) => isMac
            ? FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(text, maxLines: 1, softWrap: false),
              )
            : Text(text);
        // The error line keeps its room, sized for the longest reason that
        // field can give, whether it shows or not: a number retyped through
        // an empty field would otherwise move everything below it twice.
        // An `error` widget, unlike `errorText`, never reaches the field's
        // own semantics node, so the shown reason is set there as its hint
        // and is read out with the field, as a plain `errorText` would be.
        // The hint is set, if empty, while the field is valid too: a hint
        // that comes and goes rebuilds the field's node, and TalkBack's
        // focus on it with the node.
        Widget numberField(
          TextEditingController controller,
          String label,
          String? error,
          List<String> reasons,
        ) {
          final slot = FormCaptionSlot(
            candidates: [
              for (final reason in reasons) Text(reason, style: errorStyle),
            ],
            child: error == null
                ? const SizedBox.shrink()
                : Text(error, style: errorStyle),
          );
          return Semantics(
            hint: error ?? '',
            child: TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^-?\d*')),
              ],
              style: fieldStyle,
              decoration: InputDecoration(
                labelText: label,
                border: const OutlineInputBorder(),
                isDense: isMac,
                contentPadding: fieldPadding,
                visualDensity: fieldDensity,
                helper: error == null ? slot : null,
                error: error == null ? null : slot,
              ),
              onChanged: (_) => setDialogState(() {}),
            ),
          );
        }

        void save() {
          if (name().isEmpty || numbers() == null) {
            setDialogState(() {});
            return;
          }
          AppNavigator.pop(ctx, true);
        }

        final dialog = AlertDialog(
          title: Text(existing != null ? l10n.editCounter : l10n.addCounter),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameController,
                  style: fieldStyle,
                  decoration: InputDecoration(
                    labelText: l10n.counterName,
                    border: const OutlineInputBorder(),
                    isDense: isMac,
                    contentPadding: fieldPadding,
                    visualDensity: fieldDensity,
                  ),
                  autofocus: true,
                  onChanged: (_) => setDialogState(() {}),
                ),
                const SizedBox(height: 12),
                numberField(startController, l10n.startValue, startError, [
                  l10n.counterNumberInvalid,
                ]),
                const SizedBox(height: 12),
                numberField(stepController, l10n.step, stepError, [
                  l10n.counterNumberInvalid,
                  l10n.counterStepZero,
                ]),
                const SizedBox(height: 12),
                Text(
                  l10n.counterScope,
                  style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                    color: Theme.of(ctx).colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<CounterScope>(
                  segments: [
                    ButtonSegment(
                      value: CounterScope.global,
                      label: segmentLabel(l10n.global),
                      icon: isMac
                          ? null
                          : const Icon(Icons.public_rounded, size: 18),
                    ),
                    ButtonSegment(
                      value: CounterScope.perNote,
                      label: segmentLabel(l10n.perNote),
                      icon: isMac
                          ? null
                          : const Icon(Icons.note_alt_rounded, size: 18),
                    ),
                  ],
                  selected: {scope},
                  showSelectedIcon: !isMac,
                  style: isMac ? _macSwitchStyle(theme) : null,
                  onSelectionChanged: (values) {
                    setDialogState(() => scope = values.first);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => AppNavigator.pop(ctx, false),
              child: Text(l10n.cancel),
            ),
            FilledButton(
              onPressed:
                  name().isNotEmpty && startError == null && stepError == null
                  ? save
                  : null,
              child: Text(l10n.save),
            ),
          ],
        );
        if (!isMac) return dialog;
        return _AsksAtQuit(
          isClean: () => shown() == opened,
          child: _ReturnSaves(onSave: save, child: dialog),
        );
      },
    ),
  );

  final saved = numbers();
  if (result != true || name().isEmpty || saved == null) return null;

  return CounterFormResult(
    name: name(),
    startValue: saved.start,
    step: saved.step,
    scope: scope,
  );
}

/// The Mac's toolbar switch, 28 high (`docs/macos-counters-charts-spec.md` §5).
ButtonStyle _macSwitchStyle(ThemeData theme) => ButtonStyle(
  visualDensity: ShellMetrics.toolbarSwitchDensity,
  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
  padding: const WidgetStatePropertyAll(ShellMetrics.toolbarSwitchPadding),
  textStyle: WidgetStatePropertyAll(
    theme.textTheme.labelLarge?.copyWith(
      fontSize: ShellMetrics.toolbarSwitchLabelSize,
      fontWeight: ShellMetrics.toolbarSwitchLabelWeight,
    ),
  ),
);

/// Has a quit of the Mac app ask the form in [child] first, unless it
/// [isClean].
class _AsksAtQuit extends StatefulWidget {
  const _AsksAtQuit({required this.isClean, required this.child});

  final ValueGetter<bool> isClean;
  final Widget child;

  @override
  State<_AsksAtQuit> createState() => _AsksAtQuitState();
}

class _AsksAtQuitState extends State<_AsksAtQuit> {
  late final VoidCallback _releaseQuit;

  /// By the route too: a form that was popped stays mounted as it plays out.
  bool get _isGone => !mounted || ModalRoute.of(context)?.isActive == false;

  @override
  void initState() {
    super.initState();
    _releaseQuit = QuitGuard.instance.register(
      isGone: () => _isGone,
      isClean: () => widget.isClean(),
      isFrontmost: () => ModalRoute.of(context)?.isCurrent ?? true,
      close: () => leaveOwnRoute(context, false),
      ask: _askBeforeQuit,
    );
  }

  @override
  void dispose() {
    _releaseQuit();
    super.dispose();
  }

  /// Only its answer is a yes, and not the form gone: something else may close
  /// both.
  Future<bool> _askBeforeQuit() async {
    final discard = await AppDialogs.confirmDiscard(context);
    if (!discard || _isGone || !mounted) return false;
    leaveOwnRoute(context, false);
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// On the Mac, has Return in a field of [child] save, and ⌘↩ anywhere in it;
/// with the keys on nothing Return does too. A button keeps its own, a repeat
/// is of the key that opened the form, and while an input method composes the
/// Return is that method's.
class _ReturnSaves extends StatelessWidget {
  const _ReturnSaves({required this.onSave, required this.child});

  final VoidCallback onSave;
  final Widget child;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    includeSemantics: false,
    onKeyEvent: _onKey,
    child: EnterAnswers(onEnter: onSave, child: child),
  );

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    final isReturn =
        event.logicalKey == LogicalKeyboardKey.enter ||
        event.logicalKey == LogicalKeyboardKey.numpadEnter;
    if (!isReturn || event is KeyUpEvent) return KeyEventResult.ignored;
    final field = FocusManager.instance.primaryFocus?.context
        ?.findAncestorStateOfType<EditableTextState>();
    final composing = field?.textEditingValue.composing ?? TextRange.empty;
    if (composing.isValid && !composing.isCollapsed) {
      return KeyEventResult.skipRemainingHandlers;
    }
    final keyboard = HardwareKeyboard.instance;
    final hasOther =
        keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isShiftPressed;
    if (field == null && (hasOther || !keyboard.isMetaPressed)) {
      return KeyEventResult.ignored;
    }
    // Handled with another modifier too: the field would give up the keys.
    if (event is KeyDownEvent && !hasOther) onSave();
    return KeyEventResult.handled;
  }
}
