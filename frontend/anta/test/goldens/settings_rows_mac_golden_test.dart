@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/app_colors.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/utils/settings_search.dart';
import 'package:anta/widgets/settings_section_list.dart';
import 'package:anta/widgets/slider_setting_row.dart';

import '../widgets/support/layout_errors.dart';
import 'support/golden_matrix.dart';

/// The settings kit's rows on the Mac (`docs/macos-settings-spec.md` §4), one
/// of every kind, as wide as a pane of the Settings panel: 540 in the window
/// as it opens, 432 in the smallest one. In the two long languages, as large as
/// the zoom goes.
void main() {
  const cells = [
    GoldenCell(
      dark: false,
      locale: Locale('de'),
      textScale: 1.0,
      size: Size(540, 680),
      platform: TargetPlatform.macOS,
    ),
    GoldenCell(
      dark: true,
      locale: Locale('ro'),
      textScale: 1.0,
      size: Size(432, 800),
      platform: TargetPlatform.macOS,
    ),
    GoldenCell(
      dark: true,
      locale: Locale('de'),
      textScale: 2.0,
      size: Size(540, 1340),
      platform: TargetPlatform.macOS,
    ),
    GoldenCell(
      dark: false,
      locale: Locale('ro'),
      textScale: 2.0,
      size: Size(432, 1550),
      platform: TargetPlatform.macOS,
    ),
  ];

  for (final cell in cells) {
    testWidgets('settings rows on the Mac, ${cell.label}', (tester) async {
      setGoldenSurface(tester, cell);
      final errors = await layoutErrorsDuring(
        () => tester.pumpWidget(goldenApp(cell, home: const _Rows())),
      );
      expect(errors, isEmpty);
      await expectGolden('settings_rows_mac', cell);
    });
  }

  // The choices that wrap the most of all: at the zoom's end, in the smallest
  // window, an end label of three lines is a word from stacking.
  const wrapped = GoldenCell(
    dark: false,
    locale: Locale('ro'),
    textScale: 2.0,
    size: Size(432, 420),
    platform: TargetPlatform.macOS,
  );
  testWidgets('a choice that wraps on the Mac, ${wrapped.label}', (
    tester,
  ) async {
    setGoldenSurface(tester, wrapped);
    await tester.pumpWidget(goldenApp(wrapped, home: const _Wrapped()));
    await expectGolden('settings_choice_mac', wrapped);
  });
}

class _Wrapped extends StatelessWidget {
  const _Wrapped();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    SettingsEntry choice(String title, List<String> labels) => SettingsEntry(
      title: title,
      builder: (_, title, description) => settingsChoiceRow(
        title: title,
        description: description,
        value: 0,
        labels: labels.asMap(),
        onChanged: (_) {},
      ),
    );
    return Scaffold(
      body: SettingsSectionList(
        query: SettingsQuery.empty,
        sections: [
          SettingsSectionData(
            icon: Icons.sort_rounded,
            title: l10n.vocabularySectionRanking,
            entries: [
              choice(l10n.vocabularyMatching, [
                l10n.vocabularyMatchingStarts,
                l10n.vocabularyMatchingSmart,
                l10n.vocabularyMatchingLoose,
              ]),
              choice(l10n.vocabularyOrder, [
                l10n.vocabularyOrderListed,
                l10n.vocabularyOrderMostUsed,
              ]),
            ],
          ),
        ],
      ),
    );
  }
}

