import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/form_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/item_label.dart';
import '../models/search_scope.dart';
import 'automation_id.dart';
import 'focus_ring.dart';
import 'label_dot.dart';
import 'search_surface.dart';

/// What narrows the search of the Mac's window, on one line under the toolbar
/// of what it found: the folder it began in, and the colours its notes have.
///
/// The phone's `SearchScopeChips` with one chip in place of two, since all
/// notes is what the search is of while the folder is off.
class SearchScopeStrip extends StatelessWidget {
  const SearchScopeStrip({
    super.key,
    required this.folder,
    required this.isFolderOn,
    required this.labelsInUse,
    required this.selectedLabels,
    required this.onFolder,
    required this.onLabel,
  });

  /// Null where the search began in no folder.
  final FolderScope? folder;
  final bool isFolderOn;
  final List<ItemLabel> labelsInUse;
  final Set<ItemLabel> selectedLabels;
  final ValueChanged<bool> onFolder;
  final ValueChanged<ItemLabel> onLabel;

  /// Whether there is anything to narrow by.
  static bool shows({
    required FolderScope? folder,
    required List<ItemLabel> labelsInUse,
  }) => folder != null || labelsInUse.isNotEmpty;

  @override
  Widget build(BuildContext context) {
    final folder = this.folder;
    return ConstrainedBox(
      constraints: BoxConstraints(minHeight: FormMetrics.chipTapTarget),
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: _WheelAcross(
            padding: folder == null
                ? ShellMetrics.searchStripPadding.copyWith(
                    left: ShellMetrics.searchDotsStart,
                  )
                : ShellMetrics.searchStripPadding,
            children: [
              if (folder != null)
                ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth:
                        (constraints.maxWidth -
                            ShellMetrics.searchStripPadding.horizontal) *
                        ShellMetrics.searchChipShare,
                  ),
                  child: _FolderChip(
                    name: folder.name.trim().isEmpty
                        ? AppLocalizations.of(context)!.thisFolder
                        : folder.name,
                    isOn: isFolderOn,
                    onTap: () => onFolder(!isFolderOn),
                  ),
                ),
              if (folder != null && labelsInUse.isNotEmpty)
                Container(
                  width: ShellMetrics.columnHairline,
                  height: ShellMetrics.searchSeparatorHeight,
                  margin: const EdgeInsets.symmetric(
                    horizontal: ShellMetrics.searchSeparatorGap,
                  ),
                  color: Theme.of(context).colorScheme.rowDivider,
                ),
              for (final label in labelsInUse)
                _LabelButton(
                  label: label,
                  isSelected: selectedLabels.contains(label),
                  onTap: () => onLabel(label),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// [children] in a line that is scrolled across, by a wheel that turns up and
/// down as well: a mouse has no other, and would not reach what is past the
/// end.
class _WheelAcross extends StatelessWidget {
  const _WheelAcross({required this.padding, required this.children});

  final EdgeInsets padding;
  final List<Widget> children;

  static void _onSignal(PointerSignalEvent event, ScrollPosition position) {
    if (event is! PointerScrollEvent || event.scrollDelta.dx != 0) return;
    GestureBinding.instance.pointerSignalResolver.register(
      event,
      (_) => position.pointerScroll(event.scrollDelta.dy),
    );
  }

  @override
  Widget build(BuildContext context) {
    final position = Scrollable.of(context).position;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerSignal: (event) => _onSignal(event, position),
      child: Padding(
        padding: padding,
        child: Row(children: children),
      ),
    );
  }
}

class _FolderChip extends StatelessWidget {
  const _FolderChip({
    required this.name,
    required this.isOn,
    required this.onTap,
  });

  final String name;
  final bool isOn;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = isOn ? colors.onSecondaryContainer : colors.onSurfaceVariant;
    final corners = BorderRadius.circular(FormMetrics.chipRadius);
    final words = '${AppLocalizations.of(context)!.searchInFolder}: $name';
    return AutomationId(
      identifier: SemanticsIds.searchScopeFolder,
      child: Semantics(
        toggled: isOn,
        label: words,
        child: Tooltip(
          message: words,
          excludeFromSemantics: true,
          child: FocusRing(
            borderRadius: corners,
            child: Material(
              color: isOn ? colors.secondaryContainer : Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: corners,
                side: BorderSide(
                  color: isOn ? Colors.transparent : colors.outlineVariant,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                // The ring says where the keys are; a fill says that it is on.
                focusColor: Colors.transparent,
                onTap: onTap,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: FormMetrics.chipHeight,
                  ),
                  child: Padding(
                    padding: ShellMetrics.searchChipPadding,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          isOn ? Icons.check_rounded : Icons.folder_outlined,
                          size: FormMetrics.chipGlyphSize,
                          color: ink,
                        ),
                        const SizedBox(width: ShellMetrics.searchChipGlyphGap),
                        Flexible(
                          child: ExcludeSemantics(
                            child: Text(
                              name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: FormMetrics.chipFontSize,
                                fontWeight: FontWeight.w500,
                                color: ink,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LabelButton extends StatelessWidget {
  const _LabelButton({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final ItemLabel label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final name = label.displayName(AppLocalizations.of(context)!);
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: isSelected,
        label: name,
        child: Tooltip(
          message: name,
          excludeFromSemantics: true,
          child: FocusRing(
            borderRadius: BorderRadius.circular(
              ShellMetrics.searchLabelTarget / 2,
            ),
            child: Material(
              type: MaterialType.transparency,
              child: InkWell(
                focusColor: Colors.transparent,
                customBorder: const CircleBorder(),
                onTap: onTap,
                child: SizedBox.square(
                  dimension: ShellMetrics.searchLabelTarget,
                  child: Center(
                    // Its own words say that it is a label, which here is the
                    // button's to say.
                    child: ExcludeSemantics(
                      child: SearchLabelDot(
                        label: label,
                        isSelected: isSelected,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
