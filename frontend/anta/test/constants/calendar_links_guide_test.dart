import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// The guide neither configures nor follows a link
/// (`docs/calendar-linked-views-roadmap.md` §5, must-not-change 12). Its
/// lessons draw the calendar's widgets over canned data: a lesson that moved
/// the shared date, or a link that moved a lesson, would make what a lesson
/// shows depend on the reader's own settings.
///
/// Read from the sources, since nothing a lesson renders could tell: the
/// guide's files name neither the links nor one of the four pages that
/// follow them, and they open the filter sheet only as a sandbox.
void main() {
  final guide = [
    for (final dir in ['lib/pages', 'lib/widgets'])
      for (final file in Directory(dir).listSync().whereType<File>())
        if (RegExp(r'[\\/](calendar_)?guide_\w+\.dart$').hasMatch(file.path))
          file,
  ];

  List<String> naming(Pattern pattern) => [
    for (final file in guide)
      if (file.readAsStringSync().contains(pattern)) file.path,
  ];

  test('the guide\'s files are where this suite looks for them', () {
    expect(guide.length, greaterThan(30));
  });

  test('no file of the guide names the links or their follower', () {
    expect(
      naming(RegExp('CalendarLinks|LinkedDateFollower|calendar_links.dart')),
      isEmpty,
    );
  });

  test('no file of the guide embeds a page that follows a link', () {
    expect(
      naming(
        RegExp(
          r"pages/calendar_(page|overview_page|report_page|checks_page)\.dart'",
        ),
      ),
      isEmpty,
    );
    expect(
      naming(
        RegExp(
          r"import '(calendar_page|calendar_overview_page|"
          r"calendar_report_page|calendar_checks_page)\.dart'",
        ),
      ),
      isEmpty,
    );
  });

  test('the guide opens the filter sheet only as a sandbox', () {
    final call = RegExp(
      r'CalendarFilterSheet\.show\(([^;]*?)\);',
      dotAll: true,
    );
    var calls = 0;
    for (final file in guide) {
      for (final match in call.allMatches(file.readAsStringSync())) {
        calls++;
        expect(
          match.group(1),
          contains('sandbox: true'),
          reason: '${file.path} opens the filter sheet outside the sandbox',
        );
      }
    }
    expect(calls, greaterThan(0));
  });
}
