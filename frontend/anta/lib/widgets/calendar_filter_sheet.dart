import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../constants/calendar_categories.dart';
import '../constants/event_priorities.dart';
import '../constants/fasting_calendar.dart';
import '../constants/row_metrics.dart';
import '../constants/saved_list_name.dart';
import '../constants/semantics_ids.dart';
import '../constants/settings_keys.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_category.dart';
import '../models/calendar_event.dart';
import '../models/calendar_filter_preset.dart';
import '../models/calendar_filter_scope.dart';
import '../models/calendar_grid_filters.dart';
import '../models/partner_look.dart';
import '../models/upcoming_agenda_filters.dart';
import '../services/filter_preset_service.dart';
import '../services/folder_search_service.dart' show normalizeForSearch;
import '../utils/calendar_filter_summary.dart';
import '../utils/custom_snackbar.dart';
import 'app_dialogs.dart';
import 'category_picker_sheet.dart';
import 'filter_check_list_sheet.dart';
import 'filter_preset_sheet.dart';
import 'form_rows.dart';
import 'overlay_snackbar.dart';

/// Bottom-sheet that narrows the grid — by category, priority, recurrence,
/// time of day and the boolean traits — and switches the day annotations.
/// How the grid is *looked at* (month, two weeks, a week) is not a filter and
/// lives in the title's view menu.
///
/// A two-level summary in the editor's grouped-row language (the 2026-09-27
/// redesign, `docs/calendar-filters-redesign-roadmap.md`): a *set* is a
/// picker row that reads its value back and opens a check-list sub-sheet, a
/// three-way choice is a menu row, a boolean is a switch row. Twelve rows —
/// eight in the Overview's scope, which builds no Also show — so the top
/// level never scrolls on a phone and every row says what it is set to.
///
/// Edits a **local draft** and returns it on Apply (or `null` when dismissed),
/// mirroring `AgendaFiltersSheet`: a live-applying sheet would re-filter the
/// event list and repaint 42 cells behind the sheet on every tap. No discard
/// guard: the sheet holds no typed text, and the draft costs a tap to redo.
///
/// The label and icon of every axis come from [CalendarFilterSummary], never
/// from a second switch here, so this sheet, the summary chip that undoes a
/// filter and a saved preset's subtitle can never name the same thing
/// differently.
class CalendarFilterSheet extends StatefulWidget {
  final CalendarGridFilters initialFilters;

  /// The calendar guide's demos filter throwaway events: the saved filters
  /// are the owner's list, so the Saved filters section (its chips, the Saved
  /// filter row, Update and Save as new) is left out, and the category
  /// picker opens without its Create row. Apply still returns the draft.
  final bool sandbox;

  /// The page the sheet filters. The Overview has its own switches for the
  /// day layers, so there the Also show group is not built and the draft
  /// comes back with its layers and panel switch as they went in; the saved
  /// filters follow [CalendarFilterScope]'s rules.
  final CalendarFilterScope scope;

  /// The page's look for a partner's events, handed to the category
  /// picker's "From {name}" group so its avatars match the grid's.
  final PartnerLook partnerLook;

  /// The saved filters, resolved by [show] before the route opens so the
  /// first frame already holds the chips and nothing moves while the sheet
  /// slides in. Null when they were not ready in time, and the sheet loads
  /// them itself; never read in a sandbox.
  final FilterPresetService? presets;

  /// How many runs of saved-filter chips the sheet draws — the page's
  /// `CalendarAppearance.savedFilterChipRows`, handed in so the sheet reads
  /// no setting of its own; 0 draws no chips.
  final int chipRows;

  /// Where the sheet resolves the saved filters; a suite swaps in a load
  /// that fails or never lands.
  @visibleForTesting
  static Future<FilterPresetService> Function() presetService =
      FilterPresetService.getInstance;

  const CalendarFilterSheet({
    super.key,
    required this.initialFilters,
    this.sandbox = false,
    this.scope = CalendarFilterScope.calendar,
    this.partnerLook = const PartnerLook(),
    this.presets,
    this.chipRows = SettingsKeys.defaultCalendarSavedFilterChipRows,
  }) : assert(!sandbox || scope == CalendarFilterScope.calendar);

  /// The sub-sheet shape: as tall as its content, clamped at the editor's
  /// height, the route's own drag. [anchor] and [side] are [showFormSheet]'s.
  static Future<CalendarGridFilters?> show(
    BuildContext context, {
    BuildContext? anchor,
    FormPopoverSide side = FormPopoverSide.beside,
    required CalendarGridFilters filters,
    bool sandbox = false,
    CalendarFilterScope scope = CalendarFilterScope.calendar,
    PartnerLook partnerLook = const PartnerLook(),
    int chipRows = SettingsKeys.defaultCalendarSavedFilterChipRows,
  }) async {
    assert(!sandbox || scope == CalendarFilterScope.calendar);
    // Nothing in a sandbox reads the presets, so the service is never opened.
    // A bounded wait: the page's sheet guard is held across it, and a load
    // that stalls must cost the chips their first frame, not the sheet.
    FilterPresetService? presets;
    if (!sandbox) {
      try {
        presets = await presetService().timeout(
          AppConstants.filterPresetOpenWait,
        );
      } on TimeoutException {
        debugPrint('[CalendarFilterSheet] Presets not ready; loading late');
      } catch (e) {
        debugPrint('[CalendarFilterSheet] Preset load failed: $e');
      }
      if (!context.mounted) return null;
    }
    return showFormSheet<CalendarGridFilters>(
      context,
      kind: FormSheetKind.subSheet,
      anchor: anchor,
      side: side,
      // A sub-sheet opened while this one is still sliding in, or while its
      // presets are still loading, covers it before it has settled.
      builder: (_) => FormSheetSemanticsRefresh(
        child: CalendarFilterSheet(
          initialFilters: filters,
          sandbox: sandbox,
          scope: scope,
          partnerLook: partnerLook,
          presets: presets,
          chipRows: chipRows,
        ),
      ),
    );
  }

