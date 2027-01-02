import 'dart:math' as math;

import 'package:equatable/equatable.dart';
import 'package:material_ui/material_ui.dart';

import '../constants/calendar_icons.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_category.dart';
import 'automation_id.dart';
import 'color_swatch_picker.dart';
import 'event_avatar.dart';
import 'focus_ring.dart';
import 'form_rows.dart';
import 'icon_picker_sheet.dart';

class EventLookDraft extends Equatable {
  final String? iconKey;
  final int? colorValue;
  final bool tintIcon;

  const EventLookDraft({this.iconKey, this.colorValue, this.tintIcon = true});

  EventLookDraft copyWith({
    String? iconKey,
    bool clearIconKey = false,
    int? colorValue,
    bool clearColorValue = false,
    bool? tintIcon,
  }) {
    return EventLookDraft(
      iconKey: clearIconKey ? null : (iconKey ?? this.iconKey),
      colorValue: clearColorValue ? null : (colorValue ?? this.colorValue),
      tintIcon: tintIcon ?? this.tintIcon,
    );
  }

  bool get isCustom => iconKey != null || colorValue != null;

  @override
  List<Object?> get props => [iconKey, colorValue, tintIcon];
}

class EventLookSheet extends StatefulWidget {
  final EventLookDraft draft;
  final CalendarCategory category;

  /// Opens the swatch strip read-only and the icon picker without its recent
  /// record, for the calendar guide's demos: a practice event touches
  /// neither the owner's palette nor her recently used icons.
  final bool sandbox;

  const EventLookSheet({
    super.key,
    required this.draft,
    required this.category,
    this.sandbox = false,
  });

  /// [anchor] is [showFormSheet]'s: the row whose look it is.
  static Future<EventLookDraft?> show(
    BuildContext context, {
    BuildContext? anchor,
    required EventLookDraft draft,
    required CalendarCategory category,
    bool sandbox = false,
  }) {
    return showFormSheet<EventLookDraft>(
      context,
      kind: FormSheetKind.subSheet,
      anchor: anchor,
      // Its icon picker's, which takes its place.
      tallest: ShellMetrics.popoverFillHeight,
      builder: (_) =>
          EventLookSheet(draft: draft, category: category, sandbox: sandbox),
    );
  }

  @override
  State<EventLookSheet> createState() => _EventLookSheetState();
}

class _EventLookSheetState extends State<EventLookSheet> {
  late EventLookDraft _draft = widget.draft;

  IconData get _icon =>
      CalendarIcons.forKey(_draft.iconKey) ??
      CalendarIcons.forKey(widget.category.iconKey) ??
      Icons.event_rounded;

  Color get _accent {
    final colorValue = _draft.colorValue;
    return colorValue != null && _draft.tintIcon
        ? Color(colorValue)
        : widget.category.color;
  }

  Future<void> _pickIcon(BuildContext anchor) async {
    final picked = await IconPickerSheet.show(
      context,
      anchor: anchor,
      tint: _accent,
      initialKey: _draft.iconKey,
      sandbox: widget.sandbox,
    );
    if (picked == null || !mounted) return;
    setState(() => _draft = _draft.copyWith(iconKey: picked));
  }

  void _clearIcon() {
    setState(() => _draft = _draft.copyWith(clearIconKey: true));
  }

  void _setColor(int? value) {
    setState(() {
      _draft = value == null
          ? _draft.copyWith(clearColorValue: true)
          : _draft.copyWith(colorValue: value);
    });
  }

  void _setTint(bool value) {
    setState(() => _draft = _draft.copyWith(tintIcon: value));
  }

  void _done() => Navigator.of(context).pop(_draft);

  @override
  Widget build(BuildContext context) => FormPopoverName(
    title: AppLocalizations.of(context)!.eventAppearance,
    child: FormPopoverDraft(
      primaryAction: () => _done,
      isClean: () => _draft == widget.draft,
      child: _buildSheet(context),
    ),
  );

  Widget _buildSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final category = widget.category;
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final hasIcon = _draft.iconKey != null;
    final hasColor = _draft.colorValue != null;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: SemanticsIds.lookClose,
          onLeading: () => Navigator.of(context).pop(),
          title: l10n.eventAppearance,
          trailingInset: FormMetrics.headerActionInset,
          trailing: FormHeaderTextButton(
            label: l10n.eventDescriptionDone,
            identifier: SemanticsIds.lookDone,
            onPressed: _done,
          ),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              RowMetrics.groupInset,
              FormMetrics.bodyTop,
              RowMetrics.groupInset,
              FormMetrics.bodyBottom + clearance,
            ),
            child: FormRowGroup(
              trailingGap: false,
              children: [
                _IconRow(
                  icon: _icon,
                  color: _accent,
                  label: l10n.iconLabel,
                  value: hasIcon ? l10n.eventLookCustom : l10n.eventLookDefault,
                  onOpen: _pickIcon,
                  trailingButton: hasIcon
                      ? FormTrailingButton(
                          icon: Icons.refresh_rounded,
                          tooltip: l10n.resetToDefault,
                          onPressed: _clearIcon,
                        )
                      : null,
                ),
                FormSwatchRow(
                  identifier: SemanticsIds.lookColor,
                  child: ColorSwatchPicker(
                    value: _draft.colorValue,
                    onChanged: _setColor,
                    spacing: FormMetrics.swatchSpacing,
                    collapsible: false,
                    sandbox: widget.sandbox,
                    defaultOption: ColorSwatchDefault(
                      color: category.color,
                      icon:
                          CalendarIcons.forKey(category.iconKey) ??
                          Icons.event_rounded,
                      tooltip: l10n.eventColorCategoryDefault,
                    ),
                  ),
                ),
                FormSwitchRow(
                  label: l10n.eventTintIcon,
                  value: _draft.tintIcon,
                  onChanged: hasColor ? _setTint : null,
                  dividerIndent: FormMetrics.dividerIndentPlain,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _IconRow extends FormDividedRow {
  final IconData icon;
  final Color color;
  final String label;
  final String value;
  final FormRowOpener onOpen;
  final FormTrailingButton? trailingButton;

  const _IconRow({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.onOpen,
    this.trailingButton,
  });

  @override
  double get dividerIndent => FormMetrics.dividerIndentPlain;

  @override
  Widget build(BuildContext context) {
    final button = trailingButton;
    final well = FocusRing(
      child: InkWell(
        onTap: () => onOpen(context),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: FormMetrics.titleRowMinHeight),
          child: Padding(
            // The title row's air around its 40 dp avatar: this row is that
            // shape with a label · value pair in the field's place.
            padding: EdgeInsets.fromLTRB(
              RowMetrics.groupInset,
              FormMetrics.titleRowVerticalPadding,
              button == null ? RowMetrics.groupInset : 0,
              FormMetrics.titleRowVerticalPadding,
            ),
            child: Row(
              children: [
                EventAvatar(icon: icon, color: color),
                SizedBox(width: FormMetrics.gap),
                Expanded(
                  child: FormLabelValue(label: label, value: value),
                ),
                if (button == null) ...[
                  SizedBox(width: FormMetrics.gap),
                  const FormChevron(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
    // One node — avatar, label, value and the tap — carrying the id; the
    // reset button stays a sibling, the two-target shape.
    final row = AutomationId(identifier: SemanticsIds.lookIcon, child: well);
    // With no button too: a pick gives the row one, and a well in another
    // place would be another, without the keys.
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(child: row),
        ?button,
      ],
    );
  }
}
