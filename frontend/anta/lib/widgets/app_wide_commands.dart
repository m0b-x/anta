import 'dart:async';

import 'package:flutter/widgets.dart';

import '../services/app_commands.dart';
import '../services/app_navigator.dart';
import '../services/mac_window.dart';
import '../services/text_zoom.dart';
import 'about_anta.dart';
import 'app_menu_model.dart';
import 'app_places.dart';

/// What the app answers from anywhere, whatever page is shown. A page that
/// publishes one of these ids answers it instead.
Map<AppCommandId, AppCommandBinding> appWideCommands({
  required MacWindow window,
  required TextZoom zoom,
}) => {
  AppCommandId.about: AppCommandBinding(
    invoke: () => _open(window, showAboutAnta),
  ),
  // Not before the shell is there: neither page belongs over the onboarding.
  AppCommandId.settings: AppCommandBinding(
    invoke: () => _open(window, AppNavigator.toSettingsHub),
    isEnabled: _hasShell,
  ),
  AppCommandId.howToUse: AppCommandBinding(
    invoke: () => _open(window, AppNavigator.toGuideHub),
    isEnabled: _hasShell,
  ),
  AppCommandId.closeWindow: AppCommandBinding(
    invoke: () => unawaited(window.closeWindow()),
  ),
  AppCommandId.showWindow: AppCommandBinding(
    invoke: () => unawaited(window.show()),
  ),
  for (final place in AppPlace.values)
    commandTo(place): AppCommandBinding(
      invoke: () => _open(window, place.open),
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
  AppCommandId.undo: _inField(
    const UndoTextIntent(SelectionChangedCause.keyboard),
  ),
  AppCommandId.redo: _inField(
    const RedoTextIntent(SelectionChangedCause.keyboard),
  ),
  AppCommandId.cut: _inField(
    const CopySelectionTextIntent.cut(SelectionChangedCause.keyboard),
  ),
  AppCommandId.copy: _inField(CopySelectionTextIntent.copy),
  AppCommandId.paste: _inField(
    const PasteTextIntent(SelectionChangedCause.keyboard),
  ),
  AppCommandId.selectAll: _inField(
    const SelectAllTextIntent(SelectionChangedCause.keyboard),
  ),
};

bool _hasShell() => AppNavigator.shell != null;

/// Opens something in the window, which the menu bar outlives: closed or in
/// the Dock, it comes back first, or the choice would seem to do nothing.
void _open(MacWindow window, Future<void> Function(BuildContext) open) {
  final context = AppNavigator.navigatorKey.currentContext;
  if (context == null) return;
  if (WidgetsBinding.instance.lifecycleState == AppLifecycleState.hidden) {
    unawaited(window.show());
  }
  unawaited(open(context));
}

/// Go ▸ Back, the one place for it: today the way back from a page that lies
/// over the shell. A column's own way back joins here once the columns stack.
void _goBack() {
  unawaited(AppNavigator.navigatorKey.currentState?.maybePop());
}

bool _canGoBack() {
  final navigator = AppNavigator.navigatorKey.currentState;
  if (navigator == null || AppNavigator.shell == null) return false;
  final pages = AppNavigator.routeObserver.livePages(navigator);
  return pages.length > 1 && pages.last.isCurrent;
}

AppCommandBinding _inField(Intent intent) => AppCommandBinding(
  invoke: () {
    if (_focusedField() case final field?) Actions.maybeInvoke(field, intent);
  },
  isEnabled: () => _focusedField() != null,
);

/// The focus of the text field that has it, or null when something else does.
BuildContext? _focusedField() {
  final focused = FocusManager.instance.primaryFocus?.context;
  if (focused == null || !focused.mounted) return null;
  return focused.findAncestorWidgetOfExactType<EditableText>() == null
      ? null
      : focused;
}
