import 'package:material_ui/material_ui.dart';

import '../constants/semantics_ids.dart';
import '../core/mac_layout.dart';
import '../l10n/app_localizations.dart';
import 'guide_book.dart';
import 'nav_destination.dart';

/// The languages there are to choose, null being the system's, each with the
/// name it has in itself: who cannot read the one the app speaks finds theirs
/// by that.
const List<({String? code, String? ownName})> appLanguages = [
  (code: null, ownName: null),
  (code: 'en', ownName: 'English'),
  (code: 'de', ownName: 'Deutsch'),
  (code: 'ro', ownName: 'Română'),
];

/// The sections of Settings' first page, in its order.
enum SettingsHubSection {
  calendar(Icons.calendar_month_rounded),
  notes(Icons.notes_rounded),
  app(Icons.apps_rounded),
  howTo(Icons.school_rounded);

  const SettingsHubSection(this.icon);

  final IconData icon;

  String title(AppLocalizations l10n) => switch (this) {
    calendar => l10n.settingsSectionCalendar,
    notes => l10n.settingsSectionNotes,
    app => l10n.settingsSectionApp,
    howTo => l10n.settingsSectionHowTo,
  };

  List<SettingsHubRow> get rows => [
    for (final row in SettingsHubRow.values)
      if (row.section == this) row,
  ];
}

/// What Settings opens, in order, with the words each row is found by: the one
/// list behind the phone's hub and the left column of the Mac's panel, so that
/// a page has the same name, glyph, id and keywords in both.
///
/// The names are the ids' (`SemanticsIds.settingsHubRow`) and frozen.
enum SettingsHubRow {
  calendarSettings(SettingsHubSection.calendar, Icons.tune_rounded),
  calendarAppearance(SettingsHubSection.calendar, Icons.palette_rounded),
  calendarCategories(SettingsHubSection.calendar, Icons.category_rounded),
  fastingSettings(SettingsHubSection.calendar, Icons.restaurant_menu_rounded),
  alertSettings(SettingsHubSection.calendar, Icons.alarm_rounded),
  markdownSettings(SettingsHubSection.notes, Icons.text_format_rounded),
  counterManagement(SettingsHubSection.notes, Icons.pin_rounded),
  settings(SettingsHubSection.app, Icons.settings_rounded),
  language(SettingsHubSection.app, Icons.language_rounded),
  theme(SettingsHubSection.app, Icons.brightness_6_rounded),
  databaseSettings(SettingsHubSection.app, Icons.storage_rounded),
  syncSettings(SettingsHubSection.app, Icons.cloud_sync_rounded),
  permissions(SettingsHubSection.app, Icons.verified_user_rounded),

  /// Listed only while the developer mode is unlocked.
  developerOptions(SettingsHubSection.app, Icons.developer_mode_rounded),

  // The books beside the calendar's guide (D10, D51 of
  // docs/guide-hub-roadmap.md), in the hub's order.
  calendarGuide(SettingsHubSection.howTo, Icons.school_rounded),
  notesGuide(SettingsHubSection.howTo, null, book: GuideBook.notes),
  syncGuide(SettingsHubSection.howTo, null, book: GuideBook.sync),
  appGuide(SettingsHubSection.howTo, null, book: GuideBook.app);

  const SettingsHubRow(this.section, this._icon, {this.book});

  final SettingsHubSection section;
  final IconData? _icon;

  /// The guide a row opens; the calendar's has a page of its own.
  final GuideBook? book;

  IconData get icon => _icon ?? book!.icon;

  /// Theme keeps the id it had in the drawer.
  String get identifier => this == theme
      ? SemanticsIds.settingsAppearance
      : SemanticsIds.settingsHubRow(name);

