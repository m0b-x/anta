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
          r'\? ShellController\(\s*'
          r'root: _rootBrowser,\s*'
          r'isSidebarHidden: SidebarHidden\.instance,\s*\)\s*'
          r': null;',
        ),
      ),
    );
  });

  test('the kept state of the sidebar is read before the home shows, on the '
      'Mac layout alone', () {
    expect(
      source,
      matches(
        RegExp(
          r'if \(MacLayout\.active\) await SidebarHidden\.instance\.restore\(\);'
          r'\s*'
          r'if \(mounted\) \{\s*'
          r'setState\(\(\) => _showOnboarding = ',
        ),
      ),
    );
  });

  test("the calendar's own bars imply no arrow in a column, and as ever "
      'elsewhere', () {
    for (final page in ['', '_overview', '_report', '_checks']) {
      expect(
        File('lib/pages/calendar${page}_page.dart').readAsStringSync(),
        contains('automaticallyImplyLeading: ShellSeat.of(context) == null,'),
        reason: 'calendar$page',
      );
    }
  });

  test("and they leave their glyphs' colour to the column's toolbar", () {
    for (final page in ['', '_overview', '_report', '_checks']) {
      expect(
        File('lib/pages/calendar${page}_page.dart').readAsStringSync(),
        allOf(
          contains('iconTheme: ToolbarEndsBar.glyphs(context),'),
          contains('actionsIconTheme: ToolbarEndsBar.glyphs(context),'),
        ),
        reason: 'calendar$page',
      );
    }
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

  test('second clicks are caught above the navigator, whose routes they are '
      'told of', () {
    expect(source, contains('if (MacLayout.active) SecondClickArea.routes,'));
    expect(source, contains(RegExp(r'child: SecondClickArea\(\s*child: App')));
  });

  test('the shell is the home where there is a controller, and the root '
      'browser where there is none', () {
    // Off the Mac layout the app builds the route itself, as it always did; on
    // it the route is the one that refuses a pop, and it is built for the
    // default name alone: another name would mount a second shell.
    expect(
      source,
      matches(
        RegExp(
          r'\bhome: _shell == null \? _buildHome\(\) : null,\s*'
          r'onGenerateRoute: _shell == null\s*'
          r'\? null\s*'
          r': \(settings\) =>\s*settings\.name == Navigator\.defaultRouteName\s*'
          r'\? ShellHomeRoute\(\s*'
          r'settings: settings,\s*'
          r'builder: \(_\) => _buildHome\(\),\s*'
          r'\)\s*'
          r': null,',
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

  test("every AppBar keeps clear of the toolbar line's reserved ends", () {
    final bars = <String, (int, int)>{};
    for (final folder in ['lib/pages', 'lib/widgets']) {
      for (final entity in Directory(folder).listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final source = entity.readAsStringSync();
        // Built, or picked by its constructor to be.
        final raw = RegExp(
          r'\b(Sliver)?AppBar(\.new\b|(\.\w+)?\()',
        ).allMatches(source);
        if (raw.isEmpty) continue;
        bars[entity.path.replaceAll(r'\', '/')] = (
          raw.length,
          RegExp(r'\bToolbarEnds(Bar|Inset)\(').allMatches(source).length,
        );
      }
    }
    expect(
      bars,
      {
        'lib/pages/calendar_page.dart': (1, 1),
        'lib/pages/calendar_overview_page.dart': (1, 1),
        'lib/pages/calendar_report_page.dart': (1, 1),
        'lib/pages/calendar_checks_page.dart': (1, 1),
        'lib/widgets/unified_app_bars.dart': (2, 2),
        'lib/widgets/folder_sliver_app_bar.dart': (1, 1),
        'lib/widgets/search_field_app_bar.dart': (1, 1),
        'lib/widgets/calendar_guide_bar.dart': (1, 1),
      },
      reason:
          "On the Mac a raw bar lies under the window's buttons, on a page "
          'over the window and in a column while the sidebar is away. Take one '
          'of unified_app_bars.dart, or wrap it in a ToolbarEndsBar.',
    );
  });

  test('every popUntil has been checked to find its route', () {
    final calls = <String, int>{};
    for (final folder in ['lib', 'packages']) {
      for (final entity in Directory(folder).listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final count = RegExp(
          r'\bpopUntil(WithResult)?\s*(<[^>]*>)?\(',
        ).allMatches(entity.readAsStringSync()).length;
        if (count > 0) calls[entity.path.replaceAll(r'\', '/')] = count;
      }
    }
    expect(
      calls,
      {
        'lib/services/app_navigator.dart': 5,
        'lib/pages/sharing_page.dart': 1,
        'lib/pages/optimized_folder_content_page.dart': 1,
        'lib/pages/chart_page.dart': 1,
        'lib/widgets/shared_event_sheet.dart': 1,
        'lib/widgets/shared_category_sheet.dart': 1,
        'lib/widgets/form_sheet_presenter.dart': 1,
      },
      reason:
          "On the Mac the home refuses to be popped, so a popUntil whose "
          'predicate matches no live route never ends. Check that a new call '
          'stops at the first route at the latest, or at one it has just '
          'found active on the same navigator, and then count it here.',
    );
  });
}
