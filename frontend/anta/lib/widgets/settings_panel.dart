import 'package:material_ui/material_ui.dart';

import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/dev_options.dart';
import '../models/nav_destination.dart';
import '../pages/alert_settings_page.dart';
import '../pages/autocomplete_settings_page.dart';
import '../pages/calendar_appearance_page.dart';
import '../pages/calendar_settings_page.dart';
import '../pages/database_settings_page.dart';
import '../pages/developer_options_page.dart';
import '../pages/fasting_settings_page.dart';
import '../pages/markdown_settings_page.dart';
import '../pages/settings_page.dart';
import '../pages/sync_settings_page.dart';
import '../services/shell_controller.dart';
import 'app_settings_dialogs.dart';
import 'split_panel.dart';

/// A page with what rebuilds it, as a [ShellController] takes them.
typedef _Seat = ({Widget page, NavDestination destination});

PagePlace _inColumn(ShellColumn? from) => PagePlace.section;
PagePlace _deeper(ShellColumn? from) => PagePlace.deeper;

/// Which pages Settings seats on the Mac: those of the column, and those that
/// lie over one of them. A page that is absent opens over the window.
const Map<Enum, PlaceRule> settingsPlaces = {
  NavDestinationKind.calendarSettings: _inColumn,
  NavDestinationKind.calendarAppearance: _inColumn,
  NavDestinationKind.fastingSettings: _inColumn,
  NavDestinationKind.alertSettings: _inColumn,
  NavDestinationKind.markdownSettings: _inColumn,
  NavDestinationKind.settings: _inColumn,
  NavDestinationKind.databaseSettings: _inColumn,
  NavDestinationKind.syncSettings: _inColumn,
  NavDestinationKind.developerOptions: _inColumn,
  NavDestinationKind.reportSettings: _deeper,
  NavDestinationKind.linkedViews: _deeper,
  NavDestinationKind.eventTemplates: _deeper,
  NavDestinationKind.markdownColors: _deeper,
  NavDestinationKind.noteBarAssignment: _deeper,
  NavDestinationKind.noteMoneyCurrency: _deeper,
  NavDestinationKind.autocompleteSettings: _deeper,
  NavDestinationKind.vocabularies: _deeper,
  UnstampedPage.shortcutEditor: _deeper,
  UnstampedPage.vocabularyEditor: _deeper,
};

/// The page a deeper one lies on where it is asked for from outside Settings,
/// whose own rows are what opens it otherwise.
const Map<NavDestinationKind, NavDestinationKind> _below = {
  NavDestinationKind.reportSettings: NavDestinationKind.calendarSettings,
  NavDestinationKind.linkedViews: NavDestinationKind.calendarSettings,
  NavDestinationKind.eventTemplates: NavDestinationKind.calendarSettings,
  NavDestinationKind.markdownColors: NavDestinationKind.markdownSettings,
  NavDestinationKind.noteBarAssignment: NavDestinationKind.markdownSettings,
  NavDestinationKind.noteMoneyCurrency: NavDestinationKind.markdownSettings,
  NavDestinationKind.autocompleteSettings: NavDestinationKind.markdownSettings,
  NavDestinationKind.vocabularies: NavDestinationKind.autocompleteSettings,
};

/// Settings on the Mac: a panel over the window, one at most (G1 to G3, G20 to
/// G25 of `docs/macos-settings.md`). `AppNavigator` opens it for whichever page
/// of it is asked for.
class SettingsPanelRoute extends SplitPanelRoute {
  /// Opened at [page], with what it lies on beneath it.
  SettingsPanelRoute.at(Widget page, NavDestination destination)
    : this._(_road(page, destination));

  /// Opened with nothing asked for: at the page of the column that was left
  /// last while the app runs, at first General.
  SettingsPanelRoute() : this._([_seatOf(_atFirst)]);

  SettingsPanelRoute._(List<_Seat> road)
    : super(road: road, places: settingsPlaces) {
    pages.addListener(_keepSection);
    _keepSection();
  }

  static NavDestinationKind _lastLeft = NavDestinationKind.settings;

  @visibleForTesting
  static void forgetLastLeft() => _lastLeft = NavDestinationKind.settings;

  static NavDestinationKind get _atFirst =>
      _lastLeft == NavDestinationKind.developerOptions &&
          !DevOptions.instance.developerModeUnlocked
      ? NavDestinationKind.settings
      : _lastLeft;

  void _keepSection() =>
      _lastLeft = pages.section?.kind ?? NavDestinationKind.settings;

  static List<_Seat> _road(Widget page, NavDestination destination) {
    final road = <_Seat>[(page: page, destination: destination)];
    var below = _below[destination.kind];
    while (below != null) {
      road.insert(0, _seatOf(below));
      below = _below[below];
    }
    return road;
  }

