import 'dart:async';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/l10n/app_localizations.dart';
import 'package:anta/l10n/app_localizations_en.dart';
import 'package:anta/models/app_guide_content.dart';
import 'package:anta/models/calendar_guide_content.dart';
import 'package:anta/models/guide_book.dart';
import 'package:anta/models/nav_destination.dart';
import 'package:anta/pages/calendar_guide_page.dart';
import 'package:anta/pages/calendar_guide_practice_page.dart';
import 'package:anta/pages/calendar_guide_topic_page.dart';
import 'package:anta/pages/guide_book_page.dart';
import 'package:anta/pages/guide_topic_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/guide_panel.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/shell_harness.dart';

/// The Mac's panel of the guides (§6 of `docs/macos-settings-spec.md`) over
/// the app's own shell. What lies over Settings, or beneath them, is in
/// `settings_roads_test.dart`.
void main() {
  final AppLocalizations l10n = AppLocalizationsEn();
  late ShellHarness shell;

  setUp(() {
    GuidePanelRoute.forgetLastLeft();
    shell = ShellHarness();
  });

  Finder id(String identifier) => find.bySemanticsIdentifier(identifier);
  Finder row(GuideBook book) => id(SemanticsIds.guideHubBook(book.slug));
  BuildContext root() => AppNavigator.navigatorKey.currentContext!;
  List<GuidePanelRoute> panels() =>
      shell.routes.pushed.whereType<GuidePanelRoute>().toList();

  Future<void> openHub(WidgetTester tester) async {
    unawaited(AppNavigator.toGuideHub(root()));
    await tester.pumpAndSettle();
  }

  Future<void> close(WidgetTester tester) async {
    await tester.tap(find.byTooltip(l10n.close));
    await tester.pumpAndSettle();
    expect(panels().last.isActive, isFalse);
  }

  /// The pages of the pane, bottom first.
  List<Type> pages() => [
    for (final entry in panels().last.pages.stackOf(ShellColumn.detail))
      entry.page.runtimeType,
  ];

  testWidgets('opens at the calendar\'s guide, later at the one left last, '
      'and a guide asked for by name at that one', (tester) async {
    await shell.pump(tester);
    await openHub(tester);
    expect(id(SemanticsIds.guidePanel), findsOneWidget);
    expect(find.byType(CalendarGuidePage), findsOneWidget);
    for (final book in GuideBook.values) {
      expect(row(book), findsOneWidget);
    }
    expect(find.text(l10n.guidePhoneNote), findsOneWidget);

    await tester.tap(row(GuideBook.app));
    await tester.pumpAndSettle();
    expect(pages(), [GuideBookPage]);
    await close(tester);
    await openHub(tester);
    expect(
      tester.widget<GuideBookPage>(find.byType(GuideBookPage)).book,
      GuideBook.app,
    );
    await close(tester);

    unawaited(AppNavigator.toCalendarGuide(root()));
    await tester.pumpAndSettle();
    expect(find.byType(CalendarGuidePage), findsOneWidget);
  });

  testWidgets('a page of a guide asked for from elsewhere has its guide '
      'beneath it, and one way back leads there', (tester) async {
    await shell.pump(tester);
    unawaited(
      AppNavigator.toGuideTopic(
        root(),
        GuideBook.app,
        AppGuideTopic.values.first,
      ),
    );
    await tester.pumpAndSettle();
    expect(pages(), [GuideBookPage, GuideTopicPage]);
    expect(panels().last.pages.section?.kind, NavDestinationKind.appGuide);

    await tester.tap(id(SemanticsIds.settingsPaneBack));
    await tester.pumpAndSettle();
    expect(pages(), [GuideBookPage]);
    expect(id(SemanticsIds.settingsPaneBack), findsNothing);

    await close(tester);
    unawaited(
      AppNavigator.toCalendarGuideTopic(root(), CalendarGuideTopic.report),
    );
    await tester.pumpAndSettle();
    expect(pages(), [CalendarGuidePage, CalendarGuideTopicPage]);
  });

  testWidgets('asked for while it is in front it goes there, and no second '
      'one opens; the hub opens nothing then', (tester) async {
    await shell.pump(tester);
    await openHub(tester);
    unawaited(AppNavigator.toGuideBook(root(), GuideBook.notes));
    await tester.pumpAndSettle();
    expect(pages(), [GuideBookPage]);
    unawaited(
      AppNavigator.toCalendarGuideTopic(root(), CalendarGuideTopic.report),
    );
    await tester.pumpAndSettle();
    expect(pages(), [CalendarGuidePage, CalendarGuideTopicPage]);
    await openHub(tester);
    expect(pages(), [CalendarGuidePage, CalendarGuideTopicPage]);
    expect(panels(), hasLength(1));
    expect(AppNavigator.isGuideHubOnTop, isTrue);

    await close(tester);
    expect(AppNavigator.isGuideHubOnTop, isFalse);
  });

  testWidgets('a lesson lies over the guide, one level down', (tester) async {
    await shell.pump(tester);
    await openHub(tester);
    await tester.tap(
      id(SemanticsIds.calendarGuidePage(GuidePracticeLesson.values.first.slug)),
    );
    // Not settled: its calendar waits for the settings of a database.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(pages(), [CalendarGuidePage, CalendarGuidePracticePage]);
    expect(shell.routes.pushed.last, isA<GuidePanelRoute>());
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('is no place a launch comes back to (G22)', (tester) async {
    await shell.pump(tester);
    unawaited(shell.open(calendarPlace));
    await tester.pumpAndSettle();
    final before = shell.history.stack;
    await openHub(tester);
    await tester.tap(row(GuideBook.sync));
    await tester.pumpAndSettle();
    expect(shell.history.stack, before);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