  /// The page of the Mac's pane, null for a row its column has not: the
  /// sidebar lists it, or the Help menu does, or nothing on a Mac needs it.
  NavDestination? get pane => switch (this) {
    calendarSettings => const NavDestination(
      NavDestinationKind.calendarSettings,
    ),
    calendarAppearance => const NavDestination(
      NavDestinationKind.calendarAppearance,
    ),
    fastingSettings => const NavDestination(NavDestinationKind.fastingSettings),
    alertSettings => const NavDestination(NavDestinationKind.alertSettings),
    markdownSettings => const NavDestination(
      NavDestinationKind.markdownSettings,
    ),
    settings => const NavDestination(NavDestinationKind.settings),
    language || theme => NavDestination.settingsPane(name),
    databaseSettings => const NavDestination(
      NavDestinationKind.databaseSettings,
    ),
    syncSettings => const NavDestination(NavDestinationKind.syncSettings),
    developerOptions => const NavDestination(
      NavDestinationKind.developerOptions,
    ),
    calendarCategories ||
    counterManagement ||
    permissions ||
    calendarGuide ||
    notesGuide ||
    syncGuide ||
    appGuide => null,
  };

  String title(AppLocalizations l10n) => switch (this) {
    calendarSettings => l10n.calendarSettings,
    calendarAppearance => l10n.calendarAppearanceSection,
    calendarCategories => l10n.calendarCategories,
    fastingSettings => l10n.fastingSettingsTitle,
    alertSettings => l10n.alertSettingsTitle,
    markdownSettings => l10n.settingsRowEditor,
    counterManagement => l10n.counterSettings,
    settings => l10n.settingsRowGeneral,
    language => l10n.languageSettings,
    theme => l10n.settingsRowTheme,
    databaseSettings => l10n.settingsRowDatabases,
    syncSettings => l10n.sharingSettings,
    permissions => l10n.permissionsTitle,
    developerOptions => l10n.developerOptions,
    calendarGuide => l10n.calendarGuideTitle,
    notesGuide || syncGuide || appGuide => book!.title(l10n),
  };

  /// What the row says its page holds. The Mac's column shows none of these
  /// and finds its rows by them all the same, but for the theme's, which
  /// speaks of the phone.
  String? caption(AppLocalizations l10n) => switch (this) {
    calendarSettings => l10n.settingsRowCalendarDesc,
    calendarAppearance => l10n.settingsRowAppearanceDesc,
    calendarCategories => l10n.calendarCategoriesRowDesc,
    fastingSettings => l10n.settingsRowFastingDesc,
    alertSettings => l10n.settingsRowAlertsDesc,
    markdownSettings => l10n.settingsRowEditorDesc,
    counterManagement => l10n.settingsRowCountersDesc,
    settings => l10n.settingsRowGeneralDesc,
    language => l10n.languageSettingsDesc,
    theme => MacLayout.active ? null : l10n.themeSettingsDesc,
    databaseSettings => l10n.settingsRowDatabasesDesc,
    syncSettings => l10n.settingsRowSharingDesc,
    permissions => l10n.permissionsRowDesc,
    developerOptions => l10n.developerOptionsDesc,
    calendarGuide => null,
    notesGuide || syncGuide || appGuide => book!.caption(l10n),
  };

