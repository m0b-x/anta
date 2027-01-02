import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../bloc/app_settings/app_settings_bloc.dart';
import '../bloc/markdown_bar/markdown_bar_bloc.dart';
import '../constants/app_colors.dart';
import '../constants/form_metrics.dart';
import '../constants/semantics_ids.dart';
import '../core/di/injection.dart';
import '../l10n/app_localizations.dart';
import '../models/custom_markdown_shortcut.dart';
import '../models/dev_options.dart';
import '../models/settings_catalogue.dart';
import '../services/app_navigator.dart';
import '../services/permission_service.dart';
import '../utils/settings_search.dart';
import '../widgets/app_settings_dialogs.dart';
import '../widgets/settings_search_field.dart';
import '../widgets/settings_section_list.dart';
import '../widgets/unified_app_bars.dart';

/// The one page every settings page is opened from (D2 of
/// `docs/settings-rework-roadmap.md`): a row per page whose subtitle names
/// what the page holds, searchable by the pages' own section titles, so
/// "holiday" finds Calendar settings without the user knowing which page
/// keeps it.
///
/// The hub keeps no state of its own — no folds, no settings key; the query
/// lives only as long as the page.
class SettingsHubPage extends StatefulWidget {
  const SettingsHubPage({super.key});

  @override
  State<SettingsHubPage> createState() => _SettingsHubPageState();
}

class _SettingsHubPageState extends State<SettingsHubPage> {
  final TextEditingController _searchController = TextEditingController();
  SettingsQuery _query = SettingsQuery.empty;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final permissions = getIt.isRegistered<PermissionService>()
        ? getIt<PermissionService>().snapshot
        : null;

