import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// What takes a route away unasked, or puts another in its place. `replace` is
/// a name of many: the navigator's is told by what it is called on.
final _call = RegExp(
  r'\b(popUntil(?:WithResult)?|removeRoute(?:Below)?|replaceRouteBelow|'
  r'pushReplacement(?:Named)?|push(?:Named)?AndRemoveUntil|popAndPushNamed|'
  r'restorable(?:PushReplacement(?:Named)?|Push(?:Named)?AndRemoveUntil|'
  r'PopAndPushNamed|Replace(?:RouteBelow)?)|'
  r'(?<=[nN]avigator\w*[\w.()!?\s]*\.)replace)\s*(?:<[^()]*>)?\(',
);

/// How often [code] has each, its comments left out.
Map<String, int> _callsIn(Iterable<String> code) {
  final calls = <String, int>{};
  final lines = code.where((line) => !line.trimLeft().startsWith('//'));
  for (final match in _call.allMatches(lines.join('\n'))) {
    calls.update(match.group(1)!, (count) => count + 1, ifAbsent: () => 1);
  }
  return calls;
}

/// Who takes routes away without the page on them being asked. A panel of the
/// Mac's holds pages with unsaved words on one route, and refuses a pop that
/// has not asked them (`SplitPanelRoute.didPop`): a `popUntil` to a route
/// beneath one goes on asking it, and the others take it past that.
void main() {
  test('the calls that take routes away are these', () {
    final callers = {
      for (final entity in Directory('lib').listSync(recursive: true))
        if (entity is File && entity.path.endsWith('.dart'))
          if (_callsIn(entity.readAsLinesSync()) case final calls
              when calls.isNotEmpty)
            entity.path.replaceAll(r'\', '/'): calls,
    };
    expect(
      callers,
      {
        'lib/pages/alarm_page.dart': {'removeRoute': 1},
        'lib/pages/calendar_check_detail_page.dart': {'removeRoute': 1},
        'lib/pages/chart_page.dart': {'removeRoute': 1, 'popUntil': 1},
        'lib/pages/optimized_folder_content_page.dart': {
          'removeRoute': 1,
          'removeRouteBelow': 1,
          'popUntil': 1,
        },
        'lib/pages/sharing_page.dart': {'popUntil': 1, 'removeRoute': 2},
        'lib/services/app_navigator.dart': {
          'popUntil': 6,
          'removeRoute': 2,
          'pushReplacement': 4,
        },
        'lib/services/page_seat.dart': {'removeRoute': 1},
        // A sheet's own route alone, whatever lies over it.
        'lib/utils/own_route.dart': {'removeRoute': 1},
        'lib/widgets/calendar_check_period_sheet.dart': {'removeRoute': 1},
        'lib/widgets/form_sheet_presenter.dart': {'popUntil': 1},
        // Only what its owner opened itself, by its handle: never the panel,
        // nor a page.
        'lib/widgets/own_routes.dart': {'removeRoute': 1},
        'lib/widgets/pairing_sheet.dart': {'removeRoute': 1},
        'lib/widgets/shared_category_sheet.dart': {
          'popUntil': 1,
          'removeRoute': 1,
        },
        'lib/widgets/shared_event_sheet.dart': {
          'popUntil': 1,
          'removeRoute': 1,
        },
      },
      reason:
          'A new call: can the Settings panel (a SplitPanelRoute) lie over the '
          'route it goes down to, or be the one it takes away? Then the pages '
          'of the panel are asked first, by ShellController.leaveAll, as '
          'AppNavigator does; or the sheet removes itself from beneath the '
          'page over it (AppNavigator.isUnderPage). Count it here once that is '
          'so.',
    );
  });

  test('each of the navigator\'s calls is seen, and no other replace', () {
    const names = [
      'popUntil',
      'popUntilWithResult',
      'removeRoute',
      'removeRouteBelow',
      'replace',
      'replaceRouteBelow',
      'pushReplacement',
      'pushReplacementNamed',
      'pushAndRemoveUntil',
      'pushNamedAndRemoveUntil',
      'popAndPushNamed',
      'restorablePushReplacement',
      'restorablePushReplacementNamed',
      'restorablePushAndRemoveUntil',
      'restorablePushNamedAndRemoveUntil',
      'restorablePopAndPushNamed',
      'restorableReplace',
      'restorableReplaceRouteBelow',
    ];
    for (final name in names) {
      expect(
        _callsIn([
          'Navigator.of(context).$name(route);',
          '_navigator',
          '    ..pop()',
          '    ..$name<void>(route);',
          'navigatorKey.currentState!.$name(route);',
          '// navigator.$name(route);',
        ]),
        {name: 3},
      );
    }
    expect(_callsIn(['await update(counters).replace(remote);']), isEmpty);
  });
}