  /// The section titles of the page a row opens (or, for a page without
  /// sections, the words its title and main nouns are), so they move with
  /// those sections: a slice that moves a section between pages edits these
  /// lists in the same change.
  List<String> keywords(AppLocalizations l10n) => switch (this) {
    calendarSettings => [
      l10n.calendarSection,
      l10n.calendarSettingsPagesSection,
      l10n.calendarFilteringSection,
      l10n.calendarEventsSection,
      l10n.holidayProfileTitle,
      l10n.removedHolidays,
      l10n.calendarShowFilterChips,
      l10n.calendarSavedFilterChipRows,
      l10n.eventTemplates,
      l10n.eventDescriptionLimit,
      l10n.calendarSuggestCategory,
      MacLayout.words(
        phone: l10n.calendarWheelSetsDate,
        mac: l10n.calendarWheelSetsDateMac,
      ),
      l10n.deleteAllEvents,
    ],
    calendarAppearance => [
      l10n.calendarAppearanceDayCellSection,
      l10n.calendarAppearanceMarkersSection,
      l10n.calendarAppearanceRailSection,
      l10n.calendarAppearanceWeekSection,
      l10n.calendarAppearanceColorSection,
      l10n.calendarAppearanceLabelsSection,
    ],
    calendarCategories => [l10n.createCategory, l10n.deleteCategory],
    // The page's rows and the schedule sheet's titles are named too:
    // "Orthodox" is a switch there and "months" lives in the sheet.
    fastingSettings => [
      l10n.fastingSectionTitle,
      l10n.fastingSectionTraditions,
      l10n.fastingTraditionOrthodox,
      l10n.fastingTraditionCatholic,
      l10n.fastingTraditionMuslim,
      l10n.fastingTraditionJewish,
      l10n.fastingLookRow,
      l10n.fastingOrthodoxGreatFasts,
      l10n.fastingPracticeRow,
      l10n.fastingWeekdayDaysTitle,
      l10n.fastingMonthsTitle,
      l10n.fastingExceptionsSkipTitle,
      l10n.calendarGuideHowItWorks,
      l10n.calendarGuidePageFasting,
    ],
    // The page's rows are named too: "snooze" is a row there, not a
    // section, and it must find this page. "Alerts" too: the title
    // says "Alert" and the matcher is a plain substring.
    alertSettings => [
      l10n.calendarAlertsSection,
      l10n.alertSettingsSectionDefaults,
      l10n.alertSettingsSectionTiming,
      l10n.permissionsTitle,
      l10n.calendarCategories,
      l10n.calendarGuideHowItWorks,
      l10n.calendarGuidePageAlerts,
      l10n.alertsDefaultTimed,
      l10n.alertsDefaultAllDay,
      l10n.alertsSound,
      l10n.alertsSnoozeLength,
      l10n.alertsNoticeLead,
      l10n.alertsSilenceAfter,
      l10n.alertsTestAlarm,
    ],
    markdownSettings => [
      l10n.markdownShortcuts,
      l10n.toolbarLayout,
      l10n.utilityButtons,
      l10n.markdownColorsTitle,
      l10n.vocabularySection,
      l10n.moneySection,
      l10n.generatorTitle,
      l10n.generatorLimit,
    ],
    counterManagement => [
      l10n.counterScope,
      l10n.startValue,
      l10n.resetCounter,
    ],
    settings => [
      l10n.startupSection,
      l10n.displaySection,
      l10n.editorSection,
      l10n.autoSaveSection,
      l10n.feedbackSection,
      l10n.deprecatedSection,
    ],
    language => [l10n.english, l10n.german, l10n.romanian],
    theme => [
      l10n.selectTheme,
      l10n.lightTheme,
      l10n.darkTheme,
      l10n.systemTheme,
    ],
    databaseSettings => [
      l10n.availableDatabases,
      l10n.createNewDatabase,
      l10n.importDatabase,
      l10n.shareDatabase,
      l10n.maintenance,
      l10n.dangerZone,
    ],
    syncSettings => [
      l10n.accountSection,
      l10n.syncSection,
      l10n.pairingSection,
      // The Sync section's own words, so "merge" or "download" finds
      // the page that holds them (final review U-8).
      for (final keyword in l10n.syncKeywords.split(','))
        if (keyword.trim().isNotEmpty) keyword.trim(),
    ],
    permissions => [
      l10n.permissionsEssentialSection,
      l10n.permissionsRecommendedSection,
      l10n.permissionsOptionsSection,
    ],
    developerOptions => [
      l10n.visualizationDebug,
      l10n.performanceMonitoring,
      l10n.editorDebug,
      l10n.storageData,
    ],
    calendarGuide => const [],
    // Found by their pages' titles.
    notesGuide ||
    syncGuide ||
    appGuide => [for (final topic in book!.topics) topic.title(l10n)],
  };

