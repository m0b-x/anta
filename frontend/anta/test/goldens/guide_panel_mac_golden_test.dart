@Tags(['golden'])
library;

import 'dart:async';

import 'package:anta/constants/calendar_categories.dart';
import 'package:anta/constants/shell_metrics.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/calendar_guide_content.dart';
import 'package:anta/pages/calendar_guide_practice_page.dart';
import 'package:anta/pages/calendar_guide_topic_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/category_service.dart';
import 'package:anta/widgets/guide_panel.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';

import '../widgets/support/layout_errors.dart';
import '../widgets/support/settings_panes_harness.dart';
import 'support/golden_matrix.dart';

/// The Mac's guides over the window: a guide with its column, a page of one
/// with its "Try it" card, the practice calendar, and what a search finds.
void main() {
  final app = SettingsPanesHarness()..register();

  setUpAll(() async {
    for (final locale in AppLocalizations.supportedLocales) {
      await initializeDateFormatting(locale.languageCode);
    }
  });
  setUp(GuidePanelRoute.forgetLastLeft);
  tearDown(() {
    CategoryService.reset();
    CalendarCategories.updateCache(const []);
  });

  /// The smallest window in the dark as well, where the panel is narrowest.
  const smallDark = GoldenCell(
    dark: true,
    locale: Locale('de'),
    textScale: 1.0,
    size: Size(ShellMetrics.windowMinWidth, ShellMetrics.windowMinHeight),
    platform: TargetPlatform.macOS,
  );

  BuildContext root() => AppNavigator.navigatorKey.currentContext!;

  /// The day the demos are seeded around.
  DateTime now() => DateTime(2026, 10, 14, 10);
  void openAt(Widget page) =>
      unawaited(GuidePanelRoute.at(page, null).open(app.shell.navigator));

  final surfaces = <({String name, void Function() open, String? search})>[
    (
      name: 'guide_panel_mac',
      open: () => unawaited(AppNavigator.toGuideHub(root())),
      search: null,
    ),
    (
      name: 'guide_panel_mac_page',
      open: () => openAt(
        CalendarGuideTopicPage(topic: CalendarGuideTopic.events, now: now),
      ),
      search: null,
    ),
    (
      name: 'guide_panel_mac_practice',
      open: () => openAt(CalendarGuidePracticePage(now: now)),
      search: null,
    ),
    (
      name: 'guide_panel_mac_search',
      open: () => unawaited(AppNavigator.toGuideHub(root())),
      search: 'backup',
    ),
  ];

  for (final cell in [...macGoldenCells, smallDark]) {
    for (final (:name, :open, :search) in surfaces) {
      testWidgets('$name, ${cell.label}', (tester) async {
        setGoldenSurface(tester, cell);
        final errors = await layoutErrorsDuring(() async {
          await tester.pumpWidget(
            BlocProvider.value(
              value: app.appSettings,
              child: goldenShellApp(cell, app.shell),
            ),
          );
          open();
          await app.settle(tester);
          if (search != null) {
            await app.search(tester, search);
          }
        });
        expect(errors, isEmpty);
        await expectGolden(name, cell);
        await tester.pumpWidget(const SizedBox.shrink());
      });
    }
  }
}
