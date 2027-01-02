import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import '../constants/app_colors.dart';
import '../constants/form_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/dev_options.dart';
import '../services/dev_options_service.dart';
import '../services/shell_controller.dart';
import '../utils/custom_snackbar.dart';
import '../utils/settings_search.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/automation_id.dart';
import '../widgets/settings_search_field.dart';
import '../widgets/settings_section_list.dart';
import '../widgets/unified_app_bars.dart';
import '../services/app_navigator.dart';

/// Developer options page for debugging features.
///
/// On the Mac it keeps its own search field beside the panel's: a debugging
/// page of many flags, whose names the column does not know.
class DeveloperOptionsPage extends StatefulWidget {
  const DeveloperOptionsPage({super.key});

  @override
  State<DeveloperOptionsPage> createState() => _DeveloperOptionsPageState();
}

class _DeveloperOptionsPageState extends State<DeveloperOptionsPage> {
  DevOptionsService? _service;
  bool _isLoading = true;
  bool _locking = false;

  final TextEditingController _searchController = TextEditingController();
  SettingsQuery _query = SettingsQuery.empty;

  @override
  void initState() {
    super.initState();
    _loadService();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadService() async {
    final service = await DevOptionsService.getInstance();
    if (mounted) {
      setState(() {
        _service = service;
        _isLoading = false;
      });
    }
  }

  Future<void> _saveOption() async {
    await _service?.saveOptions();
  }

  void _onHapticFeedback() {
    HapticFeedback.lightImpact();
  }

  /// The reset also clears the unlock and so locks developer mode, which
  /// nothing on the button says — it asks first.
  Future<void> _confirmReset(
    BuildContext context,
    AppLocalizations l10n,
  ) async {
    _onHapticFeedback();
    final confirmed = await AppDialogs.confirm(
      context,
      title: l10n.resetToDefaults,
      content: l10n.developerOptionsResetConfirm,
      confirmText: l10n.reset,
      isDestructive: true,
      icon: Icons.refresh_rounded,
    );
    if (!confirmed) return;
    await _service?.resetOptions();
    if (context.mounted) {
      CustomSnackbar.showSuccess(context, l10n.developerOptionsReset);
      _leaveLocked(context);
    }
  }

  /// Every tap resumes after the save, so a second tap while it is pending
  /// would pop the route under this page too — the guard keeps it to one.
  Future<void> _lock(BuildContext context, AppLocalizations l10n) async {
    if (_locking) return;
    _locking = true;
    try {
      _onHapticFeedback();
      DevOptions.instance.lockDeveloperMode();
      await _service?.saveOptions();
      if (context.mounted) {
        CustomSnackbar.showSuccess(context, l10n.developerModeLocked);
        // `true` tells an awaiting opener the mode was locked; the hub
        // needs no answer, it hides its row through `DevOptions`.
        if (!_leaveLocked(context)) AppNavigator.pop(context, true);
      }
    } finally {
      _locking = false;
    }
  }

  /// In the Mac's Settings a page of the column cannot leave, so General takes
  /// its place. The row of this one goes with *Lock*; after *Reset* it stays
  /// until the next launch, which finds the unlock forgotten. False on a route
  /// of its own.
  bool _leaveLocked(BuildContext context) {
    if (ShellSeat.of(context) == null) return false;
    // Closed while the options were saved: still drawn as it fades, and
    // General would open Settings anew.
    if (!(ModalRoute.of(context)?.isActive ?? false)) return true;
    unawaited(AppNavigator.toSettings(context));
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context)!;
    final devOptions = DevOptions.instance;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.pageGround,
      appBar: SettingsAppBar(
        title: l10n.developerOptions,
        identifier: SemanticsIds.settingsBarDeveloper,
      ),
      body: SafeArea(
        top: false,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListenableBuilder(
                listenable: devOptions,
                builder: (context, _) {
                  final sections = _buildSections(l10n, devOptions);
                  return Column(
                    children: [
                      Padding(
                        padding: FormMetrics.settingsSearchPadding,
                        child: SettingsSearchField(
                          controller: _searchController,
                          hint: l10n.searchSettings,
                          onChanged: (value) => setState(
                            () => _query = SettingsQuery.parse(value),
                          ),
                        ),
                      ),
                      Expanded(
                        child: SettingsSectionList(
                          query: PaneSearch.queryFor(
                            context,
                            sections,
                            own: _query,
                          ),
                          style: SettingsSectionStyle.compact,
                          listIdentifier: SemanticsIds.developerOptionsList,
                          sections: sections,
                          header: [
                            Padding(
                              padding: EdgeInsets.only(
                                top: FormMetrics.settingsBannerGap,
                              ),
                              child: _buildWarningBanner(l10n, colorScheme),
                            ),
                          ],
                          footer: MacLayout.active
                              ? [_buildMacFooter(context, l10n, colorScheme)]
                              : [
                                  AutomationId(
                                    identifier:
                                        SemanticsIds.developerOptionsReset,
                                    child: OutlinedButton.icon(
                                      onPressed: () =>
                                          _confirmReset(context, l10n),
                                      icon: const Icon(Icons.refresh_rounded),
                                      label: Text(l10n.resetToDefaults),
                                      style: OutlinedButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 12),
                                  AutomationId(
                                    identifier:
                                        SemanticsIds.developerOptionsLock,
                                    child: FilledButton.icon(
                                      onPressed: () => _lock(context, l10n),
                                      icon: const Icon(Icons.lock_rounded),
                                      label: Text(l10n.lockDeveloperMode),
                                      style: FilledButton.styleFrom(
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 12,
                                        ),
                                        backgroundColor: colorScheme.error,
                                        foregroundColor: colorScheme.onError,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(height: 32),
                                ],
                        ),
                      ),
                    ],
                  );
                },
              ),
      ),
    );
  }

  /// The page's two buttons as the other panes of the Mac's Settings end: text
  /// in `error` with no fill, side by side while both fit a line.
  Widget _buildMacFooter(
    BuildContext context,
    AppLocalizations l10n,
    ColorScheme colorScheme,
  ) {
    final style = TextButton.styleFrom(foregroundColor: colorScheme.error);
    return Wrap(
      alignment: WrapAlignment.center,
      spacing: RowMetrics.gap,
      children: [
        AutomationId(
          identifier: SemanticsIds.developerOptionsReset,
          child: TextButton.icon(
            onPressed: () => _confirmReset(context, l10n),
            icon: const Icon(Icons.refresh_rounded),
            label: Text(l10n.resetToDefaults),
            style: style,
          ),
        ),
        AutomationId(
          identifier: SemanticsIds.developerOptionsLock,
          child: TextButton.icon(
            onPressed: () => _lock(context, l10n),
            icon: const Icon(Icons.lock_rounded),
            label: Text(l10n.lockDeveloperMode),
            style: style,
          ),
        ),
      ],
    );
  }

  Widget _buildWarningBanner(AppLocalizations l10n, ColorScheme colorScheme) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colorScheme.errorContainer.withValues(alpha: 0.3),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: colorScheme.error.withValues(alpha: 0.5)),
      ),
      child: Row(
        children: [
          Icon(Icons.warning_amber_rounded, color: colorScheme.error),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              l10n.developerOptionsWarning,
              style: TextStyle(
                fontSize: 12,
                color: colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<SettingsSectionData> _buildSections(
    AppLocalizations l10n,
    DevOptions devOptions,
  ) {
    SettingsEntry toggle({
      required String optionKey,
      required String title,
      required String description,
      required bool value,
      required void Function(bool) apply,
    }) {
      return SettingsEntry(
        title: title,
        description: description,
        identifier: SemanticsIds.developerOption(optionKey),
        builder: (context, titleWidget, descriptionWidget) => settingsSwitchRow(
          title: titleWidget,
          subtitle: descriptionWidget,
          value: value,
          onChanged: (next) async {
            _onHapticFeedback();
            apply(next);
            await _saveOption();
          },
          dense: true,
        ),
      );
    }

    return [
      SettingsSectionData(
        icon: Icons.palette_outlined,
        title: l10n.visualizationDebug,
        entries: [
          toggle(
            optionKey: 'colorMarkdownBlocks',
            title: l10n.colorMarkdownBlocks,
            description: l10n.colorMarkdownBlocksDesc,
            value: devOptions.colorMarkdownBlocks,
            apply: (v) => devOptions.colorMarkdownBlocks = v,
          ),
          toggle(
            optionKey: 'showBlockBoundaries',
            title: l10n.showBlockBoundaries,
            description: l10n.showBlockBoundariesDesc,
            value: devOptions.showBlockBoundaries,
            apply: (v) => devOptions.showBlockBoundaries = v,
          ),
          toggle(
            optionKey: 'showWhitespace',
            title: l10n.showWhitespace,
            description: l10n.showWhitespaceDesc,
            value: devOptions.showWhitespace,
            apply: (v) => devOptions.showWhitespace = v,
          ),
          toggle(
            optionKey: 'showAddButtonTrace',
            title: l10n.showAddButtonTrace,
            description: l10n.showAddButtonTraceDesc,
            value: devOptions.showAddButtonTrace,
            apply: (v) => devOptions.showAddButtonTrace = v,
          ),
        ],
      ),
      SettingsSectionData(
        icon: Icons.speed_outlined,
        title: l10n.performanceMonitoring,
        entries: [
          toggle(
            optionKey: 'showRenderTime',
            title: l10n.showRenderTime,
            description: l10n.showRenderTimeDesc,
            value: devOptions.showRenderTime,
            apply: (v) => devOptions.showRenderTime = v,
          ),
          toggle(
            optionKey: 'showFpsCounter',
            title: l10n.showFpsCounter,
            description: l10n.showFpsCounterDesc,
            value: devOptions.showFpsCounter,
            apply: (v) => devOptions.showFpsCounter = v,
          ),
          toggle(
            optionKey: 'showChunkIndicators',
            title: l10n.showChunkIndicators,
            description: l10n.showChunkIndicatorsDesc,
            value: devOptions.showChunkIndicators,
            apply: (v) => devOptions.showChunkIndicators = v,
          ),
          toggle(
            optionKey: 'showRepaintRainbow',
            title: l10n.showRepaintRainbow,
            description: l10n.showRepaintRainbowDesc,
            value: devOptions.showRepaintRainbow,
            apply: (v) => devOptions.showRepaintRainbow = v,
          ),
        ],
      ),
      SettingsSectionData(
        icon: Icons.edit_note_outlined,
        title: l10n.editorDebug,
        entries: [
          toggle(
            optionKey: 'showCursorInfo',
            title: l10n.showCursorInfo,
            description: l10n.showCursorInfoDesc,
            value: devOptions.showCursorInfo,
            apply: (v) => devOptions.showCursorInfo = v,
          ),
          toggle(
            optionKey: 'showSelectionDetails',
            title: l10n.showSelectionDetails,
            description: l10n.showSelectionDetailsDesc,
            value: devOptions.showSelectionDetails,
            apply: (v) => devOptions.showSelectionDetails = v,
          ),
          toggle(
            optionKey: 'logParserEvents',
            title: l10n.logParserEvents,
            description: l10n.logParserEventsDesc,
            value: devOptions.logParserEvents,
            apply: (v) => devOptions.logParserEvents = v,
          ),
        ],
      ),
      SettingsSectionData(
        icon: Icons.storage_outlined,
        title: l10n.storageData,
        entries: [
          toggle(
            optionKey: 'showNoteSize',
            title: l10n.showNoteSize,
            description: l10n.showNoteSizeDesc,
            value: devOptions.showNoteSize,
            apply: (v) => devOptions.showNoteSize = v,
          ),
          toggle(
            optionKey: 'showDatabaseStats',
            title: l10n.showDatabaseStats,
            description: l10n.showDatabaseStatsDesc,
            value: devOptions.showDatabaseStats,
            apply: (v) => devOptions.showDatabaseStats = v,
          ),
        ],
      ),
    ];
  }
}
