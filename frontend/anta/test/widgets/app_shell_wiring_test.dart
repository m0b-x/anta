import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The shell is the Mac's home only because `main.dart` mounts it, and no
/// widget test pumps the app root (see `keyboard_inset_wiring_test.dart`).
/// Every other suite mounts the shell itself, so its wiring is pinned as text.
void main() {
  final source = File('lib/main.dart').readAsStringSync();

  test('there is a controller on the Mac layout and none off it', () {
    expect(
      source,
      matches(
        RegExp(
          r'final ShellController\? _shell = MacLayout\.active\s*'
          r'\? ShellController\(root: _rootBrowser\)\s*'
          r': null;',
        ),
      ),
    );
  });

  test('the history observer is handed the controller, or no section is ever '
      'recorded', () {
    expect(
      source,
      matches(
        RegExp(
          r'NavigationHistoryObserver\(\s*'
          r'getIt<NavigationHistoryService>\(\),\s*'
          r'shell: _shell,?\s*\)',
        ),
      ),
    );
  });

  test('the shell is the home where there is a controller, and the root '
      'browser where there is none', () {
    // Off the Mac layout the app builds the route itself, as it always did; on
    // it the route is the one that refuses a pop.
    expect(
      source,
      matches(
        RegExp(
          r'\bhome: _shell == null \? _buildHome\(\) : null,\s*'
          r'onGenerateRoute: _shell == null\s*'
          r'\? null\s*'
          r': \(settings\) => ShellHomeRoute\(\s*'
          r'settings: settings,\s*'
          r'builder: \(_\) => _buildHome\(\),',
        ),
      ),
    );
    expect(
      source,
      matches(
        RegExp(
          r'final shell = _shell;\s*'
          r'return shell == null \? _rootBrowser : '
          r'AppShell\(controller: shell\);',
        ),
      ),
    );
  });
}
