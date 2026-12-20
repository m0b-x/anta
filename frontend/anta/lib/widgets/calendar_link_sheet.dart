import 'dart:math' as math;

import 'package:flutter/foundation.dart' show setEquals;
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
import '../utils/calendar_page_labels.dart';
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

  /// Asked for as the sheet opens, and Save held until it settles, so a
  /// plan that converts a category list has the catalogue to convert over
  /// (§4.6). A seam: a widget test under the fake clock hands in one that
  /// never opens the database.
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

  @override
  State<CalendarLinkSheet> createState() => _CalendarLinkSheetState();
}

/// The pages and the parts as the sheet opened, for the leave guard.
typedef _Start = ({Set<CalendarViewPage> pages, bool filters, bool period});

class _CalendarLinkSheetState extends State<CalendarLinkSheet> {
  final FormHeaderHairline _hairline = FormHeaderHairline();

  /// The ticked pages; an edited link's two, fixed.
  late Set<CalendarViewPage> _pages;

  /// The wish, kept while Checks holds Filters off, so unticking Checks
  /// brings it back.
  late bool _filters;
  late bool _period;

  /// The page of the side picked under Start with; none until a pick, which
  /// leaves the planner's preset (M). Cleared by every change of the pages
  /// or the parts: a pick answers the question those asked, and a new
  /// question starts on its preset.
  CalendarViewPage? _pick;

  late final _Start _start;

  /// Whether the catalogue the sheet asked for at its open has loaded or
  /// failed to. Save waits for it rather than awaiting it, so nothing can
  /// open or change between a tap and the pop.
  bool _settled = false;

  /// The draft planned, again after every change and once the catalogue is
  /// in — never in `build`. Null while the draft cannot be saved, shares no
  /// filter, or needs a conversion that has no answer.
  CalendarLinkPlan? _plan;

