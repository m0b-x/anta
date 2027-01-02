import 'dart:async';

import 'package:anta/bloc/import_export/import_export_bloc.dart';
import 'package:anta/constants/app_theme.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/import_export_service.dart';
import 'package:anta/services/navigation_history_service.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/app_shell.dart';
import 'package:anta/widgets/second_click_area.dart';
import 'package:anta/widgets/share_notice_listener.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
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

/// A page that the Mac seats nowhere, neither in a column nor in a panel: it
/// covers the whole window, as on the phone.
const NavDestination overWindowPlace = NavDestination(
  NavDestinationKind.permissions,
);

/// The Mac's home as `main.dart` mounts it — the shell on the app's own
/// navigator, its history recorded — over stub pages, so a suite sees where a
/// page lands without the blocs a real one reads.
///
/// Its rules are the app's with those handed to it, and one for [cover].
class ShellHarness {
  ShellHarness({
    Widget root = const StubPage('root'),
    NavigationHistoryService? history,
    Map<Enum, PlaceRule> places = const {},
    ValueNotifier<bool>? isSidebarHidden,
  }) : controller = ShellController(
         root: root,
         isSidebarHidden: isSidebarHidden,
         places: {...shellPlaces, UnstampedPage.search: _deeper, ...places},
       ),
       history = history ?? NavigationHistoryService();

  final ShellController controller;
  final NavigationHistoryService history;
  final PageRouteRecorder routes = PageRouteRecorder();
  late AppShell _home;
  late final List<NavigatorObserver> _observers = [
    AppNavigator.routeObserver,
    NavigationHistoryObserver(history, shell: controller),
    SecondClickArea.routes,
    ShareNoticeListener.routes,
    routes,
  ];

  NavigatorState get navigator => AppNavigator.navigatorKey.currentState!;

  Future<void> pump(
    WidgetTester tester, {
    Size surface = const Size(1280, 800),
    Locale locale = const Locale('en'),
    TransitionBuilder? builder,
    ValueListenable<double>? leadingInset,
  }) async {
    useMacLayout(tester, surface: surface);
    await tester.pumpWidget(
      app(locale: locale, builder: builder, leadingInset: leadingInset),
    );
  }

  /// What [pump] mounts, for a suite that puts something around the app or
  /// draws it in another [theme]. The Mac layout is on by then; asked for once
  /// a test, for the harness ends with it.
  MaterialApp app({
    ThemeData? theme,
    Locale locale = const Locale('en'),
    TransitionBuilder? builder,
    ValueListenable<double>? leadingInset,
    bool debugBanner = true,
  }) {
    addTearDown(() {
      history.dispose();
      controller.dispose();
    });
    return _app(
      AppShell(controller: controller, leadingInset: leadingInset),
      theme: theme,
      locale: locale,
      builder: builder,
      debugBanner: debugBanner,
    );
  }

  /// Mounts [home] in the route the shell is already in, with the app in
  /// another [theme] or [locale] where it is given one.
  Future<void> remount(
    WidgetTester tester,
    AppShell home, {
    ThemeData? theme,
    Locale locale = const Locale('en'),
    TransitionBuilder? builder,
  }) => tester.pumpWidget(
    _app(home, theme: theme, locale: locale, builder: builder),
  );

  MaterialApp _app(
    AppShell home, {
    ThemeData? theme,
    Locale locale = const Locale('en'),
    TransitionBuilder? builder,
    bool debugBanner = true,
  }) {
    _home = home;
    return MaterialApp(
      navigatorKey: AppNavigator.navigatorKey,
      navigatorObservers: _observers,
      debugShowCheckedModeBanner: debugBanner,
      theme: theme ?? AppTheme.light(),
      localizationsDelegates: AppLocalizations.localizationsDelegates,
      supportedLocales: AppLocalizations.supportedLocales,
      locale: locale,
      // What the shell answers for. A suite whose pages use one hands its own,
      // which is the nearer.
      builder: (context, child) => BlocProvider<ImportExportBloc>(
        create: (_) => ImportExportBloc(service: NoImportExport()),
        child: SecondClickArea(
          child: builder == null ? child! : builder(context, child),
        ),
      ),
      // The route keeps its first builder, so a remount reaches it here.
      onGenerateRoute: (settings) =>
          ShellHomeRoute(settings: settings, builder: (_) => _home),
    );
  }

  /// Seats a stub as [place]'s section, the way a sidebar row's `toX` does.
  Future<Object?> open(NavDestination place, {Widget? page}) =>
      AppNavigator.rootPush<Object?>(
        page ?? StubPage(place.kind.name),
        destination: place,
      );

  static PagePlace _deeper(ShellColumn? from) => PagePlace.deeper;

  /// Seats [page] over the top page of the column [from], by default the one
  /// that has the section's page, and answers its entry.
  ColumnEntry cover(Widget page, {ShellColumn? from}) {
    unawaited(
      AppNavigator.rootPush<Object?>(
        page,
        kind: UnstampedPage.search,
        from: from,
      ),
    );
    return controller.stackOf(controller.landed!).last;
  }
}

/// [page] as a column seats it, for the suite of a page that asks only
/// whether it is in one: no shell is mounted around it.
Widget inAColumn(Widget page) {
  final controller = ShellController(root: page);
  addTearDown(controller.dispose);
  final entry = controller.stackOf(ShellColumn.list).single;
  return ShellSeat(
    seat: ColumnSeat(controller, ShellColumn.list, entry),
    child: page,
  );
}

/// For a shell over pages that export and import nothing: every call throws.
class NoImportExport extends Fake implements ImportExportService {}

class StubPage extends StatelessWidget {
  const StubPage(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) => Scaffold(body: Text('page $name'));
}
