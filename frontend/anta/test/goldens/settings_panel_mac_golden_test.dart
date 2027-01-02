@Tags(['golden'])
library;

import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/models/dev_options.dart';
import 'package:anta/models/settings_catalogue.dart';
import 'package:anta/widgets/calendar_appearance_preview.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/settings_panes_harness.dart';
import 'support/golden_matrix.dart';

/// The Mac's Settings over the window: the column with its search field, and
/// each page this stream built for the pane.
void main() {
  final settings = SettingsPanesHarness()..register();

  /// The smallest window in the dark as well, where the panel is narrowest.
  const smallDark = GoldenCell(
    dark: true,
    locale: Locale('de'),
    textScale: 1.0,
    size: Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
    platform: TargetPlatform.macOS,
  );
  const cells = [...macGoldenCells, smallDark];

  Future<void> draw(
    WidgetTester tester,
    GoldenCell cell,
    String surface,
    SettingsHubRow row, {
    String search = '',
  }) async {
    setGoldenSurface(tester, cell);
    final errors = await layoutErrorsDuring(() async {
      await tester.pumpWidget(
        BlocProvider.value(
          value: settings.appSettings,
          child: goldenShellApp(cell, settings.shell),
        ),
      );
      await settings.openOver(tester, row: row);
      if (search.isNotEmpty) await settings.search(tester, search);
      // The week it draws is this one.
      final preview = find.byType(CalendarAppearancePreview);
      if (preview.evaluate().isNotEmpty) {
        Scrollable.of(
          tester.element(preview),
        ).position.jumpTo(tester.getSize(preview).height + 16);
        await tester.pump();
        expect(preview.hitTestable(), findsNothing);
      }
    });
    expect(errors, isEmpty);
    await expectGolden(surface, cell);
  }

  for (final cell in cells) {
    testWidgets('Settings on the Mac, ${cell.label}', (tester) async {
      await draw(tester, cell, 'settings_panel_mac', SettingsHubRow.settings);
    });

    testWidgets('Settings searched, ${cell.label}', (tester) async {
      await draw(
        tester,
        cell,
        'settings_panel_mac_search',
        SettingsHubRow.calendarSettings,
        search: switch (cell.locale.languageCode) {
          'de' => 'Feiertag',
          'ro' => 'sărbători',
          _ => 'holiday',
        },
      );
    });
  }

  testWidgets('Settings on the Mac, ${settingsLargeTextCell.label}', (
    tester,
  ) async {
    await draw(
      tester,
      settingsLargeTextCell,
      'settings_panel_mac',
      SettingsHubRow.settings,
    );
  });

  for (final row in const [
    SettingsHubRow.language,
    SettingsHubRow.theme,
    SettingsHubRow.calendarSettings,
    SettingsHubRow.calendarAppearance,
    SettingsHubRow.fastingSettings,
    SettingsHubRow.developerOptions,
  ]) {
    for (final cell in macGoldenCells.skip(1)) {
      testWidgets('${row.name} on the Mac, ${cell.label}', (tester) async {
        DevOptions.instance.developerModeUnlocked =
            row == SettingsHubRow.developerOptions;
        await draw(tester, cell, 'settings_panel_mac_${row.name}', row);
      });
    }
  }
}
