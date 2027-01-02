import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../bloc/markdown_bar/markdown_bar_bloc.dart';
import '../config/default_markdown_shortcuts.dart';
import '../constants/app_colors.dart';
import '../constants/app_constants.dart';
import '../constants/editor_settings_metrics.dart';
import '../constants/form_metrics.dart';
import '../constants/row_metrics.dart';
import '../constants/semantics_ids.dart';
import '../constants/settings_keys.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import '../models/custom_markdown_shortcut.dart';
import '../models/markdown_bar_profile.dart';
import '../models/utility_button_config.dart';
import '../models/utility_button_definition.dart';
import '../services/settings_service.dart';
import '../utils/markdown_settings_utils.dart';
import '../utils/settings_search.dart';
import '../widgets/app_dialogs.dart';
import '../widgets/app_loading_bar.dart';
import '../widgets/automation_id.dart';
import '../widgets/click_areas.dart';
import '../widgets/content_rows.dart' show RowAction, showRowActions;
import '../widgets/editor_settings_scale.dart';
import '../widgets/focus_ring.dart';
import '../widgets/form_menu_item.dart';
import '../widgets/form_rows.dart' show FormChevron;
import '../widgets/markdown_bar.dart';
import '../widgets/route_subscription.dart';
import '../widgets/settings_reorder.dart';
import '../widgets/settings_search_field.dart';
import '../widgets/settings_section_list.dart';
import '../widgets/unified_app_bars.dart';
import '../services/app_navigator.dart';

class MarkdownSettingsPage extends StatefulWidget {
  final List<CustomMarkdownShortcut> allShortcuts;

  const MarkdownSettingsPage({super.key, required this.allShortcuts});

  @override
  State<MarkdownSettingsPage> createState() => _MarkdownSettingsPageState();
}

/// Around the shortcuts' search field in their pinned filter bar; the bar's
/// fixed extent counts its vertical part, so the two can never disagree.
const EdgeInsets _shortcutSearchPadding = EdgeInsets.fromLTRB(16, 8, 16, 8);

