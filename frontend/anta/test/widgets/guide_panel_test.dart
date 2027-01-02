import 'dart:async';

import 'package:anta/constants/semantics_ids.dart';
import 'package:anta/constants/shell_metrics.dart';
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
import 'package:anta/pages/guide_hub_page.dart';
import 'package:anta/pages/guide_topic_page.dart';
import 'package:anta/services/app_navigator.dart';
import 'package:anta/services/shell_controller.dart';
import 'package:anta/widgets/focus_ring.dart';
import 'package:anta/widgets/guide_panel.dart';
import 'package:anta/widgets/split_panel.dart';
import 'package:anta/widgets/unified_app_bars.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/guide_try_card_robot.dart';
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

  group('the search', () {
    Finder backup() => id(
      SemanticsIds.guideBookPage(GuideBook.app.slug, AppGuideTopic.backup.slug),
    );
    Finder field() => find.descendant(
      of: id(SemanticsIds.settingsHubSearch),
      matching: find.byType(EditableText),
      matchRoot: true,
    );
    final results = find.byType(GuideSearchResults);
    Finder fields() => find.descendant(
      of: find.byType(SplitPanel),
      matching: find.byType(EditableText),
    );

    Future<void> search(WidgetTester tester, String words) async {
      await tester.enterText(field(), words);
      await tester.pumpAndSettle();
    }

    Future<void> press(WidgetTester tester, LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pumpAndSettle();
    }

    bool isEmpty(WidgetTester tester) =>
        tester.widget<EditableText>(field()).controller.text.isEmpty;

    bool isSelected(WidgetTester tester, GuideBook book) => tester
        .widgetList<Semantics>(
          find.descendant(
            of: row(book),
            matching: find.byType(Semantics),
            matchRoot: true,
          ),
        )
        .any((node) => node.properties.selected ?? false);

    bool hasKeys(Finder within) {
      final keys = FocusManager.instance.primaryFocus!.context! as Element;
      return find
          .descendant(
            of: within,
            matching: find.byElementPredicate((element) => element == keys),
            matchRoot: true,
          )
          .evaluate()
          .isNotEmpty;
    }

    testWidgets('is the one field, over the pages of every guide; what it '
        'finds takes the pane with no guide selected, and without words the '
        'page is there as it was', (tester) async {
      await shell.pump(tester);
      unawaited(
        AppNavigator.toCalendarGuideTopic(root(), CalendarGuideTopic.report),
      );
      await tester.pumpAndSettle();
      final page = tester.state(find.byType(CalendarGuideTopicPage));
      expect(fields(), findsOneWidget);
      expect(isSelected(tester, GuideBook.calendar), isTrue);

      await search(tester, l10n.appGuidePageBackup);
      expect(results, findsOneWidget);
      expect(backup().hitTestable(), findsOneWidget);
      expect(fields(), findsOneWidget);
      // Neither a click, nor the keys, nor a screen reader finds it beneath.
      expect(find.byType(CalendarGuideTopicPage), findsNothing);
      for (final book in GuideBook.values) {
        expect(row(book), findsOneWidget);
        expect(isSelected(tester, book), isFalse);
      }

      await search(tester, '');
      expect(results, findsNothing);
      expect(tester.state(find.byType(CalendarGuideTopicPage)), same(page));
      expect(isSelected(tester, GuideBook.calendar), isTrue);
      expect(pages(), [CalendarGuidePage, CalendarGuideTopicPage]);
    });

    testWidgets('a page it finds opens over its own guide, and ends it', (
      tester,
    ) async {
      await shell.pump(tester);
      await openHub(tester);
      await search(tester, l10n.appGuidePageBackup);
      await tester.tap(backup());
      await tester.pumpAndSettle();
      expect(pages(), [GuideBookPage, GuideTopicPage]);
      expect(panels().last.pages.section?.kind, NavDestinationKind.appGuide);
      expect(results, findsNothing);
      expect(isEmpty(tester), isTrue);
    });

    testWidgets('a guide picked ends it, the one beneath too', (tester) async {
      await shell.pump(tester);
      await openHub(tester);
      expect(fields(), findsOneWidget, reason: 'a guide draws none');
      for (final (book, page) in [
        (GuideBook.calendar, CalendarGuidePage),
        (GuideBook.notes, GuideBookPage),
      ]) {
        await search(tester, l10n.appGuidePageBackup);
        await tester.tap(row(book));
        await tester.pumpAndSettle();
        expect(results, findsNothing);
        expect(isEmpty(tester), isTrue);
        expect(pages(), [page]);
      }
    });

    for (final key in [
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.enter,
    ]) {
      testWidgets('${key.keyLabel} goes to the first page found, which shows '
          'it, and Return opens that one, where the keys are then', (
        tester,
      ) async {
        await shell.pump(tester);
        await openHub(tester);
        await tester.tap(field());
        await search(tester, l10n.appGuidePageBackup);
        await press(tester, key);
        expect(results, findsOneWidget, reason: 'the first press opens none');
        expect(hasKeys(backup()), isTrue);
        final ring = find.ancestor(
          of: find.byElementPredicate(
            (element) => element == FocusManager.instance.primaryFocus!.context,
          ),
          matching: find.byType(FocusRing),
        );
        final line = tester.widgetList<DecoratedBox>(
          find.descendant(of: ring.first, matching: find.byType(DecoratedBox)),
        );
        expect(
          line.any((box) => (box.decoration as BoxDecoration).border != null),
          isTrue,
        );

        await press(tester, LogicalKeyboardKey.enter);
        expect(pages(), [GuideBookPage, GuideTopicPage]);
        final page = tester.element(find.byType(GuideTopicPage));
        expect(FocusScope.of(page).hasFocus, isTrue);
      });
    }

    testWidgets('Esc empties the field, then leaves it, then closes the '
        'panel (G46)', (tester) async {
      await shell.pump(tester);
      await openHub(tester);
      await tester.tap(field());
      await search(tester, l10n.appGuidePageBackup);
      await press(tester, LogicalKeyboardKey.escape);
      expect(results, findsNothing);
      expect(hasKeys(field()), isTrue);
      await press(tester, LogicalKeyboardKey.escape);
      expect(hasKeys(field()), isFalse);
      expect(panels().last.isActive, isTrue);
      await press(tester, LogicalKeyboardKey.escape);
      expect(panels().last.isActive, isFalse);
    });

    for (final locale in AppLocalizations.supportedLocales) {
      testWidgets('fits the smallest window at twice the text, '
          '${locale.languageCode}', (tester) async {
        final words = lookupAppLocalizations(locale);
        await shell.pump(
          tester,
          surface: const Size(
            ShellMetrics.windowMinWidth,
            ShellMetrics.windowMinHeight,
          ),
          locale: locale,
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(
              context,
            ).copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
        );
        await openHub(tester);
        await tester.ensureVisible(row(GuideBook.app));
        await tester.tap(row(GuideBook.app));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text(words.guidePhoneNote));
        await search(tester, words.appGuidePageBackup);
        expect(backup(), findsOneWidget);
        expect(tester.takeException(), isNull);
      });
    }
  });

  testWidgets('a page\'s name is in the pane\'s header alone', (tester) async {
    await shell.pump(tester);
    for (final open in [
      () =>
          AppNavigator.toCalendarGuideTopic(root(), CalendarGuideTopic.report),
      () => AppNavigator.toGuideTopic(
        root(),
        GuideBook.app,
        AppGuideTopic.backup,
      ),
    ]) {
      unawaited(open());
      await tester.pumpAndSettle();
      final bar = tester.widget<SettingsAppBar>(find.byType(SettingsAppBar));
      expect(find.text(bar.title), findsOneWidget);
    }
  });

  testWidgets('no row of the alerts\' card leads to Permissions, which the Mac '
      'has not', (tester) async {
    await shell.pump(tester);
    unawaited(
      AppNavigator.toCalendarGuideTopic(root(), CalendarGuideTopic.alerts),
    );
    await tester.pumpAndSettle();
    final slug = CalendarGuideTopic.alerts.cards.first.slug;
    Finder control(String name) =>
        id(SemanticsIds.calendarGuideTryControl(slug, name));
    await GuideTryCardRobot(tester, slug).reveal();
    expect(control('quick'), findsOneWidget);
    expect(control('permissions'), findsNothing);
  });
}