class _Rows extends StatelessWidget {
  const _Rows();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context)!;
    final colors = Theme.of(context).colorScheme;
    Icon glyph(IconData icon) => Icon(icon, color: colors.primary);
    return Scaffold(
      backgroundColor: colors.pageGround,
      body: SettingsSectionList(
        query: SettingsQuery.empty,
        onToggleSection: (_) {},
        collapsedSections: const {'week'},
        sections: [
          SettingsSectionData(
            id: 'cells',
            icon: Icons.tune_rounded,
            title: l10n.calendarAppearanceDayCellSection,
            entries: [
              SettingsEntry(
                title: l10n.calendarTodayStyleTitle,
                builder: (_, title, description) => settingsChoiceRow(
                  title: title,
                  description: description,
                  value: 0,
                  labels: {
                    0: l10n.todayStyleTonal,
                    1: l10n.todayStyleRing,
                    2: l10n.todayStyleFilled,
                  },
                  onChanged: (_) {},
                ),
              ),
              SettingsEntry(
                title: l10n.calendarHighlightWeekends,
                description: l10n.calendarHighlightWeekendsDesc,
                builder: (_, title, description) => settingsSwitchRow(
                  secondary: glyph(Icons.weekend_outlined),
                  title: title,
                  subtitle: description,
                  value: true,
                  onChanged: (_) {},
                ),
              ),
              SettingsEntry(
                title: l10n.vocabularySuggestTerms,
                builder: (_, title, description) => settingsSwitchRow(
                  secondary: glyph(Icons.auto_awesome_outlined),
                  title: title,
                  subtitle: description,
                  value: false,
                  onChanged: null,
                ),
              ),
              SettingsEntry(
                title: l10n.calendarTintConflictTitle,
                description: l10n.calendarTintConflictDesc,
                builder: (_, title, description) => settingsChoiceRow(
                  title: title,
                  description: description,
                  value: 1,
                  labels: {
                    0: l10n.calendarTintConflictEvent,
                    1: l10n.calendarTintConflictFasting,
                    2: l10n.calendarTintConflictBoth,
                  },
                  enabled: false,
                  onChanged: (_) {},
                ),
              ),
              SettingsEntry(
                title: l10n.restoreLocation,
                description: l10n.restoreLocationDesc,
                builder: (_, title, description) => settingsChoiceRow(
                  title: title,
                  description: description,
                  value: 2,
                  labels: {
                    0: l10n.restoreLocationOff,
                    1: l10n.restoreLocationNotes,
                    2: l10n.restoreLocationEverything,
                  },
                  onChanged: (_) {},
                ),
              ),
            ],
          ),
          SettingsSectionData(
            icon: Icons.view_agenda_rounded,
            title: l10n.calendarAppearanceMarkersSection,
            entries: [
              SettingsEntry(
                title: l10n.calendarMarkerStyleTitle,
                builder: (_, title, description) => settingsChoiceRow(
                  title: title,
                  description: description,
                  value: 0,
                  labels: {0: l10n.markerStyleBars, 1: l10n.markerStyleDots},
                  icons: const {
                    0: Icons.view_agenda_outlined,
                    1: Icons.more_horiz_rounded,
                  },
                  onChanged: (_) {},
                ),
              ),
              SettingsEntry(
                title: l10n.calendarMaxDayBars,
                description: l10n.calendarMaxDayBarsDesc(3),
                builder: (_, title, description) => SliderSettingRow(
                  title: title,
                  description: description,
                  value: 3,
                  min: 1,
                  max: 5,
                  divisions: 4,
                  captionStyle: const TextStyle(),
                  draftCaption: l10n.calendarMaxDayBarsDesc,
                  onCommit: (_) {},
                ),
              ),
              SettingsEntry(
                title: l10n.autoSaveInterval,
                description: l10n.autoSaveIntervalDesc(30),
                builder: (_, title, description) => settingsSliderRow(
                  title: title,
                  description: description,
                  value: 30,
                  min: 5,
                  max: 60,
                  divisions: 55,
                  semanticValue: l10n.autoSaveIntervalDesc,
                  onChanged: (_) {},
                ),
              ),
              SettingsEntry(
                title: l10n.calendarWeekStartTitle,
                builder: (_, title, description) => SettingsYieldingTile(
                  leading: glyph(Icons.view_week_outlined),
                  title: title,
                  value: l10n.systemDefault,
                  trailing: (_) => Text(l10n.systemDefault),
                  onTap: () {},
                ),
              ),
              SettingsEntry(
                title: l10n.removedHolidays,
                builder: (_, title, description) => ListTile(
                  leading: glyph(Icons.restore_rounded),
                  title: title,
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () {},
                ),
              ),
              SettingsEntry(
                title: l10n.resetToDefaults,
                titleStyle: TextStyle(color: colors.error),
                builder: (_, title, description) =>
                    ListTile(title: title, onTap: () {}),
              ),
            ],
          ),
          SettingsSectionData(
            id: 'week',
            icon: Icons.view_week_rounded,
            title: l10n.calendarAppearanceWeekSection,
            entries: [
              SettingsEntry(
                title: l10n.calendarShowWeekNumbers,
                builder: (_, title, description) => ListTile(title: title),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
