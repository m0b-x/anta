import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../constants/app_colors.dart';
import '../constants/calendar_bounds.dart';
import '../constants/markdown_bar_metrics.dart';
import '../constants/markdown_constants.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/custom_markdown_shortcut.dart';
import '../models/generator_config.dart';
import '../services/recurrence_formatter.dart';
import '../utils/custom_snackbar.dart';
import '../utils/generator_series.dart';
import '../utils/text_field_shortcut.dart';
import 'automation_id.dart';
import 'calendar_check_sheet_parts.dart' show CheckKeyboardReveal;
import 'calendar_date_picker_sheet.dart';
import 'form_rows.dart';
import 'markdown_bar.dart';
import 'overlay_snackbar.dart';

part 'generator_sheet/draft.dart';
part 'generator_sheet/fields.dart';
part 'generator_sheet/preview.dart';
part 'generator_sheet/rows.dart';

/// A counter the Generator can bind to `{c1}` or `{c2}`, as its sheet names
/// it; [step] is the counter's own, which the preview counts with.
@immutable
class GeneratorCounterChoice {
  final String id;
  final String name;
  final int step;

  const GeneratorCounterChoice({
    required this.id,
    required this.name,
    required this.step,
  });
}

/// The Generator (`docs/bar-generator-roadmap.md` §3.5, §3.6): what to write
/// and how many times, with the lines it would insert read back above the
/// form.
///
/// Writes nothing and counts nothing: the caller inserts the request it hands
/// back. A form sheet without a leave guard — what was configured is kept
/// however the sheet is left.
class GeneratorSheet extends StatefulWidget {
  /// The config the sheet opens on, as it was last left.
  final GeneratorConfig initial;

  /// The most lines one insert writes.
  final int maxLines;

  /// The `intl` pattern of a date while the config names none.
  final String appDateFormat;
  final List<GeneratorCounterChoice> counters;

  /// A counter's current value, null when it has none to give. It is only
  /// read, never counted: once for each counter bound when the sheet opens
  /// and once whenever a binding changes.
  final Future<int?> Function(String counterId) readCounter;

  /// Told the draft whenever it changes, and once as the sheet opens.
  final ValueChanged<GeneratorConfig> onChanged;

  /// The shortcuts of the markdown bar under the token strip while a text is
  /// typed, in the bar's own order; empty leaves the bar out. The caller hands
  /// over what its own bar shows, without the Generator's button.
  final List<CustomMarkdownShortcut> barShortcuts;

  /// The look of the day picker behind Start and Until.
  final CalendarAppearance appearance;

  /// The day the series starts on, and the one Start calls "Today".
  final DateTime today;

  const GeneratorSheet({
    super.key,
    required this.initial,
    required this.maxLines,
    required this.appDateFormat,
    required this.counters,
    required this.readCounter,
    required this.onChanged,
    required this.today,
    this.barShortcuts = const [],
    this.appearance = const CalendarAppearance(),
  });

  /// Opens the sheet and completes with what to insert, or null when it was
  /// left without inserting.
  ///
  /// [onDraft] is called exactly once, after the sheet has been left and
  /// before this completes, whichever way that happened — Insert, ✕, back,
  /// the barrier, the drag, a route popped from outside — with the config to
  /// open on next time.
  static Future<GeneratorRequest?> show(
    BuildContext context, {
    required GeneratorConfig initial,
    required int maxLines,
    required String appDateFormat,
    required List<GeneratorCounterChoice> counters,
    required Future<int?> Function(String counterId) readCounter,
    required ValueChanged<GeneratorConfig> onDraft,
    List<CustomMarkdownShortcut> barShortcuts = const [],
    CalendarAppearance appearance = const CalendarAppearance(),
    DateTime? today,
  }) async {
    var draft = initial;
    final day = today ?? DateTime.now();
    final request = await showModalBottomSheet<GeneratorRequest>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      // The frame owns the drag and paints the ground and the radius itself.
      enableDrag: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      builder: (_) => FormSheetSemanticsRefresh(
        child: FractionallySizedBox(
          heightFactor: FormMetrics.sheetHeightFactor,
          child: GeneratorSheet(
            initial: initial,
            maxLines: maxLines,
            appDateFormat: appDateFormat,
            counters: counters,
            readCounter: readCounter,
            onChanged: (config) => draft = config,
            barShortcuts: barShortcuts,
            appearance: appearance,
            today: day,
          ),
        ),
      ),
    );
    onDraft(draft);
    return request;
  }

  /// The language a series writes its month and weekday names in: the app's.
  /// The preview and the caller that inserts the request both read it here,
  /// so the note gets what the sheet showed.
  static String seriesLocaleOf(BuildContext context) =>
      Localizations.localeOf(context).toLanguageTag();

  @override
  State<GeneratorSheet> createState() => _GeneratorSheetState();
}