class _MarkdownSettingsPageState extends State<MarkdownSettingsPage>
    with SingleTickerProviderStateMixin, RouteAware {
  late List<CustomMarkdownShortcut> _shortcuts;
  final ScrollController _scrollController = ScrollController();
  final TextEditingController _shortcutSearchController =
      TextEditingController();
  String _shortcutQuery = '';
  final Set<String> _selectedCategories = <String>{};
  bool _uncategorizedSelected = false;
  final TextEditingController _utilitySearchController =
      TextEditingController();
  String _utilityQuery = '';
  double _toolbarRatio = SettingsKeys.defaultToolbarShortcutRatio;
  bool _toolbarSplitEnabled = SettingsKeys.defaultToolbarSplitEnabled;
  bool _toolbarUndoRedoPinned = SettingsKeys.defaultToolbarUndoRedoPinned;
  List<UtilityButtonConfig> _utilityConfigs = UtilityButtonConfig.defaults();
  bool _profileExpanded = true;
  bool _utilityExpanded = true;
  bool _shortcutsExpanded = true;
  bool _toolbarExpanded = true;
  bool _colorsExpanded = true;
  bool _moneyExpanded = true;
  bool _moneyEnabled = false;
  int _moneyStartCents = 0;
  String _moneySymbol = '';
  bool _moneySuffix = false;
  bool _vocabularyExpanded = true;
  bool _vocabularyEnabled = SettingsKeys.defaultVocabularySuggestionsEnabled;
  bool _generatorExpanded = true;
  int _generatorMaxLines = SettingsKeys.defaultGeneratorMaxLines;
  SettingsService? _settingsService;

  List<MarkdownBarProfile> _profiles = [];
  String _editingProfileId = MarkdownBarProfile.defaultProfileId;

  /// Drives the cross-fade of the shortcut list slivers when the section is
  /// folded. A sliver cannot be height-clipped the way the box sections are,
  /// so the list stays mounted until the fade-out completes.
  late final AnimationController _shortcutsFoldController;
  bool _shortcutsListMounted = true;

  /// False until persisted fold state has been applied, so restoring it snaps
  /// instead of playing five folds on entry.
  bool _foldAnimationsEnabled = false;

  /// Section ids persisted in [SettingsKeys.markdownSectionsCollapsed].
  static const String _sectionProfiles = 'profiles';
  static const String _sectionToolbar = 'toolbar';
  static const String _sectionColors = 'colors';
  static const String _sectionMoney = 'money';
  static const String _sectionVocabulary = 'vocabulary';
  static const String _sectionUtility = 'utility';
  static const String _sectionGenerator = 'generator';
  static const String _sectionShortcuts = 'shortcuts';

  @override
  void initState() {
    super.initState();
    _shortcuts = List.from(widget.allShortcuts);
    _shortcutsFoldController =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 250),
          value: _shortcutsExpanded ? 1.0 : 0.0,
        )..addStatusListener((status) {
          if (status == AnimationStatus.dismissed && mounted) {
            setState(() => _shortcutsListMounted = false);
          }
        });
    _loadToolbarSettings();
    _syncFromBlocState();
  }

  @override
  void dispose() {
    _shortcutsFoldController.dispose();
    _shortcutSearchController.dispose();
    _utilitySearchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  bool get _anySectionExpanded =>
      _profileExpanded ||
      _toolbarExpanded ||
      _colorsExpanded ||
      _moneyExpanded ||
      _vocabularyExpanded ||
      _utilityExpanded ||
      _generatorExpanded ||
      _shortcutsExpanded;

  Set<String> get _collapsedSections => {
    if (!_profileExpanded) _sectionProfiles,
    if (!_toolbarExpanded) _sectionToolbar,
    if (!_colorsExpanded) _sectionColors,
    if (!_moneyExpanded) _sectionMoney,
    if (!_vocabularyExpanded) _sectionVocabulary,
    if (!_utilityExpanded) _sectionUtility,
    if (!_generatorExpanded) _sectionGenerator,
    if (!_shortcutsExpanded) _sectionShortcuts,
  };

  /// Applies persisted fold state. [animated] is false on the initial load so
  /// the restored state is already in place on the first frame.
  void _applyCollapsedSections(Set<String> collapsed, {bool animated = true}) {
    _profileExpanded = !collapsed.contains(_sectionProfiles);
    _toolbarExpanded = !collapsed.contains(_sectionToolbar);
    _colorsExpanded = !collapsed.contains(_sectionColors);
    _moneyExpanded = !collapsed.contains(_sectionMoney);
    _vocabularyExpanded = !collapsed.contains(_sectionVocabulary);
    _utilityExpanded = !collapsed.contains(_sectionUtility);
    _generatorExpanded = !collapsed.contains(_sectionGenerator);
    _shortcutsExpanded = !collapsed.contains(_sectionShortcuts);

    if (_shortcutsExpanded) {
      _shortcutsListMounted = true;
      if (animated) {
        _shortcutsFoldController.forward();
      } else {
        _shortcutsFoldController.value = 1.0;
      }
    } else if (animated) {
      _shortcutsFoldController.reverse();
    } else {
      _shortcutsFoldController.value = 0.0;
      _shortcutsListMounted = false;
    }
  }

  Future<void> _saveCollapsedSections() async {
    final settings = await _getSettingsService();
    await settings.setCollapsedMarkdownSections(_collapsedSections);
  }

  void _toggleShortcutsExpanded() {
    setState(() {
      _shortcutsExpanded = !_shortcutsExpanded;
      if (_shortcutsExpanded) {
        _shortcutsListMounted = true;
        _shortcutsFoldController.forward();
      } else {
        _shortcutsFoldController.reverse();
      }
    });
    _saveCollapsedSections();
  }

  void _toggleSection(void Function() mutate) {
    setState(mutate);
    _saveCollapsedSections();
  }

  void _setAllSectionsExpanded(bool expanded) {
    setState(() {
      _applyCollapsedSections(
        expanded
            ? const <String>{}
            : {
                _sectionProfiles,
                _sectionToolbar,
                _sectionColors,
                _sectionMoney,
                _sectionUtility,
                _sectionGenerator,
                _sectionShortcuts,
              },
      );
    });
    _saveCollapsedSections();
  }

  Future<SettingsService> _getSettingsService() async {
    return _settingsService ??= await SettingsService.getInstance();
  }

  void _syncFromBlocState() {
    final state = context.read<MarkdownBarBloc>().state;
    if (state is MarkdownBarLoaded) {
      setState(() {
        _profiles = state.profiles;
        _editingProfileId = state.editingProfileId ?? state.activeProfileId;
        _shortcuts = List.from(state.currentShortcuts);
      });
    }
  }

  void _switchEditingProfile(String profileId) {
    context.read<MarkdownBarBloc>().add(
      SwitchEditingProfile(profileId: profileId),
    );
  }

  Future<void> _addBarProfile() async {
    final name = await _showNameDialog(
      title: AppLocalizations.of(context)!.addBar,
    );
    if (name == null || name.trim().isEmpty) return;
    if (!mounted) return;
    context.read<MarkdownBarBloc>().add(AddBarProfile(name: name));
  }

  Future<void> _renameBarProfile(String profileId) async {
    final profile = _profiles.firstWhere((p) => p.id == profileId);
    if (profile.isDefault) return;
    final name = await _showNameDialog(
      title: AppLocalizations.of(context)!.renameBar,
      initialValue: profile.name,
    );
    if (name == null || name.trim().isEmpty) return;
    if (!mounted) return;
    context.read<MarkdownBarBloc>().add(
      RenameBarProfile(profileId: profileId, newName: name),
    );
  }

  Future<void> _duplicateBarProfile(String profileId) async {
    final profile = _profiles.firstWhere((p) => p.id == profileId);
    final name = await _showNameDialog(
      title: AppLocalizations.of(context)!.duplicateBar,
      initialValue: '${profile.name} (copy)',
    );
    if (name == null || name.trim().isEmpty) return;
    if (!mounted) return;
    context.read<MarkdownBarBloc>().add(
      DuplicateBarProfile(sourceId: profileId, newName: name),
    );
  }

  Future<void> _deleteBarProfile(String profileId) async {
    final profile = _profiles.firstWhere((p) => p.id == profileId);
    if (profile.isDefault) return;
    final confirmed = await AppDialogs.confirm(
      context,
      title: AppLocalizations.of(context)!.deleteBar,
      content: AppLocalizations.of(context)!.deleteBarConfirm,
      confirmText: AppLocalizations.of(context)!.delete,
      isDestructive: true,
    );
    if (!confirmed) return;
    if (!mounted) return;
    context.read<MarkdownBarBloc>().add(DeleteBarProfile(profileId: profileId));
  }

  Future<String?> _showNameDialog({
    required String title,
    String initialValue = '',
  }) {
    return AppDialogs.textInput(
      context,
      title: title,
      hintText: AppLocalizations.of(context)!.barName,
      initialValue: initialValue,
      maxLength: AppConstants.maxBarProfileNameLength,
    );
  }

  Future<void> _loadToolbarSettings() async {
    final settings = await _getSettingsService();
    final ratio = await settings.getToolbarShortcutRatio();
    final splitEnabled = await settings.getToolbarSplitEnabled();
    final undoRedoPinned = await settings.getToolbarUndoRedoPinned();
    final utilityConfigs = await settings.getToolbarUtilityConfig();
    final moneyConfig = await settings.getMoneyConfig();
    final vocabularyEnabled = await settings.getVocabularySuggestionsEnabled();
    final generatorMaxLines = await settings.getGeneratorMaxLines();
    final collapsedSections = await settings.getCollapsedMarkdownSections();
    if (mounted) {
      setState(() {
        _toolbarRatio = ratio;
        _toolbarSplitEnabled = splitEnabled;
        _toolbarUndoRedoPinned = undoRedoPinned;
        _utilityConfigs = utilityConfigs;
        _moneyEnabled = moneyConfig.enabled;
        _moneyStartCents = moneyConfig.startCents;
        _moneySymbol = moneyConfig.symbol;
        _moneySuffix = moneyConfig.suffix;
        _vocabularyEnabled = vocabularyEnabled;
        _generatorMaxLines = generatorMaxLines;
        _applyCollapsedSections(collapsedSections, animated: false);
      });
      // Arming `animate` has to land in its own frame. `_FoldableContent`
      // decides whether to snap or animate by reading its *current*
      // `animate` value inside `didUpdateWidget` — if both this flag and
      // the restored `expanded` values changed in the same setState, the
      // very first restore would already see `animate: true` and fold
      // shut with a visible animation instead of snapping in place.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) setState(() => _foldAnimationsEnabled = true);
      });
    }
  }

  Future<void> _saveToolbarRatio(double value) async {
    final settings = await _getSettingsService();
    await settings.setToolbarShortcutRatio(value);
  }

  Future<void> _saveToolbarSplitEnabled(bool value) async {
    final settings = await _getSettingsService();
    await settings.setToolbarSplitEnabled(value);
  }

  Future<void> _saveToolbarUndoRedoPinned(bool value) async {
    final settings = await _getSettingsService();
    await settings.setToolbarUndoRedoPinned(value);
  }

  Future<void> _saveUtilityConfigs() async {
    final settings = await _getSettingsService();
    await settings.setToolbarUtilityConfig(_utilityConfigs);
  }

  /// Formats a cent amount as a plain decimal string (e.g. `10.00`).
  String _formatMoneyCents(int cents) {
    final sign = cents < 0 ? '-' : '';
    final abs = cents.abs();
    return '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
  }

  /// Parses a decimal amount ("1000", "1000.5", "-40", "1000,50") into
  /// cents without floating point. Accepts a leading `-` so a negative
  /// start balance (debt) round-trips through the dialog exactly as
  /// [_formatMoneyCents] displays it. Returns `null` for invalid input.
  int? _parseMoneyCents(String input) {
    final text = input.trim().replaceAll(',', '.');
    final match = RegExp(r'^(-?)(\d+)(?:\.(\d{1,2}))?$').firstMatch(text);
    if (match == null) return null;
    final intPart = int.tryParse(match.group(2)!);
    if (intPart == null) return null;
    var cents = intPart * 100;
    final decimals = match.group(3);
    if (decimals != null) {
      var d = int.parse(decimals);
      if (decimals.length == 1) d *= 10;
      cents += d;
    }
    return match.group(1)!.isEmpty ? cents : -cents;
  }

  Future<void> _editMoneyStartBalance() async {
    final result = await AppDialogs.textInput(
      context,
      title: AppLocalizations.of(context)!.moneyStartBalance,
      initialValue: _formatMoneyCents(_moneyStartCents),
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
    );
    if (result == null) return;
    final cents = _parseMoneyCents(result);
    if (cents == null) return;
    final settings = await _getSettingsService();
    await settings.setMoneyStartCents(cents);
    if (mounted) {
      setState(() {
        _moneyStartCents = cents;
      });
    }
  }

  Future<void> _editMoneyCurrencySymbol() async {
    final result = await AppDialogs.textInput(
      context,
      title: AppLocalizations.of(context)!.moneyCurrencySymbolLabel,
      initialValue: _moneySymbol,
      maxLength: 8,
    );
    if (result == null) return;
    final symbol = result.trim();
    final settings = await _getSettingsService();
    await settings.setMoneyCurrencySymbol(symbol);
    if (mounted) {
      setState(() {
        _moneySymbol = symbol;
      });
    }
  }

  Future<void> _saveMoneySuffix(bool value) async {
    final settings = await _getSettingsService();
    await settings.setMoneyCurrencySuffix(value);
  }

  Future<void> _saveMoneyEnabled(bool value) async {
    final settings = await _getSettingsService();
    await settings.setMoneyLedgerEnabled(value);
    // The money buttons follow the switch: the bloc's loaded state comes
    // back through the listener above and refreshes the shortcut list.
    if (!mounted) return;
    context.read<MarkdownBarBloc>().add(
      SetMoneyShortcutsVisible(visible: value),
    );
  }

  void _toggleUtilityVisibility(int index) {
    final config = _utilityConfigs[index];
    // Prevent hiding locked buttons (e.g. settings).
    if (UtilityButtonDefinition.getById(config.id)?.isLocked ?? false) return;
    setState(() {
      _utilityConfigs[index] = config.copyWith(isVisible: !config.isVisible);
    });
    _saveUtilityConfigs();
  }

  void _reorderUtility(int oldIndex, int newIndex) {
    setState(() {
      final item = _utilityConfigs.removeAt(oldIndex);
      _utilityConfigs.insert(newIndex, item);
    });
    _saveUtilityConfigs();
  }

  /// Returns a user-friendly label for a utility button ID.
  String _utilityLabel(String id) {
    final def = UtilityButtonDefinition.getById(id);
    if (def != null) return def.label(AppLocalizations.of(context)!);
    return id;
  }

  /// Returns the icon for a utility button ID.
  IconData _utilityIcon(String id) {
    return UtilityButtonDefinition.getById(id)?.icon ?? Icons.help_outline;
  }

  void _saveShortcuts() {
    context.read<MarkdownBarBloc>().add(
      UpdateShortcuts(
        profileId: _editingProfileId,
        shortcuts: List.from(_shortcuts),
      ),
    );
  }

  /// Distinct non-empty categories in first-appearance order. The category
  /// set is derived from the shortcuts themselves — there is no separate
  /// persisted registry.
  List<String> get _shortcutCategories {
    final seen = <String>{};
    final result = <String>[];
    for (final shortcut in _shortcuts) {
      final category = shortcut.category;
      if (category == null || category.isEmpty) continue;
      if (seen.add(category)) result.add(category);
    }
    return result;
  }

  bool get _hasUncategorizedShortcuts =>
      _shortcuts.any((s) => s.category == null || s.category!.isEmpty);

  bool get _isFilteringShortcuts =>
      _shortcutQuery.trim().isNotEmpty ||
      _selectedCategories.isNotEmpty ||
      _uncategorizedSelected;

  /// Shortcuts matching the current search query and category chips, each
  /// paired with its index into [_shortcuts] so every action keeps operating
  /// on the real position regardless of what is being shown.
  List<({CustomMarkdownShortcut shortcut, int index})> get _filteredShortcuts {
    final query = SettingsQuery.parse(_shortcutQuery);
    final l10n = AppLocalizations.of(context)!;
    final result = <({CustomMarkdownShortcut shortcut, int index})>[];
    for (var i = 0; i < _shortcuts.length; i++) {
      final shortcut = _shortcuts[i];
      if (_selectedCategories.isNotEmpty || _uncategorizedSelected) {
        final category = shortcut.category;
        final matches = (category == null || category.isEmpty)
            ? _uncategorizedSelected
            : _selectedCategories.contains(category);
        if (!matches) continue;
      }
      // Folded through the app's single normalization, so `evidentieri`
      // finds `evidențieri` and `schriftgrosse` finds `Schriftgröße`. The
      // shown name is searched beside the stored seed it may translate.
      if (!matchesSettingsQuery(query, [
        shortcut.localizedLabel(l10n),
        shortcut.label,
        shortcut.category ?? '',
        shortcut.beforeText,
        shortcut.afterText,
      ])) {
        continue;
      }
      result.add((shortcut: shortcut, index: i));
    }
    return result;
  }

  void _clearShortcutFilters() {
    _shortcutSearchController.clear();
    setState(() {
      _shortcutQuery = '';
      _selectedCategories.clear();
      _uncategorizedSelected = false;
    });
  }

  void _toggleCategoryFilter(String category) {
    setState(() {
      if (!_selectedCategories.remove(category)) {
        _selectedCategories.add(category);
      }
    });
  }

  void _toggleUncategorizedFilter() {
    setState(() => _uncategorizedSelected = !_uncategorizedSelected);
  }

  /// Drops selected chips whose category no longer exists on any shortcut,
  /// so the list can never end up filtered by a category the user just
  /// renamed or removed.
  void _pruneCategorySelection() {
    final available = _shortcutCategories.toSet();
    _selectedCategories.removeWhere((key) => !available.contains(key));
    if (!_hasUncategorizedShortcuts) _uncategorizedSelected = false;
  }

  Future<void> _setShortcutCategory(int index) async {
    final result = await showDialog<String>(
      context: context,
      builder: (dialogContext) => _CategoryDialog(
        initialValue: _shortcuts[index].category ?? '',
        existingCategories: _shortcutCategories,
      ),
    );
    if (result == null) return;
    final category = result.trim();
    setState(() {
      _shortcuts[index] = _shortcuts[index].copyWith(
        category: category.isEmpty ? null : category,
        clearCategory: category.isEmpty,
      );
      _pruneCategorySelection();
    });
    _saveShortcuts();
  }

  void _addShortcut() {
    // Creating while a single category is filtered keeps the new shortcut in
    // view instead of dropping it into an unrelated bucket.
    final presetCategory =
        _selectedCategories.length == 1 && !_uncategorizedSelected
        ? _selectedCategories.first
        : null;
    AppNavigator.toShortcutEditor(
      context,
      onSave: (shortcut) {
        setState(() {
          _shortcuts.add(
            presetCategory == null
                ? shortcut
                : shortcut.copyWith(category: presetCategory),
          );
        });
        _saveShortcuts();
      },
    );
  }

  void _editShortcut(int index) {
    final shortcut = _shortcuts[index];

    if (shortcut.isDefault) {
      return;
    }

    AppNavigator.toShortcutEditor(
      context,
      shortcut: shortcut,
      onSave: (updatedShortcut) {
        setState(() {
          _shortcuts[index] = updatedShortcut;
        });
        _saveShortcuts();
      },
    );
  }

  void _toggleVisibility(int index) {
    setState(() {
      _shortcuts[index] = _shortcuts[index].copyWith(
        isVisible: !_shortcuts[index].isVisible,
      );
    });
    _saveShortcuts();
  }

  void _deleteShortcut(int index) async {
    final shortcut = _shortcuts[index];

    if (shortcut.isDefault) {
      return;
    }

    final confirmed = await AppDialogs.confirm(
      context,
      title: AppLocalizations.of(context)!.deleteShortcut,
      content: AppLocalizations.of(context)!.deleteShortcutConfirm,
      confirmText: AppLocalizations.of(context)!.delete,
      isDestructive: true,
    );
    if (!confirmed) return;
    setState(() {
      _shortcuts.removeAt(index);
      _pruneCategorySelection();
    });
    _saveShortcuts();
  }

  void _showResetDialog() async {
    final confirmed = await AppDialogs.confirm(
      context,
      title: AppLocalizations.of(context)!.resetDialogTitle,
      content: AppLocalizations.of(context)!.resetDialogMessage,
      confirmText: AppLocalizations.of(context)!.reset,
    );
    if (!confirmed) return;
    _resetToDefault();
  }

  void _showRemoveCustomDialog() async {
    final confirmed = await AppDialogs.confirm(
      context,
      title: AppLocalizations.of(context)!.removeCustomDialogTitle,
      content: AppLocalizations.of(context)!.removeCustomDialogMessage,
      confirmText: AppLocalizations.of(context)!.remove,
      isDestructive: true,
    );
    if (!confirmed) return;
    _removeAllCustom();
  }

  void _resetToDefault() {
    final customShortcuts = _shortcuts.where((s) => !s.isDefault).toList();
    setState(() {
      _shortcuts = [...DefaultMarkdownShortcuts.shortcuts, ...customShortcuts];
      _pruneCategorySelection();
    });
    _saveShortcuts();
  }

  void _removeAllCustom() {
    setState(() {
      _shortcuts = MarkdownSettingsUtils.removeAllCustom(_shortcuts);
      _pruneCategorySelection();
    });
    _saveShortcuts();
  }

  void _showProfilePickerMenu(BuildContext context, RenderBox box) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final itemHeight = EditorSettingsMetrics.menuItemHeight;
    const maxVisible = 5;

    final overlay =
        Overlay.of(context).context.findRenderObject()! as RenderBox;
    final position = RelativeRect.fromRect(
      Rect.fromPoints(
        box.localToGlobal(Offset(0, box.size.height), ancestor: overlay),
        box.localToGlobal(
          Offset(box.size.width, box.size.height),
          ancestor: overlay,
        ),
      ),
      Offset.zero & overlay.size,
    );

    showMenu<String>(
      context: context,
      position: position,
      constraints: BoxConstraints(
        maxHeight: itemHeight * maxVisible,
        minWidth: box.size.width,
      ),
      items: _profiles.map((p) {
        final isSelected = p.id == _editingProfileId;
        return PopupMenuItem<String>(
          value: p.id,
          height: itemHeight,
          child: Row(
            children: [
              Icon(
                p.isDefault ? Icons.view_day : Icons.dashboard_customize,
                size: 18,
                color: isSelected
                    ? theme.colorScheme.primary
                    : EditorSettingsMetrics.captionColor(
                        theme.colorScheme,
                      ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  p.name,
                  overflow: TextOverflow.ellipsis,
                  maxLines: 1,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    fontWeight: isSelected
                        ? FontWeight.w600
                        : FontWeight.normal,
                    color: isSelected ? theme.colorScheme.primary : null,
                  ),
                ),
              ),
              if (p.isDefault)
                Container(
                  margin: const EdgeInsets.only(right: 6),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 1,
                  ),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.primary.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    l10n.defaultBar,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                      color: theme.colorScheme.primary,
                    ),
                  ),
                ),
              if (isSelected)
                Icon(Icons.check, size: 16, color: theme.colorScheme.primary),
            ],
          ),
        );
      }).toList(),
    ).then((id) {
      if (id != null) _switchEditingProfile(id);
    });
  }

  Widget _buildProfileSelector(BuildContext context) {
    // Guard: service hasn't loaded yet.
    if (_profiles.isEmpty) return const SizedBox.shrink();

    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final editingProfile = _profiles.firstWhere(
      (p) => p.id == _editingProfileId,
      orElse: () => _profiles.first,
    );

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Icons.dashboard_customize,
            title: l10n.manageBarProfiles,
            expanded: _profileExpanded,
            onTap: () =>
                _toggleSection(() => _profileExpanded = !_profileExpanded),
          ),
          _FoldableContent(
            expanded: _profileExpanded,
            animate: _foldAnimationsEnabled,
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                // Profile selector row
                Row(
                  children: [
                    Expanded(
                      child: Builder(
                        builder: (selectorContext) => _RowFocusLine(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              final box =
                                  selectorContext.findRenderObject()!
                                      as RenderBox;
                              _showProfilePickerMenu(selectorContext, box);
                            },
                            child: Padding(
                              padding: EditorSettingsMetrics.rowInsets.copyWith(
                                top: 6,
                                bottom: 6,
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    editingProfile.isDefault
                                        ? Icons.view_day
                                        : Icons.dashboard_customize,
                                    size: 18,
                                    color: theme.colorScheme.primary,
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      editingProfile.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: theme.textTheme.bodyMedium
                                          ?.copyWith(
                                            fontWeight: FontWeight.w500,
                                          ),
                                    ),
                                  ),
                                  if (editingProfile.isDefault)
                                    Container(
                                      margin: const EdgeInsets.only(right: 4),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 5,
                                        vertical: 1,
                                      ),
                                      decoration: BoxDecoration(
                                        color: theme.colorScheme.primary
                                            .withValues(alpha: 0.12),
                                        borderRadius: BorderRadius.circular(4),
                                      ),
                                      child: Text(
                                        l10n.defaultBar,
                                        style: TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.bold,
                                          color: theme.colorScheme.primary,
                                        ),
                                      ),
                                    ),
                                  Icon(
                                    Icons.unfold_more,
                                    size: 18,
                                    color: theme.colorScheme.onSurface
                                        .withValues(alpha: 0.5),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    IconButton(
                      icon: Icon(
                        Icons.add,
                        size: EditorSettingsMetrics.buttonGlyphSize,
                      ),
                      tooltip: l10n.addBar,
                      onPressed: _addBarProfile,
                      visualDensity: FormMetrics.compactButtonDensity,
                    ),
                    AutomationId(
                      identifier: SemanticsIds.markdownProfileMenu,
                      child: PopupMenuButton<String>(
                        icon: Icon(
                          Icons.more_vert,
                          size: EditorSettingsMetrics.buttonGlyphSize,
                        ),
                        tooltip: MaterialLocalizations.of(
                          context,
                        ).showMenuTooltip,
                        onSelected: (action) {
                          switch (action) {
                            case 'rename':
                              _renameBarProfile(_editingProfileId);
                              break;
                            case 'duplicate':
                              _duplicateBarProfile(_editingProfileId);
                              break;
                            case 'assign':
                              AppNavigator.toNoteBarAssignment(context);
                              break;
                            case 'delete':
                              _deleteBarProfile(_editingProfileId);
                              break;
                          }
                        },
                        itemBuilder: (ctx) => [
                          if (!editingProfile.isDefault) ...[
                            PopupMenuItem(
                              height: EditorSettingsMetrics.menuItemHeight,
                              value: 'rename',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.edit,
                                    size: EditorSettingsMetrics.menuGlyphSize,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(l10n.renameBar),
                                ],
                              ),
                            ),
                          ],
                          PopupMenuItem(
                            height: EditorSettingsMetrics.menuItemHeight,
                            value: 'duplicate',
                            child: Row(
                              children: [
                                Icon(
                                  Icons.copy,
                                  size: EditorSettingsMetrics.menuGlyphSize,
                                ),
                                const SizedBox(width: 8),
                                Text(l10n.duplicateBar),
                              ],
                            ),
                          ),
                          PopupMenuItem(
                            height: EditorSettingsMetrics.menuItemHeight,
                            value: 'assign',
                            child: Semantics(
                              identifier: SemanticsIds.markdownPerNoteBars,
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.link,
                                    size: EditorSettingsMetrics.menuGlyphSize,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(l10n.perNoteBarAssignment),
                                ],
                              ),
                            ),
                          ),
                          if (!editingProfile.isDefault)
                            PopupMenuItem(
                              height: EditorSettingsMetrics.menuItemHeight,
                              value: 'delete',
                              child: Row(
                                children: [
                                  Icon(
                                    Icons.delete,
                                    size: EditorSettingsMetrics.menuGlyphSize,
                                    color: Colors.red,
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    l10n.deleteBar,
                                    style: const TextStyle(color: Colors.red),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Divider(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
        ],
      ),
    );
  }

  Widget _buildToolbarRatioAdjuster(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final ratio = _toolbarRatio.clamp(
      AppConstants.minToolbarRatio,
      AppConstants.maxToolbarRatio,
    );
    final percentLeft = (ratio * 100).round();
    final percentRight = 100 - percentLeft;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Icons.view_column,
            title: l10n.toolbarLayout,
            expanded: _toolbarExpanded,
            onTap: () =>
                _toggleSection(() => _toolbarExpanded = !_toolbarExpanded),
          ),
          _FoldableContent(
            expanded: _toolbarExpanded,
            animate: _foldAnimationsEnabled,
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 8),
                // Split toolbar toggle row
                _switchRow(
                  context,
                  title: l10n.splitToolbar,
                  value: _toolbarSplitEnabled,
                  onChanged: (value) {
                    setState(() => _toolbarSplitEnabled = value);
                    _saveToolbarSplitEnabled(value);
                  },
                ),
                SizedBox(height: EditorSettingsMetrics.rowGap),
                _switchRow(
                  context,
                  title: l10n.pinUndoRedo,
                  value: _toolbarUndoRedoPinned,
                  onChanged: (value) {
                    setState(() => _toolbarUndoRedoPinned = value);
                    _saveToolbarUndoRedoPinned(value);
                  },
                ),
                const SizedBox(height: 8),
                // Live toolbar preview
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: theme.colorScheme.outline.withValues(alpha: 0.3),
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: MarkdownBar(
                    shortcuts: _shortcuts,
                    isPreviewMode: false,
                    canUndo: true,
                    canRedo: false,
                    previewFontSize: 14,
                    shortcutRatio: ratio,
                    splitEnabled: _toolbarSplitEnabled,
                    pinUndoRedo: _toolbarUndoRedoPinned,
                    utilityConfigs: _utilityConfigs,
                    showBackground: false,
                    showReorder: false,
                    showSettings: true,
                    onUndo: () {},
                    onRedo: () {},
                    onDecreaseFontSize: () {},
                    onIncreaseFontSize: () {},
                    onSettings: () {},
                    onShortcutPressed: (_) {},
                    onGenerator: () {},
                    onReorderComplete: (_) {},
                  ),
                ),
                // Ratio adjuster — only when split mode is enabled
                if (_toolbarSplitEnabled) ...[
                  const SizedBox(height: 12),
                  Padding(
                    padding: EditorSettingsMetrics.rowInsets,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // Flexible: the German caption outgrows a 412 dp
                        // phone, and a Row overflow clips it in release.
                        Flexible(
                          child: Text(
                            '${l10n.shortcuts} $percentLeft%  ·  ${l10n.utilities} $percentRight%',
                            textAlign: TextAlign.end,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: EditorSettingsMetrics.captionColor(
                                theme.colorScheme,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 4),
                  FocusRing(
                    within: true,
                    borderRadius: BorderRadius.circular(8),
                    child: SliderTheme(
                      data: SliderThemeData(
                        trackHeight: 4,
                        thumbShape: const RoundSliderThumbShape(
                          enabledThumbRadius: 8,
                        ),
                        overlayShape: const RoundSliderOverlayShape(
                          overlayRadius: 16,
                        ),
                        activeTrackColor: theme.colorScheme.primary,
                        inactiveTrackColor: theme.colorScheme.outline
                            .withValues(alpha: 0.2),
                        thumbColor: theme.colorScheme.primary,
                      ),
                      child: Slider(
                        value: ratio,
                        min: AppConstants.minToolbarRatio,
                        max: AppConstants.maxToolbarRatio,
                        onChanged: (value) {
                          setState(() {
                            _toolbarRatio = value;
                          });
                        },
                        onChangeEnd: (value) {
                          _saveToolbarRatio(value);
                        },
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 4),
              ],
            ),
          ),
          Divider(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
        ],
      ),
    );
  }

  /// Entry point for the markdown colour palette. The palette drives
  /// `{name:text}` runs and `==name:text==` highlights on both render
  /// surfaces; editing lives on its own page.
  Widget _buildColorsSection(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Same header shape as every other foldable section — a ListTile
          // here supplied its own text/icon colours and height, which made
          // this row read as a different kind of thing. It folds like its
          // neighbours; the actual navigation lives on the "Edit colors"
          // button inside the fold, same as any other settings entry point.
          _SectionHeader(
            icon: Icons.palette_outlined,
            title: l10n.markdownColorsTitle,
            expanded: _colorsExpanded,
            onTap: () =>
                _toggleSection(() => _colorsExpanded = !_colorsExpanded),
          ),
          _FoldableContent(
            expanded: _colorsExpanded,
            animate: _foldAnimationsEnabled,
            builder: (context) => Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: FocusRing(
                  within: true,
                  borderRadius: const BorderRadius.all(Radius.circular(1000)),
                  child: OutlinedButton.icon(
                    onPressed: () => AppNavigator.toMarkdownColors(context),
                    icon: const Icon(Icons.chevron_right, size: 18),
                    label: Text(l10n.editColors),
                  ),
                ),
              ),
            ),
          ),
          Divider(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
        ],
      ),
    );
  }

  /// Entry point for vocabulary autocomplete: the master switch and the door
  /// to the Autocomplete page, which holds every other option and the lists
  /// (D17 — eight rows and a try-it field do not fit a fold).
  ///
  /// Suggestions insert plain text, so turning this off never changes anything
  /// already written — it only stops the bar from appearing.
  Widget _buildVocabularySection(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Icons.auto_awesome_outlined,
            title: l10n.vocabularySection,
            expanded: _vocabularyExpanded,
            onTap: () => _toggleSection(
              () => _vocabularyExpanded = !_vocabularyExpanded,
            ),
          ),
          _FoldableContent(
            expanded: _vocabularyExpanded,
            animate: _foldAnimationsEnabled,
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                _switchRow(
                  context,
                  title: l10n.vocabularySuggestTerms,
                  value: _vocabularyEnabled,
                  onChanged: (value) {
                    setState(() => _vocabularyEnabled = value);
                    _saveVocabularyEnabled(value);
                  },
                ),
                // Enabled while suggestions are off, as the lists row on the
                // page is: the options can be set before the switch is on.
                AutomationId(
                  identifier: SemanticsIds.markdownAutocompleteOptions,
                  child: _RowFocusLine(
                    child: ListTile(
                      contentPadding: EditorSettingsMetrics.rowInsets,
                      title: Text(
                        l10n.vocabularyOptions,
                        style: theme.textTheme.bodyLarge,
                      ),
                      trailing: MacLayout.active
                          ? Icon(
                              Icons.chevron_right,
                              size: EditorSettingsMetrics.trailingGlyphSize,
                            )
                          : const FormChevron(),
                      onTap: _openAutocompleteSettings,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Divider(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
        ],
      ),
    );
  }

  Future<void> _saveVocabularyEnabled(bool value) async {
    final settings = await _getSettingsService();
    await settings.setVocabularySuggestionsEnabled(value);
  }

  Future<void> _openAutocompleteSettings() =>
      AppNavigator.toAutocompleteSettings(context);

  /// The switch is on the Autocomplete page too, so the one here is read
  /// again whenever a page above this one leaves — not only when this
  /// page's own push resolves: a relaunch that restores the Autocomplete
  /// page above this one pushed it with no tap here, and without this a
  /// change made there would leave the fold's switch stale.
  @override
  void didPopNext() {
    _reloadVocabularyEnabled();
  }

  Future<void> _reloadVocabularyEnabled() async {
    final settings = await _getSettingsService();
    final enabled = await settings.getVocabularySuggestionsEnabled();
    if (mounted) setState(() => _vocabularyEnabled = enabled);
  }

  Widget _buildMoneySection(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Icons.savings_outlined,
            title: l10n.moneySection,
            expanded: _moneyExpanded,
            onTap: () => _toggleSection(() => _moneyExpanded = !_moneyExpanded),
          ),
          _FoldableContent(
            expanded: _moneyExpanded,
            animate: _foldAnimationsEnabled,
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                // Master switch — the whole feature is opt-in.
                _switchRow(
                  context,
                  title: l10n.moneyLedgerEnabledLabel,
                  description: l10n.moneyLedgerEnabledDesc,
                  value: _moneyEnabled,
                  onChanged: (value) {
                    setState(() => _moneyEnabled = value);
                    _saveMoneyEnabled(value);
                  },
                ),
                // Dependent rows dim and go inert while the feature is
                // off — the values persist and apply once re-enabled. The keys
                // are held off as well as the finger: Space would write.
                ExcludeFocus(
                  excluding: !_moneyEnabled,
                  child: IgnorePointer(
                    ignoring: !_moneyEnabled,
                    child: Opacity(
                      opacity: _moneyEnabled ? 1.0 : 0.45,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _valueRow(
                            context,
                            identifier: SemanticsIds.markdownMoneyStart,
                            title: l10n.moneyStartBalance,
                            description: l10n.moneyStartBalanceDesc,
                            value: _formatMoneyCents(_moneyStartCents),
                            onTap: _editMoneyStartBalance,
                          ),
                          _valueRow(
                            context,
                            identifier: SemanticsIds.markdownMoneySymbol,
                            title: l10n.moneyCurrencySymbolLabel,
                            description: l10n.moneyCurrencySymbolDesc,
                            value: _moneySymbol.isEmpty ? '—' : _moneySymbol,
                            onTap: _editMoneyCurrencySymbol,
                          ),
                          // Symbol-after-amount toggle row
                          _switchRow(
                            context,
                            title: l10n.moneyCurrencySuffixLabel,
                            value: _moneySuffix,
                            onChanged: (value) {
                              setState(() => _moneySuffix = value);
                              _saveMoneySuffix(value);
                            },
                          ),
                          // Per-note currency row
                          Semantics(
                            container: true,
                            identifier: SemanticsIds.markdownPerNoteCurrency,
                            child: _RowFocusLine(
                              child: ListTile(
                                contentPadding: EditorSettingsMetrics.rowInsets,
                                title: Text(l10n.moneyPerNoteCurrency),
                                trailing: Icon(
                                  Icons.chevron_right,
                                  size: EditorSettingsMetrics.trailingGlyphSize,
                                ),
                                onTap: () =>
                                    AppNavigator.toNoteMoneyCurrency(context),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
          Divider(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
        ],
      ),
    );
  }

  /// A row of a title and a switch: on the Mac the whole row is the target, as
  /// in the kit, and its own height parts it from the next.
  ///
  /// The text takes what the switch leaves and wraps: a German title outgrows
  /// a 412 dp phone beside it, and a Row's overflow clips in release.
  Widget _switchRow(
    BuildContext context, {
    required String title,
    String? description,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final theme = Theme.of(context);
    final name = Text(title, style: theme.textTheme.bodyLarge);
    final caption = description == null
        ? null
        : Text(
            description,
            style: theme.textTheme.bodySmall?.copyWith(
              color: EditorSettingsMetrics.captionColor(theme.colorScheme),
            ),
          );

    if (MacLayout.active) {
      return _RowFocusLine(
        child: settingsSwitchRow(
          title: name,
          subtitle: caption,
          value: value,
          onChanged: onChanged,
          contentPadding: EdgeInsetsDirectional.only(
            start: RowMetrics.focusLineInset,
            end: FormMetrics.switchTrackMargin,
          ),
        ),
      );
    }
    return Row(
      children: [
        Expanded(
          child: caption == null
              ? name
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [name, caption],
                ),
        ),
        Transform.scale(
          scale: 0.8,
          child: Switch(value: value, onChanged: onChanged),
        ),
      ],
    );
  }

  /// A row whose value yields to its title: beside it while both fit,
  /// under the description once the value would squeeze the title to a
  /// word a line (S5 — German at 2.0). The theme hands the tile the value's
  /// style, so the tile measures the value as it draws it.
  Widget _valueRow(
    BuildContext context, {
    required String identifier,
    required String title,
    required String description,
    required String value,
    required VoidCallback onTap,
  }) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      identifier: identifier,
      child: ListTileTheme.merge(
        leadingAndTrailingTextStyle: theme.textTheme.bodyMedium?.copyWith(
          fontWeight: FontWeight.w500,
        ),
        child: _RowFocusLine(
          child: SettingsYieldingTile(
            contentPadding: EditorSettingsMetrics.rowInsets,
            title: HighlightedText(text: title),
            subtitle: HighlightedText(
              text: description,
              style: theme.textTheme.bodySmall?.copyWith(
                color: EditorSettingsMetrics.captionColor(theme.colorScheme),
              ),
            ),
            value: value,
            trailing: (maxWidth) => ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: Text(value),
            ),
            onTap: onTap,
          ),
        ),
      ),
    );
  }

  /// The utility registry is fixed at compile time, so this only becomes true
  /// if enough `UtilityButtonDefinition`s are added to make the list unwieldy.
  bool get _showUtilitySearch =>
      _utilityConfigs.length > AppConstants.listSearchThreshold;

  bool get _isFilteringUtilities =>
      _showUtilitySearch && _utilityQuery.trim().isNotEmpty;

  /// Utility buttons matching the search query, each paired with its index
  /// into [_utilityConfigs] so toggling visibility always hits the real entry.
  List<({UtilityButtonConfig config, int index})> get _filteredUtilityConfigs {
    final query = SettingsQuery.parse(_utilityQuery);
    final result = <({UtilityButtonConfig config, int index})>[];
    for (var i = 0; i < _utilityConfigs.length; i++) {
      final config = _utilityConfigs[i];
      if (_isFilteringUtilities &&
          !matchesSettingsQuery(query, [_utilityLabel(config.id)])) {
        continue;
      }
      result.add((config: config, index: i));
    }
    return result;
  }

  Widget _buildUtilityList(
    BuildContext context,
    List<({UtilityButtonConfig config, int index})> entries,
  ) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    if (entries.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Center(
          child: Text(
            l10n.noMatchesFound,
            style: TextStyle(
              fontSize: 14,
              color: EditorSettingsMetrics.captionColor(
                theme.colorScheme,
                phoneAlpha: 0.5,
              ),
            ),
          ),
        ),
      );
    }

    Widget buildCard(
      UtilityButtonConfig config,
      int globalIndex,
      int renderIndex,
    ) {
      final isLocked =
          UtilityButtonDefinition.getById(config.id)?.isLocked ?? false;
      return Opacity(
        key: ValueKey(config.id),
        opacity: config.isVisible ? 1.0 : 0.5,
        child: Semantics(
          container: true,
          identifier: SemanticsIds.markdownUtility(config.id),
          child: Card(
            margin: EdgeInsets.only(bottom: EditorSettingsMetrics.cardGap),
            child: ListTile(
              minTileHeight: EditorSettingsMetrics.cardMinHeight,
              minVerticalPadding: EditorSettingsMetrics.cardVerticalPadding,
              minLeadingWidth: 0,
              leading: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // No index on the phone: the list keeps
                  // `ReorderableListView`'s default drag there, a long press,
                  // and the icon is decoration that only has to read as active
                  // or greyed. On the Mac that default is a second handle at
                  // the row's end, and this one drags.
                  ReorderHandle(
                    index: MacLayout.active ? renderIndex : null,
                    enabled: !_isFilteringUtilities,
                  ),
                  Icon(
                    _utilityIcon(config.id),
                    size: EditorSettingsMetrics.glyphSize,
                    color: config.isVisible
                        ? theme.colorScheme.primary
                        : theme.colorScheme.onSurface.withValues(alpha: 0.4),
                  ),
                ],
              ),
              title: Text(_utilityLabel(config.id)),
              subtitle: Text(
                isLocked
                    ? l10n.alwaysVisible
                    : (config.isVisible ? l10n.visible : l10n.hidden),
                style: TextStyle(
                  fontSize: EditorSettingsMetrics.captionSize,
                  color: EditorSettingsMetrics.captionColor(theme.colorScheme),
                ),
              ),
              trailing: isLocked
                  ? Icon(
                      Icons.lock,
                      size: 18,
                      color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
                    )
                  : IconButton(
                      icon: Icon(
                        config.isVisible
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                      onPressed: () => _toggleUtilityVisibility(globalIndex),
                      tooltip: config.isVisible ? l10n.hide : l10n.show,
                    ),
            ),
          ),
        ),
      );
    }

    if (_isFilteringUtilities) {
      return Column(
        children: [
          for (var i = 0; i < entries.length; i++)
            buildCard(entries[i].config, entries[i].index, i),
        ],
      );
    }

    return ReorderableListView.builder(
      buildDefaultDragHandles: !MacLayout.active,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: entries.length,
      onReorderItem: _reorderUtility,
      itemBuilder: (context, index) =>
          buildCard(entries[index].config, entries[index].index, index),
    );
  }

  Widget _buildUtilityButtonsSection(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Icons.tune,
            title: l10n.utilityButtons,
            expanded: _utilityExpanded,
            onTap: () =>
                _toggleSection(() => _utilityExpanded = !_utilityExpanded),
          ),
          _FoldableContent(
            expanded: _utilityExpanded,
            animate: _foldAnimationsEnabled,
            builder: (context) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: 4),
                Padding(
                  padding: EditorSettingsMetrics.rowInsets,
                  child: Text(
                    l10n.utilityButtonsHint,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: EditorSettingsMetrics.captionColor(
                        theme.colorScheme,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                if (_showUtilitySearch) ...[
                  SettingsSearchField(
                    controller: _utilitySearchController,
                    hint: l10n.searchUtilityButtons,
                    onChanged: (value) => setState(() => _utilityQuery = value),
                  ),
                  const SizedBox(height: 8),
                  if (_isFilteringUtilities) ...[
                    ReorderLockedHint(
                      horizontalPadding: EditorSettingsMetrics.rowInsets.start,
                    ),
                    const SizedBox(height: 4),
                  ],
                ],
                _buildUtilityList(context, _filteredUtilityConfigs),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Divider(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
        ],
      ),
    );
  }

  Widget _buildGeneratorSection(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _SectionHeader(
            icon: Icons.bolt,
            title: l10n.generatorTitle,
            expanded: _generatorExpanded,
            onTap: () =>
                _toggleSection(() => _generatorExpanded = !_generatorExpanded),
          ),
          _FoldableContent(
            expanded: _generatorExpanded,
            animate: _foldAnimationsEnabled,
            // The menu hangs from the row, so it needs the row's context.
            builder: (context) => Builder(
              builder: (rowContext) => _valueRow(
                context,
                identifier: SemanticsIds.markdownGeneratorLimit,
                title: l10n.generatorLimit,
                description: l10n.generatorLimitDescription,
                value: l10n.generatorLines(_generatorMaxLines),
                onTap: () => _pickGeneratorLimit(rowContext),
              ),
            ),
          ),
          Divider(color: theme.colorScheme.outline.withValues(alpha: 0.2)),
        ],
      ),
    );
  }

  Future<void> _pickGeneratorLimit(BuildContext anchor) async {
    final l10n = AppLocalizations.of(context)!;
    final picked = await showFormMenu<int>(
      anchor,
      menuWidth: FormMetrics.menuWidth,
      selected: _generatorMaxLines,
      items: [
        for (final lines in SettingsKeys.generatorMaxLinesChoices)
          FormMenuItem(
            value: lines,
            label: l10n.generatorLines(lines),
            identifier: SemanticsIds.markdownGeneratorLimitItem(lines),
          ),
      ],
    );
    if (picked == null || !mounted) return;
    setState(() => _generatorMaxLines = picked);
    final settings = await _getSettingsService();
    await settings.setGeneratorMaxLines(picked);
  }

  /// The shortcuts section as slivers. Unlike the other sections it cannot be
  /// a single box: a shrink-wrapped list inside the page scroll view resolves
  /// `Scrollable.of` to its own dead viewport, which is what stopped a drag
  /// from scrolling the page.
  List<Widget> _buildShortcutSlivers(BuildContext context) {
    final theme = Theme.of(context);
    final filtered = _filteredShortcuts;
    final categories = _shortcutCategories;
    final showChips = categories.isNotEmpty || _hasUncategorizedShortcuts;
    // Short lists carry no search chrome; the threshold trips on its own as
    // the list grows.
    final showSearch = _shortcuts.length > AppConstants.listSearchThreshold;

    final slivers = <Widget>[
      SliverToBoxAdapter(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: _buildShortcutsHeader(context, filtered.length),
        ),
      ),
    ];

    if (!_shortcutsListMounted) {
      slivers.add(const SliverToBoxAdapter(child: SizedBox(height: 16)));
      return slivers;
    }

    slivers.add(
      SliverFadeTransition(
        opacity: _shortcutsFoldController,
        sliver: SliverMainAxisGroup(
          slivers: [
            if (showSearch || showChips)
              SliverPersistentHeader(
                pinned: true,
                delegate: _ShortcutFilterHeaderDelegate(
                  // The field's own height, which follows the text scale,
                  // and the padding the filter bar puts above and below it.
                  height:
                      (showSearch
                          ? SettingsSearchField.heightFor(context) +
                                _shortcutSearchPadding.vertical
                          : 0.0) +
                      (showChips ? 46.0 : 0.0),
                  background: MacLayout.active
                      ? theme.colorScheme.pageGround
                      : theme.colorScheme.surface,
                  child: _buildShortcutFilterBar(
                    context,
                    categories: categories,
                    showSearch: showSearch,
                    showChips: showChips,
                  ),
                ),
              ),
            if (_isFilteringShortcuts && filtered.isNotEmpty)
              SliverToBoxAdapter(child: const ReorderLockedHint()),
            _buildShortcutListSliver(context, filtered),
            SliverToBoxAdapter(
              child: SizedBox(height: EditorSettingsMetrics.shortcutListEnd),
            ),
          ],
        ),
      ),
    );

    return slivers;
  }

  Widget _buildShortcutsHeader(BuildContext context, int shownCount) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return _SectionHeader(
      icon: Icons.keyboard,
      title: l10n.markdownShortcuts,
      expanded: _shortcutsExpanded,
      onTap: _toggleShortcutsExpanded,
      beside: [
        if (_shortcuts.isNotEmpty) ...[
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
            decoration: BoxDecoration(
              color: theme.colorScheme.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              _isFilteringShortcuts
                  ? l10n.shortcutCountFiltered(shownCount, _shortcuts.length)
                  : '${_shortcuts.length}',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildShortcutFilterBar(
    BuildContext context, {
    required List<String> categories,
    required bool showSearch,
    required bool showChips,
  }) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showSearch)
          Padding(
            padding: _shortcutSearchPadding,
            child: SettingsSearchField(
              controller: _shortcutSearchController,
              hint: l10n.searchShortcuts,
              onChanged: (value) => setState(() => _shortcutQuery = value),
            ),
          ),
        if (showChips)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SizedBox(
              height: 38,
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          for (final category in categories)
                            _buildCategoryChip(
                              context,
                              label: category,
                              selected: _selectedCategories.contains(category),
                              onToggle: () => _toggleCategoryFilter(category),
                            ),
                          if (_hasUncategorizedShortcuts)
                            _buildCategoryChip(
                              context,
                              label: l10n.uncategorized,
                              selected: _uncategorizedSelected,
                              onToggle: _toggleUncategorizedFilter,
                            ),
                        ],
                      ),
                    ),
                  ),
                  // Always occupies its slot so activating a filter never
                  // shifts the chip row sideways.
                  ExcludeFocus(
                    excluding: !_isFilteringShortcuts,
                    child: IgnorePointer(
                      ignoring: !_isFilteringShortcuts,
                      child: AnimatedOpacity(
                        opacity: _isFilteringShortcuts ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 150),
                        child: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: TextButton(
                            onPressed: _clearShortcutFilters,
                            style: TextButton.styleFrom(
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                              ),
                            ),
                            child: Text(
                              l10n.clearFilters,
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: theme.colorScheme.primary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildCategoryChip(
    BuildContext context, {
    required String label,
    required bool selected,
    required VoidCallback onToggle,
  }) {
    final theme = Theme.of(context);

    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: FocusRing(
        within: true,
        borderRadius: BorderRadius.circular(8),
        child: FilterChip(
          label: Text(label),
          selected: selected,
          onSelected: (_) => onToggle(),
          showCheckmark: false,
          visualDensity: VisualDensity.compact,
          materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          labelStyle: theme.textTheme.bodySmall?.copyWith(
            fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
            color: selected
                ? theme.colorScheme.onSecondaryContainer
                : theme.colorScheme.onSurface,
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        ),
      ),
    );
  }

  Widget _buildShortcutListSliver(
    BuildContext context,
    List<({CustomMarkdownShortcut shortcut, int index})> filtered,
  ) {
    if (_shortcuts.isEmpty) {
      return SliverToBoxAdapter(child: _buildNoShortcutsState(context));
    }
    if (filtered.isEmpty) {
      return SliverToBoxAdapter(child: _buildNoMatchesState(context));
    }

    const padding = EdgeInsets.fromLTRB(16, 8, 16, 0);

    if (_isFilteringShortcuts) {
      return SliverPadding(
        padding: padding,
        sliver: SliverList.builder(
          itemCount: filtered.length,
          itemBuilder: (context, index) => _buildShortcutCard(
            context,
            filtered[index].shortcut,
            filtered[index].index,
            index,
            reorderable: false,
          ),
        ),
      );
    }

    return SliverPadding(
      padding: padding,
      sliver: SliverReorderableList(
        itemCount: filtered.length,
        proxyDecorator: reorderDragProxy,
        onReorderItem: (oldIndex, newIndex) {
          setState(() {
            final item = _shortcuts.removeAt(oldIndex);
            _shortcuts.insert(newIndex, item);
          });
          _saveShortcuts();
        },
        itemBuilder: (context, index) => _buildShortcutCard(
          context,
          filtered[index].shortcut,
          filtered[index].index,
          index,
          reorderable: true,
        ),
      ),
    );
  }

  /// A shortcut's own glyph, which comes drawn at the phone's size.
  Widget _shortcutGlyph(BuildContext context, CustomMarkdownShortcut shortcut) {
    final glyph = MarkdownSettingsUtils.buildShortcutIcon(context, shortcut);
    if (!MacLayout.active) return glyph;
    return SizedBox.square(
      dimension: EditorSettingsMetrics.glyphSize,
      child: FittedBox(child: glyph),
    );
  }

  Widget _buildShortcutCard(
    BuildContext context,
    CustomMarkdownShortcut shortcut,
    int globalIndex,
    int renderIndex, {
    required bool reorderable,
  }) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;
    final category = shortcut.category;
    final actions = {
      'category': RowAction(
        icon: Icons.label_outline,
        label: l10n.setCategory,
        onSelected: () => _setShortcutCategory(globalIndex),
      ),
      if (!shortcut.isDefault) ...{
        'edit': RowAction(
          icon: Icons.edit,
          label: l10n.edit,
          onSelected: () => _editShortcut(globalIndex),
        ),
        'delete': RowAction(
          icon: Icons.delete,
          label: l10n.delete,
          isDestructive: true,
          onSelected: () => _deleteShortcut(globalIndex),
        ),
      },
    };

    final card = Semantics(
      container: true,
      identifier: SemanticsIds.markdownShortcutRow(shortcut.id),
      child: Opacity(
        opacity: shortcut.isVisible ? 1.0 : 0.5,
        child: Card(
          margin: EdgeInsets.only(bottom: EditorSettingsMetrics.cardGap),
          child: SecondaryClickArea(
            // From the page's own context, which outlives a card.
            onPressed: MacLayout.active
                ? (at) => showRowActions(
                    this.context,
                    title: shortcut.localizedLabel(l10n),
                    actions: [...actions.values],
                    at: at,
                  )
                : null,
            child: ListTile(
              minTileHeight: EditorSettingsMetrics.cardMinHeight,
              minVerticalPadding: EditorSettingsMetrics.cardVerticalPadding,
              minLeadingWidth: 0,
              leading: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ReorderHandle(
                    index: reorderable ? renderIndex : null,
                    enabled: reorderable,
                  ),
                  _shortcutGlyph(context, shortcut),
                ],
              ),
              title: Wrap(
                spacing: 8,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(shortcut.localizedLabel(l10n)),
                  if (shortcut.isDefault)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withValues(alpha: 0.2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        l10n.defaultLabel,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: theme.colorScheme.primary,
                        ),
                      ),
                    ),
                  if (category != null && category.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.secondaryContainer.withValues(
                          alpha: 0.7,
                        ),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        category,
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: theme.colorScheme.onSecondaryContainer,
                        ),
                      ),
                    ),
                ],
              ),
              subtitle: Text(
                MarkdownSettingsUtils.getShortcutSubtitle(context, shortcut),
                style: TextStyle(
                  fontSize: EditorSettingsMetrics.captionSize,
                  color: EditorSettingsMetrics.captionColor(theme.colorScheme),
                ),
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AutomationId(
                    identifier: SemanticsIds.markdownShortcutVisibility(
                      shortcut.id,
                    ),
                    child: IconButton(
                      icon: Icon(
                        shortcut.isVisible
                            ? Icons.visibility
                            : Icons.visibility_off,
                      ),
                      onPressed: () => _toggleVisibility(globalIndex),
                      tooltip: shortcut.isVisible ? l10n.hide : l10n.show,
                    ),
                  ),
                  AutomationId(
                    identifier: SemanticsIds.markdownShortcutMenu(shortcut.id),
                    child: PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert),
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).showMenuTooltip,
                      onSelected: (id) => actions[id]?.onSelected(),
                      itemBuilder: (ctx) => [
                        for (final MapEntry(key: id, value: action)
                            in actions.entries)
                          PopupMenuItem(
                            height: EditorSettingsMetrics.menuItemHeight,
                            value: id,
                            child: Row(
                              children: [
                                Icon(
                                  action.icon,
                                  size: EditorSettingsMetrics.menuGlyphSize,
                                  color: action.isDestructive
                                      ? Colors.red
                                      : null,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  action.label,
                                  style: action.isDestructive
                                      ? const TextStyle(color: Colors.red)
                                      : null,
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    // On the Mac the handle alone lifts a card: there is no finger to hold it.
    if (!reorderable || MacLayout.active) {
      return KeyedSubtree(key: ValueKey(shortcut.id), child: card);
    }
    return ReorderableDelayedDragStartListener(
      key: ValueKey(shortcut.id),
      index: renderIndex,
      child: card,
    );
  }

  Widget _buildNoShortcutsState(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 48),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.keyboard,
              size: 64,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 16),
            Text(
              l10n.noCustomShortcutsYet,
              style: TextStyle(
                fontSize: 18,
                color: EditorSettingsMetrics.captionColor(
                  theme.colorScheme,
                  phoneAlpha: 0.5,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              MacLayout.words(
                phone: l10n.tapToAddShortcut,
                mac: l10n.tapToAddShortcutMac,
              ),
              style: TextStyle(
                fontSize: 14,
                color: EditorSettingsMetrics.captionColor(
                  theme.colorScheme,
                  phoneAlpha: 0.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNoMatchesState(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 40),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.search_off,
              size: 48,
              color: theme.colorScheme.onSurface.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 12),
            Text(
              l10n.noShortcutsMatchFilter,
              style: TextStyle(
                fontSize: 16,
                color: EditorSettingsMetrics.captionColor(
                  theme.colorScheme,
                  phoneAlpha: 0.5,
                ),
              ),
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: _clearShortcutFilters,
              child: Text(l10n.clearFilters),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // The subscription is a leaf's, so a page pushed above this one does
    // not rebuild the whole page (`RouteSubscription`).
    return RouteSubscription(
      observer: this,
      child: BlocListener<MarkdownBarBloc, MarkdownBarState>(
        listener: (context, state) {
          if (state is MarkdownBarLoaded) {
            setState(() {
              _profiles = state.profiles;
              _editingProfileId =
                  state.editingProfileId ?? state.activeProfileId;
              _shortcuts = List.from(state.currentShortcuts);
            });
          }
        },
        // The builders beneath read the theme of the context they are given.
        child: EditorSettingsScale(
          child: Builder(
            builder: (context) => LoadingScaffold(
              backgroundColor: Theme.of(context).colorScheme.pageGround,
              appBar: SettingsAppBar(
                title: AppLocalizations.of(context)!.markdownShortcuts,
                identifier: SemanticsIds.settingsBarMarkdown,
                actions: [
                  if (MacLayout.active)
                    IconButton(
                      icon: const Icon(Icons.add_rounded),
                      tooltip: AppLocalizations.of(context)!.toolbarNewShortcut,
                      onPressed: _addShortcut,
                    ),
                  IconButton(
                    icon: Icon(
                      _anySectionExpanded
                          ? Icons.unfold_less
                          : Icons.unfold_more,
                    ),
                    tooltip: _anySectionExpanded
                        ? AppLocalizations.of(context)!.collapseAll
                        : AppLocalizations.of(context)!.expandAll,
                    onPressed: () =>
                        _setAllSectionsExpanded(!_anySectionExpanded),
                  ),
                  AutomationId(
                    identifier: SemanticsIds.markdownBarMenu,
                    child: PopupMenuButton<String>(
                      icon: const Icon(Icons.more_vert),
                      tooltip: MaterialLocalizations.of(
                        context,
                      ).showMenuTooltip,
                      onSelected: (value) {
                        if (value == 'reset_all') {
                          _showResetDialog();
                        } else if (value == 'remove_custom') {
                          _showRemoveCustomDialog();
                        }
                      },
                      itemBuilder: (context) => [
                        PopupMenuItem(
                          height: EditorSettingsMetrics.menuItemHeight,
                          value: 'reset_all',
                          child: Row(
                            children: [
                              Icon(
                                Icons.refresh,
                                size: EditorSettingsMetrics.plainMenuGlyphSize,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppLocalizations.of(context)!.resetToDefault,
                              ),
                            ],
                          ),
                        ),
                        PopupMenuItem(
                          height: EditorSettingsMetrics.menuItemHeight,
                          value: 'remove_custom',
                          child: Row(
                            children: [
                              Icon(
                                Icons.delete_sweep,
                                size: EditorSettingsMetrics.plainMenuGlyphSize,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                AppLocalizations.of(context)!.removeAllCustom,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              // The id is what a flow swipes inside (`scroll-to --in`) to reach a
              // row below the fold.
              body: Semantics(
                identifier: SemanticsIds.markdownSettingsList,
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverToBoxAdapter(child: _buildProfileSelector(context)),
                    SliverToBoxAdapter(
                      child: _buildToolbarRatioAdjuster(context),
                    ),
                    SliverToBoxAdapter(child: _buildColorsSection(context)),
                    SliverToBoxAdapter(child: _buildMoneySection(context)),
                    SliverToBoxAdapter(child: _buildVocabularySection(context)),
                    SliverToBoxAdapter(
                      child: _buildUtilityButtonsSection(context),
                    ),
                    SliverToBoxAdapter(child: _buildGeneratorSection(context)),
                    ..._buildShortcutSlivers(context),
                  ],
                ),
              ),
              floatingActionButton: MacLayout.active
                  ? null
                  : FloatingActionButton(
                      onPressed: _addShortcut,
                      child: const Icon(Icons.add),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The Mac's focus line round a row of the page, which keeps
/// [EditorSettingsMetrics.rowInsets] inside it. The line alone says where the
/// keys are: under it Material's fill is clear, and what the pointer fills has
/// the line's corners.
class _RowFocusLine extends StatelessWidget {
  const _RowFocusLine({required this.child});

  final Widget child;

  static const BorderRadius _corners = BorderRadius.all(Radius.circular(8));

  @override
  Widget build(BuildContext context) => MacLayout.active
      ? FocusRing(
          borderRadius: _corners,
          child: Theme(
            data: Theme.of(context).copyWith(focusColor: Colors.transparent),
            child: ListTileTheme.merge(
              shape: const RoundedRectangleBorder(borderRadius: _corners),
              child: child,
            ),
          ),
        )
      : child;
}

/// The line a section folds by. On the Mac it is the kit's: a smaller title,
/// at least a pointer's target high, its chevron always at its end, and up
/// while the section is open, where the phone's is up while it is shut.
class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.icon,
    required this.title,
    required this.expanded,
    required this.onTap,
    this.beside,
  });

  final IconData icon;
  final String title;
  final bool expanded;
  final VoidCallback onTap;

  /// What stands right after the title; null for a title that has the line to
  /// itself.
  final List<Widget>? beside;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    // Flexible or expanded, as a German title outgrows a 412 dp phone beside
    // the icon and the chevron, and a Row's overflow clips in release.
    final name = Text(
      title,
      style: theme.textTheme.titleSmall?.copyWith(
        fontWeight: FontWeight.w600,
        fontSize: EditorSettingsMetrics.sectionTitleSize,
      ),
    );

    return _RowFocusLine(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Container(
          constraints: BoxConstraints(
            minHeight: EditorSettingsMetrics.sectionLineMinHeight,
          ),
          padding: EditorSettingsMetrics.rowInsets,
          child: Row(
            children: [
              Icon(
                icon,
                size: EditorSettingsMetrics.sectionGlyphSize,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(width: 8),
              ...switch (beside) {
                null => [Expanded(child: name)],
                final beside when MacLayout.active => [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(child: name),
                        ...beside,
                      ],
                    ),
                  ),
                ],
                final beside => [
                  Flexible(child: name),
                  ...beside,
                  const Spacer(),
                ],
              },
              AnimatedRotation(
                turns: expanded == MacLayout.active ? 0.5 : 0.0,
                duration: const Duration(milliseconds: 200),
                child: Icon(
                  Icons.expand_more,
                  size: EditorSettingsMetrics.trailingGlyphSize,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Pins the shortcut search field and category chips above the list while it
/// scrolls. Fixed extent — [minExtent] equals [maxExtent] so nothing resizes
/// under the finger.
class _ShortcutFilterHeaderDelegate extends SliverPersistentHeaderDelegate {
  final double height;
  final Color background;
  final Widget child;

  const _ShortcutFilterHeaderDelegate({
    required this.height,
    required this.background,
    required this.child,
  });

  @override
  double get minExtent => height;

  @override
  double get maxExtent => height;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return Material(
      color: background,
      child: SizedBox(height: height, child: child),
    );
  }

  @override
  bool shouldRebuild(covariant _ShortcutFilterHeaderDelegate oldDelegate) {
    return oldDelegate.height != height ||
        oldDelegate.background != background ||
        oldDelegate.child != child;
  }
}

/// Height-folds a settings section's content.
///
/// Unlike a `TweenAnimationBuilder` wrapped around a prebuilt child, this does
/// not build the content at all while the section is closed — `Align`'s
/// `heightFactor` only clips painting, so the old shape still constructed and
/// laid out every collapsed section on each rebuild. Content is built once per
/// parent rebuild and handed to `AnimatedBuilder` as its `child`, so animation
/// ticks never rebuild it.
///
/// [animate] is false until persisted fold state has loaded, so restoring it
/// snaps instead of playing five folds on entry.
class _FoldableContent extends StatefulWidget {
  final bool expanded;
  final bool animate;
  final WidgetBuilder builder;

  const _FoldableContent({
    required this.expanded,
    required this.animate,
    required this.builder,
  });

  @override
  State<_FoldableContent> createState() => _FoldableContentState();
}

class _FoldableContentState extends State<_FoldableContent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final CurvedAnimation _factor;
  late bool _contentMounted;

  @override
  void initState() {
    super.initState();
    _contentMounted = widget.expanded;
    _controller =
        AnimationController(
          vsync: this,
          duration: const Duration(milliseconds: 250),
          value: widget.expanded ? 1.0 : 0.0,
        )..addStatusListener((status) {
          if (status == AnimationStatus.dismissed && mounted) {
            setState(() => _contentMounted = false);
          }
        });
    _factor = CurvedAnimation(parent: _controller, curve: Curves.easeInOut);
  }

  @override
  void didUpdateWidget(covariant _FoldableContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expanded == oldWidget.expanded) return;
    if (!widget.animate) {
      _controller.value = widget.expanded ? 1.0 : 0.0;
      _contentMounted = widget.expanded;
      return;
    }
    if (widget.expanded) {
      _contentMounted = true;
      _controller.forward();
    } else {
      _controller.reverse();
    }
  }

  @override
  void dispose() {
    _factor.dispose();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_contentMounted) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: _factor,
      child: widget.builder(context),
      builder: (context, child) => ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: _factor.value,
          child: child,
        ),
      ),
    );
  }
}

/// Assigns the free-text category of a single shortcut. Categories already in
/// use are offered as chips so the taxonomy stays consistent without a
/// separate registry to maintain.
class _CategoryDialog extends StatefulWidget {
  final String initialValue;
  final List<String> existingCategories;

  const _CategoryDialog({
    required this.initialValue,
    required this.existingCategories,
  });

  @override
  State<_CategoryDialog> createState() => _CategoryDialogState();
}

class _CategoryDialogState extends State<_CategoryDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _applySuggestion(String category) {
    _controller.value = TextEditingValue(
      text: category,
      selection: TextSelection.collapsed(offset: category.length),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final l10n = AppLocalizations.of(context)!;

    return AlertDialog(
      title: Text(l10n.setCategory),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              maxLength: AppConstants.maxBarProfileNameLength,
              decoration: InputDecoration(
                labelText: l10n.shortcutCategory,
                hintText: l10n.categoryHint,
                border: const OutlineInputBorder(),
              ),
              onSubmitted: (value) => Navigator.pop(context, value),
            ),
            if (widget.existingCategories.isNotEmpty) ...[
              Text(
                l10n.existingCategories,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: EditorSettingsMetrics.captionColor(theme.colorScheme),
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: widget.existingCategories
                    .map(
                      (category) => ActionChip(
                        label: Text(category),
                        visualDensity: VisualDensity.compact,
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        labelStyle: theme.textTheme.bodySmall,
                        onPressed: () => _applySuggestion(category),
                      ),
                    )
                    .toList(),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, ''),
          child: Text(l10n.noCategory),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l10n.cancel),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, _controller.text),
          child: Text(l10n.save),
        ),
      ],
    );
  }
}
