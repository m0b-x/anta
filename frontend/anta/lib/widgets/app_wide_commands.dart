import 'dart:async';

import 'package:flutter/widgets.dart';

import '../services/app_commands.dart';
import '../services/app_navigator.dart';
import '../services/mac_window.dart';
import '../services/text_zoom.dart';
import 'about_anta.dart';
import 'app_menu_model.dart';
import 'app_places.dart';
import 'split_panel.dart';

/// What the app answers from anywhere, whatever page is shown, where no page
/// publishes the id itself. Edit's six are not among them: the widget with the
/// keys answers those (`AppCommands.read`).
Map<AppCommandId, AppCommandBinding> appWideCommands({
  required MacWindow window,
  required TextZoom zoom,
}) => {
  AppCommandId.about: AppCommandBinding(invoke: () => _open(showAboutAnta)),
  // Not before the shell is there: neither page belongs over the onboarding.
  AppCommandId.settings: AppCommandBinding(
    invoke: () => _open(AppNavigator.toSettingsHub),
    isEnabled: () => _hasShell() && !AppNavigator.isSettingsOpen,
  ),
  AppCommandId.howToUse: AppCommandBinding(
    invoke: () => _open(AppNavigator.toGuideHub),
    isEnabled: () => _hasShell() && !AppNavigator.isGuideHubOnTop,
  ),
  // Both under a popup too, as the red button and the Dock work there.
  AppCommandId.closeWindow: AppCommandBinding(
    invoke: () => unawaited(window.closeWindow()),
    worksInPopups: true,
  ),
  AppCommandId.showWindow: AppCommandBinding(
    invoke: () => unawaited(window.show()),
    worksInPopups: true,
  ),
  for (final place in AppPlace.values)
    commandTo(place): AppCommandBinding(
      invoke: () => _open(place.open),
      isEnabled: () => AppNavigator.shell?.isInFront ?? false,
    ),
  AppCommandId.goBack: const AppCommandBinding(
    invoke: _goBack,
    isEnabled: _canGoBack,
  ),
  AppCommandId.zoomIn: AppCommandBinding(
    invoke: zoom.zoomIn,
    isEnabled: () => zoom.canZoomIn,
  ),
  AppCommandId.zoomOut: AppCommandBinding(
    invoke: zoom.zoomOut,
    isEnabled: () => zoom.canZoomOut,
  ),
  AppCommandId.actualSize: AppCommandBinding(invoke: zoom.reset),
};

bool _hasShell() => AppNavigator.shell != null;

void _open(Future<void> Function(BuildContext) open) {
  final context = AppNavigator.navigatorKey.currentContext;
  if (context != null) unawaited(open(context));
}

/// Go ▸ Back, the one place for it: out of a page over the shell, else back in
/// a column.
void _goBack() {
  if (_isUnderPage) {
    unawaited(AppNavigator.navigatorKey.currentState!.maybePop());
  } else {
    unawaited(AppNavigator.goBack());
  }
}

bool _canGoBack() => _isUnderPage || AppNavigator.canGoBack;

/// Whether a page on a route of its own lies over the shell, with nothing over
/// it. A panel of pages is none: it goes back in its pane, as a column does.
bool get _isUnderPage {
  final navigator = AppNavigator.navigatorKey.currentState;
  if (navigator == null || AppNavigator.shell == null) return false;
  final pages = AppNavigator.routeObserver.livePages(navigator);
  return pages.length > 1 &&
      pages.last.isCurrent &&
      pages.last is! SplitPanelRoute;
}
