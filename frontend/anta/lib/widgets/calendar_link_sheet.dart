import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_link_plan.dart';
import '../models/calendar_view_links.dart';
import '../models/calendar_view_page.dart';
import '../services/category_service.dart';
import '../utils/calendar_filter_summary.dart';
import '../utils/calendar_link_edit.dart';
import 'app_dialogs.dart';
import 'automation_id.dart';
import 'form_rows.dart';

/// What the link sheet hands back; `null` when it was left, or an edited
/// link saved with nothing changed (N of
/// `docs/calendar-linked-views-roadmap.md`).
sealed class CalendarLinkSheetResult {
  const CalendarLinkSheetResult();
}

/// The link as the sheet left it, and the page whose side's filters the
/// joined pages start with — null where the sheet did not ask (D10).
final class CalendarLinkSaved extends CalendarLinkSheetResult {
  final CalendarViewLink link;
  final CalendarViewPage? startWith;

  const CalendarLinkSaved(this.link, {this.startWith});
}

/// The edited link is to go — already confirmed inside the sheet.
final class CalendarLinkRemoved extends CalendarLinkSheetResult {
  final CalendarViewLink link;

  const CalendarLinkRemoved(this.link);
}

/// The form for one link between two calendar pages (§10.3): the two pages
/// (read-only when editing), what they share, who else the link joins, and
/// whose filters the joined pages start with when theirs differ.
///
/// Writes nothing: the Linked views page stores the result through
/// `SettingsService.setCalendarViewLinks`. It plans the draft with the same
/// [CalendarLinkEdit.plan] that write runs, over the links and filters the
/// page read, so Start with is offered exactly when the write would take a
/// side.
class CalendarLinkSheet extends StatefulWidget {
  /// The links as stored when the page opened the sheet.
  final CalendarViewLinks links;

  /// Every stored filter the plan reads (`getCalendarLinkSettings`).
  final CalendarLinkFilters filters;

  /// The link to edit; null makes a new one.
  final CalendarViewLink? initial;

  /// Awaited as the sheet opens, so a plan that converts a category list
  /// has the catalogue to convert over (§4.6). A seam: a widget test under
  /// the fake clock hands in one that never opens the database.
  final Future<void> Function() categoriesReady;

  const CalendarLinkSheet({
    super.key,
    required this.links,
    required this.filters,
    this.initial,
    this.categoriesReady = awaitCategories,
  });

  /// The category service loaded, which publishes the catalogue the
  /// planner's conversions read.
  static Future<void> awaitCategories() => CategoryService.getInstance();

  static Future<CalendarLinkSheetResult?> show(
    BuildContext context, {
    required CalendarViewLinks links,
    required CalendarLinkFilters filters,
    CalendarViewLink? initial,
    Future<void> Function() categoriesReady = awaitCategories,
  }) {
    return showModalBottomSheet<CalendarLinkSheetResult>(
      context: context,
      isScrollControlled: true,
      showDragHandle: false,
      // The frame owns the drag (the route's own would pop past the guard)
      // and paints the ground and the radius itself.
      enableDrag: false,
      backgroundColor: Colors.transparent,
      elevation: 0,
      // Start with comes and goes with the draft, and Remove asks in a
      // dialog.
      builder: (_) => FormSheetSemanticsRefresh(
        child: FractionallySizedBox(
          heightFactor: FormMetrics.sheetHeightFactor,
          child: CalendarLinkSheet(
            links: links,
            filters: filters,
            initial: initial,
            categoriesReady: categoriesReady,
          ),
        ),
      ),
    );
  }

  /// A page's name, the one definition: the view menu's title and rows read
  /// it too, so a link never names a page otherwise than the menu does.
  static String pageLabel(AppLocalizations l10n, CalendarViewPage page) =>
      switch (page) {
        CalendarViewPage.calendar => l10n.calendar,
        CalendarViewPage.overview => l10n.calendarOverview,
        CalendarViewPage.report => l10n.reportTitle,
        CalendarViewPage.checks => l10n.calendarChecks,
      };

  /// A page's glyph, the one definition the view menu's rows read too.
  static IconData pageIcon(CalendarViewPage page) => switch (page) {
    CalendarViewPage.calendar => Icons.calendar_month_rounded,
    CalendarViewPage.overview => Icons.grid_view_rounded,
    CalendarViewPage.report => Icons.bar_chart_rounded,
    CalendarViewPage.checks => Icons.fact_check_rounded,
  };

