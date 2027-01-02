import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../constants/app_constants.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_icons.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_category.dart';
import '../models/calendar_event.dart' show kFallbackCategoryId;
import '../models/category_delete_impact.dart';
import '../services/category_service.dart';
import '../services/share_service.dart';
import '../utils/custom_snackbar.dart';
import '../utils/own_route.dart';
import '../utils/share_copy.dart';
import '../utils/waited_write.dart';
import 'category_picker_sheet.dart';
import 'event_avatar.dart';
import 'form_rows.dart';
import 'overlay_snackbar.dart';
import 'value_change_highlight.dart';

/// The delete of a custom category as one decision the user can read whole
/// before taking it (decision C1 of `docs/calendar-categories-roadmap.md`):
/// ✕ · Delete category · Delete, the category with what it holds, where its
/// events and templates go, and what else the delete changes.
///
/// A sub-sheet, so unguarded: ✕, back, the barrier and a drag leave with
/// `null` and write nothing. Delete writes **inside the sheet before the
/// pop**, the category editor's shape, and pops what
/// [CategoryService.deleteCategory] answered — `true` only when the DAO
/// really tombstoned the row, so the page's "Category deleted" never reports
/// a delete a pull already made, or one that never happened.
class CategoryDeleteSheet extends StatefulWidget {
  /// The custom category to delete; a built-in never reaches here (its menu
  /// item is disabled, and the service refuses one anyway).
  final CalendarCategory category;

  /// What the delete would touch, read by [show] before the route opens.
  final CategoryDeleteImpact impact;

  /// Whether this phone shares, and with whom: while paired, the
  /// consequences say first what the partner gains or loses through the
  /// move (`docs/cloud-share-surfaces-roadmap.md` §6.5).
  final ShareAvailability share;

  const CategoryDeleteSheet({
    super.key,
    required this.category,
    required this.impact,
    this.share = const ShareNotPaired(),
  });

  /// Reads the counts first — milliseconds — and only then opens, so the
  /// sheet draws complete on its first frame: a caption landing later grew
  /// the row under the title and moved ✕, Delete and the Move row under the
  /// finger. A failed read opens nothing and says so on the page, which is
  /// still on top: a database that cannot count the rows would not delete
  /// them either.
  static Future<bool?> show(
    BuildContext context, {
    required CalendarCategory category,
    ShareAvailability share = const ShareNotPaired(),
  }) async {
    final l10n = AppLocalizations.of(context)!;
    final CategoryDeleteImpact impact;
    try {
      final service = await CategoryService.getInstance();
      impact = await service.deleteImpact(category.id);
    } catch (e, st) {
      debugPrint('[CategoryDeleteSheet] impact unavailable: $e\n$st');
      if (context.mounted) {
        CustomSnackbar.showError(context, l10n.categoryChangeFailed);
      }
      return null;
    }
    if (!context.mounted) return null;
    return showFormSheet<bool>(
      context,
      kind: FormSheetKind.subSheet,
      // The Move row grows when a longer target wraps under its label, set
      // while the picker's route is still leaving.
      builder: (_) => FormSheetSemanticsRefresh(
        child: CategoryDeleteSheet(
          category: category,
          impact: impact,
          share: share,
        ),
      ),
    );
  }

  @override
  State<CategoryDeleteSheet> createState() => _CategoryDeleteSheetState();
}

class _CategoryDeleteSheetState extends State<CategoryDeleteSheet> {
  final FormHeaderHairline _hairline = FormHeaderHairline();

  /// Where the events and templates go; Other until the user picks.
  String _target = kFallbackCategoryId;

  /// While Delete's write runs, ✕ is disabled and the `PopScope` refuses the
  /// barrier and system back, so the sheet pops what the DAO answered and
  /// nothing else. A route drag in that window — the cascade takes some
  /// 50 ms — still closes it with `null`; the write lands all the same and
  /// the page re-reads on the external-change signal, so it is accepted
  /// rather than fought with a drag gate.
  bool _deleting = false;

  @override
  void dispose() {
    _hairline.dispose();
    super.dispose();
  }

  Future<void> _pickTarget(BuildContext anchor) async {
    final picked = await CategoryPickerSheet.pickSingle(
      context,
      anchor: anchor,
      selectedId: _target,
      exclude: {widget.category.id},
    );
    if (picked == null || !mounted) return;
    setState(() => _target = picked);
  }

