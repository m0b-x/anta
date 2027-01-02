import 'dart:math' as math;

import 'package:intl/intl.dart' show DateFormat;
import 'package:material_ui/material_ui.dart';

import '../constants/chart_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_appearance.dart';
import '../models/chart_series_data.dart';
import '../models/saved_chart.dart';
import 'calendar_date_picker_sheet.dart';
import 'form_rows.dart';
import 'own_routes.dart';
import 'value_change_highlight.dart';

/// A chart's window (`docs/note-charts-specs/timeframe.md` §3): its first
/// and last day, both counted in, and six shortcuts that fill them.
///
/// A sub-sheet: a shortcut fills From and To and commits nothing, Done hands
/// back the draft, and ✕, the barrier and back hand back `null` (L52). There
/// is no error state: a From after the To moves the To to it, and the other
/// way round (CF). The day rows are sized for every day of the From's year,
/// so no shortcut changes a row's height.
class ChartTimeframeSheet extends StatefulWidget {
  /// The window the sheet opens on, so a matching shortcut is checked.
  final ChartSpan initial;

  /// The day picker's look, and the day a week starts on.
  final CalendarAppearance appearance;

  /// The day the shortcuts count from.
  final DateTime today;

  /// Whether Done with nothing picked hands back `null`, as a cancel does. The
  /// very days it opened on, picked, are a pick all the same.
  final bool untouchedIsNone;

  const ChartTimeframeSheet({
    super.key,
    required this.initial,
    required this.appearance,
    required this.today,
    this.untouchedIsNone = false,
  });

  /// [anchor] and [side] are [showFormSheet]'s: the control that shows the
  /// window. [today] is for tests.
  static Future<ChartSpan?> show(
    BuildContext context, {
    BuildContext? anchor,
    FormPopoverSide side = FormPopoverSide.beside,
    required ChartSpan initial,
    required CalendarAppearance appearance,
    DateTime? today,
    bool untouchedIsNone = false,
  }) {
    return showFormSheet<ChartSpan>(
      context,
      kind: FormSheetKind.subSheet,
      anchor: anchor,
      side: side,
      // It opens the day picker over itself, and from the setup it is opened
      // from a sheet.
      builder: (_) => FormSheetSemanticsRefresh(
        child: ChartTimeframeSheet(
          initial: initial,
          appearance: appearance,
          today: today ?? DateTime.now(),
          untouchedIsNone: untouchedIsNone,
        ),
      ),
    );
  }

  @override
  State<ChartTimeframeSheet> createState() => _ChartTimeframeSheetState();
}

class _ChartTimeframeSheetState extends State<ChartTimeframeSheet> {
  final FormHeaderHairline _hairline = FormHeaderHairline();

  late int _first = widget.initial.firstDay;
  late int _last = widget.initial.lastDay;

  /// Whether a day or a shortcut was picked, whichever it was.
  bool _isTouched = false;

  /// The day picker is opening or open: a second tap opens nothing.
  bool _sheetOpen = false;

  /// The day picker, which goes with the sheet.
  final OwnRoutes _own = OwnRoutes();

  /// The day rows' templates, kept per language and From's year.
  ({String locale, int year, List<String> days})? _templates;

  @override
  void dispose() {
    _own.closeAfterFrame();
    _hairline.dispose();
    super.dispose();
  }

  int get _today => chartDayOfDate(widget.today);

  ChartSpan _spanOf(ChartShortcut shortcut) => chartShortcutSpan(
    shortcut,
    today: _today,
    weekStart: widget.appearance.weekStart.weekday,
  );

  void _apply(ChartShortcut shortcut) {
    final span = _spanOf(shortcut);
    setState(() {
      _isTouched = true;
      _first = span.firstDay;
      _last = span.lastDay;
    });
  }

  Future<void> _pick(BuildContext anchor, {required bool from}) async {
    if (_sheetOpen) return;
    _sheetOpen = true;
    final DateTime? picked;
    try {
      picked = await _own.hold(
        context,
        () => CalendarDatePickerSheet.pickSingle(
          context,
          anchor: anchor,
          initialDate: chartDateOfDay(from ? _first : _last),
          firstDate: chartDateOfDay(ChartSpan.minDay),
          lastDate: chartDateOfDay(ChartSpan.maxDay),
          appearance: widget.appearance,
        ),
      );
    } finally {
      _sheetOpen = false;
    }
    if (picked == null || !mounted) return;
    final day = chartDayOfDate(picked);
    setState(() {
      _isTouched = true;
      if (from) {
        _first = day;
        _last = math.max(_last, day);
      } else {
        _last = day;
        _first = math.min(_first, day);
      }
    });
  }