  /// The side the planner takes for this draft with no pick, the first page
  /// of it: a pick of that side leaves the draft as clean as no pick.
  CalendarViewPage? _preset;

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
    _start = (
      pages: Set.unmodifiable(_pages),
      filters: _filters,
      period: _period,
    );
    _replan();
    // A catalogue that cannot load leaves the plan as it stands and still
    // lets Save through: the write then answers null where it needs one,
    // and the page says so.
    widget.categoriesReady().then<void>(
      (_) {
        if (mounted) {
          setState(() {
            _settled = true;
            _replan();
          });
        }
      },
      onError: (Object _) {
        if (mounted) setState(() => _settled = true);
      },
    );
  }

  @override
  void dispose() {
    _hairline.dispose();
    super.dispose();
  }

  bool get _isDirty =>
      _filters != _start.filters ||
      _period != _start.period ||
      !setEquals(_pages, _start.pages) ||
      _plan?.startWith != _preset;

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

  CalendarLinkPlan? _planDraft(CalendarViewPage? startWith) {
    final link = _link;
    if (link == null || !link.filters) return null;
    return CalendarLinkEdit.plan(
      before: widget.links,
      after: widget.links.withLink(link),
      stored: widget.filters,
      startWith: startWith,
    );
  }

  /// [_plan] and [_preset] for the draft as it stands; a second plan only
  /// while a pick is held.
  void _replan() {
    final preset = _planDraft(null);
    _preset = preset?.startWith;
    _plan = _pick == null ? preset : _planDraft(_pick);
  }

  List<CalendarLinkSide> get _sides => _plan?.sides ?? const [];

  /// A change of the pages or the parts: Start with comes back on its
  /// preset, whatever was picked before.
  void _update(VoidCallback change) {
    setState(() {
      change();
      _pick = null;
      _replan();
    });
  }

  void _pickSide(CalendarViewPage page) {
    setState(() {
      _pick = page;
      _replan();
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

  /// Never through the guard, and never awaiting: enabled only once the
  /// catalogue has settled, it takes the link and its plan in the tap's
  /// turn and pops once. An edit that changed nothing hands back `null` (N).
  void _onSave() {
    final link = _link;
    if (link == null) return;
    if (link == widget.initial) {
      Navigator.of(context).pop();
      return;
    }
    final plan = _plan;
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
        CalendarPageLabels.pageNames(l10n, [link.first, link.second]),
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
                CalendarPageLabels.pageNames(l10n, all),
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
                CalendarPageLabels.pageLabel(l10n, ticked),
                CalendarPageLabels.pageNames(l10n, linked),
              );
      default:
        return l10n.linkSheetTwoPages;
    }
  }

  /// The most pages a pages caption lists. A page linked with every other
  /// is disabled while nothing is ticked, so it is never the ticked page;
  /// and the sheet opens for a new link only while a pair is unlinked, whose
  /// two pages are then linked with fewer than every other.
  static final int _mostListed = CalendarViewPage.values.length - 2;

  /// Every list of one to [most] pages of [pool], in [pool]'s order.
  static Iterable<List<CalendarViewPage>> _lists(
    List<CalendarViewPage> pool,
    int most,
  ) sync* {
    for (var mask = 1; mask < 1 << pool.length; mask++) {
      final list = [
        for (var i = 0; i < pool.length; i++)
          if (mask & (1 << i) != 0) pool[i],
      ];
      if (list.length <= most) yield list;
    }
  }

  /// Every pages caption a new link can show, and only those, so the slot
  /// keeps one height through every tick and is no taller than a draft
  /// needs.
  List<String> _pagesCaptionCandidates(AppLocalizations l10n) {
    const pages = CalendarViewPage.values;
    return [
      l10n.linkSheetPickTwo,
      l10n.linkSheetPickOne,
      l10n.linkSheetTwoPages,
      for (final list in _lists(pages, _mostListed))
        l10n.linkSheetLinkedWithAll(CalendarPageLabels.pageNames(l10n, list)),
      for (final page in pages)
        for (final list in _lists([
          for (final other in pages)
            if (other != page) other,
        ], _mostListed))
          l10n.linkSheetAlreadyLinked(
            CalendarPageLabels.pageLabel(l10n, page),
            CalendarPageLabels.pageNames(l10n, list),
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
    if (link == null) return _noPartReason(l10n);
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
              CalendarPageLabels.pageLabel(l10n, page),
              parts,
            ),
    ];
    final tail = joined.isEmpty
        ? l10n.linkSheetNoOtherPage
        : l10n.linkSheetAlsoJoins(joined.join(', '));
    return _hasChecks ? '${l10n.linkSheetChecksPeriodOnly} $tail' : tail;
  }

  /// Why two pages share nothing yet. With Checks a side, Filters cannot be
  /// ticked, so the words name the one part that can be.
  String _noPartReason(AppLocalizations l10n) =>
      _hasChecks ? l10n.linkSheetChecksPeriodOnly : l10n.linkSheetPickPart;

  /// Every share caption a draft can show, and only those. With Checks a
  /// side the link shares no filter, so every page it joins shares the
  /// period alone; without it, Checks can only join through a period.
  List<String> _shareCaptionCandidates(AppLocalizations l10n) {
    const pages = CalendarViewPage.values;
    const checks = CalendarViewPage.checks;
    final period = l10n.linkPartPeriodInline;
    final anyPart = [
      l10n.linkPartFiltersInline,
      period,
      l10n.linkPartsBothInline,
    ];
    final candidates = <String>{
      l10n.linkSheetBothWays,
      l10n.linkSheetPickPart,
      l10n.linkSheetChecksPeriodOnly,
    };
    for (var i = 0; i < pages.length; i++) {
      for (var j = i + 1; j < pages.length; j++) {
        final withChecks = pages[i] == checks || pages[j] == checks;
        final others = [
          for (final page in pages)
            if (page != pages[i] && page != pages[j]) page,
        ];
        List<String> partsOf(CalendarViewPage page) =>
            withChecks || page == checks ? [period] : anyPart;
        final tails = [
          l10n.linkSheetNoOtherPage,
          for (final list in _lists(others, others.length))
            for (final joined in _joinedLists(l10n, list, partsOf))
              l10n.linkSheetAlsoJoins(joined.join(', ')),
        ];
        for (final tail in tails) {
          candidates.add(
            withChecks ? '${l10n.linkSheetChecksPeriodOnly} $tail' : tail,
          );
        }
      }
    }
    return candidates.toList();
  }

  /// Every way [pages] can be named as joined pages, each with one of the
  /// parts [partsOf] allows it.
  static List<List<String>> _joinedLists(
    AppLocalizations l10n,
    List<CalendarViewPage> pages,
    List<String> Function(CalendarViewPage) partsOf,
  ) {
    var lists = <List<String>>[[]];
    for (final page in pages) {
      final label = CalendarPageLabels.pageLabel(l10n, page);
      lists = [
        for (final list in lists)
          for (final parts in partsOf(page))
            [...list, l10n.linkSheetJoinedPage(label, parts)],
      ];
    }
    return lists;
  }

  String? _saveHint(AppLocalizations l10n) => switch (_pages.length) {
    0 => l10n.linkSheetPickTwo,
    1 => l10n.linkSheetPickOne,
    _ => _hasPart ? null : _noPartReason(l10n),
  };

  // --- Start with ---------------------------------------------------------

  String _sideCaption(AppLocalizations l10n, CalendarLinkSide side) =>
      CalendarFilterSummary.describe(
        side.filters,
        l10n,
        empty: l10n.linkSheetNoFilters,
      );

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
                title: CalendarPageLabels.pageNames(l10n, [
                  initial.first,
                  initial.second,
                ]),
              ),
            ),
          ],
        ),
      ];
    }
    final caption = _pagesCaption(l10n);
    return [
      FormSectionLabel(text: l10n.linkSheetPages),
      FormRowGroup(
        trailingGap: false,
        children: [
          for (final page in CalendarViewPage.values)
            FormCheckRow(
              glyph: CalendarPageLabels.pageIcon(page),
              label: CalendarPageLabels.pageLabel(l10n, page),
              checked: _pages.contains(page),
              identifier: SemanticsIds.linkSheetPage(page.name),
              // Every state that disables a row is the one its caption
              // explains.
              semanticsHint: _pageDisabled(page) ? caption : null,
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
        text: caption,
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
              label: CalendarPageLabels.pageNames(l10n, side.pages),
              caption: _sideCaption(l10n, side),
              checked: side.pages.contains(taken),
              exclusive: true,
              identifier: SemanticsIds.linkSheetStartWith(
                side.pages.first.name,
              ),
              onChanged: (_) {
                if (side.pages.contains(taken)) return;
                _pickSide(side.pages.first);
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
              onPressed: _canSave && _settled ? _onSave : null,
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
                          semanticsHint: _hasChecks
                              ? l10n.linkSheetChecksPeriodOnly
                              : null,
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