  Future<void> _delete() async {
    if (_deleting) return;
    setState(() => _deleting = true);
    try {
      // The panel cannot be left while this runs, and ⌘Q would leave it.
      final deleted = await waitedForByQuit(
        CategoryService.getInstance().then(
          (service) =>
              service.deleteCategory(widget.category.id, reassignTo: _target),
        ),
      );
      if (!mounted) return;
      leaveOwnRoute(context, deleted);
    } catch (e, st) {
      debugPrint('[CategoryDeleteSheet] Delete failed: $e\n$st');
      if (!mounted) return;
      setState(() => _deleting = false);
      // In the overlay, not the page's `Scaffold`, which draws under this
      // sheet: the sheet stays, so the user can try again or leave.
      OverlaySnackbar.show(
        context,
        AppLocalizations.of(context)!.categoryChangeFailed,
        duration: AppConstants.snackbarErrorDuration,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colorScheme = Theme.of(context).colorScheme;
    // The larger of the keyboard inset and the system's bottom inset pads the
    // scroll view, never the whole body (`sheet_bottom_clearance_test.dart`).
    final clearance = math.max(
      MediaQuery.viewInsetsOf(context).bottom,
      MediaQuery.viewPaddingOf(context).bottom,
    );
    final impact = widget.impact;
    final category = widget.category;
    final name = CalendarCategories.labelOf(category, l10n);
    // The categories page's rule, decided by the text scale and never by the
    // name: at large text the glyph replaces the avatar, and the 18 dp it
    // frees keeps a one-word built-in name whole at 2.0 on a small phone.
    final scaler = MediaQuery.textScalerOf(context);
    final compact =
        scaler.scale(RowMetrics.titleFontSize) / RowMetrics.titleFontSize >=
        RowMetrics.compactLeadingTextScale;
    final icon = CalendarIcons.forKey(category.iconKey) ?? Icons.event_rounded;
    return PopScope(
      canPop: !_deleting,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FormSheetHandle(),
          FormSheetHeader(
            leadingIcon: Icons.close_rounded,
            leadingTooltip: l10n.cancel,
            leadingIdentifier: SemanticsIds.categoryDeleteClose,
            onLeading: _deleting ? null : () => Navigator.of(context).pop(),
            title: l10n.deleteCategory,
            // "Delete category" is cut at 2.0 in every language beside ✕ and
            // Delete; stacked, it reads whole.
            stackTitleAtLargeText: true,
            scrolled: _hairline.scrolled,
            trailingInset: FormMetrics.headerActionInset,
            trailing: _underWay(
              FormHeaderTextButton(
                label: l10n.delete,
                identifier: SemanticsIds.categoryDeleteConfirm,
                color: colorScheme.error,
                onPressed: _deleting ? null : _delete,
              ),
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
                  children: [
                    FormRowGroup(
                      trailingGap: false,
                      children: [
                        FormReadTitleRow(
                          leading: compact
                              ? Icon(
                                  icon,
                                  size: RowMetrics.glyphSize,
                                  color: category.color,
                                )
                              : EventAvatar(icon: icon, color: category.color),
                          leadingSize: compact
                              ? FormMetrics.glyphSize
                              : FormMetrics.rowLeadingSize,
                          title: name,
                          caption: _impactCaption(l10n, impact),
                        ),
                        // The picker closes itself on a pick, so the row it
                        // wrote to is read back with a flash.
                        ValueChangeHighlight(
                          value: _target,
                          child: FormPickerRow(
                            glyph: Icons.drive_file_move_rounded,
                            label: l10n.categoryDeleteMoveTo,
                            value: CalendarCategories.labelOf(
                              CalendarCategories.resolve(_target),
                              l10n,
                            ),
                            identifier: SemanticsIds.categoryDeleteTarget,
                            // Nothing to move is said by disabling the row in
                            // place, never by hiding it.
                            enabled:
                                impact.events + impact.templates > 0 &&
                                !_deleting,
                            onOpen: _pickTarget,
                            dropsFocus: false,
                          ),
                        ),
                      ],
                    ),
                    // Sized for all three sentences, and for the share
                    // sentence of every target that could be picked, so the
                    // caption keeps its height whatever the counts and the
                    // pick say.
                    FormCaptionSlot(
                      candidates: [
                        _consequences(
                          l10n,
                          name,
                          templates: true,
                          alerts: true,
                        ),
                        for (final share in _shareSentences(l10n))
                          _consequences(
                            l10n,
                            name,
                            templates: true,
                            alerts: true,
                            share: share,
                          ),
                      ],
                      child: _consequences(
                        l10n,
                        name,
                        templates: impact.templates > 0,
                        alerts: impact.alerts > 0,
                        share: _shareSentence(
                          l10n,
                          CalendarCategories.resolve(_target),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// [button] with the write's progress in its word's place while that is
  /// under way, on the Mac alone: a panel that takes neither ✕ nor Escape has
  /// to say why, where a phone's write is over before its sheet could be left.
  Widget _underWay(Widget button) {
    if (!MacLayout.active) return button;
    return Stack(
      alignment: Alignment.center,
      children: [
        Opacity(
          opacity: _deleting ? 0 : 1,
          alwaysIncludeSemantics: true,
          child: button,
        ),
        if (_deleting)
          SizedBox.square(
            dimension: FormMetrics.rowBusyIndicatorSize,
            child: const CircularProgressIndicator(
              strokeWidth: FormMetrics.rowBusyIndicatorStroke,
            ),
          ),
      ],
    );
  }

  /// "n events · m alerts · k templates": the events always, zero reading
  /// "No events"; the alerts and templates only when there are some. Each
  /// segment's words are held together by the no-break spaces the strings
  /// carry, and the space before each dot is one too, so a wrapped line
  /// never starts with the dot (the categories page's caption).
  static String _impactCaption(
    AppLocalizations l10n,
    CategoryDeleteImpact impact,
  ) {
    return [
      l10n.categoryEventCount(impact.events),
      if (impact.alerts > 0) l10n.categoryDeleteImpactAlerts(impact.alerts),
      if (impact.templates > 0)
        l10n.categoryDeleteImpactTemplates(impact.templates),
    ].join(' · ');
  }

  /// The events whose share the move decides: an event marked on its own
  /// stays shared whatever category it lands in, so it neither stops nor
  /// starts being seen.
  int get _changing => widget.impact.events - widget.impact.markedEvents;

  /// What the partner gains or loses when the events move to [target], or
  /// null when no share changes hands: not paired, nothing to move, neither
  /// category shared, or every event shared on its own.
  String? _shareSentence(AppLocalizations l10n, CalendarCategory target) {
    final partner = _partner(l10n);
    if (partner == null) return null;
    final into = CalendarCategories.labelOf(target, l10n);
    if (widget.category.sharedByMe && target.sharedByMe) {
      return l10n.shareDeleteImpactStays(into);
    }
    if (_changing == 0) return null;
    if (widget.category.sharedByMe) {
      return ShareCopy.sentence(
        l10n.shareDeleteImpactStops(partner, _changing),
      );
    }
    return target.sharedByMe
        ? ShareCopy.sentence(
            l10n.shareDeleteImpactStarts(partner, _changing, into),
          )
        : null;
  }

  /// The partner's name while a move could change what they see; null when
  /// not paired or when there is nothing to move.
  String? _partner(AppLocalizations l10n) {
    final audience = widget.share.audience;
    if (audience == null || widget.impact.events == 0) return null;
    return ShareCopy.partnerName(l10n, audience.displayName);
  }

  /// Every share sentence a pick could raise, for the caption slot: a
  /// private target's and each shared target's. None while no share could
  /// change hands, so a sheet with no sharing involved is today's.
  List<String> _shareSentences(AppLocalizations l10n) {
    final partner = _partner(l10n);
    if (partner == null) return const [];
    return [
      if (widget.category.sharedByMe && _changing > 0)
        ShareCopy.sentence(l10n.shareDeleteImpactStops(partner, _changing)),
      for (final target in CalendarCategories.all)
        if (!target.fromPartner &&
            target.id != widget.category.id &&
            target.sharedByMe)
          ?_shareSentence(l10n, target),
    ];
  }

  /// The share sentence first, then templates, then alerts, then the views:
  /// the middle two only when the category has some, the last always. The
  /// share strings carry no full stop of their own; each runs on into the
  /// next sentence here, so it takes one.
  static Widget _consequences(
    AppLocalizations l10n,
    String name, {
    required bool templates,
    required bool alerts,
    String? share,
  }) {
    return FormCaption(
      text: [
        if (share != null) '$share.',
        if (templates) l10n.categoryDeleteTemplatesMove,
        if (alerts) l10n.categoryDeleteAlertsRemoved,
        l10n.categoryDeleteConsequences(name),
      ].join(' '),
      padding: FormMetrics.groupCaptionPadding,
    );
  }
}
