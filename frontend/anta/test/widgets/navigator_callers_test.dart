import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Who takes routes away without the page on them being asked. A panel of the
/// Mac's holds pages with unsaved words on one route, and refuses a pop that
/// has not asked them (`SplitPanelRoute.didPop`): a `popUntil` to a route
/// beneath one goes on asking it.
void main() {
  test('the files that take routes away are these', () {
    final call = RegExp(
      r'\b(popUntil|removeRoute|removeRouteBelow|pushAndRemoveUntil|'
      r'pushReplacement)(<[^()]*>)?\(',
    );
    final callers = <String, Set<String>>{};
    for (final entity in Directory('lib').listSync(recursive: true)) {
      if (entity is! File || !entity.path.endsWith('.dart')) continue;
      final calls = {
        for (final line in entity.readAsLinesSync())
          if (!line.trimLeft().startsWith('//'))
            for (final match in call.allMatches(line)) match.group(1)!,
      };
      if (calls.isNotEmpty) {
        callers[entity.path.replaceAll(r'\', '/')] = calls;
      }
    }
    expect(
      callers,
      {
        'lib/pages/alarm_page.dart': {'removeRoute'},
        'lib/pages/calendar_check_detail_page.dart': {'removeRoute'},
        'lib/pages/chart_page.dart': {'removeRoute', 'popUntil'},
        'lib/pages/optimized_folder_content_page.dart': {
          'removeRoute',
          'removeRouteBelow',
          'popUntil',
        },
        'lib/pages/sharing_page.dart': {'popUntil', 'removeRoute'},
        'lib/services/app_navigator.dart': {
          'popUntil',
          'removeRoute',
          'pushReplacement',
        },
        'lib/services/page_seat.dart': {'removeRoute'},
        'lib/widgets/calendar_check_period_sheet.dart': {'removeRoute'},
        'lib/widgets/form_sheet_presenter.dart': {'popUntil'},
        'lib/widgets/pairing_sheet.dart': {'removeRoute'},
        'lib/widgets/shared_category_sheet.dart': {'popUntil', 'removeRoute'},
        'lib/widgets/shared_event_sheet.dart': {'popUntil', 'removeRoute'},
      },
      reason:
          'A new call: can the Settings panel (a SplitPanelRoute) lie over the '
          'route it goes down to, or be the one it takes away? Then the pages '
          'of the panel are asked first, by ShellController.leaveAll, as '
          'AppNavigator does; or the sheet removes itself from beneath the '
          'page over it (AppNavigator.isUnderPage). Add the file here once '
          'that is so.',
    );
  });
}
