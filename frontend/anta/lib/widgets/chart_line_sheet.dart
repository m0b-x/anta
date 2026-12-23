import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/chart_limits.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/saved_chart.dart';
import '../utils/chart_number_entry.dart';
import 'form_rows.dart';

/// One reference line of a chart (`docs/note-charts-roadmap.md` §17.3): what
/// it is called, which it need not be, and the number it stands at.
///
/// A sub-sheet as a value's is: content-tall, unguarded, Done hands back the
/// line and ✕, the barrier and back hand back `null`.
class ChartLineSheet extends StatefulWidget {
  /// The line to edit, or null for a new one.
  final ChartReferenceLine? initial;

  const ChartLineSheet({super.key, required this.initial});

  static Future<ChartReferenceLine?> show(
    BuildContext context, {
    required ChartReferenceLine? initial,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    return showModalBottomSheet<ChartReferenceLine>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: colorScheme.pageGround,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(FormMetrics.sheetRadius),
        ),
      ),
      builder: (context) => ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight:
              MediaQuery.sizeOf(context).height * FormMetrics.sheetHeightFactor,
        ),
        child: ChartLineSheet(initial: initial),
      ),
    );
  }

  @override
  State<ChartLineSheet> createState() => _ChartLineSheetState();
}

class _ChartLineSheetState extends State<ChartLineSheet> {
  late final TextEditingController _name;
  final TextEditingController _number = TextEditingController();
  final FocusNode _nameFocus = FocusNode();
  final FormHeaderHairline _hairline = FormHeaderHairline();

  late final ChartNumberEntry _entry;
  bool _opened = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.initial?.name ?? '');
    if (widget.initial == null) _nameFocus.requestFocus();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_opened) return;
    // The number is written in the locale the sheet opens in, so its first
    // look waits for the context.
    _opened = true;
    _entry = ChartNumberEntry(
      widget.initial?.at,
      AppLocalizations.of(context)!.localeName,
    );
    _number.text = _entry.shownAtOpen;
    _number.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _number.dispose();
    _nameFocus.dispose();
    _hairline.dispose();
    super.dispose();
  }

  /// The number as the field reads now, or null while a line cannot be saved
  /// at it: no number, or one a save would leave out with the line and its
  /// name — a stored number longer than one can be typed is the way there.
  num? _at() {
    final at = _entry.read(_number.text);
    return at != null && ChartReferenceLine.canStandAt(at) ? at : null;
  }

  void _done() {
    final at = _at();
    if (at == null) return;
    final name = _name.text.trim();
    final initial = widget.initial;
    // A line left as it opened is the line itself, the spaces around a
    // stored name with it, so the setup is not made dirty.
    final result = initial == null
        ? ChartReferenceLine(name: name, at: at)
        : name == initial.name.trim() && at == initial.at
        ? initial
        : initial.copyWith(name: name, at: at);
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final canFinish = _at() != null;
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: SemanticsIds.chartLineClose,
          onLeading: () => Navigator.of(context).pop(),
          title: l10n.chartReferenceLine,
          stackTitleAtLargeText: true,
          scrolled: _hairline.scrolled,
          trailingInset: FormMetrics.headerActionInset,
          trailing: FormHeaderTextButton(
            label: l10n.eventDescriptionDone,
            identifier: SemanticsIds.chartLineDone,
            semanticsHint: canFinish ? null : l10n.chartReferenceNeedsNumber,
            onPressed: canFinish ? _done : null,
          ),
        ),
        Flexible(
          child: _hairline.watch(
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
                  FormEntryRow(
                    glyph: Icons.label_outline_rounded,
                    controller: _name,
                    focusNode: _nameFocus,
                    hint: l10n.chartValueNameHint,
                    maxLength: ChartLimits.lineNameMaxLength,
                    textCapitalization: TextCapitalization.sentences,
                    textInputAction: TextInputAction.next,
                    identifier: SemanticsIds.chartLineName,
                  ),
                  FormEntryRow(
                    // Not a rule: before a number it reads as its minus.
                    glyph: Icons.tag_rounded,
                    controller: _number,
                    hint: l10n.chartReferenceNumberHint,
                    keyboardType: ChartNumberEntry.keyboardType,
                    autocorrect: false,
                    inputFormatters: [ChartNumberEntry.formatter],
                    textInputAction: TextInputAction.done,
                    identifier: SemanticsIds.chartLineNumber,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }
}