class _GeneratorSheetState extends _GeneratorDraft with _GeneratorRows {
  final FormHeaderHairline _hairline = FormHeaderHairline();
  final GlobalKey _chromeKey = GlobalKey();

  /// The handle and the header as last laid out: the title takes a line of
  /// its own at a large text scale, which only the layout knows.
  double _chromeHeight =
      FormMetrics.handleStripHeight + FormMetrics.headerHeight;

  bool _left = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final height = _chromeKey.currentContext?.size?.height;
      if (!mounted || height == null || height == _chromeHeight) return;
      setState(() => _chromeHeight = height);
    });
  }

  @override
  void dispose() {
    _hairline.dispose();
    super.dispose();
  }

  void _leave([GeneratorRequest? request]) {
    if (_left) return;
    _left = true;
    _commitNumbers();
    // Its Undo has nothing left to restore once the sheet is gone. Not again
    // in dispose, which would take down what the caller says next.
    if (_resetSaid) CustomSnackbar.hide(context);
    _resetSaid = false;
    Navigator.of(context).pop(request);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    // What the header leaves of the sheet above the keyboard.
    final room =
        MediaQuery.sizeOf(context).height * FormMetrics.sheetHeightFactor -
        _chromeHeight -
        clearance;
    final typing = _focusedText;
    final dock = _dockFor(typing, room);
    final dockHeight = _GeneratorRows._dockHeight(dock);
    // Without a dock the form scrolls behind the keyboard, down to the
    // screen's edge.
    final covered = dockHeight == 0 ? clearance : 0.0;
    final pinned =
        room -
            dockHeight -
            _GeneratorPreview.heightIn(context) -
            _previewPadding.vertical >=
        FormMetrics.generatorPinnedMinBody(MediaQuery.textScalerOf(context));
    final emptyReason = !_plan.isEmpty
        ? null
        : _config.weekdays.isEmpty
        ? l10n.weeklyDaysHint
        : l10n.generatorNoDates;
    final preview = _GeneratorPreview(
      content: _preview,
      isCut: _preview.isCut || _countPast,
      maxLines: widget.maxLines,
      emptyReason: emptyReason,
    );
    return FormSheetFrame(
      onLeave: () async => _leave(),
      isClean: () => true,
      onDismiss: _leave,
      chrome: Stack(
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Column(
                key: _chromeKey,
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const FormSheetHandle(),
                  _buildHeader(l10n, emptyReason),
                ],
              ),
              if (pinned) Padding(padding: _previewPadding, child: preview),
            ],
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ValueListenableBuilder<bool>(
              valueListenable: _hairline.scrolled,
              builder: (context, scrolled, _) => IgnorePointer(
                child: Container(
                  height: RowMetrics.dividerThickness,
                  color: scrolled ? colorScheme.rowDivider : Colors.transparent,
                ),
              ),
            ),
          ),
        ],
      ),
      body: [
        Expanded(
          child: _hairline.watch(
            child: SingleChildScrollView(
              controller: _reveal.controller,
              padding: EdgeInsets.fromLTRB(
                RowMetrics.groupInset,
                FormMetrics.bodyTop,
                RowMetrics.groupInset,
                FormMetrics.bodyBottom + covered,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (!pinned)
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: RowMetrics.groupGap,
                      ),
                      child: preview,
                    ),
                  ..._buildForm(l10n, covered: covered),
                ],
              ),
            ),
          ),
        ),
        if (typing != null && dockHeight > 0)
          Padding(
            padding: EdgeInsets.only(bottom: clearance),
            child: _buildDock(l10n, typing, dock),
          ),
      ],
    );
  }

  static const EdgeInsets _previewPadding = EdgeInsets.symmetric(
    horizontal: RowMetrics.groupInset,
    vertical: FormMetrics.bodyTop,
  );

  Widget _buildHeader(AppLocalizations l10n, String? emptyReason) {
    return FormSheetHeader(
      leadingIcon: Icons.close_rounded,
      leadingTooltip: l10n.cancel,
      leadingIdentifier: SemanticsIds.generatorClose,
      onLeading: _leave,
      title: l10n.generatorTitle,
      stackTitleAtLargeText: true,
      titleIsHeading: true,
      trailing: AutomationId(
        identifier: SemanticsIds.generatorInsert,
        // A held Insert says why to a screen reader.
        child: Semantics(
          hint: emptyReason,
          child: FilledButton(
            onPressed: _plan.isEmpty ? null : () => _leave(_request),
            child: Text(
              l10n.generatorInsert,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ),
    );
  }
}