  static _Seat _seatOf(NavDestinationKind kind) =>
      (page: _pageOf(kind), destination: NavDestination(kind));

  /// The pages others lie on. The shortcuts are the bar bloc's, which the page
  /// reads by itself.
  static Widget _pageOf(NavDestinationKind kind) => switch (kind) {
    NavDestinationKind.calendarSettings => const CalendarSettingsPage(),
    NavDestinationKind.calendarAppearance => const CalendarAppearancePage(),
    NavDestinationKind.fastingSettings => const FastingSettingsPage(),
    NavDestinationKind.alertSettings => const AlertSettingsPage(),
    NavDestinationKind.markdownSettings => const MarkdownSettingsPage(
      allShortcuts: [],
    ),
    NavDestinationKind.autocompleteSettings => const AutocompleteSettingsPage(),
    NavDestinationKind.databaseSettings => const DatabaseSettingsPage(),
    NavDestinationKind.syncSettings => const SyncSettingsPage(),
    NavDestinationKind.developerOptions => const DeveloperOptionsPage(),
    _ => const SettingsPage(),
  };

  /// Goes to [page] for a caller from elsewhere, once the pages that leave by
  /// it have been asked, and answers false where something over the panel has
  /// the window: then it is not to be moved from under that.
  bool goTo(Widget page, NavDestination destination) {
    final isThere = pages
        .stackOf(ShellColumn.detail)
        .any((entry) => destination.isSamePlaceAs(entry.destination));
    final placed = isThere || !_below.containsKey(destination.kind)
        ? pages.place<void>(null, page, destination, null)
        : null;
    return (placed ??
            pages.placeRoad(
              _road(page, destination),
              column: ShellColumn.detail,
            )) !=
        null;
  }

  @override
  String get identifier => SemanticsIds.settingsPanel;

  @override
  String title(AppLocalizations l10n) => l10n.settingsHubTitle;

  /// Developer options has a row only while the mode is unlocked.
  @override
  Listenable get rowsChange => DevOptions.instance;

  @override
  List<SplitPanelGroup> groups(AppLocalizations l10n) => [
    (
      label: l10n.settingsSectionCalendar,
      rows: [
        _row(
          NavDestinationKind.calendarSettings,
          Icons.tune_rounded,
          l10n.calendarSettings,
        ),
        _row(
          NavDestinationKind.calendarAppearance,
          Icons.palette_rounded,
          l10n.calendarAppearanceSection,
        ),
        _row(
          NavDestinationKind.fastingSettings,
          Icons.restaurant_menu_rounded,
          l10n.fastingSettingsTitle,
        ),
        _row(
          NavDestinationKind.alertSettings,
          Icons.alarm_rounded,
          l10n.alertSettingsTitle,
        ),
      ],
    ),
    (
      label: l10n.settingsSectionNotes,
      rows: [
        _row(
          NavDestinationKind.markdownSettings,
          Icons.text_format_rounded,
          l10n.settingsRowEditor,
        ),
      ],
    ),
    (
      label: l10n.settingsSectionApp,
      rows: [
        _row(
          NavDestinationKind.settings,
          Icons.settings_rounded,
          l10n.settingsRowGeneral,
        ),
        SplitPanelRow.opens(
          identifier: SemanticsIds.settingsHubRow('language'),
          icon: Icons.language_rounded,
          label: l10n.languageSettings,
          onOpen: showLanguageDialog,
        ),
        SplitPanelRow.opens(
          identifier: SemanticsIds.settingsAppearance,
          icon: Icons.brightness_6_rounded,
          label: l10n.settingsRowTheme,
          onOpen: showThemeDialog,
        ),
        _row(
          NavDestinationKind.databaseSettings,
          Icons.storage_rounded,
          l10n.settingsRowDatabases,
        ),
        _row(
          NavDestinationKind.syncSettings,
          Icons.cloud_sync_rounded,
          l10n.sharingSettings,
        ),
        if (DevOptions.instance.developerModeUnlocked)
          _row(
            NavDestinationKind.developerOptions,
            Icons.developer_mode_rounded,
            l10n.developerOptions,
          ),
      ],
    ),
  ];

  /// A page of the column, by the id it has in the phone's hub.
  static SplitPanelRow _row(
    NavDestinationKind kind,
    IconData icon,
    String label,
  ) => SplitPanelRow.page(
    identifier: SemanticsIds.settingsHubRow(kind.name),
    icon: icon,
    label: label,
    place: NavDestination(kind),
    page: () => _pageOf(kind),
  );
}