  /// The titles of the rows of [pane]'s page that [keywords] leaves out. The
  /// Mac's column finds the page by them too (G47 of `docs/macos-settings.md`),
  /// for a page has no search field of its own there; the phone's hub does
  /// not, whose pages have. A row that the Mac leaves out is not among them.
  List<String> rowTitles(AppLocalizations l10n) => switch (this) {
    calendarSettings => [
      l10n.calendarSettingsReportTitle,
      l10n.linkedViewsTitle,
    ],
    calendarAppearance => [
      l10n.calendarTodayStyleTitle,
      l10n.calendarHighlightWeekends,
      l10n.calendarEventTintTitle,
      l10n.calendarCellStyleTitle,
      l10n.calendarTintConflictTitle,
      l10n.calendarMarkerStyleTitle,
      l10n.calendarMaxDayBars,
      l10n.calendarMissedDisplayTitle,
      l10n.calendarDayRailStyleTitle,
      l10n.calendarMaxDayRailMarks,
      l10n.calendarDayRailBasePositionTitle,
      l10n.calendarWeekStartTitle,
      l10n.calendarShowWeekNumbers,
      l10n.calendarAccentColor,
      l10n.colorPaletteTitle,
      l10n.calendarShowRecurrenceLabels,
    ],
    alertSettings => [l10n.alertSettingsCategoriesRow],
    markdownSettings => [
      l10n.manageBarProfiles,
      l10n.perNoteBarAssignment,
      l10n.splitToolbar,
      l10n.pinUndoRedo,
      l10n.vocabularySuggestTerms,
      l10n.vocabularyOptions,
      l10n.moneyLedgerEnabledLabel,
      l10n.moneyStartBalance,
      l10n.moneyCurrencySymbolLabel,
      l10n.moneyCurrencySuffixLabel,
      l10n.moneyPerNoteCurrency,
    ],
    settings => [
      l10n.restoreLocation,
      l10n.showNotePreview,
      l10n.labelStyle,
      l10n.showStatsBar,
      l10n.liveMarkdownRendering,
      l10n.wordWrap,
      l10n.autoBreakLongLines,
      l10n.showLineNumbers,
      l10n.showCursorLine,
      l10n.autoSave,
      l10n.autoSaveInterval,
      l10n.confirmDelete,
      l10n.previewModeEnabled,
      l10n.showPreviewScrollbar,
      l10n.previewLinesPerChunk,
    ],
    language => [
      l10n.systemDefault,
      for (final (code: _, :ownName) in appLanguages) ?ownName,
    ],
    databaseSettings => [
      l10n.databaseStats,
      l10n.databaseLocation,
      l10n.openInFinder,
      l10n.optimizeDatabase,
      l10n.deleteAllData,
    ],
    syncSettings => [
      l10n.signInWithGoogle,
      l10n.syncThisDatabase,
      l10n.syncNow,
      l10n.syncAutomatic,
      l10n.syncStop,
      l10n.syncDeleteCloud,
      l10n.syncDeleteAccount,
      l10n.pairingNotPaired,
      l10n.pairingSignInFirst,
      l10n.dataNoticeSection,
      l10n.dataNoticeTitle,
    ],
    developerOptions => [
      l10n.colorMarkdownBlocks,
      l10n.showBlockBoundaries,
      l10n.showWhitespace,
      l10n.showAddButtonTrace,
      l10n.showRenderTime,
      l10n.showFpsCounter,
      l10n.showChunkIndicators,
      l10n.showRepaintRainbow,
      l10n.showCursorInfo,
      l10n.showSelectionDetails,
      l10n.logParserEvents,
      l10n.showNoteSize,
      l10n.showDatabaseStats,
    ],
    // All of them are words of [keywords].
    fastingSettings || theme => const [],
    calendarCategories ||
    counterManagement ||
    permissions ||
    calendarGuide ||
    notesGuide ||
    syncGuide ||
    appGuide => const [],
  };
}
