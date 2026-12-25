import 'package:anta/constants/app_theme.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/navigation_history_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../support/mac_layout_variant.dart';
import 'page_route_recorder.dart';

const NavDestination calendarPlace = NavDestination(
  NavDestinationKind.calendar,
);
const NavDestination allNotesPlace = NavDestination(
  NavDestinationKind.allNotes,
);
const NavDestination recentPlace = NavDestination(
  NavDestinationKind.recentNotes,
);
const NavDestination settingsPlace = NavDestination(
  NavDestinationKind.settings,
);

/// The Mac's home as `main.dart` mounts it — the shell on the app's own
/// navigator, its history recorded — over stub pages, so a suite sees where a
/// page lands without the blocs a real one reads.
class ShellHarness {
  ShellHarness({
    Widget root = const StubPage('root'),
    NavigationHistoryService? history,
  }) : controller = ShellController(root: root),
       history = history ?? NavigationHistoryService();

  final ShellController controller;
  final NavigationHistoryService history;
  final PageRouteRecorder routes = PageRouteRecorder();

  NavigatorState get navigator => AppNavigator.navigatorKey.currentState!;

  Future<void> pump(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    TransitionBuilder? builder,
  }) async {
    useMacLayout(tester, surface: surface);
    addTearDown(() {
      history.dispose();
      controller.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: AppNavigator.navigatorKey,
        navigatorObservers: [
          AppNavigator.routeObserver,
          NavigationHistoryObserver(history, shell: controller),
          routes,
        ],
        theme: AppTheme.light(),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        locale: locale,
        builder: builder,
        home: AppShell(controller: controller),
      ),
    );
  }

  /// Seats a stub as [place]'s section, the way a sidebar row's `toX` does.
  Future<Object?> open(NavDestination place, {Widget? page}) =>
      AppNavigator.rootPush<Object?>(
        page ?? StubPage(place.kind.name),
        destination: place,
      );
}

class StubPage extends StatelessWidget {
  const StubPage(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => Scaffold(body: Text('page $name'));
}