    return Scaffold(
      backgroundColor: colorScheme.pageGround,
      appBar: SettingsAppBar(
        title: l10n.settingsHubTitle,
        identifier: SemanticsIds.settingsBarHub,
      ),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            Padding(
              padding: FormMetrics.settingsSearchPadding,
              child: SettingsSearchField(
                controller: _searchController,
                hint: l10n.settingsHubSearchHint,
                identifier: SemanticsIds.settingsHubSearch,
                onChanged: (value) =>
                    setState(() => _query = SettingsQuery.parse(value)),
              ),
            ),
            Expanded(
              // The rows that come and go with the app's state — Developer
              // options with the unlock, the Permissions subtitle with the
              // snapshot — are entries, so the list is rebuilt from both.
              child: ListenableBuilder(
                listenable: Listenable.merge([
                  DevOptions.instance,
                  ?permissions,
                ]),
                builder: (context, _) => SettingsSectionList(
                  listIdentifier: SemanticsIds.settingsHubList,
                  query: _query,
                  sections: _buildSections(
                    colorScheme,
                    l10n,
                    missingPermissions:
                        permissions?.value?.missingEssential.length ?? 0,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<SettingsSectionData> _buildSections(
    ColorScheme colorScheme,
    AppLocalizations l10n, {
    required int missingPermissions,
  }) => [
    for (final section in SettingsHubSection.values)
      SettingsSectionData(
        icon: section.icon,
        title: section.title(l10n),
        entries: [
          for (final row in section.rows)
            if (row != SettingsHubRow.developerOptions ||
                DevOptions.instance.developerModeUnlocked)
              _entry(
                row,
                colorScheme,
                l10n,
                missingPermissions: missingPermissions,
              ),
        ],
      ),
  ];

  SettingsEntry _entry(
    SettingsHubRow row,
    ColorScheme colorScheme,
    AppLocalizations l10n, {
    required int missingPermissions,
  }) {
    // The attention line replaces the subtitle while an essential
    // permission is off, as the drawer's row has it.
    final needsAttention =
        row == SettingsHubRow.permissions && missingPermissions > 0;
    return SettingsEntry(
      title: row.title(l10n),
      description: needsAttention
          ? l10n.permissionsRowAttention(missingPermissions)
          : row.caption(l10n),
      descriptionStyle: needsAttention
          ? TextStyle(color: colorScheme.error)
          : null,
      keywords: row.keywords(l10n),
      identifier: row.identifier,
      builder: (_, title, description) => switch (row) {
        SettingsHubRow.language =>
          BlocBuilder<AppSettingsBloc, AppSettingsState>(
            buildWhen: (previous, current) =>
                previous.localeCode != current.localeCode,
            builder: (context, state) => _valueRow(
              colorScheme,
              row.icon,
              title,
              description,
              languageName(l10n, state.localeCode),
              () => showLanguageDialog(context),
            ),
          ),
        SettingsHubRow.theme => BlocBuilder<AppSettingsBloc, AppSettingsState>(
          buildWhen: (previous, current) =>
              previous.themeMode != current.themeMode,
          builder: (context, state) => _valueRow(
            colorScheme,
            row.icon,
            title,
            description,
            themeName(l10n, state.themeMode),
            () => showThemeDialog(context),
          ),
        ),
        _ => _pageRow(
          colorScheme,
          row.icon,
          title,
          description,
          () => _open(row),
        ),
      },
    );
  }

  void _open(SettingsHubRow row) => switch (row) {
    SettingsHubRow.calendarSettings => AppNavigator.toCalendarSettings(context),
    SettingsHubRow.calendarAppearance => AppNavigator.toCalendarAppearance(
      context,
    ),
    SettingsHubRow.calendarCategories => AppNavigator.toCalendarCategories(
      context,
    ),
    SettingsHubRow.fastingSettings => AppNavigator.toFastingSettings(context),
    SettingsHubRow.alertSettings => AppNavigator.toAlertSettings(context),
    SettingsHubRow.markdownSettings => _openMarkdownSettings(),
    SettingsHubRow.counterManagement => AppNavigator.toCounterManagement(
      context,
    ),
    SettingsHubRow.settings => AppNavigator.toSettings(context),
    SettingsHubRow.language => showLanguageDialog(context),
    SettingsHubRow.theme => showThemeDialog(context),
    SettingsHubRow.databaseSettings => AppNavigator.toDatabaseSettings(context),
    SettingsHubRow.syncSettings => AppNavigator.toSyncSettings(context),
    SettingsHubRow.permissions => AppNavigator.toPermissions(context),
    SettingsHubRow.developerOptions => AppNavigator.toDeveloperOptions(context),
    SettingsHubRow.calendarGuide => AppNavigator.toCalendarGuide(context),
    SettingsHubRow.notesGuide ||
    SettingsHubRow.syncGuide ||
    SettingsHubRow.appGuide => AppNavigator.toGuideBook(context, row.book!),
  };

  Widget _pageRow(
    ColorScheme colorScheme,
    IconData glyph,
    Widget title,
    Widget? description,
    VoidCallback onTap,
  ) {
    return ListTile(
      leading: Icon(glyph, color: colorScheme.primary),
      title: title,
      subtitle: description,
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }

  /// A row that opens a dialog and reads its current answer as its value —
  /// Language and Theme — in place of a page row's chevron.
  Widget _valueRow(
    ColorScheme colorScheme,
    IconData glyph,
    Widget title,
    Widget? description,
    String value,
    VoidCallback onTap,
  ) {
    return SettingsYieldingTile(
      leading: Icon(glyph, color: colorScheme.primary),
      title: title,
      subtitle: description,
      value: value,
      trailing: (maxWidth) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: maxWidth),
        child: Text(
          value,
          style: TextStyle(color: colorScheme.onSurfaceVariant),
        ),
      ),
      onTap: onTap,
    );
  }

  /// The shortcuts the markdown page edits are the bar bloc's, read at the
  /// tap; a bar still loading opens an empty list.
  void _openMarkdownSettings() {
    final state = context.read<MarkdownBarBloc>().state;
    AppNavigator.toMarkdownSettings(
      context,
      allShortcuts: state is MarkdownBarLoaded
          ? state.currentShortcuts
          : <CustomMarkdownShortcut>[],
    );
  }
}