  /// [pages] named in a line: one alone, the last two joined by `linkPair`
  /// and any before them by ", " — "Calendar, Overview and Report".
  static String pageNames(AppLocalizations l10n, List<CalendarViewPage> pages) {
    final names = [for (final page in pages) pageLabel(l10n, page)];
    if (names.length < 2) return names.join();
    final last = l10n.linkPair(names[names.length - 2], names.last);
    return [...names.take(names.length - 2), last].join(', ');
  }

  /// What a link shares, as a link row's second line.
  static String partsLabel(AppLocalizations l10n, CalendarViewLink link) =>
      link.filters && link.period
      ? l10n.linkPartsBoth
      : link.filters
      ? l10n.linkPartFilters
      : l10n.linkPartPeriod;

  @override
  State<CalendarLinkSheet> createState() => _CalendarLinkSheetState();
}

/// What the form edits, compared whole for the leave guard.
typedef _Draft = ({
  Set<CalendarViewPage> pages,
  bool filters,
  bool period,
  CalendarViewPage? pick,
});

class _CalendarLinkSheetState extends State<CalendarLinkSheet> {
  final FormHeaderHairline _hairline = FormHeaderHairline();

  /// The ticked pages; an edited link's two, fixed.
  late Set<CalendarViewPage> _pages;

  /// The wish, kept while Checks holds Filters off, so unticking Checks
  /// brings it back.
  late bool _filters;
  late bool _period;

  /// The page of the side last picked under Start with; none until a pick,
  /// which leaves the planner's preset (M).
  CalendarViewPage? _pick;

  late final _Draft _start;
  late final Future<void> _ready;

  /// The draft planned, again after every change and once the catalogue is
  /// in — never in `build`. Null while the draft cannot be saved, shares no
  /// filter, or needs a conversion that has no answer.
  CalendarLinkPlan? _plan;

  bool _leaving = false;

