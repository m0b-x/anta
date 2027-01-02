import 'package:material_ui/material_ui.dart';

import '../constants/semantics_ids.dart';
import '../l10n/app_localizations.dart';
import '../models/dev_options.dart';
import '../models/nav_destination.dart';
import '../models/settings_catalogue.dart';
import '../pages/alert_settings_page.dart';
import '../pages/autocomplete_settings_page.dart';
import '../pages/calendar_appearance_page.dart';
import '../pages/calendar_settings_page.dart';
import '../pages/database_settings_page.dart';
import '../pages/developer_options_page.dart';
import '../pages/fasting_settings_page.dart';
import '../pages/language_theme_settings_pages.dart';
import '../pages/markdown_settings_page.dart';
import '../pages/settings_page.dart';
import '../pages/sync_settings_page.dart';
import '../services/shell_controller.dart';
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
  // Language and Theme (`NavDestination.settingsPane`), and never the phone's
  // hub: whoever asks for that gets the panel.
  NavDestinationKind.settingsHub: _inColumn,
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
  SettingsPanelRoute()
    : this._([(page: _pageOf(_atFirst), destination: _atFirst)]);

  SettingsPanelRoute._(List<_Seat> road)
    : super(road: road, places: settingsPlaces) {
    pages.addListener(_keepSection);
    _keepSection();
  }

  static const NavDestination _general = NavDestination(
    NavDestinationKind.settings,
  );
  static NavDestination _lastLeft = _general;

  @visibleForTesting
  static void forgetLastLeft() => _lastLeft = _general;

  static NavDestination get _atFirst =>
      _lastLeft.kind == NavDestinationKind.developerOptions &&
          !DevOptions.instance.developerModeUnlocked
      ? _general
      : _lastLeft;

  void _keepSection() => _lastLeft = pages.section ?? _general;

  static List<_Seat> _road(Widget page, NavDestination destination) {
    final road = [_known(page, destination)];
    var below = _below[destination.kind];
    while (below != null) {
      road.insert(0, _seatOf(below));
      below = _below[below];
    }
    return road;
  }

  static _Seat _seatOf(NavDestinationKind kind) =>
      (page: _pageOf(NavDestination(kind)), destination: NavDestination(kind));

  /// General for a pane that the column has no row for (G52).
  static _Seat _known(Widget page, NavDestination destination) =>
      destination.kind == NavDestinationKind.settingsHub &&
          !SettingsHubRow.values.any(
            (row) => destination.isSamePlaceAs(row.pane),
          )
      ? _seatOf(NavDestinationKind.settings)
      : (page: page, destination: destination);

  /// The pages others lie on. The shortcuts are the bar bloc's, which the page
  /// reads by itself.
  static Widget _pageOf(NavDestination place) => switch (place.kind) {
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
    NavDestinationKind.settingsHub
        when place.isSamePlaceAs(SettingsHubRow.language.pane) =>
      const LanguageSettingsPage(),
    NavDestinationKind.settingsHub
        when place.isSamePlaceAs(SettingsHubRow.theme.pane) =>
      const ThemeSettingsPage(),
    _ => const SettingsPage(),
  };

  /// Goes to [page] for a caller from elsewhere, once the pages that leave by
  /// it have been asked, and answers false where something over the panel has
  /// the window: then it is not to be moved from under that.
  bool goTo(Widget page, NavDestination destination) {
    (:page, :destination) = _known(page, destination);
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
    for (final section in SettingsHubSection.values)
      if ([
            for (final row in section.rows)
              if (row != SettingsHubRow.developerOptions ||
                  DevOptions.instance.developerModeUnlocked)
                if (row.pane case final pane?)
                  SplitPanelRow.page(
                    identifier: row.identifier,
                    icon: row.icon,
                    label: row.title(l10n),
                    caption: row.caption(l10n),
                    keywords: [...row.keywords(l10n), ...row.rowTitles(l10n)],
                    place: pane,
                    page: () => _pageOf(pane),
                  ),
          ]
          case final rows when rows.isNotEmpty)
        (label: section.title(l10n), rows: rows),
  ];

  @override
  SplitPanelSearch search(AppLocalizations l10n) => (
    hint: l10n.settingsHubSearchHint,
    identifier: SemanticsIds.settingsHubSearch,
  );
}
