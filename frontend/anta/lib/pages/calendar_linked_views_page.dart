import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/form_metrics.dart';
import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_link_plan.dart';
import '../models/calendar_view_links.dart';
import '../models/calendar_view_page.dart';
import '../services/settings_service.dart';
import '../utils/calendar_page_labels.dart';
import '../utils/custom_snackbar.dart';
import '../utils/settings_search.dart';
import '../widgets/calendar_link_sheet.dart';
import '../widgets/settings_section_list.dart';
import '../widgets/unified_app_bars.dart';

/// Settings → Calendar → Linked views (§10.2 of
/// `docs/calendar-linked-views-roadmap.md`): the links between the
/// calendar's pages, one row each, and Add link. A row opens the link sheet
/// to edit or remove its link; the page turns the sheet's answer into the
/// new links and stores them as one link edit, which keeps what every page
/// shows but by the Start-with pick (D19, D10).
///
/// What the page draws is always what is stored: after every write it reads
/// the links again, so a write that fails or cannot be planned leaves the
/// rows as they were, with a message.
class CalendarLinkedViewsPage extends StatefulWidget {
  /// Handed to the link sheet, which awaits it as it opens; a seam for a
  /// widget test under the fake clock, which must not open the database.
  final Future<void> Function() categoriesReady;

  const CalendarLinkedViewsPage({
    super.key,
    this.categoriesReady = CalendarLinkSheet.awaitCategories,
  });

  @override
  State<CalendarLinkedViewsPage> createState() =>
      _CalendarLinkedViewsPageState();
}

class _CalendarLinkedViewsPageState extends State<CalendarLinkedViewsPage> {
  SettingsService? _settings;
  bool _isLoading = true;
  CalendarViewLinks _links = CalendarViewLinks.none;
  CalendarLinkFilters? _filters;
  bool _hapticFeedback = true;

  /// Held from a row's tap until the write it leads to has been read back,
  /// so a second tap cannot open a sheet over a stale copy of the links.
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    final settings = _settings ?? await SettingsService.getInstance();
    final loaded = await settings.getCalendarLinkSettings();
    if (!mounted) return;
    setState(() {
      _settings = settings;
      _links = loaded.links;
      _filters = loaded.filters;
      _hapticFeedback = loaded.hapticFeedback;
      _isLoading = false;
    });
  }

  void _onHapticFeedback() {
    if (_hapticFeedback) {
      HapticFeedback.lightImpact();
    }
  }

  /// Opens the sheet for [link], or for a new link, and stores its answer.
  Future<void> _open(CalendarViewLink? link) async {
    final settings = _settings;
    final filters = _filters;
    if (_busy || settings == null || filters == null) return;
    _busy = true;
    _onHapticFeedback();
    try {
      final result = await CalendarLinkSheet.show(
        context,
        links: _links,
        filters: filters,
        initial: link,
        categoriesReady: widget.categoriesReady,
      );
      if (result == null || !mounted) return;
      final (next, startWith) = switch (result) {
        CalendarLinkSaved(:final link, :final startWith) => (
          _links.withLink(link),
          startWith,
        ),
        CalendarLinkRemoved(:final link) => (
          _links.without(link.first, link.second),
          null,
        ),
      };
      await _store(settings, next, startWith);
    } finally {
      _busy = false;
    }
  }

  /// One link edit; a changed Calendar filter goes to the app-wide bloc
  /// (§4.6), as the Report's filter-group writes send theirs, so an open
  /// calendar draws it without reading the setting again. A read-back that
  /// throws keeps the rows on screen and says so, as a failed write does.
  Future<void> _store(
    SettingsService settings,
    CalendarViewLinks next,
    CalendarViewPage? startWith,
  ) async {
    final calendar = context.read<CalendarBloc>();
    final message = AppLocalizations.of(context)!.linkedViewsSaveFailed;
    CalendarLinkPlan? plan;
    try {
      plan = await settings.setCalendarViewLinks(next, startWith: startWith);
    } catch (_) {
      plan = null;
    }
    if (plan?.grid case final grid?) {
      calendar.add(ChangeCalendarFilters(filters: grid));
    }
    if (plan != null) _onHapticFeedback();
    var failed = plan == null;
    try {
      await _loadSettings();
    } catch (_) {
      failed = true;
    }
    if (failed && mounted) CustomSnackbar.showError(context, message);
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    return Scaffold(
      backgroundColor: colorScheme.pageGround,
      appBar: SettingsAppBar(
        title: l10n.linkedViewsTitle,
        identifier: SemanticsIds.settingsBarLinkedViews,
      ),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : SettingsSectionList(
                query: SettingsQuery.empty,
                sections: [_buildSection(colorScheme, l10n)],
              ),
      ),
    );
  }

  SettingsSectionData _buildSection(
    ColorScheme colorScheme,
    AppLocalizations l10n,
  ) {
    return SettingsSectionData(
      icon: Icons.link_rounded,
      title: l10n.linkedViewsSection,
      intro: Padding(
        padding: FormMetrics.settingsRowPadding.copyWith(
          bottom: FormMetrics.settingsRowVerticalPadding,
        ),
        child: Text(l10n.linkedViewsIntro),
      ),
      entries: [
        for (final link in _links.links) _linkEntry(link, colorScheme, l10n),
        _addEntry(colorScheme, l10n),
      ],
    );
  }

  SettingsEntry _linkEntry(
    CalendarViewLink link,
    ColorScheme colorScheme,
    AppLocalizations l10n,
  ) {
    return SettingsEntry(
      title: CalendarPageLabels.pageNames(l10n, [link.first, link.second]),
      description: CalendarPageLabels.partsLabel(l10n, link),
      identifier: SemanticsIds.linkedViewsLink(
        '${link.first.name}-${link.second.name}',
      ),
      builder: (context, title, description) => ListTile(
        leading: Icon(Icons.link_rounded, color: colorScheme.primary),
        title: title,
        subtitle: description,
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => _open(link),
      ),
    );
  }

  /// Add link, disabled once every pair is linked (I), its reason drawn at
  /// full strength: the kit's description would follow the tile's grey.
  SettingsEntry _addEntry(ColorScheme colorScheme, AppLocalizations l10n) {
    final enabled = _links.links.length < CalendarViewLinks.maxLinks;
    return SettingsEntry(
      title: l10n.linkedViewsAdd,
      titleStyle: TextStyle(
        color: enabled ? colorScheme.primary : null,
        fontWeight: FontWeight.w500,
      ),
      identifier: SemanticsIds.linkedViewsAdd,
      builder: (context, title, description) => ListTile(
        enabled: enabled,
        leading: Icon(
          Icons.add_rounded,
          color: enabled ? colorScheme.primary : null,
        ),
        title: title,
        subtitle: enabled
            ? null
            : Text(
                l10n.linkedViewsAllLinked,
                style: settingsCaptionStyle.copyWith(
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
        onTap: () => _open(null),
      ),
    );
  }
}