  bool get _isEditing => widget.initial != null;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial;
    _pages = initial == null ? {} : {initial.first, initial.second};
    // A new link starts sharing both (G).
    _filters = initial?.filters ?? true;
    _period = initial?.period ?? true;
    _start = _draft;
    _plan = _planDraft();
    // A catalogue that cannot load leaves the plan as it stands: the write
    // then answers null where it needs one, and the page says so.
    _ready = widget.categoriesReady().then<void>((_) {
      if (mounted) setState(() => _plan = _planDraft());
    }, onError: (Object _) {});
  }

  @override
  void dispose() {
    _hairline.dispose();
    super.dispose();
  }

  _Draft get _draft => (
    pages: Set.unmodifiable(_pages),
    filters: _filters,
    period: _period,
    pick: _pick,
  );

  bool get _isDirty {
    final draft = _draft;
    return draft.filters != _start.filters ||
        draft.period != _start.period ||
        draft.pick != _start.pick ||
        draft.pages.length != _start.pages.length ||
        !draft.pages.containsAll(_start.pages);
  }

  List<CalendarViewPage> get _ticked => [
    for (final page in CalendarViewPage.values)
      if (_pages.contains(page)) page,
  ];

  bool get _hasChecks => _pages.contains(CalendarViewPage.checks);

  /// Filters as saved: never with Checks, which has no filter (D5).
  bool get _sharesFilters => _filters && !_hasChecks;

  bool get _hasPart => _sharesFilters || _period;

  bool get _canSave => _pages.length == 2 && _hasPart;

  /// The link the draft saves, once two pages and a part are picked.
  CalendarViewLink? get _link {
    if (!_canSave) return null;
    final ticked = _ticked;
    return CalendarViewLink(
      ticked.first,
      ticked.last,
      filters: _sharesFilters,
      period: _period,
    );
  }

  CalendarLinkPlan? _planDraft() {
    final link = _link;
    if (link == null || !link.filters) return null;
    return CalendarLinkEdit.plan(
      before: widget.links,
      after: widget.links.withLink(link),
      stored: widget.filters,
      startWith: _pick,
    );
  }

  List<CalendarLinkSide> get _sides => _plan?.sides ?? const [];

  void _update(VoidCallback change) {
    setState(() {
      change();
      _plan = _planDraft();
    });
  }

  // --- Leaving and saving -------------------------------------------------

  /// Serves ✕, back, the system back gesture, the barrier and a dismissing
  /// drag.
  Future<void> _leave() async {
    if (_leaving) return;
    _leaving = true;
    try {
      final leave = !_isDirty || await AppDialogs.confirmDiscard(context);
      if (!leave || !mounted) return;
      Navigator.of(context).pop();
    } finally {
      _leaving = false;
    }
  }

  /// Never through the guard. Waits for the catalogue the sheet asked for
  /// at its open, so the write never plans without it; an edit that changed
  /// nothing hands back `null` (N).
  Future<void> _onSave() async {
    final link = _link;
    if (link == null) return;
    await _ready;
    if (!mounted) return;
    if (link == widget.initial) {
      Navigator.of(context).pop();
      return;
    }
    final plan = _planDraft();
    final asks = plan != null && plan.sides.isNotEmpty;
    Navigator.of(
      context,
    ).pop(CalendarLinkSaved(link, startWith: asks ? plan.startWith : null));
  }

  Future<void> _remove() async {
    final link = widget.initial;
    if (link == null) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final l10n = AppLocalizations.of(context)!;
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.linkRemoveConfirmTitle,
      content: l10n.linkRemoveConfirmBody(
        CalendarLinkSheet.pageNames(l10n, [link.first, link.second]),
      ),
      confirmText: l10n.remove,
      isDestructive: true,
      icon: Icons.link_off_rounded,
      confirmIdentifier: SemanticsIds.linkSheetRemoveConfirm,
    );
    if (!confirmed || !mounted) return;
    Navigator.of(context).pop(CalendarLinkRemoved(link));
  }

  // --- Pages --------------------------------------------------------------

  /// The pages linked with every other page already.
  List<CalendarViewPage> get _linkedWithAll => [
    for (final page in CalendarViewPage.values)
      if (CalendarViewPage.values.every(
        (other) => other == page || widget.links.linkOf(page, other) != null,
      ))
        page,
  ];

  /// Whether [page] cannot be ticked: two others are ticked, the one ticked
  /// is linked with it already, or with nothing ticked it is linked with
  /// every other page. A ticked row never is, so it can always be unticked.
  bool _pageDisabled(CalendarViewPage page) {
    if (_pages.contains(page)) return false;
    if (_pages.length >= 2) return true;
    if (_pages.length == 1) {
      return widget.links.linkOf(_pages.single, page) != null;
    }
    return _linkedWithAll.contains(page);
  }

  String _pagesCaption(AppLocalizations l10n) {
    switch (_pages.length) {
      case 0:
        final all = _linkedWithAll;
        return all.isEmpty
            ? l10n.linkSheetPickTwo
            : l10n.linkSheetLinkedWithAll(
                CalendarLinkSheet.pageNames(l10n, all),
              );
      case 1:
        final ticked = _pages.single;
        final linked = [
          for (final page in CalendarViewPage.values)
            if (page != ticked && widget.links.linkOf(ticked, page) != null)
              page,
        ];
        return linked.isEmpty
            ? l10n.linkSheetPickOne
            : l10n.linkSheetAlreadyLinked(
                CalendarLinkSheet.pageLabel(l10n, ticked),
                CalendarLinkSheet.pageNames(l10n, linked),
              );
      default:
        return l10n.linkSheetTwoPages;
    }
  }

  /// Every pages caption the locale can write, the longest lists included,
  /// so the slot never changes height with a tick.
  List<String> _pagesCaptionCandidates(AppLocalizations l10n) {
    const pages = CalendarViewPage.values;
    return [
      l10n.linkSheetPickTwo,
      l10n.linkSheetPickOne,
      l10n.linkSheetTwoPages,
      l10n.linkSheetLinkedWithAll(CalendarLinkSheet.pageNames(l10n, pages)),
      for (final page in pages)
        l10n.linkSheetAlreadyLinked(
          CalendarLinkSheet.pageLabel(l10n, page),
          CalendarLinkSheet.pageNames(l10n, [
            for (final other in pages)
              if (other != page) other,
          ]),
        ),
    ];
  }

  // --- Share --------------------------------------------------------------

  /// "Also joins …": every page outside the two that shares a part with
  /// them through the chain once the draft is saved (D16), with what it
  /// shares — a part the draft does not share joins nobody through it.
  String _shareCaption(AppLocalizations l10n) {
    if (_pages.length < 2) return l10n.linkSheetBothWays;
    final link = _link;
    if (link == null) return l10n.linkSheetPickPart;
    final after = widget.links.withLink(link);
    final filterGroup = link.filters
        ? after.filterGroupOf(link.first)
        : const <CalendarViewPage>{};
    final periodGroup = link.period
        ? after.periodGroupOf(link.first)
        : const <CalendarViewPage>{};
    final joined = [
      for (final page in CalendarViewPage.values)
        if (!link.joins(page))
          if (switch ((
                filterGroup.contains(page),
                periodGroup.contains(page),
              )) {
                (true, true) => l10n.linkPartsBothInline,
                (true, false) => l10n.linkPartFiltersInline,
                (false, true) => l10n.linkPartPeriodInline,
                (false, false) => null,
              }
              case final parts?)
            l10n.linkSheetJoinedPage(
              CalendarLinkSheet.pageLabel(l10n, page),
              parts,
            ),
    ];
    final tail = joined.isEmpty
        ? l10n.linkSheetNoOtherPage
        : l10n.linkSheetAlsoJoins(joined.join(', '));
    return _hasChecks ? '${l10n.linkSheetChecksPeriodOnly} $tail' : tail;
  }

  /// The share caption's longest lines: two other pages joined for both
  /// parts, after the Checks sentence — what the slot is sized to.
  List<String> _shareCaptionCandidates(AppLocalizations l10n) {
    const pages = CalendarViewPage.values;
    final both = l10n.linkPartsBothInline;
    final joins = [
      l10n.linkSheetNoOtherPage,
      for (var i = 0; i < pages.length; i++)
        for (var j = i + 1; j < pages.length; j++)
          l10n.linkSheetAlsoJoins(
            [
              l10n.linkSheetJoinedPage(
                CalendarLinkSheet.pageLabel(l10n, pages[i]),
                both,
              ),
              l10n.linkSheetJoinedPage(
                CalendarLinkSheet.pageLabel(l10n, pages[j]),
                both,
              ),
            ].join(', '),
          ),
    ];
    return [
      l10n.linkSheetBothWays,
      l10n.linkSheetPickPart,
      for (final join in joins) ...[
        join,
        '${l10n.linkSheetChecksPeriodOnly} $join',
      ],
    ];
  }

  String? _saveHint(AppLocalizations l10n) => switch (_pages.length) {
    0 => l10n.linkSheetPickTwo,
    1 => l10n.linkSheetPickOne,
    _ => _hasPart ? null : l10n.linkSheetPickPart,
  };

  // --- Start with ---------------------------------------------------------

  String _sideCaption(AppLocalizations l10n, CalendarLinkSide side) {
    final facets = CalendarFilterSummary.facetsOf(
      side.filters,
      l10n,
      named: true,
    );
    return facets.isEmpty
        ? l10n.linkSheetNoFilters
        : facets.map((facet) => facet.label).join(' · ');
  }

  // --- Building -----------------------------------------------------------

  Widget _caption({
    required String text,
    required List<String> candidates,
    required String identifier,
  }) {
    return FormCaptionSlot(
      candidates: [
        for (final candidate in candidates)
          FormCaption(
            text: candidate,
            padding: FormMetrics.groupCaptionPadding,
          ),
      ],
      child: Semantics(
        identifier: identifier,
        child: FormCaption(
          text: text,
          padding: FormMetrics.groupCaptionPadding,
        ),
      ),
    );
  }

  List<Widget> _pagesRows(AppLocalizations l10n) {
    final initial = widget.initial;
    if (initial != null) {
      return [
        FormRowGroup(
          children: [
            AutomationId(
              identifier: SemanticsIds.linkSheetPair,
              child: FormReadTitleRow(
                leading: const FormGlyph(icon: Icons.link_rounded),
                title: CalendarLinkSheet.pageNames(l10n, [
                  initial.first,
                  initial.second,
                ]),
              ),
            ),
          ],
        ),
      ];
    }
    return [
      FormSectionLabel(text: l10n.linkSheetPages),
      FormRowGroup(
        trailingGap: false,
        children: [
          for (final page in CalendarViewPage.values)
            FormCheckRow(
              glyph: CalendarLinkSheet.pageIcon(page),
              label: CalendarLinkSheet.pageLabel(l10n, page),
              checked: _pages.contains(page),
              identifier: SemanticsIds.linkSheetPage(page.name),
              onChanged: _pageDisabled(page)
                  ? null
                  : (on) => _update(() {
                      if (on) {
                        _pages.add(page);
                      } else {
                        _pages.remove(page);
                      }
                    }),
            ),
        ],
      ),
      _caption(
        text: _pagesCaption(l10n),
        candidates: _pagesCaptionCandidates(l10n),
        identifier: SemanticsIds.linkSheetPagesCaption,
      ),
      const SizedBox(height: RowMetrics.groupGap),
    ];
  }

  List<Widget> _startWithRows(AppLocalizations l10n) {
    final sides = _sides;
    if (sides.isEmpty) return const [];
    final taken = _plan?.startWith;
    return [
      const SizedBox(height: RowMetrics.groupGap),
      FormSectionLabel(text: l10n.linkSheetStartWith),
      FormRowGroup(
        trailingGap: false,
        children: [
          for (final side in sides)
            FormCheckRow(
              label: CalendarLinkSheet.pageNames(l10n, side.pages),
              caption: _sideCaption(l10n, side),
              checked: side.pages.contains(taken),
              exclusive: true,
              identifier: SemanticsIds.linkSheetStartWith(
                side.pages.first.name,
              ),
              onChanged: (_) {
                if (side.pages.contains(taken)) return;
                _update(() => _pick = side.pages.first);
              },
            ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // The larger of the keyboard inset and the system's bottom inset pads the
    // scroll view, never the whole body (`sheet_bottom_clearance_test.dart`).
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    return FormSheetFrame(
      onLeave: _leave,
      isClean: () => !_isDirty,
      onDismiss: () => Navigator.of(context).pop(),
      chrome: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FormSheetHandle(),
          FormSheetHeader(
            leadingIcon: Icons.close_rounded,
            leadingTooltip: l10n.cancel,
            leadingIdentifier: SemanticsIds.linkSheetClose,
            onLeading: _leave,
            title: _isEditing ? l10n.linkSheetEdit : l10n.linkSheetNew,
            scrolled: _hairline.scrolled,
            stackTitleAtLargeText: true,
            trailingInset: FormMetrics.headerActionInset,
            trailing: FormHeaderTextButton(
              label: l10n.save,
              identifier: SemanticsIds.linkSheetSave,
              semanticsHint: _saveHint(l10n),
              onPressed: _canSave ? _onSave : null,
            ),
          ),
        ],
      ),
      body: [
        Expanded(
          child: _hairline.watch(
            child: Semantics(
              identifier: SemanticsIds.linkSheetBody,
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  RowMetrics.groupInset,
                  FormMetrics.bodyTop,
                  RowMetrics.groupInset,
                  FormMetrics.bodyBottom + clearance,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ..._pagesRows(l10n),
                    FormSectionLabel(text: l10n.linkSheetShare),
                    FormRowGroup(
                      trailingGap: false,
                      children: [
                        FormCheckRow(
                          glyph: Icons.filter_alt_outlined,
                          label: l10n.linkPartFilters,
                          checked: _sharesFilters,
                          identifier: SemanticsIds.linkSheetShareFilters,
                          onChanged: _hasChecks
                              ? null
                              : (on) => _update(() => _filters = on),
                        ),
                        FormCheckRow(
                          glyph: Icons.date_range_outlined,
                          label: l10n.linkPartPeriod,
                          checked: _period,
                          identifier: SemanticsIds.linkSheetSharePeriod,
                          onChanged: (on) => _update(() => _period = on),
                        ),
                      ],
                    ),
                    _caption(
                      text: _shareCaption(l10n),
                      candidates: _shareCaptionCandidates(l10n),
                      identifier: SemanticsIds.linkSheetShareCaption,
                    ),
                    ..._startWithRows(l10n),
                    if (_isEditing) ...[
                      const SizedBox(height: RowMetrics.groupGap),
                      FormRowGroup(
                        trailingGap: false,
                        children: [
                          FormActionRow(
                            glyph: Icons.link_off_rounded,
                            label: l10n.linkSheetRemove,
                            destructive: true,
                            identifier: SemanticsIds.linkSheetRemove,
                            onTap: _remove,
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