  @override
  State<CalendarFilterSheet> createState() => _CalendarFilterSheetState();
}

/// One of the seven "Only show" traits: its id on the check-list sheet, the
/// facet icon and label the chip strip shows for it, and the flag it reads
/// and writes.
class _Trait {
  final String id;
  final IconData icon;
  final String label;
  final bool Function(CalendarGridFilters filters) isSet;
  final CalendarGridFilters Function(CalendarGridFilters filters, bool value)
  write;

  const _Trait({
    required this.id,
    required this.icon,
    required this.label,
    required this.isSet,
    required this.write,
  });
}

class _CalendarFilterSheetState extends State<CalendarFilterSheet> {
  late CalendarGridFilters _draft;

  /// Read afresh in every build, never copied out: the row's name, the
  /// Update and Save as new rows and the chips all ask it about the draft in
  /// that build, so a list that changed underneath (a sync, the saved
  /// filters' sub-sheet) can never show a selected chip beside a row that
  /// reads None.
  FilterPresetService? _presets;

  /// The base: the saved filter this sheet's Update writes into, by id — the
  /// one the filters matched when the sheet opened, then whichever one is
  /// picked here (a chip, the list, a Save as new). An edit off it keeps it,
  /// which is the point: the matching row reads None once the draft moves,
  /// and Update still knows what it started from. Never persisted or handed
  /// out — a sheet opened later on filters that match nothing has no base —
  /// and resolved against the live list in every build, so a preset deleted
  /// or renamed under the sheet reads as such.
  String? _baseId;

  /// What the base is matched against once a late preset load lands: the
  /// filters the sheet opened with, or a pick from the list made before it
  /// did. Null once the base has been decided — a chip, a save, a Reset,
  /// "No filter" — so the load cannot overwrite that choice.
  CalendarGridFilters? _baseToMatch;

  /// Guards the sheet's own sub-routes — the four sub-sheets and the save
  /// dialog — against a double tap pushing two identical copies, which reads
  /// as a sheet that will not close, and Update's write against a double tap
  /// writing twice. One flag for all: they are never nested.
  bool _subRouteOpen = false;

