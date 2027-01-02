import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:material_ui/material_ui.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/calendar/calendar_bloc.dart';
import '../bloc/share/share_bloc.dart';
import '../constants/app_bar_metrics.dart';
import '../constants/app_colors.dart';
import '../constants/app_constants.dart';
import '../constants/app_spacing.dart';
import '../constants/calendar_categories.dart';
import '../constants/calendar_icons.dart';
import '../constants/event_alerts.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/shell_metrics.dart';
import '../controllers/list_keys.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/calendar_category.dart';
import '../models/partner_look.dart';
import '../models/share_overview.dart';
import '../models/share_settings.dart';
import '../services/app_commands.dart';
import '../services/app_navigator.dart';
import '../services/calendar_event_service.dart';
import '../services/category_service.dart';
import '../services/folder_search_service.dart' show normalizeForSearch;
import '../services/pairing_service.dart';
import '../services/share_service.dart';
import '../utils/category_search.dart';
import '../utils/custom_snackbar.dart';
import '../utils/marker_contrast.dart';
import '../utils/settings_search.dart';
import '../utils/share_copy.dart';
import '../utils/waited_write.dart';
import '../widgets/app_command_scope.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/category_delete_sheet.dart';
import '../widgets/category_editor_sheet.dart';
import '../widgets/column_empty_state.dart';
import '../widgets/content_rows.dart';
import '../widgets/cut_text_tooltip.dart';
import '../widgets/event_avatar.dart';
import '../widgets/flat_row.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/form_rows.dart';
import '../widgets/list_column_body.dart';
import '../widgets/settings_reorder.dart';
import '../widgets/settings_search_field.dart';
import '../widgets/share_list_frame.dart' show sayShareFailurePastSurface;
import '../widgets/shared_category_sheet.dart';
import '../widgets/unified_app_bars.dart';
import '../widgets/value_change_highlight.dart';

part 'calendar_categories_page/state.dart';
part 'calendar_categories_page/loading.dart';
part 'calendar_categories_page/mutations.dart';
part 'calendar_categories_page/order.dart';
part 'calendar_categories_page/menus.dart';
part 'calendar_categories_page/list.dart';
part 'calendar_categories_page/rows.dart';
part 'calendar_categories_page/mac.dart';

/// Management page for event categories: the browser's content rows in two
/// sections, In use over Archived, where the user searches, reorders,
/// archives, edits, creates and deletes them — and, while paired, a third,
/// "From {name}", of the partner's own categories shown on this phone:
/// read-only, each opening `SharedCategorySheet` for my alerts on it.
///
/// Mutations go directly through [CategoryService] (the same service-direct
/// pattern the holiday settings and the vocabularies page use); the in-memory
/// [CalendarCategories] cache is updated by the service, so the calendar
/// reflects changes once the user returns to it. Actions key on **ids**, never
/// on render positions, so a filtered view needs no index bookkeeping — the
/// one positional surface is the reorder callback, which maps its render index
/// to the id list before it leaves the widget.
class CalendarCategoriesPage extends StatefulWidget {
  /// Resolves the share service; [ShareService.getInstance] unless a test
  /// hands in its own.
  final Future<ShareService> Function() shareService;

  /// The editor's way to Sync & sharing while the database does not sync;
  /// a seam for tests, the app's page otherwise.
  final Future<void> Function(BuildContext context) openSyncSettings;

  const CalendarCategoriesPage({
    super.key,
    this.shareService = ShareService.getInstance,
    this.openSyncSettings = AppNavigator.toSyncSettings,
  });

  @override
  State<CalendarCategoriesPage> createState() => _CalendarCategoriesPageState();
}

class _CalendarCategoriesPageState extends _CategoriesPageBase
    with
        _CategoriesLoading,
        _CategoriesMutations,
        _CategoriesOrder,
        _CategoriesMenus,
        _CategoriesList,
        _CategoriesMac {
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.maybeOf(context);
    _l10n = AppLocalizations.of(context);
  }

  @override
  void initState() {
    super.initState();
    if (MacLayout.active) _startKeys();
    _load();
    // A pull reloads `CategoryService` after every page it merges and a backup
    // import does the same, both of them behind this page. Without this the
    // page goes on holding the catalogue it opened with, and a drag, Move to
    // top or Sort A–Z persists *that* order: `reorder` numbers only the ids it
    // is handed, so a category that arrived meanwhile keeps a colliding
    // `sort_order` and the dense `0..N-1` order the facade's tie-break needs
    // is gone — on a synced row. Delete on a row the pull already removed is
    // the other half: it no-ops in the service, and the page would report a
    // delete that happened on another device.
    _externalChanges = CalendarEventService.externalChanges.listen(
      _onExternalChange,
    );
  }

  @override
  void dispose() {
    _externalChanges?.cancel();
    _shareChanges?.cancel();
    _pairings?.cancel();
    _shareBloc?.close();
    _stopKeys();
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  // ── Build ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    if (_keys != null) return _buildMac(context);
    final l10n = AppLocalizations.of(context)!;
    // While the keyboard is up the list is a few rows tall and the FAB would
    // sit on them; it floats, so leaving it out moves no row.
    final keyboardUp = MediaQuery.viewInsetsOf(context).bottom > 0;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      appBar: SettingsAppBar(
        title: l10n.calendarCategories,
        actions: [
          _barMenuButton(),
        ],
      ),
      floatingActionButton: keyboardUp
          ? null
          : AutomationId(
              identifier: SemanticsIds.categoryAdd,
              child: FloatingActionButton(
                heroTag: null,
                tooltip: l10n.createCategory,
                onPressed: _create,
                child: const Icon(Icons.add_rounded),
              ),
            ),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _buildBody(context),
      ),
    );
  }
}