  void _done() => Navigator.of(context).pop(
    widget.untouchedIsNone && !_isTouched
        ? null
        : ChartSpan(firstDay: _first, lastDay: _last),
  );

  /// Every weekday with a two-digit day under every month's abbreviation of
  /// [year]: the widest a day row's value can be written.
  List<String> _dayTemplatesOf(DateFormat format, int year) {
    final kept = _templates;
    if (kept != null && kept.locale == format.locale && kept.year == year) {
      return kept.days;
    }
    final days = [
      for (var month = DateTime.january; month <= DateTime.december; month++)
        for (var day = 0; day < DateTime.daysPerWeek; day++)
          format.format(
            DateTime.utc(year, month, ChartMetrics.dayTemplateFirst + day),
          ),
    ];
    _templates = (locale: format.locale, year: year, days: days);
    return days;
  }

  String _shortcutLabel(AppLocalizations l10n, ChartShortcut shortcut) =>
      switch (shortcut) {
        ChartShortcut.thisWeek => l10n.chartTimeframeThisWeek,
        ChartShortcut.lastWeek => l10n.chartTimeframeLastWeek,
        ChartShortcut.thisMonth => l10n.chartTimeframeThisMonth,
        ChartShortcut.lastMonth => l10n.chartTimeframeLastMonth,
        ChartShortcut.thisYear => l10n.chartTimeframeThisYear,
        ChartShortcut.lastYear => l10n.chartTimeframeLastYear,
      };

  @override
  Widget build(BuildContext context) => FormPopoverName(
    title: AppLocalizations.of(context)!.chartTimeframe,
    child: FormPopoverDraft(
      primaryAction: () => _done,
      isClean: () => !_isTouched,
      child: _buildSheet(context),
    ),
  );

  Widget _buildSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final format = DateFormat.yMMMEd(l10n.localeName);
    final first = chartDateOfDay(_first);
    final templates = _dayTemplatesOf(format, first.year);
    final draft = ChartSpan(firstDay: _first, lastDay: _last);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: SemanticsIds.chartTimeframeClose,
          onLeading: () => Navigator.of(context).pop(),
          title: l10n.chartTimeframe,
          scrolled: _hairline.scrolled,
          trailingInset: FormMetrics.headerActionInset,
          trailing: FormHeaderTextButton(
            label: l10n.eventDescriptionDone,
            identifier: SemanticsIds.chartTimeframeDone,
            onPressed: _done,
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                mainAxisSize: MainAxisSize.min,
                children: [
                  FormRowGroup(
                    children: [
                      ValueChangeHighlight(
                        value: _first,
                        child: FormPickerRow(
                          glyph: Icons.start_rounded,
                          label: l10n.fromDate,
                          value: format.format(first),
                          valueTemplates: templates,
                          onOpen: (row) => _pick(row, from: true),
                          dropsFocus: false,
                          identifier: SemanticsIds.chartTimeframeFrom,
                        ),
                      ),
                      ValueChangeHighlight(
                        value: _last,
                        child: FormPickerRow(
                          glyph: Icons.keyboard_tab_rounded,
                          label: l10n.toDate,
                          value: format.format(chartDateOfDay(_last)),
                          valueTemplates: templates,
                          onOpen: (row) => _pick(row, from: false),
                          dropsFocus: false,
                          identifier: SemanticsIds.chartTimeframeTo,
                        ),
                      ),
                    ],
                  ),
                  FormRowGroup(
                    trailingGap: false,
                    children: [
                      for (final shortcut in ChartShortcut.values)
                        FormCheckRow(
                          label: _shortcutLabel(l10n, shortcut),
                          exclusive: true,
                          checked: draft == _spanOf(shortcut),
                          onChanged: (_) => _apply(shortcut),
                          identifier: SemanticsIds.chartTimeframeShortcut(
                            shortcut,
                          ),
                        ),
                    ],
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