  /// The body's scroll position feeds the header's hairline (a form sheet's
  /// rule): a notifier, never `setState`, so a scroll frame rebuilds a 1 px
  /// line and not the sheet.
  final ScrollController _bodyScroll = ScrollController();
  final ValueNotifier<bool> _headerScrolled = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _draft = widget.initialFilters;
    _presets = widget.presets;
    if (_presets case final service?) {
      _baseId = _matchId(service, widget.initialFilters);
    } else {
      _baseToMatch = widget.initialFilters;
    }
    _bodyScroll.addListener(_onBodyScroll);
    if (_presets == null && !widget.sandbox) _loadPresets();
  }

  @override
  void dispose() {
    _bodyScroll.removeListener(_onBodyScroll);
    _bodyScroll.dispose();
    _headerScrolled.dispose();
    super.dispose();
  }

  void _onBodyScroll() {
    final scrolled = _bodyScroll.hasClients && _bodyScroll.offset > 0;
    if (_headerScrolled.value != scrolled) _headerScrolled.value = scrolled;
  }

  /// The late path, when [CalendarFilterSheet.show] did not have the saved
  /// filters in time: tolerated when it fails, since the sheet's whole job
  /// is editing filters, and a preset table that would not open only costs
  /// the chips, the Saved filter row its name, Update and Save as new.
  ///
  /// The base is matched against [_baseToMatch], never the draft: an edit
  /// made while the load was pending is an edit off that base.
  Future<void> _loadPresets() async {
    try {
      final service = await CalendarFilterSheet.presetService();
      if (!mounted) return;
      setState(() {
        _presets = service;
        if (_baseToMatch case final filters?) {
          _chooseBase(_matchId(service, filters));
        }
      });
    } catch (e) {
      debugPrint('[CalendarFilterSheet] Preset load failed: $e');
    }
  }

  Set<String> get _hidden => _draft.hiddenCategoryIds;

  void _update(CalendarGridFilters next) => setState(() => _draft = next);

  /// Runs [open] unless a sub-route is already up.
  Future<void> _guarded(Future<void> Function() open) async {
    if (_subRouteOpen) return;
    _subRouteOpen = true;
    try {
      await open();
    } finally {
      _subRouteOpen = false;
    }
  }

  /// Saves the draft under a name the user confirms, pre-filled with a summary
  /// of what it filters.
  ///
  /// Saves the **draft**, not the applied filters: the user is looking at the
  /// draft, and making them Apply first before they could save it would be a
  /// step with no reason behind it.
  Future<void> _saveAsPreset() async {
    final service = _presets;
    if (service == null || !widget.scope.narrows(_draft)) return;
    final l10n = AppLocalizations.of(context)!;
    if (service.isFull) {
      _report(l10n.filterPresetLimitReached(FilterPresetService.maxPresets));
      return;
    }
    // The lens, never the draft whole: a saved filter that carried the day
    // panel's preference would rewrite it on whoever applied the preset —
    // including a device on an older build, which pops `filters` as stored.
    // On the Overview, Also show at its defaults as well.
    final saving = widget.scope.stored(_draft);
    await _guarded(() async {
      // Both save paths warn on a duplicate name, or the warning would be a
      // property of which sheet you happened to save from.
      final existing = {
        for (final preset in service.presets) normalizeForSearch(preset.name),
      };
      final name = (await AppDialogs.textInput(
        context,
        title: l10n.filterPresetSave,
        labelText: l10n.filterPresetName,
        initialValue: CalendarFilterSummary.suggestName(saving, l10n),
        maxLength: kSavedListNameMaxLength,
        selectAll: true,
        allowEmpty: false,
        warningFor: (text) => savedListNameWarning(text, existing, l10n),
        fieldIdentifier: SemanticsIds.filterPresetName,
        confirmIdentifier: SemanticsIds.filterPresetNameSave,
      ))?.trim();
      if (name == null || !mounted) return;
      final saved = await service.create(name: name, filters: saving);
      if (!mounted) return;
      if (saved == null) {
        _report(l10n.filterPresetLimitReached(FilterPresetService.maxPresets));
        return;
      }
      // The list grew: the build reads the row's name and the chips off it,
      // and the next Update writes into what was just saved.
      setState(() => _chooseBase(saved.id));
      _report(l10n.filterPresetSaved(saved.name));
    });
  }

  void _chooseBase(String? id) {
    _baseId = id;
    _baseToMatch = null;
  }

  /// The saved filter that stands for [filters] as a base: none for no
  /// filter, even where a stored preset decodes as empty (a blob this build
  /// cannot read) — there is nothing to update it with that it is not.
  String? _matchId(FilterPresetService service, CalendarGridFilters filters) =>
      widget.scope.narrows(filters)
      ? service.matchingIn(widget.scope, filters)?.id
      : null;

  /// [_baseId] in the live list; null once it was deleted there.
  CalendarFilterPreset? _resolveBase() {
    final id = _baseId;
    if (id == null) return null;
    for (final preset in _presets?.presets ?? const <CalendarFilterPreset>[]) {
      if (preset.id == id) return preset;
    }
    return null;
  }

  /// Writes the draft's lens into [base] — the list's "Update to current
  /// filter" without the trip through it — and keeps the sheet open with
  /// its draft: the grid changes only on Apply. Its bar's Undo is
  /// [_undoUpdate].
  Future<void> _updateBase(CalendarFilterPreset base) => _guarded(() async {
    final service = _presets;
    if (service == null) return;
    // The lens, as Save as new stores it (see [_saveAsPreset]); on the
    // Overview over the base's own Also show, which it never drew.
    await service.update(
      base.copyWith(filters: widget.scope.updated(base.filters, _draft)),
    );
    if (!mounted) return;
    setState(() {});
    final l10n = AppLocalizations.of(context)!;
    // An action bar, raised above this route: `CustomSnackbar` records it,
    // so a share notice waits instead of taking the Undo down.
    CustomSnackbar.showWithAction(
      context,
      message: l10n.filterPresetUpdated(base.name),
      actionLabel: l10n.undo,
      actionIdentifier: SemanticsIds.snackbarUndo,
      overSheet: true,
      onAction: () =>
          unawaited(_undoUpdate(service, base.id, base.filters.lens)),
    );
  });

  /// Puts [filters] back onto the saved filter [id] as it stands at the
  /// Undo, never the preset as it was at the tap: since then it may have
  /// been renamed, moved or deleted, and writing the old row whole would
  /// undo those too — a deleted one would come back, past the cap. A row
  /// that is gone, or a database switched since [service] wrote, takes
  /// nothing. It may land after the sheet has gone, so it rebuilds only a
  /// sheet still standing, and it fails silently: the bar that asked is
  /// already down.
  Future<void> _undoUpdate(
    FilterPresetService service,
    String id,
    CalendarGridFilters filters,
  ) async {
    try {
      if (!identical(await FilterPresetService.getInstance(), service)) return;
      final live = service.presets.where((preset) => preset.id == id);
      if (live.isEmpty) return;
      await service.update(live.first.copyWith(filters: filters));
      if (mounted) setState(() {});
    } catch (e) {
      debugPrint('[CalendarFilterSheet] Undo of an update failed: $e');
    }
  }

  /// In the overlay, not the page's `Scaffold`: this sheet is a route above
  /// that page, and a bar raised there is drawn under the sheet.
  void _report(String message) {
    if (!mounted) return;
    OverlaySnackbar.show(
      context,
      message,
      duration: AppConstants.snackbarDuration,
    );
  }

  /// Clears every filter but leaves the panel preference alone
  /// ([CalendarGridFilters.cleared]): it hides nothing, it hands the day
  /// panel its whole day back, and leaves no base to update. The sheet stays
  /// open. On the Overview the layers stay as they came in too.
  void _reset() => setState(() {
    _draft = widget.scope.cleared(_draft);
    _chooseBase(null);
  });

  /// Opens the saved filters over the draft. A pick — a preset, or "No
  /// filter" — replaces the draft and becomes the base (none for "No
  /// filter"); a dismissal changes nothing but what the rows and the chips
  /// read, rebuilt because the list may have been renamed or pruned while
  /// the sheet was up.
  Future<void> _openPresets(BuildContext anchor) => _guarded(() async {
    final picked = await FilterPresetSheet.show(
      context,
      anchor: anchor,
      current: _draft,
      scope: widget.scope,
    );
    if (!mounted) return;
    if (picked != null) {
      setState(() {
        _draft = picked;
        // The list pops the filters, not the preset: the first saved filter
        // over them stands for it, as the Saved filter row names it. Before
        // a late load has landed, the load matches the pick.
        final service = _presets;
        if (service != null || !widget.scope.narrows(picked)) {
          _chooseBase(service == null ? null : _matchId(service, picked));
        } else {
          _baseId = null;
          _baseToMatch = picked;
        }
      });
      return;
    }
    setState(() {});
  });

  /// Whether the draft is [preset]'s filter — each chip asks for itself, so
  /// two presets saved over the same filter both read as selected. Lens
  /// against lens, as [FilterPresetService.matching] compares; on the
  /// Overview the narrowing axes alone, and never while the draft narrows
  /// nothing, so a preset that narrows nothing is never drawn selected (T).
  bool _isDraft(CalendarFilterPreset preset) {
    final scope = widget.scope;
    return scope.compared(preset.filters) == scope.compared(_draft) &&
        (scope == CalendarFilterScope.calendar || scope.narrows(_draft));
  }

  /// A chip fills the draft as a pick in the list does, becomes the base,
  /// and Apply still confirms. A selected chip leaves the draft alone — it
  /// is that preset already — and only becomes the base, so the chip tapped
  /// last is what Update names, as a pick in the list would be.
  ///
  /// On the Overview a preset that narrows nothing clears the draft's
  /// narrowing and leaves no base, as the same pick from the list does:
  /// Update would otherwise name it and, after a narrowing edit, write
  /// narrowing into a saved filter that only sets the Calendar's layers.
  void _pickChip(CalendarFilterPreset preset) {
    if (_isDraft(preset)) {
      setState(() => _chooseBase(preset.id));
      return;
    }
    final scope = widget.scope;
    setState(() {
      _draft = scope.applied(preset.filters, _draft);
      _chooseBase(
        scope == CalendarFilterScope.calendar || scope.narrows(preset.filters)
            ? preset.id
            : null,
      );
    });
  }

  /// The first [count] presets in their saved order — as many as
  /// [_chipLayout] fitted into the setting's runs. A draft matching one
  /// further down takes the last slot, so a matching draft always shows its
  /// chip selected and a preset saved from here appears at once.
  List<CalendarFilterPreset> _chipPresets(
    CalendarFilterPreset? match,
    int count,
  ) {
    final all = _presets?.presets ?? const <CalendarFilterPreset>[];
    final shown = all.take(count).toList();
    if (match != null && !shown.any((preset) => preset.id == match.id)) {
      shown.last = match;
    }
    return shown;
  }

  /// "No filter", then the saved filters, as one `Wrap` under one width
  /// read: the row's own `Wrap` hands its one child the run's whole width,
  /// and how many presets fit is decided from that width, never before it.
  /// "No filter" is the list's own first row and the Reset row's act, one
  /// tap where the saved filters are. Each chip is clamped to an equal share
  /// of [FormMetrics.savedFilterChipsPerRunMin], and the row keeps the height
  /// [_chipLayout] reserved whichever preset holds the last slot — a later
  /// preset matching the draft takes it, and a row that went from one run to
  /// two would move every row below it by a run under the finger.
  ///
  /// The clamp is for a person's names. On the Mac "No filter", the app's own
  /// words, has the width they need: at a zoom of 2.0 half of its narrow window
  /// cuts them. The phone cuts them there too; its gate is the owner's to lift.
  Widget _savedChips(CalendarFilterPreset? match, AppLocalizations l10n) {
    const perRun = FormMetrics.savedFilterChipsPerRunMin;
    return FormChipRow(
      indented: false,
      chips: [
        LayoutBuilder(
          builder: (context, constraints) {
            // Floored, so two clamped chips and their gap never round past
            // the run onto a second one.
            final clamp =
                ((constraints.maxWidth -
                            FormMetrics.chipSpacing * (perRun - 1)) /
                        perRun)
                    .floorToDouble();
            final noneClamp = MacLayout.active ? constraints.maxWidth : clamp;
            final (:count, :runs, :runHeight) = _chipLayout(
              context,
              constraints.maxWidth,
              clamp,
              noneClamp,
              l10n.filterPresetNone,
            );
            final chips = _chipPresets(match, count);
            final row = ConstrainedBox(
              constraints: BoxConstraints(minHeight: runs * runHeight),
              child: Wrap(
                spacing: FormMetrics.chipSpacing,
                runSpacing: 0,
                children: [
                  ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: noneClamp),
                    child: FormChip(
                      label: l10n.filterPresetNone,
                      selected: !widget.scope.narrows(_draft),
                      singleLine: true,
                      identifier: SemanticsIds.filterSavedChipNone,
                      onTap: _reset,
                    ),
                  ),
                  for (final (index, preset) in chips.indexed)
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: clamp),
                      child: FormChip(
                        label: preset.name,
                        selected: _isDraft(preset),
                        singleLine: true,
                        identifier: SemanticsIds.filterSavedChip(index),
                        onTap: () => _pickChip(preset),
                      ),
                    ),
                ],
              ),
            );
            if (!MacLayout.active) return row;
            // The chips stand as far apart as their targets make them, and as
            // far from the group's edge and the divider with what that leaves.
            return Padding(
              padding: EdgeInsets.symmetric(
                vertical:
                    FormMetrics.chipSpacing -
                    (FormMetrics.chipTapTarget - FormMetrics.chipHeight) / 2,
              ),
              child: row,
            );
          },
        ),
      ],
    );
  }

  /// What [_chipLayout] last measured, and the inputs it measured with: the
  /// sheet rebuilds on every draft edit, the presets list rarely changes.
  Object? _chipLayoutKey;
  ({int count, int runs, double runHeight})? _chipLayoutMemo;

  /// How many presets the chip row shows after "No filter", the runs it
  /// reserves and the height of one, each chip laid out as [FormChip] draws
  /// its label (the ground `Material`'s `bodyMedium` under the chip's own
  /// size and weight) and clamped to [clamp], "No filter" to [noneClamp].
  ///
  /// When every preset fits in [CalendarFilterSheet.chipRows] runs, all of
  /// them show at the runs they take. Otherwise the count is the largest
  /// whose layout — the presets before the last slot as they stand, the
  /// last slot as wide as the widest preset that can take it — still fits,
  /// and the row reserves that layout's runs, so a match moving into the
  /// last slot never adds a run. At least one preset shows: two half-run chips
  /// fit one run, and where a wider "No filter" leaves no half the preset has a
  /// run of its own, over the one that was asked for.
  ({int count, int runs, double runHeight}) _chipLayout(
    BuildContext context,
    double maxWidth,
    double clamp,
    double noneClamp,
    String noneLabel,
  ) {
    final all = _presets?.presets ?? const <CalendarFilterPreset>[];
    final rows = widget.chipRows;
    final style = Theme.of(context).textTheme.bodyMedium!.merge(
      TextStyle(
        fontSize: FormMetrics.chipFontSize,
        fontWeight: FontWeight.w500,
      ),
    );
    final scaler = MediaQuery.textScalerOf(context);
    final key = (all, maxWidth, style, scaler, rows, noneLabel);
    final memo = _chipLayoutMemo;
    if (memo != null && _chipLayoutKey == key) return memo;
    final painter = TextPainter(
      textDirection: Directionality.of(context),
      textScaler: scaler,
      maxLines: 1,
    );
    double widthOf(String label, double clamp) {
      painter
        ..text = TextSpan(text: label, style: style)
        ..layout();
      return math.min(
        clamp,
        painter.width.ceilToDouble() + FormMetrics.chipPadding.horizontal,
      );
    }

    int runsOf(Iterable<double> widths) {
      var runs = 1;
      var used = 0.0;
      for (final width in widths) {
        if (used > 0 && used + FormMetrics.chipSpacing + width > maxWidth) {
          runs++;
          used = width;
        } else {
          used += (used > 0 ? FormMetrics.chipSpacing : 0) + width;
        }
      }
      return runs;
    }

    final none = widthOf(noneLabel, noneClamp);
    final widths = [for (final preset in all) widthOf(preset.name, clamp)];
    var count = widths.length;
    var runs = runsOf([none, ...widths]);
    if (runs > rows && widths.isNotEmpty) {
      // The widest preset from each index on: any of them can take a last
      // slot there.
      final widest = List<double>.of(widths);
      for (var i = widest.length - 2; i >= 0; i--) {
        widest[i] = math.max(widest[i], widest[i + 1]);
      }
      count = 1;
      runs = runsOf([none, widest.first]);
      // The runs only grow with the count, so the first that does not fit
      // ends the walk.
      for (var k = 2; k < widths.length; k++) {
        final next = runsOf([none, ...widths.take(k - 1), widest[k - 1]]);
        if (next > rows) break;
        count = k;
        runs = next;
      }
    }
    // A chip is its 32 dp body in a 48 dp target until its label's line is
    // taller than both (`FormChip`), so a run is the tallest of the three.
    final runHeight = math.max(
      FormMetrics.chipTapTarget,
      math.max(FormMetrics.chipHeight, painter.height),
    );
    painter.dispose();
    _chipLayoutKey = key;
    return _chipLayoutMemo = (count: count, runs: runs, runHeight: runHeight);
  }

  /// Opens the multi-select picker over the categories currently shown.
  ///
  /// The sheet is semantics-free — a set in, a set out — and this side is a
  /// **denylist**, so the caller inverts: what comes back is what should be
  /// visible, and everything else is hidden. `pickMulti` deliberately does
  /// not collapse an empty result to `null`, because selecting nothing here
  /// means "hide every category", which is a real state.
  ///
  /// An answer that ticks every listed row — the picker's Select all, or every
  /// row by hand — **empties the denylist outright, archived denials
  /// included.** The picker never lists a denied archived category (a hidden
  /// category reaches it only inside a selection, and a denied one is not
  /// selected), so subtracting the answer from the offered set would strand
  /// that denial where no row could ever clear it: the row would keep
  /// reading a count with nothing left to un-tick. Restoring an archived
  /// category's events is exactly what "show everything" means — its events
  /// already render on the grid in their own colour, since hiding a category
  /// archives it rather than filtering it — and nothing here touches
  /// `is_hidden`. Select none un-ticks the listed rows, the picker's own rule.
  ///
  /// An empty picker (every category archived) has no listed row to tick, so
  /// its Done is no such answer and the archived denials stay.
  ///
  /// A partner's shown categories are listed and denied like this person's
  /// (share surfaces §6.10) — the ones the picker was **handed**, never a
  /// re-read: a category that arrives while it is open was never offered,
  /// and an answer that could not tick it must not deny it. A partner's id
  /// that has since left the list (unshared, or hidden on the Sharing page)
  /// drops out of the denylist the next time it is rebuilt, the path a
  /// deleted category of this person's already takes.
  Future<void> _pickCategories(BuildContext anchor) => _guarded(() async {
    final partner = _partner;
    final picked = await CategoryPickerSheet.pickMulti(
      context,
      anchor: anchor,
      selected: {
        for (final c in [
          ...CalendarCategories.visiblePlus(_hidden),
          ...partner,
        ])
          if (!_hidden.contains(c.id)) c.id,
      },
      sandbox: widget.sandbox,
      partner: partner,
      partnerLook: widget.partnerLook,
    );
    if (picked == null || !mounted) return;
    // Read again after the picker returns, never from the build that opened
    // it: a category created inside the picker is visible now, and an answer
    // that omits it must deny it.
    final listed = [...CalendarCategories.visible, ...partner];
    final everyListedRow =
        listed.isNotEmpty && listed.every((c) => picked.contains(c.id));
    _update(
      _draft.copyWith(
        hiddenCategoryIds: everyListedRow
            ? const {}
            : {
                for (final c in [
                  ...CalendarCategories.visiblePlus(_hidden),
                  ...partner,
                ])
                  if (!picked.contains(c.id)) c.id,
              },
      ),
    );
  });

  /// A partner's shown categories, offered after this person's; none in a
  /// sandbox, whose demo events are never a partner's.
  List<CalendarCategory> get _partner =>
      widget.sandbox ? const [] : CalendarCategories.partnerShown;

  Future<void> _pickPriorities(
    BuildContext anchor,
    AppLocalizations l10n,
  ) => _guarded(() async {
    final picked = await FilterCheckListSheet.show(
      context,
      anchor: anchor,
      title: l10n.upcomingPriority,
      items: [
        // Ascending: P1 (highest) leads, since lower numbers rank higher.
        for (var p = kMinEventPriority; p <= kMaxEventPriority; p++)
          FilterCheckItem(
            id: '$p',
            icon: EventPriorities.iconFor(p),
            label: EventPriorities.labelOf(p, l10n),
            identifier: SemanticsIds.filterListRow('priority-$p'),
          ),
      ],
      selected: {for (final p in _draft.priorities) '$p'},
    );
    if (picked == null || !mounted) return;
    _update(
      _draft.copyWith(priorities: {for (final id in picked) ?int.tryParse(id)}),
    );
  });

  Future<void> _pickTraits(
    BuildContext anchor,
    AppLocalizations l10n,
  ) => _guarded(() async {
    final traits = _traitsOf(l10n);
    final picked = await FilterCheckListSheet.show(
      context,
      anchor: anchor,
      title: l10n.calendarFilterOnlyShow,
      items: [
        for (final trait in traits)
          FilterCheckItem(
            id: trait.id,
            icon: trait.icon,
            label: trait.label,
            identifier: SemanticsIds.filterListRow(trait.id),
          ),
      ],
      selected: {
        for (final trait in traits)
          if (trait.isSet(_draft)) trait.id,
      },
    );
    if (picked == null || !mounted) return;
    var next = _draft;
    for (final trait in traits) {
      next = trait.write(next, picked.contains(trait.id));
    }
    _update(next);
  });

  /// The narrowing traits, in the order they are most likely to be reached
  /// for. "Not ended" sits last because it is the one that subtracts rather
  /// than selects. The chip strip keeps its own order through `facetsOf`.
  static List<_Trait> _traitsOf(AppLocalizations l10n) => [
    _Trait(
      id: 'tracked',
      icon: CalendarFilterSummary.trackedIcon,
      label: l10n.calendarFilterTracked,
      isSet: (f) => f.trackedOnly,
      write: (f, v) => f.copyWith(trackedOnly: v),
    ),
    _Trait(
      id: 'missed',
      icon: CalendarFilterSummary.missedIcon,
      label: l10n.eventPresenceMissed,
      isSet: (f) => f.missedOnly,
      write: (f, v) => f.copyWith(missedOnly: v),
    ),
    _Trait(
      id: 'linked-note',
      icon: CalendarFilterSummary.linkedNoteIcon,
      label: l10n.eventLinkedNote,
      isSet: (f) => f.linkedNotesOnly,
      write: (f, v) => f.copyWith(linkedNotesOnly: v),
    ),
    _Trait(
      id: 'money',
      icon: CalendarFilterSummary.moneyIcon,
      label: l10n.calendarFilterWithMoney,
      isSet: (f) => f.moneyOnly,
      write: (f, v) => f.copyWith(moneyOnly: v),
    ),
    _Trait(
      id: 'description',
      icon: CalendarFilterSummary.descriptionIcon,
      label: l10n.calendarFilterWithDescription,
      isSet: (f) => f.withDescriptionOnly,
      write: (f, v) => f.copyWith(withDescriptionOnly: v),
    ),
    _Trait(
      id: 'counted',
      icon: CalendarFilterSummary.countedIcon,
      label: l10n.calendarFilterCounted,
      isSet: (f) => f.countedOnly,
      write: (f, v) => f.copyWith(countedOnly: v),
    ),
    _Trait(
      id: 'not-ended',
      icon: CalendarFilterSummary.hideEndedIcon,
      label: l10n.calendarFilterHideEnded,
      isSet: (f) => f.hideEnded,
      write: (f, v) => f.copyWith(hideEnded: v),
    ),
  ];

  /// "All", the shown categories by name, or "No categories" — counted over
  /// the offered catalog, a partner's shown ones included, so a stale id
  /// left by a deleted category or one a partner stopped sharing cannot make
  /// the row lie.
  String _categoriesValue(
    AppLocalizations l10n,
    List<CalendarCategory> categories,
  ) {
    if (_hidden.isEmpty) return l10n.calendarFilterCategoriesAll;
    final shown = [
      for (final c in categories)
        if (!_hidden.contains(c.id)) CalendarCategories.labelOf(c, l10n),
    ];
    if (shown.isEmpty) return l10n.calendarFilterNoCategories;
    return CalendarFilterSummary.namesReadBack(shown, l10n);
  }

  String _priorityValue(AppLocalizations l10n) {
    if (_draft.priorities.isEmpty) return l10n.upcomingPriorityAny;
    final ascending = _draft.priorities.toList()..sort();
    return CalendarFilterSummary.namesReadBack([
      for (final p in ascending) EventPriorities.labelOf(p, l10n),
    ], l10n);
  }

  String _traitsValue(AppLocalizations l10n) {
    final names = [
      for (final trait in _traitsOf(l10n))
        if (trait.isSet(_draft)) trait.label,
    ];
    if (names.isEmpty) return l10n.calendarFilterOnlyShowAny;
    return CalendarFilterSummary.namesReadBack(names, l10n);
  }

  void _apply() {
    final draft = _draft.copyWith(
      hiddenCategoryIds: Set.unmodifiable(_hidden),
      priorities: Set.unmodifiable(_draft.priorities),
    );
    Navigator.of(context).pop(switch (widget.scope) {
      CalendarFilterScope.calendar => draft,
      // Every path here already keeps them; this is the guarantee that an
      // axis the sheet does not draw comes back as it went in.
      CalendarFilterScope.overview => widget.initialFilters.withNarrowingAxesOf(
        draft,
      ),
    });
  }

  @override
  Widget build(BuildContext context) => FormPopoverName(
    title: AppLocalizations.of(context)!.calendarFiltersTitle,
    child: FormPopoverDraft(
      primaryAction: () => _apply,
      isClean: () => _draft == widget.initialFilters,
      child: _buildSheet(context),
    ),
  );

  Widget _buildSheet(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    // The larger of the keyboard inset and the system's bottom inset pads the
    // scroll view, never the whole body — the clearance rule every calendar
    // sheet follows (`sheet_bottom_clearance_test.dart`).
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    // Hidden categories leave every choosing surface, but a denylist already
    // holding an archived id must still offer it or the user cannot un-hide
    // what they can no longer see.
    final mine = CalendarCategories.visiblePlus(_hidden);
    final partner = _partner;
    final categories = partner.isEmpty ? mine : [...mine, ...partner];
    // One read for the row's name, the two rows under it and the chips (see
    // [_presets]).
    final scope = widget.scope;
    final narrows = scope.narrows(_draft);
    final match = _presets?.matchingIn(scope, _draft);
    final savedName = match?.name;
    // A lone "No filter" chip would be the Reset row twice.
    final showChips =
        widget.chipRows > 0 && (_presets?.presets.isNotEmpty ?? false);
    final base = _resolveBase();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FormSheetHandle(),
        FormSheetHeader(
          leadingIcon: Icons.close_rounded,
          leadingTooltip: l10n.cancel,
          leadingIdentifier: SemanticsIds.filterClose,
          onLeading: () => Navigator.of(context).pop(),
          title: l10n.calendarFiltersTitle,
          scrolled: _headerScrolled,
          trailingInset: FormMetrics.headerActionInset,
          // Always enabled: a no-op Apply pops the unchanged draft.
          trailing: FormHeaderTextButton(
            label: l10n.apply,
            identifier: SemanticsIds.filterApply,
            onPressed: _apply,
          ),
        ),
        Flexible(
          child: Semantics(
            identifier: SemanticsIds.filterSheet,
            child: SingleChildScrollView(
              controller: _bodyScroll,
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
                  if (!widget.sandbox) ...[
                    FormSectionLabel(text: l10n.filterPresetsTitle),
                    FormRowGroup(
                      children: [
                        if (showChips) _savedChips(match, l10n),
                        // The row names the saved filter the draft matches —
                        // by lens, in the Overview's scope by narrowing axes —
                        // and opens the list. Under it, the two ways to keep
                        // a change, labelled rather than an icon and dimmed
                        // rather than hidden, so nothing below moves as the
                        // draft does.
                        // Update's label carries a name, so it holds one
                        // line (but on the Mac, whose window is narrower, may
                        // take two while it carries none); Save as new's words
                        // never change, so its height cannot either. This row's
                        // value is a name until the first change makes it None:
                        // one line, placed by None, so the two rows under it do
                        // not move as they enable.
                        FormPickerRow(
                          glyph: Icons.bookmark_border_rounded,
                          label: l10n.calendarFilterSavedFilter,
                          value: savedName ?? l10n.calendarFilterSavedNone,
                          valueSingleLine: true,
                          valueTemplates: [l10n.calendarFilterSavedNone],
                          identifier: SemanticsIds.filterSavedFilter,
                          onOpen: _openPresets,
                          dropsFocus: false,
                        ),
                        FormActionRow(
                          glyph: Icons.sync_rounded,
                          label: base == null
                              ? l10n.filterPresetUpdateSaved
                              : l10n.filterPresetUpdateNamed(base.name),
                          identifier: SemanticsIds.filterUpdateSaved,
                          singleLine: !MacLayout.active || base != null,
                          onTap:
                              base == null ||
                                  !narrows ||
                                  scope.compared(_draft) ==
                                      scope.compared(base.filters)
                              ? null
                              : () => _updateBase(base),
                        ),
                        FormActionRow(
                          glyph: Icons.bookmark_add_outlined,
                          label: l10n.filterPresetSaveAsNew,
                          identifier: SemanticsIds.filterSave,
                          onTap:
                              _presets == null || !narrows || savedName != null
                              ? null
                              : _saveAsPreset,
                        ),
                      ],
                    ),
                  ],
                  FormSectionLabel(text: l10n.calendarFilterSectionEvents),
                  FormRowGroup(
                    children: [
                      FormPickerRow(
                        glyph: Icons.category_rounded,
                        label: l10n.calendarCategories,
                        value: _categoriesValue(l10n, categories),
                        identifier: SemanticsIds.filterCategories,
                        onOpen: _pickCategories,
                        dropsFocus: false,
                      ),
                      FormPickerRow(
                        glyph: Icons.flag_outlined,
                        label: l10n.upcomingPriority,
                        value: _priorityValue(l10n),
                        identifier: SemanticsIds.filterPriority,
                        onOpen: (anchor) => _pickPriorities(anchor, l10n),
                        dropsFocus: false,
                      ),
                      FormMenuRow<AgendaEventType>(
                        glyph: Icons.repeat_rounded,
                        label: l10n.calendarFilterRepeat,
                        value: CalendarFilterSummary.eventTypeLabel(
                          l10n,
                          _draft.eventType,
                        ),
                        selected: _draft.eventType,
                        menuWidth: FormMetrics.menuWidth,
                        identifier: SemanticsIds.filterRepeat,
                        items: [
                          for (final (type, id) in const [
                            (AgendaEventType.all, SemanticsIds.filterRepeatAll),
                            (
                              AgendaEventType.recurring,
                              SemanticsIds.filterRepeatRecurring,
                            ),
                            (
                              AgendaEventType.oneTime,
                              SemanticsIds.filterRepeatOneTime,
                            ),
                          ])
                            FormMenuItem(
                              value: type,
                              label: CalendarFilterSummary.eventTypeLabel(
                                l10n,
                                type,
                              ),
                              icon: CalendarFilterSummary.eventTypeIcon(type),
                              identifier: id,
                            ),
                        ],
                        onSelected: (type) =>
                            _update(_draft.copyWith(eventType: type)),
                      ),
                      FormMenuRow<CalendarEventTiming>(
                        glyph: Icons.schedule_outlined,
                        label: l10n.calendarFilterTiming,
                        value: CalendarFilterSummary.timingLabel(
                          l10n,
                          _draft.timing,
                        ),
                        selected: _draft.timing,
                        menuWidth: FormMetrics.menuWidth,
                        identifier: SemanticsIds.filterTime,
                        items: [
                          for (final timing in CalendarEventTiming.values)
                            FormMenuItem(
                              value: timing,
                              label: CalendarFilterSummary.timingLabel(
                                l10n,
                                timing,
                              ),
                              icon: CalendarFilterSummary.timingIcon(timing),
                              identifier: _timingId(timing),
                            ),
                        ],
                        onSelected: (timing) =>
                            _update(_draft.copyWith(timing: timing)),
                      ),
                      FormPickerRow(
                        glyph: Icons.tune_rounded,
                        label: l10n.calendarFilterOnlyShow,
                        value: _traitsValue(l10n),
                        identifier: SemanticsIds.filterOnlyShow,
                        onOpen: (anchor) => _pickTraits(anchor, l10n),
                        dropsFocus: false,
                      ),
                    ],
                  ),
                  // The day annotations — not event filters. Each is **on** by
                  // default and composes a provider out of the bar/tint/summary
                  // resolvers when switched off, clearing the annotation from
                  // the grid and the day panel together. The panel switch is
                  // the one control here that *widens*. Not on the Overview,
                  // which has its own layer switches; the Events group's
                  // trailing gap then stands above Reset.
                  if (scope == CalendarFilterScope.calendar) ...[
                    FormSectionLabel(text: l10n.calendarFilterSectionAlsoShow),
                    FormRowGroup(
                      children: [
                        FormSwitchRow(
                          glyph: CalendarFilterSummary.holidayIcon,
                          label: l10n.upcomingShowHolidays,
                          value: _draft.showHolidays,
                          identifier: SemanticsIds.filterHolidays,
                          onChanged: (v) =>
                              _update(_draft.copyWith(showHolidays: v)),
                        ),
                        // Fasting is inert until a tradition is configured —
                        // the same gate the agenda sheet uses. Disabled with its
                        // stored value rather than omitted: a row that appears
                        // between two openings moves everything under it.
                        FormSwitchRow(
                          glyph: CalendarFilterSummary.fastingIcon,
                          label: l10n.upcomingShowFasting,
                          value: _draft.showFasting,
                          identifier: SemanticsIds.filterFasting,
                          onChanged: FastingCalendar.isEnabled
                              ? (v) => _update(_draft.copyWith(showFasting: v))
                              : null,
                        ),
                        FormSwitchRow(
                          glyph: CalendarFilterSummary.moneyIcon,
                          label: l10n.calendarFilterMoneyLayer,
                          value: _draft.showMoney,
                          identifier: SemanticsIds.filterMoney,
                          onChanged: (v) =>
                              _update(_draft.copyWith(showMoney: v)),
                        ),
                        FormSwitchRow(
                          glyph: Icons.view_day_outlined,
                          label: l10n.calendarFilterPanelShowsAll,
                          value: _draft.panelShowsAll,
                          identifier: SemanticsIds.filterPanelAll,
                          onChanged: (v) =>
                              _update(_draft.copyWith(panelShowsAll: v)),
                        ),
                      ],
                    ),
                  ],
                  FormRowGroup(
                    trailingGap: false,
                    children: [
                      FormActionRow(
                        glyph: Icons.restart_alt_rounded,
                        label: l10n.calendarFilterReset,
                        identifier: SemanticsIds.filterReset,
                        onTap: narrows ? _reset : null,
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

  static String _timingId(CalendarEventTiming timing) => switch (timing) {
    CalendarEventTiming.all => SemanticsIds.filterTimeAll,
    CalendarEventTiming.timed => SemanticsIds.filterTimeTimed,
    CalendarEventTiming.allDay => SemanticsIds.filterTimeAllDay,
  };
}
